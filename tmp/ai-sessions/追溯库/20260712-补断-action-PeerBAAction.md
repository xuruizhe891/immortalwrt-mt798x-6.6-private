# PeerBAAction 追溯最终报告

## 入口
`action.c:514` — `PeerBAAction(RTMP_ADAPTER *pAd, MLME_QUEUE_ELEM *Elem)`

## 已读文件清单

| 文件 | 路径 | 总行数 | 已读范围 |
|---|---|---|---|
| action.c | `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/action.c` | 2021 | 全文 |
| ba_action.c | `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/ba_action.c` | 3938 | 全文 |
| cmm_sanity.c | `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_sanity.c` | 2718 | BA sanity 函数全文 |
| action.h | `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/action.h` | 132 | 全文 |
| rtmp.h (片段) | `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h` | 13505 | RETURN_IF_PAD_NULL 宏定义引用 |

---

## 1. 调用链总条数：12 条

### 第1链 — PeerBAAction 状态机注册
```
[action.c:62] ActionStateMachineInit
  → [action.c:72] StateMachineSetAction(..., MT2_PEER_BA_CATE, PeerBAAction)
    条件编译: #ifdef DOT11_N_SUPPORT
```
边界：`StateMachineSetAction` 是通用状态机注册函数，返回值 void。

### 第2链 — PeerBAAction 主分发器
```
[action.c:514] PeerBAAction
  → HTC bypass: [action.c:521-525] NdisMoveMemory (Frame->Hdr.FC.Order ? 4 : 0)
  → switch on Action = Elem->Msg[LENGTH_802_11 + 1]:
    - case ADDBA_REQ  → [action.c:531]  peer_addba_req_action
    - case ADDBA_RESP → [action.c:535]  peer_addba_rsp_action
    - case DELBA      → [action.c:539]  peer_delba_action
    - default         → 静默丢弃，无日志
```
边界：`Elem->MsgLen` 在 HTC bypass 后未同步更新。

### 第3链 — peer_addba_req_action (ba_action.c:2740)
```
RETURN_IF_PAD_NULL → VALID_UCAST_ENTRY_WCID → entry_get
  → [DOT11W_PMF] PMF/PortSecured 检查
  → [SW_CONNECT_SUPPORT] SW STA 拒绝BA
  → PeerAddBAReqActionSanity (cmm_sanity.c:183)
      → MsgLen 检查, 字节序转换, BAPolicy检查, TID范围检查
  → ba_decline / IS_HT_STA 检查
  → wlan_config_get_ba_rx_wsize → cal_rec_ba_wsize (ba_action.c:1661)
      → wlan_config_get_ba_rx_wsize → min(phy_mode限制, peer_wsize)
  → ba_resrc_rec_add (ba_action.c:2200)
      → ba_alloc_rec_entry → chip_do_extra_action → RTMP_ADD_BA_SESSION_TO_ASIC
  → mlme_send_addba_resp (action.c:318)
      → MlmeAllocateMemory → MiniportMMRequest → MlmeFreeMemory
```

### 第4链 — peer_addba_rsp_action (ba_action.c:2906)
```
VALID_UCAST_ENTRY_WCID → entry_get
  → [DOT11_EHT_MLO] mld_entry → ba_info 重定向
  → PeerAddBARspActionSanity (cmm_sanity.c:234)
      → parse_addba_option_element → 字节序转换 → TID/BAPolicy/BufSize检查
  → switch on StatusCode:
    - MLME_SUCCESS:
        → wlan_config_get_ba_tx_wsize → cal_ori_ba_wsize (ba_action.c:1609)
        → ba_resrc_ori_add (ba_action.c:1914)
            → ba_alloc_ori_entry → RTMP_ADD_BA_SESSION_TO_ASIC
        → SendRefreshBAR (action.c:1639)
            → MlmeAllocateMemory → BarHeaderInit → MiniportMMRequest
    - MLME_REQUEST_DECLINED:
        → ba_info->DeclineBitmap置位, fallthrough
    - default:
        → ba_ori_session_tear_down (ba_action.c:2611)
```

### 第5链 — peer_delba_action (ba_action.c:2992)
```
PeerDelBAActionSanity (cmm_sanity.c:331)
  → MsgLen检查, WCID检查, 字节序转换
→ pDelFrame->DelbaParm.Initiator:
  - ORIGINATOR → ba_rec_session_tear_down (ba_action.c:2656)
  - RECIPIENT  → ba_ori_session_tear_down (ba_action.c:2611)
```

### 第6链 — ba_ori_session_tear_down (ba_action.c:2611)
```
VALID_UCAST_ENTRY_WCID
→ ba_resrc_ori_del (ba_action.c:2028)
    → RTMP_DEL_BA_SESSION_FROM_ASIC → ba_free_ori_entry → 更新计数
→ [WF_RESET_SUPPORT] 检查复位状态
→ [bPassive==FALSE]:
    os_alloc_mem → MlmeDELBAAction (action.c:262) → os_free_mem
```

### 第7链 — ba_rec_session_tear_down (ba_action.c:2656)
```
VALID_UCAST_ENTRY_WCID
→ ba_resrc_rec_del (ba_action.c:2485)
    → RTMP_DEL_BA_SESSION_FROM_ASIC → chip_do_extra_action → ba_free_rec_entry → ba_refresh_reordering_mpdus
→ [WF_RESET_SUPPORT] 检查复位状态
→ [bPassive==FALSE]:
    os_alloc_mem → MlmeDELBAAction (action.c:262) → os_free_mem
```

### 第8链 — MlmeADDBAAction (action.c:143) — 状态机入口，由 `MT2_MLME_ADD_BA_CATE` 触发
```
MlmeAddBAReqSanity → entry_get → tr_entry_get
→ MlmeAllocateMemory → ActHeaderInit
→ [DOT11W_PMF] PMF PortSecured检查
→ chip_do_extra_action (CHIP_EXTRA_ACTION_ADDBA_SSN) → chip_get_tid_sn
→ [UNALIGNMENT_SUPPORT] 字节序转换
→ MakeOutgoingFrame → [DOT11_EHT_BE] 扩展IE
→ MiniportMMRequest → MlmeFreeMemory
```

### 第9链 — MlmeDELBAAction (action.c:262) — 状态机入口，由 `MT2_MLME_ORI_DELBA_CATE` / `MT2_MLME_REC_DELBA_CATE` 触发
```
MlmeDelBAReqSanity → entry_get
→ MlmeAllocateMemory → ActHeaderInit
→ MakeOutgoingFrame → MiniportMMRequest → MlmeFreeMemory
```

### 第10链 — SendRefreshBAR (action.c:1639) — peer_addba_rsp_action MLME_SUCCESS分支调用
```
MlmeAllocateMemory → BarHeaderInit → MakeOutgoingFrame → MiniportMMRequest → MlmeFreeMemory
→ tr_cnt->ba_tx_bar_cnt++
```

### 第11链 — bar_process (ba_action.c:3068) — BAR帧接收处理（数据路径，非管理路径）
```
RTMP_TEST_FLAG(IN_PROGRESS|NIC_NOT_EXIST) → 长度检查 → VALID_UCAST_ENTRY_WCID
→ [DOT11_EHT_MLO] mld_entry重定向
→ amsdu_sanity → ba_indicate_reordering_mpdus_le_seq → ba_indicate_reordering_mpdus_in_order
```

### 第12链 — act_fsm_state_transition (action.c:127) — 状态机状态转换
```
ad->Mlme.ActMachine.CurrState = NextState (纯状态更新，日志记录)
```

---

## 2. 涉及文件清单

| 文件路径 | 角色 |
|---|---|
| `src/mt_wifi/common/action.c` | PeerBAAction定义 + 状态机初始化 + MlmeADDBAAction/DELBAAction + SendRefreshBAR + Helper函数 |
| `src/mt_wifi/common/ba_action.c` | peer_addba_req/rsp/del_action + 资源管理 + BA会话管理 + 排序模块 |
| `src/mt_wifi/common/cmm_sanity.c` | PeerAddBAReqActionSanity + PeerAddBARspActionSanity + PeerDelBAActionSanity + MlmeAddBAReqSanity + MlmeDelBAReqSanity |
| `src/mt_wifi/include/action.h` | Action相关函数声明 |
| `src/mt_wifi/include/rtmp.h` | RETURN_IF_PAD_NULL 宏定义 |

---

## 3. 有条件声明无定义的函数名

以下函数在 action.h 中条件声明，但在已追溯的代码范围内**未发现定义**（可能在其他模块中实现，或由外部闭源提供）：

| 函数名 | action.h 行号 | 守卫宏 | 状态说明 |
|---|---|---|---|
| `StaSendVhtOmnAction` | 99 | `CONFIG_STA_SUPPORT && DOT11_VHT_AC` | 定义在 action.c:654，条件编译守卫内 |
| `ApPublicAction` | 106 | `CONFIG_AP_SUPPORT` | 定义在 action.c:549，守卫 `DOT11N_DRAFT3 && CONFIG_AP_SUPPORT` |
| `build_fils_discovery_action` | 123 | `CONFIG_6G_SUPPORT` | 未在此次追溯范围内 |
| `PeerProtectEHTAction` | 127 | `DOT11_EHT_BE` | 定义在 action.c:1914，已追溯 |
| `sta_send_event_report` | 117 | `DOT11_HE_AX` | 定义在 action.c:1871，已追溯 |
| `wext_send_dpp_action_frame` | — | — | 在 action.c:1306 被调用但未在 action.h 声明 |
| `ReceiveFTMReq` | — | `FTM_SUPPORT` | 在 action.c:1325 被调用，未在 action.h 声明 |
| `ReceiveGASInitReq` | — | `WAPP_SUPPORT` | 在 action.c:1271 被调用 |
| `DPP_ReceiveGASInitRsp` | — | `DPP_SUPPORT` | 在 action.c:1277 被调用 |
| `RRM_PeerMeasureRepAction` | — | `DOT11K_RRM_SUPPORT` | 在 action.c:1375 被调用 |
| `nt2lm_peer_t2lm_req_action` | — | `DOT11_EHT_BE` | 在 action.c:1930 被调用 |
| `receive_qos_action_frame` | — | `EPCS_SUPPORT` | 在 action.c:1956 被调用 |
| `bss_mngr_mld_eml_op_update` | — | `DOT11_EHT_BE` | 在 action.c:2013 被调用 |

---

## 4. 条件编译宏出现位置汇总

详见中间报告 #1（已完整列出所有宏的出现位置）。关键点：

- `DOT11_N_SUPPORT` — 整个 PeerBAAction 体系的顶层守卫（action.c:71,80,113,142,449,513,1227,1260,1396,1666）
- `DOT11_EHT_BE` — 出现频率最高，散布在 action.c、ba_action.c、cmm_sanity.c 的近百处
- `DOT11W_PMF_SUPPORT` — PMF连接安全检查，关键保护路径（action.c:180-188, ba_action.c:2747-2798, cmm_sanity.c:2712-2713）
- `CONFIG_BA_REORDER_ARRAY_SUPPORT` — 排序缓冲区实现选择（数组 vs 链表）
- `UNALIGNMENT_SUPPORT` — 字节序/对齐处理（action.c:209-219, cmm_sanity.c:199-284）

---

## 5. 所有函数指针注册位置和调用位置

### 5.1 状态机函数指针注册

`ACTION_STATE_MACHINE` 的全部注册位于 `ActionStateMachineInit`（action.c:62-125）：

| 消息ID | 注册的函数 | 行号 | 守卫宏 |
|---|---|---|---|
| `MT2_PEER_SPECTRUM_CATE` | `PeerSpectrumAction` | 68 | — |
| `MT2_PEER_QOS_CATE` | `PeerQOSAction` | 69 | — |
| `MT2_PEER_DLS_CATE` | `ReservedAction` | 70 | — |
| **`MT2_PEER_BA_CATE`** | **`PeerBAAction`** | **72** | **DOT11_N_SUPPORT** |
| `MT2_PEER_HT_CATE` | `PeerHTAction` | 73 | DOT11_N_SUPPORT |
| `MT2_PEER_VHT_CATE` | `PeerVHTAction` | 75 | DOT11_N_SUPPORT + DOT11_VHT_AC |
| `MT2_MLME_ADD_BA_CATE` | `MlmeADDBAAction` | 77 | DOT11_N_SUPPORT |
| `MT2_MLME_ORI_DELBA_CATE` | `MlmeDELBAAction` | 78 | DOT11_N_SUPPORT |
| `MT2_MLME_REC_DELBA_CATE` | `MlmeDELBAAction` | 79 | DOT11_N_SUPPORT |
| `MT2_PEER_PUBLIC_CATE` | `PeerPublicAction` | 81 | — |
| `MT2_PEER_PD_CATE` | `PeerPublicAction` | 82 | — |
| `MT2_PEER_RM_CATE` | `PeerRMAction` | 83 | — |
| `MT2_MLME_QOS_CATE` | `MlmeQOSAction` | 84 | — |
| `MT2_MLME_DLS_CATE` | `MlmeDLSAction` | 85 | — |
| `MT2_ACT_INVALID` | `MlmeInvalidAction` | 86 | — |
| `FT_CATEGORY_BSS_TRANSITION` | `FT_FtAction` | 89 | CONFIG_AP_SUPPORT + DOT11R_FT_SUPPORT |
| `MT2_PEER_PMF_CATE` | `PMF_PeerAction` | 93 | DOT11W_PMF_SUPPORT |
| `CATEGORY_WNM` | `PeerWNMAction` | 96 | CONFIG_DOT11V_WNM |
| `MT2_PEER_S1G_CATE` | `peer_twt_action` | 100 | DOT11_HE_AX + WIFI_TWT_SUPPORT |
| `MT2_MLME_TWT_TEARDOWN_TWT` | `mlme_twt_teradown_action` | 101 | DOT11_HE_AX + WIFI_TWT_SUPPORT |
| `MT2_MLME_TWT_RESUME_INFO` | `mlme_twt_resume_info_action` | 102 | DOT11_HE_AX + WIFI_TWT_SUPPORT |
| `MT2_MLME_TWT_JOIN_BTWT` | `mlme_twt_handle_btwt_join_action` | 103 | DOT11_HE_AX + WIFI_TWT_SUPPORT |
| `MT2_MLME_WAIT_ACK_STS` | `mlme_twt_wait_ack_action` | 104 | DOT11_HE_AX + WIFI_TWT_SUPPORT |
| `MT2_MLME_S1G_CATE_TWT_SETUP` | `twtMlmeSetupAction` | 106 | APCLI_SUPPORT + WIFI_TWT_SUPPORT |
| `MT2_MLME_WNM_EVT_REPORT` | `sta_send_event_report` | 109 | DOT11_HE_AX + CONFIG_DOT11V_WNM |
| `CATEGORY_PD` | `PeerPublicAction` | 111 | — |
| `MT2_PEER_ROBUST_AV_CATE` | `QoS_PeerRobust_AV_Action` | 114 | QOS_R1 |
| `MT2_CATEGORY_VSP` | `Peer_Vendor_Spec_Action` | 116 | MSCS_PROPRIETARY 或 QOS_R2 |
| `MT2_MLME_DABS_CFG_TIMEOUT` | `Peer_DABS_Cfg_Timeout` | 119 | MSCS_PROPRIETARY |
| `MT2_PEER_PROTECTED_EHT_CATE` | `PeerProtectEHTAction` | 123 | DOT11_EHT_BE |

### 5.2 函数指针调用路径

状态机的调度由 `RTMP_MLME_HANDLER`（宏）触发，该宏在接收到 MLME 队列消息后调用 `StateMachineHandle`，后者根据 `CurrState` 和 `MsgTypeID` 查找已注册的 `Trans[]` 表并调用相应函数。

具体到 `PeerBAAction`：
- **注册**：action.c:72 — `StateMachineSetAction(S, ACT_IDLE, MT2_PEER_BA_CATE, PeerBAAction)`
- **触发**：`MlmeEnqueueWithWcid`(或其他入队函数) 将 `Elem->MsgTypeID = MT2_PEER_BA_CATE` 的消息入队 → `RTMP_MLME_HANDLER` 调度 → `ACTION_STATE_MACHINE` 处理 → `PeerBAAction` 被调用

### 5.3 定时器回调函数指针

| 注册位置 | 回调函数 | 文件:行号 |
|---|---|---|
| BUILD_TIMER_FUNCTION | `ba_ori_session_setup_timeout` | ba_action.c:519 |
| BUILD_TIMER_FUNCTION | `ba_reorder_timeout_Exec` | ba_action.c:45, 1523 |

---

## 6. 所有返回值没被检查的地方

### 6.1 `chip_do_extra_action` 返回值未被检查

| 位置 | 文件:行号 |
|---|---|
| `MlmeADDBAAction` → `chip_do_extra_action(pAd, ..., CHIP_EXTRA_ACTION_ADDBA_SSN, ...)` | action.c:205 |
| `ba_resrc_rec_add` → `chip_do_extra_action(pAd, ..., CHIP_EXTRA_ACTION_ADDBA_WAIT_ADD, ...)` | ba_action.c:2279 |
| `ba_resrc_rec_add` → `chip_do_extra_action(pAd, ..., CHIP_EXTRA_ACTION_ICV_ERR_INIT, ...)` | ba_action.c:2343 |
| `ba_resrc_rec_add` → `chip_do_extra_action(pAd, ..., CHIP_EXTRA_ACTION_ADDBA_WAIT_INIT, ...)` | ba_action.c:2372 |
| `ba_resrc_rec_del` → `chip_do_extra_action(pAd, ..., CHIP_EXTRA_ACTION_ADDBA_WAIT_DELETE, ...)` | ba_action.c:2534 |
| `ba_resrc_rec_add` (内部) → `chip_do_extra_action(pAd, ..., CHIP_EXTRA_ACTION_RX_BA_WSIZE_MLO, ...)` | ba_action.c:1655 |

`chip_do_extra_action` 返回值类型为 `INT` 或 `VOID`（取决于具体定义），所有调用的返回值均被忽略。

### 6.2 `MlmeAllocateMemory` 返回值

- `action.c:174` (MlmeADDBAAction) — [正确] **已检查** `!= NDIS_STATUS_SUCCESS` → return
- `action.c:280` (MlmeDELBAAction) — [正确] **已检查**
- `action.c:337` (mlme_send_addba_resp) — [正确] **已检查**
- `action.c:462` (MlmeQOSAction) — [正确] **已检查**
- `action.c:599` (SendBSS2040CoexistMgmtAction) — [正确] **已检查**
- `action.c:665` (StaSendVhtOmnAction) — [正确] **已检查**
- `action.c:844` (Send2040CoexistAction) — [正确] **已检查**
- `action.c:1409` (SendNotifyBWActionFrame) — [正确] **已检查**
- `action.c:1648` (SendRefreshBAR) — [正确] **已检查**
- `action.c:1757` (SendSMPSAction) — [正确] **已检查**
- `action.c:1830` (SendBeaconRequest) — [正确] **已检查**
- `action.c:1884` (sta_send_event_report) — [正确] **已检查**

### 6.3 `RTMPSetTimer` 返回值

`RTMPSetTimer`、`RTMPModTimer`、`RTMPCancelTimer` 的 `BOOLEAN` 返回值在所有出现位置（action.c:1146,1156,1901,2018, ba_action.c:486,509,1905,1986,2087）均未被检查。

### 6.4 `hc_get_chip_cap` / `hc_get_channel_ctrl` 返回值

- `action.c:1242, 1442` — `hc_get_chip_cap(pAd->hdev_ctrl)` — **未检查 NULL**
- `action.c:966, 1062` — `hc_get_channel_ctrl(pAd->hdev_ctrl)` — **未检查 NULL**

### 6.5 `NdisMoveMemory`/`NdisCopyMemory` 相关

`NdisMoveMemory`、`NdisCopyMemory`、`NdisZeroMemory` 均为 void 函数，无返回值可检查。

### 6.6 锁获取返回值

`NdisAcquireSpinLock`、`NdisReleaseSpinLock`、`mt_rcu_read_lock`、`mt_rcu_read_unlock` 均为 void 函数，无返回值可检查。

---

## 7. 所有错误被静默消耗的地方

### 7.1 PeerBAAction switch default (action.c:541)
当 Action 值不是 `ADDBA_REQ` / `ADDBA_RESP` / `DELBA` 时，**静默丢弃**，无日志输出，无错误计数。

### 7.2 `parse_addba_option_element` 未知 IE (ba_action.c:2722-2733)
switch 只处理 `case IE_ADDBA_EXT`，其他所有 IE 类型 **静默忽略**。

### 7.3 `MlmeQOSAction` 条件编译为空体 (action.c:452-491)
当 `!defined(CONFIG_AP_SUPPORT) || !defined(CONFIG_HOTSPOT_R2)` 时，整个函数体被条件编译消除，仍被调用但什么都不做。

### 7.4 `MlmeDLSAction` 空函数体 (action.c:494-496)
函数被注册但函数体为空，任何 DLS 消息被静默消耗。

### 7.5 `MlmeInvalidAction` 空函数体 (action.c:499-503)
注释说"Return the receiving frame except the MSB of category filed set to 1"，但实际什么都没做。

### 7.6 `PeerQOSAction` 空函数体 (action.c:506-508)
无条件空函数，所有收到的 QOS Category action 帧被静默丢弃。

### 7.7 HTC bypass 后 MsgLen 未更新 (action.c:521-525)
`Elem->Msg` 的内容被 `NdisMoveMemory` 压缩了 4 字节，但 `Elem->MsgLen` **未同步减去 htc_len**。这导致后续 sanity 检查函数仍然使用原始的 `MsgLen` 值，可能使用错误的长度进行边界检查。

### 7.8 `os_alloc_mem` 失败处理
- `peer_addba_req_action:2900-2903` — 分配 `addba_resp_elem` 失败，打印日志后 return，**对端无响应**（ADDBA Request 被静默丢弃）
- `ba_ori_session_tear_down:2648-2652` — 分配失败，仅日志，**DELBA 帧未发送**
- `ba_rec_session_tear_down:2694-2698` — 同上
- `ba_resrc_rec_add:2357-2359` — 分配 `ba_rec_dbg` 失败仅日志

### 7.9 `chip_do_extra_action` 各调用点
`CHIP_EXTRA_ACTION_ADDBA_SSN`、`ADDBA_WAIT_ADD`、`ADDBA_WAIT_INIT`、`ADDBA_WAIT_DELETE`、`ICV_ERR_INIT`、`RX_BA_WSIZE_MLO` 的返回值在所有位置均被忽略。如果芯片级操作失败，BA 会话建立/拆除路径将无感知继续执行。

### 7.10 `MlmeAddBAReqSanity` 失败 (action.c:153)
`MlmeADDBAAction` 中若 sanity 失败，直接 `return`，无错误传播，调用者（状态机）无法得知操作未完成。

### 7.11 `entry_get` 返回 NULL 的路径
多处（如 action.c:157, 286, 345, 1447）检查了 `pEntry` 是否为 NULL，但检查失败后只返回，不会通知上层调用者。

### 7.12 `wlan_config_get_*` 系列函数
`wlan_config_get_ba_decline`、`wlan_config_get_ba_rx_wsize`、`wlan_config_get_ba_tx_wsize`、`wlan_config_get_ppdu_caps`、`wlan_config_get_amsdu_en` 等函数属于配置抽象层，其内部的任何失败（如 wdev 状态无效）被静默消化为默认值返回。

---

## 8. 涉及的其他模块名称

| 模块 | 关联说明 |
|---|---|
| **MLME 状态机** (`fsm/`) | `StateMachineInit` / `StateMachineSetAction` / `StateMachineHandle` — 状态机框架 |
| **MLME 队列** | `MlmeEnqueueWithWcid` / `MlmeEnqueueWithWdev` — 消息入队 |
| **硬件抽象层 — ASIC** | `RTMP_ADD_BA_SESSION_TO_ASIC` / `RTMP_DEL_BA_SESSION_FROM_ASIC` — BA 会话的硬件配置 |
| **芯片扩展动作** | `chip_do_extra_action` — 芯片级特殊操作（在 mcu/chip 目录中实现） |
| **WLAN 配置抽象** | `wlan_config_get_*` / `wlan_operate_get_*` / `wlan_operate_set_*` — wifi_dev 级别的配置接口 |
| **硬件控制 (HC)** | `hc_get_chip_cap` / `hc_get_channel_ctrl` / `hc_set_wed_pn_check` — 硬件能力查询 |
| **WED 子系统** | 涉及 `hc_set_wed_pn_check` — WED 引擎的 PN 检查 |
| **多链路 (MLO)** | `mld_entry` / `bss_mngr_mld_ba_add_to_asic` / `sta_mld_ba_add_to_asic` / `bss_mngr_mld_eml_op_update` — EHT/MLO 多链路操作 |
| **PMF (Protected Management Frames)** | `DOT11W_PMF_SUPPORT` 下的 802.11w PMF 安全检查 |
| **TWT (Target Wake Time)** | `peer_twt_action` / `mlme_twt_*` — TWT 节能机制 |
| **WNM (Wireless Network Management)** | `PeerWNMAction` / `sta_send_event_report` — 802.11v WNM |
| **RRM (Radio Resource Management)** | `PeerRMAction` / `RRM_PeerMeasureRepAction` — 802.11k RRM |
| **FT (Fast Transition)** | `FT_FtAction` — 802.11r FT |
| **FILS** | `build_fils_discovery_action` — 802.11ai FILS |
| **DPP (Device Provisioning Protocol)** | `DPP_ReceiveGASInitRsp` / `DPP_ReceiveGASCBResp` — WFA DPP |
| **GAS (Generic Advertisement Service)** | `ReceiveGASInitReq` / `ReceiveGASCBReq` — 802.11u |
| **FTM (Fine Timing Measurement)** | `ReceiveFTMReq` — 802.11mc FTM 定位 |
| **SW Connect** | `SW_CONNECT_SUPPORT` — 软件模式连接（禁用硬件聚合） |
| **WF Reset** | `WF_RESET_SUPPORT` — WiFi 复位流程中的 BA 处理保护 |
| **RACTRL FW Offload** | `RACTRL_FW_OFFLOAD_SUPPORT` — 速率控制固件卸载 |
| **FW Rate Adaptation** | `RAParamUpdate` — FW 速率自适应参数更新 |
| **AMSDU** | `amsdu_sanity` / `amsdu_supprot` — A-MSDU 聚合控制 |
| **Debug** | `MTWF_DBG` / `hex_dump` — 调试日志/跟踪 |

---

## 补充说明

### 内存操作注意事项
- `os_alloc_mem` 在内核中断上下文可能失败（GFP_ATOMIC），多处失败路径仅日志返回
- `MlmeAllocateMemory` 使用非分页内存池，失败率较低但仍有风险
- 所有 `MlmeFreeMemory` / `os_free_mem` 调用均正常，未发现内存泄漏

### 锁使用模式
- `BATabLock` 保护全局 BA 会话计数（`numAsOriginator`/`numAsRecipient`/`numDoneOriginator`）
- `RxReRingLock` 保护单个 BA_REC_ENTRY 的排序缓冲区操作
- `mpdu_blk_pool[band].lock` 保护 MPDU 块分配池
- `mt_rcu_read_lock/unlock` 保护 MLO entry 的 RCU 引用

### 未追踪的边界
以下函数因到达预定义边界（内核框架/硬件寄存器/有源码接口）而停止追溯：
- `MlmeAllocateMemory` / `MlmeFreeMemory` / `os_alloc_mem` / `os_free_mem`
- `MiniportMMRequest` — 管理帧发送（通过硬件队列）
- `RTMP_MLME_HANDLER` — MLME 状态机调度入口
- `StateMachineInit` / `StateMachineSetAction` / `StateMachineHandle` — 状态机框架
- `RTMP_ADD_BA_SESSION_TO_ASIC` / `RTMP_DEL_BA_SESSION_FROM_ASIC` — ASIC 硬件配置
- `chip_do_extra_action` — 芯片特殊操作（可能在 mcu/ 或 os/ 目录中实现）
- `RTMPInitTimer` / `RTMPSetTimer` / `RTMPCancelTimer` / `RTMPModTimer` — 内核定时器
- `NdisAcquireSpinLock` / `NdisReleaseSpinLock` / `mt_rcu_read_lock/unlock` — 锁
- `wlan_config_get_*` / `wlan_operate_get_*` — WLAN 配置抽象层
- `hc_get_chip_cap` / `hc_get_channel_ctrl` / `PD_GET_BA_CTRL_PTR` — 能力/控制器获取

---

*最终报告结束。如需继续追溯 `ba_action.c` 中 `bar_process` 的更深层调用、或展开 `chip_do_extra_action` 路径，请在后续任务中指定。*
