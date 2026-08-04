# mt7992.c 区域4 完整追溯报告

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c`
**范围**: L10932-L13569（文件尾）
**分析日期**: 2026-07-12
**当前HEAD**: `ab83f212891e5c58f1907c8b45cd449fa30bc9cc` (tmp/v9.2-work)

---

## 目录（手动索引）

1. SCS 智能载波侦听（L10932-L11143）
2. WF 复位/Heartbeat（L11145-L11200）
3. 管理帧功率控制（L11202-L11257）
4. TXMAC 信息固定速率（L11259-L11469）
5. bus_info（L11471-L11489）
6. mt7992_chipCap_init（L11491-L11864）
7. mt7992_chipCap_post_init（L11866-L11872）
8. mt7992_txd_post_process（L11874-L11885）
9. mt7992_get_wf_path_comb（L11887-L11912）
10. mt7992_reset_rro_entry（L11914-L12011）
11. mt7992_extra_action（L12013-L12216）
12. mt7992_set_rro_timeout（L12218-L12234）
13. mt7992_set_rro_rss_map（L12236-L12248）
14. mt7992_set_spe_fr_table（L12250-L12290）
15. mt7992_mactbl_uwtbl_adjust（L12292-L12423）
16. VERIFICATION_MODE 调试 dump（L12425-L12583）
17. mt7992_trans_rxd_into_rxblk（L12595-L13073）
18. mt7992_testmode_get_chip_info（L13075-L13089）
19. mt7992_show_pwr_info — rz v9.2 新增（L13091-L13129）
20. mt7992_chip_op 全局变量（L13131）
21. mt7992_chipOp_init（L13133-L13346）— chip_ops 注册表
22. mt7992_archOp_init（L13348-L13509）— arch_ops 注册表
23. mt7992_chipOp_post_init（L13511-L13513）
24. mt7992_hif_ctrl_init（L13515-L13517）
25. mt7992_init — 主入口（L13519-L13556）
26. mt7992_init_default（L13558-L13567）

---

## 1. SCS 智能载波侦听 — L10932-L11143

### 条件编译
- **宏**: `#ifdef SMART_CARRIER_SENSE_SUPPORT`（L10932）
- **闭合**: `#endif`（L11143）

### 函数: `show_scs_info(RTMP_ADAPTER *pAd)`
- **类型**: `static VOID`，局部函数
- **调用点**: 注册到 `chip_op->show_scs_info`（L13298），通过 `show_scs_info` 被外部调用

### 调用链编号-SCS-001
- **入口**: `mt7992.c:13298` → `chip_op->show_scs_info = show_scs_info`
- **调用者代码摘要**: 在 `mt7992_chipOp_init` 中赋值给 chip_op
- **返回值处理**: 无返回值（VOID）
- **异常路径**: 如果 `rscsband[j].fgError` 为 TRUE（L10946），`continue` 跳过该 band
- **关键变量**:
  - `pAd->CommonCfg.rScsGloInfo.rscsband[j].u4Addr` — SCS 寄存器基址
  - `pAd->CommonCfg.rScsGloInfo.rscsband[j].fgError` — 错误标志
- **跨模块调用**:
  - `SyncMuruSramCheckAddr(pAd, base)` — 未实现在本文件
  - `muru_io_r_u8/pAd`、`muru_io_r_u16(pAd, addr)`、`muru_io_r_u32(pAd, addr)` — SRAM 读取函数

### 结构体 `SMART_CARRIER_SENSE_CTRL_GEN2_T`
- 通过 `OFFSET_OF` 宏访问成员
- 内部循环 `SCS_STA_NUM`（常量宏）次
- 遍历 2 个 band（j = 0, 1）

---

## 2. WF 复位/Heartbeat — L11145-L11200

### 条件编译
- **宏**: `#ifdef WF_RESET_SUPPORT`（L11145）
- **闭合**: `#endif`（L11200）

### 函数: `mt7992_wf_subsys_reset(RTMP_ADAPTER *pAd)` — L11146-L11149
- **调用点**: 注册到 `arch_ops->wf_subsys_reset`（L13455）
- **跨模块调用**:
  - `asic_ser_handler(pAd, SER_ACTION_HW_RESET, 0)` — warp 层 SER 处理函数

### 函数: `mt7992_heart_beat_check(RTMP_ADAPTER *pAd)` — L11151-L11198
- **调用点**: 注册到 `arch_ops->heart_beat_check`（L13456）

### 调用链编号-HB-001
- **入口**: `mt7992.c:11151` → `arch_ops->heart_beat_check`
- **关键宏**:
  - `HEART_BEAT_CHECK_PERIOD = 20`（L11153）
  - `WM_TIMEOUT_COUNT_CHECK = 1`（L11154）
  - `WM_HANG_COUNT_CHECK = 1`（L11155）
- **算法逻辑**:
  1. 检查 `PD_GET_WF_CMD_TIMEOUT_COUNT(pAd->physical_dev) > 0`（L11159）
  2. 读取 WFDMA RX Ring1 寄存器获取 cnt/cidx/didx（L11162-L11167）
  3. 计算 `queue_cnt = (didx > cidx) ? (didx - cidx - 1) : (didx - cidx + cnt - 1)`（L11168）
  4. 若 `cidx == 0 && didx == 0 && cnt == 0` 则 return（L11170-L11171）
  5. 记录 `FwCmdTimeoutRecord`（L11173-L11175）
  6. **触发复位条件**: `(cnt - 1) == queue_cnt` 且 timeout_count > `WM_HANG_COUNT_CHECK`（L11177）
  7. 检查历史记录中 cidx/didx 是否不变 → 确认 hang（L11178-L11184）
  8. 调用 `RTCMDUp(&pAd->physical_dev->wf_reset_thread)` 触发复位线程（L11194）
- **锁/原子操作**: 无显式锁
- **返回值检查**: 所有 `RTMP_IO_READ32` 返回值未检查

### heartbeat全链追溯补充（2026-07-15 从heartbeat文档引入）

**WF_RESET_SUPPORT编译状态**：默认关闭（`n`），`config_ap.mk:155-156` 设置 `CONFIG_WF_RESET_SUPPORT=n`，`config_chipset.mk` mt7992段未覆盖此选项。所有心跳检测和复位链路是**死代码**。

**复位触发链**（完整6层）：
```
mt7992_heart_beat_check → RTCMDUp(&wf_reset_thread)
  → wf_reset_ctrl_task (hw_ctrl_basic.c:424)
    → wf_reset_func (hw_ctrl.c:1128)
      → asic_wf_subsys_reset → arch_ops->wf_subsys_reset
        → mt7992_wf_subsys_reset → asic_ser_handler
          → hwifi_ser_handler → connac_if_ser_handler
            → mt7992_hw_reset
              → bus_write(WF_SUBSYS_RST, 0x1) → udelay(1000) → bus_write(WF_SUBSYS_RST, 0x0)
```

**硬件复位寄存器**：`WF_SUBSYS_RST = 0x1F8600`，写1→等待1ms→写0，完成子系统复位。**不复位 WDMA/QDMA**。

**调用者**（3处）：
1. physical_device_thread_data_handle()（周期性线程）
2. AndesStatusCheck()（MCU命令超时）
3. mt7992_ser.c:351（SER WDT中断，直接调用wf_reset_func）

**竞态条件**：第11187-11192行双重检查 `wf_reset_in_progress` 无内存屏障，SMP环境下可能存在可见性问题。

---

## 3. 管理帧功率控制 — L11202-L11257

### 条件编译
- **宏**: `#ifdef MGMT_TXPWR_CTRL`（L11202）
- **闭合**: `#endif`（L11257）

### 函数: `update_mgmt_tx_pwr(wifi_dev *wdev, MAC_TX_INFO *info, UINT32 *txd)` — L11203-L11256
- **类型**: `static VOID`
- **调用点**: 在 `mt7992_write_tmac_info_fixed_rate` 中调用（L11428）
- **逻辑流程**:
  1. 检查 `info->Type != FC_TYPE_MGMT` → 直接 return（L11207）
  2. 获取 `fixed_rate_idx = HAL_TX_DESC_GET_FIXED_RATE_IDX(txd)`（L11209）
  3. 根据 rate_idx 选择 `wdev->mgmt_txd_txpwr_offset_cck[]` 或 `mgmt_txd_txpwr_offset_ofdm[]` 数组中的偏移量
  4. 设置 `info->txpwr_offset`（L11213, L11216, L11222-11223, L11229-11230, L11237, L11240, L11250-11251）
- **边界检查**:
  - CCK SPE 分支: `fixed_rate_idx - FR_CCK_SPE0x18_2M + 1 < MODULATION_SYSTEM_CCK_NUM`（L11221）
  - CCKS SPE 分支: 同上（L11228）
  - OFDM SPE 分支: `fixed_rate_idx - FR_OFDM_SPE0x18_9M + 1 < MODULATION_SYSTEM_OFDM_NUM`（L11249）
- **default 分支**: 空（L11253-L11254）

---

## 4. TXMAC 信息固定速率 — L11259-L11469

### 函数: `mt7992_write_tmac_info_fixed_rate()` — L11259-L11469
- **类型**: `static VOID`
- **注册点**: `arch_ops->write_tmac_info_fixed_rate`（L13453）

### 调用链编号-TMAC-001
- **入口**: `mt7992.c:13453` → `arch_ops->write_tmac_info_fixed_rate = mt7992_write_tmac_info_fixed_rate`
- **参数**:
  - `pAd` — 驱动适配器
  - `wdev` — WiFi 设备
  - `tmac_info` — TXMAC 信息缓冲区
  - `info` — MAC TX 信息
  - `transmit` — HT 传输设置

### DW0 设置（L11280-L11297）
- `HAL_TX_DESC_SET_TX_BYTE_COUNT` — 设置 TX 字节计数
- `HAL_TX_DESC_SET_PKT_FT` — 包类型：offload 走 `BMAC_FT_MCU_FW`，否则 `BMAC_FT_HIF_CTD`
- `HAL_TX_DESC_SET_Q_IDX` — 队列索引：q_idx < 4 时用 wmm_set*4+q_idx，否则直接设 q_idx
- `HAL_TX_DESC_SET_TGID` — 当 q_idx >= 4 时设置 TGID

### DW1 设置（L11299-L11368）
- 关键字段：MLD_ID、HEADER_LENGTH、HF、HEADER_PADDING、TID_MGMT_TYPE、OM、SubType/Type、BM、BIP、DU、HE、REMAINING_TX_TIME

### 条件分支详细（L11322-L11330）
- `info->Type == FC_TYPE_MGMT`:
  - `cap->TmrEnable && info->IsTmr` → `BMAC_MGMT_TM`
  - `info->addba` → `BMAC_MGMT_ADD_BA`
- `info->Type == FC_TYPE_DATA` → 设置 TID

### OM 设置（L11333-L11340）
- repeater 用 `tr_entry->OmacIdx`
- 非 mcast 单播用 `mac_entry->wdev->OmacIdx`
- 否则用 `info->OmacIdx`

### 固定速率设置（L11382-L11425）
- `info->IsAutoRate` 不为 TRUE 时设置 FR（固定速率）
- 多条件嵌套：
  1. `pAd->CommonCfg.bSeOff != TRUE` → 从 FR_TABLE 取 rate_idx（L11388-L11392）
  2. Beacon + HE_MCS0 → `FR_HE_MCS0`（L11393-L11395）
  3. 否则 → `bssinfo->FixedRateIdx`（L11397）
  4. `#ifdef RT_CFG80211_SUPPORT`: cfg80211 bcn_rate 覆盖（L11399-L11405）
  5. `#ifdef CONFIG_RA_PHY_RATE_SUPPORT`: EAP beacon rate 覆盖（L11406-L11413）
  6. `#if defined(CONFIG_6G_SUPPORT) && defined(MT7992_SKU_BE3600SDB)`: 6G AFC 分支（L11415-L11424）

### 调用 `update_mgmt_tx_pwr`（L11427-L11429）
- 受 `#ifdef MGMT_TXPWR_CTRL` 保护

### 剩余 TX 设置（L11433-L11468）
- `info->Ack` → `MT_TX_LONG_RETRY`
- 否则 → `HAL_TX_DESC_SET_NA` + `MT_TX_RETRY_UNLIMIT`
- PF/PM/NSeq/txs2m/txs2h/PID 等条件设置
- `#ifdef EAP_STATS_SUPPORT`: VTA 位
- MSDU_COUNT = 1

---

## 5. bus_info — L11471-L11489

### 结构体: `struct bus_info mt7992_bus_info`
- **作用域**: 全局，文件级
- **条件编译**: `#ifdef RTMP_MAC_PCI` — PCIe 模式
- **成员**:
  - `bus2chip = mt7992_mac_cr_range`
  - `max_static_map_addr = 0x001c0000`
  - 各种 remap 地址/掩码/偏移
  - `io_remap_is_l1_remap = pci_io_remap_is_l1_remap`
- **引用点**: 在 `mt7992_chipCap_init` 中赋值 `chip_cap->bus_info = &mt7992_bus_info`（L11844）

---

## 6. mt7992_chipCap_init — L11491-L11864

### 函数签名
```c
static VOID mt7992_chipCap_init(
    struct physical_device *ph_dev, RTMP_CHIP_CAP *chip_cap)
```

### 注册点
- 由 `mt7992_init_default` 调用（L13563），在 probe 早期执行

### A. TXWI/RXWI 大小（L11494-L11497）
- `TXWISize = LMAC_TXD_MAX_SIZE`
- `RXWISize = 28`
- `tx_hw_hdr_len = TXWISize`
- `rx_hw_hdr_len = 0x60`

### B. 环大小（L11498）
- `tx_ring_size = 1024`

### C. Token 信息（L11499-L11505）
- `feature = TOKEN_TX`
- `token_tx_cnt = 8192`
- `band0_token_cnt = 2048`
- `low_water_mark = 5`
- `hw_tx_token_cnt = 7168`
- `token_rx_cnt = 7168`
- `multi_token_ques_per_band = FALSE`

### D. asic_caps（L11507-L11549）
**HW_TX_BYPASS_WA 分支**（L11507-L11510）:
```
fASIC_CAP_PMF_ENC | fASIC_CAP_MCS_LUT | fASIC_CAP_CT | fASIC_CAP_HW_DAMSDU | fASIC_CAP_WMM_PKTDETECT_OFFLOAD
```

**非 HW_TX_BYPASS_WA 分支**（L11511-L11516）:
```
上述 + fASIC_CAP_MCU_OFFLOAD
```

**条件追加**（L11518-L11537）:
- `#ifdef HDR_TRANS_TX_SUPPORT` → `fASIC_CAP_TX_HDR_TRANS`
- `#ifdef HDR_TRANS_RX_SUPPORT` → `fASIC_CAP_RX_HDR_TRANS`
- `#ifdef CONFIG_CSO_SUPPORT` → `fASIC_CAP_CSO`
- `#ifdef RX_SCATTER` → `fASIC_CAP_RX_DMA_SCATTER`
- `#ifdef DOT11_HE_AX && WIFI_TWT_SUPPORT` → `fASIC_CAP_TWT`
- `#ifdef HW_TX_AMSDU_SUPPORT` → `fASIC_CAP_HW_TX_AMSDU`

### DMA中断源补充（2026-07-15 从芯片配置文档引入）

**HOST_DMA0 中断位**：
| 中断源 | 描述 |
|---|---|
| tx_coherent | TX 一致性错误 |
| rx_coherent | RX 一致性错误 |
| tx_done | TX 完成 (HW_TX_BYPASS_WA: bits 0-4,16-17; 正常: bits 16-20) |
| rx_data_done | RX 数据完成 (bits 4-5) |
| rx_event_done | RX 事件完成 (HW_TX_BYPASS_WA: bits 0,6-7; 正常: bits 0-3) |
| subsys_int | 子系统中断 |
| mcu2host_sw | MCU 到主机软件中断 |

**所有权控制**：
- `HOST_SET_FW_OWN_MASK`: CONN_HOST_CSR_TOP_WF_BAND0_LPCTL 的 FW_OWN_HS_PULSE
- `HOST_CLR_FW_OWN_MASK`: 对应的 CLEAR 脉冲
- `HOST_FW_OWN_SYNC_MASK`: 所有权状态同步

**总是追加**（L11538-L11549）:
- `fASIC_CAP_DBDC`
- `fASIC_CAP_SEPARATE_DBDC`
- `#ifdef WHNAT_SUPPORT` → `fASIC_CAP_WHNAT`
- `fASIC_CAP_DLY_INT_PER_RING`
- `fASIC_CAP_TWO_PCIE`
- `fASIC_CAP_TXCMD`
- `fASIC_CAP_FW_RESTART_POLLING_MODE`
- `fASIC_CAP_ADV_SECURITY`
- `fASIC_CAP_HW_ADMISSION_CTRL`

### E. mac_caps（L11551-L11557）
- `#ifdef DOT11_HE_AX` → `fMAC_CAP_BA_256`
- `#ifdef DOT11_EHT_BE` → `fMAC_CAP_BA_1024`

### F. phy_caps（L11559-L11574）
**基值**（L11559-L11564）:
```
fPHY_CAP_24G | fPHY_CAP_5G | fPHY_CAP_6G |
fPHY_CAP_HT | fPHY_CAP_VHT | fPHY_CAP_HE |
fPHY_CAP_TXBF | fPHY_CAP_LDPC |
fPHY_CAP_BW40 | fPHY_CAP_BW80 | fPHY_CAP_BW160C | fPHY_CAP_BW160NC |
fPHY_CAP_BW20_242TONE | fPHY_CAP_HE_SR |
fPHY_CAP_HE_PPE_EXIST | fPHY_CAP_DUALPHY | fPHY_CAP_BW160C_STD
```

**追加 MU-MIMO/OFDMA**（L11566-L11567）:
```
fPHY_CAP_DL_MUMIMO | fPHY_CAP_UL_MUMIMO |
fPHY_CAP_HE_DL_MUOFDMA | fPHY_CAP_HE_UL_MUOFDMA
```

**追加 ER_SU**（L11569）: `fPHY_CAP_HE_ER_SU`

**`#ifdef DOT11_EHT_BE`**（L11571-L11574）: `fPHY_CAP_EHT | fPHY_CAP_BW320`

### G. 版本/类型标识（L11576-L11581）
- `hw_ops_ver = HWCTRL_OP_TYPE_V2`
- `hw_protect_update_ver = HWCTRL_PROT_UPDATE_METHOD_V2`
- `hif_type = HIF_MT`
- `mac_type = MAC_MT`
- `MCUType = ANDES | CR4`
- `rf_type = RF_MT`

### H. 硬件容量限制（L11582-L11597）
- `MaxNumOfRfId = 127`
- `MaxNumOfBbpId = 200`
- `ProbeRspTimes = 2`
- `FlgIsHwWapiSup = TRUE`
- `FlgIsHwAntennaDiversitySup = FALSE`
- `#ifdef TXBF_SUPPORT`:
  - `FlgHwTxBfCap = TXBF_HW_CAP | TXBF_HW_2BF`
  - `pfmu_num_max = 84`
- `SnrFormula = SNR_FORMULA4`
- `#ifdef RTMP_EFUSE_SUPPORT`: eFuse 映射范围

### I. EEPROM/校准（L11598-L11603）
- `efuse_content_start = 0x0`; `efuse_content_end = 0xdff`
- `EEPROM_DEFAULT_BIN = mt7992_get_default_bin_image(ph_dev)`
- `EEPROM_DEFAULT_BIN_SIZE = sizeof(MT7992_E2PImage_iPAiLNA)`
- `EFUSE_BUFFER_CONTENT_SIZE = sizeof(MT7992_E2PImage_iPAiLNA)`

### J. eFuse 管理（L11603-L11605）
- `efuse_free_block_ver = EFUSE_FREE_BLOCK_FORMAT_V2`
- `efuse_total_bank_num = 17`
- `ddie_lvts_num = 4`

### K. MBSSID/PMF（L11606-L11609）
- `MBSSIDMode = MBSSID_MODE0`
- `#ifdef DOT11W_PMF_SUPPORT`: `FlgPMFEncrtptMode = PMF_ENCRYPT_MODE_2`

### L. 固件/补丁加载（L11610-L11633）
- `#ifdef NEED_ROM_PATCH`: `need_load_patch = BIT(WM_CPU)`, 否则 = 0
- `#ifdef HW_TX_BYPASS_WA`: `need_load_fw = BIT(WM_CPU)`, 否则 = `BIT(WM_CPU) | BIT(WA_CPU)`
- `load_patch_flow = PATCH_FLOW_V1`
- `load_fw_flow = FW_FLOW_V1`
- `patch_format = PATCH_FORMAT_V2`
- `fw_format = FW_FORMAT_V3`
- `load_patch_method = BIT(BIN_METHOD)`
- `load_fw_method = BIT(BIN_METHOD)`
- `rom_patch_offset = MT7992_ROM_PATCH_START_ADDRESS`
- `cmd_header_len = sizeof(FW_TXD) + sizeof(struct bmac_txd)`
- `cmd_padding_len = 0`
- `#ifdef WIFI_UNIFIED_COMMAND`: uni_cmd 设置

### M. PPDU 能力（L11636-L11655）
- `TxAggLimit = 64`
- `max_amsdu_len = MPDU_7991_OCTETS`
- `ht_max_ampdu_len_exp = 3`
- `#ifdef DOT11_VHT_AC`: `max_mpdu_len = MPDU_11454_OCTETS`, `vht_max_ampdu_len_exp = 7`
- `#ifdef DOT11_HE_AX`: HE 参数
- `#if defined(CONFIG_6G_SUPPORT) && defined(MT7992_SKU_BE3600SDB)`: 6G 参数

### N. 速率自适应（L11656-L11658）
- `#ifdef RACTRL_FW_OFFLOAD_SUPPORT`: `fgRateAdaptFWOffload = TRUE`

### O. QoS/队列/APPS（L11659-L11679）
- `qos.WmmHwNum = 4`
- `PDA_PORT = 0xf800`
- `tx_amsdu_support = TRUE`
- `rx_amsdu_in_ampdu_support = TRUE`
- `APPSMode = APPS_MODE2`
- `CtParseLen = CT_PARSE_PAYLOAD_LEN`
- `qm = FAST_PATH_QM`
- `#ifdef CONFIG_SOC_MT7621`: `rx_qm_en = FALSE`（MT7621 是 SoC，当前 MT7988D 不适用）
- `rx_qm = GENERIC_QM`
- `qm_tm = TASKLET_METHOD`
- `hif_tm = TASKLET_METHOD`

**条件 RPS**（L11673-L11679）:
- 当 `rx_qm == GENERIC_QM && qm_tm == TASKLET_METHOD`:
  - `RxSwRpsEnable = TRUE`
  - `RxSwRpsTpThreshold = 600`
  - `sw_rps_tp_thd_dl = 1500`
  - `RxSwRpsCpu = 2`

### P. wmm_detect/amsdu（L11681-L11683）
- `wmm_detect_method = WMM_DETECT_METHOD1`
- `hw_max_amsdu_nums = 31`
- `amsdu_txdcmp = 0xFF7FFFFF`

### Q. Band/BSS/Omac 计数（L11684-L11694）
- `band_cnt = 3` — 2.4G + 5G + 6G
- `txd_type = TXD_V2`
- `OmacNums = 5`
- `BssNums = 4`
- `#ifdef CUSTOMER_VENDOR_IE_SUPPORT`:
  - `BcnMaxNum = 32`（for 1.5k bcn）
  - `BcnMaxLength = 1500`
- `#else`: `BcnMaxNum = 32`
- `perBandBcnMaxNum = MAX_BEACON_NUM`

### R. ExtMbss/Repeater（L11696-L11702）
- `ExtMbssOmacStartIdx = 0x10`
- `RepeaterStartIdx = 0x20`
- `#ifdef AIR_MONITOR` / `#else`: `MaxRepeaterNum = 16 * band_cnt`（= 48）

### S. TWT/EDCA（L11703-L11710）
- `fgIsNeedPretbttIntEvent = FALSE`
- `tx_delay_support = TRUE`
- `#ifdef DOT11_HE_AX && WIFI_TWT_SUPPORT`: `twt_sp_duration_min_num = TWT_MIN_SP_DURATION`
- `#ifdef DOT11_HE_AX`: `mu_edca_timer = 255`

### T. WTBL/DRR（L11712-L11721）
- `wtbl_max_entries = MT7992_MT_WTBL_SIZE`
- `drr_max_dw = 17`
- `drr_max_dw_twt = 17`
- `drr_cmd_query = TRUE`

### U. SW_CONNECT_SUPPORT（L11722-L11732）
- `#ifdef SW_CONNECT_SUPPORT`:
  - `sw_ucast_max_entries = 516`（1025 - 509 = 516, 注释说明 HW/SW layout）
  - `hw_sw_max_entries = chip_cap->wtbl_max_entries`（使用相同边界）
- `#endif`

### V. WTBL 不匹配/SKU 参数（L11734-L11756）
- `wtbl_no_matched = 0xfff`（MT7992 wcid 12 bits）
- SINGLE_SKU / BACKOFF 系列 `_V1` 常量

### W. SPE 映射/通道带宽（L11757-L11761）
- `spe_map_list.spe_map = mt7992_spe_map`
- `spe_map_list.size = ARRAY_SIZE(mt7992_spe_map)`
- `channelbw = BW_20`
- `mgmt_ctrl_frm_hw_htc_disable = TRUE`
- `peak_txop = TXOP_BB`

### X. BCN/ VLAN 保护（L11762-L11767）
- `#ifdef BCN_PROTECTION_SUPPORT`: `bcn_prot_sup = BCN_PROT_EN_HW_MODE`
- `#ifdef VLAN_SUPPORT`: `vlan_rx_tag_mode = VLAN_RX_TAG_HW_MODE`

### Y. PRE_CAL_MT7992_SUPPORT — 预校准（L11768-L11840）
- **条件编译**: `#ifdef PRE_CAL_MT7992_SUPPORT`（在 `config_chipset.mk` 硬编码启用）
- `prek_ee_info.info_size = 0x10`
- 校准结果大小：
  - `cal_result_size = 4KB`
  - `cal_result_size_5g = 45KB`
  - `cal_result_size_6g = 110KB`
  - ADCDCOC: 2g=16B, 5g=20B, 6g=20B
- `pre_cal_total_size =` 上述之和
- DPD & Flatness item:
  - `per_legaycy_ch_cal_size = 5KB`
  - `per_mem_ch_cal_size = 16KB`
  - `per_ch_cal_OTFG0_size = 2KB`
- 各频段通道数:
  - `per_ch_6g_num = MT7992_PER_CH_A6_BW20_BW80_BW160_SIZE`
  - `per_ch_5g_num = MT7992_PER_CH_A5_BW20_BW80_BW160_SIZE`
  - `per_ch_2g_num = MT7992_PER_CH_G_BW20_SIZE`
- DPD 各频段大小分 legacy/mem 计算
- Flash 偏移:
  - `pre_cal_flash_offset = CAL_FLASH_OFFSET`（闪存 0x1E10+）
  - group/dpd flash offset 按频段排列

### Z. 剩余字段（L11841-L11864）
- `#ifdef OCE_SUPPORT`: `FdFrameFwOffloadEnabled = TRUE`
- `bus_info = &mt7992_bus_info`
- `sizeof_rxd_grp0 = sizeof(struct bmac_rxd_grp_0)`
- `fid_shift = 15`
- `fid_invalid_id = UMAC_FID_1FFF_FAULT`
- `hw_band_num = CFG_WIFI_MT7992_BAND_NUM`
- `rxgaincal_ofst = RX_GAIN_CAL_EEPROM_OFST`
- `#ifdef TX_POWER_CONTROL_SUPPORT_V2`: `tx_power_boost_ver = 2`
- `step_one_timeout = RRO_STEP_ONE_TIMEOUT_V2`
- `flush_all_timeout = RRO_FLUSH_ALL_TIMEOUT_V2`
- `#ifdef DOT11V_MBSSID_SUPPORT`: transmitted_bss 设置
- `rss_map.map0 = RRO_RSS_MAP_4RING`, `map1 = RRO_RSS_MAP_4RING`
- `ProbeRspMaxNum = 256`
- `WtblDupNum = 80`

---

## 7. mt7992_chipCap_post_init — L11866-L11869

```c
static VOID mt7992_chipCap_post_init(struct _RTMP_ADAPTER *pAd, RTMP_CHIP_CAP *chip_cap)
{
    chip_cap->asic_caps |= fASIC_CAP_ADDBA_HW_SSN;
}
```
- **注册点**: 由 `mt7992_init` 调用（L13536）
- **功能**: 追加 `fASIC_CAP_ADDBA_HW_SSN` 能力位
- **注意事项**: 此函数在 `mt7992_chipCap_init` 之后、`chipOp_post_init` 之前调用

---

## 8. mt7992_txd_post_process — L11874-L11885

```c
static VOID mt7992_txd_post_process(
    struct _RTMP_ADAPTER *pAd,
    UCHAR *tmac_info, MAC_TX_INFO *info,
    union _HTTRANSMIT_SETTING *pTransmit)
{
    struct txd_l *txd = (struct txd_l *)tmac_info;
    /* Raise FBCZ bit to force bss color zero for BCN frame with HE rate*/
    if ((info->Type == FC_TYPE_MGMT)
        && (info->SubType == SUBTYPE_BEACON)
        && (pTransmit->field.MODE > MODE_VHT))
        txd->txd_5 |= WF_TX_DESCRIPTOR_FBCZ_MASK;
}
```
- **注册点**: `arch_ops->txd_post_process`（L13492）
- **功能**: Beacon 帧在 HE/EHT 模式下强制 BSS Color 为零（FBCZ bit）

---

## 9. mt7992_get_wf_path_comb — L11887-L11912

```c
static UINT32 mt7992_get_wf_path_comb(
    struct _RTMP_ADAPTER *pAd,
    UINT8 band_idx,
    UINT8 dbdc_mode_en,
    UINT8 *path,
    UINT8 *path_len)
```
- **注册点**: `chip_op->get_wf_path_comb`（L13221）
- **关键逻辑**:
  - NULL 检查 path / path_len（L11898-L11903）→ 返回 FALSE
  - 循环填充 `path[i] = wf_path_begin[band_idx] + i`
  - 如果 `*path_len > MAX_ANTENNA_NUM` → 返回 FALSE（L11908-L11909）
  - **始终返回 FALSE**（L11911）— 此函数实际上总是返回失败，仅填充路径数组

---

## 10. mt7992_reset_rro_entry — L11914-L12011

### 函数签名
```c
static VOID mt7992_reset_rro_entry(
    struct _RTMP_ADAPTER *ad,
    VOID *pEntry,
    VOID *pRecBAEntry, VOID *MLD_Entry, UINT16 mld_sta_idx, UINT8 bPNChk)
```

### 调用链编号-RRO-001
- **入口**: `mt7992.c:11914` → 被 `mt7992_extra_action` 调用（L12088, L12155-12157）
- **内部转换**:
  - `entry = (MAC_TABLE_ENTRY *)pEntry`
  - `pBAEntry = (BA_REC_ENTRY *)pRecBAEntry`
  - `#ifdef DOT11_EHT_BE`: `mld_entry = (mld_entry_t *)MLD_Entry`

### 逻辑流程
1. **`#ifdef TCSUPPORT_NPU_WIFI_OFFLOAD`**（L11926-L11931）:
   - 根据 `bPNChk` 和 `DISABLE_PN_CHK` bit 判断是否跳过
2. **`bPNChk` 处理**（L11933-L11938）:
   - `bPNChk = 1`: 清除 `DISABLE_PN_CHK` bit（重新启用 PN 检查）
   - `bPNChk = 0`: 设置 `DISABLE_PN_CHK` bit（禁用 PN 检查）
   - `pBAEntry->RRO_RESET_CNT++`
3. **`#ifdef DOT11_EHT_BE` — MLD 分支**（L11940-L11958）:
   - `mt_rcu_read_lock()`
   - 若 `mld_entry` 存在:
     - `WDEV_TYPE_AP`: `bss_mngr_mld_ba_del_from_asic(...)`
     - `WDEV_TYPE_STA`: `sta_mld_ba_del_from_asic(...)`
   - 否则: `RTMP_DEL_BA_SESSION_FROM_ASIC(...)`
4. **`#ifdef DOT11_EHT_BE` — MLD 重加 BA**（L11960-L12002）:
   - 遍历 `mld_entry->link_entry[idx]` 设置 PN check
   - `#ifdef TCSUPPORT_NPU_WIFI_OFFLOAD`: NPU 通信
   - 重新添加 BA: `bss_mngr_mld_ba_add_to_asic(...)` 或 `sta_mld_ba_add_to_asic(...)`
   - 否则: `RTMP_ADD_BA_SESSION_TO_ASIC(...)`
5. **`mt_rcu_read_unlock()`**（L12005）
6. **调试日志**（L12008-L12010）

### 跨模块调用
- `bss_mngr_mld_ba_del_from_asic` — hwifi 层
- `bss_mngr_mld_ba_add_to_asic` — hwifi 层
- `sta_mld_ba_del_from_asic` / `sta_mld_ba_add_to_asic` — hwifi 层
- `RTMP_DEL_BA_SESSION_FROM_ASIC` / `RTMP_ADD_BA_SESSION_TO_ASIC` — MAC 宏
- `WIFI_MAIL_API_SET_WAIT_ADD_DEL_STA` — NPU 通信（有源码）
- `mt_rcu_read_lock/unlock` — RCU 锁

---

## 11. mt7992_extra_action — L12013-L12216

### 函数签名
```c
static VOID mt7992_extra_action(
    struct _RTMP_ADAPTER *ad,
    struct wifi_dev *wdev,
    UCHAR *peer_mac,
    enum CHIP_EXTRA_ACTION action,
    UCHAR *data,
    ULONG *data_len)
```

### 注册点: `chip_op->chip_extra_action`（L13344）

### A. `action & CHIP_EXTRA_ACTION_ICV_ERROR`（L12026-L12102）
- **触发条件**: ICV 错误事件
- **快速返回条件**（L12037-L12038）:
  - `Mcast || Bcast || TID > 7` → return
- **获取 entry**（L12040-L12044）:
  - `entry = &ad->MacTab->Content[pRxBlk->wcid]`
  - 空/无效/无加密 → return
- **`#ifdef DOT11_EHT_BE` — MLD 处理**（L12048-L12065）:
  - `mt_rcu_read_lock()`
  - `IS_ENTRY_MLO(entry)`: 获取 `mld_entry`，若失败则 unlock+return
  - 否则 `link_entry = entry`
  - `mt_rcu_read_unlock()`
- **获取 pBAEntry**（L12071）: `pBAEntry = &ba_ctl->BARecEntry[ba_info->RecWcidArray[TID]]`
- **加锁**（L12073）: `NdisAcquireSpinLock(&pBAEntry->RxReRingLock)`
- **ICV 错误处理**（L12075-L12089）:
  - `RX_BLK_TEST_FLAG(pRxBlk, fRX_ICV_ERR)`:
    - 设 `HAS_ICV_ERROR = TRUE`
    - `icv_err_cnt++`
    - 若非旧包: `CCMP_ICV_ERROR = TRUE`
  - `CCMP_ICV_ERROR` 已设且本包无 ICV 错误:
    - `CCMP_ICV_ERROR = FALSE`
    - 调用 `mt7992_reset_rro_entry(ad, entry, pBAEntry, mld_entry, mld_sta_idx, 0)`
- **其他错误标志**（L12091-L12097）:
  - `flag_err_cnt++`
  - 若 `DISABLE_PN_CHK & BIT(TID)`: 清除 `fRX_ERR_PN_CHK_FAIL` 和 `fRX_ERR_OLD_PKT`
- **释放锁**（L12100）: `NdisReleaseSpinLock(&pBAEntry->RxReRingLock)`

### B. `action & CHIP_EXTRA_ACTION_PN_CHK`（L12104-L12162）
- **触发条件**: PN 检查事件
- **遍历所有 entry**（L12115-L12161）:
  - 从 idx=1 开始，`VALID_UCAST_ENTRY_WCID` 检查
  - `IS_ENTRY_NONE || IS_CIPHER_NONE_OR_WEP_ENTRY` → continue
- **`#ifdef DOT11_EHT_BE` — MLD 处理**（L12123-L12141）:
  - `mt_rcu_read_lock()`
  - `IS_ENTRY_MLO`: 获取 `mld_entry`，若失败则 unlock+return
  - 若 `setup_link_wcid != idx`: unlock+continue
  - `mt_rcu_read_unlock()`
- **遍历 TID**（L12142-L12160）:
  - 获取 pBAEntry
  - 加锁
  - `REC_BA_Status != Recipient_Offload` → unlock+continue
  - `DISABLE_PN_CHK & BIT(tid)` 且 `PeriodicRound % 80 == 0`（每 8 秒）:
    - 若 `HAS_ICV_ERROR` 已设 → 清零
    - 否则 → 调用 `mt7992_reset_rro_entry(ad, entry, pBAEntry, mld_entry, mld_sta_idx, 1)`
  - 释放锁

### C. `action & CHIP_EXTRA_ACTION_ICV_ERR_INIT`（L12164-L12215）
- **触发条件**: ICV 错误初始化
- **清零统计**（L12166-L12172）: RRO_RESET_CNT / CCMP_ICV_ERROR / HAS_ICV_ERROR / icv_err_cnt / flag_err_cnt
- **NULL entry → return**（L12174-L12175）
- **`#ifdef DOT11_EHT_BE` — MLD 遍历清零 DISABLE_PN_CHK**（L12177-L12213）

---

## 12. mt7992_set_rro_timeout — L12218-L12234

- **注册点**: `chip_op->set_rro_timeout`（L13337）
- **逻辑**:
  - 检查 `asic_caps & fASIC_CAP_HW_RRO` — 若无则直接 return（L12224-L12225）
  - 若 `step_one_timeout && flush_all_timeout`: 调用 `uni_cmd_rro_flush_timeout(...)`（L12228-L12229）
  - 返回值 `ret` 仅用于打印，不检查错误

---

## 13. mt7992_set_rro_rss_map — L12236-L12248

- **注册点**: `chip_op->set_rro_rss_map`（L13338）
- **逻辑**:
  - 检查 `rss_map->map0 || rss_map->map1`
  - 调用 `uni_cmd_rro_rss_map(ad, ...)`
  - 返回值仅打印，不检查

---

## 14. mt7992_set_spe_fr_table — L12250-L12290

- **注册点**: `chip_op->set_spe_fr_table`（L13339）
- **逻辑**:
  - 填充 `UNI_CMD_FR_TABLE_SET_T` 结构
  - `band_idx` 分支:
    - `BAND1`（5G）: `BAND1_SPE_IDX`, `u2FixedRate = 0x004B`
    - `BAND0`（2G）: `BAND0_SPE_IDX`, `u2FixedRate = 0x004B`
    - `default`: 同 BAND0
  - 若 `pAd->CommonCfg.BcnDataRate != 0xFFFF`: 覆盖 `u2FixedRate`
  - **始终返回 TRUE**

---

## 15. mt7992_mactbl_uwtbl_adjust — L12292-L12423

- **注册点**: `chip_op->mactbl_wtbl_adjust`（L13253）
- **类型**: `INT32`（非 static，供外部调用）
- **逻辑流程**:
  1. 获取 `mac_dev`，NULL 检查（L12295-L12309）
  2. `#ifndef SW_CONNECT_SUPPORT` / `#ifdef MEMORY_SLIM`: 调用 `set_max_uwtbl_sta_num`（L12311-L12324）
  3. 获取原始 hw bcast range（L12327-L12330）
  4. `#ifdef CONFIG_CPE_SUPPORT`: 设置 sku_max_sta/sku_max_grp（L12332-L12344）
  5. 同步 hwifi 的 max cap（L12347-L12352）
  6. 获取 hw uwtbl range（L12354-L12355）
  7. `#ifdef SW_CONNECT_SUPPORT`: SW STA 路径（L12357-L12409）
  8. 若 `orig_max_wtbl != WTBL_MAX_NUM(ad)`: 重新初始化 entry_table（L12412-L12420）
- **返回值**: ret（`mac_dev->ops` 操作的返回码）

---

## 16. VERIFICATION_MODE 调试 dump — L12425-L12583

- **条件编译**: `#ifdef VERIFICATION_MODE`
- **函数**: `mt7992_dump_rmac_info_normal(RTMP_ADAPTER *pAd, UCHAR *rmac_info)` — L12426-L12583
- **调用点**: 在 `mt7992_trans_rxd_into_rxblk` 中被条件调用（L12613-L12614）
- **功能**: 打印 RXD 所有字段的调试信息

---

## 17. mt7992_trans_rxd_into_rxblk — L12595-L13073

### 函数签名
```c
static INT32 mt7992_trans_rxd_into_rxblk(
    struct _RTMP_ADAPTER *pAd, struct _RX_BLK *rx_blk, PNDIS_PACKET rx_pkt)
```

### 注册点: `arch_ops->trans_rxd_into_rxblk`（L13435）

### 调用链编号-RXD-001
- **入口**: `mt7992.c:13435` → `arch_ops->trans_rxd_into_rxblk`

### 逻辑流程
1. **获取 rmac_info 和数据指针**（L12611-L12625）
2. **解析 RXD Group**（L12627-L12677）:
   - GROUP_VLD 检查顺序: GRP_4 → GRP_1 → GRP_2 → GRP_3 → GRP_5
   - `#ifdef CFG_BIG_ENDIAN`: 字节序转换
3. **计算数据大小**（L12679-L12689）:
   - `MPDUtotalByteCnt = HAL_RX_STATUS_GET_RX_BYTE_COUNT - rmac_info_len`
   - 若有 `ho_len`: 减去 header offset 长度
4. **填充 rx_blk 基本字段**（L12690-L12768）:
   - band / wcid / bss_idx / sec_mode / key_idx
   - 各种标志位（HTC/CM/CLM/ICV_ERR/TKIP_MIC_ERR/HDR_TRANS/A1_TYPE 等）
5. **HDR_TRANS 分支 vs 非 HDR_TRANS 分支**（L12779-L12857）:
   - HDR_TRANS 时: 从 fc 位置解析 Addr1/2/3
   - 非 HDR_TRANS 时: 从 pData 偏移解析
   - IBSS/WDS 模式（ToDs=1 && FrDs=1）: 额外 Addr4
6. **AUTH 帧解密判定**（L12859-L12865）
7. **PN 解析**（L12867-L12878）：来自 rxd_grp1
8. **RCPI 清零**（L12880-L12886）
9. **RX Profiling 统计**（L12888-L13069）:
   - 条件: `GROUP_VLD & (GRP_3 | GRP_5) == (GRP_3 | GRP_5)` 且 `en_rx_profiling`
   - 解析 rx_rate / rx_nsts / dbw / rx_mode / rx_gi
   - 有效性检查（goto err_out）
   - 按 MODE 分类统计 MPDU 计数和重试计数

### 返回值: `rmac_info_len`（L13072）

### 异常路径
- `rx_blk->FC == NULL` → return 0（L12782-L12783, L12830）
- `wdev == NULL` → return 0（L12803-L12804）
- Invalid GI → goto err_out（L12906-L12917）
- Invalid band → goto err_out（L12919-L12923）
- Invalid BW → goto err_out（L12926-L12930）

---

## 18. mt7992_testmode_get_chip_info — L13075-L13089

- **条件编译**: `#ifdef CONFIG_WLAN_SERVICE`
- **注册点**: `chip_op->get_testmode_chip_info`（L13309），在 `#if defined(CONFIG_ATE)` 块内
- **功能**:
  - 获取 SKU 类型（cache 在 static 变量 `sku_type`）
  - `band_used_num = 2`
  - BE5040（MT7976C/DA）: `u4ChipId = 0x7991`
  - `u1testmode_sup_mlo = FALSE`

---

## 19. mt7992_show_pwr_info — rz v9.2 新增 — L13091-L13129

### 调用链编号-PWR-001（rz 新增）
- **入口**: `mt7992.c:13101` → 注册到 `chip_op->show_pwr_info`（L13164）
- **背景**: 此前该字段为 NULL，导致 `iwpriv ra0 pwrinfo` 无输出
- **注册点**: `mt7992_chipOp_init` 中 L13164:
  ```c
  chip_op->show_pwr_info = mt7992_show_pwr_info;  /* rz: v9.2 impl, 2026-07-11 */
  ```
- **逻辑**:
  - 打印设备标识: `"TL-7DR7230 v2 (MT7988D + MT7992) BE7200"`
  - 遍历所有 band:
    - 打印 `ucTxPowerDefault` 默认功率百分比
    - 遍历 `TxPower[]` 数组（最多 16 channels），打印信道/功率
    - 遍历 `TxPowerSKU[]` 数组（最多 32 entries），打印索引/功率
- **保护标记**: `/* protect: merge=ours */` — 上游同步时应保持本地实现
- **后续维护**: 注释指示直接在函数内追加 `MTWF_PRINT`

---

## 20. mt7992_chip_op 全局变量 — L13131

```c
static struct _RTMP_CHIP_OP mt7992_chip_op = { 0 };
```

- **作用域**: 文件级 static
- **初始化**: 全零初始化
- **用途**: 在 `mt7992_chipOp_init` 中逐个赋值，然后通过 `hc_register_chip_ops` 注册到 hwifi 层

---

## 21. mt7992_chipOp_init — chip_ops 注册表 — L13133-L13346

### 函数签名
```c
static VOID mt7992_chipOp_init(struct _RTMP_ADAPTER *pAd, RTMP_CHIP_OP *chip_op)
```

### 注册点: 在 `mt7992_init` 中调用（L13530-L13531）
```c
mt7992_chipOp_init(pAd, &mt7992_chip_op);
hc_register_chip_ops(ctrl, &mt7992_chip_op);
```

### 全部成员记录（按注册顺序）

| 行号 | 字段名 | 赋值 | 是否为 NULL | 条件编译 |
|------|--------|------|------------|----------|
| L13135 | AsicBbpInit | BBPInit | 否 | — |
| L13136 | AsicMacInit | init_mac_cr | 否 | — |
| **L13137** | **AsicReverseRfFromSleepMode** | **NULL** | **是** | — |
| **L13138** | **AsicHaltAction** | **NULL** | **是** | — |
| L13139-L13140 | ChipSwitchChannel | switch_channel | 否 | `#ifndef MOBILE_FW_SUPPORT` |
| L13142-L13143 | ChipSetRxStream | set_RxStream | 否 | `#ifdef NEW_SET_RX_STREAM` |
| L13145 | AsicAntennaDefaultReset | antenna_default_reset | 否 | — |
| L13146 | GetBandSelectFromEEPROM | mt7992_get_band_select_from_eeprom | 否 | — |
| L13148-L13149 | NetDevNickNameInit | init_dev_nick_name | 否 | `#ifdef CONFIG_STA_SUPPORT` |
| L13151-L13153 | is_cal_free_ic | is_cal_free_ic | 否 | `#ifdef CAL_FREE_IC_SUPPORT` |
| L13151-L13153 | cal_free_data_get | cal_free_data_get | 否 | `#ifdef CAL_FREE_IC_SUPPORT` |
| **L13155** | **DisableTxRx** | **NULL** | **是** | — |
| L13156 | get_sku_tbl_idx | mt7992_get_sku_tbl_idx | 否 | — |
| L13157 | check_RF_lock_down | mt7992_check_RF_lock_down | 否 | — |
| L13158 | Config_Effuse_Country | mt7992_Config_Effuse_Country | 否 | — |
| L13159-L13162 | AsicWOWEnable/Disable | MT76xxAndesWOWEnable/Disable | 否 | `#ifdef MT_WOW_SUPPORT` |
| L13164 | **show_pwr_info** | **mt7992_show_pwr_info**（rz v9.2） | 先前为 NULL | — |
| L13165 | bufferModeCmdFill | bufferModeCmdFill | 否 | — |
| L13166 | MtCmdTx | MtCmdSendMsg | 否 | — |
| L13167 | HeraStbcPriorityCtrl | CmdHeraStbcPriorityCtrl | 否 | — |
| TXBF 组 | 见下方详细表 | 见下方 | 否 | `#ifdef TXBF_SUPPORT` |
| GREENAP | EnableAPMIMOPS/DisableAPMIMOPS | enable_greenap/disable_greenap | 否 | `#ifdef GREENAP_SUPPORT` |
| ICAP 组 | 见下方详细表 | 见下方 | **3 个 NULL** | `#ifdef INTERNAL_CAPTURE_SUPPORT` |
| Spectrum | 4 个函数 | 见下方 | 否 | `#ifdef WIFI_SPECTRUM_SUPPORT` |
| PhyIcs | 3 个函数 | 见下方 | 否 | `#ifdef PHY_ICS_SUPPORT` |
| L13221 | get_wf_path_comb | mt7992_get_wf_path_comb | 否 | — |
| **L13222** | **read_chl_pwr** | **NULL** | **是** | — |
| L13223 | get_rx_stat_all | mt7992_get_rx_stat_all | 否 | — |
| L13224 | get_rx_stat | mt7992_get_rx_stat | 否 | — |
| L13225-L13226 | get_chip_capability | mt7992_get_chip_capability | 否 | `#ifdef CONFIG_WLAN_SERVICE` |
| L13228-L13243 | rxv_* 系列 | mt7992_rxv_* | 否 | 14 个函数 |
| TWT 组 | twt_agrt_update/mgmt | rtmp_twt_* | 否 | `#ifdef DOT11_HE_AX && WIFI_TWT_SUPPORT` |
| **L13251** | **get_tid_sn** | **NULL** | **是** | — |
| L13253 | mactbl_wtbl_adjust | mt7992_mactbl_uwtbl_adjust | 否 | — |
| L13254 | hif_io_remap_read32 | pci_io_remap_read32 | 否 | — |
| L13255 | hif_io_remap_write32 | pci_io_remap_write32 | 否 | — |
| L13256 | fill_key_install_cmd | fill_key_install_cmd_v2 | 否 | — |
| L13257-L13259 | fill_key_install_uni_cmd | fill_key_install_uni_cmd_v2 | 否 | `#ifdef WIFI_UNIFIED_COMMAND` |
| L13263-L13267 | ate_group_prek/ate_dpd_prek/ChipCheckPrek | mt7992_* | 否 | `#ifdef CONFIG_WLAN_SERVICE && PRE_CAL_MT7992_SUPPORT` |
| L13271-L13272 | tx_deley_parm_init | mt7992_tx_deley_parm_init | 否 | `#ifdef CONFIG_TX_DELAY` |
| L13274-L13276 | set_off_ch_scan/bgnd_scan_cr_init | mt_off_ch_scan_dedicated/bgnd_scan_ipi_cr_init | 否 | `#ifdef BACKGROUND_SCAN_SUPPORT` |
| L13278-L13279 | dump_ser_stat | mt7992_dump_ser_stat | 否 | `#ifdef ERR_RECOVERY` |
| CFG_SUPPORT_FALCON_MURU | 12 个函数 | check_muru_glo, show_muru_* | 否 | `#ifdef CFG_SUPPORT_FALCON_MURU` |
| L13297-L13298 | show_scs_info | show_scs_info | 否 | `#ifdef SMART_CARRIER_SENSE_SUPPORT` |
| L13301-L13309 | get_testmode_chip_info | mt7992_testmode_get_chip_info | 否 | `#if defined(CONFIG_ATE)` |
| L13311 | sta_per_get | MtCmdGetPER | 否 | — |
| L13312 | rssi_get | mt7992_rssi_get | 否 | — |
| L13313 | ra_init | mt7992_ra_init | 否 | — |
| L13314 | cninfo_get | mt7992_cninfo_get | 否 | — |
| L13315 | txpower_show_info | mtf_txpower_show_info | 否 | — |
| L13316 | update_mib_bucket | mt7992_update_mib_bucket | 否 | — |
| L13317-L13318 | read_channel_stat_registers | mt7922_read_channel_stat_registers | 否 | `#ifdef ZERO_PKT_LOSS_SUPPORT` |
| L13320 | ctrl_rxv_group | mt7992_ctrl_rxv_group | 否 | — |
| L13321 | get_bin_image_file | mt7992_get_default_bin_image_file | 否 | — |
| L13322-L13323 | get_prek_image_file | mt7992_get_prek_image_file | 否 | `#if defined(PRE_CAL_TRX_SET1_SUPPORT) \|\| ...` |
| L13325 | set_mgmt_pkt_txpwr_prctg | mt7992_set_mgmt_pkt_txpwr_prctg | 否 | — |
| L13326-L13327 | get_efuse_free_blk_bnum | mt7992_get_efuse_free_blk_num | 否 | `#ifdef RTMP_EFUSE_SUPPORT` |
| L13329-L13331 | wps_led_init/control | mt7992_wps_led_init/control | 否 | `#ifdef LED_CONTROL_SUPPORT` |
| L13333-L13334 | update_ampdu_raw_counters | mt7992_update_ampdu_raw_counters | 否 | `#ifdef WIFI_UNIFIED_COMMAND` |
| L13336 | init_hw_ring_setting | hwifi_init_hw_ring_setting | 否 | — |
| L13337 | set_rro_timeout | mt7992_set_rro_timeout | 否 | — |
| L13338 | set_rro_rss_map | mt7992_set_rro_rss_map | 否 | — |
| L13339 | set_spe_fr_table | mt7992_set_spe_fr_table | 否 | — |
| L13340-L13342 | set_ack_timeout_mode_byband | asic_set_ack_timeout_mode_byband_by_fw | 否 | `#ifdef ACK_CTS_TIMEOUT_SUPPORT` |
| L13340-L13342 | get_ack_timeout_mode_byband | asic_get_ack_timeout_mode_byband_by_fw | 否 | `#ifdef ACK_CTS_TIMEOUT_SUPPORT` |
| L13344 | chip_extra_action | mt7992_extra_action | 否 | — |

### TXBF_SUPPORT 子表（L13168-L13197）

| 行号 | 字段 | 赋值 |
|------|------|------|
| L13169 | iBFPhaseComp | mt7992_ibf_phase_comp |
| L13170 | iBFPhaseCalInit | mt7992_ibf_phase_cal_init |
| L13171 | iBFPhaseFreeMem | mt7992_ibf_phase_free_mem |
| L13172 | iBFPhaseCalE2PUpdate | mt7992_ibf_phase_cal_e2p_update |
| L13173 | iBFPhaseCalReport | mt7992_ibf_phase_cal_report |
| L13174 | iBfCaleBfPfmuMemAlloc | eBFPfmuMemAlloc |
| L13175 | iBfCaliBfPfmuMemAlloc | iBFPfmuMemAlloc |
| L13176 | TxBFInit | mt_WrapTxBFInit |
| L13177 | ClientSupportsETxBF | mt_WrapClientSupportsETxBF |
| L13178 | setETxBFCap | setETxBFCap |
| L13179 | dump_pfmu_tag | txbf_dump_tag |
| L13180 | set_txbf_pfmu_tag | chip_set_txbf_pfmu_tag |
| L13181 | write_txbf_pfmu_tag | chip_write_txbf_pfmu_tag |
| L13182 | dump_pfmu_data | txbf_show_pfmu_data |
| L13183 | write_txbf_profile_data | chip_write_txbf_profile_data |
| L13184 | set_txbf_angle | chip_set_txbf_angle |
| L13185 | set_txbf_dsnr | chip_set_txbf_dsnr |
| L13186 | write_txbf_pfmu_data | chip_write_txbf_pfmu_data |
| L13187-L13189 | ClientSupportsVhtETxBF | mt_WrapClientSupportsVhtETxBF | `#ifdef VHT_TXBF_SUPPORT` |
| L13187-L13189 | setVHTETxBFCap | setVHTETxBFCap | `#ifdef VHT_TXBF_SUPPORT` |
| L13191-L13192 | get_he_etxbf_cap | get_he_etxbf_cap | `#ifdef HE_TXBF_SUPPORT` |
| L13194-L13195 | get_eht_etxbf_cap | get_eht_etxbf_cap | `#ifdef DOT11_EHT_BE` |

### 已知 NULL chip_ops 字段汇总

| 行号 | 字段 | 说明 |
|------|------|------|
| L13137 | AsicReverseRfFromSleepMode | RF 睡眠恢复（未实现） |
| L13138 | AsicHaltAction | Halt 动作（未实现） |
| L13155 | DisableTxRx | 禁用 TX/RX（未实现） |
| L13222 | read_chl_pwr | 通道功率读取 → 导致 `channelinfo Pwr=0/0` |
| L13251 | get_tid_sn | TID SN 获取（未实现） |
| L13205 | ICapCmdUnSolicitRawDataProc | 内部捕获异步数据（未实现） |
| L13207 | ICapGetIQData | IQ 数据获取（未实现） |
| L13208 | ICapEventRawDataHandler | 事件数据处理（未实现） |

### INTERNAL_CAPTURE_SUPPORT 子表（L13202-L13209）— 含 3 个 NULL

| 行号 | 字段 | 赋值 | NULL? |
|------|------|------|-------|
| L13203 | ICapStart | MtCmdRfTestICapStart | 否 |
| L13204 | ICapStatus | MtCmdRfTestSolicitICapStatus | 否 |
| **L13205** | **ICapCmdUnSolicitRawDataProc** | **NULL** | **是** |
| L13206 | ICapCmdSolicitRawDataProc | MtCmdRfTestSolicitICapRawDataProc | 否 |
| **L13207** | **ICapGetIQData** | **NULL** | **是** |
| **L13208** | **ICapEventRawDataHandler** | **NULL** | **是** |

---

## 25. mt7992_archOp_init — arch_ops 注册表 — L13348-L13509

### 函数签名
```c
static VOID mt7992_archOp_init(RTMP_ADAPTER *ad, RTMP_ARCH_OP *arch_ops)
```

### 注册点: 在 `mt7992_init` 中调用（L13532）
```c
mt7992_archOp_init(pAd, arch_ops);
```

### 全部成员记录（按注册顺序）

| 行号 | 字段名 | 赋值 | 是否为 NULL | 条件编译 |
|------|--------|------|------------|----------|
| L13350 | archGetChBusyCnt | MtAsicGetChBusyCntByFw | 否 | — |
| L13351 | archGetCCACnt | MtAsicGetCCACnt | 否 | — |
| **L13352** | **archRcpiReset** | **NULL** | **是** | — |
| L13353 | show_mac_info | mtf_show_mac_info | 否 | — |
| L13354 | get_wtbl_entry234 | mtf_get_wtbl_entry234 | 否 | — |
| L13355 | init_wtbl | mtf_init_wtbl | 否 | — |
| **L13356** | **archAutoFallbackInit** | **NULL** | **是** | — |
| L13357 | archUpdateProtect | asic_wrap_protinfo_in_bssinfo | 否 | — |
| L13358 | archUpdateRtsThld | MtAsicUpdateRtsThldByFw | 否 | — |
| L13359 | archSwitchChannel | MtfAsicSwitchChannel | 否 | — |
| **L13360** | **archSetRDG** | **NULL** | **是** | — |
| L13361 | archSetDevMac | MtAsicSetDevMacByFw | 否 | — |
| L13362 | archSetBssid | MtAsicSetBssidByFw | 否 | — |
| L13363 | archSetStaRec | MtAsicSetStaRecByFw | 否 | — |
| L13364 | asic_rts_on_off | mtf_asic_rts_on_off | 否 | — |
| L13365 | asic_set_agglimit | mtf_asic_set_agglimit | 否 | — |
| AP 支持组 | 详见下方 | — | 否 | `#ifdef CONFIG_AP_SUPPORT` |
| L13372 | archDelWcidTab | MtAsicDelWcidTabByFw | 否 | — |
| L13373-L13374 | archSetWcid4Addr_HdrTrans | MtAsicSetWcid4Addr_HdrTransByFw | 否 | `#if defined(MBSS_AS_WDS_AP_SUPPORT) \|\| defined(...)` |
| L13376-L13377 | archSetWcidAAD_OM | MtAsicUpdateStaRecAadOmByFw | 否 | `#ifdef HTC_DECRYPT_IOT` |
| L13379 | archSetWcidPsm | MtAsicUpdateStaRecPsmByFw | 否 | — |
| L13380 | archAddRemoveKeyTab | MtAsicAddRemoveKeyTabByFw | 否 | — |
| L13381-L13384 | archUpdateBeacon | MtUpdateBcnToMcuV2 / MtUpdateBcnToMcu | 否 | `#ifdef DOT11V_MBSSID_SUPPORT` |
| L13386 | archGetTsfTime | MtAsicGetTsfTimeByFirmware | 否 | — |
| L13387 | archGetTsfDiffTime | MtAsicGetTsfDiffTime | 否 | — |
| **L13388** | **archSetPreTbtt** | **NULL** | **是** | — |
| L13389 | archSetGPTimer | MtfAsicSetGPTimer | 否 | — |
| L13390 | archSetWmmParam | MtAsicSetWmmParam | 否 | — |
| L13391-L13392 | archUniCmdSetWmmParam | MtAsicUniCmdSetWmmParam | 否 | `#ifdef WIFI_UNIFIED_COMMAND` |
| L13394 | archSetEdcaParm | MtAsicSetEdcaParm | 否 | — |
| L13395-L13396 | archUniCmdSetEdcaParm | MtAsicUniCmdSetEdcaParm | 否 | `#ifdef WIFI_UNIFIED_COMMAND` |
| L13398 | archSetSlotTime | MtAsicSetSlotTime | 否 | — |
| L13399-L13400 | archUniCmdSetSlotTime | MtAsicUniCmdSetSlotTime | 否 | `#ifdef WIFI_UNIFIED_COMMAND` |
| L13402-L13405 | read_channel_stat_registers / read_skip_tx / update_skip_tx | mtf_* | 否 | `#ifdef ZERO_PKT_LOSS_SUPPORT` |
| L13407 | archGetTxTsc | MtAsicGetTxTscByFw | 否 | — |
| L13408 | archGetRxStat | MtfAsicGetRxStat | 否 | — |
| L13409 | archSetTmrCal | MtfSetTmrCal | 否 | — |
| L13410 | archGetHwQFromAc | mtf_get_hwq_from_ac | 否 | — |
| L13411 | get_nsts_by_mcs | mtf_get_nsts_by_mcs | 否 | — |
| L13412 | tx_rate_to_tmi_rate | mtf_tx_rate_to_tmi_rate | 否 | — |
| L13413 | update_raw_counters | mtf_update_raw_counters | 否 | — |
| L13414 | archSetMacTxRx | MtAsicSetMacTxRxByFw | 否 | — |
| **L13415** | **archSetMacMaxLen** | **NULL** | **是** | — |
| **L13416** | **archSetTxStream** | **NULL** | **是** | — |
| L13417 | archSetRxvFilter | MtAsicSetRxvFilter | 否 | — |
| L13418-L13419 | archSetRtsSignalTA | mtf_asic_set_rts_signal_ta | 否 | `#ifdef DOT11_VHT_AC` |
| L13421 | archTOPInit | MtfAsicTOPInit | 否 | — |
| L13422 | archSetTmrCR | MtSetTmrCRByFw | 否 | — |
| L13423 | archUpdateRxWCIDTable | MtAsicUpdateRxWCIDTableByFw | 否 | — |
| L13424 | archUpdateBASession | MtAsicUpdateBASessionOffloadByFw | 否 | — |
| L13425 | archUpdateStaRecBa | MtAsicUpdateStaRecBaByFw | 否 | — |
| L13426 | archSetSMPS | MtAsicSetSMPSByFw | 否 | — |
| L13428 | archRxHeaderTransCtl | MtAsicRxHeaderTransCtl | 否 | — |
| L13429 | archRxHeaderTaranBLCtl | MtAsicRxHeaderTaranBLCtl | 否 | — |
| L13430-L13432 | update_vlan_id / update_vlan_priority | mt_asic_update_vlan_* | 否 | `#ifdef VLAN_SUPPORT` |
| L13434 | rx_event_handler | mtf_rx_event_handler | 否 | — |
| L13435 | trans_rxd_into_rxblk | mt7992_trans_rxd_into_rxblk | 否 | — |
| IGMP SNOOP | 见下方 | — | 否 | `#ifdef IGMP_SNOOP_SUPPORT` |
| L13449-L13450 | asic_wa_update | mtf_wa_cpu_update | 否 | `#ifdef WFDMA_WED_COMPATIBLE` |
| L13453 | write_tmac_info_fixed_rate | mt7992_write_tmac_info_fixed_rate | 否 | — |
| L13454-L13456 | wf_subsys_reset / heart_beat_check | mt7992_* | 否 | `#ifdef WF_RESET_SUPPORT` |
| L13458 | dump_rmac_info | mtb_dump_rmac_info | 否 | — |
| L13459 | dump_rx_info | mtb_dump_rxinfo | 否 | — |
| L13460 | dump_rmac_info_for_icverr | mtb_dump_rmac_info_for_ICVERR | 否 | — |
| L13461 | dump_txs | mtf_dump_txs | 否 | — |
| L13462 | rxv_handler | mtf_rxv_handler | 否 | — |
| L13463-L13471 | hw_tx / mlme_hw_tx / ser_handler | hwifi_tx_data / hwifi_tx_mgmt / hwifi_ser_handler | 否 | `hw_tx/mgmt` 无条件，`ser_handler` 在 `#ifdef ERR_RECOVERY` |
| L13472 | dump_wtbl_info | mtf_dump_wtbl_info | 否 | — |
| L13473 | dump_wtbl_base_info | mtf_dump_wtbl_base_info | 否 | — |
| L13475 | arch_calculate_ecc | mtf_calculate_ecc | 否 | — |
| L13476-L13480 | txpower_boost 系列 | mtb_txpower_boost_* | 否 | `#ifdef TX_POWER_CONTROL_SUPPORT_V2` |
| L13482 | arch_txpower_all_rate_info | mtf_txpower_all_rate_info | 否 | — |
| L13483-L13484 | arch_txpower_sku_cfg_para | mtf_txpower_sku_cfg_para | 否 | `#ifdef SINGLE_SKU_V2` |
| L13486 | arch_get_bcn_tx_cnt | mt7992_get_mib_bcn_tx_cnt | 否 | — |
| L13487-L13490 | air_monitor 系列 | mtf_set_air_monitor_* | 否 | `#ifdef AIR_MONITOR` |
| L13492 | txd_post_process | mt7992_txd_post_process | 否 | — |
| DOT11_EHT_BE 组 | 7 个函数 | 见下方 | 否 | `#ifdef DOT11_EHT_BE` |
| L13502-L13506 | mib_txrx / rate / stbc / gi cnts | mt_asic_get_* | 否 | `#ifdef TXRX_STAT_SUPPORT` |

### CONFIG_AP_SUPPORT 子表（L13366-L13371）

| 行号 | 字段 | 赋值 |
|------|------|------|
| L13367 | archSetWdevIfAddr | MtAsicSetWdevIfAddr |
| L13368 | archSetMbssHwCRSetting | MtfDmacSetMbssHwCRSetting |
| L13369 | archSetExtTTTTHwCRSetting | MtfDmacSetExtTTTTHwCRSetting |
| L13370 | archSetExtMbssEnableCR | MtfDmacSetExtMbssEnableCR |

### DOT11_EHT_BE 子表（L13493-L13501）

| 行号 | 字段 | 赋值 |
|------|------|------|
| L13494 | archUpdateDscbInfo | MtAsicUpdateDscbInfo |
| L13495 | archUpdateEMLOp | mtf_asic_sta_eml_op_update |
| L13496 | archReqAt2lmRes | mtf_asic_at2lm_res_req |
| L13497 | archReqNt2lm | mtf_asic_nt2lm_req |
| L13498 | archReqReconfigRmLink | mtf_asic_reconfig_rm_link_req |
| L13499 | archSetReconfigTmr | mtf_asic_set_reconfig_tmr |
| L13500 | archUpdateEmlsrMgmt | ap_mgmt_emlsr_update |

### 已知 NULL arch_ops 字段汇总

| 行号 | 字段 | 说明 |
|------|------|------|
| L13352 | archRcpiReset | RCPI 复位（未实现） |
| L13356 | archAutoFallbackInit | 自动回退初始化（未实现） |
| L13360 | archSetRDG | RDG 设置（未实现） |
| L13388 | archSetPreTbtt | Pre-TBTT 设置（未实现） |
| L13415 | archSetMacMaxLen | MAC 最大长度设置（未实现） |
| L13416 | archSetTxStream | TX 流设置（未实现） |

### hw_tx/mgmt 分支逻辑（L13463-L13471）

```c
if (IS_HWIFI_INF(ad)) {
    arch_ops->hw_tx = hwifi_tx_data;
    arch_ops->mlme_hw_tx = hwifi_tx_mgmt;
#ifdef ERR_RECOVERY
    arch_ops->ser_handler = hwifi_ser_handler;
#endif
} else
    MTWF_DBG(ad, DBG_CAT_HW, CATHW_PHY, DBG_LVL_ERROR,
        "Not support infType(=%d)\n", ad->infType);
```

- **分支条件**: `IS_HWIFI_INF(ad)` — 检查是否为 hwifi 接口类型
- **hwifi 分支**: 注册 `hwifi_tx_data`（数据 TX）、`hwifi_tx_mgmt`（管理帧 TX）、`hwifi_ser_handler`（SER）
- **else 分支**: 打印错误日志 `"Not support infType"`，不注册任何 TX 函数

---

## 26. mt7992_init — 主入口 — L13519-L13556

### 函数签名
```c
VOID mt7992_init(RTMP_ADAPTER *pAd)
```

### 调用链编号-INIT-001（主入口）
- **入口**: `mt7992.c:13519`
- **调用者**: 外部驱动框架（mt_wifi 核心驱动初始化路径）
- **非 static** — 供其他模块调用

### 初始化顺序（严格按照注册顺序）

```c
1. mt7992_mcs_nss_cap_init(MCS_NSS_CAP(pAd));          // L13529 — MCS/NSS 能力初始化
2. mt7992_chipOp_init(pAd, &mt7992_chip_op);            // L13530 — 注册 chip_ops
3. hc_register_chip_ops(ctrl, &mt7992_chip_op);         // L13531 — 注册到 hwifi 层
4. mt7992_archOp_init(pAd, arch_ops);                    // L13532 — 注册 arch_ops
5. mt7992_chip_dbg_init(chip_dbg);                       // L13533 — 调试能力初始化

### mt7992_dbg.c 全链追溯补充（2026-07-15 从dbg文档引入）

**mt7992_dbg.c**（5347行）：MT7992芯片Debug信息显示与寄存转储模块，完全开源实现。

**核心架构**：填充 `struct _RTMP_CHIP_DBG` 函数指针表，由上层通过 `dbg_ops->xxx` 回调调用。

**主要函数**（30+个）：
- `chip_dump_mib_info`：MIB统计计数器读取
- `chip_show_tmac_info`：TMAC寄存器信息
- `chip_show_agg_info`：聚合信息
- `chip_show_dmasch_info`：DMA调度器信息
- `chip_show_pse_info`：PSE包缓冲引擎信息
- `chip_show_ple_info`：PLE包缓冲引擎信息
- `chip_dump_wtbl_info`：WTBL硬件表完整解析（LMAC/UMAC/KEY三张表）
- `chip_show_dma_info`：DMA环形队列监视（HOST/MCU/MEM三组DMA引擎）
- `chip_show_fw_debg_info`：FW调试（PC历史、LR历史）
- `chip_show_coredump_proc`：异常转储写入文件系统
- `chip_show_cmd_timeout_info`：命令超时信息收集

**条件编译**（20个宏）：
- `MT7992`：整个文件门控
- `CONFIG_ATE`：ATE测试数据（HETB手动发/收）
- `ERR_RECOVERY`：错误恢复调试信息
- `RANDOM_PKT_GEN`：随机发包调试
- `VOW_SUPPORT`：语音QoS统计
- `MT7992_FPGA`：FPGA验证桩

**TODO占位符**：
- L5282：`dbg_ops->dump_ps_table = NULL`（Power Save表转储未实现）
- L5288：`dbg_ops->show_pse_data = NULL`（PSE数据读取不支持）
- L5292：`dbg_ops->show_txv_info = NULL`（默认未注册TXV信息）

6. mt7992_hif_ctrl_init(pAd);                            // L13534 — HIF 控制初始化（空函数）
7. mt_phy_probe(pAd);                                    // L13535 — PHY 探测
8. mt7992_chipCap_post_init(pAd, pChipCap);              // L13536 — 追加 ASIC_CAP(ADDBA_HW_SSN)
9. mt7992_chipOp_post_init(pAd, chip_ops);               // L13537 — chipOp 后初始化（空函数）
10. RTMP_DRS_ALG_INIT(pAd, RATE_ALG_AGBS);              // L13538 — 速率算法初始化
```

### SKU 决策后的条件设置（L13540-L13545）

```c
sku = mt7992_get_sku_decision(pAd);
if ((sku == MT7992_SKU_BE7200_MT7975_MT7979) ||
    (sku == MT7992_SKU_BE7200_MT7975_MT7977))
    pAd->CommonCfg.DfsParameter.BW80DedicatedZWSupport = TRUE;
else
    pAd->CommonCfg.DfsParameter.BW80DedicatedZWSupport = FALSE;
```

### 其他初始化（L13547-L13553）

```c
pAd->fgQAtoolBatchDumpSupport = TRUE;                    // L13548 — 校准日志缓冲区限制
#ifdef CONFIG_AP_SUPPORT
pAd->vow_gen.VOW_GEN = VOW_GEN_BESRA;                   // L13552 — VOW CR 地址偏移
#endif
```

### 返回值: VOID（无返回值）

---

## 27. mt7992_init_default — L13558-L13567

### 函数签名
```c
void mt7992_init_default(void *ph_dev_obj)
```

### 调用链编号-INIT-002（probe 早期）
- **入口**: `mt7992.c:13558`
- **调用者**: probe 早期，在 `mt7992_init` 之前
- **非 static** — 供外部调用

### 逻辑
```c
1. mt7992_chipCap_init(ph_dev, &ph_dev->chip_cap);      // L13563 — 芯片能力初始化
2. ph_dev->edcca_region = EDCCA_REGION_NONE;             // L13564 — EDCCA 默认关闭
3. PD_SET_BAND_EN(ph_dev, (BAND0_ENABLED | BAND1_ENABLED | BAND2_ENABLED)); // L13565
```

- **BAND 使能**: 三个频段全部使能（2.4G / 5G / 6G）
- **返回值**: void

### 初始化链补充：PCIe probe 和固件加载（2026-07-15 从初始化链文档引入）

**PCIe probe路径**（mtk_pci.c:81）：
- MT7992 的 PCIe probe 不走 mt_wifi 层的 rt_pci_probe()，而是走 wlan_hwifi 层的 pci_probe()
- 正常路径：pcim_enable_device → pcim_iomap_regions → pci_set_master → DMA mask设置 → mtk_bus_alloc_trans → mtk_bus_register_trans
- chip_id映射：NIC7992_PCIe_DEVICE_ID → mt7992_init_default（physical_device.c:49-60）

**固件加载链**（wlan_hwifi层，有完整源码）：
- mtk_hwifi_init_device → mtk_mcu_init_device → mcu_entry_init（根据MCU类型选择ops）
- mtk_mcu_start_device → mcu_entry_start → ops->fwdl_patch + ops->start

**固件文件映射**：
| CPU | 文件路径 |
|---|---|
| WM | /lib/firmware/WIFI_RAM_CODE_MT7992_1_1.bin |
| WA | /lib/firmware/WIFI_MT7992_WACPU_RAM_CODE_1_1.bin |
| DSP | /lib/firmware/WIFI_MT7992_PHY_RAM_CODE_1_1.bin |
| Patch | /lib/firmware/WIFI_MT7992_PATCH_MCU_1_1_hdr.bin |

**WA CPU特有初始化**：
- WA CPU负责TXD（发送描述符）卸载
- mcu_wa_start()：加载WA固件 → 等待WA CPU就绪（20秒超时）→ 设置HWIFI_FLAG_MCU_TXD标志
- HW_TX_BYPASS_WA定义时：WA固件不需要加载，WM软件模式处理TXD

**与WOCPU的关系**：
- WM/WA/DSP CPU：CR4架构，运行在MT7992芯片内部，通过PCIe通信
- WOCPU：Andes NDS32架构，运行在MT7988D SoC内部，通过CCIF通信
- 两个系统不直接交互，唯一关联是WiFi数据包经过PCIe → WED DMA → 内核网络栈 → WOCPU

---

## 28. 跨模块接口总览

### hc_get/register 系列 — hwifi 层（有源码）

| 函数 | 调用位置 | 用途 |
|------|---------|------|
| hc_get_chip_cap(ctrl) | L13522 | 获取 chip_cap 指针 |
| hc_get_chip_dbg(ctrl) | L13523 | 获取 chip_dbg 指针 |
| hc_get_arch_ops(ctrl) | L13524 | 获取 arch_ops 指针 |
| hc_get_chip_ops(ctrl) | L13525 | 获取 chip_ops 指针 |
| hc_register_chip_ops(ctrl, &op) | L13531 | 注册 chip_ops 到 hwifi |
| hc_get_chip_cap(pAd->hdev_ctrl) | L11270 | TMAC 信息中使用 |
| hc_get_hw_band_idx(pAd) | L11272 | 获取硬件 band 索引 |
| hc_is_sw_sta_enable(ad) | L12358, L12370 | SW STA 检查 |
| hc_set_chip_sw_ucast_range_num | L12390 | SW U/C 范围设置 |
| hc_set_chip_sw_bcast_range_num | L12399 | SW B/C 范围设置 |
| hc_set_chip_hw_sw_wtbl_num | L12406 | HW+SW WTBL 数量设置 |
| hc_set_chip_hw_sw_ucast_num | L12408 | HW+SW UCAST 数量设置 |
| hc_get_chip_sw_ucast_max_num | L12373 | SW UCAST 最大数量 |
| hc_set_chip_wtbl_num | L12352 | WTBL 数量设置 |

### MAC 层 — MtAsic/MtfAsic 系列

arch_ops 中注册的 ~30 个 `MtAsic*` / `MtfAsic*` 函数，通过固件命令（ByFw）实现硬件操作，定义在 MAC 层（有源码，在 wlan_hwifi 模块中实现）。

### warp 层

| 函数 | 调用位置 | 所属模块 |
|------|---------|---------|
| asic_ser_handler(pAd, SER_ACTION_HW_RESET, 0) | L11148 | warp |
| asic_set_ack_timeout_mode_byband_by_fw | L13341 | warp |
| asic_get_ack_timeout_mode_byband_by_fw | L13342 | warp |
| asic_wrap_protinfo_in_bssinfo | L13357 | warp |

### MCU 命令层

| 函数 | 调用位置 |
|------|---------|
| MtCmdSendMsg | L13166 |
| MtCmdGetPER | L13311 |
| uni_cmd_rro_flush_timeout | L12228 |
| uni_cmd_rro_rss_map | L12244 |
| uni_cmd_chip_config_dup_wtbl_range | L12367 |

### 跨模块函数声明（本文件非 static，供外部调用）

| 函数 | 行号 | 可能的调用者 |
|------|------|-------------|
| mt7992_mactbl_uwtbl_adjust | L12293 | MAC 表调整 |
| mt7992_show_pwr_info | L13101 | chip_op->show_pwr_info 回调 |
| mt7992_init | L13519 | 驱动初始化框架 |
| mt7992_init_default | L13558 | probe 早期 |

---

## 29. 条件编译宏汇总

| 宏名 | 出现位置 | 说明 |
|------|---------|------|
| SMART_CARRIER_SENSE_SUPPORT | L10932, L11143, L13297 | 智能载波侦听 |
| WF_RESET_SUPPORT | L11145, L11200, L13454 | WF 复位/heartbeat |
| MGMT_TXPWR_CTRL | L11202, L11257, L11427 | 管理帧功率控制 |
| CONFIG_AP_SUPPORT | L11355, L13366, L13550 | AP 模式支持 |
| RT_CFG80211_SUPPORT | L11399 | cfg80211 支持 |
| CONFIG_RA_PHY_RATE_SUPPORT | L11406 | PHY 速率支持 |
| CONFIG_6G_SUPPORT | L11415, L11650 | 6G 支持 |
| MT7992_SKU_BE3600SDB | L11415, L11650 | BE3600 SKU |
| CONFIG_6G_AFC_SUPPORT | L11417 | AFC 支持 |
| EAP_STATS_SUPPORT | L11463 | EAP 统计 |
| RTMP_MAC_PCI | L11472 | PCIe MAC |
| HW_TX_BYPASS_WA | L11507, L11511, L11615 | TX 旁路 WA |
| HDR_TRANS_TX_SUPPORT | L11518 | TX 头转换 |
| HDR_TRANS_RX_SUPPORT | L11521 | RX 头转换 |
| CONFIG_CSO_SUPPORT | L11524 | CSO 支持 |
| RX_SCATTER | L11527 | RX 分散 |
| DOT11_HE_AX | L11530, L11551, L11643, L11705, L13244 | HE 支持 |
| WIFI_TWT_SUPPORT | L11531, L11706, L13245 | TWT 支持 |
| HW_TX_AMSDU_SUPPORT | L11535 | HW TX A-MSDU |
| WHNAT_SUPPORT | L11540 | WHNAT 支持 |
| DOT11_EHT_BE | L11555, L11571, L11921, L11940, L13194, L13493 | EHT 支持 |
| TXBF_SUPPORT | L11587, L13168 | TXBF 支持 |
| RTMP_EFUSE_SUPPORT | L11592, L13326 | eFuse 支持 |
| DOT11W_PMF_SUPPORT | L11607 | PMF 支持 |
| NEED_ROM_PATCH | L11610 | ROM 补丁需求 |
| WIFI_UNIFIED_COMMAND | L11629, L13257, L13333, L13391, L13395, L13399 | 统一命令 |
| DOT11_VHT_AC | L11639, L13418 | VHT 支持 |
| RACTRL_FW_OFFLOAD_SUPPORT | L11656 | FW 速率自适应 |
| CONFIG_SOC_MT7621 | L11666 | MT7621 SoC（当前不适用） |
| CUSTOMER_VENDOR_IE_SUPPORT | L11688 | 自定义 Vendor IE |
| AIR_MONITOR | L11698, L13487 | 空气监控 |
| SW_CONNECT_SUPPORT | L11722, L12357, L12369 | SW STA 连接 |
| BCN_PROTECTION_SUPPORT | L11762 | Beacon 保护 |
| VLAN_SUPPORT | L11765, L13430 | VLAN 支持 |
| PRE_CAL_MT7992_SUPPORT | L11768, L13263 | 预校准支持 |
| OCE_SUPPORT | L11841 | OCE 支持 |
| TX_POWER_CONTROL_SUPPORT_V2 | L11850, L13476 | TX 功率控制 V2 |
| DOT11V_MBSSID_SUPPORT | L11855, L13381 | MBSSID 支持 |
| VERIFICATION_MODE | L12425, L12612, L12769 | 验证模式 |
| CFG_BIG_ENDIAN | L12622, L12630, L12661, L12789, L12834, L12839, L12937 | 大端序 |
| CONFIG_WLAN_SERVICE | L13075, L13262 | WLAN 服务 |
| CONFIG_ATE | L13301 | ATE 测试模式 |
| MEMORY_SLIM | L12315 | 内存收缩 |
| CONFIG_CPE_SUPPORT | L12332 | CPE 支持 |
| TCSUPPORT_NPU_WIFI_OFFLOAD | L11926, L12196, L12207 | NPU 卸载 |
| CAL_FREE_IC_SUPPORT | L13151 | 免校准 IC |
| MT_WOW_SUPPORT | L13159 | WoW 支持 |
| GREENAP_SUPPORT | L13198 | Green AP |
| INTERNAL_CAPTURE_SUPPORT | L13202 | 内部捕获 |
| WIFI_SPECTRUM_SUPPORT | L13210 | 频谱支持 |
| PHY_ICS_SUPPORT | L13216 | PHY ICS |
| NEW_SET_RX_STREAM | L13142 | 新 RX 流设置 |
| MOBILE_FW_SUPPORT | L13139 | 移动固件（反转条件） |
| CONFIG_TX_DELAY | L13271 | TX 延迟 |
| BACKGROUND_SCAN_SUPPORT | L13274 | 后台扫描 |
| ERR_RECOVERY | L13278, L13466 | 错误恢复 |
| CFG_SUPPORT_FALCON_MURU | L13281 | Falcon MU-MU |
| ZERO_PKT_LOSS_SUPPORT | L13317, L13402 | 零丢包 |
| LED_CONTROL_SUPPORT | L13329 | LED 控制 |
| ACK_CTS_TIMEOUT_SUPPORT | L13340 | ACK/CTS 超时 |
| HTC_DECRYPT_IOT | L13376 | HTC 解密 IoT |
| MBSS_AS_WDS_AP_SUPPORT | L13373 | WDS AP |
| APCLI_AS_WDS_STA_SUPPORT | L13373 | WDS STA |
| IGMP_SNOOP_SUPPORT | L13436 | IGMP 嗅探 |
| IGMP_SNOOPING_NON_OFFLOAD | L13437 | IGMP 非卸载 |
| IGMP_SNOOPING_DENY_LIST | L13444 | IGMP 拒绝列表 |
| WFDMA_WED_COMPATIBLE | L13449 | WED 兼容 |
| SINGLE_SKU_V2 | L13483 | SKU V2 |
| TXRX_STAT_SUPPORT | L13502 | TX/RX 统计 |
| MT7992 | L13569 | 文件尾闭合 |

---

## 30. 关键发现与注意事项

### 30.1 NULL ops 对功能的影响

**chip_op 中 8 个 NULL**:
- `AsicReverseRfFromSleepMode` = NULL → RF 睡眠模式恢复未实现
- `AsicHaltAction` = NULL → 硬件 halt 动作未实现
- `DisableTxRx` = NULL → 无法禁用 TX/RX
- `read_chl_pwr` = NULL → `channelinfo Pwr=0/0`（已验证）
- `get_tid_sn` = NULL → TID SN 获取未实现
- ICap 系列 3 个 NULL → 内部捕获功能部分缺失

**arch_ops 中 6 个 NULL**:
- `archRcpiReset` = NULL → RCPI 复位未实现
- `archAutoFallbackInit` = NULL → 自动回退初始化未实现
- `archSetRDG` = NULL → RDG 设置未实现
- `archSetPreTbtt` = NULL → Pre-TBTT 设置未实现
- `archSetMacMaxLen` = NULL → MAC 最大长度设置未实现
- `archSetTxStream` = NULL → TX 流设置未实现

### 30.2 rz v9.2 新增内容
- `mt7992_show_pwr_info`（L13101-L13129）— iwpriv pwrinfo 回调，此前为 NULL
- 注册于 `mt7992_chipOp_init` L13164
- 保护标记: `protect: merge=ours`

### 30.3 返回值未检查的位置
- `uni_cmd_rro_flush_timeout` 返回值仅打印（L12231）
- `uni_cmd_rro_rss_map` 返回值仅打印（L12246）
- `asic_ser_handler` 返回值未检查（L11148）
- 所有 `muru_io_r_*` 读取操作无返回值检查

### 30.4 空函数
- `mt7992_chipOp_post_init`（L13511-L13513）— 空
- `mt7992_hif_ctrl_init`（L13515-L13517）— 空

### 30.5 始终返回 FALSE 的函数
- `mt7992_get_wf_path_comb` — 始终返回 FALSE（L11911），仅填充路径数组

### 30.6 初始化顺序依赖
`mt7992_init` 中的初始化顺序:
1. MCS/NSS cap → 2. chip_ops 注册 → 3. arch_ops 注册 → 4. chip_dbg → 5. hif_ctrl → 6. phy_probe → 7. chipCap_post → 8. chipOp_post → 9. rate_alg

`mt7992_init_default`（更早的 probe）:
1. chipCap_init → 2. edcca_region → 3. band_enable

chipCap_init 必须在 chipCap_post_init 之前调用（由不同入口保证）。

---

## 附录 A: 文件尾标记

- L13568: 空行
- L13569: `#endif /* MT7992 */` — 文件尾条件编译闭合




---

## 补充：段3追溯发现（2026-07-15）

### v9.2 新功能: mt7992_show_pwr_info

**位置**: mt7992.c:13101-13129

**功能**: 遍历 band 打印功率信息，包括：
- 默认功率百分比
- 每通道功率表
- SKU 速率功率表

**输出限制**: 最多 16 通道、32 SKU 条目

**注册位置**: chip_op 行 13164 `chip_op->show_pwr_info = mt7992_show_pwr_info;`

**来源**: `20260712-mt7992-段3-9001-13569.md` 调用链编号-35

### 关键函数: mt7992_write_tmac_info_fixed_rate

**位置**: mt7992.c:11259-11469

**功能**: 填充 TMAC TX descriptor (struct bmac_txd)

**关键路径**:
- 行 11274：`NdisZeroMemory(txd, sizeof(struct bmac_txd));`
- 行 11276–11277：`VALID_UCAST_ENTRY_WCID` 查找 mac_entry
- 行 11282–11283：设置 `TX_BYTE_COUNT`
- 行 11286–11289：`PKT_FT` 条件 `IsOffloadPkt`
- 行 11292–11297：`Q_IDX` 条件 `q_idx < 4`
- 行 11301–11305：MLD_ID, HEADER_LENGTH, HF
- 行 11311–11313：Header Padding
- 行 11322–11330：TID_MGMT_TYPE 根据 `info->Type`

**来源**: `20260712-mt7992-段3-9001-13569.md` 关键函数


---

## 补充：段3追溯发现（2026-07-15）

### mt7992_trans_rxd_into_rxblk 返回值混淆问题

**位置**: mt7992.c:12595-13073

**问题**: 行 12783、12804、12830 的 `return 0` 与正常返回值 `rmac_info_len` 混淆。调用者需要检查 `rmac_info_len == 0` 来判断错误。

**来源**: `20260712-mt7992-段3-9001-13569.md` 调用链 33

### mt7992_extra_action 三个主要分支

**位置**: mt7992.c:12013-12216

**三个分支**:
1. `CHIP_EXTRA_ACTION_ICV_ERROR`（行 12026-12102）：ICV 错误处理，使用 `NdisAcquireSpinLock` 保护
2. `CHIP_EXTRA_ACTION_PN_CHK`（行 12104-12162）：PN 检查，每 80 轮检查一次
3. `CHIP_EXTRA_ACTION_ICV_ERR_INIT`（行 12164-12215）：ICV 错误统计初始化

**来源**: `20260712-mt7992-段3-9001-13569.md` 调用链 27

### mt7992_chipCap_init 详细设置

**位置**: mt7992.c:11491-11864

**关键设置**:
- TXWI/RXWI 大小：`LMAC_TXD_MAX_SIZE` / 28
- Token 计数：tx_token_cnt=8192, rx_token_cnt=1024
- `asic_caps`：HW_TX_BYPASS_WA, HDR_TRANS_TX/RX, CSO, RX_SCATTER, TWT, HW_TX_AMSDU, WHNAT 等
- `phy_caps`：EHT/BW320, DOT11_EHT_BE
- MCU 类型：ANDES | CR4
- EEPROM/efuse 配置
- Patch/FW 加载路径
- PPDU 能力
- QM/RX 路径
- band_cnt=3, OmacNums=5, BssNums=4
- WTBL 大小：`MT7992_MT_WTBL_SIZE`

**来源**: `20260712-mt7992-段3-9001-13569.md` 调用链 22

### mt7992_chipOp_init 完整注册表

**位置**: mt7992.c:13133-13346

**关键注册**（约 100+ 项）:

| 字段 | 函数 | 行号 |
|------|------|------|
| AsicBbpInit | BBPInit | 13135 |
| AsicMacInit | init_mac_cr | 13136 |
| ChipSwitchChannel | switch_channel | 13140 |
| show_pwr_info | mt7992_show_pwr_info | 13164 |
| bufferModeCmdFill | bufferModeCmdFill | 13165 |
| MtCmdTx | MtCmdSendMsg | 13166 |
| TXBF ops (13项) | 各种 txbf 函数 | 13168-13197 |
| get_wf_path_comb | mt7992_get_wf_path_comb | 13221 |
| read_chl_pwr | NULL | 13222 |
| rxv_* (14项) | mt7992_rxv_* 系列 | 13228-13243 |
| check_muru_glo / show_muru_* | MURU 调试系列 | 13282-13294 |
| chip_extra_action | mt7992_extra_action | 13344 |

**未赋值的函数指针（NULL）**:
- AsicReverseRfFromSleepMode (13137)
- AsicHaltAction (13138)
- DisableTxRx (13155)
- get_tid_sn (13251)

**来源**: `20260712-mt7992-段3-9001-13569.md` 调用链 36

### mt7992_archOp_init 完整注册表

**位置**: mt7992.c:13348-13509

**关键注册**（约 60+ 项）:

| 字段 | 函数 | 行号 |
|------|------|------|
| archGetChBusyCnt | MtAsicGetChBusyCntByFw | 13350 |
| archGetCCACnt | MtAsicGetCCACnt | 13351 |
| archSwitchChannel | MtfAsicSwitchChannel | 13359 |
| archSetStaRec | MtAsicSetStaRecByFw | 13363 |
| archUpdateBeacon | MtUpdateBcnToMcuV2 / MtUpdateBcnToMcu | 13382 |
| trans_rxd_into_rxblk | mt7992_trans_rxd_into_rxblk | 13435 |
| write_tmac_info_fixed_rate | mt7992_write_tmac_info_fixed_rate | 13453 |
| wf_subsys_reset | mt7992_wf_subsys_reset | 13455 |
| heart_beat_check | mt7992_heart_beat_check | 13456 |

**未赋值的函数指针（NULL）**:
- archRcpiReset (13352)
- archAutoFallbackInit (13356)
- archSetRDG (13360)
- archSetPreTbtt (13388)
- archSetMacMaxLen (13415)
- archSetTxStream (13416)

**来源**: `20260712-mt7992-段3-9001-13569.md` 调用链 37

### mt7992_init 完整初始化序列

**位置**: mt7992.c:13519-13556

**初始化顺序**:
1. `mt7992_mcs_nss_cap_init` (13529)
2. `mt7992_chipOp_init` (13530) → chip_op 注册
3. `hc_register_chip_ops` (13531) → chip_op 注册到框架
4. `mt7992_archOp_init` (13532) → arch_ops 注册
5. `mt7992_chip_dbg_init` (13533)
6. `mt7992_hif_ctrl_init` (13534)
7. `mt_phy_probe` (13535)
8. `mt7992_chipCap_post_init` (13536)
9. `mt7992_chipOp_post_init` (13537)
10. `RTMP_DRS_ALG_INIT` (13538)
11. SKU 判断 → `BW80DedicatedZWSupport` (13540-13545)

**来源**: `20260712-mt7992-段3-9001-13569.md` 调用链 38

---

## 补充：段2追溯遗漏函数（2026-07-15）

### PCI IO Remap 系列（mt7992.c:6212-6300）

| 函数 | 行号 | 作用 |
|------|------|------|
| `pci_io_remap_l1_read32` | 6212 | L1 重映射读 32bit |
| `pci_io_remap_l1_write32` | 6226 | L1 重映射写 32bit |
| `pci_io_remap_l2_read32` | 6242 | L2 重映射读 32bit |
| `pci_io_remap_l2_write32` | 6255 | L2 重映射写 32bit |
| `pci_io_remap_is_l1_remap` | 6268 | 判断是否 L1 重映射 |
| `pci_io_remap_read32` | 6286 | 总入口读 |
| `pci_io_remap_write32` | 6294 | 总入口写 |

**判断逻辑** (`pci_io_remap_is_l1_remap`)：
- `IS_PHY_ADDR(*reg)` → true（物理地址）
- `IS_CONN_INFRA_MCU_ADDR` → reg 转换后 true（CONN_INFRA）
- 否则 → false（WFSYS → L2）

**注册位置**: chip_op 行 13258-13259

**来源**: `20260712-mt7992-段2-4517-9000.md` 调用链 16

### mt7992_dump_ser_stat（mt7992.c:6325-6329）

- **类型**: `static VOID`
- **条件编译**: `#ifdef ERR_RECOVERY`
- **注册位置**: chip_op 行 13328

**来源**: `20260712-mt7992-段2-4517-9000.md` 调用链 18

### SER全链追溯补充（2026-07-15 从SER文档引入）

**SER状态机**（mt7992_ser.c:27-306，条件编译 `#ifdef ERR_RECOVERY`）：
```
STOP_IDLE → STOP_IDLE_DONE → STOP_PDMA0 → RESET_PDMA0 → WAIT_N9_NORMAL → STOP_IDLE
```

**关键参数**：
- `SER_LV_1_0_TIMEOUT` = 5000ms（5秒超时）
- 约20处调用，仅4处检查返回值

**状态转移核心函数**：
- `asic_ser_handler`（cmm_asic.c:4020）→ `arch_ops->ser_handler` → `hwifi_ser_handler` → `connac_if_ser_handler`
- `connac_if_ser_handler`（connac_if.c:942）处理8种action：IO_SWITCH、INT_TO_MCU、SET_DMA_TK、PAUSE_TRXQ、SET_DMA_SW_RXQ、HW_RESET、L1_START_END、SET_TRAFFIC

**复位执行**：
- `mt7992_hw_reset`（wlan_hwifi/chips/mt7992/mt7992.c:1311）：写 `WF_SUBSYS_RST`（0x1F8600）assert 1ms → de-assert
- **不复位 WDMA/QDMA**

**条件编译**：
- `ERR_RECOVERY`：已启用（SER总开关）
- `MTK_FE_RESET_RECOVER`：未启用（FE复位恢复不编译）
- `WF_RESET_SUPPORT`：未启用（心跳检测死代码）

### 段3 完整函数列表

| # | 函数名 | 行号范围 | 说明 |
|---|--------|---------|------|
| 1-4 | show_muru_mancfg/stacap 系列 | 8974-9558 | MURU 配置显示 |
| 5-10 | show_mumimo 系列 | 9560-10013 | MU-MIMO 算法监控 |
| 11 | show_muru_txc_tx_stats | 10015-10207 | TX 命令统计 |
| 12 | check_muru_glo | 10209-10512 | MURU 结构体大小校验 |
| 13-15 | set_mumimo_* 系列 | 10514-10929 | MU-MIMO 参数设置 |
| 16 | show_scs_info | 10933-11141 | SCS 信息显示 |
| 17-18 | mt7992_wf_subsys_reset/heart_beat_check | 11146-11198 | WF 复位/心跳检查 |
| 19-20 | update_mgmt_tx_pwr / write_tmac_info_fixed_rate | 11203-11469 | TX 描述符填充 |
| 21 | mt7992_bus_info | 11471 | 总线信息结构体 |
| 22-23 | mt7992_chipCap_init/post_init | 11491-11869 | 芯片能力初始化 |
| 24-30 | mt7992_txd_post_process ~ set_spe_fr_table | 11874-12290 | 各种芯片操作 |
| 31 | mt7992_mactbl_uwtbl_adjust | 12293-12423 | WTBL 调整 |
| 32-33 | dump_rmac_info_normal / trans_rxd_into_rxblk | 12426-13073 | RXD 解析 |
| 34-35 | testmode_get_chip_info / show_pwr_info | 13076-13129 | 测试/功率显示 |
| 36-37 | mt7992_chipOp_init / archOp_init | 13133-13509 | ops 注册 |
| 38-39 | mt7992_init / init_default | 13519-13569 | 初始化入口 |

**来源**: `20260712-mt7992-段3-9001-13569.md`


---

## 补充：段3遗漏函数（2026-07-15 逐行阅读补充）

> 以下函数在段3（L9001-13569）中但区域4报告未覆盖。

### 补充-INIT-003: update_mgmt_tx_pwr（L11203-11256）

**函数**：`static VOID update_mgmt_tx_pwr(RTMP_ADAPTER *pAd, TXWI_STRUC *pTxWI, struct wifi_dev *wdev)`
**条件**：`#ifdef MGMT_TXPWR_CTRL`
**功能**：根据管理帧类型设置TX功率偏移
**逻辑**：查HAL_TX_DESC_GET_FIXED_RATE_IDX → switch rate_idx → 设置txpwr_offset
**被调用**：mt7992_write_tmac_info_fixed_rate（L11428）

### 补充-INIT-004: mt7992_bus_info（L11471-11489）

**结构体**：`struct bus_info mt7992_bus_info`
**内容**：.bus2chip = mt7992_mac_cr_range（40个CR映射条目）
**被引用**：mt7992_chipCap_init（L11844）`chip_cap->bus_info = &mt7992_bus_info`
**条件编译**：`#ifdef RTMP_MAC_PCI`

### 补充-INIT-005: mt7992_chipCap_init（L11491-11864）

**函数**：`static VOID mt7992_chipCap_init(struct physical_device *ph_dev, RTMP_CHIP_CAP *chip_cap)`
**功能**：初始化MT7992全部硬件能力标志
**关键设置**：
- TXWISize/RXWISize：TX/RX descriptor大小
- tx_ring_size=1024, token_tx_cnt=8192
- asic_caps：PMF_ENC、MCS_LUT、CT、HW_DAMSDU、DBDC、TWT、HW_TX_AMSDU等
- band_cnt=3, OmacNums=5, BssNums=4
- PRE_CAL_MT7992_SUPPORT段：大量预校准大小计算
- L11844: `chip_cap->bus_info = &mt7992_bus_info`
**被调用**：mt7992_init_default（L13563）

### 补充-INIT-006: mt7992_chipCap_post_init（L11866-11869）

**函数**：`static VOID mt7992_chipCap_post_init(RTMP_ADAPTER *pAd, RTMP_CHIP_CAP *pChipCap)`
**功能**：`pChipCap->asic_caps |= fASIC_CAP_ADDBA_HW_SSN`
**被调用**：mt7992_init（L13536）

### 补充-INIT-007: mt7992_txd_post_process（L11874-11885）

**函数**：`static VOID mt7992_txd_post_process(struct _RTMP_ADAPTER *pAd, struct _TXD_STRUC *pTxd)`
**功能**：Beacon HE rate时设置FBCZ bit
**注册位置**：arch_ops行13492

### 补充-INIT-008: mt7992_get_wf_path_comb（L11887-11912）

**函数**：`static UINT32 mt7992_get_wf_path_comb(struct hdev_ctrl *ctrl, UINT8 band_idx, UINT8 *path, UINT8 *path_len)`
**内容**：检查path和path_len空指针后，**始终返回FALSE**（可能BUG或占位实现）
**注册位置**：chip_op->get_wf_path_comb（L13221）

### 补充-INIT-009: mt7992_set_spe_fr_table（L12250-12290）

**函数**：`static VOID mt7992_set_spe_fr_table(RTMP_ADAPTER *pAd, struct spe_frt *fgFrt)`
**功能**：填充UNI_CMD_FR_TABLE_SET_T结构体
**逻辑**：BAND1→5G SPE IDX, BAND0→2G SPE IDX; BcnDataRate!=0xFFFF覆盖u2FixedRate
**注册位置**：chip_op行13339

### 补充-INIT-010: mt7992_mactbl_uwtbl_adjust（L12293-12423）

**函数**：`INT32 mt7992_mactbl_uwtbl_adjust(struct physical_device *ph_dev)`
**返回值**：INT32
**功能**：WTBL数量调整，涉及os_idrm_init
**条件**：
- MEMORY_SLIM + 非SW_CONNECT_SUPPORT → set_max_uwtbl_sta_num
- CONFIG_CPE_SUPPORT → 特殊STA/GROUP数
- SW_CONNECT_SUPPORT分支：WtblDupNum=0, sw_ucast range初始化
**异常**：mac_dev==NULL return -1
**注册位置**：chip_op行13253

### 补充-INIT-011: mt7992_dump_rmac_info_normal（L12426-12583）

**函数**：`static VOID mt7992_dump_rmac_info_normal(RTMP_ADAPTER *pAd, UCHAR *rmac_info)`
**条件**：`#ifdef VERIFICATION_MODE`
**功能**：调用hex_dump32 + HAL_RX_STATUS_GET_*宏打印RX描述符
**被调用**：mt7992_trans_rxd_into_rxblk（L12614，条件veri_ctrl.dump_rx_debug）

### 补充-INIT-012: mt7992_testmode_get_chip_info（L13076-13088）

**函数**：`VOID mt7992_testmode_get_chip_info(RTMP_ADAPTER *pAd, struct testmode_chip_info *chip_info)`
**条件**：`#ifdef CONFIG_WLAN_SERVICE`
**功能**：返回band_used_num=2、芯片ID等
**注册位置**：chip_op行13309

### 补充-INIT-013: mt7992_chipOp_init（L13133-13346）

**函数**：`static VOID mt7992_chipOp_init(RTMP_ADAPTER *pAd, RTMP_CHIP_OP *chip_op)`
**功能**：填充全部chip_op函数指针（约100+项）
**关键注册**：
- AsicBbpInit→BBPInit, AsicMacInit→init_mac_cr
- ChipSwitchChannel→switch_channel
- show_pwr_info→mt7992_show_pwr_info（v9.2新增）
- bufferModeCmdFill→bufferModeCmdFill
- TXBF ops（13项）
- read_chl_pwr→NULL（导致channelinfo Pwr=0/0）
- rxv_get_byte_cnt/content/info_show→死代码函数
**NULL字段**：AsicReverseRfFromSleepMode, AsicHaltAction, DisableTxRx, get_tid_sn等

### 补充-INIT-014: mt7992_archOp_init（L13348-13509）

**函数**：`static VOID mt7992_archOp_init(RTMP_ADAPTER *ad, RTMP_ARCH_OP *arch_ops)`
**功能**：填充全部arch_ops函数指针（约60+项）
**关键注册**：
- trans_rxd_into_rxblk→mt7992_trans_rxd_into_rxblk
- write_tmac_info_fixed_rate→mt7992_write_tmac_info_fixed_rate
- wf_subsys_reset→mt7992_wf_subsys_reset
- heart_beat_check→mt7992_heart_beat_check
- hw_tx→hwifi_tx_data
- ser_handler→hwifi_ser_handler
- DOT11_EHT_BE ops（6项MLD操作）
**NULL字段**：archRcpiReset, archAutoFallbackInit, archSetRDG, archSetPreTbtt, archSetMacMaxLen, archSetTxStream

---

## 三十一、核心函数分析合并（2026-07-15 从 20260711-mt7992-core关键函数.md 合并）

# mt7992.c 核心驱动关键函数分析

> 文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c`（13529 行）
> 对照文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7990/mt7990.c`（12662 行）

---

## 一、Ops 函数指针表

MT7992 驱动向 WiFi 框架注册两个主要的 ops 结构体：`chip_op`（芯片操作）和 `arch_ops`（架构/ASIC 操作）。此外还有一个静态 `bus_info` 结构体。

### 1.1 chip_op（`struct _RTMP_CHIP_OP`）

- **定义**：`mt7992_chip_op` 静态全局变量，行 13091
- **初始化**：`mt7992_chipOp_init()`，行 13093–13303
- **行号范围**：13093–13303（约 100+ 个成员）
- **功能分组**：

| 分组 | 成员数 | 说明 |
|------|--------|------|
| BBP/MAC 初始化 | 4 | `AsicBbpInit=BBPInit`、`AsicMacInit=init_mac_cr`、`AsicReverseRfFromSleepMode=NULL`、`AsicHaltAction=NULL` |
| 信道/射频 | 4 | `ChipSwitchChannel=switch_channel`、`ChipSetRxStream=set_RxStream`、`AsicAntennaDefaultReset=antenna_default_reset`、`GetBandSelectFromEEPROM=mt7992_get_band_select_from_eeprom` |
| EEPROM/校准 | 5 | `is_cal_free_ic`、`cal_free_data_get`、`read_chl_pwr=NULL`、`get_sku_tbl_idx`、`check_RF_lock_down`、`Config_Effuse_Country` |
| WoW | 2 | `AsicWOWEnable=MT76xxAndesWOWEnable`、`AsicWOWDisable=MT76xxAndesWOWDisable`（前者被注释） |
| iBF (隐式波束赋形) | 6 | `iBFPhaseComp=mt7992_ibf_phase_comp`、`iBFPhaseCalInit`、`iBFPhaseFreeMem`、`iBFPhaseCalE2PUpdate`、`iBFPhaseCalReport`、`iBfCaleBfPfmuMemAlloc` |
| TxBF | 12+ | `TxBFInit=mt_WrapTxBFInit`、`ClientSupportsETxBF`、`setETxBFCap`、pfmu 操作（dump/set/write）、`get_he_etxbf_cap`、`get_eht_etxbf_cap`、`ClientSupportsVhtETxBF` 等 |
| 绿色 AP | 2 | `EnableAPMIMOPS=enable_greenap`、`DisableAPMIMOPS=disable_greenap` |
| ICap/频谱 | 8 | `ICapStart`、`ICapStatus`、`SpectrumStart`、`SpectrumStatus`、`PhyIcsStart` 等 |
| RX 统计 | 15+ | `get_rx_stat_all`、`get_rx_stat`、`get_chip_capability`、rxv 系列（rxv_get_byte_cnt、rxv_get_content、rxv_packet_parse 等 14 个函数） |
| TWT | 2+ | `twt_agrt_update=rtmp_twt_agrt_update`、`twt_agrt_mgmt`、`mgmt_frame_offload` |
| 芯片特有 | 15+ | `get_tid_sn=NULL`、`mactbl_wtbl_adjust=mt7992_mactbl_uwtbl_adjust`、`hif_io_remap_read32`、`fill_key_install_cmd_v2`、MURU 调试（check/set/show 等 12 个函数） |
| ATE/测试模式 | 6 | `backup_reg_before_ate`、`restore_reg_after_ate`、`restore_reg_during_ate`、`set_ifs`、`set_ba_limit`、`get_testmode_chip_info` |
| 速率控制 | 5 | `sta_per_get=MtCmdGetPER`、`rssi_get=mt7992_rssi_get`、`ra_init=mt7992_ra_init`、`cninfo_get`、`update_mib_bucket` |
| 数据路径 | 8+ | `init_hw_ring_setting=hwifi_init_hw_ring_setting`、`set_rro_timeout`、`set_rro_rss_map`、`set_spe_fr_table`、`set_ack_timeout_mode_byband`、`chip_extra_action` 等 |
| 其他 | 10+ | `wps_led_init/control`、`update_ampdu_raw_counters`、`dump_ser_stat`、`set_off_ch_scan`、`get_bin_image_file`、`get_prek_image_file`、`read_channel_stat_registers` 等 |

**关键发现——值为 NULL 的成员**：
- `AsicReverseRfFromSleepMode = NULL`
- `AsicHaltAction = NULL`
- `DisableTxRx = NULL`（注释 `/* 302 */`）
- `show_pwr_info = NULL`（导致 `iwpriv ra0 show_pwr_info` 无效）
- `read_chl_pwr = NULL`（导致 `channelinfo Pwr=0/0`）
- `ICapCmdUnSolicitRawDataProc = NULL`
- `ICapGetIQData = NULL`
- `ICapEventRawDataHandler = NULL`
- `get_tid_sn = NULL`（与 mt7990 不同，mt7990 有 `mt7990_get_uwtbl_sn`）

### 1.2 arch_ops（`RTMP_ARCH_OP`）

- **初始化**：`mt7992_archOp_init()`，行 13304–13466
- **成员数**：约 70+ 个
- **功能分组**：

| 分组 | 说明 |
|------|------|
| 信道/CCA | `archGetChBusyCnt=MtAsicGetChBusyCntByFw`、`archGetCCACnt`、`archRcpiReset=NULL` |
| ASIC 基本操作 | `show_mac_info`、`get_wtbl_entry234`、`init_wtbl`、`archAutoFallbackInit=NULL` |
| MAC/PHY 配置 | `archUpdateProtect`、`archUpdateRtsThld`、`archSwitchChannel`、`archSetRDG=NULL` |
| STA 记录 | `archSetDevMac`、`archSetBssid`、`archSetStaRec`、`archSetWdevIfAddr` |
| MBSS / 扩展 | `archSetMbssHwCRSetting`、`archSetExtTTTTHwCRSetting`、`archSetExtMbssEnableCR` |
| WCID/密钥 | `archDelWcidTab`、`archSetWcid4Addr_HdrTrans`、`archAddRemoveKeyTab` |
| Beacon | `archUpdateBeacon=MtUpdateBcnToMcuV2`（或 `MtUpdateBcnToMcu` 在 `#else` 分支）|
| TSF/定时器 | `archGetTsfTime`、`archGetTsfDiffTime`、`archSetPreTbtt=NULL`、`archSetGPTimer` |
| WMM/EDCA | `archSetWmmParam`、`archUniCmdSetWmmParam`、`archSetEdcaParm`、`archUniCmdSetEdcaParm`、`archSetSlotTime`、`archUniCmdSetSlotTime` |
| 速率/MCS | `archGetTxTsc`、`archGetRxStat`、`get_nsts_by_mcs`、`tx_rate_to_tmi_rate`、`update_raw_counters` |
| 数据路径 | `archSetMacTxRx`、`archSetMacMaxLen=NULL`、`archSetTxStream=NULL`、`rxv_handler`、`rx_event_handler`、`trans_rxd_into_rxblk` |
| 组播 | `archMcastEntryInsert/Delete`——两个条件分支：`#ifdef WIFI_UNIFIED_COMMAND` 用 `MulticastFilterTableInsertEntry`，否则用 `HW_WA_MCAST_ENTRY_ADD` |
| SER/恢复 | `wf_subsys_reset=mt7992_wf_subsys_reset`、`heart_beat_check=mt7992_heart_beat_check`、`ser_handler=hwifi_ser_handler`（`#ifdef ERR_RECOVERY`）|
| TX 路径 | `hw_tx=hwifi_tx_data`、`mlme_hw_tx=hwifi_tx_mgmt`（`#ifdef HW_OFFLOAD_SUPPORT`）|
| 功率控制 | `arch_txpower_boost/ctrl/info_V2/profile`、`arch_txpower_all_rate_info`、`arch_txpower_sku_cfg_para` |
| EMLSR/MLO | `archUpdateEMLOp`、`archReqAt2lmRes`、`archReqNt2lm`、`archReqReconfigRmLink`、`archSetReconfigTmr`、`archUpdateEmlsrMgmt` |
| 统计 | `arch_get_mib_txrx_cnts`、`arch_get_all_rate_cnts`、`arch_get_stbc_cnts`、`arch_get_gi_cnts`（`#ifdef TXRX_STAT_SUPPORT`）|

**关键发现——值为 NULL 的成员**：
- `archRcpiReset = NULL`
- `archAutoFallbackInit = NULL`
- `archSetRDG = NULL`
- `archSetPreTbtt = NULL`
- `archSetMacMaxLen = NULL`
- `archSetTxStream = NULL`

### 1.3 bus_info

- **定义**：`mt7992_bus_info`，行 11471
- **类型**：静态数据（无函数指针初始化步骤）
- **成员**：`bus2chip=mt7992_mac_cr_range`、`max_static_map_addr=0x001c0000`、L1/L2 重映射地址/掩码/移位等

### 1.4 MT7992 vs MT7990 ops 差异表

| 差异点 | mt7992 | mt7990 |
|--------|--------|--------|
| `chip_op->get_tid_sn` | **NULL** | `mt7990_get_uwtbl_sn` |
| `chip_op->set_rro_rss_map` | `mt7992_set_rro_rss_map` | **NULL** |
| `chip_op->read_channel_stat_registers` | `mt7922_read_channel_stat_registers` | 不存在 |
| `chip_op->determine_mlo_type` | 不存在 | `mt7990_determine_mtk_mlo_type`（或 NULL） |
| `chip_op->determine_mlo_allow` | 不存在 | `mt7990_determine_mtk_mlo_allow`（或 NULL） |
| `chip_op->get_efuse_free_blk_bnum_v2` | 不存在（使用 `_bnum`） | 存在 |
| `chip_op->get_sku_decision` | 不存在（使用局部 `mt7992_get_sku_decision()`） | 存在 |
| `chip_op->get_testmode_chip_info` | `mt7992_testmode_get_chip_info` | 不存在 |
| `chip_op->set_ack_timeout_mode_byband` | 存在 | 存在（相同实现） |
| `chip_op->chip_extra_action` | `mt7992_extra_action` | `mt7990_extra_action` |
| arch_ops 大体一致 | 几乎相同函数指针 | 几乎相同函数指针 |

**核心差异**：
1. mt7992 **明确不支持 MLO**——`get_tid_sn=NULL` 且没有 `determine_mlo_type/allow`
2. mt7992 **支持 RRO RSS map 配置**（set_rro_rss_map 有具体实现），mt7990 设为 NULL
3. mt7992 有额外的 `read_channel_stat_registers` 引用到 `mt7922_read_channel_stat_registers`

---

## 二、SER（系统错误恢复）处理路径

SER 处理分为两层：芯片内部检测（本文件）和主 CPU 侧处理（`warp_ser.c`/`hwifi_ser_handler`）。

### 2.1 芯片 SER 检测机制

#### mt7992_wf_subsys_reset（行 11146）
- **类型**：SER 路径 / 芯片重置
- **调用者**：`arch_ops->wf_subsys_reset`，由 `wf_reset_thread` 或其他恢复路径调用
- **条件编译**：`#ifdef WF_RESET_SUPPORT`
- **功能**：调用 `asic_ser_handler(pAd, SER_ACTION_HW_RESET, 0)` 触发硬件复位
- **正常路径**：直接向 MCU 发送硬件复位命令
- **异常路径**：无返回值检查

#### mt7992_heart_beat_check（行 11151）
- **类型**：SER 路径 / 心搏检测
- **调用者**：`arch_ops->heart_beat_check`，由定时器定期调用
- **条件编译**：`#ifdef WF_RESET_SUPPORT`
- **功能**：监控 MCU 命令 ring（`WF_WFDMA_MEM_DMA_WPDMA_RX_RING1_CTRL0`）的消费情况，检测 MCU 是否 hang

**心搏检测的决策逻辑**：
1. 检查 `PD_GET_WF_CMD_TIMEOUT_COUNT` > 0（是否有命令超时）
2. 读取 RX_RING1 的 cnt/cidx/didx 计算 `queue_cnt`
3. 如果 `queue_cnt == cnt-1` 且超时计数 > `WM_HANG_COUNT_CHECK`（1），且连续多次 cidx/didx 不变
4. 且 `WF_RESET_IN_PROGRESS == FALSE`
5. → 触发 `RTCMDUp(&pAd->physical_dev->wf_reset_thread)` 启动恢复线程

**参数**：
- `HEART_BEAT_CHECK_PERIOD = 20`（检查周期）
- `WM_TIMEOUT_COUNT_CHECK = 1`
- `WM_HANG_COUNT_CHECK = 1`

#### mt7992_dump_ser_stat（行 6325）
- **类型**：SER 路径 / 调试
- **条件编译**：`#ifdef ERR_RECOVERY`
- **功能**：打印 SER 状态统计（调用 `Show_MibBucket_Proc` 显示 MIB 桶信息）
- **注册**：`chip_op->dump_ser_stat = mt7992_dump_ser_stat`（行 13239）

### 2.2 SER 状态机

本文件未定义 SER 状态机——SER 状态机在 `warp_ser.c`（主 CPU 侧）。芯片侧只提供：
1. **检测机制**：`heart_beat_check` 检测 MCU 命令超时 → 触发复位线程
2. **触发入口**：`wf_subsys_reset` → `asic_ser_handler(SER_ACTION_HW_RESET)`

`hwifi_ser_handler`（`#ifdef ERR_RECOVERY`，行 13427）是主 CPU SER 处理入口，定义在 `hwifi` 层。

### 2.3 芯片 SER 触发后通知主 CPU 的路径

```
MCU hang (命令 ring 不消费)
  → heart_beat_check 检测到超时
  → wf_reset_thread 启动
  → wf_subsys_reset() → asic_ser_handler(SER_ACTION_HW_RESET)
  → MCU 复位完成
  → 主 CPU 侧 warp_ser.c 处理后续恢复
```

### 2.4 MT7992 vs MT7990 SER 差异

| 维度 | mt7992 | mt7990 |
|------|--------|--------|
| `wf_subsys_reset` | `mt7992_wf_subsys_reset` 行 11146 | `mt7990_wf_subsys_reset` |
| `heart_beat_check` | `mt7992_heart_beat_check` 行 11151 | `mt7990_heart_beat_check` |
| `dump_ser_stat` | `mt7992_dump_ser_stat` 行 6325 | `mt7990_dump_ser_stat` |
| `ser_handler` 注册 | 相同（都是 `hwifi_ser_handler`） | 相同 |
| 实现逻辑 | 基本相同（ring 超时检测 + wf_reset_thread） | 基本相同 |

---

## 三、数据路径配置

### 3.1 Ring/DMA 参数

在 `mt7992_chipCap_init()`（行 11491）和 `mt7992_chipCap_post_init()`（行 11866）：

| 参数 | 值 | 行号 |
|------|-----|------|
| `TXWISize` | `LMAC_TXD_MAX_SIZE`（`sizeof(struct txd_l)`） | 11494 |
| `RXWISize` | 28 | 11495 |
| `tx_hw_hdr_len` | = TXWISize | 11496 |
| `rx_hw_hdr_len` | 0x60 | 11497 |
| `tx_ring_size` | 1024 | 11498 |
| `token_tx_cnt` | 8192 | 11500 |
| `band0_token_cnt` | 2048 | 11501 |
| `low_water_mark` | 5 | 11502 |
| `hw_tx_token_cnt` | 7168 | 11503 |
| `token_rx_cnt` | 7168 | 11504 |
| `multi_token_ques_per_band` | FALSE | 11505 |
| `rx_qm` | `GENERIC_QM` | 11669 |
| `qm_tm` | `TASKLET_METHOD` | 11670 |
| `hif_tm` | `TASKLET_METHOD` | 11671 |
| `RxSwRpsEnable` | TRUE（当 rx_qm=GENERIC_QM & qm_tm=TASKLET_METHOD） | 11675 |
| `RxSwRpsTpThreshold` | 600（Mbps） | 11676 |
| `sw_rps_tp_thd_dl` | 1500 | 11677 |
| `RxSwRpsCpu` | 2 | 11678 |
| `PDA_PORT` | 0xf800 | 11660 |
| `sizeof_rxd_grp0` | `sizeof(struct bmac_rxd_grp_0)` | 11845 |
| `fid_shift` | 15 | 11846 |
| `fid_invalid_id` | `UMAC_FID_1FFF_FAULT` | 11847 |
| `hw_band_num` | `CFG_WIFI_MT7992_BAND_NUM` | 11848 |

### 3.2 TX/RX 中断向量

定义在文件头部（行 52–96），区分了 `HW_TX_BYPASS_WA` 条件：

**TX Done 中断向量**（`HOST_DMA0_INT_STA_TX_DONE`）：
- 非 bypass 模式：tx_done_int_sts_0~4 + 16~17（6 个 ring）
- bypass 模式：tx_done_int_sts_16~20（5 个 ring）

**RX 数据完成中断**（`HOST_DMA0_INT_STA_RX_DATA_DONE`）：
- rx_done_int_sts_4~5

**RX 事件完成中断**（`HOST_DMA0_INT_STA_RX_EVENT_DONE`）：
- 非 bypass 模式：rx_done_int_sts_0~6~7
- bypass 模式：rx_done_int_sts_0~1~2~3

### 3.3 WED/WDMA 交互配置

- 行 52：`/* MT7992 TODO: to support wed or not? */`——WED 支持仍为待定状态
- 行 13409：`#ifdef WFDMA_WED_COMPATIBLE` 包裹 `arch_ops->asic_wa_update = mtf_wa_cpu_update`
- 没有看到 WED 专用的 ring 配置或 WED DMA 通道配置

### 3.4 PCIe DMA 配置

- **PCI 地址映射**：`mt7992_mac_cr_range[]`（行 241），定义了完整的 PCIe 地址映射表
- **关键映射**：
  - `WFDMA_0 (PCIE0 MCU DMA0)`: 0x54000000, 范围 0x2000
  - `WFDMA_1 (PCIE0 MCU DMA1)`: 0x55000000, 范围 0x3000
  - `WFDMA PCIE1 MCU DMA0 (MEM_DMA)`: 0x58000000, 范围 0x6000
  - `WF_LMAC_TOP BN0 (WF_DMA)`: 0x820e7000
  - `WF_LMAC_TOP BN1 (WF_DMA)`: 0x820f7000
  - `CONN_INFRA, wfdma`: 0x7c020000

### 3.5 RRO（接收重排序）配置

- `chip_cap->step_one_timeout = RRO_STEP_ONE_TIMEOUT_V2`（行 11853）
- `chip_cap->flush_all_timeout = RRO_FLUSH_ALL_TIMEOUT_V2`（行 11854）
- `rss_map.map0 = RRO_RSS_MAP_4RING`（行 11859）
- `rss_map.map1 = RRO_RSS_MAP_4RING`（行 11860）
- `mt7992_set_rro_timeout()`（行 12218）：通过 `uni_cmd_rro_flush_timeout` 设置 RRO 超时
- `mt7992_set_rro_rss_map()`（行 12236）：通过 `uni_cmd_rro_rss_map` 设置 RSS 映射（**mt7990 此函数为 NULL**）

### 3.6 数据路径异常处理

- **ICV 错误处理**：`mt7992_extra_action()`（行 12013）处理 `CHIP_EXTRA_ACTION_ICV_ERROR`，重置 RRO entry
- **rxv_dump_ctrl ring overflow**：行 2560-2562 处理 RXV dump ring index 溢出
- **DMA coherent 中断**：`tx_coherent_int_sts` 和 `rx_coherent_int_sts` 掩码定义（行 58-60）

---

## 四、芯片特有功能

### 4.1 SKU 体系

**SKU 定义**（`include/chip/mt7992.h`）：

| SKU | 值 | 说明 |
|------|------|------|
| `MT7992_SKU_INVALID` | 0x0 | 无效 |
| `MT7992_SKU_BE7200_MT7975_MT7979` | 0x1 | **本设备使用** |
| `MT7992_SKU_BE6500_MT7978_MT7979` | 0x2 | |
| `MT7992_SKU_BE7200_MT7976G_MT7977` | 0x4 | |
| `MT7992_SKU_BE7200_MT7975_MT7977` | 0x5 | |
| `MT7992_SKU_BE5040_MT7976C` | 0x6 | |
| `MT7992_SKU_BE5040_MT7976DA` | 0x8 | |

**`mt7992_get_sku_decision()`（行 817）** 被强制写死为：
```
UINT32 sku_type = MT7992_SKU_BE7200_MT7975_MT7979;
MTWF_PRINT("SKU: #1.MT7992-BE7200-7975-7979 (forced for TL-7DR7230 v2)", sku_type);
```
——不读取 EEPROM/efuse 来判断 SKU，直接硬编码。注释明确写了"forced for TL-7DR7230 v2"。

### 4.2 6GHz 支持

- `#if defined(CONFIG_6G_SUPPORT) && defined(MT7992_SKU_BE3600SDB)`（行 11415、11650）
- MT7992_SKU_BE3600SDB 是一个编译时宏，**不在 7 个运行时 SKU 中**
- 本设备（TL-7DR7230 v2）的 SKU 是 BE7200_MT7975_MT7979，**不使用** 6GHz SDB 路径

### 4.3 校准和预校准数据

- `PRE_CAL_MT7992_SUPPORT`：大量校准数据尺寸定义（行 11768–11839）
- 三频段独立校准数据：
  - 2.4G（G 频段）：`per_ch_2g_num = MT7992_PER_CH_G_BW20_SIZE`
  - 5G（A5 频段）：`per_ch_5g_num = MT7992_PER_CH_A5_BW20_BW80_BW160_SIZE`
  - 6G（A6 频段）：`per_ch_6g_num = MT7992_PER_CH_A6_BW20_BW80_BW160_SIZE`
- DPD & Flatness 校准数据大小：折合总计约 **160KB+**

### 4.4 功率控制

- `txpower_type = TX_POWER_TYPE_V1`（行 11754）
- 多种 SKU 表的长度定义（行 11748–11751）
- `tx_power_boost_ver = 2`（行 11851）
- `arch_ops->arch_txpower_boost = mtb_txpower_boost_v2`
- `arch_ops->arch_txpower_boost_ctrl = mtb_txpower_boost_ctrl_v2`

### 4.5 条件编译关键宏

| 宏 | 行号 | 用途 |
|---|------|------|
| `#ifdef MT7992` | 14 | 文件整体条件 |
| `#ifdef PRE_CAL_MT7992_SUPPORT` | 362, 536, 725, 3210, 3590 | 预校准数据 |
| `#ifdef DBDC_MODE` | 3344, 3416, 3491, 3549, 3559 | DBDC 双频模式 |
| `#ifdef ERR_RECOVERY` | 6322, 13238, 13426 | SER 恢复 |
| `#ifdef WF_RESET_SUPPORT` | 11145, 11200 | 芯片复位 |
| `#ifdef WFDMA_WED_COMPATIBLE` | 13409 | WED 兼容 |
| `#ifdef HW_TX_BYPASS_WA` | 61, 70, 81, 11507, 11615 | 硬件 TX bypass |
| `#ifdef DOT11_EHT_BE` | 708, 1272, 4528, 4606, 4718, 4791, 4829, 5334, 11555, 11571 | EHT（WiFi 7）支持 |
| `#ifdef CONFIG_6G_SUPPORT` | 11415, 11650 | 6GHz 支持 |
| `#ifdef WIFI_UNIFIED_COMMAND` | 729, 10385, 10517, 10572, 10888 | 统一命令模式 |
| `#if defined(MT7992_SKU_BE3600SDB)` | 3853 | BE3600 SDB SKU（编译时） |
| `#ifdef SMART_CARRIER_SENSE_SUPPORT` | 10932 | 智能载波侦听 |
| `#ifdef CFG_SUPPORT_FALCON_MURU` | 6352 | Falcon MURU |
| `#ifdef RTMP_MAC_PCI` | 11472 | PCIe 接口 |

### 4.6 EEPROM/Efuse 配置

| 参数 | 值 | 行号 |
|------|-----|------|
| `EFUSE_USAGE_MAP_START` | 0x1e0 | 11593 |
| `EFUSE_USAGE_MAP_END` | 0x1ff | 11594 |
| `EFUSE_USAGE_MAP_SIZE` | 30 | 11595 |
| `EFUSE_RESERVED_SIZE` | 29 | 11596 |
| `efuse_content_start` | 0x0 | 11598 |
| `efuse_content_end` | 0xdff | 11599 |
| `efuse_free_block_ver` | `EFUSE_FREE_BLOCK_FORMAT_V2` | 11603 |
| `efuse_total_bank_num` | 17 | 11604 |
| `ddie_lvts_num` | 4 | 11605 |

---

## 五、关键常量

### 5.1 芯片特定常量

| 常量 | 值 | 位置 |
|------|-----|------|
| `MT7992_WIFI_RAM_BAND_NUM` | 2 | 行 45 |
| `MT7992_MAX_TRANSMITTED_NUM` | 16 | 行 47 |
| `MT7992_TRANSMITTED_BSS_BITMAP` | 0x0000FFFF | 行 48 |
| `MT7992_MAX_BFEE_SS` | 4 | 行 515 |
| `LMAC_TXD_MAX_SIZE` | `sizeof(struct txd_l)` | 行 6349 |
| `CT_PARSE_PAYLOAD_LEN` | 72 | 行 6350 |

### 5.2 IBF 相位 EEPROM 地址（行 5860–5873）

IBF 相位校准数据在 EEPROM 中的布局（13 个组 G0-G12），起始地址 0xC00。

### 5.3 MCU 和固件参数

| 参数 | 值 | 行号 |
|------|-----|------|
| `MCUType` | `ANDES \| CR4` | 11580 |
| `need_load_patch` | `BIT(WM_CPU)`（非 bypass）或 0 | 11611–11614 |
| `need_load_fw` | `BIT(WM_CPU) \| BIT(WA_CPU)`（非 bypass）| 11616–11618 |
| `load_patch_flow` | `PATCH_FLOW_V1` | 11620 |
| `load_fw_flow` | `FW_FLOW_V1` | 11621 |
| `patch_format` | `PATCH_FORMAT_V2` | 11622 |
| `fw_format` | `FW_FORMAT_V3` | 11623 |
| `rom_patch_offset` | `MT7992_ROM_PATCH_START_ADDRESS` | 11626 |
| `cmd_header_len` | `sizeof(FW_TXD) + sizeof(struct bmac_txd)` | 11627 |

### 5.4 EHT（WiFi 7）相关

| 参数 | 值 | 行号 |
|------|-----|------|
| `MAC_CAP_BA_1024` | 1024 位 BA bitmap | 11555–11557 |
| `PHY_CAP_EHT` | 启用 | 11571–11574 |
| `PHY_CAP_BW320` | 320MHz 带宽 | 11571–11574 |
| `max_ampdu_len_exp (HE)` | 3 | 11644 |
| `max_mpdu_len (EHT)` | `MPDU_11454_OCTETS`（通过 VHT） | 11640 |
| `vht_max_ampdu_len_exp` | 7 | 11641 |

---

## 六、初始化流程概览

```
mt7992_init_default(ph_dev)  ← 行 13518
  └─ mt7992_chipCap_init()  ← 设置 chip_cap 所有参数

mt7992_init(pAd)             ← 行 13479（芯片驱动主入口）
  ├─ mt7992_mcs_nss_cap_init()
  ├─ mt7992_chipOp_init()    ← 注册 chip_op 函数指针
  ├─ hc_register_chip_ops()  ← 向框架注册 chip_op
  ├─ mt7992_archOp_init()    ← 注册 arch_ops 函数指针
  ├─ mt7992_chip_dbg_init()
  ├─ mt7992_hif_ctrl_init()  ← 空函数
  ├─ mt_phy_probe()
  ├─ mt7992_chipCap_post_init()  ← fASIC_CAP_ADDBA_HW_SSN
  ├─ mt7992_chipOp_post_init()   ← 空函数
  ├─ RTMP_DRS_ALG_INIT()
  ├─ SKU decision → BW80 Dedicated ZW Support
  └─ VOW GEN = VOW_GEN_BESRA
```

---

## 七、与 MT7990 的关键差异总结

1. **MLO 支持**：mt7992 **不**支持 MLO（`get_tid_sn=NULL`，无 `determine_mlo_type`），mt7990 支持
2. **RRO RSS map**：mt7992 有完整实现，mt7990 设为 NULL
3. **`read_channel_stat_registers`**：mt7992 引用 mt7922 的实现，mt7990 没有
4. **SKU 决策**：mt7992 硬编码为 BE7200-7975-7979，mt7990 从 EEPROM 读取
5. **`get_testmode_chip_info`**：mt7992 特有，返回 band_used_num=2、芯片 ID 等
6. **`get_efuse_free_blk_bnum`**：mt7992 用 V1 版本，mt7990 用 V2
7. **共用的函数指针**：约 85% 的 chip_op 和 95% 的 arch_ops 指向相同实现（BBPInit、init_mac_cr、hwifi_tx_data 等共享函数）
8. **EEPROM 常量差异**：mt7992 的 efuse 映射地址、校准尺寸等与 mt7990 不同
9. **无法通过运行时 SKU 判断 BE3600SDB**：BE3600SDB 是编译时宏，不是运行时 SKU

---

*本报告基于 mt7992.c 行级分析，对照 mt7990.c 差异后编写。分析范围覆盖 ops 表、SER 路径、数据路径配置、芯片特有功能和关键常量。*
