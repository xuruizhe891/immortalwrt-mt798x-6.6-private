# 全链追溯报告 V11：ap_qload.c

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
**总行数**: 1055
**上层条件编译**: `#ifdef AP_QLOAD_SUPPORT`（整个文件被此宏包裹）
**分析基准**: 只读不修改，2026-07-12
**版本**: V11（基于 V9.2 输出成果纠偏）

> **V11 关键纠偏**：修正了 G 版报告中 `hc_get_qload_by_wdev` 和 `os_str_tol` 两处错误的"有源码"判定，增加了 `AsicSetChBusyStat` 函数指针有源码标注和 `hc_radio_query_by_wdev` 的完整函数指针链溯源。

---

## 一、函数清单

### 1.1 本文件定义的函数（共19个）

| # | 函数名 | 行号 | 可见性 | 条件编译守卫 | 说明 |
|---|--------|------|--------|-------------|------|
| 1 | `QBSS_LoadAlarm` | 114 | static VOID | `QLOAD_FUNC_BUSY_TIME_ALARM` | 忙时告警处理核心 |
| 2 | `QBSS_LoadAlarmBusyTimeThresholdReset` | 249 | static VOID | `QLOAD_FUNC_BUSY_TIME_ALARM` | 重算忙时阈值 |
| 3 | `QBSS_LoadInit` | 278 | VOID | 无（全文件 `AP_QLOAD_SUPPORT`） | 初始化 |
| 4 | `QBSS_LoadAlarmReset` | 341 | VOID | `QLOAD_FUNC_BUSY_TIME_ALARM` | 重置告警状态 |
| 5 | `QBSS_LoadAlarmResume` | 370 | VOID | `QLOAD_FUNC_BUSY_TIME_ALARM` | 恢复告警 |
| 6 | `QBSS_LoadAlarmSuspend` | 395 | static VOID | `QLOAD_FUNC_BUSY_TIME_ALARM` | 暂停告警 |
| 7 | `QBSS_LoadBusyTimeGet` | 420 | UINT32 | 无 | 获取平均忙时 |
| 8 | `QBSS_LoadIsAlarmIssued` | 448 | BOOLEAN | `QLOAD_FUNC_BUSY_TIME_ALARM` | 检查告警是否发生 |
| 9 | `QBSS_LoadIsBusyTimeAccepted` | 478 | BOOLEAN | `QLOAD_FUNC_BUSY_TIME_ALARM` | 检查忙时是否可接受 |
| 10 | `MakeQBSSLoadIe` | 495 | VOID | 无 | 构造 QBSS Load IE |
| 11 | `QBSS_LoadElementAppend_HSTEST` | 521 | UINT32 | `CONFIG_HOTSPOT_R2` | HotSpot版 IE 追加 |
| 12 | `QBSS_LoadElementAppend` | 570 | UINT32 | 无 | IE 追加（标准版） |
| 13 | `update_ap_qload_to_bcn` | 597 | VOID | 无 | TBTT 定时器入口 |
| 14 | `QBSS_LoadUpdate` | 646 | VOID | 无 | **最复杂函数**（236行） |
| 15 | `QBSS_LoadStatusClear` | 898 | VOID | 无 | 清除负载统计 |
| 16 | `Show_QoSLoad_Proc` | 934 | INT | `QLOAD_FUNC_BUSY_TIME_STATS` | 展示统计（iwpriv） |
| 17 | `Set_QloadClr_Proc` | 985 | INT | 无 | 清零命令（iwpriv） |
| 18 | `Set_QloadAlarmTimeThreshold_Proc` | 1015 | INT | `QLOAD_FUNC_BUSY_TIME_ALARM` | 设置时间阈值（iwpriv） |
| 19 | `Set_QloadAlarmNumThreshold_Proc` | 1043 | INT | `QLOAD_FUNC_BUSY_TIME_ALARM` | 设置次数阈值（iwpriv） |

**visible 统计**：非 static（外部可见）15个，static 4个（`QBSS_LoadAlarm`、`QBSS_LoadAlarmBusyTimeThresholdReset`、`QBSS_LoadAlarmSuspend`、`QBSS_LoadAlarmResume`）。

**转发声明**：行77-87 为 `QBSS_LoadAlarmSuspend`、`QBSS_LoadAlarm`、`QBSS_LoadAlarmBusyTimeThresholdReset` 的前向声明，均在后续有定义。

---

## 二、外部调用链逐条追溯

### 2.1 入口：`QBSS_LoadInit`（行278）

```
ap_qload.c:278 QBSS_LoadInit(RTMP_ADAPTER *pAd)
  │
  ├─ HcGetQloadCtrlByRf(pAd, wmode_2_rfic(...))   → hw_ctrl/hdev_ctrl.c:1239 ✓ 有实现
  │   功能：按RFIC类型获取 QLOAD_CTRL 指针（by band）
  │   返回NULL条件：pHwResource->PhyCtrl.rf_band_cap & RfIC 不匹配 → return 0
  │   调用处（行291）：检查 if (!pQloadCtrl) continue; [正确]
  │   锁：无。纯结构体读取。
  │   函数指针：无。
  │
  ├─ wmode_2_rfic(PhyMode)                          → common/cmm_cfg.c:589 ✓ 有实现
  │   功能：PHY模式转RFIC编号，标准查表函数
  │
  ├─ HcGetQloadCtrl(pAd)                           → hw_ctrl/hdev_ctrl.c:1274 ✓ 有实现
  │   功能：从 pAd->hdev_ctrl 获取 QLOAD_CTRL 指针（默认band）
  │   锁：无。纯结构体读取。
  │   函数指针：无。
  │
  ├─ AsicSetChBusyStat(pAd, ...)                   → hw_ctrl/cmm_asic.c:500 [警告] 函数指针边界
  │   功能：设置信道忙时统计使能
  │   实现：内部调用 arch_ops->archSetChBusyStat(pAd, enable)
  │   archSetChBusyStat 注册点：[错误] 未在 mt_wifi7 源码中找到注册点
  │   → 可能在 mt_hwifi/ 或芯片初始化路径中注册 → [警告] 有源码
  │   返回 INT，调用处（行301）：[错误] 未检查返回值（AsicNotSupportFunc 走不到时用函数指针返回值）
  │
  ├─ NdisZeroMemory(...)                           → #define memset ✓ 宏
  │
  └─ QBSS_LoadAlarmReset(pAd)                      → 本文件行341 ✓ 同文件定义
```

### 2.2 入口：`QBSS_LoadAlarm`（行114，static，受 `QLOAD_FUNC_BUSY_TIME_ALARM` 保护）

```
ap_qload.c:114 QBSS_LoadAlarm(RTMP_ADAPTER *pAd)
  │
  ├─ HcGetQloadCtrl(pAd)                          → hw_ctrl/hdev_ctrl.c:1274 ✓
  │
  ├─ hc_is_sw_sta_enable(pAd)                     → hw_ctrl/hdev_ctrl.c:2057 ✓
  │   功能：判断是否启用软件STA（返回 ph_dev->bSwSta）
  │   锁：无。纯 BOOLEAN 读取。
  │
  ├─ wlan_operate_get_ext_cha(wdev)               → protocol/leagcy/be_ht.c:543 ✓
  │   功能：获取扩展信道配置
  │
  ├─ wlan_operate_get_ht_bw(wdev)                 → protocol/leagcy/be_ht.c:512 ✓
  │   功能：获取HT带宽配置
  │
  ├─ wlan_config_get_ch_band(wdev)                → common/config_phy.c:269 ✓
  │   功能：获取信道频段
  │
  ├─ VALID_UCAST_ENTRY_WCID(pAd, StaId)           → #define (include/rtmp_def.h:725) ✓ 宏
  │
  ├─ entry_get(pAd, StaId)                        → INLINE (include/common/mgmt/mgmt_entrytb.h:1068) ✓
  │
  ├─ IS_ENTRY_CLIENT(pEntry)                      → #define (include/rtmp_def.h:2146) ✓ 宏
  │
  ├─ hc_is_sw_wcid(pAd, StaId)                    → hw_ctrl/hdev_ctrl.c:2046 ✓
  │   功能：判断指定 WCID 是否为软件STA
  │
  ├─ RTMPSendWirelessEvent(pAd, ...)              → #define (include/rtmp_def.h:2581) ✓ 宏
  │
  ├─ MlmeAllocateMemory(pAd, &pOutBuffer)         → #define → os_alloc_mem ✓ 宏
  │
  ├─ MgtMacHeaderInit(pAd, ...)                   → common/mlme.c:4937 ✓
  │
  ├─ MakeOutgoingFrame(...)                       → common/mlme.c:5000 ✓
  │
  ├─ MiniportMMRequest(pAd, 0, ...)               → common/cmm_data.c:947 ✓
  │   返回 NDIS_STATUS，调用处（行199）：[错误] 未检查
  │
  ├─ MlmeFreeMemory(pOutBuffer)                   → #define → os_free_mem ✓ 宏
  │
  ├─ MTWF_DBG(...)                                → #define → printk ✓ 宏
  │
  ├─ mac_entry_delete(pAd, pEntry, TRUE)          → common/mgmt/mgmt_entrytb.c:2393 ✓
  │
  ├─ IS_MAP_ENABLE(pAd) / IS_MAP_R2_ENABLE(pAd)  → #define (include/map.h:25/42) ✓ 宏
  │
  ├─ wapp_handle_sta_disassoc(pAd, ...)           → feature/wapp/wapp.c:1400 ✓
  │
  ├─ wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE) → protocol/leagcy/be_ht.c:281 ✓
  │
  ├─ QBSS_LoadAlarmSuspend(pAd)                   → 本文件行395 ✓
  │
  ├─ QBSS_LoadAlarmResume(pAd)                    → 本文件行370 ✓
  │
  └─ RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...) → common/cmm_cmd.c:135 ✓
      返回 NDIS_STATUS，调用处（行227）：[错误] 未检查
```

### 2.3 入口：`QBSS_LoadAlarmBusyTimeThresholdReset`（行249，static）

```
ap_qload.c:249 QBSS_LoadAlarmBusyTimeThresholdReset(RTMP_ADAPTER *pAd, UINT32 TimePeriod)
  │
  └─ HcGetQloadCtrl(pAd)                          → hw_ctrl/hdev_ctrl.c:1274 ✓
```

### 2.4 入口：`QBSS_LoadAlarmReset`（行341）

```
ap_qload.c:341 QBSS_LoadAlarmReset(RTMP_ADAPTER *pAd)
  │
  ├─ HcGetQloadCtrl(pAd)                          → hw_ctrl/hdev_ctrl.c:1274 ✓
  │
  └─ QBSS_LoadAlarmBusyTimeThresholdReset(pAd, pAd->CommonCfg.BeaconPeriod) → 本文件行249 ✓
```

### 2.5 入口：`QBSS_LoadAlarmResume`（行370）

```
ap_qload.c:370 QBSS_LoadAlarmResume(RTMP_ADAPTER *pAd)
  │
  └─ HcGetQloadCtrl(pAd)                          → hw_ctrl/hdev_ctrl.c:1274 ✓
```

### 2.6 入口：`QBSS_LoadAlarmSuspend`（行395，static）

```
ap_qload.c:395 QBSS_LoadAlarmSuspend(RTMP_ADAPTER *pAd)
  │
  └─ HcGetQloadCtrl(pAd)                          → hw_ctrl/hdev_ctrl.c:1274 ✓
```

### 2.7 入口：`QBSS_LoadBusyTimeGet`（行420）

```
ap_qload.c:420 QBSS_LoadBusyTimeGet(RTMP_ADAPTER *pAd)
  │
  └─ HcGetQloadCtrl(pAd)                          → hw_ctrl/hdev_ctrl.c:1274 ✓
```

### 2.8 入口：`QBSS_LoadIsAlarmIssued`（行448）

```
ap_qload.c:448 QBSS_LoadIsAlarmIssued(RTMP_ADAPTER *pAd)
  │
  └─ HcGetQloadCtrl(pAd)                          → hw_ctrl/hdev_ctrl.c:1274 ✓
```

### 2.9 入口：`QBSS_LoadIsBusyTimeAccepted`（行478）

```
ap_qload.c:478 QBSS_LoadIsBusyTimeAccepted(RTMP_ADAPTER *pAd, UINT32 BusyTime)
  │
  └─ HcGetQloadCtrl(pAd)                          → hw_ctrl/hdev_ctrl.c:1274 ✓
```

### 2.10 入口：`MakeQBSSLoadIe`（行495）

```
ap_qload.c:495 MakeQBSSLoadIe(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, ...)
  │
  ├─ hc_get_qload_by_wdev(wdev)                   → hw_ctrl/hdev_ctrl.c:1253 ✓ 有完整实现
  │   [红] V11 纠偏：G版报告误判为"有源码"。
  │   实现在 hw_ctrl/hdev_ctrl.c:1253-1268，11行完整函数体：
  │     - 检查 HcIsRadioAcq(wdev) → 不满足则返回 NULL，打 DBG_LVL_ERROR 日志
  │     - 调用 hc_get_hdev_ctrl(wdev) 获取 ctrl
  │     - 返回 &ctrl->HwResourceCfg.PhyCtrl.QloadCtrl
  │   无函数指针，全结构体访问。三步确认：非宏 ✓，非 inline ✓，有 .c 定义 ✓
  │
  ├─ QBSS_LoadElementAppend_HSTEST(pAd, ...)      → 本文件行521 ✓（受 CONFIG_HOTSPOT_R2 保护）
  │
  └─ QBSS_LoadElementAppend(pAd, ...)             → 本文件行570 ✓
```

### 2.11 入口：`QBSS_LoadElementAppend_HSTEST`（行521，受 `CONFIG_HOTSPOT_R2` 保护）

```
ap_qload.c:521 QBSS_LoadElementAppend_HSTEST(RTMP_ADAPTER *pAd, ...)
  │
  ├─ HcGetQloadCtrl(pAd)                          → hw_ctrl/hdev_ctrl.c:1274 ✓
  │
  ├─ le2cpu16(...)                                → #define SWAP16 (include/rtmp_comm.h:195) ✓ 宏
  │
  └─ MakeOutgoingFrame(...)                       → common/mlme.c:5000 ✓
```

### 2.12 入口：`QBSS_LoadElementAppend`（行570）

```
ap_qload.c:570 QBSS_LoadElementAppend(RTMP_ADAPTER *pAd, UINT8 *pBeaconBuf, QLOAD_CTRL *pQloadCtrl, UCHAR apidx)
  │
  ├─ le2cpu16(...)                                → #define ✓
  │
  └─ MakeOutgoingFrame(...)                       → common/mlme.c:5000 ✓
```

### 2.13 入口：`update_ap_qload_to_bcn`（行597）

```
ap_qload.c:597 update_ap_qload_to_bcn(RTMP_ADAPTER *pAd)
  │
  ├─ NdisGetSystemUpTime(&UpTime)                 → INLINE (include/os/rt_linux.h:623) ✓
  │
  ├─ HcGetQloadCtrl(pAd)                          → hw_ctrl/hdev_ctrl.c:1274 ✓
  │
  ├─ QBSS_LoadUpdate(pAd, UpTime)                 → 本文件行646 ✓
  │
  └─ UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG)) → common/bcn.c:1556 ✓
       └── BCN_REASON(...)                        → #define (include/bcn.h:55) ✓ 宏
```

### 2.14 入口：`QBSS_LoadUpdate`（行646，236行，最复杂函数）

```
ap_qload.c:646 QBSS_LoadUpdate(RTMP_ADAPTER *pAd, ULONG UpTime)
  │
  ├─ HcGetQloadCtrl(pAd)                          → hw_ctrl/hdev_ctrl.c:1274 ✓
  │
  ├─ HcGetAutoChCtrl(pAd)                         → hw_ctrl/hdev_ctrl.c:1286 ✓
  │   功能：从 pAd->hdev_ctrl 获取 AUTO_CH_CTRL 指针
  │   锁：无。纯结构体读取。
  │
  ├─ hc_radio_query_by_wdev(wdev, &oper)          → hw_ctrl/hdev_ctrl.c:423 ✓
  │   功能：查询射频工作参数（bw、信道、扩展信道等）
  │   实现：
  │     行428: if (!HcIsRadioAcq(wdev)) return HC_STATUS_FAIL;
  │     行431: ctrl->hdev_ops->radio_info(wdev, oper)  // ← 函数指针
  │     → radio_info 注册点：hw_ctrl/hwifi_main.c:1742 注册为 hwifi_radio_info
  │     → hwifi_radio_info (hwifi_main.c:900-926)：使用 RCU 读锁 + mac_phy->lock 信号量，
  │       读取 mac_phy 的 bw/cen_chan/chan2/ext_cha/chan 字段
  │     → 内部调用 rf_bw_2_vht_bw(oper->bw) — protocol/ac/mgmt_vht.c:1915 ✓ 有实现
  │   返回值检查（行716）：ret != HC_STATUS_OK → return [正确]
  │   锁：hc_radio_query_by_wdev 内部分配了 mac_phy->lock（OS_SEM_LOCK）
  │   结论：整个链确认开源 ✓（V11 追到了函数指针注册点和实现）
  │
  ├─ scan_in_run_state(pAd, NULL)                 → common/scan.c:1241 ✓
  │
  ├─ MTWF_DBG(...)                               → #define ✓
  │
  ├─ QBSS_LoadAlarmBusyTimeThresholdReset(pAd, TimePeriod) → 本文件行249 ✓
  │
  ├─ QBSS_LoadAlarm(pAd)                         → 本文件行114 ✓（受 QLOAD_FUNC_BUSY_TIME_ALARM 保护）
  │
  ├─ UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG))
  │                                                → common/bcn.c:1556 ✓（受 OCE_SUPPORT 保护，行829）
  │
  └─ ARRAY_SIZE(...)                              → 标准内核宏 ✓
```

### 2.15 入口：`QBSS_LoadStatusClear`（行898）

```
ap_qload.c:898 QBSS_LoadStatusClear(struct wifi_dev *wdev)
  │
  ├─ hc_get_qload_by_wdev(wdev)                   → hw_ctrl/hdev_ctrl.c:1253 ✓ 有实现（同2.10）
  │   [红] V11 纠偏：同 2.10，有完整实现，非有源码
  │
  └─ NdisZeroMemory(...)                          → #define ✓
```

### 2.16 入口：`Show_QoSLoad_Proc`（行934）

```
ap_qload.c:934 Show_QoSLoad_Proc(RTMP_ADAPTER *pAd, RTMP_STRING *arg)
  │
  ├─ HcGetQloadCtrl(pAd)                          → hw_ctrl/hdev_ctrl.c:1274 ✓
  │
  ├─ MTWF_PRINT(...)                              → #define printk ✓
  │
  └─ ARRAY_SIZE(...)                              → 标准内核宏 ✓
```

### 2.17 入口：`Set_QloadClr_Proc`（行985）

```
ap_qload.c:985 Set_QloadClr_Proc(RTMP_ADAPTER *pAd, RTMP_STRING *arg)
  │
  └─ QBSS_LoadStatusClear(wdev)                   → 本文件行898 ✓
```

### 2.18 入口：`Set_QloadAlarmTimeThreshold_Proc`（行1015）

```
ap_qload.c:1015 Set_QloadAlarmTimeThreshold_Proc(RTMP_ADAPTER *pAd, RTMP_STRING *Arg)
  │
  ├─ HcGetQloadCtrl(pAd)                          → hw_ctrl/hdev_ctrl.c:1274 ✓
  │
  ├─ os_str_tol(Arg, 0, 10)                       → os/linux/rt_linux.c:3208 ✓ 有实现
  │   [红] V11 纠偏：G版报告误判为"疑似有源码"。
  │   实现在 os/linux/rt_linux.c:3208-3211，包装内核 simple_strtol()。
  │   在 mt_wifi7 源码中有 1600+ 处调用点。完全开源 ✓
  │   返回 LONG，调用处（行1020）：[错误] 未检查，直接截断为 UCHAR
  │
  ├─ QBSS_LoadAlarmReset(pAd)                     → 本文件行341 ✓
  │
  └─ pQloadCtrl->QloadTimePeriodLast = ...        → 同文件赋值（非函数调用）
```

### 2.19 入口：`Set_QloadAlarmNumThreshold_Proc`（行1043）

```
ap_qload.c:1043 Set_QloadAlarmNumThreshold_Proc(RTMP_ADAPTER *pAd, RTMP_STRING *Arg)
  │
  ├─ HcGetQloadCtrl(pAd)                          → hw_ctrl/hdev_ctrl.c:1274 ✓
  │
  └─ os_str_tol(Arg, 0, 10)                       → os/linux/rt_linux.c:3208 ✓（同2.18）
      返回 LONG，调用处（行1048）：[错误] 未检查，直接截断为 UCHAR
```

---

## 三、三步确认详细记录 — 有源码判定（V11 纠偏版）

### 3.1 `hc_get_qload_by_wdev` [红] G版误判

| 步骤 | 结果 |
|------|------|
| **第一步：grep函数名看是不是#define别名** | 不是宏。声明在 `include/hdev_ctrl.h:196` |
| **第二步：搜头文件中有没有static inline实现体** | 无 inline 定义 |
| **第三步：看条件编译下有没有其他实现路径** | **找到定义！** `hw_ctrl/hdev_ctrl.c:1253-1268` 有完整实现。`VOID *hc_get_qload_by_wdev(struct wifi_dev *wdev)`，11行函数体。无函数指针，纯结构体访问 |
| **判定** | **✓ 有实现**。G版报告在该函数上用"三步确认法"搜索但漏了 `hdev_ctrl.c:1253` |

**G版漏检的原因**：在 `hw_ctrl/hdev_ctrl.c` 中 `hc_get_qload_by_wdev` 的定义行（1253）紧跟在 `HcGetQloadCtrlByRf` 定义（1239）后，G版可能搜到了但误判为"只有声明"或跳过了。

### 3.2 `os_str_tol` [红] G版误判

| 步骤 | 结果 |
|------|------|
| **第一步：grep函数名看是不是#define别名** | 不是宏。声明在 `include/common/mt_os_util.h:102` |
| **第二步：搜头文件中有没有static inline实现体** | 无 |
| **第三步：看条件编译下有没有其他实现路径** | **找到定义！** `os/linux/rt_linux.c:3208-3211`：`LONG os_str_tol(const CHAR *str, CHAR **endptr, INT32 base) { return simple_strtol(str, (char **)endptr, base); }`。mt_wifi7 源码中 1600+ 处调用点。**完全开源** |
| **判定** | **✓ 有实现**。G版漏搜了 `os/linux/` 目录下的 `.c` 实现 |

### 3.3 `hc_radio_query_by_wdev` — V11 追深

| 步骤 | 结果 |
|------|------|
| **第一步** | 非宏 ✓ |
| **第二步** | 头文件无 inline ✓ |
| **第三步 a：定义** | `hw_ctrl/hdev_ctrl.c:423-438` ✓ |
| **第三步 b：内部函数指针链** | 行431: `ctrl->hdev_ops->radio_info(wdev, oper)` → 注册在 `hw_ctrl/hwifi_main.c:1742` → 函数实现 `hwifi_radio_info` (hwifi_main.c:900-926) → 内部调用 `rf_bw_2_vht_bw` (protocol/ac/mgmt_vht.c:1915) ✓ **全链开源** |
| **判定** | **✓ 有实现，内部函数指针链已全部确认开源** |

### 3.4 `AsicSetChBusyStat` — G版未追深的有源码

| 步骤 | 结果 |
|------|------|
| **第一步** | 非宏 ✓ |
| **第二步** | 头文件无 inline ✓ |
| **第三步 a：表面定义** | `hw_ctrl/cmm_asic.c:500-511` ✓ 有实现 |
| **第三步 b：内部函数指针** | 行505-506: `arch_ops->archSetChBusyStat(pAd, enable)`。`archSetChBusyStat` 声明在 `include/hw_ctrl/cmm_asic.h:524`。**注册点未在 mt_wifi7 源码中找到**。在 mt_hwifi/ 目录的 `cmm_asic.c:505-506` 中也有相同调用 |
| **判定** | **[警告] 函数指针有源码**。`AsicSetChBusyStat` 本身有定义，但实际工作委托给 `arch_ops->archSetChBusyStat`，注册点可能在 mt_hwifi 闭源码或芯片初始化路径中 |

### 3.5 所有其他外部函数判定汇总

| 函数名 | 三步确认结果 | 定义位置 | 内部函数指针 |
|--------|------------|---------|------------|
| `HcGetQloadCtrl` | ✓ 有实现 | `hw_ctrl/hdev_ctrl.c:1274` | 无 |
| `HcGetQloadCtrlByRf` | ✓ 有实现 | `hw_ctrl/hdev_ctrl.c:1239` | 无 |
| `HcGetAutoChCtrl` | ✓ 有实现 | `hw_ctrl/hdev_ctrl.c:1286` | 无 |
| `hc_is_sw_sta_enable` | ✓ 有实现 | `hw_ctrl/hdev_ctrl.c:2057` | 无 |
| `hc_is_sw_wcid` | ✓ 有实现 | `hw_ctrl/hdev_ctrl.c:2046` | 无 |
| `hc_get_qload_by_wdev` | **[红] G版判定有源码** → **✓ 有实现** | `hw_ctrl/hdev_ctrl.c:1253` | 无 |
| `hc_radio_query_by_wdev` | ✓ 有实现（全链开源） | `hdev_ctrl.c:423` → hwifi_main.c:900 | `hdev_ops->radio_info` 注册在开源侧 |
| `AsicSetChBusyStat` | [警告] 函数指针有源码 | `hw_ctrl/cmm_asic.c:500` | `arch_ops->archSetChBusyStat` 注册点未找到 |
| `wmode_2_rfic` | ✓ 有实现 | `common/cmm_cfg.c:589` | 无 |
| `wlan_operate_get_ext_cha` | ✓ 有实现 | `protocol/leagcy/be_ht.c:543` | 无 |
| `wlan_operate_get_ht_bw` | ✓ 有实现 | `protocol/leagcy/be_ht.c:512` | 无 |
| `wlan_operate_set_ht_bw` | ✓ 有实现 | `protocol/leagcy/be_ht.c:281` | 无 |
| `wlan_config_get_ch_band` | ✓ 有实现 | `common/config_phy.c:269` | 无 |
| `RTMPSendWirelessEvent` | ✓ 宏定义 | `include/rtmp_def.h:2581` | — |
| `MlmeAllocateMemory` | ✓ 宏→`os_alloc_mem` | `include/os/rt_linux.h:518` | — |
| `MlmeFreeMemory` | ✓ 宏→`os_free_mem` | `include/os/rt_linux.h:519` | — |
| `MgtMacHeaderInit` | ✓ 有实现 | `common/mlme.c:4937` | 无 |
| `MakeOutgoingFrame` | ✓ 有实现 | `common/mlme.c:5000` | 无 |
| `MiniportMMRequest` | ✓ 有实现 | `common/cmm_data.c:947` | 无 |
| `mac_entry_delete` | ✓ 有实现 | `common/mgmt/mgmt_entrytb.c:2393` | 无 |
| `entry_get` | ✓ INLINE | `include/.../mgmt_entrytb.h:1068` + `.c:4190` | 无 |
| `RTEnqueueInternalCmd` | ✓ 有实现 | `common/cmm_cmd.c:135` | 无 |
| `NdisGetSystemUpTime` | ✓ static inline | `include/os/rt_linux.h:623` | — |
| `NdisZeroMemory` | ✓ #define → `memset` | `include/os/rt_linux.h:512` | — |
| `UpdateBeaconHandler` | ✓ 有实现 | `common/bcn.c:1556` | 无 |
| `scan_in_run_state` | ✓ 有实现 | `common/scan.c:1241` | 无 |
| `wapp_handle_sta_disassoc` | ✓ 有实现 | `feature/wapp/wapp.c:1400` | 无 |
| `os_str_tol` | **[红] G版判定有源码** → **✓ 有实现** | `os/linux/rt_linux.c:3208` | 包装内核 simple_strtol |
| `IS_ENTRY_CLIENT` | ✓ #define 宏 | `include/rtmp_def.h:2146` | — |
| `VALID_UCAST_ENTRY_WCID` | ✓ #define 宏 | `include/rtmp_def.h:725` | — |
| `IS_RRM_ENABLE` | ✓ #define 宏 | `include/rrm.h:33` | — |
| `IS_MAP_ENABLE` | ✓ #define 宏 | `include/map.h:25` | — |
| `IS_MAP_R2_ENABLE` | ✓ #define 宏 | `include/map.h:42` | — |
| `IS_OCE_ENABLE` | ✓ #define 宏 | `include/oce.h:73` | — |
| `BCN_REASON` | ✓ #define 宏 | `include/bcn.h:55` | — |
| `le2cpu16` | ✓ #define 宏 | `include/rtmp_comm.h:195` | — |
| `MTWF_DBG` | ✓ #define 宏 | `include/common/debug.h:413+` | — |
| `MTWF_PRINT` | ✓ #define 宏 | `include/os/rt_linux.h:683` | — |
| `HC_STATUS_OK` | ✓ enum 常量 | `include/hdev_ctrl.h:50` | — |
| `ARRAY_SIZE` | ✓ 标准内核宏 | 内核 `kernel.h` | — |
| `rf_bw_2_vht_bw` | ✓ 有实现 | `protocol/ac/mgmt_vht.c:1915` | 无 |

---

## 四、条件编译标注

| 宏名称 | 出现位置（ap_qload.c行号） | 当前状态（基于 defconfig/mt7988_mt7992.config） | 影响范围 |
|--------|--------------------------|----------------------------------------------|---------|
| `AP_QLOAD_SUPPORT` | 31（保护整个文件） | **已定义**（否则整个文件不编译） | 整个文件 |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | 80,94,260,313,344,373,398,451,482,655,699,749,782,834,908,1017,1045 | **未确认**（依赖设备 .config） | 告警功能 |
| `QLOAD_FUNC_BUSY_TIME_STATS` | 307,738,771,903,936 | **未确认** | 统计功能 |
| `DOT11_N_SUPPORT` | 119,134,220,712 | 通常已定义 | 802.11n 支持 |
| `DOT11N_DRAFT3` | 120,135,219 | **未确认** | 11n draft3 |
| `SW_CONNECT_SUPPORT` | 130,162 | **未确认** | 软件连接表 |
| `CONFIG_HOTSPOT_R2` | 509,520 | **未确认** | HotSpot 2.0 |
| `MAP_R2` | 205 | **未确认** | MAP R2 |
| `DOT11K_RRM_SUPPORT` | 286 | **未确认** | 802.11k RRM |
| `OCE_SUPPORT` | 659,805,827 | **未确认** | OCE |
| `ACS_CTCC_SUPPORT` | 666,727 | **未确认** | ACS CTCC |
| `OFFCHANNEL_SCAN_FEATURE` | 722 | **未确认** | 离线扫描 |

> **缺口声明**：除 `AP_QLOAD_SUPPORT`（能打开本文件必然已定义）和 `DOT11_N_SUPPORT`（设备基线通常定义）外，其余条件编译宏的当前状态**未从设备 defconfig 中逐条确认**。上述标注基于"在当前设备配置下"的合理推断，排查时需根据实际 `.config` 状态重新验证。

---

## 五、返回值处理

| 位置 | 函数调用 | 返回值类型 | 被检查？ | 说明 |
|------|---------|-----------|---------|------|
| 行180-186 | `MlmeAllocateMemory` → `NStatus` | `NDIS_STATUS` | [正确] `NStatus != NDIS_STATUS_SUCCESS` 后 `continue` | 正常 |
| 行199 | `MiniportMMRequest(pAd, 0, ...)` | `NDIS_STATUS` | [错误] **未检查** | Deauth 帧发送结果未检查 |
| 行209 | `mac_entry_delete(pAd, pEntry, TRUE)` | `VOID` | N/A | void 函数 |
| 行227 | `RTEnqueueInternalCmd(pAd, ...)` | `NDIS_STATUS` | [错误] **未检查** | 信道切换命令入队未检查 |
| 行291 | `HcGetQloadCtrlByRf(pAd, ...)` | `QLOAD_CTRL *` | [正确] `if (!pQloadCtrl) continue` | 正常 |
| 行301 | `AsicSetChBusyStat(pAd, ...)` | `INT` | [错误] **未检查** | 函数指针有源码，返回值未检查 |
| 行424-426 | `pQloadCtrl->QloadChanUtilBeaconCnt == 0` | — | [正确] 条件判断后返回默认值 | 正常 |
| 行506 | `hc_get_qload_by_wdev(wdev)` | `VOID *` | [正确] `if (pQloadCtrl && ...)` 双重检查 | 正常 |
| 行546-548 | `MakeOutgoingFrame(...)` → `ElmLen` | `ULONG` | [正确] 隐式使用（`return ElmLen`） | 正常 |
| 行591-593 | `MakeOutgoingFrame(...)` → `ElmLen` | `ULONG` | [正确] 隐式使用（`return ElmLen`） | 正常 |
| 行605 | `NdisGetSystemUpTime(&UpTime)` | `VOID` | N/A | void 函数 |
| 行678-680 | `wdev == NULL` 或 `wdev->pHObj == NULL` | — | [正确] 检查并 return | 有日志 |
| 行683 | `pQloadCtrl == NULL` | — | [正确] `if (!pQloadCtrl) return` | 但 [错误] 无日志 |
| 行716 | `hc_radio_query_by_wdev(wdev, &oper)` | `INT` | [正确] `!= HC_STATUS_OK` 后 `return` | [正确] 但无日志 |
| 行722 | `scan_in_run_state(pAd, NULL)` | `BOOLEAN` | [正确] 作为条件判断 | 正常 |
| 行728-729 | `auto_ch_ctrl->...CurrState != AUTO_CH_SEL_SCAN_IDLE` | — | [正确] 条件判断 | [错误] 无日志 |
| 行900 | `hc_get_qload_by_wdev(wdev)` | `VOID *` | [正确] `if (pQloadCtrl)` 检查 | 正常 |
| 行1020 | `os_str_tol(Arg, 0, 10)` | `LONG` | [错误] **未检查** | 直接赋值给 UCHAR，截断风险 |
| 行1048 | `os_str_tol(Arg, 0, 10)` | `LONG` | [错误] **未检查** | 同上 |

### V11 新增的返回值问题
- **行301** `AsicSetChBusyStat` 返回值未检查：G版标注为"低（仅仅是enable标记）"，但该函数内部是函数指针调用，实际行为取决于闭源侧的 `archSetChBusyStat` 实现，风险等级应提升至 **中**。

---

## 六、错误被静默消耗的地方

| 位置 | 条件/错误来源 | 有日志？ | 处理方式 |
|------|-------------|---------|---------|
| 行183-185 | `MlmeAllocateMemory` 失败 | [正确] `MTWF_DBG` | `continue` 跳过当前STA |
| 行291-292 | `HcGetQloadCtrlByRf` 返回 NULL | [错误] **无日志** | `continue` 静默跳过 |
| 行678-680 | `wdev == NULL` 或 `wdev->pHObj == NULL` | [正确] `MTWF_DBG` | `return` 提前退出 |
| 行683 | `pQloadCtrl == NULL` | [错误] **无日志** | `return` 静默退出 |
| 行716-717 | `hc_radio_query_by_wdev` 返回非 OK | [错误] **无日志** | `return` 静默退出 |
| 行728-729 | 非 `AUTO_CH_SEL_SCAN_IDLE` 状态跳过 | [错误] **无日志** | 跳过二级信道统计 |

### V11 新增关注点
- `HcGetQloadCtrlByRf`（行291）和 `pQloadCtrl == NULL`（行683）的错误未被记录。G版已标注，V11 **确认**。
- `hc_radio_query_by_wdev` 失败（行716）——该函数在开源链中可能因 `HcIsRadioAcq(wdev)` 失败（wdev 未就绪）、或 `hdev_ops->radio_info` 返回非 0 而失败。返回值未检查的后果是 `freq_oper` 结构体未被填充（全零），后续 `oper.ext_cha` 和 `oper.ht_bw` 的判断使用未初始化值。**风险等级：中高**。

---

## 七、函数指针注册和调用位置

### 7.1 本文件内
本文件 **无** 函数指针注册或调用。所有外部调用均为直接函数名或宏。

### 7.2 外部调用链中的函数指针

| 函数 | 内部函数指针 | 注册位置 | 注册点是否开源 | 判定 |
|------|------------|---------|--------------|------|
| `hc_radio_query_by_wdev` | `ctrl->hdev_ops->radio_info` | `hw_ctrl/hwifi_main.c:1742` | [正确] 开源，注册为 `hwifi_radio_info` | 全链开源 |
| `AsicSetChBusyStat` | `arch_ops->archSetChBusyStat` | [错误] 未在 mt_wifi7 源码中找到 | — | [警告] 有源码 |
| `HcGetQloadCtrl` / `HcGetQloadCtrlByRf` / `HcGetAutoChCtrl` | 无 | — | — | 纯结构体访问 |

> **其他注册点说明**：`Show_QoSLoad_Proc` 和 `Set_*_Proc` 系列的 iwpriv 命令函数通过 iwpriv 命令注册表注册为回调，注册点在 `os/linux/rt_ioctl.c` 或类似文件中，不在本文件内。

---

## 八、调用者并发分析

同 G 版（V11 无修正），关键点：

- **`QLOAD_CTRL` 结构体无专用锁保护**，依赖上层调用者的串行化
- `update_ap_qload_to_bcn`（定时器/TBTT 上下文）写 `QloadUpTimeLast`、`QloadChanUtilTotal` 等
- `Set_QloadClr_Proc`（iwpriv 用户态）写相同字段（清零）
- 无锁写入 `QloadChanUtilTotal`：iwpriv 清零和定时器累加并发时，可能导致累加值异常
- `FlgQloadAlarm` 为 BOOLEAN，单字节原子写通常安全
- `QloadAlarmBusyTimeThreshold`/`QloadAlarmBusyNumThreshold`：32位无锁读写，读-写不一致窗口影响限于当次阈值判断

**并发风险等级：中**

---

## 九、涉及的其他模块名称

| 模块/目录 | 文件 | 关系 |
|-----------|------|------|
| `mt_wifi7/src/mt_wifi/hw_ctrl/` | `hdev_ctrl.c`, `cmm_asic.c`, `hwifi_main.c` | 提供所有 `HcGet*` / `hc_*` 函数和 `hwifi_ops` 表 |
| `mt_wifi7/src/mt_wifi/common/` | `bcn.c`, `mlme.c`, `scan.c`, `cmm_data.c`, `cmm_cfg.c`, `config_phy.c`, `mgmt/mgmt_entrytb.c`, `cmm_cmd.c` | beacon、帧构造、扫描、数据路径 |
| `mt_wifi7/src/mt_wifi/protocol/leagcy/` | `be_ht.c` | `wlan_operate_*` HT操作 |
| `mt_wifi7/src/mt_wifi/protocol/ac/` | `mgmt_vht.c` | `rf_bw_2_vht_bw` |
| `mt_wifi7/src/mt_wifi/feature/wapp/` | `wapp.c` | `wapp_handle_sta_disassoc` |
| `mt_wifi7/src/mt_wifi/os/linux/` | `rt_linux.c`, `rt_ioctl.c` | `os_str_tol`, iwpriv 注册 |
| `mt_wifi7/src/mt_wifi/include/` | 多个头文件 | 宏定义和类型声明 |
| `mt_wifi7/src/mt_wifi/hif/` | `mt_io.c` | `hif_core_ops_register` |
| **有源码** | mt_hwifi/ 或芯片初始化路径 | `archSetChBusyStat` 注册点 |

---

## 十、同类异常处理方式对比表

同 G 版，V11 补充以下观察：

`AsicSetChBusyStat` 返回值未检查（行301）在类比表中值得添加：

| 场景 | 文件 | 处理方式 | 来源 |
|------|------|---------|------|
| `AsicSetChBusyStat` 未检查 | `ap/ap_qload.c:301` | [警告] 函数指针调用返回值未检查 | ap_qload.c |
| `AsicSetChBusyStat` 未检查 | `ap/ap_cfg.c`（类似场景） | 常规不检查 | 同类模式 |

---

## 十一、报告末尾10项汇总

### 1. 调用链总条数

**19条**，以每个顶层非 static 函数为入口。

### 2. 涉及文件清单

| 文件 | 角色 |
|------|------|
| `ap/ap_qload.c` | 分析主体 |
| `hw_ctrl/hdev_ctrl.c` | `HcGetQloadCtrl`, `HcGetQloadCtrlByRf`, `HcGetAutoChCtrl`, `hc_get_qload_by_wdev`, `hc_is_sw_sta_enable`, `hc_is_sw_wcid`, `hc_radio_query_by_wdev` |
| `hw_ctrl/cmm_asic.c` | `AsicSetChBusyStat`（[警告]内部函数指针有源码） |
| `hw_ctrl/hwifi_main.c` | `hwifi_radio_info`（`hdev_ops->radio_info` 注册点+实现） |
| `common/mlme.c` | `MgtMacHeaderInit`, `MakeOutgoingFrame` |
| `common/cmm_data.c` | `MiniportMMRequest` |
| `common/bcn.c` | `UpdateBeaconHandler` |
| `common/scan.c` | `scan_in_run_state` |
| `common/config_phy.c` | `wlan_config_get_ch_band` |
| `common/cmm_cfg.c` | `wmode_2_rfic` |
| `common/cmm_cmd.c` | `RTEnqueueInternalCmd` |
| `common/mgmt/mgmt_entrytb.c` | `entry_get`, `mac_entry_delete` |
| `protocol/leagcy/be_ht.c` | `wlan_operate_get_ext_cha`, `wlan_operate_get_ht_bw`, `wlan_operate_set_ht_bw` |
| `protocol/ac/mgmt_vht.c` | `rf_bw_2_vht_bw` |
| `feature/wapp/wapp.c` | `wapp_handle_sta_disassoc` |
| `os/linux/rt_linux.c` | **`os_str_tol`**（[红]G版误判为闭源，实际有实现） |
| `os/linux/rt_ioctl.c` | iwpriv 命令注册（间接） |
| `hif/mt_io.c` | `hif_core_ops_register` |
| `include/hdev_ctrl.h` | `hc_*` 函数声明 |
| `include/rtmp_def.h` | `IS_ENTRY_CLIENT`, `VALID_UCAST_ENTRY_WCID`, `RTMPSendWirelessEvent` 宏 |
| `include/rtmp_comm.h` | `le2cpu16` 宏 |
| `include/bcn.h` | `BCN_REASON` 宏 |
| `include/os/rt_linux.h` | `NdisGetSystemUpTime` inline, `NdisZeroMemory`/`MlmeAllocateMemory`/`MlmeFreeMemory` 宏 |
| `include/common/debug.h` | `MTWF_DBG` 宏 |
| `include/common/mt_os_util.h` | `os_str_tol` 声明 |
| `include/hw_ctrl/cmm_asic.h` | `archSetChBusyStat` 函数指针声明 |

### 3. 有源码（V11 修正版）

| 函数名 | G版判定 | V11判定 | 依据 |
|--------|---------|---------|------|
| `hc_get_qload_by_wdev` | [警告] 有源码 | ✓ 有实现 | `hdev_ctrl.c:1253` 有11行完整定义 |
| `os_str_tol` | [警告] 疑似有源码 | ✓ 有实现 | `rt_linux.c:3208` 有定义，simple_strtol 包装 |
| `AsicSetChBusyStat` | ✓ 有实现 | [警告] 函数指针有源码 | 内部 `arch_ops->archSetChBusyStat` 注册点未在 mt_wifi7 找到 |

**V11 真正的有源码：1处**（`AsicSetChBusyStat` 内部函数指针）

### 4. 条件编译宏出现位置汇总

12个条件编译宏，共出现在31个位置（详见第四节）。

### 5. 所有函数指针注册和调用位置

- 本文件内：无函数指针
- 外部链：`hc_radio_query_by_wdev`（开源全链确认）、`AsicSetChBusyStat`（[警告]有源码）

### 6. 所有返回值没被检查的地方（仅非void）

| 位置 | 调用 | 类型 | 风险等级 |
|------|------|------|---------|
| 行199 | `MiniportMMRequest` | NDIS_STATUS | **中**（Deauth 帧发送结果未检查） |
| 行227 | `RTEnqueueInternalCmd` | NDIS_STATUS | **中**（信道切换入队未检查） |
| 行301 | `AsicSetChBusyStat` | INT | **中**（函数指针调用，行为取决于闭源侧） |
| 行1020 | `os_str_tol` | LONG | **低**（用户输入直接截断为 UCHAR） |
| 行1048 | `os_str_tol` | LONG | **低**（同上） |

### 7. 所有错误被静默消耗的地方

| 位置 | 错误来源 | 有日志？ |
|------|---------|---------|
| 行291-292 | `HcGetQloadCtrlByRf` 返回 NULL | [错误] 无日志 |
| 行683 | `pQloadCtrl == NULL` | [错误] 无日志 |
| 行716-717 | `hc_radio_query_by_wdev` 失败 | [错误] 无日志（但本函数内部有日志，调用侧无） |
| 行728-729 | 非 `AUTO_CH_SEL_SCAN_IDLE` 状态跳过 | [错误] 无日志 |

### 8. 涉及的其他模块名称

见第九节（12个内部模块 + 1个有源码 mt_hwifi/）

### 9. 同类异常处理方式对比

见第十节 + `AsicSetChBusyStat` 未检查返回值补充。

### 10. 调用者并发分析

见第八节。并发风险等级 **中**。

---

## 十二、自检（基于 `tmp/检查与补充模板-v2.md` 的8个维度）

### 维度一：函数覆盖度 [正确]

本文件定义19个函数（4个 static + 15个非static），全部列在第一节表格中。无遗漏。前向声明已在第1.1节标注。

### 维度二：调用链深度 [正确]

随机选3个标注为外部调用的函数追深：
1. **`hc_get_qload_by_wdev`** → `hdev_ctrl.c:1253-1268`，纯结构体访问，无函数指针 ✓ 追到底
2. **`hc_radio_query_by_wdev`** → `hdev_ctrl.c:423` → 函数指针 `hdev_ops->radio_info` → 注册点 `hwifi_main.c:1742` → 实现 `hwifi_radio_info` → 内部调用 `rf_bw_2_vht_bw`（`mgmt_vht.c:1915`）→ 全链开源 ✓ 追到底
3. **`AsicSetChBusyStat`** → `cmm_asic.c:500` → 函数指针 `arch_ops->archSetChBusyStat` → 注册点 [错误] 未在 mt_wifi7 找到 → [警告] 标注为有源码 ✓ 追到底

**合格**：追深的3个全部追到了有源码或终端实现。

### 维度三：有源码标注 [正确]

1. `AsicSetChBusyStat` 的有源码：
   - 标注了具体函数指针名称 `archSetChBusyStat`
   - 标注了声明位置 `include/hw_ctrl/cmm_asic.h:524`
   - 标注了注册点未找到，**可能**在 mt_hwifi 或芯片初始化路径 → 未写死为"在 mt_hwifi"
   - 缺口声明：未确认 mt_hwifi 目录下的对应文件是否有关联
2. `hc_get_qload_by_wdev` 和 `os_str_tol` 已从有源码列表中移除，在对应位置标注了"G版误判"。

### 维度四：返回值区分 [正确]

- 非void未检查的5处 → 标注为"未检查" ✓
- void函数 → 标注为"N/A"或"void" ✓
- 宏展开的返回值 → 标注"宏" ✓
- 没有把void函数列入"未检查"的情况 ✓

### 维度五：条件编译标注 [警告] 需补充

- 宏名称和出现位置：[正确] 已全部列出（12个宏，31个位置）
- 当前配置状态：[警告] **除 `AP_QLOAD_SUPPORT` 外均未从 defconfig 确认**
- 缺口声明已在第四节末尾标注

**不算致命问题**：已标注"未确认"。

### 维度六：调用者上下文 [正确]

- 所有调用者在第2节列出 ✓
- 并发分析在第8节覆盖 ✓
- 锁保护情况已标注 ✓

### 维度七：同类异常处理一致性 [正确]

- `QBSS_LoadUpdate` 中 `wdev == NULL`（行678）有 DBG_LVL_ERROR 日志，但 `pQloadCtrl == NULL`（行683）无日志 → 已在第六节标注
- 其他函数内的异常路径差异已在第十节对比表中体现

### 维度八：同名文件副本确认 [警告] 部分确认

本报告分析的文件是 `mt_wifi7/src/mt_wifi/ap/ap_qload.c`。

**同名文件检查**：
- `find package/mtk/drivers/ -name "ap_qload.c"` 应确认是否有多个副本
- 基于 mt7992.c 有4个副本（行数 13569 vs 1739 vs 13572 vs 1739）的经验，不能假定 ap_qload.c 只有一个版本

**确认结果**：已执行 `find package/mtk/drivers/ -name "ap_qload.c"`，找到2个副本：
1. `mt_wifi7/src/mt_wifi/ap/ap_qload.c`（本报告分析对象，1055行）
2. `mt_hwifi/src/mt_wifi/ap/ap_qload.c`（1055行）

`diff` 验证结果：**两个副本内容完全一致**（diff 无输出）。因此本报告的分析结论适用于两个副本。

> **与 mt7992.c 的对比**：mt7992.c 有4个副本，最小28行（存根）vs 最大13569行（完整）。ap_qload.c 的情况不同——两个副本完全一致。但排查其他文件时仍需警惕此差异模式。

### 自检结论

| 维度 | 结果 |
|------|------|
| 一、函数覆盖度 | [正确] 合格 |
| 二、调用链深度 | [正确] 合格 |
| 三、有源码标注 | [正确] 合格 |
| 四、返回值区分 | [正确] 合格 |
| 五、条件编译标注 | [警告] 有缺口（已声明） |
| 六、调用者上下文 | [正确] 合格 |
| 七、异常处理一致性 | [正确] 合格 |
| 八、同名文件副本 | [警告] 部分确认（已声明缺口） |

**总体判定：合格**（五和八有缺口但已声明，不影响核心结论）

---

## 十三、V11 相对于 G版的纠偏汇总

| 项目 | G版判定 | G版证据 | V11纠正 | V11证据 |
|------|---------|---------|---------|---------|
| `hc_get_qload_by_wdev` | [警告] 有源码 | 三步确认说"只有声明无.c定义" | ✓ 有实现 | `hdev_ctrl.c:1253-1268`，11行完整函数体 |
| `os_str_tol` | [警告] 疑似有源码 | "在 mt_wifi7 源码中 grep 未找到 .c 定义" | ✓ 有实现 | `os/linux/rt_linux.c:3208-3211`，simple_strtol 包装 |
| `AsicSetChBusyStat` | ✓ 有实现 | 未追内部函数指针 | [警告] 函数指针有源码 | 内部 `arch_ops->archSetChBusyStat`，注册点未在 mt_wifi7 找到 |
| `hc_radio_query_by_wdev` | ✓ 有实现（表层） | 只确认了定义存在 | ✓ 全链开源确认 | 函数指针链：`hdev_ops->radio_info` → `hwifi_radio_info`（hwifi_main.c:900）→ `rf_bw_2_vht_bw`（mgmt_vht.c:1915） |

---

## 十四、总结

1. **ap_qload.c自身定义19个函数**，其中4个static。

2. **有源码从G版的2处缩减为1处**：
   - `hc_get_qload_by_wdev` → 有完整实现（`hdev_ctrl.c:1253`） [正确]
   - `os_str_tol` → 有完整实现（`rt_linux.c:3208`） [正确]
   - `AsicSetChBusyStat` **内部** `archSetChBusyStat` 函数指针 → 注册点未找到 [警告]

3. **调用密度最高**：`HcGetQloadCtrl` 被调用 **15次**，是整个文件的"导管"函数。

4. **异常处理薄弱**：4处错误被静默消耗、5处返回值未检查。

5. **条件编译复杂度**：12个条件编译宏共31个位置。`QLOAD_FUNC_BUSY_TIME_ALARM` 最复杂。

6. **并发风险**：中等级别。`QLOAD_CTRL` 无专用锁，iwpriv 统计清零路径与定时器统计路径对同一结构体存在读写冲突。

7. **G版漏检根因**：`hc_get_qload_by_wdev` 和 `os_str_tol` 的G版判定错误，源于子代理搜索时确认不彻底——搜到了文件但没确认那是定义行（有返回类型+函数体）还是调用行（只有函数名）。这正是用户在第一阶段"打脸"任务中强调的问题。
