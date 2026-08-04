# 全链追溯报告 — common/M13c（multi_hif.c + client_wds.c + tmr.c）

> **追溯日期**: 2026-07-11
> **代号**: M13c
> **驱动基座**: MediaTek mt_wifi7, Ralink NDIS 架构（源自 2002 年 Ralink RT2860）
> **编译条件**: Linux kernel, GFP_ATOMIC 上下文

---

## 一、multi_hif.c（173 行）— 多 HIF 入口管理

### 1.1 文件元信息

| 项目 | 值 |
|---|---|
| 路径 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/multi_hif.c` |
| 行数 | 173 |
| 条件编译 | 无 |
| EXPORT_SYMBOL | 无（全部内部符号） |
| 锁类型 | `NDIS_SPIN_LOCK` → `OS_NDIS_SPIN_LOCK` → `spinlock_t` |
| 使用的 OS 锁函数 | `OS_SPIN_LOCK` → `spin_lock()`; `OS_SPIN_UNLOCK` → `spin_unlock()` |
| 使用的 OS 内存函数 | `os_alloc_mem` → `kmalloc(GFP_ATOMIC)`; `os_free_mem` → `kfree()`; `os_zero_mem` → `memset(,0,)` |

### 1.2 数据结构

```
struct multi_hif_entry    (multi_hif.h:24-31)
  ├── list: struct _DL_LIST      ← 主链表节点（双向循环链表）
  ├── glist: struct _DL_LIST     ← 分组链表节点
  ├── id: UINT32                 ← 唯一 ID（从 0 递增）
  ├── gid: UINT32                ← 组 ID，初始化 = id，可后续修改
  ├── rid: UINT32                ← 保留 ID（仅 setter/getter）
  └── hif_ctrl[0] ____cacheline_aligned  ← 柔性数组，用户 HIF 控制块

struct multi_hif_ctrl     (multi_hif.c:24-28, 静态全局)
  ├── cur_id: UINT32             ← 下一个分配的 ID
  ├── head: struct _DL_LIST      ← 全局链表头
  └── lock: NDIS_SPIN_LOCK       ← 保护全局链表的自旋锁

_DL_LIST  (link_list.h:100-103)
  ├── Next: struct _DL_LIST *    ← Linux 内核风格双向循环链表
  └── Prev: struct _DL_LIST *
```

### 1.3 调用链

#### 链 1：multi_hif_init → 全局多 HIF 控制块初始化

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 32 | `VOID multi_hif_init(VOID)` | 驱动加载时调用 |
| 调用者 | `os/linux/rt_linux.c:4084` | `multi_hif_init();` | 在 `rt_linux.c` 的模块初始化路径中 |
| 1 | 34 | `spin_lock_init((spinlock_t *)(&mhif_ctrl.lock))` | Linux 自旋锁初始化 |
| 2 | 35 | `OS_SPIN_LOCK(&mhif_ctrl.lock)` → `spin_lock()` | 加锁保护初始化 |
| 3 | 36 | `DlListInit(&mhif_ctrl.head)` | 链表头自环（Next/Prev 指向自身） |
| 4 | 37 | `mhif_ctrl.cur_id = 0` | ID 计数器清零 |
| 5 | 38 | `OS_SPIN_UNLOCK(&mhif_ctrl.lock)` → `spin_unlock()` | 解锁 |

**返回值**: `VOID`，无错误路径
**异常路径**: 无
**关键变量**: `mhif_ctrl.cur_id` 置 0

---

#### 链 2：multi_hif_exit → 释放所有 HIF 条目

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 41 | `VOID multi_hif_exit(VOID)` | 驱动卸载时调用 |
| 调用者 | `os/linux/rt_linux.c:4117` | `multi_hif_exit();` | 在模块卸载路径中 |
| 1 | 45 | `OS_SPIN_LOCK(&mhif_ctrl.lock)` | 加锁 |
| 2 | 46-51 | `DlListForEachSafe(cur, next, &mhif_ctrl.head, ...)` | 安全遍历全局链表 |
| 3 | 47 | `if (cur)` | 空指针检查 |
| 4 | 48 | `DlListDel(&cur->list)` | 从链表移除节点 |
| 5 | 49 | `os_free_mem(cur)` → `kfree()` | 释放条目内存 |
| 6 | 52 | `OS_SPIN_UNLOCK(&mhif_ctrl.lock)` | 解锁 |

**返回值**: `VOID`
**异常路径**:
- `DlListForEachSafe`: 如果链表为空，`DlListEntry` 返回 NULL，但宏不检查 NULL → **潜在问题：当 `head.Next == head` 时，DlListEntry 返回 addr(head.Next) - offset = addr(head) - offset，是一个非 NULL 但无效的指针。然后 `&item->member != (list)` 条件会阻止进入循环体。** → 实际上安全，因为 `DlListForEachSafe` 的条件是 `&item->member != (list)`，当链表为空时，`item = DlListEntry(head->Next, ...)` 的 member 地址等于 `list`，所以循环体不执行。
- `if (cur)`: 防御性空指针检查，理论上 `DlListEntry` 不会返回 NULL，但代码保留检查。

**关键变量**: `mhif_ctrl.lock`, `mhif_ctrl.head`

---

#### 链 3：multi_hif_acquire_id（static inline）→ 分配 ID 并加入链表

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 55 | `static inline NDIS_STATUS multi_hif_acquire_id(...)` | 内部辅助函数 |
| 1 | 57 | `if (!entry) return NDIS_STATUS_INVALID_DATA` | 空指针检查 |
| 2 | 60 | `OS_SPIN_LOCK(&mhif_ctrl.lock)` | 加锁 |
| 3 | 61 | `entry->id = mhif_ctrl.cur_id++` | 分配递增 ID |
| 4 | 63 | `entry->gid = entry->id` | gid 默认等于 id（后续可改） |
| 5 | 64 | `DlListAddTail(&mhif_ctrl.head, &entry->list)` | 加入全局链表尾 |
| 6 | 65 | `OS_SPIN_UNLOCK(&mhif_ctrl.lock)` | 解锁 |
| 结尾 | 67 | `return NDIS_STATUS_SUCCESS` | 成功 |

**返回值处理（由调用者 multi_hif_entry_alloc 处理）**:
- `NDIS_STATUS_INVALID_DATA`: 入口参数 entry 为 NULL
- `NDIS_STATUS_SUCCESS`: 正常

**异常路径**:
- 如果 `entry == NULL`，行 57 返回 `NDIS_STATUS_INVALID_DATA`，不获取锁。
- 无内存分配，无其他失败路径。

**关键变量**: `mhif_ctrl.cur_id` 单调递增（无回绕检查）

---

#### 链 4：multi_hif_entry_alloc → 分配一个 HIF 条目（核心分配路径）

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 70 | `NDIS_STATUS multi_hif_entry_alloc(VOID **hif_ctrl, UINT32 size)` | 外部入口 |
| 声明 | 72 | `alloc_size = size + sizeof(struct multi_hif_entry)` | 总大小 = 用户 HIF 控制块 + 条目头 |
| 调用者 | `hif/mt_io.c:261` | `multi_hif_entry_alloc(chip_hif, hif_size)` | 在 HIF 层 `hif_ctrl_init` 中 |
| 1 | 75 | `os_alloc_mem(NULL, (UCHAR**)&hif_entry, alloc_size)` | 分配内存 `kmalloc(GFP_ATOMIC)` |
| 2 | 75 | **返回值检查**: `!= NDIS_STATUS_SUCCESS` → `goto err` | 分配失败跳 err |
| 3 | 78 | `os_zero_mem(hif_entry, alloc_size)` → `memset` | 清零分配的内存 |
| 4 | 79 | `multi_hif_acquire_id(hif_entry)` | 分配 ID 并加入链表 |
| 5 | 79 | **返回值检查**: `!= NDIS_STATUS_SUCCESS` → `goto err1` | 取 ID 失败跳 err1 |
| 6 | 82 | `*hif_ctrl = &hif_entry->hif_ctrl[0]` | 输出 HIF 控制块指针（指向柔性数组） |
| 7 | 83 | `return NDIS_STATUS_SUCCESS` | 成功返回 |

**错误路径**:
```
err1: (85) os_free_mem(hif_entry) → kfree()
err:  (87) return NDIS_STATUS_RESOURCES
```

**异常路径分析**:
- `os_alloc_mem` 失败 → 跳过清零和 `acquire_id`，直接返回 `NDIS_STATUS_RESOURCES`
- `multi_hif_acquire_id` 失败 → 释放已分配内存，返回 `NDIS_STATUS_RESOURCES`
- 注意：`multi_hif_acquire_id` 只有在 `entry == NULL` 时才返回失败，但行 78 已经清零，指针非 NULL，所以理论上 `acquire_id` 永不会失败。但防御性代码保留了处理。

**关键变量**:
- `alloc_size = size + sizeof(struct multi_hif_entry)` — 柔性数组用法
- `hif_entry->hif_ctrl[0]` — 返回给调用者的 HIF 控制块基址

**未检查返回值**: 无（两个 `NDIS_STATUS` 返回值都检查了）

---

#### 链 5：multi_hif_entry_free → 释放单个 HIF 条目

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 90 | `VOID multi_hif_entry_free(VOID *hif_ctrl)` | 由 `hif_ctrl_exit` 调用 |
| 调用者 | `hif/mt_io.c:269` | `multi_hif_entry_free(chip_hif)` | HIF 层销毁路径 |
| 1 | 94 | `hif_entry = container_of(hif_ctrl, struct multi_hif_entry, hif_ctrl)` | 由柔性数组指针反推条目头 |
| 2 | 96 | `OS_SPIN_LOCK(&mhif_ctrl.lock)` | 加锁 |
| 3 | 97 | `DlListDel(&hif_entry->list)` | 从全局链表移除 |
| 4 | 98 | `OS_SPIN_UNLOCK(&mhif_ctrl.lock)` | 解锁 |
| 5 | 99 | `os_free_mem(hif_entry)` → `kfree()` | 释放内存 |

**返回值**: `VOID`
**异常路径**:
- 如果 `hif_ctrl` 无效（不是通过 `multi_hif_entry_alloc` 分配的），`container_of` 会得到错误指针，`DlListDel` 操作野指针 → **调用者必须保证有效性**
- 无 NULL 检查输入参数

**静默错误**: 无返回值，调用者无法知道是否成功

---

#### 链 6：multi_hif_entry_get_by_id → 按 ID 查询

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 102 | `VOID *multi_hif_entry_get_by_id(UINT32 id)` | |
| 1 | 106 | `OS_SPIN_LOCK(&mhif_ctrl.lock)` | 加锁 |
| 2 | 107-111 | `DlListForEachSafe(hif_entry, next, &mhif_ctrl.head, ...)` | 遍历链表 |
| 3 | 108 | `if (hif_entry->id == id)` | ID 匹配 |
| 4 | 109-110 | unlock + `return &hif_entry->hif_ctrl` | 找到则提前解锁并返回 |
| 5 | 113 | `OS_SPIN_UNLOCK(&mhif_ctrl.lock)` | 未找到解锁 |
| 6 | 114 | `return NULL` | 未找到返回 NULL |

**返回值处理**:
- 调用者（当前未见调用点）需要检查 NULL
- 返回的是 `&hif_entry->hif_ctrl`（`VOID*` 指向柔性数组）

**异常路径**:
- 链表为空 → 遍历不进入，返回 NULL

---

#### 链 7：multi_hif_entry_get_by_gid → 按组 ID 收集

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 117 | `VOID multi_hif_entry_get_by_gid(UINT32 gid, struct _DL_LIST *head)` | |
| 1 | 121 | `OS_SPIN_LOCK(&mhif_ctrl.lock)` | 加锁 |
| 2 | 122 | `DlListInit(head)` | 初始化输出链表 |
| 3 | 123-126 | `DlListForEach(hif_entry, &mhif_ctrl.head, ...)` | 遍历（非安全版） |
| 4 | 124 | `if (hif_entry->gid == gid)` | gid 匹配 |
| 5 | 125 | `DlListAddTail(head, &hif_entry->glist)` | 加入输出链表（使用 glist 节点） |
| 6 | 127 | `OS_SPIN_UNLOCK(&mhif_ctrl.lock)` | 解锁 |

**关键问题**:
- 使用 `DlListForEach`（非 Safe 版），但在自旋锁保护下链表不会被其他线程修改，所以安全。
- 输出 `head` 中的节点是 `glist`，不是 `list`，且这些节点仍然属于原始条目（没有复制），调用者解锁后可能面临 use-after-free 风险 → **调用者必须确保在释放锁之后不访问这些节点**，或者调用者自身也加锁保护。
- 如果之前没有调用 `multi_hif_entry_gid_set` 设置 gid，所有条目的 gid 都等于 id，所以只有 gid == id 的条目会被匹配到。

---

#### 链 8-13：简单 getter/setter（行 130-173）

| 函数 | 行号 | 操作 | 边界 |
|---|---|---|---|
| `multi_hif_entry_id_get` | 130-137 | `container_of → return entry->id` | 无锁，无反引用检查 |
| `multi_hif_entry_gid_get` | 139-146 | `container_of → return entry->gid` | 同上 |
| `multi_hif_entry_gid_set` | 148-155 | `container_of → entry->gid = gid` | 无锁写，非原子 |
| `multi_hif_entry_rid_set` | 157-164 | `container_of → entry->rid = rid` | 无锁写，非原子 |
| `multi_hif_entry_rid_get` | 166-173 | `container_of → return entry->rid` | 无锁读 |

**关键问题**:
- `gid_set` / `rid_set` 在无锁情况下写入，而 `multi_hif_entry_get_by_gid` 在持有锁时读取 gid。如果 `gid_set` 和 `get_by_gid` 被不同线程调用 → **数据竞争**（无锁写 + 有锁读）。
- 所有 `container_of` 变体都不做输入 NULL 检查。

---

### 1.4 条件编译汇总

| 条件 | 位置 | 影响 |
|---|---|---|
| 无 | 全部 | 无条件编译 |

### 1.5 multi_hif.c 函数指针表

| 位置 | 指针 | 定义点 |
|---|---|---|
| 无 | 无函数指针 | 全部直接函数调用 |

---

## 二、client_wds.c（228 行）— Client WDS 代理表

### 2.1 文件元信息

| 项目 | 值 |
|---|---|
| 路径 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/client_wds.c` |
| 行数 | 228（含空行） |
| 条件编译 | `#ifdef CLIENT_WDS` ... `#endif`（行 24, 227） |
| EXPORT_SYMBOL | 无 |
| 锁类型 | `OS_SEM_LOCK` → `spin_lock_bh()`; `OS_SEM_UNLOCK` → `spin_unlock_bh()` |
| 哈希表大小 | `CLIWDS_HASH_TAB_SIZE = 64`（必须在 `client_wds_cmm.h:44`，必须是 2 的幂） |
| 空闲池大小 | `CLIWDS_POOL_SIZE = 128`（`client_wds_cmm.h:43`） |

### 2.2 数据结构

```
CLIWDS_PROXY_ENTRY    (client_wds_cmm.h:45-50)
  ├── pNext: struct _CLIWDS_PROXY_ENTRY *  ← 哈希桶单向链表
  ├── LastRefTime: ULONG                    ← 最后引用时间（jiffies）
  ├── Aid: SHORT                            ← WCID（关联 ID）
  └── Addr[MAC_ADDR_LEN]: UCHAR             ← 对端 MAC 地址

LIST_HEADER           (link_list.h:9-13)
  ├── pHead: RT_LIST_ENTRY *
  ├── pTail: RT_LIST_ENTRY *
  └── size: UCHAR

RT_LIST_ENTRY         (link_list.h:5-7)
  └── pNext: struct _RT_LIST_ENTRY *
```

### 2.3 调用链

#### 链 1：CliWds_ProxyTabInit → 代理表初始化

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 28 | `VOID CliWds_ProxyTabInit(IN PRTMP_ADAPTER pAd)` | AP 初始化时调用 |
| 调用者 | `ap/ap.c:555` | `CliWds_ProxyTabInit(pAd);` | AP 模块初始化路径 |
| 1 | 33 | `NdisAllocateSpinLock(pAd, &pAd->ApCfg.CliWdsTabLock)` → `spin_lock_init()` | 分配自旋锁 |
| 2 | 34 | `os_alloc_mem(pAd, ..., sizeof(CLIWDS_PROXY_ENTRY) * CLIWDS_POOL_SIZE)` | 分配 128 条目的空闲池 |
| 3 | 36-44 | `if (pAd->ApCfg.pCliWdsEntryPool)` | 检查分配结果 |
| 4 | 37 | `NdisZeroMemory(...)` → `memset(,0,)` | 清零空闲池 |
| 5 | 38 | `initList(&pAd->ApCfg.CliWdsEntryFreeList)` | 初始化空闲链表 |
| 6 | 40-41 | `for (i = 0; i < CLIWDS_POOL_SIZE; i++)` | 将所有条目加入空闲链表 |
| 7 | 43-44 | `else` → MTWF_DBG 错误日志 | 分配失败只打日志，不返回错误 |
| 8 | 46-47 | `for (idx = 0; idx < CLIWDS_HASH_TAB_SIZE; idx++)` | 初始化 64 个哈希桶 |
| 9 | 49 | `return` | |

**返回值**: `VOID`
**异常路径**:
- 如果 `os_alloc_mem` 失败（行 34），`pCliWdsEntryPool` 为 NULL：
  - 跳过池初始化（行 37-41）
  - 仅打印错误日志（行 43-44）
  - 哈希桶继续初始化（行 46-47）
  - **此后如果调用 CliWdsEntyAlloc，由于空闲链表为空，`removeHeadList` 返回 NULL，不会崩溃但返回空条目**

**静默错误**: 内存分配失败不打 `return`，后续操作全部在无池状态下运行。

---

#### 链 2：CliWds_ProxyTabDestory → 代理表销毁

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 53 | `VOID CliWds_ProxyTabDestory(IN PRTMP_ADAPTER pAd)` | |
| 调用者 | `common/rtmp_init_inf.c:911` | `CliWds_ProxyTabDestory(pAd);` | 驱动卸载路径 |
| 1 | 58 | `NdisFreeSpinLock(&pAd->ApCfg.CliWdsTabLock)` | 释放自旋锁（空操作，`do {} while (0)`） |
| 2 | 60-69 | `for (idx = 0; idx < CLIWDS_HASH_TAB_SIZE; idx++)` | 遍历 64 个哈希桶 |
| 3 | 61-68 | 遍历桶内单向链表，逐个 `CliWdsEntyFree` | 将每个条目释放回空闲池（不是 `kfree`） |
| 4 | 71-72 | `if (pAd->ApCfg.pCliWdsEntryPool) os_free_mem(...)` | 释放整个空闲池 |
| 5 | 74 | `pAd->ApCfg.pCliWdsEntryPool = NULL` | 指针置空 |

**返回值**: `VOID`
**注意**: 销毁时不持有锁（锁已经被 `NdisFreeSpinLock` "释放"）。遍历哈希桶时如果其他线程同时操作，会并发访问。

---

#### 链 3：CliWdsEntyAlloc → 从空闲池分配一个条目

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 79 | `PCLIWDS_PROXY_ENTRY CliWdsEntyAlloc(IN PRTMP_ADAPTER pAd)` | |
| 调用者 | `CliWds_ProxyTabUpdate:185` | 内部调用 | |
| 1 | 83 | `OS_SEM_LOCK(&pAd->ApCfg.CliWdsTabLock)` → `spin_lock_bh()` | 加锁（BH 版） |
| 2 | 84 | `removeHeadList(&pAd->ApCfg.CliWdsEntryFreeList)` | 从空闲链表头部取一个 |
| 3 | 85 | `OS_SEM_UNLOCK(&pAd->ApCfg.CliWdsTabLock)` → `spin_unlock_bh()` | 解锁 |
| 4 | 86 | `return pCliWdsEntry` | 可能返回 NULL |

**返回值处理**:
- 调用者 `CliWds_ProxyTabUpdate:187` 检查 `if (pCliWdsEntry)`，如果为 NULL 则跳过更新（静默失败）

**异常路径**:
- 空闲池为空 → 返回 NULL
- 空闲池从未初始化 → 返回 NULL

---

#### 链 4：CliWdsEntyFree → 将条目归还空闲池

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 90 | `VOID CliWdsEntyFree(IN PRTMP_ADAPTER pAd, IN PCLIWDS_PROXY_ENTRY pCliWdsEntry)` | |
| 调用者 | 多处 | `CliWds_ProxyTabDestory:66`, `CliWdsEnryFreeAid:112`, `CliWds_ProxyTabMaintain:217` | |
| 1 | 94 | `OS_SEM_LOCK(&pAd->ApCfg.CliWdsTabLock)` | 加锁 |
| 2 | 95 | `insertTailList(&pAd->ApCfg.CliWdsEntryFreeList, (RT_LIST_ENTRY *)pCliWdsEntry)` | 插入空闲链表尾 |
| 3 | 96 | `OS_SEM_UNLOCK(&pAd->ApCfg.CliWdsTabLock)` | 解锁 |
| 4 | 97 | `return` | |

**关键问题**: `CLIWDS_PROXY_ENTRY` 的 `pNext` 在插入时被 `insertTailList` 设为 NULL（`pEntry->pNext = NULL`）。但调用者不清零条目内容，所以 `Aid`、`Addr`、`LastRefTime` 仍然保留旧值。条目被重新分配后，这些字段会被 `CliWds_ProxyTabUpdate:190-192` 覆盖。

---

#### 链 5：CliWdsEnryFreeAid → 按 Aid 释放条目（带遍历）

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 100 | `VOID CliWdsEnryFreeAid(IN RTMP_ADAPTER *pAd, IN SHORT Aid)` | |
| 调用者 | `CliWds_ProxyLookupWithAid:137` | 仅内部调用 | |
| 1 | 107-116 | `for (idx = 0; idx < CLIWDS_HASH_TAB_SIZE; idx++)` | 遍历所有 64 个哈希桶 |
| 2 | 108-115 | `while (pCliWdsEntry)` | 遍历桶内单向链表 |
| 3 | 110 | `if (pCliWdsEntry->Aid == Aid)` | Aid 匹配 |
| 4 | 111 | `delEntryList(&pAd->ApCfg.CliWdsProxyTb[idx], (RT_LIST_ENTRY *)pCliWdsEntry)` | 从哈希桶移除 |
| 5 | 112 | `CliWdsEntyFree(pAd, pCliWdsEntry)` | 归还空闲池 |

**返回值**: `VOID`
**异常路径**:
- 如果条目已经在其他线程被释放，`delEntryList` 会遍历不到该条目（因为它已经不在链表中），所以安全。
- 但**无锁**：操作期间不持有 `CliWdsTabLock`，多线程并发操作同一张表会冲突。

**关键变量**: `idx` 遍历 0..63，`pCliWdsEntry` 为桶内游标，`pCliWdsEntryNext` 不存在（没有安全遍历）→ 因为 `delEntryList` 修改链表时没有用安全遍历，但这里改了链表后马上继续用 `pCliWdsEntry->pNext` 是旧的 → **潜在 bug：删除当前节点后，`pCliWdsEntry = pCliWdsEntry->pNext` 访问的是已被释放或修改的节点的 `pNext`。** 实际上，`delEntryList` 只是从链表中摘下，但内存还在（没有被 `kfree`），所以 `pNext` 仍然可读——但 `delEntryList` 并不修改 `pEntry->pNext`（`RT_LIST_ENTRY` 只有 `pNext` 成员），`removeHeadList` 也不修改。所以 `pCliWdsEntry->pNext` 在删除后仍然有效。**但依赖于实现细节，不是健壮做法。**

---

#### 链 6：CliWds_ProxyLookupWithAid（static）→ 按 MAC + Aid 查找

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 120 | `static UCHAR *CliWds_ProxyLookupWithAid(RTMP_ADAPTER *pAd, UCHAR *pMac, SHORT Aid)` | |
| 调用者 | `CliWds_ProxyTabUpdate:182` | 仅内部调用 | |
| 1 | 122 | `HashId = (*(pMac + 5) & (CLIWDS_HASH_TAB_SIZE - 1))` | 取 MAC 末字节低 6 位 |
| 2 | 125-143 | 遍历对应哈希桶的单向链表 | |
| 3 | 128 | `if (MAC_ADDR_EQUAL(pMac, pCliWdsEntry->Addr))` | MAC 匹配 |
| 4 | 131 | `NdisGetSystemUpTime(&Now)` → `*time = jiffies` | 记录当前时间 |
| 5 | 132 | `pCliWdsEntry->LastRefTime = Now` | 更新引用时间 |
| 6 | 134 | `if ((pCliWdsEntry->Aid == Aid) && (VALID_UCAST_ENTRY_WCID(pAd, pCliWdsEntry->Aid)))` | Aid 匹配 + WCID 有效性检查 |
| 7 | 135 | `return entry_addr_get(pAd, pCliWdsEntry->Aid)` | 有效 → 返回 MAC 地址 |
| 8 | 137 | `CliWdsEnryFreeAid(pAd, pCliWdsEntry->Aid); return NULL` | Aid 不匹配 → 释放旧条目 |

**关键宏**:
- `MAC_ADDR_EQUAL` → `RTMPEqualMemory` → `!memcmp(Source1, Source2, MAC_ADDR_LEN)`
- `VALID_UCAST_ENTRY_WCID(pAd, wcid)` → `(wcid) < GET_MAX_UCAST_NUM(pAd)` → `(wcid) < PD_GET_HW_UCAST_WTBL_MAX(pAd->physical_dev)`
- `entry_addr_get(pAd, Aid)` → 从管理条目表取 MAC 地址

**异常路径**:
- MAC 不匹配 → 继续遍历
- MAC 匹配但 Aid 不匹配 → 删除该条目并返回 NULL
- MAC 匹配、Aid 匹配但 WCID 无效 → 返回 NULL（行 138 的 `else`）
- 遍历完成未找到 → 返回 NULL

**未检查返回值**: 行 182 的调用者检查了返回值是否为 NULL。

---

#### 链 7：CliWds_ProxyLookup → 按 MAC 查找（不带 Aid 检查）

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 149 | `UCHAR *CliWds_ProxyLookup(RTMP_ADAPTER *pAd, UCHAR *pMac)` | |
| 调用者 | `ap/ap_data.c:378`, `ap/ap_data.c:4216` | 数据面转发路径 | |
| 1 | 151 | `HashId = (*(pMac + 5) & (CLIWDS_HASH_TAB_SIZE - 1))` | 哈希 |
| 2 | 153-168 | 遍历哈希桶 | |
| 3 | 156 | `if (MAC_ADDR_EQUAL(pMac, pCliWdsEntry->Addr))` | MAC 匹配 |
| 4 | 158-159 | `NdisGetSystemUpTime(&Now); pCliWdsEntry->LastRefTime = Now` | 更新时间戳 |
| 5 | 161 | `if (VALID_UCAST_ENTRY_WCID(pAd, pCliWdsEntry->Aid))` | WCID 有效性检查 |
| 6 | 162 | `return entry_addr_get(pAd, pCliWdsEntry->Aid)` | 有效 → 返回 MAC |
| 7 | 164 | `return NULL` | WCID 无效 → 返回 NULL |

**返回值处理**:
- `ap/ap_data.c:378`: `PUCHAR pEntryAddr = CliWds_ProxyLookup(pAd, pkt_va);` — 检查 NULL 后使用
- `ap/ap_data.c:4216`: 同上模式

**异常路径**:
- 查找不到 → NULL
- WCID 无效 → NULL

**未检查返回值**: 由调用者检查。

---

#### 链 8：CliWds_ProxyTabUpdate → 更新代理表（插入或跳过）

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 174 | `VOID CliWds_ProxyTabUpdate(IN PRTMP_ADAPTER pAd, IN SHORT Aid, IN PUCHAR pMac)` | |
| 调用者 | `ap/ap_data.c:3783` | 数据面收到 WDS 帧时 | |
| 1 | 182 | `if (CliWds_ProxyLookupWithAid(pAd, pMac, Aid) != NULL) return` | 已存在 → 跳过 |
| 2 | 185 | `pCliWdsEntry = CliWdsEntyAlloc(pAd)` | 从空闲池分配 |
| 3 | 187 | `if (pCliWdsEntry)` | 检查分配 |
| 4 | 189 | `NdisGetSystemUpTime(&Now)` | 取当前 jiffies |
| 5 | 190 | `pCliWdsEntry->Aid = Aid` | 设置 WCID |
| 6 | 191 | `COPY_MAC_ADDR(&pCliWdsEntry->Addr, pMac)` → `memcpy` | 复制 MAC |
| 7 | 192 | `pCliWdsEntry->LastRefTime = Now` | 记录时间 |
| 8 | 193 | `pCliWdsEntry->pNext = NULL` | 清空 next 指针 |
| 9 | 194 | `insertTailList(&pAd->ApCfg.CliWdsProxyTb[HashId], (RT_LIST_ENTRY *)pCliWdsEntry)` | 插入哈希桶 |

**返回值**: `VOID`（调用者无法知道是否成功插入）

**异常路径**:
- `CliWds_ProxyLookupWithAid` 返回非 NULL → 表已存在，直接 return
- `CliWdsEntyAlloc` 返回 NULL → 静默失败（不插入）

**静默错误**: 行 187 的 `else` 分支不存在，分配失败则无任何日志。

---

#### 链 9：CliWds_ProxyTabMaintain → 代理表老化维护

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 201 | `VOID CliWds_ProxyTabMaintain(IN PRTMP_ADAPTER pAd)` | |
| 调用者 | `ap/ap_mlme.c:213` | MLME 定时任务中调用 | |
| 1 | 207 | `NdisGetSystemUpTime(&Now)` → jiffies | |
| 2 | 209-222 | `for (idx = 0; idx < CLIWDS_HASH_TAB_SIZE; idx++)` | 遍历所有哈希桶 |
| 3 | 210-221 | `while (pCliWdsEntry)` | 遍历桶内单向链表 |
| 4 | 213 | `pCliWdsEntryNext = pCliWdsEntry->pNext` | **预先保存 next**（安全遍历） |
| 5 | 215 | `if (RTMP_TIME_AFTER(Now, pCliWdsEntry->LastRefTime + (CLI_WDS_ENTRY_AGEOUT * OS_HZ / 1000)))` | 超时判断 |
| 6 | 216 | `delEntryList(&pAd->ApCfg.CliWdsProxyTb[idx], (RT_LIST_ENTRY *)pCliWdsEntry)` | 从哈希桶删除 |
| 7 | 217 | `CliWdsEntyFree(pAd, pCliWdsEntry)` | 归还空闲池 |

**超时计算**:
- `CLI_WDS_ENTRY_AGEOUT`: 取决于 `MBSS_AS_WDS_AP_SUPPORT`：
  - 定义时：300000 秒（实际是毫秒数，因为 `* OS_HZ / 1000` 中的 `OS_HZ` 将毫秒转 jiffies？不对，看公式）
  - 未定义时：5000 秒
- `RTMP_TIME_AFTER(a, b)` → Linux 下为 `time_after(a, b)`（内核宏，处理 jiffies 回绕）
- `CLI_WDS_ENTRY_AGEOUT * OS_HZ / 1000`：`CLI_WDS_ENTRY_AGEOUT` 是毫秒数，`OS_HZ` 是内核 HZ（通常 100 或 1000），所以结果是毫秒转为 jiffies

**返回值**: `VOID`

**异常路径**:
- `delEntryList` 中如果链表为空（`pHead == NULL`），返回 NULL，但不会崩溃。

**注意**: 此函数不在 `CliWdsTabLock` 保护下运行。如果在维护过程中有其他线程同时插入/删除，可能读到不一致的链表。但因为是定时任务和数据面并发，设计上可能通过外部同步（如 `pAd` 全局锁）保护。

---

### 2.4 条件编译汇总

| 条件 | 位置 | 影响 |
|---|---|---|
| `#ifdef CLIENT_WDS` | 行 24, 227 | 整个文件被此宏包围 |
| `#ifdef MBSS_AS_WDS_AP_SUPPORT` | `client_wds_cmm.h:37-41` | 控制老化超时值（5s vs 300s） |
| `#ifdef ETH_CONVERT_SUPPORT` | `client_wds_cmm.h:31-34` | 编译时冲突检测（代码中排除） |

### 2.5 client_wds.c 函数指针表

| 位置 | 指针 | 定义点 |
|---|---|---|
| 无 | 无函数指针 | 全部直接函数调用 |

### 2.6 未检查返回值汇总

| 函数 | 行号 | 未检查的返回值 | 影响 |
|---|---|---|---|
| `CliWds_ProxyTabInit` | 34 | `os_alloc_mem` 返回值 | 失败时只打日志，后续 `CliWdsEntyAlloc` 永返回 NULL |
| `CliWds_ProxyTabUpdate` | 185 | `CliWdsEntyAlloc` 返回值 | 分配失败静默跳过 |

---

## 三、tmr.c（271 行）— Timing Measurement / FTM 报告解析

### 3.1 文件元信息

| 项目 | 值 |
|---|---|
| 路径 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/tmr.c` |
| 行数 | 271 |
| 条件编译 | `#ifdef MT_MAC`（行 28, 270）；`#ifdef FTM_SUPPORT`（行 60, 72） |
| EXPORT_SYMBOL | 无 |
| 数据结构定义 | `TMR_CTRL_STRUCT` 在 `include/chip/mac_mt/mt_mac_ctrl.h:86-93` |
| 硬件帧格式 | `TMR_FRM_STRUC` 在 `include/chip/mac_mt/dmac/mt_dmac.h:1849-1861` |

### 3.2 数据结构

```
TMR_CTRL_STRUCT    (mt_mac_ctrl.h:86-93)
  ├── HwTmrVersion: UCHAR
  ├── TmrEnable: UCHAR           ← TMR_DISABLE=0, TMR_INITIATOR=1, TMR_RESPONDER=2
  ├── TmrState: UCHAR            ← 控制 CR 启停状态机
  ├── TmrCalResult: UINT32       ← TOAE 校准结果
  ├── TmrThroughold: UCHAR       ← 默认 ERROR_DEFAULT_DBM=8
  └── TmrIter: UCHAR             ← 默认 TOAE_FSM_ITERATION=10

TMR_FRM_STRUC    (mt_dmac.h:1849-1861, GNU_PACKED)
  ├── TmrD0: struct _RMAC_RXD_0_TMR  ← DWORD0: RxByteCnt, IR, ToaVld, TodVld, Type, SubType, Tmf, Nc
  ├── TmrD1: TMR_D_1             ← DWORD1: TodFine(6bit) + 其他射频信息
  ├── TmrD2: TMR_D_2             ← DWORD2: SnField(16bit) + Ta0(16bit)
  ├── Ta16: UINT32               ← TA[47:16]
  ├── ToD0: UINT32               ← TOD[31:0]
  ├── ToA0: UINT32               ← TOA[31:0]
  ├── TmrD6: TMR_D_6             ← DWORD6: ToA32(16bit) + ToD32(16bit)
  #ifdef TMR_GEN2
  ├── TmrD7: TMR_D_7             ← DWORD7: DacOutput
  └── TmrD8: TMR_D_8             ← DWORD8: FailReason, LtfSyncStartAddr 等
  #endif

struct _RMAC_RXD_0_TMR    (mt_dmac.h:803-827, 条件编译大小端)
  └── 字段按大小端排列:
      大端: PktType(3) | IR(1) | TodVld(1) | ToaVld(1) | SubType(4) | Type(2) | Tmf(1) | Nc(1) | TxVFrmMode(2) | RxByteCnt(16)
      小端: RxByteCnt(16) | TxVFrmMode(2) | Nc(1) | Tmf(1) | Type(2) | SubType(4) | ToaVld(1) | TodVld(1) | IR(1) | PktType(3)

TMR_D_1    (mt_dmac.h:1668-1726, union)
  ├── field_init: struct { Pid(8) | TodFine(6) | ToAeReport(6) | ... }
  └── field_resp: struct { RxvSn(8) | TodFine(6) | ToAeReport(6) | ... }

TMR_D_2    (mt_dmac.h:1736-1752, union)
  └── field: SnField(16) | Ta0(16)

TMR_D_6    (mt_dmac.h:1762-1778, union)
  └── field: ToD32(16) | ToA32(16)
```

### 3.3 调用链

#### 链 1：tmr_raw_dump → TMR 原始数据 HEX 转储（调试用）

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 36 | `void tmr_raw_dump(char *str, UCHAR *pSrcBufVA, UINT SrcBufLen)` | |
| 调用者 | `TmrReportParser:104` | `tmr_raw_dump("TMR RAW data: ", (UCHAR *)tmr, sizeof(TMR_FRM_STRUC))` | |
| 1 | 41-42 | 打印前缀信息 | |
| 2 | 45-54 | `for (x = 0; x < SrcBufLen; x++)` | 逐字节十六进制输出 |
| 3 | 46-48 | 每 16 字节一行，打印地址偏移 | |
| 4 | 50-51 | 打印每个字节 `%02x` | |
| 5 | 53-54 | 行末换行 | |
| 6 | 57 | 最终换行 | |

**返回值**: `VOID`
**条件编译**: 无（不在 FTM_SUPPORT 或 MT_MAC 内，但文件整体在 `#ifdef MT_MAC` 内）

---

#### 链 2：FillTodToa（inline）→ 组合 TOD/TOA 64 位值

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 61 | `inline VOID FillTodToa(IN UINT32 tod_high, IN UINT32 tod_low, ... OUT UINT64 * p_tod, OUT UINT64 * p_toa)` | |
| 1 | 69 | `*p_tod = (((UINT64)(tod_high)) << 32) \| tod_low` | |
| 2 | 70 | `*p_toa = (((UINT64)(toa_high)) << 32) \| toa_low` | |

**条件编译**: 仅在 `#ifdef FTM_SUPPORT` 内
**当前调用者**: 本文件内无调用点，被 `feature/ftm/ftm.c` 或其他 FTM 模块调用

---

#### 链 3：TmrReportParser → TMR 报告解析（核心）

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 74 | `VOID TmrReportParser(RTMP_ADAPTER *pAd, TMR_FRM_STRUC *tmr, BOOLEAN fgFinalResult, UINT32 TOAECalibrationResult)` | |
| 调用者 1 | `chip/mcu/andes_mt.c:2220` | FW 事件处理路径（`fgFinalResult=TRUE`） | |
| 调用者 2 | `common/cmm_data.c:845` | 主机直接接收路径（`fgFinalResult=FALSE`） | |

**第一阶段：参数解析（行 76-103）**

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 1 | 76-82 | 从 `tmr` 结构体提取各字段指针 | |
| 2 | 84-94 | 局部变量声明（`tod_fine`, `tod_low/toa_low/delta_low`, `tod_high/toa_high/delta_high`, `PeerAddr`） | |
| 3 | 84 | `static UINT32 lastest_TOA` | **静态变量**，所有 TMR 会话共享 |
| 4 | 85 | `static UINT32 lastest_sn` | **静态变量**，Responder RX 去重 |
| 5 | 96 | `if (pAd->pTmrCtrlStruct == NULL) return` | TMR 控制块未初始化 → 静默返回 |
| 6 | 99 | `if (pAd->pTmrCtrlStruct->TmrEnable == TMR_DISABLE) return` | TMR 未启用 → 静默返回 |
| 7 | 102 | `pAd->pTmrCtrlStruct->TmrCalResult = TOAECalibrationResult` | 保存校准结果 |

**第二阶段：原始数据转储 + Delta 计算（行 104-118）**

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 8 | 104 | `tmr_raw_dump(...)` | 调试输出 |
| 9 | 106-109 | 提取 `tod_low`, `toa_low`, `tod_high`, `toa_high` | |
| 10 | 112-118 | **Delta 计算**： | |
| - | 112 | `if (ptmr_d0->IR == TMR_IR1_RX)` | Responder（RX） |
| - | 113 | `delta_low = tod_low - toa_low; delta_high = tod_high - toa_high` | |
| - | 115-117 | `else` → Initiator（TX） | |
| - | 116 | `delta_low = toa_low - tod_low; delta_high = toa_high - tod_high` | |

**第三阶段：Responder RX 路径（行 125-142）**

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 11 | 125 | `if (ptmr_d0->IR == TMR_IR1_RX)` | |
| 12 | 127 | `if (lastest_sn == ptmr_d2->field.SnField)` | 去重：SN 重复检测 |
| - | 128-129 | 打印警告日志（不 return） | |
| 13 | 131 | `lastest_sn = ptmr_d2->field.SnField` | 更新最新 SN |
| 14 | 136-138 | `PeerAddr[0] = ptmr_d2->field.Ta0; PeerAddr[1] = ptmr_d2->field.Ta0 >> 8` | 从 DWORD2 提取 TA 低 16 位 |
| - | 138 | `NdisCopyMemory(PeerAddr + 2, (UCHAR *)pta_16, 4)` → `memcpy` | 从 Ta16 读取 TA 高 32 位 |
| 15 | 140-141 | 打印完整 TA 地址 | |

**第四阶段：Initiator TX 路径（行 143-153）**

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 16 | 143 | `else`（`IR == TMR_IR0_TX`） | |
| 17 | 145 | `if (*ptoa_0 == lastest_TOA)` | TOA 重复检测 |
| - | 147 | 打印提示日志 | |
| - | 149 | **`return`** ← 直接返回，不打印 delta | **注意：Initiator 重复 TOA 直接 return，而 Responder 重复 SN 只打日志不 return** |
| 18 | 152 | `lastest_TOA = *ptoa_0` | 更新最新 TOA |

**第五阶段：调试输出（行 155-168）**

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 19 | 155-168 | 打印 TOD/TOA/Delta 等全部调试信息 | |
| 20 | 169 | `return` | |

**返回值**: `VOID`
**关键变量**:
- `lastest_TOA` (行 84): 静态变量，Initiator 去重
- `lastest_sn` (行 85): 静态变量，Responder 去重

**异常路径**:
- `pTmrCtrlStruct == NULL` → 行 96-97 直接 return（静默）
- `TmrEnable == TMR_DISABLE` → 行 99-100 直接 return（静默）
- Initiator 重复 TOA → 行 145-149 直接 return，不打印调试信息也不更新 `lastest_TOA` ← **注意：return 前没有更新 `lastest_TOA`，所以重复 TOA 会每次都触发这个分支，每次都不更新。但注释说 "do not return"，代码却执行了 return** ← 这是一个**值得注意的 issue**
- Responder 重复 SN → 只警告，不 return，继续处理

**未检查返回值**: `tmr_raw_dump` 无返回值；`NdisCopyMemory` 无返回值

---

#### 链 4：TmrUpdateParameter → 更新 TMR 参数

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 172 | `INT TmrUpdateParameter(RTMP_ADAPTER *pAd, UCHAR throughold, UCHAR iter)` | |
| 1 | 174 | `if (pAd->pTmrCtrlStruct == NULL) return FALSE` | 未初始化 → 返回 FALSE（0） |
| 2 | 177 | `pTmrCtrlStruct->TmrThroughold = (throughold != 0) ? throughold : ERROR_DEFAULT_DBM` | 使用默认值 8 |
| 3 | 178 | `pTmrCtrlStruct->TmrIter = (iter != 0) ? iter : TOAE_FSM_ITERATION` | 使用默认值 10 |
| 4 | 180 | `return TRUE` | 成功返回 1 |

**返回值处理**: 调用者需检查 TRUE/FALSE

---

#### 链 5：TmrCtrlInit → TMR 控制块初始化

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 183 | `INT TmrCtrlInit(RTMP_ADAPTER *pAd, UCHAR TmrType, UCHAR Ver)` | |
| 调用者 | `TmrCtrl:242` | 启用路径 | |
| 1 | 185 | `Ret = NDIS_STATUS_SUCCESS` | 默认成功 |
| 2 | 188-203 | `if (pAd->pTmrCtrlStruct != NULL)` | 如果已分配，跳过分配 |
| - | 188 | 已分配 → 只打信息日志 | |
| - | 192 | 未分配 → `os_alloc_mem(pAd, &TmrCtrlStructMem, sizeof(TMR_CTRL_STRUCT))` | |
| - | 194 | **检查**: `if (!TmrCtrlStructMem)` → 打错误日志，`return Ret` | 注意：此时 `Ret` 还是 `NDIS_STATUS_SUCCESS`！→ **bug：分配失败却返回成功状态** |
| - | 200-202 | 成功 → 赋值并设置默认值 | |
| 3 | 205-206 | `if (!pAd->pTmrCtrlStruct) return NDIS_STATUS_FAILURE` | 防御性检查，如果分配失败则返回失败 |
| 4 | 208-213 | 根据 `TmrType` 打日志（Initiator/Responder） | |
| 5 | 216 | `pAd->pTmrCtrlStruct->TmrEnable = TmrType` | 设置类型 |
| 6 | 217 | `AsicSetTmrCR(pAd, TmrType, 0)` → 通过 `arch_ops->archSetTmrCR` 写硬件寄存器 | 硬件使能 |
| 7 | 218 | `return Ret` | |

**返回值关键问题（行 192-197）**:
```
Ret = NDIS_STATUS_SUCCESS;
...
Ret = os_alloc_mem(pAd, (PUCHAR *)&TmrCtrlStructMem, sizeof(TMR_CTRL_STRUCT));
if (!TmrCtrlStructMem) {
    // 分配失败，但 Ret 不管设置为什么，这里 return Ret
    // 如果 os_alloc_mem 返回 NDIS_STATUS_FAILURE，则 Ret = NDIS_STATUS_FAILURE
    // 但 return Ret 正确
}
```
等一下，重新看代码：
```c
Ret = os_alloc_mem(pAd, (PUCHAR *)&TmrCtrlStructMem, sizeof(TMR_CTRL_STRUCT));

if (!TmrCtrlStructMem) {
    MTWF_DBG(...);
    return Ret;  // 如果 os_alloc_mem 失败，Ret 是 NDIS_STATUS_FAILURE（来自 os_alloc_mem 返回值）
}
```
所以如果 `os_alloc_mem` 返回 `NDIS_STATUS_FAILURE` 且 `TmrCtrlStructMem == NULL`，返回 `NDIS_STATUS_FAILURE`——这是正确的。

但问题是：如果 `os_alloc_mem` 返回成功（`NDIS_STATUS_SUCCESS`）但 `TmrCtrlStructMem` 仍为 NULL（不太可能），则返回 `NDIS_STATUS_SUCCESS` 却未分配。

实际上 `os_alloc_mem` 在 Linux 下：
```c
*mem = kmalloc(size, GFP_ATOMIC);
if (*mem) { ... return NDIS_STATUS_SUCCESS; }
else return NDIS_STATUS_FAILURE;
```
所以 `*mem == NULL` 时 `os_alloc_mem` 返回 `NDIS_STATUS_FAILURE`，这是正确的。

但如果 `os_alloc_mem` 在非 Linux 平台（如 RT_NONE）上的实现不同，就可能不一致。

然后是行 205-206 的防御性检查，它在 `else` 分支之外（缩进显示在 if-else 之后），所以无论走哪个分支都会执行——这是正确的。

**异常路径**:
- 分配失败 → 返回 `NDIS_STATUS_FAILURE`
- `pTmrCtrlStruct` 仍为 NULL → 行 205 返回 `NDIS_STATUS_FAILURE`
- `AsicSetTmrCR` 无返回值（VOID），无法知道硬件写是否成功

---

#### 链 6：TmrCtrlExit → TMR 控制块销毁

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 221 | `VOID TmrCtrlExit(RTMP_ADAPTER *pAd)` | |
| 调用者 | `TmrCtrl:244` | 禁用路径 | |
| 1 | 223 | `if (pAd->pTmrCtrlStruct != NULL)` | |
| 2 | 226 | `pAd->pTmrCtrlStruct->TmrEnable = TMR_DISABLE` | |
| 3 | 227 | `os_free_mem(pAd->pTmrCtrlStruct)` → `kfree()` | 释放内存 |
| 4 | 228 | `pAd->pTmrCtrlStruct = NULL` | 指针置空 |

**返回值**: `VOID`
**注意**: `TmrCtrlExit` 不调用 `AsicSetTmrCR(pAd, TMR_DISABLE, ...)` 来禁用硬件 TMR。硬件禁用是由 `TmrCtrl` 的 switch-case 完成的（行 259-263）。

---

#### 链 7：TmrCtrl → TMR 控制总入口（启停 + 硬件寄存器设置）

| 步骤 | 行号 | 代码 | 说明 |
|---|---|---|---|
| 入口 | 237 | `VOID TmrCtrl(RTMP_ADAPTER *pAd, UCHAR TmrType, UCHAR Ver)` | |
| 调用者 | `common/cmm_cfg.c:3000` | 配置路径 | |
| 1 | 239 | `u8 band_idx = hc_get_hw_band_idx(pAd)` → `pAd->band_idx` | 获取当前 band 索引 |
| 2 | 241-244 | `TmrType != TMR_DISABLE` → `TmrCtrlInit(pAd, TmrType, Ver)` | 启用路径 |
| - | 241-244 | `else` → `TmrCtrlExit(pAd)` | 禁用路径 |
| 3 | 246-265 | `switch (TmrType)` | 根据类型设置硬件寄存器 |
| - | 247 | `case TMR_INITIATOR`: `AsicSetTmrCR(pAd, TmrType, band_idx)`; break | |
| - | 253 | `case TMR_RESPONDER`: `AsicSetTmrCR(pAd, TmrType, band_idx)`; break | |
| - | 259 | `case TMR_DISABLE`: `AsicSetTmrCR(pAd, TmrType, band_idx)`; break | |
| - | 260 | `default`: 同 `TMR_DISABLE` | |
| 4 | 267 | `return` | |

**关键观察**:
- 禁用路径（`TmrType == TMR_DISABLE`）同时执行：
  - `TmrCtrlExit`（释放内存）
  - `AsicSetTmrCR(pAd, TMR_DISABLE, band_idx)`（硬件禁用）
- 启用路径先调 `TmrCtrlInit`（分配/重用内存），再调 `AsicSetTmrCR`（硬件写入）
- 如果 `TmrType` 为非法值，走 `default` case，行为同 `TMR_DISABLE`（禁硬件 + 调了 `TmrCtrlExit`？实际上如果 `TmrType` 既不是 DISABLE 也不是...等等，`TmrType != TMR_DISABLE` 时走 `TmrCtrlInit`，所以即使是非法类型也会走 `TmrCtrlInit`，然后 default case 又做硬件禁用）→ **这会造成状态不一致：分配了内存但硬件被禁用**

---

### 3.4 条件编译汇总

| 条件 | 位置 | 影响 |
|---|---|---|
| `#ifdef MT_MAC` | 行 28, 270 | 整个文件 |
| `#ifdef FTM_SUPPORT` | 行 60, 72 | `FillTodToa` 函数 |
| `#ifdef TMR_GEN2` | `mt_dmac.h:1857-1860` | TMR_FRM_STRUC 包含 TmrD7/TmrD8 扩展字段 |
| `#ifdef CFG_BIG_ENDIAN` | `mt_dmac.h` 多处 | TMR 子结构体的位域排列顺序 |

### 3.5 tmr.c 函数指针表

| 位置 | 指针成员 | 定义点 |
|---|---|---|
| `AsicSetTmrCR:1336` | `arch_ops->archSetTmrCR` | `struct _RTMP_ARCH_OP` 中的函数指针，各芯片实现不同 |
| `hc_get_hw_band_idx` | 宏 | `hdev_ctrl.h:180` → `#define hc_get_hw_band_idx(_pAd) (((RTMP_ADAPTER *)_pAd)->band_idx)` |

### 3.6 未检查返回值 / 静默错误

| 函数 | 行号 | 问题类型 | 说明 |
|---|---|---|---|
| `TmrCtrlInit` | 192-197 | 潜在 bug | 如果 `os_alloc_mem` 奇怪返回成功但 `TmrCtrlStructMem` 为 NULL，则返回 `NDIS_STATUS_SUCCESS` 表示错误 |
| `TmrReportParser` | 96-97 | 静默返回 | `pTmrCtrlStruct == NULL` 时无条件 return，无日志 |
| `TmrReportParser` | 99-100 | 静默返回 | `TmrEnable == TMR_DISABLE` 时无条件 return，无日志 |
| `TmrReportParser` | 145-149 | 行为矛盾 | 注释说 "do not return"，但代码实际执行了 `return` |
| `TmrCtrl` | 246-265 | 逻辑问题 | 非法 `TmrType` 走 `TmrCtrlInit`（分配内存）+ default case（硬件禁用），状态不一致 |

---

## 四、函数指针总表

| 指针名称 | 所在文件 | 定义类型/位置 | 赋值点 |
|---|---|---|---|
| `arch_ops->archSetTmrCR` | `hw_ctrl/cmm_asic.c:1336` | `struct _RTMP_ARCH_OP` 成员 | 各芯片 HAL 层（如 `mt7988` 具体实现） |
| `sem_lock_fn` / `sem_unlock_fn` | `rt_none.h:686-687`（声明） | 函数指针在 OS 抽象层结构体中 | 仅 `rt_none.h` 声明，`rt_linux.c` 不涉及 |

---

## 五、锁使用情况

| 文件 | 锁变量 | 类型 | 获取函数 | 行号 | BH/IRQ |
|---|---|---|---|---|---|
| `multi_hif.c` | `mhif_ctrl.lock` | `NDIS_SPIN_LOCK` → `spinlock_t` | `OS_SPIN_LOCK` → `spin_lock()` | 35,45,60,96,106,121 | 普通 spin_lock（无 BH） |
| `multi_hif.c` | `mhif_ctrl.lock` | 同上 | `OS_SPIN_UNLOCK` → `spin_unlock()` | 38,52,65,98,113,127 | 同上 |
| `client_wds.c` | `pAd->ApCfg.CliWdsTabLock` | `NDIS_SPIN_LOCK` | `OS_SEM_LOCK` → `spin_lock_bh()` | 83,94 | BH（软中断禁用） |
| `client_wds.c` | 同上 | 同上 | `OS_SEM_UNLOCK` → `spin_unlock_bh()` | 85,96 | BH |

**关键区别**: `multi_hif.c` 使用 `spin_lock()`（不禁用 BH），`client_wds.c` 使用 `spin_lock_bh()`（禁用 BH）。这意味着 `multi_hif.c` 的函数可以在软中断上下文中安全调用，而 `client_wds.c` 的函数自身会操作 BH 状态。

**client_wds.c 的并发问题**:
- `CliWdsEnryFreeAid`（行 100-118）：遍历所有哈希桶并可能删除条目，全程**无锁**
- `CliWds_ProxyLookup`（行 149-171）：查找并更新时间戳，**无锁**
- `CliWds_ProxyTabMaintain`（行 201-225）：老化维护，**无锁**

---

## 六、内存管理

| 分配点 | 文件:行号 | 大小 | 释放点 | 文件:行号 |
|---|---|---|---|---|
| `multi_hif_entry + hif_ctrl[]` | `multi_hif.c:75` | `size + sizeof(struct multi_hif_entry)` | `multi_hif.c:49,85,99` | `os_free_mem` → `kfree()` |
| 池化分配：`CLIWDS_PROXY_ENTRY x 128` | `client_wds.c:34` | `sizeof(CLIWDS_PROXY_ENTRY) * 128` | `client_wds.c:72` | `os_free_mem` → `kfree()` |
| `TMR_CTRL_STRUCT` | `tmr.c:192` | `sizeof(TMR_CTRL_STRUCT)` | `tmr.c:227` | `os_free_mem` → `kfree()` |

---

## 七、交叉引用文件清单

| 目标文件 | 被以下文件调用 | 定义以下结构/宏 |
|---|---|---|
| `multi_hif.c` | `os/linux/rt_linux.c`, `hif/mt_io.c` | 无 |
| `multi_hif.h` | 仅 `multi_hif.c` 引用 | `struct multi_hif_entry` |
| `client_wds.c` | `ap/ap.c`, `ap/ap_mlme.c`, `ap/ap_data.c`, `common/rtmp_init_inf.c` | 无 |
| `client_wds_cmm.h` | `client_wds.c`, `include/rtmp.h`（间接） | `CLIWDS_PROXY_ENTRY`, `CLIWDS_POOL_SIZE`, `CLIWDS_HASH_TAB_SIZE`, `CLI_WDS_ENTRY_AGEOUT` |
| `tmr.c` | `chip/mcu/andes_mt.c`, `common/cmm_data.c`, `common/cmm_cfg.c`, `chip/mcu/fw_cmd.c` | 无 |
| `tmr.h` | `chip/mcu/andes_mt.c` 等 | `TMR_TYPE` 枚举, 函数声明 |
| `mt_dmac.h` | `tmr.c`（间接通过 rtmp.h） | `TMR_FRM_STRUC`, `_RMAC_RXD_0_TMR`, `TMR_D_1/2/6/7/8` |
| `mt_mac_ctrl.h` | `tmr.c`（间接） | `TMR_CTRL_STRUCT` |
| `link_list.h` | `multi_hif.c`, `client_wds.c` | `_DL_LIST`, `LIST_HEADER`, 全部链表操作 |
| `rt_os_util.h` | 所有文件（间接） | `OS_SPIN_LOCK/UNLOCK` 函数声明 |
| `rt_linux.c` | 链接时 | `OS_SPIN_LOCK/UNLOCK`, `os_alloc_mem/free/zero` 实现 |
| `cmm_asic.h/c` | `tmr.c` | `AsicSetTmrCR`（函数指针转发到 `arch_ops->archSetTmrCR`） |

---

## 八、汇总统计

| 指标 | multi_hif.c | client_wds.c | tmr.c | 合计 |
|---|---|---|---|---|
| 总行数 | 173 | 228 | 271 | **672** |
| 函数数量 | 12 | 9 | 7 | **28** |
| 静态函数 | 1 | 1 | 0 | **2** |
| 条件编译块 | 0 | 1 | 3 | **4** |
| 函数指针引用 | 0 | 0 | 1 | **1** |
| 未检查返回值 | 0 | 2 | 1 | **3** |
| 静默错误 | 0 | 2 | 3 | **5** |
| EXPORT_SYMBOL | 0 | 0 | 0 | **0** |
| 锁变量 | 1 | 1 | 0 | **2** |
| 循环（for/while/DlListForEach） | 4 | 9 | 2 | **15** |

---

## 九、发现的关键问题

1. **`multi_hif.c:gid_set/rid_set` 无锁写**（行 148-164）→ 与 `get_by_gid` 的有锁读形成数据竞争
2. **`client_wds.c: CliWdsEnryFreeAid` 无锁遍历删除**（行 107-116）→ 全程不持锁
3. **`client_wds.c: CliWds_ProxyLookup` 无锁**（行 149-171）→ 更新 `LastRefTime` 时有竞争
4. **`client_wds.c: CliWds_ProxyTabInit` 内存分配失败静默**（行 34-44）→ 分配失败后哈希桶空转
5. **`tmr.c:TmrReportParser` Initiator 重复 TOA 路径的矛盾**（行 145-149）→ 注释说 "do not return"，代码执行 return
6. **`tmr.c:TmrCtrl` 非法 TmrType 导致状态不一致**（行 241-265）→ init 分配了内存但 default case 禁硬件
7. **所有 `container_of` 调用**都不检查输入指针有效性
8. **`lastest_TOA`/`lastest_sn` 为静态变量**（tmr.c:84-85）→ 多 BSSID/多 pAd 场景下会串扰

---

*追溯完成。三个文件共 672 行，追溯了所有 28 个函数、15 个循环、2 把锁、4 个条件编译块。边界标记处（EXPORT_SYMBOL）均为 0，说明全部为模块内部符号。*
