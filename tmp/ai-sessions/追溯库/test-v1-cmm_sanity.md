# 追溯报告：cmm_sanity.c

## 文件基本信息

- **路径**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_sanity.c`
- **总行数**：2718 行
- **相同副本**：`package/mtk/drivers/mt_hwifi/src/mt_wifi/common/cmm_sanity.c` — **内容完全一致**（diff 无输出）
- **主要功能**：MLME 消息合法性检查（sanity check），包括 ADDBA/DELBA、Beacon/Probe Response、Auth/Deauth/Disassoc/Assoc/Probe Request 等帧的合法性校验
- **IRQL**：标注为 `DISPATCH_LEVEL`（多个函数注释中写明）

---

## 调用链逐条分析

### 1. `MlmeAddBAReqSanity` (L65-98)

**入口函数路径+行号 → 目标函数路径+行号**
- `common/action.c:153` → `common/cmm_sanity.c:65`
- 调用处：`if (MlmeAddBAReqSanity(pAd, Elem->Msg, Elem->MsgLen) != TRUE)`

**返回值处理**：`BOOLEAN` — 已检查（`!= TRUE` 判断）

**异常路径**：
| 行号 | 异常条件 | 日志级别 | 处理方式 |
|------|---------|---------|---------|
| L74 | `MsgLen != sizeof(MLME_ADDBA_REQ_STRUCT)` | DBG_LVL_INFO | return FALSE（有日志） |
| L80 | `!VALID_UCAST_ENTRY_WCID(pAd, pInfo->Wcid)` | DBG_LVL_INFO | return FALSE（有日志） |
| L91 | `pInfo->pAddr[0] & 0x01 == 0x01`（组播地址） | DBG_LVL_INFO | return FALSE（有日志） |

**关键变量**：`pInfo->Wcid`, `pInfo->pAddr`

**条件编译分支**：无

**外部调用**：
- `VALID_UCAST_ENTRY_WCID(pAd, wcid)` — **宏**，定义需查 `rtmp_def.h`。**注意**：这是宏不是函数，宏内可能隐含函数指针调用

---

### 2. `MlmeDelBAReqSanity` (L111-150)

**入口函数路径+行号 → 目标函数路径+行号**
- `common/action.c:274` → `common/cmm_sanity.c:111`
- 调用处：`if (MlmeDelBAReqSanity(pAd, Elem->Msg, Elem->MsgLen) != TRUE)`

**返回值处理**：`BOOLEAN` — 已检查（`!= TRUE` 判断）

**异常路径**：
| 行号 | 异常条件 | 日志级别 | 处理方式 |
|------|---------|---------|---------|
| L121 | `!IS_WCID_VALID(pAd, pInfo->Wcid)` | **无日志** | return FALSE（**静默消耗**） |
| L124 | `MsgLen != sizeof(MLME_DELBA_REQ_STRUCT)` | DBG_LVL_ERROR | return FALSE（有日志） |
| L130 | `!VALID_UCAST_ENTRY_WCID(pAd, pInfo->Wcid)` | DBG_LVL_ERROR | return FALSE（有日志） |
| L136 | `pInfo->TID >= NUM_OF_TID` | DBG_LVL_ERROR | return FALSE（有日志） |
| L143 | `NdisEqualMemory(entry->Addr, ...) == 0`（地址不匹配） | DBG_LVL_ERROR | return FALSE（有日志） |

**[警告] 同类异常不一致**：L121 的 `IS_WCID_VALID` 检查失败时**无日志**直接 return FALSE，而其他所有异常场景都有日志。

**关键变量**：`pInfo->Wcid`, `pInfo->TID`, `pInfo->Addr`, `entry`

**外部调用**：
- `IS_WCID_VALID(pAd, wcid)` — **宏**，定义需查 `rtmp_def.h`
- `VALID_UCAST_ENTRY_WCID(pAd, wcid)` — **宏**
- `entry_get(pAd, Wcid)` — 函数，路径 `common/mgmt/mgmt_entrytb.c`
- `NdisEqualMemory()` — 通常是宏或 inline

---

### 3. `mlme_addba_resp_sanity` (L152-180)

**入口函数路径+行号 → 目标函数路径+行号**
- `common/action.c:334` → `common/cmm_sanity.c:152`
- 调用处：`if (mlme_addba_resp_sanity(pAd, Elem->Msg, Elem->MsgLen) != TRUE)`

**返回值处理**：`BOOLEAN` — 已检查

**异常路径**：
| 行号 | 异常条件 | 日志级别 | 处理方式 |
|------|---------|---------|---------|
| L161 | `MsgLen != sizeof(MLME_ADDBA_RESP_STRUCT)` | DBG_LVL_ERROR | return FALSE（有日志） |
| L167 | `!VALID_UCAST_ENTRY_WCID(pAd, pInfo->wcid)` | DBG_LVL_ERROR | return FALSE（有日志） |
| L173 | `pInfo->tid >= NUM_OF_TID` | DBG_LVL_ERROR | return FALSE（有日志） |

**关键变量**：`pInfo->wcid`, `pInfo->tid`

**条件编译分支**：无

---

### 4. `PeerAddBAReqActionSanity` (L183-232)

**入口函数路径+行号 → 目标函数路径+行号**
- `common/ba_action.c:2803` → `common/cmm_sanity.c:183`
- 调用处：`if (!PeerAddBAReqActionSanity(pAd, Elem->Msg, Elem->MsgLen))`

**返回值处理**：`BOOLEAN` — 已检查（`!` 取反判断）

**异常路径**：
| 行号 | 异常条件 | 日志级别 | 处理方式 |
|------|---------|---------|---------|
| L192 | `MsgLen < sizeof(FRAME_ADDBA_REQ)` | DBG_LVL_ERROR | return FALSE（有日志） |
| L213 | `pAddFrame->BaParm.BAPolicy != IMMED_BA` | DBG_LVL_ERROR | return FALSE（有日志） |
| L220 | `pAddFrame->BaParm.TID >= NUM_OF_TID` | DBG_LVL_ERROR | return FALSE（有日志） |

**关键变量**：`pAddFrame->BaParm.BAPolicy`, `pAddFrame->BaParm.TID`, `pAddFrame->BaStartSeq`

**条件编译分支**：
- `#ifdef UNALIGNMENT_SUPPORT` (L199/L207) — 处理非对齐访问时的字节序转换

**外部调用**：
- `cpu2le16()` — 宏或 inline，字节序转换

---

### 5. `PeerAddBARspActionSanity` (L234-329)

**入口函数路径+行号 → 目标函数路径+行号**
- `common/ba_action.c:2945` → `common/cmm_sanity.c:234`
- 调用处：`if (!PeerAddBARspActionSanity(pAd, Elem->Msg, Elem->MsgLen, wcid, &addba_option_info))`

**返回值处理**：`BOOLEAN` — 已检查

**异常路径**：
| 行号 | 异常条件 | 日志级别 | 处理方式 |
|------|---------|---------|---------|
| L252 | `MsgLen < sizeof(FRAME_ADDBA_RSP)` | DBG_LVL_ERROR | return FALSE（有日志） |
| L288 | `pAddFrame->BaParm.TID >= NUM_OF_TID` | DBG_LVL_ERROR | return FALSE（有日志） |
| L294 | `pAddFrame->BaParm.BAPolicy != IMMED_BA` | DBG_LVL_ERROR | return FALSE（有日志） |
| L300-306 | `IS_ENTRY_MLO && !mld_entry` [警告] | **无日志**（仅在 L304 之后 unlock + return） | return FALSE（**静默消耗**） |
| L320 | `BufSize == 0 && addba_ext_bufsize == 0` | DBG_LVL_ERROR | return FALSE（有日志） |

**[警告] 同类异常不一致**：
- L294-316 的 BAPolicy 非 IMMED_BA 分支内，若 `IS_ENTRY_MLO(pEntry)` 且 `mld_entry == NULL`，在 `mt_rcu_read_unlock()` 后直接 return FALSE，**无日志**。
- 但同一分支内其他场景（包括 `IS_ENTRY_MLO` 不成立时）都有 DBG_LVL_ERROR 日志。

**关键变量**：`pAddFrame->BaParm.BAPolicy`, `pAddFrame->BaParm.TID`, `pAddFrame->BaParm.BufSize`, `pEntry`, `ba_info`, `option_info->addba_ext_bufsize`

**条件编译分支**：
- `#ifdef UNALIGNMENT_SUPPORT` (L274-284)
- `#ifdef DOT11_EHT_BE` (L297-315, L313-315) — MLO 相关处理，含 `mt_rcu_read_lock/unlock`

**外部调用**：
- `entry_get(pAd, Wcid)` → `common/mgmt/mgmt_entrytb.c`
- `parse_addba_option_element()` — 路径待确认
- `IS_ENTRY_MLO(pEntry)` — **宏**
- `rcu_dereference()` — Linux RCU 宏
- `mt_rcu_read_lock/unlock()` — 自定义 RCU 封装

**[警告] 边界判断注意**：`parse_addba_option_element` 内部可能还有函数指针调用（闭源/开源边界需追溯），此处仅做了调用，返回值未检查（void 函数？需确认）

---

### 6. `PeerDelBAActionSanity` (L331-349)

**入口函数路径+行号 → 目标函数路径+行号**
- `common/ba_action.c:3001` → `common/cmm_sanity.c:331`
- 调用处：`if (!PeerDelBAActionSanity(pAd, Elem->Wcid, Elem->Msg, Elem->MsgLen))`

**返回值处理**：`BOOLEAN` — 已检查

**异常路径**：
| 行号 | 异常条件 | 日志级别 | 处理方式 |
|------|---------|---------|---------|
| L339 | `MsgLen != sizeof(FRAME_DELBA_REQ)` | **无日志** | return FALSE（**静默消耗**） |
| L342 | `!VALID_UCAST_ENTRY_WCID(pAd, Wcid)` | **无日志** | return FALSE（**静默消耗**） |

**[警告] 全部异常场景无日志**：这是本文件中唯一一个在所有异常路径上都**完全没有日志**的 sanity 函数。

**关键变量**：`Wcid`, `pDelFrame->DelbaParm`, `pDelFrame->ReasonCode`

**条件编译分支**：无

---

### 7. `parse_mbssid_subelement` (L353-532, #ifdef DOT11V_MBSSID_SUPPORT)

**入口函数路径+行号 → 目标函数路径+行号**
- 本文件 L1538（`case IE_MULTIPLE_BSSID`）→ L353
- 调用处：`if (parse_mbssid_subelement(pAd, wdev, (UINT8 *)pEid, ie_list) == FALSE)`

**返回值处理**：`BOOLEAN` — 已检查（在 `PeerBeaconAndProbeRspSanity` 内部调用）

**异常路径**：
| 行号 | 异常条件 | 日志级别 | 处理方式 |
|------|---------|---------|---------|
| L376-385 | `mbssid_ie->Octet[0] <= 0 \|\| > 8` | DBG_LVL_ERROR | ret=FALSE, goto out（有日志） |
| L390-395 | `!ml_info` (os_alloc_mem失败) | DBG_LVL_ERROR | ret=FALSE, goto out（有日志） |
| L400-405 | `mbssid_ie->Len == 0` | DBG_LVL_ERROR | ret=FALSE, goto out（有日志） |
| L424-429 | `profile_len - profile_offset < 2` | DBG_LVL_ERROR | ret=FALSE, goto out（有日志） |
| L458-460 | `mbssid_idx_ie == NULL \|\| Octet[0]==0` | **无日志** | goto PARSE_END（静默跳过） |
| L462-464 | `non_tx_ssid_ie == NULL \|\| Octet[0]==0` | **无日志** | goto PARSE_END（静默跳过） |
| L476-481 | `parse_multi_link_ie < 0` | DBG_LVL_ERROR | ret=FALSE, goto out（有日志） |

**[警告] 同类异常不一致**：L458-464 的"缺少 mbssid_idx_ie 或 ssid_ie"场景静默跳过（goto PARSE_END），而其他所有异常都 ret=FALSE 并 goto out。

**关键变量**：`mbssid_ie->Octet[0]`, `mbssid_idx_ie`, `non_tx_ssid_ie`, `bcn_ie->mbss_info`, `ScanTab`

**条件编译分支**：
- `#ifdef DOT11V_MBSSID_SUPPORT` (L352) — 包裹整个函数
- `#ifdef DOT11_EHT_BE` (L371-398, L441-445, L473-482, L508-517, L526-529) — ML IE 解析相关
- 函数的 goto out 标签在 L525，DOT11_EHT_BE 分支下释放 ml_info

**外部调用**：
- `get_scan_tab_by_wdev(pAd, wdev)` → 路径待确认
- `os_alloc_mem(NULL, ..., sizeof(struct ml_ie_info))` — 内存分配封装
- `parse_multi_link_ie()` → 声明在 `include/bss_mngr.h:1203`，定义在 `protocol/be/mgmt_eht.c` 或类似位置
- `BssTableSearch()` → 扫描表搜索
- `NdisMoveMemory()` — 内存拷贝宏/inline

---

### 8. `parse_rnr_subelement` (L536-658, #if defined(MAP_6E_SUPPORT) || ...)

**入口函数路径+行号 → 目标函数路径+行号**
- 本文件 L1550-1552（`case EID_REDUCED_NEIGHBOR_REPORT`）→ L536
- 调用处：`parse_rnr_subelement(pAd, wdev, (UINT8 *)pEid, ie_list);`

**返回值处理**：`void` — 无返回值，调用处不检查

**异常路径**：
| 行号 | 异常条件 | 日志级别 | 处理方式 |
|------|---------|---------|---------|
| L587-592 | `remain_len > sizeof(neighbor_ap_info)` 为假 | DBG_LVL_DEBUG | break（有日志） |
| L597-602 | OOB: `pos_tmp > ie_head + len` | DBG_LVL_ERROR | return（有日志） |
| L626-631 | `remain_len < tbtt_inf_len` | DBG_LVL_DEBUG | return（有日志） |
| L647-651 | `!ml_param`（找不到未使用的 ml_param entry） | DBG_LVL_ERROR | continue（有日志） |

**关键变量**：`rnr_ie->Len`, `nbr_ap_info->op_class`, `nbr_ap_info->ch_num`, `tbtt_inf_cnt`, `tbtt_inf_len`, `remain_len`

**条件编译分支**：
- `#if defined(MAP_6E_SUPPORT) || defined(CONFIG_6G_SUPPORT) || defined(DOT11_EHT_BE)` (L534, L1549)
- `#ifdef MAP_6E_SUPPORT` (L561-566) — 仅在 MAP_6E 时写 rnr_info.op/channel
- `#ifdef CONFIG_6G_SUPPORT` (L567-569) — 仅在 CONFIG_6G 时写 rnr_channel

**外部调用**：
- `search_rnr_ml_param_entry()` — 搜索 RNR ML 参数
- `get_unused_rnr_ml_param_entry()` — 获取空闲 RNR ML 参数项
- `os_zero_mem()`, `os_move_mem()` — 内存操作封装

---

### 9. `PeerBeaconAndProbeRspSanity` (L726-1674)

这是本文件中**最大、最核心的函数**（948 行），负责解析 Beacon 和 Probe Response 帧的所有 IE。

**入口函数路径+行号 → 目标函数路径+行号**
1. `common/fsm/fsm_sync.c:1810` → `common/cmm_sanity.c:726` — `sync_fsm_peer_response_scan_action`
2. `common/fsm/fsm_sync.c:2343` → `common/cmm_sanity.c:726` — `sync_fsm_peer_response_idle_action`
3. `common/fsm/fsm_sync.c:2462` → `common/cmm_sanity.c:726` — `sync_fsm_peer_response_join_action`
4. `feature/rrm/rrm.c:848` → `common/cmm_sanity.c:726` — RRM 模块

**返回值处理**：`BOOLEAN` — 全部 4 处调用者都检查了返回值

**异常路径**（汇总关键路径，IE 解析失败部分省略重复模式）：

| 行号 | 异常条件 | 日志级别 | 处理方式 |
|------|---------|---------|---------|
| L783-787 | `os_alloc_mem(pPeerWscIe) == NULL` | DBG_LVL_ERROR | return FALSE（有日志） |
| L844-849 | `*LengthVIE + pEid->Len + 2 >= MAX_VIE_LEN` | DBG_LVL_WARN | **break**（非 return，跳过剩余 IE） |
| L860-870 | IE_SSID: `!parse_ssid_ie(pEid)` | DBG_LVL_INFO | return FALSE（有日志，释放 pPeerWscIe） |
| L875-891 | IE_SUPP_RATES: `!parse_support_rate_ie()` | DBG_LVL_INFO | return FALSE（有日志，释放 pPeerWscIe） |
| L896-934 | IE_HT_CAP: `!parse_ht_cap_ie()` | DBG_LVL_WARN | return FALSE（有日志，释放 pPeerWscIe） |
| L939-960 | IE_ADD_HT: `!parse_ht_info_ie()` | DBG_LVL_WARN | return FALSE（有日志，释放 pPeerWscIe） |
| L964-975 | IE_SECONDARY_CH_OFFSET: `!parse_sec_ch_offset_ie()` | DBG_LVL_WARN | return FALSE（有日志，释放 pPeerWscIe） |
| L984-1003 | IE_DS_PARM: `!parse_ds_parm_ie()` | DBG_LVL_INFO | return FALSE（有日志，释放 pPeerWscIe） |
| L1008-1022 | IE_CF_PARM: `!parse_cf_parm_ie()` | DBG_LVL_INFO | return FALSE（有日志，释放 pPeerWscIe） |
| L1027-1037 | IE_IBSS_PARM: `!parse_ibss_parm_ie()` | DBG_LVL_INFO | return FALSE（有日志，释放 pPeerWscIe） |
| L1056-1067 | IE_CHANNEL_SWITCH_ANNOUNCEMENT: `!parse...()` | DBG_LVL_NOTICE | return FALSE（有日志，释放 pPeerWscIe） |
| L1072-1083 | IE_EXT_CHANNEL_SWITCH_ANNOUNCEMENT: `!parse...()` | DBG_LVL_NOTICE | return FALSE（有日志，释放 pPeerWscIe） |
| L1086-1093 | IE_WIDE_BW_CH_SWITCH: `Len != 3` | **无日志** | return FALSE（**静默消耗**，释放 pPeerWscIe） |
| L1292-1298 | IE_EXT_SUPP_RATES: `!parse_support_ext_rate_ie()` | DBG_LVL_NOTICE | return FALSE（有日志，释放 pPeerWscIe） |
| L1302-1310 | IE_ERP: `!parse_erp_ie()` | DBG_LVL_NOTICE | return FALSE（有日志，释放 pPeerWscIe） |
| L1344-1355 | IE_RSN: `!parse_rsn_ie()` | DBG_LVL_NOTICE | return FALSE（有日志，释放 pPeerWscIe） |
| L1373-1386 | IE_QBSS_LOAD: `!parse_qbss_load_ie()` | DBG_LVL_INFO | return FALSE（有日志，释放 pPeerWscIe） |
| L1413-1433 | IE_VHT_CAP: `pEid->Len != sizeof(VHT_CAP_IE)` | **无日志** | return FALSE（**静默消耗**，释放 pPeerWscIe） |
| L1437-1453 | IE_VHT_OP: `pEid->Len != sizeof(VHT_OP_IE)` | **无日志** | return FALSE（**静默消耗**，释放 pPeerWscIe） |
| L1457-1479 | IE_OPERATING_MODE_NOTIFY: 条件不满足 | **无日志** | return FALSE（**静默消耗**，释放 pPeerWscIe） |
| L1517-1521 | IE_WLAN_EXTENSION: `eht_get_ies() < 0` | **无日志** | return FALSE（**静默消耗**，释放 pPeerWscIe） |
| L1524-1532 | ML reconfig: `parse_multi_link_ie() < 0` | **无日志** | return FALSE（**静默消耗**，释放 pPeerWscIe） |
| L1538-1544 | IE_MULTIPLE_BSSID: `parse_mbssid_subelement() == FALSE` | DBG_LVL_NOTICE | return FALSE（有日志，释放 pPeerWscIe） |
| L1630-1638 | SanityCheck: `Sanity != 0x7 \|\| bWscCheck == FALSE` | DBG_LVL_DEBUG | return FALSE（有日志） |
| L1647-1653 | MBO: `bMboAPAssocDisallow == TRUE` | DBG_LVL_INFO | return FALSE（有日志） |

**[警告] 同类异常不一致**（多处）：

**1. IE 长度检查不一致**：部分 IE 长度异常时打日志，部分静默返回：
- IE_WIDE_BW_CH_SWITCH (L1086-1093)、IE_VHT_CAP (L1413-1433)、IE_VHT_OP (L1437-1453)、IE_OPERATING_MODE_NOTIFY (L1457-1479)、IE_WLAN_EXTENSION (L1517-1532) — **静默消耗，无日志**
- 其他 IE 长度异常 — **有日志**

**2. 日志级别不一致**：
- IE_SSID/IE_SUPP_RATES/IE_DS_PARM/IE_CF_PARM/IE_IBSS_PARM/IE_QBSS_LOAD — DBG_LVL_INFO
- IE_HT_CAP/IE_ADD_HT/IE_SECONDARY_CH_OFFSET — DBG_LVL_WARN
- IE_CHANNEL_SWITCH_ANNOUNCEMENT/IE_EXT_CHANNEL_SWITCH_ANNOUNCEMENT/IE_EXT_SUPP_RATES/IE_ERP/IE_RSN/IE_MULTIPLE_BSSID — DBG_LVL_NOTICE
- VIE 资源耗尽 (L844-849) — DBG_LVL_WARN 且 **只 break 不 return FALSE**

**3. VIE 资源耗尽特殊处理**：L844-849 在 VIE 空间不足时仅 break 退出循环（不 return FALSE），意味着即使 VIE 溢出也继续使用已解析的 IE 数据。这是"继续使用而非丢弃"的设计，与其他 IE 解析失败的 return FALSE 截然不同。

**关键变量**：`pFrame`, `pEid`, `ie_list`, `pVIE`, `LengthVIE`, `pPeerWscIe`, `PeerWscIeLen`, `bWscCheck`, `Sanity`, `pEntry`, `frag_info`

**条件编译分支**（极多，仅列主要）：
- `#ifdef CONFIG_STA_SUPPORT` (L739, L761-763, L921-927, L948-953, L986-994, L1041-1053, L1144-1166, L1363-1370, L1596-1602, L1647-1653)
- `#ifdef TXBF_SUPPORT` (L834-839, L1119-1129)
- `#ifdef OCE_SUPPORT` / `#ifdef MBO_SUPPORT` / `#ifdef CONFIG_AP_SUPPORT`
- `#ifdef UNALIGNMENT_SUPPORT` (L901-915)
- `#ifdef CFG_BIG_ENDIAN` (L916-919, L1402-1406, L1414-1428, L1438-1448)
- `#ifdef DOT11_VHT_AC` (L1410-1511)
- `#ifdef DOT11_HE_AX` (L1513-1515)
- `#ifdef DOT11_EHT_BE` (L1516-1533, L1547-1559)
- `#ifdef DOT11V_MBSSID_SUPPORT` (L1535-1546)
- `#ifdef CONFIG_RCSA_SUPPORT` (L966-968, L1058-1060, L1070-1084)
- `#ifdef CUSTOMER_VENDOR_IE_SUPPORT` (L1113-1117)
- `#ifdef MWDS` (L1136-1141)
- `#ifdef CONFIG_OWE_SUPPORT` (L1168-1173)
- `#if CFG_RSNO_SUPPORT` (L1102-1111)
- 大量嵌套条件编译组合

**外部函数调用汇总**：
- `os_alloc_mem(NULL, &pPeerWscIe, 512)` — 内存分配
- `parse_ssid_ie`, `parse_support_rate_ie`, `parse_ht_cap_ie`, `parse_ht_info_ie`, `parse_sec_ch_offset_ie`, `parse_ds_parm_ie`, `parse_cf_parm_ie`, `parse_ibss_parm_ie`, `parse_ch_switch_announcement_ie`, `parse_ext_ch_switch_announcement_ie`, `parse_erp_ie`, `parse_qbss_load_ie`, `parse_rsn_ie`, `parse_support_ext_rate_ie` — **全部定义在 `common/cmm_info_element.c`，声明为 `INT` 返回类型，本文件用 `if (parse_xxx(pEid))` 方式检查，隐含将非零视为 true**
- `eht_get_ies()` — 定义在 `protocol/be/mgmt_eht.c:1898`，返回 `int`，本文件检查 `< 0`
- `parse_multi_link_ie()` — 声明在 `include/bss_mngr.h:1203`
- `parse_mbssid_subelement()` — 本文件 L353
- `parse_rnr_subelement()` — 本文件 L536
- `hc_radio_query(pAd, &oper)` — 声明在 `include/hdev_ctrl.h:211`，返回 `INT`
- `txbf_clear_oui()`, `txbf_set_oui()` — 可能定义在 feature/txbf/
- `check_vendor_ie()` — 供应商 IE 检查
- `customer_check_vendor_ie()` — 客户供应商 IE 检查
- `WscCheckPeerDPID()` — WSC 检查（仅在 PeerProbeReqSanity 中调用的函数）
- `MboParseApMboIE()`, `OceCheckOceCap()` — MBO/OCE 相关
- `OceSendFilsDiscoveryAction()` — OCE 动作
- `IsValidChannel()` — 信道合法性检查

---

### 10. `PeerBeaconAndProbeRspSanity2` (L1688-1781, #ifdef DOT11N_DRAFT3)

**入口函数路径+行号 → 目标函数路径+行号**
1. `common/fsm/fsm_sync.c:2041` → `common/cmm_sanity.c:1688`
2. `common/scan_util.c:365` → `common/cmm_sanity.c:1688`
3. `common/fsm/sta_mgmt_sync.c:148` → `common/cmm_sanity.c:1688`
4. `common/fsm/sta_mgmt_sync.c:360` → `common/cmm_sanity.c:1688`

**返回值处理**：`BOOLEAN` — 调用者 fsm_sync.c:2041 **未检查返回值**（void 上下文）；scan_util.c:365 和 sta_mgmt_sync.c 检查了

**异常路径**：
| 行号 | 异常条件 | 日志级别 | 处理方式 |
|------|---------|---------|---------|
| L1703 | `MsgLen <= LENGTH_802_11 + TIMESTAMP_LEN + 2 + 2` | **无日志** | return FALSE |
| L1723-1724 | `MsgLen - Length < 2` | **无日志** | return FALSE |
| L1733-1736 | IE_SUPP_REG_CLASS: `pEid->Len <= 0` | DBG_LVL_INFO | return FALSE（有日志） |
| L1743-1748 | IE_OVERLAPBSS_SCAN_PARM: `!parse_overlapbss_scan_parm_ie()` | DBG_LVL_INFO | return FALSE（有日志） |
| L1757-1760 | IE_EXT_CHANNEL_SWITCH_ANNOUNCEMENT: `!parse...()` | DBG_LVL_NOTICE | return FALSE（有日志） |
| L1774-1775 | 循环内 `MsgLen - Length < 2` | **无日志** | return FALSE |

**[警告] 同类异常不一致**：头部长度检查 (L1703, L1723) 和循环内长度检查 (L1774) **无日志**，IE 内容解析失败有日志。

**关键变量**：无

**条件编译分支**：
- `#ifdef DOT11N_DRAFT3` (L1676) — 包裹整个函数

---

### 11. `MlmeScanReqSanity` (L1793-1819, #if defined(AP_SCAN_SUPPORT) || defined(CONFIG_STA_SUPPORT))

**入口函数路径+行号 → 目标函数路径+行号**
- `common/fsm/fsm_sync.c:1486` → `common/cmm_sanity.c:1793`
- 调用处：`if (MlmeScanReqSanity(pAd, Elem->Msg, Elem->MsgLen, ...))`

**返回值处理**：`BOOLEAN` — 已检查

**异常路径**：
| 行号 | 异常条件 | 日志级别 | 处理方式 |
|------|---------|---------|---------|
| L1810-1817 | `(*pBssType ...) && SCAN_MODE_VALID(*pScanType)` 不成立 | DBG_LVL_INFO | return FALSE（有日志） |

**关键变量**：`pBssType`, `pScanType`

**条件编译分支**：
- `#if defined(AP_SCAN_SUPPORT) || defined(CONFIG_STA_SUPPORT)` (L1784)

---

### 12. `PSC_Ch_Check` (L1822-1840)

**入口函数路径+行号 → 目标函数路径+行号**
- 此文件中被调用者 — 需搜索

**返回值处理**：`UCHAR` — 需确认调用处是否检查

**异常路径**：L1829-1830：`Ch == 0` 时直接返回 FALSE，无日志

---

### 13. `SwitchChSanityCheck` (L1858-1872)

**入口函数路径+行号 → 目标函数路径+行号**
- 被调用者 — 需搜索

**返回值处理**：`UCHAR` — 需确认

**异常路径**：无异常路径，不在列表中返回 0

**外部调用**：
- `hc_get_channel_ctrl(pAd->hdev_ctrl)` — 声明在 `include/hdev_ctrl.h`，**函数内可能含函数指针**

---

### 14. `SwitchChSanityCheckByWdev` (L1874-1888)

与 `SwitchChSanityCheck` 结构相同，但参数不同（传 wdev 而非 oriCh）

**外部调用**：`hc_get_channel_ctrl(pAd->hdev_ctrl)` — 同上

---

### 15. `ChannelSanity` (L1890-1903)

**外部调用**：`hc_get_channel_ctrl(pAd->hdev_ctrl)` — 同上

---

### 16. `FreqToChannel` (L1905-1923)

纯数学计算函数，**无外部调用，无异常路径**。

---

### 17. `ChannelValidForFreqList` (L1925-1941)

**外部调用**：`hc_get_channel_ctrl(pAd->hdev_ctrl)`, `FreqToChannel()`

---

### 18. `PeerDeauthSanity` (L1954-1970)

**入口函数路径+行号 → 目标函数路径+行号**
1. `sta/auth_rsp.c:80` → `common/cmm_sanity.c:1954`
2. `common/fsm/ap_mgmt_auth.c:411` → `common/cmm_sanity.c:1954`
3. `common/fsm/sta_mgmt_auth.c:380` → `common/cmm_sanity.c:1954`

调用处均以 `if (PeerDeauthSanity(...))` 检查返回值

**返回值处理**：`BOOLEAN` — 始终返回 TRUE（**无条件通过，无任何异常检查**）

**异常路径**：无 — 函数始终 return TRUE

---

### 19. `PeerAuthSanity` (L1983-2031)

**入口函数路径+行号 → 目标函数路径+行号**
1. `sta/ft_auth.c:258` → `common/cmm_sanity.c:1983`
2. `sta/ft_auth.c:364` → `common/cmm_sanity.c:1983`
3. `common/fsm/sta_mgmt_auth.c:557` → `common/cmm_sanity.c:1983`
4. `common/fsm/sta_mgmt_auth.c:745` → `common/cmm_sanity.c:1983`

**返回值处理**：`BOOLEAN` — 全部调用者检查

**异常路径**：
| 行号 | 异常条件 | 日志级别 | 处理方式 |
|------|---------|---------|---------|
| L2000-2006 | `*pAlg == AUTH_MODE_OPEN && (*pSeq != 1 && *pSeq != 2)` | DBG_LVL_INFO | return FALSE（有日志） |
| L2014-2018 | `*pAlg == AUTH_MODE_KEY && *pSeq != 1-4` | DBG_LVL_INFO | return FALSE（有日志） |
| L2026-2030 | 未知算法 | DBG_LVL_INFO | return FALSE（有日志） |

**关键变量**：`*pAlg`, `*pSeq`

**条件编译分支**：
- `#ifdef DOT11R_FT_SUPPORT` (L2021-2025) — FT 认证直接 return TRUE

---

### 20. `MlmeAuthReqSanity` (L2041-2082)

**入口函数路径+行号 → 目标函数路径+行号**
- `common/fsm/sta_mgmt_auth.c:85` → `common/cmm_sanity.c:2041`
- 调用处：`if (MlmeAuthReqSanity(pAd, Elem->wdev, ...))`

**返回值处理**：`BOOLEAN` — 已检查

**异常路径**：
| 行号 | 异常条件 | 日志级别 | 处理方式 |
|------|---------|---------|---------|
| L2061-2081 | 算法或地址无效 | DBG_LVL_INFO | return FALSE（有日志） |

**条件编译**：
- `#ifdef CONFIG_STA_SUPPORT` (L2043-2045, L2053-2055, L2067-2075)
- `#ifdef WSC_INCLUDED` (L2068-2073)
- `#ifdef DOT11R_FT_SUPPORT` (L2062-2064)

---

### 21. `MlmeAssocReqSanity` (L2095-2112)

**入口函数路径+行号 → 目标函数路径+行号**
- `common/fsm/sta_mgmt_assoc.c:1407` → `common/cmm_sanity.c:2095`
- `common/fsm/sta_mgmt_assoc.c:1811` → `common/cmm_sanity.c:2095`
- 调用处：`if (MlmeAssocReqSanity(...) == FALSE)`

**返回值处理**：`BOOLEAN` — 已检查

**异常路径**：无 — 始终 return TRUE（**无条件通过，无任何异常检查**）

---

### 22. `PeerDisassocSanity` (L2125-2137)

**入口函数路径+行号 → 目标函数路径+行号**
- `common/fsm/sta_mgmt_assoc.c:3210` → `common/cmm_sanity.c:2125`
- 调用处：`if (PeerDisassocSanity(...))`

**返回值处理**：`BOOLEAN` — 始终 return TRUE（**无条件通过，无任何异常检查**）

---

### 23. `NetworkTypeInUseSanity` (L2156-2220)

纯逻辑判断函数，有 BUG 风险（L2180 使用了 `pBss->SupRate[i]` 而非 `pBss->ExtRate[i]`）

**[警告] 可疑代码**：L2180 的 for 循环访问 `pBss->SupRate[i]` 但遍历的是 `pBss->ExtRateLen`，疑似 copy-paste 错误。

---

### 24. `PeerProbeReqSanity` (L2231-2676)

**入口函数路径+行号 → 目标函数路径+行号**
1. `common/fsm/fsm_sync.c:2211` → `common/cmm_sanity.c:2231`
2. `os/linux/cfg80211/cfg80211_rx.c:230` → `common/cmm_sanity.c:2231`

**返回值处理**：`BOOLEAN` — 全部调用者检查

**异常路径**（主要）：
| 行号 | 异常条件 | 日志级别 | 处理方式 |
|------|---------|---------|---------|
| L2275-2276 | `MsgLen < LENGTH_802_11 + 2` | **无日志** | return FALSE |
| L2285-2289 | SSID IE 格式错误 | DBG_LVL_INFO | return FALSE（有日志） |
| L2306-2312 | ACL 检查失败（广播） | DBG_LVL_ERROR | return FALSE（有日志） |
| L2318-2324 | ACL 检查失败（单播） | DBG_LVL_ERROR | return FALSE（有日志） |
| L2345-2348 | `pPeerWscIe == NULL` (alloc 失败) | DBG_LVL_ERROR | return FALSE（有日志） |
| L2497-2504 | IE_HT_CAP: `!parse_ht_cap_ie()` | DBG_LVL_WARN | return FALSE（释放 pPeerWscIe，有日志） |
| L2528-2535 | IE_VHT_CAP: 长度不足 | DBG_LVL_WARN | return FALSE（释放 pPeerWscIe，有日志） |
| L2541-2547 | IE_WLAN_EXTENSION: `eid_len < 1` | **无日志** | return FALSE（释放 pPeerWscIe） |
| L2554-2560 | FILS 相关：`eid_len - 2 < sizeof(MaxChannelTime)` | **无日志** | return FALSE（释放 pPeerWscIe） |
| L2578-2584 | Short SSID: `eid_len - 1 < SHORT_SSID_LEN` | DBG_LVL_WARN | return FALSE（释放 pPeerWscIe，有日志） |
| L2596-2602 | `eht_get_ies() < 0` | **无日志** | return FALSE（释放 pPeerWscIe） |

**[警告] 同类异常不一致**：
- L2275（最小长度检查）、L2541-2547（IE_WLAN_EXTENSION）、L2554-2560（FILS）、L2596-2602（eht_get_ies）静默返回**无日志**
- 其他异常场景有日志

**关键变量**：`Fr->Octet`, `pPeerWscIe`, `PeerWscIeLen`, `bWscCheck`, `ProbeReqParam`

**条件编译分支**（大量）：
- `#ifdef CONFIG_AP_SUPPORT` (L2240-2250, L2281-2283, L2341-2351, L2618-2674)
- `#ifdef WSC_INCLUDED` / `#ifdef WSC_AP_SUPPORT`
- `#ifdef EM_PLUS_SUPPORT` (L2271-2326)
- `#ifdef DOT11_EHT_BE` (L2268-2270, L2440-2444, L2592-2603)
- `#ifdef OCE_SUPPORT` / `#ifdef MBO_SUPPORT` / `#ifdef CONFIG_AP_SUPPORT`
- `#ifdef RSSI_FEEDBACK` (L2365-2375)
- `#ifdef WH_EVENT_NOTIFIER` (L2252-2254, L2376-2386, L2490-2495, L2519-2522)
- `#ifdef CUSTOMER_VENDOR_IE_SUPPORT` (L2387-2395)
- `#ifdef CONFIG_HOTSPOT` (L2447-2463, L2465-2473)
- `#if (defined(CCN67_BS_SUPPORT) || defined(BAND_STEERING) || defined(WH_EVENT_NOTIFIER))` (L2474-2538)
- `#ifdef DOT11_VHT_AC` (L2506-2537)
- `#ifdef DOT11_HE_AX` (L2571-2591)

---

### 25. `IsPublicActionFrame` (L2693-2718)

**入口函数路径+行号 → 目标函数路径+行号**
- `ap/ap_data.c:5117` → `common/cmm_sanity.c:2694`

**返回值处理**：`BOOLEAN` — 调用处用 `if (IsPublicActionFrame(...))` 判断

**异常路径**：无异常路径，正常逻辑判断

---

## 汇总

### 1. 调用链总条数

25 条函数定义路径（含 static/hidden 函数），对外暴露约 16 个函数由其他模块调用。

### 2. 涉及文件清单（行号范围）

| 文件 | 行号范围 |
|------|---------|
| `common/cmm_sanity.c` | L1-L2718 |
| `common/action.c` | L153, L274, L334 |
| `common/ba_action.c` | L2803, L2945, L3001 |
| `common/fsm/fsm_sync.c` | L1486, L1810, L2041, L2211, L2343, L2462 |
| `common/fsm/sta_mgmt_assoc.c` | L1407, L1811, L3210 |
| `common/fsm/sta_mgmt_auth.c` | L85, L380, L557, L745 |
| `common/fsm/ap_mgmt_auth.c` | L411 |
| `common/fsm/sta_mgmt_sync.c` | L148, L360 |
| `common/scan_util.c` | L365 |
| `sta/auth_rsp.c` | L80 |
| `sta/ft_auth.c` | L258, L364 |
| `feature/rrm/rrm.c` | L848 |
| `os/linux/cfg80211/cfg80211_rx.c` | L230 |
| `ap/ap_data.c` | L5117 |
| `include/rtmp.h` | L9487, L9700, L9709, L9724, L9734, L9739, L9746, L9752, L9761, L9779, L9803, L9810, L9854, L9859, L9864, L13028, L13143-L13170 |
| `common/cmm_info_element.c` | L1620-L1762（所有 parse_* 函数定义）|
| `protocol/be/mgmt_eht.c` | L1898（eht_get_ies 定义）|
| `include/eht.h` | L385（eht_get_ies 声明）|
| `include/bss_mngr.h` | L1203（parse_multi_link_ie 声明）|
| `include/hdev_ctrl.h` | L211-L212 |
| `include/rtmp_def.h` | 宏定义 |

### 3. 有条件声明无定义的函数名

（在当前 mt_wifi7 源码树中声明了但未找到定义 — 需确认是否在闭源 ko 中）

| 函数名 | 文件 | 行号 | 状态 |
|--------|------|------|------|
| `hc_get_channel_ctrl` | `include/hdev_ctrl.h` | 声明 | [正确] 定义在 `hw_ctrl/hdev_ctrl.c` |
| `hc_radio_query` | `include/hdev_ctrl.h:211` | 声明 | [正确] 定义在 `hw_ctrl/hdev_ctrl.c` |
| `parse_qbss_load_ie` | `include/rtmp.h:13153` | 声明 | [正确] 定义在 `cmm_info_element.c:1640` |
| `parse_multi_link_ie` | `include/bss_mngr.h:1203` | 声明 | [正确] 定义在 `protocol/be/mgmt_eht.c` |
| `eht_get_ies` | `include/eht.h:385` | 声明 | [正确] 定义在 `mgmt_eht.c:1898` |
| `check_vendor_ie` | `include/rtmp.h` | 声明 | 需确认 |
| `txbf_clear_oui`, `txbf_set_oui` | 未在 include 中找到 | 声明 | 可能在 txbf 模块 |

**没有发现有条件声明但无定义的函数。所有被调用的外部函数在源码树中均有定义或声明在头文件中。但注意部分函数可能通过 EXPORT_SYMBOL 进入闭源 ko。**

### 4. 条件编译宏出现位置汇总

| 宏 | 出现文件:行号 |
|----|-------------|
| `DOT11R_FT_SUPPORT` | L29, L1389, L2021, L2062 |
| `MWDS` | L41, L1136 |
| `DOT11V_MBSSID_SUPPORT` | L352, L1535 |
| `DOT11_EHT_BE` | L297, L313, L371, L441, L473, L508, L526, L1516, L1524, L1533, L1547, L2440, L2592 |
| `MAP_6E_SUPPORT` | L534, L561, L564, L1549 |
| `CONFIG_6G_SUPPORT` | L534, L567, L1549 |
| `UNALIGNMENT_SUPPORT` | L199, L207, L274, L282, L901, L915 |
| `CFG_BIG_ENDIAN` | L916, L1402, L1414, L1438 |
| `CONFIG_STA_SUPPORT` | L739, L761, L921, L948, L986, L1040, L1144, L1166, L1363, L1370, L1596, L1647, L1784, L2043, L2067 |
| `TXBF_SUPPORT` | L834, L1119 |
| `OCE_SUPPORT` / `MBO_SUPPORT` | L756-760, L772-778, L1261-1287, L1639-1671, L2255-2261, L2426-2439, L2548-2570 |
| `DOT11_VHT_AC` | L1410, L1511, L1592, L2196, L2506, L2537 |
| `DOT11_HE_AX` | L1513, L2571, L2591 |
| `DOT11N_DRAFT3` | L1676 |
| `AP_SCAN_SUPPORT` | L1784 |
| `CUSTOMER_VENDOR_IE_SUPPORT` | L1113, L2168, L2387 |
| `RSSI_FEEDBACK` | L2365 |
| `WH_EVENT_NOTIFIER` | L2252, L2376, L2490, L2519 |
| `CONFIG_HOTSPOT` | L2447, L2465 |
| `WSC_INCLUDED` / `WSC_AP_SUPPORT` | L2241, L2245, L2263, L2343, L2400, L2424, L2499, L2530, L2542, L2555, L2578, L2618-2673 |
| `EM_PLUS_SUPPORT` | L2271, L2290 |
| `CONFIG_RCSA_SUPPORT` | L966, L1058, L1070 |
| `CFG_RSNO_SUPPORT` | L1102 |
| `CONFIG_OWE_SUPPORT` | L1168 |
| `CCN67_BS_SUPPORT` / `BAND_STEERING` | L2474-2516 |
| `DOT11_N_SUPPORT` | L1145, L1165 |
| `DFS_SLAVE_SUPPORT` | L2195 |
| `WDS_SUPPORT` | L2187 |
| `ATE`/`CONFIG_ATE` | L2295 |
| `VENDOR10_CUSTOM_RSSI_FEATURE` | L2285, L2423 |
| `CONFIG_MAP_SUPPORT` | L1816 |
| `WIFI_REGION32_HIDDEN_SSID_SUPPORT` | L1816 |

### 5. 所有函数指针注册和调用位置

**本文件中未发现直接的函数指针调用。** 但以下路径可能通过函数指针转发：

| 位置 | 类型 | 说明 |
|------|------|------|
| `ops->mac_entry_lookup(pAd, ...)` (L1463) | 函数指针 | `wdev->wdev_ops` 的函数指针调用，注册点在 `wdev_ops_init` 等位置 |
| `fsm_ops->tx_probe_response_xmit(...)` (fsm_sync.c L2265) | 函数指针 | 由 sanity 调用者的上层传下 |
| `hc_get_channel_ctrl()` 内部 | 函数指针风险 | `hdev_ctrl.c` 内可能藏有 `arch_ops` 或 `chip_ops` 函数指针 |

**函数指针注册点**（在源码中找到的）：
- `wdev_ops` 初始化在 `common/wdev.c` 或各 chip 目录中
- `sync_fsm_ops` 初始化在 `common/fsm/fsm_ops.c` 或 `fsm_sync.c` 末尾

### 6. 所有返回值没被检查的地方

**非 void 函数返回值未检查：**

| 文件:行号 | 函数 | 类型 | 说明 |
|-----------|------|------|------|
| `cmm_sanity.c:842` | `txbf_clear_oui()` | **需确认** | 返回值可能被忽略 |
| `cmm_sanity.c:1125-1127` | `txbf_set_oui()` | **需确认** | 同上 |
| `cmm_sanity.c:1134` | `check_vendor_ie()` | **需确认** | 返回值可能被忽略 |
| `cmm_sanity.c:2586` | `NdisMoveMemory()` | **宏** | 宏，无返回值 |
| `cmm_sanity.c:1135` | `NdisCopyMemory()` | **宏** | 宏，无返回值 |
| `cmm_sanity.c:459` | `BssTableSearch()` | **INT** | 返回值被检查（`idx != BSS_NOT_FOUND`） |
| `cmm_info_element.c` 全部 parse_* 函数 | **INT** | 在本文件内被 `if (parse_xxx(pEid))` 隐式检查，但把 INT 当 BOOLEAN 用（非零=true）是**风险** |

**[警告] 主要风险**：
- `hc_radio_query()` (L1585) 返回值被检查 `== HC_STATUS_OK` — 正常
- `parse_addba_option_element()` (L267-271) — **返回值未检查**（可能是 void，需确认原型）
- `os_alloc_mem()` (L782, L2344, L1797, L2330-L2442 等处) — 通过 `if (!ptr) return FALSE` 检查
- **`PeerBeaconAndProbeRspSanity2` 在 `fsm_sync.c:2041` 处的返回值未被检查** — 调用者忽略返回值

### 7. 所有错误被静默消耗的地方

**无日志的 return FALSE（静默消耗）：**

| 文件:行号 | 函数 | 条件 |
|-----------|------|------|
| `cmm_sanity.c:121` | `MlmeDelBAReqSanity` | `!IS_WCID_VALID()` |
| `cmm_sanity.c:339` | `PeerDelBAActionSanity` | `MsgLen != sizeof(FRAME_DELBA_REQ)` |
| `cmm_sanity.c:342` | `PeerDelBAActionSanity` | `!VALID_UCAST_ENTRY_WCID()` |
| `cmm_sanity.c:1086-1092` | `PeerBeaconAndProbeRspSanity` | IE_WIDE_BW_CH_SWITCH 长度 != 3 |
| `cmm_sanity.c:1413-1432` | `PeerBeaconAndProbeRspSanity` | IE_VHT_CAP 长度 != sizeof |
| `cmm_sanity.c:1437-1452` | `PeerBeaconAndProbeRspSanity` | IE_VHT_OP 长度 != sizeof |
| `cmm_sanity.c:1457-1478` | `PeerBeaconAndProbeRspSanity` | IE_OPERATING_MODE_NOTIFY 条件不满足 |
| `cmm_sanity.c:1517-1520` | `PeerBeaconAndProbeRspSanity` | `eht_get_ies() < 0` |
| `cmm_sanity.c:1524-1531` | `PeerBeaconAndProbeRspSanity` | `parse_multi_link_ie() < 0` |
| `cmm_sanity.c:1703` | `PeerBeaconAndProbeRspSanity2` | 头部长度不足 |
| `cmm_sanity.c:1723` | `PeerBeaconAndProbeRspSanity2` | 循环内长度不足 |
| `cmm_sanity.c:1774` | `PeerBeaconAndProbeRspSanity2` | 循环内长度不足 |
| `cmm_sanity.c:2275` | `PeerProbeReqSanity` | `MsgLen < LENGTH_802_11 + 2` |
| `cmm_sanity.c:2541-2546` | `PeerProbeReqSanity` | IE_WLAN_EXTENSION `eid_len < 1` |
| `cmm_sanity.c:2554-2559` | `PeerProbeReqSanity` | FILS 参数长度不足 |
| `cmm_sanity.c:2596-2601` | `PeerProbeReqSanity` | `eht_get_ies() < 0` |
| `cmm_sanity.c:458-464` | `parse_mbssid_subelement` | mbssid_idx_ie/non_tx_ssid_ie 为 NULL（goto PARSE_END 跳过） |

### 8. 涉及的其他模块名称

| 模块 | 文件路径前缀 | 交互方式 |
|------|-------------|---------|
| **action (BA/ADDBA/DELBA)** | `common/action.c` | 调用本文件的 BA sanity 函数 |
| **ba_action** | `common/ba_action.c` | 调用本文件的 PeerAddBAReq/DelBARsp sanity |
| **FSM (sync 状态机)** | `common/fsm/fsm_sync.c` | 主要调用者（4 个函数） |
| **FSM (sta mgmt)** | `common/fsm/sta_mgmt_assoc.c`, `sta_mgmt_auth.c`, `sta_mgmt_sync.c` | 调用 Assoc/Auth/Beacon sanity |
| **FSM (ap mgmt)** | `common/fsm/ap_mgmt_auth.c` | 调用 PeerDeauthSanity |
| **STA (auth)** | `sta/auth_rsp.c`, `sta/ft_auth.c` | 调用 PeerAuth/Deauth Sanity |
| **RRM (802.11k)** | `feature/rrm/rrm.c` | 调用 PeerBeaconAndProbeRspSanity |
| **cfg80211** | `os/linux/cfg80211/cfg80211_rx.c` | 调用 PeerProbeReqSanity |
| **AP data** | `ap/ap_data.c` | 调用 IsPublicActionFrame |
| **cmm_info_element** | `common/cmm_info_element.c` | **被本文件大量调用**（所有 parse_* 函数） |
| **mgmt_eht** | `protocol/be/mgmt_eht.c` | 提供 eht_get_ies 和 parse_multi_link_ie |
| **mgmt_entrytb** | `common/mgmt/mgmt_entrytb.c` | 提供 entry_get |
| **hdev_ctrl** | `hw_ctrl/hdev_ctrl.c` | 提供 hc_get_channel_ctrl / hc_radio_query |
| **txbf** | `feature/txbf/` | 提供 txbf_clear/set_oui |
| **MBO/OCE** | `feature/mbo/` | 提供 MBO/OCE 解析函数 |
| **WSC** | `feature/wps/` | 提供 WSC 相关函数 |
| **scan** | `common/scan_util.c` | 调用 PeerBeaconAndProbeRspSanity2 |
| **band_steering** | `feature/band_steering/` | 条件编译引用 |

---

### 9. 同类异常处理方式对比表

| 函数 | 位置 1 | 处理方式 1 | 位置 2 | 处理方式 2 | 差异说明 |
|------|--------|-----------|--------|-----------|---------|
| `MlmeDelBAReqSanity` | L121: `!IS_WCID_VALID` | **无日志** → return FALSE | L124-L146: 其他 4 个异常 | DBG_LVL_ERROR 日志 → return FALSE | 首个异常检查静默，其余有日志 |
| `PeerDelBAActionSanity` | L339: 长度错误 | **无日志** → return FALSE | L342: WCID 无效 | **无日志** → return FALSE | **全部静默**，与其他 BA sanity 函数不同 |
| `PeerBeaconAndProbeRspSanity` | IE_WIDE_BW_CH_SWITCH (L1086-1093), IE_VHT_CAP (L1413-1433), IE_VHT_OP (L1437-1453), IE_OPERATING_MODE_NOTIFY (L1457-1479), eht_get_ies (L1517-1521), parse_multi_link_ie (L1524-1532) | **无日志** → return FALSE | 其他 IE 解析失败 | 有日志（INFO/WARN/NOTICE）→ return FALSE | **静默 vs 非静默不一致**，涉及 6 个 IE 类型 |
| `PeerBeaconAndProbeRspSanity` | VIE 空间不足 (L844-849) | DBG_LVL_WARN → **break**（继续使用已有数据） | 所有 IE 解析失败 | return FALSE（丢弃整个帧） | 处理策略完全不同：一个继续使用部分数据，一个丢弃整个帧 |
| `PeerBeaconAndProbeRspSanity2` | 头部长度不足 (L1703, L1723) | **无日志** → return FALSE | IE 内容解析失败 (L1733, L1743, L1757) | 有日志 → return FALSE | 静默 vs 有日志 |
| `parse_mbssid_subelement` | mbssid_idx/non_tx_ssid 为 NULL (L458-464) | **无日志** → goto PARSE_END（跳过） | 其他异常 | ret=FALSE, goto out（丢弃整体） | 一个跳过当前 profile，一个丢弃整个 mbssid |
| `PeerProbeReqSanity` | 最小长度 (L2275), IE_WLAN_EXTENSION (L2541), FILS (L2554), eht_get_ies (L2596) | **无日志** → return FALSE | 其他异常 (L2285, L2306, L2497, L2528, L2578) | 有日志 → return FALSE | 涉及 4 个静默场景 vs 5 个有日志场景 |

---

### 10. 调用者并发分析

**FSM 调度架构**：所有 `sync_fsm_*` 函数均由 MLME 消息队列调度，在**单线程**的 MLME 工作队列/线程中串行执行。因此：

| 函数 | 调用者 | 文件:行号 | 是否可能并发 | 锁保护 |
|------|--------|-----------|------------|--------|
| `MlmeAddBAReqSanity` | `action.c:153` | `common/action.c` | **不并发**（MLME 队列串行） | FSM 消息队列隐式保护 |
| `MlmeDelBAReqSanity` | `action.c:274` | `common/action.c` | **不并发** | FSM 消息队列隐式保护 |
| `mlme_addba_resp_sanity` | `action.c:334` | `common/action.c` | **不并发** | FSM 消息队列隐式保护 |
| `PeerAddBAReqActionSanity` | `ba_action.c:2803` | `common/ba_action.c` | **ba_action 可能在 softirq 或工作队列中** | 需确认 ba_action 上下文是否有锁 |
| `PeerAddBARspActionSanity` | `ba_action.c:2945` | `common/ba_action.c` | 同上 | 同上 |
| `PeerDelBAActionSanity` | `ba_action.c:3001` | `common/ba_action.c` | 同上 | 同上 |
| `PeerBeaconAndProbeRspSanity` | `fsm_sync.c:1810` | `common/fsm/fsm_sync.c` | **不并发**（FSM 同步状态机） | MLME 队列 |
| `PeerBeaconAndProbeRspSanity` | `fsm_sync.c:2343` | `common/fsm/fsm_sync.c` | **不并发**（FSM 空闲状态机） | MLME 队列 |
| `PeerBeaconAndProbeRspSanity` | `fsm_sync.c:2462` | `common/fsm/fsm_sync.c` | **不并发**（FSM 关联状态机） | MLME 队列 |
| `PeerBeaconAndProbeRspSanity` | `rrm.c:848` | `feature/rrm/rrm.c` | 可能并发（RRM 定时器/工作队列） | 需确认 RRM 锁 |
| `PeerBeaconAndProbeRspSanity2` | `fsm_sync.c:2041` | `common/fsm/fsm_sync.c` | **不并发** | MLME 队列 |
| `PeerBeaconAndProbeRspSanity2` | `scan_util.c:365` | `common/scan_util.c` | **scan_util 可能多上下文** | 需确认扫描锁 |
| `PeerBeaconAndProbeRspSanity2` | `sta_mgmt_sync.c:148,360` | `common/fsm/sta_mgmt_sync.c` | **不并发**（STA 状态机） | FSM 队列 |
| `MlmeScanReqSanity` | `fsm_sync.c:1486` | `common/fsm/fsm_sync.c` | **不并发** | MLME 队列 |
| `MlmeAuthReqSanity` | `sta_mgmt_auth.c:85` | `common/fsm/sta_mgmt_auth.c` | **不并发** | FSM 队列 |
| `MlmeAssocReqSanity` | `sta_mgmt_assoc.c:1407,1811` | `common/fsm/sta_mgmt_assoc.c` | **不并发** | FSM 队列 |
| `PeerDeauthSanity` | `ap_mgmt_auth.c:411`, `sta_mgmt_auth.c:380`, `auth_rsp.c:80` | 3 个不同调用者 | **不并发**（都通过 MLME 队列） | FSM 队列 |
| `PeerAuthSanity` | `sta/ft_auth.c:258,364`, `sta_mgmt_auth.c:557,745` | 2 个模块 | **不并发**（MLME 队列/FT 在 STA 上下文） | 隐式 |
| `PeerDisassocSanity` | `sta_mgmt_assoc.c:3210` | `common/fsm/sta_mgmt_assoc.c` | **不并发** | FSM 队列 |
| `PeerProbeReqSanity` | `fsm_sync.c:2211` | `common/fsm/fsm_sync.c` | **不并发**（FSM 空闲状态机） | MLME 队列 |
| `PeerProbeReqSanity` | `cfg80211_rx.c:230` | `os/linux/cfg80211/` | **可能并发**（cfg80211 RX 在 softirq 或工作队列） | 需确认 cfg80211 RX 锁 |
| `IsPublicActionFrame` | `ap_data.c:5117` | `ap/ap_data.c` | 可能并发（数据路径 RX） | 需确认 ap_data RX 锁 |

**关键并发风险**：
1. **`PeerBeaconAndProbeRspSanity` 被 RRM 调用**时可能与 FSM 同时执行，操作 `ie_list` 等数据结构
2. **`PeerProbeReqSanity` 被 cfg80211 RX 调用**时可能与 FSM 中的调用并发，操作 `pAd` 全局结构
3. **`PeerAddBAReqActionSanity`/`PeerAddBARspActionSanity`** 在 `ba_action.c` 中可能在 softirq 上下文中执行
4. **`PeerBeaconAndProbeRspSanity2`** 被 `scan_util.c` 调用时可能在扫描相关上下文中执行

---

## 关键发现总结

1. **`NetworkTypeInUseSanity` (L2180)**：疑似 copy-paste bug — 用 `pBss->SupRate[i]` 遍历 `pBss->ExtRateLen` 范围
2. **14 处静默消耗**：异常返回时无日志，其中 `PeerDelBAActionSanity` 全部异常路径均无日志
3. **`PeerAddBARspActionSanity` MLO 分支** (L294-316)：`mld_entry == NULL` 时静默 return，无日志
4. **`PeerBeaconAndProbeRspSanity` VIE 溢出**：break 而非 return FALSE，与其他 IE 错误处理策略不同
5. **`parse_mbssid_subelement` 缺失 IE 时**：goto PARSE_END 静默跳过（不视为错误）vs 其他异常 goto out 丢弃整体
6. **`PeerBeaconAndProbeRspSanity2` 在 fsm_sync.c:2041 返回值未检查**
7. **所有 parse_* 函数返回 INT 却被当 BOOLEAN 使用**（`if (parse_xxx())` — 非零视为 true）— 这些函数的正数返回值含义被忽略
8. **`PeerDeauthSanity`/`PeerDisassocSanity`/`MlmeAssocReqSanity`** 始终 return TRUE，不做任何检查
