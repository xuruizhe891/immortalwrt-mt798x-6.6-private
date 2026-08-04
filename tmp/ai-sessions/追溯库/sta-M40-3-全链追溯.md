# sta-M40-3 — 全链追溯报告

**追溯时间**: 2026-07-11  
**源文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/sta/`  
**目标文件**: `auth_rsp.c` (135 行) + `sanity.c` (628 行)  
**构建入口**: `sta/rules.mk`（列出 6 个 .o：sanity、sta、sta_cfg、sta_data、sta_sec、wpa；**auth_rsp.c 未在 rules.mk 中**）

---

## 1. auth_rsp.c（135 行）

### 1.1 文件状态
- **构建归属**: 未出现在 `sta/rules.mk` 中 → 源码仅供阅读参考，实际由闭源 OBJ 提供或通过其他路径编译
- **包含头文件**: `rt_config.h` 链式包含 `rtmp.h` → `rtmp_def.h` 等
- **依赖符号数量**: 5 个外部函数 + 4 个宏/内联

### 1.2 逐行阅读阶段报告

| 行区间 | 内容 | 说明 |
|--------|------|------|
| 1-27 | 版权 + 文件注释 + `#include "rt_config.h"` | MediaTek 专有许可，历史源自 RT2560 |
| 28-39 | `AuthRspStateMachineInit()` 注释块 | IRQL = PASSIVE_LEVEL |
| 40-54 | **开**: `AuthRspStateMachineInit()` | 调用 `StateMachineInit()` + 2× `StateMachineSetAction()` |
| 55-63 | `PeerDeauthAction()` 注释块 | IRQL = DISPATCH_LEVEL |
| 64-135 | **开**: `PeerDeauthAction()` | 完整函数体 |

### 1.3 函数内调用链（全展开）

```
PeerDeauthAction (auth_rsp.c:64) [OPEN]
│
├─ GetStaCfgByWdev(pAd, Elem->wdev) [CLOSED — rtmp.h:12678 声明, 无源码实现]
│     Declaration: rtmp.h line 12678
│     └─ 返回值 PSTA_ADMIN_CONFIG (struct _STA_ADMIN_CONFIG *)
│
├─ PeerDeauthSanity(pAd, Msg, MsgLen, Addr1, Addr2, Addr3, &Reason)
│     [OPEN — common/cmm_sanity.c:1954]
│     ├─ COPY_MAC_ADDR × 3 → MEMCPY (C 内建)
│     └─ NdisMoveMemory → memmove (C 内建)
│
├─ INFRA_ON(pStaCfg) [MACRO — rtmp.h:1132]
│     └─ STA_STATUS_TEST_FLAG(pStaCfg, fSTA_STATUS_INFRA_ON)
│       └─ 位测试 (C 内建)
│
├─ MAC_ADDR_EQUAL() [MACRO — rtmp.h:1231]
│     └─ RTMPEqualMemory → memcmp (C 内建)
│
├─ // 条件编译分支 DOT11R_FT_SUPPORT (line 86-89)
│     ├─ pStaCfg->Dot11RCommInfo.bInMobilityDomain
│     └─ pStaCfg->Dot11RCommInfo.FtRspSuccess
│     [两者均在 OPEN struct _STA_ADMIN_CONFIG 中定义，位于 rtmp.h]
│
├─ RTMPSendWirelessEvent(pAd, ...) [MACRO — rtmp_def.h:2581]
│     └─ RtmpOsSendWirelessEvent() [OPEN — os/linux/rt_linux.c:817]
│         └─ RtmpDrvSendWirelessEvent() [OPEN — common/sys_log.c:128]
│            └─ 内核 wireless_event 上报（wext / nl80211）
│
├─ LinkDown(pAd, TRUE, wdev, Elem) [OPEN — common/fsm/sta_mgmt_cntl.c:3708]
│     └─ （内部再调用 GetStaCfgByWdev → CLOSED, 以及大量 OPEN 状态机操作）
│
└─ IterateOnBssTab(pAd, wdev) [OPEN — common/fsm/sta_mgmt_cntl.c:3732]
      └─ BSS 表迭代 + 重新发起扫描连接
```

### 1.4 开有源码汇总（auth_rsp.c）

| 符号 | 状态 | 位置 |
|------|------|------|
| `AuthRspStateMachineInit` | **OPEN** | auth_rsp.c:40 — 本文件定义 |
| `PeerDeauthAction` | **OPEN** | auth_rsp.c:64 — 本文件定义 |
| `StateMachineInit` | **OPEN** | common/mlme.c:6224 |
| `StateMachineSetAction` | **OPEN** | common/mlme.c |
| `Drop` (默认状态机函数) | **OPEN** | common/mlme.c |
| `PeerDeauthSanity` | **OPEN** | common/cmm_sanity.c:1954 |
| `GetStaCfgByWdev` | **CLOSED** | 仅声明 rtmp.h:12678，无源码实现 |
| `LinkDown` | **OPEN** | common/fsm/sta_mgmt_cntl.c:3708 |
| `IterateOnBssTab` | **OPEN** | common/fsm/sta_mgmt_cntl.c:3732 |
| `RTMPSendWirelessEvent` | **OPEN** (宏) | rtmp_def.h → rt_linux.c → sys_log.c |
| `MAC_ADDR_EQUAL` | **OPEN** (宏) | rtmp.h → memcmp |
| `INFRA_ON` | **OPEN** (宏) | rtmp.h:1132 |

---

## 2. sanity.c（628 行）

### 2.1 文件状态
- **构建归属**: 在 `sta/rules.mk` 中作为 `sanity.o` → **OPEN 编译**
- **包含头文件**: `rt_config.h` + `ft/ft.h` (条件 DOT11R_FT_SUPPORT)
- **全局变量引用**: 6 个 extern OUI 数组（CISCO_OUI, WPA_OUI, RSN_OUI 等）
- **函数定义数**: 3 个（`MlmeStartReqSanity`, `PeerAssocRspSanity`, `GetTimBit`）

### 2.2 逐行阅读报告（每 100 行 + 每 300 行中间报告）

| 行区间 | 内容摘要 | 关键符号 | 开/闭 |
|--------|----------|----------|-------|
| **1-49** | 版权、注释、头文件、extern OUI 声明、`MlmeStartReqSanity` 函数头 | 仅 NdisMoveMemory | OPEN |
| **50-69** | `MlmeStartReqSanity` 函数体（20 行简单校验） | SsidLen 检查 + memmove | OPEN |
| **70-99** | `PeerAssocRspSanity` 函数头 + 局部变量声明 | GetStaCfgByWdev → **CLOSED** | **BOUNDARY** |
| **100-199** | 帧长校验、CapInfo/Status/AID 拷贝、Supported Rates 解析 | parse_support_rate_ie → OPEN | OPEN |
| **200-299** | IEs 循环：HT_CAP、HT_OP、SEC_CH、VHT_CAP、VHT_OP（条件 DOT11_N_SUPPORT） | parse_ht_cap_ie 等 → OPEN | OPEN |
| **300-399** | IE_VENDOR_SPECIFIC：MAP R2、WME EDCA 解析、MWDS | map_check_cap_ie → OPEN + 内联 WME 解析 | OPEN |
| **400-499** | IE_RSN、IE_RSNXE、IE_EXT_CAP、IE_WLAN_EXTENSION（HE/EHT/OWE） | parse_rsn_ie → OPEN, parse_he_assoc_rsp_ies → OPEN, eht_get_ies → OPEN, os_zero_mem → OPEN | OPEN |
| **500-563** | RNR IE + FT MIC 校验尾部 + return TRUE | entry_get → OPEN, FT_CalculateMIC → OPEN, hex_dump → OPEN | OPEN |
| **564-628** | `GetTimBit` 函数（TIM 元素解析） | 纯指针运算 + 位操作 | OPEN |

### 2.3 中间报告（每 300 行）

**行 300（～IE_VENDOR_SPECIFIC 处理完毕）：**
- 累计处理了 SuppRates、HT/VHT、Vendor(WME/MAP/MWDS)
- 开边界：`map_check_cap_ie`（feature/map/map.c:190）检查 MAP Cap IE
- 外部依赖：`GetStaCfgByWdev` 已标记 **CLOSED**
- 条件编译活跃分支：DOT11_N_SUPPORT、DOT11_VHT_AC、CONFIG_MAP_SUPPORT、MWDS

**行 500（～EHT RNR IE 处理完毕）：**
- 累计处理了 RSN/RSNXE、EXT_CAP、WLAN_EXTENSION(HE/EHT/OWE)
- 新增 OPEN 分支：DOT11_HE_AX（mgmt_he.c）、DOT11_EHT_BE（mgmt_eht.c）、CONFIG_OWE_SUPPORT
- 待处理：FT MIC 验证（行 524-561）

### 2.4 函数内调用链（`PeerAssocRspSanity` 主路径）

```
PeerAssocRspSanity (sanity.c:82) [OPEN — 整函数 482 行]
│
├─ GetStaCfgByWdev(pAd, wdev) [CLOSED — 见上]
│
├─ // 802.11 帧头解析
│     COPY_MAC_ADDR(pAddr2, pFrame->Hdr.Addr2) → memcpy
│     NdisMoveMemory × 3 → memmove (CapInfo, Status, AID)
│
├─ // Supported Rates (line 154-175)
│     parse_support_rate_ie(rate, eid) [OPEN — cmm_info_element.c:1730]
│
├─ // IE 循环 while(remain_ie_len >= 2)
│     │
│     ├─ IE_EXT_SUPP_RATES:
│     │     parse_support_ext_rate_ie() [OPEN — cmm_info_element.c:1762]
│     │
│     ├─ IE_HT_CAP [DOT11_N_SUPPORT]:
│     │     parse_ht_cap_ie() [OPEN — cmm_info_element.c:1725]
│     │     + NdisMoveMemory → memmove
│     │
│     ├─ IE_ADD_HT [DOT11_N_SUPPORT]:
│     │     parse_ht_info_ie() [OPEN — cmm_info_element.c:1685]
│     │
│     ├─ IE_SECONDARY_CH_OFFSET [DOT11_N_SUPPORT]:
│     │     parse_sec_ch_offset_ie() [OPEN — cmm_info_element.c:1690]
│     │
│     ├─ IE_VHT_CAP [DOT11_N_SUPPORT + DOT11_VHT_AC]:
│     │     [内联 memmove + BE/LE swap]
│     │
│     ├─ IE_VHT_OP [DOT11_N_SUPPORT + DOT11_VHT_AC]:
│     │     [内联 memmove + BE/LE swap]
│     │
│     ├─ IE_VENDOR_SPECIFIC:
│     │     ├─ map_check_cap_ie() [OPEN — feature/map/map.c:190] [CONFIG_MAP_SUPPORT]
│     │     ├─ WME EDCA 解析 (内联 30 行)
│     │     └─ [MWDS] wps_ie_flag 设置
│     │
│     ├─ IE_FT_MDIE [DOT11R_FT_SUPPORT]:
│     │     parse_md_ie() [OPEN — cmm_info_element.c:1705]
│     │
│     ├─ IE_FT_FTIE [DOT11R_FT_SUPPORT]:
│     │     parse_ft_ie() [OPEN — cmm_info_element.c:1700]
│     │     FT_FillFtIeInfo() [OPEN — feature/ft/ft.c:2505]
│     │
│     ├─ IE_RSN:
│     │     parse_rsn_ie() [OPEN — cmm_info_element.c:1715]
│     │
│     ├─ IE_RSNXE:
│     │     [内联 memmove]
│     │
│     ├─ IE_EXT_CAPABILITY:
│     │     [内联 memmove + min() 截断]
│     │
│     └─ IE_WLAN_EXTENSION:
│           ├─ parse_he_assoc_rsp_ies() [OPEN — protocol/ax/mgmt_he.c:2041] [DOT11_HE_AX]
│           ├─ eht_get_ies() [OPEN — protocol/be/mgmt_eht.c:1898] [DOT11_EHT_BE]
│           ├─ [CONFIG_OWE_SUPPORT] ECDH IE 处理
│           │     os_zero_mem() [OPEN — os/linux/rt_linux.c:3153]
│           └─ EID_EXT_EHT_MULTI_LINK / CAPS / OP [DOT11_EHT_BE]
│
├─ // 后续处理 (after loop)
│     ├─ EID_REDUCED_NEIGHBOR_REPORT [DOT11_EHT_BE]:
│     │     NdisMoveMemory → memmove
│     │
│     └─ // FT MIC 验证 [DOT11R_FT_SUPPORT, line 524-561]:
│           entry_get(pAd, MCAST_WCID) [OPEN — mgmt_entrytb.c:4190]
│           FT_CalculateMIC() [OPEN — feature/ft/ft.c:3261]
│           RTMPEqualMemory() → memcmp
│           hex_dump() [OPEN — common/dump.c:90]
│
└─ return TRUE
```

### 2.5 条件编译分支完整读表

| 编译控制宏 | 行号 | 分支影响 | 内嵌深度 |
|------------|------|----------|----------|
| `DOT11R_FT_SUPPORT` | 106, 176, 338, 369, 403, 420, 524 | FT 相关变量/IE/MIC 校验 | 7 处 |
| `CONFIG_MAP_SUPPORT` | 109, 291 | MAP 属性变量 / IE 识别 | 2 处 |
| `MAP_R2` | 111, 293 | MAP R2 profile + vid | 嵌套 |
| `DOT11_N_SUPPORT` | 203, 288 | HT/VHT IE 组 | 1 个大块 |
| `DOT11_VHT_AC` | 245, 287 | VHT_CAP / VHT_OP | 嵌套在 N 内 |
| `CFG_BIG_ENDIAN` | 249, 257, 273 | VHT 字段字节序交换 | 嵌套在 VHT 内 |
| `MWDS` | 331 | WPS IE flag 设置 | 1 处 |
| `DOT11_HE_AX` | 450 | `parse_he_assoc_rsp_ies` | 1 处 |
| `DOT11_EHT_BE` | 453, 479, 494 | EHT IE + RNR | 3 处 |
| `CONFIG_OWE_SUPPORT` | 460 | ECDH public key 复制 | 1 处 |

**总共 10 个条件编译宏控制分支**，全部分支均已在上方读全。

### 2.6 开有源码汇总（sanity.c）

| 符号 | 状态 | 位置 |
|------|------|------|
| `MlmeStartReqSanity` | **OPEN** | sanity.c:49 — 本文件定义 |
| `PeerAssocRspSanity` | **OPEN** | sanity.c:82 — 本文件定义 |
| `GetTimBit` | **OPEN** | sanity.c:575 — 本文件定义 |
| `GetStaCfgByWdev` | **CLOSED** | 仅声明 rtmp.h:12678 |
| `parse_support_rate_ie` | **OPEN** | common/cmm_info_element.c:1730 |
| `parse_support_ext_rate_ie` | **OPEN** | common/cmm_info_element.c:1762 |
| `parse_ht_cap_ie` | **OPEN** | common/cmm_info_element.c:1725 |
| `parse_ht_info_ie` | **OPEN** | common/cmm_info_element.c:1685 |
| `parse_sec_ch_offset_ie` | **OPEN** | common/cmm_info_element.c:1690 |
| `parse_md_ie` | **OPEN** | common/cmm_info_element.c:1705 |
| `parse_ft_ie` | **OPEN** | common/cmm_info_element.c:1700 |
| `parse_rsn_ie` | **OPEN** | common/cmm_info_element.c:1715 |
| `parse_he_assoc_rsp_ies` | **OPEN** | protocol/ax/mgmt_he.c:2041 |
| `eht_get_ies` | **OPEN** | protocol/be/mgmt_eht.c:1898 |
| `map_check_cap_ie` | **OPEN** | feature/map/map.c:190 |
| `FT_FillFtIeInfo` | **OPEN** | feature/ft/ft.c:2505 |
| `FT_CalculateMIC` | **OPEN** | feature/ft/ft.c:3261 |
| `entry_get` | **OPEN** (INLINE) | common/mgmt/mgmt_entrytb.c:4190 |
| `hex_dump` | **OPEN** | common/dump.c:90 |
| `os_zero_mem` | **OPEN** | os/linux/rt_linux.c:3153 |
| `NdisMoveMemory` | **OPEN** (宏) | os/rt_linux.h → memmove |
| `NdisZeroMemory` | **OPEN** (宏) | os/rt_linux.h → memset |
| `NdisEqualMemory` | **OPEN** (宏) | os/rt_linux.h → memcmp |
| `RTMPEqualMemory` | **OPEN** (宏) | os/rt_none.h → memcmp |

---

## 3. 两文件跨边界总结表

### 3.1 调用层次总图

```
[Kernel/userspace boundary]
  │
  ├─ cfg80211 / wext 接口  [OPEN — os/linux/cfg80211/]
  │
  ├─ sta/ 层（当前追溯目标）
  │   ├─ auth_rsp.c ──────── PeerDeauthAction [OPEN]
  │   │                        └── PeerDeauthSanity [OPEN — cmm_sanity.c]
  │   │
  │   └─ sanity.c ────────── PeerAssocRspSanity [OPEN]
  │                            ├── parse_*_ie 系列 [OPEN × 11]
  │                            ├── FT 系列 [OPEN × 3]
  │                            ├── MAP HE EHT 系列 [OPEN × 3]
  │                            └── GetStaCfgByWdev [★★★ CLOSED BINARY ★★★]
  │
  ├─ common/ 层 [大部分 OPEN]
  │   ├── cmm_sanity.c
  │   ├── cmm_info_element.c
  │   ├── mlme.c (StateMachine)
  │   ├── fsm/sta_mgmt_cntl.c (LinkDown, IterateOnBssTab)
  │   ├── sys_log.c (RtmpDrvSendWirelessEvent)
  │   └── dump.c (hex_dump)
  │
  ├─ protocol/ 层 [OPEN]
  │   ├── ax/mgmt_he.c (HE IE)
  │   └── be/mgmt_eht.c (EHT IE)
  │
  ├─ feature/ 层 [OPEN]
  │   ├── ft/ft.c (FT_CalculateMIC, FT_FillFtIeInfo)
  │   └── map/map.c (map_check_cap_ie)
  │
  ├─ os/linux/ 层 [OPEN — Linux 内核适配]
  │   └── rt_linux.c (RtmpOsSendWirelessEvent, os_zero_mem)
  │
  └─ **CLOSED BINARY** (dl/*-obj.tar.xz)
        ├── GetStaCfgByWdev
        ├── GetAssociatedAPByWdev
        └── (以及其他 rtmp.h 声明但无源码实现的函数)
```

### 3.2 统计数据

| 指标 | auth_rsp.c | sanity.c | 合计 |
|------|-----------|---------|------|
| 文件总行数 | 135 | 628 | **763** |
| OPEN 函数定义 | 2 | 3 | **5** |
| 调用的外部函数 | 9 | ~18 | **~27** |
| 其中 CLOSED BINARY | 1 (GetStaCfgByWdev) | 1 (GetStaCfgByWdev) | **1**（两文件共享） |
| 条件编译宏分支 | 1 (DOT11R_FT) | 10 | **11** |
| 头文件依赖链深度 | 1 (rt_config.h) | 2 (rt_config.h + ft/ft.h) | — |

### 3.3 关键发现

1. **唯一有源码符号**: `GetStaCfgByWdev()` — 两文件均依赖此函数从 `wifi_dev` 获取 STA 管理配置结构体指针 `PSTA_ADMIN_CONFIG`。声明在 `include/rtmp.h:12678`，无源码实现，必在 `dl/mt798x-*-obj.tar.xz` 闭源二进制中。

2. **`auth_rsp.c` 的编译矛盾**: 源码完整存在于 `sta/` 目录，但 `sta/rules.mk` 并未将其加入 `obj_sta` 列表。这意味着该文件要么作为参考源码，要么在闭源 OBJ 中已包含编译好的版本。

3. **IE 解析全链路可见**: 从 SuppRates → HT → VHT → HE → EHT 完整链路全部在 OPEN 源码中（`cmm_info_element.c` → `mgmt_he.c` → `mgmt_eht.c`），不涉及闭源。

4. **FT (802.11r) 全链路在 OPEN 中**: FT IE 解析、FTIE 信息填充、MIC 计算（AES-CMAC）全部在 OPEN 源码 `feature/ft/ft.c` 中。

5. **无线事件上报链全 OPEN**: `RTMPSendWirelessEvent` 宏展开为 `RtmpOsSendWirelessEvent`（OS 适配层）+ `RtmpDrvSendWirelessEvent`（驱动公共层），均在 OPEN 源码中。

6. **条件编译最复杂处**: `PeerAssocRspSanity` 内部的 `IE_WLAN_EXTENSION` case（line 446-491）同时受 DOT11_HE_AX、DOT11_EHT_BE、CONFIG_OWE_SUPPORT 三个宏控制，是条件编译嵌套最密集的区域。
