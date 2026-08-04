# 调用链追溯报告：`ap_qload.c`

- 文件路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
- 总行数：1055 行（`#ifdef AP_QLOAD_SUPPORT ... #endif`，无其他外层条件分支）
- 文件性质：QBSS Load 元素生成 + 信道繁忙度统计 + 繁忙告警机制

---

## 文件顶层防护宏

| 宏 | 定义位置 | 条件 | 本文件命中 |
|---|---|---|---|
| `AP_QLOAD_SUPPORT` | `rtmp_comm.h:59` | `CONFIG_AP_SUPPORT` 且未定义 `VENDOR_FEATURE3_SUPPORT` | **无条件编译**——全文件处于此宏内 |
| `QLOAD_FUNC_BUSY_TIME_STATS` | `rtmp.h:5449` | 在 struct `_QLOAD_CTRL` 定义中无条件定义 | **总是启用** |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | `rtmp.h:5453` | 在 struct `_QLOAD_CTRL` 定义中无条件定义 | **总是启用** |

> `AP_QLOAD_SUPPORT` 在当前配置下无条件启用，所以文件中所有条件编译 `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` / `QLOAD_FUNC_BUSY_TIME_STATS` 实际上都走编译路径。文件外部调用处也有 `#ifdef AP_QLOAD_SUPPORT` 包裹。

---

## 数据结构

**`struct _ELM_QBSS_LOAD`**（第 33-56 行）

```
ElementId (1B) | Length (1B) | StationCount (2B) | ChanUtil (1B) | AvalAdmCap (2B)
```

**`QLOAD_CTRL`**（`rtmp.h:5426-5482`）

核心字段：
- `FlgQloadEnable` —— 是否启用 QBSS Load 统计
- `QloadChanUtil` / `QloadChanUtilCcaNavTx` —— 最新信道利用率
- `QloadChanUtilTotal[TotalCcaNavTx]` —— 累计原始值
- `QloadChanUtilBeaconCnt` / `QloadChanUtilBeaconInt` —— 更新周期（默认 5 个 TBTT）
- `QloadLatestChannelBusyTimePri` / `QloadLatestChannelBusyTimeSec` —— 最新忙时
- `QloadBusyCountPri[20]` / `QloadBusyCountSec[20]` —— 忙时分布统计（`#ifdef QLOAD_FUNC_BUSY_TIME_STATS`）
- `FlgQloadAlarmIsSuspended`, `QloadAlarmBusyTimeThreshold`, `QloadAlarmBusyNumThreshold`, `QloadAlarmDuration`, `QloadAlarmNumber`, `FlgQloadAlarm` —— 告警相关（`#ifdef QLOAD_FUNC_BUSY_TIME_ALARM`）
- `QloadTimePeriodLast`, `QloadBusyTimeThreshold` —— 加速计算用

获取方式：
- `HcGetQloadCtrl(pAd)` —— 从 `pAd->hdev_ctrl->HwResourceCfg.PhyCtrl.QloadCtrl` 取指针，**永不返回 NULL**
- `HcGetQloadCtrlByRf(pAd, RfIC)` —— 按 RFIC 类型匹配，**可能返回 NULL**（`hdev_ctrl.c:1244`）
- `hc_get_qload_by_wdev(wdev)` —— 通过 wdev 取，**可能返回 NULL**（当 `HcIsRadioAcq` 失败时，`hdev_ctrl.c:1258-1261`）

---

## 调用链 1：QBSS_LoadInit —— 初始化

```
AP 初始化路径
└─ package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap.c:546
   └─ QBSS_LoadInit(pAd)                                          [ap_qload.c:278]
      ├─ for (IdBss = 0; IdBss < pAd->ApCfg.BssidNum; IdBss++)   [line 284]
      │  检查 wdev.bWmmCapable || IS_RRM_ENABLE(...)
      │
      ├─ HcGetQloadCtrlByRf(pAd, wmode_2_rfic(...))               [hdev_ctrl.c:1239]
      │  └─ 按 RFIC 位掩码匹配返回 QLOAD_CTRL*                  [返回值: line 291 if(!pQloadCtrl) continue; 已检查]
      │
      ├─ if (pQloadCtrl->FlgQloadEnable) continue;                [line 293-294]
      │
      ├─ pQloadCtrl->QloadChanUtilBeaconInt = 5;                  [line 299]
      │  （注释称 IEEE 默认 50，实际设 5——更频繁更新）
      │
      ├─ AsicSetChBusyStat(pAd, pQloadCtrl->FlgQloadEnable)       [cmm_asic.c:500]
      │  └─ arch_ops->archSetChBusyStat(pAd, enable)              [line 505]
      │      函数指针 ──── 有源码（具体芯片实现写入 hw 寄存器）
      │     [返回值: line 301 未检查，AsicNotSupportFunc 回退]
      │
      ├─ pQloadCtrl->QloadChanUtilTotal = 0;                      [line 303]
      │  pQloadCtrl->QloadChanUtilTotalCcaNavTx = 0;              [line 304]
      │  pQloadCtrl->QloadUpTimeLast = 0;                         [line 305]
      │
      ├─ [QLOAD_FUNC_BUSY_TIME_STATS — 总是启用]
      │   └─ NdisZeroMemory(QloadBusyCountPri, sizeof);           [line 309]
      │      NdisZeroMemory(QloadBusyCountSec, sizeof);           [line 310]
      │
      └─ [QLOAD_FUNC_BUSY_TIME_ALARM — 总是启用]
         ├─ pQloadCtrl->QloadAlarmBusyTimeThreshold = 0;          [line 315]
         │  默认值 0 = 告警禁用（需 `iwpriv ra0 set qloadalarmtimethres=90`）
         ├─ pQloadCtrl->QloadAlarmBusyNumThreshold = 10;          [line 316]
         └─ QBSS_LoadAlarmReset(pAd)                              [ap_qload.c:341]
            └─ QBSS_LoadAlarmBusyTimeThresholdReset(pAd, BeaconPeriod) [ap_qload.c:249]
               ├─ pQloadCtrl->QloadBusyTimeThreshold = TimePeriod;
               │   *= pQloadCtrl->QloadAlarmBusyTimeThreshold;    [=0 时结果=0]
               │   /= 100;
               │   <<= 10;    /* 毫秒转微秒 */
               └─ [返回值: void]
```

---

## 调用链 2：make_beacon / MakeProbeResp -> MakeQBSSLoadIe -> QBSS_LoadElementAppend

```
Beacon/ProbeResponse 帧构建路径
└─ package/mtk/drivers/mt_wifi7/src/mt_wifi/common/bcn.c:1271
   └─ MakeQBSSLoadIe(pAd, wdev, pMbss, apidx, &FrameLen, pFrame) [ap_qload.c:495]
      ├─ hc_get_qload_by_wdev(wdev)                               [hdev_ctrl.c:1253]
      │  ├─ HcIsRadioAcq(wdev)                                    [hdev_ctrl.c:443]
      │  │  └─ ctrl->hdev_ops->radio_state(wdev)                  [line 451]
      │  │      函数指针 ──── 有源码
      │  │     [返回值: 如果 ops 未注册返回 FALSE]
      │  └─ hc_get_hdev_ctrl(wdev)
      │  [返回值: line 508 if(pQloadCtrl && FlgQloadEnable != 0) 已检查]
      │
      ├─ [CONFIG_HOTSPOT_R2 — 条件编译]
      │  if (pMbss->HotSpotCtrl.QLoadTestEnable == 1)             [line 510]
      │  └─ QBSS_LoadElementAppend_HSTEST(pAd, pFrame+FrameLen, apidx) [ap_qload.c:521]
      │     ├─ HcGetQloadCtrl(pAd)                                [hdev_ctrl.c:1274]
      │     │  [返回值: line 531 if(FlgQloadEnable==0) return 0; 已检查字段但未检查指针]
      │     ├─ 填充 struct _ELM_QBSS_LOAD
      │     │  StationCount = pAd->ApCfg.MBSSID[apidx].HotSpotCtrl.QLoadStaCnt
      │     │  ChanUtil     = pAd->ApCfg.MBSSID[apidx].HotSpotCtrl.QLoadCU
      │     │  AvalAdmCap   = 0xffff (代表 1 秒)
      │     └─ MakeOutgoingFrame(pBeaconBuf, &ElmLen, ...)        [NDIS 宏]
      │        填写 802.11 帧的 I.E.
      │        [返回值: 实际返回 ElmLen, MakeOutgoingFrame 内部不检查]
      │
      └─ [else / 默认路径]
         QBSS_LoadElementAppend(pAd, pFrame+FrameLen, pQloadCtrl, apidx) [ap_qload.c:570]
         ├─ if (pQloadCtrl->FlgQloadEnable == 0) return 0;        [line 576]
         ├─ if (!(apidx < MAX_BEACON_NUM)) return 0;              [line 579]
         ├─ 填充 struct _ELM_QBSS_LOAD
         │  StationCount = pAd->ApCfg.MBSSID[apidx].StaCount
         │  ChanUtil     = pQloadCtrl->QloadChanUtilCcaNavTx
         │  AvalAdmCap   = 0x7a12 (代表 1 秒)
         └─ MakeOutgoingFrame(pBeaconBuf, &ElmLen, ...)           [NDIS 宏]
```

**Probe Response 同路径（`ap_mgmt_sync.c:960-969`）**
```
ap_mgmt_sync.c:960-969
  ├─ hc_get_qload_by_wdev(wdev)
  ├─ [CONFIG_HOTSPOT_R2 同样分支]
  └─ QBSS_LoadElementAppend(pAd, pOutBuffer+FrameLen, pQloadCtrl, wdev->func_idx)
```

---

## 调用链 3：update_ap_qload_to_bcn -> QBSS_LoadUpdate （秒级周期入口）

```
mlme.c:2469  ApMlmePeriodicExec（每秒）
  └─ update_ap_qload_to_bcn(pAd)                                  [ap_qload.c:597]
     ├─ NdisGetSystemUpTime(&UpTime)                              [line 605, void]
     │  └─ RtmpOsGetSystemUpTime / *time = jiffies
     │  [输出: UpTime 以 OS_HZ 为单位，用于计算时间差]
     │
     ├─ QBSS_LoadUpdate(pAd, UpTime)                              [ap_qload.c:646]
     │  （见调用链 4）
     │
     └─ if (Mlme.OneSecPeriodicRound % QloadChanUtilBeaconInt == 0) [line 607]
        for (BssIdx = 0; BssIdx < BssidNum; BssIdx++)            [line 608]
           └─ UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG))
              [返回值: void]

hw_ctrl.c:1033  BCN_UPDATE_PRETBTT 事件处理
  ├─ NdisGetSystemUpTime(&UpTime)
  └─ QBSS_LoadUpdate(pAd, UpTime)                                 [相同核心函数]

wapp.c:2651  wapp_bss_load_check（OCE 路径）
  ├─ NdisGetSystemUpTime(&up_time)
  └─ QBSS_LoadUpdate(ad, up_time)

hotspot.c:1137-1145  hotspot_update_ap_qload_to_bcn
  ├─ NdisGetSystemUpTime(&UpTime)
  ├─ QBSS_LoadUpdate(pAd, UpTime)
  └─ UpdateBeaconHandler(...)
```

### 调用链 4：QBSS_LoadUpdate —— 核心统计函数

```
QBSS_LoadUpdate(pAd, UpTime)                                       [ap_qload.c:646]
│
├─ HcGetQloadCtrl(pAd)                                             [hdev_ctrl.c:1274]
│  [返回值: line 683 if(!pQloadCtrl) return; ——防御性检查，实际 HcGetQloadCtrl 永不返回 NULL]
│
├─ for BssIdx 查找第一个有效 wdev                                 [line 671-676]
│  if((wdev == NULL) || (wdev->pHObj == NULL)) { ERROR; return; } [line 678-681]
│  [返回值: 检查，无有效 wdev 则退出]
│
├─ if((FlgQloadEnable == 0) || (FlgQloadAlarmIsSuspended == TRUE)) return; [line 687-689]
│
├─ 时间周期重新计算                                                [line 692-707]
│  if(UpTime > 0 && QloadUpTimeLast > 0 && UpTime > QloadUpTimeLast)
│  ├─ TimePeriod = (UpTime - QloadUpTimeLast) * 1000 / OS_HZ
│  └─ [QLOAD_FUNC_BUSY_TIME_ALARM]
│     if(TimePeriod != QloadTimePeriodLast)
│        QBSS_LoadAlarmBusyTimeThresholdReset(pAd, TimePeriod)    [ap_qload.c:249]
│        └─ 重算 QloadBusyTimeThreshold
│
├─ pQloadCtrl->QloadUpTimeLast = UpTime;                          [line 710]
│
├─ [DOT11_N_SUPPORT] 次信道统计                                    [line 712-761]
│  ├─ hc_radio_query_by_wdev(wdev, &oper)                         [hdev_ctrl.c:424]
│  │  └─ ctrl->hdev_ops->radio_info(wdev, &oper)                 [line 432]
│  │      函数指针 ──── 有源码
│  │  [返回值: line 716 if(...!=HC_STATUS_OK) return; 已检查]
│  │
│  ├─ if(oper.ext_cha != 0 && oper.ht_bw != 0)                   [line 719-720]
│  │  ├─ [OFFCHANNEL_SCAN_FEATURE] 额外检查扫描状态               [line 721-724]
│  │  ├─ [ACS_CTCC_SUPPORT] auto_ch_ctrl 状态检查                 [line 727-730]
│  │  ├─ BusyTimeCcaNavTx = OneSecMibBucket.ChannelBusyTimeCcaNavTx [line 736]
│  │  ├─ pQloadCtrl->QloadLatestChannelBusyTimeSec = ...         [line 737]
│  │  ├─ [QLOAD_FUNC_BUSY_TIME_STATS]                             [line 738-748]
│  │  │  统计次信道忙时分布到 QloadBusyCountSec[]
│  │  │  边界检查: if(BusyTimeId >= QLOAD_BUSY_INTERVALS) BusyTimeId=19  [已做]
│  │  │  边界检查: if(BusyTimeId < ARRAY_SIZE(...)) 才写入         [已做]
│  │  └─ [QLOAD_FUNC_BUSY_TIME_ALARM] 次信道告警门限检查          [line 749-759]
│  │     if(!Suspended && Threshold>0 && BusyTime>=Threshold)
│  │        FlgIsBusyOverThreshold = TRUE
│  │
│  ├─ 主信道忙时读取                                              [line 767-768]
│  │  BusyTime = OneSecMibBucket.ChannelBusyTime
│  │  BusyTimeCcaNavTx = OneSecMibBucket.ChannelBusyTimeCcaNavTx
│  │  注释: line 765 "BusyTime = AsicGetChBusyCnt(pAd, 0);" 被注释替换为 MIB bucket 读取
│  ├─ pQloadCtrl->QloadLatestChannelBusyTimePri = BusyTimeCcaNavTx [line 770]
│  ├─ [QLOAD_FUNC_BUSY_TIME_STATS] 主信道忙时分布统计             [line 771-781]
│  │  同次信道逻辑，写入 QloadBusyCountPri[]
│  └─ [QLOAD_FUNC_BUSY_TIME_ALARM] 主信道告警门限检查             [line 782-792]
│     同次信道逻辑，设置 FlgIsBusyOverThreshold
│
├─ 累计                                                            [line 794-795]
│  pQloadCtrl->QloadChanUtilTotal += BusyTime;
│  pQloadCtrl->QloadChanUtilTotalCcaNavTx += BusyTimeCcaNavTx;
│
├─ 更新信道利用率 (每 QloadChanUtilBeaconInt 次 TBTT)             [line 798-832]
│  if(++QloadChanUtilBeaconCnt >= QloadChanUtilBeaconInt)         [line 798]
│  ├─ ChanUtilNu = QloadChanUtilTotal * 255
│  ├─ ChanUtilNuCcaNavTx = QloadChanUtilTotalCcaNavTx * 255
│  ├─ ChanUtilDe = QloadChanUtilBeaconInt * 1000000
│  ├─ [OCE_SUPPORT] SameChanUtil 比较                             [line 805-813]
│  │  └─ IS_OCE_ENABLE(wdev) — 条件编译
│  ├─ QloadChanUtil = (UINT8)(ChanUtilNu / ChanUtilDe)           [line 815]
│  │  QloadChanUtilCcaNavTx = (UINT8)(ChanUtilNuCcaNavTx / ChanUtilDe)
│  ├─ if(...>>= 255) 限幅到 255                                   [line 818-821]
│  ├─ 计数器归零                                                  [line 824-826]
│  └─ [OCE_SUPPORT] if(util changed) UpdateBeaconHandler(...)     [line 828-829]
│
└─ [QLOAD_FUNC_BUSY_TIME_ALARM] 告警逻辑                          [line 834-880]
   ├─ if(!Suspended && Threshold > 0) { ... } else { 清除 }      [line 837-879]
   │
   ├─ if(FlgIsBusyOverThreshold == TRUE)                          [line 842]
   │  └─ if(QloadAlarmDuration == 0)
   │     ├─ QloadAlarmBusyNum++                                   [line 845]
   │     └─ if(QloadAlarmBusyNum >= QloadAlarmBusyNumThreshold)   [line 847-848]
   │        ├─ FlgIsAlarmNeeded = TRUE
   │        └─ QloadAlarmDuration++                               [line 854]
   │
   ├─ else: QloadAlarmBusyNum = 0                                 [line 858]
   │
   ├─ if(QloadAlarmDuration > 0) 冷却期计数                        [line 860-870]
   │  ├─ QloadAlarmDuration++
   │  └─ if(++QloadAlarmDuration >= QBSS_LOAD_ALARM_DURATION)     [line 865]
   │     ├─ QloadAlarmDuration = 0   ← 冷却结束，可重新告警
   │     └─ QloadAlarmBusyNum = 0
   │
   └─ if(FlgIsAlarmNeeded == TRUE)
      └─ QBSS_LoadAlarm(pAd)                                      [ap_qload.c:114]
```

### 调用链 5：QBSS_LoadAlarm —— 告警触发处理

```
QBSS_LoadAlarm(pAd)                                                [ap_qload.c:114]
  （此函数仅在 QLOAD_FUNC_BUSY_TIME_ALARM + QLOAD_FUNC_BUSY_TIME_ALARM 双重保护下编译，
   但这个宏在内核总是定义，所以总是编译）

  ├─ HcGetQloadCtrl(pAd) -> pQloadCtrl                           [hdev_ctrl.c:1274]
  │  [返回值: 未检查，但此函数永不返回 NULL]
  │
  ├─ QBSS_LoadAlarmSuspend(pAd)                                   [ap_qload.c:395]
  │  └─ pQloadCtrl->FlgQloadAlarmIsSuspended = TRUE
  │     （告警触发后立即挂起，防止重入）
  │
  ├─ pQloadCtrl->QloadAlarmNumber++;                              [line 129]
  │
  ├─ [SW_CONNECT_SUPPORT]                                         [line 130-132]
  │  skip_kick = hc_is_sw_sta_enable(pAd) ? TRUE : FALSE;
  │
  ├─ [DOT11_N_SUPPORT + DOT11N_DRAFT3] 双重嵌套条件编译           [line 134-228]
  │  for (i = 0; i < BssidNum && i < MAX_BEACON_NUM; i++)        [line 137]
  │  ├─ wlan_operate_get_ext_cha(wdev)                            [line 139]
  │  ├─ wlan_operate_get_ht_bw(wdev)                              [line 140]
  │  ├─ wlan_config_get_ch_band(wdev)                             [line 144]
  │  └─ if(ext_cha != 0 && ht_bw != HT_BW_20 && band == 24G)    [line 142-144]
  │     ├─ 遍历所有关联站点:                                       [line 152-211]
  │     │  for(StaId=0; VALID_UCAST_ENTRY_WCID(pAd, StaId); StaId++)
  │     │  ├─ entry_get(pAd, StaId)                               [line 153]
  │     │  ├─ if(!IS_ENTRY_CLIENT) continue;
  │     │  ├─ if(Sst != SST_ASSOC) continue;
  │     │  ├─ [SW_CONNECT_SUPPORT] hc_is_sw_wcid(pAd, StaId)     [line 163]
  │     │  │  如果软件 STA 则跳过不踢
  │     │  └─ if(BSS2040CoexistenceMgmtSupport && !skip_kick)    [line 167]
  │     │     ├─ RTMPSendWirelessEvent(pAd, IW_AGEOUT_EVENT_FLAG, ...)[line 172]
  │     │     ├─ MlmeAllocateMemory(pAd, &pOutBuffer)             [line 180]
  │     │     │  [返回值: line 182 if(NStatus!=NDIS_STATUS_SUCCESS) continue; 已检查]
  │     │     ├─ MgtMacHeaderInit(pAd, &DeAuthHdr, SUBTYPE_DEAUTH, ...)[line 191]
  │     │     ├─ MakeOutgoingFrame(pOutBuffer, &FrameLen, ...)    [NDIS 宏]
  │     │     ├─ MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL) [line 199]
  │     │     │  [返回值: 未检查 —— void 函数]
  │     │     ├─ MlmeFreeMemory(pOutBuffer)                       [line 200]
  │     │     ├─ [MAP_R2] wapp_handle_sta_disassoc(pAd, ...)      [line 206-207]
  │     │     │  [返回值: 未检查]
  │     │     └─ mac_entry_delete(pAd, pEntry, TRUE)              [line 209]
  │     │        [返回值: 未检查]
  │     │
  │     ├─ wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE)   [line 215]
  │     │  [返回值: 未检查]
  │     ├─ pQloadCtrl->FlgQloadAlarm = TRUE;                      [line 217]
  │     └─ QBSS_LoadAlarmResume(pAd)                              [ap_qload.c:370]
  │        └─ FlgQloadAlarmIsSuspended = FALSE
  │
  │  [else — 不满足 ext_cha/ht_bw/band 条件时的分支]              [line 222-228]
  │  └─ RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...)    [line 227]
  │     发送信道重扫描命令
  │     [返回值: 未检查]
  │
  └─ [注: else 分支无法访问到 for 循环外部。实际上告警处理有两个互斥路径:
       1. 如果当前是 40MHz 且 2.4G → 降为 20MHz，踢不支持 2040Coex 的 STA
       2. 如果已经是 20MHz → 发送信道重扫命令]
```

---

## 调用链 6：QBSS_LoadIsBusyTimeAccepted —— 自动信道选择的忙时过滤

```
ap_autoChSel.c:733  APAutoSelectChannel 信道排序
  └─ QBSS_LoadIsBusyTimeAccepted(pAd, chanbusytime[channel_index]) [ap_qload.c:478]
     ├─ [QLOAD_FUNC_BUSY_TIME_ALARM]
     │  ├─ if(QloadAlarmBusyTimeThreshold == 0) return TRUE;     [line 485]
     │  │  ← 默认情况！阈值=0 表示"总是接受"
     │  └─ if(BusyTime >= QloadBusyTimeThreshold) return FALSE;   [line 488-489]
     │     忙时超过门限则跳过此信道
     └─ return TRUE;                                              [line 492]

ap_autoChSel.c:775  第二趟信道选择（dirtyness=30-32 候选）
  └─ 同上
```

---

## 调用链 7：QBSS_LoadIsAlarmIssued —— Beacon 中检查告警标志

```
bcn.c:1507  DTIM Beacon 发送前
  └─ FlgQloadIsAlarmIssued = QBSS_LoadIsAlarmIssued(pAd)         [ap_qload.c:448]
     ├─ [QLOAD_FUNC_BUSY_TIME_ALARM]
     │  ├─ BOOLEAN FlgQloadAlarm = pQloadCtrl->FlgQloadAlarm;    [line 453]
     │  ├─ pQloadCtrl->FlgQloadAlarm = FALSE;                     [line 455]
     │  │  ← 边读边清除！
     │  └─ return FlgQloadAlarm;                                  [line 456]
     └─ [else] return FALSE;                                      [line 458]
```

---

## 调用链 8：QBSS_LoadAlarmReset —— 告警重置（外部触发）

```
外部触发路径:
├─ Set_QloadAlarmTimeThreshold_Proc (iwpriv qloadalarmtimethres) [ap_qload.c:1015]
│  ├─ HcGetQloadCtrl(pAd)                                        [hdev_ctrl.c:1274]
│  ├─ os_str_tol(Arg, 0, 10)                                     [line 1020]
│  ├─ pQloadCtrl->QloadAlarmBusyTimeThreshold = (UCHAR) result
│  ├─ QBSS_LoadAlarmReset(pAd)                                   [ap_qload.c:341]
│  └─ pQloadCtrl->QloadTimePeriodLast = BeaconPeriod
│
├─ cfg80211_vndr_ap.c:61  设置 BeaconPeriod 时
│  └─ QBSS_LoadAlarmReset(pAd)
│
└─ ap_cfg.c:11995  AP 配置变更时
   └─ QBSS_LoadAlarmReset(pAd)
```

---

## 调用链 9：Set_QloadAlarmNumThreshold_Proc —— 告警次数门限设置

```
iwpriv qloadalarmnumthres                                         [ap_qload.c:1043]
├─ HcGetQloadCtrl(pAd)
└─ os_str_tol(Arg, 0, 10)  → QloadAlarmBusyNumThreshold
```

---

## 调用链 10：Show_QoSLoad_Proc —— 诊断输出

```
├─ iwpriv ra0 qload (ap_cfg.c:2752)                              [ap_qload.c:934]
├─ mlme.c:2501 macwd > 1 自动触发                                 [ap_qload.c:2501]
│  └─ 当 Beacon 连续未发送时，自动 dump 负载统计

函数体:
├─ HcGetQloadCtrl(pAd)                                            [line 939]
├─ [QLOAD_FUNC_BUSY_TIME_STATS]                                   [line 936-961]
│  ├─ MTWF_PRINT 主信道忙时分布表                                 [line 942-950]
│  └─ MTWF_PRINT 次信道忙时分布表                                 [line 953-960]
└─ [else] MTWF_PRINT "Busy time statistics is not included"       [line 963]
```

---

## 调用链 11：Set_QloadClr_Proc —— 清除统计

```
iwpriv ra0 qloadclr                                               [ap_qload.c:985]
├─ for (i = 0; i < WDEV_NUM_MAX; i++)                            [line 990]
│  ├─ pAd->wdev_list[i] -> wdev
│  └─ QBSS_LoadStatusClear(wdev)                                  [ap_qload.c:898]
│     ├─ hc_get_qload_by_wdev(wdev)                               [hdev_ctrl.c:1253]
│     │  [返回值: if(pQloadCtrl) 安全使用]
│     ├─ [QLOAD_FUNC_BUSY_TIME_STATS] NdisZeroMemory(...)         [line 905-906]
│     └─ [QLOAD_FUNC_BUSY_TIME_ALARM] 字段清零                    [line 910-913]
```

---

## 调用链 12：QBSS_LoadBusyTimeGet —— 平均忙时读取

```
QloadChanUtilTotal / QloadChanUtilBeaconCnt                       [ap_qload.c:420]
除数保护: if(cnt == 0) return QloadChanUtilTotal  (返回累计值而非除零)
```

---

## 调用链 13：QBSS_LoadAlarmResume —— 恢复告警

```
cmm_cmd.c:541  信道重扫命令完成时                                 [ap_qload.c:370]
ap_qload.c:218  QBSS_LoadAlarm 内降带宽成功后                    [ap_qload.c:370]
  └─ FlgQloadAlarmIsSuspended = FALSE
```

---

## 条件编译宏出现位置汇总

| 宏 | 出现位置（本文件） | 说明 |
|---|---|---|
| `AP_QLOAD_SUPPORT` | 第 31 行（`#ifdef` 开）、1054 行（`#endif` 关） | 全文件外层保护，**当前配置无条件启用** |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | 80, 87, 94, 260, 313, 344, 352, 373, 377, 398, 402, 451, 459, 482, 491, 655, 658, 699, 706, 749, 759, 782, 792, 834, 880, 908, 914, 1017, 1023, 1045, 1049 | **总是启用**（rtmp.h:5453 无条件定义） |
| `QLOAD_FUNC_BUSY_TIME_STATS` | 307, 311, 738, 748, 771, 781, 903, 907, 936, 964 | **总是启用**（rtmp.h:5449 无条件定义） |
| `DOT11_N_SUPPORT` | 119, 126, 134, 221 | 外部宏 |
| `DOT11N_DRAFT3` | 120, 125, 135, 220 | 外部宏 |
| `SW_CONNECT_SUPPORT` | 130, 131, 162, 165 | 外部宏 |
| `CONFIG_HOTSPOT_R2` | 509, 520, 551 | 外部宏 |
| `MAP_R2` | 205 | 外部宏 |
| `OCE_SUPPORT` | 659, 661, 669, 805, 813, 827, 829 | 外部宏 |
| `ACS_CTCC_SUPPORT` | 666, 669, 727 | 外部宏 |
| `OFFCHANNEL_SCAN_FEATURE` | 721 | 外部宏 |

---

## 函数指针注册和调用位置

### 本文件直接/间接调用的函数指针

| 函数指针 | 定义/赋值处 | 本文件调用点 | 边界类型 |
|---|---|---|---|
| `hdev_ops->radio_state()` | 闭源芯片驱动 | `hdev_ctrl.c:451`（`HcIsRadioAcq` 内） | **有源码** |
| `hdev_ops->radio_info()` | 闭源芯片驱动 | `hdev_ctrl.c:432`（`hc_radio_query_by_wdev` 内） | **有源码** |
| `arch_ops->archSetChBusyStat()` | 闭源芯片驱动 | `cmm_asic.c:505`（`AsicSetChBusyStat` 内） | **有源码** |

这三个函数指针在编译时由芯片驱动注册到 `hdev_ctrl` / `arch_ops` 结构中，本文件/本驱动模块无法静态追踪注册点。

### 间接 NDIS 函数指针

| 函数 | 实现位置 | 边界 |
|---|---|---|
| `MiniportMMRequest` | NDIS 层 | 封装了 skb 的发送 |
| `MlmeAllocateMemory` / `MlmeFreeMemory` | NDIS 层 | 分配/释放管理帧内存 |
| `MgtMacHeaderInit` | NDIS 层 | 构造 802.11 帧头 |
| `MakeOutgoingFrame` | 宏 | NDIS 帧组装宏 |
| `RTEnqueueInternalCmd` | 命令队列 | 内部命令入队 |
| `RTMPSendWirelessEvent` | 无线事件 | 发送无线事件到用户态 |
| `mac_entry_delete` | MAC 表 | 删除 MAC 表项 |
| `UpdateBeaconHandler` | Beacon 管理 | 触发 Beacon 更新 |
| `wapp_handle_sta_disassoc` | WAPP | MAP R2 路径 |
| `hc_is_sw_sta_enable` / `hc_is_sw_wcid` | hw_ctrl | 软件 STA 检查 |

---

## 返回值未检查的位置

| 行号 | 调用者 | 调用函数 | 未检查内容 |
|---|---|---|---|
| 199 | `QBSS_LoadAlarm` | `MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL)` | Deauth 帧发送结果未检查 |
| 207 | `QBSS_LoadAlarm` | `wapp_handle_sta_disassoc(pAd, ...)` | MAP R2 去关联通知结果 |
| 209 | `QBSS_LoadAlarm` | `mac_entry_delete(pAd, pEntry, TRUE)` | MAC 表项删除结果 |
| 215 | `QBSS_LoadAlarm` | `wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE)` | 带宽设置结果 |
| 227 | `QBSS_LoadAlarm` | `RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...)` | 信道重扫命令入队结果 |
| 301 | `QBSS_LoadInit` | `AsicSetChBusyStat(pAd, ...)` | 硬件信道忙统计使能结果 |

> 说明：`HcGetQloadCtrl` 永不返回 NULL，所以其返回值实际上不需要检查（但代码中 line 662→683 防御性检查了）。`HcGetQloadCtrlByRf` 和 `hc_get_qload_by_wdev` 可能返回 NULL，代码在 291、508、900、962 处做了检查。

---

## 错误被静默消耗的位置

| 行号 | 调用者 | 场景 | 处理方式 |
|---|---|---|---|
| 183-188 | `QBSS_LoadAlarm` | `MlmeAllocateMemory` 失败 | 打印一行 `MTWF_DBG` 日志后 `continue`（跳过此 STA，不影响其他 STA） |
| 199 | `QBSS_LoadAlarm` | `MiniportMMRequest` 失败（void 函数） | 完全无处理，继续 `MlmeFreeMemory` 释放 |
| 207 | `QBSS_LoadAlarm` | `wapp_handle_sta_disassoc` 失败（void 函数） | 完全无处理 |
| 209 | `QBSS_LoadAlarm` | `mac_entry_delete` 失败 | 完全无处理 |
| 215 | `QBSS_LoadAlarm` | `wlan_operate_set_ht_bw` 失败 | 完全无处理，继续标记 `FlgQloadAlarm = TRUE` |
| 227 | `QBSS_LoadAlarm` | `RTEnqueueInternalCmd` 入队失败 | 完全无处理，告警已触发但切换信道命令丢失 |
| 301 | `QBSS_LoadInit` | `AsicSetChBusyStat` 失败 | 完全无处理，初始化照常继续 |

---

## 涉及的其他模块名称

| 模块 | 文件路径 | 关系 |
|---|---|---|
| **AP 核心** | `ap/ap.c` | 调用 `QBSS_LoadInit` |
| **AP 配置** | `ap/ap_cfg.c` | 注册 iwpriv 命令表（`qload`, `qloadclr`, `qloadalarmtimethres`, `qloadalarmnumthres`）；调用 `QBSS_LoadAlarmReset` |
| **Beacon 管理** | `common/bcn.c` | 调用 `MakeQBSSLoadIe`、`QBSS_LoadIsAlarmIssued` |
| **MLME 周期** | `common/mlme.c` | 调用 `update_ap_qload_to_bcn`、`Show_QoSLoad_Proc` |
| **硬件控制** | `hw_ctrl/hdev_ctrl.c` | 实现 `HcGetQloadCtrl`、`HcGetQloadCtrlByRf`、`hc_get_qload_by_wdev`、`hc_radio_query_by_wdev` |
| **ASIC 操作** | `hw_ctrl/cmm_asic.c` | 实现 `AsicSetChBusyStat`（→ 有源码函数指针） |
| **Beacon 更新硬件触发** | `hw_ctrl/hw_ctrl.c` | PRETBTT 事件中调用 `QBSS_LoadUpdate` |
| **信道管理** | `common/cmm_cmd.c` | 信道重扫命令完成后调用 `QBSS_LoadAlarmResume` |
| **自动信道选择** | `ap/ap_autoChSel.c` | 调用 `QBSS_LoadIsBusyTimeAccepted` |
| **OCE/WAPP** | `feature/wapp/wapp.c` | `wapp_bss_load_check` 调用 `QBSS_LoadUpdate` |
| **HotSpot 2.0** | `feature/hs_r2/hotspot.c` | `hotspot_update_ap_qload_to_bcn` 调用 `QBSS_LoadUpdate` |
| **cfg80211 厂商命令** | `os/linux/cfg80211/cfg80211_vndr_ap.c` | 调用 `QBSS_LoadAlarmReset` |
| **Probe Response 构建** | `common/fsm/ap_mgmt_sync.c` | 调用 `QBSS_LoadElementAppend` |
| **cfg80211 驱动接口** | `os/linux/cfg80211/cfg80211drv.c` | 调用 `HcGetQloadCtrl` |

---

## 有条件声明但本文件内无定义的函数名

（本文件是调用者/使用者，以下函数在外部文件中实现，本文件只有 `#include "rt_config.h"` 间接引入的声明。）

| 函数名 | 声明位置 | 实现文件 |
|---|---|---|
| `HcGetQloadCtrl` | `include/hdev_ctrl.h:197` | `hw_ctrl/hdev_ctrl.c:1274` |
| `HcGetQloadCtrlByRf` | `include/hdev_ctrl.h:195` | `hw_ctrl/hdev_ctrl.c:1239` |
| `hc_get_qload_by_wdev` | `include/hdev_ctrl.h:196` | `hw_ctrl/hdev_ctrl.c:1253` |
| `hc_radio_query_by_wdev` | `include/hdev_ctrl.h:212` | `hw_ctrl/hdev_ctrl.c:424` |
| `HcGetAutoChCtrl` | `include/hdev_ctrl.h:198` | `hw_ctrl/hdev_ctrl.c:1286` |
| `AsicSetChBusyStat` | `include/hw_ctrl/cmm_asic.h:183` | `hw_ctrl/cmm_asic.c:500` |
| `NdisGetSystemUpTime` | `include/os/rt_linux.h:623` | inline: `*time = jiffies` |
| `NdisZeroMemory` | NDIS 封装 | `memset` |
| `MakeOutgoingFrame` | NDIS 宏 | 组装 802.11 帧 |
| `MlmeAllocateMemory` | NDIS | 管理帧内存分配 |
| `MlmeFreeMemory` | NDIS | 管理帧内存释放 |
| `MiniportMMRequest` | NDIS | 发送管理帧 |
| `MgtMacHeaderInit` | NDIS | 构造 MAC 帧头 |
| `RTEnqueueInternalCmd` | 内部命令队列 | 命令入队 |
| `RTMPSendWirelessEvent` | 无线事件 | 发送事件到用户态 |
| `UpdateBeaconHandler` | common | 触发 Beacon 更新 |
| `mac_entry_delete` | MAC 表 | 删除 STA 表项 |
| `wapp_handle_sta_disassoc` | WAPP | MAP R2 去关联 |
| `wlan_operate_get_ext_cha` / `wlan_operate_get_ht_bw` / `wlan_operate_set_ht_bw` | Wi-Fi 操作 | 信道带宽操作 |
| `wlan_config_get_ch_band` | Wi-Fi 配置 | 获取信道频段 |
| `entry_get` / `IS_ENTRY_CLIENT` | MAC 表宏 | STA 表项访问 |
| `hc_is_sw_sta_enable` / `hc_is_sw_wcid` | hw_ctrl | 软件 STA 判断 |
| `HcIsRadioAcq` | `hdev_ctrl.h` | `hdev_ctrl.c:443` |

---

## 汇总数据

### 1. 调用链总条数

**13 条**（编号见上）：
1. `QBSS_LoadInit`（初始化）
2. `MakeQBSSLoadIe` → `QBSS_LoadElementAppend[_HSTEST]`（帧元素写入）
3. `update_ap_qload_to_bcn`（秒级周期入口）
4. `QBSS_LoadUpdate`（核心统计）
5. `QBSS_LoadAlarm`（告警处理）
6. `QBSS_LoadIsBusyTimeAccepted`（ACS 忙时过滤）
7. `QBSS_LoadIsAlarmIssued`（Beacon 告警标志检查）
8. `QBSS_LoadAlarmReset`（告警重置）
9. `Set_QloadAlarmNumThreshold_Proc`（告警次数门限设置）
10. `Show_QoSLoad_Proc`（诊断输出）
11. `Set_QloadClr_Proc`（统计清除）
12. `QBSS_LoadBusyTimeGet`（平均忙时读取）
13. `QBSS_LoadAlarmResume`（恢复告警）

### 2. 涉及文件清单（行号范围）

| 文件 | 行号范围 | 代码量 |
|---|---|---|
| `ap/ap_qload.c` | 1-1055（全文件） | 1055 行 |
| `ap/ap.c` | 546 | 1 行 |
| `ap/ap_cfg.c` | 610-615, 1679-1682, 2751-2752, 11995 | ~10 行 |
| `common/bcn.c` | 1271, 1507 | 2 行 |
| `common/mlme.c` | 2468-2469, 2501 | 3 行 |
| `common/cmm_cmd.c` | 541 | 1 行 |
| `common/fsm/ap_mgmt_sync.c` | 960-969 | ~10 行 |
| `hw_ctrl/hdev_ctrl.c` | 424-438, 1239-1268, 1274-1281 | ~50 行 |
| `hw_ctrl/cmm_asic.c` | 500-511 | 12 行 |
| `hw_ctrl/hw_ctrl.c` | 1025-1034 | 10 行 |
| `feature/wapp/wapp.c` | 2636-2652 | 17 行 |
| `feature/hs_r2/hotspot.c` | 1137-1160 | 24 行 |
| `ap/ap_autoChSel.c` | 326, 733, 775, 2803, 3519 | 5 行 |
| `os/linux/cfg80211/cfg80211_vndr_ap.c` | 59-62 | 4 行 |
| `include/ap/ap.h` | 445-462 | 18 行 |
| `include/hdev_ctrl.h` | 195-197, 212 | 4 行 |
| `include/rtmp.h` | 5426-5482, 5463-5464 | ~60 行（struct + 宏） |
| `include/rtmp_comm.h` | 56-61 | 6 行 |

### 3. 有条件声明无定义的函数名

本文件内无本地 `static` 声明后无定义的情况。声明即有定义（内部函数 `QBSS_LoadAlarm`, `QBSS_LoadAlarmBusyTimeThresholdReset`, `QBSS_LoadAlarmSuspend` 均在条件编译内声明+定义一致）。外部函数见上方表格。

### 4. 条件编译宏出现位置汇总

见上方表格，共 12 个条件编译宏在本文件中出现。其中 `QLOAD_FUNC_BUSY_TIME_ALARM` 和 `QLOAD_FUNC_BUSY_TIME_STATS` 在 `rtmp.h` 中无条件定义，实际总是启用。

### 5. 函数指针注册和调用位置

| 函数指针 | 调用位置 | 注册位置 |
|---|---|---|
| `hdev_ops->radio_state()` | `hdev_ctrl.c:451` | 闭源芯片驱动（不可静态追踪） |
| `hdev_ops->radio_info()` | `hdev_ctrl.c:432` | 闭源芯片驱动 |
| `arch_ops->archSetChBusyStat()` | `cmm_asic.c:505` | 闭源芯片驱动 |

### 6. 返回值未检查的位置

| 行号 | 文件 | 调用函数 | 调用者 |
|---|---|---|---|
| 199 | ap_qload.c | `MiniportMMRequest` | `QBSS_LoadAlarm` |
| 207 | ap_qload.c | `wapp_handle_sta_disassoc` | `QBSS_LoadAlarm` |
| 209 | ap_qload.c | `mac_entry_delete` | `QBSS_LoadAlarm` |
| 215 | ap_qload.c | `wlan_operate_set_ht_bw` | `QBSS_LoadAlarm` |
| 227 | ap_qload.c | `RTEnqueueInternalCmd` | `QBSS_LoadAlarm` |
| 301 | ap_qload.c | `AsicSetChBusyStat` | `QBSS_LoadInit` |

### 7. 错误被静默消耗的位置

| 行号 | 失败场景 | 后续行为 | 风险 |
|---|---|---|---|
| 183-188 | `MlmeAllocateMemory` 失败 | 打印一行日志后 `continue` | 该 STA 不被踢出，但其他 STA 继续处理 |
| 199 | `MiniportMMRequest` 发送 Deauth 失败 | 继续释放内存，无反馈 | STA 可能未收到 Deauth 但已被从 MAC 表删除 |
| 207 | `wapp_handle_sta_disassoc` 失败 | 无反馈 | MAP 控制器可能状态不同步 |
| 215 | `wlan_operate_set_ht_bw` 设置 20MHz 失败 | 仍标记 `FlgQloadAlarm=TRUE` 并恢复告警 | 带宽未实际切换，但系统认为已切换 |
| 227 | `RTEnqueueInternalCmd` 命令入队失败 | 无反馈 | 告警已触发但切换信道命令丢失，系统自以为已在切换 |
| 301 | `AsicSetChBusyStat` 硬件寄存器写入失败 | 初始化照常完成 | 忙时统计始终为 0，所有 QBSS Load 功能退化 |

### 8. 涉及的其他模块名称

见上方"涉及的其他模块名称"表格，共 14 个模块。
