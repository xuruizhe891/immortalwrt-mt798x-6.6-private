# wlan_hwifi 调试工具 + wlan_ioctl 追溯报告

> 分析日期: 2026-07-12
> 文件版本: mt_hwifi 分支（`package/mtk/drivers/mt_hwifi/src/`）
> 所有输出用中文。

---

## 文件清单（实际路径，共 6 个文件）

| # | 文件名 | 行数 | 实际路径 |
|---|--------|------|----------|
| 1 | `mt7993_dbg.c` | 3480 | `package/mtk/drivers/mt_hwifi/src/wlan_hwifi/tools/mt7993_dbg.c` |
| 2 | `mt7992_dbg.c` | 3479 | `package/mtk/drivers/mt_hwifi/src/wlan_hwifi/tools/mt7992_dbg.c` |
| 3 | `mt7990_dbg.c` | 3437 | `package/mtk/drivers/mt_hwifi/src/wlan_hwifi/tools/mt7990_dbg.c` |
| 4 | `mt7915_dbg.c` | 2846 | `package/mtk/drivers/mt_hwifi/src/wlan_hwifi/tools/mt7915_dbg.c` |
| 5 | `mtk_pci_dma.c` | 2813 | `package/mtk/drivers/mt_hwifi/src/wlan_hwifi/bus/mtk_pci_dma.c` |
| 6 | `wlan_ioctl.c` | 2143 | `package/mtk/drivers/mt_hwifi/src/mt_wifi/wlanif/wlan_ioctl.c` |

> 注：`mt_wifi7/` 和 `mt_hwifi/` 两个副本的 `mt7993_dbg.c` 经 diff 验证完全相同。

---

## 一、mt7993_dbg.c（3480 行）

### 1.1 函数总表

| # | 函数名 | 性质 | 起始行 | 说明 |
|---|--------|------|--------|------|
| 1 | `mt7993_get_mib_idx_cnt` | static | ~68 | 获取 MIB index 计数 |
| 2 | `mt7993_dump_mib_info` | static int | ~80 | dump MIB 信息（seq_file） |
| 3 | `chip_get_ple_acq_stat` | static | ~200 | 读取 PLE AC queue 状态 |
| 4 | `chip_get_ple_txcmd_stat` | static | ~280 | 读取 PLE TXCMD 状态 |
| 5 | `chip_get_dis_sta_map` | static | ~300 | 获取 disable station map |
| 6 | `chip_get_sta_pause` | static | ~360 | 获取 station pause 状态 |
| 7 | `chip_show_sta_acq_info` | static void | ~400 | 显示 STA ACQ 信息 |
| 8 | `chip_show_txcmdq_info` | static void | ~1035 | 显示 TXCMD queue 信息 |
| 9 | `dump_ple_txd` | static void | ~1084 | dump PLE TXD 内容 |
| 10 | `mt7993_show_ple_info` | static int | ~1105 | 显示 PLE 信息（seq_file） |
| 11 | `chip_get_ple_acq_stat_all` | static | ~1230 | 获取所有 PLE ACQ 状态 |
| 12 | `mt7993_show_pse_info` | static int | ~1300 | 显示 PSE 信息 |
| 13 | `mt7993_dump_agg_info` | static int | ~1400 | dump AGG 聚合信息 |
| 14 | `halWtblReadRaw` | static u32 | ~1407 | 读取硬件 WTBL 原始数据 |
| 15 | `parse_fmac_lwtbl_DW0_1` | static void | ~1464 | 解析 LMAC WTBL DW0/1 |
| 16 | `parse_fmac_lwtbl_DW2` | static void | ~1520 | 解析 LMAC WTBL DW2 |
| 17 | `parse_fmac_lwtbl_DW3` | static void | ~1570 | 解析 LMAC WTBL DW3 |
| 18 | `parse_fmac_lwtbl_DW4` | static void | ~1623 | 解析 LMAC WTBL DW4 |
| 19 | `parse_fmac_lwtbl_DW5` | static void | ~1678 | 解析 LMAC WTBL DW5 |
| 20 | `parse_fmac_lwtbl_DW6` | static void | ~1705 | 解析 LMAC WTBL DW6 |
| 21 | `parse_fmac_lwtbl_DW7` | static void | ~1753 | 解析 LMAC WTBL DW7 |
| 22 | `parse_fmac_lwtbl_DW8` | static void | ~1795 | 解析 LMAC WTBL DW8 |
| 23 | `parse_fmac_lwtbl_DW9` | static void | ~1843 | 解析 LMAC WTBL DW9 |
| 24 | `hw_rate_ofdm_str` | static char * | ~1884 | OFDM 速率转字符串 |
| 25 | `hw_rate_str` | static char * | ~1916 | 速率模式转字符串 |
| 26 | `parse_rate` | static void | ~1926 | 解析速率字段 |
| 27 | `parse_fmac_lwtbl_DW10` | static void | ~1952 | 解析 LMAC WTBL DW10 |
| 28 | `parse_fmac_lwtbl_DW11` | static void | ~1979 | 解析 LMAC WTBL DW11 |
| 29 | `parse_fmac_lwtbl_DW12` | static void | ~2001 | 解析 LMAC WTBL DW12 |
| 30 | `parse_fmac_lwtbl_DW13` | static void | ~2042 | 解析 LMAC WTBL DW13 |
| 31 | `parse_fmac_lwtbl_DW3_E1` | static void | ~2313 | 解析 E1 版 DW3 |
| 32 | `parse_fmac_lwtbl_DW5_E1` | static void | ~2368 | 解析 E1 版 DW5 |
| 33 | `parse_fmac_lwtbl_DW28_E1` | static void | ~2408 | 解析 E1 版 DW28 |
| 34 | `parse_fmac_lwtbl_DW29_E1` | static void | ~2448 | 解析 E1 版 DW29 |
| 35 | `parse_fmac_lwtbl_DW30_E1` | static void | ~2489 | 解析 E1 版 DW30 |
| 36 | `parse_fmac_lwtbl_DW28` | static void | ~2527 | 解析 LMAC WTBL DW28 |
| 37 | `parse_fmac_lwtbl_DW29` | static void | ~2568 | 解析 LMAC WTBL DW29 |
| 38 | `parse_fmac_lwtbl_DW30` | static void | ~2608 | 解析 LMAC WTBL DW30 |
| 39 | `parse_fmac_lwtbl_DW31` | static void | ~2649 | 解析 LMAC WTBL DW31 |
| 40 | `parse_fmac_lwtbl_rx_stats` | static void | ~2676 | 解析 RX 统计 |
| 41 | `parse_fmac_uwtbl_pn` | static void | ~2714 | 解析 UMAC WTBL PN |
| 42 | `parse_fmac_uwtbl_sn` | static void | ~2751 | 解析 UMAC WTBL SN |
| 43 | `dump_key_table` | static void | ~2800 | dump 密钥表 |
| 44 | `parse_fmac_uwtbl_others` | static void | ~2845 | 解析 UMAC WTBL 其他 |
| 45 | `dump_fmac_wtbl_info` | static void | ~2910 | dump WTBL 信息主函数 |
| 46 | `mt7993_dump_wtbl_info` | static int | ~2940 | 显示 WTBL 信息 |
| 47 | `mtk_eeprom_debugfs` | static int | ~2994 | 显示 EEPROM 内容 |
| 48 | `mt7993_dbg_rro` | static int | ~3017 | RRO 调试信息 |
| 49 | `mt7993_show_rro_mib` | static int | ~3091 | 显示 RRO MIB |
| 50 | `rro_se_tbl_ctl_read_debugfs` | static ssize_t | ~3126 | RRO session table 读 |
| 51 | `rro_se_tbl_ctl_write_debugfs` | static ssize_t | ~3180 | RRO session table 写 |
| 52 | `addr_elem_read_debugfs` | static ssize_t | ~3267 | addr_elem 读 |
| 53 | `addr_elem_write_debugfs` | static ssize_t | ~3280 | addr_elem 写 |
| 54 | `mt7993_dump_addr_elem` | static int | ~3328 | dump addr_elem |
| 55 | `mt7993_reg_set` | static int (HW_DBG) | ~3371 | reg 写 |
| 56 | `mt7993_reg_get` | static int (HW_DBG) | ~3380 | reg 读 |
| 57 | `mt7993_dbgfs_init` | static void | ~3393 | debugfs 初始化 |
| 58 | `mt7993_dbgfs_exit` | static void | ~3425 | debugfs 退出（空实现） |
| 59 | `mt7993_dbgfs_alloc` | static int | ~3431 | debugfs 分配资源 |
| 60 | `mt7993_dbgfs_free` | static void | ~3444 | debugfs 释放资源 |
| 61 | `mtk_chip_7993_dbg_init` | (module_init) | ~3463 | 模块初始化 |
| 62 | `mtk_chip_7993_dbg_exit` | (module_exit) | ~3469 | 模块退出 |

### 1.2 条件编译宏

- `#ifdef HW_DBG` — 包围 `mt7993_reg_set`/`mt7993_reg_get`/`fops_regval`
- `#ifdef CONFIG_HWIFI_DBG_ISR` — 包围 `.show_isr_info` 字段
- `#ifdef CONFIG_HWIFI_64BIT_SUPPORT` — 在 `halWtblReadRaw` 和 `pci_dma_hw_init_queue_cmm` 等中

### 1.3 空函数

- `mt7993_dbgfs_exit`（~3425）— 函数体为空

### 1.4 跨模块引用

- 调用 `mtk_wsys_dev_debugfs_plugin()` / `mtk_wsys_dev_debugfs_unplug()`（来自 `wlan_hwifi` 框架）
- 调用 `bus_read()` / `bus_write()` / `bus_set()` / `bus_get_field()`（来自 `wlan_hwifi/bus/`）
- 调用 `seq_file` 系列函数（Linux 内核 seq_file API）
- 调用 `dev_get_drvdata()` / `to_hw_dev()` / `to_pci_trans()` 等转换宏（来自 `wlan_hwifi` 头文件）
- 调用 `mt_debugfs_create_devm_seqfile()` / `mt_debugfs_create_file()`（mtk 封装）
- 调用 `halWtblReadRaw()` 内部调用 `LWTBL_CONFIG` / `UWTBL_CONFIG` / `KEYTBL_CONFIG` 宏
- `get_addr_elem()` 和 `struct ba_session_tbl` 引用自 RRO 子模块

---

## 二、mt7992_dbg.c（3479 行）

### 2.1 函数总表

与 `mt7993_dbg.c` **结构完全相同**，仅函数名前缀从 `mt7993_` 替换为 `mt7992_`：
- `mt7992_dump_mib_info`, `mt7992_show_pse_info`, `mt7992_show_ple_info`
- `mt7992_dump_agg_info`, `mt7992_dump_wtbl_info`
- `mt7992_dbg_rro`, `mt7992_show_rro_mib`
- `mt7992_dump_addr_elem`
- `mt7992_dbgfs_init` / `mt7992_dbgfs_exit` / `mt7992_dbgfs_alloc` / `mt7992_dbgfs_free`
- `mt7992_reg_set` / `mt7992_reg_get` (HW_DBG)
- `mtk_chip_7992_dbg_init` / `mtk_chip_7992_dbg_exit`

与 mt7993 共享的通用辅助函数（完全一致）：
- `halWtblReadRaw`, `parse_fmac_lwtbl_DW0_1` 到 `DW13`
- `parse_fmac_lwtbl_DW3_E1` 到 `DW30_E1`, `parse_fmac_lwtbl_DW28` 到 `DW31`
- `parse_fmac_uwtbl_pn/sn/others`, `dump_key_table`, `dump_fmac_wtbl_info`
- `mtk_eeprom_debugfs`
- `rro_se_tbl_ctl_read/write_debugfs`, `addr_elem_read/write_debugfs`

**差异点**：`mt7992_dbg_rro` 中 RRO 调试寄存器遍历范围比 mt7993 少（没有 0x105-0x131 的单个寄存器写入），但包含了完整的 for 循环地址扫描。

### 2.2 条件编译宏

与 mt7993_dbg.c 完全相同。

### 2.3 空函数

- `mt7992_dbgfs_exit` — 空实现

### 2.4 跨模块引用

与 mt7993_dbg.c 完全相同。

---

## 三、mt7990_dbg.c（3437 行）

### 3.1 函数总表

同样与 `mt7993_dbg.c` **结构完全相同**，前缀为 `mt7990_`。

**关键差异**：
- `mt7990_dbg_rro()` 的 RRO 调试寄存器遍历方式较简单，仅逐个写 0xa124 寄存器（0x100-0x131 中的 12 个值），没有 for 循环地址扫描。
- `mt7990_show_rro_mib()` 中 STAT_2 必须先读的注释。

### 3.2 条件编译宏

与 mt7993_dbg.c 完全相同。

### 3.3 空函数

- `mt7990_dbgfs_exit` — 空实现

### 3.4 跨模块引用

与 mt7993_dbg.c 完全相同。

---

## 四、mt7915_dbg.c（2846 行）

### 4.1 函数总表

| # | 函数名 | 性质 | 说明 |
|---|--------|------|------|
| 1 | `mt7915_dump_rxd_info` | static void | dump RXD 信息 |
| 2 | `mt7915_dump_txd_info` | static void | dump TXD 信息 |
| 3 | `mt7915_dump_mib_info` | static int | dump MIB 信息 |
| 4 | `chip_get_ple_acq_stat` | static void | 获取 PLE ACQ 状态 |
| 5 | `chip_get_ple_txcmd_stat` | static void | 获取 PLE TXCMD 状态 |
| 6 | `chip_get_dis_sta_map` | static void | 获取 disable station map |
| 7 | `chip_get_sta_pause` | static void | 获取 station pause |
| 8 | `chip_show_sta_acq_info` | static void | 显示 STA ACQ 信息 |
| 9 | `chip_show_txcmdq_info` | static void | 显示 TXCMD queue |
| 10 | `dump_ple_txd` | static void | dump PLE TXD |
| 11 | `mt7915_show_ple_info` | static int | 显示 PLE 信息 |
| 12 | `mt7915_dump_agg_info` | static int | dump AGG |
| 13 | `halWtblReadRaw` | static u32 | 读硬件 WTBL |
| 14~30 | `parse_fmac_lwtbl_DW*` | static void | WTBL 字段解析函数（13个） |
| 31~34 | `parse_fmac_lwtbl_DW*_E1` | static void | E1 变体（3个） |
| 35~38 | `parse_fmac_lwtbl_DW28~31` | static void | RX 统计解析 |
| 39 | `parse_fmac_uwtbl_pn` | static void | PN 解析 |
| 40 | `parse_fmac_uwtbl_sn` | static void | SN 解析 |
| 41 | `dump_key_table` | static void | dump 密钥表 |
| 42 | `parse_fmac_uwtbl_others` | static void | 其他 UWTBL |
| 43 | `dump_fmac_wtbl_info` | static void | WTBL 组装 |
| 44 | `mt7915_dump_wtbl_info` | static int | 显示 WTBL |
| 45 | `mtk_eeprom_debugfs` | static int | EEPROM |
| 46 | `mt7915_reg_set` | static int (HW_DBG) | reg 写 |
| 47 | `mt7915_reg_get` | static int (HW_DBG) | reg 读 |
| 48 | `mt7915_dbgfs_init` | static void | debugfs 初始化 |
| 49 | `mt7915_dbgfs_exit` | static void | debugfs 退出（空） |
| 50 | `mtk_chip_7915_dbg_init` | module_init | 模块初始化 |
| 51 | `mtk_chip_7915_dbg_exit` | module_exit | 模块退出 |

**与 mt799x 系列的关键差异**：
- 没有 `mt799x_dbg_rro` / `rro_mib` / `addr_elem` / `rro_se_tbl` 等 RRO 调试函数
- 没有 `show_isr_info` 字段
- 没有 `dbgfs_alloc` / `dbgfs_free` 接口
- `mt7915_dbgfs_init` 注册的 debugfs 文件较少（`mib`, `pse`, `ple`, `agg`, `wtbl`, `efuse`, `regidx`, `regval`）

### 4.2 条件编译宏

- `#ifdef HW_DBG` — 包围 reg_set/reg_get/fops_regval

### 4.3 空函数

- `mt7915_dbgfs_exit`（~2815）— 函数体为空

### 4.4 跨模块引用

与 mt7993_dbg.c 基本相同，但所有 `mt7993_` 前缀替换为 `mt7915_`。没有 RRO 子模块依赖。

---

## 五、mtk_pci_dma.c（2813 行）

### 5.1 函数总表

| # | 函数名 | 性质 | 说明 |
|---|--------|------|------|
| 1 | `pci_io_read` | static u32 | MMIO 读 |
| 2 | `pci_io_write` | static void | MMIO 写 |
| 3 | `pci_io_write_range` | static void | MMIO 批量写 |
| 4 | `pci_io_read_range` | static void | MMIO 批量读 |
| 5 | `fill_rxd` | inline void | 填充 RX descriptor |
| 6 | `pci_dma_set_irq_mask` | static void | 设置 IRQ mask |
| 7 | `pci_dma_irq_ena_set` | static void | IRQ 使能设置 |
| 8 | `pci_dma_irq_ena_clr` | static void | IRQ 使能清除 |
| 9 | `pci_dma_irq_enable` | static void | IRQ 使能 |
| 10 | `pci_dma_irq_disable` | static void | IRQ 禁止 |
| 11 | `pci_dma_get_txq_by_attr` | static inline s8 | 按属性查找 TX queue |
| 12 | `pci_dma_set_queue_common` | static int | 设置 queue 公共参数 |
| 13 | `pci_dma_set_tx_queue_desc` | static int | 设置 TX queue 描述符 |
| 14 | `pci_dma_tx_alloc_cb` | static int | TX CB 分配 |
| 15 | `pci_dma_tx_free_cb` | static void | TX CB 释放 |
| 16 | `pci_dma_alloc_tx_queue` | static int | 分配 TX queue |
| 17 | `pci_dma_free_tx_queue` | static void | 释放 TX queue |
| 18 | `pci_dma_set_rx_queue_desc` | static int | 设置 RX queue 描述符 |
| 19 | `pci_dma_set_rx_queue_ops` | static int | 设置 RX queue 操作表 |
| 20 | `pci_dma_set_queue_ops` | static int | 设置所有 queue 操作表 |
| 21 | `pci_dma_set_free_notify_ver` | static int | 设置 free notify 版本 |
| 22 | `pci_dma_rx_alloc_cb` | static int | RX CB 分配 |
| 23 | `pci_dma_rx_free_cb` | static void | RX CB 释放 |
| 24 | `pci_dma_alloc_rx_queue` | static int | 分配 RX queue |
| 25 | `pci_dma_free_rx_queue` | static void | 释放 RX queue |
| 26 | `pci_dma_alloc_queue` | static int | 分配 TX+RX queues |
| 27 | `pci_dma_alloc_resource` | static int | 分配所有资源 |
| 28 | `pci_dma_free_queue` | static void | 释放所有 queues |
| 29 | `pci_dma_free_resource` | static void | 释放所有资源 |
| 30 | `pci_dma_init_tx_data_queue` | static void | 初始化 TX data queue |
| 31 | `rx_pkt_total_size` | inline size_t | 计算 RX packet 总大小 |
| 32 | `pci_dma_rx_pkt_alloc` | void * | RX packet 分配 |
| 33 | `pci_dma_init_rx_event_queue` | static void | 初始化 RX event queue |
| 34 | `pci_dma_rx_process_work` | void (CONFIG_HWIFI_RX_PROCESS_WORKQUEUE) | RX 处理 work |
| 35 | `pci_dma_init_rx_process_work` | int (CONFIG_HWIFI_RX_PROCESS_WORKQUEUE) | 初始化 RX workqueue |
| 36 | `pci_dma_exit_rx_process_work` | void (CONFIG_HWIFI_RX_PROCESS_WORKQUEUE) | 退出 RX workqueue |
| 37 | `pci_dma_init_rx_data_queue` | void | 初始化 RX data queue |
| 38 | `__page_frag_drain` | void (KERNEL_VERSION < 4.10) | 兼容旧内核 |
| 39 | `pci_rx_queue_page_drain` | static void | RX queue page 清理 |
| 40 | `pci_dma_exit_rx_event_queue` | static void | 退出 RX event queue |
| 41 | `pci_dma_exit_rx_data_queue` | void | 退出 RX data queue |
| 42 | `pci_dma_hw_init_tx_queue` | static void | HW 初始化 TX queue（空） |
| 43 | `pci_dma_hw_init_rx_queue` | static void | HW 初始化 RX queue |
| 44 | `pci_dma_hw_init_queue_cmm` | static void | HW 初始化 queue 公共部分 |
| 45 | `pci_dma_hw_exit_queue_cmm` | static void | HW 退出 queue |
| 46 | `pci_dma_hw_init_queues` | static void | HW 初始化所有 queues |
| 47 | `pci_dma_hw_init_queues_after_fwdl` | static void | FW 下载后 init queues |
| 48 | `pci_dma_hw_exit_queues` | static void | HW 退出所有 queues |
| 49 | `pci_irq_handler` | static irqreturn_t | 中断处理 |
| 50 | `pci_dma_kick_queue` | inline void | 触发 queue |
| 51 | `pci_dma_tx_tail_sync` | static int | TX tail 同步 |
| 52 | `pci_dma_tx_done_poll` | static int | TX done NAPI poll |
| 53 | `pci_dma_swi_ser` | static int | SWI SER 中断处理 |
| 54 | `pci_dma_wdt_ser` | static int | WDT SER 中断处理 |
| 55 | `pci_dma_swi_handler` | static int | SWI NAPI handler |
| 56 | `pci_tx_queue_read` | static inline void | seq_file 读 TX queue |
| 57 | `pci_rx_queue_read` | static inline void | seq_file 读 RX queue |
| 58 | `pci_queues_read` | static int | seq_file 读所有 queue |
| 59 | `pci_dma_rxdmad_parser` | static int | RXDMAD 解析 |
| 60 | `pci_dma_get_event_buf` | static int | 获取 event buf |
| 61 | `pci_dma_get_data_buf` | static int | 获取 data buf |
| 62 | `pci_dma_get_data_buf_by_copy` | static int | 通过 copy 获取 data buf |
| 63 | `pci_dma_get_buf` | static inline int | 获取 buf（分发） |
| 64 | `pci_dma_pause_trxq` | static int | 暂停 TRX queue |
| 65 | `pci_dma_dequeue` | static int | 出队 |
| 66 | `pci_dma_gather_frag` | void | 聚合 fragment |
| 67 | `pci_dma_rx_process` | int | RX 处理主函数 |
| 68 | `pci_dma_rx_poll` | static int | RX NAPI poll |
| 69 | `pci_dma_get_vec_id_by_int_mask` | static u8 | 按 int mask 获取 vec id |
| 70 | `pci_dma_queue_napi_init` | static int | NAPI 初始化 |
| 71 | `pci_dma_queue_napi_exit` | static int | NAPI 退出 |
| 72 | `pci_dma_exit_tx_queue` | static void | TX queue 退出 |
| 73 | `pci_dma_sw_init_tx_queue` | static int | SW 初始化 TX queue |
| 74 | `pci_dma_sw_exit_tx_queue` | static void | SW 退出 TX queue |
| 75 | `pci_dma_sw_init_mcu2host_swi` | static int | MCU2HOST SWI 初始化 |
| 76 | `pci_dma_sw_exit_mcu2host_swi` | static int | MCU2HOST SWI 退出 |
| 77 | `pci_dma_init_rx_queue` | static inline void | 初始化单个 RX queue |
| 78 | `pci_dma_sw_init_rx_queue` | static int | SW 初始化所有 RX queue |
| 79 | `pci_dma_exit_rx_queue` | static inline void | 退出单个 RX queue |
| 80 | `pci_dma_sw_exit_rx_queue` | static int | SW 退出所有 RX queue |
| 81 | `pci_dma_sw_preinit_irq` | static void | SW 预初始化 IRQ |
| 82 | `pci_dma_sw_init_host_int` | static int | SW 初始化 host 中断 |
| 83 | `pci_dma_sw_init_irq` | static int | SW 初始化 IRQ |
| 84 | `pci_dma_sw_exit_irq` | static void | SW 退出 IRQ |
| 85 | `pci_dma_sw_preinit_device` | static int | SW 预初始化设备 |
| 86 | `pci_dma_hw_preinit_device` | static int | HW 预初始化设备 |
| 87 | `pci_dma_preinit_device` | static int | 预初始化设备（入口） |
| 88 | `pci_dma_sw_init_device` | static int | SW 初始化设备 |
| 89 | `pci_dma_hw_init_device` | static int | HW 初始化设备 |
| 90 | `pci_dma_init_device` | static int | 初始化设备（入口） |
| 91 | `pci_dma_init_after_fwdl` | static int | FW 下载后初始化 |
| 92 | `pci_dma_start` | static int | 启动 DMA |
| 93 | `pci_dma_stop` | static void | 停止 DMA |
| 94 | `pci_dma_hw_exit_device` | static void | HW 退出设备 |
| 95 | `pci_dma_sw_exit_device` | static void | SW 退出设备 |
| 96 | `pci_dma_exit_device` | static void | 退出设备（入口） |
| 97 | `pci_dma_add_buf` | static int | 添加 buf 到 queue |
| 98 | `pci_dma_chip_ops_sanity` | static int | chip_ops 完整性检查 |
| 99 | `pci_dma_chip_attached` | static int | chip attach |
| 100 | `pci_dma_match` | static bool | master/slave 匹配 |
| 101 | `pci_dma_tx_queue_skb_raw` | static int | TX skb raw |
| 102 | `pci_dma_tx_mcu_queue` | static int | TX MCU queue |
| 103 | `pci_dma_request_tx` | static bool | TX 请求检测 |
| 104 | `pci_dma_get_txcb` | static inline | 获取 TX CB |
| 105 | `pci_dma_tx_data_queue` | static int | TX data queue |
| 106 | `pci_dma_tx_kick` | static int | TX kick |
| 107 | `pci_dma_tx_free` | static void | TX free（空） |
| 108 | `pci_dma_get_txq` | static int | 获取 TX queue |
| 109 | `pci_dma_int_to_mcu` | static int | 发中断给 MCU |
| 110 | `pci_dma_sw_init_rx_queue_from_bus` | static int | 从 bus 层初始化 RX |
| 111 | `pci_dma_sw_exit_rx_queue_from_bus` | static int | 从 bus 层退出 RX |
| 112 | `pci_dma_switch_node` | static int | 主从节点切换 |
| 113 | `pci_get_rro_mode` | static int | 获取 RRO mode |
| 114 | `pci_init_rro_addr_elem_by_seid` | static bool | 通过 seid 初始化 RRO |
| 115 | `pci_set_pao_sta_info` | static int | 设置 PAO STA info（空） |
| 116 | `pci_set_pn_check` | static int | 设置 PN check（空） |
| 117 | `pci_dma_get_device` | static int | 获取 device 指针 |
| 118 | `pci_dma_get_tx_token_num` | static int | 获取 TX token 数 |

**全局结构体实例**：
- `struct mtk_bus_io_ops pci_mmio_ops` — MMIO 操作表
- `struct mtk_bus_dma_ops pci_dma_ops` — DMA 操作表
- `struct pci_rxq_ops data_rxq_ops` — RX data queue 操作
- `struct pci_rxq_ops data_cp_rxq_ops` — RX data copy queue 操作
- `struct pci_rxq_ops evt_rxq_ops` — RX event queue 操作

### 5.2 条件编译宏

| 宏 | 位置 | 作用 |
|----|------|------|
| `CONFIG_HWIFI_64BIT_SUPPORT` | fill_rxd, pci_dma_hw_init_queue_cmm, pci_dma_rxdmad_parser, pci_dma_add_buf | 64 位 DMA 地址 |
| `CONFIG_HWIFI_RX_PROCESS_WORKQUEUE` | pci_dma_init_rx_data_queue, pci_dma_init_rx_process_work, pci_dma_exit_rx_process_work, pci_dma_rx_process 等 | 使用 workqueue 处理 RX |
| `CONFIG_HWIFI_DBG_ISR` | pci_irq_handler | ISR 调试计数 |
| `KERNEL_VERSION(4,10,0)` | pci_dma_rx_pkt_alloc, __page_frag_drain, pci_rx_queue_page_drain | 内核版本兼容 |

### 5.3 空函数

| 函数 | 行号 | 说明 |
|------|------|------|
| `pci_dma_hw_init_tx_queue` | ~925 | 仅空函数体 |
| `pci_dma_hw_preinit_device` | ~2108 | 仅 `return 0` |
| `pci_dma_tx_free` | ~2520 | 仅空函数体 |
| `pci_set_pao_sta_info` | ~2722 | 仅 `return 0` |
| `pci_set_pn_check` | ~2729 | 仅 `return 0` |

### 5.4 跨模块引用

- 调用 `pci_chip_*()` 系列函数 — 来自 chip 层（如 `pci_chip_dma_enable`, `pci_chip_dma_schdl_init` 等）
- 调用 `mtk_bus_rx_*()` 系列 — 来自 bus 层 callback
- 调用 `rro_*()` 系列 — 来自 RRO 子模块
- 调用 `to_bus_trans()` / `to_pci_trans()` / `to_hw_dev()` 转换宏
- 调用 `mt_rcu_read_lock/unlock` — RCU 封装
- 调用 `mt_init_dummy_netdev()` / `netif_napi_add_weight()` — 网络子系统
- 调用 DMA API: `dma_alloc_coherent`, `dma_map_single`, `dma_unmap_single`
- 调用 Linux PCI API: `pci_alloc_irq_vectors`, `pci_irq_vector`, `request_irq`

---

## 六、wlan_ioctl.c（2143 行）

### 6.1 函数总表

| # | 函数名 | 性质 | 说明 |
|---|--------|------|------|
| 1 | `APUpdate` | void | 重启 BSS |
| 2 | `wlGetInfAdapter` | RTMP_ADAPTER * | 获取接口对应的 adapter |
| 3 | `wlSetSSID` | INT | 设置 SSID |
| 4 | `wlSetBssid` | INT | 设置 BSSID |
| 5 | `wlSetApCliSSID` | INT (APCLI_SUPPORT) | 设置 AP-Client SSID |
| 6 | `wlSetApCliEnable` | INT (APCLI_SUPPORT) | 启用/禁用 AP-Client |
| 7 | `wlSetApCliBSSID` | INT (APCLI_SUPPORT) | 设置 AP-Client BSSID |
| 8 | `wlSetSSIDAdv` | INT | 设置 SSID 高级（隐藏 SSID） |
| 9 | `_ioctlGetDebug` | static STATUS | 获取调试级别 |
| 10 | `_ioctlSetDebug` | static STATUS | 设置调试级别 |
| 11 | `_ioctlShowDbgLvls` | static INLINE STATUS | 显示调试级别 |
| 12 | `_ioctlGetSsid` | static STATUS | 获取 SSID |
| 13 | `_ioctlGetBssid` | static STATUS | 获取 BSSID |
| 14 | `_ioctlSetSsid` | static STATUS | 设置 SSID |
| 15 | `_ioctlStopVap` | static STATUS | 停止 VAP |
| 16 | `_ioctlStartVap` | static STATUS | 启动 VAP |
| 17 | `_ioctlStartWlan` | static STATUS | 启动 WLAN |
| 18 | `_ioctlStopWlan` | static STATUS | 停止 WLAN |
| 19 | `_ioctlGetChannel` | static STATUS | 获取信道 |
| 20 | `_ioctlSetChannel` | static STATUS | 设置信道 |
| 21 | `_ioctlSetHideSsid` | static STATUS | 设置隐藏 SSID |
| 22 | `_ioctlSetDomain` | static STATUS | 设置国家码 |
| 23 | `_ioctlSetRTS` | static STATUS | 设置 RTS 阈值 |
| 24 | `_ioctlSetFrag` | static STATUS | 设置 Frag 阈值 |
| 25 | `_setMbssAuth` | static STATUS | 设置 MBSS 认证 |
| 26 | `_setApcliAuth` | static STATUS (APCLI) | 设置 AP-Client 认证 |
| 27 | `_ioctlSetAuth` | static STATUS | 设置认证模式 |
| 28 | `_ioctlSetCipher` | static STATUS | 设置加密方式 |
| 29 | `_ioctlSetKey` | static STATUS | 设置密钥 |
| 30 | `_ioctlSetUMode` | static STATUS | 设置无线模式 |
| 31 | `_ioctlSetChanWidth` | static STATUS | 设置信道带宽 |
| 32 | `_ioctlSetTxPwr` | static STATUS | 设置发射功率 |
| 33 | `_ioctlSetInterval` | static STATUS | 设置 Beacon 间隔 |
| 34 | `_ioctlSetDtim` | static STATUS | 设置 DTIM |
| 35 | `_ioctlSetShortGI` | static STATUS | 设置短 GI |
| 36 | `_ioctlSetKeyIdx` | static STATUS | 设置密钥索引 |
| 37 | `_ioctlSetIsolate` | static STATUS | 设置 STA 隔离 |
| 38 | `_ioctlGetStaInfo` | static STATUS | 获取 STA 信息列表 |
| 39 | `_ioctlScanReq` | static STATUS | 扫描请求 |
| 40 | `_ioctlScanResults` | STATUS | 获取扫描结果 |
| 41 | `_ioctlResetDev` | static STATUS | 重置设备 |
| 42 | `_ioctlSetTurboLed` | static STATUS | 设置 Turbo LED |
| 43 | `_ioctlGetMfgStatus` | static STATUS | 获取制造状态 |
| 44 | `_ioctlGetStatus` | static STATUS (APCLI) | 获取 AP-Client 状态 |
| 45 | `_ioctlSetBcnIe` | static STATUS (!EXCLUDE_WPS) | 设置 Beacon IE |
| 46 | `_ioctlSetRspIe` | static STATUS (!EXCLUDE_WPS) | 设置 ProbeResp IE |
| 47 | `_ioctlSendEvent` | static STATUS (!EXCLUDE_WPS) | 发送 WPS 事件 |
| 48 | `_ioctlEapSend` | static STATUS (!EXCLUDE_WPS) | 发送 EAP 帧 |
| 49 | `_ioctlSetWpsInProgress` | static STATUS (!EXCLUDE_WPS) | 设置 WPS 进行中 |
| 50 | `_ioctlSetLanAccess` | static STATUS | 设置 LAN 访问 |
| 51 | `_ioctlAddAclMac` | static STATUS | 添加 ACL MAC |
| 52 | `_ioctlDelAclMac` | static STATUS | 删除 ACL MAC |
| 53 | `_ioctlAddAclMacSteer` | static STATUS (TP_FEATURE_STEER) | 添加 Steering ACL |
| 54 | `_ioctlDelAclMacSteer` | static STATUS (TP_FEATURE_STEER) | 删除 Steering ACL |
| 55 | `_ioctlShowAclMacSteer` | static STATUS (TP_FEATURE_STEER) | 显示 Steering ACL |
| 56 | `_ioctlSetAclPolicy` | static STATUS | 设置 ACL 策略 |
| 57 | `_ioctlSetWme` | static STATUS | 设置 WMM |
| 58 | `_ioctlSetShortPreamble` | static STATUS | 设置短前导码 |
| 59 | `_ioctlSendDeAuth` | static STATUS | 发送去认证帧 |
| 60 | `_ioctlSetVapNewStaNotify` | static STATUS | 设置新 STA 通知 |
| 61 | `_ioctlSetMuMimo` | static STATUS | 设置 MU-MIMO |
| 62 | `_ioctlSetSKU` | static STATUS | 设置 SKU |
| 63 | `_ioctlWssCommon` | static STATUS (TP_FEATURE_STEER) | WSS 通用命令 |
| 64 | `_ioctlWssGetStaList` | static STATUS (TP_FEATURE_STEER) | WSS 获取 STA 列表 |
| 65 | `_ioctlGetWlanStatus` | static STATUS | 获取 WLAN 状态 |
| 66 | `_ioctlGetCapInfo` | static STATUS | 获取 Capability 信息 |
| 67 | **`wlan_ioctl`** | STATUS | **主入口** — 命令分发函数 |

**全局变量**：
- `g_tpwdDebug` (UINT32) — 全局调试级别掩码
- `l_dbgLvlMap[]` (static UMACDBGLVLMAP_T) — 调试级别名-值映射表
- `allCountry[]` (extern) — 国家码表

### 6.2 条件编译宏

| 宏 | 作用 |
|----|------|
| `MBSS_SUPPORT` | 多 BSS 支持 |
| `APCLI_SUPPORT` | AP-Client 模式支持 |
| `CONFIG_AP_SUPPORT` | AP 模式支持 |
| `CONFIG_STA_SUPPORT` | STA 模式支持 |
| `WSC_V2_SUPPORT` | WSC V2 支持 |
| `WSC_AP_SUPPORT` | WSC AP 支持 |
| `EXCLUDE_WPS` | 排除 WPS（反向：`#ifndef EXCLUDE_WPS`） |
| `TPWD_DEBUG` | 调试信息输出 |
| `TP_FEATURE_STEER` | TP-Link  Steering 特性 |
| `TLED_BIT` | Turbo LED 控制 |
| `CONFIG_ATE` | ATE 测试模式 |
| `DOT11N_DRAFT3` | 802.11n 草案 3 |
| `MULTI_CLIENT_SUPPORT` | 多客户端支持 |

### 6.3 空函数 / 空实现

文件中无明显空函数，但以下函数有标记为 TODO 的空路径：
- `_ioctlResetDev` 注释 "TODO: no context calls this routine, remove it ?"
- `#ifdef APCLI_SUPPORT` `#endif` 间的空块（~1391-1392）

### 6.4 跨模块引用

- `RTMP_ADAPTER`, `END_OBJ`, `BSS_STRUCT` — Ralink/MTK 驱动核心结构体
- `APStop()`, `APStartUp()`, `APUpdate()` — AP 控制
- `Set_AP_SSID_Proc()`, `Set_HideSSID_Proc()` — 配置处理
- `RT_CfgSetMacAddress()`, `RT_CfgSetCountryNum()` — 配置设置
- `os_wlanStart()` — 启动 WLAN
- `wlan_operate_get_prim_ch()`, `wlan_config_set_*()` — wlanif 框架
- `MacTableLookup()`, `MacTableDeleteEntry()` — MAC 表管理
- `MlmeAllocateMemory()`, `MiniportMMRequest()` — MLME(管理帧)
- `bridgePortAdd()`, `bridgePortRemove()` — 网桥操作（VxWorks 特有）
- `gpioWrite()` — GPIO 控制
- `iwpriv()`, `iwpriv_2G()` — iwpriv 命令转发
- `SetSKUCtrl()`, `SetWdevAuthMode()` — 安全/射频配置
- `ApSiteSurvey_by_wdev()` — 站点扫描
- `RTMP_OS_NETDEV_GET_PRIV()` — net_device 私有数据获取

---

## 七、跨文件关系总结

### 7.1 文件间调用链

```
wlan_ioctl.c  --(WIOCTL_xxx 命令)--> wlanif 框架驱动
                                    |
                                    v
                         mtk_pci_dma.c (PCIe DMA 数据路径)
                         (bus 层: 中断/queue/DMA)
                                    |
                                    v
         mt7993_dbg.c / mt7992_dbg.c / mt7990_dbg.c / mt7915_dbg.c
         (调试工具: debugfs / MIB / PLE / PSE / WTBL / RRO)
```

### 7.2 四个 dbg 文件的共同模式

所有四个 dbg 文件遵循完全相同的架构：
1. **头部**：BSD License + include
2. **MIB 部分**：`chip_*` 辅助函数 + `dump_mib_info`
3. **PSE 部分**：`show_pse_info`
4. **PLE 部分**：queue empty info 表 + `show_ple_info` + TXCMD
5. **AGG 部分**：`dump_agg_info`
6. **WTBL 部分**：`halWtblReadRaw` + DW0~DW13 + E1 变体 + UWTBL + `dump_wtbl_info`
7. **EEPROM 部分**：`mtk_eeprom_debugfs`（完全一致）
8. **RRO 部分**（仅 mt799x，mt7915 无）：`dbg_rro` + `rro_mib` + `addr_elem` + `rro_se_tbl`
9. **注册部分**：`dbgfs_init` / `dbgfs_exit` / `dbgfs_alloc` / `dbgfs_free` + `module_init/exit`

### 7.3 mtk_pci_dma.c 是数据路径核心

- 提供了 `struct mtk_bus_dma_ops pci_dma_ops` — 这是整个 PCIe DMA 驱动的对外接口
- 通过 `pci_chip_*()` 调用向下与 chip 层交互
- 通过 `mtk_bus_rx_*()` 向上与上层驱动交互
- 包含完整的中断处理、RX/TX NAPI poll、queue 管理、DMA 地址映射

### 7.4 wlan_ioctl.c 是 ioctl 命令分发中心

- `wlan_ioctl()` 是唯一出口，接收 `WIOCTL_xxx` 命令并分发给内部 `_ioctl*` 处理函数
- 覆盖范围：SSID/BSSID/信道/功率/安全/WPS/ACL/扫描/调试等
- 许多函数体实际上调用 `iwpriv()` 再转发给下层驱动处理（一种命令转发模式）

---

## 八、备注

- `mt7992_dbg.c` 和 `mt7993_dbg.c` 的 WTBL/RRO 部分**几乎完全一致**，差异仅在 `dbg_rro` 中个别寄存器地址范围不同。
- `mt7990_dbg.c` 的 `dbg_rro` 和 `rro_mib` 实现较 `mt7993`/`mt7992` 简单。
- `mt7915_dbg.c` 缺少 RRO 调试功能（mt7915 芯片无 RRO 硬件模块）。
- `mtk_pci_dma.c` 是所有 dbg 文件的下层依赖（提供 `bus_read/write`）。
- `wlan_ioctl.c` 使用 **Ralink/MTK 旧驱动风格**（RTMP_ADAPTER/BSP/OS abstraction），与 wlan_hwifi 的新架构无直接函数调用关系。
