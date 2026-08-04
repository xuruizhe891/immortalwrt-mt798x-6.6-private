# 追溯分析：QBSS_LoadAlarm → RTEnqueueInternalCmd(CMDTHREAD_CHAN_RESCAN)

> 分析日期：2026-07-13
>
> 文件路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/`
>
> 目标：验证 `ap_qload.c:227` 处 `RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, &i, sizeof(UCHAR))` 调用链的完整路径及未检查返回值的后果。

---

## 目录

1. [调用点确认：QBSS_LoadAlarm 中触发条件](#1-调用点确认)
2. [RTEnqueueInternalCmd 定义及返回条件](#2-rtEnqueueinternalcmd-定义)
3. [未检查返回值的后果](#3-未检查返回值的后果)
4. [CMDTHREAD_CHAN_RESCAN 处理路径](#4-cmdthread_chan_rescan-处理路径)
5. [该命令对告警恢复的必要性](#5-该命令对告警恢复的必要性)
6. [全景流程图](#6-全景流程图)
7. [结论](#7-结论)
8. [源文件与行号索引](#8-源文件与行号索引)

---

## 1. 调用点确认

### 1.1 调用链入口：`QBSS_LoadUpdate` → `QBSS_LoadAlarm`

`QBSS_LoadAlarm` 不是直接调用的，它由定时路径触发。

**调用链**：

```
update_ap_qload_to_bcn()                          [ap_qload.c:597]
  └─ QBSS_LoadUpdate(pAd, UpTime)                  [ap_qload.c:606]
       └─ QLOAD_FUNC_BUSY_TIME_ALARM 块内          [ap_qload.c:834-879]
            ├─ 条件：FlgQloadAlarmIsSuspended == FALSE
            ├─ 条件：QloadAlarmBusyTimeThreshold > 0
            ├─ 条件：FlgIsBusyOverThreshold == TRUE 持续超过 num 阈值
            │    （即：连续 busy 周期数 >= QloadAlarmBusyNumThreshold，默认 10）
            └─ QBSS_LoadAlarm(pAd)                  [ap_qload.c:872-873]
```

`update_ap_qload_to_bcn()` 由 MLME 定时器每 1 秒调用一次（通过 `OneSecPeriodicRound`）。

### 1.2 `QBSS_LoadAlarm` 函数流程

文件：`ap_qload.c:114-230`

```c
static VOID QBSS_LoadAlarm(IN RTMP_ADAPTER *pAd)
{
    // 1. 立即挂起告警（阻止后续 QBSS_LoadUpdate 再次触发）
    QBSS_LoadAlarmSuspend(pAd);                     // line 128
    pQloadCtrl->QloadAlarmNumber++;

    // 2. 遍历所有 BSS
    for (i = 0; i < pAd->ApCfg.BssidNum && i < MAX_BEACON_NUM; i++) {
        wdev = &pAd->ApCfg.MBSSID[i].wdev;
        op_ext_cha = wlan_operate_get_ext_cha(wdev);
        op_ht_bw = wlan_operate_get_ht_bw(wdev);

        if ((op_ext_cha != 0) &&                    // 有扩展信道（40MHz）
            (op_ht_bw != HT_BW_20) &&               // 带宽 > 20MHz
            (wlan_config_get_ch_band(wdev) == CMD_CH_BAND_24G)) {  // 2.4GHz 频段
            // → 执行 40→20MHz 带宽压缩
            //   - 踢掉不支持 2040Coexistence 的 STA
            //   - wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE)
            //   - pQloadCtrl->FlgQloadAlarm = TRUE
            //   - QBSS_LoadAlarmResume(pAd)    ← 恢复告警
        } else {                                     // line 219
            // 条件不满足（已 20MHz || 不在 2.4GHz）
            // → 尝试切换信道
            RTEnqueueInternalCmd(pAd,                // line 227
                CMDTHREAD_CHAN_RESCAN,
                (VOID *)&i, sizeof(UCHAR));
            // 注意：此处未调用 QBSS_LoadAlarmResume！
        }
    }
}
```

### 1.3 触发 `else` 分支（信道切换路径）的条件

`RTEnqueueInternalCmd` 在 `else` 分支调用，即以下**任一**条件为真：

| 条件 | 含义 | 典型场景 |
|------|------|---------|
| `op_ext_cha == 0` | 无扩展信道 | 已在 20MHz 带宽 |
| `op_ht_bw == HT_BW_20` | 带宽已是 20MHz | 已在 20MHz 带宽 |
| `wlan_config_get_ch_band(wdev) != CMD_CH_BAND_24G` | 不在 2.4GHz 频段 | 5GHz 或 6GHz 频段 |

**关键洞察**：`if` 分支（带宽压缩）和 `else` 分支（信道切换）是互斥的——当设备已经在 20MHz 带宽或处于非 2.4GHz 频段时，走信道切换路径。

### 1.4 参数说明

- `CMDTHREAD_CHAN_RESCAN`：命令 ID，枚举值定义在 `cmm_cmd.h:84`
- `(VOID *)&i`：传递当前 BSS 索引（`i` 是 for 循环计数器），类型 `UCHAR`
- `sizeof(UCHAR)`：数据长度 1 字节

**注意**：`i` 在 for 循环结束时可能已递增。`else` 分支执行时 `i` 是当前 BSSID 索引值。由于这是一个异步命令，命令处理程序执行时 `i` 的值是**入队时**的值，不会被后续循环修改覆盖——因为 `RTEnqueueInternalCmd` 内部会 `NdisMoveMemory` 拷贝数据到 `cmdqelmt->buffer`。

---

## 2. RTEnqueueInternalCmd 定义

### 2.1 函数签名

文件：`cmm_cmd.c:135-202`

```c
NDIS_STATUS RTEnqueueInternalCmd(
    IN PRTMP_ADAPTER    pAd,
    IN NDIS_OID         Oid,           // 实际是 UINT
    IN PVOID            pInformationBuffer,
    IN UINT32           InformationBufferLength)
```

### 2.2 返回非 `NDIS_STATUS_SUCCESS` 的条件

函数有 3 个明确的失败返回路径：

#### 路径 A：`NDIS_STATUS_FAILURE` — 网卡不存在

```c
// cmm_cmd.c:145-148
if (RTMP_TEST_FLAG(pAd, fRTMP_ADAPTER_NIC_NOT_EXIST)) {
    return NDIS_STATUS_FAILURE;
}
```

- `fRTMP_ADAPTER_NIC_NOT_EXIST` 标志位定义为 `0x00000100`（`rtmp_def.h:247`）
- 设置时机：设备热移除、驱动卸载、PCIe 断开等场景

#### 路径 B：`NDIS_STATUS_RESOURCES` — 命令队列元素分配失败

```c
// cmm_cmd.c:151-154
status = os_alloc_mem(pAd, (PUCHAR *)&cmdqelmt, sizeof(CmdQElmt));
if ((status != NDIS_STATUS_SUCCESS) || (cmdqelmt == NULL))
    return NDIS_STATUS_RESOURCES;
```

- 内存不足时 `os_alloc_mem` 返回非 SUCCESS 或分配空指针
- `CmdQElmt` 结构体大小约 40-56 字节（取决于编译选项）

#### 路径 C：`NDIS_STATUS_RESOURCES` — 数据缓冲区分配失败

```c
// cmm_cmd.c:158-164
if (InformationBufferLength > 0) {
    status = os_alloc_mem(pAd, (PUCHAR *)&cmdqelmt->buffer, InformationBufferLength);
    if ((status != NDIS_STATUS_SUCCESS) || (cmdqelmt->buffer == NULL)) {
        os_free_mem(cmdqelmt);
        return NDIS_STATUS_RESOURCES;
    }
}
```

- 需要额外分配 1 字节（`sizeof(UCHAR)`）存储信道
- 分配失败时释放已分配的 `cmdqelmt`，返回 `NDIS_STATUS_RESOURCES`

#### 路径 D（隐式）：队列满或状态不允许插入

```c
// cmm_cmd.c:179-188
if ((pAd->CmdQ.size < MAX_LEN_OF_CMD_QUEUE) &&
    (pAd->CmdQ.CmdQState & RTMP_TASK_CAN_DO_INSERT)) {
    EnqueueCmd((&pAd->CmdQ), cmdqelmt);
    status = NDIS_STATUS_SUCCESS;
} else
    status = NDIS_STATUS_FAILURE;    // ← 队列满或线程不在运行态
```

- `MAX_LEN_OF_CMD_QUEUE` = 512（`cmm_cmd.h:34`）
- `RTMP_TASK_CAN_DO_INSERT` = `RTMP_TASK_STAT_INITED | RTMP_TASK_STAT_RUNNING`（`rtmp_os.h:100`）
- 当队列满（size ≥ 512）或命令线程已停止时，返回 `NDIS_STATUS_FAILURE`
- 在此路径下会释放已分配的内存

### 2.3 正常路径

成功时（路径 D 的 true 分支）：

```c
EnqueueCmd((&pAd->CmdQ), cmdqelmt);   // 链入队列尾部
status = NDIS_STATUS_SUCCESS;
// 唤醒命令线程
RTCMDUp(&pAd->cmdQTask);               // 最终调 RtmpOsCmdUp
return NDIS_STATUS_SUCCESS;
```

`RTCMDUp` 唤醒 `RTPCICmdThread`（定义在 `rt_rbus_pci_drv.c:28`），使其从等待中恢复，执行 `CMDHandler(pAd)` 进行命令出队分发。

---

## 3. 未检查返回值的后果

### 3.1 代码上下文

```c
// ap_qload.c:227
RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, (VOID *)&i, sizeof(UCHAR));
```

返回值 `NDIS_STATUS` 被完全丢弃。调用者是 `VOID` 函数，无法向上传导错误。

### 3.2 失败时的连锁后果

当 `RTEnqueueInternalCmd` 返回非 `NDIS_STATUS_SUCCESS` 时：

```
QBSS_LoadAlarm 内部状态变化：
  1. QBSS_LoadAlarmSuspend(pAd)         → FlgQloadAlarmIsSuspended = TRUE
  2. RTEnqueueInternalCmd 失败          → CMDTHREAD_CHAN_RESCAN 未入队
  3. QBSS_LoadAlarmResume 未调用        → FlgQloadAlarmIsSuspended 保持 TRUE
  4. 函数返回

后续 QBSS_LoadUpdate 行为：
  → 检查 FlgQloadAlarmIsSuspended == TRUE
  → return;  ← 整条更新路径被跳过（ap_qload.c:688-689）

结果：
  - 信道切换命令永远不会执行
  - 告警系统永久挂起，不再监测信道忙
  - 即使信道恢复空闲，也不会触发新的告警
  - 系统停留在当前拥塞信道上
```

### 3.3 恢复条件

要使系统从该状态恢复：

1. **方案一（正常路径）**：`RTEnqueueInternalCmd` 成功 → `ChannelRescanHdlr` 执行 → 内部调用 `QBSS_LoadAlarmResume(pAd)` → 告警恢复
2. **方案二（外部干预）**：用户手动执行 `iwpriv ra0 set qloadalarmtimethres=0` 禁用告警，或重启驱动
3. **无自动恢复机制**：失败后没有重试逻辑、没有超时恢复、没有备份路径

### 3.4 严重性评估

| 维度 | 评估 |
|------|------|
| 触发概率 | 低。需要内存不足、NIC_NOT_EXIST、或队列满 512 条 |
| 影响范围 | 信道拥塞时无法切换信道，设备持续在拥塞信道运行 |
| 可恢复性 | 无自动恢复，需要外部干预 |
| 发现难度 | 极难。静默失败，无日志、无错误计数 |

虽然触发概率低（需极端条件），但一旦触发影响为**永久性信道卡死**，且无任何可观测信号告知用户/管理员。

---

## 4. CMDTHREAD_CHAN_RESCAN 处理路径

### 4.1 完整处理链路

```
[调用者] QBSS_LoadAlarm                    [ap_qload.c:227]
  │
  └─ RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, &i, 1)
       │  [cmm_cmd.c:135]
       │  1. 检查 NIC_NOT_EXIST → 失败则返回
       │  2. os_alloc_mem(cmdqelmt) → 失败则返回
       │  3. os_alloc_mem(buffer)   → 失败则返回
       │  4. 加锁，入队 EnqueueCmd
       │  5. RTCMDUp(&pAd->cmdQTask)  ← 唤醒命令线程
       │  6. 返回 NDIS_STATUS_SUCCESS
       │
       ▼
[RTPCICmdThread]                            [rt_rbus_pci_drv.c:28-61]
  │  内核线程，等待 RTCMDUp 信号
  │
  └─ while (CmdQState == RTMP_TASK_STAT_RUNNING)
       ├─ RtmpOSTaskWait(pAd, pTask, &status)  ← 等待信号
       ├─ if (!pAd->PM_FlgSuspend)
       │    └─ CMDHandler(pAd)                  [cmm_cmd.c:809]
       │
       ▼
[CMDHandler]                                [cmm_cmd.c:809-871]
  │  命令分发器
  │
  └─ while (cmdq_size > 0)
       ├─ 检查 NIC_NOT_EXIST / HALT_IN_PROGRESS → break
       ├─ RTThreadDequeueCmd(&pAd->CmdQ, &cmdqelmt)
       ├─ Handler = ValidCMD(cmdqelmt)           ← 查表
       │    └─ CMDHdlrTable 查找                 [cmm_cmd.c:689-779]
       │         CMDTHREAD_CHAN_RESCAN → ChannelRescanHdlr
       ├─ ntStatus = Handler(pAd, cmdqelmt)
       └─ os_free_mem(cmdqelmt)
            │
            ▼
[ChannelRescanHdlr]                         [cmm_cmd.c:513-544]
      命令处理函数
```

### 4.2 `CommandRescanHdlr` 完整逻辑

```c
static NTSTATUS ChannelRescanHdlr(IN PRTMP_ADAPTER pAd, IN PCmdQElmt CMDQelmt)
{
    UCHAR Channel;
    struct wifi_dev *wdev;
    AUTO_CH_CTRL *pAutoChCtrl;
    UCHAR apidx;
    BSS_STRUCT *pMbss;

    // 1. 提取 BSS 索引
    NdisMoveMemory(&apidx, CMDQelmt->buffer, sizeof(UCHAR));   // line 522
    pMbss = &pAd->ApCfg.MBSSID[apidx];
    wdev = &pMbss->wdev;

    // 2. 空指针检查
    if (wdev == NULL) {
        return NDIS_STATUS_FAILURE;     // line 528
    }

    // 3. 自动选择新信道
    pAutoChCtrl = HcGetAutoChCtrl(pAd);
    Channel = APAutoSelectChannel(pAd, wdev, TRUE,               // line 531
               pAutoChCtrl->pChannelInfo->IsABand);

    // 4. 切换到新信道（仅在 auto_ch_score_flag 关闭时）
    if (!pAd->ApCfg.auto_ch_score_flag) {                         // line 533
        wdev->channel = Channel;
        APStop(pAd, pMbss, AP_BSS_OPER_BY_RF);                  // line 537
        APStartUp(pAd, pMbss, AP_BSS_OPER_BY_RF);               // line 538
    }
    // 注：auto_ch_score_flag 开启时，信道切换被跳过！
    // 这意味着即使命令正常执行，也可能不做实际信道切换

    // 5. 恢复告警（关键）
#ifdef AP_QLOAD_SUPPORT
    QBSS_LoadAlarmResume(pAd);                                    // line 541
#endif

    return NDIS_STATUS_SUCCESS;
}
```

### 4.3 命令分发表

`CMDHdlrTable` 是全局静态数组（`cmm_cmd.c:689`），由 `ValidCMD` 函数通过线性查找匹配。

关键条目：

```c
static MT_CMD_TABL_T CMDHdlrTable[] = {
    ...
    {CMDTHREAD_CHAN_RESCAN, ChannelRescanHdlr},  // line 699
    ...
    {CMDTHREAD_END_CMD_ID, NULL}                  // line 778
};
```

`ValidCMD` 检查边界并线性扫描，未找到时打印错误日志但返回 NULL，`CMDHandler` 跳过执行。

---

## 5. 该命令对告警恢复的必要性

### 5.1 `QBSS_LoadAlarmResume` 调用分析

在 `QBSS_LoadAlarm` 函数中，`QBSS_LoadAlarmResume` 只在 `if` 分支（带宽压缩）中调用，`else` 分支（信道切换）**不调用**：

| 路径 | `QBSS_LoadAlarmSuspend` | `QBSS_LoadAlarmResume` | 恢复机制 |
|------|------------------------|------------------------|---------|
| `if` 分支（40→20MHz） | 第 128 行调用 | 第 218 行调用 | 函数内同步恢复 |
| `else` 分支（信道切换） | 第 128 行调用 | **不调用** | 依赖 ChannelRescanHdlr 第 541 行异步恢复 |

这意味着：**在 `else` 分支中，`RTEnqueueInternalCmd` 是唯一能让告警系统恢复的路径。**

### 5.2 如果命令不执行（失败或被跳过）

如果 `RTEnqueueInternalCmd` 失败，或成功后 `ChannelRescanHdlr` 中 `auto_ch_score_flag` 导致 `APStop/APStartUp` 被跳过（`auto_ch_score_flag` 为 true）：

- `QBSS_LoadAlarmResume` 被调用（第 541 行）→ 告警恢复 → 正常
- 但信道未切换 → 设备仍在拥塞信道上运行 → 下次告警可能再次触发 → 陷入循环

如果 `RTEnqueueInternalCmd` 失败（命令未入队）：

- `QBSS_LoadAlarmResume` 永不调用
- `FlgQloadAlarmIsSuspended` 永久为 `TRUE`
- `QBSS_LoadUpdate` 在第 688-689 行直接 `return`
- 告警系统永久停止工作

### 5.3 第二个未检查的隐患：`auto_ch_score_flag`

```c
// cmm_cmd.c:533
if (!pAd->ApCfg.auto_ch_score_flag) {
    wdev->channel = Channel;
    APStop(pAd, pMbss, AP_BSS_OPER_BY_RF);
    APStartUp(pAd, pMbss, AP_BSS_OPER_BY_RF);
}
```

当 `auto_ch_score_flag` 为 `TRUE` 时，信道切换被完全跳过。此时虽然告警恢复了（`QBSS_LoadAlarmResume` 执行），但信道的拥塞状态没有改变——导致：

```
告警 → QBSS_LoadAlarm → 入队 → ChannelRescanHdlr → 恢复告警（FlgQloadAlarmIsSuspended = FALSE）
                                                      但信道未切换
                                                     ↓
下次 QBSS_LoadUpdate → busy 仍超阈值 → 再次 QBSS_LoadAlarm → 再次入队 ...
                                                      → 无限循环
```

这形成了一个**空转循环**：告警→入队→恢复→立即再次告警，不断消耗命令队列资源和 CPU，但不做任何实际信道变更。

---

## 6. 全景流程图

```
┌─────────────────────────────────────────────────────────────────────┐
│                     空闲时：QBSS_LoadUpdate                          │
│                     (每1秒由定时器触发)                               │
│                                                                     │
│  1. FlgQloadAlarmIsSuspended == TRUE? → return                     │
│  2. BusyTime >= QloadBusyTimeThreshold?  → 计数器++                 │
│  3. 连续计数 >= 10?  → FlgIsAlarmNeeded = TRUE                      │
│                                                                     │
│  当 FlgIsAlarmNeeded:                                                │
└───────────────────────────────┬─────────────────────────────────────┘
                                ▼
┌─────────────────────────────────────────────────────────────────────┐
│                     QBSS_LoadAlarm(pAd)                             │
│                                                                     │
│  [128] QBSS_LoadAlarmSuspend(pAd)    → FlgQloadAlarmIsSuspended=TRUE│
│  [137] for (i=0; i<BssidNum; i++)                                   │
│                                                                     │
│  条件判断：                                                          │
│  ┌──────────────────────────────────────────────────────────────────┐│
│  │ IF:  op_ext_cha!=0 && HT_BW!=20 && 2.4GHz                       ││
│  │     → 带宽压缩 40→20MHz, 踢不支持2040Coex的STA                   ││
│  │     → QBSS_LoadAlarmResume(pAd) [218]  ← 同步恢复               ││
│  │                                                                  ││
│  │ ELSE: 已在20MHz 或 非2.4GHz                                      ││
│  │     → RTEnqueueInternalCmd(CMDTHREAD_CHAN_RESCAN) [227]          ││
│  │       ├─ 成功: 命令入队, 线程唤醒                                 ││
│  │       └─ 失败: [警告] 永久挂起 (见第3节)                             ││
│  └──────────────────────────────────────────────────────────────────┘│
└───────────────────────────────┬─────────────────────────────────────┘
                                ▼
┌─────────────────────────────────────────────────────────────────────┐
│                    RTPCICmdThread 内核线程                            │
│                                                                     │
│  while (RUNNING) {                                                  │
│      RtmpOSTaskWait();  ← 等待 RTCMDUp 信号                         │
│      CMDHandler(pAd);                                               │
│  }                                                                  │
└───────────────────────────────┬─────────────────────────────────────┘
                                ▼
┌─────────────────────────────────────────────────────────────────────┐
│                    CMDHandler 命令分发器                              │
│                                                                     │
│  while (cmdq_size > 0) {                                            │
│      RTThreadDequeueCmd(&pAd->CmdQ, &cmdqelmt);                     │
│      Handler = ValidCMD(cmdqelmt);  ← 查 CMDHdlrTable               │
│      ntStatus = Handler(pAd, cmdqelmt);                             │
│      os_free_mem(cmdqelmt);                                         │
│  }                                                                  │
└───────────────────────────────┬─────────────────────────────────────┘
                                ▼
┌─────────────────────────────────────────────────────────────────────┐
│                    ChannelRescanHdlr                                 │
│                                                                     │
│  [522] apidx = CMDQelmt->buffer (1字节)                             │
│  [524] wdev = &pAd->ApCfg.MBSSID[apidx].wdev                        │
│  [531] Channel = APAutoSelectChannel()                              │
│                                                                     │
│  [533] if (!auto_ch_score_flag) {  ← 注意条件取反                   │
│            wdev->channel = Channel;                                 │
│            APStop(pAd, pMbss, AP_BSS_OPER_BY_RF);                   │
│            APStartUp(pAd, pMbss, AP_BSS_OPER_BY_RF);                │
│        }                                                            │
│                                                                     │
│  [541] QBSS_LoadAlarmResume(pAd) ← 恢复告警（FlgQloadAlarmIsSuspended=FALSE）
│                                                                     │
│  return NDIS_STATUS_SUCCESS;                                        │
└─────────────────────────────────────────────────────────────────────┘
```

---

## 7. 结论

### 7.1 链上关键事实

| 编号 | 事实 | 源文件:行号 |
|------|------|------------|
| 1 | `RTEnqueueInternalCmd` 有 4 个失败路径：NIC_NOT_EXIST、内存分配 ×2、队列满/线程停止 | `cmm_cmd.c:145,153,163,188` |
| 2 | `QBSS_LoadAlarm` 在 `else` 分支不调用 `QBSS_LoadAlarmResume` | `ap_qload.c:227` |
| 3 | `ChannelRescanHdlr` 是 `else` 分支唯一恢复告警的路径 | `cmm_cmd.c:541` |
| 4 | `ChannelRescanHdlr` 受 `auto_ch_score_flag` 控制，可能跳过实际信道切换 | `cmm_cmd.c:533` |
| 5 | `auto_ch_score_flag` 为 true 时形成空转循环（告警→恢复→再告警） | `cmm_cmd.c:533-539` |

### 7.2 风险评估

**风险 1：命令入队失败 → 告警系统永久挂起**
- 触发条件：内存极度不足、NIC 已被移除、命令队列满 512
- 影响：信道拥塞时无法切换，设备持续在拥塞信道运行，且告警不再触发
- 可观测性：无日志、无错误计数、无用户态通知
- 恢复：需外部干预（重启驱动或手动禁用告警）

**风险 2：`auto_ch_score_flag` 开启 → 空转循环**
- 触发条件：`auto_ch_score_flag = TRUE`（默认值取决于构建配置）
- 影响：命令队列周期性被 CMDTHREAD_CHAN_RESCAN 填充，消耗队列深度和 CPU
- 恢复：`QBSS_LoadAlarmResume` 调用后，再次触发告警又入队新命令，形成无限循环

### 7.3 改进建议

1. **检查返回值**：在 `ap_qload.c:227` 处检查 `RTEnqueueInternalCmd` 返回值，失败时至少打印错误日志
2. **失败重试**：在 `QBSS_LoadAlarm` 的 `else` 分支中，若入队失败应调用 `QBSS_LoadAlarmResume` 避免永久挂起（即：宁可恢复告警、允许重复触发，也不让系统永久静默）
3. **`auto_ch_score_flag` 路径确认**：确认当前构建的默认值，若开启则需要评估空转循环的实际影响

---

## 8. 源文件与行号索引

| 文件（相对 `package/mtk/drivers/mt_wifi7/src/mt_wifi/`） | 关键行 | 说明 |
|-----------|--------|------|
| `ap/ap_qload.c` | 114-230 | `QBSS_LoadAlarm` 函数定义 |
| `ap/ap_qload.c` | 128 | `QBSS_LoadAlarmSuspend` 调用 |
| `ap/ap_qload.c` | 142-144 | 分支条件判断 |
| `ap/ap_qload.c` | 218 | `if` 分支中 `QBSS_LoadAlarmResume` 调用 |
| `ap/ap_qload.c` | 227 | `RTEnqueueInternalCmd` 调用（未检查返回值） |
| `ap/ap_qload.c` | 646-881 | `QBSS_LoadUpdate` 完整定义 |
| `ap/ap_qload.c` | 688-689 | `FlgQloadAlarmIsSuspended` 检查 → 提前 return |
| `ap/ap_qload.c` | 834-879 | 告警触发逻辑块 |
| `common/cmm_cmd.c` | 135-202 | `RTEnqueueInternalCmd` 定义 |
| `common/cmm_cmd.c` | 145-148 | 返回 `NDIS_STATUS_FAILURE`（NIC_NOT_EXIST） |
| `common/cmm_cmd.c` | 151-154 | 返回 `NDIS_STATUS_RESOURCES`（cmdqelmt 分配） |
| `common/cmm_cmd.c` | 158-164 | 返回 `NDIS_STATUS_RESOURCES`（buffer 分配） |
| `common/cmm_cmd.c` | 179-188 | 返回 `NDIS_STATUS_FAILURE`（队列满/线程停） |
| `common/cmm_cmd.c` | 198 | `RTCMDUp` 唤醒命令线程 |
| `common/cmm_cmd.c` | 513-544 | `ChannelRescanHdlr` 定义 |
| `common/cmm_cmd.c` | 531 | `APAutoSelectChannel` 选择新信道 |
| `common/cmm_cmd.c` | 533-539 | `auto_ch_score_flag` 控制信道切换 |
| `common/cmm_cmd.c` | 540-542 | `QBSS_LoadAlarmResume` 恢复告警 |
| `common/cmm_cmd.c` | 689-779 | `CMDHdlrTable` 命令分发表 |
| `common/cmm_cmd.c` | 699 | `CMDTHREAD_CHAN_RESCAN → ChannelRescanHdlr` 映射 |
| `common/cmm_cmd.c` | 781-806 | `ValidCMD` 查找函数 |
| `common/cmm_cmd.c` | 809-871 | `CMDHandler` 命令分发器 |
| `common/cmm_cmd.c` | 910-971 | `RtmpMgmtTaskInit` 创建命令线程 |
| `include/cmm_cmd.h` | 77-165 | CMDTHREAD 枚举值定义 |
| `include/cmm_cmd.h` | 84 | `CMDTHREAD_CHAN_RESCAN` 枚举值 |
| `include/cmm_cmd.h` | 34 | `MAX_LEN_OF_CMD_QUEUE = 512` |
| `include/rtmp_def.h` | 245 | `fRTMP_ADAPTER_HALT_IN_PROGRESS = 0x40` |
| `include/rtmp_def.h` | 247 | `fRTMP_ADAPTER_NIC_NOT_EXIST = 0x100` |
| `include/rtmp_os.h` | 100 | `RTMP_TASK_CAN_DO_INSERT` 定义 |
| `os/linux/rt_rbus_pci_drv.c` | 28-61 | `RTPCICmdThread` 线程主循环 |
| `os/linux/rt_rbus_pci_drv.c` | 60 | `CMDHandler(pAd)` 调用点 |
| `hw_ctrl/hdev_ctrl.c` | 2445-2461 | `hif_cmd_thread` 代理函数 |
| `hw_ctrl/hwifi_main.c` | 2071 | `ops->cmd_thread = RTPCICmdThread` 注册 |
