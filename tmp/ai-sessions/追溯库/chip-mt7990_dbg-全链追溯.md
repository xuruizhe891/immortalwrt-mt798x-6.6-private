# mt7990_dbg.c — 全链追溯报告

> 文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7990/mt7990_dbg.c`  
> 行数：4975 行（带 `#ifdef MT7990` / `#endif` 包围）  
> 编译开关：`MT7990`（包裹整文件）

---

## 一、条件编译分支全景

| # | 条件宏 | 行范围 | 作用域 |
|---|--------|--------|--------|
| 1 | `#ifdef MT7990` | L14–L4974 | 全文件 |
| 2 | `#ifdef CONFIG_ATE` | L189–L198 | `ltf_sym_code[]`, `tbrx_phy_ctrl[][]` 数据 |
| 3 | `#ifndef CONFIG_AP_SUPPORT` | L252–L253 | `pChipCap` 声明（STA 模式） |
| 4 | `#ifndef CONFIG_AP_SUPPORT` | L266–L267 | 多 band 循环（STA 模式） |
| 5 | `#ifndef CONFIG_AP_SUPPORT` | L516–L518 | band 循环关闭括号 |
| 6 | `#ifdef CONFIG_AP_SUPPORT` | L543, L548 | `pBcnCheckInfo` 声明+赋值（AP 模式） |
| 7 | `#ifdef CONFIG_AP_SUPPORT` | L631–L638 | BeaconTxCnt 累计（AP 模式） |
| 8 | `#ifdef TRACELOG_TCP_PKT` | L826–L831 | TCP 计数打印 |
| 9 | `#ifdef MT7990_FPGA` | L1404–L1410 | `chip_show_txv_info()` 桩函数 |
| 10 | `#ifdef RANDOM_PKT_GEN` | L1413–L1645 | 随机发包调试工具（~232行） |
| 11 | `#ifdef ERR_RECOVERY` | L1667–L1670 | `ShowSerProc2()` 调用 |
| 12 | `#ifdef LINUX` | L3797–L3813 | `chip_clear_keyloc()` 写 WTBL |
| 13 | `#ifdef VOW_SUPPORT` | L4097–L4181 | STA 空口时间/速率/PSM 查询函数 |
| 14 | `#ifdef CONFIG_ATE` | L4191–L4475 | HETB TX/RX 手动控制、SPE 控制 |
| 15 | `#ifdef CONFIG_ATE` | L4572–L4578 | `chip_get_tx_mibinfo()` 桩 |
| 16 | `#ifdef LINUX` | L4789–L4883 | core dump 文件写入（VFS 操作） |
| 17 | `#ifdef RANDOM_PKT_GEN` | L4936–L4939 | 注册 `set_txctrl_proc`/`regular_pause_umac` |
| 18 | `#ifdef VOW_SUPPORT` | L4941–L4954 | VOW 函数注册 |
| 19 | `#ifdef MT7990_FPGA` | L4955–L4957 | `show_txv_info` 覆盖注册 |
| 20 | `#ifdef CONFIG_ATE` | L4958–L4963 | ATE 函数注册 |

**条件组合矩阵：**

```
默认路径（无条件宏）：       ~970 行
CONFIG_AP_SUPPORT:          +~15 行（Beacon 累计）
非 AP 模式：                  +~5 行
CONFIG_ATE:                 +~295 行（ATE 数据+HE TB TX/RX+SPE+MIB）
RANDOM_PKT_GEN:             +~232 行（随机发包工具）
VOW_SUPPORT:                +~85 行（速率/空口时间/PSM）
ERR_RECOVERY:               +~4 行
MT7990_FPGA:                +~7 行
LINUX（析构+写文件）:         +~100 行
TRACELOG_TCP_PKT:           +~6 行
```

---

## 二、文件功能分区

### [A] 静态数据表（L25–L198, ~173行）

| 数据名称 | 类型 | 用途 |
|-----------|------|------|
| `ple_queue_empty_info[]` | `struct bmac_empty_queue_info` | PLE 非空队列名-Port-QID 映射（31 项） |
| `ple_txcmd_queue_empty_info[3][32]` | `EMPTY_QUEUE_INFO_T` | 3 band × 32 TXCMD 队列映射 |
| `pse_queue_empty_info[]` | `EMPTY_QUEUE_INFO_T` | PSE 非空队列映射（31 项） |
| `pse_queue_empty2_info[]` | `EMPTY_QUEUE_INFO_T` | PSE 第二组队列映射（32 项），含 HIF Q0~13 |
| `sta_ctrl_reg[]` | `PCHAR[4]` | STA 控制状态名: ENABLE/DISABLE/PAUSE/TWT_PAUSE |
| `ltf_sym_code[]` | `uint8_t[9]` | [CONFIG_ATE] LTF 符号数映射 |
| `tbrx_phy_ctrl[2][3]` | `UINT32[2][3]` | [CONFIG_ATE] PHY RX 控制寄存器地址 |

### [B] debug show 函数（L200–L1107, ~907行）

| 函数 | 行 | 功能 |
|------|----|------|
| `chip_show_tmac_info()` | L200 | TMAC 时序寄存器: AC TXOP、SIFS/SLOT/EIFS、RIFS、聚合超时 |
| `chip_show_agg_info()` | L249 | 每个 band 的聚合限制 + MIB AMPDU 分布统计 |
| `chip_dump_mib_info()` | L522 | MIB 全部计数器：Phy/Timing/Tx/Rx/MU/Per-BSS/Per-MBSS |
| `chip_show_pse_info()` | L835 | PSE 缓存配置、page flow control（所有 group）、queue empty |
| `chip_show_protect_info()` | L1109 | 打印 AGG_PCR / AGG_PCR1 |
| `chip_show_cca_info()` | L1123 | CCA Prim/SEC20/SEC40 状态（band0/1） |
| `chip_set_cca_en()` | L1152 | 强制启用 Band0 SEC40 CCA |
| `chip_show_dmasch_info()` | L1174 | DMASHDL scheduler：mapping/group quota/pkt counter/mismatch check |

### [C] PLE/PSE 调试函数（L1648–L2189, ~541行）

| 函数 | 行 | 功能 |
|------|----|------|
| `chip_show_bcn_info()` | L1648 | 综合 beacon 调试：MIB+mib+trinfo+PLE+PSE+TP+bucket+ARB |
| `chip_show_sta_acq_info()` | L1692 | [VOW] STA AC 队列遍历 + pause/disable 状态 |
| `chip_show_sta_acq_info_new()` | L1748 | STA AC 队列（新版，带 band/pause_bitmap/twt_pause） |
| `chip_show_nonempty_txcmdq_info()` | L1819 | 非空 TXCMD 队列详情 |
| `chip_show_txcmdq_info()` | L1860 | 各 band TXCMD 队列汇总 |
| `chip_get_ple_acq_stat()` | L1898 | 读取 PLE AC 队列 empty 状态 |
| `chip_get_ple_txcmd_stat()` | L1923 | 读取 PLE native TXCMD empty 状态 |
| `chip_get_dis_sta_map()` | L1928 | 桩函数（MT7990 未实现） |
| `chip_get_sta_pause_by_band()` | L1932 | 按 band 读取 DRR STA pause/TWT pause |
| `chip_get_sta_pause()` | L1965 | 桩函数 |
| `chip_show_drr_info()` | L1970 | 桩函数 |
| `get_pause_by_band()` | L1975 | 封装 `chip_get_sta_pause_by_band()` |
| `chip_show_ple_info()` | L1987 | PLE 完整信息：buf_ctrl/page flow/nonempty Q/STA ACQ/TXCMD |
| `chip_show_amsdu_info()` | L2160 | PLE AMSDU 打包统计 |

### [D] WTBL 解析函数群（L2191–L3793, ~1602行）

| 函数 | 行 | 功能 |
|------|----|------|
| `io_r_32()` | L2193 | 封装 RTMP_IO_READ32 |
| `halWtblWriteRaw()` | L2203 | LMAC/UMAC/Key WTBL 单 DW 写入 |
| `halWtblReadRaw()` | L2232 | LMAC/UMAC/Key WTBL 批量读取 |
| `parse_fmac_lwtbl_DW0_1()` | L2287 | LWTBL DW0-1: MUAR/RCA/KID/RCID/BAND/RV/WPI_FLAG + MAC addr |
| `parse_fmac_lwtbl_DW2()` | L2341 | LWTBL DW2: AID/GID/SPP/CIPHER/DS/SW/UL/TXPS/QOS/HT/VHT/HE/EHT |
| `parse_fmac_lwtbl_DW3()` | L2389 | LWTBL DW3: WMM_Q/EHT_SIG_MCS/HDRT/BEAM_CHG/LTF/PFMU/RIBF/BYPASS/TBF |
| `parse_fmac_lwtbl_DW4()` | L2428 | LWTBL DW4: PE/DIS_RHTR/LDPC(HT/VHT/HE/EHT) |
| `parse_fmac_lwtbl_DW5()` | L2478 | LWTBL DW5: AF/AF_HE/RTS/SMPS/DYN_BW/MMSS/SR_RATE/TXPWR_OFFSET/LTF_EHT/GI_EHT/PSM |
| `parse_fmac_lwtbl_DW6()` | L2528 | LWTBL DW6: CBRN/DBNSS/BAF/RDG/G2~G16/LTF/HE per GI |
| `parse_fmac_lwtbl_DW7()` | L2551 | LWTBL DW7: BA_WIN_SIZE per AC |
| `parse_fmac_lwtbl_DW8()` | L2583 | LWTBL DW8: RTS_FAIL_CNT per AC / PARTIAL_AID / CHK_PER |
| `parse_fmac_lwtbl_DW9()` | L2630 | LWTBL DW9: RX_AVG_MPDU/PRITX/FCAP/MPDU_FAIL_OK_CNT/RATE_IDX |
| `parse_fmac_lwtbl_DW10~13()` | L2740+ | LWTBL DW10-13: RATE1~8（硬件速率表） |
| `parse_fmac_lwtbl_DW14()` | L2864 | LWTBL DW14: BMC (CIPHER_IGTK/BIGTK) 或 Rate TX/FAIL CNT |
| `parse_fmac_lwtbl_DW28/29/30()` | L2923+ | LWTBL DW28-30: MLO info（RELATED_IDX/BAND, DISPATCH_POLICY, EMLSR/MR, STR） |
| `parse_fmac_lwtbl_DW31()` | L3054 | LWTBL DW31: NEGO_WINSIZE per AC / DROP/CASCAD/ALL_ACK/MPDU_SIZE/BA_MODE |
| `parse_fmac_lwtbl_DW32()` | L3093 | LWTBL DW32: OM_INFO/DUP_MODE/ACK_EN |
| `parse_fmac_lwtbl_DW33/34/35()` | L3131+ | LWTBL DW33-35: RX stats（RSSI/SNR/RCPI） |
| `chip_dump_wtbl_info()` | L3693 | WTBL 完整 dump：读 LMAC+UMAC WTBL raw + 全解析 |
| `chip_dump_wtbl_mlo_omac()` | L3737 | WTBL MLO OMAC dump |
| `chip_dump_wtbl_mac()` | L3773 | 仅打印 MAC addr |

### [E] DMA 调试（L3842–L4087, ~245行）

| 函数 | 行 | 功能 |
|------|----|------|
| `dump_dma_tx_ring_info()` | L3842 | 单 TX ring 寄存器读 |
| `dump_dma_rx_ring_info()` | L3861 | 单 RX ring 寄存器读 |
| `chip_show_dma_info()` | L3882 | HOST_DMA0 + MCU_DMA0 + MEM_DMA 全 ring dump |

### [F] FW 调试 / Core Dump（L4580–L4906, ~326行）

| 函数 | 行 | 功能 |
|------|----|------|
| `chip_chk_exception_type()` | L4580 | 读 0x2208274 检查 exception |
| `ShowFwDbgCnt()` | L4601 | 桩 |
| `ShowCpuUtilSum()` | L4605 | 读 CPU 利用率寄存器 |
| `ShowPcLpHistory()` | L4626 | MCU PC/LR log（WA/WM） |
| `chip_show_fw_debg_info()` | L4717 | 封装 ShowPcLpHistory |
| `chip_show_cmd_timeout_info()` | L4728 | 完整 cmd timeout dump（trinfo→fw_dump→PC→coredump） |
| `chip_show_coredump_proc()` | L4787 | [LINUX] VFS 写 core dump 文件到 /etc/ |
| `chip_set_fw_cp_util_en()` | L4887 | 设置 FW CPU 利用率使能 |

### [G] 注册入口（L4908–L4973）

```c
VOID mt7990_chip_dbg_init(struct _RTMP_CHIP_DBG *dbg_ops)
```

将本文件全部调试函数挂接到 `_RTMP_CHIP_DBG` 结构体。跨有源码的关键引用：
- `hwifi_show_mac_cap` — 来自 hwifi 接口层
- 所有 `Show*`/`show_*_proc` 函数 — 实现在 `os/linux/diag.c` / `os/linux/rt_proc.c`

---

## 三、有源码（调用链出口）

### 3.1 I/O 读写层级

```
用户态(iwpriv)
  ↓
Linux proc/cfg80211 层 (os/linux/rt_proc.c, cfg80211_inf.c)
  ↓
mt7990_chip_dbg_init → dbg_ops 函数指针
  ↓
  ┌─ RTMP_IO_READ32 / RTMP_IO_WRITE32 ───→ mac_io_read32/write32 (hif/mt_io.c)
  ├─ HW_IO_READ32  / HW_IO_WRITE32  ───→ hw_io_read32/write32  (hif/mt_io.c)
  ├─ MAC_IO_READ32 / MAC_IO_WRITE32 ───→ mac_io_read32/write32 (hif/mt_io.c)
  ├─ PHY_IO_READ32 / PHY_IO_WRITE32 ───→ phy_io_read32/write32 (hif/mt_io.c)
  ├─ IO_R_32 / IO_W_32                    (chip/mt7990_cr.h 宏)
  └─ RTMP_IO_READ32                       (实际走 mac_io_read32)
      ↓
  struct mt_io_ops { .mac_io_read32, .hw_io_read32, .phy_io_read32, ... }
      ↓
  闭源：ops->mac_io_read32(hdev_ctrl, reg, val)     // 实现未公开
  闭源：ops->hw_io_read32(hdev_ctrl, reg, val)      // 实现未公开
  闭源：ops->phy_io_read32(hdev_ctrl, reg, val)     // 实现未公开
```

### 3.2 外部函数调用表（跨文件/有源码）

| 调用的外部函数 | 所在文件（已知） | 性质 |
|----------------|------------------|------|
| `hc_get_chip_cap()` | `include/hw_ctrl/hdev.h` / 有源码 | 返回 chip cap 结构体 |
| `hc_get_hw_band_idx()` | `include/hw_ctrl/hdev.h` / 有源码 | 当前硬件 band |
| `hc_get_chip_dbg()` | `include/hw_ctrl/hdev.h` / 有源码 | 返回 chip_dbg 结构体 |
| `hc_get_hdev_privdata()` | `include/hw_ctrl/hdev.h` / 有源码 | hdev_ctrl → pAd |
| `wdev_search_by_wcid()` | `wlanif/` | wlan_idx → wifi_dev |
| `HcGetWmmIdx()` | 有源码 | wdev → WMM index |
| `HcGetBandByWdev()` | 有源码 | wdev → band |
| `get_sta_pause_by_cmd()` | 有源码 | CMD 方式查询 STA pause |
| `AsicUpdateBASession()` | 有源码 | 硬件 BA session 更新 |
| `UniCmdMecCtrl()` | 有源码 | MEC 命令（HW AMSDU 设置） |
| `UniCmdStaRecWTBLHeaderTrans()` | 有源码 | WTBL header translation 设置 |
| `Show_Mib_Info_Proc()` | `os/linux/diag.c` | MIB show（开源） |
| `show_mib_proc()` | `os/linux/diag.c` | MIB show（开源） |
| `show_trinfo_proc()` | `os/linux/diag.c` | TR info show（开源） |
| `ShowPLEInfo()` | `os/linux/diag.c` | PLE show（开源） |
| `ShowSerProc2()` | `os/linux/diag.c` | [ERR_RECOVERY] SER show（开源） |
| `ShowPseInfo()` | `os/linux/diag.c` | PSE show（开源） |
| `show_tpinfo_proc()` | `os/linux/diag.c` | TP info show（开源） |
| `Show_MibBucket_Proc()` | `os/linux/diag.c` | MIB bucket show（开源） |
| `ShowTXDInfo()` | `os/linux/diag.c` | TXD dump（开源） |
| `hwifi_show_mac_cap()` | `hdev/hdev.c` / 有源码 | MAC cap show |
| `mt_io.c` I/O 函数族 | `hif/mt_io.c`（开源 shim） | → `ops->*` 有源码实现 |

### 3.3 结构性闭源依赖

```
mt7990_dbg.c (开源)
  ├── 直接寄存器地址宏：chip/mt7990_cr.h（开源，含 1000+ 宏定义）
  ├── I/O shim：hif/mt_io.c（开源，跳转到 ops 函数指针）
  ├── chip cap/dbg 结构体：include/hw_ctrl/cmm_chip.h（开源结构体定义）
  ├── 外部 proc show 函数：os/linux/diag.c / rt_proc.c（开源实现）
  ├── WTBL 写底层：闭源（ops 中的 halWtblWrite/Read 最终走固件命令）
  ├── FW 命令：AsicUpdateBASession / UniCmdMecCtrl → 闭源（走 DMA cmd ring）
  └── I/O 最终实现：ops->mac_io_read32 / ops->hw_io_read32 → 闭源
```

---

## 四、调用链汇总表

```
┌─────────────────────────────────────────────────────────────────────────┐
│                    mt7990_chip_dbg_init()          L4908                │
│  (挂接全部 dbg 函数到 _RTMP_CHIP_DBG.dbg_ops)                           │
└────────────────────┬────────────────────────────────────────────────────┘
                     │
    ┌────────────────┼──────────────────────┬────────────────────┐
    ▼                ▼                      ▼                    ▼
┌─────────┐  ┌──────────────┐  ┌──────────────────────┐  ┌────────────┐
│ 寄存器读 │  │ 寄存器读+解析 │  │ WTBL 读写             │  │ FW 调试    │
│ (简单)   │  │ (复杂统计)    │  │ (通过 halWtblReadRaw)  │  │ (MCU PC)   │
├─────────┤  ├──────────────┤  ├──────────────────────┤  ├────────────┤
│show_    │  │show_agg_    │  │dump_wtbl_info         │  │show_fw_    │
│tmac_info│  │info+AMPDU   │  │dump_wtbl_mlo_omac     │  │dbg_info    │
│show_pse_│  │dump_mib_    │  │dump_wtbl_mac          │  │show_cmd_   │
│info     │  │info         │  ├──────────────────────┤  │timeout_info│
│show_cca_│  │show_dmasch_ │  │halWtblReadRaw         │  │show_       │
│info     │  │info         │  │halWtblWriteRaw        │  │coredump_proc│
│show_    │  │show_ple_    │  │IO_R_32 / IO_W_32      │  └────────────┘
│protect_ │  │info         │  │(通过 mt7990_cr.h 宏)   │
│info     │  │show_bcn_    │  └──────────────────────┘
│show_dma_│  │info         │
│info     │  └──────────────┘
└─────────┘
     │               │                    │                   │
     ▼               ▼                    ▼                   ▼
  mac_io_read32    mac_io_read32       mac_io_read32        hw_io_read32
  mac_io_write32   mac_io_write32      mac_io_write32       hw_io_write32
  hw_io_read32     hw_io_read32        IO_W_32
  hw_io_write32    hw_io_write32
  phy_io_read32    phy_io_read32
     │               │                    │                   │
     └───────────────┴────────────────────┴───────────────────┘
                             │
                             ▼
                    ops->mac_io_read32 (有源码)
                    ops->hw_io_read32  (有源码)
                    ops->phy_io_read32 (有源码)
                             │
                    ┌────────┴────────┐
                    ▼                 ▼
              MMIO (writel/readl)  FW CMD (DMA ring)
              [直接访问硬件]       [通过 MCU 间接访问]
```

---

## 五、有源码关键数据结构

### `_RTMP_CHIP_DBG`（`include/hw_ctrl/cmm_chip.h:658`）

74 个函数指针成员，`mt7990_chip_dbg_init` 填充了其中约 40 个。未填充的（`dump_ps_table=NULL`, `show_wfdma_info=NULL`, `show_pse_data=NULL`）表示 MT7990 不支持或未实现。

### 寄存器地址宏（`chip/mt7990_cr.h`）

约 2000+ 个宏定义（`BN0_WF_MIB_TOP_*`, `WF_PSE_TOP_*`, `WF_PLE_TOP_*`, `WF_HIF_DMASHDL_TOP_*`, `CONN_DBG_CTL_*` 等），是本文件的直接寻址基础。开源，但实际地址值由 MediaTek SDK 闭源定义。

### `struct mt_io_ops`（`include/mt_io.h`）

```c
struct mt_io_ops {
    void (*mac_io_read32)(void *hdev_ctrl, u32 reg, u32 *val);
    void (*mac_io_write32)(void *hdev_ctrl, u32 reg, u32 val);
    void (*hw_io_read32)(void *hdev_ctrl, u32 reg, u32 *val);
    void (*hw_io_write32)(void *hdev_ctrl, u32 reg, u32 val);
    void (*phy_io_read32)(void *hdev_ctrl, u32 reg, u32 *val);
    void (*phy_io_write32)(void *hdev_ctrl, u32 reg, u32 val);
    // ... mcu_io variants
};
```

**最终闭源入口**：`mt7990_init.c` 或等效芯片初始化文件中注册 `mt_io_ops` 实现。该实现在二进制 SDK 中。

---

## 六、关键发现

1. **本文件 100% 开源**，但全部 I/O 最终依赖闭源 `ops->*` 实现。
2. **WTBL 读写在文件内有 `halWtblReadRaw()`/`halWtblWriteRaw()` 包装**，通过 `IO_R_32`/`IO_W_32`（定义在 `mt7990_cr.h`）映射到 `io_r_32()`/`RTMP_IO_WRITE32()` → `mac_io_read32/write32`。
3. **ATE 测试代码（`CONFIG_ATE`）直接操作 PHY/MAC 寄存器**，不经过 FW cmd，是裸硬件交互。
4. **FW 调试（`ShowPcLpHistory`）通过 `CONN_DBG_CTL_*` 寄存器读 MCU PC/LR log**，这些寄存器在 `chip/mt7990_cr.h` 中定义。
5. **三组 `#ifndef CONFIG_AP_SUPPORT`** 提供 STA-only 模式下的多 band 循环修正。
6. **DRR/STA pause 在 MT7990 上通过 `WF_DRR_TOP_*` 寄存器直读**，不通过 MCU CMD（与旧方案不同）。
7. **核心 dump 走 VFS 写入 `/etc/*.bin`**，涉及内核版本兼容（`kernel_write` / `__vfs_write`）。
