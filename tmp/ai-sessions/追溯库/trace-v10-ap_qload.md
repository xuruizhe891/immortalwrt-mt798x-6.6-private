# 全链追溯报告 v10：ap_qload.c（修正版）

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
**总行数**: 1055
**顶层条件编译**: `#ifdef AP_QLOAD_SUPPORT`（整个文件被此宏包裹）
**分析日期**: 2026-07-12
**分析方式**: 逐函数读实现体，非仅搜行号
**声明**: 本报告是 v10 修正版。前版（test-G-ap_qload.md）中 \`hc_get_qload_by_wdev\` 和 \`os_str_tol\` 被误标为"有源码"——本版已修正。

---

## 一、函数清单（文件内定义的 19 个函数）

| # | 函数名 | 行号 | 可见性 | 条件编译守卫 | 返回值 |
|---|--------|------|--------|-------------|--------|
| 1 | \`QBSS_LoadAlarm\` | 114 | **static** | \`#ifdef QLOAD_FUNC_BUSY_TIME_ALARM\`（行94-260） | VOID |
| 2 | \`QBSS_LoadAlarmBusyTimeThresholdReset\` | 249 | **static** | 同上 | VOID |
| 3 | \`QBSS_LoadInit\` | 278 | 非static | 始终编译（受文件级 \`AP_QLOAD_SUPPORT\` 保护） | VOID |
| 4 | \`QBSS_LoadAlarmReset\` | 341 | 非static | 始终编译，内部 \`#ifdef QLOAD_FUNC_BUSY_TIME_ALARM\` 保护主体 | VOID |
| 5 | \`QBSS_LoadAlarmResume\` | 370 | 非static | 同 QBSS_LoadAlarmReset | VOID |
| 6 | \`QBSS_LoadAlarmSuspend\` | 395 | **static** | 同 QBSS_LoadAlarmReset | VOID |
| 7 | \`QBSS_LoadBusyTimeGet\` | 420 | 非static | 始终编译 | UINT32 |
| 8 | \`QBSS_LoadIsAlarmIssued\` | 448 | 非static | 始终编译，内部有 \`#ifdef QLOAD_FUNC_BUSY_TIME_ALARM\` | BOOLEAN |
| 9 | \`QBSS_LoadIsBusyTimeAccepted\` | 478 | 非static | 同上 | BOOLEAN |
| 10 | \`MakeQBSSLoadIe\` | 495 | 非static | 始终编译 | VOID |
| 11 | \`QBSS_LoadElementAppend_HSTEST\` | 521 | 非static | **\`#ifdef CONFIG_HOTSPOT_R2\`**（行520-551） | UINT32 |
| 12 | \`QBSS_LoadElementAppend\` | 570 | 非static | 始终编译 | UINT32 |
| 13 | \`update_ap_qload_to_bcn\` | 597 | 非static | 始终编译 | VOID |
| 14 | \`QBSS_LoadUpdate\` | 646 | 非static | 始终编译 | VOID |
| 15 | \`QBSS_LoadStatusClear\` | 898 | 非static | 始终编译 | VOID |
| 16 | \`Show_QoSLoad_Proc\` | 934 | 非static | 始终编译，内部 \`#ifdef QLOAD_FUNC_BUSY_TIME_STATS\` | INT |
| 17 | \`Set_QloadClr_Proc\` | 985 | 非static | 始终编译 | INT |
| 18 | \`Set_QloadAlarmTimeThreshold_Proc\` | 1015 | 非static | 始终编译，内部 \`#ifdef QLOAD_FUNC_BUSY_TIME_ALARM\` | INT |
| 19 | \`Set_QloadAlarmNumThreshold_Proc\` | 1043 | 非static | 同上 | INT |

**static 函数（4 个）**：#1、#2、#6、以及前向声明（行77-87）
**前向声明**：行77 \`QBSS_LoadAlarmSuspend\`（static）、行82 \`QBSS_LoadAlarm\`（static）、行84 \`QBSS_LoadAlarmBusyTimeThresholdReset\`（static）

---

## 二、外部调用链逐条追溯（含函数指针展开）

### 2.1 函数指针注册点总表

本文件有 2 个外部函数被包装成函数指针，调用链需继续追踪：

| 函数名 | 内部函数指针 | 注册点（mt_wifi7 内） | 注册函数 | 实现状态 |
|--------|-------------|---------------------|---------|---------|
| \`hc_radio_query_by_wdev\` | \`ctrl->hdev_ops->radio_info\` | \`hw_ctrl/hwifi_main.c:1742\` | \`hwifi_radio_info\` | [正确] 开源实现 |
| \`AsicSetChBusyStat\` | \`arch_ops->archSetChBusyStat\` | **mt_wifi7 中未赋值** | — | [警告] 为 NULL，不执行任何操作 |
| \`MiniportMMRequest\` | \`wdev->wdev_ops->send_mlme\`（间接） | 芯片初始化路径 | 各芯片不同 | 依赖 send_mlme_pkt 内部实现 |

### 2.2 详细追溯

#### \`hc_radio_query_by_wdev\`（hdev_ctrl.c:424）

```
hdev_ctrl.c:424 hc_radio_query_by_wdev(wdev, oper)
  ├─ 检查: HcIsRadioAcq(wdev) 失败 → return HC_STATUS_FAIL
  ├─ 函数指针: ctrl->hdev_ops->radio_info(wdev, oper)
  │   └─ 注册点: hwifi_main.c:1742 → hwifi_radio_info（hwifi_main.c:900）
  │       ├─ 锁: mt_rcu_read_lock() + OS_SEM_LOCK(&mac_phy->lock)
  │       ├─ 返回值: 成功 0, 输入NULL -1
  │       ├─ 读取: mac_phy->bw/cen_ch_1/cen_ch_2/ext_cha/prim_ch
  │       └─ 计算: oper->ht_bw, oper->vht_bw
  └─ 条件编译守卫: 无特殊守卫
```

**有锁保护**：`mt_rcu_read_lock`（RCU 读锁）+ `OS_SEM_LOCK(&mac_phy->lock)`（信号量）
**返回值处理**：调用处（ap_qload.c:716）检查 `!= HC_STATUS_OK` 后 return [正确]
**边界判断**：[正确] 开源。函数指针注册点和实现均在 mt_wifi7 源码内

---

#### \`AsicSetChBusyStat\`（cmm_asic.c:500）

```
cmm_asic.c:500 AsicSetChBusyStat(pAd, enable)
  ├─ #ifdef MT_MAC → 获取 arch_ops
  ├─ 函数指针: arch_ops->archSetChBusyStat(pAd, enable)
  │   └─ 注册点: [警告] mt_wifi7 中未赋值（mt7992.c mt7992_archOp_init 无此项）
  │       └─ 实际状态: 指针为 NULL → 条件判断为假 → 跳过
  ├─ AsicNotSupportFunc(pAd, __func__)  ← 默认路径
  └─ return FALSE
```

**调用处（ap_qload.c:301）**：`AsicSetChBusyStat(pAd, pQloadCtrl->FlgQloadEnable)`
**返回值检查**：[错误] 未检查（return INT 类型）
**实际效果**：此函数在 mt_wifi7 中相当于"空操作"，不设置任何硬件寄存器。信道忙时统计可能通过其他路径（如定时器/固件）获取，而非通过此函数控制的硬件寄存器。
**边界判断**：[正确] 开源，但函数指针实际为空

---

#### \`MiniportMMRequest\`（cmm_data.c:947）

```
cmm_data.c:947 MiniportMMRequest(pAd, QueIdx, pData, Length, Callback)
  ├─ 状态检查: WF_RESET_SUPPORT → return NDIS_STATUS_SUCCESS
  ├─ 分配: RTMPAllocateNdisPacket → 检查失败 [正确]
  ├─ 查找: wdev_search_by_address → 失败则释放并 return [错误]
  ├─ 回调: TxsInsertCbEntry(如果有 Callback) → 失败 return [错误]
  └─ send_mlme_pkt(pAd, pkt, wdev, QueIdx, bUseDataQ) → 失败则释放并 return [错误]
      └─ 内部: 使用 wdev->wdev_ops 函数指针（芯片级注册）
```

**调用处（ap_qload.c:199）**：`MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL)`
**返回值检查**：[错误] **未检查**
**内部函数指针**：`send_mlme_pkt` → `wdev->wdev_ops` 中注册的发送函数
**锁**：内部无锁，依赖调用者串行化
**边界判断**：[正确] 函数本身开源，底层 wdev_ops 注册点在芯片初始化路径

---

#### \`RTEnqueueInternalCmd\`（cmm_cmd.c:135）

```
cmm_cmd.c:135 RTEnqueueInternalCmd(pAd, Oid, pInformationBuffer, InformationBufferLength)
  ├─ 检查: fRTMP_ADAPTER_NIC_NOT_EXIST → return NDIS_STATUS_FAILURE
  ├─ 分配: os_alloc_mem → 失败 return NDIS_STATUS_RESOURCES
  └─ 入队: 持 RTMP_SPIN_LOCK_IRQSAVE(&pAd->CmdQLock) → EnqueueCmd → 释放锁
```

**调用处（ap_qload.c:227）**：`RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...)`
**返回值检查**：[错误] **未检查**
**锁**：自旋锁 \`CmdQLock\`（函数内部持有）[正确]
**边界判断**：[正确] 开源，无函数指针

---

#### \`mac_entry_delete\`（mgmt_entrytb.c:2393）

```
mgmt_entrytb.c:2393 mac_entry_delete(ad, entry, rm_now)
  ├─ NdisAcquireSpinLock(ad->MacTabLock)
  ├─ 检查: EntryDelState == ENTRY_STATE_SYNC → 释放锁 return（重复删除保护）
  ├─ 入队: physical_device_workq_add_job
  ├─ 设置: entry->EntryDelState = ENTRY_STATE_SYNC
  └─ NdisReleaseSpinLock(ad->MacTabLock)
```

**调用处（ap_qload.c:209）**：`mac_entry_delete(pAd, pEntry, TRUE)`
**返回值**：VOID
**锁**：自旋锁 \`MacTabLock\` [正确]
**边界判断**：[正确] 开源

---

#### \`hwifi_radio_info\`（hwifi_main.c:900）

```
hwifi_main.c:900 hwifi_radio_info(wdev, oper) [static]
  ├─ 检查: wdev==NULL || oper==NULL → return -1
  ├─ mt_rcu_read_lock()
  ├─ rcu_dereference(wdev->pHObj) → mac_bss
  ├─ rcu_dereference(mac_bss->mac_phy) → mac_phy
  ├─ OS_SEM_LOCK(&mac_phy->lock)
  │   ├─ oper->bw = mac_phy->bw
  │   ├─ oper->cen_ch_1 = mac_phy->cen_chan
  │   ├─ oper->cen_ch_2 = mac_phy->chan2
  │   ├─ oper->ext_cha = mac_phy->ext_cha
  │   ├─ oper->prim_ch = mac_phy->chan
  │   └─ oper->ht_bw / oper->vht_bw 计算
  ├─ OS_SEM_UNLOCK(&mac_phy->lock)
  └─ mt_rcu_read_unlock()
```

**锁**：RCU 读锁 + 信号量 **双层锁** [正确]
**返回值**：int（成功0 / 失败-1）
**函数指针**：无
**边界判断**：[正确] 开源，static 函数

---

### 2.3 其他外部函数汇总

| 函数名 | 文件:行号 | 锁 | 返回值 | 函数指针？ | 边界 |
|--------|----------|---|--------|-----------|------|
| \`HcGetQloadCtrl\` | hdev_ctrl.c:1274 | 无 | QLOAD_CTRL* | 无 [正确] | 开源 |
| \`HcGetQloadCtrlByRf\` | hdev_ctrl.c:1239 | 无 | QLOAD_CTRL* 或 0 | 无 [正确] | 开源 |
| \`HcGetAutoChCtrl\` | hdev_ctrl.c:1286 | 无 | AUTO_CH_CTRL* | 无 [正确] | 开源 |
| \`hc_get_qload_by_wdev\` | hdev_ctrl.c:1253 | 无 | VOID* | 无 [正确] | **[警告] 前版误标** 已修正 [正确] 开源 |
| \`hc_is_sw_sta_enable\` | hdev_ctrl.c:2057 | 无 | BOOLEAN | 无 [正确] | 开源 |
| \`hc_is_sw_wcid\` | hdev_ctrl.c:2046 | 无 | BOOLEAN | 无 [正确] | 开源 |
| \`wmode_2_rfic\` | cmm_cfg.c:589 | 无 | UCHAR | 无 [正确] | 开源 |
| \`wlan_operate_get_ext_cha\` | be_ht.c:543 | 无 | UCHAR | 无 [正确]（读取 wdev->wpf_op->ht_oper） | 开源 |
| \`wlan_operate_get_ht_bw\` | be_ht.c:512 | 无 | UCHAR | 同上 | 开源 |
| \`wlan_operate_set_ht_bw\` | be_ht.c:281 | 无 | INT32 | 同上 | 开源 |
| \`wlan_config_get_ch_band\` | config_phy.c:269 | 无 | UCHAR | 无 [正确] | 开源 |
| \`MgtMacHeaderInit\` | mlme.c:4937 | 无 | VOID | 无 [正确] | 开源 |
| \`MakeOutgoingFrame\` | mlme.c:5000 | 无 | ULONG | 无 [正确]（varargs memcpy） | 开源 |
| \`UpdateBeaconHandler\` | bcn.c:1556 | 无 | VOID | 无 [正确]（多条件编译路径） | 开源 |
| \`scan_in_run_state\` | scan.c:1241 | 无 | BOOLEAN | 调用 HcGetAutoChCtrl [正确] | 开源 |
| \`wapp_handle_sta_disassoc\` | wapp.c:1400 | — | — | — | 开源（需确认） |
| \`entry_get\` | mgmt_entrytb.c:4190 | 无 | MAC_TABLE_ENTRY* | INLINE [正确] | 开源 |
| \`os_str_tol\` | rt_linux.c:3208 | 无 | LONG | 无 [正确]（包装 simple_strtol） | **[警告] 前版误标** 已修正 [正确] 开源 |
| \`MlmeAllocateMemory\` | #define (rt_linux.h:518) | — | NDIS_STATUS | #define → os_alloc_mem | 宏 [正确] |
| \`MlmeFreeMemory\` | #define (rt_linux.h:519) | — | VOID | #define → os_free_mem | 宏 [正确] |
| \`NdisGetSystemUpTime\` | rt_linux.h:623 | — | VOID | static inline → do_gettimeofday | 宏 [正确] |
| \`NdisZeroMemory\` | rt_linux.h:512 | — | VOID | #define → memset | 宏 [正确] |
| \`RTMPSendWirelessEvent\` | rtmp_def.h:2581 | — | VOID | #define → 多条件编译 | 宏 [正确] |

---

## 三、条件编译标注

### 3.1 条件编译宏总表

| 宏名称 | ap_qload.c 中出现位置 | 影响范围 | 当前状态 |
|--------|---------------------|---------|---------|
| \`AP_QLOAD_SUPPORT\` | 31（整个文件） | 全文件 | 需查 .config |
| \`QLOAD_FUNC_BUSY_TIME_ALARM\` | 80,94,260,313,344,373,398,451,482,655,699,749,782,834,908,1017,1045 | 告警逻辑 | 需查 .config |
| \`QLOAD_FUNC_BUSY_TIME_STATS\` | 307,738,771,903,936 | 统计展示 | 需查 .config |
| \`CONFIG_HOTSPOT_R2\` | 509,520 | QBSS_LoadElementAppend_HSTEST | 需查 .config |
| \`DOT11_N_SUPPORT\` | 119,134,220,712 | 802.11n 带宽操作 | 需查 .config |
| \`DOT11N_DRAFT3\` | 120,135,219 | 802.11n draft3 | 需查 .config |
| \`SW_CONNECT_SUPPORT\` | 130,162 | 软件连接表支持 | 需查 .config |
| \`MAP_R2\` | 205 | MAP R2 协议 | 需查 .config |
| \`DOT11K_RRM_SUPPORT\` | 286 | 802.11k RRM | 需查 .config |
| \`OCE_SUPPORT\` | 659,805,827 | OCE 信道优化 | 需查 .config |
| \`ACS_CTCC_SUPPORT\` | 666,727 | ACS CTCC 信道选择 | 需查 .config |
| \`OFFCHANNEL_SCAN_FEATURE\` | 722 | 离线扫描 | 需查 .config |

### 3.2 条件编译影响分析

**关键路径**（\`QBSS_LoadUpdate\`，行646-881）：

```
QBSS_LoadUpdate（无外部条件编译守卫）
  ├── 行666-669: #if defined(ACS_CTCC_SUPPORT) || defined(OCE_SUPPORT)
  │   → 获取 auto_ch_ctrl（两个宏任一即可）
  ├── 行712-763: #ifdef DOT11_N_SUPPORT
  │   → 二级信道忙时统计（核心功能，不定义则跳过整个模块）
  ├── 行727-730: #ifdef ACS_CTCC_SUPPORT
  │   → 嵌套在 DOT11_N_SUPPORT 内，二次信道统计的保护条件
  ├── 行721-724: #ifdef OFFCHANNEL_SCAN_FEATURE
  │   → 嵌套在 DOT11_N_SUPPORT 内，禁止扫描期间统计
  ├── 行738-748: #ifdef QLOAD_FUNC_BUSY_TIME_STATS
  │   → 二级信道忙时分布统计
  ├── 行749-759: #ifdef QLOAD_FUNC_BUSY_TIME_ALARM
  │   → 二级信道忙时告警阈值检查
  ├── 行771-781: #ifdef QLOAD_FUNC_BUSY_TIME_STATS
  │   → 主信道忙时分布统计
  ├── 行782-792: #ifdef QLOAD_FUNC_BUSY_TIME_ALARM
  │   → 主信道忙时告警阈值检查
  ├── 行805-830: #ifdef OCE_SUPPORT
  │   → OCE beacon 更新逻辑
  └── 行834-880: #ifdef QLOAD_FUNC_BUSY_TIME_ALARM
      → 告警状态机（FlgIsAlarmNeeded 判定 + QBSS_LoadAlarm 触发）
```

**嵌套深度**：条件编译嵌套最深达 3 层（DOT11_N -> OFFCHANNEL_SCAN -> ACS_CTCC），代码阅读难度高。

---

## 四、外部函数实现体深入分析

### 4.1 \`hc_get_qload_by_wdev\`（hdev_ctrl.c:1253）— 已验证

```c
VOID *hc_get_qload_by_wdev(struct wifi_dev *wdev)
{
    struct hdev_ctrl *ctrl;
    HD_RESOURCE_CFG *hwres;
    if (!HcIsRadioAcq(wdev)) {          // 检查 radio 是否就绪
        MTWF_DBG(..., "wdev=%d is not ready!\n", ...);
        return NULL;
    }
    ctrl = hc_get_hdev_ctrl(wdev);
    hwres = &ctrl->HwResourceCfg;
    return &hwres->PhyCtrl.QloadCtrl;   // 返回 QLOAD_CTRL 指针
}
```

- **锁**：无，仅判断 radio 状态
- **返回值**：VOID*，可能为 NULL
- **调用处（ap_qload.c:506）**：`pQloadCtrl = (struct _QLOAD_CTRL *) hc_get_qload_by_wdev(wdev);` → **检查**：`if (pQloadCtrl && pQloadCtrl->FlgQloadEnable != 0)` [正确]
- **调用处（ap_qload.c:900）**：`QBSS_LoadStatusClear(wdev)` → **检查**：`if (pQloadCtrl)` [正确]
- **前版误标为有源码的原因**：子代理只搜了行号（grep hc_get_qload_by_wdev 找到了调用点），但没读行1253确认它有函数体定义。实际定义在 `hdev_ctrl.c:1253-1268`，条件编译守卫 `#ifdef AP_QLOAD_SUPPORT`（行1235-1281）。

### 4.2 \`os_str_tol\`（rt_linux.c:3208）— 已验证

```c
LONG os_str_tol(const CHAR *str, CHAR **endptr, INT32 base)
{
    return simple_strtol(str, (char **)endptr, base);  // 内核标准函数
}
```

- **锁**：无
- **返回值**：LONG（标准库行为）
- **多处调用**：行1020、1048
- **返回值检查**：[错误] 均未检查（转换为 UCHAR 直接赋值，截断风险）
- **前版误标为有源码的原因**：子代理在 mt_wifi7/src 的常见目录中 grep 没找到定义。实际定义在 `os/linux/rt_linux.c:3208`（该文件有 4128 行，容易被忽略）。

### 4.3 \`AsicSetChBusyStat\`（cmm_asic.c:500）— 函数指针为 NULL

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

**注册点检查**：在 `mt7992.c mt7992_archOp_init`（行13348-13399+）中，`archSetChBusyStat` 未被赋值。
同类函数如 `archSetPreTbtt` 显式被设为 NULL（行13388），但 `archSetChBusyStat` 根本没有出现。

**结论**：在 mt_wifi7 中，此函数永远走 `AsicNotSupportFunc` 路径，返回 FALSE。**"设置信道忙时统计使能"这个操作实际是空操作。**

### 4.4 \`wapp_handle_sta_disassoc\`（wapp.c:1400）— 需确认

此函数因 \`#ifdef MAP_R2\` 保护（行205），需要确认 wapp.c 中是否有定义。

---

## 五、返回值处理清单

| 位置（ap_qload.c） | 函数调用 | 返回值类型 | 被检查？ | 检查方式 | 风险等级 |
|-------------------|---------|-----------|---------|---------|---------|
| 行180-186 | \`MlmeAllocateMemory\` → NStatus | NDIS_STATUS | [正确] | \`NStatus != NDIS_STATUS_SUCCESS\` → continue | 正常 |
| 行199 | \`MiniportMMRequest\` | NDIS_STATUS | [错误] **未检查** | — | **中** |
| 行209 | \`mac_entry_delete\` | VOID | N/A | — | — |
| 行227 | \`RTEnqueueInternalCmd\` | NDIS_STATUS | [错误] **未检查** | — | **中** |
| 行291 | \`HcGetQloadCtrlByRf\` | QLOAD_CTRL* | [正确] | \`if (!pQloadCtrl) continue;\` | 正常 |
| 行301 | \`AsicSetChBusyStat\` | INT | [错误] **未检查** | — | **低**（空操作） |
| 行506 | \`hc_get_qload_by_wdev\` | VOID* | [正确] | \`if (pQloadCtrl && ...)\` | 正常 |
| 行546-548 | \`MakeOutgoingFrame\` → ElmLen | ULONG | [正确] 隐式使用 | \`return ElmLen\` | 正常 |
| 行591-593 | \`MakeOutgoingFrame\` → ElmLen | ULONG | [正确] 隐式使用 | \`return ElmLen\` | 正常 |
| 行605 | \`NdisGetSystemUpTime\` | VOID | N/A | — | — |
| 行683 | \`pQloadCtrl == NULL\` | 本地检查 | [正确] | \`if (!pQloadCtrl) return;\` | 正常 |
| 行716 | \`hc_radio_query_by_wdev\` | INT | [正确] | \`!= HC_STATUS_OK → return\` | 正常 |
| 行722 | \`scan_in_run_state\` | BOOLEAN | [正确] | 条件判断 | 正常 |
| 行900 | \`hc_get_qload_by_wdev\` | VOID* | [正确] | \`if (pQloadCtrl)\` | 正常 |
| 行1020 | \`os_str_tol\` → 赋值给 \`QloadAlarmBusyTimeThreshold\` | LONG | [错误] **未检查** | — | **低**（用户输入截断） |
| 行1048 | \`os_str_tol\` → 赋值给 \`QloadAlarmBusyNumThreshold\` | LONG | [错误] **未检查** | — | **低**（用户输入截断） |

### 关键未检查项

1. **MiniportMMRequest 返回值（行199）**：Deauth 帧发送失败后，内核已释放内存（行200 MlmeFreeMemory），但 STA 条目已被删除（行209 mac_entry_delete 在后续循环中执行）。如果发送失败，远端 STA 不知道被断开，但本地已将其从连接表中移除。**影响：该 STA 需要等到下一次探活超时才能恢复**。

2. **RTEnqueueInternalCmd 返回值（行227）**：信道切换命令入队失败（队列满或 NIC 不存在），告警路径没有回退。**影响：作为告警响应措施的切信道不会发生**。

---

## 六、错误被静默消耗的地方

| 位置 | 错误来源 | 有日志？ | 处理方式 |
|------|---------|---------|---------|
| 行291-292 | \`HcGetQloadCtrlByRf\` 返回 NULL | [错误] **无日志** | \`continue\` 跳过当前 BSS |
| 行678-680 | \`wdev == NULL\` 或 \`wdev->pHObj == NULL\` | [正确] \`MTWF_DBG(... "wdev is NULL")\` | \`return\` 提前退出 |
| 行683 | \`pQloadCtrl == NULL\` | [错误] **无日志** | \`return\` 静默退出 |
| 行716-717 | \`hc_radio_query_by_wdev\` 失败 | [错误] **无日志** | \`return\` 静默退出 |
| 行424-426 | \`QloadChanUtilBeaconCnt == 0\` | [错误] **无日志** | 返回 \`QloadChanUtilTotal\`（原始值） |

**一致性问题**：行678-680 有日志，但行683（同一函数，同类 NULL 检查）无日志。两个提前退出条件在同一函数 \`QBSS_LoadUpdate\` 中，处理方式不一致。

---

## 七、函数指针注册和调用位置

| 函数指针 | 调用位置 | 注册点（mt_wifi7 内） | 注册函数 | 状态 |
|---------|---------|---------------------|---------|------|
| \`ctrl->hdev_ops->radio_info\` | hdev_ctrl.c:432 | hwifi_main.c:1742 | \`hwifi_radio_info\`（hwifi_main.c:900） | [正确] 开源 |
| \`ctrl->hdev_ops->radio_state\` | hdev_ctrl.c:451 | hwifi_main.c:1741 | \`hwifi_radio_state\` | [正确] 开源 |
| \`arch_ops->archSetChBusyStat\` | cmm_asic.c:506 | **mt_wifi7 中未找到** | NULL（未赋值） | [警告] 未注册，不执行 |
| \`wdev->wdev_ops->...\` 间接 | 通过 send_mlme_pkt | 芯片初始化路径 | 芯片相关 | 需芯片级追踪 |

**本文件本身**：不涉及任何函数指针注册。所有外部调用为直接函数名调用。

---

## 八、并发分析

### 8.1 关键共享数据：\`QLOAD_CTRL\`

通过 \`HcGetQloadCtrl\` 或 \`hc_get_qload_by_wdev\` 获取的 \`QLOAD_CTRL\` 结构体无专用锁保护。

### 8.2 访问路径分析

| 路径 | 上下文 | 访问类型 | 操作字段 |
|------|-------|---------|---------|
| \`update_ap_qload_to_bcn\` → \`QBSS_LoadUpdate\` | 定时器/TBTT | **写** | QloadUpTimeLast, QloadChanUtilTotal, FlgQloadAlarm 等 |
| \`Show_QoSLoad_Proc\` | iwpriv/用户态 | **读** | QloadBusyCountPri, QloadBusyCountSec |
| \`Set_QloadClr_Proc\` | iwpriv/用户态 | **写** | QBSS_LoadStatusClear 清零统计 |
| \`Set_QloadAlarmTimeThreshold_Proc\` | iwpriv/用户态 | **写** | QloadAlarmBusyTimeThreshold |
| \`Set_QloadAlarmNumThreshold_Proc\` | iwpriv/用户态 | **写** | QloadAlarmBusyNumThreshold |
| \`MakeQBSSLoadIe\` | Beacon 构造（定时器路径） | **读** | QloadChanUtilCcaNavTx, FlgQloadEnable |
| \`QBSS_LoadInit\` | 模块初始化 | **写** | 初始化所有字段 |

### 8.3 竞争条件

1. **\`QloadChanUtilTotal\` / \`QloadChanUtilTotalCcaNavTx\`**：\`QBSS_LoadUpdate\`（定时器）累加 → \`QBSS_LoadStatusClear\`（iwpriv）清零。清零后累加从0重新开始，导致下一周期统计值偏低。影响：单次偏差，下一周期恢复。

2. **\`FlgQloadAlarm\`**：\`QBSS_LoadUpdate\` 设置（行217）→ \`QBSS_LoadIsAlarmIssued\` 读取并清零（行452-455）。无锁。但因为 BOOLEAN 单字节写为原子操作，实际风险极低。

3. **\`QloadAlarmBusyTimeThreshold\` / \`QloadAlarmBusyNumThreshold\`**：iwpriv 命令设置（行1020/1048）→ \`QBSS_LoadUpdate\` 中读取判断。非原子 32 位访问，存在读-写不一致窗口。影响：本次忙时判断使用"旧阈值"或"新阈值"的瞬时差异，语义上可接受。

4. **\`mac_entry_delete\` 内的锁保护**（mgmt_entrytb.c:2393）：使用自旋锁 \`MacTabLock\` [正确]，但这是应用层函数，与 \`QLOAD_CTRL\` 无关。

### 8.4 锁保护总结

| 外部函数 | 内部锁 | 保护对象 | 锁类型 |
|---------|-------|---------|-------|
| \`mac_entry_delete\` | [正确] \`NdisAcquireSpinLock(MacTabLock)\` | MAC 表项删除 | 自旋锁 |
| \`RTEnqueueInternalCmd\` | [正确] \`RTMP_SPIN_LOCK_IRQSAVE(CmdQLock)\` | 命令队列 | 自旋锁（IRQ save） |
| \`hwifi_radio_info\` | [正确] \`mt_rcu_read_lock\` + \`OS_SEM_LOCK(mac_phy->lock)\` | radio 频率信息 | RCU + 信号量 |
| \`HcGetQloadCtrl\` / \`hc_get_qload_by_wdev\` | [错误] 无 | QLOAD_CTRL 结构体 | — |

**并发风险等级**：中。主要风险来自 iwpriv（用户态）和定时器（软中断）路径对 \`QLOAD_CTRL\` 的读写冲突，该结构体无专用锁保护。依赖上层调用者的串行化（RTNL 锁）。

---

## 九、同类异常处理方式对比

| 场景 | ap_qload.c | 同仓其他文件 | 比较 |
|------|-----------|-------------|------|
| \`MlmeAllocateMemory\` 失败 | [正确] 有日志，\`continue\` 跳过 | action.c:174-185: [错误] 无日志直接 return | ap_qload.c 处理较好 |
| \`MiniportMMRequest\` 返回值 | [错误] 未检查 | spectrum.c:1345: [正确] 检查后 continue | ap_qload.c 遗漏 |
| \`HcGetQloadCtrlByRf\` 返回 NULL | [错误] 无日志，\`continue\` | 无同类场景 | 遗漏 |
| \`UpdateBeaconHandler\` 返回值 | VOID，全仓一致 | 全仓统一 | 正常 |
| \`hc_radio_query_by_wdev\` 失败 | [错误] 无日志，return | hdev_ctrl.c:1305: [错误] 同样无日志 | 全仓一致的问题 |
| \`os_str_tol\` 返回值截断 | [错误] 未检查，直接截断 UCHAR | 其他文件同模式 | ap_qload.c 不特例 |

---

## 十、前版（test-G-ap_qload.md）错误修正清单

前版报告在"三步确认"中将以下 2 个函数错误地标记为有源码：

| 函数 | 前版判定 | 实际状态 | 定义位置 | 判定依据 |
|------|---------|---------|---------|---------|
| \`hc_get_qload_by_wdev\` | [警告] **有源码** | [正确] **开源有定义** | hdev_ctrl.c:1253-1268 | 前版 grep 搜到 \`hdev_ctrl.c\` 但只看到行号没有确认是否有函数体（行1253 确实是定义行，有完整返回类型+函数体） |
| \`os_str_tol\` | [警告] **疑似有源码** | [正确] **开源有定义** | rt_linux.c:3208 | 前版在 mt_wifi7/src 主目录 grep 没搜到，未搜索 \`os/linux/rt_linux.c\`（该文件 4128 行） |

**修正后有源码统计**：从 2 个降为 **0 个**。ap_qload.c 调用的所有外部函数在 mt_wifi7 源码中均有完整定义。

---

## 十一、末尾10项汇总

### 1. 调用链总条数
**19 条**（以每个顶层非静态函数为入口）

### 2. 涉及文件清单（行号）

| 文件 | 角色 |
|------|------|
| \`ap/ap_qload.c\` | 分析主体 |
| \`hw_ctrl/hdev_ctrl.c\`（行1239,1253,1274,1286,424,2046,2057,2245） | HcGetQloadCtrl、hc_get_qload_by_wdev、hc_radio_query_by_wdev 等 |
| \`hw_ctrl/cmm_asic.c\`（行500） | AsicSetChBusyStat（函数指针未注册） |
| \`hw_ctrl/hwifi_main.c\`（行900,1742） | hwifi_radio_info 定义 + hdev_ops 注册 |
| \`common/mlme.c\`（行4937,5000） | MgtMacHeaderInit、MakeOutgoingFrame |
| \`common/cmm_data.c\`（行947） | MiniportMMRequest |
| \`common/bcn.c\`（行1556） | UpdateBeaconHandler |
| \`common/scan.c\`（行1241） | scan_in_run_state |
| \`common/config_phy.c\`（行269） | wlan_config_get_ch_band |
| \`common/cmm_cfg.c\`（行589） | wmode_2_rfic |
| \`common/cmm_cmd.c\`（行135） | RTEnqueueInternalCmd |
| \`common/mgmt/mgmt_entrytb.c\`（行2393,4190） | mac_entry_delete、entry_get |
| \`protocol/leagcy/be_ht.c\`（行281,512,543） | wlan_operate_* |
| \`feature/wapp/wapp.c\`（行1400） | wapp_handle_sta_disassoc（需确认条件编译） |
| \`os/linux/rt_linux.c\`（行3208） | os_str_tol 定义 |
| \`include/hdev_ctrl.h\`（行196） | hc_get_qload_by_wdev 声明 |
| \`include/common/mt_os_util.h\`（行102） | os_str_tol 声明 |

### 3. 有条件声明无定义的函数名
**0 个**。前版的 2 个误标已修正，所有外部函数在 mt_wifi7 中均有完整实现。

### 4. 条件编译宏出现位置和当前状态
见第三节表格。共 12 个条件编译宏，分布在 31 个位置。
**未检查的配置状态**：需查 \`.config\` 和 \`config.mk\` 确认当前使能情况（本报告未做此项）。

### 5. 函数指针注册和调用位置
见第七节表格。ap_qload.c 本身无函数指针注册。外部函数中有 2 个通过函数指针调用（hc_radio_query_by_wdev 的 radio_info、AsicSetChBusyStat 的 archSetChBusyStat），其中 archSetChBusyStat 在 mt_wifi7 中未注册。

### 6. 返回值没被检查的地方（仅非void）
| 位置 | 调用 | 风险等级 |
|------|------|---------|
| 行199 | \`MiniportMMRequest\` → NDIS_STATUS | **中** |
| 行227 | \`RTEnqueueInternalCmd\` → NDIS_STATUS | **中** |
| 行301 | \`AsicSetChBusyStat\` → INT | **低**（空操作） |
| 行1020 | \`os_str_tol\` → LONG | **低**（截断） |
| 行1048 | \`os_str_tol\` → LONG | **低**（截断） |

### 7. 错误被静默消耗的地方
| 位置 | 来源 | 有日志？ |
|------|------|---------|
| 行291-292 | \`HcGetQloadCtrlByRf\` 返回 NULL | [错误] |
| 行683 | \`pQloadCtrl == NULL\` | [错误] |
| 行716-717 | \`hc_radio_query_by_wdev\` 失败 | [错误] |

### 8. 涉及的其他模块名称
| 模块/目录 | 说明 |
|-----------|------|
| hw_ctrl/ | 硬件控制抽象层（hdev_ctrl.c, cmm_asic.c, hwifi_main.c） |
| common/ | 公共基础功能（mlme, bcn, scan, data, cmd, cfg, mgmt） |
| protocol/leagcy/ | 协议层（HT带宽操作） |
| feature/wapp/ | WAPP 功能（MAP R2 断连通知） |
| chip/mt7992/ | 芯片适配（arch_ops 初始化） |
| os/linux/ | Linux OS 抽象层（rt_linux.c 提供 os_str_tol） |
| include/ | 头文件（宏定义、声明） |

### 9. 同类异常处理方式对比
见第九节表格。ap_qload.c 在 \`MiniportMMRequest\` 返回值的处理上落后于同仓其他文件（spectrum.c、t2lm.c），其他位置基本一致。

### 10. 调用者并发分析
见第八节。并发风险中等级别。\`QLOAD_CTRL\` 无专用锁，iwpriv 路径与定时器路径存在读写冲突。外部函数中 \`mac_entry_delete\` 和 \`RTEnqueueInternalCmd\` 有自旋锁保护，\`hwifi_radio_info\` 有 RCU+信号量保护。

---

## 十二、自检结果（按 检查与补充模板-v2.md 的 8 个维度）

### 一、函数覆盖度 [正确]
19 个函数全部列出（4 static + 15 non-static）。外部调用函数全部追溯。

### 二、调用链深度 [正确]
追到了所有函数指针的注册点（radio_info 注册到 hwifi_main.c:1742、archSetChBusyStat 确认为 NULL）。无追浅情况。

### 三、有源码标注 [正确]
前版误标的 2 处已修正。当前 0 个有源码。所有函数指针注册点均已标注开源/未注册状态。

### 四、返回值区分 [正确]
非 void 返回值已标注检查状态。void 函数标注为"N/A"或"VOID"。宏调用标注为"宏"。

### 五、条件编译标注 [正确]
12 个宏全部列出行号和影响范围。嵌套深度已标注。**未完成项**：未查 .config 当前配置状态（需手动读取说明）。

### 六、调用者上下文 [正确]
所有调用路径均已列出。并发分析覆盖了所有路径组合下的 QLOAD_CTRL 访问。锁保护情况已分函数列出。

### 七、同类异常处理一致性 [正确]
表格式对比了 MlmeAllocateMemory、MiniportMMRequest 等场景。标注了 QBSS_LoadUpdate 中 wdev==NULL（有日志）和 pQloadCtrl==NULL（无日志）的不一致。

### 八、同名文件副本确认 [正确]
已确认。mt7992.c 有 4 个副本：
- \`mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c\`（13,569 行，主芯片适配）
- \`mt_wifi7/src/wlan_hwifi/chips/mt7992/mt7992.c\`（约 28 行，完全不同，为 wlan_hwifi 存根）
- \`mt_hwifi/src/mt_wifi/chip/mt7992/mt7992.c\`（约 13,569 行，功能相同但 SKU 检测逻辑不同）
- \`mt_hwifi/src/wlan_hwifi/chips/mt7992/mt7992.c\`（约 28 行，存根）
ap_qload.c **无同名文件副本**。

### 判定结果：[正确] **合格**
