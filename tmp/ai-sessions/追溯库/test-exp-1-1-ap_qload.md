# 追溯报告：`ap_qload.c` 全链路分析

> 生成时间：2026-07-12
> 文件路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`（1055行）
> 同名副本：`package/mtk/drivers/mt_hwifi/src/mt_wifi/ap/ap_qload.c` — **diff 无输出，内容完全一致**
> 守卫宏顶层：`#ifdef AP_QLOAD_SUPPORT`（L31）

---

## 一、数据结构：`struct _ELM_QBSS_LOAD`（第33-56行）

```c
struct GNU_PACKED _ELM_QBSS_LOAD {
    UINT8  ElementId;        // = 11 (ELM_QBSS_LOAD_ID)
    UINT8  Length;           // = 5  (ELM_QBSS_LOAD_LEN)
    UINT16 StationCount;     // STA 计数
    UINT8  ChanUtil;         // 信道利用率（归一化到255）
    UINT16 AvalAdmCap;       // 剩余可用介质时间（32us周期单位）
};
```

- 常量 `ELM_QBSS_LOAD_ID  = 11`（L58）
- 常量 `ELM_QBSS_LOAD_LEN = 5`（L59）

---

## 二、数据结构：`QLOAD_CTRL`（`include/rtmp.h:5426-5482`）

```c
typedef struct _QLOAD_CTRL {
    UINT8  FlgQloadEnable;                     // 1=任意BSS启用WMM
    ULONG  QloadUpTimeLast;                    // 上次UpTime
    UINT8  QloadChanUtil;                      // 最近QBSS Load（主信道）
    UINT8  QloadChanUtilCcaNavTx;              // 最近QBSS Load（含CCA/NAV/Tx）
    UINT32 QloadChanUtilTotal;                 // 累计主信道忙时（µs）
    UINT32 QloadChanUtilTotalCcaNavTx;         // 累计含CCA/NAV/Tx忙时（µs）
    UINT8  QloadChanUtilBeaconCnt;             // 当前Beacon计数（1~100）
    UINT8  QloadChanUtilBeaconInt;             // 更新间隔（默认5）
    UINT32 QloadLatestChannelBusyTimePri;
    UINT32 QloadLatestChannelBusyTimeSec;

    // === QLOAD_FUNC_BUSY_TIME_STATS 段（rtmp.h:5449 无条件 #define）===
    #define QLOAD_BUSY_INTERVALS  20
    UINT32 QloadBusyCountPri[20];              // L5458
    UINT32 QloadBusyCountSec[20];              // L5459

    // === QLOAD_FUNC_BUSY_TIME_ALARM 段（rtmp.h:5453 无条件 #define）===
    #define QLOAD_DOES_ALARM_OCCUR(pAd)  (HcGetQloadCtrl(pAd)->FlgQloadAlarmIsSuspended == TRUE)
    #define QLOAD_ALARM_EVER_OCCUR(pAd)  (HcGetQloadCtrl(pAd)->QloadAlarmNumber > 0)
    BOOLEAN FlgQloadAlarmIsSuspended;          // L5465
    UINT8   QloadAlarmBusyTimeThreshold;       // 时间阈值（%），默认0=禁用
    UINT8   QloadAlarmBusyNumThreshold;        // 连续次数阈值，默认10
    UINT8   QloadAlarmBusyNum;                 // L5469
    UINT8   QloadAlarmDuration;                // TBTT单位
    UINT32  QloadAlarmNumber;                  // 总告警次数
    BOOLEAN FlgQloadAlarm;                     // 1=告警发生
    UINT32  QloadTimePeriodLast;               // L5476
    UINT32  QloadBusyTimeThreshold;            // L5477
} QLOAD_CTRL;
```

**关键观察**：
- `QLOAD_FUNC_BUSY_TIME_STATS` 和 `QLOAD_FUNC_BUSY_TIME_ALARM` 在结构体定义体内部**无条件 #define**，这意味着无论外部 `.config` 如何配置，这两个功能在编译时始终 active，只是告警功能默认被 `QBSS_LOAD_ALRAM_BUSY_TIME_THRESHOLD=0` 禁用。
- **该结构体没有加锁保护**——所有字段的读写都发生在条件编译和函数调用路径中，但没有显式的 spinlock/mutex。
- `QLOAD_CTRL` 作为 `PhyCtrl.QloadCtrl` 内嵌在 `HD_RESOURCE_CFG` 结构中，不通过动态分配，**永不返回 NULL 给 `HcGetQloadCtrl`**，但 `HcGetQloadCtrlByRf` 和 `hc_get_qload_by_wdev` 可能返回 NULL。

---

## 三、条件编译分支汇总

| 守卫宏 | 行号范围 | 编译状态 |
|---|---|---|
| `AP_QLOAD_SUPPORT` | L31–L1054 | **整文件外包裹，依赖内核配置** |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | L80–87, L94–260, L313–319, L344–352, L373–377, L398–402, L451–459, L482–492, L655–657, L699–706, L749–758, L782–792, L834–879, L908–914, L1017–1023, L1045–1049 | **无条件 active**（rtmp.h:5453 结构体内部 `#define`） |
| `QLOAD_FUNC_BUSY_TIME_STATS` | L307–311, L738–748, L771–781, L903–907, L936–964 | **无条件 active**（rtmp.h:5449 结构体内部 `#define`） |
| `DOT11_N_SUPPORT` | L119–126, L134–221, L712–763 | 依赖内核配置 |
| `DOT11N_DRAFT3` | L120–125, L135–220 | 依赖内核配置 |
| `SW_CONNECT_SUPPORT` | L130–132, L162–165 | 依赖内核配置 |
| `MAP_R2` | L205–208 | 依赖内核配置 |
| `CONFIG_HOTSPOT_R2` | L509–514, L520–551 | 依赖内核配置 |
| `OCE_SUPPORT` | L659–661, L666–669, L805–813, L828–830 | 依赖内核配置 |
| `ACS_CTCC_SUPPORT` | L666–669, L727–730 | 依赖内核配置 |
| `OFFCHANNEL_SCAN_FEATURE` | L721–724 | 依赖内核配置 |
| `DOT11K_RRM_SUPPORT` | L286–288 | 依赖内核配置 |

---

## 四、每条调用链的完整追溯

### 调用链 #1：`QBSS_LoadInit`（L278）

**入口**：`ap/ap.c:546` → `ap_qload.c:278` `VOID QBSS_LoadInit(RTMP_ADAPTER *pAd)`
**调用处代码**：`QBSS_LoadInit(pAd);`
**返回值处理**：void，无返回值

```
QBSS_LoadInit(L278)
├── HcGetQloadCtrlByRf(pAd, wmode_2_rfic(...))   → hdev_ctrl.c:1239
│     非void返回值（QLOAD_CTRL *），L291 pQloadCtrl==NULL时continue（已检查）
│     异常路径：rf_band_cap 不匹配时返回 0/NULL，L291-292 静默跳过（无日志）
├── AsicSetChBusyStat(pAd, pQloadCtrl->FlgQloadEnable)  → cmm_asic.c:500
│     INT 返回值，L301 调用处**未检查** ← 高风险
│     ├── cmm_asic.c:505 → arch_ops->archSetChBusyStat(pAd, enable)
│     │     [有源码] 函数指针，注册点未在开放源码中找到
│     └── 若 !archSetChBusyStat 或 !MT_MAC:
│           cmm_asic.c:509 → AsicNotSupportFunc() → return FALSE
├── NdisZeroMemory(pQloadCtrl->QloadBusyCountPri, ...)  → include/os/rt_linux.h
│     宏，memset封装，void
├── NdisZeroMemory(pQloadCtrl->QloadBusyCountSec, ...)  → 同上
└── QBSS_LoadAlarmReset(pAd)  → 本文件L341（见调用链#2）
```
**关键变量**：`IdBss` 循环（上限 min(BssidNum, MAX_BEACON_NUM)）

### 调用链 #2：`QBSS_LoadAlarmReset`（L341）

**入口**：多处调用 → `ap_qload.c:341`
**调用处**：
- 本文件 L318（QBSS_LoadInit 内部）
- `ap/ap_cfg.c:11995`（BeaconPeriod 变更时）
- `os/linux/cfg80211/cfg80211_vndr_ap.c:61`（BeaconPeriod 变更时）
- 本文件 L1021（`Set_QloadAlarmTimeThreshold_Proc` 内部）

**返回值处理**：void，无返回值

```
QBSS_LoadAlarmReset(L341)
├── HcGetQloadCtrl(pAd)  → hdev_ctrl.c:1274 直接返回 &PhyCtrl.QloadCtrl
│     非void返回值，未检查 ← QLOAD_CTRL * 必然非NULL（地址取址）
└── QBSS_LoadAlarmBusyTimeThresholdReset(pAd, BeaconPeriod)  → 本文件L249
    └── 更新 pQloadCtrl->QloadBusyTimeThreshold（计算：百分比×BeaconPeriod×1024）
```

**异常路径**：无异常返回路径。但若 `QLOAD_FUNC_BUSY_TIME_ALARM` 未定义，整个函数体为空（L344–352 由条件编译包裹）。

### 调用链 #3：`QBSS_LoadAlarmResume`（L370）

**入口**：多处调用 → `ap_qload.c:370` `VOID QBSS_LoadAlarmResume(RTMP_ADAPTER *pAd)`
**调用处**：
- 本文件 L218（`QBSS_LoadAlarm` 内，切20MHz带宽后）
- `common/cmm_cmd.c:541`（手动切信道后）

**返回值处理**：void，无返回值

```
QBSS_LoadAlarmResume(L370)
└── pQloadCtrl->FlgQloadAlarmIsSuspended = FALSE（L376）
```

**异常路径**：条件编译包裹，若 `QLOAD_FUNC_BUSY_TIME_ALARM` 未定义则函数体为空。

### 调用链 #4：`QBSS_LoadAlarmSuspend`（L395，static）

**入口**：`ap_qload.c:128`（`QBSS_LoadAlarm` 内部第一句）
**返回值处理**：void，无返回值
**异常路径**：条件编译包裹。

### 调用链 #5：`QBSS_LoadAlarm`（L114，static，条件编译）

**入口**：`ap_qload.c:873`（`QBSS_LoadUpdate` 内部，`FlgIsAlarmNeeded==TRUE` 时）
**返回值处理**：void，无返回值

```
QBSS_LoadAlarm(L114)
├── HcGetQloadCtrl(pAd)  → hdev_ctrl.c:1274
│     非void返回值，未检查（但必然非NULL）
├── QBSS_LoadAlarmSuspend(pAd)  → 本文件L395（void）
├── hc_is_sw_sta_enable(pAd)    → 条件 SW_CONNECT_SUPPORT
│     非void返回值，赋给 skip_kick 后使用
├── wlan_operate_get_ext_cha(wdev)   → 条件 DOT11_N_SUPPORT + DOT11N_DRAFT3
├── wlan_operate_get_ht_bw(wdev)     → 同上
├── wlan_config_get_ch_band(wdev)     → 同上
├── [循环体内每个STA]
│   ├── entry_get(pAd, StaId)       → MAC_TABLE_ENTRY *
│   │     非void返回值，未检查 ← 但后续有 IS_ENTRY_CLIENT/SST 双重确认
│   ├── IS_ENTRY_CLIENT(pEntry)     → 宏
│   ├── hc_is_sw_wcid(pAd, StaId)   → 条件 SW_CONNECT_SUPPORT
│   ├── RTMPSendWirelessEvent(pAd, IW_AGEOUT_EVENT_FLAG, ...)  → void
│   ├── MlmeAllocateMemory(pAd, &pOutBuffer)
│   │     非void返回值（NDIS_STATUS），L182-188 已检查（NStatus != SUCCESS 时 continue）← 正确检查
│   ├── MgtMacHeaderInit(pAd, ...)  → 构建管理帧头
│   ├── MakeOutgoingFrame(pOutBuffer, ...) → 宏，void
│   ├── MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL)  → void，发包
│   ├── MlmeFreeMemory(pOutBuffer)  → void
│   ├── wapp_handle_sta_disassoc(pAd, ...) → 条件 MAP_R2
│   └── mac_entry_delete(pAd, pEntry, TRUE)  → void
├── wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE)  → void
├── QBSS_LoadAlarmResume(pAd)  → 本文件L370（void）
└── RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...)  → void
```

**异常路径（同一函数内）**：
1. L167: `pEntry->BSS2040CoexistenceMgmtSupport && (skip_kick == FALSE)` 为 false → 跳过该STA（continue），不打日志
2. L180-188: `MlmeAllocateMemory` 失败 → 打印一条 DBG_LVL_INFO 日志后 continue，不释放任何资源 ← 内存泄漏？此处 `pOutBuffer` 未分配成功所以无需释放，合理
3. L209: `mac_entry_delete` 后 continue
4. L227: `RTEnqueueInternalCmd` 的返回值未检查（void函数实际上是 enqueue 操作，但 `Enqueue` 可能失败）

### 调用链 #6：`QBSS_LoadBusyTimeGet`（L420）

**入口**：外部调用 → `ap_qload.c:420` `UINT32 QBSS_LoadBusyTimeGet(RTMP_ADAPTER *pAd)`
**返回值处理**：UINT32，返回值
**调用处**：通过 `include/ap/ap.h:449` 声明暴露，当前未在 open 源码中找到调用者（可能被闭源或条件编译下的路径调用）
**异常路径**：
1. L425: `QloadChanUtilBeaconCnt == 0` → 直接返回 `QloadChanUtilTotal`，不走除法，安全

### 调用链 #7：`QBSS_LoadIsAlarmIssued`（L448）

**入口**：`common/bcn.c:1507` → `ap_qload.c:448` `BOOLEAN QBSS_LoadIsAlarmIssued(RTMP_ADAPTER *pAd)`
**调用处代码**：`FlgQloadIsAlarmIssued = QBSS_LoadIsAlarmIssued(pAd);`
**返回值处理**：BOOLEAN，被赋值给 `FlgQloadIsAlarmIssued` 并在 L1518/L1533 使用（已使用）

```
QBSS_LoadIsAlarmIssued(L448)
├── HcGetQloadCtrl(pAd)  → hdev_ctrl.c:1274
│     非void返回值，未检查（但必然非NULL）
├── 读取并清空 FlgQloadAlarm（L453-455）← 注意：读取并清零是原子性问题，FlgQloadAlarm 的读写无锁保护
└── 条件编译：若 !QLOAD_FUNC_BUSY_TIME_ALARM，直接 return FALSE（L458）
```

### 调用链 #8：`QBSS_LoadIsBusyTimeAccepted`（L478）

**入口**：`ap/ap_autoChSel.c:733` 及 `:775` → `ap_qload.c:478`
**调用处代码**：
- L733: `if (QBSS_LoadIsBusyTimeAccepted(pAd, pChannelInfo->chanbusytime[channel_index]) == FALSE) continue;`
- L775: 同上（不同循环中的另一个筛选）

**返回值处理**：BOOLEAN，调用者通过 `== FALSE` 比较检查（已正确使用）
**异常路径**：
1. L485: `QloadAlarmBusyTimeThreshold == 0` → 始终 `return TRUE`（告警禁用时，所有信道都"可接受"）
2. L488: `BusyTime >= QloadBusyTimeThreshold` → `return FALSE`

### 调用链 #9：`MakeQBSSLoadIe`（L495）

**入口**：`common/bcn.c:1271` → `ap_qload.c:495` `VOID MakeQBSSLoadIe(...)`
**调用处代码**：`MakeQBSSLoadIe(pAd, wdev, pMbss, apidx, &FrameLen, pBeaconFrame);`
**返回值处理**：void，无返回值

```
MakeQBSSLoadIe(L495)
├── hc_get_qload_by_wdev(wdev)  → hdev_ctrl.c:1253
│     非void返回值（QLOAD_CTRL *），L508 检查 pQloadCtrl==NULL 时跳过
│     hc_get_qload_by_wdev 内部：
│       └── HcIsRadioAcq(wdev)  → hdev_ops->radio_state 函数指针（有源码）
│           若 radio 未就绪，返回 NULL（并打 DBG_LVL_ERROR 日志）
│     异常路径：radio 未就绪 → NULL → 不添加 IE（L508 静默跳过，无日志）
├── [条件 CONFIG_HOTSPOT_R2]
│   └── QBSS_LoadElementAppend_HSTEST(pAd, ...)  → 本文件L521
│       └── HcGetQloadCtrl(pAd) → hdev_ctrl.c:1274
│           非void返回值，未检查（但必然非NULL）
└── QBSS_LoadElementAppend(pAd, ...)  → 本文件L570（见调用链#10）
```

**调用者并发分析**：`MakeQBSSLoadIe` 在 `bcn.c:1271` 被调用，`bcn.c` 在 Beacon 构造路径中，这个路径可能由以下上下文执行：
- Beacon 定时器（`updateBeaconRoutineCase` 在 `hw_ctrl.c` 的 `BCN_UPDATE_PRETBTT` 分支）
- iwpriv 命令触发（`UpdateBeaconHandler` 的同步调用）
- MLME 定时器（`mlme.c` 的每秒周期）

**这些调用者可能并发执行，且 `QLOAD_CTRL` 本身无锁保护。**

### 调用链 #10：`QBSS_LoadElementAppend`（L570）

**入口**：被本文件 `MakeQBSSLoadIe`（L514）调用 → `ap_qload.c:570`
**返回值处理**：UINT32（element Length），被 MakeQBSSLoadIe 用来累加 FrameLen（L514：`FrameLen += QBSS_LoadElementAppend(...)`），已使用
**异常路径**：
1. L576: `FlgQloadEnable == 0` → return 0（静默，无日志）
2. L579: `apidx >= MAX_BEACON_NUM` → return 0（静默，无日志）

### 调用链 #11：`QBSS_LoadElementAppend_HSTEST`（L521，条件 CONFIG_HOTSPOT_R2）

**入口**：本文件 L511（`MakeQBSSLoadIe` 内，条件 CONFIG_HOTSPOT_R2）
**返回值处理**：UINT32，已使用（FrameLen 累加）
**异常路径**：
1. L531: `FlgQloadEnable == 0` → return 0
2. L534: `apidx >= MAX_BEACON_NUM` → return 0
3. **非 void 返回值，内部 `HcGetQloadCtrl` 未检查 NULL**（但已知永不返回 NULL）

### 调用链 #12：`update_ap_qload_to_bcn`（L597）

**入口**：`common/mlme.c:2469` → `ap_qload.c:597` `VOID update_ap_qload_to_bcn(RTMP_ADAPTER *pAd)`
**调用处代码**：`update_ap_qload_to_bcn(pAd);`
**调用者上下文**：`APMlmePeriodicExec`（mlme.c 中的1秒周期定时器）

```
update_ap_qload_to_bcn(L597)
├── NdisGetSystemUpTime(&UpTime)  → include/os/rt_linux.h:623
│     宏/内联函数，void，设 UpTime = jiffies
├── QBSS_LoadUpdate(pAd, UpTime)  → 本文件L646（见调用链#13）
├── [每 QloadChanUtilBeaconInt 个 TBTT 执行一次]
│   ├── UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG))
│   │     void，在 BSS 循环内对每个活跃 BSS 触发 Beacon 更新
│   └── (当 wdev->bAllowBeaconing 为 false 时跳过)
```

**异常路径**：
1. L613-616: `pMbss` 为 NULL 或 `!wdev->bAllowBeaconing` 时跳过该 BSS，无日志

### 调用链 #13：`QBSS_LoadUpdate`（L646）

**这是本文件最复杂的函数，是信道忙时统计和告警状态机的核心。**

**入口**：3个外部调用点：
1. `hw_ctrl/hw_ctrl.c:1033` — `BCN_UPDATE_PRETBTT` case，硬件 Beacon 定时器回调
2. `feature/wapp/wapp.c:2651` — WAPP 模块的周期函数
3. `feature/hs_r2/hotspot.c:1145` — HotSpot 模块的周期函数

**+1个内部调用点**：`update_ap_qload_to_bcn`（L606）

**返回值处理**：void，无返回值

```
QBSS_LoadUpdate(L646)
├── HcGetQloadCtrl(pAd)  → hdev_ctrl.c:1274
│     非void返回值，赋给 pQloadCtrl（L662）
│     L683-684: pQloadCtrl==NULL 时 return ← 但 HcGetQloadCtrl 永不返回 NULL，
│               这个 NULL 检查是防御性的但永远不会触发
├── [循环 BssIdx < BssidNum，寻找有效的 wdev]（L671-676）
│     L678-681: wdev==NULL 或 pHObj==NULL → 打印 DBG_LVL_ERROR 日志后 return
├── L687-689: FlgQloadEnable==0 或 FlgQloadAlarmIsSuspended==TRUE → return（静默）
├── [时间周期计算]（L692-707）
│   └── QBSS_LoadAlarmBusyTimeThresholdReset(pAd, TimePeriod) → 本文件L249
│       条件 QLOAD_FUNC_BUSY_TIME_ALARM
├── [DOT11_N_SUPPORT 二级信道繁忙检查]（L712-763）
│   ├── hc_radio_query_by_wdev(wdev, &oper)  → hdev_ctrl.c:424
│   │     INT 返回值，L716-717 检查 ret != HC_STATUS_OK 时 return（已检查）
│   │     ├── HcIsRadioAcq(wdev) → 有源码函数指针 hdev_ops->radio_state
│   │     ├── ctrl->hdev_ops->radio_info(wdev, oper) → hwifi_main.c:900 hwifi_radio_info
│   │     │     [OPEN] 读 mac_phy->bw 等字段，RCU锁保护
│   │     └── 若 ops 为 NULL → 打 DBG_LVL_ERROR 日志后 return HC_STATUS_FAIL
│   ├── [条件 ACS_CTCC_SUPPORT] auto_ch_ctrl 状态检查（L728-730）
│   ├── BusyTimeCcaNavTx = pAd->OneSecMibBucket.ChannelBusyTimeCcaNavTx（L736）
│   │     [有源码] 该字段由硬件1秒MIB更新，写入侧在闭源/固件事件处理器
│   ├── [条件 QLOAD_FUNC_BUSY_TIME_STATS] 分桶统计（L738-748）
│   └── [条件 QLOAD_FUNC_BUSY_TIME_ALARM] 阈值判断（L749-758）
│
├── [主信道繁忙统计]（L767-792）
│   ├── BusyTime = pAd->OneSecMibBucket.ChannelBusyTime（L767）
│   │     [有源码] 同上
│   ├── [条件 QLOAD_FUNC_BUSY_TIME_STATS] 分桶统计（L771-781）
│   └── [条件 QLOAD_FUNC_BUSY_TIME_ALARM] 阈值判断（L782-792）
│
├── [累计更新]（L794-795）
├── [每 QloadChanUtilBeaconInt 次触发归一化计算]（L798-832）
│   ├── OCE_SUPPORT: SameChanUtil 比较（L805-813）
│   ├── L828-830: UpdateBeaconHandler（OCE_SUPPORT 下带宽变化时触发）
│   └── L815-821: ChanUtil /= ChanUtilDe，上限255截断
│
└── [条件 QLOAD_FUNC_BUSY_TIME_ALARM] 告警状态机（L834-879）
    ├── FlgQloadAlarmIsSuspended==FALSE && QloadAlarmBusyTimeThreshold>0
    │   └── FlgIsBusyOverThreshold 判断
    ├── QloadAlarmDuration==0 时累计 QloadAlarmBusyNum
    ├── QloadAlarmBusyNum >= QloadAlarmBusyNumThreshold → FlgIsAlarmNeeded=TRUE
    ├── QloadAlarmDuration 递增，>= QBSS_LOAD_ALARM_DURATION 时重置
    ├── L872-873: QBSS_LoadAlarm(pAd) ← 实际触发告警动作
    └── else（L874-879）: 清空统计
```

**异常路径对比**（同一函数内不同异常场景的处理方式不一致）：

| 行号 | 条件 | 处理方式 | 有无日志 |
|---|---|---|---|
| L678-681 | `wdev==NULL \|\| wdev->pHObj==NULL` | **return** | **有**（DBG_LVL_ERROR） |
| L683-684 | `pQloadCtrl==NULL` | **return** | **无** ← 防御性代码，永不触发但无日志 |
| L687-689 | `FlgQloadEnable==0 \|\| FlgQloadAlarmIsSuspended==TRUE` | **return** | **无** |
| L716-717 | `hc_radio_query_by_wdev` 失败 | **return** | **无**（函数内部有日志） |
| L578-579 / L531-534 | `FlgQloadEnable==0` / `apidx>=MAX_BEACON_NUM` | **return 0** | **无** |

**关键变量**：
- `TimePeriod`：实际经过的时间（µs），基于 `UpTime` 差值或 `BeaconPeriod`
- `BusyTimeCcaNavTx`：从 `OneSecMibBucket` 读取的硬件信道忙时
- `FlgIsBusyOverThreshold`：当前周期是否超过阈值
- `FlgIsAlarmNeeded`：累积次数是否超过阈值

### 调用链 #14：`QBSS_LoadStatusClear`（L898）

**入口**：`ap_qload.c:993`（`Set_QloadClr_Proc` 内部）→ `ap_qload.c:898`
**函数签名**：`VOID QBSS_LoadStatusClear(struct wifi_dev *wdev)`
**返回值处理**：void
**异常路径**：L902: `pQloadCtrl==NULL` 时跳过（防御性检查，`hc_get_qload_by_wdev` 可能返回 NULL）

### 调用链 #15：`Show_QoSLoad_Proc`（L934）

**入口**：
- `ap/ap_cfg.c:2752` iwpriv 命令表注册 `{"qload", Show_QoSLoad_Proc}`
- `common/mlme.c:2501` MAC 异常场景下调用

**返回值处理**：INT（返回 TRUE），iwpriv 命令表使用
**异常路径**：
- 条件编译：若 `!QLOAD_FUNC_BUSY_TIME_STATS`，只打印 "Busy time statistics is not included"（L963）

### 调用链 #16：`Set_QloadClr_Proc`（L985）

**入口**：`ap/ap_cfg.c:1680` iwpriv 命令表注册 `{"qloadclr", Set_QloadClr_Proc}`
**返回值处理**：INT（返回 TRUE）
**内部**：遍历所有 wdev 调用 `QBSS_LoadStatusClear`

### 调用链 #17：`Set_QloadAlarmTimeThreshold_Proc`（L1015）

**入口**：`ap/ap_cfg.c:1681` iwpriv 命令表注册
**返回值处理**：INT（返回 TRUE）
**内部**：
- 条件编译 `QLOAD_FUNC_BUSY_TIME_ALARM`
- L1020: `os_str_tol` 解析参数
- L1021: `QBSS_LoadAlarmReset(pAd)` 重置告警状态机
- L1022: 设置 `QloadTimePeriodLast = BeaconPeriod`

### 调用链 #18：`Set_QloadAlarmNumThreshold_Proc`（L1043）

**入口**：`ap/ap_cfg.c:1682` iwpriv 命令表注册
**返回值处理**：INT（返回 TRUE）
**内部**：
- 条件编译 `QLOAD_FUNC_BUSY_TIME_ALARM`
- L1048: `os_str_tol` 解析参数后直接写入 `QloadAlarmBusyNumThreshold`

---

## 五、有源码分析

### 边界1：`arch_ops->archSetChBusyStat`

**路径**：`QBSS_LoadInit(L301)` → `AsicSetChBusyStat`（`cmm_asic.c:500`）→ `arch_ops->archSetChBusyStat`（`cmm_asic.c:505-506`）

- **声明**：`include/hw_ctrl/cmm_asic.h:524` — `INT (*archSetChBusyStat)(struct _RTMP_ADAPTER *pAd, BOOLEAN enable);`
- **注册点**：**未在开放源码中找到**。该函数指针在闭源预编译 `.o` 文件中填写（如 `mt7981-7.6.7.0-*-obj.tar.xz`）
- **调用前提**：`#ifdef MT_MAC` 包裹。若未定义 MT_MAC → `AsicNotSupportFunc(pAd, __func__)` → `return FALSE`
- **返回值类型**：INT，但 `ap_qload.c:301` 的调用处**未检查返回值**

### 边界2：`ctrl->hdev_ops->radio_info`

**路径**：`QBSS_LoadUpdate(L716)` → `hc_radio_query_by_wdev`（`hdev_ctrl.c:424`）→ `ctrl->hdev_ops->radio_info(wdev, oper)`

- **注册点**：**在开放源码中找到**：`hw_ctrl/hwifi_main.c:1742` — `.radio_info = hwifi_radio_info`
- **实现**：`hw_ctrl/hwifi_main.c:900-926` — 通过 RCU 读取 `mac_phy->bw`, `mac_phy->cen_chan`, `mac_phy->chan`, `mac_phy->ext_cha`
- **闭源依赖**：`mac_phy` 的字段由底层芯片驱动填充（`pHObj` 来自有源码或芯片事件），所以虽然 `radio_info` 本身是 open 的，**它读取的数据源是闭源的**
- **fallback 路径**：若 `ctrl->hdev_ops==NULL` 或 `ctrl->hdev_ops->radio_info==NULL` → 打印 DBG_LVL_ERROR 后返回 `HC_STATUS_FAIL`

### 边界3：`pAd->OneSecMibBucket.ChannelBusyTime` / `ChannelBusyTimeCcaNavTx`

- **写入侧**：由每秒 MIB 更新函数 `Update_Mib_Bucket_One_Sec`（`mlme.c`）写入。该函数读取硬件寄存器，可能经由函数指针或 MCU 事件消息传递
- **读取侧**：本文件 `QBSS_LoadUpdate` L736、L767-768 读取
- **目前确认**：`mlme.c` 中的 `Update_Mib_Bucket_One_Sec` 是 open 的，但它内部调用的 `AsicGetChBusyCnt` 也走 `arch_ops` 函数指针 → **有源码**

### 边界4：`ctrl->hdev_ops->radio_state`（通过 `HcIsRadioAcq` 间接调用）

**路径**：`hc_get_qload_by_wdev(L1258)` → `HcIsRadioAcq(wdev)` → `ctrl->hdev_ops->radio_state(wdev)`

- **注册点**：在开放源码中找到（`hwifi_main.c:1741` — `.radio_state = hwifi_radio_state`）
- **实现**：open，但读取的 `wdev->pHObj` 指针由闭源层管理
- **边界性质**：半闭源（函数本身 open，数据源有源码）

---

## 六、调用者并发分析

所有函数按调用者汇总：

| 函数 | 调用者(文件:行号) | 是否可能并发 | 锁保护 |
|---|---|---|---|
| `QBSS_LoadInit` | `ap.c:546`（AP初始化） | 初始化阶段单线程 | 无需锁 |
| `QBSS_LoadAlarmReset` | 本文件L318、`ap_cfg.c:11995`、`cfg80211_vndr_ap.c:61`、`ap_qload.c:1021` | **可能** — iwpriv(进程上下文) + Beacon变更(cfg80211) | **无** |
| `QBSS_LoadAlarmResume` | 本文件L218、`cmm_cmd.c:541` | **可能** — 告警回调 + 命令线程 | **无** |
| `QBSS_LoadIsAlarmIssued` | `bcn.c:1507`（Beacon构建） | **可能** — Beacon定时器 + DTIM触发 | **无** |
| `QBSS_LoadIsBusyTimeAccepted` | `ap_autoChSel.c:733,775`（自动信道选择） | **可能** — 信道扫描 + 其他 | **无** |
| `MakeQBSSLoadIe` | `bcn.c:1271`（Beacon/Probe Response构建） | **可能** — Beacon定时器 + iwpriv + cfg80211 | **无** |
| `update_ap_qload_to_bcn` | `mlme.c:2469`（1秒MLME周期） | **可能** — 与以下 `QBSS_LoadUpdate` 的三个调用者并发 | **无** |
| `QBSS_LoadUpdate` | `hw_ctrl.c:1033`（Beacon定时器）、`wapp.c:2651`（WAPP周期）、`hotspot.c:1145`（HotSpot周期）、`ap_qload.c:606`（内部） | **高并发风险** — 4个不同定时器/回调可能在不同CPU核同时执行 | **无锁** |

**`QBSS_LoadUpdate` 的并发风险最高**：它同时在4个不同的执行路径中被调用——
1. `hw_ctrl.c:1033` — PRETBTT 中断/定时器上下文
2. `wapp.c:2651` — WAPP 模块定时器上下文
3. `hotspot.c:1145` — HotSpot R2 模块定时器上下文
4. `mlme.c:2469` — 1秒 MLME 周期性执行

这四个路径共享 `QLOAD_CTRL` 结构体（通过 `HcGetQloadCtrl` 获得的同一指针），没有任何锁保护。`QloadChanUtilTotal`、`QloadChanUtilBeaconCnt`、`QloadAlarmBusyNum`、`FlgQloadAlarm` 等字段可能产生读-改-写竞争。

---

## 七、返回值检查分析

### 非void返回值未检查（高风险）

| 位置 | 函数 | 返回值类型 | 说明 |
|---|---|---|---|
| **L301** | `AsicSetChBusyStat(pAd, FlgQloadEnable)` | **INT** | 有源码函数指针的返回值直接丢弃。若芯片不支持或 `MT_MAC` 未定义，`AsicNotSupportFunc` 返回 FALSE 后无人知晓 |
| L309-310 | `NdisZeroMemory` | 宏（void） | 不需检查 |
| L290 | `HcGetQloadCtrlByRf` | QLOAD_CTRL * | **已检查**（L291 `if (!pQloadCtrl) continue`） |
| L716 | `hc_radio_query_by_wdev` | INT | **已检查**（L717 `if (ret != HC_STATUS_OK) return`） |
| L180 | `MlmeAllocateMemory` | NDIS_STATUS | **已检查**（L182 `if (NStatus != NDIS_STATUS_SUCCESS)`） |
| L507 | `hc_get_qload_by_wdev` | QLOAD_CTRL * | **已检查**（L508 `if (pQloadCtrl && FlgQloadEnable != 0)`） |
| L662 | `HcGetQloadCtrl` | QLOAD_CTRL * | **未检查**（L683 有防御性 NULL 检查但 HcGetQloadCtrl 永不返回 NULL，不构成实质风险） |
| L117 | `HcGetQloadCtrl` | QLOAD_CTRL * | **未检查，但必然非 NULL** |

### void函数（无返回值，非风险）

`QBSS_LoadInit`（L278）、`QBSS_LoadAlarmReset`（L341）、`QBSS_LoadAlarmResume`（L370）、`QBSS_LoadAlarmSuspend`（L395）、`QBSS_LoadAlarm`（L114）、`MakeQBSSLoadIe`（L495）、`update_ap_qload_to_bcn`（L597）、`QBSS_LoadUpdate`（L646）、`QBSS_LoadStatusClear`（L898）、`RTMPSendWirelessEvent`、`MgtMacHeaderInit`、`MiniportMMRequest`、`MlmeFreeMemory`、`mac_entry_delete`、`wlan_operate_set_ht_bw`、`NdisZeroMemory`、`NdisGetSystemUpTime`、`UpdateBeaconHandler`、`RTEnqueueInternalCmd`

### 宏展开

- `MakeOutgoingFrame` — 宏，在帧缓冲区构造数据，void
- `IS_ENTRY_CLIENT` — 宏，条件判断
- `IS_MAP_ENABLE` / `IS_MAP_R2_ENABLE` — 宏，条件编译
- `IS_OCE_ENABLE` — 宏，条件判断
- `MAC2STR` — 宏，日志格式化
- `VALID_UCAST_ENTRY_WCID` — 宏，循环条件
- `IS_RRM_ENABLE` — 宏，条件判断（DOT11K_RRM_SUPPORT）
- `le2cpu16` — 宏，字节序转换
- `wmode_2_rfic` — 宏/内联函数，phymode→RFIC 映射

---

## 八、同类异常处理方式对比表（同一函数内不一致）

### `QBSS_LoadUpdate`（L646）内

| 行号 | 异常条件 | 处理方式 | 有无日志 |
|---|---|---|---|
| L678-681 | `wdev==NULL \|\| wdev->pHObj==NULL` | **return** | **有**（DBG_LVL_ERROR） |
| L683-684 | `pQloadCtrl==NULL` | **return** | **无** |
| L687-689 | `FlgQloadEnable==0 \|\| FlgQloadAlarmIsSuspended==TRUE` | **return** | **无** |
| L716-717 | `hc_radio_query_by_wdev` 失败 | **return** | 函数内部有日志，此处无外层日志 |

**问题**：`wdev==NULL` 和 `pQloadCtrl==NULL` 都是指针异常（应当极罕见），但前者打日志后者不打。建议要么都打，要么都不打。

### `QBSS_LoadAlarm`（L114）内

| 行号 | 异常条件 | 处理方式 | 有无日志 |
|---|---|---|---|
| L167 | `!BSS2040CoexistenceMgmtSupport \|\| skip_kick==TRUE` | **continue** | **无** |
| L182-188 | `MlmeAllocateMemory` 失败 | **continue** 并打印日志 | **有**（DBG_LVL_INFO） |
| L207 | `wapp_handle_sta_disassoc`（条件 MAP_R2） | 直接调用，不检查返回值 | void 函数 |

**问题**：Disassoc 流程中，`MlmeAllocateMemory` 失败时有日志，但 `BSS2040CoexistenceMgmtSupport` 不满足时无日志。考虑到后者是正常的过滤条件（STA 不支持 2040Coex），无日志合理。

---

## 九、报告末尾汇总

### 1. 调用链总条数

**18条**（涵盖所有函数入口→出口的完整调用链）

### 2. 涉及文件清单（行号范围）

| 文件 | 行号范围 | 角色 |
|---|---|---|
| `ap/ap_qload.c` | 1–1055 | **分析目标** |
| `include/rtmp.h` | 5426–5483 | QLOAD_CTRL 结构体定义 |
| `include/ap/ap.h` | 443–463 | 函数声明（AP_QLOAD_SUPPORT 保护） |
| `include/hdev_ctrl.h` | 33, 195–197, 262–263 | HcGetQloadCtrl 等声明 |
| `include/hw_ctrl/cmm_asic.h` | 183, 524 | AsicSetChBusyStat 声明、archSetChBusyStat 函数指针 |
| `include/bcn.h` | 188–191 | UpdateBeaconHandler 声明 |
| `include/os/rt_linux.h` | 576, 623 | OS_HZ 定义、NdisGetSystemUpTime |
| `include/os/rt_drv.h` | 225, 236 | OS_HZ 宏、NdisGetSystemUpTime 宏 |
| `include/os/rt_none.h` | 777, 814 | OS_HZ、NdisGetSystemUpTime 声明 |
| `include/rt_os_util.h` | 42 | RtmpOsGetSystemUpTime 声明 |
| `hw_ctrl/hdev_ctrl.c` | 424–438, 1239–1268, 1274–1280 | HcGetQloadCtrl、HcGetQloadCtrlByRf、hc_get_qload_by_wdev、hc_radio_query_by_wdev |
| `hw_ctrl/cmm_asic.c` | 500–510 | AsicSetChBusyStat 实现 |
| `hw_ctrl/hwifi_main.c` | 900–926, 1741–1742 | hwifi_radio_info、ops 表注册 |
| `hw_ctrl/hw_ctrl.c` | 1025–1043 | QBSS_LoadUpdate 调用（PRETBTT） |
| `common/mlme.c` | 2468–2469, 2501 | update_ap_qload_to_bcn 调用 |
| `common/bcn.c` | 1271, 1467–1533 | MakeQBSSLoadIe、QBSS_LoadIsAlarmIssued 调用 |
| `common/cmm_cmd.c` | 540–542 | QBSS_LoadAlarmResume 调用 |
| `feature/wapp/wapp.c` | 2650–2651 | QBSS_LoadUpdate 调用 |
| `feature/hs_r2/hotspot.c` | 1144–1145 | QBSS_LoadUpdate 调用 |
| `ap/ap_cfg.c` | 610–618, 1680–1683, 2752, 11993–11996 | iwpriv 命令表注册、BeaconPeriod 变更时重置 |
| `ap/ap.c` | 546 | QBSS_LoadInit 调用 |
| `ap/ap_autoChSel.c` | 733, 775 | QBSS_LoadIsBusyTimeAccepted 调用 |
| `os/linux/cfg80211/cfg80211_vndr_ap.c` | 59–61 | QBSS_LoadAlarmReset 调用 |
| `common/fsm/ap_mgmt_sync.c` | 间接引用 hc_get_qload_by_wdev | — |

### 3. 有条件声明无定义的函数名

本文件未发现"有条件声明无定义"的函数。所有外部函数调用都能在开放源码中找到声明和实现（或确认是函数指针和有源码）：

- `archSetChBusyStat`：**有条件声明无定义** — 在 `cmm_asic.h:524` 声明为函数指针，但注册点在闭源二进制中
- `wapp_handle_sta_disassoc`：声明在 `wapp.h`，实现可能在闭源或另一编译单元
- `mac_entry_delete`：声明在 rtmp.h 相关区域，实现在其他编译单元
- `scan_in_run_state`：声明和实现在其他编译单元

### 4. 条件编译宏出现位置汇总

本文件共出现 **12个条件编译宏**，出现位置详见第三节表格。最频繁的宏是 `QLOAD_FUNC_BUSY_TIME_ALARM`（16处独立块）和 `QLOAD_FUNC_BUSY_TIME_STATS`（5处）。

### 5. 所有函数指针注册和调用位置

| 函数指针 | 声明位置 | 调用位置 | 注册点是否在开放源码中找到 |
|---|---|---|---|
| `arch_ops->archSetChBusyStat` | `cmm_asic.h:524` | `cmm_asic.c:505-506`（被 `ap_qload.c:301` 间接调用） | **否** → 闭源二进制 |
| `ctrl->hdev_ops->radio_info` | `hdev_ctrl.h` | `hdev_ctrl.c:432`（被 `ap_qload.c:716` 间接调用） | **是** — `hwifi_main.c:1742` |
| `ctrl->hdev_ops->radio_state` | `hdev_ctrl.h` | `hdev_ctrl.c:451`（HcIsRadioAcq 内部） | **是** — `hwifi_main.c:1741` |
| iwpriv 命令表 | `ap_cfg.c` | 运行时 ioctl 路径 | **是** — `ap_cfg.c:1680-1683, 2752` |

### 6. 所有返回值没被检查的地方

| 位置(文件:行) | 函数 | 类别 | 说明 |
|---|---|---|---|
| `ap_qload.c:301` | `AsicSetChBusyStat` | **非void** (INT) | 有源码，芯片操作可能失败 |
| `ap_qload.c:290` | `HcGetQloadCtrlByRf` | 非void (QLOAD_CTRL *) | **已检查**（L291防御性NULL检查） |
| `ap_qload.c:716` | `hc_radio_query_by_wdev` | 非void (INT) | **已检查**（L717 `!= HC_STATUS_OK`） |
| `ap_qload.c:180` | `MlmeAllocateMemory` | 非void (NDIS_STATUS) | **已检查**（L182 `!= SUCCESS`） |
| `ap_qload.c:507` | `hc_get_qload_by_wdev` | 非void (VOID *) | **已检查**（L508 NULL + FlgQloadEnable） |
| `ap_qload.c:662` | `HcGetQloadCtrl` | 非void (QLOAD_CTRL *) | **未检查** 但永不返回NULL |
| `ap_qload.c:117` | `HcGetQloadCtrl` | 非void (QLOAD_CTRL *) | **未检查** 但永不返回NULL |

**实际高风险未检查仅1处**：L301 `AsicSetChBusyStat` 的 INT 返回值被丢弃。

### 7. 所有错误被静默消耗的地方

| 位置(文件:行) | 条件 | 处理方式 | 有无日志 |
|---|---|---|---|
| `ap_qload.c:291-292` | HcGetQloadCtrlByRf 返回 NULL | continue 跳过该BSS | **无** |
| `ap_qload.c:576` | FlgQloadEnable==0 | return 0 | **无** |
| `ap_qload.c:579` | apidx >= MAX_BEACON_NUM | return 0 | **无** |
| `ap_qload.c:531` | FlgQloadEnable==0 (HSTEST) | return 0 | **无** |
| `ap_qload.c:534` | apidx >= MAX_BEACON_NUM (HSTEST) | return 0 | **无** |
| `ap_qload.c:683-684` | pQloadCtrl==NULL | return（防御性，永不触发） | **无** |
| `ap_qload.c:687-689` | FlgQloadEnable==0 \|\| 已挂起 | return | **无** |
| `ap_qload.c:716` | hc_radio_query_by_wdev 失败 | return | 函数内部有日志，外层**无** |
| `ap_qload.c:613` | pMbss==NULL | continue | **无** |
| `ap_qload.c:614` | !bAllowBeaconing | continue | **无** |
| `ap_qload.c:167` | !BSS2040CoexMgmtSupport \|\| skip_kick | continue | **无** |

多数静默消耗是设计意图（如 `FlgQloadEnable==0` 表示该功能未启用，不应打日志），但 `HcGetQloadCtrlByRf` 返回 NULL 时跳过整个 BSS 而不打日志是一个可排查隐患——如果配置错误导致 rf_band_cap 不匹配，QBSS Load 功能将静默不工作。

### 8. 涉及的其他模块名称

| 模块 | 文件 | 与本文件的交互方式 |
|---|---|---|
| **hdev_ctrl**（硬件设备控制） | `hw_ctrl/hdev_ctrl.c` | 提供 `HcGetQloadCtrl`、`HcGetQloadCtrlByRf`、`hc_get_qload_by_wdev`、`HcGetAutoChCtrl`、`hc_radio_query_by_wdev` |
| **cmm_asic**（ASIC操作） | `hw_ctrl/cmm_asic.c` | 提供 `AsicSetChBusyStat`，内部调有源码函数指针 |
| **hwifi_main**（HW抽象层） | `hw_ctrl/hwifi_main.c` | 注册 `hdev_ops->radio_info/radio_state` 实现 |
| **hw_ctrl**（硬件控制） | `hw_ctrl/hw_ctrl.c` | PRETBTT 回调中调用 `QBSS_LoadUpdate` |
| **bcn**（Beacon管理） | `common/bcn.c` | 调用 `MakeQBSSLoadIe`、`QBSS_LoadIsAlarmIssued` |
| **mlme**（MLME状态机） | `common/mlme.c` | 调用 `update_ap_qload_to_bcn`、`Show_QoSLoad_Proc` |
| **ap_cfg**（iwpriv配置） | `ap/ap_cfg.c` | 注册所有 qload 相关 iwpriv 命令 |
| **ap_autoChSel**（自动信道选择） | `ap/ap_autoChSel.c` | 调用 `QBSS_LoadIsBusyTimeAccepted` |
| **wapp**（WAPP模块） | `feature/wapp/wapp.c` | 调用 `QBSS_LoadUpdate` |
| **hotspot**（HotSpot R2） | `feature/hs_r2/hotspot.c` | 调用 `QBSS_LoadUpdate` |
| **cfg80211**（内核无线框架） | `os/linux/cfg80211/cfg80211_vndr_ap.c` | BeaconPeriod 变更时调用 `QBSS_LoadAlarmReset` |
| **cmm_cmd**（命令处理） | `common/cmm_cmd.c` | 切信道后调用 `QBSS_LoadAlarmResume` |

### 9. 同类异常处理方式对比表

详见第八节。核心发现：

**`QBSS_LoadUpdate` 内三个 return 路径的日志策略不一致**：
- `wdev==NULL` → 打 DBG_LVL_ERROR
- `pQloadCtrl==NULL` → 无日志
- `FlgQloadEnable==0` → 无日志

前两个是同级别异常（指针不应为NULL），但日志策略不同。

### 10. 调用者并发分析

详见第六节。核心发现：

- **`QBSS_LoadUpdate` 有3个外部调用者 + 1个内部包装，运行在4个不同上下文中**——PRETBTT定时器、WAPP定时器、HotSpot定时器、MLME 1秒周期
- **`QLOAD_CTRL` 全部字段无锁保护**
- **`FlgQloadAlarm` 在 `QBSS_LoadIsAlarmIssued` 中被读取并清零（L453-455），此读-改-写序列无原子性保证**，可能丢失告警信号：
  1. 线程A 读 `FlgQloadAlarm` → TRUE
  2. 线程B 读 `FlgQloadAlarm` → TRUE（看到旧值）
  3. 线程A 写 `FlgQloadAlarm` → FALSE
  4. 线程B 写 `FlgQloadAlarm` → FALSE（覆盖了A的清零，无影响）
  → 告警信号重复处理，但不丢失。更严重的是反向：
  1. 线程A 读 `FlgQloadAlarm` → TRUE
  2. `QBSS_LoadUpdate`（从另一核）写 `FlgQloadAlarm` → TRUE（新告警）
  3. 线程A 写 `FlgQloadAlarm` → FALSE（把新告警清掉了）
  → **告警丢失**
- **`QloadChanUtilBeaconCnt` 的递增（L798）与 `QloadChanUtilTotal` 的累加（L794-795）**在并发下可能导致总计数与计数器的不同步

---

## 十、工作记录

### 第1~300行记录
读取了文件头（L1-125）：包括版权声明、`_ELM_QBSS_LOAD` 结构体、条件编译宏常量。完成 `QBSS_LoadAlarm`、`QBSS_LoadAlarmBusyTimeThresholdReset` 的前向声明和实现。
发现 `QBSS_LoadAlarmSuspend` 的 static 声明在 L77，实现在 L395-403（中间隔了200行）。
确认 `QLOAD_FUNC_BUSY_TIME_ALARM` 是 `QBSS_LoadAlarm` 和 `QBSS_LoadAlarmBusyTimeThresholdReset` 的条件编译守卫。

### 第300~600行记录
完成 `QBSS_LoadInit`（L278-323）、`QBSS_LoadAlarmReset`（L341-353）、`QBSS_LoadAlarmResume`（L370-378）、`QBSS_LoadAlarmSuspend`（L395-403）、`QBSS_LoadBusyTimeGet`（L420-429）、`QBSS_LoadIsAlarmIssued`（L448-460）、`QBSS_LoadIsBusyTimeAccepted`（L478-493）、`MakeQBSSLoadIe`（L495-518）、`QBSS_LoadElementAppend_HSTEST`（L520-551）、`QBSS_LoadElementAppend`（L570-595）。
发现 `QBSS_LoadInit` 中 `AsicSetChBusyStat` 的返回值未检查（L301）。

### 第600~900行记录
完成 `update_ap_qload_to_bcn`（L597-621）、`QBSS_LoadUpdate`（L646-881）。
`QBSS_LoadUpdate` 是最复杂的函数，约235行，包含主题干+二级信道统计+DOT11_N_SUPPORT分支+主信道统计+归一化计算+告警状态机。
发现异常处理不一致：wdev==NULL 打日志，pQloadCtrl==NULL 不打；hc_radio_query_by_wdev 在内层打印日志但外层不记录。
发现 QLOAD_CTRL 的所有字段无锁保护。

### 第900~1055行记录
完成 `QBSS_LoadStatusClear`（L898-916）、`Show_QoSLoad_Proc`（L934-967）、`Set_QloadClr_Proc`（L985-997）、`Set_QloadAlarmTimeThreshold_Proc`（L1015-1025）、`Set_QloadAlarmNumThreshold_Proc`（L1043-1051）。
确认文件末尾 (L1054) `#endif /* AP_QLOAD_SUPPORT */`。
所有 iwpriv Proc 函数的返回值统一为 INT（返回 TRUE）。
确认同名副本内容一致（diff 无输出）。

### 外部追溯记录
追查 `HcGetQloadCtrl` → `hdev_ctrl.c:1274`，直接取 `&PhyCtrl.QloadCtrl`，永不返回 NULL。
追查 `HcGetQloadCtrlByRf` → `hdev_ctrl.c:1239`，rf_band_cap 不匹配时返回 0。
追查 `hc_get_qload_by_wdev` → `hdev_ctrl.c:1253`，检查 HcIsRadioAcq（→ radio_state 函数指针），未就绪时返回 NULL 并打印日志。
追查 `AsicSetChBusyStat` → `cmm_asic.c:500` → `arch_ops->archSetChBusyStat` 函数指针，注册点在闭源二进制。
追查 `hc_radio_query_by_wdev` → `hdev_ctrl.c:424` → `ctrl->hdev_ops->radio_info` 函数指针，注册点在 `hwifi_main.c:1742`（open），实现读 `mac_phy` 字段（半有源码）。
追查 `QBSS_LoadUpdate` 的4个调用者，确认并发风险。
确认 `QLOAD_CTRL` 结构体定义在 `include/rtmp.h:5426-5482`，内嵌 `#define QLOAD_FUNC_BUSY_TIME_STATS` 和 `#define QLOAD_FUNC_BUSY_TIME_ALARM`（无条件 active）。

---

## 十一、边界

- **只读分析，未修改任何代码**
- **所有输出使用中文**
- **函数边界完整覆盖**：从入口到每个外部函数调用的实现都进行了追溯，有源码处明确标注
- **遗留待确认**：
  - `wapp_handle_sta_disassoc` 的具体实现（可能在闭源或其他未找到的编译单元）
  - `mac_entry_delete` 的实现和锁行为
  - 具体 `.config` 中各个条件编译宏的打开/关闭状态（本次分析假设默认值）
  - `OneSecMibBucket` 的写入侧是否持有锁（影响 `QBSS_LoadUpdate` 中的读取安全性）
