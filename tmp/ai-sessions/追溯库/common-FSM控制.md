# FSM 认证与控制状态机追溯 — 同一 FSM 框架

> 基于 mt_wifi7 代码库追溯。三个文件通过同一个 `STATE_MACHINE` 框架、同一个 `struct wifi_dev` 实例连接在一起。

---

## 1. FSM 框架核心（`mlme.h`）

定义在 `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/mlme.h`：

```c
typedef VOID(*STATE_MACHINE_FUNC)(VOID *pAd, MLME_QUEUE_ELEM *Elem);
typedef BOOLEAN (*STATE_MACHINE_MSG_CHECKER)(VOID *pAd, MLME_QUEUE_ELEM *Elem);

typedef struct _STATE_MACHINE {
    ULONG              Base;        // 消息编号偏移基址
    ULONG              NrState;     // 状态数量
    ULONG              NrMsg;       // 消息数量
    ULONG              CurrState;   // 当前状态
    STATE_MACHINE_FUNC *TransFunc;  // [NrState x NrMsg] 动作函数表
    // ... msg_checker 等
} STATE_MACHINE;
```

关键 API（`rtmp.h`）：
- `StateMachineInit()` — 初始化状态机：状态数、消息数、默认处理函数、初始状态、基址
- `StateMachineSetAction()` — 注册 `(状态, 消息) → 动作函数`
- `StateMachineSetMsgChecker()` — 注册消息预检查函数
- `StateMachinePerformAction()` — 执行动作派发（主循环中调用）

---

## 2. 三者共享的数据载体 — `struct wifi_dev`

定义在 `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h:2700-2710`：

```c
struct wifi_dev {
    // ... 其他字段 ...

    /* ---- 新 FSM 段 ---- */
    STATE_MACHINE       assoc_machine;
    STATE_MACHINE_FUNC  assoc_func[ASSOC_FUNC_SIZE];
    VOID               *assoc_api;

    STATE_MACHINE       cntl_machine;         // ← 控制 FSM 实例
    STATE_MACHINE_FUNC  cntl_func[CNTL_FUNC_SIZE]; // 控制 FSM 函数表
    VOID               *cntl_api;            // ← 多态 ops 指针（AP/STA 各自实现）

    STATE_MACHINE       auth_machine;         // ← 认证 FSM 实例
    STATE_MACHINE_FUNC  auth_func[AUTH_FSM_FUNC_SIZE]; // 认证 FSM 函数表
    VOID               *auth_api;            // ← 多态 ops 指针（AP/STA 各自实现）

    // ... 其他字段 ...
};
```

**每个 `wifi_dev` 拥有三套完整的 FSM 实例**，每个 FSM 由 `STATE_MACHINE` + `STATE_MACHINE_FUNC[]` 函数表 + `*_api` 多态 ops 三部分组成。

---

## 3. FSM 初始化时序 — `wdev_fsm_init()`

定义在 `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/wdev.c:616`：

```c
VOID wdev_fsm_init(struct wifi_dev *wdev)
{
    sync_fsm_ops_init(wdev);                                              // SYNC FSM ops 初始化（非 STATE_MACHINE，是 ops 指针）
    cntl_state_machine_init(wdev, &wdev->cntl_machine, wdev->cntl_func); // 控制 FSM (fsm_cntl.c)
    auth_fsm_init((PRTMP_ADAPTER)wdev->sys_handle, wdev,                  // 认证 FSM (fsm_auth.c)
                  &wdev->auth_machine, wdev->auth_func);
    assoc_fsm_init((PRTMP_ADAPTER)wdev->sys_handle, wdev,                // 关联 FSM
                   &wdev->assoc_machine, wdev->assoc_func);
}
```

**初始化顺序**：SYNC ops → CNTL FSM → AUTH FSM → ASSOC FSM。

---

## 4. 消息派发 — MLME 主循环中的 `Machine` 路由

定义在 `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/mlme.c:1381-1412`：

MLME 队列的每个 `Elem` 携带 `Machine` 字段，主循环 `switch (Elem->Machine)` 派发：

```c
case MLME_CNTL_STATE_MACHINE:    // Machine == 5, 对应 rtmp_def.h
    StateMachinePerformAction(pAd, &wdev->cntl_machine, Elem, CtrlCurrState);
    break;

case AUTH_FSM:                    // Machine == 2
    StateMachinePerformAction(pAd, &wdev->auth_machine, Elem, AuthCurrState);
    break;

case ASSOC_FSM:                   // Machine == 1
    StateMachinePerformAction(pAd, &wdev->assoc_machine, Elem, AssocCurrState);
    break;

case SYNC_FSM:                    // Machine == 4
    StateMachinePerformAction(pAd, &ScanCtrl->SyncFsm, Elem, SyncCurrState);
    break;
```

**同一 `StateMachinePerformAction()` 函数被三个 FSM 共用**，区别仅在于传入的 `STATE_MACHINE` 指针不同。

---

## 5. 三个文件如何对接

### 5.1 `ap_mgmt_cntl.c` — AP 端策略实现（第 114 行入口）

**文件名**：`common/fsm/ap_mgmt_cntl.c`

```c
VOID ap_cntl_init(struct wifi_dev *wdev)
{
    ap_cntl_api_ops.cntl_disconnect_proc  = ap_cntl_disconnect_proc;
    ap_cntl_api_ops.cntl_scan_proc        = ap_cntl_scan;
    ap_cntl_api_ops.cntl_error_handle     = ap_cntl_error_handle;
    wdev->cntl_api = &ap_cntl_api_ops;    // ← 挂入 wifi_dev
}
```

- 这是 **AP 侧的多态 ops 实现**
- `cntl_disconnect_proc()` 中通过 `MlmeEnqueueWithWdev()` 向 `AUTH_FSM` / `ASSOC_FSM` 发消息，触发下游 FSM 状态转移
- `cntl_scan()` 向 `SYNC_FSM` 发 `SYNC_FSM_SCAN_REQ`，然后执行 `cntl_fsm_state_transition(wdev, CNTL_WAIT_SYNC, __func__)` 让 CNTL 自身进入等待同步状态
- 同一目录下的 `sta_mgmt_cntl.c` 提供 STA 侧实现（`sta_cntl_init()`），函数签名相同，挂接不同的回调函数

### 5.2 `fsm_cntl.c` — 控制状态机核心（第 761 行入口）

**文件名**：`common/fsm/fsm_cntl.c`

- **状态枚举**（`rtmp_def.h:1205-1230`）：
  - 状态：`CNTL_IDLE` → `CNTL_WAIT_SYNC` → `CNTL_WAIT_AUTH` → `CNTL_WAIT_AUTH2` → `CNTL_WAIT_ASSOC` → `CNTL_WAIT_DEAUTH` → `CNTL_WAIT_DISASSOC`
  - 消息：`CNTL_MLME_CONNECT` → `CNTL_MLME_AUTH_CONF` → `CNTL_MLME_ASSOC_CONF` → ... `CNTL_MLME_RESET_TO_IDLE`

- **状态机初始化**（`cntl_state_machine_init()`，`fsm_cntl.c:330`）：
  ```c
  StateMachineInit(Sm, Trans, MAX_CNTL_STATE, MAX_CNTL_MSG,
                   cntl_mlme_error_handle, CNTL_IDLE, CNTL_MACHINE_BASE);
  ```
  注册了消息检查器 `cntl_fsm_msg_checker()`，以及完整的 `(状态, 消息) → 动作` 映射表。

- **动作函数**（`fsm_cntl.c:65-269`）—— 每个动作函数通过 `wdev->cntl_api` 指针**委托给 AP 或 STA 的具体实现**：
  ```c
  static VOID cntl_mlme_disconnect(PRTMP_ADAPTER pAd, MLME_QUEUE_ELEM *Elem)
  {
      cntl_api = (struct _cntl_api_ops *)wdev->cntl_api;
      if (cntl_api->cntl_disconnect_proc)
          cntl_api->cntl_disconnect_proc(Elem);  // ← 调用 ap_mgmt_cntl.c 或 sta_mgmt_cntl.c
  }
  ```

- **导出 API**（`fsm_cntl.c:368-759`）—— 供上层调用的同步/异步入口：
  - `cntl_connect_request()` — 入口：检查 `cntl_idle()`，初始化所有 FSM（`wdev_fsm_init()`），入队 `CNTL_MLME_CONNECT`
  - `cntl_disconnect_request()` — 直接入队 `CNTL_MLME_DISCONNECT`
  - `cntl_scan_request()` — 入队 `CNTL_MLME_SCAN`
  - `cntl_scan_conf()` — 扫描完成回调，重置 `cntl_fsm_state_transition(wdev, CNTL_IDLE, ...)`
  - `cntl_auth_assoc_conf()` — 由下层 AUTH/ASSOC FSM 调用，入队认证/关联结果到 CNTL FSM
  - `cntl_fsm_reset()` — 强制回到 `CNTL_IDLE`
  - `cntl_reset_all_fsm_in_ifdown()` — 接口关闭时入队 `CNTL_MLME_RESET_TO_IDLE`

### 5.3 `fsm_auth.c` — 认证状态机核心（第 833 行入口）

**文件名**：`common/fsm/fsm_auth.c`

- **状态枚举**（`rtmp_def.h:1492-1517`）：
  - 状态：`AUTH_FSM_IDLE` → `AUTH_FSM_WAIT_SEQ2` → `AUTH_FSM_WAIT_SEQ4` → `AUTH_FSM_WAIT_SAE`
  - 消息：共 12 种，包含 `AUTH_FSM_MLME_AUTH_REQ`, `AUTH_FSM_PEER_AUTH_EVEN/ODD`, `AUTH_FSM_PEER_DEAUTH`, `AUTH_FSM_MLME_DEAUTH_REQ`, `AUTH_FSM_PEER_AUTH_REQ`, `AUTH_FSM_PEER_AUTH_CONF`, `AUTH_FSM_SAE_AUTH_REQ/RSP`, `AUTH_FSM_HOSTAPD_AUTH_REQ/RSP`

- **状态机初始化**（`auth_fsm_init()`，`fsm_auth.c:788-827`）：
  ```c
  StateMachineInit(Sm, Trans, AUTH_FSM_MAX_STATE, AUTH_FSM_MAX_MSG,
                   auth_fsm_msg_invalid_state, AUTH_FSM_IDLE, AUTH_FSM_BASE);
  ```
  注册了完整的 `(状态, 消息) → 动作` 表，包括 SAE 和 hostapd 扩展。

- **动作函数结构** —— 每个动作函数通过 `wdev->auth_api` 指针**委托给 AP 或 STA 实现**：
  ```c
  VOID auth_fsm_mlme_auth_req_action(PRTMP_ADAPTER pAd, MLME_QUEUE_ELEM *Elem)
  {
      auth_api = (struct _auth_api_ops *)wdev->auth_api;
      if (auth_api->mlme_auth_req_action)
          auth_api->mlme_auth_req_action(pAd, Elem);  // ← ap_auth.c 或 sta_auth.c
  }
  ```

- **与 CNTL FSM 的交互** —— `auth_fsm_msg_invalid_state()`（`fsm_auth.c:51-65`）：
  ```c
  // 当消息在当前状态无效时，通知 CNTL FSM
  cntl_auth_assoc_conf(Elem->wdev, CNTL_MLME_AUTH_CONF, Status);
  ```
  这是 AUTH → CNTL 的反向通知路径。

---

## 6. 三者协作的数据流（以 AP 端 station 连接为例）

```
应用层发起连接
    │
    ▼
cntl_connect_request()             ← fsm_cntl.c:368
    │  ┌─ wdev_fsm_init(wdev)      ← 确保所有 FSM 初始化
    │  └─ MlmeEnqueue(CNTL_MLME_CONNECT)
    ▼
MLME 主循环
    │  case MLME_CNTL_STATE_MACHINE:
    │  StateMachinePerformAction(&wdev->cntl_machine)
    ▼
cntl_mlme_connect()                ← fsm_cntl.c:65
    │  → cntl_api->cntl_connect_proc()
    │     (ap_mgmt_cntl.c 或 sta_mgmt_cntl.c)
    ▼
策略层发出认证请求
    │  MlmeEnqueue(AUTH_FSM, AUTH_FSM_MLME_AUTH_REQ)
    │  cntl_fsm_state_transition(wdev, CNTL_WAIT_AUTH)
    ▼
MLME 主循环
    │  case AUTH_FSM:
    │  StateMachinePerformAction(&wdev->auth_machine)
    ▼
auth_fsm_mlme_auth_req_action()    ← fsm_auth.c:110
    │  → auth_api->mlme_auth_req_action()
    │     (ap_auth.c 或 sta_auth.c)
    ▼
认证完成 → 通知 CNTL
    │  cntl_auth_assoc_conf(wdev, CNTL_MLME_AUTH_CONF, status)
    │  → MlmeEnqueue(MLME_CNTL_STATE_MACHINE, CNTL_MLME_AUTH_CONF)
    ▼
cntl_mlme_auth_conf()              ← fsm_cntl.c:145
    │  → cntl_api->cntl_auth_conf(Elem)
    │    (策略层处理认证结果，继续关联流程)
```

**关键协作模式**：
1. CNTL FSM 是整个连接流程的**编排者**，维护宏观连接状态
2. AUTH FSM（以及 ASSOC FSM）是**执行者**，处理具体协议交互
3. 下层 FSM 完成动作后通过 `cntl_auth_assoc_conf()` 回叫 CNTL FSM
4. AP/STA 策略差异通过 `wdev->cntl_api` / `wdev->auth_api` 多态指针解耦

---

## 7. FSM 函数表数据流总结

```
                    STATE_MACHINE 实例
                    ┌───────────────────────┐
                    │  Base, NrState, NrMsg │
                    │  CurrState            │
                    │  TransFunc[row*Msg+col]│ ← 二级函数指针
                    └───────────────────────┘
                              │
                ┌─────────────┼─────────────┐
                ▼             ▼             ▼
         cntl_func[]    auth_func[]    assoc_func[]
         (CNTL_FUNC_SIZE) (AUTH_FSM_FUNC_SIZE) (ASSOC_FUNC_SIZE)
                │             │             │
                ▼             ▼             ▼
         cntl_mlme_*    auth_fsm_*_action    assoc_fsm_*_action
                │             │             │
         ┌──────┴──────┐ ┌────┴────┐
         ▼              ▼ ▼         ▼
    ap_cntl_api_ops  sta_cntl   ap_auth_api_ops  sta_auth
    (ap_mgmt_cntl.c) (sta_mgmt) (ap_auth.c)     (sta_auth.c)
```

---

## 8. 涉及的源文件和头文件清单

| 文件 | 路径 | 作用 |
|---|---|---|
| `fsm_cntl.c` | `common/fsm/fsm_cntl.c` | 控制 FSM 实现及导出 API |
| `fsm_cntl.h` | `include/common/fsm/fsm_cntl.h` | CNTL API ops 结构体定义及函数声明 |
| `fsm_auth.c` | `common/fsm/fsm_auth.c` | 认证 FSM 实现 |
| `fsm_auth.h` | `include/common/fsm/fsm_auth.h` | AUTH API ops 结构体定义及函数声明 |
| `ap_mgmt_cntl.c` | `common/fsm/ap_mgmt_cntl.c` | AP 侧 cntl 多态实现（init 在第 114 行） |
| `sta_mgmt_cntl.c` | `common/fsm/sta_mgmt_cntl.c` | STA 侧 cntl 多态实现 |
| `mlme.h` | `include/mlme.h` | `STATE_MACHINE` 结构体和类型定义 |
| `rtmp_def.h` | `include/rtmp_def.h` | 枚举常量（CNTL/AUTH/ASSOC 状态、消息） |
| `rtmp.h` | `include/rtmp.h` | FSM API 声明（`StateMachineInit/SetAction/PerformAction`） |
| `wdev.c` | `common/wdev.c` | `wdev_fsm_init()` 统一初始化入口 |
| `mlme.c` | `common/mlme.c` | MLME 主循环，`Machine` 字段路由派发 |
