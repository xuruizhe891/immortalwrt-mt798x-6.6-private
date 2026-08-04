# `ap_qload.c` — QBSS Load 模块全文追溯报告

> 文件路径: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
> 总行数: 1055 行
> 顶层守卫: `#ifdef AP_QLOAD_SUPPORT` (L31) … `#endif` (L1054)
> 子特征宏: `QLOAD_FUNC_BUSY_TIME_STATS` / `QLOAD_FUNC_BUSY_TIME_ALARM`（两者都在 `rtmp.h:5449,5453` 中**无条件定义**，不需额外打开）
> 条件编译使用到的宏: `DOT11_N_SUPPORT`, `DOT11N_DRAFT3`, `SW_CONNECT_SUPPORT`, `MAP_R2`, `CONFIG_HOTSPOT_R2`, `ACS_CTCC_SUPPORT`, `OCE_SUPPORT`, `OFFCHANNEL_SCAN_FEATURE`, `DOT11K_RRM_SUPPORT`

---

## 一、文件内定义函数总表

| # | 函数名 | 行号范围 | 链接类型 | 守卫宏 | 头文件声明 |
|---|---|---|---|---|---|
| 1 | `QBSS_LoadAlarm` | 114–230 | static | `QLOAD_FUNC_BUSY_TIME_ALARM` | 无 |
| 2 | `QBSS_LoadAlarmBusyTimeThresholdReset` | 249–259 | static | `QLOAD_FUNC_BUSY_TIME_ALARM` | 无 |
| 3 | `QBSS_LoadInit` | 278–323 | 全局 | 无 | `include/ap/ap.h:446` |
| 4 | `QBSS_LoadAlarmReset` | 341–353 | 全局 | 无 | `include/ap/ap.h:447` |
| 5 | `QBSS_LoadAlarmResume` | 370–378 | 全局 | 无 | `include/ap/ap.h:448` |
| 6 | `QBSS_LoadAlarmSuspend` | 395–403 | static | 无(内部含 `QLOAD_FUNC_BUSY_TIME_ALARM`) | 无 |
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
| 17 | `Set_QloadClr_Proc` | 985–997 | 全局 | 无 | `ap/ap_cfg.c:610`(前向声明) |
| 18 | `Set_QloadAlarmTimeThreshold_Proc` | 1015–1025 | 全局 | 无 | `ap/ap_cfg.c:613`(前向声明) |
| 19 | `Set_QloadAlarmNumThreshold_Proc` | 1043–1051 | 全局 | 无 | `ap/ap_cfg.c:615`(前向声明) |

> 注意: `QLOAD_FUNC_BUSY_TIME_STATS` 和 `QLOAD_FUNC_BUSY_TIME_ALARM` 在 `rtmp.h:5449,5453` 无条件 `#define`，运行时不需要额外配置编译选项就能编译这些分支。

---

## 二、每条调用链详细分析

### 调用链 1: `QBSS_LoadInit` — 初始化 QBSS 负载计算

```
入口: ap/ap.c:546
  → QBSS_LoadInit(pAd)                            [ap_qload.c:278]
      ├── 遍历 pAd->ApCfg.MBSSID[IdBss]          [L284-289]
      │   条件: (bWmmCapable) || [DOT11K_RRM_SUPPORT](IS_RRM_ENABLE)
      │   找到第一个符合条件的 BSS 后初始化一次，后续 BSS 跳过
      ├── HcGetQloadCtrlByRf(pAd, wmode_2_rfic(...))  [L290, 外: hdev_ctrl.c]
      │   返回值检查: L291 if (!pQloadCtrl) continue; ——有防御
      ├── pQloadCtrl->FlgQloadEnable = TRUE       [L296]
      ├── pQloadCtrl->QloadChanUtilBeaconInt = 5  [L299]
      ├── AsicSetChBusyStat(pAd, TRUE)            [L301, 外: hw_ctrl/cmm_asic.c]
      │   返回值: 未检查（返回 INT）
      ├── 清零: QloadChanUtilTotal/TotalCcaNavTx/UpTimeLast [L303-305]
      ├── [QLOAD_FUNC_BUSY_TIME_STATS]: NdisZeroMemory 清零统计数组 [L309-310]
      └── [QLOAD_FUNC_BUSY_TIME_ALARM]:           [L313-318]
            ├── 设 QloadAlarmBusyTimeThreshold = QBSS_LOAD_ALRAM_BUSY_TIME_THRESHOLD(0)
            ├── 设 QloadAlarmBusyNumThreshold = QBSS_LOAD_ALRAM_BUSY_NUM_THRESHOLD(10)
            └── QBSS_LoadAlarmReset(pAd)         [L318, 本文件 L341]
```

#### 调用处代码摘要 (ap.c:546):
```c
QBSS_LoadInit(pAd);
```
返回值: VOID，无检查。

#### 异常路径:
- `HcGetQloadCtrlByRf` 返回 NULL → `continue` 跳过该 BSS
- `AsicSetChBusyStat` 返回值未检查，即使硬件使能失败也继续
- 所有 BSS 的 `bWmmCapable` 均为 FALSE 且 RRM 未启用 → `FlgQloadEnable` 保持 FALSE，qload 功能实际禁用

---

### 调用链 2: `MakeQBSSLoadIe` → `QBSS_LoadElementAppend`[`_HSTEST`] — 帧元素写入

```
入口A: common/bcn.c:1271 — Beacon/ProbeResp 帧组装
  → MakeQBSSLoadIe(pAd, wdev, pMbss, apidx, &FrameLen, pFrame)  [ap_qload.c:495]
      ├── hc_get_qload_by_wdev(wdev)             [L506, 外: hdev_ctrl.c]
      │   返回值可能为 NULL
      ├── if (pQloadCtrl && FlgQloadEnable)      [L508]
      │   └── [CONFIG_HOTSPOT_R2]:
      │       ├── QLoadTestEnable==1 → QBSS_LoadElementAppend_HSTEST [L511]
      │       └── QLoadTestEnable==0 → QBSS_LoadElementAppend       [L514]
      │   └── [!CONFIG_HOTSPOT_R2]:
      │       └── QBSS_LoadElementAppend          [L514]
      └── *pFrameLen = FrameLen                   [L517]

入口B: common/fsm/ap_mgmt_sync.c:969 — Probe Response 同步
  → 直接调用 QBSS_LoadElementAppend(pAd, pOutBuffer+FrameLen, pQloadCtrl, idx)
```

#### `QBSS_LoadElementAppend` (L570–595):
```c
UINT32 QBSS_LoadElementAppend(pAd, pBeaconBuf, pQloadCtrl, apidx)
{
    if (pQloadCtrl->FlgQloadEnable == 0) return 0;         // [L576]
    if (!(apidx < MAX_BEACON_NUM)) return 0;                // [L579]
    // 填充 ELM_QBSS_LOAD 结构体
    pLoad->StationCount = le2cpu16(pAd->ApCfg.MBSSID[apidx].StaCount);  // [L585]
    pLoad->ChanUtil = pQloadCtrl->QloadChanUtilCcaNavTx;               // [L586]
    pLoad->AvalAdmCap = le2cpu16(0x7a12);                              // [L588]
    MakeOutgoingFrame(...);                                             // [L591]
    return ElmLen;
}
```
返回: 追加的字节长度。MakeOutgoingFrame 的返回值未检查（但它是帧构建函数，内部处理错误）。

#### `QBSS_LoadElementAppend_HSTEST` (L521–550, `CONFIG_HOTSPOT_R2`):
```c
UINT32 QBSS_LoadElementAppend_HSTEST(pAd, pBeaconBuf, apidx)
{
    pQloadCtrl = HcGetQloadCtrl(pAd);
    if (pQloadCtrl->FlgQloadEnable == 0) return 0;         // [L531]
    if (!(apidx < MAX_BEACON_NUM)) return 0;                // [L534]
    pLoad->StationCount = le2cpu16(pAd->ApCfg.MBSSID[apidx].HotSpotCtrl.QLoadStaCnt);
    pLoad->ChanUtil = pAd->ApCfg.MBSSID[apidx].HotSpotCtrl.QLoadCU;
    pLoad->AvalAdmCap = le2cpu16(0xffff);                   // [L544] 固定值
    MakeOutgoingFrame(...);                                 // [L546]
    return ElmLen;
}
```
与 `QBSS_LoadElementAppend` 的区别: StationCount/ChanUtil 从 HotSpotCtrl 字段取，AvalAdmCap 固定 0xffff(1秒)。

#### 异常路径:
- `hc_get_qload_by_wdev` 返回 NULL → 跳过 QBSS Load IE 添加，静默处理（无日志）
- `pQloadCtrl->FlgQloadEnable == 0` → 返回 0
- `apidx` 超过 MAX_BEACON_NUM → 返回 0（非日志、非 ASSERT）

---

### 调用链 3: `update_ap_qload_to_bcn` — 秒级周期入口

```
入口: common/mlme.c:2468-2469 — 每秒 MlmePeriodicExec 中的 AP 分支
  → update_ap_qload_to_bcn(pAd)                  [ap_qload.c:597]
      ├── NdisGetSystemUpTime(&UpTime)            [L605, OS 抽象层]
      ├── QBSS_LoadUpdate(pAd, UpTime)            [L606, 本文件 L646]
      └── 每 QloadChanUtilBeaconInt 个周期:       [L607]
           for (BssIdx=0; BssIdx<BssidNum && MAX_BEACON_NUM; BssIdx++) {
               UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG));
           }                                      [L608-617]
```

返回值: VOID，无检查。`UpdateBeaconHandler` 返回值未检查。

---

### 调用链 4: `QBSS_LoadUpdate` — 核心信道利用率更新

> 此函数有 4 个不同的调用者:

| 调用者 | 文件路径:行号 | 调用方式 |
|---|---|---|
| update_ap_qload_to_bcn | ap_qload.c:606 | 本文件内部 |
| PRETBTT 事件 | hw_ctrl/hw_ctrl.c:1033 | AP_QLOAD_SUPPORT 内 |
| WAPP 1 秒定时器 | feature/wapp/wapp.c:2651 | AP_QLOAD_SUPPORT 内 |
| HotSpot 2.0 周期 | feature/hs_r2/hotspot.c:1145 | AP_QLOAD_SUPPORT 内 |

```
QBSS_LoadUpdate(pAd, UpTime)                      [L646]
  ├── 前向检查:
  │   ├── 遍历 BssIdx 找有效 wdev/wdev->pHObj   [L671-681]
  │   │   找不到 → MTWF_DBG error, return         [L678-680]
  │   ├── if (!pQloadCtrl) return                 [L683-684]
  │   └── if (FlgQloadEnable==0 || FlgQloadAlarmIsSuspended) return [L687-689]
  │
  ├── 重算 TimePeriod (若 UpTime 非零且非首次)   [L692-707]
  │   ├── TimePeriod = (UpTime - last)*1000/OS_HZ
  │   └── [QLOAD_FUNC_BUSY_TIME_ALARM]:
  │       若 TimePeriod != last → QBSS_LoadAlarmBusyTimeThresholdReset(pAd, TimePeriod)
  │
  ├── pQloadCtrl->QloadUpTimeLast = UpTime        [L710]
  │
  ├── [DOT11_N_SUPPORT] 辅信道忙时统计:            [L712-761]
  │   ├── hc_radio_query_by_wdev(wdev, &oper)      [L716-717]
  │   │   返回值检查: if (ret != HC_STATUS_OK) return;  [正确] 有检查
  │   ├── (ext_cha != 0 && ht_bw != 0) 时:
  │   │   └── [OFFCHANNEL_SCAN_FEATURE]: 检查扫描状态
  │   │   └── [ACS_CTCC_SUPPORT]: 检查 ACS 状态
  │   │   ├── BusyTimeCcaNavTx = OneSecMibBucket.ChannelBusyTimeCcaNavTx  [L736]
  │   │   ├── QloadLatestChannelBusyTimeSec = BusyTimeCcaNavTx            [L737]
  │   │   ├── [QLOAD_FUNC_BUSY_TIME_STATS]: 辅信道直方图                 [L738-748]
  │   │   └── [QLOAD_FUNC_BUSY_TIME_ALARM]:
  │   │       若 BusyTimeCcaNavTx >= QloadBusyTimeThreshold 标记过载     [L749-758]
  │
  ├── 主信道忙时统计:                               [L764-792]
  │   ├── BusyTime = OneSecMibBucket.ChannelBusyTime
  │   ├── BusyTimeCcaNavTx = OneSecMibBucket.ChannelBusyTimeCcaNavTx
  │   ├── QloadLatestChannelBusyTimePri = BusyTimeCcaNavTx
  │   ├── [QLOAD_FUNC_BUSY_TIME_STATS]: 主信道直方图
  │   └── [QLOAD_FUNC_BUSY_TIME_ALARM]: 同上标记过载
  │
  ├── 累积: QloadChanUtilTotal += BusyTime        [L794-795]
  │        QloadChanUtilTotalCcaNavTx += BusyTimeCcaNavTx
  │
  ├── 达到 BeaconInt 个周期 → 计算利用率:          [L798-831]
  │   ├── ChanUtilNu = Total * 255 / (BeaconInt * 1000000)
  │   ├── ChanUtilNuCcaNavTx = TotalCcaNavTx * 255 / (BeaconInt * 1000000)
  │   ├── 限幅255                                  [L818-821]
  │   ├── [OCE_SUPPORT]: if (!SameChanUtil) → UpdateBeaconHandler [L828-829]
  │   └── 清零累积值                               [L824-826]
  │
  └── [QLOAD_FUNC_BUSY_TIME_ALARM]: 告警逻辑       [L834-879]
      ├── 条件: (未挂起 && 阈值 > 0)               [L837-838]
      │   ├── FlgIsBusyOverThreshold →             [L842-856]
      │   │   ├── QloadAlarmDuration==0 → 计数++
      │   │   └── 次数达阈值 → FlgIsAlarmNeeded=TRUE
      │   └── 否则 → QloadAlarmBusyNum=0
      ├── QloadAlarmDuration>0 → 持续计数, 达100后清零 [L860-869]
      ├── FlgIsAlarmNeeded → QBSS_LoadAlarm(pAd)  [L872-873]
      └── else → 清零状态                          [L874-879]
```

#### 关键变量:
- `UpTime`: OS ticks，用于非 TBTT 精度补偿
- `TimePeriod`: 实际经过的时间(微秒)
- `BusyTime` / `BusyTimeCcaNavTx`: 从 `OneSecMibBucket` 读取的原始忙时间
- `QloadChanUtilTotal` / `QloadChanUtilTotalCcaNavTx`: 累积值
- `QloadChanUtil` / `QloadChanUtilCcaNavTx`: 最终归一化到 0-255 的信道利用率

#### 异常路径:
- 找不到有效 wdev → 打印 ERROR 日志后 return（wdev 为 NULL 是一个已知运行时现象）
- `hc_radio_query_by_wdev` 失败 → return（主辅信道统计都跳过）
- `pQloadCtrl` 为 NULL → return（防御性检查，虽 `HcGetQloadCtrl` 实际永不返回 NULL）
- `FlgQloadAlarmIsSuspended` → 跳过全部统计（但仍会更新 UpTime 并返回，见 L687-689、L710）

#### 返回值没被检查:
- `UpdateBeaconHandler` (L615, L829) — OCE 和非 OCE 路径都不检查
- `OneSecMibBucket` 读取 (L736, L767-768) — 无锁读取共享数据

---

### 调用链 5: `QBSS_LoadAlarm` (static) — 告警处理

```
被 QBSS_LoadUpdate(L872-873) 调用, 路径:
  QBSS_LoadUpdate → (FlgIsAlarmNeeded) → QBSS_LoadAlarm(pAd)  [L114]

QBSS_LoadAlarm(pAd)                               [L114]
  ├── HcGetQloadCtrl(pAd) → pQloadCtrl           [L117]
  ├── BOOLEAN skip_kick = FALSE                   [L118]
  ├── QBSS_LoadAlarmSuspend(pAd)                  [L128]  → 挂起告警
  ├── pQloadCtrl->QloadAlarmNumber++              [L129]
  ├── [SW_CONNECT_SUPPORT]: skip_kick = hc_is_sw_sta_enable(pAd) [L131-132]
  │
  ├── [DOT11_N_SUPPORT && DOT11N_DRAFT3]:         [L134-135]
  │   for (i=0; i<BssidNum && MAX_BEACON_NUM; i++) {
  │       wdev = MBSSID[i].wdev
  │       op_ext_cha = wlan_operate_get_ext_cha(wdev)
  │       op_ht_bw = wlan_operate_get_ht_bw(wdev)
  │       if (ext_cha != 0 && ht_bw != HT_BW_20 && 2.4G) {
  │           // 有辅信道 → 切换到 20MHz only
  │           遍历所有 STA:
  │               if (BSS2040CoexistenceMgmtSupport && !skip_kick) {
  │                   // 踢掉不支持 2040 Coex 的 STA
  │                   RTMPSendWirelessEvent(ageout)
  │                   MlmeAllocateMemory → 失败检查 (continue)
  │                   MgtMacHeaderInit(DEAUTH)
  │                   MakeOutgoingFrame
  │                   MiniportMMRequest
  │                   MlmeFreeMemory
  │                   [MAP_R2]: wapp_handle_sta_disassoc (IS_MAP_ENABLE)
  │                   mac_entry_delete(pEntry, TRUE)
  │               }
  │           wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE)
  │           pQloadCtrl->FlgQloadAlarm = TRUE
  │           QBSS_LoadAlarmResume(pAd)              [L218]
  │       } else {
  │           // 已在 20MHz → 尝试信道切换
  │           MTWF_DBG("Switch channel...")
  │           RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...) [L227]
  │       }
  │   }
  └── // if !DOT11_N_SUPPORT || !DOT11N_DRAFT3: 无操作
```

#### 异常路径:
- `MlmeAllocateMemory` 失败 → continue（该 STA 不被踢，继续处理下一个）
- `MiniportMMRequest` 返回值未检查（即使发送失败也继续删除 mac_entry）
- `mac_entry_delete` 后没有刷新后续遍历的安全性考虑（但 `VALID_UCAST_ENTRY_WCID` 可能因删除变得不安全）

#### 关键变量:
- `skip_kick`: SW_CONNECT_SUPPORT 启用时跳过软件 STA
- `pQloadCtrl->QloadAlarmNumber`: 告警次数累计

---

### 调用链 6: `QBSS_LoadAlarmBusyTimeThresholdReset` (static) — 门限重算

```
被调用点:
 1. QBSS_LoadAlarmReset(L351): 用 BeaconPeriod 重算
 2. QBSS_LoadUpdate(L703): 用实际 TimePeriod 重算

QBSS_LoadAlarmBusyTimeThresholdReset(pAd, TimePeriod)
  ├── pQloadCtrl->QloadBusyTimeThreshold = TimePeriod           [L255]
  ├── pQloadCtrl->QloadBusyTimeThreshold *= pQloadCtrl->QloadAlarmBusyTimeThreshold  [L256]
  ├── pQloadCtrl->QloadBusyTimeThreshold /= 100                 [L257]
  └── pQloadCtrl->QloadBusyTimeThreshold <<= 10 // ms → us     [L258]
```

注意: `QloadAlarmBusyTimeThreshold` 默认值为宏 `QBSS_LOAD_ALRAM_BUSY_TIME_THRESHOLD` = 0。为 0 时 `QloadBusyTimeThreshold = 0`，在 `QBSS_LoadIsBusyTimeAccepted` 中**视为"永远可接受"**（返回 TRUE）。

---

### 调用链 7: `QBSS_LoadAlarmReset` — 重置告警状态

```
被调用点:
 1. QBSS_LoadInit(L318) — 初始化时
 2. Set_QloadAlarmTimeThreshold_Proc(L1021) — iwpriv 改阈值后
 3. ap/ap_cfg.c:11995 — Beacon 变更时
 4. cfg80211_vndr_ap.c:61 — cfg80211 Beacon 周期变更时

QBSS_LoadAlarmReset(pAd)                          [L341]
  └── [QLOAD_FUNC_BUSY_TIME_ALARM]:
      ├── FlgQloadAlarm = FALSE                   [L347]
      ├── QloadAlarmDuration = 0                  [L348]
      ├── QloadAlarmNumber = 0                    [L349]
      ├── FlgQloadAlarmIsSuspended = FALSE         [L350]
      └── QBSS_LoadAlarmBusyTimeThresholdReset(pAd, BeaconPeriod) [L351]
```

---

### 调用链 8: `QBSS_LoadAlarmResume` / `QBSS_LoadAlarmSuspend` — 告警挂起/恢复

```
QBSS_LoadAlarmSuspend(pAd):
  └── [QLOAD_FUNC_BUSY_TIME_ALARM]: FlgQloadAlarmIsSuspended = TRUE
  被调用: QBSS_LoadAlarm(L128)

QBSS_LoadAlarmResume(pAd):
  └── [QLOAD_FUNC_BUSY_TIME_ALARM]: FlgQloadAlarmIsSuspended = FALSE
  被调用:
  1. 本文件 L218 (alarm 切到 20MHz 后恢复)
  2. common/cmm_cmd.c:541 (信道重扫完成后恢复)
```

---

### 调用链 9: `QBSS_LoadIsAlarmIssued` — Beacon 中查询告警标志

```
被调用: common/bcn.c:1507 — DTIM 处理时检查

QBSS_LoadIsAlarmIssued(pAd)                       [L448]
  └── [QLOAD_FUNC_BUSY_TIME_ALARM]:
      ├── pQloadCtrl = HcGetQloadCtrl(pAd)         [L452]
      ├── FlgQloadAlarm = pQloadCtrl->FlgQloadAlarm [L453]
      ├── pQloadCtrl->FlgQloadAlarm = FALSE         [L455]  // 读后清零
      └── return FlgQloadAlarm
  └── [!QLOAD_FUNC_BUSY_TIME_ALARM]:
      return FALSE                                  [L458]
```

API 语义: 读后清零(消费式)。

---

### 调用链 10: `QBSS_LoadIsBusyTimeAccepted` — ACS 忙时过滤

```
被调用: ap/ap_autoChSel.c:733,775 — ACS 信道选择时

QBSS_LoadIsBusyTimeAccepted(pAd, BusyTime)         [L478]
  └── [QLOAD_FUNC_BUSY_TIME_ALARM]:
      ├── pQloadCtrl = HcGetQloadCtrl(pAd)         [L483]
      ├── if (QloadAlarmBusyTimeThreshold == 0) → return TRUE  [L485-486]
      ├── if (BusyTime >= QloadBusyTimeThreshold) → return FALSE [L488-489]
      └── return TRUE                              [L492]
  └── [!QLOAD_FUNC_BUSY_TIME_ALARM]:
      return TRUE                                  [L492]
```

注意: 阈值默认为 0 时永远返回 TRUE（不过滤任何信道）。阈值通过 `iwpriv ra0 set qloadalarmtimethres=90` 设置。

---

### 调用链 11: `QBSS_LoadBusyTimeGet` — 平均忙时读取

```
QBSS_LoadBusyTimeGet(pAd)                         [L420]
  ├── pQloadCtrl = HcGetQloadCtrl(pAd)             [L423]
  ├── if (QloadChanUtilBeaconCnt == 0) → return QloadChanUtilTotal  [L425-426]
  └── return QloadChanUtilTotal / QloadChanUtilBeaconCnt  [L428]
```

在仓库内找不到直接调用者。头文件声明于 `include/ap/ap.h:449`，推测通过 `EXPORT_SYMBOL` 供外部 ko 使用（当前文件内无 `EXPORT_SYMBOL` 语句）。

---

### 调用链 12: `QBSS_LoadStatusClear` — 清除负载状态

```
被 Set_QloadClr_Proc(L993) 调用:
  → QBSS_LoadStatusClear(wdev)                    [L898]
      ├── hc_get_qload_by_wdev(wdev)              [L900]
      ├── if (pQloadCtrl) {
      │   [QLOAD_FUNC_BUSY_TIME_STATS]: NdisZeroMemory 清零 Pri/Sec 数组 [L903-906]
      │   [QLOAD_FUNC_BUSY_TIME_ALARM]:          [L908-913]
      │       QloadChanUtilTotal = 0
      │       QloadChanUtilTotalCcaNavTx = 0
      │       FlgQloadAlarm = FALSE
      │       QloadAlarmBusyNum = 0
      └── }
```

#### 异常路径:
- `hc_get_qload_by_wdev` 返回 NULL → 静默跳过，不打印任何日志

---

### 调用链 13: `Show_QoSLoad_Proc` — 诊断输出 (iwpriv ra0 qload)

```
支持两入口:
  A. iwpriv 命令表注册: ap_cfg.c:2752 → {"qload", Show_QoSLoad_Proc}
  B. MLME 内部: common/mlme.c:2501 (macwd > 1 条件触发)

Show_QoSLoad_Proc(pAd, arg)                       [L934]
  └── [QLOAD_FUNC_BUSY_TIME_STATS]:
      ├── HcGetQloadCtrl(pAd)                     [L939]
      ├── 打印 Primary 信道忙时统计直方图           [L942-950]
      └── 打印 Secondary 信道忙时统计直方图         [L952-960]
  └── [!QLOAD_FUNC_BUSY_TIME_STATS]:
      MTWF_PRINT("...not included")                [L963]
```

---

### 调用链 14: `Set_QloadClr_Proc` — iwpriv qloadclr

```
注册: ap_cfg.c:1680 → {"qloadclr", Set_QloadClr_Proc}

Set_QloadClr_Proc(pAd, arg)                       [L985]
  ├── for (i=0; i<WDEV_NUM_MAX; i++)              [L990-991]
  │   ├── wdev = pAd->wdev_list[i]
  │   └── if (wdev != NULL) → QBSS_LoadStatusClear(wdev)  [L993]
  └── return TRUE                                  [L996]
```

---

### 调用链 15: `Set_QloadAlarmTimeThreshold_Proc` — iwpriv qloadalarmtimethres

```
注册: ap_cfg.c:1681 → {"qloadalarmtimethres", Set_QloadAlarmTimeThreshold_Proc}

Set_QloadAlarmTimeThreshold_Proc(pAd, Arg)         [L1015]
  └── [QLOAD_FUNC_BUSY_TIME_ALARM]:
      ├── HcGetQloadCtrl(pAd)                     [L1018]
      ├── QloadAlarmBusyTimeThreshold = os_str_tol(Arg, 0, 10)
      │   ⚠ 返回值未检查有效性(负数/超大值), 直接截断到 UCHAR  [L1020]
      ├── QBSS_LoadAlarmReset(pAd)                [L1021]
      └── QloadTimePeriodLast = BeaconPeriod       [L1022]
  └── [!QLOAD_FUNC_BUSY_TIME_ALARM]:
      return TRUE // 空操作，用户以为生效了       [L1023]
```

---

### 调用链 16: `Set_QloadAlarmNumThreshold_Proc` — iwpriv qloadalarmnumthres

```
注册: ap_cfg.c:1682 → {"qloadalarmnumthres", Set_QloadAlarmNumThreshold_Proc}

Set_QloadAlarmNumThreshold_Proc(pAd, Arg)          [L1043]
  └── [QLOAD_FUNC_BUSY_TIME_ALARM]:
      ├── HcGetQloadCtrl(pAd)                     [L1046]
      └── QloadAlarmBusyNumThreshold = os_str_tol(Arg, 0, 10)
          ⚠ 同上，未检查返回值有效性               [L1048]
  └── [!QLOAD_FUNC_BUSY_TIME_ALARM]:
      return TRUE // 空操作                        [L1049]
```

---

## 三、各函数调用的外部函数清单

### 3.1 外部函数引用详情

| 被调用函数 | 所在文件(路径模式) | 声明位置 | 在本文件中被调用的行号 |
|---|---|---|---|
| `HcGetQloadCtrl(pAd)` | `hw_ctrl/hdev_ctrl.c` | `include/hdev_ctrl.h:197` | L117, L253, L345, L374, L399, L423, L452, L483, L528, L603, L662, L939, L1018, L1046 |
| `HcGetQloadCtrlByRf(pAd, rf)` | `hw_ctrl/hdev_ctrl.c` | `include/hdev_ctrl.h:195` | L290 |
| `hc_get_qload_by_wdev(wdev)` | `hw_ctrl/hdev_ctrl.c` | `include/hdev_ctrl.h:196` | L506, L900 |
| `wmode_2_rfic(mode)` | — | — | L290 |
| `AsicSetChBusyStat(pAd, flag)` | `hw_ctrl/cmm_asic.c` | `include/hw_ctrl/cmm_asic.h:183` | L301 |
| `hc_radio_query_by_wdev(wdev, &oper)` | — | — | L716 |
| `RTEnqueueInternalCmd(pAd, cmd, data, len)` | — | `include/rtmp.h` | L227 |
| `UpdateBeaconHandler(pAd, wdev, reason)` | — | — | L615, L829 |
| `NdisGetSystemUpTime(&UpTime)` | OS 抽象层 | — | L605 |
| `NdisZeroMemory(ptr, size)` | OS 抽象层 | — | L309, L310, L905, L906 |
| `MlmeAllocateMemory(pAd, &buf)` | `common/mlme.c` | — | L180 |
| `MlmeFreeMemory(buf)` | `common/mlme.c` | — | L200 |
| `MgtMacHeaderInit(pAd, &hdr, type, ...)` | — | — | L191 |
| `MakeOutgoingFrame(buf, &len, ...)` | — | — | L195, L546, L591 |
| `MiniportMMRequest(pAd, 0, buf, len, NULL)` | OS/miniport | — | L199 |
| `RTMPSendWirelessEvent(pAd, event, addr, ...)` | — | — | L172 |
| `mac_entry_delete(pAd, pEntry, TRUE)` | — | — | L209 |
| `wapp_handle_sta_disassoc(pAd, wcid, reason)` | `feature/wapp/wapp.c` | `MAP_R2` | L207 |
| `wlan_operate_get_ext_cha(wdev)` | — | — | L139 |
| `wlan_operate_get_ht_bw(wdev)` | — | — | L140 |
| `wlan_config_get_ch_band(wdev)` | — | — | L144 |
| `wlan_operate_set_ht_bw(wdev, bw, ext)` | — | — | L215 |
| `le2cpu16(val)` | 字节序 | — | L541, L544, L585, L588 |
| `os_str_tol(str, 0, 10)` | OS 抽象层 | — | L1020, L1048 |
| `IS_MAP_ENABLE(pAd)` | — | 宏 | L206 |
| `IS_MAP_R2_ENABLE(pAd)` | — | 宏 | L206 |
| `IS_RRM_ENABLE(wdev)` | — | 宏 | L287 |
| `IS_OCE_ENABLE(wdev)` | — | 宏 | L806, L828 |
| `hc_is_sw_sta_enable(pAd)` | — | 宏/函数 | L131 |
| `hc_is_sw_wcid(pAd, wcid)` | — | 宏/函数 | L163 |
| `entry_get(pAd, StaId)` | — | — | L153 |
| `IS_ENTRY_CLIENT(pEntry)` | — | 宏 | L156 |

### 3.2 有条件声明但无定义/外部模块的函数

以下函数在本仓库源码中**有声明被使用，但定义不在本仓库范围内**（属于不开放的 MTK 闭源部分或不在本仓库的编译路径中）:

| 函数/宏 | 使用行号 | 说明 |
|---|---|---|
| `hc_radio_query_by_wdev` | L716 | 在 `hw_ctrl` 模块内，可能有源码 |
| `RTEnqueueInternalCmd` | L227 | 内部命令队列 |
| `UpdateBeaconHandler` | L615, L829 | Beacon 更新，在 `common/bcn.c` 中（但本仓库可见） |
| `MlmeAllocateMemory` / `MlmeFreeMemory` | L180, L200 | MLME 内存管理 |
| `MgtMacHeaderInit` | L191 | 管理帧头部初始化 |
| `MakeOutgoingFrame` | L195, L546, L591 | 帧构建宏/函数 |
| `MiniportMMRequest` | L199 | 发送管理帧 |
| `RTMPSendWirelessEvent` | L172 | 无线事件上报 |
| `mac_entry_delete` | L209 | MAC 表管理 |
| `wapp_handle_sta_disassoc` | L207 | MAP R2 功能（条件编译） |
| `wlan_operate_get_ext_cha` / `wlan_operate_get_ht_bw` / `wlan_operate_set_ht_bw` / `wlan_config_get_ch_band` | L139-144, L215 | WLAN 操作抽象层 |
| `os_str_tol` | L1020, L1048 | 字符串转整数 |
| `NdisGetSystemUpTime` / `NdisZeroMemory` | L605, L309-310 | OS 抽象层 |
| `entry_get` / `IS_ENTRY_CLIENT` | L153, L156 | MAC 表宏 |
| `hc_is_sw_sta_enable` / `hc_is_sw_wcid` | L131, L163 | SW 连接支持 |
| `IS_MAP_ENABLE` / `IS_MAP_R2_ENABLE` | L206 | MAP 特性宏 |

> `wmode_2_rfic()` 无直接 grep 到定义，可能以 inline 形式或在闭源段。

---

## 四、条件编译宏出现位置汇总

| 宏 | 在文件中的出现位置 | 影响范围 |
|---|---|---|
| `AP_QLOAD_SUPPORT` | L31, L1054 | 整个文件 |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | L80, L82, L84, L86, L94, L260(L352), L313, L319, L344, L351(L352), L373, L377, L398, L402, L451, L452(L459), L482, L491, L655, L699(L706), L749, L759, L782, L792, L834, L880, L908, L1017, L1023 | 告警函数组、忙时统计告警逻辑、清零路径 |
| `QLOAD_FUNC_BUSY_TIME_STATS` | L307, L311, L738, L748, L771, L781, L903, L907, L936, L964 | 忙时直方图统计 |
| `DOT11_N_SUPPORT` | L119, L126, L134, L221, L712, L763 | 辅信道忙时统计/告警带宽切换 |
| `DOT11N_DRAFT3` | L120, L125, L135, L220 | 告警中的 20MHz 切换逻辑 |
| `SW_CONNECT_SUPPORT` | L130, L132, L162, L165 | 跳过软件 STA |
| `MAP_R2` | L205, L208 | 告警中通知 WAPP STA 断开 |
| `CONFIG_HOTSPOT_R2` | L509, L512, L520, L551 | QBSS Load IE 的 HS2.0 测试模式 |
| `ACS_CTCC_SUPPORT` | L666, L668, L727, L730 | ACS 中跳过忙统计（中国电信 ACS） |
| `OCE_SUPPORT` | L659, L661, L666, L668, L805, L812, L827, L830 | OCE 信道利用率变化通知 |
| `OFFCHANNEL_SCAN_FEATURE` | L721, L724 | 离信道扫描期间跳过辅信道忙检查 |
| `DOT11K_RRM_SUPPORT` | L286, L288 | RRM 使能时也允许 QBSS 负载 |

---

## 五、所有函数指针注册和调用位置

**本文件中未定义 `ops` 结构体，也没有显式的函数指针赋值操作。** 所有函数都是直接调用。

但以下函数通过 **iwpriv 命令表（静态结构体数组）** 注册，在 `ap/ap_cfg.c` 中实现:

| iwpriv 命令名 | 处理函数 | 注册位置(ap_cfg.c) | 文件行号 |
|---|---|---|---|
| `qload` | `Show_QoSLoad_Proc` | 静态命令表 | L2752 |
| `qloadclr` | `Set_QloadClr_Proc` | 静态命令表 | L1680 |
| `qloadalarmtimethres` | `Set_QloadAlarmTimeThreshold_Proc` | 静态命令表 | L1681 |
| `qloadalarmnumthres` | `Set_QloadAlarmNumThreshold_Proc` | 静态命令表 | L1682 |

此外还有一个宏 `QLOAD_DOES_ALARM_OCCUR(pAd)` 定义在 `rtmp.h:5463`, 在 `ap/ap_autoChSel.c` 中使用，展开为 `HcGetQloadCtrl(pAd)->FlgQloadAlarmIsSuspended == TRUE`。

---

## 六、所有返回值没被检查的地方

| 行号 | 调用者函数 | 被调函数 | 返回值类型 | 说明 |
|---|---|---|---|---|
| **L301** | `QBSS_LoadInit` | `AsicSetChBusyStat` | INT | 硬件使能信道忙统计——不检查返回值 |
| **L615** | `update_ap_qload_to_bcn` | `UpdateBeaconHandler` | (未确认) | Beacon 更新触发——不检查 |
| **L829** | `QBSS_LoadUpdate` | `UpdateBeaconHandler` | (未确认) | OCE 路径 Beacon 更新——不检查 |
| **L546** | `QBSS_LoadElementAppend_HSTEST` | `MakeOutgoingFrame` | (宏) | 帧组装——不检查 |
| **L591** | `QBSS_LoadElementAppend` | `MakeOutgoingFrame` | (宏) | 同上 |
| **L199** | `QBSS_LoadAlarm` | `MiniportMMRequest` | NDIS_STATUS | 发送 Deauth 帧——不检查，直接继续删除 mac_entry |
| **L1020** | `Set_QloadAlarmTimeThreshold_Proc` | `os_str_tol` | long | 用户输入不校验，直接截断到 UCHAR |
| **L1048** | `Set_QloadAlarmNumThreshold_Proc` | `os_str_tol` | long | 同上 |
| **L117** | `QBSS_LoadAlarm` | `HcGetQloadCtrl` | ptr | 返回值未判空（但 `HcGetQloadCtrl` 内部保证不返回 NULL） |
| **L253** | `QBSS_LoadAlarmBusyTimeThresholdReset` | `HcGetQloadCtrl` | ptr | 同上（函数有 `QLOAD_FUNC_BUSY_TIME_ALARM` 守卫） |
| **L345** | `QBSS_LoadAlarmReset` | `HcGetQloadCtrl` | ptr | 同上 |
| **L374** | `QBSS_LoadAlarmResume` | `HcGetQloadCtrl` | ptr | 同上 |
| **L399** | `QBSS_LoadAlarmSuspend` | `HcGetQloadCtrl` | ptr | 同上 |
| **L423** | `QBSS_LoadBusyTimeGet` | `HcGetQloadCtrl` | ptr | 同上 |
| **L452** | `QBSS_LoadIsAlarmIssued` | `HcGetQloadCtrl` | ptr | 同上 |
| **L483** | `QBSS_LoadIsBusyTimeAccepted` | `HcGetQloadCtrl` | ptr | 同上 |
| **L528** | `QBSS_LoadElementAppend_HSTEST` | `HcGetQloadCtrl` | ptr | 同上 |
| **L939** | `Show_QoSLoad_Proc` | `HcGetQloadCtrl` | ptr | 同上 |
| **L1018** | `Set_QloadAlarmTimeThreshold_Proc` | `HcGetQloadCtrl` | ptr | 同上 |
| **L1046** | `Set_QloadAlarmNumThreshold_Proc` | `HcGetQloadCtrl` | ptr | 同上 |
| **L603** | `update_ap_qload_to_bcn` | `HcGetQloadCtrl` | ptr | 同上 |
| **L662** | `QBSS_LoadUpdate` | `HcGetQloadCtrl` | ptr | 同上（但 L683 有防御性检查） |

> 注: `HcGetQloadCtrl` 的返回值在多数调用点未检查，但该函数内部保证永不返回 NULL（实现于 `hw_ctrl/hdev_ctrl.c`）。代码在 L662→L683 处做了防御性检查，其余位置依赖这一保证。

---

## 七、所有错误被静默消耗的地方

| 位置(行号) | 场景 | 错误 | 沉默方式 | 影响 |
|---|---|---|---|---|
| L180-188 | `QBSS_LoadAlarm` 中踢 STA | `MlmeAllocateMemory` 失败 | `continue` 跳过该 STA，打印一条 DBG 信息 | 该 STA 不被踢，继续处理下一个 |
| L301 | `QBSS_LoadInit` | `AsicSetChBusyStat` 失败 | 完全无处理，初始化照常继续 | 硬件忙统计可能未使能，后续读取 `OneSecMibBucket` 可能无效，但没有任何错误回传路径 |
| L900-915 | `QBSS_LoadStatusClear` | `hc_get_qload_by_wdev` 返回 NULL | `if (pQloadCtrl)` 内部跳过，无日志 | 不是错误，但静默跳过意味着调用方不知道 wdev 对应的 qload_ctrl 不可用 |
| L508 | `MakeQBSSLoadIe` | `hc_get_qload_by_wdev` 返回 NULL | `pQloadCtrl && FlgQloadEnable` 自然短路 | 该 Beacon/ProbeResp 不包含 QBSS Load IE，无日志 |
| L678-680 | `QBSS_LoadUpdate` | 找不到有效 wdev | 打印 ERROR 日志，return | 仅在此处有日志，但调用方不感知此次更新被跳过 |
| L687-689 | `QBSS_LoadUpdate` | `FlgQloadEnable==0` 或 `FlgQloadAlarmIsSuspended` | 直接 return，无日志 | 正常运行时若刚初始化完或告警挂起，无提示 |
| L1017-1023 | `Set_QloadAlarmTimeThreshold_Proc` | 宏 `QLOAD_FUNC_BUSY_TIME_ALARM` 未定义 | 空操作，返回 `TRUE` | **用户通过 iwpriv 设置阈值，命令"成功"返回，但实际无任何效果** |
| L1045-1049 | `Set_QloadAlarmNumThreshold_Proc` | 同上 | 同上 | 同上 |
| L936-964 | `Show_QoSLoad_Proc` | `QLOAD_FUNC_BUSY_TIME_STATS` 未定义 | 打印一行 "not included" | 显示层告知用户，但无实际数据 |

---

## 八、涉及的其他模块名称

| 模块 | 文件路径 | 与本文件的交互方式 |
|---|---|---|
| **AP 核心** | `ap/ap.c` | 调用 `QBSS_LoadInit` |
| **AP 配置** | `ap/ap_cfg.c` | 注册 iwpriv 命令表(4条命令)；Beacon 变更时调用 `QBSS_LoadAlarmReset` |
| **Beacon 管理** | `common/bcn.c` | 调用 `MakeQBSSLoadIe`(Beacon 组装)、`QBSS_LoadIsAlarmIssued`(DTIM) |
| **FSM 状态机** | `common/fsm/ap_mgmt_sync.c` | 直接调用 `QBSS_LoadElementAppend`(Probe Response 同步) |
| **MLME 周期** | `common/mlme.c` | 调用 `update_ap_qload_to_bcn`(每秒)、`Show_QoSLoad_Proc`(macwd 条件) |
| **Auto Channel Select** | `ap/ap_autoChSel.c` | 调用 `QBSS_LoadIsBusyTimeAccepted`(ACS 过滤); 使用宏 `QLOAD_DOES_ALARM_OCCUR` |
| **硬件控制(HW CTRL)** | `hw_ctrl/hdev_ctrl.c` | 实现 `HcGetQloadCtrl`/`ByRf`/`hc_get_qload_by_wdev` |
| **ASIC 操作** | `hw_ctrl/cmm_asic.c` | 实现 `AsicSetChBusyStat`、`AsicGetChBusyCnt` |
| **硬件定时器** | `hw_ctrl/hw_ctrl.c` | `PRETBTT` 事件中直接调用 `QBSS_LoadUpdate` |
| **WAPP** | `feature/wapp/wapp.c` | 1 秒定时器调用 `QBSS_LoadUpdate`; MAP R2 时接收 sta_disassoc 通知 |
| **HotSpot 2.0** | `feature/hs_r2/hotspot.c` | 2 秒周期调用 `QBSS_LoadUpdate`; 实现独立 `hotspot_update_ap_qload_to_bcn` |
| **信道管理** | `common/cmm_cmd.c` | 信道重扫完成后调用 `QBSS_LoadAlarmResume` |
| **cfg80211** | `os/linux/cfg80211/cfg80211_vndr_ap.c` | beacon 周期变更时调用 `QBSS_LoadAlarmReset` |
| **WLAN 抽象层** | — | `wlan_operate_*`/`wlan_config_get_ch_band` 系列函数 |
| **MAC 表管理** | — | `entry_get`/`IS_ENTRY_CLIENT`/`mac_entry_delete`/`VALID_UCAST_ENTRY_WCID` |

---

## 九、汇总数据

### 1. 调用链总条数

**16 条** (含子调用链展开为 19 个独立入口路径)

### 2. 涉及文件清单（行号范围）

| 文件 | 行号范围 | 作用 |
|---|---|---|
| `ap/ap_qload.c` | L1-L1055 | 主分析文件 |
| `ap/ap.c` | L546 | 调用 QBSS_LoadInit |
| `ap/ap_cfg.c` | L610-618, L1680-1682, L2174(?), L2752, L11995 | 命令注册、QBSS_LoadAlarmReset 调用 |
| `ap/ap_autoChSel.c` | L733, L775 | 调用 QBSS_LoadIsBusyTimeAccepted |
| `common/bcn.c` | L1271, L1507 | 调用 MakeQBSSLoadIe、QBSS_LoadIsAlarmIssued |
| `common/mlme.c` | L2468-2469, L2501 | 调用 update_ap_qload_to_bcn、Show_QoSLoad_Proc |
| `common/fsm/ap_mgmt_sync.c` | L962-969 | 直接调用 QBSS_LoadElementAppend |
| `common/cmm_cmd.c` | L541 | 调用 QBSS_LoadAlarmResume |
| `hw_ctrl/hw_ctrl.c` | L1029-1033 | PRETBTT 中调用 QBSS_LoadUpdate |
| `hw_ctrl/hdev_ctrl.c` | L1239-1280(推测) | HcGetQloadCtrl 系列实现 |
| `hw_ctrl/cmm_asic.c` | — | AsicSetChBusyStat 实现 |
| `feature/wapp/wapp.c` | L2651 | 调用 QBSS_LoadUpdate |
| `feature/hs_r2/hotspot.c` | L1137-1145 | 调用 QBSS_LoadUpdate |
| `os/linux/cfg80211/cfg80211_vndr_ap.c` | L60-61 | 调用 QBSS_LoadAlarmReset |
| `include/ap/ap.h` | L446-461 | 函数声明 |
| `include/rtmp.h` | L5426-5482 | QLOAD_CTRL 结构定义、宏定义 |

### 3. 有条件声明无定义（在本仓库内不可见定义的函数）

见 3.2 节表格。主要集中在内核抽象层(OS 抽象、帧构建、WLAN 操作)、闭源 HW CTRL 层。

### 4. 条件编译宏出现位置汇总

共 **12 个条件编译宏**，详见第四节表格。最核心的子宏 `QLOAD_FUNC_BUSY_TIME_STATS` 和 `QLOAD_FUNC_BUSY_TIME_ALARM` 在 `rtmp.h:5449,5453` 中**无条件定义**，所以编译时默认启用。

### 5. 所有函数指针注册和调用位置

本文件无函数指针变量或 ops 结构体。4 个 proc 函数通过 ap_cfg.c 的静态 iwpriv 命令表注册。另有宏 `QLOAD_DOES_ALARM_OCCUR(pAd)` 和 `QLOAD_ALARM_EVER_OCCUR(pAd)` 通过 `HcGetQloadCtrl` 间接访问结构体成员——但这不是函数指针。详见第五节。

### 6. 所有返回值没被检查的地方

共 **19 处**（含 12 处 `HcGetQloadCtrl` 未检查），**关键风险**:

- **L301**: `AsicSetChBusyStat` 返回值不检查 → 硬件使能失败时无错误传播
- **L199**: `MiniportMMRequest` 返回值不检查 → Deauth 帧发送失败仍继续删除 mac_entry
- **L615, L829**: `UpdateBeaconHandler` 返回值不检查 → Beacon 更新触发失败无感知
- **L1020, L1048**: `os_str_tol` 返回值不检查 → 用户输入非法值时静默截断

### 7. 所有错误被静默消耗的地方

共 **8 处**，详见第七节。最严重的是:

1. `Set_QloadAlarmTimeThreshold_Proc` 和 `Set_QloadAlarmNumThreshold_Proc` 在宏 `QLOAD_FUNC_BUSY_TIME_ALARM` 未定义时返回 `TRUE`，用户以为设置生效
2. `AsicSetChBusyStat` 失败在 `QBSS_LoadInit` 中完全无处理
3. `MlmeAllocateMemory` 失败仅 continue 该 STA，影响范围较小

### 8. 涉及的其他模块名称

共 **13 个模块**（详见第八节），横跨 AP、配置、Beacon、MLME、ACS、硬件控制、WAPP、HotSpot、信道管理、cfg80211、WLAN 抽象、MAC 表管理。
