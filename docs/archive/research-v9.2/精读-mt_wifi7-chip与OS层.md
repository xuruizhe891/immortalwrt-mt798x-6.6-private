# mt_wifi7 chip/MT7992 层与 OS glue layer 精读

> 日期：2026-06-23
> 来源：代码阅读计划-24模块总览 第二层 2.4（下）
> 文件：package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/ + os/linux/

## 1. 文件结构概览

### 1.1 chip/mt7992/ 目录

| 文件 | 大小 | 行数 | 用途 |
|---|---|---|---|
| `mt7992.c` | 466 KB | 13528 | MT7992 芯片主代码：chip_op/arch_op 注册、SKU、calibration、TXBF、MuRumo、RX 路径解析 |
| `mt7992_dbg.c` | 209 KB | — | 芯片调试接口（iwpriv 命令实现） |
| `mt7992_ser.c` | 16 KB | 536 | System Error Recovery（L0.0/L0.5/L1.0/L10.0 级别恢复） |
| `rules.mk` | 201 B | — | 编译规则 |

- **没有独立的 `mt7992.h`** 在 chip/mt7992/ 目录下。头文件位于 `include/chip/mt7992.h`（326 行）。
- MT7992 没有独立的 `mac_mt/` 和 `mcu/` 子目录——MAC 和 MCU 代码在 `chip/mac_mt/` 和 `chip/mcu/` 中是芯片共享的。

### 1.2 chip/mac_mt/ 目录（芯片共享 MAC 层）

| 文件 | 大小 | 用途 |
|---|---|---|
| `mt_bmac.c` | 8.3 KB | BMAC 层：WMM→HW AC 队列映射表、RMAC RXD dump、TX power boost V2 |
| `mt_fmac.c` | 141 KB | FMAC 层：MAC 初始化、TX/RX 描述符组装、WTBL 管理、BA session 管理 |
| `rules.mk` | 125 B | 编译规则 |

### 1.3 chip/mcu/ 目录（芯片共享 MCU 层）

| 文件 | 大小 | 用途 |
|---|---|---|
| `andes_core.c` | 29 KB | Andes MCU 命令核心：cmd_msg 分配/队列/发送/BH 处理/重传/超时 |
| `andes_mt.c` | 191 KB | MT 平台 Andes MCU 适配：固件加载、事件分发、命令填充 |
| `cmm_fw_uni_cmd.c` | 1.17 MB | Unified Command 发送（最大的单个源文件） |
| `cmm_fw_uni_event.c` | 302 KB | Unified Event 接收处理 |
| `fw_cmd.c` | 191 KB | 传统固件命令（非 unified） |
| `mt_cmd.c` | 573 KB | MT 命令实现（channel switch、StaRec、key、power 等） |
| `mcu.c` | 1.5 KB | MCU 系统初始化/退出钩子（55 行，极小） |
| `mt_fdb.c` | 22 KB | MCU 转发数据库 |
| `wifi_md_coex.c` | 5.4 KB | WiFi/Modem 共存 |

### 1.4 chip/ 公共文件

| 文件 | 大小 | 用途 |
|---|---|---|
| `mt_cmm_mac.c` | 8.6 KB | MAC 公共代码：rate map、altx filter、CT resource 检查、PsPoll 组装、tmac_info offload 填充、WCID 类型检查 |

### 1.5 os/linux/ 目录（OS glue layer）

| 文件 | 大小 | 用途 |
|---|---|---|
| `rt_main_dev.c` | 28 KB | net_device 注册/注销、open/close、TX 入口、ioctl 分发 |
| `pci_main_dev.c` | 18 KB | PCI 驱动注册、probe/remove、模块加载/卸载 |
| `rt_linux.c` | 103 KB | OS 适配主体：timer、内存、netdev ops、tasklet、文件 I/O |
| `mt_data.c` | 39 KB | 数据路径：monitor 模式、RTMPSendPackets、ioctl prepare、RTMPFreeAdapter |
| `rt_profile.c` | 25 KB | L1/L2 profile 配置解析 |
| `rt_proc.c` | 18 KB | procfs 接口（CSI 数据） |
| `rt_rbus_pci_drv.c` | 3.2 KB | PCI 命令线程（RTPCICmdThread） |
| `rt_pci_rbus.c` | 4.0 KB | 中断处理入口（rt2860_interrupt） |
| `rt_rbus_pci_util.c` | 11 KB | DMA 操作、寄存器 I/O、PCI 配置空间访问 |
| `mt_linux.c` | 10 KB | 内核 API 封装层（debugfs、workqueue、crypto AEAD、firmware request） |
| `ap_ioctl.c` | 34 KB | AP 模式 ioctl/iwpriv 命令分发 |
| `sta_ioctl.c` | 92 KB | STA 模式 ioctl/iwpriv 命令分发 |
| `cfg80211/` | — | cfg80211 实现（11 个文件，总计 1.1 MB） |
| `multi_main_dev.c` | 2.3 KB | 多接口支持（MULTI_INF_SUPPORT） |
| `wbsys_main_dev.c` | 737 B | 平台设备注册桩（当前为空） |
| `rbus_prop_dev.c` | 1.0 KB | RBUS 平台设备属性 |
| `diag.c` | 54 KB | 诊断功能 |
| `trace.c` | 7.9 KB | tracepoint 实现 |
| `tm.c` | 5.3 KB | Tasklet 管理（tm_init/tm_exit） |
| `inf_ppa.c` | 1.6 KB | PPA（Packet Processing Accelerator）接口 |
| `mt_fwdump.c` | 4.5 KB | 固件 dump |
| `android_priv_cmd.c` | 2.7 KB | Android private command |

### 1.6 include/ 头文件结构

```
include/
├── chip/          — 芯片定义（mt7992.h, mt7992_cr.h, mt7992_ser.h, mac.h, mac_mt/, mt7992_coda/）
├── mcu/           — MCU 头文件（andes_core.h, andes_mt.h, fwdl.h, mcu.h, mt_cmd.h, mt_fdb.h）
├── hif/           — HIF 头文件（hif_base.h, hif.h, mt_hif_pci.h）
├── hw_ctrl/       — 硬件控制
├── os/            — OS 适配（hwifi_main.h 等）
├── firmware.h     — 固件定义
├── eeprom.h       — EEPROM
├── efuse.h        — eFuse
├── mlme.h         — MLME
├── he.h / eht.h   — HE/EHT (WiFi 6/7)
└── ... (共 115 个头文件/目录)
```

---

## 2. MT7992 芯片初始化

### 2.1 mt7992_init 流程

**入口**：`mt7992_init_default()` → `mt7992_chipCap_init()` →（后续）`mt7992_init()`

#### 2.1.1 mt7992_init_default()（L13517-13526）

```
mt7992_init_default(ph_dev_obj)
  ├── mt7992_chipCap_init(ph_dev, &ph_dev->chip_cap)  // 填充芯片能力
  ├── ph_dev->edcca_region = EDCCA_REGION_NONE
  └── PD_SET_BAND_EN(ph_dev, BAND0|BAND1|BAND2)       // 启用 3 个频段
```

此函数在驱动 probe 阶段被调用，用于设置 `physical_device` 的芯片能力，发生在 `RTMPAllocAdapterBlock` → `RTMPChipOpInit` 链路中。

#### 2.1.2 mt7992_chipCap_init()（L11490-11669）

关键能力设置：

| 字段 | 值 | 说明 |
|---|---|---|
| `TXWISize` | `LMAC_TXD_MAX_SIZE` | TX 描述符大小 |
| `RXWISize` | 28 | RX 描述符大小 |
| `rx_hw_hdr_len` | 0x60 | RX 硬件头长度 |
| `tx_ring_size` | 1024 | TX ring 大小 |
| `tkn_info.token_tx_cnt` | 8192 | TX token 总数 |
| `tkn_info.band0_token_cnt` | 2048 | Band0 token 数 |
| `tkn_info.hw_tx_token_cnt` | 7168 | 硬件 TX token |
| `tkn_info.token_rx_cnt` | 7168 | RX token |
| `MCUType` | `ANDES \| CR4` | MCU 类型 |
| `hif_type` | `HIF_MT` | HIF 类型 |
| `mac_type` | `MAC_MT` | MAC 类型 |
| `rf_type` | `RF_MT` | RF 类型 |
| `MaxNumOfRfId` | 127 | 最大 RF ID |
| `pfmu_num_max` | 84 | TXBF profile 最大数 |
| `asic_caps` | PMF_ENC\|MCS_LUT\|CT\|HW_DAMSDU\|MCU_OFFLOAD\|DBDC\|SEPARATE_DBDC\|TWO_PCIE\|TXCMD\|FW_RESTART_POLLING\|ADV_SECURITY\|HW_ADMISSION_CTRL | ASIC 能力位 |
| `phy_caps` | 24G\|5G\|6G\|HT\|VHT\|HE\|TXBF\|LDPC\|BW40\|BW80\|BW160C\|BW160NC\|DL_MUMIMO\|UL_MUMIMO\|HE_DL_MUOFDMA\|HE_UL_MUOFDMA\|HE_ER_SU | PHY 能力位 |
| `EHT` | `fPHY_CAP_EHT \| fPHY_CAP_BW320` | EHT (WiFi 7) 支持 |
| `need_load_fw` | `BIT(WM_CPU) \| BIT(WA_CPU)` | 需加载 WM + WA 固件 |
| `need_load_patch` | `BIT(WM_CPU)` | 需加载 WM ROM patch |
| `fw_format` | `FW_FORMAT_V3` | 固件格式 V3 |
| `patch_format` | `PATCH_FORMAT_V2` | Patch 格式 V2 |
| `load_fw_method` | `BIT(BIN_METHOD)` | BIN 文件方式加载 |
| `uni_cmd_support` | `TRUE` | 支持 Unified Command |
| `qos.WmmHwNum` | 4 | 硬件 WMM 队列数 |
| `rx_qm` | `GENERIC_QM` | 通用队列管理 |
| `qm` | `FAST_PATH_QM` | 快速路径队列管理 |
| `qm_tm` | `TASKLET_METHOD` | tasklet 方式 |
| `APPSMode` | `APPS_MODE2` | 应用处理器省电模式 2 |
| `CtParseLen` | `CT_PARSE_PAYLOAD_LEN` | Cut-Through 解析长度 |
| `EEPROM_DEFAULT_BIN` | `mt7992_get_default_bin_image()` | 默认 EEPROM 二进制 |
| `efuse_total_bank_num` | 17 | eFuse 总 bank 数 |
| `SnrFormula` | `SNR_FORMULA4` | SNR 计算公式 4 |

#### 2.1.3 mt7992_init()（L13478-13515）

```
mt7992_init(pAd)
  ├── mt7992_mcs_nss_cap_init()           // 初始化 MCS/NSS 能力
  ├── mt7992_chipOp_init(pAd, &mt7992_chip_op)   // 填充 chip_op 函数表
  ├── hc_register_chip_ops(ctrl, &mt7992_chip_op) // 注册 chip_op
  ├── mt7992_archOp_init(pAd, arch_ops)           // 填充 arch_ops 函数表
  ├── mt7992_chip_dbg_init(chip_dbg)              // 初始化调试接口
  ├── mt7992_hif_ctrl_init(pAd)                   // HIF 控制（空函数）
  ├── mt_phy_probe(pAd)                           // PHY 探测
  ├── mt7992_chipCap_post_init(pAd, chip_cap)     // 后置初始化（加 ADDBA_HW_SSN）
  ├── mt7992_chipOp_post_init(pAd, chip_ops)      // 后置初始化（空函数）
  ├── RTMP_DRS_ALG_INIT(pAd, RATE_ALG_AGBS)       // 速率自适应算法 AGBS
  ├── sku = mt7992_get_sku_decision(pAd)          // SKU 判定
  │   └── 返回 MT7992_SKU_BE7200_MT7975_MT7979（硬编码）
  ├── if (sku == BE7200_7975_7979 || BE7200_7975_7977)
  │   └── BW80DedicatedZWSupport = TRUE           // 80MHz 专用零等待 DFS
  ├── pAd->fgQAtoolBatchDumpSupport = TRUE
  └── pAd->vow_gen.VOW_GEN = VOW_GEN_BESRA        // VOW 生成 BESRA
```

### 2.2 BBP/RF calibration

#### 2.2.1 init_mac_cr() 和 BBPInit()

- **`init_mac_cr()`（L1105-1108）**：**空函数**，仅打印 debug 日志。MAC CR 初始化由固件完成。
- **`BBPInit()`（L1110-1156）**：**几乎为空**，仅设置默认参数（Band0=2.4G CH1 BW20 2T，如果 DBDC 则 Band1=5G CH36 BW20 2T）并打印 "todo"。实际 BBP 初始化由固件完成。

这说明 MT7992 的 BBP/RF 初始化完全由 WM/WA 固件负责，驱动仅负责发送 MCU 命令。

#### 2.2.2 DPD/Flatness Pre-Calibration

`mt7992_apply_dpd_flatness_data()`（L537-695）：

- 在 `switch_channel()` 中被调用（`PRE_CAL_MT7992_SUPPORT` 条件下）
- 读取 EEPROM `PRECAL_INDICATION_BYTE`（0x1A5）检查 DPD pre-cal 是否完成
- 根据频段（2G/5G/6G）和带宽（20/80/160）查找对应的中心频率
- 从 flash 读取 DPD+Flatness 校准数据，通过 `MtCmdSetDpdFlatnessCal_7992()` MCU 命令发送给固件
- 2G 频段使用 `TX_DPD_FLATNESS_CAL`，5G 使用 `TX_DPD_FLATNESS_CAL_A5`（或 `_A5_MEM` for 80/160），6G 使用 `TX_DPD_FLATNESS_CAL_A6`（或 `_A6_MEM`）

#### 2.2.3 ATE Group/DPD Pre-Cal

- `mt7992_ate_group_prek()`（L3272）：ATE 模式 Group pre-calibration
- `mt7992_ate_dpd_prek()`（L3337）：ATE 模式 DPD pre-calibration
- `MtATE_Dump_Group_PreCal_7992()` / `MtATE_Dump_DPD_PreCal_7992()`：dump 校准数据

#### 2.2.4 iBF Phase Calibration

TXBF（Transmit Beamforming）相关校准函数链：
- `mt7992_ibf_phase_cal_init()`（L5802）：初始化 iBF phase 校准
- `mt7992_ibf_phase_cal_report()`（L5443）：校准结果报告
- `mt7992_ibf_phase_comp()`（L5765）：phase 补偿
- `mt7992_ibf_phase_cal_e2p_update()`（L5891）：更新 EEPROM
- `mt7992_ibf_phase_free_mem()`（L6161）：释放内存

iBF 校准 EEPROM 偏移表：`au2Mt7992IBfCalEEPROMOffset[13]`（L5874）

#### 2.2.5 Cal-Free IC 检查

`is_cal_free_ic()`（L926-1014）：根据 SKU 检查 ADIE（Analog Die）的 efuse 数据是否有效，判断是否为 cal-free IC。

支持的 ADIE 组合：
- MT7975 + MT7979（SKU BE7200）
- MT7978 + MT7979（SKU BE6500）
- MT7976G + MT7977（SKU BE7200）
- MT7975 + MT7977（SKU BE7200）
- MT7976C（SKU BE5040）

### 2.3 频段配置

#### 2.3.1 频段选择

`mt7992_get_band_select_from_eeprom()`（L1283-1318）：
- 从 EEPROM offset 0x190/0x191 读取频段选择位
- Band0: `BAND_SELECT_MASK_B0`（bits 0-2）
- Band1: `BAND_SELECT_MASK_B1`（bits 3-5）
- Band2: `BAND_SELECT_MASK_B2`（bits 0-2 @ offset 0x191）

#### 2.3.2 天线配置

`antenna_default_reset()`（L1158-1281）：
- 从 EEPROM 读取 TX/RX path 配置
- `RfIcType = RFIC_7992`
- 根据 band_idx 读取不同的 EEPROM offset 获取 TxPath/RxPath/NSS
- 对所有 BSS/STA 限制 TX/RX stream 不超过 max_nss
- 支持 HE/EHT NSS 配置

#### 2.3.3 信道切换

`switch_channel()`（L700-751）：
1. 更新 `cap->channelbw`
2. `MtPwrLimitTblChProc()` — 更新功率限制表（SINGLE_SKU_V2）
3. `mt7992_apply_dpd_flatness_data()` — 应用 DPD 校准（PRE_CAL_MT7992_SUPPORT）
4. **Unified Command 路径**：`UniCmdChannelSwitch()` + `UniCmdSetTxRxPath()`
   **传统路径**：`MtCmdChannelSwitch()` + `MtCmdSetTxRxPath()`
5. `EDCCAInit()` — 初始化 EDCCA（非扫描时）
6. 更新 `pAd->LatchRfRegs.Channel`

`set_RxStream()`（L754-769）：设置 RX path bitmask，通过 `MtCmdSetRxPath()` 发送 MCU 命令。

### 2.4 DBDC 配置

MT7992 支持 DBDC（Dual Band Dual Concurrent），通过以下机制：

- `chip_cap->asic_caps |= fASIC_CAP_DBDC | fASIC_CAP_SEPARATE_DBDC`（L11537-11538）
- `BBPInit()` 检查 `pAd->CommonCfg.dbdc_mode`，如启用则配置 Band1（5G CH36）
- `mt7992_get_wf_path_comb()`（L11886-11911）：获取 WF path 组合，但当前 `wf_path_begin[3] = {0, 0, 0}` — 所有 band 的 path 从 0 开始
- `hwifi_init_hw_ring_setting()` — 初始化硬件 ring 设置（chip_op->init_hw_ring_setting）
- Band 启用由 `PD_SET_BAND_EN(ph_dev, BAND0|BAND1|BAND2)` 在 `mt7992_init_default()` 中设置

### 2.5 TX 功率/SKU

#### 2.5.1 SKU 决策（v8.1 硬编码）

`mt7992_get_sku_decision()`（L816-823）：

```c
/* rz: v8.1 | SKU hardcoded BE7200 | TL-7DR7230 v2 | CRITICAL
 * reason: strap 寄存器读取不稳定，导致 BE6500/BE7200 双值
 * history: v5.1 硬编码 → 0621V2 仓库重建后回退 → v8.1 重新恢复
 * depends: MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin
 * protect: merge=ours
 */
static UINT32 mt7992_get_sku_decision(RTMP_ADAPTER *ad)
{
    return MT7992_SKU_BE7200_MT7975_MT7979;  // 0x1
}
```

SKU 类型定义（mt7992.h L21-27）：

| SKU ID | 值 | 组合 |
|---|---|---|
| `MT7992_SKU_BE7200_MT7975_MT7979` | 0x1 | BE7200, MT7975+MT7979, iPAiLNA |
| `MT7992_SKU_BE6500_MT7978_MT7979` | 0x2 | BE6500, MT7978+MT7979 |
| `MT7992_SKU_BE7200_MT7976G_MT7977` | 0x4 | BE7200, MT7976G+MT7977 |
| `MT7992_SKU_BE7200_MT7975_MT7977` | 0x5 | BE7200, MT7975+MT7977 |
| `MT7992_SKU_BE5040_MT7976C` | 0x6 | BE5040, MT7976C |
| `MT7992_SKU_BE5040_MT7976DA` | 0x8 | BE5040, MT7976DA |

#### 2.5.2 TX 功率控制

- `mt7992_set_mgmt_pkt_txpwr_prctg()`（L3151）：设置管理帧 TX 功率百分比
- `mtb_txpower_boost_v2()`（mt_bmac.c L158）：TX power boost V2，通过 `TxPwrUpCtrl()` 配置
- `mt7992_txd_post_process()`（L11873-11884）：TXD 后处理——对 HE 速率的 Beacon 帧设置 FBCZ（Force BSS Color Zero）位
- `mt7992_write_tmac_info_fixed_rate()`（L11258）：TMAC TXD 定速写入

#### 2.5.3 Power Limit Table

- `MtPwrLimitTblChProc()` 在 `switch_channel()` 中调用，根据频段/信道更新功率限制表
- SKU 表索引通过 `mt7992_get_sku_tbl_idx()`（L1469）获取
- `mt7992_Config_Effuse_Country()`（L1494）：从 eFuse 读取国家码配置

#### 2.5.4 固件/EEPROM 文件

| 文件名 | 用途 |
|---|---|
| `WIFI_RAM_CODE_MT7992.bin` | WM CPU 固件 |
| `MT7992_WACPU_RAM_CODE_release.bin` | WA CPU 固件 |
| `mt7992_patch_e1_hdr.bin` / `mt7992_patch_e2_hdr.bin` | ROM patch |
| `MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin` | **当前使用的 EEPROM**（SKU 0x1） |
| `MT7992_EEPROM.bin` | 默认 EEPROM |

---

## 3. MAC 层

### 3.1 MAC 初始化

MT7992 的 MAC 初始化采用 **固件驱动** 模式：

- `init_mac_cr()` 是空函数——MAC 寄存器初始化由 WM 固件完成
- `BBPInit()` 是桩函数——BBP 初始化由 WA 固件完成
- 驱动通过 MCU 命令与固件交互完成所有 MAC/BBP 配置

### 3.2 MAC 层架构（BMAC + FMAC）

MT7992 采用分层 MAC 架构：

**BMAC（Basic MAC，`mt_bmac.c`）**：
- WMM 软件队列→硬件 AC 队列映射表 `bmac_wmm_swq_2_hw_ac_que[4][4]`
  - Band0: TxQ_IDX_AC0~AC3
  - Band1: TxQ_IDX_AC10~AC13
  - Band2: TxQ_IDX_AC20~AC23
  - Band3: TxQ_IDX_AC30~AC33
- `mtb_dump_rmac_info()`：RMAC RXD dump（根据 pkt_type 分发）
- `mtb_dump_rxinfo()`：RXINFO 字段 dump（BA, DATA, FRAG, U2M, Mcast, Bcast, MyBss, CRC, CipherErr, AMSDU, HTC, RSSI, L2PAD, AMPDU, Decrypted 等）
- TX power boost V2 接口

**FMAC（Full MAC，`mt_fmac.c`，141 KB）**：
- MAC 初始化、TX/RX 描述符组装
- WTBL（Wireless Table）管理
- BA（Block Ack）session 管理
- StaRec/BSSRec 配置

### 3.3 寄存器配置

MT7992 使用 **PCIE CHIP CR Mapping** 进行寄存器访问：

`mt7992_mac_cr_range[]`（L241-338）：将总线地址映射到芯片寄存器地址。

PCI I/O remap 机制（L6211-6300）：
- **L1 remap**：通过 `HIF_ADDR_L1_REMAP_ADDR` 进行一级地址重映射
- **L2 remap**：通过 `HIF_ADDR_L2_REMAP_ADDR` 进行二级地址重映射
- `pci_io_remap_is_l1_remap()`：判断是否需要 L1 remap
- `pci_io_remap_read32()` / `pci_io_remap_write32()`：带 remap 的 32 位寄存器读写

`mt7992_bus_info`（L11470-11488）：
```c
struct bus_info mt7992_bus_info = {
    .bus2chip = mt7992_mac_cr_range,
    .max_static_map_addr = 0x001c0000,
    .l1_remap_addr = HIF_ADDR_L1_REMAP_ADDR,
    .l2_remap_addr = HIF_ADDR_L2_REMAP_ADDR,
    ...
};
```

### 3.4 中断处理

#### 3.4.1 中断源定义（mt7992.c L51-109）

```c
// TX done 中断（HW_TX_BYPASS_WA 模式下使用 ring 0-4,16,17；否则使用 ring 16-20）
HOST_DMA0_INT_STA_TX_DONE

// RX data done 中断（ring 4,5）
HOST_DMA0_INT_STA_RX_DATA_DONE

// RX event done 中断（HW_TX_BYPASS_WA: ring 0,6,7；否则 ring 0-3）
HOST_DMA0_INT_STA_RX_EVENT_DONE

// 子系统中断
HOST_DMA0_INT_STA_SUBSYS

// MCU→Host 软件中断
HOST_DMA0_INT_STA_MCU2HOST_SW
```

#### 3.4.2 中断处理流程

```
rt2860_interrupt(irq, dev_instance)           [rt_pci_rbus.c]
  ├── if (MSI) → pci_handle_msi_irq()
  └── else     → pci_handle_irq()
```

- 支持多中断模式（`MULTI_INTR_SUPPORT`）：4 个中断向量分别处理
- FW own/clear own 机制用于省电：
  - `HOST_SET_FW_OWN_MASK` / `HOST_CLR_FW_OWN_MASK`
  - `HOST_FW_OWN_SYNC_MASK` / `HOST_FW_OWN_CLR_STAT_MASK`

### 3.5 BA（Block Ack）管理

- `mt7992_reset_rro_entry()`（L11913-12010）：RRO（Rx Reorder）entry 重置
  - 支持 MLO（Multi-Link Operation）下的 BA session 管理
  - 通过 PN check 控制 BA session 的删除和重建
  - 调用 `RTMP_DEL_BA_SESSION_FROM_ASIC` / `RTMP_ADD_BA_SESSION_TO_ASIC`
  - 支持 NPU WiFi offload（`TCSUPPORT_NPU_WIFI_OFFLOAD`）

- `mt7992_extra_action()`（L12012-12215）：芯片额外动作处理
  - `CHIP_EXTRA_ACTION_ICV_ERROR`：处理 ICV（Integrity Check Value）错误
  - 检测到 ICV 错误后，标记 BA entry，重置 BA session
  - 支持 MLO 场景下的 ICV 错误处理

- `mt7992_update_ampdu_raw_counters()`（L3945-4027）：更新 AMPDU 原始计数器

- `chip_cap->mac_caps |= fMAC_CAP_BA_256`（HE 模式，L11551）
- `chip_cap->mac_caps |= fMAC_CAP_BA_1024`（EHT 模式，L11555）

---

## 4. MCU 命令

### 4.1 命令格式

#### 4.1.1 命令头

- **传统命令头**：`FW_TXD` + `struct bmac_txd`（`chip_cap->cmd_header_len`）
- **Unified Command 头**：`UNI_CMD_HEADER` + `TMAC_TXD_L`（`chip_cap->uni_cmd_header_len`）
- 最大 in-band 命令长度：`2048 - uni_cmd_header_len - cmd_padding_len`
- 命令 padding：0 字节

#### 4.1.2 命令消息结构

`struct cmd_msg`（andes_core.c）包含：
- `net_pkt`：承载命令数据的网络数据包
- `seq`：序列号（1-15，循环使用）
- `attr`：命令属性（type, ext_type, mcu_dest, ctrl flags, wait_ms_time, expect_size, rsp handler）
- `state`：消息状态（tx_start, wait_cmd_out_and_ack, wait_ack, tx_done, tx_kickout_fail, tx_timeout_fail, tx_retransmit）
- `retry_times`：重传次数（`CMD_MSG_RETRANSMIT_TIMES`）
- `ack_done`：completion 用于等待 FW 响应

#### 4.1.3 MCU 队列

`MCU_CTRL` 包含 6 个队列，每个有独立 spinlock：
- `txq`：待发送命令队列
- `rxq`：接收队列
- `ackq`：等待 ACK 队列
- `kickq`：kick-out 队列
- `tx_doneq`：发送完成队列
- `rx_doneq`：接收完成队列

### 4.2 关键 MCU 命令

#### 4.2.1 命令发送流程

```
MtCmdSendMsg(ad, msg)                        [andes_core.c L1007]
  └── AndesSendCmdMsg(ad, msg)               [_AndesSendCmdMsg L745]
       ├── 检查上下文（不能在中断中发送同步命令）
       ├── 检查 adapter flags（MCU_SEND_IN_BAND_CMD, NIC_NOT_EXIST, SUSPEND）
       ├── AndesQueueTailCmdMsg(&ctl->txq, msg, tx_start)
       ├── AndesDequeueAndKickOutCmdMsgs(ad)  [L650]
       │   ├── 从 txq 取出 msg
       │   ├── 分配 seq（AndesGetCmdMsgSeq）
       │   ├── 填充命令头（fill_cmd_header / fill_uni_cmd_header）
       │   ├── 复制 retry_pkt
       │   └── 调用 hif_mcu 发送
       └── 如果需要等待响应：
           ├── AndesWaitForCompleteTimeout(msg, wait_ms_time)
           ├── 超时处理：记录 FwCmdTimeoutRecord，检查异常类型
           │   ├── 如果 SER 期间：抑制打印
           │   ├── 如果 FW 异常：Show_FwDbgInfo, Show_CoreDump
           │   └── 如果需要 WF reset：触发 wf_reset_thread
           └── 成功：从 ackq 取消链接，放入 tx_doneq
```

#### 4.2.2 响应处理

```
AndesCmdMsgBh(param)                         [andes_core.c L467]
  // tasklet 底半部处理
  ├── while (msg = AndesDequeueCmdMsg(&ctl->rx_doneq))
  │   ├── AndesRxProcessCmdMsg(ad, msg)  → hif_rx_event_process(ad, rx_msg)
  │   └── AndesFreeCmdMsg(msg)
  ├── while (msg = AndesDequeueCmdMsg(&ctl->tx_doneq))
  │   └── AndesFreeCmdMsg(msg)
  └── AndesBhSchedule(ad)  // 如果还有待处理，重新调度 tasklet
```

#### 4.2.3 关键命令列表

| 命令 | 函数 | 用途 |
|---|---|---|
| Channel Switch | `UniCmdChannelSwitch()` / `MtCmdChannelSwitch()` | 信道切换 |
| TX/RX Path | `UniCmdSetTxRxPath()` / `MtCmdSetTxRxPath()` | 设置收发天线 |
| RX Path | `MtCmdSetRxPath()` | 设置 RX path bitmask |
| DPD Flatness Cal | `MtCmdSetDpdFlatnessCal_7992()` | DPD 校准数据加载 |
| RX Stat | `mt_cmd_get_rx_stat()` / `mt_cmd_get_rx_stat_all()` | 获取 RX 统计 |
| SER | `UniCmdSER()` | System Error Recovery 触发 |
| StaRec Update | `MtAsicSetStaRecByFw()` | Station Record 更新 |
| BSS Config | `MtAsicSetDevMacByFw()` / `MtAsicSetBssidByFw()` | BSS MAC/BSSID 设置 |
| Key Install | `fill_key_install_cmd_v2()` / `fill_key_install_uni_cmd_v2()` | 密钥安装 |
| WTBL Init | `mtf_init_wtbl()` | WTBL 初始化 |
| BA Session | `MtAsicUpdateBASessionOffloadByFw()` | BA session 更新 |
| Beacon Update | `MtUpdateBcnToMcuV2()` | Beacon 更新（MBSSID） |
| WMM Param | `MtAsicSetWmmParam()` / `MtAsicUniCmdSetWmmParam()` | WMM 参数 |
| EDCA Param | `MtAsicSetEdcaParm()` | EDCA 参数 |
| Slot Time | `MtAsicSetSlotTime()` | 时隙时间 |
| Power Limit | `MtPwrLimitTblChProc()` | 功率限制表更新 |
| PER | `MtCmdGetPER()` | 获取 PER |
| TMR Cal | `MtfSetTmrCal()` | TMR 校准 |

#### 4.2.4 MCU 系统初始化

`ChipOpsMCUHook()`（mcu.c L43-54）：
```c
pChipOps->FwInit = hif_mcu_fw_init;
pChipOps->FwExit = hif_mcu_fw_exit;
pChipOps->MtCmdTx = AndesSendCmdMsg;   // 命令发送入口
pChipOps->MCUCtrlInit = AndesCtrlInit;
pChipOps->MCUCtrlExit = AndesCtrlExit;
```

`AndesCtrlInit()`（andes_core.c L544-583）：
- 初始化 6 个队列 + spinlock
- 初始化 tasklet `cmd_msg_task`（回调 `AndesCmdMsgBh`）
- 调用 `hif_mcu_init()` 进行 HIF 层 MCU 初始化
- 设置 `MCU_INIT` 标志

---

## 5. OS Linux glue layer

### 5.1 net_device 注册

#### 5.1.1 PCI 驱动注册

```
module_init(rt_pci_init_module)               [pci_main_dev.c L679]
  └── pci_register_driver(&rt_pci_driver)
      ├── id_table: rt_pci_tbl  → {PCI_DEVICE(MTK_PCI_VENDOR_ID, NICBELLWETHER_PCIe_DEVICE_ID)}
      ├── probe:    rt_pci_probe
      ├── remove:   rt_pci_remove
      └── suspend/resume: rt_pci_suspend/rt_pci_resume
```

#### 5.1.2 PCI probe 流程

```
rt_pci_probe(pdev, pci_id)                    [pci_main_dev.c L350]
  ├── mt_pci_dev_set(pdev, &csr_addr)         [L231]
  │   ├── pci_enable_device()
  │   ├── pci_set_dma_mask(32-bit)            // 32 位 DMA
  │   ├── pci_request_regions()
  │   ├── ioremap(bar0)                       // 映射寄存器空间
  │   └── pci_set_master()
  ├── os_alloc_mem(os_cookie)
  ├── RTMPAllocAdapterBlock(handle, &pAd, RTMP_DEV_INF_PCIE)
  │   └── 内部调用 mt7992_init_default() 设置 chip_cap
  ├── RTMP_DRIVER_PCI_CSR_SET(pAd, csr_addr)
  ├── RTMP_DRIVER_PCIE_INIT(pAd, &pci_config, pdev)
  ├── RtmpPhyNetDevInit(pAd, &netDevHook)     [rt_main_dev.c L555]
  │   ├── RTMP_DRIVER_MAIN_INF_CREATE(pAd, &net_dev)
  │   ├── 设置 netDevHook:
  │   │   .open = main_virtual_if_open
  │   │   .stop = main_virtual_if_close
  │   │   .xmit = rt28xx_send_packets        // TX 入口
  │   │   .ioctl = rt28xx_ioctl
  │   │   .get_stats = RT28xx_get_ether_stats
  │   └── RTMP_OS_NETDEV_SET_PRIV(net_dev, pAd)
  ├── net_dev->irq = pdev->irq
  ├── net_dev->base_addr = csr_addr
  ├── pci_hif_chip_init()
  ├── RTMP_DRIVER_CHIP_PREPARE(pAd)           // 芯片准备
  ├── RtmpOSNetDevAttach(OpMode, net_dev, &netDevHook)  // 注册 net_device
  └── PRE_ASSIGN_MAC_ADDR: 从 EEPROM 读取 MAC 地址设置
```

#### 5.1.3 net_device open/close

**Open（`mt_wifi_open`，rt_main_dev.c L259）**：
```
mt_wifi_open(dev)
  ├── RTMP_DRIVER_MCU_SLEEP_CLEAR(pAd)
  ├── WLAN_HOOK_CALL(WLAN_HOOK_SYS_UP)
  ├── mt_service_open(pAd)
  ├── mt_wifi_init(pAd, mac, hostname)        // 核心：芯片初始化
  │   ├── 固件加载（WM + WA + ROM patch）
  │   ├── EEPROM/eFuse 读取
  │   ├── MCU 初始化
  │   ├── HIF 初始化（PCI DMA ring）
  │   └── 调用 mt7992_init(pAd)
  ├── RT28xx_MBSS_Init(pAd, net_dev)          // MBSS 虚拟接口
  ├── RTMP_DRIVER_CFG80211_START(pAd)         // cfg80211
  ├── mt_service_initialize(pAd)
  └── RTMPDrvOpen(pAd)                        // 启动驱动（注册中断、启动 tasklet）
```

**Close（`mt_wifi_close`，rt_main_dev.c L213）**：
```
mt_wifi_close(dev)
  ├── csi_support_deinit(pAd)
  ├── RTMPDrvClose(pAd, net_dev)              // 停止驱动（注销中断、停止 tasklet）
  ├── mt_service_close(pAd)
  ├── deinit_wifi_md_coex(pAd)
  └── WLAN_HOOK_CALL(WLAN_HOOK_SYS_DOWN)
```

**Virtual IF up/down**：
- `virtual_if_up_handler()`：调用 `wdev_do_open(wdev)`
- `virtual_if_down_handler()`：调用 `wdev_do_close(wdev)`
- `virtual_if_init_handler()`：首次 open 时调用 `mt_wifi_open()`
- `virtual_if_deinit_handler()`：最后一个 close 时调用 `mt_wifi_close()`

### 5.2 中断处理

#### 5.2.1 中断注册

中断在 `RTMPDrvOpen()` → 内部调用 `request_irq()` 注册，处理函数为 `rt2860_interrupt`。

#### 5.2.2 中断处理流程

```
rt2860_interrupt(irq, dev_instance)           [rt_pci_rbus.c L43]
  ├── if (MSI) → pci_handle_msi_irq(irq, dev_instance)
  └── else     → pci_handle_irq(dev_instance)
  └── return IRQ_HANDLED
```

多中断模式（`MULTI_INTR_SUPPORT`）支持 4 个中断向量：
- `rt2860_multi_interrupt` → `pci_handle_multi_irq()`
- `rt2860_multi_interrupt_2nd` → `pci_handle_multi_irq_2nd()`
- `rt2860_multi_interrupt_3rd` → `pci_handle_multi_irq_3rd()`
- `rt2860_multi_interrupt_4th` → `pci_handle_multi_irq_4th()`

#### 5.2.3 PCI 命令线程

`RTPCICmdThread()`（rt_rbus_pci_drv.c L28-108）：
- 内核线程，处理命令队列 `pAd->CmdQ`
- 循环等待 `RtmpOSTaskWait()`，被唤醒后调用 `CMDHandler(pAd)`
- 退出时清理命令队列

### 5.3 DMA 描述符

#### 5.3.1 DMA 内存分配

`RtmpAllocDescBuf()`（rt_rbus_pci_util.c L30-46）：
- 使用 `dma_zalloc_coherent()` 分配一致性 DMA 内存
- 用于 TX/RX/Mgmt 描述符

`linux_pci_map_single()`（L110-141）：
- `dma_map_single()` 将虚拟地址映射为 DMA 地址
- TX: mgmt packets (sd_idx=0), data packets (sd_idx=1)
- RX: sd_idx=-1

`linux_pci_unmap_single()`（L143-156）：
- `dma_unmap_single()` 解除 DMA 映射

#### 5.3.2 寄存器 I/O

`rt_rbus_pci_util.c` 提供寄存器读写封装：
- `RTMP_PCI_Writel/Writew/Writeb` → `writel/writew/writeb`
- `RTMP_PCI_Readl/Readw/Readb` → `readl/readw/readb`
- PCI 配置空间：`RtmpOsPciConfigReadWord/WriteWord/ReadDWord/WriteDWord`
- MSI：`RtmpOsPciMsiEnable/Disable`

#### 5.3.3 Token TX 机制

MT7992 使用 Token-based TX 机制（Cut-Through）：
- `chip_cap->tkn_info.feature = TOKEN_TX`
- `token_tx_cnt = 8192`，`band0_token_cnt = 2048`，`hw_tx_token_cnt = 7168`
- `token_rx_cnt = 7168`
- `low_water_mark = 5`

`mt_ct_get_hw_resource_free_num()`（mt_cmm_mac.c L184-222）：
- 检查 TX ring 和 token 队列的空闲数量
- 如果低于水位线，返回 `NDIS_STATUS_RESOURCES` 或 `NDIS_STATUS_FAILURE`
- 使用 `pci_get_tx_resource_free_num_nolock()` 和 `token_tx_get_free_cnt()`

### 5.4 procfs/debugfs

#### 5.4.1 procfs（rt_proc.c）

当前 procfs 仅实现 CSI（Channel State Information）接口：
- `/proc/net/wlan/csi_debug_N` — CSI 调试信息
- `/proc/net/wlan/csi_data_N` — CSI 数据读取
- `csi_proc_init()` / `csi_proc_deinit()` — 创建/删除 proc 条目

#### 5.4.2 debugfs（mt_linux.c）

`mt_linux.c` 提供内核 API 封装（`MT_WIFI_COMMON_SUPPORT`）：
- `mt_debugfs_create_file/dir` — debugfs 文件/目录创建
- `mt_debugfs_remove/remove_recursive` — debugfs 移除
- `mt_debugfs_lookup` — debugfs 查找
- `mt_idr_alloc/find/remove` — IDR 管理
- `mt_firmware_request_nowarn` — 固件请求
- `mt_alloc_workqueue/destroy_workqueue` — 工作队列
- `mt_init_delayed_work/queue_delayed_work/flush_workqueue` — 延迟工作
- `mt_register_oom_notifier/unregister_oom_notifier` — OOM 通知
- `mt_aead_*` — AEAD 加密（用于 BIP 等）
- `mt_rcu_read_lock/unlock` — RCU 读锁
- `mt_ktime_get` — 内核时间获取
- `mt_get_online_cpus/put_online_cpus` — CPU 热插拔锁

### 5.5 模块加载/卸载

#### 5.5.1 PCI 模式（当前使用）

```
module_init(rt_pci_init_module)               [pci_main_dev.c L638]
  ├── os_module_init()
  ├── pci_register_driver(&mt_pci_slave_driver)  // slave PCI 驱动
  └── pci_register_driver(&rt_pci_driver)        // 主 PCI 驱动

module_exit(rt_pci_cleanup_module)            [pci_main_dev.c L665]
  ├── pci_unregister_driver(&mt_pci_slave_driver)
  ├── pci_unregister_driver(&rt_pci_driver)
  └── os_module_exit()
```

#### 5.5.2 多接口模式

`multi_main_dev.c`（`MULTI_INF_SUPPORT`）：
- `adapt_list[MAX_NUM_OF_INF]` — 最多 3 个适配器
- `multi_inf_get_pAd_by_Band()` — 按 band 查找适配器
- `multi_inf_active_cnt()` — 活跃接口数
- 独立的 `module_init/exit`

#### 5.5.3 通用模块

`mt_linux.c` 作为独立模块 `mt_wifi_cmn`：
```
module_init(mt_wifi_cmn_init)  → pr_info("mt_wifi_cmn: loaded")
module_exit(mt_wifi_cmn_exit)  → pr_info("mt_wifi_cmn: unloaded")
```

### 5.6 ioctl/iwpriv 分发

#### 5.6.1 ioctl 入口

`rt28xx_ioctl()`（rt_main_dev.c L757-783）：
```c
INT rt28xx_ioctl(PNET_DEV net_dev, struct ifreq *rq, INT cmd)
{
    GET_PAD_FROM_NET_DEV(pAd, net_dev);
    GET_WDEV_FROM_NET_DEV(wdev, net_dev);
    ops = wdev->wdev_ops;
    ret = ops->ioctl(net_dev, rq, cmd);  // 分发到 wdev_ops->ioctl
}
```

#### 5.6.2 AP 模式 ioctl

`ap_ioctl.c`（34 KB）：
- 实现 AP 模式的 iwpriv 命令分发
- `RTMP_AP_IoctlPrepare()`（mt_data.c L1352）：AP ioctl 预处理

#### 5.6.3 STA 模式 ioctl

`sta_ioctl.c`（92 KB）：
- 实现 STA 模式的 iwpriv 命令分发
- `RTMP_STA_IoctlPrepare()`（mt_data.c L1296）：STA ioctl 预处理

#### 5.6.4 cfg80211 接口

`cfg80211/` 目录（11 个文件，1.1 MB）：
- `cfg80211.c`（534 KB）— 主 cfg80211 实现
- `cfg80211_ap.c` — AP 模式 cfg80211
- `cfg80211_drv.c` — cfg80211 驱动接口
- `cfg80211_rx.c` — cfg80211 RX 处理
- `cfg80211_tx.c` — cfg80211 TX 处理
- `cfg80211_scan.c` — 扫描
- `cfg80211_inf.c` — 接口管理
- `cfg80211_util.c` — 工具函数
- `cfg80211_apcli.c` — APCLI 模式
- `cfg80211_vndr_ap.c` — AP vendor command
- `cfg80211_vndr_ftm.c` — FTM vendor command

---

## 6. 数据收发路径

### 6.1 TX 路径

```
内核网络栈
  └── net_device->ndo_start_xmit = rt28xx_send_packets  [rt_main_dev.c L707]
       ├── WLAN_HOOK_CALL(WLAN_HOOK_TX_OS_TO_DRIVER, skb)
       ├── 检查 net_dev 状态
       └── rt28xx_packet_xmit(skb)                      [L670]
            ├── wdev = RTMP_OS_NETDEV_GET_WDEV(net_dev)
            └── RTMPSendPackets(wdev, &pPacket, 1, skb->len, RtmpNetEthConvertDevSearch)
                 [mt_data.c L1211]
                 ├── RTMP_SET_PACKET_8023(pPacket)
                 ├── wdev_tx_skb(pAd, pPacket)           // 进入 wdev TX 路径
                 └── → hwifi_tx_data(ad, tx_blk)         // arch_ops->hw_tx
                      [hw_ctrl/hwifi_main.c L1954]
                      ├── 组装 TMAC TXD
                      ├── token_tx_get_resource()         // 获取 TX token
                      ├── pci_tx_ring_queue()             // 放入 TX ring
                      ├── dma_map_single()                // DMA 映射
                      └── 更新 TxCpuIdx                   // 通知硬件
```

#### 6.1.1 TX 描述符组装

`mt7992_write_tmac_info_fixed_rate()`（L11258-11468）：
- 填充 `struct txd_l`（TMAC TXD）
- 设置：Type, SubType, TxRate, WCID, OmacIdx, BSSIdx, TID, QoS, Preamble, AMPDU, BASize 等
- 支持固定速率和自动速率

`mt7992_txd_post_process()`（L11873-11884）：
- 对 HE 速率的 Beacon 帧设置 FBCZ 位（强制 BSS Color 为 0）

#### 6.1.2 ALTX 过滤

`in_altx_filter_list()`（mt_cmm_mac.c L142-163）：
- 过滤的帧类型：AssocReq/Rsp, ReassocReq/Rsp, ProbeReq/Rsp, ATIM, Disassoc, Auth, Deauth
- Action 帧：Public, BA(ADDBA_RESP), Spectrum(CSA)
- 这些帧通过 ALTX（Alternative TX）队列发送

### 6.2 RX 路径

```
WiFi 硬件
  └── PCI DMA RX ring → 中断通知
       └── pci_handle_irq() → 读取 RX ring
            └── mt7992_trans_rxd_into_rxblk(pAd, rx_blk, rx_pkt)  [L12594]
                 ├── 解析 RMAC RXD group 0-5
                 │   ├── group 0: 基础信息（pkt_type, band, wcid, bss_idx, sec_mode）
                 │   ├── group 1: 
                 │   ├── group 2:
                 │   ├── group 3:
                 │   ├── group 4: Frame Control
                 │   └── group 5:
                 ├── 计算 MPDUtotalByteCnt
                 ├── 提取 band, wcid, bss_idx, sec_mode, key_idx
                 └── → arch_ops->rx_event_handler = mtf_rx_event_handler
                      → announce_802_3_packet()  [mt_data.c L345]
                       └── netif_receive_skb()   // 上送内核网络栈
```

#### 6.2.1 RX 描述符解析

`mt7992_trans_rxd_into_rxblk()`（L12594-13073）：
- 输入：`rx_pkt`（包含 RMAC info + 802.11 frame 的 skb）
- 输出：填充 `rx_blk` 结构
- RMAC info 解析顺序：group 0 → 4 → 1 → 2 → 3 → 5（按 group valid 位）
- 大端处理：CFG_BIG_ENDIAN 时进行字节序转换
- 支持 HO（Header Offset）处理

#### 6.2.2 RXV（RX Vector）dump

MT7992 实现了完整的 RXV dump 机制（L1554-3150）：
- `mt7992_rxv_cap_init()`：初始化 RXV 捕获
- `mt7992_rxv_entry_parse()`：解析 RXV entry
- `mt7992_rxv_packet_parse()`：解析 RXV packet
- `mt7992_rxv_dump_*`：dump 各种 RXV 内容
- 支持的 RXV 内容类型：CMN1, USR1, USR2, CMN2

#### 6.2.3 RX 统计

- `mt7992_get_rx_stat()`（L1338）：通过 MCU 命令获取 RX 统计
- `mt7992_get_rx_stat_all()`（L1320）：获取完整 RX 统计
- `mt7992_rssi_get()`（L3190）：通过 WCID 获取 RSSI

### 6.3 与 WARP/WED 数据交互

#### 6.3.1 WARP512 支持

- `pAd->Warp512Support` 标志（rt_main_dev.c L319-324）
- `WLAN_HOOK_CALL(WLAN_HOOK_WARP_512_SUPPORT, pAd, &Enable)`
- `check_entry_wcid_type()`（mt_cmm_mac.c L307-346）：根据 WARP512 支持决定 WCID 匹配类型
  - WARP512 启用时：`WCID_MATCH_SHIFT`
  - 否则：`WCID_MATCH_NORMAL`

#### 6.3.2 WHNAT 支持

- `chip_cap->asic_caps |= fASIC_CAP_WHNAT`（L11540）
- `WFDMA_WED_COMPATIBLE`：WED 兼容模式下 `arch_ops->asic_wa_update = mtf_wa_cpu_update`

#### 6.3.3 HNAT 集成

- `RT_MOD_HNAT_REG(net_dev)` / `RT_MOD_HNAT_DEREG(net_dev)`：HNAT 注册/注销
- 在 `main_virtual_if_open()` / `main_virtual_if_close()` 中调用

#### 6.3.4 PPA 支持

- `inf_ppa.c`：PPA（Packet Processing Accelerator）接口
- `RTMP_DRIVER_INF_PPA_EXIT(pAd)`：PPA 退出

#### 6.3.5 NPU WiFi Offload

- `TCSUPPORT_NPU_WIFI_OFFLOAD` 条件编译
- `WIFI_MAIL_API_SET_WAIT_ADD_DEL_STA()`：NPU 通知 STA 添加/删除
- `glb_npu_en_node`：NPU 使能节点

---

## 7. 编译/运行时影响分析

### 7.1 关键编译宏

| 宏 | 影响 |
|---|---|
| `MT7992` | 启用 MT7992 芯片支持（必须） |
| `HWIFI_SUPPORT` | 启用 HWIFI 接口（PCI 平台设备模式），影响 probe/remove 路径 |
| `HW_TX_BYPASS_WA` | 硬件 TX bypass workaround，影响中断源定义和固件加载（只加载 WM，不加载 WA） |
| `WIFI_UNIFIED_COMMAND` | 启用 Unified Command，影响命令头格式和发送路径 |
| `DOT11_EHT_BE` | 启用 EHT (WiFi 7) 支持，影响 BA session（1024）、EHT TXBF、EML/MLD 操作 |
| `DOT11_HE_AX` | 启用 HE (WiFi 6) 支持，影响 BA session（256）、TWT |
| `TXBF_SUPPORT` | 启用 TXBF，影响天线配置和 chip_op 注册 |
| `PRE_CAL_MT7992_SUPPORT` | 启用 DPD/Group pre-calibration |
| `RTMP_MAC_PCI` | 启用 PCI MAC 支持（影响 DMA 操作） |
| `WF_RESET_SUPPORT` | 启用 WiFi 子系统重置支持 |
| `ERR_RECOVERY` | 启用 SER（System Error Recovery） |
| `CFG_BIG_ENDIAN` | 大端模式支持 |
| `MEMORY_SLIM` | 精简内存（WTBL_SIZE 从 544 减到 273） |
| `CONFIG_WIFI_MSI_SUPPORT` | MSI 中断支持 |
| `MULTI_INTR_SUPPORT` | 多中断向量支持 |
| `TCSUPPORT_NPU_WIFI_OFFLOAD` | NPU WiFi offload 支持 |

### 7.2 SKU 硬编码影响

`mt7992_get_sku_decision()` 硬编码为 `MT7992_SKU_BE7200_MT7975_MT7979`：

- **正面影响**：避免 strap 寄存器读取不稳定问题，确保 SKU 一致性
- **负面影响**：如果更换其他 SKU 的硬件模块，需要修改此函数
- **EEPROM 依赖**：`MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin` 必须存在
- **DFS 影响**：BE7200_7975_7979 和 BE7200_7975_7977 启用 `BW80DedicatedZWSupport`
- **Cal-Free 检查**：仅检查 MT7975 + MT7979 的 ADIE efuse 有效性

### 7.3 BBPInit/init_mac_cr 空函数影响

两个函数都是空/桩函数：
- MAC CR 和 BBP 初始化完全由固件负责
- 如果固件加载失败，MAC/BBP 不会被初始化
- 驱动仅负责固件加载和 MCU 命令发送

### 7.4 HW_TX_BYPASS_WA 影响

- 正常模式：加载 WM + WA 固件，TX done 使用 ring 16-20
- Bypass 模式：仅加载 WM 固件，TX done 使用 ring 0-4,16,17，RX event 使用 ring 0,6,7
- `asic_caps` 中 `fASIC_CAP_MCU_OFFLOAD` 仅在非 bypass 模式下设置

---

## 8. 排障索引

### 8.1 固件加载失败

- 检查文件存在性：`/lib/firmware/WIFI_RAM_CODE_MT7992.bin`、`MT7992_WACPU_RAM_CODE_release.bin`、`mt7992_patch_e2_hdr.bin`
- 检查 `chip_cap->need_load_fw = BIT(WM_CPU) | BIT(WA_CPU)`（HW_TX_BYPASS_WA 时仅 WM_CPU）
- 检查 `chip_cap->fw_format = FW_FORMAT_V3`，`patch_format = PATCH_FORMAT_V2`
- 固件加载函数链：`AndesCtrlInit` → `hif_mcu_fw_init` → 固件下载

### 8.2 SKU 识别错误

- `mt7992_get_sku_decision()` 硬编码返回 `MT7992_SKU_BE7200_MT7975_MT7979`（0x1）
- 如果 EEPROM 不匹配 SKU，cal-free 检查会失败并打印 "iCal merge dismissed!"
- 检查 EEPROM 文件：`MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin`

### 8.3 信道切换失败

- 检查 `switch_channel()` 中的 MCU 命令返回值
- Unified Command 路径：`UniCmdChannelSwitch()` → 检查 `cap->uni_cmd_support`
- DPD 数据加载：检查 EEPROM 0x1A5 的 pre-cal indication bit
- 功率限制表：检查 `MtPwrLimitTblChProc()` 是否成功

### 8.4 SER（System Error Recovery）

- **L0.0**：仅记录信息（`mt7992_ser_0_0_v1`）
- **L0.5**：WF 子系统重置（`mt7992_ser_0_5_v1`）→ `wf_reset_func()`
  - 区分 WM WDT（0x40000000）和 WA WDT（0x80000000）
- **L1.0**：完整 SER 流程（`mt7992_ser_1_0_v1`）
  - STOP_IDLE → STOP_PDMA0 → RESET_PDMA0 → WAIT_N9_NORMAL → STOP_IDLE
  - 每个状态有超时检查（`SER_LV_1_0_TIMEOUT`）
  - 完成后发送 BAR 到所有 STA，更新 Beacon
- **L10.0**：ETH handler 恢复（`mt7992_ser_10_0_v1`）
- SER 状态寄存器 dump：`mt7992_dump_ser_stat()`（L374-473）

### 8.5 FW 命令超时

- `_AndesSendCmdMsg()` 超时处理（andes_core.c L828-961）：
  - 记录 `FwCmdTimeoutRecord`
  - 检查异常类型 `ChkExceptionType()`
  - 如果 SER 期间超时：抑制打印（delta < CMD_MSG_TIMEOUT * 1000 us）
  - 如果 FW 异常：`Show_FwDbgInfo_Proc` + `Show_CoreDump_Proc`
  - 触发 WF reset：`chip_op->do_wifi_reset`

### 8.6 DMA/中断问题

- 检查 PCI DMA mask：`pci_set_dma_mask(pdev, DMA_BIT_MASK(32))`
- 检查 CSR 地址映射：`ioremap(pci_resource_start(pdev, 0), ...)`
- 检查中断注册：MSI（`RtmpOsPciMsiEnable`）vs INTx
- 检查中断处理函数：`rt2860_interrupt` → `pci_handle_irq` / `pci_handle_msi_irq`
- 寄存器 remap：L1/L2 remap 机制（`pci_io_remap_read32/write32`）

### 8.7 TX 阻塞

- Token TX 水位检查：`mt_ct_get_hw_resource_free_num()`
  - TX ring 低于 `tx_ring_low_water_mark` → `TX_RING_LOW`
  - Token 低于 `token_tx_get_lwmark()` → `TX_TOKEN_LOW`
- 检查 `chip_cap->tkn_info.token_tx_cnt = 8192`，`low_water_mark = 5`
- `tx_ring_size = 1024`

### 8.8 RX 解析错误

- `mt7992_trans_rxd_into_rxblk()` 解析 RMAC RXD group 0-5
- 如果 group valid 位错误，可能导致 rmac_info_len 计算错误
- `mtb_dump_rmac_info_for_ICVERR()` 可用于 ICV 错误时的 RMAC info dump
- `mt7992_extra_action()` 处理 ICV 错误导致的 BA session 重置

### 8.9 关键日志关键字

| 关键字 | 含义 |
|---|---|
| `SKU: #1.MT7992-BE7200-7975-7979 (forced)` | SKU 硬编码（v8.1） |
| `iCal merge dismissed!` | Cal-Free IC 检查失败 |
| `DPD Pre-Cal finished, load DPD Pre-Cal data` | DPD 校准数据加载 |
| `FWCmdTimeout` | 固件命令超时 |
| `SER` | System Error Recovery |
| `BUG: called from invalid context` | 在中断中发送同步 MCU 命令 |
| `tx_ring_low_water_mark` / `TX_TOKEN_LOW` | TX 资源不足 |
| `RRO_RESET_CNT` | BA session RRO 重置 |
| `ICV ERR!` | ICV 错误 |

### 8.10 关键文件/行号速查

| 功能 | 文件 | 行号 |
|---|---|---|
| SKU 硬编码 | mt7992.c | L816-823 |
| mt7992_init | mt7992.c | L13478-13515 |
| mt7992_init_default | mt7992.c | L13517-13526 |
| chipCap_init | mt7992.c | L11490-11669 |
| chipOp_init | mt7992.c | L13092-13305 |
| archOp_init | mt7992.c | L13307-13468 |
| switch_channel | mt7992.c | L700-751 |
| DPD flatness | mt7992.c | L537-695 |
| trans_rxd_into_rxblk | mt7992.c | L12594-13073 |
| SER L1.0 | mt7992_ser.c | L27-306 |
| SER dump | mt7992_ser.c | L374-473 |
| MCU 命令发送 | andes_core.c | L745-1004 |
| MCU BH 处理 | andes_core.c | L467-517 |
| PCI probe | pci_main_dev.c | L350-479 |
| net_device open | rt_main_dev.c | L259-381 |
| TX 入口 | rt_main_dev.c | L707-718 |
| 中断处理 | rt_pci_rbus.c | L43-58 |
| DMA 操作 | rt_rbus_pci_util.c | L30-156 |
| procfs CSI | rt_proc.c | L507-628 |
| L1 profile | rt_profile.c | L134-866 |
