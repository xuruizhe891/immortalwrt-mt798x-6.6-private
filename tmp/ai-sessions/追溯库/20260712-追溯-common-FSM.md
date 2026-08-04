# common 模块追溯分析报告（FSM/管理帧/信道部分）

**日期**: 2026-07-12  
**文件路径基**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/`

---

## 1. `common/fsm/ap_mgmt_assoc.c`（5189行）— AP侧关联状态机

### 函数总表

| 函数名 | 行号 | 类型 | 说明 |
|--------|------|------|------|
| `IAPP_L2_Update_Frame_Send` | 64 | 非静态（无static，extern可见） | 发送L2更新帧以更新二层交换机的转发表（`#ifdef IAPP_SUPPORT` 保护） |
| `update_associated_mac_entry` | 88 | `static USHORT` | 更新已关联STA的MAC条目能力——HT/VHT/HE/EHT速率、TXBF、WMM、安全设置。核心状态迁移函数 |
| `APBuildAssociation` | 553/556 | 条件编译：`#if defined(HOSTAPD_WPA3_SUPPORT) \|\| defined(HOSTAPD_11R_SUPPORT)` 非静态；否则 `static` | 为STA分配AID，决定最大/当前速率，检查802.11模式兼容性（11n-only/VHT-only/HE-only/BE-only），WPA-RSN有效性校验，PMKID缓存匹配，OWE密钥交换 |
| `PeerDisassocReqSanity` | 921 | `static BOOLEAN` | 检查收到的Disassoc请求帧的合法性，提取DA/Addr2/Sequence/Reason |
| `PeerAssocReqCmmSanity` | 939 | `BOOLEAN`（非static） | 关联请求帧的通用完整性检查——解析SSID、支持速率、HT/VHT/HE/EHT Cap、RSN IE、扩展Cap、FT IE、MBO/OSEN/IGMP/MAP/MWDS等所有vendor IE |
| `rate_is_11b_only` | 1639 | `static BOOLEAN` | 判断STA是否仅支持11b速率 |
| `is_controller_found` | 1658 | `static BOOLEAN` | （`#ifdef CONFIG_MAP_SUPPORT`）检查MAP controller是否已发现 |
| `del_ppe_entry_by_roaming_detected` | 1669 | void（`#ifdef A4_CONN`） | 漫游检测时删除PPE条目 |
| `ap_cmm_peer_assoc_req_action` | 1697 | `static VOID` | **AP关联请求主处理函数**：接收Assoc/Reassoc请求，构建响应帧，包含WSC/FT/MAP/MLO等分支处理。~1500行的超长函数 |

### 条件编译宏清单

```
IAPP_SUPPORT, IGMP_TVM_SUPPORT, TXBF_SUPPORT, DOT1X_SUPPORT, SOFT_ENCRYPT,
SW_CONNECT_SUPPORT, DOT11W_PMF_SUPPORT, DOT11_N_SUPPORT, DOT11N_DRAFT3,
CONFIG_HOTSPOT_R2, QOS_R1, CONFIG_DOT11V_WNM, BW_VENDOR10_CUSTOM_FEATURE,
DOT11_VHT_AC, DOT11_HE_AX, DOT11_EHT_BE, MFB_SUPPORT, MT_MAC,
HOSTAPD_WPA3_SUPPORT, HOSTAPD_11R_SUPPORT, WSC_AP_SUPPORT, WSC_V2_SUPPORT,
DOT11R_FT_SUPPORT, RT_CFG80211_SUPPORT, CONFIG_OWE_SUPPORT, DOT11_SAE_SUPPORT,
GN_MIXMODE_SUPPORT, RATE_PRIOR_SUPPORT, MAP_R3, MTK_MLO_MAP_SUPPORT, MLR_SUPPORT,
LINK_TEST_SUPPORT, MBO_SUPPORT, OCE_SUPPORT, UAPSD_SUPPORT, IGMP_TVM_SUPPORT,
CONFIG_MAP_SUPPORT, MAP_R2, MWDS, WH_EVENT_NOTIFIER, VHT_TXBF_2G_EPIGRAM_IE,
VHT_TXBF_2G_EPIGRAM_IE, TXBF_SUPPORT, QOS_R2, DOT11K_RRM_SUPPORT,
HOSTAPD_OWE_SUPPORT, HOSTAPD_11R_SUPPORT, WAPP_SUPPORT, WARP_512_SUPPORT,
DFS_SLAVE_SUPPORT, MAP_R6, CUSTOMER_VENDOR_IE_SUPPORT
```

### 空函数 / 短桩
- 无明显空函数；所有函数均有实质实现。

### 跨模块引用（extern / 外部符号）
- 文件头部 `extern UCHAR CISCO_OUI[], WPA_OUI[], RSN_OUI[], WME_INFO_ELEM[], WME_PARM_ELEM[], RALINK_OUI[], BROADCOM_OUI[], WPS_OUI[]`
- `#ifdef IGMP_TVM_SUPPORT`: `extern UCHAR IGMP_TVM_OUI[]`
- 全局结构体 `struct _assoc_api_ops ap_assoc_api`（非static，供 sta_mgmt_assoc.c 和 fsm_assoc.c 使用）

---

## 2. `common/fsm/sta_mgmt_assoc.c`（3397行）— STA侧关联状态机

### 函数总表

| 函数名 | 行号 | 类型 | 说明 |
|--------|------|------|------|
| `set_mlme_rsn_ie` | 31 | `static VOID` | 从扫描结果中提取RSN IE并存储到pEntry，供WPA状态机使用 |
| `sta_assoc_timeout` | 119 | `static VOID`（定时器回调） | 关联超时处理——入队 `ASSOC_FSM_ASSOC_TIMEOUT` |
| `sta_reassoc_timeout` | 156 | `static VOID`（定时器回调） | 重新关联超时处理 |
| `sta_disassoc_timeout` | 189 | `static VOID`（定时器回调） | 解除关联超时处理 |
| `sta_link_down_exec` | 211 | `static VOID`（定时器回调） | 链路断开后执行断开连接 |
| `ApCliAssocPostProc` | 233 | `static VOID` | APCLI关联后处理——复制BSS类型、Capability、EDCA参数、检查HT/VHT |
| `sta_assoc_post_proc` | 309 | `VOID`（非static） | STA关联后处理——设置AID、EDCA、速率、HT/VHT、RSN IE、OWE ECDH |
| `sta_block_checker` | 536 | `static BOOLEAN` | 检查WPA阻塞期是否阻止关联 |
| `sta_cert_security_handle` | 554 | `static void` | 认证模式下的安全IE处理（wifi_cert模式下）——WPA2 PSK、SAE/OWE/DPP PMKID缓存、OCV |
| `sta_security_handle` | 940 | `static void` | 非认证模式下的安全IE处理——WPA/WPA2 RSN IE构造、PMF握手 |
| `sta_mlme_assoc_req_action` | 1332 | `static VOID` | STA侧关联请求帧构建和发送——SSID、速率、HT/VHT/HE/EHT IE、WSC、RSN、OWE |
| `sta_mlme_reassoc_req_action` | 1772 | `static VOID` | STA侧重新关联请求帧构建——同关联但增加FT MDIE/RSNIE |
| `MlmeAssocReqSanity` | — | 非本文件 | 关联请求参数检查（在其他文件中声明） |

### 条件编译宏清单

```
DOT11R_FT_SUPPORT, LINUX, DOT11_N_SUPPORT, DOT11_VHT_AC, CONFIG_OWE_SUPPORT,
RT_CFG80211_SUPPORT, APCLI_CFG80211_SUPPORT, SUPP_SAE_SUPPORT, SUPP_OWE_SUPPORT,
MTK_HOSTAPD_SUPPORT, CONFIG_MAP_SUPPORT, MAP_R3, DOT11_SAE_SUPPORT, DPP_SUPPORT,
WSC_STA_SUPPORT, DOT11W_PMF_SUPPORT, APCLI_SUPPORT, MAC_REPEATER_SUPPORT,
DOT11K_RRM_SUPPORT, MBO_SUPPORT, WSC_INCLUDED, WSC_V2_SUPPORT, WEPAUTO_OPEN_FIRST,
WIFI_REGION32_HIDDEN_SSID_SUPPORT, CONFIG_SUPPORT_FALCON_SR, CFG80211_BYPASS,
APCLI_CONNECTION_TRIAL, APCLI_AUTO_CONNECT_SUPPORT, APCLI_AUTO_BW_TMP,
BT_APCLI_SUPPORT, OWE_INFO, EXT_BUILD_CHANNEL_LIST, DMADJ_SUPPORT
```

### 空函数 / 短桩
- `DECLARE_TIMER_FUNCTION` / `BUILD_TIMER_FUNCTION` 宏展开为定时器注册代码，非空。

### 跨模块引用
- `struct _assoc_api_ops sta_assoc_api`（全局，非static）
- `extern`：`CISCO_OUI, WPA_OUI, RSN_OUI, WME_INFO_ELEM, WME_PARM_ELEM, RALINK_OUI, BROADCOM_OUI, WPS_OUI`（同ap_mgmt_assoc.c）

---

## 3. `common/fsm/sta_mgmt_cntl.c`（4291行）— STA侧管理帧控制

### 函数总表

| 函数名 | 行号 | 类型 | 说明 |
|--------|------|------|------|
| `join_iterate_by_cfg` | 111 | `static VOID` | 根据配置迭代尝试连接——发送Probe Req、处理隐藏SSID和OWE |
| `sta_cntl_disconnect_proc` | 241 | `static VOID` | 控制层断开连接处理（函数声明在244） |
| `sta_cntl_priv_disconnect` | 244 | `static VOID` | 内部断开连接辅助函数 |
| `sta_sync_ext_ch` | 267 | `static VOID` | 同步扩展信道（HT40/6G 320M场景） |
| `sta_sync_channel` | 307 | `static BOOLEAN` | 同步信道切换——获取信道操作权、发送deauth、设置prim_ch |
| `sta_cntl_connect_by_cfg` | 347 | `static VOID` | 根据配置发起连接——BSS查找、信道同步、WSC处理、6G主信道适配 |
| `sta_cntl_connect_by_ssid` | 569 | `static VOID` | 根据SSID发起连接——扫描表匹配、漫游判断、配置变化处理 |
| `sta_cntl_connect_by_bssid` | 776 | `static VOID` | 根据BSSID发起连接——安全模式匹配、直接JOIN或触发扫描 |
| `sta_cntl_connect_roaming_proc` | 1010 | `static VOID`（`#ifndef RT_CFG80211_SUPPORT`） | 漫游处理——FT over DS或正常BSS迭代 |
| `sta_cntl_connect_proc` | 1073 | `static VOID` | 连接分发器（根据conn_type分发） |
| `sta_cntl_disconnect_proc` | 1111 | `static VOID` | 断开分发器（DEAUTH/DISASSOC） |
| `sta_cntl_join_conf` | 1151 | `static VOID` | JOIN结果处理——成功则触发认证，失败则重试 |
| `sta_cntl_auth_conf` | 1386 | `static VOID` | 认证结果处理——成功则触发关联，失败则尝试其他模式 |
| `sta_cntl_auth2_conf` | 1527 | `static VOID` | 第二次认证结果处理（共享密钥+开放系统回退） |
| `sta_cntl_assoc_conf` | 1610 | `static VOID` | 关联结果处理——成功→LinkUp，失败→OWE组重试/BSS迭代 |
| `sta_cntl_reassoc_conf` | 1696 | `static VOID` | 重新关联结果处理 |
| `sta_cntl_deauth_conf` | 1763 | `static VOID` | 解除认证结果处理 |
| `sta_cntl_disassoc_conf` | 1837 | `static VOID` | 解除关联结果处理 |
| `sta_cntl_scan` | 1914 | `static BOOLEAN` | 扫描处理——记录当前BSS、入队SCAN_REQ |
| `sta_cntl_reset_all_fsm` | 1992 | `static VOID` | 重置所有FSM状态 |

### 条件编译宏清单

```
DOT11R_FT_SUPPORT, WSC_AP_SUPPORT, DOT11W_PMF_SUPPORT, APCLI_AUTO_CONNECT_SUPPORT,
CONFIG_OWE_SUPPORT, FOLLOW_HIDDEN_SSID_FEATURE, APCLI_CFG80211_SUPPORT,
MT_DFS_SUPPORT, WSC_STA_SUPPORT, CONFIG_MAP_SUPPORT, CONFIG_ATE, WSC_LED_SUPPORT,
GREENAP_SUPPORT, MAC_REPEATER_SUPPORT, DOT11_SAE_SUPPORT, SUPP_SAE_SUPPORT,
RT_CFG80211_SUPPORT, DOT11_EHT_BE, CFG80211_BYPASS, WEPAUTO_OPEN_FIRST,
DOT1X_SUPPORT, RADIUS_ACCOUNTING_SUPPORT, OCE_FILS_SUPPORT
```

### 空函数 / 短桩
- `JoinParmFill`, `StartParmFill`, `AuthParmFill` 只声明（98-109行），具体实现在其他文件。

### 跨模块引用
- `struct _cntl_api_ops sta_cntl_api_ops`（全局，非static）
- `CipherSuiteWpaNoneTkip[]`, `CipherSuiteWpaNoneAes[]` —— WPA-None的静态数据

---

## 4. `common/fsm/fsm_sync.c`（2940行）— FSM同步

### 函数总表

| 函数名 | 行号 | 类型 | 说明 |
|--------|------|------|------|
| `sync_fsm_state_transition` | 48 | `static inline BOOLEAN` | SYNC FSM状态迁移（带日志） |
| `sync_fsm_enqueue_req` | 75 | `static VOID` | 将扫描请求注册到ScanCtrl |
| `sync_fsm_scan_timeout` | 97 | `static VOID`（定时器） | 扫描超时处理 |
| `sync_fsm_join_timeout` | 130 | `static VOID`（定时器） | JOIN超时处理 |
| `sta_enqueue_join_probe_request` | 162 | `static BOOLEAN`（`#ifdef CONFIG_STA_SUPPORT`） | STA的JOIN Probe Request构建/发送 |
| `sync_fsm_error_handle` | 408 | `static BOOLEAN` | 错误状态处理——JOIN/SCAN失败回调 |
| `sync_fsm_msg_checker` | 434 | `static BOOLEAN` | 消息检查——wdev有效性、丢弃判断 |
| `sync_fsm_msg_invalid_state` | 471 | `static VOID` | 无效状态消息处理 |
| `con_wps_scan_done_handler` | 495 | `static USHORT`（`#ifdef CON_WPS`） | WPS PBC扫描完成处理 |
| `sync_fsm_wsc_scan_comp_check_action` | 809 | `static VOID` | WPS扫描完成检查动作 |
| `sync_fsm_scan_complete_action` | 824 | `static VOID` | 扫描完成动作——通知cntl |
| `sync_fsm_join_req_action` | 864 | `static VOID` | JOIN请求处理——信道选择、SAE/FT/OWE准备、6G探测 |
| `sync_fsm_join_timeout_action` | 1141 | `static VOID` | JOIN超时处理——接收响应判断、下次迭代 |
| `sync_fsm_scan_timeout_action` | 1237 | `static VOID` | 扫描超时处理——信道切换、off-channel扫描统计 |
| `sync_fsm_scan_req_action` | 1434 | `static VOID` | 扫描请求处理——信道列表构建、6G PSC扫描、beacon暂停 |
| `RTMPV10AvgRssi` | 1651 | `INT`（`#ifdef VENDOR10_CUSTOM_RSSI_FEATURE`） | RSSI平均值计算 |
| `Vendor10RssiUpdate` | 1686 | `VOID`（`#ifdef VENDOR10_CUSTOM_RSSI_FEATURE`） | Vendor特定RSSI更新 |
| `sync_fsm_peer_response_scan_action` | 1739 | `VOID` | 扫描期间收到Beacon/ProbeResp的处理——BSS表更新、hidden SSID探测 |

### 条件编译宏清单

```
CONFIG_STA_SUPPORT, TXBF_SUPPORT, VHT_TXBF_SUPPORT, DOT11V_MBSSID_SUPPORT,
CONFIG_MAP_SUPPORT, SUPP_SAE_SUPPORT, SUPP_OWE_SUPPORT, DOT11_N_SUPPORT,
DOT11_VHT_AC, MBO_SUPPORT, DOT11_HE_AX, DOT11_EHT_BE, WH_EVENT_NOTIFIER,
CON_WPS, MULTI_INF_SUPPORT, WSC_INCLUDED, WSC_LED_SUPPORT, EXT_BUILD_CHANNEL_LIST,
DOT11_SAE_SUPPORT, CFG_SUPPORT_FALCON_SR, APCLI_CONNECTION_TRIAL,
APCLI_CFG80211_SUPPORT, CONFIG_6G_SUPPORT, OFFCHANNEL_SCAN_FEATURE,
WIFI_UNIFIED_COMMAND, CONFIG_AP_SUPPORT, VENDOR10_CUSTOM_RSSI_FEATURE,
WIFI_REGION32_HIDDEN_SSID_SUPPORT, DOT11N_DRAFT3, IDS_SUPPORT, FTM_SUPPORT
```

### 空函数 / 短桩
- `sync_fsm_msg_invalid_state` — 实际非空，但有错误日志记录功能。

### 跨模块引用
- `const CHAR *SYNC_FSM_STATE_STR[]` 和 `const CHAR *SYNC_FSM_MSG_STR[]`（全局符号，用于调试日志）

---

## 5. `common/fsm/fsm_assoc.c`（3319行）— 关联FSM通用层

### 函数总表

| 函数名 | 行号 | 类型 | 说明 |
|--------|------|------|------|
| `mlo_ft_set_entry` | 44 | `int`（`#if defined(DOT11_EHT_BE) && defined(RT_CFG80211_SUPPORT) && defined(DOT11R_FT_SUPPORT)`） | MLO FT条目设置 |
| `mtk_cfg80211_event_bss_ml_sta_profile_info` | 80 | `int` | cfg80211事件上报ML STA profile信息 |
| `get_bss_entry_by_netdev` | 108 | `static struct bmgr_entry *` | 根据net_device查找bss_mngr条目 |
| `get_ap_per_sta_profile_info` | 123 | `static u8 *` | 获取AP每STA profile子元素 |
| `assoc_fsm_mlme_assoc_req_action` | 277 | `static VOID` | 通用关联请求入口——通过 `assoc_api` 分发 |
| `assoc_fsm_mlme_reassoc_req_action` | 326 | `static VOID` | 通用重新关联请求入口 |
| `assoc_fsm_mlme_disassoc_req_action` | 366 | `static VOID` | 通用解除关联请求入口 |
| `assoc_fsm_peer_assoc_rsp_action` | 404 | `static VOID` | 收到关联响应处理（分发） |
| `assoc_fsm_peer_reassoc_rsp_action` | 448 | `static VOID` | 收到重新关联响应处理 |
| `assoc_fsm_peer_disassoc_action` | 487 | `static VOID` | 收到解除关联帧处理 |
| `assoc_fsm_mlme_assoc_req_timeout_action` | 523 | `static VOID` | 关联超时分发 |
| `assoc_fsm_mlme_reassoc_req_timeout_action` | 557 | `static VOID` | 重新关联超时分发 |
| `assoc_fsm_mlme_disassoc_req_timeout_action` | 591 | `static VOID` | 解除关联超时分发 |
| `assoc_fsm_peer_assoc_req_action` | 616 | `static VOID` | 收到关联请求处理（分发） |
| `assoc_fsm_peer_reassoc_req_action` | 648 | `static VOID` | 收到重新关联请求处理 |
| `assoc_fsm_go_to_driver_handle` | 681 | `static BOOLEAN`（`#ifdef RT_CFG80211_SUPPORT`） | 判断是否直接由驱动处理关联（非OWE/DPP） |
| `assoc_fsm_hostapd_assoc_req_handler` | 718 | `static VOID` | hostapd模式下的关联请求处理——MLO连接、WPS Band Steering、安全检查、ACL |
| `assoc_fsm_hostapd_reassoc_req_handler` | 1156 | `static VOID` | hostapd模式下的重新关联请求处理——同关联但包含FT/OWE |
| `assoc_fsm_hostapd_assoc_resp_handler` | 1684 | `VOID`（非static） | hostapd模式下的关联响应处理——提取FT/OWE IE、更新MAC表 |

### 条件编译宏清单

```
DOT11R_FT_SUPPORT, RT_CFG80211_SUPPORT, GREENAP_SUPPORT, DOT11_EHT_BE,
VOW_SUPPORT, WSC_AP_SUPPORT, WSC_V2_SUPPORT, CONFIG_HOTSPOT_R2, TXBF_SUPPORT,
VHT_TXBF_SUPPORT, MBO_SUPPORT, OCE_SUPPORT, UAPSD_SUPPORT, CUSTOMER_VENDOR_IE_SUPPORT,
DOT1X_SUPPORT, RADIUS_ACCOUNTING_SUPPORT, DOT11_EHT_BE, HOSTAPD_OWE_SUPPORT,
HOSTAPD_11R_SUPPORT, WAPP_SUPPORT, BAND_STEERING, WSC_INCLUDED, GN_MIXMODE_SUPPORT,
MAC_REPEATER_SUPPORT, DOT11_SAE_SUPPORT, WIFI_TWT_SUPPORT, CFG_RSNO_SUPPORT,
DOT11W_PMF_SUPPORT, MFB_SUPPORT, DOT11_N_SUPPORT, DOT11_VHT_AC, DOT11_HE_AX,
DOT11K_RRM_SUPPORT, QUIET_SUPPORT, OCE_FILS_SUPPORT, APPLE_11K_IOT, MLR_SUPPORT,
DFS_SLAVE_SUPPORT, PRE_CFG_SUPPORT, RACTRL_FW_OFFLOAD_SUPPORT, IGMP_SNOOP_SUPPORT
```

### 空函数 / 短桩
- 多个 `assoc_fsm_*_action` 函数本质上是分发器，通过 `assoc_api` 函数指针调用具体实现。

### 跨模块引用
- `const CHAR *ASSOC_FSM_STATE_STR[]` 和 `const CHAR *ASSOC_FSM_MSG_STR[]`（全局符号）

---

## 6. `common/mgmt/mgmt_entrytb.c`（4355行）— 管理帧entry表

### 函数总表

| 函数名 | 行号 | 类型 | 说明 |
|--------|------|------|------|
| `aid_is_assigned` | 32 | `static BOOLEAN` | 检查AID是否已分配 |
| `aid_set` | 43 | `static void` | 设置AID在位图 |
| `aid_clear` | 53 | `static void` | 清除AID在位图 |
| `aid_dump` | 62 | `static void` | 打印AID位图 |
| `TRTableEntryDump` | 87 | `VOID` | 打印TR条目详细信息（调试用） |
| `TRTableResetEntry` | 172 | `VOID` | 重置TR条目 |
| `TRTableInsertEntry` | 219 | `VOID` | 插入TR条目 |
| `TRTableInsertMcastEntry` | 273 | `VOID` | 插入多播TR条目 |
| `MgmtTableSetMcastEntry` | 344 | `VOID` | 设置管理帧多播条目 |
| `MacTableSetEntryPhyCfg` | 382 | `VOID` | 设置MAC条目的物理层配置 |
| `MacTableSetEntryRaCap` | 402 | `VOID` | 设置MAC条目的Ralink/MediaTek/Broadcom能力 |
| `MacTableEntryCheck2GVHT` | 455 | `VOID`（`#ifdef DOT11_VHT_AC`） | 检查2G上的VHT能力 |
| `MacTableLookupForTx` | 480 | `MAC_TABLE_ENTRY *` | 发送时查找MAC条目（支持MLO回退） |
| `MacTableLookup` | 534 | `MAC_TABLE_ENTRY *` | 基本MAC地址查找 |
| `MacTableLookup2` | 563 | `MAC_TABLE_ENTRY *` | 带wdev过滤的MAC地址查找 |
| `is_ht_supported` | 612 | `static BOOLEAN`（`#ifdef CONFIG_STA_SUPPORT`） | 检查HT是否支持 |
| `StaUpdateMacTableEntry` | 635 | `BOOLEAN`（`#ifdef CONFIG_STA_SUPPORT`） | 更新STA侧MAC条目 |
| `MacTableResetEntry` | 881 | `INT` | 重置MAC条目（清除密钥、BA session） |
| `vow_set_bss_group` | 931 | `void` | 设置VOW BSS组 |
| `MacTableInsertEntry` | 967 | `MAC_TABLE_ENTRY *` | 插入MAC条目——STA/AP/ADHOC/REPEATER/WDS/CLIENT等各类entry |
| `MacTableDelEntryFromHash` | 1412 | `INT32` | 从哈希表删除MAC条目（含MLO支持） |
| `mac_entry_disconn_act` | 1493 | `static VOID` | MAC条目断开连接动作 |
| `MacTableDeleteEntry` | 1552 | `uint8_t` | 删除MAC条目主入口 |
| `_MacTableDeleteEntry` | 1637 | `uint8_t` | 删除MAC条目实际实现 |

### 条件编译宏清单

```
VOW_SUPPORT, DOT11_EHT_BE, SW_CONNECT_SUPPORT, MT_MAC, DOT11_VHT_AC,
G_BAND_256QAM, CONFIG_STA_SUPPORT, TXBF_SUPPORT, VHT_TXBF_SUPPORT,
DOT11_HE_AX, DOT11_HE_AX_6G, HTC_DECRYPT_IOT, RT_CFG80211_SUPPORT,
DOT1X_SUPPORT, RADIUS_ACCOUNTING_SUPPORT, QOS_R1, MSCS_PROPRIETARY,
DOT11W_PMF_SUPPORT, CONFIG_LINUX_CRYPTO, LINK_TEST_SUPPORT, PRE_CFG_SUPPORT,
CUSTOMISED_MGMT_TRANS_SUPPORT, CONFIG_FAST_NAT_SUPPORT, CONFIG_AP_SUPPORT,
APCLI_SUPPORT, MAC_REPEATER_SUPPORT, WDS_SUPPORT, UAPSD_SUPPORT, AIR_MONITOR,
CONFIG_ATE, WSC_AP_SUPPORT, MTFWD, BAND_STEERING, CONFIG_DOT11V_WNM,
CONFIG_PROXY_ARP, CONFIG_HOTSPOT_R2, DABS_QOS, IGMP_SNOOP_SUPPORT,
CCN67_BS_SUPPORT, WH_EVENT_NOTIFIER, ROAMING_ENHANCE_SUPPORT,
RACTRL_FW_OFFLOAD_SUPPORT, GREENAP_SUPPORT, MT_DFS_SUPPORT
```

### 空函数 / 短桩
- 无明显的空函数。

### 跨模块引用
- 该文件被STA和AP两侧广泛引用；`MacTableLookup`, `MacTableInsertEntry`, `MacTableDeleteEntry` 等是关键公共接口。

---

## 7. `common/bcn.c`（4306行）— Beacon帧构建

### 函数总表

| 函数名 | 行号 | 类型 | 说明 |
|--------|------|------|------|
| `BeaconTransmitRequired` | 123 | `BOOLEAN` | 检查是否需要发送Beacon |
| `bcn_buf_init` | 181 | `INT` | 初始化Beacon缓冲区 |
| `bcn_buf_deinit` | 222 | `INT` | 反初始化Beacon缓冲区 |
| `MakeBeacon` | 264 | `UINT16` | **核心函数**：构建Beacon帧——头部+IE+尾部，设置TXWI |
| `ComposeWPSIE` | 411 | `VOID` | 添加WPS IE到Beacon |
| `MakeErpIE` | 463 | `VOID` | 添加ERP IE |
| `MakeChSwitchAnnounceIEandExtend` | 493 | `VOID`（`#if defined(A_BAND_SUPPORT) && defined(CONFIG_AP_SUPPORT)`） | 添加信道切换宣告IE + 扩展信道切换 |
| `MakeHTIe` | 756 | `VOID` | 添加HT Cap/Info IE |
| `MakeHotSpotIE` | 854 | `VOID`（`#ifdef CONFIG_HOTSPOT`） | 添加HotSpot 2.0 IE |
| `MakeCountryIe` | 879 | `VOID` | 添加国家IE（含6G信道信息） |
| `MakeChReportIe` | 1020 | `VOID` | 添加信道报告IE |
| `MakeExtSuppRateIe` | 1062 | `VOID` | 添加扩展支持速率IE |
| `MakeTransIe` | 1071 | `VOID`（`#ifdef HOSTAPD_OWE_SUPPORT`） | 添加过渡IE（OWE） |
| `MakePwrConstraintIe` | 1087 | `VOID` | 添加功率约束IE + TPC Report + TPE |
| `ComposeBcnPktTail` | 1181 | `VOID` | **核心函数**：构建Beacon尾部——国家、CSA、RRM、HT/VHT/HE/EHT、MLO、vendor等所有后续IE |
| `updateBeaconRoutineCase` | 1462 | `VOID` | Beacon定期更新处理——20/40MHz共存、DTIM、QBSS负载 |
| `UpdateBeaconHandler` | 1556 | `VOID` | Beacon更新入口——初始化/使能/禁用/内容变更/CSA |
| `_bcn_bpcc_get_value_by_key` | 1712 | `static BOOLEAN` | BPCC参数解析辅助 |
| `_bcn_bpcc_info_dump` | 1768 | `static VOID` | BPCC调试信息打印 |
| `_bcn_bpcc_available_tx_wdev` | 1896 | `static struct wifi_dev *` | 获取可用的BPCC传输wdev |
| `bcn_bpcc_mld_id_log_sync` | 1925 | `VOID` | BPCC MLD ID日志同步 |
| `_bcn_bpcc_mld_log` | 1942 | `static INT` | BPCC MLD日志设置 |
| `bcn_bpcc_dbg` | 1967 | `INT` | BPCC调试命令处理 |

### 条件编译宏清单

```
CONFIG_AP_SUPPORT, WDS_SUPPORT, DOT11K_RRM_SUPPORT, QUIET_SUPPORT,
CONFIG_ATE, BCN_V2_SUPPORT, MT_MAC, RT_CFG80211_SUPPORT, CFG_BIG_ENDIAN,
IGMP_TVM_SUPPORT, A_BAND_SUPPORT, GN_MIXMODE_SUPPORT, OCE_SUPPORT,
CONFIG_RA_PHY_RATE_SUPPORT, CONFIG_6G_SUPPORT, CONFIG_6G_AFC_SUPPORT,
WIFI_DIAG, DISABLE_HOSTAPD_BEACON, WSC_AP_SUPPORT, DOT1X_SUPPORT,
DOT11_N_SUPPORT, DOT11N_DRAFT3, ZERO_PKT_LOSS_SUPPORT, DOT11_VHT_AC,
DOT11_HE_AX, DOT11_EHT_BE, CONFIG_HOTSPOT, CONFIG_DOT11U_INTERWORKING,
MBO_SUPPORT, OCE_SUPPORT, QOS_R2, HOSTAPD_OWE_SUPPORT, CUSTOMER_VENDOR_IE_SUPPORT,
OCE_FILS_SUPPORT, CFG_RSNO_SUPPORT, MLR_SUPPORT, BCN_PROTECTION_SUPPORT,
MBSS_DTIM_SUPPORT, AP_QLOAD_SUPPORT, DFS_SLAVE_SUPPORT, CONVERTER_MODE_SWITCH_SUPPORT,
DOT11V_MBSSID_SUPPORT, CONFIG_MAP_SUPPORT, WAPP_SUPPORT, DPP_R2_SUPPORT,
VOW_SUPPORT
```

### 空函数 / 短桩
- 无明显的空函数；所有函数均有实质实现。

### 跨模块引用
- `PowerConstraintIE[3]` —— 全局数组，被外部引用
- 大量外部符号来自 `rt_config.h` 及子模块

---

## 跨模块引用关系总结

### 导出的全局符号（各文件提供）

| 文件 | 全局符号 |
|------|----------|
| `ap_mgmt_assoc.c` | `ap_assoc_api`（`struct _assoc_api_ops`） |
| `sta_mgmt_assoc.c` | `sta_assoc_api`（`struct _assoc_api_ops`） |
| `sta_mgmt_cntl.c` | `sta_cntl_api_ops`（`struct _cntl_api_ops`） |
| `fsm_sync.c` | `SYNC_FSM_STATE_STR[]`, `SYNC_FSM_MSG_STR[]` |
| `fsm_assoc.c` | `ASSOC_FSM_STATE_STR[]`, `ASSOC_FSM_MSG_STR[]` |
| `bcn.c` | `PowerConstraintIE[]` |

### 函数指针分发机制

`fsm_assoc.c` 作为通用关联FSM层，所有 `assoc_fsm_*_action` 函数均为 **分发器**，通过 `wdev->assoc_api`（即 `ap_assoc_api` 或 `sta_assoc_api`）调用各自的具体实现。类似地，`sta_mgmt_cntl.c` 使用 `sta_cntl_api_ops` 分发控制层操作。

这种设计实现了一个"策略模式"——AP和STA侧共享通用FSM框架，通过函数指针表注入具体实现。

### 主要调用链（关联流程）

```
AP侧关联请求处理链：
fsm_assoc.c: assoc_fsm_peer_assoc_req_action()
  → ap_assoc_api->peer_assoc_req_action (ap_mgmt_assoc.c: ap_cmm_peer_assoc_req_action())
    → PeerAssocReqCmmSanity()          ← IE解析
    → APBuildAssociation()             ← AID分配、安全校验
    → update_associated_mac_entry()    ← MAC表更新

STA侧关联请求处理链：
fsm_assoc.c: assoc_fsm_mlme_assoc_req_action()
  → sta_assoc_api->mlme_assoc_req_action (sta_mgmt_assoc.c: sta_mlme_assoc_req_action())
    → sta_cert_security_handle() / sta_security_handle()
    → 构建并发送AssocReq帧
    → 启动关联定时器

控制层连接链：
sta_mgmt_cntl.c: sta_cntl_connect_by_ssid()
  → BssTableSsidSort()
  → sta_cntl_priv_disconnect()         ← 先断开已有连接
  → IterateOnBssTab()                  ← 遍历候选BSS
  → sta_cntl_join_conf()               ← JOIN完成回调
    → AUTH_FSM → ASSOC_FSM
```

### 定时器函数分布

| 文件 | 定时器使用 |
|------|-----------|
| `sta_mgmt_assoc.c` | `sta_assoc_timeout`, `sta_reassoc_timeout`, `sta_disassoc_timeout`, `sta_link_down_exec` |
| `fsm_sync.c` | `sync_fsm_scan_timeout`, `sync_fsm_join_timeout` |
| `bcn.c` | `_bcn_bpcc_op_lock_to`, `_bcn_bpcc_trigger` |
| `mgmt_entrytb.c` | 内部使用 `StartFor4WayTimer`, `SAQueryTimer` 等安全定时器 |
