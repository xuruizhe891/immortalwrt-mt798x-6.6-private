# 追溯报告：ap_qload.c — QBSS Load 模块全链追溯

> **文件路径（当前读的副本）**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
> **同名副本确认**：`package/mtk/drivers/mt_hwifi/src/mt_wifi/ap/ap_qload.c` — 与当前副本内容完全一致（diff 无输出）
> **总行数**：1055 行
> **文件守卫**：`#ifdef AP_QLOAD_SUPPORT` — 在 `include/rtmp_comm.h:59` 无条件 `#define`（始终启用）
> **底层架构**：Ralink NDIS（2002）→ MediaTek SDK → WiFi 7 扩展

---

## 阅读基础确认

### 结构体 `_QLOAD_CTRL`（`include/rtmp.h:5426-5482`）

关键字段：
- `FlgQloadEnable` (UINT8) — 是否启用 QBSS Load
- `QloadChanUtilTotal` / `QloadChanUtilTotalCcaNavTx` — 累积信道忙时间
- `QloadChanUtilBeaconCnt` / `QloadChanUtilBeaconInt` — 累计信标计数/间隔
- `QloadLatestChannelBusyTimePri` / `Sec` (UINT32) — 最近主/辅信道忙时间
- `QloadBusyCountPri[QLOAD_BUSY_INTERVALS]` / `QloadBusyCountSec[...]` — 忙时分桶统计

告警相关字段（`QLOAD_FUNC_BUSY_TIME_ALARM`）：
- `FlgQloadAlarmIsSuspended` (BOOLEAN)
- `QloadAlarmBusyTimeThreshold` (UINT8)
- `QloadAlarmBusyNumThreshold` / `QloadAlarmBusyNum` (UINT8)
- `QloadAlarmDuration` (UINT8) — 单位 TBTT
- `QloadAlarmNumber` (UINT32) — 累计告警次数
- `FlgQloadAlarm` (BOOLEAN)
- `QloadTimePeriodLast` / `QloadBusyTimeThreshold` (UINT32)

### 条件编译宏状态确认

| 宏 | 定义位置 | 状态 |
|---|---|---|
| `AP_QLOAD_SUPPORT` | `rtmp_comm.h:59` | **无条件定义** |
| `QLOAD_FUNC_BUSY_TIME_STATS` | `rtmp.h:5449` | **无条件定义**（结构体内） |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | `rtmp.h:5453` | **无条件定义**（结构体内） |
| `QLOAD_BUSY_INTERVALS` | `rtmp.h:5456` | 固定值为 20 |

> **重要**：`QLOAD_FUNC_BUSY_TIME_ALARM` 和 `QLOAD_FUNC_BUSY_TIME_STATS` 是**无条件定义**的，不在 Kconfig 中控制。所有 `#ifdef` 分支在当前构建中**恒真**。但本报告仍标注每条分支，供配置变化时参考。

### 基础宏/常量

| 宏 | 值 | 用途 |
|---|---|---|
| `ELM_QBSS_LOAD_ID` | 11 | Element ID |
| `ELM_QBSS_LOAD_LEN` | 5 | QBSS Load IE 长度 |
| `QBSS_LOAD_ALRAM_BUSY_TIME_THRESHOLD` | 0 | 告警时间阈值（0=禁用） |
| `QBSS_LOAD_ALRAM_BUSY_NUM_THRESHOLD` | 10 | 告警次数阈值 |
| `QBSS_LOAD_ALARM_DURATION` | 100 | 告警间隔（单位 TBTT） |
| `QLOAD_BUSY_INTERVALS` | 20 | 忙时分桶数 |

---

## 工作记录 #1（第 1-300 行）

覆盖范围：前向声明、`QBSS_LoadAlarm`、`QBSS_LoadAlarmBusyTimeThresholdReset`、`QBSS_LoadInit`

---

## 调用链详细分析

---

### 调用链 #1：`QBSS_LoadInit`（L278-323）— 初始化

**入口**：`ap_qload.c:278` → `VOID QBSS_LoadInit(RTMP_ADAPTER *pAd)`

**调用者**：
- `ap/ap.c:546` — AP 模块初始化阶段

**调用处代码摘要**：
```c
QBSS_LoadInit(pAd);
```

**返回值处理**：void — 无返回值

**内部调用链**：

#### 子链 #1a：`HcGetQloadCtrlByRf(pAd, wmode_2_rfic(...))` — L290

```
入口：ap_qload.c:290 → hw_ctrl/hdev_ctrl.c:1239 → (闭源 hdev_ops 层)
```

**调用处代码摘要**：
```c
pQloadCtrl = (struct _QLOAD_CTRL *) HcGetQloadCtrlByRf(pAd,
    wmode_2_rfic(pAd->ApCfg.MBSSID[IdBss].wdev.PhyMode));
```

**返回值处理**：**已检查** — `if (!pQloadCtrl) continue;`（L291-292）

**异常路径**：
- `HcGetQloadCtrlByRf` 返回 NULL（当 RFIC 不匹配时）：`continue` 跳过该 BSS
- `wmode_2_rfic` 返回值转换：外部函数，未跟踪实现

**关键变量**：`IdBss` — 循环计数器，范围为 `[0, pAd->ApCfg.BssidNum) ∩ [0, MAX_BEACON_NUM)`

**条件编译分支**：
- L286-288：`DOT11K_RRM_SUPPORT` — 若启用，RRM BSS 也可以触发 QBSS Load 初始化

**边界标注**：`HcGetQloadCtrlByRf` 实现在 `hw_ctrl/hdev_ctrl.c`（同一 ko，开源 shim），内部访问 `pHwResource->PhyCtrl.QloadCtrl`。已追到实现内部，未发现进一步函数指针调用。

---

#### 子链 #1b：`AsicSetChBusyStat(pAd, pQloadCtrl->FlgQloadEnable)` — L301

```
入口：ap_qload.c:301 → hw_ctrl/cmm_asic.c:500 → arch_ops->archSetChBusyStat(有源码)
```

**调用处代码摘要**：
```c
AsicSetChBusyStat(pAd, pQloadCtrl->FlgQloadEnable);
```

**返回值处理**：**未检查** — 返回 `INT`，被完全丢弃

**异常路径**：
- 硬件寄存器写失败：静默忽略，无日志，无错误传播。后续 `OneSecMibBucket` 读取可能无效

**关键变量**：`pQloadCtrl->FlgQloadEnable` — 刚设为 `TRUE`

**边界标注**：`AsicSetChBusyStat` 在 `cmm_asic.c:500` 实现（开源），内部调用 `arch_ops->archSetChBusyStat` 函数指针。此函数指针的注册点在闭源 prebuilt 对象中，**未能在开放源码中找到注册点**。

---

#### 子链 #1c：`NdisZeroMemory` — L309-310

```
ap_qload.c:309-310 → NDIS 宏（扩展为 memset）
```

**调用处代码摘要**：
```c
NdisZeroMemory(pQloadCtrl->QloadBusyCountPri, sizeof(pQloadCtrl->QloadBusyCountPri));
NdisZeroMemory(pQloadCtrl->QloadBusyCountSec, sizeof(pQloadCtrl->QloadBusyCountSec));
```

**返回值处理**：宏 — 无返回值

**条件编译分支**：`QLOAD_FUNC_BUSY_TIME_STATS`（恒真）

---

#### 子链 #1d：`QBSS_LoadAlarmReset(pAd)` — L318

**返回值处理**：void — 无返回值（见调用链 #2）

**条件编译分支**：`QLOAD_FUNC_BUSY_TIME_ALARM`（恒真）

---

### 调用链 #2：`QBSS_LoadAlarmReset`（L341-353）

**入口**：`ap_qload.c:341` → `VOID QBSS_LoadAlarmReset(RTMP_ADAPTER *pAd)`

**调用者**：
1. `ap_qload.c:318` — QBSS_LoadInit 内部
2. `ap_qload.c:1021` — Set_QloadAlarmTimeThreshold_Proc 内部
3. `os/linux/cfg80211/cfg80211_vndr_ap.c:61`
4. `ap/ap_cfg.c:11995`

**调用处代码摘要**：
```c
QBSS_LoadAlarmReset(pAd);
```

**返回值处理**：void — 无返回值

**内部调用链**：

#### 子链 #2a：`HcGetQloadCtrl(pAd)` — L345

```
ap_qload.c:345 → hw_ctrl/hdev_ctrl.c:1274
```

**调用处代码摘要**：
```c
QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);
```

**返回值处理**：未检查解引用。但 `HcGetQloadCtrl` 内部实现为直接取嵌入结构体地址，永不返回 NULL。

**边界标注**：已追到 `hdev_ctrl.c:1274` 实现（开源）。

#### 子链 #2b：`QBSS_LoadAlarmBusyTimeThresholdReset(pAd, pAd->CommonCfg.BeaconPeriod)` — L351

**返回值处理**：void — 无返回值（见调用链 #3）

**条件编译分支**：`QLOAD_FUNC_BUSY_TIME_ALARM`（恒真）

**异常路径汇总**：无异常路径。所有操作均为结构体字段赋值。

---

### 调用链 #3：`QBSS_LoadAlarmBusyTimeThresholdReset`（L249-259）

**入口**：`ap_qload.c:249` → `static VOID QBSS_LoadAlarmBusyTimeThresholdReset(RTMP_ADAPTER *pAd, UINT32 TimePeriod)`

**调用者**：
1. `ap_qload.c:351` — QBSS_LoadAlarmReset（传入 BeaconPeriod）
2. `ap_qload.c:703` — QBSS_LoadUpdate（传入实际 TimePeriod）

**调用处代码摘要**：
```c
pQloadCtrl->QloadBusyTimeThreshold = TimePeriod;
pQloadCtrl->QloadBusyTimeThreshold *= pQloadCtrl->QloadAlarmBusyTimeThreshold;
pQloadCtrl->QloadBusyTimeThreshold /= 100;
pQloadCtrl->QloadBusyTimeThreshold <<= 10; /* translate mini-sec to micro-sec */
```

**返回值处理**：void — 纯算术运算，无外部调用

**异常路径**：无。`QloadAlarmBusyTimeThreshold` 为 UINT8（0-255），乘积不会溢出 UINT32（最大 255 * 65535 = 16,711,425 < 2^32）。

**关键变量**：`pQloadCtrl->QloadBusyTimeThreshold` (UINT32)

**条件编译分支**：`QLOAD_FUNC_BUSY_TIME_ALARM`（恒真）

---

### 调用链 #4：`QBSS_LoadAlarmResume` / `QBSS_LoadAlarmSuspend`（L370-378 / L395-403）

**入口**：
- `ap_qload.c:370` → `VOID QBSS_LoadAlarmResume(RTMP_ADAPTER *pAd)`
- `ap_qload.c:395` → `static VOID QBSS_LoadAlarmSuspend(RTMP_ADAPTER *pAd)`

**调用者**：
- `QBSS_LoadAlarmResume`：`ap_qload.c:218`（QBSS_LoadAlarm 内部）、`common/cmm_cmd.c:541`
- `QBSS_LoadAlarmSuspend`：`ap_qload.c:128`（QBSS_LoadAlarm 内部）

**调用处代码摘要**：
```c
QBSS_LoadAlarmSuspend(pAd);  // L128 → pQloadCtrl->FlgQloadAlarmIsSuspended = TRUE
QBSS_LoadAlarmResume(pAd);   // L218 → pQloadCtrl->FlgQloadAlarmIsSuspended = FALSE
```

**返回值处理**：void

**内部调用**：`HcGetQloadCtrl(pAd)` — 同上，返回值未检查解引用

**异常路径**：无

**条件编译分支**：`QLOAD_FUNC_BUSY_TIME_ALARM`（恒真）

---

## 工作记录 #2（第 301-600 行）

覆盖范围：`QBSS_LoadInit` 剩余部分、`QBSS_LoadAlarmReset/Resume/Suspend`、`QBSS_LoadBusyTimeGet`、`QBSS_LoadIsAlarmIssued`、`QBSS_LoadIsBusyTimeAccepted`、`MakeQBSSLoadIe`、`QBSS_LoadElementAppend_HSTEST`、`QBSS_LoadElementAppend`、`update_ap_qload_to_bcn`

---

### 调用链 #5：`QBSS_LoadBusyTimeGet`（L420-429）

**入口**：`ap_qload.c:420` → `UINT32 QBSS_LoadBusyTimeGet(RTMP_ADAPTER *pAd)`

**调用者**：未在本文件内找到调用点；声明于 `include/ap/ap.h:449`，可能被 ACS 或其他模块调用。

**调用处代码摘要**：
```c
if (pQloadCtrl->QloadChanUtilBeaconCnt == 0)
    return pQloadCtrl->QloadChanUtilTotal;
return (pQloadCtrl->QloadChanUtilTotal / pQloadCtrl->QloadChanUtilBeaconCnt);
```

**返回值处理**：自身返回 UINT32，非 void

**内部调用**：`HcGetQloadCtrl(pAd)` — L423

**异常路径**：
- `QloadChanUtilBeaconCnt == 0` 时返回 `QloadChanUtilTotal`，避免除零
- 无其他异常处理

---

### 调用链 #6：`QBSS_LoadIsAlarmIssued`（L448-460）

**入口**：`ap_qload.c:448` → `BOOLEAN QBSS_LoadIsAlarmIssued(RTMP_ADAPTER *pAd)`

**调用者**：`common/bcn.c:1507`（Beacon 构建流程中检查是否有告警标志）

**调用处代码摘要**：
```c
FlgQloadIsAlarmIssued = QBSS_LoadIsAlarmIssued(pAd);
```

**返回值处理**：自身返回 BOOLEAN，非 void

**内部调用**：`HcGetQloadCtrl(pAd)` — L452

**异常路径**：
- 当 `QLOAD_FUNC_BUSY_TIME_ALARM` 未定义时返回 `FALSE`（恒真分支不执行，走 `#else` return FALSE）

**条件编译分支**：`QLOAD_FUNC_BUSY_TIME_ALARM`（恒真）

**特殊语义**：该函数有**副作用**——读取 `FlgQloadAlarm` 后将其清零（L455: `pQloadCtrl->FlgQloadAlarm = FALSE`）。多次调用会导致丢失告警标志。如果 bcn.c 调用者未正确处理此一次性语义，可能导致告警丢失。

---

### 调用链 #7：`QBSS_LoadIsBusyTimeAccepted`（L478-493）

**入口**：`ap_qload.c:478` → `BOOLEAN QBSS_LoadIsBusyTimeAccepted(RTMP_ADAPTER *pAd, UINT32 BusyTime)`

**调用者**：
- `ap/ap_autoChSel.c:733` 和 `ap_autoChSel.c:775` — ACS 信道选择时判断信道忙时间是否可接受

**调用处代码摘要**：
```c
if (QBSS_LoadIsBusyTimeAccepted(pAd, chanbusytime[ch]))
```

**返回值处理**：自身返回 BOOLEAN，非 void

**内部调用**：`HcGetQloadCtrl(pAd)` — L483

**异常路径**：
- `QloadAlarmBusyTimeThreshold == 0`：返回 TRUE（告警禁用时始终接受）
- `BusyTime >= QloadBusyTimeThreshold`：返回 FALSE
- 默认：返回 TRUE

**条件编译分支**：`QLOAD_FUNC_BUSY_TIME_ALARM`（恒真，但未定义时返回 TRUE）

---

### 调用链 #8：`MakeQBSSLoadIe`（L495-518）

**入口**：`ap_qload.c:495` → `VOID MakeQBSSLoadIe(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, BSS_STRUCT *pMbss, UCHAR apidx, ULONG *pFrameLen, UCHAR *pFrame)`

**调用者**：`common/bcn.c:1271` — Beacon/Probe Response 构建流程

**调用处代码摘要**：
```c
MakeQBSSLoadIe(pAd, wdev, pMbss, apidx, &FrameLen, pBeaconFrame);
```

**返回值处理**：void

**内部调用链**：

#### 子链 #8a：`hc_get_qload_by_wdev(wdev)` — L506

```
ap_qload.c:506 → hw_ctrl/hdev_ctrl.c:1253
```

**调用处代码摘要**：
```c
pQloadCtrl = (struct _QLOAD_CTRL *) hc_get_qload_by_wdev(wdev);
```

**返回值处理**：**已检查** — `if (pQloadCtrl && pQloadCtrl->FlgQloadEnable != 0)`

**异常路径**：
- `hc_get_qload_by_wdev` 返回 NULL：短路求值，`pQloadCtrl->FlgQloadEnable` 不会被访问 → 静默跳过 QBSS Load IE 添加，无日志

**边界标注**：`hc_get_qload_by_wdev` 在 `hdev_ctrl.c:1253` 实现（开源）。内部调用 `HcIsRadioAcq(wdev)`，失败时返回 NULL。已追到实现内部。

#### 子链 #8b：`QBSS_LoadElementAppend_HSTEST(...)` — L511 或 `QBSS_LoadElementAppend(...)` — L514

**调用处代码摘要**：
```c
#ifdef CONFIG_HOTSPOT_R2
    if (pMbss->HotSpotCtrl.QLoadTestEnable == 1)
        FrameLen += QBSS_LoadElementAppend_HSTEST(pAd, pFrame+FrameLen, apidx);
    else if (pMbss->HotSpotCtrl.QLoadTestEnable == 0)
#endif
        FrameLen += QBSS_LoadElementAppend(pAd, pFrame+FrameLen, pQloadCtrl, apidx);
```

**返回值处理**：返回值（UINT32）被累加到 `FrameLen`，**已使用**

**条件编译分支**：`CONFIG_HOTSPOT_R2` — 若未定义，直接走 `QBSS_LoadElementAppend`

---

### 调用链 #9：`QBSS_LoadElementAppend`（L570-595）

**入口**：`ap_qload.c:570` → `UINT32 QBSS_LoadElementAppend(RTMP_ADAPTER *pAd, UINT8 *pBeaconBuf, QLOAD_CTRL *pQloadCtrl, UCHAR apidx)`

**调用者**：
1. `ap_qload.c:514` — MakeQBSSLoadIe 内部
2. `common/fsm/ap_mgmt_sync.c:969` — AP 管理帧同步流程

**调用处代码摘要**：
```c
FrameLen += QBSS_LoadElementAppend(pAd, pFrame+FrameLen, pQloadCtrl, apidx);
```

**返回值处理**：自身返回 UINT32（IE 总长度），调用者 **已使用**

**内部调用**：`MakeOutgoingFrame(...)` — L591（宏，返回 ULONG `ElmLen`）

**异常路径**：
- `pQloadCtrl->FlgQloadEnable == 0`：返回 0
- `apidx >= MAX_BEACON_NUM`：返回 0（防御性检查）

**关键变量**：
- `pLoad->StationCount` = `le2cpu16(pAd->ApCfg.MBSSID[apidx].StaCount)` — STA 计数
- `pLoad->ChanUtil` = `pQloadCtrl->QloadChanUtilCcaNavTx` — 信道利用率（CCA+NAV+TX）
- `pLoad->AvalAdmCap` = `le2cpu16(0x7a12)` — 硬编码可用容量（32us 步长，约 1 秒）

---

### 调用链 #10：`QBSS_LoadElementAppend_HSTEST`（L521-551）

**入口**：`ap_qload.c:521` → `UINT32 QBSS_LoadElementAppend_HSTEST(...)` — 仅在 `CONFIG_HOTSPOT_R2` 下编译

**调用者**：`ap_qload.c:511` — MakeQBSSLoadIe 内部（当 `QLoadTestEnable == 1` 时）

**返回值处理**：自身返回 UINT32，调用者已使用

**内部调用**：
- `HcGetQloadCtrl(pAd)` — L528
- `MakeOutgoingFrame(...)` — L546（宏）

**异常路径**：
- `FlgQloadEnable == 0`：返回 0
- `apidx >= MAX_BEACON_NUM`：返回 0

**关键变量**：
- `pLoad->AvalAdmCap` = `le2cpu16(0xffff)` — 与普通版本不同，HSTEST 版本填入 0xffff

**条件编译分支**：`CONFIG_HOTSPOT_R2`

---

### 调用链 #11：`update_ap_qload_to_bcn`（L597-621）

**入口**：`ap_qload.c:597` → `VOID update_ap_qload_to_bcn(RTMP_ADAPTER *pAd)`

**调用者**：`common/mlme.c:2469` — 在 `MlmePeriodicExec` 中每秒调用一次

**调用处代码摘要**：`mlme.c:2468-2469`
```c
/* QBSS_LoadUpdate from Mib_Bucket */
update_ap_qload_to_bcn(pAd);
```

**返回值处理**：void

**内部调用链**：

#### 子链 #11a：`HcGetQloadCtrl(pAd)` — L603

**返回值处理**：未检查。返回值直接用于后续访问。

**边界标注**：永不返回 NULL（见调用链 #2a）。

#### 子链 #11b：`NdisGetSystemUpTime(&UpTime)` — L605

**调用处代码摘要**：
```c
NdisGetSystemUpTime(&UpTime);
```

**返回值处理**：void（填充参数指针）

**边界标注**：宏展开为 `*UpTime = jiffies`（OS 抽象层）。

#### 子链 #11c：`QBSS_LoadUpdate(pAd, UpTime)` — L606

**返回值处理**：void（见调用链 #12 详细分析）

#### 子链 #11d：`UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG))` — L615

**调用处代码摘要**：
```c
if (wdev->bAllowBeaconing)
    UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG));
```

**返回值处理**：未跟踪（外部函数，属于 bcn.c 模块）

**异常路径**：
- `pMbss == NULL`：跳过该 BSS
- `!wdev->bAllowBeaconing`：跳过该 BSS

**条件编译分支**：无（此调用无条件执行）

---

## 工作记录 #3（第 601-881 行）

覆盖范围：核心函数 `QBSS_LoadUpdate`（L646-881）—— 本文件最复杂的函数，包含完整的主/辅信道忙时间统计、信道利用率计算、告警检测逻辑。

---

### 调用链 #12：`QBSS_LoadUpdate`（L646-881）— 核心函数

**入口**：`ap_qload.c:646` → `VOID QBSS_LoadUpdate(RTMP_ADAPTER *pAd, ULONG UpTime)`

**调用者（4 处）**：

| 调用位置 | 模块 | 上下文 |
|---|---|---|
| `ap_qload.c:606` | update_ap_qload_to_bcn | MlmePeriodicExec 定时器 |
| `hw_ctrl/hw_ctrl.c:1033` | HW CTRL 驱动层 | 硬件控制回调 |
| `feature/wapp/wapp.c:2651` | WAPP 模块 | WAPP 周期处理 |
| `feature/hs_r2/hotspot.c:1145` | Hotspot 模块 | Hotspot 周期更新 |

**返回值处理**：void

**内部调用链详细分析**：

#### 子链 #12a：`HcGetQloadCtrl(pAd)` — L662

**调用处代码摘要**：
```c
QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);
```

**返回值处理**：**已检查**（本文件中唯一检查 `HcGetQloadCtrl` 返回值的地方）— `if (!pQloadCtrl) return;`（L683-684）

**异常路径对比**：
- L678-679：`wdev == NULL` → 打印 `DBG_LVL_ERROR` 日志后 return [正确] **有日志**
- L683-684：`pQloadCtrl == NULL` → 直接 return [错误] **无日志**
- L687-689：`FlgQloadEnable == 0` 或 `FlgQloadAlarmIsSuspended == TRUE` → 直接 return [错误] **无日志**

> **同类异常处理不一致**：wdev 为 NULL 时记录错误日志，但 pQloadCtrl 为 NULL 时完全静默。两者都是"前置条件不满足应跳过本次更新"的同类场景，错误级别相同（DBG_LVL_ERROR），处理方式却不一致。排查时需要注意：若 hdev_ctrl 未正确初始化或已销毁，此函数静默 return，调用者完全不知道本次更新没有执行。

#### 子链 #12b：`hc_radio_query_by_wdev(wdev, &oper)` — L716

```
ap_qload.c:716 → hw_ctrl/hdev_ctrl.c:424 → hdev_ops->radio_info(有源码)
```

**调用处代码摘要**：
```c
struct freq_oper oper;
if (hc_radio_query_by_wdev(wdev, &oper) != HC_STATUS_OK)
    return;
```

**返回值处理**：**已检查** — `!= HC_STATUS_OK` 时 return [正确]

**异常路径**：
- `hc_radio_query_by_wdev` 失败：return，不读取辅信道。主信道统计仍然继续执行（L767 行之后）。

**条件编译分支**：`DOT11_N_SUPPORT`（可能需要确认是否在代码中无条件定义）

**边界标注**：`hc_radio_query_by_wdev` 在 `hdev_ctrl.c:424` 有开源实现，内部调用 `ctrl->hdev_ops->radio_info` 函数指针。**此函数指针注册点在闭源芯片驱动中**。

#### 子链 #12c：`OneSecMibBucket` 数据读取 — L736, L767-768

**调用处代码摘要**：
```c
BusyTimeCcaNavTx = pAd->OneSecMibBucket.ChannelBusyTimeCcaNavTx; // L736 (辅信道)
BusyTime = pAd->OneSecMibBucket.ChannelBusyTime;                  // L767 (主信道)
BusyTimeCcaNavTx = pAd->OneSecMibBucket.ChannelBusyTimeCcaNavTx;  // L768 (主信道)
```

**返回值处理**：结构体字段读取，不涉及函数调用。数据来源于硬件 MIB 计数器。

**条件编译分支**：
- L727-730：`ACS_CTCC_SUPPORT` — 额外检查 autoChSel 状态机
- L738-748：`QLOAD_FUNC_BUSY_TIME_STATS`（恒真）— 辅信道忙时统计
- L749-758：`QLOAD_FUNC_BUSY_TIME_ALARM`（恒真）— 辅信道告警检测

#### 子链 #12d：忙时统计（主信道）— L767-781

- 数据来源：`pAd->OneSecMibBucket.ChannelBusyTime` + `ChannelBusyTimeCcaNavTx`
- 分桶：`(BusyTimeCcaNavTx >> 10) * QLOAD_BUSY_INTERVALS / TimePeriod`
- 边界保护：`>= QLOAD_BUSY_INTERVALS` 时截断
- 写入：`pQloadCtrl->QloadBusyCountPri[BusyTimeId]++`

**条件编译分支**：
- L771-781：`QLOAD_FUNC_BUSY_TIME_STATS`（恒真）
- L782-792：`QLOAD_FUNC_BUSY_TIME_ALARM`（恒真）

#### 子链 #12e：信道利用率更新 — L794-832

**调用处代码摘要**：
```c
pQloadCtrl->QloadChanUtilTotal += BusyTime;                            // L794
pQloadCtrl->QloadChanUtilTotalCcaNavTx += BusyTimeCcaNavTx;           // L795
if (++pQloadCtrl->QloadChanUtilBeaconCnt >= pQloadCtrl->QloadChanUtilBeaconInt) {
    // 计算 ChanUtil = total * 255 / (beaconInt * 1000000)
    // 更新 pQloadCtrl->QloadChanUtil / QloadChanUtilCcaNavTx
    // 限制上限 255
}
```

**内部调用**：`UpdateBeaconHandler(...)` — L829（当 OCE 启用且信道利用率变化时）

**条件编译分支**：
- L805-813：`OCE_SUPPORT` — OCE 信道利用率变化检测
- L827-830：`OCE_SUPPORT` — OCE 所需 Beacon 更新

#### 子链 #12f：告警检测与触发 — L834-879

**调用处代码摘要**：
```c
if (FlgIsBusyOverThreshold == TRUE) {
    pQloadCtrl->QloadAlarmBusyNum++;
    if (pQloadCtrl->QloadAlarmBusyNum >= pQloadCtrl->QloadAlarmBusyNumThreshold) {
        FlgIsAlarmNeeded = TRUE;
        pQloadCtrl->QloadAlarmDuration++;
    }
} else
    pQloadCtrl->QloadAlarmBusyNum = 0;  // 未超阈值时清零计数
```

**触发告警条件**：
1. 信道忙时间 ≥ `QloadBusyTimeThreshold`
2. 连续超过阈值的次数 ≥ `QloadAlarmBusyNumThreshold`
3. `FlgQloadAlarmIsSuspended == FALSE`
4. `QloadAlarmBusyTimeThreshold > 0`

**冷却机制**：
- `QloadAlarmDuration >= QBSS_LOAD_ALARM_DURATION(100)` 时允许重新触发

**条件编译分支**：`QLOAD_FUNC_BUSY_TIME_ALARM`（恒真）

---

### 调用链 #13：`QBSS_LoadAlarm`（L114-230）— 告警处理

**入口**：`ap_qload.c:114` → `static VOID QBSS_LoadAlarm(RTMP_ADAPTER *pAd)`

**调用者**：`ap_qload.c:873` — QBSS_LoadUpdate 内部（条件：`FlgIsAlarmNeeded == TRUE`）

**返回值处理**：static void

**内部调用链**：

#### 子链 #13a：`QBSS_LoadAlarmSuspend(pAd)` — L128

**返回值处理**：void（见调用链 #4）

#### 子链 #13b：`hc_is_sw_sta_enable(pAd)` — L131

```
ap_qload.c:131 → hw_ctrl/hdev_ctrl.c:（shim）
```

**调用处代码摘要**：
```c
#ifdef SW_CONNECT_SUPPORT
skip_kick = hc_is_sw_sta_enable(pAd) ? TRUE : FALSE;
#endif
```

**返回值处理**：BOOLEAN，**已使用**赋值给 `skip_kick`

**条件编译分支**：`SW_CONNECT_SUPPORT`

#### 子链 #13c：STA 遍历与断连循环 — L137-211

遍历 `pAd->MacTab` 中所有 STA，对每个关联的客户端检查是否需要断连。

**子调用**：
1. `entry_get(pAd, StaId)` — L153（获取 MAC 表条目）
2. `IS_ENTRY_CLIENT(pEntry)` — L156（宏，判断是否为客户端）
3. `hc_is_sw_wcid(pAd, StaId)` — L163（条件: `SW_CONNECT_SUPPORT`）
4. `RTMPSendWirelessEvent(pAd, IW_AGEOUT_EVENT_FLAG, pEntry->Addr, 0, 0)` — L172
5. `MlmeAllocateMemory(pAd, &pOutBuffer)` — L180

   **返回值处理**：**已检查** — `if (NStatus != NDIS_STATUS_SUCCESS)` 时打印日志并 `continue`

   **异常路径**：内存分配失败 → 打印日志 → `continue`（跳过当前 STA 的断连，继续处理下一个）

6. `MgtMacHeaderInit(pAd, &DeAuthHdr, ...)` — L191
7. `MakeOutgoingFrame(pOutBuffer, &FrameLen, ...)` — L195（宏）
8. `MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL)` — L199

   **返回值处理**：**未检查** — 返回 `NDIS_STATUS`，但被完全丢弃

   **异常路径**：管理帧发送失败 → 静默继续（不检查返回值，但 `MlmeFreeMemory` 仍会执行）

9. `MlmeFreeMemory(pOutBuffer)` — L200
10. `wapp_handle_sta_disassoc(pAd, pEntry->wcid, REASON_DEAUTH_STA_LEAVING)` — L207（条件: `MAP_R2`）
11. `mac_entry_delete(pAd, pEntry, TRUE)` — L209

    **返回值处理**：需要确认返回类型（可能是 INT），未检查

12. `wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE)` — L215

    **返回值处理**：未检查（可能需要确认返回类型）

13. `QBSS_LoadAlarmResume(pAd)` — L218（见调用链 #4）
14. `RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, (VOID *)&i, sizeof(UCHAR))` — L227

    **返回值处理**：**未检查** — 内部命令入队可能失败

    **异常路径**：命令队列满或系统忙，静默丢弃，无日志

#### 异常路径汇总（QBSS_LoadAlarm）

| 行号 | 异常场景 | 处理方式 | 有日志？ |
|---|---|---|---|
| L180-188 | `MlmeAllocateMemory` 失败 | `continue` 跳过该 STA | [正确] 有日志 |
| L199 | `MiniportMMRequest` 发送失败 | 静默忽略 | [错误] 无日志 |
| L209 | `mac_entry_delete` 可能失败 | 返回值未检查 | [错误] 无日志 |
| L227 | `RTEnqueueInternalCmd` 入队失败 | 静默忽略 | [错误] 无日志 |
| L215 | `wlan_operate_set_ht_bw` 失败 | 返回值未检查 | [错误] 无日志 |

**条件编译分支**：主函数在 `QLOAD_FUNC_BUSY_TIME_ALARM`（恒真）内

---

## 工作记录 #4（第 882-1055 行）

覆盖范围：`QBSS_LoadStatusClear`、`Show_QoSLoad_Proc`、`Set_QloadClr_Proc`、`Set_QloadAlarmTimeThreshold_Proc`、`Set_QloadAlarmNumThreshold_Proc`

---

### 调用链 #14：`QBSS_LoadStatusClear`（L898-916）

**入口**：`ap_qload.c:898` → `VOID QBSS_LoadStatusClear(struct wifi_dev *wdev)`

**调用者**：
- `ap_qload.c:993` — Set_QloadClr_Proc 内部（遍历 `wdev_list` 逐个调用）

**调用处代码摘要**：
```c
QBSS_LoadStatusClear(wdev);
```

**返回值处理**：void

**内部调用**：
- `hc_get_qload_by_wdev(wdev)` — L900

  **返回值处理**：**已检查** — `if (pQloadCtrl) { ... }`

  **异常路径**：`hc_get_qload_by_wdev` 返回 NULL → 跳过清除，无日志

- `NdisZeroMemory(...)` — L905-906（宏）

**条件编译分支**：
- L903-907：`QLOAD_FUNC_BUSY_TIME_STATS`（恒真）
- L908-914：`QLOAD_FUNC_BUSY_TIME_ALARM`（恒真）

---

### 调用链 #15：`Show_QoSLoad_Proc`（L934-967）

**入口**：`ap_qload.c:934` → `INT Show_QoSLoad_Proc(RTMP_ADAPTER *pAd, RTMP_STRING *arg)`

**调用者**：
1. `ap/ap_cfg.c:2752` — 静态 iwpriv 命令表 `{"qload", Show_QoSLoad_Proc}`
2. `common/mlme.c:2501` — 诊断输出路径

**调用处代码摘要**：
```c
// ap_cfg.c:2752 — iwpriv 静态命令表注册
{"qload", Show_QoSLoad_Proc},
```

**返回值处理**：自身返回 `INT`（固定返回 `TRUE`），调用者使用返回值判断命令执行状态

**内部调用**：
- `HcGetQloadCtrl(pAd)` — L939

  **返回值处理**：未检查解引用

**条件编译分支**：
- L936-964：`QLOAD_FUNC_BUSY_TIME_STATS`（恒真）— 打印忙时分桶统计
- L963：当宏未定义时打印一行说明文字

---

### 调用链 #16：`Set_QloadClr_Proc`（L985-997）

**入口**：`ap_qload.c:985` → `INT Set_QloadClr_Proc(RTMP_ADAPTER *pAd, RTMP_STRING *arg)`

**调用者**：`ap/ap_cfg.c:1680` — 静态 iwpriv 命令表

**调用处代码摘要**：
```c
{"qloadclr", Set_QloadClr_Proc},
```

**返回值处理**：自身返回 `INT`（固定返回 `TRUE`）

**内部调用**：
```c
for (i = 0; i < WDEV_NUM_MAX; i++) {
    wdev = pAd->wdev_list[i];
    if (wdev != NULL) {
        QBSS_LoadStatusClear(wdev);
    }
}
```

**异常路径**：
- `wdev == NULL`：跳过（有 NULL 检查，正确）
- `QBSS_LoadStatusClear`：void 函数

**并发风险**：遍历 `wdev_list` 无锁保护。若在 ioctl 路径（iwpriv）中执行的同时有其他线程修改 `wdev_list`，可能导致越界或空指针。但 `wdev_list` 通常在初始化时一次性填入，运行态不修改，风险较低。

---

### 调用链 #17：`Set_QloadAlarmTimeThreshold_Proc`（L1015-1025）

**入口**：`ap_qload.c:1015` → `INT Set_QloadAlarmTimeThreshold_Proc(RTMP_ADAPTER *pAd, RTMP_STRING *Arg)`

**调用者**：`ap/ap_cfg.c:1681` — 静态 iwpriv 命令表

**调用处代码摘要**：
```c
{"qloadalarmtimethres", Set_QloadAlarmTimeThreshold_Proc},
```

**内部调用**：
- `HcGetQloadCtrl(pAd)` — L1018（未检查）
- `os_str_tol(Arg, 0, 10)` — L1020

  **返回值处理**：返回 `long`，直接截断到 `UCHAR`。**不校验用户输入范围**。

- `QBSS_LoadAlarmReset(pAd)` — L1021（void）

**条件编译分支**：`QLOAD_FUNC_BUSY_TIME_ALARM`（恒真）

**异常路径**：
- 宏未定义时：函数体为空，直接 `return TRUE;`。用户执行 `iwpriv` 命令返回成功，但实际无任何效果。

---

### 调用链 #18：`Set_QloadAlarmNumThreshold_Proc`（L1043-1051）

**入口**：`ap_qload.c:1043` → `INT Set_QloadAlarmNumThreshold_Proc(RTMP_ADAPTER *pAd, RTMP_STRING *Arg)`

**调用者**：`ap/ap_cfg.c:1682` — 静态 iwpriv 命令表

**调用处代码摘要**：
```c
{"qloadalarmnumthres", Set_QloadAlarmNumThreshold_Proc},
```

**内部调用**：
- `HcGetQloadCtrl(pAd)` — L1046（未检查）
- `os_str_tol(Arg, 0, 10)` — L1048

  **返回值处理**：同上，不校验输入范围

**条件编译分支**：`QLOAD_FUNC_BUSY_TIME_ALARM`（恒真）

**异常路径**：同上 — 宏未定义时命令成功但无效果

---

## 报告末尾汇总

### 1. 调用链总条数

**18 条调用链**（含子链共 36 条）

### 2. 涉及文件清单（含行号范围）

| 文件 | 行号范围 | 说明 |
|---|---|---|
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c` | 1-1055 | **本文件** |
| `package/mtk/drivers/mt_hwifi/src/mt_wifi/ap/ap_qload.c` | 1-1055 | 同名副本（内容相同） |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap.c` | 546 | QBSS_LoadInit 调用处 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_cfg.c` | 610, 613, 615, 1680-1682, 2752, 11995 | iwpriv 命令表注册 + 间接调用 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_autoChSel.c` | 733, 775 | QBSS_LoadIsBusyTimeAccepted 调用处 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/bcn.c` | 1271, 1507 | MakeQBSSLoadIe + QBSS_LoadIsAlarmIssued 调用处 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/mlme.c` | 2469, 2501 | update_ap_qload_to_bcn + Show_QoSLoad_Proc 调用处 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_cmd.c` | 541 | QBSS_LoadAlarmResume 调用处 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/fsm/ap_mgmt_sync.c` | 754, 960, 969 | QBSS_LoadElementAppend 调用处 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hw_ctrl.c` | 1033 | QBSS_LoadUpdate 调用处 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hdev_ctrl.c` | 424-438, 1234-1281 | HcGetQloadCtrl/HcGetQloadCtrlByRf/hc_get_qload_by_wdev/hc_radio_query_by_wdev 实现 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/cmm_asic.c` | 500-511 | AsicSetChBusyStat 实现 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/wapp/wapp.c` | 2651 | QBSS_LoadUpdate 调用处 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/hs_r2/hotspot.c` | 1137, 1145 | hotspot_update_ap_qload_to_bcn + QBSS_LoadUpdate 调用处 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/cfg80211/cfg80211_vndr_ap.c` | 61 | QBSS_LoadAlarmReset 调用处 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h` | 5426-5482 | `_QLOAD_CTRL` 结构体定义 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp_comm.h` | 59 | `AP_QLOAD_SUPPORT` 定义 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/ap/ap.h` | 446-459 | 函数声明 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/hdev_ctrl.h` | 33, 195-197, 212 | hc_* 函数声明 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/hw_ctrl/cmm_asic.h` | 183 | AsicSetChBusyStat 声明 |

### 3. 有条件声明无定义的函数名

**未发现此类情况**。所有调用的外部函数均可追踪到实现（开源 shim 层或闭源 ko 边界）。

### 4. 条件编译宏出现位置汇总

| 宏 | 行号 | 恒真？ |
|---|---|---|
| `AP_QLOAD_SUPPORT` | L31, L1054 | [正确] 无条件定义于 `rtmp_comm.h:59` |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | L80, L94, L313, L344, L373, L398, L451, L482, L655, L699, L749, L782, L834, L908, L1017, L1045 | [正确] 无条件定义于 `rtmp.h:5453` |
| `QLOAD_FUNC_BUSY_TIME_STATS` | L307, L738, L771, L903, L936 | [正确] 无条件定义于 `rtmp.h:5449` |
| `DOT11_N_SUPPORT` | L119, L134, L712 | 需确认 |
| `DOT11N_DRAFT3` | L120, L135 | 需确认 |
| `SW_CONNECT_SUPPORT` | L130, L162 | 需确认 |
| `CONFIG_HOTSPOT_R2` | L509, L520 | 需确认 |
| `MAP_R2` | L205 | 需确认 |
| `OCE_SUPPORT` | L659, L666, L805, L827 | 需确认 |
| `ACS_CTCC_SUPPORT` | L666, L727 | 需确认 |
| `OFFCHANNEL_SCAN_FEATURE` | L721 | 需确认 |
| `DOT11K_RRM_SUPPORT` | L286 | 需确认 |

### 5. 所有函数指针注册和调用位置

| 函数指针 | 调用位置 | 注册点是否在开放源码中找到 |
|---|---|---|
| `arch_ops->archSetChBusyStat` | `hw_ctrl/cmm_asic.c:505`（AsicSetChBusyStat 内部） | [错误] **未找到** — 闭源 prebuilt `.o` |
| `hdev_ops->radio_info` | `hw_ctrl/hdev_ctrl.c:432`（hc_radio_query_by_wdev 内部） | [错误] **未找到** — 闭源芯片驱动注册 |

本文件（`ap_qload.c`）内部**无直接函数指针变量或 ops 表**。所有 proc 函数通过 `ap_cfg.c` 的**静态 iwpriv 命令表**注册。

### 6. 所有返回值没被检查的地方

| 行号 | 函数 | 返回值类型 | 说明 |
|---|---|---|---|
| **L199** | `MiniportMMRequest(...)` | `NDIS_STATUS` | 管理帧发送失败静默忽略 |
| **L209** | `mac_entry_delete(pAd, pEntry, TRUE)` | 需确认（可能 void/INT） | 未检查 |
| **L215** | `wlan_operate_set_ht_bw(...)` | 需确认 | 未检查 |
| **L227** | `RTEnqueueInternalCmd(...)` | 需确认（可能 INT） | 命令入队失败静默忽略 |
| **L301** | `AsicSetChBusyStat(pAd, flag)` | `INT` | [警告] 硬件使能失败完全无感知 |
| L345 | `HcGetQloadCtrl(pAd)` | `QLOAD_CTRL*` | 返回值解引用（永不返回 NULL，安全） |
| L374 | `HcGetQloadCtrl(pAd)` | `QLOAD_CTRL*` | 同上 |
| L399 | `HcGetQloadCtrl(pAd)` | `QLOAD_CTRL*` | 同上 |
| L423 | `HcGetQloadCtrl(pAd)` | `QLOAD_CTRL*` | 同上 |
| L452 | `HcGetQloadCtrl(pAd)` | `QLOAD_CTRL*` | 同上 |
| L483 | `HcGetQloadCtrl(pAd)` | `QLOAD_CTRL*` | 同上 |
| L528 | `HcGetQloadCtrl(pAd)` | `QLOAD_CTRL*` | 同上（CONFIG_HOTSPOT_R2） |
| L603 | `HcGetQloadCtrl(pAd)` | `QLOAD_CTRL*` | 同上 |
| L939 | `HcGetQloadCtrl(pAd)` | `QLOAD_CTRL*` | 同上 |
| L1018 | `HcGetQloadCtrl(pAd)` | `QLOAD_CTRL*` | 同上 |
| L1046 | `HcGetQloadCtrl(pAd)` | `QLOAD_CTRL*` | 同上 |

> 注：`HcGetQloadCtrl` 的返回值未检查是**设计上安全的**（嵌入结构体地址，永不返回 NULL），但若 `pAd->hdev_ctrl` 未初始化则全部崩溃。L662 处的防御性检查（`if (!pQloadCtrl) return;`）与其他调用点不一致。

### 7. 所有错误被静默消耗的地方

| 行号 | 上下文 | 错误场景 | 有日志？ |
|---|---|---|---|
| **L199** | QBSS_LoadAlarm | `MiniportMMRequest` 发送失败 | [错误] |
| **L227** | QBSS_LoadAlarm | `RTEnqueueInternalCmd` 入队失败 | [错误] |
| **L291** | QBSS_LoadInit | `HcGetQloadCtrlByRf` 返回 NULL | [错误]（`continue` 跳过） |
| **L301** | QBSS_LoadInit | `AsicSetChBusyStat` 硬件设置失败 | [错误] |
| **L508** | MakeQBSSLoadIe | `hc_get_qload_by_wdev` 返回 NULL | [错误]（短路跳过 IE 添加） |
| **L683** | QBSS_LoadUpdate | `pQloadCtrl == NULL` | [错误]（对比 L678-679 有日志） |
| **L687-689** | QBSS_LoadUpdate | `FlgQloadEnable == 0` 或 `FlgQloadAlarmIsSuspended` | [错误] |
| **L902** | QBSS_LoadStatusClear | `hc_get_qload_by_wdev` 返回 NULL | [错误] |

### 8. 涉及的其他模块名称

| 模块 | 说明 |
|---|---|
| **MLME** (`common/mlme.c`) | 定时调用 update_ap_qload_to_bcn 和 Show_QoSLoad_Proc |
| **Beacon** (`common/bcn.c`) | Beacon 构建流程中调用 MakeQBSSLoadIe + QBSS_LoadIsAlarmIssued |
| **Hardware Control** (`hw_ctrl/`) | hdev_ctrl.c + cmm_asic.c — 提供核心 hc_* / Asic* 函数 |
| **AP Config** (`ap/ap_cfg.c`) | iwpriv 命令表注册 |
| **AP AutoChSel** (`ap/ap_autoChSel.c`) | 调用 QBSS_LoadIsBusyTimeAccepted |
| **WAPP** (`feature/wapp/wapp.c`) | 调用 QBSS_LoadUpdate |
| **Hotspot R2** (`feature/hs_r2/hotspot.c`) | 调用 QBSS_LoadUpdate |
| **cfg80211** (`os/linux/cfg80211/`) | 调用 QBSS_LoadAlarmReset + HcGetQloadCtrl |
| **OCE** (`feature/oce/oce.c`) | 间接调用 HcGetQloadCtrl |
| **AP Management Sync** (`common/fsm/ap_mgmt_sync.c`) | 调用 QBSS_LoadElementAppend |
| **ASIC** (闭源 HAL) | arch_ops 函数指针注册 + hdev_ops 函数指针注册 |

### 9. 同类异常处理方式对比表

| 函数 | 位置 | 异常场景 | 处理方式 | 有日志？ | 一致？ |
|---|---|---|---|---|---|
| **QBSS_LoadUpdate** | L678-679 | `wdev == NULL` | `return` + **DBG_LVL_ERROR 日志** | [正确] | — |
| **QBSS_LoadUpdate** | L683-684 | `pQloadCtrl == NULL` | `return` **无日志** | [错误] | [错误] 不一致 |
| **QBSS_LoadUpdate** | L687-689 | `FlgQloadEnable == 0` | `return` **无日志** | [错误] | 可视为正常状态跳过 |
| **QBSS_LoadAlarm** | L180-188 | `MlmeAllocateMemory` 失败 | `continue` + 打印日志 | [正确] | — |
| **QBSS_LoadAlarm** | L199 | `MiniportMMRequest` 失败 | 静默忽略 | [错误] | [错误] 不一致（同函数内，同类外部调用返回值未检查） |
| **QBSS_LoadAlarm** | L227 | `RTEnqueueInternalCmd` 失败 | 静默忽略 | [错误] | [错误] 不一致 |
| **QBSS_LoadInit** | L291-292 | `HcGetQloadCtrlByRf` NULL | `continue` **无日志** | [错误] | 可接受（不是错误状态） |
| **QBSS_LoadInit** | L301 | `AsicSetChBusyStat` 失败 | 静默忽略 **无日志** | [错误] | [警告] 硬件操作失败应记录日志 |

**高优先级异常**：`QBSS_LoadUpdate` 中 `pQloadCtrl == NULL` 无日志（L683）与 `wdev == NULL` 有日志（L678）的不一致。若排查中看到"wdev is NULL"日志但未看到 pQloadCtrl 相关的日志，可能误以为 pQloadCtrl 从未出现 NULL，实际上两者都可能 NULL，只是后者无日志。

### 10. 调用者并发分析

#### `QBSS_LoadUpdate` — 4 个调用者

| 调用者 | 文件 | 上下文 | 可能并发？ | 有锁保护？ |
|---|---|---|---|---|
| `update_ap_qload_to_bcn` → `common/mlme.c:2469` | `ap_qload.c:606` | **定时器上下文**（MlmePeriodicExec） | 与自身：否（同一定时器串行） | [错误] `QLOAD_CTRL` 无显式锁 |
| `hw_ctrl/hw_ctrl.c:1033` | hw_ctrl 模块 | **内核线程/回调** | 与 mlme 定时器：**可能**（不同执行路径） | [错误] |
| `wapp/wapp.c:2651` | WAPP 模块 | **WAPP 周期处理** | 与 mlme/hw_ctrl：**可能**（不同模块） | [错误] |
| `hotspot.c:1145` | Hotspot R2 模块 | **Hotspot 周期更新** | 与 mlme/hw_ctrl/wapp：**可能** | [错误] |

**并发风险分析**：
- 所有调用者都在 `#ifdef AP_QLOAD_SUPPORT` 内，且都通过 `HcGetQloadCtrl` 获取同一个 `QLOAD_CTRL` 指针（单实例）。
- `QLOAD_CTRL` 中的字段如 `QloadChanUtilTotal`、`QloadChanUtilBeaconCnt`、`QloadAlarmBusyNum` 等被多个调用者同时读写。
- 如果 mlme 定时器与 wapp/hotspot/hw_ctrl 在不同的 CPU 上同时执行，`QLOAD_CTRL` 的字段没有原子操作或锁保护，可能导致：
  - 信道利用率计算错误（`QloadChanUtilTotal += BusyTime` 非原子）
  - 告警计数重复或丢失（`QloadAlarmBusyNum++` 非原子）
  - Beacon 更新触发条件误判

> **注意**：从调用链看，`update_ap_qload_to_bcn`、`wapp.c`、`hotspot.c` 可能最终都从 `MlmePeriodicExec` 或相关定时器链触发，因此**实际运行时可能串行**。但 `hw_ctrl.c:1033` 的来源不在此链中，存在独立的并发路径。需要实际验证这些调用者的调度上下文才能确定。

#### `QBSS_LoadAlarmReset` — 4 个调用者

| 调用者 | 上下文 | 可能并发？ |
|---|---|---|
| `QBSS_LoadInit` (L318) | AP 初始化 | 与 proc 函数：否（初始化阶段无用户交互） |
| `Set_QloadAlarmTimeThreshold_Proc` (L1021) | **进程上下文**（iwpriv） | 与其他 proc 函数：[正确] 可能（用户同时执行多个 iwpriv） |
| `cfg80211_vndr_ap.c:61` | cfg80211 回调 | 与 proc 函数：[正确] 可能 |
| `ap_cfg.c:11995` | AP 配置路径 | 与 proc 函数：[正确] 可能 |

#### `QBSS_LoadIsBusyTimeAccepted` — 2 个调用者（均在 `ap_autoChSel.c`）

| 调用者 | 上下文 | 可能并发？ |
|---|---|---|
| `ap_autoChSel.c:733` | ACS 扫描/选择 | 与 `ap_autoChSel.c:775`：否（同一函数内顺序执行） |
| `ap_autoChSel.c:775` | ACS 扫描/选择 | 与 MLME 定时器：[正确] 可能（不同调度上下文） |

#### `Show_QoSLoad_Proc` / `Set_` 系列 proc 函数

这些函数通过 iwpriv 命令表注册，在**进程上下文（用户态 ioctl）** 执行。与定时器上下文（MlmePeriodicExec）**可以并发执行**，且 `QLOAD_CTRL` 无锁保护。

---

## 有源码汇总

```
┌─────────────────────────────────────────────────────────┐
│                    开放源码（本仓库）                      │
│                                                         │
│  ap_qload.c  ──→  hdev_ctrl.c  ──→  cmm_asic.c          │
│                     (开源 shim)      (开源 shim)          │
│                         │                │               │
│                         ▼                ▼               │
│              hdev_ops->radio_info   arch_ops->archSetChBusyStat
│                    (函数指针)            (函数指针)         │
└─────────────────────────┬─────────────────────────────────┘
                          │ 有源码
                          ▼
┌─────────────────────────────────────────────────────────┐
│              闭源 HAL / 芯片驱动层                        │
│              (prebuilt .ko / .o)                        │
│                                                         │
│  ● mt7992 芯片驱动（寄存器操作）                           │
│  ● MCU 固件接口                                        │
│  ● arch_ops / hdev_ops 函数指针表注册                    │
└─────────────────────────────────────────────────────────┘
```

---

## 关键风险汇总（按优先级排序）

1. **[高] `AsicSetChBusyStat` 返回值未检查（L301）**：硬件信道忙统计使能失败完全无感知，导致后续所有 qload 数据无效但无回退机制。

2. **[高] 同类异常处理不一致（L678 vs L683）**：`QBSS_LoadUpdate` 中 `wdev == NULL` 有日志，`pQloadCtrl == NULL` 无日志。排查者看到"wdev is NULL"日志可能误以为 pQloadCtrl 从未出问题。

3. **[中] `QBSS_LoadUpdate` 多个调用者可并发写入 `QLOAD_CTRL` 无锁保护**：4 个调用者分布在 mlme、hw_ctrl、wapp、hotspot 四个模块，可能在不同上下文中同时执行。

4. **[中] `QBSS_LoadIsAlarmIssued` 有副作用（读后清零）**：若 bcn.c 在单次 Beacon 构建中多次调用此函数（或异常路径导致重入），后续调用会丢失告警标志。

5. **[中] proc 函数与定时器并发无锁**：`Show_QoSLoad_Proc` 读取统计数组的同时 `QBSS_LoadUpdate` 可能在写入，导致读取到不一致的统计值。

6. **[低] `MiniportMMRequest` 返回值未检查（L199）**：断连帧发送失败静默忽略，STA 可能未被及时断连。

7. **[低] `RTEnqueueInternalCmd` 返回值未检查（L227）**：信道切换命令入队失败静默忽略，忙信道环境不会切换信道。

8. **[低] `os_str_tol` 输入不校验（L1020, L1048）**：用户通过 iwpriv 设置任意数值直接截断到 UCHAR，可能设置意外值。
