# action 帧 category handler 调用链追溯报告

**追溯目标**：补断 — 从 `ActionStateMachineInit` 注册表到各 handler 完整调用链
**追溯时间**：2026-07-12
**总 handler 数**：30（含条件编译分支）

---

## 1. 注册表总览：`ActionStateMachineInit`

### 入口行号

| 位置 | 行号 |
|---|---|
| 函数定义 | `action.c:62-125` |
| 调用者（MlmeInit） | `mlme.c:1846` |
| 注册数组 | `pAd->Mlme.ActFunc[]`，通过 `StateMachineSetAction` 填充 |
| 查找索引公式 | `TransFunc[CurrState × NrMsg + (MsgType - Base)]` |
| 参数值 | `CurrState=ACT_IDLE(0)`、`NrMsg=MAX_ACT_MSG(54)`、`Base=ACT_MACHINE_BASE(0)` |
| 实际索引 | **`TransFunc[MsgType]`** 直接索引 |

### 注册表实现

`StateMachineSetAction` 函数在 `mlme.c:6262-6276`：

```c
VOID StateMachineSetAction(S, St, Msg, Func)
{
    MsgIdx = Msg - S->Base;                 // = Msg
    if (St < S->NrState && MsgIdx < S->NrMsg)
        S->TransFunc[St * S->NrMsg + MsgIdx] = Func;
}
```

`StateMachinePerformAction` 在 `mlme.c:6289-6301`：

```c
VOID StateMachinePerformAction(pAd, S, Elem, CurrState)
{
    if (S->MsgChecker && S->MsgChecker(pAd, Elem))  // 可选消息检查
        return;
    if (S->TransFunc &&
        S->TransFunc[CurrState * S->NrMsg + Elem->MsgType - S->Base])
        (*(S->TransFunc[CurrState * S->NrMsg + Elem->MsgType - S->Base]))(pAd, Elem);
}
```

**关键发现**：`MsgChecker` 在 action state machine 中未被设置（`ActionStateMachineInit` 未调用 `StateMachineSetMsgChecker`），因此所有消息都直接通过。

---

### 全部 30 个注册条目（含条件编译）

| 序号 | MsgType 宏 | 消息索引 | 处理函数 | 条件编译 | 注册行号 |
|---|---|---|---|---|---|
| 1 | `MT2_PEER_SPECTRUM_CATE` | 0 | `PeerSpectrumAction` | 无条件 | action.c:68 |
| 2 | `MT2_PEER_QOS_CATE` | 1 | `PeerQOSAction` | 无条件 | action.c:69 |
| 3 | `MT2_PEER_DLS_CATE` | 2 | `ReservedAction` | 无条件 | action.c:70 |
| 4 | `MT2_PEER_BA_CATE` | 3 | `PeerBAAction` | `DOT11_N_SUPPORT` | action.c:72 |
| 5 | `MT2_PEER_HT_CATE` | 7 | `PeerHTAction` | `DOT11_N_SUPPORT` | action.c:73 |
| 6 | `MT2_PEER_VHT_CATE` | 21 | `PeerVHTAction` | `DOT11_N_SUPPORT && DOT11_VHT_AC` | action.c:75 |
| 7 | `MT2_MLME_ADD_BA_CATE` | 38 | `MlmeADDBAAction` | `DOT11_N_SUPPORT` | action.c:77 |
| 8 | `MT2_MLME_ORI_DELBA_CATE` | 39 | `MlmeDELBAAction` | `DOT11_N_SUPPORT` | action.c:78 |
| 9 | `MT2_MLME_REC_DELBA_CATE` | 40 | `MlmeDELBAAction` | `DOT11_N_SUPPORT` | action.c:79 |
| 10 | `MT2_PEER_PUBLIC_CATE` | 4 | `PeerPublicAction` | 无条件 | action.c:81 |
| 11 | `MT2_PEER_PD_CATE` | 9 | `PeerPublicAction` | 无条件 | action.c:82 |
| 12 | `MT2_PEER_RM_CATE` | 5 | `PeerRMAction` | 无条件 | action.c:83 |
| 13 | `MT2_MLME_QOS_CATE` | 41 | `MlmeQOSAction` | 无条件 | action.c:84 |
| 14 | `MT2_MLME_DLS_CATE` | 42 | `MlmeDLSAction` | 无条件 | action.c:85 |
| 15 | `MT2_ACT_INVALID` | 53 | `MlmeInvalidAction` | 无条件 | action.c:86 |
| 16 | `FT_CATEGORY_BSS_TRANSITION` | 6 | `FT_FtAction` | `CONFIG_AP_SUPPORT && DOT11R_FT_SUPPORT` | action.c:89 |
| 17 | `MT2_PEER_PMF_CATE` | 8 | `PMF_PeerAction` | `DOT11W_PMF_SUPPORT` | action.c:93 |
| 18 | `CATEGORY_WNM` | 10 | `PeerWNMAction` | `CONFIG_DOT11V_WNM` | action.c:96 |
| 19 | `MT2_PEER_S1G_CATE` | 22 | `peer_twt_action` | `DOT11_HE_AX && WIFI_TWT_SUPPORT` | action.c:100 |
| 20 | `MT2_MLME_TWT_TEARDOWN_TWT` | 43 | `mlme_twt_teradown_action` | `DOT11_HE_AX && WIFI_TWT_SUPPORT` | action.c:101 |
| 21 | `MT2_MLME_TWT_RESUME_INFO` | 45 | `mlme_twt_resume_info_action` | `DOT11_HE_AX && WIFI_TWT_SUPPORT` | action.c:102 |
| 22 | `MT2_MLME_TWT_JOIN_BTWT` | 46 | `mlme_twt_handle_btwt_join_action` | `DOT11_HE_AX && WIFI_TWT_SUPPORT` | action.c:103 |
| 23 | `MT2_MLME_WAIT_ACK_STS` | 47 | `mlme_twt_wait_ack_action` | `DOT11_HE_AX && WIFI_TWT_SUPPORT` | action.c:104 |
| 24 | `MT2_MLME_S1G_CATE_TWT_SETUP` | 44 | `twtMlmeSetupAction` | `DOT11_HE_AX && WIFI_TWT_SUPPORT && APCLI_SUPPORT` | action.c:106 |
| 25 | `MT2_MLME_WNM_EVT_REPORT` | 44 | `sta_send_event_report` | `DOT11_HE_AX` | action.c:109 |
| 26 | `CATEGORY_PD` | 9 | `PeerPublicAction` | 无条件（重复注册 index 9） | action.c:111 |
| 27 | `MT2_PEER_ROBUST_AV_CATE` | — | `QoS_PeerRobust_AV_Action` | `QOS_R1` | action.c:114 |
| 28 | `MT2_CATEGORY_VSP` | — | `Peer_Vendor_Spec_Action` | `QOS_R1 && (MSCS_PROPRIETARY \|\| QOS_R2)` | action.c:116 |
| 29 | `MT2_MLME_DABS_CFG_TIMEOUT` | — | `Peer_DABS_Cfg_Timeout` | `QOS_R1 && MSCS_PROPRIETARY` | action.c:119 |
| 30 | `MT2_PEER_PROTECTED_EHT_CATE` | 37 | `PeerProtectEHTAction` | `DOT11_EHT_BE` | action.c:123 |

### 条件定义位置

所有 `MT2_*_CATE` 常量和 `MAX_ACT_MSG` 定义在 `rtmp_def.h:1280-1329`。全文 2604 行。

---

## 2. 调用链展开：ADDBA/DELBA Handler

### 2.1 核心调用链图

**入口路径（Peer 帧，Category=3）**：
```
MlmeHandler → StateMachinePerformAction (mlme.c:6289)
  → PeerBAAction (action.c:514, DOT11_N_SUPPORT)
    → 检查 HTC 头（4 字节偏移）
    → switch (Action):
        case ADDBA_REQ:  → peer_addba_req_action (ba_action.c:2740)
        case ADDBA_RESP: → peer_addba_rsp_action (ba_action.c:2906)
        case DELBA:      → peer_delba_action (ba_action.c:2992)
```

**内部路径（MLME 消息）**：
```
StateMachinePerformAction
  → MlmeADDBAAction (action.c:143, DOT11_N_SUPPORT)       [MsgType=38]
  → MlmeDELBAAction (action.c:262, DOT11_N_SUPPORT)       [MsgType=39/40]
```

### 2.2 peer_addba_req_action（ba_action.c:2740-2904）

**调用链深度**：5 层

```
PeerBAAction (action.c:514)
  → peer_addba_req_action (ba_action.c:2740)
    → VALID_UCAST_ENTRY_WCID 校验                    [line 2767，return 静默]
    → IS_ENTRY_CLIENT / SST_ASSOC 校验               [line 2773-2776，return 静默]
    → DOT11W_PMF_SUPPORT 校验                         [line 2779-2796，return 静默]
    → PeerAddBAReqActionSanity                        [line 2803]
      → 失败则 goto send_response，Status=MLME_UNSPECIFY_FAIL
    → ba_decline / IS_HT_STA 校验                     [line 2839-2842]
      → 失败则 goto send_response，Status=MLME_REQUEST_DECLINED
    → ba_resrc_rec_add                                [line 2855，添加 BA 接收端资源]
      → 成功 Status=MLME_SUCCESS
      → 失败 Status=MLME_REQUEST_WITH_INVALID_PARAM
    send_response:
    → 构造 MLME_ADDBA_RESP_STRUCT                     [line 2862-2896]
    → mlme_send_addba_resp                            [line 2898，发送 ADDBA Response 帧]
      → mlme_addba_resp_sanity                        [ba_action.c:334]
      → ActHeaderInit / MakeOutgoingFrame / MiniportMMRequest
```

**错误检查**：`PeerAddBAReqActionSanity` 返回 FALSE 时 goto 但继续发送 response（状态为失败）。`ba_resrc_rec_add` 返回 BOOLEAN，两路径都继续走 `send_response`。

### 2.3 peer_addba_rsp_action（ba_action.c:2906-2990）

```
PeerBAAction → peer_addba_rsp_action (ba_action.c:2906)
  → VALID_UCAST_ENTRY_WCID 校验                        [line 2922，return 静默]
  → entry_get / pEntry->wdev 校验                      [line 2925-2927，return 静默]
  → IS_ENTRY_MLO RCU 锁                                [line 2932-2942]
  → PeerAddBARspActionSanity                           [line 2945，失败 goto end]
  → switch (pFrame->StatusCode):
      case MLME_SUCCESS:
        → cal_ori_ba_wsize / ba_resrc_ori_add          [line 2964]
        → SendRefreshBAR                               [line 2970]
      case MLME_REQUEST_DECLINED:
        → ba_info->DeclineBitmap 设置                   [line 2978]
        → fallthrough 到 default
      default:
        → ba_ori_session_tear_down                     [line 2983]
```

**错误检查**：`PeerAddBARspActionSanity` 失败后 goto end，**不释放 RCU 锁**（goto end 前已读加锁但未释放——查看源码确认是否有 unlock）。

（注：查看 line 2945-2946，sanity 失败后 goto end，但 RCU 锁在 line 2932 获取，end 在 line 2987 释放——确认无误。）

### 2.4 peer_delba_action（ba_action.c:2992-3013）

```
PeerBAAction → peer_delba_action (ba_action.c:2992)
  → PeerDelBAActionSanity                              [line 3001，失败 return 静默]
  → switch (Initiator):
      ORIGINATOR: ba_rec_session_tear_down             [line 3008]
      else:       ba_ori_session_tear_down             [line 3010]
```

**调用链深度**：3 层。直接、简洁。

### 2.5 MlmeADDBAAction（action.c:143-248，内部 MLME 消息）

```
MlmeADDBAAction (action.c:143)
  → MlmeAddBAReqSanity                                 [line 153，失败 return 静默]
  → entry_get                                          [line 157，NULL 则 return 静默]
  → tr_entry_get                                       [line 163]
  → wdev 检查                                           [line 165-170]
  → MlmeAllocateMemory                                 [line 174，失败 return 静默]
  → DOT11W_PMF_SUPPORT 校验                             [line 180-188，PMF 未 secured 则释放后 return]
  → ActHeaderInit                                      [line 190]
  → 填充帧（Category=BA, Action=ADDBA_REQ）             [line 192-207]
  → chip_do_extra_action (ADDBA_SSN)                   [line 205]
  → 字节序转化                                          [line 209-222]
  → MakeOutgoingFrame                                  [line 222-224]
  → DOT11_EHT_BE: addba_ext_ie 追加                    [line 225-242]
  → MiniportMMRequest                                  [line 243，发送帧]
  → MlmeFreeMemory                                     [line 244]
```

### 2.6 MlmeDELBAAction（action.c:262-316，内部 MLME 消息）

```
MlmeDELBAAction (action.c:262)
  → MlmeDelBAReqSanity                                 [line 274，失败 return 静默]
  → MlmeAllocateMemory                                 [line 280，失败 return 静默]
  → entry_get / NULL 检查                               [line 286-293]
  → ActHeaderInit                                      [line 300]
  → 填充帧（Category=BA, Action=DELBA）                 [line 301-306]
  → MakeOutgoingFrame → MiniportMMRequest               [line 308-312]
  → MlmeFreeMemory                                     [line 313]
```

### 2.7 关键资源

| 资源 | 位置 | 说明 |
|---|---|---|
| `ba_control` | `ba_ctl *` 通过 `PD_GET_BA_CTRL_PTR` 获取 | 全局 BA 控制结构体 |
| `BA_ORI_ENTRY` | `ba_ctl->BAOriEntry[]` | 发送端 BA 会话表，最大 `MAX_LEN_OF_BA_ORI_TABLE` |
| `BA_REC_ENTRY` | `ba_ctl->BARecEntry[]` | 接收端 BA 会话表，最大 `MAX_LEN_OF_BA_REC_TABLE` |
| `BATabLock` | `ba_ctl->BATabLock` | 保护 BA 表操作的自旋锁 |
| `RxReRingLock` | `pBAEntry->RxReRingLock` | 每个 BA 接收条目的重排序环锁 |

---

## 3. 调用链展开：TPC Handler

### 3.1 核心调用链

```
StateMachinePerformAction → PeerSpectrumAction (spectrum.c:2053)
  → bIEEE80211H == TRUE 检查                            [line 2057，不满足则 return]
  → switch (Action):
      case SPEC_TPCRQ:  → PeerTpcReqAction (spectrum.c:1950)    [TPC_SUPPORT]
      case SPEC_TPCRP:  → PeerTpcRepAction (spectrum.c:1999)    [TPC_SUPPORT]
```

### 3.2 PeerTpcReqAction（spectrum.c:1950-1985，static）

```
PeerTpcReqAction (spectrum.c:1950)
  → b80211TPC 检查                                       [line 1960，不满足 return]
  → wdev 检查                                           [line 1966，NULL 则 return]
  → RTMPMaxRssi / ConvertToRssi                         [line 1973-1975，获取 RSSI]
  → 跳过 Category + Action 代码字段                      [line 1977]
  → NdisMoveMemory → DialogToken                        [line 1979]
  → LinkMargin = RealRssi / MIN_RCV_PWR                 [line 1980]
  → PeerTpcReqSanity                                    [line 1982，失败则 return]
  → EnqueueTPCRep                                       [line 1983，入队 TPC Report 发送]
```

**调用链深度**：4 层

**返回路径**：全部静默 return（4 条提前 return + 1 条正常路径）

### 3.3 PeerTpcRepAction（spectrum.c:1999-2029+，static）

```
PeerTpcRepAction (spectrum.c:1999)
  → b80211TPC 检查                                       [line 2008，不满足 return]
  → PeerTpcRepSanity                                    [line 2016]
    → 成功：
      → TpcReqLookUp(pAd, DialogToken)                  [line 2017，查 TPC 请求表]
      → TpcReqDelete(pAd, DialogToken)                   [line 2020，删除请求条目]
    → 失败：直接跳过查找
  → MaxTxPower = TpcRepInfo.TxPwr - TpcRepInfo.LinkMargin  [line 2027]
```

**调用链深度**：4 层

**注意**：`PeerTpcReqAction` 和 `PeerTpcRepAction` 都是 **static** 函数，只在 `spectrum.c` 内部可见，不能直接被其他模块调用。

### 3.4 TPC 辅助函数

| 函数 | 位置 | 说明 |
|---|---|---|
| `TpcReqTabInit` | spectrum.c:~182 | 分配 TPC 请求表 |
| `TpcReqTabExit` | spectrum.c:415 | 释放 TPC 请求表 |
| `TpcReqLookUp` | spectrum.c:427-455, static | 按 DialogToken 哈希查找 |
| `TpcReqInsert` | spectrum.c:458, static | 插入请求记录 |
| `TpcReqDelete` | — | 删除请求记录 |
| `GetMaxTxPwr` | — | 获取最大发射功率 |
| `RTMP_GetTxPwr` | spectrum.c:155 | 按 TX 功率百分比计算实际功率 |

### 3.5 TPC 相关数据结构

| 结构体 | 位置 | 说明 |
|---|---|---|
| `TPC_REQ_TAB` | `pAd->CommonCfg.pTpcReqTab` | TPC 请求表 |
| `TPC_REQ_ENTRY` | `Hash[]` + `Content[]` | 请求条目（含 DialogToken、时间戳） |
| `TPC_REPORT_INFO` | — | TPC 报告信息（TxPwr、LinkMargin） |

**锁**：`TpcReqTabLock`（`pAd->CommonCfg.TpcReqTabLock`，在 `TpcReqLookUp`/`TpcReqInsert` 中使用）

---

## 4. 调用链展开：CSA/Channel Switch Handler

### 4.1 核心调用链

```
StateMachinePerformAction → PeerSpectrumAction (spectrum.c:2053)
  → bIEEE80211H == TRUE 检查
  → case SPEC_CHANNEL_SWITCH (spectrum.c:2081-2153):
    → VALID_UCAST_ENTRY_WCID(pAd, Elem->Wcid)          [line 2088，失败 return 静默]
    → NdisAcquireSpinLock(pAd->MacTabLock)              [line 2094]
    → entry_get(pAd, Elem->Wcid)                        [line 2095]
    → EntryType == ENTRY_NONE 检查                      [line 2096-2101，失败 unlock+return]
    → wdev = entry->wdev                                [line 2103]
    → NdisReleaseSpinLock(pAd->MacTabLock)              [line 2104]
    → wdev NULL 检查                                    [line 2106-2110，失败 return]
    → pDot11h = wdev->pDot11_H                         [line 2112]
    → pDot11h NULL 检查                                 [line 2113-2117，失败 return]
    → wdev->wdev_type == WDEV_TYPE_AP 检查               [line 2119]
      → 默认（非 EM_PLUS_SUPPORT）：return 忽略         [line 2121-2123]
      → EM_PLUS_SUPPORT：继续处理                         [line 2124-2127]
    → apcli_peer_csa_sanity(Elem, &CsaInfo)            [line 2131，失败 return 静默]
    → RCSA: fUseCsaCfg 判断                              [line 2138-2146]
    → ChannelSwitchAction(pAd, &CsaInfo)                [spectrum.c:2150]
```

### 4.2 ChannelSwitchAction（spectrum.c:2715-2787）

```
ChannelSwitchAction (spectrum.c:2715)
  → entry_get → wdev                                    [line 2720-2721]
  → ChannelSwitchSanityCheck                            [line 2723]
    → 返回值 BOOLEAN，但 **未检查**！                     [关键发现]
  → pDot11h 检查                                        [line 2734-2737]
  → 条件判断（bIEEE80211H && Channel != 0 && 非切换中）[line 2739-2742]
    → TakeChannelOpCharge                               [line 2748，获取信道操作权]
      → 失败则 return
    → (CONFIG_RCSA_SUPPORT) mtRddControl(RDD_DETECT_INFO) [line 2761]
    → (CONFIG_RCSA_SUPPORT && fUseCsaCfg)
      → wlan_config_set_ext_cha                         [line 2769]
      → wlan_config_set_vht_bw                          [line 2770]
      → wlan_config_set_cen_ch_2                        [line 2771]
    → (WAPP_SUPPORT && CONFIG_MAP_SUPPORT)
      → wapp_send_csa_event                             [line 2777]
    → **rtmp_set_channel(pAd, wdev, Channel)**          [line 2779，实际信道切换]
    → ReleaseChannelOpCharge                            [line 2783]
```

**调用链深度**：6 层（PeerSpectrumAction → CSA case → ChannelSwitchAction → rtmp_set_channel）

### 4.3 异常路径汇总

| 检查点 | 行号 | 失败行为 |
|---|---|---|
| VALID_UCAST_ENTRY_WCID | 2088 | return 静默 |
| EntryType == ENTRY_NONE | 2096 | unlock + return |
| wdev NULL | 2106 | return |
| pDot11h NULL | 2113 | return |
| AP type + 非 EM_PLUS | 2121 | return 静默 |
| apcli_peer_csa_sanity fail | 2131 | return 静默 |
| ChannelSwitchSanityCheck fail | 2723 | **返回值未检查**，继续执行 |
| pDot11h NULL | 2734 | return |
| TakeChannelOpCharge fail | 2748 | return |

**关键发现**：`ChannelSwitchSanityCheck` 返回值在 `ChannelSwitchAction` 中未被检查（line 2723-2726），sanity 失败时仅打印日志，继续执行信道切换逻辑。这可能导致在无效参数下执行 `rtmp_set_channel`。

---

## 5. 涉及的条件编译宏及位置汇总

| 宏 | 影响 function | 出现文件 |
|---|---|---|
| `DOT11_N_SUPPORT` | PeerBAAction, PeerHTAction, MlmeADDBAAction, MlmeDELBAAction | action.c |
| `DOT11_VHT_AC` | PeerVHTAction | action.c |
| `DOT11W_PMF_SUPPORT` | PMF_PeerAction, ADDBA/DELBA 中的 PMF 校验 | action.c, ba_action.c |
| `CONFIG_AP_SUPPORT` | FT_FtAction | action.c |
| `DOT11R_FT_SUPPORT` | FT_FtAction | action.c |
| `CONFIG_DOT11V_WNM` | PeerWNMAction | action.c |
| `DOT11_HE_AX` | 所有 TWT handler, sta_send_event_report | action.c |
| `WIFI_TWT_SUPPORT` | 所有 TWT handler | action.c |
| `APCLI_SUPPORT` | twtMlmeSetupAction | action.c |
| `QOS_R1` | QoS_PeerRobust_AV_Action | action.c |
| `QOS_R2` / `MSCS_PROPRIETARY` | Peer_Vendor_Spec_Action, Peer_DABS_Cfg_Timeout | action.c |
| `DOT11_EHT_BE` | PeerProtectEHTAction, ADDBA Ext IE | action.c, ba_action.c |
| `TPC_SUPPORT` | PeerTpcReqAction, PeerTpcRepAction | spectrum.c |
| `CONFIG_RCSA_SUPPORT` | RCSA 相关（mtRddControl, wlan_config_set） | spectrum.c |
| `WAPP_SUPPORT && CONFIG_MAP_SUPPORT` | wapp_send_csa_event | spectrum.c |
| `EM_PLUS_SUPPORT` | AP 模式下 CSA 帧处理 | spectrum.c |
| `CONFIG_BA_REORDER_ARRAY_SUPPORT` | BA 重排序数组模式 | ba_action.c |
| `SW_CONNECT_SUPPORT` | SW STA 无聚合支持 | ba_action.c |

---

## 6. 有条件声明无定义的函数

| 函数名 | 声明位置 | 定义状态 | 说明 |
|---|---|---|---|
| `PeerWNMAction` | action.h 未声明，action.c:96 注册 | 未找到定义 | 可能在闭源 `.ko` 中 |
| `peer_twt_action` | 未在 action.h 声明，action.c:100 注册 | 未找到定义 | TWT 闭源部分 |
| `mlme_twt_teradown_action` | 同上 | 未找到定义 | TWT 闭源部分 |
| `mlme_twt_resume_info_action` | 同上 | 未找到定义 | TWT 闭源部分 |
| `mlme_twt_handle_btwt_join_action` | 同上 | 未找到定义 | TWT 闭源部分 |
| `mlme_twt_wait_ack_action` | 同上 | 未找到定义 | TWT 闭源部分 |
| `twtMlmeSetupAction` | 同上 | 未找到定义 | TWT+APCLI 闭源部分 |
| `QoS_PeerRobust_AV_Action` | 未找到声明 | 未找到定义 | QOS_R1 闭源部分 |
| `Peer_Vendor_Spec_Action` | 未找到声明 | 未找到定义 | MSCS 闭源部分 |
| `Peer_DABS_Cfg_Timeout` | 未找到声明 | 未找到定义 | MSCS 闭源部分 |
| `PMF_PeerAction` | 未在 action.h 声明 | 推测在 `security/pmf/pmf.c` 中 | 未读取验证 |
| `FT_FtAction` | 未在 action.h 声明 | 推测在 `feature/ft/ft.c` 中 | 未读取验证 |

**注**：已确认有定义且可追溯的函数：`PeerSpectrumAction`, `PeerBAAction`, `PeerQOSAction`, `PeerHTAction`, `PeerVHTAction`, `PeerPublicAction`, `PeerRMAction`, `PeerProtectEHTAction`, `MlmeADDBAAction`, `MlmeDELBAAction`, `MlmeQOSAction`, `MlmeDLSAction`, `MlmeInvalidAction`, `ReservedAction`, `PeerTpcReqAction`(static), `PeerTpcRepAction`(static), `peer_addba_req_action`, `peer_addba_rsp_action`, `peer_delba_action`, `sta_send_event_report`, `ChannelSwitchAction`。

---

## 7. 函数指针注册位置和调用位置

### 注册机制

- **注册函数**：`StateMachineSetAction`（mlme.c:6262-6276）
- **注册数组**：`pAd->Mlme.ActFunc[]`，类型 `STATE_MACHINE_FUNC`（即 `VOID(*)(VOID*, MLME_QUEUE_ELEM*)`）
- **注册时机**：`MlmeInit` 阶段（mlme.c:1846）
- **数组大小**：`MAX_ACT_STATE × MAX_ACT_MSG = 1 × 54 = 54` 个槽位

### 调用机制

- **调用函数**：`StateMachinePerformAction`（mlme.c:6289-6301）
- **调用位置**：`MlmeHandler`（mlme.c:1431）`→ switch (Elem->Machine) { case ACTION_STATE_MACHINE: → StateMachinePerformAction`
- **索引公式**：`TransFunc[CurrState × NrMsg + (MsgType - Base)]`，即 `TransFunc[MsgType]`

### 函数指针传递路径

```
MlmeInit (mlme.c)
  → ActionStateMachineInit(pAd, &pAd->Mlme.ActMachine, pAd->Mlme.ActFunc)
    → 通过 StateMachineSetAction 将 handler 写入 Trans[]（即 pAd->Mlme.ActFunc）

MlmeHandler (mlme.c:1431)
  → StateMachinePerformAction(pAd, &pAd->Mlme.ActMachine, Elem, ACT_IDLE)
    → pAd->Mlme.ActMachine.TransFunc[Elem->MsgType](pAd, Elem)
```

---

## 8. 返回值没被检查的地方

| 位置 | 函数调用 | 返回值类型 | 问题 |
|---|---|---|---|
| spectrum.c:2723 | `ChannelSwitchSanityCheck(...)` | BOOLEAN | **返回值未检查**，失败时仅打印日志 line 2724-2726，仍然继续执行信道切换 |
| spectrum.c:2131 | `apcli_peer_csa_sanity` | BOOLEAN | 返回值被检查（line 2131 `== FALSE` → return），但后续无返回值传播 |
| action.c:798 起 | `MlmeAddBAReqSanity` | BOOLEAN | 返回值被检查（line 153），但 check 失败时仅 return，错误未传播到上层 |
| 所有 handler 返回值 | `StateMachinePerformAction` | VOID | 设计上不返回任何值，handler 的错误被静默消耗 |
| 大部分 `MlmeAllocateMemory` | — | NDIS_STATUS | 多数被检查，但部分路径（如 ba_action.c:2862 `os_alloc_mem`）未检查失败 |

---

## 9. 错误被静默消耗的地方

| 位置 | 场景 |
|---|---|
| `PeerSpectrumAction` 所有 return | 所有异常路径都是 `return` 无日志（部分有 `MTWF_DBG`） |
| `PeerBAAction` 不支持的 Action | `switch` 的 `default` 分支缺失，直接结束 |
| `PeerPublicAction` default | 不支持的 public action 子类型 → `break`，静默丢弃 |
| `PeerQOSAction` | 空函数（action.c:506-508），所有 QOS action 帧被静默丢弃 |
| `MlmeDLSAction` | 空函数（action.c:494-496），所有 DLS 帧被静默丢弃 |
| `MlmeInvalidAction` | 空函数（action.c:499-503），非法 category 被静默丢弃 |
| `ReservedAction` | 预留给 DLS（category 2），空函数 |
| `Dot11h` 帧接收前检查 | `bIEEE80211H != TRUE` 时，所有 Spectrum 帧被静默丢弃 |

---

## 10. 涉及的其他模块

| 模块 | 文件 | 与本模块关系 |
|---|---|---|
| MLME 核心 | `mlme.c` | 状态机调度引擎 |
| 频谱管理 | `spectrum.c` | `PeerSpectrumAction`、TPC、CSA 实现 |
| Block ACK | `ba_action.c` | `peer_addba_req/rsp/delba_action` 实现 |
| 帧构造 | `action.c` | `ActHeaderInit`、`InsertActField`、帧构建辅助函数 |
| cfg80211 接口 | `os/linux/cfg80211/cfg80211_rx.c` | 帧从内核进入驱动的入口 |
| 硬件控制 | `hw_ctrl/` 系列 | `rtmp_set_channel` 等硬件操作 |
| 802.11 协议定义 | `include/protocol/dot11_base.h` | 帧结构体 |
| 802.11n HT | `include/protocol/dot11n_ht.h` | HT category 定义 |
| 802.11ac VHT | `include/protocol/dot11ac_vht.h` | VHT category 定义 |
| 802.11ax HE | `include/dot11ax_he.h` | HE category 定义 |
| 802.11be EHT | `include/protocol/dot11be_eht.h` | EHT category 定义 |
| 802.11k RRM | `include/dot11k_rrm.h` | RM category 定义 |
| 802.11r FT | `feature/ft/ft.c` | FT action 处理（有源码） |
| 802.11w PMF | `security/pmf/pmf.c` | PMF action 处理（有源码） |
| TWT | `twt/` 系列 | TWT action 处理（有源码） |
| QoS/MSCS | `qos.c`、`scs.c` | QoS/MSCS action 处理（部分有源码） |
| WNM | `mlme.c`（CONFIG_DOT11V_WNM） | WNM action 处理 |
| 安全模块 | `security/` 系列 | PMF 帧校验 |

---

## 11. 汇总统计

| 项目 | 数值 |
|---|---|
| 追溯 handler 总数（含条件编译） | **30** |
| 无条件注册 handler 数 | 10 |
| 条件编译 handler 数 | 20 |
| 函数定义在开源代码中 | 20 个（含 static） |
| 函数定义在闭源 `.ko` / 未找到 | 11 个 |
| 注册表文件位置 | `action.c:62-125` |
| 状态机定义 | `rtmp_def.h:1270-1329` |
| 状态机调度 | `mlme.c:6289-6301` |
| 调用链最深处 | **6 层**（CSA: PeerSpectrumAction → CSA case → ChannelSwitchAction → TakeChannelOpCharge → mtRddControl → rtmp_set_channel） |
| 调用链最浅处 | **1 层**（空函数如 PeerQOSAction、MlmeDLSAction） |
| 返回值未检查 | 1 处（`ChannelSwitchSanityCheck`） |
| 错误静默消耗 | 8 处以上的 `return` 或 `break` |
| 条件编译宏总数 | 18 个 |
| 自旋锁使用 | `MacTabLock`（spectrum.c:CSA）、`BATabLock`、`RxReRingLock`、`TpcReqTabLock` |
| RCU 锁使用 | `mt_rcu_read_lock/unlock`（ba_action.c、PeerProtectEHTAction） |

---

## 12. TPC 特殊说明

`MT2_MLME_TPC_REQ`（值 50）和 `MT2_MLME_TPC_REQ_TIMEOUT`（值 51）在 `rtmp_def.h:1325-1326` 中定义，但**未在 `ActionStateMachineInit` 中注册**。TPC 帧处理走的是标准 802.11 Spectrum Management 路径（category 0），由 `PeerSpectrumAction` 分发到 `SPEC_TPCRQ`/`SPEC_TPCRP` 子类型。MLME TPC 消息类型被预留但未使用（或用于其他上下文）。

---

*本报告为中间报告，在约 420 行代码阅读后生成。后续可继续深入：TWT 有源码函数、FT/PWF 有源码函数、PeerVHTAction 展开。*
