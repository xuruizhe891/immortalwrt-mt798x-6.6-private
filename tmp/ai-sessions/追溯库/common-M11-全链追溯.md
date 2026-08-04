# common/fsm/ 全链追溯报告 — 控制面状态机框架

> 追溯时间：2026-07-11
> 目标文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/fsm/`
> 1. `ap_mgmt_cntl.c` (114行)
> 2. `fsm_auth.c` (833行)
> 3. `fsm_cntl.c` (761行)
> 代码性质：MediaTek SDK，2002年Ralink NDIS架构，Linux kernel module

---

## 全局类型与数据结构（所有文件共享）

### 核心结构体：`struct wifi_dev`（`include/rtmp.h:2459`）

```c
struct wifi_dev {
    PNET_DEV if_dev;                    // 网络设备
    VOID *sys_handle;                   // -> RTMP_ADAPTER
    UCHAR if_addr[MAC_ADDR_LEN];
    UCHAR state;
    struct _SECURITY_CONFIG SecConfig;
    // 状态机实例（三个独立FSM）
    STATE_MACHINE assoc_machine;        // rtmp.h:2700
    STATE_MACHINE_FUNC assoc_func[ASSOC_FUNC_SIZE];
    VOID *assoc_api;                    // assoc_api_ops指针
    STATE_MACHINE cntl_machine;         // rtmp.h:2704
    STATE_MACHINE_FUNC cntl_func[CNTL_FUNC_SIZE];
    VOID *cntl_api;                     // -> struct _cntl_api_ops (ap_cntl_api_ops or sta_cntl_api_ops)
    STATE_MACHINE auth_machine;         // rtmp.h:2708
    STATE_MACHINE_FUNC auth_func[AUTH_FSM_FUNC_SIZE];
    VOID *auth_api;                     // -> struct _auth_api_ops (ap_auth_api or sta_auth_api)
};
```

### FSM核心类型（`include/mlme.h`）

| 类型 | 定义 | 位置 |
|------|------|------|
| `STATE_MACHINE_FUNC` | `typedef VOID(*)(VOID *pAd, MLME_QUEUE_ELEM *Elem)` | mlme.h:1702 |
| `STATE_MACHINE_MSG_CHECKER` | `typedef BOOLEAN (*)(VOID *pAd, MLME_QUEUE_ELEM *Elem)` | mlme.h:1703 |
| `STATE_MACHINE` | 含`Base, NrState, NrMsg, CurrState, TransFunc*, MsgChecker` | mlme.h:1705 |

### MLME队列元素（`include/mlme.h:1666`）

```c
typedef struct _MLME_QUEUE_ELEM {
    UCHAR Msg[MAX_MGMT_PKT_LEN];        // 消息体
    ULONG Machine;                      // 目标状态机ID
    ULONG MsgType;                      // 消息类型
    ULONG MsgLen;
    struct wifi_dev *wdev;
    struct list_head list;
} MLME_QUEUE_ELEM;
```

### 状态机注册机制（`common/mlme.c`）

**`StateMachineInit()`** (mlme.c:6224):
- 初始化`NrState`, `NrMsg`, `Base`, `TransFunc`
- 将所有(state, msg)格点填充为`DefFunc`（默认错误处理函数）
- 设置初始状态`CurrState = InitState`

**`StateMachineSetAction()`** (mlme.c:6262):
- 计算`MsgIdx = Msg - S->Base`
- `S->TransFunc[St * S->NrMsg + MsgIdx] = Func;`
- 即：把函数指针填进一维数组的二维索引位置

**`StateMachinePerformAction()`** (mlme.c:6289):
1. 检查`MsgChecker`，若返回TRUE则跳过（消息被丢弃）
2. 从`TransFunc[CurrState * NrMsg + (MsgType - Base)]`取出函数指针执行

### OS抽象层实现（Linux）

| 函数 | 实现 | 路径 |
|------|------|------|
| `os_alloc_mem(pAd, mem, size)` | `kmalloc(size, GFP_ATOMIC)` | os/linux/rt_linux.c:3051 |
| `os_free_mem(mem)` | `kfree(mem)` | os/linux/rt_linux.c:3129 |
| `os_move_mem(dst, src, len)` | `memmove(dst, src, len)` | os/linux/rt_linux.c:3160 |
| `os_zero_mem(ptr, len)` | `memset(ptr, 0, len)` | os/linux/rt_linux.h:512 |
| `NdisZeroMemory(dst, len)` | `memset(dst, 0, len)` | os/linux/rt_linux.h:512 |
| `NdisMoveMemory(dst, src, len)` | `memmove(dst, src, len)` | os/linux/rt_linux.h:510 |
| `MTWF_DBG(pAd, cat, sub, lvl, ...)` | 条件调试宏（可完全编译为空） | include/common/debug.h:413 |
| `ASSERT(expr)` | 标准assert（平台相关） | include/os/rt_linux.h |
| `RTMP_MLME_HANDLER(pAd)` | `RtmpMLMEUp(&(pAd)->mlmeTask)` — 唤醒MLME线程 | include/mlme.h:2257 |

### API ops结构体

**`struct _cntl_api_ops`**（`include/common/fsm/fsm_cntl.h:82`）：

```c
struct _cntl_api_ops {
    VOID(*cntl_disconnect_proc)(VOID *elem);
    VOID(*cntl_connect_proc)(struct wifi_dev *wdev, VOID *data, UINT32 data_len);
    BOOLEAN (*cntl_scan_proc)(VOID *elem);
    VOID(*cntl_reset_all_fsm_proc)(VOID *elem);
    VOID(*cntl_join_conf)(VOID *elem);
    VOID(*cntl_auth_conf)(VOID *elem);
    VOID(*cntl_auth2_conf)(VOID *elem);
    VOID(*cntl_deauth_conf)(VOID *elem);
    VOID(*cntl_assoc_conf)(VOID *elem);
    VOID(*cntl_reassoc_conf)(VOID *elem);
    VOID(*cntl_disassoc_conf)(VOID *elem);
    VOID(*cntl_error_handle)(VOID *elem);
};
```

**`struct _auth_api_ops`**（`include/common/fsm/fsm_auth.h:54`）：

```c
struct _auth_api_ops {
    VOID (*mlme_auth_req_action)(PRTMP_ADAPTER pAd, MLME_QUEUE_ELEM *Elem);
    VOID (*auth_timeout_action)(RTMP_ADAPTER *pAd, MLME_QUEUE_ELEM *Elem);
    VOID (*peer_auth_rsp_at_seq2_action)(RTMP_ADAPTER *pAd, MLME_QUEUE_ELEM *Elem);
    VOID (*peer_auth_rsp_at_seq4_action)(RTMP_ADAPTER *pAd, MLME_QUEUE_ELEM *Elem);
    VOID (*peer_auth_req_action)(RTMP_ADAPTER *pAd, MLME_QUEUE_ELEM *Elem);
    VOID (*peer_auth_confirm_action)(RTMP_ADAPTER *pAd, MLME_QUEUE_ELEM *Elem);
    VOID (*mlme_deauth_req_action)(PRTMP_ADAPTER pAd, MLME_QUEUE_ELEM *Elem);
    VOID (*peer_deauth_action)(PRTMP_ADAPTER pAd, PMLME_QUEUE_ELEM Elem);
#if defined(DOT11_SAE_SUPPORT) || defined(SUPP_SAE_SUPPORT)
    VOID (*sae_auth_req_action)(PRTMP_ADAPTER pAd, MLME_QUEUE_ELEM *Elem);
    VOID (*sae_auth_rsp_action)(PRTMP_ADAPTER pAd, MLME_QUEUE_ELEM *Elem);
#endif
};
```

### CNTL FSM 枚举定义（`include/rtmp_def.h:1205`）

**状态**：
| 状态 | 值 |
|------|-----|
| CNTL_IDLE | 0 |
| CNTL_WAIT_SYNC | 1 |
| CNTL_WAIT_AUTH | 2 |
| CNTL_WAIT_AUTH2 | 3 |
| CNTL_WAIT_DEAUTH | 4 |
| CNTL_WAIT_ASSOC | 5 |
| CNTL_WAIT_DISASSOC | 6 |
| MAX_CNTL_STATE | 7 |

**事件**：
| 事件 | 值 |
|------|-----|
| CNTL_MACHINE_BASE / CNTL_MLME_CONNECT | 0 |
| CNTL_MLME_JOIN_CONF | 1 |
| CNTL_MLME_AUTH_CONF | 2 |
| CNTL_MLME_ASSOC_CONF | 3 |
| CNTL_MLME_REASSOC_CONF | 4 |
| CNTL_MLME_DISCONNECT | 5 |
| CNTL_MLME_DEAUTH_CONF | 6 |
| CNTL_MLME_DISASSOC_CONF | 7 |
| CNTL_MLME_SCAN | 8 |
| CNTL_MLME_SCAN_FOR_CONN | 9 |
| CNTL_MLME_FAIL | 10 |
| CNTL_MLME_RESET_TO_IDLE | 11 |
| MAX_CNTL_MSG | 12 |

### AUTH FSM 枚举定义（`include/rtmp_def.h:1491`）

**状态**：
| 状态 | 值 |
|------|-----|
| AUTH_FSM_IDLE | 0 |
| AUTH_FSM_WAIT_SEQ2 | 1 |
| AUTH_FSM_WAIT_SEQ4 | 2 |
| AUTH_FSM_WAIT_SAE | 3 |
| AUTH_FSM_MAX_STATE | 4 |

**事件**：
| 事件 | 值 | 方向 |
|------|-----|------|
| AUTH_FSM_MLME_AUTH_REQ | 0 | STA |
| AUTH_FSM_PEER_AUTH_EVEN | 1 | STA |
| AUTH_FSM_PEER_AUTH_ODD | 2 | STA |
| AUTH_FSM_AUTH_TIMEOUT | 3 | — |
| AUTH_FSM_PEER_DEAUTH | 4 | — |
| AUTH_FSM_MLME_DEAUTH_REQ | 5 | — |
| AUTH_FSM_PEER_AUTH_REQ | 6 | AP |
| AUTH_FSM_PEER_AUTH_CONF | 7 | AP |
| AUTH_FSM_SAE_AUTH_REQ | 8 | STA SAE |
| AUTH_FSM_SAE_AUTH_RSP | 9 | STA SAE |
| AUTH_FSM_HOSTAPD_AUTH_REQ | 10 | AP (cfg80211) |
| AUTH_FSM_HOSTAPD_AUTH_RSP | 11 | AP (cfg80211) |
| AUTH_FSM_MAX_MSG | 12 / 10 | RT_CFG80211条件 |

---

## 1. `ap_mgmt_cntl.c` (114行) — AP控制面Ops注册

### 文件性质
全局变量`ap_cntl_api_ops`的定义 + AP模式的`_cntl_api_ops`实现。

### 调用链

```
ap_cntl_init(wdev)
  └→ wdev->cntl_api = &ap_cntl_api_ops     // 注册3个hook
      ├── .cntl_disconnect_proc = ap_cntl_disconnect_proc
      ├── .cntl_scan_proc = ap_cntl_scan
      └── .cntl_error_handle = ap_cntl_error_handle
```

### 函数1：`ap_cntl_scan()` (L25-56)
**入口**：`cntl_api->cntl_scan_proc(Elem)` → 由`cntl_mlme_scan()` (fsm_cntl.c:101)调用

**代码摘要**：
1. 从`Elem->wdev`取得`wdev`和`pAd`
2. **检查**：`pAd == NULL` → 打错误日志，返回 `FALSE`
3. **条件编译** `#ifdef CONFIG_ATE`：若ATE_ON(pAd)返回TRUE → 返回`FALSE`
4. 调用`MlmeEnqueueWithWdev(pAd, SYNC_FSM, SYNC_FSM_SCAN_REQ, ...)`入队扫描请求
   - 成功(返回TRUE) → 调用`RTMP_MLME_HANDLER(pAd)`唤醒MLME线程 + `cntl_fsm_state_transition(wdev, CNTL_WAIT_SYNC, __func__)` → 返回`TRUE`
   - 失败 → 直接返回`FALSE`

**返回值处理**：
- 返回`FALSE`时：调用者`cntl_mlme_scan()` (fsm_cntl.c:119) 检查到ret==FALSE后，释放ChannelOp
- 返回`TRUE`时：正常扫描流程

**异常路径**：
1. `pAd == NULL` → 直接FALSE，不做清理
2. ATE运行中 → 直接FALSE
3. `MlmeEnqueueWithWdev`失败（队列满/if down/暂停等） → FALSE（不释放ChannelOp，调用者处理）

**关键变量**：
- `Elem` → 局部，从参数强制转换
- `wdev`, `pAd` → 从Elem解引用，无NULL检查继承

### 函数2：`ap_cntl_error_handle()` (L58-73)
**入口**：`cntl_api->cntl_error_handle(Elem)` → 由`cntl_mlme_error_handle()` (fsm_cntl.c:291)调用

**代码摘要**：
1. 解引用`Elem->wdev`得`pAd`, `wdev`
2. `ASSERT(pAd)` — 若pAd为空直接断言挂死
3. 第二次无意义地取`wdev = Elem->wdev`
4. 函数体为空（没有错误处理逻辑）

**异常路径**：
- `ASSERT`在release build可能被编译为空 → pAd=NULL时继续执行但无事发生

**静默错误**：没有任何实质性错误处理代码。

### 函数3：`ap_cntl_disconnect_proc()` (L75-105)
**入口**：`cntl_api->cntl_disconnect_proc(Elem)` → 由`cntl_mlme_disconnect()` (fsm_cntl.c:93)调用

**代码摘要**：
1. 从`Elem->Msg`解析为`CNTL_MLME_DISCONNECT_STRUCT`
2. 拷贝`reason`和`addr`到栈上的`MLME_DISCONNECT_STRUCT`
3. 根据`cntl_disconn_type`分支：
   - `CNTL_DEAUTH` → 入队`AUTH_FSM, AUTH_FSM_MLME_DEAUTH_REQ` → 状态切到`CNTL_WAIT_DEAUTH` → 唤醒MLME
   - `CNTL_DISASSOC` → 入队`ASSOC_FSM, ASSOC_FSM_MLME_DISASSOC_REQ` → 状态切到`CNTL_WAIT_DISASSOC` → 唤醒MLME

**返回值处理**：无返回值(VOID)，`MlmeEnqueueWithWdev`返回值被忽略。

**异常路径**：
1. `pAd`、`cntl_disconn`未做NULL检查（依赖调用者保证）
2. `MlmeEnqueueWithWdev`失败 → 状态机已进入WAIT状态但消息未入队 → 状态机永久卡住
3. `disconn_type`为未定义值 → 无事发生，状态机保持原状态

**关键变量**：
- `cntl_disconn_type`：决定deauth还是disassoc路径
- `mlme_disconn`：栈上局部结构体，内容从Elem->Msg拷贝

### 函数4：`ap_cntl_init()` (L107-114) — 初始化入口

```
VOID ap_cntl_init(struct wifi_dev *wdev)
{
    ap_cntl_api_ops.cntl_disconnect_proc = ap_cntl_disconnect_proc;
    ap_cntl_api_ops.cntl_scan_proc = ap_cntl_scan;
    ap_cntl_api_ops.cntl_error_handle = ap_cntl_error_handle;
    wdev->cntl_api = &ap_cntl_api_ops;
}
```
- 只注册3个ops（connect, join, auth, deauth, assoc, reassoc, disassoc, reset_all 全为NULL）
- AP模式在CNTL层不处理connect/auth/assoc等（由hostapd/userspace处理）

---

## 2. `fsm_auth.c` (833行) — 认证FSM调度层

### 文件性质
认证状态机的纯调度层，所有实际动作通过`auth_api`函数指针转发到AP或STA的实现。

### 2.1 初始化与状态表

#### `auth_fsm_init()` (L788-827)

```c
VOID auth_fsm_init(pAd, wdev, Sm, Trans[])
{
    // 初始化状态机：4状态, (10/12)消息, 默认错误处理=auth_fsm_msg_invalid_state
    // 起始状态=AUTH_FSM_IDLE, Base=AUTH_FSM_BASE(0)
    StateMachineInit(Sm, Trans, AUTH_FSM_MAX_STATE, AUTH_FSM_MAX_MSG,
                     auth_fsm_msg_invalid_state, AUTH_FSM_IDLE, AUTH_FSM_BASE);
    // 以下注册各(state, msg)→action的映射
```

**状态转移表**（完整）：

| 当前状态 | 事件 | 处理函数 |
|----------|------|---------|
| IDLE | MLME_AUTH_REQ (0) | `auth_fsm_mlme_auth_req_action` |
| IDLE | PEER_DEAUTH (4) | `auth_fsm_peer_deauth_action` |
| IDLE | PEER_AUTH_REQ (6) | `auth_fsm_peer_auth_req_action` |
| IDLE | PEER_AUTH_CONF (7) | `auth_fsm_peer_auth_confirm_action` |
| IDLE | MLME_DEAUTH_REQ (5) | `auth_fsm_mlme_deauth_req_action` |
| IDLE | **SAE_AUTH_REQ (8)** | `auth_fsm_sae_auth_req_action` (条件) |
| IDLE | **HOSTAPD_AUTH_REQ (10)** | `hostapd_auth_req` (条件) |
| IDLE | **HOSTAPD_AUTH_RSP (11)** | `hostapd_auth_resp` (条件) |
| WAIT_SEQ2 | PEER_AUTH_EVEN (1) | `auth_fsm_peer_auth_rsp_at_seq2_action` |
| WAIT_SEQ2 | PEER_DEAUTH (4) | `auth_fsm_peer_deauth_action` |
| WAIT_SEQ2 | AUTH_TIMEOUT (3) | `auth_fsm_auth_timeout_action` |
| WAIT_SEQ2 | MLME_DEAUTH_REQ (5) | `auth_fsm_mlme_deauth_req_action` |
| WAIT_SEQ4 | PEER_AUTH_EVEN (1) | `auth_fsm_peer_auth_rsp_at_seq4_action` |
| WAIT_SEQ4 | PEER_DEAUTH (4) | `auth_fsm_peer_deauth_action` |
| WAIT_SEQ4 | AUTH_TIMEOUT (3) | `auth_fsm_auth_timeout_action` |
| WAIT_SEQ4 | MLME_DEAUTH_REQ (5) | `auth_fsm_mlme_deauth_req_action` |
| WAIT_SAE | **SAE_AUTH_RSP (9)** | `auth_fsm_sae_auth_rsp_action` (条件) |
| WAIT_SAE | PEER_DEAUTH (4) | `auth_fsm_peer_deauth_action` (条件) |
| WAIT_SAE | AUTH_TIMEOUT (3) | `auth_fsm_auth_timeout_action` (条件) |
| *any* | *unregistered* | `auth_fsm_msg_invalid_state` (默认) |

### 2.2 调度函数模式分析

除`hostapd_auth_req`和`hostapd_auth_resp`外，所有auth_fsm_*_action函数遵循**完全相同的代理模式**：

```
函数auth_fsm_xxx_action(pAd, Elem)
  → wdev = Elem->wdev
  → auth_api = (struct _auth_api_ops *)wdev->auth_api
  → if (wdev)
      → if (auth_api->xxx) auth_api->xxx(pAd, Elem)
      → else 打印"wdev OK, xxx NULL/OK"
    else
      → 打印"wdev NULL"
      → return
```

**所有这类函数的共同问题**：
1. `ASSERT(wdev)` 再 `if (wdev)` — debug双保险，release无assert时wdev为NULL才进else分支
2. 函数指针NULL检查 → 不打error只是info级别日志
3. 返回值`VOID` → `auth_api->xxx`的返回值（如果有）被完全忽略
4. 部分函数有`log_time_begin/end`包裹（带时间统计的函数：mlme_auth_req, peer_auth_req, peer_auth_rsp_at_seq2, peer_auth_rsp_at_seq4, sae_auth_req, sae_auth_rsp）

### 2.3 `auth_fsm_msg_invalid_state()` (L51-65) — 默认错误处理

```
收到未注册(state, msg)组合的消息
  → 打印INFO日志（含当前状态、消息类型）
  → 调用 cntl_auth_assoc_conf(wdev, CNTL_MLME_AUTH_CONF, MLME_STATE_MACHINE_REJECT)
     → 向CNTL FSM报告认证失败
```

**无约束路径**：不修改auth状态机的CurrState。

### 2.4 `auth_fsm_state_transition()` (L67-81)

内联函数，直接赋值`wdev->auth_machine.CurrState = next_state`，打印状态切换日志，始终返回TRUE。

### 2.5 `hostapd_auth_req()` (L374-479) — cfg80211 FT认证请求

**条件编译**：`#ifdef RT_CFG80211_SUPPORT` + `#ifdef HOSTAPD_11R_SUPPORT`

**调用链**：
```
hostapd_auth_req(pAd, Elem)
  → 从Elem->Msg解析出802.11帧
  → get_apidx_by_addr(pAd, Fr->Hdr.Addr1) 找BSS
  → 遍历IE寻找EHT Multi-Link IE
     → 若找到：解析ML IE，构建ML连接请求
     → MacTableLookup → MacTableInsertEntry（若不存在）
  → 通过CFG80211OS_RxMgmt()上报给用户空间hostapd
```

**异常路径**：
1. `Elem == NULL` → return（L389）
2. `wdev == NULL` → return（L401）
3. `os_alloc_mem` 分配`ml_info`失败 → return（L418-422）
4. `mld_sta_idx == MLD_STA_NONE` → return（L441-446）
5. `Fr == NULL`或`MsgLen == 0` → 不进入CFG80211上报路径

**内存管理**：
- `ml_info`：os_alloc_mem → 用完后os_free_mem（L436-439）
- 若mld_sta_idx==MLD_STA_NONE提前return则ml_info已释放

### 2.6 `hostapd_auth_resp()` (L482-783) — cfg80211认证响应（核心函数，302行）

**条件编译**：`#ifdef RT_CFG80211_SUPPORT`

**调用链**：
```
hostapd_auth_resp(pAd, Elem)
  ├→ 参数验证：Elem==NULL → return
  ├→ 从Elem->Msg解析ieee80211_mgmt
  ├→ os_alloc_mem(pAd, &auth_info, sizeof(AUTH_FRAME_INFO))
  │   └→ 失败 → return（内存分配失败）
  ├→ MacTableLookup(pAd, mgmt->da) 查找现有entry
  ├→ [条件:DOT11W_PMF_SUPPORT] PMF && PortSecured → 跳过删除直接goto SendAuth
  ├→ BSSID不匹配 → MacTableDeleteEntry
  ├→ [条件:DOT11_N_SUPPORT] Entry存在 → ba_session_tear_down_all
  │
  ├→ [条件:HOSTAPD_11R_SUPPORT] FT认证 (auth_alg == AUTH_MODE_FT)
  │   ├→ MacTableInsertEntry（若不存在）
  │   ├→ 解析FT IE: MDIE, FTIE, RIC, RSN
  │   ├→ status_code == MLME_SUCCESS → AuthState=OPEN, Sst=AUTH
  │   └→ os_free_mem(auth_info); return
  │
  ├→ [条件:HOSTAPD_SAE_SUPPORT] SAE认证
  │   ├→ auth_transaction==1 → MacTableAuthReqClearMloEntry
  │   ├→ [条件:DOT11_EHT_BE] 解析ML IE → eht_build_multi_link_conn_req
  │   │   └→ mld_sta_idx==MLD_STA_NONE → goto auth_failure
  │   ├→ MacTableLookup → MacTableInsertEntry（若不存在）
  │   └→ status_code处理
  │
  ├→ Open System认证 (auth_alg == OPEN && !AKM_SHARED)
  │   ├→ MacTableInsertEntry（若不存在）
  │   ├→ AuthState=OPEN, Sst=AUTH（PMF/PORT_SECURED约束）
  │   └→ MAC表满 → 空语句（注释"what should we respond"）
  │
  └→ 其他算法（不支持的算法）
      ├→ [条件:EM_PLUS_SUPPORT+WAPP_SUPPORT] wapp通知拒绝
      └→ MacTableDeleteEntry

auth_failure:
  → os_free_mem(auth_info)
```

**异常路径汇总**：
1. `Elem == NULL` → 直接return（L502-504）
2. `os_alloc_mem`失败 → return（L516-519）
3. PMF/PortSecured → goto SendAuth，跳过entry清理
4. BSSID不匹配 → 删除entry
5. FT模式pEntry==NULL → 尝试Insert但若失败则后续代码跳过
6. SAE模式`eht_build_multi_link_conn_req`失败 → goto auth_failure（L691-696）
7. SAE模式pEntry==NULL → 尝试Insert
8. Open模式pEntry==NULL（MAC表满） → 空语句，静默失败（L760）
9. 不支持的算法 → 删除entry + 日志（L761-779）

**关键变量**：
- `auth_info`：堆上分配的AUTH_FRAME_INFO，最终在auth_failure处释放
- `pEntry`：MAC表条目，决定存在性/删除/插入
- `mld_sta_idx`：MLD STA索引，MLO连接的关键
- `mgmt->u.auth.auth_alg`：决定三种认证路径之一
- `mgmt->u.auth.status_code`：决定AuthState设置

**内存问题**：
- `auth_info`在FT路径提前os_free_mem后return（L661-662），不会漏
- 其他路径统一goto auth_failure释放
- `pEntry`不涉及堆内存，无泄漏风险

### 2.7 条件编译分支表

| 条件宏 | 影响的代码 | 位置 |
|--------|-----------|------|
| `DOT11_SAE_SUPPORT` / `SUPP_SAE_SUPPORT` | `auth_fsm_sae_auth_req_action`, `auth_fsm_sae_auth_rsp_action` + 状态表SAE行 | L311-370, L812-813 |
| `RT_CFG80211_SUPPORT` | `AUTH_FSM_MAX_MSG=12`(vs 10), HOSTAPD_AUTH_REQ/RSP帧类型定义, `hostapd_auth_req`, `hostapd_auth_resp` | L372-785, L818-823 |
| `HOSTAPD_11R_SUPPORT` | `hostapd_auth_req`(整个函数), FT解析部分 | L373-479, L556-664, L820 |
| `HOSTAPD_SAE_SUPPORT` | SAE路径分支 | L665-731 |
| `DOT11W_PMF_SUPPORT` | PMF跳过删除逻辑 | L530-534, L553, L742-745 |
| `DOT11_N_SUPPORT` | BA session teardown | L542-548 |
| `DOT11_EHT_BE` | ML IE解析, mld_addr, ml_ie | L493-496, L673-697 |
| `RADIUS_MAC_AUTH_SUPPORT` | Radius MAC认证流量控制 | L645-648, L652-659, L718-728 |
| `EM_PLUS_SUPPORT` + `WAPP_SUPPORT` | WAPP通知 | L768-773 |
| `DOT11V_MBSSID_SUPPORT` | MLME_QUEUE_ELEM中的nonTx_bss_query | mlme.h:1681 |

---

## 3. `fsm_cntl.c` (761行) — 控制/连接FSM调度层

### 文件性质
控制面（CNTL）状态机的核心调度 + 导出API。控制整个STA/AP的连接生命周期。

### 3.1 状态机初始化：`cntl_state_machine_init()` (L330-365)

```c
VOID cntl_state_machine_init(wdev, Sm, Trans[])
{
    // 设置消息检查器 cntl_fsm_msg_checker
    StateMachineSetMsgChecker(Sm, cntl_fsm_msg_checker);
    // 初始化：7状态, 12消息, 默认= cntl_mlme_error_handle, 起始=CNTL_IDLE, Base=CNTL_MACHINE_BASE
    StateMachineInit(Sm, Trans, MAX_CNTL_STATE, MAX_CNTL_MSG,
                     cntl_mlme_error_handle, CNTL_IDLE, CNTL_MACHINE_BASE);
    // 注册所有(state, msg)映射
    ...
    // 所有状态 × CNTL_MLME_RESET_TO_IDLE → cntl_mlme_reset_all_fsm
    for (i = 0; i < MAX_CNTL_STATE; i++)
        StateMachineSetAction(Sm, i, CNTL_MLME_RESET_TO_IDLE, cntl_mlme_reset_all_fsm);
}
```

**消息检查器`cntl_fsm_msg_checker`** (L299-328)：
- 检查`wdev->DevInfo.WdevActive` → 若不活跃则丢弃
- [条件:APCLI_SUPPORT] AP-STA组合下若STA接口无效则丢弃
- 丢弃时：调用`cntl_mlme_error_handle` + 强制复位到CNTL_IDLE

**完整状态转移表**：

| 当前状态 | 事件 | 处理函数 |
|----------|------|---------|
| IDLE | CONNECT | `cntl_mlme_connect` |
| IDLE | DISCONNECT | `cntl_mlme_disconnect` |
| IDLE | SCAN | `cntl_mlme_scan` |
| IDLE | JOIN_CONF | `cntl_mlme_join_conf` (repeater) |
| WAIT_SYNC | JOIN_CONF | `cntl_mlme_join_conf` |
| WAIT_SYNC | SCAN | `cntl_mlme_scan` |
| WAIT_AUTH | AUTH_CONF | `cntl_mlme_auth_conf` |
| WAIT_AUTH | DISCONNECT | `cntl_mlme_disconnect` |
| WAIT_AUTH2 | AUTH_CONF | `cntl_mlme_auth2_conf` |
| WAIT_AUTH2 | DISCONNECT | `cntl_mlme_disconnect` |
| WAIT_DEAUTH | DEAUTH_CONF | `cntl_mlme_deauth_conf` |
| WAIT_ASSOC | ASSOC_CONF | `cntl_mlme_assoc_conf` |
| WAIT_ASSOC | REASSOC_CONF | `cntl_mlme_reassoc_conf` |
| WAIT_ASSOC | DISCONNECT | `cntl_mlme_disconnect` |
| WAIT_DISASSOC | DISASSOC_CONF | `cntl_mlme_disassoc_conf` |
| *any* | RESET_TO_IDLE | `cntl_mlme_reset_all_fsm` |
| *其他未注册* | — | `cntl_mlme_error_handle`(默认) |

### 3.2 调度函数分析

**所有`cntl_mlme_*`调度函数遵循同一模式**：

```
cntl_mlme_xxx(pAd, Elem)
  → wdev = Elem->wdev
  → cntl_api = (struct _cntl_api_ops *)wdev->cntl_api
  → if (cntl_api->cntl_xxx)
      → cntl_api->cntl_xxx(Elem/wdev/...)
    else
      → 打印"No cntl_xxx hook api"
```

**涉及的调度函数**：

| 函数名 | 行号 | API函数指针 | 参数形式 |
|--------|------|------------|---------|
| `cntl_mlme_connect` | L65 | `cntl_api->cntl_connect_proc` | `(wdev, Elem->Msg, Elem->MsgLen)` |
| `cntl_mlme_disconnect` | L83 | `cntl_api->cntl_disconnect_proc` | `(Elem)` |
| `cntl_mlme_scan` | L101 | `cntl_api->cntl_scan_proc` | `(Elem)` → 返回`BOOLEAN` |
| `cntl_mlme_join_conf` | L127 | `cntl_api->cntl_join_conf` | `(Elem)` |
| `cntl_mlme_auth_conf` | L145 | `cntl_api->cntl_auth_conf` | `(Elem)` |
| `cntl_mlme_auth2_conf` | L163 | `cntl_api->cntl_auth2_conf` | `(Elem)` |
| `cntl_mlme_deauth_conf` | L181 | `cntl_api->cntl_deauth_conf` | `(Elem)` |
| `cntl_mlme_assoc_conf` | L199 | `cntl_api->cntl_assoc_conf` | `(Elem)` |
| `cntl_mlme_reassoc_conf` | L217 | `cntl_api->cntl_reassoc_conf` | `(Elem)` |
| `cntl_mlme_disassoc_conf` | L235 | `cntl_api->cntl_disassoc_conf` | `(Elem)` |
| `cntl_mlme_reset_all_fsm` | L253 | `cntl_api->cntl_reset_all_fsm_proc` | `(Elem)` |

**特殊处理**：

**`cntl_mlme_scan`** (L101-125)：
- 调用`cntl_scan_proc`并检查返回值
- 若返回FALSE → 获取ChannelOpOwner，若为CH_OP_OWNER_SCAN则ReleaseChannelOpCharge

**`cntl_mlme_error_handle`** (L271-297)：
- 记录错误日志（包含当前状态和消息类型）
- 特例判断：`CNTL_MLME_SCAN` → 调用`cntl_scan_conf(wdev, MLME_INVALID_FORMAT)`报告扫描失败
- 调用`cntl_api->cntl_error_handle(Elem)`

### 3.3 导出API函数（"Export API" L367-761）

所有导出函数无EXPORT_SYMBOL宏标记，仅在内部头文件声明。

#### `cntl_connect_request()` (L368-432) — 连接请求入口

**调用链**：
```
cntl_connect_request(wdev, conn_type, data_len, data)
  ├→ pAd = (RTMP_ADAPTER *)wdev->sys_handle
  ├→ pAd == NULL → return FALSE
  ├→ os_alloc_mem → 分配 CNTL_MLME_CONNECT_STRUCT + data_len
  │   └→ 失败 → return FALSE
  ├→ [检查] GetCurrentChannelOpOwner
  │   └→ SCAN或PARTIAL_SCAN → 释放内存，return FALSE
  ├→ [检查] cntl_idle(wdev)
  │   └→ 非IDLE → 释放内存，return FALSE（打印各FSM状态）
  ├→ 拷贝data到cntl_conn
  ├→ wdev_fsm_init(wdev)  ← **重要：重新初始化所有FSM**
  ├→ MlmeEnqueueWithWdev(pAd, MLME_CNTL_STATE_MACHINE, CNTL_MLME_CONNECT, ...)
  │   └→ 入队成功 → RTMP_MLME_HANDLER唤醒MLME线程
  ├→ os_free_mem(cntl_conn)  ← **注意：消息已拷贝到Elem->Msg，立即释放**
  └→ return TRUE
```

**异常路径**：
1. pAd==NULL → return FALSE（L380-383）
2. os_alloc_mem失败（cntl_conn==NULL）→ return FALSE（L426-431）
3. 扫描进行中 → return FALSE（L394-399）
4. CNTL非IDLE → return FALSE（L401-411）
5. MlmeEnqueueWithWdev失败 → 不处理（内存已释放，返回TRUE是假阳性）

**关键问题**：
- L401：`cntl_idle(wdev)`检查条件宽松，但返回值被忽略（进入if体）—— 实际上L401的`if (!cntl_idle(wdev))`若为TRUE（非IDLE）才进入，逻辑正确
- L415：`wdev_fsm_init(wdev)`强制重置所有FSM，可能导致正在进行的操作被中断

#### `cntl_disconnect_request()` (L434-467) — 断连请求入口

**调用链**：
```
cntl_disconnect_request(wdev, disconn_type, addr, reason)
  ├→ 构造CNTL_MLME_DISCONNECT_STRUCT（栈上）
  ├→ pAd == NULL → return FALSE
  ├→ MlmeEnqueueWithWdev(pAd, MLME_CNTL_STATE_MACHINE, CNTL_MLME_DISCONNECT, ...)
  │   入队成功/失败 返回值被忽略
  └→ RTMP_MLME_HANDLER(pAd); return TRUE
```

**异常路径**：pAd==NULL → FALSE。MlmeEnqueueWithWdev失败 → 返回TRUE（假阳性）。

#### `cntl_scan_request()` (L469-505) — 扫描请求入口

**调用链**：
```
cntl_scan_request(wdev, mlme_scan_request)
  ├→ pAd == NULL → return FALSE
  ├→ [条件:APCLI_RANDOM_MAC_SUPPORT] 随机MAC
  ├→ MlmeEnqueueWithWdev(... CNTL_MLME_SCAN ...)
  │   ├→ 成功 → RTMP_MLME_HANDLER(pAd)
  │   └→ 失败 → ReleaseChannelOpCharge（若owner为SCAN）
  └→ return TRUE（即使入队失败也返回TRUE）
```

**异常路径**：pAd==NULL → FALSE。入队失败返回TRUE（假阳性）。

#### `cntl_scan_conf()` (L507-658) — 扫描结果处理（最长的函数，152行）

**调用链**：
```
cntl_scan_conf(wdev, status)
  ├→ pAd == NULL → return FALSE
  ├→ ScanInfo->bImprovedScan = FALSE
  ├→ [条件:LED_CONTROL_SUPPORT] 恢复LED
  ├→ [条件:DOT11N_DRAFT3] 2040共存
  ├→ status == MLME_SUCCESS → bss_table_maintenance + 无线事件上报
  ├→ 省电模式处理
  ├→ full_reset:
  │   ├→ cntl_fsm_state_transition(wdev, CNTL_IDLE, __func__)
  │   ├→ 还原主信道
  │   ├→ 启用各BSS的Beacon发送
  │   ├→ ScanCtrl状态清理
  │   ├→ ReleaseChannelOpCharge / PARTIAL_SCAN清理
  │   ├→ mark_scan_end_on_wdev
  │   └→ [条件:APCLI_CFG80211_SUPPORT] RTEnqueueInternalCmd(CMDTHREAD_SCAN_END)
  └→ return TRUE
```

**异常路径**：
1. pAd==NULL → FALSE（L522-526）
2. wdev_type==STA但pStaCfg==NULL → goto full_reset（跳过省电和2040处理）
3. ASSERT(pEntry) → release模式可能继续，goto full_reset

#### `cntl_join_start_conf()` (L660-681)
- 入队`CNTL_MLME_JOIN_CONF`事件

#### `cntl_auth_assoc_conf()` (L683-715) — 认证/关联结果通知CNTL

**调用链**：
```
cntl_auth_assoc_conf(wdev, event_type, reason)
  ├→ pAd == NULL → return FALSE
  ├→ 特殊过滤：DISASSOC_CONF且当前状态不是WAIT_DISASSOC → return FALSE（忽略）
  ├→ MlmeEnqueueWithWdev(... event_type, reason ...)
  └→ RTMP_MLME_HANDLER(pAd); return TRUE
```

**关键**：DISASSOC_CONF状态检查阻止了乱序/过期消息。

#### `cntl_do_disassoc_now()` (L717-724)
- 检查当前状态是否为`CNTL_WAIT_DISASSOC`

#### `cntl_idle()` (L726-730)
- `wdev->cntl_machine.CurrState == CNTL_IDLE ? TRUE : FALSE`

#### `cntl_fsm_reset()` (L732-735)
- `cntl_fsm_state_transition(wdev, CNTL_IDLE, __func__)`

#### `cntl_reset_all_fsm_in_ifdown()` (L737-758)
- 入队`CNTL_MLME_RESET_TO_IDLE`事件，唤醒MLME线程

### 3.4 `cntl_fsm_state_transition()` (L49-63)

内联函数，直接赋值`wdev->cntl_machine.CurrState = next_state`，打印状态切换日志，返回TRUE。

---

## 条件编译表汇总

| 条件宏 | 出现文件 | 影响范围 |
|--------|---------|---------|
| `CONFIG_ATE` | ap_mgmt_cntl.c | 扫描时ATE检测跳过 |
| `CONFIG_AP_SUPPORT` | fsm_cntl.h | ap_cntl_init声明/桩函数二选一 |
| `CONFIG_STA_SUPPORT` | fsm_cntl.h | sta_cntl_init声明/桩函数二选一 |
| `RT_CFG80211_SUPPORT` | fsm_auth.c | AUTH_FSM_MAX_MSG扩展(+2), hostapd_auth_req/resp |
| `HOSTAPD_11R_SUPPORT` | fsm_auth.c | FT认证路径 |
| `HOSTAPD_SAE_SUPPORT` | fsm_auth.c | SAE认证路径 |
| `DOT11_SAE_SUPPORT` / `SUPP_SAE_SUPPORT` | fsm_auth.c | SAE FSM事件+处理函数 |
| `DOT11W_PMF_SUPPORT` | fsm_auth.c | PMF端口安全检查 |
| `DOT11_N_SUPPORT` | fsm_auth.c | BA session teardown |
| `DOT11_EHT_BE` | fsm_auth.c | MLO/EHT Multi-Link IE |
| `DOT11N_DRAFT3` | fsm_cntl.c | 2040共存 |
| `RADIUS_MAC_AUTH_SUPPORT` | fsm_auth.c | Radius MAC认证流量控制 |
| `EM_PLUS_SUPPORT` + `WAPP_SUPPORT` | fsm_auth.c | WAPP通知 |
| `APCLI_SUPPORT` | fsm_cntl.c | AP-STA混合模式下STA接口检查 |
| `APCLI_RANDOM_MAC_SUPPORT` | fsm_cntl.c | 随机MAC扫描 |
| `LED_CONTROL_SUPPORT` | fsm_cntl.c | 扫描LED指示 |
| `MAC_REPEATER_SUPPORT` | fsm_cntl.h | 中继模式下BssIdx/CliIdx扩展 |
| `MLME_MULTI_QUEUE_SUPPORT` | mlme.c | 多MLME队列 |
| `OFFCHANNEL_SCAN_FEATURE` | fsm_cntl.c | 脱道扫描 |
| `CONFIG_MAP_SUPPORT` | fsm_cntl.c | MAP扫描信道 |
| `APCLI_CFG80211_SUPPORT` | fsm_cntl.c | cfg80211扫描结束通知 |
| `VENDOR10_CUSTOM_FEATURE` | rtmp.h | DFS信道保持 |

---

## 函数指针表

| 指针位置 | 类型 | 注册点(AP) | 注册点(STA) |
|----------|------|-----------|-----------|
| `wdev->cntl_api` | `struct _cntl_api_ops*` | `ap_mgmt_cntl.c:ap_cntl_init` | `sta_mgmt_cntl.c:sta_cntl_init` |
| `wdev->auth_api` | `struct _auth_api_ops*` | `ap_mgmt_auth.c:ap_auth_init` | `sta_mgmt_auth.c:sta_auth_init` |
| `cntl_api->cntl_connect_proc` | 函数指针 | **未注册(NULL)** | `sta_cntl_connect_proc` |
| `cntl_api->cntl_disconnect_proc` | 函数指针 | `ap_cntl_disconnect_proc` | `sta_cntl_disconnect_proc` |
| `cntl_api->cntl_scan_proc` | 函数指针 | `ap_cntl_scan` | `sta_cntl_scan` |
| `cntl_api->cntl_error_handle` | 函数指针 | `ap_cntl_error_handle`(空) | `sta_cntl_error_handle` |
| `cntl_api->cntl_join_conf` | 函数指针 | **未注册(NULL)** | `sta_cntl_join_conf` |
| `cntl_api->cntl_auth_conf` | 函数指针 | **未注册(NULL)** | `sta_cntl_auth_conf` |
| `cntl_api->cntl_auth2_conf` | 函数指针 | **未注册(NULL)** | `sta_cntl_auth2_conf` |
| `cntl_api->cntl_deauth_conf` | 函数指针 | **未注册(NULL)** | `sta_cntl_deauth_conf` |
| `cntl_api->cntl_assoc_conf` | 函数指针 | **未注册(NULL)** | `sta_cntl_assoc_conf` |
| `cntl_api->cntl_reassoc_conf` | 函数指针 | **未注册(NULL)** | `sta_cntl_reassoc_conf` |
| `cntl_api->cntl_disassoc_conf` | 函数指针 | **未注册(NULL)** | `sta_cntl_disassoc_conf` |
| `cntl_api->cntl_reset_all_fsm_proc` | 函数指针 | **未注册(NULL)** | `sta_cntl_reset_all_fsm` |
| `auth_api->mlme_auth_req_action` | 函数指针 | **未注册(NULL)** | `sta_mlme_auth_req_action` |
| `auth_api->auth_timeout_action` | 函数指针 | **未注册(NULL)** | `sta_auth_timeout_action` |
| `auth_api->peer_auth_req_action` | 函数指针 | `ap_peer_auth_req_at_idle_action` | **未注册(NULL)** |
| `auth_api->peer_auth_rsp_at_seq2_action` | 函数指针 | **未注册(NULL)** | `sta_peer_auth_rsp_at_seq2_action` |
| `auth_api->peer_auth_rsp_at_seq4_action` | 函数指针 | **未注册(NULL)** | `sta_peer_auth_rsp_at_seq4_action` |
| `auth_api->peer_auth_confirm_action` | 函数指针 | `ap_peer_auth_confirm_action` | **未注册(NULL)** |
| `auth_api->mlme_deauth_req_action` | 函数指针 | `ap_mlme_deauth_req_action` | `sta_mlme_deauth_req_action` |
| `auth_api->peer_deauth_action` | 函数指针 | `ap_peer_deauth_action` | `sta_peer_deauth_action` |
| `auth_api->sae_auth_req_action` | 函数指针(条件) | — | `sta_sae_auth_req_action` |
| `auth_api->sae_auth_rsp_action` | 函数指针(条件) | — | `sta_sae_auth_rsp_action` |

---

## 未检查返回值表

| 函数 | 被忽略的返回值 | 行号 | 潜在影响 |
|------|--------------|------|---------|
| `ap_cntl_disconnect_proc` | `MlmeEnqueueWithWdev` | L92, L98 | 入队失败后状态机进入WAIT态但无消息处理，永久卡住 |
| `cntl_connect_request` | `MlmeEnqueueWithWdev` | L416 | 入队失败返回TRUE（假阳性） |
| `cntl_disconnect_request` | `MlmeEnqueueWithWdev` | L457 | 同上 |
| `cntl_scan_request` | `MlmeEnqueueWithWdev` | L494 | 入队失败返回TRUE（假阳性），但独立的失败处理释放了ChannelOp |
| `cntl_join_start_conf` | `MlmeEnqueueWithWdev` | L672 | 入队失败返回TRUE |
| `cntl_auth_assoc_conf` | `MlmeEnqueueWithWdev` | L706 | 同上 |
| `cntl_reset_all_fsm_in_ifdown` | `MlmeEnqueueWithWdev` | L749 | 同上 |
| `auth_fsm_*_action` (所有代理函数) | `auth_api->xxx`的返回值 | 多处 | 底层动作失败无法传递到调度层 |

---

## 静默错误表

| 位置 | 问题 | 行号 | 严重性 |
|------|------|------|--------|
| `ap_cntl_error_handle` | 函数体为空，ASSERT后无实际错误处理 | L73 | 中 |
| `ap_mgmt_cntl.c` | AP模式只注册3/12个cntl_api ops，其余为NULL | L110-113 | 低(设计如此) |
| `hostapd_auth_resp` | Open System认证MAC表满时空语句 | L760 | 高(客户端被静默忽略) |
| `auth_fsm_msg_invalid_state` | 收到无效(state,msg)组合仅打日志+report，状态机保持原状态 | L51-65 | 中 |
| `cntl_mlme_scan` | cntl_scan_proc返回FALSE时只释放ChannelOp | L119-124 | 低 |
| `cntl_connect_request` | 内存释放后MlmeEnqueueWithWdev失败不处理 | L416-424 | 中 |
| `cntl_fsm_msg_checker` | 消息丢弃时强制复位CNTL_IDLE但不通知上层 | L317-325 | 中 |
| 所有调度函数 | auth_api/cntl_api ops为NULL时仅打印ERROR日志 | 多处 | 低 |

---

## 调用链条数统计

| 类别 | 条数 |
|------|------|
| 完整调用链（入口→有源码） | 13条 |
| 其中直通有源码 | 8条（auth_api->xxx） |
| 其中内部处理 | 5条 |

### 按入口分类的调用链

#### CNTL FSM (fsm_cntl.c)

1. **`cntl_connect_request`** → `MlmeEnqueueWithWdev` → `RTMP_MLME_HANDLER` → MLME线程 → `StateMachinePerformAction` → `cntl_mlme_connect` → `cntl_api->cntl_connect_proc` (AP:NULL, STA:sta_mgmt_cntl.c)

2. **`cntl_disconnect_request`** → `MlmeEnqueueWithWdev` → `cntl_mlme_disconnect` → `cntl_api->cntl_disconnect_proc` (AP: `ap_cntl_disconnect_proc` → 入队AUTH_FSM/ASSOC_FSM)

3. **`cntl_scan_request`** → `MlmeEnqueueWithWdev` → `cntl_mlme_scan` → `cntl_api->cntl_scan_proc` (AP: `ap_cntl_scan` → 入队SYNC_FSM → `cntl_fsm_state_transition`)

4. **`cntl_scan_conf`** → `bss_table_maintenance` / `UpdateBeaconHandler` / `ReleaseChannelOpCharge` / `mark_scan_end_on_wdev`

5. **`cntl_auth_assoc_conf`** → `MlmeEnqueueWithWdev` → `cntl_mlme_auth_conf/auth2_conf/deauth_conf/assoc_conf/disassoc_conf` → `cntl_api->cntl_xxx`

6. **`cntl_join_start_conf`** → `MlmeEnqueueWithWdev` → `cntl_mlme_join_conf` → `cntl_api->cntl_join_conf`

7. **`cntl_reset_all_fsm_in_ifdown`** → `MlmeEnqueueWithWdev` → `cntl_mlme_reset_all_fsm` → `cntl_api->cntl_reset_all_fsm_proc`

#### AUTH FSM (fsm_auth.c)

8. **`auth_fsm_mlme_auth_req_action`** → `auth_api->mlme_auth_req_action` (STA: sta_mgmt_auth.c)

9. **`auth_fsm_mlme_deauth_req_action`** → `auth_api->mlme_deauth_req_action` (AP: ap_mgmt_auth.c, STA: sta_mgmt_auth.c)

10. **`auth_fsm_peer_auth_req_action`** → `auth_api->peer_auth_req_action` (AP: ap_mgmt_auth.c)

11. **`auth_fsm_peer_auth_confirm_action`** → `auth_api->peer_auth_confirm_action` (AP: ap_mgmt_auth.c)

12. **`auth_fsm_peer_auth_rsp_at_seq2/4_action`** → `auth_api->peer_auth_rsp_at_seq2/4_action` (STA: sta_mgmt_auth.c)

13. **`auth_fsm_peer_deauth_action`** → `auth_api->peer_deauth_action` (AP/STA)

14. **`auth_fsm_auth_timeout_action`** → `auth_api->auth_timeout_action` (STA)

15. **`hostapd_auth_req`** → `CFG80211OS_RxMgmt`(有源码) / `MacTableLookup/InsertEntry` / `eht_build_multi_link_conn_req`

16. **`hostapd_auth_resp`** → `MacTableLookup/InsertEntry/DeleteEntry` / `ba_session_tear_down_all` / `FT_FillMdIeInfo` / `eht_build_multi_link_conn_req` / `MlmeDeAuthAction`

#### AP CNTL (ap_mgmt_cntl.c)

17. **`ap_cntl_scan`** → `MlmeEnqueueWithWdev(SYNC_FSM)` → `cntl_fsm_state_transition(CNTL_WAIT_SYNC)`

18. **`ap_cntl_disconnect_proc`** → 入队AUTH_FSM/ASSOC_FSM → `cntl_fsm_state_transition(CNTL_WAIT_DEAUTH/CNTL_WAIT_DISASSOC)`

19. **`ap_cntl_init`** → 注册3个ops到全局`ap_cntl_api_ops`，赋值`wdev->cntl_api`

---

## 涉及文件清单

| 文件路径 | 行数 | 角色 |
|----------|------|------|
| `common/fsm/ap_mgmt_cntl.c` | 114 | AP cntl ops实现 |
| `common/fsm/sta_mgmt_cntl.c` | 4240+ | STA cntl ops实现 |
| `common/fsm/fsm_auth.c` | 833 | 认证FSM调度层 |
| `common/fsm/fsm_cntl.c` | 761 | 控制FSM调度+导出API |
| `common/fsm/ap_mgmt_auth.c` | 1827 | AP认证FSM实现 |
| `common/fsm/sta_mgmt_auth.c` | 1010+ | STA认证FSM实现 |
| `common/mlme.c` | 6300+ | 状态机引擎+MLME队列 |
| `include/common/fsm/fsm_cntl.h` | 166 | CNTL类型定义+API声明 |
| `include/common/fsm/fsm_auth.h` | 70 | AUTH类型定义+API声明 |
| `include/rtmp_def.h` | 2604 | FSM枚举/常量定义 |
| `include/rtmp.h` | 13505 | wifi_dev定义+函数声明 |
| `include/mlme.h` | 2300+ | MLME队列+状态机类型 |
| `include/common/debug.h` | 440+ | MTWF_DBG调试宏 |
| `include/common/mt_os_util.h` | 156 | OS内存操作函数声明 |
| `os/linux/rt_linux.c` | 3160+ | os_alloc_mem/free_mem/move_mem实现 |
| `common/wdev.c` | 620+ | wdev_fsm_init |

---

## 总体架构结论

```
Userspace (hostapd/wpa_supplicant)
    |
    | cfg80211/monitor
    v
[wifi_dev] ← 核心数据结构，通过sys_handle指向pAd
    |
    ├── cntl_machine (CNTL FSM) ← 控制连接生命周期
    │   ├── cntl_api (函数指针表)
    │   │   ├── AP: ap_mgmt_cntl.c (仅3个ops)
    │   │   └── STA: sta_mgmt_cntl.c (完整12个ops)
    │   └── MLME队列交互 (MlmeEnqueueWithWdev)
    │
    ├── auth_machine (AUTH FSM) ← 802.11认证握手
    │   ├── auth_api (函数指针表)
    │   │   ├── AP: ap_mgmt_auth.c (响应认证请求)
    │   │   └── STA: sta_mgmt_auth.c (发起认证请求)
    │   └── 通过cntl_auth_assoc_conf汇报结果给CNTL
    │
    └── assoc_machine (ASSOC FSM) ← 802.11关联
```

**关键设计决策**：
1. **分层代理模式**：`fsm_cntl.c`和`fsm_auth.c`是纯调度层，不包含任何协议逻辑，所有动作通过函数指针转发
2. **AP/STA模式分离**：同一套FSM框架，ops注册点不同（ap_cntl_init vs sta_cntl_init, ap_auth_init vs sta_auth_init）
3. **无锁状态切换**：`cntl_fsm_state_transition`和`auth_fsm_state_transition`直接赋值，无锁保护
4. **消息队列驱动**：所有FSM事件通过MlmeEnqueueWithWdev入队，由MLME线程串行处理
5. **有源码**：`MacTable*`, `eht_*`, `CFG80211OS_RxMgmt`, `FT_Fill*`均为有源码（MTK预编译对象层）

**发现的编码问题**：
1. 假阳性返回：多个函数在MlmeEnqueueWithWdev失败后仍返回TRUE
2. 状态机挂起风险：入队失败后状态已切换但消息未入队
3. ASSER仅在debug有效：release模式下pAd为NULL的检查链不完整
4. MAC表满时Open System认证静默忽略客户端
5. AP模式cntl层connect/auth/assoc等ops为NULL，依赖userspace

**边界标记**：未发现`EXPORT_SYMBOL`使用，所有API通过头文件声明和内部链接使用。
