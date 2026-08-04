# 全链追溯报告：operation_logan.c

## 基本信息

| 项目 | 内容 |
|------|------|
| **文件路径** | `package/mtk/drivers/mt_wifi7/src/mt_wifi/ate/wlan_service/glue/hal/logan/operation_logan.c` |
| **行数** | 4748 行 |
| **版本标签** | Logan (AT 测试框架) |
| **功能定位** | ATE（Automatic Test Equipment）操作函数的 GLUE 实现层，连接上层测试服务框架与底层闭源 HAL/FW |
| **头文件依赖** | `#include "rt_config.h"`, `#include "operation.h"` |
| **声明注释** | 原始 module name 为 `operation_jedi.c`（见 L14），但实际路径名为 `operation_logan.c` |

---

## 一、调用链架构总览

整个文件遵循 **三层架构**：

```
[测试服务层]  (service_test / test_wlan_info)
     │
     ▼  mt_op_*()   ← 本文件（operation_logan.c）
     │
     ├─── tm_Set / tm_Get ──────────► net_ad_set / net_ad_get ──► [闭源：AT命令SC]
     │         (RF AT 命令封装)
     │
     ├─── MtCmd* / UniCmd* ─────────► [闭源：HAL FW 命令发送]
     │         (直接 FW 命令)
     │
     ├─── MtAsicSet* ───────────────► [闭源：ASIC 寄存器操作]
     │         (硬件寄存器)
     │
     ├─── hc_get_chip_ops() ────────► ops->function() ──────────► [闭源：Chip Ops 函数表]
     │         (芯片操作函数指针表)
     │
     ├─── chip_*() ─────────────────► [闭源：Chip 层辅助函数]
     │
     ├─── MAC_IO_WRITE32() ─────────► [闭源：MAC 寄存器直接写]
     │
     └─── net_ad_*() ───────────────► [闭源：网络适配器抽象层]
```

本文件中的每个 `mt_op_*()` 函数都是**纯胶水层**——不实现实际硬件逻辑，仅做参数封装和路由。

---

## 二、函数完整清单（共 85 个函数）

### 2.1 静态工具函数（2 个）

| # | 行号 | 函数名 | 作用 |
|---|------|--------|------|
| 1 | 30 | `tm_ch_num_to_freq()` | 信道号 → 频率 (MHz) 转换 |
| 2 | 57 | `tm_bw_hqa_mapping_at()` | QA Tool BW 映射 → FW BW 枚举 |

### 2.2 外部 API 函数（83 个）

按操作域分组：

#### 组 A：TRX 模式控制（6 个）

| # | 行 | 函数 | 调用路径 | 有源码 |
|---|----|------|---------|---------|
| 3 | 95 | `mt_op_set_tr_mac` | `GET_PAD` → `MtCmdATETest/UniCmdATETest` | `MtCmdATETest` / `UniCmdATETest` |
| 4 | 149 | `mt_op_set_tx_stream` | 同上 | 同上 |
| 5 | 198 | `mt_op_set_tx_path` | `tm_Set` → `net_ad_set` | `net_ad_set` |
| 6 | 213 | `mt_op_set_rx_path` | `tm_Set` → `net_ad_set` | `net_ad_set` |
| 7 | 229 | `mt_op_set_rx_filter` | `GET_PAD` → `MtCmdATETest/UniCmdATETest` | `MtCmdATETest` |
| 8 | 287 | `mt_op_set_clean_persta_txq` | 同上 | 同上 |

#### 组 B：配置开关（2 个）

| # | 行 | 函数 | 调用路径 | 有源码 |
|---|----|------|---------|---------|
| 9 | 349 | `mt_op_set_cfg_on_off` | `tm_Set` → `net_ad_set` | `net_ad_set` |
| 10 | 366 | `mt_op_log_on_off` | `tm_Get` + `sys_ad_*` | `net_ad_get`, `sys_ad_*` |

#### 组 C：天线/端口/时序（4 个）

| # | 行 | 函数 | 调用路径 | 有源码 |
|---|----|------|---------|---------|
| 11 | 501 | `mt_op_set_antenna_port` | `MtCmdSetAntennaPort` | `MtCmdSetAntennaPort` |
| 12 | 527 | `mt_op_set_slot_time` | `MtCmdATESetSlotTime` | `MtCmdATESetSlotTime` |
| 13 | 548 | `mt_op_set_power_drop_level` | `MtCmdATESetPowerDropLevel` | `MtCmdATESetPowerDropLevel` |
| 14 | 573 | `mt_op_set_rx_filter_pkt_len` | `tm_Set` | `net_ad_set` |

#### 组 D：天线交换/EEPROM/频率（6 个）

| # | 行 | 函数 | 调用路径 | 有源码 |
|---|----|------|---------|---------|
| 15 | 595 | `mt_op_get_antswap_capability` | 空实现（return SUCCESS 占位） | — |
| 16 | 604 | `mt_op_set_antswap` | 空实现 | — |
| 17 | 613 | `mt_op_set_eeprom_to_fw` | `MtCmdEfusBufferModeSet` | `MtCmdEfusBufferModeSet` |
| 18 | 629 | `mt_op_set_freq_offset` | `tm_Set` | `net_ad_set` |
| 19 | 641 | `mt_op_set_freq_offset_c2` | `tm_Set` | `net_ad_set` |
| 20 | 654 | `mt_op_set_phy_counter` | `MtCmdSetPhyCounter` | `MtCmdSetPhyCounter` |

#### 组 E：RXV/FAGC/模式/ICAP（10 个）

| # | 行 | 函数 | 调用路径 | 有源码 |
|---|----|------|---------|---------|
| 21 | 673 | `mt_op_set_rxv_index` | `MtCmdSetRxvIndex` | `MtCmdSetRxvIndex` |
| 22 | 692 | `mt_op_set_fagc_path` | `MtCmdSetFAGCPath` | `MtCmdSetFAGCPath` |
| 23 | 711 | `mt_op_set_fw_mode` | `MtCmdATEModeCtrl` | `MtCmdATEModeCtrl` |
| 24 | 729 | `mt_op_set_rf_test_mode` | `MtCmdRfTestSwitchMode` | `MtCmdRfTestSwitchMode` |
| 25 | 750 | `mt_op_set_test_mode_start` | 复合：`GET_PAD` → `hc_*` → `MAC_IO_WRITE32` → `net_ad_*` → `mt_op_set_fw_mode` → `uni_cmd_rro_rx_path` | 多处 |
| 26 | 885 | `mt_op_set_test_mode_abort` | 复合：回退流程调用多个 `mt_op_*` | 多处 |
| 27 | 1039 | `mt_op_backup_and_set_cr` | `mt_test_mac_backup_and_set_cr` | `mt_test_mac_*` |
| 28 | 1053 | `mt_op_restore_cr` | `mt_test_mac_restore_cr` | `mt_test_mac_*` |
| 29 | 1068 | `mt_op_set_ampdu_ba_limit` | `mt_test_mac_set_ampdu_ba_limit` | `mt_test_mac_*` |
| 30 | 1083 | `mt_op_set_sta_pause_cr` | `mt_test_mac_set_sta_pause_cr` | `mt_test_mac_*` |

#### 组 F：MAC/BBP/RF 寄存器操作（5 个）

| # | 行 | 函数 | 调用路径 | 有源码 |
|---|----|------|---------|---------|
| 31 | 1095 | `mt_op_set_ifs_cr` | `mt_test_mac_set_ifs_cr` | `mt_test_mac_*` |
| 32 | 1109 | `mt_op_write_mac_bbp_reg` | **空实现** | — |
| 33 | 1118 | `mt_op_read_bulk_mac_bbp_reg` | **空实现** | — |
| 34 | 1127 | `mt_op_read_bulk_rf_reg` | **空实现** | — |
| 35 | 1136 | `mt_op_write_bulk_rf_reg` | **空实现** | — |

#### 组 G：TX/RX 核心操作（6 个）

| # | 行 | 函数 | 调用路径 | 有源码 |
|---|----|------|---------|---------|
| 36 | 1145 | `mt_op_read_bulk_eeprom` | **空实现** | — |
| 37 | 1154 | `mt_op_start_tx` | `tm_Set` × 18 次 | `net_ad_set` |
| 38 | 1231 | `mt_op_stop_tx` | `tm_Set` | `net_ad_set` |
| 39 | 1243 | `mt_op_start_rx` | `tm_Set` × 7 次 | `net_ad_set` |
| 40 | 1281 | `mt_op_stop_rx` | `tm_Set` | `net_ad_set` |
| 41 | 1293 | `mt_op_set_channel` | `tm_Set` + `GET_PAD` → `chip_ops->ChipCheckPrek` + `MtPwrLimitTblChProc` | `ChipCheckPrek`, `net_ad_set` |

#### 组 H：TX 内容/前导码/速率/BW/RXV（11 个）

| # | 行 | 函数 | 调用路径 | 有源码 |
|---|----|------|---------|---------|
| 42 | 1390 | `mt_op_set_tx_content` | `tm_Set` × 13+ | `net_ad_set` |
| 43 | 1473 | `mt_op_set_preamble` | `tm_Set` | `net_ad_set` |
| 44 | 1508 | `mt_op_set_rate` | `tm_Set` | `net_ad_set` |
| 45 | 1524 | `mt_op_set_system_bw` | `tm_Set` | `net_ad_set` |
| 46 | 1536 | `mt_op_set_per_pkt_bw` | `tm_Set` | `net_ad_set` |
| 47 | 1548 | `mt_op_reset_txrx_counter` | `tm_Set` + `chip_get_rx_stat_all` | `chip_get_rx_stat_all` |
| 48 | 1566 | `mt_op_set_rx_vector_idx` | `tm_Set` | `net_ad_set` |
| 49 | 1584 | `mt_op_set_fagc_rssi_path` | `tm_Set` | `net_ad_set` |
| 50 | 1599 | `mt_op_get_rx_stat_leg` | `GET_PAD` → `chip_get_rx_stat` + `physical_device_*` | `chip_get_rx_stat` |
| 51 | 1757 | `mt_op_get_rxv_dump_action` | `chip_rxv_dump_*` | `chip_rxv_dump_*` |
| 52 | 1782 | `mt_op_get_rxv_dump_ring_attr` | `GET_PAD` → `ad->rxv_dump_ctrl` | 结构体成员直接读 |

#### 组 I：Tone/CW/MU-MIMO（4 个）

| # | 行 | 函数 | 调用路径 | 有源码 |
|---|----|------|---------|---------|
| 53 | 1804 | `mt_op_get_rxv_content_len` | `chip_rxv_content_len` | `chip_rxv_content_len` |
| 54 | 1824 | `mt_op_get_rxv_dump_rxv_content` | `chip_rxv_dump_rxv_content_compose` | `chip_rxv_dump_rxv_content_compose` |
| 55 | 1844 | `mt_op_dbdc_tx_tone` | `tm_Set` × 7+ | `net_ad_set` |
| 56 | 1895 | `mt_op_dbdc_tx_tone_pwr` | `MtCmdTxTonePower` | `MtCmdTxTonePower` |

#### 组 J：连续TX/校准/ICAP（6 个）

| # | 行 | 函数 | 调用路径 | 有源码 |
|---|----|------|---------|---------|
| 57 | 1920 | `mt_op_dbdc_continuous_tx` | `tm_Set` × 6+ | `net_ad_set` |
| 58 | 1970 | `mt_op_get_tx_info` | `tm_Set` + `tm_Get` | `net_ad_set/get` |
| 59 | 1988 | `mt_op_get_rx_statistics_all` | **空实现** | — |
| 60 | 1997 | `mt_op_calibration_test_mode` | `MtCmdRfTestSwitchMode` | `MtCmdRfTestSwitchMode` |
| 61 | 2020 | `mt_op_set_icap_start` | `hc_get_chip_ops` → `ops->ICapStart` | `ICapStart` (if `INTERNAL_CAPTURE_SUPPORT`) |
| 62 | 2053 | `mt_op_get_icap_status` | `hc_get_chip_ops` → `ops->ICapStatus` | `ICapStatus` |

#### 组 K：ICAP数据/校准项/芯片ID/MPS（11 个）

| # | 行 | 函数 | 调用路径 | 有源码 |
|---|----|------|---------|---------|
| 63 | 2080 | `mt_op_get_icap_max_data_len` | 常量返回 | — |
| 64 | 2088 | `mt_op_get_icap_data` | `ops->ICapGetIQData` / `ops->ICapCmdSolicitRawDataProc` | Chip Ops |
| 65 | 2125 | `mt_op_do_cal_item` | `tm_Set` | `net_ad_set` |
| 66 | 2139 | `mt_op_set_band_mode` | 返回 NOT_SUPPORTED | — |
| 67 | 2148 | `mt_op_get_chipid` | `net_ad_get_chip_info` | `net_ad_get_chip_info` |
| 68 | 2164 | `mt_op_get_sub_chipid` | `chip_get_sub_chipid` | `chip_get_sub_chipid` |
| 69 | 2186 | `mt_op_mps_start` | `tm_Set` | `net_ad_set` |
| 70 | 2199 | `mt_op_mps_set_nss` | `tm_Set` (循环) | `net_ad_set` |
| 71 | 2215 | `mt_op_mps_set_per_packet_bw` | `tm_Set` (循环) | `net_ad_set` |
| 72 | 2231 | `mt_op_mps_set_packet_count` | `tm_Set` (循环) | `net_ad_set` |
| 73 | 2247 | `mt_op_mps_set_payload_length` | `tm_Set` (循环) | `net_ad_set` |

#### 组 L：功率控制（10 个）

| # | 行 | 函数 | 调用路径 | 有源码 |
|---|----|------|---------|---------|
| 74 | 2263 | `mt_op_mps_set_power_gain` | `tm_Set` (循环) | `net_ad_set` |
| 75 | 2279 | `mt_op_mps_set_seq_data` | `sys_ad_alloc_mem` + `tm_Set` | `net_ad_set` |
| 76 | 2312 | `mt_op_get_tx_pwr` | `tm_Get` | `net_ad_get` |
| 77 | 2340 | `mt_op_set_tx_pwr` | `tm_Set` | `net_ad_set` |
| 78 | 2370 | `mt_op_set_ch_pwr_offset` | `tm_Set` | `net_ad_set` |
| 79 | 2404 | `mt_op_set_cvt_pwr_offset` | `tm_Set` | `net_ad_set` |
| 80 | 2445 | `mt_op_get_freq_offset` | `tm_Get` | `net_ad_get` |
| 81 | 2468 | `mt_op_get_freq_offset_c2` | `tm_Get` | `net_ad_get` |
| 82 | 2491 | `mt_op_get_cfg_on_off` | `tm_Set` + `tm_Get` | `net_ad_set/get` |
| 83 | 2516 | `mt_op_get_tx_tone_pwr` | `MtCmdRfTestGetTxTonePower` | `MtCmdRfTestGetTxTonePower` |

#### 组 M：校准/DPD/TSSI/热敏/RDD（9 个）

| # | 行 | 函数 | 调用路径 | 有源码 |
|---|----|------|---------|---------|
| 84 | 2537 | `mt_op_get_recal_cnt` | **空实现** | — |
| 85 | 2545 | `mt_op_get_recal_content` | **空实现** | — |
| 86 | 2552 | `mt_op_get_rxv_cnt` | **空实现** | — |
| 87 | 2560 | `mt_op_get_rxv_content` | **空实现** | — |
| 88 | 2568 | `mt_op_set_cal_bypass` | `MtCmdDoCalibration` | `MtCmdDoCalibration` |
| 89 | 2588 | `mt_op_set_dpd` | `MtAsicSetDPD` | `MtAsicSetDPD` |
| 90 | 2608 | `mt_op_set_tssi` | `MtAsicSetTSSI` | `MtAsicSetTSSI` |
| 91 | 2628 | `mt_op_get_thermal_val` | `MtCmdGetThermalTempAdcResult` | `MtCmdGetThermalTempAdcResult` |
| 92 | 2653 | `mt_op_set_rdd_test` | `MtCmdSetRDDTestExt` | `MtCmdSetRDDTestExt` |

#### 组 N：事件回调/离道扫描/RDD（5 个）

| # | 行 | 函数 | 调用路径 | 有源码 |
|---|----|------|---------|---------|
| 93 | 2678 | `mt_op_evt_rf_test_cb` | `net_ad_rf_test_cb` | `net_ad_rf_test_cb` |
| 94 | 2692 | `mt_op_set_off_ch_scan` | `UniCmdOffChScan` / `mt_cmd_off_ch_scan` | `UniCmdOffChScan` |
| 95 | 2831 | `mt_op_get_rdd_cnt` | `ATECtrl->log_dump[]` 直接读 | 结构体访问 |
| 96 | 2865 | `mt_op_get_rdd_content` | `ATECtrl->log_dump[]` 读 + 循环解析 | 结构体访问 |
| 97 | 2990 | `mt_op_set_muru_manual` | `wifi_test_muru_set_manual_config` / `UniCmdMuruParameterSet` | `UniCmdMuruParameterSet` |

#### 组 O：MU-RU/TAM/统计/路径（13 个）

| # | 行 | 函数 | 调用路径 | 有源码 |
|---|----|------|---------|---------|
| 98 | 3202 | `mt_op_set_tam_arb` | `wifi_test_muru_set_arb_op_mode` | 有源码 |
| 99 | 3220 | `mt_op_set_mu_count` | `UniCmdMuruParameterSet` / `set_muru_mu_tx_pkt_cnt` | 有源码 |
| 100 | 3264 | `mt_op_trigger_mu_counting` | 同上 | 同上 |
| 101 | 3309 | `mt_op_get_rx_stat_band` | `chip_get_rx_stat_all` | `chip_get_rx_stat_all` |
| 102 | 3352 | `mt_op_get_rx_stat_path` | 从静态 `test_rx_stat_all[]` 读 | 静态变量访问 |
| 103 | 3384 | `mt_op_get_rx_stat_user` | 同上 | 同上 |
| 104 | 3400 | `mt_op_get_rx_stat_comm` | 同上 | 同上 |
| 105 | 3421 | `mt_op_set_rx_user_idx` | `mt_cmd_set_rx_stat_user_idx` | `mt_cmd_set_rx_stat_user_idx` |
| 106 | 3441 | `mt_op_get_wf_path_comb` | `chip_get_wf_path_comb` | `chip_get_wf_path_comb` |
| 107 | 3463 | `mt_op_get_hetb_info` | `tm_Set` + `tm_Get` × 5 | `net_ad_set/get` |
| 108 | 3525 | `mt_op_set_ru_aid` | `MtCmdATETest` / `UniCmdATETest` | `MtCmdATETest` |
| 109 | 3577 | `mt_op_set_ru_info` | `tm_Set` × 多次 + `sys_ad_*` | `net_ad_set` |
| 110 | 3720 | `mt_op_set_mutb_spe` | `hc_get_chip_dbg` → `chip_dbg->chip_ctrl_spe` | Chip Ops |

#### 组 P：DNLK/RXGAIN/FRTBL/PUNCTURE/TMR（7 个）

| # | 行 | 函数 | 调用路径 | 有源码 |
|---|----|------|---------|---------|
| 111 | 3741 | `mt_op_set_test_mode_dnlk_clean` | `ad->DnlCalOfst = 0` + `sys_ad_zero_mem` | 结构体直接操作 |
| 112 | 3765 | `mt_op_set_test_mode_rxgaink` | `MtCmdDoCalibration` | `MtCmdDoCalibration` |
| 113 | 3808 | `mt_op_set_frtbl_info` | `UniCmdATETest` (if WIFI_UNIFIED_COMMAND) | `UniCmdATETest` |
| 114 | 3873 | `mt_op_set_preamble_punc_cfg` | `UniCmdATETest` (if WIFI_UNIFIED_COMMAND) | `UniCmdATETest` |
| 115 | 3918 | `mt_op_set_tmr` | `tm_Set` × 6 | `net_ad_set` |
| 116 | 3971 | `mt_op_set_txpwr_power_drop` | `MtCmdTxPowerDropCtrl` | `MtCmdTxPowerDropCtrl` |
| 117 | 3995 | `mt_op_set_txpwr_power_percentage` | `MtCmdTxPowerPercentCtrl` | `MtCmdTxPowerPercentCtrl` |

#### 组 Q：TXBF PFMU Tag 系列（20 个）— 全部在 `#ifdef TXBF_SUPPORT` 下

| # | 行 | 函数 | 调用路径 | 有源码 |
|---|----|------|---------|---------|
| 118 | 4021 | `mt_op_set_ibf_phase_cal_e2p_update` | `ops->iBFPhaseCalE2PUpdate` | Chip Ops |
| 119 | 4074 | `mt_op_set_ibf_phase_cal_init` | `ops->iBFPhaseCalInit` | Chip Ops |
| 120 | 4097 | `mt_op_set_wite_txbf_pfmu_tag` | `ops->write_txbf_pfmu_tag` | Chip Ops |
| 121 | 4121 | `mt_op_set_txbf_pfmu_tag_invalid` | `ops->set_txbf_pfmu_tag(TAG1_INVALID)` | Chip Ops |
| 122 | 4145 | `mt_op_set_txbf_pfmu_tag_idx` | `ops->set_txbf_pfmu_tag(TAG1_PFMU_ID)` | Chip Ops |
| 123 | 4172 | `mt_op_set_txbf_pfmu_tag_bf_type` | `ops->set_txbf_pfmu_tag(TAG1_IEBF)` | Chip Ops |
| 124 | 4199 | `mt_op_set_txbf_pfmu_tag_dbw` | `ops->set_txbf_pfmu_tag(TAG1_DBW)` | Chip Ops |
| 125 | 4226 | `mt_op_set_txbf_pfmu_tag_sumu` | `ops->set_txbf_pfmu_tag(TAG1_SU_MU)` | Chip Ops |
| 126 | 4253 | `mt_op_get_wrap_ibf_cal_ibf_mem_alloc` | `ops->iBfCaliBfPfmuMemAlloc` | Chip Ops |
| 127 | 4279 | `mt_op_get_wrap_ibf_cal_ebf_mem_alloc` | `ops->iBfCaleBfPfmuMemAlloc` | Chip Ops |
| 128 | 4305 | `mt_op_set_txbf_pfmu_tag_mem` | `ops->set_txbf_pfmu_tag(TAG1_MEM_ROW/COL*)` | Chip Ops |
| 129 | 4362 | `mt_op_set_txbf_pfmu_tag_matrix` | `ops->set_txbf_pfmu_tag(TAG1_NR/NC/NG/LM/CB/HTC)` | Chip Ops |
| 130 | 4392 | `mt_op_set_txbf_pfmu_tag_snr` | `ops->set_txbf_pfmu_tag(TAG1_SNR_STS0~7)` | Chip Ops |
| 131 | 4448 | `mt_op_set_txbf_pfmu_tag_smart_ant` | `ops->set_txbf_pfmu_tag(TAG2_SMART_ANT)` | Chip Ops |
| 132 | 4476 | `mt_op_set_txbf_pfmu_tag_se_idx` | `ops->set_txbf_pfmu_tag(TAG2_SE_ID)` | Chip Ops |
| 133 | 4504 | `mt_op_set_txbf_pfmu_tag_rmsd_thrd` | `ops->set_txbf_pfmu_tag(TAG2_RMSD_THRESHOLD)` | Chip Ops |
| 134 | 4532 | `mt_op_set_txbf_pfmu_tag_time_out` | `ops->set_txbf_pfmu_tag(TAG2_IBF_TIMEOUT)` | Chip Ops |
| 135 | 4560 | `mt_op_set_txbf_pfmu_tag_desired_bw` | `ops->set_txbf_pfmu_tag(TAG2_IBF_DBW)` | Chip Ops |
| 136 | 4588 | `mt_op_set_txbf_pfmu_tag_desired_nr` | `ops->set_txbf_pfmu_tag(TAG2_IBF_NROW)` | Chip Ops |
| 137 | 4616 | `mt_op_set_txbf_pfmu_tag_desired_nc` | `ops->set_txbf_pfmu_tag(TAG2_IBF_NCOL)` | Chip Ops |

#### 组 R：TXBF数据写入/手动关联/芯片信息（4 个）

| # | 行 | 函数 | 调用路径 | 有源码 |
|---|----|------|---------|---------|
| 138 | 4644 | `mt_op_set_txbf_pfmu_data_write` | `ops->write_txbf_profile_data` | Chip Ops |
| 139 | 4669 | `mt_op_set_manual_assoc` | `ops->set_manual_assoc` | Chip Ops |
| 140 | 4695 | `mt_op_get_chip_info` | `net_ad_get_chip_info` | `net_ad_get_chip_info` |
| 141 | 4724 | `mt_op_get_rx_sw_count` | `tm_Get` | `net_ad_get` |

---

## 三、有源码详细分析

本文件的代码全部是"开源胶水层"，所有实际硬件操作都跨越到有源码。共识别出 **6 条主要有源码**：

### 边界 1：`net_ad_set()` / `net_ad_get()` — AT RF 命令路径

```
tm_Set(_id, _data) = net_ad_set(winfos, _id, _data)      [L24]
tm_Get(_id, _data, _rsp) = net_ad_get(winfos, _id, _data, _rsp)  [L25]
```

- **使用频率**：文件中约 130+ 次调用
- **闭源位置**：`net_ad_set()` 和 `net_ad_get()` 实现在 service 层，不在本文件
- **透传数据**：`RF_AT_FUNCID_*` 常量作为命令 ID，数据在 `u_int32` 间传递
- **典型用法**：设置单个参数（频率、功率、速率等）

### 边界 2：`MtCmd*()` / `UniCmd*()` — FW 命令路径

| 有源码函数 | 使用处 |
|---------|--------|
| `MtCmdATETest(ad, &param)` | L138, L187, L276, L335, L3565 |
| `UniCmdATETest(ad, &param, feature, num, NULL)` | L140, L189, L278, L337, L3567, L3866, L3911 |
| `MtCmdSetAntennaPort(ad, ...)` | L518 |
| `MtCmdATESetSlotTime(ad, ...)` | L540 |
| `MtCmdATESetPowerDropLevel(ad, ...)` | L565 |
| `MtCmdDoCalibration(ad, ...)` | L2581, L3801 |
| `MtCmdTxTonePower(ad, ...)` | L1913 |
| `MtCmdRfTestSwitchMode(ad, ...)` | L743, L2011 |
| `MtCmdATEModeCtrl(ad, ...)` | L722 |
| `MtCmdSetPhyCounter(ad, ...)` | L666 |
| `MtCmdSetRxvIndex(ad, ...)` | L685 |
| `MtCmdSetFAGCPath(ad, ...)` | L704 |
| `MtCmdSetRDDTestExt(ad, ...)` | L2671 |
| `MtCmdEfusBufferModeSet(ad, ...)` | L624 |
| `MtAsicSetDPD(ad, ...)` | L2601 |
| `MtAsicSetTSSI(ad, ...)` | L2621 |
| `MtCmdGetThermalTempAdcResult(ad, ...)` | L2644 |
| `MtCmdTxPowerDropCtrl(ad, ...)` | L3988 |
| `MtCmdTxPowerPercentCtrl(ad, ...)` | L4012 |
| `MtCmdRfTestGetTxTonePower(ad, ...)` | L2530 |
| `UniCmdOffChScan(ad, ...)` | L2815 |
| `UniCmdMuruParameterSet(ad, ...)` | L3195, L3251, L3294 |
| `UniCmdRroRxPath(ad, ...)` | L866, L1018 |

- **使用模式**：构造 `_EXT_CMD_ATE_TEST_MODE_T` 或 `_UNI_CMD_TEST_TR_PARAM_CTRL_T` 结构体，填充参数后通过 `MtCmdATETest` / `UniCmdATETest` 发送给固件
- **条件编译选择**：`#ifndef WIFI_UNIFIED_COMMAND` → 走旧版 `MtCmd*`；`#else` → 走新版 `UniCmd*`

### 边界 3：`hc_get_chip_ops()` → `RTMP_CHIP_OP` 函数指针表

```
ops = hc_get_chip_ops(ad->hdev_ctrl);  // 获取芯片操作表
if (ops->FunctionName)
    ret = ops->FunctionName(ad, ...);
```

调用的函数指针成员：

| 函数指针 | 使用行 |
|---------|--------|
| `ops->ChipCheckPrek(ad, SwChCfg)` | L1378 |
| `ops->ICapStart(ad, data)` | L2040 |
| `ops->ICapStatus(ad)` | L2069 |
| `ops->ICapGetIQData(ad, ...)` | L2108 |
| `ops->ICapCmdSolicitRawDataProc(ad, ...)` | L2111 |
| `ops->iBFPhaseCalE2PUpdate(ad, ...)` | L4063 |
| `ops->iBFPhaseCalInit(ad)` | L4090 |
| `ops->write_txbf_pfmu_tag(hdev_ctrl, tag, val)` | L4113 |
| `ops->set_txbf_pfmu_tag(hdev_ctrl, tag, val)` | L4136+ |
| `ops->iBfCaliBfPfmuMemAlloc(ad, ...)` | L4271 |
| `ops->iBfCaleBfPfmuMemAlloc(ad, ...)` | L4297 |
| `ops->write_txbf_profile_data(ad, ...)` | L4661 |
| `ops->set_manual_assoc(ad, ...)` | L4686 |

这些函数指针在芯片初始化时由有源码填充，指向各芯片（MT7981/7986/7990/7991/7992 等）的具体实现。

### 边界 4：`chip_*()` 系列 — Chip 辅助函数

| 有源码函数 | 使用行 |
|---------|--------|
| `chip_get_rx_stat_all(ad, ...)` | L1561, L3326 |
| `chip_get_rx_stat(ad, ...)` | L1666 |
| `chip_rxv_dump_stop(ad)` | L1771 |
| `chip_rxv_dump_buf_clear(ad)` | L1773 |
| `chip_rxv_dump_buf_alloc(ad, ...)` | L1775 |
| `chip_rxv_dump_start(ad)` | L1776 |
| `chip_rxv_content_len(ad, ...)` | L1818 |
| `chip_rxv_dump_rxv_content_compose(ad, ...)` | L1838 |
| `chip_get_sub_chipid(ad, ...)` | L2176 |
| `chip_get_wf_path_comb(ad, ...)` | L3456 |

### 边界 5：`hc_*()` / `GET_PAD_FROM_NET_DEV()` — 适配器获取

| 宏/函数 | 使用频率 | 作用 |
|---------|---------|------|
| `GET_PAD_FROM_NET_DEV(ad, winfos->net_dev)` | ~80 次 | 从网络设备获取 RTMP_ADAPTER |
| `hc_get_mac_dev(ad)` | L773, L906 | 获取 MAC 设备结构 |
| `hc_get_hw_band_idx(ad)` | L782, L914 | 获取硬件 band 索引 |
| `hc_get_chip_ops(ad->hdev_ctrl)` | 大量 | 获取芯片操作表 |
| `hc_get_chip_cap(ad->hdev_ctrl)` | L2812 | 获取芯片能力 |
| `hc_get_chip_dbg(ad->hdev_ctrl)` | L3734 | 获取芯片调试接口 |

### 边界 6：`net_ad_*()` — 网络适配器抽象

| 函数 | 使用行 |
|------|--------|
| `net_ad_get_chip_info(winfos, ...)` | L784, L2154, L4707 |
| `net_ad_exit_normal(winfos, bak)` | L817 |
| `net_ad_init_txpwr(winfos, ...)` | L835 |
| `net_ad_enter_normal(winfos, bak)` | L1008 |
| `net_ad_rf_test_cb(winfos, ...)` | L2687 |
| `net_ad_get_band_idx(virtual_device, ...)` | L3029, L3241, L3287 |
| `net_ad_get_wmm_idx(virtual_device, ...)` | L3031 |
| `net_ad_get_speidx(winfos, ...)` | L3015 |

---

## 四、条件编译全分支分析

### 4.1 `CONFIG_HW_HAL_OFFLOAD` — 主线开关

```
#ifdef CONFIG_HW_HAL_OFFLOAD
    struct _EXT_CMD_ATE_TEST_MODE_T param;
    ...
    MtCmdATETest(ad, &param);
#else
    // 无代码——函数直接 return SUCCESS 或降级
#endif
```

- **作用**：整个 ATE HW offload 路径的编译开关
- **影响范围**：约 20 个函数
- **未定义时的行为**：函数返回 `SERV_STATUS_SUCCESS`，实际无操作

### 4.2 `WIFI_UNIFIED_COMMAND` — API 选择

```
#ifndef WIFI_UNIFIED_COMMAND
    param.ucAteIdx = EXT_ATE_SET_TRX;
    MtCmdATETest(ad, &param);
#else
    param.ucAction = ENUM_TR_PARAM_SET;
    u8TestTrParamFeature = UNI_ATE_TRX_FEATURE;
    UniCmdATETest(ad, &param, ...);
#endif
```

- **旧路径**：`_EXT_CMD_ATE_TEST_MODE_T` + `MtCmdATETest`
- **新路径**：`_UNI_CMD_TEST_TR_PARAM_CTRL_T` + `UniCmdATETest`
- **差异**：新路径引入 Feature ID（`u8TestTrParamFeature`），使用统一命令框架

### 4.3 `CONFIG_LOGAN_ARHT_SOC_NOT_USE` — SoC 特化

```
#ifndef CONFIG_LOGAN_ARHT_SOC_NOT_USE
    #define PLE_TOP_HOST_REPORT2_ADDR 0x820c0098
    #define PLE_TOP_PLE_FUNC_CTRL_2_ADDR 0x820c0074
#endif
```

- **L777-780**：`mt_op_set_test_mode_start` 中写 PLE 寄存器
- **L910-912**：`mt_op_set_test_mode_abort` 中写 PLE 寄存器（不同值）
- **未定义时**：执行 PLE 寄存器操作（针对特定 SoC 如 ARHT）
- **定义时**：跳过这些寄存器写

### 4.4 `INTERNAL_CAPTURE_SUPPORT` — ICAP 开关

```
#ifdef INTERNAL_CAPTURE_SUPPORT
    if (ops->ICapStart != NULL)
        ret = ops->ICapStart(ad, prICapInfo);
#endif
```

- **影响函数**：`mt_op_set_icap_start` (L2038), `mt_op_get_icap_status` (L2067), `mt_op_get_icap_data` (L2106)
- **未定义时**：函数返回 SUCCESS 但无实际调用

### 4.5 `TXBF_SUPPORT` — 波束成形开关

```
#ifdef TXBF_SUPPORT
    // 全部 TXBF PFMU Tag 操作 (L4020-L4693)
    // 包含约 20 个函数
#endif
```

- **影响范围**：从 L4020 到 L4693，共约 674 行
- **未定义时**：所有 TXBF 函数被排除

### 4.6 `CONFIG_AP_SUPPORT` / `CFG_SUPPORT_FALCON_MURU`

```
#if defined(CONFIG_AP_SUPPORT) && defined(CFG_SUPPORT_FALCON_MURU)
    wifi_test_muru_set_manual_config(ad, &MuruManCfg);
#endif
```

- **影响函数**：`mt_op_set_muru_manual` (L2995), `mt_op_set_mu_count` (L3226), `mt_op_trigger_mu_counting` (L3270)

### 4.7 `SINGLE_SKU_V2` — 功率表

```
#ifdef SINGLE_SKU_V2
    MtPwrLimitTblChProc(ad, band_idx, ch_band, configs->ctrl_ch, central_ch0);
#endif  // L1382-1385
```

仅在 `mt_op_set_channel` 中使用。

### 4.8 `NONEED` — 死代码

```
#if defined(NONEED)
    ret = net_ad_init_wdev(winfos, test_config, band_idx);
#endif
#if defined(NONEED)
    ret = net_ad_release_wdev(winfos, test_config, band_idx);
#endif
```

L829-833, L984-990：已被条件编译排除的旧代码。

---

## 五、空实现/存根函数清单（10 个）

以下函数仅有 `return SERV_STATUS_SUCCESS` 骨架，无实际逻辑：

| 行 | 函数 | 原因 |
|----|------|------|
| 595 | `mt_op_get_antswap_capability` | 未实现 |
| 604 | `mt_op_set_antswap` | 未实现 |
| 1109 | `mt_op_write_mac_bbp_reg` | 未实现 |
| 1118 | `mt_op_read_bulk_mac_bbp_reg` | 未实现 |
| 1127 | `mt_op_read_bulk_rf_reg` | 未实现 |
| 1136 | `mt_op_write_bulk_rf_reg` | 未实现 |
| 1145 | `mt_op_read_bulk_eeprom` | 未实现 |
| 1988 | `mt_op_get_rx_statistics_all` | 未实现 |
| 2537 | `mt_op_get_recal_cnt` | 未实现 |
| 2545 | `mt_op_get_recal_content` | 未实现 |
| 2552 | `mt_op_get_rxv_cnt` | 未实现 |
| 2560 | `mt_op_get_rxv_content` | 未实现 |

---

## 六、关键宏定义

| 宏 | 定义 | 作用 |
|----|------|------|
| `tm_Set(_id, _data)` | `net_ad_set(winfos, _id, _data)` | 写 RF AT 参数 |
| `tm_Get(_id, _data, _rsp)` | `net_ad_get(winfos, _id, _data, _rsp)` | 读 RF AT 参数 |
| `GET_PAD_FROM_NET_DEV(ad, net_dev)` | 从 net_device 获取 `RTMP_ADAPTER*` | 适配器获取 |
| `RF_AT_FUNCID_*` | 在 `operation.h` 中定义 | AT 命令功能 ID（约 60+ 个） |
| `SERV_STATUS_*` | 在 service 层定义 | 状态码 |

---

## 七、汇总统计

| 统计项 | 数值 |
|--------|------|
| 文件总行数 | 4748 |
| 函数总数 | 85（2 静态 + 83 API） |
| 空实现（存根） | 12 |
| 跨有源码函数 | 73 |
| 条件编译分支数 | 8（`CONFIG_HW_HAL_OFFLOAD`, `WIFI_UNIFIED_COMMAND`, `CONFIG_LOGAN_ARHT_SOC_NOT_USE`, `INTERNAL_CAPTURE_SUPPORT`, `TXBF_SUPPORT`, `CONFIG_AP_SUPPORT`+`CFG_SUPPORT_FALCON_MURU`, `SINGLE_SKU_V2`, `NONEED`） |
| 调用的外部闭源符号 | ~50+ |
| TXBF 相关函数数 | 20 |
| MU-RU 相关函数数 | 5 |
| MPS 相关函数数 | 8 |

---

## 八、调用链总结图

```
  上层测试框架 (service_test)
          │
          ▼  mt_op_*() (本文件 4748行)
          │
     ┌────┼────┬────┬────┬────┬────┐
     │    │    │    │    │    │    │
     ▼    ▼    ▼    ▼    ▼    ▼    ▼
  tm_    MtCmd* chip_  hc_*   net_ad_*  MAC_IO_
  Set/   UniCmd*       ops->             WRITE32
  Get                  func()
     │    │    │    │    │    │
     ▼    ▼    ▼    ▼    ▼    ▼
  ──────────── 有源码 ────────────►
     │    │    │    │    │    │
     ▼    ▼    ▼    ▼    ▼    ▼
  FW AT  FW    Chip  HW    service  HW
  Cmd    Cmd   HAL   Reg    layer   Reg
```
