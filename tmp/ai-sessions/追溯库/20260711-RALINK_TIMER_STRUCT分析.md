# RALINK_TIMER_STRUCT 使用模式分析

日期: 2026-07-11

## 1. 定义位置与数据结构

### 定义文件

`package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp_timer.h` (line 68–83)

### 完整定义

```c
typedef struct _RALINK_TIMER_STRUCT {
    RTMP_OS_TIMER TimerObj;     /* Ndis Timer object */
    BOOLEAN Valid;              /* Set to True when call RTMPInitTimer */
    BOOLEAN State;              /* True if timer cancelled */
    BOOLEAN PeriodicType;       /* True if timer is periodic timer */
    BOOLEAN Repeat;             /* True if periodic timer */
    ULONG TimerValue;           /* Timer value in milliseconds */
    ULONG cookie;               /* os specific object */
    void *pAd;
    void *ph_dev;
    NDIS_SPIN_LOCK *timer_lock;
#ifdef RTMP_TIMER_TASK_SUPPORT
    RTMP_TIMER_TASK_HANDLE handle;
#endif
    VOID *pCaller;
} RALINK_TIMER_STRUCT, *PRALINK_TIMER_STRUCT;
```

### 与 RTMP_TIMER_STRUCT 的关系

本仓库中 **不存在** `RTMP_TIMER_STRUCT` 这个类型。附近的相关类型有：

| 类型 | 用途 |
|---|---|
| `RALINK_TIMER_STRUCT` | 核心定时器结构体 |
| `PRALINK_TIMER_STRUCT` | 指向 `RALINK_TIMER_STRUCT` 的指针 typedef |
| `RTMP_TIMER_TASK_ENTRY` | 定时器任务队列节点，含 `RALINK_TIMER_STRUCT *pRaTimer` 指针 |
| `RTMP_TIMER_TASK_QUEUE` | 定时器任务队列（含队列头尾、状态等） |
| `RTMP_TIMER_TASK_HANDLE` | 定时器回调函数指针类型 |
| `TIMER_FUNC_CONTEXT` | 定时器回调上下文（含 `pAd`、`wdev`、`BandIdx`） |

推测用户提及的 `RTMP_TIMER_STRUCT` 可能是其他 Ralink 驱动分支的别名，本仓库统一使用 `RALINK_TIMER_STRUCT`。

---

## 2. 使用统计

### 全仓扫描结果

| 维度 | 数值 |
|---|---|
| 匹配总次数 | 340 次 (含 `mt_wifi7` + `mt_hwifi` 双树) |
| 唯一文件数 | ~47 个 (仅 `mt_wifi7` 树) |

> 说明：`mt_wifi7` 和 `mt_hwifi` 是两套并行的驱动源码树，结构基本相同，因此实际文件数和匹配次数约为单树的两倍。

### Top 5 文件（按匹配次数，mt_wifi7 树）

| 排名 | 文件 | 次数 | 角色 |
|---|---|---|---|
| 1 | `include/rtmp.h` | 36 | 核心头文件：在各结构体中声明 timer 字段 + API prototype |
| 2 | `include/rtmp_timer.h` | 16 | 定时器基础设施：struct 定义 + 宏 + 函数声明 |
| 3 | `include/feature/wps/wsc.h` | 14 | WPS 特性头文件：大量 WPS 协议用定时器字段 |
| 4 | `include/mlme.h` | 7 | MLME 层头文件：管理帧相关定时器 |
| 5 | `hw_ctrl/physical_device.c` | 6 | 物理设备层：定时器资源生命周期管理 |

### Top 5 .c 实现文件（按匹配次数）

| 排名 | 文件 | 次数 | 模块 |
|---|---|---|---|
| 1 | `hw_ctrl/physical_device.c` | 6 | 物理设备 — 定时器资源管理 |
| 2 | `ap/ap_sec.c` | 4 | AP 安全 — CSA 断开/组密钥更新定时器 |
| 3 | `common/rtmp_init.c` | 4 | 核心 API 实现 — Set/Mod/Cancel/ReleaseTimer |
| 4 | `common/bss_mngr/bss_mngr.c` | 4 | BSS 管理 — MLD TWT 聚合定时器 |
| 5 | `common/fsm/sta_mgmt_auth.c` | 4 | STA 认证状态机 — 认证超时定时器 |

---

## 3. Top 3 文件使用场景分析

### 文件 1: `hw_ctrl/physical_device.c`（6 次）— 定时器资源生命周期管理

**角色**：physical device 层负责所有定时器对象的创建、销毁和状态追踪。

使用模式：
- **遍历定时器列表** (`physical_device_show_timer_list`): 通过 `TimerSemLock` 加锁保护，遍历 `ph_dev->RscTimerCreateList` 链表，将 `pObj->pRscObj` 强转为 `RALINK_TIMER_STRUCT *`，打印 `Valid`、`State`、`PeriodicType`、`Repeat`、`TimerValue`、`timer_lock`、`pCaller` 等字段用于调试。
- **批量释放定时器** (`physical_device_all_timer_list_release`): 遍历所有已注册的定时器对象，逐个调用 `RTMPCancelTimer` + `RTMPReleaseTimer` 释放资源。
- **初始化时注册定时器** (`ph_dev_timer_create`): 接收 `timer_obj` 参数强制转为 `struct _RALINK_TIMER_STRUCT *`，将定时器加入设备资源链表。

关键代码片段（line 1139）：
```c
RALINK_TIMER_STRUCT *pTimer;
pTimer = (RALINK_TIMER_STRUCT *)pObj->pRscObj;
MTWF_PRINT("Valid:%d\n", pTimer->Valid);
MTWF_PRINT("PeriodicType:%d\n", pTimer->PeriodicType);
```

### 文件 2: `common/rtmp_init.c`（4 次）— 核心定时器 API 实现

**角色**：实现四个核心定时器操作函数，是全局定时器入口。

| 函数 | 行号 | 行为 |
|---|---|---|
| `RTMPSetTimer` | 1765 | 设置定时器：校验 `Valid` 标志，按 `PeriodicType` 分派到 `RTMP_SetPeriodicTimer` 或 `RTMP_OS_Add_Timer`，通过 `timer_lock` 加锁保护 |
| `RTMPModTimer` | 1825 | 修改定时器值：先 Cancel 再 Set |
| `RTMPCancelTimer` | 1877 | 取消定时器：当 `RTMP_TIMER_TASK_SUPPORT` 使能时，从任务队列移除并调用 `RTMP_OS_Del_Timer` |
| `RTMPReleaseTimer` | 1918 | 释放定时器：Cancel 后通知 physical device 层从资源列表移除 |

关键代码片段（line 1765）：
```c
VOID RTMPSetTimer(RALINK_TIMER_STRUCT *pTimer, ULONG Value)
{
    OS_SEM_LOCK(pTimer->timer_lock);
    if (pTimer->Valid) {
        pTimer->TimerValue = Value;
        pTimer->State      = FALSE;
        if (pTimer->PeriodicType == TRUE) {
            pTimer->Repeat = TRUE;
            RTMP_SetPeriodicTimer(&pTimer->TimerObj, Value);
        } else {
            pTimer->Repeat = FALSE;
            RTMP_OS_Add_Timer(&pTimer->TimerObj, Value);
        }
    }
    OS_SEM_UNLOCK(pTimer->timer_lock);
}
```

### 文件 3: `ap/ap_sec.c`（4 次）— AP 安全定时器处理

**角色**：AP 侧安全相关的定时器超时处理，典型模式是"在定时器回调中通过 `SystemSpecific3` 拿到 `PRALINK_TIMER_STRUCT` 指针，再遍历 BSS 匹配确认哪个 BSS 的定时器触发了超时"。

使用模式：
- **CSA 断开定时器** (`csa_timeout_proc`, line 271): 收到 CSA 后 1.5s 定时器触发，检查启用了 PMF + OCV 的客户端是否未响应 SA Query，若是则踢出客户端。
- **组密钥更新定时器** (`group_rekey_timeout_proc`): 定时触发组密钥更新。

关键代码片段（line 279）：
```c
PRALINK_TIMER_STRUCT pTimer = (PRALINK_TIMER_STRUCT) SystemSpecific3;

for (apidx = 0; apidx < ad->ApCfg.BssidNum; apidx++) {
    if (&ad->ApCfg.MBSSID[apidx].wdev.SecConfig.csa_disconnect_timer == pTimer)
        break;
}
if (apidx == ad->ApCfg.BssidNum)
    return;
```

---

## 4. 归纳：三种典型使用模式

### 模式 A：头文件中声明 timer 字段（占 ~70% 匹配）

在各结构体中声明 `RALINK_TIMER_STRUCT` 字段，通常配对 `BOOLEAN` 运行标志。

典型模式：
```c
RALINK_TIMER_STRUCT   SomeTimer;
BOOLEAN               SomeTimerRunning;
```

代表文件：`rtmp.h`、`wsc.h`、`mlme.h`、`radar.h`、`sec_cmm.h`、`wnm.h`、`gas.h`

### 模式 B：核心 API 操作（占 ~15% 匹配）

通过 `RTMPSetTimer` / `RTMPModTimer` / `RTMPCancelTimer` / `RTMPReleaseTimer` 操作定时器。

代表文件：`rtmp_init.c`、`rtmp_timer.c`、`physical_device.c`

### 模式 C：定时器回调中通过指针匹配（占 ~15% 匹配）

在回调函数中通过 `SystemSpecific3` 参数获取 `PRALINK_TIMER_STRUCT` 指针，然后遍历遍历 BSS 或 STA 列表找出对应的定时器。

代表文件：`ap_sec.c`、`bss_mngr.c`、`sta_mgmt_auth.c`、`sta_mgmt_assoc.c`、`sta_mgmt_cntl.c`、`rrm.c`

---

## 5. 跨模块分布总览

| 模块领域 | 文件数 | 典型文件 |
|---|---|---|
| 核心驱动框架 | 3 | `rtmp.h`, `rtmp_timer.h`, `rtmp_init.c` |
| WPS/WSC 特性 | 1 | `wsc.h` |
| MLME 管理帧 | 4 | `mlme.h`, `sta_mgmt_*.c`, `bss_mngr.c` |
| AP 安全 | 1 | `ap_sec.c` |
| RRM 无线资源管理 | 1 | `rrm.c` |
| 雷达/DFS | 2 | `radar.h`, `cmm_rdm_mt.c` |
| 物理设备 | 1 | `physical_device.c` |
| WNM/BTM | 2 | `wnm.h`, `rt_linux.c` |
| 其他特性 | 6 | `gas.h`, `oce.h`, `twt_core.*`, `spectrum_def.h`, `red.h`, `ft_cmm.h` |
| DVT/ATE 测试 | 3 | `pre_cfg.*`, `ate.h` |
| 扫描 | 2 | `scan.c`, `bgnd_scan_cmm.h` |

---

## 6. 发现的模式结论

1. **`RALINK_TIMER_STRUCT` 是 MTK Ralink WiFi 驱动的中心定时器抽象**，底层包装了 Linux kernel `timer_list`。
2. **使用极其广泛**：覆盖安全、认证、扫描、WPS、RRM、雷达、TWT、WNM 等几乎所有无线协议特性。
3. **命名约定**：字段命名约定为 `XxxTimer` + `XxxTimerRunning`（BOOLEAN 标志）。
4. **设备资源管理**：physical device 层维护了全局定时器链表，统一管理生命周期。
5. **线程安全**：通过 `timer_lock` (NDIS_SPIN_LOCK) 和 `TimerSemLock` 保护并发访问。
