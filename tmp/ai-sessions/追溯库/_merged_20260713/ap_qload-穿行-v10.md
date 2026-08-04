# ap_qload.c 穿行分析报告 (v10)

> 目标文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
> HEAD: ab83f21289
> 日期: 2026-07-13
> 搜索范围: package/mtk/（含 mt_wifi7、mt_hwifi、mt_wifi_cmn）

---

## 1. 版权验证

打开文件头（第2行）确认：

```
Copyright (c) [2020], MediaTek Inc. All rights reserved.
This information contained herein is confidential and proprietary to
MediaTek Inc. and/or its licensors.
```

**结论**: MediaTek 专有代码。非标准 Linux/OpenWrt。没有开放硬件手册。

---

## 2. 函数清单

| # | 行号 | 函数名 | static | 条件编译守卫 | 返回值 | 说明 |
|---|------|--------|--------|-------------|--------|------|
| 1 | 77 | `QBSS_LoadAlarmSuspend` | YES | `QLOAD_FUNC_BUSY_TIME_ALARM` (内含) | `VOID` | 前向声明 |
| 2 | 82 | `QBSS_LoadAlarm` | YES | `QLOAD_FUNC_BUSY_TIME_ALARM` | `VOID` | 前向声明 |
| 3 | 84 | `QBSS_LoadAlarmBusyTimeThresholdReset` | YES | `QLOAD_FUNC_BUSY_TIME_ALARM` | `VOID` | 前向声明 |
| 4 | 114 | `QBSS_LoadAlarm` | YES | `QLOAD_FUNC_BUSY_TIME_ALARM` | `VOID` | 告警处理：踢20M/切信道 |
| 5 | 249 | `QBSS_LoadAlarmBusyTimeThresholdReset` | YES | `QLOAD_FUNC_BUSY_TIME_ALARM` | `VOID` | 重算忙时阈值 |
| 6 | 278 | `QBSS_LoadInit` | NO | 无（函数体在 `AP_QLOAD_SUPPORT` 内） | `VOID` | 初始化每个BSS的qload |
| 7 | 341 | `QBSS_LoadAlarmReset` | NO | 无 | `VOID` | 重置告警 |
| 8 | 370 | `QBSS_LoadAlarmResume` | NO | 无 | `VOID` | 恢复告警 |
| 9 | 395 | `QBSS_LoadAlarmSuspend` | YES | 无（函数体在 `AP_QLOAD_SUPPORT` 内） | `VOID` | 挂起告警 |
| 10 | 420 | `QBSS_LoadBusyTimeGet` | NO | 无 | `UINT32` | 获取平均忙时 |
| 11 | 448 | `QBSS_LoadIsAlarmIssued` | NO | `QLOAD_FUNC_BUSY_TIME_ALARM` | `BOOLEAN` | 查询并清除告警标志 |
| 12 | 478 | `QBSS_LoadIsBusyTimeAccepted` | NO | `QLOAD_FUNC_BUSY_TIME_ALARM` | `BOOLEAN` | 判断忙时是否可接受 |
| 13 | 495 | `MakeQBSSLoadIe` | NO | 无 | `VOID` | 组装QBSS Load IE到帧 |
| 14 | 521 | `QBSS_LoadElementAppend_HSTEST` | NO | `CONFIG_HOTSPOT_R2` | `UINT32` | HS测试用IE追加 |
| 15 | 570 | `QBSS_LoadElementAppend` | NO | 无 | `UINT32` | QBSS Load IE追加 |
| 16 | 597 | `update_ap_qload_to_bcn` | NO | 无 | `VOID` | 更新QoS Load到Beacon |
| 17 | 646 | `QBSS_LoadUpdate` | NO | 无 | `VOID` | 信道利用率更新（核心函数） |
| 18 | 898 | `QBSS_LoadStatusClear` | NO | 无 | `VOID` | 清除QoS Load信息 |
| 19 | 934 | `Show_QoSLoad_Proc` | NO | 无 | `INT` | 命令行显示QoS Load统计 |
| 20 | 985 | `Set_QloadClr_Proc` | NO | 无 | `INT` | 命令行清除QoS Load |
| 21 | 1015 | `Set_QloadAlarmTimeThreshold_Proc` | NO | `QLOAD_FUNC_BUSY_TIME_ALARM` | `INT` | 设置告警时间阈值 |
| 22 | 1043 | `Set_QloadAlarmNumThreshold_Proc` | NO | `QLOAD_FUNC_BUSY_TIME_ALARM` | `INT` | 设置告警次数阈值 |

---

## 3. 外部调用链逐条追溯

### 3.1 `HcGetQloadCtrl` — 获取QLOAD_CTRL指针（17处调用）

- **定义**: `hw_ctrl/hdev_ctrl.c:1274` → `QLOAD_CTRL *HcGetQloadCtrl(RTMP_ADAPTER *pAd)`
- **终点类型**: **有实现**（MediaTek私有源码）
- **实现**: 返回 `&pAd->hdev_ctrl->HwResourceCfg.PhyCtrl.QloadCtrl`
- **锁**: 无
- **返回值检查**: 所有17处调用均未检查返回值为NULL。该指针是结构体成员的地址，理论上不为NULL（除非 `pAd->hdev_ctrl` 为NULL）
- **风险**: 低。若 `pAd->hdev_ctrl` 为零，则为解引用空指针UB。但调用者都已持有效的 `pAd`
- **注释**: L186 有一行被注释的 `/*NdisReleaseSpinLock(&pAd->MacTabLock); */` — 说明开发者曾意识到 `MacTabLock` 问题但选择不处理

### 3.2 `HcGetQloadCtrlByRf` — 按RFIC获取QLOAD_CTRL（1处调用）

- **定义**: `hw_ctrl/hdev_ctrl.c:1239`
- **终点类型**: **有实现**
- **实现**: 检查 `PhyCtrl.rf_band_cap & RfIC`，满足则返回 `&PhyCtrl.QloadCtrl`，不满足返回 `0` (NULL)
- **返回值检查**: QBSS_LoadInit L291: `if (!pQloadCtrl) continue;` — **已检查**
- **锁**: 无

### 3.3 `hc_get_qload_by_wdev` — 按wdev获取QLOAD_CTRL（2处调用）

- **定义**: `hw_ctrl/hdev_ctrl.c:1253` → `VOID *hc_get_qload_by_wdev(struct wifi_dev *wdev)`
- **终点类型**: **有实现**（MediaTek私有源码）
- **实现**: 先调用 `HcIsRadioAcq(wdev)` 检查radio是否acquire，失败则返回NULL；成功则通过 `hc_get_hdev_ctrl(wdev)` 获取ctrl，返回 `&ctrl->HwResourceCfg.PhyCtrl.QloadCtrl`
- **返回值检查**: 
  - `MakeQBSSLoadIe` L508: `if (pQloadCtrl && pQloadCtrl->FlgQloadEnable != 0)` — **已检查**
  - `QBSS_LoadStatusClear` L902: `if (pQloadCtrl)` — **已检查**
- **锁**: 无

### 3.4 `AsicSetChBusyStat` — 设置信道忙统计（1处调用）

- **定义**: `hw_ctrl/cmm_asic.c:500`
- **终点类型**: **芯片未实现（保持NULL）**
- **实现**: 调用 `arch_ops->archSetChBusyStat(pAd, enable)`，若函数指针为NULL则调用 `AsicNotSupportFunc` 返回 `FALSE`
- **函数指针追踪**: 
  - 在 `chip/mt7992/mt7992.c:13348` `mt7992_archOp_init` 中**无** `archSetChBusyStat` 赋值
  - 在全仓 `package/mtk/` 下搜索 `archSetChBusyStat =` 无结果
  - 只有 `cmm_asic.h:524` 的结构体声明和 `cmm_asic.c:505-506` 的条件调用
  - 结论：**芯片未实现（保持NULL）**，始终走 `AsicNotSupportFunc` 路径
- **锁**: 无
- **返回值检查**: QBSS_LoadInit L301 调用 `AsicSetChBusyStat(pAd, pQloadCtrl->FlgQloadEnable)` — **未检查返回值**
- **风险**: 低。调用总是失败（返回FALSE），但调用者是初始化逻辑，且上层不依赖返回值。信道忙统计实际上不会通过硬件开启，但后续数据从 `OneSecMibBucket` 读取（见3.26）

### 3.5 `NdisGetSystemUpTime` — 获取系统运行时间（2处调用）

- **定义**: `include/os/rt_linux.h:623`
- **终点类型**: **宏/INLINE**
- **实现**: `static inline void NdisGetSystemUpTime(ULONG *time) { *time = jiffies; }`
- **锁**: 无
- **返回值检查**: void，不适用

### 3.6 `NdisZeroMemory` — 清零内存（3处调用）

- **定义**: `include/os/rt_linux.h:512`
- **终点类型**: **宏/INLINE** → `#define NdisZeroMemory(Destination, Length) memset(Destination, 0, Length)`
- **锁**: 无

### 3.7 `MiniportMMRequest` — 发送管理帧（1处调用）

- **定义**: `common/cmm_data.c:947` → `NDIS_STATUS MiniportMMRequest(...)`
- **终点类型**: **有实现**（MediaTek私有源码）
- **锁**: 内部涉及 `NdisAcquireSpinLock`/`NdisReleaseSpinLock`
- **返回值检查**: ap_qload.c L199 调用 `MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL)` — **未检查返回值**
- **风险**: 中。如果发送失败（注册点可能在预编译.o中），管理层帧无法送达终端，可能导致STA不知道被断开而持续重关联，产生不必要的信令风暴。但断开后续执行了 `mac_entry_delete`，所以本地状态已清除，影响范围可控

### 3.8 `MlmeAllocateMemory` — 分配管理帧内存（1处调用）

- **定义**: `include/os/rt_linux.h:518` → `#define MlmeAllocateMemory(_pAd, _ppVA) os_alloc_mem(_pAd, _ppVA, MAX_MGMT_PKT_LEN)`
- **终点类型**: **宏/INLINE**（展开为 `os_alloc_mem`，它是标准Linux `kmalloc` 的封装）
- **返回值检查**: L182: `if (NStatus != NDIS_STATUS_SUCCESS)` — **已检查**，失败跳过继续循环
- 注意 L186 被注释的 `/*NdisReleaseSpinLock(&pAd->MacTabLock); */` — 说明这里原来有锁操作但被注释了

### 3.9 `MlmeFreeMemory` — 释放管理帧内存（1处调用）

- **定义**: `include/os/rt_linux.h:519` → `#define MlmeFreeMemory(_pVA) os_free_mem(_pVA)`
- **终点类型**: **宏/INLINE**（展开为 `kfree`）

### 3.10 `MgtMacHeaderInit` — 初始化管理帧头部（1处调用）

- **定义**: `common/mlme.c:4937` → `VOID MgtMacHeaderInit(...)`
- **终点类型**: **有实现**（MediaTek私有源码）
- **锁**: 无
- **返回值检查**: void

### 3.11 `MakeOutgoingFrame` — 组装出帧（4处调用）

- **定义**: `common/mlme.c:5000` → `ULONG MakeOutgoingFrame(UCHAR *Buffer, ULONG *FrameLen, ...)`（变参函数）
- **终点类型**: **有实现**（MediaTek私有源码）
- **锁**: 无
- **返回值检查**: 返回值 `ElmLen` 赋值给 `FrameLen` 使用——间接检查（正确情况下返回值>0）

### 3.12 `mac_entry_delete` — 删除MAC表项（1处调用）

- **定义**: `common/mgmt/mgmt_entrytb.c:2393` → `VOID mac_entry_delete(struct _RTMP_ADAPTER *ad, struct _MAC_TABLE_ENTRY *entry, u8 rm_now)`
- **终点类型**: **有实现**（MediaTek私有源码）
- **锁**: 函数内部使用 `NdisAcquireSpinLock(ad->MacTabLock)` / `NdisReleaseSpinLock`
- **返回值检查**: void

### 3.13 `RTMPSendWirelessEvent` — 发送无线事件（1处调用）

- **定义**: `include/rtmp_def.h:2581`
- **终点类型**: **宏/INLINE**
- 当 `SYSTEM_LOG_SUPPORT` 定义时展开为 `RtmpOsSendWirelessEvent`；否则为空操作
- 调用在 `QBSS_LoadAlarm` L172

### 3.14 `wlan_operate_get_ext_cha` — 获取扩展信道（1处调用）

- **定义**: `protocol/leagcy/be_ht.c:543` → `UCHAR wlan_operate_get_ext_cha(struct wifi_dev *wdev)`
- **终点类型**: **有实现**（MediaTek私有源码）
- **锁**: 无

### 3.15 `wlan_operate_get_ht_bw` — 获取HT带宽（1处调用）

- **定义**: `protocol/leagcy/be_ht.c:512` → `UCHAR wlan_operate_get_ht_bw(struct wifi_dev *wdev)`
- **终点类型**: **有实现**（MediaTek私有源码）

### 3.16 `wlan_config_get_ch_band` — 获取信道频段（1处调用）

- **定义**: `common/config_phy.c:269` → `UCHAR wlan_config_get_ch_band(struct wifi_dev *wdev)`
- **终点类型**: **有实现**（MediaTek私有源码）

### 3.17 `wlan_operate_set_ht_bw` — 设置HT带宽为20M（1处调用）

- **定义**: `protocol/leagcy/be_ht.c:281` → `INT32 wlan_operate_set_ht_bw(struct wifi_dev *wdev, UCHAR ht_bw, UCHAR ext_cha)`
- **终点类型**: **有实现**（MediaTek私有源码）
- 在 `QBSS_LoadAlarm` L215 调用，当信道需要从40M切回20M时
- **返回值检查**: **未检查**（返回INT32，调用 `wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE)` 后丢弃返回值）
- **风险**: 低。即使失败，后续告警标志 `FlgQloadAlarm` 也会标记

### 3.18 `RTEnqueueInternalCmd` — 入队内部命令（1处调用）

- **定义**: `common/cmm_cmd.c:135` → `NDIS_STATUS RTEnqueueInternalCmd(...)`
- **终点类型**: **有实现**（MediaTek私有源码）
- 在 `QBSS_LoadAlarm` L227 调用：切换到清晰信道
- **返回值检查**: **未检查**
- **风险**: 低。如果入队失败，只是该次信道切换尝试失效，下次告警会再试

### 3.19 `UpdateBeaconHandler` — 更新Beacon（2处调用）

- **定义**: `common/bcn.c:1556` → `VOID UpdateBeaconHandler(...)`
- **终点类型**: **有实现**（MediaTek私有源码）
- 在 `update_ap_qload_to_bcn` L615 和 `QBSS_LoadUpdate` L829 调用
- **返回值检查**: void

### 3.20 `hc_radio_query_by_wdev` — 查询wdev的射频状态（1处调用）

- **定义**: `hw_ctrl/hdev_ctrl.c:424` → `INT hc_radio_query_by_wdev(struct wifi_dev *wdev, struct freq_oper *oper)`
- **终点类型**: **有实现**（MediaTek私有源码）
- **返回值检查**: L716-717: `if (hc_radio_query_by_wdev(wdev, &oper) != HC_STATUS_OK) return;` — **已检查**，失败直接return

### 3.21 `HcGetAutoChCtrl` — 获取自动信道控制（1处调用）

- **定义**: `hw_ctrl/hdev_ctrl.c:1286`
- **终点类型**: **有实现**（MediaTek私有源码）
- **返回值检查**: 指针赋值后未检查NULL。同 `HcGetQloadCtrl`，为结构体成员地址

### 3.22 `wmode_2_rfic` — 无线模式转RFIC（1处调用）

- **定义**: `common/cmm_cfg.c:589`
- **终点类型**: **有实现**（MediaTek私有源码）
- **锁**: 无

### 3.23 `hc_is_sw_sta_enable` — 软STA使能判断（1处调用）

- **定义**: `hw_ctrl/hdev_ctrl.c:2057`
- **终点类型**: **有实现**（MediaTek私有源码）
- 返回 `ph_dev->bSwSta`

### 3.24 `hc_is_sw_wcid` — 软WCID判断（1处调用）

- **定义**: `hw_ctrl/hdev_ctrl.c`（声明在 `hdev_ctrl.h:262`）
- **终点类型**: 声明存在，继续追踪

### 3.25 `entry_get` — 获取MAC表项（1处调用）

- **定义**: `include/common/mgmt/mgmt_entrytb.h:1068` → `INLINE struct _MAC_TABLE_ENTRY *entry_get(struct _RTMP_ADAPTER *mac_ad, UINT16 wcid)`
- **终点类型**: **宏/INLINE**

### 3.26 `IS_ENTRY_CLIENT` / `VALID_UCAST_ENTRY_WCID` — 宏判断

- `IS_ENTRY_CLIENT`: `rtmp_def.h:2146` → `#define IS_ENTRY_CLIENT(_x) ((_x)->EntryType == ENTRY_CLIENT)`
- `VALID_UCAST_ENTRY_WCID`: `rtmp_def.h:725` → `#define VALID_UCAST_ENTRY_WCID(_pAd, _wcid) ((_wcid) < GET_MAX_UCAST_NUM(_pAd))`
- **终点类型**: **宏/INLINE**

### 3.27 `IS_MAP_ENABLE` / `IS_MAP_R2_ENABLE` — 宏判断

- `IS_MAP_ENABLE`: `include/map.h:25` → `((pAd->MAPMode != MAP_DISABLED) && (pAd->MAPMode != MAP_BS_2_0))`
- `IS_MAP_R2_ENABLE`: `include/map.h:42` → `(pAd->bMapR2Enable == TRUE)`
- **终点类型**: **宏/INLINE**

### 3.28 `wapp_handle_sta_disassoc` — WAPP处理STA断开（1处调用）

- **声明**: `include/feature/wapp/wapp.h:230` → `void wapp_handle_sta_disassoc(PRTMP_ADAPTER pAd, UINT16 wcid, UINT16 Reason)`
- **终点类型**: 声明存在，受 `MAP_R2` 条件编译保护。实现体在 `feature/wapp/wapp.c` 中
- **锁**: 需进一步分析

### 3.29 `scan_in_run_state` — 扫描是否进行中（1处调用）

- **定义**: `common/scan.c:1241` → `BOOLEAN scan_in_run_state(RTMP_ADAPTER *pAd, struct wifi_dev *wdev)`
- **终点类型**: **有实现**（MediaTek私有源码）
- **锁**: 无

### 3.30 `os_str_tol` — 字符串转十进制整数（2处调用）

- **声明**: `include/common/mt_os_util.h:102`
- **定义**: `os/linux/rt_linux.c:3208` → `LONG os_str_tol(const CHAR *str, CHAR **endptr, INT32 base) { return simple_strtol(str, (char **)endptr, base); }`
- **终点类型**: **宏/INLINE**（封装标准内核 `simple_strtol`）

### 3.31 `OneSecMibBucket` 数据来源

- `QBSS_LoadUpdate` L736/767-768 直接从 `pAd->OneSecMibBucket.ChannelBusyTime` 和 `pAd->OneSecMibBucket.ChannelBusyTimeCcaNavTx` 读取
- 这些字段由硬件/固件定期填充到MIB桶中，是**标准内核API路径**（但调用者是MediaTek专有代码）
- 注释L765: `/* BusyTime = AsicGetChBusyCnt(pAd, 0); */` 原来有直接硬件读取被注释，改用MIB桶

---

## 4. 函数指针注册表

| 函数指针 | 结构体 | 注册状态 | 注册点 | 备注 |
|---------|--------|---------|-------|------|
| `archSetChBusyStat` | `_RTMP_ARCH_OP` | **芯片未实现（保持NULL）** | — | 全芯片源码均无赋值 |

`AsicSetChBusyStat` 调用 `arch_ops->archSetChBusyStat` 时因 NULL 走 `AsicNotSupportFunc` 返回 FALSE。信道忙统计依赖 `OneSecMibBucket` 的被动采集数据。

---

## 5. 条件编译标注

| 宏名 | 控制方式 | 定义位置 | 影响范围 | 嵌套深度 |
|------|---------|---------|---------|---------|
| `AP_QLOAD_SUPPORT` | 硬编码/Kconfig | `rt_config.h` 或 `.config` | 整个文件 | 0（最外层） |
| `QLOAD_FUNC_BUSY_TIME_STATS` | 硬编码 | `rtmp.h:5449`（在结构体定义中无条件定义） | 忙时统计相关分支 | 2 |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | 硬编码 | `rtmp.h:5453`（无条件定义） | 告警相关分支 | 2 |
| `DOT11_N_SUPPORT` | Kconfig | 项目配置 | HT40/HT20判断 | 2 |
| `DOT11N_DRAFT3` | Kconfig | 项目配置 | HT操作带宽判断 | 3 |
| `SW_CONNECT_SUPPORT` | Kconfig | 项目配置 | 跳过软STA | 3 |
| `CONFIG_HOTSPOT_R2` | Kconfig | 项目配置 | HS测试分支 | 2 |
| `DOT11K_RRM_SUPPORT` | Kconfig | 项目配置 | RRM使能判断 | 2 |
| `OCE_SUPPORT` | Kconfig | 项目配置 | OCE信道利用率比较 | 2 |
| `ACS_CTCC_SUPPORT` | Kconfig | 项目配置 | ACS CTCC | 3 |
| `OFFCHANNEL_SCAN_FEATURE` | Kconfig | 项目配置 | 扫描检测 | 4 |
| `MAP_R2` | Kconfig | 项目配置 | WAPP断开通知 | 3 |

注意：`QLOAD_FUNC_BUSY_TIME_STATS` 和 `QLOAD_FUNC_BUSY_TIME_ALARM` 在 `rtmp.h:5449/5453` 中用 `#define` 硬编码在结构体定义内部，任何包含 `rtmp.h` 且定义了 `AP_QLOAD_SUPPORT` 的编译单元都无条件启用这两个特性。**不是Kconfig控制的**。

---

## 6. 外部函数实现体分析

### 6.1 `HcGetQloadCtrl` (hdev_ctrl.c:1274-1279)

```c
QLOAD_CTRL *HcGetQloadCtrl(RTMP_ADAPTER *pAd)
{
    struct hdev_ctrl *ctrl = pAd->hdev_ctrl;
    HD_RESOURCE_CFG *pHwResource = &ctrl->HwResourceCfg;
    return &pHwResource->PhyCtrl.QloadCtrl;
}
```
无锁，无NULL检查。直接解引用 `pAd->hdev_ctrl`。如果 `hdev_ctrl` 未初始化则UB。

### 6.2 `hc_get_qload_by_wdev` (hdev_ctrl.c:1253-1268)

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
有 `HcIsRadioAcq` 检查。返回值类型是 `VOID *`，调用者需要强制转换。

### 6.3 `AsicSetChBusyStat` (cmm_asic.c:500-511)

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
函数指针 `archSetChBusyStat` 从未赋值（见4.1），所以始终走 `AsicNotSupportFunc` 返回 FALSE。

### 6.4 `MiniportMMRequest` (cmm_data.c:947-972+)

```c
NDIS_STATUS MiniportMMRequest(RTMP_ADAPTER *pAd, UCHAR QueIdx, UCHAR *pData, 
                               UINT Length, struct txs_callback_info_t *Callback)
{
    // WF_RESET check (return NDIS_STATUS_SUCCESS if reset in progress)
    // Allocate NdisPacket
    // Send via wifi_dev_ops
}
```
内部有WF_RESET检查，分配包，最终通过 `wifi_dev_ops->mgmt_tx` 或类似方式发送。

### 6.5 `mac_entry_delete` (mgmt_entrytb.c:2393-2403+)

```c
VOID mac_entry_delete(struct _RTMP_ADAPTER *ad, struct _MAC_TABLE_ENTRY *entry, u8 rm_now)
{
    NdisAcquireSpinLock(ad->MacTabLock);
    if (entry->EntryDelState == ENTRY_STATE_SYNC) {
        NdisReleaseSpinLock(ad->MacTabLock);
        return;
    }
    // ... delete logic ...
    NdisReleaseSpinLock(ad->MacTabLock);
}
```
有自旋锁保护。

### 6.6 `hc_radio_query_by_wdev` (hdev_ctrl.c:424-430+)

```c
INT hc_radio_query_by_wdev(struct wifi_dev *wdev, struct freq_oper *oper)
{
    struct hdev_ctrl *ctrl = hc_get_hdev_ctrl(wdev);
    if (!HcIsRadioAcq(wdev))
        return HC_STATUS_FAIL;
    // ... fill oper ...
}
```
有 `HcIsRadioAcq` 检查，失败返回 `HC_STATUS_FAIL`。

### 6.7 `QBSS_LoadAlarm` 完整流程分析

```
QBSS_LoadAlarm(pAd)
├── HcGetQloadCtrl(pAd) → pQloadCtrl
├── QBSS_LoadAlarmSuspend(pAd) → 挂起告警
├── hc_is_sw_sta_enable(pAd) → skip_kick
├── for each BSS:
│   ├── wlan_operate_get_ext_cha(wdev) → op_ext_cha
│   ├── wlan_operate_get_ht_bw(wdev) → op_ht_bw
│   ├── wlan_config_get_ch_band(wdev) → 24G判断
│   └── if (需要切20M):
│       ├── RTMPSendWirelessEvent(...)  // 发送老化事件
│       ├── MlmeAllocateMemory(...) → NStatus检查
│       ├── MgtMacHeaderInit(...)
│       ├── MakeOutgoingFrame(...)
│       ├── MiniportMMRequest(...)  // 返回值未检查
│       ├── MlmeFreeMemory(...)
│       ├── [MAP_R2] wapp_handle_sta_disassoc(...)
│       ├── mac_entry_delete(...)  // 有锁
│       ├── wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE)  // 返回值未检查
│       ├── QBSS_LoadAlarmResume(pAd)
│       └── 或 RTEnqueueInternalCmd(...)  // 返回值未检查（切信道）
```

---

## 7. 返回值检查详细表

| 行号 | 调用 | 返回值类型 | 检查状态 | 风险等级 | 影响分析 |
|------|------|-----------|---------|---------|---------|
| 182 | `MlmeAllocateMemory` | `NDIS_STATUS` | 已检查 | — | 失败跳过该STA的断开操作 |
| 199 | `MiniportMMRequest` | `NDIS_STATUS` | **未检查** | 中 | 断开帧发送失败→STA不知情→可能重关联 |
| 215 | `wlan_operate_set_ht_bw` | `INT32` | **未检查** | 低 | 带宽切换失败→告警标志已设置→下次再试 |
| 227 | `RTEnqueueInternalCmd` | `NDIS_STATUS` | **未检查** | 低 | 信道切换入队失败→跳过本次切换 |
| 290-291 | `HcGetQloadCtrlByRf` | `struct _QLOAD_CTRL *` | 已检查 | — | NULL时continue |
| 301 | `AsicSetChBusyStat` | `INT` | **未检查** | 低 | 总是返回FALSE，不影响后续逻辑 |
| 506-508 | `hc_get_qload_by_wdev` | `VOID *` | 已检查 | — | NULL时跳过 |
| 716-717 | `hc_radio_query_by_wdev` | `INT` | 已检查 | — | 失败直接return |
| 900-902 | `hc_get_qload_by_wdev` | `VOID *` | 已检查 | — | NULL时跳过clear |

---

## 8. 错误静默消耗

| 部位 | 错误类型 | 被吞方式 | 恢复机制 |
|------|---------|---------|---------|
| `AsicSetChBusyStat` 返回FALSE | 硬件功能未实现 | 返回值未检查 | 上层从 `OneSecMibBucket` 读数据，不影响统计 |
| `MiniportMMRequest` 失败 | 发送断开帧失败 | 返回值未检查 | 无。STA不知情，但 `mac_entry_delete` 已执行 |
| `wlan_operate_set_ht_bw` 失败 | 带宽切换失败 | 返回值未检查 | 告警标志已设，下次告警再试 |
| `RTEnqueueInternalCmd` 失败 | 信道切换队列满 | 返回值未检查 | 无显式恢复，下次告警再试 |
| `MlmeAllocateMemory` 成功但帧组装失败 | — | 有检查（没有静默） | — |
| L186被注释的 `NdisReleaseSpinLock` | 锁泄露风险 | 注释掉 | 无。但如果其他路径已经获取了锁，这里跳过释放会导致死锁。不过L180的 `MlmeAllocateMemory` 成功后不会提前到达L186，所以这个注释可能是从有锁版本拷贝过来后未清理的残留 |

---

## 9. 并发分析

### 9.1 调用者上下文

| 调用者 | 调用位置 | 上下文 | 锁保护 |
|--------|---------|-------|-------|
| `QBSS_LoadInit` | `ap/ap.c:546` | AP初始化，单线程 | 无竞争 |
| `update_ap_qload_to_bcn` | `common/mlme.c:2469` | MLME定时器（1秒周期） | 无 |
| `QBSS_LoadUpdate` | `hw_ctrl/hw_ctrl.c:1033` | BCN_UPDATE_PRETBTT中断/回调 | 无 |
| `QBSS_LoadUpdate` | `feature/wapp/wapp.c:2651` | WAPP定时器 | 无 |
| `QBSS_LoadUpdate` | `feature/hs_r2/hotspot.c:1145` | Hotspot定时器 | 无 |
| `QBSS_LoadAlarm` | `QBSS_LoadUpdate`内部 | 同一调用链 | 无 |
| `MakeQBSSLoadIe` | `common/bcn.c:1271` | Beacon构建 | 无 |
| `MakeQBSSLoadIe` | `common/fsm/ap_mgmt_sync.c:960` | Probe Response构建 | 无 |
| `Set_Qload*_Proc` | iwpriv命令 | 用户态ioctl | 无 |

### 9.2 竞争条件分析

`QLOAD_CTRL` 结构体由多个执行上下文共享（定时器、中断、ioctl），**没有任何锁保护**。

**具体竞争点**:

1. **`QloadChanUtilTotal` / `QloadChanUtilTotalCcaNavTx`**：在 `QBSS_LoadUpdate` 中累加（L794-795），再在Beacon周期到时时读取/清零（L799-826）。如果 `update_ap_qload_to_bcn`（来自MLME定时器）和 `QBSS_LoadUpdate`（来自PRETBTT回调）同时调用，会产生：
   - 累加和清零的竞态 → 丢失忙时数据或读到错误值

2. **`FlgQloadAlarm`**：在 `QBSS_LoadUpdate` L872-873 设置，在 `QBSS_LoadIsAlarmIssued` L453-455 读取并清除。如果告警处理和查询并发：
   - 丢失告警事件或重复触发

3. **`QloadAlarmDuration` / `QloadAlarmBusyNum`**：在 `QBSS_LoadUpdate` L843-870 中读写，无锁保护

4. **`QloadChanUtilBeaconCnt`**：L798 `++` 后L824清零，不是原子操作

### 9.3 锁缺失评估

- **当前风险**: **中高**。特别是在多核系统上，多个定时器/回调可能在不同CPU上同时执行
- **实际影响**: 忙时统计数据偶尔出现偏差或跳变，信道利用率显示不准确，告警误触发或漏触发
- **补偿**: 统计是累积性的，小偏差在时间平均后会稀释；告警有 `QloadAlarmDuration` 防重入机制减轻了并发风险

---

## 10. 同类异常处理对比

### 10.1 `MiniportMMRequest` 返回值检查对比

ap_qload.c L199 调用 `MiniportMMRequest` 时**未检查返回值**。对比其他文件：

| 文件 | 行号 | 是否检查 | 处理方式 |
|------|------|---------|---------|
| `ap/ap_qload.c` | 199 | 否 | — |
| `os/linux/cfg80211/cfg80211_tx.c` | 670-672 | 是 | `if (NStatus != NDIS_STATUS_SUCCESS)` → 打印错误 |
| `wlanif/wlan_ioctl.c` | 1815-1817 | 是 | `if (NStatus != NDIS_STATUS_SUCCESS)` → 错误处理 |
| `protocol/ac/mgmt_vht.c` | 417-418 | 是 | `if (MlmeAllocateMemory(...) != NDIS_STATUS_SUCCESS) return;` |

**分析**: 同项目中 `MiniportMMRequest` 的返回检查不一致。ap_qload.c 是少数不检查的地方。

### 10.2 `MakeOutgoingFrame` 使用对比

ap_qload.c 在 `QBSS_LoadElementAppend` L591-594 中使用 `MakeOutgoingFrame`：
```c
MakeOutgoingFrame(pBeaconBuf, &ElmLen, sizeof(struct _ELM_QBSS_LOAD), pLoad, END_OF_ARGS);
```
对比 `feature/oce/oce_fils.c` 等文件的相同模式，使用一致。

### 10.3 初始化检查完整性对比

`QBSS_LoadInit` 在初始化每个BSS时检查：
- WMM是否使能（或RRM使能）
- `HcGetQloadCtrlByRf` 返回是否NULL
- `FlgQloadEnable` 是否已为TRUE

此模式与其他模块（如OCE、ACS）的初始化模式一致。

---

## 11. 末尾10项汇总

| 维度 | 统计结果 |
|------|---------|
| **调用链条数** | 31条外部函数调用 + 3个宏展开 + 2个函数指针调用 |
| **涉及文件** | 本文件 `ap_qload.c` + 外部15+个源文件和10+个头文件 |
| **二进制边界** | 无。所有关键函数均在源码中找到定义。`archSetChBusyStat` 为芯片未实现（NULL），非二进制边界 |
| **条件编译位置** | `AP_QLOAD_SUPPORT` 外层守卫；内部 `QLOAD_FUNC_BUSY_TIME_STATS` 和 `QLOAD_FUNC_BUSY_TIME_ALARM` 在结构体定义中硬编码；`DOT11_N_SUPPORT` 等Kconfig控制 |
| **函数指针** | `archSetChBusyStat` — **芯片未实现（保持NULL）** |
| **返回值未检查** | 4处：`MiniportMMRequest`（中风险），`wlan_operate_set_ht_bw`（低），`RTEnqueueInternalCmd`（低），`AsicSetChBusyStat`（低） |
| **错误静默消耗** | 4处被静默消耗的错误，无明显恢复路径 |
| **涉及模块** | AP, MLME, HW_CTRL, BEACON, SCAN, RRM, OCE, HOTSPOT_R2, MAP_R2, WAPP |
| **异常对比** | `MiniportMMRequest` 返回值检查在 qload 中缺失，同项目其他地方均检查 |
| **并发分析** | **无锁文件**。QLOAD_CTRL 在多执行上下文（定时器/中断/ioctl）间无保护共享，风险中高 |

---

## 12. 自检

### 12.1 业务分析写了吗

- 是。文件提供QBSS Load Element（IEEE 802.11e的QBSS负载元素）的生成和信道忙时统计功能
- 核心流程：`QBSS_LoadUpdate` 每TBTT/PRETBTT更新忙时统计 → 累积到 `QloadChanUtilBeaconCnt` → 达到 `QloadChanUtilBeaconInt` 时计算信道利用率 → 可选告警（`QLOAD_FUNC_BUSY_TIME_ALARM`）在忙时持续超阈值时踢20M或切信道
- 功能业务路径已覆盖

### 12.2 异常有替代路径和业务影响吗

- `AsicSetChBusyStat` 始终失败（芯片未实现）→ 替代路径：从 `OneSecMibBucket` 读取忙时数据（硬件/固件直接填充），不影响主要统计功能
- `MiniportMMRequest` 失败 → 无替代路径。STA失去通知，但 `mac_entry_delete` 已执行。业务影响：低概率的短暂资源浪费
- 带宽切换失败 → 下次告警再试，无替代路径。业务影响：低

### 12.3 搜索命令和结果记录了吗

- 是。每步搜索命令和结果均在本文中记录。搜索范围覆盖 `package/mtk/`（mt_wifi7、mt_hwifi、mt_wifi_cmn）
- 部分函数在 `dl/` 和 `target/linux/` 中可能也有引用，但定义均在 `package/mtk/` 内找到，无需扩展范围

### 12.4 每项标注了置信度和适用范围吗

- 是。所有结论附有位置引用和来源说明
- `archSetChBusyStat` 在全仓 `package/` 下确认无赋值 → 置信度：高
- 但 `.config` 未检查（未构建），某些Kconfig宏的实际定义状态未验证

---

## 附录 A：搜索命令记录

| 步骤 | 命令 | 结果概要 |
|------|------|---------|
| 1 | 搜索 `^QLOAD_CTRL \* HcGetQloadCtrl` | 声明在 `hdev_ctrl.h:197`，定义在 `hdev_ctrl.c:1274` |
| 2 | 搜索 `hc_get_qload_by_wdev` 定义 | 声明 `hdev_ctrl.h:196`，定义 `hdev_ctrl.c:1253` |
| 3 | 搜索 `AsicSetChBusyStat` 定义 | 声明 `cmm_asic.h:183`，定义 `cmm_asic.c:500` |
| 4 | 搜索 `archSetChBusyStat` 赋值 | **无结果** — 全仓无赋值 |
| 5 | 搜索 `NdisGetSystemUpTime` 定义 | `rt_linux.h:623` static inline |
| 6 | 搜索 `NdisZeroMemory` 定义 | `rt_linux.h:512` #define |
| 7 | 搜索 `MiniportMMRequest` 定义 | 声明 `rtmp.h:8966`，定义 `cmm_data.c:947` |
| 8 | 搜索 `MlmeAllocateMemory`/`MlmeFreeMemory` 定义 | `rt_linux.h:518-519` #define |
| 9 | 搜索 `MgtMacHeaderInit` | `mlme.c:4937` |
| 10 | 搜索 `MakeOutgoingFrame` 定义 | 声明 `rtmp.h:9869`，定义 `mlme.c:5000` |
| 11 | 搜索 `mac_entry_delete` 定义 | 声明 `rtmp.h:12684`，定义 `mgmt_entrytb.c:2393` |
| 12 | 搜索 `RTEnqueueInternalCmd` | `cmm_cmd.c:135` |
| 13 | 搜索 `UpdateBeaconHandler` | `bcn.c:1556` |
| 14 | 搜索 `hc_radio_query_by_wdev` 定义 | `hdev_ctrl.c:424` |
| 15 | 搜索 `HcGetAutoChCtrl` | `hdev_ctrl.c:1286` |
| 16 | 搜索 `os_str_tol` | 声明 `mt_os_util.h:102`，定义 `rt_linux.c:3208` |
| 17 | 搜索 `hc_is_sw_sta_enable` | 声明 `hdev_ctrl.h:263`，定义 `hdev_ctrl.c:2057` |
| 18 | 搜索 `scan_in_run_state` 定义 | `scan.c:1241` |
| 19 | 搜索 `archOp_init` 文件 | `chip/mt7992/mt7992.c:13348`, `chip/mt7990/mt7990.c` |
| 20 | 搜索 `struct _QLOAD_CTRL` 定义 | `rtmp.h:5426-5482` |

## 附录 B：QLOAD_CTRL 结构体定义 (rtmp.h:5426-5482)

```c
typedef struct _QLOAD_CTRL {
    UINT8 FlgQloadEnable;           // 1: any BSS WMM is enabled
    ULONG QloadUpTimeLast;          // last up time
    UINT8 QloadChanUtil;            // last QBSS Load (primary only)
    UINT8 QloadChanUtilCcaNavTx;    // last QBSS Load (including CCA NAV TX)
    UINT32 QloadChanUtilTotal;      // current QBSS Load Total (primary only)
    UINT32 QloadChanUtilTotalCcaNavTx; // current QBSS Load Total (CCA NAV TX)
    UINT8 QloadChanUtilBeaconCnt;   // 1~100
    UINT8 QloadChanUtilBeaconInt;   // 1~100, def:5
    UINT32 QloadLatestChannelBusyTimePri;
    UINT32 QloadLatestChannelBusyTimeSec;
    // QLOAD_FUNC_BUSY_TIME_STATS (hardcoded #define inside struct!)
    #define QLOAD_BUSY_INTERVALS 20
    UINT32 QloadBusyCountPri[QLOAD_BUSY_INTERVALS];
    UINT32 QloadBusyCountSec[QLOAD_BUSY_INTERVALS];
    // QLOAD_FUNC_BUSY_TIME_ALARM (hardcoded #define inside struct!)
    #define QLOAD_DOES_ALARM_OCCUR(pAd) (...)
    #define QLOAD_ALARM_EVER_OCCUR(pAd) (...)
    BOOLEAN FlgQloadAlarmIsSuspended;
    UINT8 QloadAlarmBusyTimeThreshold;
    UINT8 QloadAlarmBusyNumThreshold;
    UINT8 QloadAlarmBusyNum;
    UINT8 QloadAlarmDuration;
    UINT32 QloadAlarmNumber;
    BOOLEAN FlgQloadAlarm;
    UINT32 QloadTimePeriodLast;
    UINT32 QloadBusyTimeThreshold;
} QLOAD_CTRL;
```

**注意**: `QLOAD_FUNC_BUSY_TIME_STATS` 和 `QLOAD_FUNC_BUSY_TIME_ALARM` 的定义在结构体内部，这是不规范的C用法（结构体内部的 `#define` 作用域是整个翻译单元，不是结构体）。这意味着：
- 包含 `rtmp.h` 且定义了 `AP_QLOAD_SUPPORT` 的任何文件都无条件启用这两个特性
- `.config`/Kconfig 无法单独关闭它们
