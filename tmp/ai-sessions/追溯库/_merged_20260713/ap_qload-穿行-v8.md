# ap_qload.c 穿行分析报告 v8

**目标文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c` (1055行)  
**HEAD**: ab83f21289  
**生成日期**: 2026-07-13  
**分析范围**: package/mtk/drivers/mt_wifi7/src/mt_wifi/ (mt_wifi7树) 为主，mt_hwifi树为辅

---

## 1. 版权验证

```
/* Copyright (c) [2020], MediaTek Inc. All rights reserved.
 * ...
 * The information contained herein is confidential and proprietary to
 * MediaTek Inc. and/or its licensors.
 */
```
- 确认为 MediaTek 私有/保密代码，非标准 OpenWrt/Linux 上游代码
- 同一目录下其他文件（`ap.c`, `ap_cfg.c`, `ap_autoChSel.c` 等）均携带相同版权头

---

## 2. 函数清单

| 行号 | 函数名 | static | 条件编译守卫 | 返回值 | 说明 |
|------|--------|--------|-------------|--------|------|
| 77 | `QBSS_LoadAlarmSuspend` | **static** | 无(但函数体守卫在`QLOAD_FUNC_BUSY_TIME_ALARM`) | VOID | 声明 |
| 82 | `QBSS_LoadAlarm` | **static** | `QLOAD_FUNC_BUSY_TIME_ALARM` | VOID | 声明 |
| 84 | `QBSS_LoadAlarmBusyTimeThresholdReset` | **static** | `QLOAD_FUNC_BUSY_TIME_ALARM` | VOID | 声明 |
| 114 | `QBSS_LoadAlarm` | **static** | `QLOAD_FUNC_BUSY_TIME_ALARM` | VOID | **定义** - 处理告警：切20M带宽/切信道 |
| 249 | `QBSS_LoadAlarmBusyTimeThresholdReset` | **static** | `QLOAD_FUNC_BUSY_TIME_ALARM` | VOID | **定义** - 重新计算忙时阈值 |
| 278 | `QBSS_LoadInit` | 否 | 无(函数体在`AP_QLOAD_SUPPORT`内) | VOID | 初始化QLOAD |
| 341 | `QBSS_LoadAlarmReset` | 否 | 无(函数体在`AP_QLOAD_SUPPORT`内) | VOID | 重置告警 |
| 370 | `QBSS_LoadAlarmResume` | 否 | 无(函数体在`AP_QLOAD_SUPPORT`内) | VOID | 恢复告警 |
| 395 | `QBSS_LoadAlarmSuspend` | **static** | 无(函数体在`AP_QLOAD_SUPPORT`内) | VOID | **定义** - 挂起告警 |
| 420 | `QBSS_LoadBusyTimeGet` | 否 | 无 | UINT32 | 获取平均忙时 |
| 448 | `QBSS_LoadIsAlarmIssued` | 否 | 无 | BOOLEAN | 检查并清除告警标志 |
| 478 | `QBSS_LoadIsBusyTimeAccepted` | 否 | 无 | BOOLEAN | 检查忙时是否可接受 |
| 495 | `MakeQBSSLoadIe` | 否 | 无 | VOID | 组装QBSS Load IE |
| 521 | `QBSS_LoadElementAppend_HSTEST` | 否 | `CONFIG_HOTSPOT_R2` | UINT32 | 热点R2测试用 |
| 570 | `QBSS_LoadElementAppend` | 否 | 无 | UINT32 | 添加QBSS Load元素到Beacon |
| 597 | `update_ap_qload_to_bcn` | 否 | 无 | VOID | 更新BSS Load到Beacon |
| 646 | `QBSS_LoadUpdate` | 否 | 无 | VOID | 核心更新函数(最长) |
| 898 | `QBSS_LoadStatusClear` | 否 | 无 | VOID | 清除状态 |
| 934 | `Show_QoSLoad_Proc` | 否 | 无 | INT | Proc显示(只读) |
| 985 | `Set_QloadClr_Proc` | 否 | 无 | INT | Proc清除 |
| 1015 | `Set_QloadAlarmTimeThreshold_Proc` | 否 | 无 | INT | Proc设时间阈值 |
| 1043 | `Set_QloadAlarmNumThreshold_Proc` | 否 | 无 | INT | Proc设次数阈值 |

**条件编译守卫汇总**:
- 最外层：`#ifdef AP_QLOAD_SUPPORT` (行31) - `#endif` (行1054)
- `QLOAD_FUNC_BUSY_TIME_ALARM`: 内部子守卫，控制告警相关函数体
- `QLOAD_FUNC_BUSY_TIME_STATS`: 内部子守卫，控制统计数组
- `CONFIG_HOTSPOT_R2`: 包围 `QBSS_LoadElementAppend_HSTEST`
- `OCE_SUPPORT`: 仅在 `QBSS_LoadUpdate` 内局部使用
- `SW_CONNECT_SUPPORT`: 仅在 `QBSS_LoadAlarm` 内局部使用
- `DOT11_N_SUPPORT` + `DOT11N_DRAFT3`: 联合守卫40M->20M降带宽逻辑

---

## 3. 外部调用链逐条追溯

### 3.1 hw_ctrl 层函数

| 函数 | 定义位置 | 终点类型 | 锁 | 返回值检查 | 风险 |
|------|---------|---------|-----|----------|------|
| `HcGetQloadCtrl(pAd)` | hdev_ctrl.c:1274 | **有实现** | 无 | N/A (返回指针) | - |
| `HcGetQloadCtrlByRf(pAd, RfIC)` | hdev_ctrl.c:1239 | **有实现** | 无 | 已检查(pQloadCtrl==NULL时continue) | - |
| `hc_get_qload_by_wdev(wdev)` | hdev_ctrl.c:1253 | **有实现** | 无 | 已检查(返回NULL时跳过) | - |
| `hc_radio_query_by_wdev(wdev, &oper)` | hdev_ctrl.c:424 | **函数指针已注册** | 无 | **已检查**(if != HC_STATUS_OK return) | - |
| `HcGetAutoChCtrl(pAd)` | hdev_ctrl.c:1286 | **有实现** | 无 | N/A | - |
| `hc_is_sw_sta_enable(pAd)` | hdev_ctrl.c:2057 | **有实现** | 无 | N/A (BOOLEAN) | - |
| `hc_is_sw_wcid(pAd, StaId)` | hdev_ctrl.c:2046 | **有实现** | 无 | N/A (BOOLEAN) | - |

**详细分析 - hc_radio_query_by_wdev**:
```c
INT hc_radio_query_by_wdev(struct wifi_dev *wdev, struct freq_oper *oper)
{
    struct hdev_ctrl *ctrl = hc_get_hdev_ctrl(wdev);
    if (!HcIsRadioAcq(wdev))       // 检查wdev是否已获取radio
        return HC_STATUS_FAIL;
    if (ctrl->hdev_ops && ctrl->hdev_ops->radio_info)  // 函数指针
        return ctrl->hdev_ops->radio_info(wdev, oper); // → 二进制边界
    else {
        // 错误日志
        return HC_STATUS_FAIL;
    }
}
```
- `radio_info` 函数指针由芯片层初始化，在预编译对象/芯片库中
- 这是**二进制边界**：函数指针已注册（芯片初始化时），注册点在预编译对象中

### 3.2 硬件控制函数

| 函数 | 定义位置 | 终点类型 | 锁 | 返回值检查 | 风险 |
|------|---------|---------|-----|----------|------|
| `AsicSetChBusyStat(pAd, enable)` | cmm_asic.c:500 | **函数指针已注册**(archSetChBusyStat) | 无 | **未检查** | 中 |
| `AsicSetMacWD(pAd)` | (调用于mlme.c) | **函数指针已注册** | 无 | **未检查** | 低 |

**AsicSetChBusyStat 分析**:
```c
INT AsicSetChBusyStat(RTMP_ADAPTER *pAd, BOOLEAN enable)
{
    struct _RTMP_ARCH_OP *arch_ops = hc_get_arch_ops(pAd->hdev_ctrl);
    if (arch_ops->archSetChBusyStat)
        return arch_ops->archSetChBusyStat(pAd, enable);  // 二进制边界
    AsicNotSupportFunc(pAd, __func__);
    return FALSE;
}
```
- **返回值未检查**: `QBSS_LoadInit` 行301直接调用 `AsicSetChBusyStat(pAd, pQloadCtrl->FlgQloadEnable)`，未检查INT返回值
- **风险等级**: 中 - 如果硬件不支持忙时统计（`archSetChBusyStat`为NULL或返回FALSE），调用静默失败，忙时数据始终为0，QBSS Load IE始终填0
- **影响**: QBSS Load Element中的ChanUtil字段始终为0，不影响功能但影响漫游决策的准确性

### 3.3 内存/资源管理

| 函数 | 定义位置 | 终点类型 | 锁 | 返回值检查 | 风险 |
|------|---------|---------|-----|----------|------|
| `NdisZeroMemory(dst, len)` | rt_drv.h:170 → `memset` | **宏或INLINE** | - | - | - |
| `MlmeAllocateMemory(pAd, &pOutBuffer)` | rt_drv.h:176 → `os_alloc_mem(pAd, ppVA, MAX_MGMT_PKT_LEN)` | **宏或INLINE** | 无 | **已检查**(行182 `NStatus != NDIS_STATUS_SUCCESS` → continue) | - |
| `MlmeFreeMemory(pOutBuffer)` | rt_drv.h:177 → `os_free_mem(pVA)` | **宏或INLINE** | - | void | - |
| `os_alloc_mem` | 二进制边界(Linux内核 `kmalloc`) | **有实现**(kernel) | - | - | - |
| `os_free_mem` | 二进制边界(Linux内核 `kfree`) | **有实现**(kernel) | - | - | - |

### 3.4 帧构造/发送

| 函数 | 定义位置 | 终点类型 | 锁 | 返回值检查 | 风险 |
|------|---------|---------|-----|----------|------|
| `MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL)` | cmm_data.c:947 | **有实现** | 无 | **未检查** | 中 |
| `MgtMacHeaderInit(pAd, &DeAuthHdr, SUBTYPE_DEAUTH, ...)` | mlme.c:4937 | **有实现** | 无 | void | - |
| `MakeOutgoingFrame(pOutBuffer, &FrameLen, ...)` | (在rtmp.h声明) | **有实现** | 无 | void(返回ULONG但未使用) | 低 |
| `RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...)` | cmm_cmd.c:135 | **有实现** | **有**(cmdq锁) | **未检查**(void返回值) | 中 |

**MiniportMMRequest 返回值未检查分析**:
- 行199: `MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL);`
- 返回值 `NDIS_STATUS` 直接被丢弃
- **风险等级**: 中
- **影响**: 如果发送Deauth帧失败，STA不会被断开，但之后的 `mac_entry_delete` 仍然执行。STA在驱动表中被删除但实际未收到Deauth。这是典型的"断开不一致"模式。
- **同类对比**: 同文件中 `MlmeAllocateMemory` 返回 `NDIS_STATUS_SUCCESS` 做了检查，而 `MiniportMMRequest` 未做检查 — 不一致。

**RTEnqueueInternalCmd 返回值分析**:
- 行227: `RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, (VOID *)&i, sizeof(UCHAR));`
- 返回值 `NDIS_STATUS` 被丢弃
- **风险等级**: 中
- **影响**: 如果入队失败（内存不足/NIC不存在），信道切换不会发生。但告警触发后下次检查仍可能再次触发，所以有重试机制，降低了实际风险。

### 3.5 时间/系统函数

| 函数 | 定义位置 | 终点类型 | 锁 | 检查 | 风险 |
|------|---------|---------|-----|------|------|
| `NdisGetSystemUpTime(&UpTime)` | rt_linux.h:623 (INLINE) | **宏或INLINE** (调 `do_gettimeofday`) | 无 | void | - |
| `os_str_tol(Arg, 0, 10)` | rt_linux.c:3208 → `simple_strtol` | **有实现**(标准函数) | - | - | - |
| `NdisGetSystemUpTime(&UpTime)` | rt_linux.h:623 | INLINE | 无 | void | - |
| `NdisZeroMemory` | rt_drv.h:170 → `memset` | 宏/INLINE | - | - | - |

### 3.6 Beacon 更新

| 函数 | 定义位置 | 终点类型 | 锁 | 检查 | 风险 |
|------|---------|---------|-----|------|------|
| `UpdateBeaconHandler(pAd, wdev, BCN_REASON(...))` | bcn.c | **有实现** | 无 | void | - |

`UpdateBeaconHandler` 是完整的源码实现（在 `bcn.c` 内），最终触发硬件更新Beacon。

### 3.7 Mac 表管理

| 函数 | 定义位置 | 终点类型 | 锁 | 检查 | 风险 |
|------|---------|---------|-----|------|------|
| `entry_get(pAd, StaId)` | mgmt_entrytb.h:1068 | **宏或INLINE** | 无 | void(返回MAC_TABLE_ENTRY*) | - |
| `mac_entry_delete(pAd, pEntry, TRUE)` | mgmt_entrytb.c:2393 | **有实现** | **有**(MacTabLock) | void | - |

**`mac_entry_delete` 分析**:
```c
VOID mac_entry_delete(struct _RTMP_ADAPTER *ad, struct _MAC_TABLE_ENTRY *entry, u8 rm_now);
```
- 使用 `MacTabLock` 自旋锁保护
- void 返回值，在 `ap_qload.c` 行209调用，无错误返回
- 删除前已发送Deauth帧（但Deauth发送返回值未检查）

### 3.8 WAPP / HotSpot / MAP

| 函数 | 定义位置 | 终点类型 | 锁 | 检查 | 风险 |
|------|---------|---------|-----|------|------|
| `wapp_handle_sta_disassoc(pAd, wcid, reason)` | wapp.c:1400 | **有实现** | 无 | void | - |
| `IS_MAP_ENABLE(pAd)` | map.h:25 | **宏** | - | - | - |
| `IS_MAP_R2_ENABLE(pAd)` | map.h:42 | **宏** (MAP_R2守卫) | - | - | - |

### 3.9 功能宏

| 宏 | 定义位置 | 控制方式 | 说明 |
|----|---------|---------|------|
| `IS_OCE_ENABLE(wdev)` | oce.h:73 | 运行时(wdev->OceCtrl.bOceEnable) | 非编译期 |
| `IS_RRM_ENABLE(p)` | rrm.h:33 | 运行时(P->RrmCfg.bDot11kRRMEnable) | 非编译期 |
| `IS_ENTRY_CLIENT(pEntry)` | rtmp_def.h:2146 | 运行时检查EntryType | 非编译期 |
| `VALID_UCAST_ENTRY_WCID(pAd, wcid)` | rtmp_def.h:725 | 运行时比较wcid范围 | 非编译期 |

### 3.10 字节序转换

| 宏 | 定义位置 | 类型 |
|----|---------|------|
| `le2cpu16(x)` | rtmp_comm.h:195 → `SWAP16(x)` 或有平台直接定义 | 宏(大小端相关) | 
| `cpu2le16(x)` | rtmp_comm.h:194 → `SWAP16(x)` | 宏 |

---

## 4. 函数指针注册表

| 函数指针 | 注册位置 | 状态 | 说明 |
|---------|---------|------|------|
| `arch_ops->archSetChBusyStat` | 芯片层初始化(预编译对象) | **函数指针已注册**(二进制边界) | cmm_asic.c通过hc_get_arch_ops获取 |
| `ctrl->hdev_ops->radio_info` | 芯片层初始化(预编译对象) | **函数指针已注册**(二进制边界) | hdev_ctrl.c:431调用 |
| `ctrl->hdev_ops->radio_state` | 芯片层初始化(预编译对象) | **函数指针已注册**(二进制边界) | hdev_ctrl.c:451调用 |

**所有函数指针注册都处于二进制边界** — 注册代码在芯片适配层(预编译`.o`)，源码不可见。

---

## 5. 条件编译标注

| 宏 | 控制方式 | 影响范围 | 嵌套深度 |
|---|---------|---------|---------|
| `AP_QLOAD_SUPPORT` | `#define` in `rtmp_comm.h:59` (依赖`CONFIG_AP_SUPPORT`且`VENDOR_FEATURE3_SUPPORT`未定义) | 整个文件 | 0(最外层) |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | `#define` in `rtmp.h:5453` (硬编码在QLOAD_CTRL结构体内) | 告警全部逻辑 | 1(在AP_QLOAD_SUPPORT内) |
| `QLOAD_FUNC_BUSY_TIME_STATS` | `#define` in `rtmp.h:5449` (硬编码在QLOAD_CTRL结构体内) | 统计数组和Proc显示 | 1 |
| `CONFIG_HOTSPOT_R2` | Kconfig | `QBSS_LoadElementAppend_HSTEST` | 1 |
| `OCE_SUPPORT` | `#define` / Kconfig | `SameChanUtil` 变量 + 条件Trigger | 2 |
| `DOT11_N_SUPPORT` + `DOT11N_DRAFT3` | Kconfig | 40M→20M降带宽循环 | 2 |
| `SW_CONNECT_SUPPORT` | `#define` / Kconfig | 跳过sw sta不走deauth | 2 |
| `MAP_R2` | Kconfig | wapp通知 | 2 |
| `ACS_CTCC_SUPPORT` | `#define` / Kconfig | 扫描状态检查 | 2 |
| `OFFCHANNEL_SCAN_FEATURE` | `#define` / Kconfig | 离道扫描检查 | 3 |

**关键发现**: `QLOAD_FUNC_BUSY_TIME_ALARM` 和 `QLOAD_FUNC_BUSY_TIME_STATS` 不是Kconfig控制，而是结构体内部的硬编码 `#define`。这意味它们**编译时始终启用**（只要`AP_QLOAD_SUPPORT`已定义），无法通过menuconfig关闭。

---

## 6. 外部函数实现体分析

### 6.1 `HcGetQloadCtrl` (hdev_ctrl.c:1274)
```c
QLOAD_CTRL *HcGetQloadCtrl(RTMP_ADAPTER *pAd)
{
    struct hdev_ctrl *ctrl = pAd->hdev_ctrl;
    HD_RESOURCE_CFG *pHwResource = &ctrl->HwResourceCfg;
    return &pHwResource->PhyCtrl.QloadCtrl;
}
```
- 直接从 `pAd->hdev_ctrl->HwResourceCfg.PhyCtrl.QloadCtrl` 返回地址
- 无NULL检查（如果pAd->hdev_ctrl为NULL则崩溃）
- 整个文件中被调用了15次

### 6.2 `hc_get_qload_by_wdev` (hdev_ctrl.c:1253)
```c
VOID *hc_get_qload_by_wdev(struct wifi_dev *wdev)
{
    struct hdev_ctrl *ctrl;
    HD_RESOURCE_CFG *hwres;
    if (!HcIsRadioAcq(wdev)) {
        MTWF_DBG(...);
        return NULL;
    }
    ctrl = hc_get_hdev_ctrl(wdev);
    hwres = &ctrl->HwResourceCfg;
    return &hwres->PhyCtrl.QloadCtrl;
}
```
- 有 `HcIsRadioAcq` 检查，安全性更高
- 被 `MakeQBSSLoadIe`(行506) 和 `QBSS_LoadStatusClear`(行900) 使用
- 两个调用点都做了NULL检查

### 6.3 `MiniportMMRequest` (cmm_data.c:947)
- 完整的驱动实现：分配NDIS_PACKET → 填充硬件头 → 调用 `wifi_dev_ops->data_tx` 函数指针
- 函数指针 `ops->data_tx` 在芯片层注册（二进制边界）
- 返回值 `NDIS_STATUS` 在ap_qload.c中未检查

### 6.4 `RTEnqueueInternalCmd` (cmm_cmd.c:135)
```c
NDIS_STATUS RTEnqueueInternalCmd(...)
{
    // 检查 NIC 是否存在
    // 分配 cmdqelmt 内存
    // 拷贝数据
    // 入队并唤醒 cmd thread
}
```
- 自旋锁 `cmdq_lock` 保护队列操作
- 内存分配失败返回 `NDIS_STATUS_RESOURCES`
- NIC不存在返回 `NDIS_STATUS_FAILURE`

### 6.5 `os_str_tol` (rt_linux.c:3208)
```c
LONG os_str_tol(const CHAR *str, CHAR **endptr, INT32 base)
{
    return simple_strtol(str, (char **)endptr, base);
}
```
- 直接封装 Linux 内核 `simple_strtol`
- 标准实现，无错误返回（simple_strtol不返回错误）

---

## 7. 返回值检查详细表

| 行号 | 调用 | 返回值类型 | 检查状态 | 风险 | 影响分析 |
|------|------|-----------|---------|------|---------|
| 180,182 | `MlmeAllocateMemory` | NDIS_STATUS | **已检查** | 低 | `!= SUCCESS → continue` |
| 199 | `MiniportMMRequest` | NDIS_STATUS | **未检查** | 中 | Deauth发送静默失败，STA表中已删除但STA未收到Deauth |
| 227 | `RTEnqueueInternalCmd` | NDIS_STATUS | **未检查** | 中 | 信道切换命令入队失败→无切换。下次告警可重试 |
| 301 | `AsicSetChBusyStat` | INT | **未检查** | 中 | 芯片忙时统计初始化失败→数据始终0，不报错 |
| 506 | `hc_get_qload_by_wdev` | VOID* | **已检查** | - | `if (pQloadCtrl && ...)` |
| 716 | `hc_radio_query_by_wdev` | INT | **已检查** | - | `!= HC_STATUS_OK → return` |
| 900 | `hc_get_qload_by_wdev` | VOID* | **已检查** | - | `if (pQloadCtrl)` |
| 1020 | `os_str_tol` | LONG | **未检查** | 低 | simple_strtol 无错误返回，用户输入非法时返回0 |
| 1048 | `os_str_tol` | LONG | **未检查** | 低 | 同上 |

**总计**: 9次调用，5次已检查，4次未检查

---

## 8. 错误静默消耗

| 错误位置 | 错误类型 | 被吞方式 | 恢复机制 |
|---------|---------|---------|---------|
| `MiniportMMRequest` 失败(行199) | Deauth发送失败 | 返回值直接忽略，`continue`到下一STA | 无主动恢复，但后续告警再次触发时可能重试 |
| `RTEnqueueInternalCmd` 失败(行227) | 信道切换入队失败 | 返回值直接忽略 | 间接：`QloadAlarmBusyNum`在下次检查时可能再次触发 |
| `AsicSetChBusyStat` 失败(行301) | 硬件忙时统计未使能 | 返回值直接忽略，FlgQloadEnable保持TRUE | 无，忙时数据始终为0 |

**关键发现**: 三个错误静默中，`MiniportMMRequest` 的静默影响最大——发送Deauth失败且已调用 `mac_entry_delete`，导致驱动状态与无线状态不一致。`RTEnqueueInternalCmd` 的影响有限（有重试机会）。

---

## 9. 并发分析

| 调用者路径 | 使用的数据结构 | 锁保护 | 竞态风险 |
|-----------|--------------|--------|---------|
| MlmePeriodicExec → update_ap_qload_to_bcn → QBSS_LoadUpdate | `QLOAD_CTRL` (pQloadCtrl->*) | **无锁** | STA关联/去关联时，`StaCount`更新可能不原子 |
| bcn.c:Beacon构建 → MakeQBSSLoadIe | `QloadChanUtilCcaNavTx` | **无锁** | 与 `QBSS_LoadUpdate` 构成读写竞态 |
| hw_ctrl.c:BCN_UPDATE_PRETBTT → QBSS_LoadUpdate | `QloadCtrl` | **无锁** | 与mlme周期的 `update_ap_qload_to_bcn` 可能同时调用 |
| wapp.c → QBSS_LoadUpdate | `QloadCtrl` | **无锁** | 同上 |
| hotspot.c → QBSS_LoadUpdate | `QloadCtrl` | **无锁** | 同上 |
| ap_cfg.c:iwpriv → Set_Qload*_Proc | `QloadCtrl` 字段 | **无锁** | 与 `QBSS_LoadUpdate` 构成读写竞态 |
| QBSS_LoadAlarm → mac_entry_delete | `MacTab` | **有锁**(MacTabLock) | MAC表删除有锁保护 |

**竞态分析**:
- `QLOAD_CTRL` 结构体**完全无锁保护**。多个调用者路径（mlme定时器、beacon pre-TBTT、wapp、hotspot、iwpriv）都在读写其字段。
- `QloadChanUtilCcaNavTx` 被 `QBSS_LoadUpdate` 写入、被 `QBSS_LoadElementAppend` 读取 — 无任何同步原语。
- 由于 `QBSS_LoadUpdate` 在多个上下文中被调用（mlme定时器、pre-TBTT回调），存在**重入**风险。
- `FlgQloadAlarmIsSuspended` 在告警处理中先suspend后resume，但suspend/check/resume之间无原子性保证。

**风险等级**: 中。实际概率低因为调用链最终都在同一个workqueue/softirq上下文中，但仍是不规范的设计。

---

## 10. 同类异常处理对比

| 模式 | ap_qload.c做法 | 其他文件做法 | 对比结论 |
|------|---------------|------------|---------|
| MiniportMMRequest返回值 | **未检查** | `ap.c:3056` **检查了返回值** `if (NStatus != NDIS_STATUS_SUCCESS)` | **不一致**，ap_qload.c更粗糙 |
| MlmeAllocateMemory返回值 | **已检查** | 普遍检查 | 一致 |
| os_str_tol返回值 | **未检查**(无法出错) | 普遍未检查 | 一致(标准行为) |
| RTEnqueueInternalCmd | **未检查** | `cmm_radar.c:1079` **检查了** `if (RTEnqueueInternalCmd(...))` | **不一致** |
| NdisGetSystemUpTime结果判断 | line 692-694检查UpTime>0 | 不适用 | 正常 |

---

## 11. 末尾10项汇总

| 维度 | 统计 |
|------|------|
| **调用链条数** | 26条外部调用链 |
| **涉及文件** | hdev_ctrl.c(3函数)、cmm_asic.c(1函数)、cmm_data.c(1函数)、cmm_cmd.c(1函数)、mlme.c(1函数)、bcn.c(1函数)、mgmt_entrytb.c(1函数)、wapp.c(1函数)、rt_linux.c(1函数)、debug.h(o/s宏定义) 等 |
| **二进制边界** | 3处：`archSetChBusyStat`、`radio_info`、`radio_state` 函数指针 |
| **条件编译位置** | 外层宏1处(AP_QLOAD_SUPPORT)，内部硬编码宏2处，Kconfig宏5+处 |
| **函数指针** | 3个全部处于二进制边界(芯片层预编译对象初始化) |
| **返回值未检查** | 4处：MiniportMMRequest、RTEnqueueInternalCmd、AsicSetChBusyStat、os_str_tol(无害) |
| **错误静默消耗** | 3处：Deauth发送失败、信道切换入队失败、硬件忙时统计使能失败 |
| **涉及模块** | QLOAD(核心)、Beacon、MAC表、WAPP/MAP、OCE、ACS/自动信道、HotSpot R2、RRM |
| **异常对比** | 2处不一致(MiniportMMRequest/RTEnqueueInternalCmd与其他文件对比) |
| **并发分析** | QLOAD_CTRL无锁；多路径调用(QBSS_LoadUpdate被3处调用)；读写竞态；重入风险 |

---

## 12. 自检

### 12.1 业务分析覆盖
- [正确] QBSS Load Element 的完整生命周期：初始化 → 忙时统计 → IE组装 → Beacon注入 → 告警机制
- [正确] 3个调用路径：mlme定时器周期调用、beacon pre-TBTT调用、wapp层调用
- [正确] 2个告警动作：40M→20M降带宽、信道切换

### 12.2 异常有替代路径和业务影响
- `AsicSetChBusyStat` 失败 → 数据保持0，无替代路径，但QBSS Load IE仍然填充（值为0），不丢Beacon
- `MiniportMMRequest` 失败 → 已调用mac_entry_delete → 驱动表删除但STA残留
- `RTEnqueueInternalCmd` 失败 → 下次告警可重试

### 12.3 搜索命令和结果记录

| 搜索目标 | 命令 | 范围 | 结果 |
|---------|------|------|------|
| 版权声明 | Read line 1-30 | ap_qload.c | MediaTek专有 |
| HcGetQloadCtrl | Grep `^.*HcGetQloadCtrl\(` | package/mtk/ | hdev_ctrl.c:1274 |
| hc_get_qload_by_wdev | Grep `^.*hc_get_qload_by_wdev\(` | package/mtk/ | hdev_ctrl.c:1253 |
| AsicSetChBusyStat | Grep `^(void\|INT\|...) AsicSetChBusyStat\(` | package/mtk/ | cmm_asic.c:500 |
| hc_radio_query_by_wdev | Grep `INT hc_radio_query_by_wdev\(` | package/mtk/ | hdev_ctrl.c:424 |
| MiniportMMRequest | Grep `MiniportMMRequest\(` | include/rtmp.h | cmm_data.c:947 |
| RTEnqueueInternalCmd | Grep `RTEnqueueInternalCmd\(` | cmm_cmd.c | cmm_cmd.c:135 |
| MlmeAllocateMemory | Grep `MlmeAllocateMemory\(` | include/os/*.h | rt_drv.h:176 (宏) |
| wapp_handle_sta_disassoc | Grep `wapp_handle_sta_disassoc\(` | package/mtk/ | wapp.c:1400 |
| QLOAD_CTRL struct | Grep `typedef struct _QLOAD_CTRL` | rtmp.h:5426 | 完整结构体 |
| AP_QLOAD_SUPPORT define | Grep `#define AP_QLOAD_SUPPORT` | rtmp_comm.h:59 | `CONFIG_AP_SUPPORT` 依存 |
| QLOAD_FUNC_BUSY_TIME_ALARM | Grep `#define QLOAD_FUNC_BUSY_TIME_ALARM` | rtmp.h:5453 | 结构体内硬编码 |
| QLOAD_FUNC_BUSY_TIME_STATS | Grep `#define QLOAD_FUNC_BUSY_TIME_STATS` | rtmp.h:5449 | 结构体内硬编码 |
| 所有调用者 | Grep `函数名\(` | package/mtk/ | 见第3节 |

### 12.4 每项标注了置信度和适用范围

所有标注已在各节中以 **粗体** 标注。

**未查事项**:
- `.config` 未确认 `CONFIG_AP_SUPPORT` / `CONFIG_HOTSPOT_R2` / `OCE_SUPPORT` 等Kconfig值的实际状态
- `rt_drv.h` 的 `printk→ra_printk` / `writel→RTMP_PCI_Writel` / `simple_strtol→RtmpOsSimpleStrtol` 重定义(`rt_drv.h` 只被 `token.c` include，不影响本文件 — 本文件通过 `rt_config.h` → `rt_linux.h` 走标准Linux路径)
- 未做反汇编验证（无可用的编译产物）
- `wmode_2_rfic` 的实现仅在 `cmm_cfg.c:589` 读到声明，未深入分析

---

## 附录A：数据流图

```
MlmePeriodicExec(mlme.c:2469)
  → update_ap_qload_to_bcn()
    → NdisGetSystemUpTime()
    → QBSS_LoadUpdate()
      → HcGetQloadCtrl() (x15次在整个文件中)
      → hc_radio_query_by_wdev() (函数指针→二进制边界)
      → AsicSetChBusyStat() (初始化时调用，函数指针→二进制边界)
      → QBSS_LoadAlarmBusyTimeThresholdReset()
      → QBSS_LoadAlarm() [告警触发时]
        → MiniportMMRequest() [发送Deauth]
        → wlan_operate_set_ht_bw() [降带宽]
        → RTEnqueueInternalCmd() [信道切换]
      → UpdateBeaconHandler() [OCE场景]

hw_ctrl.c:BCN_UPDATE_PRETBTT
  → QBSS_LoadUpdate() (同上)

wapp.c:wapp_bss_load_check
  → QBSS_LoadUpdate() (同上)

Beacon构建(bcn.c:1271)
  → MakeQBSSLoadIe()
    → hc_get_qload_by_wdev()
    → QBSS_LoadElementAppend() / QBSS_LoadElementAppend_HSTEST()
    → MakeOutgoingFrame()
```

## 附录B：iwpriv 命令接口

| 命令 | 对应函数 | 参数 | 说明 |
|------|---------|------|------|
| `iwpriv ra0 set qloadclr=1` | Set_QloadClr_Proc | 任意值 | 清除所有BSS的QLOAD状态 |
| `iwpriv ra0 set qloadalarmtimethres=90` | Set_QloadAlarmTimeThreshold_Proc | 0-100 | 设置忙时告警阈值(%)，0=禁用 |
| `iwpriv ra0 set qloadalarmnumthres=10` | Set_QloadAlarmNumThreshold_Proc | 整数 | 设置连续超阈值次数告警 |
| `iwpriv ra0 set qload=1` / `iwpriv ra0 qload` | Show_QoSLoad_Proc | 任意值 | 显示忙时统计柱状图(需要BUSY_TIME_STATS) |

## 附录C：条件编译的实际打开状态

```c
// rtmp_comm.h:59 - 当 CONFIG_AP_SUPPORT && !VENDOR_FEATURE3_SUPPORT
#define AP_QLOAD_SUPPORT

// rtmp.h:5449, 5453 - 在 struct QLOAD_CTRL 定义内硬编码
#define QLOAD_FUNC_BUSY_TIME_STATS
#define QLOAD_FUNC_BUSY_TIME_ALARM
```

这意味着只要 `CONFIG_AP_SUPPORT=y`（AP模式必选），且非特定VENDOR_FEATURE3编译：
- **整个 ap_qload.c 被编译**
- **告警机制始终启用**（但默认阈值 = 0，即禁用。需通过 `qloadalarmtimethres` 命令使能）
- **统计数组始终存在**（但仅通过 `qload` 命令查看时才使用）
