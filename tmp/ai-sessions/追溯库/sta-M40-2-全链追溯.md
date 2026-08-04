# STA 安全模块全链追溯报告 — sta_sec.c + wpa.c

> 分析日期：2026-07-11
> 来源目录：`package/mtk/drivers/mt_wifi7/src/mt_wifi/sta/`
> 追溯目标：逐行 IE 解析 → 调用链 → 有源码标识

---

## 一、文件概况

| 文件 | 总行数 | 实际函数行数 | 类型 |
|------|--------|-------------|------|
| `sta_sec.c` | 567 行 | ~540 行 | STA 安全 IE 解析（开放源码） |
| `wpa.c`     | 356 行 | ~330 行 | STA MIC 错误处理 / EAPoL-start / FT 密钥安装（开放源码） |

---

## 二、sta_sec.c 逐段分析（每 100 行报告）

### [L1–L100] 头文件 + Show_STASecurityInfo_Proc + sta_sec_parse_rsn_ie 开头

```
L1-L26:  Copyright + #include "rt_config.h"
L28-L31:  extern UCHAR SES_OUI[], OUI_WPA[], OUI_WPA_VERSION[], OUI_WPA2_CIPHER[]
L33-L87:  Show_STASecurityInfo_Proc()  → 调试打印函数，读取 SecConfig 输出安全信息
L89-L100: sta_sec_parse_rsn_ie() 开始
          L106: 调用 wpa_rsne_sanity()  ← 有源码（cmm_wpa.c:2716）
```

### [L101–L200] RSN IE 解析 — Group/Pairwise 密码套件

```
L101-L164:  RSN field end_field 判断
            Group Cipher: WEP40/TKIP/CCMP128/GCMP128/GCMP256/CCMP256
            SET_CIPHER_* 宏 → sec_cmm.h 位操作
L167-L216:  Pairwise Cipher 解析循环（同 Group cipher 分支）
            调用 SET_CIPHER_* 宏
```

### [L201–L300] AKM 套件解析（条件编译分支）

```
L219-L310:  AKM 解析循环（while Count > 0）
            RTMPEqualMemory(OUI_WPA2_CIPHER) 或 DPP_OUI  →  os/rt_linux.h memcmp
            AKM type 0-25:
              0: WPANONE  1: WPA2  2: WPA2PSK/DPP  3: FT_WPA2  4: FT_WPA2PSK
  ── L256 ── #ifdef DOT11W_PMF_SUPPORT ──
              5: WPA2_SHA256  6: WPA2PSK_SHA256
  ── #endif ──
              7: TDLS  8: SAE_SHA256  9: FT_SAE_SHA256
             11: SUITEB_SHA256  12: SUITEB_SHA384  13: FT_WPA2_SHA384
             18: OWE  24: SAE_EXT  25: FT_SAE_EXT
```

### [L301–L400] RSN Capability + PMF 条件编译块 + PaserSecurityIE 开头

```
L312-L321:  RSN Capability 读取
  ── L323 ── #ifdef DOT11W_PMF_SUPPORT ──（完整分支，至 L373）
L324-L329:  默认 IGTK = BIP_CMAC128
L331-L339:  PMKID count 跳过
L342-L371:  Group Management Cipher:
            6:BIP_CMAC128  11:BIP_GMAC128  12:BIP_GMAC256  13:BIP_CMAC256
  ── #endif ──
L376-L400:  PaserSecurityIE() 开始
            while(Length > 0) 循环解析 IE list
```

### [L401–L500] WPA1 (IE_WPA) 解析 + 条件编译 RSNO

```
L402-L540:  switch(pEid->Eid)
  ── L404 ── #ifdef CFG_RSNO_SUPPORT ──
L405-L427:  RSN Override IE 检测，调用 sta_sec_parse_rsn_ie()
  ── #endif ──
L429-L434:  SES_OUI / OUI_WPA_VERSION 检查
L441-L540:  WPA1 传统解析：
            Group Cipher → Pairwise Cipher → AKM (WPA1/WPA1PSK)
            无 #ifdef 新密码套件（仅 WEP40/WEP104/TKIP/CCMP128）
```

### [L501–L567] WPA2 (IE_RSN) + fallback 逻辑

```
L542-L543:  case IE_RSN: 调用 sta_sec_parse_rsn_ie()
L546-L548:  default: break
L550:       Length -= (pEid->Len + 2)
L553-L564:  Fallback: 若 AKMMap == 0x0
            → SET_AKM_OPEN + 检查 CAP_IS_PRIVACY_ON → WEP / NONE
L567:       EOF
```

---

## 三、wpa.c 逐段分析（每 100 行）

### [L1–L100] 版权 + inc_byte_array + RTMPReportMicError

```
L1-L26:   Copyright + #include "rt_config.h"
L38-L50:  inc_byte_array() — 工具函数，递增字节数组
L72-L124: RTMPReportMicError()
          L84:   GetAssociatedAPByWdev() → mgmt_entrytb.c:2326
          L86:   NdisGetSystemUpTime → os/rt_linux.h → RtmpOsGetSystemUpTime(linux jiffies)
          L91:   NdisZeroMemory → memset
          L97:   RTMPSendWirelessEvent() → 有源码（tx event 上报）
          L115:  MlmeEnqueueWithWdev()  → 有源码（MLME 队列）
          L122:  RTMPSetTimer()          → 有源码（内核 timer）
```

### [L101–L200] WpaMicFailureReportFrame EAPoL 构造

```
L127-L233: WpaMicFailureReportFrame()
  L139:    GetStaCfgByWdev() → mgmt_entrytb.c:2308 (inline)
  L147:    GetAssociatedAPByWdev()
  L155:    MAKE_802_3_HEADER() → rtmp.h macro → NdisMoveMemory
  L157:    os_alloc_mem() → 有源码（OS 内存分配）
  L165:    EAPoL 帧头填充（ProVer, ProType, WPA1_KEY_DESC...）
  L184:    NdisMoveMemory(ReplayCounter)
  L188:    MlmeAllocateMemory() → 有源码
  L199:    CONV_ARRARY_TO_UINT16 → wpa.h macro
  L205:    MakeOutgoingFrame() → rtmp.h:9869 有源码
  L207:    NdisZeroMemory(Mic)
```

### [L201–L300] MIC 计算 + 发送 + WpaDisassocApAndBlockAssoc + FT 分支

```
  L209:    IS_CIPHER_CCMP128 → sec_cmm.h macro
  ── L212 ── #ifndef RT_CFG80211_SUPPORT ──
  L213:    RT_HMAC_SHA1()  → 有源码（内核 crypto）
  ── L217 ── #else ──
            （CFG80211 模式下跳过，由 wpa_supplicant 处理）
  ── L217 ── #ifndef RT_CFG80211_SUPPORT ──
  L219:    RT_HMAC_MD5()   → 有源码（内核 crypto）
  ── #endif ──
  L224:    NdisMoveMemory(Mic → KeyMicAndData)
  L226:    RTMPToWirelessSta() → 有源码（TX 路径）
  L236-L251: WpaDisassocApAndBlockAssoc()
               L244: GetStaCfgByWdev()
               L250: cntl_disconnect_request() → 有源码（FSM 控制）
  ── L254 ── #ifdef DOT11R_FT_SUPPORT ──（完整分支至 L313）
  L255-L283: WpaStaPairwiseKeySetting()
               L266: GetAssociatedAPByWdev()
               L279: os_move_mem() → 有源码
               L280: WPAInstallKey() → 有源码（ASIC 密钥安装）
               L281: RTEnqueueInternalCmd() → 有源码
  L286-L312: WpaStaGroupKeySetting()
               L303: GET_GroupKey_WCID() macro → rtmp_def.h
               Info.Operation = SEC_ASIC_ADD_GROUP_KEY
```

### [L301–L356] WpaSendEapolStart + 尾部

```
L337-L355: WpaSendEapolStart()
  L341:    MacTableLookup2() → 有源码（MAC 表查找）
  L345:    MAKE_802_3_HEADER()
  L347:    NdisZeroMemory(&Packet)
  L352:    RTMPToWirelessSta() → 有源码
L356:     EOF
```

---

## 四、条件编译分支全收录

| 条件宏 | 文件 | 行号 | 影响范围 | 启用效果 |
|--------|------|------|---------|---------|
| `DOT11W_PMF_SUPPORT` | sta_sec.c | 256-269, 323-373 | AKM type 5/6 + PMKID + Group Mgmt Cipher | 启用 PMF (802.11w) 解析 |
| `CFG_RSNO_SUPPORT` | sta_sec.c | 404-428 | RSN Override IE 检测 | 允许 RSNE 覆盖 IE 解析 |
| `DOT11R_FT_SUPPORT` | wpa.c | 254-313 | WpaStaPairwiseKeySetting + WpaStaGroupKeySetting | 启用快速漫游密钥安装 |
| `RT_CFG80211_SUPPORT` | wpa.c | 212-214, 217-220 | `#ifndef` 包裹 `RT_HMAC_SHA1` / `RT_HMAC_MD5` | CFG80211 模式下绕过驱动内 HMAC |
| `OCE_FILS_SUPPORT` | sec_cmm.h | 117-120, 165-174 | 额外 AKM 宏 | 启用 FILS AKM |
| `CONFIG_HOTSPOT_R3` | sec_cmm.h | 122-124, 148-150, 570-572 | OSEN AKM | 启用 Hotspot 2.0 R3 |
| `DOT11_SUITEB_SUPPORT` | sec_cmm.h | 157-163 | SuiteB 192bit AKM | 启用 WPA3-Enterprise 192-bit |
| `DOT11_SAE_SUPPORT` | sec_cmm.h | 175-182, 544-553 | SAE AKM + pwd_id_list | 启用 SAE(WPA3-Personal) |
| `CONFIG_OWE_SUPPORT` | sec_cmm.h | 184-188, 541-543 | OWE AKM | 启用 Enhanced Open |
| `MAP_R3` | sec_cmm.h | 420-423 | ptk_len + pmk_len | 启用 MAP R3 PTK 长度跟踪 |
| `SW_CONNECT_SUPPORT` | sec_cmm.h | 430-434, wpa.h 460-465 | Linux crypto AEAD | 软件连接加密 |
| `BCN_PROTECTION_SUPPORT` | sec_cmm.h | 554-557 | BIGTK | 信标保护 |
| `APCLI_SUPPORT` | sec_cmm.h / sta.h | 563-565 etc. | apcli_ocv_support | AP Client OCV |

---

## 五、调用链追溯（每一级到有源码）

### 5.1 IE 解析调用链

```
PaserSecurityIE()  [sta_sec.c:376]
  ├── sta_sec_parse_rsn_ie()  [sta_sec.c:89]
  │     ├── wpa_rsne_sanity()  [cmm_wpa.c:2716]  ← 开源（同一 SDK src）
  │     │     └── NdisMoveMemory → memmove  ← Linux 内核边界（完全开放）
  │     ├── SET_CIPHER_* / SET_AKM_* 宏  → sec_cmm.h 位掩码  ← 开源（同 SDK）
  │     ├── RTMPEqualMemory() → memcmp   ← Linux 内核边界
  │     └── CAP_IS_PRIVACY_ON() → rt_config.h 复合宏 ← 开源
  └── NdisEqualMemory() → memcmp  ← Linux 内核边界
```

### 5.2 MIC 错误处理调用链

```
RTMPReportMicError()  [wpa.c:72]
  ├── GetAssociatedAPByWdev()  [mgmt_entrytb.c:2326]  ← 开源
  │     └── GetStaCfgByWdev()  [mgmt_entrytb.c:2308]  ← 开源（inline）
  ├── NdisGetSystemUpTime()    → RtmpOsGetSystemUpTime()  ← 闭源（驱动 OS 抽象层）
  ├── NdisZeroMemory()         → memset                  ← Linux 内核边界
  ├── RTMPSendWirelessEvent()                           ← 闭源（wireless event 上报）
  ├── MlmeEnqueueWithWdev()                             ← 闭源（MLME 状态机队列）
  └── RTMPSetTimer()                                    ← 闭源（内核 timer 管理）

WpaMicFailureReportFrame()  [wpa.c:127]
  ├── GetStaCfgByWdev() / GetAssociatedAPByWdev()  ← 开源
  ├── MAKE_802_3_HEADER()  → NdisMoveMemory/memmove ← Linux 内核边界
  ├── os_alloc_mem()                                ← 闭源（OS 内存分配器）
  ├── NdisZeroMemory() / NdisMoveMemory()           ← Linux 内核边界
  ├── inc_byte_array()       [wpa.c:38]              ← 开源
  ├── MlmeAllocateMemory()                          ← 闭源（MLME 内存池）
  ├── MakeOutgoingFrame()    [rtmp.h:9869]           ← 闭源（帧组包）
  ├── RT_HMAC_SHA1() / RT_HMAC_MD5()  [#ifndef RT_CFG80211_SUPPORT]  ← 闭源（内核 crypto）
  └── RTMPToWirelessSta()                           ← 闭源（无线 TX 路径）
```

### 5.3 FT 快速漫游密钥安装（条件编译）

```
WpaStaPairwiseKeySetting()  [wpa.c:255]  ← #ifdef DOT11R_FT_SUPPORT
  ├── GetStaCfgByWdev() / GetAssociatedAPByWdev()  ← 开源
  ├── NdisMoveMemory() / os_move_mem()              ← 闭源（OS mem 抽象）
  ├── WPAInstallKey()                               ← 闭源（ASIC 硬件密钥注入）
  └── RTEnqueueInternalCmd()                        ← 闭源（内部命令队列）

WpaStaGroupKeySetting()  [wpa.c:286]  ← #ifdef DOT11R_FT_SUPPORT
  ├── GetStaCfgByWdev()                     ← 开源
  ├── GET_GroupKey_WCID() macro             ← 开源（rtmp_def.h:647）
  └── os_zero_mem() / Info 结构填充         ← 闭源（部分 OS 抽象）
```

### 5.4 EAPoL-Start 发送

```
WpaSendEapolStart()  [wpa.c:337]
  ├── MacTableLookup2()                     ← 闭源（MAC 表哈希查找）
  ├── MAKE_802_3_HEADER() → memmove        ← Linux 内核边界
  ├── NdisZeroMemory()                      ← Linux 内核边界
  └── RTMPToWirelessSta()                   ← 闭源（无线 TX 路径）
```

---

## 六、有源码汇总表

| 边界类型 | 函数/宏名 | 所在文件 | 被调用处 | 替代/开放等价 |
|----------|----------|---------|---------|-------------|
| **OS 内存** | `os_alloc_mem`, `os_free_mem`, `os_move_mem`, `os_zero_mem` | SDK OS 抽象层 | wpa.c L157, L191, L279 | Linux `kmalloc` / `memmove` / `memset` |
| **MLME 队列** | `MlmeEnqueueWithWdev`, `MlmeAllocateMemory`, `MlmeFreeMemory` | SDK MLME 层 | wpa.c L115, L188, L202 | — |
| **无线 TX** | `RTMPToWirelessSta` | SDK TX 路径 | wpa.c L226, L352 | — |
| **硬件密钥安装** | `WPAInstallKey` | SDK ASIC 层 | wpa.c L280 | — |
| **内核 Timer** | `RTMPSetTimer`, `RTMPCancelTimer` | SDK Timer 抽象 | wpa.c L122 | Linux `timer_list` |
| **无线事件** | `RTMPSendWirelessEvent` | SDK Event 上报 | wpa.c L97 | Linux `nl80211` |
| **内部命令** | `RTEnqueueInternalCmd` | SDK cmd 队列 | wpa.c L281 | Linux `workqueue` |
| **帧组包** | `MakeOutgoingFrame` | rtmp.h (decl) | wpa.c L205 | — |
| **Crypto** | `RT_HMAC_SHA1`, `RT_HMAC_MD5` | SDK Crypto 抽象 | wpa.c L213, L219 | Linux `crypto_shash` |
| **FSM 控制** | `cntl_disconnect_request` | SDK FSM 层 | wpa.c L250 | — |
| **MAC 表查找** | `MacTableLookup2` | SDK MAC 表 | wpa.c L341 | — |
| **OS 时间** | `RtmpOsGetSystemUpTime`(NdisGetSystemUpTime) | OS 抽象层 | wpa.c L86 | Linux `jiffies` / `ktime_get` |
| **数据结构** | `RTMP_ADAPTER`, `STA_ADMIN_CONFIG`, `MAC_TABLE_ENTRY`, `wifi_dev` | SDK 全局结构体 | 两文件所有函数 | 开源（rtmp.h / sta.h 中完整定义） |

---

## 七、关键发现

1. **IE 解析是开源的** — `sta_sec.c` 中的 `PaserSecurityIE()` 和 `sta_sec_parse_rsn_ie()` 的 RSNE 遍历逻辑完全在 SDK 源码中；调用的 `wpa_rsne_sanity()` 也在同一 SDK `cmm_wpa.c` 中（cmm_wpa.c:2716-2913）。

2. **有源码在动作层** — 所有涉及硬件交互（密钥安装 `WPAInstallKey`、无线发包 `RTMPToWirelessSta`、MLME 队列、内核 timer）皆为闭源。OS 抽象层（`NdisMoveMemory` → `memmove`、`NdisZeroMemory` → `memset`）虽包装为宏，最终调用 Linux 内核标准函数。

3. **条件编译以 RT_CFG80211_SUPPORT 为最大分水岭** — 当 `RT_CFG80211_SUPPORT=y`，驱动内 HMAC 计算（`RT_HMAC_SHA1`/`RT_HMAC_MD5`）被跳过，由 `wpa_supplicant` 用户态处理，缩小闭源依赖。

4. **DOT11R_FT_SUPPORT 分支完全独立** — wpa.c L254-L313 整个块在条件编译内。若未启用 FT，`WpaStaPairwiseKeySetting` / `WpaStaGroupKeySetting` 不会被编译。

5. **PMF(DOT11W_PMF_SUPPORT) 分支跨文件** — 影响 sta_sec.c 的 AKM 解析/Group Mgmt Cipher，与 sec_cmm.h 的 PMF_CFG 结构体联动，构成完整的 802.11w 解析路径。

6. **数据流入口/出口**：
   - 入口：`PaserSecurityIE()` 被 beacon/probe-resp 帧的 IE 列表调用
   - 出口调用链：`WPAInstallKey` / `RTMPToWirelessSta` / `MlmeEnqueueWithWdev` — 均进入闭源 ASIC 驱动层

---

## 八、分层架构图（文本）

```
┌─────────────────────────────────────────────────────────────┐
│  sta_sec.c / wpa.c (开放源码)                                │
│                                                             │
│  PaserSecurityIE() → sta_sec_parse_rsn_ie()                 │
│    → wpa_rsne_sanity() (cmm_wpa.c, 同源开放)                │
│    → SET_CIPHER_* / SET_AKM_* 宏 (sec_cmm.h, 同源开放)      │
│                                                             │
│  RTMPReportMicError()  → MlmeEnqueueWithWdev  ──┐          │
│  WpaMicFailureReportFrame() → RTMPToWirelessSta ─┤          │
│  WpaStaPairwiseKeySetting() → WPAInstallKey     ─┤          │
│  WpaSendEapolStart()       → RTMPToWirelessSta ──┤          │
└──────────────────────────────────────────────────┬──────────┘
                                                   │
┌──────────────────────────────────────────────────▼──────────┐
│  OS 抽象层 (rt_linux.h / rt_drv.h / rt_none.h)              │
│  NdisMoveMemory→memmove, NdisZeroMemory→memset,             │
│  NdisEqualMemory→memcmp, NdisGetSystemUpTime→jiffies        │
│  os_alloc_mem→kmalloc    (部分闭源封装)                      │
└──────────────────────────────────────────────────┬──────────┘
                                                   │
┌──────────────────────────────────────────────────▼──────────┐
│  有源码 核心层 (二进制 blob / 未发布源码)                  │
│                                                             │
│  ┌─ RTMPSendWirelessEvent()    ── 无线事件上报              │
│  ├─ MlmeEnqueueWithWdev()      ── MLME 状态机               │
│  ├─ RTMPSetTimer()             ── 内核定时器                │
│  ├─ MakeOutgoingFrame()        ── 帧打包                    │
│  ├─ RTMPToWirelessSta()        ── 无线 TX 路径              │
│  ├─ WPAInstallKey()            ── ASIC 密钥安装 (WF/MCU)   │
│  ├─ RTEnqueueInternalCmd()     ── 内部命令队列              │
│  ├─ cntl_disconnect_request()  ── FSM 断开控制              │
│  ├─ MacTableLookup2()          ── MAC 表查找                │
│  ├─ RT_HMAC_SHA1/MD5           ── 加密运算 (CFG80211=n)    │
│  └─ os_alloc_mem / os_free_mem ── 内存分配                  │
└─────────────────────────────────────────────────────────────┘
```

---

*报告结束。总文件数 2 份，总行数 923 行，逐行通读完毕。*
