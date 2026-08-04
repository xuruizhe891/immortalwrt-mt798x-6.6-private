# ap_qload.c 并发安全性分析

> 追溯时间：2026-07-13
> 文件路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
> 目的：分析 QLOAD 相关数据在多执行上下文间的并发安全性

---

## 1. 执行上下文总览

`ap_qload.c` 暴露的接口被多个执行上下文调用，这是理解并发问题的前提。

| 编号 | 执行上下文 | 触发方式 | 调用链 | 优先级/可抢占性 |
|------|-----------|---------|--------|---------------|
| A | **MlmePeriodicExecTimer** | 内核定时器（`Mlme.c:1849` 注册，约 100ms 间隔） | `MlmePeriodicExecTimer` → `MlmePeriodicExec` → (每隔 1s 执行) `update_ap_qload_to_bcn` → `QBSS_LoadUpdate` | softirq 上下文，SMP 上可与其他 CPU 并发 |
| B | **BCN_UPDATE_PRETBTT** | 由 `HwCtrlHandleUpdateBeacon` 处理，该 handler 通过 `HW_BEACON_UPDATE` 宏入队到 HwCmdQ，由 **`RTPCICmdThread`** 内核线程出队执行 | `HwCtrlHandleUpdateBeacon` → `BCN_UPDATE_PRETBTT` case → `QBSS_LoadUpdate` → `updateBeaconRoutineCase` → `QBSS_LoadIsAlarmIssued` | 内核线程（进程上下文），与 A 可同时运行于不同 CPU |
| C | **iwpriv / proc 写** | 用户态通过 `iwpriv` 或 proc 文件系统触发 | `Set_QloadAlarmTimeThreshold_Proc` → `QBSS_LoadAlarmReset` | 进程上下文，可被 A/B 抢占 |
| D | **iwpriv / proc 写** | 同上 | `Set_QloadAlarmNumThreshold_Proc` | 进程上下文 |
| E | **iwpriv / proc 写** | 同上 | `Set_QloadClr_Proc` → `QBSS_LoadStatusClear` | 进程上下文 |
| F | **iwpriv / proc 读** | 同上 | `Show_QoSLoad_Proc` → 读取统计数组 | 进程上下文 |
| G | **cfg80211 vendor 配置** | 用户态通过 nl80211 vendor 命令 | `cfg80211_vndr_ap.c:61` → `QBSS_LoadAlarmReset` | 进程上下文 |
| H | **AP 配置** | `ap_cfg.c:11995` 设置 BeaconPeriod 时 | `ap_cfg.c:11995` → `QBSS_LoadAlarmReset` | 进程上下文 |
| I | **AP 启动初始化** | 模块初始化 | `ap.c:546` → `QBSS_LoadInit` | 进程上下文，一次性（早于所有定时器启动） |
| J | **通道切换完成** | 内核命令线程 | `cmm_cmd.c:541` → `QBSS_LoadAlarmResume` | 内核线程上下文 |

**关于 B 上下文的确认**：

`UpdateBeaconHandler`（`bcn.c:1556`）内部调用 `HW_BEACON_UPDATE` 宏（第 1706 行），该宏将 beacon 更新请求入队到硬件命令队列（HwCmdQ）。实际处理函数 `HwCtrlHandleUpdateBeacon`（`hw_ctrl.c:934`）通过 `RTPCICmdThread` 内核线程出队执行。因此 **BCN_UPDATE_PRETBTT 的运行上下文不是 softirq，而是内核线程（进程上下文）**。

但是，`RTMP_HANDLE_PRETBTT_INT_EVENT`（`hw_ctrl_cmd.c:495`）调用 `UpdateBeaconHandler` 传入 `BCN_UPDATE_PRETBTT`，这个函数可能在 **硬件中断上下文** 被调用。而 `UpdateBeaconHandler` 内部会在进入时检查 `in_interrupt()`（`bcn.c:1564`），以决定是在中断上下文直接执行还是走命令队列。**无论哪种路径，QBSS_LoadUpdate 最终在哪个上下文中运行需要看具体硬件实现——但至少在某些路径下，它可以与 MlmePeriodicExecTimer 同时运行在不同 CPU 上。**

---

## 2. QLOAD_CTRL 结构体字段访问清单

`QLOAD_CTRL` 定义于 `include/rtmp.h:5426`。所有对该结构体字段的访问均通过 `pQloadCtrl` 指针，该指针来自 `HcGetQloadCtrl(pAd)` 或 `hc_get_qload_by_wdev(wdev)`，最终指向 `pAd->hdev_ctrl->HwResourceCfg.PhyCtrl.QloadCtrl`——这是一个**全局唯一的嵌入结构体实例**，不是 per-BSS 也不是 per-CPU。

以下按字段列出所有读写操作及是否有锁保护。

### 2.1 FlgQloadEnable (UINT8)

| 操作 | 函数 | 访问类型 | 锁 | 上下文 |
|------|------|---------|-----|-------|
| 写 TRUE | `QBSS_LoadInit:296` | 写 | 无 | I（init，一次性） |
| 读 | `QBSS_LoadInit:293` | 读 | 无 | I |
| 读 | `QBSS_LoadUpdate:687` | 读 | 无 | A, B |
| 读 | `MakeQBSSLoadIe:508` | 读 | 无 | 构建 beacon 上下文 |
| 读 | `QBSS_LoadElementAppend_HSTEST:531` | 读 | 无 | beacon 构建 |
| 读 | `QBSS_LoadElementAppend:576` | 读 | 无 | beacon 构建 |

**结论**：`QBSS_LoadInit` 是 AP 启动时一次性调用，发生在所有定时器启动之前。后续只有读操作，**安全**。

### 2.2 FlgQloadAlarmIsSuspended (BOOLEAN)

| 操作 | 函数 | 访问类型 | 锁 | 上下文 |
|------|------|---------|-----|-------|
| 写 TRUE | `QBSS_LoadAlarmSuspend:401` | 写 | 无 | A（从 QBSS_LoadUpdate 内部调用）|
| 写 FALSE | `QBSS_LoadAlarmResume:376` | 写 | 无 | A（从 QBSS_LoadAlarm 内部）、J |
| 写 FALSE | `QBSS_LoadAlarmReset:350` | 写 | 无 | C（iwpriv）、G（cfg80211）、H（AP 配置）|
| 读 | `QBSS_LoadUpdate:688` | 读 | 无 | A, B |
| 读 | `QBSS_LoadUpdate:751` | 读 | 无 | A, B |
| 读 | `QBSS_LoadUpdate:784` | 读 | 无 | A, B |
| 读 | `QBSS_LoadUpdate:837` | 读 | 无 | A, B |
| 读（宏） | `QLOAD_DOES_ALARM_OCCUR` (rtmp.h:5463) | 读 | 无 | 不定 |

**竞态分析**：

- **C ↔ A/B**：`Set_QloadAlarmTimeThreshold_Proc` (C) 调用 `QBSS_LoadAlarmReset` 写入 `FlgQloadAlarmIsSuspended = FALSE`。如果在写的同时，定时器上下文 (A) 或 beacon 更新线程 (B) 正在 `QBSS_LoadUpdate` 中读这个字段，结果是未定义的——缺乏任何内存屏障。
- **A ↔ B**：两个定时器路径同时在 `QBSS_LoadUpdate` 中读写该字段（688/751/784/837 行多次读取），**构成 data race**。

### 2.3 FlgQloadAlarm (BOOLEAN)

| 操作 | 函数 | 访问类型 | 锁 | 上下文 |
|------|------|---------|-----|-------|
| 写 TRUE | `QBSS_LoadAlarm:217` | 写 | 无 | A（从 QBSS_LoadUpdate 内部调用）|
| 写 FALSE | `QBSS_LoadAlarmReset:347` | 写 | 无 | C, G, H |
| 写 FALSE | `QBSS_LoadIsAlarmIssued:455` | 读-改-写 | 无 | B（updateBeaconRoutineCase → ...）|
| 写 FALSE | `QBSS_LoadUpdate:878` | 写 | 无 | A |
| 写 FALSE | `QBSS_LoadStatusClear:912` | 写 | 无 | E |
| 读 | `QBSS_LoadIsAlarmIssued:453` | 读（并清除） | 无 | B |

**竞态分析**：

- **QBSS_LoadIsAlarmIssued 的读-改-写非原子**：第 453 行 `BOOLEAN FlgQloadAlarm = pQloadCtrl->FlgQloadAlarm;` 读取，第 455 行 `pQloadCtrl->FlgQloadAlarm = FALSE;` 清除。如果被 A 上下文的 `QBSS_LoadUpdate:878` 或 `QBSS_LoadAlarm:217` 中断，可能**丢失 alarm 事件**或**误清除**。
  - 例如：A 刚写入 `FlgQloadAlarm = TRUE`，B 读取到 TRUE 后准备清除，但清除尚未执行时 A 又写入 FALSE——逻辑混乱。
  - 经典的 **TOCTOU (Time-of-check to time-of-use) 竞态**。
- **C ↔ A/B**：`QBSS_LoadAlarmReset`（写 FALSE）与定时器中的并发读写形成 race。

### 2.4 QloadAlarmNumber (UINT32)

| 操作 | 函数 | 访问类型 | 锁 | 上下文 |
|------|------|---------|-----|-------|
| ++ | `QBSS_LoadAlarm:129` | 读-改-写 | 无 | A |
| 写 0 | `QBSS_LoadAlarmReset:349` | 写 | 无 | C, G, H |
| 读（宏） | `QLOAD_ALARM_EVER_OCCUR` (rtmp.h:5464) | 读 | 无 | 不定 |

**竞态分析**：

- `pQloadCtrl->QloadAlarmNumber++` 在 ARMv8 上对应 **LOAD-LINKED/STORE-CONDITIONAL** 或 **LDR + ADD + STR** 序列，不是原子操作。如果两个 CPU 同时执行该语句（A 和 B 同时触发 alarm），会导致计数丢失（只增加 1 而非 2）。
- `QBSS_LoadAlarmReset`（上下文 C/G/H）写入 0 的时机如果与定时器增量重叠，计数会被**清零或部分覆盖**。

### 2.5 QloadAlarmBusyTimeThreshold (UINT8) / QloadAlarmBusyNumThreshold (UINT8)

| 操作 | 函数 | 访问类型 | 锁 | 上下文 |
|------|------|---------|-----|-------|
| 写 | `Set_QloadAlarmTimeThreshold_Proc:1020` | 写 | 无 | D |
| 写 | `Set_QloadAlarmNumThreshold_Proc:1048` | 写 | 无 | D |
| 写（默认值） | `QBSS_LoadInit:315-316` | 写 | 无 | I |
| 读 | `QBSS_LoadUpdate:752, 755, 785, 788, 838, 842` | 读 | 无 | A, B |
| 读 | `QBSS_LoadIsBusyTimeAccepted:485, 488` | 读 | 无 | ACS（自动信道选择）|

**竞态分析**：

- **D ↔ A/B**：`Set_QloadAlarmTimeThreshold_Proc` (D) 写入 `QloadAlarmBusyTimeThreshold` 时，定时器 (A/B) 可能在 `QBSS_LoadUpdate` 中读该值。对于 `UINT8`，在大多数架构上是单字节原子读，**但不保证**（ARMv8 上对齐单字节访问是原子的，但编译器优化可能将其聚合到寄存器操作中，且缺乏内存屏障意味着读取方可能看到陈旧值）。
- 更严重的是：`Set_QloadAlarmTimeThreshold_Proc` 写完阈值后调用 `QBSS_LoadAlarmReset(pAd)`（第 1021 行），而 `QBSS_LoadAlarmReset` 内部写多个 QLOAD_CTRL 字段（`FlgQloadAlarm`、`QloadAlarmDuration`、`QloadAlarmNumber`、`FlgQloadAlarmIsSuspended`、以及通过 `QBSS_LoadAlarmBusyTimeThresholdReset` 调用写 `QloadBusyTimeThreshold`）。这一系列写操作**没有整体原子性**，定时器可能在中间状态读到部分更新。

### 2.6 QloadAlarmDuration (UINT8) / QloadAlarmBusyNum (UINT8)

| 操作 | 函数 | 访问类型 | 锁 | 上下文 |
|------|------|---------|-----|-------|
| 多维读写 | `QBSS_LoadUpdate:843-878` | 读-改-写 | 无 | A |
| 写 0 | `QBSS_LoadAlarmReset:348-349` | 写 | 无 | C, G, H |
| 写 0 | `QBSS_LoadUpdate:867-868, 876-877` | 写 | 无 | A |
| 写 | `QBSS_LoadStatusClear:913` | 写 | 无 | E |

**竞态分析**：

- `QBSS_LoadUpdate` 中 843-878 行对 `QloadAlarmDuration` 和 `QloadAlarmBusyNum` 的 **非原子读-改-写序列** 在 A ↔ B 并发时是典型的 data race。
- 如果定时器 A 和 B 同时在 `QloadAlarmDuration == 0` 的分支（第 843 行）递增 `QloadAlarmDuration`，会导致**双倍递增**，缩短报警持续时间或提前解除报警抑制期。

### 2.7 QloadBusyTimeThreshold (UINT32) / QloadTimePeriodLast (UINT32)

| 操作 | 函数 | 访问类型 | 锁 | 上下文 |
|------|------|---------|-----|-------|
| 写 | `QBSS_LoadAlarmBusyTimeThresholdReset:255-258` | 写 | 无 | A（从 QBSS_LoadUpdate 调用）、C/G/H（从 QBSS_LoadAlarmReset 间接调用）|
| 写 | `QBSS_LoadUpdate:705` | 写 | 无 | A |
| 写 | `Set_QloadAlarmTimeThreshold_Proc:1022` | 写 | 无 | D |
| 读 | `QBSS_LoadUpdate:755, 788` | 读 | 无 | A, B |
| 读 | `QBSS_LoadIsBusyTimeAccepted:488` | 读 | 无 | ACS |

**竞态分析**：

- A 路径写了 `QloadTimePeriodLast`（第 705 行），B 路径读它（但 B 路径也写它——不过 B 的路径也走入 `QBSS_LoadUpdate` 的相同分支）。A 和 B 同时执行 `QBSS_LoadUpdate` 时，`QloadTimePeriodLast` 的写（第 705 行）和随后的 `QloadBusyTimeThreshold` 重算之间缺乏一致性。
- `QBSS_LoadAlarmBusyTimeThresholdReset` 中的计算涉及 UINT32 乘除（`pQloadCtrl->QloadAlarmBusyTimeThreshold *= ... /= ... <<= ...`），如果被另一个写入中断，结果错误。

### 2.8 QloadUpTimeLast (ULONG)

| 操作 | 函数 | 访问类型 | 锁 | 上下文 |
|------|------|---------|-----|-------|
| 写 | `QBSS_LoadUpdate:710` | 写 | 无 | A, B |
| 读 | `QBSS_LoadUpdate:693-694` | 读 | 无 | A, B |

**竞态分析**：

- A 和 B 同时执行 `QBSS_LoadUpdate` 时，`pQloadCtrl->QloadUpTimeLast` 的写入（第 710 行）与读取（第 693 行）形成 race。结果可能导致 `TimePeriod` 计算基于错误的时间差，产生错误的阈值。

### 2.9 统计累积字段（通道利用率）

| 字段 | 写 | 上下文 | 读 | 上下文 | 锁 |
|------|------|-------|------|-------|-----|
| `QloadChanUtilTotal` | `QBSS_LoadUpdate:794, 825` | A, B | `QBSS_LoadUpdate:799` | A, B | 无 |
| `QloadChanUtilTotalCcaNavTx` | `QBSS_LoadUpdate:795, 826` | A, B | `QBSS_LoadUpdate:801` | A, B | 无 |
| `QloadChanUtilBeaconCnt` | `QBSS_LoadUpdate:798(++), 824(=0)` | A, B | `QBSS_LoadUpdate:798(读)`, `QBSS_LoadBusyTimeGet:425` | A, B, 不定 | 无 |
| `QloadChanUtil` | `QBSS_LoadUpdate:815, 819` | A, B | - | - | 无 |
| `QloadChanUtilCcaNavTx` | `QBSS_LoadUpdate:816, 821` | A, B | `QBSS_LoadElementAppend:586` | beacon 构建 | 无 |
| `QloadLatestChannelBusyTimePri` | `QBSS_LoadUpdate:770` | A, B | - | - | 无 |
| `QloadLatestChannelBusyTimeSec` | `QBSS_LoadUpdate:737` | A, B | - | - | 无 |

**竞态分析——这是最严重的一组 race**：

`QBSS_LoadUpdate` 中 794-832 行对统计累积字段的读写构成**复合非原子操作**：

```
pQloadCtrl->QloadChanUtilTotal += BusyTime;           // 794
pQloadCtrl->QloadChanUtilTotalCcaNavTx += BusyTimeCcaNavTx;  // 795
if (++pQloadCtrl->QloadChanUtilBeaconCnt >= pQloadCtrl->QloadChanUtilBeaconInt) {  // 798
    // 读取累积值并计算百分比
    pQloadCtrl->QloadChanUtil = ...;                   // 815
    pQloadCtrl->QloadChanUtilCcaNavTx = ...;           // 816
    // 重置累积值
    pQloadCtrl->QloadChanUtilBeaconCnt = 0;            // 824
    pQloadCtrl->QloadChanUtilTotal = 0;                // 825
    pQloadCtrl->QloadChanUtilTotalCcaNavTx = 0;        // 826
}
```

如果 A 和 B 同时执行这个块：
1. `QloadChanUtilTotal += BusyTime` 的 += 操作不是原子的，两个 CPU 上的加法可能交错，导致**累加结果错误**。
2. `QloadChanUtilBeaconCnt` 的自增和清零可能交错，导致 **BeaconCnt 跳过阈值**（从 4 直接跳到 6，因为两个 CPU 各加 1 然后一个 CPU 清零，另一个 CPU 不知道）——这样**永远不会达到 QloadChanUtilBeaconInt 阈值，累积值永不重置**。
3. 或者反过来：一个 CPU 清零累积值时，另一个 CPU 刚做 `+=` 然后被清零——**累积值丢失**。
4. 计算出的 `QloadChanUtil` 通道利用率百分比**完全不可靠**。

### 2.10 QloadBusyCountPri / QloadBusyCountSec (UINT32[20])

| 操作 | 函数 | 访问类型 | 锁 | 上下文 |
|------|------|---------|-----|-------|
| ++ | `QBSS_LoadUpdate:747, 780` | 读-改-写 | 无 | A, B |
| 读 | `Show_QoSLoad_Proc:944-949, 954-959` | 读 | 无 | F |
| 清零 | `QBSS_LoadInit:309-310` | 写 | 无 | I |
| 清零 | `QBSS_LoadStatusClear:905-906` | 写 | 无 | E |

**竞态分析**：

- `pQloadCtrl->QloadBusyCountPri[BusyTimeId]++` 的非原子增量在 A ↔ B 并发时导致计数低估。
- F 上下文（proc 读）与 A/B 上下文的写形成 race：读取时可能看到**部分更新的数组**（例如数组前半是旧值后半是新值）。

### 2.11 QBSS_LoadAlarm 内部的 MacTab 遍历（第 151-212 行）

```
pMacTable = pAd->MacTab;                              // 151
for (StaId = 0; VALID_UCAST_ENTRY_WCID(pAd, StaId); StaId++) {  // 152
    MAC_TABLE_ENTRY *pEntry = entry_get(pAd, StaId);  // 153
    ...
    if (!IS_ENTRY_CLIENT(pEntry)) continue;            // 156
    if (pEntry->Sst != SST_ASSOC) continue;            // 159
    ...
    mac_entry_delete(pAd, pEntry, TRUE);               // 209
}
```

- **没有持有 `pAd->MacTabLock`**（第 186 行的 `NdisReleaseSpinLock` 被注释掉，且从未看到对应的 `NdisAcquireSpinLock`）。
- 遍历过程中同时调用了 `mac_entry_delete`（第 209 行）——修改 MacTable 条目——而其他上下文可能同时在遍历或修改同一张表。
- 其他驱动文件（如 `ap_wds.c`）在遍历 MacTab 时都明确持有 `NdisAcquireSpinLock(pAd->MacTabLock)`。

**这是明确的安全违规**。

---

## 3. 全局共享数据访问

### 3.1 pAd->ApCfg.MBSSID[] （第 138、193、194、285、608 行）

- `QBSS_LoadUpdate`（第 671 行）遍历 `pAd->ApCfg.BssidNum` 和 `pAd->ApCfg.MBSSID[]`
- `update_ap_qload_to_bcn`（第 608 行）同样遍历
- `QBSS_LoadInit`（第 284 行）遍历用于初始化
- 没有看到对 ApCfg 的保护锁（类似 `ApCfgLock` 或 `BssidNumLock`）

### 3.2 pAd->OneSecMibBucket（第 736、767、768 行）

- `QBSS_LoadUpdate` 从 `pAd->OneSecMibBucket` 读取 `ChannelBusyTime`、`ChannelBusyTimeCcaNavTx`
- `Update_Mib_Bucket_One_Sec` 写入这个结构——在同一 `MlmePeriodicExec` 调用中顺序执行（先写后读），但在 BCN_UPDATE_PRETBTT 路径中没有先更新 bucket 就读取

### 3.3 pAd->wdev_list（Set_QloadClr_Proc 第 991 行）

- `Set_QloadClr_Proc` 遍历 `pAd->wdev_list[i]` 并调用 `QBSS_LoadStatusClear`
- 其他上下文可能同时修改 wdev_list 或 wdev 结构

### 3.4 pAd->CommonCfg.BeaconPeriod（多处）

-  `QBSS_LoadUpdate:654` 读取，`QBSS_LoadAlarmBusyTimeThresholdReset` 在其内部使用
-  `Show_QoSLoad_Proc:941` 读取
-  由 `ap_cfg.c:11990` 写入，而该写入函数随后调用 `QBSS_LoadAlarmReset`，但定时器可能正在 `QBSS_LoadUpdate` 中读取该值

---

## 4. 关键竞态场景汇总

### 场景 1：两个定时器路径同时执行 QBSS_LoadUpdate（A ↔ B）

这是最核心的竞态。

```
CPU0 (MlmePeriodicExecTimer)      CPU1 (BCN_UPDATE_PRETBTT handler)
│                                  │
├─ QBSS_LoadUpdate(pAd, UpTime)    ├─ QBSS_LoadUpdate(pAd, UpTime)
│   ├─ 读 FlgQloadAlarmIsSuspended  │   ├─ 读 FlgQloadAlarmIsSuspended
│   ├─ += QloadChanUtilTotal        │   ├─ += QloadChanUtilTotal   ← RACE!
│   ├─ ++QloadChanUtilBeaconCnt     │   ├─ ++QloadChanUtilBeaconCnt ← RACE!
│   ├─ 比较阈值、自增计数器          │   ├─ 比较阈值、自增计数器    ← RACE!
│   └─ 写 QloadChanUtil             │   └─ 写 QloadChanUtil        ← RACE!
```

**影响**：通道利用率计算错误，alarm 状态机紊乱，可能导致带宽切换决策错误或信道切换不触发。

### 场景 2：iwpriv 写入与定时器运行（C/D ↔ A/B）

```
CPU0 (Set_QloadAlarmTimeThreshold_Proc)   CPU1 (MlmePeriodicExecTimer)
│                                           │
├─ pQloadCtrl->QloadAlarmBusyTimeThreshold  │
│   = value;                                │
├─ QBSS_LoadAlarmReset(pAd)                 ├─ QBSS_LoadUpdate 正在执行
│   ├─ FlgQloadAlarm = FALSE;               │   ├─ 读 FlgQloadAlarmIsSuspended
│   ├─ QloadAlarmDuration = 0;              │   ├─ 读 QloadAlarmBusyTimeThreshold
│   ├─ QloadAlarmNumber = 0;                │   ├─ 运算中间值
│   ├─ FlgQloadAlarmIsSuspended = FALSE;    │   └─ ...
│   └─ QBSS_LoadAlarmBusyTimeThresholdReset │
│       ├─ 写 QloadBusyTimeThreshold        │
│       └─ 写 QloadTimePeriodLast           │
```

**影响**：阈值、状态标志、累积字段可能读到不一致的中间态。CPU1 可能在 CPU0 写了一半时读取，或者在旧阈值下做判断但新阈值下做复位。

### 场景 3：QBSS_LoadIsAlarmIssued 与 QBSS_LoadUpdate 的 FlgQloadAlarm 冲突

```
CPU0 (BCN_UPDATE_PRETBTT → updateBeaconRoutineCase)
│
├─ QBSS_LoadIsAlarmIssued(pAd)
│   ├─ BOOLEAN val = pQloadCtrl->FlgQloadAlarm;  ← 读到 TRUE
│   │                                      CPU1 (MlmePeriodicExecTimer)
│   │                                       ├─ QBSS_LoadUpdate()
│   │                                       │   └─ 在 878 行写 FlgQloadAlarm = FALSE
│   ├─ pQloadCtrl->FlgQloadAlarm = FALSE;   ← 但是 CPU1 已经清除了！
│   └─ return val;  ← 返回了 TRUE
```

或者反向：

```
CPU0 (BCN_UPDATE_PRETBTT)                   CPU1
│  QBSS_LoadIsAlarmIssued                    │  QBSS_LoadAlarm
│  ├─ 读到 FALSE                             │  ├─ 写 TRUE
│  ├─ 准备清除（但已经是 FALSE）               │  ├─ set FlgQloadAlarm = TRUE
│  └─ 返回 FALSE                             │  但刚刚被读取了...
```

**影响**：alarm 事件**丢失**（下游检查 `FlgQloadIsAlarmIssued` 来决定是否切换带宽 / 信道，丢失 alarm 意味着不切换）。

### 场景 4：Set_QloadClr_Proc 与定时器统计累积（E ↔ A/B）

```
Set_QloadClr_Proc                   QBSS_LoadUpdate
│                                    │
├─ for each wdev:                    ├─ pQloadCtrl->QloadBusyCountPri[id]++
│   QBSS_LoadStatusClear             ├─ ...
│   ├─ QloadChanUtilTotal = 0        ├─ QloadChanUtilTotal += BusyTime
│   ├─ FlgQloadAlarm = FALSE         ├─ ...
│   └─ QloadAlarmBusyNum = 0         └─ 正在 ++ 过程中
└─ 依次清除
```

**影响**：清零和累积同时发生，导致**清零后增长**或**增长后被清零**，数据的逻辑一致性丢失。

---

## 5. 注释中的 SpinLock 线索

第 186 行的注释：

```c
/*NdisReleaseSpinLock(&pAd->MacTabLock); */
```

这出现在 `QBSS_LoadAlarm` 中 `MlmeAllocateMemory` 失败后。这表明：
1. 开发者**知道**在遍历 MacTab 时需要持有 `MacTabLock`
2. 但对应的 `NdisAcquireSpinLock` 不存在——已删除或从未写过
3. 只有释放（release）被注释掉了，这说明代码可能在一个加了锁的路径中被复制过来，但锁获取被去掉了

这是一个**已识别但未修复的安全漏洞信号**。

---

## 6. 结论与建议

### 6.1 总体评估

**ap_qload.c 整体没有采用任何并发保护机制。** 文件中不存在 `NdisAcquireSpinLock`、`spin_lock`、`mutex_lock` 或任何其他同步原语。整个 QLOAD_CTRL 结构体及其所有字段在任何并发访问下都不安全。

### 6.2 严重程度分级

| 级别 | 问题 | 实际影响 |
|------|------|---------|
| **P0** | MacTab 遍历无锁（第 151-212 行）+ 调用 `mac_entry_delete` | 可能导致 MacTable 损坏、悬挂指针、内核崩溃 |
| **P0** | `QBSS_LoadUpdate` 在 A ↔ B 上下文多字段复合非原子操作 | 通道利用率统计完全错误；alarm 状态机逻辑错误 |
| **P1** | `QBSS_LoadIsAlarmIssued` 的读-改-写与 `QBSS_LoadUpdate` 竞争 | alarm 事件丢失或误触发，影响 20/40MHz 切换决策 |
| **P1** | `QloadAlarmNumber++` 非原子增量 | 计数丢失，调试和监控信息不可靠 |
| **P1** | proc 读写接口（Show_QoSLoad_Proc / Set_*_Proc）与定时器无保护 | 读时看到不一致数据，写时破坏定时器正在使用的状态 |
| **P2** | `FlgQloadAlarmIsSuspended` 被多上下文同时读写 | alarm 挂起/恢复逻辑异常 |

### 6.3 建议修复方向

1. **引入 per-adapter 的 spinlock（如 `QloadLock`）保护 QLOAD_CTRL 结构体**。由于 `QBSS_LoadUpdate` 可能在定时器上下文（A）调用，需要使用 `spin_lock_irqsave` / `NdisAcquireSpinLock`（在 Ralink 驱动中对应关闭本地中断的版本）。

2. **将 `QBSS_LoadUpdate` 中对 QLOAD_CTRL 的大块复合操作（第 683-880 行）纳入临界区**。更细粒度的锁（分段加锁/解锁）可以减少竞争窗口，但需要确保每个逻辑组的原子性。

3. **`QBSS_LoadIsAlarmIssued` 的读-清除操作必须加锁**，或使用原子操作（如 `atomic_test_and_clear_bit`）替代手动 BOOLEAN 读写。

4. **`QBSS_LoadAlarm` 中的 MacTab 遍历必须加 `MacTabLock`**。

5. **proc 接口的读写（`Set_*_Proc`、`Show_QoSLoad_Proc`）应在访问 QLOAD_CTRL 前获取锁**。

6. **考虑使用 per-CPU 的累积计数器**（`QloadChanUtilTotal`、`QloadBusyCountPri` 等），在读取时求和，彻底消除累加阶段的竞争。

7. **`QloadAlarmNumber` 应改为 `atomic_t`** 或使用原子操作。

### 6.4 关于此代码是否真的需要修复

这套闭源驱动很可能只运行在**单核**的嵌入式设备上（MT7988D 是 3 核，但 WiFi 驱动的定时器和处理可能绑定在单个核上）。如果所有定时器和处理都在同一 CPU 上执行，且内核是非抢占的（`CONFIG_PREEMPT_NONE`），那么在 UP（单处理器）上，softirq 不会互相抢占——**但进程上下文（iwpriv）仍会被 softirq 抢占**。

此外，MT7988D 是 **3 核 Cortex-A73**，WiFi 驱动使用 `RTPCICmdThread` 内核线程。MLME 定时器在一个 CPU 上触发 softirq，而 `RTPCICmdThread` 可能在另一个 CPU 上运行——这意味着 **SMP 上的真正并发是存在的**。

即使只在单核上运行，`Set_*_Proc`（进程上下文）被 `MlmePeriodicExecTimer`（softirq）抢占的 race 也无法避免。

因此这些竞态在目标硬件上**是真实存在的**。
