# 全链追溯报告：`ap_profile.c`

> **文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/ap_profile.c`
> **总行数**: 2510
> **读取日期**: 2026-07-11
> **SDK版本**: mt_wifi7 (MediaTek WiFi7 AP Driver)

---

## 一、文件结构总览

### 1.1 编译守卫

```
#if !defined(CONFIG_PROFILE_OFF)          ← 最外层：Profile读取总开关
  └─ #ifdef CONFIG_AP_SUPPORT              ← AP模式编译开关（顶层层）
```

文件底部：`#endif /* CONFIG_AP_SUPPORT */` → `#endif /* !CONFIG_PROFILE_OFF */`

### 1.2 包含头文件

仅 `#include "rt_config.h"` — 该头文件是 MTK SDK 的核心聚合头，会包含所有模块的声明。

---

## 二、函数定义清单（21个函数）

| # | 行号 | 可见性 | 函数名 | 条件编译 | 用途 |
|---|------|--------|--------|----------|------|
| 1 | 28 | `extern` | `rtmp_read_acl_parms_from_file` | `#ifdef CONFIG_AP_SUPPORT` | 读取 ACL(Access Control List) 参数 |
| 2 | 152 | `static` | `rtmp_read_ap_edca_from_file` | — | 读取 AP EDCA 参数(内联) |
| 3 | 281 | `static` | `rtmp_read_bss_edca_from_file` | — | 读取 BSS EDCA 参数(内联) |
| 4 | 413 | `extern` | `rtmp_read_ap_wmm_parms_from_file` | — | 读取 WMM 参数(主入口) |
| 5 | 661 | `extern` | `BndStrgSetProfileParam` | `#ifdef BAND_STEERING` | 读取 Band Steering 参数 |
| 6 | 690 | `extern` | `rtmp_read_ids_from_file` | `#ifdef IDS_SUPPORT` | 读取 IDS(入侵检测) 参数 |
| 7 | 766 | `extern` | `rtmp_read_wds_from_file` | `#ifdef WDS_SUPPORT` | 读取 WDS 参数 |
| 8 | 990 | `static` | `rtmp_read_mld_group_idx_from_file` | `#ifdef DOT11_EHT_BE` | 读取 MLD Group 索引 |
| 9 | 1029 | `static` | `rtmp_reset_mld_group` | `#ifdef DOT11_EHT_BE` | 重置 MLD Group |
| 10 | 1048 | `static` | `rtmp_read_mld_addr_from_file` | `#ifdef DOT11_EHT_BE` | 读取 MLD MAC 地址 |
| 11 | 1097 | `static` | `rtmp_read_tid_mapping_from_file` | `#ifdef DOT11_EHT_BE` | 读取 TID Mapping |
| 12 | 1122 | `extern` | `read_ap_eht_config_from_file` | `#ifdef DOT11_EHT_BE` | 读取 EHT(WiFi7) 配置（主入口） |
| 13 | 1587 | `extern` | `rtmp_read_vow_parms_from_file` | `#ifdef VOW_SUPPORT` | 读取 VOW(Voice over WiFi) 参数 |
| 14 | 2127 | `extern` | `rtmp_read_igmp_snoop_from_file` | `#ifdef IGMP_SNOOP_SUPPORT` | 读取 IGMP Snooping 参数 |
| 15 | 2180 | `extern` | `ReadSRMeshUlModeParameterFromFile` | `#ifdef CONFIG_MAP_SUPPORT` | 读取 SR Mesh UL 模式 |
| 16 | 2197 | `extern` | `ReadMapParameterFromFile` | `#ifdef CONFIG_MAP_SUPPORT` | 读取 MAP 参数 |
| 17 | 2260 | `extern` | `ReadMboParameterFromFile` | `#ifdef MBO_SUPPORT` | 读取 MBO 参数 |
| 18 | 2312 | `extern` | `rtmp_read_MWDS_from_file` | `#ifdef MWDS` | 读取 MWDS 参数 |
| 19 | 2363 | `extern` | `read_red_parms_from_file` | `#ifdef CFG_RED_SUPPORT` | 读取 RED(Random Early Detection) 参数 |
| 20 | 2388 | `extern` | `RRM_ReadParametersFromFile` | `#ifdef DOT11K_RRM_SUPPORT` | 读取 802.11k RRM 参数 |
| 21 | 2455 | `extern` | `WNM_ReadParametersFromFile` | `#ifdef CONFIG_DOT11V_WNM` | 读取 802.11v WNM 参数 |

---

## 三、条件编译全分支展开

### 3.1 `#ifdef IDS_SUPPORT` (行688–763)

```c
// 启用时：
//   rtmp_read_ids_from_file() 读取：IdsEnable, AuthFloodThreshold,
//   AssocReqFloodThreshold, ReassocReqFloodThreshold, ProbeReqFloodThreshold,
//   DisassocFloodThreshold, DeauthFloodThreshold, EapReqFloodThreshold,
//   DataFloodThreshold
// 禁用时：整个函数编译为无
```

### 3.2 `#ifdef WDS_SUPPORT` (行765–987)

```c
// 启用时：rtmp_read_wds_from_file() 读取 WDS 五项参数
//   子条件：DOT11_N_SUPPORT → HTMIX/GREENFIELD 模式
//           DOT11_VHT_AC    → VHT 模式
//           DOT11_HE_AX     → HE 模式
//           WDS_VLAN_SUPPORT → WDS_VLANID
// 禁用时：整段跳过
```

### 3.3 `#ifdef DOT11_EHT_BE` (行989–1584)

```c
// 启用时：read_ap_eht_config_from_file() 读取 EHT 配置参数
//   内部函数：
//     static rtmp_read_mld_group_idx_from_file()    — MldGroup
//     static rtmp_reset_mld_group()                 — 复位 MLD
//     static rtmp_read_mld_addr_from_file()          — MldAddrN
//     static rtmp_read_tid_mapping_from_file()       — TidMapping
//   EHT 参数（23个）：EHT_ApNsepPriAccess, EHT_ApOmCtrl, EHT_ApTxopSharing,
//     EHT_ApRestrictedTwt, EHT_ApScsTraffic, EHT_ApMsdPres/Dur/OfdmEdThr/MaxTxop,
//     EHT_ApEmlsr_mr, EHT_ApEmlsr_mr_trans_to, EHT_ApEmlsr_mr_OMN,
//     EHT_ApBw, EHT_ApTxNss, EHT_ApRxNss, EHT_MaxMcs, EHT_ApDisSubChBitMap,
//     EHT_ApT2lmNegoSupport (×4 BSS)
//   子条件：
//     WIFI_TWT_SUPPORT → EHT_ApRestrictedTwt 块
//       DOT11_HE_AX    → he_twt_support 回写逻辑
//     CONFIG_STA_SUPPORT → EHT_ApcliT2lmNegoSupport
// 禁用时：整个代码块被跳过
```

### 3.4 `#ifdef UAPSD_SUPPORT` (行606–657)

```c
// 启用时：
//   嵌套子条件：APCLI_SUPPORT → ApCliUAPSDCapable 回写
// 禁用时：UAPSDCapable 整段跳过
```

### 3.5 `#ifdef VOW_SUPPORT` (行1586–2124)

```c
// 启用时：rtmp_read_vow_parms_from_file() 读取约40个 VOW 参数
//   子条件：无特殊嵌套
// 禁用时：整个函数跳过
```

### 3.6 `#ifdef IGMP_SNOOP_SUPPORT` (行2126–2177)

```c
// 启用时：rtmp_read_igmp_snoop_from_file()
//   子条件：IGMP_TVM_SUPPORT → TVMode 扩展解析
// 禁用时：跳过
```

### 3.7 `#ifdef CONFIG_MAP_SUPPORT` (行2179–2257)

```c
// 启用时：
//   ReadSRMeshUlModeParameterFromFile()
//     CFG_SUPPORT_FALCON_SR → SRMeshUlMode
//   ReadMapParameterFromFile()
//     EM_PLUS_SUPPORT → MapStatsDisable
//     CONFIG_MAP_3ADDR_SUPPORT → MapAccept3Addr
//     APCLI_SUPPORT + ROAMING_ENHANCE_SUPPORT → bRoamingEnhance
//     CONFIG_RCSA_SUPPORT → bRCSAEn
// 禁用时：跳过
```

### 3.8 `#ifdef MBO_SUPPORT` (行2259–2309)

```c
// 启用时：ReadMboParameterFromFile()
//   CONFIG_STA_SUPPORT → STA-side MboSupport
// 禁用时：跳过
```

### 3.9 `#ifdef MWDS` (行2311–2360)

```c
// 启用时：rtmp_read_MWDS_from_file()
//   CONFIG_AP_SUPPORT → ApMWDS
//   APCLI_SUPPORT → ApCliMWDS
// 禁用时：跳过
```

### 3.10 `#ifdef DOT11K_RRM_SUPPORT` (行2387–2452)

```c
// 启用时：RRM_ReadParametersFromFile()
//   CONFIG_AP_SUPPORT → AP RRMEnable
//   CONFIG_STA_SUPPORT → STA RRMEnable
//   RegDomain 解析 (Global/Local)
// 禁用时：跳过
```

### 3.11 `#ifdef CONFIG_DOT11V_WNM` (行2454–2506)

```c
// 启用时：WNM_ReadParametersFromFile()
//   CONFIG_AP_SUPPORT → AP WNMEnable
//   CONFIG_STA_SUPPORT → STA WNMEnable
// 禁用时：跳过
```

---

## 四、调用链追迹（外部函数 → 有源码）

### 4.1 调用链标记规则

| 标记 | 含义 |
|------|------|
| [正确] **OS** | 操作系统抽象层（Linux内核 API 封装） |
| [正确] **SDK-OPEN** | MediaTek SDK 开源 C 文件中的函数 |
| [警告] **SDK-CFG** | 配置层函数，仅写 struct 字段，不开源风险 |
| [红] **HW-CTRL** | 有源码：调用硬件寄存器 / MCU 固件接口 |
| [红] **FW** | 直接下发固件命令 |

### 4.2 完整调用链

#### 函数 1: `rtmp_read_acl_parms_from_file` (行28)

```
ap_profile.c:28 rtmp_read_acl_parms_from_file()
  ├─ snprintf()                            [正确] OS (Linux kernel)
  ├─ os_snprintf_error()                   [正确] SDK-OPEN (os抽象)
  ├─ MTWF_DBG()                            [正确] SDK-OPEN (调试宏)
  ├─ RTMPGetKeyParameter()                 [正确] SDK-OPEN → os/linux/rt_profile.c
  ├─ os_str_tol()                          [正确] SDK-OPEN (os抽象)
  ├─ rstrtok()                             [正确] SDK-OPEN (字符串)
  ├─ memset()                              [正确] OS
  ├─ os_zero_mem()                         [正确] SDK-OPEN (os抽象)
  ├─ AtoH()                                [正确] SDK-OPEN (工具函数)
  ├─ strlen()                              [正确] OS
  ├─ memcmp()                              [正确] OS
  ├─ NdisMoveMemory()                      [正确] SDK-OPEN (NDIS兼容层)
  └─ ASSERT()                              [正确] SDK-OPEN (调试宏)
```

#### 函数 2: `rtmp_read_ap_edca_from_file` (行152, static)

```
ap_profile.c:152 rtmp_read_ap_edca_from_file()
  ├─ snprintf() / os_snprintf_error()      [正确] OS / SDK-OPEN
  ├─ RTMPGetKeyParameter()                 [正确] SDK-OPEN
  ├─ rstrtok()                             [正确] SDK-OPEN
  ├─ os_str_tol()                          [正确] SDK-OPEN
  ├─ simple_strtol()                       [正确] SDK-OPEN (工具函数)
  ├─ wlan_config_set_ack_policy()          [正确] SDK-OPEN → config_phy.c:167
  │   → 仅写 cfg->phy_conf.ack_policy[]    [警告] 结构体赋值，无有源码调用
  └─ MTWF_DBG()                            [正确] SDK-OPEN
```

#### 函数 3: `rtmp_read_bss_edca_from_file` (行281, static)

```
ap_profile.c:281 rtmp_read_bss_edca_from_file()
  ├─ snprintf() / os_snprintf_error()       [正确] OS / SDK-OPEN
  ├─ RTMPGetKeyParameter()                  [正确] SDK-OPEN
  ├─ rstrtok()                              [正确] SDK-OPEN
  ├─ simple_strtol()                        [正确] SDK-OPEN
  ├─ wlan_config_get_ht_edca()             [正确] SDK-OPEN → config_basic.c
  │   → 返回 cfg->ht_edca 指针              [警告] 结构体指针访问
  └─ MTWF_DBG()                             [正确] SDK-OPEN
```

#### 函数 4: `rtmp_read_ap_wmm_parms_from_file` (行413)

```
ap_profile.c:413 rtmp_read_ap_wmm_parms_from_file()
  ├─ ...（同上基础函数）
  ├─ wlan_config_set_edca_valid_all()      [正确] SDK-OPEN → config_phy.c
  ├─ wlan_config_set_edca_valid()          [正确] SDK-OPEN → config_phy.c
  ├─ wlan_config_get_ht_edca()             [正确] SDK-OPEN → config_basic.c
  ├─ wlan_config_set_ack_policy_all()      [正确] SDK-OPEN → config_phy.c
  ├─ 内部调用：
  │   ├─ rtmp_read_ap_edca_from_file()     [正确] 同文件 static
  │   └─ rtmp_read_bss_edca_from_file()    [正确] 同文件 static
  └─ MTWF_DBG()                             [正确] SDK-OPEN
```

#### 函数 5: `BndStrgSetProfileParam` @ BAND_STEERING (行661)

```
ap_profile.c:661 BndStrgSetProfileParam()
  ├─ RTMPGetKeyParameter()                  [正确] SDK-OPEN
  ├─ simple_strtol() / simple_strtoul()      [正确] SDK-OPEN
  └─ MTWF_DBG()                             [正确] SDK-OPEN
```

#### 函数 6: `rtmp_read_ids_from_file` @ IDS_SUPPORT (行690)

```
ap_profile.c:690 rtmp_read_ids_from_file()
  ├─ RTMPGetKeyParameter()                  [正确] SDK-OPEN
  ├─ os_str_tol()                           [正确] SDK-OPEN
  └─ MTWF_DBG()                             [正确] SDK-OPEN
```

#### 函数 7: `rtmp_read_wds_from_file` @ WDS_SUPPORT (行766)

```
ap_profile.c:766 rtmp_read_wds_from_file()
  ├─ RTMPGetKeyParameter()                  [正确] SDK-OPEN
  ├─ kstrtol()                              [正确] OS (Linux kernel)
  ├─ strcmp() / strlen()                    [正确] OS
  ├─ rstrtok()                              [正确] SDK-OPEN
  ├─ AtoH()                                 [正确] SDK-OPEN
  ├─ os_move_mem()                          [正确] SDK-OPEN (os抽象)
  ├─ WdsEntryAlloc()                        [正确] SDK-OPEN → ap/ap_wds.c
  ├─ WdsEntryDel()                          [正确] SDK-OPEN → ap/ap_wds.c
  ├─ HcGetBandByWdev()                      [正确] SDK-OPEN → ap/ap_wds.c (宏)
  ├─ get_wds_phymode()                      [正确] SDK-OPEN → ap/ap_wds.c
  ├─ RT_CfgSetFixedTxPhyMode()             [正确] SDK-OPEN → common/cmm_cfg.c
  ├─ RT_CfgSetTxMCSProc()                  [正确] SDK-OPEN → common/cmm_cfg.c
  ├─ rtstrcasecmp()                         [正确] SDK-OPEN (字符串)
  └─ WDS_ENTRY_IS_ASSIGNED()                [正确] SDK-OPEN (宏)
```

#### 函数 8–12: `read_ap_eht_config_from_file` @ DOT11_EHT_BE (行1122)

```
ap_profile.c:1122 read_ap_eht_config_from_file()
  ├─ hc_get_hw_band_idx()                   [正确] SDK-OPEN → hdev_ctrl.h:180 (宏)
  ├─ 内部调用：
  │   ├─ rtmp_read_mld_group_idx_from_file()  [正确] 同文件 static
  │   ├─ rtmp_read_mld_addr_from_file()       [正确] 同文件 static
  │   ├─ rtmp_reset_mld_group()               [正确] 同文件 static
  │   └─ rtmp_read_tid_mapping_from_file()    [正确] 同文件 static
  ├─ wlan_config_set_nsep_priority_access()  [正确] SDK-OPEN → config_eht.c
  ├─ wlan_config_set_eht_om_ctrl()           [正确] SDK-OPEN → config_eht.c
  ├─ wlan_config_set_eht_txop_sharing_trigger() [正确] SDK-OPEN → config_eht.c
  ├─ wlan_config_set_eht_restricted_twt()    [正确] SDK-OPEN → config_eht.c
  ├─ wlan_config_set_eht_scs_traffic()       [正确] SDK-OPEN → config_eht.c
  ├─ wlan_config_set_med_sync_pres()         [正确] SDK-OPEN → config_eht.c
  ├─ wlan_config_set_med_sync_dur()          [正确] SDK-OPEN → config_eht.c
  ├─ wlan_config_set_med_sync_ofdm_ed_thr()  [正确] SDK-OPEN → config_eht.c
  ├─ wlan_config_set_med_sync_max_txop()     [正确] SDK-OPEN → config_eht.c
  ├─ wlan_config_set_emlsr_mr()              [正确] SDK-OPEN → config_eht.c
  ├─ wlan_config_set_trans_to()              [正确] SDK-OPEN → config_eht.c
  ├─ wlan_config_set_eml_omn_en()            [正确] SDK-OPEN → config_eht.c
  ├─ wlan_config_set_eht_bw()                [正确] SDK-OPEN → config_eht.c
  ├─ wlan_config_set_eht_tx_nss()            [正确] SDK-OPEN → config_eht.c
  ├─ wlan_config_set_eht_rx_nss()            [正确] SDK-OPEN → config_eht.c
  ├─ wlan_config_set_eht_max_mcs()           [正确] SDK-OPEN → config_eht.c
  ├─ wlan_config_set_eht_dis_subch_bitmap()  [正确] SDK-OPEN → config_eht.c
  ├─ wlan_config_set_t2lm_nego_support()     [正确] SDK-OPEN → config_eht.c
  │   以上全部：仅写 cfg->eht_conf.* 字段    [警告] 结构体赋值
  ├─ wlan_config_get_he_twt_support()        [正确] SDK-OPEN → config_he.c:721
  │   → 读 cfg->he_conf.twt_support
  ├─ wlan_config_set_he_twt_support()       [正确] SDK-OPEN → config_he.c
  └─ TWT_SUPPORT_BTWT(宏)                   [正确] SDK-OPEN → twt.h:327
```

**结论**：EHT 配置函数全部只做 cfg struct 赋值，**没有任何**直接硬件访问或固件命令下发。

#### 函数 13: `rtmp_read_vow_parms_from_file` @ VOW_SUPPORT (行1587)

```
ap_profile.c:1587 rtmp_read_vow_parms_from_file()
  ├─ hc_get_chip_wtbl_max_num()             [正确] SDK-OPEN → hdev_ctrl.h:245 (宏)
  ├─ NdisZeroMemory()                       [正确] SDK-OPEN (NDIS兼容层)
  ├─ RTMPGetKeyParameter()                  [正确] SDK-OPEN
  ├─ rstrtok() / os_str_tol()               [正确] SDK-OPEN
  ├─ vow_convert_rate_token()              [正确] SDK-OPEN → ap_vow.c
  │   → 纯算法计算，无有源码调用
  ├─ vow_convert_airtime_token()           [正确] SDK-OPEN → ap_vow.c
  │   → 纯算法计算，无有源码调用
  ├─ os_alloc_mem() / os_free_mem()         [正确] SDK-OPEN (os抽象)
  ├─ set_vow_watf_add_entry()              [正确] SDK-OPEN → ap_vow.c:5519
  │   → sscanf 解析 MAC 地址并写入 pAd->vow_watf_mac[]
  ├─ snprintf() / os_snprintf_error()       [正确] OS / SDK-OPEN
  ├─ strcmp() / strlen() / strsep()         [正确] OS
  └─ MTWF_DBG()                             [正确] SDK-OPEN
```

#### 函数 14: `rtmp_read_igmp_snoop_from_file` @ IGMP_SNOOP_SUPPORT (行2127)

```
ap_profile.c:2127 rtmp_read_igmp_snoop_from_file()
  ├─ RTMPGetKeyParameter()                  [正确] SDK-OPEN
  ├─ rstrtok() / os_str_tol()               [正确] SDK-OPEN
  ├─ strsep()                               [正确] OS
  ├─ os_str_toul()                          [正确] SDK-OPEN
  └─ PF_TO_BSS_IDX()                        [正确] SDK-OPEN (宏 → rtmp.h:13013)
```

#### 函数 15–16: `ReadMapParameterFromFile` @ CONFIG_MAP_SUPPORT (行2197)

```
ap_profile.c:2197 ReadMapParameterFromFile()
  ├─ RTMPGetKeyParameter()                  [正确] SDK-OPEN
  ├─ ReadSRMeshUlModeParameterFromFile()   [正确] 同文件 (行2180)
  ├─ IS_MAP_TURNKEY_ENABLE()               [正确] SDK-OPEN (宏)
  ├─ map_make_vend_ie()                    [正确] SDK-OPEN → feature/map/map.c
  ├─ SetApCliEnableByWdev()               [正确] SDK-OPEN → sta/sta.c
  └─ MTWF_DBG()                             [正确] SDK-OPEN
```

#### 函数 17: `ReadMboParameterFromFile` @ MBO_SUPPORT (行2260)

```
ap_profile.c:2260 ReadMboParameterFromFile()
  ├─ RTMPGetKeyParameter()                  [正确] SDK-OPEN
  ├─ rstrtok() / simple_strtol()            [正确] SDK-OPEN
  └─ MTWF_DBG()                             [正确] SDK-OPEN
```

#### 函数 18: `rtmp_read_MWDS_from_file` @ MWDS (行2312)

```
ap_profile.c:2312 rtmp_read_MWDS_from_file()
  ├─ RTMPGetKeyParameter()                  [正确] SDK-OPEN
  ├─ rstrtok() / simple_strtol()            [正确] SDK-OPEN
  └─ MTWF_DBG()                             [正确] SDK-OPEN
```

#### 函数 19: `read_red_parms_from_file` @ CFG_RED_SUPPORT (行2363)

```
ap_profile.c:2363 read_red_parms_from_file()
  ├─ RTMPGetKeyParameter()                  [正确] SDK-OPEN
  ├─ kstrtol()                              [正确] OS
  ├─ PD_SET_RED_ENABLE()                    [正确] SDK-OPEN → red.h:289 (宏)
  │   → ph_dev->red_setting.red_en = val    [警告] 结构体赋值
  ├─ PD_GET_RED_ENABLE()                    [正确] SDK-OPEN → red.h:287 (宏)
  │   → ph_dev->red_setting.red_en
  └─ MTWF_PRINT()                           [正确] SDK-OPEN
```

#### 函数 20: `RRM_ReadParametersFromFile` @ DOT11K_RRM_SUPPORT (行2388)

```
ap_profile.c:2388 RRM_ReadParametersFromFile()
  ├─ RTMPGetKeyParameter()                  [正确] SDK-OPEN
  ├─ rstrtok() / os_str_tol()               [正确] SDK-OPEN
  ├─ PF_TO_BSS_IDX()                        [正确] SDK-OPEN (宏)
  ├─ strncmp()                              [正确] OS
  └─ MTWF_DBG()                             [正确] SDK-OPEN
```

#### 函数 21: `WNM_ReadParametersFromFile` @ CONFIG_DOT11V_WNM (行2455)

```
ap_profile.c:2455 WNM_ReadParametersFromFile()
  ├─ RTMPGetKeyParameter()                  [正确] SDK-OPEN
  ├─ rstrtok() / simple_strtol()            [正确] SDK-OPEN
  └─ MTWF_DBG()                             [正确] SDK-OPEN
```

---

## 五、有源码分析

### 5.1 结论摘要

**从 `ap_profile.c` 出发的调用链中，无任何直接进入有源码模块的函数。**

所有外部调用都是：

1. **SDK 开源 C 文件**（`config_phy.c`, `config_eht.c`, `config_basic.c`, `config_he.c`, `cmm_cfg.c`, `ap_vow.c`, `ap_wds.c`, `map.c`, `sta.c` 等）
2. **OS 抽象层**（`os_*`, `Ndis*`, `snprintf`, `memcmp`, `kstrtol`）
3. **宏定义 / 内联**（`hc_get_hw_band_idx`, `hc_get_chip_wtbl_max_num`, `PD_SET_RED_ENABLE`, `IF_DEV_CONFIG_OPMODE_ON_AP`, `PF_TO_BSS_IDX`, `IS_MAP_TURNKEY_ENABLE`）

### 5.2 真正的有源码位置

有源码不在 `ap_profile.c` 的直接调用链上，而存在于**下层模块**：

```
ap_profile.c  (开源)
  │
  ├─→ SDK 配置层 (开源)
  │    ├─ config_phy.c       → 写 phy_conf 结构体字段
  │    ├─ config_eht.c       → 写 eht_conf 结构体字段
  │    ├─ config_basic.c     → 写/读 wlan_config 结构体字段
  │    └─ ...
  │
  ├─→ SDK 功能层 (开源)
  │    ├─ ap_vow.c           → VOW 参数管理
  │    ├─ ap_wds.c           → WDS 表管理
  │    ├─ map.c              → MAP 厂商 IE
  │    └─ ...
  │
  └─→ OS 抽象层 (开源)
       ├─ os_*               → Linux 内核函数封装
       └─ Ndis*              → NDIS 兼容
```

**真正的有源码位于更下层：**
- `hw_ctrl/` 目录 → MAC/PHY 寄存器操作
- `chip/` 目录 → 芯片特定初始化，固件交互
- `feature/twt/` → TWT 算法实现（部分可能有源码）

但这些**不会**被 `ap_profile.c` 直接调用。`ap_profile.c` 只通过 `cfg->xxx_conf.xxx = value` 的方式来设置参数，真正的参数生效（写入硬件）是在初始化流程或运行时通过其他路径完成的。

### 5.3 间接闭源路径（需注意）

| `ap_profile.c` 调用 | 中间层(开源) | 最终闭源风险点 |
|---------------------|-------------|---------------|
| `read_ap_eht_config_from_file` → `wlan_config_set_eht_*` | 写 `eht_conf` 结构体 | 当 `eht_conf` 被 `be_eht.c` 读取并编入 Beacon/Probe Response 时→ 无有源码 |
| `rtmp_read_vow_parms_from_file` → `set_vow_watf_add_entry` | 写 `pAd->vow_watf_mac[]` | 当 `ap_vow.c` 调度器读取这些值并下发调度命令时 → **HW 接口为闭源风险点** |
| `ReadMapParameterFromFile` → `SetApCliEnableByWdev` | `sta.c` 执行状态变更 | 最终调用 `cfg80211` 内核接口 → [正确] 开源 |
| `rtmp_read_wds_from_file` → `WdsEntryAlloc` | `ap_wds.c` 管理 WDS 表 | 当 WDS 数据路径转发时 → **可能触及硬件转发表** |
| `read_red_parms_from_file` → `PD_SET_RED_ENABLE` | 写 `ph_dev->red_setting.red_en` | 当 RED 引擎被激活时 → **QoS 硬件调度为闭源风险点** |

---

## 六、汇总表

### 6.1 外部函数调用统计

| 外部函数 | 被调用次数 | 所在源文件 | 开源/有源码 |
|----------|-----------|-----------|----------|
| `RTMPGetKeyParameter` | 48 | `os/linux/rt_profile.c` | [正确] 开源 |
| `rstrtok` | 30+ | SDK 内部工具 | [正确] 开源 |
| `os_str_tol` | 25 | OS 抽象层 | [正确] 开源 |
| `simple_strtol` | 12 | SDK 内部工具 | [正确] 开源 |
| `kstrtol` | 10 | Linux 内核 | [正确] OS |
| `snprintf` | 10 | Linux 内核 | [正确] OS |
| `os_snprintf_error` | 10 | OS 抽象层 | [正确] 开源 |
| `MTWF_DBG` | 70+ | 调试日志宏 | [正确] 开源 |
| `MTWF_PRINT` | 25 | 打印宏 | [正确] 开源 |
| `NdisZeroMemory` | 18+ | NDIS 兼容层 | [正确] 开源 |
| `wlan_config_set_edca_valid_all` | 2 | `common/config_phy.c` | [正确] 开源 |
| `wlan_config_set_edca_valid` | 2 | `common/config_phy.c` | [正确] 开源 |
| `wlan_config_get_ht_edca` | 2 | `protocol/config_basic.c` | [正确] 开源 |
| `wlan_config_set_ack_policy` | 1 | `common/config_phy.c` | [正确] 开源 |
| `wlan_config_set_ack_policy_all` | 1 | `common/config_phy.c` | [正确] 开源 |
| `wlan_config_set_*` (EHT系列) | 23 | `protocol/be/config_eht.c` | [正确] 开源 |
| `wlan_config_get_he_twt_support` | 1 | `protocol/ax/config_he.c` | [正确] 开源 |
| `wlan_config_set_he_twt_support` | 1 | `protocol/ax/config_he.c` | [正确] 开源 |
| `WdsEntryAlloc` | 1 | `ap/ap_wds.c` | [正确] 开源 |
| `WdsEntryDel` | 1 | `ap/ap_wds.c` | [正确] 开源 |
| `get_wds_phymode` | 1 | `ap/ap_wds.c` | [正确] 开源 |
| `HcGetBandByWdev` | 1 | `ap/ap_wds.c` | [正确] 开源 |
| `RT_CfgSetFixedTxPhyMode` | 1 | `common/cmm_cfg.c` | [正确] 开源 |
| `RT_CfgSetTxMCSProc` | 1 | `common/cmm_cfg.c` | [正确] 开源 |
| `vow_convert_rate_token` | 2 | `feature/vow/ap_vow.c` | [正确] 开源 |
| `vow_convert_airtime_token` | 2 | `feature/vow/ap_vow.c` | [正确] 开源 |
| `set_vow_watf_add_entry` | 1 | `feature/vow/ap_vow.c` | [正确] 开源 |
| `map_make_vend_ie` | 1 | `feature/map/map.c` | [正确] 开源 |
| `SetApCliEnableByWdev` | 1 | `sta/sta.c` | [正确] 开源 |
| `AtoH` | 2 | SDK 内部工具 | [正确] 开源 |
| `os_alloc_mem` / `os_free_mem` | 2 | OS 抽象层 | [正确] 开源 |
| `hc_get_hw_band_idx` | 1 | 宏 (`hdev_ctrl.h:180`) | [正确] 宏 |
| `hc_get_chip_wtbl_max_num` | 1 | 宏 (`hdev_ctrl.h:245`) | [正确] 宏 |
| `PF_TO_BSS_IDX` | 5 | 宏 (`rtmp.h:13013`) | [正确] 宏 |
| `IS_MAP_TURNKEY_ENABLE` | 2 | 宏 (`map.h:28`) | [正确] 宏 |
| `PD_SET_RED_ENABLE` | 1 | 宏 (`red.h:289`) | [正确] 宏 |
| `TWT_SUPPORT_BTWT` | 1 | 宏 (`twt.h:327`) | [正确] 宏 |
| `WDS_ENTRY_IS_ASSIGNED` | 2 | 宏 (`ap_wds.h`) | [正确] 宏 |
| `VALID_MBSS` | 3 | 宏 (`rtmp_def.h:643`) | [正确] 宏 |
| `IF_DEV_CONFIG_OPMODE_ON_AP` | 6 | 宏 (`rtmp_comm.h:357`) | [正确] 宏 |
| `COPY_MAC_ADDR` | 4 | 宏 | [正确] 宏 |

### 6.2 文件内部结构汇总

| 类别 | 统计 |
|------|------|
| 总行数 | 2510 |
| 函数总数 | 21 |
| 公开函数 | 14 |
| static 函数 | 7 |
| 条件编译块数 | 12 |
| 嵌套条件编译 | 8 处 |
| 初始 #include | 1个 (`rt_config.h`) |
| 最外层守卫 | `!CONFIG_PROFILE_OFF` → `CONFIG_AP_SUPPORT` |
| 文件末尾 | 行2508 (`#endif`×2)、行2510 (空行) |

### 6.3 条件编译守卫总结

| 守卫宏 | 扇出函数数 | 范围行 |
|--------|-----------|--------|
| `CONFIG_PROFILE_OFF` | 全部 | 25–2509 |
| `CONFIG_AP_SUPPORT` | 全部 | 27–2508 |
| `UAPSD_SUPPORT` | 0 (嵌套于函数4) | 606–657 |
| `APCLI_SUPPORT` | 0 (嵌套) | 636–654 |
| `BAND_STEERING` | 1 | 660–686 |
| `IDS_SUPPORT` | 1 | 688–763 |
| `WDS_SUPPORT` | 1 | 765–987 |
| `DOT11_N_SUPPORT` | 0 (嵌套于WDS) | 908–914 |
| `DOT11_VHT_AC` | 0 (嵌套) | 915–919 |
| `DOT11_HE_AX` | 0 (嵌套) | 920–923 |
| `WDS_VLAN_SUPPORT` | 0 (嵌套) | 969–984 |
| `DOT11_EHT_BE` | 5 | 989–1584 |
| `WIFI_TWT_SUPPORT` | 0 (嵌套于EHT) | 1206–1246 |
| `CONFIG_STA_SUPPORT` | 0 (嵌套) | 1560–1581 |
| `VOW_SUPPORT` | 1 | 1586–2124 |
| `IGMP_SNOOP_SUPPORT` | 1 | 2126–2177 |
| `IGMP_TVM_SUPPORT` | 0 (嵌套) | 2134–2170 |
| `CONFIG_MAP_SUPPORT` | 2 | 2179–2257 |
| `CFG_SUPPORT_FALCON_SR` | 0 (嵌套) | 2185–2193 |
| `EM_PLUS_SUPPORT` | 0 (嵌套) | 2207–2214 |
| `CONFIG_MAP_3ADDR_SUPPORT` | 0 (嵌套) | 2215–2221 |
| `ROAMING_ENHANCE_SUPPORT` | 0 (嵌套) | 2231–2235 |
| `CONFIG_RCSA_SUPPORT` | 0 (嵌套) | 2251–2254 |
| `MBO_SUPPORT` | 1 | 2259–2309 |
| `MWDS` | 1 | 2311–2360 |
| `CFG_RED_SUPPORT` | 1 | 2362–2385 |
| `DOT11K_RRM_SUPPORT` | 1 | 2387–2452 |
| `CONFIG_DOT11V_WNM` | 1 | 2454–2506 |

---

## 七、风险评估

### 7.1 有源码总结

| 风险等级 | 说明 | 涉及函数 |
|---------|------|---------|
| [绿] **无风险** | 仅做 struct 赋值/读取，无外部调用 | `read_ap_eht_config_from_file` 中全部 23 个 EHT setter |
| [绿] **无风险** | 纯字符串/参数解析 | `rtmp_read_acl_parms_from_file`, `BndStrgSetProfileParam`, `rtmp_read_ids_from_file`, `RRM_ReadParametersFromFile`, `WNM_ReadParametersFromFile`, `ReadMboParameterFromFile`, `rtmp_read_MWDS_from_file` |
| [黄] **低风险** | 调用开源功能函数，但功能函数下层可能接触有源码 | `rtmp_read_wds_from_file` (WDS → 硬件转发表), `rtmp_read_vow_parms_from_file` (VOW → QoS 调度), `read_red_parms_from_file` (RED 硬件引擎) |
| [黄] **低风险** | 调用开源 MAP/STA 功能 | `ReadMapParameterFromFile` |

### 7.2 最终结论

**`ap_profile.c` 本身是一个纯参数读取/解析文件**。其所有 21 个函数的共同模式是：

1. 用 `RTMPGetKeyParameter()` 从 profile buffer 中读取 key/value 字符串
2. 用 `rstrtok()` / `os_str_tol()` 解析参数
3. 用 `wlan_config_set_*()` 将值写入 `wlan_config` 结构体，或直接写入 `pAd->xxx` 字段

**没有函数直接进行硬件寄存器操作、MCU 命令（有源码，走 AndesSendCmdMsg）下发或 DMA 操作。** 从该文件出发的所有调用链都终止于开源 C 文件和 OS 抽象层。

真正的有源码（硬件寄存器操作、固件交互）位于 `hw_ctrl/`, `chip/`, 以及部分 `feature/` 子模块的核心逻辑中——这些模块**不**被 `ap_profile.c` 直接调用，而只通过 `wlan_config` 结构体间接数据耦合。

---

*追溯完成时间: 2026-07-11T15:38:12Z*
*追溯方式: 逐行读取 (2510行，分7块)，工具递归查找函数定义，Makefile 跟踪编译入口*
