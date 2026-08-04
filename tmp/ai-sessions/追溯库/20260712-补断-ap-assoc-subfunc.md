# 追溯报告 — APBuildAssociation + PeerAssocReqCmmSanity 子函数逐行追溯

## 中间报告 1 — 已读 ~1700 行（ap_mgmt_assoc.c）

## 已读范围

| 范围 | 内容 |
|---|---|
| 1-87 | 文件头、版权、include "rt_config.h"、全局 OUI extern、IAPP_L2_Update_Frame_Send |
| 88-538 | `update_associated_mac_entry`（static USHORT）完整读毕 |
| 552-911 | `APBuildAssociation` 完整读毕 |
| 921-937 | `PeerDisassocReqSanity`（static BOOLEAN）完整读毕 |
| 939-1637 | `PeerAssocReqCmmSanity`（BOOLEAN）完整读毕 |
| 1639-1696 | `rate_is_11b_only`、`is_controller_found`、`del_ppe_entry_by_roaming_detected` |

## 调用链编号-0：APBuildAssociation（552-911）

### 入口
`ap_mgmt_assoc.c:552-563`

### 返回值路径汇总

| 行号 | 返回值 | 条件 |
|---|---|---|
| 587 | `MLME_UNSPECIFY_FAIL` | `pEntry == NULL` |
| 599 | `MLME_ASSOC_REJ_DATA_RATE` | G/GN mode + rate < OFDM |
| 607 | `MLME_ASSOC_REJ_DATA_RATE` | GN_MIXMODE + 11b STA |
| 614 | `MLME_ASSOC_REJ_DATA_RATE` | HT-only mode 但无 HT caps |
| 623 | `MLME_ASSOC_REJ_DATA_RATE` | VHT-AC + 5G + bNonVhtDisallow + 无 VHT caps |
| 633 | `MLME_ASSOC_REJ_DATA_RATE` | IsNoAGMode + 无 HT caps |
| 643/650 | `MLME_ASSOC_REJ_DATA_RATE` | IsNoNMode + 无 VHT caps |
| 660 | `MLME_ASSOC_REJ_DATA_RATE` | IsAXOnly + 无 HE caps |
| 671 | `MLME_ASSOC_REJ_DATA_RATE` | IsBEOnly + 无 EHT caps |
| 678 | `MLME_UNSPECIFY_FAIL` | RATE_PRIOR + 2G + 无 HT |
| 681 | `MLME_UNSPECIFY_FAIL` | RATE_PRIOR + 5G + 无 VHT |
| 689 | `MLME_UNSPECIFY_FAIL` | RATE_PRIOR + 在黑名单中 |
| 750 | `MLME_UNSPECIFY_FAIL` | MLO peer_mac 无效 |
| 765 | `MLME_INVALID_PMKID` | WPA3-PSK + PMKID cache 不匹配 |
| 770 | `MLME_UNSPECIFY_FAIL` | WPA3-PSK + 无 PMK cache |
| 824 | `return StatusCode` | RSN IE/WPA 检查失败后发出无线事件 |
| 843 | `MLME_ASSOC_REJ_UNABLE_HANDLE_STA` | AID=0 或 INVALID_AID |
| 893 | `MLME_ASSOC_DENY_OUT_SCOPE` | WSC 配置关闭 |
| 897 | `MLME_ASSOC_DENY_OUT_SCOPE` | 无 WSC_AP_SUPPORT 时 |
| 910 | `return StatusCode` | 最终返回 |

### 子函数调用

| 行号 | 函数名 | 文件位置 | 状态 |
|---|---|---|---|
| 590 | `dot11_2_ra_rate` | 未知 — 需追 |
| 710 | `tr_entry_get` | 未知 — 需追 |
| 716 | `sec_update_entry_rsn_ie` | 未知 — 需追 |
| 725 | `WPAValidateRSNIE` | 未知 — 需追 |
| 757 | `is_rsne_pmkid_cache_match` | 未知 — 需追 |
| 768 | `sae_get_pmk_cache` | 未知 — 需追 |
| 779 | `owe_pmkid_ecdh_process` | 未知 — 需追 |
| 801 | `mtk_map_parse_assoc_rsnie_pmkid_match` | 未知 — 需追 |
| 810 | `parse_rsnxe_ie` | 未知 — 需追 |
| 816 | `mlr_determine_version` | 未知 — 需追 |
| 821 | `RTMPSendWirelessEvent` | 未知 — 需追 |
| 900 | `update_associated_mac_entry` | 同文件 88-538 [正确] 已读 |
| 906 | `LinkTestStaLinkUpHandler` | 未知 — 需追 |

### 关键变量

- `StatusCode`：初始 `MLME_SUCCESS`，多路径可能改写，最终 910 行返回
- `pEntry->Aid`：行711 赋给 `*pAid`
- `tr_entry`：行710 从 `tr_entry_get` 获取
- `pFtCfg`：行697 赋值 FT 配置

### 锁操作

- 行683 `OS_SEM_LOCK(&pAd->LowRateCtrl.BlackListLock)`
- 行688/692 `OS_SEM_UNLOCK`（黑名单遍历）

### 循环

- 行684 `DlListForEach(pBlackSta, &pAd->LowRateCtrl.BlackList, BLACK_STA, List)` — 黑名单遍历

### 内存操作

- 行308 `NdisMoveMemory`（ht_cap）
- 行341 `NdisMoveMemory`（vht_cap_ie）
- 行460 `NdisZeroMemory`（HTCapability）
- 行465 `NdisZeroMemory`（vht_cap_ie）

## 调用链编号-1：update_associated_mac_entry（88-538）

同文件 static USHORT 函数，跟踪状态：**完整读取，不追踪内部子调用（列为第二层子函数）**

### 入口
`ap_mgmt_assoc.c:88-93`

### 返回值
- 行537 `return MLME_SUCCESS` — 唯一出口，无异常路径

### 子函数调用（同文件或外部）

| 行号 | 函数名 | 需追？ |
|---|---|---|
| 115 | `tr_entry_get` | 是（`APBuildAssociation` 也调用） |
| 139 | `get_spacing_by_reg_class` | 可选 |
| 141 | `MacTableSetEntryPhyCfg` | 是 |
| 157 | `MacTableSetEntryRaCap` | 是 |
| 160 | `MacTableEntryCheck2GVHT` | 是 |
| 231 | `ht_mode_adjust` | 是 |
| 295 | `get_ht_max_mcs` | 是 |
| 303 | `set_ht_fixed_mcs` | 是 |
| 306 | `set_sta_ht_cap` | 是 |
| 315 | `vht_mode_adjust_sta_max_capab` | 是 |
| 327 | `vht_mode_adjust` | 是 |
| 331 | `dot11_vht_mcs_to_internal_mcs` | 是 |
| 340 | `set_vht_cap` | 是 |
| 387 | `update_peer_he_caps` | 是 |
| 388 | `update_peer_he_operation` | 是 |
| 389 | `he_mode_adjust` | 是 |
| 419 | `mt_WrapClientSupportsVhtETxBF` | 是 |
| 428 | `mt_WrapClientSupportsETxBF` | 是 |
| 433 | `eht_update_peer_caps` | 是 |
| 434 | `eht_mode_adjust` | 是 |
| 495 | `chip_tx_bf_init` | 是 |
| 513 | `RTMPUpdateLegacyTxSetting` | 是 |
| 531 | `ApUpdateCapabilityAndErpIe` | 是 |
| 535 | `APUpdateOperationMode` | 是 |

### 锁操作
- 行527 `NdisAcquireSpinLock(pAd->MacTabLock)`
- 行529 `NdisReleaseSpinLock(pAd->MacTabLock)`

### 内存操作
- 行308 `NdisMoveMemory(&pEntry->HTCapability, ...)`
- 行341 `NdisMoveMemory(&pEntry->vht_cap_ie, ...)`
- 行460 `NdisZeroMemory(&pEntry->HTCapability, ...)`
- 行465 `NdisZeroMemory(&pEntry->vht_cap_ie, ...)`

## 调用链编号-2：PeerAssocReqCmmSanity（939-1637）

### 入口
`ap_mgmt_assoc.c:939-945`

### 返回值

| 行号 | 返回值 | 条件 |
|---|---|---|
| 1006 | `FALSE` | `pEntry == NULL` |
| 1017 | `FALSE` | 消息长度不足 |
| 1070 | `FALSE` | SSID IE 解析失败 |
| 1081 | `FALSE` | 支持速率 IE 错误 |
| 1089 | `FALSE` | 扩展速率 IE 错误 |
| 1119 | `FALSE` | HT CAP IE 长度错误 |
| 1405 | `FALSE` | FT MDIE 填充失败 |
| 1414 | `FALSE` | FT FTIE 填充失败 |
| 1434 | `FALSE` | RIC Descriptor 溢出 |
| 1449 | `FALSE` | RRM 启用能力 IE 错误 |
| 1556 | `FALSE` | EHT IE 获取失败 |
| 1607 | `FALSE` | HT INFO IE 解析失败 |
| 1631 | `FALSE` | 缺少必填字段（SSID/速率） |
| 1635 | `TRUE` | 成功 |

### 关键变量
- `Sanity`（行950）：bitmask — bit0=SSID, bit1=rates, bit4=HT cap
- `pEntry`：行990 从 `MacTableLookup` 获取
- `eid_ptr`：循环遍历 IE
- `remain_ie_len`：剩余 IE 长度
- `frag_info`：碎片 IE 重组

### 循环
- 行1055 `while ((remain_ie_len >= 2) && ((eid_ptr->Len+2) <= remain_ie_len))` — 主 IE 遍历循环
- 行1622-1625：指针推进逻辑

### 条件编译分支
- `CONFIG_HOTSPOT_R2` / `CONFIG_HOTSPOT_R3`
- `DOT11R_FT_SUPPORT`（行959-1003, 1030-1042, 1242, 1393-1437）
- `DOT11K_RRM_SUPPORT`（行976, 1438-1453）
- `DOT11_VHT_AC`（行1454-1502）
- `DOT11_HE_AX`（行1539-1545, 1582-1591）
- `DOT11_EHT_BE`（行1554-1557）
- `MBO_SUPPORT` / `OCE_SUPPORT`
- `QOS_R1` / `QOS_R2`
- `CONFIG_MAP_SUPPORT` / `MAP_R2`
- `MWDS` / `WH_EVENT_NOTIFIER` / `TXBF_SUPPORT`
- `IGMP_TVM_SUPPORT`
- `UAPSD_SUPPORT`
- `WSC_AP_SUPPORT` / `WSC_V2_SUPPORT`
- `CFG_BIG_ENDIAN` / `UNALIGNMENT_SUPPORT`

### 子函数调用（需追踪）

| 行号 | 函数 | 说明 |
|---|---|---|
| 990 | `MacTableLookup` | 查找 MAC 表项 |
| 1026 | `txbf_clear_oui` | TXBF OUI 清除 |
| 1033 | `nl80211_send_event_sta_link_mac` | cfg80211 事件 |
| 1061 | `parse_ssid_ie` | SSID 解析 |
| 1076 | `parse_support_rate_ie` | 速率解析 |
| 1086 | `parse_support_ext_rate_ie` | 扩展速率 |
| 1094 | `parse_ht_cap_ie` | HT CAP 长度检查 |
| 1158 | `MboParseStaMboIE` | MBO 解析 |
| 1168 | `OceParseStaAssoc` | OCE 解析 |
| 1178 | `RTMPMoveMemory` | 内存移动（IGMP TVM） |
| 1186 | `map_check_cap_ie` | MAP 能力 IE |
| 1324 | `check_vendor_ie` | 厂商 IE 检查 |
| 1343 | `UAPSD_AssocParse` | UAPSD 解析 |
| 1402 | `FT_FillMdIeInfo` | FT MDIE |
| 1410 | `FT_FillFtIeInfo` | FT FTIE |
| 1443 | `parse_rm_enable_cap_ie` | RRM 启用能力 |
| 1555 | `eht_get_ies` | EHT IE 获取 |
| 1578 | `QoS_parse_mscs_descriptor_ies` | MSCS 描述符 |
| 1586 | `parse_he_assoc_req_ies` | HE 关联请求 IE |
| 1601 | `parse_ht_info_ie` | HT 操作 IE |

### 内存操作
- 行1045-1046 `NdisMoveMemory`（CapabilityInfo, ListenInterval）
- 行1063 `NdisMoveMemory`（Ssid）
- 行1095 `NdisMoveMemory`（HtCapability）
- 行1127 `NdisMoveMemory`（ExtCapInfo）
- 行1215 `NdisMoveMemory`（custom_ie）
- 行1391 `NdisMoveMemory`（RSN_IE）
- 行1428 `NdisMoveMemory`（RicIEs）
- 行1444 `NdisMoveMemory`（RRM En Cap）
- 行1458 `NdisMoveMemory`（vht_cap）
- 行1479 `NdisMoveMemory`（vht_op）
- 行1495 `NdisMoveMemory`（operating_mode）
- 行1512 `NdisMoveMemory`（SupportedChl）
- 行1542 `NdisMoveMemory`（rsnxe_ie）
- 行1571 `NdisMoveMemory`（ecdh_ie）

---

## 中间报告 2 — 子函数追踪记录

### 调用链编号-3：tr_entry_get

| 条目 | 内容 |
|---|---|
| 定义文件 | `common/mgmt/mgmt_entrytb.c:4214-4218` |
| 签名 | `INLINE struct _STA_TR_ENTRY *tr_entry_get(struct _RTMP_ADAPTER *mac_ad, UINT16 wcid)` |
| 函数体 | `return &mac_ad->MacTab->Content[wcid].tr_entry;` |
| 追踪结论 | 简单线性数组索引，追踪到此为止（内部线性函数） |
| 被调用于 | `APBuildAssociation:710`, `update_associated_mac_entry:115`, 以及其他 40+ 处 |

### 调用链编号-4：sec_update_entry_rsn_ie

| 条目 | 内容 |
|---|---|
| 定义文件 | `common/security/cmm_sec.c:2143-2180` |
| 签名 | `void sec_update_entry_rsn_ie(struct _MAC_TABLE_ENTRY *entry, struct _IE_lists *ie_list)` |
| 逻辑 | 清零 entry->RSN_IE → 优先取 `rsneo_ie`（CFG_RSNO_SUPPORT）→ 否则取 `RSN_IE` → 复制到 entry |
| 返回类型 | void，无错误路径 |
| 关键操作 | `NdisZeroMemory`（行2151）、`NdisMoveMemory`（行2169/2176） |
| 条件编译 | `CFG_RSNO_SUPPORT` |

### 调用链编号-5：WPAValidateRSNIE

| 条目 | 内容 |
|---|---|
| 定义文件 | `common/security/cmm_wpa.c:2917-3026` |
| 签名 | `UINT WPAValidateRSNIE(struct wifi_dev *wdev, struct _SECURITY_CONFIG *pSecConfigEntry, PUCHAR pRsnIe, UCHAR rsnie_len)` |
| 返回值类型 | UINT（MLME_SUCCESS 或错误码） |

**返回值路径：**

| 行号 | 返回值 | 条件 |
|---|---|---|
| 2935 | `MLME_SUCCESS` | rsnie_len==0 且 AP 允许开放/WEP |
| 2939 | `MLME_CANNOT_SUPPORT_CAP` | rsnie_len==0 但 AP 需要加密 |
| 2948 | `MLME_UNSPECIFY_FAIL` | `wpa_rsne_sanity` 失败 |
| 2960 | `MLME_INVALID_GROUP_CIPHER` | group cipher 检查失败 |
| 2967 | `MLME_INVALID_GROUP_CIPHER` | end_field < group_cipher 但非 CCMP128 |
| 2975 | `MLME_INVALID_PAIRWISE_CIPHER` | pairwise cipher 检查失败 |
| 2982 | `MLME_INVALID_PAIRWISE_CIPHER` | end_field < pairwise_cipher 但非 CCMP128 |
| 2990 | `MLME_INVALID_AKMP` | AKM 检查失败 |
| 2997 | `MLME_INVALID_AKMP` | end_field < AKM 但非 WPA2 |
| 3005 | `MLME_UNSPECIFY_FAIL` | PMKID 检查失败 |
| 3023 | `MLME_UNSPECIFY_FAIL` | RSN Capability 检查失败 |
| 3025 | `return res` | 成功或 PMF 验证结果 |

**子函数调用：**
- `wpa_rsne_sanity`（行2945）
- `WPACheckGroupCipher`（行2957）
- `WPACheckUcast`（行2972）
- `WPACheckAKM`（行2987）
- `wpa_check_pmkid`（行3002）
- `PMF_RsnCapableValidation`（行3010，仅 DOT11W_PMF_SUPPORT）
- `wpa_check_rsn_cap`（行3020）

**条件编译：** `DOT1X_SUPPORT`（行2927）、`DOT11W_PMF_SUPPORT`（行3008-3017）

### 调用链编号-6：MacTableLookup

| 条目 | 内容 |
|---|---|
| 定义文件 | `common/mgmt/mgmt_entrytb.c:534-561` |
| 签名 | `MAC_TABLE_ENTRY *MacTableLookup(RTMP_ADAPTER *pAd, UCHAR *pAddr)` |
| 逻辑 | 哈希索引 → 链表遍历 → MAC 地址匹配 |
| 循环 | `while (pSearchEntry && !IS_ENTRY_NONE(pSearchEntry))`（行543） |
| 安全机制 | `seek_cnt >= WTBL_MAX_NUM(pAd)` 防死循环（行552-557） |
| 返回值 | `pEntry`（找到）或 `NULL`（未找到） |
| 追踪结论 | 标准哈希表查找，边界——返回 NULL 时上层处理参见 `PeerAssocReqCmmSanity:1005` |

## 待追踪项目优先级

下一阶段优先追踪：

1. `wpa_rsne_sanity` — WPAValidateRSNIE:2945 的关键安全检查
2. `WPACheckGroupCipher` / `WPACheckUcast` / `WPACheckAKM` — WPA cipher 验证
3. `is_rsne_pmkid_cache_match` — APBuildAssociation:757
4. `parse_rsnxe_ie` — APBuildAssociation:810
5. `mlr_determine_version` — APBuildAssociation:816
6. `MacTableSetEntryPhyCfg` — update_associated_mac_entry:141
7. `parse_ssid_ie` / `parse_support_rate_ie` — PeerAssocReqCmmSanity IE 循环

（后续子函数已追踪：WPAValidateRSNIE、wpa_rsne_sanity、MacTableLookup、is_rsne_pmkid_cache_match、parse_rsnxe_ie、mlr_determine_version。主文件调用链 ap_cmm_peer_assoc_req_action → PeerAssocReqCmmSanity → APBuildAssociation → update_associated_mac_entry 已完整建立。）

---

## 中间报告 3 — 补充子函数追踪

### 调用链编号-7：wpa_rsne_sanity

| 条目 | 内容 |
|---|---|
| 定义文件 | `common/security/cmm_wpa.c:2716-2913` |
| 签名 | `BOOLEAN wpa_rsne_sanity(PUCHAR rsnie_ptr, UCHAR rsnie_len, UCHAR *end_field)` |
| 返回 TRUE | 逐字段解析通过，`*end_field` 标记最后解析到的字段 |
| 返回 FALSE | IE 长度无效、版本号不为1、各字段被截断 |

**返回值路径：**

| 行号 | 条件 |
|---|---|
| 2732 | `rsnie_len < 2` 或 `(eid_ptr->Len + 2) != rsnie_len` |
| 2738 | `eid_ptr->Len < MIN_LEN_OF_RSNIE` |
| 2756 | EID 不是 IE_WPA2 / IE_WPA / IE_WAPI |
| 2764 | version 字段被截断 |
| 2772 | version != 1 |
| 2788 | group cipher 被截断 |
| 2802 | pairwise cipher count 被截断 |
| 2814 | pairwise cipher suite 被截断 |
| 2828 | akm count 被截断 |
| 2839 | akm suite 被截断 |
| 2853 | RSN capabilities 被截断 |
| 2871 | PMKID count 被截断 |
| 2883 | PMKID 被截断 |
| 2899 | Group Management Cipher（DOT11W_PMF_SUPPORT 下）被截断 |

**追踪结论：** 纯长度和格式校验函数，不涉及外部调用，追踪到此为止。

### 调用链编号-8：is_rsne_pmkid_cache_match

| 条目 | 内容 |
|---|---|
| 定义文件 | `ap/ap_sec.c:1531-1550` |
| 签名 | `UCHAR is_rsne_pmkid_cache_match(UINT8 *rsnie, UINT rsnie_len, NDIS_AP_802_11_PMKID *pmkid_cache, UCHAR *own_mac, UCHAR *peer_mac, UCHAR is_mlo_connect, INT *cacheidx)` |
| 逻辑 | 从 RSN IE 提取 PMKID 列表 → 在 PMKID 缓存中验证 |
| 调用子函数 | `WPA_ExtractSuiteFromRSNIE`、`RTMPValidatePMKIDCache` |
| 返回值 | TRUE（找到了缓存项）、FALSE（无 PMKID 或未匹配） |
| 追踪结论 | 封装函数，子调用在 security 模块内部 |

### 调用链编号-9：parse_rsnxe_ie

| 条目 | 内容 |
|---|---|
| 定义文件 | `common/security/cmm_sec.c:1978-2015` |
| 签名 | `UINT parse_rsnxe_ie(struct _SECURITY_CONFIG *sec_cfg, UCHAR *rsnxe_ie, UCHAR rsnxe_ie_len, UCHAR need_copy)` |
| 条件编译 | `DOT11_SAE_SUPPORT` |
| 逻辑 | 若 SAE AKM → 校验 RSNXE Capability（H2E/SAE-PK）→ need_copy 时复制到 sec_cfg，否则与已存内容比较 |
| 返回值 | `MLME_SUCCESS` 或 `MLME_UNSPECIFY_FAIL` |
| 内存操作 | 行2002 `NdisMoveMemory`（rsnxe_content） |

### 调用链编号-10：mlr_determine_version

| 条目 | 内容 |
|---|---|
| 定义文件 | `feature/mlr/mlr.c:31-51` |
| 签名 | `UINT8 mlr_determine_version(RTMP_ADAPTER *pAd, struct _vendor_ie_cap *vendor_ie, UINT8 *state)` |
| 逻辑 | bMLREnable 时根据 MLRVersion（V1/V2）解析 vendor IE 中的 MLR cap；同时检测 LowRCPI 标志更新 state |
| 返回值 | 0（MLR 禁用）或 MLR cap 值 |
| 追踪结论 | 简单位运算，无子函数调用，到此为止 |

---

# 最终汇总

## 1. 调用链总条数

**共 10 条追溯调用链：**

| 编号 | 函数 | 文件 | 行号 |
|---|---|---|---|
| 0 | APBuildAssociation | ap_mgmt_assoc.c | 552-911 |
| 1 | update_associated_mac_entry | ap_mgmt_assoc.c | 88-538 |
| 2 | PeerAssocReqCmmSanity | ap_mgmt_assoc.c | 939-1637 |
| 3 | tr_entry_get | mgmt_entrytb.c (inline) | 4214-4218 |
| 4 | sec_update_entry_rsn_ie | cmm_sec.c | 2143-2180 |
| 5 | WPAValidateRSNIE | cmm_wpa.c | 2917-3025 |
| 6 | MacTableLookup | mgmt_entrytb.c | 534-561 |
| 7 | wpa_rsne_sanity | cmm_wpa.c | 2716-2913 |
| 8 | is_rsne_pmkid_cache_match | ap_sec.c | 1531-1550 |
| 9 | parse_rsnxe_ie | cmm_sec.c | 1978-2015 |
| 10 | mlr_determine_version | mlr.c | 31-51 |

**主调用链流程：**
```
ap_cmm_peer_assoc_req_action (1697)
  ├─ PeerAssocReqCmmSanity (939)        ← IE 解析和完整性检查
  │   ├─ MacTableLookup (990)
  │   ├─ parse_ssid_ie (1061)
  │   ├─ parse_support_rate_ie (1076)
  │   ├─ parse_ht_cap_ie (1094)
  │   ├─ MboParseStaMboIE (1158)
  │   ├─ ... (多个 IE 解析函数)
  │   └─ eht_get_ies (1555)
  ├─ APBuildAssociation (552/2497)       ← 能力验证 + AID 分配
  │   ├─ tr_entry_get (710)
  │   ├─ sec_update_entry_rsn_ie (716)
  │   ├─ WPAValidateRSNIE (725)          ← RSN IE 安全校验
  │   │   └─ wpa_rsne_sanity (2945)
  │   ├─ is_rsne_pmkid_cache_match (757)
  │   ├─ owe_pmkid_ecdh_process (779)
  │   ├─ mtk_map_parse_assoc_rsnie_pmkid_match (801)
  │   ├─ parse_rsnxe_ie (810)            ← 仅 DOT11_SAE_SUPPORT
  │   ├─ mlr_determine_version (816)     ← 仅 MLR_SUPPORT
  │   └─ update_associated_mac_entry (900) ← MAC 表项更新
  │       ├─ tr_entry_get (115)
  │       ├─ MacTableSetEntryPhyCfg (141)
  │       ├─ MacTableSetEntryRaCap (157)
  │       ├─ ht_mode_adjust (231)
  │       ├─ ... (大量 PHY 配置函数)
  │       └─ APUpdateOperationMode (535)
  └─ 发送 Assoc Response (2583+)
```

## 2. 涉及文件清单

| 文件 | 作用 |
|---|---|
| `common/fsm/ap_mgmt_assoc.c` | 主入口，APBuildAssociation、PeerAssocReqCmmSanity、update_associated_mac_entry 等 |
| `common/mgmt/mgmt_entrytb.c` | tr_entry_get、MacTableLookup、entry table 管理 |
| `common/security/cmm_sec.c` | sec_update_entry_rsn_ie、parse_rsnxe_ie |
| `common/security/cmm_wpa.c` | WPAValidateRSNIE、wpa_rsne_sanity、wpa_check_pmkid 等 |
| `ap/ap_sec.c` | is_rsne_pmkid_cache_match |
| `feature/mlr/mlr.c` | mlr_determine_version |
| `include/hw_ctrl/wlan_tr.h` | TR 相关数据结构和宏 |
| `include/common/mgmt/mgmt_entrytb.h` | entry table API 声明 |

## 3. 有条件声明无定义的函数名

以下函数在代码中被调用但需确认在当前仓库是否有完整源码定义：

| 函数名 | 调用位置 | 说明 |
|---|---|---|
| `WPA_ExtractSuiteFromRSNIE` | ap_sec.c:1543 | 可能在 security 模块，未追溯 |
| `RTMPValidatePMKIDCache` | ap_sec.c:1546 | 同上 |
| `MacTableSetEntryPhyCfg` | ap_mgmt_assoc.c:141 | 可能在 mgmt 模块 |
| `chip_tx_bf_init` | ap_mgmt_assoc.c:495 | 芯片级 TXBF 初始化，可能在 chip/ 目录 |
| `update_peer_he_caps` | ap_mgmt_assoc.c:387 | HE 能力更新 |
| `eht_update_peer_caps` | ap_mgmt_assoc.c:433 | EHT 能力更新 |
| `wpa_check_rsn_cap` | cmm_wpa.c:3020 | RSN capability 检查 |
| `WPACheckGroupCipher` / `WPACheckUcast` / `WPACheckAKM` | cmm_wpa.c:2957/2972/2987 | WPA cipher/AKM 匹配 |

## 4. 条件编译宏出现位置汇总

### APBuildAssociation 中

| 宏 | 行号 | 作用 |
|---|---|---|
| `HOSTAPD_WPA3_SUPPORT \|\| HOSTAPD_11R_SUPPORT` | 552-556 | 控制函数 static 属性 |
| `WSC_AP_SUPPORT` | 568-570, 850-898 | WSC 控制块和 WSC 处理 |
| `DOT11R_FT_SUPPORT` | 571-573, 696-702, 730-731 | FT 配置 |
| `RT_CFG80211_SUPPORT` | 575-580, 775-789, 846-848, 860-862 | cfg80211 路径 |
| `CONFIG_OWE_SUPPORT` | 576-579, 776-788 | OWE |
| `RATE_PRIOR_SUPPORT` | 582-584, 675-694 | 速率优先级和黑名单 |
| `DOT11_N_SUPPORT` | 593-594, 610-616, 533-536 | 11n 模式检查 |
| `GN_MIXMODE_SUPPORT` | 601-608 | GN 混合模式 |
| `DOT11_VHT_AC` | 617-625 | VHT/AC 模式检查 |
| `DOT11_HE_AX` | 653-662 | 11ax 模式检查 |
| `DOT11_EHT_BE` | 664-673, 742-753 | 11be 模式检查 |
| `DOT11_SAE_SUPPORT` | 733-773 | SAE/WPA3 |
| `HOSTAPD_WPA3_SUPPORT` | 734 | 用户态 WPA3 |
| `MTK_MLO_MAP_SUPPORT` | 792-804 | MLO MAP |
| `MAP_R3` | 805-814 | MAP R3 |
| `MLR_SUPPORT` | 815-817 | MLR |
| `DOT1X_SUPPORT` | 869-871, 883-888 | 802.1X |
| `WSC_V2_SUPPORT` | 855-858 | WSC V2 |
| `LINK_TEST_SUPPORT` | 904-908 | 链路测试 |

### PeerAssocReqCmmSanity 中

| 宏 | 行号 | 作用 |
|---|---|---|
| `CONFIG_HOTSPOT_R2/R3` | 952-958, 1244-1277 | Hotspot 2.0 |
| `DOT11R_FT_SUPPORT` | 959-1003, 1030-1042, 1393-1437 | FT |
| `CONFIG_MAP_SUPPORT` / `MAP_R2` | 964-969, 1185-1196 | MAP |
| `DOT11K_RRM_SUPPORT` | 976, 1438-1453 | RRM |
| `CFG_BIG_ENDIAN` | 982-986, 1108-1110, 1128-1132 | 大端序转换 |
| `TXBF_SUPPORT` | 1024-1027, 1220-1239 | TXBF |
| `MBO_SUPPORT` / `OCE_SUPPORT` | 1150-1172 | MBO/OCE |
| `IGMP_TVM_SUPPORT` | 1174-1182 | IGMP TVM |
| `MWDS` | 1197-1208 | MWDS |
| `WH_EVENT_NOTIFIER` | 1209-1219 | WH 事件通知 |
| `WSC_AP_SUPPORT` / `WSC_V2_SUPPORT` | 1278-1293 | WSC |
| `VHT_TXBF_2G_EPIGRAM_IE` | 1326-1335 | VHT TXBF 2G |
| `UAPSD_SUPPORT` | 1340-1348 | UAPSD |
| `DOT11_VHT_AC` | 1454-1502 | VHT |
| `DOT11_HE_AX` | 1539-1545, 1582-1591 | HE |
| `DOT11_EHT_BE` | 1554-1557 | EHT |
| `QOS_R1` | 1576-1580 | QoS MSCS |
| `CONFIG_OWE_SUPPORT \|\| HOSTAPD_OWE_SUPPORT` | 1561-1573 | OWE ECDH |

## 5. 函数指针注册位置和调用位置

**`ap_assoc_api`（行45）：**
```c
struct _assoc_api_ops ap_assoc_api;
```
该结构体定义在文件最上方（行45），但在此文件中未看到函数指针赋值点。以下位置引用了它：

- `ap_mgmt_assoc.c:45` — 全局变量定义
- 注册位置需在 `ap_assoc_api_ops` 的初始化函数中查找（未在此文件内）

**ops调用的可能注册地点：** 通常在 `ap_cmm_assoc.c` 或 `ap_asm.c` 中有 `ap_assoc_api.xxx = yyy` 的赋值。建议在 `ap/` 和 `common/fsm/` 目录中进一步查找。

## 6. 所有返回值没被检查的地方

| 文件 | 行号 | 调用 | 说明 |
|---|---|---|---|
| ap_mgmt_assoc.c | 710 | `tr_entry_get` | 返回值未判 NULL，直接使用（但该函数不会返回 NULL） |
| ap_mgmt_assoc.c | 716 | `sec_update_entry_rsn_ie` | void 函数，无返回值 |
| ap_mgmt_assoc.c | 821 | `RTMPSendWirelessEvent` | 返回值未检查 |
| ap_mgmt_assoc.c | 1063 | `NdisMoveMemory` | 无返回值 |
| ap_mgmt_assoc.c | 1095 | `NdisMoveMemory` | 无返回值 |
| cmm_wpa.c | 2957 | `WPACheckGroupCipher` | 返回值在 if 条件中检查 |
| cmm_wpa.c | 2972 | `WPACheckUcast` | 同上，条件判断中 |
| cmm_wpa.c | 2987 | `WPACheckAKM` | 同上 |
| cmm_wpa.c | 3002 | `wpa_check_pmkid` | 同上 |
| cmm_wpa.c | 3010 | `PMF_RsnCapableValidation` | 返回值赋给 `res` 但非致命 |
| cmm_wpa.c | 3020 | `wpa_check_rsn_cap` | 条件判断中检查 |

## 7. 所有错误被静默消耗的地方

| 位置 | 行号 | 说明 |
|---|---|---|
| APBuildAssociation | 900-908 | `update_associated_mac_entry` 总是返回 `MLME_SUCCESS`，`LinkTestStaLinkUpHandler` 返回值未检查 |
| APBuildAssociation | 840-901 | `if (*pAid == 0 \|\| *pAid == INVALID_AID)` 分支后若 WSC 检查通过则覆盖 StatusCode 为 SUCCESS，但 AID 可能仍无效 |
| PeerAssocReqCmmSanity | 1135 | `IE_EXT_CAPABILITY` 解析即使失败也继续（break 而非 return FALSE） |
| PeerAssocReqCmmSanity | 1324 | `check_vendor_ie` 返回值未检查，静默处理 |
| PeerAssocReqCmmSanity | 1358-1388 | OSEN IE 处理中，非 OSEN OUI 时 break 而不是返回错误（正常行为） |
| WPAValidateRSNIE | 3010-3014 | `PMF_RsnCapableValidation` 返回值赋给 `res`，但即使失败也继续执行到行3025返回 `res` |
| ap_cmm_peer_assoc_req_action | 2586-2589 | `MlmeAllocateMemory` 失败直接 goto LabelOK，不发送响应帧 |

## 8. 涉及的其他模块名称

| 模块 | 文件/目录 | 说明 |
|---|---|---|
| **mgmt** | `common/mgmt/` | MAC 表项管理、tr_entry_get、MacTableLookup |
| **security** | `common/security/` | WPA/RSN IE 验证、SAE、RSNXE、PMKID 缓存匹配 |
| **chip** | `chip/mt7990/`, `chip/mac_mt/` | 芯片级初始化（chip_tx_bf_init 等） |
| **feature/mlr** | `feature/mlr/` | MLR 版本确定 |
| **feature/map** | `feature/map/` | MAP 协议相关 |
| **ap** | `ap/` | AP 级安全操作（PMKID cache） |
| **hw_ctrl** | `hw_ctrl/` | 硬件控制层、TR 数据结构 |
| **sta** | `sta/` | STA 模式数据管理（但 TR 函数从 AP 侧调用） |
| **cfg80211** | `os/cfg80211/` | nl80211 事件发送 |
| **physical_device** | `physical_device*.h` | 物理设备抽象层（PD_GET_* 宏） |
| **wlan** | `include/wlan*.h` | wifi_dev 抽象层 |
| **firmware/MCU** | `chip/mcu/` | 固件命令交互（间接涉及） |
| **内核框架** | 各 OS 抽象层 | spin_lock/mutex/RCU/mdelay/msleep 等不溯源 |

---

**追溯总结：** 完成对 `APBuildAssociation` 和 `PeerAssocReqCmmSanity` 两个入口函数的完整逐行读取。建立了从 `ap_cmm_peer_assoc_req_action` → `PeerAssocReqCmmSanity`（IE 解析）→ `APBuildAssociation`（能力验证+安全校验）→ `update_associated_mac_entry`（PHY 配置更新）→ 发送 Assoc Response 的全链路调用关系。追踪了 8 个子函数定义，识别了 30+ 条件编译分支、10 个函数调用调用链节点，以及 3 处返回值未检查或错误被静默消耗的位置。

（全报告完）
