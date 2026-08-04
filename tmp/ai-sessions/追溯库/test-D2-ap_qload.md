# 追溯分析报告：`ap_qload.c`

## 文件基本信息

- **路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
- **行数**: 1055 行
- **整体保护宏**: `#ifdef AP_QLOAD_SUPPORT` → `#endif`（第31行–第1054行）
- **功能**: 802.11e QBSS（QBSS Load）信道利用率测量与超忙告警机制。提供STA计数、信道利用率（CCA/Nav/Tx）、可用容量通告、信道过忙告警及自动降带宽/切信道功能。

---

## 一、全部调用链（入口函数 → 目标函数，含行号）

### 1.1 文件内部调用链

#### 链1: `QBSS_LoadInit` → 内部/外部函数
```
入口: ap_qload.c:278 → HcGetQloadCtrlByRf (hdev_ctrl.c:1234)
入口: ap_qload.c:278 → wmode_2_rfic (外部)
入口: ap_qload.c:301 → AsicSetChBusyStat (外部)
入口: ap_qload.c:309-310 → NdisZeroMemory (外部)  [#ifdef QLOAD_FUNC_BUSY_TIME_STATS]
入口: ap_qload.c:315-318 → QBSS_LoadAlarmReset (ap_qload.c:341)  [#ifdef QLOAD_FUNC_BUSY_TIME_ALARM]
```

#### 链2: `QBSS_LoadAlarmReset` (341) → 内部函数
```
ap_qload.c:341 → QBSS_LoadAlarmBusyTimeThresholdReset (ap_qload.c:249)
ap_qload.c:345 → HcGetQloadCtrl (hdev_ctrl.c:1274)
  → QBSS_LoadAlarmBusyTimeThresholdReset (249):
    → HcGetQloadCtrl (hdev_ctrl.c:1274)
```

#### 链3: `QBSS_LoadAlarmResume` (370) → 外部函数
```
ap_qload.c:370 → HcGetQloadCtrl (hdev_ctrl.c:1274)
```

#### 链4: `QBSS_LoadAlarmSuspend` (395, static) → 外部函数
```
ap_qload.c:395 → HcGetQloadCtrl (hdev_ctrl.c:1274)
```

#### 链5: `QBSS_LoadBusyTimeGet` (420) → 外部函数
```
ap_qload.c:420 → HcGetQloadCtrl (hdev_ctrl.c:1274)
```

#### 链6: `QBSS_LoadIsAlarmIssued` (448) → 外部函数
```
ap_qload.c:448 → HcGetQloadCtrl (hdev_ctrl.c:1274)
```

#### 链7: `QBSS_LoadIsBusyTimeAccepted` (478) → 外部函数
```
ap_qload.c:478 → HcGetQloadCtrl (hdev_ctrl.c:1274)
```

#### 链8: `MakeQBSSLoadIe` (495) → 内部/外部函数
```
ap_qload.c:495 → hc_get_qload_by_wdev (hdev_ctrl.c:1253)
  → 若 HotSpotCtrl.QLoadTestEnable==1:
    → QBSS_LoadElementAppend_HSTEST (ap_qload.c:521)  [#ifdef CONFIG_HOTSPOT_R2]
  → 否则:
    → QBSS_LoadElementAppend (ap_qload.c:570)
```

#### 链9: `QBSS_LoadElementAppend_HSTEST` (521) → 外部函数
```
ap_qload.c:521 → HcGetQloadCtrl (hdev_ctrl.c:1274)
ap_qload.c:546 → MakeOutgoingFrame (外部)
ap_qload.c:541 → le2cpu16 (外部, 宏？)
```

#### 链10: `QBSS_LoadElementAppend` (570) → 外部函数
```
ap_qload.c:570 → le2cpu16 (外部, 宏/内联)
ap_qload.c:591 → MakeOutgoingFrame (外部)
```

#### 链11: `update_ap_qload_to_bcn` (597) → 内部/外部函数
```
ap_qload.c:597 → HcGetQloadCtrl (hdev_ctrl.c:1274)
ap_qload.c:605 → NdisGetSystemUpTime (外部)
ap_qload.c:606 → QBSS_LoadUpdate (ap_qload.c:646)
ap_qload.c:615 → UpdateBeaconHandler (外部)  [循环内]
```

#### 链12: `QBSS_LoadUpdate` (646) → 全部调用

这是本文件最复杂的函数，涉及大量条件编译：

```
QBSS_LoadUpdate (646):
├── HcGetQloadCtrl (hdev_ctrl.c:1274)
├── HcGetAutoChCtrl (外部)  [#if defined(ACS_CTCC_SUPPORT) || defined(OCE_SUPPORT)]
├── QBSS_LoadAlarmBusyTimeThresholdReset (ap_qload.c:249)  [第702行, #ifdef QLOAD_FUNC_BUSY_TIME_ALARM]
├── hc_radio_query_by_wdev (外部)  [第716行, #ifdef DOT11_N_SUPPORT]
│   └── 返回值检查: != HC_STATUS_OK 则 return
├── UpdateBeaconHandler (外部)  [第829行, #ifdef OCE_SUPPORT, 条件内]
└── QBSS_LoadAlarm (ap_qload.c:114)  [第873行, #ifdef QLOAD_FUNC_BUSY_TIME_ALARM]
```

#### 链13: `QBSS_LoadAlarm` (114, static) → 全部调用

```
QBSS_LoadAlarm (114):
├── HcGetQloadCtrl (hdev_ctrl.c:1274)  [第117行]
├── QBSS_LoadAlarmSuspend (ap_qload.c:395)  [第128行]
├── hc_is_sw_sta_enable (外部)  [第131行, #ifdef SW_CONNECT_SUPPORT]
├── wlan_operate_get_ext_cha (外部)  [第139行]
├── wlan_operate_get_ht_bw (外部)  [第140行]
├── wlan_config_get_ch_band (外部)  [第144行]
├── entry_get (外部)  [第153行]
├── IS_ENTRY_CLIENT (宏)  [第156行]
├── hc_is_sw_wcid (外部)  [第163行, #ifdef SW_CONNECT_SUPPORT]
├── RTMPSendWirelessEvent (外部)  [第172行]
├── MlmeAllocateMemory (外部)  [第180行]
│   └── 返回值检查: != NDIS_STATUS_SUCCESS → continue
├── MgtMacHeaderInit (外部)  [第191行]
├── MakeOutgoingFrame (外部)  [第195行]
├── MiniportMMRequest (外部)  [第199行]
├── MlmeFreeMemory (外部)  [第200行]
├── wapp_handle_sta_disassoc (外部)  [第207行, #ifdef MAP_R2]
├── mac_entry_delete (外部)  [第209行]
├── wlan_operate_set_ht_bw (外部)  [第215行]
├── QBSS_LoadAlarmResume (ap_qload.c:370)  [第218行]
└── RTEnqueueInternalCmd (外部)  [第227行]
```

#### 链14: `QBSS_LoadStatusClear` (898) → 外部函数
```
ap_qload.c:898 → hc_get_qload_by_wdev (hdev_ctrl.c:1253)
ap_qload.c:905-906 → NdisZeroMemory (外部)  [#ifdef QLOAD_FUNC_BUSY_TIME_STATS]
```

#### 链15: `Show_QoSLoad_Proc` (934) → 外部函数
```
ap_qload.c:934 → HcGetQloadCtrl (hdev_ctrl.c:1274)
```

#### 链16: `Set_QloadClr_Proc` (985) → 内部函数
```
ap_qload.c:985 → QBSS_LoadStatusClear (ap_qload.c:898)  [循环内]
```

#### 链17: `Set_QloadAlarmTimeThreshold_Proc` (1015) → 内部/外部函数
```
ap_qload.c:1015 → HcGetQloadCtrl (hdev_ctrl.c:1274)  [#ifdef QLOAD_FUNC_BUSY_TIME_ALARM]
ap_qload.c:1015 → os_str_tol (外部)
ap_qload.c:1021 → QBSS_LoadAlarmReset (ap_qload.c:341)
```

#### 链18: `Set_QloadAlarmNumThreshold_Proc` (1043) → 外部函数
```
ap_qload.c:1043 → HcGetQloadCtrl (hdev_ctrl.c:1274)  [#ifdef QLOAD_FUNC_BUSY_TIME_ALARM]
ap_qload.c:1043 → os_str_tol (外部)
```

### 1.2 文件外部调用本文件的函数（调用者记录）

| 本文件入口函数 | 调用者位置（文件:行号） |
|---|---|
| `QBSS_LoadInit` | `ap/ap.c:546` |
| `QBSS_LoadAlarmReset` | `ap/ap_cfg.c:11995`, `cfg80211/cfg80211_vndr_ap.c:61` |
| `QBSS_LoadAlarmResume` | `common/cmm_cmd.c:541` |
| `MakeQBSSLoadIe` | `common/bcn.c:1271` |
| `update_ap_qload_to_bcn` | `common/mlme.c:2469` |
| `QBSS_LoadUpdate` | `hw_ctrl/hw_ctrl.c:1033`, `feature/wapp/wapp.c:2651`, `feature/hs_r2/hotspot.c:1145` |
| `Show_QoSLoad_Proc` | `ap/ap_cfg.c:2752`（注册为iwpriv命令）, `common/mlme.c:2501` |
| `Set_QloadClr_Proc` | `ap/ap_cfg.c:1680`（注册为iwpriv命令） |
| `Set_QloadAlarmTimeThreshold_Proc` | `ap/ap_cfg.c:1681`（注册为iwpriv命令） |
| `Set_QloadAlarmNumThreshold_Proc` | `ap/ap_cfg.c:1682`（注册为iwpriv命令） |
| `QBSS_LoadIsAlarmIssued` | `common/bcn.c:1507` |
| `QBSS_LoadIsBusyTimeAccepted` | `ap/ap_autoChSel.c:733`、`ap/ap_autoChSel.c:775` |
| `QBSS_LoadStatusClear` | `ap/ap_autoChSel.c`（推测） |
| `QBSS_LoadElementAppend` | `common/fsm/ap_mgmt_sync.c:969` |
| `QBSS_LoadElementAppend_HSTEST` | `common/fsm/ap_mgmt_sync.c:966` |

---

## 二、每个函数的调用处代码摘要

### `QBSS_LoadInit` (L278)
```
调用处代码摘要:
for (IdBss = 0; IdBss < pAd->ApCfg.BssidNum && IdBss < MAX_BEACON_NUM; IdBss++) {
    if (wdev.bWmmCapable || IS_RRM_ENABLE(...)) {
        pQloadCtrl = HcGetQloadCtrlByRf(pAd, wmode_2_rfic(wdev.PhyMode));
        if (!pQloadCtrl) continue;
        if (pQloadCtrl->FlgQloadEnable) continue;
        pQloadCtrl->FlgQloadEnable = TRUE;
        AsicSetChBusyStat(pAd, pQloadCtrl->FlgQloadEnable);
        // ... init fields ...
        QBSS_LoadAlarmReset(pAd);  // #ifdef QLOAD_FUNC_BUSY_TIME_ALARM
    }
}
返回值处理: VOID，不返回
异常路径: pQloadCtrl==NULL → continue; FlgQloadEnable已置位 → continue
关键变量: pQloadCtrl->FlgQloadEnable, QloadChanUtilBeaconInt=5
```

### `QBSS_LoadAlarmReset` (L341)
```
调用处代码摘要:
pQloadCtrl = HcGetQloadCtrl(pAd);
pQloadCtrl->FlgQloadAlarm = FALSE;
pQloadCtrl->QloadAlarmDuration = 0;
pQloadCtrl->QloadAlarmNumber = 0;
pQloadCtrl->FlgQloadAlarmIsSuspended = FALSE;
QBSS_LoadAlarmBusyTimeThresholdReset(pAd, pAd->CommonCfg.BeaconPeriod);
返回值处理: VOID，不返回
```

### `QBSS_LoadAlarmResume` (L370)
```
调用处代码摘要:
pQloadCtrl->FlgQloadAlarmIsSuspended = FALSE;
返回值处理: VOID
```

### `QBSS_LoadAlarmSuspend` (L395，static)
```
调用处代码摘要:
pQloadCtrl->FlgQloadAlarmIsSuspended = TRUE;
返回值处理: VOID
```

### `QBSS_LoadBusyTimeGet` (L420)
```
调用处代码摘要:
if (pQloadCtrl->QloadChanUtilBeaconCnt == 0)
    return pQloadCtrl->QloadChanUtilTotal;
return (pQloadCtrl->QloadChanUtilTotal / pQloadCtrl->QloadChanUtilBeaconCnt);
返回值处理: 返回UINT32平均忙时间
```

### `QBSS_LoadIsAlarmIssued` (L448)
```
调用处代码摘要:
BOOLEAN FlgQloadAlarm = pQloadCtrl->FlgQloadAlarm;
pQloadCtrl->FlgQloadAlarm = FALSE;  // 读后清零
return FlgQloadAlarm;
返回值处理: 返回BOOLEAN，外部调用者bcn.c:1507使用该返回值
```

### `QBSS_LoadIsBusyTimeAccepted` (L478)
```
调用处代码摘要:
if (pQloadCtrl->QloadAlarmBusyTimeThreshold == 0)
    return TRUE;  // 始终OK
if (BusyTime >= pQloadCtrl->QloadBusyTimeThreshold)
    return FALSE;
return TRUE;
异常路径: threshold==0 → 总是返回TRUE，告警被禁用
```

### `MakeQBSSLoadIe` (L495)
```
调用处代码摘要:
pQloadCtrl = hc_get_qload_by_wdev(wdev);
if (pQloadCtrl && pQloadCtrl->FlgQloadEnable != 0) {
    if (pMbss->HotSpotCtrl.QLoadTestEnable == 1)
        FrameLen += QBSS_LoadElementAppend_HSTEST(...);
    else if (pMbss->HotSpotCtrl.QLoadTestEnable == 0)
        FrameLen += QBSS_LoadElementAppend(...);
}
*pFrameLen = FrameLen;
异常路径: pQloadCtrl==NULL || FlgQloadEnable==0 → 不追加任何元素
```

### `QBSS_LoadElementAppend_HSTEST` (L521, `#ifdef CONFIG_HOTSPOT_R2`)
```
调用处代码摘要:
if (pQloadCtrl->FlgQloadEnable == 0) return 0;
if (!(apidx < MAX_BEACON_NUM)) return 0;
// 填充QBSS Load结构体
MakeOutgoingFrame(pBeaconBuf, &ElmLen, sizeof(struct _ELM_QBSS_LOAD), pLoad, END_OF_ARGS);
return ElmLen;
```

### `QBSS_LoadElementAppend` (L570)
```
调用处代码摘要:
if (pQloadCtrl->FlgQloadEnable == 0) return 0;
if (!(apidx < MAX_BEACON_NUM)) return 0;
// 填充QBSS Load结构体
MakeOutgoingFrame(pBeaconBuf, &ElmLen, sizeof(struct _ELM_QBSS_LOAD), pLoad, END_OF_ARGS);
return ElmLen;
```

### `update_ap_qload_to_bcn` (L597)
```
调用处代码摘要:
NdisGetSystemUpTime(&UpTime);
QBSS_LoadUpdate(pAd, UpTime);
if ((pAd->Mlme.OneSecPeriodicRound % pQloadCtrl->QloadChanUtilBeaconInt) == 0) {
    for (BssIdx = 0; BssIdx < pAd->ApCfg.BssidNum && BssIdx < MAX_BEACON_NUM; BssIdx++) {
        wdev = &pAd->ApCfg.MBSSID[BssIdx].wdev;
        pMbss = wdev->func_dev;
        if (pMbss) {
            if (wdev->bAllowBeaconing)
                UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG));
        }
    }
}
异常路径: pMbss==NULL → 跳过该BSS; bAllowBeaconing==FALSE → 跳过
```

### `QBSS_LoadUpdate` (L646)
```
调用处代码摘要:
// 寻找第一个有效wdev
for (BssIdx = 0; BssIdx < pAd->ApCfg.BssidNum; BssIdx++) {
    wdev = &pAd->ApCfg.MBSSID[BssIdx].wdev;
    if (wdev != NULL && wdev->pHObj != NULL) break;
    wdev = NULL;
}
if (wdev==NULL || wdev->pHObj==NULL) { ERROR LOG; return; }
if (!pQloadCtrl) return;
if (FlgQloadEnable==0 || FlgQloadAlarmIsSuspended==TRUE) return;

// 时间周期重算
if (UpTime>0 && last>0 && UpTime>last)
    TimePeriod = (UpTime - last)*1000/OS_HZ;

// DOT11_N_SUPPORT: 查询射频信息
hc_radio_query_by_wdev(wdev, &oper);
if (oper.ext_cha != 0 && oper.ht_bw != 0 && ...)
    BusyTimeCcaNavTx = pAd->OneSecMibBucket.ChannelBusyTimeCcaNavTx;

// 主信道统计
BusyTime = pAd->OneSecMibBucket.ChannelBusyTime;
BusyTimeCcaNavTx = pAd->OneSecMibBucket.ChannelBusyTimeCcaNavTx;

// 积累 → 每QloadChanUtilBeaconInt次 → 计算利用率 → 重置累加器

// QLOAD_FUNC_BUSY_TIME_ALARM: 判断是否触发告警
if (FlgIsBusyOverThreshold && QloadAlarmDuration==0) {
    QloadAlarmBusyNum++;
    if (QloadAlarmBusyNum >= QloadAlarmBusyNumThreshold) {
        FlgIsAlarmNeeded = TRUE;
        QloadAlarmDuration++;
    }
}
if (FlgIsAlarmNeeded) QBSS_LoadAlarm(pAd);
异常路径: wdev==NULL → 直接return; pQloadCtrl==NULL → return; hc_radio_query_by_wdev失败 → return
```

### `QBSS_LoadAlarm` (L114, static)
```
调用处代码摘要:
pQloadCtrl = HcGetQloadCtrl(pAd);
QBSS_LoadAlarmSuspend(pAd);
// 遍历所有BSS、所有STA
for (i = 0; i < pAd->ApCfg.BssidNum && i < MAX_BEACON_NUM; i++) {
    // 检查是否在2.4G、非20MHz带宽
    if (op_ext_cha!=0 && op_ht_bw!=HT_BW_20 && ch_band==2.4G) {
        // 遍历所有STA，踢出不支持D3 2040Coex的
        for (StaId = 0; VALID_UCAST_ENTRY_WCID(pAd, StaId); StaId++) {
            pEntry = entry_get(pAd, StaId);
            if (!IS_ENTRY_CLIENT(pEntry)) continue;
            if (pEntry->Sst != SST_ASSOC) continue;
            // 发Deauth → mac_entry_delete
        }
        // 降带宽到HT_BW_20
        wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE);
        pQloadCtrl->FlgQloadAlarm = TRUE;
        QBSS_LoadAlarmResume(pAd);
    } else {
        // 已在20MHz → 切信道
        RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...);
    }
}
异常路径: MlmeAllocateMemory失败 → continue跳过该STA
```

### `QBSS_LoadStatusClear` (L898)
```
调用处代码摘要:
pQloadCtrl = hc_get_qload_by_wdev(wdev);
if (pQloadCtrl) {
    NdisZeroMemory(QloadBusyCountPri, sizeof(...));   // #ifdef QLOAD_FUNC_BUSY_TIME_STATS
    NdisZeroMemory(QloadBusyCountSec, sizeof(...));   // #ifdef QLOAD_FUNC_BUSY_TIME_STATS
    // #ifdef QLOAD_FUNC_BUSY_TIME_ALARM: 清零告警变量
}
```

### `Show_QoSLoad_Proc` (L934)
```
调用处代码摘要:
// #ifdef QLOAD_FUNC_BUSY_TIME_STATS → 打印忙时间统计
// #else → 打印"不包含统计"
```

### `Set_QloadClr_Proc` (L985)
```
调用处代码摘要:
for (i = 0; i < WDEV_NUM_MAX; i++) {
    wdev = pAd->wdev_list[i];
    if (wdev != NULL) QBSS_LoadStatusClear(wdev);
}
```

### `Set_QloadAlarmTimeThreshold_Proc` (L1015)
```
调用处代码摘要:
pQloadCtrl->QloadAlarmBusyTimeThreshold = (UCHAR)os_str_tol(Arg, 0, 10);
QBSS_LoadAlarmReset(pAd);
pQloadCtrl->QloadTimePeriodLast = pAd->CommonCfg.BeaconPeriod;
```

### `Set_QloadAlarmNumThreshold_Proc` (L1043)
```
调用处代码摘要:
pQloadCtrl->QloadAlarmBusyNumThreshold = (UCHAR)os_str_tol(Arg, 0, 10);
```

---

## 三、有条件声明（在条件编译下才有定义）的函数

### 3.1 本文件内有条件编译保护的函数

| 函数名 | 保护宏 | 行号 |
|---|---|---|
| `QBSS_LoadAlarm` (static) | `QLOAD_FUNC_BUSY_TIME_ALARM` | L82声明/L114定义 |
| `QBSS_LoadAlarmBusyTimeThresholdReset` (static) | `QLOAD_FUNC_BUSY_TIME_ALARM` | L84声明/L249定义 |
| `QBSS_LoadElementAppend_HSTEST` | `CONFIG_HOTSPOT_R2` | L521-550 |

### 3.2 外部调用——存在声明但无定义风险

以下函数在 `hdev_ctrl.h`/`rtmp.h`/`ap.h` 中有声明，**但实际定义在条件编译保护下**：

| 函数名 | 声明位置 | 定义保护条件 |
|---|---|---|
| `HcGetQloadCtrl` | `hdev_ctrl.h:197` | `#ifdef AP_QLOAD_SUPPORT` (hdev_ctrl.c:1281) |
| `HcGetQloadCtrlByRf` | `hdev_ctrl.h:195` | `#ifdef AP_QLOAD_SUPPORT` (hdev_ctrl.c:1247) |
| `hc_get_qload_by_wdev` | `hdev_ctrl.h:196` | `#ifdef AP_QLOAD_SUPPORT` (hdev_ctrl.c:1261) |

⚠ **注意**: `QLOAD_FUNC_BUSY_TIME_ALARM` 和 `QLOAD_FUNC_BUSY_TIME_STATS` 在 `rtmp.h:5449,5453` 结构体定义中用 `#define` **无条件地硬编码了**。这意味着只要 `AP_QLOAD_SUPPORT` 被定义，这两个宏必然生效。但外部调用者如果不包含同样的 `rtmp.h`，或者通过不同路径包含到不同副本，可能存在不一致。

### 3.3 本文件引用的外部函数（声明在头文件，定义在其他.c中）

以下函数在本文件内被调用，但本文件不包含其定义：

| 函数 | 头文件声明 |
|---|---|
| `HcGetQloadCtrl` | `include/hdev_ctrl.h:197` |
| `HcGetQloadCtrlByRf` | `include/hdev_ctrl.h:195` |
| `hc_get_qload_by_wdev` | `include/hdev_ctrl.h:196` |
| `HcGetAutoChCtrl` | 未在本文件直接引用但通过宏调用 |
| `AsicSetChBusyStat` | ASIC层 |
| `NdisZeroMemory` | NDIS包装 |
| `NdisGetSystemUpTime` | NDIS包装 |
| `MakeOutgoingFrame` | 帧构造 |
| `MlmeAllocateMemory` | MLME |
| `MlmeFreeMemory` | MLME |
| `MgtMacHeaderInit` | 帧构造 |
| `MiniportMMRequest` | Miniport层 |
| `wlan_operate_get_ext_cha` | WLAN配置层 |
| `wlan_operate_get_ht_bw` | WLAN配置层 |
| `wlan_config_get_ch_band` | WLAN配置层 |
| `wlan_operate_set_ht_bw` | WLAN配置层 |
| `entry_get` | MAC表 |
| `RTMPSendWirelessEvent` | 无线事件 |
| `mac_entry_delete` | MAC表管理 |
| `RTEnqueueInternalCmd` | 内部命令队列 |
| `UpdateBeaconHandler` | Beacon管理 |
| `hc_radio_query_by_wdev` | 硬件控制层 |
| `hc_is_sw_sta_enable` | 软件连接 |
| `hc_is_sw_wcid` | 软件连接 |
| `os_str_tol` | OS抽象层 |
| `le2cpu16` | 字节序（可能是宏） |
| `wapp_handle_sta_disassoc` | WAPP（MAP R2） |
| `IS_OCE_ENABLE` | OCE宏 |
| `IS_MAP_ENABLE`/`IS_MAP_R2_ENABLE` | MAP宏 |
| `scan_in_run_state` | 扫描模块 |

---

## 四、条件编译宏出现位置汇总

| 宏名 | 出现行号 | 作用 |
|---|---|---|
| `AP_QLOAD_SUPPORT` | L31, L1054 | **整个文件的编译开关** |
| `DOT11K_RRM_SUPPORT` | L286-288 | RRM能力检查 |
| `QLOAD_FUNC_BUSY_TIME_STATS` | L307-311, L738-748, L771-781, L903-907, L936-964 | 忙时间统计（struct内#define） |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | L80-87, L94-260, L313-319, L344-352, L373-378, L398-403, L451-460, L482-493, L655-658, L699-706, L749-758, L782-792, L834-880, L908-914, L1017-1023, L1045-1050 | **告警机制**（struct内#define） |
| `DOT11_N_SUPPORT` | L119-126, L134-135, L220-221, L712 | 802.11n HT支持 |
| `DOT11N_DRAFT3` | L120-125, L135, L220 | 11n Draft3（HT 20/40 coex） |
| `SW_CONNECT_SUPPORT` | L130-132, L162-165 | 软件STA连接 |
| `CONFIG_HOTSPOT_R2` | L509-513, L520-551 | HotSpot 2.0 R2 |
| `MAP_R2` | L205-208 | MAP R2 WAPP |
| `OCE_SUPPORT` | L659-661, L668-669, L805-813, L827-830 | OCE（优化连接体验） |
| `ACS_CTCC_SUPPORT` | L666-669, L727-730 | 中国电信ACS |
| `OFFCHANNEL_SCAN_FEATURE` | L721-724 | 离信道扫描 |

---

## 五、所有函数指针注册和调用位置

### 5.1 iwpriv 命令注册（在 `ap_cfg.c` 中通过 `struct iwpriv_cmd` 表注册）

本文件的以下函数通过 `ap_cfg.c` 的静态命令表注册为 iwpriv 命令：

| iwpriv 命令字符串 | 处理函数 | 注册位置（ap_cfg.c） | 本文件行号 |
|---|---|---|---|
| `qload` | `Show_QoSLoad_Proc` | `ap_cfg.c:2752` | L934 |
| `qloadclr` | `Set_QloadClr_Proc` | `ap_cfg.c:1680` | L985 |
| `qloadalarmtimethres` | `Set_QloadAlarmTimeThreshold_Proc` | `ap_cfg.c:1681` | L1015 |
| `qloadalarmnumthres` | `Set_QloadAlarmNumThreshold_Proc` | `ap_cfg.c:1682` | L1043 |
| `qload_bss` | `Set_Qload_Bss` | `ap_cfg.c:2174` |（在ap_cfg.c中定义，本文件不包含） |

**这些注册是通过 `iwpriv_cmd` 结构体数组静态完成，运行时不涉及动态函数指针注册。**

### 5.2 函数指针在本文件内的使用

**本文件内没有函数指针调用。** 全部调用都是直接函数调用。

### 5.3 其他模块通过函数指针调用本文件的函数

本文件没有函数被其他模块以函数指针方式调用——API头文件 `ap/ap.h` 中声明的都是普通函数声明，外部模块通过符号直接链接调用。

---

## 六、所有返回值没被检查的地方

| 行号 | 调用者 | 调用语句 | 返回值类型 | 说明 |
|---|---|---|---|---|
| **L191** | `QBSS_LoadAlarm` | `MgtMacHeaderInit(pAd, &DeAuthHdr, SUBTYPE_DEAUTH, ...)` | 未检查（返回类型未知） | Deauth帧头构造失败→发送静默失败 |
| **L195** | `QBSS_LoadAlarm` | `MakeOutgoingFrame(pOutBuffer, &FrameLen, ...)` | `ULONG`（实际ElmLen） | 帧封装失败→后续MMRequest发送错误数据 |
| **L199** | `QBSS_LoadAlarm` | `MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL)` | `NDIS_STATUS` | MM发送失败→Deauth帧未发出 |
| **L215** | `QBSS_LoadAlarm` | `wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE)` | `INT`/`VOID`? | 降带宽失败→条件满足但动作未生效 |
| **L227** | `QBSS_LoadAlarm` | `RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...)` | `INT`/状态码 | 切信道命令入队失败→信道切换未执行 |
| **L546** | `QBSS_LoadElementAppend_HSTEST` | `MakeOutgoingFrame(pBeaconBuf, &ElmLen, ...)` | `ULONG` | 帧封装失败→IE未正确写入Beacon |
| **L591** | `QBSS_LoadElementAppend` | `MakeOutgoingFrame(pBeaconBuf, &ElmLen, ...)` | `ULONG` | 同上 |
| **L615** | `update_ap_qload_to_bcn` | `UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG))` | `INT`/状态码 | Beacon更新失败→Beacon中QLoad IE过期 |
| **L829** | `QBSS_LoadUpdate` | `UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG))` (OCE) | `INT`/状态码 | OCE情况下的Beacon更新失败 |
| **L200** | `QBSS_LoadAlarm` | `MlmeFreeMemory(pOutBuffer)` | `VOID` | 无返回值，OK |

### 补充说明

- **L716**: `hc_radio_query_by_wdev` —— **有检查**：`if (hc_radio_query_by_wdev(wdev, &oper) != HC_STATUS_OK) return;`（正确做法）
- **L180-188**: `MlmeAllocateMemory` —— **有检查**：`if (NStatus != NDIS_STATUS_SUCCESS) { ... continue; }`（正确做法）
- **L152**: `VALID_UCAST_ENTRY_WCID` 是宏，作为循环条件使用，OK
- **L156**: `IS_ENTRY_CLIENT(pEntry)` 返回值作为条件判断，OK

---

## 七、所有错误被静默消耗的地方

| 行号 | 位置 | 错误场景 | 处理方式 |
|---|---|---|---|
| **L182-188** | `QBSS_LoadAlarm` | `MlmeAllocateMemory` 失败 | 打印" MlmeAllocateMemory fail ..\n"，`continue`跳过该STA——**日志级别DBG_LVL_INFO（非ERROR），生产环境不会输出** |
| **L678-L680** | `QBSS_LoadUpdate` | `wdev==NULL || wdev->pHObj==NULL` | 打印`DBG_LVL_ERROR`日志，`return`——**有错误级别日志** |
| **L683** | `QBSS_LoadUpdate` | `pQloadCtrl==NULL` | **静默return，无日志** |
| **L687-689** | `QBSS_LoadUpdate` | `FlgQloadEnable==0` 或 `FlgQloadAlarmIsSuspended==TRUE` | **静默return，无日志** |
| **L576-577** | `QBSS_LoadElementAppend` | `FlgQloadEnable==0` | **静默return 0，无日志** |
| **L531-532** | `QBSS_LoadElementAppend_HSTEST` | `FlgQloadEnable==0` | **静默return 0，无日志** |
| **L425-426** | `QBSS_LoadBusyTimeGet` | `QloadChanUtilBeaconCnt==0` | 返回 `QloadChanUtilTotal` 作为fallback，无日志——**逻辑上设计如此，非错误** |
| **L716-717** | `QBSS_LoadUpdate` | `hc_radio_query_by_wdev` 失败 | `return`——无额外日志，但hc_radio_query_by_wdev内部可能已有日志 |
| **L613** | `update_ap_qload_to_bcn` | `pMbss==NULL` | **静默跳过该BSS，无日志** |
| **L614** | `update_ap_qload_to_bcn` | `bAllowBeaconing==FALSE` | **静默跳过该BSS，无日志** |
| **L291-292** | `QBSS_LoadInit` | `pQloadCtrl==NULL` | `continue`——**静默跳过，无日志** |

### 特别标注：第683行的 `-517` 类似场景

`QBSS_LoadUpdate` 第683行：
```c
if (!pQloadCtrl)
    return;
```

这是**完全的静默消耗**——`HcGetQloadCtrl` 返回NULL时直接return，不打印任何日志，调用者（`update_ap_qload_to_bcn`、`hw_ctrl.c`、`wapp.c`、`hotspot.c`）完全不知道本次更新没有执行。

对比第678行（有 `DBG_LVL_ERROR` 级别日志），第683行是更隐蔽的错误——它发生在 `HcGetQloadCtrl` 可能返回NULL的**运行态**场景（例如hdev_ctrl尚未初始化完成、或已经销毁），这种NULL在probe早期是正常的（-517对应EPROBE_DEFER），但在**运行态**就表示系统状态异常。

---

## 八、涉及的其他模块名称

| 模块分类 | 模块/文件名 | 关联方式 |
|---|---|---|
| **硬件控制层** | `hw_ctrl/hdev_ctrl.c` | 提供 `HcGetQloadCtrl`、`HcGetQloadCtrlByRf`、`hc_get_qload_by_wdev` 实现 |
| **硬件控制层** | `hw_ctrl/hw_ctrl.c` | 调用 `QBSS_LoadUpdate`（周期定时） |
| **AP核心** | `ap/ap.c` | 调用 `QBSS_LoadInit`（ap初始化） |
| **AP配置** | `ap/ap_cfg.c` | 注册所有iwpriv命令 + 调用 `QBSS_LoadAlarmReset` |
| **AP自动信道选择** | `ap/ap_autoChSel.c` | 调用 `QBSS_LoadIsBusyTimeAccepted` |
| **Beacon管理** | `common/bcn.c` | 调用 `MakeQBSSLoadIe`、`QBSS_LoadIsAlarmIssued` |
| **MLME** | `common/mlme.c` | 调用 `update_ap_qload_to_bcn`、`Show_QoSLoad_Proc` |
| **通用命令** | `common/cmm_cmd.c` | 调用 `QBSS_LoadAlarmResume` |
| **AP管理同步** | `common/fsm/ap_mgmt_sync.c` | 调用 `QBSS_LoadElementAppend`、`QBSS_LoadElementAppend_HSTEST` |
| **cfg80211** | `os/linux/cfg80211/cfg80211_vndr_ap.c` | 调用 `QBSS_LoadAlarmReset` |
| **WAPP（MAP R2）** | `feature/wapp/wapp.c` | 调用 `QBSS_LoadUpdate`、接收 `wapp_handle_sta_disassoc` |
| **HotSpot R2** | `feature/hs_r2/hotspot.c` | 有自己的 `hotspot_update_ap_qload_to_bcn`（内部也调用 `QBSS_LoadUpdate`） |
| **OCE** | `feature/oce/oce.c` | 条件编译 `OCE_SUPPORT`，影响Beacon更新时机 |
| **ACS CTCC** | 在 `ap_autoChSel.c` 中 | 条件编译 `ACS_CTCC_SUPPORT`，影响BusyTimeCcaNavTx计算条件 |
| **MAC表管理** | `common/mac_table`（推测） | `mac_entry_delete`、`entry_get` |
| **MLME内存** | MLME子系统 | `MlmeAllocateMemory`、`MlmeFreeMemory` |
| **Miniport** | Miniport层 | `MiniportMMRequest` |
| **NDIS包装** | OS抽象层 | `NdisZeroMemory`、`NdisGetSystemUpTime` |
| **WLAN配置层** | `wlan_cfg`（推测） | `wlan_operate_get_ext_cha`、`wlan_operate_get_ht_bw` 等 |
| **ASIC层** | ASIC驱动 | `AsicSetChBusyStat`、`AsicGetChBusyCnt`（已注释） |
| **扫描模块** | `scan` | `scan_in_run_state` |
| **内部命令队列** | 命令线程 | `RTEnqueueInternalCmd` |

---

## 九、汇总统计

### 9.1 调用链总条数

**18条主要调用链**（文件内函数间调用 + 文件函数对外部函数的调用），详见第一节。

### 9.2 涉及文件清单（行号范围）

| 文件 | 行号范围 | 角色 |
|---|---|---|
| `ap/ap_qload.c` | 1–1055 | 本文件 |
| `ap/ap.c` | 546 | 调用 `QBSS_LoadInit` |
| `ap/ap_cfg.c` | 610-615, 685, 1680-1682, 2174, 2752, 11995, 26004 | 注册iwpriv命令 + 调用 `QBSS_LoadAlarmReset` |
| `ap/ap_autoChSel.c` | 733, 775 | 调用 `QBSS_LoadIsBusyTimeAccepted` |
| `common/bcn.c` | 1271, 1507 | 调用 `MakeQBSSLoadIe`、`QBSS_LoadIsAlarmIssued` |
| `common/mlme.c` | 2468-2469, 2501 | 调用 `update_ap_qload_to_bcn`、`Show_QoSLoad_Proc` |
| `common/cmm_cmd.c` | 541 | 调用 `QBSS_LoadAlarmResume` |
| `common/fsm/ap_mgmt_sync.c` | 966, 969 | 调用 `QBSS_LoadElementAppend_HSTEST`、`QBSS_LoadElementAppend` |
| `hw_ctrl/hdev_ctrl.c` | 1234-1281 | 提供 `HcGetQloadCtrlByRf`、`hc_get_qload_by_wdev`、`HcGetQloadCtrl` |
| `hw_ctrl/hw_ctrl.c` | 1033 | 调用 `QBSS_LoadUpdate` |
| `cfg80211/cfg80211_vndr_ap.c` | 61 | 调用 `QBSS_LoadAlarmReset` |
| `feature/wapp/wapp.c` | 2651 | 调用 `QBSS_LoadUpdate` |
| `feature/hs_r2/hotspot.c` | 1137, 1145 | 自己的update + 调用 `QBSS_LoadUpdate` |
| `include/ap/ap.h` | 446-461 | 函数声明 |
| `include/hdev_ctrl.h` | 33, 195-197 | `QLOAD_CTRL` 前向声明 + 函数声明 |
| `include/rtmp.h` | 5426-5482 | `QLOAD_CTRL` 结构体定义 + 宏定义 |
| `include/hw_ctrl/hdev/hdev_basic.h` | 123 | `QLOAD_CTRL QloadCtrl` 成员声明 |

### 9.3 有条件声明无定义的函数名

本文件内：
- 无（所有函数都在本文件内有定义）

本文件调用的外部函数中，以下有条件编译保护（在不同配置下可能无定义）：
- `HcGetQloadCtrl` — 定义在 `#ifdef AP_QLOAD_SUPPORT` 中（hdev_ctrl.c:1281）
- `HcGetQloadCtrlByRf` — 同上
- `hc_get_qload_by_wdev` — 同上
- `QBSS_LoadElementAppend_HSTEST` — 定义在 `#ifdef CONFIG_HOTSPOT_R2` 中（ap_qload.c:551）
- `wapp_handle_sta_disassoc` — 定义在 `#ifdef MAP_R2` 中
- `scan_in_run_state` — 定义在 `#ifdef OFFCHANNEL_SCAN_FEATURE` 中

### 9.4 条件编译宏出现位置汇总

共计 **13个条件编译宏**，详见第四节。

### 9.5 函数指针注册和调用

**本文件内没有任何函数指针调用。** 所有i wpriv命令通过 `ap_cfg.c` 的静态命令表（`struct iwpriv_cmd[]`）注册，不是通过函数指针注册的。本文件的函数全部以符号链接方式被其他模块直接调用。

### 9.6 返回值没被检查的地方

共 **9处**（详见第六节），其中最危险的是：
- `L191` `MgtMacHeaderInit` — Deauth帧头构造失败
- `L199` `MiniportMMRequest` — Deauth帧发送失败  
- `L215` `wlan_operate_set_ht_bw` — 降带宽失败
- `L227` `RTEnqueueInternalCmd` — 切信道命令未入队

### 9.7 错误被静默消耗的地方

共 **10处**（详见第七节），其中最隐蔽的是：
- **L683**: `pQloadCtrl==NULL` 时静默return
- **L687-689**: `FlgQloadEnable==0` 或 `FlgQloadAlarmIsSuspended==TRUE` 时静默return
- **L290-291**: `pQloadCtrl==NULL` 时在循环中静默continue
- **L613**: `pMbss==NULL` 时静默跳过BSS

### 9.8 涉及其他模块名称

共计约 **22个模块/子系统**（详见第八节）。

---

## 十、专项风险分析

### 10.1 告警函数的多线程安全问题

`QBSS_LoadAlarm`（L114）是一个 **static 函数**，仅被 `QBSS_LoadUpdate`（L646）在 `QLOAD_FUNC_BUSY_TIME_ALARM` 条件下调用。`QBSS_LoadUpdate` 被以下多个路径调用：

1. `update_ap_qload_to_bcn` → 由 `mlme.c` 的 `OneSecPeriodicRound` 定时器调用
2. `hw_ctrl/hw_ctrl.c` → 可能来自不同的内核线程/定时器
3. `feature/wapp/wapp.c` → WAPP上下文
4. `feature/hs_r2/hotspot.c` → HotSpot上下文

**这些调用者可能运行在不同的上下文中（不同内核线程/不同定时器），而 `QLOAD_CTRL` 结构体没有加锁保护。** 在多核/抢占环境下，`QBSS_LoadUpdate` 中的读写操作（如 `pQloadCtrl->QloadAlarmDuration++`、`pQloadCtrl->QloadAlarmBusyNum++`）可能存在竞争条件。

### 10.2 QloadCtrl NULL 的两阶段风险

`HcGetQloadCtrl` 返回指向 `ctrl->HwResourceCfg.PhyCtrl.QloadCtrl` 的指针——这是一个**嵌入在结构体中的固定地址**，不是动态分配的。理论上在 `hdev_ctrl` 有效期间不会返回NULL。但 `hc_get_qload_by_wdev` 在 `HcIsRadioAcq(wdev)` 失败时会返回NULL。

- 在 `MakeQBSSLoadIe`（L506）：有 `if (pQloadCtrl)` 检查，安全
- 在 `QBSS_LoadStatusClear`（L900-902）：有 `if (pQloadCtrl)` 检查，安全
- 在 `QBSS_LoadUpdate`（L683）：有 `if (!pQloadCtrl) return;`，但不打印日志，错误被静默消耗

### 10.3 告警流程的静默降级

当 `QloadAlarmBusyTimeThreshold == 0`（默认值）时（L70），`QBSS_LoadIsBusyTimeAccepted` 始终返回 `TRUE`——这意味着**默认情况下告警功能完全禁用**。用户必须通过 `iwpriv` 命令显式设置 `qloadalarmtimethres` 才能启用。启用之前，即便信道100%繁忙，系统也不会做任何反应。

### 10.4 调用者假设的一致性

`QBSS_LoadUpdate` **在被调用前假定外界已经获取了 `UpTime`**。但传入的UpTime来源各不相同：

| 调用者 | UpTime来源 | 周期 |
|---|---|---|
| `update_ap_qload_to_bcn` (mlme.c) | `NdisGetSystemUpTime` | 1秒周期（OneSecPeriodicRound） |
| `hw_ctrl/hw_ctrl.c:1033` | 自身获取的UpTime | 未知 |
| `wapp.c:2651` | 自身获取的up_time | WAPP事件驱动 |
| `hotspot.c:1145` | `NdisGetSystemUpTime` | 1秒周期 |

如果传入的 `UpTime` 不准确，`QBSS_LoadUpdate` 中基于 `TimePeriod` 的计算（信道利用率、忙时间阈值）将出现偏差。
