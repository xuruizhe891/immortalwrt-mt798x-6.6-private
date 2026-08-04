# BSS Manager 全链追溯报告

**追溯日期**: 2026-07-11
**SDK**: MediaTek mt_wifi7 (package/mtk/drivers/mt_wifi7/src/mt_wifi)
**追溯范围**: `bss_mngr_main.c` (2581行) + `bss_mngr_element.c` (2453行)
**关联文件**: `bss_mngr.h` (1257行), `bss_mngr.c` (7373行), `bss_mngr_sec.c` (429行)

---

## 1. 架构总览 — 三层调用模型

```
┌──────────────────────────────────────────────────────────────────┐
│  Layer 1: Public API / 事件处理                                  │
│  bss_mngr_main.c  (Logan layer)                                 │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │  bss_mngr_dev_reg(), bss_mngr_dev_dereg(),                     │  │
│  │  bss_mngr_event_add_sta(), bss_mngr_event_conn_act(), ...     │  │
│  └──────────────┬─────────────────────────────────────────────┘  │
│                 │ 通过 bmgr_ops 下发                              │
│                 ▼                                                │
│  Layer 2: Core Implementation                                    │
│  bss_mngr.c (7373行)  【未逐行追溯】                              │
│  包含 bss_mngr_con_* 系列函数                                     │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │  bss_mngr_con_dev_reg(), bss_mngr_con_mld_group_create(), ...│ │
│  └──────────────┬─────────────────────────────────────────────┘  │
│                 │ 回调 bmgr_event_ops                              │
│                 ▼                                                │
│  Layer 3: Event Callback (回 Layer 1)                            │
│  bss_mngr_main.c 中的 bmgr_event_ops 函数表                      │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │  bss_mngr_event_bcn_update(), bss_mngr_event_add_mld(), ...  │ │
│  └─────────────────────────────────────────────────────────────┘ │
│                                                                  │
│  独立模块: bss_mngr_element.c                                    │
│  被 bss_mngr.c (Layer 2) 调用, 构建/解析 802.11 IEs              │
│  不依赖 Layer 1/3, 可视为纯计算模块                               │
└──────────────────────────────────────────────────────────────────┘
```

---

## 2. bss_mngr_main.c — 函数清单与调用链

### 2.1 事件回调函数 (经 bmgr_event_ops 表, 见 L1290-1326)

| # | 函数名 | 行号 | 功能 | 内部调用链 |
|---|--------|------|------|-----------|
| 1 | `bss_mngr_event_bcn_update` | L25 | Beacon 更新通知 | → `RtmpOsGetNetDevWdev` → `UpdateBeaconHandler(ad, wdev, BCN_REASON(BCN_UPDATE_BMGR))` |
| 2 | `bss_mngr_event_bss_attr_update` | L41 | BSS 属性更新 (MLD caps) | → `wlan_config_set_t2lm_nego_support` → `wlan_config_set_emlsr_mr` → `wlan_config_set_trans_to` → `wlan_config_set_eml_omn_en` → 可选 `UpdateBeaconHandler` |
| 3 | `bss_mngr_event_ie_fragment` | L74 | IE 分片 | → `fragment_information_element` |
| 4 | `bss_mngr_event_add_mld`【EHT_BE】 | L84 | 添加 MLD 组 | → `ap_mld_type_trans` → `HcAcquireMldRsc(ad, mld_type, mld_grp, mld_addr)` |
| 5 | `bss_mngr_event_del_mld`【EHT_BE】 | L107 | 删除 MLD 组 | → `HcReleaseMldRsc(ad, mld_grp)` |
| 6 | `bss_mngr_event_mld_add_link`【EHT_BE】 | L125 | MLD 添加 Link | → `HcAcquireMldLinkRsc(ad, wdev, mld_grp)` |
| 7 | `bss_mngr_event_mld_del_link`【EHT_BE】 | L144 | MLD 删除 Link | → `HcReleaseMldLinkRsc(ad, wdev)` |
| 8 | `bss_mngr_event_add_sta`【EHT_BE】 | L321 | 添加 STA (MLD) | → `MacTableLookup` → `MacTableInsertEntry` → `bss_mngr_fill_peer_mlo_info` → `get_mld_entry_by_mac` → `create_mld_entry`/`update_mld_entry` → `hlist_add_head_rcu`/`hlist_replace_rcu` → `update_link_mld_entry` → `mt_call_rcu` → `bss_mngr_check_last_peer` |
| 9 | `bss_mngr_event_conn_act`【EHT_BE】 | L449 | 连接动作 | → `wdev->wdev_ops->conn_act(wdev, pEntry)` |
| 10 | `bss_mngr_event_del_sta`【EHT_BE】 | L471 | 删除 STA | → `_MacTableDeleteEntry(ad, pEntry->wcid, pEntry->Addr)` |
| 11 | `bss_mngr_event_disconn_mld_sta`【EHT_BE】 | L496 | 断开 MLD STA | → `APMlmeKickOutSta(ad, pEntry->Addr, pEntry->wcid, REASON_DISASSOC_INACTIVE)` |
| 12 | `bss_mngr_event_disconn_act`【EHT_BE】 | L518 | 断开动作 | → `wdev->wdev_ops->disconn_act(wdev, pEntry)` |
| 13 | `bss_mngr_event_query_probe_rsp_frame`【EHT_BE】 | L534 | 查询 Probe Rsp 帧 | → `eht_mlo_query_link_probe_rsp_frame(wdev, &rsp_buf)` |
| 14 | `bss_mngr_event_form_ml_probe_rsp_sta_pf`【EHT_BE】 | L548 | 构建 ML Probe Rsp STA Profile | → `eht_mlo_query_link_probe_rsp_frame` → `eht_ap_mlo_postprocess_reported_link_probe_rsp` → `bss_mngr_mld_add_sta_profile` |
| 15 | `bss_mngr_event_ba_ori_setup`【EHT_BE】 | L596 | BA 发起方 Setup | → `ba_ori_session_start(pAd, pEntry->wcid, ba_info->TID)` |
| 16 | `bss_mngr_event_ba_resrc_ori_add`【EHT_BE】 | L610 | BA 发起方资源添加 | → `ba_resrc_ori_add(pAd, pEntry->wcid, ba_info->TID, ...)` |
| 17 | `bss_mngr_event_ba_resrc_rec_add`【EHT_BE】 | L626 | BA 接收方资源添加 | → `ba_resrc_rec_add(pAd, pEntry->wcid, ba_info->TID, ...)` |
| 18 | `bss_mngr_event_ba_resrc_ori_del`【EHT_BE】 | L642 | BA 发起方资源删除 | → `ba_resrc_ori_del` → 可选 `ba_send_delba` |
| 19 | `bss_mngr_event_ba_resrc_rec_del`【EHT_BE】 | L660 | BA 接收方资源删除 | → `ba_resrc_rec_del(pAd, pEntry->wcid, ba_info->TID)` |
| 20 | `bss_mngr_event_ba_add_to_asic`【EHT_BE】 | L673 | BA 写入硬件 | → `RTMP_ADD_BA_SESSION_TO_ASIC(...)` |
| 21 | `bss_mngr_event_ba_del_from_asic`【EHT_BE】 | L687 | BA 从硬件删除 | → `RTMP_DEL_BA_SESSION_FROM_ASIC(...)` |
| 22 | `bss_mngr_event_twt_action_frm_forward`【EHT_BE】 | L700 | TWT Action 帧转发 | → `os_alloc_mem` → `REPORT_MGMT_FRAME_TO_MLME(...)` |
| 23 | `bss_mngr_event_twt_action_frm_breadown`【EHT_BE】 | L747 | TWT Action 帧分解 (1→N) | → `ActHeaderInit` → `os_move_mem` → `os_alloc_mem` → `REPORT_MGMT_FRAME_TO_MLME(...)` |
| 24 | `bss_mngr_event_twt_action_frm_agg`【EHT_BE】 | L828 | TWT Action 帧聚合 (N→1) | → `os_alloc_mem` → `REPORT_MGMT_FRAME_TO_MLME(...)` |
| 25 | `bss_mngr_event_mld_twt_wait_ack_inform`【EHT_BE】 | L865 | TWT Wait Ack 通知 | → `twt_wait_ack_inform(peer_entry->wdev, peer_entry->wcid, wait_ack_sts)` |
| 26 | `bss_mbgr_event_mld_mwds_enable`【MWDS】 | L881 | MWDS 启用/禁用 | → `MWDSEnable`/`MWDSDisable` |
| 27 | `bss_mngr_event_mld_critical_update_bcn`【EHT_BE】 | L905 | MLD Critical Update | → `UpdateBeaconHandler(ad, wdev, BCN_SET_CRIT_UPD(reason))` |
| 28 | `bss_mngr_event_mld_critical_update_op_lock`【EHT_BE】 | L926 | Critical Update Op Lock | → `bcn_bpcc_op_lock_by_bssmngr` / `bcn_bpcc_op_unlock_by_bssmngr` / `bcn_bpcc_op_lock_set_timer_by_bssmngr` / `bcn_bpcc_mld_id_log_sync` |
| 29 | `bss_mngr_event_mld_eml_op_update`【EHT_BE】 | L952 | EML 操作更新 | → `mld_entry_fill_fields` → `arch_ops->archUpdateEMLOp` → `ActHeaderInit` → `MiniportMMRequest` |
| 30 | `bss_mngr_event_tx_link_recomm`【EHT_BE】 | L1031 | 发送 Link Recommendation | → `MlmeAllocateMemory` → `ActHeaderInit` → `MakeOutgoingFrame` → `MiniportMMRequest` → `MlmeFreeMemory` |
| 31 | `bss_mngr_event_mld_reconfig`【EHT_BE】 | L1234 | ML Reconfiguration | → `bss_mngr_reconfig_available_link_find` → `bss_mngr_reconfig_sta_setup_link_set` → `cntl_disconnect_request` |

### 2.2 内部辅助函数

| # | 函数名 | 行号 | 功能 |
|---|--------|------|------|
| 32 | `bss_mngr_peer_integrity_check` | L162 | MLD 对端完整性检查 (遍历所有link, 打印调试信息) |
| 33 | `bss_mngr_check_last_peer` | L242 | 检查并触发完整性检查 (最后一个对端) |
| 34 | `bss_mngr_fill_peer_mlo_info` | L272 | 填充对端 MLO 信息 (tid_map, link_sts) |
| 35 | `bss_mngr_reconfig_sta_setup_link_set`【EHT_BE】 | L1094 | Reconfig: 设置新 setup link |
| 36 | `bss_mngr_reconfig_available_link_find`【EHT_BE】 | L1177 | Reconfig: 查找可用 link |

### 2.3 Public API / 封装函数 (L1455~2581)

| # | 函数名 | 行号 | 功能 | 经由 bmgr_ops 委托 |
|---|--------|------|------|-------------------|
| 37 | `bss_mngr_init` | L1455 | 初始化 | → `bmgr_ops.bmgr_init()` |
| 38 | `bss_mngr_deinit` | L1460 | 反初始化 | → `bmgr_ops.bmgr_deinit()` |
| 39 | `bss_mngr_show_info` | L1465 | 显示信息 | → `bmgr_ops.bmgr_show_info()` |
| 40 | `bss_mngr_dev_reg` | L1470 | 设备注册 | → `bss_mngr_fill_bss_info()` → `bmgr_ops.bmgr_bss_reg()` |
| 41 | `bss_mngr_dev_dereg` | L1491 | 设备注销 | → `mbss_11v_group_remove()` → `bmgr_ops.bmgr_bss_dereg()` |
| 42 | `bss_mngr_dev_update` | L1511 | 设备信息更新 | → `bss_mngr_fill_bss_info()` → `bmgr_ops.bmgr_bss_update()` |
| 43 | `bss_mngr_ie_update` | L1532 | IE 更新 | → `bmgr_ops.bmgr_ie_update()` |
| 44 | `bss_mngr_sync_bcn_update` | L1545 | 同步 Beacon 更新 | → `bmgr_ops.bmgr_sync_bcn_update()` |
| 45 | `bss_mngr_mld_get_pad_by_band` | L1556 | 按 band 获取 adapter | → `bmgr_ops.bmgr_mld_get_pad_by_band_idx()` |
| 46 | `bss_mngr_query_mbssid_ie`【MBSSID】 | L1571 | 查询 MBSSID IE | → `bmgr_ops.bmgr_query_mbss_info()` |
| 47 | `bss_mngr_query_rnr_ie` | L1599 | 查询 RNR IE | → `bmgr_ops.bmgr_query_rnr_info()` |
| 48 | `bss_mngr_query_is_repted_ssid` | L1624 | 查询是否已报告的 SSID | → `bmgr_ops.bmgr_query_is_repted_ssid()` |
| 49 | `bss_mngr_update_oob_6g_disc`【6G】 | L1638 | 更新 OOB 6G 发现 | → `bmgr_ops.bmgr_update_oob_6g_disc()` |
| 50 | `bss_mngr_query_wdev_by_band` | L1654 | 按 band 查 wdev | → `bmgr_ops.bmgr_query_netdev_by_band()` |
| 51 | `bss_mngr_fill_mld_attr`【EHT_BE】 | L1669 | 填充 MLD 属性 | (纯数据填充) |
| 52 | `bss_mngr_mld_group_create`【EHT_BE】 | L1734 | 创建 MLD 组 | → `bss_mngr_fill_mld_attr()` → `bmgr_ops.bmgr_mld_group_create()` |
| 53 | `bss_mngr_mld_group_destroy`【EHT_BE】 | L1756 | 销毁 MLD 组 | → `bmgr_ops.bmgr_mld_group_destroy()` |
| 54 | `bss_mngr_mld_group_attr_set`【EHT_BE】 | L1772 | 设置 MLD 属性 | → `bss_mngr_fill_mld_attr()` → `bmgr_ops.bmgr_mld_group_attr_set()` |
| 55 | `bss_mngr_mld_group_add_link`【EHT_BE】 | L1792 | MLD 添加 link | → `bmgr_ops.bmgr_mld_group_add_link()` |
| 56 | `bss_mngr_mld_group_del_link`【EHT_BE】 | L1813 | MLD 删除 link | → `bmgr_ops.bmgr_mld_group_del_link()` |
| 57 | `bss_mngr_query_mld_info`【EHT_BE】 | L1825 | 查询 MLD 信息 | → `bmgr_ops.bmgr_query_mld_info()` |
| 58 | `bss_mngr_query_tid_to_link_ie`【EHT_BE】 | L1866 | 查询 T2L IE | → `bmgr_ops.bmgr_query_tid_to_link_info()` |
| 59 | `bss_mngr_query_multi_link_traffic_ie`【EHT_BE】 | L1891 | 查询 ML Traffic IE | → `bmgr_ops.bmgr_query_multi_link_traffic_ie()` |
| 60 | `bss_mngr_mld_reconfig_ie_op`【EHT_BE】 | L1918 | Reconfig IE 操作 | → `bmgr_ops.bmgr_mld_reconfig_ie_op()` |
| 61 | `bss_mngr_mld_reconfig_ie_build`【EHT_BE】 | L1926 | Reconfig IE 构建 | → `bss_mngr_mld_reconfig_ie_op()` |
| 62 | `bss_mngr_mld_reconfig_ie_clean`【EHT_BE】 | L1940 | Reconfig IE 清理 | → `bss_mngr_mld_reconfig_ie_op()` |
| 63 | `bss_mngr_mld_reconfig_ie_clean_link`【EHT_BE】 | L1953 | Reconfig IE 清理 link | → `bss_mngr_mld_reconfig_ie_op()` |
| 64 | `bss_mngr_mld_reconfig_ie_query`【EHT_BE】 | L1967 | Reconfig IE 查询 | → `bss_mngr_mld_reconfig_ie_op()` |
| 65~79 | bss_mngr_is_wdev_in_mlo_group, bss_mngr_mld_bss_linkup/down, bss_mngr_mld_bmc_sn_qry, bss_mngr_mld_conn_req/act/disconn_op, bss_mngr_query_mld_basic/ap_basic/bssid, bss_mngr_query_mld_sta_aid/conn, bss_mngr_mld_add_sta_profile/remove/sync, bss_mngr_mld_ba_*, bss_mngr_mld_twt_*, bss_mngr_mld_critical_update_*, bss_mngr_mld_eml_op_update, bss_mngr_mld_tx_link_recomm, bss_mngr_mld_reconfig_peer_mld | L1996~2581 | 杂项查询/操作 API | 全部委托 → `bmgr_ops.bmgr_*()` |

---

## 3. bss_mngr_element.c — IE 构建/解析器函数清单

### 3.1 IE 构建函数 (Build)

| # | 函数名 | 行号 | 条件编译 | 构建的 IE | 调用链 |
|---|--------|------|---------|-----------|--------|
| 1 | `build_non_tx_bssid_non_inherit_ie` | L75 | `DOT11V_MBSSID_SUPPORT` | Non-inherit IE | 纯 buffer 填充 |
| 2 | `build_non_tx_bssid_rsnxe_ie` | L122 | `DOT11V_MBSSID_SUPPORT` + `DOT11_SAE_SUPPORT` | RSNXE IE | → `NdisMoveMemory` |
| 3 | `build_non_tx_bssid_rsn_ie` | L168 | `DOT11V_MBSSID_SUPPORT` | RSN IE | → `MAKE_IE_TO_BUF` |
| 4 | `build_non_tx_bssid_wmm_cap_ie` | L200 | `DOT11V_MBSSID_SUPPORT` + `UAPSD_SUPPORT` | WMM Cap IE | → `wlan_config_get_ht_edca` → `MAKE_IE_TO_BUF` |
| 5 | `build_non_tx_bssid_cap_ie` | L251 | `DOT11V_MBSSID_SUPPORT` | Capability + SSID IE | → `MakeOutgoingFrame` |
| 6 | `build_non_tx_bssid_idx_ie` | L294 | `DOT11V_MBSSID_SUPPORT` | Multiple BSSID-Index IE | → `MakeOutgoingFrame` |
| 7 | `build_non_tx_bssid_sub_ie` | L341 | `DOT11V_MBSSID_SUPPORT` | MBSSID Sub-IE | → `build_non_tx_bssid_cap_ie` → `build_non_tx_bssid_idx_ie` → [EHT_BE] `build_multi_link_ie` → `build_multi_link_traffic_ie` → `build_non_tx_bssid_wmm_cap_ie` → `build_non_tx_bssid_rsn_ie` → `build_non_tx_bssid_rsnxe_ie` → `build_non_tx_bssid_non_inherit_ie` |
| 8 | `build_multi_bssid_ie` | L430 | `DOT11V_MBSSID_SUPPORT` | Multiple BSSID IE | → `build_non_tx_bssid_sub_ie` |
| 9 | `build_rnr_ie` | L464 | 无条件 | RNR IE | → `HcGetBandByWdev` → `Crcbitbybitfast` → `NdisMoveMemory`, `SET_*` 宏 |
| 10 | `build_multi_link_per_sta_profile` | L690 | `DOT11_EHT_BE` | Per-STA Profile | → `NdisMoveMemory`, `SET_*` 宏 → [超长] `frag_multi_link_per_sta_profile` |
| 11 | `build_multi_link_ie` | L892 | `DOT11_EHT_BE` | Multi-Link IE (Basic/ProbeReq) | → `build_multi_link_per_sta_profile` → [超长] `event_ops->bmgr_event_ie_fragment` |
| 12 | `build_multi_link_probe_rsp_complete_per_sta_pf` | L1155 | `DOT11_EHT_BE` | Probe Rsp 完整 STA Profile | → `NdisMoveMemory` 遍历 mld link |
| 13 | `build_multi_link_appl_elem_per_sta_pf` | L1208 | `DOT11_EHT_BE` | Applicable Element STA Profile | → CSA 偏移计算 → `NdisMoveMemory` |
| 14 | `build_reconfig_multi_link_per_sta_profile` | L1276 | `DOT11_EHT_BE` | Reconfig Per-STA Profile | → `NdisMoveMemory`, `SET_*` 宏 |
| 15 | `build_reconfig_multi_link_ie` | L1358 | `DOT11_EHT_BE` | Reconfig Multi-Link IE | → `build_reconfig_multi_link_per_sta_profile` |
| 16 | `build_multi_link_traffic_ie` | L1452 | `DOT11_EHT_BE` | ML Traffic IE (占位) | 存储偏移, 无实际内容 |
| 17 | `build_tid_to_link_map_ie` | L2116 | `DOT11_EHT_BE` | TID-to-Link Mapping IE | → `SET_*` 宏 → `NdisMoveMemory` |
| 18 | `build_aid_bitmap_ie` | L2256 | `DOT11_EHT_BE` | AID Bitmap IE | → `find_first_bit` / `find_last_bit` → `NdisMoveMemory` |
| 19 | `build_link_recomm_multi_link_traffic_ie` | L2344 | `DOT11_EHT_BE` | Link Recommendation ML Traffic IE | → `os_alloc_mem` → `SET_*` 宏 → `NdisMoveMemory` |

### 3.2 IE 解析函数 (Parse)

| # | 函数名 | 行号 | 条件编译 | 解析对象 | 调用链 |
|---|--------|------|---------|---------|--------|
| 20 | `parse_multi_link_per_sta_profile` | L1602 | `DOT11_EHT_BE` | Per-STA Profile | → `GET_DOT11BE_ML_PER_STA_CTRL_*` → `NdisMoveMemory` → 填充 `ml_ie_info` |
| 21 | `ml_reconfig_ie_check` | L1776 | `DOT11_EHT_BE` | Reconfig IE 类型检测 | → `GET_DOT11BE_ML_CTRL_TYPE` |
| 22 | `parse_multi_link_ie` | L1796 | `DOT11_EHT_BE` | 完整 Multi-Link IE | → 类型分发(Basic/ProbeReq/Reconfig) → Common Info 解析 → `defrag_multi_link_per_sta_profile` → `parse_multi_link_per_sta_profile` |
| 23 | `parse_tid_to_link_map_ie` | L2185 | `DOT11_EHT_BE` | TID-to-Link Mapping IE | → `GET_DOT11BE_TID2LNK_MAP_CTRL_*` → 解析 tid->link 映射 |

### 3.3 分片/组包函数 (Fragmentation)

| # | 函数名 | 行号 | 条件编译 | 功能 |
|---|--------|------|---------|------|
| 24 | `frag_multi_link_per_sta_profile` | L1473 | `DOT11_EHT_BE` | Per-STA Profile 分片 (超 255B 时插入 Fragment sub-IE) |
| 25 | `defrag_multi_link_per_sta_profile` | L1529 | `DOT11_EHT_BE` | Per-STA Profile 去分片重组 |

### 3.4 MBSSID 安全辅助函数 (DOT11V_MBSSID_SUPPORT)

| # | 函数名 | 行号 | 功能 |
|---|--------|------|------|
| 26 | `has_rsn_ie` | L26 | 检查 entry 是否有 RSN IE |
| 27 | `has_rsnxe_ie`【SAE】 | L47 | 检查 entry 是否有 RSNXE IE |

---

## 4. 条件编译分支全读结果

### 4.1 bss_mngr_main.c 条件分支

| 条件宏 | 出现位置(L行) | 保护的内容 |
|--------|-------------|-----------|
| `#ifdef DOT11_EHT_BE` | L83, L1294~1325, L1669~2581 | MLD 核心功能: add_mld, del_mld, add_sta, del_sta, BA, TWT, EML, Reconfig, Critical Update, Link Recomm, MWDS 等 |
| `#ifdef MWDS` | L880, L1317~1319, L2515~2529 | MWDS 启用/禁用 |
| `#ifdef CONFIG_6G_SUPPORT` | L1401, L1637~1652 | 6G OOB 发现规则更新 |
| `#ifdef CONFIG_AP_SUPPORT` | L1350, L1359, L1371, L1399, L1409, L1429 | AP 模式: pMbss 访问, MBSSID, SSID, security |
| `#ifdef DOT11V_MBSSID_SUPPORT` | L1371, L1501~1503, L1570~1597 | MBSSID 组管理, MBSSID IE 查询 |
| `#if defined(CONFIG_AP_SUPPORT) && defined(DOT11V_MBSSID_SUPPORT)` | L1371 | AP + MBSSID 联合条件 |

### 4.2 bss_mngr_element.c 条件分支

| 条件宏 | 出现位置(L行) | 保护的内容 |
|--------|-------------|-----------|
| `#ifdef DOT11V_MBSSID_SUPPORT` | L24(L461), L145, L198+L225, L462 | 整个 MBSSID IE 构建 (build_multi_bssid_ie 等) |
| `#ifdef DOT11_SAE_SUPPORT` | L46, L145~152 | SAE 相关 RSNXE IE 构建 |
| `#ifdef UAPSD_SUPPORT` | L225~227 | UAPSD MR IE 填充 |
| `#ifdef DOT11_EHT_BE` | L374~380, L515~519, L620~644, L686~L2451(L2453) | EHT/MLO: ML IE、RNR MLD Param、Per-STA Profile、Reconfig、T2L、AID Bitmap、ML Traffic 等所有 EHT 特性 |
| `#ifdef DOT11_BE_D12` | L703~704, L753~757, L812~817, L903~906, L973~981, L1073~1079 | 802.11be D1.2 规范变体: STA Info Length 字段、Common Info Length |

### 4.3 编译时功能矩阵

```
特性                 DOT11_EHT_BE  DOT11V_MBSSID  DOT11_SAE  CONFIG_6G  MWDS  UAPSD  DOT11_BE_D12
────────────────────────────────────────────────────────────────────────────────────────────────
MLD 组管理              ✔
MLD STA 管理            ✔
ML IE 构建/解析         ✔
MBSSID IE                           ✔
RNR IE (6G)                                              ✔
RNR IE (MLD)            ✔
TWT 转发/分解/聚合       ✔
BA 管理                 ✔
EML Op                 ✔
Critical Update        ✔
Reconfig ML IE         ✔
TID-to-Link IE         ✔
Link Recommendation    ✔
MWDS                                                             ✔
SAE RSNXE                                        ✔
UAPSD WMM IE                                                       ✔
D1.2 规范变体          ✔(D12)                                                ✔
```

---

## 5. 有源码 — 外部调用接口分析

以下标识符在 `bss_mngr_main.c` / `bss_mngr_element.c` 中被调用，但其定义**不在本两个文件中**。它们构成闭源(HAL/FW)边界的完整清单。

### 5.1 HAL 硬件控制接口 (Hc* / arch*)

| 符号 | 使用位置 | 来源推测 |
|------|---------|---------|
| `HcAcquireMldRsc` | main.c L96 | HAL/芯片 MLD 资源配置 |
| `HcReleaseMldRsc` | main.c L115 | HAL/芯片 MLD 资源释放 |
| `HcAcquireMldLinkRsc` | main.c L133 | HAL/芯片 MLD Link 资源配置 |
| `HcReleaseMldLinkRsc` | main.c L151 | HAL/芯片 MLD Link 资源释放 |
| `HcGetBandByWdev` | main.c L1369; element.c L508 | HAL/芯片 Band 查询 |
| `HcChangeSetupLink` | main.c L1153 | HAL/芯片 Setup Link 切换 |
| `hc_get_arch_ops` | main.c L958 | 获取架构操作表 |
| `arch_ops->archUpdateEMLOp` | main.c L963,983 | HAL/芯片 EML 操作更新 |

### 5.2 MAC 表操作

| 符号 | 使用位置 |
|------|---------|
| `MacTableLookup` | main.c L350 |
| `MacTableInsertEntry` | main.c L353 |
| `_MacTableDeleteEntry` | main.c L481 |

### 5.3 MLD Entry 管理

| 符号 | 使用位置 |
|------|---------|
| `mld_entry_ctrl_get` | main.c L403 |
| `get_mld_entry_by_mac` | main.c L412, L1123, L1193, L1220, L2458 |
| `create_mld_entry` | main.c L414, L427 |
| `update_mld_entry` | main.c L416, L429 |
| `update_link_mld_entry` | main.c L418, L432 |
| `free_mld_entry` | main.c L419 |
| `hlist_add_head_rcu` / `hlist_replace_rcu` | main.c L417, L431 |
| `mld_entry_fill_fields` | main.c L975, L1148 |
| `mt_call_rcu` | main.c L419 |
| `mt_rcu_read_lock` / `mt_rcu_read_unlock` | main.c L180, L1122, L1192, L1220, L2457 |

### 5.4 MLME / Frame 发送

| 符号 | 使用位置 |
|------|---------|
| `REPORT_MGMT_FRAME_TO_MLME` (宏) | main.c L743, L819, L854 |
| `MiniportMMRequest` | main.c L1013, L1078 |
| `MlmeAllocateMemory` | main.c L987, L1051 |
| `MlmeFreeMemory` | main.c L592, L1015, L1080 |
| `MakeOutgoingFrame` (宏) | main.c L1007, L1070; element.c L107, L265, L279, L310, L317 |

### 5.5 Beacon 更新

| 符号 | 使用位置 |
|------|---------|
| `UpdateBeaconHandler` | main.c L36, L68, L923 |

### 5.6 BA Session 管理

| 符号 | 使用位置 |
|------|---------|
| `ba_ori_session_start` | main.c L606 |
| `ba_resrc_ori_add` | main.c L621 |
| `ba_resrc_rec_add` | main.c L637 |
| `ba_resrc_ori_del` | main.c L652 |
| `ba_resrc_rec_del` | main.c L670 |
| `ba_send_delba` | main.c L655 |
| `RTMP_ADD_BA_SESSION_TO_ASIC` (宏) | main.c L683 |
| `RTMP_DEL_BA_SESSION_FROM_ASIC` (宏) | main.c L697 |

### 5.7 WLAN Config / Security / Misc

| 符号 | 使用位置 |
|------|---------|
| `wlan_config_set_t2lm_nego_support` | main.c L53 |
| `wlan_config_set_emlsr_mr` | main.c L57~61 |
| `wlan_config_set_trans_to` | main.c L63 |
| `wlan_config_set_eml_omn_en` | main.c L64 |
| `wlan_config_get_ht_edca` | element.c L221 |
| `ap_mld_type_trans` | main.c L94 |
| `APMlmeKickOutSta` | main.c L509 |
| `twt_wait_ack_inform` | main.c L876 |
| `fragment_information_element` | main.c L79 |
| `eht_mlo_query_link_probe_rsp_frame` | main.c L542, L560 |
| `eht_ap_mlo_postprocess_reported_link_probe_rsp` | main.c L569 |
| `MWDSEnable` / `MWDSDisable` | main.c L899, L901 |
| `bcn_bpcc_op_lock_by_bssmngr` / `bcn_bpcc_op_unlock_by_bssmngr` / `bcn_bpcc_op_lock_set_timer_by_bssmngr` / `bcn_bpcc_mld_id_log_sync` | main.c L939~947 |
| `cntl_disconnect_request` | main.c L1276 |
| `IAPP_L2_Update_Frame_Send` | main.c L1155 |
| `get_regulatory_class` | main.c L1330 |
| `get_dev_config_idx` | main.c L1423 |
| `Crcbitbybitfast` | element.c L576 |
| `mbss_11v_group_add` / `mbss_11v_group_remove` | main.c L1375, L1502 |
| `wlan_config_get_rnr_in_probe_rsp` | main.c L1402 |

### 5.8 OS 抽象层

| 符号 | 使用位置 |
|------|---------|
| `RtmpOsGetNetDevWdev` | 多处 |
| `RtmpOsGetNetDevName` | 多处 |
| `NdisMoveMemory` / `NdisZeroMemory` / `NdisEqualMemory` / `NdisCopyMemory` / `NdisGetSystemUpTime` / `NdisMoveMemory` | 多处 |
| `os_alloc_mem` / `os_free_mem` / `os_zero_mem` / `os_move_mem` | 多处 |
| `COPY_MAC_ADDR` / `MAC_ADDR_EQUAL` / `MAC2STR` / `MACSTR` | 多处 |

---

## 6. bmgr_ops 函数表映射 (bss_mngr.h L543~604 ↔ bss_mngr.c L7311~7372)

```
bmgr_ops 成员                    → bss_mngr.c 实现函数
──────────────────────────────────────────────────
bmgr_init                       → bss_mngr_con_init
bmgr_deinit                     → bss_mngr_con_deinit
bmgr_bss_reg                    → bss_mngr_con_dev_reg
bmgr_bss_dereg                  → bss_mngr_con_dev_dereg
bmgr_bss_update                 → bss_mngr_con_dev_update
bmgr_show_info                  → bss_mngr_con_info_show
bmgr_ie_update                  → bss_mngr_con_ie_update
bmgr_sync_bcn_update            → bss_mngr_con_sync_bcn_update
bmgr_mld_get_pad_by_band_idx    → bss_mngr_get_pad_by_band_idx
bmgr_query_mbss_info            → bss_mngr_con_query_mbss_ie
bmgr_query_rnr_info             → bss_mngr_con_query_rnr_ie
bmgr_query_is_repted_ssid       → bss_mngr_con_query_is_repted_ssid
bmgr_query_is_mld_wdev          → bss_mngr_con_query_is_mld_enabled
bmgr_query_is_in_mlo_csa        → bss_mngr_con_query_is_in_mlo_csa
bmgr_update_oob_6g_disc         → bss_mngr_con_update_oob_6g_disc
bmgr_query_netdev_by_band       → bss_mngr_con_query_netdev_by_band
bmgr_mld_group_create           → bss_mngr_con_mld_group_create
bmgr_mld_group_destroy          → bss_mngr_con_mld_group_destroy
bmgr_mld_group_attr_set         → bss_mngr_con_mld_group_attr_set
bmgr_mld_group_add_link         → bss_mngr_con_mld_group_add_link
bmgr_mld_group_del_link         → bss_mngr_con_mld_group_del_link
bmgr_query_mld_info             → bss_mngr_con_query_mld_info
bmgr_query_tid_to_link_info     → bss_mngr_con_query_tid_to_link_map_ie
bmgr_query_multi_link_traffic_ie → bss_mngr_con_query_multi_link_traffic_ie
bmgr_mld_reconfig_ie_op         → bss_mngr_con_mld_reconfig_ie_op
bmgr_mld_query_netdev_by_link   → bss_mngr_con_mld_query_netdev_by_link
bmgr_mld_conn_req               → bss_mngr_con_mld_conn_req
bmgr_mld_conn_act               → bss_mngr_con_mld_conn_act
bmgr_mld_disconn_op             → bss_mngr_con_mld_disconn_op
bmgr_mld_add_sta_profile        → bss_mngr_con_mld_add_sta_profile
bmgr_mld_remove_sta_profile     → bss_mngr_con_mld_remove_sta_profile
bmgr_mld_sync_ml_probe_rsp_...  → bss_mngr_con_sync_ml_probe_rsp_per_sta_profile
bmgr_mld_ba_ori_setup           → bss_mngr_con_mld_ba_ori_setup
bmgr_mld_ba_resrc_ori_add       → bss_mngr_con_mld_ba_resrc_ori_add
bmgr_mld_ba_resrc_rec_add       → bss_mngr_con_mld_ba_resrc_rec_add
bmgr_mld_ba_resrc_ori_del       → bss_mngr_con_mld_ba_resrc_ori_del
bmgr_mld_ba_resrc_rec_del       → bss_mngr_con_mld_ba_resrc_rec_del
bmgr_mld_ba_add_to_asic         → bss_mngr_con_mld_ba_add_to_asic
bmgr_mld_ba_del_from_asic       → bss_mngr_con_mld_ba_del_from_asic
bmgr_mld_forward_action_to_link → bss_mngr_con_mld_twt_action_frm_forward
bmgr_mld_breakdown_action_frame → bss_mngr_con_mld_twt_action_frm_breadown
bmgr_mld_aggregate_action_frame → bss_mngr_con_mld_twt_action_frm_agg
bmgr_mld_twt_wait_ack_inform    → bss_mngr_con_mld_twt_wait_ack_inform
bmgr_mld_mwds_cap_sync          → bss_mngr_con_mwds_cap_sync
bmgr_mld_critical_update_trigger → bss_mngr_con_mld_critical_update
bmgr_mld_critical_update_op_lock → bss_mngr_con_mld_critical_update_op_lock
bmgr_mld_eml_op_update          → bss_mngr_con_mld_eml_op_update
bmgr_mld_bss_linkup             → bss_mngr_con_mld_bss_linkup
bmgr_mld_bss_linkdown           → bss_mngr_con_mld_bss_linkdown
bmgr_mld_bmc_sn_qry             → bss_mngr_con_mld_bmc_sn_qry
bmgr_mld_tx_link_recomm          → bss_mngr_con_mld_tx_link_recomm
bmgr_mld_reconfig_peer_mld      → bss_mngr_con_mld_reconfig_peer_mld
```

---

## 7. 数据流关键路径

### 7.1 STA 关联完整路径

```
MLME(Assoc Req)
  → bss_mngr_mld_conn_req()                [main.c L2089]  → bmgr_ops.bmgr_mld_conn_req()
    → [bss_mngr.c] ML IE 解析、MLD STA 分配
  → bss_mngr_mld_conn_act()                 [main.c L2105]  → bmgr_ops.bmgr_mld_conn_act()
  → bss_mngr_event_conn_act()               [main.c L449]  ← 回调 bmgr_event_ops
    → wdev->wdev_ops->conn_act(wdev, pEntry)
  → bss_mngr_event_add_sta()                [main.c L321]  ← 回调 bmgr_event_ops
    → MacTableInsertEntry()
    → get_mld_entry_by_mac() / create_mld_entry()
    → bss_mngr_fill_peer_mlo_info()
    → bss_mngr_check_last_peer()
      → bss_mngr_peer_integrity_check()
```

### 7.2 Beacon 构建路径

```
bss_mngr_con_ie_update() → [bss_mngr.c]
  ├── bss_mngr_con_ie_update_mbss()   → build_multi_bssid_ie()       [element.c L430]
  │     └── build_non_tx_bssid_sub_ie()                              [element.c L341]
  │           ├── build_non_tx_bssid_cap_ie()
  │           ├── build_non_tx_bssid_idx_ie()
  │           ├── build_multi_link_ie()   [if EHT_BE]                [element.c L892]
  │           ├── build_non_tx_bssid_wmm_cap_ie()
  │           ├── build_non_tx_bssid_rsn_ie()
  │           ├── build_non_tx_bssid_rsnxe_ie()
  │           └── build_non_tx_bssid_non_inherit_ie()
  ├── bss_mngr_con_ie_update_rnr_for_6g()  → build_rnr_ie()          [element.c L464]
  ├── bss_mngr_con_ie_update_rnr_for_mld() → build_rnr_ie()          [element.c L464]
  ├── bss_mngr_con_ie_update_mld()         → build_multi_link_ie()   [element.c L892]
  └── bss_mngr_con_ie_update_tid_to_link_map() → build_tid_to_link_map_ie() [element.c L2116]
```

### 7.3 Critical Update 路径

```
bss_mngr_mld_critical_update_trigger()  [main.c L2532]
  → bmgr_ops.bmgr_mld_critical_update_trigger()
    → [bss_mngr.c] → 设置 BPCC
    → 回调 bmgr_event_ops
      → bss_mngr_event_mld_critical_update_bcn()  [main.c L905]
        → UpdateBeaconHandler()  触发 Beacon 重组织
```

---

## 8. 核心数据结构关系

```
struct bss_manager (bss_mngr.c 全局)
  ├── .mld[BMGR_MAX_MLD_GRP_CNT]  → struct bmgr_mlo_dev
  │     ├── .mld_grp, .mld_addr, .mld_type
  │     ├── .bss_idx_mld[BSS_MNGR_MAX_BAND_NUM]  → BSS 索引
  │     ├── .attr (bmgr_mld_attr: med_sync, eml_caps, mld_caps)
  │     ├── .at2lm_crt_ctl (AT2LM 契约控制)
  │     └── .reconf_ie (Reconfiguration ML IE)
  │
  ├── .entry[BMGR_MAX_BSS_CNT]  → struct bmgr_entry
  │     ├── .entry_info (bmgr_reg_info: dev_type, bssid, ssid, ...)
  │     ├── .mlo_en, .link_id, .mld_ptr
  │     ├── .mbss (MBSSID 缓存)
  │     ├── .rnr, .mld, .mld_cmm, .tid2lnk (IE 缓存)
  │     ├── .ml_probe_rsp_* / .bcn_appl_elem_* (STA Profile 缓存)
  │     └── .csa (CSA 偏移)
  │
  └── .mld_sta[BMGR_MAX_MLD_STA_CNT]  → struct bmgr_mld_sta
        ├── .idx, .aid, .mld_addr
        ├── .mld_grp_idx, .emlsr_sup/en, .eml_caps, .mld_caps
        └── .mld_link[BSS_MNGR_MAX_BAND_NUM]
              ├── .active, .requested
              ├── .assoc_rsp_sta_profile
              └── .priv_ptr
```

---

## 9. 关键观察与结论

### 9.1 架构模式

- **两层事件回调**: `bmgr_ops` (下行) + `bmgr_event_ops` (上行回调)，构成双向调用通道
- **Pure IE Builder**: `bss_mngr_element.c` 是无状态的纯计算模块，不持有全局状态，仅通过参数传入 `bss_mngr_entry` 和 buffer
- **薄封装层**: `bss_mngr_main.c` 中 L1455~2581 的所有 Public API 函数几乎全是单行委托到 `bmgr_ops.*`，仅做 wdev 类型检查和调试打印

### 9.2 条件编译的实质

- `DOT11_EHT_BE` 控制的范围最大，实质上决定了整个 MLD 功能是否可用
- `DOT11V_MBSSID_SUPPORT` + `DOT11_EHT_BE` 联合使用时可构建 MBSSID+ML IE 的复合 IE
- `DOT11_BE_D12` 是 802.11be D1.2 草案的变体，增加了 `STA Info Length` 和 `Common Info Length` 字段（D2.0 及以后移除）
- 在不定义 `DOT11_EHT_BE` 的情况下，`bss_mngr_main.c` 仅剩 ~800 行有效代码(L25~L1289, L1290~L1668)

### 9.3 有源码总结

所有 `Hc*` 前缀、`arch_*` 函数指针、以及 `MacTable*`/`mld_entry*`/`UpdateBeaconHandler`/`MiniportMMRequest` 等函数，属于 **HAL (Hardware Abstraction Layer)** 和 **OS抽象层**。它们在编译时链接到芯片SDK的闭源部分或内核模块的其他编译单元。追溯边界内（本两个文件）所有对外部符号的访问均通过函数调用参数传递上下文(`_RTMP_ADAPTER *ad`、`wifi_dev *wdev`)，无全局变量依赖。
