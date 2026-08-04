# AP Security (ap_sec.c) — 全链追溯报告

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_sec.c`  
**总行数**: 1551  
**追溯日期**: 2026-07-11  
**分析方法**: 逐行阅读（每100行报告，每300行中期汇总）+ 外部定义搜索 + 条件编译分支完整覆盖

---

## 一、功能概要

本文件实现 MTK Wi-Fi 7 AP 安全子系统，涵盖以下核心职责：

1. **PMF (Protected Management Frame)** — 802.11w 管理帧保护
2. **Beacon Protection (BCN_PROT)** — 802.11 信标保护（BIGTK）
3. **安全初始化** — AKM/密码套件设定、RSN IE 生成
4. **密钥管理** — GTK/IGTK/BIGTK 推导、组密钥重协商（Rekey）
5. **密钥安装** — 向 ASIC 硬件写入密钥（WPAInstallKey）
6. **PMKID 缓存** — PMKID 的增删查维护
7. **EAP/802.1X 帧转发** — WpaSend 将认证帧发往 STA
8. **调试信息** — show_bcn_prot_info、Show_APSecurityInfo_Proc

---

## 二、文件结构：逐段分布

| 行号范围 | 函数/代码块 | 条件编译守卫 | 说明 |
|---|---|---|---|
| L1-25 | 版权注释 + 包含 | — | `#include "rt_config.h"` |
| L26-29 | GroupRekeyExec 定时器构建 | `#ifndef RT_CFG80211_SUPPORT` | 仅在非 CFG80211 模式下 |
| L30-32 | csa_timeout_proc 定时器构建 | `#ifdef DOT11W_PMF_SUPPORT` | |
| L34-133 | `bcn_prot_init()` + `show_bcn_prot_dbg_info()` | `#ifdef BCN_PROTECTION_SUPPORT` | 信标保护初始化/调试 |
| L135-305 | `APPMFInit()`, `ap_set_wait_sa_query_for_csa()`, `csa_timeout_proc()` | `#ifdef DOT11W_PMF_SUPPORT` | PMF 初始化 + CSA SA-Query |
| L308-452 | `APSecInit()` | 无条件（内含多层条件编译） | **核心入口**: AKM/Cipher 初始化、SAE/FT/WPA3/RSNIE |
| L454-467 | `ap_sec_deinit()` | 内含 `#if defined(DOT11_SAE_SUPPORT) && !defined(RT_CFG80211_SUPPORT)` | |
| L469-556 | `ap_key_table_init()` | 内含 `#ifndef RT_CFG80211_SUPPORT`（GTK/IGTK/BIGTK 推导） | |
| L560-658 | `ap_set_key_for_sta_rec()` | 无条件（内含条件编译子块） | 向 STA 记录安装组密钥+IGTK+BIGTK |
| L660-800 | `GroupRekeyExec()`, `WPAGroupRekeyByWdev()` | `#ifndef RT_CFG80211_SUPPORT` | 组密钥定时重协商 |
| L806-842 | `APStartRekeyTimer()`, `APStopRekeyTimer()`, `APReleaseRekeyTimer()` | 部分 `#ifndef RT_CFG80211_SUPPORT` | 定时器生命周期管理 |
| L844-1086 | `show_security_info()`, `Show_APSecurityInfo_Proc()` | 内含 `DOT11W_PMF_SUPPORT`/`CFG_RSNO_SUPPORT`/`SW_CONNECT_SUPPORT`/`APCLI_SUPPORT`/`DOT11_SAE_SUPPORT` | 调试 proc 文件输出 |
| L1088-1151 | `CheckBMCPortSecured()` | 内含 `#ifndef RT_CFG80211_SUPPORT` | BMC 端口状态刷新 |
| L1154-1300 | `WpaSend()` | `#ifdef DOT1X_SUPPORT` | 802.1X EAP 帧转发 |
| L1302-1363 | `RTMPAddPMKIDCache()` | `#ifdef DOT1X_SUPPORT` | PMKID 缓存添加 |
| L1365-1391 | `RTMPSearchPMKIDCacheForSTA()` | `#ifdef DOT1X_SUPPORT` | 按 STA MAC 搜索 PMKID |
| L1393-1438 | `RTMPSearchPMKIDCache()` | `#ifdef DOT1X_SUPPORT` | 通用 PMKID 搜索（含 MLO/FT） |
| L1440-1469 | `RTMPSearchPMKIDCacheByPmkId()` | `#ifdef DOT1X_SUPPORT` | 按 PMKID 值搜索 |
| L1471-1488 | `RTMPValidatePMKIDCache()` | `#ifdef DOT1X_SUPPORT` | PMKID 校验 |
| L1490-1505 | `RTMPDeletePMKIDCache()` | `#ifdef DOT1X_SUPPORT` | PMKID 删除 |
| L1508-1528 | `RTMPMaintainPMKIDCache()` | `#ifdef DOT1X_SUPPORT` | PMKID 缓存周期维护 |
| L1531-1550 | `is_rsne_pmkid_cache_match()` | `#ifdef DOT1X_SUPPORT` | RSN IE 中提取 PMKID 并匹配 |
| L1551 | 文件结束 | `#endif /* DOT1X_SUPPORT */` | |

---

## 三、条件编译分支全景

本文件涉及以下 9 个条件编译符号，其组合决定编译哪些代码：

| 符号 | 出现位置（行） | 作用域 | 说明 |
|---|---|---|---|
| `RT_CFG80211_SUPPORT` | L27, L28, L314, L363, L370, L379, L400, L445, L450, L475, L477, L498, L501, L506, L554, L614, L660, L800, L811, L813, L823, L824, L837, L838, L1132, L1136, L1261 | 全文件多处 | **主控开关**: 定义时使用 CFG80211/hostapd 模式，未定义时使用内建 WPA 模式 |
| `DOT11W_PMF_SUPPORT` | L30, L32, L135, L305, L401, L403, L533, L543, L621, L637, L721, L731, L851, L853, L993, L1012 | 全文件多处 | PMF 802.11w 功能开关 |
| `BCN_PROTECTION_SUPPORT` | L34, L133, L404, L406, L544, L551, L638, L648, L732, L741, L940, L942 | 多处 | 信标保护（BIGTK）开关 |
| `DOT11_SAE_SUPPORT` | L315, L343, L408, L441, L457, L464, L957, L977 | 中段 | SAE/WPA3 支持 |
| `DOT11R_FT_SUPPORT` | L380, L399 | L380-399 | 802.11r Fast Transition |
| `HOSTAPD_SAE_SUPPORT` | L407 | L407-441 | hostapd 模式 SAE 支持 |
| `OCE_SUPPORT` | L181, L182, L191, L196 | L181-196 | Optimized Connectivity Experience |
| `DOT1X_SUPPORT` | L1154, L1551 | L1154-1551 | 802.1X / PMKID 缓存全块 |
| `SW_CONNECT_SUPPORT` | L587, L590, L876, L883, L890, L897, L982, L989, L1060, L1062, L1068 | 调试/注册部分 | 软件连接支持 |

**分支路径示例**: `APSecInit()` (L308-452) 内含 6 层嵌套条件编译，构成不同安全协议组合的逻辑树：

```
APSecInit
├── !RT_CFG80211_SUPPORT + DOT11_SAE_SUPPORT → 6G SAE H2E 校验
├── AKM/Cipher 默认填充
├── RT_CFG80211_SUPPORT → GroupCipher 区分 jedi/logan 流程
├── !RT_CFG80211_SUPPORT + DOT11R_FT_SUPPORT → FT AKM 扩展
├── DOT11W_PMF_SUPPORT → APPMFInit()
├── BCN_PROTECTION_SUPPORT → bcn_prot_init()
└── !HOSTAPD_SAE_SUPPORT + DOT11_SAE_SUPPORT → SAE PT 推导
    → WPAMakeRSNIE()
```

---

## 四、完整调用链追踪（分层列表）

### 4.1 函数内部调用拓扑

```
ap_sec.c 中定义的 26 个函数
├── bcn_prot_init()             → hc_get_chip_cap(), MTWF_DBG()
├── show_bcn_prot_dbg_info()    → hc_get_chip_cap(), GetEncryModeStr(), hex_dump_with_lvl(), AsicBssInfoUpdate()
├── APPMFInit()                 → IS_AKM_SAE(), IS_AKM_WPA2PSK(), IS_CIPHER_CCMP128(), SET_CIPHER_BIP_CMAC128() 等 20+ 宏
├── ap_set_wait_sa_query_for_csa() → entry_get(), tr_entry_get(), RTMPSetTimer()
├── csa_timeout_proc()          → entry_get(), MlmeDeAuthAction()
├── APSecInit()                 → SET_AKM_OPEN(), SET_CIPHER_NONE(), APPMFInit(), bcn_prot_init(),
│                                  PD_GET_SAE_CFG_PTR(), sae_pk_init(), sae_derive_pt(), WPAMakeRSNIE()
├── ap_sec_deinit()             → sae_pt_list_deinit(), sae_pk_deinit()
├── ap_key_table_init()         → RTMPInitTimer(), SetWPAPSKKey(), GenRandom(), WpaDeriveGTK(), PMF_DeriveIGTK()
├── ap_set_key_for_sta_rec()    → tr_entry_get(), os_move_mem(), WPAInstallKey()
├── GroupRekeyExec()            → GenRandom(), WpaDeriveGTK(), PMF_DeriveIGTK(), group_key_install()
├── Show_APSecurityInfo_Proc()  → entry_get(), tr_entry_get(), GetAuthModeStr(), GetEncryModeStr()
├── CheckBMCPortSecured()       → entry_get(), tr_entry_get()
├── WpaSend()                   → MacTableLookup(), RTMPToWirelessSta(), MlmeDeAuthAction(), WPABuildPairMsg1()
├── RTMPAddPMKIDCache()         → RTMPSearchPMKIDCache(), NdisMoveMemory()
├── RTMPSearchPMKIDCache()      → MAC_ADDR_EQUAL()
├── RTMPValidatePMKIDCache()    → RTMPSearchPMKIDCache(), RTMPEqualMemory()
├── RTMPMaintainPMKIDCache()    → PD_GET_PMKID_PTR(), OS_SEM_LOCK(), RTMPDeletePMKIDCache()
└── is_rsne_pmkid_cache_match() → WPA_ExtractSuiteFromRSNIE(), RTMPValidatePMKIDCache()
```

### 4.2 跨文件调用链（完整路径追溯）

以下按调用深度分层，列为源文件 → 目标文件路径（相对 `package/mtk/drivers/`）：

#### 层级 1: ap_sec.c 直接调用的模块

```
ap_sec.c
├── common/security/cmm_wpa.c (248974 字节，8033 行)
│   ├── GenRandom()             L1267    — 随机数生成
│   ├── SetWPAPSKKey()          L1645    — PSK → PMK 推导
│   ├── WPAMakeRSNIE()          L2246    — RSN IE 构造
│   ├── WpaDeriveGTK()          L3256    — GMK + GNonce → GTK
│   ├── WPAInstallKey()         L3293    — 密钥安装（调用 HW_ADDREMOVE_KEYTABLE）
│   ├── MlmeDeAuthAction()      L1385    — 管理帧去认证
│   ├── WPABuildPairMsg1()      L?       — EAPOL-Key Msg1 构建
│   └── group_key_install()     L?       — 组密钥硬件安装
│
├── common/security/pmf/pmf.c (81241 字节)
│   └── PMF_DeriveIGTK()        L598     — IGTK/BIGTK 推导
│
├── common/security/wpa3/sae.c (151108 字节)
│   ├── sae_pk_init()           — SAE-PK 初始化
│   ├── sae_derive_pt()         — PT (Password Tuple) 推导
│   ├── sae_pt_list_deinit()    — PT 列表释放
│   └── sae_pk_deinit()         — SAE-PK 释放
│
├── hw_ctrl/hw_ctrl_cmd.c (1500 行)
│   └── WPAInstallKey → HW_ADDREMOVE_KEYTABLE()  L500
│       └── hw_ctrl/hw_ctrl_basic.c
│           └── HwCtrlEnqueueCmd()  L616 — 命令排队
│
├── hw_ctrl/cmm_asic.c (4267 行)
│   └── AsicBssInfoUpdate()     L1501    — BSS 信息推送至 ASIC
│       └── arch_ops->archSetBssid()
│           ├── hw_ctrl/cmm_asic_mt_fw.c
│           │   └── MtAsicSetBssidByFw() L64
│           │       ├── chip/mcu/cmm_fw_uni_cmd.c
│           │       │   └── UniCmdBssInfoUpdate() L1568  ← 统一命令通道 → 固件
│           │       └── (CmdExtBssInfoUpdate)           ← 扩展命令通道 → 固件
│           └── chip/mt7992/mt7992.c  L13362      — ops 注册
│
├── hw_ctrl/hdev_ctrl.c (2507 行)
│   └── hc_get_chip_cap()       L1636    — 获取芯片 capability 结构体（inline）
│
└── include/hdev_ctrl.h         L229     — hc_get_chip_cap 声明
```

#### 层级 2: cmm_wpa.c (安全协议核心) 的调用链

```
cmm_wpa.c (安全核心)
├── SetWPAPSKKey() → crypt_sha2.c (SHA256) / crypt_hmac.c (HMAC)
├── WpaDeriveGTK() → crypt_sha2.c / cmm_aes.c (AES)
├── GenRandom()    → 通过 pAd->os_ops 回调（OS 层随机数）
├── WPAInstallKey()
│   └── HW_ADDREMOVE_KEYTABLE() → hw_ctrl/hw_ctrl_cmd.c
│       └── HwCtrlEnqueueCmd()  → hw_ctrl/hw_ctrl_basic.c
│           └── (命令排队后由 hw_ctrl 线程处理，经 HIF 层发往固件)
└── MlmeDeAuthAction()
    └── (直接调用 Mlme 模块发送 Deauth 帧)
```

#### 层级 3: 硬件/固件通信层（有源码）

```
固件命令发送路径:
HwCtrlEnqueueCmd()  [hw_ctrl_basic.c]
  → 分配 HwCmdQElmt，入队列
  → 唤醒 hw_ctrl 处理线程
  → HwCtrl 线程出队处理后调用 HIF 层
    → chip/mcu/fw_cmd.c / mt_cmd.c
      → (通过 Tx Data / TxCMD 发送至固件)
        → MCU 命令边界（有源码，走 AndesSendCmdMsg） ← 此处为有源码

统一命令路径:
UniCmdBssInfoUpdate()  [cmm_fw_uni_cmd.c]
  → 构造 TLV 格式的命令缓冲区
  → 通过 UniCmd 框架发送
    → chip/mcu/cmm_fw_uni_cmd.c
      → (最终也经 HwCtrl 或直接 HIF 发往固件)
        → MCU 命令边界（有源码，走 AndesSendCmdMsg） ← 此处为有源码
```

---

## 五、有源码确认

### 5.1 未找到定义的外部符号（需核实是否在闭源 obj 中）

通过搜索 `.c` / `.h` 文件，以下符号 **未在任何可读源代码中找到定义**（仅在 `dl/` 中的预编译 `.tar.xz` 包内提供预编译二进制）：

| 符号 | 引用位置 | 可能所在闭源包 |
|---|---|---|
| `HwCtrl_Enqueue_FwCmd` / `hif_send_cmd` | hw_ctrl 队列处理后 | `mt798x-7.6.6.1-src` 中的预编译库 |
| 固件侧处理函数 | 所有 UniCmd/FwCmd 发往固件后 | MTK 有源码固件二进制 |
| `arch_ops` 底层的硬件寄存器访问 | chip/mt7992/ 中若干 ops | 通过 ops 函数指针间接调用 |

### 5.2 有源码示意

```
【开源】                    【边界】              【有源码】
ap_sec.c ──→ cmm_wpa.c ──→ hw_ctrl_cmd.c ──→ HwCtrl 线程 ──→ HIF 驱动 ──→ 固件
                    │          (开源)            (开源)        (预编译*)
                    └──→ hw_ctrl_basic.c
                           (开源)
```
注: `*` — HIF 层代码存在于 `chip/mcu/` 且为开源，但固件是闭源二进制。

### 5.3 dl/ 中的预编译包

```
dl/mt7981_20220425-4c770b-obj.tar.xz      — MT7981 预编译对象（有源码）
dl/mt7981-7.6.7.0-20221209-b9c02f-obj.tar.xz
dl/mt7986-7.6.7.0-20221209-b9c02f-obj.tar.xz
dl/mt798x-7.6.6.1-src.tar.xz              — 源码包（部分开源）
```

---

## 六、关键函数调用链详细追溯表

### 6.1 APSecInit → 密钥推导 → 硬件

```
APSecInit() [L308]
  ├─→ APPMFInit() [L136]              PMF 参数初始化
  ├─→ bcn_prot_init() [L35]           BIGTK 状态初始化
  ├─→ sae_pk_init() / sae_derive_pt() SAE PT 推导
  └─→ WPAMakeRSNIE() [cmm_wpa.c]     构造 RSN IE

ap_key_table_init() [L469]
  ├─→ SetWPAPSKKey() [cmm_wpa.c]      PSK → PMK
  ├─→ GenRandom() [cmm_wpa.c]         GMK / GNonce 生成
  ├─→ WpaDeriveGTK() [cmm_wpa.c]      GMK + GNonce + BSSID → GTK
  └─→ PMF_DeriveIGTK() [pmf.c]        GMK + GNonce + BSSID → IGTK/BIGTK

ap_set_key_for_sta_rec() [L560]
  └─→ WPAInstallKey() [cmm_wpa.c:3293]
       └─→ HW_ADDREMOVE_KEYTABLE() [hw_ctrl_cmd.c:500]
            └─→ HwCtrlEnqueueCmd() [hw_ctrl_basic.c:616]
                 └─→ (HwCtrl 线程处理 → HIF → 固件)  ← 闭源
```

### 6.2 BSS 信息推送链

```
show_bcn_prot_dbg_info() [L59]
  └─→ AsicBssInfoUpdate() [cmm_asic.c:1501]
       └─→ arch_ops->archSetBssid()
            └─→ MtAsicSetBssidByFw() [cmm_asic_mt_fw.c:64]
                 ├─→ [WIFI_UNIFIED_COMMAND] UniCmdBssInfoUpdate() [cmm_fw_uni_cmd.c:1568]
                 │    └─→ (UniCmd → 固件)
                 └─→ [else] CmdExtBssInfoUpdate()
                      └─→ (扩展命令 → 固件)
```

### 6.3 组密钥 Rekey 链

```
GroupRekeyExec() [L661]  (定时器回调)
  ├─→ GenRandom()                    新 GNonce
  ├─→ WpaDeriveGTK()                新 GTK
  ├─→ PMF_DeriveIGTK()              新 IGTK
  └─→ group_key_install() [cmm_wpa.c] → WPAInstallKey → HW_ADDREMOVE_KEYTABLE → HwCtrlEnqueueCmd
```

### 6.4 PMKID 缓存操作链

```
RTMPAddPMKIDCache() → RTMPSearchPMKIDCache() → (PMKID 查找)
RTMPValidatePMKIDCache() → RTMPSearchPMKIDCache()
RTMPMaintainPMKIDCache() → OS_SEM_LOCK → RTMPDeletePMKIDCache → OS_SEM_UNLOCK
is_rsne_pmkid_cache_match() → WPA_ExtractSuiteFromRSNIE() → RTMPValidatePMKIDCache()
```

### 6.5 802.1X EAP 帧链

```
WpaSend() [L1171]
  ├─→ MacTableLookup()               按 MAC 查 STA 表
  ├─→ RTMPToWirelessSta()            发送 EAP 帧到无线 STA
  ├─→ WPABuildPairMsg1() [cmm_wpa.c] 构建 EAPOL-Key Msg1（非 CFG80211 模式）
  └─→ MlmeDeAuthAction() [cmm_wpa.c] 认证失败时去认证
```

---

## 七、条件编译分支逐点映射

### 7.1 `!RT_CFG80211_SUPPORT` 分支 — 内建 WPA 模式

当**未定义** `RT_CFG80211_SUPPORT` 时激活：
- L27-28: `GroupRekeyExec` 定时器构建
- L314-344: 6G SAE H2E 模式校验
- L379-400: FT AKM 扩展（`DOT11R_FT_SUPPORT`）
- L445-450: RSN IE 内容复制到 BCN_RSNE
- L498-554: 完整的内建密钥推导（GTK/IGTK/BIGTK）
- L660-800: `GroupRekeyExec` / `WPAGroupRekeyByWdev`
- L811-813: `APStartRekeyTimer` 启动 Rekey 定时器
- L823-825: `APStopRekeyTimer` 停止定时器
- L837-839: `APReleaseRekeyTimer` 释放定时器
- L1132-1137: `CheckBMCPortSecured` 触发 Rekey
- L1261-1263: `WPABuildPairMsg1` 构建 EAPOL-Key Msg1

### 7.2 `RT_CFG80211_SUPPORT` 分支 — CFG80211 (hostapd) 模式

当**定义** `RT_CFG80211_SUPPORT` 时激活：
- L363-369: GroupCipher 从 hostapd 传递（区分 jedi/logan）
- L614-618: GTK 从 `wdev->Hostapd_GTK` 获取
- 所有 `!RT_CFG80211_SUPPORT` 保护的内建逻辑被跳过

### 7.3 `DOT11W_PMF_SUPPORT` 分支

L30-32: `csa_timeout_proc` 定时器构建  
L135-305: PMF 初始化/CSA SA-Query  
L401-403: APSecInit 中调用 APPMFInit  
L533-543: ap_key_table_init 中 IGTK 推导  
L621-637: ap_set_key_for_sta_rec 中 IGTK 安装  
L721-731: GroupRekeyExec 中 IGTK 重推导  
L851-854: show_security_info 显示 PMF 状态

### 7.4 `BCN_PROTECTION_SUPPORT` 分支

L34-133: bcn_prot_init + show_bcn_prot_dbg_info  
L404-406: APSecInit 中调用 bcn_prot_init  
L544-551: ap_key_table_init 中 BIGTK 推导  
L638-648: ap_set_key_for_sta_rec 中 BIGTK 安装  
L732-741: GroupRekeyExec 中 BIGTK 重推导  
L940-942: show_security_info 显示 BCN_PROT_EN

### 7.5 `DOT1X_SUPPORT` 分支（L1154-1551）

整个后半文件 398 行都在此条件中：
- WpaSend（802.1X 帧转发）
- RTMPAddPMKIDCache / RTMPSearchPMKIDCache / RTMPSearchPMKIDCacheForSTA
- RTMPSearchPMKIDCacheByPmkId / RTMPValidatePMKIDCache / RTMPDeletePMKIDCache
- RTMPMaintainPMKIDCache / is_rsne_pmkid_cache_match

### 7.6 其他条件分支

| 符号 | 出现位置 | 上下文 |
|---|---|---|
| `OCE_SUPPORT` | L181-196 | APPMFInit 中 OCE 强制开启 MFPC |
| `HOSTAPD_SAE_SUPPORT` | L407-441 | SAE PT / SAE-PK 在非 hostapd 模式 |
| `SW_CONNECT_SUPPORT` | L587-590, L876-989, L1060-1069 | 软件 STA 连接（A4/A6） |
| `WSC_AP_SUPPORT` | L1273-1279 | WpaSend 中 WSC 通知 |
| `A4_CONN` | L750-753 | GroupRekeyExec 跳过 A4 连接 |

---

## 八、汇总表

| 类别 | 内容 |
|---|---|
| **文件总行数** | 1551 行 |
| **定义的函数** | 26 个（含 2 个 static） |
| **条件编译符号** | 9 个（RT_CFG80211_SUPPORT, DOT11W_PMF_SUPPORT, BCN_PROTECTION_SUPPORT, DOT1X_SUPPORT, DOT11_SAE_SUPPORT, DOT11R_FT_SUPPORT, OCE_SUPPORT, SW_CONNECT_SUPPORT, HOSTAPD_SAE_SUPPORT） |
| **条件编译区域数** | 约 45 处独立 `#if`/`#ifdef` 块 |
| **直接跨文件调用** | 5 个外部模块：cmm_wpa.c / pmf.c / sae.c / hw_ctrl_cmd.c / cmm_asic.c / hdev_ctrl.c |
| **最深调用链** | 6 层：ap_sec.c → cmm_wpa.c → hw_ctrl_cmd.c → hw_ctrl_basic.c → HIF → **固件(有源码)** |
| **函数指针间接层** | arch_ops (ArchSetBssid/SetStaRec 等) — 芯片级多态 |
| **有源码** | HwCtrlEnqueueCmd 出队后的 HIF/固件通信；固件本身是闭源二进制 |
| **开源安全算法** | SHA256/HMAC/AES/CMAC (crypt_*.c) — 全部开源 |
| **AP 调用者** | ap.c / ap_cfg.c / ap_mlme.c / cfg80211_ap.c / cfg80211drv.c / cfg80211_inf.c 等 |
| **调试接口** | Show_APSecurityInfo_Proc (procfs), show_bcn_prot_dbg_info |

---

## 九、有源码详细说明

### 9.1 边界点 1: 密钥安装 → 硬件写入

```
WPAInstallKey() [cmm_wpa.c:3293]       ← 开源
  └── HW_ADDREMOVE_KEYTABLE() [hw_ctrl_cmd.c:500]  ← 开源
       └── HwCtrlEnqueueCmd() [hw_ctrl_basic.c:616] ← 开源
            └── (hw_ctrl 线程处理)                   ← 开源
                 └── (HIF -> 固件命令)                ← 固件闭源
```

### 9.2 边界点 2: BSS 信息 → 固件

```
AsicBssInfoUpdate() [cmm_asic.c:1501]   ← 开源
  └── arch_ops->archSetBssid()          ← 函数指针
       └── MtAsicSetBssidByFw() [cmm_asic_mt_fw.c:64]  ← 开源
            └── UniCmdBssInfoUpdate() [cmm_fw_uni_cmd.c:1568]  ← 开源
                 └── (固件命令发送)                    ← 固件闭源
```

### 9.3 边界点 3: 硬件寄存器读写

所有对硬件寄存器的直接读写通过 `mt_io_ops` 函数指针表（在 `hdev_ctrl.c` 中获取），其具体实现注册在 `chip/mt7992/mt7992.c` 中，最终调用 Linux 内核的 `ioremap`/`readl`/`writel`，这部分完全开源。

### 9.4 闭源组件清单

| 组件 | 形式 | 位置 |
|---|---|---|
| MTK 固件二进制 | `.bin` | `package/mtk/firmware/` 或由 dl 包提供 |
| HIF 固件接口部分封装 | 预编译 `.o` | `dl/mt798x-7.6.6.1-src.tar.xz` 可能含有源码 |
| WAR (warp) 模块 | 预编译 `.o` | `dl/warp_*` |
| 部分芯片初始化代码 | 预编译 `.o` | `dl/mt7981_*`, `dl/mt7986_*` |

---

## 十、潜在问题 / 设计注意事项

1. **`HC_GET_CHIP_CAP` 双重路径**: `hc_get_chip_cap()` 在 `hdev_ctrl.c` 中是 inline 函数，但在 `mt_hwifi` 副本中有 extern 声明，构建时需要确保 ODR 不冲突。
2. **CFG80211 模式下的密钥路径**: 当 `RT_CFG80211_SUPPORT` 定义时，GTK 从 `wdev->Hostapd_GTK` 拷贝而非自行推导（L615-618），这意味着外部 hostapd 必须负责 GTK 生成。
3. **SAE PT 只在 !HOSTAPD_SAE_SUPPORT 路径**: L407-441 的 SAE PT 推导被 `#ifndef HOSTAPD_SAE_SUPPORT` 保护，hostapd 模式下由 hostapd 完成 PT 推导。
4. **BIGTK 密钥索引切换**: GroupRekeyExec 中 BIGTK key_idx 在 6↔7 间切换（L736），索引使用 `get_bigtk_table_idx()` 而非固定的 0/1——需要确保此函数在大数据流下正确。
5. **PMKID 缓存锁**: `RTMPMaintainPMKIDCache` 使用 `OS_SEM_LOCK` 保护 PMKID 缓存（L1516/L1527），但 `RTMPAddPMKIDCache` / `RTMPDeletePMKIDCache` 本身未加锁，需要调用者保证并发安全。

---

*追溯结束。生成日期: 2026-07-11*
