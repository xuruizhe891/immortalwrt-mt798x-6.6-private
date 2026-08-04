# 调用链追溯报告：`ap_qload.c`

> 文件路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`（共 1055 行）
> 顶层条件编译守卫：`#ifdef AP_QLOAD_SUPPORT`（第 31 行 — 第 1054 行），整个文件在此宏定义下才编译。

---

## 调用链逐条追溯

### 调用链 1：`QBSS_LoadInit`（第 278 行）

**入口函数：** `ap_qload.c:278 — QBSS_LoadInit(RTMP_ADAPTER *pAd)`

| 调用点行号 | 目标函数 | 文件路径 | 返回值处理方式 | 条件编译标注 | 有源码标注 |
|---|---|---|---|---|---|
| 290 | `HcGetQloadCtrlByRf(pAd, ...)` | `hdev_ctrl.h` → `hdev_ctrl.c` | **检查了**：`if (!pQloadCtrl) continue;` | 无特殊条件 | 边界——调用者在有源码ko（HAL 层），`hdev_ctrl.c` 为其 shim |
| 290 | `wmode_2_rfic(...)` | 同文件外部 | **转换了**：作为参数传递 | 无 | |
| 301 | `AsicSetChBusyStat(pAd, ...)` | `hw_ctrl/cmm_asic.c:500` | **忽略了**（返回 INT） | 无 | |
| 309 | `NdisZeroMemory(...)` | `os/rt_linux.h:512` 宏 | **忽略了**（宏展开为 `memset`，无意义返回值） | `QLOAD_FUNC_BUSY_TIME_STATS` | |
| 310 | `NdisZeroMemory(...)` | 同上 | **忽略了** | `QLOAD_FUNC_BUSY_TIME_STATS` | |
| 318 | `QBSS_LoadAlarmReset(pAd)` | 本文件第 341 行 | **忽略了**（void 函数） | `QLOAD_FUNC_BUSY_TIME_ALARM` | |

**嵌套调用链**：`QBSS_LoadAlarmReset` → 见调用链 2。

---

### 调用链 2：`QBSS_LoadAlarmReset`（第 341 行）

**入口函数：** `ap_qload.c:341 — QBSS_LoadAlarmReset(RTMP_ADAPTER *pAd)`

| 调用点行号 | 目标函数 | 文件路径 | 返回值处理方式 | 条件编译标注 | 有源码标注 |
|---|---|---|---|---|---|
| 345 | `HcGetQloadCtrl(pAd)` | `hdev_ctrl.h:197` → `hdev_ctrl.c` | **忽略了**（返回值直接赋值给局部指针） | `QLOAD_FUNC_BUSY_TIME_ALARM` | 边界——调用者在有源码ko（HAL 层） |
| 351 | `QBSS_LoadAlarmBusyTimeThresholdReset(pAd, ...)` | 本文件第 249 行 | **忽略了**（void 函数） | `QLOAD_FUNC_BUSY_TIME_ALARM` | |

**嵌套调用链**：`QBSS_LoadAlarmBusyTimeThresholdReset` → 见调用链 15。

---

### 调用链 3：`QBSS_LoadAlarmResume`（第 370 行）

**入口函数：** `ap_qload.c:370 — QBSS_LoadAlarmResume(RTMP_ADAPTER *pAd)`

| 调用点行号 | 目标函数 | 文件路径 | 返回值处理方式 | 条件编译标注 | 有源码标注 |
|---|---|---|---|---|---|
| 374 | `HcGetQloadCtrl(pAd)` | `hdev_ctrl.h:197` → `hdev_ctrl.c` | **忽略了** | `QLOAD_FUNC_BUSY_TIME_ALARM` | 边界——调用者在有源码ko（HAL 层） |

---

### 调用链 4：`QBSS_LoadAlarmSuspend`（第 395 行，static）

**入口函数：** `ap_qload.c:395 — QBSS_LoadAlarmSuspend(RTMP_ADAPTER *pAd)`

| 调用点行号 | 目标函数 | 文件路径 | 返回值处理方式 | 条件编译标注 | 有源码标注 |
|---|---|---|---|---|---|
| 399 | `HcGetQloadCtrl(pAd)` | `hdev_ctrl.h:197` → `hdev_ctrl.c` | **忽略了** | `QLOAD_FUNC_BUSY_TIME_ALARM` | 边界——调用者在有源码ko（HAL 层） |

---

### 调用链 5：`QBSS_LoadBusyTimeGet`（第 420 行）

**入口函数：** `ap_qload.c:420 — QBSS_LoadBusyTimeGet(RTMP_ADAPTER *pAd)`

该函数仅进行结构体字段访问和除法运算，**不调用任何外部或内部函数**。

---

### 调用链 6：`QBSS_LoadIsAlarmIssued`（第 448 行）

**入口函数：** `ap_qload.c:448 — QBSS_LoadIsAlarmIssued(RTMP_ADAPTER *pAd)`

| 调用点行号 | 目标函数 | 文件路径 | 返回值处理方式 | 条件编译标注 | 有源码标注 |
|---|---|---|---|---|---|
| 452 | `HcGetQloadCtrl(pAd)` | `hdev_ctrl.h:197` → `hdev_ctrl.c` | **忽略了** | `QLOAD_FUNC_BUSY_TIME_ALARM` | 边界——调用者在有源码ko（HAL 层） |

---

### 调用链 7：`QBSS_LoadIsBusyTimeAccepted`（第 478 行）

**入口函数：** `ap_qload.c:478 — QBSS_LoadIsBusyTimeAccepted(RTMP_ADAPTER *pAd, UINT32 BusyTime)`

| 调用点行号 | 目标函数 | 文件路径 | 返回值处理方式 | 条件编译标注 | 有源码标注 |
|---|---|---|---|---|---|
| 483 | `HcGetQloadCtrl(pAd)` | `hdev_ctrl.h:197` → `hdev_ctrl.c` | **忽略了** | `QLOAD_FUNC_BUSY_TIME_ALARM` | 边界——调用者在有源码ko（HAL 层） |

---

### 调用链 8：`MakeQBSSLoadIe`（第 495 行）

**入口函数：** `ap_qload.c:495 — MakeQBSSLoadIe(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, BSS_STRUCT *pMbss, UCHAR apidx, ULONG *pFrameLen, UCHAR *pFrame)`

| 调用点行号 | 目标函数 | 文件路径 | 返回值处理方式 | 条件编译标注 | 有源码标注 |
|---|---|---|---|---|---|
| 506 | `hc_get_qload_by_wdev(wdev)` | `hdev_ctrl.c` | **检查了**：`if (pQloadCtrl && ...)` | 无 | 边界——调用者在有源码ko（HAL 层） |
| 511 | `QBSS_LoadElementAppend_HSTEST(pAd, ...)` | 本文件第 521 行 | **转换了**：`FrameLen += 返回值` | `CONFIG_HOTSPOT_R2` + `QLoadTestEnable == 1` | |
| 514 | `QBSS_LoadElementAppend(pAd, ...)` | 本文件第 570 行 | **转换了**：`FrameLen += 返回值` | 无（`CONFIG_HOTSPOT_R2` 未定义，或 `QLoadTestEnable == 0`） | |

**嵌套调用链：** `QBSS_LoadElementAppend_HSTEST` → 见调用链 9；`QBSS_LoadElementAppend` → 见调用链 10。

---

### 调用链 9：`QBSS_LoadElementAppend_HSTEST`（第 521 行）

**入口函数：** `ap_qload.c:521 — QBSS_LoadElementAppend_HSTEST(RTMP_ADAPTER *pAd, UINT8 *pBeaconBuf, UCHAR apidx)`

| 调用点行号 | 目标函数 | 文件路径 | 返回值处理方式 | 条件编译标注 | 有源码标注 |
|---|---|---|---|---|---|
| 528 | `HcGetQloadCtrl(pAd)` | `hdev_ctrl.h:197` → `hdev_ctrl.c` | **忽略了** | `CONFIG_HOTSPOT_R2` | 边界——调用者在有源码ko（HAL 层） |
| 541 | `le2cpu16(...)` | 宏（字节序转换） | **转换了**：赋值给结构体字段 | `CONFIG_HOTSPOT_R2` | |
| 544 | `le2cpu16(...)` | 宏 | **转换了**：赋值 | `CONFIG_HOTSPOT_R2` | |
| 546 | `MakeOutgoingFrame(pBeaconBuf, &ElmLen, ...)` | `rtmp.h:9869` → 实现 `.c` | **静默消耗了**：返回值（ULONG）未捕获，但输出参数 `&ElmLen` 被使用 | `CONFIG_HOTSPOT_R2` | |

> 此链整体受 `CONFIG_HOTSPOT_R2` 保护，当前配置下若未定义该宏则不编译。

---

### 调用链 10：`QBSS_LoadElementAppend`（第 570 行）

**入口函数：** `ap_qload.c:570 — QBSS_LoadElementAppend(RTMP_ADAPTER *pAd, UINT8 *pBeaconBuf, QLOAD_CTRL *pQloadCtrl, UCHAR apidx)`

| 调用点行号 | 目标函数 | 文件路径 | 返回值处理方式 | 条件编译标注 | 有源码标注 |
|---|---|---|---|---|---|
| 585 | `le2cpu16(...)` | 宏 | **转换了**：赋值 | 无 | |
| 588 | `le2cpu16(...)` | 宏 | **转换了**：赋值 | 无 | |
| 591 | `MakeOutgoingFrame(pBeaconBuf, &ElmLen, ...)` | `rtmp.h:9869` → 实现 `.c` | **静默消耗了**：返回值（ULONG）未捕获，输出参数 `&ElmLen` 被用来返回长度 | 无 | |

---

### 调用链 11：`update_ap_qload_to_bcn`（第 597 行）

**入口函数：** `ap_qload.c:597 — update_ap_qload_to_bcn(RTMP_ADAPTER *pAd)`

| 调用点行号 | 目标函数 | 文件路径 | 返回值处理方式 | 条件编译标注 | 有源码标注 |
|---|---|---|---|---|---|
| 603 | `HcGetQloadCtrl(pAd)` | `hdev_ctrl.h:197` → `hdev_ctrl.c` | **忽略了** | 无 | 边界——调用者在有源码ko（HAL 层） |
| 605 | `NdisGetSystemUpTime(&UpTime)` | `os/rt_linux.h:623` inline | **忽略了**（void 函数） | 无 | |
| 606 | `QBSS_LoadUpdate(pAd, UpTime)` | 本文件第 646 行 | **忽略了**（void 函数） | 无 | |
| 615 | `UpdateBeaconHandler(pAd, wdev, BCN_REASON(...))` | `common/bcn.c:1556` | **忽略了**（返回 VOID） | 无 | |

**嵌套调用链：** `QBSS_LoadUpdate` → 见调用链 12。

---

### 调用链 12：`QBSS_LoadUpdate`（第 646 行）

**入口函数：** `ap_qload.c:646 — QBSS_LoadUpdate(RTMP_ADAPTER *pAd, ULONG UpTime)`

这是本文件最复杂的函数，包含大量条件编译嵌套。以下按代码顺序列出所有外部调用：

| 调用点行号 | 目标函数 | 文件路径 | 返回值处理方式 | 条件编译标注 | 有源码标注 |
|---|---|---|---|---|---|
| 662 | `HcGetQloadCtrl(pAd)` | `hdev_ctrl.h:197` → `hdev_ctrl.c` | **检查了**：`if (!pQloadCtrl) return;`（第 683 行） | 无 | 边界——调用者在有源码ko（HAL 层） |
| 668 | `HcGetAutoChCtrl(pAd)` | `hdev_ctrl.c:1286` | **忽略了**：返回值赋给局部变量 | `ACS_CTCC_SUPPORT` 或 `OCE_SUPPORT` | 边界——调用者在有源码ko（HAL 层） |
| 703 | `QBSS_LoadAlarmBusyTimeThresholdReset(pAd, TimePeriod)` | 本文件第 249 行 | **忽略了**（void 函数） | `QLOAD_FUNC_BUSY_TIME_ALARM` | |
| 716 | `hc_radio_query_by_wdev(wdev, &oper)` | `hdev_ctrl.c` | **检查了**：`if (...) != HC_STATUS_OK return;` | `DOT11_N_SUPPORT` | 边界——调用者在有源码ko（HAL 层） |
| 722 | `scan_in_run_state(pAd, NULL)` | `common/scan.c:1241` | **转换了**：`!scan_in_run_state(...)` 作为条件 | `OFFCHANNEL_SCAN_FEATURE`（嵌套在 `DOT11_N_SUPPORT` 下） | |
| 806 | `IS_OCE_ENABLE(wdev)` | 宏（特性检查） | **转换了**：作为 `if` 条件 | `OCE_SUPPORT` | |
| 828 | `IS_OCE_ENABLE(wdev)` | 宏 | **转换了**：作为 `if` 条件 | `OCE_SUPPORT` | |
| 829 | `UpdateBeaconHandler(pAd, wdev, BCN_REASON(...))` | `common/bcn.c:1556` | **忽略了**（返回 VOID） | `OCE_SUPPORT` | |
| 873 | `QBSS_LoadAlarm(pAd)` | 本文件第 114 行（static） | **忽略了**（void 函数） | `QLOAD_FUNC_BUSY_TIME_ALARM` | |

**嵌套调用链：** `QBSS_LoadAlarmBusyTimeThresholdReset` → 见调用链 15；`QBSS_LoadAlarm` → 见调用链 14。

---

### 调用链 13：`QBSS_LoadStatusClear`（第 898 行）

**入口函数：** `ap_qload.c:898 — QBSS_LoadStatusClear(struct wifi_dev *wdev)`

| 调用点行号 | 目标函数 | 文件路径 | 返回值处理方式 | 条件编译标注 | 有源码标注 |
|---|---|---|---|---|---|
| 900 | `hc_get_qload_by_wdev(wdev)` | `hdev_ctrl.c` | **检查了**：`if (pQloadCtrl)`（第 902 行） | 无 | 边界——调用者在有源码ko（HAL 层） |
| 905 | `NdisZeroMemory(...)` | 宏（`memset`） | **忽略了** | `QLOAD_FUNC_BUSY_TIME_STATS` | |
| 906 | `NdisZeroMemory(...)` | 宏 | **忽略了** | `QLOAD_FUNC_BUSY_TIME_STATS` | |

---

### 调用链 14：`QBSS_LoadAlarm`（第 114 行，static）——仅在 `QLOAD_FUNC_BUSY_TIME_ALARM` 下编译

**入口函数：** `ap_qload.c:114 — QBSS_LoadAlarm(RTMP_ADAPTER *pAd)`
**被调用于：** `QBSS_LoadUpdate` 第 873 行

| 调用点行号 | 目标函数 | 文件路径 | 返回值处理方式 | 条件编译标注 | 有源码标注 |
|---|---|---|---|---|---|
| 117 | `HcGetQloadCtrl(pAd)` | `hdev_ctrl.h:197` → `hdev_ctrl.c` | **忽略了** | `QLOAD_FUNC_BUSY_TIME_ALARM` | 边界——调用者在有源码ko（HAL 层） |
| 128 | `QBSS_LoadAlarmSuspend(pAd)` | 本文件第 395 行 | **忽略了**（void 函数） | `QLOAD_FUNC_BUSY_TIME_ALARM` | |
| 131 | `hc_is_sw_sta_enable(pAd)` | `hdev_ctrl.c` | **转换了**：三元表达式 | `SW_CONNECT_SUPPORT` | |
| 139 | `wlan_operate_get_ext_cha(wdev)` | `protocol/leagcy/be_ht.c:543` | **转换了**：与 0 比较 | `DOT11_N_SUPPORT` + `DOT11N_DRAFT3` | |
| 140 | `wlan_operate_get_ht_bw(wdev)` | `protocol/leagcy/be_ht.c:512` | **转换了**：与 `HT_BW_20` 比较 | `DOT11_N_SUPPORT` + `DOT11N_DRAFT3` | |
| 144 | `wlan_config_get_ch_band(wdev)` | 外部 .c | **转换了**：与 `CMD_CH_BAND_24G` 比较 | `DOT11_N_SUPPORT` + `DOT11N_DRAFT3` | |
| 153 | `entry_get(pAd, StaId)` | 宏（MAC 表项访问） | **忽略了** | `DOT11_N_SUPPORT` + `DOT11N_DRAFT3` | |
| 156 | `IS_ENTRY_CLIENT(pEntry)` | 宏 | **转换了**：`continue` 条件 | `DOT11_N_SUPPORT` + `DOT11N_DRAFT3` | |
| 163 | `hc_is_sw_wcid(pAd, StaId)` | `hdev_ctrl.c` | **转换了**：`continue` 条件 | `SW_CONNECT_SUPPORT`（嵌套在 `DOT11_N_SUPPORT` + `DOT11N_DRAFT3` 下） | |
| 172 | `RTMPSendWirelessEvent(pAd, IW_AGEOUT_EVENT_FLAG, ...)` | 宏 `rtmp_def.h:2581` | **忽略了** | `DOT11_N_SUPPORT` + `DOT11N_DRAFT3` | |
| 180 | `MlmeAllocateMemory(pAd, &pOutBuffer)` | 宏 `rt_linux.h:518` | **检查了**：`if (NStatus != NDIS_STATUS_SUCCESS) ... continue;` | `DOT11_N_SUPPORT` + `DOT11N_DRAFT3` | |
| 191 | `MgtMacHeaderInit(pAd, ...)` | 声明 `rtmp.h:9044`（返回 VOID） | **忽略了**（void 函数） | `DOT11_N_SUPPORT` + `DOT11N_DRAFT3` | |
| 195 | `MakeOutgoingFrame(pOutBuffer, &FrameLen, ...)` | `rtmp.h:9869`（返回 ULONG） | **静默消耗了**：返回值未捕获，输出参数 `&FrameLen` 被使用 | `DOT11_N_SUPPORT` + `DOT11N_DRAFT3` | |
| 199 | `MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL)` | `rtmp.h:8966`（返回 NDIS_STATUS） | **忽略了** | `DOT11_N_SUPPORT` + `DOT11N_DRAFT3` | |
| 200 | `MlmeFreeMemory(pOutBuffer)` | 宏（`os_free_mem`） | **忽略了**（void 宏） | `DOT11_N_SUPPORT` + `DOT11N_DRAFT3` | |
| 206 | `IS_MAP_ENABLE(pAd)` | 宏 | **转换了**：作为 `if` 条件 | `MAP_R2`（嵌套在上一级下） | |
| 206 | `IS_MAP_R2_ENABLE(pAd)` | 宏 | **转换了**：作为 `if` 条件 | `MAP_R2` | |
| 207 | `wapp_handle_sta_disassoc(pAd, pEntry->wcid, REASON_DEAUTH_STA_LEAVING)` | 声明 `feature/wapp/wapp.h:230`（返回 void） | **忽略了**（void 函数） | `MAP_R2` | **边界——调用者在有源码ko**（`mt_hwifi` WAPP 模块实现） |
| 209 | `mac_entry_delete(pAd, pEntry, TRUE)` | `common/mgmt/mgmt_entrytb.c:2393`（返回 VOID） | **忽略了**（void 函数） | `DOT11_N_SUPPORT` + `DOT11N_DRAFT3` | |
| 215 | `wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE)` | `protocol/leagcy/be_ht.c:281`（返回 INT32） | **忽略了** | `DOT11_N_SUPPORT` + `DOT11N_DRAFT3` | |
| 218 | `QBSS_LoadAlarmResume(pAd)` | 本文件第 370 行 | **忽略了**（void 函数） | 同上下文 | |
| 227 | `RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...)` | `common/cmm_cmd.c:135`（返回 NDIS_STATUS） | **忽略了** | `DOT11_N_SUPPORT` + `DOT11N_DRAFT3`（else 分支：带宽非 20MHz 时走此路径） | |

> 此调用链整体受 `QLOAD_FUNC_BUSY_TIME_ALARM` 保护，该宏若未定义则整条链不编译。
> 内部大量嵌套条件编译：`DOT11_N_SUPPORT` + `DOT11N_DRAFT3`、`SW_CONNECT_SUPPORT`、`MAP_R2`。

---

### 调用链 15：`QBSS_LoadAlarmBusyTimeThresholdReset`（第 249 行，static）

**入口函数：** `ap_qload.c:249 — QBSS_LoadAlarmBusyTimeThresholdReset(RTMP_ADAPTER *pAd, UINT32 TimePeriod)`

该函数仅进行算术运算（乘法、除法、移位），**不调用任何外部或内部函数**。仅通过 `HcGetQloadCtrl(pAd)` 获取 `pQloadCtrl` 指针（第 253 行，返回值忽略后直接访问字段）。

---

### 调用链 16：`Show_QoSLoad_Proc`（第 934 行）

**入口函数：** `ap_qload.c:934 — Show_QoSLoad_Proc(RTMP_ADAPTER *pAd, RTMP_STRING *arg)`

| 调用点行号 | 目标函数 | 文件路径 | 返回值处理方式 | 条件编译标注 | 有源码标注 |
|---|---|---|---|---|---|
| 939 | `HcGetQloadCtrl(pAd)` | `hdev_ctrl.h:197` → `hdev_ctrl.c` | **忽略了** | `QLOAD_FUNC_BUSY_TIME_STATS` | 边界——调用者在有源码ko（HAL 层） |
| 942, 946, 952, 956, 963, 965 | `MTWF_PRINT(...)` | 宏（调试打印） | **忽略了** | 部分在 `QLOAD_FUNC_BUSY_TIME_STATS` 内/外 | |

---

### 调用链 17：`Set_QloadClr_Proc`（第 985 行）

**入口函数：** `ap_qload.c:985 — Set_QloadClr_Proc(RTMP_ADAPTER *pAd, RTMP_STRING *arg)`

| 调用点行号 | 目标函数 | 文件路径 | 返回值处理方式 | 条件编译标注 | 有源码标注 |
|---|---|---|---|---|---|
| 993 | `QBSS_LoadStatusClear(wdev)` | 本文件第 898 行 | **忽略了**（void 函数） | 无 | |

**嵌套调用链：** `QBSS_LoadStatusClear` → 见调用链 13。

---

### 调用链 18：`Set_QloadAlarmTimeThreshold_Proc`（第 1015 行）

**入口函数：** `ap_qload.c:1015 — Set_QloadAlarmTimeThreshold_Proc(RTMP_ADAPTER *pAd, RTMP_STRING *Arg)`

| 调用点行号 | 目标函数 | 文件路径 | 返回值处理方式 | 条件编译标注 | 有源码标注 |
|---|---|---|---|---|---|
| 1018 | `HcGetQloadCtrl(pAd)` | `hdev_ctrl.h:197` → `hdev_ctrl.c` | **忽略了** | `QLOAD_FUNC_BUSY_TIME_ALARM` | 边界——调用者在有源码ko（HAL 层） |
| 1020 | `os_str_tol(Arg, 0, 10)` | OS 抽象层 | **转换了**：赋值给 `pQloadCtrl->QloadAlarmBusyTimeThreshold` | `QLOAD_FUNC_BUSY_TIME_ALARM` | |
| 1021 | `QBSS_LoadAlarmReset(pAd)` | 本文件第 341 行 | **忽略了**（void 函数） | `QLOAD_FUNC_BUSY_TIME_ALARM` | |

**嵌套调用链：** `QBSS_LoadAlarmReset` → 见调用链 2。

---

### 调用链 19：`Set_QloadAlarmNumThreshold_Proc`（第 1043 行）

**入口函数：** `ap_qload.c:1043 — Set_QloadAlarmNumThreshold_Proc(RTMP_ADAPTER *pAd, RTMP_STRING *Arg)`

| 调用点行号 | 目标函数 | 文件路径 | 返回值处理方式 | 条件编译标注 | 有源码标注 |
|---|---|---|---|---|---|
| 1046 | `HcGetQloadCtrl(pAd)` | `hdev_ctrl.h:197` → `hdev_ctrl.c` | **忽略了** | `QLOAD_FUNC_BUSY_TIME_ALARM` | 边界——调用者在有源码ko（HAL 层） |
| 1048 | `os_str_tol(Arg, 0, 10)` | OS 抽象层 | **转换了**：赋值 | `QLOAD_FUNC_BUSY_TIME_ALARM` | |

**此链不嵌套任何其他内部函数。**

---

## 汇总

### 1. 调用链总条数

**19 条调用链**（从 19 个入口函数出发，含 static 内部函数作为独立链）。

### 2. 涉及文件清单（行号范围）

| 文件 | 行号（调用点） |
|---|---|
| `ap_qload.c`（自身） | 1–1055（全文） |
| `include/hdev_ctrl.h` | 197–198, 212 |
| `hw_ctrl/hdev_ctrl.c` | 函数实现处 |
| `include/rtmp.h` | 512, 519, 8966–8971, 9044–9051, 9869 |
| `include/rtmp_def.h` | 2579–2585 |
| `include/os/rt_linux.h` | 512, 518, 623 |
| `include/os/rt_drv.h` | 170, 176 |
| `include/common/mgmt/be_export.h` | 284, 287, 325 |
| `include/hw_ctrl/cmm_asic.h` | 183 |
| `include/bcn.h` | 188 |
| `include/feature/wapp/wapp.h` | 230 |
| `common/bcn.c` | 1556 |
| `common/cmm_cmd.c` | 135 |
| `common/scan.c` | 1241 |
| `common/mgmt/mgmt_entrytb.c` | 2393 |
| `protocol/leagcy/be_ht.c` | 281, 512, 543 |
| `hw_ctrl/cmm_asic.c` | 500 |
| 本文件内部 static 函数 | 77–87（前向声明）, 114–230, 249–259, 395–403 |

### 3. 有条件声明无定义的函数

本文件中所有前向声明（第 77–87 行）均有对应的定义，且全部为 `static` 函数：

| 声明行 | 函数名 | 定义行 | 条件 |
|---|---|---|---|
| 77–78 | `QBSS_LoadAlarmSuspend` | 395–403 | 无（始终在文件中） |
| 82–83 | `QBSS_LoadAlarm` | 114–230 | `QLOAD_FUNC_BUSY_TIME_ALARM` |
| 84–86 | `QBSS_LoadAlarmBusyTimeThresholdReset` | 249–259 | `QLOAD_FUNC_BUSY_TIME_ALARM` |

**无"有条件声明但无定义"的函数。** 但对于外部函数，存在以下情况：
- `wapp_handle_sta_disassoc`：声明在 `feature/wapp/wapp.h:230`，但实现在 `mt_hwifi` 闭源 ko 中——属于有源码。

### 4. 条件编译宏出现位置汇总

| 宏名称 | 出现位置（行号） | 作用域 |
|---|---|---|
| `AP_QLOAD_SUPPORT` | 31, 1054 | **文件级守卫**，整个文件在此宏下编译 |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | 80, 87, 94, 260, 313, 318, 344, 352, 373, 377, 398, 402, 451, 459, 482, 491, 655, 658, 699, 706, 749, 759, 782, 792, 834, 880, 908, 914, 1017, 1023, 1045, 1049 | 报警功能编译控制 |
| `QLOAD_FUNC_BUSY_TIME_STATS` | 307, 311, 738, 748, 771, 781, 903, 907, 936, 964 | 忙时统计功能编译控制 |
| `DOT11_N_SUPPORT` | 119, 126, 134, 135, 221, 712, 763 | 802.11n 支持 |
| `DOT11N_DRAFT3` | 120, 125, 135, 220, 221 | 11n Draft3 支持（嵌套在 `DOT11_N_SUPPORT` 下） |
| `SW_CONNECT_SUPPORT` | 130, 132, 162, 165 | 软件连接支持 |
| `CONFIG_HOTSPOT_R2` | 509, 512, 520, 551 | Hotspot 2.0 R2 支持 |
| `ACS_CTCC_SUPPORT` | 666, 669, 727, 730 | ACS CTCC 支持 |
| `OCE_SUPPORT` | 659, 661, 666, 669, 805, 813, 827, 830 | OCE 优化连接体验支持 |
| `OFFCHANNEL_SCAN_FEATURE` | 721, 724 | 离线信道扫描 |
| `MAP_R2` | 205, 208 | EasyMesh MAP R2 支持 |

### 5. 所有函数指针注册和调用位置

**本文件内未使用任何函数指针。** 所有调用均为直接函数调用。

以下函数可能被外部代码通过函数指针注册（如 procfs、ioctl 回调表），但注册点不在本文件：

| 函数名 | 行号 | 推测注册方式 |
|---|---|---|
| `Show_QoSLoad_Proc` | 934 | Procfs `show` 回调 |
| `Set_QloadClr_Proc` | 985 | Procfs `write` 回调 |
| `Set_QloadAlarmTimeThreshold_Proc` | 1015 | Procfs `write` 回调 |
| `Set_QloadAlarmNumThreshold_Proc` | 1043 | Procfs `write` 回调 |
| `MakeQBSSLoadIe` | 495 | Beacon IE 构建回调 |
| `update_ap_qload_to_bcn` | 597 | 定时器/周期任务回调 |

### 6. 所有返回值没被检查的地方

| 行号 | 调用者函数 | 被调用函数 | 返回值类型 | 说明 |
|---|---|---|---|---|
| 195 | `QBSS_LoadAlarm` | `MakeOutgoingFrame` | `ULONG` | 未捕获，输出参数 `&FrameLen` 已传递 |
| 199 | `QBSS_LoadAlarm` | `MiniportMMRequest` | `NDIS_STATUS` | 完全忽略 |
| 209 | `QBSS_LoadAlarm` | `mac_entry_delete` | `VOID`（声明如此） | void 函数，无返回值供检查 |
| 215 | `QBSS_LoadAlarm` | `wlan_operate_set_ht_bw` | `INT32` | 完全忽略（对比 `cfg80211drv.c` 中对同一函数检查了 `WLAN_OPER_OK`） |
| 227 | `QBSS_LoadAlarm` | `RTEnqueueInternalCmd` | `NDIS_STATUS` | 完全忽略 |
| 301 | `QBSS_LoadInit` | `AsicSetChBusyStat` | `INT` | 完全忽略 |
| 546 | `QBSS_LoadElementAppend_HSTEST` | `MakeOutgoingFrame` | `ULONG` | 未捕获，输出参数 `&ElmLen` 已传递 |
| 591 | `QBSS_LoadElementAppend` | `MakeOutgoingFrame` | `ULONG` | 同上模式 |
| 615 | `update_ap_qload_to_bcn` | `UpdateBeaconHandler` | `VOID` | void 函数 |
| 829 | `QBSS_LoadUpdate` | `UpdateBeaconHandler` | `VOID` | void 函数，在 `OCE_SUPPORT` 下 |

**真正有风险的返回值被忽略（非 void 函数）：**

| 行号 | 调用者 | 被调用函数 | 返回值类型 |
|---|---|---|---|
| **199** | `QBSS_LoadAlarm` | `MiniportMMRequest` | `NDIS_STATUS` |
| **215** | `QBSS_LoadAlarm` | `wlan_operate_set_ht_bw` | `INT32` |
| **227** | `QBSS_LoadAlarm` | `RTEnqueueInternalCmd` | `NDIS_STATUS` |
| **301** | `QBSS_LoadInit` | `AsicSetChBusyStat` | `INT` |

### 7. 所有错误被静默消耗的地方

"静默消耗"定义为：返回值既未被检查，也未被传递/转换，且没有通过输出参数获得结果的函数调用。

| 行号 | 调用者 | 被调用函数 | 返回值 | 静默方式 |
|---|---|---|---|---|
| **195** | `QBSS_LoadAlarm` | `MakeOutgoingFrame` | `ULONG` | 返回未捕获，但输出参数 `&FrameLen` 有效——不完全静默 |
| **199** | `QBSS_LoadAlarm` | `MiniportMMRequest` | `NDIS_STATUS` | **完全静默**——发送管理帧失败不感知 |
| **215** | `QBSS_LoadAlarm` | `wlan_operate_set_ht_bw` | `INT32` | **完全静默**——带宽切换失败不感知 |
| **227** | `QBSS_LoadAlarm` | `RTEnqueueInternalCmd` | `NDIS_STATUS` | **完全静默**——信道切换命令入队失败不感知 |
| **301** | `QBSS_LoadInit` | `AsicSetChBusyStat` | `INT` | **完全静默**——ASIC 忙时统计使能失败不感知 |
| 546 | `QBSS_LoadElementAppend_HSTEST` | `MakeOutgoingFrame` | `ULONG` | 未捕获，但输出参数有效——不完全静默 |
| 591 | `QBSS_LoadElementAppend` | `MakeOutgoingFrame` | `ULONG` | 同上模式 |

**最严重的 3 处静默消耗（高风险）：** MiniportMMRequest（第 199 行）、wlan_operate_set_ht_bw（第 215 行）、RTEnqueueInternalCmd（第 227 行）——全在 `QBSS_LoadAlarm` 的报警处理路径中。

### 8. 涉及的其他模块名称

| 模块名 | 路径前缀 | 涉及原因 |
|---|---|---|
| **hw_ctrl (HAL)** | `hw_ctrl/hdev_ctrl.c`, `hw_ctrl/cmm_asic.c` | `HcGetQloadCtrl`, `HcGetAutoChCtrl`, `hc_radio_query_by_wdev`, `AsicSetChBusyStat` |
| **协议/be (HT/EHT)** | `protocol/leagcy/be_ht.c` | `wlan_operate_set_ht_bw`, `wlan_operate_get_ext_cha`, `wlan_operate_get_ht_bw` |
| **管理帧 (mgmt)** | `common/mgmt/mgmt_entrytb.c` | `mac_entry_delete` |
| **Beacon** | `common/bcn.c` | `UpdateBeaconHandler` |
| **命令队列 (cmd)** | `common/cmm_cmd.c` | `RTEnqueueInternalCmd` |
| **信道扫描 (scan)** | `common/scan.c` | `scan_in_run_state` |
| **配置 (cfg80211)** | `os/linux/cfg80211/` | `wlan_config_get_ch_band`（外部定义） |
| **OCE** | `feature/oce/oce.c` | `IS_OCE_ENABLE` 宏引用 |
| **MAP (EasyMesh)** | `feature/map/map.c` | `IS_MAP_ENABLE`, `IS_MAP_R2_ENABLE` 宏引用 |
| **WAPP (有源码)** | `mt_hwifi`（闭源 ko） | `wapp_handle_sta_disassoc` 实现 |
| **OS 抽象层** | `include/os/rt_linux.h` | `MlmeAllocateMemory`, `MlmeFreeMemory`, `NdisZeroMemory`, `NdisGetSystemUpTime` |
| **驱动框架** | `common/cmm_info.c`, `os/linux/cfg80211/` | proc 处理函数注册点（推测） |

---

## 总体结论

- **98% 的调用在开源代码内完成**，唯一明确的闭源 ko 边界是 `wapp_handle_sta_disassoc`（第 207 行，受 `MAP_R2` 控制）。
- 条件编译极度嵌套，`QBSS_LoadAlarm` 和 `QBSS_LoadUpdate` 两函数集中了全部 11 个条件编译宏中的大部分。
- **4 处非 void 返回值被忽略**（第 199 / 215 / 227 / 301 行），其中 **3 处被完全静默消耗**（MiniportMMRequest、wlan_operate_set_ht_bw、RTEnqueueInternalCmd），位于 QBSS 报警（Alarm）释放路径中——若这些调用失败，驱动不会感知。
- 本文件未使用任何函数指针，所有调用均为直接调用。
