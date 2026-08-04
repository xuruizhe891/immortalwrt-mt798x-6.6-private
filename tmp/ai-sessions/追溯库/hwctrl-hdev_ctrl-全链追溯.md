# `hdev_ctrl.c` 全链追溯报告

- **源文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hdev_ctrl.c` (2507 行)
- **分析时间**: 2026-07-11
- **关键头文件**: `include/hdev_ctrl.h`, `include/hw_ctrl/hdev/hdev_basic.h`, `include/hw_ctrl/hdev/hdev.h`, `include/hif/hif.h`, `hw_ctrl/hwifi_main.c`, `hif/mt_io.c`

---

## 一、文件结构总览（2507 行逐段展开）

### 段 1（L1–100）：初始化 / 退出 + dispatch 基础

| 行号 | 函数 | 角色 |
|------|------|------|
| 24–43 | `hdev_ctrl_init()` | **入口** — alloc `hdev_ctrl`, 设置 `priv=pAd`, 调用 `hif_core_ops_register()` |
| 48–58 | `hdev_ctrl_exit()` | 出口 — 解注册 ops, 释放 hw 资源, free |
| 60–72 | `hc_get_bssidx()` | → `ctrl->hdev_ops->get_bssidx(wdev)` |
| 74–87 | `hc_get_mac_dev()` | → `ctrl->hdev_ops->get_mac_dev(ad)` |
| 89–102 | `hc_get_mac_dev_by_bssidx()` | → `ctrl->hdev_ops->get_mac_dev_by_bss(ad, bss_idx)` |

### 段 2（L101–400）：WED / MCU / Radio 资源 / 信道

| 行号 | 函数 | 关键路径 |
|------|------|----------|
| 104–117 | `hc_init_rro_addr_elem_by_seid()` | `#ifdef WF_RESET_SUPPORT` → `hdev_ops->init_rro_addr_elem_by_seid` |
| 119–131 | `hc_set_wed_rmvl_per_sta()` | → `hdev_ops->set_wed_rmvl_per_sta` |
| 133–145 | `hc_set_wed_pn_check()` | → `hdev_ops->set_wed_pn_check` |
| 147–189 | `AndesSendCmdMsg()` | `#ifdef ERR_RECOVERY`; → `hdev_ops->mcu_tx`; fallback `chip_dbg->show_cmd_timeout_info` |
| 194–205 | `hdev_resource_init()` | → `hdev_ops->set_hw_ops` + `HdevHwResourceInit()` |
| 210–221 | `hdev_resource_exit()` | → `hdev_ops->clear_hw_ops` + `HdevHwResourceExit()` |
| 226–265 | `rc_radio_equal()` | 本地状态比较 |
| 268–334 | `hc_radio_res_request()` | **多条件编译分支**: `#ifdef ANTENNA_CONTROL_SUPPORT`, `ZERO_PKT_LOSS_SUPPORT`, `DFS_ADJ_BW_ZERO_WAIT`; → `hdev_ops->set_chan` |
| 340–409 | `HcAcquireGroupKeyWcid()` | `#ifdef CONFIG_VLAN_GTK_SUPPORT`; → `hdev_ops->add_bmc_sta` |

### 段 3（L401–700）：Radio / Wdev / MLD

| 行号 | 函数 | 关键路径 |
|------|------|----------|
| 412–418 | `HcAcquireGroupKeyWcid2()` | 直接返回 `wdev->tr_tb_idx2` |
| 423–438 | `hc_radio_query_by_wdev()` | → `hdev_ops->radio_info` |
| 443–457 | `HcIsRadioAcq()` | → `hdev_ops->radio_state` |
| 462–473 | `hw_start()` | → `hdev_ops->start` |
| 478–489 | `hw_stop()` | → `hdev_ops->stop` |
| 494–506 | `HcAcquireRadioForWdev()` | → `hdev_ops->add_interface` |
| 511–522 | `HcReleaseRadioForWdev()` | → `hdev_ops->remove_interface` |
| 524–592 | `HcAcquireMldRsc()` / `HcReleaseMldRsc()` / `HcAcquireMldLinkRsc()` / `HcReleaseMldLinkRsc()` | **`#ifdef DOT11_EHT_BE`** → `hdev_ops->add_mld/remove_mld/mld_add_link/mld_remove_link` |
| 594–605 | `HcGetBandByWdev()` | → `hdev_ops->get_link` |
| 610–622 | `HcSetRadioCurStatByWdev()` | → `hdev_ops->set_radio_state` |
| 624–638 | `HcGetBssMld()` | → `hdev_ops->get_bss_mld` |
| 643–657 | `hc_get_peer_mld()` | → `hdev_ops->get_peer_mld` |
| 659–675 | `hc_update_wdev()` | → `hdev_ops->update_wdev` |
| 678–691 | `hc_get_pe_ctrl()` | **`#ifdef DOT11_HE_AX`** 本地访问 `ctrl->HwResourceCfg.PhyCtrl.pe_ctrl` |
| 696–705 | `HcSetRadioCurStatByChannel()` | → `hdev_ops->set_radio_state_by_channel` |

### 段 4（L701–1000）：Radio 状态 / GreenAP / CSA

| 行号 | 函数 | 关键路径 |
|------|------|----------|
| 710–717 | `HcSetAllSupportedBandsRadioOff()` | 直接写 `rdev->pRadioCtrl->CurStat` |
| 722–729 | `HcSetAllSupportedBandsRadioOn()` | 同上 |
| 734–746 | `HcGetRadioCurStat()` | → `hdev_ops->get_radio_state` |
| 751–764 | `IsHcRadioCurStatOffByWdev()` | 组合调用 |
| 769–783 | `IsHcAllSupportedBandsRadioOff()` | 本地状态检查 |
| 785–824 | `HcSetGreenAPActive()` / `IsHcGreenAPActive()` | **`#ifdef GREENAP_SUPPORT`** 本地 |
| 829–847 | `hc_radio_init()` / `hc_radio_exit()` | → `rc_radio_init/exit()` |
| 852–941 | `prepare_bpcc_csa()` | **`#ifdef ZERO_PKT_LOSS_SUPPORT`**, **`#ifdef DOT11_EHT_BE`** CSA 信标准备 |
| 946–976 | `HcUpdateCsaCnt()` | **`#ifdef DOT11_EHT_BE`** BPCC CSA 流程 |
| 978–1050 | `HcShowChCtrlInfo()` | **`#ifdef CONFIG_6G_SUPPORT`** 打印信道信息 |

### 段 5（L1001–1300）：Debug / EDCA / WMM / Band

| 行号 | 函数 | 关键路径 |
|------|------|----------|
| 1052–1060 | `HcShowGreenAPInfo()` | **`#ifdef GREENAP_SUPPORT`** → `greenap_show()` |
| 1065–1070 | `hc_show_edca_info()` | → `wmm_ctrl_show_entry` |
| 1075–1080 | `hc_show_radio_info()` | → `HdevCfgShow()` |
| 1085–1091 | `hc_show_hdev_obj()` | → `HdevObjShow()` |
| 1096–1105 | `hc_set_txcmd_mode()` | 本地写 `asCIC_cap` 检查 |
| 1107–1112 | `hc_get_txcmd_mode()` | 本地读 |
| 1117–1130 | `HcAcquiredEdca()` | 只检查 `hdev_ops` 非 NULL |
| 1135–1142 | `HcReleaseEdca()` | 同上 |
| 1152–1169 | `HcGetRadioChannel()` | → `hc_get_mac_dev()→mac_phy->chan` |
| 1174–1188 | `HcGetRadioPhyMode()` / `HcGetRadioPhyModeByBandIdx()` | 本地读 `HwResourceCfg.PhyCtrl.RadioCtrl.PhyMode` |
| 1193–1198 | `HcGetRadioRfIC()` | 本地读 |
| 1203–1212 | `HcIsRfSupport()` | 本地检查 |
| 1217–1232 | `HcIsRfRun()` | 本地检查 |
| 1234–1293 | `HcGetQloadCtrlByRf()` / `hc_get_qload_by_wdev()` / `HcGetQloadCtrl()` / `HcGetAutoChCtrl()` | **`#ifdef CONFIG_AP_SUPPORT` / `#ifdef AP_QLOAD_SUPPORT`** 本地访问 |
| 1298–1309 | `HcGetBw()` | → `hc_radio_query_by_wdev()` |

### 段 6（L1301–1600）：Queue / Band / WCID / WTBL

| 行号 | 函数 | 关键路径 |
|------|------|----------|
| 1314–1338 | `HcGetMgmtQueueIdx()` | 本地决定 → `asic_get_hwq_from_ac()` |
| 1343–1360 | `HcGetBcnQueueIdx()` | 本地 |
| 1362–1382 | `HcGetBandInfoByChannel()` | DBDC 模式判断 |
| 1389–1409 | `HcGetBandByChannelRange()` | DBDC 模式判断 |
| 1414–1417 | `HcGetBandByChannel()` | inline → `hc_get_hw_band_idx()` |
| 1422–1446 | `HcCrossChannelCheck()` | 跨 band 检查 |
| 1451–1461 | `HcReleaseGroupKeyWcid()` | → `hdev_ops->remove_bmc_sta` |
| 1466–1487 | `HcAcquireUcastWcid()` | → `hdev_ops->add_sta` |
| 1489–1507 | `HcChangeSetupLink()` | → `hdev_ops->change_setup_link_sta` |
| 1513–1526 | `HcReleaseUcastWcid()` | → `hdev_ops->remove_sta` |
| 1531–1533 | `HcWtblRecDump()` | **空函数** |
| 1538–1563 | `hc_reset_radio()` | → `hc_get_mac_dev()` → `AsicSwitchChannel()` |
| 1568–1587 | `hc_set_rrm_init()` | **`#ifdef ANTENNA_CONTROL_SUPPORT`** → `AsicSetTxStream/AsicSetRxStream` |
| 1590–1614 | `hc_radio_query()` | → `hc_get_mac_dev()→mac_phy->xxx` |

### 段 7（L1601–1900）：hdev_ctrl 内部访问器

| 行号 | 函数 | 关键路径 |
|------|------|----------|
| 1621–1631 | `hc_get_hdev_ctrl()` | `ad = wdev->sys_handle; return ad->hdev_ctrl` |
| 1636–1644 | `hc_get_chip_cap()` | → `ad->physical_dev->chip_cap`; **EXPORT_SYMBOL** |
| 1649–1655 | `hc_get_chip_ops()` | → `&ctrl->chip_ops`; **EXPORT_SYMBOL** |
| 1660–1665 | `hc_register_chip_ops()` | `os_move_mem(&ctrl->chip_ops, ops, ...)` |
| 1670–1698 | `hc_set_ChCtrl*` / `hc_get_channel_ctrl()` | 本地 CHANNEL_CTRL 操作 |
| 1700–1719 | `hc_init_ChCtrl()` | DFS CAC 记忆检查 |
| 1721–1738 | `hc_init_ACSChCtrl()` | **`#ifdef CONFIG_AP_SUPPORT`** |
| 1740–1749 | `hc_check_ChCtrlChListStat()` / `hc_get_chip_dbg()` | 本地 |
| 1754–1845 | `hc_get_*_cap()` / `hc_set_*_cap()` / `hc_clear_asic_cap()` | 全部通过 `ad->physical_dev->chip_cap` |
| 1847–1856 | `hc_get_cur_rfic()` | → `ctrl->rdev.pRadioCtrl->cur_rfic_type` |
| 1861–1897 | `hc_get_chip_bcn_max_num()` / `hc_set_chip_wtbl_num()` / `hc_get_chip_wtbl_no_matched_idx()` | → `ph_dev->chip_cap.*` |

### 段 8（L1901–2123）：SW 连接 / WTBL 划分

| 行号 | 函数 | 关键路径 |
|------|------|----------|
| 1899–1968 | SW 连接相关 accessor | **`#ifdef SW_CONNECT_SUPPORT`** — 纯软件 TR entry 范围管理 |
| 1971–1984 | `hc_get_chip_hw_ucast_range_num()` | → `mac_dev->ops->get_wtbl_idrm_range_num()` **→ 穿越到芯片层** |
| 1987–2000 | `hc_get_chip_hw_bcast_range_num()` | 同上 |
| 2003–2020 | `hc_set_chip_hw_sw_wtbl_num()` / `hc_set_chip_hw_sw_ucast_num()` | 纯本地赋值 |
| 2023–2044 | `hc_get_chip_sw_bcast_wcid_by_hw()` | `os_idr_for_each_entry_continue()` 遍历 |
| 2046–2062 | `hc_is_sw_wcid()` / `hc_is_sw_sta_enable()` | 本地检查 |
| 2064–2123 | `hc_is_dummy_sta_exist()` / `hc_add_dummy_sta()` / `hc_del_dummy_sta()` | **`#ifdef SW_CONNECT_SUPPORT`** 本地状态机 |

### 段 9（L2125–2507）：Chip cap / HIF ops / 尾部

| 行号 | 函数 | 关键路径 |
|------|------|----------|
| 2129–2155 | `hc_get_chip_max_ba_win_sz()` / `hc_get_chip_wapi_sup()` | → `ph_dev->chip_cap.*` |
| 2157–2186 | `hc_get_chip_tx_token_nums()` / `hc_get_chip_sw_tx_token_nums()` / `hc_get_chip_mac_rxd_size()` | 均 **EXPORT_SYMBOL** |
| 2191–2197 | `hc_get_hif_ctrl()` | → `&ctrl->hif.cfg`; **EXPORT_SYMBOL** |
| 2199–2220 | `hc_get_ct_cb()` / `hc_set_ct_cb()` | **`#ifdef CUT_THROUGH`** → PCI HIF token callback; **EXPORT_SYMBOL** |
| 2225–2277 | `hc_get_os_cookie()` / `hc_get_mcu_ctrl()` / `hc_get_arch_ops()` / `hc_get_io_ops()` / `hc_get_hdev_privdata()` / `hc_get_hif_ops()` | 均内联返回 `ctrl->xxx` |
| 2279–2286 | `hc_set_hdev_ops()` | **`#ifdef HWIFI_SUPPORT`** — 设置 ops 指针 |
| 2288–2398 | **HIF 包装函数** (10 个): `hif_mcu_init/exit`, `hif_rx_event_process`, `hif_mcu_fw_init/exit`, `hif_get_tx_buf`, `hif_get_tx_resource_free_num`, `hif_get_resource_idx`, `hif_mcu_alloc_msg` | 全部通过 `hc_get_hif_ops(ctrl)→ops->xxx` 间接调用 |
| 2401–2441 | STA 电源管理 (HIF): `hif_ps_poll_enq`, `hif_sta_wakeup`, `hif_sta_sleep_auto_wakeup` | **`#ifdef CONFIG_STA_SUPPORT`** → `hif_ops->sta_xxx` |
| 2445–2475 | `hif_cmd_thread()` / `hif_mcu_unlink_ackq()` | → `hif_ops->cmd_thread` / `hif_ops->mcu_unlink_ackq` |
| 2480–2507 | `hif_get_tx_res_num()` / `hif_get_rx_res_num()` | **`#ifndef HWIFI_SUPPORT`** → `hif_ops->get_tx/rx_res_num` |

---

## 二、条件编译分支全覆盖枚举

| 条件宏 | 出现的函数 | 作用 |
|--------|----------|------|
| `WF_RESET_SUPPORT` | `hc_init_rro_addr_elem_by_seid()` (L109) | WF 复位进行中则直接返回 TRUE |
| `ERR_RECOVERY` | `AndesSendCmdMsg()` (L154) | 错误恢复期间阻塞命令 |
| `ANTENNA_CONTROL_SUPPORT` | `hc_radio_res_request()` (L301), `hc_set_rrm_init()` (L1575) | 天线控制使能 |
| `ZERO_PKT_LOSS_SUPPORT` | `hc_radio_res_request()` (L277,310-318), `prepare_bpcc_csa()` (L868,889,936), `HcUpdateCsaCnt()`, `hdev_ctrl` (L177) | 零丢包切换 |
| `DFS_ADJ_BW_ZERO_WAIT` | `hc_radio_res_request()` (L280,320-322) | DFS 调整带宽零等待 |
| `DOT11_EHT_BE` | `HcAcquireMldRsc~HcReleaseMldLinkRsc` (L524-592), `prepare_bpcc_csa()` (L904-928), `HcUpdateCsaCnt()` (L951-973) | EHT MLD 资源管理 |
| `DOT11_HE_AX` | `hc_get_pe_ctrl()` (L678-691) | HE PE 控制结构体 |
| `GREENAP_SUPPORT` | `HcSetGreenAPActive`/`IsHcGreenAPActive` (L785-824), `HcShowGreenAPInfo` (L1052-1060) | Green AP 节能 |
| `CONFIG_6G_SUPPORT` | `HcShowChCtrlInfo()` (L1000-1047) | 6G 信道列表打印 |
| `CONFIG_AP_SUPPORT` | `HcGetQloadCtrlByRf`/`HcGetAutoChCtrl` (L1234-1293), `hc_init_ACSChCtrl` (L1721-1738) | AP 模式 QoS/ACS |
| `AP_QLOAD_SUPPORT` | `HcGetQloadCtrlByRf`/`hc_get_qload_by_wdev`/`HcGetQloadCtrl` (L1235-1281) | AP QLOAD |
| `CONFIG_VLAN_GTK_SUPPORT` | `HcAcquireGroupKeyWcid()` (L348-408) | VLAN GTK 分支 |
| `SW_CONNECT_SUPPORT` | `hc_get_chip_sw_ucast_max_num~hc_del_dummy_sta` (L1899-2123) | 纯软件连接 |
| `CUT_THROUGH` | `hc_get_ct_cb`/`hc_set_ct_cb` (L2199-2220) | 零拷贝转发 |
| `HWIFI_SUPPORT` | `hc_set_hdev_ops` (L2280), `hif_core_ops_register` (mt_io.c:233), `hif_get_tx_res_num` (L2482), `hif_get_rx_res_num` (L2498) | HWIFI 子系统使能 |
| `CONFIG_STA_SUPPORT` | `hif_ps_poll_enq`/`hif_sta_wakeup`/`hif_sta_sleep_auto_wakeup` (L2401-2441) | STA 模式电源管理 |

---

## 三、调用链全图

### 3.1 入口 → Ops 注册链

```
hdev_ctrl_init(pAd, type)                          [hdev_ctrl.c:24]
  │ os_alloc_mem(NULL, &ctrl, sizeof(hdev_ctrl))
  │ ctrl->priv = pAd
  │ pAd->hdev_ctrl = ctrl
  └─ hif_core_ops_register(ctrl, type)              [mt_io.c:230]
       │ if (type == RTMP_DEV_INF_HWIFI)
       └─ hwifi_core_ops_register(ctrl)              [hwifi_main.c:2067]
            │ ctrl->hdev_ops = &hwifi_ops            [hwifi_main.c:2077]
            │ ops->cmd_thread = RTPCICmdThread        [hwifi_main.c:2071]
            │ ops->sta_xxx = RT28xxPciStaAsicXxx      [hwifi_main.c:2073-2074]
            └─ hwifi_io_ops_init(ctrl)               [hwifi_main.c:2078]
```

### 3.2 `hwifi_ops` 静态赋值 (`hwifi_main.c:1728`)

```
hwifi_ops = {
  .start              = hwifi_start,
  .stop               = hwifi_stop,
  .add_interface      = hwifi_add_interface,
  .remove_interface   = hwifi_remove_interface,
  .add_bmc_sta        = hwifi_add_bmc_sta,
  .remove_bmc_sta     = hwifi_remove_bmc_sta,
  .add_mld            = hwifi_add_mld,
  .remove_mld         = hwifi_remove_mld,
  .mld_add_link       = hwifi_mld_add_link,
  .mld_remove_link    = hwifi_mld_remove_link,
  .add_sta            = hwifi_add_sta,
  .remove_sta         = hwifi_remove_sta,
  .radio_state        = hwifi_radio_state,
  .radio_info         = hwifi_radio_info,
  .set_chan           = hwifi_set_chan,
  .mcu_tx             = hwifi_mcu_tx,
  .set_hw_ops         = WfSysPreInit,         // === 跨入芯片初始化 ===
  .clear_hw_ops       = hwifi_clear_hw_ops,
  .get_radio_state    = hwifi_get_radio_state,
  .get_link           = hwifi_get_link,
  .set_link           = hwifi_set_link,
  .get_bssidx         = hwifi_get_bssidx,
  .get_mac_dev        = hwifi_get_mac_dev,
  .get_mac_dev_by_bss = hwifi_get_mac_dev_by_bss,
  .set_radio_state          = hwifi_set_radio_state,
  .set_radio_state_by_channel = hwifi_set_radio_state_by_channel,
  .get_wmm_idx        = hwifi_get_wmmidx,
  .get_omac           = hwifi_get_omac,
  .get_bss_mld        = hwifi_get_bss_mld,
  .get_peer_mld       = hwifi_get_peer_mld,
  ...
}
```

### 3.3 典型函数完整调用链示例

```
hc_radio_res_request(wdev, res)                  [hdev_ctrl.c:268]
  ├─ rc_radio_equal(mac_phy, res)                [hdev_ctrl.c:226]  本地状态比较
  ├─ ifdef ZERO_PKT_LOSS_SUPPORT: HcSuspendMSDUTx / HcUpdateMSDUTxAllow
  └─ ctrl->hdev_ops->set_chan(wdev, res)         → hwifi_set_chan()
       └─ mac_dev->ops->set_chan(&mac_dev->hw, wdev, res)
            └─ [MCU 命令层（有源码）] mt7992_set_chan / mt7990_set_chan ...

AndesSendCmdMsg(ad, msg)                         [hdev_ctrl.c:147]
  ├─ ifdef ERR_RECOVERY: IsStopingPdma()
  ├─ ctrl->hdev_ops->mcu_tx(ad, msg)            → hwifi_mcu_tx()
  │    └─ mac_dev->ops->mcu_tx(&mac_dev->hw, msg)
  │         └─ [有源码] mt7992_mcu_tx / mt7990_mcu_tx
  └─ if fail: chip_dbg->show_cmd_timeout_info(ad)

HcAcquireUcastWcid(ad, wdev, ...)                [hdev_ctrl.c:1466]
  └─ ctrl->hdev_ops->add_sta(ad, wdev, ...)     → hwifi_add_sta()
       └─ mac_dev->ops->add_sta(&mac_dev->hw, wdev, ...)
            └─ [有源码] mt7992_add_sta / mt7990_add_sta
```

### 3.4 HIF ops 层调用链

```
hif_mcu_init(ctrl)                               [hdev_ctrl.c:2293]
  └─ ops = hc_get_hif_ops(ctrl) → &ctrl->hif.ops
       └─ ops->mcu_init(ctrl)

hif_cmd_thread(context)                          [hdev_ctrl.c:2445]
  └─ ops = hc_get_hif_ops(ad->hdev_ctrl)
       └─ ops->cmd_thread(context)
            → RTPCICmdThread                      [rt_rbus_pci_drv.c:28]
```

### 3.5 有源码穿透点

| `hdev_ctrl.c` 中函数 | 经 `hwifi_ops` 桥接 | 穿透到芯片层 (`mac_dev->ops->xxx`) | 芯片层实现文件 |
|----------------------|---------------------|-----------------------------------|----------------|
| `hw_start` | `hwifi_start` | `mac_dev->ops->start` | `mt7992.c` / `mt7990.c` |
| `hw_stop` | `hwifi_stop` | `mac_dev->ops->stop` | 同上 |
| `HcAcquireRadioForWdev` | `hwifi_add_interface` | `mac_dev->ops->add_interface` | 同上 |
| `HcReleaseRadioForWdev` | `hwifi_remove_interface` | `mac_dev->ops->remove_interface` | 同上 |
| `HcAcquireUcastWcid` | `hwifi_add_sta` | `mac_dev->ops->add_sta` | 同上 |
| `HcReleaseUcastWcid` | `hwifi_remove_sta` | `mac_dev->ops->remove_sta` | 同上 |
| `hc_radio_res_request` | `hwifi_set_chan` | `mac_dev->ops->set_chan` | 同上 |
| `hc_radio_query_by_wdev` | `hwifi_radio_info` | `mac_dev->ops->radio_info` | 同上 |
| `AndesSendCmdMsg` | `hwifi_mcu_tx` | `mac_dev->ops->mcu_tx` | 同上 |
| `hdev_resource_init` | `WfSysPreInit` | (直接芯片初始化) | `hw_init.c` → 芯片层 |
| `hc_get_chip_hw_ucast_range_num` | (直接) | `mac_dev->ops->get_wtbl_idrm_range_num` | 芯片层 |

---

## 四、汇总表

### 4.1 函数汇总

| # | 函数名 | 行号 | 类型 | 调用闭源? | 条件编译 |
|---|--------|------|------|-----------|---------|
| 1 | `hdev_ctrl_init` | 24 | Init | → `hif_core_ops_register` | — |
| 2 | `hdev_ctrl_exit` | 48 | Exit | → `hif_core_ops_unregister` | — |
| 3 | `hc_get_bssidx` | 60 | Dispatch | → `hdev_ops->get_bssidx` | — |
| 4 | `hc_get_mac_dev` | 74 | Dispatch | → `hdev_ops->get_mac_dev` | — |
| 5 | `hc_get_mac_dev_by_bssidx` | 89 | Dispatch | → `hdev_ops->get_mac_dev_by_bss` | — |
| 6 | `hc_init_rro_addr_elem_by_seid` | 104 | Dispatch | → `hdev_ops->init_rro_addr_elem_by_seid` | WF_RESET_SUPPORT |
| 7 | `hc_set_wed_rmvl_per_sta` | 119 | Dispatch | → `hdev_ops->set_wed_rmvl_per_sta` | — |
| 8 | `hc_set_wed_pn_check` | 133 | Dispatch | → `hdev_ops->set_wed_pn_check` | — |
| 9 | `AndesSendCmdMsg` | 147 | Dispatch | → `hdev_ops->mcu_tx` | ERR_RECOVERY |
| 10 | `hdev_resource_init` | 194 | Init | → `hdev_ops->set_hw_ops` (= WfSysPreInit) | — |
| 11 | `hdev_resource_exit` | 210 | Exit | → `hdev_ops->clear_hw_ops` | — |
| 12 | `rc_radio_equal` | 226 | Local | 否 | — |
| 13 | `hc_radio_res_request` | 268 | Dispatch | → `hdev_ops->set_chan` | ANTENNA/ZERO_PKT_LOSS/DFS_ADJ_BW |
| 14 | `HcAcquireGroupKeyWcid` | 340 | Dispatch | → `hdev_ops->add_bmc_sta` | CONFIG_VLAN_GTK_SUPPORT |
| 15 | `HcAcquireGroupKeyWcid2` | 412 | Local | 否 | — |
| 16 | `hc_radio_query_by_wdev` | 423 | Dispatch | → `hdev_ops->radio_info` | — |
| 17 | `HcIsRadioAcq` | 443 | Dispatch | → `hdev_ops->radio_state` | — |
| 18 | `hw_start` | 462 | Dispatch | → `hdev_ops->start` | — |
| 19 | `hw_stop` | 478 | Dispatch | → `hdev_ops->stop` | — |
| 20 | `HcAcquireRadioForWdev` | 494 | Dispatch | → `hdev_ops->add_interface` | — |
| 21 | `HcReleaseRadioForWdev` | 511 | Dispatch | → `hdev_ops->remove_interface` | — |
| 22 | `HcAcquireMldRsc` | 528 | Dispatch | → `hdev_ops->add_mld` | DOT11_EHT_BE |
| 23 | `HcReleaseMldRsc` | 545 | Dispatch | → `hdev_ops->remove_mld` | DOT11_EHT_BE |
| 24 | `HcAcquireMldLinkRsc` | 562 | Dispatch | → `hdev_ops->mld_add_link` | DOT11_EHT_BE |
| 25 | `HcReleaseMldLinkRsc` | 579 | Dispatch | → `hdev_ops->mld_remove_link` | DOT11_EHT_BE |
| 26 | `HcGetBandByWdev` | 594 | Dispatch | → `hdev_ops->get_link` | — |
| 27 | `HcSetRadioCurStatByWdev` | 610 | Dispatch | → `hdev_ops->set_radio_state` | — |
| 28 | `HcGetBssMld` | 624 | Dispatch | → `hdev_ops->get_bss_mld` | — |
| 29 | `hc_get_peer_mld` | 643 | Dispatch | → `hdev_ops->get_peer_mld` | — |
| 30 | `hc_update_wdev` | 659 | Dispatch | → `hdev_ops->update_wdev` | — |
| 31 | `hc_get_pe_ctrl` | 679 | Local | 否 | DOT11_HE_AX |
| 32 | `HcSetRadioCurStatByChannel` | 696 | Dispatch | → `hdev_ops->set_radio_state_by_channel` | — |
| 33 | `HcSetAllSupportedBandsRadioOff` | 710 | Local | 否 | — |
| 34 | `HcSetAllSupportedBandsRadioOn` | 722 | Local | 否 | — |
| 35 | `HcGetRadioCurStat` | 734 | Dispatch | → `hdev_ops->get_radio_state` | — |
| 36 | `IsHcRadioCurStatOffByWdev` | 751 | Dispatch | 组合 | — |
| 37 | `IsHcAllSupportedBandsRadioOff` | 769 | Local | 否 | — |
| 38 | `HcSetGreenAPActive` | 789 | Local | 否 | GREENAP_SUPPORT |
| 39 | `IsHcGreenAPActive` | 809 | Local | 否 | GREENAP_SUPPORT |
| 40 | `hc_radio_init` | 829 | Local | → `rc_radio_init` | — |
| 41 | `hc_radio_exit` | 839 | Local | → `rc_radio_exit` | — |
| 42 | `prepare_bpcc_csa` | 852 | Local+AP | 否 | ZERO_PKT_LOSS + DOT11_EHT_BE |
| 43 | `HcUpdateCsaCnt` | 946 | AP | 否 | DOT11_EHT_BE |
| 44 | `HcShowChCtrlInfo` | 978 | Debug | 否 | CONFIG_6G_SUPPORT |
| 45 | `HcShowGreenAPInfo` | 1056 | Debug | 否 | GREENAP_SUPPORT |
| 46 | `hc_show_edca_info` | 1065 | Debug | 否 | — |
| 47 | `hc_show_radio_info` | 1075 | Debug | 否 | — |
| 48 | `hc_show_hdev_obj` | 1085 | Debug | 否 | — |
| 49 | `hc_set_txcmd_mode` | 1096 | Local | 否 | — |
| 50 | `hc_get_txcmd_mode` | 1107 | Local | 否 | — |
| 51 | `HcAcquiredEdca` | 1117 | Local | 否 | — |
| 52 | `HcReleaseEdca` | 1135 | Local | 否 | — |
| 53 | `HcGetRadioChannel` | 1152 | Local | 否 | — |
| 54 | `HcGetRadioPhyMode` | 1174 | Local | 否 | — |
| 55 | `HcGetRadioPhyModeByBandIdx` | 1182 | Local | 否 | — |
| 56 | `HcGetRadioRfIC` | 1193 | Local | 否 | — |
| 57 | `HcIsRfSupport` | 1203 | Local | 否 | — |
| 58 | `HcIsRfRun` | 1217 | Local | 否 | — |
| 59 | `HcGetQloadCtrlByRf` | 1239 | Local | 否 | CONFIG_AP_SUPPORT+AP_QLOAD_SUPPORT |
| 60 | `hc_get_qload_by_wdev` | 1253 | Local | 否 | AP_QLOAD_SUPPORT |
| 61 | `HcGetQloadCtrl` | 1274 | Local | 否 | AP_QLOAD_SUPPORT |
| 62 | `HcGetAutoChCtrl` | 1286 | Local | 否 | CONFIG_AP_SUPPORT |
| 63 | `HcGetBw` | 1298 | Dispatch | → `hc_radio_query_by_wdev` | — |
| 64 | `HcGetMgmtQueueIdx` | 1314 | Local | → `asic_get_hwq_from_ac` | — |
| 65 | `HcGetBcnQueueIdx` | 1343 | Local | 否 | — |
| 66 | `HcGetBandInfoByChannel` | 1362 | Local | 否 | — |
| 67 | `HcGetBandByChannelRange` | 1389 | Local | 否 | — |
| 68 | `HcGetBandByChannel` | 1414 | Local | 否 | — |
| 69 | `HcCrossChannelCheck` | 1422 | Local | → `hc_update_wdev` | — |
| 70 | `HcReleaseGroupKeyWcid` | 1451 | Dispatch | → `hdev_ops->remove_bmc_sta` | — |
| 71 | `HcAcquireUcastWcid` | 1466 | Dispatch | → `hdev_ops->add_sta` | — |
| 72 | `HcChangeSetupLink` | 1489 | Dispatch | → `hdev_ops->change_setup_link_sta` | — |
| 73 | `HcReleaseUcastWcid` | 1513 | Dispatch | → `hdev_ops->remove_sta` | — |
| 74 | `HcWtblRecDump` | 1531 | **空函数** | — | — |
| 75 | `hc_reset_radio` | 1538 | Local | → `AsicSwitchChannel` | — |
| 76 | `hc_set_rrm_init` | 1568 | Local | → `AsicSetTxStream/AsicSetRxStream` | ANTENNA_CONTROL_SUPPORT |
| 77 | `hc_radio_query` | 1590 | Local | → mac_phy 直接读 | — |
| 78 | `hc_get_hdev_ctrl` | 1621 | **核心桥接** | 返回 `ad->hdev_ctrl` | — |
| 79~90 | chip cap accessors | 1636~1897 | Accessor | 读 `ph_dev->chip_cap` | — |
| 91~100 | SW 连接 / WTBL | 1899~2123 | Accessor | → `mac_dev->ops->get_wtbl_idrm_range_num` (一次穿透) | SW_CONNECT_SUPPORT |
| 101~104 | BA/WAPI/Token | 2129~2186 | Accessor | 读 `ph_dev->chip_cap`; **EXPORT_SYMBOL**(3处) | — |
| 105~111 | 内部 accessor | 2191~2277 | Accessor | 全部返回 `ctrl->xxx` 字段 | CUT_THROUGH |
| 112 | `hc_set_hdev_ops` | 2280 | **关键** | 设置 `ctrl->hdev_ops = ops` | HWIFI_SUPPORT |
| 113~123 | HIF 包装函数 (10个) | 2293~2398 | HIF Dispatch | → `hif_ops->xxx` | — |
| 124~126 | STA PS (3个) | 2401~2441 | HIF Dispatch | → `hif_ops->sta_xxx` | CONFIG_STA_SUPPORT |
| 127 | `hif_cmd_thread` | 2445 | HIF Dispatch | → `hif_ops->cmd_thread` | — |
| 128 | `hif_mcu_unlink_ackq` | 2466 | HIF Dispatch | → `hif_ops->mcu_unlink_ackq` | — |
| 129 | `hif_get_tx_res_num` | 2480 | HIF Dispatch | → `hif_ops->get_tx_res_num` | **#ifndef** HWIFI_SUPPORT |
| 130 | `hif_get_rx_res_num` | 2496 | HIF Dispatch | → `hif_ops->get_rx_res_num` | **#ifndef** HWIFI_SUPPORT |

### 4.2 有源码汇总

```
        hdev_ctrl.c (开源 SDK)
              │
              │  ctrl->hdev_ops->xxx    (struct mtk_hdev_ops)
              │     ↓
        hwifi_main.c (hwifi_ops 桥接层)
              │
              │  mac_dev->ops->xxx     (struct mtk_mac_ops)
              │     ↓
        ┌─────────────────────────────┐
        │  芯片层 (闭源 object 代码)    │
        │  mt7992.c / mt7990.c / ...  │
        │  mac_dev->ops = mt7992_ops  │
        └─────────────────────────────┘
```

**关键闭源穿透点共 13 个函数指针**：
- `hdev_ops->start/stop` → `mac_dev->ops->start/stop` → 芯片启动/停止
- `hdev_ops->add_interface/remove_interface` → 接口分配
- `hdev_ops->add_sta/remove_sta` → 站点表操作
- `hdev_ops->add_bmc_sta/remove_bmc_sta` → 广播组播站点
- `hdev_ops->set_chan` → 信道切换
- `hdev_ops->radio_info` → 频段状态查询
- `hdev_ops->mcu_tx` → MCU 命令下发
- `hdev_ops->set_hw_ops (= WfSysPreInit)` → 硬件初始化
- `mac_dev->ops->get_wtbl_idrm_range_num` → WTBL 范围查询

### 4.3 EXPORT_SYMBOL 的公开接口 (4 个)

| 符号 | 行号 | 用途 |
|------|------|------|
| `hc_get_chip_cap` | 1644 | 获取 chip capability |
| `hc_get_chip_ops` | 1655 | 获取 chip operations |
| `hc_get_chip_tx_token_nums` | 2165 | 获取 TX token 总数 |
| `hc_get_chip_sw_tx_token_nums` | 2176 | 获取 SW TX token 数 |
| `hc_get_chip_mac_rxd_size` | 2186 | 获取 MAC RXD 大小 |
| `hc_get_hif_ctrl` | 2197 | 获取 HIF 控制结构 |
| `hc_get_ct_cb` | 2209 | 获取 Cut-Through callback (CUT_THROUGH) |
| `hc_set_ct_cb` | — | 设置 Cut-Through callback (CUT_THROUGH) |

### 4.4 架构层次总结

```
   ┌──────────────────────────────────────────┐
   │       OS / cfg80211 / 协议层              │
   │  (ap_cfg.c, ap.c, mlme.c, cfg80211.c)    │
   └─────────────┬────────────────────────────┘
                 │ 调用 hc_xxx() / HcXxx() / hif_xxx()
                 ▼
   ┌──────────────────────────────────────────┐
   │    hdev_ctrl.c  (本文件, 130 个函数)       │
   │                                          │
   │  ┌──────────┐  ┌──────────────────────┐  │
   │  │ hdev_ops │  │     hif_ops          │  │
   │  │ (mtk_    │  │ (mcu/io/txrx/ps/cmd) │  │
   │  │ hdev_ops)│  └──────────────────────┘  │
   │  └────┬─────┘                             │
   └───────┼──────────────────────────────────┘
           │
           ▼
   ┌──────────────────────────────────────────┐
   │      hwifi_main.c (hwifi 桥接层)          │
   │  hwifi_ops = { .start=hwifi_start, ... } │
   │  → mac_dev = pad_to_mac_dev(ad)          │
   │  → mac_dev->ops->xxx(...)                │
   └─────────────┬────────────────────────────┘
                 │
                 ▼
   ════════════════════════════════════════════
   │       芯片层 (闭源, object only)           │
   │  mt7992_ops / mt7990_ops                  │
   │  mac_dev->ops = &mt7992_ops               │
   │  直接操作寄存器 / 硬件 DMA / FW 接口        │
   ════════════════════════════════════════════
```

---

## 五、关键结论

1. **hdev_ctrl.c 是纯抽象桥接层** — 自身不含任何硬件寄存器操作。全部 30 个 hdev_ops 回调 + 15 个 hif_ops 回调解耦了协议栈与芯片实现。

2. **有源码在 `mac_dev->ops` 处** — `hwifi_main.c` 中的 `pad_to_mac_dev(ad)` 拿到 `struct mtk_mac_dev *`，其 `ops` 指针指向 MT7992/MT7990 芯片层的 `struct mtk_mac_ops`，后者在闭源 object 代码中。

3. **条件编译 16 个** — 分别控制 EHT/HE/6G/AP/STA/GreenAP/ERR_RECOVERY/SW_CONNECT/CUT_THROUGH/HWIFI_SUPPORT/ZERO_PKT_LOSS 等功能域，分支覆盖完整。

4. **4 个空/桩函数** — `HcWtblRecDump()` (L1531) 完全空，`hwifi_core_ops_unregister()` 也空。其余函数均有实现。

5. **8 个 EXPORT_SYMBOL** — 供其他内核模块访问 chip cap / HIF / token / Cut-Through 能力。

6. **出口在 `hdev_ctrl_exit`** → `hif_core_ops_unregister` → `hdev_resource_exit` → `HdevHwResourceExit` → `os_free_mem`，释放路径完整对称。
