# 全链追溯：`mt7992_dbg.c`（5347 行）

> 目标文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992_dbg.c`
> 追溯日期：2026-07-11
> 文件总行：5347

---

## 一、整体架构

`mt7992_dbg.c` 是 MT7992 芯片的 Debug 信息显示与寄存转储模块。以 `#ifdef MT7992` 为门控，仅当编译目标为 MT7992 时生效。

**角色：** 填充 `struct _RTMP_CHIP_DBG` 函数指针表（`mt7992_chip_dbg_init`），由上层（闭源核心驱动 `mt_wifi`）通过 `dbg_ops->xxx` 回调调用。

---

## 二、函数调用链总图

```
[闭源核心驱动 mt_wifi]
    │
    └─ dbg_ops->xxx (struct _RTMP_CHIP_DBG 函数指针)
         │
         ▼
    mt7992_chip_dbg_init(dbg_ops)   ← 本文件唯一导出入口
    (L5280-5345)
         │
         ├─── chip_dump_mib_info()        ─→ RTMP_IO_READ32, MAC_IO_READ32, hc_get_chip_cap, hc_get_hw_band_idx
         ├─── chip_show_tmac_info()       ─→ RTMP_IO_READ32, TMAC_* 寄存器宏
         ├─── chip_show_agg_info()        ─→ RTMP_IO_READ32, BN0_WF_AGG_TOP_*, BN0_WF_MIB_TOP_*
         ├─── chip_show_dmasch_info()     ─→ HW_IO_READ32/WRITE32, WF_HIF_DMASHDL_TOP_*, MAC_IO_READ32
         ├─── chip_show_pse_info()        ─→ HW_IO_READ32/WRITE32, WF_PSE_TOP_*
         ├─── chip_show_protect_info()    ─→ RTMP_IO_READ32
         ├─── chip_show_cca_info()        ─→ MAC_IO_READ32/WRITE32
         ├─── chip_set_cca_en()           ─→ PHY_IO_READ32/WRITE32, MAC_IO_READ32/WRITE32
         ├─── chip_check_txv()            ─→ 空实现 (return 0)
         ├─── chip_show_bcn_info()        ─→ Show_Mib_Info_Proc, show_mib_proc, show_trinfo_proc,
         │                                    ShowPLEInfo, ShowSerProc2(#ifdef ERR_RECOVERY),
         │                                    ShowPseInfo, show_tpinfo_proc, Show_MibBucket_Proc
         ├─── chip_show_ple_info()        ─→ chip_get_ple_acq_stat(), chip_get_ple_txcmd_stat(),
         │                                    chip_get_sta_pause_by_band(), chip_show_sta_acq_info_new(),
         │                                    chip_show_txcmdq_info(), HW_IO_*, os_alloc/os_free
         ├─── get_pause_by_band()         ─→ chip_get_sta_pause_by_band()
         ├─── chip_show_drr_info()        ─→ return TRUE (空实现)
         ├─── chip_dump_wtbl_info()       ─→ halWtblReadRaw() → dump_fmac_wtbl_info() → parse_fmac_lwtbl_DW*
         │                                                                    → parse_fmac_uwtbl_*()
         ├─── chip_dump_wtbl_mlo_omac()   ─→ halWtblReadRaw(), IO_W/R_32
         ├─── chip_dump_wtbl_mac()        ─→ halWtblReadRaw()
         ├─── chip_dump_wtbl_base_info()  ─→ print (空)
         ├─── chip_show_amsdu_info()      ─→ HW_IO_READ32
         ├─── chip_set_ba_winsize()       ─→ halWtblReadRaw/WriteRaw
         ├─── chip_clear_keyloc()          ─→ halWtblReadRaw/WriteRaw
         ├─── chip_set_hw_amsdu()         ─→ halWtblReadRaw/WriteRaw
         ├─── chip_set_header_translation()─→ halWtblReadRaw/WriteRaw
         ├─── chip_show_dma_info()        ─→ dump_dma_tx_ring_info, dump_dma_rx_ring_info
         │                                    RTMP_IO_READ32, WF_WFDMA_* 寄存器
         ├─── chip_get_lpon_frcr()        ─→ HW_IO_READ32
         ├─── chip_show_asic_rx_stat()    ─→ 空实现 (return 0)
         ├─── chip_show_ple_info_by_idx() ─→ chip_get_ple_acq_stat, chip_get_dis_sta_map, chip_get_sta_pause
         ├─── chip_show_fw_debg_info()    ─→ ShowPcLpHistory() → CONN_DBG_CTL_* 寄存器
         ├─── chip_show_wfdma_info()      ─→ wfdma_block_dump() → filp_open/write, HW_IO_READ32
         ├─── chip_show_coredump_proc()   ─→ filp_open/write/close, HW_IO_READ32
         ├─── chip_show_cmd_timeout_info()─→ show_trinfo_proc, ShowPcLpHistory, coredump_proc, wfdma_info
         ├─── chip_set_fw_cp_util_en()    ─→ HW_IO_READ32/WRITE32
         └─── chip_chk_exception_type()   ─→ HW_IO_READ32

   ──── 条件分支 ────

   #ifdef RANDOM_PKT_GEN (L1365-1597)
         ├─── chip_set_txctrl_proc()      ─→ HW_IO_*, RTMP_IO_*, WF_HIF_DMASHDL_*
         └─── chip_regular_pause_umac()   ─→ HW_IO_*, WF_PLE_TOP_*

   #ifdef VOW_SUPPORT (L4125-4218)
         ├─── chip_get_sta_airtime()      ─→ halWtblReadRaw
         ├─── chip_get_sta_addr()         ─→ halWtblReadRaw
         ├─── chip_get_sta_rate()         ─→ halWtblReadRaw
         ├─── chip_get_sta_tx_cnt()       ─→ halWtblReadRaw
         ├─── chip_get_sta_rx_rcpi()      ─→ halWtblReadRaw
         ├─── chip_set_sta_psm()          ─→ IO_W/R_32, WF_WTBLON_TOP_*
         ├─── chip_get_obss_nonwifi_airtime()─→ HW_IO_READ32
         └─── (chip_show_sta_acq_info, chip_show_txcmdq_info, etc.)

   #ifdef CONFIG_ATE (L182-191, L4227-4511)
         ├─── chip_ctrl_manual_hetb_tx()  ─→ RTMP_IO_*, BN0_WF_TMAC_TOP_*
         ├─── chip_ctrl_manual_hetb_rx()  ─→ RTMP_IO_*, BN0_WF_RMAC_TOP_*, tbrx_phy_ctrl[][]
         ├─── chip_ctrl_asic_spe()        ─→ RTMP_IO_*, TMAC_TFCR0
         └─── chip_get_tx_mibinfo()       ─→ 空实现 (return 0)

   #ifdef MT7992_FPGA (L1356-1362)
         └─── chip_show_txv_info()        ─→ print "failed" (桩)
```

---

## 三、条件编译全分支表

| # | 条件宏 | 行段 | 作用 | 编译时影响 |
|---|--------|------|------|------------|
| 1 | `MT7992` | L14, L5347 | 整个文件门控 | 不定义则全文件删除 |
| 2 | `KERNEL_VERSION(4,1,0) > LINUX_VERSION_CODE` | L26-33 | 老内核 `f_op->write` | 文件写方法选型 |
| 3 | `KERNEL_VERSION(4,10,0) <= LINUX_VERSION_CODE` | L34-36 | 新内核 `kernel_write` | 同上 |
| 4 | 其他内核版本 | L37-40 | 中间版本 `__vfs_write` | 同上 |
| 5 | `CONFIG_ATE` | L182-191 | ATE 测试数据（ltf_sym_code, tbrx_phy_ctrl） | ATE 测试仪表模式 |
| 6 | `CONFIG_ATE` | L4227-4511 | HETB 手动发/收/SPE/MIB | 同上 |
| 7 | `CONFIG_AP_SUPPORT` (未定义时) | L245-259, L494-495 | 轮询所有 band 的聚合信息 | STA 模式与 AP 模式不同 |
| 8 | `CONFIG_AP_SUPPORT` (定义时) | L262, L519-526, L599-606 | AP 模式下使用 `hc_get_hw_band_idx` | AP 特有 Beacon 统计 |
| 9 | `TRACELOG_TCP_PKT` | L788-793 | TCP 收发包统计日志 | 调试 TCP 吞吐 |
| 10 | `ERR_RECOVERY` | L1619-1622 | 错误恢复 `ShowSerProc2` | 异常恢复调试信息 |
| 11 | `MT7992_FPGA` | L1356-1362 | FPGA 验证 `chip_show_txv_info` 桩 | FPGA 原型验证 |
| 12 | `MT7992_FPGA` | L5328-5330 | FPGA 版 `show_txv_info` 注册 | 同上 |
| 13 | `RANDOM_PKT_GEN` | L1365-1597 | 随机发包调试：调度器压力测试 | DMA/DRR 调度调试 |
| 14 | `RANDOM_PKT_GEN` | L5308-5311 | 注册 `set_txctrl_proc` 和 `regular_pause_umac` | 同上 |
| 15 | `VOW_SUPPORT` | L4125-4218 | VOW 语音 QoS 统计：空口时间、速率、PSM | 语音优化特性 |
| 16 | `VOW_SUPPORT` | L5313-5327 | 注册 VOW 相关函数指针 | 同上 |
| 17 | `KERNEL_VERSION(5,15,0) > LINUX_VERSION_CODE` | L5041-5051, L5126-5133, L5160-5164 | kernel >= 5.15 无需 `set_fs(KERNEL_DS)` | 内核 API 差异 |
| 18 | `KERNEL_VERSION(4,1,0) > LINUX_VERSION_CODE` | L5194-5198 | 老内核文件写路径 | 兼容 4.1 以下 |
| 19 | `KERNEL_VERSION(4,10,0) <= LINUX_VERSION_CODE` | L5199-5200 | 新内核 `kernel_write` | 兼容 4.10+ |
| 20 | 其他内核版本 | L5201-5203 | 中间 `__vfs_write` | 兼容 |

---

## 四、关键子调用链详解

### 4.1 WTBL 读写路径（硬件表访问核心）

```
chip_dump_wtbl_info(wtbl_idx)                    (L3696)
  ├── halWtblReadRaw(pAd, wtbl_idx, TYPE_LMAC, ...) (L2236-2272)
  │     ├── LWTBL_CONFIG(u2EntryIdx)             → WF_WTBLON_TOP_WIUCR 寄存器写
  │     ├── u4SrcAddr = LWTBL_IDX2BASE(...)      → 地址宏
  │     └── *dest_cpy++ = IO_R_32(u4SrcAddr)     → 循环读 DW
  ├── halWtblReadRaw(pAd, wtbl_idx, TYPE_UMAC, ...)
  │     ├── UWTBL_CONFIG(u2EntryIdx)
  │     └── IO_R_32() 循环
  └── dump_fmac_wtbl_info(lwtbl, uwtbl)          (L3662)
        ├── parse_fmac_lwtbl_DW0_1() ～ DW14()   → 按 DW 解析 LWTBL 位域
        ├── parse_fmac_lwtbl_mlo_info()           → DW28-30 (MLO 链接信息)
        ├── parse_fmac_lwtbl_DW31()               → BA 窗口/重传配置
        ├── parse_fmac_lwtbl_DW32()               → OM/RxD 复制/ACK
        ├── parse_fmac_lwtbl_rx_stats()           → DW33-35 (RSSI/SNR)
        ├── parse_fmac_uwtbl_mlo_info()           → MLO 地址/OMLD_ID
        ├── parse_fmac_uwtbl_pn_sn()              → PN/序列号解析
        ├── parse_fmac_uwtbl_key_info()           → KeyLoc → dump_key_table() → halWtblReadRaw(key)
        └── parse_fmac_uwtbl_msdu_info()          → AMSDU 配置
```

**有源码点：**
- `LWTBL_CONFIG`, `UWTBL_CONFIG`, `KEYTBL_CONFIG` — 宏定义在闭源 header (`rt_config.h`/`mt7992_cr.h`)
- `IO_R_32`, `IO_W_32` — 寄存器读写原语
- `LWTBL_IDX2BASE`, `UWTBL_IDX2BASE`, `KEYTBL_IDX2BASE` — 地址计算宏

### 4.2 PLE/PSE/DRR 队列调试路径

```
chip_show_ple_info(ctrl, arg)                    (L1995)
  ├── chip_get_ple_acq_stat(pAd, ple_stat)       → HW_IO_READ32 WF_PLE_TOP_AC*_QUEUE_EMPTY*
  ├── chip_get_ple_txcmd_stat(pAd, ...)          → HW_IO_READ32
  ├── chip_get_sta_pause_by_band()               → HW_IO_WRITE32/READ32 WF_DRR_TOP_*
  │      (切换 band → 读 Station Pause bitmap、TWT Pause bitmap)
  ├── HW_IO_READ32 读取 PLE 空闲页/组信息
  ├── chip_show_sta_acq_info_new()               → 遍历 STA AC 队列 → HW_IO_WR/RD 查询每队列 FID
  └── chip_show_txcmdq_info()                    → 遍历 TXCMD 队列

chip_show_pse_info(ctrl, arg)                    (L797)
  └── HW_IO_READ32 大量 WF_PSE_TOP_* 寄存器读 → 打印 PBUF/页流控/队列空状态

chip_show_dmasch_info(ctrl, arg)                 (L1127)
  ├── 遍历 Queue → Group 映射表 (WF_HIF_DMASHDL_TOP_QUEUE_MAPPING0/1)
  ├── 读各 Group Status/Quota/PktCnt → 校验一致性
  └── 与 PLE/PSE HIF 页计数做 mismatch 检查
```

### 4.3 DMA 信息路径

```
chip_show_dma_info(ctrl)                         (L3903)
  ├── HOST_DMA0: INT_STA/ENA, GLO_CFG, 16 TX Ring + 13 RX Ring dump
  ├── PCIe1: 额外 2 TX Ring + 4 RX Ring
  ├── MCU_DMA0: INT_STA/ENA, GLO_CFG, 7 TX Ring + 10 RX Ring
  └── MEM_DMA: 2 TX Ring + 2 RX Ring

dump_dma_tx_ring_info(ctrl, ...)                 (L3863)
  └── RTMP_IO_READ32 ring_base[0..3] → Base/Cnt/CIDX/DIDX → queue depth

dump_dma_rx_ring_info(ctrl, ...)                 (L3882)
  └── RTMP_IO_READ32 ring_base[0..3] → Base/Ctrl1/CIDX/DIDX → queue depth
```

### 4.4 FW 调试 / 异常转储路径

```
chip_show_fw_debg_info(pAd, cpu_type)            (L4986)
  └── ShowPcLpHistory(pAd, FALSE, cpu_type, count)  (L4930)
        ├── CONN_DBG_CTL_WF_MCU_DBGOUT_SEL → 选择 WA/WM log
        ├── CONN_DBG_CTL_WF_MCU_DBG_PC_LOG_SEL/LOG → PC 历史 (32 entries)
        └── CONN_DBG_CTL_WF_MCU_DBG_GPR_LOG_SEL/LOG → LR 历史 (32 entries)

chip_show_cmd_timeout_info(pAd)                  (L5221)
  ├── show_trinfo_proc()                        → TX Ring 信息
  ├── 读 0x00400000 dump_size → 转储 FW dump
  ├── ShowPcLpHistory()                          → PC/LR 日志
  ├── chip_dbg->show_coredump_proc()             → 写二进制 core dump 文件
  └── chip_dbg->show_wfdma_info()               → WFDMA 寄存器区域 dump

chip_show_coredump_proc(pAd, mcu_type)           (L5120)
  ├── 读 ctrl_info_ram_addr + 0x4 → EXP_DUMP_PUTTING_DONE 标记
  ├── 依 mcu_type 选择 WM_COREDUMP_INFO[] / WA_COREDUMP_INFO[]
  │     WM: ULM0(0x800000,0x4C000), ULM1, ULM2, fw_dump_wmcpu.cmm, CRAM, CONN_INFRA
  │     WA: WACPU_CRAM, fw_dump_wacpu.cmm, WACPU_ILM, WACPU_DLM
  └── filp_open → HW_IO_READ32 循环 → kernel_write / filp_close
```

---

## 五、有源码汇总表

| 边界类型 | 符号/API | 所在文件 (推测) | 用途 |
|----------|----------|-----------------|------|
| **数据结构** | `struct hdev_ctrl`, `struct _RTMP_ADAPTER`, `struct _RTMP_CHIP_DBG` | `rt_config.h` 或 `hdev.h` | 驱动核心上下文，本文件只使用其字段 |
| **寄存器读写宏** | `RTMP_IO_READ32`/`WRITE32` | `rt_config.h` | 带地址转换的 IO 读/写 |
| **寄存器读写宏** | `HW_IO_READ32`/`WRITE32` | `rt_config.h` | 直接硬件 IO 读/写 |
| **寄存器读写宏** | `MAC_IO_READ32`/`WRITE32` | `rt_config.h` | MAC 总线 IO 读/写 |
| **寄存器读写宏** | `PHY_IO_READ32`/`WRITE32` | `rt_config.h` | PHY 总线 IO 读/写 |
| **寄存器读写宏** | `IO_R_32`/`IO_W_32` | `rt_config.h` | WTBL 专用读写原语 |
| **WTBL 配置宏** | `LWTBL_CONFIG`, `UWTBL_CONFIG`, `KEYTBL_CONFIG` | `chip/mt7992_cr.h` | WTBL 表选择配置 |
| **WTBL 地址宏** | `LWTBL_IDX2BASE`, `UWTBL_IDX2BASE`, `KEYTBL_IDX2BASE` | `chip/mt7992_cr.h` | WTBL 表基址计算 |
| **芯片能力接口** | `hc_get_chip_cap()`, `hc_get_hw_band_idx()`, `hc_get_hdev_privdata()`, `hc_get_chip_dbg()` | `hdev/hdev.h` | 适配层：获取芯片属性 |
| **WiFi 设备接口** | `wdev_search_by_wcid()`, `HcGetWmmIdx()`, `HcGetBandByWdev()` | `hdev/hdev.h` 或有源码 | STA 设备查询 |
| **公共调试接口** | `Show_Mib_Info_Proc`, `ShowPLEInfo`, `ShowPseInfo`, `show_trinfo_proc`, `ShowTXDInfo`, `Show_MibBucket_Proc`, `show_mib_proc`, `show_tpinfo_proc` | 其他 `.c` 文件 | 外部模块调试函数 |
| **OS 适配层** | `os_alloc_mem`/`os_free_mem`/`os_zero_mem`/`os_str_tol`/`rstrtok`/`NdisZeroMemory`/`NdisCopyMemory`/`os_snprintf_error` | `rt_config.h`/`os/` | OS 抽象层 |
| **内核 API** | `snprintf`, `kernel_write`, `filp_open`, `filp_close`, `get_fs`/`set_fs` | Linux 内核 | 内核文件/内存操作 |

---

## 六、代码规模统计

| 分类 | 行数 | 占比 |
|------|------|------|
| 静态数据表 (queue info, register tables) | ~200 | 3.7% |
| TMAC/AGG/MIB 信息函数 | ~300 | 5.6% |
| PSE 信息函数 | ~260 | 4.9% |
| DMASCH 信息函数 | ~230 | 4.3% |
| PLE/DRR 信息函数 | ~350 | 6.5% |
| WTBL 解析框架 (parse_* + dump_*) | ~1050 | 19.6% |
| DMA 信息函数 | ~210 | 3.9% |
| FW 调试/PC 历史/IRQ 历史 | ~300 | 5.6% |
| 异常转储 (coredump/wfdma/cmd_timeout) | ~350 | 6.5% |
| 条件编译块 (RANDOM_PKT_GEN) | ~240 | 4.5% |
| 条件编译块 (CONFIG_ATE) | ~290 | 5.4% |
| 条件编译块 (VOW_SUPPORT) | ~100 | 1.9% |
| 注册函数 `mt7992_chip_dbg_init` | ~65 | 1.2% |
| 其他 (includes, macros, 空函数) | ~150 | 2.8% |
| 空白/注释 | ~1200 | 22.4% |

---

## 七、发现的 "TODO" 占位符

| 行号 | 注释 | 描述 |
|------|------|------|
| L1904 | `chip_get_dis_sta_map` | 空实现，未实现 disable STA map 读取 |
| L1978 | `chip_show_drr_info` | return TRUE (空实现) |
| L2228 | `halWtblWriteRaw` else 分支 | `/*TODO:*/` 未处理未知 WTBL 类型 |
| L2263 | `halWtblReadRaw` else 分支 | `/* TODO: */` 未处理未知 WTBL 类型 |
| L4625, L4648, L4756 | MT7992 TODO | 寄存器地址待确认 |
| L5282 | `dbg_ops->dump_ps_table = NULL` | Power Save 表转储未实现 |
| L5288 | `dbg_ops->show_pse_data = NULL` | PSE 数据读取不支持（host 侧） |
| L5292 | `dbg_ops->show_txv_info = NULL` | 默认未注册 TXV 信息 |

---

## 八、芯片寄存器地址空间片段

涉及的关键寄存器基地址族：

| 地址族 | 用途 |
|--------|------|
| `WF_PLE_TOP_*` (0x8206xxxx) | PLE 包缓冲引擎寄存器 |
| `WF_PSE_TOP_*` (0x820cxxxx) | PSE 包缓冲引擎寄存器 |
| `WF_HIF_DMASHDL_TOP_*` (0x5000Axxx) | HIF DMA 调度器寄存器 |
| `WF_WFDMA_HOST_DMA0_*` | Host DMA0 引擎寄存器 |
| `WF_WFDMA_MCU_DMA0_*` | MCU DMA0 引擎寄存器 |
| `WF_WFDMA_MEM_DMA_*` | MEM DMA 引擎寄存器 |
| `WF_DRR_TOP_*` (0x8208xxxx) | DRR (Deficit Round Robin) 寄存器 |
| `WF_WTBLON_TOP_*` | WTBL (Wireless Table) 引擎寄存器 |
| `BN0_WF_TMAC_TOP_*` / `BN0_WF_RMAC_TOP_*` | Band0 TMAC/RMAC 寄存器 |
| `BN0_WF_MIB_TOP_*` | Band0 MIB 统计计数器 |
| `WF_UMIB_TOP_*` | UMAC MIB 统计计数器 |
| `CONN_DBG_CTL_WF_MCU_*` | MCU 调试控制寄存器 |
| `0x41F0xx` | WM MCU 固件调试信息区 |
| WM 内存映射 `0x00400000` ~ `0x00800000` | FW ILM/ULM dump 区域 |
| WA 内存映射 `0x10000000` ~ `0x10200000` | WA CPU ILM/DLM dump 区域 |
| `0x7C056xxx` | 连接层 Infra RAM (coredump 控制信息) |

---

## 九、总结

`mt7992_dbg.c` 是 **MT7992 芯片 Debug 功能的完全开源实现**，覆盖：

1. **MAC 寄存器直接读取** → TMAC、MIB、AGG、PSE、PLE、DMASCH、DRR 状态
2. **WTBL 硬件表完整解析** → 通过 `halWtblReadRaw`/`halWtblWriteRaw` 访问 LMAC、UMAC、KEY 三张硬件表，逐 DW 解析位域
3. **DMA 环形队列监视** → HOST/MCU/MEM 三组 DMA 引擎的全 TX/RX Ring CIDX/DIDX 深度查询
4. **FW 调试与异常转储** → PC 历史、LR 历史、调度跟踪、程序跟踪、完整 coredump 写入文件系统

**闭源分界非常清晰**：所有 `hwdev`/`hdev_ctrl` 层的抽象接口（`hc_*` 系列、`RTMP_IO_*` 系列、`HW_IO_*` 系列、`MAC_IO_*` 系列）以及 WTBL 的硬件配置宏定义在闭源 header 中，本文件仅作为这些接口的调用方。文件只有一个导出函数 `mt7992_chip_dbg_init()`，上层通过 `struct _RTMP_CHIP_DBG` 函数指针表统一回调。
