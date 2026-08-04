# ATE 全链追溯报告：service_test.c + test_engine.c

> MediaTek SDK — wlan_service/service/ 模块
> 追溯日期：2026-07-11
> 文件版本：service_test.c (4394 行)、test_engine.c (3566 行)

---

## 目录

1. [整体架构总览](#1-整体架构总览)
2. [调用链：初始化与启动](#2-调用链初始化与启动)
3. [调用链：TX 子系统](#3-调用链tx-子系统)
4. [调用链：RX 子系统](#4-调用链rx-子系统)
5. [调用链：信道/频段配置](#5-调用链信道频段配置)
6. [调用链：功率控制](#6-调用链功率控制)
7. [调用链：校准与 DPD](#7-调用链校准与-dpd)
8. [调用链：寄存器/EFUSE 操作](#8-调用链寄存器efuse-操作)
9. [调用链：TXBF（条件编译）](#9-调用链txbf条件编译)
10. [条件编译全分支清单](#10-条件编译全分支清单)
11. [有源码分析](#11-有源码分析)
12. [汇总表](#12-汇总表)

---

## 1. 整体架构总览

```
┌────────────────────────────────────────────────────────────────┐
│                    ～ 用户态 / 测试 Agent ～                    │
│                     ate_agent.c (157758 字节)                    │
└──────────────────────────┬─────────────────────────────────────┘
                           │ IOCTL/RFTEST 命令
                           ▼
┌────────────────────────────────────────────────────────────────┐
│  【service_test.c】服务层（OPEN SOURCE）                      │
│  角色：命令分发 + 参数校验 + net_ad / op 桥接                 │
│  入口：mt_serv_main() → 7 个分支                              │
│  核心：mt_serv_init_op() 注册 ~110 个 mt_op_* 回调           │
│  每个 mt_serv_* 函数 = ops->op_*() 或 net_ad_*() 调用        │
└──────────────────────────┬─────────────────────────────────────┘
                           │ 调用 ops 函数表 / net_ad 函数
                           ▼
┌────────────────────────────────────────────────────────────────┐
│  【test_engine.c】引擎层（OPEN SOURCE）                       │
│  角色：TX/RX 逻辑编排、PHY 速率计算、IPG 时序、MPS、堆栈管理  │
│  入口：mt_engine_start() / mt_engine_subscribe_tx() 等        │
│  核心算法：calc_txlen / calc_phy / calc_ipg                   │
└──────────────────────────┬─────────────────────────────────────┘
                           │ 调用 ops / net_ad
                           ▼
┌────────────────────────────────────────────────────────────────┐
│  【operation.h】HAL 胶合层（PUBLIC HEADER, IMPL CLOSED）      │
│  声明 ~110 个 mt_op_* 函数声明                                │
│  包含 test_mac.h 和 net_adaption.h → CLOSED SOURCE            │
└──────────────────────────┬─────────────────────────────────────┘
                           │
           ┌───────────────┴───────────────┐
           ▼                               ▼
┌────────────────────┐    ┌────────────────────────┐
│  test_mac.h        │    │  net_adaption.h         │
│  （CLOSED）        │    │  （CLOSED）             │
│  test_operation    │    │  net_ad_*() 实现         │
│  struct + 回调实现  │    │  FW 命令 / 寄存器访问   │
└────────────────────┘    └────────────────────────┘
           │                       │
           └───────┬───────────────┘
                   ▼
┌────────────────────────────────────────────────────────────────┐
│  【sys_adaption.h】OS 抽象层（OPEN SOURCE）                   │
│  Linux kernel 封装：spinlock、completion、skb、task、memory  │
│  声明：sys_ad_alloc_mem / sys_ad_move_mem / sys_ad_*         │
│  实现也在 CLOSED 侧（glue/osal/）                             │
└────────────────────────────────────────────────────────────────┘
```

### 模块间数据流

```
ate_agent.c (外部消息)
  │
  ▼
mt_serv_main(serv_test, item)           ← service_test.c:4348
  │
  ├── SERV_TEST_ITEM_INIT  → mt_serv_init_test()
  ├── SERV_TEST_ITEM_START → mt_serv_start()
  ├── SERV_TEST_ITEM_STOP  → mt_serv_stop()
  ├── SERV_TEST_ITEM_START_TX → mt_serv_start_tx()
  ├── SERV_TEST_ITEM_STOP_TX  → mt_serv_stop_tx()
  ├── SERV_TEST_ITEM_START_RX → mt_serv_start_rx()
  └── SERV_TEST_ITEM_STOP_RX  → mt_serv_stop_rx()
```

所有 `mt_serv_xxx()` 函数最终调用：
- `serv_test->test_op->op_xxx()` — 函数指针表（HAL 有源码实现）
- `net_ad_xxx()` — 网络适配函数（HAL 有源码实现）
- `sys_ad_xxx()` — 系统适配函数（部分开源实现，部分有源码）

---

## 2. 调用链：初始化与启动

### 2.1 整体初始化

```
mt_serv_main(serv_test, SERV_TEST_ITEM_INIT)          [L4354]
  └── mt_serv_init_test(serv_test)                     [L500]
        ├── mt_serv_get_chip_info(serv_test, &info)    [L4286]
        │     └── net_ad_get_chip_info(winfo, info)    ← CLOSED
        ├── mt_serv_init_config(configs, band_idx)     [L193]
        │     ├── sys_ad_alloc_mem(pkt, TEST_PKT_LEN)  ← CLOSED
        │     ├── SERV_OS_INIT_COMPLETION()             → init_completion() [Linux]
        │     ├── sys_ad_move_mem(template, 32)         ← CLOSED
        │     └── sys_ad_zero_mem(...)                  ← CLOSED
        ├── mt_serv_init_op(ops)                        [L33]
        │     └── 注册全部 op_xxx 函数指针 (~110 个)
        │           ├── ops->op_set_tr_mac = mt_op_set_tr_mac
        │           ├── ops->op_set_tx_stream = mt_op_set_tx_stream
        │           ├── ops->op_start_tx = mt_op_start_tx
        │           ├── ops->op_start_rx = mt_op_start_rx
        │           ├── ops->op_set_channel = mt_op_set_channel
        │           ├── ... 全部 ~110 个
        │           └── #ifdef TXBF_SUPPORT: +22 个 BF 回调
        ├── sys_ad_zero_mem(test_bkcr, ...)             ← CLOSED
        ├── sys_ad_zero_mem(test_rx_statistic, ...)     ← CLOSED
        └── sys_ad_zero_mem(test_log_dump, ...)         ← CLOSED
```

### 2.2 进入测试模式

```
mt_serv_main(serv_test, SERV_TEST_ITEM_START)           [L4362]
  └── mt_serv_start(serv_test)                          [L587]
        └── ops->op_set_test_mode_start(               ← CLOSED
              winfo, &bak, &configs)
```

### 2.3 引擎级 Start

```
mt_engine_start(winfos, bak, configs, ops, bks, rx_stat, en_log)  [L2561]
  ├── net_ad_get_chip_info(winfos, &info)                         ← CLOSED
  ├── [Step1] op_mode 检查
  ├── sys_ad_alloc_mem(test_pkt, TEST_PKT_LEN)                    ← CLOSED
  ├── [Step2] ops->op_set_fw_mode(winfos, 1)                      ← CLOSED
  ├── [Step3] ops->op_backup_and_set_cr(winfos, bks, band_idx)     ← CLOSED
  ├── [Step4] mt_engine_init_mps(test_config)                     [L316]
  │     └── sys_ad_alloc/sys_ad_zero_mem/SERV_OS_ALLOCATE_SPIN_LOCK
  ├── [Step5] ops->op_set_tr_mac(winfos, TXRX, FALSE, band)       ← CLOSED
  │        + ops->op_set_rx_filter(winfos, rx_filter)             ← CLOSED
  ├── [Step6] net_ad_init_thread(winfos, configs)                 ← CLOSED
  ├── [Step7] net_ad_exit_normal(winfos, bak)                     ← CLOSED
  ├── [Step8] net_ad_init_wdev(winfos, configs, band_idx)          ← CLOSED
  │        + net_ad_init_txpwr(winfos, configs, band_idx)          ← CLOSED
  └── 设置 op_mode = OP_MODE_START
```

---

## 3. 调用链：TX 子系统

### 3.1 TX 调度总入口

```
mt_serv_main(serv_test, SERV_TEST_ITEM_START_TX)        [L4370]
  └── mt_serv_start_tx(serv_test)                       [L907]
        ├── net_ad_set(winfo, DBDC_BAND_IDX, ...)       ← CLOSED
        ├── net_ad_set(winfo, MAC_HEADER, ...)           ← CLOSED
        ├── net_ad_set(winfo, SEQ_CTRL, ...)             ← CLOSED
        └── ops->op_start_tx(winfo, band, configs)      ← CLOSED
```

### 3.2 TX 关闭

```
mt_serv_stop_tx(serv_test)                               [L954]
  └── ops->op_stop_tx(winfo, band)                      ← CLOSED
```

### 3.3 引擎级 TX 准备（test_engine.c）

#### 3.3.1 TX 订阅 — 为每个 STA 分配 WTBL + 准备数据包

```
mt_engine_subscribe_tx(ops, winfos, vdev, configs, band)  [L2257]
  ├── mt_engine_calc_duty_cycle(configs)                   [L510]
  │     └── mt_engine_calc_ipg_param_by_ipg(configs)       [L2918]
  │           ├── mt_engine_get_sigext_time_by_phymode()   [L357]
  │           ├── mt_engine_get_slot_time_by_phymode()     [L390]
  │           └── mt_engine_get_cw(ipg, slot_time)         [L495]
  ├── mt_engine_convert_bw()                               [L1491]
  ├── mt_engine_decode_gi(configs->tx_mode, configs->sgi)  [L1581]
  ├── mt_engine_decode_ltf(configs->tx_mode, configs->sgi) [L1618]
  ├── mt_engine_get_gi_ltf()                               [L1518]
  ├── mt_engine_txmode2fixrate(&tx_info, configs)          [L2193]
  ├── [单用户] net_ad_alloc_wtbl()                          ← CLOSED
  │     └── mt_engine_store_tx_info()                      [L1366]
  │           ├── net_ad_fill_phy_info()                    ← CLOSED
  │           ├── net_ad_handle_mcs32()                     ← CLOSED
  │           ├── net_ad_apply_wtbl()                       ← CLOSED
  │           ├── mt_engine_stack_push()                   [L1284]
  │           ├── mt_engine_prepare_tx()                   [L1112]
  │           │     ├── mt_engine_calc_txlen()             [L654]
  │           │     │     ├── CCK:     cck_mode_map[] 查表
  │           │     │     ├── OFDM:    ofdm_mode_map[] 查表
  │           │     │     ├── HT:      n_mode_map[] 查表 + nss*bw
  │           │     │     ├── VHT:     ac_mode_map_bw{20,40,80,160}[] 查表
  │           │     │     └── HE SU:   he_su_mode_map_bw{20,40,80,160}[] 查表
  │           │     │     └── HE TB/EHT: 子载波映射 + calc_bytes_by_time
  │           │     │           ├── mt_engine_map_subcarriers()       [L577]
  │           │     │           ├── mt_engine_map_subcarriers_short() [L600]
  │           │     │           └── mt_engine_calc_bytes_by_time()    [L619]
  │           │     ├── mt_engine_calc_hlen()               [L989]
  │           │     └── mt_engine_prepare_burst()           [L1071]
  │           │           └── mt_engine_calc_ampdu()        [L1040]
  │           ├── net_ad_compose_pkt()                      ← CLOSED
  │           ├── net_ad_alloc_pkt()                        ← CLOSED
  │           └── net_ad_free_pkt()                         ← CLOSED
  ├── [多用户] for_each ru_info:
  │     ├── mt_engine_calc_phy()                             [L2046]
  │     │     ├── mt_engine_calc_symbol_by_bytes()           [L1760]
  │     │     ├── mt_engine_calc_afactor()                   [L1828]
  │     │     ├── mt_engine_calc_pe_disamb()                 [L1921]
  │     │     ├── mt_engine_calc_extr_sym()                  [L1891]
  │     │     │     └── mt_engine_calc_l_ldpc()              [L1867]
  │     │     └── mt_engine_recalc_phy_info()                [L1991]
  │     └── mt_engine_add_allocation()                       [L1680]
  │           └── mt_engine_get_sub_band()                   [L1656]
  ├── MT_MU: ops->op_set_muru_manual()                      ← CLOSED
  ├── ops->op_set_ampdu_ba_limit()                           ← CLOSED
  ├── ops->op_set_sta_pause_cr()                             ← CLOSED
  ├── mt_engine_apply_spe_antid()                           [L2109]
  │     ├── net_ad_get_band_idx()                            ← CLOSED
  │     ├── net_ad_get_speidx()                              ← CLOSED
  │     ├── net_ad_fill_spe_antid()                          ← CLOSED
  │     └── ops->op_set_mutb_spe()                          ← CLOSED
  ├── ops->op_set_preamble_punc_cfg()                       ← CLOSED
  └── ops->op_set_frtbl_info()                              ← CLOSED
```

#### 3.3.2 TX 启动 — 入队 + HW 触发

```
mt_engine_start_tx(winfos, configs, ops, band_idx)      [L3024]
  ├── net_ad_set_device_info()                            ← CLOSED
  ├── [TXBF] net_ad_set_bss_info()                       ← CLOSED (#ifdef)
  ├── ops->op_set_tr_mac(RX_RXV, FALSE, band)            ← CLOSED
  ├── [HE TB] ops->op_hetb_ctrl(TX_CFG)                  ← CLOSED
  ├── net_ad_cfg_queue(FALSE/TRUE)                        ← CLOSED
  ├── mt_engine_apply_ipg_param()                        [L1179]
  │     ├── ops->op_set_ifs_cr()                         ← CLOSED
  │     ├── ops->op_set_slot_time()                      ← CLOSED
  │     ├── net_ad_get_wmm_idx()                         ← CLOSED
  │     └── net_ad_set_wmm_param_by_qid()                ← CLOSED
  ├── for round: for stack_idx:
  │     ├── net_ad_cfg_wtbl()                            ← CLOSED
  │     └── net_ad_enq_pkt()                             ← CLOSED (多次)
  ├── [MU] ops->op_set_mu_cnt() + ops->op_trigger_mu_counting() ← CLOSED
  ├── [HE TB] ops->op_hetb_ctrl(TX_START)                ← CLOSED
  ├── net_ad_post_tx(winfos, configs, band, NULL)        ← CLOSED
  └── ops->op_set_tr_mac(TX, TRUE, band)                 ← CLOSED
```

#### 3.3.3 TX 停止

```
mt_engine_stop_tx(winfos, configs, ops, band_idx)       [L3282]
  ├── [MU] ops->op_trigger_mu_counting(FALSE)             ← CLOSED
  ├── [MU] ops->op_set_mu_cnt(0)                         ← CLOSED
  ├── #ifdef ATE_TXTHREAD: net_ad_thread_stop_tx()        ← CLOSED
  ├── ops->op_set_tr_mac(TX, FALSE, band)                ← CLOSED
  ├── [IPG>0] net_ad_clean_sta_q()                       ← CLOSED
  ├── [IPG>0] net_ad_get_omac_idx()                      ← CLOSED
  ├── [IPG>0] ops->op_set_clean_persta_txq()              ← CLOSED
  ├── [IPG>0] ops->op_restore_cr(RESTORE_TX)              ← CLOSED
  └── [TB] ops->op_hetb_ctrl(TX_STOP)                    ← CLOSED
```

---

## 4. 调用链：RX 子系统

### 4.1 RX 启动

```
mt_serv_start_rx(serv_test)                               [L972]
  ├── mt_serv_reset_txrx_counter(serv_test)               [L1830]
  │     └── ops->op_reset_txrx_counter(winfo, band)       ← CLOSED
  ├── ops->op_set_rx_user_idx(winfo, band, user_idx)      ← CLOSED
  └── ops->op_start_rx(winfo, band, configs)              ← CLOSED
```

### 4.2 RX 停止

```
mt_serv_stop_rx(serv_test)                                [L1002]
  └── ops->op_stop_rx(winfo, band)                       ← CLOSED
```

### 4.3 引擎级 RX 启动

```
mt_engine_start_rx(winfos, configs, ops, band_idx)       [L3384]
  ├── net_ad_set_device_info()                             ← CLOSED
  ├── #ifdef TXBF: net_ad_set_bss_info()                  ← CLOSED
  ├── ops->op_set_rx_user_idx()                           ← CLOSED
  ├── ops->op_set_tr_mac(RX_RXV, FALSE/TRUE, band)        ← CLOSED
  ├── net_ad_cfg_queue(FALSE/TRUE)                        ← CLOSED
  ├── ops->op_set_phy_counter(0, band)                    ← CLOSED
  ├── ops->op_set_phy_counter(1, band)                    ← CLOSED
  ├── [TB RX]: mt_engine_calc_phy() for ru_info          [L2046]
  │     └── mt_engine_search_dom_ru(configs)              [L2076]
  └── [TB/HE_MU]: ops->op_hetb_ctrl(RX_CFG) / op_set_ru_aid() ← CLOSED
```

### 4.4 引擎级 RX 停止

```
mt_engine_stop_rx(winfos, configs, ops, band_idx)       [L3527]
  └── ops->op_set_tr_mac(TX, FALSE) + TR_MAC(RX, FALSE)  ← CLOSED
```

---

## 5. 调用链：信道/频段配置

### 5.1 设置信道

```
mt_serv_set_channel(serv_test)                              [L626]
  ├── 计算 tx_ant_mask / rx_ant_mask（根据 max_stream）
  ├── 计算 ctrl_ch（BW20/40/80/160C/160NC/320 查表 bw{40,80,160,320}_sel[]）
  └── ops->op_set_channel(winfo, band, configs)            ← CLOSED
```

### 5.2 设置 TX/RX Path

```
mt_serv_set_tx_path(serv_test)   → ops->op_set_tx_path()  ← CLOSED
mt_serv_set_rx_path(serv_test)   → ops->op_set_rx_path()  ← CLOSED
```

### 5.3 设置 TX Content / Preamble / Rate / BW

```
mt_serv_set_tx_content(serv_test)  → ops->op_set_tx_content()  ← CLOSED
mt_serv_set_preamble(serv_test)    → ops->op_set_preamble()    ← CLOSED
mt_serv_set_rate(serv_test)        → ops->op_set_rate()        ← CLOSED
mt_serv_set_system_bw(serv_test)   → ops->op_set_system_bw()   ← CLOSED
mt_serv_set_per_pkt_bw(serv_test)  → ops->op_set_per_pkt_bw()  ← CLOSED
```

### 5.4 设置频率偏移

```
mt_serv_set_freq_offset(serv_test, type, band_idx)         [L1231]
  ├── type=SERV_FREQ_C1 → ops->op_set_freq_offset()       ← CLOSED
  └── type=SERV_FREQ_C2 → ops->op_set_freq_offset_c2()    ← CLOSED
```

---

## 6. 调用链：功率控制

### 6.1 TX 功率操作

```
mt_serv_tx_power_operation(serv_test, item)                [L1263]
  ├── TXPWR_SET_PWR      → ops->op_set_tx_pwr()           ← CLOSED
  ├── TXPWR_GET_PWR      → ops->op_get_tx_pwr()           ← CLOSED
  ├── TXPWR_SET_CH_PWR_OFFSET → ops->op_set_ch_pwr_offset() ← CLOSED
  └── TXPWR_SET_CVT_PWR_OFFSET → ops->op_set_cvt_pwr_offset() ← CLOSED
```

### 6.2 单音/连续 TX

```
mt_serv_dbdc_tx_tone(serv_test)           → ops->op_dbdc_tx_tone()           ← CLOSED
mt_serv_dbdc_tx_tone_pwr(serv_test)       → ops->op_dbdc_tx_tone_pwr()       ← CLOSED
mt_serv_dbdc_continuous_tx(serv_test)     → ops->op_dbdc_continuous_tx()     ← CLOSED
mt_serv_continuous_tx(serv_test)          → mt_serv_dbdc_continuous_tx()     [L2836]
mt_serv_continuous_tx_stop(serv_test)     → mt_serv_dbdc_continuous_tx()     [L2874]
mt_serv_tx_carr(serv_test)                → mt_serv_dbdc_tx_tone() + ...     [L4208]
mt_serv_tx_carr_stop(serv_test)           → mt_serv_dbdc_tx_tone() + ...     [L4252]
```

---

## 7. 调用链：校准与 DPD

### 7.1 DNLK 校准

```
mt_serv_dnlk_clean(serv_test)  → ops->op_set_test_mode_dnlk_clean()  ← CLOSED
mt_serv_dnlk_2g(serv_test)     → net_ad_set_test_mode_dnlk()          ← CLOSED
mt_serv_dnlk_5g(serv_test)     → net_ad_set_test_mode_dnlk()          ← CLOSED
```

### 7.2 自动响应

```
mt_serv_rxgaink(serv_test)     → ops->op_set_test_mode_rxgaink()     ← CLOSED
```

### 7.3 DPD PreK（净功率失真预校准）

```
mt_serv_dpd_prek(serv_test)                                     [L1209]
  ├── ops->op_dpd_prek(winfo, PREK_DPD_5G_PROC)                 ← CLOSED
  └── ops->op_dpd_prek(winfo, PREK_DPD_2G_PROC)                 ← CLOSED

mt_serv_dpd_prek_clean(serv_test)  → net_ad_dpd_prek(DPD_CLEAN)  ← CLOSED
mt_serv_dpd_prek_dump_2g/5g/6g    → net_ad_dpd_prek()            ← CLOSED
mt_serv_dpd_prek_2g/5g/6g          → net_ad_dpd_prek()            ← CLOSED
```

### 7.4 Group PreK

```
mt_serv_group_prek_clean/dump/5g/6g/ → net_ad_group_prek()       ← CLOSED
mt_serv_group_prek()                 → net_ad_group_prek()       ← CLOSED
```

### 7.5 校准存储

```
mt_serv_store_cali(serv_test, storage, data)                    [L4175]
  ├── TEST_CALI_SRC_EFUSE → net_ad_w_cali_2_efuse()             ← CLOSED
  ├── TEST_CALI_SRC_FILE  → net_ad_w_cali_2_bin()               ← CLOSED
  └── TEST_CALI_SRC_ROM   → net_ad_w_cali_2_i2c_eeprom()        ← CLOSED
```

---

## 8. 调用链：寄存器/EFUSE 操作

```
mt_serv_reg_eprm_operation(serv_test, item)                    [L2361]
  ├── REG_MAC_READ       → net_ad_read_mac_bbp_reg()           ← CLOSED
  ├── REG_MAC_WRITE      → net_ad_write_mac_bbp_reg() 或       ← CLOSED
  │                        ops->op_write_mac_bbp_reg()
  ├── REG_MAC_READ_BULK  → net_ad_read_bulk_mac_bbp_reg() 或   ← CLOSED
  │                        ops->op_read_bulk_mac_bbp_reg()
  ├── REG_RF_READ_BULK   → net_ad_read_bulk_rf_reg() 或        ← CLOSED
  │                        ops->op_read_bulk_rf_reg()
  ├── REG_RF_WRITE_BULK  → net_ad_write_bulk_rf_reg() 或       ← CLOSED
  │                        ops->op_write_bulk_rf_reg()
  ├── REG_CA53_READ      → net_ad_read_ca53_reg()              ← CLOSED
  ├── REG_CA53_WRITE     → net_ad_write_ca53_reg()             ← CLOSED
  ├── EEPROM_READ        → net_ad_read_write_eeprom(TRUE)      ← CLOSED
  ├── EEPROM_WRITE       → net_ad_read_write_eeprom(FALSE)     ← CLOSED
  ├── EEPROM_READ_BULK   → net_ad_read_write_bulk_eeprom(TRUE) ← CLOSED
  ├── EEPROM_WRITE_BULK  → net_ad_read_write_bulk_eeprom(FALSE)← CLOSED
  └── EEPROM_GET_FREE_EFUSE_BLOCK → net_ad_get_free_efuse_block()←CLOSED
```

---

## 9. 调用链：TXBF（条件编译）

> 所有 `#ifdef TXBF_SUPPORT` 块内函数。`operation.h:877-949` 声明了 22 个 `mt_op_*` 变体。

### 9.1 IBF 阶段校准（service_test.c TXBF 块）

```
mt_serv_set_ibf_phase_cal_e2p_update(serv_test, group, sx2, type)  [L3069]
  └── ops->op_set_ibf_phase_cal_e2p_update()                     ← CLOSED

mt_serv_set_ibf_phase_comp(serv_test, bw, jp_band, ...)          [L3144]
  └── net_ad_set_ibf_phase_comp()                                ← CLOSED

mt_serv_set_ibf_inst_cal_init(serv_test)                          [L3989]
  └── ops->op_set_ibf_phase_cal_init()                           ← CLOSED

mt_serv_set_ibf_inst_cal(serv_test, group, ...)                   [L4003]
  └── mt_ad_set_ibf_inst_cal()                                   ← CLOSED
```

### 9.2 PFMU Tag 操作

```
mt_serv_set_txbf_profile_tag_read(serv_test, pf_idx, bfer)       [L3164]
  └── net_ad_set_txbf_profile_tag_read()                          ← CLOSED

mt_serv_set_txbf_profile_tag_write(serv_test, prf_idx)            [L3174]
  └── ops->op_set_wite_txbf_pfmu_tag()                           ← CLOSED

mt_serv_set_txbf_profile_tag_invalid(serv_test, fg_invalid)       [L3189]
  └── ops->op_set_txbf_pfmu_tag_invalid()                        ← CLOSED

mt_serv_set_txbf_pfmu_tag_bf_type/dbw/sumu/mem/matrix/snr/...    [L3220-3454]
  └── ops->op_set_txbf_pfmu_tag_*()                              ← CLOSED
```

### 9.3 IBF 配置文件更新

```
mt_serv_set_ibf_profile_update(serv_test, pfmu_idx, nc)          [L3632]
  ├── mt_serv_set_txbf_profile_tag_idx(pfmu_idx)
  ├── mt_serv_set_txbf_pfmu_tag_bf_type(0) // iBF
  ├── mt_serv_set_txbf_pfmu_tag_dbw/sumu/mem/matrix/snr/smart_ant/...
  ├── mt_serv_set_txbf_pfmu_tag_mcs_thrd(buf)
  ├── mt_serv_set_txbf_pfmu_tag_time_out(255)
  ├── mt_serv_set_txbf_pfmu_tag_desired_bw/nr/nc
  ├── mt_serv_set_txbf_profile_tag_invalid(TRUE)
  ├── mt_serv_set_txbf_profile_tag_write(pfmu_idx)
  └── mt_serv_set_sta_rec_bf_update(serv_test, cmd_str)          [L3471]
        → net_ad_set_sta_rec_bf_update()                         ← CLOSED
```

### 9.4 EBF 配置文件更新

```
mt_serv_set_ebf_profile_update(serv_test, pfmu_idx, nc)          [L3820]
  └── 同上模式，但 bf_type=1 (eBF) + 使用 ebf_mem_alloc
```

### 9.5 信道配置文件写入

```
mt_serv_set_txbf_chan_profile_update(serv_test, arg[16])         [L4019]
  ├── 从 arg[] 解析 phi1..phi51 相位角
  ├── 根据 tx_ant 计算 phi11..phi41 补偿角
  ├── mt_serv_set_txbf_profile_tag_read(pfmu_idx)
  ├── mt_serv_set_txbf_profile_tag_invalid(TRUE)
  ├── mt_serv_set_txbf_profile_tag_write(pfmu_idx)
  └── mt_serv_set_txbf_pfmu_data_write(serv_test, buf)           [L3457]
        → ops->op_set_txbf_pfmu_data_write()                     ← CLOSED
```

### 9.6 TX 数据包带 IBF

```
mt_serv_set_tx_pkt_with_ibf(serv_test, wlan_idx, tx_cnt, bf, ...) [L3492]
  ├── [BF] mt_serv_stop_rx + read_profile + invalid + write_profile
  │     + set ibf/ebf flags + mt_serv_stop_tx + mt_serv_start_tx
  └── [非 BF] mt_serv_stop_rx + set ibf/ebf flags + mt_serv_start_tx
```

---

## 10. 条件编译全分支清单

### 10.1 service_test.c

| 行号 | 条件 | 内容 | 影响函数数 |
|------|------|------|-----------|
| L157–L496 | `#ifdef TXBF_SUPPORT` ... `#endif` | 声明 21 个 `mt_serv_set_txbf_*` / `mt_serv_set_ibf_*` | 21 个函数声明 |
| L157–L185 (声明部) | `#ifdef TXBF_SUPPORT` ... `#endif` | TXBF 函数声明块 | 15 个声明 |
| L3068–L4173 | `#ifdef TXBF_SUPPORT` ... `#endif /* TXBF_SUPPORT*/` | TXBF 函数实现块：约 1105 行 | ~30 个函数实现 |
| L4173 | `#endif /* TXBF_SUPPORT*/` | 结束标记 | — |

### 10.2 test_engine.c

| 行号 | 条件 | 内容 | 影响 |
|------|------|------|------|
| L2880–L2883 | `#if defined(CONFIG_AP_SUPPORT) && defined(CFG_SUPPORT_FALCON_MURU)` | `mt_engine_stop()` 中 `ops->op_set_tam_arb(winfos, 0x1)` | 1 行 |
| L3072–L3078 | `#ifdef TXBF_SUPPORT` ... `#endif` | `mt_engine_start_tx()` 中 `net_ad_set_bss_info()` | 4 行 |
| L3326–L3328 | `#ifdef ATE_TXTHREAD` ... `#endif` | `mt_engine_stop_tx()` 中 `net_ad_thread_stop_tx()` | 2 行 |
| L3410–L3416 | `#ifdef TXBF_SUPPORT` ... `#endif` | `mt_engine_start_rx()` 中 `net_ad_set_bss_info()` | 4 行 |

### 10.3 条件编译交叉表

```
service_test.c:           ┌── TXBF_SUPPORT: L157–185 (声明), L3068–4173 (实现)
                          └── 非 TXBF: 剩余 ~3200 行 (基础 ATE 功能)

test_engine.c:            ┌── TXBF_SUPPORT: L3072–3078, L3410–3416
                          ├── ATE_TXTHREAD: L3326–3328
                          ├── CONFIG_AP_SUPPORT+CFG_SUPPORT_FALCON_MURU: L2880–2883
                          └── 无条件: 剩余 ~3500 行
```

---

## 11. 有源码分析

### 11.1 边界线

有源码位于 **operation.h → test_mac.h / net_adaption.h**。

```
                  开源侧（服务/引擎层）                      闭源侧（HAL 硬件层）
     ┌─────────────────────────────────┐    ┌──────────────────────────────┐
     │ service_test.c                  │    │ test_mac.h + 实现 (.c)       │
     │ test_engine.c                   │◄──►│ - test_operation 结构体定义   │
     │                                 │    │ - mt_op_*() 函数实现          │
     │ 对 mt_op_* 只有"调用"动作        │    │ - MAC/BBP 寄存器直接访问      │
     │ 对 net_ad_* 只有"调用"动作       │◄──►│ net_adaption.h + 实现 (.c)   │
     │                                 │    │ - net_ad_*() 函数实现         │
     │ sys_adaption.h（部分开源）        │◄──►│ - FW 命令发送 (CMDQ)          │
     └─────────────────────────────────┘    │ - skb/wtbl 管理              │
                                            └──────────────────────────────┘
```

### 11.2 有源码穿越次数统计

| 穿越方式 | 数量 | 示例 |
|---------|------|------|
| `ops->op_xxx()` 函数指针调用 | ~110 种函数 | `ops->op_start_tx()`, `ops->op_set_channel()` |
| `net_ad_xxx()` 直接调用 | ~30 种函数 | `net_ad_get_chip_info()`, `net_ad_cfg_wtbl()` |
| `sys_ad_xxx()` 系统适配 | ~10 种函数 | `sys_ad_alloc_mem()`, `sys_ad_move_mem()` |
| `mt_ad_xxx()` MediaTek 适配 | ~3 种 | `mt_ad_set_ibf_inst_cal()`, `mt_ad_set_txbf_tx_apply()` |
| 每次 TX 启动的穿越次数 | 每次约 25–30 次 | 详见下表 |

### 11.3 一次完整 TX 启动的 HAL 穿越序列

```
mt_engine_start(L2561):
  [1] net_ad_get_chip_info()
  [2] ops->op_set_fw_mode()
  [3] ops->op_backup_and_set_cr()
  [4] ops->op_set_tr_mac()
  [5] ops->op_set_rx_filter()
  [6] net_ad_init_thread()
  [7] net_ad_exit_normal()
  [8] net_ad_init_wdev()
  [9] net_ad_init_txpwr()

mt_engine_subscribe_tx(L2257):
  [10] net_ad_alloc_wtbl()
  [11] net_ad_fill_phy_info()
  [12] net_ad_handle_mcs32()
  [13] net_ad_apply_wtbl()
  [14] net_ad_compose_pkt()
  [15] net_ad_alloc_pkt()
  [16] ops->op_set_ampdu_ba_limit()
  [17] ops->op_set_sta_pause_cr()
  [18] ops->op_set_frtbl_info()

mt_engine_start_tx(L3024):
  [19] net_ad_set_device_info()
  [20] ops->op_set_tr_mac()
  [21] net_ad_cfg_queue()
  [22] ops->op_set_ifs_cr()
  [23] ops->op_set_slot_time()
  [24] net_ad_get_wmm_idx()
  [25] net_ad_set_wmm_param_by_qid()
  [26] net_ad_cfg_wtbl()
  [27] net_ad_enq_pkt()
  [28] net_ad_post_tx()
  [29] ops->op_set_tr_mac()

  总计约 29 次有源码函数调用（MU/TB/TXBF 环境下更多）
```

---

## 12. 汇总表

### 12.1 service_test.c 函数汇总

| 函数名 | 行号 | 角色 | 调用目标 | 条件编译 |
|--------|------|------|---------|---------|
| `mt_serv_init_op()` | L33 | 注册全部 ops 回调 | — | — |
| `mt_serv_init_config()` | L193 | 每频段初始化 | `sys_ad_*` | — |
| `mt_serv_release_config()` | L479 | 释放配置 | `sys_ad_free_mem` | — |
| `mt_serv_init_test()` | L500 | 服务初始化 | → `init_op` / `init_config` | — |
| `mt_serv_exit_test()` | L565 | 服务退出 | → `release_config` | — |
| `mt_serv_start()` | L587 | 进入测试模式 | → `op_set_test_mode_start` | — |
| `mt_serv_stop()` | L609 | 退出测试模式 | → `op_set_test_mode_abort` | — |
| `mt_serv_set_channel()` | L626 | 设置信道 | → `op_set_channel` | — |
| `mt_serv_set_tx_content()` | L837 | 设置 TX 内容 | → `op_set_tx_content` | — |
| `mt_serv_set_tx_path()` | L857 | 设置 TX 路径 | → `op_set_tx_path` | — |
| `mt_serv_set_rx_path()` | L877 | 设置 RX 路径 | → `op_set_rx_path` | — |
| `mt_serv_start_tx()` | L907 | 启动 TX | → `op_start_tx` + `net_ad_set` | — |
| `mt_serv_stop_tx()` | L954 | 停止 TX | → `op_stop_tx` | — |
| `mt_serv_start_rx()` | L972 | 启动 RX | → `op_start_rx` + `op_reset_txrx_counter` | — |
| `mt_serv_stop_rx()` | L1002 | 停止 RX | → `op_stop_rx` | — |
| `mt_serv_group_prek_*()` | L1020-1095 | Group PreK | → `net_ad_group_prek` | — |
| `mt_serv_dpd_prek_*()` | L1097-1229 | DPD PreK | → `net_ad_dpd_prek` / `op_dpd_prek` | — |
| `mt_serv_set_freq_offset()` | L1231 | 频率偏移 | → `op_set_freq_offset` | — |
| `mt_serv_tx_power_operation()` | L1263 | TX 功率 | → `op_set_tx_pwr` / `get_tx_pwr` / ... | — |
| `mt_serv_get_freq_offset()` | L1350 | 读频率偏移 | → `op_get_freq_offset` | — |
| `mt_serv_get_cfg_on_off()` | L1383 | 读配置状态 | → `op_get_cfg_on_off` | — |
| `mt_serv_get_tx_tone_pwr()` | L1407 | 读单音功率 | → `op_get_tx_tone_pwr` | — |
| `mt_serv_set_cal_bypass()` | L1457 | 校准旁路 | → `op_set_cal_bypass` | — |
| `mt_serv_set_dpd()` | L1478 | DPD 开/关 | → `op_set_dpd` | — |
| `mt_serv_set_tssi()` | L1499 | TSSI 开/关 | → `op_set_tssi` | — |
| `mt_serv_get_chip_capability()` | L1520 | 芯片能力 | → `net_ad_get_chip_capability` | — |
| `mt_serv_set_rdd_on_off()` | L1558 | RDD 开/关 | → `op_set_tr_mac` + `op_set_rdd_test` | — |
| `mt_serv_set_off_ch_scan()` | L1594 | 离信道扫描 | → `op_set_off_ch_scan` | — |
| `mt_serv_set_icap_start()` | L1623 | ICAP 启动 | → `op_set_icap_start` | — |
| `mt_serv_get_icap_*()` | L1643-1705 | ICAP 状态/数据 | → `op_get_icap_*` | — |
| `mt_serv_get_recal_cnt()` | L1707 | 重校准次数 | → `op_get_recal_cnt` | — |
| `mt_serv_get_recal_content()` | L1725 | 重校准内容 | → `op_get_recal_content` | — |
| `mt_serv_get_rxv_cnt()` | L1741 | RXV 计数 | → `net_ad_get_rxv_cnt` / `op_get_rxv_cnt` | — |
| `mt_serv_get_rxv_content()` | L1772 | RXV 内容 | → `net_ad_get_rxv_content` / `op_get_rxv_content` | — |
| `mt_serv_get_rdd_cnt()` | L1797 | RDD 计数 | → `op_get_rdd_cnt` | — |
| `mt_serv_get_rdd_content()` | L1814 | RDD 内容 | → `op_get_rdd_content` | — |
| `mt_serv_reset_txrx_counter()` | L1830 | 复位计数器 | → `op_reset_txrx_counter` | — |
| `mt_serv_get_rx_stat_leg()` | L1905 | 遗式 RX 统计 | → `op_get_rx_stat_leg` | — |
| `mt_serv_get_rx_stat()` | L2018 | RX 统计分发 | → `op_get_rx_stat_band/path/user/comm` | — |
| `mt_serv_calibration_test_mode()` | L2113 | 校准模式 | → `op_calibration_test_mode` | — |
| `mt_serv_do_cal_item()` | L2129 | 校准项 | → `op_do_cal_item` | — |
| `mt_serv_set_band_mode()` | L2146 | 频段模式 | → `op_set_band_mode` | — |
| `mt_serv_log_on_off()` | L2179 | 日志开/关 | → `op_log_on_off` | — |
| `mt_serv_set_cfg_on_off()` | L2255 | 配置开/关 | → `op_set_cfg_on_off` | — |
| `mt_serv_reg_eprm_operation()` | L2361 | 寄存器/EEPROM | → `net_ad_*` / `ops->op_*` | — |
| `mt_serv_mps_operation()` | L2477 | MPS 操作 | → `op_mps_start` / `op_stop_tx` | — |
| `mt_serv_get_chipid()` | L2507 | 读 ChipID | → `op_get_chipid` | — |
| `mt_serv_mps_set_{nss,bw,count,...}()` | L2538-2686 | MPS 参数 | → `op_mps_set_*` | — |
| `mt_serv_set_tmr()` | L2688 | TMR 设置 | → `op_set_tmr` | — |
| `mt_serv_set_preamble()` | L2704 | 前导码 | → `op_set_preamble` | — |
| `mt_serv_set_rate()` | L2720 | 速率 | → `op_set_rate` | — |
| `mt_serv_set_system_bw()` | L2736 | 系统 BW | → `op_set_system_bw` | — |
| `mt_serv_dbdc_tx_*()` | L2776-2834 | DBDC TX | → `op_dbdc_*` | — |
| `mt_serv_continuous_tx()` | L2836 | 连续 TX | → `mt_serv_dbdc_continuous_tx` | — |
| `mt_serv_set_txpwr_drop()` | L3028 | 功率降落 | → `op_set_txpwr_power_drop` | — |
| `mt_serv_set_txpwr_percentage()` | L3048 | 功率百分比 | → `op_set_txpwr_power_percentage` | — |
| `mt_serv_{set_ibf,set_txbf}*()` | L3068-4171 | TXBF | → `op_*` / `net_ad_*` / `mt_ad_*` | `TXBF_SUPPORT` |
| `mt_serv_store_cali()` | L4175 | 校准存储 | → `net_ad_w_cali_2_*` | — |
| `mt_serv_check_txv()` | — | (声明未实现?) | — | — |
| `mt_serv_tx_carr()` | L4208 | 载波 TX | → `mt_serv_dbdc_tx_tone` | — |
| `mt_serv_get_chip_info()` | L4286 | 芯片信息 | → `net_ad_get_chip_info` | — |
| `mt_serv_get_rx_sw_count()` | L4303 | RX SW 计数 | → `op_get_rx_sw_count` | — |
| `mt_serv_get_serv_test_by_band()` | L4324 | 按频段取服务 | → `net_ad_multi_inf_get_pAd_by_Band` | — |
| `mt_serv_main()` | L4348 | **主分发器** | → 7 个 SERV_TEST_ITEM 分支 | — |

### 12.2 test_engine.c 函数汇总

| 函数名 | 行号 | 角色 | 调用目标 | 条件编译 |
|--------|------|------|---------|---------|
| `mt_engine_init_mps()` | L316 | MPS 初始化 | `sys_ad_*` | — |
| `mt_engine_release_mps()` | L337 | MPS 释放 | `sys_ad_*` | — |
| `mt_engine_get_sigext_time_by_phymode()` | L357 | 信号扩展时间 | 内部查表 | — |
| `mt_engine_get_slot_time_by_phymode()` | L390 | 时隙时间 | 内部查表 | — |
| `mt_engine_trans_gi()` | L423 | GI 转换 | 内部查表 | — |
| `mt_engine_trans_ltf()` | L458 | LTF 转换 | 内部查表 | — |
| `mt_engine_get_cw()` | L495 | CW 计算 | 内部查表 | — |
| `mt_engine_calc_duty_cycle()` | L510 | 占空比计算 | → `mt_engine_calc_ipg_param_by_ipg` | — |
| `mt_engine_map_subcarriers()` | L577 | 子载波映射 | 内部查 `test_ru_const[]` | — |
| `mt_engine_map_subcarriers_short()` | L600 | 短子载波映射 | 内部查 `test_ru_const[]` | — |
| `mt_engine_calc_bytes_by_time()` | L619 | 按时间算字节 | 内部查表 `test_he_t_*` | — |
| `mt_engine_calc_txlen()` | L654 | **TX 长度计算** | CCK/OFDM/HT/VHT/HE/EHT 查表 | — |
| `mt_engine_calc_hlen()` | L989 | 包头长度 | 内部 | — |
| `mt_engine_calc_ampdu()` | L1040 | AMPDU 聚合 | 内部 | — |
| `mt_engine_prepare_burst()` | L1071 | 突发准备 | → `mt_engine_calc_ampdu` | — |
| `mt_engine_prepare_tx()` | L1112 | **TX 准备** | → `calc_txlen` → `calc_hlen` → `prepare_burst` → `net_ad_cfg_wtbl` | — |
| `mt_engine_apply_ipg_param()` | L1179 | IPG 参数应用 | → `op_set_ifs_cr` / `op_set_slot_time` / `net_ad_*` | — |
| `mt_engine_stack_{full,empty}()` | L1241 | 堆栈状态 | 内部 | — |
| `mt_engine_stack_lookup()` | L1263 | 堆栈查找 | 内部 | — |
| `mt_engine_stack_push()` | L1284 | 堆栈压入 | `sys_ad_move_mem` | — |
| `mt_engine_stack_pop()` | L1323 | 堆栈弹出 | → `net_ad_free_pkt` / `net_ad_free_wtbl` | — |
| `mt_engine_store_tx_info()` | L1366 | **TX 信息存储** | → `net_ad_fill_phy_info` / `apply_wtbl` / `compose_pkt` / `alloc_pkt` | — |
| `mt_engine_convert_bw()` | L1491 | BW 转换表 | 内部 | — |
| `mt_engine_get_gi_ltf()` | L1518 | GI/LTF 查表 | 内部 `GiLtfTable[]` | — |
| `mt_engine_decode_gi()` | L1581 | GI 解码 | 内部 | — |
| `mt_engine_decode_ltf()` | L1618 | LTF 解码 | 内部 | — |
| `mt_engine_get_sub_band()` | L1656 | 子带索引 | 内部 | — |
| `mt_engine_add_allocation()` | L1680 | RU 分配 | 内部 | — |
| `mt_engine_fill_empty_allocation()` | L1740 | 空 RU 填充 | 内部 | — |
| `mt_engine_calc_symbol_by_bytes()` | L1760 | **符号计算** | → `mt_engine_map_subcarriers` | — |
| `mt_engine_calc_afactor()` | L1828 | A因子计算 | 内部 | — |
| `mt_engine_calc_l_ldpc()` | L1867 | LDPC 参数 | 内部 | — |
| `mt_engine_calc_extr_sym()` | L1891 | 额外符号 | → `mt_engine_calc_l_ldpc` | — |
| `mt_engine_calc_pe_disamb()` | L1921 | PE 消歧 | 内部 | — |
| `mt_engine_recalc_phy_info()` | L1991 | PHY 重算 | → `calc_l_ldpc` + `calc_pe_disamb` | — |
| `mt_engine_calc_phy()` | L2046 | **PHY 计算入口** | → `calc_symbol` → `calc_afactor` → `calc_pe_disamb` → `calc_extr_sym` → `recalc_phy` | — |
| `mt_engine_search_dom_ru()` | L2076 | 主导 RU 搜索 | 内部 | — |
| `mt_engine_apply_spe_antid()` | L2109 | SPE 天线 ID | → `net_ad_*` + `op_set_mutb_spe` | — |
| `mt_engine_search_stack()` | L2146 | 堆栈搜索 | → `net_ad_match_wtbl` | — |
| `mt_engine_unsubscribe_tx()` | L2180 | 取消 TX 订阅 | → `mt_engine_stack_pop` | — |
| `mt_engine_txmode2fixrate()` | L2193 | 模式→固定速率 | 内部 | — |
| `mt_engine_subscribe_tx()` | L2257 | **TX 订阅入口** | 复杂编排（见 §3.3.1） | — |
| `mt_engine_start()` | L2561 | **引擎启动** | 10 步初始化（见 §2.3） | — |
| `mt_engine_stop()` | L2728 | **引擎停止** | 10 步恢复 | `CONFIG_AP_SUPPORT && CFG_SUPPORT_FALCON_MURU` |
| `mt_engine_calc_ipg_param_by_ipg()` | L2918 | IPG 参数计算 | 内部 | — |
| `mt_engine_set_auto_resp()` | L3014 | 自动响应 | → `net_ad_set_auto_resp` | — |
| `mt_engine_start_tx()` | L3024 | **TX 启动** | 复杂编排（见 §3.3.2） | `TXBF_SUPPORT` |
| `mt_engine_stop_tx()` | L3282 | **TX 停止** | 复杂编排（见 §3.3.3） | `ATE_TXTHREAD` |
| `mt_engine_start_rx()` | L3384 | **RX 启动** | 复杂编排（见 §4.3） | `TXBF_SUPPORT` |
| `mt_engine_stop_rx()` | L3527 | **RX 停止** | → `op_set_tr_mac` | — |

### 12.3 关键头文件

| 文件 | 行数 | 角色 | 闭源状态 |
|------|------|------|---------|
| `service_test.h` | 515 | service_test.c 函数声明 + macro + struct | 开源 |
| `test_engine.h` | 140 | test_engine.c 函数声明 + macro + struct | 开源 |
| `operation.h` | 970 | **~110 个 mt_op_* 声明** + enum + struct | **头文件开源，实现有源码** |
| `sys_adaption.h` | 377 | Linux OS 抽象层 + 类型定义 | 开源（声明）+ 部分实现有源码 |

### 12.4 闭源依赖断面

```
operation.h 包含:
  #include "test_mac.h"      → CLOSED (test_operation 结构体定义)
  #include "net_adaption.h"  → CLOSED (net_ad_* 函数声明)

mt_serv_init_op() 注册的 ops->op_* 回调 → CLOSED
  实现位于 glue/hal/ 下闭源 .c 文件
```

---

## 附录 A：文件元信息

| 文件 | 路径 | 行数 | 字节 | 开源/有源码 |
|------|------|------|------|----------|
| `service_test.c` | `wlan_service/service/service_test.c` | 4,394 | 106,784 | **开源** |
| `test_engine.c` | `wlan_service/service/test_engine.c` | 3,566 | 95,381 | **开源** |
| `service_test.h` | `wlan_service/service/include/service_test.h` | 515 | 18,141 | **开源** |
| `test_engine.h` | `wlan_service/service/include/test_engine.h` | 140 | 4,483 | **开源** |
| `operation.h` | `wlan_service/glue/hal/include/operation.h` | 970 | — | **开源(声明)** |
| `sys_adaption.h` | `wlan_service/glue/osal/include/sys_adaption.h` | 377 | — | **开源(声明)** |
| `test_mac.h` | `wlan_service/glue/hal/include/test_mac.h` | — | — | **有源码** |
| `net_adaption.h` | `wlan_service/glue/hal/include/net_adaption.h` | — | — | **有源码** |

## 附录 B：HAL 有源码函数接口速查

`operation.h` 声明了以下有源码函数族（约 110 个 mt_op_* + 30 个 net_ad_* + 10 个 sys_ad_*）：

| 族 | 数量 | 用途 | 前缀 |
|----|------|------|------|
| TR MAC | 3 | TX/RX MAC 使能/复位 | `mt_op_set_tr_mac`, `mt_op_set_clean_persta_txq`, `mt_op_backup_and_set_cr`, `mt_op_restore_cr` |
| TX | 8 | TX 启动/停止/路径/内容/流/策略 | `mt_op_start_tx`, `mt_op_stop_tx`, `mt_op_set_tx_path`, ... |
| RX | 5 | RX 启动/停止/路径/滤波器 | `mt_op_start_rx`, `mt_op_stop_rx`, `mt_op_set_rx_filter`, ... |
| 信道 | 5 | 信道/BW/频率 | `mt_op_set_channel`, `mt_op_set_system_bw`, `mt_op_set_per_pkt_bw`, ... |
| 功率 | 8 | TX 功率/单音/降落 | `mt_op_set_tx_pwr`, `mt_op_get_tx_pwr`, `mt_op_dbdc_tx_tone`, ... |
| 速率/MCS | 3 | 速率/前导码 | `mt_op_set_rate`, `mt_op_set_preamble`, `mt_op_set_frtbl_info` |
| 校准 | 5 | DPD/TSSI/校准旁路 | `mt_op_set_dpd`, `mt_op_set_tssi`, `mt_op_set_cal_bypass`, ... |
| RXV | 8 | RXV 调试/统计/内容 | `mt_op_get_rxv_dump_action`, `mt_op_get_rxv_dump_ring_attr`, ... |
| RX 统计 | 6 | 每频段/路径/用户统计 | `mt_op_get_rx_stat_band`, `mt_op_get_rx_stat_path`, ... |
| ICAP | 4 | ICAP 捕获 | `mt_op_set_icap_start`, `mt_op_get_icap_status`, ... |
| RDD | 4 | 雷达检测 | `mt_op_set_rdd_test`, `mt_op_get_rdd_cnt`, ... |
| 重校准 | 2 | 重校准计数/内容 | `mt_op_get_recal_cnt`, `mt_op_get_recal_content` |
| 寄存器 | 4 | MAC/BBP/RF 寄存器读写 | `mt_op_write_mac_bbp_reg`, `mt_op_read_bulk_mac_bbp_reg`, ... |
| MPS | 7 | MPS 设置 | `mt_op_mps_start`, `mt_op_mps_set_nss/bw/count/...` |
| MU/HE-TB | 9 | MU-MIMO/HE TB | `mt_op_set_muru_manual`, `mt_op_set_tam_arb`, `mt_op_set_ru_aid`, ... |
| TXBF | ~22 | iBF/eBF/相位校准 | `mt_op_set_ibf_phase_cal_*`, `mt_op_set_txbf_pfmu_tag_*`, ... |
| 芯片信息 | 4 | ChipID/Capability | `mt_op_get_chipid`, `mt_op_get_chip_info`, ... |
| 其他 | ~10 | 日志/固件模式/频段模式 | `mt_op_log_on_off`, `mt_op_set_fw_mode`, `mt_op_set_band_mode`, ... |
