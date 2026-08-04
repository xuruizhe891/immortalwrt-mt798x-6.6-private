# ap_qload.c 综合风险评估报告

> 生成：2026-07-13（v23 更新 — 合并并发安全性分析）
> 源文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`（1055 行）
> 方法：合并 6 份已有分析的已验证结论，不重复验证
>
> **分析来源**：
> - `ap_qload-RTEnqueueInternalCmd验证.md`
> - `ap_qload-MiniportMMRequest验证.md`
> - `ap_qload-条件编译分析.md`
> - `穿行测试-AsicSetChBusyStat-完整验证记录.md`
> - `v11-验证-ap_qload-21版.md`
> - **`ap_qload-并发分析.md`（v23 新增）**

---

## 一、函数清单 + 外部调用全表

### 1.1 文件内部函数（static）

| 函数名 | 行号 | 返回值 | 调用者 |
|--------|------|--------|--------|
| `QBSS_LoadAlarm` | 114 | `VOID` | `QBSS_LoadUpdate` |
| `QBSS_LoadAlarmBusyTimeThresholdReset` | 249 | `static` | `QBSS_LoadInit`, `QBSS_LoadUpdate`, `Set_QloadAlarm*Threshold_Proc` |
| `QBSS_LoadAlarmReset` | 344 | `VOID` | `QBSS_LoadInit`, `Set_QloadAlarm*Threshold_Proc` |
| `QBSS_LoadAlarmResume` | 373 | `VOID` | `ChannelRescanHdlr`（外部文件 `cmm_cmd.c`） |
| `QBSS_LoadAlarmSuspend` | 398 | `VOID` | `QBSS_LoadAlarm` |
| `QBSS_LoadIsAlarmIssued` | 451 | `BOOLEAN` | `ap_autoChSel.c`（外部） |
| `QBSS_LoadIsBusyTimeAccepted` | 482 | `BOOLEAN` | `ap_autoChSel.c`（外部） |
| `QBSS_LoadInit` | 260 | `VOID` | `ApCommonBootUpInit`（外部 `ap.c`） |
| `QBSS_LoadUpdate` | 646 | `VOID` | `update_ap_qload_to_bcn`（同文件） |
| `update_ap_qload_to_bcn` | 597 | `VOID` | `OneSecPeriodicRound`（外部定时器） |
| `QBSS_LoadStatusClear` | 885 | `VOID` | 外部调用 |
| `QBSS_LoadElementAppend` | 555 | `ULONG` | `MakeQBSSLoadIe`（同文件） |
| `MakeQBSSLoadIe` | 502 | `ULONG` | `MgtMacHeaderInit` 回调链 |
| `Show_QoSLoad_Proc` | 936 | `INT` | `iwpriv` proc 接口 |
| `Set_QloadAlarmTimeThreshold_Proc` | 1017 | `INT` | `iwpriv` proc 接口 |
| `Set_QloadAlarmNumThreshold_Proc` | 1045 | `INT` | `iwpriv` proc 接口 |
| `QBSS_LoadElementAppend_HSTEST` | 520 | `ULONG` | 当前未编译（`CONFIG_HOTSPOT_R2` 未定义） |

### 1.2 外部函数调用表（风险视角）

所有已验证的外部函数定义位置。已排除 test-G 版的误标结论（`hc_get_qload_by_wdev` 和 `os_str_tol` 已证实有开源实现，非有源码）。

| 调用的函数 | 定义文件 | 行号 | 返回值检查 | 备注 |
|-----------|---------|------|-----------|------|
| `MiniportMMRequest` | `common/cmm_data.c` | 947 | **[错误] 未检查**（L199） | 已验证异常链 |
| `wlan_operate_set_ht_bw` | `hw_ctrl/cmm_asic.c` | 公共 API | **[错误] 未检查**（L215） | 返回值 INT32 |
| `RTEnqueueInternalCmd` | `common/cmm_cmd.c` | 135 | **[错误] 未检查**（L227） | 已验证异常链 |
| `AsicSetChBusyStat` | `hw_ctrl/cmm_asic.c` | 500 | **[错误] 未检查**（L301） | 已验证异常链 |
| `hc_radio_query_by_wdev` | `hw_ctrl/hdev_ctrl.c` | 424 | **[正确] 已检查**（L716） | |
| `hc_get_qload_by_wdev` | `hw_ctrl/hdev_ctrl.c` | 1253 | **[正确] 已检查**（L508） | 非有源码 |
| `HcGetQloadCtrl` | `hw_ctrl/hdev_ctrl.c` | 1274 | N/A（VOID*） | |
| `HcGetQloadCtrlByRf` | `hw_ctrl/hdev_ctrl.c` | 1239 | N/A（VOID*） | |
| `wmode_2_rfic` | `common/cmm_cfg.c` | 589 | N/A | 非有源码 |
| `MgtMacHeaderInit` | `common/mlme.c` | 4937 | N/A | 有开源实现 |
| `MakeOutgoingFrame` | `common/mlme.c` | 5000 | 有检查 | |
| `MlmeAllocateMemory` | `common/mlme.c` | 公共 API | **[正确] 已检查**（L180-182） | 失败时 `continue` |
| `MlmeFreeMemory` | `common/mlme.c` | 公共 API | N/A（VOID） | |
| `mac_entry_delete` | `common/cmm_data.c` | 公共 API | N/A | **在无锁竞态中调用** |
| `NdisGetSystemUpTime` | `include/os/rt_linux.h` | 623 | N/A | static inline 实现 |
| `os_str_tol` | `os/linux/rt_linux.c` | 3208 | **[错误] 部分未检查**（L1020, L1048） | 非有源码 |
| `hc_is_sw_sta_enable` | `hw_ctrl/hdev_ctrl.c` | 2057 | N/A | |
| `hc_is_sw_wcid` | `hw_ctrl/hdev_ctrl.c` | 2046 | N/A | |

### 1.3 函数指针注册点

| 函数指针 | 所属结构体 | 注册状态 | 调用点 |
|---------|-----------|---------|--------|
| `arch_ops->archSetChBusyStat` | `_RTMP_ARCH_OP` | [错误] 未注册（mt7992 保持 NULL） | L301 |
| `ctrl->hdev_ops->radio_info` | `hdev_ops` | 注册点在开源（`hwifi_main.c:1742`），数据源有源码 | L716 |

---

## 二、已验证的异常链

### 2a. RTEnqueueInternalCmd — 未检查 → CmdQ 满 → 信道重扫丢失 → 告警永久挂起

**来源**：`ap_qload-RTEnqueueInternalCmd验证.md`

**调用点**：`ap_qload.c:227`，`QBSS_LoadAlarm` 的 `else` 分支（非 2.4GHz HT40 场景 → 走信道切换路径）

**函数**：`RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, &i, sizeof(UCHAR))`，定义于 `cmm_cmd.c:135-202`

| 失败路径 | 返回值 | 触发条件 |
|----------|--------|---------|
| A | `NDIS_STATUS_FAILURE` | `fRTMP_ADAPTER_NIC_NOT_EXIST` 标志置位 |
| B | `NDIS_STATUS_RESOURCES` | `cmdqelmt` 内存分配失败 |
| C | `NDIS_STATUS_RESOURCES` | `buffer` 内存分配失败 |
| D | `NDIS_STATUS_FAILURE` | 命令队列满（size ≥ 512）或命令线程不在运行态 |

**异常传播链**：

```
QBSS_LoadAlarm 进入 else 分支（非 2.4GHz HT40）
  ├─ [L128] QBSS_LoadAlarmSuspend(pAd) → FlgQloadAlarmIsSuspended = TRUE
  ├─ [L227] RTEnqueueInternalCmd（返回值未检查）
  │    └─ 失败：命令未入队，CMDTHREAD_CHAN_RESCAN 不执行
  ├─ 函数返回，QBSS_LoadAlarmResume 在 else 分支未调用
  │
  ▼
后续 QBSS_LoadUpdate（每 1 秒触发）：
  └─ [L688-689] FlgQloadAlarmIsSuspended == TRUE → return（跳过整个更新路径）
       └─ 告警系统永久挂起，不再监测信道忙
            └─ 系统停留在当前拥塞信道上，无自动恢复
```

**恢复条件**：
- 正常路径：`RTEnqueueInternalCmd` 成功 → `ChannelRescanHdlr` 执行 → L541 调用 `QBSS_LoadAlarmResume`
- 外部干预：`iwpriv ra0 set qloadalarmtimethres=0` 禁用告警，或重启驱动
- [错误] **无自动恢复机制**：失败后没有重试逻辑、没有超时恢复、没有备份路径

**第二隐患：`auto_ch_score_flag` 空转循环**

`ChannelRescanHdlr`（`cmm_cmd.c:533`）中 `if (!pAd->ApCfg.auto_ch_score_flag)` 为假时跳过实际信道切换，但 `QBSS_LoadAlarmResume` 仍执行。导致：

```
告警触发 → 入队 → ChannelRescanHdlr → 恢复告警（FlgQloadAlarmIsSuspended=FALSE）
                                        但信道未切换
                                       ↓
下次 QBSS_LoadUpdate → busy 仍超阈值 → 再次触发告警 → 再次入队 → 无限空转循环
```

消耗命令队列深度和 CPU，但不做任何实际信道变更。

---

### 2b. MiniportMMRequest — 未检查 → Deauth 丢帧 → 状态撕裂

**来源**：`ap_qload-MiniportMMRequest验证.md`

**调用点**：`ap_qload.c:199`，`QBSS_LoadAlarm` 的 `if` 分支（2.4GHz HT40 降宽场景 → 踢不兼容 STA）

**函数**：`MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL)`，定义于 `cmm_data.c:947`

| 失败路径 | 返回值 | 触发场景 |
|----------|--------|---------|
| A | `NDIS_STATUS_SUCCESS`（伪成功） | `WF_RESET_IN_PROGRESS` 为 TRUE，未实际发送 |
| B | `NDIS_STATUS_FAILURE` | `RTMPAllocateNdisPacket` 分配失败 |
| C | `NDIS_STATUS_FAILURE` | `wdev_search_by_address` 返回 NULL |
| D | `NDIS_STATUS_FAILURE` | `send_mlme_pkt` 下层返回错误 |
| E（跳过） | — | `TxsInsertCbEntry` 失败（但 QBSS_LoadAlarm 传 Callback=NULL，此路径被跳过） |

**异常传播链**：

```
QBSS_LoadAlarm if 分支（2.4GHz HT40 降宽）
  ├─ 遍历所有 STA
  │    ├─ 过滤条件通过 → bDisconnectSta = TRUE
  │    ├─ [L180] MlmeAllocateMemory（已检查，失败则 continue）
  │    ├─ 构造 Deauth 帧
  │    ├─ [L199] MiniportMMRequest（返回值未检查）
  │    │    └─ 失败：Deauth 帧未发送 → STA 侧仍认为关联
  │    ├─ [L200] MlmeFreeMemory（释放缓冲区，安全）
  │    ├─ [L209] mac_entry_delete（无论 Deauth 是否发送，均执行！）
  │    └─ continue
  │
  ▼
状态撕裂：
  驱动侧：STA MAC 条目已被删除，不认该 STA 的数据/管理帧
  STA 侧：未收到 Deauth，认为仍在关联状态，继续发送数据
  └─ STA 数据帧到达 AP 后被丢弃 → 连接异常 → 保活超时 → STA 主动重连
```

**尽力而为模式分析**（已验证）：
- 单个 STA 的 `MiniportMMRequest` 失败不影响循环中其他 STA 的处理（`continue` 而非 `break`）
- `MlmeAllocateMemory` 失败是唯一被主动防范的故障点（失败则 `continue` 跳过该 STA）
- **关键设计矛盾**：`MlmeAllocateMemory` 失败时 STA 免于被踢（安全保守），但 `MiniportMMRequest` 失败时 `mac_entry_delete` 仍执行（激进状态撕裂）

**伪成功路径（WF_RESET）**：
- `WF_RESET_IN_PROGRESS` 时直接返回 `NDIS_STATUS_SUCCESS`（`cmm_data.c:961-963`）
- 调用者无法区分真实成功和伪成功
- 伪成功同样导致状态撕裂

**并发叠加风险**：`QBSS_LoadAlarm` 中的 MacTab 遍历本身没有持 `MacTabLock`（详见 §4.4）。即便 `MiniportMMRequest` 成功，`mac_entry_delete` 也可能与另一个上下文的 MacTab 操作并发，造成更深层的状态损坏。

---

### 2c. AsicSetChBusyStat — 芯片未实现 → 降级到软件 MIB

**来源**：`穿行测试-AsicSetChBusyStat-完整验证记录.md`

**调用点**：`ap_qload.c:301`，`QBSS_LoadInit` 内部

**函数**：`AsicSetChBusyStat(pAd, pQloadCtrl->FlgQloadEnable)`，定义于 `hw_ctrl/cmm_asic.c:500-511`

**穿行测试结论（五层验证）**：

| 验证步骤 | 结果 |
|---------|------|
| 1. `archSetChBusyStat` 全仓库搜索定义/注册点 | 无任何赋值语句（`->member =` 或 `.member =`） |
| 2. mt7992_archOp_init 逐行检查（mt7992.c:13348-13465） | 110+ 个成员赋值，不包括 `archSetChBusyStat` |
| 3. 结构体分配清零确认（`hdev_ctrl.c:24-43`） | `os_alloc_mem` + `os_zero_mem` 整块清零，成员自动为 NULL |
| 4. 调用时序确认 | `hdev_ctrl_init`（清零）先于 `mt7992_init`（使用） |
| 5. 反汇编交叉验证（mt7992.o） | 确认 `archSetChBusyStat` 偏移处无 `str` 指令写入 |

**异常传播链**：

```
QBSS_LoadInit（ap_qload.c:301）
  └─ AsicSetChBusyStat(pAd, pQloadCtrl->FlgQloadEnable)
       └─ hc_get_arch_ops(pAd->hdev_ctrl) → &ctrl->arch_ops
            └─ arch_ops->archSetChBusyStat == NULL（未注册）
                 → 跳过函数指针调用
                 → AsicNotSupportFunc(pAd, __func__) → 打印日志
                 → return FALSE
                 → QBSS_LoadInit 未检查返回值 → 继续执行
```

**实际影响**：
- 硬件通道忙碌状态控制功能在 mt7992 上未实现
- 不影响功能：`QBSS_LoadUpdate` 通过软件方式（`OneSecMibBucket`）完成统计
- 属于 **无效但安全的控制点**——被调用但从不执行有意义的操作
- 若未来芯片实现了此功能，调用者未检查返回值的问题需一并修复

---

## 三、条件编译影响：硬编码符号一览

**来源**：`ap_qload-条件编译分析.md`

### 3.1 符号状态总表

| 符号 | 出现 `#ifdef` 块数 | 定义位置 | 定义条件 | 控制性质 | 当前状态 |
|------|-------------------|---------|---------|---------|---------|
| `AP_QLOAD_SUPPORT` | 1（整个文件） | `rtmp_comm.h:59` | 在 `#ifdef CONFIG_AP_SUPPORT` 内、`#ifndef VENDOR_FEATURE3_SUPPORT` 内 | **硬编码** | **已定义** |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | ~16 | `rtmp.h:5453` | 结构体 `_QLOAD_CTRL` 内部无条件 `#define` | **硬编码** | **已定义** |
| `QLOAD_FUNC_BUSY_TIME_STATS` | ~5 | `rtmp.h:5449` | 同结构体内无条件 `#define` | **硬编码** | **已定义** |
| `CONFIG_HOTSPOT_R2` | 2 | `config_ap.mk:361` | `#ifdef CONFIG_HOTSPOT` + `ifeq (CONFIG_HOTSPOT_SUPPORT,y)` | **Kconfig 控制** | **未定义** |
| `CONFIG_AP_SUPPORT` | 间接 | `config_ap.mk:181` | 无条件加入 WFLAGS | **硬编码**（AP 编译路径下） | **已定义** |
| `VENDOR_FEATURE3_SUPPORT` | 引用 | 无定义位置 | — | 全仓库无 `#define` | **未定义** |

### 3.2 硬编码 vs Kconfig 控制

**硬编码符号（3个）——不受 `.config` 控制**：

1. **`AP_QLOAD_SUPPORT`**：顶层文件守卫。因 `CONFIG_AP_SUPPORT` 无条件加入 WFLAGS 且 `VENDOR_FEATURE3_SUPPORT` 未定义，**实质上永久开启**。若关闭：整个文件为空，10+ 外部文件的 `#ifdef AP_QLOAD_SUPPORT` 调用处同步失效。
2. **`QLOAD_FUNC_BUSY_TIME_ALARM`**：告警全链路保护。编译时始终启用（`rtmp.h` 内无条件 `#define`），但**运行时默认禁用**——`QBSS_LOAD_ALRAM_BUSY_TIME_THRESHOLD = 0`（L70）。
3. **`QLOAD_FUNC_BUSY_TIME_STATS`**：统计分桶路径。同样无条件 `#define`，始终编译。

**Kconfig 控制符号（1个）**：

4. **`CONFIG_HOTSPOT_R2`**：唯一受 Kconfig 控制的符号。当前未定义，HSTEST 版 IE 构建函数为编译期死代码。

### 3.3 设计观察

- **编译-运行分离**：告警逻辑始终编译，但通过默认阈值 = 0 在运行时禁用。用户可通过 `iwpriv` 按需启用，无需重新编译。这是合理的设计。
- **三个核心开关全硬编码**：用户无法通过 `.config` 或 Kconfig 关闭任何 qload 功能。代码体积和功能取舍不是 MTK SDK 给用户的选项。
- **内外调用差异**：外部通过 `QBSS_LoadIsAlarmIssued`、`QBSS_LoadIsBusyTimeAccepted` 等函数访问告警状态，这些函数在告警未定义时走 `#else` 分支返回安全默认值（`FALSE` / `TRUE`），不会导致链接错误。

---

## 四、并发安全性分析

**来源**：`ap_qload-并发分析.md`

### 4.1 执行上下文总览

`ap_qload.c` 暴露的接口被 **多个执行上下文** 调用，这是理解并发问题的前提。

| 编号 | 执行上下文 | 触发方式 | 调用链 | 优先级/可抢占性 |
|------|-----------|---------|--------|---------------|
| A | **MlmePeriodicExecTimer** | 内核定时器（约 100ms 间隔） | `MlmePeriodicExec` → (1s 间隔) `update_ap_qload_to_bcn` → `QBSS_LoadUpdate` | softirq 上下文，SMP 上可与其他 CPU 并发 |
| B | **BCN_UPDATE_PRETBTT** | `HwCtrlHandleUpdateBeacon` 处理，由 `RTPCICmdThread` 内核线程出队执行 | `HwCtrlHandleUpdateBeacon` → `BCN_UPDATE_PRETBTT` → `QBSS_LoadUpdate` / `QBSS_LoadIsAlarmIssued` | 内核线程（进程上下文），与 A 可同时运行于不同 CPU |
| C | **iwpriv/proc 写**（阈值） | 用户态 `iwpriv` 触发 | `Set_QloadAlarmTimeThreshold_Proc` → `QBSS_LoadAlarmReset` | 进程上下文，可被 A/B 抢占 |
| D | **iwpriv/proc 写**（num 阈值） | 同上 | `Set_QloadAlarmNumThreshold_Proc` | 进程上下文 |
| E | **iwpriv/proc 写**（清零） | 同上 | `Set_QloadClr_Proc` → `QBSS_LoadStatusClear` | 进程上下文 |
| F | **iwpriv/proc 读** | 同上 | `Show_QoSLoad_Proc` | 进程上下文 |
| G | **cfg80211 vendor** | `nl80211 vendor` 命令 | `cfg80211_vndr_ap.c:61` → `QBSS_LoadAlarmReset` | 进程上下文 |
| H | **AP 配置** | 设置 BeaconPeriod | `ap_cfg.c:11995` → `QBSS_LoadAlarmReset` | 进程上下文 |
| I | **AP 启动初始化** | 模块初始化 | `ap.c:546` → `QBSS_LoadInit` | 进程上下文，一次性（早于所有定时器启动）|
| J | **通道切换完成** | 内核命令线程 | `cmm_cmd.c:541` → `QBSS_LoadAlarmResume` | 内核线程上下文 |

**核心冲突对**：

- **A ↔ B**：softirq 定时器 vs 内核线程（beacon 更新），可同时运行于不同 CPU 上，`QBSS_LoadUpdate` 被重入——这是最核心的竞态来源。
- **C/D/E/F ↔ A/B**：进程上下文（`iwpriv`）可被 softirq 抢占，引发写-写和读-写冲突。

### 4.2 QLOAD_CTRL 字段竞态摘要

`QLOAD_CTRL` 定义于 `include/rtmp.h:5426`，是指向 `pAd->hdev_ctrl->HwResourceCfg.PhyCtrl.QloadCtrl` 的**全局唯一嵌入结构体实例**（非 per-BSS 也非 per-CPU）。**文件中不存在 `NdisAcquireSpinLock`、`spin_lock`、`mutex_lock` 或任何其他同步原语。**

| 字段 | 类型 | 写操作（上下文） | 读操作（上下文） | 竞态等级 |
|------|------|----------------|----------------|---------|
| `FlgQloadEnable` | UINT8 | Init 一次性写 (I) | 多处读 (A, B, beacon 构建) | **安全**（init 后只读） |
| `FlgQloadAlarmIsSuspended` | BOOLEAN | A, J, C, G, H | A, B | **P2** — 多上下文读写，无锁 |
| `FlgQloadAlarm` | BOOLEAN | A, B, C, E, G, H | B（读并清除） | **P1** — `QBSS_LoadIsAlarmIssued` 读-改-写非原子 |
| `QloadAlarmNumber` | UINT32 | A (++), C, G, H (=0) | 宏读取 | **P1** — `++` 非原子，丢失计数 |
| `QloadAlarmBusyTimeThreshold` | UINT8 | D (写), I (设默认值) | A, B, ACS | **P2** — 读-写 race |
| `QloadAlarmBusyNumThreshold` | UINT8 | D (写), I (设默认值) | A, B | **P2** — 同上 |
| `QloadAlarmDuration` | UINT8 | A (读-改-写), C, G, H (=0) | A | **P1** — 非原子递增 |
| `QloadAlarmBusyNum` | UINT8 | A (写), E (=0) | — | **P1** — 同上 |
| `QloadBusyTimeThreshold` | UINT32 | A (写), D (写) | A, B, ACS | **P1** — 复合重算非原子 |
| `QloadTimePeriodLast` | UINT32 | A (写) | A, B | **P1** — 读-写 race |
| `QloadUpTimeLast` | ULONG | A, B (写) | A, B (读) | **P1** — 读-写 race |
| `QloadChanUtilTotal` | (累积) | A, B (`+=`) | A, B（读后计算） | **P0** — `+=` 非原子，累计错误 |
| `QloadChanUtilBeaconCnt` | (累积) | A, B (`++`, `=0`) | A, B | **P0** — 自增/清零交错，阈值永不到达 |
| `QloadChanUtil` | (计算值) | A, B (写) | beacon 构建（读） | **P0** — 计算结果因竞态不可信 |
| `QloadBusyCountPri[20]` | UINT32[20] | A, B (`++`), E (`=0`) | F（读） | **P1** — 非原子递增；读到部分更新数组 |

### 4.3 关键竞态场景

#### 场景 S1：两个定时器路径同时执行 QBSS_LoadUpdate（A ↔ B）— P0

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

**影响**：通道利用率统计完全错误（`+=` 非原子、`++` 非原子、清零和累加交错）。alarm 状态机紊乱（阈值判断基于错误统计），可能导致带宽切换（20/40MHz）决策错误或触发频率异常。

#### 场景 S2：iwpriv 写入与定时器运行（C/D ↔ A/B）— P1

```
CPU0 (Set_QloadAlarmTimeThreshold_Proc)   CPU1 (MlmePeriodicExecTimer)
│                                           │
├─ QloadAlarmBusyTimeThreshold = value      │
├─ QBSS_LoadAlarmReset(pAd)                 ├─ QBSS_LoadUpdate 正在执行
│   ├─ FlgQloadAlarm = FALSE                │   ├─ 读 FlgQloadAlarmIsSuspended
│   ├─ QloadAlarmDuration = 0               │   ├─ 读 QloadAlarmBusyTimeThreshold
│   ├─ QloadAlarmNumber = 0                 │   ├─ ...运算中间值...
│   └─ ...更多字段写入...                    │   └─ 基于部分更新状态做判断
```

**影响**：阈值、状态标志、累积字段可能读到**不一致的中间态**。CPU1 可能在 CPU0 写了一半时读取，基于旧阈值判断但伴随新的复位操作，导致逻辑混乱。

#### 场景 S3：QBSS_LoadIsAlarmIssued 的读-改-写与 QBSS_LoadUpdate 冲突 — P1

```
CPU0 (BCN_UPDATE_PRETBTT)                   CPU1 (MlmePeriodicExecTimer)
├─ QBSS_LoadIsAlarmIssued(pAd)              ├─ QBSS_LoadUpdate
│   ├─ BOOLEAN val = FlgQloadAlarm           │   └─ FlgQloadAlarm = FALSE（878行）
│   ├─ FlgQloadAlarm = FALSE                 │
│   └─ return val  ← 若 CPU1 先清除则返回错   │
```

**影响**：alarm 事件**丢失**（下游 `ap_autoChSel.c` 调用 `QBSS_LoadIsAlarmIssued` 决定是否切换带宽/信道；丢失 alarm 意味着应当切换时不切换）。

#### 场景 S4：Set_QloadClr_Proc 与定时器统计累积（E ↔ A/B）— P1

```
Set_QloadClr_Proc                    QBSS_LoadUpdate
│                                     │
├─ for each wdev:                     ├─ QloadBusyCountPri[id]++
│   QBSS_LoadStatusClear              ├─ QloadChanUtilTotal += BusyTime
│   ├─ QloadChanUtilTotal = 0         ├─ ...
│   └─ ...清零其他字段                  └─ 正在累加过程中
```

**影响**：清零和累积同时发生，导致清零后增长或增长后被清零，数据逻辑一致性丢失。

### 4.4 MacTab 遍历无锁（P0）

`QBSS_LoadAlarm`（第 151-212 行）遍历 `pAd->MacTab` 并调用 `mac_entry_delete`，但**没有持有 `pAd->MacTabLock`**。

```c
pMacTable = pAd->MacTab;                              // 151
for (StaId = 0; VALID_UCAST_ENTRY_WCID(pAd, StaId); StaId++) {  // 152
    MAC_TABLE_ENTRY *pEntry = entry_get(pAd, StaId);  // 153
    ...
    mac_entry_delete(pAd, pEntry, TRUE);               // 209
}
```

- **第 186 行注释** `/*NdisReleaseSpinLock(&pAd->MacTabLock); */` 表明开发者**知道**需要持锁，但锁获取代码不存在（已删除或从未写过）。
- 其他驱动文件（如 `ap_wds.c`）在遍历 MacTab 时都显式持有 `NdisAcquireSpinLock(pAd->MacTabLock)`。
- 遍历过程中调用 `mac_entry_delete` 修改 MacTable，其他上下文（关联/去关联路径、AP 配置、WDS 管理）可能同时遍历或修改同一张表。
- 这直接违反驱动内约定，**是明确的安全违规**。

**实际影响**：MacTable 损坏（悬挂指针、链表断裂）、内核崩溃、或数据面静默丢包。

### 4.5 关于 SMP 真实性的确认

MT7988D 是 **3 核 Cortex-A73**，WiFi 驱动使用 `RTPCICmdThread` 内核线程。MLME 定时器在一个 CPU 上触发 softirq，而 `RTPCICmdThread` 可能在另一个 CPU 上运行——SMP 上的真正并发存在。

即使在单核上，`Set_*_Proc`（进程上下文）被 `MlmePeriodicExecTimer`（softirq）抢占的 race 也无法避免。因此这些竞态在目标硬件上**是真实存在的**。

### 4.6 严重程度分级

| 级别 | 问题 | 代码位置 | 实际影响 |
|------|------|---------|---------|
| **P0** | MacTab 遍历无锁 + 调用 `mac_entry_delete` | L151-212 | MacTable 损坏、悬挂指针、内核崩溃 |
| **P0** | `QBSS_LoadUpdate` 中统计累积字段（`QloadChanUtilTotal`、`QloadChanUtilBeaconCnt`、`QloadChanUtil`）多上下文（A↔B）复合非原子操作 | L794-832 | 通道利用率统计完全错误；alarm 状态机紊乱；带宽切换决策错误 |
| **P1** | `QBSS_LoadIsAlarmIssued` 读-改-写（读后清除）与 `QBSS_LoadUpdate` 的 `FlgQloadAlarm` 写入竞争 | L451-455 vs L878 | alarm 事件丢失或误触发，影响 20/40MHz 切换 |
| **P1** | `QloadAlarmNumber++` 非原子增量 | L129 | 计数丢失（期望 +2 实际 +1），调试和监控不可靠 |
| **P1** | `QloadBusyCountPri[20]++` 非原子递增 + proc 读取 `Show_QoSLoad_Proc` 无保护 | L747, L780 vs L936-959 | 计数低估（并发写-写）；proc 读看到部分更新数组 |
| **P1** | iwpriv 写入（`Set_*_Proc` → `QBSS_LoadAlarmReset`）多字段无整体原子性 | L1017-1048 vs L646-880 | 定时器读到中间态（部分更新字段组合）|
| **P2** | `FlgQloadAlarmIsSuspended` 被 A/B/C/G/H 多上下文同时读写 | 多处 | alarm 挂起/恢复逻辑异常（非紧急，挂起后不会立即造成损坏）|
| **P2** | 阈值字段（`QloadAlarmBusyTimeThreshold`、`QloadBusyTimeThreshold`）多上下文读写 | L752, 755, 785, 788, 838, 842 | 阈值检查基于陈旧值 |

---

## 五、综合风险评估（五维评价）

### 5.1 风险对比表（原 R1-R4 + 新增 R5-R6）

| 风险项 | 触发条件 | 发生概率 | 影响范围 | 恢复机制 | 综合等级 |
|--------|---------|---------|---------|---------|---------|
| **R1**: 告警永久挂起（RTEnqueueInternalCmd 失败） | 队列满512、内存极紧缺、NIC被移除 | **极低** | **高**（告警系统永久停止） | **无**（需外部干预） | **中** |
| **R2**: 空转循环（auto_ch_score_flag 开启） | `auto_ch_score_flag = TRUE` | **取决于构建默认值** | **中**（消耗命令队列+CPU） | 自动（每次告警→恢复，但循环持续） | **中低** |
| **R3**: 状态撕裂（MiniportMMRequest 失败） | 内存分配失败、wdev竞态注销、QM入队失败、WF_RESET中 | **中**（4种失败路径） | **中**（单STA状态撕裂，保活超时恢复） | **有**（STA侧保活超时后重连，但延迟不确定） | **中** |
| **R4**: 无效控制点（AsicSetChBusyStat 未注册） | 全面调用 | **100%**（mt7992上） | **无**（软件MIB替代） | N/A | **极低** |
| **R5**: MacTab 无锁遍历 + mac_entry_delete（新增） | `QBSS_LoadAlarm` 被调用且进入 if 分支（2.4GHz HT40 踢 STA） | **中**（用户启用告警且 HT40 降宽条件满足） | **极高**（MacTable 损坏、内核崩溃） | **无** | **高** |
| **R6**: QBSS_LoadUpdate 复合统计竞态（新增） | `QBSS_LoadUpdate` 在 A↔B 上下文同时执行 | **高**（beacon 更新和 MlmePeriodicExecTimer 均为周期性触发） | **高**（统计完全错误，alarm 决策错误） | **无**（全链路无锁保护） | **高** |

### 5.2 R5 和 R6 详细评价

#### R5：MacTab 无锁遍历（QBSS_LoadAlarm）

| 维度 | 评价 |
|------|------|
| **触发条件** | 用户启用告警（`iwpriv ra0 set qloadalarmtimethres=<正值>`），信道忙超阈值，`QBSS_LoadAlarm` 进入 if 分支（2.4GHz HT40 降宽踢 STA）。遍历过程中调用 `mac_entry_delete`。 |
| **发生概率** | **中**。告警启用后信道忙是常见场景，MacTab 遍历在踢 STA 路径上每次 `QBSS_LoadAlarm` 调用时执行。 |
| **影响范围** | **极高**。MacTable 是驱动核心数据结构，无锁遍历 + `mac_entry_delete` 可能导致悬挂指针、链表断裂、内核崩溃，或静默数据面损坏。其他文件（如 `ap_wds.c`）在遍历该表时都持锁，这违反约定。 |
| **恢复机制** | **无**。MacTable 损坏没有自动恢复路径——损坏后只能重启驱动或重启系统。 |

**综合风险等级：[红] 高**（中概率 × 极高影响 × 无恢复 = 最严重缺陷）

#### R6：QBSS_LoadUpdate 复合统计竞态

| 维度 | 评价 |
|------|------|
| **触发条件** | `MlmePeriodicExecTimer`（A）与 `BCN_UPDATE_PRETBTT`（B）同时执行 `QBSS_LoadUpdate`。两者均周期性触发，间隔重叠窗口内双方同时操作同一组累计字段。 |
| **发生概率** | **高**。A 每 1 秒触发，B 随每个 beacon 间隔触发（约 100ms 级），两者在 SMP 上定期并发执行。 |
| **影响范围** | **高**。通道利用率统计完全不可信（`+=` 非原子、`++` 非原子、清零与累加交错）；alarm 状态机基于错误统计决策；`QloadChanUtil` 可能为任意值。直接影响带宽切换（20/40MHz）决策正确性。 |
| **恢复机制** | **无**。每次 `QBSS_LoadUpdate` 调用之间的状态不累积恢复——错误统计持续产生错误决策。只有外部禁用告警才能停止。 |

**综合风险等级：[红] 高**（高概率 × 高影响 × 无恢复 = 核心数据路径缺陷）

### 5.3 风险矩阵图（更新）

```
影响  ▲
      │
 极高  │                           ■ R5
      │
 高    │      R1(极低×高)       ■ R6
      │                         ■ R1
 中    │  R2(条件×中)  R3(中×中)  ■ R3
      │                         ■ R2
 低    │  R4(100%×无)
      │
 无    └────────────────────────────────► 概率
         极低    低    中    高    极高
```

### 5.4 告警启用与风险暴露关系

`QBSS_LOAD_ALRAM_BUSY_TIME_THRESHOLD` 默认 **0**（L70）→ 告警默认不触发 → **R1/R2/R3/R5/R6 默认处于休眠状态**。

用户通过 `iwpriv ra0 set qloadalarmtimethres=<正值>` 启用告警后，**全部 6 条风险链同步激活**：

- **R1**：`RTEnqueueInternalCmd` 失败 → 告警永久挂起
- **R2**：`auto_ch_score_flag` 空转循环
- **R3**：`MiniportMMRequest` 失败 → 状态撕裂
- **R5**：MacTab 无锁并发遍历 → 数据结构损坏
- **R6**：`QBSS_LoadUpdate` 统计竞态 → 决策错误

其中 **R5 和 R6 即使在无外部竞争条件下也存在**——R5 在 `QBSS_LoadAlarm` 执行时（无论并发与否）存在 MacTab 结构不安全，R6 在 A↔B 并发执行时必定触发。

---

## 六、文件总体健康度（重新评分）

### 6.1 评分表（v23 重新评分）

| 维度 | 评分 | 依据 |
|------|------|------|
| **逻辑正确性** | 6/10 | 纯单线程逻辑设计合理。但并发导致统计累积结果不可信、alarm 状态机在竞态下行为异常。 |
| **错误处理** | 3/10 | 4 处外部函数返回值未检查（L199, L215, L227, L301），无错误日志，无声失效。**（不变）** |
| **可恢复性** | 4/10 | RTEnqueueInternalCmd 失败后无自动恢复；MiniportMMRequest 失败依赖 STA 侧保活。并发损坏（MacTable）完全不可恢复。 |
| **条件编译设计** | 6/10 | 编译-运行分离设计合理。但三个核心开关全硬编码（不可 Kconfig 关闭）。**（不变）** |
| **依赖关系** | 8/10 | 所有外部函数有开源实现（非有源码），函数指针注册点清晰。**（不变）** |
| **注释完整性** | 6/10 | 主要函数有注释。但无返回值风险说明、无并发安全说明、MacTabLock 注释（仅释放）暴露已知问题。 |
| **可观测性** | 4/10 | 正常路径有日志；失败路径和竞态场景几乎无日志。**（不变）** |
| **并发安全** | **1/10** | **全文件无任何同步原语**。P0 级 MacTab 无锁违反驱动内约定。QBSS_LoadUpdate 多字段复合非原子操作。唯一的防护是默认运行时告警关闭。 |

### 6.2 总体健康度：**4.8/10 — 不合格（需重大加固）**

**从原 5.6/10 降至 4.8/10**，原因：

1. **并发安全评分**从估算的 7/10（原假设"单线程驱动，并发压力低"）修正为 **1/10**（全文件无锁，P0 缺陷）
2. **逻辑正确性评分**从 7/10 降至 6/10（并发下统计结果不可信，而原有评分假定单线程正确即可）
3. 新增的 **R5 和 R6 风险**整体大幅提升风险矩阵的严重程度

**正面**：
- 核心业务逻辑（信道忙统计、降宽决策、IE 载荷构建）在无竞争条件下设计正确
- 默认运行时禁用告警的设计使大部分异常处于休眠状态
- 兼容性保证：`#else` 分支提供安全默认值，外部调用不会断裂

**负面**：
- **并发安全完全缺失**是最大缺陷——P0 级 MacTab 问题可导致内核崩溃
- 4 处返回值未检查构成失效放大效应
- 默认运行时屏蔽风险降低了紧急度，但用户启用告警后风险集中爆发
- 无声失效是最危险的模式：状态撕裂、告警永久挂起、数据损坏均不产生日志
- 一处空转循环（`auto_ch_score_flag` 路径）构成逻辑 bug

### 6.3 改进建议优先级（v23 更新）

| 优先级 | 建议 | 影响 |
|--------|------|------|
| **P0** | `ap_qload.c:151-212` `QBSS_LoadAlarm` 中 MacTab 遍历加 `pAd->MacTabLock`（获取和释放配对），消除 MacTable 损坏风险 | **消除 R5** |
| **P0** | `QBSS_LoadUpdate`（L646-881）中对 QLOAD_CTRL 复合统计字段引入 spinlock（`NdisAcquireSpinLock`，因可能在 softirq 上下文调用，需关本地中断版本） | **消除 R6** |
| **P0** | `QBSS_LoadIsAlarmIssued`（L451-455）的读-清除操作加锁或改用 `atomic_test_and_clear_bit` | **消除 R3 和 S3** |
| **P1** | `ap_qload.c:227` 检查 `RTEnqueueInternalCmd` 返回值，失败时打印错误日志并调用 `QBSS_LoadAlarmResume` 释放告警挂起 | 消除 R1 永久挂起 |
| **P1** | `ap_qload.c:199` 检查 `MiniportMMRequest` 返回值，失败时跳过后面的 `mac_entry_delete` 或打印日志 | 部分消除 R3 状态撕裂 |
| **P1** | `QloadAlarmNumber` 改为 `atomic_t` 或使用原子操作 | 消除计数丢失 |
| **P1** | `Set_*_Proc` 和 `Show_QoSLoad_Proc` 访问 QLOAD_CTRL 前获取锁，防止读取不一致中间态 | 降低 S2 风险 |
| **P2** | 确认 `auto_ch_score_flag` 默认值，若为 TRUE 则需评估空转循环影响 | 消除 R2 |
| **P2** | `ap_qload.c:301` 检查 `AsicSetChBusyStat` 返回值，至少打印芯片未实现的调试信息 | 提高可观测性 |
| **P2** | `ap_qload.c:215` 检查 `wlan_operate_set_ht_bw` 返回值 | 提高健壮性 |
| **P3** | 考虑使用 per-CPU 累积计数器（`QloadChanUtilTotal`、`QloadBusyCountPri` 等），在读取时求和，彻底消除累加阶段竞争 | 长期优化 |

---

## 七、引用文件索引（v23 更新）

| 文件（相对 `package/mtk/drivers/mt_wifi7/src/mt_wifi/`） | 关键行 | 说明 |
|-----------|--------|------|
| `ap/ap_qload.c` | L31-L1054 | 完整文件（`AP_QLOAD_SUPPORT` 保护） |
| `ap/ap_qload.c` | L70 | `QBSS_LOAD_ALRAM_BUSY_TIME_THRESHOLD = 0` |
| `ap/ap_qload.c` | L114-230 | `QBSS_LoadAlarm` 函数体 |
| `ap/ap_qload.c` | L129 | `pQloadCtrl->QloadAlarmNumber++` 非原子递增 |
| `ap/ap_qload.c` | L151-212 | **MacTab 遍历无锁 + mac_entry_delete（P0）** |
| `ap/ap_qload.c` | L186 | `/*NdisReleaseSpinLock(&pAd->MacTabLock); */` 注释线索 |
| `ap/ap_qload.c` | L199 | `MiniportMMRequest` 调用（未检查） |
| `ap/ap_qload.c` | L227 | `RTEnqueueInternalCmd` 调用（未检查） |
| `ap/ap_qload.c` | L260-317 | `QBSS_LoadInit` 函数体 |
| `ap/ap_qload.c` | L301 | `AsicSetChBusyStat` 调用（未检查） |
| `ap/ap_qload.c` | L451-455 | `QBSS_LoadIsAlarmIssued` 读-改-写非原子 |
| `ap/ap_qload.c` | L646-881 | `QBSS_LoadUpdate` 函数体（全竞态中心） |
| `ap/ap_qload.c` | L688-689 | `FlgQloadAlarmIsSuspended` 检查 |
| `ap/ap_qload.c` | L747, L780 | `QloadBusyCountPri[BusyTimeId]++` |
| `ap/ap_qload.c` | L794-832 | 统计累积字段复合非原子操作（P0） |
| `ap/ap_qload.c` | L834-879 | 告警触发逻辑 |
| `ap/ap_qload.c` | L1017-1048 | `Set_*_Proc`（iwpriv proc 接口） |
| `common/cmm_cmd.c` | L135-202 | `RTEnqueueInternalCmd` 定义 |
| `common/cmm_cmd.c` | L513-544 | `ChannelRescanHdlr` 定义（含 `QBSS_LoadAlarmResume`） |
| `common/cmm_cmd.c` | L533 | `auto_ch_score_flag` 控制信道切换 |
| `common/cmm_data.c` | L947-1033 | `MiniportMMRequest` 定义 |
| `common/cmm_data.c` | L961-963 | `WF_RESET_IN_PROGRESS` 伪成功路径 |
| `hw_ctrl/cmm_asic.c` | L500-511 | `AsicSetChBusyStat` 定义 |
| `hw_ctrl/hdev_ctrl.c` | L24-43 | `hdev_ctrl_init` 整块清零 |
| `chip/mt7992/mt7992.c` | L13348-13465 | `mt7992_archOp_init`（无 `archSetChBusyStat`） |
| `include/rtmp_comm.h` | L59 | `AP_QLOAD_SUPPORT` 硬编码定义 |
| `include/rtmp.h` | L5426 | `QLOAD_CTRL` 结构体定义 |
| `include/rtmp.h` | L5449, L5453 | `QLOAD_FUNC_BUSY_TIME_STATS/ALARM` 硬编码定义 |
| `include/hw_ctrl/hdev/hdev_basic.h` | L164-169 | `arch_ops` 嵌入 `hdev_ctrl` 结构体 |
| `config_ap.mk` | L359-363 | `CONFIG_HOTSPOT_R2` Kconfig 链路 |

### 分析报告索引

| 报告文件 | 说明 |
|---------|------|
| `追溯库/ap_qload-并发分析.md` | 全量并发安全性分析（本报告 §4 的依据） |
| `追溯库/ap_qload-RTEnqueueInternalCmd验证.md` | R1 异常链全验证 |
| `追溯库/ap_qload-MiniportMMRequest验证.md` | R3 异常链全验证 |
| `追溯库/ap_qload-条件编译分析.md` | 编译期符号状态（本报告 §3 的依据） |
| `穿行测试-AsicSetChBusyStat-完整验证记录.md` | R4 五层验证 |
| `v11-验证-ap_qload-21版.md` | 外部函数调用表验证 |
