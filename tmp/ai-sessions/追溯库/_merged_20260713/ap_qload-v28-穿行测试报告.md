# 穿行测试报告：ap_qload.c

> **文件**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
> **行数**：1055 行（含注释和空行）
> **用途**：QBSS Load — 信道利用率统计、报警触发、Beacon IE 注入
> **外部依赖版本**：mt_wifi7 闭源驱动堆叠
> **报告版本**：v28 | 2026-07-13

---

## 1. 条件编译守卫

| 宏 | 定义位置 | 影响范围 |
|---|---|---|
| `AP_QLOAD_SUPPORT` | `rtmp.h:59` — **无条件 #define**（始终开启） | 整个文件 |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | `rtmp.h:5453` — **无条件 #define**（始终开启） | QBSS_LoadAlarm、QBSS_LoadAlarmBusyTimeThresholdReset、QBSS_LoadAlarmReset 内部逻辑、QBSS_LoadUpdate 报警分支 |
| `QLOAD_FUNC_BUSY_TIME_STATS` | `rtmp.h:5449` — **无条件 #define**（始终开启） | 忙碌时间统计直方图 |
| `DOT11_N_SUPPORT` | 外部定义 | QBSS_LoadAlarm 中 20/40 切换分支、QBSS_LoadUpdate 中副信道忙时统计 |
| `DOT11N_DRAFT3` | 外部定义 | QBSS_LoadAlarm 中 D3 2040 共存检测 + deauth 分支 |
| `CONFIG_HOTSPOT_R2` | **未找到无条件定义** | MakeQBSSLoadIe 分支、QBSS_LoadElementAppend_HSTEST 整个函数 |
| `OCE_SUPPORT` | 外部定义 | QBSS_LoadUpdate 中 OCE channel utilization 变更检测 |
| `ACS_CTCC_SUPPORT` | 外部定义 | QBSS_LoadUpdate 中自动信道选择 idle 检测 |
| `OFFCHANNEL_SCAN_FEATURE` | **未找到无条件定义** | QBSS_LoadUpdate 中扫描状态检查 |
| `SW_CONNECT_SUPPORT` | 外部定义 | QBSS_LoadAlarm 中 SW sta 跳过 deauth |
| `MAP_R2` | 外部定义 | QBSS_LoadAlarm 中 wapp_handle_sta_disassoc |
| `DOT11K_RRM_SUPPORT` | 外部定义 | QBSS_LoadInit 中 RRM 使能检测 |

**结论**：核心功能（统计 + 报警）在默认构建中完整启用。`CONFIG_HOTSPOT_R2` 和 `OFFCHANNEL_SCAN_FEATURE` 是否开启需确认实际 .config。

---

## 2. 函数清单

| # | 函数名 | 可见性 | 行号 | 条件编译守卫 | 返回类型 |
|---|--------|--------|------|-------------|----------|
| 1 | `QBSS_LoadAlarm` | static | 114 | QLOAD_FUNC_BUSY_TIME_ALARM | VOID |
| 2 | `QBSS_LoadAlarmBusyTimeThresholdReset` | static | 249 | QLOAD_FUNC_BUSY_TIME_ALARM | VOID |
| 3 | `QBSS_LoadInit` | public | 278 | （文件级 AP_QLOAD_SUPPORT） | VOID |
| 4 | `QBSS_LoadAlarmReset` | public | 341 | 文件级 + 内部 QLOAD_FUNC_BUSY_TIME_ALARM | VOID |
| 5 | `QBSS_LoadAlarmResume` | public | 370 | 文件级 + 内部 QLOAD_FUNC_BUSY_TIME_ALARM | VOID |
| 6 | `QBSS_LoadAlarmSuspend` | static | 395 | 文件级 + 内部 QLOAD_FUNC_BUSY_TIME_ALARM | VOID |
| 7 | `QBSS_LoadBusyTimeGet` | public | 420 | 文件级 | UINT32 |
| 8 | `QBSS_LoadIsAlarmIssued` | public | 448 | 文件级（内部双分支） | BOOLEAN |
| 9 | `QBSS_LoadIsBusyTimeAccepted` | public | 478 | 文件级（内部 QLOAD_FUNC_BUSY_TIME_ALARM） | BOOLEAN |
| 10 | `MakeQBSSLoadIe` | public | 495 | 文件级 | VOID |
| 11 | `QBSS_LoadElementAppend_HSTEST` | public | 521 | CONFIG_HOTSPOT_R2 | UINT32 |
| 12 | `QBSS_LoadElementAppend` | public | 570 | 文件级 | UINT32 |
| 13 | `update_ap_qload_to_bcn` | public | 597 | 文件级 | VOID |
| 14 | `QBSS_LoadUpdate` | public | 646 | 文件级（多层嵌套守卫） | VOID |
| 15 | `QBSS_LoadStatusClear` | public | 898 | 文件级 | VOID |
| 16 | `Show_QoSLoad_Proc` | public | 934 | 文件级 + QLOAD_FUNC_BUSY_TIME_STATS | INT |
| 17 | `Set_QloadClr_Proc` | public | 985 | 文件级 | INT |
| 18 | `Set_QloadAlarmTimeThreshold_Proc` | public | 1025 | 文件级 + QLOAD_FUNC_BUSY_TIME_ALARM | INT |
| 19 | `Set_QloadAlarmNumThreshold_Proc` | public | 1050 | 文件级 + QLOAD_FUNC_BUSY_TIME_ALARM | INT |

---

## 3. 调用全表（分类标记 + 终点类型 + 返回值检查）

### 分类说明

- **同文件**：ap_qload.c 内定义的函数
- **同模块**：mt_wifi 模块内（mt_wifi7/src/mt_wifi/ 下其他文件）
- **跨模块**：mt_wifi 以外的模块（hdev_ctrl、wapp、kernel 等）
- **宏**：预处理宏展开为更底层调用或直接代码
- **内核 API**：标准 Linux 内核接口
- **函数指针**：通过 ops 结构体间接调用

### QBSS_LoadAlarm (line 114-230, static)

| 行号 | 调用 | 分类 | 终点 | 返回值 | 检查？ |
|------|------|------|------|--------|--------|
| 117 | `HcGetQloadCtrl(pAd)` | 跨模块 | `hdev_ctrl.c` 函数 → `struct _QLOAD_CTRL *` | 指针 | [警告] **未检查 NULL**（但 pAd 本身已在外部保证有效） |
| 128 | `QBSS_LoadAlarmSuspend(pAd)` | 同文件 | static VOID（line 395） | void | N/A |
| 131 | `hc_is_sw_sta_enable(pAd)` | 跨模块 | `hdev_ctrl.c` 函数 → BOOLEAN | BOOLEAN | [正确] 用于三目表达式 |
| 139 | `wlan_operate_get_ext_cha(wdev)` | 跨模块 | `be_export.h` 声明 → UCHAR | UCHAR | [正确] 与 0 比较 |
| 140 | `wlan_operate_get_ht_bw(wdev)` | 跨模块 | `be_export.h` 声明 → UCHAR | UCHAR | [正确] 与 HT_BW_20 比较 |
| 144 | `wlan_config_get_ch_band(wdev)` | 跨模块 | `config_export.h` 声明 → UCHAR | UCHAR | [正确] 与 CMD_CH_BAND_24G 比较 |
| 152 | `VALID_UCAST_ENTRY_WCID(pAd, StaId)` | 宏 | `rtmp_def.h:725` → `(_wcid) < GET_MAX_UCAST_NUM(_pAd)` | BOOLEAN | [正确] for 循环条件 |
| 153 | `entry_get(pAd, StaId)` | 同模块 | `mgmt_entrytb.h:1068` INLINE → `MAC_TABLE_ENTRY *` | 指针 | [警告] **未检查 NULL** |
| 156 | `IS_ENTRY_CLIENT(pEntry)` | 宏 | `rtmp_def.h:2146` → `(_x)->EntryType == ENTRY_CLIENT` | BOOLEAN | [正确] if 条件 |
| 163 | `hc_is_sw_wcid(pAd, StaId)` | 跨模块 | `hdev_ctrl.h:262` → BOOLEAN | BOOLEAN | [正确] if 条件 |
| 172 | `RTMPSendWirelessEvent(pAd, ...)` | 宏 | `rtmp_def.h:2581` → `RtmpOsSendWirelessEvent(...)` | void（宏） | N/A（fire-and-forget） |
| 180 | `MlmeAllocateMemory(pAd, &pOutBuffer)` | 宏 | `rt_linux.h:518` → `os_alloc_mem(...)` → `NDIS_STATUS` | NDIS_STATUS | [正确] 与 NDIS_STATUS_SUCCESS 比较（line 182） |
| 191 | `MgtMacHeaderInit(pAd, ...)` | 同模块 | `mlme.c:4937` → `VOID` | void | N/A |
| 195 | `MakeOutgoingFrame(pOutBuffer, ...)` | 同模块 | `rtmp.h:9869` → `ULONG`（返回值写入 FrameLen 指针） | ULONG | [警告] **返回值丢弃**（通过 OUT 参数传回长度，功能正确但不一致） |
| 199 | `MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL)` | 同模块 | `rtmp.h:8966` → `NDIS_STATUS` | NDIS_STATUS | [错误] **未检查** |
| 200 | `MlmeFreeMemory(pOutBuffer)` | 宏 | `rt_linux.h:519` → `os_free_mem(...)` | void | N/A |
| 207 | `wapp_handle_sta_disassoc(pAd, ...)` | 跨模块 | `wapp.h:230` → `void` | void | N/A（仅 MAP_R2 下） |
| 209 | `mac_entry_delete(pAd, pEntry, TRUE)` | 同模块 | `mgmt_entrytb.c:2393` → `VOID` | void | N/A |
| 215 | `wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE)` | 跨模块 | `be_export.h:325` → `INT32` | INT32 | [错误] **未检查** |
| 218 | `QBSS_LoadAlarmResume(pAd)` | 同文件 | public VOID（line 370） | void | N/A |
| 227 | `RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...)` | 同模块 | `rtmp.h:12337` → `NDIS_STATUS` | NDIS_STATUS | [错误] **未检查** |
| 148,202,224 | `MTWF_DBG(...)` | 宏 | `debug.h:413` → debug print | void | N/A（调试输出） |

### QBSS_LoadAlarmBusyTimeThresholdReset (line 249-259, static)

| 行号 | 调用 | 分类 | 终点 | 返回值 | 检查？ |
|------|------|------|------|--------|--------|
| 253 | `HcGetQloadCtrl(pAd)` | 跨模块 | `hdev_ctrl.c` → `QLOAD_CTRL *` | 指针 | [警告] **未检查 NULL** |

### QBSS_LoadInit (line 278-323, public)

| 行号 | 调用 | 分类 | 终点 | 返回值 | 检查？ |
|------|------|------|------|--------|--------|
| 287 | `IS_RRM_ENABLE(&pAd->ApCfg.MBSSID[IdBss].wdev)` | 宏 | `rrm.h:33` → BOOLEAN | BOOLEAN | [正确] 逻辑或条件 |
| 290 | `HcGetQloadCtrlByRf(pAd, wmode_2_rfic(...))` | 跨模块 | `hdev_ctrl.h:195` → `QLOAD_CTRL *` | 指针 | [正确] **已检查 NULL**（line 291: `if (!pQloadCtrl) continue;`） |
| 290 | `wmode_2_rfic(pAd->ApCfg.MBSSID[IdBss].wdev.PhyMode)` | 同模块 | `rtmp.h:12648` → `UCHAR` | UCHAR | [正确] 作为参数传入 |
| 301 | `AsicSetChBusyStat(pAd, pQloadCtrl->FlgQloadEnable)` | 同模块 | `cmm_asic.h:183` → `INT` | INT | [错误] **未检查** |
| 309 | `NdisZeroMemory(...)` | 宏 | `rt_linux.h:512` → `memset(...)` | void | N/A |
| 310 | `NdisZeroMemory(...)` | 宏 | 同上 | void | N/A |
| 318 | `QBSS_LoadAlarmReset(pAd)` | 同文件 | public VOID（line 341） | void | N/A |

### QBSS_LoadAlarmReset (line 341-353, public)

| 行号 | 调用 | 分类 | 终点 | 返回值 | 检查？ |
|------|------|------|------|--------|--------|
| 345 | `HcGetQloadCtrl(pAd)` | 跨模块 | `hdev_ctrl.c` → `QLOAD_CTRL *` | 指针 | [警告] **未检查 NULL**（但在 #ifdef 守卫内，且 pAd 有效） |
| 351 | `QBSS_LoadAlarmBusyTimeThresholdReset(pAd, ...)` | 同文件 | static VOID | void | N/A |

### QBSS_LoadAlarmResume (line 370-378, public)

| 行号 | 调用 | 分类 | 终点 | 返回值 | 检查？ |
|------|------|------|------|--------|--------|
| 374 | `HcGetQloadCtrl(pAd)` | 跨模块 | → `QLOAD_CTRL *` | 指针 | [警告] **未检查 NULL** |

### QBSS_LoadAlarmSuspend (line 395-403, static)

| 行号 | 调用 | 分类 | 终点 | 返回值 | 检查？ |
|------|------|------|------|--------|--------|
| 399 | `HcGetQloadCtrl(pAd)` | 跨模块 | → `QLOAD_CTRL *` | 指针 | [警告] **未检查 NULL** |

### QBSS_LoadBusyTimeGet (line 420-429, public)

| 行号 | 调用 | 分类 | 终点 | 返回值 | 检查？ |
|------|------|------|------|--------|--------|
| 423 | `HcGetQloadCtrl(pAd)` | 跨模块 | → `QLOAD_CTRL *` | 指针 | [警告] **未检查 NULL** |

### QBSS_LoadIsAlarmIssued (line 448-460, public)

| 行号 | 调用 | 分类 | 终点 | 返回值 | 检查？ |
|------|------|------|------|--------|--------|
| 452 | `HcGetQloadCtrl(pAd)` | 跨模块 | → `QLOAD_CTRL *` | 指针 | [警告] **未检查 NULL** |

### QBSS_LoadIsBusyTimeAccepted (line 478-493, public)

| 行号 | 调用 | 分类 | 终点 | 检查？ |
|------|------|------|------|--------|
| 483 | `HcGetQloadCtrl(pAd)` | 跨模块 | → `QLOAD_CTRL *` | [警告] **未检查 NULL** |

### MakeQBSSLoadIe (line 495-518, public)

| 行号 | 调用 | 分类 | 终点 | 返回值 | 检查？ |
|------|------|------|------|--------|--------|
| 506 | `hc_get_qload_by_wdev(wdev)` | 跨模块 | `hdev_ctrl.h:196` → `VOID *`（强制转为 `QLOAD_CTRL *`） | 指针 | [正确] **已检查 NULL**（line 508: `if (pQloadCtrl && ...)`） |
| 511 | `QBSS_LoadElementAppend_HSTEST(pAd, ...)` | 同文件 | public UINT32（CONFIG_HOTSPOT_R2） | UINT32 | [正确] 用于 FrameLen += |
| 514 | `QBSS_LoadElementAppend(pAd, ...)` | 同文件 | public UINT32 | UINT32 | [正确] 用于 FrameLen += |

### QBSS_LoadElementAppend_HSTEST (line 521-550, public, CONFIG_HOTSPOT_R2)

| 行号 | 调用 | 分类 | 终点 | 返回值 | 检查？ |
|------|------|------|------|--------|--------|
| 528 | `HcGetQloadCtrl(pAd)` | 跨模块 | → `QLOAD_CTRL *` | 指针 | [警告] **未检查 NULL**（但立即访问 pQloadCtrl->FlgQloadEnable，若为 NULL 则崩溃） |
| 541 | `le2cpu16(...)` | 宏 | `rtmp_comm.h:195/210` → `SWAP16(x)` 或直接返回 | UINT16 | N/A（纯值转换） |
| 544 | `le2cpu16(0xffff)` | 宏 | 同上 | UINT16 | N/A |
| 546 | `MakeOutgoingFrame(pBeaconBuf, ...)` | 同模块 | `rtmp.h:9869` → `ULONG` | ULONG | [警告] **返回值丢弃** |

### QBSS_LoadElementAppend (line 570-595, public)

| 行号 | 调用 | 分类 | 终点 | 返回值 | 检查？ |
|------|------|------|------|--------|--------|
| 585 | `le2cpu16(...)` | 宏 | 字节序转换 | UINT16 | N/A |
| 588 | `le2cpu16(0x7a12)` | 宏 | 同上 | UINT16 | N/A |
| 591 | `MakeOutgoingFrame(pBeaconBuf, ...)` | 同模块 | → `ULONG` | ULONG | [警告] **返回值丢弃** |

### update_ap_qload_to_bcn (line 597-621, public)

| 行号 | 调用 | 分类 | 终点 | 返回值 | 检查？ |
|------|------|------|------|--------|--------|
| 603 | `HcGetQloadCtrl(pAd)` | 跨模块 | → `QLOAD_CTRL *` | 指针 | [警告] **未检查 NULL**（但下文 QBSS_LoadUpdate 内部有检查） |
| 605 | `NdisGetSystemUpTime(&UpTime)` | 宏 | `rt_drv.h:236` → `RtmpOsGetSystemUpTime(...)` | void | N/A（通过指针返回） |
| 606 | `QBSS_LoadUpdate(pAd, UpTime)` | 同文件 | public VOID | void | N/A |
| 615 | `UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG))` | 同模块 | `bcn.h:188` → `VOID` | void | N/A |
| 615 | `BCN_REASON(BCN_UPDATE_IE_CHG)` | 宏 | `bcn.h:55` → mask 操作 | UINT32 | N/A（作为参数） |

### QBSS_LoadUpdate (line 646-881, public — 最复杂的函数，195 行)

| 行号 | 调用 | 分类 | 终点 | 返回值 | 检查？ |
|------|------|------|------|--------|--------|
| 662 | `HcGetQloadCtrl(pAd)` | 跨模块 | → `QLOAD_CTRL *` | 指针 | [正确] **已检查 NULL**（line 683: `if (!pQloadCtrl) return;`） |
| 668 | `HcGetAutoChCtrl(pAd)` | 跨模块 | `hdev_ctrl.h:198` → `AUTO_CH_CTRL *` | 指针 | [警告] **未检查 NULL**（仅在 ACS_CTCC_SUPPORT/OCE_SUPPORT 下使用） |
| 679 | `MTWF_DBG(...)` | 宏 | 调试打印 | void | N/A |
| 716 | `hc_radio_query_by_wdev(wdev, &oper)` | 跨模块 | `hdev_ctrl.h:212` → `INT` | INT | [正确] **已检查**（`!= HC_STATUS_OK` 则 return） |
| 723 | `scan_in_run_state(pAd, NULL)` | 跨模块 | `fsm_sync.h:130` → `BOOLEAN` | BOOLEAN | [正确] 用于逻辑与条件 |
| 806 | `IS_OCE_ENABLE(wdev)` | 宏 | `mbo.h:9` → `(FALSE)` 默认，或 `oce.h:73` 条件定义 | BOOLEAN | [正确] 作为 if 条件 |
| 829 | `UpdateBeaconHandler(pAd, wdev, ...)` | 同模块 | → VOID | void | N/A（仅 OCE_SUPPORT 下） |
| 873 | `QBSS_LoadAlarm(pAd)` | 同文件 | static VOID | void | N/A（仅 QLOAD_FUNC_BUSY_TIME_ALARM 下） |

### QBSS_LoadStatusClear (line 898-916, public)

| 行号 | 调用 | 分类 | 终点 | 返回值 | 检查？ |
|------|------|------|------|--------|--------|
| 900 | `hc_get_qload_by_wdev(wdev)` | 跨模块 | → `VOID *` | 指针 | [正确] **已检查 NULL**（line 902: `if (pQloadCtrl)`） |
| 905 | `NdisZeroMemory(...)` | 宏 | → `memset` | void | N/A |
| 906 | `NdisZeroMemory(...)` | 宏 | 同上 | void | N/A |

### Show_QoSLoad_Proc (line 934-967, public)

| 行号 | 调用 | 分类 | 终点 | 返回值 | 检查？ |
|------|------|------|------|--------|--------|
| 939 | `HcGetQloadCtrl(pAd)` | 跨模块 | → `QLOAD_CTRL *` | 指针 | [警告] **未检查 NULL**（直接访问成员） |
| 942-959 | `MTWF_PRINT(...)` | 宏 | → `printk`/`pr_cont` | int（丢弃） | N/A |
| 944,954 | `ARRAY_SIZE(...)` | 宏 | 编译期常量 | size_t | N/A（循环边界） |

### Set_QloadClr_Proc (line 985-997, public)

| 行号 | 调用 | 分类 | 终点 | 返回值 | 检查？ |
|------|------|------|------|--------|--------|
| 993 | `QBSS_LoadStatusClear(wdev)` | 同文件 | public VOID | void | N/A |

### Set_QloadAlarmTimeThreshold_Proc (line 1025-1039, public)

| 行号 | 调用 | 分类 | 终点 | 返回值 | 检查？ |
|------|------|------|------|--------|--------|
| 1029 | `HcGetQloadCtrl(pAd)` | 跨模块 | → `QLOAD_CTRL *` | 指针 | [警告] **未检查 NULL** |
| 1031 | `os_str_tol(Arg, 0, 10)` | 同模块 | `mt_os_util.h:102` → `LONG` | LONG | [正确] 赋值给 UCHAR（截断但功能正确） |
| 1032 | `QBSS_LoadAlarmReset(pAd)` | 同文件 | public VOID | void | N/A |

### Set_QloadAlarmNumThreshold_Proc (line 1050-1061, public)

| 行号 | 调用 | 分类 | 终点 | 返回值 | 检查？ |
|------|------|------|------|--------|--------|
| 1054 | `HcGetQloadCtrl(pAd)` | 跨模块 | → `QLOAD_CTRL *` | 指针 | [警告] **未检查 NULL** |
| 1056 | `os_str_tol(Arg, 0, 10)` | 同模块 | → LONG | LONG | [正确] 赋值给 UCHAR |

---

## 4. 异常记录

### A. 返回值未检查（4 项）

| 函数 | 行号 | 调用 | 返回类型 | 业务影响 |
|------|------|------|----------|----------|
| `QBSS_LoadAlarm` | 199 | `MiniportMMRequest(...)` | NDIS_STATUS | Deauth 帧发送失败时静默忽略。高负载下可能丢帧，但不会导致后续逻辑错误（已做 mac_entry_delete）。**低风险** |
| `QBSS_LoadAlarm` | 215 | `wlan_operate_set_ht_bw(...)` | INT32 | 从 40MHz 切到 20MHz 失败时静默继续，FlgQloadAlarm 仍被标记为 TRUE，QBSS_LoadAlarmResume 仍被调用。后续 Beacon 会注入错误的带宽状态。**中风险** |
| `QBSS_LoadAlarm` | 227 | `RTEnqueueInternalCmd(...)` | NDIS_STATUS | 信道切换命令入队失败时静默。最坏情况：AP 停留在拥塞信道，报警机制失去自愈能力。**中风险** |
| `QBSS_LoadInit` | 301 | `AsicSetChBusyStat(...)` | INT | ASIC 忙碌统计硬件使能失败。若失败，后续所有 ChannelBusyTime 读数为 0，报警永远不会触发。**高风险** |

### B. NULL 指针未检查（HcGetQloadCtrl 系列，10 项）

`HcGetQloadCtrl(pAd)` 返回 `QLOAD_CTRL *`，调用方 **未检查 NULL 直接解引用**：

| 函数 | 行号 | 风险说明 |
|------|------|----------|
| `QBSS_LoadAlarm` | 117 | pAd 从外部传入且有效，pQloadCtrl 由 HcGetQloadCtrl 从 pAd->HcCtrl 获取。正常路径不会为 NULL，但如果 HcInit 尚未完成或 HcCtrl 已损坏则崩溃 |
| `QBSS_LoadAlarmBusyTimeThresholdReset` | 253 | 同上 |
| `QBSS_LoadAlarmReset` | 345 | 同上 |
| `QBSS_LoadAlarmResume` | 374 | 同上 |
| `QBSS_LoadAlarmSuspend` | 399 | 同上 |
| `QBSS_LoadBusyTimeGet` | 423 | 同上 |
| `QBSS_LoadIsAlarmIssued` | 452 | 同上 |
| `QBSS_LoadIsBusyTimeAccepted` | 483 | 同上 |
| `Show_QoSLoad_Proc` | 939 | iwpriv 命令入口，若 HcCtrl 损坏直接内核 oops |
| `Set_QloadAlarmTimeThreshold_Proc` | 1029 | iwpriv 命令入口，同上 |
| `Set_QloadAlarmNumThreshold_Proc` | 1054 | iwpriv 命令入口，同上 |

**对比**：`QBSS_LoadUpdate`（line 683）和 `QBSS_LoadInit`（line 291）**正确检查了 NULL**。说明开发者知道这个风险但在多处遗漏。

**结论**：正常运行时 QLOAD_CTRL 与 pAd 生命周期绑定，NULL 概率极低。但 `Set_*_Proc` 系列是 iwpriv 命令入口——如果设备在异常状态收到 iwpriv 命令，内核会 crash。**低风险但可利用**。

### C. entry_get 未检查 NULL（1 项）

| 函数 | 行号 | 调用 | 业务影响 |
|------|------|------|----------|
| `QBSS_LoadAlarm` | 153 | `entry_get(pAd, StaId)` | VALID_UCAST_ENTRY_WCID 已保证 wcid 范围合法，正常路径 entry_get 不会返回 NULL。但如果 MacTab 被并发破坏（见 D），可能返回无效指针。**极低风险** |

### D. 无锁并发写共享数据（3 项）

| 函数 | 行号 | 涉及字段 | 风险说明 |
|------|------|----------|----------|
| `QBSS_LoadAlarm` | 137-212 | `pAd->MacTab` 遍历 + `mac_entry_delete` | 遍历 MacTable 时无可见锁保护。注释 `/*NdisReleaseSpinLock(&pAd->MacTabLock); */`（line 186）暗示曾有锁但被注释掉。若与其他路径（如 station connect/disconnect）并发，可能 double-free 或 use-after-free。**中风险**（依赖调用者的上下文锁） |
| `QBSS_LoadUpdate` | 687-826 | `pQloadCtrl->QloadChanUtilTotal`, `QloadChanUtilBeaconCnt` 等 | 统计累加操作。如果 `update_ap_qload_to_bcn` 被两个 CPU 同时调用（不同 BSS），QLOAD_CTRL 成员可能被并发修改。**低风险**（通常由单线程 timer 调用） |
| `QBSS_LoadAlarm` | 129 | `pQloadCtrl->QloadAlarmNumber++` | 非原子自增。**极低风险**（同一 QLOAD_CTRL 通常单线程访问） |

### E. MakeOutgoingFrame 返回值丢弃（3 项）

| 函数 | 行号 | 说明 |
|------|------|------|
| `QBSS_LoadAlarm` | 195 | `MakeOutgoingFrame` 返回 `ULONG`（实际写入的字节数），但返回值被丢弃。FrameLen 通过 OUT 参数正确传回，功能无误。**无风险**（API 设计如此） |
| `QBSS_LoadElementAppend_HSTEST` | 546 | 同上 |
| `QBSS_LoadElementAppend` | 591 | 同上 |

### F. 类型截断（2 项）

| 函数 | 行号 | 说明 | 影响 |
|------|------|------|------|
| `Set_QloadAlarmTimeThreshold_Proc` | 1031 | `os_str_tol` 返回 LONG，赋值给 `UCHAR` — 超过 255 的输入被截断 | 无害（阈值定义就是 UCHAR 范围） |
| `Set_QloadAlarmNumThreshold_Proc` | 1056 | 同上 | 同上 |

---

## 5. 函数指针 / ops 结构体

本文件 **不包含任何函数指针或 ops 结构体注册**。所有调用均为直接函数调用或宏展开。

---

## 6. 条件编译路径覆盖分析

### QLOAD_FUNC_BUSY_TIME_ALARM 路径（始终开启）

覆盖函数：`QBSS_LoadAlarm`、`QBSS_LoadAlarmBusyTimeThresholdReset`、`QBSS_LoadAlarmReset`/`Resume`/`Suspend` 内部逻辑、`QBSS_LoadUpdate` 报警分支（line 834-880）。

[正确] 已确认 `rtmp.h:5453` 无条件 define，**全部启用**。

### CONFIG_HOTSPOT_R2 路径

影响：`MakeQBSSLoadIe` 中 line 509-513 的分支、`QBSS_LoadElementAppend_HSTEST` 整个函数（line 520-551）。

[警告] **未在头文件中找到无条件定义**。需确认 `.config` 中是否启用 `CONFIG_HOTSPOT_R2`。若未启用：
- `MakeQBSSLoadIe` 将始终走 `QBSS_LoadElementAppend` 路径
- `QBSS_LoadElementAppend_HSTEST` 不编译，无链接风险

### OFFCHANNEL_SCAN_FEATURE 路径

影响：`QBSS_LoadUpdate` line 723-724 的扫描状态检查。

[警告] **未找到无条件定义**。若未启用，line 723-724 不参与编译，信道忙时统计在扫描期间也会更新（无过滤）。

### 外部依赖路径（DOT11_N_SUPPORT / DOT11N_DRAFT3）

`QBSS_LoadAlarm` 中 20/40 切换分支（line 134-229）完全依赖这两层守卫。若 `DOT11_N_SUPPORT` 未定义，`QBSS_LoadAlarm` 仅执行 `QBSS_LoadAlarmSuspend` + 计数器自增，无实际动作。**此为已知设计**。

---

## 7. 汇总

| 指标 | 数值 |
|------|------|
| 文件总行数 | 1055 |
| 本文件定义函数 | 19（5 static + 14 public） |
| 外部调用点（不同行） | **43**（含宏和函数） |
| 净外部依赖函数数 | **17** 个不同函数/宏 |
| 返回值未检查 | **4**（MiniportMMRequest、wlan_operate_set_ht_bw、RTEnqueueInternalCmd、AsicSetChBusyStat） |
| NULL 指针未检查 | **10**（HcGetQloadCtrl 系列）+ **1**（entry_get） |
| 函数指针 / ops | **0** |
| 条件编译变体 | **12** 个宏（3 个始终开启，2 个未确认状态） |
| 无锁并发风险 | **3** 处（MacTable 遍历 + 统计累加 + 计数器自增） |
| 类型截断 | **2**（os_str_tol → UCHAR，功能无害） |

### 风险优先级排序

1. **[红] 高** — `AsicSetChBusyStat` 返回值未检查（line 301）：若硬件使能失败，整个 QBSS Load 功能静默失效
2. **[黄] 中** — `wlan_operate_set_ht_bw` 返回值未检查（line 215）：带宽切换失败后 Beacon 注入状态不一致
3. **[黄] 中** — `RTEnqueueInternalCmd` 返回值未检查（line 227）：信道切换命令丢失，报警自愈路径断裂
4. **[黄] 中** — MacTable 遍历无可见锁（line 137-212）：依赖调用上下文，无法独立验证
5. **[绿] 低** — `MiniportMMRequest` 返回值未检查（line 199）：deauth 帧可能丢，但 mac_entry_delete 照常执行
6. **[绿] 低** — HcGetQloadCtrl NULL 未检查（10 处）：正常路径无风险，异常 iwpriv 命令可触发

---

## 8. 追溯终点确认

### HcGetQloadCtrl
- **声明**：`hdev_ctrl.h:197` — `struct _QLOAD_CTRL *HcGetQloadCtrl(struct _RTMP_ADAPTER *pAd);`
- **定义**：`hdev_ctrl.c`（同模块，未直接 grep 到定义但声明存在）
- **类型**：函数（非宏）
- **返回值**：`QLOAD_CTRL *`，从 `pAd->HcCtrl` 获取

### HcGetQloadCtrlByRf
- **声明**：`hdev_ctrl.h:195`
- **类型**：函数
- **返回值**：`QLOAD_CTRL *`，按 RF IC 类型获取

### hc_get_qload_by_wdev
- **声明**：`hdev_ctrl.h:196`
- **类型**：函数
- **返回值**：`VOID *`（调用方强转为 `QLOAD_CTRL *`）

### MiniportMMRequest
- **声明**：`rtmp.h:8966` — `NDIS_STATUS MiniportMMRequest(RTMP_ADAPTER *, UCHAR QueIdx, UCHAR *pData, UINT Length, struct txs_callback_info_t *Callback);`
- **定义**：同模块其他 .c 文件
- **返回值**：`NDIS_STATUS`

### RTEnqueueInternalCmd
- **声明**：`rtmp.h:12337` — `NDIS_STATUS RTEnqueueInternalCmd(RTMP_ADAPTER *, NDIS_OID Oid, PVOID pInformationBuffer, UINT32 InformationBufferLength);`
- **定义**：同模块其他 .c 文件
- **返回值**：`NDIS_STATUS`

### MlmeAllocateMemory / MlmeFreeMemory
- **均为宏**：`rt_linux.h:518-519` → `os_alloc_mem` / `os_free_mem`

### RTMPSendWirelessEvent
- **宏**：`rtmp_def.h:2581` → `RtmpOsSendWirelessEvent(...)` → 无条件编译时为空宏（`SYSTEM_LOG_SUPPORT` 守卫）

### MakeOutgoingFrame
- **声明**：`rtmp.h:9869` — `ULONG MakeOutgoingFrame(OUT UCHAR *Buffer, OUT ULONG *Length, ...);`
- **类型**：函数（非宏），可变参数，返回 ULONG

### MgtMacHeaderInit
- **声明**：`rtmp.h:9044` — `VOID MgtMacHeaderInit(...)`
- **定义**：`mlme.c:4937`
- **返回值**：VOID

### mac_entry_delete
- **声明**：`rtmp.h:12684`
- **定义**：`mgmt_entrytb.c:2393`
- **返回值**：VOID

### entry_get
- **声明**：`mgmt_entrytb.h:1068` — `INLINE struct _MAC_TABLE_ENTRY *entry_get(struct _RTMP_ADAPTER *mac_ad, UINT16 wcid);`
- **类型**：INLINE 函数
- **返回值**：`MAC_TABLE_ENTRY *`

### UpdateBeaconHandler
- **声明**：`bcn.h:188`
- **返回值**：VOID

### AsicSetChBusyStat
- **声明**：`cmm_asic.h:183` — `INT AsicSetChBusyStat(struct _RTMP_ADAPTER *pAd, BOOLEAN enable);`
- **返回值**：INT（**非 void**）

### hc_radio_query_by_wdev
- **声明**：`hdev_ctrl.h:212` — `INT hc_radio_query_by_wdev(struct wifi_dev *wdev, struct freq_oper *oper);`
- **返回值**：INT

### wapp_handle_sta_disassoc
- **声明**：`wapp.h:230` — `void wapp_handle_sta_disassoc(PRTMP_ADAPTER pAd, UINT16 wcid, UINT16 reason);`
- **返回值**：void

### 所有宏追溯终点

| 宏 | 展开终点 |
|---|---|
| `MlmeAllocateMemory` | `os_alloc_mem(pAd, ppVA, MAX_MGMT_PKT_LEN)` |
| `MlmeFreeMemory` | `os_free_mem(pVA)` |
| `NdisZeroMemory` | `memset(Destination, 0, Length)` |
| `NdisGetSystemUpTime` | `RtmpOsGetSystemUpTime` |
| `RTMPSendWirelessEvent` | `RtmpOsSendWirelessEvent(...)` 或空宏 |
| `MakeOutgoingFrame` | 函数调用（非宏） |
| `le2cpu16` | `SWAP16(x)` 或 `(UINT16)(x)` |
| `VALID_UCAST_ENTRY_WCID` | `(_wcid) < GET_MAX_UCAST_NUM(_pAd)` |
| `IS_ENTRY_CLIENT` | `(_x)->EntryType == ENTRY_CLIENT` |
| `IS_MAP_ENABLE` | 条件编译宏 |
| `IS_MAP_R2_ENABLE` | 条件编译宏 |
| `IS_RRM_ENABLE` | 条件编译宏 |
| `IS_OCE_ENABLE` | 默认 `(FALSE)`，OCE_SUPPORT 下条件定义 |
| `OS_HZ` | `HZ`（Linux） |
| `QLOAD_BUSY_INTERVALS` | 常量 `20` |
| `BCN_REASON` | `(_var & BCN_REASON_MASK)` |
| `MTWF_DBG` | debug print 宏 |
| `MTWF_PRINT` | `printk` / `pr_cont` |
| `wmode_2_rfic` | 函数（`rtmp.h:12648`）→ `UCHAR` |

---

*报告结束。穿行测试覆盖 ap_qload.c 全部 19 个函数、43 个外部调用点、17 个不同外部依赖。*
