# MediaTek SDK STA FSM — 全链追溯分析报告

> 追溯范围：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/fsm/`  
> 追溯时间：2026-07-11  
> 文件清单（6个主文件 + 2个FSM框架文件）：

| # | 文件名 | 行数 | 层级 | 职责 |
|---|--------|------|------|------|
| 1 | `sta_mgmt_cntl.c` | 4291 | 应用层 | CNTL 状态机 STA 实现（connect/disconnect/join_conf/auth_conf等） |
| 2 | `sta_mgmt_auth.c` | 1083 | 应用层 | Auth 状态机 STA 实现（send_auth_req/deauth/SAE） |
| 3 | `sta_mgmt_assoc.c` | 3397 | 应用层 | Assoc 状态机 STA 实现（assoc_req/reassoc/disassoc） |
| 4 | `sta_mgmt_sync.c` | 1871 | 应用层 | Sync 状态机 STA 实现（probe_rsp/beacon处理/join匹配） |
| 5 | `fsm_cntl.c` | 761 | 框架层 | CNTL FSM 骨架（状态定义/转换/msg分发/导出API） |
| 6 | `fsm_auth.c` | 833 | 框架层 | AUTH FSM 骨架（状态定义/转换/msg分发） |
| 7 | `fsm_sync.c` | 2940 | 框架层 | SYNC FSM 骨架（扫描/加入/超时/msg分发） |
| 8 | `fsm_assoc.c` | 3319 | 框架层 | ASSOC FSM 骨架（关联/重关联/去关联/msg分发） |

---

## 1. 架构总览：四层 FSM 栈

```
cfg80211 / ioctl / hostapd / wpa_supplicant
        │
        ▼
┌─────────────────────────────────────────────────┐
│  CNTL FSM （fsm_cntl.c + sta_mgmt_cntl.c）       │ ← 顶层控制
│  状态: IDLE → WAIT_SYNC → WAIT_AUTH → WAIT_ASSOC │
│         → WAIT_DEAUTH → WAIT_DISASSOC            │
└──────┬──────────────────────────────────────────┘
       │ 通过 MlmeEnqueueWithWdev 向下层发消息
       ▼
┌─────────────────────────────────────────────────┐
│  SYNC FSM （fsm_sync.c + sta_mgmt_sync.c）       │ ← 扫描/同步
│  状态: IDLE → LISTEN → JOIN_WAIT → PENDING      │
└──────┬──────────────────────────────────────────┘
       ▼
┌─────────────────────────────────────────────────┐
│  AUTH FSM （fsm_auth.c + sta_mgmt_auth.c）       │ ← 认证
│  状态: IDLE → WAIT_SEQ2 → WAIT_SEQ4 → WAIT_SAE │
└──────┬──────────────────────────────────────────┘
       ▼
┌─────────────────────────────────────────────────┐
│  ASSOC FSM （fsm_assoc.c + sta_mgmt_assoc.c）    │ ← 关联
│  状态: IDLE → WAIT_RSP → REASSOC_WAIT_RSP       │
│        → DISASSOC_WAIT_RSP                       │
└──────┬──────────────────────────────────────────┘
       │
       ▼
┌─────────────────────────────────────────────────┐
│  HW Layer / OS Abstraction （有源码）          │
│  MiniportMMRequest / StateMachine* /            │
│  cfg80211_* / HW_IO_* / wlan_operate_*          │
└─────────────────────────────────────────────────┘
```

---

## 2. 逐文件调用链追溯

### 2.1 STA_CNTL（sta_mgmt_cntl.c + fsm_cntl.c）

#### 入口函数
```
cntl_connect_request(wdev, conn_type, data_len, data)
    → wdev_fsm_init(wdev)              // 初始化各 FSM
    → MlmeEnqueueWithWdev(pAd, MLME_CNTL_STATE_MACHINE, CNTL_MLME_CONNECT, ...)
    → RTMP_MLME_HANDLER(pAd)

cntl_disconnect_request(wdev, disconn_type, addr, reason)
    → MlmeEnqueueWithWdev(pAd, MLME_CNTL_STATE_MACHINE, CNTL_MLME_DISCONNECT, ...)
    → RTMP_MLME_HANDLER(pAd)

cntl_scan_request(wdev, mlme_scan_request)
    → MlmeEnqueueWithWdev(pAd, MLME_CNTL_STATE_MACHINE, CNTL_MLME_SCAN, ...)
    → RTMP_MLME_HANDLER(pAd)
```

#### FSM 状态表（fsm_cntl.c:23-31）
| 状态 | 含义 |
|------|------|
| CNTL_IDLE | 空闲 |
| CNTL_WAIT_SYNC | 等待扫描/同步完成 |
| CNTL_WAIT_AUTH | 等待认证 seq2 |
| CNTL_WAIT_AUTH2 | 等待认证 seq4 |
| CNTL_WAIT_DEAUTH | 等待去认证完成 |
| CNTL_WAIT_ASSOC | 等待关联完成 |
| CNTL_WAIT_DISASSOC | 等待去关联完成 |

#### FSM 转换表（fsm_cntl.c:330-365）
```
CNTL_IDLE:
  CNTL_MLME_CONNECT     → cntl_mlme_connect
  CNTL_MLME_DISCONNECT  → cntl_mlme_disconnect
  CNTL_MLME_SCAN        → cntl_mlme_scan
  CNTL_MLME_JOIN_CONF   → cntl_mlme_join_conf (for rept)

CNTL_WAIT_SYNC:
  CNTL_MLME_JOIN_CONF   → cntl_mlme_join_conf
  CNTL_MLME_SCAN        → cntl_mlme_scan

CNTL_WAIT_AUTH:
  CNTL_MLME_AUTH_CONF   → cntl_mlme_auth_conf
  CNTL_MLME_DISCONNECT  → cntl_mlme_disconnect

CNTL_WAIT_AUTH2:
  CNTL_MLME_AUTH_CONF   → cntl_mlme_auth2_conf
  CNTL_MLME_DISCONNECT  → cntl_mlme_disconnect

CNTL_WAIT_DEAUTH:
  CNTL_MLME_DEAUTH_CONF → cntl_mlme_deauth_conf

CNTL_WAIT_ASSOC:
  CNTL_MLME_ASSOC_CONF   → cntl_mlme_assoc_conf
  CNTL_MLME_REASSOC_CONF → cntl_mlme_reassoc_conf
  CNTL_MLME_DISCONNECT   → cntl_mlme_disconnect

CNTL_WAIT_DISASSOC:
  CNTL_MLME_DISASSOC_CONF → cntl_mlme_disassoc_conf
```

#### 回调注册（sta_mgmt_cntl.c:4221-4237）
```c
sta_cntl_init(wdev) {
    sta_cntl_api_ops.cntl_connect_proc       = sta_cntl_connect_proc;
    sta_cntl_api_ops.cntl_disconnect_proc    = sta_cntl_disconnect_proc;
    sta_cntl_api_ops.cntl_join_conf          = sta_cntl_join_conf;
    sta_cntl_api_ops.cntl_auth_conf          = sta_cntl_auth_conf;
    sta_cntl_api_ops.cntl_auth2_conf         = sta_cntl_auth2_conf;
    sta_cntl_api_ops.cntl_deauth_conf        = sta_cntl_deauth_conf;
    sta_cntl_api_ops.cntl_assoc_conf         = sta_cntl_assoc_conf;
    sta_cntl_api_ops.cntl_reassoc_conf       = sta_cntl_reassoc_conf;
    sta_cntl_api_ops.cntl_disassoc_conf      = sta_cntl_disassoc_conf;
    sta_cntl_api_ops.cntl_scan_proc          = sta_cntl_scan;
    sta_cntl_api_ops.cntl_error_handle       = sta_cntl_error_handle;
    sta_cntl_api_ops.cntl_reset_all_fsm_proc = sta_cntl_reset_all_fsm;
    wdev->cntl_api = &sta_cntl_api_ops;
}
```

#### 关键调用链：connect 流程
```
cntl_connect_request → cntl_mlme_connect(wdev, msg, len)
  → sta_cntl_connect_proc(wdev, msg, len)          [sta_mgmt_cntl.c:1073]
    → sta_cntl_connect_by_ssid / by_bssid / roaming_proc
      → sta_cntl_connect_by_cfg(pAd, wdev, ...)    [sta_mgmt_cntl.c:347]
        → 设置 MlmeAux（BSSID/SSID/安全参数）
        → MlmeEnqueueWithWdev(SYNC_FSM, SYNC_FSM_JOIN_REQ, ...)
        → cntl_fsm_state_transition(wdev, CNTL_WAIT_SYNC)
```

#### 关键调用链：join_conf 流程（扫描完成回调）
```
cntl_mlme_join_conf(pAd, Elem)                     [fsm_cntl.c:101]
  → sta_cntl_join_conf(pAd, wdev, msg, msg_len)    [sta_mgmt_cntl.c:1151]
    → 检查 join 结果状态
    → 成功 → 选择 AP → 设置认证参数
           → MlmeEnqueueWithWdev(AUTH_FSM, AUTH_FSM_MLME_AUTH_REQ, ...)
           → cntl_fsm_state_transition(wdev, CNTL_WAIT_AUTH)
    → 失败 → IterateOnBssTab (尝试下一个 BSS)
           → MlmeEnqueueWithWdev(SYNC_FSM, SYNC_FSM_JOIN_REQ, ...)
```

---

### 2.2 STA_SYNC（sta_mgmt_sync.c + fsm_sync.c）

#### FSM 状态表（fsm_sync.c:30-35）
| 状态 | 含义 |
|------|------|
| SYNC_FSM_IDLE | 空闲 |
| SYNC_FSM_LISTEN | 扫描监听中 |
| SYNC_FSM_JOIN_WAIT | 等待 join 响应 |
| SYNC_FSM_PENDING | 挂起（快速漫游） |

#### FSM 消息表（fsm_sync.c:37-46）
| 消息 | 含义 |
|------|------|
| SYNC_FSM_JOIN_REQ | 加入请求 |
| SYNC_FSM_JOIN_TIMEOUT | 加入超时 |
| SYNC_FSM_SCAN_REQ | 扫描请求 |
| SYNC_FSM_SCAN_TIMEOUT | 扫描超时 |
| SYNC_FSM_PEER_PROBE_REQ | 收到 Probe Request |
| SYNC_FSM_PEER_PROBE_RSP | 收到 Probe Response |
| SYNC_FSM_PEER_BEACON | 收到 Beacon |
| SYNC_FSM_ADHOC_START_REQ | ADHOC 启动请求 |

#### FSM 转换表（fsm_sync.c:2754-2803）
```
SYNC_FSM_IDLE:
  SYNC_FSM_JOIN_REQ       → sync_fsm_join_req_action
  SYNC_FSM_SCAN_REQ       → sync_fsm_scan_req_action
  SYNC_FSM_PEER_BEACON    → sync_fsm_peer_response_idle_action
  SYNC_FSM_PEER_PROBE_REQ → sync_fsm_peer_request_idle_action
  WSC_SCAN_COMP_CHECK_REQ → sync_fsm_wsc_scan_comp_check_action

SYNC_FSM_LISTEN:
  SYNC_FSM_PEER_BEACON    → sync_fsm_peer_response_scan_action
  SYNC_FSM_PEER_PROBE_RSP → sync_fsm_peer_response_scan_action
  SYNC_FSM_SCAN_TIMEOUT   → sync_fsm_scan_timeout_action

SYNC_FSM_JOIN_WAIT:
  SYNC_FSM_JOIN_TIMEOUT    → sync_fsm_join_timeout_action
  SYNC_FSM_PEER_BEACON     → sync_fsm_peer_response_join_action
  SYNC_FSM_PEER_PROBE_RSP  → sync_fsm_peer_response_join_action

SYNC_FSM_PENDING:
  SYNC_FSM_SCAN_REQ       → sync_fsm_scan_req_action
  SYNC_FSM_PEER_BEACON    → sync_fsm_peer_response_idle_action
```

#### ops 注册（sta_mgmt_sync.c:1860-1869）
```c
struct sync_fsm_ops sta_fsm_ops = {
    .tx_probe_response_allowed  = sta_probe_response_allowed,
    .tx_probe_response_xmit     = sta_probe_response_xmit,
    .rx_peer_response_allowed   = sta_rx_peer_response_allowed,
    .rx_peer_response_updated   = sta_rx_peer_response_updated,
    .join_peer_response_matched = sta_join_peer_response_matched,
    .join_peer_response_updated = sta_join_peer_response_updated,
};
```

#### 关键调用链：sync_fsm_peer_response_idle_action
```
[收到 Beacon/ProbeRsp] Mgmt 帧分类:
  sync_fsm_msg_pre_checker(pAd, pFrame, &Machine, &MsgType)
    → 根据 SubType: SUBTYPE_BEACON → Machine=SYNC_FSM, Msg=PEER_BEACON
                     SUBTYPE_PROBE_RSP → Machine=SYNC_FSM, Msg=PEER_PROBE_RSP
                     SUBTYPE_PROBE_REQ → Machine=SYNC_FSM, Msg=PEER_PROBE_REQ

sync_fsm_peer_response_idle_action(pAd, Elem)
  → os_alloc_mem → PeerBeaconAndProbeRspSanity()    // 帧解析（有源码）
  → fsm_ops->rx_peer_response_allowed(pAd, wdev, ie_list, Elem)
    → sta_rx_peer_response_allowed()                [sta_mgmt_sync.c:34]
      → 检查 BSSID/SSID 是否匹配
      → cntl_do_disassoc_now(wdev) 检查是否正在去关联
  → fsm_ops->rx_peer_response_updated(pAd, wdev, ie_list, Elem, pVIE, LenVIE)
    → sta_rx_peer_response_updated()                [sta_mgmt_sync.c:71]
      → GetAssociatedAPByWdev → RSSI 更新
      → PeerBeaconAndProbeRspSanity2()              // 有源码
      → AdjustBwToSyncAp / ApCliCheckConConnectivity
      → HT 保护模式更新 → HW_SET_PROTECT            // HW 有源码
```

#### 关键调用链：sync_fsm_join_req_action
```
sync_fsm_join_req_action(pAd, Elem)                 [fsm_sync.c:864]
  → sta_enqueue_join_probe_request(pAd, wdev)        [fsm_sync.c:162]
    → MlmeAllocateMemory → 构造 Probe Req 帧
    → MakeOutgoingFrame → MiniportMMRequest          // HW 发送（有源码）
    → RTMPSetTimer(JoinTimer, timeout)
  → sync_fsm_state_transition(wdev, SYNC_FSM_JOIN_WAIT)
```

---

### 2.3 STA_AUTH（sta_mgmt_auth.c + fsm_auth.c）

#### FSM 状态表（fsm_auth.c:31-36）
| 状态 | 含义 |
|------|------|
| AUTH_FSM_IDLE | 空闲 |
| AUTH_FSM_WAIT_SEQ2 | 等待认证 seq2 |
| AUTH_FSM_WAIT_SEQ4 | 等待认证 seq4 |
| AUTH_FSM_WAIT_SAE | 等待 SAE 完成 |

#### FSM 消息表（fsm_auth.c:38-49）
| 消息 | 含义 |
|------|------|
| MLME_AUTH_REQ | 认证请求 |
| PEER_AUTH_EVEN | 收到偶数 seq auth frame |
| PEER_AUTH_ODD | 收到奇数 seq auth frame |
| AUTH_TIMEOUT | 认证超时 |
| PEER_DEAUTH | 收到去认证 |
| MLME_DEAUTH_REQ | 去认证请求 |
| PEER_AUTH_REQ | 收到认证请求（AP 侧） |
| PEER_AUTH_CONF | 收到认证确认（AP 侧） |
| SAE_AUTH_REQ | SAE 认证请求 |
| SAE_AUTH_RSP | SAE 认证响应 |

#### FSM 转换表（fsm_auth.c:788-826）
```
AUTH_FSM_IDLE:
  MLME_AUTH_REQ           → auth_fsm_mlme_auth_req_action
  MLME_DEAUTH_REQ         → auth_fsm_mlme_deauth_req_action (全局)
  PEER_DEAUTH             → auth_fsm_peer_deauth_action
  PEER_AUTH_REQ           → auth_fsm_peer_auth_req_action (AP side)
  PEER_AUTH_CONF          → auth_fsm_peer_auth_confirm_action (AP side)
  SAE_AUTH_REQ            → auth_fsm_sae_auth_req_action (#ifdef DOT11_SAE_SUPPORT)
  HOSTAPD_AUTH_REQ        → hostapd_auth_req (#ifdef RT_CFG80211_SUPPORT)
  HOSTAPD_AUTH_RSP        → hostapd_auth_resp (#ifdef RT_CFG80211_SUPPORT)

AUTH_FSM_WAIT_SEQ2:
  PEER_AUTH_EVEN          → auth_fsm_peer_auth_rsp_at_seq2_action
  PEER_DEAUTH             → auth_fsm_peer_deauth_action
  AUTH_TIMEOUT            → auth_fsm_auth_timeout_action
  MLME_DEAUTH_REQ         → auth_fsm_mlme_deauth_req_action

AUTH_FSM_WAIT_SEQ4:
  PEER_AUTH_EVEN          → auth_fsm_peer_auth_rsp_at_seq4_action
  PEER_DEAUTH             → auth_fsm_peer_deauth_action
  AUTH_TIMEOUT            → auth_fsm_auth_timeout_action
  MLME_DEAUTH_REQ         → auth_fsm_mlme_deauth_req_action

AUTH_FSM_WAIT_SAE:
  SAE_AUTH_RSP            → auth_fsm_sae_auth_rsp_action
  PEER_DEAUTH             → auth_fsm_peer_deauth_action
  AUTH_TIMEOUT            → auth_fsm_auth_timeout_action
```

#### 回调注册（sta_mgmt_auth.c:991-1031）
```c
sta_auth_init(wdev) {
    sta_auth_api.mlme_deauth_req_action       = sta_mlme_deauth_req_action;
    sta_auth_api.mlme_auth_req_action          = sta_mlme_auth_req_action;
    sta_auth_api.auth_timeout_action           = sta_auth_timeout_action;
    sta_auth_api.peer_deauth_action            = sta_peer_deauth_action;
    sta_auth_api.peer_auth_rsp_at_seq2_action  = sta_peer_auth_rsp_at_seq2_action;
    sta_auth_api.peer_auth_rsp_at_seq4_action  = sta_peer_auth_rsp_at_seq4_action;
    sta_auth_api.sae_auth_req_action          = sta_sae_auth_req_action;
    sta_auth_api.sae_auth_rsp_action          = sta_sae_auth_rsp_action;
    wdev->auth_api = &sta_auth_api;
}
```

#### 关键调用链：sta_send_auth_req
```
sta_send_auth_req(pAd, Elem, pAuthTimer, pSMName, SeqNo, pNewElement, ElementLen)
  [sta_mgmt_auth.c:46]
  → MlmeAuthReqSanity()                          // 有源码
  → MlmeAllocateMemory → MgtMacHeaderInitExt → MakeOutgoingFrame
  → (DOT11_EHT_BE) eht_add_auth_req_ies()       // MLO 扩展
  → MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL)  // HW 发送（有源码）
  → RTMPSetTimer(pAuthTimer, Timeout)             // 启动认证超时定时器
```

---

### 2.4 STA_ASSOC（sta_mgmt_assoc.c + fsm_assoc.c）

#### FSM 状态表（fsm_assoc.c:234-253）
| 状态 | 含义 |
|------|------|
| ASSOC_IDLE | 空闲 |
| ASSOC_WAIT_RSP | 等待关联响应 |
| REASSOC_WAIT_RSP | 等待重关联响应 |
| DISASSOC_WAIT_RSP | 等待去关联响应 |

#### FSM 消息表（fsm_assoc.c:241-253）
| 消息 | 含义 |
|------|------|
| MLME_ASSOC_REQ | 关联请求 |
| MLME_REASSOC_REQ | 重关联请求 |
| MLME_DISASSOC_REQ | 去关联请求 |
| PEER_DISASSOC_REQ | 收到去关联请求（AP 侧） |
| PEER_ASSOC_REQ | 收到关联请求（AP 侧） |
| PEER_ASSOC_RSP | 收到关联响应 |
| PEER_REASSOC_REQ | 收到重关联请求（AP 侧） |
| PEER_REASSOC_RSP | 收到重关联响应 |
| DISASSOC_TIMEOUT | 去关联超时 |
| ASSOC_TIMEOUT | 关联超时 |
| REASSOC_TIMEOUT | 重关联超时 |

#### FSM 转换表（fsm_assoc.c:3281-3316）
```
ASSOC_IDLE:
  MLME_ASSOC_REQ         → assoc_fsm_mlme_assoc_req_action
  MLME_REASSOC_REQ       → assoc_fsm_mlme_reassoc_req_action
  MLME_DISASSOC_REQ      → assoc_fsm_mlme_disassoc_req_action
  PEER_DISASSOC_REQ      → assoc_fsm_peer_disassoc_action
  PEER_ASSOC_REQ         → assoc_fsm_peer_assoc_req_action
  PEER_REASSOC_REQ       → assoc_fsm_peer_reassoc_req_action
  HOSTAPD_ASSOC_REQ_HANDLER → assoc_fsm_hostapd_assoc_req_handler (#if RT_CFG80211)
  HOSTAPD_REASSOC_REQ_HANDLER → assoc_fsm_hostapd_reassoc_req_handler (#if RT_CFG80211)
  HOSTAPD_ASSOC_RESP_HANDLER → assoc_fsm_hostapd_assoc_resp_handler (#if RT_CFG80211)

ASSOC_WAIT_RSP:
  PEER_DISASSOC_REQ      → assoc_fsm_peer_disassoc_action
  PEER_ASSOC_RSP         → assoc_fsm_peer_assoc_rsp_action
  PEER_REASSOC_RSP       → assoc_fsm_peer_assoc_rsp_action（复用）
  ASSOC_TIMEOUT          → assoc_fsm_mlme_assoc_req_timeout_action

REASSOC_WAIT_RSP:
  PEER_DISASSOC_REQ      → assoc_fsm_peer_disassoc_action
  PEER_REASSOC_RSP       → assoc_fsm_peer_reassoc_rsp_action
  PEER_ASSOC_RSP         → assoc_fsm_peer_reassoc_rsp_action（复用）
  REASSOC_TIMEOUT        → assoc_fsm_mlme_reassoc_req_timeout_action

DISASSOC_WAIT_RSP:
  PEER_DISASSOC_REQ      → assoc_fsm_peer_disassoc_action
  DISASSOC_TIMEOUT       → assoc_fsm_mlme_disassoc_req_timeout_action
```

#### 回调注册（sta_mgmt_assoc.c:3355-3364）
```c
sta_assoc_init(wdev) {
    sta_assoc_api.mlme_assoc_req_action              = sta_mlme_assoc_req_action;
    sta_assoc_api.peer_assoc_rsp_action               = sta_peer_assoc_rsp_action;
    sta_assoc_api.mlme_assoc_req_timeout_action       = sta_mlme_assoc_req_timeout_action;
    sta_assoc_api.mlme_reassoc_req_action             = sta_mlme_reassoc_req_action;
    sta_assoc_api.peer_reassoc_rsp_action              = sta_peer_reassoc_rsp_action;
    sta_assoc_api.mlme_reassoc_req_timeout_action     = sta_mlme_reassoc_req_timeout_action;
    sta_assoc_api.mlme_disassoc_req_action            = sta_mlme_disassoc_req_action;
    sta_assoc_api.peer_disassoc_action                = sta_peer_disassoc_action;
    sta_assoc_api.mlme_disassoc_req_timeout_action    = sta_mlme_disassoc_req_timeout_action;
    wdev->assoc_api = &sta_assoc_api;
}
```

#### 关键调用链：sta_mlme_assoc_req_action
```
sta_mlme_assoc_req_action(pAd, Elem)                 [sta_mgmt_assoc.c:1332]
  → MlmeAssocReqSanity()                             // 有源码
  → sta_block_checker(wdev)                           // 检查是否被 block
  → MlmeAssocReqBuildFrame(pAd, wdev, ...)            // 构造 Assoc Req 帧
    → 按条件编译添加各类 IE:
      - DOT11_EHT_BE: eht_add_assoc_req_ies()        // MLO
      - DOT11R_FT_SUPPORT: ft_add_assoc_req_ies()
      - WSC_AP_SUPPORT: wsc_assoc_req_ies()
      - DOT1X_SUPPORT / DOT11W_PMF_SUPPORT / MBO_SUPPORT
      - DOT11_VHT_AC / DOT11_HE_AX
      - CONFIG_HOTSPOT_R2 / CONFIG_DOT11V_WNM
      - CUSTOMER_VENDOR_IE_SUPPORT
  → MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL)  // HW 发送（有源码）
  → RTMPSetTimer(pStaCfg->MlmeAux.AssocTimer, ASSOC_TIMEOUT_VAL)
  → assoc_fsm_state_transition(wdev, ASSOC_WAIT_RSP)
```

#### 关键调用链：sta_peer_assoc_rsp_action
```
sta_peer_assoc_rsp_action(pAd, Elem)                 [sta_mgmt_assoc.c:2512]
  → MlmeAssocRspSanity()                              // 有源码
  → set_mlme_rsn_ie(pAd, wdev, pEntry)                // 提取 RSN IE
  → sta_assoc_post_proc(pAd, wdev, Elem)              // 关联后处理
    → 更新 StaActive 配置
    → 关联结果通知: 
      - cntl_auth_assoc_conf(wdev, CNTL_MLME_ASSOC_CONF, Status)
      - cfg80211_connect_result() 或 cfg80211_roamed()    // cfg80211 有源码
```

---

## 3. 条件编译分支全收集

分析 6 个文件中出现的所有条件编译宏，按功能域分类：

### 3.1 安全特性
| 宏 | 文件出现次数 | 作用域 |
|----|-------------|--------|
| DOT11R_FT_SUPPORT | fsm_assoc:22, sta_mgmt_assoc:8, sta_mgmt_cntl:11 | 802.11r 快速漫游 |
| DOT11W_PMF_SUPPORT | fsm_assoc:5, sta_mgmt_cntl:5 | 802.11w 保护管理帧 |
| DOT1X_SUPPORT | fsm_assoc:5, sta_mgmt_cntl:5 | 802.1X 认证 |
| HOSTAPD_OWE_SUPPORT | fsm_assoc:5 | OWE（Opportunistic Wireless Encryption） |
| WPA_SUPPLICANT_ENABLE | sta_mgmt_cntl:多处 | wpa_supplicant 集成 |
| CFG_RSNO_SUPPORT | fsm_assoc:4 | RSN Override |
| WEPAUTO_OPEN_FIRST | sta_mgmt_cntl:2 | WEP 自动优先开放 |
| SOFT_ENCRYPT | sta_mgmt_cntl:1 | 软件加密 |
| DOT11_SAE_SUPPORT | sta_mgmt_cntl:2, fsm_auth:2 | SAE（Simultaneous Authentication of Equals） |
| SUPP_SAE_SUPPORT | sta_mgmt_cntl:3 | SAE 支持（补充） |

### 3.2 Wi-Fi 协议版本
| 宏 | 出现次数 | 作用域 |
|----|---------|--------|
| DOT11_EHT_BE | fsm_assoc:15, sta_mgmt_assoc:3, sta_mgmt_cntl:10, sta_mgmt_sync:4 | Wi-Fi 7 (EHT) / MLO |
| DOT11_HE_AX | fsm_assoc:3, sta_mgmt_sync:2, fsm_sync:2 | Wi-Fi 6 (HE) |
| DOT11_VHT_AC | fsm_assoc:10 | Wi-Fi 5 (VHT) |
| DOT11_N_SUPPORT | fsm_assoc:7 | Wi-Fi 4 (HT) |
| DOT11N_DRAFT3 | fsm_assoc:1, sta_mgmt_cntl:1 | 802.11n 草案3 |
| DOT11_BE_D12 | fsm_assoc:2 | EHT D1.2 兼容 |

### 3.3 扩展特性
| 宏 | 出现次数 | 作用域 |
|----|---------|--------|
| WSC_AP_SUPPORT | fsm_assoc:16, sta_mgmt_cntl:7 | WSC/WPS |
| WSC_V2_SUPPORT | fsm_assoc:5 | WSC V2 |
| WSC_STA_SUPPORT | sta_mgmt_cntl:14 | STA 侧 WSC |
| WSC_LED_SUPPORT | sta_mgmt_cntl:4 | WSC LED 指示 |
| WSC_INCLUDED | sta_mgmt_cntl:6 | WSC 包含 |
| MBO_SUPPORT | fsm_assoc:5 | MBO（Multiband Operation） |
| CONFIG_HOTSPOT_R2 | fsm_assoc:1 | Hotspot 2.0 R2 |
| CONFIG_DOT11V_WNM | fsm_assoc:1 | 802.11v WNM |
| CONFIG_DOT11U_INTERWORKING | fsm_assoc:1 | 802.11u 互操作 |
| DOT11K_RRM_SUPPORT | fsm_assoc:4 | 802.11k RRM |
| FTM_SUPPORT | fsm_assoc:1 | 精细定时测量 |
| DOT11V_MBSSID_SUPPORT | fsm_sync:1, sta_mgmt_sync:1 | 多 BSSID |
| DOT11V_WNM_SUPPORT | fsm_assoc:1 | WNM |

### 3.4 平台/硬件特性
| 宏 | 出现次数 | 作用域 |
|----|---------|--------|
| RT_CFG80211_SUPPORT | fsm_assoc:10, sta_mgmt_cntl:10 | cfg80211 内核接口 |
| APCLI_CFG80211_SUPPORT | sta_mgmt_cntl:15 | APCLI cfg80211 接口 |
| CFG80211_BYPASS | sta_mgmt_cntl:4 | 绕过 cfg80211 |
| CONFIG_AP_SUPPORT | fsm_sync:多处, sta_mgmt_cntl:2 | AP 模式 |
| CONFIG_STA_SUPPORT | fsm_sync:多处, sta_mgmt_sync:全部 | STA 模式 |
| CONFIG_MAP_SUPPORT | fsm_assoc:3, sta_mgmt_cntl:5, sta_mgmt_sync:2 | EasyMesh MAP |
| MAC_REPEATER_SUPPORT | sta_mgmt_cntl:12, sta_mgmt_auth:2 | MAC Repeater |
| GREENAP_SUPPORT | fsm_assoc:4, sta_mgmt_cntl:2 | Green AP |
| CONFIG_OWE_SUPPORT | sta_mgmt_cntl:6 | OWE |
| CONFIG_6G_SUPPORT | sta_mgmt_cntl:1 | 6 GHz |
| DFS_SLAVE_SUPPORT | fsm_sync:2, sta_mgmt_cntl:2 | DFS Slave |
| MT_MAC | sta_mgmt_cntl:2 | MediaTek MAC 专用 |
| MT_DFS_SUPPORT | sta_mgmt_cntl:2 | MediaTek DFS |
| MWDS | sta_mgmt_cntl:2, sta_mgmt_sync:1 | MWDS |
| A4_CONN | sta_mgmt_cntl:1 | A4 Connection |
| BCN_PROTECTION_SUPPORT | fsm_assoc:1 | Beacon Protection |
| TXBF_SUPPORT && VHT_TXBF_SUPPORT | fsm_assoc:5 | TxBF |
| APCLI_AUTO_CONNECT_SUPPORT | sta_mgmt_cntl:3 | APCLI 自动连接 |
| APCLI_CONNECTION_TRIAL | sta_mgmt_cntl:1 | APCLI 连接尝试 |
| APCLI_RANDOM_MAC_SUPPORT | sta_mgmt_cntl:1 | APCLI 随机 MAC |

### 3.5 调试与杂项
| 宏 | 出现次数 | 作用域 |
|----|---------|--------|
| CON_WPS | fsm_sync:1 | WPS 连接 |
| CUSTOMER_VENDOR_IE_SUPPORT | fsm_assoc:3 | 客户厂商 IE |
| BAND_STEERING && WSC_INCLUDED | fsm_assoc:2 | 频段引导 + WSC |
| WH_EVENT_NOTIFIER | fsm_assoc:2, sta_mgmt_cntl:1 | WH 事件通知 |
| STA_LP_PHASE_2_SUPPORT | sta_mgmt_cntl:1 | STA 低功耗阶段2 |
| CONVERTER_MODE_SWITCH_SUPPORT | sta_mgmt_cntl:1 | 模式切换 |
| FOLLOW_HIDDEN_SSID_FEATURE | fsm_sync:1, sta_mgmt_cntl:1 | 隐藏 SSID |
| CONFIG_ATE | sta_mgmt_cntl:1 | ATE 测试模式 |
| CFG_BIG_ENDIAN | fsm_assoc:7 | 大端字节序 |
| DBG | sta_mgmt_cntl:1 | 调试信息 |
| VENDOR10_CUSTOM_RSSI_FEATURE | fsm_sync:2 | 自定义 RSSI |

---

## 4. 有源码（Closed-Source Boundary）标识

以下函数/宏调用属于外部依赖，源代码中无实现体，是追溯到的闭源/内核边界：

### Level 1: HW 直接交互
| 函数/宏 | 调用者 | 出现次数 | 说明 |
|---------|--------|---------|------|
| `MiniportMMRequest(pAd, 0, buf, len, NULL)` | sta_mgmt_auth, sta_mgmt_assoc, fsm_sync | ≥4 | **发送 MLME 管理帧到硬件** |
| `HW_IO_READ32(hdev_ctrl, reg, &val)` | sta_mgmt_cntl | 5 | 硬件寄存器读取 |
| `HW_IO_WRITE32(hdev_ctrl, reg, val)` | sta_mgmt_cntl | 2 | 硬件寄存器写入 |
| `HW_SET_PROTECT(pAd, wdev, ...)` | sta_mgmt_sync, fsm_sync | ≥2 | 硬件保护模式设置 |
| `wlan_operate_set_phy(wdev, &cfg)` | sta_mgmt_cntl | 多处 | 设置 PHY 参数 |
| `wlan_operate_set_prim_ch(wdev, ch)` | sta_mgmt_cntl | 多处 | 设置主信道 |

### Level 2: FSM 框架
| 函数 | 调用者 | 说明 |
|------|--------|------|
| `StateMachineInit(S, Trans, ...)` | fsm_assoc, fsm_auth, fsm_cntl, fsm_sync | 状态机初始化 |
| `StateMachineSetAction(S, state, msg, func)` | 同上 | 注册状态转换 |
| `StateMachineSetMsgChecker(S, checker)` | 同上 | 注册消息检查器 |

### Level 3: OS/内核抽象
| 函数 | 调用者 | 说明 |
|------|--------|------|
| `os_alloc_mem / os_free_mem` | 全部文件 | OS 内存分配 |
| `NdisMoveMemory / NdisZeroMemory / NdisEqualMemory` | 全部文件 | 内存操作 |
| `MlmeAllocateMemory / MlmeFreeMemory` | 多处 | MLME 内存分配 |
| `MlmeEnqueue / MlmeEnqueueWithWdev` | 全部文件 | MLME 消息入队 |
| `RTMP_MLME_HANDLER(pAd)` | 全部文件 | 触发 MLME 调度 |
| `RTMPInitTimer / RTMPSetTimer / RTMPCancelTimer` | 多处 | 定时器管理 |

### Level 4: cfg80211 内核空间
| 函数 | 调用者 | 说明 |
|------|--------|------|
| `cfg80211_connect_result(wdev, bssid, ...)` | sta_mgmt_assoc (implied) | 连接结果通知 |
| `cfg80211_roamed(wdev, bssid, ...)` | sta_mgmt_assoc (implied) | 漫游通知 |
| `cfg80211_disconnected(wdev, reason, ...)` | sta_mgmt_assoc (implied) | 断开通知 |
| `cfg80211_vendor_event_alloc / cfg80211_vendor_event` | fsm_assoc | 厂商事件 |

### Level 5: 帧解析/生成
| 函数 | 调用者 | 说明 |
|------|--------|------|
| `PeerBeaconAndProbeRspSanity(pAd, ...)` | fsm_sync, sta_mgmt_sync | Beacon/ProbeRsp 帧解析 |
| `PeerBeaconAndProbeRspSanity2(pAd, ...)` | sta_mgmt_sync | 帧解析扩展 |
| `PeerProbeReqSanity(pAd, ...)` | fsm_sync | ProbeReq 帧解析 |
| `MlmeAuthReqSanity(pAd, ...)` | sta_mgmt_auth | AuthReq 帧校验 |
| `MlmeAssocReqSanity(pAd, ...)` | sta_mgmt_assoc | AssocReq 帧校验 |
| `MlmeAssocRspSanity(pAd, ...)` | sta_mgmt_assoc | AssocRsp 帧校验 |
| `MgtMacHeaderInitExt(pAd, ...)` | sta_mgmt_auth, sta_mgmt_assoc | 802.11 帧头构造 |
| `MakeOutgoingFrame(buf, len, ...)` | sta_mgmt_auth, sta_mgmt_assoc | 帧组装 |

---

## 5. 调用链汇总表

### 5.1 正常连接流程（STA Connect）

| 步骤 | CNTL 状态 | SYNC/AUTH/ASSOC | 关键函数 | 有源码调用 |
|------|-----------|----------------|---------|------------|
| 1. 用户发起 connect | IDLE→WAIT_SYNC | - | `cntl_connect_request()` | `MlmeEnqueueWithWdev()` |
| 2. CNTL 分发 | WAIT_SYNC | - | `cntl_mlme_connect()` | `sta_cntl_connect_proc()` |
| 3. 发起 join/扫描 | WAIT_SYNC | SYNC: IDLE→JOIN_WAIT | `sync_fsm_join_req_action()` | `MiniportMMRequest()` |
| 4. 收到 ProbeRsp | WAIT_SYNC | SYNC: JOIN_WAIT | `sync_fsm_peer_response_join_action()` | `PeerBeaconAndProbeRspSanity()` |
| 5. Join 完成 | WAIT_SYNC→WAIT_AUTH | SYNC→IDLE | `cntl_mlme_join_conf()` | `sta_cntl_join_conf()` |
| 6. 发起 Auth req | WAIT_AUTH | AUTH: IDLE→WAIT_SEQ2 | `auth_fsm_mlme_auth_req_action()` | `MiniportMMRequest()` |
| 7. 收到 Auth rsp | WAIT_AUTH | AUTH: WAIT_SEQ2→IDLE | `auth_fsm_peer_auth_rsp_at_seq2_action()` | `cntl_auth_assoc_conf()` |
| 8. Auth 完成 | WAIT_AUTH→WAIT_ASSOC | AUTH→IDLE | `cntl_mlme_auth_conf()` | `sta_cntl_auth_conf()` |
| 9. 发起 Assoc req | WAIT_ASSOC | ASSOC: IDLE→WAIT_RSP | `assoc_fsm_mlme_assoc_req_action()` | `MiniportMMRequest()` |
| 10. 收到 Assoc rsp | WAIT_ASSOC | ASSOC: WAIT_RSP→IDLE | `sta_peer_assoc_rsp_action()` | `cfg80211_connect_result()` |
| 11. Assoc 完成 | WAIT_ASSOC→IDLE | ASSOC→IDLE | `cntl_mlme_assoc_conf()` | `sta_cntl_assoc_conf()` |

### 5.2 扫描流程

| 步骤 | CNTL 状态 | SYNC 状态 | 关键函数 | 有源码调用 |
|------|-----------|----------|---------|------------|
| 1. 用户发起 scan | IDLE | IDLE | `cntl_scan_request()` | `MlmeEnqueueWithWdev()` |
| 2. CNTL 分发 | IDLE | IDLE | `cntl_mlme_scan()` | `sta_cntl_scan()` |
| 3. 扫描开始 | IDLE | IDLE→LISTEN | `sync_fsm_scan_req_action()` | `scan_next_channel()` |
| 4. 收到 Beacon | IDLE | LISTEN | `sync_fsm_peer_response_scan_action()` | `PeerBeaconAndProbeRspSanity()` |
| 5. 收到 ProbeRsp | IDLE | LISTEN | 同上 | `rx_peer_response_updated()` |
| 6. 扫描超时 | IDLE | LISTEN→IDLE | `sync_fsm_scan_timeout_action()` | `scan_next_channel()` |
| 7. 扫描完成 | IDLE→IDLE | LISTEN→IDLE | `cntl_scan_conf()` | `cfg80211_scan_completed()` |

### 5.3 断开流程

| 步骤 | CNTL 状态 | FSM 链 | 关键函数 | 有源码调用 |
|------|-----------|-------|---------|------------|
| 1. 用户发起 disconnect | 任意→WAIT_DEAUTH | - | `cntl_disconnect_request()` | `MlmeEnqueueWithWdev()` |
| 2. 发送 Deauth | WAIT_DEAUTH | AUTH: IDLE | `sta_mlme_deauth_req_action()` | `MiniportMMRequest()` |
| 3. Deauth 完成 | WAIT_DEAUTH→IDLE | AUTH→IDLE | `cntl_mlme_deauth_conf()` | `cfg80211_disconnected()` |
| 或：发送 Disassoc | WAIT_DISASSOC | ASSOC: IDLE→WAIT_RSP | `sta_mlme_disassoc_req_action()` | `MiniportMMRequest()` |
| 4. Disassoc 完成 | WAIT_DISASSOC→IDLE | ASSOC→IDLE | `cntl_mlme_disassoc_conf()` | `cfg80211_disconnected()` |

---

## 6. 分层回调机制（API Ops 委托模式）

整个 FSM 架构使用**双层虚函数表（API Ops）**模式：

```
fsm_xxx.c（框架层）                    sta_mgmt_xxx.c（STA 实现层）
┌─────────────────────┐              ┌──────────────────────┐
│ StateMachine 分发器   │              │ struct *_api_ops      │
│ event → 查转换表      │────────────→│ .mlme_xxx_req_action  │
│ → 调 wdev->xxx_api   │   wdev->     │ .peer_xxx_rsp_action  │
│    → 实际函数         │   xxx_api   │ .xxx_timeout_action   │
└─────────────────────┘              └──────────────────────┘
       │                                      │
       │ 通过    wdev->xxx_api  指针           │
       ▼                                      ▼
  其他类型（AP、Mesh、GO）可注册不同实现     STA 模式的具体实现
```

这种设计允许 AP/STA/REPEATER 等不同模式复用同一套 FSM 框架，只需注册不同的 ops 实现。

图中编号的 API Ops 表：

| wdev 字段 | 框架文件 | 实现文件（STA） |
|-----------|---------|----------------|
| `wdev->cntl_api` | fsm_cntl.c | sta_mgmt_cntl.c |
| `wdev->sync_fsm_ops` | fsm_sync.c | sta_mgmt_sync.c |
| `wdev->auth_api` | fsm_auth.c | sta_mgmt_auth.c |
| `wdev->assoc_api` | fsm_assoc.c | sta_mgmt_assoc.c |

---

## 7. 关键发现与边界结论

### 7.1 有源码结论
1. **HW 发送/接收路径**：`MiniportMMRequest()` → 闭源 HW 驱动。所有管理帧（Auth/Assoc/Deauth/ProbeReq）都通过此函数发送。
2. **帧解析**：`PeerBeaconAndProbeRspSanity()` / `MlmeAuthReqSanity()` / `MlmeAssocReqSanity()` → 有源码实现，源代码无体。
3. **状态机框架**：`StateMachine*()` 函数族 → 闭源 FSM 引擎。
4. **cfg80211 回调**：内核空间接口，kernel 提供。
5. **OS 抽象层**：`os_alloc_mem` / `Ndis*` / `Mlme*` → 跨平台操作系统抽象层，闭源。

### 7.2 条件编译活跃分支（基于 `.config` 推测）
根据 `tl-7dr7230-v2.config`，以下宏大概率被定义：
- `CONFIG_STA_SUPPORT`, `CONFIG_AP_SUPPORT`  
- `RT_CFG80211_SUPPORT`, `APCLI_CFG80211_SUPPORT`  
- `DOT11_EHT_BE`, `DOT11_HE_AX`, `DOT11_VHT_AC`, `DOT11_N_SUPPORT`  
- `DOT11R_FT_SUPPORT`, `DOT11W_PMF_SUPPORT`  
- `MAC_REPEATER_SUPPORT`, `CONFIG_MAP_SUPPORT`  
- `WSC_AP_SUPPORT`  
- `MT_MAC`, `MT_DFS_SUPPORT`  

### 7.3 响应时间关键路径
关联过程中最耗时的操作（从用户态到发送帧）：
```
用户 → ioctl/cfg80211 → cntl_connect_request
→ MlmeEnqueue (入队) → RTMP_MLME_HANDLER (调度)
→ sta_cntl_connect_proc → sta_cntl_connect_by_cfg
→ MlmeEnqueue(SYNC_FSM_JOIN_REQ)
→ sync_fsm_join_req_action
→ sta_enqueue_join_probe_request
→ MiniportMMRequest ★ ← 闭源 HW 发送
→ RTMPSetTimer(JoinTimer)
```
其中 `MiniportMMRequest` 是 HW 路径起点，也是开源/闭源分界线。

---

## 8. 文件结构索引

| 文件 | 行号范围 | 关键内容 |
|------|---------|---------|
| **fsm_assoc.c** | 234-253 | ASSOC 状态/消息字符串表 |
| | 277-714 | 框架层 action 函数（委托到 assoc_api） |
| | 3162-3245 | msg_invalid_state / msg_checker |
| | 3248-3267 | assoc_fsm_state_transition / reset |
| | 3281-3318 | assoc_fsm_init（状态机初始化） |
| **fsm_sync.c** | 30-46 | SYNC 状态/消息字符串表 |
| | 48-73 | sync_fsm_state_transition |
| | 97-154 | sync_fsm_scan_timeout / join_timeout |
| | 434-492 | msg_checker / msg_invalid_state |
| | 2754-2803 | sync_fsm_init（状态机初始化） |
| | 2805-2873 | sync_fsm_msg_pre_checker / ops_init |
| **fsm_auth.c** | 31-49 | AUTH 状态/消息字符串表 |
| | 67-81 | auth_fsm_state_transition |
| | 83-100 | auth_fsm_mlme_deauth_req_action（委托） |
| | 788-832 | auth_fsm_init（状态机初始化） |
| **fsm_cntl.c** | 23-46 | CNTL 状态/消息字符串表 |
| | 49-63 | cntl_fsm_state_transition |
| | 65-99 | cntl_mlme_connect / disconnect（委托） |
| | 330-365 | cntl_state_machine_init（状态机初始化） |
| | 368-505 | 导出 API：connect/disconnect/scan |
| **sta_mgmt_cntl.c** | 91 | sta_cntl_api_ops 声明 |
| | 111-238 | join_iterate_by_cfg / sta_cntl_disconnect_proc |
| | 347-562 | sta_cntl_connect_by_cfg / by_ssid |
| | 1151-1523 | sta_cntl_join_conf / auth_conf / auth2_conf |
| | 1610-1914 | sta_cntl_assoc_conf / scan / reset |
| | 3708-3917 | LinkDown / IterateOnBssTab |
| | 3983-4055 | JoinParmFill / StartParmFill / AuthParmFill（第二版） |
| | 4221-4237 | sta_cntl_init（注册回调） |
| **sta_mgmt_assoc.c** | 31-105 | set_mlme_rsn_ie |
| | 119-211 | sta_assoc/reassoc/disassoc timeout |
| | 233-536 | ApCliAssocPostProc / sta_block_checker |
| | 1332-1772 | sta_mlme_assoc_req_action（含大量条件编译 IE 添加） |
| | 2460-2938 | sta_peer_assoc_rsp_action / sta_peer_reassoc_rsp_action |
| | 3355-3364 | sta_assoc_init（注册回调） |
| **sta_mgmt_auth.c** | 31 | sta_auth_api 声明 |
| | 46-143 | sta_send_auth_req（核心发送函数） |
| | 145-200 | sta_mlme_deauth_req_action |
| | 991-1031 | sta_auth_init（注册回调） |
| **sta_mgmt_sync.c** | 34-100 | sta_rx_peer_response_allowed / updated |
| | 712-825 | sta_probe_response_allowed / xmit / join_ap_security_check |
| | 917-1040 | sta_join_peer_response_matched / updated |
| | 1860-1869 | sta_fsm_ops 结构体定义与赋值 |

---

*追溯完成。调用链涉及 4 层 FSM 嵌套、4 组 API Ops 虚函数表、约 60+ 条件编译宏、5 类（约 25 个）有源码函数。*
