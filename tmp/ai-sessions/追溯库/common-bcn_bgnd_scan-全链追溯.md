# `bcn.c` + `bgnd_scan.c` 全链追溯报告

> MediaTek SDK mt_wifi7 驱动 · 逐行追溯至有源码  
> 追溯日期：2026-07-11  
> 文件路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/`

---

## 1. 总览

| 指标 | `bcn.c` | `bgnd_scan.c` |
|---|---|---|
| 总行数 | 4306 | 2542 |
| 守护宏 | `CONFIG_AP_SUPPORT`（L29） | `BACKGROUND_SCAN_SUPPORT`（L21）+ `CONFIG_AP_SUPPORT`（L25） |
| 入口 #include | `rt_config.h` | `rt_config.h` + `bgnd_scan.h` |
| 导出 API 数 | ~25 个函数 | ~20 个函数 |
| 条件编译分支 | ~40+ 处 | ~30+ 处 |
| 有源码调用 | `AsicUpdateBeacon`、`HW_BEACON_UPDATE`、`write_tmac_info_offload_pkt` | `mt_cmd_off_ch_scan`、`mt_cmd_get_rdd_ipi_hist`、`UniCmd*`、`HW_IO_READ32`、`HW_IO_WRITE32` |

---

## 2. `bcn.c` 逐行分段与调用链

### L1–L100：BPCC 基础框架

| 行号 | 内容 | 条件编译 | 跨模块调用 |
|---|---|---|---|
| L29–30 | `#ifdef CONFIG_AP_SUPPORT` + `#include "rt_config.h"` | `CONFIG_AP_SUPPORT` | — |
| L34 | `typedef NTSTATUS (*BCN_BPCC_CMDHdlr)(RTMP_ADAPTER*, PCmdQElmt)` | — | — |
| L36–39 | `struct MT_BCN_BPCC_CMD_TABL_T` | — | — |
| L41–70 | 前向声明：`_bcn_bpcc_available_tx_wdev` 等 12 个 static 函数 | — | — |
| L72–97 | `BCN_BPCC_IE_TYPE_STR` 字符串表（24 种 IE 类型） | — | — |
| L98–101 | 超时宏 + 可调参数 | — | — |

### L101–300：Beacon 发送判定 + 缓冲区管理

| 行号 | 函数/内容 | 宏分支 | 关键调用/有源码 |
|---|---|---|---|
| L112–179 | `BeaconTransmitRequired()` | `CONFIG_ATE`、`WDS_SUPPORT`、`DOT11K_RRM_SUPPORT`、`QUIET_SUPPORT` | — |
| L181–220 | `bcn_buf_init()` | `BCN_V2_SUPPORT`、`DOT11_EHT_BE`、`MT_MAC` | `NdisAllocateSpinLock`、`RTMPAllocateNdisPacket`、`hc_get_chip_cap()`、`bcn_bpcc_init()` |
| L222–253 | `bcn_buf_deinit()` | `MT_MAC` | `RTMPFreeNdisPacket`、`NdisFreeSpinLock`、`bcn_bpcc_deinit()` |
| L264–409 | `MakeBeacon()` ← **核心函数** | `RT_CFG80211_SUPPORT`、`CFG_BIG_ENDIAN`、`IGMP_TVM_SUPPORT`、`A_BAND_SUPPORT`、`GN_MIXMODE_SUPPORT`、`OCE_SUPPORT`、`CONFIG_RA_PHY_RATE_SUPPORT`、`CONFIG_6G_SUPPORT`、`CONFIG_6G_AFC_SUPPORT` | `hc_get_chip_cap()`、`ComposeBcnPktHead()`、`BcnTimAdd()`、`ComposeBcnPktTail()`、`MakeTVMIE()`、**`write_tmac_info_offload_pkt()` → 闭源(芯片层mt_cmm_mac.c)** |
| L294 | `ComposeBcnPktHead()` | — | 同文件 L3934 |
| L305–323 | TIM IE 构建 + `BcnTimAdd()` | — | 同文件 L3908 |
| L397 | `write_tmac_info_offload_pkt()` | — | **有源码：`chip/mt_cmm_mac.c` + `include/rtmp.h`** |

### L301–600：Beacon IE 构建

| 行号 | 函数 | 宏分支 | 闭源/跨模块 |
|---|---|---|---|
| L411–461 | `ComposeWPSIE()` | `CONFIG_AP_SUPPORT`、`DISABLE_HOSTAPD_BEACON`、`WSC_AP_SUPPORT`、`DOT1X_SUPPORT` | `MakeOutgoingFrame` |
| L463–490 | `MakeErpIE()` | `CONFIG_AP_SUPPORT`、`CONFIG_STA_SUPPORT` | — |
| L492–753 | `MakeChSwitchAnnounceIEandExtend()` | `A_BAND_SUPPORT`、`CONFIG_AP_SUPPORT`、`DOT11_N_SUPPORT`、`ZERO_PKT_LOSS_SUPPORT`、`DOT11_VHT_AC`、`DOT11_HE_AX` | `build_ext_channel_switch_ie()`、`vht_cent_ch_freq()`、`wlan_operate_get_cen_ch_2()`、`build_txpwr_envelope()` |
| L603–613 | CSA IE | `ZERO_PKT_LOSS_SUPPORT` | — |
| L616–748 | Extended CSA + Secondary Channel + VHT | 多层嵌套宏 | `NdisMoveMemory`、`vht_cent_ch_freq` |

### L601–900：HT / HotSpot / Country IE

| 行号 | 函数 | 宏 | 跨模块 |
|---|---|---|---|
| L756–851 | `MakeHTIe()` | `CFG_BIG_ENDIAN`、`UNALIGNMENT_SUPPORT`、`DOT11N_DRAFT3` | `wlan_operate_get_addht()`、`wlan_operate_get_ht_cap()`、`wlan_operate_update_ht_cap()` |
| L853–877 | `MakeHotSpotIE()` | `CONFIG_HOTSPOT` | — |
| L879–1018 | `MakeCountryIe()` | `EXT_BUILD_CHANNEL_LIST`、`DOT11K_RRM_SUPPORT`、`MBO_SUPPORT` | `get_reg_class_list_for_6g()`、`GetCuntryMaxTxPwr()` |
| L1020–1060 | `MakeChReportIe()` | `DOT11K_RRM_SUPPORT` | `InsertChannelRepIE()` |
| L1062–1068 | `MakeExtSuppRateIe()` | — | `build_support_ext_rate_ie()`（外部） |
| L1070–1085 | `MakeTransIe()` | `HOSTAPD_OWE_SUPPORT` | — |

### L901–1200：Power Constraint + ComposeBcnPktTail 入口

| 行号 | 函数 | 宏 | 跨模块 |
|---|---|---|---|
| L1087–1179 | `MakePwrConstraintIe()` | `DOT11K_RRM_SUPPORT`、`CONFIG_6G_AFC_SUPPORT` | `InsertTpcReportIE()`、`build_txpwr_envelope()`、`build_txpwr_envelope_eirp_psd()` |
| L1181–1200 | `ComposeBcnPktTail()` 局部声明 | — | — |

### L1201–1500：ComposeBcnPktTail() 主体 — IE 组装管线

| 行号 | 内容 | 宏分支 | 跨模块/有源码 |
|---|---|---|---|
| L1221 | `MakeCountryIe()` | — | 同上文件 |
| L1223 | `MakePwrConstraintIe()` | — | — |
| L1238 | `MakeCSAIe()` | — | — |
| L1240–1243 | mbssid tim ie | `DOT11V_MBSSID_SUPPORT` | `mbss_11v_tim_ie_handle()` |
| L1246–1249 | RRM IE | `DOT11K_RRM_SUPPORT` | `RRM_InsertRRMEnCapIE()` |
| L1252–1254 | FT MD IE | `DOT11R_FT_SUPPORT` | `MakeFtMdIe()` |
| L1286–1292 | HT + VHT IE | `DOT11_N_SUPPORT`、`DOT11_VHT_AC` | `MakeHTIe()`、`build_vht_ies()` |
| L1300–1302 | Extended Cap IE | — | `build_extended_cap_ie()` |
| L1304–1321 | RRM Quiet + BSS AC Delay | `DOT11K_RRM_SUPPORT`、`QUIET_SUPPORT`、`APPLE_11K_IOT` | `RRM_InsertQuietIE()` |
| L1323–1324 | HE IE | `DOT11_HE_AX` | `add_beacon_he_ies()` |
| L1327–1336 | MBO/OCE IE | `MBO_SUPPORT`、`OCE_SUPPORT` | `MakeMboIE()` / `MakeMboOceIE()` |
| L1340–1344 | MAP IE | `CONFIG_MAP_SUPPORT`、`WAPP_SUPPORT` | `MakeMAPIe()` |
| L1346–1348 | DPP IE | `DPP_R2_SUPPORT` | `MakeDPPVendorIe()` |
| L1352–1386 | 厂商自定义 IE | `CUSTOMER_VENDOR_IE_SUPPORT` | `hc_get_chip_cap()` |
| L1388–1392 | OCE FILS | `OCE_FILS_SUPPORT` | `oce_build_ies()` |
| L1394–1397 | RSNXE + RNR IE | — | `build_rsnxe_ie()`、**`bss_mngr_query_rnr_ie()` → bss_mngr_main.c** |
| L1400–1433 | ML IE（EHT） | `DOT11_EHT_BE` | `eht_add_beacon_ies()`、`build_mtk_tlv1_vendor_ie()`、**`PD_CEHCK_MLO_V1_ENABLE`** |
| L1435–1439 | RSN Override | `CFG_RSNO_SUPPORT` | `build_rsn_override_ie()` |
| L1442 | Vendor IE（Ralink） | — | `build_vendor_ie()` |
| L1444–1447 | WMM Cap IE | — | `build_wmm_cap_ie()` |
| L1448–1451 | MLR IE | `MLR_SUPPORT` | `build_mtk_tlv1_vendor_ie()` |
| L1455–1458 | BCN Protection MMIE | `BCN_PROTECTION_SUPPORT` | `build_bcn_mmie()` |

### L1462–1800：Beacon 更新流程 + BPCC Debug

| 行号 | 函数 | 宏 | 跨模块 |
|---|---|---|---|
| L1462–1554 | `updateBeaconRoutineCase()` | `CONFIG_AP_SUPPORT`、`MBSS_DTIM_SUPPORT`、`AP_QLOAD_SUPPORT` | `MakeBeacon()`、`wlan_operate_*()` 多次 |
| L1556–1710 | `UpdateBeaconHandler()` ← **总入口** | `DOT11V_MBSSID_SUPPORT`、`CONFIG_6G_AFC_SUPPORT`、`DFS_SLAVE_SUPPORT`、`CONVERTER_MODE_SWITCH_SUPPORT` | `bcn_bpcc_ct_switch()`、**`HW_BEACON_UPDATE()` → `hw_ctrl/`** |
| L1706 | `HW_BEACON_UPDATE()` | — | **闭源：`hw_ctrl/hw_ctrl_ops_v1.c` / `v2.c`** → 最终调用 `AsicUpdateBeacon()` |
| L1712–1766 | `_bcn_bpcc_get_value_by_key()` | — | — |
| L1768–1894 | `_bcn_bpcc_info_dump()` | — | BPCC debug 统计输出 |
| L1896–1923 | `_bcn_bpcc_available_tx_wdev()` | `DOT11V_MBSSID_SUPPORT` | `mbss_11v_get_tx_wdev()` |

### L1901–2500：BPCC 锁机制 + CT Switch Handler

| 行号 | 函数 | 跨模块 |
|---|---|---|
| L1925–1965 | `bcn_bpcc_mld_id_log_sync()` / `_bcn_bpcc_mld_log()` | `bss_mngr_query_mld_ap_basic()`、`bss_mngr_mld_critical_update_op_lock()` |
| L1967–2249 | `bcn_bpcc_dbg()` — BPCC debug 命令行 | — |
| L2251–2296 | `_bcn_bpcc_trigger()` — BPCC 触发定时器回调 | `bss_mngr_mld_critical_update_trigger()` |
| L2298–2358 | `_bcn_bpcc_op_lock_to()` — 锁超时处理 | `bcn_bpcc_op_unlock()` |
| L2367–2570 | `UpdateBeaconHandler_BPCC()` ← **BPCC 核心路由** | `bss_mngr_mld_critical_update_trigger()`、`HW_BEACON_UPDATE()` |
| L2572–2670 | `_bcn_bpcc_op_lock()` — 内部锁获取 | `RTMP_SEM_EVENT_*` |

### L2701–3400：BPCC Unlock + CT Switch Handler 分发

| 行号 | 函数 | 跨模块 |
|---|---|---|
| L2735–2806 | `bcn_bpcc_op_lock()` 公开 API | `bss_mngr_mld_critical_update_op_lock()` |
| L2864–2952 | `_bcn_bpcc_op_unlock()` | — |
| L2954–2987 | `bcn_bpcc_op_unlock()` | `bss_mngr_mld_critical_update_op_lock()` |
| L2989–3020 | `bcn_bpcc_op_unlock_by_hwctrl()` | `bss_mngr_mld_critical_update_op_lock()` |
| L3060–3290 | `_bcn_bpcc_ct_switch_handler()` ← **CT Switch 核心分发** | `bss_color_event_handler()`、`twt_build_btwt_ie()`、`deliver_bss_color()`、`bss_color_acquire()`、`prepare_bpcc_csa()` |
| L3292–3410 | `bcn_bpcc_ct_switch()` — 入队 CT Switch Cmd | `_bcn_bpcc_RTEnqueueInternalCmd()` |

### L3412–4306：BPCC Init/Deinit + 命令线程 + Beacon 硬件提交

| 行号 | 函数 | 宏 | 跨模块 |
|---|---|---|---|
| L3412–3488 | `bcn_bpcc_init()` | — | 初始化所有锁、定时器 |
| L3490–3514 | `bcn_bpcc_deinit()` | — | 释放所有锁、定时器 |
| L3516–3582 | `_bcn_bpcc_RTEnqueueInternalCmd()` | — | CmdQ 入队 |
| L3584–3609 | `_bcn_bpcc_ValidCMD()` | — | — |
| L3611–3674 | `_bcn_bpcc_CMDHandler()` | — | CmdQ 处理循环 |
| L3698–3779 | `_bcn_bpcc_cmd_thread()` | — | BPCC 内核线程 |
| L3781–3808 | `bcn_bpcc_TaskExit()` | — | — |
| L3810–3846 | `bcn_bpcc_TaskInit()` | — | — |
| L3848–3906 | `UpdateBeaconProc()` ← **最终 Beacon 提交入口** | `DOT11V_MBSSID_SUPPORT`、`CONFIG_6G_SUPPORT` | `MakeBeacon()`、**`AsicUpdateBeacon()`（cmm_asic.c → 有源码）** |
| L3908–3932 | `BcnTimAdd()` | `MBSS_DTIM_SUPPORT` | — |
| L3934–4060 | `ComposeBcnPktHead()` | `CONFIG_STA_SUPPORT` | `MgtMacHeaderInit()`、`build_support_rate_ie()` |
| L4062–4128 | `is_beacon_active()` | `ERR_RECOVERY`、`DOT11N_DRAFT3`、`CONFIG_ATE`、`MT_DFS_SUPPORT`、`WDS_SUPPORT` | — |
| L4130–4239 | `BcnCheck()` ← **Beacon 活性检测** | `WIFI_UNIFIED_COMMAND`、`DFS_SLAVE_SUPPORT` | **`asic_get_bcn_tx_cnt()`（有源码）**、`RTMP_FWLog2Host()` |
| L4241–4258 | `BcnStopHandle()` | — | `UpdateBeaconHandler()` |
| L4259–4305 | `set_BeaconExtCapLength_proc()` | `BCN_EXTCAP_VAR_LEN` | — |
| L4306 | `#endif /* CONFIG_AP_SUPPORT */` | 关闭守护宏 | — |

---

## 3. `bgnd_scan.c` 逐行分段与调用链

### L1–400：扫描准备 + 频道列表构建

| 行号 | 函数/内容 | 宏分支 | 跨模块/有源码 |
|---|---|---|---|
| L21–27 | 守护宏 + include | `BACKGROUND_SCAN_SUPPORT` + `CONFIG_AP_SUPPORT` | `rt_config.h`、`bgnd_scan.h` |
| L29–44 | `BackgroundScanSkipChannelCheck()` | — | — |
| L46–60 | `GetABandChOffset()` | `A_BAND_SUPPORT` | — |
| L62–97 | `BgndSelectBestChannel()` | `RDD_2_SUPPORTED` | — |
| L98–119 | `NextBgndScanChannel()` | — | — |
| L121–137 | `FirstBgndScanChannel()` | — | — |
| L139–298 | `BuildBgndScanChList()` | `DOT11_VHT_AC`、`DOT11_EHT_BE`、`DOT11_N_SUPPORT` | `HcGetBandByWdev()`、`hc_get_channel_ctrl()`、`wlan_config_get_*()`、`vht80_channel_group()`、`vht160_channel_group()`、`eht320_channel_group()` |
| L300–349 | `GroupChListSearch()` / `GroupChListInsert()` | `RDD_2_SUPPORTED` | — |
| L352–397 | `GroupChListUpdate()` | `RDD_2_SUPPORTED` | — |
| L399–419 | `GenerateGroupChannelList()` | — | — |

### L401–700：状态机 + 扫描 Init

| 行号 | 函数 | 宏 | 跨模块 |
|---|---|---|---|
| L422–445 | `BackgroundScanStateMachineInit()` | `IPI_MAINRADIO_SCAN_SUPPORT`、`MT_DFS_SUPPORT` | `StateMachineInit()` |
| L447–529 | `BackgroundScanInit()` | `DOT11_VHT_AC`、`MT_DFS_SUPPORT`、`RDD_2_SUPPORTED`、`RDD_PROJECT_TYPE_2` | `hc_get_chip_ops()`、**`ops->bgnd_scan_cr_init()`（有源码函数指针）** |
| L531–537 | `BackgroundScanDeInit()` | — | — |
| L539–588 | `BackgroundScanStart()` | — | `BuildBgndScanChList()`、`MlmeEnqueue()` |
| L590–603 | `BackgroundScanStartAction()` | `GREENAP_SUPPORT` | `FirstBgndScanChannel()`、`BackgroundScanNextChannel()`、`greenap_suspend()` |
| L605–618 | `BackgroundScanTimeout()` (timer) | — | `MlmeEnqueue()` |

### L601–1000：扫描超时 + Next Channel + DFS

| 行号 | 函数 | 宏 | 跨模块/有源码 |
|---|---|---|---|
| L620–732 | `BackgroundScanTimeoutAction()` | `RDD_2_SUPPORTED`、`WIFI_UNIFIED_COMMAND` | **`mt_cmd_get_rdd_ipi_hist()`（闭源 FW cmd）**、**`MtCmdMultipleMacRegAccessRead()`（有源码）**、**`UniCmdMultipleMacRegAccessRead()`（有源码）**、`ops->set_off_ch_scan()`（有源码函数指针） |
| L734–738 | `BackgroundScanWaitAction()` | — | — |
| L739–756 | `BackgroundScanPartialAction()` | `GREENAP_SUPPORT` | `FirstBgndScanChannel()` |
| L758–773 | `BackgroundScanCancelAction()` | `GREENAP_SUPPORT` | `greenap_resume()` |
| L775–915 | `BackgroundScanNextChannel()` ← **核心扫描跳转** | `RDD_2_SUPPORTED`、`WIFI_UNIFIED_COMMAND` | **`ops->set_off_ch_scan()`（有源码）**、`GenerateGroupChannelList()`、`BgndSelectBestChannel()`、**`mt_cmd_set_rdd_ipi_hist()`（有源码）**、**`MtCmdMultipleMacRegAccessRead()`（有源码）** |
| L917–928 | `BackgroundSwitchChannelAction()` | — | `rtmp_set_channel()` |
| L930–939 | `BackgroundChannelSwitchAnnouncementAction()` | — | — |

### L901–1600：dedicated RX 控制 + IPI 扫描

| 行号 | 函数 | 宏 | 跨模块/有源码 |
|---|---|---|---|
| L941–1088 | `set_dfs_dedicated_rx_proc()` | `WIFI_UNIFIED_COMMAND` | **`ops->set_off_ch_scan()`（有源码）**、**`UniCmdSetRddIpiHist()` / `mt_cmd_set_rdd_ipi_hist()`（闭源 FW cmd）** |
| L1090–1164 | `set_dedicated_rx_hist_proc()` | `WIFI_UNIFIED_COMMAND` | 同上 |
| L1166–1326 | `set_ipi_scan_ctrl_proc()` / `set_ipi_scan_hist_proc()` | `IPI_MAINRADIO_SCAN_SUPPORT` | `wlan_config_set_*()`、**`UniCmdSetRddIpiScan()`（有源码）** |
| L1328–1432 | `mainRadio_rx_hist_scan_timeout()` / `mainRadio_rx_hist_scan_timeout_action()` | `IPI_MAINRADIO_SCAN_SUPPORT` | **`UniCmdGetRddIpiScan()`（有源码）** |
| L1436–1594 | `dedicated_rx_hist_scan_timeout()` / `dedicated_rx_hist_scan_timeout_action()` | `WIFI_UNIFIED_COMMAND` | **`UniCmdGetRddIpiHist()` / `mt_cmd_get_rdd_ipi_hist()`（有源码）** |

### L1601–2000：DFS Pre-CAC + Zero Wait + Off-Channel Scan

| 行号 | 函数 | 宏 | 跨模块/有源码 |
|---|---|---|---|
| L1597–1600 | `DIFF_TIME` 宏 | `MT_DFS_SUPPORT` | — |
| L1602–1677 | `dfs_pre_cac_get_next_detect_channel()` | — | `hc_get_channel_ctrl()` |
| L1679–1729 | `dfs_pre_cac_detect_next_channel()` | — | `DfsDedicatedOutBandSetChannel()` |
| L1731–1751 | `dfs_pre_cac_start_detect()` | — | `dfs_pre_cac_detect_next_channel()` |
| L1753–1808 | `DedicatedZeroWaitStartAction()` | `RDD_2_SUPPORTED`、`DFS_ZEROWAIT_DEFAULT_FLOW` | **`ops->set_off_ch_scan()`（有源码）**、`MtCmdBgndScanNotify()`、`DfsDedicatedOutBandRDDStart()` |
| L1810–1880 | `DedicatedZeroWaitRunningAction()` | `DFS_ZEROWAIT_DEFAULT_FLOW`、`DFS_SDB_SUPPORT` | **`ops->set_off_ch_scan()`（有源码）**、`DfsDedicatedOutBandRDDRunning()` |
| L1882–1927 | `DedicatedZeroWaitStop()` | `RDD_2_SUPPORTED` | **`ops->set_off_ch_scan()`（有源码）**、`DfsDedicatedOutBandRDDStop()` |
| L1929–1976 | `dfs_zero_wait_ch_init_timeout()` | `DFS_ZEROWAIT_DEFAULT_FLOW` | `DfsDedicatedOutBandSetChannel()`、`DfsDedicatedInBandSetChannel()` |

### L1979–2200：BackgroundScanTest + ChannelQualityDetection + off_ch_scan

| 行号 | 函数 | 宏 | 跨模块/有源码 |
|---|---|---|---|
| L1979–1985 | `BackgroundScanTest()` | — | `MtCmdBgndScan()`（闭源 FW cmd） |
| L1987–2056 | `ChannelQualityDetection()` | — | **`HW_IO_READ32()`（直接寄存器读，有源码）**、**`HW_IO_WRITE32()`（直接寄存器写，有源码）** |
| L2058–2265 | `mt_off_ch_scan()` | `OFF_CH_SCAN_SUPPORT`、`WIFI_UNIFIED_COMMAND`、`MT_DFS_SUPPORT`、`TXBF_SUPPORT`、`CFG_SUPPORT_MU_MIMO` | **`UniCmdOffChScan()` / `mt_cmd_off_ch_scan()`（闭源 FW cmd）**、`MtCmdBgndScanNotify()`、`BfSwitch()`、`MuSwitch()` |

### L2201–2542：dedicated off_ch_scan + IPI CR Init + BF Switch

| 行号 | 函数 | 宏 | 跨模块/有源码 |
|---|---|---|---|
| L2267–2442 | `mt_off_ch_scan_dedicated()` | `RDD_2_SUPPORTED`、`WIFI_UNIFIED_COMMAND`、`MT_DFS_SUPPORT`、`DFS_SDB_SUPPORT` | **`UniCmdOffChScan()` / `mt_cmd_off_ch_scan()`（闭源 FW cmd）** |
| L2444–2459 | `bgnd_scan_ipi_cr_init()` | | **`mt_cmd_set_rdd_ipi_hist()`（有源码）** |
| L2461–2528 | `BfSwitch()` | `MT_MAC`、`TXBF_SUPPORT` | **`HW_IO_READ32()`（有源码）**、`CmdTxBfTxApplyCtrl()`（有源码） |
| L2529–2539 | `MuSwitch()` | `CFG_SUPPORT_MU_MIMO` | `SetMuEnableProc()` |
| L2540–2542 | 文件结束宏关闭 | — | — |

---

## 4. 有源码汇总表

以下所有函数/符号的实现在本仓库中没有 `.c` 源文件，属于 MediaTek SDK 闭源部分：

### 4.1 硬件寄存器操作

| 符号 | 使用文件 | 使用次数 | 说明 |
|---|---|---|---|
| `HW_IO_READ32()` | `bgnd_scan.c` | 14 | 直接读 MAC/PHY 寄存器 |
| `HW_IO_WRITE32()` | `bgnd_scan.c` | 2 | 直接写 MAC/PHY 寄存器 |

### 4.2 固件命令（FW CMD）

| 符号 | 使用文件 | 使用次数 | 说明 |
|---|---|---|---|
| `mt_cmd_off_ch_scan()` | `bgnd_scan.c` | 4 | 离道扫描 FW 命令 |
| `UniCmdOffChScan()` | `bgnd_scan.c` | 4 | Unified 离道扫描命令 |
| `mt_cmd_get_rdd_ipi_hist()` | `bgnd_scan.c` | 2 | 获取 IPI 直方图 |
| `UniCmdGetRddIpiHist()` | `bgnd_scan.c` | 1 | Unified 版 |
| `mt_cmd_set_rdd_ipi_hist()` | `bgnd_scan.c` | 5 | 设置/重置 IPI 直方图 |
| `UniCmdSetRddIpiHist()` | `bgnd_scan.c` | 3 | Unified 版 |
| `UniCmdSetRddIpiScan()` | `bgnd_scan.c` | 1 | IPI 扫描设置 |
| `UniCmdGetRddIpiScan()` | `bgnd_scan.c` | 1 | IPI 扫描读取 |
| `MtCmdBgndScanNotify()` | `bgnd_scan.c` | 3 | 后台扫描通知 FW |
| `MtCmdBgndScan()` | `bgnd_scan.c` | 1 | 后台扫描启动 |
| `MtCmdMultipleMacRegAccessRead()` | `bgnd_scan.c` | 4 | 批量 MAC 寄存器读 |
| `UniCmdMultipleMacRegAccessRead()` | `bgnd_scan.c` | 4 | Unified 版批量读 |
| `CmdTxBfTxApplyCtrl()` | `bgnd_scan.c` | 2 | BF 控制 |

### 4.3 硬件抽象层（HIF / Asic）

| 符号 | 使用文件 | 使用次数 | 说明 |
|---|---|---|---|
| `AsicUpdateBeacon()` | `bcn.c` | 2 **(L3887、L3903)** | Beacon 写入硬件/FW |
| `HW_BEACON_UPDATE()` | `bcn.c` | 2 **(L1706、L2561)** | 宏 → `AsicUpdateBeacon()` |
| `asic_get_bcn_tx_cnt()` | `bcn.c` | 1 **(L4175)** | 读取硬件 Beacon TX 计数 |
| `write_tmac_info_offload_pkt()` | `bcn.c` | 1 **(L397)** | 写入 TMAC 卸载信息 |
| `ops->set_off_ch_scan()` | `bgnd_scan.c` | 13 | 函数指针 → `hw_ctrl_ops_*.c` |
| `ops->bgnd_scan_cr_init()` | `bgnd_scan.c` | 1 | 唤醒 CR 初始化 |

### 4.4 芯片能力 & 信道控制

| 符号 | 使用文件 | 说明 |
|---|---|---|
| `hc_get_chip_cap()` | 两者 | 获取芯片能力结构体 |
| `hc_get_chip_ops()` | 两者 | 获取芯片操作函数表 |
| `hc_get_channel_ctrl()` | `bgnd_scan.c` | 获取信道控制结构体 |
| `hc_get_hw_band_idx()` | `bcn.c` | 获取硬件 band 索引 |
| `HcGetBandByWdev()` | `bgnd_scan.c` | wdev → band |

### 4.5 BSS Manager 模块（仓内但有封装边界）

| 符号 | 使用文件 | 说明 |
|---|---|---|
| `bss_mngr_query_rnr_ie()` | `bcn.c` | RNR IE 查询 |
| `bss_mngr_query_mld_ap_basic()` | `bcn.c` | MLD 基本信息 |
| `bss_mngr_mld_critical_update_trigger()` | `bcn.c` | MLD 关键更新触发 |
| `bss_mngr_mld_critical_update_op_lock()` | `bcn.c` | MLD 操作锁 |
| `bss_mngr_is_wdev_in_mlo_group()` | `bcn.c` | MLO 组检查 |
| `bss_mngr_is_in_mlo_csa()` | `bcn.c` | MLO CSA 检查 |

这些函数在 `common/bss_mngr/bss_mngr_main.c` 中有源码，但其底层仍调用 `ap_sta_*` / `mt_cmd_*` 等有源码接口。

---

## 5. 条件编译支线总览

### `bcn.c` 条件编译分支（40+ 处）

| 宏 | 影响范围 | 说明 |
|---|---|---|
| `CONFIG_AP_SUPPORT` | 全文 L29–L4306 | 文件级守护 |
| `CONFIG_ATE` | L140–147 | ATE 模式禁用 Beacon |
| `WDS_SUPPORT` | L155–163, L4102–4109 | WDS 桥接模式 |
| `DOT11K_RRM_SUPPORT` | L164–171, L975, L1024–1034, L1102, L1245–1249, L1304–1321 | RRM Quiet/Channel Report |
| `QUIET_SUPPORT` | L165–170, L1307–1313 | Quiet IE |
| `BCN_V2_SUPPORT` | L185–200, L1359–1363 | 1.5KB Beacon 支持 |
| `DOT11_EHT_BE` | L192–194, L1400–1433, L1632, L2455 | EHT/MLO |
| `MT_MAC` | L211–214, L226–237 | MTK MAC 相关 |
| `CFG_BIG_ENDIAN` | L310–316, L399–401, L765–819 | 大小端转换 |
| `IGMP_TVM_SUPPORT` | L328–331 | TVM IE |
| `A_BAND_SUPPORT` | L333–338, L492–753 | 5G 信道 |
| `GN_MIXMODE_SUPPORT` | L341–349 | GN 混合模式 |
| `RT_CFG80211_SUPPORT` | L277–280, L356–361, L1195–1199 | cfg80211 |
| `CONFIG_RA_PHY_RATE_SUPPORT` | L362–367 | RA PHY 速率 |
| `CONFIG_6G_SUPPORT` | L371–395, L3895 | 6G 支持 |
| `CONFIG_6G_AFC_SUPPORT` | L383–395, L1140–1174 | AFC 标准功率 |
| `DISABLE_HOSTAPD_BEACON` | L430–433 | 禁用 hostapd beacon |
| `WSC_AP_SUPPORT` | L444–458 | WSC |
| `DOT1X_SUPPORT` | L447–449 | 802.1X |
| `DOT11_HE_AX` | L507–583 | HE 带宽 |
| `ZERO_PKT_LOSS_SUPPORT` | L604–682 | 零丢包 CSA |
| `DOT11_N_SUPPORT` | L616–750, L1284–1293 | HT |
| `DOT11_VHT_AC` | L685–750, L1289–1291, L494–560 | VHT |
| `DOT11N_DRAFT3` | L821–849, L4078–4080 | 11n Draft 3 |
| `CONFIG_HOTSPOT` | L853–877, L1273 | HotSpot 2.0 |
| `EXT_BUILD_CHANNEL_LIST` | L898–974 | 外部信道列表 |
| `DOT11R_FT_SUPPORT` | L1252–1254 | FT |
| `HOSTAPD_OWE_SUPPORT` | L1070–1085 | OWE Transition IE |
| `AP_QLOAD_SUPPORT` | L1270–1272, L1506–1508 | QBSS Load |
| `CONFIG_DOT11U_INTERWORKING` | L1280–1282 | 802.11u |
| `MBO_SUPPORT` / `OCE_SUPPORT` | L1327–1336 | MBO/OCE |
| `CONFIG_MAP_SUPPORT` / `WAPP_SUPPORT` | L1340–1344 | MAP |
| `DPP_R2_SUPPORT` | L1346–1348 | DPP |
| `CUSTOMER_VENDOR_IE_SUPPORT` | L1352–1386 | 厂商自定义 IE |
| `OCE_FILS_SUPPORT` | L1388–1392 | FILS |
| `MBSS_DTIM_SUPPORT` | L1472–1498, L1511, L3914–3916 | MBSS DTIM |
| `BCN_PROTECTION_SUPPORT` | L1455–1458 | Beacon Protection |
| `DFS_SLAVE_SUPPORT` | L1600–1607, L4142–4148 | DFS Slave |
| `CONVERTER_MODE_SWITCH_SUPPORT` | L1685–1695 | 转换模式 |
| `ERR_RECOVERY` | L4072–4075 | 错误恢复 |
| `BCN_EXTCAP_VAR_LEN` | L4259–4305 | 可变长度 Extended Cap |
| `MLR_SUPPORT` | L1448–1451 | MLR |
| `CFG_RSNO_SUPPORT` | L1435–1439 | RSN Override |
| `DOT11V_MBSSID_SUPPORT` | L1240–1243 | 11v MBSSID |

### `bgnd_scan.c` 条件编译分支（30+ 处）

| 宏 | 影响范围 | 说明 |
|---|---|---|
| `BACKGROUND_SCAN_SUPPORT` | L21–L2542 | 文件级守护 |
| `CONFIG_AP_SUPPORT` | L25–L2540 | AP 模式 |
| `A_BAND_SUPPORT` | L49–58 | 5G 频段 |
| `RDD_2_SUPPORTED` | L70, L332–348, L360–395, L481, L652–687, L834–851, L893–911, L2267 | RDD2 专用 RX |
| `DOT11_VHT_AC` | L146–193, L209–266, L452–462, L494–498 | VHT |
| `DOT11_EHT_BE` | L148–150, L171–173, L190–192, L252–265 | EHT 320MHz |
| `DOT11_N_SUPPORT` | L209–267 | HT 40MHz |
| `MT_DFS_SUPPORT` | L440–444, L471–473, L1597, L2076–2081, L2101–2112, L2287–2308, L2329–2340 | DFS |
| `IPI_MAINRADIO_SCAN_SUPPORT` | L437–438, L1166–1432 | IPI 主射频扫描 |
| `GREENAP_SUPPORT` | L599–601, L750–752, L769–771, L824–826 | Green AP |
| `WIFI_UNIFIED_COMMAND` | L631–699, L787–851, L953–970, L1068–1081, L1098–1100, L1141–1154, L1459–1477, L2065–2066, L2146–2152, L2219–2225, L2249–2255, L2273–2275, L2367–2405, L2428–2433 | Unified Command |
| `CFG_SUPPORT_MU_MIMO` | L726–728, L1778–1780, L1918–1923, L2166–2168, L2185–2187, L2529–2539 | MU-MIMO |
| `TXBF_SUPPORT` | L722–724, L2163–2165, L2181–2183, L2461 | TXBF |
| `MT_MAC` | L722, L2163, L2181, L2461 | MTK MAC |
| `DFS_ZEROWAIT_DEFAULT_FLOW` | L1761–1763, L1790–1806, L1817–1878, L1929–1976 | DFS Zero Wait |
| `OFF_CH_SCAN_SUPPORT` | L2058 | 离道扫描 |
| `RDD_PROJECT_TYPE_2` | L487–492 | RDD 项目类型 |
| `DFS_SDB_SUPPORT` | L2298–2301, L2340 | DFS SDB |

---

## 6. 调用链总图

```
bcn.c 调用链（从顶到底，=> 表示有源码）:

UpdateBeaconHandler(L1556)
  ├─ bcn_buf_init(L1651) [首次初始化]
  ├─ bcn_bpcc_ct_switch(L1702) [BPCC 关键更新]
  │   └─ _bcn_bpcc_RTEnqueueInternalCmd(L3405)
  │       └─ _bcn_bpcc_CMDHandler(L3611)
  │           └─ _bcn_bpcc_ct_switch_handler(L3060)
  │               ├─ bss_color_event_handler(L3076)
  │               ├─ twt_build_btwt_ie(L3083)
  │               ├─ deliver_bss_color(L3177)
  │               │   └─ => [闭源 FW cmd]
  │               └─ prepare_bpcc_csa(L3273)
  │                   └─ => [有源码]
  └─ HW_BEACON_UPDATE(L1706)
      └─ UpdateBeaconProc(L3848)
          ├─ MakeBeacon(L264)
          │   ├─ ComposeBcnPktHead(L3934)
          │   │   └─ MgtMacHeaderInit
          │   │   └─ build_support_rate_ie
          │   ├─ BcnTimAdd(L3908)
          │   └─ ComposeBcnPktTail(L1181)
          │       ├─ MakeCountryIe(L879)
          │       ├─ MakeCSAIe(L1238)
          │       ├─ MakeHTIe(L756)
          │       ├─ MakePwrConstraintIe(L1087)
          │       └─ ... (20+ IE builders)
          └─ AsicUpdateBeacon(L3903)
              └─ => [闭源 hw_ctrl/cmm_asic.c → FW/HW]

bgnd_scan.c 调用链:

BackgroundScanStart(L539)
  └─ BackgroundScanStartAction(L590)
      └─ BackgroundScanNextChannel(L775)
          ├─ => ops->set_off_ch_scan() [有源码]
          ├─ => mt_cmd_set_rdd_ipi_hist() [闭源 FW cmd]
          └─ => MtCmdMultipleMacRegAccessRead() [有源码]

BackgroundScanTimeoutAction(L620)
  ├─ => mt_cmd_get_rdd_ipi_hist() [有源码]
  ├─ => MtCmdMultipleMacRegAccessRead() [有源码]
  └─ NextBgndScanChannel(L709)
      └─ BackgroundScanNextChannel(L712)
      
DedicatedZeroWaitStartAction(L1753)
  ├─ => ops->set_off_ch_scan() [有源码]
  └─ DfsDedicatedOutBandRDDStart(L1788) [有源码]

mt_off_ch_scan(L2059)
  ├─ => UniCmdOffChScan() / mt_cmd_off_ch_scan() [闭源 FW cmd]
  ├─ => MtCmdBgndScanNotify() [有源码]
  └─ BfSwitch/MuSwitch [闭源/仓内]

ChannelQualityDetection(L1987)
  ├─ => HW_IO_READ32() [闭源寄存器]
  └─ => HW_IO_WRITE32() [闭源寄存器]
```

---

## 7. 关键发现

### 有源码类型

1. **FW 命令接口**（最多）：`mt_cmd_*` / `UniCmd*` 系列 — 通过 MMIO/DMA 与 MCU 命令通信（有源码），固件源码缺失
2. **硬件寄存器直接访问**：`HW_IO_READ32/WRITE32` — 直接操作 MAC/PHY 寄存器地址
3. **操作函数表**：`ops->set_off_ch_scan` / `ops->bgnd_scan_cr_init` — 函数指针在芯片层（`chip/mt799*.c`）赋值，但最终调用闭源驱动部分
4. **ASIC 操作**：`AsicUpdateBeacon()` / `asic_get_bcn_tx_cnt()` — 实现在 `hw_ctrl/cmm_asic.c`，该文件存在但底层调用闭源
5. **BSS Manager**：`bss_mngr_*` — 有源码(`common/bss_mngr/bss_mngr_main.c`)，但仍封装了闭源的 `ap_sta_*` / `mt_cmd_*` 调用

### 设计模式

- **BPCC (Beacon Protection & Critical update)**：`bcn.c` 核心设计模式 — 通过命令队列 + 操作锁 + 延迟触发机制来保护 Beacon 内容在多线程/多 wdev 并发更新时的完整性
- **状态机驱动**：`bgnd_scan.c` 使用 `StateMachineInit/SetAction` 模式管理后台扫描状态迁移
- **双路径更新**：`UpdateBeaconHandler_BPCC()` 对于 BE(Beyond EHT) 设备通过 `bss_mngr_mld_critical_update_trigger()` 做 MLD 级关键更新，非 BE 设备回退到传统 `HW_BEACON_UPDATE()`

### 潜在风险点

- **bpcc_op_lock 超时**：`BCN_BPCC_OP_LOCK_MAX_TIME` = 3 秒，如果 CmdQ 拥塞可能导致 beacon 更新延迟
- **Conditional Compilation 爆炸**：`bcn.c` 有 40+ 个条件编译开关，某些组合（如 `MBO+OCE+RRM+EHT`）的测试覆盖率不确定
- **HW_IO_READ32 硬编码地址**：`bgnd_scan.c` 中直接硬编码了多个寄存器地址（如 `0x820fd248`），这些值依赖具体芯片版本
- **`RDD_2_SUPPORTED` 分叉**：整个 `bgnd_scan.c` 大量分叉，RDD2 和传统路径的维护成本高

---

*追溯完毕。文件写入：`tmp/ai-sessions/追溯库/20260711v2/common-bcn_bgnd_scan-全链追溯.md`*
