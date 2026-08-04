# 全链追溯分析报告：cmm_chip.c + cmm_chip_mt.c → 有源码

> 分析日期：2026-07-11
> 文件路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/`
> 目标设备：TL-7DR7230 v2（MT7992 Wi-Fi 7 芯片）

---

## 一、文件概要

| 文件 | 行数 | 角色 | 代码性质 |
|------|------|------|----------|
| `cmm_chip.c` | 858 行 | 通用 chip 操作分发层（wrapper） | **开源**：OpenWrt GPL |
| `cmm_chip_mt.c` | 621 行 | MTK 专有 chip 操作（部分直接访问硬件） | **开源**（编译单元内） |
| `cmm_chip.h` | 1706 行 | `_RTMP_CHIP_OP` / `_RTMP_CHIP_DBG` 结构体定义 + 宏 | 头文件 |
| `hdev_ctrl.c` | 1665+ 行 | `hc_get_chip_ops()` / `hc_register_chip_ops()` 实现 | 开源 |
| `hdev_basic.h` | 192 行 | `struct hdev_ctrl` 定义（内含 `chip_ops` 字段） | 头文件 |
| `chip/mt7992/mt7992.c` | 13569 行 | MT7992 芯片私有实现 + ops 注册 | **有源码**（部分函数可能有源码） |

---

## 二、架构总览：三层调用链

```
[调用者] Wi-Fi 协议栈 / cfg80211 / 应用层
    ↓ 调用 chip_xxx() 系列函数
─────────────────────────────────────────
  cmm_chip.c (第1层：通用分发层)
    ↓ hc_get_chip_ops(ad->hdev_ctrl) → &ctrl->chip_ops
    ↓ ops->func_ptr(ad, ...)
─────────────────────────────────────────
  chip/mt7992/mt7992.c (第2层：芯片私有实现)
    ↓ 有些继续调 MCU 命令 → cmd 通道
    ↓ 有些直接调 HIF 读写寄存器
─────────────────────────────────────────
  MCU 固件 / 硬件寄存器 (第3层：完全有源码)
```

---

## 三、cmm_chip.c：逐函数调用链分析（858 行）

### 3.1 函数列表 + 对应的 ops 指针 + 有源码

| # | 行号 | 函数名 | ops 指针 | 闭源目标函数 (MT7992) | 边界类型 |
|---|------|--------|----------|----------------------|----------|
| 1 | 25 | `chip_tx_bf_init` | `TxBFInit` | `mt_WrapTxBFInit` | 芯片私有 |
| 2 | 34 | `chip_get_sku_tbl_idx` | `get_sku_tbl_idx` | `mt7992_get_sku_tbl_idx` | 芯片私有 |
| 3 | 43 | `chip_check_rf_lock_down` | `check_RF_lock_down` | `mt7992_check_RF_lock_down` | 芯片私有 |
| 4 | 52 | `chip_cmd_tx` | `MtCmdTx` | `MtCmdSendMsg` | MCU 命令通道 |
| 5 | 61 | `chip_eeprom_read16` | `eeread` | (default NULL) | N/A |
| 6 | 71 | `chip_eeprom_read_with_range` | `eeread_range` | (default NULL) | N/A |
| 7 | 81 | `chip_fw_init` | `FwInit` | (default NULL) | N/A |
| 8 | 89 | `chip_get_sta_per` | `sta_per_get` | `MtCmdGetPER` | MCU 命令通道 |
| 9 | 98 | `chip_ra_init` | `ra_init` | `mt7992_ra_init` | 芯片私有 |
| 10 | 109 | `chip_get_rssi` | `rssi_get` | `mt7992_rssi_get` | 芯片私有 |
| 11 | 118 | `chip_get_cninfo` | `cninfo_get` | `mt7992_cninfo_get` | 芯片私有 |
| 12 | 127 | `chip_set_mgmt_pkt_txpwr` | `set_mgmt_pkt_txpwr_prctg` | `mt7992_set_mgmt_pkt_txpwr_prctg` | 芯片私有 |
| 13 | 134 | `chip_show_rxv_info` | `rxv_info_show` | `mt7992_rxv_info_show` | 芯片私有 |
| 14 | 143 | `chip_get_wf_path_comb` | `get_wf_path_comb` | `mt7992_get_wf_path_comb` | 芯片私有 |
| 15-18 | 158-198 | `chip_get_rx_stat_band/path/user` | `get_rx_stat_band/path/user` | (default NULL) | N/A |
| 19 | 200 | `chip_get_rx_stat_comm` | `get_rx_stat_comm` | (default NULL) | N/A |
| 20 | 214 | `chip_get_rx_stat_all` | `get_rx_stat_all` | `mt7992_get_rx_stat_all` | 芯片私有 |
| 21 | 228 | `chip_get_rx_stat` | `get_rx_stat` | `mt7992_get_rx_stat` | 芯片私有 |
| 22 | 240 | `chip_get_rxv_cnt` | `rxv_get_byte_cnt` | `mt7992_rxv_get_byte_cnt` | 芯片私有 |
| 23 | 252 | `chip_get_rxv_content` | `rxv_get_content` | `mt7992_rxv_get_content` | 芯片私有 |
| 24 | 264 | `chip_dump_rxv_raw_data` | `rxv_raw_data_show` | `mt7992_rxv_raw_data_show` | 芯片私有 |
| 25 | 273 | `chip_reset_rxv_stat` | `rxv_stat_reset` | `mt7992_rxv_stat_reset` | 芯片私有 |
| 26 | 282 | `chip_parse_rxv_packet` | `rxv_packet_parse` | `mt7992_rxv_packet_parse` | 芯片私有 |
| 27 | 291 | `chip_parse_rxv_entry` | `rxv_entry_parse` | `mt7992_rxv_entry_parse` | 芯片私有 |
| 28 | 300 | `chip_rxv_dump_start` | `rxv_dump_start` | `mt7992_rxv_dump_start` | 芯片私有 |
| 29 | 309 | `chip_rxv_dump_stop` | `rxv_dump_stop` | `mt7992_rxv_dump_stop` | 芯片私有 |
| 30 | 318 | `chip_rxv_dump_buf_alloc` | `rxv_dump_buf_alloc` | `mt7992_rxv_dump_buf_alloc` | 芯片私有 |
| 31 | 327 | `chip_rxv_dump_buf_clear` | `rxv_dump_buf_clear` | `mt7992_rxv_dump_buf_clear` | 芯片私有 |
| 32 | 336 | `chip_rxv_dump_show_list` | `rxv_dump_show_list` | `mt7992_rxv_dump_show_list` | 芯片私有 |
| 33 | 345 | `chip_rxv_dump_show_rpt` | `rxv_dump_show_rpt` | `mt7992_rxv_dump_show_rpt` | 芯片私有 |
| 34 | 354 | `chip_rxv_dump_rxv_content_compose` | `rxv_dump_rxv_content_compose` | `mt7992_rxv_dump_rxv_content_compose` | 芯片私有 |
| 35 | 363 | `chip_rxv_content_len` | `rxv_content_len` | `mt7992_rxv_content_len` | 芯片私有 |
| 36 | 372 | `chip_show_pwr_info` | `show_pwr_info` | `mt7992_show_pwr_info` (v9.2 新加) | 芯片私有 |
| 37 | 382 | `chip_update_ampdu_raw_counters` | `update_ampdu_raw_counters` | `mt7992_update_ampdu_raw_counters` | 芯片私有 |
| 38 | 392 | `chip_read_channel_stat_registers` | `read_channel_stat_registers` | `mt7922_read_channel_stat_registers` | ZERO_PKT_LOSS |
| 39 | 404 | `AsicSetRxAnt` | `SetRxAnt` | (default NULL) | N/A |
| 40 | 412 | `AsicMeasureFalseCCA` | `AsicMeasureFalseCCA` | (default NULL) | MICROWAVE_OVEN |
| 41 | 421 | `AsicMitigateMicrowave` | `AsicMitigateMicrowave` | (default NULL) | MICROWAVE_OVEN |
| 42-60 | 430-600 | TXBF 函数（`AsicBfStaRecUpdate` 等） | 直接调 `mt_` / `Cmd` 前缀函数 | 见下方 §3.2 | 混合 |
| 61 | 603 | `AsicHeraStbcPriorityCtrl` | `HeraStbcPriorityCtrl` | `CmdHeraStbcPriorityCtrl` | MCU 命令通道 |
| 62 | 616 | `chip_tssi_set` | `tssi_set` | (default NULL) | N/A |
| 63 | 625 | `chip_pa_lna_set` | `pa_lna_set` | (default NULL) | N/A |
| 64 | 635 | `chip_get_tid_sn` | `get_tid_sn` | NULL | N/A |
| 65 | 645 | `chip_hif_pci_slave_chip_defer_create` | `hif_pci_slave_chip_defer_create` | (default NULL) | N/A |
| 66 | 653 | `chip_fill_key_install_cmd` | `fill_key_install_cmd` | `fill_key_install_cmd_v2` | 芯片私有 |
| 67 | 669 | `chip_fill_key_install_uni_cmd` | `fill_key_install_uni_cmd` | `fill_key_install_uni_cmd_v2` | WIFI_UNIFIED_COMMAND |
| 68 | 685 | `chip_fill_key_install_uni_cmd_dynsize_check` | `fill_key_install_uni_cmd_dynsize_check` | `fill_key_install_uni_cmd_dynsize_check_v2` | WIFI_UNIFIED_COMMAND |
| 69 | 700 | `chip_tx_deley_parm_init` | `tx_deley_parm_init` | `mt7992_tx_deley_parm_init` | CONFIG_TX_DELAY |
| 70 | 714 | `chip_dump_ser_stat` | `dump_ser_stat` | `mt7992_dump_ser_stat` | ERR_RECOVERY |
| 71 | 724 | `chip_sw_int_polling` | `sw_int_polling` | (default NULL) | WFDMA_WED |
| 72 | 735 | `chip_update_chip_cap` | `update_chip_cap` | (default NULL) | N/A |
| 73 | 744 | `chip_get_sub_chipid` | `get_sub_chipid` | (default NULL) | N/A |
| 74 | 763 | `ChkExceptionType` | `chk_exception_type` | 通过 `_RTMP_CHIP_DBG` → `hdev_ctrl.c` | 调试路径 |
| 75 | 773 | `chip_init_hw_ring_setting` | `init_hw_ring_setting` | `hwifi_init_hw_ring_setting` | 芯片私有 |
| 76 | 782 | `chip_do_extra_action` | `chip_extra_action` | `mt7992_extra_action` | 芯片私有 |
| 77 | 797 | `chip_set_rro_timeout` | `set_rro_timeout` | `mt7992_set_rro_timeout` | 芯片私有 |
| 78 | 805 | `chip_set_rro_rss_map` | `set_rro_rss_map` | `mt7992_set_rro_rss_map` | 芯片私有 |
| 79 | 813 | `chip_set_spe_fr_table` | `set_spe_fr_table` | `mt7992_set_spe_fr_table` | 芯片私有 |
| 80 | 827 | `chip_determine_mlo_type` | `determine_mlo_type` | (default NULL → MEDIATEK_TLV1_TYPE4_MLO_V2) | N/A |
| 81 | 837 | `chip_determine_mlo_allow` | `determine_mlo_allow` | (default NULL → return 1) | N/A |
| 82 | 848 | `chip_determine_hmlo_support` | `determine_hmlo_support` | (default NULL → MEDIATEK_TLV1_TYPE4_HMLO_SUPPORT) | N/A |

### 3.2 TXBF 代码块（§430-600）特殊分析

`#if defined(MT_MAC) && defined(TXBF_SUPPORT)` 块内的函数不走 ops 表，而是**直接硬编码**调 MT7992 同文件函数：

```
AsicBfStaRecUpdate(ad, ...)
    → mt_AsicBfStaRecUpdate()    [mt7992.c 内的 CmdBfStaRecUpdate 封装]
AsicBfeeStaRecUpdate(ad, ...)
    → mt_AsicBfeeStaRecUpdate()
AsicBfStaRecRelease(ad, ...)
    → mt_AsicBfStaRecRelease()
AsicBfPfmuMemAlloc(ad, ...)
    → CmdPfmuMemAlloc()
AsicBfPfmuMemRelease(ad, ...)
    → CmdPfmuMemRelease()
AsicTxBfTxApplyCtrl(ad, ...)
    → CmdTxBfTxApplyCtrl()
AsicTxBfApClientCluster(ad, ...)
    → CmdTxBfApClientCluster()
AsicTxBfHwEnStatusUpdate(ad, ...)
    → CmdTxBfHwEnableStatusUpdate()
AsicTxBfModuleEnCtrl(ad, ...)
    → CmdTxBfModuleEnCtrl()
AsicTxBfCfgBfPhy(ad, ...)
    → CmdETxBfCfgBfPhy()
```

这些 `Cmd*` 函数最终都通过 MCU 命令通道（`MtCmdSendMsg`）下发到固件。它们全部定义在 `chip/mcu/` 下或 `mt7992.c` 中。

### 3.3 条件编译分支完整枚举

| 条件宏 | 行号范围 | 分支行为 |
|--------|---------|----------|
| `TXBF_SUPPORT` | 24-32 | 启用 TxBFInit 分发 |
| `MICROWAVE_OVEN_SUPPORT` | 412-428 | 微波炉干扰检测/缓解（ops 表） |
| `MT_MAC && TXBF_SUPPORT` | 430-601 | **硬编码** TXBF MCU 命令路径 |
| `ZERO_PKT_LOSS_SUPPORT` | 392-402 | 零丢包信道统计 |
| `WIFI_UNIFIED_COMMAND` | 669-698 | 统一命令密钥安装 + 动态大小检查 |
| `CONFIG_TX_DELAY` | 700-711 | TX 延迟参数初始化 |
| `ERR_RECOVERY` | 713-733 | 错误恢复 SER dump |
| `MT7915_E1_WORKAROUND && WFDMA_WED_COMPATIBLE` | 722-732 | WFDMA 软件中断轮询 |

---

## 四、cmm_chip_mt.c：逐函数分析（621 行）

| # | 行号 | 函数名 | 调用关系 | 边界类型 |
|---|------|--------|---------|----------|
| 1 | 33 | `MTHifPolling` | 循环调用 `AsicExtWifiHifCtrl` → MCU | `RTMP_MAC_PCI` |
| 2 | 81 | `MTRadioOn` | `RTMP_RADIO_ON_OFF_CTRL`(宏→ops.MtCmdTx→`MtCmdSendMsg`) | MCU 命令 |
| 3 | 90 | `MTRadioOff` | `HcSetRadioCurStatByChannel` → 状态管理 | 软件状态 |
| 4 | 105 | `MTMlmeLpExit` | `MCU_CTRL_INIT`(宏→ops.MCUCtrlInit→MCU) + `RTMP_RADIO_ON_OFF_CTRL` | MCU 命令 |
| 5 | 137 | `MTMlmeLpEnter` | `HcSetAllSupportedBandsRadioOff` + `cntl_disconnect_request` | 混合 |
| 6 | 210 | `flip_mac_addr_bit` | 纯位运算，无硬件依赖 | 纯软件 |
| 7 | 232 | `avoid_mac_addr_conflict` | MAC 地址冲突避免，读 `ph_dev->ra_mac_table` | 纯软件 |
| 8 | 292 | `MtAsicSetMbssWdevIfAddrGen2` | MAC 地址计算 + `avoid_mac_addr_conflict` | `CONFIG_AP_SUPPORT` |
| 9 | 369 | `MtAsicSetApcliWdevIfAddr` | MAC 地址（含 `#ifdef MT_MAC` 分支：HW_IO_READ32→寄存器） | 混合 |
| 10 | 477 | `MtAsicSetWdevIfAddr` | 路由 `OPMODE_AP`/`OPMODE_STA` | 纯路由 |
| 11 | 498 | `mt_asic_pcie_aspm_dym_ctrl` | ops→`pcie_aspm_dym_ctrl` | `PCIE_ASPM_DYM_CTRL` |
| 12 | 516 | `mt_asic_twt_agrt_update` | ops→`twt_agrt_update`→`rtmp_twt_agrt_update` | `WIFI_TWT_SUPPORT` |
| 13 | 548 | `mt_asic_twt_agrt_update_by_cmd_task` | `rtmp_twt_agrt_update_by_cmd_task` | MCU 命令通道 |
| 14 | 561 | `mt_asic_twt_agrt_mgmt` | ops→`twt_agrt_mgmt`→`rtmp_twt_agrt_mgmt` | MCU 命令通道 |
| 15 | 577 | `mt_asic_twt_agrt_alloc` | → `mt_asic_twt_agrt_mgmt` | 封装 |
| 16 | 582 | `mt_asic_twt_agrt_free` | → `mt_asic_twt_agrt_mgmt`(NULL mgmt) | 封装 |
| 17 | 587 | `mt_asic_twt_mgmt_frame_offload` | ops→`mgmt_frame_offload`→`rtmp_mgmt_frame_offload` | MCU 命令通道 |

---

## 五、关键基础设施追踪

### 5.1 `hc_get_chip_ops()` → `hdev_ctrl.c:1649-1654`

```c
struct _RTMP_CHIP_OP *hc_get_chip_ops(void *hdev_ctrl)
{
    struct hdev_ctrl *ctrl = hdev_ctrl;
    return &ctrl->chip_ops;
}
```

### 5.2 `hc_register_chip_ops()` → `hdev_ctrl.c:1660-1664`

```c
void hc_register_chip_ops(void *hdev_ctrl, struct _RTMP_CHIP_OP *ops)
{
    struct hdev_ctrl *ctrl = hdev_ctrl;
    os_move_mem(&ctrl->chip_ops, ops, sizeof(*ops));
}
```

### 5.3 `struct hdev_ctrl` → `hdev_basic.h:168`

```c
struct hdev_ctrl {
    ...
    struct _RTMP_CHIP_OP chip_ops;    // +168
    struct _RTMP_ARCH_OP arch_ops;    // +169
    struct _RTMP_CHIP_DBG chip_dbg;   // +170
    ...
};
```

### 5.4 `struct _RTMP_CHIP_OP` → `cmm_chip.h:289-656`

- 约 100+ 个函数指针成员（含大量条件编译分支）
- 完整成员列表见 `cmm_chip.h:289-656`

### 5.5 `struct _RTMP_CHIP_DBG` → `cmm_chip.h:658-687`

- 调试接口：`dump_ps_table`, `dump_mib_info`, `show_tmac_info`, `dump_wtbl_info` 等约 30 个函数指针
- `ChkExceptionType()` (cmm_chip.c:763) 通过 `hc_get_chip_dbg()` 访问

### 5.6 MT7992 Ops 注册点 → `mt7992.c:13131-13531`

```c
static struct _RTMP_CHIP_OP mt7992_chip_op = { 0 };
static VOID mt7992_chipOp_init(struct _RTMP_ADAPTER *pAd, RTMP_CHIP_OP *chip_op)
{
    chip_op->AsicBbpInit = BBPInit;
    chip_op->AsicMacInit = init_mac_cr;
    chip_op->ChipSwitchChannel = switch_channel;
    chip_op->MtCmdTx = MtCmdSendMsg;
    …
}
// mt7992_init() 中的调用链：
    mt7992_chipOp_init(pAd, &mt7992_chip_op);          // mt7992.c:13530
    hc_register_chip_ops(ctrl, &mt7992_chip_op);       // mt7992.c:13531
```

MT7990 同样的模式：`mt7990_chipOp_init` + `hc_register_chip_ops(ctrl, &mt7990_chip_op)`

---

## 六、条件编译完整分支一览

### 6.1 cmm_chip.c 条件编译分支

```
┌─────────────────────────────────┬──────────┬──────────────┐
│ 条件宏                          │ 行号范围  │ 函数/功能     │
├─────────────────────────────────┼──────────┼──────────────┤
│ TXBF_SUPPORT                    │ 24-32    │ chip_tx_bf_init     │
│ MICROWAVE_OVEN_SUPPORT          │ 412-428  │ AsicMeasure/Mitigate │
│ MT_MAC && TXBF_SUPPORT          │ 430-601  │ TXBF MCU 硬编码路径 │
│ ZERO_PKT_LOSS_SUPPORT           │ 392-402  │ read_channel_stat   │
│ WIFI_UNIFIED_COMMAND            │ 669-698  │ 统一命令密钥安装    │
│ CONFIG_TX_DELAY                 │ 700-711  │ tx_deley_parm_init │
│ ERR_RECOVERY                    │ 713-733  │ dump_ser_stat      │
│ MT7915_E1_WORKAROUND &&         │          │                    │
│   WFDMA_WED_COMPATIBLE          │ 722-732  │ sw_int_polling      │
└─────────────────────────────────┴──────────┴──────────────┘
```

### 6.2 cmm_chip_mt.c 条件编译分支

```
┌─────────────────────────────────┬──────────┬────────────────┐
│ 条件宏                          │ 行号范围  │ 函数/功能       │
├─────────────────────────────────┼──────────┼────────────────┤
│ RTMP_MAC_PCI                    │ 35-78    │ MTHifPolling    │
│                                 │ 106-206  │ MTMlmeLpExit/Enter │
│ CONFIG_AP_SUPPORT               │ 108-134  │ MTMlmeLpExit AP │
│                                 │ 139-193  │ MTMlmeLpEnter AP │
│                                 │ 292-367  │ SetMbssWdevIfAddr│
│ CONFIG_STA_SUPPORT              │ 143-179  │ MTMlmeLpEnter STA │
│ ANDROID_SUPPORT                 │ 174-177  │ 跳过 BssTableInit │
│ MAC_ADDR_ADJACENT_CHK           │ 306-317  │ MAC 地址相邻检查 │
│                                 │ 335-343  │                    │
│ ENHANCE_NEW_MBSSID_MODE         │ 408-422  │ 增强 MBSSID 模式 │
│ MT_MAC                          │ 379-469  │ APCLI MAC 地址（含硬件读）│
│ CONFIG_APSTA_MIXED_SUPPORT      │ 369-475  │ SetApcliWdevIfAddr│
│ DOT11V_MBSSID_SUPPORT           │ 481-485  │ mbss_11v_set_if_addr │
│ PCIE_ASPM_DYM_CTRL_SUPPORT      │ 498-514  │ PCIe ASPM 动态控制│
│ DOT11_HE_AX && WIFI_TWT_SUPPORT │ 516-621  │ TWT 全路径      │
│ TWT_AGRT_ALLOC_SIM              │ 533-545  │ TWT AGRT 模拟释放│
└─────────────────────────────────┴──────────┴────────────────┘
```

---

## 七、有源码汇总表

按**边界类型**分类的完整跨界统计：

### 7.1 芯片私有实现（定义在 `mt7992.c` / `mt7990.c`）

通过 ops 表分发到芯片专属 .c 文件中的函数。这些函数本身可能调用 MCU 命令或 HIF 寄存器：

| cmm_chip.c 函数 | ops 指针 | 芯片目标 | 所在文件 |
|----------------|----------|---------|---------|
| `chip_tx_bf_init` | `TxBFInit` | `mt_WrapTxBFInit` | mt7992.c |
| `chip_get_sku_tbl_idx` | `get_sku_tbl_idx` | `mt7992_get_sku_tbl_idx` | mt7992.c |
| `chip_check_rf_lock_down` | `check_RF_lock_down` | `mt7992_check_RF_lock_down` | mt7992.c |
| `chip_ra_init` | `ra_init` | `mt7992_ra_init` | mt7992.c |
| `chip_get_rssi` | `rssi_get` | `mt7992_rssi_get` | mt7992.c |
| `chip_get_cninfo` | `cninfo_get` | `mt7992_cninfo_get` | mt7992.c |
| `chip_set_mgmt_pkt_txpwr` | `set_mgmt_pkt_txpwr_prctg` | `mt7992_set_mgmt_pkt_txpwr_prctg` | mt7992.c |
| `chip_show_rxv_info` | `rxv_info_show` | `mt7992_rxv_info_show` | mt7992.c |
| `chip_get_wf_path_comb` | `get_wf_path_comb` | `mt7992_get_wf_path_comb` | mt7992.c |
| `chip_get_rx_stat_all` | `get_rx_stat_all` | `mt7992_get_rx_stat_all` | mt7992.c |
| `chip_get_rx_stat` | `get_rx_stat` | `mt7992_get_rx_stat` | mt7992.c |
| 所有 chip_rxv_* | `rxv_*` | `mt7992_rxv_*` (12个) | mt7992.c |
| `chip_show_pwr_info` | `show_pwr_info` | `mt7992_show_pwr_info` | mt7992.c (v9.2) |
| `chip_dump_ser_stat` | `dump_ser_stat` | `mt7992_dump_ser_stat` | mt7992.c |
| `chip_init_hw_ring_setting` | `init_hw_ring_setting` | `hwifi_init_hw_ring_setting` | mt7992.c |
| `chip_do_extra_action` | `chip_extra_action` | `mt7992_extra_action` | mt7992.c |
| `chip_set_rro_timeout` | `set_rro_timeout` | `mt7992_set_rro_timeout` | mt7992.c |
| `chip_set_rro_rss_map` | `set_rro_rss_map` | `mt7992_set_rro_rss_map` | mt7992.c |
| `chip_set_spe_fr_table` | `set_spe_fr_table` | `mt7992_set_spe_fr_table` | mt7992.c |
| `chip_tx_deley_parm_init` | `tx_deley_parm_init` | `mt7992_tx_deley_parm_init` | mt7992.c |
| `chip_fill_key_install_cmd` | `fill_key_install_cmd` | `fill_key_install_cmd_v2` | mt7992.c |
| `chip_fill_key_install_uni_cmd` | `fill_key_install_uni_cmd` | `fill_key_install_uni_cmd_v2` | mt7992.c |

### 7.2 MCU 命令通道（通过 Cmd* / MtCmdSendMsg 下发到固件）

| 函数 | MCU 命令函数 | 固件接口 |
|------|-------------|---------|
| `chip_cmd_tx` | `MtCmdSendMsg` → 命令队列 → MCU | **完全有源码** |
| `chip_get_sta_per` | `MtCmdGetPER` → MCU | **完全有源码** |
| `AsicBfStaRecUpdate` | `CmdBfStaRecUpdate` → MCU | **完全有源码** |
| `AsicBfeeStaRecUpdate` | `CmdBfeeStaRecUpdate` → MCU | **完全有源码** |
| `AsicBfStaRecRelease` | `CmdBfStaRecRelease` → MCU | **完全有源码** |
| `AsicBfPfmuMemAlloc` | `CmdPfmuMemAlloc` → MCU | **完全有源码** |
| `AsicBfPfmuMemRelease` | `CmdPfmuMemRelease` → MCU | **完全有源码** |
| `AsicTxBfTxApplyCtrl` | `CmdTxBfTxApplyCtrl` → MCU | **完全有源码** |
| `AsicTxBfApClientCluster` | `CmdTxBfApClientCluster` → MCU | **完全有源码** |
| `AsicTxBfHwEnStatusUpdate` | `CmdTxBfHwEnableStatusUpdate` → MCU | **完全有源码** |
| `AsicTxBfModuleEnCtrl` | `CmdTxBfModuleEnCtrl` → MCU | **完全有源码** |
| `AsicTxBfCfgBfPhy` | `CmdETxBfCfgBfPhy` → MCU | **完全有源码** |
| `AsicHeraStbcPriorityCtrl` | `CmdHeraStbcPriorityCtrl` → MCU | **完全有源码** |
| `mt_asic_twt_agrt_update_by_cmd_task` | `rtmp_twt_agrt_update_by_cmd_task` → MCU | **完全有源码** |

### 7.3 软件状态管理（纯开源，无硬件依赖）

| 函数 | 范围 | 说明 |
|------|------|------|
| `flip_mac_addr_bit` | cmm_chip_mt.c:210 | 纯位运算 |
| `avoid_mac_addr_conflict` | cmm_chip_mt.c:232 | MAC 冲突避免 |
| `MtAsicSetWdevIfAddr` | cmm_chip_mt.c:477 | 路由分发 |
| `chip_determine_mlo_type/allow/hmlo_support` | cmm_chip.c:827-856 | 默认返回常量 |

### 7.4 默认 NULL（未实现，走 fallback）

cmm_chip.c 中约 15 个函数指针在 MT7992 中注册为 NULL：
- `eeread`, `eeread_range`, `FwInit`, `SetRxAnt`, `AsicMeasureFalseCCA`,
  `AsicMitigateMicrowave`, `tssi_set`, `pa_lna_set`, `get_tid_sn`,
  `hif_pci_slave_chip_defer_create`, `sw_int_polling`, `update_chip_cap`,
  `get_sub_chipid`, `get_rx_stat_band/path/user/comm`

这些函数调用时直接 return FALSE/0 或走空路径。

---

## 八、调用图（关键路径）

```
cfg80211 / 协议栈 / iwpriv
    │
    ├─ chip_cmd_tx() ──── ops.MtCmdTx ──── MtCmdSendMsg ──── [MCU 固件]
    │
    ├─ chip_ra_init() ─── ops.ra_init ──── mt7992_ra_init ──── [私有算法]
    │
    ├─ chip_fw_init() ──── ops.FwInit ──── NULL (MT7992 不做 fw_init)
    │
    ├─ chip_get_rssi() ─── ops.rssi_get ─── mt7992_rssi_get ─── [硬件状态]
    │
    ├─ chip_fill_key_install_cmd() ─── ops.fill_key_install_cmd
    │       └── fill_key_install_cmd_v2 ─── MCU 命令
    │
    ├─ AsicBfStaRecUpdate() [硬编码] ─── mt_AsicBfStaRecUpdate()
    │       └── CmdBfStaRecUpdate() ─── [MCU 命令]
    │
    ├─ chip_determine_mlo_type() ─── ops.determine_mlo_type
    │       └── NULL ─── 返回 MEDIATEK_TLV1_TYPE4_MLO_V2
    │
    └─ ChkExceptionType() ─── hc_get_chip_dbg() → chip_dbg.chk_exception_type
```

---

## 九、关键发现

1. **cmm_chip.c 是纯分发层**：所有 82 个函数都遵循同一模式——`hc_get_chip_ops()` → 判空 → 调 ops 函数指针。无硬件直接访问。

2. **TXBF 代码块（430-600行）例外**：不走 ops 表，而是通过 `#if defined(MT_MAC) && defined(TXBF_SUPPORT)` 条件编译直接硬编码调用 `mt_Asic*` / `Cmd*` 函数。这是历史遗留或性能优化。

3. **cmm_chip_mt.c 是混合层**：包含纯软件逻辑（MAC 地址计算）、ops 表转发（TWT、ASPM）、和少量直接硬件访问（`HW_IO_READ32` 在 `MtAsicSetApcliWdevIfAddr` 的 `MT_MAC` 分支中）。

4. **有源码清晰**：
   - 第一边界：`ops->func_ptr`——从 cmm_chip.c 分发到 `mt7992.c` 的函数（~40 个）
   - 第二边界：`Cmd*()` → MCU 命令队列 → 固件（约 15 个命令通道）
   - 第三边界：`MtCmdSendMsg` → firmware binary（完全有源码）

5. **条件编译分支覆盖全面**：对 `cmm_chip.c` 和 `cmm_chip_mt.c` 中的所有 `#ifdef` 分支均已读取并列出两个版本的路径。

---

## 附录 A：文件读取记录

### cmm_chip.c (858 行)
- [x] L1-100: 基础初始化/TxBF/EEPROM/RA/RSSI
- [x] L100-199: CNINFO/RXV/RX 统计系列
- [x] L200-299: RXV 统计续
- [x] L300-399: RXV dump系列/电源信息/AMPDU/ZERO_PKT
- [x] L400-499: 天线/微波炉/BF Starec/分配
- [x] L500-599: BF 释放/控制系列
- [x] L600-699: HERA STBC/TSSI/密钥安装/UNI_CMD
- [x] L699-797: TX_DELAY/ERR_RECOVERY/ChipID/Exception/Ring/ExtraAction
- [x] L797-858: RRO timeout/rss map/spe_fr/MLO

### cmm_chip_mt.c (621 行)
- [x] L1-100: HIF Polling/Radio On/Off
- [x] L100-199: MLME LP Exit/Enter（含 AP/STA）
- [x] L200-299: MLME续/MAC冲突避免
- [x] L300-399: MBSS/APCLI MAC地址
- [x] L400-499: APCLI续/Wdev地址路由
- [x] L500-599: PCIe ASPM/TWT 全路径
- [x] L600-621: TWT MGMT frame offload

### 附加文件
- [x] `cmm_chip.h` L289-687: `_RTMP_CHIP_OP` + `_RTMP_CHIP_DBG` 结构体
- [x] `hdev_ctrl.c` L1649-1664: `hc_get_chip_ops` / `hc_register_chip_ops` 实现
- [x] `hdev_basic.h` L168-170: `struct hdev_ctrl` 中的 chip_ops 字段
- [x] `mt7992.c` L13131-13346: `mt7992_chipOp_init` 全部 ops 注册
