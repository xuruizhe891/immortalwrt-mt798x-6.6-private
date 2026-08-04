# ap_qload.c 外部调用全表

> 生成时间: 2026-07-13
> 扫描对象: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
> 方法: Read 全文 + Grep 外部函数定义 + 分类标记，不做深追

---

## 1. 文件概览

| 属性 | 值 |
|------|-----|
| 总行数 | 1055 |
| 源路径 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c` |
| 所属模块 | AP 子系统 — QBSS 负载管理 |
| 副本分布 | `mt_wifi7/ap/` 和 `mt_hwifi/ap/` 各一份 |

### 1.1 版权声明

```c
/*
 * Copyright (c) [2020], MediaTek Inc. All rights reserved.
 *
 * This software/firmware and related documentation ("MediaTek Software") are
 * protected under relevant copyright laws.
 * The information contained herein is confidential and proprietary to
 * MediaTek Inc. and/or its licensors.
 * Except as otherwise provided in the applicable licensing terms with
 * MediaTek Inc. and/or its licensors, any reproduction, modification, use or
 * disclosure of MediaTek Software, and information contained herein, in whole
 * or in part, shall be strictly prohibited.
*/
```

### 1.2 include 头文件

```c
#include "rt_config.h"          // L29 — 单一头文件，统一入口
```

`rt_config.h` 是所有 mt_wifi 驱动的统一配置头文件，内部会按条件编译展开所有子模块的 include。这是一个典型的"伞式头文件"设计。

### 1.3 条件编译守卫

```
#ifdef AP_QLOAD_SUPPORT          // L31 — 顶层守卫，整个文件内容的开关
  ...
#endif /* AP_QLOAD_SUPPORT */    // L1054 — 文件尾
```

---

## 2. 函数清单

| 行号 | 函数名 | static 性 | 条件编译守卫 | 一句话描述 |
|------|--------|-----------|-------------|-----------|
| 77–78 | `QBSS_LoadAlarmSuspend` (forward decl) | static | 无 | 前向声明：挂起告警 |
| 82–83 | `QBSS_LoadAlarm` (forward decl) | static | `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` | 前向声明：处理告警 |
| 84–86 | `QBSS_LoadAlarmBusyTimeThresholdReset` (forward decl) | static | `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` | 前向声明：重置繁忙时间阈值 |
| 114–230 | `QBSS_LoadAlarm` (definition) | static | `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` | 告警处理：切20M带宽或切换信道 |
| 249–259 | `QBSS_LoadAlarmBusyTimeThresholdReset` (definition) | static | `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` | 重新计算繁忙时间阈值 |
| 278–323 | `QBSS_LoadInit` | **非 static** | 无 | 初始化 ASIC 信道繁忙统计机制 |
| 341–353 | `QBSS_LoadAlarmReset` | **非 static** | 无 | 重置告警函数 |
| 370–378 | `QBSS_LoadAlarmResume` | **非 static** | 无 | 恢复告警函数 |
| 395–403 | `QBSS_LoadAlarmSuspend` (definition) | static | 无 | 挂起告警函数 |
| 420–429 | `QBSS_LoadBusyTimeGet` | **非 static** | 无 | 获取平均信道繁忙时间 |
| 448–460 | `QBSS_LoadIsAlarmIssued` | **非 static** | 无 | 检查告警是否已发生并清除标志 |
| 478–493 | `QBSS_LoadIsBusyTimeAccepted` | **非 static** | 无 | 检查繁忙时间是否在可接受范围 |
| 495–518 | `MakeQBSSLoadIe` | **非 static** | 无 | 构建 QBSS Load IE 插入 Beacon/ProbeResp |
| 521–551 | `QBSS_LoadElementAppend_HSTEST` | **非 static** | `#ifdef CONFIG_HOTSPOT_R2` | HotSpot R2 测试模式下追加 QBSS Load 元素 |
| 570–595 | `QBSS_LoadElementAppend` | **非 static** | 无 | 追加 QBSS Load 元素到 Beacon 帧 |
| 597–621 | `update_ap_qload_to_bcn` | **非 static** | 无 | 每 TBTT 更新 QBSS Load 并触发 Beacon 更新 |
| 646–881 | `QBSS_LoadUpdate` | **非 static** | 无 | 核心函数：更新信道利用率统计 |
| 898–916 | `QBSS_LoadStatusClear` | **非 static** | 无 | 清除 QoS Load 信息 |
| 934–967 | `Show_QoSLoad_Proc` | **非 static** | 无 | iwpriv 命令显示 QoS Load 统计直方图 |
| 985–997 | `Set_QloadClr_Proc` | **非 static** | 无 | iwpriv 命令清除 QoS Load 统计 |
| 1015–1025 | `Set_QloadAlarmTimeThreshold_Proc` | **非 static** | 无 | iwpriv 命令设置告警时间阈值 |
| 1043–1051 | `Set_QloadAlarmNumThreshold_Proc` | **非 static** | 无 | iwpriv 命令设置告警数量阈值 |

### 2.1 统计

- 函数总数: 19 (含 3 个前向声明)
- 非 static 导出函数: 14
- static 函数: 5 (含 3 个前向声明 + 2 个仅有定义无前向的)
  - `QBSS_LoadAlarmSuspend` (static)
  - `QBSS_LoadAlarm` (static)
  - `QBSS_LoadAlarmBusyTimeThresholdReset` (static)

---

## 3. 外部调用全表

遍历所有函数体，列出每个不在本文件定义的**外部函数调用**（宏展开、宏常量引用另见第 5 节）。

### 分类标记说明

| 标记 | 含义 | 终点路径模式 |
|------|------|------------|
| **A** | ap/子系统的函数 | `ap/*.c` 或 `include/ap/*.h` |
| **B** | common模块的函数 | `common/*.c`、`protocol/*.c`、`common/*.h`、`feature/*/` |
| **C** | hw_ctrl层的函数 | `hw_ctrl/*.c`、`include/hw_ctrl/*.h` |
| **D** | OS抽象层 | `include/os/rt_linux.h`、`os/linux/*.c` 中的宏/inline |
| **E** | 函数指针调用 | `ops->xxx` 模式 |
| **F** | 宏展开 | `#define` 定义，展开为表达式或语句 |
| **G** | 标准内核API | `linux/*.h` 导出的内核函数/宏 |

---

### 3.1 QBSS_LoadAlarm (L114–230, static, under QLOAD_FUNC_BUSY_TIME_ALARM)

| 行号 | 调用语句 | 被调用函数 | 返回值类型 | 返回值被检查? | 分类 |
|------|---------|-----------|-----------|-------------|------|
| L117 | `HcGetQloadCtrl(pAd)` | `HcGetQloadCtrl` | `QLOAD_CTRL *` | 否（NULL 指针未检查，仅赋值） | **C** |
| L128 | `QBSS_LoadAlarmSuspend(pAd)` | `QBSS_LoadAlarmSuspend` | `VOID` | N/A（本文件 static） | — |
| L131 | `hc_is_sw_sta_enable(pAd) ? TRUE : FALSE` | `hc_is_sw_sta_enable` | `BOOLEAN` | 是（作为三元表达式条件） | **C** |
| L138 | `entry_get(pAd, StaId)` | `entry_get` | `MAC_TABLE_ENTRY *` | 否（NULL 未检查，直接使用 pEntry） | **A** |
| L163 | `hc_is_sw_wcid(pAd, StaId)` | `hc_is_sw_wcid` | `BOOLEAN` | 是（作为 if 条件） | **C** |
| L172 | `RTMPSendWirelessEvent(pAd, ...)` 宏 | `RtmpOsSendWirelessEvent` | `VOID` | N/A（宏展开） | **F** |
| L180 | `MlmeAllocateMemory(pAd, &pOutBuffer)` 宏 | `os_alloc_mem` | `NDIS_STATUS` | **是** (`NStatus != NDIS_STATUS_SUCCESS`) | **D** |
| L191 | `MgtMacHeaderInit(pAd, &DeAuthHdr, SUBTYPE_DEAUTH, 0, ...)` | `MgtMacHeaderInit` | `VOID` | N/A | **B** |
| L195 | `MakeOutgoingFrame(pOutBuffer, &FrameLen, ...)` | `MakeOutgoingFrame` | `ULONG` | 否（返回值未使用） | **B** |
| L199 | `MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL)` | `MiniportMMRequest` | `NDIS_STATUS` | **否**（返回值被丢弃） | **B** |
| L200 | `MlmeFreeMemory(pOutBuffer)` 宏 | `os_free_mem` | `VOID` | N/A | **D** |
| L207 | `wapp_handle_sta_disassoc(pAd, pEntry->wcid, ...)` | `wapp_handle_sta_disassoc` | `void` | N/A | **B** |
| L209 | `mac_entry_delete(pAd, pEntry, TRUE)` | `mac_entry_delete` | `VOID` | N/A | **B** |
| L215 | `wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE)` | `wlan_operate_set_ht_bw` | `INT32` | **否** | **B** |
| L218 | `QBSS_LoadAlarmResume(pAd)` | `QBSS_LoadAlarmResume` | `VOID` | N/A（本文件定义） | — |
| L227 | `RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...)` | `RTEnqueueInternalCmd` | `NDIS_STATUS` | **否** | **B** |

### 3.2 QBSS_LoadAlarmBusyTimeThresholdReset (L249–259, static, under QLOAD_FUNC_BUSY_TIME_ALARM)

| 行号 | 调用语句 | 被调用函数 | 返回值类型 | 返回值被检查? | 分类 |
|------|---------|-----------|-----------|-------------|------|
| L253 | `HcGetQloadCtrl(pAd)` | `HcGetQloadCtrl` | `QLOAD_CTRL *` | 否（NULL 未检查） | **C** |

### 3.3 QBSS_LoadInit (L278–323, 非 static)

| 行号 | 调用语句 | 被调用函数 | 返回值类型 | 返回值被检查? | 分类 |
|------|---------|-----------|-----------|-------------|------|
| L290 | `wmode_2_rfic(pAd->ApCfg.MBSSID[...].wdev.PhyMode)` | `wmode_2_rfic` | `UCHAR` | N/A（内联参数） | **B** |
| L290 | `HcGetQloadCtrlByRf(pAd, ...)` | `HcGetQloadCtrlByRf` | `QLOAD_CTRL *` | **是** (`if (!pQloadCtrl) continue`) | **C** |
| L301 | `AsicSetChBusyStat(pAd, pQloadCtrl->FlgQloadEnable)` | `AsicSetChBusyStat` | `INT` | **否** | **C** |
| L309 | `NdisZeroMemory(pQloadCtrl->QloadBusyCountPri, ...)` 宏 | `memset` | `void` | N/A | **D** |
| L310 | `NdisZeroMemory(pQloadCtrl->QloadBusyCountSec, ...)` 宏 | `memset` | `void` | N/A | **D** |
| L318 | `QBSS_LoadAlarmReset(pAd)` | `QBSS_LoadAlarmReset` | `VOID` | N/A（本文件定义） | — |

### 3.4 QBSS_LoadAlarmReset (L341–353, 非 static)

| 行号 | 调用语句 | 被调用函数 | 返回值类型 | 返回值被检查? | 分类 |
|------|---------|-----------|-----------|-------------|------|
| L345 | `HcGetQloadCtrl(pAd)` | `HcGetQloadCtrl` | `QLOAD_CTRL *` | 否 | **C** |
| L351 | `QBSS_LoadAlarmBusyTimeThresholdReset(pAd, ...)` | `QBSS_LoadAlarmBusyTimeThresholdReset` | `VOID` | N/A（本文件 static） | — |

### 3.5 QBSS_LoadAlarmResume (L370–378, 非 static)

| 行号 | 调用语句 | 被调用函数 | 返回值类型 | 返回值被检查? | 分类 |
|------|---------|-----------|-----------|-------------|------|
| L374 | `HcGetQloadCtrl(pAd)` | `HcGetQloadCtrl` | `QLOAD_CTRL *` | 否 | **C** |

### 3.6 QBSS_LoadAlarmSuspend (L395–403, static)

| 行号 | 调用语句 | 被调用函数 | 返回值类型 | 返回值被检查? | 分类 |
|------|---------|-----------|-----------|-------------|------|
| L399 | `HcGetQloadCtrl(pAd)` | `HcGetQloadCtrl` | `QLOAD_CTRL *` | 否 | **C** |

### 3.7 QBSS_LoadBusyTimeGet (L420–429, 非 static)

| 行号 | 调用语句 | 被调用函数 | 返回值类型 | 返回值被检查? | 分类 |
|------|---------|-----------|-----------|-------------|------|
| L423 | `HcGetQloadCtrl(pAd)` | `HcGetQloadCtrl` | `QLOAD_CTRL *` | **否**（直接 pQloadCtrl->xxx，NULL 时崩溃） | **C** |

### 3.8 QBSS_LoadIsAlarmIssued (L448–460, 非 static)

| 行号 | 调用语句 | 被调用函数 | 返回值类型 | 返回值被检查? | 分类 |
|------|---------|-----------|-----------|-------------|------|
| L452 | `HcGetQloadCtrl(pAd)` | `HcGetQloadCtrl` | `QLOAD_CTRL *` | 否 | **C** |

### 3.9 QBSS_LoadIsBusyTimeAccepted (L478–493, 非 static)

| 行号 | 调用语句 | 被调用函数 | 返回值类型 | 返回值被检查? | 分类 |
|------|---------|-----------|-----------|-------------|------|
| L483 | `HcGetQloadCtrl(pAd)` | `HcGetQloadCtrl` | `QLOAD_CTRL *` | 否 | **C** |

### 3.10 MakeQBSSLoadIe (L495–518, 非 static)

| 行号 | 调用语句 | 被调用函数 | 返回值类型 | 返回值被检查? | 分类 |
|------|---------|-----------|-----------|-------------|------|
| L506 | `hc_get_qload_by_wdev(wdev)` | `hc_get_qload_by_wdev` | `void *` | 是（`if (pQloadCtrl && ...)`） | **C** |
| L511 | `QBSS_LoadElementAppend_HSTEST(pAd, pFrame+FrameLen, apidx)` | `QBSS_LoadElementAppend_HSTEST` | `UINT32` | N/A（本文件定义，参数累加） | — |
| L514 | `QBSS_LoadElementAppend(pAd, pFrame+FrameLen, pQloadCtrl, apidx)` | `QBSS_LoadElementAppend` | `UINT32` | N/A（本文件定义，参数累加） | — |

### 3.11 QBSS_LoadElementAppend_HSTEST (L521–551, 非 static, under CONFIG_HOTSPOT_R2)

| 行号 | 调用语句 | 被调用函数 | 返回值类型 | 返回值被检查? | 分类 |
|------|---------|-----------|-----------|-------------|------|
| L528 | `HcGetQloadCtrl(pAd)` | `HcGetQloadCtrl` | `QLOAD_CTRL *` | 是（`if (pQloadCtrl->FlgQloadEnable)` 隐式检查） | **C** |
| L546 | `MakeOutgoingFrame(pBeaconBuf, &ElmLen, ...)` | `MakeOutgoingFrame` | `ULONG` | **否**（返回值未使用） | **B** |

### 3.12 QBSS_LoadElementAppend (L570–595, 非 static)

| 行号 | 调用语句 | 被调用函数 | 返回值类型 | 返回值被检查? | 分类 |
|------|---------|-----------|-----------|-------------|------|
| L591 | `MakeOutgoingFrame(pBeaconBuf, &ElmLen, ...)` | `MakeOutgoingFrame` | `ULONG` | **否**（返回值未使用） | **B** |

### 3.13 update_ap_qload_to_bcn (L597–621, 非 static)

| 行号 | 调用语句 | 被调用函数 | 返回值类型 | 返回值被检查? | 分类 |
|------|---------|-----------|-----------|-------------|------|
| L603 | `HcGetQloadCtrl(pAd)` | `HcGetQloadCtrl` | `QLOAD_CTRL *` | 否（直接 pQloadCtrl->QloadChanUtilBeaconInt） | **C** |
| L605 | `NdisGetSystemUpTime(&UpTime)` 宏/inline | `RtmpOsGetSystemUpTime` | `void` | N/A | **D** |
| L606 | `QBSS_LoadUpdate(pAd, UpTime)` | `QBSS_LoadUpdate` | `VOID` | N/A（本文件定义） | — |
| L615 | `UpdateBeaconHandler(pAd, wdev, BCN_REASON(...))` | `UpdateBeaconHandler` | `VOID` | N/A | **B** |

### 3.14 QBSS_LoadUpdate (L646–881, 非 static)

| 行号 | 调用语句 | 被调用函数 | 返回值类型 | 返回值被检查? | 分类 |
|------|---------|-----------|-----------|-------------|------|
| L662 | `HcGetQloadCtrl(pAd)` | `HcGetQloadCtrl` | `QLOAD_CTRL *` | **是**（L683: `if (!pQloadCtrl) return;`） | **C** |
| L668 | `HcGetAutoChCtrl(pAd)` | `HcGetAutoChCtrl` | `AUTO_CH_CTRL *` | 否（`if defined(ACS_CTCC_SUPPORT)` 内，仅取值） | **C** |
| L698 | `OS_HZ` 宏常量 | `HZ`/`RtmpOsTickUnitGet()` 等 | `ULONG` | N/A（宏常量） | **D/F** |
| L703 | `QBSS_LoadAlarmBusyTimeThresholdReset(pAd, TimePeriod)` | `QBSS_LoadAlarmBusyTimeThresholdReset` | `VOID` | N/A（本文件 static） | — |
| L716 | `hc_radio_query_by_wdev(wdev, &oper)` | `hc_radio_query_by_wdev` | `INT` | **是** (`!= HC_STATUS_OK`) | **C** |
| L722 | `scan_in_run_state(pAd, NULL)` | `scan_in_run_state` | `BOOLEAN` | **是**（作为 if 条件） | **B** |
| L829 | `UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG))` | `UpdateBeaconHandler` | `VOID` | N/A | **B** |
| L873 | `QBSS_LoadAlarm(pAd)` | `QBSS_LoadAlarm` | `VOID` | N/A（本文件 static） | — |

### 3.15 QBSS_LoadStatusClear (L898–916, 非 static)

| 行号 | 调用语句 | 被调用函数 | 返回值类型 | 返回值被检查? | 分类 |
|------|---------|-----------|-----------|-------------|------|
| L900 | `hc_get_qload_by_wdev(wdev)` | `hc_get_qload_by_wdev` | `void *` | 是（`if (pQloadCtrl)`） | **C** |
| L905 | `NdisZeroMemory(pQloadCtrl->QloadBusyCountPri, ...)` 宏 | `memset` | `void` | N/A | **D** |
| L906 | `NdisZeroMemory(pQloadCtrl->QloadBusyCountSec, ...)` 宏 | `memset` | `void` | N/A | **D** |

### 3.16 Show_QoSLoad_Proc (L934–967, 非 static)

| 行号 | 调用语句 | 被调用函数 | 返回值类型 | 返回值被检查? | 分类 |
|------|---------|-----------|-----------|-------------|------|
| L939 | `HcGetQloadCtrl(pAd)` | `HcGetQloadCtrl` | `QLOAD_CTRL *` | 否 | **C** |

### 3.17 Set_QloadAlarmTimeThreshold_Proc (L1015–1025, 非 static)

| 行号 | 调用语句 | 被调用函数 | 返回值类型 | 返回值被检查? | 分类 |
|------|---------|-----------|-----------|-------------|------|
| L1018 | `HcGetQloadCtrl(pAd)` | `HcGetQloadCtrl` | `QLOAD_CTRL *` | 否 | **C** |
| L1020 | `os_str_tol(Arg, 0, 10)` | `os_str_tol` | `LONG` | N/A（内联转型赋值） | **D** |
| L1021 | `QBSS_LoadAlarmReset(pAd)` | `QBSS_LoadAlarmReset` | `VOID` | N/A（本文件定义） | — |

### 3.18 Set_QloadAlarmNumThreshold_Proc (L1043–1051, 非 static)

| 行号 | 调用语句 | 被调用函数 | 返回值类型 | 返回值被检查? | 分类 |
|------|---------|-----------|-----------|-------------|------|
| L1046 | `HcGetQloadCtrl(pAd)` | `HcGetQloadCtrl` | `QLOAD_CTRL *` | 否 | **C** |
| L1048 | `os_str_tol(Arg, 0, 10)` | `os_str_tol` | `LONG` | N/A（内联转型赋值） | **D** |

---

## 4. 分类汇总

### 4.1 按分类标记分布

| 分类 | 计数 | 说明 |
|------|------|------|
| **A** — ap/ 子系统 | 1 | `entry_get`（`include/common/mgmt/mgmt_entrytb.h` 内联，本质属于 mgmt 子系统但被 ap/ 调用） |
| **B** — common 模块 | 11 | `MgtMacHeaderInit`、`MakeOutgoingFrame`、`MiniportMMRequest`、`mac_entry_delete`、`wlan_operate_set_ht_bw`、`RTEnqueueInternalCmd`、`UpdateBeaconHandler`、`wmode_2_rfic`、`wapp_handle_sta_disassoc`、`scan_in_run_state`、`wlan_operate_get_ht_bw`* |
| **C** — hw_ctrl 层 | 9 | `HcGetQloadCtrl`、`HcGetQloadCtrlByRf`、`hc_get_qload_by_wdev`、`HcGetAutoChCtrl`、`hc_is_sw_sta_enable`、`hc_is_sw_wcid`、`hc_radio_query_by_wdev`、`AsicSetChBusyStat` |
| **D** — OS 抽象层 | 5 | `NdisGetSystemUpTime`、`NdisZeroMemory`(宏→`memset`)、`os_str_tol`、`MlmeAllocateMemory`(宏→`os_alloc_mem`)、`MlmeFreeMemory`(宏→`os_free_mem`) |
| **E** — 函数指针 | 0 | （本文件无 ops->xxx 调用） |
| **F** — 宏展开 | 16+ | `VALID_UCAST_ENTRY_WCID`、`IS_ENTRY_CLIENT`、`RTMPSendWirelessEvent`、`IS_MAP_ENABLE`、`IS_MAP_R2_ENABLE`、`IS_RRM_ENABLE`、`IS_OCE_ENABLE`、`MAC2STR`、`ARRAY_SIZE`、`le2cpu16`、`BCN_REASON`、`MTWF_DBG`、`MTWF_PRINT`、`OS_HZ`、`HC_STATUS_OK`(enum) |
| **G** — 标准内核 API | 0+ | `ARRAY_SIZE` 可归为 **G**（来自 `<linux/kernel.h>`），但经 `rt_config.h` 间接包含 |

> \* `wlan_operate_get_ext_cha`、`wlan_operate_get_ht_bw`、`wlan_config_get_ch_band` 这些虽然定义在 `protocol/` 目录，按分类习惯归入 **B**（不属于 ap/hw_ctrl/OS 抽象/宏四个象限）。

### 4.2 按"返回值是否检查"分布

| 类别 | 计数 | 函数名 |
|------|------|--------|
| 返回值被检查的调用 | 8 | `HcGetQloadCtrlByRf`、`hc_get_qload_by_wdev`(×2)、`hc_is_sw_sta_enable`、`hc_is_sw_wcid`、`hc_radio_query_by_wdev`、`scan_in_run_state`、`MlmeAllocateMemory` |
| 返回值**未检查**的调用 | 6 | `MiniportMMRequest`、`RTEnqueueInternalCmd`、`MakeOutgoingFrame`(×3)、`AsicSetChBusyStat`、`wlan_operate_set_ht_bw` |
| N/A（VOID/宏无返回值） | 其余 | — |

---

## 5. 条件编译守卫清单

以下是文件中所有 `#ifdef`/`#ifndef`/`#if` 条件编译及其控制的代码范围。

| 行号范围 | 守卫 | 影响的函数/代码 |
|---------|------|---------------|
| L31–1054 | `#ifdef AP_QLOAD_SUPPORT` … `#endif` | **整个文件**的顶层守卫 |
| L80–87 | `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` … `#endif` | `QBSS_LoadAlarm` 和 `QBSS_LoadAlarmBusyTimeThresholdReset` 的前向声明 |
| L94–260 | `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` … `#endif` | `QBSS_LoadAlarm` 和 `QBSS_LoadAlarmBusyTimeThresholdReset` 的定义体 |
| L119–126 | `#ifdef DOT11_N_SUPPORT` (嵌套 `#ifdef DOT11N_DRAFT3`) | `QBSS_LoadAlarm` 中 11n 带宽相关变量声明与 40→20 切换逻辑 |
| L130–132 | `#ifdef SW_CONNECT_SUPPORT` … `#endif` | `skip_kick` 的软件 STA 判断 |
| L162–165 | `#ifdef SW_CONNECT_SUPPORT` … `#endif` | 告警遍历中跳过软件 wcid |
| L205–208 | `#ifdef MAP_R2` … `#endif` | MAP R2 的 sta_disassoc 通知 |
| L134–229 | `#ifdef DOT11_N_SUPPORT` (外层) / `#ifdef DOT11N_DRAFT3` (内层) | 整个 40→20 退化和信道切换逻辑块 |
| L286–288 | `#ifdef DOT11K_RRM_SUPPORT` … `#endif` | `QBSS_LoadInit` 中 RRM 使能检查 |
| L307–311 | `#ifdef QLOAD_FUNC_BUSY_TIME_STATS` … `#endif` | `QBSS_LoadInit` 中清除繁忙时间统计 |
| L313–319 | `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` … `#endif` | `QBSS_LoadInit` 中告警阈值初始化 |
| L344–352 | `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` … `#endif` | `QBSS_LoadAlarmReset` 函数体 |
| L373–377 | `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` … `#endif` | `QBSS_LoadAlarmResume` 函数体 |
| L398–402 | `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` … `#endif` | `QBSS_LoadAlarmSuspend` 函数体 |
| L451–459 | `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` … `#else` … `#endif` | `QBSS_LoadIsAlarmIssued` 函数体双分支 |
| L482–491 | `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` … `#endif` | `QBSS_LoadIsBusyTimeAccepted` 告警阈值检查分支 |
| L509–512 | `#ifdef CONFIG_HOTSPOT_R2` … `#endif` | `MakeQBSSLoadIe` 中 HotSpot R2 分支 |
| L520–551 | `#ifdef CONFIG_HOTSPOT_R2` … `#endif` | `QBSS_LoadElementAppend_HSTEST` 函数定义 |
| L655–657 | `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` … `#endif` | `QBSS_LoadUpdate` 中告警标志变量声明 |
| L659–661 | `#ifdef OCE_SUPPORT` … `#endif` | `QBSS_LoadUpdate` 中 OCE SameChanUtil 变量 |
| L666–669 | `#if defined(ACS_CTCC_SUPPORT) \|\| defined(OCE_SUPPORT)` | `QBSS_LoadUpdate` 中 auto_ch_ctrl 变量 |
| L699–706 | `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` … `#endif` | `QBSS_LoadUpdate` 中时间周期重算块 |
| L712–763 | `#ifdef DOT11_N_SUPPORT` … `#endif` | `QBSS_LoadUpdate` 中副信道繁忙统计块 |
| L721–724 | `#ifdef OFFCHANNEL_SCAN_FEATURE` … `#endif` | 扫描状态检查（嵌套在 DOT11_N_SUPPORT 内） |
| L727–730 | `#ifdef ACS_CTCC_SUPPORT` … `#endif` | ACS 空闲状态检查（嵌套） |
| L738–748 | `#ifdef QLOAD_FUNC_BUSY_TIME_STATS` … `#endif` | 副信道繁忙时间统计 |
| L749–758 | `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` … `#endif` | 副信道告警阈值触发 |
| L771–781 | `#ifdef QLOAD_FUNC_BUSY_TIME_STATS` … `#endif` | 主信道繁忙时间统计 |
| L782–792 | `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` … `#endif` | 主信道告警阈值触发 |
| L805–813 | `#ifdef OCE_SUPPORT` … `#endif` | 信道利用率 OCE 比较 |
| L827–830 | `#ifdef OCE_SUPPORT` … `#endif` | OCE Beacon 更新触发 |
| L834–880 | `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` … `#endif` | 告警触发逻辑（告警数累计 + 执行） |
| L903–907 | `#ifdef QLOAD_FUNC_BUSY_TIME_STATS` … `#endif` | `QBSS_LoadStatusClear` 中清除统计 |
| L908–914 | `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` … `#endif` | `QBSS_LoadStatusClear` 中清除告警 |
| L936–964 | `#ifdef QLOAD_FUNC_BUSY_TIME_STATS` … `#else` … `#endif` | `Show_QoSLoad_Proc` 双分支 |
| L1017–1023 | `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` … `#endif` | `Set_QloadAlarmTimeThreshold_Proc` |
| L1045–1049 | `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` … `#endif` | `Set_QloadAlarmNumThreshold_Proc` |

### 5.1 条件守卫统计

| 守卫名 | 出现次数 | 语义 |
|--------|---------|------|
| `AP_QLOAD_SUPPORT` | 1 (顶层) | 整个 QBSS Load 功能的开关 |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | 14 | 告警功能的开关 |
| `QLOAD_FUNC_BUSY_TIME_STATS` | 5 | 繁忙时间统计直方图的开关 |
| `DOT11_N_SUPPORT` | 3 | 802.11n HT 支持 |
| `DOT11N_DRAFT3` | 2 | 802.11n D3 草案（40MHz 退避逻辑） |
| `SW_CONNECT_SUPPORT` | 2 | 软件 STA 连接支持 |
| `MAP_R2` | 1 | EasyMesh R2 支持 |
| `DOT11K_RRM_SUPPORT` | 1 | 802.11k 无线资源管理 |
| `CONFIG_HOTSPOT_R2` | 2 | HotSpot 2.0 R2 支持 |
| `OCE_SUPPORT` | 3 | 优化连接体验 |
| `ACS_CTCC_SUPPORT` | 1 | CTCC ACS 定制 |
| `OFFCHANNEL_SCAN_FEATURE` | 1 | 离线信道扫描 |

---

## 6. 异常候选（不深追，只列候选）

### 6.1 返回值未检查的非 void 函数调用

| 行号 | 文件内函数 | 被调用函数 | 返回值 | 潜在风险 |
|------|-----------|-----------|--------|---------|
| L199 | `QBSS_LoadAlarm` | `MiniportMMRequest` | `NDIS_STATUS` | DEAUTH 帧发送可能失败，但调用方继续执行，用户无反馈 |
| L227 | `QBSS_LoadAlarm` | `RTEnqueueInternalCmd` | `NDIS_STATUS` | 信道重扫命令可能入队失败，静默丢失 |
| L301 | `QBSS_LoadInit` | `AsicSetChBusyStat` | `INT` | 硬件繁忙统计可能设置失败 |
| L215 | `QBSS_LoadAlarm` | `wlan_operate_set_ht_bw` | `INT32` | 带宽切换可能失败 |
| L546 | `QBSS_LoadElementAppend_HSTEST` | `MakeOutgoingFrame` | `ULONG` | 帧构建结果未检查（但 `ElmLen` 变量被返回，间接使用） |
| L591 | `QBSS_LoadElementAppend` | `MakeOutgoingFrame` | `ULONG` | 同上 |

### 6.2 HcGetQloadCtrl 返回值未检查的特殊说明

`HcGetQloadCtrl` 是整个文件中调用频率最高的函数（**15 处调用**）。其中：

- **3 处**返回值被检查：
  - `HcGetQloadCtrlByRf` (L290): `if (!pQloadCtrl) continue;`
  - `hc_get_qload_by_wdev` (L506, L900): `if (pQloadCtrl && ...)` 或 `if (pQloadCtrl)`
  - `HcGetQloadCtrl` (L662): `if (!pQloadCtrl) return;`——**仅此一处**对 `HcGetQloadCtrl` 做了 NULL 检查

- **12 处** `HcGetQloadCtrl` 的返回值未经 NULL 检查直接解引用（L117, L253, L345, L374, L399, L423, L452, L483, L528, L603, L939, L1018, L1046）

**风险**: 如果 `pAd` 构造异常或 hw_ctrl 初始化未完成导致 `HcGetQloadCtrl` 返回 NULL，上述 12 个调用点全部会因 NULL 指针解引用导致内核崩溃。

### 6.3 函数指针调用链

本文件**无** `ops->xxx` 风格函数指针调用。所有外部调用都是直接函数名调用。

### 6.4 条件编译路径可能走空的调用

以下调用仅在特定条件守卫为真时才会编译执行。如果条件守卫为假，对应函数在调用的位置整块被 `#ifdef` 排除，**不会有编译期或运行期错误**——但运行时行为不同：

| 调用 | 条件守卫 | 守卫关闭时的行为变化 |
|------|---------|-------------------|
| `hc_is_sw_sta_enable` (L131) | `#ifdef SW_CONNECT_SUPPORT` | `skip_kick` 保持 FALSE，所有 STA 都可能被踢 |
| `hc_is_sw_wcid` (L163) | `#ifdef SW_CONNECT_SUPPORT` | 不跳过软件 STA，软件 STA 也可能被踢 |
| `wapp_handle_sta_disassoc` (L207) | `#ifdef MAP_R2` | MAP R2 设备不会收到 disassoc 通知 |
| `HcGetAutoChCtrl` (L668) | `#if defined(ACS_CTCC_SUPPORT) \|\| defined(OCE_SUPPORT)` | `auto_ch_ctrl` 变量不声明，块整体不编译 |
| `IS_RRM_ENABLE` (L287) | `#ifdef DOT11K_RRM_SUPPORT` | WMM-only 检查，RRM 能力不影响初始化 |
| `QBSS_LoadElementAppend_HSTEST` (L511) | `#ifdef CONFIG_HOTSPOT_R2` | 走 else 分支的 `QBSS_LoadElementAppend` |
| `UpdateBeaconHandler` (L829) | `#ifdef OCE_SUPPORT` | OCE 开启时才会因 QBSS 变化更新 Beacon |
| `scan_in_run_state` (L722) | `#ifdef OFFCHANNEL_SCAN_FEATURE` | 关闭时不检查离线扫描状态 |

### 6.5 宏展开路径分叉

以下宏在多平台有多重定义，实际的调用终点取决于编译配置：

| 宏 | 备选路径 |
|----|---------|
| `NdisGetSystemUpTime` | `rt_linux.h:static inline` 或 `rt_drv.h:#define RtmpOsGetSystemUpTime` |
| `NdisZeroMemory` | `rt_linux.h:#define memset` 或 `rt_drv.h:#define memset` 或 `rt_none.h:#define` |
| `MlmeAllocateMemory` | `rt_linux.h:#define os_alloc_mem` 或 `rt_drv.h:#define os_alloc_mem` |
| `RTMPSendWirelessEvent` | `rtmp_def.h:2581` (Linux 路径) 或 `rtmp_def.h:2585` (RTK 路径) |
| `MTWF_DBG` | `debug.h:413` (打印) 或 `debug.h:420/437` (空语句) |
| `MTWF_PRINT` | `rt_linux.h:#define printk` 或 `rt_linux.h:#define pr_cont` 或 `rt_none.h:#define none_printk` |

### 6.6 弱调用汇总（不追纵深）

| 调用 | 分类 | 已确认定义路径 | 备注 |
|------|------|--------------|------|
| `entry_get` | A | `include/common/mgmt/mgmt_entrytb.h:1068` (INLINE) | 页表查询内联函数，返回值未检查 |
| `mac_entry_delete` | B | `common/mgmt/mgmt_entrytb.c:2393` (VOID) | 无返回值，删除不报错 |
| `wapp_handle_sta_disassoc` | B | `feature/wapp/wapp.c:1400` (void) | MAP R2 条件守卫内 |
| `wlan_operate_get_ext_cha` | B | `protocol/leagcy/be_ht.c:543` (UCHAR) | 未在外部调用全表中展开，因仅用于条件表达式 |
| `wlan_operate_get_ht_bw` | B | `protocol/leagcy/be_ht.c:512` (UCHAR) | 同上 |
| `wlan_config_get_ch_band` | B | `common/config_phy.c:269` (UCHAR) | 同上 |
| `scan_in_run_state` | B | `common/scan.c:1241` (BOOLEAN) | 仅在 OFFCHANNEL_SCAN_FEATURE 下编译 |

---

## 7. 附：调用关系图（文本式）

```
ap_qload.c 外部调用拓普（按调用频次降序）

HcGetQloadCtrl              ───── C  ────  15处调用，仅1处检查NULL
├── HcGetQloadCtrlByRf      ───── C  ────  1处，已检查NULL
├── hc_get_qload_by_wdev    ───── C  ────  2处，均已检查NULL
├── HcGetAutoChCtrl          ───── C  ────  1处，未检查NULL
├── hc_is_sw_sta_enable     ───── C  ────  1处
├── hc_is_sw_wcid           ───── C  ────  1处
├── hc_radio_query_by_wdev  ───── C  ────  1处，已检查
├── AsicSetChBusyStat       ───── C  ────  1处，未检查返回值
│
├── UpdateBeaconHandler     ───── B  ────  2处
├── MakeOutgoingFrame       ───── B  ────  3处，均未检查返回值
├── MiniportMMRequest       ───── B  ────  1处，未检查返回值
├── RTEnqueueInternalCmd    ───── B  ────  1处，未检查返回值
├── MgtMacHeaderInit        ───── B  ────  1处
├── mac_entry_delete        ───── B  ────  1处
├── wlan_operate_set_ht_bw  ───── B  ────  1处，未检查返回值
├── wmode_2_rfic            ───── B  ────  1处
├── wapp_handle_sta_disassoc── B  ────  1处
├── scan_in_run_state       ───── B  ────  1处
│
├── NdisGetSystemUpTime     ───── D  ────  1处
├── os_str_tol              ───── D  ────  2处
├── MlmeAllocateMemory      ───── D  ────  1处，已检查
├── MlmeFreeMemory          ───── D  ────  1处
│
└── entry_get               ───── A  ────  1处，返回值未检查
```

---

## 8. 关键发现总结

1. **`HcGetQloadCtrl` 是最大风险点**：15 处调用中仅 1 处做了 NULL 检查。如果 hw_ctrl 初始化状态异常，其他 14 处都会内核崩溃。

2. **三个重要的返回值未检查**：`MiniportMMRequest`（管理帧发送）、`RTEnqueueInternalCmd`（内部命令入队）、`AsicSetChBusyStat`（硬件繁忙统计设置）——它们的失败都可能被静默吞噬。

3. **本文件无函数指针调用**：所有外部调用都是直接函数名调用，调用链清晰可追踪。

4. **条件编译复杂度高**：顶层 `AP_QLOAD_SUPPORT` 之下有 11 个独立的编译守卫，交织嵌套形成了至少 15 种不同的二进制变体。

5. **宏展开路径依赖 OS 层**：`MlmeAllocateMemory`、`NdisZeroMemory`、`RTMPSendWirelessEvent`、`MTWF_DBG` 等宏在 Linux/RTK/None 三套 OS 抽象层各有不同实现，实际调用终点取决于编译配置。
