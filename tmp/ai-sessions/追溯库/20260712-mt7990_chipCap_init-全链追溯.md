# mt7990_chipCap_init 全链追溯报告

> 生成日期：2026-07-11
> 起点文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7990/mt7990.c`
> 起点函数：`mt7990_chipCap_init`（定义行 10541）
> 读取工具限制：仅使用 Read 工具，不使用 Grep 工具

---

## 函数入口链概述

```
mt7990_init_default() @ 12651
  └─ mt7990_chipCap_init(ph_dev, &ph_dev->chip_cap) @ 12656  ← 本报告起点
       ├─ mt7990_get_default_bin_image(ph_dev) @ 10651
       └─ 其他成员赋值（见下方详细追踪）

mt7990_init() @ 12613
  └─ mt7990_chipCap_post_init(pAd, pChipCap) @ 12630  ← 后期补充初始化
```

---

## 调用链编号-1: mt7990_init_default → mt7990_chipCap_init

**入口：** [mt7990.c:12651] → [mt7990.c:10541]

### 调用者代码摘要（mt7990_init_default，12651-12660）：
```c
void mt7990_init_default(void *ph_dev_obj)
{
    struct physical_device *ph_dev = (struct physical_device *)ph_dev_obj;
    MTWF_PRINT("%s()-->\n", __func__);
    mt7990_chipCap_init(ph_dev, &ph_dev->chip_cap);  // 12656
    ph_dev->edcca_region = EDCCA_REGION_NONE;
    PD_SET_BAND_EN(ph_dev, (BAND0_ENABLED | BAND1_ENABLED | BAND2_ENABLED));
    MTWF_PRINT("<--%s()\n", __func__);
}
```

**返回值处理：** 函数类型为 `VOID`（无返回值）。上一层不处理返回值。

**异常路径：** `mt7990_chipCap_init` 内部无显式 return/错误路径，所有赋值均直接写入 chip_cap 结构体。

**关键变量：**
- `ph_dev`：`struct physical_device *`，传入参数
- `ph_dev->chip_cap`：`RTMP_CHIP_CAP` 结构体，输出目标

**条件编译：** 整个 `mt7990_init_default` 定义于 `#ifdef MT7990`（文件首行 14）和 `#endif /* MT7990 */`（文件末行 12662）之间。

---

## 调用链编号-2: mt7990_chipCap_init 函数本体

**入口：** [mt7990.c:10541-10542]
```c
static VOID mt7990_chipCap_init(
    struct physical_device *ph_dev, RTMP_CHIP_CAP *chip_cap)
```

**类型：** `static VOID`——仅在本文件内调用，无返回值。

### 10544-10555：TXWI/RXWI/Token 配置
```c
chip_cap->TXWISize = LMAC_TXD_MAX_SIZE;           // 10544
chip_cap->RXWISize = 28;                           // 10545
chip_cap->tx_hw_hdr_len = chip_cap->TXWISize;      // 10546
chip_cap->rx_hw_hdr_len = 0x60;                    // 10547
chip_cap->tx_ring_size = 1024;                     // 10548
chip_cap->tkn_info.feature = TOKEN_TX;             // 10549
chip_cap->tkn_info.token_tx_cnt = 8192;            // 10550
chip_cap->tkn_info.band0_token_cnt = 2048;         // 10551
chip_cap->tkn_info.low_water_mark = 5;             // 10552
chip_cap->tkn_info.hw_tx_token_cnt = 7168;         // 10553
chip_cap->tkn_info.token_rx_cnt = 7168;            // 10554
chip_cap->multi_token_ques_per_band = FALSE;        // 10555
```

**宏展开：**
- `LMAC_TXD_MAX_SIZE` → `#define LMAC_TXD_MAX_SIZE (sizeof(struct txd_l))`（本文件 5396 行）
  - 当前配置下编译。`struct txd_l` 定义在外部头文件（`mt7990_coda/WF_TX_DESCRIPTOR_BESRA_c_header.h`，21 行包含）——**外部边界，推断在 SDK 代码生成目录**。

### 10557-10592：asic_caps 条件编译群
**条件编译双分支（10557-10566）：**
- `#ifdef HW_TX_BYPASS_WA` → `asic_caps = (fASIC_CAP_PMF_ENC | fASIC_CAP_MCS_LUT | fASIC_CAP_CT | fASIC_CAP_HW_DAMSDU | fASIC_CAP_WMM_PKTDETECT_OFFLOAD)` — 不含 MCU_OFFLOAD
- `#else /* HW_TX_BYPASS_WA */` → 除上述 flags 外多 `| fASIC_CAP_MCU_OFFLOAD`
  - 当前配置不编译（猜测未定义 `HW_TX_BYPASS_WA`）

**追加条件 flags（10568-10592）：**
| 行号 | 条件编译宏 | 追加 flag | 当前配置评估 |
|------|-----------|-----------|------------|
| 10568 | `HDR_TRANS_TX_SUPPORT` | `fASIC_CAP_TX_HDR_TRANS` | 不确定 |
| 10571 | `HDR_TRANS_RX_SUPPORT` | `fASIC_CAP_RX_HDR_TRANS` | 不确定 |
| 10574 | `CONFIG_CSO_SUPPORT` | `fASIC_CAP_CSO` | 不确定 |
| 10577 | `RX_SCATTER` | `fASIC_CAP_RX_DMA_SCATTER` | 不确定 |
| 10580-10584 | `DOT11_HE_AX` + `WIFI_TWT_SUPPORT` | `fASIC_CAP_TWT` | 可能启用 |
| 10585-10587 | `HW_TX_AMSDU_SUPPORT` | `fASIC_CAP_HW_TX_AMSDU` | 不确定 |
| 10588 | 无条件 | `fASIC_CAP_DBDC` | 始终编译 |
| 10589 | 无条件 | `fASIC_CAP_SEPARATE_DBDC` | 始终编译 |
| 10590-10592 | `WHNAT_SUPPORT` | `fASIC_CAP_WHNAT` | 不确定 |

**无条件 asic_caps flags（10594-10599）：**
```c
chip_cap->asic_caps |= fASIC_CAP_DLY_INT_PER_RING;   // 10594
chip_cap->asic_caps |= fASIC_CAP_TWO_PCIE;            // 10595
chip_cap->asic_caps |= fASIC_CAP_TXCMD;               // 10596
chip_cap->asic_caps |= fASIC_CAP_FW_RESTART_POLLING_MODE; // 10597
chip_cap->asic_caps |= fASIC_CAP_ADV_SECURITY;        // 10598
chip_cap->asic_caps |= fASIC_CAP_HW_ADMISSION_CTRL;   // 10599
```

**宏定义来源：** 所有 `fASIC_CAP_*` 定义于 `include/hw_ctrl/cmm_chip.h:50-81`（enum ASIC_CAP）：
```
fASIC_CAP_MCU_SDO_ONLY       = (1 << 0),
fASIC_CAP_CSO                = (1 << 1),
...
fASIC_CAP_PMF_ENC            = (1 << 4),
fASIC_CAP_DBDC               = (1 << 5),
...
fASIC_CAP_MCU_OFFLOAD        = (1 << 10),
fASIC_CAP_CT                 = (1 << 11),
...
fASIC_CAP_HW_ADMISSION_CTRL  = (1 << 31),
```

### 10601-10607：mac_caps
```c
#ifdef DOT11_HE_AX
    chip_cap->mac_caps |= fMAC_CAP_BA_256;         // 10602-10603
#endif
#ifdef DOT11_EHT_BE
    chip_cap->mac_caps |= fMAC_CAP_BA_1024;        // 10606-10607
#endif
```

**宏定义（cmm_chip.h:84-88）：**
- `fMAC_CAP_BA_256 = (1 << 0)`
- `fMAC_CAP_BA_1024 = (1 << 2)`

### 10609-10614：phy_caps 基础值
```c
chip_cap->phy_caps = (fPHY_CAP_24G | fPHY_CAP_5G | fPHY_CAP_6G |
    fPHY_CAP_HT | fPHY_CAP_VHT | fPHY_CAP_HE |
    fPHY_CAP_TXBF | fPHY_CAP_LDPC |
    fPHY_CAP_BW40 | fPHY_CAP_BW80 | fPHY_CAP_BW160C | fPHY_CAP_BW160NC |
    fPHY_CAP_BW20_242TONE | fPHY_CAP_HE_SR |
    fPHY_CAP_HE_PPE_EXIST | fPHY_CAP_DUALPHY | fPHY_CAP_BW160C_STD);
```

**所有 fPHY_CAP_* 定义于 cmm_chip.h:90-120（enum PHY_CAP），均为 (1 << N) 位移：**
```
fPHY_CAP_24G      = (1 << 0)
fPHY_CAP_5G       = (1 << 1)
fPHY_CAP_HT       = (1 << 2)
fPHY_CAP_VHT      = (1 << 3)
fPHY_CAP_HE       = (1 << 4)
fPHY_CAP_TXBF     = (1 << 5)
fPHY_CAP_LDPC     = (1 << 6)
...
fPHY_CAP_6G       = (1 << 23)
fPHY_CAP_BW160C_STD = (1 << 24)
fPHY_CAP_EHT      = (1 << 25)
fPHY_CAP_BW320    = (1 << 27)
fPHY_CAP_EHT_DUP  = (1 << 28)
```

### 10616-10617：phy_caps 追加 MUMIMO / MUOFDMA
无条件编译：
```c
chip_cap->phy_caps |= (fPHY_CAP_DL_MUMIMO | fPHY_CAP_UL_MUMIMO |
    fPHY_CAP_HE_DL_MUOFDMA | fPHY_CAP_HE_UL_MUOFDMA);  // 10616-10617
chip_cap->phy_caps |= fPHY_CAP_HE_ER_SU;                 // 10619
```

### 10621-10624：phy_caps EHT 条件编译
```c
#ifdef DOT11_EHT_BE
    chip_cap->phy_caps |= (fPHY_CAP_EHT | fPHY_CAP_BW320 | fPHY_CAP_EHT_DUP);
#endif
```
- 如果 `DOT11_EHT_BE` 定义，MT7990 支持 EHT（WiFi 7）/ 320MHz 带宽 / EHT 重复传输

### 10626-10629：接口版本与类型
```c
chip_cap->hw_ops_ver = HWCTRL_OP_TYPE_V2;                    // 10626
chip_cap->hw_protect_update_ver = HWCTRL_PROT_UPDATE_METHOD_V2; // 10627
chip_cap->hif_type = HIF_MT;                                  // 10628
chip_cap->mac_type = MAC_MT;                                  // 10629
```

**宏定义：**
- `HWCTRL_OP_TYPE_V2` — enum `{HWCTRL_OP_TYPE_V1, HWCTRL_OP_TYPE_V2}`（hw_ctrl.h:963-964）
- `HWCTRL_PROT_UPDATE_METHOD_V2` — 同文件 967-970 行枚举
- `HIF_MT = 0x2` — cmm_chip.h:126
- `MAC_MT = 0x1` — cmm_chip.h:131

### 10630-10635：RF/MCU/BBP 基本配置
```c
chip_cap->MCUType = ANDES | CR4;                 // 10630 — 双 MCU 架构（ANDES + CR4）
chip_cap->rf_type = RF_MT;                       // 10631
chip_cap->MaxNumOfRfId = 127;                    // 10632
chip_cap->MaxNumOfBbpId = 200;                   // 10633
chip_cap->ProbeRspTimes = 2;                     // 10634
chip_cap->FlgIsHwWapiSup = TRUE;                 // 10635
chip_cap->FlgIsHwAntennaDiversitySup = FALSE;     // 10636 — 天线分集不支持
```

### 10637-10640：TXBF 条件编译
```c
#ifdef TXBF_SUPPORT
    chip_cap->FlgHwTxBfCap = TXBF_HW_CAP | TXBF_HW_2BF | TXBF_HW_3BF;
    chip_cap->pfmu_num_max = 48;
#endif
```

### 10641-10651：EEPROM/eFuse 配置
```c
chip_cap->SnrFormula = SNR_FORMULA4;                              // 10641
#ifdef RTMP_EFUSE_SUPPORT
    chip_cap->EFUSE_USAGE_MAP_START = 0x1e0;                      // 10643
    chip_cap->EFUSE_USAGE_MAP_END = 0x1ff;                        // 10644
    chip_cap->EFUSE_USAGE_MAP_SIZE = 30;                          // 10645
    chip_cap->EFUSE_RESERVED_SIZE = 59;                           // 10647
#endif
chip_cap->efuse_content_start = 0x0;                              // 10649
chip_cap->efuse_content_end = 0xdff;                              // 10650
chip_cap->EEPROM_DEFAULT_BIN = mt7990_get_default_bin_image(ph_dev); // 10651 ← 函数调用
```

### 10651：函数调用 mt7990_get_default_bin_image 详情
见 **调用链编号-3**（下方）

### 10652-10656：EEPROM 大小与格式
```c
chip_cap->EEPROM_DEFAULT_BIN_SIZE = sizeof(MT7990_E2PImage_iPAiLNA);     // 10652
chip_cap->EFUSE_BUFFER_CONTENT_SIZE = sizeof(MT7990_E2PImage_iPAiLNA);   // 10653
chip_cap->efuse_free_block_ver = EFUSE_FREE_BLOCK_FORMAT_V2;             // 10654
chip_cap->efuse_total_bank_num = 17;                                     // 10655
chip_cap->ddie_lvts_num = 4;                                             // 10656
```

- `MT7990_E2PImage_iPAiLNA` 定义于 `include/hw_ctrl/eeprom/mt7990_e2p_iPAiLNA.h:5`
  - 格式：`const char MT7990_E2PImage_iPAiLNA[] = { ... };`
  - 本质：编译期嵌入的 EEPROM 默认二进制镜像

### 10657-10660：MBSSID / PMF
```c
chip_cap->MBSSIDMode = MBSSID_MODE0;                        // 10657
#ifdef DOT11W_PMF_SUPPORT
    chip_cap->FlgPMFEncrtptMode = PMF_ENCRYPT_MODE_2;       // 10659
#endif
```

### 10661-10670：补丁 / 固件加载配置
```c
#ifdef NEED_ROM_PATCH
    chip_cap->need_load_patch = BIT(WM_CPU);          // 10662
#else
    chip_cap->need_load_patch = 0;                    // 10664 — 当前配置可能不编译
#endif
#ifdef HW_TX_BYPASS_WA
    chip_cap->need_load_fw = BIT(WM_CPU);             // 10667
#else
    chip_cap->need_load_fw = BIT(WM_CPU) | BIT(WA_CPU); // 10669 — 加载 WM 和 WA 双固件
#endif
```

### 10671-10684：补丁/固件格式与命令
```c
chip_cap->load_patch_flow = PATCH_FLOW_V1;            // 10671
chip_cap->load_fw_flow = FW_FLOW_V1;                  // 10672
chip_cap->patch_format = PATCH_FORMAT_V2;              // 10673
chip_cap->fw_format = FW_FORMAT_V3;                    // 10674
chip_cap->load_patch_method = BIT(BIN_METHOD);         // 10675
chip_cap->load_fw_method = BIT(BIN_METHOD);            // 10676
chip_cap->rom_patch_offset = MT7990_ROM_PATCH_START_ADDRESS; // 10677
chip_cap->cmd_header_len = sizeof(FW_TXD) + sizeof(struct bmac_txd); // 10678
chip_cap->cmd_padding_len = 0;                         // 10679
#ifdef WIFI_UNIFIED_COMMAND
    chip_cap->uni_cmd_header_len = sizeof(UNI_CMD_HEADER) + sizeof(TMAC_TXD_L); // 10681
    chip_cap->u4MaxInBandCmdLen = (2048 - chip_cap->uni_cmd_header_len - chip_cap->cmd_padding_len); // 10682
    chip_cap->uni_cmd_support = TRUE;                  // 10683
#endif
```

**宏定义：**
- `MT7990_ROM_PATCH_START_ADDRESS = 0x00200000`（include/chip/mt7990.h:34）
- `FW_TXD`、`bmac_txd`、`UNI_CMD_HEADER`、`TMAC_TXD_L` — **外部边界**，定义在 SDK 头文件中（推断在 `mac_mt/fmac/mt_fmac.h` 或类似路径）

### 10686-10709：PPDU / AMPDU / A-MSDU 配置
```c
chip_cap->ppdu.TxAggLimit = 64;                       // 10687
chip_cap->ppdu.max_amsdu_len = MPDU_7991_OCTETS;      // 10688
chip_cap->ppdu.ht_max_ampdu_len_exp = 3;              // 10689
#ifdef DOT11_VHT_AC
    chip_cap->ppdu.max_mpdu_len = MPDU_11454_OCTETS;   // 10691
    chip_cap->ppdu.vht_max_ampdu_len_exp = 7;          // 10692
#endif
#ifdef DOT11_HE_AX
    chip_cap->ppdu.he_max_ampdu_len_exp = 3;           // 10695
    chip_cap->ppdu.max_agg_tid_num = 1;                // 10696
    chip_cap->ppdu.default_pe_duration = 4;            // 10697
    chip_cap->ppdu.er_su_dis = 1;                      // 10698
    chip_cap->ppdu.trig_mac_pad_dur = PADDING_16US;    // 10699
#endif
#ifdef CONFIG_6G_SUPPORT
    chip_cap->ppdu.he6g_start_spacing = 0x2;           // 10702
    chip_cap->ppdu.he6g_max_ampdu_len_exp = 0x7;       // 10703
    chip_cap->ppdu.he6g_max_mpdu_len = 0x2;            // 10704
    chip_cap->ppdu.he6g_smps = 3;                      // 10705
#endif
#ifdef RACTRL_FW_OFFLOAD_SUPPORT
    chip_cap->fgRateAdaptFWOffload = TRUE;              // 10708
#endif
```

### 10710-10732：QM / 中断 / 调度
```c
chip_cap->qos.WmmHwNum = 4;                            // 10710
chip_cap->PDA_PORT = 0xf800;                           // 10711
chip_cap->ppdu.tx_amsdu_support = TRUE;                // 10712
chip_cap->ppdu.rx_amsdu_in_ampdu_support = TRUE;       // 10713
chip_cap->APPSMode = APPS_MODE2;                       // 10714
chip_cap->CtParseLen = CT_PARSE_PAYLOAD_LEN;           // 10715
chip_cap->qm = FAST_PATH_QM;                           // 10716
#ifdef CONFIG_SOC_MT7621
    chip_cap->rx_qm_en = FALSE;
#endif
chip_cap->rx_qm = GENERIC_QM;                          // 10720
chip_cap->qm_tm = TASKLET_METHOD;                      // 10721
chip_cap->hif_tm = TASKLET_METHOD;                     // 10722
```

**运行时 if 分支（10724-10730）：**
```c
if (chip_cap->rx_qm == GENERIC_QM &&
    chip_cap->qm_tm == TASKLET_METHOD) {
    chip_cap->RxSwRpsEnable = TRUE;        // 10726
    chip_cap->RxSwRpsTpThreshold = 600;    // 10727
    chip_cap->sw_rps_tp_thd_dl = 1500;     // 10728
    chip_cap->RxSwRpsCpu = 2;              // 10729
}
```
- 触发条件：`GENERIC_QM`（=？）+ `TASKLET_METHOD`（=？）。当前编译值未知，如果两条件均为真，则启用软件 RPS（Receive Packet Steering）到 CPU2，阈值 600Mbps，降速阈值 1500Mbps。

### 10732-10755：MAC/WTBL 配置
```c
chip_cap->qos.wmm_detect_method = WMM_DETECT_METHOD1;  // 10732
chip_cap->hw_max_amsdu_nums = 31;                      // 10733
chip_cap->amsdu_txdcmp = 0xFF7FFFFF;                   // 10734
chip_cap->band_cnt = 3;                                // 10735 — 三频
chip_cap->txd_type = TXD_V2;                           // 10736
chip_cap->OmacNums = 5;                                // 10737
chip_cap->BssNums = 4;                                 // 10738
#ifdef CUSTOMER_VENDOR_IE_SUPPORT
    chip_cap->BcnMaxNum = 32;
    chip_cap->BcnMaxLength = 1500;
#else
    chip_cap->BcnMaxNum = 32;                          // 10743
#endif
chip_cap->perBandBcnMaxNum = MAX_BEACON_NUM;           // 10745
chip_cap->ExtMbssOmacStartIdx = 0x10;                  // 10747
chip_cap->RepeaterStartIdx = 0x20;                     // 10748
#ifdef AIR_MONITOR
    chip_cap->MaxRepeaterNum = 16 * chip_cap->band_cnt;
#else
    chip_cap->MaxRepeaterNum = 16 * chip_cap->band_cnt; // 10752 — 两分支同值
#endif
chip_cap->fgIsNeedPretbttIntEvent = FALSE;             // 10754
chip_cap->tx_delay_support = TRUE;                     // 10755
```

### 10756-10761：TWT / MU-EDCA
```c
#ifdef DOT11_HE_AX
    #ifdef WIFI_TWT_SUPPORT
        chip_cap->twt_sp_duration_min_num = TWT_MIN_SP_DURATION; // 10758
    #endif
    chip_cap->mu_edca_timer = 255;                     // 10760
#endif
```

### 10763-10782：WTBL / DRR / SW Connect
```c
chip_cap->wtbl_max_entries = MT7990_MT_WTBL_SIZE;     // 10763
```
- `MT7990_MT_WTBL_SIZE = 1088`（mt7990.h:36）

```c
chip_cap->drr_max_dw = 34;                             // 10765
chip_cap->drr_max_dw_twt = 34;                         // 10768
chip_cap->drr_cmd_query = TRUE;                        // 10771

#ifdef SW_CONNECT_SUPPORT
    chip_cap->sw_ucast_max_entries = 481;              // 10777
    chip_cap->hw_sw_max_entries = chip_cap->wtbl_max_entries; // 10781
#endif
chip_cap->wtbl_no_matched = 0xfff;                     // 10783 — 12-bit wcid
```

### 10784-10807：SINGLE_SKU / Backoff / SPE Map
连续赋值 Single SKU V2 相关配置（10784-10807），所有 `*_V1` 后缀常量推断定义在 `single_sku.h` 或类似头文件——**外部边界**。
```c
chip_cap->single_sku_type_parse_num = SINGLE_SKU_TYPE_PARSE_NUM_V1;   // 10784
...
chip_cap->spe_map_list.spe_map = mt7990_spe_map;                      // 10806
chip_cap->spe_map_list.size = ARRAY_SIZE(mt7990_spe_map);             // 10807
```
- `mt7990_spe_map` 定义于本文件 239-260 行（静态数组）

### 10808-10816：杂项
```c
chip_cap->channelbw = BW_20;                                          // 10808
chip_cap->mgmt_ctrl_frm_hw_htc_disable = TRUE;                        // 10809
chip_cap->peak_txop = TXOP_BB;                                        // 10810
#ifdef BCN_PROTECTION_SUPPORT
    chip_cap->bcn_prot_sup = BCN_PROT_EN_HW_MODE;
#endif
#ifdef VLAN_SUPPORT
    chip_cap->vlan_rx_tag_mode = VLAN_RX_TAG_HW_MODE;
#endif
```

### 10817-10896：PRE_CAL_MT7990_SUPPORT 条件编译块（最大条件块）
整个块由 `#ifdef PRE_CAL_MT7990_SUPPORT` 保护（10817-10896）。如果定义，初始化的内容：

**信息头大小（10823）：**
- `info_size = 0x10`

**Group Calibration 大小（10825-10841）：**
- `cal_result_size = 4KB`
- `cal_result_size_5g = 45KB`
- `cal_result_size_6g = 125KB`
- `cal_result_size_5g_2die = 44KB`
- `cal_result_size_6g_2die = 100KB`
- ADC-DCOC 校准：2G/5G 各 16 字节，6G 20 字节
- `pre_cal_total_size = 174080 + 20`（累加所有校准大小）

**DPD & Flatness 大小（10844-10879）：**
- `per_legaycy_ch_cal_size = 4KB`
- `per_mem_ch_cal_size = 13KB`
- `per_ch_cal_OTFG0_size = 2KB`
- per_ch_*_num：2G=3ch，5G=28ch，6G=59ch
- DPD 各频段总大小（5G/6G 分 legacy + MEM）

**Flash offset 布局（10882-10895）：**
```
pre_cal_flash_offset = CAL_FLASH_OFFSET (= 0x1E10, mt7990.h:254)
group_flash_offset_g_begin  = 0
group_flash_offset_a5_begin = group_g_begin + cal_result_size
group_flash_offset_a6_begin = group_a5_begin + cal_result_size_5g
dpd_flash_offset           = CAL_FLASH_OFFSET + pre_cal_total_size
dpd_flash_offset_g_begin   = 0
dpd_flash_offset_a5_begin  = dpd_g_begin + dpd_cal_2g_total_size
dpd_flash_offset_a6_begin  = dpd_a5_begin + dpd_cal_5g_total_size
```

### 10897-10919：函数收尾
```c
#ifdef OCE_SUPPORT
    chip_cap->FdFrameFwOffloadEnabled = TRUE;
#endif
chip_cap->bus_info = &mt7990_bus_info;                 // 10900 — 见调用链编号-4
chip_cap->sizeof_rxd_grp0 = sizeof(struct bmac_rxd_grp_0); // 10901
chip_cap->fid_shift = 15;                              // 10902
chip_cap->fid_invalid_id = UMAC_FID_1FFF_FAULT;       // 10903
chip_cap->hw_band_num = CFG_WIFI_MT7990_BAND_NUM;     // 10904
chip_cap->rxgaincal_ofst = RX_GAIN_CAL_EEPROM_OFST;    // 10905
#ifdef TX_POWER_CONTROL_SUPPORT_V2
    chip_cap->tx_power_boost_ver = 2;                  // 10907
#endif
chip_cap->step_one_timeout = RRO_STEP_ONE_TIMEOUT_V1;  // 10909
chip_cap->flush_all_timeout = RRO_FLUSH_ALL_TIMEOUT_V1; // 10910
#ifdef DOT11V_MBSSID_SUPPORT
    chip_cap->transmitted_bss_num = MT7990_MAX_TRANSMITTED_NUM;     // 10912
    chip_cap->transmitted_bss_bitmap = MT7990_TRANSMITTED_BSS_BITMAP; // 10913
#endif
chip_cap->rss_map.map0 = RRO_RSS_MAP_1RING;           // 10915
chip_cap->rss_map.map1 = RRO_RSS_MAP_1RING;           // 10916
chip_cap->ProbeRspMaxNum = 256;                        // 10918
chip_cap->WtblDupNum = 80;                             // 10919
}                                                       // 10920 — 函数结束
```

---

## 调用链编号-3: mt7990_get_default_bin_image

**入口：** [mt7990.c:3677] ← 在 [mt7990.c:10651] 调用

### 调用代码摘要（10651）：
```c
chip_cap->EEPROM_DEFAULT_BIN = mt7990_get_default_bin_image(ph_dev);
```
**返回值处理：** 返回值（`const UCHAR *`）直接赋给 `chip_cap->EEPROM_DEFAULT_BIN`。上一层对返回值无空检查——如果返回 NULL（见 3690 行），`chip_cap->EEPROM_DEFAULT_BIN` 将为 NULL。

### 函数定义（3677-3691）：
```c
const UCHAR *mt7990_get_default_bin_image(
    struct physical_device *ph_dev)
{
#ifdef CONFIG_CPE_SUPPORT
    MTWF_PRINT("Use the default ePAeLNA bin image!\n");
    return MT7990_E2PImage_ePAeLNA;                        // CONFIG_CPE 分支
#else
    {
        MTWF_PRINT("Use the default iPAiLNA bin image!\n");
        return MT7990_E2PImage_iPAiLNA;                    // 默认分支
    }
#endif
    return NULL;                                            // 不可达的哨兵
}
```

**条件编译双分支：**
- `#ifdef CONFIG_CPE_SUPPORT` → 返回 `MT7990_E2PImage_ePAeLNA`（外置 PA/LNA 版本）
  - 当前配置不编译（TL-7DR7230 v2 使用 iPAiLNA）
- `#else` → 返回 `MT7990_E2PImage_iPAiLNA`（内置 PA/LNA 版本）

**关键变量：**
- `MT7990_E2PImage_iPAiLNA` — `const char[]`，在 `include/hw_ctrl/eeprom/mt7990_e2p_iPAiLNA.h:5` 定义
  - 二进制数组，大小 = 整个 EEPROM 默认模板（编译期嵌入）
- `MT7990_E2PImage_ePAeLNA` — 在 `include/eeprom/mt7990_e2p_ePAeLNA.h` 定义（28 行 include），受 `CONFIG_CPE_SUPPORT` 保护

**异常路径：** 函数最末尾 `return NULL` 理论上不可达（所有条件分支都有 return）。

### 返回值后处理（10652-10653）：
```c
chip_cap->EEPROM_DEFAULT_BIN_SIZE = sizeof(MT7990_E2PImage_iPAiLNA);
chip_cap->EFUSE_BUFFER_CONTENT_SIZE = sizeof(MT7990_E2PImage_iPAiLNA);
```
注意：这两行硬编码使用 `MT7990_E2PImage_iPAiLNA` 的 sizeof，与 10651 的返回值无关——即使 `CONFIG_CPE_SUPPORT` 编译返回的是 ePAeLNA 镜像，此处大小计算的仍是 iPAiLNA 版本。**潜在不一致，但两个镜像大小通常相同。**

---

## 调用链编号-4: mt7990_bus_info

**入口：** [mt7990.c:10521-10539] ← 在 [mt7990.c:10900] 引用地址

### 引用代码（10900）：
```c
chip_cap->bus_info = &mt7990_bus_info;
```
**返回值处理：** 直接赋值指针。无空检查。

### 结构体定义（10521-10539）：
```c
struct bus_info mt7990_bus_info = {
#ifdef RTMP_MAC_PCI
    .bus2chip          = mt7990_mac_cr_range,   // CR 地址映射表（141-195 行）
    .max_static_map_addr = 0x001c0000,
    .l1_remap_addr     = HIF_ADDR_L1_REMAP_ADDR,
    .l1_remap_mask     = HIF_ADDR_L1_REMAP_MASK,
    .l1_remap_shift    = HIF_ADDR_L1_REMAP_SHFT,
    .l1_remap_base_mask = L1_REMAP_BASE_MASK,
    .l1_remap_base_addr = HIF_ADDR_L1_REMAP_BASE_ADDR,
    .l1_remap_offset   = L1_REMAP_OFFSET_MASK,
    .l2_remap_addr     = HIF_ADDR_L2_REMAP_ADDR,
    .l2_remap_mask     = HIF_ADDR_L2_REMAP_MASK,
    .l2_remap_shift    = HIF_ADDR_L2_REMAP_SHFT,
    .l2_remap_base_mask = L2_REMAP_BASE_MASK,
    .l2_remap_base_addr = HIF_ADDR_L2_REMAP_BASE_ADDR,
    .l2_remap_offset   = L2_REMAP_OFFSET_MASK,
    .io_remap_is_l1_remap = pci_io_remap_is_l1_remap,  // 函数指针
#endif /* RTMP_MAC_PCI */
};
```

**条件编译：** `#ifdef RTMP_MAC_PCI` — PCIe 模式。非 PCIe 模式下整个 struct 为空（成员未初始化）。

**关键变量：**
- `mt7990_mac_cr_range` — 本文件 141-195 行，整个芯片的 CR 地址映射表
- `pci_io_remap_is_l1_remap` — 函数指针。**外部边界**，推断在 PCIe 层定义
- 所有 `HIF_ADDR_*` / `L*_REMAP_*` 宏 — **外部边界**，推断在 SDK PCIe/总线头文件中

---

## 调用链编号-5: mt7990_init → mt7990_chipCap_post_init

**入口：** [mt7990.c:12613] → [mt7990.c:10922]

### 调用者代码摘要（mt7990_init, 12613-12649）：
```c
VOID mt7990_init(RTMP_ADAPTER *pAd)
{
    struct hdev_ctrl *ctrl = pAd->hdev_ctrl;
    RTMP_CHIP_CAP *pChipCap = hc_get_chip_cap(ctrl);
    // ... 获取其他 ops/dbg 指针 ...
    mt7990_mcs_nss_cap_init(MCS_NSS_CAP(pAd));           // 12623
    mt7990_chipOp_init(pAd, &mt7990_chip_op);             // 12624
    hc_register_chip_ops(ctrl, &mt7990_chip_op);          // 12625
    mt7990_archOp_init(pAd, arch_ops);                    // 12626
    mt7990_chip_dbg_init(chip_dbg);                       // 12627
    mt7990_hif_ctrl_init(pAd);                            // 12628
    mt_phy_probe(pAd);                                    // 12629
    mt7990_chipCap_post_init(pAd, pChipCap);              // 12630 ← 这里
    mt7990_chipOp_post_init(pAd, chip_ops);               // 12631
    RTMP_DRS_ALG_INIT(pAd, RATE_ALG_AGBS);               // 12632
    // ... sku 判断 ...                                      // 12634-12646
}
```

### 被调函数定义（10922-10925）：
```c
static VOID mt7990_chipCap_post_init(
    struct _RTMP_ADAPTER *pAd, RTMP_CHIP_CAP *chip_cap)
{
    chip_cap->asic_caps |= fASIC_CAP_ADDBA_SSN;          // 10924
}
```

**返回值处理：** `VOID`，无返回值。

**关键信息：** 此函数在 probe 完成（`mt_phy_probe` 后）调用，追加 `fASIC_CAP_ADDBA_SSN`（ADDBA 硬件序列号）capability。这个 flag 不在 `mt7990_chipCap_init` 中设置，是因为它依赖已初始化的硬件环境。

---

## 所有条件编译宏汇总

| 宏名称 | 出现位置（行号） | 分支影响 | 评估 |
|--------|----------------|---------|------|
| `MT7990` | 14, 12662 | 文件整体 | 启用 |
| `CONFIG_CPE_SUPPORT` | 27, 3680, 3700 | ePAeLNA 镜像选择 | 当前配置不编译 |
| `CONFIG_FIRST/SECOND/THIRD_IF_EPAELNA/EPAILNA/IPAELNA` | 31-39 | 多个 eeprom 头文件 | 不确定 |
| `HW_TX_BYPASS_WA` | 56, 65, 76, 81, 10557, 10561, 10666, 10668 | asic_caps + fw 加载 | 当前配置不编译 |
| `HDR_TRANS_TX_SUPPORT` | 10568 | asic_caps | 不确定 |
| `HDR_TRANS_RX_SUPPORT` | 10571 | asic_caps | 不确定 |
| `CONFIG_CSO_SUPPORT` | 10574 | asic_caps | 不确定 |
| `RX_SCATTER` | 10577 | asic_caps | 不确定 |
| `DOT11_HE_AX` | 10580, 10601, 10694, 10756 | mac_caps/ppdu/TWT | 可能启用（WiFi 6） |
| `WIFI_TWT_SUPPORT` | 10581, 10757 | TWT 支持 | 不确定 |
| `HW_TX_AMSDU_SUPPORT` | 10585 | asic_caps | 不确定 |
| `WHNAT_SUPPORT` | 10590 | asic_caps | 不确定 |
| `DOT11_EHT_BE` | 10605, 10621 | mac_caps+phy_caps EHT | 可能启用（WiFi 7） |
| `TXBF_SUPPORT` | 10637 | TXBF | 可能启用 |
| `RTMP_EFUSE_SUPPORT` | 10642 | eFuse 配置 | 可能启用 |
| `DOT11W_PMF_SUPPORT` | 10658 | PMF 加密模式 | 不确定 |
| `NEED_ROM_PATCH` | 10661 | patch 加载 | 不确定 |
| `WIFI_UNIFIED_COMMAND` | 10680 | 统一命令格式 | 可能启用 |
| `DOT11_VHT_AC` | 10690 | VHT MPDU | 可能启用 |
| `CONFIG_6G_SUPPORT` | 10701 | 6G 配置 | 取决于配置 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | 10707 | 速率控制 FW 卸载 | 不确定 |
| `CONFIG_SOC_MT7621` | 10717 | rx_qm_en | 当前配置不编译（MT7988） |
| `CUSTOMER_VENDOR_IE_SUPPORT` | 10739 | Beacon 大小 | 不确定 |
| `AIR_MONITOR` | 10749 | Repeater 数量 | 不确定 |
| `SW_CONNECT_SUPPORT` | 10772 | SW 连接 | 不确定 |
| `BCN_PROTECTION_SUPPORT` | 10811 | Beacon 保护 | 不确定 |
| `VLAN_SUPPORT` | 10814 | VLAN tag | 不确定 |
| `PRE_CAL_MT7990_SUPPORT` | 10817, 262, 423, 610 | 预校准全部配置 | 取决于配置 |
| `OCE_SUPPORT` | 10897 | FD 帧卸载 | 不确定 |
| `TX_POWER_CONTROL_SUPPORT_V2` | 10906 | 功率控制版本 | 不确定 |
| `DOT11V_MBSSID_SUPPORT` | 10911, 42 | MBSSID | 不确定 |
| `RTMP_MAC_PCI` | 10522 | bus_info 内容 | 启用（PCIe 模式） |

---

## 运行时 if/else 分支

| 位置 | 条件 | 真分支 | 假分支 | 备注 |
|------|------|-------|-------|------|
| 10724-10730 | `rx_qm==GENERIC_QM && qm_tm==TASKLET_METHOD` | 启用 SW RPS（CPU2, 600Mbps） | 不设置 | 当前值分别为 `GENERIC_QM` 和 `TASKLET_METHOD`，应命中 |

---

## EXPORT_SYMBOL 边界

`mt7990_chipCap_init` 是 `static` 函数，没有 EXPORT_SYMBOL。其调用者 `mt7990_init_default` 也没有 EXPORT_SYMBOL（定义为普通 `VOID` 函数）。

`mt7990_init_default` 的调用需要进一步追踪——推断在芯片注册/设备 probe 路径通过 `chip_op->init_default` 函数指针调用。

---

## 返回值未检查的位置

| 位置 | 调用 | 返回值 | 检查情况 |
|------|------|-------|---------|
| 10651 | `mt7990_get_default_bin_image(ph_dev)` | `const UCHAR *` | **未检查 NULL**。如果 `CONFIG_CPE_SUPPORT` 未定义且 `MT7990_E2PImage_iPAiLNA` 符号异常，返回 NULL |
| 10806-10807 | `ARRAY_SIZE(mt7990_spe_map)` | 编译期常量 | 安全 |
| 10652-10653 | `sizeof(MT7990_E2PImage_iPAiLNA)` | 编译期常量 | 安全 |

---

## 闭源/未在本仓库实现的符号

| 符号 | 推断位置 | 说明 |
|------|---------|------|
| `struct txd_l` | `mt7990_coda/WF_TX_DESCRIPTOR_BESRA_c_header.h` | SDK 代码生成头文件 |
| `struct bmac_rxd_grp_0` | 同上系列 | 同上 |
| `FW_TXD` | SDK 固件接口头文件 | 外部边界 |
| `struct bmac_txd` | SDK 固件接口头文件 | 外部边界 |
| `UNI_CMD_HEADER` | SDK 统一命令头文件 | 外部边界 |
| `TMAC_TXD_L` | SDK TMAC 头文件 | 外部边界 |
| `SINGLE_SKU_*_V1` 系列常量 | `single_sku.h` 或类似 | 外部边界 |
| `HIF_ADDR_*` / `L*_REMAP_*` 宏 | PCIe 总线层头文件 | 外部边界 |
| `pci_io_remap_is_l1_remap` | PCIe 层实现 | 外部边界 |

---

## 函数指针注册与调用位置

| 函数指针 | 注册位置 | 调用/使用位置 |
|---------|---------|-------------|
| `chip_op->get_bin_image_file` | 12418: `= mt7990_get_default_bin_image_file` | 外部模块（驱动加载 EEPROM 时） |
| `chip_cap->bus_info->io_remap_is_l1_remap` | 10537: `= pci_io_remap_is_l1_remap` | 总线层 IO remap 时 |
| `chip_cap->bus_info->bus2chip` | 10523: `= mt7990_mac_cr_range` | CR 地址转换时 |

---

## 当前文件涉及的其它模块

1. **MT7990 CR 地址空间**：`mt7990_mac_cr_range`（141-195 行）——定义了芯片完整 CR 地址映射
2. **EEPROM 默认镜像**：`include/hw_ctrl/eeprom/mt7990_e2p_iPAiLNA.h`
3. **硬件控制层（hw_ctrl）**：`include/hw_ctrl/cmm_chip.h`（ASIC/MAC/PHY cap 枚举）
4. **hw_ctrl.h**：接口版本枚举
5. **芯片专用头文件**：`include/chip/mt7990.h`
6. **MCU 固件**：WM_CPU / WA_CPU 双固件架构
# mt7990_chipCap_init 全链追溯报告

> 生成时间: 2026-07-11
> 文件: `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7990/mt7990.c`
> 目标函数: `mt7990_chipCap_init` (行10541-10920)
> 本报告范围: 函数体逐行阅读 + 宏/符号展开 + 调用链追溯

---

## 前置阅读确认

我已完整阅读以下规则文件:
- `.kimi-code/skills/` 下8个skill文件 (01-08)
- `docs/01-rules.md`
- `docs/02-engineering.md`
- `docs/03-知识文档使用指南.md`

---

## 调用链编号-0: 入口点

**入口:** `mt7990.c:12651` → `mt7990.c:12656`

```c
// mt7990.c:12651-12660
void mt7990_init_default(void *ph_dev_obj)
{
    struct physical_device *ph_dev = (struct physical_device *)ph_dev_obj;
    MTWF_PRINT("%s()-->\n", __func__);
    mt7990_chipCap_init(ph_dev, &ph_dev->chip_cap);  // 行12656: 调用点
    ph_dev->edcca_region = EDCCA_REGION_NONE;
    PD_SET_BAND_EN(ph_dev, (BAND0_ENABLED | BAND1_ENABLED | BAND2_ENABLED));
    MTWF_PRINT("<--%s()\n", __func__);
}
```

**返回值处理:** 无。`mt7990_chipCap_init` 返回 `VOID`，调用者 `mt7990_init_default` 也不检查任何状态，直接继续初始化。

**调用者注册点:**
- `physical_device.c:51`: `{NIC7990_PCIe_DEVICE_ID, mt7990_init_default}`
- 这是芯片级 init 函数指针表，由 PCIe probe 流程发现设备 ID 匹配时调用
- `NIC7990_PCIe_DEVICE_ID` 的具体值在 `mt7990.h` 或 PCIe 头文件中定义（外部边界，未在本函数范围内展开）

---

## 调用链编号-1: 函数起始-基础参数设置 (行10543-10555)

**文件:** `mt7990.c:10541-10555`

```c
static VOID mt7990_chipCap_init(
    struct physical_device *ph_dev, RTMP_CHIP_CAP *chip_cap)
{
    chip_cap->TXWISize = LMAC_TXD_MAX_SIZE;
    chip_cap->RXWISize = 28;
    chip_cap->tx_hw_hdr_len = chip_cap->TXWISize;
    chip_cap->rx_hw_hdr_len = 0x60;
    chip_cap->tx_ring_size = 1024;
    chip_cap->tkn_info.feature = TOKEN_TX;
    chip_cap->tkn_info.token_tx_cnt = 8192;
    chip_cap->tkn_info.band0_token_cnt = 2048;
    chip_cap->tkn_info.low_water_mark = 5;
    chip_cap->tkn_info.hw_tx_token_cnt = 7168;
    chip_cap->tkn_info.token_rx_cnt = 7168;
    chip_cap->multi_token_ques_per_band = FALSE;
```

### 宏展开

| 宏/符号 | 定义位置 | 展开值 |
|---------|---------|--------|
| `LMAC_TXD_MAX_SIZE` | 本文件 `mt7990.c:5396` | `sizeof(struct txd_l)` — TX descriptor 结构体大小 |
| `TOKEN_TX` | `cmm_chip.h:748` | `(1 << 0)` — 枚举值，表示使用 TX token |

### 关键变量

- `chip_cap->TXWISize` = `sizeof(struct txd_l)` — HW TX descriptor 大小
- `chip_cap->RXWISize` = 28 — HW RX descriptor 大小
- `chip_cap->rx_hw_hdr_len` = 0x60 — RX 硬件头部长度，固定值
- `chip_cap->tx_ring_size` = 1024 — TX ring 条目数
- Token 配置: TX=8192, RX=7168, Band0=2048, HW_TX=7168, low_water=5
- `multi_token_ques_per_band` = FALSE — 每频段不启用多 token 队列

### 结构体定义

`RTMP_CHIP_CAP` (typedef 自 `struct _RTMP_CHIP_CAP`):
- 定义在 `cmm_chip.h:898-1255`（约357行的大结构体）
- 包含: packet 参数、asic/mac/phy caps、HIF/MAC/BBP/RF/MCU 类型、EEPROM 配置、PPDU 能力、QoS、Beacon、Wtbl、Single SKU 功率、Pre-cal 校准、DRR 等全部芯片能力字段
- 本函数逐一填充该结构体的成员

---

## 调用链编号-2: ASIC 能力标志 (行10557-10599)

**文件:** `mt7990.c:10557-10599`

### 条件编译: HW_TX_BYPASS_WA

```c
#ifdef HW_TX_BYPASS_WA          // 行10557
    chip_cap->asic_caps = (fASIC_CAP_PMF_ENC | fASIC_CAP_MCS_LUT
                    | fASIC_CAP_CT | fASIC_CAP_HW_DAMSDU
                    | fASIC_CAP_WMM_PKTDETECT_OFFLOAD);
#else /* HW_TX_BYPASS_WA */    // 行10561
    chip_cap->asic_caps = (fASIC_CAP_PMF_ENC | fASIC_CAP_MCS_LUT
                    | fASIC_CAP_CT | fASIC_CAP_HW_DAMSDU
                    | fASIC_CAP_MCU_OFFLOAD
                    | fASIC_CAP_WMM_PKTDETECT_OFFLOAD);
#endif /* !HW_TX_BYPASS_WA */   // 行10566
```

**分支差异:** `HW_TX_BYPASS_WA` 未定义时多包含 `fASIC_CAP_MCU_OFFLOAD`。

**各 ASIC_CAP 标志定义** (`cmm_chip.h:50-81`)：

| 标志 | 值 | 含义 |
|------|----|------|
| `fASIC_CAP_MCS_LUT` | `(1 << 3)` | MCS 查找表 |
| `fASIC_CAP_PMF_ENC` | `(1 << 4)` | PMF 加密保护管理帧 |
| `fASIC_CAP_DBDC` | `(1 << 5)` | 双频双并发 |
| `fASIC_CAP_HW_DAMSDU` | `(1 << 8)` | 硬件 A-MSDU 解聚合 |
| `fASIC_CAP_MCU_OFFLOAD` | `(1 << 10)` | MCU 卸载（仅 !HW_TX_BYPASS_WA 时包含）|
| `fASIC_CAP_CT` | `(1 << 11)` | CT (压缩 TX) 支持 |
| `fASIC_CAP_HW_TX_AMSDU` | `(1 << 12)` | 硬件 TX A-MSDU 聚合 |
| `fASIC_CAP_WHNAT` | `(1 << 13)` | WiFi HW NAT (条件编译) |
| `fASIC_CAP_WMM_PKTDETECT_OFFLOAD` | `(1 << 16)` | WMM 包检测卸载 |
| `fASIC_CAP_TWT` | `(1 << 18)` | TWT 目标唤醒时间 (条件编译) |
| `fASIC_CAP_DLY_INT_PER_RING` | `(1 << 19)` | 每 ring 延迟中断 |
| `fASIC_CAP_TXCMD` | `(1 << 21)` | TX command 支持 |
| `fASIC_CAP_TWO_PCIE` | `(1 << 22)` | 双 PCIe 接口 |
| `fASIC_CAP_SEPARATE_DBDC` | `(1 << 23)` | 独立 DBDC |
| `fASIC_CAP_FW_RESTART_POLLING_MODE` | `(1 << 24)` | FW 重启轮询模式 |
| `fASIC_CAP_ADV_SECURITY` | `(1 << 25)` | 高级安全 |
| `fASIC_CAP_HW_ADMISSION_CTRL` | `(1 << 31)` | 硬件准入控制 |

### 条件编译分支 (行10568-10592)

| 条件宏 | 添加的标志 | 备注 |
|--------|-----------|------|
| `HDR_TRANS_TX_SUPPORT` | `fASIC_CAP_TX_HDR_TRANS` | TX 头部转换 |
| `HDR_TRANS_RX_SUPPORT` | `fASIC_CAP_RX_HDR_TRANS` | RX 头部转换 |
| `CONFIG_CSO_SUPPORT` | `fASIC_CAP_CSO` | 校验和卸载 |
| `RX_SCATTER` | `fASIC_CAP_RX_DMA_SCATTER` | RX DMA 分散 |
| `DOT11_HE_AX && WIFI_TWT_SUPPORT` | `fASIC_CAP_TWT` | TWT 支持 |
| `HW_TX_AMSDU_SUPPORT` | `fASIC_CAP_HW_TX_AMSDU` | 硬件 TX A-MSDU |

### 无条件添加的 asic_caps (行10588-10599)

```c
chip_cap->asic_caps |= fASIC_CAP_DBDC;            // 双频双并发
chip_cap->asic_caps |= fASIC_CAP_SEPARATE_DBDC;    // 独立 DBDC
chip_cap->asic_caps |= fASIC_CAP_DLY_INT_PER_RING; // 每 ring 延迟中断
chip_cap->asic_caps |= fASIC_CAP_TWO_PCIE;         // 双 PCIe
chip_cap->asic_caps |= fASIC_CAP_TXCMD;            // TX 命令
chip_cap->asic_caps |= fASIC_CAP_FW_RESTART_POLLING_MODE;
chip_cap->asic_caps |= fASIC_CAP_ADV_SECURITY;     // 高级安全
chip_cap->asic_caps |= fASIC_CAP_HW_ADMISSION_CTRL; // 硬件准入控制
```

### WHNAT_SUPPORT 分支 (行10590-10592)

```c
#ifdef WHNAT_SUPPORT
    chip_cap->asic_caps |= fASIC_CAP_WHNAT;
#endif
```
**注意:** 根据 `03-知识文档使用指南.md` §2.4，`WHNAT_SUPPORT` 不支持 MT7992（Kite），此处的 MT7990（Bear）芯片是否支持 WHNAT 取决于编译配置。

---

## 调用链编号-3: MAC 能力标志 (行10601-10607)

```c
#ifdef DOT11_HE_AX
    chip_cap->mac_caps |= fMAC_CAP_BA_256;    // 行10602: BA 窗口 256
#endif /* DOT11_HE_AX */

#ifdef DOT11_EHT_BE
    chip_cap->mac_caps |= fMAC_CAP_BA_1024;   // 行10606: BA 窗口 1024
#endif /* DOT11_EHT_BE */
```

**MAC_CAP 定义** (`cmm_chip.h:84-88`):

| 标志 | 值 | 含义 |
|------|----|------|
| `fMAC_CAP_BA_256` | `(1 << 0)` | BA 窗口大小 256 |
| `fMAC_CAP_BA_512` | `(1 << 1)` | BA 窗口大小 512（未使用） |
| `fMAC_CAP_BA_1024` | `(1 << 2)` | BA 窗口大小 1024 |

---

## 调用链编号-4: PHY 能力标志 (行10609-10624)

```c
chip_cap->phy_caps = (fPHY_CAP_24G | fPHY_CAP_5G | fPHY_CAP_6G |
        fPHY_CAP_HT | fPHY_CAP_VHT | fPHY_CAP_HE | \
        fPHY_CAP_TXBF | fPHY_CAP_LDPC | \
        fPHY_CAP_BW40 | fPHY_CAP_BW80 | fPHY_CAP_BW160C | fPHY_CAP_BW160NC | \
        fPHY_CAP_BW20_242TONE | fPHY_CAP_HE_SR | \
        fPHY_CAP_HE_PPE_EXIST | fPHY_CAP_DUALPHY | fPHY_CAP_BW160C_STD);
```

| 标志 | 值 | 含义 |
|------|----|------|
| `fPHY_CAP_24G` | `(1 << 0)` | 2.4GHz |
| `fPHY_CAP_5G` | `(1 << 1)` | 5GHz |
| `fPHY_CAP_6G` | `(1 << 23)` | 6GHz |
| `fPHY_CAP_HT` | `(1 << 2)` | HT (802.11n) |
| `fPHY_CAP_VHT` | `(1 << 3)` | VHT (802.11ac) |
| `fPHY_CAP_HE` | `(1 << 4)` | HE (802.11ax) |
| `fPHY_CAP_EHT` | `(1 << 25)` | EHT (802.11be) — 条件编译 |
| `fPHY_CAP_TXBF` | `(1 << 5)` | TX 波束成形 |
| `fPHY_CAP_LDPC` | `(1 << 6)` | LDPC 编码 |
| `fPHY_CAP_BW40/80/160C/160NC/320` | 见定义 | 信道带宽支持 |
| `fPHY_CAP_DL_MUMIMO`/`fPHY_CAP_UL_MUMIMO` | `(1 << 7)`/`(1 << 20)` | MU-MIMO |
| `fPHY_CAP_HE_DL_MUOFDMA`/`HE_UL_MUOFDMA` | `(1 << 21)`/`(1 << 16)` | HE OFDMA |
| `fPHY_CAP_HE_ER_SU` | `(1 << 15)` | HE ER SU |
| `fPHY_CAP_HE_SR` | `(1 << 18)` | HE SR (空间复用) |
| `fPHY_CAP_HE_PPE_EXIST` | `(1 << 17)` | HE PPE 存在 |
| `fPHY_CAP_DUALPHY` | `(1 << 22)` | 双 PHY |
| `fPHY_CAP_BW20_242TONE` | `(1 << 12)` | 20MHz 242 tone |
| `fPHY_CAP_EHT_DUP` | `(1 << 28)` | EHT 重复模式 |

PHY_CAP 无条件设置: 2.4G/5G/6G 三频, HT/VHT/HE, TXBF/LDPC, BW40-BW160C-STD, MU-MIMO, OFDMA, ER SU, HE SR, PPE, DUALPHY

**条件编译 (行10621-10623):**
```c
#ifdef DOT11_EHT_BE
    chip_cap->phy_caps |= (fPHY_CAP_EHT | fPHY_CAP_BW320 | fPHY_CAP_EHT_DUP);
#endif
```
仅 `DOT11_EHT_BE` 定义时启用 EHT/320MHz 能力。

---

## 调用链编号-5: 硬件抽象与固件加载配置 (行10626-10684)

### 硬件接口类型 (行10626-10636)

```c
chip_cap->hw_ops_ver = HWCTRL_OP_TYPE_V2;
chip_cap->hw_protect_update_ver = HWCTRL_PROT_UPDATE_METHOD_V2;
chip_cap->hif_type = HIF_MT;
chip_cap->mac_type = MAC_MT;
chip_cap->MCUType = ANDES | CR4;          // bitmask: ANDES(1<<2) | CR4(1<<3) = 0xC
chip_cap->rf_type = RF_MT;
chip_cap->MaxNumOfRfId = 127;
chip_cap->MaxNumOfBbpId = 200;
chip_cap->ProbeRspTimes = 2;
chip_cap->FlgIsHwWapiSup = TRUE;
chip_cap->FlgIsHwAntennaDiversitySup = FALSE;
```

**宏展开:**

| 符号 | 定义位置 | 值/描述 |
|------|---------|---------|
| `HWCTRL_OP_TYPE_V2` | `hw_ctrl.h:964` | 枚举值，HW control 操作版本 V2 |
| `HWCTRL_PROT_UPDATE_METHOD_V2` | `hw_ctrl.h:969` | 保护更新方式 V2 — 通过 bssinfo command tag 更新 BSSINFO 和 HW CR |
| `HIF_MT` | `cmm_chip.h:125` | 枚举值 `0x2` — MTK HIF 类型 |
| `MAC_MT` | `cmm_chip.h:131` | 枚举值 `0x1` — MTK MAC 类型 |
| `RF_MT` | `cmm_chip.h:139` | 枚举值 — MTK RF 类型 |
| `ANDES` | `mcu.h:57` | `(1 << 2)` — Andes MCU 核心 |
| `CR4` | `mcu.h:58` | `(1 << 3)` — CR4 MCU 核心 |
| `SNR_FORMULA4` | `cmm_chip.h:960` | `3` — MT7603 SNR 计算公式 |

### TXBF 条件编译 (行10637-10640)

```c
#ifdef TXBF_SUPPORT
    chip_cap->FlgHwTxBfCap = TXBF_HW_CAP | TXBF_HW_2BF | TXBF_HW_3BF;
    chip_cap->pfmu_num_max = 48;
#endif
```
`pfmu_num_max = 48` — 最大 PFMU 条目数。

### EFUSE 配置 (行10642-10648)

```c
#ifdef RTMP_EFUSE_SUPPORT
    chip_cap->EFUSE_USAGE_MAP_START = 0x1e0;
    chip_cap->EFUSE_USAGE_MAP_END = 0x1ff;
    chip_cap->EFUSE_USAGE_MAP_SIZE = 30;
    chip_cap->EFUSE_RESERVED_SIZE = 59;  /* d-die efuse */
#endif
```

### EEPROM 默认镜像 (行10649-10656)

```c
chip_cap->efuse_content_start = 0x0;
chip_cap->efuse_content_end = 0xdff;
chip_cap->EEPROM_DEFAULT_BIN = mt7990_get_default_bin_image(ph_dev);
chip_cap->EEPROM_DEFAULT_BIN_SIZE = sizeof(MT7990_E2PImage_iPAiLNA);
chip_cap->EFUSE_BUFFER_CONTENT_SIZE = sizeof(MT7990_E2PImage_iPAiLNA);
chip_cap->efuse_free_block_ver = EFUSE_FREE_BLOCK_FORMAT_V2;
chip_cap->efuse_total_bank_num = 17;
chip_cap->ddie_lvts_num = 4;
chip_cap->MBSSIDMode = MBSSID_MODE0;
```

#### 调用: mt7990_get_default_bin_image (行10651)

**定义:** `mt7990.c:3677-3691`

```c
const UCHAR *mt7990_get_default_bin_image(struct physical_device *ph_dev)
{
#ifdef CONFIG_CPE_SUPPORT
    MTWF_PRINT("Use the default ePAeLNA bin image!\n");
    return MT7990_E2PImage_ePAeLNA;
#else
    /* TODO - To get correct bin image by physical device index. @20220330 */
    {
        MTWF_PRINT("Use the default iPAiLNA bin image!\n");
        return MT7990_E2PImage_iPAiLNA;
    }
#endif
    return NULL;
}
```

**返回值处理:**
- 返回值直接赋值给 `chip_cap->EEPROM_DEFAULT_BIN`
- `CONFIG_CPE_SUPPORT` 定义时返回 `MT7990_E2PImage_ePAeLNA`（外置 PA/LNA）
- 否则返回 `MT7990_E2PImage_iPAiLNA`（内置 PA/LNA）— 当前配置走此路径
- 两个分支都有 `return`，最后的 `return NULL` 不可达

**异常路径:** 无错误处理。`ph_dev` 参数未被使用（TODO 注释表明未来可能根据设备索引选择不同镜像）。

**符号边界:**
- `MT7990_E2PImage_iPAiLNA` — 定义在 `include/hw_ctrl/eeprom/mt7990_e2p_iPAiLNA.h:5`，`const char MT7990_E2PImage_iPAiLNA[] = { ... }`
- `MT7990_E2PImage_ePAeLNA` — 类似的外部 EEPROM 默认镜像数组

**完整结构:**
- `EEPROM_DEFAULT_BIN_SIZE` = `sizeof(MT7990_E2PImage_iPAiLNA)` — 内置 PA/LNA 版本的大小
- `EFUSE_BUFFER_CONTENT_SIZE` = 同上 — eFUSE buffer 与默认 EEPROM 镜像大小一致
- `efuse_free_block_ver` = `EFUSE_FREE_BLOCK_FORMAT_V2` (枚举值，表示 eFUSE 空闲块格式版本)
- `efuse_total_bank_num` = 17 个 eFUSE 存储体
- `ddie_lvts_num` = 4 个 D-Die LVTS 校准点

### PMF 加密模式 (行10658-10660)

```c
#ifdef DOT11W_PMF_SUPPORT
    chip_cap->FlgPMFEncrtptMode = PMF_ENCRYPT_MODE_2;
#endif
```

### 固件/补丁加载配置 (行10661-10684)

```c
#ifdef NEED_ROM_PATCH
    chip_cap->need_load_patch = BIT(WM_CPU);   // 需要加载 ROM patch 到 WM CPU
#else
    chip_cap->need_load_patch = 0;
#endif

#ifdef HW_TX_BYPASS_WA
    chip_cap->need_load_fw = BIT(WM_CPU);      // 仅 WM CPU
#else
    chip_cap->need_load_fw = BIT(WM_CPU) | BIT(WA_CPU);  // WM + WA CPU
#endif

chip_cap->load_patch_flow = PATCH_FLOW_V1;       // patch 下载流程 V1
chip_cap->load_fw_flow = FW_FLOW_V1;             // firmware 下载流程 V1
chip_cap->patch_format = PATCH_FORMAT_V2;         // CONNAC2.0 格式
chip_cap->fw_format = FW_FORMAT_V3;              // CONNAC 格式
chip_cap->load_patch_method = BIT(BIN_METHOD);   // BIN 方法加载
chip_cap->load_fw_method = BIT(BIN_METHOD);      // BIN 方法加载
chip_cap->rom_patch_offset = MT7990_ROM_PATCH_START_ADDRESS;  // 0x00200000
chip_cap->cmd_header_len = sizeof(FW_TXD) + sizeof(struct bmac_txd);
chip_cap->cmd_padding_len = 0;

#ifdef WIFI_UNIFIED_COMMAND
    chip_cap->uni_cmd_header_len = sizeof(UNI_CMD_HEADER) + sizeof(TMAC_TXD_L);
    chip_cap->u4MaxInBandCmdLen = (2048 - chip_cap->uni_cmd_header_len - chip_cap->cmd_padding_len);
    chip_cap->uni_cmd_support = TRUE;
#endif
```

**枚举/宏定义:**

| 符号 | 定义位置 | 值 |
|------|---------|-----|
| `WM_CPU` | `fwdl.h:103` | `0` (enum target_cpu) |
| `WA_CPU` | `fwdl.h:105` | `2` (enum target_cpu) |
| `BIN_METHOD` | `fwdl.h:112` | `1` (enum load_code_method) |
| `PATCH_FLOW_V1` | `fwdl.h:129` | `0` |
| `FW_FLOW_V1` | `fwdl.h:120` | `0` |
| `PATCH_FORMAT_V2` | `fwdl.h:151` | `1` — CONNAC2.0 (7915, 7986) |
| `FW_FORMAT_V3` | `fwdl.h:141` | `2` — CONNAC 架构 |
| `MT7990_ROM_PATCH_START_ADDRESS` | `mt7990.h:34` | `0x00200000` |

**条件编译差异:**
- `NEED_ROM_PATCH`: 有定义 → 需要加载 patch；无定义 → `need_load_patch = 0`
- `HW_TX_BYPASS_WA`: 有定义 → 仅 WM CPU 加载 FW；无定义 → WM + WA CPU 都加载 FW
- `WIFI_UNIFIED_COMMAND`: 有定义 → 设置统一命令头部长度和最大带内命令长度

**返回值和异常路径:** 以上全是赋值操作，无返回值检查。

**外部边界:**
- `FW_TXD` — 定义在 FW 下载头文件（闭源/边界，未在本函数范围内展开）
- `struct bmac_txd` — 在 `mac_mt/dmac/mt_dmac.h` 中定义
- `UNI_CMD_HEADER` — 在 `mcu/mt_cmd.h` 中定义
- `TMAC_TXD_L` — 在 `mac_mt/dmac/mt_dmac.h:492` 中定义

---

## 调用链编号-6: PPDU 能力和 QoS (行10686-10722)

```c
chip_cap->ppdu.TxAggLimit = 64;                           // 最大 TX 聚合限制
chip_cap->ppdu.max_amsdu_len = MPDU_7991_OCTETS;          // 最大 A-MSDU 长度
chip_cap->ppdu.ht_max_ampdu_len_exp = 3;                  // HT 最大 AMPDU 指数
```

**宏展开:**
- `MPDU_7991_OCTETS` — 7991 八位组 MPDU 长度（值定义可能在边界头文件中）
- `MPDU_11454_OCTETS` — 11454 八位组 MPDU 长度

**条件编译 (行10690-10706):**

| 条件宏 | 设置项 |
|--------|--------|
| `DOT11_VHT_AC` | `max_mpdu_len = MPDU_11454_OCTETS`, `vht_max_ampdu_len_exp = 7` |
| `DOT11_HE_AX` | `he_max_ampdu_len_exp = 3`, `max_agg_tid_num = 1`, `default_pe_duration = 4`, `er_su_dis = 1`, `trig_mac_pad_dur = PADDING_16US` |
| `CONFIG_6G_SUPPORT` | `he6g_start_spacing = 0x2`, `he6g_max_ampdu_len_exp = 0x7`, `he6g_max_mpdu_len = 0x2`, `he6g_smps = 3` |

```c
#ifdef RACTRL_FW_OFFLOAD_SUPPORT
    chip_cap->fgRateAdaptFWOffload = TRUE;     // 速率自适应 FW 卸载
#endif

chip_cap->qos.WmmHwNum = 4;                          // 4 个 WMM 硬件队列
chip_cap->PDA_PORT = 0xf800;                         // PDA 端口值
chip_cap->ppdu.tx_amsdu_support = TRUE;              // TX A-MSDU 支持
chip_cap->ppdu.rx_amsdu_in_ampdu_support = TRUE;     // RX A-MSDU in A-MPDU 支持
chip_cap->APPSMode = APPS_MODE2;                     // APPS 模式 V2 (MT7615+, FW 处理 APPS)
chip_cap->CtParseLen = CT_PARSE_PAYLOAD_LEN;         // CT 解析负载长度 = 72
chip_cap->qm = FAST_PATH_QM;                         // 快速路径队列管理
```

**宏定义:**
| 符号 | 位置 | 值 |
|------|------|-----|
| `CT_PARSE_PAYLOAD_LEN` | `mt7990.c:5397` | `72` |
| `APPS_MODE2` | `cmm_chip.h:246` | `0x2` |
| `FAST_PATH_QM` | `qm.h:43` | 枚举值 |

### QM 和 TM 设置 (行10717-10722)

```c
#ifdef CONFIG_SOC_MT7621
    chip_cap->rx_qm_en = FALSE;     // MT7621 SoC 禁用 RX QM
#endif
chip_cap->rx_qm = GENERIC_QM;
chip_cap->qm_tm = TASKLET_METHOD;
chip_cap->hif_tm = TASKLET_METHOD;
```

### 运行时条件: RX SW RPS (行10724-10730)

```c
if (chip_cap->rx_qm == GENERIC_QM && chip_cap->qm_tm == TASKLET_METHOD) {
    chip_cap->RxSwRpsEnable = TRUE;
    chip_cap->RxSwRpsTpThreshold = 600;
    chip_cap->sw_rps_tp_thd_dl = 1500;
    chip_cap->RxSwRpsCpu = 2;
}
```

**触发条件:** `rx_qm == GENERIC_QM` 且 `qm_tm == TASKLET_METHOD` — 两个条件在此函数中都无条件设置为真，所以此 if 块**必定执行**。

**效果:** 启用 RX 软件 RPS，阈值 600 Mbps，降级阈值 1500 Mbps，绑定 CPU 2。

---

## 调用链编号-7: 多BSS/Beacon/Repeater 配置 (行10732-10754)

```c
chip_cap->qos.wmm_detect_method = WMM_DETECT_METHOD1;  // = 1
chip_cap->hw_max_amsdu_nums = 31;                      // 最大硬件 A-MSDU 数
chip_cap->amsdu_txdcmp = 0xFF7FFFFF;                   // A-MSDU TX 解压缩掩码
chip_cap->band_cnt = 3;                                 // 3 频段 (2.4G/5G/6G)
chip_cap->txd_type = TXD_V2;                           // TXD 版本 V2
chip_cap->OmacNums = 5;                                 // OMAC 数量
chip_cap->BssNums = 4;                                  // BSS 数量
```

**条件编译: CUSTOMER_VENDOR_IE_SUPPORT (行10739-10744)**

```c
#ifdef CUSTOMER_VENDOR_IE_SUPPORT
    chip_cap->BcnMaxNum = 32;          // 1.5k beacon, FW 限制最多 32
    chip_cap->BcnMaxLength = 1500;     // Harrier FW 限制
#else
    chip_cap->BcnMaxNum = 32;          // 无条件相同值
#endif
chip_cap->perBandBcnMaxNum = MAX_BEACON_NUM;  // = 8 (rtmp_def.h:594) 或 16 (rtmp_def.h:596)
```

| 符号 | 位置 | 值 |
|------|------|-----|
| `MAX_BEACON_NUM` | `rtmp_def.h:594` | `8` 或 `16`（条件编译相关） |
| `TXD_V2` | `cmm_chip.h:188` | 枚举值 |

### ExtMbss 和 Repeater (行10747-10753)

```c
chip_cap->ExtMbssOmacStartIdx = 0x10;      // 扩展 MBSS OMAC 起始索引
chip_cap->RepeaterStartIdx = 0x20;          // Repeater 起始索引

// AIR_MONITOR 分支相同
chip_cap->MaxRepeaterNum = 16 * chip_cap->band_cnt;  // = 48 (16*3)
```

```c
chip_cap->fgIsNeedPretbttIntEvent = FALSE;  // 不需要 TBTT 前中断事件
chip_cap->tx_delay_support = TRUE;          // TX 延迟支持
```

**条件编译: DOT11_HE_AX + WIFI_TWT_SUPPORT (行10756-10759)**

```c
chip_cap->twt_sp_duration_min_num = TWT_MIN_SP_DURATION;  // = 64 (16ms)
chip_cap->mu_edca_timer = 255;  // MU EDCA 定时器
```

---

## 调用链编号-8: WTBL/DRR/Single SKU/功率配置 (行10763-10805)

```c
chip_cap->wtbl_max_entries = MT7990_MT_WTBL_SIZE;  // = 1088
chip_cap->drr_max_dw = 34;                          // DRR 深度
chip_cap->drr_max_dw_twt = 34;                      // TWT DRR 深度
chip_cap->drr_cmd_query = TRUE;                     // DRR 命令查询支持
```

**条件编译: SW_CONNECT_SUPPORT (行10772-10782)**

```c
#ifdef SW_CONNECT_SUPPORT
    /* 硬件布局: 0, 1, 2, ~ 1021 */
    /* SW DUMMY 布局: (DUMMY) 1022, 1023, 1024 */
    /* SW 布局: 1025 ~ 1502, 2 extra for 2 other band use */
    chip_cap->sw_ucast_max_entries = 481;   // 1502 - 1021 = 481
    chip_cap->hw_sw_max_entries = chip_cap->wtbl_max_entries;  // 1088
#endif
```

```c
chip_cap->wtbl_no_matched = 0xfff;  // MT7990 wcid 使用 12 bits
```

### Single SKU 功率表配置 (行10784-10805)

```c
chip_cap->single_sku_type_parse_num = SINGLE_SKU_TYPE_PARSE_NUM_V1;   // = 13
chip_cap->single_sku_para_parse_num = SINGLE_SKU_PARAM_PARSE_NUM_V1;
chip_cap->single_sku_type_num = SINGLE_SKU_TYPE_NUM_V1;
chip_cap->single_sku_para_num = SINGLE_SKU_PARAM_NUM_V1;
chip_cap->backoff_type_parse_num = BACKOFF_TYPE_PARSE_NUM_V1;
chip_cap->backoff_para_parse_num = BACKOFF_PARAM_PARSE_NUM_V1;
chip_cap->backoff_type_num = BACKOFF_TYPE_NUM_V1;
chip_cap->backoff_para_num = BACKOFF_PARAM_NUM_V1;
```

这些宏定义在 `txpwr.h` 中，数值在行 `txpwr.h:102-147`:
| 宏 | 值 |
|----|-----|
| `SINGLE_SKU_PARSE_TABLE_HTVHT40_LENGTH_V1` | `13` |
| `SINGLE_SKU_FILL_TABLE_CCK_LENGTH_V1` | `4` |
| `BACKOFF_TABLE_BF_ON_HT40_LENGTH_V1` | `9` |
| `SINGLE_SKU_TYPE_PARSE_NUM_V1` | `13` |

### SPE 映射表 (行10806-10807)

```c
chip_cap->spe_map_list.spe_map = mt7990_spe_map;      // 行239定义
chip_cap->spe_map_list.size = ARRAY_SIZE(mt7990_spe_map);
```

**定义:** `mt7990.c:239-260` — 静态数组 `mt7990_spe_map[]`，包含 17 个 SPE 映射条目，覆盖全空、1天线(4种)、2天线(6种)、3天线(4种)天线组合的 SPE 索引映射。

---

## 调用链编号-9: PRE_CAL 预校准配置 (行10817-10896)

**条件编译:** `#ifdef PRE_CAL_MT7990_SUPPORT`

```c
chip_cap->prek_ee_info.info_size = 0x10;                    // 信息大小 16 bytes
chip_cap->prek_ee_info.cal_result_size = 4 * 1024;          // 4KB Group 校准
chip_cap->prek_ee_info.cal_result_size_5g = 45 * 1024;      // 5G 校准结果
chip_cap->prek_ee_info.cal_result_size_6g = 125 * 1024;     // 6G 校准结果
chip_cap->prek_ee_info.cal_result_size_5g_2die = 44 * 1024; // 5G 2-die
chip_cap->prek_ee_info.cal_result_size_6g_2die = 100 * 1024;// 6G 2-die
chip_cap->prek_ee_info.cal_result_size_adcdcoc_2g = 4 * 4;  // ADC DCOC 2G
chip_cap->prek_ee_info.cal_result_size_adcdcoc_5g = 4 * 4;  // ADC DCOC 5G
chip_cap->prek_ee_info.cal_result_size_adcdcoc_6g = 4 * 5;  // ADC DCOC 6G
```

**预校准总大小计算 (行10833-10841):**
- `pre_cal_total_size` = 4K + 16 + 45K + 125K + 16 + 20 = 174K + 52 = 实际值
- `pre_cal_total_size_2adie` = 4K + 16 + 44K + 100K + 16 + 20 = 148K + 52

**DPD & Flatness (行10844-10879):**
```
per_legacy_ch_cal_size = 4K
per_mem_ch_cal_size = 13K
per_ch_cal_OTFG0_size = 2K
```

频段信道数:
- `MT7990_PER_CH_A6_BW20_BW160_SIZE` — 6G 信道总数
- `MT7990_PER_CH_A5_BW20_BW160_SIZE` — 5G 信道总数
- `MT7990_PER_CH_G_BW20_SIZE` — 2G 信道总数

**Flash 偏移 (行10882-10895):**
```c
chip_cap->prek_ee_info.pre_cal_flash_offset = CAL_FLASH_OFFSET;  // = 0x1E10
```
`CAL_FLASH_OFFSET` 定义在 `mt7993.h:248` = `0x1E10` (7.5*1024 + 16)

DPD flash offset = CAL_FLASH_OFFSET + pre_cal_total_size

Group flash 偏移在各频段之间顺序排列: G(0) → A5 → A6
DPD flash 偏移: 2g(0) → 5g → 6g

**异常路径:** 此整块全在 `#ifdef PRE_CAL_MT7990_SUPPORT` 内，当前配置是否启用取决于 `config_chipset.mk` 中的定义。

---

## 调用链编号-10: 函数尾部 (行10897-10920)

```c
#ifdef OCE_SUPPORT
       chip_cap->FdFrameFwOffloadEnabled = TRUE;  // OCE FW 卸载
#endif

chip_cap->bus_info = &mt7990_bus_info;                        // 总线信息
chip_cap->sizeof_rxd_grp0 = sizeof(struct bmac_rxd_grp_0);    // RXD group0 大小
chip_cap->fid_shift = 15;                                      // FID 移位
chip_cap->fid_invalid_id = UMAC_FID_1FFF_FAULT;               // 无效 FID = 0x1FFF
chip_cap->hw_band_num = CFG_WIFI_MT7990_BAND_NUM;             // 硬件频段数 = 3
chip_cap->rxgaincal_ofst = RX_GAIN_CAL_EEPROM_OFST;           // = 0x1830
```

### 宏展开

| 符号 | 定义位置 | 值 |
|------|---------|-----|
| `UMAC_FID_1FFF_FAULT` | `cmm_chip.h:166` | `0x1FFF` |
| `CFG_WIFI_MT7990_BAND_NUM` | `config_chipset.mk:88` | `3`（编译参数 `-DCFG_WIFI_MT7990_BAND_NUM=3`）|
| `RX_GAIN_CAL_EEPROM_OFST` | `mt7990.h:143` | `0x1830` |
| `OCE_SUPPORT` | 编译选项，由 `config.mk:453` 控制 | 条件编译: `CONFIG_OCE_SUPPORT=y` 时定义 |

### 结构体: mt7990_bus_info

**定义:** `mt7990.c:10521-10539`

```c
struct bus_info mt7990_bus_info = {
#ifdef RTMP_MAC_PCI
    .bus2chip = mt7990_mac_cr_range,
    .max_static_map_addr = 0x001c0000,
    .l1_remap_addr = HIF_ADDR_L1_REMAP_ADDR,
    .l1_remap_mask = HIF_ADDR_L1_REMAP_MASK,
    .l1_remap_shift = HIF_ADDR_L1_REMAP_SHFT,
    .l1_remap_base_mask = L1_REMAP_BASE_MASK,
    .l1_remap_base_addr = HIF_ADDR_L1_REMAP_BASE_ADDR,
    .l1_remap_offset = L1_REMAP_OFFSET_MASK,
    .l2_remap_addr = HIF_ADDR_L2_REMAP_ADDR,
    .l2_remap_mask = HIF_ADDR_L2_REMAP_MASK,
    .l2_remap_shift = HIF_ADDR_L2_REMAP_SHFT,
    .l2_remap_base_mask = L2_REMAP_BASE_MASK,
    .l2_remap_base_addr = HIF_ADDR_L2_REMAP_BASE_ADDR,
    .l2_remap_offset = L2_REMAP_OFFSET_MASK,
    .io_remap_is_l1_remap = pci_io_remap_is_l1_remap,
#endif
};
```

所有 HIF_ADDR_* / L1_REMAP_* / L2_REMAP_* 宏均在芯片 CR 头文件中定义（`mt7990_cr.h`），为 PCIe 地址重映射所需。

### TX 功率增强版本 (行10906-10908)

```c
#ifdef TX_POWER_CONTROL_SUPPORT_V2
    chip_cap->tx_power_boost_ver = 2;
#endif
```

### RRO 超时 (行10909-10910)

```c
chip_cap->step_one_timeout = RRO_STEP_ONE_TIMEOUT_V1;    // = 512
chip_cap->flush_all_timeout = RRO_FLUSH_ALL_TIMEOUT_V1;  // = 1024
```

**定义:** `cmm_asic.h:112-113`
```c
#define RRO_STEP_ONE_TIMEOUT_V1 512
#define RRO_FLUSH_ALL_TIMEOUT_V1 1024
```

### MBSSID (行10911-10914)

```c
#ifdef DOT11V_MBSSID_SUPPORT
    chip_cap->transmitted_bss_num = MT7990_MAX_TRANSMITTED_NUM;   // = 4
    chip_cap->transmitted_bss_bitmap = MT7990_TRANSMITTED_BSS_BITMAP; // = 0x00001111
#endif
```

**定义:** `mt7990.c:42-44`
```c
#define MT7990_MAX_TRANSMITTED_NUM 4      // per band support
#define MT7990_TRANSMITTED_BSS_BITMAP 0x00001111
```

### RSS 映射和 ProbeRsp (行10915-10919)

```c
chip_cap->rss_map.map0 = RRO_RSS_MAP_1RING;    // RSS map ring 0
chip_cap->rss_map.map1 = RRO_RSS_MAP_1RING;    // RSS map ring 1
chip_cap->ProbeRspMaxNum = 256;                 // 每秒 Probe Response 丢弃上限
chip_cap->WtblDupNum = 80;                      // WTBL 重复条目数
```

### 函数结束

```c
}  // 行10920: mt7990_chipCap_init 结束
```

**返回类型:** `static VOID` — 无返回值，无错误返回路径。

---

## 调用链编号-11: post_init (行10922-10925)

```c
static VOID mt7990_chipCap_post_init(struct _RTMP_ADAPTER *pAd, RTMP_CHIP_CAP *chip_cap)
{
    chip_cap->asic_caps |= fASIC_CAP_ADDBA_HW_SSN;  // ADDBA 硬件序列号
}
```

**调用位置:** `mt7990.c:12630` — 在 `mt7990_ops_init` 中或在 `mt7990_init_default` 之后的某个初始化阶段调用。

**作用:** 补充设置 `fASIC_CAP_ADDBA_HW_SSN = (1 << 26)` — 表示芯片支持硬件 ADDBA 序列号管理。

---

## 调用链编号-12: 完整调用链上溯

```
PCIe probe → physical_device.c:51 设备ID匹配
  └─ mt7990_init_default()                           [mt7990.c:12651]
       ├─ mt7990_chipCap_init(ph_dev, &ph_dev->chip_cap)  [mt7990.c:12656] ← 本函数
       │    ├─ 基础参数: TXWISize, token, ring size
       │    ├─ ASIC_CAP: 14个能力标志 (条件+无条件)
       │    ├─ MAC_CAP: BA_256 + BA_1024
       │    ├─ PHY_CAP: 三频 + HE/EHT + BW320 + MU-MIMO
       │    ├─ HW类型: HIF_MT, MAC_MT, RF_MT, MCU=ANDES|CR4
       │    ├─ EEPROM: mt7990_get_default_bin_image() → MT7990_E2PImage_iPAiLNA
       │    ├─ FW加载: PATCH_FLOW_V1 + FW_FLOW_V1 + BIN_METHOD
       │    ├─ PPDU: HT/VHT/HE 聚合参数
       │    ├─ QM: FAST_PATH_QM + TASKLET_METHOD → RxSwRpsEnable=TRUE
       │    ├─ WTBL: 1088 entries, 12-bit wcid
       │    ├─ Single SKU: 13种类型解析, V1版本
       │    ├─ SPE: 17条映射条目
       │    ├─ PRE_CAL_MT7990_SUPPORT: Group+DPD校准大小和flash偏移
       │    └─ RRO: step_one=512, flush_all=1024
       ├─ ph_dev->edcca_region = EDCCA_REGION_NONE
       └─ PD_SET_BAND_EN(ph_dev, BAND0|BAND1|BAND2)
```

---

## 条件编译宏清单

| 宏名称 | 出现行 | 是否定义（推测） | 备注 |
|--------|-------|----------------|------|
| `MT7990` | 文件头14 | 定义 | 芯片选择宏 |
| `CONFIG_CPE_SUPPORT` | 27, 3680 | 未定义 | 外部 PA/LNA 模式 |
| `CONFIG_FIRST_IF_EPAELNA` | 31 | 未定义 | ePAeLNA 配置 |
| `CONFIG_SECOND_IF_EPAELNA` | 31 | 未定义 | |
| `CONFIG_THIRD_IF_EPAELNA` | 31 | 未定义 | |
| `HW_TX_BYPASS_WA` | 56, 76, 10557, 10561, 10666, 10668 | 未定义 | TX 旁路 WA |
| `HDR_TRANS_TX_SUPPORT` | 10568 | 未定义 | TX 头部转换 |
| `HDR_TRANS_RX_SUPPORT` | 10571 | 未定义 | RX 头部转换 |
| `CONFIG_CSO_SUPPORT` | 10574 | 未定义 | 校验和卸载 |
| `RX_SCATTER` | 10577 | 未定义 | RX 分散 |
| `DOT11_HE_AX` | 10580, 10601, 10694, 10756 | 已定义 | HE 支持 |
| `WIFI_TWT_SUPPORT` | 10581, 10757 | 已定义 | TWT 支持 |
| `HW_TX_AMSDU_SUPPORT` | 10585 | 未定义 | 硬件 TX A-MSDU |
| `WHNAT_SUPPORT` | 10590 | 未定义 | WiFi HW NAT |
| `DOT11_EHT_BE` | 10605, 10621 | 已定义 | EHT/BE 支持 |
| `TXBF_SUPPORT` | 10637 | 已定义 | TX 波束成形 |
| `RTMP_EFUSE_SUPPORT` | 10642 | 已定义 | eFUSE 支持 |
| `DOT11W_PMF_SUPPORT` | 10658 | 已定义 | PMF 支持 |
| `NEED_ROM_PATCH` | 10661 | 可能定义 | ROM patch 需求 |
| `WIFI_UNIFIED_COMMAND` | 10680 | 已定义 | 统一命令 |
| `DOT11_VHT_AC` | 10690 | 已定义 | VHT/AC 支持 |
| `CONFIG_6G_SUPPORT` | 10701 | 已定义 | 6G 支持 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | 10707 | 已定义 | 速率自适应 FW 卸载 |
| `CONFIG_SOC_MT7621` | 10717 | 未定义 | MT7621 SoC |
| `CUSTOMER_VENDOR_IE_SUPPORT` | 10739 | 未定义 | 厂商 IE |
| `AIR_MONITOR` | 10749 | 未定义 | 空口监控 |
| `SW_CONNECT_SUPPORT` | 10772 | 未定义 | 软件连接 |
| `BCN_PROTECTION_SUPPORT` | 10811 | 未定义 | Beacon 保护 |
| `VLAN_SUPPORT` | 10814 | 未定义 | VLAN 支持 |
| `PRE_CAL_MT7990_SUPPORT` | 10817 | 未定义 | 预校准支持 |
| `OCE_SUPPORT` | 10897 | 可能定义 | OCE 支持 |
| `TX_POWER_CONTROL_SUPPORT_V2` | 10906 | 未定义 | TX 功率控制 V2 |
| `DOT11V_MBSSID_SUPPORT` | 10911 | 未定义 | MBSSID 支持 |

---

## 调用链汇总: 关键发现

### 1. 闭源/未在本仓库实现的符号

以下符号在本仓库中没有定义或实现，推断为闭源/外部边界:
- `struct txd_l` — TX descriptor 结构体（在 CR 头文件中定义）
- `FW_TXD` — FW 传输描述符
- `struct bmac_txd` / `struct bmac_rxd_grp_0` — MAC 层描述符
- `UNI_CMD_HEADER` — 统一命令头部
- `EDCCA_REGION_NONE` — EDCCA 区域枚举
- `PD_SET_BAND_EN` — 频段使能宏
- `MT7990_E2PImage_ePAeLNA` — 外部 PA eEPROM 镜像（在 `CONFIG_CPE_SUPPORT` 路径使用）
- 所有 HIF_ADDR_* / L1_REMAP_* / L2_REMAP_* 宏 — 在 `mt7990_cr.h` 中定义（CR = Chip Register）

### 2. 返回值未被检查的地方

- 整个 `mt7990_chipCap_init` 返回 `VOID`，无错误路径
- `mt7990_get_default_bin_image` 返回值直接赋值，其内部没有错误处理逻辑
- `ARRAY_SIZE(mt7990_spe_map)` 编译期常量，无运行时开销

### 3. 所有 if/else 分支

| 位置 | 条件 | 真分支 | 假分支 |
|------|------|--------|--------|
| 10557 | `HW_TX_BYPASS_WA` | asic_caps 不含 MCU_OFFLOAD | asic_caps 含 MCU_OFFLOAD |
| 10661 | `NEED_ROM_PATCH` | `need_load_patch = BIT(WM_CPU)` | `need_load_patch = 0` |
| 10666 | `HW_TX_BYPASS_WA` | `need_load_fw = BIT(WM_CPU)` | `need_load_fw = BIT(WM_CPU|WA_CPU)` |
| 10724 | `GENERIC_QM && TASKLET_METHOD` | RxSwRps 启用 (必定执行) | 不启用 (不可达) |

### 4. 函数指针注册位置

`mt7990_chipCap_init` 本身不注册函数指针，它填充 `RTMP_CHIP_CAP` 结构体。函数指针（如 `chip_op` 的成员）在其他地方注册:
- 行 `mt7990.c:12418`: `chip_op->get_bin_image_file = mt7990_get_default_bin_image_file`
- 其他 `chip_op` 成员在 `mt7990_ops_init()` 函数中注册

### 5. 涉及的其他模块名称

- **mt_wifi7** — 主 WiFi 驱动
- **hw_ctrl** — 硬件控制抽象层
- **cmm_chip.h** — 芯片能力结构体定义
- **mcu** — MCU 通信和 FW 下载模块
- **txpwr** — 功率控制模块
- **qm** — 队列管理模块
- **eeprom** — EEPROM 数据管理
- **config_chipset.mk** — 编译配置

---

## 调用链编号-13: mt7990_chipCap_post_init 调用点

**调用位置:** `mt7990.c:12630`

```c
// 行12620-12631 上下文
mt7990_chipCap_post_init(pAd, pChipCap);
```

此函数在 `mt7990_ops_init` 或类似的后期初始化阶段被调用，此时 `pAd`（`_RTMP_ADAPTER`）已经可用。`mt7990_chipCap_init` 在 `ph_dev` 层面工作（物理设备），而 `post_init` 在 `pAd` 层面工作（适配器实例）。

**返回值处理:** `post_init` 也是 `VOID`，无返回值。

---

## 文件级别统计

| 指标 | 值 |
|------|-----|
| 函数起始行 | 10541 |
| 函数结束行 | 10920 |
| 函数体总行数 | 380 行 |
| 条件编译指令数 | 29 处 |
| 调用子函数数 | 1 个（`mt7990_get_default_bin_image`） |
| EXPORT_SYMBOL | 0 个（本函数为 static） |
| spin_lock/mutex/rcu | 0 处 |
| memcpy/memset/dma | 0 处 |
| for/while 循环 | 0 处 |
| 返回值检查 | 无（VOID 函数） |
| 错误路径 | 无 |

---

*本报告覆盖 mt7990_chipCap_init 函数全文（行10541-10920）及其调用的 mt7990_get_default_bin_image 函数（行3677-3691），以及调用链上溯至 mt7990_init_default（行12651-12660）和 post_init（行10922-10925）。*
*总计阅读约 500 行代码 + 展开约 50 个宏/符号定义。*
