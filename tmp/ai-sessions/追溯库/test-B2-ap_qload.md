# 追溯报告：`ap_qload.c` 全链路分析

> 生成时间：2026-07-12
> 文件路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`（1055行）
> 守卫宏顶层：`#ifdef AP_QLOAD_SUPPORT`（L31）– 当前编译状态：**条件打开（AP侧启用）**

---

## 一、条件编译分支汇总

| 守卫宏 | 行号范围 | 当前编译状态 |
|---|---|---|
| `AP_QLOAD_SUPPORT` | L31–L1054 | **ON** – 整文件外包裹 |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | L80–L87, L94–L260, L313–L319, L344–L352, L373–L377, L398–L402, L451–L459, L482–L492, L655–L657, L699–L706, L749–L758, L782–L792, L834–L879, L908–L914, L1017–L1023, L1045–L1049 | **ON** – 在 `rtmp.h:5453` 无条件 `#define QLOAD_FUNC_BUSY_TIME_ALARM` |
| `QLOAD_FUNC_BUSY_TIME_STATS` | L307–L311, L738–L748, L771–L781, L903–L907, L936–L964 | **ON** – 在 `rtmp.h:5449` 无条件 `#define QLOAD_FUNC_BUSY_TIME_STATS` |
| `DOT11_N_SUPPORT` | L119–L126, L134–L221, L712–L763 | 依赖内核配置 |
| `DOT11N_DRAFT3` | L120–L125, L135–L220 | 依赖内核配置 |
| `SW_CONNECT_SUPPORT` | L130–L132, L162–L165 | 依赖内核配置 |
| `MAP_R2` | L205–L208 | 依赖内核配置 |
| `CONFIG_HOTSPOT_R2` | L509–L514, L520–L551 | 依赖内核配置 |
| `OCE_SUPPORT` | L659–L661, L666–L669, L805–L813, L828–L830 | 依赖内核配置 |
| `ACS_CTCC_SUPPORT` | L666–L669, L727–L730 | 依赖内核配置 |
| `OFFCHANNEL_SCAN_FEATURE` | L721–L724 | 依赖内核配置 |
| `DOT11K_RRM_SUPPORT` | L286–L288 | 依赖内核配置 |

---

## 二、数据结构：`QLOAD_CTRL`（`include/rtmp.h:5426-5482`）

```c
typedef struct _QLOAD_CTRL {
    UINT8 FlgQloadEnable;                     // L5427
    ULONG QloadUpTimeLast;                    // L5428
    UINT8 QloadChanUtil;                      // L5429
    UINT8 QloadChanUtilCcaNavTx;              // L5430
    UINT32 QloadChanUtilTotal;                // L5431
    UINT32 QloadChanUtilTotalCcaNavTx;        // L5432
    UINT8 QloadChanUtilBeaconCnt;             // L5433
    UINT8 QloadChanUtilBeaconInt;             // L5434
    UINT32 QloadLatestChannelBusyTimePri;     // L5435
    UINT32 QloadLatestChannelBusyTimeSec;     // L5436
    // === if QLOAD_FUNC_BUSY_TIME_STATS ===
    UINT32 QloadBusyCountPri[20];             // L5458
    UINT32 QloadBusyCountSec[20];             // L5459
    // === if QLOAD_FUNC_BUSY_TIME_ALARM ===
    BOOLEAN FlgQloadAlarmIsSuspended;         // L5465
    UINT8  QloadAlarmBusyTimeThreshold;       // L5467
    UINT8  QloadAlarmBusyNumThreshold;        // L5468
    UINT8  QloadAlarmBusyNum;                 // L5469
    UINT8  QloadAlarmDuration;                // L5470
    UINT32 QloadAlarmNumber;                  // L5472
    BOOLEAN FlgQloadAlarm;                    // L5473
    UINT32 QloadTimePeriodLast;               // L5476
    UINT32 QloadBusyTimeThreshold;            // L5477
} QLOAD_CTRL;
```

**关键观察**：结构体同时嵌入了统计和告警字段，两部分通过不同的条件编译宏控制；`QLOAD_BUSY_INTERVALS` 固定为 20（`rtmp.h:5456`）。

---

## 三、每条调用链的完整追溯

### 调用链 1：`QBSS_LoadInit` → 外部函数

**入口**：`ap_qload.c:278` `VOID QBSS_LoadInit(RTMP_ADAPTER *pAd)`
**调用者**：`ap/ap.c:546` `QBSS_LoadInit(pAd);`（AP初始化阶段）
**边界类型**：非静态函数，通过 `include/ap/ap.h:446` 暴露给调用方

```
QBSS_LoadInit(L278)
  ├→ HcGetQloadCtrlByRf(L290) → hdev_ctrl.c:1239
  │    返回 &PhyCtrl.QloadCtrl；若 rf_band_cap 不匹配返回 0
  ├→ AsicSetChBusyStat(L301) → cmm_asic.h:183 → cmm_asic.c:500
  │    → arch_ops->archSetChBusyStat（函数指针，定义于 cmm_asic.h:524）
  │    返回值未检查（L301）[错误]
  ├→ NdisZeroMemory(L309, L310) → memset 宏
  └→ QBSS_LoadAlarmReset(L318) → 同文件 L341（见调用链 2）
```

- **关键变量**：`IdBss` 循环变量，上限 `pAd->ApCfg.BssidNum` 与 `MAX_BEACON_NUM` 中的较小者（L284）
- **外部边界**：`archSetChBusyStat` 是函数指针——实现者由具体芯片架构提供（闭源/其它编译单元）
- **返回值处理**：`HcGetQloadCtrlByRf` 返回空指针时直接 `continue`（L291–L292），静默跳过该 BSS
- **异常路径**：`AsicSetChBusyStat(L301)` 返回值未检查

---

### 调用链 2：`QBSS_LoadAlarmReset` → 内部函数

**入口**：`ap_qload.c:341` `VOID QBSS_LoadAlarmReset(RTMP_ADAPTER *pAd)`
**调用者**：
- 本文件 `QBSS_LoadInit` L318
- 本文件 `Set_QloadAlarmTimeThreshold_Proc` L1021
- `cfg80211_vndr_ap.c:61`（beacon period 变更时）
- `include/ap/ap.h:447` 暴露

```
QBSS_LoadAlarmReset(L341)
  └→ HcGetQloadCtrl(L345) → hdev_ctrl.c:1274（始终返回非空指针）
  └→ QBSS_LoadAlarmBusyTimeThresholdReset(L351) → 同文件 L249
        计算：pQloadCtrl->QloadBusyTimeThreshold = TimePeriod * threshold / 100;
        然后左移 10 位（ms → us 换算）（L258）
```

- **守卫宏**：主体在 `QLOAD_FUNC_BUSY_TIME_ALARM` 内（L344–L352），若不定义则函数体为空
- **锁**：无锁操作
- **异常路径**：无返回值；`HcGetQloadCtrl` 在 `QLOAD_FUNC_BUSY_TIME_ALARM` **已定义时**为无条件成功（`hdev_ctrl.c:1274` 直接取地址），无空指针风险
- **外部边界**：当 `QLOAD_FUNC_BUSY_TIME_ALARM` 未定义时，调用方效果为零

---

### 调用链 3：`QBSS_LoadAlarmResume` / `QBSS_LoadAlarmSuspend`

**入口**：`ap_qload.c:370` / `ap_qload.c:395`（均为 `static VOID`）
**调用者**：
- `QBSS_LoadAlarmSuspend` 被 `QBSS_LoadAlarm` L128 调用
- `QBSS_LoadAlarmResume` 被 `QBSS_LoadAlarm` L218 调用

```
QBSS_LoadAlarmSuspend(L395) → pQloadCtrl->FlgQloadAlarmIsSuspended = TRUE (L401)
QBSS_LoadAlarmResume(L370)  → pQloadCtrl->FlgQloadAlarmIsSuspended = FALSE (L376)
```

- **守卫宏**：均在 `QLOAD_FUNC_BUSY_TIME_ALARM` 内，不定义时空操作
- **边界**：在 static void 内消化

---

### 调用链 4：`QBSS_LoadAlarm`（主动告警处理）

**入口**：`ap_qload.c:114` `static VOID QBSS_LoadAlarm(RTMP_ADAPTER *pAd)`
**调用者**：本文件 `QBSS_LoadUpdate` L873

**调用链**：
```
QBSS_LoadAlarm(L114)
  ├→ HcGetQloadCtrl(L117)
  ├→ QBSS_LoadAlarmSuspend(L128)
  ├→ hc_is_sw_sta_enable(L131) [SW_CONNECT_SUPPORT]
  ├→ wlan_operate_get_ext_cha(L139) → be_export.h:287
  ├→ wlan_operate_get_ht_bw(L140) → be_export.h:284
  ├→ wlan_config_get_ch_band(L144) → be_export.h:289
  ├→ 循环 for (StaId = 0; VALID_UCAST_ENTRY_WCID(pAd, StaId); StaId++) (L152)
  │   ├→ entry_get(L153)
  │   ├→ IS_ENTRY_CLIENT(L156)
  │   ├→ hc_is_sw_wcid(L163) [SW_CONNECT_SUPPORT]
  │   ├→ RTMPSendWirelessEvent(L172) → rtmp_def.h:2581 宏
  │   ├→ MlmeAllocateMemory(L180) → os_alloc_mem 宏
  │   │    返回值检查：NStatus != NDIS_STATUS_SUCCESS 则 continue (L182-L187)
  │   ├→ MgtMacHeaderInit(L191)
  │   ├→ MakeOutgoingFrame(L195)
  │   ├→ MiniportMMRequest(L199) → rtmp.h:8966
  │   │    返回值：NDIS_STATUS —— **从未检查** [错误]
  │   ├→ MlmeFreeMemory(L200)
  │   ├→ wapp_handle_sta_disassoc(L207) [MAP_R2]
  │   └→ mac_entry_delete(L209)
  ├→ wlan_operate_set_ht_bw(L215) → be_export.h:325
  ├→ QBSS_LoadAlarmResume(L218)
  └→ RTEnqueueInternalCmd(L227, CMDTHREAD_CHAN_RESCAN) → rtmp.h:12337
```

- **关键循环上限**：`VALID_UCAST_ENTRY_WCID` 宏判断（L152）
- **锁**：`NdisReleaseSpinLock` 被注释掉（L186）
- **返回值未检查**：
  - `MiniportMMRequest` L199：帧发出但未检查是否成功 [错误]
  - `RTEnqueueInternalCmd` L227：未检查入队是否成功 [错误]
- **内存分配失败路径**：`MlmeAllocateMemory` 失败则 `continue`（L182–L188），释放已在前面分配的 `pOutBuffer` 之前跳过了后续逻辑——正确
- **外部边界**：
  - `MiniportMMRequest` → 发包给内核网络栈
  - `mac_entry_delete` → 操作 MAC 表
  - `RTEnqueueInternalCmd` → 内核命令队列
  - `archSetChBusyStat` → 芯片寄存器写入
  - `RTMPSendWirelessEvent` → 用户空间无线事件

---

### 调用链 5：`QBSS_LoadBusyTimeGet`

**入口**：`ap_qload.c:420` `UINT32 QBSS_LoadBusyTimeGet(RTMP_ADAPTER *pAd)`
**声明**：`include/ap/ap.h:449`
**调用者**：仅在头文件中声明，**本文件内部无调用者，外部也未 grep 到调用**——目前是无用函数 ❓

```
QBSS_LoadBusyTimeGet(L420)
  └→ HcGetQloadCtrl(L423)
```

- **返回值**：当 `QloadChanUtilBeaconCnt == 0` 时返回 `QloadChanUtilTotal`（当前累加值）；否则返回平均值
- **异常路径**：除零保护（L425）

---

### 调用链 6：`QBSS_LoadIsAlarmIssued`

**入口**：`ap_qload.c:448` `BOOLEAN QBSS_LoadIsAlarmIssued(RTMP_ADAPTER *pAd)`
**声明**：`include/ap/ap.h:450`
**调用者**：`common/bcn.c:1507`

```
QBSS_LoadIsAlarmIssued(L448)
  └→ HcGetQloadCtrl(L452) [QLOAD_FUNC_BUSY_TIME_ALARM]
```

- **语义**：读取并清除 `FlgQloadAlarm` 标志（一次性消费）
- **守卫宏**：若 `QLOAD_FUNC_BUSY_TIME_ALARM` 未定义，恒返回 `FALSE`
- **异常路径**：无异常可能

---

### 调用链 7：`QBSS_LoadIsBusyTimeAccepted`

**入口**：`ap_qload.c:478` `BOOLEAN QBSS_LoadIsBusyTimeAccepted(RTMP_ADAPTER *pAd, UINT32 BusyTime)`
**声明**：`include/ap/ap.h:451`
**调用者**：
- `ap/ap_autoChSel.c:733`（ACS 规则 1）
- `ap/ap_autoChSel.c:775`（ACS 规则 2/3）

```
QBSS_LoadIsBusyTimeAccepted(L478)
  └→ HcGetQloadCtrl(L483) [QLOAD_FUNC_BUSY_TIME_ALARM]
```

- **语义**：若 `QloadAlarmBusyTimeThreshold == 0` 始终 ACCEPT；若 `BusyTime >= QloadBusyTimeThreshold` 返回 FALSE
- **守卫宏**：未定义时恒返回 TRUE（L492）
- **异常路径**：无

---

### 调用链 8：`MakeQBSSLoadIe` → Beacon IE 拼装

**入口**：`ap_qload.c:495` `VOID MakeQBSSLoadIe(...)`
**声明**：`include/ap/ap.h:452`
**调用者**：`common/bcn.c:1271`（Beacon/Probe Response 帧构造）

```
MakeQBSSLoadIe(L495)
  ├→ hc_get_qload_by_wdev(L506) → hdev_ctrl.c:1253
  │    若 wdev 未 acqui​re 返回 NULL（L1258-L1262）
  ├→ [CONFIG_HOTSPOT_R2] QBSS_LoadElementAppend_HSTEST(L511) → 本文件 L521
  └→ QBSS_LoadElementAppend(L514) → 本文件 L570
```

#### 子链 8a：`QBSS_LoadElementAppend_HSTEST`（`CONFIG_HOTSPOT_R2`）

```
QBSS_LoadElementAppend_HSTEST(L521)
  ├→ HcGetQloadCtrl(L528)
  ├→ le2cpu16 宏（L541, L544）
  ├→ MakeOutgoingFrame(L546)
```

- **返回值**：若 `FlgQloadEnable == 0` 或 `apidx >= MAX_BEACON_NUM` 返回 0
- **外部边界**：`MakeOutgoingFrame` 向 beacon buffer 写入数据

#### 子链 8b：`QBSS_LoadElementAppend`

```
QBSS_LoadElementAppend(L570)
  ├→ le2cpu16 宏（L585, L588）
  └→ MakeOutgoingFrame(L591)
```

- **校验**：`FlgQloadEnable == 0` → 返回 0（L576–L577）；`apidx >= MAX_BEACON_NUM` → 返回 0（L579–L580）
- **外部边界**：`MakeOutgoingFrame` 写入 `pBeaconBuf`

---

### 调用链 9：`update_ap_qload_to_bcn` → 周期性 Beacon 更新

**入口**：`ap_qload.c:597` `VOID update_ap_qload_to_bcn(RTMP_ADAPTER *pAd)`
**声明**：`include/ap/ap.h:456`
**调用者**：`common/mlme.c:2469`（每秒定时器回调内）

```
update_ap_qload_to_bcn(L597)
  ├→ NdisGetSystemUpTime(L605)
  ├→ QBSS_LoadUpdate(L606) → 同文件 L646
  └→ 循环 BssIdx (L608)
       └→ UpdateBeaconHandler(L615) → bcn.h:188
```

- **调用频率**：每 `QloadChanUtilBeaconInt` 个一秒周期触发一次 Beacon 更新（L607）
- **外部边界**：`UpdateBeaconHandler` 触发硬件 Beacon 模板刷新
- **返回值**：void——`UpdateBeaconHandler` 返回值也未检查 [错误]

---

### 调用链 10：`QBSS_LoadUpdate`（核心统计与告警逻辑）

**入口**：`ap_qload.c:646` `VOID QBSS_LoadUpdate(RTMP_ADAPTER *pAd, ULONG UpTime)`
**声明**：`include/ap/ap.h:455`
**调用者**（共 4 处）：
1. 本文件 `update_ap_qload_to_bcn` L606
2. `hw_ctrl/hw_ctrl.c:1033`（BCN_UPDATE_PRETBTT 回调）
3. `feature/wapp/wapp.c:2651`（WAPP 周期性检查）
4. `feature/hs_r2/hotspot.c:1145`（HotSpot 更新）

```
QBSS_LoadUpdate(L646)
  ├→ HcGetQloadCtrl(L662)
  ├→ HcGetAutoChCtrl(L668) [ACS_CTCC_SUPPORT || OCE_SUPPORT]
  ├→ wdev 有效性检查（L671–L681）：若未找到有效 wdev 则 return
  ├→ pQloadCtrl 空指针检查（L683–L684）：为 NULL 则 return
  ├→ FlgQloadEnable / FlgQloadAlarmIsSuspended 检查（L687–L689）
  ├→ 时间差计算（L692–L707）：
  │   TimePeriod = (UpTime - last) * 1000 / OS_HZ
  │   [QLOAD_FUNC_BUSY_TIME_ALARM] QBSS_LoadAlarmBusyTimeThresholdReset
  ├→ [DOT11_N_SUPPORT] hc_radio_query_by_wdev(L716)
  │   返回值检查：!= HC_STATUS_OK 则 return（L717）
  ├→ 信道忙统计：
  │   BusyTimeCcaNavTx = pAd->OneSecMibBucket.ChannelBusyTimeCcaNavTx (L736, L768)
  │   BusyTime = pAd->OneSecMibBucket.ChannelBusyTime (L767)
  │   [QLOAD_FUNC_BUSY_TIME_STATS] 忙时间分布统计（L738–L748, L771–L781）
  │   [QLOAD_FUNC_BUSY_TIME_ALARM] 忙时间阈值判断（L749–L758, L782–L792）
  │   └→ FlgIsBusyOverThreshold 标记（L755–L756, L787–L788）
  ├→ 累积忙时间（L794–L795）
  ├→ Channel Utilization 更新（L798–L831）：
  │   公式：ChanUtilNu = total * 255 / (beaconInt * 1000000)
  │   [OCE_SUPPORT] SameChanUtil 判断
  │   溢出保护（L818–L821）：若 >= 255 则固定为 255
  │   清零并重新累积（L824–L826）
  │   [OCE_SUPPORT] UpdateBeaconHandler(L829)
  ├→ [QLOAD_FUNC_BUSY_TIME_ALARM] 告警逻辑（L834–L879）：
  │   ├→ 判断 FlgIsBusyOverThreshold
  │   ├→ QloadAlarmBusyNum 累计，超过阈值则 FlgIsAlarmNeeded = TRUE
  │   ├→ QloadAlarmDuration 退避（QBSS_LOAD_ALARM_DURATION = 100 TBTT）
  │   └→ 若 FlgIsAlarmNeeded → QBSS_LoadAlarm(L873)
  └→ else 分支（L874–L879）：清除告警状态
```

**关键变量与循环**：
- `BssIdx` 循环：`0 ~ pAd->ApCfg.BssidNum`（L671）
- `TimePeriod`：默认 `BeaconPeriod`，但若 `UpTime` 改变则重新计算（L696–L698）
- `BusyTimeId` 范围保护：`>= QLOAD_BUSY_INTERVALS(20)` 时截断（L743–L744, L776–L777）
- `QloadChanUtilBeaconCnt++`（L798）——无溢出保护，但 `UINT8` 最大 255，`BeaconInt` 通常 ≤100，不会越界

**返回值未检查**：
- `hc_radio_query_by_wdev` 返回值已检查（L717）
- `QBSS_LoadAlarm` 调用（L873）——void 函数，无返回值

**锁**：无显式加锁——此函数可能在多上下文中调用（定时器 + 内核线程 + WAPP 上下文），存在**并发风险**[警告]

---

### 调用链 11：`QBSS_LoadStatusClear`

**入口**：`ap_qload.c:898` `VOID QBSS_LoadStatusClear(struct wifi_dev *wdev)`
**声明**：`include/ap/ap.h:457`
**调用者**：本文件 `Set_QloadClr_Proc` L993

```
QBSS_LoadStatusClear(L898)
  ├→ hc_get_qload_by_wdev(L900)
  │   [QLOAD_FUNC_BUSY_TIME_STATS] NdisZeroMemory (L905-L906)
  └→ [QLOAD_FUNC_BUSY_TIME_ALARM] 清告警统计 (L910-L914)
```

- **异常路径**：`hc_get_qload_by_wdev` 返回 NULL 时直接跳过（L902）

---

### 调用链 12：`Show_QoSLoad_Proc` / `Set_QloadClr_Proc` / `Set_QloadAlarmTimeThreshold_Proc` / `Set_QloadAlarmNumThreshold_Proc`

**入口**：
- `Show_QoSLoad_Proc` L934—iwpriv `qload show`
- `Set_QloadClr_Proc` L985—iwpriv `qloadclr`
- `Set_QloadAlarmTimeThreshold_Proc` L1015—iwpriv `qloadalarmtimethres`
- `Set_QloadAlarmNumThreshold_Proc` L1043—iwpriv `qloadalarmnumthres`

**注册点**：`ap/ap_cfg.c:1680-1682`（`struct iwprivCmd` 表）
```c
{"qloadclr",               Set_QloadClr_Proc},
{"qloadalarmtimethres",    Set_QloadAlarmTimeThreshold_Proc},
{"qloadalarmnumthres",     Set_QloadAlarmNumThreshold_Proc},
```

**调用链**：
```
Set_QloadClr_Proc(L985)
  └→ 循环 i=0..WDEV_NUM_MAX (L990)
       └→ QBSS_LoadStatusClear(wdev) (L993)

Set_QloadAlarmTimeThreshold_Proc(L1015)
  └→ HcGetQloadCtrl(L1018)
  └→ os_str_tol(L1020)
  └→ QBSS_LoadAlarmReset(L1021)
  └→ 设置 QloadTimePeriodLast(L1022)

Set_QloadAlarmNumThreshold_Proc(L1043)
  └→ HcGetQloadCtrl(L1046)
  └→ os_str_tol(L1048)
```

- **返回值**：全部返回 TRUE（`INT` 类型但实质为 `return TRUE;`）
- **守卫宏**：`Set_QloadAlarmTimeThreshold_Proc` 和 `Set_QloadAlarmNumThreshold_Proc` 主体在 `QLOAD_FUNC_BUSY_TIME_ALARM` 内；未定义时函数体为空，仅 `return TRUE;`

---

## 四、函数指针注册和调用位置

| 函数指针 | 声明位置 | 调用位置 | 注册位置 |
|---|---|---|---|
| `arch_ops->archSetChBusyStat` | `cmm_asic.h:524` | `cmm_asic.c:505-506`（被本文件 `QBSS_LoadInit` L301 间接调用） | 由具体芯片 arch_ops 初始化代码注册（闭源/其他编译单元） |

---

## 五、外部接口声明与函数定义核对

### 有条件声明但对应函数在当前文件定义了的情况（正常）

| 函数 | 声明位置 | 定义位置 | 状态 |
|---|---|---|---|
| `QBSS_LoadInit` | `ap.h:446` | `ap_qload.c:278` | [正确] |
| `QBSS_LoadAlarmReset` | `ap.h:447` | `ap_qload.c:341` | [正确] |
| `QBSS_LoadAlarmResume` | `ap.h:448` | `ap_qload.c:370` | [正确] |
| `QBSS_LoadBusyTimeGet` | `ap.h:449` | `ap_qload.c:420` | [正确] 但外部无调用 |
| `QBSS_LoadIsAlarmIssued` | `ap.h:450` | `ap_qload.c:448` | [正确] |
| `QBSS_LoadIsBusyTimeAccepted` | `ap.h:451` | `ap_qload.c:478` | [正确] |
| `MakeQBSSLoadIe` | `ap.h:452` | `ap_qload.c:495` | [正确] |
| `QBSS_LoadElementAppend` | `ap.h:454` | `ap_qload.c:570` | [正确] |
| `QBSS_LoadUpdate` | `ap.h:455` | `ap_qload.c:646` | [正确] |
| `update_ap_qload_to_bcn` | `ap.h:456` | `ap_qload.c:597` | [正确] |
| `QBSS_LoadStatusClear` | `ap.h:457` | `ap_qload.c:898` | [正确] |
| `Show_QoSLoad_Proc` | `ap.h:459` | `ap_qload.c:934` | [正确] |
| `QBSS_LoadElementAppend_HSTEST` | `ap.h:461`（在 `CONFIG_HOTSPOT_R2` 下） | `ap_qload.c:521` | [正确] |

### 静态前向声明（无外部声明，本文件内 static）

| 函数 | 前向声明 | 定义位置 | 状态 |
|---|---|---|---|
| `QBSS_LoadAlarmSuspend` | L77–L78 | L395 | [正确] |
| `QBSS_LoadAlarm` | L82–L83 | L114 | [正确] |
| `QBSS_LoadAlarmBusyTimeThresholdReset` | L84–L86 | L249 | [正确] |

---

## 六、EXPORT_SYMBOL 标记

- 本文件无 `EXPORT_SYMBOL` 调用
- 所有外部可见函数通过头文件声明暴露，调用方为同驱动内其他编译单元
- **外部边界——闭源 ko 接口**：无明确 EXPORT_SYMBOL 标记，但以下函数指针可能由闭源层注册：
  - `arch_ops->archSetChBusyStat`（芯片级实现）

---

## 七、返回值未被检查的位置

| 行号 | 调用者 | 调用函数 | 说明 |
|---|---|---|---|
| L301 | `QBSS_LoadInit` | `AsicSetChBusyStat` | `INT` 返回值被丢弃；若硬件设置失败无补救 |
| L199 | `QBSS_LoadAlarm` | `MiniportMMRequest` | `NDIS_STATUS` 未检查；发包失败静默 |
| L209 | `QBSS_LoadAlarm` | `mac_entry_delete` | `VOID` 函数，无返回值可检查 |
| L227 | `QBSS_LoadAlarm` | `RTEnqueueInternalCmd` | `NDIS_STATUS` 未检查；命令入队失败无反馈 |
| L615 | `update_ap_qload_to_bcn` | `UpdateBeaconHandler` | `VOID` 函数 |
| L829 | `QBSS_LoadUpdate` | `UpdateBeaconHandler` | `VOID` 函数（OCE 分支内） |
| L180 | `QBSS_LoadAlarm` | `MlmeAllocateMemory` | **已检查**（L182），此条不算在内 [正确] |
| L716–L717 | `QBSS_LoadUpdate` | `hc_radio_query_by_wdev` | **已检查**（`!= HC_STATUS_OK` 时 return）[正确] |

**汇总**：`AsicSetChBusyStat`（L301）、`MiniportMMRequest`（L199）、`RTEnqueueInternalCmd`（L227）三处返回值未被检查。

---

## 八、错误被静默消耗的地方

| 行号 | 场景 | 错误处理方式 |
|---|---|---|
| L291–L292 | `HcGetQloadCtrlByRf` 返回 NULL | `continue`——跳过该 BSS，不记录 |
| L683–L684 | `pQloadCtrl` 为 NULL | `return`——静默退出 |
| L687–L689 | `FlgQloadEnable == 0` 或 `FlgQloadAlarmIsSuspended == TRUE` | `return`——静默退出 |
| L180–L188 | `MlmeAllocateMemory` 失败 | `continue`——跳过该 STA，打印一条调试日志 |
| L576–L580 | `FlgQloadEnable == 0` 或 `apidx >= MAX_BEACON_NUM` | 返回 0——调用方收到 0 长度但无额外错误提示 |
| L902 | `hc_get_qload_by_wdev` 返回 NULL | `if (pQloadCtrl)` 检查后跳过，不做任何记录 |

---

## 九、涉及的其他模块 / 文件名清单

| 模块 | 文件路径（相对 `src/mt_wifi/`） | 行号范围 |
|---|---|---|
| **AP 配置 / 初始化** | `ap/ap.c` | L546 |
| **AP 命令注册** | `ap/ap_cfg.c` | L610–L615, L685, L1680–L1682, L2174, L26004 |
| **AP 自动信道选择** | `ap/ap_autoChSel.c` | L733, L775 |
| **Beacon 构造** | `common/bcn.c` | L1271, L1507 |
| **MLME 定时器** | `common/mlme.c` | L2468–L2469 |
| **硬件控制（Pre-TBTT）** | `hw_ctrl/hw_ctrl.c` | L1029–L1033 |
| **硬件控制（qload 获取）** | `hw_ctrl/hdev_ctrl.c` | L1239–L1281 |
| **ASIC 操作（函数指针层）** | `hw_ctrl/cmm_asic.c` | L500–L511 |
| **cfg80211 厂商扩展** | `os/linux/cfg80211/cfg80211_vndr_ap.c` | L59–L61 |
| **WAPP** | `feature/wapp/wapp.c` | L2650–L2651 |
| **HotSpot R2** | `feature/hs_r2/hotspot.c` | L1137–L1145 |
| **OCE** | `feature/oce/oce.c` | 间接引用 `HcGetQloadCtrl` |
| **头文件：QLOAD_CTRL 定义** | `include/rtmp.h` | L5426–L5483 |
| **头文件：API 声明** | `include/ap/ap.h` | L445–L463 |
| **头文件：qload 获取接口** | `include/hdev_ctrl.h` | L33, L195–L197 |
| **头文件：ASIC 接口** | `include/hw_ctrl/cmm_asic.h` | L183, L524 |
| **头文件：Beacon 更新** | `include/bcn.h` | L188–L191 |
| **头文件：mgmt 导出** | `include/common/mgmt/be_export.h` | L284, L287, L289, L325 |

---

## 十、汇总统计

### 1. 调用链总条数

**12 条**（含子链 8a/8b 计为独立链）：

| 编号 | 入口函数 | 行号 | 类型 |
|---|---|---|---|
| 1 | `QBSS_LoadInit` | L278 | 非静态（全局初始化） |
| 2 | `QBSS_LoadAlarmReset` | L341 | 非静态（重置告警） |
| 3 | `QBSS_LoadAlarmSuspend`/`QBSS_LoadAlarmResume` | L395/L370 | static |
| 4 | `QBSS_LoadAlarm` | L114 | static |
| 5 | `QBSS_LoadBusyTimeGet` | L420 | 非静态（当前无调用） |
| 6 | `QBSS_LoadIsAlarmIssued` | L448 | 非静态 |
| 7 | `QBSS_LoadIsBusyTimeAccepted` | L478 | 非静态 |
| 8 | `MakeQBSSLoadIe` | L495 | 非静态 |
| 8a | `QBSS_LoadElementAppend_HSTEST` | L521 | 非静态（CONFIG_HOTSPOT_R2） |
| 8b | `QBSS_LoadElementAppend` | L570 | 非静态 |
| 9 | `update_ap_qload_to_bcn` | L597 | 非静态 |
| 10 | `QBSS_LoadUpdate` | L646 | 非静态 |
| 11 | `QBSS_LoadStatusClear` | L898 | 非静态 |
| 12 | 4 个 iwpriv Proc 函数 | L934/L985/L1015/L1043 | 非静态 |

### 2. 涉及文件清单（行号范围）

共 **19 个文件**（见第九节表格），行号范围覆盖 `ap_qload.c:1-1055` 及其 18 个关联文件。

### 3. 有条件声明无定义的函数名

无——所有在 `ap.h:445-463` 声明中 `AP_QLOAD_SUPPORT` 守卫内的函数均在本文件有定义。

### 4. 条件编译宏出现位置汇总

见第一节表格，共 **11 个不同的条件编译宏**，在文件中出现共约 40 处。

### 5. 所有函数指针注册和调用位置

唯一函数指针：`arch_ops->archSetChBusyStat`（`cmm_asic.h:524` 声明，`cmm_asic.c:505-506` 调用）。注册位置在该芯片架构的 `arch_ops` 初始化代码中（此项目未开源/在其他编译单元）。

### 6. 所有返回值没被检查的地方

| 行号 | 调用者 | 函数 | 返回值类型 |
|---|---|---|---|
| L301 | `QBSS_LoadInit` | `AsicSetChBusyStat` | `INT` |
| L199 | `QBSS_LoadAlarm` | `MiniportMMRequest` | `NDIS_STATUS` |
| L227 | `QBSS_LoadAlarm` | `RTEnqueueInternalCmd` | `NDIS_STATUS` |

### 7. 所有错误被静默消耗的地方

| 行号 | 函数 | 错误条件 | 处理 |
|---|---|---|---|
| L291–L292 | `QBSS_LoadInit` | `HcGetQloadCtrlByRf` 返回 NULL | `continue` |
| L683–L684 | `QBSS_LoadUpdate` | `pQloadCtrl` 为 NULL | `return` |
| L687–L689 | `QBSS_LoadUpdate` | Qload 未启用或已暂停 | `return` |
| L576–L580 | `QBSS_LoadElementAppend` / `_HSTEST` | 未启用或索引越界 | `return 0` |
| L902 | `QBSS_LoadStatusClear` | `hc_get_qload_by_wdev` 返回 NULL | `if` 跳过 |

### 8. 涉及的其他模块名称

| 模块名 | 说明 |
|---|---|
| **AP**（`ap.c`, `ap_cfg.c`, `ap_autoChSel.c`） | 初始化、命令注册、ACS |
| **Beacon**（`bcn.c`） | Beacon/Probe Response 帧构造 |
| **MLME**（`mlme.c`） | 每秒定时器触发 qload 更新 |
| **HW CTRL**（`hw_ctrl.c`, `hdev_ctrl.c`, `cmm_asic.c`） | Pre-TBTT 回调、qload 控制块获取、ASIC 寄存器操作 |
| **WAPP**（`wapp.c`） | WAPP 侧调用 `QBSS_LoadUpdate` |
| **HotSpot**（`hotspot.c`） | HotSpot R2 侧调用 `QBSS_LoadUpdate` |
| **cfg80211**（`cfg80211_vndr_ap.c`） | Beacon period 变更时重置告警 |
| **OCE**（`oce.c`） | 间接引用 `HcGetQloadCtrl` |
| **芯片架构闭源层** | `arch_ops->archSetChBusyStat` 实现方 |

---

## 十一、风险评估与发现

### 高优先级

1. **并发安全（L646）**：`QBSS_LoadUpdate` 可能在三个不同执行上下文同时调用：
   - `hw_ctrl.c` Pre-TBTT 回调（软中断/TBTT 定时器上下文）
   - `mlme.c` 每秒定时器（tasklet 或 workqueue）
   - `wapp.c` / `hotspot.c`（可能位于不同内核线程）
   - 无任何自旋锁或原子操作保护 `QLOAD_CTRL` 字段——存在**竞争条件**

2. **MiniportMMRequest 返回值未检查（L199）**：发送 Deauth 帧失败后，`mac_entry_delete`（L209）仍会执行，导致客户端被从驱动侧删除但未实际发送拆除帧——客户端状态不一致。

3. **RTEnqueueInternalCmd 返回值未检查（L227）**：信道切换命令入队失败后静默——预期行为与实际信道状态不符。

### 中优先级

4. **AsicSetChBusyStat 返回值未检查（L301）**：硬件忙统计开启失败后，后续 qload 数据为零但无回退机制。

5. **`QBSS_LoadBusyTimeGet` 无外部调用**：代码保留但未使用，可能是遗留接口。

6. **`QLOAD_BUSY_INTERVALS` 硬编码为 20**：与 `UINT32` 类型数组配合良好，但 `BeaconPeriod` 变化时 `Time = BeaconPeriod / 20` 可能出现整除截断误差。

### 低优先级

7. **`NdisReleaseSpinLock` 被注释（L186）**：代码中显式注释掉了锁释放——可能是历史遗留。

8. **宏 `QLOAD_DOES_ALARM_OCCUR(pAd)` 和 `QLOAD_ALARM_EVER_OCCUR(pAd)`**（`rtmp.h:5463-5464`）被定义在本文件中**从未使用**。
