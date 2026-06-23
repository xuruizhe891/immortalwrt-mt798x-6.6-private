# WARP 驱动精读

> 日期：2026-06-23
> 来源：代码阅读计划-24模块总览 第二层 2.5
> 文件：package/mtk/drivers/warp/

## 1. 文件结构概览

### 1.1 独立包 (`package/mtk/drivers/warp/`)

| 文件 | 行数 | 职责 |
|---|---|---|
| `Makefile` | 74 | OpenWrt 内核包定义，输出 `mtk_warp.ko`，autoload 优先级 60 |
| `config.in` | 61 | Kconfig 配置项：WARP_VERSION、WARP_CHIPSET、WED_HW_RRO_SUPPORT 等 |
| `src/Makefile` | 175 | 内核模块编译规则，按 WARP_VERSION 选择 reg_v1/v2/v3/v3_1/v3_2 目录 |
| `src/warp_main.c` | 1781 | 模块入口，platform driver 注册/注销，WiFi chip probe/remove |
| `src/warp_proc.c` | 1971 | procfs 接口 `/proc/warp_ctrl/` 完整实现 |
| `src/wed.c` | 1836 | WED 核心：TX/RX ring 初始化/退出/reset/proc |
| `src/wed.h` | 472 | WED 数据结构定义（wed_entry、wed_res_ctrl、wed_ser_ctrl 等） |
| `src/warp.h` | 283 | WARP 核心头文件，warp_entry/warp_ctrl 结构和导出 API |
| `src/warp_wifi.h` | 247 | WiFi 接口定义（wifi_hw、wifi_ops、wlan_tx_info 等） |
| `src/warp_wifi.c` | 127 | WiFi 接口实现 |
| `src/warp_bm.h` | 122 | Buffer Manager 数据结构和接口声明 |
| `src/warp_tx_bm.c` | 923 | TX Buffer Manager：buffer 池管理、动态扩展/收缩 |
| `src/warp_tx_bm_v2.c` | 250 | TX BM v2（V3+ 使用） |
| `src/warp_rx_bm.c` | 1040 | RX Buffer Manager |
| `src/warp_rx_tkid.c` | 112 | RX Token ID 管理（V3_2 使用） |
| `src/warp_rx_tkid.h` | 23 | RX TKID 头文件 |
| `src/warp_rx_page_bm.c` | 317 | RX Page Buffer Manager：MSDU page 池管理 |
| `src/warp_bus.c` | 143 | 总线初始化，CPU tracer |
| `src/warp_bus.h` | 79 | 总线数据结构 |
| `src/warp_ser.c` | 389 | SER (System Error Recovery) 监控线程 |
| `src/warp_utility.c` | 326 | 工具函数 |
| `src/warp_utility.h` | 248 | 工具函数声明和 DMA buf 结构 |
| `src/warp_cfg.h` | 195 | 编译配置：按 WARP_VERSION 启用功能宏 |
| `src/warp_info.h` | 47 | warp_info 结构（ring 信息查询） |
| `src/warp_hw.h` | 280 | 硬件操作接口声明 |
| `src/warp_platform.h` | 31 | 平台抽象层头文件 |
| `src/warp_platform/warp_mtk.c` | 227 | MTK 平台特定代码（DTS 匹配、HNAT 交互） |
| `src/warp_platform/warp_mtk.h` | 45 | MTK 平台定义（DTS compatible、HNAT hook） |
| `src/wdma.c` | 508 | WDMA 驱动实现 |
| `src/wdma.h` | 128 | WDMA 数据结构和接口声明 |
| `src/warp_dbg.c` | 110 | 调试支持 |
| `src/warp_dbg.h` | 24 | 调试头文件 |
| `src/warp_muldf.c` | 49 | Multi-DF helper |
| `src/warp_muldf.h` | 87 | Multi-DF 头文件 |
| `src/warp_meminfo_list.h` | 378 | 内存泄漏调试链表 |
| `src/warp_link_list.h` | 173 | 通用链表工具 |
| `src/tools/bin2h.c` | - | 固件二进制转 C 头文件工具 |

### 1.2 MCU 子系统 (`src/mcu/`)

| 文件 | 行数 | 职责 |
|---|---|---|
| `warp_fwdl.c` | 548 | 固件下载（MCU mode + host mode） |
| `warp_fwdl.h` | 88 | fwdl 数据结构和 ops |
| `warp_ccif.c` | 189 | AP↔WO CCIF 总线驱动（CPU 间通信） |
| `warp_ccif.h` | 37 | CCIF ring 结构 |
| `warp_cmd.c` | 98 | 命令分发（sanity check + 路由到 rsp/evt） |
| `warp_cmd.h` | 102 | 命令头格式、flag 宏、STA_REC 枚举 |
| `warp_evt.c` | 305 | 事件处理（handler 注册/注销/通知） |
| `warp_evt.h` | 58 | 事件 handler 类型和队列结构 |
| `warp_msg.c` | 833 | 消息机制（kthread + 消息队列 + 同步/异步） |
| `warp_msg.h` | 141 | 消息数据结构（warp_msg_ctrl、warp_msg_cmd） |
| `warp_wo.c` | 31 | WOCPU 入口（静态 wo 实例 + ops 注册） |
| `warp_wo.h` | 91 | woif_entry、woif_bus 结构 |
| `warp_woif.c` | 774 | WO 接口主逻辑（bus ring、固件下载、事件注册、异常处理） |
| `warp_woif.h` | 281 | WO 命令/事件/状态枚举 + WiFi 结构体定义 |
| `warp_woctrl.c` | 480 | WO 状态机（DISABLE/ENABLE/GATING/HALT/SER_RESET） |
| `warp_woctrl.h` | 34 | WO 控制状态结构 |

### 1.3 寄存器定义 (`src/regs/`)

按 WARP_VERSION 选择不同版本目录：
- `reg_v1/` — MT7622（WARP V1）
- `reg_v2/` — MT7986/MT7981/MT7915/MT7916（WARP V2）
- `reg_v3/` — MT7988（WARP V3）
- `reg_v3_1/` — MT7987（WARP V3.1）
- `reg_v3_2/` — MT6988（WARP V3.2）
- `coda/` — 共用寄存器定义

**总计约 17,061 行源代码**（不含 regs 目录）。

---

## 2. WARP 架构概览

### 2.1 WARP 是什么

WARP (WiFi Offload ARP/Router Processor) 是 MediaTek 的 WiFi 硬件加速器驱动框架，它将 WiFi 数据通路的 TX/RX 路径从 CPU 卸载到专用硬件引擎。WARP 是整个 offload 框架的顶层抽象，内部包含三个核心硬件子系统：

```
          ┌─────────────────────────────────────────────┐
          │              WARP (mtk_warp.ko)              │
          │                                             │
  CPU ────┤  ┌─────────┐  ┌─────────┐  ┌───────────┐  │
          │  │  WED    │  │  WDMA   │  │  WOCPU    │  │
  Ethernet┤  │(WiFi    │  │(WiFi    │  │(WO MCU +  │  │
   PPE   ─┤  │ Ethernet│←→│ DMA     │←→│ RRO engine│  │── WiFi Chip
  HNAT   ─┤  │ Device) │  │ Engine) │  │ firmware) │  │  (MT7992)
          │  └─────────┘  └─────────┘  └───────────┘  │
          │       ↕            ↕             ↕        │
          │   TX/RX Ring    DMA Ring     CCIF Bus     │
          │   Buffer Mgr    WDMA Port    Fw Download  │
          └─────────────────────────────────────────────┘
```

### 2.2 在数据通路中的位置

**TX 方向**（Ethernet → WiFi）：
1. 数据包从 GMAC/PPE 进入
2. HNAT (`ra_sw_nat_hook_tx`) 在 skb 中标记 WDMA ID、Ring ID、WCID、BSSID
3. WED TX Path：WED 硬件从 WPDMA TX Ring 读取描述符
4. WED Buffer Manager 提供 TX buffer token（预分配的 skb + descriptor）
5. WDMA 将数据 DMA 到 WiFi 芯片的 TX ring
6. WiFi 芯片发送

**RX 方向**（WiFi → Ethernet）：
1. WiFi 芯片接收数据，放入 WFDMA RX Ring
2. WED RX Path：WED 硬件从 WPDMA RX Ring 读取
3. RX BM (Buffer Manager) 提供预分配的 RX buffer
4. RRO (Rx Reorder) 引擎（WOCPU 固件）进行重排序
5. 数据包通过 WDMA 传送到 PSE (Packet Switching Engine)
6. PPE/HNAT 转发到 Ethernet

### 2.3 与 WED/PPE/HNAT 的关系

- **WED (WiFi Ethernet Device)**：WARP 的核心子组件，管理 TX/RX DMA ring 和 buffer pool。WED 是 platform device，通过 DTS 匹配 `mediatek,wed0/wed1/wed2`
- **WDMA (WiFi DMA)**：WED 与 WiFi 芯片之间的 DMA 引擎，管理 TX/RX DMA ring
- **PPE (Packet Processor Engine)**：SoC 内部的包处理引擎，WARP 通过 `wdma_pse_port_config_state()` 配置 WDMA 的 PSE 端口状态
- **HNAT (Hardware NAT)**：通过 `ra_sw_nat_hook_tx` 钩子与 WARP 交互。`wifi_tx_tuple_add()` 在 TX 路径中调用 HNAT hook，将 WiFi 元组信息（WDMA ID, Ring ID, WCID, BSSID）写入 skb 的 FOE (Forwarding Engine) 区域

### 2.4 支持的芯片列表

```c
static const u32 warp_support_list[] = {
    0x6639,   // MT6639
    0x7615,   // MT7615
    0x7915,   // MT7915
    0x7986,   // MT7986
    0x7981,   // MT7981
    0x7906,   // MT7906
    0x7902,   // MT7902 (Bellwether)
    0x7990,   // MT7990 (Eagle)
    0x7991,   // MT7991
    0x7992,   // MT7992 (Kite) ← 本设备 WiFi 芯片
    0x799a,   // MT799A
    0x7993,   // MT7993 (Griffin NIC)
    0x799b,   // MT799B
    0x80f0,   // MT80F0 (Blackhawk A0)
    0x80f1,   // MT80F1
    0         // sentinel
};
```

**MT7992 (Kite)** 在支持列表中。MT7988 SoC 对应 WARP_VERSION=3。

---

## 3. wed.c 核心代码

### 3.1 WED 初始化

`wed_init()` (line 1230) 是 WED 条目的主初始化函数：

```c
int wed_init(struct platform_device *pdev, u8 idx, struct wed_entry *wed)
{
    // 1. 获取 platform resource（IORESOURCE_MEM + IRQ）
    res = platform_get_resource(pdev, IORESOURCE_MEM, TO_RES_IDX(idx));
    irq = platform_get_irq(pdev, TO_RES_IDX(idx));
    
    // 2. ioremap 寄存器地址空间
    base_addr = (unsigned long)devm_ioremap(&pdev->dev, res->start, ...);
    wed->base_addr = base_addr;
    wed->pdev = pdev;
    wed->irq = irq;
    
    // 3. 初始化硬件能力（warp_conf_hwcap）
    warp_conf_hwcap(wed);
    
    // 4. 分配并初始化 ring（TX ring + RX ring）
    wed_ring_init(wed);
    
    // 5. RRO 初始化（仅 V2+）
    warp_wed_rro_init(wed);
    
    // 6. 动态 TXBM tasklet 注册
    regist_dl_dybm_task(wed);
    
    // 7. SER (System Error Recovery) 初始化
    wed_ser_init(wed);
}
```

**ring 初始化层次**：
- `wed_ring_init()` → `wed_tx_ring_init()` + `wed_rx_ring_init()`（按版本）
- TX ring：为每个 WiFi TX ring 分配 DMA 描述符，从 WiFi 驱动获取硬件 ring 参数
- RX ring（V2.0 RRO）：支持 RRO data ring、RRO page ring、RRO ind_cmd ring、RRO 3.1 ring

### 3.2 DMA 配置

**TX DMA 描述符** (`warp_txdmad`，4 DW)：
```
DW0: sdp0  — first buffer 物理地址低 32 位
DW1: ctrl  — SD_LEN0[29:16] | LAST_SEC0[30] | DMA_DONE[31]
DW2: sdp1  — packet 数据物理地址低 32 位
DW3: info  — 64bit 模式下存放 SDP0_H 和 SDP1_H
```

`wed_fdesc_init()` (line 1158) 填充 TX 描述符：
- 设置 ctrl 字段（SD_LEN0、LAST_SEC0、DMA_DONE）
- 设置 sdp0（first descriptor PA）、sdp1（packet PA）
- 64bit 模式额外设置高位地址
- 调用 `wifi->ops->fbuf_init()` 或 `fbuf_v1_init()` 初始化 first buffer

**RX DMA 描述符** (`warp_rxdmad`，4 DW)：
```
DW0: sdp0  — packet buffer 物理地址
DW1: sdl0  — SDL0[13:0] | TO_HOST[8]
DW2: token — token ID
DW3: info  — 额外信息
```

**Buffer Manager 描述符** (`warp_bm_txdmad` / `warp_bm_rxdmad`，2 DW)：
```
DW0: sdp0  — packet 物理地址低 32 位
DW1: token — 64bit 模式存放高位地址，否则存放 token_id
```

**TKID 描述符** (`warp_tkid_rxdmad`，2 DW)：
```
DW0: sdp0
DW1: sdp0_h[14:0] | source[15] | tkid[31:16]
```

### 3.3 中断处理

WED 的中断处理主要由 `warp_ser.c` 中的 SER (System Error Recovery) 线程负责。SER 线程周期性监控 WED 各模块状态：

**SER 监控模块**（`wed_ser_moudle_busy_cnt`）：
- TX 侧：WED_TX_DMA、WED_WDMA_RX_DRV、WDMA_RX、WED_TX_BM、WED_WPDMA_TX_DRV、WED_RX_DRV (tx free done)、PAO
- RX 侧：WED_WPDMA_RX_D_DRV、WED_RX_RRO_DATA_3_1_DRV、WED_RX_RRO、WED_RX_RRO_QM、WED_RX_RRO_DRV、WED_RX_ROUTE_QM、WDMA_TX、WDMA_TX_DRV、WED_RX_DMA、WED_RX_BM、WED_RX_PAGE_BM

**SER 触发条件**：
- TX DMA 错误计数超阈值
- WDMA 错误
- TX BM 错误
- WPDMA idle 超时
- WO (WOCPU) 无响应（心跳检测）

### 3.4 Reset 流程

`wed_proc_handle()` 中 reset 相关命令：
- `WED_PROC_TX_RESET` (9) / `WED_PROC_RX_RESET` (10)：调用 `warp_reset_hw(wed, WARP_RESET_IDX_ONLY)`

**WOCPU Reset** (`warp_woctrl.c`)：
状态机驱动的 reset 流程，WO 状态包括：
```
WO_STATE_UNDEFINED → WO_STATE_INIT → WO_STATE_ENABLE
                                      ↓
                               WO_STATE_GATING (省电)
                                      ↓
                               WO_STATE_HALT → reset_wocpu() → 重新 fwdl
                                      ↓
                               WO_STATE_SER_RESET (SER 恢复)
                                      ↓
                               WO_STATE_WF_RESET (WiFi 全复位)
```

`warp_woctrl_reset_wocpu()` (line 226)：
1. 通过 DTS `mediatek,wocpu_dlm` 获取 reset control
2. `reset_control_assert()` → 等待 assert 完成
3. `reset_control_deassert()` → 释放 reset
4. `warp_fwdl_clear()` 清除 fwdl 状态

---

## 4. Buffer Manager

### 4.1 TX Buffer Manager (warp_tx_bm.c)

TX BM 管理 WiFi TX 路径的预分配 buffer 池，核心是 **token 机制**：
- 每个 token 对应一个预分配的 skb + descriptor + first buffer
- WiFi 驱动通过 token ID 快速获取 buffer，无需实时分配

**初始化参数** (`wed_txbm_init()`, line 819)：
```c
res->tkn_max_grp = 0x40;    // 64 groups, 8192 tokens
res->bm_grp_sz   = 0x80;    // 128 packets per group
res->tkn_grp_sz  = 0x80;    // 128 token per group
res->bm_max_grp  = MAX_GROUP_SIZE; // 256 groups, 32768 packets (V2+)
```

**Buffer 组织**（链表 + group）：
```
grp_head (活跃组)
  ├── group[0] (128 pkts, token 0~127)
  ├── group[1] (128 pkts, token 128~255)
  └── ...
budget_head (备用组)
  ├── group[N] (等待加入活跃)
  └── ...
```

**动态 BM (Dynamic Buffer Manager)**：
- `WED_DYNAMIC_TXBM_SUPPORT`（仅 V2 启用）
- 水位线机制：BM 低水位 → `buf_alloc_task` 从 budget 扩展；BM 高水位 → `buf_free_task` 回收到 budget
- Tasklet 驱动：`tbuf_alloc_task`、`tbuf_free_task`、`tkn_alloc_task`、`tbudge_refill_task`、`tbudge_release_task`
- 扩展/收缩以 group 为单位（128 packets）
- budget 上限 `budget_limit`，低于 `budget_refill_watermark` 时触发 refill

**分配/回收**：
- `grp_info_alloc()`：分配 group 内的 packet info（skb + DMA map + descriptor）
- `grp_info_free()`：释放（dma_unmap + page_frag_free）
- `grp_buf_init()`：初始化每个 packet 的 first descriptor
- `bm_buf_extend()`：从 budget_head 移到 grp_head
- `bm_buf_reduce()`：从 grp_head 移到 budget_head

### 4.2 RX Token ID (warp_rx_tkid.c)

RX TKID 管理 RX 路径的 token ID 描述符池（V3.2 使用）：

```c
int wed_rx_tkid_init(struct wed_entry *wed, struct wifi_hw *hw)
{
    rx_tkid->tkn_grp_sz = 0x80;    // 128 token per group
    rx_tkid->token_num = hw->hw_rx_token_num;
    rx_tkid->ring_len = rx_tkid->token_num;
    rx_tkid->rxd_len = sizeof(struct warp_tkid_rxdmad);
    
    // 分配 DMA 描述符 fifo ring
    wed_rx_tkid_desc_init(wed, rx_tkid);
}
```

**TKID 描述符** (`warp_tkid_rxdmad`)：
- `sdp0`：packet 物理地址低 32 位
- `sdp0_h`：高 15 位
- `source`：1 bit 标记来源
- `tkid`：16 bit token ID

`wed_rx_tkid_free_buf()` 用于释放指定 TKID 的 buffer（目前是 TODO，预留 BMU API）。

### 4.3 RX Page Buffer Manager (warp_rx_page_bm.c)

RX Page BM 管理 RX 路径的 MSDU page buffer 池（V3+ 使用）：

```c
int wed_rx_page_bm_init(struct wed_entry *wed, struct wifi_hw *hw)
{
    bm->ring_len = 65536;          // ring 长度
    bm->page_num = 8192;           // 实际分配 page 数
    bm->rx_page_size = 0x80;       // 128 bytes per page
    bm->rxd_len = sizeof(struct warp_bm_rxdmad);
    
    // 分配 DMA ring + page frag 池
    wed_rx_page_bm_ring_init(wed, bm);
}
```

**Page hash 查找**：
- `wed_page_hash_search()` 通过物理地址查找对应的 page 虚拟地址
- 使用 127 bucket 的 hash 表（`WED_MSDU_PAGE_HASH_SIZE`）
- 仅在 `WED_RX_HW_RRO_3_0_DBG` 模式下启用
- Hash 函数：对物理地址字节求和 + 偏移，mod 127

**DMA CB 初始化** (`wed_rx_page_bm_dma_cb_init`)：
- 使用 `page_frag_alloc()` 分配 page
- `dma_map_single(DMA_FROM_DEVICE)` 映射
- 填充 `warp_bm_rxdmad` 描述符（sdp0 + token）
- 仅对 `idx < page_num` 的 entry 分配实际 page

---

## 5. MCU 子系统

### 5.1 固件下载 (warp_fwdl.c)

固件下载支持两种模式（通过 `IS_WO_HOST_MODE` 宏选择）：

**MCU Mode**（WOCPU 模式，本设备使用）：
1. `warp_fwdl_ctrl_init_mcu_mode()`：通过 DTS 获取 3 个 region
   - `region[0]`：WO EMI（`mediatek,wocpu_emi`）— 主内存
   - `region[1]`：WO ILM（`mediatek,wocpu_ilm`）— 指令内存
   - `region[2]`：WO DATA（`mediatek,wocpu_data`）— 数据内存
   - `boot_setting`：WO BOOT（`mediatek,wocpu_boot`）— 启动配置

2. `warp_fw_init()`：从 `/lib/firmware/` 加载固件
   - 文件名格式：`{chip_name}_WOCPU{idx}_RAM_CODE_release.bin`
   - V2.0：`{full_chip_name}_WOCPU{idx}_...`
   - V3+：`{chip_name[2:]}_WOCPU{idx}_...`（去掉 "mt" 前缀）
   - 支持嵌入式固件回退（`CONFIG_WARP_WO_EMBEDDED_LOAD`）

3. `warp_fwdl_mcu_mode()`：解析固件 tailer
   - 从固件尾部读取 common tailer（36 字节）：chip_id、eco_ver、num_of_region、ram_ver、build_date
   - 每个区域 tailer（40 字节）：decomp_crc、decomp_size、target_addr、download_size、feature_set
   - 按 target_addr 匹配 region，`memcpy` 固件数据到 ioremap 区域
   - 支持共享 region（`shared` 属性，只下载一次）

4. `warp_fwdl_ready_check_mcu_mode()`：
   - 轮询 `WED_DUMMY_CR_FWDL` 寄存器直到清零（超时 3 秒）
   - 释放固件内存、unmap region

**Host Mode**（KO 模式，WiFi 驱动内嵌 WO）：
- 不需要固件下载，通过 completion 机制与 WiFi 驱动同步
- `wo_host_exist` 全局指针判断是否为 host mode

### 5.2 CPU 间通信 (warp_ccif.c)

CCIF (Chip-to-Chip Interface) 是 AP 与 WOCPU 之间的通信总线：

**CCIF Ring**：
- TX Ring（AP→WO）：channel 0，DNUM 0-3（base/cnt/cidx/didx）
- RX Ring（WO→AP）：channel 1，DNUM 4-7
- RX Exception Channel：channel 7（WO 异常通知）

**初始化** (`ccif_init`)：
1. 通过 DTS `mediatek,ap2woccif` 获取寄存器地址和 IRQ
2. `of_iomap()` 映射寄存器
3. `request_irq()` 注册 ISR（`ccif_wo_isr`）
4. `warp_ccif_isr_ctrl(ccif, true)` 使能中断

**通信流程**：
- AP→WO：`woif_bus_tx()` → 填充 TX ring → `bus->kickout()`
- WO→AP：IRQ → `bus_rx_task` tasklet → 读取 RX ring → `warp_cmd_process_wo_ring()`

### 5.3 命令发送 (warp_cmd.c)

命令系统使用统一的 header 格式 (`warp_cmd_header`，4 DW)：
```
DW0: ver[7:0] | cmd_id[15:8] | length[31:16]
DW1: uni_id[15:0] | flag[31:16]
DW2: status
DW3: reserved[20 bytes]
```

**Flag 定义**：
- `WARP_CMD_FLAG_RSP` (bit 0)：是响应
- `WARP_CMD_FLAG_NEED_RSP` (bit 1)：需要响应
- `WARP_CMD_FLAG_FROM_TO_WO` (bit 2)：host↔WO 通信

**命令分发** (`warp_cmd_process_msg`)：
1. KO mode：`WARP_CMD_FLAG_IS_FROM_TO_WO` → `warp_cmd_process_wo_ring()`
2. 非 WO 命令：按 `cmd_id` switch（目前只有 `WARP_CMD_A` 占位）
3. 响应处理：`warp_msg_handle_rsp()`

**WO 命令处理** (`warp_cmd_process_wo_ring`)：
- Sanity check（ver=0, length 匹配）
- 如果是 RSP → `warp_msg_handle_rsp()`
- 如果是 EVT → `warp_evt_handle_event()`

### 5.4 事件处理 (warp_evt.c)

事件处理系统允许模块注册 handler 来接收 WOCPU 发送的事件：

**Handler 队列**：
- 每个 (module_id, wed_idx) 对应一个 `warp_evt_hdlr_queue`
- 队列中的 handler node 包含：evt_id、evt_handler 函数指针、user_data
- 链表实现，spinlock 保护

**注册/注销**：
- `register_wo_event_handler(wed_idx, evt_id, func, user_data)` — EXPORT_SYMBOL
- `unregister_wo_event_handler(wed_idx, evt_id, func, user_data)` — EXPORT_SYMBOL

**事件分发** (`warp_evt_handle_event`)：
1. 从命令 header 提取 cmd_id（作为 evt_id）和 uni_id
2. 获取对应 module_id=MODULE_ID_WO 的 handler 队列
3. 遍历队列，对每个匹配 evt_id 的 node 调用 `evt_handler()`
4. 使用 `spin_trylock` 避免长时间持锁

### 5.5 WOCPU 管理

#### 5.5.1 warp_wo.c — WO 入口
- 静态 `wo_entry` 实例
- `wed_wo_ops_register()` — 注册 WO 操作回调（EXPORT_SYMBOL）
- `wed_wo_init()` — 返回 WO 实例指针

#### 5.5.2 warp_woif.c — WO 接口主逻辑

**初始化** (`woif_init`, line 734)：
1. `woif_bus_init()` — 初始化 CCIF bus + TX/RX ring
2. `warp_fwdl()` — 固件下载
3. 如果 fwdl 成功 → `warp_woctrl_init_state()` (WO_STATE_ENABLE)
4. 如果 fwdl 已完成 → `warp_woctrl_enter_state(WO_STATE_ENABLE)`
5. `wo_proc_init()` / `wo_exep_proc_init()` — procfs
6. `wo_log_event_register()` — 注册 LOG/PROFILING/RXCNT 事件 handler
7. `wo_exception_init()` — 初始化异常处理（32KB log buffer + DMA map）

**Bus TX** (`woif_bus_tx`, line 536)：
1. 获取 TX ring 资源 index
2. `dma_sync_single_for_cpu()` → `memcpy` 消息 → `dma_sync_single_for_device()`
3. 设置 DMA_DONE + LAST_SEC0
4. `warp_woif_bus_kickout()` + `bus->kickout()`

**Bus RX** (`bus_rx_task`, line 356)：
1. 检查 WO 异常（`bus->check_excpetion()`）
2. 如果异常：dump log → `wifi_chip_reset()` → 设置 `WO_STATE_WF_RESET`
3. 正常 RX：轮询 didx vs cidx
4. 检查 DMA_DONE → 提取消息 → `warp_cmd_process_wo_ring()`
5. ddone 检查失败 10 次 → 发送 `WO_CMD_CCIF_RING_DUMP` 获取 WO 端 ring dump

**事件 Handler**：
- `wo_log_handle()` — WO 日志输出
- `wo_profiling_handle()` — 延迟统计（total/rro/mod 三维度，6 级别）
- `wo_rxcnt_update_handle()` — RX 计数更新（调用 `wifi_chip_update_wo_rxcnt()`）

#### 5.5.3 warp_woctrl.c — WO 状态机

**状态转换**（`warp_woctrl_enter_state`）：

| 当前状态 → 目标状态 | DISABLE | ENABLE | GATING | HALT | SER_RESET |
|---|---|---|---|---|---|
| UNDEFINED | - | init_state | - | - | - |
| DISABLE | - | wakeup_wo | wakeup_wo | wakeup_wo | - |
| ENABLE | send_msg_wait_cr | - | send_msg_wait_cr | send_msg_wait_cr | send_msg_wait_rsp |
| GATING | wakeup_wo / enable→disable | wakeup_wo / send_msg_wait_rsp | - | enable→halt / wakeup_wo | - |
| SER_RESET | - | send_msg_wait_rsp | - | - | - |
| WF_RESET | enable→disable | - | - | - | - |

**通信方式**（WOCPU mode）：
- `warp_woctrl_kickout()`：设置 WED dummy CR → bus kickout → 轮询 CR done 值
- `warp_woctrl_send_msg_and_wait_cr()`：发送 `WO_CMD_CHANGE_STATE` → 轮询 `WED_DUMMY_CR_WO_STATUS`
- `warp_woctrl_send_msg_and_wait_rsp()`：发送命令 → 等待响应（completion 机制）

**HALT 流程**：
1. 转到 HALT 状态
2. `warp_woctrl_reset_wocpu()` — 通过 reset_control 硬件复位 WOCPU
3. `warp_fwdl_clear()` — 清除 fwdl 状态
4. 后续可通过 `warp_woctrl_exit_state(WO_STATE_HALT)` 重新下载固件

---

## 6. 平台集成

### 6.1 DTS compatible 匹配

`warp_mtk.c` 中定义 DTS 匹配表：

```c
const struct of_device_id warp_of_ids[][2] = {
    { { .compatible = WED0_DEV_NODE }, {} },  // mediatek,wed0
    { { .compatible = WED1_DEV_NODE }, {} },  // mediatek,wed1
    { { .compatible = WED2_DEV_NODE }, {} },  // mediatek,wed2
};
```

**DTS 格式分两种**（`CONFIG_WARP_NEW_DTS_FORMAT`）：
- 旧格式（V1/V2）：`mediatek,wed` / `mediatek,wed2` / `mediatek,wed3`
- 新格式（V3.1+）：`mediatek,wed0` / `mediatek,wed1` / `mediatek,wed2`

**V3 (MT7988) 使用旧格式**（`WED0_DEV_NODE = "mediatek,wed"`），因为 `CONFIG_WARP_NEW_DTS_FORMAT` 仅在 V3.1+ 定义。

**其他 DTS 节点**：
- `mediatek,wed-wdma` — WDMA 设备
- `mediatek,ap2woccif` — AP↔WO CCIF 通信
- `mediatek,wocpu_data` — WO 数据内存
- `mediatek,wocpu_boot` — WO 启动配置
- `mediatek,wocpu_emi` — WO EMI 内存
- `mediatek,wocpu_ilm` — WO 指令内存
- `mediatek,wocpu_dlm` — WO 下载内存（reset control）
- `mediatek,BUS_DBG` — CPU tracer（可选）

### 6.2 procfs 接口

procfs 根目录：`/proc/warp_ctrl/`

**目录结构**：
```
/proc/warp_ctrl/           (PROC_ROOT_DIR)
├── tracer                  (CPU tracer, CONFIG_WARP_CPU_TRACER)
├── conf                    (S/W 配置显示)
├── warp0/                  (每个 WARP 实例)
│   ├── warp                (基本信息)
│   ├── cfg                 (H/W 状态)
│   ├── cr                  (CR 读写: echo [0:WED|1:WDMA|2:WIFI|3:WOCPU] [0:READ|1:WRITE] [ADDR] {VALUE} > cr)
│   ├── ctrl                (控制: echo [0:HW_TX_EN] [0:FALSE|1:TRUE] > ctrl)
│   ├── stat                (状态统计)
│   ├── tx                  (TX 信息)
│   ├── rx                  (RX 信息)
│   ├── wed                 (WED 调试)
│   ├── wdma                (WDMA 调试)
│   ├── rxbm                (RX BM 调试)
│   ├── wo                  (WO 调试)
│   ├── wo_aee              (WO 异常 dump)
│   ├── pao                 (PAO 信息)
│   ├── rtqm                (Route QM 信息)
│   └── rro                 (RRO 信息)
├── warp1/                  (第二个 WARP 实例)
└── ...
```

**WED proc 命令列表** (`/proc/warp_ctrl/warp{N}/wed`)：

| 编号 | 命令 | 说明 |
|---|---|---|
| 0 | WED_PROC_TX_RING_BASIC | dump WED 基本信息 |
| 1 | WED_PROC_TX_BUF_BASIC | dump buffer 资源 |
| 2 | WED_PROC_TX_BUF_INFO | dump 每个 packet info [tkid] |
| 3 | WED_PROC_TX_RING_CELL | dump ring cell [ringid] [idx] |
| 4 | WED_PROC_TX_RING_RAW | dump ring raw 数据 |
| 5 | WED_PROC_DBG_INFO | dump 调试信息 |
| 6 | WED_PROC_TX_DYNAMIC_FREE | 动态释放 TX buffer |
| 7 | WED_PROC_TX_DYNAMIC_ALLOC | 动态分配 TX buffer |
| 8 | WED_PROC_TX_FREE_CNT | 获取 TX free count |
| 9 | WED_PROC_TX_RESET | TX reset |
| 10 | WED_PROC_RX_RESET | RX reset |
| 11 | WED_PROC_TX_DDR_PROF | TX DDR profiling |
| 12 | WED_PROC_RX_DDR_PROF | RX DDR profiling |
| 13 | WED_PROC_OFF_DDR_PROF | Offload DDR profiling |
| 14 | WED_PROC_TXBM_INFO | TXBM 统计（动态组/budget/watermark） |
| 15 | WED_PROC_RXBM_INFO | RXBM 统计 |
| 16 | WED_PROC_RX_DYNAMIC_FREE | 动态释放 RX buffer |
| 17 | WED_PROC_RX_DYNAMIC_ALLOC | 动态分配 RX buffer |
| 18 | WED_PROC_SER_ERR_CNT | SER 错误计数 |
| 19 | WED_PROC_PAO_WCID_STAT | PAO WCID 统计 [wcid] |
| 20 | WED_PROC_PAO_SET_WCID_STAT | 设置 PAO WCID [wcid] [amsdu_num] [amsdu_len] [vlan] [hdrt] |
| 21 | WED_PROC_MEM_INFO | 内存泄漏信息 |
| 22 | WED_PROC_RRO_SE_GET_PN | RRO SE 获取 PN [se_id] |

**WDMA proc 命令** (`/proc/warp_ctrl/warp{N}/wdma`)：
| 0 | WDMA_PROC_BASIC | 基本信息 |
| 1 | WDMA_PROC_RX_CELL | RX ring cell [ringid] [idx] |

**CR 读写** (`/proc/warp_ctrl/warp{N}/cr`)：
```
echo [0:WED|1:WDMA|2:WIFI|3:WOCPU] [0:READ|1:WRITE] [ADDR] {VALUE} > cr
```

**CTRL 控制** (`/proc/warp_ctrl/warp{N}/ctrl`)：
```
echo [0:HW_TX_EN] [0:FALSE|1:TRUE] > ctrl
```

### 6.3 与 WiFi 驱动的接口

WARP 通过 `wifi_ops` 函数指针表与 WiFi 驱动交互（`warp_wifi.h`）：

**关键 ops**：
- `fbuf_init(fbuf, pkt_pa, tkid)` — 初始化 first buffer（V2+）
- `fbuf_v1_init(fbuf, pkt_pa, tkid, src)` — 初始化 first buffer（V1）
- `token_rx_dmad_init(priv, pkt, size, va, pa)` — RX token DMAD 初始化，返回 token_id
- `token_rx_dmad_lookup(priv, tkn_rx_id, ...)` — 通过 token ID 查找 packet
- `txinfo_wrapper(tx_info, wlan_tx_info)` — 将 WiFi tx_info 转换为标准格式
- `rxinfo_wrapper(rx_info, wlan_rx_info)` — 将 WiFi rx_info 转换为标准格式
- `hw_tx_allow(tx_info)` — 判断是否允许硬件 TX
- `do_wifi_reset(priv)` — 执行 WiFi 复位
- `update_wo_rxcnt(priv, wo_rxcnt)` — 更新 WO RX 计数
- `hb_check_notify(priv)` — 心跳检查通知
- `set_attach(priv, enable)` — 设置 attach 状态

**WiFi → WARP 回调**（warp.h 导出）：
- `warp_alloc_client(chip_id, bus_type, wed_id, slot_id, dev)` — WiFi 驱动注册时调用
- `warp_register_client(hw, ops)` — 注册 ops
- `warp_wlan_tx(priv, tx_info)` — TX 路径回调
- `warp_wlan_rx(priv, rx_info)` — RX 路径回调
- `warp_reset_handler(priv, ser_status)` — SER 复位处理
- `warp_dma_handler(priv, dma_ctrl)` — DMA 控制处理
- `warp_isr_handler(priv)` — ISR 处理
- `warp_hb_chk_handler(priv, stop)` — 心跳检查

**WiFi 硬件能力** (`wifi_hw` 结构关键字段)：
- `hw_cap`：BIT(WIFI_HW_CAP_PAO) / BIT(WIFI_HW_CAP_RRO_3_0) / BIT(WIFI_HW_CAP_RRO_3_1)
- `tx_ring_num`、`rx_ring_num`、`rx_rro_data_ring_num` 等 ring 数量
- `txd_size`、`rxd_size`、`fbuf_size`、`tx_pkt_size`、`rx_pkt_size` — 描述符大小
- `tx_token_nums`、`hw_rx_token_num` — token 数量
- `mac_ver` — MAC 版本
- `hif_type` — HIF 类型
- `msi_enable` — MSI 中断使能
- `dbdc_mode` — DBDC 模式

### 6.4 与 HNAT 的交互

`warp_mtk.c` 中定义了三个 HNAT hook（通过 extern 引用）：
```c
extern int (*ra_sw_nat_hook_tx)(struct sk_buff *skb, int gmac_no);
extern int (*hnat_set_wdma_pse_port_state)(int wdma_idx, int up);
extern int (*hnat_get_wdma_rx_port)(int wdma_idx);
extern int (*hnat_get_wdma_tx_port)(int wdma_idx);
```

**TX 路径交互** (`wifi_tx_tuple_add`)：
1. 当 skb 的 FOE_AI == `HIT_UNBIND_RATE_REACH`（流量达到绑定阈值）
2. 将 WiFi 元组信息写入 skb head/tail 的 FOE 区域：
   - `FOE_WDMA_ID(skb)` = WED index
   - `FOE_RX_ID(skb)` = ring index
   - `FOE_WC_ID(skb)` = WCID
   - `FOE_BSS_ID(skb)` = BSSID
   - PAO 模式额外：`FOE_USR_INFO`、`FOE_TID`、`FOE_IS_FIXEDRATE`、`FOE_IS_PRIOR`、`FOE_IS_SP`、`FOE_HF`、`FOE_AMSDU`
3. 调用 `ra_sw_nat_hook_tx(skb, wdma_rx_port)` 完成 HNAT 绑定

**RX 路径交互** (`wifi_rx_tuple_add`)：
1. 从 rx_info 提取 PPE entry 和 CSRN
2. 在 skb 中设置 FOE_MAGIC_TAG（WED0/WED1/WED2）和 FOE_ENTRY_NUM

**PSE 端口控制** (`wdma_pse_port_config_state`)：
- 通过 `hnat_set_wdma_pse_port_state(wdma_idx, up_state)` 控制端口的 up/down

---

## 7. WARP vs WED 职责分工

| 维度 | WARP | WED |
|---|---|---|
| **层次** | 顶层框架，`mtk_warp.ko` 模块 | WARP 的子组件，`wed_entry` 结构 |
| **入口** | `warp_main.c` platform driver | `wed_init()` / `wed_exit()` |
| **职责** | 协调 WED + WDMA + WOCPU + WiFi | 管理 TX/RX DMA ring 和 buffer pool |
| **数据结构** | `warp_entry`（含 wifi/wdma/wed/woif/sw_conf） | `wed_entry`（含 res_ctrl/ser_ctrl/hw_cap） |
| **Buffer 管理** | 通过 WED 间接管理 | 直接管理 TX BM / RX BM / RX Page BM / RX TKID |
| **MCU 通信** | 通过 woif 子系统 | 不直接参与 |
| **procfs** | `/proc/warp_ctrl/warp{N}/` 顶层 | `/proc/warp_ctrl/warp{N}/wed` 子节点 |
| **DTS 匹配** | `warp_dev` platform driver | `mediatek,wed0/wed1/wed2` |
| **与 WiFi 关系** | 注册/注销 WiFi client | 通过 `wifi_ops` 调用 WiFi 回调 |
| **与 HNAT 关系** | 通过 `warp_mtk.c` 中的 hook | 不直接交互 |
| **SER** | 通过 WED SER ctrl | 直接运行 SER 监控线程 |

简言之：**WARP 是框架，WED 是引擎**。WARP 管理生命周期和组件协调，WED 管理数据通路的硬件资源。

---

## 8. MT7992 特定配置

### 8.1 芯片识别

MT7992 (codename "Kite") 在 `warp_support_list[]` 中，chip_id = `0x7992`。

### 8.2 WARP 版本

MT7988 SoC → `WARP_VERSION = 3`，`WARP_CHIPSET = mt7988`。

### 8.3 V3 编译配置 (warp_cfg.h)

```c
// CONFIG_WARP_V3 启用的功能：
#define CFG_WDMA_DUAL_RX_RING    1   // WDMA 双 RX ring
#define CFG_HIF_TXD_SUPPORT      1   // HIF TXD 支持
#define CFG_PAO_SUPPORT          1   // PAO (Packet Aggregation Offload)
#define CFG_RX_D_SUPPORT          1   // RX D 支持
#define CFG_RX_HW_RRO_2_0        1   // HW RRO 2.0
#define CFG_RX_HW_RRO_3_0        1   // HW RRO 3.0
#define CFG_RX_HW_RRO_3_0_DBG    0   // RRO 3.0 调试（关闭）
```

### 8.4 V3 编译对象文件 (src/Makefile)

```makefile
# WARP_VERSION = 3
OBJS += regs/reg_v3/warp_hw.o        # V3 硬件操作
OBJS += regs/reg_v3/warp_hw_ccif.o   # V3 CCIF 硬件
OBJS += regs/reg_v3/pao_hw.o         # PAO 硬件
OBJS += regs/reg_v3/txbm_hw_v2.o     # TXBM v2 硬件
OBJS += wdma.o                        # WDMA 驱动
OBJS += warp_tx_bm_v2.o              # TX BM v2（非 warp_tx_bm.o）
OBJS += warp_rx_bm.o                 # RX BM
OBJS += warp_rx_page_bm.o            # RX Page BM

# 启用的宏
ccflags-y += -DCONFIG_WARP_V3
ccflags-y += -DCONFIG_WARP_HW_RRO_WO

# MT7988 芯片特定
ifeq ($(CONFIG_WARP_CHIPSET), mt7988)
    OBJS += regs/reg_v3/warp_mt7988.o
endif

# MCU 子系统（WED_HW_RRO_SUPPORT=y）
OBJS += mcu/warp_msg.o mcu/warp_evt.o mcu/warp_ccif.o
OBJS += mcu/warp_cmd.o mcu/warp_fwdl.o mcu/warp_woif.o
OBJS += mcu/warp_wo.o mcu/warp_woctrl.o
```

### 8.5 V3 特有特性

1. **RRO 3.0**：RX 重排序引擎 3.0，支持 RRO data ring + RRO page ring + RRO ind_cmd ring
2. **PAO (Packet Aggregation Offload)**：硬件聚合 TX，支持 AMSDU
3. **HIF TXD**：HIF TX 描述符支持，32 个 64KB segment
4. **TXBM v2**：新版 TX Buffer Manager
5. **RX Page BM**：MSDU page 池管理（65536 ring, 8192 pages, 128 bytes/page）
6. **动态 BM**：V3 未启用 `WED_DYNAMIC_TXBM_SUPPORT`（仅 V2 启用），但 V3.2 有 BMU 支持

### 8.6 RRO Ring 配置

V3 的 RX ring 初始化根据 WiFi 硬件能力动态选择：
```c
bool wifi_cap_rro_3_0 = hw->hw_cap & BIT(WIFI_HW_CAP_RRO_3_0);
bool wifi_cap_rro_3_1 = hw->hw_cap & BIT(WIFI_HW_CAP_RRO_3_1);

if (wifi_cap_rro_3_0 || wifi_cap_rro_3_1)
    wed_rx_rro_data_ring_init();    // RRO data ring
if (wifi_cap_rro_3_0) {
    wed_rx_rro_page_ring_init();    // RRO page ring
    wed_rx_rro_ind_cmd_ring_init(); // RRO indirect command ring
}
if (wifi_cap_rro_3_1)
    wed_rx_rro_3_1_ring_init();     // RRO 3.1 ring
```

---

## 9. mt_wifi7 内嵌 WARP 与独立包的差异

### 9.1 目录结构对比

mt_wifi7 内嵌版本位于 `package/mtk/drivers/mt_wifi7/src/warp_driver/warp/`，与独立包 `package/mtk/drivers/warp/src/` 的文件结构完全一致。

**内嵌版本独有**：
- `bin/7988_WOCPU0_RAM_CODE_release.bin` — WOCPU0 固件
- `bin/7988_WOCPU1_RAM_CODE_release.bin` — WOCPU1 固件
- `bin/7988_WOCPU2_RAM_CODE_release.bin` — WOCPU2 固件
- `bin/.dummy` — 占位文件
- `regs/coda/` 目录 — 共用寄存器定义（独立包也有，但组织方式不同）

### 9.2 文件差异

通过 `diff -rq` 比较，仅 4 个文件有差异：

#### 9.2.1 Makefile 差异
```diff
# 内嵌版本额外添加：
+ifeq ($(CONFIG_MTK_MEMORY_SHRINK), y)
+endif
```
内嵌版本增加了 `CONFIG_MTK_MEMORY_SHRINK` 的条件判断块（内容为空，预留扩展）。

#### 9.2.2 warp_woctrl.c 差异
```diff
# 独立包：
-        warp_dbg(WARP_DBG_OFF, "%s(): can't get reset control, rst_warp=%ld\n",

# 内嵌版本（v8.1 修改）：
+        /* rz: v8.1 | log level fix | TL-7DR7230 v2
+         * reason: reset control 获取失败（常见 -517）无害，warp_wo_reset() 会用寄存器复位
+         * history: v5.2 改为 WARP_DBG_INF → 0621V2 回退 → v8.1 恢复
+         */
+        warp_dbg(WARP_DBG_INF, "%s(): can't get reset control, rst_warp=%ld (using register reset instead)\n",
```
内嵌版本将 reset control 获取失败的日志级别从 `WARP_DBG_OFF` 降为 `WARP_DBG_INF`，因为该错误（-517）无害。

#### 9.2.3 warp_ser.c 差异
```diff
# 独立包：
-        msleep_interruptible(ser_ctrl->period_time);

# 内嵌版本：
+        msleep(ser_ctrl->period_time);
```
内嵌版本将 SER 线程的 sleep 从 `msleep_interruptible` 改为 `msleep`，避免被信号中断。

#### 9.2.4 warp_proc.c 差异
（具体差异未完整检查，但独立包和内嵌版本的 procfs 实现存在差异）

### 9.3 使用关系

- **独立包** (`package/mtk/drivers/warp/`)：作为 OpenWrt kernel package 独立编译为 `mtk_warp.ko`，autoload 优先级 60
- **内嵌版本** (`package/mtk/drivers/mt_wifi7/src/warp_driver/warp/`)：作为 mt_wifi7 驱动的子目录，可能被 mt_wifi7 的 Makefile 引用编译

两者代码几乎相同，内嵌版本包含针对本设备 (TL-7DR7230 v2) 的适配修改。

---

## 10. 编译/运行时影响分析

### 10.1 编译依赖

```makefile
DEPENDS:=+(TARGET_mediatek):kmod-mediatek_hnat
```
WARP 驱动依赖 HNAT 内核模块。

### 10.2 固件安装

当 `WED_HW_RRO_SUPPORT=y` 时，Makefile 会安装 WOCPU 固件：
```makefile
define KernelPackage/warp/install
    $(INSTALL_DIR) $(1)/lib/firmware
    cp $(PKG_BUILD_DIR)/bin/*WOCPU*_RAM_CODE_release.bin $(1)/lib/firmware/;
endef
```
固件文件名格式：`{chipset}_WOCPU{idx}_RAM_CODE_release.bin`，对 MT7988 为 `7988_WOCPU0_RAM_CODE_release.bin` 等。

### 10.3 运行时加载

- `mtk_warp.ko` autoload 优先级 60
- 加载后注册 `warp_dev` platform driver
- 通过 DTS 匹配 WED 节点自动 probe
- WiFi 驱动通过 `warp_alloc_client()` / `warp_register_client()` 接入

### 10.4 内存占用

TX BM：最大 256 groups × 128 packets = 32768 packets，每个 packet 含 skb + DMA descriptor + first buffer
RX Page BM：8192 pages × 128 bytes = 1MB
RX BM ring：65536 entries × descriptor size
CCIF TX/RX ring：各 64 entries × 1504 bytes

### 10.5 性能影响

- WARP 卸载了 WiFi TX/RX 数据通路的 CPU 处理
- RRO 3.0 硬件重排序减少 CPU 开销
- PAO 硬件聚合减少中断和 DMA 传输次数
- 动态 BM（V2）根据负载动态调整 buffer 池大小

---

## 11. 排障索引

### 11.1 常见问题

| 症状 | 检查点 | 相关代码 |
|---|---|---|
| WARP 模块未加载 | `lsmod \| grep mtk_warp`；检查 autoload 优先级 | Makefile line 37 |
| WED probe 失败 | 检查 DTS `mediatek,wed` 节点；`dmesg \| grep warp` | warp_main.c `warp_probe()` |
| WOCPU 固件下载失败 | 检查 `/lib/firmware/` 下固件文件；`dmesg \| grep "WO FW DL"` | warp_fwdl.c `warp_fwdl_mcu_mode()` |
| WOCPU 无响应 | 检查心跳 `WED_DUMMY_CR_WO_STATUS`；WO PC LR dump | warp_woif.c `bus_rx_task()` |
| TX 吞吐低 | 检查 HW_TX_EN：`cat /proc/warp_ctrl/warp0/ctrl` | warp_proc.c `warp_proc_ctrl_show()` |
| RX 吞吐低 | 检查 RRO 配置；RX BM 统计 | warp_proc.c rxbm 节点 |
| SER 频繁触发 | `echo 18 > /proc/warp_ctrl/warp0/wed` 查看 SER 计数 | wed.c `dump_wed_ser_dbg_cnt()` |
| 内存泄漏 | `echo 21 > /proc/warp_ctrl/warp0/wed`（需启用 WED_MEM_LEAK_DBG） | warp_meminfo_list.h |
| WO 异常 | `cat /proc/warp_ctrl/warp0/wo_aee` 查看 dump | warp_woif.c `wo_exception_init()` |
| reset control 获取失败 (-517) | 无害，WARP 使用寄存器复位代替 | warp_woctrl.c `warp_woctrl_reset_wocpu()` |

### 11.2 关键调试命令

```bash
# 查看 WARP 基本信息
cat /proc/warp_ctrl/warp0/warp

# 查看 WED 版本和调试命令列表
cat /proc/warp_ctrl/warp0/wed

# 读取 WED 寄存器
echo "0 0 0x100" > /proc/warp_ctrl/warp0/cr   # 读 WED offset 0x100
echo "1 0 0x200" > /proc/warp_ctrl/warp0/cr   # 读 WDMA offset 0x200

# 写入寄存器
echo "0 1 0x100 0x12345678" > /proc/warp_ctrl/warp0/cr

# TX/RX reset
echo 9 > /proc/warp_ctrl/warp0/wed    # TX reset
echo 10 > /proc/warp_ctrl/warp0/wed   # RX reset

# SER 错误计数
echo 18 > /proc/warp_ctrl/warp0/wed

# 动态 BM 统计
echo 14 > /proc/warp_ctrl/warp0/wed   # TXBM
echo 15 > /proc/warp_ctrl/warp0/wed   # RXBM

# PAO WCID 统计
echo 19 1 > /proc/warp_ctrl/warp0/wed  # 查看 wcid=1 的统计

# 查看 S/W 配置
cat /proc/warp_ctrl/conf

# WO profiling 报告（需通过 WO 命令触发）
# WO_CMD_PROF_CTRL (0x0012)
```

### 11.3 关键日志关键字

| 关键字 | 含义 | 来源 |
|---|---|---|
| `wocpu is ready` | WOCPU 固件下载成功 | warp_fwdl.c |
| `WO FW DL failed` | WOCPU 固件下载失败 | warp_fwdl.c |
| `wo excpetion happen` | WOCPU 异常 | warp_woif.c `bus_rx_task()` |
| `chip_id=xxx is in WHNAT support list` | WiFi 芯片被 WARP 支持 | warp_main.c `warp_cap_support()` |
| `probe fail since warp/pdev is Full` | WARP entry 已满 | warp_main.c `warp_probe()` |
| `reset control` | reset control 获取状态（-517 无害） | warp_woctrl.c |
| `Dynamic TXBM is enabled/disabled` | 动态 TXBM 状态 | wed.c `wed_proc_handle()` |

---

## 附录：关键宏定义速查

### WARP_VERSION 映射

| SoC | WARP_VERSION | WARP_CHIPSET | reg 目录 | DTS 格式 |
|---|---|---|---|---|
| MT7622 | 1 | mt7622 | reg_v1 | 旧 |
| MT7986 | 2 | mt7986 | reg_v2 | 旧 |
| MT7981 | 2 | mt7981 | reg_v2 | 旧 |
| MT7988 | 3 | mt7988 | reg_v3 | 旧 |
| MT7987 | 3_1 | mt7987 | reg_v3_1 | 新 |
| MT6988 | 3_2 (else) | mt6988 | reg_v3_2 | 新 |

### WOCPU 命令 ID (warp_woif.h)

| 命令 | ID | 说明 |
|---|---|---|
| WO_CMD_WED_CFG | 0x0000 | WED 配置（ring 地址等） |
| WO_CMD_WED_RX_STAT | 0x0001 | RX 统计 |
| WO_CMD_RRO_SER | 0x0002 | RRO SER |
| WO_CMD_DBG_INFO | 0x0003 | 调试信息 |
| WO_CMD_DEV_INFO | 0x0004 | 设备信息更新 |
| WO_CMD_BSS_INFO | 0x0005 | BSS 信息更新 |
| WO_CMD_STA_REC | 0x0006 | STA 记录更新 |
| WO_CMD_CHANGE_STATE | 0x000E | 状态切换 |
| WO_CMD_EXCEPTION_INIT | 0x0011 | 异常初始化 |
| WO_CMD_PROF_CTRL | 0x0012 | Profiling 控制 |
| WO_CMD_RXCNT_CTRL | 0x0015 | RX 计数控制 |
| WO_CMD_CCIF_RING_DUMP | 0x0018 | CCIF Ring dump |

### WOCPU 事件 ID

| 事件 | ID | 说明 |
|---|---|---|
| WO_EVT_LOG_DUMP | 0x0001 | WO 日志 |
| WO_EVT_PROFILING | 0x0002 | 延迟统计 |
| WO_EVT_RXCNT_INFO | 0x0003 | RX 计数 |

### WOCPU 状态

| 状态 | 值 | 说明 |
|---|---|---|
| WO_STATE_UNDEFINED | 0x0 | 未定义 |
| WO_STATE_INIT | 0x1 | 初始化 |
| WO_STATE_ENABLE | 0x2 | 启用 |
| WO_STATE_DISABLE | 0x3 | 禁用 |
| WO_STATE_HALT | 0x4 | 停止（需 reset） |
| WO_STATE_GATING | 0x5 | 门控（省电） |
| WO_STATE_SER_RESET | 0x6 | SER 复位 |
| WO_STATE_WF_RESET | 0x7 | WiFi 全复位 |
