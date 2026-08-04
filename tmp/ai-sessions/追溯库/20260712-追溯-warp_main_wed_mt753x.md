# 追溯分析报告：warp_main.c + wed.c + an8855.c

**日期**：2026-07-12
**文件**：按顺序逐行读到文件尾，不使用 grep

---

## 文件1：warp_main.c（1781行）

### 文件概述

WARP（WHNAT，WiFi-to-Eth Offload Engine）主驱动模块。负责 probe、entry 管理、回调注册、module_init/exit。

### 全局数据结构

```c
static struct warp_ctrl sys_wc;                        // line 62, 全局 WARP 控制结构
static const u32 warp_support_list[] = { ... };         // line 65-82, 芯片支持列表
```

### 函数总表

#### static 局部函数（25个）

| 行号 | 函数名 | 说明 |
|------|--------|------|
| 88   | `warp_cap_support(u32 chip_id)` | 检查 chip_id 是否在 `warp_support_list` 中 |
| 106  | `warp_ctrl_get(void)` | inline，返回 `&sys_wc` |
| 112  | `warp_bus_get(void)` | inline，返回 `&sys_wc.bus` |
| 121  | `warp_get_ref(void)` | 返回 `warp_ctrl->warp_ref` |
| 131  | `warp_increase_ref(void)` | spin_lock 保护下 `warp_ref++` |
| 144  | `warp_decrease_ref(void)` | spin_lock 保护下 `warp_ref--` |
| 157  | `warp_entry_acquire(u32 slot_id)` | 按 slot_id 遍历 entry 数组，返回匹配的 `&entry->wifi.hw` |
| 180  | `warp_entry_release(struct warp_entry *warp)` | 清空 wifi.hw.priv 和 pdriver |
| 193  | `warp_entry_assign_by_pdev(void *pdev)` | 找第一个 `pdev==NULL && probe!=NULL` 的 entry，赋值 pdev |
| 218  | `warp_entry_get_by_privdata(void *priv_data)` | 按 `wifi.hw.priv` 匹配 entry |
| 237  | `warp_entry_get_by_pdev(void *pdev)` | 按 `entry->pdev` 匹配 entry |
| 258  | `warp_entry_get_by_idx(u8 wed_idx)` | 按 `entry->idx` 匹配 entry |
| 279  | `warp_entry_release_pdev(warp)` | **宏**，设 `((struct warp_entry *)warp)->pdev = NULL` |
| 286  | `warp_set_rrocfg(...)` | `#ifdef WED_RX_HW_RRO_2_0`，通过 WARP MSG 向 WO 发送 `WO_CMD_WED_CFG` |
| 323  | `warp_wo_exit(...)` | `#ifdef WED_RX_HW_RRO_2_0`，遍历 entry 做 WO reset + idle |
| 351  | `warp_set_dma_mask(...)` | 设置 streaming DMA mask 和 coherent DMA mask（32/64bit 自适应） |
| 398  | `warp_probe(struct platform_device *pdev)` | **WARP probe 回调**：分配 entry→init wed/wdma→配置 bus/hw→init WO |
| 490  | `warp_remove(struct platform_device *pdev)` | **WARP remove 回调**：释放 irq→reset bus→exit wed/wdma→释放 entry |
| 558  | `warp_get_swconf_from_dts(...)` | 从 DTS 读取 `dy_txbm_enable`/`dy_rxbm_enable` 等 18 个配置项 |
| 739  | `warp_entry_init(...)` | 初始化 warp entry：idx/pdev/slot_id，设置 txbm/rxbm 默认值 |
| 786  | `warp_entry_exit(...)` | 调用 `warp_client_remove` 如果 `hw.priv != NULL` |
| 796  | `warp_ctrl_init(...)` | 初始化 warp_ctrl：alloc entry 数组，初始化每个 entry |
| 833  | `warp_ctrl_exit(...)` | 遍历 exit 每个 entry，free entry 数组 |
| 852  | `warp_cr_search(...)` | 在 mapping table 中搜索 wifi_cr→warp_cr 映射 |
| 872  | `warp_wpdma_ring_init_hw(...)` | 初始化 WPDMA 环（TX/RX/BM/RRO...），多条件编译分支 |
| 924  | `check_and_update_warp(...)` | inline，通过 priv_data 取 warp，再取 wed/wdma/wifi |
| 1719 | `warp_module_init(void)` | **module_init**：init warp_ctrl→proc→bus→WO idle |
| 1758 | `warp_module_exit(void)` | **module_exit**：WO exit→bus exit→ctrl exit→proc exit |

#### extern 引用的函数（声明在文件顶部）

| 函数 | 来源模块 |
|------|---------|
| `warp_entry_proc_init/exit` | warp_entry_proc 相关 |
| `warp_ctrl_proc_init/exit` | warp_ctrl proc |
| `wed_entry_proc_init/exit` | wed_entry proc |
| `wdma_entry_proc_init/exit` | wdma_entry proc |
| `rxbm_proc_init/exit` | rx_bm proc |
| `wo_proc_exit` | WO proc |
| `wo_exep_proc_exit` | WO exep proc |

#### 全局导出函数（通过 EXPORT_SYMBOL，24个）

| 行号 | 函数名 | EXPORT | 说明 |
|------|--------|--------|------|
| 950  | `warp_get_wed_idx(priv_data)` | ✓ | 获取 WED 索引 |
| 968  | `warp_proxy_read(...)` | ✓ | 代理读 wifi CR（通过 CR 映射 → WED CR → 硬件） |
| 999  | `warp_proxy_write(...)` | ✓ | 代理写 wifi CR |
| 1028 | `warp_get_info(...)` | ✓ | 获取 WARP 信息 |
| 1051 | `warp_set_info(...)` | ✓ | **空实现**，返回 `-EOPNOTSUPP` |
| 1063 | `warp_alloc_client(...)` | ✓ | 分配 wifi client |
| 1086 | `warp_register_client(...)` | ✓ | 注册 client，创建 platform_driver |
| 1129 | `warp_client_remove(...)` | ✓ | 移除 client，unregister platform_driver |
| 1150 | `warp_ring_init(priv_data)` | ✓ | 初始化 WED/WDMA 环和 BM |
| 1239 | `warp_ring_exit(priv_data)` | ✓ | 退出环，reset HW |
| 1290 | `warp_wlan_tx(...)` | ✓ | WLAN TX 路径 |
| 1317 | `warp_wlan_rx(...)` | ✓ | WLAN RX 路径 |
| 1338 | `warp_isr_handler(...)` | ✓ | 中断处理：eint → stat → work |
| 1365 | `warp_dma_handler(...)` | ✓ | DMA 控制 |
| 1382 | `warp_dma_handler_after_fwdl(...)` | ✓ | FWDL 后 DMA 控制 |
| 1401 | `warp_reset_handler(...)` | ✓ | SER 恢复处理 |
| 1462 | `warp_suspend_handler(...)` | ✓ | 挂起（WO gating）|
| 1484 | `warp_resume_handler(...)` | ✓ | 恢复（WO exit gating）|
| 1505 | `warp_512_support_handler(...)` | ✓ | 512B 支持控制 |
| 1526 | `warp_set_pcie_after_swap_irq(...)` | ✓ | PCIe MSI 设置 |
| 1545 | `warp_hb_chk_handler(...)` | ✓ | 心跳检查 |
| 1568 | `warp_page_hash_get(...)` | ✓ | 页哈希查询（仅 `WED_RX_HW_RRO_3_0_DBG`）|
| 1593 | `warp_rro_write_dma_idx(...)` | ✓ | RRO DMA 索引写（仅 `WED_RX_HW_RRO_3_0_DBG`）|
| 1619 | `warp_set_pao_sta_info(...)` | ✓ | PAO STA 信息设置（仅 `WED_PAO_SUPPORT`）|
| 1650 | `warp_set_pn_check(...)` | ✓ | PN 检查启停（仅 `WED_RX_HW_RRO_3_0`）|
| 1672 | `warp_set_particular_to_host(...)` | ✓ | 设置特定帧到 host（仅 `WED_RX_HW_RRO_3_0`）|
| 1694 | `warp_msg_send_cmd_handler(...)` | ✓ | WARP 消息命令发送（仅 `WED_RX_HW_RRO_2_0`）|
| 1704 | `warp_mcu_wo_support(void)` | ✓ | MCU WO 支持检测 |

### 条件编译宏清单

| 宏名 | 覆盖范围 | 用途 |
|------|---------|------|
| `WED_RX_HW_RRO_2_0` | 多处（~15处） | WO MCU 协同、RRO 2.0、warp_set_rrocfg、warp_wo_exit、suspend/resume |
| `WED_RX_D_SUPPORT` | ~20处 | RX 数据路径：rxbm_proc_init/exit、warp_wlan_rx、wk 遍历 |
| `WED_INTER_AGENT_SUPPORT` | ~10处 | probe/remove 中 PCIe MSI、IRQ、wifi chip 交互全路径 |
| `WED_DYNAMIC_TXBM_SUPPORT` | 3处 | war_entry_init、warp_ring_init 中的动态 TX BM |
| `WED_DYNAMIC_RXBM_SUPPORT` | 3处 | warp_entry_init、warp_ring_init/exit 中的动态 RX BM |
| `WED_HW_TX_SUPPORT` | 3处 | 硬件 TX 路径：wpdm_ring_init_hw、warp_ring_init/exit |
| `WED_HW_RX_SUPPORT` | 2处 | warp_entry_init、warp_wlan_rx |
| `WED_TX_SUPPORT` | 1处 | warp_wpdma_ring_init_hw |
| `WED_RX_SUPPORT` | 1处 | warp_wpdma_ring_init_hw |
| `WED_RX_HW_RRO_3_0` | 2处 | warp_wpdma_ring_init_hw 中的 RRO 3.0 环 init |
| `WED_RX_HW_RRO_3_1` | 2处 | warp_wpdma_ring_init_hw 中的 RRO 3.1 环 init |
| `WED_RX_HW_RRO_3_0_DBG` | 2处 | warp_page_hash_get、warp_rro_write_dma_idx |
| `WED_HIF_TXD_SUPPORT` | 2处 | warp_ring_init/exit 中的 HIF TXD |
| `WED_PAO_SUPPORT` | 2处 | warp_ring_init/exit |
| `WED_BMU_SUPPORT` | 2处 | 条件排除：wed_txbm_init/exit、wed_rx_bm_init/exit |
| `WED_MEM_LEAK_DBG` | 2处 | module_init/exit 中的 MemInfoList |
| `CONFIG_MULDF_HELPER` | 1处 | module_init 中的 muldf_init |
| `WED_HW_TX_SUPPORT` + `WED_BMU_SUPPORT` | 嵌套 | warp_ring_init 中的条件初始化 |

### 空函数

- `warp_set_info()` (line 1051)：直接 `return -EOPNOTSUPP;`
- `warp_rro_write_dma_idx()` 在非 `WED_RX_HW_RRO_3_0_DBG` 时：`return 0;`

### 跨模块引用总结

warp_main.c 调用以下外部模块的函数（不包括 `warp_*.h` 同目录下的头文件内联函数）：

1. **warp_*.c 同目录模块**：wed_init/exit、wdma_init/exit、woif_init/exit、warp_msg_*、warp_wo*、rxbm_proc*、wed_entry_proc*、wdma_entry_proc*、warp_entry_proc*、warp_ctrl_proc*
2. **wifi 驱动层**（wifi_entry->ops）：set_attach、token_rx_dmad_init、fbuf_init/v1_init、wifi_tx_tuple_add、wifi_rx_tuple_add、wifi_chip_set_irq、wifi_chip_probe、wifi_chip_remove
3. **Linux 内核**：platform_driver_register/unregister、dma_set_mask/coherent_mask、of_property_*、spin_lock*

---

## 文件2：wed.c（1847行）

### 文件概述

WED（WiFi Offload Engine）引擎核心。管理 TX/RX ring、RRO ring、动态 BM（Buffer Management）、SER 恢复。

### 函数总表

#### static 局部函数（28个）

| 行号 | 函数名 | 条件宏 | 说明 |
|------|--------|--------|------|
| 33   | `dump_tx_ring(...)` | - | 打印 `warp_ring` 的 hw_desc_base/cidx/didx/cnt |
| 46   | `dump_buf_res(...)` | - | 打印 `wed_buf_res` 的 token/pkt/des/dma/fd 信息 |
| 63   | `dump_tx_ring_ctrl_basic(...)` | - | 打印 txd_len/ring_num/desc |
| 75   | `dump_tx_ring_ctrl(...)` | - | 遍历打印每个 ring |
| 91   | `dump_tx_ctrl(...)` | - | 打印 buf_res + ring_ctrl |
| 106  | `dump_res_ctrl(...)` | - | 打印 tx_ctrl |
| 118  | `tx_dma_cb_exit(...)` | - | memset dma_cb 为 0 |
| 127  | `tx_dma_cb_init(...)` | - | 初始化 TX DMA CB：alloc_size/va/pa + 设 WED_CTL_DMA_DONE |
| 150  | `tx_ring_exit(...)` | - | 遍历 exit 每个 cell + free dma_buf |
| 167  | `tx_ring_init(...)` | - | alloc dma_buf → get_hw → init 每个 cell |
| 202  | `tx_ring_reset(...)` | - | exit→init 每个 cell（保留 desc）|
| 228  | `wed_tx_ring_exit(...)` | - | TX ring 整体退出 |
| 250  | `wed_tx_ring_init(...)` | - | TX ring 整体初始化 |
| 316  | `rx_ring_hw_desc_base_spare_exit(...)` | `WED_RX_D_SUPPORT` | free spare RX ring 的 dma coherent 内存 |
| 336  | `rx_ring_hw_desc_base_spare_init(...)` | `WED_RX_D_SUPPORT` | alloc spare RX ring 的 dma coherent 内存 + init 地址 |
| 412  | `rx_dma_cb_exit(...)` | `WED_RX_HW_RRO_2_0` | pkt=NULL + memset |
| 423  | `rx_dma_cb_init(...)` | `WED_RX_HW_RRO_2_0` | init RX DMA CB + 设 TO_HOST |
| 443  | `rx_ring_exit(...)` | `WED_RX_HW_RRO_2_0` | RX ring 退出 |
| 462  | `rx_ring_init(...)` | `WED_RX_HW_RRO_2_0` | RX ring 初始化，支持 spare ring |
| 532  | `rx_ring_reset(...)` | `WED_RX_HW_RRO_2_0` | RX ring reset |
| 554  | `wed_rx_ring_exit(...)` | `WED_RX_HW_RRO_2_0` | RX ring 整体退出 |
| 570  | `wed_rx_ring_init(...)` | `WED_RX_HW_RRO_2_0` | RX ring 整体初始化 |
| 637  | `wed_rro_exit(...)` | `WED_RX_HW_RRO_2_0` | 释放 RRO que dma_buf |
| 649  | `wed_rx_rro_data_ring_exit(...)` | `WED_RX_HW_RRO_3_0/3_1` | RRO 数据 ring 退出 |
| 766  | `wed_rx_rro_page_ring_exit(...)` | `WED_RX_HW_RRO_3_0` | RRO 页 ring 退出 |
| 879  | `wed_rx_rro_ind_cmd_ring_exit(...)` | `WED_RX_HW_RRO_3_0` | RRO ind cmd ring 退出 |
| 936  | `wed_rx_rro_3_1_ring_exit(...)` | `WED_RX_HW_RRO_3_1` | RRO 3.1 ring 退出 |
| 1086 | `wed_ring_init(...)` | - | WED ring 初始化主入口 |
| 1130 | `wed_ring_exit(...)` | - | WED ring 退出主入口 |
| 1376 | `dump_tx_ring_raw(...)` | - | dump TX ring 原始内容 |
| 1400 | `dump_wed_ser_dbg_cnt(...)` | - | dump SER 调试计数 |
| 1432 | `wed_proc_handle(...)` | - | **核心 proc handler**，~200行 switch-case |

#### 全局函数（17个）

| 行号 | 函数名 | EXPORT | 条件宏 | 说明 |
|------|--------|--------|--------|------|
| 300  | `wed_tx_ring_reset(entry)` | - | - | 遍历 TX ring reset |
| 364  | `wed_acquire_rx_token(...)` | - | `WED_RX_D_SUPPORT` | 通过 wifi ops 获取 RX token |
| 402  | `wed_release_rx_token(...)` | - | `WED_RX_D_SUPPORT` | **空实现**：`int ret=-1; return ret;` |
| 622  | `wed_rx_ring_reset(...)` | - | `WED_RX_HW_RRO_2_0` | RX ring reset |
| 671  | `wed_rx_rro_data_ring_init(...)` | - | `WED_RX_HW_RRO_3_0/3_1` | RRO 数据 ring init |
| 788  | `wed_rx_rro_page_ring_init(...)` | - | `WED_RX_HW_RRO_3_0` | RRO 页 ring init |
| 887  | `wed_rx_rro_ind_cmd_ring_init(...)` | - | `WED_RX_HW_RRO_3_0` | RRO ind cmd ring init |
| 945  | `wed_rx_rro_3_1_ring_init(...)` | - | `WED_RX_HW_RRO_3_1` | RRO 3.1 ring init |
| 1002 | `hif_txd_init(...)` | - | `WED_HIF_TXD_SUPPORT` | HIF TXD 初始化（alloc pages + dma_map）|
| 1060 | `hif_txd_exit(...)` | - | `WED_HIF_TXD_SUPPORT` | HIF TXD 退出（dma_unmap + free_pages）|
| 1169 | `wed_fdesc_init(...)` | - | - | 初始化 TX descriptor（txdma dw0-dw3）|
| 1241 | `wed_init(...)` | - | - | **WED 入口**：ioremap→warp_conf_hwcap→wed_ring_init→warp_wed_rro_init→wed_ser_init |
| 1297 | `wed_exit(...)` | - | - | **WED 退出**：wed_ser_exit→ring_exit→rro_exit→iounmap |
| 1324 | `wed_get_entry_num(void)` | - | - | 从 DTS 读 `wed_num` |
| 1343 | `wed_get_slot_map(idx)` | - | - | 从 DTS 读 `pci_slot_map` 或返回默认值 |
| 1365 | `dump_wed_basic(...)` | - | - | 打印 wed base_addr/irq/res_ctrl |
| 1731 | `wed_procinfo_dump(...)` | - | - | proc 信息 dump（~115行，RXBM 详情）|

### 条件编译宏清单

| 宏名 | 出现位置 | 用途 |
|------|---------|------|
| `WED_RX_D_SUPPORT` | ~15处 | RX 数据路径总开关 |
| `WED_RX_HW_RRO_2_0` | ~10处 | RRO 2.0：RX ring、dma_cb init/exit、rro_exit |
| `WED_RX_HW_RRO_3_0` | ~8处 | RRO 3.0：data/page/ind_cmd ring init/exit |
| `WED_RX_HW_RRO_3_1` | ~4处 | RRO 3.1 ring init/exit |
| `WED_HIF_TXD_SUPPORT` | 2处 | HIF TXD init/exit |
| `WED_DYNAMIC_TXBM_SUPPORT` | 多处 | 动态 TX BM（wed_proc_handle 中多 case）|
| `WED_DYNAMIC_RXBM_SUPPORT` | 多处 | 动态 RX BM |
| `WED_HW_TX_SUPPORT` | 2处 | wed_proc_handle TX 相关 |
| `WED_HW_RX_SUPPORT` | 1处 | wed_proc_handle RX 相关 |
| `WED_PAO_SUPPORT` | 2处 | PAO WCID stat get/set |
| `WED_MEM_LEAK_DBG` | ~5处 | 内存泄漏调试（hif_txd_init/exit）|
| `WED_BMU_SUPPORT` | 条件排除 | TX BM 关闭 |
| `CONFIG_WARP_HW_DDR_PROF` | ~3处 | DDR prof (TX/RX/OFF) |
| `CONFIG_WARP_64BIT_SUPPORT` | 1处 | wed_fdesc_init 中 64bit 地址处理 |
| `WED_RX_HW_RRO_3_0_DBG` | 1处 | wed_proc_handle RRO SE get PN |

### 空函数/空实现

- **`wed_release_rx_token()`** (line 402-408, `WED_RX_D_SUPPORT`)：
  ```c
  int wed_release_rx_token(struct wed_entry *wed, u32 token_id) {
      int ret = -1;
      return ret;
  }
  ```
  函数体等效于 `return -1;`。注释（line 391-400）说明：v8.1 曾改为 `return 0`，v9.2 回退为上游原始代码。Token 释放由 WED_RX_BM 硬件自动管理，该函数可能是预留 stub。

### 跨模块引用

- `warp_ser.c`：`wed_ser_init()`、`wed_ser_exit()`（extern 声明在 line 27-28）
- `warp.h/warp_*.h`：所有 `warp_*()` 函数调用
- `wifi_entry->ops`：`fbuf_init()`、`fbuf_v1_init()`、`token_rx_dmad_init()`
- 其他 warp 模块：`warp_dma_buf_alloc/free`、`warp_os_alloc_mem/free_mem`、`warp_dump_dmabuf`

---

## 文件3：an8855.c（2311行）

### 文件概述

Airoha AN8855 DSA Switch 驱动。支持 5 端口 + 1 CPU 口的千兆交换机，具备 VLAN、FDB、MIB、mirror、phylink PCS 等功能。

### DSA 目录文件统计

```
target/linux/mediatek/files-6.6/drivers/net/dsa/*.c
2311  an8855.c
 320  an8855_nl.c
2631  总计
```

已选取最大的 `an8855.c`（2311 行）进行追溯。`an8855_nl.c`（320 行）为 netlink 接口辅助文件。

### 函数总表

#### 数据结构

```c
static const struct an8855_mib_desc an8855_mib[] = {  // 20 个 MIB 计数器描述
    TX_DROP, TX_CRC_ERR, TX_COLLISION, TX_OVERSIZE_DROP, TX_BAD_PKT_BYTES,
    RX_DROP, RX_FILTERING, RX_CRC_ERR, RX_CTRL_DROP, RX_INGRESS_DROP,
    RX_ARL_DROP, FLOW_CONTROL_DROP, WRED_DROP, MIRROR_DROP,
    RX_BAD_PKT_BYTES, RXS_FLOW_SAMPLING_PKT_DROP, RXS_FLOW_TOTAL_PKT_DROP,
    PORT_CONTROL_DROP
};
```

#### 内部辅助函数（7个）

| 行号 | 函数名 | 属性 | 说明 |
|------|--------|------|------|
| 44   | `an8855_mib_init(priv)` | static | 写 CCR 启用并激活 MIB |
| 58   | `an8855_fdb_write(priv, vid, port_mask, mac, add)` | static `__must_hold` | 写 FDB 表项到 ATA1/ATWD/ATWD2 |
| 85   | `an8855_fdb_read(priv, fdb)` | static | 从 ATRD0-3 读 FDB 表项 |
| 108  | `an8855_fdb_cmd(priv, cmd, rsp)` | static `__must_hold` | 写 ATC 命令并 poll BUSY |
| 465  | `an8855_vlan_cmd(priv, cmd, vid)` | static `__must_hold` | 写 VTCR 命令并 poll BUSY |
| 481  | `an8855_vlan_add(priv, port, vid, untagged)` | static `__must_hold` | VLAN 添加：read→modify→write |
| 534  | `an8855_vlan_del(priv, port, vid)` | static `__must_hold` | VLAN 删除：read→modify→write |

#### 端口状态/STP 函数

| 行号 | 函数名 | 说明 |
|------|--------|------|
| 131  | `an8855_port_stp_state_set(ds, port, state)` | 设置 STP 状态 + SA_DIS |
| 169  | `an8855_port_fast_age(ds, port)` | 快速老化端口动态 FDB 条目 |
| 190  | `an8855_update_port_member(ds, port, bridge, join)` | 更新端口成员矩阵 |
| 234  | `an8855_port_pre_bridge_flags(ds, port, flags, extack)` | 检查 bridge flag 合法性 |
| 245  | `an8855_port_bridge_flags(ds, port, flags, extack)` | 设置 bridge flag（LEARNING/FLOOD/MCAST/BCAST/ISOLATED）|
| 302  | `an8855_set_ageing_time(ds, msecs)` | 设置老化时间 |
| 320  | `an8855_port_bridge_join(ds, port, bridge, ...)` | 端口加入 bridge，fallback VLAN 模式 |
| 339  | `an8855_port_bridge_leave(ds, port, bridge)` | 端口离开 bridge，回退 matrix 模式 |

#### FDB 操作函数

| 行号 | 函数名 | 说明 |
|------|--------|------|
| 356  | `an8855_port_fdb_add(ds, port, addr, vid, db)` | 添加 FDB 条目 |
| 376  | `an8855_port_fdb_del(ds, port, addr, vid, db)` | 删除 FDB 条目 |
| 396  | `an8855_port_fdb_dump(ds, port, cb, data)` | 遍历 dump FDB（支持多 bank）|

#### VLAN 操作函数

| 行号 | 函数名 | 说明 |
|------|--------|------|
| 576  | `an8855_port_set_vlan_mode(...)` | 设置端口 VLAN 模式/eg tag/attr/acc_frm |
| 597  | `an8855_port_set_pid(priv, port, pid)` | 设置端口 PVID |
| 613  | `an8855_port_vlan_filtering(ds, port, vlan_filtering, extack)` | VLAN filtering 切换 |
| 711  | `an8855_port_vlan_add(ds, port, vlan, extack)` | 端口 VLAN 添加（含 PVID 处理）|
| 764  | `an8855_port_vlan_del(ds, port, vlan)` | 端口 VLAN 删除（含 PVID 恢复）|

#### MDB 操作函数

| 行号 | 函数名 | 说明 |
|------|--------|------|
| 803  | `an8855_port_mdb_add(ds, port, mdb, db)` | 添加 MDB 条目 |
| 840  | `an8855_port_mdb_del(ds, port, mdb, db)` | 删除 MDB 条目 |

#### MTU / 统计函数

| 行号 | 函数名 | 说明 |
|------|--------|------|
| 877  | `an8855_port_change_mtu(ds, port, new_mtu)` | 设置 MTU（仅 CPU 端口生效）|
| 929  | `an8855_port_max_mtu(ds, port)` | 返回 `AN8855_MAX_MTU` |
| 935  | `an8855_get_strings(ds, port, stringset, data)` | ethtool 字符串表 |
| 948  | `an8855_read_port_stats(priv, port, offset, size, data)` | 读单个 MIB 计数器 |
| 963  | `an8855_get_ethtool_stats(ds, port, data)` | 遍历 MIB 表读取统计 |
| 978  | `an8855_get_sset_count(ds, port, sset)` | 返回 MIB 计数 |
| 987  | `an8855_get_eth_mac_stats(ds, port, mac_stats)` | 读取 MAC 层统计（~30 个字段）|
| 1054 | `an8855_get_rmon_stats(ds, port, rmon_stats, ranges)` | 读取 RMON 统计（7 段直方图）|
| 1102 | `an8855_get_eth_ctrl_stats(ds, port, ctrl_stats)` | 读取 PAUSE 帧统计 |

#### Mirror 函数

| 行号 | 函数名 | 说明 |
|------|--------|------|
| 1114 | `an8855_port_mirror_add(ds, port, mirror, ingress, extack)` | 添加端口镜像 |
| 1158 | `an8855_port_mirror_del(ds, port, mirror)` | 删除端口镜像 |

#### 端口使能 / Phylink 函数

| 行号 | 函数名 | 说明 |
|------|--------|------|
| 1176 | `an8855_port_set_status(priv, port, enable)` | 设置端口 TX/RX 使能 |
| 1187 | `an8855_port_enable(ds, port, phy)` | DSA 端口使能 |
| 1192 | `an8855_port_disable(ds, port)` | DSA 端口禁用 |
| 1198 | `en8855_get_phy_flags(ds, port)` | 返回 PHY flags（含校准标志）|
| 1212 | `an8855_get_tag_protocol(ds, port, mp)` | 返回 `DSA_TAG_PROTO_MTK` |
| 1220 | `an8855_trap_special_frames(priv)` | 配置特殊帧（BPDU/PAE/:01-:03/:0E）陷阱到 CPU |
| 1295 | `an8855_setup_pvid_vlan(priv)` | 设置默认 PVID VLAN |
| 1315 | `an8855_setup(ds)` | **DSA setup 主入口**：MIB init→端口配置→CPU 端口→trap→FDB flush |
| 1475 | `an8855_phylink_mac_select_pcs(config, interface)` | 选择 PCS（SGMII/2500BASEX）|
| 1490 | `an8855_phylink_mac_config(config, mode, state)` | MAC 配置（仅 port 5）|
| 1513 | `an8855_phylink_get_caps(ds, port, config)` | 返回端口能力 |
| 1540 | `an8855_phylink_mac_link_down(config, mode, interface)` | MAC link down |
| 1559 | `an8855_phylink_mac_link_up(...)` | MAC link up（含 speed/duplex/pause）|

#### PCS 函数

| 行号 | 函数名 | 说明 |
|------|--------|------|
| 1616 | `an8855_pcs_inband_caps(pcs, interface)` | PCS inband 能力 |
| 1627 | `an8855_pcs_get_state(pcs, state)` | PCS 获取 link 状态 |
| 1672 | `an8855_pcs_config(pcs, neg_mode, interface, ...)` | **PCS 配置**（~480 行）→ TX FIR/RX CDR/PLL/TDC/RX Init... 全链路初始化 |
| 2150 | `an8855_pcs_an_restart(pcs)` | **空函数**，仅 `return;` |

#### 操作结构体

```c
static const struct phylink_pcs_ops an8855_pcs_ops = {  // line 2155
    .pcs_inband_caps, .pcs_get_state, .pcs_config, .pcs_an_restart
};

static const struct phylink_mac_ops an8855_phylink_mac_ops = {  // line 2162
    .mac_select_pcs, .mac_config, .mac_link_down, .mac_link_up
};

static const struct dsa_switch_ops an8855_switch_ops = {  // line 2169
    .get_tag_protocol = an8855_get_tag_protocol,
    .setup = an8855_setup,
    .get_phy_flags = en8855_get_phy_flags,
    .phylink_get_caps = an8855_phylink_get_caps,
    .get_strings / .get_ethtool_stats / .get_sset_count,
    .get_eth_mac_stats / .get_eth_ctrl_stats / .get_rmon_stats,
    .port_enable / .port_disable,
    .set_ageing_time,
    .port_bridge_join / .port_bridge_leave,
    .port_fast_age / .port_stp_state_set,
    .port_pre_bridge_flags / .port_bridge_flags,
    .port_vlan_filtering / .port_vlan_add / .port_vlan_del,
    .port_fdb_add / .port_fdb_del / .port_fdb_dump,
    .port_mdb_add / .port_mdb_del,
    .port_change_mtu / .port_max_mtu,
    .port_mirror_add / .port_mirror_del,
};
// 共 26 个 ops
```

#### Probe / Remove / Match

| 行号 | 函数名 | 说明 |
|------|--------|------|
| 2203 | `an8855_read_switch_id(priv)` | 读 CREV 验证 switch ID |
| 2222 | `an8855_switch_probe(pdev)` | **Probe**：alloc priv→reset GPIO→读 ID→alloc ds→register switch |
| 2281 | `an8855_switch_remove(pdev)` | **Remove**：dsa_unregister_switch |
| 2292 | `an8855_switch_of_match[]` | compatible = "airoha,an8855-switch" |
| 2298 | `an8855_switch_driver` | platform_driver |
| 2306 | `module_platform_driver(an8855_switch_driver)` | 模块注册 |

### 条件编译

`#ifdef` 在该文件中未使用。该 DSA 驱动为纯上游主线质量代码，无 MTK 有源码 中的条件编译分层。所有功能基于运行时的 phylink interface 检测和 DTS 属性（如 `airoha,ext-surge`）。

### 空函数

- **`an8855_pcs_an_restart(pcs)`** (line 2150)：`return;`

### 跨模块引用

- **内核/DSA 框架**：`dsa_switch`、`dsa_port`、`dsa_register/unregister_switch`、`phylink_*`
- **regmap API**：所有硬件寄存器访问通过 `dev_get_regmap()` 获取的 regmap 句柄
- **GPIO**：`devm_gpiod_get_optional()` 用于 reset
- **设备树**：`of_property_read_bool()` 读取 `airoha,ext-surge`
- **MTK DSA tag**：返回 `DSA_TAG_PROTO_MTK`

---

## 交叉引用总结

### warp_main.c ↔ wed.c 的调用关系

```
warp_main.c (probe/remove/ring_init/exit) 
    → wed_init() / wed_exit()              [wed.c:1241/1297]
    → wed_txbm_init/exit()                 [warp BM]
    → wed_rx_bm_init/exit()                [warp BM]
    → wed_rx_page_bm_init/exit()           [warp BM]
    
wed.c (内部函数)
    → warp_tx_ring_get_hw()                [warp_hw.c]
    → warp_dma_buf_alloc/free()            [warp 通用]
    → warp_os_alloc_mem/free_mem()          [warp 通用]
    → warp_conf_hwcap()                     [warp_hw.c]
    → warp_msg_send_cmd()                   [WED_RX_HW_RRO_2_0]
```

### warp_main.c 的 module_init/exit 流程

```
module_init (warp_module_init)
  → warp_ctrl_proc_init
  → warp_ctrl_init → warp_entry_init (per entry)
  → bus_config_init
  → [WED_RX_D/WED_RX_HW_RRO_2_0] warp_wo_set_apsrc_idle

module_exit (warp_module_exit)
  → [WED_RX_HW_RRO_2_0] warp_wo_exit
  → bus_config_exit
  → warp_ctrl_exit → warp_entry_exit (per entry)
  → warp_ctrl_proc_exit
```

### warp_main.c probe/remove 流程

```
warp_register_client() → platform_driver_register()
  → warp_probe()
    1. warp_entry_assign_by_pdev()
    2. warp_set_dma_mask()
    3. warp_mtable_build_hw()
    4. wed_init() + wed_entry_proc_init()
    5. [WED_RX_D] rxbm_proc_init()
    6. wdma_init() + wdma_entry_proc_init()
    7. [WED_INTER_AGENT] wifi_chip_probe/warp_bus_set_hw/warp_wifi_set_hw
    8. [WED_RX_HW_RRO_2_0] woif_init()
    9. set_attach(true)

warp_remove()
  → 反向执行上述流程
```

### wed.c wed_init/exit 流程

```
wed_init()
  1. platform_get_resource() + platform_get_irq()
  2. devm_ioremap()
  3. warp_conf_hwcap()
  4. wed_ring_init() → wed_tx_ring_init() + [RRO 变体] wed_rx_*_ring_init()
  5. [WED_RX_D/WED_RX_HW_RRO_2_0] warp_wed_rro_init()
  6. [WED_DYNAMIC_TXBM] regist_dl_dybm_task()
  7. wed_ser_init()

wed_exit()
  1. wed_ser_exit()
  2. wed_ring_exit()
  3. [WED_RX_D/WED_RX_HW_RRO_2_0] wed_rro_exit()
  4. [WED_DYNAMIC_TXBM] unregist_dl_dybm_task()
  5. devm_iounmap()
  6. memset(wed, 0)
```

### an8855.c 与 WARP/WED 的关系

an8855.c 是 **Airoha AN8855 DSA switch** 驱动，与 MTK WARP/WED 模块在软件层面**无直接函数调用关系**。两者的交互发生在硬件数据路径上：

1. WED 处理 WiFi TX/RX 路径中的数据包
2. AN8855 交换机在 LAN 侧提供端口交换能力
3. 两者通过 DSA tag（`DSA_TAG_PROTO_MTK`）在内核网络栈中协作

---

## 附注

- `wed_release_rx_token()` 为空实现（`return -1`），已在上游原始代码中确认，非本仓库特有 BUG。
- `an8855_pcs_an_restart()` 为空函数，上游主线 DSA 驱动常见模式（PCS AN restart 由硬件自动完成，无需软件触发）。
- AN8855 驱动在 phylink PCS 层有约 480 行的 `pcs_config`，是物理层初始化核心（TX FIR / RX CDR / PLL 全链路）。
