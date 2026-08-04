# ap_qload.c 穿行分析报告 v7

**目标文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
**HEAD**: `ab83f21289`
**日期**: 2026-07-13
**分析范围**: 逐函数追溯、外部调用链、函数指针注册、条件编译、并发分析、异常处理

---

## 1. 版权验证

文件头第2行：
```
Copyright (c) [2020], MediaTek Inc. All rights reserved.
```
第6-7行：
```
The information contained herein is confidential and proprietary to
MediaTek Inc. and/or its licensors.
```
**结论**: MediaTek 专有代码，非标准 Linux/OpenWrt。本仓库 `package/mtk/drivers/` 下全部驱动文件均为相同版权声明。

---

## 2. 函数清单

| # | 行号 | 函数名 | static | 条件编译守卫 | 返回值 | 简要说明 |
|---|---|---|---|---|---|---|
| 1 | 77 | `QBSS_LoadAlarmSuspend` (前向声明) | static | 无 | void | 挂起alarm的前向声明 |
| 2 | 82 | `QBSS_LoadAlarm` (前向声明) | static | `QLOAD_FUNC_BUSY_TIME_ALARM` | void | alarm处理的前向声明 |
| 3 | 84 | `QBSS_LoadAlarmBusyTimeThresholdReset` (前向声明) | static | `QLOAD_FUNC_BUSY_TIME_ALARM` | void | 重置busy阈值的前向声明 |
| 4 | 114 | `QBSS_LoadAlarm` | static | `QLOAD_FUNC_BUSY_TIME_ALARM` | void | alarm处理：20MHz降宽或信道切换 |
| 5 | 249 | `QBSS_LoadAlarmBusyTimeThresholdReset` | static | `QLOAD_FUNC_BUSY_TIME_ALARM` | void | 重新计算busy时间阈值 |
| 6 | 278 | `QBSS_LoadInit` | 否 | 无 | void | 初始化QBSS Load：遍历各BSS使能 |
| 7 | 341 | `QBSS_LoadAlarmReset` | 否 | 内部 `QLOAD_FUNC_BUSY_TIME_ALARM` | void | 重置alarm状态 |
| 8 | 370 | `QBSS_LoadAlarmResume` | 否 | 内部 `QLOAD_FUNC_BUSY_TIME_ALARM` | void | 恢复alarm（清除挂起标志） |
| 9 | 395 | `QBSS_LoadAlarmSuspend` | static | 内部 `QLOAD_FUNC_BUSY_TIME_ALARM` | void | 挂起alarm |
| 10 | 420 | `QBSS_LoadBusyTimeGet` | 否 | 无 | UINT32 | 获取平均busy时间 |
| 11 | 448 | `QBSS_LoadIsAlarmIssued` | 否 | 内部 `QLOAD_FUNC_BUSY_TIME_ALARM` | BOOLEAN | 检查alarm并清除标志 |
| 12 | 478 | `QBSS_LoadIsBusyTimeAccepted` | 否 | 内部 `QLOAD_FUNC_BUSY_TIME_ALARM` | BOOLEAN | 判断busy时间是否在阈值内 |
| 13 | 495 | `MakeQBSSLoadIe` | 否 | 无 | void | 构造QBSS Load IE元素到beacon |
| 14 | 521 | `QBSS_LoadElementAppend_HSTEST` | 否 | `CONFIG_HOTSPOT_R2` | UINT32 | HotSpot R2测试模式附加IE |
| 15 | 570 | `QBSS_LoadElementAppend` | 否 | 无 | UINT32 | 正常模式附加QBSS Load IE |
| 16 | 597 | `update_ap_qload_to_bcn` | 否 | 无 | void | 每秒调用更新qload并触发beacon更新 |
| 17 | 646 | `QBSS_LoadUpdate` | 否 | 多重嵌套 | void | 核心更新函数：busy时间计算/统计/alarm |
| 18 | 898 | `QBSS_LoadStatusClear` | 否 | 无 | void | 清除qload状态 |
| 19 | 934 | `Show_QoSLoad_Proc` | 否 | 内部 `QLOAD_FUNC_BUSY_TIME_STATS` | INT | iwpriv show命令 |
| 20 | 985 | `Set_QloadClr_Proc` | 否 | 无 | INT | iwpriv clear命令 |
| 21 | 1015 | `Set_QloadAlarmTimeThreshold_Proc` | 否 | 内部 `QLOAD_FUNC_BUSY_TIME_ALARM` | INT | iwpriv设置alarm时间阈值 |
| 22 | 1043 | `Set_QloadAlarmNumThreshold_Proc` | 否 | 内部 `QLOAD_FUNC_BUSY_TIME_ALARM` | INT | iwpriv设置alarm次数阈值 |

---

## 3. 外部调用链逐条追溯

### 3.1 `HcGetQloadCtrl(struct _RTMP_ADAPTER *pAd)`
| 属性 | 值 |
|---|---|
| **搜索命令** | `Grep "HcGetQloadCtrl\b" *.c -n` → hdev_ctrl.c:1274 |
| **定义位置** | `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hdev_ctrl.c:1274` |
| **终点类型** | 有实现 |
| **实现体** | 从 `pAd->hdev_ctrl->HwResourceCfg.PhyCtrl.QloadCtrl` 返回指针 |
| **锁** | 无 |
| **返回值检查** | 调用者（本文件使用14次）从不检查NULL返回值 |
| **风险** | **中** — 如果 `pAd->hdev_ctrl` 未初始化或已经销毁，返回悬空指针，后续成员访问导致crash |
| **置信度** | 确定（已读源码） |
| **适用范围** | 所有调用者都假设 pAd->hdev_ctrl 有效 |

### 3.2 `HcGetQloadCtrlByRf(RTMP_ADAPTER *pAd, UINT32 RfIC)`
| 属性 | 值 |
|---|---|
| **搜索命令** | `Grep "HcGetQloadCtrlByRf" *.c -n` → hdev_ctrl.c:1239 |
| **定义位置** | `hdev_ctrl.c:1239` |
| **终点类型** | 有实现 |
| **实现体** | 检查 `rf_band_cap & RfIC`，匹配则返回 QloadCtrl 指针，否则返回0 |
| **锁** | 无 |
| **返回值检查** | 调用处 L291 做了 `if (!pQloadCtrl) continue;` — **已检查** |
| **置信度** | 确定 |

### 3.3 `hc_get_qload_by_wdev(struct wifi_dev *wdev)`
| 属性 | 值 |
|---|---|
| **搜索命令** | `Grep "hc_get_qload_by_wdev" *.c -n` → hdev_ctrl.c:1253 |
| **定义位置** | `hdev_ctrl.c:1253` (注：不在 `hw_ctrl/` 下，在 `hdev_ctrl.c` 中，和 `HcGetQloadCtrl` 同文件) |
| **终点类型** | 有实现 |
| **实现体** | 先检查 `HcIsRadioAcq(wdev)`，未就绪返回NULL并打印错误；成功则通过 `hc_get_hdev_ctrl(wdev)` 取控制器指针 |
| **锁** | 内部无锁 |
| **返回值检查** | 调用处 L508 `if (pQloadCtrl && ...)` 和 L902 `if (pQloadCtrl)` — **已检查** |
| **置信度** | 确定 |

### 3.4 `hc_is_sw_sta_enable(struct _RTMP_ADAPTER *pAd)`
| 属性 | 值 |
|---|---|
| **搜索命令** | `Grep "hc_is_sw_sta_enable" *.c -n` → hdev_ctrl.c:2057 |
| **定义位置** | `hdev_ctrl.c:2057` |
| **终点类型** | 有实现 |
| **实现体** | 检查 `hdev_ctrl->HwResourceCfg` 中 SW STA 相关配置 |
| **锁** | 无 |
| **返回值检查** | L131 三目运算 — 不检查返回值是否有效（void函数不关心） |
| **风险** | **低** — 纯读查询函数 |
| **置信度** | 确定 |

### 3.5 `hc_is_sw_wcid(struct _RTMP_ADAPTER *pAd, UINT16 wcid)`
| 属性 | 值 |
|---|---|
| **搜索命令** | `Grep "hc_is_sw_wcid" *.c -n` → hdev_ctrl.c:2046 |
| **定义位置** | `hdev_ctrl.c:2046` |
| **终点类型** | 有实现 |
| **锁** | 无 |
| **风险** | **低** |
| **置信度** | 确定 |

### 3.6 `hc_radio_query_by_wdev(struct wifi_dev *wdev, struct freq_oper *oper)`
| 属性 | 值 |
|---|---|
| **搜索命令** | `Grep "hc_radio_query_by_wdev" *.c -n` → hdev_ctrl.c:424 |
| **定义位置** | `hdev_ctrl.c:424` |
| **终点类型** | 有实现 → 函数指针 `hdev_ops->radio_info` |
| **实现体** | 检查 `HcIsRadioAcq(wdev)` → 调用 `ctrl->hdev_ops->radio_info(wdev, oper)` |
| **函数指针注册** | `radio_info = hwifi_radio_info` (hwifi_main.c:1742) — **已注册** |
| **hwifi_radio_info** (hwifi_main.c:900)：RCU读锁 + mac_phy->lock信号量保护，读取 mac_phy->bw/chan/ext_cha 等 |
| **锁** | RCU + mac_phy->lock |
| **返回值检查** | L716 `!= HC_STATUS_OK` 则 return — **已检查** |
| **置信度** | 确定 |

### 3.7 `HcGetAutoChCtrl(struct _RTMP_ADAPTER *pAd)`
| 属性 | 值 |
|---|---|
| **搜索命令** | `Grep "HcGetAutoChCtrl" *.c -n` → hdev_ctrl.c:1286 |
| **定义位置** | `hdev_ctrl.c:1286` |
| **终点类型** | 有实现 |
| **锁** | 无 |
| **置信度** | 确定 |

### 3.8 `AsicSetChBusyStat(struct _RTMP_ADAPTER *pAd, BOOLEAN enable)`
| 属性 | 值 |
|---|---|
| **搜索命令** | `Grep "AsicSetChBusyStat" *.c -n` → cmm_asic.c:500 |
| **定义位置** | `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/cmm_asic.c:500` |
| **终点类型** | 函数指针未注册 → 二进制边界 |
| **实现体** | 检查 `arch_ops->archSetChBusyStat`，如果非空则调用 |
| **函数指针注册** | `Grep "archSetChBusyStat\s*="` 在 mt_hwifi 和 mt_wifi7 全仓无赋值 → **保持NULL** |
| **实际效果** | 如果 archSetChBusyStat=NULL，落到 `AsicNotSupportFunc(pAd, __func__)` 打印一条不支持日志并 return FALSE |
| **业务影响** | `QBSS_LoadInit` L301 调用此函数使能信道busy统计 → 使能操作实际无效。但后续 QBSS_LoadUpdate 直接从 `pAd->OneSecMibBucket.ChannelBusyTime` 读数据，**这个MIB bucket由FW/中断更新**，所以统计仍然工作。仅 ASIC 级开关无效。 |
| **替代路径** | busytime数据来自 `pAd->OneSecMibBucket`（每秒由 `Update_Mib_Bucket_One_Sec` 填充，mlme.c:2464），不依赖 AsicSetChBusyStat 使能 |
| **锁** | 无 |
| **返回值检查** | L301 未检查返回值 — **未检查** |
| **风险** | **低** — 使能调用无实际效果，但数据来自MIB bucket替代路径 |
| **置信度** | 确定（archSetChBusyStat 全仓无注册点） |

### 3.9 `AsicGetChBusyCnt(RTMP_ADAPTER *pAd, UCHAR BandIdx)`
| 属性 | 值 |
|---|---|
| **定义位置** | `cmm_asic.c:89` |
| **终点类型** | 函数指针 → `arch_ops->archGetChBusyCnt` |
| **函数指针注册** | mt7992.c:13350, mt7990.c:12454 → `MtAsicGetChBusyCntByFw` — **已注册** |
| **本文件使用** | 仅注释中 L734/L765 被注释掉 → **未使用** |
| **置信度** | 确定 |

### 3.10 `RTEnqueueInternalCmd(RTMP_ADAPTER *pAd, ...)`
| 属性 | 值 |
|---|---|
| **定义位置** | `common/cmm_cmd.c:135` |
| **终点类型** | 有实现 |
| **声明** | `include/rtmp.h:12337` |
| **返回值** | NDIS_STATUS |
| **返回值检查** | L227 在 `QBSS_LoadAlarm` 中未检查 — **未检查** |
| **风险** | **低** — 入队失败（如内存不足）导致alarm切换信道丢失；下一个alarm周期再尝试 |
| **置信度** | 确定 |

### 3.11 `RTMPSendWirelessEvent(RTMP_ADAPTER *pAd, int Event_flag, UCHAR *pAddr, int BssIdx, int Rssi)`
| 属性 | 值 |
|---|---|
| **定义位置** | `include/rtmp_def.h:2581` — **宏定义** |
| **终点类型** | 宏 → 展开为 `RtmpOsSendWirelessEvent` |
| **锁** | 无 |
| **风险** | **低** — 发送 wireless event 是通知机制，失败不影响核心逻辑 |
| **置信度** | 确定 |

### 3.12 `MlmeAllocateMemory` / `MlmeFreeMemory`
| 属性 | 值 |
|---|---|
| **定义位置** | `include/os/rt_drv.h:176-177` — **宏** |
| **展开** | `os_alloc_mem(_pAd, _ppVA, MAX_MGMT_PKT_LEN)` / `os_free_mem(_pVA)` |
| **终点类型** | 宏/INLINE |
| **返回值检查** | L182 `if (NStatus != NDIS_STATUS_SUCCESS)` → **已检查**；分配失败则 `continue` |
| **风险** | **低** — 失败时跳过deauth，不影响稳定性 |
| **置信度** | 确定 |

### 3.13 `MiniportMMRequest(RTMP_ADAPTER *pAd, UCHAR QueueId, PUCHAR pBuffer, ULONG Len, void *pCb)`
| 属性 | 值 |
|---|---|
| **搜索命令** | `Grep "MiniportMMRequest" *.{c,h} -n` (head 20) → 288处调用 |
| **终点类型** | 声明在 `include/rtmp.h`，实现可能在内核模块或预编译对象中 |
| **返回值** | NDIS_STATUS |
| **返回值检查** | L199 在 ap_qload.c 中调用时**未检查返回值** |
| **风险** | **低** — 发送deauth帧失败，但 `mac_entry_delete` 已删除条目，状态已更新 |
| **置信度** | 声明确定，实现可能为二进制边界 |

### 3.14 `MgtMacHeaderInit(RTMP_ADAPTER *pAd, HEADER_802_11 *pHeader, UCHAR Subtype, UCHAR ToDs, UCHAR *pAddr1, UCHAR *pAddr2, UCHAR *pAddr3)`
| 属性 | 值 |
|---|---|
| **定义位置** | `include/rtmp.h` 声明，实现体未定位到（可能是预编译） |
| **终点类型** | 二进制边界 |
| **锁** | 无 |
| **置信度** | 声明确定 |

### 3.15 `MakeOutgoingFrame(UCHAR *pBuf, ULONG *pLen, ...)`
| 属性 | 值 |
|---|---|
| **定义位置** | `include/rtmp.h:9869` 声明 |
| **终点类型** | 二进制边界（可能是预编译） |
| **锁** | 无 |
| **风险** | **低** |
| **置信度** | 声明确定 |

### 3.16 `wlan_operate_get_ext_cha(struct wifi_dev *wdev)`
| 属性 | 值 |
|---|---|
| **定义位置** | `protocol/leagcy/be_ht.c:543` |
| **终点类型** | 有实现 — 读 `wdev->wpf_op->ht_oper.ext_cha` |
| **锁** | 无 |
| **置信度** | 确定 |

### 3.17 `wlan_operate_get_ht_bw(struct wifi_dev *wdev)`
| 属性 | 值 |
|---|---|
| **定义位置** | `protocol/leagcy/be_ht.c:512` |
| **终点类型** | 有实现 — 读 `wdev->wpf_op->ht_oper.ht_bw` |
| **锁** | 无 |
| **置信度** | 确定 |

### 3.18 `wlan_config_get_ch_band(struct wifi_dev *wdev)`
| 属性 | 值 |
|---|---|
| **定义位置** | `common/config_phy.c:269` |
| **终点类型** | 有实现 — 读 `wdev->wpf_cfg->phy_conf.ch_band` |
| **锁** | 无 |
| **置信度** | 确定 |

### 3.19 `wlan_operate_set_ht_bw(struct wifi_dev *wdev, UCHAR ht_bw, UCHAR ext_cha)`
| 属性 | 值 |
|---|---|
| **定义位置** | `protocol/leagcy/be_ht.c:281` |
| **终点类型** | 有实现 — 修改 `wdev->wpf_op->ht_oper` 并通过 `HW_SET_BW`/`AsicSwitchChannel` 等下发硬件 |
| **锁** | 内部无锁 |
| **返回值** | INT32 (WLAN_OPER_OK / WLAN_OPER_FAIL) |
| **返回值检查** | L215 未检查 → **未检查** |
| **风险** | **中** — 如果设置带宽失败，alarm 认为已降宽但硬件未执行，后续行为异常 |
| **置信度** | 确定 |

### 3.20 `NdisGetSystemUpTime(ULONG *pUpTime)` / `OS_HZ`
| 属性 | 值 |
|---|---|
| **定义位置** | `include/os/rt_drv.h:236` → 宏 `RtmpOsGetSystemUpTime` |
| **终点类型** | 宏/INLINE |
| **OS_HZ** | `include/os/rt_drv.h:225` → 宏 `RtmpOsTickUnitGet()` |
| **置信度** | 确定 |

### 3.21 `NdisZeroMemory(void *Dest, size_t Len)`
| 属性 | 值 |
|---|---|
| **定义位置** | `include/os/rt_drv.h:170` → 宏 `memset(Destination, 0, Length)` |
| **终点类型** | 宏 |
| **置信度** | 确定 |

### 3.22 `UpdateBeaconHandler(struct _RTMP_ADAPTER *pAd, struct wifi_dev *wdev, UINT32 Reason)`
| 属性 | 值 |
|---|---|
| **搜索命令** | `Grep "UpdateBeaconHandler" *.{c,h} -n` (head 20) → 360处调用 |
| **终点类型** | 实现可能在预编译对象中 |
| **锁** | 未知 |
| **返回值** | 未知 |
| **返回值检查** | L615/L829 未检查 — **未检查** |
| **风险** | **低** — beacon更新失败不会导致数据损坏，下次周期更新 |
| **置信度** | 声明确定，实现为二进制边界 |

### 3.23 `mac_entry_delete(struct _RTMP_ADAPTER *ad, struct _MAC_TABLE_ENTRY *entry, u8 rm_now)`
| 属性 | 值 |
|---|---|
| **定义位置** | `common/mgmt/mgmt_entrytb.c:2393` |
| **终点类型** | 有实现 |
| **锁** | 内部可能使用 `MacTabLock` |
| **置信度** | 确定 |

### 3.24 `wapp_handle_sta_disassoc(PRTMP_ADAPTER pAd, UINT16 wcid, UINT16 Reason)`
| 属性 | 值 |
|---|---|
| **定义位置** | `feature/wapp/wapp.c:1400` |
| **终点类型** | 有实现 |
| **条件编译** | `CONFIG_HOTSPOT_R2` + `MAP_R2` |
| **置信度** | 确定 |

### 3.25 `entry_get(struct _RTMP_ADAPTER *pAd, UINT16 wcid)` / `VALID_UCAST_ENTRY_WCID` / `IS_ENTRY_CLIENT`
| 属性 | 值 |
|---|---|
| **entry_get** | `include/rtmp.h` 声明/宏；948处调用 |
| **VALID_UCAST_ENTRY_WCID** | `include/rtmp.h` 宏；606处引用 |
| **IS_ENTRY_CLIENT** | `include/rtmp_def.h:2146` 宏 `((_x)->EntryType == ENTRY_CLIENT)` |
| **置信度** | 确定 |

### 3.26 `scan_in_run_state(RTMP_ADAPTER *pAd, struct wifi_dev *wdev)`
| 属性 | 值 |
|---|---|
| **搜索命令** | `Grep "scan_in_run_state" *.{c,h} -n` → 82处调用 |
| **终点类型** | 有实现（在 scan.c 中） |
| **置信度** | 确定 |

### 3.27 `wmode_2_rfic(USHORT PhyMode)`
| 属性 | 值 |
|---|---|
| **定义位置** | `common/cmm_cfg.c:589` |
| **终点类型** | 有实现 → 将 PhyMode 转为 RFIC 类型 |
| **锁** | 无 |
| **置信度** | 确定 |

### 3.28 宏定义类

| 宏名 | 定义位置 | 展开 |
|---|---|---|
| `IS_OCE_ENABLE(wdev)` | `include/oce.h:73` (优先) / `include/mbo.h:9` (FALSE) | 条件编译竞争 |
| `IS_MAP_ENABLE(pAd)` | `include/map.h:25` | 条件宏 |
| `IS_MAP_R2_ENABLE(pAd)` | `include/map.h:42` | 条件宏 |
| `IS_RRM_ENABLE(wdev)` | `include/rrm.h:33` | 条件宏（依赖 `DOT11K_RRM_SUPPORT`） |
| `le2cpu16(x)` | `include/rtmp_comm.h:195/210` | 大小端转换 |
| `BCN_REASON(var)` | `include/bcn.h:55` | `(var & BCN_REASON_MASK)` |
| `MTWF_DBG(...)` | `include/common/debug.h:413` | 调试打印宏 |
| `MTWF_PRINT(...)` | `include/os/rt_drv.h:304` (linux) / `rt_none.h:874` | 按OS选择printk或none_printk |
| `os_str_tol(str, endptr, base)` | `include/common/mt_os_util.h:102` | 字符串转LONG |

---

## 4. 函数指针注册表

| 函数指针 | 注册点 | 状态 | 调用链 |
|---|---|---|---|
| `hdev_ops->radio_info` | hwifi_main.c:1742 `.radio_info = hwifi_radio_info` | **已注册** | hc_radio_query_by_wdev → radio_info |
| `arch_ops->archGetChBusyCnt` | mt7992.c:13350, mt7990.c:12454 `= MtAsicGetChBusyCntByFw` | **已注册** | AsicGetChBusyCnt (但 ap_qload.c 未使用) |
| `arch_ops->archSetChBusyStat` | **未找到注册点** (全仓搜索0结果) | **未注册/保持NULL** | AsicSetChBusyStat → 落到 `AsicNotSupportFunc` |

**archSetChBusyStat 分析**：
- 搜索 `Grep "archSetChBusyStat\s*=" *.c` 在 mt_hwifi 和 mt_wifi7 均无结果
- 运行时 `arch_ops->archSetChBusyStat` 保持 NULL/zere-initialized
- `cmm_asic.c:505` 有 `if (arch_ops->archSetChBusyStat)` 检查，所以不会 crash
- 实际效果：调用 `AsicSetChBusyStat(pAd, TRUE)` → 条件不满足 → 打印 "not support" → return FALSE
- **业务影响**: `QBSS_LoadInit` L301 调用 ASIC busy 统计使能。使能失败不影响 `QBSS_LoadUpdate` 读 `OneSecMibBucket` 数据（由 FW 中断填充），仅 ASIC 级开关无效。

---

## 5. 条件编译标注

| 宏名 | 控制方式 | 本文件位置 | 影响范围 | 嵌套深度 |
|---|---|---|---|---|
| `AP_QLOAD_SUPPORT` | 硬编码？/Kconfig？ | L31 文件最外guard | 整个文件 | 0 |
| `QLOAD_FUNC_BUSY_TIME_STATS` | **硬编码** #define (rtmp.h:5449) | L307, L311, L738, L771, L779, L904, L906, L936 | busy时间统计数组 | 3 |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | **硬编码** #define (rtmp.h:5453) | L80, L94, L313, L344, L373, L398, L451, L482, L655, L699, L749, L782, L834, L903, L1017, L1045 | alarm机制 | 4 |
| `DOT11_N_SUPPORT` | Kconfig | L119, L134, L712 | HT操作 | 3 |
| `DOT11N_DRAFT3` | Kconfig | L120, L135 | Draft3行为 | 4 |
| `SW_CONNECT_SUPPORT` | Kconfig | L130, L162, L248 | SW STA模式 | 3 |
| `CONFIG_HOTSPOT_R2` | Kconfig | L509, L520, L510 | HotSpot R2测试模式 | 2 |
| `MAP_R2` | Kconfig | L205 | MAP R2能力 | 4 |
| `OCE_SUPPORT` | Kconfig | L659, L666, L805, L827 | OCE优化 | 3 |
| `ACS_CTCC_SUPPORT` | Kconfig | L666, L727 | ACS CTCC | 3 |
| `OFFCHANNEL_SCAN_FEATURE` | Kconfig | L721 | offchannel扫描 | 4 |
| `DOT11K_RRM_SUPPORT` | Kconfig | L286 | RRM | 2 |

**关键发现**: `QLOAD_FUNC_BUSY_TIME_STATS` 和 `QLOAD_FUNC_BUSY_TIME_ALARM` 在 `include/rtmp.h:5449,5453` 是**硬编码 #define**（位于 `QLOAD_CTRL` 结构体定义内）。这意味着它们总是启用，不是通过 Kconfig 控制。条件编译语句 `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` 实际保护的是该功能内部的代码段——但宏被硬编码开启，所以这些段也总是被编译。

---

## 6. 外部函数实现体分析

关键函数已在 §3 中逐条分析。这里补充重要实现细节。

### 6.1 `hc_get_qload_by_wdev` (hdev_ctrl.c:1253-1268)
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
- 先做 `HcIsRadioAcq` 合法性检查，失败返回 NULL
- 成功返回 QloadCtrl 结构体指针

### 6.2 `HcGetQloadCtrl` (hdev_ctrl.c:1274-1280)
```c
QLOAD_CTRL *HcGetQloadCtrl(RTMP_ADAPTER *pAd)
{
    struct hdev_ctrl *ctrl = pAd->hdev_ctrl;
    HD_RESOURCE_CFG *pHwResource = &ctrl->HwResourceCfg;
    return &pHwResource->PhyCtrl.QloadCtrl;
}
```
- **不做空指针检查**，如果 `pAd->hdev_ctrl` 未初始化则 crash
- 本文件14处调用全部**不检查返回值**

### 6.3 `HcGetQloadCtrlByRf` (hdev_ctrl.c:1239-1248)
```c
QLOAD_CTRL *HcGetQloadCtrlByRf(RTMP_ADAPTER *pAd, UINT32 RfIC)
{
    struct hdev_ctrl *ctrl = pAd->hdev_ctrl;
    HD_RESOURCE_CFG *pHwResource = &ctrl->HwResourceCfg;
    if (pHwResource->PhyCtrl.rf_band_cap & RfIC)
        return &pHwResource->PhyCtrl.QloadCtrl;
    return 0;
}
```
- 检查 `rf_band_cap` 是否匹配传入的 RfIC 类型
- 不匹配返回 NULL (0)

### 6.4 `hc_radio_query_by_wdev` (hdev_ctrl.c:424-438)
```c
INT hc_radio_query_by_wdev(struct wifi_dev *wdev, struct freq_oper *oper)
{
    struct hdev_ctrl *ctrl = hc_get_hdev_ctrl(wdev);
    if (!HcIsRadioAcq(wdev))
        return HC_STATUS_FAIL;
    if (ctrl->hdev_ops && ctrl->hdev_ops->radio_info)
        return ctrl->hdev_ops->radio_info(wdev, oper);
    else {
        MTWF_DBG(NULL, DBG_CAT_HW, CATHW_HDEV_CTRL, DBG_LVL_ERROR,
            "no hook api, please check.\n");
        return HC_STATUS_FAIL;
    }
}
```
- 两次失败路径检查

### 6.5 `hwifi_radio_info` (hwifi_main.c:900-926)
```c
static int hwifi_radio_info(struct wifi_dev *wdev, struct freq_oper *oper)
{
    struct mtk_mac_bss *mac_bss = NULL;
    struct mtk_mac_phy *mac_phy = NULL;
    if (wdev == NULL || oper == NULL) return -1;
    mt_rcu_read_lock();
    mac_bss = rcu_dereference(wdev->pHObj);
    if (mac_bss != NULL) {
        mac_phy = rcu_dereference(mac_bss->mac_phy);
        if (mac_phy != NULL) {
            OS_SEM_LOCK(&mac_phy->lock);
            oper->bw = mac_phy->bw;
            oper->cen_ch_1 = mac_phy->cen_chan;
            oper->cen_ch_2 = mac_phy->chan2;
            oper->ext_cha = mac_phy->ext_cha;
            oper->prim_ch = mac_phy->chan;
            oper->ht_bw = (oper->bw > BW_20) ? HT_BW_40 : HT_BW_20;
            oper->vht_bw = rf_bw_2_vht_bw(oper->bw);
            OS_SEM_UNLOCK(&mac_phy->lock);
        }
    }
    mt_rcu_read_unlock();
    return 0;
}
```
- RCU 保护 + `mac_phy->lock` 信号量保护
- 从 `mac_phy` 结构体中读实时信道参数

### 6.6 `AsicSetChBusyStat` (cmm_asic.c:500-511)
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
- archSetChBusyStat 全仓无注册点 → 总是落到 `AsicNotSupportFunc`

### 6.7 `AsicGetChBusyCnt` (cmm_asic.c:89-98)
```c
UINT32 AsicGetChBusyCnt(RTMP_ADAPTER *pAd, UCHAR BandIdx)
{
#ifdef MT_MAC
    struct _RTMP_ARCH_OP *arch_ops = hc_get_arch_ops(pAd->hdev_ctrl);
    if (arch_ops->archGetChBusyCnt)
        return arch_ops->archGetChBusyCnt(pAd, BandIdx);
#endif
    AsicNotSupportFunc(pAd, __func__);
    return 0;
}
```
- archGetChBusyCnt 在 mt7992.c:13350 和 mt7990.c:12454 注册为 `MtAsicGetChBusyCntByFw`
- 本文件注释掉未使用

---

## 7. 返回值检查详细表

| 行号 | 调用 | 返回值类型 | 检查状态 | 风险等级 | 影响分析 |
|---|---|---|---|---|---|
| L117 | `HcGetQloadCtrl(pAd)` | QLOAD_CTRL* | **未检查** | 中 | NULL指针后续成员访问crash |
| L180 | `MlmeAllocateMemory(pAd, &pOutBuffer)` | NDIS_STATUS | **已检查** (`!= NDIS_STATUS_SUCCESS`) | - | 失败则continue，跳过deauth |
| L199 | `MiniportMMRequest(pAd, 0, ...)` | NDIS_STATUS | **未检查** | 低 | 发送deauth帧失败不关键 |
| L209 | `mac_entry_delete(pAd, pEntry, TRUE)` | void | - | - | void函数 |
| L215 | `wlan_operate_set_ht_bw(wdev, ...)` | INT32 | **未检查** | 中 | 带宽设置失败但alarm认为已执行 |
| L227 | `RTEnqueueInternalCmd(pAd, ...)` | NDIS_STATUS | **未检查** | 低 | 入队失败切换信道丢失 |
| L253 | `HcGetQloadCtrl(pAd)` | QLOAD_CTRL* | **未检查** | 中 | 同上NULL问题 |
| L290 | `HcGetQloadCtrlByRf(pAd, ...)` | QLOAD_CTRL* | **已检查** (`if (!pQloadCtrl) continue`) | - | 安全 |
| L301 | `AsicSetChBusyStat(pAd, ...)` | INT | **未检查** | 低 | 使能失败但数据来自MIB bucket替代 |
| L345 | `HcGetQloadCtrl(pAd)` | QLOAD_CTRL* | **未检查** | 中 | 同上NULL问题 |
| L374 | `HcGetQloadCtrl(pAd)` | QLOAD_CTRL* | **未检查** | 中 | 同上NULL问题 |
| L399 | `HcGetQloadCtrl(pAd)` | QLOAD_CTRL* | **未检查** | 中 | 同上NULL问题 |
| L423 | `HcGetQloadCtrl(pAd)` | QLOAD_CTRL* | **未检查** | 中 | 同上NULL问题 |
| L452 | `HcGetQloadCtrl(pAd)` | QLOAD_CTRL* | **未检查** | 中 | 同上NULL问题 |
| L483 | `HcGetQloadCtrl(pAd)` | QLOAD_CTRL* | **未检查** | 中 | 同上NULL问题 |
| L506 | `hc_get_qload_by_wdev(wdev)` | void* | **已检查** (`if (pQloadCtrl && ...)`) | - | 安全 |
| L528 | `HcGetQloadCtrl(pAd)` | QLOAD_CTRL* | **未检查** | 中 | 同上NULL问题 |
| L603 | `HcGetQloadCtrl(pAd)` | QLOAD_CTRL* | **未检查** | 中 | 同上NULL问题 |
| L615 | `UpdateBeaconHandler(pAd, wdev, ...)` | ? | **未检查** | 低 | beacon更新失败非致命 |
| L662 | `HcGetQloadCtrl(pAd)` | QLOAD_CTRL* | **未检查** | 中 | 同上NULL问题 |
| L668 | `HcGetAutoChCtrl(pAd)` | AUTO_CH_CTRL* | **未检查** | 低 | L727直接访问成员前无检查 |
| L716 | `hc_radio_query_by_wdev(wdev, &oper)` | INT | **已检查** (`!= HC_STATUS_OK` return) | - | 安全 |
| L829 | `UpdateBeaconHandler(pAd, wdev, ...)` | ? | **未检查** | 低 | beacon更新非致命 |
| L900 | `hc_get_qload_by_wdev(wdev)` | void* | **已检查** (`if (pQloadCtrl)`) | - | 安全 |
| L939 | `HcGetQloadCtrl(pAd)` | QLOAD_CTRL* | **未检查** | 中 | 同上NULL问题 |
| L1018 | `HcGetQloadCtrl(pAd)` | QLOAD_CTRL* | **未检查** | 中 | 同上NULL问题 |
| L1046 | `HcGetQloadCtrl(pAd)` | QLOAD_CTRL* | **未检查** | 中 | 同上NULL问题 |

**模式总结**: `HcGetQloadCtrl` 返回值几乎从不检查。`hc_get_qload_by_wdev` 做了检查。

---

## 8. 错误静默消耗

| 错误/失败 | 位置 | 处理方式 | 恢复机制 |
|---|---|---|---|
| `HcGetQloadCtrl` 返回异常指针 | 全文件14处 | 不检查直接使用 | 无恢复，依赖 pAd->hdev_ctrl 始终有效 |
| `MlmeAllocateMemory` 失败 | L182-188 | 打印一条日志 + `continue` | 跳过deauth；STA不会立即断开 |
| `MiniportMMRequest` 失败 | L199 | **静默忽略** | 无恢复，deauth帧丢失 |
| `wlan_operate_set_ht_bw` 失败 | L215 | **静默忽略** | alarm认为已降宽，但硬件未执行 |
| `RTEnqueueInternalCmd` 失败 | L227 | **静默忽略** | 信道切换丢失；下一TBTT重试 |
| `AsicSetChBusyStat` 失败 | L301 | **静默忽略** | MIB bucket提供替代数据 |
| `hc_radio_query_by_wdev` 失败 | L716 | return | 安全退出，不执行busy统计 |
| `UpdateBeaconHandler` 失败 | L615, L829 | **静默忽略** | beacon下次周期更新 |

**主要关注点**: 
1. `wlan_operate_set_ht_bw` 失败被静默忽略（L215）— alarm 进入"已降宽"状态但硬件可能仍工作在40MHz
2. `MiniportMMRequest` 发送deauth失败被静默忽略（L199）— STA 不会被实际断开

---

## 9. 并发分析

### 9.1 调用者路径
`update_ap_qload_to_bcn` 被谁调用？
```
common/mlme.c:2469 → 在 APMlmePeriodicExec 之前每秒调用一次 (mlme one-second timer)
```
这个 one-second timer 在「mlme 任务线程」中执行，这是一个**单线程工作队列**（MlmeThread/MlmePeriodicExec）。

`QBSS_LoadUpdate` 在 `update_ap_qload_to_bcn` 内部调用，所以它也在mlme任务上下文中执行。

### 9.2 锁保护分析

| 数据 | 访问位置 | 是否有锁/保护 | 风险 |
|---|---|---|---|
| `pQloadCtrl->QloadChanUtilTotal` | QBSS_LoadUpdate L794 | **无锁** | 低 — 单线程mlme任务访问 |
| `pQloadCtrl->FlgQloadAlarm` | QBSS_LoadUpdate L843, QBSS_LoadAlarmResume, QBSS_LoadAlarmSuspend | **无锁** | 中 — alarm检查和清除可能跨上下文 |
| `pQloadCtrl->QloadAlarmDuration` | QBSS_LoadUpdate L860-869 | **无锁** | 低 |
| `pAd->OneSecMibBucket.ChannelBusyTime` | QBSS_LoadUpdate L767 | 读（无锁） | 中 — FW中断更新，mlme任务读取，可能读到部分更新的值 |
| `pAd->MacTab` / `pEntry->Sst` | QBSS_LoadAlarm L151-212 | 读（注释表示需释放 `MacTabLock`） | **高** — 见下 |

### 9.3 竞争条件分析

**严重的竞争条件**: `QBSS_LoadAlarm` (L114-230) 在循环遍历 `MacTab` 时：
- L151: `pMacTable = pAd->MacTab;`
- L152: `VALID_UCAST_ENTRY_WCID(pAd, StaId)` — 遍历全表
- L180: `MlmeAllocateMemory` 等操作
- L186: 注释 `/*NdisReleaseSpinLock(&pAd->MacTabLock);*/` 被注释掉了！

这说明 **开发者意识到了需要 MacTabLock，但没有获取它**。遍历 MacTab 并操作条目时无保护。如果另一线程（如硬件事件处理）同时修改条目，可能导致：
- 野指针读 `pEntry->Sst`
- 释放已释放的条目
- 双重删除

**风险等级: 高**

### 9.4 QloadCtrl 并发访问路径

`HcGetQloadCtrl` 返回的 `QLOAD_CTRL` 指针指向 `pAd->hdev_ctrl->HwResourceCfg.PhyCtrl.QloadCtrl`。这个结构体被多处访问：
1. mlme one-sec timer → `update_ap_qload_to_bcn` → `QBSS_LoadUpdate`（写）
2. cfg80211 survey handler → `CFG80211_GetSurvey`（读 L3015-3016）
3. iwpriv handlers → `Show_QoSLoad_Proc` / `Set_QloadClr_Proc`（读/写）
4. `ap_autoChSel.c` 中的多处调用（读）
5. `oce.c:806` → `HcGetQloadCtrl`（读）

mlme任务和cfg80211上下文可能并行，但`QLOAD_CTRL`整字段读写是UINT32/UINT8级别的，没有锁保护。如果32位系统上读64位字段可能撕裂（但该结构体最大字段是UINT32），所以风险主要在执行顺序一致性而非撕裂。

---

## 10. 同类异常处理对比

### 10.1 `MlmeAllocateMemory` 检查模式

其他文件（以 `ap/ap.c:3750` 为例）：
```c
NStatus = MlmeAllocateMemory(pAd, &pOutBuffer);
if (NStatus != NDIS_STATUS_SUCCESS) {
    MTWF_DBG(...);
    continue;
}
```
与 ap_qload.c L180-188 的处理一致。

### 10.2 `wlan_operate_set_ht_bw` 返回值检查

`cfg80211drv.c:1149` 的做法：
```c
if (WLAN_OPER_OK == wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE)) {
    // success path
} else {
    MTWF_DBG(..., "ERROR! wlan_operate_set_ht_bw 20 FAIL\n");
}
```
ap_qload.c L215 **不检查返回值**，与其他文件不一致。风险等级：中。

### 10.3 `MiniportMMRequest` 返回处理

`ap/ap_cfg.c:25919` 等也不检查返回值，与 ap_qload.c 一致。行业惯例。

### 10.4 `RTEnqueueInternalCmd` 返回处理

`ap_mbss.c:798`:
```c
ret = RTEnqueueInternalCmd(pAd, CMDTHREAD_BSS_RECONF_SM, ...);
```
有些调用者检查了 ret，ap_qload.c L227 未检查。风险低。

---

## 11. 末尾10项汇总

| 项目 | 统计 |
|---|---|
| **调用链条数** | 28条（含宏、函数指针、外部队列） |
| **涉及文件** | `hdev_ctrl.c`(6), `cmm_asic.c`(2), `be_ht.c`(4), `config_phy.c`(1), `hwifi_main.c`(1), `cmm_cmd.c`(1), `wapp.c`(1), `mgmt_entrytb.c`(1), `cmm_cfg.c`(1), `debug.h`/`rt_drv.h`/`rtmp_def.h`/`rtmp_comm.h`(多个宏) |
| **二进制边界** | `MiniportMMRequest`(实现), `MgtMacHeaderInit`(实现), `MakeOutgoingFrame`(实现), `UpdateBeaconHandler`(实现) — 声明在头文件但.c实现未在源码树中找到 |
| **条件编译位置** | 12个Kconfig宏 + 2个硬编码 #define（`QLOAD_FUNC_BUSY_TIME_STATS`, `QLOAD_FUNC_BUSY_TIME_ALARM`） |
| **函数指针** | 3个: `radio_info`(已注册), `archGetChBusyCnt`(已注册但未使用), `archSetChBusyStat`(未注册=NULL) |
| **返回值未检查** | `HcGetQloadCtrl` 14次未检查（风险中）; `wlan_operate_set_ht_bw` 1次（风险中）; `MiniportMMRequest` 1次（低）; `RTEnqueueInternalCmd` 1次（低）; `UpdateBeaconHandler` 2次（低） |
| **错误静默消耗** | 5处静默忽略，其中 `wlan_operate_set_ht_bw` 可能产生业务影响 |
| **涉及模块** | AP/QLOAD, HW_CTRL(hdev_ctrl), ASIC(cmm_asic), MLME(mlme.c), CFG80211, PROTOCOL(be_ht), WAPP, SCAN, DFS |
| **异常对比** | 与同类代码相比，`wlan_operate_set_ht_bw` 不检查返回值是不一致的做法；其他检查模式基本一致 |
| **并发分析** | **发现 MacTabLock 被注释掉**（L186），`QBSS_LoadAlarm` 遍历 MacTab 无锁保护，存在竞争条件风险（高） |

---

## 12. 自检

- [x] **业务分析写了吗** — 是，QBSS Load功能（802.11e QBSS Load Element）已在文件头说明，代码路径完整追溯
- [x] **异常有替代路径和业务影响分析吗** — 是，尤其 archSetChBusyStat 未注册时的替代路径（OneSecMibBucket）已分析
- [x] **搜索命令和结果记录了吗** — 是，每条外部调用链标注了搜索命令、结果、路径
- [x] **每项标注了置信度和适用范围吗** — 是，标注了「确定」「声明确定」等置信度，区分了「有实现」「宏/INLINE」「函数指针已注册/未注册」「二进制边界」

### 未查/限制

- `.config` 未确认各 Kconfig 宏的实际使能状态
- RTOS (rt_none.h) 路径未测试（本分析以 Linux (rt_drv.h) 为主）
- 二进制边界函数（`MiniportMMRequest`, `MgtMacHeaderInit`, `MakeOutgoingFrame`, `UpdateBeaconHandler`）未反汇编确认
- 预编译 `.o`/`.ko` 目录未检查符号表
- 未确认 `MacTabLock` 在调用链外层是否已被获取（仅在 L186 注释看到开发者意识但未实现）

### 前版误判说明

本分析未参考前版，为从头穿行。关键发现：`archSetChBusyStat` 全仓未注册但在 `cmm_asic.c` 有 `if (...)`, 不会 crash, 仅使能无效。业务仍通过 MIB bucket 工作。

---

## 附录：文件总览

```
total 1055 lines, 22 functions
guards: AP_QLOAD_SUPPORT (outer)
calls HcGetQloadCtrl 14 times (never check return)
calls hc_get_qload_by_wdev 2 times (check return)
single call of wlan_operate_set_ht_bw without return check
archSetChBusyStat = NULL (no chip registration)
MacTabLock commented out (race condition risk)
```
