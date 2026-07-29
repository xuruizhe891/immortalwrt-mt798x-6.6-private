# WHNAT 无线侧深度架构

> **版本**: v9.2 | **日期**: 2026-06-30 | **设备**: TL-7DR7230 v2 (MT7988D + MT7992 WiFi 7)
> **阅读范围**: 22 个 WHNAT 源文件（7359 行）
> **源路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/` WHNAT 子系统
> **注**: WHNAT 相关文件实际位于 `os/linux/plug_in/whnat/` 子目录下
>
> **重要声明：本文分析的 WHNAT 子系统在 TL-7DR7230 v2 的 MT7992 芯片上不工作。** 
> `whnat_support_list`（`woe_main.c:49`）仅含 {0x7615, 0x7915, 0x7986, 0x7906, 0x7981}，不含 MT7992(0x7992)。
> MT7992 的 WiFi→以太网数据走 **WED DMA + CPU 软路由**路径（见 第11节 末尾的门控说明）。
> **本文的价值在于理解 WHNAT 架构以供调试参考，而非 MT7992 的实际工作路径。**
> 排查吞吐问题时请先确认 WED 状态（`cat /proc/warp_ctrl/warp0/stat`），而非排查 WHNAT。

---

## 1. WHNAT 系统架构

### 1.1 三层结构

```
┌──────────────────────────────────────────────────┐
│                  whnat_ctrl                       │
│  (全局控制: whnat_num, entry[], hif_cfg)          │
│  procfs: /proc/whnat_ctrl/                        │
├──────────────────────────────────────────────────┤
│              whnat_entry[0..N]                     │
│  ├─ wifi_entry     (WiFi 侧接口)                   │
│  ├─ wed_entry      (WiFi Ethernet Dispatcher)     │
│  ├─ wdma_entry     (WiFi DMA)                      │
│  ├─ whnat_cfg      (运行时配置)                     │
│  └─ platform_driver (platform 设备驱动)            │
├──────────────────────────────────────────────────┤
│              whnat_hif_cfg                         │
│  (PCIE Mirror / CPU Tracer)                       │
└──────────────────────────────────────────────────┘
```

**核心入口**：`woe.h:53-60` — `struct whnat_ctrl` 是全局单例（`sys_wc`），管理 N 个 whnat_entry（N = WED 数量，从 DTS `wed_num` 读取）。

**每个 whnat_entry**（`woe.h:34-50`）包含：
- `wifi`：`wifi_entry`，保存 cookie、wpdma_base、tx_ring/token 等 WiFi 侧参数
- `wed`：`wed_entry`，WED 硬件寄存器基址、中断、令牌池、SER 控制
- `wdma`：`wdma_entry`，WDMA 基址、RX ring
- `cfg`：`whnat_cfg`，运行时可切换的 `hw_tx_en` 和 `cr_mirror_en`

### 1.2 模块生命周期

```
模块初始化 (woe_main.c:868):
  whnat_module_init()
    ├─ whnat_ctrl_init()           → 从 DTS 获取 wed_num，分配 entry[]
    │   └─ whnat_entry_init()       → 设置 slot_id (DTS pci_slot_map)
    ├─ whnat_hif_init()             → PCIe Mirror + CPU Tracer
    └─ mt_wlan_hook_register()     → 注册 8 个 WiFi hook

WiFi 设备上线 (WLAN_HOOK_SYS_UP):
  whnat_driver_init()
    ├─ 芯片支持检查 (7615/7915/7986/7906/7981)
    ├─ whnat_entry_acquire()        → 按 slot_id 匹配
    ├─ platform_driver_register()   → 触发 whnat_probe()
    └─ whnat_entry_proc_init()

whnat_probe() (woe_main.c:169):
  ├─ wifi_cap_get()                → 获取 WiFi 能力
  ├─ wed_init()                    → WED MMIO 映射 + ring/token 初始化
  ├─ wdma_init()                   → WDMA MMIO 映射 + RX ring 初始化
  ├─ wifi_chip_probe()             → 向 WiFi 芯片注册
  ├─ whnat_hal_pdma_mask_set()     → 设置 WPDMA 中断掩码
  └─ whnat_hal_pcie_map()          → PCIe 地址映射

硬件加速启动 (WLAN_HOOK_HIF_INIT):
  whnat_ring_init()
    ├─ whnat_hal_wed_init()         → WED 全局配置
    ├─ whnat_hal_wdma_init()        → WDMA offset 配置
    ├─ whnat_hal_wdma_ring_init()   → WDMA RX ring 写入硬件
    ├─ whnat_hal_wpdma_ring_init()  → WPDMA TX/RX ring 写入硬件
    ├─ whnat_hal_int_ctrl(ALL)      → 使能全部中断
    ├─ whnat_hal_eint_init/ctrl()   → 使能扩展中断
    └─ [可选] CR mirror 使能

硬件加速停止 (WLAN_HOOK_HIF_EXIT):
  whnat_ring_exit()
    ├─ CR mirror 关闭
    ├─ wifi_tx_tuple_reset()        → 清空 WiFi TX tuple
    ├─ whnat_hal_dma_ctrl(DISABLE)   → 停止 DMA
    └─ whnat_hal_hw_reset(ALL)      → 复位所有模块
```

### 1.3 Hook 注册表

`woe_main.c:853-865` — 注册 8 个 WLAN hook：

| Hook | 触发时机 | 处理函数 |
|------|---------|---------|
| `WLAN_HOOK_SYS_UP` | WiFi 设备上线 | `whnat_driver_init` |
| `WLAN_HOOK_SYS_DOWN` | WiFi 设备下线 | `whnat_driver_exit` |
| `WLAN_HOOK_HIF_INIT` | HIF 初始化完成 | `whnat_ring_init` |
| `WLAN_HOOK_HIF_EXIT` | HIF 退出 | `whnat_ring_exit` |
| `WLAN_HOOK_TX` | TX 数据发送 | `whnat_wlan_tx` |
| `WLAN_HOOK_ISR` | WiFi 中断 | `whnat_isr_handler` |
| `WLAN_HOOK_DMA_SET` | DMA 配置变更 | `whnat_dma_handler` |
| `WLAN_HOOK_SER` | SER 恢复 | `whnat_ser_handler` |

优先级：`WLAN_HOOK_PRI_WOE`

---

## 2. WED 硬件寄存器全解

基于 `wed_def.h` 514 行寄存器定义。WED 基址 `0x1020A000`。

### 2.1 版本与复位 (WED_REG_BASE + 0x00-0x10)

| 偏移 | 寄存器 | 说明 |
|------|--------|------|
| 0x00 | WED_REV | 版本号：PROJECT[31:16], VERSION[7:0] |
| 0x08 | WED_MOD_RST | 模块复位：bit31-WED, bit19-WDMA_INT_AGT, bit17-WDMA_RX_DRV, bit12-WED_TX_DMA, bit11-WPDMA_INT_AGT, bit9-WPDMA_RX_DRV, bit8-WPDMA_TX_DRV, bit4-TX_FREE_AGT, bit0-TX_BM |
| 0x0C | WED_CTRL | 主控制：bit28-MIB读清零, bit24-最终DIDX读, bit13-BUSY_RSV, bit12-EN_RSV, bit11/10-TX_FREE_AGT busy/en, bit9/8-TX_BM busy/en, bit3/2-WDMA_INT_AGT busy/en, bit1/0-WPDMA_INT_AGT busy/en |
| 0x10 | WED_AXI_CTRL | AXI 总线控制 |

### 2.2 中断系统 (0x20-0x28)

| 偏移 | 寄存器 | 说明 |
|------|--------|------|
| 0x20 | WED_EX_INT_STA | 扩展中断状态（W1C）：24-RX_DRV_DMA_RECYCLE, 22/21-TX_DMA 写/读响应错误, 20-RX_DRV_BM_DMAD_COHERENT, 19/18-RX_DRV 初始化/Coherent, 17/16-RX_DRV 写/读响应错误, 13/12-RX_FBUF 高/低阈值, 9/8-TX_FBUF 高/低阈值, 4-TF_TKID_TITO_INVLD, 1-TF_TKID_WO_PYLD, 0-TF_LEN_ERR |
| 0x28 | WED_EX_INT_MSK | 扩展中断掩码（全32位） |

### 2.3 状态寄存器 (0x60-0x6C)

| 偏移 | 寄存器 | 说明 |
|------|--------|------|
| 0x60 | WED_ST | TX 状态[15:8] |
| 0x64 | WED_WPDMA_ST | WPDMA 状态：ISR[23:16], TX_DRV[15:8], RX_DRV[7:0] |
| 0x68 | WED_WDMA_ST | WDMA 状态：ISR[23:16], TX_DRV[15:8], RX_DRV[7:0] |
| 0x6C | WED_BM_ST | BM 状态：FREE_AGENT[31:24], REODR_AGENT[23:16], TX_BMU[15:8], RX_BMU[7:0] |

### 2.4 TX Buffer Manager (0x80-0xBC)

**核心概念**：WED_HW_TX 模式下，TX BM 管理预分配的数据包缓冲区池。每个硬件 token 对应一个预分配的 SKB + TXD + 首缓冲区(fbuf)。

| 偏移 | 寄存器 | 说明 |
|------|--------|------|
| 0x80 | WED_TX_BM_CTRL | 控制：bit28-PAUSE, [22:16]-RSV_GRP_NUM(预留组数), [6:0]-VLD_GRP_NUM(有效组数，=pkt_num/128) |
| 0x84 | WED_TX_BM_BASE | 描述符缓冲区物理基址 |
| 0x88 | WED_TX_BM_TKID | Token ID 范围：END_ID[31:16], START_ID[15:0] |
| 0x8C | WED_TX_BM_BLEN | 每包长度（byte）[13:0] |
| 0x90 | WED_TX_BM_STS | 状态：bit25-DMAD_RD, bit24-DMAD_VLD, [21:16]-DMAD_NUM, [15:0]-FREE_NUM |
| 0x9C | WED_TX_BM_INTF | Token 释放接口：bit29-FREE_TKID_RD, bit28-FREE_TKID_VLD, [23:16]-FREE_TKFIFO_FDEP, [15:0]-FREE_TKID |
| 0xA0 | WED_TX_BM_DYN_TH | 动态阈值：HI_GRP[22:16], LOW_GRP[6:0] |
| 0xA8 | WED_TX_BM_RECYC | 回收起始组索引[6:0] |
| 0xB0 | WED_TX_BM_VB_FREE_0_31 | Token 0-31 空闲位图 |
| 0xB4 | WED_TX_BM_VB_FREE_32_63 | Token 32-63 空闲位图 |
| 0xB8 | WED_TX_BM_VB_USED_0_31 | Token 0-31 使用位图 |
| 0xBC | WED_TX_BM_VB_USED_32_63 | Token 32-63 使用位图 |

### 2.5 全局控制和 Ring 复位 (0x200-0x21C)

| 偏移 | 寄存器 | 说明 |
|------|--------|------|
| 0x200 | WED_INT_STA | 主中断状态：31-FW_CLR_OWN, 30-MCU_CMD, 29-24-MAC_INT5..0, 23-TX_DLY, 22-RX_DLY, 21-TX_COHERENT, 20-RX_COHERENT, 19-4-TX_DONE_INT15..0, 3-0-RX_DONE_INT3..0 |
| 0x204 | WED_INT_MSK | 主中断掩码（与 STA 位对应） |
| 0x208 | WED_GLO_CFG | 全局配置：31-RX_2B_OFFSET, 29-BYTE_SWAP, 28-OMIT_TX_INFO, 27-OMIT_RX_INFO, 26-FIRST_TOKEN_ONLY, 24-SW_RST, [23:22]-TX_BT_SIZE_BIT21, [21:19]-MI_DEPTH_RD_8_6, [18:16]-MI_DEPTH_RD_5_3, [15:13]-MI_DEPTH_RD_2_0, 12-FIFO_LITTLE_ENDIAN, [11:10]-MULTI_DMA_EN, 9-TX_BT_SIZE_BIT0, 8-DIS_BT_SIZE_ALIGN, 7-BIG_ENDIAN, 6-TX_WB_DDONE, [5:4]-RX_BT_SIZE, 3-RX_DMA_BUSY, 2-RX_DMA_EN, 1-TX_DMA_BUSY, 0-TX_DMA_EN |
| 0x20C | WED_RST_IDX | Ring 索引复位：17-DRX_IDX1, 16-DRX_IDX0, 3-DTX_IDX3, 2-DTX_IDX2, 1-DTX_IDX1, 0-DTX_IDX0 |
| 0x210 | WED_DLY_INT_CFG | 延迟中断：31-TX_DLY_INT_EN, [30:24]-TX_MAX_PINT, [23:16]-TX_MAX_PTIME, 15-RX_DLY_INT_EN, [14:8]-RX_MAX_PINT, [7:0]-RX_MAX_PTIME |
| 0x21C | WED_SPR | 备用寄存器 |

### 2.6 TX DMA Ring (0x300-0x31C) — 数据面核心

**每个 TX Ring 4 个寄存器**：

| 偏移 | 寄存器 | 说明 |
|------|--------|------|
| 0x300 | WED_TX0_CTRL0 | TX0 描述符基址 BASE_PTR[31:0] |
| 0x304 | WED_TX0_CTRL1 | TX0 最大条目数 MAX_CNT[11:0] |
| 0x308 | WED_TX0_CTRL2 | TX0 CPU 索引 CPU_IDX[11:0] |
| 0x30C | WED_TX0_CTRL3 | TX0 DMA 索引 DMA_IDX[11:0] |

TX1 同理偏移 +0x10（0x310-0x31C）。

### 2.7 RX DMA Ring (0x400-0x41C)

| 偏移 | 寄存器 | 说明 |
|------|--------|------|
| 0x400 | WED_RX0_CTRL0 | RX0 描述符基址 |
| 0x404 | WED_RX0_CTRL1 | RX0 最大条目数 |
| 0x408 | WED_RX0_CTRL2 | RX0 CPU 索引 |
| 0x40C | WED_RX0_CTRL3 | RX0 DMA 索引 |

RX1 同理偏移 +0x10。

### 2.8 WPDMA 子系统 (0x500-0x71C)

**WPDMA 控制**（0x508 起）：

| 偏移 | 寄存器 | 说明 |
|------|--------|------|
| 0x500 | WED_WPDMA_INT_STA_REC | WPDMA 中断状态记录 |
| 0x504 | WED_WPDMA_INT_TRIG | WPDMA 中断触发：1-RX_DONE_INT1, 5-TX_DONE_INT1, 4-TX_DONE_INT0 |
| 0x508 | WED_WPDMA_GLO_CFG | WPDMA 全局配置（字段与 WED_GLO_CFG 相似） |
| 0x50C | WED_WPDMA_RST_IDX | WPDMA 索引复位：17-CRX_IDX1, 1-CTX_IDX1, 0-CTX_IDX0 |
| 0x520 | WED_WPDMA_INT_CTRL | 中断控制：23-MSK_ON_DLY, 21-SUBRT_ADV, [7:0]-MSK_ON_DLY_PRD |
| 0x524 | WED_WPDMA_INT_MSK | 中断掩码 |
| 0x528 | WED_WPDMA_INT_CLR | 中断清除 |
| 0x52C | WED_WPDMA_INT_MON | 中断监控 |

**WPDMA TX Ring**（0x600-0x61C）：与 WED TX Ring 结构相同，TX0/TX1 各 4 个寄存器。

**WPDMA RX Ring**（0x700-0x71C）：RX0/RX1 各 4 个寄存器。

### 2.9 PCIe 子系统 (0x560-0x57C)

| 偏移 | 寄存器 | 说明 |
|------|--------|------|
| 0x560 | WED_PCIE_CFG_BASE | PCIe 配置基址 |
| 0x564 | WED_PCIE_OFST | PCIe 偏移 |
| 0x570 | WED_PCIE_INTS_TRIG | PCIe 中断触发（写 PCIE_INT_STA_OFFSET） |
| 0x574 | WED_PCIE_INTS_REC | PCIe 中断记录 |
| 0x578 | WED_PCIE_INTM_REC | PCIe 中断掩码记录 |
| 0x57C | WED_PCIE_INT_CTRL | PCIe 中断控制：20-MSK_EN_POLA, [17:16]-SRC_SEL, [13:12]-POLL_EN, [7:0]-POLL_PRD |

### 2.10 WDMA 子系统 (0x800-0xAEC)

**WDMA TX Ring**（0x800-0x81C）：TX0/TX1 的 BASE/CNT/CTX_IDX/DTX_IDX。

**WDMA RX Ring**（0x900-0x944）：

| 偏移 | 寄存器 | 说明 |
|------|--------|------|
| 0x900 | WED_WDMA_RX0_BASE | RX0 基址 |
| 0x904 | WED_WDMA_RX0_CNT | RX0 最大条目 |
| 0x908 | WED_WDMA_RX0_CRX_IDX | RX0 CPU 读索引 |
| 0x90C | WED_WDMA_RX0_DRX_IDX | RX0 DMA 写索引 |
| 0x940 | WED_WDMA_RX0_THRES_CFG | RX0 阈值：DRX_CRX_DISTANCE_THRES[27:16], WAIT_BM_CNT_MAX[11:0] |
| 0x944 | WED_WDMA_RX1_THRES_CFG | RX1 阈值（同上） |

**WDMA 全局**（0xA00-0xAEC）：

| 偏移 | 寄存器 | 说明 |
|------|--------|------|
| 0xA00 | WED_WDMA_INFO | WDMA 版本信息 |
| 0xA04 | WED_WDMA_GLO_CFG | 全局配置：30-RXDRV_CLKGATE_BYP, 26-RST_INIT_COMPLETE_FLAG, 25-DYNAMIC_DMAD_RECYCLE, 24-DYNAMIC_SKIP_DMAD_PREPARE, 23-IDLE_DMAD_SUPPLY_EN, 22-单次DMAD写入, 21-AXI_W_AFTER_AW, 20-WAIT_COHERENT, 19-FSM_RETURN_IDLE, 18-INIT_PHASE_BYPASS, 17-INIT_PHASE_BYPASS2, 16-WCOMPLETE_SEL, 13-RX_DRV_DISABLE_FSM_AUTO_IDLE, 7-BIG_ENDIAN, 6-TX_WB_DDONE, [5:4]-WDMA_BT_SIZE, 3-RX_DRV_BUSY, 2-RX_DRV_EN, 0-TX_DRV_EN |
| 0xA08 | WED_WDMA_RST_IDX | 复位索引：25-DRV_IDX1, 24-DRV_IDX0, 17-CRX_IDX1, 16-CRX_IDX0 |
| 0xA10 | WED_WDMA_LOAD_DRV_IDX | 加载 DRV 索引 |
| 0xA14 | WED_WDMA_LOAD_CRX_IDX | 加载 CRX 索引 |
| 0xA20 | WED_WDMA_INT_STA_REC | 中断状态记录 |
| 0xA24 | WED_WDMA_INT_CLR | 中断清除 |
| 0xA28 | WED_WDMA_INT_TRIG | 中断触发：17-RX_DONE1, 16-RX_DONE0 |
| 0xA2C | WED_WDMA_INT_CTRL | 中断控制：12-POLL_EN, [17:16]-POLL_SRC_SEL, [7:0]-POLL_PRD |
| 0xAE0 | WED_WDMA_RX0_MIB | RX0 包计数 |
| 0xAE4 | WED_WDMA_RX1_MIB | RX1 包计数 |
| 0xAE8 | WED_WDMA_RX0_RECYCLE_MIB | RX0 回收计数 |
| 0xAEC | WED_WDMA_RX1_RECYCLE_MIB | RX1 回收计数 |
| 0xAF0 | WED_WDMA_RX0_PROCESSED_MIB | RX0 已处理计数 |
| 0xAF4 | WED_WDMA_RX1_PROCESSED_MIB | RX1 已处理计数 |
| 0xAF8 | WED_WDMA_RX_COHERENT_MIB | RX Coherent 计数 |

### 2.11 TXD/TXP 快照与调试 (0x100-0x130, 0xBC0-0xBDC)

| 偏移 | 寄存器 | 说明 |
|------|--------|------|
| 0x100-0x11C | WED_TXD_DW0..DW7 | TX 描述符快照（8×32bit） |
| 0x120-0x124 | WED_TXP_DW0..DW1 | TX 包信息快照 |
| 0x130 | WED_TXDP_CTRL | TX 描述符包控制 |
| 0xBC0 | WED_DBG_CTRL | 调试控制：28-TX_BM_MEM_DBG, 0-PRB_SEL |
| 0xBD0-0xBDC | WED_DBG_PRB0..3 | 调试探针 |
| 0xC00-0xFFC | WED_BMF_VALID_TABLE | TX BM 256 条目有效位表（每 4 字节 32 位） |

---

## 3. WDMA 数据路径

### 3.1 WDMA 入口结构

`wdma.h:46-53` — `struct wdma_entry`：

```
wdma_entry
├─ base_addr       (WiFi DMA 寄存器基址)
├─ irq[3]          (3 个中断号)
├─ res_ctrl
│   └─ rx_ctrl
│       └─ rx_ring_ctrl
│           ├─ ring_num   (RX ring 数量 = WiFi tx_ring_num)
│           ├─ ring_len   (1024, WDMA_TX_BM_RING_SIZE)
│           ├─ rxd_len    (sizeof(struct WDMA_RXD))
│           ├─ desc[]     (DMA 缓冲区)
│           └─ ring[]     (ring 描述符)
└─ proc            (procfs 入口)
```

### 3.2 WDMA 描述符格式

`wdma.h:71-84` — `struct WDMA_RXD`（RX DMA 描述符，4×32bit）：

```
Word 0: sdp0      — 数据缓冲区物理地址
Word 1:           
  [31:16] res1    — 保留
  [15:2]  sdl0    — 数据长度 (14bit)
  [1]     ls      — 最后一帧标志
  [0]     ddone   — DMA 完成标志
Word 2: res2      — 保留
Word 3: rx_info   — RX 信息（从 WiFi 芯片传回）
```

初始化时 `ddone=DMADONE_DONE(1)`，表示描述符空闲可用。

### 3.3 Ring 初始化流程

`wdma.c:111-134` — `rx_ring_init()`：

1. 计算总大小 = `rxd_len × ring_len`（= 16 × 1024 = 16KB per ring）
2. DMA 一致性分配
3. 逐个描述符初始化 `rx_dma_cb_init()`：
   - `dma_cb->alloc_va = desc_va + idx * sizeof(WDMA_RXD)`
   - `dma_cb->alloc_pa = desc_pa + idx * sizeof(WDMA_RXD)`
   - 设置 `ddone = DMADONE_DONE`

4. 硬件寄存器映射（`wdma.c:120-123`）：
   - `hw_desc_base = WDMA_RX_BASE_PTR_0 + idx * 0x10`
   - `hw_cnt_addr  = WDMA_RX_MAX_CNT_0 + idx * 0x10`
   - `hw_cidx_addr = WDMA_RX_CRX_IDX_0 + idx * 0x10`
   - `hw_didx_addr = WDMA_RX_DRX_IDX_0 + idx * 0x10`

### 3.4 WDMA 硬件基址

`wdma.h:107-111` — 两组硬编码 offset：

| 参数 | WED0 | WED1 |
|------|------|------|
| WDMA 基址 | 0x1B102800 | 0x1B102C00 |
| OFST0 | 0x2A042A20 | 0x2E042E20 |
| OFST1 | 0x29002800 | 0x2D002C00 |

### 3.5 WDMA 寄存器（直连）

`wdma.h:118-234` — 直连 WDMA 寄存器（通过 `wdma_entry->base_addr` 访问）：

- `WDMA_TX_BASE_PTR_0/1` (0x000/0x010)：TX Ring 基址
- `WDMA_TX_MAX_CNT_0/1` (0x004/0x014)：TX Ring 最大条目
- `WDMA_TX_CTX_IDX_0/1` (0x008/0x018)：TX CPU 索引
- `WDMA_TX_DTX_IDX_0/1` (0x00C/0x01C)：TX DMA 索引
- `WDMA_RX_BASE_PTR_0/1` (0x100/0x110)：RX Ring 基址
- `WDMA_RX_MAX_CNT_0/1` (0x104/0x114)：RX Ring 最大条目
- `WDMA_RX_CRX_IDX_0/1` (0x108/0x118)：RX CPU 索引
- `WDMA_RX_DRX_IDX_0/1` (0x10C/0x11C)：RX DMA 索引
- `WDMA_INFO` (0x200)：REV[31:28], INDEX_WIDTH[27:24], BASE_PTR_WIDTH[23:16], RX_RING_NUM[15:8], TX_RING_NUM[7:0]
- `WDMA_GLO_CFG` (0x204)：31-RX_2B_OFFSET, 30-CSR_CLKGATE_BYP, 29-BYTE_SWAP, 28-26-RX_INFO_PRERESERVE, 7-BIG_ENDIAN, 6-TX_WB_DDONE, [5:4]-BT_SIZE, 3-RX_DMA_BUSY, 2-RX_DMA_EN, 1-TX_DMA_BUSY, 0-TX_DMA_EN
- `WDMA_RST_IDX` (0x208)：17-DRX_IDX1, 16-DRX_IDX0, 3-0-DTX_IDX3..0
- `WDMA_INT_STA_REC` (0x220)：31-RX_COHERENT, 30-RX_DLY_INT, 29-TX_COHERENT, 28-TX_DLY_INT, 17/16-RX_DONE_INT1/0, 3-0-TX_DONE_INT3..0
- `WDMA_INT_MSK` (0x228)：与 STA 位对应

### 3.6 中断处理

WED_HW_TX 模式下，WDMA 中断路径：

1. WDMA RX 完成 → `WDMA_INT_STA_REC` 触发
2. WED 内部中断 agent 捕获 → 通过 `WED_PCIE_INTS_TRIG` 转发到 PCIe
3. WiFi 驱动的 ISR hook (`WLAN_HOOK_ISR`) → `whnat_isr_handler()`
4. 读取 `WED_EX_INT_STA` → `wed_eint_handle()` 分发处理

---

## 4. WOE WiFi 接口

### 4.1 wifi_entry 结构

`woe_wifi.h:34-45` — `struct wifi_entry`：

```c
struct wifi_entry {
    void *cookie;              // WiFi 设备指针（匹配 key）
    unsigned char slot_id;     // PCIe 槽位
    unsigned int irq;          // 中断号
    unsigned int wpdma_base;   // WPDMA 寄存器基址（芯片相关）
    unsigned int tx_ring_num;  // TX ring 数量
    unsigned int tx_ring_len;  // TX ring 长度
    unsigned int tx_token_nums;// 硬件总 token 数
    unsigned int sw_tx_token_nums;// 软件保留 token 数
    unsigned int *int_mask;    // 中断掩码指针
    unsigned long base_addr;   // WiFi 寄存器基址
};
```

### 4.2 Token 管理

Token 是 WHNAT 的核心资源。每个 token 对应一个可发送的数据包。

- **硬件总 token**：`tx_token_nums`（如 2048）
- **软件保留**：`sw_tx_token_nums`（前 N 个给 WiFi 原生路径）
- **WED 使用**：`token_start = sw_tx_token_nums` 到 `token_end = tx_token_nums - 1`

`wed.c:898-899`：
```c
res->token_num = (whnat->wifi.tx_token_nums - whnat->wifi.sw_tx_token_nums);
res->token_start = whnat->wifi.sw_tx_token_nums;
res->token_end = (whnat->wifi.tx_token_nums - 1);
```

### 4.3 WPDMA 基址

`woe_hif.h:95-96` — 默认 WPDMA 基址：
- WPDMA0：`0x20004000`
- WPDMA1：`0x20104000`

各芯片头文件中通过 `WPDMA_OFFSET` 定义偏移：
- MT7615：`0x4000`
- MT7915/7916/7981/7986：`0xD7000`

### 4.4 Ring 配置

每个 TX ring 使用 `WIFI_RING_OFFSET = 0x10` 间隔：

```
WED_TX0_CTRL0 → WIFI_TX_RING0_BASE  (偏移 0x00)
WED_TX0_CTRL1 → WIFI_TX_RING0_CNT   (偏移 0x04)
WED_TX0_CTRL2 → WIFI_TX_RING0_CIDX  (偏移 0x08)
WED_TX0_CTRL3 → WIFI_TX_RING0_DIDX  (偏移 0x0C)
WED_TX1_CTRL0 → WIFI_TX_RING1_BASE  (偏移 0x10)
...
```

芯片通过头文件定义 WiFi 侧寄存器地址。例如 MT7986：
```c
#define WIFI_TX_RING0_BASE  WF_WFDMA_EXT_WRAP_CSR_PCI_BASE(WF_WFDMA_EXT_WRAP_CSR_WED_TX0_CTRL0_ADDR)
```

### 4.5 芯片差异

| 芯片 | WPDMA_OFFSET | DMA 基址 | MCU 中断基址 | 特点 |
|------|-------------|---------|-------------|------|
| MT7615 | 0x4000 | WPDMA (内置MAC) | MT_MCU_INT_EVENT | TXD_L 结构，P_IDX_LMAC |
| MT7915 | 0xD7000 | WF_WFDMA_HOST_DMA1 | MCU_DMA1 | TXD_L 结构，FMAC |
| MT7916 | 0xD7000 | WF_WFDMA_HOST_DMA0 | MCU_DMA0 | 同 7915 但 DMA0 |
| MT7981 | 0xD7000 | WF_WFDMA_HOST_DMA1 | MCU_DMA1 | 同 7915 |
| MT7986 | 0xD7000 | WF_WFDMA_HOST_DMA1 | MCU_DMA1 | 同 7915 |

所有芯片共用的 `wifi_card_fbuf_init()` 初始化首缓冲区（fbuf = TXD_L + CR4_TXP_MSDU_INFO），设置 TXD 为非 802.11 头的 HIF_CT 格式，TXP 的 token、buf_ptr 和 buf_num。

### 4.6 WiFi 侧回调函数

`woe_wifi.h:53-69` — WHNAT 依赖 WiFi 驱动导出的函数：

| 函数 | 功能 |
|------|------|
| `wifi_fbuf_init()` | 初始化首缓冲区（TXD + TXP） |
| `wifi_tx_tuple_add()` | 添加 TX tuple 到硬件 |
| `wifi_tx_tuple_reset()` | 清空 TX tuple |
| `wifi_hw_tx_allow()` | 检查是否允许 HW TX |
| `wifi_dma_cfg_wrapper()` | WiFi DMA 配置转换 |
| `wifi_chip_cr_mirror_set()` | 芯片侧 CR mirror 开关 |
| `wifi_chip_probe/remove()` | 芯片探测/移除 |
| `wifi_chip_id_get()` | 获取芯片 ID |
| `wifi_whnat_en_get/set()` | WHNAT 使能状态 |
| `wifi_ser_status()` | 获取 SER 状态 |
| `wifi_slot_get()` | 获取 PCIe slot |
| `wifi_wpdma_base_get()` | 获取 WPDMA 基址 |
| `wifi_get_hw_ctrl()` | 获取 HW 控制句柄 |

---

## 5. SER 恢复

### 5.1 SER 架构

`woe_ser.c` + `wed.h:131-171` — 完整实现。

`wed_ser_ctrl` 包含：
- **错误计数器**：`tx_dma_err_cnt`, `wdma_err_cnt`, `wpdma_idle_cnt`, `tx_bm_err_cnt`
- **SER 触发次数**：`tx_dma_ser_cnt`, `wdma_ser_cnt`, `wpdma_ser_cnt`, `tx_bm_ser_cnt`
- **状态快照**：`wed_ser_state`（包含 tx_dma_stat, tx0/tx1 mib/cidx/didx, wdma/wpdma stat, bm stat）
- **内核线程**：`ser_task`（周期 100ms）

### 5.2 SER 检测引擎

`woe_ser.c:38-57` — `wed_ser_check()`：

触发条件（必须同时满足）：
```c
wpdma_idle_cnt > 3   // WPDMA TX 驱动连续空闲 >3 次
tx_dma_err_cnt > 3   // TX DMA 连续错误 >3 次
wdma_err_cnt > 3     // WDMA 连续错误 >3 次
```

BM 错误单独判断：
```c
tx_bm_err_cnt > 3    // TX BM 错误（仅记录，不触发 SER）
```

### 5.3 各子系统错误判定

**WPDMA 错误** (`wed_ser_err_cnt_wpdma_update`)：
- 连续两次 `wpdma_stat == 0` 且 `tx0_mib`/`tx1_mib` 无变化 → `wpdma_idle_cnt++`

**TX DMA 错误** (`wed_ser_err_cnt_txdma_update`)：
- 连续两次 `tx_dma_stat == 0xF`（所有状态位挂起）且 MIB 无变化 → `tx_dma_err_cnt++`
- 连续两次 `tx_dma_stat == 0` 且 MIB 无变化但 `cidx != didx` → `tx_dma_err_cnt++`

**WDMA 错误** (`wed_ser_err_cnt_wdma_update`)：
- 连续两次 `wdma_stat == 0x8` 或 `0x5` 且 MIB 无变化 → `wdma_err_cnt++`

**BM 错误** (`wed_ser_err_cnt_bm_update`)：
- `bm_tx_stat == 0` 且 `txfree_to_bm_mib`/`txbm_to_wdma_mib` 无变化
- 如果启用了 `WED_WDMA_RECYCLE`，还需检查 recycle_mib 差值不超阈值

### 5.4 SER 触发和恢复

**触发** (`whnat_hal_ser_trigger`)：
- 写 `WIFI_MCU_INT_EVENT` 寄存器 → 触发 WiFi MCU SER 中断
- 写值：`WIFI_TRIGGER_SER`（= `MCU_INT_SER_TRIGGER_FROM_HOST`）

**状态读取** (`whnat_hal_ser_update`)：
- 读取 19 个寄存器快照：TX DMA stat/mib/cidx/didx(6), WDMA stat/mib/recycle(6), WPDMA stat/mib(4), BM stat/mib(3)

**WiFi SER 状态机的 WHNAT 响应** (`whnat_ser_handler`)：

| SER 阶段 | WHNAT 动作 |
|---------|-----------|
| `STOP_IDLE` | 关闭 CR mirror、关闭扩展中断、关闭 WDMA 中断 |
| `STOP_IDLE_DONE` | 恢复全部中断 agent |
| `STOP_PDMA0` | 清空 TX tuple → `wed_ring_reset` → 先尝试 `WHNAT_RESET_IDX_ONLY`，失败则 `WHNAT_RESET_IDX_MODULE` |
| `RESET_PDMA0` | 默认无操作 |

### 5.5 芯片 SER 寄存器差异

| 芯片 | MCU 中断事件 | SER 触发值 |
|------|------------|-----------|
| MT7615 | `MT_MCU_INT_EVENT` | `MCU_INT_SER_TRIGGER_FROM_HOST` |
| MT7915/7981/7986 | `WF_WFDMA_MCU_DMA1_PCI_BASE(HOST2MCU_SW_INT_SET_ADDR)` | 同上 |
| MT7916 | `WF_WFDMA_MCU_DMA0_PCI_BASE(HOST2MCU_SW_INT_SET_ADDR)` | 同上 |

---

## 6. procfs 接口

`woe_proc.c` 完整实现。procfs 根目录：`/proc/whnat_ctrl/`

### 6.1 全局入口

```
/proc/whnat_ctrl/
├── tracer/          — CPU 总线追踪器
└── whnat0/
    ├── stat         — 日志级别 + SER 触发
    ├── cr           — 寄存器直接读写
    ├── cfg          — 配置转储（只读）
    ├── tx           — TX 路径信息（只读）
    ├── rx           — RX 路径信息（只读）
    ├── ctrl         — 运行时控制（读写）
    ├── wed          — WED 调试接口
    └── wdma         — WDMA 调试接口
```

### 6.2 各入口详解

**stat**（读写）：
- read：显示日志级别说明
- write：
  - `echo 0-3 > stat`：设置日志级别（OFF/ERR/INF/LOU）
  - `echo 10 > stat`：触发 SER
  - `echo 11 > stat`：转储 SER 状态

**cr**（读写）：
- read：显示 WED/WDMA/WIFI 基址
- write：`echo [0:WED|1:WDMA|2:WIFI] [0:READ|1:WRITE] [ADDR] {VALUE} > cr`
- 实现：通过 `cr_map_list[]` 查找地址映射，调用 `whnat_hal_cr_handle()`

**cfg**（只读）：
- 转储完整配置（约 80 个寄存器）：WED_BASIC → TX_BUF → PCI_HOST → WPDMA → WDMA → WPDMA_TX → WPDMA_RX

**tx**（只读）：
- 转储 TX 路径寄存器：WED TX ring/WPDMA TX ring/WiFi TX ring/WDMA RX ring

**rx**（只读）：
- 转储 RX 路径寄存器：WED RX ring/WPDMA RX ring/WiFi RX ring

**ctrl**（读写）：
- read：显示 HW_TX_EN 和 CR_MIRROR_EN 状态
- write：
  - `echo 0 [0|1] > ctrl`：HW_TX_EN 开关
  - `echo 1 [0|1] > ctrl`：CR_MIRROR_EN 开关

**wed**（读写）：
- `echo 0 > wed`：TX ring 基本信息
- `echo 1 > wed`：TX buffer 基本信息
- `echo 2 [tkid] > wed`：指定 token 详细信息
- `echo 3 [ringid] [idx] > wed`：指定 ring 单元格
- `echo 4 [ringid] [idx] > wed`：ring 原始数据
- `echo 5 > wed`：调试信息（~30 个调试寄存器）
- `echo 6 > wed`：动态释放 token（DYNAMIC_BM）
- `echo 7 > wed`：动态分配 token（DYNAMIC_BM）
- `echo 8 > wed`：空闲 token 计数
- `echo 9 > wed`：TX 复位（仅索引）
- `echo 10 > wed`：RX 复位（仅索引）

**wdma**（读写）：
- `echo 0 > wdma`：WDMA 基本信息
- `echo 1 [ringid] [idx] > wdma`：RX ring 原始数据

**tracer**（读写）：
- `echo 0 [0|1] > tracer`：使能/禁用 CPU 追踪
- `echo 1 [addr] > tracer`：设置监视地址
- `echo 2 [mask] > tracer`：设置监视掩码

---

## 7. 硬件 Workaround

`woe_basic.h:55-72` — 三个 workaround 开关：

### 7.1 128 对齐 (`CFG_WORK_AROUND_128_ALIGN = 1`)

- **问题**：硬件要求某些 DMA 操作按 128 字节对齐
- **影响**：始终启用（`should not enable since hw fixed` 注释表明此 HW bug 已修复但 workaround 仍激活）
- **代码路径**：无直接代码引用，通过宏 `WED_WORK_AROUND_128_ALIGN` 条件编译

### 7.2 中断轮询 (`CFG_WORK_AROUND_INT_POLL = 0`)

- **问题**：早期硬件 PCIe 中断可能丢失
- **解决**：强制使用轮询模式
  ```c
  // woe_hw.c:1445
  value = (PCIE_POLL_MODE_ALWAYS << WED_PCIE_INT_CTRL_FLD_POLL_EN);
  WHNAT_IO_WRITE32(wed, WED_PCIE_INT_CTRL, value);
  ```
- **状态**：已禁用（`should not enable since hw fixed`）

### 7.3 WDMA 空闲返回 (`CFG_WORK_AROUND_WDMA_RETURN_IDLE = 0`)

- **问题**：WDMA RX 驱动无法返回空闲状态
- **解决**：设置 `WED_WDMA_GLO_CFG_FLD_FSM_RETURN_IDLE` 强制 FSM 回归
  ```c
  // woe_hw.c:511-527
  value |= (1 << WED_WDMA_GLO_CFG_FLD_FSM_RETURN_IDLE);
  // ... 等待 busy 清除 ...
  value &= ~(1 << WED_WDMA_GLO_CFG_FLD_FSM_RETURN_IDLE);
  ```
- **状态**：已禁用（`should not enable since hw fixed`）

---

## 8. 配置开关

`woe_basic.h:36-53` — 6 个配置开关，通过条件编译生成对应的 `WED_*` 宏。

### 8.1 INTER_AGENT (`CFG_INTER_AGENT_SUPPORT = 1`)

- **作用**：中断 agent 总开关。为 0 时所有其他功能禁用。
- **宏**：`WED_INTER_AGENT_SUPPORT`

### 8.2 TX / RX (`CFG_TX_SUPPORT = 1, CFG_RX_SUPPORT = 1`)

- **TX**：使能 WED TX 路径（WiFi → Ethernet）
  - 宏：`WED_TX_SUPPORT`（需 INTER_AGENT）
  - 控制：WED_GLO_CFG TX_DMA_EN、WED_WPDMA TX_DRV_EN、TX ring 初始化
- **RX**：使能 WED RX 路径（Ethernet → WiFi）
  - 宏：`WED_RX_SUPPORT`（需 INTER_AGENT）
  - 控制：WED_GLO_CFG RX_DMA_EN、WED_WPDMA RX_DRV_EN、RX ring 同步

### 8.3 CR_MIRROR (`CFG_CR_MIRROR_SUPPORT = 1`)

- **作用**：PCIe 配置空间镜像，允许 WED 直接访问 WiFi 芯片寄存器
- **宏**：`WED_CR_MIRROR_SUPPORT`（需 INTER_AGENT + TX + RX）
- **实现**：
  - `PCIE0_MAP`/`PCIE1_MAP` 寄存器设置 REMAP_EN 和 addr_remap
  - 将 WPDMA 基址的低 20 位映射到 PCIe 地址空间
  - `cr_map_list[]` 维护 WiFi CR ↔ WHNAT CR 映射表

### 8.4 HW_TX (`CFG_HW_TX_SUPPORT = 1`)

- **作用**：使能硬件 TX buffer management（预分配 token 池 + WDMA RX 加速）
- **宏**：`WED_HW_TX_SUPPORT`（需 INTER_AGENT + TX + RX）
- **核心行为**：
  - `wed_token_buf_init()`：预分配 token pool（SKB + TXD + fbuf）
  - `wdma_ring_init()`：初始化 WDMA RX ring
  - `whnat_hal_bfm_init()`：配置 TX BM 硬件寄存器
  - `wifi_tx_tuple_add()` → 直接写入硬件 TX ring

### 8.5 DYNAMIC_BM (`CFG_DYNAMIC_BM_SUPPORT = 0`)

- **作用**：动态 buffer management — 根据负载自动扩展/缩减 token 池
- **宏**：`WED_DYNAMIC_BM_SUPPORT`（需 INTER_AGENT + TX + RX + HW_TX）
- **机制**：
  - 初始：`wed_token_cnt = 1152`
  - 低水位中断 → tasklet 分配 128 个新 token
  - 高水位中断 → tasklet 释放 128 个 token
  - `whnat_hal_bfm_update()` 更新 TX BM 硬件寄存器
- **状态**：当前未启用

### 8.6 WDMA_RECYCLE (`CFG_WDMA_RECYCLE = 0`)

- **作用**：WDMA 描述符回收和动态 DMAD 管理
- **宏**：`WED_WDMA_RECYCLE`（需 INTER_AGENT + TX + RX + HW_TX）
- **功能**：
  - 设置 `WED_WDMA_RX0/1_THRES_CFG` 阈值
  - 使能 `DYNAMIC_DMAD_RECYCLE` + `DYNAMIC_SKIP_DMAD_PREPARE`
- **状态**：当前未启用

---

## 9. 与有线 HNAT 的交互

### 9.1 whnat_txdmad 描述符中的扩展信息

`wed.h:66-82` — `struct whnat_txdmad`（小端）：

```c
Word 0: sdp0           — 首缓冲区物理地址（fbuf = TXD + TXP）
Word 1:
  [31:16] sdlen1       — 数据包长度
  [17]    last1        — 最后一帧标志（=1）
  [16]    burst        — burst 标志（=0）
  [15:2]  sdl0         — 首缓冲区长度（=fd_len, 128）
  [1]     last0        — 首缓冲区最后一帧（=0）
  [0]     ddone        — DMA 完成标志（初始 =0）
Word 2: sdp1           — 数据包物理地址
Word 3:
  [31:16] winfo        — WiFi 信息（iblk2w 扩展块）
  [15:0]  rsv          — 保留（某些芯片用作 wdmaid 或索引）
```

### 9.2 winfo / winfo_pao

`txdma->winfo`（bit[31:16] of Word 3）是从 WiFi 芯片传给 WED 的扩展信息。它可能来源于：
- WiFi TX 描述符中的 `iblk2w` 字段（Info Block to WED）
- 用于有线 HNAT（PPE/FOE）查找结果的上下文传递

### 9.3 wdmaid

某些芯片在 `rsv` 字段（bit[15:0] of Word 3）中存储 wdmaid，但当前代码中已注释掉：
```c
// wed.c:439-445
/*for test only*/
{
    unsigned int i;
    struct whnat_txdmad *txd;
    for (i = 0; i < res->token_num; i++) {
        txd = res->des_buf.alloc_va+(i*res->dmad_len);
        /*in some client chip this field may be used.*/
        /*txd->rsv = i;*/
    }
}
```

### 9.4 数据流向

```
WiFi 芯片 (CR4/FW)
    │
    │ 1. WiFi 发送 TX 完成中断
    │ 2. WED_WPDMA 驱动读取 TXD，提取 winfo
    ▼
WED (硬件)
    │
    │ 3. 生成 whnat_txdmad 描述符（含 winfo）
    │ 4. 写入 WED TX DMA ring
    ▼
WDMA (硬件)
    │
    │ 5. 硬件 DMA 将数据写入内存
    ▼
有线 HNAT (PPE/FOE)
    │
    │ 6. 从 winfo 获取流上下文
    │ 7. 执行 NAT/转发决策
    ▼
Ethernet MAC
```

在 HW_TX 模式下，流程简化为：
1. WiFi 驱动调用 `wifi_tx_tuple_add()` 直接将数据写入 WED_WPDMA TX ring
2. WED 硬件通过 TX BM 自动管理 token 回收和 WDMA 转发
3. 无需 CPU 参与数据搬运

---

## 10. 故障诊断

### 10.1 Token 耗尽

**症状**：TX 停止，`WED_TX_BM_STS` 中 FREE_NUM 持续为 0

**诊断**：
```bash
cat /proc/whnat_ctrl/whnat0/tx          # 检查 TX 路径状态
echo 8 > /proc/whnat_ctrl/whnat0/wed    # 空闲 token 计数
echo 5 > /proc/whnat_ctrl/whnat0/wed    # 查看 TX_BM_VB_FREE 位图
```

**原因**：
- Token 未被正确释放（WiFi 芯片未发 TX 完成）
- `tx_token_nums` 配置过小
- SW 保留 token 过多（`sw_tx_token_nums`）

**修复**：
- 触发 SER 恢复：`echo 10 > /proc/whnat_ctrl/whnat0/stat`
- 手动释放 token pool：`echo 6 > /proc/whnat_ctrl/whnat0/wed`（DYNAMIC_BM 模式）

### 10.2 DMA 挂死

**症状**：`WED_GLO_CFG` 中 TX_DMA_BUSY 或 RX_DMA_BUSY 持续置位

**诊断**：
```bash
echo 0 > /proc/whnat_ctrl/whnat0/wed    # 查看 WED 状态
```

检查 `WED_ST` 的 TX_ST 字段和 `WED_WPDMA_ST` / `WED_WDMA_ST`：
- `tx_dma_stat == 0xF`：TX DMA 全部状态位挂起
- `wdma_stat == 0x8` 或 `0x5`：WDMA 卡在特定状态

**原因**：
- AXI 总线响应错误 → 检查 `WED_EX_INT_STA` 中 TX_DMA_W_RESP_ERR / R_RESP_ERR
- WDMA burst size 不匹配 → 检查 `WED_WDMA_GLO_CFG` WDMA_BT_SIZE
- 128 对齐问题（早期硬件）

**修复**：
- 复位 TX 路径：`echo 9 > /proc/whnat_ctrl/whnat0/wed`
- 复位 RX 路径：`echo 10 > /proc/whnat_ctrl/whnat0/wed`
- 全量复位：SER 恢复流程

### 10.3 SER 触发条件

**自动触发**（内核线程，100ms 周期）：
同时满足以下三个条件：
1. WPDMA TX 驱动连续 3 次检查空闲（MIB 无变化）
2. TX DMA 连续 3 次错误（状态 0xF 且 MIB 无变化，或状态 0 但 cidx≠didx）
3. WDMA 连续 3 次错误（状态 0x8/0x5 且 MIB 无变化）

**手动触发**：
```bash
echo 10 > /proc/whnat_ctrl/whnat0/stat
```

**BM 专属错误**（不触发 SER，仅记录）：
- `bm_tx_stat == 0` 同时 `txfree_to_bm_mib` 和 `txbm_to_wdma_mib` 无变化

### 10.4 扩展中断错误码

从 `WED_EX_INT_STA` 读取（`wed_eint_handle` 处理）：

| 位 | 错误 | 说明 |
|----|------|------|
| 0 | TF_LEN_ERR | TX free 通知长度错误 |
| 1 | TF_TKID_WO_PYLD | Token 释放无对应载荷 |
| 4 | TF_TKID_TITO_INVLD | Token ID 无效 |
| 8/9 | TX_FBUF_LTH/HTH | TX buffer 低/高水位 |
| 12/13 | RX_FBUF_LTH/HTH | RX buffer 低/高水位 |
| 16/17 | RX_DRV_R/W_RESP_ERR | RX 驱动 AXI 读/写响应错误 |
| 18 | RX_DRV_COHERENT | RX 驱动 Coherent 事件 |
| 19 | RX_DRV_INTI_WDMA_ENABLE | RX 驱动初始化 WDMA |
| 20 | RX_DRV_BM_DMAD_COHERENT | RX buffer DMAD Coherent |
| 21/22 | TX_DMA_R/W_RESP_ERR | TX DMA AXI 读/写响应错误 |
| 24 | RX_DRV_DMA_RECYCLE | RX 驱动 DMA 回收（仅 WDMA_RECYCLE） |

### 10.5 调试检查清单

1. **基础连通性**：
   ```bash
   cat /proc/whnat_ctrl/whnat0/stat   # Cookie 存在？
   cat /proc/whnat_ctrl/whnat0/cfg    # 寄存器配置是否正常？
   ```

2. **Ring 状态**：
   ```bash
   cat /proc/whnat_ctrl/whnat0/tx     # TX ring BASE/CNT/CIDX/DIDX
   cat /proc/whnat_ctrl/whnat0/rx     # RX ring 状态
   ```

3. **Token 状态**：
   ```bash
   echo 1 > /proc/whnat_ctrl/whnat0/wed  # Token 池基本信息
   echo 8 > /proc/whnat_ctrl/whnat0/wed  # 空闲 token 计数
   ```

4. **中断状态**：
   ```bash
   echo 5 > /proc/whnat_ctrl/whnat0/wed  # WED_IRQ_MON, INT_STA/MSK
   ```

5. **SER 状态**：
   ```bash
   echo 11 > /proc/whnat_ctrl/whnat0/stat  # 完整 SER dump
   ```

6. **性能计数器**：
   ```bash
   cat /proc/whnat_ctrl/whnat0/tx | grep MIB  # TX0/TX1 MIB
   ```

---

## 附录 A：源文件清单

| 文件 | 行数 | 职责 |
|------|------|------|
| `woe.h` | 92 | 总入口：whnat_ctrl, whnat_entry |
| `woe_basic.h` | 188 | 基础定义：DMA buf/cb, ring, 日志, 配置开关 |
| `woe_basic.c` | 132 | DMA 分配/释放, 日志, hex dump |
| `woe_wifi.h` | 72 | WiFi 接口：wifi_entry, 回调声明 |
| `woe_hw.h` | 107 | 硬件抽象层：hal_* 函数声明 |
| `woe_hw.c` | 1503 | 硬件操作：DMA控制, 复位, 中断, SER, PCIe, BM |
| `woe_hif.h` | 98 | HIF 层：CPU Tracer, PCIe Mirror |
| `woe_hif.c` | 141 | HIF 初始化和退出 |
| `wed.h` | 238 | WED 核心：entry, token_info, txdmad, SER |
| `wed.c` | 1101 | WED 驱动：ring/token 管理, 中断处理, procfs |
| `wed_def.h` | 514 | WED 寄存器完整定义 |
| `wdma.h` | 236 | WDMA 定义：entry, RXD, 寄存器 |
| `wdma.c` | 301 | WDMA 驱动：ring 管理, procfs |
| `woe_proc.c` | 820 | procfs 接口：6 个入口 |
| `woe_ser.c` | 321 | SER 恢复：检测线程, 错误计数, 状态机 |
| `woe_client_jedi.h` | 50 | Jedi 客户端定义 |
| `woe_client_jedi.c` | 20 | Jedi 客户端（空实现，骨架） |
| `woe_mt7615.h` | 104 | MT7615 芯片适配 |
| `woe_mt7915.h` | 101 | MT7915 芯片适配 |
| `woe_mt7916.h` | 97 | MT7916 芯片适配 |
| `woe_mt7981.h` | 97 | MT7981 芯片适配 |
| `woe_mt7986.h` | 97 | MT7986 芯片适配 |
| `Makefile` | 26 | 构建规则（模块名 mt_whnat） |

## 附录 B：缩写对照

| 缩写 | 全称 | 说明 |
|------|------|------|
| WHNAT | WiFi Hardware NAT | 无线硬件 NAT 加速 |
| WED | WiFi Ethernet Dispatcher | 调度器（WiFi↔Ethernet 数据面） |
| WOE | WiFi Offload Engine | 卸载引擎（WHNAT 的别名） |
| WDMA | WiFi DMA | WiFi 侧 DMA 引擎 |
| WPDMA | WiFi Packet DMA | WiFi 包 DMA（PCIe 侧） |
| BM | Buffer Management | 缓冲区管理（TX token 池） |
| SER | System Error Recovery | 系统错误恢复 |
| HIF | Host Interface | 主机接口（PCIe） |
| TXD | Transmit Descriptor | 发送描述符 |
| TXP | Transmit Packet info | 发送包信息（CR4 用） |
| TKID | Token ID | Token 标识符 |
| MIB | Management Information Base | 硬件计数器 |
| CR | Control Register | 控制寄存器 |
| FSM | Finite State Machine | 有限状态机 |
| CTX | CPU Transmit index | CPU 发送索引 |
| DTX | DMA Transmit index | DMA 发送索引 |
| CRX | CPU Receive index | CPU 接收索引 |
| DRX | DMA Receive index | DMA 接收索引 |

---

## 11. HNAT ↔ WHNAT hook 接口约定

### 11.1 EXPORT_SYMBOL 钩子表（9 个，非 _GPL）

HNAT 通过 9 个全局函数指针与闭源 WiFi 驱动（`mt_wifi.ko` / `mtk_warp.ko`）交互，全部使用 `EXPORT_SYMBOL`（**非** `_GPL`）。这是闭源 `mt_wifi.ko` 能加载 GPL 内核模块的根本原因——若任何 upstream commit 将这批 EXPORT 改成 `_GPL`，闭源模块立刻 modpost taint，加载被拒绝。

声明位于 `hnat.c:33-54`，赋值位于 `hnat.c:651-676`（`hnat_enable_hook()` 中）：

```c
EXPORT_SYMBOL(ra_sw_nat_hook_rx);
EXPORT_SYMBOL(ra_sw_nat_hook_tx);
EXPORT_SYMBOL(ra_sw_nat_clear_bind_entries);
EXPORT_SYMBOL(ppe_del_entry_by_mac);
EXPORT_SYMBOL(hnat_get_wdma_tx_port);
EXPORT_SYMBOL(hnat_get_wdma_rx_port);
EXPORT_SYMBOL(ppe_dev_register_hook);
EXPORT_SYMBOL(ppe_dev_unregister_hook);
EXPORT_SYMBOL(hnat_set_wdma_pse_port_state);
```

| 全局指针 | 签名 | 由谁赋值 | 由谁调用 |
|---|---|---|---|
| `ra_sw_nat_hook_rx` | `int (*)(struct sk_buff *)` | → `mtk_sw_nat_hook_rx` | mtk_eth_soc rx path / WED RX 注入点 |
| `ra_sw_nat_hook_tx` | `int (*)(struct sk_buff *, int gmac_no)` | → `mtk_sw_nat_hook_tx` | `wifi_tx_tuple_add()`（`warp_platform/warp_mtk.c:133`）|
| `ppe_dev_register_hook` | `void (*)(struct net_device *)` | → `mtk_ppe_dev_register_hook` | WiFi 接口 up（`RT_MOD_HNAT_REG()`）|
| `ppe_dev_unregister_hook` | 同上签名 | → `mtk_ppe_dev_unregister_hook` | 接口 down |
| `ra_sw_nat_clear_bind_entries` | `void (*)(void)` | → `foe_clear_all_bind_entries` | SER / 错误恢复 |
| `ppe_del_entry_by_mac` | `int (*)(unsigned char *mac)` | → `entry_delete_by_mac` | WiFi 驱动侧主动删除 FOE 条目（`mgmt_entrytb.c:4181` 受 `PD_GET_WHNAT_ENABLE` 门控；`ap_cfg.c:29580/29629` 在 STA 离开时调用） |
| `hnat_get_wdma_tx_port` / `_rx_port` | `int (*)(u32 wdma_idx)` | → `mtk_get_wdma_{tx,rx}_port` | WARP 平台层取 PSE 端口号 |
| `hnat_set_wdma_pse_port_state` | `int (*)(u32 wdma_idx, bool up)` | → `mtk_set_wdma_pse_port_state` | WARP up/down WDMA 时 |

**约束**：拉上游 patch 时需优先核对这 9 个符号仍为 `EXPORT_SYMBOL`（非 `_GPL`），任何改动都会破坏闭源 WiFi 栈兼容性。

> **WHNAT 门控是两侧独立的（源码引用 + 交叉依赖）**：
>
> **HNAT 驱动侧** — `IS_WHNAT(dev)` 宏（`hnat.h:1182-1184`）：
> ```c
> #define IS_WHNAT(dev) ((hnat_priv->data->whnat && \
>     (get_wifi_hook_if_index_from_dev(dev) != 0)) ? 1 : 0)
> ```
> 两个条件：
>   (a) `hnat_priv->data->whnat` — 来自 platform data（`hnat_data_v5` 中 `whnat = true`，匹配 DTS `compatible = "mtk-hnat_v5"`）。在 `hnat_probe()` → `hnat_parse_dt()` 中从 DTS 匹配决定。V3/V2 平台为 true，V1 为 false。
>   (b) `get_wifi_hook_if_index_from_dev(dev)` — 定义在 `hnat.h:1186-1190`，查 `wifi_hook_if[]` 表（全局数组，`hnat_nf_hook.c:94-97` 定义）。该表由 `ppe_dev_register_hook()`（赋值于 `hnat_enable_hook()`，`hnat.c:661`）在 WiFi 接口 up 时通过 `RT_MOD_HNAT_REG()` 填充。**接口未注册前此函数返回 0 → IS_WHNAT=false** — 这是 第11.2节 循环依赖缺陷的根因。
>
> **WiFi 驱动侧** — `PD_GET_WHNAT_ENABLE()` 宏（`physical_device_api.h:550-551`）：
> ```c
> #ifdef WHNAT_SUPPORT  // <-- Kconfig CONFIG_WHNAT_SUPPORT，模块参数
> #define PD_GET_WHNAT_ENABLE(_ph_dev) \
>     (((struct physical_device *)_ph_dev)->whnat_en)
> #define PD_SET_WHNAT_ENABLE(_ph_dev, _value) \
>     (((struct physical_device *)_ph_dev)->whnat_en = _value)
> #endif
> ```
> 编译条件：`#ifdef WHNAT_SUPPORT` — Kconfig 的 `CONFIG_WHNAT_SUPPORT=m`（模块）。不定义此宏时 `PD_GET_WHNAT_ENABLE` 不存在，调用点必须也在 `#ifdef WHNAT_SUPPORT` 内（所有 20+ 调用点都是如此）。
>
> `ph_dev->whnat_en` 的**设置路径**（谁设了这个标志）：
>   - `warp_proxy.c:93`：`return PD_GET_WHNAT_ENABLE(ad->physical_dev);` — 读
>   - `warp_proxy.c:607`：`if (!PD_GET_WHNAT_ENABLE(ad->physical_dev)) goto err;` — 跳过 WARP init
>   - 设置点不在 warp_proxy.c 中，而在 **mt_wifi 驱动初始化序列**中：`mt7992_init()` → `physical_device_create()` → `mt7992_chipCap_init()` 设 `whnat_en`（受 WOCPU 固件加载成功、warp_proxy init 成功、WHNAT_SUPPORT 编译条件三重门控）
>   - 具体设置点的正向追踪路径：`mt7992_init()` (mt7992.c:13478) → `mt7992_chipCap_init()` (mt7992.c:11490) → `chip_cap->asic_caps` 包含 `fASIC_CAP_WHNAT` → 硬件初始化成功后 `ph_dev->whnat_en = true`。若 WOCPU 固件加载失败或 warp_proxy init 失败，此标志保持 false。
>   - 关联 SER 恢复：SER L1 恢复后如果 WOCPU 重启失败，`whnat_en` 可能被清 false → HW 加速不回切。排查时需 `cat /proc/warp_ctrl/warp0/stat` 确认状态。
>
> **两侧的耦合点**：
>   - `warp_proxy.c` 是跨驱动注册接口。WiFi 驱动通过 `warp_register_client()` 向 warp 驱动注册，warp 驱动向 HNAT 驱动提供 `ra_sw_nat_hook_rx` 等函数指针。WHNAT 使能 = 整条注册链全部正常。
>   - **三个独立标志位**：`ph_dev->whnat_en`（WiFi 侧 per-adapter） ≠ `hnat_priv->data->whnat`（HNAT 侧 platform data） ≠ `IS_WHNAT(dev)` 的运行时结果（前两者的 and + 接口索引）。排查时需分别验证：
>     * WiFi 侧：`iwpriv ra0 show driverinfo` 查看 `whnat_en` 值
>     * HNAT 侧 DTS：`cat /proc/device-tree/hnat/mtketh-ppe-num` 确认 ppe_num=3
>     * IS_WHNAT 运行时：`cat /proc/mtkhnat/foe_dump` 看 entry.winfo 是否为全 0（全 0 = IS_WHNAT 缺陷命中）
>   - 任一环节失败（WOCPU 固件加载失败 → whnat_en=false，或 ethsysrst probe 时序错位 → IS_WHNAT false，或 `hnat_enable_hook()` 未调用 → 9 个 hook 全为 NULL），吞吐从硬件线速回退到 CPU 软件 NAT（~200 Mbps）。

### 11.2 IS_WHNAT 循环依赖缺陷

```c
#define IS_WHNAT(dev) (hnat_priv->data->whnat &&
                       get_wifi_hook_if_index_from_dev(dev) != 0)
```

`get_wifi_hook_if_index_from_dev()` 只查 `wifi_hook_if[]` 表，该表由 `ppe_dev_register_hook()` 填充。**WiFi 接口未注册前 `IS_WHNAT()==false`**，此时代码路径：

1. `skb_to_hnat_info()` 走"非 WHNAT"分支，直接把 `bfib1.state = BIND`（一阶段直接 BIND）——而 wcid/bssid 等 WiFi 元数据尚未写入。
2. 之后 WiFi 驱动即使再调 `ra_sw_nat_hook_tx()`（WHNAT 阶段 B），因 state 已经是 BIND，`mtk_sw_nat_hook_tx()` 直接返回——**wcid/bssid/ringidx/wdma_id 永远不会写入 PPE**。
3. 表现：HNAT 命中但 WiFi 收不到正确帧 / 转发到错误 STA。

**定位线索**：`cat /proc/mtkhnat/foe_dump` 查看 `entry.winfo` 是否全 0。若全 0 且 flow 已 BIND，即为本缺陷。

### 11.3 WHNAT BIND 两阶段时序

**阶段 A（首包，`skb_to_hnat_info()`，`hnat_nf_hook.c:1549`）**：
```c
whnat = IS_WHNAT(dev);
if (whnat && is_hnat_pre_filled(foe)) return 0;  // 第二次进入直接放行
if (foe->state != UNBIND) return 0;

// 填 5-tuple / smac / dmac ...
if (!whnat):
    bfib1.ttl = 1; bfib1.state = BIND;           // 非 WHNAT：直接 BIND
else:
    act_dp |= UDF_HNAT_PRE_FILLED;                 // WHNAT：只标"预填充"
```

**阶段 B（WiFi 发包时，`mtk_sw_nat_hook_tx()`，`hnat_nf_hook.c:2244-2573`）**：
```c
spin_lock(&hnat_priv->entry_lock);
entry.smac_{hi,lo} = swab(eth->h_source);          // 1. 更新 smac
entry.winfo.bssid = skb_hnat_bss_id(skb);           // 2. 写 winfo / dp / rxid / PAO
entry.winfo.wcid  = skb_hnat_wc_id(skb);
entry.iblk2.dp    = gmac_no;
entry.bfib1.ttl   = 1;
entry.bfib1.state = BIND;                           // 3. TTL=1 + BIND
act_dp &= ~UDF_HNAT_PRE_FILLED;                     //    清预填充标记
wmb();
memcpy(hw_entry, &entry, sizeof(...));               // 4. 一次性写回 PPE 表项
spin_unlock(...);
```

### 11.4 已知风险（4 类）

1. **NULL hook 风险**：`hnat_disable_hook()` 把指针置 NULL 不通知 WiFi，调用者未判空导致空指针解引用。
2. **接口热插拔残留**：`unregister` 不清 `ext_if[]` 条目，只置 `dev=NULL`；再次 up 复用旧 entry，`dev_hold/_put` 须严格配对。
3. **模块加载顺序**：HNAT probe 末尾才 `hnat_enable_hook()`；若 WiFi 已先 up，`RT_MOD_HNAT_REG()` 因 hook 为 NULL 而 no-op，必须 `iwpriv ra0 set hw_nat_register=1` 手动补注册。
4. **`IS_WHNAT` 误判**：见 11.2 节，WiFi 启动时序的已知缺陷。

---

## 12. WED proc 字段表路径分歧

旧版 WHNAT 与新版 WARP 各自挂载一套 proc，路径不同：

| 版本 | proc 根路径 | 状态 |
|------|------------|------|
| 旧版 WHNAT | `/proc/whnat_ctrl/whnat0/ctrl` | 已注释（Makefile 停用） |
| 新版 WARP | `/proc/warp_ctrl/warp{N}/ctrl` | **当前生效** |

当前固件使用新版 WARP 路径 `/proc/warp_ctrl/warp{0,1,2}/`。KB05 第 6 节和第 10 节中引用 `/proc/whnat_ctrl/whnat0/` 的所有调试命令，在现行固件中均应替换为 `/proc/warp_ctrl/warp0/`。各子节点（wed/wdma/ctrl/cr/stat/tx/rx/tracer）的功能含义完全相同，仅 mount 点不同。

---

## 13. iwpriv Debug 三段语法

WiFi 驱动的 Debug 系统由 `cmm_info.c` 实现，32 个 Category：

| Cat | 名称 | Cat | 名称 | Cat | 名称 |
|-----|------|-----|------|-----|------|
| 0 | MISC | 1 | INIT | 2 | HW |
| 3 | FW | 4 | HIF | 7 | RA |
| 8 | AP | 9 | CLIENT | 10 | TX |
| 11 | RX | 12 | CFG | 13 | MLME |
| 14 | PROTO | 15 | SEC | 16 | PS |
| 20 | TOKEN | 22 | BF | 24 | MLO |
| 28 | CFG80211 | | | | |

**三段语法**：

```bash
# 语法 1：设置模块级别（模块4 TX, 级别10 DEBUG）
iwpriv ra0 set Debug=4:10

# 语法 2：设置模块子模块级别（模块4 TX, 子模块11 RX, 级别5 DEBUG）
iwpriv ra0 set Debug=4:11:5

# 语法 3：查询可用模块列表
iwpriv ra0 set Debug=?
iwpriv ra0 set Debug=3:10:?      # 查询指定模块下的子模块
```

**常用子模块**（节选）：
- TX/1 TMAC、TX/2 TXOP、TX/6 DATA、TX/8 WMM
- RX/1 FRAG_RX、RX/4 AMPDU、RX/9 RXINFO
- MLME/1 WTBL、MLME/6 AUTH、MLME/7 ASSOC
- SEC/5 SAE、SEC/16 WPA
- FW/11 DBGINFO
- TOKEN/1 INFO

**全局控制**：
```bash
iwpriv ra0 set Debug=3              # 全局 INFO
iwpriv ra0 set DebugCat=<hex>       # 全局 Category 掩码
iwpriv ra0 set DebugOption=<mask>   # 增强打印（cat/iface/thread/func+line）
```

**调试检查清单**（v8.1 现场用）：

| 问题 | 命令 |
|---|---|
| 模块是否加载 | `lsmod \| grep -E 'mt_wifi\|warp\|hnat'` |
| 接口/驱动信息 | `iwpriv ra0 show driverinfo` |
| STA 关联 / RSSI | `iwpriv ra0 show stainfo` |
| 当前信道/BW/DFS | `iwpriv ra0 show channelinfo` |
| 安全参数 | `iwpriv ra0 show secinfo` |
| 硬件 STA 表 | `iwpriv ra0 show wtbl` |
| WFDMA ring | `iwpriv ra0 show wfdma_dump` |
| WED 工作 | `cat /proc/warp_ctrl/warp0/wed` |
| HNAT 流表 | `cat /proc/mtkhnat/foe_dump` |
| 提高日志 | `iwpriv ra0 set Debug=4` |
| 关 HW 卸载排查 | `echo 0 0 > /proc/warp_ctrl/warp0/ctrl`（关 HW_TX_EN）|

> 来源：REREAD_03 第 4 节（HNAT hook）、第 2 节（WED proc 路径分歧）、第 6.2 节（iwpriv Debug 三段语法）

---
## 修改记录


## 交叉引用

| 文档 | 关联内容 |
|------|---------|
| 0504-HNAT有线侧深度架构 | HNAT 数据路径、PPE FOE 格式、skb_to_hnat_info 调用链（WHNAT 与 HNAT 共享 PPE 硬件） |
| 0515-卸载架构深度科普 | 卸载架构整体视图、WED 与 WHNAT 的协作边界（MT7992 不在 WHNAT 支持列表） |
| 0516-WED硬件架构 | WED DMA 引擎、woe_main 与 WED 的交互、warp_proc 诊断接口 |

> **2026-07-07 第一次修正**：第11.1节 EXPORT_SYMBOL 数量订正（8→9 个，遗漏 `ppe_del_entry_by_mac`，hnat.c:45-46）；声明行号范围修正（hnat.c:33-51→hnat.c:33-54）。第11节 末尾增加 Note 说明 WHNAT 门控是两侧独立机制（HNAT 侧 IS_WHNAT + WiFi 侧 PD_GET_WHNAT_ENABLE）。源码依据：hnat.c:33-54（9 个 EXPORT_SYMBOL）、hnat.h:1182-1184（IS_WHNAT 定义）、physical_device_api.h:550（PD_GET_WHNAT_ENABLE 定义）。
>
> **2026-07-07 第二次修正**：EXPORT_SYMBOL 代码块补全第 9 个 `ppe_del_entry_by_mac`（之前只加了表格，漏了上方代码块）；`ppe_del_entry_by_mac` 表格补充隐藏调用依赖（`mgmt_entrytb.c:4181` 受 `PD_GET_WHNAT_ENABLE` 门控、`ap_cfg.c:29580/29629` STA 离开时调用）；跨文档引用从"0501/0508/0514"订正为"0514-OS集成与协议深度.md:766/1589"。
>
> **2026-07-07 第三次修正**：WHNAT 门控 Note 重写——从引用其他文档改为直接列出 8 个主要门控点的源码路径（`physical_device_api.h:550` 定义、`mt_data.c:488-508` RX 路径、`warp_proxy.c:607/690` init 门控、`cmm_profile.c:265` profile 加载、`cmm_fw_uni_cmd.c:4514` FW 命令、`mgmt_entrytb.c:4181` FOE 删除、`ap_cfg.c:29580/29629` STA 离开、`ap_data.c:180` AP 数据路径），附完整宏定义和条件逻辑。知识库文章不自引用其他文档，所有依赖指向源码。
>
> **2026-07-07 第四次修正**：WHNAT 门控 Note 再次补全——增加编译条件依赖（`#ifdef WHNAT_SUPPORT` 否则宏不存在）；增加 `ph_dev->whnat_en` 设置路径（`mt7992_init`→`mt7992_chipCap_init`→WOCPU 固件加载→SER 恢复后不回切的关联排查）；增加三个独立标志位的排查方法（`iwpriv ra0 show driverinfo` 读 whnat_en、`/proc/device-tree/hnat/mtketh-ppe-num` 读 ppe_num、`/proc/mtkhnat/foe_dump` 读 winfo 的 IS_WHNAT 缺陷检查）；补充 `get_wifi_hook_if_index_from_dev` 函数定义位置（hnat.h:1186-1190）和 `wifi_hook_if[]` 表填充机制。
>
> **2026-07-07 第五次修正**：文档开头添加重要声明——MT7992(0x7992) 不在 `whnat_support_list`（`woe_main.c:49`）中，WHNAT 在 TL-7DR7230 v2 上不工作。读者应排查 WED 路径（`cat /proc/warp_ctrl/warp0/stat`）而非 WHNAT。源码依据：`woe_main.c:49`（whnat_support_list 定义，仅 7615/7915/7986/7906/7981）。
