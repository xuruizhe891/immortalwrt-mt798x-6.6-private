# 追溯报告：package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c

> 生成日期：2026-07-12
> 文件路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
> 文件大小：1055 行
> 同名副本：`package/mtk/drivers/mt_hwifi/src/mt_wifi/ap/ap_qload.c`——经 diff 确认两副本内容**完全一致**，本报告适用任一编译路径。

---

## 工作记录

### 记录 1（L1–L300）

读完第 300 行。文件 1055 行，已完成约 28%。

**结构概览：**
- L1–L12: MediaTek 版权声明
- L13–L27: 模块描述——QBSS Load（802.11e QoS 基本服务集负载元素）
- L29: `#include "rt_config.h"` 入口
- L31: 全文件受 `#ifdef AP_QLOAD_SUPPORT` 保护
- L33–L56: `struct _ELM_QBSS_LOAD`——StaCount(2B)+ChanUtil(1B)+AvalAdmCap(2B)
- L58–L74: 宏定义（ELM IDs、告警阈值、告警持续时间）
- L77–L87: 前向声明
- L94–L260: 两个 static 函数（`QBSS_LoadAlarm`、`QBSS_LoadAlarmBusyTimeThresholdReset`），仅`QLOAD_FUNC_BUSY_TIME_ALARM`下编译
- L278–L323: `QBSS_LoadInit`——全局初始化入口

**关键发现：**
1. `QBSS_LoadAlarm`（L114–L230）内部调用 `MlmeAllocateMemory`（L180），返回值有检查但失败时只 continue 跳过当前 STA，不在循环外通知。
2. `QBSS_LoadAlarm` L199: `MiniportMMRequest` 返回 `NDIS_STATUS` 但未检查。
3. `QBSS_LoadInit` L301: `AsicSetChBusyStat` 返回 `INT` 但未检查。
4. `HcGetQloadCtrlByRf`（L290）返回 NULL 时静默 `continue`，无日志。
5. 条件编译宏：`AP_QLOAD_SUPPORT`、`QLOAD_FUNC_BUSY_TIME_ALARM`、`QLOAD_FUNC_BUSY_TIME_STATS`、`DOT11_N_SUPPORT`、`DOT11N_DRAFT3`、`SW_CONNECT_SUPPORT`、`MAP_R2`、`DOT11K_RRM_SUPPORT`。

### 记录 2（L301–L600）

读完第 600 行。累计完成约 57%。

**新函数：**
- `QBSS_LoadAlarmReset`（L341–L353）——重置所有告警标志
- `QBSS_LoadAlarmResume`（L370–L378）——恢复告警
- `QBSS_LoadAlarmSuspend`（L395–L403）——挂起告警（static）
- `QBSS_LoadBusyTimeGet`（L420–L429）——平均忙时
- `QBSS_LoadIsAlarmIssued`（L448–L460）——检查告警状态并清除
- `QBSS_LoadIsBusyTimeAccepted`（L478–L493）——忙时阈值检查
- `MakeQBSSLoadIe`（L495–L518）——在 Beacon/ProbeResp 中插入 QBSS Load IE
- `QBSS_LoadElementAppend_HSTEST`（L521–L550）——CONFIG_HOTSPOT_R2
- `QBSS_LoadElementAppend`（L570–L595）——标准 IE 追加
- `update_ap_qload_to_bcn`（L597–L621）——每秒周期入口

**关键发现：**
1. `MakeQBSSLoadIe`（L508）: `hc_get_qload_by_wdev` 返回值检查了 `pQloadCtrl` 是否 NULL（安全）。
2. `update_ap_qload_to_bcn`（L603）: `HcGetQloadCtrl` 返回值未判空直接使用。
3. `update_ap_qload_to_bcn`（L615）: `UpdateBeaconHandler` 返回 `VOID`——无返回值可检查。
4. `NdisGetSystemUpTime`（L605）通过 `RtmpOsGetSystemUpTime` 实现，实际是 `jiffies` 转换——VOID，无返回值。
5. `MakeOutgoingFrame` 返回 `ULONG`——调用者在 L546 和 L591 不检查返回值（该值实际由输出参数 `&ElmLen` 承载，风险有限）。

### 记录 3（L601–L1055，函数读数完毕）

读完第 1055 行，全文件完成。

**剩余函数：**
- `QBSS_LoadUpdate`（L646–L881）——全文件最核心、最复杂的函数
- `QBSS_LoadStatusClear`（L898–L916）
- `Show_QoSLoad_Proc`（L934–L967）
- `Set_QloadClr_Proc`（L985–L997）
- `Set_QloadAlarmTimeThreshold_Proc`（L1015–L1025）
- `Set_QloadAlarmNumThreshold_Proc`（L1043–L1051）

**`QBSS_LoadUpdate`（L646–L881）关键发现：**
1. L678: `wdev == NULL` 时打 `DBG_LVL_ERROR` 日志后 return（有日志）。
2. L683: `!pQloadCtrl` 检查后直接 return，**无日志**（与 L678 同级别错误但处理不一致！）。
3. L716: `hc_radio_query_by_wdev` 返回非 `HC_STATUS_OK` 时 return——返回值已检查。
4. L767–L768: `OneSecMibBucket.ChannelBusyTime` 和 `ChannelBusyTimeCcaNavTx`——MIB 桶直接读取，无函数调用。
5. 条件编译宏增加：`ACS_CTCC_SUPPORT`、`OCE_SUPPORT`、`OFFCHANNEL_SCAN_FEATURE`。
6. `UpdateBeaconHandler`（L829 OCE 路径）返回 VOID。
7. UpTime 回绕风险：L694 `UpTime - pQloadCtrl->QloadUpTimeLast`——32 位 `ULONG` 约 49.7 天回绕。
8. 整个 `QLOAD_CTRL` 结构体在本函数内的访问**无显式锁保护**。

---

## 一、函数清单

| 序号 | 函数名 | 行号范围 | 作用域 | 条件编译 | 头文件声明 |
|------|--------|---------|--------|---------|-----------|
| 1 | `QBSS_LoadAlarm` | 114–230 | static | `QLOAD_FUNC_BUSY_TIME_ALARM` | 无（static） |
| 2 | `QBSS_LoadAlarmBusyTimeThresholdReset` | 249–259 | static | `QLOAD_FUNC_BUSY_TIME_ALARM` | 无（static） |
| 3 | `QBSS_LoadInit` | 278–323 | 全局 | 无 | `include/ap/ap.h:446` |
| 4 | `QBSS_LoadAlarmReset` | 341–353 | 全局 | 无（内部 `QLOAD_FUNC_BUSY_TIME_ALARM`） | `include/ap/ap.h:447` |
| 5 | `QBSS_LoadAlarmResume` | 370–378 | 全局 | 无（内部 `QLOAD_FUNC_BUSY_TIME_ALARM`） | `include/ap/ap.h:448` |
| 6 | `QBSS_LoadAlarmSuspend` | 395–403 | static | 无（内部 `QLOAD_FUNC_BUSY_TIME_ALARM`） | 无（static） |
| 7 | `QBSS_LoadBusyTimeGet` | 420–429 | 全局 | 无 | `include/ap/ap.h:449` |
| 8 | `QBSS_LoadIsAlarmIssued` | 448–460 | 全局 | 无 | `include/ap/ap.h:450` |
| 9 | `QBSS_LoadIsBusyTimeAccepted` | 478–493 | 全局 | 无 | `include/ap/ap.h:451` |
| 10 | `MakeQBSSLoadIe` | 495–518 | 全局 | 无 | `include/ap/ap.h:452` |
| 11 | `QBSS_LoadElementAppend_HSTEST` | 521–550 | 全局 | `CONFIG_HOTSPOT_R2` | `include/ap/ap.h:461` |
| 12 | `QBSS_LoadElementAppend` | 570–595 | 全局 | 无 | `include/ap/ap.h:454` |
| 13 | `update_ap_qload_to_bcn` | 597–621 | 全局 | 无 | `include/ap/ap.h:456` |
| 14 | `QBSS_LoadUpdate` | 646–881 | 全局 | 无 | `include/ap/ap.h:455` |
| 15 | `QBSS_LoadStatusClear` | 898–916 | 全局 | 无 | `include/ap/ap.h:457` |
| 16 | `Show_QoSLoad_Proc` | 934–967 | 全局 | 无 | `include/ap/ap.h:459` |
| 17 | `Set_QloadClr_Proc` | 985–997 | 全局 | 无 | `include/ap/ap.h:460` |
| 18 | `Set_QloadAlarmTimeThreshold_Proc` | 1015–1025 | 全局 | 无 | `include/ap/ap.h:464` |
| 19 | `Set_QloadAlarmNumThreshold_Proc` | 1043–1051 | 全局 | 无 | `include/ap/ap.h:465` |

---

## 二、每条调用链详细分析

### 调用链 1：`QBSS_LoadInit`（L278）→ 初始化流程

入口：`ap/ap.c:546` → `ap_qload.c:278`

```
QBSS_LoadInit(pAd)                              [L278]
├── for (IdBss = 0; IdBss < pAd->ApCfg.BssidNum; IdBss++)  [L284]
│   条件: wdev.bWmmCapable || [DOT11K_RRM_SUPPORT] IS_RRM_ENABLE
│   ├── HcGetQloadCtrlByRf(pAd, wmode_2_rfic(...))  [L290, 外: hdev_ctrl.c:1239]
│   │   返回值类型: QLOAD_CTRL*
│   │   返回值处理: L291 if (!pQloadCtrl) continue; ——已检查，但静默跳过无日志
│   │   有源码: HcGetQloadCtrlByRf 实现开源 (hdev_ctrl.c:1239-1248)
│   │   └── 内部: 检查 pHwResource->PhyCtrl.rf_band_cap & RfIC
│   │         匹配 → return &QloadCtrl; 不匹配 → return 0;
│   │   异常路径: rf_band_cap 与 RfIC 不匹配时返回 NULL
│   ├── pQloadCtrl->FlgQloadEnable = TRUE;          [L296]
│   ├── pQloadCtrl->QloadChanUtilBeaconInt = 5;      [L299]
│   ├── AsicSetChBusyStat(pAd, TRUE)                 [L301, 外: cmm_asic.c:500]
│   │   返回值类型: INT
│   │   返回值处理: 未检查 ← 高风险
│   │   有源码: AsicSetChBusyStat 内再调 arch_ops->archSetChBusyStat
│   │   ——函数指针由闭源二进制填充（chip/mac_mt/ 预编译 obj）
│   │   异常路径: arch_ops 为 NULL 或 archSetChBusyStat 失败时返回非 0
│   ├── 清零 QloadChanUtilTotal, QloadChanUtilTotalCcaNavTx, QloadUpTimeLast [L303-305]
│   ├── [QLOAD_FUNC_BUSY_TIME_STATS]
│   │   └── NdisZeroMemory() 清零统计数组            [L309-310, 宏→memset]
│   │       返回值处理: void——宏展开到 memset，无返回值
│   └── [QLOAD_FUNC_BUSY_TIME_ALARM]
│       ├── 设阈值默认值                              [L315-316]
│       └── QBSS_LoadAlarmReset(pAd)                 [L318, 调用链 3]
```

**调用处代码摘要（ap.c:546）：**
```c
QBSS_LoadInit(pAd);
```
返回值处理：`VOID`——无返回值。

**异常路径汇总：**
- L291: `pQloadCtrl == NULL` → `continue`，静默跳过（无日志）
- L301: `AsicSetChBusyStat` 失败 → 未检查，初始化继续

---

### 调用链 2：`QBSS_LoadAlarm`（L114）→ 告警处理

入口：`QBSS_LoadUpdate` L873 → `ap_qload.c:114`

仅在 `QLOAD_FUNC_BUSY_TIME_ALARM` 下编译。

```
QBSS_LoadAlarm(pAd)                              [L114]
├── pQloadCtrl = HcGetQloadCtrl(pAd)              [L117, 外: hdev_ctrl.c:1274]
│   返回值类型: QLOAD_CTRL*（嵌入式指针，永不返回 NULL）
│   返回值处理: 未判空直接解引用
├── QBSS_LoadAlarmSuspend(pAd)                    [L128, 本文件 L395]
│   返回值: VOID
├── pQloadCtrl->QloadAlarmNumber++;                [L129]
├── [SW_CONNECT_SUPPORT]
│   └── skip_kick = hc_is_sw_sta_enable(pAd) ? TRUE : FALSE;  [L131]
│       返回值类型: BOOLEAN（已检查）
├── [DOT11_N_SUPPORT][DOT11N_DRAFT3]
│   └── for (i = 0; i < BssidNum && i < MAX_BEACON_NUM; i++)  [L137]
│       ├── wlan_operate_get_ext_cha(wdev)          [L139]
│       ├── wlan_operate_get_ht_bw(wdev)            [L140]
│       └── if (op_ext_cha != 0 && op_ht_bw != HT_BW_20 && ch_band == 24G)  [L142-144]
│           └── for (StaId = 0; VALID_UCAST_ENTRY_WCID(pAd); StaId++)  [L152]
│               ├── entry_get(pAd, StaId)           [L153]
│               ├── IS_ENTRY_CLIENT(pEntry)         [L157]
│               ├── [SW_CONNECT_SUPPORT] hc_is_sw_wcid [L163]
│               ├── if (需要踢出)
│               │   ├── RTMPSendWirelessEvent(pAd, ...)  [L172]
│               │   ├── MlmeAllocateMemory(pAd, &pOutBuffer)  [L180]
│               │   │   返回值类型: NDIS_STATUS
│               │   │   返回值处理: L182 if (NStatus != NDIS_STATUS_SUCCESS)
│               │   │     → MTWF_DBG(..., "MlmeAllocateMemory fail"); continue;
│               │   │   ← 已检查，跳过当前 STA
│               │   ├── MgtMacHeaderInit(pAd, ...)  [L191]
│               │   ├── MakeOutgoingFrame(...)       [L195]
│               │   ├── MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL) [L199]
│               │   │   返回值类型: NDIS_STATUS
│               │   │   返回值处理: 未检查 ← 高风险
│               │   │   有源码: 管理帧发送函数，内部调 hif ops
│               │   ├── MlmeFreeMemory(pOutBuffer)   [L200]
│               │   ├── [MAP_R2] wapp_handle_sta_disassoc  [L207]
│               │   │   有源码: wapp_handle_sta_disassoc 在闭源 ko 中
│               │   └── mac_entry_delete(pAd, pEntry, TRUE)  [L209]
│               │       返回值: VOID
│               └── continue
│           ├── wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE)  [L215]
│           │   返回值类型: INT32
│           │   返回值处理: 未检查 ← 高风险
│           │   注: cfg80211drv.c 中同一函数检查了 WLAN_OPER_OK
│           ├── pQloadCtrl->FlgQloadAlarm = TRUE;   [L217]
│           ├── QBSS_LoadAlarmResume(pAd)           [L218, 本文件 L370]
│           │   返回值: VOID
│           └── else (非 24G 或已 20M)
│               └── RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...)  [L227]
│                   返回值类型: NDIS_STATUS
│                   返回值处理: 未检查 ← 高风险
│                   有源码: 内部命令入队，可能失败
```

**异常路径汇总：**
- L180–188: `MlmeAllocateMemory` 失败 → 打印日志，`continue` 跳过当前 STA
- L199: `MiniportMMRequest` 失败 → **完全静默消耗**（去认证帧丢失，STA 不被踢出）
- L215: `wlan_operate_set_ht_bw` 失败 → **完全静默消耗**（带宽未成功切换，但 FlgQloadAlarm 仍标记为 TRUE）
- L227: `RTEnqueueInternalCmd` 失败 → **完全静默消耗**（信道切换命令丢失，不再重试）

---

### 调用链 3：`QBSS_LoadAlarmReset`（L341）

入口：`QBSS_LoadInit` L318 / `Set_QloadAlarmTimeThreshold_Proc` L1021 / `ap_cfg.c:11995` / `cfg80211_vndr_ap.c:61`

```
QBSS_LoadAlarmReset(pAd)                          [L341]
└── [QLOAD_FUNC_BUSY_TIME_ALARM]
    ├── pQloadCtrl = HcGetQloadCtrl(pAd)           [L345, 外: hdev_ctrl.c:1274]
    │   返回值处理: 未判空直接解引用
    ├── FlgQloadAlarm = FALSE                       [L347]
    ├── QloadAlarmDuration = 0                      [L348]
    ├── QloadAlarmNumber = 0                        [L349]
    ├── FlgQloadAlarmIsSuspended = FALSE             [L350]
    └── QBSS_LoadAlarmBusyTimeThresholdReset(pAd, BeaconPeriod)  [L351, 本文件 L249]
        返回值: VOID
```

异常路径：无（纯状态重置，无外部调用风险）

---

### 调用链 4：`QBSS_LoadAlarmResume`（L370） / `QBSS_LoadAlarmSuspend`（L395）

```
QBSS_LoadAlarmResume(pAd)                          [L370]
└── [QLOAD_FUNC_BUSY_TIME_ALARM]
    ├── pQloadCtrl = HcGetQloadCtrl(pAd)            [L374]
    │   返回值处理: 未判空直接解引用
    └── FlgQloadAlarmIsSuspended = FALSE             [L376]

QBSS_LoadAlarmSuspend(pAd)                          [L395, static]
└── [QLOAD_FUNC_BUSY_TIME_ALARM]
    ├── pQloadCtrl = HcGetQloadCtrl(pAd)            [L399]
    │   返回值处理: 未判空直接解引用
    └── FlgQloadAlarmIsSuspended = TRUE              [L401]
```

调用者：`QBSS_LoadAlarmSuspend` 被 `QBSS_LoadAlarm` L128 调用；`QBSS_LoadAlarmResume` 被 `QBSS_LoadAlarm` L218 和 `cmm_cmd.c:541` 调用。

---

### 调用链 5：`QBSS_LoadBusyTimeGet`（L420）

```
QBSS_LoadBusyTimeGet(pAd)                          [L420]
├── pQloadCtrl = HcGetQloadCtrl(pAd)               [L423]
│   返回值处理: 未判空直接解引用
└── if (QloadChanUtilBeaconCnt == 0)                [L425]
    → return QloadChanUtilTotal                     [L426, fallback]
    → return QloadChanUtilTotal / QloadChanUtilBeaconCnt  [L428]
```

返回值：`UINT32`
外部调用者：**仅在头文件中声明，本仓库开源代码中无调用者**——可能是遗留接口或通过 EXPORT_SYMBOL 供外部 ko 使用。

---

### 调用链 6：`QBSS_LoadIsAlarmIssued`（L448）

入口：`common/bcn.c:1507`（DTIM Beacon 发送前）

```
FALSE ← QBSS_LoadIsAlarmIssued(pAd)                [L448]
         └── [QLOAD_FUNC_BUSY_TIME_ALARM]:         [L451-456]
             ├── pQloadCtrl = HcGetQloadCtrl(pAd)   [L452]
             │   返回值处理: 未判空直接解引用
             ├── BOOLEAN FlgQloadAlarm = pQloadCtrl->FlgQloadAlarm  [L453]
             ├── pQloadCtrl->FlgQloadAlarm = FALSE;  [L455, 读后清除]
             └── return FlgQloadAlarm;               [L456]
         └── else: return FALSE                     [L458]
```

返回值：`BOOLEAN`
bcn.c L1507 的调用者已检查该返回值（`FlgQloadIsAlarmIssued = QBSS_LoadIsAlarmIssued(pAd)`）。

---

### 调用链 7：`QBSS_LoadIsBusyTimeAccepted`（L478）

入口：`ap/ap_autoChSel.c:733,775`（ACS 信道选择忙时过滤）

```
TRUE/FALSE ← QBSS_LoadIsBusyTimeAccepted(pAd, BusyTime)  [L478]
             └── [QLOAD_FUNC_BUSY_TIME_ALARM]:     [L482-491]
                 ├── pQloadCtrl = HcGetQloadCtrl(pAd) [L483]
                 │   返回值处理: 未判空直接解引用
                 ├── if (QloadAlarmBusyTimeThreshold == 0) return TRUE;  [L485-486]
                 └── if (BusyTime >= QloadBusyTimeThreshold) return FALSE;
                 └── return TRUE;                   [L492]
```

**注意：** `QloadAlarmBusyTimeThreshold` 默认值为宏 `QBSS_LOAD_ALRAM_BUSY_TIME_THRESHOLD` = 0。为 0 时此函数**永远返回 TRUE**（"一直可接受"），告警默认禁用。用户必须通过 `iwpriv ra0 set qloadalarmtimethres=N` 显式启用。

---

### 调用链 8：`MakeQBSSLoadIe`（L495）→ Beacon IE 拼装

入口：`common/bcn.c:1271`（Beacon/Probe Response 帧组装）

```
MakeQBSSLoadIe(pAd, wdev, pMbss, apidx, &FrameLen, pFrame)  [L495]
├── pQloadCtrl = hc_get_qload_by_wdev(wdev)         [L506, 外: hdev_ctrl.c:1253]
│   返回值类型: VOID*（实际是 QLOAD_CTRL*）
│   返回值处理: L508 if (pQloadCtrl && FlgQloadEnable != 0) ——已检查 NULL
│   有源码: hc_get_qload_by_wdev 内调 HcIsRadioAcq(wdev)
│             ——开源 (hdev_ctrl.c:1253-1268)
│   异常路径: HcIsRadioAcq 失败 → 返回 NULL → 跳过 IE 插入
├── [CONFIG_HOTSPOT_R2]
│   ├── if (QLoadTestEnable == 1)
│   │   └── QBSS_LoadElementAppend_HSTEST(pAd, pFrame+FrameLen, apidx) [L511]
│   │       返回值类型: UINT32
│   │       返回值处理: L511 FrameLen += ... ——累加到 FrameLen
│   │       有源码: 无，内部调 MakeOutgoingFrame
│   └── else if (QLoadTestEnable == 0)
│       └── QBSS_LoadElementAppend(pAd, pFrame+FrameLen, pQloadCtrl, apidx) [L514]
│           返回值类型: UINT32
│           返回值处理: L514 FrameLen += ... ——累加到 FrameLen
└── *pFrameLen = FrameLen;                          [L517]
```

---

### 调用链 9：`QBSS_LoadElementAppend`（L570）

```
QBSS_LoadElementAppend(pAd, pBeaconBuf, pQloadCtrl, apidx)  [L570]
├── if (FlgQloadEnable == 0) return 0;              [L576-577]
├── if (!(apidx < MAX_BEACON_NUM)) return 0;        [L579-580]
├── 填充 _ELM_QBSS_LOAD 结构体                      [L583-588]
│   关键字段: StationCount, ChanUtil(= QloadChanUtilCcaNavTx), AvalAdmCap
└── MakeOutgoingFrame(pBeaconBuf, &ElmLen, ...)      [L591]
    返回值类型: ULONG
    返回值处理: 未检查（但 ElmLen 已通过输出参数传递）
```

---

### 调用链 10：`update_ap_qload_to_bcn`（L597）→ 秒级周期入口

入口：`common/mlme.c:2469`（ApMlmePeriodicExec 每秒回调）

```
update_ap_qload_to_bcn(pAd)                        [L597]
├── pQloadCtrl = HcGetQloadCtrl(pAd)               [L603, 外: hdev_ctrl.c:1274]
│   返回值类型: QLOAD_CTRL*
│   返回值处理: 未判空直接解引用
├── NdisGetSystemUpTime(&UpTime)                   [L605, 宏→RtmpOsGetSystemUpTime]
│   返回值: VOID（通过参数返回 UpTime）
│   实现: 读取 jiffies 转换为 ms（rt_os_util.h:42）
├── QBSS_LoadUpdate(pAd, UpTime)                   [L606, 本文件 L646]
│   返回值: VOID（参见调用链 11）
└── if (OneSecPeriodicRound % QloadChanUtilBeaconInt == 0)  [L607]
    └── for (BssIdx = 0; BssIdx < BssidNum; BssIdx++)  [L608]
        ├── wdev = &MBSSID[BssIdx].wdev            [L609]
        ├── pMbss = wdev->func_dev                  [L611]
        ├── if (pMbss && bAllowBeaconing)           [L613-614]
        │   └── UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG))  [L615]
        │       返回值类型: VOID
        │       有源码: UpdateBeaconHandler 在 bcn.c:1556 实现——开源
        │       └── 内部: 重建 Beacon 帧并写入硬件 Beacon FIFO
        │           有有源码 (hif ops → 写硬件寄存器)
        └── else 跳过该 BSS（静默，无日志）
```

**异常路径汇总：**
- L613: `pMbss == NULL` → 静默跳过该 BSS（无日志）
- L614: `bAllowBeaconing == FALSE` → 静默跳过该 BSS（无日志）
- L615: `UpdateBeaconHandler` 为 VOID，无返回值可检查

---

### 调用链 11：`QBSS_LoadUpdate`（L646）→ 核心忙时统计

这是全文件最大、最复杂的函数。以下是按代码顺序的完整分析。

**入口（共 4 个调用者）：**
1. `update_ap_qload_to_bcn` L606（`common/mlme.c:2469` 间接）
2. `hw_ctrl/hw_ctrl.c:1033`（PRETBTT 事件回调）
3. `feature/wapp/wapp.c:2651`（WAPP 1 秒定时器）
4. `feature/hs_r2/hotspot.c:1145`（Hotspot 2 秒周期）

```
QBSS_LoadUpdate(pAd, UpTime)                       [L646]
├── 局部变量初始化                                   [L650-664]
│   BusyTime=0, BusyTimeCcaNavTx=0, TimePeriod=BeaconPeriod
│   [QLOAD_FUNC_BUSY_TIME_ALARM] FlgIsBusyOverThreshold=FALSE, FlgIsAlarmNeeded=FALSE
│   [OCE_SUPPORT] SameChanUtil=TRUE
│   pQloadCtrl = HcGetQloadCtrl(pAd)               [L662, 外: hdev_ctrl.c:1274]
│   │   返回值处理: L683 if (!pQloadCtrl) return; ——有检查，但无日志 ← 与 L678 不一致
│   [ACS_CTCC_SUPPORT|OCE_SUPPORT]
│   │   auto_ch_ctrl = HcGetAutoChCtrl(pAd)        [L668, 外: hdev_ctrl.c:1286]
│   └── 无返回值检查（该函数返回 AUTO_CH_CTRL*，嵌入式指针）
│
├── 查找第一个有效的 wdev                           [L671-676]
│   遍历 BSSID，找 wdev != NULL && wdev->pHObj != NULL
│
├── if (wdev == NULL || wdev->pHObj == NULL)        [L678-680]
│   → MTWF_DBG(pAd, DBG_CAT_CFG, DBG_SUBCAT_MISC, DBG_LVL_ERROR, "wdev is NULL\n");
│   → return;
│   ← 有日志（DBG_LVL_ERROR），但日志分类为 DBG_CAT_CFG 而非 DBG_CAT_AP
│
├── if (!pQloadCtrl) return;                        [L683-684]
│   ← 无日志 ← 与 L678 同级别错误但处理方式不一致！
│
├── if (FlgQloadEnable == 0 || FlgQloadAlarmIsSuspended) return;  [L687-689]
│   ← 无日志
│
├── if (UpTime > 0 && QloadUpTimeLast > 0 && UpTime > QloadUpTimeLast)
│   ├── TimePeriod = (UpTime - QloadUpTimeLast) * 1000 / OS_HZ  [L696-698]
│   │   **UpTime 回绕风险:** ULONG 在 32 位系统约 49.7 天回绕
│   │   回绕时 UpTime < QloadUpTimeLast，跳过此分支
│   └── [QLOAD_FUNC_BUSY_TIME_ALARM]
│       ├── if (TimePeriod != QloadTimePeriodLast)  [L702]
│       │   └── QBSS_LoadAlarmBusyTimeThresholdReset(pAd, TimePeriod)  [L703]
│       │       返回值: VOID
│       └── QloadTimePeriodLast = TimePeriod         [L705]
│
├── QloadUpTimeLast = UpTime                        [L710]
│
├── [DOT11_N_SUPPORT] 辅信道忙时统计                [L712-763]
│   ├── hc_radio_query_by_wdev(wdev, &oper)         [L716, 外: hdev_ctrl.c]
│   │   返回值类型: INT（HC_STATUS_OK / HC_STATUS_FAIL）
│   │   返回值处理: L717 if (...) return; ——已检查
│   ├── 条件: ext_cha != 0 && ht_bw != 0            [L719-720]
│   │   [OFFCHANNEL_SCAN_FEATURE] 跳过扫描状态       [L721-724]
│   │       scan_in_run_state(pAd, NULL) 返回值已检查
│   │   [ACS_CTCC_SUPPORT] 跳过扫描状态               [L728-730]
│   │       auto_ch_ctrl->AutoChSelCtrl... == AUTO_CH_SEL_SCAN_IDLE
│   ├── BusyTimeCcaNavTx = OneSecMibBucket.ChannelBusyTimeCcaNavTx  [L736]
│   ├── QloadLatestChannelBusyTimeSec = BusyTimeCcaNavTx  [L737]
│   ├── [QLOAD_FUNC_BUSY_TIME_STATS] 分桶统计         [L738-748]
│   │   ← 无外部调用，纯内部运算
│   └── [QLOAD_FUNC_BUSY_TIME_ALARM] 阈值比较         [L749-759]
│       ├── if (未挂起 && 阈值 > 0)                  [L751-752]
│       └── if (QloadBusyTimeThreshold != 0 && BusyTimeCcaNavTx >= ...)  [L754-755]
│           → FlgIsBusyOverThreshold = TRUE
│
├── 主信道忙时统计                                    [L764-791]
│   BusyTime = OneSecMibBucket.ChannelBusyTime        [L767]
│   BusyTimeCcaNavTx = OneSecMibBucket.ChannelBusyTimeCcaNavTx  [L768]
│   QloadLatestChannelBusyTimePri = BusyTimeCcaNavTx   [L770]
│   [QLOAD_FUNC_BUSY_TIME_STATS] 主信道分桶统计        [L771-781]
│   [QLOAD_FUNC_BUSY_TIME_ALARM] 主信道阈值比较        [L782-791]
│   └── 同上模式，FlgIsBusyOverThreshold = TRUE
│
├── 累计忙时                                         [L793-795]
│   QloadChanUtilTotal += BusyTime                   [L794]
│   QloadChanUtilTotalCcaNavTx += BusyTimeCcaNavTx    [L795]
│
├── if (++QloadChanUtilBeaconCnt >= QloadChanUtilBeaconInt)  [L798-831]
│   ├── 计算 ChanUtil = Total * 255 / (BeaconInt * 1000000)  [L799-804]
│   ├── [OCE_SUPPORT] SameChanUtil 比较              [L805-813]
│   │   └── if (新值 != 旧值) SameChanUtil = FALSE
│   ├── pQloadCtrl->QloadChanUtil = (UINT8)(ChanUtilNu/ChanUtilDe)  [L815]
│   ├── pQloadCtrl->QloadChanUtilCcaNavTx = 同上      [L816]
│   ├── 饱和到 255                                    [L818-821]
│   ├── 清零累计值                                    [L824-826]
│   └── [OCE_SUPPORT]
│       ├── if (IS_OCE_ENABLE(wdev) && !SameChanUtil) [L828]
│       │   └── UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG))  [L829]
│       │       返回值类型: VOID
│       └── 无日志
│
└── [QLOAD_FUNC_BUSY_TIME_ALARM] 告警逻辑             [L834-879]
    ├── if (未挂起 && 阈值 > 0)                       [L837-838]
    │   ├── if (FlgIsBusyOverThreshold == TRUE)       [L842]
    │   │   ├── if (QloadAlarmDuration == 0)          [L843]
    │   │   │   ├── QloadAlarmBusyNum++               [L845]
    │   │   │   └── if (QloadAlarmBusyNum >= QloadAlarmBusyNumThreshold)  [L847]
    │   │   │       ├── FlgIsAlarmNeeded = TRUE       [L853]
    │   │   │       └── QloadAlarmDuration++          [L854]
    │   │   └── else (Duration > 0) 递增 Duration     [L860-870]
    │   │       if (++Duration >= QBSS_LOAD_ALARM_DURATION) → 重置
    │   └── else → QloadAlarmBusyNum = 0              [L858]
    │
    ├── if (FlgIsAlarmNeeded == TRUE)                 [L872]
    │   └── QBSS_LoadAlarm(pAd)                      [L873, 调用链 2]
    │       返回值: VOID
    └── else（Qload 未启用或已挂起）                   [L874-879]
        ├── QloadAlarmBusyNum = 0                     [L876]
        ├── QloadAlarmDuration = 0                    [L877]
        └── FlgQloadAlarm = FALSE                     [L878]
```

**异常路径汇总：**
- L678–680: `wdev == NULL` → 打印 `DBG_LVL_ERROR` 日志后 return（有日志）
- L683–684: `pQloadCtrl == NULL` → 直接 return，**无日志**（不一致！）
- L687–689: `FlgQloadEnable == 0` 或 FlgQloadAlarmIsSuspended → 直接 return，无日志
- L716–717: `hc_radio_query_by_wdev` 失败 → return，hc_radio_query_by_wdev 内部可能有日志
- L829: `UpdateBeaconHandler` VOID，无返回值

---

### 调用链 12：`QBSS_LoadStatusClear`（L898）

入口：`Set_QloadClr_Proc` L993

```
QBSS_LoadStatusClear(wdev)                         [L898]
├── pQloadCtrl = hc_get_qload_by_wdev(wdev)        [L900, 外: hdev_ctrl.c:1253]
│   返回值类型: VOID*
│   返回值处理: L902 if (pQloadCtrl) ——已检查 NULL
├── [QLOAD_FUNC_BUSY_TIME_STATS]
│   └── NdisZeroMemory() 清零统计数组               [L905-906]
└── [QLOAD_FUNC_BUSY_TIME_ALARM]
    ├── QloadChanUtilTotal = 0                      [L910]
    ├── QloadChanUtilTotalCcaNavTx = 0              [L911]
    ├── FlgQloadAlarm = FALSE                       [L912]
    └── QloadAlarmBusyNum = 0                       [L913]
```

---

### 调用链 13：`Show_QoSLoad_Proc`（L934）

入口：`ap/ap_cfg.c:2752`（注册为 iwpriv 命令 `qload`） / `common/mlme.c:2501`

```
Show_QoSLoad_Proc(pAd, arg)                         [L934]
└── [QLOAD_FUNC_BUSY_TIME_STATS]
    ├── pQloadCtrl = HcGetQloadCtrl(pAd)            [L939]
    │   返回值处理: 未判空直接解引用
    └── 打印主信道/辅信道忙时分桶统计                [L942-964]
else → 打印 "统计未编译"                              [L963]
return TRUE;                                         [L966]
```

返回值：`INT`（固定返回 `TRUE`）

---

### 调用链 14：`Set_QloadClr_Proc`（L985）

入口：`ap/ap_cfg.c:1680`（注册为 iwpriv 命令 `qloadclr`）

```
Set_QloadClr_Proc(pAd, arg)                         [L985]
├── for (i = 0; i < WDEV_NUM_MAX; i++)              [L990]
│   ├── wdev = pAd->wdev_list[i]                    [L991]
│   └── if (wdev) QBSS_LoadStatusClear(wdev)        [L993]
│       返回值: VOID
└── return TRUE;                                     [L996]
```

---

### 调用链 15：`Set_QloadAlarmTimeThreshold_Proc`（L1015）

入口：`ap/ap_cfg.c:1681`（注册为 iwpriv 命令 `qloadalarmtimethres`）

```
Set_QloadAlarmTimeThreshold_Proc(pAd, Arg)          [L1015]
└── [QLOAD_FUNC_BUSY_TIME_ALARM]
    ├── pQloadCtrl = HcGetQloadCtrl(pAd)            [L1018]
    │   返回值处理: 未判空直接解引用
    ├── pQloadCtrl->QloadAlarmBusyTimeThreshold = (UCHAR)os_str_tol(Arg, 0, 10)  [L1020]
    │   **截断风险:** os_str_tol 返回 long，强制转换到 UCHAR（0-255），
    │   用户输入超出范围时静默截断（如输入 300 → 44）
    ├── QBSS_LoadAlarmReset(pAd)                    [L1021, 调用链 3]
    └── pQloadCtrl->QloadTimePeriodLast = BeaconPeriod  [L1022]
return TRUE;                                         [L1024]
```

**关键问题：** 即使 `QLOAD_FUNC_BUSY_TIME_ALARM` 未定义，也返回 `TRUE`——用户以为设置生效了，实际是空操作。

---

### 调用链 16：`Set_QloadAlarmNumThreshold_Proc`（L1043）

入口：`ap/ap_cfg.c:1682`（注册为 iwpriv 命令 `qloadalarmnumthres`）

```
Set_QloadAlarmNumThreshold_Proc(pAd, Arg)           [L1043]
└── [QLOAD_FUNC_BUSY_TIME_ALARM]
    ├── pQloadCtrl = HcGetQloadCtrl(pAd)            [L1046]
    │   返回值处理: 未判空直接解引用
    └── pQloadCtrl->QloadAlarmBusyNumThreshold = (UCHAR)os_str_tol(Arg, 0, 10)  [L1048]
return TRUE;                                         [L1050]
```

同 L1020 的截断风险。

---

## 三、有源码分析

### 3.1 明确有源码（在闭源 ko 中实现）

| 函数 | 本文件中行号 | 闭源内容 | 备注 |
|------|------------|---------|------|
| `arch_ops->archSetChBusyStat` | L301 (通过 AsicSetChBusyStat) | 函数指针由闭源二进制填充 | `AsicSetChBusyStat` 实现开源（`cmm_asic.c:500`），但内部调用 `arch_ops->archSetChBusyStat` 是函数指针 |
| `wapp_handle_sta_disassoc` | L207 | 在闭源 ko 中实现 | 受 `MAP_R2` 控制 |
| `MiniportMMRequest` | L199 | 管理帧发送，内部调用 hif ops | 在 `ap/ap.h` 或 `rtmp.h` 中声明，实现在有源码 |
| `MlmeAllocateMemory` / `MlmeFreeMemory` | L180/L200 | MLME 内存管理 | 实现在开源 `common/mlme.c`，但内部可能调 hif 层 |
| `RTEnqueueInternalCmd` | L227 | 命令入队 | 实现在开源 `common/cmm_cmd.c:135` |

### 3.2 开源但内部有闭源依赖

| 函数 | 本文件中行号 | 说明 |
|------|------------|------|
| `UpdateBeaconHandler` | L615, L829 | 实现开源（`bcn.c:1556`），但最后写入硬件 Beacon FIFO 依赖闭源 hif ops |
| `hc_radio_query_by_wdev` | L716 | 实现开源（`hdev_ctrl.c`），但内部调 `hdev_ops->radio_info` |
| `AsicSetChBusyStat` | L301 | 实现开源（`cmm_asic.c:500`），内部通过 `arch_ops->archSetChBusyStat` 函数指针调用有源码 |

### 3.3 HcGetQloadCtrl 返回值的安全分析

`HcGetQloadCtrl`（`hdev_ctrl.c:1274`）实现：
```c
QLOAD_CTRL *HcGetQloadCtrl(RTMP_ADAPTER *pAd)
{
    struct hdev_ctrl *ctrl = pAd->hdev_ctrl;
    HD_RESOURCE_CFG *pHwResource = &ctrl->HwResourceCfg;
    return &pHwResource->PhyCtrl.QloadCtrl;
}
```

**永不返回 NULL**——它返回一个嵌入式结构体成员的地址。因此 `HcGetQloadCtrl` 返回值未判空在理论上安全。但代码中 `QBSS_LoadUpdate` L683 仍做了防御性检查（可能是历史遗留或后续代码维护的防御习惯）。

`hc_get_qload_by_wdev`（`hdev_ctrl.c:1253`）则不同——它在 `HcIsRadioAcq(wdev)` 失败时返回 NULL。因此 `MakeQBSSLoadIe` L508 和 `QBSS_LoadStatusClear` L902 的 NULL 检查是必要的。

---

## 四、条件编译宏出现位置汇总

| 宏名称 | 出现行号 | 本文件中影响范围 |
|--------|---------|----------------|
| `AP_QLOAD_SUPPORT` | L31 | 全文件守卫（未定义时整个文件为空） |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | L80,L82,L94,L249,L313,L314,L344,L351,L373,L377,L398,L402,L451,L456,L459,L482,L491,L655,L657,L701,L749,L750,L782,L783,L833-L879,L908,L912,L1017,L1023,L1045,L1049 | 告警功能——包含 QBSS_LoadAlarm、阈值重置、挂起/恢复、告警统计和 告警逻辑 |
| `QLOAD_FUNC_BUSY_TIME_STATS` | L307,L308,L309,L310,L311,L738,L739,L748,L771-L781,L903,L905,L906,L907,L936,L962,L964 | 忙时分桶统计——包含统计数组清零、分桶计数、proc 显示 |
| `DOT11_N_SUPPORT` | L119,L126,L134,L712,L763 | 11n 模式相关——包含 BSS 遍历、辅信道忙时统计 |
| `DOT11N_DRAFT3` | L120,L125,L135,L220 | 11n D3 标准——HE 之前的带宽协商 |
| `SW_CONNECT_SUPPORT` | L130,L131,L132,L162,L163,L165 | 软件连接/虚拟 STA——告警中跳过软件 STA |
| `MAP_R2` | L205,L206 | Multi-AP R2 标准——告警中通知 MAP 控制器 |
| `DOT11K_RRM_SUPPORT` | L286,L287,L288 | 802.11k RRM——RRM 使能时也允许 QBSS 负载 |
| `CONFIG_HOTSPOT_R2` | L509,L512,L520,L551 | Hotspot 2.0 R2——替代 QBSS Load IE 构造路径 |
| `ACS_CTCC_SUPPORT` | L666,L667,L728,L730 | 中国电信 ACS——信道扫描状态检查 |
| `OCE_SUPPORT` | L659,L660,L661,L666,L669,L805,L806,L813,L827,L828,L830 | OCE 优化信道利用率——SameChanUtil 比较和条件 Beacon 更新 |
| `OFFCHANNEL_SCAN_FEATURE` | L721,L722,L723 | 离信道扫描——扫描期间跳过辅信道忙检查 |
| `MT_MAC` | （间接） | AsicSetChBusyStat 内部使用，本文件不直接出现 |

---

## 五、函数指针注册和调用位置

### 本文件中使用的函数指针（间接）

| 函数指针 | 使用路径 | 注册点（开源） |
|---------|---------|--------------|
| `arch_ops->archSetChBusyStat` | L301 → AsicSetChBusyStat → `cmm_asic.c:500` → `arch_ops->archSetChBusyStat` | 不在开源代码中注册——`hc_get_arch_ops` 从 `hdev_ctrl` 结构体取指针，该指针由闭源芯片初始化代码填充（`chip/mac_mt/` 预编译 obj） |
| `hdev_ops->radio_info` | L716 → `hc_radio_query_by_wdev` → `hdev_ctrl.c` → `hdev_ops->radio_info` | 不在开源代码中注册——由闭源二进制填充 |
| `mtk_hdev_ops->mcu_tx` | （间接，MiniportMMRequest 内部路径） | 不在开源代码中注册 |

**结论：** 本文件自身不包含任何函数指针注册或调用。所有的函数指针使用都通过开源中转函数（AsicSetChBusyStat、hc_radio_query_by_wdev、MiniportMMRequest）间接调用，函数指针本身在闭源层注册。

---

## 六、外部函数调用总表

| 行号 | 调用者函数 | 目标函数 | 返回值类型 | 返回值处理方式 | 有源码标注 |
|------|-----------|---------|-----------|--------------|---------|
| L117 | `QBSS_LoadAlarm` | `HcGetQloadCtrl` | `QLOAD_CTRL*` | 未判空直接解引用 | 开源 |
| L128 | `QBSS_LoadAlarm` | `QBSS_LoadAlarmSuspend` | VOID | void 函数 | 本文件 |
| L131 | `QBSS_LoadAlarm` | `hc_is_sw_sta_enable` | BOOLEAN | **已检查** | 开源 |
| L139 | `QBSS_LoadAlarm` | `wlan_operate_get_ext_cha` | UCHAR | 已检查（if 判断） | 开源 |
| L140 | `QBSS_LoadAlarm` | `wlan_operate_get_ht_bw` | UCHAR | 已检查（if 判断） | 开源 |
| L143 | `QBSS_LoadAlarm` | `wlan_config_get_ch_band` | UCHAR | 已检查（if 判断） | 开源 |
| L153 | `QBSS_LoadAlarm` | `entry_get` | `MAC_TABLE_ENTRY*` | 已检查（后续 IS_ENTRY_CLIENT） | 开源 |
| L163 | `QBSS_LoadAlarm` | `hc_is_sw_wcid` | BOOLEAN | **已检查** | 开源 |
| L172 | `QBSS_LoadAlarm` | `RTMPSendWirelessEvent` | VOID | void 函数 | 有源码 |
| L180 | `QBSS_LoadAlarm` | `MlmeAllocateMemory` | NDIS_STATUS | **已检查**（L182 `if (NStatus != SUCCESS)`） | 开源 |
| L191 | `QBSS_LoadAlarm` | `MgtMacHeaderInit` | VOID | void 函数 | 有源码 |
| L195 | `QBSS_LoadAlarm` | `MakeOutgoingFrame` | ULONG | **未检查**（ElmLen 无意义） | 开源 |
| L199 | `QBSS_LoadAlarm` | `MiniportMMRequest` | NDIS_STATUS | **未检查** ← 高风险 | 有源码 |
| L200 | `QBSS_LoadAlarm` | `MlmeFreeMemory` | VOID | void 函数 | 开源 |
| L207 | `QBSS_LoadAlarm` | `wapp_handle_sta_disassoc` | ? | **未检查** | 有源码 |
| L209 | `QBSS_LoadAlarm` | `mac_entry_delete` | VOID | void 函数 | 开源 |
| L215 | `QBSS_LoadAlarm` | `wlan_operate_set_ht_bw` | INT32 | **未检查** ← 高风险 | 开源 |
| L218 | `QBSS_LoadAlarm` | `QBSS_LoadAlarmResume` | VOID | void 函数 | 本文件 |
| L227 | `QBSS_LoadAlarm` | `RTEnqueueInternalCmd` | NDIS_STATUS | **未检查** ← 高风险 | 开源 |
| L253 | `QBSS_LoadAlarmBusyTimeThresholdReset` | `HcGetQloadCtrl` | `QLOAD_CTRL*` | 未判空直接解引用 | 开源 |
| L290 | `QBSS_LoadInit` | `HcGetQloadCtrlByRf` | `QLOAD_CTRL*` | **已检查**——但静默跳过 | 开源 |
| L301 | `QBSS_LoadInit` | `AsicSetChBusyStat` | INT | **未检查** ← 高风险 | 有源码函数指针 |
| L309-310 | `QBSS_LoadInit` | `NdisZeroMemory` | VOID（宏→memset） | void 宏 | 开源 |
| L318 | `QBSS_LoadInit` | `QBSS_LoadAlarmReset` | VOID | void 函数 | 本文件 |
| L345 | `QBSS_LoadAlarmReset` | `HcGetQloadCtrl` | `QLOAD_CTRL*` | 未判空直接解引用 | 开源 |
| L351 | `QBSS_LoadAlarmReset` | `QBSS_LoadAlarmBusyTimeThresholdReset` | VOID | void 函数 | 本文件 |
| L374 | `QBSS_LoadAlarmResume` | `HcGetQloadCtrl` | `QLOAD_CTRL*` | 未判空直接解引用 | 开源 |
| L399 | `QBSS_LoadAlarmSuspend` | `HcGetQloadCtrl` | `QLOAD_CTRL*` | 未判空直接解引用 | 开源 |
| L423 | `QBSS_LoadBusyTimeGet` | `HcGetQloadCtrl` | `QLOAD_CTRL*` | 未判空直接解引用 | 开源 |
| L452 | `QBSS_LoadIsAlarmIssued` | `HcGetQloadCtrl` | `QLOAD_CTRL*` | 未判空直接解引用 | 开源 |
| L483 | `QBSS_LoadIsBusyTimeAccepted` | `HcGetQloadCtrl` | `QLOAD_CTRL*` | 未判空直接解引用 | 开源 |
| L506 | `MakeQBSSLoadIe` | `hc_get_qload_by_wdev` | `VOID*` | **已检查**（L508 `if (pQloadCtrl && ...)`） | 开源 |
| L511 | `MakeQBSSLoadIe` | `QBSS_LoadElementAppend_HSTEST` | UINT32 | **已检查**（累加到 FrameLen） | 本文件 |
| L514 | `MakeQBSSLoadIe` | `QBSS_LoadElementAppend` | UINT32 | **已检查**（累加到 FrameLen） | 本文件 |
| L528 | `QBSS_LoadElementAppend_HSTEST` | `HcGetQloadCtrl` | `QLOAD_CTRL*` | 未判空直接解引用 | 开源 |
| L546 | `QBSS_LoadElementAppend_HSTEST` | `MakeOutgoingFrame` | ULONG | **未检查**（但 ElmLen 通过输出参数） | 开源 |
| L591 | `QBSS_LoadElementAppend` | `MakeOutgoingFrame` | ULONG | **未检查**（同上） | 开源 |
| L603 | `update_ap_qload_to_bcn` | `HcGetQloadCtrl` | `QLOAD_CTRL*` | 未判空直接解引用 | 开源 |
| L605 | `update_ap_qload_to_bcn` | `NdisGetSystemUpTime` | VOID | void 函数（输出参数） | 开源 |
| L606 | `update_ap_qload_to_bcn` | `QBSS_LoadUpdate` | VOID | void 函数 | 本文件 |
| L615 | `update_ap_qload_to_bcn` | `UpdateBeaconHandler` | VOID | void 函数 | 有源码 |
| L662 | `QBSS_LoadUpdate` | `HcGetQloadCtrl` | `QLOAD_CTRL*` | L683 防御性检查（无日志） | 开源 |
| L668 | `QBSS_LoadUpdate` | `HcGetAutoChCtrl` | `AUTO_CH_CTRL*` | 未判空直接解引用 | 开源 |
| L703 | `QBSS_LoadUpdate` | `QBSS_LoadAlarmBusyTimeThresholdReset` | VOID | void 函数 | 本文件 |
| L716 | `QBSS_LoadUpdate` | `hc_radio_query_by_wdev` | INT | **已检查**（L717 `if (...) return;`） | 开源（内部有源码函数指针） |
| L829 | `QBSS_LoadUpdate` | `UpdateBeaconHandler` | VOID | void 函数 | 有源码 |
| L873 | `QBSS_LoadUpdate` | `QBSS_LoadAlarm` | VOID | void 函数 | 本文件 |
| L900 | `QBSS_LoadStatusClear` | `hc_get_qload_by_wdev` | `VOID*` | **已检查**（L902 `if (pQloadCtrl)`） | 开源 |
| L939 | `Show_QoSLoad_Proc` | `HcGetQloadCtrl` | `QLOAD_CTRL*` | 未判空直接解引用 | 开源 |
| L991 | `Set_QloadClr_Proc` | pAd->wdev_list[i] | `wifi_dev*` | **已检查**（L992 `if (wdev)`） | 本文件 |
| L993 | `Set_QloadClr_Proc` | `QBSS_LoadStatusClear` | VOID | void 函数 | 本文件 |
| L1018 | `Set_QloadAlarmTimeThreshold_Proc` | `HcGetQloadCtrl` | `QLOAD_CTRL*` | 未判空直接解引用 | 开源 |
| L1020 | `Set_QloadAlarmTimeThreshold_Proc` | `os_str_tol` | long | **未检查**截断 | 开源 |
| L1021 | `Set_QloadAlarmTimeThreshold_Proc` | `QBSS_LoadAlarmReset` | VOID | void 函数 | 本文件 |
| L1046 | `Set_QloadAlarmNumThreshold_Proc` | `HcGetQloadCtrl` | `QLOAD_CTRL*` | 未判空直接解引用 | 开源 |
| L1048 | `Set_QloadAlarmNumThreshold_Proc` | `os_str_tol` | long | **未检查**截断 | 开源 |

---

## 七、汇总：10 项

### 1. 调用链总条数

本文件中共识别 **16 条主调用链**（编号 1-16），内部调用关系总计约 **50 个调用点**（包含重复调用的同一目标）。

### 2. 涉及文件清单（行号范围）

| 文件路径 | 行号范围 | 关系 |
|---------|---------|------|
| `ap/ap_qload.c` | 1–1055 | 主分析文件 |
| `ap/ap.c` | 546 | 调用 `QBSS_LoadInit` |
| `ap/ap_cfg.c` | 610-615, 685, 1680-1682, 2174, 2752, 11995, 26004 | 注册 iwpriv 命令（qload、qloadclr、qloadalarmtimethres、qloadalarmnumthres）；Beacon 变更时调 `QBSS_LoadAlarmReset` |
| `ap/ap_autoChSel.c` | 733, 775 | 调用 `QBSS_LoadIsBusyTimeAccepted` |
| `common/bcn.c` | 1271, 1507 | 调用 `MakeQBSSLoadIe`、`QBSS_LoadIsAlarmIssued` |
| `common/mlme.c` | 2468-2469, 2501 | 调用 `update_ap_qload_to_bcn`、`Show_QoSLoad_Proc` |
| `common/cmm_cmd.c` | 541 | 信道切换后调用 `QBSS_LoadAlarmResume` |
| `common/fsm/ap_mgmt_sync.c` | 959-969 | 直接调用 `QBSS_LoadElementAppend` |
| `hw_ctrl/hdev_ctrl.c` | 1234-1280 | 提供 `HcGetQloadCtrl`、`HcGetQloadCtrlByRf`、`hc_get_qload_by_wdev` |
| `hw_ctrl/hw_ctrl.c` | 1033 | PRETBTT 事件中直接调用 `QBSS_LoadUpdate` |
| `hw_ctrl/cmm_asic.c` | 500-511 | 提供 `AsicSetChBusyStat`（内部有源码函数指针） |
| `common/cmm_cfg.c` | 589-601 | 提供 `wmode_2_rfic` |
| `feature/wapp/wapp.c` | 2651 | WAPP 1 秒定时器直接调用 `QBSS_LoadUpdate` |
| `feature/hs_r2/hotspot.c` | 1137-1145 | 独立 `hotspot_update_ap_qload_to_bcn`（内部也调 `QBSS_LoadUpdate`） |
| `feature/oce/oce.c` | — | 引用 `HcGetQloadCtrl`（间接） |
| `os/linux/cfg80211/cfg80211_vndr_ap.c` | 61 | Beacon 周期变更时调 `QBSS_LoadAlarmReset` |
| `os/linux/cfg80211/cfg80211drv.c` | 3010-3016 | 引用 `HcGetQloadCtrl`（Survey 信息） |
| `include/rtmp.h` | 5426-5482 | `QLOAD_CTRL` 结构体定义（含 `QLOAD_FUNC_BUSY_TIME_STATS` 和 `QLOAD_FUNC_BUSY_TIME_ALARM` 宏定义） |
| `include/ap/ap.h` | 446-465 | 函数声明 |
| `include/hdev_ctrl.h` | 195-212 | 函数声明（HcGetQloadCtrl 等） |
| `include/hw_ctrl/cmm_asic.h` | 183 | AsicSetChBusyStat 声明 |

### 3. 有条件声明无定义的函数名

无。本文件中所有函数均有定义。但 `QBSS_LoadBusyTimeGet` 在头文件中声明，在本仓库开源代码中无外部调用者——可能通过 EXPORT_SYMBOL 供外部 ko 使用。

### 4. 条件编译宏出现位置汇总

见第四节。共 **13 个宏**（含 `AP_QLOAD_SUPPORT` 全文件守卫），出现约 **80+ 次**。最复杂的是 `QBSS_LoadUpdate`（L646–L881），同时受 `QLOAD_FUNC_BUSY_TIME_ALARM`、`QLOAD_FUNC_BUSY_TIME_STATS`、`DOT11_N_SUPPORT`、`OFFCHANNEL_SCAN_FEATURE`、`ACS_CTCC_SUPPORT`、`OCE_SUPPORT` 6 个宏控制。

### 5. 所有函数指针注册和调用位置

**本文件内无任何函数指针的直接使用。** 所有函数指针的间接使用通过开源中转函数：

- `AsicSetChBusyStat`（`cmm_asic.c:500`）内部调 `arch_ops->archSetChBusyStat`
- `hc_radio_query_by_wdev`（`hdev_ctrl.c`）内部调 `hdev_ops->radio_info`
- `MiniportMMRequest` 内部走 hif ops

**注册点：** 全部不在开源代码中。由闭源初始化代码在芯片加载时填充（`chip/mac_mt/` 预编译 `.o` 文件）。

### 6. 所有返回值没被检查的地方——每个标记非void/void/宏

**高风险（非 void 有返回值但未检查）：**

| 行号 | 调用者函数 | 目标函数 | 返回值类型 | 说明 |
|------|-----------|---------|-----------|------|
| **L199** | `QBSS_LoadAlarm` | `MiniportMMRequest` | NDIS_STATUS | 去认证帧发送失败无感知 |
| **L215** | `QBSS_LoadAlarm` | `wlan_operate_set_ht_bw` | INT32 | 带宽切换失败无感知 |
| **L227** | `QBSS_LoadAlarm` | `RTEnqueueInternalCmd` | NDIS_STATUS | 信道重扫命令入队失败无感知 |
| **L301** | `QBSS_LoadInit` | `AsicSetChBusyStat` | INT | 硬件忙统计使能失败无感知 |
| **L1020** | `Set_QloadAlarmTimeThreshold_Proc` | `os_str_tol` | long | 强制转 UCHAR 截断无感知 |
| **L1048** | `Set_QloadAlarmNumThreshold_Proc` | `os_str_tol` | long | 同上 |

**安全已检查（非 void，已正确处理）：**
- L131: `hc_is_sw_sta_enable` → 已三元判断 `? TRUE : FALSE`
- L139-140: `wlan_operate_get_ext_cha` / `get_ht_bw` → 已 `if` 判断
- L163: `hc_is_sw_wcid` → 已 `if` 条件
- L180-188: `MlmeAllocateMemory` → 已 `if (NStatus != SUCCESS)`
- L290-291: `HcGetQloadCtrlByRf` → 已 `if (!pQloadCtrl)`
- L506-508: `hc_get_qload_by_wdev` → 已 `if (pQloadCtrl && ...)`
- L716-717: `hc_radio_query_by_wdev` → 已 `if (...) return;`
- L900-902: `hc_get_qload_by_wdev` → 已 `if (pQloadCtrl)`
- L991-992: `pAd->wdev_list[i]` → 已 `if (wdev)`

**void 函数（无返回值，不构成风险）：**
- L128, L218: `QBSS_LoadAlarmSuspend/Resume`
- L172: `RTMPSendWirelessEvent`
- L200: `MlmeFreeMemory`
- L209: `mac_entry_delete`
- L351: `QBSS_LoadAlarmBusyTimeThresholdReset`
- L605: `NdisGetSystemUpTime`（输出参数）
- L615, L829: `UpdateBeaconHandler`
- L873: `QBSS_LoadAlarm`
- L993: `QBSS_LoadStatusClear`

**宏：**
- L309-310: `NdisZeroMemory` → 展开为 `memset`，无返回值

### 7. 所有错误被静默消耗的地方——每个标注有日志/无日志

| 行号 | 函数 | 错误场景 | 处理方式 | 有日志？ |
|------|------|---------|---------|---------|
| **L180-188** | `QBSS_LoadAlarm` | `MlmeAllocateMemory` 失败 | `continue` 跳过当前 STA | **有日志**（MTWF_DBG, DBG_LVL_INFO） |
| **L199** | `QBSS_LoadAlarm` | `MiniportMMRequest` 失败 | 完全不处理，继续 | **无日志** ← 高风险 |
| **L215** | `QBSS_LoadAlarm` | `wlan_operate_set_ht_bw` 失败 | 完全不处理 | **无日志** ← 高风险 |
| **L227** | `QBSS_LoadAlarm` | `RTEnqueueInternalCmd` 失败 | 完全不处理 | **无日志** ← 高风险 |
| **L291-292** | `QBSS_LoadInit` | `pQloadCtrl == NULL` | `continue` 跳过该 BSS | **无日志** |
| **L301** | `QBSS_LoadInit` | `AsicSetChBusyStat` 失败 | 完全不处理 | **无日志** ← 高风险 |
| **L613** | `update_ap_qload_to_bcn` | `pMbss == NULL` | 跳过该 BSS | **无日志** |
| **L614** | `update_ap_qload_to_bcn` | `bAllowBeaconing == FALSE` | 跳过该 BSS | **无日志** |
| **L678-680** | `QBSS_LoadUpdate` | `wdev == NULL` | return | **有日志**（DBG_LVL_ERROR） |
| **L683-684** | `QBSS_LoadUpdate` | `pQloadCtrl == NULL` | return | **无日志** ← 与 L678 不一致 |
| **L687-689** | `QBSS_LoadUpdate` | FlgQloadEnable == 0 或已挂起 | return | **无日志** |
| **L716-717** | `QBSS_LoadUpdate` | `hc_radio_query_by_wdev` 失败 | return | 无额外日志（被调函数可能有） |
| **L829** | `QBSS_LoadUpdate` | OCE Beacon 更新 | UpdateBeaconHandler VOID | **无日志** |
| **L1020** | `Set_QloadAlarmTimeThreshold_Proc` | `os_str_tol` 返回值截断 | 静默截断 | **无日志** |
| **L1048** | `Set_QloadAlarmNumThreshold_Proc` | `os_str_tol` 返回值截断 | 静默截断 | **无日志** |

### 8. 涉及的其他模块名称

| 模块 | 文件 | 与本文件的交互方式 |
|-----|------|------------------|
| **AP 核心** | `ap/ap.c` | 调用 `QBSS_LoadInit`（AP 初始化） |
| **AP 配置** | `ap/ap_cfg.c` | 注册全部 iwpriv 命令；Beacon 变更时调 `QBSS_LoadAlarmReset` |
| **Beacon 管理** | `common/bcn.c` | 调用 `MakeQBSSLoadIe`（Beacon 组装）、`QBSS_LoadIsAlarmIssued`（DTIM 处理） |
| **MLME 周期** | `common/mlme.c` | 调用 `update_ap_qload_to_bcn`（每秒）、`Show_QoSLoad_Proc` |
| **FSM 状态机** | `common/fsm/ap_mgmt_sync.c` | 直接调用 `QBSS_LoadElementAppend`（Probe Response 同步） |
| **命令队列** | `common/cmm_cmd.c` | 信道重扫后调用 `QBSS_LoadAlarmResume`；实现 `RTEnqueueInternalCmd` |
| **硬件控制层（HW CTRL）** | `hw_ctrl/hdev_ctrl.c` | 提供 `HcGetQloadCtrl`、`HcGetQloadCtrlByRf`、`hc_get_qload_by_wdev`、`hc_radio_query_by_wdev` |
| **硬件控制层（HW CTRL）** | `hw_ctrl/hw_ctrl.c` | PRETBTT 事件中直接调用 `QBSS_LoadUpdate` |
| **ASIC 操作** | `hw_ctrl/cmm_asic.c` | 实现 `AsicSetChBusyStat`（内部函数指针→有源码） |
| **信道/频段配置** | `protocol/leagcy/be_ht.c` | 实现 `wlan_operate_set_ht_bw`、`wlan_operate_get_ht_bw`、`wlan_operate_get_ext_cha` 等 |
| **自动信道选择（ACS）** | `ap/ap_autoChSel.c` | 调用 `QBSS_LoadIsBusyTimeAccepted`（ACS 信道排序过滤） |
| **WAPP（MAP R2）** | `feature/wapp/wapp.c` | 1 秒定时器直接调用 `QBSS_LoadUpdate`；接收 `wapp_handle_sta_disassoc` |
| **HotSpot 2.0** | `feature/hs_r2/hotspot.c` | 独立 `hotspot_update_ap_qload_to_bcn`（2 秒周期，内部调 `QBSS_LoadUpdate`） |
| **OCE** | `feature/oce/oce.c` | 通过宏 `IS_OCE_ENABLE` 和 `SameChanUtil` 影响 Beacon 更新逻辑 |
| **cfg80211 厂商命令** | `os/linux/cfg80211/cfg80211_vndr_ap.c` | Beacon 周期变更时调 `QBSS_LoadAlarmReset` |
| **cfg80211 驱动接口** | `os/linux/cfg80211/cfg80211drv.c` | 引用 `HcGetQloadCtrl`（Survey 数据收集） |

### 9. 同类异常处理方式对比表（同一函数内不同异常场景处理方式不一致的）

| 函数 | 行号A | 异常场景A | 处理方式A | 行号B | 异常场景B | 处理方式B | 一致？ |
|------|-------|----------|----------|-------|----------|----------|-------|
| `QBSS_LoadUpdate` | L678-680 | `wdev == NULL` | 打印 `DBG_LVL_ERROR` 日志后 return | L683-684 | `pQloadCtrl == NULL` | 直接 return，**无日志** | [错误] 不一致 |
| `QBSS_LoadUpdate` | L687-688 | `FlgQloadEnable == 0` | 直接 return，无日志 | L678-680 | `wdev == NULL` | 有日志 | [错误] 不一致 |
| `QBSS_LoadInit` | L291-292 | `pQloadCtrl == NULL`（来自 HcGetQloadCtrlByRf） | `continue`，无日志 | L301 | `AsicSetChBusyStat` 失败 | 完全忽略，无日志 | [正确] 一致（都无日志）——但都是异常 |
| `QBSS_LoadAlarm` | L180-188 | `MlmeAllocateMemory` 失败 | 打印日志，`continue` 跳过 STA | L199 | `MiniportMMRequest` 失败 | 无日志，继续 | [错误] 不一致 |
| `QBSS_LoadAlarm` | L215 | `wlan_operate_set_ht_bw` 失败 | 无日志，FlgQloadAlarm 仍标 TRUE | L180-188 | `MlmeAllocateMemory` 失败 | 有日志 | [错误] 不一致 |
| `update_ap_qload_to_bcn` | L613 | `pMbss == NULL` | 跳过该 BSS，无日志 | L614 | `bAllowBeaconing == FALSE` | 跳过该 BSS，无日志 | [正确] 一致 |
| `Set_QloadAlarmTimeThreshold_Proc` | 函数体 | 宏 `QLOAD_FUNC_BUSY_TIME_ALARM` 未定义 | 空操作，返回 TRUE | 函数体 | 宏已定义 | 执行设置逻辑 | [错误] 用户无反馈差异 |

### 10. 调用者并发分析

| 函数 | 调用者（文件:行号） | 调用者上下文 | 是否可能并发执行 | 有锁保护？ |
|------|-------------------|-------------|----------------|----------|
| `QBSS_LoadInit` | `ap/ap.c:546` | AP 初始化（单次，启动路径） | [错误] 单线程（启动时） | 不适用 |
| `QBSS_LoadAlarm` | `QBSS_LoadUpdate` L873 | 定时器/PRETBTT 回调/周期函数 | [警告] 可能——QBSS_LoadUpdate 有4个调用者 | [错误] **无锁** |
| `QBSS_LoadAlarmReset` | `QBSS_LoadInit` L318 / `Set_QloadAlarmTimeThreshold_Proc` L1021 / `ap_cfg.c:11995` / `cfg80211_vndr_ap.c:61` | 初始化 / iwpriv / Beacon 配置变更 | [警告] iwpriv 可与定时器并发 | [错误] **无锁** |
| `QBSS_LoadAlarmResume` | `QBSS_LoadAlarm` L218 / `cmm_cmd.c:541` | 告警处理 / 信道切换完成 | [警告] 可能并发 | [错误] **无锁** |
| `QBSS_LoadAlarmSuspend` | `QBSS_LoadAlarm` L128（static，仅本文件） | 告警处理 | [错误] 单调用栈 | 不适用 |
| `QBSS_LoadBusyTimeGet` | 无外部调用者 | — | N/A | N/A |
| `QBSS_LoadIsAlarmIssued` | `common/bcn.c:1507` | Beacon 发送路径（定时器或硬件事件） | [警告] Beacon 发送与 QBSS_LoadUpdate 可并发 | [错误] **无锁** |
| `QBSS_LoadIsBusyTimeAccepted` | `ap/ap_autoChSel.c:733,775` | ACS 扫描路径 | [警告] ACS 扫描与 QBSS_LoadUpdate 可并发 | [错误] **无锁** |
| `MakeQBSSLoadIe` | `common/bcn.c:1271` | Beacon 帧组装 | [警告] Beacon 定时器与 QBSS_LoadUpdate 可并发 | [错误] **无锁** |
| `QBSS_LoadElementAppend` | `MakeQBSSLoadIe` L514 / `fsm/ap_mgmt_sync.c:969` | Beacon 组装 / Probe Response 同步 | [警告] 不同路径可并发 | [错误] **无锁** |
| `update_ap_qload_to_bcn` | `common/mlme.c:2469` | 每秒定时器 | [警告] 与其他定时器可并发 | [错误] **无锁** |
| **`QBSS_LoadUpdate`** | **`update_ap_qload_to_bcn` L606 / `hw_ctrl/hw_ctrl.c:1033` / `wapp/wapp.c:2651` / `hotspot.c:1145`** | **4 个不同调用者：MLME 定时器 / PRETBTT 事件回调 / WAPP 定时器 / Hotspot 定时器** | [警告] **可并发执行**——多个定时器回调可在不同 CPU 核上同时运行 | [错误] **`QLOAD_CTRL` 所有字段无锁保护！** |
| `QBSS_LoadStatusClear` | `Set_QloadClr_Proc` L993（iwpriv） | iwpriv 命令路径 | [警告] iwpriv 可与定时器路径并发 | [错误] **无锁** |
| `Show_QoSLoad_Proc` | `ap_cfg.c:2752` / `mlme.c:2501` | iwpriv 命令 / macwd 诊断 | [警告] iwpriv 可与定时器路径并发 | [错误] **无锁** |
| `Set_QloadClr_Proc` | `ap_cfg.c:1680` | iwpriv 命令 | [警告] iwpriv 可与定时器路径并发 | [错误] **无锁** |
| `Set_QloadAlarmTimeThreshold_Proc` | `ap_cfg.c:1681` | iwpriv 命令 | [警告] iwpriv 可与定时器路径并发 | [错误] **无锁** |
| `Set_QloadAlarmNumThreshold_Proc` | `ap_cfg.c:1682` | iwpriv 命令 | [警告] iwpriv 可与定时器路径并发 | [错误] **无锁** |

**并发分析结论：**

`QLOAD_CTRL` 结构体（`include/rtmp.h:5426-5482`）的所有字段在 `QBSS_LoadUpdate` 中被频繁读写（L710: `QloadUpTimeLast = UpTime`、L794-795: `QloadChanUtilTotal +=`、L815-816: `QloadChanUtil =`、L845: `QloadAlarmBusyNum++`），同时该函数有 **4 个独立调用者**运行在不同定时器/事件回调中。此外，bcn.c、iwpriv 命令路径也会读取或修改 QLOAD_CTRL 字段。

整个结构体**没有任何显式锁保护**（没有 `NdisAcquireSpinLock` / `spin_lock` / `mutex_lock`），依赖调用者保证单线程——但这个假设不成立，因为多个定时器可以在 SMP 系统上并发执行。

---

## 八、特别注意事项

### 8.1 UpTime 回绕风险

`QBSS_LoadUpdate` L694-696：
```c
TimePeriod = (UINT32)(UpTime - pQloadCtrl->QloadUpTimeLast);
```
`ULONG UpTime` 是 32 位无符号整数，在 49.7 天运行后会回绕到 0。回绕时 `UpTime < QloadUpTimeLast`，`if` 条件不成立，该分支跳过，忙时阈值不会被重算。

### 8.2 整型转换安全问题

`QLOAD_CTRL` 定义中 `QloadChanUtilBeaconCnt`、`QloadChanUtilBeaconInt` 均为 `UINT8`（0-255），但 `QloadChanUtilBeaconInt` 默认值为 5（L299），累加后做除法。当 `BeaconCnt` 在极端情况下（如重入）超过 `BeaconInt` 时不会溢出但逻辑可能异常。

`QloadAlarmBusyTimeThreshold` 为 `UINT8`，用户通过 `os_str_tol` 输入 long 值后强制转换为 `UCHAR`（L1020, L1048），输入范围未校验。

### 8.3 默认告警阈值 = 0

`QBSS_LOAD_ALRAM_BUSY_TIME_THRESHOLD` 定义为 0（L70），意味着**告警功能默认完全禁用**。用户必须通过 `iwpriv` 显式设置阈值才能启用。在启用之前，即使信道 100% 繁忙，系统也不会触发任何告警动作。

### 8.4 HcGetQloadCtrl 返回值安全性

`HcGetQloadCtrl` 永不返回 NULL（返回嵌入式地址），因此它的返回值未判空是安全的。但 `hc_get_qload_by_wdev` 和 `HcGetQloadCtrlByRf` 可能返回 NULL——本文件已在这两个函数的调用点做了 NULL 检查（L508, L902, L291）。

### 8.5 两个 iwpriv set 函数在宏未定义时返回 TRUE

`Set_QloadAlarmTimeThreshold_Proc`（L1015）和 `Set_QloadAlarmNumThreshold_Proc`（L1043）当 `QLOAD_FUNC_BUSY_TIME_ALARM` 未定义时，函数体为空但仍返回 `TRUE`（L1024, L1050）。用户执行 `iwpriv ra0 set qloadalarmtimethres=90` 后会看到操作成功，但没有任何效果。

---

## 九、关键结论

1. **`QBSS_LoadUpdate` 是并发安全漏洞中心**——4 个独立调用者、`QLOAD_CTRL` 无锁保护、SMP 系统上有数据竞争风险。
2. **4 处非 void 返回值完全静默忽略**（L199 MiniportMMRequest、L215 wlan_operate_set_ht_bw、L227 RTEnqueueInternalCmd、L301 AsicSetChBusyStat）——在告警流程和初始化流程中，这些失败完全不被感知。
3. **异常处理不一致**——`QBSS_LoadUpdate` L678 和 L683 对同级别异常（指针 NULL）一个有日志一个无日志。
4. **告警功能默认禁用**——宏 `QBSS_LOAD_ALRAM_BUSY_TIME_THRESHOLD` = 0，用户需手动启用。
5. **iwpriv 命令静默空操作**——告警阈值命令在宏未定义时无任何反馈。
6. **UpTime 49.7 天回绕**——运行超过约 50 天后忙时阈值重算跳过。
7. **所有函数指针的注册点都在有源码**——开源代码中只能看到调用链，看不到注册链。
8. **本文件不包含任何函数指针的直接使用**——所有对外调用都是直接函数调用。
