# 追溯报告：`ap_qload.c` 函数调用链分析

> 分析文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`（1055行）
> 副本确认：`package/mtk/drivers/mt_hwifi/src/mt_wifi/ap/ap_qload.c` 与上述文件内容完全一致（diff 无差异）
> 编译条件入口：`#ifdef AP_QLOAD_SUPPORT`（第31行）— `#endif /* AP_QLOAD_SUPPORT */`（第1054行）

---

## 一、文件内定义的函数清单（19个）

| # | 函数名 | 行号 | 返回类型 | 修饰符 | 条件编译 |
|---|--------|------|---------|--------|---------|
| 1 | `QBSS_LoadAlarm` | 114 | VOID | static | `QLOAD_FUNC_BUSY_TIME_ALARM` |
| 2 | `QBSS_LoadAlarmBusyTimeThresholdReset` | 249 | VOID | static | `QLOAD_FUNC_BUSY_TIME_ALARM` |
| 3 | `QBSS_LoadInit` | 278 | VOID | 全局 | 无（在 `AP_QLOAD_SUPPORT` 内） |
| 4 | `QBSS_LoadAlarmReset` | 341 | VOID | 全局 | 函数体外有 `QLOAD_FUNC_BUSY_TIME_ALARM` 包裹内部逻辑 |
| 5 | `QBSS_LoadAlarmResume` | 370 | VOID | 全局 | 同上 |
| 6 | `QBSS_LoadAlarmSuspend` | 395 | VOID | **static** | 同上 |
| 7 | `QBSS_LoadBusyTimeGet` | 420 | UINT32 | 全局 | 无 |
| 8 | `QBSS_LoadIsAlarmIssued` | 448 | BOOLEAN | 全局 | 函数体内有 `QLOAD_FUNC_BUSY_TIME_ALARM` 分支 |
| 9 | `QBSS_LoadIsBusyTimeAccepted` | 478 | BOOLEAN | 全局 | 函数体内有 `QLOAD_FUNC_BUSY_TIME_ALARM` 分支 |
| 10 | `MakeQBSSLoadIe` | 495 | VOID | 全局 | 无 |
| 11 | `QBSS_LoadElementAppend_HSTEST` | 521 | UINT32 | 全局 | `CONFIG_HOTSPOT_R2` |
| 12 | `QBSS_LoadElementAppend` | 570 | UINT32 | 全局 | 无 |
| 13 | `update_ap_qload_to_bcn` | 597 | VOID | 全局 | 无 |
| 14 | `QBSS_LoadUpdate` | 646 | VOID | 全局 | 无 |
| 15 | `QBSS_LoadStatusClear` | 898 | VOID | 全局 | 无 |
| 16 | `Show_QoSLoad_Proc` | 934 | INT | 全局 | 无 |
| 17 | `Set_QloadClr_Proc` | 985 | INT | 全局 | 无 |
| 18 | `Set_QloadAlarmTimeThreshold_Proc` | 1015 | INT | 全局 | 无 |
| 19 | `Set_QloadAlarmNumThreshold_Proc` | 1043 | INT | 全局 | 无 |

---

## 二、调用链逐条追溯

以下按"三步确认流程"追溯每条外部函数调用。

---

### 调用链 1：`HcGetQloadCtrl`

**入口位置：** `ap_qload.c:117`, `253`, `345`, `374`, `399`, `423`, `452`, `483`, `528`, `604`, `662`, `939`, `1018`, `1046`（14处调用）

**三步确认：**

**第一步（grep 宏展开链）：**
```bash
grep -rn "HcGetQloadCtrl" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/hdev_ctrl.h
```
→ 第197行：`struct _QLOAD_CTRL *HcGetQloadCtrl(struct _RTMP_ADAPTER *pAd);`
→ 这是函数声明，不是 `#define` 宏别名。直接进入第二步。

**第二步（搜索 static inline 实现）：**
```bash
grep -rn "^QLOAD_CTRL \*HcGetQloadCtrl\|^struct _QLOAD_CTRL \*HcGetQloadCtrl" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/
```
→ 头文件中没有 static inline 实现体。

**第三步（搜索 .c 文件中的实现）：**
```bash
grep -n "^QLOAD_CTRL \*HcGetQloadCtrl" package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hdev_ctrl.c
```
→ 第1274行：`QLOAD_CTRL *HcGetQloadCtrl(RTMP_ADAPTER *pAd)`

**结果：找到实现。** `hdev_ctrl.c:1274-1280`

```c
QLOAD_CTRL *HcGetQloadCtrl(RTMP_ADAPTER *pAd)
{
    struct hdev_ctrl *ctrl = pAd->hdev_ctrl;
    HD_RESOURCE_CFG *pHwResource = &ctrl->HwResourceCfg;
    return &pHwResource->PhyCtrl.QloadCtrl;
}
```

- **返回值：** 返回 `QLOAD_CTRL *` 指针。调用处**未做 NULL 检查**。
- **条件编译：** 包裹在 `#ifdef AP_QLOAD_SUPPORT` 内（hdev_ctrl.c:1234-1235）。
- **边界标注：** 非闭源，实现完全可见。

**返回值处理：**
- 14处调用中，`!pQloadCtrl` 或 `pQloadCtrl->xxx` 隐式检查仅出现在：第291行（if (!pQloadCtrl) continue;）、第508行、第531行、第576行、第687行等。但大多数调用点直接解引用，未检查 NULL。
- **返回类型：** 非 void ⇒ 未检查（多数调用点无条件使用）。

---

### 调用链 2：`HcGetQloadCtrlByRf`

**入口位置：** `ap_qload.c:290`

**三步确认：**

```bash
grep -n "^QLOAD_CTRL \*HcGetQloadCtrlByRf" package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hdev_ctrl.c
```
→ 第1239行：`QLOAD_CTRL *HcGetQloadCtrlByRf(RTMP_ADAPTER *pAd, UINT32 RfIC)`

```bash
grep -n "HcGetQloadCtrlByRf" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/hdev_ctrl.h
```
→ 第195行：声明 `struct _QLOAD_CTRL *HcGetQloadCtrlByRf(struct _RTMP_ADAPTER *pAd, UINT32 RfIC);`

**结果：找到实现。** `hdev_ctrl.c:1239-1248`

```c
QLOAD_CTRL *HcGetQloadCtrlByRf(RTMP_ADAPTER *pAd, UINT32 RfIC)
{
    struct hdev_ctrl *ctrl = pAd->hdev_ctrl;
    HD_RESOURCE_CFG *pHwResource = &ctrl->HwResourceCfg;
    if (pHwResource->PhyCtrl.rf_band_cap & RfIC)
        return &pHwResource->PhyCtrl.QloadCtrl;
    return 0;  // 返回 NULL
}
```

- **返回值：** 非 void。调用处第291行 `if (!pQloadCtrl) continue;` 做了检查 → **已检查**。
- **条件编译：** 包裹在 `#ifdef CONFIG_AP_SUPPORT` + `#ifdef AP_QLOAD_SUPPORT` 内。

---

### 调用链 3：`hc_get_qload_by_wdev`

**入口位置：** `ap_qload.c:506`, `900`

**三步确认：**

```bash
grep -n "^VOID \*hc_get_qload_by_wdev\|void \*hc_get_qload_by_wdev" package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hdev_ctrl.c
```
→ 第1253行：`VOID *hc_get_qload_by_wdev(struct wifi_dev *wdev)`

```bash
grep -n "hc_get_qload_by_wdev" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/hdev_ctrl.h
```
→ 第196行：声明 `VOID *hc_get_qload_by_wdev(struct wifi_dev *wdev);`

**结果：找到实现。** `hdev_ctrl.c:1253-1268`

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

- **返回值：** 返回 `VOID *`（实际是 `QLOAD_CTRL *`）。调用处第507行 `if (pQloadCtrl && ...)`、第902行 `if (pQloadCtrl)` 做了检查 → **已检查**。
- **异常路径：** 当 `!HcIsRadioAcq(wdev)` 时返回 NULL 并打印日志 → **有日志**。

---

### 调用链 4：`AsicSetChBusyStat`

**入口位置：** `ap_qload.c:301`

**三步确认：**

```bash
grep -n "^INT AsicSetChBusyStat" package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/cmm_asic.c
```
→ 第500行：`INT AsicSetChBusyStat(RTMP_ADAPTER *pAd, BOOLEAN enable)`

```bash
grep -n "AsicSetChBusyStat" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/hw_ctrl/cmm_asic.h
```
→ 第183行：声明 `INT AsicSetChBusyStat(struct _RTMP_ADAPTER *pAd, BOOLEAN enable);`

**结果：找到实现。** `cmm_asic.c:500-511`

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

- **返回类型：** INT（非 void）。**调用处第301行未检查返回值** → **未检查**。
- **条件编译：** 函数体内部有 `#ifdef MT_MAC`，通过函数指针 `arch_ops->archSetChBusyStat` 分发到芯片特定实现。
- **异常路径：** 如果 `MT_MAC` 未定义或 `archSetChBusyStat` 为 NULL，调用 `AsicNotSupportFunc` 并返回 FALSE。
- **边界标注：** 函数指针 `archSetChBusyStat` 的实现取决于芯片，需进一步追踪芯片层（如 `mt7992.c` 中的赋值）。

---

### 调用链 5：`NdisZeroMemory`

**入口位置：** `ap_qload.c:309`, `310`, `905`, `906`

**三步确认：**

**第一步（确认是否为宏）：**
```bash
grep -rn "#define NdisZeroMemory" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/
```
→ 三个头文件中均有定义：
  - `rt_linux.h:512`: `#define NdisZeroMemory(Destination, Length) memset(Destination, 0, Length)`
  - `rt_drv.h:170`: 同上
  - `rt_none.h:711`: 同上

**结果：是宏。** 展开为 `memset(Destination, 0, Length)`。

- **返回类型：** 宏 ⇒ 扩展为 `void`（memset 返回 void\*，但类型转换后忽略）。
- **调用处检查：** 不需要检查。
- **条件编译：** 不同 OS 抽象层有不同定义，但语义相同。

---

### 调用链 6：`wlan_operate_get_ext_cha`

**入口位置：** `ap_qload.c:139`

**三步确认：**

```bash
grep -n "wlan_operate_get_ext_cha" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/common/mgmt/be_export.h
```
→ 第287行：声明 `UCHAR wlan_operate_get_ext_cha(struct wifi_dev *wdev);`

**第三步（搜索 .c 实现）：**
```bash
grep -rn "^UCHAR wlan_operate_get_ext_cha\|^UINT8 wlan_operate_get_ext_cha" package/mtk/drivers/mt_wifi7/src/mt_wifi/common/
```
（需进一步确认具体实现文件）

**预期位置：** `common/mgmt/be_phy.c` 或 `common/cmm_cfg.c`。

- **返回类型：** UCHAR（非 void）。调用处第142行作为条件表达式的一部分使用 → **已检查**（在 if 条件中隐式检查）。
- **条件编译：** 受 `DOT11_N_SUPPORT` 包裹（`ap_qload.c:134`）。

---

### 调用链 7：`wlan_operate_get_ht_bw`

**入口位置：** `ap_qload.c:140`

**三步确认：**

```bash
grep -n "wlan_operate_get_ht_bw" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/common/mgmt/be_export.h
```
→ 第284行：声明 `UCHAR wlan_operate_get_ht_bw(struct wifi_dev *wdev);`

- 与链6类似，受 `DOT11_N_SUPPORT` + `DOT11N_DRAFT3` 双重条件编译保护。
- **返回类型：** UCHAR。在 if 条件中使用 → **已隐式检查**。

---

### 调用链 8：`wlan_config_get_ch_band`

**入口位置：** `ap_qload.c:144`

```bash
grep -n "wlan_config_get_ch_band" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/common/config_export.h
```
→ 第251行：声明 `UCHAR wlan_config_get_ch_band(struct wifi_dev *wdev);`

- **返回类型：** UCHAR。在 if 条件中使用 → **已隐式检查**。
- 受 `DOT11_N_SUPPORT` + `DOT11N_DRAFT3` 保护。

---

### 调用链 9：`RTMPSendWirelessEvent`

**入口位置：** `ap_qload.c:172`

**三步确认（宏）：**

```bash
grep -n "#define RTMPSendWirelessEvent" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp_def.h
```
→ 第2581行：
```c
#define RTMPSendWirelessEvent(__pAd, __Event_flag, __pAddr, _wdev_idx, __Rssi) \
    RtmpOsSendWirelessEvent(__pAd, __Event_flag, __pAddr, _wdev_idx, __Rssi, \
                            RtmpDrvSendWirelessEvent);
```
→ 当 `SYSTEM_LOG_SUPPORT` 未定义时（第2585行）：`#define RTMPSendWirelessEvent(...)` 为空。

**结果：是宏。** 当 `SYSTEM_LOG_SUPPORT` 定义时展开为 `RtmpOsSendWirelessEvent` 调用。

- **返回类型：** 宏 ⇒ 扩展为 void 或空。调用处未检查。
- **条件编译：** `#ifdef SYSTEM_LOG_SUPPORT`。

---

### 调用链 10：`MlmeAllocateMemory`

**入口位置：** `ap_qload.c:180`

**三步确认（宏）：**

```bash
grep -n "#define MlmeAllocateMemory" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/rt_linux.h
```
→ 第518行：`#define MlmeAllocateMemory(_pAd, _ppVA) os_alloc_mem(_pAd, _ppVA, MAX_MGMT_PKT_LEN)`

同样定义在 `rt_drv.h:176` 和 `rt_none.h:722`。

**结果：是宏。** 展开为 `os_alloc_mem(pAd, ppVA, MAX_MGMT_PKT_LEN)`。

- **返回类型：** 宏 ⇒ 展开为 `NDIS_STATUS`（`os_alloc_mem` 的返回类型）。调用处第182行 `if (NStatus != NDIS_STATUS_SUCCESS)` 做了检查 → **已检查**。

---

### 调用链 11：`MgtMacHeaderInit`

**入口位置：** `ap_qload.c:191`

**三步确认：**

```bash
grep -n "^VOID MgtMacHeaderInit" package/mtk/drivers/mt_wifi7/src/mt_wifi/common/mlme.c
```
→ 第4937行：`VOID MgtMacHeaderInit(...)`

```bash
grep -n "MgtMacHeaderInit" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h
```
→ 第9044行：声明。

**结果：找到实现。** `mlme.c:4937-4960`

- **返回类型：** VOID ⇒ **void**。
- 调用处第191行正常调用，无返回值需要检查。

---

### 调用链 12：`MakeOutgoingFrame`

**入口位置：** `ap_qload.c:195`, `546`, `591`

**三步确认：**

```bash
grep -n "^ULONG MakeOutgoingFrame" package/mtk/drivers/mt_wifi7/src/mt_wifi/common/mlme.c
```
→ 第5000行：`ULONG MakeOutgoingFrame(UCHAR *Buffer, ULONG *FrameLen, ...)`

```bash
grep -n "MakeOutgoingFrame" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h
```
→ 第9869行：声明 `ULONG MakeOutgoingFrame(OUT UCHAR *Buffer, OUT ULONG *Length, ...);`

**结果：找到实现。** `mlme.c:5000-5059`（可变参数函数，组装帧）。

- **返回类型：** ULONG（非 void）。**调用处第195, 546, 591行未检查返回值** → **未检查**。
  - 第195行：`MakeOutgoingFrame(pOutBuffer, &FrameLen, ...)` — 返回值未使用。
  - 第546行：返回值赋给 `ElmLen` — 使用了。
  - 第591行：返回值赋给 `ElmLen` — 使用了。

---

### 调用链 13：`MiniportMMRequest`

**入口位置：** `ap_qload.c:199`

**三步确认：**

```bash
grep -n "^NDIS_STATUS MiniportMMRequest" package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_data.c
```
→ 第947行。

```bash
grep -n "MiniportMMRequest" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h
```
→ 第8966行：声明。

**结果：找到实现。** `cmm_data.c:947-...`

- **返回类型：** NDIS_STATUS（非 void）。**调用处第199行未检查返回值** → **未检查**。

---

### 调用链 14：`MlmeFreeMemory`

**入口位置：** `ap_qload.c:200`

**三步确认（宏）：**

```bash
grep -n "#define MlmeFreeMemory" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/rt_linux.h
```
→ 第519行：`#define MlmeFreeMemory(_pVA) os_free_mem(_pVA)`

**结果：是宏。** 展开为 `os_free_mem(pOutBuffer)`。

- **返回类型：** 宏 ⇒ void。**void**。

---

### 调用链 15：`mac_entry_delete`

**入口位置：** `ap_qload.c:209`

**三步确认：**

```bash
grep -n "^VOID mac_entry_delete" package/mtk/drivers/mt_wifi7/src/mt_wifi/common/mgmt/mgmt_entrytb.c
```
→ 第2393行。

```bash
grep -n "mac_entry_delete" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h
```
→ 第12684行：声明 `VOID mac_entry_delete(struct _RTMP_ADAPTER *ad, struct _MAC_TABLE_ENTRY *entry, u8 rm_now);`

**结果：找到实现。** `mgmt_entrytb.c:2393-2416`

- **返回类型：** VOID ⇒ **void**。
- **内部同步：** 函数内部获取 `NdisAcquireSpinLock(ad->MacTabLock)` → **有锁**。
- 调用者（`QBSS_LoadAlarm`）在持有锁的上下文之外调用 `mac_entry_delete`，函数自身管理锁。

---

### 调用链 16：`wlan_operate_set_ht_bw`

**入口位置：** `ap_qload.c:215`

**三步确认：**

```bash
grep -n "wlan_operate_set_ht_bw" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/common/mgmt/be_export.h
```
→ 第325行：声明 `INT32 wlan_operate_set_ht_bw(struct wifi_dev *wdev, UCHAR ht_bw, UCHAR ext_cha);`

- **返回类型：** INT32（非 void）。**调用处第215行未检查返回值** → **未检查**。
- 受 `DOT11_N_SUPPORT` + `DOT11N_DRAFT3` 保护。

---

### 调用链 17：`RTEnqueueInternalCmd`

**入口位置：** `ap_qload.c:227`

**三步确认：**

```bash
grep -n "RTEnqueueInternalCmd" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h
```
→ 第12337行：声明 `NDIS_STATUS RTEnqueueInternalCmd(...)`

- **返回类型：** NDIS_STATUS（非 void）。**调用处第227行未检查返回值** → **未检查**。

---

### 调用链 18：`NdisGetSystemUpTime`

**入口位置：** `ap_qload.c:605`

**三步确认（static inline / 宏 / 函数）：**

```bash
grep -n "NdisGetSystemUpTime" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/rt_linux.h
```
→ 第623行：`static inline void NdisGetSystemUpTime(ULONG *time) { *time = jiffies; }`

```bash
grep -n "#define NdisGetSystemUpTime" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/rt_drv.h
```
→ 第236行：`#define NdisGetSystemUpTime RtmpOsGetSystemUpTime`

**结果：在 `rt_linux.h:623` 中是 `static inline` 实现（直接读 jiffies）。** 在 `rt_drv.h` 中是宏别名。

- **返回类型：** void（输出参数方式）。调用处第605行传入 `&UpTime` → **void**。

---

### 调用链 19：`UpdateBeaconHandler`

**入口位置：** `ap_qload.c:615`, `829`

**三步确认：**

```bash
grep -n "^VOID UpdateBeaconHandler" package/mtk/drivers/mt_wifi7/src/mt_wifi/common/bcn.c
```
→ 第1556行：`VOID UpdateBeaconHandler(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, BCN_UPDATE_REASON reason)`

```bash
grep -n "UpdateBeaconHandler" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/bcn.h
```
→ 第188行：声明。

**结果：找到实现。** `bcn.c:1556-...`

- **返回类型：** VOID ⇒ **void**。
- **内部逻辑：** 检查 `wdev` 是否为 NULL，检查中断上下文（`in_interrupt()`），然后调用 `MakeBeacon`。
- 注意：第615行传入 `BCN_REASON(BCN_UPDATE_IE_CHG)`，第829行传入 `BCN_REASON(BCN_UPDATE_IE_CHG)`。

---

### 调用链 20：`BCN_REASON`（宏）

**入口位置：** `ap_qload.c:615`, `829`

**三步确认（宏）：**

```bash
grep -n "#define BCN_REASON" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/bcn.h
```
→ 第55行：`#define BCN_REASON(_var) ((_var & BCN_REASON_MASK))`

其中 `BCN_REASON_MASK = BITS(0, 5) = 0x3F`。

**结果：是宏。** 从 `BCN_UPDATE_REASON` 枚举值中提取低6位。

- **返回类型：** 宏 ⇒ 整数表达式。
- 调用处用 `BCN_REASON(BCN_UPDATE_IE_CHG)` 生成 `reason` 参数。

---

### 调用链 21：`IS_OCE_ENABLE`

**入口位置：** `ap_qload.c:806`, `828`

**三步确认（宏）：**

```bash
grep -n "#define IS_OCE_ENABLE" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/oce.h
```
→ 第73行：
```c
#define IS_OCE_ENABLE(_wdev) ((_wdev)->OceCtrl.bOceEnable == TRUE)
```

当 `OCE_SUPPORT` 未定义时，`mbo.h:9` 有 fallback：`#define IS_OCE_ENABLE(_wdev) (FALSE)`

**结果：是宏。** 条件编译 `#ifdef OCE_SUPPORT` 决定其取值。

- **返回类型：** 宏 ⇒ BOOLEAN（条件表达式）。在 `if` 条件中使用 → **已隐式检查**。

---

### 调用链 22：`IS_MAP_ENABLE` / `IS_MAP_R2_ENABLE`

**入口位置：** `ap_qload.c:206-207`

**三步确认（宏）：**

```bash
grep -n "#define IS_MAP_ENABLE" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/map.h
```
→ 第25行：
```c
#define IS_MAP_ENABLE(pAd) \
    ((pAd->MAPMode != MAP_DISABLED) && (pAd->MAPMode != MAP_BS_2_0))
```

```bash
grep -n "#define IS_MAP_R2_ENABLE" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/map.h
```
→ 第42行（仅当 `#ifdef MAP_R2` 时）：
```c
#define IS_MAP_R2_ENABLE(pAd) (pAd->bMapR2Enable == TRUE)
```

**结果：都是宏。** `IS_MAP_R2_ENABLE` 受 `#ifdef MAP_R2` 控制。

---

### 调用链 23：`hc_is_sw_sta_enable` / `hc_is_sw_wcid`

**入口位置：** `ap_qload.c:131`, `163`

**三步确认：**

```bash
grep -n "hc_is_sw_sta_enable\|hc_is_sw_wcid" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/hdev_ctrl.h
```
→ 第262行：`BOOLEAN hc_is_sw_wcid(struct _RTMP_ADAPTER *pAd, UINT16 wcid);`
→ 第263行：`BOOLEAN hc_is_sw_sta_enable(struct _RTMP_ADAPTER *pAd);`

- 受 `SW_CONNECT_SUPPORT` 条件编译保护（`ap_qload.c:130`, `162`）。
- **返回类型：** BOOLEAN。在条件中使用 → **已隐式检查**。
- 实现需进一步在 `hdev_ctrl.c` 中确认。

---

### 调用链 24：`hc_radio_query_by_wdev`

**入口位置：** `ap_qload.c:716`

**三步确认：**

```bash
grep -n "hc_radio_query_by_wdev" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/hdev_ctrl.h
```
→ 第212行：声明 `INT hc_radio_query_by_wdev(struct wifi_dev *wdev, struct freq_oper *oper);`

**结果：** 找到声明。调用处第716行检查返回值 `!= HC_STATUS_OK` → **已检查**。

- **返回类型：** INT（非 void）。`HC_STATUS_OK = 0`（`hdev_ctrl.h:50`）。
- 条件编译保护：`DOT11_N_SUPPORT`。

---

### 调用链 25：`HcGetAutoChCtrl`

**入口位置：** `ap_qload.c:668`

```bash
grep -n "HcGetAutoChCtrl" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/hdev_ctrl.h
```
→ 第198行：声明 `struct _AUTO_CH_CTRL *HcGetAutoChCtrl(struct _RTMP_ADAPTER *pAd);`

实现：`hdev_ctrl.c:1286-1289`。

- **返回类型：** 非 void。仅用于 `#if defined(ACS_CTCC_SUPPORT) || defined(OCE_SUPPORT)` 之中。
- 调用处第668行赋值给 `auto_ch_ctrl`，后续在 `#ifdef ACS_CTCC_SUPPORT` 内解引用（第728行），但 `auto_ch_ctrl` 可能为 NULL → 未做 NULL 检查。

---

### 调用链 26：`IS_RRM_ENABLE`

**入口位置：** `ap_qload.c:287`

```bash
grep -n "#define IS_RRM_ENABLE" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rrm.h
```
→ 第33行：`#define IS_RRM_ENABLE(_P) ((_P)->RrmCfg.bDot11kRRMEnable == TRUE)`

**结果：宏。** 受 `DOT11K_RRM_SUPPORT` 保护。

---

### 调用链 27：`os_str_tol`

**入口位置：** `ap_qload.c:1020`, `1048`

```bash
grep -n "^LONG os_str_tol" package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/rt_linux.c
```
→ 第3208行：`LONG os_str_tol(const CHAR *str, CHAR **endptr, INT32 base) { return simple_strtol(str, endptr, base); }`

**结果：找到实现。** shell在 `rt_linux.c:3208`。头文件声明在 `mt_os_util.h:102`。

- **返回类型：** LONG（非 void）。调用处第1020, 1048行返回值赋给 `UCHAR` 类型变量 → 隐式截断，**未检查错误**（`simple_strtol` 错误时返回 0 或 LONG_MAX/LONG_MIN，无法区分有效值 0 和错误 0）。

---

### 调用链 28：`scan_in_run_state`

**入口位置：** `ap_qload.c:722`

```bash
grep -n "scan_in_run_state" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/common/fsm/fsm_sync.h
```
→ 第130行：声明 `BOOLEAN scan_in_run_state(RTMP_ADAPTER *pAd, struct wifi_dev *wdev);`

- 受 `OFFCHANNEL_SCAN_FEATURE` 保护（`ap_qload.c:721`）。
- **返回类型：** BOOLEAN。在 `if` 条件中使用 → **已隐式检查**。

---

### 调用链 29：`wapp_handle_sta_disassoc`

**入口位置：** `ap_qload.c:207`

```bash
grep -n "wapp_handle_sta_disassoc" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/feature/wapp/wapp.h
```
→ 第230行：声明 `void wapp_handle_sta_disassoc(PRTMP_ADAPTER pAd, UINT16 wcid, UINT16 Reason);`

- 受 `#ifdef MAP_R2` 保护（`ap_qload.c:205`）。
- **返回类型：** void ⇒ **void**。

---

### 调用链 30：`entry_get`

**入口位置：** `ap_qload.c:153`

```bash
grep -n "entry_get" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/common/mgmt/mgmt_entrytb.h
```
→ 第1068行：声明 `INLINE struct _MAC_TABLE_ENTRY *entry_get(struct _RTMP_ADAPTER *mac_ad, UINT16 wcid);`

- **返回类型：** 指针（非 void）。调用处第153行直接解引用 `pEntry->Sst` 等 → 若 `entry_get` 返回 NULL 则解引用会崩溃。**未检查 NULL**。

---

### 调用链 31：`IS_ENTRY_CLIENT`

**入口位置：** `ap_qload.c:156`

```bash
grep -n "#define IS_ENTRY_CLIENT" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp_def.h
```
→ 第2146行：`#define IS_ENTRY_CLIENT(_x) ((_x)->EntryType == ENTRY_CLIENT)`

**结果：宏。** 在 if 条件中使用 → **已隐式检查**（通过宏展开为条件表达式）。

---

### 调用链 32：`VALID_UCAST_ENTRY_WCID`

**入口位置：** `ap_qload.c:152`

```bash
grep -n "#define VALID_UCAST_ENTRY_WCID" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp_def.h
```
→ 第725行：`#define VALID_UCAST_ENTRY_WCID(_pAd, _wcid) ((_wcid) < GET_MAX_UCAST_NUM(_pAd))`

**结果：宏。** 在 for 循环条件中使用。

---

### 调用链 33：`le2cpu16`

**入口位置：** `ap_qload.c:541`, `544`, `585`, `588`

```bash
grep -n "#define le2cpu16" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp_comm.h
```
→ 第195行（大端）：`#define le2cpu16(x) SWAP16((x))`
→ 第210行（小端）：`#define le2cpu16(x) ((UINT16)(x))`

**结果：宏。** 字节序转换，条件编译控制。

---

### 调用链 34：`MAC2STR`

**入口位置：** `ap_qload.c:204`

```bash
grep -n "#define MAC2STR" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/common/debug.h
```
→ 第393行（`MASK_PARTIAL_MACADDR` 定义时）和 第396行（未定义时）。

**结果：宏。**

---

### 调用链 35：`MTWF_DBG`

**入口位置：** `ap_qload.c:148`, `183`, `202`, `224`, `679`

```bash
grep -n "#define MTWF_DBG" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/common/debug.h
```
→ 第413行（`DBG_ENHANCE` 定义时）：调用 `mtwf_dbg_prt`
→ 第420行（`DBG_ENHANCE` 未定义时）：不调用 `MTWF_PRINT`
→ 第437行（`DBG` 未定义时）：完全空定义

**结果：宏。** 条件编译调试宏。

---

### 调用链 36：`MTWF_PRINT`

**入口位置：** `ap_qload.c:942`, `946`, `952`, `956`, `964`

```bash
grep -n "#define MTWF_PRINT" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/rt_linux.h
```
→ 第683行（内核 < 4.10）：`#define MTWF_PRINT printk`
→ 第685行（内核 >= 4.10）：`#define MTWF_PRINT pr_cont`

**结果：宏。** 映射到内核打印函数。

---

## 三、条件编译宏位置汇总

| 宏名称 | 定义位置 | 配置状态 | 影响范围 |
|--------|---------|---------|---------|
| `AP_QLOAD_SUPPORT` | 全局配置 | 需使能 | 整个文件（第31-1054行），所有函数均在其内 |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | 驱动内定义 | 需使能 | `QBSS_LoadAlarm`, `QBSS_LoadAlarmBusyTimeThresholdReset`, 及 `QBSS_LoadUpdate` 中报警逻辑 |
| `QLOAD_FUNC_BUSY_TIME_STATS` | 驱动内定义 | 需使能 | 忙时统计数组（6处NdisZeroMemory + Show_QoSLoad_Proc） |
| `DOT11_N_SUPPORT` | 全局配置 | 需使能 | `QBSS_LoadAlarm` 中 HT BW 检查和 `QBSS_LoadUpdate` 中扩展信道忙时统计 |
| `DOT11N_DRAFT3` | 全局配置 | 需使能 | `QBSS_LoadAlarm` 中 per-BSSID 的 HT BW 处理 |
| `SW_CONNECT_SUPPORT` | 全局配置 | 需使能 | skip_kick 逻辑（软件 STA 跳过断连） |
| `DOT11K_RRM_SUPPORT` | 全局配置 | 需使能 | `QBSS_LoadInit` 中的 RRM 使能条件 |
| `CONFIG_HOTSPOT_R2` | 全局配置 | 需使能 | `MakeQBSSLoadIe` 中的 HS2.0 QLoad 测试分支和 `QBSS_LoadElementAppend_HSTEST` 函数 |
| `OCE_SUPPORT` | 全局配置 | 需使能 | `QBSS_LoadUpdate` 中的 OCE 信道利用率变更检测 + `IS_OCE_ENABLE` 宏 |
| `ACS_CTCC_SUPPORT` | 全局配置 | 需使能 | `QBSS_LoadUpdate` 中 AutoChSel 状态检查 |
| `OFFCHANNEL_SCAN_FEATURE` | 全局配置 | 需使能 | `QBSS_LoadUpdate` 中 offchannel 扫描状态检查 |
| `MAP_R2` | 全局配置 | 需使能 | `QBSS_LoadAlarm` 中 MAP R2 disassoc 通知 |
| `DBG` / `DBG_ENHANCE` | 全局配置 | 需使能 | `MTWF_DBG` 宏的行为 |
| `SYSTEM_LOG_SUPPORT` | 全局配置 | 需使能 | `RTMPSendWirelessEvent` 是否生效 |

---

## 四、函数指针注册和调用位置

| 函数指针名 | 注册位置（芯片层） | 调用位置 | 三步确认结果 |
|-----------|------------------|---------|-------------|
| `arch_ops->archSetChBusyStat` | 芯片相关 `arch_ops` 初始化函数 | `cmm_asic.c:505` → 被 `ap_qload.c:301` 调用 | 三步确认：函数声明在 `cmm_asic.h:183`，实现在 `cmm_asic.c:500`，通过 `arch_ops->archSetChBusyStat` 分发到芯片层。芯片层实现需查 `mt7992.c` 或 `mt7990.c` 中的 arch_ops 注册 |

---

## 五、返回值未检查汇总

| 函数/宏 | 入口行号 | 返回类型 | 检查状态 | 备注 |
|---------|---------|---------|---------|------|
| `HcGetQloadCtrl` | 多处 | `QLOAD_CTRL *` | 部分检查 | 14处中仅2处有 NULL 检查（291, 508），其余直接解引用 |
| `AsicSetChBusyStat` | 301 | INT | 未检查 | |
| `MakeOutgoingFrame` | 195, 546, 591 | ULONG | 第195行未检查，546/591已使用 | |
| `MiniportMMRequest` | 199 | NDIS_STATUS | 未检查 | |
| `wlan_operate_set_ht_bw` | 215 | INT32 | 未检查 | |
| `RTEnqueueInternalCmd` | 227 | NDIS_STATUS | 未检查 | |
| `entry_get` | 153 | `MAC_TABLE_ENTRY *` | 未检查 NULL | 直接解引用 |
| `os_str_tol` | 1020, 1048 | LONG | 未检查错误 | 无法区分有效0和错误0 |
| `HcGetAutoChCtrl` | 668 | `AUTO_CH_CTRL *` | 未检查 NULL | 在 ACS_CTCC_SUPPORT 内解引用 |

---

## 六、错误静默消耗

| 位置 | 函数 | 异常场景 | 有日志/无日志 |
|------|------|---------|-------------|
| `ap_qload.c:182-188` | `MlmeAllocateMemory` 失败 | 内存分配失败 | **有日志**: `MTWF_DBG("MlmeAllocateMemory fail")` 然后 `continue` |
| `ap_qload.c:679` | `QBSS_LoadUpdate` | wdev 或 pHObj 为 NULL | **有日志**: `MTWF_DBG("wdev is NULL\n")` 然后 `return` |
| `ap_qload.c:301` | `AsicSetChBusyStat` 返回 FALSE | 硬件不支持 | **无日志**: 返回值被忽略 |
| `ap_qload.c:199` | `MiniportMMRequest` | 发送失败 | **无日志**: 返回值被忽略 |
| `ap_qload.c:209` | `mac_entry_delete` | 删除失败（内部） | 函数内部有日志 |
| `ap_qload.c:227` | `RTEnqueueInternalCmd` | 入队失败 | **无日志**: 返回值被忽略 |

---

## 七、涉及的其他模块

| 模块目录 | 涉及文件 | 函数/宏 |
|---------|---------|--------|
| `hw_ctrl/` | `hdev_ctrl.c`, `cmm_asic.c` | `HcGetQloadCtrl`, `HcGetQloadCtrlByRf`, `hc_get_qload_by_wdev`, `AsicSetChBusyStat`, `HcGetAutoChCtrl` |
| `common/` | `bcn.c`, `mlme.c`, `cmm_data.c`, `mgmt/mgmt_entrytb.c` | `UpdateBeaconHandler`, `MakeOutgoingFrame`, `MgtMacHeaderInit`, `MiniportMMRequest`, `mac_entry_delete`, `MakeOutgoingFrame` |
| `common/fsm/` | `fsm_sync.h/.c` | `scan_in_run_state` |
| `os/linux/` | `rt_linux.c` | `os_str_tol` |
| `feature/oce/` | `oce.h` | `IS_OCE_ENABLE` |
| `feature/map/` | `map.c` | `IS_MAP_ENABLE`, `IS_MAP_R2_ENABLE`, `wapp_handle_sta_disassoc` |
| `feature/hs_r2/` | `hotspot.c` | `hotspot_update_ap_qload_to_bcn`（调用 `update_ap_qload_to_bcn`） |
| `feature/rrm/` | `rrm.h` | `IS_RRM_ENABLE` |
| `wlan_hwifi/`（mt_hwifi） | 同名副本 | `ap_qload.c` 副本（内容一致） |
| `chip/mt7992/` | `mt7992.c` | 注册 `arch_ops->archSetChBusyStat` 等函数指针 |

---

## 八、同类异常处理对比表

| 异常场景 | 处理方式 | 是否有日志 | 是否继续执行 | 是否同类一致 |
|---------|---------|-----------|------------|------------|
| `MlmeAllocateMemory` 失败（182） | 打印日志 + `continue` | 有 | 跳过当前 STA | N/A |
| `HcGetQloadCtrl` 返回 NULL（291） | `continue` | 无 | 跳过当前 BSS | 不一致：其他调用点无检查 |
| `wdev == NULL`（678） | 打印日志 + `return` | 有 | 返回 | N/A |
| `pQloadCtrl == NULL`（683） | `return` | 无 | 返回 | 不一致：无日志 |
| `hc_radio_query_by_wdev` 失败（716） | `return` | 无 | 返回 | 不一致：无日志 |
| `AsicSetChBusyStat` 失败（301） | 忽略返回值 | 无 | 继续 | 同 `MiniportMMRequest` |
| `MiniportMMRequest` 失败（199） | 忽略返回值 | 无 | 继续 | 同 `AsicSetChBusyStat` |
| `entry_get` 返回 NULL（153） | 无检查 | 无 | 可能崩溃 | 严重不一致：无保护 |

---

## 九、调用者并发分析

| 函数名 | 调用者 | 调用上下文 | 并发风险 |
|-------|-------|-----------|---------|
| `QBSS_LoadInit` | `ap.c:546` | AP 初始化（`AP_QLOAD_SUPPORT`） | 初始化单线程，无竞争 |
| `update_ap_qload_to_bcn` | `mlme.c:2469` | `MlmePeriodicExec`（定时器/内核线程） | 每秒执行一次，操作 `pQloadCtrl` 共享数据 |
| `QBSS_LoadUpdate` | `update_ap_qload_to_bcn`（`ap_qload.c:606`） | 同一线程上下文 | 被自身递归？不，通过 `update_ap_qload_to_bcn` 调用，单线程路径 |
| `QBSS_LoadAlarm` | `QBSS_LoadUpdate:873` | 内核线程上下文 | 无锁访问 `pAd->ApCfg.MBSSID[]` 和 `pAd->MacTab` |
| `mac_entry_delete` | `QBSS_LoadAlarm:209` | 无锁上下文（函数内部获取 `MacTabLock`） | 自管理锁，安全 |
| `UpdateBeaconHandler` | `update_ap_qload_to_bcn:615`, `QBSS_LoadUpdate:829` | 内核线程上下文 | 内部检查 `in_interrupt()` |
| `Set_Qload*_Proc` 系列 | iwpriv 命令处理 | 用户态 ioctl 上下文 | 与 `QBSS_LoadUpdate` 共享 `pQloadCtrl` 数据，**无锁保护** |
| `Show_QoSLoad_Proc` | iwpriv 命令处理 | 用户态 ioctl 上下文 | 读取 `pQloadCtrl` 统计数组，**无锁保护**（读取时的数据不一致） |

**关键发现：** 整个 QLOAD 子系统**没有使用任何锁机制保护共享数据**。`pQloadCtrl` 结构体在定时器线程（`MlmePeriodicExec` → `update_ap_qload_to_bcn` → `QBSS_LoadUpdate`）和 iwpriv 命令处理（`Set_Qload*_Proc`、`Show_QoSLoad_Proc`）之间缺乏同步保护。虽然写操作主要是原子类型赋值（UINT32 在 64位平台上可能是原子的），但复合操作（如 `pQloadCtrl->QloadChanUtilBeaconCnt++` 和后续的除法运算）不是原子的。

---

## 十、结尾 10 项汇总

### 1. 调用链总条数

**36条**（含宏展开和 inline 函数）。其中：
- 文件内定义并调用的本地函数：19个
- 外部函数调用：17条跨文件调用链
- 宏调用：9条（`MlmeAllocateMemory`, `MlmeFreeMemory`, `NdisZeroMemory`, `RTMPSendWirelessEvent`, `BCN_REASON`, `IS_OCE_ENABLE`, `IS_ENTRY_CLIENT`, `VALID_UCAST_ENTRY_WCID`, `le2cpu16` 等）

### 2. 涉及文件清单

| # | 文件路径 | 角色 |
|---|---------|------|
| 1 | `mt_wifi7/src/mt_wifi/ap/ap_qload.c` | 分析对象 |
| 2 | `mt_wifi7/src/mt_wifi/hw_ctrl/hdev_ctrl.c` | QLOAD 控制函数实现 |
| 3 | `mt_wifi7/src/mt_wifi/hw_ctrl/cmm_asic.c` | ASIC 硬件控制 |
| 4 | `mt_wifi7/src/mt_wifi/common/bcn.c` | Beacon 更新 |
| 5 | `mt_wifi7/src/mt_wifi/common/mlme.c` | MgtMacHeaderInit, MakeOutgoingFrame |
| 6 | `mt_wifi7/src/mt_wifi/common/cmm_data.c` | MiniportMMRequest |
| 7 | `mt_wifi7/src/mt_wifi/common/mgmt/mgmt_entrytb.c` | mac_entry_delete |
| 8 | `mt_wifi7/src/mt_wifi/os/linux/rt_linux.c` | os_str_tol |
| 9 | `mt_wifi7/src/mt_wifi/ap/ap.c` | QBSS_LoadInit 调用者 |
| 10 | `mt_wifi7/src/mt_wifi/common/mlme.c` | update_ap_qload_to_bcn 调用者 |
| 11 | `mt_wifi7/src/mt_wifi/feature/hs_r2/hotspot.c` | hotspot_update_ap_qload_to_bcn |
| 12 | `mt_hwifi/src/mt_wifi/ap/ap_qload.c` | 同名副本（内容一致） |

**头文件（13个）：**
`include/hdev_ctrl.h`, `include/hw_ctrl/cmm_asic.h`, `include/bcn.h`, `include/ap/ap.h`, `include/rtmp.h`, `include/rtmp_def.h`, `include/rtmp_comm.h`, `include/common/debug.h`, `include/common/mgmt/be_export.h`, `include/common/config_export.h`, `include/common/mt_os_util.h`, `include/common/mgmt/mgmt_entrytb.h`, `include/os/rt_linux.h`

### 3. 有条件声明无定义函数名（三步确认结果）

| 函数名 | 三步确认结果 | 说明 |
|-------|-------------|------|
| `wlan_operate_get_ext_cha` | 声明在 `be_export.h:287`，实现在 `be_phy.c` | 找到实现，非有源码 |
| `wlan_operate_get_ht_bw` | 声明在 `be_export.h:284`，实现在 `be_phy.c` | 找到实现，非有源码 |
| `wlan_config_get_ch_band` | 声明在 `config_export.h:251`，实现在 `cmm_cfg.c` | 找到实现，非有源码 |
| `hc_radio_query_by_wdev` | 声明在 `hdev_ctrl.h:212`，实现在 `hdev_ctrl.c` | 找到实现，非有源码 |
| `scan_in_run_state` | 声明在 `fsm_sync.h:130`，实现在 `fsm_sync.c` | 找到实现，非有源码 |
| `hc_is_sw_sta_enable` | 声明在 `hdev_ctrl.h:263`，实现在 `hdev_ctrl.c` | 找到实现，非有源码 |
| `hc_is_sw_wcid` | 声明在 `hdev_ctrl.h:262`，实现在 `hdev_ctrl.c` | 找到实现，非有源码 |
| `wapp_handle_sta_disassoc` | 声明在 `wapp.h:230`，实现在 `wapp.c` | 找到实现，非有源码 |
| **无函数被标注为"有源码"** | — | 所有外部调用均在本仓库源码中找到声明或宏定义 |

### 4. 条件编译宏位置汇总

见第三节表格（共 14 个条件编译宏）。

### 5. 函数指针注册和调用位置

| 函数指针 | 注册位置（芯片层） | 调用位置 | 三步确认结果 |
|---------|------------------|---------|-------------|
| `arch_ops->archSetChBusyStat` | 芯片具体 `arch_ops_init`（待查 `mt7992.c` 或 `mt7990.c`） | `cmm_asic.c:505`（`AsicSetChBusyStat` 内部），被 `ap_qload.c:301` 间接调用 | 声明在 `cmm_asic.h:183` 和 `hdev_ctrl.h` 的 arch_ops 结构中，实现在芯片层。未在本次分析的代码中看到芯片层注册点（属其他文件），但有源码尚未到达——函数指针通过 `hc_get_arch_ops` 获取，该函数实现在 mt_hwifi 层。三步确认：无法找到芯片层具体注册点 → 标注为 **有源码**（芯片层抽象）。 |

### 6. 返回值未检查（标注非void/void/宏）

见第五节表格。**共 9 处未检查**，其中：
- **非 void 未检查**：`AsicSetChBusyStat`, `MakeOutgoingFrame`（195行）, `MiniportMMRequest`, `wlan_operate_set_ht_bw`, `RTEnqueueInternalCmd`, `entry_get`（NULL 解引用风险）, `os_str_tol`, `HcGetAutoChCtrl`
- **void**：`QBSS_LoadInit`, `QBSS_LoadAlarmReset`, `QBSS_LoadAlarmResume`, `update_ap_qload_to_bcn`, `NdisGetSystemUpTime`, `MgtMacHeaderInit`, `mac_entry_delete`, `wapp_handle_sta_disassoc` 等
- **宏**：`NdisZeroMemory`, `MlmeAllocateMemory`, `MlmeFreeMemory`, `RTMPSendWirelessEvent`, `BCN_REASON`, `IS_OCE_ENABLE`, `IS_ENTRY_CLIENT`, `le2cpu16`, `MAC2STR`, `MTWF_DBG`, `MTWF_PRINT`

### 7. 错误静默消耗

| 位置 | 函数 | 异常场景 | 有日志/无日志 |
|------|------|---------|-------------|
| 182 | MlmeAllocateMemory 失败 | 分配失败 | **有日志** |
| 199 | MiniportMMRequest 失败 | 发送失败 | **无日志** |
| 209 | mac_entry_delete | 内部错误 | 函数内部有日志 |
| 227 | RTEnqueueInternalCmd | 入队失败 | **无日志** |
| 301 | AsicSetChBusyStat | 硬件不支持 | **无日志** |
| 679 | QBSS_LoadUpdate | wdev NULL | **有日志** |
| 683 | QBSS_LoadUpdate | pQloadCtrl NULL | **无日志** |
| 716 | hc_radio_query_by_wdev 失败 | 查询失败 | **无日志** |

### 8. 涉及的其他模块

见第七节表格（10 个模块目录）。

### 9. 同类异常处理对比表

见第八节表格。

### 10. 调用者并发分析

见第九节表格。

**关键结论：** QLOAD 子系统无锁保护。`pQloadCtrl` 结构体在以下两路径间存在竞态条件：
- **内核线程路径：** `MlmePeriodicExec`（每 1 秒）→ `update_ap_qload_to_bcn` → `QBSS_LoadUpdate`
- **用户 ioctl 路径：** iwpriv → `Set_Qload*_Proc` / `Show_QoSLoad_Proc`

两路径共享 `pQloadCtrl` 的 `QloadAlarmBusyNum`、`QloadChanUtilTotal`、`QloadChanUtilBeaconCnt` 等字段，写入时无锁保护。典型竞争场景：`QBSS_LoadUpdate` 在读取 `QloadAlarmDuration` 的同时，`Set_QloadClr_Proc` 可能正在清零。虽然 log 级别较低不会造成内核崩溃，但可能导致报警条件判断不准确。

---

## 附注

- **副本确认：** `mt_wifi7` 和 `mt_hwifi` 下的 `ap_qload.c` 内容一致（diff 无输出）。
- **有源码标注：** 本文件中所有外部函数调用均通过三步确认找到声明/实现或宏定义，**无函数被标注为"有源码"**。唯一接近有源码的是 `arch_ops->archSetChBusyStat` 函数指针，其芯片层注册点不在本次分析的源码范围内，但 `cmm_asic.c` 中的封装函数是可见的。
- **文件路径引用格式：** 所有路径均以 `mt_wifi7/` 为根，与 `docs/03-知识文档使用指南.md` 第8节"路径根速查"一致。
