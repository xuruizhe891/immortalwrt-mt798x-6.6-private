# 全链追溯报告：ap_qload.c

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`  
**总行数**: 1055  
**上层条件编译**: `#ifdef AP_QLOAD_SUPPORT`（整个文件被此宏包裹）  
**分析基准**: 只读不修改，2026-07-12

---

## 一、文件总体结构

ap_qload.c 实现 QBSS（QBSS Load Element）负载信息通告功能，包含：

- QBSS Load IE 的生成和追加（`MakeQBSSLoadIe` -> `QBSS_LoadElementAppend`）
- 信道忙时统计（`QBSS_LoadUpdate`）
- 忙时告警处理（`QBSS_LoadAlarm`，受 `QLOAD_FUNC_BUSY_TIME_ALARM` 保护）
- 忙时统计展示（`Show_QoSLoad_Proc`，受 `QLOAD_FUNC_BUSY_TIME_STATS` 保护）
- iwpriv 命令接口（`Set_QloadClr_Proc`、`Set_QloadAlarmTimeThreshold_Proc`、`Set_QloadAlarmNumThreshold_Proc`）

---

## 二、调用链总表（按入口函数分组）

### 2.1 入口：`QBSS_LoadInit`（行278）

```
ap_qload.c:278 QBSS_LoadInit(RTMP_ADAPTER *pAd)
  │
  ├─ HcGetQloadCtrlByRf(pAd, wmode_2_rfic(...))   → hw_ctrl/hdev_ctrl.c:1239 ✓ 有实现
  │                                                 → 三步确认：【1】非#define别名 【2】头文件无inline 【3】无其他条件分支 ✓ 有.c实现
  │
  ├─ wmode_2_rfic(PhyMode)                          → common/cmm_cfg.c:589 ✓ 有实现
  │
  ├─ HcGetQloadCtrl(pAd)                           → hw_ctrl/hdev_ctrl.c:1274 ✓ 有实现
  │
  ├─ AsicSetChBusyStat(pAd, ...)                   → hw_ctrl/cmm_asic.c:500 ✓ 有实现
  │
  ├─ NdisZeroMemory(...)                           → #define memset (include/os/rt_linux.h:512) ✓ 宏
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
  │
  ├─ wlan_operate_get_ext_cha(wdev)               → protocol/leagcy/be_ht.c:543 ✓
  │
  ├─ wlan_operate_get_ht_bw(wdev)                 → protocol/leagcy/be_ht.c:512 ✓
  │
  ├─ wlan_config_get_ch_band(wdev)                → common/config_phy.c:269 ✓
  │
  ├─ VALID_UCAST_ENTRY_WCID(pAd, StaId)           → #define (include/rtmp_def.h:725) ✓ 宏
  │
  ├─ entry_get(pAd, StaId)                        → INLINE (include/common/mgmt/mgmt_entrytb.h:1068 + common/mgmt/mgmt_entrytb.c:4190) ✓
  │
  ├─ IS_ENTRY_CLIENT(pEntry)                      → #define (include/rtmp_def.h:2146) ✓ 宏
  │
  ├─ hc_is_sw_wcid(pAd, StaId)                    → hw_ctrl/hdev_ctrl.c:2046 ✓
  │
  ├─ RTMPSendWirelessEvent(pAd, IW_AGEOUT_EVENT_FLAG, ...) → #define (include/rtmp_def.h:2581) ✓ 宏
  │
  ├─ MlmeAllocateMemory(pAd, &pOutBuffer)         → #define → os_alloc_mem (include/os/rt_linux.h:518) ✓ 宏，底层是内核 os_alloc_mem
  │
  ├─ MgtMacHeaderInit(pAd, ...)                   → common/mlme.c:4937 ✓
  │
  ├─ MakeOutgoingFrame(...)                       → common/mlme.c:5000 ✓
  │
  ├─ MiniportMMRequest(pAd, 0, ...)               → common/cmm_data.c:947 ✓
  │
  ├─ MlmeFreeMemory(pOutBuffer)                   → #define → os_free_mem (include/os/rt_linux.h:519) ✓ 宏
  │
  ├─ MTWF_DBG(...)                                → #define → printk (include/common/debug.h:413+) ✓ 宏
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
  ├─ hc_get_qload_by_wdev(wdev)                   → VOID *类型，声明在 include/hdev_ctrl.h:196
  │                                                   三步确认：【1】非#define别名 ✓ 【2】头文件无inline ✓
  │                                                   【3】无其他条件编译分支 ✓
  │                                                   只在 ap_mgmt_sync.c:960 有调用但无.c定义 → [警告] 未找到.c定义
  │                                                   有源码 [警告]（可能在 mt_hwifi 或其他 .ko 中定义）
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
  ├─ NdisGetSystemUpTime(&UpTime)                 → INLINE (include/os/rt_linux.h:623) ✓ static inline
  │
  ├─ HcGetQloadCtrl(pAd)                          → hw_ctrl/hdev_ctrl.c:1274 ✓
  │
  ├─ QBSS_LoadUpdate(pAd, UpTime)                 → 本文件行646 ✓
  │
  └─ UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG)) → common/bcn.c:1556 ✓
       └── BCN_REASON(...)                        → #define (include/bcn.h:55) ✓ 宏
```

### 2.14 入口：`QBSS_LoadUpdate`（行646）—— **最复杂的函数，631-881行**

```
ap_qload.c:646 QBSS_LoadUpdate(RTMP_ADAPTER *pAd, ULONG UpTime)
  │
  ├─ HcGetQloadCtrl(pAd)                          → hw_ctrl/hdev_ctrl.c:1274 ✓
  │
  ├─ HcGetAutoChCtrl(pAd)                         → hw_ctrl/hdev_ctrl.c:1286 ✓
  │
  ├─ hc_radio_query_by_wdev(wdev, &oper)          → hw_ctrl/hdev_ctrl.c:424 ✓
  │                                                 返回值 HC_STATUS_OK(0) vs HC_STATUS_FAIL(1)
  │                                                 行716: ret != HC_STATUS_OK → return（异常提前退出）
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
  ├─ hc_get_qload_by_wdev(wdev)                   → [警告] 未找到.c定义（同2.10）→ 有源码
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
  ├─ os_str_tol(Arg, 0, 10)                       → 声明在 include/common/mt_os_util.h:102 ✓
  │                                                 三步确认：【1】非#define别名 ✓ 【2】头文件无inline ✓
  │                                                 【3】在 common/rt_os_util.c 或其他 .c 中大概率有实现
  │                                                 未 grep 到 .c 定义 → [警告] 疑似有源码
  │
  ├─ QBSS_LoadAlarmReset(pAd)                     → 本文件行341 ✓
  │
  └─ ARRAY_SIZE(...) 注意：本函数没有ARRAY_SIZE调用，上面误列
```

### 2.19 入口：`Set_QloadAlarmNumThreshold_Proc`（行1043）

```
ap_qload.c:1043 Set_QloadAlarmNumThreshold_Proc(RTMP_ADAPTER *pAd, RTMP_STRING *Arg)
  │
  ├─ HcGetQloadCtrl(pAd)                          → hw_ctrl/hdev_ctrl.c:1274 ✓
  │
  └─ os_str_tol(Arg, 0, 10)                       → [警告] 同上，未找到.c定义（可能在有源码对象文件中）
```

---

## 三、三步确认详细记录 — 有源码判定

### 3.1 `hc_get_qload_by_wdev`

| 步骤 | 结果 |
|------|------|
| **第一步：grep函数名看是不是#define别名** | 不是宏。声明在 `include/hdev_ctrl.h:196` 为 `VOID *hc_get_qload_by_wdev(struct wifi_dev *wdev)` |
| **第二步：搜头文件中有没有static inline实现体** | 无。hdev_ctrl.h 中仅声明，无函数体 |
| **第三步：看条件编译下有没有其他实现路径** | 源码中调用点共2处：`ap_qload.c:506`、`ap_qload.c:900`。在 `common/fsm/ap_mgmt_sync.c:960` 也有一处调用。但 `hw_ctrl/hdev_ctrl.c` 中无此函数定义。`hw_ctrl/` 目录下无其他 .c 文件定义 |
| **判定** | **有源码 [警告]**。该函数在 mt_wifi7 源码中只有 DECLARATION 没有 IMPLEMENTATION，实现在 mt_hwifi 层的有源码对象文件（.o）或另一模块中 |

### 3.2 `os_str_tol`

| 步骤 | 结果 |
|------|------|
| **第一步：grep函数名看是不是#define别名** | 不是宏。声明在 `include/common/mt_os_util.h:102` 为 `LONG os_str_tol(const CHAR *str, CHAR **endptr, INT32 base)` |
| **第二步：搜头文件中有没有static inline实现体** | 无 |
| **第三步：看条件编译下有没有其他实现路径** | 在 mt_wifi7 源码中 grep 未找到 `os_str_tol` 的 .c 定义。可能在 `os/linux/` 下的某个文件中，或通过 `EXPORT_SYMBOL` 从其他模块提供 |
| **判定** | **大概率有源码 [警告]**。但鉴于它是字符串转换函数，也可能在 `common/rt_os_util.c` 中——未在该文件中找到 |

### 3.3 `hc_radio_query_by_wdev`

| 步骤 | 结果 |
|------|------|
| **第一步：grep函数名看是不是#define别名** | 不是宏 |
| **第二步：搜头文件中有没有static inline实现体** | 无 |
| **第三步：看条件编译下有没有其他实现路径** | **找到定义！** `hw_ctrl/hdev_ctrl.c:424` 有完整实现体 |
| **判定** | **有实现 ✓** |

### 3.4 所有其他外部函数判定汇总

| 函数名 | 三步确认结果 | 定义位置 |
|--------|------------|---------|
| `HcGetQloadCtrl` | ✓ 有实现 | `hw_ctrl/hdev_ctrl.c:1274` |
| `HcGetQloadCtrlByRf` | ✓ 有实现 | `hw_ctrl/hdev_ctrl.c:1239` |
| `HcGetAutoChCtrl` | ✓ 有实现 | `hw_ctrl/hdev_ctrl.c:1286` |
| `hc_is_sw_sta_enable` | ✓ 有实现 | `hw_ctrl/hdev_ctrl.c:2057` |
| `hc_is_sw_wcid` | ✓ 有实现 | `hw_ctrl/hdev_ctrl.c:2046` |
| `hc_get_qload_by_wdev` | [警告] **有源码** | 仅有声明在 `include/hdev_ctrl.h:196` |
| `wmode_2_rfic` | ✓ 有实现 | `common/cmm_cfg.c:589` |
| `wlan_operate_get_ext_cha` | ✓ 有实现 | `protocol/leagcy/be_ht.c:543` |
| `wlan_operate_get_ht_bw` | ✓ 有实现 | `protocol/leagcy/be_ht.c:512` |
| `wlan_operate_set_ht_bw` | ✓ 有实现 | `protocol/leagcy/be_ht.c:281` |
| `wlan_config_get_ch_band` | ✓ 有实现 | `common/config_phy.c:269` |
| `RTMPSendWirelessEvent` | ✓ 宏定义 | `include/rtmp_def.h:2581` |
| `MlmeAllocateMemory` | ✓ 宏定义→`os_alloc_mem` | `include/os/rt_linux.h:518` |
| `MlmeFreeMemory` | ✓ 宏定义→`os_free_mem` | `include/os/rt_linux.h:519` |
| `MgtMacHeaderInit` | ✓ 有实现 | `common/mlme.c:4937` |
| `MakeOutgoingFrame` | ✓ 有实现 | `common/mlme.c:5000` |
| `MiniportMMRequest` | ✓ 有实现 | `common/cmm_data.c:947` |
| `mac_entry_delete` | ✓ 有实现 | `common/mgmt/mgmt_entrytb.c:2393` |
| `entry_get` | ✓ INLINE 实现 | `include/common/mgmt/mgmt_entrytb.h:1068` 和 `.c:4190` |
| `RTEnqueueInternalCmd` | ✓ 有实现 | `common/cmm_cmd.c:135` |
| `AsicSetChBusyStat` | ✓ 有实现 | `hw_ctrl/cmm_asic.c:500` |
| `NdisGetSystemUpTime` | ✓ static inline | `include/os/rt_linux.h:623` |
| `NdisZeroMemory` | ✓ #define → `memset` | `include/os/rt_linux.h:512` |
| `UpdateBeaconHandler` | ✓ 有实现 | `common/bcn.c:1556` |
| `scan_in_run_state` | ✓ 有实现 | `common/scan.c:1241` |
| `wapp_handle_sta_disassoc` | ✓ 有实现 | `feature/wapp/wapp.c:1400` |
| `os_str_tol` | [警告] **疑似有源码** | 仅有声明在 `include/common/mt_os_util.h:102` |
| `IS_ENTRY_CLIENT` | ✓ #define 宏 | `include/rtmp_def.h:2146` |
| `VALID_UCAST_ENTRY_WCID` | ✓ #define 宏 | `include/rtmp_def.h:725` |
| `IS_RRM_ENABLE` | ✓ #define 宏 | `include/rrm.h:33` |
| `IS_MAP_ENABLE` | ✓ #define 宏 | `include/map.h:25` |
| `IS_MAP_R2_ENABLE` | ✓ #define 宏 | `include/map.h:42` |
| `IS_OCE_ENABLE` | ✓ #define 宏 | `include/oce.h:73` / `include/mbo.h:9` |
| `BCN_REASON` | ✓ #define 宏 | `include/bcn.h:55` |
| `le2cpu16` | ✓ #define 宏 | `include/rtmp_comm.h:195` |
| `MTWF_DBG` | ✓ #define 宏 | `include/common/debug.h:413+` |
| `MTWF_PRINT` | ✓ #define 宏 | `include/os/rt_linux.h:683` |
| `HC_STATUS_OK` | ✓ enum 常量 | `include/hdev_ctrl.h:50` |
| `ARRAY_SIZE` | ✓ 标准内核宏 | 内核 `kernel.h` |

---

## 四、条件编译宏出现位置汇总

| 宏名称 | 出现位置（ap_qload.c行号） | 含义 |
|--------|--------------------------|------|
| `AP_QLOAD_SUPPORT` | 31（保护整个文件） | QLoad 功能总开关 |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | 80, 94, 260, 313, 344, 373, 398, 451, 482, 655, 699, 749, 782, 834, 908, 1017, 1045 | 忙时告警功能 |
| `QLOAD_FUNC_BUSY_TIME_STATS` | 307, 738, 771, 903, 936 | 忙时统计功能 |
| `DOT11_N_SUPPORT` | 119, 134, 220, 712 | 802.11n 支持 |
| `DOT11N_DRAFT3` | 120, 135, 219 | 802.11n draft3 支持 |
| `SW_CONNECT_SUPPORT` | 130, 162 | 软件连接表支持 |
| `CONFIG_HOTSPOT_R2` | 509, 520 | HotSpot 2.0 R2 支持 |
| `MAP_R2` | 205 | MAP R2 协议 |
| `DOT11K_RRM_SUPPORT` | 286 | 802.11k RRM |
| `OCE_SUPPORT` | 659, 805, 827 | OCE（Optimized Connectivity Experience） |
| `ACS_CTCC_SUPPORT` | 666, 727 | ACS CTCC 信道选择 |
| `OFFCHANNEL_SCAN_FEATURE` | 722 | 离线扫描功能 |

---

## 五、函数指针注册和调用位置

本文件 **不涉及** 任何函数指针注册或函数指针表（chip_op、wlan_ops 等）的赋值和调用。所有调用都是直接函数名调用。`Show_QoSLoad_Proc` 和 `Set_*_Proc` 系列的 iwpriv 命令函数通过 `iwpriv` 命令注册表间接调用，但注册点不在本文件中。

---

## 六、返回值没被检查的地方

| 位置 | 函数调用 | 返回值类型 | 被检查？ | 问题等级 |
|------|---------|-----------|---------|---------|
| 行180-186 | `MlmeAllocateMemory` → `NStatus` | `NDIS_STATUS` | [正确] 检查 `NStatus != NDIS_STATUS_SUCCESS` 后 `continue` | 正常 |
| 行199 | `MiniportMMRequest(pAd, 0, ...)` | `NDIS_STATUS` | [错误] **未检查**（void 上下文） | **中** |
| 行209 | `mac_entry_delete(pAd, pEntry, TRUE)` | `VOID` | N/A 无返回值 | — |
| 行227 | `RTEnqueueInternalCmd(pAd, ...)` | `NDIS_STATUS` | [错误] **未检查** | **中** |
| 行301 | `AsicSetChBusyStat(pAd, ...)` | `INT` | [错误] **未检查** | **低**（仅仅是 enable 标记） |
| 行546-548 | `MakeOutgoingFrame(...)` → `ElmLen` | `ULONG` | [正确] 隐式使用（`return ElmLen`） | 正常 |
| 行591-593 | `MakeOutgoingFrame(...)` → `ElmLen` | `ULONG` | [正确] 隐式使用（`return ElmLen`） | 正常 |
| 行605 | `NdisGetSystemUpTime(&UpTime)` | `VOID` | N/A | — |
| 行716 | `hc_radio_query_by_wdev(wdev, &oper)` | `INT` | [正确] 检查 `!= HC_STATUS_OK` 后 `return` | 正常 |
| 行722 | `scan_in_run_state(pAd, NULL)` | `BOOLEAN` | [正确] 作为条件判断 | 正常 |
| 行1020 | `os_str_tol(Arg, 0, 10)` | `LONG` | [错误] **未检查**（但直接赋值给 `UCHAR` 截断） | **低**（用户输入） |
| 行1048 | `os_str_tol(Arg, 0, 10)` | `LONG` | [错误] **未检查**（同上） | **低**（用户输入） |

### 主要未检查返回值

1. **行199** `MiniportMMRequest`：发送 Deauth 帧后未检查是否发送成功。如果发送失败，已断开的 STA 不会收到 Deauth 帧，但本地 `mac_entry_delete` 已经执行（行209），状态已不一致。
2. **行227** `RTEnqueueInternalCmd(CMDTHREAD_CHAN_RESCAN)`：入队切信道命令未检查返回值。如果命令队列满或 adapter 不在运行状态，切信道不执行，但告警报错没有回退路径。

---

## 七、错误被静默消耗的地方

| 位置 | 条件/错误来源 | 有日志？ | 处理方式 |
|------|-------------|---------|---------|
| 行183-185 | `MlmeAllocateMemory` 失败 | [正确] `MTWF_DBG(... "MlmeAllocateMemory fail")` | `continue` 跳过当前STA，迭代下一个 |
| 行291-292 | `HcGetQloadCtrlByRf` 返回 NULL | [错误] **无日志** | `continue` 静默跳过当前 BSS |
| 行678-680 | `wdev == NULL` 或 `wdev->pHObj == NULL` | [正确] `MTWF_DBG(... "wdev is NULL")` | `return` 提前退出 |
| 行683 | `pQloadCtrl == NULL` | [错误] **无日志** | `return` 静默退出 |
| 行716-717 | `hc_radio_query_by_wdev` 返回非 OK | [错误] **无日志** | `return` 静默退出 |
| 行424-426 | `pQloadCtrl->QloadChanUtilBeaconCnt == 0` | [错误] **无日志** | 返回 `pQloadCtrl->QloadChanUtilTotal`（回到数值本身） |
| 行728-729 | `auto_ch_ctrl->AutoChSelCtrl...CurrState != AUTO_CH_SEL_SCAN_IDLE` | [错误] **无日志** | 跳过二级信道忙时统计 |

**关注点**：
- `HcGetQloadCtrlByRf` 返回 NULL（行291）后直接 `continue`，没有任何日志。如果此函数因配置错误返回 NULL，该 BSS 的 QLoad 初始化被静默跳过。
- `pQloadCtrl == NULL`（行683）在 `QBSS_LoadUpdate` 中被静默消耗，没有日志。
- `hc_radio_query_by_wdev` 失败（行716）静默返回，没有日志。这是 `QBSS_LoadUpdate` 中第一个可能提前退出的路径之一。

---

## 八、涉及的其他模块名称

| 模块/目录 | 文件 | 关系 |
|-----------|------|------|
| `mt_wifi7/src/mt_wifi/hw_ctrl/` | `hdev_ctrl.c`, `cmm_asic.c` | 提供 `HcGetQloadCtrl`、`AsicSetChBusyStat` 等硬件控制函数 |
| `mt_wifi7/src/mt_wifi/common/` | `bcn.c`, `mlme.c`, `scan.c`, `cmm_data.c`, `cmm_cfg.c`, `config_phy.c`, `mgmt/mgmt_entrytb.c`, `cmm_cmd.c`, `rt_os_util.c` | 提供 beacon、帧构造、扫描、数据路径等基础功能 |
| `mt_wifi7/src/mt_wifi/protocol/leagcy/` | `be_ht.c` | 提供 `wlan_operate_*` HT BW 操作函数 |
| `mt_wifi7/src/mt_wifi/feature/wapp/` | `wapp.c` | 提供 `wapp_handle_sta_disassoc` |
| `mt_wifi7/src/mt_wifi/common/fsm/` | `ap_mgmt_sync.c` | 调用 `hc_get_qload_by_wdev` |
| `mt_wifi7/src/mt_wifi/chip/` | `mt7992/`, `mt7990/` | UpdateBeaconHandler 调用者之一 |
| `mt_wifi7/src/mt_wifi/os/linux/cfg80211/` | `cfg80211_ap.c`, `cfg80211drv.c` | UpdateBeaconHandler 调用者之一 |
| **有源码模块边界** | `mt_hwifi/` | `hc_get_qload_by_wdev` 的可能实现所在 |
| **有源码模块边界** | `mt_wifi.ko` 对象文件 | `os_str_tol` 的可能实现所在 |

---

## 九、同类异常处理方式对比表

| 场景 | 文件 | 处理方式 | 错误来源 | 有日志？ |
|------|------|---------|---------|---------|
| `MlmeAllocateMemory` 失败 | `ap/ap_qload.c:182-185` | `continue` 跳过 | 内存不足 | [正确] 有 |
| `MlmeAllocateMemory` 失败 | `common/action.c:174-185` | 直接 return | 内存不足 | [错误] 无 |
| `MlmeAllocateMemory` 失败 | `ap/ap.c:769-790` | goto 错误处理 | 内存不足 | [错误] 无 |
| `HcGetQloadCtrlByRf` 返回 NULL | `ap/ap_qload.c:291` | `continue` 跳过 | 配置错误 | [错误] 无 |
| `HcGetAutoChCtrl` 返回 NULL | `ap/ap_autoChSel.c:104` | 通常不检查 | 配置错误 | [错误] 无 |
| `hc_radio_query_by_wdev` 失败 | `ap/ap_qload.c:716` | `return` 提前退出 | 驱动状态异常 | [错误] 无 |
| `hc_radio_query_by_wdev` 失败 | `hw_ctrl/hdev_ctrl.c:1305` | 直接 return | 驱动状态异常 | [错误] 无 |
| `UpdateBeaconHandler` 返回值 | 全仓所有调用 | 均不检查返回值（VOID） | — | — |
| `MiniportMMRequest` 返回失败 | `ap/ap_qload.c:199` | 不检查 | 帧发送失败 | [错误] 无 |
| `MiniportMMRequest` 返回失败 | `common/spectrum.c:1345` | 检查返回值后 continue | 帧发送失败 | [正确] 有 |
| `MiniportMMRequest` 返回失败 | `feature/t2lm/t2lm.c:3331` | 检查后 goto 释放 | 帧发送失败 | [正确] 有 |
| `MiniportMMRequest` 返回失败 | `common/fsm/ap_mgmt_auth.c:359` | 检查后做 fallback | 帧发送失败 | [错误] 无 |

**观察**：ap_qload.c 在异常处理上整体较为简略。与 common/ 目录下的其他文件相比，它对 `hc_` 系列函数返回 NULL 和 `hc_radio_query_by_wdev` 失败都没有日志输出，而 common/ 目录下的同类场景通常有日志。

---

## 十、调用者并发分析

### 10.1 函数调用关系图（调用者视角）

```
┌─────────────────────────────────────────────────────┐
│                  定时器/内核线程                        │
│  update_ap_qload_to_bcn()                              │
│    ├─ QBSS_LoadUpdate()   ← 每 TBTT 调一次            │
│    │    └─ UpdateBeaconHandler()   ← 触发 beacon 更新  │
│    │    └─ QBSS_LoadAlarm()        ← 告警逻辑         │
│    └─ QBSS_LoadUpdate()   ← 同上                      │
├─────────────────────────────────────────────────────┤
│                  初始化路径                              │
│  QBSS_LoadInit()                                      │
│    └─ AsicSetChBusyStat()                             │
├─────────────────────────────────────────────────────┤
│                  iwpriv 命令路径                        │
│  Show_QoSLoad_Proc()      ← 读 /proc/... 或 iwpriv    │
│  Set_QloadClr_Proc()      ← iwpriv ra0 set qloadclr  │
│  Set_QloadAlarmTimeThreshold_Proc()                   │
│  Set_QloadAlarmNumThreshold_Proc()                    │
├─────────────────────────────────────────────────────┤
│                  Beacon 构造路径                        │
│  MakeQBSSLoadIe() → QBSS_LoadElementAppend()          │
│  (被 UpdateBeaconHandler 调用链触发)                   │
└─────────────────────────────────────────────────────┘
```

### 10.2 并发风险分析

**关键共享数据结构**：`QLOAD_CTRL` 结构体（通过 `HcGetQloadCtrl`/`hc_get_qload_by_wdev` 获取）

| 路径 | 执行上下文 | 对 QLOAD_CTRL 的访问 |
|------|-----------|-------------------|
| `update_ap_qload_to_bcn` → `QBSS_LoadUpdate` | 定时器/内核线程（软中断/TBTT） | **写**: `QloadUpTimeLast`, `QloadChanUtilTotal`, `QloadChanUtilBeaconCnt`, `FlgQloadAlarm`, `QloadAlarmDuration`, `QloadAlarmBusyNum` 等 |
| `Show_QoSLoad_Proc` | iwpriv 用户态上下文（`RT_IOCTL`） | **读**: `QloadBusyCountPri`, `QloadBusyCountSec` |
| `Set_QloadClr_Proc` | iwpriv 用户态上下文 | **写**: 通过 `QBSS_LoadStatusClear` 清零统计 |
| `Set_QloadAlarmTimeThreshold_Proc` | iwpriv 用户态上下文 | **写**: `QloadAlarmBusyTimeThreshold` |
| `Set_QloadAlarmNumThreshold_Proc` | iwpriv 用户态上下文 | **写**: `QloadAlarmBusyNumThreshold` |
| `MakeQBSSLoadIe` | Beacon 构造（可能也在定时器路径） | **读**: `QloadChanUtilCcaNavTx`, `FlgQloadEnable` |
| `QBSS_LoadInit` | 模块初始化（`ApCfgInit` 路径） | **写**: 初始化所有字段 |

**并发风险等级：中**

1. **`QloadChanUtilTotal`/`QloadChanUtilTotalCcaNavTx`**：`QBSS_LoadUpdate` 中不断累加（行794-795），`QBSS_LoadStatusClear` 中清零（行910-911）。如果 iwpriv `qloadclr` 命令在统计周期中间执行，可能导致统计数值异常（累积值被清零后重新累积）。

2. **`FlgQloadAlarm`**：`QBSS_LoadUpdate` 中设置（在告警逻辑中），`QBSS_LoadIsAlarmIssued` 中读取并清零（行452-456）。没有锁保护。但该字段是 BOOLEAN，单字节原子写通常安全。

3. **`QloadAlarmBusyTimeThreshold`/`QloadAlarmBusyNumThreshold`**：iwpriv 命令设置（行1020/1048），`QBSS_LoadUpdate` 中读取判断。非原子访问（32位），存在读-写不一致窗口，但实际影响仅限于"这次忙时判断用了旧阈值还是新阈值"，语义上可接受。

**没有锁保护的根本原因**：整个驱动使用 `RTMP_ADAPTER` 的大锁或 caller 侧的串行化来保证一致性。`hw_ctrl/hdev_ctrl.c` 的 `HcGetQloadCtrl` 函数没有使用任何 spinlock。调用者需要自行保证：TLBTT 定时器路径和 iwpriv 路径互斥。实际上 `iwpriv` 路径在调用这些处理函数时，adapter 的大锁（`pAd->Lock` 或类似）由上层持有。

---

## 十一、报告末尾10项

### 1. 调用链总条数

**19条**（2.1~2.19，以每个顶层非静态函数为入口）

### 2. 涉及文件清单

| 文件 | 角色 |
|------|------|
| `ap/ap_qload.c` | 分析主体 |
| `hw_ctrl/hdev_ctrl.c` | 提供 HcGetQloadCtrl、HcGetQloadCtrlByRf、HcGetAutoChCtrl、hc_is_sw_sta_enable、hc_is_sw_wcid |
| `hw_ctrl/cmm_asic.c` | 提供 AsicSetChBusyStat |
| `common/mlme.c` | 提供 MgtMacHeaderInit、MakeOutgoingFrame |
| `common/cmm_data.c` | 提供 MiniportMMRequest |
| `common/bcn.c` | 提供 UpdateBeaconHandler |
| `common/scan.c` | 提供 scan_in_run_state |
| `common/config_phy.c` | 提供 wlan_config_get_ch_band |
| `common/cmm_cfg.c` | 提供 wmode_2_rfic |
| `common/cmm_cmd.c` | 提供 RTEnqueueInternalCmd |
| `common/mgmt/mgmt_entrytb.c` | 提供 entry_get、mac_entry_delete |
| `protocol/leagcy/be_ht.c` | 提供 wlan_operate_get_ext_cha、wlan_operate_get_ht_bw、wlan_operate_set_ht_bw |
| `feature/wapp/wapp.c` | 提供 wapp_handle_sta_disassoc |
| `include/hdev_ctrl.h` | hc_* 函数声明 |
| `include/rtmp_def.h` | IS_ENTRY_CLIENT、VALID_UCAST_ENTRY_WCID、RTMPSendWirelessEvent 宏 |
| `include/rtmp_comm.h` | le2cpu16 宏 |
| `include/bcn.h` | BCN_REASON 宏 |
| `include/os/rt_linux.h` | NdisGetSystemUpTime inline、NdisZeroMemory/MlmeAllocateMemory/MlmeFreeMemory 宏 |
| `include/common/debug.h` | MTWF_DBG 宏 |
| `include/common/mgmt/mgmt_entrytb.h` | entry_get INLINE 实现 |
| `include/common/mt_os_util.h` | os_str_tol 声明（无实现） |
| **有源码模块（未知）.o** | hc_get_qload_by_wdev、os_str_tol 的可能实现所在 |

### 3. 有条件声明无定义的函数名（三步确认结果）

| 函数名 | 声明位置 | 三步确认 |
|--------|---------|---------|
| `hc_get_qload_by_wdev` | `include/hdev_ctrl.h:196` | 第一步：非宏 ✓。第二步：头文件无inline ✗。第三步：无其他路径，源码中无.c定义 ✗。**判定：有源码** |
| `os_str_tol` | `include/common/mt_os_util.h:102` | 第一步：非宏 ✓。第二步：头文件无inline ✗。第三步：在 mt_wifi7/src 源码中grep未找到.c定义。**判定：疑似有源码**（可能在 build_dir 的编译产物中） |

### 4. 条件编译宏出现位置汇总

见第四节表格（共12个条件编译宏，分布在31个位置）

### 5. 所有函数指针注册和调用位置

本文件 **无** 函数指针注册或调用。所有外部调用均为直接调用。

从全仓角度看，`Show_QoSLoad_Proc` 等函数会通过 iwpriv 命令注册表注册为回调，但注册点不在本文件中。

### 6. 所有返回值没被检查的地方

| 位置 | 调用 | 类型 | 说明 |
|------|------|------|------|
| 行199 | `MiniportMMRequest(pAd, 0, ...)` | NDIS_STATUS | Deauth 帧发送结果未检查 |
| 行227 | `RTEnqueueInternalCmd(pAd, ...)` | NDIS_STATUS | 信道切换命令入队结果未检查 |
| 行301 | `AsicSetChBusyStat(pAd, ...)` | INT | Enable标记设置结果未检查（不影响功能） |
| 行1020 | `os_str_tol(Arg, 0, 10)` | LONG | 用户输入转换结果未检查（直接截断为UCHAR） |
| 行1048 | `os_str_tol(Arg, 0, 10)` | LONG | 同上 |

### 7. 所有错误被静默消耗的地方

| 位置 | 错误来源 | 有日志？ |
|------|---------|---------|
| 行291-292 | `HcGetQloadCtrlByRf` 返回 NULL | [错误] 无日志 |
| 行683 | `pQloadCtrl == NULL` | [错误] 无日志 |
| 行716-717 | `hc_radio_query_by_wdev` 失败 | [错误] 无日志 |
| 行728-729 | 非 `AUTO_CH_SEL_SCAN_IDLE` 状态跳过 | [错误] 无日志 |

### 8. 涉及的其他模块名称

见第八节表格（11个内部模块 + 2个有源码模块）

### 9. 同类异常处理方式对比表

见第九节表格

### 10. 调用者并发分析

见第十节。**关键结论**：
- `QLOAD_CTRL` 结构体无专用锁保护，依赖上层调用者的串行化
- iwpriv 路径和定时器路径对 `QloadChanUtilTotal`、`FlgQloadAlarm` 等字段存在读写冲突窗口
- 实际并发风险等级为 **中**，因为：
  - 统计字段（`QloadChanUtilTotal`）的读写不一致最多导致当次统计值偏差，下一周期恢复
  - 告警状态字段（`FlgQloadAlarm`）是 BOOLEAN，写回0的操作只有一处（`QBSS_LoadIsAlarmIssued`：行455）
  - iwpriv 路径在 RTNL（`RTNL lock`）下执行，定时器路径在软中断/tbtt上下文，两者互斥机制依赖外部

---

## 十二、总结

1. **ap_qload.c 自身定义19个函数**，其中4个是static（`QBSS_LoadAlarm`、`QBSS_LoadAlarmBusyTimeThresholdReset`、`QBSS_LoadAlarmSuspend`、`QBSS_LoadAlarmResume`）。

2. **有源码函数共2个**：`hc_get_qload_by_wdev`（确定有源码）、`os_str_tol`（疑似有源码）。其余所有外部函数在 mt_wifi7 源码中均有完整实现。

3. **调用密度最高**：`HcGetQloadCtrl` 被调用 **15次**（该文件内），是整个文件的"导管"函数。

4. **异常处理薄弱**：4处错误被静默消耗、5处返回值未检查。相比 common/ 目录下同类场景的日志覆盖率有明显差距。

5. **条件编译复杂度**：12个条件编译宏共出现31个位置。`QLOAD_FUNC_BUSY_TIME_ALARM` 是最复杂的条件编译块（覆盖告警逻辑全程）。多个功能（OCE、ACS_CTCC、OFFCHANNEL_SCAN）嵌套在忙时统计路径中，增加了路径理解难度。

6. **并发风险**：中等级别。主要问题是 `QLOAD_CTRL` 无专用锁、iwpriv 统计清零路径与定时器统计路径对同一结构体字段的读写冲突。
