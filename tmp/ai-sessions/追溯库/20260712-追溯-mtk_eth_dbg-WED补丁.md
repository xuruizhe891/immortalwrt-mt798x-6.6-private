# mtk_eth_dbg.c 全面分析 + WED/PPE 补丁集追溯

- **日期**: 2026-07-12
- **HEAD**: `ab83f212891e5c58f1907c8b45cd449fa30bc9cc` (branch: `tmp/v9.2-work`)
- **目标文件1**: `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_eth_dbg.c` (2509行)
- **目标文件2**: `target/linux/mediatek/patches-6.6/` 下 `999-30xx` 和 `999-3050~3067` 补丁集

---

## 第一部分：mtk_eth_dbg.c 全面分析

### 1.1 文件概览

| 属性 | 值 |
|------|-----|
| 路径 | `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_eth_dbg.c` |
| 总行数 | 2509 |
| 许可 | GPL v2 |
| 版权方 | MediaTek Inc., John Crispin, Felix Fietkau, Michael Lee (OpenWrt) |
| 核心作用 | MTK Ethernet 调试接口——提供 debugfs、procfs、私有 IOCTL 等多种调试途径 |
| 条件编译宏 | **无** `#ifdef CONFIG_*` 或 `#ifdef` 显式条件编译；全部使用运行时 `mtk_is_netsys_v1/v2/v3_or_greater()` 和 `MTK_HAS_CAPS()` 动态判断 |

### 1.2 全局变量表

| 变量名 | 类型 | 作用 |
|--------|------|------|
| `mt753x_presence` | `enum mt753x_presence` | MT753x 交换机存在性（ABSENT/PRESENT/UNKNOWN） |
| `hw_lro_agg_num_cnt[4][33]` | `u32` | HW LRO 聚合数量统计 |
| `hw_lro_agg_size_cnt[4][16]` | `u32` | HW LRO 聚合大小统计 |
| `hw_lro_tot_agg_cnt[4]` | `u32` | HW LRO 总聚合计数 |
| `hw_lro_tot_flush_cnt[4]` | `u32` | HW LRO 总刷新计数 |
| `hw_lro_agg_flush_cnt[4]` | `u32` | HW LRO 聚合超时刷新 |
| `hw_lro_age_flush_cnt[4]` | `u32` | HW LRO 老化刷新 |
| `hw_lro_seq_flush_cnt[4]` | `u32` | HW LRO 乱序刷新 |
| `hw_lro_timestamp_flush_cnt[4]` | `u32` | HW LRO 时间戳刷新 |
| `hw_lro_norule_flush_cnt[4]` | `u32` | HW LRO 无规则刷新 |
| `mtk_hwlro_stats_ebl` | `u32` | HW LRO 统计使能标志 |
| `dbg_show_level` | `u32` | 调试显示级别 |
| `g_eth` | `struct mtk_eth *` | 全局 mtk_eth 实例指针 |
| `eth_debug` | `struct mtk_eth_debug` | debugfs 根目录、IO 映射基址、直接访问标志 |
| `proc_hw_lro_stats` | `struct proc_dir_entry *` | LRO 统计 proc 条目 |
| `proc_hw_lro_auto_tlb` | `struct proc_dir_entry *` | LRO 自学习表 proc 条目 |
| `proc_tx_ring` | `struct proc_dir_entry *` | TX ring dump proc |
| `proc_hwtx_ring` | `struct proc_dir_entry *` | HW TX ring dump proc |
| `proc_rx_ring` | `struct proc_dir_entry *` | RX ring dump proc |
| `proc_esw_cnt` | `struct proc_dir_entry *` | 交换机计数 proc |
| `proc_mac_cnt` | `struct proc_dir_entry *` | MAC 计数 proc (netsys_v3+) |
| `proc_xfi_cnt` | `struct proc_dir_entry *` | XFI 计数 proc (netsys_v3+) |
| `proc_dbg_regs` | `struct proc_dir_entry *` | 调试寄存器 proc |
| `proc_reset_event` | `struct proc_dir_entry *` | 复位事件 proc |
| `proc_reg_dir` | `struct proc_dir_entry *` | proc 目录 "mtketh" |

### 1.3 函数总表（按功能域分组）

#### 1.3.1 QDMA Shaper 和调度器调试 (debugfs, netsys_v2+)

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `qdma_pppq_show()` | 66 | static | 显示 64 个 QDMA TX 队列的速率和引用计数 |
| `qdma_pppq_open()` | 81 | static | seq_file open |
| `qdma_pppq_write()` | 86 | static | 设置 PPPQ 门限阈值 |
| `qdma_sched_show()` | 118 | static | 显示指定调度器的队列分配（WRR/SP） |
| `qdma_sched_write()` | 177 | static | 配置指定调度器的速率和模式 |
| `qdma_queue_show()` | 246 | static | 显示单队列的调度器、保留值、包计数、丢包、速率 |
| `qdma_queue_write()` | 338 | static | 配置单队列的调度器、速率、权重、保留值 |

#### 1.3.2 MT753x 交换机访问层

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `mt798x_iomap()` | 436 | 非static | IO 映射 MT7988 交换机寄存器 |
| `mt798x_iounmap()` | 456 | 非static | 取消 IO 映射 |
| `mt7530_mdio_w32()` | 465 | 非static | 通过 MDIO C22 或直接 IO 写 32bit 寄存器 |
| `mt7530_mdio_r32()` | 480 | 非static | 通过 MDIO C22 或直接 IO 读 32bit 寄存器 |
| `mt753x_sw_detect()` | 501 | static | 检测 MT753x 存在性（DT 或 MDIO ID） |
| `mt7530_exist()` | 522 | static | 缓存式存在性查询 |
| `mtk_switch_w32()` | 530 | EXPORT_SYMBOL | 通过 ETH 寄存器偏移 0x10000 写 switch |
| `mtk_switch_r32()` | 536 | EXPORT_SYMBOL | 通过 ETH 寄存器偏移 0x10000 读 switch |

#### 1.3.3 Debugfs 接口 (`/sys/kernel/debug/mtketh/`)

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `mtketh_debug_show()` | 542 | static | PHY 寄存器读（内含 FIXME——MDIO 轮询被注释） |
| `mtketh_debug_open()` | 567 | static | seq_file open |
| `mtketh_mt7530sw_debug_show()` | 580 | static | 全量 dump MT7530 交换机寄存器（按 range 块） |
| `mtketh_debug_mt7530sw_open()` | 661 | static | seq_file open |
| `mtketh_mt7530sw_debugfs_write()` | 674 | static | 写 MT7530 交换机寄存器（hex phy reg val） |
| `mtketh_debugfs_write()` | 726 | static | 写 PHY C22 寄存器（hex phy reg val） |
| `mtketh_debugfs_reset()` | 776 | static | FE 复位控制：0=关闭强制复位，1=触发复位，2=开启强制复位 |
| `tx_full_cnt_read()` | 817 | static | 读取 TX ring 满次数并清零 |
| `tx_full_cnt_open()` | 828 | static | seq_file open |
| `mtketh_debugfs_exit()` | 862 | 非static | 销毁 debugfs |
| `mtketh_debugfs_init()` | 867 | 非static | 创建 debugfs 条目 |

**debugfs_init 创建的条目:**

| 文件名 | 权限 | 功能 |
|--------|------|------|
| `phy_regs` | 0444 | PHY 寄存器读取 |
| `phy_reg_w` | 0200 | PHY 寄存器写入 |
| `reset` | 0444 | FE 复位控制（读/写） |
| `tx_full_cnt` | 0444 | TX ring 满计数 |
| `mt7530sw_regs` | 0444 | MT7530 交换机寄存器读（仅当 MT753X 存在） |
| `mt7530sw_reg_w` | 0200 | MT7530 交换机寄存器写 |
| `qdma_pppq` | 0444 | PPPQ 状态（仅 netsys_v3+） |
| `qdma_sch0~3` | 0444 | QDMA 调度器配置（v2 时 2 个，v3+ 时 4 个） |
| `qdma_txq0~63` | 0444 | QDMA TX 队列详细配置 |

#### 1.3.4 MII/PHY 读写组合

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `mii_mgr_read_combine()` | 926 | 非static | 带 MT753x 感知的 MII 读（phy_addr=31 走 switch 路径） |
| `mii_mgr_write_combine()` | 936 | 非static | 带 MT753x 感知的 MII 写 |
| `mii_mgr_read_cl45()` | 946 | static | Clause 45 MII 读 |
| `mii_mgr_write_cl45()` | 951 | static | Clause 45 MII 写 |

#### 1.3.5 私有 IOCTL

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `mtk_do_priv_ioctl()` | 956 | 非static | 处理 6 个 IOCTL 命令：MII_READ/WRITE、MII_READ_CL45/WRITE_CL45、ESW_REG_READ/WRITE |

#### 1.3.6 GDMA / ESW 计数器显示 (proc)

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `gdm_reg_dump_v3()` | 1035 | static | netsys_v3 GDMA MIB 寄存器 dump（17 个计数器） |
| `gdm_reg_dump_v2()` | 1075 | static | netsys_v2 GDMA MIB 寄存器 dump（11 个计数器） |
| `gdm_cnt_read()` | 1105 | static | 读取所有 MAC 的 GDMA MIB |
| `dump_each_port()` | 1137 | 非static | dump 交换机 7 个端口的指定计数器 |
| `esw_cnt_read()` | 1157 | 非static | 交换机计数器读+GDMA 显示（18 个指标×7 端口） |
| `switch_count_open()` | 1219 | static | seq_file open |

#### 1.3.7 MAC MIB / XFI MIB (proc, netsys_v3+)

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `mac_mib_dump()` | 1231 | 非static | MAC MIB dump（12 个 64bit 计数器：TX/RX UC/MC/BC） |
| `mac_cnt_read()` | 1250 | 非static | 读所有 MAC 的 MIB |
| `mac_count_open()` | 1267 | static | seq_file open |
| `xfi_mib_dump()` | 1279 | 非static | XFI MIB dump（18 个计数器） |
| `xfi_cnt_read()` | 1305 | 非static | 读所有 XFI MAC 的 MIB |
| `xfi_count_open()` | 1324 | static | seq_file open |

#### 1.3.8 TX/RX Ring 显示 (proc)

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `tx_ring_read()` | 1338 | 非static | dump TX ring 描述符（含 v2 扩展字段） |
| `tx_ring_open()` | 1372 | static | seq_file open |
| `hwtx_ring_read()` | 1384 | 非static | dump HW TX (FQ) ring 描述符 |
| `hwtx_ring_open()` | 1412 | static | seq_file open |
| `rx_ring_read()` | 1424 | 非static | dump 所有 RX ring 描述符（含 v3 扩展字段） |
| `rx_ring_open()` | 1458 | static | seq_file open |

#### 1.3.9 调试寄存器全面显示 (proc)

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `mtk_dbg_r32()` | 1470 | static inline | 通过 ioremap 读取物理寄存器 |
| `dbg_regs_read()` | 1482 | 非static | 全面显示——FE_INT_STA、PSE IQ/OQ、PDMA 索引、QDMA 索引/状态、GDM1/2/3、MAC_MCR/FSM、XMAC、CDM 状态机、SGMII 误码计数、WED_RTQM |

#### 1.3.10 HW LRO 统计更新（从主驱动调用）

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `hw_lro_stats_update()` | 1674 | 非static | 更新聚合计数和大小统计（v1/v2 自动适配） |
| `hw_lro_flush_stats_update()` | 1698 | 非static | 更新刷新原因统计（AGG/AGE/SEQ/TIMESTAMP/NORULE） |

#### 1.3.11 HW LRO 统计和自动学习表 (proc)

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `hw_lro_stats_write()` | 1726 | 非static | 清零所有 LRO 统计数组 |
| `hw_lro_stats_read_v1()` | 1745 | 非static | 显示 v1 LRO 统计（3 ring：RING1/2/3） |
| `hw_lro_stats_read_v2()` | 1842 | 非static | 显示 v2 LRO 统计（4 ring：RING4/5/6/7） |
| `hw_lro_stats_read_wrapper()` | 1949 | 非static | v1/v2 分发器 |
| `hw_lro_stats_open()` | 1961 | static | seq_file open |
| `hwlro_agg_cnt_ctrl()` | 1974 | 非static | 设置各 ring 最大聚合包数 |
| `hwlro_agg_time_ctrl()` | 1986 | 非static | 设置各 ring 聚合超时时间 |
| `hwlro_age_time_ctrl()` | 1998 | 非static | 设置各 ring 老化时间 |
| `hwlro_threshold_ctrl()` | 2009 | 非static | 设置 LRO 带宽门限 |
| `hwlro_ring_enable_ctrl()` | 2019 | 非static | 启用/禁用 HW LRO ring |
| `hwlro_stats_enable_ctrl()` | 2033 | 非static | 启用/禁用 HW LRO 统计 |
| `hw_lro_auto_tlb_write()` | 2050 | 非static | 通过函数表 `lro_dbg_func[]` 分发控制命令 |
| `hw_lro_auto_tlb_dump_v1()` | 2088 | 非static | dump v1 自动学习表（寄存器方式） |
| `hw_lro_auto_tlb_dump_v2()` | 2148 | 非static | dump v2 自动学习表（LRO_ALT_DBG 方式） |
| `hw_lro_auto_tlb_dump_v3()` | 2220 | 非static | dump v3 自动学习表（GLO_MEM 方式） |
| `hw_lro_auto_tlb_read()` | 2309 | 非static | 读 LRO 自动学习表 + ring 设置 |
| `hw_lro_auto_tlb_open()` | 2388 | static | seq_file open |

#### 1.3.12 proc 初始化/退出

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `debug_proc_init()` | 2405 | 非static | 创建所有 proc 条目 |
| `debug_proc_exit()` | 2473 | 非static | 移除所有 proc 条目 |

### 1.4 条件编译与 netsys 版本检测

**没有使用 `#ifdef` 等编译期条件宏**。版本差异全部通过运行时判断：

- `mtk_is_netsys_v1(eth)` — FE（原版）
- `mtk_is_netsys_v2_or_greater(eth)` — FE_v2（MT7986 等）
- `mtk_is_netsys_v3_or_greater(eth)` — FE_v3（MT7988 等）
- `MTK_HAS_CAPS(eth->soc->caps, MTK_xxx)` — 能力位检测

这些检测在函数各处都被使用，意味着同一个二进制的驱动可以在不同硬件上自适应。

### 1.5 空函数 / 注释掉的代码

- `mtketh_debug_show()` (行 542–565) 包含 `/* FIXME */` 注释，MDIO 轮询循环被完全注释掉，当前函数体实际为空。

### 1.6 跨模块引用

| 符号 | 导出方式 | 被谁使用 |
|------|---------|---------|
| `mtk_switch_w32()` | `EXPORT_SYMBOL` | 其他驱动模块 |
| `mtk_switch_r32()` | `EXPORT_SYMBOL` | 其他驱动模块 |
| `mtk_do_priv_ioctl()` | 非 static | 主 ETH 驱动 `mtk_eth_soc.c` |
| `debug_proc_init()` | 非 static | `mtk_eth_soc.c` 中 probe |
| `debug_proc_exit()` | 非 static | `mtk_eth_soc.c` 中 remove |
| `mtketh_debugfs_init()` | 非 static | `mtk_eth_soc.c` 中 probe |
| `mtketh_debugfs_exit()` | 非 static | `mtk_eth_soc.c` 中 remove |
| `hw_lro_stats_update()` | 非 static | `mtk_eth_soc.c` RX 路径 |
| `hw_lro_flush_stats_update()` | 非 static | `mtk_eth_soc.c` RX 路径 |
| `mii_mgr_read_combine()` | 非 static | `mtk_eth_soc.c` 通用 MII 访问 |
| `mii_mgr_write_combine()` | 非 static | `mtk_eth_soc.c` 通用 MII 访问 |
| `esw_cnt_read()` | 非 static | proc |
| `mac_cnt_read()` | 非 static | proc (netsys_v3+) |
| `xfi_cnt_read()` | 非 static | proc (netsys_v3+) |
| `tx_ring_read()` | 非 static | proc |
| `hwtx_ring_read()` | 非 static | proc |
| `rx_ring_read()` | 非 static | proc |
| `dbg_regs_read()` | 非 static | proc |
| `hw_lro_*` 系列 (9个) | 非 static | proc / 控制接口 |

---

## 第二部分：补丁集追溯

### 2.1 补丁范围说明

共找到 **41 个补丁**，分为三组：

- **999-3000~3022** (23 个)：PPE/netfilter 加速路径补丁（Bo-Cun Chen / chak-kei.lam）
- **999-3050~3059** (10 个)：WED 核心补丁（Rex Lu）
- **999-3060~3067** (8 个)：WED 重构/修复补丁（Rex Lu / Bo-Cun Chen）

### 2.2 补丁详细列表

#### 组 A：999-3000~3022 — PPE 加速路径 / Flow Offload

| 编号 | 文件名 | 提交者 | 描述 | 影响文件 | 7230v2 相关性 |
|------|--------|--------|------|---------|-------------|
| 3000 | `netfilter-add-bridging-support-to-xt_FLOWOFFLOAD` | Bo-Cun Chen | 为 xt_FLOWOFFLOAD 添加桥接加速支持 | `netdevice.h`, `br_fdb.c`, `dev.c`, `xt_FLOWOFFLOAD.c` (4文件, +210/-36) | [蓝] 间接——桥接场景 |
| 3001 | `net-ethernet-mtk_ppe-change-to-internal-ppe-debugfs` | Bo-Cun Chen | 内部 PPE debugfs，单命令查看 Bind/Unbind 条目 | `mtk_eth_soc.c`, `mtk_ppe.c/h`, `mtk_ppe_debugfs.c` (4文件, +64) | [红] 相关——PPE 是硬件路径核心 |
| 3002 | `net-ethernet-mtk_ppe-keep-sp-in-the-info1` | Bo-Cun Chen | PPE 条目 BIND 后保留源端口（sp）信息 | `mtk_eth_soc.h`, `mtk_ppe.c/h` (3文件, +14/-1) | [红] 相关——PPE 源端口跟踪 |
| 3003 | `net-ethernet-mtk_ppe-change-to-internal-QoS-mode` | Bo-Cun Chen | 内部 HQoS/PPPQ 模式支持——专有 HQoS 和 PPPQ 模式 | `mtk_eth_soc.h`, `mtk_ppe_debugfs.c`, `mtk_ppe_offload.c`, `flow_offload.h`, `nf_flow_table_offload.c` (5文件, +154/-12) | [红] 相关——QoS 模式影响整体转发 |
| 3004 | `netfilter-add-DSCP-learning-flow-to-xt_FLOWOFFLOAD` | Bo-Cun Chen | 为 xt_FLOWOFFLOAD 添加 DSCP 学习流，PPE 从 SKB 学习 DSCP | 16文件 +200/-4，包含 `nf_conntrack_qos.h` | [绿] 高——DSCP 保留影响 WiFi QoS |
| 3005 | `netfilter-add-DEV_PATH_MTK_WDMA-path-to-xt_FLOWOFFLO` | Bo-Cun Chen | 为 xt_FLOWOFFLOAD 添加 WDMA 路径——修复 RelayD 下源 MAC 地址错误 | `xt_FLOWOFFLOAD.c` (1文件, +4) | [绿] 高——WDMA 是 WiFi 硬件路径 |
| 3006 | `netfilter-add-ftnetlink-support` | Bo-Cun Chen | 添加 FTNL netlink 支持，用户态通过 FTNL 应用删除/刷新流规则和 PPE 条目 | 6文件 +271 行，含新的 `nf_flow_table_netlink.c` | [蓝] 间接——管理面 |
| 3007 | `net-ethernet-mtk_ppe-add-roaming-handler` | chak-kei.lam | 添加 PPE 漫游处理，防止 WiFi 漫游时流量中断 30s+ | `mtk_eth_soc.c/h`, `mtk_ppe.c/h`, `mtk_ppe_debugfs.c` (5文件, +281) | [绿] 高——WiFi 漫游是常见场景 |
| 3008 | `net-ethernet-mtk_ppe-enable-CS0_PIPE-and-SRH_CACHE_F` | Bo-Cun Chen | 为 NETSYSv3 启用 CS0_PIPE 和 SRH_CACHE_FIRST，MT7988 小包线速 | `mtk_ppe.c`, `mtk_ppe_regs.h` (2文件, +6) | [绿] 高——MT7988 是 7230v2 的 SoC |
| 3009 | `net-ethernet-mtk_ppe-fix-typo-for-enabling-MIB-cache` | Bo-Cun Chen | 修复 MIB 缓存使能的 typo（错误写成了 MIB_CFG_RD_CLR） | `mtk_ppe.c` (1文件, +1/-1) | [绿] 高——per-accounting 性能 |
| 3010 | `net-ethernet-mtk_ppe-dispatch-short-packets-a-high-p` | Bo-Cun Chen | PPPQ 路径中将短包分发到高优先级队列，修复 MT7988 非对称 PHY 测试线速 | `mtk_ppe.c/h`, `mtk_ppe_debugfs.c`, `mtk_ppe_offload.c` (4文件, +110/-9) | [绿] 高——MT7988 性能关键 |
| 3011 | `net-ethernet-mtk_ppe-change-TCP-UDP-aging-out-time` | Bo-Cun Chen | 调整 PPE TCP/UDP 老化时间（UDP 从 12→30），防止流规则 GC 窗口期流量中断 | `mtk_ppe.c` (1文件, +2/-2) | [绿] 高——流规则老化时间影响稳定性 |
| 3012 | `net-ethernet-mtk_ppe-delete-ib2-mcast-bit-from-ppe-e` | Bo-Cun Chen | 删除 PPE 条目中的 IB2 组播位，防止 CDMA 收到错误 CPU reason | `mtk_ppe.c` (1文件, -3) | [绿] 高——组播异常影响 CDMA |
| 3013 | `net-ethernet-mtk_ppe-add-PPE-cache-preserved-line-lo` | Bo-Cun Chen | PPE 缓存保留行锁定——防止误用保留缓存行导致异常行为 | `mtk_ppe.c/h`, `mtk_ppe_regs.h` (3文件, +174/-8) | [绿] 高——缓存一致性 |
| 3014 | `netfilter-add-bridging-support-to-the-nft_flow_offload` | Bo-Cun Chen | 为 nft_flow_offload 添加桥接加速支持 | `nft_flow_offload.c` (1文件, +192/-22) | [蓝] 间接——网桥场景 |
| 3015 | `netfilter-add-DEV_PATH_MTK_WDMA-path-to-nft_flow_offload` | Bo-Cun Chen | nft_flow_offload 添加 WDMA 路径（对应补丁 3005 的 nft 版本） | `nft_flow_offload.c` (1文件, +4) | [绿] 高——WDMA 路径 |
| 3016 | `netfilter-add-DSCP-learning-flow-to-nft_flow_offload` | Bo-Cun Chen | nft_flow_offload 添加 DSCP 学习流（对应补丁 3004 的 nft 版本） | `nft_flow_offload.c` (1文件, +45/-1) | [绿] 高——DSCP 学习 |
| 3017 | `netfilter-fix-memory-leak-issue-for-the-xt_FLOWOFFLOAD` | Bo-Cun Chen | 修复 xt_FLOWOFFLOAD ip_dst 内存泄漏——高 WiFi STA 连接数下 OOM | `xt_FLOWOFFLOAD.c` (1文件, +8/-3) | [绿] 高——内存稳定性 |
| 3018 | `netfilter-fix-memory-leak-issue-for-the-nft_flow_offload` | Bo-Cun Chen | 修复 nft_flow_offload ip_dst 内存泄漏（对应 3017 的 nft 版本） | `nft_flow_offload.c` (1文件, +8/-2) | [绿] 高——内存稳定性 |
| 3019 | `net-ethernet-mtk_ppe-add-adaptive-PPPQ-mode` | Bo-Cun Chen | 自适应 PPPQ 模式（echo 3 > qos_toggle）——控制 PPPQ 用户总数不超 QDMA 带宽 | `mtk_eth_soc.h`, `mtk_ppe.c/h`, `mtk_ppe_debugfs.c`, `mtk_ppe_offload.c` (5文件, +45/-3) | [绿] 高——PPPQ 自适应 |
| 3020 | `flow-offload-add-mtkhnat-macvlan-support` | chak-kei.lam | 为 macvlan 设备添加 HNAT 加速卸载 | `macvlan.c`, `netdevice.h`, `xt_FLOWOFFLOAD.c` (3文件, +15/-1) | [蓝] 间接 — macvlan 场景 |
| 3021 | `net-ethernet-mtk_ppe-add-tport_idx-for-QoS-on-MT7988` | Bo-Cun Chen | MT7988 QoS 添加 tport_idx——ETH/WiFi→ETH 流量进入 QDMA | `mtk_ppe.c/h` (2文件, +10) | [绿] 高——MT7988 QoS 修复 |
| 3022 | `net-ethernet-mtk_ppe-add-keep-dscp-toggle` | Bo-Cun Chen | 添加 DSCP 保留开关——`echo 1 > /sys/kernel/debug/mtk_ppe/dscp_toggle` 保持 DSCP 值 | `mtk_eth_soc.h`, `mtk_ppe.c/h`, `mtk_ppe_debugfs.c`, `mtk_ppe_regs.h` (5文件, +76) | [绿] 高——DSCP 保留 |

#### 组 B：999-3050~3059 — WED 核心补丁

| 编号 | 文件名 | 提交者 | 描述 | 影响文件 | 7230v2 相关性 |
|------|--------|--------|------|---------|-------------|
| 3050 | `mtk-wed-add-dma-mask-limitation-and-GFP_DMA32-for-bo` | Rex Lu | WED DMA mask 限制 + GFP_DMA32——支持 ≥4GB DRAM 板型 | `mtk_wed.c` (1文件, +5/-2) | [红] 相关——DRAM 兼容性 |
| 3051 | `fix-SER-case-call-trace-due-to-double-free-hwrro-buf` | Rex Lu | 修复 SER（系统错误恢复）场景下 hwrro buffer 双重释放导致的 call trace | `mtk_wed.c` (1文件, -1) | [绿] 高——SER 稳定性 |
| 3052 | `refactor-mtk_wed_assgin-not-base-on-pci-domain` | Rex Lu | 重构 `mtk_wed_assign()`——不再基于 PCI domain 分配 WED | `mtk_wed.c` (1文件, +8/-23) | [绿] 高——WED 分配逻辑影响多 PCI 设备 |
| 3053 | `fix-wdma-rx-hang-on-wed1-after-SER` | Rex Lu | 修复 SER 后 WED1 WDMA RX 挂起——添加 prefetch 索引复位和条件反转 | `mtk_wed.c` (1文件, +16/-1) | [绿] 高——SER 恢复 |
| 3054 | `Fix-reinsert-wifi-module-cause-memory-leak-issue` | Rex Lu | 修复热插拔 WiFi 模块导致的内存泄漏——在释放 rings 时检查 CONFIGURED 标志 | `mtk_wed.c` (1文件, +20/-2) | [绿] 高——WiFi 模块稳定性 |
| 3055 | `Fix-Eagle-mlo-tx-T.P-too-low-issue` | Rex Lu | 修复 Eagle MLO TX 吞吐量低——将 `TX_DDONE_CHK_LAST` 从 clr 改为 set | `mtk_wed.c` (1文件, +1/-1) | [绿] 高——MLO TX 性能 |
| 3056 | `mtk-wed-add-mt7992-hw-path-support` | Rex Lu | 添加 mt7992 WiFi 芯片的硬件路径支持 | `mtk_wed.c/h`, `mtk_wed.h` (3文件, +20/-3) | [绿] 高——mt7992 是常见 WiFi 芯片 |
| 3057 | `dts-88d-option-type-2-support` | Rex Lu | MT7988D RFB DTS——添加 PCIe0 `option_type = <2>` 属性 | `mt7988d-rfb.dts` (1文件, +10) | [绿] 高——7230v2 使用 MT7988D |
| 3058 | `mtk-wed-add-hwpath-wmm-support` | Rex Lu | WED HW path 添加 WMM（WiFi Multimedia QoS）支持——在 WDMA 条目中传递 tid | `mtk_ppe.c/h`, `mtk_ppe_offload.c`, `mtk_wed.h`, `netdevice.h` (5文件, +23/-16) | [绿] 高——WMM QoS |
| 3059 | `extended-wed-debugfs` | Rex Lu | 大幅扩展 WED debugfs——添加 `wed_rev_id`、新增 440+ 行 debugfs + 71 行寄存器定义 | `mtk_wed.c/h`, `mtk_wed_debugfs.c`, `mtk_wed_regs.h` (4文件, +440/-56) | [绿] 高——WED 调试能力 |

#### 组 C：999-3060~3067 — WED 重构 / 修复 / 稳定性

| 编号 | 文件名 | 提交者 | 描述 | 影响文件 | 7230v2 相关性 |
|------|--------|--------|------|---------|-------------|
| 3060 | `Refactor-RRO_RX_D_DRV-init-flow` | Rex Lu | 重构 RRO_RX_D_DRV 初始化流程——移除 `MTK_WED_RRO_MSDU_PG_DRV_CLR` | `mtk_wed.c` (1文件, -1) | [绿] 高——RRO 初始化 |
| 3061 | `add-mt7987-hwpath-support` | Rex Lu | 添加 MT7987 SoC 硬件路径支持——大改 `mtk_wed.c` (+841/-262)、涉及 7 个文件 | `mtk_wed.c/h`, `mtk_wed_debugfs.c`, `mtk_wed_mcu.c`, `mtk_wed_regs.h`, `mtk_wed_wo.c`, `mtk_wed.h` (7文件, +773/-262) | [绿] 高——MT7987 是 MT7988 衍生 |
| 3062 | `net-ethernet-mtk_wed-add-ppe-drop` | Bo-Cun Chen | 添加 `mtk_ppe_drop_config()`——WED 控制 PPE drop 配置，写 `PSE_PPE_DROP(0/1/2)` | `mtk_eth_soc.h`, `mtk_wed.c`, `mtk_wed.h` (3文件, +25) | [绿] 高——PPE drop 影响数据路径 |
| 3064 | `net-ethernet-mtk_wed-add-WDMA-disable-flow-to-WiFi-L` | Bo-Cun Chen | WiFi L1 SER 时禁止 WDMA 接收——防止不完整包卡 PSE 导致缓存混乱 | `mtk_eth_soc.h`, `mtk_wed.c` (2文件, +15) | [绿] 高——SER 稳定性 |
| 3065 | `refactor-mtk_wed_irq_get-to-avoid-wed-status-false-a` | Rex Lu | 重构 `mtk_wed_irq_get()`——移除 TKID_WO_PYLD 状态位，避免 WED 状态误报 | `mtk_wed.c` (1文件, +1/-2) | [绿] 高——IRQ 误报 |
| 3066 | `Refactor-wed-amsdu-init-value` | Rex Lu | 重构 WED AMSDU 初始化值——移除 `MTK_WED_AMSDU_STA_RMVL` 标志 | `mtk_wed.c` (1文件, +1/-1) | [绿] 高——AMSDU 初始化 |
| 3067 | `net-ethernet-mediatek-fix-build-warnings` | sKy | 修复 3 个编译警告：QDMA PPPQ 循环边界(`64→MTK_QDMA_NUM_QUEUES`)、HNAT copy 的 FORTIFY 边界、RBUS strncpy 替换为 strscpy | `mtk_eth_dbg.c`, `mtk_hnat/hnat_offload.c`, `rbus` (3处) | [绿] 高——直接影响 mtk_eth_dbg.c |

> **注**: 补丁 3063 不存在于本仓库。

### 2.3 与 7230v2 相关的关键补丁总结

**直接影响 MT7988(7230v2) 的补丁：**

| 补丁 | 关键变更 |
|------|---------|
| 3008 | MT7988 CS0_PIPE + SRH_CACHE_FIRST 使能 |
| 3010 | 短包高优先级队列（MT7988 非对称 PHY） |
| 3021 | MT7988 QoS tport_idx 修复 |
| 3057 | MT7988D DTS option_type=2 |
| 3061 | MT7987 支持（与 MT7988 同系列） |
| 3056 | MT7992 WiFi HW 路径（7230v2 常见 WiFi 芯片） |
| 3058 | HW path WMM（WiFi QoS） |
| 3059 | WED debugfs 扩展（调试用） |
| 3067 | mtk_eth_dbg.c 编译警告修复（QDMA 循环边界） |

**稳定性关键补丁：**
- 3051 / 3053 / 3064 — SER（系统错误恢复）路径修复
- 3054 / 3017 / 3018 — 内存泄漏修复
- 3065 — IRQ 误报修复

---

## 第三部分：交叉引用分析

### 3.1 mtk_eth_dbg.c 中引用的模块

mtk_eth_dbg.c 引用了以下外部头文件和模块：

| 头文件 | 路径 |
|--------|------|
| `mtk_eth_soc.h` | 驱动核心数据结构 |
| `mtk_eth_dbg.h` | 调试相关定义（PROCREG_* 常量等） |
| `mtk_wed_regs.h` | WED 寄存器定义 |

### 3.2 补丁 3067 对 mtk_eth_dbg.c 的直接修改

补丁 3067 直接修改了 `mtk_eth_dbg.c`，将 `qdma_pppq_show()` 中的循环边界从 `64` 更改为 `MTK_QDMA_NUM_QUEUES`（16），匹配 `mtk_qdma_shaper` 数组的实际大小，避免未定义行为。

### 3.3 补丁 3001 添加的 PPE debugfs

补丁 3001 `mtk_ppe_internal_debugfs_init()` 在 `mtk_eth_soc.c` 的 probe 路径中调用，创建了独立的 PPE debugfs 目录，与 mtk_eth_dbg.c 的 debugfs 互补。

---

## 附录：关键统计

| 指标 | 值 |
|------|-----|
| mtk_eth_dbg.c 总函数数 | **71 个**（static + 非 static） |
| 其中 `static` 函数 | ~30 个 |
| 其中 `EXPORT_SYMBOL` | 2 个（`mtk_switch_w32/r32`） |
| 补丁总数 | **41 个**（3000~3067） |
| 7230v2 直接相关补丁 | ~30+ 个 |
| 修复编译警告的补丁 | 1 个（3067，含 mtk_eth_dbg.c 修复） |
