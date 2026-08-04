# 追溯报告：`ap_qload.c`——QBSS Load 元素生成与信道忙时报警

- **源文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
- **总行数**: 1055
- **守卫宏**: `AP_QLOAD_SUPPORT`（整个文件在 `#ifdef AP_QLOAD_SUPPORT ... #endif` 中）
- **依赖头文件**: `rt_config.h`（第 29 行）
- **当前配置状态**: 需查看 `.config` 确认 `CONFIG_AP_QLOAD_SUPPORT` 是否 y

---

## 一、文件结构总览

| 函数名 | 行号范围 | 可见性 | 守卫宏 |
|---|---|---|---|
| `QBSS_LoadAlarmSuspend` (声明) | 77-78 | static | 无条件 |
| `QBSS_LoadAlarm` (声明) | 82-83 | static | `QLOAD_FUNC_BUSY_TIME_ALARM` |
| `QBSS_LoadAlarmBusyTimeThresholdReset` (声明) | 84-87 | static | `QLOAD_FUNC_BUSY_TIME_ALARM` |
| `QBSS_LoadAlarm` (定义) | 114-230 | static | `QLOAD_FUNC_BUSY_TIME_ALARM` |
| `QBSS_LoadAlarmBusyTimeThresholdReset` (定义) | 249-259 | static | `QLOAD_FUNC_BUSY_TIME_ALARM` |
| `QBSS_LoadInit` | 278-323 | 全局 | 无条件（在 `AP_QLOAD_SUPPORT` 内） |
| `QBSS_LoadAlarmReset` | 341-353 | 全局 | 无条件 |
| `QBSS_LoadAlarmResume` | 370-378 | 全局 | 无条件 |
| `QBSS_LoadAlarmSuspend` (定义) | 395-403 | static | 无条件 |
| `QBSS_LoadBusyTimeGet` | 420-429 | 全局 | 无条件 |
| `QBSS_LoadIsAlarmIssued` | 448-460 | 全局 | 无条件 |
| `QBSS_LoadIsBusyTimeAccepted` | 478-493 | 全局 | 无条件 |
| `MakeQBSSLoadIe` | 495-518 | 全局 | 无条件 |
| `QBSS_LoadElementAppend_HSTEST` | 521-550 | 全局 | `CONFIG_HOTSPOT_R2` |
| `QBSS_LoadElementAppend` | 570-595 | 全局 | 无条件 |
| `update_ap_qload_to_bcn` | 597-621 | 全局 | 无条件 |
| `QBSS_LoadUpdate` | 646-881 | 全局 | 无条件 |
| `QBSS_LoadStatusClear` | 898-916 | 全局 | 无条件 |
| `Show_QoSLoad_Proc` | 934-967 | 全局 | 无条件 |
| `Set_QloadClr_Proc` | 985-997 | 全局 | 无条件 |
| `Set_QloadAlarmTimeThreshold_Proc` | 1015-1025 | 全局 | 无条件 |
| `Set_QloadAlarmNumThreshold_Proc` | 1043-1051 | 全局 | 无条件 |

---

## 二、数据结构

### 2.1 `struct _ELM_QBSS_LOAD`（第 33-56 行）

```c
struct GNU_PACKED _ELM_QBSS_LOAD {
    UINT8  ElementId;        // = 11 (ELM_QBSS_LOAD_ID)
    UINT8  Length;           // = 5  (ELM_QBSS_LOAD_LEN)
    UINT16 StationCount;     // STA 计数
    UINT8  ChanUtil;         // 信道利用率（归一化到 255）
    UINT16 AvalAdmCap;       // 剩余可用介质时间（32us 周期单位）
};
```

- 常量 `ELM_QBSS_LOAD_ID  = 11`（第 58 行）
- 常量 `ELM_QBSS_LOAD_LEN = 5`（第 59 行）

### 2.2 `QLOAD_CTRL`（在 `include/rtmp.h:5426-5482` 定义）

```c
typedef struct _QLOAD_CTRL {
    UINT8  FlgQloadEnable;                     // 1=任意 BSS 启用了 WMM
    ULONG  QloadUpTimeLast;                    // 上次 UpTime
    UINT8  QloadChanUtil;                      // 最近 QBSS Load（主信道，µs）
    UINT8  QloadChanUtilCcaNavTx;              // 最近 QBSS Load（含 CCA/NAV/Tx）
    UINT32 QloadChanUtilTotal;                 // 累计主信道忙时（µs）
    UINT32 QloadChanUtilTotalCcaNavTx;         // 累计含 CCA/NAV/Tx 忙时（µs）
    UINT8  QloadChanUtilBeaconCnt;             // 当前 Beacon 计数（1-100）
    UINT8  QloadChanUtilBeaconInt;             // 更新间隔（1-100，默认 5）
    UINT32 QloadLatestChannelBusyTimePri;
    UINT32 QloadLatestChannelBusyTimeSec;

    // --- QLOAD_FUNC_BUSY_TIME_STATS 段 ---
    //   → 当前配置中该宏在 rtmp.h:5449 **无条件定义**为 active
    #define QLOAD_FUNC_BUSY_TIME_STATS
    #define QLOAD_BUSY_INTERVALS  20
    UINT32 QloadBusyCountPri[20];
    UINT32 QloadBusyCountSec[20];

    // --- QLOAD_FUNC_BUSY_TIME_ALARM 段 ---
    //   → 当前配置中该宏在 rtmp.h:5453 **无条件定义**为 active
    #define QLOAD_FUNC_BUSY_TIME_ALARM
    #define QLOAD_DOES_ALARM_OCCUR(pAd)   (HcGetQloadCtrl(pAd)->FlgQloadAlarmIsSuspended == TRUE)
    #define QLOAD_ALARM_EVER_OCCUR(pAd)   (HcGetQloadCtrl(pAd)->QloadAlarmNumber > 0)
    BOOLEAN FlgQloadAlarmIsSuspended;
    UINT8   QloadAlarmBusyTimeThreshold;       // 时间阈值（%）
    UINT8   QloadAlarmBusyNumThreshold;        // 连续次数阈值
    UINT8   QloadAlarmBusyNum;
    UINT8   QloadAlarmDuration;                // TBTT 单位
    UINT32  QloadAlarmNumber;
    BOOLEAN FlgQloadAlarm;
    UINT32  QloadTimePeriodLast;
    UINT32  QloadBusyTimeThreshold;
} QLOAD_CTRL;
```

**关键说明**: `QLOAD_FUNC_BUSY_TIME_STATS` 和 `QLOAD_FUNC_BUSY_TIME_ALARM` 两个宏在 `rtmp.h` 的 struct 定义体内部被无条件 `#define`（第 5449、5453 行）。这意味着无论外部 `.config` 如何配置，这两个功能在代码编译时始终是 active 的。但 `QBSS_LOAD_ALRAM_BUSY_TIME_THRESHOLD` 默认值为 0（第 70 行），所以报警机制默认被禁用，需通过 `iwpriv` 命令开启。

### 2.3 访问器函数（位于 `hw_ctrl/hdev_ctrl.c`）

- **`HcGetQloadCtrl(pAd)`**（L1274-1280）: 直接返回 `pHwResource->PhyCtrl.QloadCtrl` 的指针。永不返回 NULL。
- **`HcGetQloadCtrlByRf(pAd, RfIC)`**（L1239-1248）: 按 RF IC 位掩码选择 PhyCtrl；匹配时返回 `&pHwResource->PhyCtrl.QloadCtrl`，不匹配时返回 0 (NULL)。
- **`hc_get_qload_by_wdev(wdev)`**（L1253-1263+）: 通过 `wdev` 检查 radio 是否已获取，再返回对应的 QLOAD_CTRL。可能返回 NULL。

---

## 三、完整调用链追溯

### 调用链 1：初始化入口 `QBSS_LoadInit`

```
ap.c:546  (AP 初始化流程)
  → QBSS_LoadInit(pAd)                          [ap_qload.c:278]
    ├── 遍历所有 BSS（IdBss < BssidNum && IdBss < MAX_BEACON_NUM）
    ├── 条件: wdev.bWmmCapable || (DOT11K_RRM_SUPPORT 且 IS_RRM_ENABLE)
    ├── → HcGetQloadCtrlByRf(pAd, wmode_2_rfic(...))  [hdev_ctrl.c:1239]
    │      返回 &HwResourceCfg.PhyCtrl.QloadCtrl 或 NULL
    ├── 跳过: pQloadCtrl==NULL 或 FlgQloadEnable==TRUE
    ├── 设置: FlgQloadEnable=TRUE, QloadChanUtilBeaconInt=5
    ├── → AsicSetChBusyStat(pAd, TRUE)            ← 有源码！ASIC 寄存器写
    ├── 清 0: QloadChanUtilTotal, QloadChanUtilTotalCcaNavTx, QloadUpTimeLast
    ├── [QLOAD_FUNC_BUSY_TIME_STATS]: NdisZeroMemory 清统计数组      ← active
    └── [QLOAD_FUNC_BUSY_TIME_ALARM]: 设阈值默认值 → QBSS_LoadAlarmReset
         → QBSS_LoadAlarmReset(pAd)                [ap_qload.c:341]
              ├── FlgQloadAlarm=FALSE, QloadAlarmDuration=0
              ├── QloadAlarmNumber=0, FlgQloadAlarmIsSuspended=FALSE
              └── → QBSS_LoadAlarmBusyTimeThresholdReset(pAd, BeaconPeriod)
                      [ap_qload.c:249]  ← static，QLOAD_FUNC_BUSY_TIME_ALARM 内
                       计算: QloadBusyTimeThreshold = BeaconPeriod * Threshold% * 1024 (µs)
```

**返回值**: `VOID`，无返回值检查。
**异常路径**:
- 若所有 BSS 都未启用 WMM 且未启用 RRM，则不执行任何初始化（函数静默返回）。
- `HcGetQloadCtrlByRf` 可能返回 NULL，此时 `continue`跳过。
- `AsicSetChBusyStat` → 闭源，无错误检查。

---

### 调用链 2：周期性信道利用率更新 `update_ap_qload_to_bcn`

```
mlme.c:2469  (每秒 MlmePeriodicExec 中的 Mib_Bucket 更新)
  → update_ap_qload_to_bcn(pAd)                  [ap_qload.c:597]
    ├── NdisGetSystemUpTime(&UpTime)              ← 内核时间 API
    ├── → QBSS_LoadUpdate(pAd, UpTime)             [ap_qload.c:646]
    │      （参见调用链 3 详细分析）
    └── 条件: (Mlme.OneSecPeriodicRound % QloadChanUtilBeaconInt) == 0
         遍历所有 BSS:
           → UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG))
              ← 有源码！触发 Beacon 重新组装
```

**还有两个调用者也直接调 `QBSS_LoadUpdate`**:
1. `wapp.c:2651` — WAPP 模块的 1 秒定时器中也直接调 `QBSS_LoadUpdate`
2. `hw_ctrl.c:1033` — `AP_QLOAD_SUPPORT` 中 1 秒定时器也直接调 `QBSS_LoadUpdate`

**返回值**: `update_ap_qload_to_bcn` 返回 VOID，无返回值检查。
**注意**: `QloadChanUtilBeaconInt` 默认值为 5，所以并非每秒都触发 Beacon 更新——只有 `OneSecPeriodicRound % 5 == 0` 时才触发。

---

### 调用链 3：核心忙时计算 `QBSS_LoadUpdate`

```
QBSS_LoadUpdate(pAd, UpTime)                     [ap_qload.c:646]
  ├── 局部变量: ChanUtilNu, ChanUtilNuCcaNavTx, ChanUtilDe
  ├── BusyTime=0, BusyTimeCcaNavTx=0, TimePeriod=BeaconPeriod
  ├── [QLOAD_FUNC_BUSY_TIME_ALARM]: FlgIsBusyOverThreshold=FALSE, FlgIsAlarmNeeded=FALSE
  ├── [OCE_SUPPORT]: SameChanUtil=TRUE
  │
  ├── 找一个有效的 wdev（pHObj != NULL）
  │   └── 找不到则打印错误并 return
  │
  ├── NULL 检查: if (!pQloadCtrl) return;       ← 防御性检查
  │
  ├── 启用检查: FlgQloadEnable==0 或 FlgQloadAlarmIsSuspended==TRUE → return
  │
  ├── 重新计算 TimePeriod（非 TBTT 调用时）:
  │   └── 若 UpTime > 0 且与上次不同:
  │         TimePeriod = (UpTime - last) * 1000 / OS_HZ  (µs)
  │         [QLOAD_FUNC_BUSY_TIME_ALARM]:
  │           若 TimePeriod != last → QBSS_LoadAlarmBusyTimeThresholdReset(pAd, TimePeriod)
  │
  ├── 更新 QloadUpTimeLast = UpTime
  │
  ├── [DOT11_N_SUPPORT]:
  │   ├── hc_radio_query_by_wdev(wdev, &oper)   ← 有源码！
  │   │   → 失败 return（返回值检查: != HC_STATUS_OK 则 return）
  │   ├── 条件: 非 20MHz-only（ext_cha != 0 && ht_bw != 0）且（可选）不在 offchannel 扫描中
  │   │   ├── [ACS_CTCC_SUPPORT]: 检查 AutoChSel 状态
  │   │   ├── BusyTimeCcaNavTx = OneSecMibBucket.ChannelBusyTimeCcaNavTx ← MIB 硬件统计
  │   │   ├── 更新 QloadLatestChannelBusyTimeSec
  │   │   ├── [QLOAD_FUNC_BUSY_TIME_STATS]:
  │   │   │     将 BusyTimeCcaNavTx 折算到 QLOAD_BUSY_INTERVALS 并统计 QloadBusyCountSec[]
  │   │   └── [QLOAD_FUNC_BUSY_TIME_ALARM]:
  │   │         若未 suspend 且阈值 >0:
  │   │           若 BusyTimeCcaNavTx >= QloadBusyTimeThreshold → FlgIsBusyOverThreshold=TRUE
  │   └── （无 DOT11_N_SUPPORT 时跳过整个块 → 不读取辅信道忙时）
  │
  ├── 主信道忙时（无论 DOT11_N_SUPPORT 都执行）:
  │   ├── BusyTime   = OneSecMibBucket.ChannelBusyTime
  │   ├── BusyTimeCcaNavTx = OneSecMibBucket.ChannelBusyTimeCcaNavTx
  │   ├── 更新 QloadLatestChannelBusyTimePri
  │   ├── [QLOAD_FUNC_BUSY_TIME_STATS]:
  │   │     折算并统计 QloadBusyCountPri[]
  │   └── [QLOAD_FUNC_BUSY_TIME_ALARM]:
  │         与辅信道相同逻辑设置 FlgIsBusyOverThreshold
  │
  ├── 累计:
  │   ├── QloadChanUtilTotal        += BusyTime
  │   └── QloadChanUtilTotalCcaNavTx += BusyTimeCcaNavTx
  │
  ├── 更新信道利用率（每 QloadChanUtilBeaconInt 次触发）:
  │   ├── QloadChanUtilBeaconCnt++
  │   ├── 若 >= QloadChanUtilBeaconInt:
  │   │     ChanUtilNu   = total * 255
  │   │     ChanUtilNuCcaNavTx = totalCcaNavTx * 255
  │   │     ChanUtilDe   = QloadChanUtilBeaconInt * 1000000 (→ µs)
  │   │     [OCE_SUPPORT]: 若 ChanUtil 变化则 SameChanUtil=FALSE
  │   │     计算 QloadChanUtil       = ChanUtilNu     / ChanUtilDe（上限 255）
  │   │     计算 QloadChanUtilCcaNavTx = ChanUtilNuCcaNavTx / ChanUtilDe（上限 255）
  │   │     重置累计变量
  │   │     [OCE_SUPPORT]: 若 OCE 启用且 utilization 变化 → UpdateBeaconHandler
  │   └── （未达到间隔时跳过）
  │
  └── [QLOAD_FUNC_BUSY_TIME_ALARM]:
      ├── 若未 suspend 且阈值 >0:
      │   ├── 若 FlgIsBusyOverThreshold==TRUE:
      │   │     ├── 若 QloadAlarmDuration==0（上次报警已结束）:
      │   │     │     QloadAlarmBusyNum++
      │   │     │     若 >= QloadAlarmBusyNumThreshold → FlgIsAlarmNeeded=TRUE, Duration++
      │   │     └── 若 Duration>0 → Duration 递增，到 QBSS_LOAD_ALARM_DURATION(100) 后复位
      │   └── 否则 → QloadAlarmBusyNum=0
      ├── 若 FlgIsAlarmNeeded==TRUE:
      │   → QBSS_LoadAlarm(pAd)                    [ap_qload.c:114]
      └── 否则（suspend 或阈值=0）:
            清 0: QloadAlarmBusyNum, Duration, FlgQloadAlarm
```

**返回值**: VOID，不返回错误码。
**异常路径**:
- `wdev==NULL` 或 `wdev->pHObj==NULL`: 打印 `"wdev is NULL"` 错误日志后 return。
- `pQloadCtrl==NULL`: 直接 return。
- `FlgQloadEnable==0` 或 `FlgQloadAlarmIsSuspended==TRUE`: 直接 return。
- `hc_radio_query_by_wdev` 失败: 直接 return（不读取辅信道，但仍会执行主信道部分）。
- `OneSecMibBucket` 数据来源为硬件统计寄存器（有源码），其值为 0 或异常时不会报错。

---

### 调用链 4：报警动作 `QBSS_LoadAlarm`（static，`QLOAD_FUNC_BUSY_TIME_ALARM`）

```
QBSS_LoadAlarm(pAd)                               [ap_qload.c:114]
  ├── pQloadCtrl = HcGetQloadCtrl(pAd)
  ├── 暂停报警: QBSS_LoadAlarmSuspend(pAd)         [ap_qload.c:395]
  │     → FlgQloadAlarmIsSuspended = TRUE
  ├── QloadAlarmNumber++
  ├── [SW_CONNECT_SUPPORT]: skip_kick = hc_is_sw_sta_enable(pAd) ? TRUE : FALSE
  │
  ├── [DOT11_N_SUPPORT][DOT11N_DRAFT3]:
  │   遍历所有 BSS:
  │     获取 wdev，检查 op_ext_cha 和 ht_bw
  │     条件: ext_cha!=0 && ht_bw!=HT_BW_20 && 2.4GHz
  │   → 踢掉不支持 2040 Coexistence 的 STA:
  │       遍历 MacTab:
  │         对每个关联的非 SW_STA 客户端:
  │           若 BSS2040CoexistenceMgmtSupport 不成立且未 skip_kick:
  │             → RTMPSendWirelessEvent(pAd, IW_AGEOUT_EVENT_FLAG, ...)  ← 有源码
  │             → MlmeAllocateMemory(pAd, &pOutBuffer)   ← 有源码
  │                 失败: 打印日志 → continue
  │             → MgtMacHeaderInit → MakeOutgoingFrame → MiniportMMRequest
  │             → MlmeFreeMemory
  │             → [MAP_R2]: wapp_handle_sta_disassoc ← 有源码
  │             → mac_entry_delete(pAd, pEntry, TRUE)   ← 有源码
  │       设 HT_BW_20, EXTCHA_NONE
  │       标记 FlgQloadAlarm=TRUE
  │       → QBSS_LoadAlarmResume(pAd)                  [ap_qload.c:370]
  │           → FlgQloadAlarmIsSuspended = FALSE
  └── else（已在 20MHz → 切换信道）:
        → RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, &i, sizeof(UCHAR))
           ← 有源码！队列内部命令请求信道重扫描
```

**返回值**: VOID。
**异常路径**:
- `MlmeAllocateMemory` 失败 → 打印日志后 `continue`（跳过该 STA 的解关联）。
- 信道切换命令 (`RTEnqueueInternalCmd`) 无返回值检查——队列满时命令被静默丢弃。
- 当 `DOT11N_DRAFT3` 未定义时，始终走 else 分支 → 仅切换信道。

---

### 调用链 5：Beacon 帧中插入 QBSS Load IE

```
bcn.c:1271  (Beacon 组装流程)
  → MakeQBSSLoadIe(pAd, wdev, pMbss, apidx, &FrameLen, pFrame)  [ap_qload.c:495]
    ├── pQloadCtrl = hc_get_qload_by_wdev(wdev)      [hdev_ctrl.c:1253]
    │     ← 可能返回 NULL
    ├── if (pQloadCtrl && FlgQloadEnable != 0) {
    │   [CONFIG_HOTSPOT_R2]:
    │     若 QLoadTestEnable==1:
    │       → QBSS_LoadElementAppend_HSTEST(pAd, buf, apidx)   [ap_qload.c:521]
    │     否则:
    │       → QBSS_LoadElementAppend(pAd, buf, pQloadCtrl, apidx) [ap_qload.c:570]
    └── }
      *pFrameLen = FrameLen  ← 总是写回，即使未追加任何数据
```

**QBSS_LoadElementAppend** (L570-595):
- 检查: `FlgQloadEnable==0` → 返回 0
- 检查: `apidx >= MAX_BEACON_NUM` → 返回 0
- 填入: ElementId=11, Length=5, StationCount=le2cpu16(MBSSID[apidx].StaCount)
- 填入: ChanUtil = pQloadCtrl->QloadChanUtilCcaNavTx（含 CCA/NAV/Tx 的利用率）
- 填入: AvalAdmCap = 0x7a12（对应 1 秒）
- `MakeOutgoingFrame` ← 有源码

**QBSS_LoadElementAppend_HSTEST** (L521-550, `CONFIG_HOTSPOT_R2`):
- 检查: `FlgQloadEnable==0` → 返回 0
- 检查: `apidx >= MAX_BEACON_NUM` → 返回 0
- 填入: StationCount 来自 `HotSpotCtrl.QLoadStaCnt`（测试用）
- 填入: ChanUtil 来自 `HotSpotCtrl.QLoadCU`（测试用）
- 填入: AvalAdmCap = 0xffff（1 秒）
- `MakeOutgoingFrame` ← 有源码

**返回值处理**: 两者的返回值（追加的 Element 长度）由调用者累加到 `FrameLen` 中。调用者未检查返回值含义——0 表示未追加，非 0 表示成功。该值被加到帧指针偏移量中，若意外为 0 则 Beacon 帧长度不增长。

---

### 调用链 6：报警状态查询 `QBSS_LoadIsAlarmIssued`

```
bcn.c:1507  (Beacon 发送前的 2040 Coexistence 检查)
  → FlgQloadIsAlarmIssued = QBSS_LoadIsAlarmIssued(pAd)  [ap_qload.c:448]
    ├── [QLOAD_FUNC_BUSY_TIME_ALARM]:
    │   ├── 读取 FlgQloadAlarm 当前值
    │   ├── 清零 FlgQloadAlarm（读后清除）
    │   └── 返回原值
    └── [!QLOAD_FUNC_BUSY_TIME_ALARM]: 返回 FALSE ← 该分支不会编译到（宏在 rtmp.h 无条件定义）
```

**返回值被调用者使用**: `bcn.c` 中用于 2040 BSS Coexistence 决策逻辑的一部分。

---

### 调用链 7：忙时容忍度检查 `QBSS_LoadIsBusyTimeAccepted`

```
ap_autoChSel.c:733,775（自动信道选择扫描）
  → QBSS_LoadIsBusyTimeAccepted(pAd, chanbusytime[ch])  [ap_qload.c:478]
    ├── [QLOAD_FUNC_BUSY_TIME_ALARM]:
    │   ├── 若 QloadAlarmBusyTimeThreshold==0 → return TRUE（阈值=0 表示禁用）
    │   └── 若 BusyTime >= QloadBusyTimeThreshold → return FALSE（不推荐此信道）
    └── [!QLOAD_FUNC_BUSY_TIME_ALARM]: return TRUE（始终接受）
```

**返回值处理**: 调用者在 `ap_autoChSel.c` 中检查返回值 `==FALSE` 时 `continue`（跳过该信道）。这是一个正确的错误处理模式。

---

### 调用链 8：忙时平均值获取 `QBSS_LoadBusyTimeGet`

```
仅声明（ap.h:449），本仓库可见源码中 **无任何调用者**。
→ 推测：此函数通过 EXPORT_SYMBOL 导出给外部 ko 使用（有源码）。
  ├── 若 QloadChanUtilBeaconCnt==0 → 返回 QloadChanUtilTotal（累计值）
  └── 否则 → 返回 QloadChanUtilTotal / QloadChanUtilBeaconCnt（平均值）
```

---

### 调用链 9：状态清除 `QBSS_LoadStatusClear`

```
ap_qload.c:993（Set_QloadClr_Proc 内部）
  → QBSS_LoadStatusClear(wdev)                     [ap_qload.c:898]
    ├── pQloadCtrl = hc_get_qload_by_wdev(wdev)
    ├── if (pQloadCtrl) {
    │   [QLOAD_FUNC_BUSY_TIME_STATS]: NdisZeroMemory 清统计数组
    │   [QLOAD_FUNC_BUSY_TIME_ALARM]: 清 QloadChanUtilTotal, TotalCcaNavTx,
    │                                   FlgQloadAlarm, QloadAlarmBusyNum
    └── }
```

**返回值**: VOID。
**异常路径**: `hc_get_qload_by_wdev` 可能返回 NULL→跳过清除，静默处理。

---

### 调用链 10：iwpriv 命令注册

注册表在 `ap_cfg.c`:

| iwpriv 命令 | 处理函数 | 行号 | 守卫宏 |
|---|---|---|---|
| `qload` (show) | `Show_QoSLoad_Proc` | ap_cfg.c:2752 | `AP_QLOAD_SUPPORT` |
| `qloadclr` | `Set_QloadClr_Proc` | ap_cfg.c:1680 | `AP_QLOAD_SUPPORT` |
| `qloadalarmtimethres` | `Set_QloadAlarmTimeThreshold_Proc` | ap_cfg.c:1681 | `AP_QLOAD_SUPPORT` |
| `qloadalarmnumthres` | `Set_QloadAlarmNumThreshold_Proc` | ap_cfg.c:1682 | `AP_QLOAD_SUPPORT` |
| `qload_bss` | `Set_Qload_Bss` | ap_cfg.c:2174 | `HOSTAPD_HS_R2_SUPPORT` |

**`Set_QloadAlarmTimeThreshold_Proc`** (L1015-1025):
- `[QLOAD_FUNC_BUSY_TIME_ALARM]`: 解析整数参数 → 设 `QloadAlarmBusyTimeThreshold` → `QBSS_LoadAlarmReset(pAd)` → 设 `QloadTimePeriodLast=BeaconPeriod`
- `[!QLOAD_FUNC_BUSY_TIME_ALARM]`: 空操作，返回 TRUE
- **总是返回 TRUE**，即使宏未启用——用户不会收到错误反馈。

**`Set_QloadAlarmNumThreshold_Proc`** (L1043-1051):
- `[QLOAD_FUNC_BUSY_TIME_ALARM]`: 解析整数 → 设 `QloadAlarmBusyNumThreshold`
- `[!QLOAD_FUNC_BUSY_TIME_ALARM]`: 空操作，返回 TRUE

**`Show_QoSLoad_Proc`** (L934-967):
- `[QLOAD_FUNC_BUSY_TIME_STATS]`: 打印 QloadBusyCountPri[] 和 QloadBusyCountSec[] 的分布直方图
- `[!QLOAD_FUNC_BUSY_TIME_STATS]`: 打印 `"Busy time statistics is not included into the driver!"`
- 返回 TRUE

---

## 四、所有条件编译宏位置与当前状态

| 宏 | 位置 | 文件中定义处 | 当前状态 |
|---|---|---|---|
| `AP_QLOAD_SUPPORT` | 文件级守卫 | L31, L1054 | 需外部 `.config` 决定 |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | 功能宏 | rtmp.h:5453（无条件 `#define`） | **active**，但默认阈值为 0（禁用） |
| `QLOAD_FUNC_BUSY_TIME_STATS` | 功能宏 | rtmp.h:5449（无条件 `#define`） | **active** |
| `DOT11_N_SUPPORT` | 802.11n | L119, L134, L712, L762 等 | 需外部 config |
| `DOT11N_DRAFT3` | 802.11n Draft3 | L120, L135, L220, L221 | 需外部 config |
| `SW_CONNECT_SUPPORT` | 软件 STA | L130, L162 | 需外部 config |
| `CONFIG_HOTSPOT_R2` | HotSpot 2.0 | L509, L520, L551 | 需外部 config |
| `DOT11K_RRM_SUPPORT` | 802.11k RRM | L286, L288 | 需外部 config |
| `MAP_R2` | EasyMesh R2 | L205 | 需外部 config |
| `OCE_SUPPORT` | OCE | L659, L666, L805, L827 | 需外部 config |
| `ACS_CTCC_SUPPORT` | CTCC ACS | L666, L727 | 需外部 config |
| `OFFCHANNEL_SCAN_FEATURE` | Offchannel 扫描 | L721 | 需外部 config |
| `HOSTAPD_HS_R2_SUPPORT` | HotSpot R2 命令 | ap_cfg.c | 需外部 config |

---

## 五、所有函数指针注册与调用位置

本文件中 **没有显式的函数指针 ops 表或函数指针成员调用**。所有跨文件调用均通过**直接函数名调用**完成。但以下边界处涉及有源码模块：

| 调用点 | 调用的函数 | 性质 |
|---|---|---|
| L301 | `AsicSetChBusyStat` | ASIC 寄存器写（有源码） |
| L736, L767-768 | `pAd->OneSecMibBucket.ChannelBusyTime*` | MIB 硬件统计（闭源填充） |
| L716 | `hc_radio_query_by_wdev` | hdev_ctrl 内部（hdev_ctrl.c） |
| L180 | `MlmeAllocateMemory` | MLME 内存分配（有源码） |
| L191 | `MgtMacHeaderInit` | 帧头构造（有源码） |
| L195 | `MakeOutgoingFrame` | 帧构造（有源码） |
| L199 | `MiniportMMRequest` | 帧发送（有源码） |
| L200 | `MlmeFreeMemory` | 内存释放（有源码） |
| L209 | `mac_entry_delete` | MAC 表项删除（有源码） |
| L227 | `RTEnqueueInternalCmd` | 内部命令队列（有源码） |
| L172 | `RTMPSendWirelessEvent` | Wireless Event 上报（有源码） |
| L546, L591-592, L828 | `UpdateBeaconHandler` | Beacon 更新（闭源或 common/bcn.c） |
| L207 | `wapp_handle_sta_disassoc` | WAPP/MAP（有源码） |
| L615 | `UpdateBeaconHandler` | Beacon 更新 |

---

## 六、所有未检查的返回值

| 行号 | 调用 | 返回值类型 | 问题 |
|---|---|---|---|
| L180 | `MlmeAllocateMemory` | NDIS_STATUS | **已检查** `!= NDIS_STATUS_SUCCESS` 时 `continue`（正确） |
| L199 | `MiniportMMRequest` | 隐式（NDIS_STATUS 或 void） | **未检查** — 解关联帧发送失败不感知 |
| L227 | `RTEnqueueInternalCmd` | 隐式 | **未检查** — 命令队列满时信道切换请求被静默丢弃 |
| L301 | `AsicSetChBusyStat` | 隐式 | **未检查** — 硬件寄存器写失败不感知 |
| L716 | `hc_radio_query_by_wdev` | `HC_STATUS` | **已检查** `!= HC_STATUS_OK` 时 return（但仅在 DOT11_N_SUPPORT 块内） |
| L615 | `UpdateBeaconHandler` | 隐式 | **未检查** — Beacon 更新失败不感知 |
| L828 | `UpdateBeaconHandler` | 隐式 | **未检查** — 同上 |
| L1020 | `os_str_tol` | 数值 | **未检查** — 输入非法字符串时可能返回 0 或未定义值 |
| L1048 | `os_str_tol` | 数值 | **未检查** — 同上 |

---

## 七、所有静默消耗的错误

| 场景 | 位置 | 后果 |
|---|---|---|
| `wdev==NULL` 或 `wdev->pHObj==NULL` | L678-680 | 打印错误日志后 return，上层不感知 |
| `pQloadCtrl==NULL` | L683-684 | 直接 return，无日志，上层不感知 |
| `FlgQloadEnable==0` 或 `FlgQloadAlarmIsSuspended==TRUE` | L687-689 | 直接 return，无日志 |
| `hc_radio_query_by_wdev` 失败 | L716-717 | return，不读辅信道但主信道仍继续 |
| `Set_QloadAlarmTimeThreshold_Proc` 中宏未启用 | L1017 | 空操作返回 TRUE，用户以为命令生效了 |
| `Set_QloadAlarmNumThreshold_Proc` 中宏未启用 | L1045 | 同上 |
| `QBSS_LoadStatusClear` 中 `hc_get_qload_by_wdev` 返回 NULL | L900-902 | 跳过清除，无日志 |
| `HcGetQloadCtrlByRf` 返回 NULL | L291-292 | 静默跳过该 BSS |
| `MiniportMMRequest` 发送失败 | L199 | Deauth 帧未发出，调用者不感知 |
| `RTEnqueueInternalCmd` 入队失败 | L227 | 信道切换未执行，无回退机制 |

---

## 八、涉及的其他模块与文件

| 文件 | 行号范围 | 关系 |
|---|---|---|
| `ap/ap.c` | L546 | 调用 `QBSS_LoadInit` |
| `ap/ap_cfg.c` | L610-618, L1680-1682, L2174, L2752, L11995 | 声明/注册 iwpriv 命令和 `Set_Qload_Bss`；Beacon 变更时调 `QBSS_LoadAlarmReset` |
| `ap/ap_autoChSel.c` | L730-779 | 调 `QBSS_LoadIsBusyTimeAccepted` 跳过忙信道 |
| `common/bcn.c` | L1271, L1507 | Beacon 组装时调 `MakeQBSSLoadIe` 和 `QBSS_LoadIsAlarmIssued` |
| `common/mlme.c` | L2468-2469 | 每秒定时器调 `update_ap_qload_to_bcn` |
| `common/cmm_cmd.c` | L540-541 | 信道切换完成后调 `QBSS_LoadAlarmResume` |
| `common/fsm/ap_mgmt_sync.c` | - | 仅文件头声明（未追踪） |
| `feature/wapp/wapp.c` | L2651 | WAPP 定时器直接调 `QBSS_LoadUpdate` |
| `feature/hs_r2/hotspot.c` | L1137-1145 | 独立实现 `hotspot_update_ap_qload_to_bcn`（与 `update_ap_qload_to_bcn` 相似但不相同） |
| `feature/oce/oce.c` | - | 涉及 OCE 条件 |
| `hw_ctrl/hdev_ctrl.c` | L1239-1280 | `HcGetQloadCtrl`, `HcGetQloadCtrlByRf`, `hc_get_qload_by_wdev` 实现 |
| `hw_ctrl/hw_ctrl.c` | L1030-1033 | 1 秒定时器直接调 `QBSS_LoadUpdate` |
| `os/linux/cfg80211/cfg80211_vndr_ap.c` | L60-61 | Beacon 周期变更时调 `QBSS_LoadAlarmReset` |
| `os/linux/cfg80211/cfg80211drv.c` | - | 引用 `QLOAD_CTRL` |
| `include/rtmp.h` | L5426-5482 | `QLOAD_CTRL` 结构体定义 |
| `include/ap/ap.h` | L445-462 | 所有 QBSS Load 函数声明 |
| `include/hdev_ctrl.h` | L33, L195-197 | `QLOAD_CTRL` 前向声明和访问器声明 |
| `include/hotspot.h` | L206-207 | `hotspot_update_ap_qload_to_bcn` 声明 |
| `include/rtmp_comm.h` | - | 引用 `AP_QLOAD_SUPPORT` |
| `include/hw_ctrl/hdev/hdev_basic.h` | - | 引用 `AP_QLOAD_SUPPORT` |
| `include/ap/ap_autoChSel_cmm.h` | - | 引用 `AP_QLOAD_SUPPORT` |

---

## 九、总结

### 9.1 总调用链数

本报告记录了 **10 条主要调用链**（初始化、定时更新-核心计算、报警动作、Beacon IE 插入 ×2、报警查询、忙时容忍检查、忙时平均值获取、状态清除、命令处理 ×4）。

### 9.2 涉及的函数数量

- **文件内定义的函数**: 20 个（其中 3 个 static: `QBSS_LoadAlarm`, `QBSS_LoadAlarmBusyTimeThresholdReset`, `QBSS_LoadAlarmSuspend`）
- **跨文件调用的函数**: 17 个（声明在 `ap.h` 中）

### 9.3 跨模块边界（EXPORT_SYMBOL / 有源码）

1. **`QBSS_LoadBusyTimeGet`**: 在本仓库可见源码中无调用者。推测通过 EXPORT_SYMBOL 供外部 ko 使用。
2. **ASIC 硬件访问** (`AsicSetChBusyStat`, `OneSecMibBucket`, `MiniportMMRequest`, `MgtMacHeaderInit`, `MlmeAllocateMemory`, `mac_entry_delete`, `RTEnqueueInternalCmd`): 所有硬件/MLME 操作均为有源码。
3. **`HcGetQloadCtrl` / `hc_get_qload_by_wdev`**: 实现在 `hw_ctrl/hdev_ctrl.c` (同 ko 内部)。

### 9.4 关键设计特征

- **结构体中的 `#define`**: `QLOAD_FUNC_BUSY_TIME_STATS` 和 `QLOAD_FUNC_BUSY_TIME_ALARM` 在 `rtmp.h` 的 `QLOAD_CTRL` 结构体内部被**无条件定义**。这意味着两个功能在编译时始终开启，但报警功能的默认阈值为 0（禁用状态），需用户通过 `iwpriv ra0 set qloadalarmtimethres=XX` 显式开启。
- **单实例设计**: `HcGetQloadCtrl` 总是返回同一个 `PhyCtrl.QloadCtrl` 指针。不支持每-BSS 独立的 QLOAD_CTRL。所有 BSS 共享同一信道利用率。
- **Beacon 更新频率**: 默认每 5 秒触发一次 `UpdateBeaconHandler`（`QloadChanUtilBeaconInt=5`），但信道利用率每秒都计算。
- **报警降温期**: 报警触发后需经过 `QBSS_LOAD_ALARM_DURATION`（100 TBTT）才能再次触发，防止频繁信道切换。
- **连续计数机制**: 忙时超过阈值需连续 `QloadAlarmBusyNumThreshold` 次（默认 10 次）才触发报警，防止瞬时尖峰误报。
