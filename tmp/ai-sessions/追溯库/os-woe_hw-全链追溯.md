# 全链追溯报告：woe_hw.c

> 文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/woe_hw.c`
> 行数：1503 行 | 模块：mt_whnat | 平台：MT7988 (TL-7DR7230 v2)
> 追溯时间：2026-07-11

---

## 目录

1. [文件总览](#1-文件总览)
2. [包含链溯源](#2-包含链溯源)
3. [条件编译全分支表](#3-条件编译全分支表)
4. [函数调用链（self→caller→callee）](#4-函数调用链)
5. [有源码汇总](#5-有源码汇总)
6. [逐段分析（每100行）](#6-逐段分析)
7. [汇总表](#7-汇总表)

---

## 1. 文件总览

woe_hw.c 是 WHNAT（Wi-Fi Hardware NAT Offload）模块的**硬件抽象层**。它基于 WED（Wireless Ethernet Dispatch）硬件引擎，提供：

- **硬件寄存器 MMIO 读写**（通过 `readl`/`writel`）
- **DMA 引擎复位与恢复**（TX/RX/BM/WDMA/WPDMA）
- **中断代理控制**（WPDMA/WDMA/PCIe 中断代理）
- **Buffer Manager 初始化/复位/查询**
- **CR（Chip Register）镜像**（CR Mirror）
- **SER（System Error Recovery）状态采集**（`#ifdef ERR_RECOVERY`）

**模块在构建系统中的位置：**

```
package/mtk/drivers/mt_wifi7/
  src/mt_wifi/os/linux/plug_in/whnat/  ← whnat 子模块
    Makefile：编译 mt_whnat.ko
    OBJS：woe_main.o, woe_basic.o, wed.o, wdma.o, woe_proc.o,
           woe_hw.o ← 本文件
           woe_client_jedi.o, woe_hif.o, woe_ser.o
```

**注意**：`plug_in/Makefile` 中 whnat 当前被注释掉（`#obj-$(CONFIG_WHNAT_SUPPORT)+= whnat/`），实际通过 mt_wifi_ap/Makefile 集成。

---

## 2. 包含链溯源

### 2.1 直接包含

```c
// woe_hw.c 第22-24行
#include "woe.h"          // → woe_basic.h → woe_wifi.h → woe_client_jedi.h
#include "woe_hw.h"       // → 本文件头文件，声明对外接口
#include "wed_def.h"      // → WED/WPDMA/WDMA 寄存器地址和字段宏定义
```

### 2.2 完整包含树（缩进=包含深度）

```
woe_hw.c
├── woe.h                                 ← 开源 (MediaTek SDK开源层)
│   ├── wdma.h                            ← 开源 (结构体+WDMA寄存器定义)
│   │   └── woe_basic.h                   ← 开源 (IO宏+调试宏+基础结构体)
│   │       ├── <linux/list.h>             ← Linux 内核API
│   │       ├── <linux/file.h>             ← Linux 内核API
│   │       ├── <linux/platform_device.h>  ← Linux 内核API
│   │       ├── <linux/of.h>               ← Linux 内核API
│   │       ├── woe_wifi.h                 ← 开源 (桥接头)
│   │       │   └── woe_client_jedi.h      ← 开源 (部分, 含有源码引用)
│   │       │       ├── "rt_config.h"             ← ⛔ 有源码 (WiFi驱动专有)
│   │       │       ├── "rtmp_comm.h"              ← ⛔ 有源码 (WiFi驱动专有)
│   │       │       ├── "rt_os_util.h"             ← ⛔ 有源码 (WiFi驱动专有)
│   │       │       ├── "rt_os_net.h"              ← ⛔ 有源码 (WiFi驱动专有)
│   │       │       └── <os/rt_linux_txrx_hook.h> ← ⛔ 有源码 (WiFi驱动专有)
│   │       └── woe_hw.h                   ← 开源 (接口声明)
│   └── wed.h                             ← 开源 (wed_entry 结构体+token定义)
│       └── woe_basic.h                   ← (同上)
├── woe_hw.h                              ← 开源
└── wed_def.h                             ← 开源 (寄存器地址+字段位定义)
    无额外包含 (纯宏定义)
```

### 2.3 芯片特定头文件（条件编译）

```
woe_mt7986.h (或 woe_mt7981.h/woe_mt7915.h/woe_mt7916.h/woe_mt7615.h)
├── "chip/mt7986_cr.h"      ← ⛔ 有源码 (芯片CR地址定义)
├── "token.h"               ← ⛔ 有源码 (Token管理)
└── "mac_mt/fmac/mt_fmac.h" ← ⛔ 有源码 (F MAC层)
```

**选择机制**：`woe_main.c` 中的 `whnat_support_list[]` 列出了支持的芯片 ID（`0x7615`, `0x7915`, `0x7986`, `0x7906`, `0x7981`），运行时通过 `wifi_chip_id_get()` 判断。对应的 `woe_mt*.h` 头文件通过编译系统 `-I` 路径被有源码驱动代码引用。

---

## 3. 条件编译全分支表

以下列出 woe_hw.c 中所有 `#ifdef` / `#if` / `#ifndef` 条件编译及其状态：

| # | 行号 | 宏名 | woe_basic.h 状态 | 说明 |
|---|------|------|-----------------|------|
| 1 | 32-37 | `WED_RX_SUPPORT` | **定义** (CFG_RX_SUPPORT=1) | RX 路径 CR 映射（RX ring 基址/计数/索引） |
| 2 | 38-47 | `WED_TX_SUPPORT` | **定义** (CFG_TX_SUPPORT=1) | TX 路径 CR 映射（TX ring 基址/计数/索引） |
| 3 | 216-259 | `WED_HW_TX_SUPPORT` | **定义** (CFG_HW_TX_SUPPORT=1) | BFM（Buffer Free Manager）初始化 |
| 4 | 264-322 | `WED_HW_TX_SUPPORT` | **定义** | BFM 空闲计数查询 |
| 5 | 327-372 | `WED_HW_TX_SUPPORT` | **定义** | BFM 释放 |
| 6 | 374-434 | `WED_DYNAMIC_BM_SUPPORT` | **未定义** (CFG_DYNAMIC_BM_SUPPORT=0) | 动态 BM 更新 |
| 7 | 441-462 | `WED_TX_SUPPORT` | 定义 | TX DMA 复位 |
| 8 | 468-487 | （无条件） | — | WDMA 复位 |
| 9 | 494-566 | `WED_HW_TX_SUPPORT` | 定义 | RX Driver 复位（含 WED_WORK_AROUND_WDMA_RETURN_IDLE） |
| 10 | 510-527 | `WED_WORK_AROUND_WDMA_RETURN_IDLE` | **未定义** (CFG_*=0) | WDMA FSM 空闲回退 WA |
| 11 | 573-614 | `WED_HW_TX_SUPPORT` | 定义 | TX BM 复位 |
| 12 | 621-655 | `WED_TX_SUPPORT` | 定义 | TX Driver 复位 |
| 13 | 700-743 | `WED_RX_SUPPORT` | 定义 | RX Driver 复位 |
| 14 | 768-812 | `WED_TX_SUPPORT` / `WED_HW_TX_SUPPORT` | 均定义 | TX 路径恢复 |
| 15 | 820-835 | `WED_RX_SUPPORT` | 定义 | RX 路径恢复 |
| 16 | 840-882 | （无条件）/ `WED_HW_TX_SUPPORT` / `WED_DELAY_INT_SUPPORT` | WDMA_INT_AGENT 部分 | 中断代理控制 |
| 17 | 854-861 | `WED_HW_TX_SUPPORT` | 定义 | WDMA 中断代理 |
| 18 | 879-882 | `WED_DELAY_INT_SUPPORT` | **未定义** (CFG_*=0) | 延迟中断配置 |
| 19 | 1004-1006 | `WED_RX_SUPPORT` | 定义 | RX 中断触发 |
| 20 | 1007-1010 | `WED_TX_SUPPORT` | 定义 | TX 中断触发 |
| 21 | 1019-1047 | `WED_HW_TX_SUPPORT` | 定义 | WDMA 中断代理设置 |
| 22 | 1065-1068 | `WED_DYNAMIC_BM_SUPPORT` | 未定义 | EX INT TX 水线 |
| 23 | 1071-1074 | `WED_DYNAMIC_RX_BM_SUPPORT` | **未定义** | EX INT RX 水线 |
| 24 | 1082-1084 | `WED_WDMA_RECYCLE` | **未定义** (CFG_*=0) | WDMA 回收 EX INT |
| 25 | 1132-1140 | `WED_WDMA_RECYCLE` | 未定义 | WED 初始化中 WDMA 回收配置 |
| 26 | 1154-1158 | `WED_WDMA_RECYCLE` | 未定义 | WED 初始化 DMA recycle 配置 |
| 27 | 1159-1161 | `WED_HW_TX_SUPPORT` | 定义 | 写入 WDMA GLO CFG |
| 28 | 1214-1223 | `WED_DELAY_INT_SUPPORT` | 未定义 | 延迟中断掩码处理 |
| 29 | 1254-1283 | `WED_HW_TX_SUPPORT` | 定义 | WDMA ring 初始化 |
| 30 | 1290-1330+ | `WED_TX_SUPPORT` | 定义 | WPDMA ring 初始化 |
| 31 | 1370-1419 | （无条件） | — | HW 复位主函数 |
| 32 | 1444-1447 | `WED_WORK_AROUND_INT_POLL` | **未定义** (CFG_*=0) | PCIe 中断轮询 WA |
| 33 | 1460-1503 | `ERR_RECOVERY` | **未定义** (未在任何可见位置定义) | SER 触发/状态采集 |

### 3.1 条件编译分支统计

| 宏名 | 引用次数 | 状态 |
|------|---------|------|
| `WED_HW_TX_SUPPORT` | 12 处 | [正确] 已定义 |
| `WED_TX_SUPPORT` | 7 处 | [正确] 已定义 |
| `WED_RX_SUPPORT` | 5 处 | [正确] 已定义 |
| `WED_WDMA_RECYCLE` | 3 处 | [错误] 未定义 |
| `WED_DYNAMIC_BM_SUPPORT` | 2 处 | [错误] 未定义 |
| `WED_DELAY_INT_SUPPORT` | 2 处 | [错误] 未定义 |
| `WED_WORK_AROUND_WDMA_RETURN_IDLE` | 1 处 | [错误] 未定义 |
| `WED_WORK_AROUND_INT_POLL` | 1 处 | [错误] 未定义 |
| `WED_DYNAMIC_RX_BM_SUPPORT` | 1 处 | [错误] 未定义 |
| `ERR_RECOVERY` | 2 处 | [错误] 未定义 |

**有效代码路径**：只有 `WED_HW_TX_SUPPORT`、`WED_TX_SUPPORT`、`WED_RX_SUPPORT` 三个分支被激活。其余 7 个条件分支的代码在编译时被排除。

### 3.2 CFG_* → 宏定义映射

```
CFG_INTER_AGENT_SUPPORT=1   → WED_INTER_AGENT_SUPPORT
CFG_TX_SUPPORT=1            → WED_TX_SUPPORT (需 CFG_INTER_AGENT_SUPPORT)
CFG_RX_SUPPORT=1            → WED_RX_SUPPORT (需 CFG_INTER_AGENT_SUPPORT)
CFG_CR_MIRROR_SUPPORT=1     → WED_CR_MIRROR_SUPPORT
CFG_DELAY_INT_SUPPORT=0     → (无)
CFG_HW_TX_SUPPORT=1         → WED_HW_TX_SUPPORT
CFG_DYNAMIC_BM_SUPPORT=0    → (无)
CFG_WDMA_RECYCLE=0          → (无)
CFG_WORK_AROUND_128_ALIGN=1 → WED_WORK_AROUND_128_ALIGN
CFG_WORK_AROUND_INT_POLL=0  → (无)
CFG_WORK_AROUND_WDMA_RETURN_IDLE=0 → (无)
```

---

## 4. 函数调用链

### 4.1 文件内部函数（static / static inline）

| 函数名 | 行号 | 类型 | 说明 |
|--------|------|------|------|
| `wed_agt_dis_ck()` | 70 | static inline | WED 代理禁用确认（轮询 busy bit） |
| `wdma_agt_dis_ck()` | 95 | static inline | WDMA 代理禁用确认 |
| `wifi_agt_dis_ck()` | 120 | static inline | WiFi 代理禁用确认 |
| `wed_dma_ctrl()` | 145 | static | WED DMA 控制（TX/RX/TXRX） |
| `wdma_dma_ctrl()` | 193 | static | WDMA DMA 控制 |
| `whnat_hal_bfm_init()` | 217 | static (WED_HW_TX_SUPPORT) | BFM 初始化 |
| `reset_wed_tx_dma()` | 439 | static | WED TX DMA 复位 |
| `reset_wdma()` | 468 | static | WDMA 复位 |
| `reset_wed_rx_drv()` | 492 | static (WED_HW_TX_SUPPORT) | WED RX Driver 复位 |
| `reset_wed_tx_bm()` | 571 | static (WED_HW_TX_SUPPORT) | WED TX BM 复位 |
| `reset_wed_tx_drv()` | 619 | static (WED_TX_SUPPORT) | WED TX Driver 复位 |
| `reset_tx_traffic()` | 660 | static | 复位 TX 路径（调用上述4个复位函数） |
| `reset_rx_traffic()` | 698 | static (WED_RX_SUPPORT) | 复位 RX 路径 |
| `reset_all()` | 749 | static | 全复位（WDMA + WED） |
| `restore_tx_traffic()` | 764 | static | 恢复 TX 路径 |
| `restore_rx_traffic()` | 818 | static | 恢复 RX 路径 |
| `wed_ctr_intr_set()` | 840 | static | WED 中断代理控制 |

### 4.2 外部可调用函数（非 static，被其他模块调用）

| 函数名 | 行号 | 头文件声明 | 调用者溯源 |
|--------|------|-----------|-----------|
| `whnat_hal_bfm_freecnt()` | 264 | woe_hw.h:73 | ← wed.c (wed_proc_handle) |
| `whnat_hal_bfm_free()` | 327 | woe_hw.h (implied) | ← wed.c |
| `whnat_hal_bfm_update()` | 378 | woe_hw.h:72 | ← wed.c (WED_DYNAMIC_BM_SUPPORT) |
| `whnat_cr_search()` | 905 | woe_hw.h (implied) | ← woe_hw.c 内部 (whnat_hal_io_read/write) |
| `whnat_hal_cr_handle()` | 923 | woe_hw.h:100-105 | ← 有源码侧？(WiFi驱动回调) |
| `whnat_hal_cr_mirror_set()` | 967 | woe_hw.h:76 | ← woe_main.c? (初始化) |
| `whnat_hal_int_ctrl()` | 989 | woe_hw.h:61-62 | ← woe_main.c (中断初始化) |
| `whnat_hal_eint_init()` | 1061 | woe_hw.h:64 | ← woe_main.c |
| `whnat_hal_eint_ctrl()` | 1091 | woe_hw.h:63 | ← woe_main.c |
| `whnat_hal_eint_stat_get()` | 1106 | woe_hw.h:65 | ← wo e_ser.c |
| `whnat_hal_dma_ctrl()` | 1118 | woe_hw.h:69 | ← woe_main.c |
| `whnat_hal_wed_init()` | 1128 | woe_hw.h:80 | ← woe_main.c |
| `whnat_hal_io_read()` | 1167 | woe_hw.h:89-92 | ← 有源码侧 (WiFi驱动 HOOK) |
| `whnat_hal_io_write()` | 1196 | woe_hw.h:94-97 | ← 有源码侧 (WiFi驱动 HOOK) |
| `whnat_hal_wdma_init()` | 1235 | woe_hw.h:66 | ← woe_main.c |
| `whnat_hal_wdma_ring_init()` | 1252 | woe_hw.h:67 | ← wed.c? |
| `whnat_hal_wpdma_ring_init()` | 1288 | woe_hw.h:68 | ← wed.c? |
| `whnat_hal_hw_reset()` | 1359 | woe_hw.h:79 | ← woe_ser.c (ERR_RECOVERY) |
| `whnat_hal_hw_restore()` | 1424 | woe_hw.h:78 | ← woe_ser.c (ERR_RECOVERY) |
| `whnat_hal_pcie_map()` | 1435 | woe_hw.h:77 | ← woe_main.c |
| `whnat_hal_pdma_mask_set()` | 1455 | woe_hw.h:82 | ← woe_hw.c 内部 (int_ctrl) |
| `whnat_hal_ser_trigger()` | 1464 | woe_hw.h:84 | ← woe_ser.c (ERR_RECOVERY) |
| `whnat_hal_ser_update()` | 1473 | woe_hw.h:85 | ← woe_ser.c (ERR_RECOVERY) |
| `whnat_wifi_cr_get()` | 887 | woe_hw.h:81 | ← 有源码侧 |

### 4.3 关键内部调用链

```
woe_main.c / wed.c / woe_ser.c / 有源码WiFi驱动
  │
  ├─→ whnat_hal_int_ctrl()
  │     └─→ wed_ctr_intr_set()
  │     └─→ whnat_hal_pdma_mask_set()
  │
  ├─→ whnat_hal_hw_reset()
  │     └─→ reset_tx_traffic()
  │     │     ├─→ reset_wed_tx_dma()
  │     │     ├─→ reset_wed_rx_drv()
  │     │     ├─→ reset_wed_tx_bm()
  │     │     └─→ reset_wed_tx_drv()
  │     └─→ reset_rx_traffic()
  │     └─→ reset_all()
  │
  ├─→ whnat_hal_hw_restore()
  │     ├─→ restore_rx_traffic()
  │     └─→ restore_tx_traffic()
  │
  ├─→ whnat_hal_io_read() / whnat_hal_io_write()
  │     └─→ whnat_cr_search()     (CR 地址映射)
  │     └─→ WHNAT_IO_READ32/WRITE32 (MMIO)
  │
  └─→ whnat_hal_wed_init()
        └─→ [WED_WDMA_GLO_CFG 配置]
```

---

## 5. 有源码汇总

### 5.1 边界 1：MMIO 宏展开（woe_basic.h:131-135）

```c
// [白] 开源层
#define WHNAT_IO_WRITE32(_A, _R, _V)  writel(_V, (void *)((_A)->base_addr + (_R)))
#define WHNAT_IO_READ32(_A, _R, _pV)  (*(_pV) = readl((void *)((_A)->base_addr + (_R))))
```
→ 通过 Linux 内核 API `readl`/`writel` 读写 MMIO 空间。`base_addr` 在 wed/wdma/wifi entry 中。

### 5.2 边界 2：WiFi 驱动函数调用（woe_client_jedi.h → 有源码）

```c
// [白] woe_client_jedi.h (开源侧) 声明以下外部符号：
extern int (*ra_sw_nat_hook_tx)(struct sk_buff *skb, int gmac_no);
extern struct _RTMP_CHIP_CAP *hc_get_chip_cap(void *hdev_ctrl);

// 有源码头文件包含链：
#include "rt_config.h"        // ← ⛔ 有源码
#include "rtmp_comm.h"        // ← ⛔ 有源码
#include "rt_os_util.h"       // ← ⛔ 有源码
#include "rt_os_net.h"        // ← ⛔ 有源码
#include <os/rt_linux_txrx_hook.h> // ← ⛔ 有源码
```

### 5.3 边界 3：芯片特定寄存器映射（woe_mt7986.h → 有源码）

```c
// [白] woe_mt7986.h (开源侧) 封装有源码的寄存器宏：
#define WIFI_TX_RING0_BASE  WF_WFDMA_EXT_WRAP_CSR_PCI_BASE(WF_WFDMA_EXT_WRAP_CSR_WED_TX0_CTRL0_ADDR)
                          // ↑ 宏来自有源码头文件 chip/mt7986_cr.h

#include "chip/mt7986_cr.h"       // ← ⛔ 有源码
#include "token.h"                // ← ⛔ 有源码
#include "mac_mt/fmac/mt_fmac.h"  // ← ⛔ 有源码
```

### 5.4 边界 4：woe_client_jedi.c 实现缺失

```
woe_client_jedi.c 只有 20 行（仅版权头+空文件）
```

实际实现在有源码二进制/源码包中的 Wi-Fi 驱动部分。

### 5.5 边界 5：ERR_RECOVERY 相关符号

```c
// woe_hw.c 第1460-1503行（ERR_RECOVERY 内）
WIFI_MCU_INT_EVENT          → woe_mt7986.h:64 → WF_WFDMA_MCU_DMA1_PCI_BASE(...) → 有源码
WIFI_TRIGGER_SER            → woe_mt7986.h:69 → MCU_INT_SER_TRIGGER_FROM_HOST → 有源码
struct wed_ser_state        → wed.h:132-155 (开源)
struct wed_ser_ctrl         → wed.h:157-171 (开源)
```

### 5.6 边界图

```
┌─────────────────────────────────────────────────────────────────────┐
│                        有源码 (Proprietary)                          │
│                                                                     │
│  rt_config.h / rtmp_comm.h / rt_os_util.h / rt_os_net.h            │
│  chip/mt7986_cr.h / token.h / mac_mt/fmac/mt_fmac.h                │
│  os/rt_linux_txrx_hook.h                                           │
│  ra_sw_nat_hook_tx / hc_get_chip_cap() / wifi_chip_id_get()        │
│  WF_WFDMA_* / MT_INT_SOURCE_CSR / MT_INT_MASK_CSR                  │
│                                                                     │
├───── 边界线（头文件引用 / extern 符号 / MMIO 寄存器地址）──────────┤
│                                                                     │
│                    开源 (MediaTek SDK + GPL v2)                    │
│                                                                     │
│  woe_hw.c (本文件 1503行)    → 纯 MMIO + 状态机 + 复位/恢复         │
│  woe_basic.h (WHNAT_IO_*)   → readl/writel 封装                    │
│  woe.h / wed.h / wdma.h     → 结构体定义 + token/ring 管理          │
│  woe_hw.h                   → HAL 接口声明                          │
│  wed_def.h                  → WED/WPDMA/WDMA 寄存器宏（514行）       │
│  woe_client_jedi.h (部分)   → 桥接声明（含有源码# include）           │
│  woe_mt7986.h (部分)        → 芯片寄存器宏（含有源码# include）       │
│                                                                     │
├───── 下方为基础设施 ───────────────────────────────────────────────┤
│                                                                     │
│  Linux Kernel API: readl/writel, platform_device, of_* API          │
│  DMA API: dma_alloc_coherent, etc.                                  │
└─────────────────────────────────────────────────────────────────────┘
```

---

## 6. 逐段分析

### L1-24：文件头 + 包含

```
版权: MediaTek Inc. [2020], 保密协议保护
模块: wifi_offload / whnat_hw.c
包含: woe.h, woe_hw.h, wed_def.h
```

### L25-163：CR 映射表 + 代理禁用确认函数

- `cr_map_list[]` (L28-49)：WIFI CR ↔ WHNAT CR 地址映射表，`WED_RX_SUPPORT`/`WED_TX_SUPPORT` 控制 RX/TX 条目
- `WHNAT_RESET` 宏 (L52-63)：寄存位置0轮询等待
- `wed_agt_dis_ck()` (L70-90)：轮询 WED 代理 busy bit 直到清零或超时（WED_POLL_MAX=100）
- `wdma_agt_dis_ck()` (L95-115)：同模式，针对 WDMA
- `wifi_agt_dis_ck()` (L120-140)：同模式，针对 WiFi

### L164-322：DMA 控制 + BFM 初始化/空闲计数

- `wed_dma_ctrl()` (L145-188)：WED GLO_CFG + WPDMA_GLO_CFG + WDMA_GLO_CFG 的 TX/RX 使能
- `wdma_dma_ctrl()` (L193-211)：WDMA 全局配置（RX info 预保留）
- `whnat_hal_bfm_init()` (L217-259, WED_HW_TX_SUPPORT)：Buffer Manager 初始化：PAUSE→SET BASE/TOKEN/BLEN→MOD_RST→ENABLE→UNPAUSE
- `whnat_hal_bfm_freecnt()` (L264-322, WED_HW_TX_SUPPORT)：读 WED SRAM debug 模式获取空闲 token 计数

### L323-434：BFM 释放 + 动态 BM 更新

- `whnat_hal_bfm_free()` (L327-372, WED_HW_TX_SUPPORT)：PAUSE BM→清空 SRAM 有效表→DISABLE PAUSE
- `whnat_hal_bfm_update()` (L378-434, WED_DYNAMIC_BM_SUPPORT)：**【未编译】** 动态 BM 更新（减 token 数量）

### L435-693：复位函数链

- `reset_wed_tx_dma()` (L439-463, WED_TX_SUPPORT)：Disable TX DMA → MOD_RST 或 RST_IDX
- `reset_wdma()` (L468-487)：Disable WDMA RX DMA → RST_IDX → 清 CRX_IDX
- `reset_wed_rx_drv()` (L492-566, WED_HW_TX_SUPPORT)：复杂复位：WDMA→WED_WDMA_GLO_CFG→WED_CTRL→MOD_RST 或 RST_IDX
- `reset_wed_tx_bm()` (L571-614, WED_HW_TX_SUPPORT)：TX Free Agent→TX BM→MOD_RST
- `reset_wed_tx_drv()` (L619-655, WED_TX_SUPPORT)：TX Driver→INT_AGT→MOD_RST
- `reset_tx_traffic()` (L660-693)：组合调用上述4个复位

### L694-835：RX 复位 + 全复位 + 恢复

- `reset_rx_traffic()` (L698-744, WED_RX_SUPPORT)：WPDMA RX→WED_GLO_CFG RX→RST_IDX 或 MOD_RST
- `reset_all()` (L749-759)：reset_wdma() + WED_MOD_RST
- `restore_tx_traffic()` (L764-813)：WPDMA→WED_CTRL→BM→WDMA→WED_GLO_CFG
- `restore_rx_traffic()` (L818-835, WED_RX_SUPPORT)：WED_GLO_CFG RX→WPDMA RX→INT_AGT

### L836-1056：中断代理控制 + CR 查询/处理 + 中断初始化

- `wed_ctr_intr_set()` (L840-882)：WED_CTRL 中 WPDMA/WDMA/ALL INT_AGENT 使能/禁能
- `whnat_wifi_cr_get()` (L887-900)：反向 CR 映射（WHNAT CR → WiFi CR）
- `whnat_cr_search()` (L905-918)：正向 CR 映射（WiFi CR → WHNAT CR）
- `whnat_hal_cr_handle()` (L923-962)：CR 类型分发（WED/WDMA/WIFI）→ MMIO 读写
- `whnat_hal_cr_mirror_set()` (L967-987)：PCIe CR 镜像模式使能/禁能
- `whnat_hal_int_ctrl()` (L989-1056)：主中断控制函数

### L1057-1299：扩展中断 + WED/WDMA/WPDMA 初始化

- `whnat_hal_eint_init()` (L1061-1086)：设置扩展中断掩码
- `whnat_hal_eint_ctrl()` (L1091-1101)：写/读 WED_EX_INT_MSK
- `whnat_hal_eint_stat_get()` (L1106-1113)：读/清 WED_EX_INT_STA
- `whnat_hal_dma_ctrl()` (L1118-1123)：封装 wed_dma_ctrl()
- `whnat_hal_wed_init()` (L1128-1162)：WED 硬件初始化（WDMA_GLO_CFG 配置）
- `whnat_hal_io_read()/write()` (L1167-1230)：IO 读写桥接函数（CR 地址查找 + MMIO）
- `whnat_hal_wdma_init()` (L1235-1247)：WDMA 偏移设置
- `whnat_hal_wdma_ring_init()` (L1252-1283, WED_HW_TX_SUPPORT)：WDMA RX ring 初始化
- `whnat_hal_wpdma_ring_init()` (L1288-1330+, WED_TX_SUPPORT)：WPDMA TX ring 初始化

### L1300-1503：复位主函数 + 恢复 + SER

- `whnat_hal_hw_reset()` (L1359-1419)：RESET_IDX_ONLY/RESET_IDX_MODULE/RESET_ALL 分发
- `whnat_hal_hw_restore()` (L1424-1430)：恢复 TX + RX
- `whnat_hal_pcie_map()` (L1435-1450)：PCIe 配置基址 + WP DMA 基址映射
- `whnat_hal_pdma_mask_set()` (L1455-1458)：WPDMA 中断掩码设置
- `whnat_hal_ser_trigger()` (L1464-1468, ERR_RECOVERY)：**【未编译】** MCU 中断触发 SER
- `whnat_hal_ser_update()` (L1473-1502, ERR_RECOVERY)：**【未编译】** 读 WED 寄存器采集 SER 状态

---

## 7. 汇总表

### 7.1 文件度量

| 指标 | 值 |
|------|-----|
| 总行数 | 1503 |
| 有效代码行 | ~950 |
| 空行/注释 | ~553 |
| 函数总数 | 32 |
| static 函数 | 13 |
| 全局函数 | 19 |
| 条件编译区段 | 33 个 |
| 激活的条件区段 | 3 个宏生效 |
| 排除的条件区段 | 7 个宏未定义 |

### 7.2 依赖关系矩阵

| 依赖方向 | 开源 | 有源码 | Linux 内核 |
|---------|------|------|-----------|
| woe_hw.c → 头文件 | 7 个 | 5 个（间接） | 10+ 个（间接） |
| woe_hw.c → MMIO | 通过 WHNAT_IO_* | 寄存器地址 via wed_def.h | readl/writel |
| woe_hw.c → 数据结构 | wed/wdma/wifi/wed_def | 无直接引用 | — |
| woe_hw.c → 函数调用 | 只调自身 static | 不直接调用有源码符号 | usleep_range, pr_info |

### 7.3 有源码类型汇总

| 边界类型 | 文件 | 具体符号 | 风险等级 |
|----------|------|---------|---------|
| 头文件引用 | woe_client_jedi.h:25-29 | `rt_config.h` 等5个 | [红] 编译期依赖 |
| 宏定义引用 | woe_mt7986.h | `WF_WFDMA_*`, `MT_INT_*` | [红] 编译期依赖 |
| extern 符号 | woe_client_jedi.h:34-38 | `ra_sw_nat_hook_tx`, `hc_get_chip_cap` | [黄] 链接期依赖 |
| 函数实现 | woe_client_jedi.c | 空文件（仅20行） | [红] 运行时依赖 |
| 结构体前向声明 | woe_hw.h:24-30 | `struct whnat_entry` | [绿] 只声明 |
| MMIO 地址 | wed_def.h | WED_REG_BASE=0（开源） | [绿] 开源 |

### 7.4 关键闭合边界结论

1. **woe_hw.c 自身是纯开源**：只使用 `readl`/`writel` + 结构体字段 + Linux API
2. **wed_def.h 提供完整寄存器映射**：514行全开源，WED_REG_BASE=0 相对基址
3. **芯片特定寄存器值**：通过 `woe_mt7986.h`（开源封装）→ `chip/mt7986_cr.h`（有源码）→ 编译时确定具体偏移
4. **WiFi 驱动回调**：`whnat_hal_io_read/write` 通过 `whnat_entry_search_by_hw_ctrl()` 找到 entry 后直接 MMIO，不经过有源码
5. **实际有源码调用点**：`wifi_chip_id_get()`、`wifi_slot_get()`、`wifi_fbuf_init()` 等 wifi_* 函数在 `woe_client_jedi.c` 中声明但实现为空——实现在有源码 Wi-Fi 驱动中

---

*追溯完成。本文件共涉及 3 个开源头文件、2 个接口头文件、1 个寄存器定义头文件、5 个芯片适配头文件（开源封装+有源码引用），有源码集中在 woe_client_jedi.h 和 woe_mt7986.h 的包含链上。*
