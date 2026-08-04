# `include/os/` 目录扫描报告

> 实际路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/`
> 扫描时间：2026-07-11
> 备注：`mt_hwifi` 下有一份完全相同的副本（`package/mtk/drivers/mt_hwifi/src/mt_wifi/include/os/`），此处以 `mt_wifi7` 为准。

---

## 1. 文件清单与行数

| # | 文件名 | 行数 | 归类 |
|---|--------|------|------|
| 1 | `rt_none.h` | **1492** | NONE OS 抽象层 |
| 2 | `trace.h` | **1574** | Linux trace events |
| 3 | `rt_linux.h` | **1458** | Linux 抽象层 |
| 4 | `hwifi_mac.h` | 684 | 通用抽象（hwif） |
| 5 | `rt_drv.h` | 604 | 虚拟 OS 抽象层 |
| 6 | `pkt_meta.h` | 457 | 通用抽象（packet meta） |
| 7 | `none_type.h` | 372 | NONE OS 类型定义 |
| 8 | `none_cmm.h` | 311 | NONE OS 通用结构 |
| 9 | `rt_linux_cmm.h` | 235 | Linux 通用结构 |
| 10 | `none_wfpkt.h` | 183 | NONE OS WFDMA 包管理 |
| 11 | `rt_os.h` | 167 | UTIL/NETIF 模块 OS 抽象 |
| 12 | `mt_linux.h` | 151 | MediaTek Linux 特定 |
| 13 | `diag.h` | 140 | Linux 诊断 |
| 14 | `wbsys_res.h` | 79 | Linux platform device |
| 15 | `none_ctype.h` | 75 | NONE OS ctype |
| 16 | `rt_linux_txrx_hook.h` | 69 | Linux TX/RX hook |
| 17 | `hwifi_main.h` | 66 | 通用抽象（hwif main） |
| 18 | `bb_soc.h` | 55 | 通用抽象（SoC BBU） |
| 19 | `rt_vxworks_type.h` | 34 | VxWorks 类型定义 |
| 20 | `mt7626End.h` | 26 | 空文件（遗留） |
| 21 | `os_vxTimer.h` | 20 | VxWorks 定时器（空） |
| | **总计** | **8252** | |

---

## 2. 每文件功能分析（前 30 行 + 全局扫描）

### 2.1 Linux 适配

#### `rt_linux.h`（1458 行）— **Linux 主抽象层**
- `#include <linux/module.h>`, `<linux/pci.h>`, `<linux/netdevice.h>` 等
- 定义 `NDIS_STATUS`（int）、`NDIS_PACKET`（char）、`NDIS_STATUS_SUCCESS`（0x00）等 NDIS 兼容类型
- `OS_NDIS_SPIN_LOCK` = `spinlock_t`
- `OS_PACKET` = `NDIS_PACKET`
- `OS_NDIS_MINIPORT_TIMER` = `struct timer_list`
- 包含大量 Linux 内核适配宏和 inline 函数

#### `rt_linux_cmm.h`（235 行）— **Linux 通用结构**
- "Common OS structure/definition in LINUX whatever OS ABL"
- 关键定义：`#define NDIS_SPIN_LOCK  OS_NDIS_SPIN_LOCK`
- 在 Linux 上桥接 NDIS 自旋锁到 `OS_NDIS_SPIN_LOCK`（即 `spinlock_t`）

#### `trace.h`（1574 行）— **Linux trace 事件**
- `#define TRACE_SYSTEM mtk_wifi`
- `#include <linux/tracepoint.h>`
- Linux ftrace/tracepoints 专用，与 OS 抽象无关

#### `diag.h`（140 行）— **Linux 诊断**
- 使用 `/proc/ctcwifi` procfs 接口
- `#include <linux/time.h>`, `<linux/rtc.h>`

#### `wbsys_res.h`（79 行）— **Linux platform device**
- `#include <linux/of_irq.h>`
- OF device tree platform driver 资源

#### `mt_linux.h`（151 行）— **MediaTek Linux 特定**
- BSD 许可证，MediaTek 版权
- MTK 特定 Linux 适配

---

### 2.2 VxWorks 适配

#### `rt_vxworks_type.h`（34 行）— **VxWorks 类型定义**
- "Put platform dependent declaration here"
- 定义 `u32`, `RTMP_STRING`, `UINT32`, `INT32` 等基本类型
- 非常小，仅做类型重定义

#### `os_vxTimer.h`（20 行）— **VxWorks 定时器**
- "vxworks OS dependence function for TPWD UMAC Layer define"
- **空文件**，仅有头文件守卫，无实际内容

---

### 2.3 NONE OS 抽象层（Ralink 时代的"无 OS"模式）

#### `rt_none.h`（1492 行）— **NONE OS 主抽象层**
- 文件注释说"Module Name: rt_linux.h"（复制粘贴的遗留问题），但 `#ifndef __RT_NONE_H__`
- `#undef LINUX` / `#undef __KERNEL__` — 明确取消 Linux 内核模式
- 使用标准 C 库：`<stdarg.h>`, `<stddef.h>`, `<stdlib.h>`, `<stdio.h>`, `<time.h>`
- 包含 `none_ctype.h`, `none_type.h`, `none_cmm.h`
- 完整定义了 NDIS 兼容数据结构和 OS 抽象操作函数表

#### `none_type.h`（372 行）— **NONE OS 类型定义**
- `bool`, `__s8`/`__u8` 到 `__s64`/`__u64`, `u32`/`s32` 等
- `DEVICE_RES()`, `LE32_TO_CPU()` 等宏
- `none_net_device`, `none_pci_dev`, `none_semaphore` 等模拟结构体

#### `none_cmm.h`（311 行）— **NONE OS 通用结构**
- "Common OS structure/definition in NONE OS whatever OS ABL"
- Ralink Technology Inc. 版权（2002）
- 定义 `PKT_STATE`, `OS_PKT` 结构体，`OS_PKT ALLOC`/`FREE` 宏等

#### `none_ctype.h`（75 行）— **NONE OS ctype 实现**
- 自实现 `isalnum`, `isalpha`, `isdigit` 等 ctype 函数
- 因为不在内核环境，不能依赖 Linux 的 `<linux/ctype.h>`

#### `none_wfpkt.h`（183 行）— **NONE OS WFDMA 包管理**
- WFDMA 预留包管理：`NUM_WFDMA_RESRV_PKT_PER_TYPE` 等

---

### 2.4 通用抽象（跨 OS 共享）

#### `rt_os.h`（167 行）— **UTIL/NETIF 模块 OS 抽象**
- "Put all OS related definition/structure/MACRO here"
- "Used in UTIL/NETIF module"
- 包含 `rt_config.h`，是更高层的封装

#### `rt_drv.h`（604 行）— **虚拟 OS 抽象层**
- "Put all virtual OS related definition/structure/MACRO here except standard ANSI C function"
- "No any OS related definition/MACRO is defined here" — 不依赖特定 OS
- 纯虚 OS 抽象：定义 `RALINK_TIMER_STRUCT`, `NDIS_SPIN_LOCK` 的使用方（结构体成员）但不定义其底层实现

#### `hwifi_mac.h`（684 行）— **HWIFI MAC 层**
- 条件判断：`#if !(defined(LINUX) || defined(NONE))` → `#define LINUX`
- 同时支持 `LINUX` 和 `NONE` 两种编译目标
- MAC 层硬件接口抽象

#### `hwifi_main.h`（66 行）— **HWIFI 主头文件**
- `#include "os/hwifi_mac.h"`
- WED（Wireless Engine Dispatch）参数宏和 PCI 状态操作枚举

#### `pkt_meta.h`（457 行）— **Packet Meta 信息**
- 注释明确说明 Linux 和 VxWorks 的差异
- 定义 `skb->cb[]` 复用的 packet meta 字段布局

#### `bb_soc.h`（55 行）— **SoC BBU 轮询模式**
- 使用 `RALINK_TIMER_STRUCT`, `NDIS_SPIN_LOCK`, `DECLARE_TIMER_FUNCTION`
- TC3162 SoC 中断控制

#### `rt_linux_txrx_hook.h`（69 行）— **TX/RX Hook 框架**
- `WLAN_HOOK_FIRST`...`WLAN_HOOK_RX_DRIVER_FORWARD` 等 hook 点枚举
- 虽然是 Linux 头文件，但 hook 框架本身是通用设计

#### `mt7626End.h`（26 行）— **TP-LINK mt7628 字节序**
- 仅有头文件守卫，**空文件**（遗留占位）

---

## 3. 分类汇总

| 类别 | 文件 | 总行数 |
|------|------|--------|
| **Linux 适配** | `rt_linux.h`, `rt_linux_cmm.h`, `trace.h`, `diag.h`, `wbsys_res.h`, `mt_linux.h` | **3637** |
| **VxWorks 适配** | `rt_vxworks_type.h`, `os_vxTimer.h` | **54** |
| **NONE OS 抽象** | `rt_none.h`, `none_type.h`, `none_cmm.h`, `none_ctype.h`, `none_wfpkt.h` | **2433** |
| **通用抽象** | `rt_os.h`, `rt_drv.h`, `hwifi_mac.h`, `hwifi_main.h`, `pkt_meta.h`, `bb_soc.h`, `rt_linux_txrx_hook.h`, `mt7626End.h` | **2128** |
| **总计** | 21 个文件 | **8252** |

---

## 4. `rt_none.h` NDIS 类型定义详析

`rt_none.h`（1492 行）是 Ralink 时代的"无 OS"抽象层，包含一整套 NDIS（Network Driver Interface Specification）兼容的类型定义：

### 类型定义（typedef）

| 行号 | 定义 | 对应类型 |
|------|------|----------|
| 350 | `PNDIS_PACKET` | `void *` |
| 351 | `NDIS_PACKET` | `char` |
| 352 | `PPNDIS_PACKET` | `PNDIS_PACKET *` |
| 353 | `NDIS_PHYSICAL_ADDRESS` | `ra_dma_addr_t` |
| 354 | `PNDIS_PHYSICAL_ADDRESS` | `ra_dma_addr_t *` |
| 355 | `NDIS_HANDLE` | `void *` |
| 356 | `PNDIS_BUFFER` | `char *` |
| 502 | `OS_PACKET` | `NDIS_PACKET`（即 `char`） |
| 503 | `OS_PHYSICAL_ADDRESS` | `NDIS_PHYSICAL_ADDRESS` |
| 505 | `OS_NDIS_SPIN_LOCK` | `OS_LOCK`（`none_semaphore` 的 `oslock` 字段） |
| 508 | `OS_NDIS_MUTEX` | `struct mutex`（模拟的） |
| 788 | `NDIS_MINIPORT_TIMER` | `struct RtmpNoneTimer` |

### 宏定义（#define）

| 行号 | 宏 | 值/含义 |
|------|-----|---------|
| 326 | `NDIS_STATUS` | `INT` |
| 416 | `NDIS_STATUS_SUCCESS` | `0x00` |
| 417 | `NDIS_STATUS_FAILURE` | `0x01` |
| 418 | `NDIS_STATUS_INVALID_DATA` | `0x02` |
| 419 | `NDIS_STATUS_RESOURCES` | `0x03` |
| 420 | `NDIS_STATUS_PKT_REQUEUE` | `0x04` |
| 421 | `NDIS_STATUS_MORE_PROCESSING_REQUIRED` | `0x05` |
| 422 | `NDIS_STATUS_TIMEOUT` | `0x06` |
| 425 | `NDIS_SET_PACKET_STATUS` | `do {} while (0)`（空操作） |
| 446–450 | `NDIS_PACKET_TYPE_*` | 包类型常量（Directed=0, Multicast=1, Broadcast=2, AllMulticast=3, Promiscuous=4） |
| 603 | `NDIS_MUTEX` | `OS_NDIS_MUTEX` |
| 604 | `NDIS_SPIN_LOCK` | `OS_NDIS_SPIN_LOCK` |
| 1059 | `RELEASE_NDIS_PACKET` | 释放包的宏 |
| 1063 | `RELEASE_NDIS_PACKET_IRQ` | IRQ 上下文中释放包的宏 |
| 1073 | `OSPKT_TO_RTPKT` | OS 包转 Ralink 包指针 |

### 计数汇总

- **NDIS typedef**: **10 个**（含 `OS_PACKET`、`OS_NDIS_SPIN_LOCK` 等 OS 别名）
- **NDIS #define 状态码**: **7 个**（SUCCESS..TIMEOUT）
- **NDIS #define 包类型**: **5 个**
- **NDIS 宏函数**: **4 个**（`SET_PACKET_STATUS`, `RELEASE_NDIS_PACKET`, `RELEASE_NDIS_PACKET_IRQ`, `OSPKT_TO_RTPKT`）
- **NDIS 别名宏**: **2 个**（`NDIS_MUTEX`, `NDIS_SPIN_LOCK`）

**总计约 28 个 NDIS 兼容定义**。

### 与 `rt_linux.h` 的对比

`rt_linux.h` 中的 NDIS 定义与 `rt_none.h` **高度同构**：
- 同样的 `NDIS_PACKET` = `char` / `PNDIS_PACKET` = `void *` 模式
- 同样的 7 个 `NDIS_STATUS_*` 状态码和 5 个 `NDIS_PACKET_TYPE_*`
- 核心差异在于底层实现：`rt_linux.h` 的 `OS_NDIS_SPIN_LOCK` = `spinlock_t`（内核自旋锁），而 `rt_none.h` 的 `OS_NDIS_SPIN_LOCK` = `OS_LOCK`（模拟信号量）

这表明 Ralink/MediaTek 的驱动设计模式是：**在 NDIS 抽象接口之上编写驱动核心代码，通过 `rt_linux.h` / `rt_none.h` / `rt_vxworks_type.h` 提供底层 OS 适配**。`rt_none.h` 是最简单的实现——用普通 C 库函数模拟内核 API，便于在非 Linux 环境（如 bootloader、用户态测试）编译。

---

## 5. 架构总结

```
┌─────────────────────────────────────────────────────────┐
│                    驱动核心代码                          │
│           (依赖 NDIS 抽象接口，不直接调 OS API)           │
├─────────────────────────────────────────────────────────┤
│   rt_os.h / rt_drv.h / hwifi_mac.h / pkt_meta.h        │
│   通用抽象层（跨 OS 共享的结构体、宏、虚 OS 类型）        │
├──────────────────────┬──────────────────┬──────────────┤
│    rt_linux.h        │   rt_none.h      │  rt_vxworks  │
│    rt_linux_cmm.h    │   none_cmm.h     │  _type.h     │
│    trace.h / diag.h  │   none_type.h    │  os_vxTimer  │
│    wbsys_res.h       │   none_ctype.h   │  .h          │
│    mt_linux.h        │   none_wfpkt.h   │              │
├──────────────────────┴──────────────────┴──────────────┤
│   Linux 内核          │   无 OS / 用户态   │  VxWorks   │
└─────────────────────────────────────────────────────────┘
```
