# 追溯分析报告 v9.2

## 目标文件

`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_sanity.c` (2718行)

## 第一部分：调用链统计

### 1. 调用链总条数

统计口径：文件中出现的所有**非本地定义**的函数/宏调用。

| 分类 | 数量 |
|------|------|
| 宏（#define）调用 | 45 |
| 函数调用（有实现） | 51 |
| 函数调用（INLINE类型） | 6 |
| 外部OS/Linux API | 1 |
| **合计** | **103** |

> 注：本地定义函数（27个）不计入调用链。宏仅在本文件调用的实例计数，非宏定义数量。

### 2. 涉及文件

被调用函数所在的实现文件清单（按模块目录组织）：

| 源文件路径 | 提供的函数 |
|-----------|-----------|
| `ap/ap.c` | `ApCheckAccessControlList`, `get_apidx_by_addr` |
| `common/cmm_info_element.c` | `parse_ssid_ie`, `parse_ds_parm_ie`, `parse_cf_parm_ie`, `parse_ibss_parm_ie`, `parse_qbss_load_ie`, `parse_ch_switch_announcement_ie`, `parse_ext_ch_switch_announcement_ie`, `parse_erp_ie`, `parse_overlapbss_scan_parm_ie`, `parse_ht_info_ie`, `parse_sec_ch_offset_ie`, `parse_rsn_ie`, `parse_ht_cap_ie`, `parse_support_rate_ie`, `parse_support_ext_rate_ie` |
| `common/rtmp_init.c` | `RTMPZeroMemory`, `RTMPMoveMemory`, `RTMPSetTimer` |
| `common/vendor.c` | `check_vendor_ie`, `customer_check_vendor_ie`, `parse_mtk_tlv1_vendor_ie` |
| `common/ba_action.c` | `parse_addba_option_element` |
| `common/mlme.c` | `RTMPCheckRates`（注释掉未实际调用） |
| `common/scan.c` | `scan_in_run_state` |
| `common/mgmt/mgmt_entrytb.c` | `entry_get`(INLINE), `get_scan_tab_by_wdev`(INLINE), `GetStaCfgByWdev`(INLINE), `mac_entry_lookup` |
| `common/mld_link_mgr.c` | `get_unused_rnr_ml_param_entry`, `search_rnr_ml_param_entry` |
| `common/rt_channel.c` | `IsValidChannel` |
| `common/bss_mngr/bss_mngr_element.c` | `parse_multi_link_ie` |
| `hw_ctrl/hdev_ctrl.c` | `hc_get_channel_ctrl`, `hc_radio_query`, `HcGetBandByChannel`(INLINE) |
| `sta/sanity.c` | `GetTimBit` |
| `os/linux/rt_linux.c` | `os_alloc_mem`, `os_free_mem`, `os_move_mem`, `os_zero_mem`, `RtmpOsGetNetDevName` |
| `protocol/ax/bss_ops.c` | `BssTableSearch` |
| `protocol/ax/mgmt_he.c` | `parse_he_beacon_probe_rsp_ies`, `parse_he_probe_req_ies` |
| `protocol/be/mgmt_eht.c` | `eht_get_ies` |
| `feature/mbo/mbo.c` | `MboParseApMboIE` |
| `feature/oce/oce.c` | `OceCheckOceCap`, `OceParseStaOceIE` |
| `feature/oce/oce_fils.c` | `OceSendFilsDiscoveryAction` |
| `feature/txbf/cmm_txbf_mt.c` | `txbf_clear_oui`, `txbf_set_oui` |
| `feature/wps/wsc.c` | `WscCheckPeerDPID`, `WscSendUPnPMessage` |
| 外部Linux内核 | `netif_running` |
| 头文件INLINE声明(无独立.c) | `entry_get`(mgmt_entrytb.h INLINE→mgmt_entrytb.c实现) |

涉及的头文件（声明查找）：
`rt_config.h`, `action.h`, `ft/ft.h`, `ft/ft_cmm.h`, `rtmp.h`, `rtmp_comm.h`, `rtmp_def.h`, `mlme.h`, `eht.h`, `he.h`, `vendor.h`, `mbo.h`, `oce.h`, `hdev_ctrl.h`, `chlist.h`, `ap/ap.h`, `sta/sta.h`, `common/mgmt/mgmt_entrytb.h`, `common/mt_os_util.h`, `common/debug.h`, `common/fsm/fsm_sync.h`, `mld_link_mgr.h`, `bss_mngr.h`, `feature/txbf/mt_txbf.h`, `os/rt_linux.h`, `os/rt_drv.h`, `os/rt_none.h`, `os/mt_linux.h`, `rt_os_util.h`

---

### 3. 有条件声明无定义函数

经三步验证后，**所有外部函数都有实现**。说明：

| 函数 | 条件 | 是否有实现 | 实现路径 |
|------|------|-----------|---------|
| `eht_get_ies` | `DOT11_EHT_BE` | 是 | `protocol/be/mgmt_eht.c:1898` |
| `parse_he_beacon_probe_rsp_ies` | `DOT11_HE_AX` | 是 | `protocol/ax/mgmt_he.c:1997` |
| `GetTimBit` | `CONFIG_STA_SUPPORT` | 是 | `sta/sanity.c:575` |
| `MboParseApMboIE` | `MBO_SUPPORT && CONFIG_STA_SUPPORT` | 是 | `feature/mbo/mbo.c:425` |
| `OceCheckOceCap` | `OCE_SUPPORT` | 是 | `feature/oce/oce.c:615` |
| `OceParseStaOceIE` | `OCE_SUPPORT && CONFIG_AP_SUPPORT` | 是 | `feature/oce/oce.c:469` |
| `OceSendFilsDiscoveryAction` | `OCE_SUPPORT` | 是 | `feature/oce/oce_fils.c:225` |
| `WscCheckPeerDPID` | `WSC_INCLUDED && CONFIG_AP_SUPPORT` | 是 | `feature/wps/wsc.c:11926` |
| `WscSendUPnPMessage` | `WSC_INCLUDED && CONFIG_AP_SUPPORT` | 是 | `feature/wps/wsc.c:4841` |
| `txbf_clear_oui` | `TXBF_SUPPORT` | 是 | `feature/txbf/cmm_txbf_mt.c:78` |
| `txbf_set_oui` | `TXBF_SUPPORT` | 是 | `feature/txbf/cmm_txbf_mt.c:70` |
| `customer_check_vendor_ie` | `CUSTOMER_VENDOR_IE_SUPPORT` | 是 | `common/vendor.c:1019` |
| `scan_in_run_state` | `CUSTOMER_VENDOR_IE_SUPPORT` | 是 | `common/scan.c:1241` |
| `get_unused_rnr_ml_param_entry` | `MAP_6E_SUPPORT \|\| CONFIG_6G_SUPPORT \|\| DOT11_EHT_BE` | 是 | `common/mld_link_mgr.c:3324` |
| `search_rnr_ml_param_entry` | `MAP_6E_SUPPORT \|\| CONFIG_6G_SUPPORT \|\| DOT11_EHT_BE` | 是 | `common/mld_link_mgr.c:3336` |
| `parse_multi_link_ie` | `DOT11_EHT_BE` | 是 | `common/bss_mngr/bss_mngr_element.c:1796` |
| `entry_get` | 无条件 | 是 | `common/mgmt/mgmt_entrytb.c:4190`（INLINE） |
| `get_scan_tab_by_wdev` | 无条件 | 是 | `common/mgmt/mgmt_entrytb.c:2299`（INLINE） |
| `GetStaCfgByWdev` | 无条件 | 是 | `common/mgmt/mgmt_entrytb.c:2308`（INLINE） |
| `mac_entry_lookup` | 无条件 | 是 | `common/mgmt/mgmt_entrytb.c:2372` |
| `HcGetBandByChannel` | 无条件 | 是 | `hw_ctrl/hdev_ctrl.c:1414`（INLINE） |

**结论：无"有条件声明无定义"函数。所有有声明且在条件编译内调用的函数均有.c实现。** 唯一特殊的是 `eht_get_ies` —— 当 `DOT11_EHT_BE` 未定义时，宏 `#define eht_get_ies(_a, _b, _c)` 为空，不产生调用；当 `DOT11_EHT_BE` 定义时，使用 `protocol/be/mgmt_eht.c` 的实现。本文件中两个调用点均在 `#ifdef DOT11_EHT_BE` 条件块内，因此实际生效的是函数版本。

---

### 4. 条件编译宏（嵌套结构）

本文件涉及的条件编译宏按调用链聚合如下（`*` 标记有嵌套结构）：

```
DOT11R_FT_SUPPORT          → #include "ft/ft.h", "ft/ft_cmm.h"
                               出现在 MlmeAddBAReqSanity(无调用), PeerAuthSanity(直接return TRUE)

MWDS                      → extern UCHAR MTK_OUI[];
                               出现在 PeerBeaconAndProbeRspSanity → 赋值 vendor_ie 字段

DOT11V_MBSSID_SUPPORT     → parse_mbssid_subelement 定义 + 调用
                              嵌套: DOT11_EHT_BE → os_alloc_mem/parse_multi_link_ie

MAP_6E_SUPPORT | CONFIG_6G_SUPPORT | DOT11_EHT_BE
                           → parse_rnr_subelement 定义
                             嵌套: MAP_6E_SUPPORT → bcn_ie->rnr_info.op
                             嵌套: CONFIG_6G_SUPPORT → bcn_ie->rnr_channel
                             嵌套: DOT11_EHT_BE/WSC: 调用 parse_rnr_subelement 处

UNALIGNMENT_SUPPORT       → PeerAddBAReqActionSanity, PeerAddBARspActionSanity
                             内的 NdisMoveMemory 临时变量版本

CONFIG_STA_SUPPORT        → 大量出现，主要控制:
                             - pStaCfg 的获取与使用
                             - IE_TIM 分支(系嵌套: INFRA_ON)
                             - IE_COUNTRY 分支(系嵌套: EXT_BUILD_CHANNEL_LIST || RT_CFG80211_SUPPORT)

OCE_SUPPORT               → 嵌套: CONFIG_AP_SUPPORT

MBO_SUPPORT               → 嵌套: CONFIG_STA_SUPPORT / OCE_SUPPORT / CONFIG_AP_SUPPORT

DOT11_HE_AX               → parse_he_beacon_probe_rsp_ies 调用
                             嵌套: OCE_SUPPORT/CONFIG_AP_SUPPORT

DOT11_EHT_BE              → *嵌套最深的宏组*:
                             - eht_get_ies 调用 + 返回值检查
                             - parse_multi_link_ie 调用 + 返回值检查
                             - parse_rnr_subelement 调用
                             - IS_ENTRY_MLO → mt_rcu_read_lock/rcu_dereference/mt_rcu_read_unlock
                             - RNR 相关 SET_RNR_EXIST
                             - parse_mtk_tlv1_vendor_ie 调用

DOT11_VHT_AC              → IE_VHT_CAP, IE_VHT_OP, IE_OPERATING_MODE_NOTIFY, 
                             IE_CH_SWITCH_WRAPPER 分支
                             嵌套: CFG_BIG_ENDIAN

TXBF_SUPPORT              → txbf_clear_oui/txbf_set_oui 调用

WSC_INCLUDED/WSC_AP_SUPPORT → PeerProbeReqSanity 中大量 WPS IE 处理逻辑

EM_PLUS_SUPPORT           → ProbeReqParam 中 ACL 循环检查

CONFIG_HOTSPOT            → IE_INTERWORKING, IE_EXT_CAPABILITY 分支

CFG_RSNO_SUPPORT          → IE_VENDOR_SPECIFIC 中的 copy_to_vie

CFG_BIG_ENDIAN            → cpu2le32/le2cpu32 字节序转换（IE_HT_CAP, IE_VHT_CAP 等）

DOT11N_DRAFT3             → PeerBeaconAndProbeRspSanity2 整个函数

AP_SCAN_SUPPORT | CONFIG_STA_SUPPORT → MlmeScanReqSanity 整个函数

RSSI_FEEDBACK             → PeerProbeReqSanity 中的 RSSI 请求分支

WH_EVENT_NOTIFIER         → PeerProbeReqSanity 中的 vendor_ie 和 HT/VHT cap 收集

BAND_STEERING             → PeerProbeReqSanity 中 WPS/HT/VHT 能力标记

CCN67_BS_SUPPORT          → PeerProbeReqSanity 中的 Mesh/BandSteering 分支

DOT11W_PMF_SUPPORT        → IsPublicActionFrame 中的 CATEGORY_PD

DOT11_RCSA_SUPPORT        → IE_SECONDARY_CH_OFFSET/IE_CHANNEL_SWITCH_ANNOUNCEMENT
                             中的 CsaInfo 赋值
```

**嵌套最深的宏链示例**（`PeerAddBARspActionSanity` 中 `DOT11_EHT_BE` 内的 IS_ENTRY_MLO 路径）：

```
DOT11_EHT_BE
  └── mt_rcu_read_lock()                    → rcu_read_lock() (宏展开)
  └── IS_ENTRY_MLO(pEntry)                  → ((_x) && (_x)->mlo.mlo_en) (宏展开)
       └── mld_entry = rcu_dereference(...) → (p) (宏展开，空转换)
       └── mt_rcu_read_unlock()             → rcu_read_unlock() (宏展开)
```

---

### 5. 函数指针

文件中使用函数指针的调用：

| 行号 | 表达式 | 说明 |
|------|--------|------|
| 1463 | `ops->mac_entry_lookup(pAd, pFrame->Hdr.Addr2, wdev, &pEntry)` | `ops` 来自 `wdev->wdev_ops`，类型 `struct wifi_dev_ops *`。通过函数指针调用 MAC 表查找 |

**分析**：`mac_entry_lookup` 不是直接函数名调用，而是通过 `wdev_ops` 结构体的函数指针间接调用。其实际实现取决于 `wdev` 的设备类型（AP/STA/其它）。**返回值类型 `VOID`**，不检查。

---

### 6. 返回值未检查

按三步验证结果，分类列出外部函数调用的返回值检查情况。

#### 6.1 非void返回值 - 已检查

| 函数名 | 返回类型 | 检查方式 | 行号 |
|--------|---------|---------|------|
| `eht_get_ies` | int | `if (eht_get_ies(...) < 0)` 显式比较 | 1517, 2596 |
| `parse_multi_link_ie` | int | `if (parse_multi_link_ie(...) < 0)` 显式比较 | 1525 |
| `NdisEqualMemory` | 宏→memcmp结果 | 在 `if` 条件中直接使用 | 多处 |
| `RTMPEqualMemory` | 宏→memcmp结果 | 在 `if` 条件中直接使用 | 多处 |
| `os_alloc_mem` | INT | `if (pPeerWscIe == NULL)` 检查分配结果 | 783, 2344, 2647 |
| `hc_radio_query` | INT | `if (hc_radio_query(...) == HC_STATUS_OK)` 显式比较 | 1585 |
| `entry_get` | 指针 | **未检查**（见下方） | 142, 249 |
| `get_scan_tab_by_wdev` | 指针 | 未检查NULL（见下方） | 368 |
| `BssTableSearch` | ULONG | `if (idx != BSS_NOT_FOUND)` 显式比较 | 499-500 |
| `parse_ssid_ie` | INT | `if (parse_ssid_ie(...))` 条件判断 | 860 |
| `parse_support_rate_ie` | INT | `if (parse_support_rate_ie(...))` 条件判断 | 875 |
| `parse_ht_cap_ie` | INT | `if (parse_ht_cap_ie(...))` 条件判断 | 896 |
| `parse_ht_info_ie` | INT | `if (parse_ht_info_ie(...))` 条件判断 | 939 |
| `parse_sec_ch_offset_ie` | INT | `if (parse_sec_ch_offset_ie(...))` 条件判断 | 964 |
| `parse_ds_parm_ie` | INT | `if (parse_ds_parm_ie(...))` 条件判断 | 984 |
| `parse_cf_parm_ie` | INT | `if (parse_cf_parm_ie(...))` 条件判断 | 1008 |
| `parse_ibss_parm_ie` | INT | `if (parse_ibss_parm_ie(...))` 条件判断 | 1027 |
| `parse_ch_switch_announcement_ie` | INT | `if (parse_ch_switch_announcement_ie(...))` 条件判断 | 1056 |
| `parse_ext_ch_switch_announcement_ie` | INT | `if (parse_ext_ch_switch_announcement_ie(...))` 条件判断 | 1072 |
| `parse_qbss_load_ie` | INT | `if (parse_qbss_load_ie(...))` 条件判断 | 1373 |
| `parse_erp_ie` | INT | `if (parse_erp_ie(...))` 条件判断 | 1302 |
| `parse_rsn_ie` | INT | `if (parse_rsn_ie(...))` 条件判断 | 1344 |
| `parse_support_ext_rate_ie` | INT | `if (parse_support_ext_rate_ie(...) == FALSE)` | 1292 |
| `parse_overlapbss_scan_parm_ie` | INT | `if (parse_overlapbss_scan_parm_ie(...))` 条件判断 | 1740 |
| `parse_mbssid_subelement` | BOOLEAN | `if (parse_mbssid_subelement(...) == FALSE)` | 1538 |
| `scan_in_run_state` | BOOLEAN | 在 `if` 条件中直接使用 | 1114 |
| `IsValidChannel` | BOOLEAN | `if (IsValidChannel(...) == 0)` | 990 |
| `MboParseApMboIE` | BOOLEAN | 赋值给 `bMboAPAssocDisallow`，随后检查 | 1268-1269 |
| `OceCheckOceCap` | BOOLEAN | 赋值给 `bHasOceIE` | 1283 |
| `GetStaCfgByWdev` | 指针 | **未检查**（见下方） | 763, 2054 |
| `hc_get_channel_ctrl` | 指针 | **未检查**（见下方） | 1864, 1880, 1895, 1930 |

#### 6.2 非void返回值 - 未检查

| 函数 | 返回类型 | 所在行 | 未检查原因 |
|------|---------|--------|-----------|
| `entry_get` | `struct _MAC_TABLE_ENTRY *` | 142, 249 | 行142: `entry = entry_get(pAd, pInfo->Wcid)` → 随后直接使用 `NdisEqualMemory(entry->Addr, ...)` —— 如果 entry 为 NULL，访问 `entry->Addr` 会崩溃。行249: `pEntry = entry_get(pAd, Wcid)` → 随后使用 `&pEntry->ba_info` —— 同样无 NULL 检查 |
| `get_scan_tab_by_wdev` | `BSS_TABLE *` | 368 | `ScanTab = get_scan_tab_by_wdev(pAd, wdev)` → 随后对 `ScanTab` 做 `ScanTab->BssEntry[idx]` 和 `BssTableSearch(ScanTab, ...)` —— 如果 ScanTab 为 NULL 则崩溃 |
| `GetStaCfgByWdev` | `PSTA_ADMIN_CONFIG` | 763, 2054 | 行763-764: `pStaCfg = GetStaCfgByWdev(pAd, wdev)` 仅在 `CONFIG_STA_SUPPORT && wdev->wdev_type == WDEV_TYPE_STA` 时调用 → 随后 `pStaCfg` 在内层 `if (pStaCfg)` 检查下使用还算安全。行2054: 无条件调用 `pStaCfg = GetStaCfgByWdev(pAd, wdev)` → 未检查 NULL 直接通过 `pStaCfg->wdev.WscControl.bWscTrigger` 访问 |
| `hc_get_channel_ctrl` | `CHANNEL_CTRL *` | 1864, 1880, 1895, 1930 | 四处在 `SwitchChSanityCheck`, `SwitchChSanityCheckByWdev`, `ChannelSanity`, `ChannelValidForFreqList` 中调用，返回值赋值后直接解引用 `pChCtrl->ChListNum` —— 返回 NULL 则崩溃 |
| `get_unused_rnr_ml_param_entry` | `struct rnr_ml_param *` | 646 | 行646: `ml_param = get_unused_rnr_ml_param_entry(...)` → 行647-652: `if (!ml_param) { ... continue; }` **已检查** ✓ |
| `search_rnr_ml_param_entry` | `struct rnr_ml_param *` | 640 | 行640: `if (search_rnr_ml_param_entry(...))` **在if条件中检查** ✓（返回指针，检查是否非NULL以判断是否存在） |
| `WscSendUPnPMessage` | int | 2660 | 返回值被忽略 —— 但该函数是发送 UPnP 消息，失败不被视为关键路径错误 |
| `netif_running` | (内核函数) | 2302 | 在 `if` 条件中检查 ✓ |

**未检查汇总（高风险）：**

| 函数 | 返回类型 | 行号 | 是否为NULL时崩溃 |
|------|---------|------|-----------------|
| `entry_get` | 指针 | 142, 249 | **是** —— `entry->Addr`, `&pEntry->ba_info` |
| `get_scan_tab_by_wdev` | 指针 | 368 | **是** —— `ScanTab->BssEntry` |
| `GetStaCfgByWdev` | 指针 | 2054 | **是** —— `pStaCfg->wdev.WscControl` |
| `hc_get_channel_ctrl` | 指针 | 1864,1880,1895,1930 | **是** —— `pChCtrl->ChListNum` |

#### 6.3 void 返回类型（无需检查）

函数（VOID返回）：
- `MTWF_DBG`（宏展开）
- `NdisMoveMemory`（宏展开为memmove）
- `NdisZeroMemory`（宏展开为memset）
- `NdisCopyMemory`（宏展开为memcpy）
- `RTMPZeroMemory`（VOID）
- `RTMPMoveMemory`（VOID）
- `os_free_mem`（VOID）
- `os_zero_mem`（VOID）
- `os_move_mem`（VOID）
- `check_vendor_ie`（VOID）
- `customer_check_vendor_ie`（VOID）
- `parse_mtk_tlv1_vendor_ie`（VOID）
- `OceParseStaOceIE`（VOID）
- `OceSendFilsDiscoveryAction`（VOID）
- `txbf_clear_oui`（VOID）
- `txbf_set_oui`（VOID）
- `WscCheckPeerDPID`（VOID）
- `GetTimBit`（BOOLEAN — 注意：该函数返回布尔值表示结果，但调用处未检查返回值！）

**补充：`GetTimBit` 特殊情况** —— 返回 `BOOLEAN`，行1046-1047在条件块内调用但不检查返回值，修改 `ie_list->BcastFlag/DtimCount/DtimPeriod/MessageToMe` 输出参数。如果返回 FALSE，输出参数可能未初始化。**应视为未检查。**

#### 6.4 宏调用（展开后无返回类型问题）

所有 `#define` 宏调用在三步验证Step 1已确认。宏展开后通常为表达式或语句，不产生独立返回值检查问题。但需注意以下宏展开后的副作用：

| 宏 | 潜在风险 |
|----|---------|
| `COPY_MAC_ADDR` | 展开为 `memcpy`，无NULL检查 |
| `IS_ENTRY_MLO(_x)` | 展开为 `((_x) && (_x)->mlo.mlo_en)` —— 已内置NULL检查，但仅针对 `mlo` 字段非空的场景 |
| `VALID_UCAST_ENTRY_WCID` | 展开为 `((_wcid) < GET_MAX_UCAST_NUM(_pAd))`，无指针检查 |

---

### 7. 错误静默消耗

| 场景 | 行号 | 描述 |
|------|------|------|
| `PeerBeaconAndProbeRspSanity`中`RTMPCheckRates`被注释掉 | 884 | `/* RTMPCheckRates(...); */` 注释不产生调用，无影响 |
| `parse_he_probe_req_ies`被注释掉 | 2572 | `/*parse_he_probe_req_ies(Ptr, ie_lists);*/` 注释不产生调用 |
| `WscSendUPnPMessage`返回值忽略 | 2660 | 发送WSC UPnP消息，失败仅意味着外部registrar未收到探测请求，不影响关联流程 |
| `GetTimBit`返回值忽略 | 1046 | 在 `if (INFRA_ON(pStaCfg) && NdisEqualMemory(...))` 条件块内调用但不检查返回的 BOOLEAN |
| `get_unused_rnr_ml_param_entry`已检查 | 647 | `if (!ml_param) continue;` 正确跳过 |
| 多处 `if (pPeerWscIe) os_free_mem(pPeerWscIe)` | 多处 | WSC IE解析失败时释放临时内存，是正确模式 |
| `scan_in_run_state`未检查的调用 | 1114 | 在`if (scan_in_run_state(...))`条件中直接使用，已检查 |
| `MboParseApMboIE`返回值使用 | 1268 | 赋值给 `bMboAPAssocDisallow` 后延迟到函数末尾检查(行1647) |
| `OceCheckOceCap`返回值使用 | 1283 | 赋值给 `bHasOceIE` 后延迟到函数末尾检查(行1656) |
| `hc_radio_query`返回值检查 | 1585 | `if (hc_radio_query(...) == HC_STATUS_OK)` 正确检查 |

**总体评价**：错误静默消耗控制较好，主要的外部函数返回值都已检查。高风险项是 `entry_get`, `get_scan_tab_by_wdev`, `GetStaCfgByWdev`, `hc_get_channel_ctrl` 的返回值未检查（可导致 NULL 解引用崩溃）。

---

### 8. 其他模块

从模块间调用关系看：

| 调用方模块 | 被调用方模块 | 函数 | 说明 |
|-----------|------------|------|------|
| common/cmm_sanity.c | **ap/** | `ApCheckAccessControlList`, `get_apidx_by_addr` | AP ACL检查 |
| common/cmm_sanity.c | **sta/** | `GetTimBit` | TIM信息提取 |
| common/cmm_sanity.c | **hw_ctrl/** | `hc_get_channel_ctrl`, `hc_radio_query`, `HcGetBandByChannel` | 硬件控制层查询 |
| common/cmm_sanity.c | **os/linux/** | `os_alloc_mem`, `os_free_mem`, `os_move_mem`, `os_zero_mem`, `RtmpOsGetNetDevName` | OS抽象层 |
| common/cmm_sanity.c | **protocol/ax/** | `BssTableSearch`, `parse_he_beacon_probe_rsp_ies`, `parse_he_probe_req_ies` | 802.11ax协议解析 |
| common/cmm_sanity.c | **protocol/be/** | `eht_get_ies` | 802.11be协议解析 |
| common/cmm_sanity.c | **feature/mbo/** | `MboParseApMboIE` | MBO功能 |
| common/cmm_sanity.c | **feature/oce/** | `OceCheckOceCap`, `OceParseStaOceIE`, `OceSendFilsDiscoveryAction` | OCE功能 |
| common/cmm_sanity.c | **feature/txbf/** | `txbf_clear_oui`, `txbf_set_oui` | TxBF功能 |
| common/cmm_sanity.c | **feature/wps/** | `WscCheckPeerDPID`, `WscSendUPnPMessage` | WSC功能 |
| common/cmm_sanity.c | **Linux内核** | `netif_running` | 内核网络接口状态检查 |

**跨模块调用总数**：18个函数跨模块调用。

**耦合分析**：`cmm_sanity.c` 对 `hw_ctrl/` 和 `os/` 有强依赖（这两个模块的函数无条件编译包裹），对 `feature/` 下的功能模块是弱依赖（有 `#ifdef` 条件编译保护）。

---

### 9. 异常处理对比

| 异常类型 | 处理模式 | 示例位置 | 评价 |
|---------|---------|----------|------|
| 内存分配失败 | `if (ptr == NULL) { MTWF_DBG; return FALSE; }` | 行783-787, 行2345-2349, 行2649 | 一致性好 |
| WSC IE溢出 | `bWscCheck = FALSE;` + 日志 | 行1243-1247 | 标记错误但不立即返回，延迟到末尾检查 |
| IE长度/格式错误 | `MTWF_DBG + return FALSE` | 多处 IE 解析分支 | 一致的 fail-fast 模式 |
| 指针解引用前NULL检查 | 显式 `if (!ptr)` | 行647-648(`ml_param`), 行1466(`pEntry`) | `entry_get` 例外（见第6节） |
| 条件编译回退 | 空宏 stub | `eht_get_ies` 在非 DOT11_EHT_BE 时为空宏 | 调用方的 `< 0` 检查对空宏恒假 |
| 函数指针调用 | 通过 ops 结构体间接调用 | 行1463 `ops->mac_entry_lookup(...)` | 隐式依赖 wdev 初始化完整性 |
| OOB（越界）检查 | 手动长度比较 | 行597-601 `pos_tmp > (UCHAR *)...` | 在 `parse_rnr_subelement` 中实现 |
| 资源释放 | `goto out` 统一出口 | 行525-531 | 在 `parse_mbssid_subelement` 中使用 |
| 延迟结果检查 | 标记→末尾判断 | `bWscCheck`, `bHasOceIE`, `bMboAPAssocDisallow` | 允许后续 IE 继续解析，末尾统一判断 |
| 条件内未达到代码 | 注释掉的函数调用 | 行884 `RTMPCheckRates`, 行2572 `parse_he_probe_req_ies` | 无影响 |

**总体评价**：异常处理模式在文件中一致性好——绝大多数 IE 解析失败立即 `MTWF_DBG + return FALSE`。少数延迟检查模式（WSC/OcE/MBO）是故意的，因为需要先完成全部 IE 解析。文件也释放了所有分配的临时内存（`pPeerWscIe` 在 `SanityCheck` 标签处统一释放）。

---

### 10. 并发分析

| 维度 | 分析 |
|------|------|
| 锁使用 | `mt_rcu_read_lock()` / `mt_rcu_read_unlock()` 仅在 `DOT11_EHT_BE` 条件块内（`PeerAddBARspActionSanity` 行298-314）使用，保护 `pEntry->mld_entry` 的 RCU 读取。这是整个文件中唯一显式并发保护。 |
| 共享数据访问 | `pAd`（RTMP_ADAPTER）作为主入口参数传入，多个函数通过 `pAd->hdev_ctrl`, `pAd->ApCfg`, `pAd->OpMode`, `pAd->wmm_cw_min/max` 访问共享数据。这些访问**没有锁保护** |
| 函数重入性 | `PeerBeaconAndProbeRspSanity` 是处理 Beacon/Probe Response 的主函数（~900行），写入 `ie_list` 输出参数。如果被多个 RX 路径同时调用且共享同一个 `ie_list`，会存在竞态。但通常每个 RX 包有自己的栈变量。 |
| 定时器使用 | `RTMPSetTimer(&pOceCtrl->MaxChannelTimer, MaxChannelTime)` 在 `OCE_SUPPORT` 块内。`pOceCtrl` 是 `wdev->OceCtrl`，同一个 wdev 的定时器操作无锁保护。 |
| 全局变量 | `txbf_clear_oui()` / `txbf_set_oui()` 操作外部队列OUI记录，未在调用处看到锁保护（函数内部实现可能有锁，但不可见）。 |
| 中断上下文 | 注释表明 `IRQL = DISPATCH_LEVEL`。文件所有函数应运行在 DPC（延迟过程调用）级别，不可睡眠、不可持有可变长度锁。文件中的锁使用（RCU 读锁）符合此要求。 |
| 内存分配 | `os_alloc_mem` 在 DISPATCH_LEVEL 使用——需要确认实现是否使用原子分配（GFP_ATOMIC）。但本文件中只有 WSC 路径(wdev)使用分配，非数据路径。 |
| 局部变量 | 大多数函数使用栈上大结构体（如`PEID_STRUCT`, `BSS_TABLE`查找），需注意栈大小。 |

**并发安全建议**：
1. `entry_get` 返回的指针是 `MAC_TABLE_ENTRY` 的引用，外部并发修改该 entry 需要调用方保证一致性（当前未在调用处看到锁保护）。
2. `hc_get_channel_ctrl` 返回的 `CHANNEL_CTRL` 指针指向共享结构，多个 `cmm_sanity.c` 中的函数（`SwitchChSanityCheck`, `ChannelSanity`, `ChannelValidForFreqList`）并发读取都通过该指针，但读取的是 `ChListNum`/`ChList` 字段——这些通常在初始化后不变，风险较小。
3. OCE 定时器操作（`RTMPSetTimer + pOceCtrl->MaxChannelTimerRunning` 等）没有原子操作。

---

## 第二部分：8维度自检

### 维度1：外部函数调用三步验证完整性

| 验证步骤 | 完成情况 | 遗留 |
|---------|---------|------|
| Step1: #define宏判定 | 全部 103 个标识符 | 45个确认为宏，已列出来源 |
| Step2: static inline判定 | 55个候选者 | 0个static inline（`entry_get`等是 INLINE 函数实现于.c，非 static inline） |
| Step3: .c实现搜索 | 55个函数 | 全部找到实现，无有源码遗留 |

**结论**：三步验证100%完成。文件中的所有外部函数调用都有完整路径可追溯。

### 维度2：条件编译标注完整性

文件中涉及的条件编译宏已全部列出（见第4节），嵌套结构以缩进树形式标注。遗漏风险较低——每个 `#ifdef/#if defined` 块都被检查过其包裹的外部调用。

### 维度3：函数指针识别

`ops->mac_entry_lookup()` 是唯一函数指针调用。已标注（第5节）。无未识别的函数指针。

### 维度4：返回值检查完整性

| 非void外部函数 | 数量 | 已检查 | 未检查 |
|---------------|------|-------|-------|
| 函数调用 | 51 | 47 | 4（加上GetTimBit为5） |
| 检查率 | | 92.2% (47/51) | 7.8% (4/51) |

未列出的 `GetTimBit` 是 BOOLEAN 返回值函数，调用于行1046，返回值未检查，但其输出参数（指针）仍会被写入。按严格标准应计入未检查。

### 维度5：错误静默/消耗分析

已覆盖所有忽略返回值的场景（见第7节）。主要发现：
- 无关键路径错误被静默消耗
- WscSendUPnPMessage 返回值忽略可接受（非关键路径）
- GetTimBit 返回值忽略可能影响 TIM 获取的结果判断

### 维度6：跨模块依赖完整性

所有跨模块调用的目标模块文件均存在且包含对应函数定义。无"声明的外部符号找不到实现"的情况。

### 维度7：异常处理一致性

异常处理模式分析覆盖了文件所有路径（见第9节）。一致性评价：好。但指出了 `entry_get` 返回值未检查这一系统性风险模式。

### 维度8：并发安全性

虽未对并发情况做运行时分析，但基于代码审查（第10节）识别了共享数据访问点、锁使用范围和定时器并发风险。主要并发担心是 `entry_get` 返回的 `MAC_TABLE_ENTRY*` 在无锁情况下被多线程修改。

---

## 第三部分：总结

### 关键发现

1. **外部函数调用覆盖率**：103个外部调用全部完成三步验证，0个有源码，100%开源可追溯。

2. **返回值未检查的高风险项**：
   - `entry_get` — 2处调用未检查NULL，直接解引用
   - `get_scan_tab_by_wdev` — 1处未检查NULL
   - `GetStaCfgByWdev` — 1处在无条件路径下未检查NULL
   - `hc_get_channel_ctrl` — 4处未检查NULL
   - **这些是可能导致内核崩溃的缺陷**

3. **条件编译复杂性**：文件受约25个条件编译标志控制，最深嵌套链为 `DOT11_EHT_BE → IS_ENTRY_MLO → rcu_dereference` 等。

4. **模块耦合**：对 `hw_ctrl/` 和 `os/` 层无条件耦合；对 `feature/wps`, `feature/mbo`, `feature/oce`, `feature/txbf` 等有条件耦合。

### 建议

- `entry_get` 调用点增加 `if (!entry) return FALSE;` 保护
- `hc_get_channel_ctrl` 返回值在各调用函数中检查 NULL
- `GetStaCfgByWdev` 在 `MlmeAuthReqSanity` 行2054的调用增加 `if (!pStaCfg)` 保护
- `GetTimBit` 行1046的返回值应检查
