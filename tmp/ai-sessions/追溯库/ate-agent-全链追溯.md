# ATE Agent 全链追溯报告

**文件：** `package/mtk/drivers/mt_wifi7/src/mt_wifi/ate/wlan_service/agent/agent.c`
**行数：** 9819 行
**日期：** 2026-07-11

---

## 1. 架构概述

该文件是 MediaTek WiFi 7 ATE (Automation Test Equipment) Agent 层，位于测试工具（QA 工具/iwpriv）与 MediaTek 闭源 Service 层之间的适配层。

### 角色定位

```
用户态工具 / iwpriv
      |
      v
 agent.c  ← 本文件（开源适配层）
      |
      v
 mt_serv_* / net_ad_* / sys_ad_* / test_op->*  ← 有源码（SDK 二进制）
      |
      v
 硬件寄存器 / FW
```

### 三个入口点

| 入口 | 描述 | 主调度函数 |
|------|------|-----------|
| HQA 帧协议 | 二进制/字符串测试帧 | `mt_agent_hqa_cmd_handler()` (L8712) |
| iwpriv CLI 动作 | "ATESTART"等动作命令 | `mt_agent_cli_act()` (L8847) |
| iwpriv CLI set | "ATETXMCS=15"等参数命令 | `mt_agent_cli_set_dw/ext()` (L9057/9741) |
| 服务生命周期 | init/exit | `mt_agent_init_service()` (L9775) |

---

## 2. 命令分发表结构

### HQA 命令表（7张表 → ~140+ 命令）

| 表名 | 偏移 | 包含命令 | 行号 |
|------|------|---------|------|
| CMD_SET0 | 0x1000 | OpenAdapter(0x0), CloseAdapter(0x1), GetChipInfo(0x2), SetTxPath(0xb), SetRxPath(0xc), SetTxPwrExt(0x11) 等 | L888 |
| CMD_SET1 | 0x1100 | SetFreqOffset(0x7), LowPwr(0xb), GetAntswapCap(0xd), SetEepromToFw(0xc), SetAntswap(0xe), **条件编译SEC_EFUSE_FILE_SUPPORT(0xf)** | L1201 |
| CMD_SET2 | 0x1200 | ResetTxRxCounter(0x0), CalBypass(0x8), SetRxVecIdx(0x9), SetFagcRssiPath(0xa) | L1338 |
| CMD_SET3 | 0x1300 | MacBbpRegRead(0x0), MacBbpRegWrite/BulkRead, RfRegBulkRead/Write, Read/WriteEeprom, GetTxPwr(0xd), DBDCTxTone(0x10), DBDCContinuousTx(0x11), Ca53RegRead(0x18), 等 ~28 项 | L2629 |
| CMD_SET4 | 0x1400 | GetThermalVal(0x1) | L2743 |
| CMD_SET5 | 0x1500 | ~60+ 项：GetFwInfo, SetStbc/Sgi/Dpd/Tssi, Calibration, MPS全系列, GetRxStatisticsAll, GetTestCap, ICAP, RXV Dump, RU Info, SetTxpwrDrop 等 | L5772 |
| CMD_SET6 | 0x1600 | 扩展命令：DBDCSetChannel(0x1), DBDCSetTXContent(0x2), DBDCStartTX(0x3), DBDCStartRX/StopTX/StopRX, **条件编译TXBF(0x8-0xc)**, SetTxTime, OffChScan, AtCmdGet/Set | L8588 |

### CLI 命令表

| 表名 | 用途 | 示例 | 行号 |
|------|------|------|------|
| `cli_act_cmds[]` | 动作命令 | ATESTART→`hqa_serv_start`, TXCOMMIT→`mt_serv_submit_tx`, RXFRAME→`mt_serv_start_rx`, DPD*→`mt_serv_dpd_prek_*` | L8811 |
| `cli_set_dw_cmds[]` | 双字参数 | ATETXMCS→`hqa_set_rate`, ATETXNSS→`hqa_set_nss`, ATETXSTBC→`hqa_set_stbc` | L9044 |
| `cli_set_ext_cmds[]` | 扩展参数 | ATECTRLBANDIDX, ATETXPOW0, ATECHANNEL, ATETXBW, ATETXANT, ATERXANT 等 | L9726 |
| `cli_show_cmds[]` | 显示命令 | ATETXDONE→`mt_agent_show_TxDone`, ATERUINFO→`mt_agent_show_ru_info` | L8942 |

---

## 3. 有源码函数完整清单

所有 `mt_serv_*`、`net_ad_*`、`sys_ad_*` 以及 `test_op->op_*` 调用都跨越有源码。

### 3.1 mt_serv_* 调用（Service 层）

```c
// === HQA 生命周期 ===
mt_serv_get_chip_info()            // L494, L554, L612, L2441, L8898
mt_serv_get_serv_test_by_band()    // L502, L559, L688, L757, L802, L1251, L1284, L1319, L2056, L2119, L2160, L2199, L2256, L2342, L2406, L2490, L2847, L2892, L2929, L3021, L3105, L3334, L3616, L3658, L3765, L3885, L4006, L4121, L4213, L4245, L4454, L4511, L4661, L4840, L4982, L5063, L5146, L5239, L5363, L5521, L5884, L5978, L6155, L6292, L6355, L6424, L6470, L6576, L6703, L6773, L6824, L6923, L7241, L7313
mt_serv_start()                    // L512
mt_serv_stop()                     // L568

// === TX/RX 路径 ===
mt_serv_set_tx_path()              // L698
mt_serv_set_rx_path()              // L767
mt_serv_tx_power_operation()       // L821, L2074, L6732, L6796

// === PHY 参数 ===
mt_serv_set_preamble()             // L933
mt_serv_set_rate()                 // L959, L8493
mt_serv_set_system_bw()            // L1009
mt_serv_set_per_pkt_bw()           // L1035
mt_serv_set_freq_offset()          // L1077, L1106
mt_serv_set_low_power()            // L1135
mt_serv_get_antswap_capability()   // L1151
mt_serv_set_antswap()              // L1177
mt_serv_set_eeprom_to_fw()         // L1193
mt_serv_reset_txrx_counter()       // L1229
mt_serv_set_cal_bypass()           // L1258
mt_serv_set_rx_vector_idx()        // L1292
mt_serv_set_fagc_rssi_path()       // L1330

// === 寄存器操作 ===
mt_serv_reg_eprm_operation()       // L1376(MAC_READ), L1421(MAC_WRITE), L1476(MAC_READ_BULK), L1556(RF_READ_BULK), L1636(RF_WRITE_BULK), L1674(EEPROM_READ), L1720(EEPROM_WRITE), L1780(EEPROM_READ_BULK), L1867(EEPROM_WRITE_BULK), L1987(GET_FREE_EFUSE_BLOCK), L2541(CA53_READ), L2588(CA53_WRITE)

// === 测试模式 ===
mt_serv_dbdc_tx_tone()             // L2283
mt_serv_dbdc_tx_tone_pwr()         // L2287
mt_serv_dbdc_continuous_tx()       // L2367
mt_serv_set_rx_filter_pkt_len()    // L2419
mt_serv_get_tx_info()              // L2439, L8896
mt_serv_get_cfg_on_off()           // L2499
mt_serv_get_tx_tone_pwr()          // L2615
mt_serv_get_thermal_val()          // L2692
mt_serv_store_cali()               // L5711

// === MPS (Multi-Packet Sequence) ===
mt_serv_mps_set_seq_data()         // L3820
mt_serv_mps_set_payload_length()   // L3942
mt_serv_mps_set_packet_count()     // L4057
mt_serv_mps_set_power_gain()       // L4173
mt_serv_mps_operation()            // L4220(START_TX), L4256(STOP_TX)
mt_serv_mps_set_nss()              // L4562
mt_serv_mps_set_per_packet_bw()    // L4712

// === Calibration ===
mt_serv_calibration_test_mode()    // L3589
mt_serv_do_cal_item()              // L3625
mt_serv_set_tmr()                  // L3672
mt_serv_get_chipid()               // L3688
mt_serv_get_sub_chipid()           // L3710

// === DPD (Digital Pre-Distortion) ===
mt_serv_set_dpd()                  // L3028
mt_serv_set_tssi()                 // L3053

// === RDD (Radar Detection) ===
mt_serv_set_rdd_on_off()           // L3393(start), L4419(stop)
mt_serv_get_rdd_cnt()              // L5155
mt_serv_get_rdd_content()          // L5166

// === RXV ===
mt_serv_rxv_dump_action()          // L3407, L3501
mt_serv_get_rxv_dump_ring_attr()   // L3418
mt_serv_get_rxv_content_len()      // L3426
mt_serv_get_rxv_dump_content()     // L3455
mt_serv_get_rxv_cnt()              // L5072
mt_serv_get_rxv_content()          // L5089

// === Recalibration ===
mt_serv_get_recal_cnt()            // L4991
mt_serv_get_recal_content()        // L5005

// === RX Statistics ===
mt_serv_get_wf_path_comb()         // L3127
mt_serv_get_rx_stat()              // L3210

// === Chip Capability ===
mt_serv_get_chip_capability()      // L3274
mt_serv_get_rf_type_capability()   // L3341

// === 信道/扫描 ===
mt_serv_set_channel()              // L5909
mt_serv_set_off_ch_scan()          // L6599

// === TX/RX 控制 ===
mt_serv_submit_tx()                // L6200
mt_serv_start_tx()                 // L6210
mt_serv_stop_tx()                  // L6366, L6979
mt_serv_revert_tx()                // L6379
mt_serv_start_rx()                 // L6307, L6980
mt_serv_stop_rx()                  // L6433

// === TX Content ===
mt_serv_set_tx_content()           // L6087
mt_serv_set_band_mode()            // L4329
mt_serv_get_band_mode()            // L4360
mt_serv_log_on_off()               // L4461
mt_serv_set_cfg_on_off()           // L2131

// === 功率 ===
mt_serv_set_txpwr_drop()           // L5735
mt_serv_set_txpwr_percentage()     // L5762

// === ICAP (Internal Capture) ===
mt_serv_set_icap_start()           // L4847
mt_serv_get_icap_status()          // L4856
mt_serv_get_icap_max_data_len()    // L4888
mt_serv_get_icap_data()            // L4903

// === TXBF（条件编译） ===
mt_serv_set_txbf_lna_gain()        // L7407
mt_serv_set_txbf_sa()              // L7522
mt_serv_set_bss_info()             // L7605
mt_serv_set_txbf_tx_apply()        // L7645
mt_serv_set_ibf_phase_comp()       // L7694
mt_serv_set_txbf_profile_tag_read()  // L7740
mt_serv_set_txbf_profile_tag_write() // L7754
mt_serv_set_txbf_profile_tag_invalid() // L7769
mt_serv_set_txbf_profile_tag_idx()    // L7784
mt_serv_set_txbf_pfmu_tag_bf_type()  // L7799
mt_serv_set_txbf_pfmu_tag_dbw()      // L7814
mt_serv_set_txbf_pfmu_tag_sumu()     // L7829
mt_serv_set_txbf_pfmu_tag_mem()      // L7876
mt_serv_set_txbf_pfmu_tag_matrix()   // L7923
mt_serv_set_txbf_pfmu_tag_snr()      // L7969
mt_serv_set_txbf_pfmu_tag_smart_ant() // L7983
mt_serv_set_txbf_pfmu_tag_se_idx()   // L7998
mt_serv_set_txbf_pfmu_tag_rmsd_thrd() // L8013
mt_serv_set_txbf_pfmu_tag_mcs_thrd() // L8057
mt_serv_set_txbf_pfmu_tag_time_out() // L8074
mt_serv_set_txbf_pfmu_tag_desired_bw() // L8089
mt_serv_set_txbf_pfmu_tag_desired_nr() // L8104
mt_serv_set_txbf_pfmu_tag_desired_nc() // L8119
mt_serv_set_txbf_pfmu_data_write()    // L8162
mt_serv_set_sta_rec_bf_update()       // L8172
mt_serv_set_sta_rec_bf_read()         // L8179
mt_serv_set_manual_assoc()            // L8186
mt_serv_set_tx_pkt_with_ibf()         // L8230
mt_serv_set_ibf_profile_update()      // L8278
mt_serv_set_ebf_profile_update()      // L8321
mt_serv_set_ibf_inst_cal()            // L8370
mt_serv_set_txbf_chan_profile_update() // L8421
mt_serv_set_ibf_inst_cal_init()        // L8577
mt_serv_set_txbf_profile_data_Write_20m_all()     // L7321
mt_serv_set_txbf_profile_data_Write_20m_all_5x5() // L7324
mt_serv_get_freq_offset()             // L2167, L2206

// === DNLK / GROUP / DPD prek（CLI 动作直接调用） ===
mt_serv_dnlk_clean()               // L8822
mt_serv_dnlk_2g()                  // L8823
mt_serv_dnlk_5g()                  // L8824
mt_serv_rxgaink()                  // L8825
mt_serv_group_prek_clean()         // L8826
mt_serv_group_prek_dump()          // L8827
mt_serv_group_prek_dump_5g()       // L8828
mt_serv_group_prek_dump_6g()       // L8829
mt_serv_group_prek()               // L8830
mt_serv_dpd_prek_clean()           // L8831
mt_serv_dpd_prek_dump_2g()         // L8832
mt_serv_dpd_prek_dump_5g()         // L8833
mt_serv_dpd_prek_dump_6g()         // L8834
mt_serv_dpd_prek_6g()              // L8835
mt_serv_dpd_prek_5g()              // L8836
mt_serv_dpd_prek_2g()              // L8837
mt_serv_dpd_prek()                 // L8838
mt_serv_continuous_tx()            // L8839
mt_serv_continuous_tx_stop()       // L8840
mt_serv_check_txv()                // L8841
mt_serv_tx_carr()                  // L8842
mt_serv_tx_carr_stop()             // L8843
mt_serv_init_test()                // L9787
mt_serv_exit_test()                // L9810
```

### 3.2 net_ad_* 调用（RF 引擎访问）

```c
net_ad_get()    // L851, L6629
net_ad_set()    // L878, L2980, L2981, L6667, L9579, L9580
```

### 3.3 sys_ad_* 调用（系统适配层）

```c
sys_ad_move_mem()        // 大量使用 - 内存拷贝（字节序转换后写入HQA帧）
sys_ad_alloc_mem()       // 大量使用 - 动态内存分配
sys_ad_free_mem()        // 大量使用 - 释放内存
sys_ad_zero_mem()        // 大量使用 - 清零
sys_ad_cmp_mem()         // L2796
sys_ad_set_mem()         // L5373, L9370
```

### 3.4 函数指针调用（test_op 层）

```c
serv_test->test_op->op_get_hetb_info()    // L5250
serv_test->test_op->op_set_ru_info()      // L5477, L5686, L9431
serv_test->test_op->op_set_tr_mac()       // L8561
```

---

## 4. 条件编译分支

### 4.1 `#ifdef TXBF_SUPPORT` (L6809 ~ L8585 = 1777 行)

文件中最大的条件块。包含：
- `hqa_get_ibf_status_ext()` — IBF 状态查询
- `hqa_set_ibf_value_ext()` — IBF 值设置（10 个 action case）
- `hqa_update_ibf_chan_prof_update_ext()` — 信道 profile 更新（含 h11~h51 通道系数）
- `hqa_update_ibf_chan_prof_update_all_ext()` — 批量 profile 写入
- 30+ `mt_agent_set_*()` 辅助函数（PFMU tag、profile、校准等）
- CMD_SET6 中 `TXBF_SUPPORT` 包装的 3 个命令入口（0x8-0xc）

### 4.2 `#ifdef SEC_EFUSE_FILE_SUPPORT` (L1216~L1218 = 3 行)

仅在 CMD_SET1 中添加 `hqa_set_sec_efuse_content`（0xf 命令）。

---

## 5. HQA 帧协议数据流

```
                     HQA 帧协议数据流
  ┌─────────────────────────────────────────────────────────┐
  │                       入口                              │
  │  mt_agent_hqa_cmd_handler() (L8712)                    │
  │     ├─ type==1: mt_agent_hqa_cmd_string_parser()       │
  │     │    → 按 CMD_TABLES[] 匹配字符串命令名             │
  │     │    → 填充 hqa_frame_eth (magic_no/type/id/length) │
  │     └─ type==0: 直接从二进制帧读取 cmd_id               │
  │                                                        │
  │  按 (cmd_id & 0xff00) 匹配 CMD_TABLES[7] 表            │
  │  按 (cmd_id & 0xff) 匹配具体 handler                    │
  │                                                        │
  │  handler = cmd_set[cmd_loop].handler                    │
  │       │                                                 │
  │       v                                                 │
  │  hqa_* 处理函数 (~80+ 个)                              │
  │       │                                                 │
  │       ├─ get_param_and_shift_buf() — 从帧解析参数       │
  │       ├─ CONFIG_SET_PARAM() — 设置内部参数               │
  │       ├─ mt_serv_*() — 调用 Service 层                  │
  │       ├─ update_hqa_frame() — 写回响应                  │
  │       └─ 返回 SERV_STATUS_*                             │
  └─────────────────────────────────────────────────────────┘
```

---

## 6. iwpriv CLI 数据流

```
  ┌─────────────────────────────────────────────────────────┐
  │  iwpriv wlan0 ATESTART                                 │
  │       │                                                 │
  │       v                                                 │
  │  mt_agent_cli_act() (L8847)                            │
  │       │ 按 cli_act_cmds[] 匹配 → handler() 直接调用     │
  │       v                                                 │
  │  hqa_serv_start() (L521) 或 mt_serv_submit_tx() 等     │
  │                                                        │
  ├─────────────────────────────────────────────────────────┤
  │  iwpriv wlan0 ATETXMCS 15                              │
  │       │                                                 │
  │       v                                                 │
  │  mt_agent_cli_set_dw() (L9057)                         │
  │       │ 按 cli_set_dw_cmds[] 匹配 → handler()           │
  │       v                                                 │
  │  hqa_set_rate() — 构造 HQA 帧 → 调用 mt_serv_set_rate()│
  │                                                        │
  ├─────────────────────────────────────────────────────────┤
  │  iwpriv wlan0 ATECHANNEL 36                            │
  │       │                                                 │
  │       v                                                 │
  │  mt_agent_cli_set_ext() (L9741)                        │
  │       │ 按 cli_set_ext_cmds[] 匹配 → handler()          │
  │       v                                                 │
  │  mt_agent_set_channel() → hqa_set_channel_ext()        │
  │                           → mt_serv_set_channel()      │
  └─────────────────────────────────────────────────────────┘
```

---

## 7. 文件内部结构分段

| 行号区间 | 内容 | 函数数 |
|---------|------|--------|
| L1-50 | 版权头 + includes + 全局变量 | - |
| L22-45 | `agent_trtok()` — 自制 strtok | 1 |
| L51-176 | `agent_cfg_find_next_token()` — HQA 配置解析状态机 | 1 |
| L178-334 | `set_param_and_shift_buf()` / `get_param_and_shift_buf()` — 参数序列化 | 2 |
| L336-438 | `show_rx_statistics()` — RX 统计显示（4 类型） | 1 |
| L440-519 | HQA 生命周期：`hqa_open_adapter()` / `hqa_serv_start()` | 3 |
| L521-599 | `hqa_serv_stop()` / `hqa_close_adapter()` | 2 |
| L601-910 | **CMD_SET0** + `hqa_get_chip_info/set_tx_path/set_rx_path/set_tx_power_ext/get_set_test_engine` | 7 |
| L911-1200 | `hqa_set_preamble/rate/nss/system_bw/per_pkt_bw/freq_offset/low_power/antswap/eeprom_to_fw` | 13 |
| L1201-1346 | **CMD_SET1+CMD_SET2** + `hqa_reset_txrx_counter/cal_bypass/rx_vector_idx/fagc_rssi_path` | 5 |
| L1348-1805 | MAC/BBP/RF 寄存器读写 + EEPROM 读写 + `memcpy_eeprom()` | 8 |
| L1807-2095 | EEPROM v1/v2 读写变体 + `hqa_get_tx_power` | 8 |
| L2097-2425 | `hqa_set_cfg_on_off/get_freq_offset/dbdc_tx_tone/dbdc_continuous_tx/set_rx_filter_pkt_len` | 7 |
| L2427-2660 | **CMD_SET3** + `hqa_get_tx_info/get_cfg_on_off/ca53_reg_read_write/get_tx_tone_pwr` | 7 |
| L2661-2746 | `hqa_get_thermal_val()` + **CMD_SET4** | 2 |
| L2748-3000 | `hqa_get_fw_info/set_stbc/short_gi/tx_pe/fixed_payload/set_dpd/tssi_onoff` | 9 |
| L3001-3312 | `hqa_get_rx_statistics_all/get_chip_capability/get_rf_type_capability` | 3 |
| L3314-3634 | `hqa_get_rxv_dump/calibration_test_mode/do_cal_item/tmr_setting/get_chipid/sub_chipid` | 7 |
| L3636-4193 | MPS 全系列：`set_seq_data/payload_length/packet_count/power_gain/start/stop` | 7 |
| L4195-4582 | `hqa_check_efuse_mode_type/nativemode/set_get_band_mode/rdd_start_stop/log_on_off/mps_set_nss` | 10 |
| L4584-4960 | `hqa_mps_set_per_packet_bw/icap_ctrl`（含 3 case） | 4 |
| L4962-5312 | `hqa_get_dump_recal/rxv_legacy/rdd/hetb_info` + `hqa_translate_ru_allocation` | 5 |
| L5314-5696 | `hqa_set_ru_info` + `hqa_set_ru_info_v2` | 3 |
| L5698-5835 | **CMD_SET5** + `hqa_w_cali/set_txpwr_drop/percentage` | 4 |
| L5837-6246 | `hqa_set_channel_ext/set_txcontent_ext/start_tx_ext` | 3 |
| L6248-6607 | `hqa_start_rx_ext/stop_tx_ext/stop_rx_ext/set_tx_time/off_ch_scan` | 6 |
| L6609-6806 | `hqa_testmode_at_cmd_get/set/ch_power_offset/cvt_power_offset` | 4 |
| L6809-8585 | **TXBF_SUPPORT 条件块** (~60 个函数) | ~60 |
| L8588-8653 | **CMD_SET6** + **CMD_TABLES[]** 主分发表 | - |
| L8655-8803 | `mt_agent_hqa_cmd_string_parser()` + `mt_agent_hqa_cmd_handler()` | 2 |
| L8805-8884 | CLI 动作命令表 + `mt_agent_cli_act()` | 2 |
| L8886-8983 | `mt_agent_show_TxDone/ru_info` + CLI show 表 | 4 |
| L8984-9043 | CLI set_w 表 + `mt_agent_cli_set_w()` | 2 |
| L9044-9110 | CLI set_dw 表 + `mt_agent_cli_set_dw()` | 2 |
| L9111-9350 | `mt_agent_set_bw/pwr/channel/txant/rxant/payload` | 9 |
| L9726-9770 | CLI set_ext 表 + `mt_agent_cli_set_ext()` | 2 |
| L9772-9819 | `mt_agent_init_service()` + `mt_agent_exit_service()` | 2 |

---

## 8. 汇总表

| 指标 | 数值 |
|------|------|
| 总行数 | 9819 |
| HQA 命令表 | 7 张（CMD_SET0-6） |
| 总命令条目 | ~140+ |
| CLI 命令表 | 5 张（act/show/set_w/set_dw/set_ext） |
| CLI 命令条目 | ~50 |
| `hqa_*` 处理函数 | ~80+ |
| `mt_agent_*` 代理函数 | ~30+ |
| 跨有源码的 `mt_serv_*` 调用 | ~130+ 处 |
| `net_ad_*` 调用 | 6 处 |
| 条件编译分支 | 2 个（TXBF_SUPPORT 1777行, SEC_EFUSE_FILE_SUPPORT 3行） |
| 默认 stub 函数 | 3 个（legacy/todo/deprecated） |
| `sys_ad_*` 适配调用 | 数百次 |
| 函数指针调用（test_op->） | 3 处 |

---

## 9. 关键发现

1. **文件 100% 开源** — 所有闭源逻辑都封装在 `mt_serv_*`、`net_ad_*`、`sys_ad_*` 和 `test_op->op_*` 之后，本文件仅做参数解析、帧封装/解封装和命令分发。

2. **最常跨越边界的函数** — `mt_serv_get_serv_test_by_band()` 在 ~80+ 处被调用，是所有 hqa 函数获取 band 实例的标准入口。

3. **HQA 帧格式** — 两种类型：type=0（二进制帧，需要 `SERV_OS_NTOH` 字节序转换）和 type=1（字符串帧，由 parser 解析）。

4. **CMD_SET5 最大** — 0x1500 偏移的命令表包含 ~60+ 个命令，覆盖校准、MPS、统计、ICAP、RU 等最多功能。

5. **TXBF 分支最大** — 1777 行（18% 的文件内容）在 `#ifdef TXBF_SUPPORT` 中，包含复杂的波束成形校准和 PFMU tag 设置。

6. **无内联硬件访问** — 文件中没有直接读写寄存器的代码，所有硬件访问经过 Service 层抽象。
