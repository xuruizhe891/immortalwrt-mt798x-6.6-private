# 调用链追溯报告：`ap_qload.c`

> 报告日期：2026-07-12
> 文件路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
> 总行数：1055

---

## 配置编译宏状态判定

| 宏名 | 状态 | 来源 |
|------|------|------|
| `AP_QLOAD_SUPPORT` | **已定义** | `rtmp_comm.h:59` — 无条件 `#define`（在 `CONFIG_AP_SUPPORT` 下） |
| `QLOAD_FUNC_BUSY_TIME_STATS` | **已定义** | `rtmp.h:5449` — `#define` 内嵌于 `_QLOAD_CTRL` 结构体定义 |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | **已定义** | `rtmp.h:5453` — `#define` 内嵌于 `_QLOAD_CTRL` 结构体定义 |
| `DOT11_N_SUPPORT` | **已定义** | `.config:5738` → `CONFIG_MTK_WIFI7_DOT11_N_SUPPORT=y` |
| `DOT11N_DRAFT3` | **已定义** | `config.mk:156` — 与 `DOT11_N_SUPPORT` 捆绑定义 |
| `DOT11K_RRM_SUPPORT` | **已定义** | `.config:5897` → `CONFIG_MTK_WIFI7_DOT11K_RRM_SUPPORT=y` |
| `OCE_SUPPORT` | **已定义** | `.config:5836` → `CONFIG_MTK_WIFI7_OCE_SUPPORT=y` |
| `OFFCHANNEL_SCAN_FEATURE` | **已定义** | `.config:5808` → `CONFIG_MTK_WIFI7_OFFCHANNEL_SCAN_FEATURE=y` |
| `SW_CONNECT_SUPPORT` | **未定义** | `.config` 中无 `CONFIG_MTK_WIFI7_SW_CONNECT_SUPPORT` |
| `CONFIG_HOTSPOT_R2` | **未定义** | `config_ap.mk:360-362` 依赖 `CONFIG_HOTSPOT_SUPPORT=y`，但该选项不在 `.config` 中 |
| `ACS_CTCC_SUPPORT` | **未定义** | `.config` 中无 `CONFIG_MTK_WIFI7_ACS_CTCC_SUPPORT` |
| `MAP_R2` | **未定义** | `config_ap.mk:420-422` 依赖 `CONFIG_MAP_R2_VER_SUPPORT=y`，但 `.config:5839` 为不使能 |
| `VENDOR_FEATURE3_SUPPORT` | **未定义** | 无来源定义 |
| `#if 0` | **未使用** | `ap_qload.c` 中无 `#if 0` |

---

## 1. 文件整体结构

```
ap_qload.c (1055行)
├── #ifdef AP_QLOAD_SUPPORT  (L31-L1054)  ← 总入口守卫
│   ├── 结构体 _ELM_QBSS_LOAD  (L33-L56)
│   ├── 常量/宏定义  (L58-L74)
│   ├── 前向声明  (L77-L87)
│   ├── QBSS_LoadAlarm()  (L114-L230)         ← 仅在 QLOAD_FUNC_BUSY_TIME_ALARM 下编译
│   ├── QBSS_LoadAlarmBusyTimeThresholdReset() (L249-L259)
│   ├── QBSS_LoadInit()  (L278-L323)
│   ├── QBSS_LoadAlarmReset()  (L341-L353)
│   ├── QBSS_LoadAlarmResume() (L370-L378)
│   ├── QBSS_LoadAlarmSuspend() (L395-L403)   ← static
│   ├── QBSS_LoadBusyTimeGet() (L420-L429)
│   ├── QBSS_LoadIsAlarmIssued() (L448-L460)
│   ├── QBSS_LoadIsBusyTimeAccepted() (L478-L493)
│   ├── MakeQBSSLoadIe() (L495-L518)
│   ├── QBSS_LoadElementAppend_HSTEST() (L521-L551)  ← 仅在 CONFIG_HOTSPOT_R2 下编译
│   ├── QBSS_LoadElementAppend() (L570-L595)
│   ├── update_ap_qload_to_bcn() (L597-L621)
│   ├── QBSS_LoadUpdate() (L646-L881)
│   ├── QBSS_LoadStatusClear() (L898-L916)
│   ├── Show_QoSLoad_Proc() (L934-L967)
│   ├── Set_QloadClr_Proc() (L985-L997)
│   ├── Set_QloadAlarmTimeThreshold_Proc() (L1015-L1025)
│   └── Set_QloadAlarmNumThreshold_Proc() (L1043-L1051)
└── #endif  (L1054)
```

---

## 2. 调用链详细追溯

### 调用链编号-1
入口：`QBSS_LoadAlarm` → `HcGetQloadCtrl`

```
ap_qload.c:117 → hw_ctrl/hdev_ctrl.c:1274
```
**调用者代码摘要：**
```c
QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);
```
**被调用者定义（hdev_ctrl.c:1274-1280）：**
```c
QLOAD_CTRL *HcGetQloadCtrl(RTMP_ADAPTER *pAd)
{
    struct hdev_ctrl *ctrl = pAd->hdev_ctrl;
    HD_RESOURCE_CFG *pHwResource = &ctrl->HwResourceCfg;
    return &pHwResource->PhyCtrl.QloadCtrl;
}
```
**返回值处理：** 直接解引用，未判空。
**异常路径：** 无。假设 `pAd->hdev_ctrl` 和 `PhyCtrl.QloadCtrl` 始终有效。
**关键变量：** `pAd->hdev_ctrl` → `HwResourceCfg.PhyCtrl.QloadCtrl`

---

### 调用链编号-2
入口：`QBSS_LoadAlarm` → `QBSS_LoadAlarmSuspend`

```
ap_qload.c:128 → ap_qload.c:395
```
**调用者代码摘要：**
```c
QBSS_LoadAlarmSuspend(pAd);
```
**被调用者定义（ap_qload.c:395-403）：**
```c
static VOID QBSS_LoadAlarmSuspend(RTMP_ADAPTER *pAd)
{
    QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);
    pQloadCtrl->FlgQloadAlarmIsSuspended = TRUE;
}
```
**返回值处理：** void，无返回值。
**异常路径：** `HcGetQloadCtrl` 无空值检查，若 `pAd->hdev_ctrl` 未初始化则非法访问。
**关键变量：** `pQloadCtrl->FlgQloadAlarmIsSuspended = TRUE`

---

### 调用链编号-3
入口：`QBSS_LoadAlarm` → `hc_is_sw_sta_enable` (条件编译 SW_CONNECT_SUPPORT)

```
ap_qload.c:131 → （宏未定义，不编译）
```
**调用者代码摘要：**
```c
#ifdef SW_CONNECT_SUPPORT
skip_kick = hc_is_sw_sta_enable(pAd) ? TRUE : FALSE;
#endif
```
**状态：** 当前配置**未定义** `SW_CONNECT_SUPPORT` → 代码块被忽略，`skip_kick` 保持 `FALSE` 初始值。

---

### 调用链编号-4
入口：`QBSS_LoadAlarm` → `wlan_operate_get_ext_cha`

```
ap_qload.c:139 → （跨文件，wlanif/wlan_ioctl.c 或类似路径）
```
**调用者代码摘要：**
```c
op_ext_cha = wlan_operate_get_ext_cha(wdev);
```
**被调用者：** `wlan_operate_get_ext_cha` — 从 `wdev` 获取当前扩展信道配置。
**依赖：** `DOT11_N_SUPPORT` 和 `DOT11N_DRAFT3` 均已定义，该路径编译。
**返回值处理：** 比较 `!= 0`。
**关键变量：** `wdev` ← `&pAd->ApCfg.MBSSID[i].wdev`

---

### 调用链编号-5
入口：`QBSS_LoadAlarm` → `wlan_operate_get_ht_bw`

```
ap_qload.c:140 → （跨文件）
```
**调用者代码摘要：**
```c
op_ht_bw = wlan_operate_get_ht_bw(wdev);
```
**返回值处理：** 比较 `!= HT_BW_20`。
**关键变量：** `op_ht_bw` 用于判断是否为 20MHz 带宽。

---

### 调用链编号-6
入口：`QBSS_LoadAlarm` → `wlan_config_get_ch_band`

```
ap_qload.c:144 → （跨文件）
```
**调用者代码摘要：**
```c
wlan_config_get_ch_band(wdev) == CMD_CH_BAND_24G
```
**返回值处理：** 与 `CMD_CH_BAND_24G` 比较，若为 2.4G 频段则进入带宽缩减逻辑。

---

### 调用链编号-7
入口：`QBSS_LoadAlarm` 内部循环 → `entry_get`

```
ap_qload.c:153 → （跨文件，common/cmm_cfg.c 或类似路径）
```
**调用者代码摘要：**
```c
MAC_TABLE_ENTRY *pEntry = entry_get(pAd, StaId);
```
**返回值处理：** 直接解引用，未判空。
**循环边界：** `StaId` 从 0 到 `VALID_UCAST_ENTRY_WCID(pAd)`。

---

### 调用链编号-8
入口：`QBSS_LoadAlarm` → `IS_ENTRY_CLIENT`

```
ap_qload.c:156 → （宏，rtmp_def.h 或类似路径）
```
**调用者代码摘要：**
```c
if (!IS_ENTRY_CLIENT(pEntry))
    continue;
```
**状态：** 检查是否为客户端条目，非客户端跳过。

---

### 调用链编号-9
入口：`QBSS_LoadAlarm` → `RTMPSendWirelessEvent`

```
ap_qload.c:172 → （跨文件）
```
**调用者代码摘要：**
```c
RTMPSendWirelessEvent(pAd, IW_AGEOUT_EVENT_FLAG, pEntry->Addr, 0, 0);
```
**返回值处理：** void，不检查返回值（若有）。
**异常路径：** 无检查机制。

---

### 调用链编号-10
入口：`QBSS_LoadAlarm` → `MlmeAllocateMemory`

```
ap_qload.c:180 → （跨文件）
```
**调用者代码摘要：**
```c
NStatus = MlmeAllocateMemory(pAd, &pOutBuffer);
if (NStatus != NDIS_STATUS_SUCCESS) {
    MTWF_DBG(... "MlmeAllocateMemory fail ..\n");
    continue;
}
```
**返回值处理：** **已检查** —— `NStatus != NDIS_STATUS_SUCCESS` 时跳过（continue）。
**异常路径：** 分配失败打印调试信息后 continue。
**关键变量：** `pOutBuffer` 在成功时指向分配的内存。

---

### 调用链编号-11
入口：`QBSS_LoadAlarm` → `MgtMacHeaderInit`

```
ap_qload.c:191 → （跨文件）
```
**调用者代码摘要：**
```c
MgtMacHeaderInit(pAd, &DeAuthHdr, SUBTYPE_DEAUTH, 0,
                 pEntry->Addr,
                 pAd->ApCfg.MBSSID[pEntry->func_tb_idx].wdev.if_addr,
                 pAd->ApCfg.MBSSID[pEntry->func_tb_idx].wdev.bssid);
```
**返回值处理：** void，不检查。

---

### 调用链编号-12
入口：`QBSS_LoadAlarm` → `MakeOutgoingFrame`

```
ap_qload.c:195 → （跨文件）
```
**调用者代码摘要：**
```c
MakeOutgoingFrame(pOutBuffer, &FrameLen,
                  sizeof(HEADER_802_11), &DeAuthHdr,
                  2, &Reason,
                  END_OF_ARGS);
```
**返回值处理：** 不检查返回值。

---

### 调用链编号-13
入口：`QBSS_LoadAlarm` → `MiniportMMRequest`

```
ap_qload.c:199 → （跨文件）
```
**调用者代码摘要：**
```c
MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL);
```
**返回值处理：** 不检查返回值。若发送失败，帧静默丢失。
**关键变量：** `FrameLen` 由 `MakeOutgoingFrame` 填充。

---

### 调用链编号-14
入口：`QBSS_LoadAlarm` → `MlmeFreeMemory`

```
ap_qload.c:200 → （跨文件）
```
**调用者代码摘要：**
```c
MlmeFreeMemory(pOutBuffer);
```
**返回值处理：** void，不检查。

---

### 调用链编号-15
入口：`QBSS_LoadAlarm` → `IS_MAP_ENABLE` / `IS_MAP_R2_ENABLE` / `wapp_handle_sta_disassoc` / `mac_entry_delete`（条件编译 MAP_R2）

```
ap_qload.c:205-209 → （跨文件）
```
**状态：** 当前配置 **未定义** `MAP_R2` → 该分支不编译。
**代码摘要（不执行）：**
```c
#ifdef MAP_R2
if (IS_MAP_ENABLE(pAd) && IS_MAP_R2_ENABLE(pAd))
    wapp_handle_sta_disassoc(pAd, pEntry->wcid, REASON_DEAUTH_STA_LEAVING);
#endif
mac_entry_delete(pAd, pEntry, TRUE);  ← 始终执行
```

---

### 调用链编号-16
入口：`QBSS_LoadAlarm` → `wlan_operate_set_ht_bw`

```
ap_qload.c:215 → （跨文件）
```
**调用者代码摘要：**
```c
wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE);
```
**说明：** 将带宽缩窄到 20MHz，清除扩展信道。
**返回值处理：** 不检查。

---

### 调用链编号-17
入口：`QBSS_LoadAlarm` → `QBSS_LoadAlarmResume`

```
ap_qload.c:218 → ap_qload.c:370
```
**调用者代码摘要：**
```c
QBSS_LoadAlarmResume(pAd);
```
**被调用者定义（ap_qload.c:370-378）：**
```c
VOID QBSS_LoadAlarmResume(RTMP_ADAPTER *pAd)
{
    QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);
    pQloadCtrl->FlgQloadAlarmIsSuspended = FALSE;
}
```
**返回值处理：** void。

---

### 调用链编号-18
入口：`QBSS_LoadAlarm` → `RTEnqueueInternalCmd`

```
ap_qload.c:227 → （跨文件，common/cmm_info.c 或类似路径）
```
**调用者代码摘要：**
```c
RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, (VOID *)&i, sizeof(UCHAR));
```
**说明：** 入队信道重新扫描命令。`i` 是在 `for` 循环中定义的局部变量，其地址传递到异步处理队列。**注意：** `i` 在循环过程中会被修改，但入队的是地址引用——这是潜在的使用后释放/竞争条件风险，取决于 `RTEnqueueInternalCmd` 是否复制数据。
**返回值处理：** 不检查（若返回错误，命令静默丢失）。

---

### 调用链编号-19
入口：`QBSS_LoadAlarmBusyTimeThresholdReset` → `HcGetQloadCtrl`

```
ap_qload.c:253 → hw_ctrl/hdev_ctrl.c:1274
```
**调用者代码摘要：**
```c
QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);
pQloadCtrl->QloadBusyTimeThreshold = TimePeriod;
pQloadCtrl->QloadBusyTimeThreshold *= pQloadCtrl->QloadAlarmBusyTimeThreshold;
pQloadCtrl->QloadBusyTimeThreshold /= 100;
pQloadCtrl->QloadBusyTimeThreshold <<= 10; /* translate mini-sec to micro-sec */
```
**返回值处理：** 直接解引用，未判空。
**算术链：** `TimePeriod * pQloadCtrl->QloadAlarmBusyTimeThreshold / 100 << 10`

---

### 调用链编号-20
入口：`QBSS_LoadInit` → `HcGetQloadCtrlByRf` → `wmode_2_rfic`

```
ap_qload.c:290 → hw_ctrl/hdev_ctrl.c:1239 → common/cmm_cfg.c:589
```

**第1级（hdev_ctrl.c:1239-1248）：**
```c
QLOAD_CTRL *HcGetQloadCtrlByRf(RTMP_ADAPTER *pAd, UINT32 RfIC)
{
    struct hdev_ctrl *ctrl = pAd->hdev_ctrl;
    HD_RESOURCE_CFG *pHwResource = &ctrl->HwResourceCfg;
    if (pHwResource->PhyCtrl.rf_band_cap & RfIC)
        return &pHwResource->PhyCtrl.QloadCtrl;
    return 0;  /* 返回 NULL 指针 */
}
```
**返回值处理：** 在 `ap_qload.c:291` 检查 `if (!pQloadCtrl) continue;` — **已检查**。

**第2级（cmm_cfg.c:589-601）：**
```c
UCHAR wmode_2_rfic(USHORT PhyMode)
{
    UCHAR rf_mode = 0;
    if (WMODE_CAP_2G(PhyMode)) rf_mode |= RFIC_24GHZ;
    if (WMODE_CAP_5G(PhyMode)) rf_mode |= RFIC_5GHZ;
    if (WMODE_CAP_6G(PhyMode)) rf_mode |= RFIC_6GHZ;
    return rf_mode;
}
```
**返回值处理：** 位掩码，用于与 `RfIC` 参数匹配。

---

### 调用链编号-21
入口：`QBSS_LoadInit` → `AsicSetChBusyStat`

```
ap_qload.c:301 → hw_ctrl/cmm_asic.c:500
```

**被调用者（cmm_asic.c:500-511）：**
```c
INT AsicSetChBusyStat(RTMP_ADAPTER *pAd, BOOLEAN enable)
{
#ifdef MT_MAC
    struct _RTMP_ARCH_OP *arch_ops = hc_get_arch_ops(pAd->hdev_ctrl);
    if (arch_ops->archSetChBusyStat)
        return arch_ops->archSetChBusyStat(pAd, enable);
#endif
    AsicNotSupportFunc(pAd, __func__);
    return FALSE;
}
```
**函数指针调用：** `arch_ops->archSetChBusyStat` — 通过 `_RTMP_ARCH_OP` 架构操作表调用。
**返回值处理：** `ap_qload.c:301` **忽略返回值**——调用 `AsicSetChBusyStat(pAd, pQloadCtrl->FlgQloadEnable);` 但不检查 `INT` 返回。
**异常路径：** 若 `MT_MAC` 未定义或 `archSetChBusyStat` 为空，调用 `AsicNotSupportFunc` 记录不支持后返回 `FALSE`。

---

### 调用链编号-22
入口：`QBSS_LoadInit` → `NdisZeroMemory`（条件编译 QLOAD_FUNC_BUSY_TIME_STATS）

```
ap_qload.c:309-310 → （跨文件，os 层封装）
```
**状态：** `QLOAD_FUNC_BUSY_TIME_STATS` 已定义 → 编译通过。
```
NdisZeroMemory(pQloadCtrl->QloadBusyCountPri, sizeof(pQloadCtrl->QloadBusyCountPri));
NdisZeroMemory(pQloadCtrl->QloadBusyCountSec, sizeof(pQloadCtrl->QloadBusyCountSec));
```
**返回值处理：** void。

---

### 调用链编号-23
入口：`QBSS_LoadInit` → `QBSS_LoadAlarmReset`

```
ap_qload.c:318 → ap_qload.c:341
```
**被调用者（ap_qload.c:341-353）：**
```c
VOID QBSS_LoadAlarmReset(RTMP_ADAPTER *pAd)
{
    QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);
    pQloadCtrl->FlgQloadAlarm = FALSE;
    pQloadCtrl->QloadAlarmDuration = 0;
    pQloadCtrl->QloadAlarmNumber = 0;
    pQloadCtrl->FlgQloadAlarmIsSuspended = FALSE;
    QBSS_LoadAlarmBusyTimeThresholdReset(pAd, pAd->CommonCfg.BeaconPeriod);
}
```
**内部调用：** → `QBSS_LoadAlarmBusyTimeThresholdReset`（调用链编号-19）
**返回值处理：** void。`HcGetQloadCtrl` 返回值直接解引用，未判空。

---

### 调用链编号-24
入口：`QBSS_LoadBusyTimeGet`

```
ap_qload.c:420-429
```
**代码摘要：**
```c
UINT32 QBSS_LoadBusyTimeGet(RTMP_ADAPTER *pAd)
{
    QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);
    if (pQloadCtrl->QloadChanUtilBeaconCnt == 0)
        return pQloadCtrl->QloadChanUtilTotal;
    return (pQloadCtrl->QloadChanUtilTotal / pQloadCtrl->QloadChanUtilBeaconCnt);
}
```
**返回值处理：** 调用者自行处理（见 `ap.h:449` 声明，被 `ap_autoChSel.c` 等外部文件调用）。
**异常路径：** 除零保护：`BeaconCnt == 0` 时直接返回 total。

---

### 调用链编号-25
入口：`QBSS_LoadIsAlarmIssued`

```
ap_qload.c:448-460
```
**代码摘要：**
```c
BOOLEAN QBSS_LoadIsAlarmIssued(RTMP_ADAPTER *pAd)
{
    QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);
    BOOLEAN FlgQloadAlarm = pQloadCtrl->FlgQloadAlarm;
    pQloadCtrl->FlgQloadAlarm = FALSE;
    return FlgQloadAlarm;
}
```
**外部调用点：** `common/bcn.c:1507` — 返回值赋给本地变量，用于判断 beacon 更新条件。
**关键行为：** 读取后清零（一次性读取语义）。

---

### 调用链编号-26
入口：`QBSS_LoadIsBusyTimeAccepted`

```
ap_qload.c:478-493
```
**外部调用点：** `ap/ap_autoChSel.c:733,775`
**代码摘要：**
```c
BOOLEAN QBSS_LoadIsBusyTimeAccepted(RTMP_ADAPTER *pAd, UINT32 BusyTime)
{
    QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);
    if (pQloadCtrl->QloadAlarmBusyTimeThreshold == 0)
        return TRUE;
    if (BusyTime >= pQloadCtrl->QloadBusyTimeThreshold)
        return FALSE;
    return TRUE;
}
```
**返回值处理：** 调用者检查布尔返回值。

---

### 调用链编号-27
入口：`MakeQBSSLoadIe` → `hc_get_qload_by_wdev`

```
ap_qload.c:506 → hw_ctrl/hdev_ctrl.c:1253
```

**被调用者（hdev_ctrl.c:1253-1268）：**
```c
VOID *hc_get_qload_by_wdev(struct wifi_dev *wdev)
{
    struct hdev_ctrl *ctrl;
    HD_RESOURCE_CFG *hwres;
    if (!HcIsRadioAcq(wdev)) {
        MTWF_DBG(NULL, DBG_CAT_HW, CATHW_HDEV_CTRL, DBG_LVL_ERROR,
            "wdev=%d is not ready!\n", wdev->wdev_idx);
        return NULL;
    }
    ctrl = hc_get_hdev_ctrl(wdev);
    hwres = &ctrl->HwResourceCfg;
    return &hwres->PhyCtrl.QloadCtrl;
}
```
**返回值处理：** `ap_qload.c:508` — `if (pQloadCtrl && pQloadCtrl->FlgQloadEnable != 0)` — **已检查空指针**。
**异常路径：** 若 `HcIsRadioAcq` 返回 false，返回 NULL → MakeQBSSLoadIe 跳过 QBSS Load 元素添加。

---

### 调用链编号-28
入口：`MakeQBSSLoadIe` → `QBSS_LoadElementAppend`

```
ap_qload.c:514 → ap_qload.c:570
```
**代码摘要（被调用者，ap_qload.c:570-595）：**
```c
UINT32 QBSS_LoadElementAppend(RTMP_ADAPTER *pAd, UINT8 *pBeaconBuf,
                               QLOAD_CTRL *pQloadCtrl, UCHAR apidx)
{
    struct _ELM_QBSS_LOAD load, *pLoad = &load;
    ULONG ElmLen;
    if (pQloadCtrl->FlgQloadEnable == 0) return 0;
    if (!(apidx < MAX_BEACON_NUM)) return 0;
    pLoad->ElementId = ELM_QBSS_LOAD_ID;
    pLoad->Length = ELM_QBSS_LOAD_LEN;
    pLoad->StationCount = le2cpu16(pAd->ApCfg.MBSSID[apidx].StaCount);
    pLoad->ChanUtil = pQloadCtrl->QloadChanUtilCcaNavTx;
    pLoad->AvalAdmCap = le2cpu16(0x7a12);
    MakeOutgoingFrame(pBeaconBuf, &ElmLen,
                      sizeof(struct _ELM_QBSS_LOAD), pLoad, END_OF_ARGS);
    return ElmLen;
}
```
**内部调用：** `MakeOutgoingFrame` — 不检查返回值。
**外部调用点：** `ap_qload.c:514`（来自 `MakeQBSSLoadIe`），`common/fsm/ap_mgmt_sync.c:969`。
**返回值处理：** 调用者累加到 `FrameLen`。

---

### 调用链编号-29
入口：`QBSS_LoadElementAppend_HSTEST`（条件编译 CONFIG_HOTSPOT_R2）

```
ap_qload.c:521-551
```
**状态：** `CONFIG_HOTSPOT_R2` **未定义** → 该函数不编译。

---

### 调用链编号-30
入口：`update_ap_qload_to_bcn` → `NdisGetSystemUpTime`

```
ap_qload.c:605 → （跨文件，os 封装）
```
**代码摘要：**
```c
NdisGetSystemUpTime(&UpTime);
QBSS_LoadUpdate(pAd, UpTime);
```
**返回值处理：** void，通过参数返回。

---

### 调用链编号-31
入口：`update_ap_qload_to_bcn` → `QBSS_LoadUpdate`

```
ap_qload.c:606 → ap_qload.c:646
```
参见调用链编号-33（QBSS_LoadUpdate 完整分析）。

---

### 调用链编号-32
入口：`update_ap_qload_to_bcn` → `UpdateBeaconHandler`

```
ap_qload.c:615 → （跨文件，common/bcn.c 或类似路径）
```
**代码摘要：**
```c
UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG));
```
**位置：** 在 `OneSecPeriodicRound % QloadChanUtilBeaconInt == 0` 条件下触发。
**返回值处理：** 不检查。

---

### 调用链编号-33
入口：`QBSS_LoadUpdate` — 完整流程（L646-L881）

这是整个文件中最大、最核心的函数。分步追溯：

#### 1) 初始化与入参检查

```
ap_qload.c:662 → HcGetQloadCtrl(pAd)
```
`pQloadCtrl` 指针直接解引用，未判空。

```
ap_qload.c:668 → HcGetAutoChCtrl(pAd)   ← 条件编译
```
**状态：** `ACS_CTCC_SUPPORT` 和 `OCE_SUPPORT` 中，`OCE_SUPPORT` **已定义**，`ACS_CTCC_SUPPORT` **未定义**。因此 `auto_ch_ctrl` 通过 `OCE_SUPPORT` 分支获取。
**函数定义（hdev_ctrl.c:1286-1292）：**
```c
AUTO_CH_CTRL *HcGetAutoChCtrl(RTMP_ADAPTER *pAd)
{
    struct hdev_ctrl *ctrl = pAd->hdev_ctrl;
    HD_RESOURCE_CFG *pHwResource = &ctrl->HwResourceCfg;
    return &pHwResource->PhyCtrl.AutoChCtrl;
}
```

#### 2) wdev 有效性检查 (L671-L684)

```c
for (BssIdx = 0; BssIdx < pAd->ApCfg.BssidNum; BssIdx++) {
    wdev = &pAd->ApCfg.MBSSID[BssIdx].wdev;
    if ((wdev != NULL) && (wdev->pHObj != NULL)) break;
    wdev = NULL;
}
if ((wdev == NULL) || (wdev->pHObj == NULL)) { return; }
if (!pQloadCtrl) return;
```
**锁/内存边界：** 无锁，假定 `ApCfg.MBSSID` 在此期间不变。

#### 3) 使能检查 (L687-L689)

```c
if ((pQloadCtrl->FlgQloadEnable == 0) ||
    (pQloadCtrl->FlgQloadAlarmIsSuspended == TRUE))
    return;
```

#### 4) 时间周期重算 (L692-L707)

```c
if ((UpTime > 0) && (pQloadCtrl->QloadUpTimeLast > 0) &&
    (UpTime > pQloadCtrl->QloadUpTimeLast)) {
    TimePeriod = (UINT32)(UpTime - pQloadCtrl->QloadUpTimeLast);
    TimePeriod = (TimePeriod*1000)/OS_HZ;
    ...
    QBSS_LoadAlarmBusyTimeThresholdReset(pAd, TimePeriod);
    ...
}
```
**调用：** `QBSS_LoadAlarmBusyTimeThresholdReset`（调用链编号-19）
**注意：** 当 `UpTime` 溢出回绕时，`UpTime - pQloadCtrl->QloadUpTimeLast` 可能为负，类型转换为 `UINT32` 产生大数值。

#### 5) DOT11_N_SUPPORT 分支—辅信道忙时统计 (L712-L763)

**状态：** `DOT11_N_SUPPORT` **已定义**，`OFFCHANNEL_SCAN_FEATURE` **已定义**。

```c
// ap_qload.c:716
struct freq_oper oper;
if (hc_radio_query_by_wdev(wdev, &oper) != HC_STATUS_OK)
    return;
```
**返回值处理：** **已检查** —— 失败时直接 return。

```c
if ((oper.ext_cha != 0) && (oper.ht_bw != 0)
    && (!scan_in_run_state(pAd, NULL))
    && (pAd->ScanCtrl.state == OFFCHANNEL_SCAN_INVALID)) {
```
**`scan_in_run_state`** 返回值：布尔，用于判断扫描是否进行中。

```c
    // L736
    BusyTimeCcaNavTx = pAd->OneSecMibBucket.ChannelBusyTimeCcaNavTx;
    pQloadCtrl->QloadLatestChannelBusyTimeSec = BusyTimeCcaNavTx;
```
**注意：** `AsicGetChBusyCnt` 在 L732-L735 的注释中被提到，但**实际代码使用** `pAd->OneSecMibBucket.ChannelBusyTimeCcaNavTx`，而非调用 `AsicGetChBusyCnt`。

#### 6) QLOAD_FUNC_BUSY_TIME_STATS 辅信道 — 累积 (L738-L748)

**状态：** 已定义。
```c
BusyTimeId = BusyTimeCcaNavTx >> 10;
BusyTimeId = (BusyTimeId*QLOAD_BUSY_INTERVALS)/TimePeriod;
if (BusyTimeId >= QLOAD_BUSY_INTERVALS)
    BusyTimeId = QLOAD_BUSY_INTERVALS - 1;
if (BusyTimeId < ARRAY_SIZE(pQloadCtrl->QloadBusyCountSec))
    pQloadCtrl->QloadBusyCountSec[BusyTimeId]++;
```
**数组边界：** `BusyTimeId` 被双重钳制：上限 `QLOAD_BUSY_INTERVALS-1` 且判断小于 `ARRAY_SIZE`。

#### 7) QLOAD_FUNC_BUSY_TIME_ALARM 辅信道 — 阈值检查 (L749-L759)

```c
if ((pQloadCtrl->FlgQloadAlarmIsSuspended == FALSE) &&
    (pQloadCtrl->QloadAlarmBusyTimeThreshold > 0)) {
    if ((pQloadCtrl->QloadBusyTimeThreshold != 0) &&
        (BusyTimeCcaNavTx >= pQloadCtrl->QloadBusyTimeThreshold))
        FlgIsBusyOverThreshold = TRUE;
}
```

#### 8) 主信道忙时统计 (L767-L792)

```c
BusyTime = pAd->OneSecMibBucket.ChannelBusyTime;
BusyTimeCcaNavTx = pAd->OneSecMibBucket.ChannelBusyTimeCcaNavTx;
```
**与辅信道同逻辑：** 主信道的 `BusyTimeCcaNavTx` 用于 QLOAD_FUNC_BUSY_TIME_STATS 和 QLOAD_FUNC_BUSY_TIME_ALARM，逻辑与辅信道重复。

#### 9) 信道利用率累积 (L794-L832)

```c
pQloadCtrl->QloadChanUtilTotal += BusyTime;
pQloadCtrl->QloadChanUtilTotalCcaNavTx += BusyTimeCcaNavTx;
if (++pQloadCtrl->QloadChanUtilBeaconCnt >= pQloadCtrl->QloadChanUtilBeaconInt) {
    ChanUtilNu = pQloadCtrl->QloadChanUtilTotal * 255;
    ChanUtilNuCcaNavTx = pQloadCtrl->QloadChanUtilTotalCcaNavTx * 255;
    ChanUtilDe = pQloadCtrl->QloadChanUtilBeaconInt * 1000000;
    pQloadCtrl->QloadChanUtil = (UINT8)(ChanUtilNu/ChanUtilDe);
    pQloadCtrl->QloadChanUtilCcaNavTx = (UINT8)(ChanUtilNuCcaNavTx/ChanUtilDe);
    /* 钳位到 255 */
    if ((ChanUtilNu/ChanUtilDe) >= 255) pQloadCtrl->QloadChanUtil = 255;
    if ((ChanUtilNuCcaNavTx/ChanUtilDe) >= 255) pQloadCtrl->QloadChanUtilCcaNavTx = 255;
    /* 重置累积器 */
    pQloadCtrl->QloadChanUtilBeaconCnt = 0;
    pQloadCtrl->QloadChanUtilTotal = 0;
    pQloadCtrl->QloadChanUtilTotalCcaNavTx = 0;
}
```
**OCE 分支（L806-L813, L828-L830）：** 若 `OCE_SUPPORT` 使能且信道利用率发生变化，调用 `UpdateBeaconHandler` 更新 beacon。
**返回值处理：** `UpdateBeaconHandler` 返回值不检查。

#### 10) QLOAD_FUNC_BUSY_TIME_ALARM 报警检查 (L834-L880)

**状态：** 已定义。
```c
if ((FlgQloadAlarmIsSuspended == FALSE) && (QloadAlarmBusyTimeThreshold > 0)) {
    if (FlgIsBusyOverThreshold == TRUE) {
        if (QloadAlarmDuration == 0) {
            QloadAlarmBusyNum++;
            if (QloadAlarmBusyNum >= QloadAlarmBusyNumThreshold) {
                FlgIsAlarmNeeded = TRUE;
                QloadAlarmDuration++;
            }
        }
    } else
        QloadAlarmBusyNum = 0;
    /* Duration 维护 */
    if (QloadAlarmDuration > 0) {
        if (++QloadAlarmDuration >= QBSS_LOAD_ALARM_DURATION)
            QloadAlarmDuration = 0; QloadAlarmBusyNum = 0;
    }
    if (FlgIsAlarmNeeded == TRUE)
        QBSS_LoadAlarm(pAd);  /* 调用链编号-1～18 */
} else {
    /* 清除统计 */
    QloadAlarmBusyNum = 0; QloadAlarmDuration = 0; FlgQloadAlarm = FALSE;
}
```
**关键变量：**
- `QloadAlarmDuration`：从 0 递增，到达 `QBSS_LOAD_ALARM_DURATION`（100 TBTT）后重置
- `QloadAlarmBusyNum`：连续超过阈值的 TBTT 计数
- `FlgIsAlarmNeeded`：触发报警的标志位

---

### 调用链编号-34
入口：`QBSS_LoadStatusClear` → `hc_get_qload_by_wdev`

```
ap_qload.c:900 → hw_ctrl/hdev_ctrl.c:1253
```
**返回值处理：** **已检查** `if (pQloadCtrl)`。
**内部调用：** `NdisZeroMemory`（条件编译 `QLOAD_FUNC_BUSY_TIME_STATS`）。

---

### 调用链编号-35
入口：`Show_QoSLoad_Proc`

```
ap_qload.c:934-967
```
**代码摘要：**
```c
INT Show_QoSLoad_Proc(RTMP_ADAPTER *pAd, RTMP_STRING *arg)
{
    QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);
    /* 打印主/辅信道忙时统计 */
}
```
**外部注册：** `ap_cfg.c:2752` — `{"qload", Show_QoSLoad_Proc}`
**返回值：** 始终返回 `TRUE`。
**条件编译：** `QLOAD_FUNC_BUSY_TIME_STATS` 影响打印内容。

---

### 调用链编号-36
入口：`Set_QloadClr_Proc`

```
ap_qload.c:985-997
```
**代码摘要：**
```c
INT Set_QloadClr_Proc(RTMP_ADAPTER *pAd, RTMP_STRING *arg)
{
    for (i = 0; i < WDEV_NUM_MAX; i++) {
        wdev = pAd->wdev_list[i];
        if (wdev != NULL)
            QBSS_LoadStatusClear(wdev);
    }
    return TRUE;
}
```
**外部注册：** `ap_cfg.c:1680` — `{"qloadclr", Set_QloadClr_Proc}`
**循环边界：** `WDEV_NUM_MAX`
**返回值：** 始终返回 `TRUE`。

---

### 调用链编号-37
入口：`Set_QloadAlarmTimeThreshold_Proc`

```
ap_qload.c:1015-1025
```
**代码摘要：**
```c
INT Set_QloadAlarmTimeThreshold_Proc(RTMP_ADAPTER *pAd, RTMP_STRING *Arg)
{
    QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);
    pQloadCtrl->QloadAlarmBusyTimeThreshold = (UCHAR)os_str_tol(Arg, 0, 10);
    QBSS_LoadAlarmReset(pAd);
    pQloadCtrl->QloadTimePeriodLast = pAd->CommonCfg.BeaconPeriod;
    return TRUE;
}
```
**外部注册：** `ap_cfg.c:1681` — `{"qloadalarmtimethres", Set_QloadAlarmTimeThreshold_Proc}`
**内部调用：** `QBSS_LoadAlarmReset`（调用链编号-23）
**注意：** `os_str_tol` 的返回值未检查有效性（如负数或超大值被截断到 `UCHAR`）。

---

### 调用链编号-38
入口：`Set_QloadAlarmNumThreshold_Proc`

```
ap_qload.c:1043-1051
```
**代码摘要：**
```c
INT Set_QloadAlarmNumThreshold_Proc(RTMP_ADAPTER *pAd, RTMP_STRING *Arg)
{
    QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);
    pQloadCtrl->QloadAlarmBusyNumThreshold = (UCHAR)os_str_tol(Arg, 0, 10);
    return TRUE;
}
```
**外部注册：** `ap_cfg.c:1682` — `{"qloadalarmnumthres", Set_QloadAlarmNumThreshold_Proc}`
**返回值：** 始终返回 `TRUE`。

---

## 3. 外部函数调用与被调用关系总图

### 被 ap_qload.c 调用的外部函数

| 函数 | 定义文件 | 行号 | 调用处 | 返回值检查 |
|------|----------|------|--------|-----------|
| `HcGetQloadCtrl` | `hw_ctrl/hdev_ctrl.c` | 1274 | 多处（L117,253,345,374,399,423,452,483,528,603,662,939,1018,1046） | 从不判空 |
| `HcGetQloadCtrlByRf` | `hw_ctrl/hdev_ctrl.c` | 1239 | L290 | **已检查**（L291） |
| `hc_get_qload_by_wdev` | `hw_ctrl/hdev_ctrl.c` | 1253 | L506, L900 | **已检查**（L508, L902） |
| `wmode_2_rfic` | `common/cmm_cfg.c` | 589 | L290 | 直接作为参数传递 |
| `HcGetAutoChCtrl` | `hw_ctrl/hdev_ctrl.c` | 1286 | L668 | 不检查（赋值给局部变量，仅 OCE 路径使用） |
| `AsicSetChBusyStat` | `hw_ctrl/cmm_asic.c` | 500 | L301 | **未检查** |
| `AsicGetChBusyCnt` | `hw_ctrl/cmm_asic.c` | 89 | （注释中，未使用） | — |
| `NdisZeroMemory` | os 封装 | — | L309-310, L905 | void |
| `NdisGetSystemUpTime` | os 封装 | — | L605 | void，通过参数返回 |
| `MlmeAllocateMemory` | 跨文件 | — | L180 | **已检查** |
| `MlmeFreeMemory` | 跨文件 | — | L200 | void |
| `MgtMacHeaderInit` | 跨文件 | — | L191 | void |
| `MakeOutgoingFrame` | 跨文件 | — | L195, L546, L591 | **未检查** |
| `MiniportMMRequest` | 跨文件 | — | L199 | **未检查** |
| `RTMPSendWirelessEvent` | 跨文件 | — | L172 | void |
| `mac_entry_delete` | 跨文件 | — | L209 | void |
| `RTEnqueueInternalCmd` | 跨文件 | — | L227 | **未检查** |
| `UpdateBeaconHandler` | 跨文件 | — | L615, L829 | **未检查** |
| `wlan_operate_get_ext_cha` | 跨文件 | — | L139 | — |
| `wlan_operate_get_ht_bw` | 跨文件 | — | L140 | — |
| `wlan_config_get_ch_band` | 跨文件 | — | L144 | — |
| `wlan_operate_set_ht_bw` | 跨文件 | — | L215 | **未检查** |
| `hc_radio_query_by_wdev` | 跨文件 | — | L716 | **已检查** |
| `scan_in_run_state` | 跨文件 | — | L722 | — |
| `IS_OCE_ENABLE` | 宏 | — | L806, L828 | — |
| `IS_RRM_ENABLE` | 宏 | — | L287 | — |
| `entry_get` | 跨文件 | — | L153 | 不判空 |
| `IS_ENTRY_CLIENT` | 宏 | — | L156 | — |
| `VALID_UCAST_ENTRY_WCID` | 宏 | — | L152 | — |
| `os_str_tol` | 跨文件 | — | L1020, L1048 | **未检查**（截断到 UCHAR） |
| `HC_STATUS_OK` | 宏/枚举 | — | L716 | 比较 |
| `hc_is_sw_sta_enable` | 跨文件 | — | L131 | 条件编译跳过 |
| `hc_is_sw_wcid` | 跨文件 | — | L163 | 条件编译跳过 |
| `wapp_handle_sta_disassoc` | 跨文件 | — | L207 | 条件编译跳过 |

### 外部调用 ap_qload.c 的函数

| 函数 | 调用方 | 行号 |
|------|--------|------|
| `QBSS_LoadInit` | `ap/ap.c` | L546 |
| `QBSS_LoadAlarmReset` | `os/linux/cfg80211/cfg80211_vndr_ap.c` | L61 |
| `QBSS_LoadAlarmReset` | `ap/ap_cfg.c` | L11995 |
| `QBSS_LoadAlarmResume` | `common/cmm_cmd.c` | L541 |
| `MakeQBSSLoadIe` | `common/bcn.c` | L1271 |
| `QBSS_LoadElementAppend` | `common/fsm/ap_mgmt_sync.c` | L969 |
| `QBSS_LoadUpdate` | `common/mlme.c` | L2469（通过 `update_ap_qload_to_bcn`） |
| `QBSS_LoadUpdate` | `hw_ctrl/hw_ctrl.c` | L1033 |
| `QBSS_LoadUpdate` | `feature/hs_r2/hotspot.c` | L1145（通过 `hotspot_update_ap_qload_to_bcn`） |
| `QBSS_LoadUpdate` | `feature/wapp/wapp.c` | L2651 |
| `QBSS_LoadIsAlarmIssued` | `common/bcn.c` | L1507 |
| `QBSS_LoadIsBusyTimeAccepted` | `ap/ap_autoChSel.c` | L733, L775 |
| `QBSS_LoadBusyTimeGet` | `ap/ap_autoChSel.c` | —（头文件声明） |
| `Show_QoSLoad_Proc` | `ap/ap_cfg.c` | L2752（注册为 iwpriv 命令） |
| `Show_QoSLoad_Proc` | `common/mlme.c` | L2501 |
| `Set_QloadClr_Proc` | `ap/ap_cfg.c` | L1680（注册为 iwpriv 命令） |
| `Set_QloadAlarmTimeThreshold_Proc` | `ap/ap_cfg.c` | L1681（注册为 iwpriv 命令） |
| `Set_QloadAlarmNumThreshold_Proc` | `ap/ap_cfg.c` | L1682（注册为 iwpriv 命令） |

---

## 4. 锁/原子操作边界

| 位置 | 行号 | 类型 |
|------|------|------|
| `QBSS_LoadUpdate` 全函数 | L646-L881 | **无锁**。函数访问 `pAd->ApCfg.MBSSID[]`、`pAd->OneSecMibBucket`、`pQloadCtrl` 等共享数据，无显式加锁。依赖于调用者保证单线程调用（主线程/定时器）。 |
| `QBSS_LoadUpdate` MIB bucket 读取 | L736, L767-768 | 读取 `OneSecMibBucket` 无锁 |
| `QBSS_LoadInit` | L284-322 | 无锁，遍历 BSSID |
| `Set_QloadClr_Proc` | L990-994 | 无锁，遍历 `wdev_list` |
| `QBSS_LoadAlarm` 内部循环 | L152-212 | 访问 `pAd->MacTab` 和 `entry_get`，注释中提到 `NdisReleaseSpinLock(&pAd->MacTabLock)` 被注释掉 |

---

## 5. 内存分配/释放边界

| 分配 | 释放 | 位置 |
|------|------|------|
| `MlmeAllocateMemory(&pOutBuffer)` | `MlmeFreeMemory(pOutBuffer)` | L180-L200 |
| 栈上 `_ELM_QBSS_LOAD` | 自动释放 | L526, L572 |

无堆内存泄漏路径：`MlmeAllocateMemory` 成功→发送→`MlmeFreeMemory`；失败→continue。

---

## 6. 循环边界记录

| 循环 | 上限 | 变异变量 |
|------|------|---------|
| QBSS_LoadInit for IdBss | `pAd->ApCfg.BssidNum` 且 `< MAX_BEACON_NUM` | IdBss++ |
| QBSS_LoadAlarm for i | `< pAd->ApCfg.BssidNum` 且 `< MAX_BEACON_NUM` | i++ |
| QBSS_LoadAlarm for StaId | `VALID_UCAST_ENTRY_WCID(pAd)` | StaId++ |
| QBSS_LoadUpdate for BssIdx | `pAd->ApCfg.BssidNum` | BssIdx++ |
| Set_QloadClr_Proc for i | `WDEV_NUM_MAX` | i++ |

---

## 7. 导出符号边界（EXPORT_SYMBOL）

本文件内**无** `EXPORT_SYMBOL`。所有非静态函数通过头文件声明暴露给同一内核模块内其他文件。

---

## 8. 函数指针注册和调用位置

| 函数指针 | 注册/赋值点 | 调用点 |
|----------|------------|--------|
| `arch_ops->archSetChBusyStat` | `cmm_asic.c` 外，芯片特定初始化代码 | `cmm_asic.c:505-506` → `archSetChBusyStat(pAd, enable)` |
| `arch_ops->archGetChBusyCnt` | 同上 | `cmm_asic.c:93-94` → `archGetChBusyCnt(pAd, BandIdx)` |
| iwpriv 命令表注册 | `ap_cfg.c:1680-1682` | `Set_QloadClr_Proc`, `Set_QloadAlarmTimeThreshold_Proc`, `Set_QloadAlarmNumThreshold_Proc` |
| iwpriv 命令表注册 | `ap_cfg.c:2752` | `Show_QoSLoad_Proc` |

---

## 9. 有条件声明但无定义的函数

所有在 `ap.h:445-460` 中声明且在本文件定义的函数**均有定义**。无外部声明但无定义的情况。

---

## 10. 总结

### 1. 调用链总条数

**38 条**编号调用链，覆盖文件内外所有函数调用路径。

### 2. 涉及文件清单（含行号范围）

| 文件 | 行号范围 |
|------|---------|
| `ap/ap_qload.c` | L1-L1055（全文） |
| `hw_ctrl/hdev_ctrl.c` | L1235-L1281（HcGetQloadCtrl, HcGetQloadCtrlByRf, hc_get_qload_by_wdev） |
| `hw_ctrl/hdev_ctrl.c` | L1286-L1292（HcGetAutoChCtrl） |
| `hw_ctrl/cmm_asic.c` | L89-L98（AsicGetChBusyCnt） |
| `hw_ctrl/cmm_asic.c` | L500-L511（AsicSetChBusyStat） |
| `common/cmm_cfg.c` | L589-L601（wmode_2_rfic） |
| `common/bcn.c` | L1271, L1507-L1518（MakeQBSSLoadIe, QBSS_LoadIsAlarmIssued） |
| `common/mlme.c` | L2468-L2469（update_ap_qload_to_bcn 调用入口） |
| `common/fsm/ap_mgmt_sync.c` | L959-L969（QBSS_LoadElementAppend 调用） |
| `ap/ap.c` | L545-L547（QBSS_LoadInit 调用） |
| `ap/ap_cfg.c` | L1680-L1682, L2752（iwpriv 命令注册） |
| `ap/ap_autoChSel.c` | L733, L775（QBSS_LoadIsBusyTimeAccepted） |
| `ap/ap_cfg.c` | L11995（QBSS_LoadAlarmReset） |
| `os/linux/cfg80211/cfg80211_vndr_ap.c` | L61（QBSS_LoadAlarmReset） |
| `common/cmm_cmd.c` | L541（QBSS_LoadAlarmResume） |
| `hw_ctrl/hw_ctrl.c` | L1033（QBSS_LoadUpdate） |
| `feature/hs_r2/hotspot.c` | L1137-L1145（hotspot_update_ap_qload_to_bcn） |
| `feature/wapp/wapp.c` | L2651（QBSS_LoadUpdate） |
| `include/rtmp_comm.h` | L59（AP_QLOAD_SUPPORT 定义） |
| `include/rtmp.h` | L5425-L5482（QLOAD_CTRL 结构体，含 QLOAD_FUNC_BUSY_TIME_STATS/ALARM 宏定义） |
| `include/ap/ap.h` | L445-L460（函数声明） |
| `include/hw_ctrl/hdev_ctrl.h` | L195-L197（函数声明） |
| `include/hw_ctrl/cmm_asic.h` | L183（AsicSetChBusyStat 声明） |

### 3. 有条件声明无定义的函数名

**无**。所有在本文件外声明且在 `ap_qload.c` 中定义的函数均有对应实现。

### 4. 条件编译宏出现位置汇总

| 宏 | 出现位置（行号） | 当前状态 |
|----|----------------|---------|
| `AP_QLOAD_SUPPORT` | L31（文件主守卫）, L1054（关闭） | **启用** |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | L80, L87, L94, L260, L313, L318, L344, L352, L373, L376, L398, L401, L451, L482, L655, L699, L749, L782, L834, L880, L908, L1017, L1023, L1045, L1049 | **启用** |
| `QLOAD_FUNC_BUSY_TIME_STATS` | L307, L311, L738, L748, L771, L781, L903, L907, L936, L964 | **启用** |
| `DOT11_N_SUPPORT` | L119, L126, L134, L221, L712, L763 | **启用** |
| `DOT11N_DRAFT3` | L120, L125, L135, L220 | **启用** |
| `SW_CONNECT_SUPPORT` | L130, L132, L162, L165 | **未启用** |
| `DOT11K_RRM_SUPPORT` | L286, L288 | **启用** |
| `CONFIG_HOTSPOT_R2` | L509, L512, L520, L551 | **未启用** |
| `OCE_SUPPORT` | L659, L666, L805, L813, L827, L830 | **启用** |
| `ACS_CTCC_SUPPORT` | L666, L727 | **未启用** |
| `OFFCHANNEL_SCAN_FEATURE` | L721, L724 | **启用** |
| `MAP_R2` | L205, L208 | **未启用** |

### 5. 所有函数指针注册和调用位置

| 位置 | 文件 | 行号 | 说明 |
|------|------|------|------|
| 注册 | `hw_ctrl/cmm_asic.c`（芯片初始化） | — | `arch_ops->archSetChBusyStat` — 芯片驱动层注册 |
| 调用 | `hw_ctrl/cmm_asic.c` | L505-506 | `ap_qload.c:301` → `AsicSetChBusyStat` → `archSetChBusyStat` |
| 注册 | `hw_ctrl/cmm_asic.c`（芯片初始化） | — | `arch_ops->archGetChBusyCnt` — 芯片驱动层注册 |
| 调用 | `hw_ctrl/cmm_asic.c` | L93-94 | `AsicGetChBusyCnt` → `archGetChBusyCnt`（`ap_qload.c` 注释中有引用但未调用） |
| 注册 | `ap/ap_cfg.c` | L1680-1682, L2752 | iwpriv 命令表 `PRIV_CMD` 结构体数组 |
| 调用 | iwpriv 用户态通过 ioctl 触发 | — | 内核根据命令名字符串匹配后调用对应处理函数 |

### 6. 所有返回值没被检查的地方——每处记行号和调用者

| 行号 | 调用者 | 返回值类型 | 描述 |
|------|--------|-----------|------|
| L117 | `QBSS_LoadAlarm` | `QLOAD_CTRL *` | `HcGetQloadCtrl` 返回值直接解引用，不判空 |
| L128 | `QBSS_LoadAlarm` | void | `QBSS_LoadAlarmSuspend` — void，无可检查 |
| L172 | `QBSS_LoadAlarm` | (隐含 int) | `RTMPSendWirelessEvent` — 不检查 |
| L195 | `QBSS_LoadAlarm` | (不明) | `MakeOutgoingFrame` — 不检查 |
| L199 | `QBSS_LoadAlarm` | `NDIS_STATUS` 或类似 | `MiniportMMRequest` — 不检查，发送失败静默忽略 |
| L227 | `QBSS_LoadAlarm` | `INT` 或类似 | `RTEnqueueInternalCmd` — 不检查，命令入队失败静默忽略 |
| L253 | `QBSS_LoadAlarmBusyTimeThresholdReset` | void | `HcGetQloadCtrl` 返回值直接解引用，不判空 |
| L301 | `QBSS_LoadInit` | `INT` | `AsicSetChBusyStat` — **不检查返回值** |
| L345 | `QBSS_LoadAlarmReset` | void | `HcGetQloadCtrl` 不判空 |
| L374 | `QBSS_LoadAlarmResume` | void | `HcGetQloadCtrl` 不判空 |
| L399 | `QBSS_LoadAlarmSuspend` | void | `HcGetQloadCtrl` 不判空 |
| L423 | `QBSS_LoadBusyTimeGet` | `QLOAD_CTRL *` | `HcGetQloadCtrl` 不判空 |
| L452 | `QBSS_LoadIsAlarmIssued` | `QLOAD_CTRL *` | `HcGetQloadCtrl` 不判空 |
| L483 | `QBSS_LoadIsBusyTimeAccepted` | `QLOAD_CTRL *` | `HcGetQloadCtrl` 不判空 |
| L528 | `QBSS_LoadElementAppend_HSTEST` | (条件编译) | `HcGetQloadCtrl` 不判空 |
| L546 | `QBSS_LoadElementAppend_HSTEST` | — | `MakeOutgoingFrame` 不检查 |
| L591 | `QBSS_LoadElementAppend` | — | `MakeOutgoingFrame` 不检查 |
| L603 | `update_ap_qload_to_bcn` | `QLOAD_CTRL *` | `HcGetQloadCtrl` 不判空 |
| L615 | `update_ap_qload_to_bcn` | — | `UpdateBeaconHandler` 不检查 |
| L662 | `QBSS_LoadUpdate` | `QLOAD_CTRL *` | `HcGetQloadCtrl` 不判空 |
| L829 | `QBSS_LoadUpdate` | — | `UpdateBeaconHandler` 不检查（OCE 路径） |
| L939 | `Show_QoSLoad_Proc` | `QLOAD_CTRL *` | `HcGetQloadCtrl` 不判空 |
| L1018 | `Set_QloadAlarmTimeThreshold_Proc` | `QLOAD_CTRL *` | `HcGetQloadCtrl` 不判空 |
| L1020 | `Set_QloadAlarmTimeThreshold_Proc` | `long` | `os_str_tol` 返回值不检查有效性，直接截断到 `UCHAR` |
| L1046 | `Set_QloadAlarmNumThreshold_Proc` | `QLOAD_CTRL *` | `HcGetQloadCtrl` 不判空 |
| L1048 | `Set_QloadAlarmNumThreshold_Proc` | `long` | `os_str_tol` 返回值不检查有效性，直接截断到 `UCHAR` |

### 7. 所有错误被静默消耗的地方

| 行号 | 函数 | 静默的错误 |
|------|------|-----------|
| L199 | `MiniportMMRequest` | 去认证帧发送失败。若硬件队列满或内存临时不足，站点的去认证帧丢失，该站点不会被断开。调用者 `continue` 后放弃该站点。 |
| L227 | `RTEnqueueInternalCmd` | 信道重新扫描命令入队失败。报警触发的信道切换请求静默丢失，后续不再重试。 |
| L301 | `AsicSetChBusyStat` | 硬件信道忙统计使能失败。`QBSS_LoadInit` 继续执行，后续所有 qload 数据可能无效但无错误回传路径。 |
| L1020 | `os_str_tol` 截断 | 用户输入转换为 `UCHAR` 时超出范围的值被静默截断（例如输入 `300` → 44）。 |
| L1048 | `os_str_tol` 截断 | 同上。 |

### 8. 涉及的其他模块名称

| 模块 | 相关函数 |
|------|---------|
| **HW Ctrl 模块** (`hw_ctrl/`) | `HcGetQloadCtrl`, `HcGetQloadCtrlByRf`, `hc_get_qload_by_wdev`, `HcGetAutoChCtrl`, `AsicSetChBusyStat`, `AsicGetChBusyCnt` |
| **MAC 架构操作表** (`_RTMP_ARCH_OP`) | `archSetChBusyStat`, `archGetChBusyCnt` |
| **信道/频段模块** (`common/`) | `wmode_2_rfic`, `wlan_operate_get_ext_cha`, `wlan_operate_get_ht_bw`, `wlan_config_get_ch_band`, `wlan_operate_set_ht_bw` |
| **Beacon 模块** (`common/bcn.c`) | `MakeQBSSLoadIe`, `UpdateBeaconHandler` |
| **MLME 模块** (`common/mlme.c`) | `MlmeAllocateMemory`, `MlmeFreeMemory`, `MgtMacHeaderInit`, `update_ap_qload_to_bcn` 调用入口 |
| **管理帧发送** | `MiniportMMRequest`, `MakeOutgoingFrame` |
| **MAC 表管理** | `entry_get`, `mac_entry_delete`, `VALID_UCAST_ENTRY_WCID`, `IS_ENTRY_CLIENT` |
| **无线事件** | `RTMPSendWirelessEvent` |
| **扫描模块** | `scan_in_run_state`, `CMDTHREAD_CHAN_RESCAN`, `RTEnqueueInternalCmd` |
| **iwpriv 命令框架** (`ap/ap_cfg.c`) | 函数指针注册到 `PRIV_CMD` 表 |
| **OCE 模块** (`feature/oce/`) | `IS_OCE_ENABLE` |
| **RRM 模块** | `IS_RRM_ENABLE` |
| **MAP/WAPP** (条件编译，当前不启用) | `IS_MAP_ENABLE`, `IS_MAP_R2_ENABLE`, `wapp_handle_sta_disassoc` |
| **软件连接 (SW_CONNECT)** | `hc_is_sw_sta_enable`, `hc_is_sw_wcid`（当前未启用） |
| **Hotspot R2** (当前未启用) | `QBSS_LoadElementAppend_HSTEST` |
| **Auto Channel Select** (`ap/ap_autoChSel.c`) | `QBSS_LoadIsBusyTimeAccepted`, `QBSS_LoadBusyTimeGet` 的调用者 |

---

## 11. 特别提示

### 11.1 `RTEnqueueInternalCmd` 潜在数据竞争
`ap_qload.c:227` 将 `for` 循环变量 `i` 的地址入队：
```c
RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, (VOID *)&i, sizeof(UCHAR));
```
`i` 在 `for` 循环作用域内，循环结束后其地址失效。`CMDTHREAD_CHAN_RESCAN` 命令处理可能延迟到循环之后执行，此时 `i` 指向的栈内存已释放。**这取决于 `RTEnqueueInternalCmd` 是否复制数据**——若复制，无问题；若仅保存指针，则是 use-after-free。

### 11.2 HcGetQloadCtrl 返回值不判空模式
`HcGetQloadCtrl` 在文件中被调用 **14 处**，没有一处做空指针检查。对比之下，`HcGetQloadCtrlByRf`（调用 1 次，检查空指针）和 `hc_get_qload_by_wdev`（调用 2 次，均检查空指针）的使用更安全。若 `pAd->hdev_ctrl` 未正确初始化，所有 qload 路径都将触发空指针异常。

### 11.3 UpTime 回绕风险
`QBSS_LoadUpdate` L694-L696 中 `UpTime - pQloadCtrl->QloadUpTimeLast`：`ULONG` 在 32 位系统上约 49.7 天会回绕到 0。回绕时差值计算为极大的正数，导致 `TimePeriod` 异常大，可能触发非预期的报警阈值重算。

### 11.4 整数溢出路径
`QBSS_LoadAlarmBusyTimeThresholdReset` L256-L258：
```c
pQloadCtrl->QloadBusyTimeThreshold = TimePeriod;     // UINT32, max ~4.29e9
pQloadCtrl->QloadBusyTimeThreshold *= pQloadCtrl->QloadAlarmBusyTimeThreshold; // × (UINT8, max 100)
// 中间结果可达 4.29e11 → UINT32 溢出
pQloadCtrl->QloadBusyTimeThreshold /= 100;
pQloadCtrl->QloadBusyTimeThreshold <<= 10;
```
`QloadBusyTimeThreshold` 在乘法中会溢出回绕，除以 100 和左移 10 后的结果不可预期。但该阈值默认为 0（禁用了报警功能），因此默认配置下该路径不执行。
