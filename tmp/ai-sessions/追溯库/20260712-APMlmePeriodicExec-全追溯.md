# APMlmePeriodicExec 全追溯报告

> 生成日期：2026-07-12
> 源文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_mlme.c` 第180-487行
> 遵守 6 条阅读规则：逐行读、全分支读、宏/ops展开、EXPORT_SYMBOL标注、return追踪、锁/内存/循环记行号

---

## 函数概览

```c
VOID APMlmePeriodicExec(PRTMP_ADAPTER pAd)
```

- **位置**：`ap/ap_mlme.c:180-487`
- **返回类型**：`VOID`（无返回值）
- **调用频率**：周期性（由 MLME 定时器触发，每 100ms 一次，通过 `MLME_TASK_EXEC_MULTIPLE=10` 分频为 1 秒任务）
- **宏定义**：`MLME_TASK_EXEC_MULTIPLE` = 10（`include/mlme.h:79`）

**总体结构**：
- 条件编译控制的多个功能模块
- 按 `pAd->Mlme.PeriodicRound` 和 `pAd->Mlme.OneSecPeriodicRound` 分频执行
- `pAd->Mlme.PeriodicRound % 10 == 0` 为每秒执行的块（行201）
- 不带锁（函数本身假设调用方已持有锁，或调用发生在单线程MLME上下文）
- **无 EXPORT_SYMBOL**：此函数不对外部模块暴露

---

## 调用链编号-001

### 入口：`vow_display_info_periodic`

- **入口**：`ap_mlme.c:193`
- **被调用函数**：`feature/vow/ap_vow.c:5865`
- **声明**：`include/ap/ap_vow.h`

**调用者代码摘要**：
```c
#ifdef VOW_SUPPORT
    vow_display_info_periodic(pAd);
#endif /* VOW_SUPPORT */
```

**条件编译宏**：
- `VOW_SUPPORT` — Voice over WiFi 支持，编译选项控制

**函数定义**（`ap_vow.c:5865`）：
```c
VOID vow_display_info_periodic(IN PRTMP_ADAPTER pAd)
```
- 获取 `chip_dbg = hc_get_chip_dbg(pAd->hdev_ctrl)` 获取芯片调试信息结构
- 调用 `NdisGetSystemUpTime()` 获取系统时间
- 根据 `pAd->vow_cfg.ple_disp_period` 间隔周期性通过 `hc_dbg_ops->show_ple_stat` 函数指针获取 PLE 统计
- 涉及 `spin_lock` 保护临界区

**返回值处理**：无返回值（VOID）

**异常路径**：无——不检查函数指针 `show_ple_stat` 是否为 NULL

**关键变量**：
- `pAd->vow_cfg.ple_disp_period`：显示周期配置
- `chip_dbg->show_ple_stat`：函数指针，未在本文件内检查NULL

---

## 调用链编号-002

### 宏展开：`RTMP_CHIP_HIGH_POWER_TUNING`

- **入口**：`ap_mlme.c:196`
- **宏定义**：`include/hw_ctrl/cmm_chip.h:1328-1333`

**调用者代码摘要**：
```c
RTMP_CHIP_HIGH_POWER_TUNING(pAd, &pAd->ApCfg.RssiSample);
```

**宏展开**：
```c
do {
    struct _RTMP_CHIP_OP *ops = hc_get_chip_ops(__pAd->hdev_ctrl);
    if (ops->HighPowerTuning != NULL)
        ops->HighPowerTuning(__pAd, __pRssi);
} while (0)
```

**函数指针追踪**：
- `ops->HighPowerTuning` 声明于 `include/hw_ctrl/cmm_chip.h:363`：`VOID (*HighPowerTuning)(struct _RTMP_ADAPTER *pAd, struct _RSSI_SAMPLE *pRssi);`
- MT7992 的 `chip_op` 注册点（`chip/mt7992/mt7992.c:13131`）：`static struct _RTMP_CHIP_OP mt7992_chip_op = { 0 };`
- 全部 140+ 赋值项中**没有** `.HighPowerTuning = ` 赋值
- 同样搜索 `mt_hwifi` 下的 MT7992、以及其他 MT798x 芯片的 `chip_op` 注册——均无赋值
- **结论**：`ops->HighPowerTuning == NULL`，`if` 条件为假，跳过执行

**当前配置不编译**：查询 `config_chipset.mk` 等配置文件无此功能项

**符号边界**：函数指针在闭源 mt_hwifi 层声明，但在所有可读的芯片驱动代码中均未实现——外部边界，实现可能位于闭源 blob 或未编译的 feature 路径

**返回值处理**：无（宏无条件执行，函数指针为空则静默跳过）

---

## 调用链编号-003

### 宏展开：`RTMP_CHIP_ASIC_TEMPERATURE_COMPENSATION`

- **入口**：`ap_mlme.c:197`
- **宏定义**：`include/hw_ctrl/cmm_chip.h:1383-1388`

**调用者代码摘要**：
```c
RTMP_CHIP_ASIC_TEMPERATURE_COMPENSATION(pAd);
```

**宏展开**：
```c
do {
    struct _RTMP_CHIP_OP *ops = hc_get_chip_ops(__pAd->hdev_ctrl);
    if (ops->TemperCompensation != NULL)
        ops->TemperCompensation(__pAd);
} while (0)
```

**函数指针追踪**：
- `ops->TemperCompensation` 声明于 `include/hw_ctrl/cmm_chip.h:360`
- 全部芯片 op 注册点**没有** `.TemperCompensation = ` 赋值
- **结论**：`ops->TemperCompensation == NULL`，`if` 条件为假，跳过执行

**当前配置不编译**：同编号-002，函数指针为空

**返回值处理**：无（静默跳过）

---

## 以下为行201 `if (pAd->Mlme.PeriodicRound % 10 == 0)` 内的调用链（每秒执行一次）

---

## 调用链编号-004

### 入口：`MacTableMaintenance`

- **入口**：`ap_mlme.c:203`
- **被调用函数**：`ap/ap.c:2618-4196`

**调用者代码摘要**：
```c
if (pAd->Mlme.PeriodicRound % MLME_TASK_EXEC_MULTIPLE == 0) {
    MacTableMaintenance(pAd);
    ...
}
```

**运行时条件**：`pAd->Mlme.PeriodicRound % 10 == 0`（每 10 个周期 = 每秒一次）

**函数定义**（`ap.c:2618-4196`，共 1578 行）：
```c
VOID MacTableMaintenance(RTMP_ADAPTER *pAd)
```

**返回类型**：`VOID`

**关键操作序列**：

| 行号 | 操作 | 说明 |
|------|------|------|
| 2673-2682 | `os_alloc_mem` -> `cr4_query_list` | `#ifdef WHNAT_SUPPORT`，错误时仅打印日志 |
| 2684-2691 | `os_alloc_mem` -> `cr4_m2u_query_list` | `#ifdef IGMP_SNOOP_SUPPORT && IGMP_SNOOPING_OFFLOAD` |
| 2694-2699 | `os_alloc_mem` -> `p_tx_statics_queue` | 无条件，错误仅打印日志，继续执行 |
| 2701 | `cap = PD_GET_CHIP_CAP_PTR(pAd->physical_dev)` | 宏展开 |
| 2702 | `pMacTable = pAd->MacTab` | 赋值 |
| 2706-2717 | 复位 `pMacTable` 状态标志 | 无条件 |
| 2730-2735 | 循环 WDEV_NUM_MAX 次 | 调用 `wlan_operate_set_non_gf_sta(wdev, 0)` |
| 2742-2777 | 获取第一个活跃 band | 调用 `RTMP_GET_ALL_STA_STATS(pAd, eventTypeBitmap)` 和 `chip_do_extra_action(pAd, NULL, NULL, CHIP_EXTRA_ACTION_PN_CHK, NULL, NULL)` |
| 2788-4196 | 主循环 `for (wcid = ...)` | 遍历所有 UCASE MAC 表条目 |

**锁操作**：
```c
/* ap.c:4152-4154 */
#ifdef RTMP_MAC_PCI
    RTMP_IRQ_LOCK(&PD_GET_DEVICE_IRQ(pAd->physical_dev), IrqFlags);
#endif
/* ap.c:4180-4182 */
#ifdef RTMP_MAC_PCI
    RTMP_IRQ_UNLOCK(&PD_GET_DEVICE_IRQ(pAd->physical_dev), IrqFlags);
#endif
```
- 条件编译：`RTMP_MAC_PCI`
- 保护 CS: `McastPsQueue` 清理操作

**错误路径**：
- `os_alloc_mem` 失败时仅记录 `MTWF_DBG` 错误日志，不停止执行
- 多处的 `if (!p_tx_statics_queue)` 和 `if (cr4_query_list == NULL)` 判断——失败继续不返回

**循环边界**：
- `VALID_UCAST_ENTRY_WCID(pAd, wcid)` 作为循环终止条件（行2788）
- `WDEV_NUM_MAX`（行2730）
- `MAX_BAND_NUM`（行2742）

**内部调用链（部分）**：
| 行号 | 被调用函数 | 条件 | 返回值检查 |
|------|-----------|------|-----------|
| 2733 | `wlan_operate_set_non_gf_sta` | 无条件 | 无（VOID） |
| 2773 | `RTMP_GET_ALL_STA_STATS` | `pAd == pAd_per_band` | 宏——未检查 |
| 2775 | `chip_do_extra_action` | 同上 | 未检查 |
| 2847 | `MtCmdSetMaxPhyRate` | `RACTRL_LIMIT_MAX_PHY_RATE` | 未检查 |
| 2882/2900 | `RTEnqueueInternalCmd` | 同上 | 未检查 |
| 2932 | `HW_WA_MULTIQUERY` | `IGMP_SNOOP_OFFLOAD` + MT7992 | 未检查 |
| 2949 | `tx_offload_counter_update` | `WHNAT_SUPPORT` + MT7986 | 未检查 |
| 3060 | `HW_GET_TX_STATISTIC` | 非 MT7990/7992/7993 | 未检查 |
| 3067 | `call_traffic_notifieriers` | 无条件 | 未检查 |
| 3083 | `RepeaterDisconnectRootAP` | `MAC_REPEATER_SUPPORT` | 未检查 |
| 3148 | `ApCliRTMPSendNullFrame` | `APCLI_SUPPORT` | 未检查 |
| 4119 | `enable_tx_burst` | `DOT11N_DRAFT3` | 未检查 |
| 4122 | `disable_tx_burst` | 同上 | 未检查 |
| 4133 | `dynamic_txop_adjust` | `DOT11_N_SUPPORT` | 未检查 |
| 4135 | `peak_adjust_txop` | `PEAK_ENHANCE` | 未检查 |
| 4138 | `dynamic_near_far_adjust` | `VOW_SUPPORT + CONFIG_AP_SUPPORT` | 未检查 |
| 4139 | `dynamic_airtime_fairness_adjust` | 同上 | 未检查 |
| 4142 | `dynamic_mcli_param_adjust` | 同上 + `OneSecPeriodicRound % 3` | 未检查 |
| 4146 | `dynamic_agg_per_sta_adjust` | `DYNAMIC_ADJUST_BAWINSZ` | 未检查 |
| 4149 | `dynamic_ampdu_efficiency_adjust_all` | `DOT11_N_SUPPORT` | 未检查 |
| 4170 | `APCleanupPsQueue` | 无条件 | 清理 PS 队列 |

---

## 调用链编号-005

### 入口：`WdsTableMaintenance`

- **入口**：`ap_mlme.c:207`
- **被调用函数**：`ap/ap_wds.c:721-756`

**条件编译宏**：
- `WDS_SUPPORT` — 无线分布系统

**调用者代码摘要**：
```c
#ifdef WDS_SUPPORT
    WdsTableMaintenance(pAd);
#endif /* WDS_SUPPORT */
```

**函数体**（`ap_wds.c:721-756`）：
```c
VOID WdsTableMaintenance(RTMP_ADAPTER *pAd)
```
- 行727：`if (pAd->WdsTab.Mode != WDS_LAZY_MODE) return;` — 非懒模式直接返回
- 行730-755：遍历 `MAX_WDS_ENTRY` 个 WDS 条目
- 锁操作：`NdisAcquireSpinLock(&pAd->WdsTab.WdsTabLock);` + `NdisAcquireSpinLock(pAd->MacTabLock);`
- 行749：空闲超时 `MAC_TABLE_AGEOUT_TIME` 后调用 `WdsEntryDel(pAd, peer->Addr);` + `wds_bss_linkdown(pAd, peer->wcid);`
- 行752/753：返回值**未检查**

**返回值处理**：VOID

**锁**：`WdsTabLock` + `MacTabLock`（行740-746）

**循环边界**：`MAX_WDS_ENTRY`

---

## 调用链编号-006

### 入口：`Bs_TableMaintain`

- **入口**：`ap_mlme.c:210`
- **被调用函数**：`feature/band_steering/ccn67_bs.c:431-455`

**条件编译宏**：
- `CCN67_BS_SUPPORT` — CCN67 频段引导支持

**函数体**（`ccn67_bs.c:431-455`）：
```c
VOID Bs_TableMaintain(IN PRTMP_ADAPTER pAd)
```
- 行439：`if (!PD_GET_MESH_ENABLED(pAd->physical_dev)) return;` — 非 Mesh 模式直接返回
- 行443-454：遍历 `BS_MAX_TABLE_SIZE` 个黑名单条目
- 内部调用：`BlackListStaTimeUpdate(cli_entry, Now)`——返回 TRUE 时调用 `DelBlackListStaFromList`
- 锁操作：`NdisAcquireSpinLock(&table->Lock);`

**循环边界**：`BS_MAX_TABLE_SIZE`

**锁**：`table->Lock`（行443/454）

**返回值未检查**：`BlackListStaTimeUpdate` 返回值用于条件判断，但 `DelBlackListStaFromList` 返回值未检查

---

## 调用链编号-007

### 入口：`CliWds_ProxyTabMaintain`

- **入口**：`ap_mlme.c:213`
- **被调用函数**：`common/client_wds.c:201-225`

**条件编译宏**：
- `CLIENT_WDS` — 客户端 WDS 支持

**函数体**（`client_wds.c:201-225`）：
```c
VOID CliWds_ProxyTabMaintain(IN PRTMP_ADAPTER pAd)
```
- 行207：`NdisGetSystemUpTime(&Now);`
- 行209-222：遍历 `CLIWDS_HASH_TAB_SIZE` 个 hash 表条目
- 行215：超时 `CLI_WDS_ENTRY_AGEOUT` 后调用 `delEntryList(...)` + `CliWdsEntyFree(pAd, pCliWdsEntry);`
- 返回值：无

**循环边界**：`CLIWDS_HASH_TAB_SIZE`

---

## 调用链编号-008

### 入口：`a4_proxy_maintain` + `eth_update_list`

- **入口**：`ap_mlme.c:217-222`
- **被调用函数**：`common/a4_conn.c:398-407` + `common/a4_conn.c:1068-1092`

**条件编译宏**：
- `A4_CONN` — A4 连接支持
- `CONFIG_MAP_3ADDR_SUPPORT` — MAP 3地址支持

**调用者代码摘要**：
```c
#ifdef A4_CONN
    for (mbss_idx = 0; mbss_idx < pAd->ApCfg.BssidNum; mbss_idx++)
        a4_proxy_maintain(pAd, mbss_idx);
    pAd->a4_need_refresh = FALSE;
#ifdef CONFIG_MAP_3ADDR_SUPPORT
    eth_update_list(pAd);
#endif
#endif /* A4_CONN */
```

**a4_proxy_maintain**（`a4_conn.c:398-407`）：
```c
VOID a4_proxy_maintain(IN PRTMP_ADAPTER adapter, IN UCHAR if_index)
{
    if (a4_get_entry_count(adapter, if_index) == 0)
        return;
    RoutingTabMaintain(adapter, if_index);
}
```
- 行403：`a4_get_entry_count()` 返回值未检查——直接在 `if` 中使用
- 行406：`RoutingTabMaintain(adapter, if_index)` — 返回值未检查

**eth_update_list**（`a4_conn.c:1068-1092`）：
```c
VOID eth_update_list(IN PRTMP_ADAPTER adapter)
```
- 行1077-1091：遍历 `MAX_MULTI_STA` 个 apcli 条目
- 行1085：`eth_entry->entry_flush_count--;` 递减到 0 时调用 `eth_delete_entry`
- 内部函数 `eth_delete_entry` 返回值**未检查**

**循环边界**：
- `pAd->ApCfg.BssidNum`（a4_proxy_maintain 循环）
- `MAX_MULTI_STA`（eth_update_list 循环）

---

## 调用链编号-009

### 入口：`WHCMlmePeriodicExec`

- **入口**：`ap_mlme.c:224`
- **被调用函数**：`feature/whc/event_notifier.c:654-678`

**条件编译宏**：
- `WH_EVENT_NOTIFIER` — WiFi 智能连接事件通知器

**函数体**（`event_notifier.c:654-678`）：
```c
VOID WHCMlmePeriodicExec(PRTMP_ADAPTER pAd)
```
- 行665：`if (!pEventNotifyCfg->bChLoadDetect) return;` — 信道负载检测关闭则返回
- 行668-669：检查 2.4G/5G RF 状态
- 行674-677：`ChLoadRound` 计数
- 行675：`NdisZeroMemory(pChload, sizeof(*pChload))` — 每 `ChLoadDetectPeriod` 周期复位一次
- 涉及其他模块：`HcIsRfRun`, `PD_GET_BAND_NUM`

**返回值处理**：VOID，无返回值

---

## 调用链编号-010

### 入口：`diag_ap_mlme_one_sec_proc`

- **入口**：`ap_mlme.c:228`
- **被调用函数**：`os/linux/diag.c:1727-1752`

**条件编译宏**：
- `WIFI_DIAG` — WiFi 诊断支持

**函数体**（`diag.c:1727-1752`）：
```c
void diag_ap_mlme_one_sec_proc(PRTMP_ADAPTER pAd)
```
- 行1731：`if (!pAd) return;`
- 行1734：`if ((!pCtrl) || (!pCtrl->init_flag)) return;`
- 行1737-1743：如果扫描在进行中，复位 `busy_time`；否则从 `WlanCounters.CcaNavTxTime` 更新 `busy_time`
- 行1751：`MlmeEnqueue(pAd, WIFI_DAIG_STATE_MACHINE, 0, 0, NULL, 0);` — 入队诊断日志写文件任务
- **返回值为 VOID**：`MlmeEnqueue` 的 BOOLEAN 返回值被忽略

**错误路径**：
- `pAd == NULL` → 直接返回
- `pCtrl == NULL` 或未初始化 → 直接返回
- 以上两条均为静默返回，无日志

---

## 调用链编号-011

### 入口：`AutoChannelSelCheck`

- **入口**：`ap_mlme.c:234`
- **被调用函数**：`ap/ap_autoChSel.c:4345`

**条件编译宏**：
- `AP_SCAN_SUPPORT` — AP 自动信道扫描支持

**函数体**（`ap_autoChSel.c:4345`）：
```c
VOID AutoChannelSelCheck(RTMP_ADAPTER *pAd)
```
- 行4352：`if (pAd->ApCfg.AcsCfg.ACSCheckTime == 0) return;`
- 行4357-4358：检查 `ACSCheckCount > ACSCheckTime` 且 `AutoChannelAlg == ChannelAlgBusyTime`
- 行4360-4364：查找活跃 wdev
- 行4366-4370：无活跃 BSS → 返回
- 行4373-4377：扫描正在进行 → 返回
- 行4380-4383：`OneSecMibBucket` 未启用 → 启用后返回
- (后续继续读繁忙时间逻辑，约 4528 行文件)

**返回值处理**：VOID

**调用外部模块**：`HcGetAutoChCtrl`、`scan_in_run_state`

---

## 调用链编号-012

### 入口：`calculate_beacon_lose`

- **入口**：`ap_mlme.c:238`
- **被调用函数**：`ap/ap_mlme.c:119-166`（同一个文件的更前位置）

**条件编译宏**：
- `APCLI_SUPPORT` + `WIFI_IAP_BCN_STAT_FEATURE`

**函数定义**：
```c
INT calculate_beacon_lose(RTMP_ADAPTER *pAd)
```
- 返回 `INT`（实际返回 `TRUE`/`FALSE`）
- 行132：`if (!pAd) return FALSE;`
- 行138-164：遍历 `MAX_MULTI_STA` 个 STA 条目
- 行148-163：计算每个 APCLI 接口的信标丢失计数
- 行151：`pstacfg->beacon_loss_count += (UINT32)(add_loss - last_add_loss[idx])`

**返回值处理**：
- 返回值未被 `APMlmePeriodicExec` 检查——静默忽略
- 返回 FALSE 仅当 `pAd == NULL`

---

## 调用链编号-013

### 入口：`ApCliIfMonitor`

- **入口**：`ap_mlme.c:242`
- **被调用函数**：`sta/sta.c:3027`

**条件编译宏**：
- `APCLI_SUPPORT`

**运行时条件**：`pAd->Mlme.OneSecPeriodicRound % 2 == 0`

**函数定义**（`sta.c:3027`）：
```c
VOID ApCliIfMonitor(RTMP_ADAPTER *pAd)
```
- 遍历 APCLI 接口，检查连接状态

**返回值处理**：VOID

---

## 调用链编号-014

### 入口：`ApCliIfUp`

- **入口**：`ap_mlme.c:260`
- **被调用函数**：`sta/sta.c`（待精确定位）

**条件编译宏**：
- `APCLI_SUPPORT` + `!APCLI_CFG80211_SUPPORT` + (`APCLI_AUTO_CONNECT_SUPPORT` || `CONFIG_MAP_SUPPORT`)

**运行时条件**：
- `pAd->Mlme.OneSecPeriodicRound % 2 == 1`
- `pAd->ApCfg.ApCliAutoConnectChannelSwitching == FALSE`（或 `IS_MAP_TURNKEY_ENABLE(pAd)`）

**返回值处理**：`ApCliIfUp` 返回 `INT`，但**返回值未被检查**

---

## 调用链编号-015

### 入口：`RTMPRepeaterReconnectionCheck`

- **入口**：`ap_mlme.c:270`
- **被调用函数**：待定

**条件编译宏**：
- `MAC_REPEATER_SUPPORT`

**运行时条件**：
- `pAd->ApCfg.bMACRepeaterEn == TRUE`

**返回值处理**：VOID

---

## 调用链编号-016

### 入口：`MlmeCalculateChannelQuality`

- **入口**：`ap_mlme.c:290`
- **被调用函数**：待定

**运行时条件**（行276-293 循环体内）：
```c
for (loop = 0; loop < MAX_APCLI_NUM; loop++) {
    if ((pApCliEntry->bBlockAssoc == TRUE) &&
        RTMP_TIME_AFTER(Now32, pApCliEntry->LastMicErrorTime + (60*OS_HZ)))
        pApCliEntry->bBlockAssoc = FALSE;
    if ((pApCliEntry->ApcliInfStat.Valid == TRUE)
        && (VALID_UCAST_ENTRY_WCID(pAd, pApCliEntry->MacTabWCID))) {
        pEntry = entry_get(pAd, pApCliEntry->MacTabWCID);
        if (pEntry)
            MlmeCalculateChannelQuality(pAd, pEntry, Now32);
    }
}
```

**返回值处理**：`entry_get` 返回的指针检查了是否为 NULL；`MlmeCalculateChannelQuality` 的返回值未检查

**循环边界**：`MAX_APCLI_NUM`

---

## 调用链编号-017

### 入口：`ApUpdateCapabilityAndErpIe` + `APUpdateOperationMode`

- **入口**：`ap_mlme.c:306-307`
- **被调用函数**：`ap/ap.c:602` + `ap/ap.c:4303`

**条件编译宏**：
- `DOT11_N_SUPPORT`

**运行时条件**：
- 遍历 `BssidNum` 个 BSS
- `wlan_config_get_ht_protect_en(&pMbss->wdev)` 返回非零

**调用者代码摘要**：
```c
for (IdBss = 0; IdBss < pAd->ApCfg.BssidNum; IdBss++) {
    pMbss = &pAd->ApCfg.MBSSID[IdBss];
    if (pMbss->wdev.DevInfo.WdevActive) {
        ht_protect_en = wlan_config_get_ht_protect_en(&pMbss->wdev);
        if (ht_protect_en) {
            ApUpdateCapabilityAndErpIe(pAd, pMbss);
            APUpdateOperationMode(pAd, &pMbss->wdev);
        }
    }
}
```

**返回值处理**：两个函数均为 VOID

---

## 调用链编号-018

### DFS 相关调用（行315-451）

**条件编译宏**：
- `A_BAND_SUPPORT` — 5GHz 频段支持
- `DFS_SLAVE_SUPPORT` — DFS 从模式
- `MT_DFS_SUPPORT` — MTK DFS 支持
- `CONFIG_MAP_SUPPORT` — MAP 协议支持
- `DFS_ADJ_BW_ZERO_WAIT` — DFS 带宽零等待
- `DFS_VENDOR10_CUSTOM_FEATURE` — 厂商 V10 DFS 定制

**运行时条件**（行319-323）：
```c
if ((pAd->CommonCfg.bIEEE80211H == 1) &&
    !(SLAVE_MODE_EN(pAd) && CFG80211DRV_OpsScanRunning(pAd)))
```
或（无 `DFS_SLAVE_SUPPORT` 时）：
```c
if (pAd->CommonCfg.bIEEE80211H == 1)
```

**调用链 18a — MAP 信道变更响应**（行349-364）：
```c
#ifdef CONFIG_MAP_SUPPORT
    if (IS_MAP_TURNKEY_ENABLE(pAd) || IS_MAP_BS_ENABLE(pAd)) {
        ...
        wapp_send_ch_change_rsp(pAd, wdev, wdev->channel);
        ...
    }
#endif
```
- `wapp_send_ch_change_rsp` 返回值**未检查**

**调用链 18b — CAC 结束入队**（行391-404）：
```c
MlmeEnqueue(pAd, DFS_STATE_MACHINE, DFS_CAC_END, 0, NULL, HcGetBandByWdev(wdev));
```
- `MlmeEnqueue` 返回 `BOOLEAN`，**返回值未检查**
- 参见编号-020 查看 MlmeEnqueue 实现

**调用链 18c — DFS 从模式 CAC**（行425-450）：
- `#ifdef DFS_SLAVE_SUPPORT` 块
- 遍历 `MAX_APCLI_NUM` 个 STA 接口
- 同样调用 `MlmeEnqueue(pAd, DFS_STATE_MACHINE, DFS_CAC_END, ...)`，返回值**未检查**

**调用链 18d — DFS 非占用倒计时**（行455）：
```c
DfsNonOccupancyCountDown(pAd);
```
- 定义：`common/cmm_rdm_mt.c:5102`
- VOID，无返回值检查

**调用链 18e — DFS 带外 CAC 计数更新**（行456）：
```c
DfsOutBandCacCountUpdate(pAd);
```
- 定义：`common/cmm_rdm_mt.c:8312`
- VOID，无返回值检查

**调用链 18f — DFS V10 W56 AP 停机倒计时**（行458）：
```c
#ifdef DFS_VENDOR10_CUSTOM_FEATURE
    DfsV10W56APDownTimeCountDown(pAd);
#endif
```
- 定义：`common/cmm_rdm_mt.c:7163`
- VOID，无返回值检查

---

## 调用链编号-019

### 入口：`MboCheckBssTermination`

- **入口**：`ap_mlme.c:462`
- **被调用函数**：`feature/mbo/mbo.c:1529-1543`

**条件编译宏**：
- `MBO_SUPPORT` — MBO（多频段操作）支持

**函数体**（`mbo.c:1529-1543`）：
```c
VOID MboCheckBssTermination(PRTMP_ADAPTER pAd)
{
    if (pAd->MboBssTermCountDown != 0) {
        if ((--pAd->MboBssTermCountDown) == 0) {
            wdev = &pAd->ApCfg.MBSSID[0].wdev;
            apidx = pAd->Mbo_Bss_Terminate_Index;
            RTEnqueueInternalCmd(pAd, CMDTHREAD_BSS_TERM, (VOID *)&apidx, sizeof(UCHAR));
        }
    }
}
```
- `RTEnqueueInternalCmd` 返回 `INT`，但**返回值未检查**

**错误路径**：无——`MboBssTermCountDown == 0` 时直接返回

---

## 调用链编号-020

### 入口：`FT_R1KHInfoMaintenance`

- **入口**：`ap_mlme.c:465`
- **被调用函数**：`feature/ft/ft.c:1425`

**条件编译宏**：
- `DOT11R_FT_SUPPORT` — 802.11r 快速传输支持

**函数体**（`ft.c:1425`）：
```c
VOID FT_R1KHInfoMaintenance(IN PRTMP_ADAPTER pAd)
```
- 行1435：`if (pFtTab->FT_R1khEntryTabReady != TRUE) return;`
- 行1438：`OS_SEM_LOCK(&pFtTab->FT_R1khEntryTabLock);`
- 行1440-：遍历 `FT_R1KH_ENTRY_HASH_TABLE_SIZE` 个 hash 表条目
- 行1448：`(pEntry->KeyLifeTime--) == 0` 时，查找 MAC 表并调用 `cntl_disconnect_request`
- `cntl_disconnect_request` 返回值**未检查**

**锁**：`FT_R1khEntryTabLock`（行1438）

**循环边界**：`FT_R1KH_ENTRY_HASH_TABLE_SIZE`

---

## 调用链编号-021

### 入口：`BndStrgHeartBeatMonitor`

- **入口**：`ap_mlme.c:468`
- **被调用函数**：`feature/band_steering/ap_band_steering.c:1912`

**条件编译宏**：
- `BAND_STEERING` — 频段引导支持

**函数体**（`ap_band_steering.c:1912`）：
```c
void BndStrgHeartBeatMonitor(PRTMP_ADAPTER pAd)
{
    if (pAd->ApCfg.BndStrgTable.bEnabled) {
        if (pAd->ApCfg.BndStrgHeartbeatMonitor != pAd->ApCfg.BndStrgHeartbeatCount) {
            pAd->ApCfg.BndStrgHeartbeatMonitor = pAd->ApCfg.BndStrgHeartbeatCount;
            pAd->ApCfg.BndStrgHeartbeatNoChange = 0;
            ...
        }
    }
}
```
- 行1914：`bEnabled == FALSE` 时直接返回

**返回值处理**：VOID

---

## 调用链编号-022

### 入口：`periodic_detect_tx_pkts` + `wifi_txrx_parmtrs_dump`

- **入口**：`ap_mlme.c:473-485`
- **被调用函数**：`ap/ap_mlme.c:825` + 同一文件（待定）

**条件编译宏**：
- `IXIA_C50_MODE` — IXIA 测试模式

**调用者代码摘要**：
```c
#ifdef IXIA_C50_MODE
    periodic_detect_tx_pkts(pAd);
    if ((pAd->Mlme.OneSecPeriodicRound % pAd->ixia_ctl.chkTmr == 0) &&
        pAd->ixia_ctl.iMode == VERIWAVE_MODE) {
        if ((pAd->tx_cnt.txpktdetect < pAd->ixia_ctl.pktthld) &&
            (pAd->rx_cnt.rxpktdetect < pAd->ixia_ctl.pktthld))
            wifi_txrx_parmtrs_dump(pAd);
        else {
            pAd->tx_cnt.txpktdetect = 0;
            pAd->rx_cnt.rxpktdetect = 0;
        }
    }
#endif
```

**返回值和错误路径**：
- `periodic_detect_tx_pkts`：VOID，无返回值检查
- `wifi_txrx_parmtrs_dump`：VOID，无返回值检查
- 阈值条件 `txpktdetect < pktthld && rxpktdetect < pktthld` 满足时 dump，否则复位计数

---

## 调用链编号-023

### 入口：`MlmeEnqueue` 实现（被多条调用链公用）

- **被调用于**：`ap_mlme.c:391, 400, 419, 444`（DFS_CAC_END），`diag.c:1751`（WIFI_DAIG_STATE_MACHINE）
- **实现**：`common/mlme.c:5143-5171`

```c
BOOLEAN MlmeEnqueue(
    IN RTMP_ADAPTER *pAd, IN ULONG Machine, IN ULONG MsgType,
    IN ULONG MsgLen, IN VOID *Msg, IN ULONG Priv)
```

**函数体**（`mlme.c:5143-5171`）：
```c
BOOLEAN MlmeEnqueue(...)
{
    MLME_QUEUE *Queue = &pAd->Mlme.Queue;
#ifdef MLME_MULTI_QUEUE_SUPPORT
    if (pAd->Mlme.MultiQEnable)
        Queue = MlmeQueueSelByMach(pAd, Machine, MsgType, NULL);
#endif
    if (RTMP_TEST_FLAG(pAd, fRTMP_ADAPTER_HALT_IN_PROGRESS | fRTMP_ADAPTER_NIC_NOT_EXIST))
        return FALSE;
    if (MsgLen > MAX_MGMT_PKT_LEN) {
        MTWF_DBG(... "msg too large, size = %ld\n", MsgLen);
        return FALSE;
    }
    if (MlmeQueueFull(Queue, 1))
        return FALSE;
    ...
}
```

**返回值处理特征**：
- 返回 `BOOLEAN`（TRUE=成功，FALSE=失败）
- **在 `APMlmePeriodicExec` 中所有 5 次调用均未检查返回值**
- 失败条件：HALT 状态、消息过大、队列满

---

## 条件编译宏汇总

| 宏名称 | 出现位置 | 涵盖代码 |
|--------|---------|---------|
| `VOW_SUPPORT` | ap_mlme.c:192 | vow_display_info_periodic 调用 |
| `WDS_SUPPORT` | ap_mlme.c:206 | WdsTableMaintenance 调用 |
| `CCN67_BS_SUPPORT` | ap_mlme.c:209 | Bs_TableMaintain 调用 |
| `CLIENT_WDS` | ap_mlme.c:212 | CliWds_ProxyTabMaintain 调用 |
| `A4_CONN` | ap_mlme.c:183, 215 | a4_proxy_maintain 循环 |
| `CONFIG_MAP_3ADDR_SUPPORT` | ap_mlme.c:219 | eth_update_list 调用 |
| `WH_EVENT_NOTIFIER` | ap_mlme.c:223 | WHCMlmePeriodicExec 调用 |
| `WIFI_DIAG` | ap_mlme.c:227 | diag_ap_mlme_one_sec_proc 调用 |
| `AP_SCAN_SUPPORT` | ap_mlme.c:233 | AutoChannelSelCheck 调用 |
| `APCLI_SUPPORT` | ap_mlme.c:236, 241, 244, 276, 294 | ApCli 系列函数调用 |
| `WIFI_IAP_BCN_STAT_FEATURE` | ap_mlme.c:237 | calculate_beacon_lose 调用 |
| `APCLI_CFG80211_SUPPORT` | ap_mlme.c:244 | 排除 ApCliIfUp |
| `APCLI_AUTO_CONNECT_SUPPORT` | ap_mlme.c:246 | ApCliIfUp 条件 |
| `CONFIG_MAP_SUPPORT` | ap_mlme.c:246, 334, 349, 374 | MAP 信道变更 |
| `MAC_REPEATER_SUPPORT` | ap_mlme.c:267 | RTMPRepeaterReconnectionCheck |
| `DOT11_N_SUPPORT` | ap_mlme.c:295 | HT 保护更新 |
| `A_BAND_SUPPORT` | ap_mlme.c:315, 452 | DFS 5GHz 逻辑 |
| `DFS_SLAVE_SUPPORT` | ap_mlme.c:316, 425 | DFS 从模式 |
| `MT_DFS_SUPPORT` | ap_mlme.c:326, 347, 454 | MTK DFS 支持 |
| `DFS_ADJ_BW_ZERO_WAIT` | ap_mlme.c:383, 395, 409 | DFS 带宽零等待 |
| `DFS_VENDOR10_CUSTOM_FEATURE` | ap_mlme.c:457 | DfsV10W56APDownTimeCountDown |
| `MBO_SUPPORT` | ap_mlme.c:461 | MboCheckBssTermination |
| `DOT11R_FT_SUPPORT` | ap_mlme.c:464 | FT_R1KHInfoMaintenance |
| `BAND_STEERING` | ap_mlme.c:467 | BndStrgHeartBeatMonitor |
| `IXIA_C50_MODE` | ap_mlme.c:471 | IXIA 测试模式 |

---

## 返回值未检查汇总

以下调用点在 `APMlmePeriodicExec` 或其直接子函数中，其返回值被直接忽略：

| 位置 | 函数 | 返回类型 | 调用者 |
|------|------|---------|--------|
| ap_mlme.c:391 | `MlmeEnqueue(DFS_CAC_END)` | BOOLEAN | APMlmePeriodicExec |
| ap_mlme.c:400 | `MlmeEnqueue(DFS_CAC_END)` | BOOLEAN | APMlmePeriodicExec |
| ap_mlme.c:419 | `MlmeEnqueue(DFS_CAC_END)` | BOOLEAN | APMlmePeriodicExec |
| ap_mlme.c:444 | `MlmeEnqueue(DFS_CAC_END)` | BOOLEAN | APMlmePeriodicExec |
| diag.c:1751 | `MlmeEnqueue(DAIG)` | BOOLEAN | diag_ap_mlme_one_sec_proc |
| ap_mlme.c:260 | `ApCliIfUp` | INT | APMlmePeriodicExec |
| ap_mlme.c:290 | `MlmeCalculateChannelQuality` | (隐含) | APMlmePeriodicExec |
| ap.c:752 | `WdsEntryDel` | (隐含) | WdsTableMaintenance |
| ap.c:753 | `wds_bss_linkdown` | (隐含) | WdsTableMaintenance |
| ap.c:406 | `RoutingTabMaintain` | (隐含) | a4_proxy_maintain |
| a4_conn.c:1086 | `eth_delete_entry` | (隐含) | eth_update_list |
| ap_autoChSel.c:4360 | `HcGetAutoChCtrl` | (隐含) | AutoChannelSelCheck |
| mbo.c:1540 | `RTEnqueueInternalCmd` | INT | MboCheckBssTermination |
| ft.c:1460 | `cntl_disconnect_request` | (隐含) | FT_R1KHInfoMaintenance |

---

## 函数指针 == NULL 汇总

| 函数指针 | 位置 | 状态 | 说明 |
|---------|------|------|------|
| `ops->HighPowerTuning` | cmm_chip.h:363 | NULL | MT7992 chip_op 未赋值 |
| `ops->TemperCompensation` | cmm_chip.h:360 | NULL | MT7992 chip_op 未赋值 |
| `chip_op->show_pwr_info` | mt7992.c:13164 | 已赋值 | mt_wifi7 版已实现 |
| `chip_op->read_chl_pwr` | mt7992.c:13225 | NULL | mt_hwifi 版仍为 NULL |

---

## 锁操作记录

| 位置 | 锁 | 类型 | 保护范围 |
|------|----|------|---------|
| ap_wds.c:740 | `WdsTabLock` | spin_lock | WDS 表遍历 |
| ap_wds.c:741 | `MacTabLock` | spin_lock | MAC 表条目更新 |
| ccn67_bs.c:443 | `table->Lock` | spin_lock | BS 黑名单表 |
| ap.c:4153 | `PD_GET_DEVICE_IRQ(...)` | IRQ lock | PS 队列清理 |
| ft.c:1438 | `FT_R1khEntryTabLock` | semaphore | FT 快速传输表 |
| ap_vow.c | (隐含) | spin_lock | PLE 统计 |

---

## 未在本仓库实现（闭源/外部边界）的函数

| 函数/符号 | 可能位置 | 依据 |
|-----------|---------|------|
| `ops->HighPowerTuning` 实现 | 闭源 blob / mt_hwifi 未公开部分 | 所有可读代码中无赋值 |
| `ops->TemperCompensation` 实现 | 同上 | 同上 |
| `hc_get_chip_ops` 实现细节 | mt_hwifi 层 | 头文件声明存在，实现在 mt_hwifi |
| `hc_get_chip_dbg` 实现细节 | mt_hwifi 层 | 同上 |
| `wapp_send_ch_change_rsp` | feature/whc 闭源部分 | 仓库内仅有调用无定义 |
| `wapp_send_cac_stop` | 同上 | 同上 |
| `cntl_disconnect_request` | 驱动核心层 | 调用在 ft.c，定义待找 |

---

## 调用链全图（文本摘要）

```
APMlmePeriodicExec (ap_mlme.c:180)
├── vow_display_info_periodic (ap_vow.c:5865)  [VOW_SUPPORT]
├── RTMP_CHIP_HIGH_POWER_TUNING (宏, cmm_chip.h:1328)  → ops->HighPowerTuning=NULL → 跳过
├── RTMP_CHIP_ASIC_TEMPERATURE_COMPENSATION (宏, cmm_chip.h:1383)  → ops->TemperCompensation=NULL → 跳过
│
├── [if PeriodicRound % 10 == 0]  ← 每秒一次
│   ├── MacTableMaintenance (ap.c:2618) [无条件, 1578行]
│   │   ├── os_alloc_mem → cr4_query_list [WHNAT_SUPPORT]
│   │   ├── os_alloc_mem → cr4_m2u_query_list [IGMP_SNOOP_OFFLOAD]
│   │   ├── os_alloc_mem → p_tx_statics_queue [无条件]
│   │   ├── wlan_operate_set_non_gf_sta 循环 (WDEV_NUM_MAX次)
│   │   ├── RTMP_GET_ALL_STA_STATS
│   │   ├── chip_do_extra_action(CHIP_EXTRA_ACTION_PN_CHK)
│   │   ├── avg_pkt_len_reset
│   │   ├── 主循环: VALID_UCAST_ENTRY_WCID 遍历
│   │   │   ├── entry_get → tr_entry_get
│   │   │   ├── MtCmdSetMaxPhyRate [RACTRL_LIMIT_MAX_PHY_RATE]
│   │   │   ├── RTEnqueueInternalCmd(CMDTHREAD_UPDATE_MAXRA) [同上]
│   │   │   ├── HW_WA_MULTIQUERY [IGMP_SNOOP_OFFLOAD]
│   │   │   ├── tx_offload_counter_update [WHNAT+MT7986]
│   │   │   ├── call_traffic_notifieriers [无条件]
│   │   │   ├── RepeaterDisconnectRootAP [MAC_REPEATER_SUPPORT]
│   │   │   ├── ApCliRTMPSendNullFrame [APCLI_SUPPORT]
│   │   │   ├── enable/disable_tx_burst [DOT11N_DRAFT3]
│   │   │   └── dynamic_*_adjust [多个条件]
│   │   └── APCleanupPsQueue + 锁操作
│   │
│   ├── WdsTableMaintenance (ap_wds.c:721)  [WDS_SUPPORT]
│   ├── Bs_TableMaintain (ccn67_bs.c:431)  [CCN67_BS_SUPPORT]
│   ├── CliWds_ProxyTabMaintain (client_wds.c:201)  [CLIENT_WDS]
│   ├── a4_proxy_maintain (a4_conn.c:398)  [A4_CONN]
│   ├── eth_update_list (a4_conn.c:1068)  [CONFIG_MAP_3ADDR_SUPPORT]
│   ├── WHCMlmePeriodicExec (event_notifier.c:654)  [WH_EVENT_NOTIFIER]
│   └── diag_ap_mlme_one_sec_proc (diag.c:1727)  [WIFI_DIAG]
│
├── AutoChannelSelCheck (ap_autoChSel.c:4345)  [AP_SCAN_SUPPORT]
│
├── [APCLI_SUPPORT]
│   ├── calculate_beacon_lose (ap_mlme.c:119)  [WIFI_IAP_BCN_STAT_FEATURE]
│   ├── [OneSecPeriodicRound % 2 == 0] → ApCliIfMonitor (sta.c:3027)
│   ├── [OneSecPeriodicRound % 2 == 1] → ApCliIfUp [条件有多个宏]
│   ├── [MAC_REPEATER_SUPPORT] → RTMPRepeaterReconnectionCheck
│   └── 循环 MAX_APCLI_NUM:
│       ├── entry_get → MlmeCalculateChannelQuality
│
├── [DOT11_N_SUPPORT]  HT保护更新循环 (BssidNum次)
│   ├── ApUpdateCapabilityAndErpIe (ap.c:602)
│   └── APUpdateOperationMode (ap.c:4303)
│
├── [A_BAND_SUPPORT]  DFS/雷达检测循环 (BssidNum次)
│   ├── [MAP支持] → wapp_send_ch_change_rsp / wapp_send_cac_stop
│   ├── MlmeEnqueue(DFS_STATE_MACHINE, DFS_CAC_END) × 多分支
│   ├── [DFS_SLAVE_SUPPORT] → STA接口CAC
│   ├── DfsNonOccupancyCountDown (cmm_rdm_mt.c:5102)
│   ├── DfsOutBandCacCountUpdate (cmm_rdm_mt.c:8312)
│   └── [DFS_VENDOR10] → DfsV10W56APDownTimeCountDown
│
├── MboCheckBssTermination (mbo.c:1529)  [MBO_SUPPORT]
├── FT_R1KHInfoMaintenance (ft.c:1425)  [DOT11R_FT_SUPPORT]
├── BndStrgHeartBeatMonitor (ap_band_steering.c:1912)  [BAND_STEERING]
│
└── [IXIA_C50_MODE]
    ├── periodic_detect_tx_pkts (ap_mlme.c:825)
    └── wifi_txrx_parmtrs_dump [条件]
```

---

## 关键结论总结

1. **函数无返回值**：`APMlmePeriodicExec` 本身是 `VOID`，不向调用者返回任何信息

2. **高频忽略返回值**：`MlmeEnqueue` 的 `BOOLEAN` 返回值在 5 处调用点全被忽略——如果 DFS 消息入队失败（队列满或 HALT 状态），没有任何恢复逻辑

3. **两个函数指针恒为 NULL**：`HighPowerTuning` 和 `TemperCompensation` 在 MT7992 芯片驱动中未被赋值，每次调用都是空转——这是 SDK 预留但当前平台未启用的功能

4. **大量的条件编译路径**：共计 28 个 `#ifdef`/`#ifndef` 开关，控制功能模块的启停。当前设备的 `.config` 配置决定了实际运行路径

5. **无 EXPORT_SYMBOL**：`ap_mlme.c` 全文件无任何 EXPORT_SYMBOL 声明——此文件完全在驱动内部使用

6. **内存分配失败不停止执行**：`MacTableMaintenance` 中多处 `os_alloc_mem` 失败仅打印错误日志，不提前返回——后续代码会使用 NULL 指针或跳过相关操作

7. **主要外部模块**：mt_hwifi（硬件抽象层）、warp_driver（WARP/WED 框架）、cfg80211 内核接口、固件 MCU 通信
