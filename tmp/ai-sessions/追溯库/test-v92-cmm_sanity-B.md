# 追溯分析报告 v9.2 — cmm_sanity.c

## 基本信息

- **目标文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_sanity.c`
- **文件大小**: 2718 行
- **搜索根**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/`

---

## 第一部分：三步验证总表

> 三步验证说明：① #define宏搜索 include/*.h；② static inline 搜索 include/*.h；③ .c 实现搜索

### 宏定义验证结果（Step 1 命中）

| # | 函数名 | 宏定义位置 | 展开形式 | Step 1 结果 |
|---|--------|-----------|---------|------------|
| 1 | `MTWF_DBG` | `include/common/debug.h:413/420/437` | 可变参数调试宏，条件编译 | [正确] 宏 |
| 2 | `VALID_UCAST_ENTRY_WCID` | `include/rtmp_def.h:725` | `((_wcid) < GET_MAX_UCAST_NUM(_pAd))` | [正确] 宏 |
| 3 | `IS_WCID_VALID` | `include/rtmp_def.h:723` | `((_wcid) < WTBL_MAX_NUM(_pAd))` | [正确] 宏 |
| 4 | `NdisMoveMemory` | `include/os/rt_linux.h:510` / `rt_drv.h:168` / `rt_none.h:707` | `memmove(Destination, Source, Length)` | [正确] 宏 |
| 5 | `NdisEqualMemory` | `include/os/rt_linux.h:515` / `rt_drv.h:173` / `rt_none.h:717` | `(!memcmp(Source1, Source2, Length))` | [正确] 宏 |
| 6 | `NdisCopyMemory` | `include/os/rt_linux.h:511` / `rt_drv.h:169` / `rt_none.h:709` | `memcpy(Destination, Source, Length)` | [正确] 宏 |
| 7 | `NdisZeroMemory` | `include/os/rt_linux.h:512` / `rt_drv.h:170` / `rt_none.h:711` | `memset(Destination, 0, Length)` | [正确] 宏 |
| 8 | `COPY_MAC_ADDR` | `include/os/rt_linux.h:521` / `rt_drv.h:179` / `rt_none.h:728` | `memcpy((Addr1), (Addr2), MAC_ADDR_LEN)` | [正确] 宏 |
| 9 | `cpu2le32` | `include/rtmp_comm.h:192` (大端) / `:207` (小端) | `SWAP32(x)` 或 `(UINT32)(x)` | [正确] 宏 |
| 10 | `cpu2le16` | `include/rtmp_comm.h:194` (大端) / `:209` (小端) | `SWAP16(x)` 或 `(UINT16)(x)` | [正确] 宏 |
| 11 | `le2cpu32` | `include/rtmp_comm.h:193` (大端) / `:208` (小端) | `SWAP32(x)` 或 `(UINT32)(x)` | [正确] 宏 |
| 12 | `le2cpu16` | `include/rtmp_comm.h:195` (大端) / `:210` (小端) | `SWAP16(x)` 或 `(UINT16)(x)` | [正确] 宏 |
| 13 | `le2cpu64` | `include/rtmp_comm.h:191` (大端) / `:206` (小端) | `SWAP64(x)` 或 `(UINT64)(x)` | [正确] 宏 |
| 14 | `be2cpu16` | `include/rtmp_comm.h:201` (小端) / `:216` (大端) | `(UINT16)(x)` 或 `SWAP16(x)` | [正确] 宏 |
| 15 | `IS_ENTRY_MLO` | `include/rtmp_def.h:2160` | `((_x) && (_x)->mlo.mlo_en)` | [正确] 宏 |
| 16 | `mt_rcu_read_lock` | `include/os/mt_linux.h:113` | `rcu_read_lock()` | [正确] 宏 |
| 17 | `mt_rcu_read_unlock` | `include/os/mt_linux.h:114` | `rcu_read_unlock()` | [正确] 宏 |
| 18 | `rcu_dereference` | `include/os/rt_none.h:683` | `(p)` (单核下直接取值) | [正确] 宏 |
| 19 | `min` | `include/rtmp_def.h:2531` | `(((a) < (b)) ? (a) : (b))` | [正确] 宏 |
| 20 | `WMODE_CAP_AX_6G` | `include/rtmp_def.h:325` | `((_x) & (WMODE_AX_6G))` | [正确] 宏 |
| 21 | `CAP_IS_ESS_ON` | `include/mlme.h:202` | `(((x) & 0x0001) != 0)` | [正确] 宏 |
| 22 | `SCAN_MODE_VALID` | `include/mlme.h:190` | 扫描模式有效性判断 | [正确] 宏 |
| 23 | `HAS_HT_CAPS_EXIST` | `include/mlme.h:1343` | `((exist) & HT_CAPS_EXIST)` | [正确] 宏 |
| 24 | `HAS_VHT_CAPS_EXIST` | `include/mlme.h:1345` | `((exist) & VHT_CAPS_EXIST)` | [正确] 宏 |
| 25 | `HAS_HE_CAPS_EXIST` | `include/mlme.h:1347` | `((exist) & HE_CAPS_EXIST)` | [正确] 宏 |
| 26 | `HAS_EHT_CAPS_EXIST` | `include/mlme.h:1353` | `((exist) & EHT_CAPS_EXIST)` | [正确] 宏 |
| 27 | `HAS_EHT_ML_RECONFIG_EXIST` | `include/mlme.h:1357` | `((exist) & EHT_ML_RECONFIG_EXIST)` | [正确] 宏 |
| 28 | `SET_HT_CAPS_EXIST` | `include/mlme.h:1359` | `((exist) |= HT_CAPS_EXIST)` | [正确] 宏 |
| 29 | `SET_VHT_CAPS_EXIST` | `include/mlme.h:1361` | `((exist) |= VHT_CAPS_EXIST)` | [正确] 宏 |
| 30 | `SET_VHT_OP_EXIST` | `include/mlme.h:1362` | `((exist) |= VHT_OP_EXIST)` | [正确] 宏 |
| 31 | `SET_WMM_CAPS_EXIST` | `include/mlme.h:1365` | `((exist) |= WMM_CAPS_EXIST)` | [正确] 宏 |
| 32 | `SET_PREN_CAPS_EXIST` | `include/mlme.h:1366` | `((exist) |= PREN_CAPS_EXIST)` | [正确] 宏 |
| 33 | `SET_RNR_EXIST` | `include/mlme.h:1372` | `((exist) |= RNR_EXIST)` | [正确] 宏 |
| 34 | `CLR_PREN_CAPS_EXIST` | `include/mlme.h:1383` | `((exist) &= (~PREN_CAPS_EXIST))` | [正确] 宏 |
| 35 | `IS_MBO_ENABLE` | `include/mbo.h:292` | 条件编译，检查 wdev MBO 标志 | [正确] 宏 |
| 36 | `IS_OCE_ENABLE` | `include/oce.h:73` 或 `mbo.h:9` | 条件编译，检查 wdev OCE 标志 | [正确] 宏 |
| 37 | `IS_BROADCAST_MAC_ADDR` | `include/rtmp_comm.h:483` | `(((Addr[0]) & 0xff) == 0xff)` | [正确] 宏 |
| 38 | `CONTAINER_OF` | `include/os/rt_linux.h:523` | `container_of(ptr, type, member)` | [正确] 宏 |
| 39 | `OCE_GET_CONTROL_FIELD` | `include/oce.h:31` | 位域提取宏 | [正确] 宏 |
| 40 | `OCE_SET_CONTROL_FIELD` | `include/oce.h:34` | 位域设置宏 | [正确] 宏 |
| 41 | `INFRA_ON` | `include/rtmp.h:1132` | `STA_STATUS_TEST_FLAG(p, fSTA_STATUS_INFRA_ON)` | [正确] 宏 |
| 42 | `MAC_ADDR_EQUAL` | `include/rtmp.h:1231` | `RTMPEqualMemory(pAddr1, pAddr2, MAC_ADDR_LEN)` | [正确] 宏 |
| 43 | `RTMPEqualMemory` | `include/os/rt_linux.h:516` / `rt_drv.h:174` / `rt_none.h:719` | `(!memcmp(Source1, Source2, Length))` | [正确] 宏 |
| 44 | `eht_get_ies` | `include/eht.h:519` | 空宏（无 DOT11_EHT_BE 时） | [正确] 宏 |

### 函数实现验证结果（Step 3 命中，开源）

| # | 函数名 | 声明位置 | .c 实现文件 | 行号 | Step 3 结果 |
|---|--------|---------|------------|------|------------|
| 45 | `entry_get` | 隐式声明 | `common/mgmt/mgmt_entrytb.c` | 4190 | [正确] 开源 |
| 46 | `os_alloc_mem` | `os/linux/rt_linux.c` | `os/linux/rt_linux.c` | 3051 | [正确] 开源 |
| 47 | `os_free_mem` | 同上 | `os/linux/rt_linux.c` | 3129 | [正确] 开源 |
| 48 | `os_zero_mem` | 同上 | `os/linux/rt_linux.c` | 3153 | [正确] 开源 |
| 49 | `os_move_mem` | 同上 | `os/linux/rt_linux.c` | 3160 | [正确] 开源 |
| 50 | `get_scan_tab_by_wdev` | `include/rtmp_def.h` 附近 | `common/mgmt/mgmt_entrytb.c` | 2299 | [正确] 开源 |
| 51 | `GetStaCfgByWdev` | 同上 | `common/mgmt/mgmt_entrytb.c` | 2308 | [正确] 开源 |
| 52 | `BssTableSearch` | `include/rtmp.h:9077` | 内联在 .h | 9077 | [正确] 开源（.h 内 inline） |
| 53 | `parse_multi_link_ie` | 隐式 | `common/bss_mngr/bss_mngr_element.c` | 1796 | [正确] 开源 |
| 54 | `search_rnr_ml_param_entry` | 隐式 | `common/mld_link_mgr.c` | 3336 | [正确] 开源 |
| 55 | `get_unused_rnr_ml_param_entry` | 隐式 | `common/mld_link_mgr.c` | 3324 | [正确] 开源 |
| 56 | `hc_get_channel_ctrl` | 隐式 | `hw_ctrl/hdev_ctrl.c` | 1693 | [正确] 开源 |
| 57 | `hc_radio_query` | 隐式 | `hw_ctrl/hdev_ctrl.c` | 1590 | [正确] 开源 |
| 58 | `HcGetBandByChannel` | 隐式 | `hw_ctrl/hdev_ctrl.c` | 1414 | [正确] 开源 |
| 59 | `parse_addba_option_element` | `include/action.h:58` | `common/ba_action.c` | 2712 | [正确] 开源 |
| 60 | `parse_ssid_ie` | 隐式 | `common/cmm_info_element.c` | 1620 | [正确] 开源 |
| 61 | `parse_ds_parm_ie` | 隐式 | `common/cmm_info_element.c` | 1625 | [正确] 开源 |
| 62 | `parse_cf_parm_ie` | 隐式 | `common/cmm_info_element.c` | 1630 | [正确] 开源 |
| 63 | `parse_ibss_parm_ie` | 隐式 | `common/cmm_info_element.c` | 1635 | [正确] 开源 |
| 64 | `parse_qbss_load_ie` | 隐式 | `common/cmm_info_element.c` | 1640 | [正确] 开源 |
| 65 | `parse_ch_switch_announcement_ie` | 隐式 | `common/cmm_info_element.c` | 1650 | [正确] 开源 |
| 66 | `parse_ext_ch_switch_announcement_ie` | 隐式 | `common/cmm_info_element.c` | 1655 | [正确] 开源 |
| 67 | `parse_erp_ie` | 隐式 | `common/cmm_info_element.c` | 1665 | [正确] 开源 |
| 68 | `parse_ht_info_ie` | 隐式 | `common/cmm_info_element.c` | 1685 | [正确] 开源 |
| 69 | `parse_sec_ch_offset_ie` | 隐式 | `common/cmm_info_element.c` | 1690 | [正确] 开源 |
| 70 | `parse_rsn_ie` | 隐式 | `common/cmm_info_element.c` | 1715 | [正确] 开源 |
| 71 | `parse_ht_cap_ie` | 隐式 | `common/cmm_info_element.c` | 1725 | [正确] 开源 |
| 72 | `parse_support_rate_ie` | 隐式 | `common/cmm_info_element.c` | 1730 | [正确] 开源 |
| 73 | `parse_support_ext_rate_ie` | 隐式 | `common/cmm_info_element.c` | 1762 | [正确] 开源 |
| 74 | `parse_overlapbss_scan_parm_ie` | 隐式 | `common/cmm_info_element.c` | 1670 | [正确] 开源 |
| 75 | `IsValidChannel` | 隐式 | `common/rt_channel.c` | 2697 | [正确] 开源 |
| 76 | `GetTimBit` | 隐式 | `sta/sanity.c` | 575 | [正确] 开源 |
| 77 | `scan_in_run_state` | 隐式 | `common/scan.c` | 1241 | [正确] 开源 |
| 78 | `customer_check_vendor_ie` | 隐式 | `common/vendor.c` | 1019 | [正确] 开源 |
| 79 | `check_vendor_ie` | 隐式 | `common/vendor.c` | 928 | [正确] 开源 |
| 80 | `parse_mtk_tlv1_vendor_ie` | 隐式 | `common/vendor.c` | 864 | [正确] 开源 |
| 81 | `txbf_set_oui` | 隐式 | `feature/txbf/cmm_txbf_mt.c` | 70 | [正确] 开源 |
| 82 | `txbf_clear_oui` | 隐式 | `feature/txbf/cmm_txbf_mt.c` | 78 | [正确] 开源 |
| 83 | `parse_he_beacon_probe_rsp_ies` | 隐式 | `protocol/ax/mgmt_he.c` | 1997 | [正确] 开源 |
| 84 | `MboParseApMboIE` | 隐式 | `feature/mbo/mbo.c` | 425 | [正确] 开源 |
| 85 | `OceCheckOceCap` | 隐式 | `feature/oce/oce.c` | 615 | [正确] 开源 |
| 86 | `OceParseStaOceIE` | 隐式 | `feature/oce/oce.c` | 469 | [正确] 开源 |
| 87 | `OceSendFilsDiscoveryAction` | 隐式 | `feature/oce/oce_fils.c` | 225 | [正确] 开源 |
| 88 | `ApCheckAccessControlList` | 隐式 | `ap/ap.c` | 4457 | [正确] 开源 |
| 89 | `WscCheckPeerDPID` | 隐式 | `feature/wps/wsc.c` | 11926 | [正确] 开源 |
| 90 | `WscSendUPnPMessage` | 隐式 | `feature/wps/wsc.c` | 4841 | [正确] 开源 |
| 91 | `RTMPSetTimer` | 隐式 | `common/rtmp_init.c` | 1765 | [正确] 开源 |
| 92 | `RTMPZeroMemory` | `include/rtmp.h:8619` | 未在搜索范围内找到 .c 定义 | - | [警告] 声明在 .h，需扩展搜索 |
| 93 | `RTMPMoveMemory` | `include/rtmp.h:8621` | 未在搜索范围内找到 .c 定义 | - | [警告] 声明在 .h，需扩展搜索 |
| 94 | `get_apidx_by_addr` | `include/ap/ap.h:390` | 未在搜索范围内找到 .c 定义 | - | [警告] 声明在 .h，需扩展搜索 |
| 95 | `netif_running` | Linux 内核 API | 内核符号 | - | [正确] Linux 内核函数 |
| 96 | `RtmpOsGetNetDevName` | `include/rt_os_util.h:324` | 未在搜索范围内找到 .c 定义 | - | [警告] 声明在 .h，需扩展搜索 |

### 条件编译的宏展开函数

以下函数在某些条件编译分支被定义为空宏，在另一些分支有实际实现：

| 函数名 | 宏条件 | 空宏位置 | 实现位置 |
|--------|--------|---------|---------|
| `eht_get_ies` | 无 DOT11_EHT_BE | `include/eht.h:519`（空宏） | `protocol/be/mgmt_eht.c:1898` |
| `parse_mbssid_subelement` | DOT11V_MBSSID_SUPPORT | 条件编译 guarded | 同文件 L353（本文件定义） |
| `parse_rnr_subelement` | MAP_6E_SUPPORT/CONFIG_6G_SUPPORT/DOT11_EHT_BE | 条件编译 guarded | 同文件 L536（本文件定义） |

### 本文件内定义的本地函数（非外部调用）

| 函数名 | 行号 | 类型 |
|--------|------|------|
| `MlmeAddBAReqSanity` | 65 | 导出函数 |
| `MlmeDelBAReqSanity` | 111 | 导出函数 |
| `mlme_addba_resp_sanity` | 152 | 导出函数 |
| `PeerAddBAReqActionSanity` | 183 | 导出函数 |
| `PeerAddBARspActionSanity` | 234 | 导出函数 |
| `PeerDelBAActionSanity` | 331 | 导出函数 |
| `parse_mbssid_subelement` | 353 | 内部函数（条件编译） |
| `parse_rnr_subelement` | 536 | 内部函数（条件编译） |
| `copy_to_vie` | 660 | static inline |
| `PeerBeaconWscSelReg` | 672 | 内部函数 |
| `PeerBeaconAndProbeRspSanity` | 726 | 导出函数 |
| `PeerBeaconAndProbeRspSanity2` | 1688 | 导出函数（条件编译） |
| `MlmeScanReqSanity` | 1793 | 导出函数（条件编译） |
| `PSC_Ch_Check` | 1822 | 内部函数 |
| `SwitchChSanityCheck` | 1858 | 导出函数 |
| `SwitchChSanityCheckByWdev` | 1874 | 导出函数 |
| `ChannelSanity` | 1890 | 导出函数 |
| `FreqToChannel` | 1905 | 导出函数 |
| `ChannelValidForFreqList` | 1925 | 导出函数 |
| `PeerDeauthSanity` | 1954 | 导出函数 |
| `PeerAuthSanity` | 1983 | 导出函数 |
| `MlmeAuthReqSanity` | 2041 | 导出函数 |
| `MlmeAssocReqSanity` | 2095 | 导出函数 |
| `PeerDisassocSanity` | 2125 | 导出函数 |
| `NetworkTypeInUseSanity` | 2156 | 导出函数 |
| `PeerProbeReqSanity` | 2231 | 导出函数 |
| `IsPublicActionFrame` | 2694 | 导出函数 |

---

## 第二部分：10 项输出

### 1. 调用链总条数

- **外部函数/宏标识符总数（去重）**: ~96 个唯一标识符
- **总调用频次（含重复调用）**: ~450+ 次（因 MTWF_DBG 和 NdisMoveMemory 高频重复）
- **主要高频调用**: `NdisMoveMemory` (~55 次), `MTWF_DBG` (~55+ 次), `os_free_mem` (~35 次), `cpu2le16` (~12 次), `NdisEqualMemory` (~15 次)

### 2. 涉及文件

此文件调用的外部函数分布在以下模块：
- `common/cmm_info_element.c` — 14 个 IE 解析函数
- `common/mgmt/mgmt_entrytb.c` — 3 个函数 (`entry_get`, `get_scan_tab_by_wdev`, `GetStaCfgByWdev`)
- `common/ba_action.c` — `parse_addba_option_element`
- `common/vendor.c` — 3 个函数
- `common/scan.c` — `scan_in_run_state`
- `common/rt_channel.c` — `IsValidChannel`
- `common/rtmp_init.c` — `RTMPSetTimer`
- `common/mld_link_mgr.c` — 2 个函数
- `common/bss_mngr/bss_mngr_element.c` — `parse_multi_link_ie`
- `hw_ctrl/hdev_ctrl.c` — 3 个函数
- `os/linux/rt_linux.c` — 4 个 OS 内存函数
- `feature/txbf/cmm_txbf_mt.c` — 2 个函数
- `feature/oce/oce.c` / `oce_fils.c` — 3 个函数
- `feature/mbo/mbo.c` — 1 个函数
- `feature/wps/wsc.c` — 2 个函数
- `protocol/ax/mgmt_he.c` — 1 个函数
- `protocol/be/mgmt_eht.c` — 1 个函数
- `ap/ap.c` — 1 个函数
- `sta/sanity.c` — 1 个函数
- Linux 内核 — `netif_running`

### 3. 有条件声明无定义函数

| 函数名 | .h 声明位置 | 条件 | 影响 |
|--------|-----------|------|------|
| 无——所有声明的函数均可找到实现（宏展开或 .c 定义） | | | |
| 注意：`RTMPZeroMemory`/`RTMPMoveMemory`/`get_apidx_by_addr`/`RtmpOsGetNetDevName` 声明在 .h，但未在原定搜索范围内找到 .c 定义——需进一步扩大搜索范围 |

### 4. 条件编译宏（嵌套结构）

```
cmm_sanity.c 条件编译层次：

┌─ DOT11R_FT_SUPPORT              → #include "ft/ft.h", "ft/ft_cmm.h"
│                                    IE_FT_MDIE case 分支
├─ MWDS                           → extern MTK_OUI[]; vendor_ie MTK 标志设置
├─ DOT11V_MBSSID_SUPPORT          → parse_mbssid_subelement() 定义 + 调用
│  └─ DOT11_EHT_BE                →   内嵌: ml_info 分配/解析, ml_ie 解析, os_free_mem
├─ (MAP_6E_SUPPORT || CONFIG_6G_SUPPORT || DOT11_EHT_BE)
│                                  → parse_rnr_subelement() 定义
├─ UNALIGNMENT_SUPPORT            → PeerAddBAReqActionSanity, PeerAddBARspActionSanity 内的 NdisMoveMemory 绕行
├─ DOT11_EHT_BE                   → PeerAddBARspActionSanity: mt_rcu_read_lock/unlock, IS_ENTRY_MLO
│                                    PeerBeaconAndProbeRspSanity: eht_get_ies, parse_multi_link_ie
│                                    EID_REDUCED_NEIGHBOR_REPORT case
│                                    PeerProbeReqSanity: parse_mtk_tlv1_vendor_ie, eht_get_ies
├─ CONFIG_STA_SUPPORT             → pStaCfg 获取, IE_TIM, IE_COUNTRY, DS_PARM 通道校验
├─ CONFIG_AP_SUPPORT              → PeerProbeReqSanity: ACL, OUI 安全检查
├─ TXBF_SUPPORT                   → txbf_clear_oui/SetOUI
├─ CUSTOMER_VENDOR_IE_SUPPORT     → customer_check_vendor_ie
├─ MBO_SUPPORT                    → MboParseApMboIE
│  ├─ CONFIG_STA_SUPPORT          → bMboAPAssocDisallow
│  └─ OCE_SUPPORT                 → OceCheckOceCap
│     └─ CONFIG_AP_SUPPORT        → IS_OCE_ENABLE
├─ OCE_SUPPORT                    → OceSendFilsDiscoveryAction
├─ CFG_RSNO_SUPPORT               → WFA OUI 拷贝
├─ CONFIG_OWE_SUPPORT             → OWE_TRANS_OUI
├─ DOT11R_FT_SUPPORT              → AUTH_MODE_FT
├─ WSC_INCLUDED                   → WscCheckPeerDPID, WscSendUPnPMessage
├─ WSC_AP_SUPPORT                 → pPeerWscIe 分配/释放
├─ BAND_STEERING / CCN67_BS_SUPPORT → IsHtSupport/VhtSupport
├─ WH_EVENT_NOTIFIER              → HTCapability/VHTCap 记录
├─ DOT11_HE_AX                    → parse_he_beacon_probe_rsp_ies, EID_EXT_SHORT_SSID_LIST
├─ DOT11_VHT_AC                   → IE_VHT_CAP/IE_VHT_OP/IE_CH_SWITCH_WRAPPER
│  └─ CFG_BIG_ENDIAN              → 字节序转换
├─ DOT11N_DRAFT3                  → PeerBeaconAndProbeRspSanity2
├─ AP_SCAN_SUPPORT || CONFIG_STA_SUPPORT → MlmeScanReqSanity
├─ EM_PLUS_SUPPORT                → ACL 逐接口检查
├─ RSSI_FEEDBACK                  → RALINK_OUI RSSI 请求
├─ DOT11W_PMF_SUPPORT            → CATEGORY_PD
├─ DOT11_N_SUPPORT                → Broadcom 预标准 HT IE
├─ CONFIG_RCSA_SUPPORT           → CSA IE 保存
├─ EXT_BUILD_CHANNEL_LIST || RT_CFG80211_SUPPORT → IE_COUNTRY
├─ CFG_BIG_ENDIAN                 → le2cpu32/le2cpu64/le2cpu16 转换
└─ DOT11_EHT_BE (PeerProbeReqSanity)
   └─ EID_EXT_EHT_MULTI_LINK / EID_EXT_EHT_CAPS / EID_EXT_EHT_OP
```

### 5. 函数指针

| 位置 | 函数指针 | 调用方式 | 用途 |
|------|---------|---------|------|
| L1460-1463 | `ops->mac_entry_lookup` | `wdev->wdev_ops` 指向的结构体函数指针 | 在 `IE_OPERATING_MODE_NOTIFY` 处理中查找 MAC 表项 |

### 6. 返回值未检查

#### 非 void 返回值——已检查

| 函数 | 返回值类型 | 检查方式 | 行号 |
|------|-----------|---------|------|
| `os_alloc_mem` | `INT` (指针输出参数) | `if (pPeerWscIe == NULL) return FALSE;` | 783 |
| `os_alloc_mem (ml_info)` | `INT` (指针输出参数) | `if (!ml_info)` 检查 | 390 |
| `entry_get` | `MAC_TABLE_ENTRY*` | 未直接检查 NULL 指针 | 142, 249 |
| `hc_radio_query` | `INT` | `== HC_STATUS_OK` 比较 | 1585 |
| `eht_get_ies` | `int` | `< 0` 检查 | 1517 |
| `parse_multi_link_ie` | `int` | `< 0` 检查 | 476, 1525 |
| `BssTableSearch` | `ULONG` | `!= BSS_NOT_FOUND` 检查 | 500 |
| `MboParseApMboIE` | `BOOLEAN` | 赋值给 `bMboAPAssocDisallow` | 1268-1269 |
| `parse_support_ext_rate_ie` | `INT` | `== FALSE` 检查 | 1292 |
| `GetStaCfgByWdev` | `PSTA_ADMIN_CONFIG` | `? :` 三目运算检查 NULL | 762-763 |
| `scan_in_run_state` | `BOOLEAN` | if 条件直接使用 | 1114 |
| `NdisEqualMemory` | `int` | 作为 if 条件使用（宏展开为 memcmp 取反） | 各处 |

#### 非 void 返回值——未检查（需关注）

| 函数 | 行号 | 问题描述 |
|------|------|---------|
| `entry_get` (L142) | `MlmeDelBAReqSanity` | 返回值 `entry` 未检查 NULL，下一行直接 `entry->Addr` 解引用 |
| `entry_get` (L249) | `PeerAddBARspActionSanity` | 返回值 `pEntry` 未检查 NULL，下一行 `pEntry->ba_info` 解引用 |
| `get_scan_tab_by_wdev` (L368) | `parse_mbssid_subelement` | 返回值 `ScanTab` 未检查 NULL，line 498 直接使用 |
| `HcGetBandByChannel` (L2403) | `PeerProbeReqSanity` | 返回值 `current_band` 未检查 |
| `ApCheckAccessControlList` (L2306, L2318) | `PeerProbeReqSanity` | 返回值被用作 if 条件——实际已检查，不是问题 |
| `check_vendor_ie` | L1134 | void 函数——不适用 |
| `OceCheckOceCap` | L1283 | 返回值赋值给 `bHasOceIE`——已检查 |
| `hc_get_channel_ctrl` | L1864, L1880, L1895, L1930 | 返回值指针直接解引用 `pChCtrl->ChListNum`——未检查 NULL |

**关键未检查**: `entry_get` 的返回值在 L142 和 L249 处未做 NULL 检查就直接解引用。如果 `pInfo->Wcid` 超出有效范围或表项不存在，`entry_get` 可能返回 NULL，导致空指针解引用崩溃。

#### void 返回值

以下函数返回 void，不适用返回值检查：
- `os_free_mem`, `os_zero_mem`, `os_move_mem`
- `NdisMoveMemory`, `NdisCopyMemory`, `NdisZeroMemory`
- `RTMPZeroMemory`, `RTMPMoveMemory`
- `MTWF_DBG`（宏）
- `txbf_set_oui`, `txbf_clear_oui`
- `OceSendFilsDiscoveryAction`
- `WscCheckPeerDPID`
- `parse_addba_option_element`
- `parse_he_beacon_probe_rsp_ies`
- `customer_check_vendor_ie`
- `RTMPSetTimer`
- `copy_to_vie`（本文件 static inline）
- `mt_rcu_read_lock`, `mt_rcu_read_unlock`（宏）
- `OceParseStaOceIE`
- `WscSendUPnPMessage`

### 7. 错误静默消耗

| 模式 | 出现次数 | 说明 |
|------|---------|------|
| `if (pPeerWscIe) os_free_mem(pPeerWscIe); return FALSE;` | ~25 次 | 标准清理+返回模式——非静默消耗 |
| `MTWF_DBG(...)` + `return FALSE;` | ~20 次 | 错误日志后返回——正确 |
| 直接 `return FALSE;` | 少量 | 条件不满足时直接返回无日志（如 L121 `IS_WCID_VALID` 检查失败不打印日志） |
| `entry_get` 未检查 NULL 直接解引用 | 2 处 | L142, L249——如果返回 NULL，不会打印错误日志，直接静默崩溃 |

**结论**: 整体错误处理以 `MTWF_DBG + return FALSE` 为标准模式，质量较好。但有 2 处 `entry_get` 返回 NULL 时静默崩溃的风险。

### 8. 其他模块

| 模块范围 | 函数数量 | 函数列表 |
|---------|---------|---------|
| hw_ctrl | 3 | `hc_get_channel_ctrl`, `hc_radio_query`, `HcGetBandByChannel` |
| os/linux | 4 | `os_alloc_mem`, `os_free_mem`, `os_zero_mem`, `os_move_mem` |
| feature/txbf | 2 | `txbf_set_oui`, `txbf_clear_oui` |
| feature/oce | 3 | `OceCheckOceCap`, `OceParseStaOceIE`, `OceSendFilsDiscoveryAction` |
| feature/mbo | 1 | `MboParseApMboIE` |
| feature/wps | 2 | `WscCheckPeerDPID`, `WscSendUPnPMessage` |
| protocol/ax | 1 | `parse_he_beacon_probe_rsp_ies` |
| protocol/be | 1 | `eht_get_ies` |
| common (其他) | 15+ | IE 解析, vendor, scan 等 |
| mgmt (entrytb) | 3 | `entry_get`, `get_scan_tab_by_wdev`, `GetStaCfgByWdev` |
| ap | 1 | `ApCheckAccessControlList` |
| sta | 1 | `GetTimBit` |
| Linux 内核 | 1 | `netif_running` |

### 9. 异常处理对比

| 场景 | 处理方式 | 评价 |
|------|---------|------|
| 内存分配失败 (os_alloc_mem) | `if (ptr==NULL) { MTWF_DBG(error); return FALSE; }` | [正确] 正确 |
| 消息长度异常 | `MTWF_DBG + return FALSE` | [正确] 正确 |
| IE 解析失败 | `MTWF_DBG + 清理 + return FALSE` | [正确] 正确 |
| 指针返回值未检查 | L142/L249 无 NULL 检查直接解引用 | [错误] 潜在崩溃 |
| 条件编译的保护 | 所有条件编译内函数调用都有对应宏守卫 | [正确] 正确 |
| 资源泄露预防 | 每个 return FALSE 前都有 `os_free_mem(pPeerWscIe)` | [正确] 正确 |
| RCU 锁范围 | `mt_rcu_read_lock/unlock` 配对正确 | [正确] 正确 |

### 10. 并发分析

| 方面 | 分析 |
|------|------|
| IRQL 标注 | 多处注释 `IRQL = DISPATCH_LEVEL` |
| RCU 保护 | `mt_rcu_read_lock/unlock` 在 DOT11_EHT_BE 分支内使用（L298/L305/L314） |
| 全局/静态变量 | 此文件内无可疑的全局竞争——但 `txbf_clear_oui()` (L837) 操作的是 TXBF 模块的全局状态 |
| `pPeerWscIe` | 栈上指针，非共享数据，无并发问题 |
| 函数重入 | `PeerBeaconAndProbeRspSanity` 使用栈变量，可重入 |

**关注点**: `txbf_clear_oui()` 在 PeerBeaconAndProbeRspSanity 中被调用，如果 TXBF 模块内部状态有锁保护则安全，否则需要确认。

---

## 第三部分：8 维自检

### 维度 1：搜索完整性
- [正确] 对每个标识符进行了至少 Step 1 判断
- [正确] 宏搜索覆盖 include/ 下所有 .h
- [警告] .c 搜索按模板规则（声明路径推导对应 .c），但部分函数（`RTMPZeroMemory`, `get_apidx_by_addr`）的派生路径在本搜索范围内未命中

### 维度 2：有源码明确性
- [正确] 所有找到 .c 实现的开源函数都已标注文件路径和行号
- [正确] 所有宏定义都已标注 .h 位置和行号
- [正确] 无"可能闭源"表述

### 维度 3：条件编译完整性
- [正确] 宏嵌套结构已用树形图标注
- [正确] 每个 `#ifdef` 内的外部调用都标明了依赖的条件宏

### 维度 4：函数指针完整性
- [正确] 识别出 1 处函数指针调用（`ops->mac_entry_lookup`）

### 维度 5：返回值检查准确度
- [正确] 区分了非 void/void/宏三类
- [正确] 对指针返回值标出是否解引用、是否有 NULL 检查
- [正确] 指明了 `IS_ENTRY_MLO` 是宏内先解引用再比较，不算对 pEntry 的 NULL 保护

### 维度 6：错误静默消耗
- [正确] 识别了 `entry_get` 未检查返回值的静默崩溃风险
- [正确] 整体错误日志覆盖率高

### 维度 7：跨模块依赖
- [正确] 按模块分组列出所有外部依赖

### 维度 8：并发分析
- [正确] RCU 锁使用正确
- [正确] 识别了 txbf_clear_oui 的全局状态访问需排查

---

## 第四部分：关键风险摘要

1. **`entry_get` 返回值未检查 NULL** (2 处: L142, L249)：
   - `MlmeDelBAReqSanity` L142: `entry = entry_get(pAd, pInfo->Wcid);` 后直接 `entry->Addr`
   - `PeerAddBARspActionSanity` L249: `pEntry = entry_get(pAd, Wcid);` 后直接 `pEntry->ba_info`
   - 如果 WCID 对应的表项不存在，`entry_get` 返回 NULL，触发空指针解引用

2. **`hc_get_channel_ctrl` 返回值未检查 NULL** (4 处: L1864, L1880, L1895, L1930)：
   - 如果 `pAd->hdev_ctrl` 未初始化或为 NULL，返回值可能为 NULL
   - 后续直接解引用 `pChCtrl->ChListNum`

3. **`get_scan_tab_by_wdev` 返回值未检查 NULL** (1 处: L368)

4. **`txbf_clear_oui()` 并发安全**：在无锁的 Beacon/ProbeRsp 处理路径中调用，需要确认 TXBF 模块内部是否自保护

---

## 统计汇总

| 指标 | 数值 |
|------|------|
| 总外部调用标识符（去重） | ~96 |
| 宏定义（Step 1 命中） | 44 |
| static inline 命中 | 0 |
| .c 开源实现（Step 3 命中） | 52 |
| 需扩展搜索 | 4 (RTMPZeroMemory, RTMPMoveMemory, get_apidx_by_addr, RtmpOsGetNetDevName) |
| 有源码 | 0 |
| 条件编译嵌套层级 | 最深 4 层 |
| 函数指针调用 | 1 |
| 返回值未检查（高风险） | 2 (entry_get) + 4 (hc_get_channel_ctrl) + 1 (get_scan_tab_by_wdev) |
| 错误静默消耗（可能崩溃） | 2 处 |
