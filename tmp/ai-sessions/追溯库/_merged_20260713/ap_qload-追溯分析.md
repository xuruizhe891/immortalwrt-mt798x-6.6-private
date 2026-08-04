# ap_qload.c 追溯分析

> **版本**: v17 | **日期**: 2026-07-13 | **文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
> **文档别名路径**: `ap/ap_qload.c` (1055 行)

---

## 一、文件概要

QBSS 负载管理模块，提供信道利用率统计、QBSS Load IE 构建、信道繁忙告警三大功能。

**编译保护**: 整个文件包裹在 `#ifdef AP_QLOAD_SUPPORT` 内。

**条件编译块**:
- `QLOAD_FUNC_BUSY_TIME_ALARM`: 告警功能（默认 `QBSS_LOAD_ALRAM_BUSY_TIME_THRESHOLD=0`，即 disable）
- `QLOAD_FUNC_BUSY_TIME_STATS`: 繁忙时间统计直方图
- `DOT11_N_SUPPORT` / `DOT11N_DRAFT3`: 40MHz→20MHz 降级逻辑
- `SW_CONNECT_SUPPORT`: 软件 STA 连接
- `CONFIG_HOTSPOT_R2`: Hotspot R2 测试模式
- `OCE_SUPPORT`: OCE 优化连接体验
- `MAP_R2`: MAP R2 协议

---

## 二、函数清单

### 2.1 公有接口（内部调用由本文文件调用，外部调用由其他文件调用）

| # | 函数 | 行号 | 可见性 | 外部调用者 |
|---|------|------|--------|-----------|
| 1 | `QBSS_LoadInit` | 278 | 全局 | `APOneShotSettingInitialize()` (ap.c) — 模块初始化 |
| 2 | `QBSS_LoadAlarmReset` | 341 | 全局 | `Set_QloadAlarmTimeThreshold_Proc` (本文文件) + 外部 ? |
| 3 | `QBSS_LoadAlarmResume` | 370 | 全局 | `ChannelRescanHdlr` (cmm_cmd.c:541) |
| 4 | `QBSS_LoadBusyTimeGet` | 420 | 全局 | ? |
| 5 | `QBSS_LoadIsAlarmIssued` | 448 | 全局 | ? |
| 6 | `QBSS_LoadIsBusyTimeAccepted` | 478 | 全局 | ? |
| 7 | `MakeQBSSLoadIe` | 495 | 全局 | Beacon 构建流程 |
| 8 | `QBSS_LoadElementAppend` | 570 | 全局 (非static) | `MakeQBSSLoadIe` (本文文件) |
| 9 | `QBSS_LoadElementAppend_HSTEST` | 521 | 全局 | `MakeQBSSLoadIe` (本文文件) — HS2.0 测试模式 |
| 10 | `update_ap_qload_to_bcn` | 597 | 全局 | 每秒周期任务 (ap_mlme.c) |
| 11 | `QBSS_LoadUpdate` | 646 | 全局 | `update_ap_qload_to_bcn` (本文文件) |
| 12 | `QBSS_LoadStatusClear` | 898 | 全局 | `Set_QloadClr_Proc` (本文文件) |
| 13 | `Show_QoSLoad_Proc` | 934 | 全局 | iwpriv show handler |
| 14 | `Set_QloadClr_Proc` | 985 | 全局 | iwpriv set handler |
| 15 | `Set_QloadAlarmTimeThreshold_Proc` | 1015 | 全局 | iwpriv set handler |
| 16 | `Set_QloadAlarmNumThreshold_Proc` | 1043 | 全局 | iwpriv set handler |

### 2.2 内部静态函数

| # | 函数 | 行号 | 由谁调用 |
|---|------|------|---------|
| 1 | `QBSS_LoadAlarmSuspend` | 77 | `QBSS_LoadAlarm` (本文文件) |
| 2 | `QBSS_LoadAlarm` | 114 | `QBSS_LoadUpdate` (本文文件) — 仅在 `QLOAD_FUNC_BUSY_TIME_ALARM` 下 |
| 3 | `QBSS_LoadAlarmBusyTimeThresholdReset` | 249 | `QBSS_LoadAlarmReset` / `QBSS_LoadUpdate` (本文文件) |

---

## 三、外部调用全表

所有跨文件的外部函数调用，按被调用函数分组。

### 类别 A：硬件控制层 (hw_ctrl/)

| 外部函数 | 在 ap_qload.c 中的调用点 | 传入参数 | 所在文件 |
|----------|--------------------------|---------|---------|
| `HcGetQloadCtrl(pAd)` | QBSS_LoadInit:290, QBSS_LoadAlarm:117, QBSS_LoadAlarmReset:346, QBSS_LoadAlarmBusyTimeThresholdReset:253, QBSS_LoadAlarmResume:374, QBSS_LoadAlarmSuspend:399, QBSS_LoadBusyTimeGet:423, QBSS_LoadIsAlarmIssued:452, QBSS_LoadIsBusyTimeAccepted:483, QBSS_LoadUpdate:662, QBSS_LoadElementAppend_HSTEST:528, Show_QoSLoad_Proc:939, Set_QloadAlarmTimeThreshold_Proc:1018 | pAd | `hw_ctrl/hdev_ctrl.c:1274` |
| `HcGetQloadCtrlByRf(pAd, rfic)` | QBSS_LoadInit:290 | pAd, rfic | `hw_ctrl/hdev_ctrl.c:1239` |
| `hc_get_qload_by_wdev(wdev)` | MakeQBSSLoadIe:506, QBSS_LoadStatusClear:900 | wdev | `hw_ctrl/hdev_ctrl.c:1253` |
| `AsicSetChBusyStat(pAd, enable)` | QBSS_LoadInit:301 | pAd, FlgQloadEnable | `hw_ctrl/cmm_asic.c:500` → arch_ops dispatch |
| `hc_radio_query_by_wdev(wdev, &oper)` | QBSS_LoadUpdate:716 | wdev, oper | `hw_ctrl/` (arch-dependent) |
| `HcGetAutoChCtrl(pAd)` | QBSS_LoadUpdate:668 | pAd | `hw_ctrl/hdev_ctrl.c:1286` |
| `IS_RRM_ENABLE(wdev)` | QBSS_LoadInit:287 | wdev | hw_ctrl macro |
| `wmode_2_rfic(PhyMode)` | QBSS_LoadInit:290 | PhyMode | hw_ctrl helper |

### 类别 B：WiFi 设备操作 (wdev_ops)

| 外部函数 | 在 ap_qload.c 中的调用点 | 所在文件 |
|----------|--------------------------|---------|
| `wlan_operate_get_ext_cha(wdev)` | QBSS_LoadAlarm:139 | `protocol/` |
| `wlan_operate_get_ht_bw(wdev)` | QBSS_LoadAlarm:140 | `protocol/` |
| `wlan_config_get_ch_band(wdev)` | QBSS_LoadAlarm:144 | `protocol/` |
| `wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE)` | QBSS_LoadAlarm:215 | `protocol/` |
| `IS_OCE_ENABLE(wdev)` | QBSS_LoadUpdate:806 | feature/oce macro |

### 类别 C：MAC 表操作

| 外部函数 | 在 ap_qload.c 中的调用点 | 所在文件 |
|----------|--------------------------|---------|
| `entry_get(pAd, StaId)` | QBSS_LoadAlarm:153 | `common/mgmt/mgmt_entrytb.c` |
| `IS_ENTRY_CLIENT(pEntry)` | QBSS_LoadAlarm:156 | macro on entry flags |
| `VALID_UCAST_ENTRY_WCID(pAd, StaId)` | QBSS_LoadAlarm:152 | macro |
| `mac_entry_delete(pAd, pEntry, TRUE)` | QBSS_LoadAlarm:209 | `common/mgmt/mgmt_entrytb.c:2393` |

### 类别 D：MLME / 管理帧

| 外部函数 | 在 ap_qload.c 中的调用点 | 所在文件 |
|----------|--------------------------|---------|
| `MlmeAllocateMemory(pAd, &pOutBuffer)` | QBSS_LoadAlarm:180 | `include/os/rt_linux.h:518` → `os_alloc_mem()` |
| `MgtMacHeaderInit(pAd, &DeAuthHdr, ...)` | QBSS_LoadAlarm:191 | `common/` |
| `MakeOutgoingFrame(pOutBuffer, &FrameLen, ...)` | QBSS_LoadAlarm:195 | `common/` |
| `MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL)` | QBSS_LoadAlarm:199 | `common/cmm_data.c:947` |
| `MlmeFreeMemory(pOutBuffer)` | QBSS_LoadAlarm:200 | `include/os/rt_linux.h:519` → `os_free_mem()` |

### 类别 E：内部命令队列

| 外部函数 | 在 ap_qload.c 中的调用点 | 所在文件 |
|----------|--------------------------|---------|
| `RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, &i, sizeof(UCHAR))` | QBSS_LoadAlarm:227 | `common/cmm_cmd.c:135` |

### 类别 F：Beacon / 事件

| 外部函数 | 在 ap_qload.c 中的调用点 | 所在文件 |
|----------|--------------------------|---------|
| `UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG))` | `update_ap_qload_to_bcn`:615, QBSS_LoadUpdate:829 | `common/bcn.c:1556` |
| `RTMPSendWirelessEvent(pAd, IW_AGEOUT_EVENT_FLAG, addr, 0, 0)` | QBSS_LoadAlarm:172 | `common/` |

### 类别 G：MAP R2 (条件编译)

| 外部函数 | 在 ap_qload.c 中的调用点 | 所在文件 |
|----------|--------------------------|---------|
| `IS_MAP_ENABLE(pAd)` | QBSS_LoadAlarm:206 | feature/map |
| `IS_MAP_R2_ENABLE(pAd)` | QBSS_LoadAlarm:206 | feature/map |
| `wapp_handle_sta_disassoc(pAd, wcid, reason)` | QBSS_LoadAlarm:207 | feature/wapp |

### 类别 H：扫描 (条件编译)

| 外部函数 | 在 ap_qload.c 中的调用点 | 所在文件 |
|----------|--------------------------|---------|
| `scan_in_run_state(pAd, NULL)` | QBSS_LoadUpdate:722 | `common/scan.c` |

### 类别 I：OS 层

| 外部函数 | 在 ap_qload.c 中的调用点 | 所在文件 |
|----------|--------------------------|---------|
| `NdisGetSystemUpTime(&UpTime)` | `update_ap_qload_to_bcn`:605 | `os/` |
| `NdisZeroMemory(ptr, size)` | 多处 | `os/` |
| `os_str_tol(Arg, 0, 10)` | Set_QloadAlarmTimeThreshold_Proc:1020, Set_QloadAlarmNumThreshold_Proc:1048 | `os/` |
| `hc_is_sw_sta_enable(pAd)` | QBSS_LoadAlarm:131 | hw_ctrl/SW_CONNECT_SUPPORT |
| `le2cpu16(value)` | QBSS_LoadElementAppend:585,588, QBSS_LoadElementAppend_HSTEST:541,544 | endian macro |
| `MTWF_DBG(...)` | 多处 | debug macro |
| `MTWF_PRINT(...)` | Show_QoSLoad_Proc | print macro |

---

## 四、终点分类

按外部调用展开后最终抵达的终点类型：

### 4.1 终点类型统计

| 终点类别 | 涉及的外部调用 | 数量 |
|----------|---------------|------|
| **硬件寄存器操作** | `AsicSetChBusyStat`, `hw_ctrl_basic_enq`, `arch_ops->archSetChBusyStat`, `HwCtrlEnqueueCmd` → CR4/WOCPU | 4 条 |
| **内存分配** | `MlmeAllocateMemory` → `os_alloc_mem`, `RTEnqueueInternalCmd` → `os_alloc_mem` (内部2次) | 3 条 |
| **内存释放** | `MlmeFreeMemory` → `os_free_mem` | 1 条 |
| **队列入队** | `MiniportMMRequest` → `send_mlme_pkt` → `ops->send_mlme_pkt` → TX Ring, `RTEnqueueInternalCmd` → `EnqueueCmd` → cmdQTask, `HW_BEACON_UPDATE` → `HW_CTRL_BASIC_ENQ` → `HwCtrlEnqueueCmd` | 3 条 |
| **MAC 表操作** | `mac_entry_delete` → `physical_device_workq_add_job` → workqueue | 1 条 |
| **设备属性读取** | `HcGetQloadCtrl`, `hc_get_qload_by_wdev`, `hc_radio_query_by_wdev`, `entry_get`, `wlan_operate_get_*`, `scan_in_run_state` | 8 条 |
| **日志/打印** | `MTWF_DBG`, `MTWF_PRINT` | 2 条 |

### 4.2 终端硬件终点

1. **TX Ring** (MiniportMMRequest 终点): `asic_hw_tx()` 或等效硬件发送接口，写入 TxD 描述符
2. **HwCtrl 队列** (HW_BEACON_UPDATE 终点): `HwCtrlEnqueueCmd()` → CR4/WOCPU 消息队列
3. **CmdQ 工作队列** (RTEnqueueInternalCmd 终点): `cmdQTask` 内核线程处理 `ChannelRescanHdlr`
4. **workqueue** (mac_entry_delete 终点): `physical_device_workq_add_job()` → `MAIN_WORKQ_DEL_MAC_ENTRY_TAG`
5. **MIB 硬件寄存器** (AsicSetChBusyStat 终点): 通过 `arch_ops->archSetChBusyStat` 设置芯片信道忙统计使能/禁能

---

## 五、外部调用触发条件分析

### 5.1 `MiniportMMRequest` — 条件: QBSS_LoadAlarm 内的断开 STA 分支

```c
// ap_qload.c:199
MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL);
```

**触发路径**: QBSS_LoadAlarm → 条件判断链:

```
QBSS_LoadAlarm 被调用
  ├─ 前提: QLOAD_FUNC_BUSY_TIME_ALARM 编译使能
  ├─ 且 QloadAlarmBusyTimeThreshold > 0 (默认 = 0，告警 disable)
  ├─ 且 FlgQloadAlarmIsSuspended == FALSE
  ├─ 且 BusyTimeCcaNavTx >= QloadBusyTimeThreshold
  ├─ 且 QloadAlarmBusyNum >= QloadAlarmBusyNumThreshold (默认 10)
  └─ QBSS_LoadAlarm 执行
       ├─ 调用 QBSS_LoadAlarmSuspend → 抑制后续告警
       ├─ for BssIdx in 0..BssidNum:
       │    ├─ op_ext_cha != 0 && op_ht_bw != HT_BW_20 && 2.4G band
       │    │    └─ for StaId in MAC table:
       │    │         └─ IS_ENTRY_CLIENT && SST_ASSOC
       │    │              └─ !BSS2040CoexistenceMgmtSupport (不支持 2040 共存)
       │    │                   → MiniportMMRequest (发送 Deauth) ← 这里
       │    └─ else (已在 20MHz):
       │         → RTEnqueueInternalCmd(CMDTHREAD_CHAN_RESCAN)
       └─ wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE)
```

**条件精析**:
- **编译条件**: 无额外编译保护（函数本身无 `#ifdef`，但外层 `QBSS_LoadAlarm` 在 `QLOAD_FUNC_BUSY_TIME_ALARM` 下）
- **运行时条件**:
  1. `QloadAlarmBusyTimeThreshold > 0` (iwpriv 设置，默认 0=disabled)
  2. 连续 `QloadAlarmBusyNumThreshold` 次繁忙超阈值
  3. STA 在 2.4G 40MHz 模式
  4. STA 不支持 2040 共存（`BSS2040CoexistenceMgmtSupport == FALSE`）或 skip_kick==FALSE
- **触发频率**: 告警间隔至少 `QBSS_LOAD_ALARM_DURATION=100` 个 TBTT

**失败时上层怎么恢复**:

| 失败模式 | MiniportMMRequest 行为 | QBSS_LoadAlarm 恢复 |
|----------|----------------------|-------------------|
| `WF_RESET_IN_PROGRESS` | 返回 `NDIS_STATUS_SUCCESS`（静默跳过） | 继续执行（无影响） |
| `RTMPAllocateNdisPacket` 失败 | 返回 `NDIS_STATUS_FAILURE` | `continue` — 跳过当前 STA |
| `wdev_search_by_address` 失败 | 释放 pkt, 返回 `NDIS_STATUS_FAILURE` | `continue` — 跳过当前 STA |
| `TxsInsertCbEntry` 失败 | 返回 `NDIS_STATUS_FAILURE` | `continue` — 跳过当前 STA |
| `send_mlme_pkt` 失败 | 释放 pid, 返回失败 | `continue` — 跳过当前 STA |

**关键观察**: 所有失败路径上，QBSS_LoadAlarm 都执行 `continue` 而不是中断整个告警流程。单个 STA 的 Deauth 失败不会阻止对其他 STA 的 Deauth，也不会阻止后续的带宽降级操作。

---

### 5.2 `RTEnqueueInternalCmd` — 条件: 已在 20MHz 带宽

```c
// ap_qload.c:227
RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, (VOID *)&i, sizeof(UCHAR));
```

**触发路径**: 和 MiniportMMRequest 互斥分支：

```
QBSS_LoadAlarm
  ├─ for BssIdx in 0..BssidNum:
  │    ├─ op_ext_cha != 0 && op_ht_bw != HT_BW_20 && 2.4G
  │    │    → 发送 Deauth + 降带宽到 20MHz（上面那条路）
  │    └─ else (已在 20MHz 或非 2.4G)
  │         → RTEnqueueInternalCmd(CMDTHREAD_CHAN_RESCAN)  ← 这里
```

**运行时条件**:
1. 同上一节，告警触发
2. 带宽已是 20MHz（`op_ht_bw == HT_BW_20` 或 `op_ext_cha == 0`）
3. 或非 2.4G 频段

**失败时上层怎么恢复**:

`RTEnqueueInternalCmd` 内部实现 (`cmm_cmd.c:135-202`):

```c
NDIS_STATUS RTEnqueueInternalCmd(...) {
    // 1. 检查 fRTMP_ADAPTER_NIC_NOT_EXIST → 直接 FAILURE
    if (RTMP_TEST_FLAG(pAd, fRTMP_ADAPTER_NIC_NOT_EXIST))
        return NDIS_STATUS_FAILURE;

    // 2. os_alloc_mem cmdqelmt → 失败返回 NDIS_STATUS_RESOURCES
    status = os_alloc_mem(pAd, &cmdqelmt, sizeof(CmdQElmt));
    if (status != NDIS_STATUS_SUCCESS || cmdqelmt == NULL)
        return NDIS_STATUS_RESOURCES;

    // 3. os_alloc_mem cmdqelmt->buffer → 失败释放cmdqelmt返回RESOURCES
    status = os_alloc_mem(pAd, &cmdqelmt->buffer, InformationBufferLength);
    if (...失败...) { os_free_mem(cmdqelmt); return NDIS_STATUS_RESOURCES; }

    // 4. 队列满 → FAILURE, 释放buffer和cmdqelmt
    if (CmdQ.size >= MAX_LEN_OF_CMD_QUEUE || !RTMP_TASK_CAN_DO_INSERT)
        status = NDIS_STATUS_FAILURE;
    // 失败时释放内存
    if (status == NDIS_STATUS_FAILURE) {
        if (cmdqelmt->buffer) os_free_mem(cmdqelmt->buffer);
        os_free_mem(cmdqelmt);
    } else
        RTCMDUp(&pAd->cmdQTask);  // 唤醒 cmd 线程
}
```

| 失败模式 | RTEnqueueInternalCmd 返回值 | QBSS_LoadAlarm 恢复 |
|----------|---------------------------|-------------------|
| NIC_NOT_EXIST | `NDIS_STATUS_FAILURE` | 无 — 调用者不检查返回值 |
| 内存分配失败 | `NDIS_STATUS_RESOURCES` | 无 — 调用者不检查返回值 |
| 命令队列满 | `NDIS_STATUS_FAILURE` | 无 — 调用者不检查返回值 |

**关键观察**: QBSS_LoadAlarm **完全不检查 `RTEnqueueInternalCmd` 的返回值**。这意味着：
- 如果内存不足或命令队列满，告警触发的信道重扫静默丢失
- 告警已被 `QBSS_LoadAlarmSuspend` 抑制（`FlgQloadAlarmIsSuspended=TRUE`），下次 `QBSS_LoadUpdate` 不会重试
- `QloadAlarmDuration` 仍会递增，100 个 TBTT 后解除抑制，但之前的告警已被丢弃
- `ChannelRescanHdlr` 处理完成后会调用 `QBSS_LoadAlarmResume(pAd)` 恢复，但如果命令从未入队，该恢复也不会发生

**后果**: 信道重扫命令静默丢失后，告警不会重新触发，恢复路径断链。系统停留在已触发告警但未执行信道切换的状态。

---

### 5.3 `MlmeAllocateMemory` — 条件: Deauth 帧构造

```c
// ap_qload.c:180
NStatus = MlmeAllocateMemory(pAd, &pOutBuffer);
```

定义: `include/os/rt_linux.h:518`
```c
#define MlmeAllocateMemory(_pAd, _ppVA)  os_alloc_mem(_pAd, _ppVA, MAX_MGMT_PKT_LEN)
```

**触发条件**: 同 MiniportMMRequest，在 QBSS_LoadAlarm 内 Deauth 分支中，每个需断开的 STA 都会被调用。

**失败恢复**: QBSS_LoadAlarm 检查返回值 `NStatus != NDIS_STATUS_SUCCESS` → `continue` 跳过该 STA。

---

### 5.4 `MlmeFreeMemory` — 条件: Deauth 帧发送后

```c
// ap_qload.c:200
MlmeFreeMemory(pOutBuffer);
```

定义: `include/os/rt_linux.h:519`
```c
#define MlmeFreeMemory(_pVA)  os_free_mem(_pVA)
```

**触发条件**: 在 `MiniportMMRequest` 之后立即调用。不检查 MiniportMMRequest 的返回值。

**如果 MiniportMMRequest 失败**（如 wdev 不存在），在 MiniportMMRequest 内部已经做了 `RELEASE_NDIS_PACKET`，且 `pOutBuffer` 在 MiniportMMRequest 中封装到 pkt 后被传递走（NDIS_PACKET 有自己的内存管理）。这里 `MlmeFreeMemory(pOutBuffer)` 释放的是由 `MlmeAllocateMemory` 分配的原始 buffer。

**风险**: 如果 MiniportMMRequest 内部对 pOutBuffer 做了某种所有权转移（如封装到 pkt 后在发送完成时释放），这里再 `os_free_mem` 可能导致 double-free。但看代码：`MiniportMMRequest` 中 `RTMPAllocateNdisPacket` 复制了数据到 pkt（参数包含 `pData` 和 `Length`），没有取得 pOutBuffer 的所有权，因此 MlmeFreeMemory 是安全的。

---

### 5.5 `mac_entry_delete` — 条件: Deauth 帧发送后

```c
// ap_qload.c:209
mac_entry_delete(pAd, pEntry, TRUE);
```

定义: `common/mgmt/mgmt_entrytb.c:2393-2414`:

```c
VOID mac_entry_delete(struct _RTMP_ADAPTER *ad, struct _MAC_TABLE_ENTRY *entry, u8 rm_now)
{
    NdisAcquireSpinLock(ad->MacTabLock);
    if (entry->EntryDelState == ENTRY_STATE_SYNC) {
        // 已在删除中，跳过
        NdisReleaseSpinLock(ad->MacTabLock);
        return;
    }
    // 构造 buf = {wcid, Addr}
    *((UINT16 *)buf) = entry->wcid;
    memcpy(&buf[2], entry->Addr, 6);
    physical_device_workq_add_job(ad, NULL, MAIN_WORKQ_DEL_MAC_ENTRY_TAG,
                                   buf, sizeof(buf), rm_now);
    entry->EntryDelState = ENTRY_STATE_SYNC;
    NdisReleaseSpinLock(ad->MacTabLock);
}
```

**触发条件**: 在 Deauth 帧通过 `MiniportMMRequest` 发送后，立即删除 MAC 条目。

**失败恢复**:
- `MacTabLock` 总是被释放（函数在每个出口都释放）
- 如果 `EntryDelState == ENTRY_STATE_SYNC`（正在被其他线程删除），直接返回 — 幂等
- `physical_device_workq_add_job` 失败对外部不可见（函数无返回值）

---

### 5.6 `UpdateBeaconHandler` — 条件: 周期性负载更新 + OCE 信道利用率变更

```c
// ap_qload.c:615 (update_ap_qload_to_bcn中)
UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG));

// ap_qload.c:829 (QBSS_LoadUpdate中, OCE)
UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG));
```

**触发条件**:
1. `update_ap_qload_to_bcn` 路径（行 615）:
   - `OneSecPeriodicRound % QloadChanUtilBeaconInt == 0`（默认每 5 秒）
   - wdev->bAllowBeaconing 为真
   - pMbss 不为 NULL
2. `QBSS_LoadUpdate` 路径（行 829）:
   - `OCE_SUPPORT` 编译使能
   - `IS_OCE_ENABLE(wdev)` 为真
   - 信道利用率值与上次不同（`SameChanUtil == FALSE`）
   - 在 `QloadChanUtilBeaconCnt >= QloadChanUtilBeaconInt` 的刷新点上

**失败恢复**: `UpdateBeaconHandler` (`bcn.c:1556`):

```
UpdateBeaconHandler(pAd, wdev, reason):
  ├─ wdev == NULL → return (已检查)
  ├─ DOT11V_MBSSID: wdev->func_idx 越界 → return
  ├─ DFS_SLAVE: beacon stopped → return
  ├─ !WDEV_WITH_BCN_ABILITY(wdev) → goto end, return
  ├─ BSS_STATE < BSS_READY → goto end, return
  ├─ CSA counting (非 CSA 更新) → goto end, return
  ├─ BCN_UPDATE_INIT: bcn_buf_init fail → goto end, return
  ├─ BCN_UPDATE_IE_CHG + BPCC init: bcn_bpcc_ct_switch (不经过 HW_BEACON_UPDATE)
  └─ HW_BEACON_UPDATE(pAd, wdev, reason) → HwCtrlEnqueueCmd → CR4 消息
       └─ HW_CTRL_BASIC_ENQ 返回值被丢弃（HW_BEACON_UPDATE 是 VOID 函数）
```

**关键观察**: 
- 所有 `goto end` 路径都静默返回（仅 DBG 日志）
- `HW_BEACON_UPDATE` 是 VOID 函数—`HwCtrlEnqueueCmd` 的返回值被丢弃。如果硬件控制队列满或 CR4 未就绪，Beacon 更新静默丢弃
- BCN_UPDATE_IE_CHG 路径当 `wdev->BcnBPCC_Init` 为真时不走 HW_BEACON_UPDATE，而是走 `bcn_bpcc_ct_switch`

---

### 5.7 `HcGetQloadCtrl` — 条件: 几乎所有 QBSS 函数

```c
// hw_ctrl/hdev_ctrl.c:1274-1280
QLOAD_CTRL *HcGetQloadCtrl(RTMP_ADAPTER *pAd)
{
    struct hdev_ctrl *ctrl = pAd->hdev_ctrl;
    HD_RESOURCE_CFG *pHwResource = &ctrl->HwResourceCfg;
    return &pHwResource->PhyCtrl.QloadCtrl;
}
```

**触发条件**: 任何 QBSS 功能函数被调用时都会调用此函数。直接返回结构体地址指针，不进行 NULL 检查。

**风险**: 如果 `pAd->hdev_ctrl` 或 `ctrl->HwResourceCfg.PhyCtrl.QloadCtrl` 未初始化，返回的是未初始化内存的引用。调用者（如 `QBSS_LoadUpdate:662`）在 `pQloadCtrl` 获取后立即检查 `!pQloadCtrl` — 但此检查在数组运算后无意义（指向结构体成员的指针不会为 NULL）。

对应的，`hc_get_qload_by_wdev` (`hdev_ctrl.c:1253`) 有 `HcIsRadioAcq` 检查，失败时返回 NULL，调用方 `MakeQBSSLoadIe:506` 和 `QBSS_LoadStatusClear:900` 都做了 NULL 检查。

---

### 5.8 `AsicSetChBusyStat` — 条件: QBSS_LoadInit 使能 QBSS

```c
// ap_qload.c:301
AsicSetChBusyStat(pAd, pQloadCtrl->FlgQloadEnable);
```

**触发条件**: QBSS_LoadInit 发现至少一个 BSS 启用了 WMM 或 RRM。

**链**: `cmm_asic.c:500` → `arch_ops->archSetChBusyStat(pAd, enable)` → 硬件寄存器写。

**失败恢复**: 函数返回 `INT`，但 `QBSS_LoadInit` 不检查返回值。失败时 `AsicNotSupportFunc` 调用打印错误日志，`FlgQloadEnable` 仍为 TRUE，统计流程会继续但硬件统计可能未使能。

---

### 5.9 `hc_radio_query_by_wdev` — 条件: QBSS_LoadUpdate 每次更新

```c
// ap_qload.c:716
if (hc_radio_query_by_wdev(wdev, &oper) != HC_STATUS_OK)
    return;  // 跳过本周期统计
```

**触发条件**: QBSS_LoadUpdate 每次被调用时（每秒周期性或在 update_ap_qload_to_bcn 中）。

**失败恢复**: 检查返回值，失败则 `return` 跳过本周期。

---

## 六、`MiniportMMRequest` 时序分析

### 6.1 调用者路径

**调用者**: `QBSS_LoadAlarm` (ap_qload.c:199)

**调用前条件链**:

```
1. 系统初始化: QBSS_LoadInit 使能 (至少一个 BSS 有 WMM/RRM)
2. 每 TBTT: QBSS_LoadUpdate 累积信道繁忙计数
3. 连续 N 次 (默认 10) 繁忙超阈值 → QBSS_LoadAlarm 被调用
4. QBSS_LoadAlarm:
   a. 检查 2.4G 频段, 非 20MHz 带宽
   b. 遍历 MAC 表, 找不支持 2040 共存的客户端
   c. 对每个符合条件的客户端:
      i.  发送无线事件
      ii. MlmeAllocateMemory
      iii. 构造 Deauth 帧头 (MgtMacHeaderInit)
      iv.  MakeOutgoingFrame 组装
      v.  MiniportMMRequest 发送 Deauth  ← 这里
      vi. MlmeFreeMemory
      vii. MAP_R2 通知 (条件编译)
      viii. mac_entry_delete
   d. 设置带宽到 20MHz
```

### 6.2 调用后恢复

`MiniportMMRequest` 内部 (`cmm_data.c:947-1033`):

```
MiniportMMRequest(pAd, QueIdx=0, pData, Length, Callback=NULL)
  ├─ WF_RESET_IN_PROGRESS → NDIS_STATUS_SUCCESS (静默忽略)
  ├─ RTMPAllocateNdisPacket → 失败时 NDIS_STATUS_FAILURE
  ├─ wdev_search_by_address(Addr2)
  │    └─ wdev == NULL → RELEASE_NDIS_PACKET, NDIS_STATUS_FAILURE
  ├─ (Callback == NULL, 跳过 TXS 路径)
  ├─ send_mlme_pkt(pAd, pkt, wdev, QueIdx, bUseDataQ)
  │    └─ ops->send_mlme_pkt(pAd, pkt, wdev, q_idx, is_data_queue)
  │         └─ 硬件 TX 提交 (TX Ring / MCU 命令)
  ├─ send_mlme_pkt 失败 → TxsRemoveCbEntry, 返回失败
  └─ 返回 Status
```

### 6.3 失败后调用者行为

| 失败场景 | MiniportMMRequest 返回 | QBSS_LoadAlarm 响应 |
|----------|----------------------|-------------------|
| WF_RESET 进行中 | SUCCESS (静默) | 正常继续 |
| 内存分配失败 | FAILURE | 打印错误日志 → continue（跳过当前 STA） |
| wdev 未找到 | FAILURE | continue |
| send_mlme_pkt 失败 | FAILURE | continue |

**关键**: 所有失败都 `continue`，不会中断整个告警流程。但 `MiniportMMRequest` 失败的 STA 其 `mac_entry_delete` 仍然会被调用（`mac_entry_delete` 在第 209 行，不在 `continue` 内——实际上代码流是：MiniportMMRequest 返回后执行 MlmeFreeMemory、MAP_R2、然后 `mac_entry_delete`，之后才是 `continue`）。不过仔细看代码：

```c
MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL);  // 199行
MlmeFreeMemory(pOutBuffer);                               // 200行

MTWF_DBG(...);                                            // 202-204行
#ifdef MAP_R2
if (IS_MAP_ENABLE(pAd) && IS_MAP_R2_ENABLE(pAd))
    wapp_handle_sta_disassoc(pAd, pEntry->wcid, ...);     // 207行
#endif
mac_entry_delete(pAd, pEntry, TRUE);                      // 209行
continue;                                                  // 210行
```

**注意**: MiniportMMRequest 失败的 STA 仍然会执行 `mac_entry_delete`。这意味着即使 Deauth 帧发送失败，MAC 条目仍会被删除。这是合理的——信道繁忙导致的 Deauth 失败不应阻止清理操作。

---

## 七、`RTEnqueueInternalCmd` 时序分析

### 7.1 调用者路径

**调用者**: `QBSS_LoadAlarm` (ap_qload.c:227)

**调用前条件链**:

```
同 6.1 的条件 1-3，但进入 else 分支:
  4b. 带宽已是 20MHz 或非 2.4G 频段:
       → RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, &i, sizeof(UCHAR))
```

### 7.2 命令处理流程

命令入队后由 `cmdQTask` 内核线程异步处理：

```
RTEnqueueInternalCmd
  ├─ 分配 cmdqelmt (os_alloc_mem)
  ├─ 分配 buffer (os_alloc_mem)
  ├─ 加锁 CmdQLock
  ├─ 检查队列未满 && CAN_DO_INSERT
  │    ├─ OK: EnqueueCmd → RTCMDUp (唤醒 cmd 线程)
  │    └─ FAIL: 释放内存, 返回 FAILURE
  └─ 返回

--- 异步 ---

cmdQTask 线程
  └─ CMDTHREAD_CHAN_RESCAN → ChannelRescanHdlr
       ├─ wdev == NULL → return FAILURE
       ├─ APAutoSelectChannel(pAd, wdev, TRUE, IsABand)
       │    └─ 执行 ACS 扫描 + 选择最优信道
       ├─ wdev->channel = Channel (信道切换)
       ├─ APStop + APStartUp (软重启 AP)
       └─ QBSS_LoadAlarmResume(pAd)  ← 恢复告警
```

### 7.3 失败后调用者行为

`QBSS_LoadAlarm` **不检查 `RTEnqueueInternalCmd` 的返回值**。

| 失败场景 | 后果 | 恢复机制 |
|----------|------|---------|
| NIC_NOT_EXIST | 命令不入队 | 无 — 告警已被 Suspend |
| 内存分配失败 | 命令不入队 | 无 — 告警已被 Suspend |
| 命令队列满 | 命令不入队 | 无 — 告警已被 Suspend |
| ChannelRescanHdlr 内 wdev==NULL | NDIS_STATUS_FAILURE | 无 |

**时序风险**: 如果 `RTEnqueueInternalCmd` 失败但 `QBSS_LoadAlarm` 已经调用了 `QBSS_LoadAlarmSuspend`（第 128 行），告警被永久抑制直到手动执行 `iwpriv ra0 set qloadalarmtimethres=90` 或重新初始化。

---

## 八、调用链深度汇总

### 8.1 最短链（纯读取路径）

```
HcGetQloadCtrl(pAd)               → hdev_ctrl → HwResourceCfg → PhyCtrl → QloadCtrl 地址
                                     深度: 1 (指针遍历，无函数调用)
```

### 8.2 中等链（硬件寄存器操作）

```
AsicSetChBusyStat(pAd, enable)
  └─ arch_ops->archSetChBusyStat(pAd, enable)  → 硬件寄存器写
     深度: 2 (函数指针间接调用)
```

### 8.3 长链（管理帧发送）

```
MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL)
  ├─ RTMPAllocateNdisPacket(pAd, &pkt, hw_hdr, hw_len, pData, Length)
  │    └─ os_alloc_mem / 内核 skb 分配            深度: 2
  ├─ wdev_search_by_address(pAd, Addr2)
  │    └─ 遍历 wdev_list 查找                     深度: 1-2
  ├─ send_mlme_pkt(pAd, pkt, wdev, q_idx, bUseDataQ)
  │    └─ ops->send_mlme_pkt(pAd, pkt, wdev, q_idx, is_data_queue)
  │         └─ [芯片相关] TX Ring 或 MCU 命令提交  深度: 3-5
  └─ (失败时) TxsRemoveCbEntry
       └─ 链表操作                                深度: 1
 最大深度: 5 (到硬件 TX Ring)
```

### 8.4 最长链（Beacon 更新）

```
UpdateBeaconHandler(pAd, wdev, BCN_UPDATE_IE_CHG)
  ├─ DOT11V_MBSSID → mbss_11v_get_tx_wdev(...)     深度: 1-2
  ├─ AFC → afc_beacon_init_handler                  深度: 1-2
  ├─ DFS_SLAVE → 检查                                深度: 0
  ├─ WDEV_WITH_BCN_ABILITY 检查                      深度: 0
  ├─ BSS_STATE 检查                                   深度: 0
  ├─ CSA counting 检查                                深度: 0
  ├─ BCN_UPDATE_INIT → bcn_buf_init                  深度: 2-3
  ├─ BPCC → bcn_bpcc_ct_switch                       深度: 2-3
  └─ HW_BEACON_UPDATE(pAd, wdev, reason)
       └─ HW_CTRL_BASIC_ENQ(pAd, ...)
            └─ HwCtrlEnqueueCmd(pAd, HwCtrlTxd)
                 └─ 加锁 → 入 hw_ctrl 队列 → 唤醒处理线程
                      └─ CR4/WOCPU 消息处理              深度: 3-4
 最大深度: 5 (到 CR4/WOCPU 消息队列)
```

### 8.5 命令队列链（信道重扫）

```
RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, &i, sizeof(UCHAR))
  ├─ os_alloc_mem(pAd, &cmdqelmt, sizeof(CmdQElmt))       深度: 1
  ├─ os_alloc_mem(pAd, &cmdqelmt->buffer, len)             深度: 1
  ├─ EnqueueCmd(&pAd->CmdQ, cmdqelmt)                      深度: 1
  ├─ RTCMDUp(&pAd->cmdQTask) → 唤醒 cmd 线程              深度: 1
  └─ [异步] cmdQTask → ChannelRescanHdlr
       ├─ HcGetAutoChCtrl(pAd)                             深度: 1
       ├─ APAutoSelectChannel(pAd, wdev, TRUE, IsABand)    深度: 5-10 (ACS 全流程)
       │    ├─ AutoChSelBuildChannelList                   深度: 1-2
       │    ├─ ChannelInfoReset                             深度: 1
       │    ├─ AutoChBssTableReset                          深度: 1
       │    ├─ AcsScanChannels                              深度: 3-5
       │    └─ SelectClearChannelApCnt                      深度: 2-3
       ├─ APStop(pAd, pMbss, AP_BSS_OPER_BY_RF)           深度: 5-10 (AP 关闭流程)
       ├─ APStartUp(pAd, pMbss, AP_BSS_OPER_BY_RF)        深度: 5-10 (AP 启动流程)
       └─ QBSS_LoadAlarmResume(pAd)                        深度: 1
 最大深度: 10+ (ACS + AP 启停全流程)
```

### 8.6 MAC 表删除链

```
mac_entry_delete(pAd, pEntry, TRUE)
  ├─ NdisAcquireSpinLock / ReleaseSpinLock                  深度: 1
  └─ physical_device_workq_add_job(ad, NULL,
         MAIN_WORKQ_DEL_MAC_ENTRY_TAG, buf, len, rm_now)
       └─ workqueue 调度 → 内核线程执行删除                深度: 2-3
 最大深度: 3
```

### 8.7 深度汇总表

| 外部调用 | 最大调用链深度 | 终点类型 |
|----------|--------------|---------|
| `HcGetQloadCtrl` | 1 | 内存读取 |
| `AsicSetChBusyStat` | 2 | 硬件寄存器写 |
| `MlmeAllocateMemory` | 1-2 | 内核内存分配 |
| `MiniportMMRequest` | 5 | TX Ring / MCU |
| `RTEnqueueInternalCmd` | 10+ | CmdQ 线程 → ACS → AP 启停 |
| `UpdateBeaconHandler` | 5 | CR4/WOCPU 消息队列 |
| `mac_entry_delete` | 3 | workqueue |
| `hc_radio_query_by_wdev` | 2-3 | 硬件寄存器读 |
| `MakeOutgoingFrame` | 1 | 内存拷贝 |
| `MgtMacHeaderInit` | 1 | 结构体赋值 |
| `MlmeFreeMemory` | 1 | 内核内存释放 |
| `NdisGetSystemUpTime` | 1 | 内核 jiffies 读取 |
| `RTMPSendWirelessEvent` | 2-3 | 内核无线事件通知 |

---

## 九、关键风险总结

### 9.1 静默丢弃

| 风险点 | 具体问题 | 影响 |
|--------|---------|------|
| `RTEnqueueInternalCmd` 返回值未检查 | 信道重扫命令可能因内存不足或队列满静默丢弃 | 告警系统永久卡在 Suspended 状态，直到 iwpriv 干预 |
| `HW_BEACON_UPDATE` 返回值未检查 (VOID) | Beacon 更新可能因 HwCtrl 队列满静默丢弃 | STA 继续使用过时的 QBSS Load IE，影响漫游决策 |
| `AsicSetChBusyStat` 返回值未检查 | 硬件信道忙统计可能未使能但 FlgQloadEnable=TRUE | 所有 QBSS 统计数据为 0，告警永远不会触发 |

### 9.2 死锁风险

- `mac_entry_delete` 内部获取 `MacTabLock` spinlock。此锁在 `QBSS_LoadAlarm` 调用 `mac_entry_delete` 时已在第 152 行的 `VALID_UCAST_ENTRY_WCID` 遍历中隐式保护。但 `QBSS_LoadAlarm` 未显式持有该锁，遍历和删除之间锁被不同线程竞争时可能存在 TOCTOU 问题（条目在 `continue` 之前被另一个线程删除）。

### 9.3 告警抑制泄漏

`QBSS_LoadAlarmSuspend` 在 `QBSS_LoadAlarm` 开头调用，但 `QBSS_LoadAlarmResume` 只在 `ChannelRescanHdlr` 完成时调用（40MHz→20MHz 分支，第 218 行），或由 `QBSS_LoadUpdate` 中的 FlgQloadAlarmIsSuspended 状态控制。如果 `RTEnqueueInternalCmd` 失败（已分析），告警永久抑制。

### 9.4 条件编译覆盖

| 编译选项 | 默认状态 | 如果不使能 |
|----------|---------|-----------|
| `AP_QLOAD_SUPPORT` | 使能 | 整个文件不编译 |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | **未定义** (阈值默认 0) | 告警功能全部跳过 |
| `QLOAD_FUNC_BUSY_TIME_STATS` | 未定义 | `iwpriv ra0 show qosload` 提示未包含 |
| `DOT11_N_SUPPORT` | 使能 | 繁忙统计中的次信道和 HT 带宽判断跳过 |
| `DOT11N_DRAFT3` | 使能 | 带宽降级和 STA 断开逻辑被 `#endif` 跳过 |

---

## 十、交叉引用

| 关联文件 | 关系 |
|---------|------|
| `ap/ap.c` — `APOneShotSettingInitialize` | 调用 `QBSS_LoadInit` 初始化 QBSS |
| `ap/ap_mlme.c` — `APMlmePeriodicExec` | 每秒调用 `update_ap_qload_to_bcn` |
| `common/cmm_cmd.c` — `ChannelRescanHdlr` | 处理 `RTEnqueueInternalCmd` 入队的信道重扫命令 |
| `common/cmm_data.c` — `MiniportMMRequest` | 发送 Deauth 管理帧 |
| `common/bcn.c` — `UpdateBeaconHandler` | 更新 Beacon 帧中的 QBSS Load IE |
| `hw_ctrl/hdev_ctrl.c` — `HcGetQloadCtrl` | 获取 QLOAD 控制结构体指针 |
| `hw_ctrl/cmm_asic.c` — `AsicSetChBusyStat` | 使能/禁能硬件信道忙统计 |
| `hw_ctrl/hw_ctrl_cmd.c` — `HW_BEACON_UPDATE` | 通过 HwCtrl 队列更新硬件 Beacon |

---

## 修改记录

> **2026-07-13**: 初始版本，完成外部调用全表、触发条件分析、MiniportMMRequest/RTEnqueueInternalCmd 时序分析、调用链深度汇总。
