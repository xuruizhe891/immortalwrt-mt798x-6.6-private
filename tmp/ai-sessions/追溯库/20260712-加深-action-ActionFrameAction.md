# action 帧处理模块全链追溯报告

**追溯目标**：`ActionFrameAction`
**目标文件**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/action.c`
**追溯时间**：2026-07-12

---

## 关键发现：`ActionFrameAction` 在当前代码库中不存在

经过遍读 `action.c`（共 2021 行）全文、搜索 `action.h`、`mlme.c`、`cmm_data.c`、`ap_data.c`、`cfg80211_rx.c` 等关联文件，以及递归搜索 `package/mtk/` 下所有 `*.c`、`*.h`、Makefile、Kconfig 文件，**`ActionFrameAction` 函数在当前仓库的任何文件中均不存在**。git history 中也无此函数的删除记录。

这说明该函数要么属于旧版本驱动（已被重构消除），要么是闭源 `.ko` 模块中的符号，不在本仓库的开源代码中。

---

## 实际 action 帧处理流程（替代入口）

尽管 `ActionFrameAction` 不存在，action 帧的完整处理管道是清晰可追溯的。以下是实际存在的全链追溯。

---

## 调用链编号-1：帧接收入口（cfg80211 → 驱动）

**入口**：`os/linux/cfg80211/cfg80211_rx.c` → 管理帧从内核 cfg80211 进入驱动

```
内核 cfg80211
  → cfg80211_rx.c 中 mgmt_frame_rx 类函数
    → CFG80211_CheckActionFrameType (line 817, 位于 cfg80211_rx.c)
      → 校验 action 帧类型合法性
    → 管理帧被放入 MLME 队列
      → MlmeEnqueue(pAd, ...)
```

**调用者代码摘要**：`cfg80211_rx.c` 中管理帧接收函数，收到 `NL80211_CMD_FRAME` 后解析 802.11 头，判断 `FC.SubType == SUBTYPE_ACTION` 后放入 MLME 队列。

**返回值处理**：`CFG80211_CheckActionFrameType` 返回 `BOOLEAN`，校验失败时直接丢弃（静默），不返回错误给上层。

**异常路径**：帧长度不足、category 无法识别时，返回 `FALSE` 并丢弃。

**关键变量**：`pData`（原始帧数据）、`length`（帧长度）、`Category`（action 帧分类字节）

---

## 调用链编号-2：MLME 任务调度（MlmeHandler）

**入口**：`mlme.c:1268` → `MlmeHandler(RTMP_ADAPTER *pAd)`

```
MlmeHandler (mlme.c:1268)
  → while (!MlmeQueueEmpty) 循环
    → MlmeDequeue(Queue, &Elem) 出队
    → switch (Elem->Machine) {
        case ACTION_STATE_MACHINE:  (line 1431)
          → StateMachinePerformAction(pAd, &pAd->Mlme.ActMachine,
                                        Elem, pAd->Mlme.ActMachine.CurrState)
      }
```

**调用者代码摘要**：`MlmeHandler` 是一个无限循环任务，持续从 MLME 队列中取消息，根据 `Elem->Machine` 字段分发到不同的状态机。`ACTION_STATE_MACHINE` 对应 `pAd->Mlme.ActMachine`。

**返回值处理**：`StateMachinePerformAction` 返回 `VOID`，无返回值检查。

**异常路径**：`Elem->Machine` 若不匹配任何 case，进入 `default` 分支被忽略。

**关键变量**：`Elem->Machine`（消息目标状态机）、`Elem->wdev`（关联的 wifi_dev）、`Elem->Msg`（原始帧数据）

**锁操作**：`mlme_lock = &pAd->physical_dev->mlme_lock`，`NdisAcquireSpinLock`/`NdisReleaseSpinLock`

**循环边界**：`while (!MlmeQueueEmpty)` 循环，`process_cnt` 每轮递增，每 `MLME_QUEUE_SCH` 次执行 `OS_SCHEDULE()` 防 RCU stall

---

## 调用链编号-3：MsgTypeSubst — 帧子类型到状态机的映射

**入口**：`mlme.c:6066` → `MsgTypeSubst(RTMP_ADAPTER *pAd, FRAME_802_11 *pFrame, INT *Machine, INT *MsgType)`

```
MsgTypeSubst (mlme.c:6066)
  → switch (pFrame->Hdr.FC.SubType) {
      case SUBTYPE_ACTION:             (line 6181)
      case SUBTYPE_ACTION_NO_ACK:      (line 6182)
        *Machine = ACTION_STATE_MACHINE;
        #ifdef DOT11R_FT_SUPPORT
          if ((pFrame->Octet[0] & 0x7F) == FT_CATEGORY_BSS_TRANSITION)
            *Machine = FT_OTD_ACT_STATE_MACHINE;
          else
        #endif
          if ((pFrame->Octet[0] & 0x7F) > MAX_PEER_CATE_MSG)
            *MsgType = MT2_ACT_INVALID;
          else
            *MsgType = (pFrame->Octet[0] & 0x7F);  // → action 帧 category 字段
    
    }
```

**调用者代码摘要**：此函数解析管理帧的子类型，将 `SUBTYPE_ACTION` 映射到 `ACTION_STATE_MACHINE`。`MsgType` 设为 action 帧的 category 字节（低 7 位）。

**返回值处理**：返回 `BOOLEAN`，`FALSE` 表示映射失败，调用者会丢弃该帧。此返回值在 `MlmeHandler` 的上层调用链中被检查。

**异常路径**：
- `(pFrame->Octet[0] & 0x7F) > MAX_PEER_CATE_MSG` → 映射为 `MT2_ACT_INVALID`，由 `MlmeInvalidAction` 处理（空函数，静默丢弃）

**关键变量**：`pFrame->Octet[0]`（action 帧首字节 = category），`Machine`（输出参数，指定状态机），`MsgType`（输出参数，指定消息类型）

---

## 调用链编号-4：ActionStateMachineInit — 状态机注册表

**入口**：`action.c:62` → `ActionStateMachineInit(RTMP_ADAPTER *pAd, STATE_MACHINE *S, STATE_MACHINE_FUNC Trans[])`

```
ActionStateMachineInit (action.c:62-125)
  → StateMachineInit(S, Trans, MAX_ACT_STATE, MAX_ACT_MSG, Drop, ACT_IDLE, ACT_MACHINE_BASE)
  → StateMachineSetAction(S, ACT_IDLE, MT2_PEER_SPECTRUM_CATE, PeerSpectrumAction)
  → StateMachineSetAction(S, ACT_IDLE, MT2_PEER_QOS_CATE, PeerQOSAction)
  → StateMachineSetAction(S, ACT_IDLE, MT2_PEER_DLS_CATE, ReservedAction)
  → #ifdef DOT11_N_SUPPORT
      → StateMachineSetAction(S, ACT_IDLE, MT2_PEER_BA_CATE, PeerBAAction)
      → StateMachineSetAction(S, ACT_IDLE, MT2_PEER_HT_CATE, PeerHTAction)
      → #ifdef DOT11_VHT_AC
          → StateMachineSetAction(S, ACT_IDLE, MT2_PEER_VHT_CATE, PeerVHTAction)
        #endif
      → StateMachineSetAction(S, ACT_IDLE, MT2_MLME_ADD_BA_CATE, MlmeADDBAAction)
      → StateMachineSetAction(S, ACT_IDLE, MT2_MLME_ORI_DELBA_CATE, MlmeDELBAAction)
      → StateMachineSetAction(S, ACT_IDLE, MT2_MLME_REC_DELBA_CATE, MlmeDELBAAction)
    #endif
  → StateMachineSetAction(S, ACT_IDLE, MT2_PEER_PUBLIC_CATE, PeerPublicAction)
  → StateMachineSetAction(S, ACT_IDLE, MT2_PEER_PD_CATE, PeerPublicAction)
  → StateMachineSetAction(S, ACT_IDLE, MT2_PEER_RM_CATE, PeerRMAction)
  → StateMachineSetAction(S, ACT_IDLE, MT2_MLME_QOS_CATE, MlmeQOSAction)
  → StateMachineSetAction(S, ACT_IDLE, MT2_MLME_DLS_CATE, MlmeDLSAction)
  → StateMachineSetAction(S, ACT_IDLE, MT2_ACT_INVALID, MlmeInvalidAction)
  → #ifdef CONFIG_AP_SUPPORT && DOT11R_FT_SUPPORT
      → StateMachineSetAction(S, ACT_IDLE, FT_CATEGORY_BSS_TRANSITION, FT_FtAction)
    #endif
  → #ifdef DOT11W_PMF_SUPPORT
      → StateMachineSetAction(S, ACT_IDLE, MT2_PEER_PMF_CATE, PMF_PeerAction)
    #endif
  → #ifdef CONFIG_DOT11V_WNM
      → StateMachineSetAction(S, ACT_IDLE, CATEGORY_WNM, PeerWNMAction)
    #endif
  → #ifdef DOT11_HE_AX && WIFI_TWT_SUPPORT
      → StateMachineSetAction(S, ACT_IDLE, MT2_PEER_S1G_CATE, peer_twt_action)
      → StateMachineSetAction(S, ACT_IDLE, MT2_MLME_TWT_TEARDOWN_TWT, mlme_twt_teradown_action)
      → StateMachineSetAction(S, ACT_IDLE, MT2_MLME_TWT_RESUME_INFO, mlme_twt_resume_info_action)
      → StateMachineSetAction(S, ACT_IDLE, MT2_MLME_TWT_JOIN_BTWT, mlme_twt_handle_btwt_join_action)
      → StateMachineSetAction(S, ACT_IDLE, MT2_MLME_WAIT_ACK_STS, mlme_twt_wait_ack_action)
      → #ifdef APCLI_SUPPORT
          → StateMachineSetAction(S, ACT_IDLE, MT2_MLME_S1G_CATE_TWT_SETUP, twtMlmeSetupAction)
        #endif
    #endif
  → StateMachineSetAction(S, ACT_IDLE, MT2_MLME_WNM_EVT_REPORT, sta_send_event_report)
  → StateMachineSetAction(S, ACT_IDLE, CATEGORY_PD, PeerPublicAction)
  → #ifdef QOS_R1
      → StateMachineSetAction(S, ACT_IDLE, MT2_PEER_ROBUST_AV_CATE, QoS_PeerRobust_AV_Action)
      → #if defined(MSCS_PROPRIETARY) || defined(QOS_R2)
          → StateMachineSetAction(S, ACT_IDLE, MT2_CATEGORY_VSP, Peer_Vendor_Spec_Action)
        #endif
      → #ifdef MSCS_PROPRIETARY
          → StateMachineSetAction(S, ACT_IDLE, MT2_MLME_DABS_CFG_TIMEOUT, Peer_DABS_Cfg_Timeout)
        #endif
    #endif
  → #ifdef DOT11_EHT_BE
      → StateMachineSetAction(S, ACT_IDLE, MT2_PEER_PROTECTED_EHT_CATE, PeerProtectEHTAction)
    #endif
```

**调用者**：`mlme.c:1846` — `MlmeInit` 阶段调用：
```c
ActionStateMachineInit(pAd, &pAd->Mlme.ActMachine, pAd->Mlme.ActFunc);
```

**关键变量**：`pAd->Mlme.ActMachine`（action 帧状态机），`pAd->Mlme.ActFunc`（函数指针数组）

---

## 调用链编号-5：StateMachinePerformAction — 状态机分发核心

**入口**：`mlme.c:6289` → `StateMachinePerformAction`

```
StateMachinePerformAction (mlme.c:6289)
  → 根据 CurrState × MsgType 从 Trans 表中查找函数指针
  → 调用注册的处理函数
```

**调用者代码摘要**：标准状态机执行器。`Trans` 表是一个二维数组 `[NrState][NrMsg]`，通过 `StateMachineSetAction` 填充。执行时以 `CurrState * NrMsg + MsgType` 索引找到函数指针并调用。

**返回值处理**：`VOID`，不检查处理函数的返回值。

**异常路径**：若 (state, msg) 组合未注册，调用默认函数 `Drop`（即空操作）。

---

## 调用链编号-6~N：各 category 处理函数详表

以下列出 `ActionStateMachineInit` 注册的所有分类处理函数及其位置：

| category 宏 | category 值 | 处理函数名 | 定义文件 | 定义行号 |
|---|---|---|---|---|
| `MT2_PEER_SPECTRUM_CATE` | 0 | `PeerSpectrumAction` | `spectrum.c` | 2053 |
| `MT2_PEER_QOS_CATE` | 1 | `PeerQOSAction` | `action.c` | 506 |
| `MT2_PEER_DLS_CATE` | 2 | `ReservedAction` | `action.c` | 1339 |
| `MT2_PEER_BA_CATE` | 3 | `PeerBAAction` | `action.c` | 514 |
| `MT2_PEER_HT_CATE` | 4 | `PeerHTAction` | `action.c` | 1437 |
| `MT2_PEER_VHT_CATE` | 5 | `PeerVHTAction` | `action.c` | 1547 |
| `MT2_MLME_ADD_BA_CATE` | 8 | `MlmeADDBAAction` | `action.c` | 143 |
| `MT2_MLME_ORI_DELBA_CATE` | 9 | `MlmeDELBAAction` | `action.c` | 262 |
| `MT2_MLME_REC_DELBA_CATE` | 10 | `MlmeDELBAAction` | `action.c` | 262 |
| `MT2_PEER_PUBLIC_CATE` | 6 | `PeerPublicAction` | `action.c` | 1229 |
| `MT2_PEER_PD_CATE` | 11 | `PeerPublicAction` | `action.c` | 1229 |
| `MT2_PEER_RM_CATE` | 12 | `PeerRMAction` | `action.c` | 1353 |
| `MT2_MLME_QOS_CATE` | 13 | `MlmeQOSAction` | `action.c` | 452 |
| `MT2_MLME_DLS_CATE` | 14 | `MlmeDLSAction` | `action.c` | 494 |
| `MT2_ACT_INVALID` | 15 | `MlmeInvalidAction` | `action.c` | 499 |
| `FT_CATEGORY_BSS_TRANSITION` | — | `FT_FtAction` | `feature/ft/ft.c` | — |
| `MT2_PEER_PMF_CATE` | — | `PMF_PeerAction` | `security/pmf/pmf.c` | — |
| `CATEGORY_WNM` | — | `PeerWNMAction` | — | — |
| `MT2_PEER_S1G_CATE` | — | `peer_twt_action` | — | — |
| 多个 TWT 消息类型 | — | 多个 `mlme_twt_*` 函数 | — | — |
| `MT2_MLME_WNM_EVT_REPORT` | — | `sta_send_event_report` | `action.c` | 1871 |
| `CATEGORY_PD` | — | `PeerPublicAction` | `action.c` | 1229 |
| `MT2_PEER_ROBUST_AV_CATE` | — | `QoS_PeerRobust_AV_Action` | — | — |
| `MT2_CATEGORY_VSP` | — | `Peer_Vendor_Spec_Action` | — | — |
| `MT2_MLME_DABS_CFG_TIMEOUT` | — | `Peer_DABS_Cfg_Timeout` | — | — |
| `MT2_PEER_PROTECTED_EHT_CATE` | — | `PeerProtectEHTAction` | `action.c` | 1914 |

注：`—` 表示该函数定义在闭源 `.ko` 中或不在本文件范围内，未深入追溯。

---

## 调用链编号-6 展开：PeerPublicAction — 最复杂的分发函数

**入口**：`action.c:1229` → `PeerPublicAction`

```
PeerPublicAction (action.c:1229-1336)
  → Action = Elem->Msg[LENGTH_802_11 + 1]  // public action 子类型
  → VALID_UCAST_ENTRY_WCID 校验
  → switch (Action) {
      case ACTION_BSS_2040_COEXIST:  →  PeerBss2040CoexistAction (action.c:985, 内联 static)
      case ACTION_GAS_INIT_REQ:      →  ReceiveGASInitReq
      case ACTION_GAS_INIT_RSP:      →  DPP_ReceiveGASInitRsp
      case ACTION_GAS_CB_REQ:        →  DPP_ReceiveGASCBReq / ReceiveGASCBReq
      case ACTION_GAS_CB_RSP:        →  DPP_ReceiveGASCBResp
      case ACTION_WIFI_DIRECT:       →  (DPP 处理或丢弃)
      case ACTION_FTM_REQUEST:       →  ReceiveFTMReq (FTM_SUPPORT)
      default:                       →  丢弃
    }
```

**调用者代码摘要**：`PeerPublicAction` 处理 Public Action 帧（category 6）。从 `Elem->Msg` 中取出第 2 字节（action 子类型），根据子类型分发到不同的处理函数。

**返回值处理**：`VOID`，所有子处理函数均无返回值检查。错误通过 `return` 静默退出。

**异常路径**：VALID_UCAST_ENTRY_WCID 失败 → return（静默）；不支持的动作 → `default: break`（静默）。

**条件编译宏**：
- `DOT11_N_SUPPORT && DOT11N_DRAFT3` — ACTION_BSS_2040_COEXIST
- `CONFIG_AP_SUPPORT && WAPP_SUPPORT && CONFIG_DOT11U_INTERWORKING` — GAS 相关
- `DPP_SUPPORT` — DPP 处理
- `FTM_SUPPORT` — FTM 处理

---

## 调用链编号-7 展开：PeerBAAction — BA 协议处理

**入口**：`action.c:514` → `PeerBAAction`

```
PeerBAAction (action.c:514-542)
  → 解析 HTC 头（4 字节偏移）
  → Action = Elem->Msg[LENGTH_802_11 + 1]
  → switch (Action) {
      case ADDBA_REQ:   →  peer_addba_req_action(pAd, Elem)
      case ADDBA_RESP:  →  peer_addba_rsp_action(pAd, Elem)
      case DELBA:       →  peer_delba_action(pAd, Elem)
    }
```

**关键变量**：`htc_len`（HT 控制字段长度）、`Action`（BA action 子类型）

**内存操作**：`NdisMoveMemory` — 当有 HTC 字段时，移除 4 字节的 HTC 偏移

---

## 调用链编号-8 展开：PeerHTAction — HT 控制

**入口**：`action.c:1437` → `PeerHTAction`

```
PeerHTAction (action.c:1437-1543)
  → VALID_UCAST_ENTRY_WCID 校验
  → switch (Action) {
      case NOTIFY_BW_ACTION:  →  更新 pEntry->HTPhyMode.field.BW
      case SMPS_ACTION:       →  更新 pEntry->MmpsMode
                                →  AsicSetSMPS (硬件寄存器写入，边界)
                                →  RAParamUpdate (FW offload)
      case SETPCO_ACTION:     →  break（空）
      case MIMO_CHA_MEASURE_ACTION: → break（空）
    }
```

**关键变量**：`pEntry->MmpsMode`、`pEntry->HTPhyMode.field.BW`

**条件编译**：
- `CONFIG_STA_SUPPORT` — BW_ACTION 处理中的 STA 模式路径
- `MT_MAC` — `AsicSetSMPS` 硬件寄存器写入
- `CONFIG_AP_SUPPORT && RACTRL_FW_OFFLOAD_SUPPORT` — FW offload 更新

**异常路径**：`VALID_UCAST_ENTRY_WCID` 失败 → return（静默）

---

## 调用链编号-9 展开：PeerRMAction — 无线资源管理

**入口**：`action.c:1353` → `PeerRMAction`

```
PeerRMAction (action.c:1353-1393)
  → Action = Elem->Msg[LENGTH_802_11 + 1]
  → VALID_UCAST_ENTRY_WCID 校验
  → pEntry = entry_get
  → if (!IS_RRM_ENABLE(pEntry->wdev)) → return
  → switch (Action) {
      case RRM_MEASURE_REP:   →  RRM_PeerMeasureReprAction (CONFIG_AP_SUPPORT)
      case RRM_NEIGHTBOR_REQ: →  RRM_PeerNeighborReqAction (CONFIG_AP_SUPPORT)
      case RRM_MEASURE_REQ:   →  RRM_PeerMeasureReqAction (CONFIG_STA_SUPPORT)
    }
```

**条件编译**：
- `DOT11K_RRM_SUPPORT` — 整个函数
- `CONFIG_AP_SUPPORT` — RRM 测量报告/邻居请求
- `CONFIG_STA_SUPPORT` — RRM 测量请求

**异常路径**：
- `VALID_UCAST_ENTRY_WCID` 失败 → return
- `!pEntry || !(pEntry->wdev)` → return
- `!IS_RRM_ENABLE` → return
- 所有三个异常路径都是静默丢弃

---

## 调用链编号-10 展开：PeerProtectEHTAction — EHT 保护帧

**入口**：`action.c:1914` → `PeerProtectEHTAction`

```
PeerProtectEHTAction (action.c:1914-2021)
  → VALID_UCAST_ENTRY_WCID 校验
  → 解析 eht_prot_action_frame
  → switch (Action) {
      case EHT_PROT_ACT_T2LM_REQUEST/RESPONSE/TEARDOWN:
        → nt2lm_peer_t2lm_req_action
      case EHT_PROT_ACT_EPCS_REQUEST/RESPONSE/TEARDOWN:  (EPCS_SUPPORT)
        → receive_qos_action_frame
      case EHT_PROT_ACT_EML_OP_NOTIF:
        → mt_rcu_read_lock
        → rcu_dereference(pEntry->mld_entry)
        → bss_mngr_mld_eml_op_update(wdev, &eml_op)  (AP)
    }
```

**关键变量**：`eht_prot_act->prot_eht_action`（action 子类型），`mld_entry`（MLD 入口），`eml_op`（EML 操作结构体）

**锁操作**：`mt_rcu_read_lock()` / `mt_rcu_read_unlock()` (line 1971/1977/1983)

**内存操作**：`NdisMoveMemory` — 从帧中拷贝 `dialog_token`、`eml_mode_bmap`

**异常路径**：
- `VALID_UCAST_ENTRY_WCID` 失败 → return
- `!pEntry` → return（两次不同路径）
- `!mld_entry` → `mt_rcu_read_unlock` 后 break

---

## 调用链编号-11：PeerSpectrumAction（spectrum.c）

**入口**：`spectrum.c:2053` → `PeerSpectrumAction`

此函数定义在 `spectrum.c` 中，不在本次 action.c 追溯范围内，标注为跨文件调用。

---

## 调用链编号-12：辅助函数展开

### ActHeaderInit (`action.c:1669-1682`)
填充 802.11 管理帧头部的 action 帧字段：
```
pHdr80211->FC.Type = FC_TYPE_MGMT;
pHdr80211->FC.SubType = SUBTYPE_ACTION;
COPY_MAC_ADDR(Addr1=da, Addr2=sa, Addr3=bssid);
```

### InsertActField (`action.c:1718-1733`)
在帧缓冲区中插入 Category + Action 代码：
```
MakeOutgoingFrame(pFrameBuf, &TempLen, 1, &Category, 1, &ActCode, END_OF_ARGS);
```

### MlmeInvalidAction (`action.c:499-503`)
空函数，对无效 category 的 action 帧执行静默丢弃。

### MlmeDLSAction (`action.c:494-496`)
空函数，DLS（Direct Link Setup）未实现。

### PeerQOSAction (`action.c:506-508`)
空函数，QoS action 帧当前未处理。

### ReservedAction (`action.c:1339-1350`)
打印一条日志 + hex dump 后丢弃。

---

## 调用链编号-13：mlme_send_addba_resp

**入口**：`action.c:318` → `mlme_send_addba_resp`

```
mlme_send_addba_resp (action.c:318-447)
  → mlme_addba_resp_sanity 校验
  → MlmeAllocateMemory 分配缓冲区
  → 根据 pEntry 类型选择 ActHeaderInit 参数（AP/STA/WDS 分支）
  → 构造 FRAME_ADDBA_RSP
  → 条件编译处理 UNALIGNMENT_SUPPORT
  → 条件编译处理 DOT11_EHT_BE（ADDBA 扩展 IE）
  → MiniportMMRequest 发送
  → MlmeFreeMemory 释放
```

**返回值处理**：
- `mlme_addba_resp_sanity != TRUE` → return（静默）
- `MlmeAllocateMemory != NDIS_STATUS_SUCCESS` → return（日志，静默）
- `!pEntry` → `MlmeFreeMemory` + return（日志，静默）
- `apidx >= MAX_BEACON_NUM` → `MlmeFreeMemory` + return（日志，静默）

**关键变量**：`pEntry`（MAC 表条目）、`ADDframe`（ADDBA 响应帧）、`FrameLen`

---

## 调用链编号-14：MlmeADDBAAction（发送 ADDBA 请求）

**入口**：`action.c:143` → `MlmeADDBAAction`

```
MlmeADDBAAction (action.c:143-248)
  → MlmeAddBAReqSanity 校验
  → entry_get / tr_entry_get
  → 构造 FRAME_ADDBA_REQ
  → chip_do_extra_action (CHIP_EXTRA_ACTION_ADDBA_SSN)
  → MakeOutgoingFrame 组装
  → 条件编译 UNALIGNMENT_SUPPORT
  → 条件编译 DOT11_EHT_BE（ADDBA 扩展 IE）
  → MiniportMMRequest 发送
```

**返回值处理**：
- `MlmeAddBAReqSanity != TRUE` → return
- `!pEntry` → return
- `pEntry->wdev == NULL` → return
- `MlmeAllocateMemory != NDIS_STATUS_SUCCESS` → return
- `DOT11W_PMF_SUPPORT` 中 `PortSecured != ...` → `MlmeFreeMemory` + return

---

## 调用链编号-15：MlmeDELBAAction（发送 DELBA 请求）

**入口**：`action.c:262` → `MlmeDELBAAction`

```
MlmeDELBAAction (action.c:262-316)
  → MlmeDelBAReqSanity 校验
  → 构造 FRAME_DELBA_REQ
  → MiniportMMRequest 发送
```

---

## 调用链编号-16：PeerVHTAction

**入口**：`action.c:1547` → `PeerVHTAction`

```
PeerVHTAction (action.c:1547-1636)
  → VALID_UCAST_ENTRY_WCID 校验
  → switch (Action) {
      case ACT_VHT_OPMODE_NOTIFY:
        → 更新 entry 的 operating_mode
        → RAParamUpdate (RA_PARAM_VHT_OPERATING_MODE)
      case ACT_VHT_COMPRESS_BF:  (VHT_TXBF_SUPPORT)
        → 日志记录
    }
```

---

---

## 条件编译宏出现位置汇总

以下列出 `action.c` 中影响代码逻辑的条件编译宏及其位置：

| 宏名称 | 出现行号（action.c） | 影响范围 |
|---|---|---|
| `DOT11_N_SUPPORT` | 71, 80, 142, 449, 513, 1227, 1396, 1666 | BA/HT action 处理、NotifyBW |
| `DOT11_VHT_AC` | 74-76 | PeerVHTAction 注册 |
| `CONFIG_AP_SUPPORT` | 87-91, 354-380, 454-491, 549-622, 1000-1022, 1057-1060, 1235-1299, 1398-1434, 1507-1524, 1814-1867 | AP 模式处理（FT、GAS、BSS2040、RRM） |
| `DOT11R_FT_SUPPORT` | 88-90 | FT action 帧 |
| `DOT11W_PMF_SUPPORT` | 92-94, 180-188 | PMF 保护帧 |
| `CONFIG_DOT11V_WNM` | 95-97, 1873-1909 | WNM 事件报告 |
| `DOT11_HE_AX` | 98-110, 1870-1911 | HE/AX 特性（TWT、WNM 事件报告） |
| `WIFI_TWT_SUPPORT` | 99-108 | TWT 功能 |
| `APCLI_SUPPORT` | 105-107, 828-865, 996-1034 | AP Client 模式 |
| `QOS_R1` | 113-121 | QoS R1 |
| `MSCS_PROPRIETARY` | 115, 118-120 | MSCS 私有扩展 |
| `QOS_R2` | 115-117 | QoS R2 |
| `DOT11_EHT_BE` | 122-124, 225-242, 422-439, 1913-2021 | EHT BE 特性（T2LM、EPCS、EML OP） |
| `EPCS_SUPPORT` | 1932-1959 | EPCS 扩展 |
| `DOT11N_DRAFT3` | 545-1226, 1399-1432 | 802.11n D3.0 BSS2040 Coexistence |
| `CONFIG_HOTSPOT_R2` | 454-491 | Hotspot 2.0 QoS Map |
| `UNALIGNMENT_SUPPORT` | 209-219, 406-416 | 非对齐访问处理 |
| `CONFIG_STA_SUPPORT` | 327-328, 381-394, 625-707, 824-866, 894-949, 1216-1222, 1232-1233, 1383-1388, 1458-1472, 1830 | STA 模式处理 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | 1192-1204, 1237-1238, 1442, 1510-1517 | FW Offload 速率控制 |
| `WAPP_SUPPORT` | 1240, 1263-1298, 5117-5120 | WAPP 扩展支持 |
| `DPP_SUPPORT` | 1241-1315 | DPP（Device Provisioning Protocol） |
| `FTM_SUPPORT` | 1247-1331 | FTM（Fine Timing Measurement） |
| `DOT11K_RRM_SUPPORT` | 1355-1391 | RRM（Radio Resource Management） |
| `WDS_SUPPORT` | 363-367 | WDS 模式 |
| `ZERO_PKT_LOSS_SUPPORT` | 1550-1610 | 零丢包切换 |
| `VHT_TXBF_SUPPORT` | 1623-1631 | VHT 波束赋形 |
| `MT_MAC` | 1498-1503 | MTK MAC 硬件寄存器操作 |
| `BW_VENDOR10_CUSTOM_FEATURE` | 1045-1047 | 供应商自定义 BW 同步 |

---

## 锁操作行号

| 行号（action.c） | 操作 | 类型 |
|---|---|---|
| _action.c 内无显式锁操作_ | | |
| `mlme.c:1287,1298` | `NdisAcquireSpinLock(mlme_lock)` / `NdisReleaseSpinLock` | spin lock |
| `mlme.c:1971,1977,1983` | `mt_rcu_read_lock()` / `mt_rcu_read_unlock()` | RCU read lock |
| `mlme.c:1336` | `NdisAcquireSpinLock(&(Queue->Lock))` | Queue spin lock |

（action.c 中 lock 操作主要在调用者 `MlmeHandler` 中）

---

## 内存操作行号（action.c 内）

| 行号 | 操作 | 说明 |
|---|---|---|
| 172 | `NdisZeroMemory(&Frame, ...)` | 清零 ADDBA 帧 |
| 206 | `chip_do_extra_action` | 通过 ops 查询硬件 |
| 213-215 | `NdisMoveMemory` | UNALIGNMENT 处理 BA_PARM |
| 222-224 | `MakeOutgoingFrame` | 组帧 |
| 232-241 | `MakeOutgoingFrame` | DOT11_EHT_BE ADDBA 扩展 IE |
| 278 | `NdisZeroMemory(&Frame, ...)` | 清零 DELBA 帧 |
| 308-310 | `MakeOutgoingFrame` | 组帧 DELBA |
| 342 | `NdisZeroMemory(&ADDframe, ...)` | 清零 ADDBA 响应帧 |
| 410-412 | `NdisMoveMemory` | UNALIGNMENT 处理 |
| 419-421 | `MakeOutgoingFrame` | 组帧 ADDBA 响应 |
| 432-437 | `MakeOutgoingFrame` | DOT11_EHT_BE ADDBA 扩展 IE |
| 522-524 | `NdisMoveMemory` | 移除 HTC 字段 |
| ... | `MlmeAllocateMemory`/`MlmeFreeMemory` | 多次分配/释放 |

---

## 循环行号（action.c 内）

| 行号 | 类型 | 边界条件 |
|---|---|---|
| 725-761 | `for (k=0; k<7; k++)` | 7 个 regulatory class |
| 730-749 | `for (i=0; i<EventANo; i++)` | trigger event 表 |
| 733-737 | `for (j=0; j<idx; j++)` | 去重 channel 列表 |
| 1082-1083 | `for (i=0; i<(pIntolerantReport->Len-1); i++)` | Intolerant channel 列表 |
| 1099-1112 | `for (i=0; i<(pIntolerantReport->Len-1); i++)` | 检查影响信道范围 |
| 1160-1161 | `for (apidx=0; apidx<BssidNum; apidx++)` | 广播 BSS2040 Coexistence |
| 1585-1589 | `for (i=0; i<3; i++)` | ZeroLoss STA 搜索 |

---

## 函数指针/ops 调用

| 位置（action.c） | 调用 | 注册点 |
|---|---|---|
| 205 | `chip_do_extra_action(pAd, NULL, NULL, CHIP_EXTRA_ACTION_ADDBA_SSN, ...)` | chip ops → 闭源 `.ko` 边界 |
| 206 | `chip_get_tid_sn(pAd, ...)` | chip ops → 闭源 `.ko` 边界 |
| 1499 | `AsicSetSMPS(pAd, pEntry->wcid, 1)` | 硬件寄存器写入 → 闭源 `.ko` 边界 |
| 1503 | `AsicSetSMPS(pAd, pEntry->wcid, 0)` | 同上 |
| 1200 | `RAParamUpdate(pAd, entry, &rRaParam)` | FW offload 命令 → 闭源 `.ko` 边界 |
| 1515 | `RAParamUpdate(pAd, pEntry, &rRaParam)` | FW offload 命令 → 闭源 `.ko` 边界 |
| 1619 | `RAParamUpdate(pAd, pEntry, &rRaParam)` | FW offload 命令 → 闭源 `.ko` 边界 |
| 243 | `MiniportMMRequest(pAd, ...)` | 发送管理帧 → 闭源 `.ko` 边界 |
| 311 | `MiniportMMRequest(pAd, ...)` | 同上 |
| 441 | `MiniportMMRequest(pAd, ...)` | 同上 |
| 486 | `MiniportMMRequest(pAd, ...)` | 同上 |
| 616 | `MiniportMMRequest(pAd, ...)` | 同上 |
| 700 | `MiniportMMRequest(pAd, ...)` | 同上 |
| 886 | `MiniportMMRequest(pAd, ...)` | 同上 |
| 1428 | `MiniportMMRequest(pAd, ...)` | 同上 |
| 1662 | `MiniportMMRequest(pAd, ...)` | 同上 |
| 1793 | `MiniportMMRequest(pAd, ...)` | 同上 |
| 1863 | `MiniportMMRequest(pAd, ...)` | 同上 |
| 1905 | `MiniportMMRequest(pAd, ...)` | 同上 |
| 1971 | `mt_rcu_read_lock()` / `rcu_dereference` | RCU 原语 → 内核边界 |

---

## 区间 [1-2021] 汇总

由于 `action.c` 全文 2021 行已读完，以下为全文件汇总：

### 条件编译宏出现位置
见上方"条件编译宏出现位置汇总"表，共约 30 个不同宏，在 `action.c` 中出现约 50 处。

### 新发现函数名
- `PeerSpectrumAction` — `spectrum.c:2053`
- `PeerPublicAction` 调用的子函数全部（见编号-6 展开）
- `PeerRMAction` 调用的 `RRM_PeerMeasureRepAction` 等（闭源或 `rt_rrm.c`）
- `FT_FtAction` — `feature/ft/ft.c`
- `PMF_PeerAction` — `security/pmf/pmf.c`
- `PeerWNMAction` — 可能闭源
- `peer_twt_action`、`mlme_twt_*` — 可能闭源
- `QoS_PeerRobust_AV_Action`、`Peer_Vendor_Spec_Action`、`Peer_DABS_Cfg_Timeout` — 可能闭源

### 函数指针/ops 调用
见上方"函数指针/ops 调用"表

### 锁操作行号
见上方"锁操作行号"表

### 内存操作行号
见上方"内存操作行号"表

### 循环行号
见上方"循环行号"表

---

## 最后汇总

### 1. 调用链总条数

共追溯 **16 条独立调用链**（编号 1-16）：
1. 帧接收入口（cfg80211 → 驱动）
2. MlmeHandler 任务调度
3. MsgTypeSubst 帧→状态机映射
4. ActionStateMachineInit 注册表
5. StateMachinePerformAction 状态机分发
6. PeerPublicAction 分发（含 8+ 个子路径）
7. PeerBAAction（BA 协议）
8. PeerHTAction（HT 控制）
9. PeerRMAction（无线资源管理）
10. PeerProtectEHTAction（EHT 保护帧）
11. PeerSpectrumAction（跨文件，spectrum.c）
12. 辅助函数（ActHeaderInit, InsertActField, MlmeInvalidAction 等）
13. mlme_send_addba_resp
14. MlmeADDBAAction
15. MlmeDELBAAction
16. PeerVHTAction

### 2. 涉及文件清单

| 文件路径 | 说明 |
|---|---|
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/action.c` | 主要追溯文件，2021 行 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/mlme.c` | MlmeHandler, MsgTypeSubst, StateMachinePerformAction |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/spectrum.c` | PeerSpectrumAction |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp_def.h` | MAX_PEER_CATE_MSG 等宏定义 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h` | ActMachine 声明 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/action.h` | action.c 函数声明 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/cfg80211/cfg80211_rx.c` | 内核→驱动的帧入口 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_data.c` | SUBTYPE_ACTION 处理路径 |

### 3. 有条件声明无定义的函数名

以下函数在 `ActionStateMachineInit` 中注册（`action.c` 中引用），但定义不在本文件中，可能位于闭源 `.ko` 或个人名在其他源文件：

| 函数名 | 状态 |
|---|---|
| `PeerSpectrumAction` | 定义在 `spectrum.c:2053`（已确认） |
| `FT_FtAction` | 定义在 `feature/ft/ft.c`（已确认） |
| `PMF_PeerAction` | 定义在 `security/pmf/pmf.c`（已确认） |
| `PeerWNMAction` | 未在开源代码中找到定义 |
| `peer_twt_action` | 未在开源代码中找到定义 |
| `mlme_twt_teradown_action` | 未在开源代码中找到定义 |
| `mlme_twt_resume_info_action` | 未在开源代码中找到定义 |
| `mlme_twt_handle_btwt_join_action` | 未在开源代码中找到定义 |
| `mlme_twt_wait_ack_action` | 未在开源代码中找到定义 |
| `twtMlmeSetupAction` | 未在开源代码中找到定义 |
| `QoS_PeerRobust_AV_Action` | 未在开源代码中找到定义 |
| `Peer_Vendor_Spec_Action` | 未在开源代码中找到定义 |
| `Peer_DABS_Cfg_Timeout` | 未在开源代码中找到定义 |
| `RRM_PeerMeasureRepAction` | 未在开源代码中找到定义 |
| `RRM_PeerNeighborReqAction` | 未在开源代码中找到定义 |
| `RRM_PeerMeasureReqAction` | 未在开源代码中找到定义 |
| `ReceiveGASInitReq / ReceiveGASCBReq / ReceiveGASCBResp` | 未在开源代码中找到定义 |
| `ReceiveFTMReq` | 未在开源代码中找到定义 |
| `nt2lm_peer_t2lm_req_action` | 未在开源代码中找到定义 |

### 4. 条件编译宏出现位置汇总

见上方完整表格，共约 30 个不同宏，50+ 处出现位置。

### 5. 所有函数指针注册位置和调用位置

**注册位置**：`action.c:62-124` — `ActionStateMachineInit` 中通过 `StateMachineSetAction` 注册所有 handler 函数到 `pAd->Mlme.ActFunc` 表中。

**调用位置**：`mlme.c:1432-1433` — `StateMachinePerformAction` 从 `ActFunc` 表索引并调用。

### 6. 所有返回值没被检查的地方

| 位置 | 函数调用 | 返回值类型 | 未检查的原因 |
|---|---|---|---|
| `action.c:67-124` | `StateMachineInit` | `VOID` | 正常（VOID） |
| `action.c:68-124` | `StateMachineSetAction` | `VOID` | 正常（VOID） |
| `action.c:205` | `chip_do_extra_action` | — | ops 调用，有源码 |
| `action.c:243` | `MiniportMMRequest` | `NDIS_STATUS` | 发送管理帧，错误被忽略 |
| `action.c:311` | `MiniportMMRequest` | `NDIS_STATUS` | 同上 |
| `action.c:441` | `MiniportMMRequest` | `NDIS_STATUS` | 同上 |
| `action.c:486` | `MiniportMMRequest` | `NDIS_STATUS` | 同上 |
| `action.c:616` | `MiniportMMRequest` | `NDIS_STATUS` | 同上 |
| `action.c:700` | `MiniportMMRequest` | `NDIS_STATUS` | 同上 |
| `action.c:886` | `MiniportMMRequest` | `NDIS_STATUS` | 同上 |
| `action.c:1428` | `MiniportMMRequest` | `NDIS_STATUS` | 同上 |
| `action.c:1662` | `MiniportMMRequest` | `NDIS_STATUS` | 同上 |
| `action.c:1793` | `MiniportMMRequest` | `NDIS_STATUS` | 同上 |
| `action.c:1863` | `MiniportMMRequest` | `NDIS_STATUS` | 同上 |
| `action.c:1905` | `MiniportMMRequest` | `NDIS_STATUS` | 同上 |
| `action.c:1515` | `RAParamUpdate` | — | FW offload，有源码 |
| `action.c:1619` | `RAParamUpdate` | — | FW offload，有源码 |

### 7. 所有错误被静默消耗的地方

| 位置（action.c） | 路径 | 错误条件 | 处理方式 |
|---|---|---|---|
| 153-154 | `MlmeADDBAAction` | Sanity 校验失败 | return（静默） |
| 157-161 | `MlmeADDBAAction` | pEntry 为 NULL | 日志 + return |
| 165-169 | `MlmeADDBAAction` | pEntry->wdev 为 NULL | 日志 + return |
| 174-178 | `MlmeADDBAAction` | 内存分配失败 | 日志 + return |
| 182-187 | `MlmeADDBAAction` | PMF 端口未安全 | 日志 + free + return |
| 274-275 | `MlmeDELBAAction` | Sanity 校验失败 | return |
| 280-284 | `MlmeDELBAAction` | 内存分配失败 | 日志 + return |
| 288-293 | `MlmeDELBAAction` | pEntry/wdev 为 NULL | 日志 + free + return |
| 334-335 | `mlme_send_addba_resp` | Sanity 校验失败 | return |
| 337-340 | `mlme_send_addba_resp` | 内存分配失败 | 日志 + return |
| 346-351 | `mlme_send_addba_resp` | pEntry 为 NULL | 日志 + free + return |
| 370-376 | `mlme_send_addba_resp` | apidx 越界 | 日志 + free + return |
| 383-388 | `mlme_send_addba_resp` | pStaCfg 为 NULL | 日志 + free + return |
| 462-468 | `MlmeQOSAction` | 内存分配失败 | 日志 + return |
| 1230-1251 | `PeerPublicAction` | ACTION_WIFI_DIRECT default | break（静默） |
| 1359-1362 | `PeerRMAction` | WCID/Entry/wdev 无效 | return（静默） |
| 1367-1368 | `PeerRMAction` | RRM 未启用 | return（静默） |
| 1444-1452 | `PeerHTAction` | WCID/Entry 无效 | 日志 + return |
| 1556-1557 | `PeerVHTAction` | WCID 无效 | return（静默） |
| 1565-1567 | `PeerVHTAction` | pEntry 为 NULL | return（静默） |
| 1745-1755 | `SendSMPSAction` | WCID/Entry 无效 | 日志 + return |
| 1759-1762 | `SendSMPSAction` | 内存分配失败 | 日志 + return |
| 1765-1769 | `SendSMPSAction` | wdev 为空 | free + 日志 + return |

### 8. 当前调用链涉及的其他模块名称

| 模块 | 说明 |
|---|---|
| cfg80211（内核） | 内核管理帧接口 |
| MTK 闭源 `.ko` | MiniportMMRequest、AsicSetSMPS、chip_do_extra_action、RAParamUpdate |
| MTK FW（固件） | FW offload 速率控制命令 |
| RCU（内核） | mt_rcu_read_lock/unlock |
| TWT | 目标唤醒时间（DOT11_HE_AX + WIFI_TWT_SUPPORT） |
| FTM | Fine Timing Measurement（测距） |
| DPP | Device Provisioning Protocol（Wi-Fi Easy Connect） |
| WNM | Wireless Network Management（802.11v） |
| PMF | Protected Management Frames（802.11w） |
| FT | Fast Transition / Fast Roaming（802.11r） |
| RRM | Radio Resource Management（802.11k） |
| GAS | Generic Advertisement Service（802.11u） |
| EPCS | Emergency Preparedness Communications Service |
| EHT/MLO | 802.11be 多链路操作 |
| Hotspot 2.0 | QoS Map（CONFIG_HOTSPOT_R2） |
| MSCS | Mirrored Stream Classification Service |
| WAPP | MediaTek WAPP 扩展 |
| VHT-TXBF | VHT 波束赋形 |

---

## 备注

1. **`ActionFrameAction` 不存在**：该函数名在当前代码库的所有源文件、头文件、Makefile 和配置文件中均未定义。可能属于旧版本驱动（预处理重命名、重构消除），或是外部闭源 `.ko` 模块中的导出符号。

2. **实际入口函数**：action 帧处理的真正入口是 `ActionStateMachineInit`（action.c:62）注册的状态机 + `MlmeHandler`（mlme.c:1268）的任务调度框架。所有 action 帧处理通过 `StateMachinePerformAction` 在运行时根据 category 字段动态分发。

3. **所有 MiniportMMRequest 调用的返回值均未检查**：共 15+ 处调用，无论发送成功失败，调用者都不做处理。

4. **所有 return 错误路径都是静默消耗**：没有一处错误路径向上报告或触发恢复机制。
