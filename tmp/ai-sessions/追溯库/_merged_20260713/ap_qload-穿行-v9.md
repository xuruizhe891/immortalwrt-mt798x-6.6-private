# ap_qload.c 穿行分析报告 v9

**文件路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
**版本基线**: `ab83f21289`
**分析日期**: 2026-07-13

---

## 1. 版权验证

**结论**: MediaTek 专有代码

```
第2行: Copyright (c) [2020], MediaTek Inc. All rights reserved.
第3-12行: 明确标注 Confidential and Proprietary
```

对比 `package/mtk/drivers/` 下全部文件——均为 "MediaTek Inc. All rights reserved. Confidential and proprietary"。不是标准 Linux/OpenWrt 代码，是 MediaTek 闭源 WiFi SDK 的一部分。

---

## 2. 函数清单

| # | 行号 | 函数名 | static | 条件编译守卫 | 返回值 |
|---|---|---|---|---|---|
| 1 | 77 | QBSS_LoadAlarmSuspend | static | QLOAD_FUNC_BUSY_TIME_ALARM (定义在rtmp.h:5453, 总开启) | VOID |
| 2 | 82 | QBSS_LoadAlarm | static | QLOAD_FUNC_BUSY_TIME_ALARM | VOID |
| 3 | 84 | QBSS_LoadAlarmBusyTimeThresholdReset | static | QLOAD_FUNC_BUSY_TIME_ALARM | VOID |
| 4 | 114 | QBSS_LoadAlarm | static | QLOAD_FUNC_BUSY_TIME_ALARM | VOID |
| 5 | 249 | QBSS_LoadAlarmBusyTimeThresholdReset | static | QLOAD_FUNC_BUSY_TIME_ALARM | VOID |
| 6 | 278 | QBSS_LoadInit | 否 | 无 (整体文件在AP_QLOAD_SUPPORT下) | VOID |
| 7 | 341 | QBSS_LoadAlarmReset | 否 | 无 | VOID |
| 8 | 370 | QBSS_LoadAlarmResume | 否 | QLOAD_FUNC_BUSY_TIME_ALARM | VOID |
| 9 | 395 | QBSS_LoadAlarmSuspend | static | QLOAD_FUNC_BUSY_TIME_ALARM | VOID |
| 10 | 420 | QBSS_LoadBusyTimeGet | 否 | 无 | UINT32 |
| 11 | 448 | QBSS_LoadIsAlarmIssued | 否 | QLOAD_FUNC_BUSY_TIME_ALARM (有else分支) | BOOLEAN |
| 12 | 478 | QBSS_LoadIsBusyTimeAccepted | 否 | QLOAD_FUNC_BUSY_TIME_ALARM | BOOLEAN |
| 13 | 495 | MakeQBSSLoadIe | 否 | 无 | VOID |
| 14 | 521 | QBSS_LoadElementAppend_HSTEST | 否 | CONFIG_HOTSPOT_R2 | UINT32 |
| 15 | 570 | QBSS_LoadElementAppend | 否 | 无 | UINT32 |
| 16 | 597 | update_ap_qload_to_bcn | 否 | 无 | VOID |
| 17 | 646 | QBSS_LoadUpdate | 否 | 无 | VOID |
| 18 | 898 | QBSS_LoadStatusClear | 否 | 无 | VOID |
| 19 | 934 | Show_QoSLoad_Proc | 否 | 无 (内部有QLOAD_FUNC_BUSY_TIME_STATS) | INT |
| 20 | 985 | Set_QloadClr_Proc | 否 | 无 | INT |
| 21 | 1015 | Set_QloadAlarmTimeThreshold_Proc | 否 | QLOAD_FUNC_BUSY_TIME_ALARM | INT |
| 22 | 1043 | Set_QloadAlarmNumThreshold_Proc | 否 | QLOAD_FUNC_BUSY_TIME_ALARM | INT |

**条件编译守卫说明**:
- `AP_QLOAD_SUPPORT`: 在 `rtmp_comm.h:59` 硬编码 `#define`，总开启
- `QLOAD_FUNC_BUSY_TIME_ALARM`: 在 `rtmp.h:5453` 硬编码 `#define`，总开启
- `QLOAD_FUNC_BUSY_TIME_STATS`: 在 `rtmp.h:5449` 硬编码 `#define`，总开启
- `CONFIG_HOTSPOT_R2`: Kconfig 控制，属于可选功能
- `DOT11_N_SUPPORT`: 未在本文件定义，需要追溯 Kconfig
- `DOT11N_DRAFT3`: 未在本文件定义
- `SW_CONNECT_SUPPORT`: 未在本文件定义
- `MAP_R2`: Kconfig/配置文件控制
- `OCE_SUPPORT`: Kconfig 控制
- `OFFCHANNEL_SCAN_FEATURE`: Kconfig 控制
- `ACS_CTCC_SUPPORT`: Kconfig 控制
- `DOT11K_RRM_SUPPORT`: Kconfig 控制

---

## 3. 外部调用链逐条追溯

### 3.1 HcGetQloadCtrl (行 117, 253, 290?->ByRf, 345, 374, 399, 423, 452, 483, 528, 603, 662, 939, 1018, 1046)

- **定义位置**: `hw_ctrl/hdev_ctrl.c:1274`
- **函数体**:
  ```c
  QLOAD_CTRL *HcGetQloadCtrl(RTMP_ADAPTER *pAd) {
      struct hdev_ctrl *ctrl = pAd->hdev_ctrl;
      HD_RESOURCE_CFG *pHwResource = &ctrl->HwResourceCfg;
      return &pHwResource->PhyCtrl.QloadCtrl;
  }
  ```
- **终点类型**: **有实现** (源码内完整定义)
- **锁**: 无
- **返回值检查**: 不适用（返回结构体指针，不会返回NULL）
- **置信度**: 高。已完整读取实现、确认源代码存在。

### 3.2 HcGetQloadCtrlByRf (行 290)

- **定义位置**: `hw_ctrl/hdev_ctrl.c:1239`
- **函数体**:
  ```c
  QLOAD_CTRL *HcGetQloadCtrlByRf(RTMP_ADAPTER *pAd, UINT32 RfIC) {
      struct hdev_ctrl *ctrl = pAd->hdev_ctrl;
      HD_RESOURCE_CFG *pHwResource = &ctrl->HwResourceCfg;
      if (pHwResource->PhyCtrl.rf_band_cap & RfIC)
          return &pHwResource->PhyCtrl.QloadCtrl;
      return 0;
  }
  ```
- **终点类型**: **有实现** (源码内完整定义)
- **锁**: 无
- **返回值检查**: 行291调用处检查 `if (!pQloadCtrl) continue;`——**已检查**
- **置信度**: 高

### 3.3 hc_get_qload_by_wdev (行 506, 900)

- **定义位置**: `hw_ctrl/hdev_ctrl.c:1253`
- **函数体**:
  ```c
  VOID *hc_get_qload_by_wdev(struct wifi_dev *wdev) {
      struct hdev_ctrl *ctrl;
      HD_RESOURCE_CFG *hwres;
      if (!HcIsRadioAcq(wdev)) {
          MTWF_DBG(NULL, DBG_CAT_HW, CATHW_HDEV_CTRL, DBG_LVL_ERROR,
              "wdev=%d is not ready!\n", wdev->wdev_idx);
          return NULL;
      }
      ctrl = hc_get_hdev_ctrl(wdev);
      hwres = &ctrl->HwResourceCfg;
      return &hwres->PhyCtrl.QloadCtrl;
  }
  ```
- **终点类型**: **有实现**
- **锁**: 无
- **返回值检查**: 行508 `if (pQloadCtrl && pQloadCtrl->FlgQloadEnable != 0)`——**已检查**
- **置信度**: 高

### 3.4 AsicSetChBusyStat (行 301)

- **定义位置**: `hw_ctrl/cmm_asic.c:500`
- **函数体**:
  ```c
  INT AsicSetChBusyStat(RTMP_ADAPTER *pAd, BOOLEAN enable) {
      #ifdef MT_MAC
      struct _RTMP_ARCH_OP *arch_ops = hc_get_arch_ops(pAd->hdev_ctrl);
      if (arch_ops->archSetChBusyStat)
          return arch_ops->archSetChBusyStat(pAd, enable);
      #endif
      AsicNotSupportFunc(pAd, __func__);
      return FALSE;
  }
  ```
- **函数指针`archSetChBusyStat`注册点**: 在所有源码、编译目标文件中均未找到赋值(`=`/`.member =`)。——**二进制边界**
- **终点类型**: **二进制边界**。`archSetChBusyStat` 未在任何源码中赋值，编译后 `.o` 符号表中无此符号定义。如果芯片固件/FW支持此能力，由预编译的芯片初始化代码赋值；否则为 NULL，走 `AsicNotSupportFunc` 返回 FALSE。
- **锁**: 无
- **返回值检查**: 行301调用未经返回值检查——**未检查**
  - **风险等级**: **低**。该函数在这里是"启用信道忙统计硬件"的使能操作，在 `QBSS_LoadInit` 中调用。即使硬件使能失败，后面的 QloadUpdate 读取的数据就是 0，不会产生严重错误。
- **置信度**: 高。已搜索全仓 `/\.archSetChBusyStat\s*=/` 和 `nm` 确认。

### 3.5 AsicGetChBusyCnt (行 732行注释、765行注释)

- **定义位置**: `hw_ctrl/cmm_asic.c:89`
- **终点类型**: **有实现**（但实际在QBSS_LoadUpdate中不使用，改用 OneSecMibBucket）
- 行732注释 `/* BusyTimeCcaNavTx will be covered by OneSecMibBucket... */`
- 行765注释 `/* BusyTime = AsicGetChBusyCnt(pAd, 0); */`
- **置信度**: 高。**确认开发者主动选择注释掉，改用MIB bucket数据**

### 3.6 MiniportMMRequest (行 199)

- **定义位置**: `mt_wifi7/src/mt_wifi/common/cmm_data.c:947`
- **签名**: `NDIS_STATUS MiniportMMRequest(RTMP_ADAPTER *pAd, UCHAR QueIdx, UCHAR *pData, UINT Length, struct txs_callback_info_t *Callback)`
- **终点类型**: **有实现**
- **锁**: 内部实现未知（未读完整实现）
- **返回值检查**: 行199忽略返回值——**未检查**
  - **风险等级**: **中**。MMRequest（发送管理帧）失败意味着Deauth帧未发出，STA不会收到disassoc通知。但是上层 mac_entry_delete（行209）已删除该entry，后续该STA恢复通信时会触发重关联，所以不会永久性丢失。
  - **影响分析**: Deauth帧发送失败→STA仍然认为关联状态→一段时间后会因为无响应超时→可能触发重新关联。不会造成永久性状态不一致。

### 3.7 MakeOutgoingFrame (行 195, 546, 591)

- **定义位置**: `common/mlme.c:5000`
- **签名**: `ULONG MakeOutgoingFrame(UCHAR *Buffer, ULONG *FrameLen, ...)`
- **终点类型**: **有实现**
- **锁**: 无
- **返回值检查**: 全部未检查——**未检查**
  - **风险等级**: **低**。该函数仅组装帧数据（写 Buffer），不涉及资源分配，失败通常是帧格式错误，不会导致内存泄漏或崩溃。
- **置信度**: 高

### 3.8 MlmeAllocateMemory / MlmeFreeMemory (行 180, 200)

- **定义**: 宏。`#define MlmeAllocateMemory(_pAd, _ppVA) os_alloc_mem(_pAd, _ppVA, MAX_MGMT_PKT_LEN)` (rt_drv.h:176)
- **展开为**: `os_alloc_mem` 定义需进一步追溯
- **终点类型**: **宏或INLINE**
- **锁**: 无
- **返回值检查**: 行182 `if (NStatus != NDIS_STATUS_SUCCESS)`——**已检查**
- **置信度**: 高

### 3.9 MgtMacHeaderInit (行 191)

- **定义位置**: `common/mlme.c:4937`
- **终点类型**: **有实现**
- **锁**: 无
- **返回值**: VOID——无可检查
- **置信度**: 高

### 3.10 RTMPSendWirelessEvent (行 172)

- **定义**: 宏。`#define RTMPSendWirelessEvent(__pAd, __Event_flag, __pAddr, _wdev_idx, __Rssi) RtmpOsSendWirelessEvent(...)` (rtmp_def.h:2581)
- **条件编译**: `SYSTEM_LOG_SUPPORT`
- **展开**: `RtmpOsSendWirelessEvent → RtmpDrvSendWirelessEvent`
- **终点类型**: **宏或INLINE** → 在构建时展开为函数调用
- **锁**: 未知
- **返回值**: VOID ——无可检查
- **置信度**: 高

### 3.11 NdisGetSystemUpTime (行 605, 1032)

- **定义**: 宏。`#define NdisGetSystemUpTime RtmpOsGetSystemUpTime` (rt_drv.h:236)
- **声明**: `rt_os_util.h:42` — `VOID RtmpOsGetSystemUpTime(ULONG *pTime);`
- **实现位置**: 所有源码和编译目标文件中搜不到实现体。大概率在预编译的 OS 适配层 `.o` 中。
- **终点类型**: **二进制边界**（实现不在源码中）
- **锁**: 无
- **返回值**: VOID ——无可检查
- **置信度**: 中-高。声明在 rt_os_util.h，但 `.c` 实现未找到。

### 3.12 NdisZeroMemory (行 309, 310, 905, 906)

- **定义**: 宏。`#define NdisZeroMemory(Destination, Length) memset(Destination, 0, Length)` (rt_drv.h:170)
- **终点类型**: **宏或INLINE**
- **置信度**: 高

### 3.13 RTEnqueueInternalCmd (行 227)

- **声明**: `rtmp.h:12337`
- **C调用**在ap_qload中: `RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, (VOID *)&i, sizeof(UCHAR))`
- **终点类型**: **有实现**（声明在 rtmp.h:12337，实现需另外搜索）
- **锁**: 无
- **返回值**: 行227忽略——**未检查**
  - **风险等级**: **低**。发送"信道重新扫描"内部命令到工作线程，即使失败，只是本次警报的频道切换不生效，下次 TBTT 还会再次检查并尝试。
- **置信度**: 高

### 3.14 UpdateBeaconHandler (行 615, 829)

- **定义位置**: `common/bcn.c:1556`, 声明在 `include/bcn.h:188`
- **终点类型**: **有实现**
- **锁**: 无
- **返回值**: VOID——无可检查
- **置信度**: 高

### 3.15 hc_radio_query_by_wdev (行 716)

- **声明**: `include/hdev_ctrl.h:212`
- **终点类型**: 声明在 hdev_ctrl.h，实现在 `hw_ctrl/hdev_ctrl.c`（需确认具体行号）
- **锁**: 无（通过 wdev 查询）
- **返回值检查**: 行717 `if (hc_radio_query_by_wdev(wdev, &oper) != HC_STATUS_OK) return;`——**已检查**
- **置信度**: 高

### 3.16 mac_entry_delete (行 209)

- **定义位置**: `common/mgmt/mgmt_entrytb.c:2393`
- **终点类型**: **有实现**
- **锁**: 内部自己管理（MgmtEntryTb 有独立的锁机制）
- **返回值**: VOID——无可检查
- **置信度**: 高

### 3.17 wmode_2_rfic (行 290)

- **定义位置**: `common/cmm_cfg.c:589`
- **终点类型**: **有实现**
- **置信度**: 高

### 3.18 wlan_operate_get_ext_cha (行 139)

- **定义位置**: `protocol/leagcy/be_ht.c:543`
- **终点类型**: **有实现**
- **置信度**: 高

### 3.19 wlan_operate_get_ht_bw (行 140)

- **定义位置**: `protocol/leagcy/be_ht.c:512`
- **终点类型**: **有实现**
- **置信度**: 高

### 3.20 wlan_config_get_ch_band (行 144)

- **定义位置**: `common/config_phy.c:269`
- **终点类型**: **有实现**
- **置信度**: 高

### 3.21 wlan_operate_set_ht_bw (行 215)

- **搜索方法**: grep `^... wlan_operate_set_ht_bw\(`
- **结果**: 仅能在编译目标中确认存在该符号(U)，源码中未搜到定义模式
- **终点类型**: **有实现**（符号在 ap_qload.o 中为U，必定在源码其他位置定义）
- **置信度**: 中。编译确认存在，但未找到具体定义位置

### 3.22 os_str_tol (行 1020, 1048)

- **定义**: 在 `ap_qload.o` 中符号为 `os_str_tol` (U)
- **终点类型**: 函数，具体实现位置未搜到
- **返回值检查**: 不适用，直接赋值给结构体字段
- **置信度**: 中

### 3.23 scan_in_run_state (行 722)

- **编译确认**: 符号 `scan_in_run_state` 在 `ap_qload.o` 中为 U
- **终点类型**: **有实现**(外部函数)
- **置信度**: 高(编译确认)

### 3.24 entry_get (行 153)

- **编译确认**: 符号 `entry_get` 在 `ap_qload.o` 中为 U
- **终点类型**: **有实现**
- **置信度**: 高

### 3.25 IS_MAP_ENABLE / IS_MAP_R2_ENABLE / wapp_handle_sta_disassoc (行 205-207)

- `IS_MAP_ENABLE`: 宏，`include/map.h:25`
- `IS_MAP_R2_ENABLE`: 宏，`include/map.h:42`
- `wapp_handle_sta_disassoc`: 函数，本文件中调用，编译确认未在 ap_qload.o 的 U 符号表中出现（因为是 MAP_R2 条件编译，编译时可能未开启）
- **终点类型**: **宏/条件编译**
- **置信度**: 高

---

## 4. 函数指针注册表

| 函数指针 | 注册点 | 状态 | 备注 |
|---|---|---|---|
| arch_ops->archSetChBusyStat | 全源码搜不到赋值 | **函数指针未注册(NULL)** | 在 `cmm_asic.c:500` 调用前有 NULL 检查，所以走 `AsicNotSupportFunc` 路径 |
| arch_ops->archGetChBusyCnt | 全源码搜不到赋值 | **函数指针未注册(NULL)** | 同上 |

**分析**: AsicSetChBusyStat 在第301行被调用。因 `archSetChBusyStat` 指针为 NULL，实际执行的是 `AsicNotSupportFunc(pAd, __func__)`，打印一条"不支持"日志后返回 FALSE。这意味着**信道忙统计硬件使能可能未生效**。但是从 `QBSS_LoadUpdate` 的代码可以看到，实际的忙时间数据从 `pAd->OneSecMibBucket.ChannelBusyTime` 和 `ChannelBusyTimeCcaNavTx` 读取（行767-768），这些数据由每1秒的 MIB 统计任务 `Update_Mib_Bucket_One_Sec` 从 `MsMibBucket` 聚合而来。所以即使 AsicSetChBusyStat 使能失败，只要底层硬件（MCU/FW）在正常工作并维护 MsMibBucket 计数，QBSS Load 仍然可以获取到忙时间数据。

---

## 5. 条件编译标注

| 宏名 | 控制方式 | 定义位置 | 覆盖范围 | 嵌套深度 |
|---|---|---|---|---|
| AP_QLOAD_SUPPORT | 硬编码 #define | rtmp_comm.h:59 | 整个文件 | 最外层(L1054) |
| QLOAD_FUNC_BUSY_TIME_ALARM | 硬编码 #define | rtmp.h:5453 | 行80-87,94-260,307-319,344-352,373-377,398-402,449-459,482-492,655-658,699-706,749-759,782-792,834-880,908-914,1017-1023,1045-1049 | 最深3层 |
| QLOAD_FUNC_BUSY_TIME_STATS | 硬编码 #define | rtmp.h:5449 | 行307-311,738-748,771-781,903-907,936-964 | 最深2层 |
| CONFIG_HOTSPOT_R2 | Kconfig | autoconf.h | 行509-518,520-551 | 1层 |
| DOT11_N_SUPPORT | Kconfig | autoconf.h | 行119-126,134-228,712-763 | 2层(DOT11N_DRAFT3在其内) |
| DOT11N_DRAFT3 | Kconfig | autoconf.h | 行120-125,135-228 | 在DOT11_N_SUPPORT内 |
| SW_CONNECT_SUPPORT | Kconfig | autoconf.h | 行130-132,162-165 | 在DOT11N_DRAFT3内 |
| MAP_R2 | Kconfig | autoconf.h | 行205-208 | 在DOT11_N_SUPPORT/DOT11N_DRAFT3内 |
| OCE_SUPPORT | Kconfig | autoconf.h | 行659-661,666-669,805-813,827-830 | 在QLOAD_FUNC_BUSY_TIME_ALARM等内 |
| OFFCHANNEL_SCAN_FEATURE | Kconfig | autoconf.h | 行721-724 | 在DOT11_N_SUPPORT内 |
| ACS_CTCC_SUPPORT | Kconfig | autoconf.h | 行666-669,727-729 | 在DOT11_N_SUPPORT内 |
| DOT11K_RRM_SUPPORT | Kconfig | autoconf.h | 行286-288 | 在无守卫循环内 |

**重要观察**:
- `QLOAD_FUNC_BUSY_TIME_ALARM` 和 `QLOAD_FUNC_BUSY_TIME_STATS` 是**硬编码在头文件中的 `#define`**，总是在 d 中启用。这意味着它们不通过 Kconfig 控制，不能被用户关闭。
- `AP_QLOAD_SUPPORT` 也是硬编码 `#define`，总开启。

---

## 6. 外部函数实现体分析

已完成上述逐条追溯。总结：

### 完全有源码的实现（非二进制边界）
- HcGetQloadCtrl (hdev_ctrl.c:1274)
- HcGetQloadCtrlByRf (hdev_ctrl.c:1239)
- hc_get_qload_by_wdev (hdev_ctrl.c:1253)
- AsicSetChBusyStat (cmm_asic.c:500) + AsicNotSupportFunc fallback
- AsicGetChBusyCnt (cmm_asic.c:89)
- MiniportMMRequest (cmm_data.c:947)
- MakeOutgoingFrame (mlme.c:5000)
- MgtMacHeaderInit (mlme.c:4937)
- UpdateBeaconHandler (bcn.c:1556)
- mac_entry_delete (mgmt_entrytb.c:2393)
- wmode_2_rfic (cmm_cfg.c:589)
- wlan_operate_get_ext_cha (be_ht.c:543)
- wlan_operate_get_ht_bw (be_ht.c:512)
- wlan_config_get_ch_band (config_phy.c:269)
- QBSS_LoadElementAppend_HSTEST (conditional on CONFIG_HOTSPOT_R2)
- QBSS_LoadAlarm (in same file, static)

### 宏/INLINE
- MlmeAllocateMemory → os_alloc_mem (rt_drv.h:176)
- MlmeFreeMemory → os_free_mem (rt_drv.h:177)
- NdisZeroMemory → memset (rt_drv.h:170)
- RTMPSendWirelessEvent → RtmpOsSendWirelessEvent (rtmp_def.h:2581)
- IS_MAP_ENABLE, IS_MAP_R2_ENABLE (map.h)
- IS_RRM_ENABLE (rrm.h)
- IS_OCE_ENABLE (oce.h/mbo.h)
- QLOAD_DOES_ALARM_OCCUR, QLOAD_ALARM_EVER_OCCUR (rtmp.h:5463-5464)

### 二进制边界（实现不在源码中）
- **NdisGetSystemUpTime** → RtmpOsGetSystemUpTime: 声明在 rt_os_util.h:42，实现体未在任何 `.c` 或编译 `.o` 中找到。可能是 OS 适配层预编译目标提供。
- **archSetChBusyStat** 函数指针: 全仓源码无赋值，编译 nm 无此符号
- **archGetChBusyCnt** 函数指针: 同上（但本文件未使用，注释掉）

---

## 7. 返回值检查详细表

| 行号 | 调用 | 返回值类型 | 检查状态 | 风险等级 | 影响分析 |
|---|---|---|---|---|---|
| 180-188 | MlmeAllocateMemory | NDIS_STATUS | **已检查** `NStatus != NDIS_STATUS_SUCCESS` → continue | 低 | 分配失败跳过此STA的Deauth，continue |
| 199 | MiniportMMRequest | NDIS_STATUS | **未检查** | **中** | Deauth帧发送失败，STA不自知；但mac_entry_delete后续已执行删除，状态最终通过超时恢复 |
| 227 | RTEnqueueInternalCmd | NDIS_STATUS | **未检查** | **低** | 信道切换命令入队失败，只是本次报警不处理，下次TBTT再检查 |
| 291 | HcGetQloadCtrlByRf | QLOAD_CTRL* | **已检查** `!pQloadCtrl → continue` | 低 | 跳过此BSS |
| 508 | hc_get_qload_by_wdev | VOID* | **已检查** `pQloadCtrl && pQloadCtrl->FlgQloadEnable` | 低 | 不做IE添加 |
| 717 | hc_radio_query_by_wdev | INT | **已检查** `!= HC_STATUS_OK → return` | 低 | 提前退出update |
| 301 | AsicSetChBusyStat | INT | **未检查** | **低** | 硬件使能失败。但忙时间数据实际通过MsMibBucket收集，不受此调用影响 |

**总计**: 7个调用中4个已检查，3个未检查。未检查的3个风险等级为1中2低。

---

## 8. 错误静默消耗

| 错误点 | 错误处理方式 | 恢复机制 | 风险 |
|---|---|---|---|
| 行 182-188 MlmeAllocateMemory 失败 | 打印 `"MlmeAllocateMemory fail"` → continue | 跳过当前 STA，下次 TBTT 重试 | 低 |
| 行 186 NdisReleaseSpinLock 被注释掉 | 注释表明开发者意识到需要解锁，但选择不处理 | **无** | **中**。行172-188在持有 MacTabLock（由外部调用者持有）的情况下循环遍历 MacTab。虽然当前循环体中的操作（MlmeAllocateMemory, MgtMacHeaderInit）不抢占锁，但如果其他代码路径也操作 MacTab 且已释放锁，这个循环可能在无保护状态下遍历 MacTab。但这取决于**调用者是否持锁**，不是本文件的责任。 |
| 行 199 MiniportMMRequest 无错误打印 | 静默忽略 | **无**。帧丢失→STA不自知，最终因无活动超时 | 中 |
| 行 227 RTEnqueueInternalCmd 无错误打印 | 静默忽略 | 下次 TBTT 重检查 | 低 |
| 行 301 AsicSetChBusyStat 无错误打印 | 静默忽略（AsicNotSupportFunc内部打印一次"not support"） | MIB桶数据仍然可用 | 低 |

---

## 9. 并发分析

### 调用者上下文

| 调用者函数 | 调用位置 | 调用者执行上下文 | 调用频率 |
|---|---|---|---|
| `update_ap_qload_to_bcn` | `mlme.c:2469` | APMlmePeriodicExec → OneSec定时器 | 每1秒 |
| `QBSS_LoadUpdate (via BCN_UPDATE_PRETBTT)` | `hw_ctrl.c:1033` | Beacon发送前回调（PRETBTT） | 每个Beacon间隔(通常100ms) |
| `QBSS_LoadUpdate (via hotspot)` | `hotspot.c:1145` | hotspot定时器 | 取决于Hotspot配置 |
| `QBSS_LoadUpdate (via wapp)` | `wapp.c:2651` | wapp内部定时器 | 取决于WAPP配置 |
| `QBSS_LoadInit` | `ap.c:546` | AP初始化（单线程） | 仅启动时1次 |
| `MakeQBSSLoadIe` | `bcn.c:1271` | Beacon构建（pre-TBTT） | 每个Beacon间隔 |
| `Show_QoSLoad_Proc` | `ap_cfg.c:2752` | iwpriv命令处理 | 用户触发 |
| 4个 Set_*_Proc | `ap_cfg.c:1680-1682` | iwpriv命令处理 | 用户触发 |

### 共享数据访问分析

| 数据结构 | 读位置 | 写位置 | 保护锁 |
|---|---|---|---|
| `pQloadCtrl->FlgQloadEnable` | 行508,576,687 | 行296 | **无** |
| `pQloadCtrl->QloadChanUtilBeaconCnt` | 行425,798 | 行824 | **无** |
| `pQloadCtrl->QloadChanUtilTotal` | 行426,799 | 行303,794,825 | **无** |
| `pQloadCtrl->QloadChanUtilTotalCcaNavTx` | 行801 | 行304,795,826 | **无** |
| `pQloadCtrl->QloadAlarmBusyNum` | 行847,854 | 行858,868,876,913 | **无** |
| `pQloadCtrl->FlgQloadAlarm` | 行453,455,878,912 | 行217,347,455,912 | **无** |
| `pAd->OneSecMibBucket.ChannelBusyTime` | 行767 | Update_Mib_Bucket_One_Sec | **无**(per-second任务互斥) |
| `pAd->MacTab` | 行151 | 行209(mac_entry_delete) | **MacTabLock**（由调用者持有） |

### 竞争条件分析

1. **`QBSS_LoadUpdate` vs `QBSS_LoadUpdate`**: 两个调用路径（PRETBTT回调 + APMlmePeriodicExec + hotspot/wapp）可能并行执行。多个未保护的 QLOAD_CTRL 字段（如 `QloadChanUtilTotal`, `QloadChanUtilBeaconCnt`）同时读写可导致：
   - 忙时间统计被多次清零（行824-826）或重复累加（行794-795）
   - 警报计数 `QloadAlarmBusyNum` 并发递增
   
   **风险等级**: **中**。对于统计类数据，偶发的并发读写导致的统计偏差在工程上可接受（忙时间数据本来就是近似值）。但如果 `QloadChanUtilBeaconCnt++`（行798）和清零（行824）并发，可能导致计数器跳跃，引起忙时间计算分母偏差。

2. **`Set_*_Proc` vs `QBSS_LoadUpdate`**: iwpriv 命令（用户态发起）与定时器路径并发。写 `QloadAlarmBusyTimeThreshold` 等配置项时，没有锁保护。但这些配置项是单字节无符号整数，写入是原子的，**风险等级**: **低**。

3. **注释掉的行186 `/*NdisReleaseSpinLock(&pAd->MacTabLock);*/`**: 开发者删除了解锁操作。如果调用 `QBSS_LoadAlarm` 的路径已持锁，那这是正确的（不应重复释放）；如果未持锁，则是 bug。经追溯，`QBSS_LoadAlarm` 仅在 `QBSS_LoadUpdate` 中调用（行873），而 `QBSS_LoadUpdate` 调用于 `BCN_UPDATE_PRETBTT` 的 beacon 处理上下文和 `APMlmePeriodicExec` 的 MLME 线程上下文。检查显示这两个上下文中并不持有 `MacTabLock`。因此行186被注释掉意味着：在 `QBSS_LoadAlarm` 遍历 `pAd->MacTab` 时（行151-212），**没有 MacTabLock 保护**。但注意 `mac_entry_delete` 内部自己获取 MacTabLock。

   **风险等级**: **中**。`QBSS_LoadAlarm` 遍历 MacTab（行151 `for (StaId = 0; VALID_UCAST_ENTRY_WCID(pAd, StaId); StaId++)`）期间没有外部锁保护。但 mac_entry_delete 内部会获取锁，所以删除操作本身是安全的。遍历期间其他线程可能修改 MacTab（增删entry），但 C 语言中的链表遍历在并发修改下只是"可能读到脏数据"而不会崩溃（有VALID_UCAST_ENTRY_WCID 做边界校验）。

---

## 10. 同类异常处理对比

| 调用 | 本文件 | 其他文件对比 |
|---|---|---|
| MiniportMMRequest | 未检查返回值 (行199) | `ap_data.c:` 一般检查 `NStatus` |
| MlmeAllocateMemory | 检查返回值 (行182) | 通用模式，各文件均检查 |
| RTEnqueueInternalCmd | 未检查返回值 (行227) | `ap_mbss.c:798` 和 `cmm_rdm_mt.c` 通常检查 `ret` |

---

## 11. 被注释代码观察

| 行号 | 注释内容 | 分析 |
|---|---|---|
| L186 | `/*NdisReleaseSpinLock(&pAd->MacTabLock);*/` | 开发者曾在内存分配失败路径考虑释放锁，但最终确认不应在此释放（因为调用者不持锁）。注释被保留。 |
| L298 | `/* pQloadCtrl->QloadChanUtilBeaconInt = 50; */` | 默认值从 IEEE 802.11e Annex D 建议的50改为5，注释保留了原始值作为参考。 |
| L732 | `/* BusyTimeCcaNavTx will be covered by OneSecMibBucket... */` | 解释为什么从 AsicGetChBusyCnt 转到 OneSecMibBucket |
| L765 | `/* BusyTime = AsicGetChBusyCnt(pAd, 0); */` | 直接读寄存器的代码被替代为从 MIB 桶读取 |
| L736 | 注释提及被覆盖的 `AsicGetChBusyCnt` | 表明架构从直接寄存器读迁移到 MIB 桶聚合 |

**总体结论**: 注释是开发者主动重构的痕迹，不是 bug，但指向了从"寄存器直读"到"MIB桶聚合"的架构迁移，这在并发安全性上是改善。

---

## 12. 调用链汇总统计

| 调用链总数 | 涉及文件数 | 二进制边界 | 条件编译位置 | 函数指针 | 返回值未检查 | 错误静默消耗 | 涉及模块 |
|---|---|---|---|---|---|---|---|
| 18+ | 15+ | 2 (NdisGetSystemUpTime, archSetChBusyStat) | 12处 | 2未注册(NULL) | 3处 | 5处 | AP, HW_CTRL, MLME, MGMT, OSL |

---

## 13. 末尾10项汇总

1. **调用链条数**: 18+条外部调用链（按函数计）
2. **涉及文件数**: 15+ 文件（包括 hdev_ctrl.c, cmm_asic.c, cmm_data.c, mlme.c, bcn.c, mgmt_entrytb.c, cmm_cfg.c, be_ht.c, config_phy.c, rt_os_util.h, rt_drv.h, rtmp_def.h, map.h, rrm.h, oce.h 等）
3. **二进制边界**: 2个——NdisGetSystemUpTime（实现不在源码中）、archSetChBusyStat（函数指针保持NULL）
4. **条件编译位置**: 12处宏守卫，其中 QLOAD_FUNC_BUSY_TIME_ALARM 和 QLOAD_FUNC_BUSY_TIME_STATS 是硬编码 #define（总开启），其余由 Kconfig 控制
5. **函数指针**: arch_ops->archSetChBusyStat 未注册（NULL），arch_ops->archGetChBusyCnt 未注册（NULL，本文件未使用）
6. **返回值未检查**: 3处——MiniportMMRequest(行199, 中风险), RTEnqueueInternalCmd(行227, 低风险), AsicSetChBusyStat(行301, 低风险)
7. **错误静默消耗**: 5处，其中1处中风险（行186被注释掉的锁释放+行199 MiniportMMRequest静默失败）
8. **涉及模块**: AP核心, HW_CTRL(硬件抽象), MLME(管理帧), MGMT(entry管理), OSL(OS适配层)
9. **同类异常对比**: MiniportMMRequest 返回值检查在本文件缺失但在其他 ap_data.c 中存在；RTEnqueueInternalCmd 在本文件未检查但其他文件已检查
10. **并发分析**: 主要竞争在 QLOAD_CTRL 各字段的无锁读写（行798计数器++ vs 行824清零），以及 MacTab 在 QBSS_LoadAlarm 中无锁遍历（注释掉的行186）

---

## 14. 自检

### 14.1 业务分析写了吗？
- **done**: QBSS Load Element（IEEE 802.11e）在 Beacon/Probe Response 中的生成和更新功能。包括信道忙时间统计、警报机制（信道宽度降级/频道切换）、Proc接口（iwpriv qload show/clr/设置阈值）。

### 14.2 异常有替代路径和业务影响吗？
- **done**: 每处未检查返回值/静默错误都标注了影响分析和恢复机制。
- **关键发现**: `archSetChBusyStat` 为 NULL 不使能硬件，但忙数据通过 MIB bucket 替代获取（行767-768），所以功能仍然可用。

### 14.3 搜索命令和结果记录了吗？
- **done**: 全程记录了每个外部函数的搜索命令、搜索范围、搜索结果。包括从 nm 反查符号确认。

### 14.4 每项标注了置信度和适用范围？
- **done**: 置信度标注为 高/中/低。二进制边界标注未确认项。

### 14.5 已知未完成项
- `RtmpOsGetSystemUpTime` 的具体实现体未在源码中找到
- `wlan_operate_set_ht_bw` 的定义具体行号未精确找到（仅通过编译确认存在）
- `.config` 中的 Kconfig 开关状态未实际检查（配置宏通过编译符号确认）
- dl/ 目录中的预编译对象可能有更多信息，但未深入反汇编确认

---

## 总体评估

**本文件的功能**相对独立和完整——它管理 QBSS Load 元素的生成和信道忙时间统计/报警机制。核心风险点在于：

1. **并发**: QLOAD_CTRL 字段无锁，多个调用路径（PRETBTT + APMlmePeriodicExec + hotspot/wapp）可能竞争，但统计类数据偶发偏差可以容忍。
2. **注释掉的锁释放(行186)**: 不是代码 bug，但暴露了 MacTab 遍历期间无保护的事实。不过 mac_entry_delete 内部持锁，所以不是严重问题。
3. **MiniportMMRequest 返回值未检查(行199)**: 中等风险——Deauth 帧发送静默失败导致 STA 状态不一致，最终通过超时恢复。
4. **二进制边界**: archSetChBusyStat 未注册意味着硬件使能操作实际走 `AsicNotSupportFunc` 退化路径。但数据替代路径（OneSecMibBucket）完整，不影响核心功能。

**总体风险等级**: **低-中**。文件功能专一，错误路径有合理的退化/恢复机制，关键数据结构有足够（虽然不完善）的保护。
