# 全链追溯报告：common/M14-2 三个文件

> 追溯日期：2026-07-11
> 目标文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/`
>   1. `rtmp_timer.c`（397 行）
>   2. `wifi_sys_notify.c`（118 行）
>   3. `rt_os_util.c`（330 行）
> 代码性质：MediaTek SDK，Ralink NDIS 架构，无 API 文档
> 追溯规则：逐行读，每 300 行中间报告，条件编译全分支，宏/函数指针追定义点，return/错误路径追边界

---

## 目录

- [文件 1：rtmp_timer.c](#文件-1-rtmp_timerc)
- [文件 2：wifi_sys_notify.c](#文件-2-wifi_sys_notifyc)
- [文件 3：rt_os_util.c](#文件-3-rt_os_utilc)
- [跨文件调用链汇总](#跨文件调用链汇总)
- [EXPORT_SYMBOL 边界标记](#export_symbol-边界标记)
- [锁/内存/循环行号表](#锁内存循环行号表)

---

## 文件 1：rtmp_timer.c

### 文件元信息

| 项目 | 内容 |
|------|------|
| 模块名 | rtmp_timer.c |
| 最初作者 | Shiang Tu, 2008-08-28 |
| 总行数 | 397 |
| 依赖 | `rt_config.h` → 全仓类型定义 |
| 条件编译主控 | `#ifdef RTMP_TIMER_TASK_SUPPORT`（包围 98% 代码） |
| 文件性质 | 定时器任务队列框架——将硬件定时器回调转为内核工作线程处理 |

### 1.1 关键宏定义追溯：`BUILD_TIMER_FUNCTION`

**定义位置**：`include/rtmp_timer.h:124`（`RTMP_TIMER_TASK_SUPPORT` + Linux ≥ 4.19）
**宏等价展开**（以 `MlmePeriodicExecTimer` 为例）：

```c
// 展开前：
BUILD_TIMER_FUNCTION(MlmePeriodicExecTimer);

// 展开后（RTMP_TIMER_TASK_SUPPORT + Linux ≥ 4.19 分支）：
void rtmp_timer_MlmePeriodicExecTimer(struct timer_list *_timer)
{
    PRALINK_TIMER_STRUCT _pTimer = from_timer(_pTimer, _timer, _timer);
    RTMP_TIMER_TASK_ENTRY *_pQNode;
    RTMP_ADAPTER *_pAd;
    _pTimer->handle = MlmePeriodicExecTimer;                 // (1) 设置回调句柄
    _pAd = (RTMP_ADAPTER *)_pTimer->pAd;
    if (_pAd) {
        _pQNode = RtmpTimerQInsert(_pAd, _pTimer);           // (2) 入工作队列
        if ((_pQNode == NULL) &&
            (_pAd->TimerQ.status & RTMP_TASK_CAN_DO_INSERT))
            RTMP_OS_Add_Timer(&_pTimer->TimerObj, OS_HZ);    // (3) 回退：直接加定时器
    } else
        RTMP_OS_Add_Timer(&_pTimer->TimerObj, OS_HZ);
}
```

**六条条件编译分支全部读齐**：

| # | 条件 | 行号 | 函数签名 | 行为差异 |
|---|------|------|----------|----------|
| 1 | `RTMP_TIMER_TASK_SUPPORT` + Linux ≥ 4.19 | rtmp_timer.h:124-139 | `struct timer_list *_timer` | `from_timer()` 提取，无条件入队 |
| 2 | `RTMP_TIMER_TASK_SUPPORT` + Linux < 4.19 | rtmp_timer.h:141-160 | `unsigned long data` | `IS_ASIC_CAP()` 决定入队还是直调 |
| 3 | `RTMP_TIMER_TASK_SUPPORT` + 非 Linux | rtmp_timer.h:162-183 | `unsigned long data` | 同分支 2 |
| 4 | 非 `RTMP_TIMER_TASK_SUPPORT` + Linux ≥ 4.19 | rtmp_timer.h:187-195 | `struct timer_list *_timer` | 直接调用 `_func(...)`，不复用队列 |
| 5 | 非 `RTMP_TIMER_TASK_SUPPORT` + Linux < 4.19 | rtmp_timer.h:197-206 | `unsigned long data` | 同分支 4 |
| 6 | 非 `RTMP_TIMER_TASK_SUPPORT` + 非 Linux | rtmp_timer.h:208-218 | `unsigned long data` | 同分支 4 |

**核心逻辑**：BUILD_TIMER_FUNCTION 是 Linux 内核 `timer_list` 回调的封装层。只有在 `RTMP_TIMER_TASK_SUPPORT` 使能时，才会将回调转发到 RtmpTimerQHandle 工作线程；否则直接执行原始函数。

### 1.2 `RtmpTimerQHandle()` — 定时器工作线程主循环

**位置**：L158-214（`#ifdef RTMP_TIMER_TASK_SUPPORT` 块内）
**性质**：线程函数，非导出，static

```
┌─────────────────────────────────────────────────────┐
│ RtmpTimerQHandle(RTMP_ADAPTER *pAd)                  │
├─────────────────────────────────────────────────────┤
│ L166  pTask = &pAd->timerTask                        │
│                                                      │
│ L168  while (!RTMP_OS_TASK_IS_KILLED(pTask)) {       │ ◄── 线程存活检查
│   L171  if RtmpOSTaskWait() == FALSE                  │ ◄── 阻塞等待事件
│     L172  RTMP_SET_FLAG(HALT_IN_PROGRESS); break;    │ ◄── 错误路径：等待失败
│                                                      │
│   L176  if TimerQ.status == STOPED  break;           │ ◄── 退出路径：队列已停
│                                                      │
│   L180  while (pAd->TimerQ.pQHead) {                 │ ◄── 处理所有已就绪条目
│     L181  RTMP_INT_LOCK(&TimerQLock)                 │
│     L182  pEntry = pAd->TimerQ.pQHead                │
│     L184  if (pEntry) {                              │
│       L185  pTimer = pEntry->pRaTimer                │
│       L187  pAd->TimerQ.pQHead = pEntry->pNext       │ ◄── 出队
│       L189  if (pEntry == pQTail) pQTail = NULL      │
│       L193  pEntry->pNext = pAd->TimerQ.pQPollFreeList│ ◄── 回收节点到 freelist
│       L194  pAd->TimerQ.pQPollFreeList = pEntry      │
│     }                                                │
│     L197  RTMP_INT_UNLOCK(&TimerQLock)               │
│                                                      │
│     L199  if (pTimer) {                              │
│       L200  if (handle != NULL && !PM_FlgSuspend)    │
│         L201  handle(NULL, cookie, NULL, pTimer)     │ ◄── 执行真实回调
│       L203  if (Repeat && State == FALSE)            │
│         L204  RTMP_OS_Add_Timer(&TimerObj, TimerValue)│ ◄── 周期性重设
│     }                                                │
│   } /* while pQHead */                               │
│                                                      │
│   L208  if (status != 0) {                           │
│     L209  TimerQ.status = STOPED                     │
│     L210  RTMP_SET_FLAG(HALT_IN_PROGRESS); break;    │ ◄── 退出路径：异常状态
│   }                                                  │
│ } /* while not killed */                             │
└─────────────────────────────────────────────────────┘
```

**被调函数追溯**：

| 函数名 | 定义位置 | 作用 |
|--------|----------|------|
| `RTMP_OS_TASK_IS_KILLED` | `include/rtmp_os.h`（宏） | 检查内核线程 `kthread_should_stop()` |
| `RtmpOSTaskWait` | `os/linux/rt_linux.c` | 封装 `wait_event_interruptible`/`schedule()` |
| `RTMP_INT_LOCK/UNLOCK` | `include/rtmp_os.h` | 封装 `spin_lock_irqsave`/`spin_unlock_irqrestore` |
| `RTMP_OS_Add_Timer` | `include/rtmp_os.h`（宏） | 封装 `mod_timer`/`add_timer` |
| `RTMP_SET_FLAG` | `include/rtmp.h`（宏） | `pAd->Flags \|= flag` |

**关键变量**：

| 变量 | 类型 | 语义 |
|------|------|------|
| `pAd->timerTask` | `RTMP_OS_TASK` | 内核线程控制块 |
| `pAd->TimerQ` | `RTMP_TIMER_TASK_QUEUE` | 定时器队列（含 pQHead/pQTail/pQPollFreeList） |
| `pAd->TimerQLock` | `NDIS_SPIN_LOCK` | 队列操作自旋锁 |
| `pAd->PM_FlgSuspend` | BOOLEAN | 电源管理挂起标志，挂起时跳过回调执行 |
| `pTimer->handle` | `RTMP_TIMER_TASK_HANDLE` | 函数指针，由 BUILD_TIMER_FUNCTION 设置 |
| `pTimer->Repeat` | BOOLEAN | 周期性定时器标志 |
| `pTimer->State` | BOOLEAN | TRUE=已取消，FALSE=活跃 |
| `status` | int | RtmpOSTaskWait 返回值 |

**错误/异常路径汇总**：

| 行号 | 条件 | 行为 |
|------|------|------|
| L171-174 | `RtmpOSTaskWait() == FALSE` | 设 HALT_IN_PROGRESS，break 出外层 while |
| L176 | `TimerQ.status == STOPED` | break 退出外层 while |
| L200 | `handle == NULL \|\| PM_FlgSuspend` | 跳过回调执行（空指针保护 + 挂起保护） |
| L203 | `!Repeat \|\| State == TRUE` | 不重设定时器（一次性或已取消） |
| L208-212 | `status != 0` | 停队列，设 HALT_IN_PROGRESS，break |

### 1.3 `RtmpTimerQThread()` — 内核线程入口

**位置**：L217-251

```
Context (ULONG)
    │
    ├─► L224 pAd = RTMP_OS_TASK_DATA_GET(pTask)   // 从 task 结构取 adapter
    │
    ├─► L226-229 if (pAd == NULL) → MTWF_DBG, return 0   ◄── 异常路径：空指针
    │
    ├─► L231 RtmpOSTaskCustomize(pTask)            // 设置线程名/亲和性（Linux: `daemonize`）
    │
    ├─► L232 RtmpTimerQHandle(pAd)                 // 进入主循环（不返回直到线程退出）
    │
    ├─► L233 MTWF_DBG("<---\n")                    // 退出日志
    │
    └─► L249 RtmpOSTaskNotifyToExit(pTask)         // complete_and_exit()
          └─► L250 return 0
```

**被调函数追溯**：

| 函数 | 位置 | 语义 |
|------|------|------|
| `RTMP_OS_TASK_DATA_GET` | `include/rtmp_os.h`（宏） | 从 task 结构取 `pAd` 指针 |
| `RtmpOSTaskCustomize` | `os/linux/rt_linux.c` | 设置线程名，允许信号 |
| `RtmpOSTaskNotifyToExit` | `include/rtmp_os.h`（宏） | `complete_and_exit()` |
| `MTWF_DBG` | `include/dbg.h`（宏） | 调试日志 |

### 1.4 `RtmpTimerQInsert()` — 定时器入队

**位置**：L254-288

```
RtmpTimerQInsert(pAd, pTimer)
    │
    ├─► L262 RTMP_INT_LOCK(&pAd->TimerQLock)
    │
    ├─► L264 if (TimerQ.status & RTMP_TASK_CAN_DO_INSERT)
    │   ├─► L265 if (pQPollFreeList != NULL)
    │   │   ├─► L266-268  pQNode = pQPollFreeList; freelist→pNext; pQNode→pRaTimer = pTimer
    │   │   ├─► L272-273  if pQTail != NULL: pQTail→pNext = pQNode
    │   │   ├─► L275  pQTail = pQNode
    │   │   └─► L277-278  if pQHead == NULL: pQHead = pQNode
    │   └─► /* status 不允入队：pQNode = NULL */
    │
    ├─► L282 RTMP_INT_UNLOCK
    │
    ├─► L284-285 if (pQNode != NULL)
    │   └─► RTMP_OS_TASK_WAKE_UP(pTask)   // 唤醒工作线程
    │
    └─► L287 return pQNode   // NULL=入队失败
```

**错误路径**：

| 行号 | 条件 | 后果 |
|------|------|------|
| L264 | `status & RTMP_TASK_CAN_DO_INSERT` 为假 | 不插入，返回 NULL |
| L265 | `pQPollFreeList == NULL` | 无空闲节点，不插入，返回 NULL |
| L284-285 | pQNode == NULL | 不唤醒线程（无事件可处理） |

**关键数据结构**：
- `pAd->TimerQ.pQPollFreeList` — 空闲节点链表（预分配的 `RTMP_TIMER_TASK_ENTRY` 池）
- 返回的 `pQNode` 非 NULL 即成功

### 1.5 `RtmpTimerQRemove()` — 定时器出队（取消）

**位置**：L291-330

```
RtmpTimerQRemove(pAd, pTimer)
    │
    ├─► L298 RTMP_INT_LOCK
    │
    ├─► L300 if (status >= RTMP_TASK_STAT_INITED)
    │   ├─► L301-309  遍历 pQHead 链表，按 pRaTimer == pTimer 匹配
    │   ├─► L312      if (pNode != NULL)   // 找到
    │   │   ├─► L313-314  if (pNode == pQHead) pQHead = pNode->pNext
    │   │   ├─► L316-317  if (pNode == pQTail) pQTail = pPrev
    │   │   ├─► L319-320  if (pPrev != NULL) pPrev->pNext = pNode->pNext
    │   │   └─► L323-324  将 pNode 归还到 pQPollFreeList
    │   └─► 未找到：不操作
    │
    ├─► L328 RTMP_INT_UNLOCK
    │
    └─► L329 return TRUE
```

**注意**：返回值恒为 TRUE，即使未找到待删除定时器。这是设计问题——调用者无法感知删除是否生效。

### 1.6 `RtmpTimerQExit()` — 销毁队列

**位置**：L333-362

```
RtmpTimerQExit(pAd)
    │
    ├─► L338 RTMP_INT_LOCK
    ├─► L340-344  drain pQHead 链表（仅遍历，不释放节点自身）
    ├─► L346  pQPollFreeList = NULL
    ├─► L348-353  if pTimerQPoll != NULL → os_free_mem(); 设为 NULL
    │              else → MTWF_DBG("null pTimerQPoll\n")    ◄── 警告路径
    ├─► L355  pQTail = NULL
    ├─► L356  pQHead = NULL
    ├─► L358  status = STOPED
    ├─► L360  RTMP_INT_UNLOCK
    └─► /* NdisFreeSpinLock 被注释掉 */
```

**内存安全**：drain 阶段只是断开链表，不 free 节点。真正的释放发生在线程停止后、`os_free_mem(pTimerQPoll)` 一次性释放整个预分配池。

### 1.7 `RtmpTimerQInit()` — 初始化队列

**位置**：L365-395

```
RtmpTimerQInit(pAd)
    │
    ├─► L371  NdisAllocateSpinLock(&TimerQLock)
    ├─► L372  NdisZeroMemory(&TimerQ, sizeof)
    ├─► L373  os_alloc_mem(&pTimerQPoll, sizeof(entry) * TIMER_QUEUE_SIZE_MAX)
    │
    ├─► L375  if (pTimerQPoll != NULL)
    │   ├─► L378  NdisZeroMemory(pTimerQPoll, size)
    │   ├─► L379  RTMP_INT_LOCK
    │   ├─► L381-385 for (i=0; i<128; i++) // 初始化 128 个空闲节点
    │   │               pQNode->pNext = pEntry; pEntry = pQNode; pQNode++
    │   ├─► L387  pQPollFreeList = pEntry    // 链表头
    │   ├─► L388-389 pQHead = pQTail = NULL
    │   ├─► L390  status = RTMP_TASK_STAT_INITED
    │   ├─► L391  RTMP_INT_UNLOCK
    │   └─► 成功路径结束
    │
    └─► L393-394 else → MTWF_DBG("pTimerQPoll alloc fail!!!\n")   ◄── 错误路径：分配失败
```

**常量**：`TIMER_QUEUE_SIZE_MAX = 128`（在 `rtmp_timer.h:98` 定义）

### 1.8 条件编译注册的定时器函数清单

| 定时器函数名 | 条件编译宏 | 行号 |
|-------------|-----------|------|
| `MlmePeriodicExecTimer` | 无条件 | L34 |
| `AsicRxAntEvalTimeout` | 无条件 | L36 |
| `PMF_SAQueryTimeOut` | `DOT11W_PMF_SUPPORT` | L39 |
| `PMF_SAQueryConfirmTimeOut` | `DOT11W_PMF_SUPPORT` | L40 |
| `APDetectOverlappingExec` | `CONFIG_AP_SUPPORT` | L50 |
| `Bss2040CoexistTimeOut` | `CONFIG_AP_SUPPORT` + `DOT11N_DRAFT3` | L53 |
| `CMTimerExec` | `CONFIG_AP_SUPPORT` | L56 |
| `APQuickResponeForRateUpExec` | `CONFIG_AP_SUPPORT` | L57 |
| `RTMPIdsPeriodicExec` | `CONFIG_AP_SUPPORT` + `IDS_SUPPORT` | L59 |
| `FT_KDP_InfoBroadcast` | `CONFIG_AP_SUPPORT` + `DOT11R_FT_SUPPORT` | L63 |
| `CSAEventTimeout` | `CONFIG_AP_SUPPORT` | L66 |
| `PPCSAEventTimeout` | `CONFIG_AP_SUPPORT` | L67 |
| `CSALastBcnTxEventTimeout` | `CONFIG_AP_SUPPORT` + `ZERO_PKT_LOSS_SUPPORT` | L70 |
| `ChnlSwitchStaNullAckWaitTimeout` | `CONFIG_AP_SUPPORT` + `ZERO_PKT_LOSS_SUPPORT` | L71 |
| `ChnlSwitchStaNullDataTxTimeout` | `CONFIG_AP_SUPPORT` + `ZERO_PKT_LOSS_SUPPORT` | L72 |
| `StaQuickResponeForRateUpExec` | `CONFIG_STA_SUPPORT` | L77 |
| `WpaDisassocApAndBlockAssoc` | `CONFIG_STA_SUPPORT` | L78 |
| `WscEAPOLTimeOutAction` | `WSC_INCLUDED` | L85 |
| `Wsc2MinsTimeOutAction` | `WSC_INCLUDED` | L86 |
| `WscUPnPMsgTimeOutAction` | `WSC_INCLUDED` | L87 |
| `WscM2DTimeOutAction` | `WSC_INCLUDED` | L88 |
| `WscPBCTimeOutAction` | `WSC_INCLUDED` | L90 |
| `WscScanDoneCheckTimeOutAction` | `WSC_INCLUDED` + `CON_WPS` | L92 |
| `WscPINTimeOutAction` | `WSC_INCLUDED` + `WSC_STA_SUPPORT` | L95 |
| `WscScanTimeOutAction` | `WSC_INCLUDED` | L97 |
| `WscProfileRetryTimeout` | `WSC_INCLUDED` | L98 |
| `WscLEDTimer` | `WSC_INCLUDED` + `WSC_LED_SUPPORT` | L100 |
| `WscSkipTurnOffLEDTimer` | `WSC_INCLUDED` + `WSC_LED_SUPPORT` | L101 |
| `LEDControlTimer` | `WSC_INCLUDED` + `LED_CONTROL_SUPPORT` | L104 |
| `WscUpdatePortCfgTimeout` | `WSC_INCLUDED` + `CONFIG_AP_SUPPORT` | L107 |
| `WscSetupLockTimeout` | `WSC_INCLUDED` + `CONFIG_AP_SUPPORT` + `WSC_V2_SUPPORT` | L109 |
| `BackgroundScanTimeout` | `BACKGROUND_SCAN_SUPPORT` | L117 |
| `dedicated_rx_hist_scan_timeout` | `BACKGROUND_SCAN_SUPPORT` | L118 |
| `mainRadio_rx_hist_scan_timeout` | `BACKGROUND_SCAN_SUPPORT` + `IPI_MAINRADIO_SCAN_SUPPORT` | L120 |
| `dfs_zero_wait_ch_init_timeout` | `BACKGROUND_SCAN_SUPPORT` + `DFS_ZEROWAIT_DEFAULT_FLOW == 1` | L124 |
| `AutoChSelScanTimeout` | `CONFIG_AP_SUPPORT` + `BACKGROUND_SCAN_SUPPORT` | L129 |
| `AutoChSelRestoreTimeout` | `CONFIG_AP_SUPPORT` + `BACKGROUND_SCAN_SUPPORT` | L130 |
| `ser_l1_timeout` | `ERR_RECOVERY` | L134 |
| `ch_switch_monitor_timeout` | `CHANNEL_SWITCH_MONITOR_CONFIG` | L140 |
| `ChOpTimeout` | 无条件 | L142 |
| `trigger_timer_callback` | `DOT11_HE_AX` + `CONFIG_AP_SUPPORT` | L146 |
| `notify_timer_callback` | `DOT11_HE_AX` + `CONFIG_STA_SUPPORT` | L149 |
| `csi_report_timer_handle` | `CFG_SUPPORT_CSI` | L154 |

---

## 文件 2：wifi_sys_notify.c

### 文件元信息

| 项目 | 内容 |
|------|------|
| 模块名 | wifi_sys_notify.c |
| 总行数 | 118 |
| 依赖 | `rt_config.h`, `wifi_sys_notify.h` |
| 文件性质 | 通知链（notify chain）注册/注销/调用框架 |

### 数据结构（定义在 `include/wifi_sys_notify.h`）

```c
// L6-7: 回调函数指针类型
typedef INT(*notify_cb_t)(struct notify_entry *entry, INT action, VOID *data);

// L9-14: 通知条目
struct notify_entry {
    notify_cb_t   notify_call;  // 回调函数
    struct notify_entry *next;  // 链表 next
    INT           priority;     // 优先级（数值越大越先执行）
    void         *priv;         // 私有数据
};

// L16-19: 通知链头
struct notify_head {
    NDIS_SPIN_LOCK  lock;       // 自旋锁
    struct notify_entry *head;  // 链表头
};

// L21-24: 初始化宏
#define INIT_NOTIFY_HEAD(_ad, _name) \
    NdisAllocateSpinLock(_ad, &(_name)->lock); (_name)->head = NULL;

// L27-32: 返回值状态
NOTIFY_STAT_DONE    = 0
NOTIFY_STAT_OK      = 1
NOTIFY_STAT_STOP    = 0x8000    // 停止遍历标志
NOTIFY_STAT_FAILURE = 0xF000    // 失败标志
```

### 2.1 `raw_notify_chain_register()` — 内部：按优先级插入

**位置**：L26-41（static，无锁）

```
raw_notify_chain_register(struct notify_entry **nl, struct notify_entry *n)
    │
    ├─► L29-32 while (*nl != NULL)
    │   ├─► L31  if (*nl == n) return 0;        // 防止重复注册
    │   └─► L33  if (n->priority > (*nl)->priority) break;  // 优先级降序插入点
    │         nl = &((*nl)->next);               // 继续遍历
    │
    ├─► L37  n->next = *nl;                      // 插入链表
    ├─► L39  *nl = n;                            // 更新前驱指针
    └─► L40  return 0;                           // 永远成功
```

**优先级**：数值大的先执行（降序链表）。

**错误路径**：重复注册返回 0（视为成功，不做任何事）。

### 2.2 `raw_notify_chain_unregister()` — 内部：移除条目

**位置**：L46-57（static，无锁）

```
raw_notify_chain_unregister(struct notify_entry **nl, struct notify_entry *n)
    │
    ├─► L49-55 while (*nl != NULL)
    │   ├─► L50  if (*nl == n)
    │   │   ├─► L51  *nl = n->next;              // 解除链接
    │   │   └─► L52  return 0;                   // 成功
    │   └─► L54  nl = &((*nl)->next);            // 继续遍历
    │
    └─► L56 return -1;                           ◄── 错误路径：条目未找到
```

### 2.3 `raw_notify_call_chain()` — 内部：执行通知链

**位置**：L62-80（static，无锁）

```
raw_notify_call_chain(struct notify_entry **nl, INT val, VOID *v)
    │
    ├─► L65  INT ret = NOTIFY_STAT_DONE          // 默认返回值
    ├─► L69  entry = *nl
    │
    └─► L71-78 while (entry)
        ├─► L72  next_entry = entry->next        // 预取 next（防止回调中释放 entry）
        ├─► L73  ret = entry->notify_call(entry, val, v)  // 执行回调
        ├─► L75  if (ret & NOTIFY_STAT_STOP) break;      // 回调请求停止
        └─► L77  entry = next_entry
    │
    └─► L79 return ret
```

**关键设计**：
- 预取 `next_entry` 避免 use-after-free（回调可能释放自身）
- `NOTIFY_STAT_STOP`（0x8000）作为停止遍历的标志位，而非完整值比较
- 不持锁——调用者需自行保证链表的稳定性

### 2.4 `mt_notify_chain_register()` — 对外 API

**位置**：L85-93

```
mt_notify_chain_register(notify_head *nh, notify_entry *entry)
    ├─► L89 OS_SPIN_LOCK(&nh->lock)
    ├─► L90 ret = raw_notify_chain_register(&nh->head, entry)
    ├─► L91 OS_SPIN_UNLOCK(&nh->lock)
    └─► L92 return ret    // 始终 0
```

### 2.5 `mt_notify_chain_unregister()` — 对外 API

**位置**：L98-106

```
mt_notify_chain_unregister(notify_head *nh, notify_entry *entry)
    ├─► L102 OS_SPIN_LOCK(&nh->lock)
    ├─► L103 ret = raw_notify_chain_unregister(&nh->head, entry)
    ├─► L104 OS_SPIN_UNLOCK(&nh->lock)
    └─► L105 return ret    // 0=成功，-1=未找到
```

### 2.6 `mt_notify_call_chain()` — 对外 API

**位置**：L111-117

```
mt_notify_call_chain(notify_head *nh, INT val, VOID *v)
    ├─► L115 ret = raw_notify_call_chain(&nh->head, val, v)
    └─► L116 return ret
```

**注意**：`mt_notify_call_chain` **不持锁**。遍历时链表的稳定性由调用者保证（通常在 RCU 或已持锁的安全上下文中调用）。

### 调用链关系图

```
调用者代码
    │
    ├─► mt_notify_chain_register()           // 注册回调
    │       └─► raw_notify_chain_register()  // 内部无锁实现（优先级降序插入）
    │
    ├─► mt_notify_chain_unregister()         // 注销回调
    │       └─► raw_notify_chain_unregister()
    │
    ├─► mt_notify_call_chain()               // 触发通知
    │       └─► raw_notify_call_chain()
    │               └─► entry->notify_call() // [星] 用户回调函数指针
    │
    └─► INIT_NOTIFY_HEAD(_ad, _name)         // 初始化链头（宏）
```

---

## 文件 3：rt_os_util.c

### 文件元信息

| 项目 | 内容 |
|------|------|
| 模块名 | rt_os_util.c |
| 总行数 | 330 |
| 依赖 | `rt_config.h`, `rtmp_comm.h`, `rt_os_util.h`, `oid.h`, `oid_struct.h`, `rtmp_iface.h` |
| 文件性质 | OS 无关的通用工具函数层——速率计算、文件 I/O、随机数、延时、引用计数 |

### 3.1 `RalinkRate[256]` — 全局速率查找表

**位置**：L25-45

```
UINT32 RalinkRate[256] = {
    //  [0-15]   CCK/OFDM: 2, 4, 11, 22, 12, 18, 24, 36, 48, 72, 96, 108, ...
    //  [16-23]  HT20 800ns: MCS0-7
    //  [24-31]  HT40 800ns: MCS0-7  (索引偏移 = 16 + 1*8...)
    //  [32-39]  HT20 400ns: MCS0-7
    //  [40-47]  HT40 400ns: MCS0-7
    //  [48-71]  HT20+HT40 扩展 MCS8-23
    //  [112-141] VHT20/40/80 800ns
    //  [142-171] VHT20/40/80 400ns
    //  [172-191] VHT160 800/400ns
    //  [200-255] HE/EHT 原始 MCS 序号 0-37（无速率值，仅索引）
};
```

**单位的物理意义**：表值为 x0.5 Mbps。最终速率使用 `RalinkRate[idx] * 500000` 转为 bps。

### 3.2 `RtmpDrvMaxRateGet()` — 最大速率计算

**位置**：L47-138

```
RtmpDrvMaxRateGet(pReserved, MODE, ShortGI, BW, MCS, Antenna, *pRate)
    │
    ├─► int rate_index = 0
    │
    ├─► #ifdef DOT11_VHT_AC
    │   L59-77 if (MODE >= MODE_VHT) {
    │       // 按 BW 计算 VHT 速率索引
    │       BW=0(20MHz):  rate_index = 112 + ShortGI*29 + MCS
    │       BW=1(40MHz):  rate_index = 121 + ShortGI*29 + MCS
    │       BW=2(80MHz):  rate_index = 131 + ShortGI*29 + MCS
    │       BW>2(160MHz): rate_index = 170 + ShortGI*10 + MCS  // 实际索引 170~189
    │   } else
    │   #endif
    │
    ├─► #ifdef DOT11_N_SUPPORT
    │   L80-88 if (MODE >= MODE_HTMIX && MODE < MODE_VHT) {
    │       if (MCS > 7) MCS %= 8;                            // 映射到 1SS MCS
    │       rate_index = 16 + BW*24 + ShortGI*48 + MCS;       // HT 统一公式
    │   } else
    │   #endif
    │
    ├─► L90-91 if (MODE == MODE_OFDM)
    │       rate_index = getLegacyOFDMMCSIndex(MCS) + 4;      // OFDM → 表偏移 4
    │
    ├─► L93 else
    │       rate_index = (UCHAR)MCS;                          // Legacy CCK: MCS 直映射
    │
    ├─► L95-99  if (rate_index < 0) rate_index=0;            // 钳位下限
    │           if (rate_index > 255) rate_index=255;          // 钳位上限
    │
    ├─► L101 *pRate = (UINT64)RalinkRate[rate_index] * 500000;
    │
    ├─► #if defined(DOT11_VHT_AC) || defined(DOT11_N_SUPPORT)
    │   L104-106 if (MODE >= MODE_HTMIX)
    │       *pRate *= Antenna;                                 // 多天线增益
    │   #endif
    │
    ├─► #ifdef DOT11_HE_AX
    │   L109-122 if (MODE >= MODE_HE) {
    │       ULONG DataRate = 0;
    │       get_rate_he(MCS, BW, Antenna, 0, &DataRate);      // 查 HE 物理层速率表
    │       if (ShortGI == FIXED_GI_16_US)
    │           DataRate = (DataRate * 967) >> 10;             // 1.6us GI 缩放: ×967/1024
    │       if (ShortGI == FIXED_GI_32_US)
    │           DataRate = (DataRate * 870) >> 10;             // 3.2us GI 缩放: ×870/1024
    │       *pRate = DataRate * 1000000;                       // 转为 bps
    │   }
    │   #endif
    │
    ├─► #ifdef DOT11_EHT_BE
    │   L125-133 if (MODE >= MODE_EHT) {
    │       ULONG DataRate = 0;
    │       get_rate_eht(MCS, BW, Antenna, 0, &DataRate);     // 查 EHT 物理层速率表
    │       *pRate = DataRate * 1000000;
    │   }
    │   #endif
    │
    └─► L135-137 MTWF_DBG(..., MODE, ShortGI, BW, MCS, Antenna, *pRate)
```

**被调函数追溯**：

| 函数 | 定义位置 | 语义 |
|------|----------|------|
| `getLegacyOFDMMCSIndex(UINT8 MCS)` | `common/cmm_info.c:15151` | OFDM MCS→索引映射（返回 OFDM 表偏移） |
| `get_rate_he(UINT8 mcs, UINT8 bw, UINT8 nss, UINT8 dcm, ULONG *last_tx_rate)` | `common/cmm_info.c:15247` | 查 `he_mcs_phyrate_mapping_table` 三维表[bw][nss][mcs] |
| `get_rate_eht(UINT8 mcs, UINT8 bw, UINT8 nss, UINT8 dcm, ULONG *last_tx_rate)` | `common/cmm_info.c:15282` | 查 EHT 物理层速率表 |

**get_rate_he 内部流程**（cmm_info.c:15247-15277）：
```
if (nss == 0) nss = 1;                        // 保护：空流→1
if (mcs >= MAX_NUM_HE_MCS_ENTRIES) clamp;     // 保护：MCS 上限
if (nss > MAX_NUM_HE_SPATIAL_STREAMS) clamp;  // 保护：空间流上限
if (bw >= MAX_NUM_HE_BANDWIDTHS) clamp;       // 保护：带宽上限
nss--;                                        // 转为 0-based
value = he_mcs_phyrate_mapping_table[bw][nss][mcs];
if (dcm && value) value /= 2;                 // DCM 半速率
*last_tx_rate = value;
```

**get_rate_eht 内部流程**（cmm_info.c:15282-）：
同 HE 模式，查 EHT 专用映射表。

### 3.3 `rtstrchr()` — 自定义 strchr

**位置**：L141-148

```
rtstrchr(char *s, int c)
    for (; *s != (char)c; ++s)
        if (*s == '\0') return NULL;           // 未找到
    return (char *)s;                          // 找到
```

与标准 `strchr` 的区别：参数类型 `int c` 但内部转为 `char` 比较。

### 3.4 `RtmpMeshDown()` — 存根函数

**位置**：L151-156

函数体为空。声明接受三个参数（驱动控制块、等待标志、Mesh 链路检查回调），但未实现。

### 3.5 `RtmpOsNetPrivGet()` — 获取 netdev 私有标志

**位置**：L161-165（`#ifdef ETH_CONVERT_SUPPORT`）

直接返回 `RT_DEV_PRIV_FLAGS_GET(pDev)`（封装了 `pDev->priv_flags`）。

### 3.6 `RtmpOsCmdDisplayLenCheck()` — iwpriv 命令长度校验

**位置**：L168-176

```
LenSrc > (IW_PRIV_SIZE_MASK - Offset) → FALSE (溢出)
否则 TRUE
```

### 3.7 `RtPrivIoctlSetVal()` — 返回 IOCTL SET 常量

**位置**：L178-181

返回 `RTPRIV_IOCTL_SET`（整型常量，在 `oid.h` 中定义）。

### 3.8 `MtRandom8()` — 8 位 LFSR 伪随机数

**位置**：L183-207

```
MtRandom8()
    │
    ├─► static ULONG shift_reg = 0
    │
    ├─► L192 if (shift_reg == 0)
    │       NdisGetSystemUpTime(&shift_reg)     // 首次调用：用系统时戳种子
    │
    └─► L194-204 for (i=0; i<8; i++)
        ├─► if (shift_reg & 0x00000001)         // LSB=1
        │   ├─► shift_reg = ((shift_reg ^ LFSR_MASK) >> 1) | 0x80000000
        │   └─► Result = 1
        ├─► else                                 // LSB=0
        │   ├─► shift_reg >>= 1
        │   └─► Result = 0
        └─► R = (R << 1) | Result                // 逐位移入结果字节
    │
    └─► return R
```

**LFSR_MASK 定义**：`include/mlme.h:75` → `#define LFSR_MASK 0x80000057`

| 常数 | 值 | 说明 |
|------|-----|------|
| LFSR_MASK | 0x80000057 | 线性反馈移位寄存器掩码（32 位本原多项式） |
| shift_reg 种子 | NdisGetSystemUpTime | 毫秒级系统时戳 |

### 3.9 `MtRandom32()` — 32 位随机数

**位置**：L209-212

```
MtRandom32()
    └─► return os_random32()
```

**os_random32 宏展开**（`include/os/rt_linux.h:1046`）：
- Linux ≥ 3.17: `get_random_u32()`（内核加密安全的 PRNG）
- 旧内核: `random32()`（非加密级，更快）

### 3.10 `os_file_open()` — 文件打开封装

**位置**：L216-236

```
os_file_open(char *pPath, RTMP_OS_FD_EXT *fd, int flag, int file_mode)
    │
    ├─► L222 os_zero_mem(fd, sizeof(RTMP_OS_FD_EXT))
    ├─► L223 fd->fsFd = RtmpOSFileOpen(pPath, flag, file_mode)   // Linux: filp_open()
    ├─► L224 fd->Status = IS_FILE_OPEN_ERR(fd->fsFd)             // 错误检查
    │
    └─► L226 if (!fd->Status)   // 打开成功
        ├─► #if LINUX_VERSION_CODE < KERNEL_VERSION(3,19,0)
        │   L229  fd->fsize = fd->fsFd->f_dentry->d_inode->i_size
        ├─► #else
        │   L231  fd->fsize = fd->fsFd->f_path.dentry->d_inode->i_size
        └─► #endif
        └─► L234  RtmpOSFSInfoChange(&fd->fsInfo, TRUE)   // 允许文件系统操作
```

**被调函数追踪**：

| 函数 | 位置 | 语义 |
|------|------|------|
| `RtmpOSFileOpen` | `os/linux/rt_linux.c:847` | `filp_open()`，返回 `struct file *` |
| `RtmpOSFSInfoChange` | `os/linux/rt_linux.c:2905` | `__RtmpOSFSInfoChange` → `set_fs(KERNEL_DS/USER_DS)` |

### 3.11 `os_file_close()` — 文件关闭封装

**位置**：L238-248

```
os_file_close(RTMP_OS_FD_EXT osfd)
    ├─► L242 ret = RtmpOSFileClose(osfd.fsFd)      // filp_close()
    ├─► L244 if (!ret)
    │       RtmpOSFSInfoChange(&osfd.fsInfo, FALSE) // 恢复 FS 权限
    └─► L247 return ret
```

### 3.12 `os_file_seek / os_file_write / os_file_read` — 文件 I/O 封装

| 函数 | 行号 | 被调函数 | 底层 Linux API |
|------|------|----------|---------------|
| `os_file_seek` | L251-256 | `RtmpOSFileSeek` | `vfs_llseek` |
| `os_file_write` | L258-264 | `RtmpOSFileWrite` | `kernel_write` / `vfs_write` |
| `os_file_read` | L266-272 | `RtmpOSFileRead` | `kernel_read` / `vfs_read` |

### 3.13 `os_msec_delay / os_usec_delay` — 延时封装

| 函数 | 行号 | 被调函数 | 底层 API |
|------|------|----------|----------|
| `os_msec_delay` | L275-278 | `RtmpOsMsDelay` | `msleep` |
| `os_usec_delay` | L280-283 | `RtmpusecDelay` | `udelay` |

### 3.14 `os_kref` 引用计数（非 Linux 平台）

**位置**：L285-329（`#ifndef LINUX`）

```
os_kref_init(kref)
    ├─► NdisAllocateSpinLock(&kref->lock)
    └─► os_kref_set(kref, 1)   // refcount = 1

os_kref_get(kref)
    ├─► RTMP_SPIN_LOCK_IRQ
    ├─► if (!kref->refcount) goto end;   // 保护：refcount=0 时不增加
    ├─► kref->refcount++
    └─► end: RTMP_SPIN_UNLOCK_IRQ

os_kref_put(kref, release)
    ├─► RTMP_SPIN_LOCK_IRQ
    ├─► if (!release) goto end;           // 保护：无 release 回调
    ├─► kref->refcount--
    ├─► if (kref->refcount == 0)
    │       release(kref); ret = 1;       // 引用归零 → 调用释放回调
    └─► end: RTMP_SPIN_UNLOCK_IRQ; return ret
```

**错误路径**：

| 函数 | 条件 | 行为 |
|------|------|------|
| `os_kref_get` | refcount==0 | 跳过增加（goto end），保持为 0 |
| `os_kref_put` | release==NULL | 跳过释放，refcount 仍递减（可能进入负值！） |

**注意**：`os_kref_put` 在 `release==NULL` 时不返回错误，refcount 仍递减。调用者需确保 release 非空，否则可能导致 refcount 永不归零后的泄漏或提前释放。

---

## 跨文件调用链汇总

### 3.1 文件间调用关系图

```
======== kernel timer_list 子系统 ========
        │
        │ timer_list 到期
        ▼
┌─────────────────────────────────────┐
│ rtmp_timer.c                         │
│                                      │
│ rtmp_timer_##_func()                 │  ← BUILD_TIMER_FUNCTION 展开
│   ├─→ RtmpTimerQInsert()             │     入队到 RTMP_TIMER_TASK_QUEUE
│   └─→ (fallback) RTMP_OS_Add_Timer   │     当入队失败时直接重设定时器
│                                      │
│ RtmpTimerQThread()  ← kthread_run     │
│   └─→ RtmpTimerQHandle()             │     主循环
│         ├─→ RtmpOSTaskWait()         │     os/linux/rt_linux.c
│         └─→ pTimer->handle()         │     执行实际回调函数（来自 .o 其他模块）
│                                      │
│ RtmpTimerQRemove()                   │
│ RtmpTimerQExit()                     │
│ RtmpTimerQInit()                     │
└──────────────┬──────────────────────┘
               │ 调用 _func 实际回调
               ▼
     (分布在 ap/, sta/, common/fsm/, 等模块)
         MlmePeriodicExecTimer
         APDetectOverlappingExec
         CMTimerExec
         ChOpTimeout
         ...

======== wifi_sys_notify.c ========
   mt_notify_chain_register()
       └─→ raw_notify_chain_register()
   mt_notify_chain_unregister()
       └─→ raw_notify_chain_unregister()
   mt_notify_call_chain()
       └─→ raw_notify_call_chain()
             └─→ entry->notify_call()    ← 用户注册的回调函数
   INIT_NOTIFY_HEAD()                    ← 宏初始化

======== rt_os_util.c ========
   RtmpDrvMaxRateGet()
       ├─→ getLegacyOFDMMCSIndex()       cmm_info.c
       ├─→ get_rate_he()                  cmm_info.c:15247
       └─→ get_rate_eht()                 cmm_info.c:15282
       └─→ RalinkRate[256]              本文件 L25-45

   MtRandom8()
       └─→ NdisGetSystemUpTime()         os/linux/rt_linux.c
            └─→ do_gettimeofday / ktime_get
       └─→ LFSR_MASK (0x80000057)        include/mlme.h:75

   MtRandom32()
       └─→ os_random32()
            └─→ (Linux) get_random_u32()  / random32()

   os_file_open() / os_file_close()
       └─→ RtmpOSFileOpen / Close        os/linux/rt_linux.c
            └─→ filp_open / filp_close
       └─→ RtmpOSFSInfoChange()          os/linux/rt_linux.c
            └─→ set_fs() / force_uaccess_begin

   os_msec_delay() / os_usec_delay()
       └─→ RtmpOsMsDelay / RtmpusecDelay  os/linux/rt_linux.c
            └─→ msleep / udelay
```

### 3.2 核心数据流路径

**定时器数据流**（rtmp_timer.c）：
```
1. 驱动初始化: RtmpTimerQInit()
   → 分配 128 个 RTMP_TIMER_TASK_ENTRY 到 pQPollFreeList
   → 设置 TimerQ.status = RTMP_TASK_STAT_INITED

2. 创建线程: kthread_run(RtmpTimerQThread)
   → RtmpTimerQHandle() 进入 while 循环等待事件

3. 注册定时器: RTMP_OS_Init_Timer + RTMP_OS_Add_Timer
   → 内核 timer_list 开始计时

4. 定时器到期: 内核调用 rtmp_timer_##_func()
   → BUILD_TIMER_FUNCTION 展开
   → RtmpTimerQInsert() → 入队
   → RTMP_OS_TASK_WAKE_UP() → 唤醒工作线程

5. 工作线程: RtmpTimerQHandle()
   → RtmpOSTaskWait() 返回（被唤醒）
   → 遍历 pQHead 链表
   → pTimer->handle(cookie) → 执行真实业务回调
   → 如果 Repeat && !State: RTMP_OS_Add_Timer() 再次启动

6. 模块卸载: RtmpTimerQExit()
   → drain 队列 + os_free_mem 释放池
```

**通知链数据流**（wifi_sys_notify.c）：
```
1. 初始化: INIT_NOTIFY_HEAD(ad, &head)
   → NdisAllocateSpinLock

2. 注册: mt_notify_chain_register(&head, &entry)
   → 按 priority 降序插入链表

3. 触发: mt_notify_call_chain(&head, action, data)
   → 遍历链表调用每个 entry->notify_call(entry, action, data)
   → 如果返回 NOTIFY_STAT_STOP 停止遍历

4. 注销: mt_notify_chain_unregister(&head, &entry)
   → 从链表移除
```

---

## EXPORT_SYMBOL 边界标记

对三个目标文件的全文搜索结果显示：**三个文件均未使用 `EXPORT_SYMBOL` / `EXPORT_SYMBOL_GPL`**。

- `rtmp_timer.c`：所有函数声明在 `include/rtmp_timer.h` 中对外可见，但在内核模块中是通过编译单元直接链接的（非符号导出）
- `wifi_sys_notify.c`：`mt_notify_*` 前缀的函数通过头文件暴露（`wifi_sys_notify.h:34-36`），同一驱动模块内跨文件调用
- `rt_os_util.c`：`RtmpDrvMaxRateGet`、`MtRandom8`/`MtRandom32`、`os_file_*`、`os_msec/usec_delay` 等函数通过头文件暴露（`rt_os_util.h`），同一驱动模块内调用

**说明**：这些函数在同一驱动模块（`mt_wifi`）内部跨文件可见，通过头文件声明链接，不需要 `EXPORT_SYMBOL`。

---

## 锁/内存/循环行号表

### 锁操作

| 文件 | 行号 | 操作 | 锁对象 |
|------|------|------|--------|
| rtmp_timer.c | L181 | `RTMP_INT_LOCK(&pAd->TimerQLock)` | pAd->TimerQLock (NDIS_SPIN_LOCK) |
| rtmp_timer.c | L197 | `RTMP_INT_UNLOCK(&pAd->TimerQLock)` | 同上 |
| rtmp_timer.c | L262 | `RTMP_INT_LOCK(&pAd->TimerQLock)` | 同上 |
| rtmp_timer.c | L282 | `RTMP_INT_UNLOCK(&pAd->TimerQLock)` | 同上 |
| rtmp_timer.c | L298 | `RTMP_INT_LOCK(&pAd->TimerQLock)` | 同上 |
| rtmp_timer.c | L328 | `RTMP_INT_UNLOCK(&pAd->TimerQLock)` | 同上 |
| rtmp_timer.c | L338 | `RTMP_INT_LOCK(&pAd->TimerQLock)` | 同上 |
| rtmp_timer.c | L360 | `RTMP_INT_UNLOCK(&pAd->TimerQLock)` | 同上 |
| rtmp_timer.c | L371 | `NdisAllocateSpinLock(pAd, &pAd->TimerQLock)` | 初始化 |
| rtmp_timer.c | L379 | `RTMP_INT_LOCK(&pAd->TimerQLock)` | 同上 |
| rtmp_timer.c | L391 | `RTMP_INT_UNLOCK(&pAd->TimerQLock)` | 同上 |
| wifi_sys_notify.c | L89 | `OS_SPIN_LOCK(&nh->lock)` | nh->lock |
| wifi_sys_notify.c | L91 | `OS_SPIN_UNLOCK(&nh->lock)` | 同上 |
| wifi_sys_notify.c | L102 | `OS_SPIN_LOCK(&nh->lock)` | 同上 |
| wifi_sys_notify.c | L104 | `OS_SPIN_UNLOCK(&nh->lock)` | 同上 |
| rt_os_util.c | L289 | `RTMP_SPIN_LOCK_IRQ(&kref->lock)` | kref->lock (仅 !LINUX) |
| rt_os_util.c | L291 | `RTMP_SPIN_UNLOCK_IRQ(&kref->lock)` | 同上 |
| rt_os_util.c | L296 | `NdisAllocateSpinLock(NULL, &kref->lock)` | 初始化 |
| rt_os_util.c | L302 | `RTMP_SPIN_LOCK_IRQ(&kref->lock)` | 同上 |
| rt_os_util.c | L308 | `RTMP_SPIN_UNLOCK_IRQ(&kref->lock)` | 同上 |
| rt_os_util.c | L315 | `RTMP_SPIN_LOCK_IRQ(&kref->lock)` | 同上 |
| rt_os_util.c | L326 | `RTMP_SPIN_UNLOCK_IRQ(&kref->lock)` | 同上 |

### 内存操作

| 文件 | 行号 | 操作 | 对象 |
|------|------|------|------|
| rtmp_timer.c | L349 | `os_free_mem(pAd->TimerQ.pTimerQPoll)` | TimerQ 条目池释放 |
| rtmp_timer.c | L372 | `NdisZeroMemory(&pAd->TimerQ, sizeof)` | TimerQ 结构体清零 |
| rtmp_timer.c | L373 | `os_alloc_mem(pAd, &pAd->TimerQ.pTimerQPoll, ...)` | 128 个条目池分配 |
| rtmp_timer.c | L378 | `NdisZeroMemory(pAd->TimerQ.pTimerQPoll, size)` | 条目池再次清零 |
| rt_os_util.c | L222 | `os_zero_mem(fd, sizeof(RTMP_OS_FD_EXT))` | 文件描述符清零 |

### 循环

| 文件 | 行号 | 循环类型 | 条件 |
|------|------|----------|------|
| rtmp_timer.c | L168 | `while (!RTMP_OS_TASK_IS_KILLED(pTask))` | 定时器线程主循环 |
| rtmp_timer.c | L180 | `while (pAd->TimerQ.pQHead)` | 处理队列中所有定时器 |
| rtmp_timer.c | L303 | `while (pNode)` (for pQHead 链表) | 查找待删除定时器 |
| rtmp_timer.c | L340 | `while (pAd->TimerQ.pQHead)` | Exit 时 drain 队列 |
| rtmp_timer.c | L381 | `for (i=0; i<TIMER_QUEUE_SIZE_MAX; i++)` | 初始化 128 个条目 |
| wifi_sys_notify.c | L29 | `while ((*nl) != NULL)` | 注册时寻找插入点 |
| wifi_sys_notify.c | L49 | `while ((*nl) != NULL)` | 注销时寻找目标 |
| wifi_sys_notify.c | L71 | `while (entry)` | 调用链遍历 |
| rt_os_util.c | L194 | `for (i=0; i<8; i++)` | LFSR 8 位移位 |
| rt_os_util.c | L143 | `for (; *s != (char)c; ++s)` | 字符串查找 |

---

## 发现的设计问题 / 值得注意点

1. **`RtmpTimerQRemove` 恒返回 TRUE**（L329）—— 即使未匹配到定时器也返回成功，调用者无法判断是否真的移除了定时器。存在潜在的重复回调风险。

2. **`mt_notify_call_chain` 不持锁**（L115）—— 遍历期间链表可能被并发修改。调用者需自行保证线程安全。

3. **`os_kref_put` 在 `release==NULL` 时仍递减 refcount**（L319）—— 但不调用 release，导致 `kref->refcount` 可能进入负值，后续 `os_kref_get` 的保护检查（`if (!kref->refcount)`）无法拦截负值。

4. **`RtmpMeshDown` 为空函数**（L156）—— 声明了复杂的 Mesh 下电接口但未实现。调用者调用此函数不会产生任何效果。

5. **定时器队列的锁粒度** —— `RtmpTimerQHandle()` 的内层 while 循环（L180-206）每次迭代都加解锁，而非批次处理。在高频定时器场景下锁竞争可能显著。

6. **`BUILD_TIMER_FUNCTION` 的 fallback 路径** —— 当 `RTMP_TIMER_TASK_SUPPORT` 使能但 `RtmpTimerQInsert` 失败（队列满/未初始化），会 fallback 到 `RTMP_OS_Add_Timer` 重新启动内核定时器（OS_HZ=1 jiffy 后），这可能导致忙等型的重试循环。

---

*报告结束。追溯文件：rtmp_timer.c (397行)，wifi_sys_notify.c (118行)，rt_os_util.c (330行)。所有条件编译分支已读齐，被调函数已追到定义点，关键变量/锁/循环/错误路径已标注行号。*
