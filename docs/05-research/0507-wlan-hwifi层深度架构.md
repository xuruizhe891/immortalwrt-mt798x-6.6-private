# wlan_hwifi 层深度架构文档

> **版本**: v9.2 | **日期**: 2026-06-30 | **设备**: TL-7DR7230 v2 (MT7988D + MT7992 WiFi 7 SoC)
> **阅读范围**: wlan_hwifi 层全部源文件
> **仓库**: neptune/wlan_driver/wlan_hwifi
> **驱动**: mt_wifi7

---

## 目录

1. [hwifi 架构概览](#1-hwifi-架构概览)
2. [PCIe DMA 引擎](#2-pcie-dma-引擎)
3. [RRO (RX Reorder) 重排序机制](#3-rro-rx-reorder-重排序机制)
4. [WED at hwifi 层](#4-wed-at-hwifi-层)
5. [BMAC/FMAC 芯片抽象](#5-bmacfmac-芯片抽象)
6. [MT7992 hwifi 驱动](#6-mt7992-hwifi-驱动)
7. [MCU 通信框架](#7-mcu-通信框架)
8. [connac_if 连接抽象接口](#8-connac_if-连接抽象接口)
9. [调试工具与入口](#9-调试工具与入口)
10. [BESRA 描述符格式](#10-besra-描述符格式)
11. [故障诊断指南](#11-故障诊断指南)

---

## 0. hwifi 在 mt_wifi7 全栈中的定位

> 来源：旧研究 07-包-mt_wifi7-驱动架构.md 第 1.4 节 + 源码核实

wlan_hwifi 是 mt_wifi7 的底层硬件抽象层，但不是独立存在的——它是四层驱动栈的第三层：

```
mt_wifi_cmn (AutoLoad 60) — GPL 符号兼容层，420行，mt_ktime_get 等内核 API 包装
    ↑
mt_wifi7 (AutoLoad 61) — 核心 AP 驱动，编译 mt_wifi_ap/ → mt_wifi.ko，约 250K+ 行
    ↑
mt_hwifi (AutoLoad 62) — HW 抽象层，编译 wlan_hwifi/ → mtk_hwifi.ko + mt7992.ko
    ↑
WARP/WED (mtk_warp.ko) — 硬件加速引擎，与 hwifi 通过 wed_proxy 桥接
```

**与上层 mt_wifi7 的桥接**：mt_wifi 层通过 `arch_ops->hw_tx = hwifi_tx_data`（mt7992.c:13423）将 TX 数据帧传入 hwifi 层。hwifi_tx_data()（hwifi_main.c:1954）从 `RTMP_ADAPTER` 和 `TX_BLK` 提取 `mtk_mac_dev`、`mtk_mac_sta`、`mtk_mac_txq` 等 hwifi 结构后，最终调用 `mtk_ge_tx_data()`（mac_ops_connac.c:145，注册于 mac_ops.c:385）完成 DMA 描述符填充和总线传输。这条桥接链是**源码中唯一的 TX 数据通路**——从 Linux ndo_start_xmit 到 PCIe DMA ring 的全部跳数。

**编译产出**：`mtk_hwifi.ko`（框架）+ `mt7992.ko`（MT7992 芯片驱动，编译自 `wlan_hwifi/chips/mt7992/mt7992.c`，1739行）。注意这与 mt_wifi 层中 `mt_wifi/chip/mt7992/mt7992.c`（13528行）是两套独立代码——前者是 hwifi 层的芯片抽象，后者是 mt_wifi 层的芯片主逻辑。

**模块加载顺序**：`mt_wifi_cmn`(60) → `mtk_warp`(60) → `mt_wifi`(61) → `mt_hwifi`(62)。`mtwifi_reinstall()` 脚本严格执行 `rmmod mtk_warp_proxy → rmmod mtk_warp → rmmod mt_wifi → modprobe mt_wifi → modprobe mtk_warp → modprobe mtk_warp_proxy` 序列。

---

## 1. hwifi 架构概览

### 1.1 四层架构

wlan_hwifi 是 mt_wifi7 的底层硬件抽象层（Hardware Wi-Fi Interface），提供从 PCIe 总线到 Wi-Fi 芯片的统一抽象。整体分为四层：

```
┌─────────────────────────────────────────────────────────────────┐
│                    mac_if (MAC 接口层)                           │
│  对外提供 mtk_mac_ops：start/stop/add_bss/add_sta/tx_data/...   │
│  支持两种接口：MTK_INTERFACE_MAC80211 / MTK_INTERFACE_CONNAC     │
├─────────────────────────────────────────────────────────────────┤
│                    chips (芯片抽象层)                             │
│  BMAC (WiFi6/BE 硬件) + FMAC (旧版 Wi-Fi 硬件)                    │
│  TXD/TXP/RXD 描述符格式、TX Free Done 事件处理                    │
│  芯片注册：mt7992.c / mt799a.c / mt7990.c / mt7991.c             │
├─────────────────────────────────────────────────────────────────┤
│                    mcu (MCU 固件通信层)                            │
│  WM (Wi-Fi MAC 协议) / WA (TX 卸载) / WO (RX 重排序) / DSP (PHY)  │
│  固件下载 (FWDL)、命令/事件传输、序列号管理                       │
├─────────────────────────────────────────────────────────────────┤
│                    bus (总线抽象层)                                │
│  PCIe DMA 引擎 (mtk_pci_dma.c) — 描述符环管理                    │
│  RRO (RX Reorder Offload) — HW 层重排序                          │
│  WED (Wi-Fi Ethernet DMA) — 与 WHNAT 的桥接                      │
│  NPU (网络处理器虚拟总线)                                         │
└─────────────────────────────────────────────────────────────────┘
```

### 1.2 核心数据结构

**全局驱动结构** (`struct mtk_hwifi_drv`, `main.c:43`):
```c
static struct mtk_hwifi_drv hwifi_drv;  // 全局唯一实例

struct mtk_hwifi_drv {
    struct mtk_interface_mgmt inf;   // MAC 接口管理器
    struct mtk_bus_mgmt bus;         // 总线管理器
    struct mtk_chip_mgmt chips;      // 芯片管理器
    struct mtk_wsys_mgmt wsys;       // Wi-Fi 系统管理器 (全局 IDR 池)
    struct dentry *debugfs_dir;      // debugfs 根目录
};
```

**设备结构** (`struct mtk_hw_dev`, `core.h:417`):
```c
struct mtk_hw_dev {
    struct mtk_idr_entry sys_idx;      // 系统唯一 ID
    unsigned long state;               // HWIFI_STATE_RUNNING/SCANNING/RESTART/...
    unsigned long flags;               // HWIFI_FLAG_HW_AMSDU/RXD_PARSER/...
    void *if_dev;                      // 上层 MAC 接口设备指针
    struct device *dev;                // 内核设备
    struct mtk_chip_drv *chip_drv;     // 芯片驱动
    struct mtk_interface_ops *inf_ops; // MAC 接口回调
    struct mtk_mcu_ctrl mcu_ctrl;      // MCU 控制 (WM/WA/WO/DSP)
    struct mtk_hw_ctrl hw_ctrl;        // 硬件控制 (TK/BSS/STA/PHY 管理)
    struct mtk_hw_ops hw_ops;          // 硬件回调 (chip-specific)
    struct mtk_dbg_ops *dbg_ops;       // 调试回调
    const struct mtk_mac_ops *dev_ops; // MAC 操作接口
    struct mtk_bus_trans *bus_trans;   // 总线传输 (多总线链表头)
};
```

### 1.3 初始化流程

`main.c` 的模块初始化链:
```
module_init(mtk_hwifi_drv_init)
  ├── debugfs: mtk_hwifi_drv_register_debugfs()
  ├── mtk_bus_init()       → 注册 PCI/WED/NPU 总线驱动
  ├── mtk_interface_init() → 注册 mac80211/connac 接口
  ├── mtk_chip_init()      → 初始化芯片管理器 (IDR)
  └── mtk_wsys_init()      → 初始化 Wi-Fi 系统管理器
```

设备注册流程 (`mtk_hwifi_register_device`):
```
1. mtk_wsys_register_device() → 注册到全局 wsys IDR
2. mtk_hwifi_init_device()
     ├── mtk_hw_chip_reset() + mtk_hw_reset() + mtk_hw_init()
     ├── mtk_mcu_init_device() → WM/WA/WO DSP 初始化
     ├── mtk_hwctrl_init_device() → TK/BSS/STA/PHY IDR 初始化
     └── mtk_dbg_init_device() → debugfs 节点
3. mtk_interface_register_device() → 调用 connac_if / mac80211 注册
```

### 1.4 系统容量限制 (`config.h`)

| 参数 | 值 | 说明 |
|------|-----|------|
| MAX_BAND_NUM | 3 | 最大频段数 (2G/5G/6G) |
| WSYS_CAR_MAX | 4 | 最大 Wi-Fi 卡片数 |
| WSYS_BSS_MAX | 64 | 最大 BSS 数 |
| WSYS_STA_MAX | 1024 | 最大 STA 数 |
| WSYS_MLD_BSS_MAX | 72 | 最大 MLD BSS 数 |
| WSYS_MLD_STA_MAX | 312 | 最大 MLD STA 数 |
| WSYS_PHY_MAX | 8 | 最大 PHY 数 |
| MAX_TRANS_NUM | 16 | 最大总线传输数 |

### 1.5 资源管理框架 (IDR 体系)

所有硬件资源通过 `mtk_idr_mgmt` 统一管理（`utility.h`）：
- **mtk_idr_entry**: 单条资源记录，包含 idx/data/debugfs
- **mtk_idr_mgmt**: IDR 池管理器，维护 [low, high] 范围和计数
- 提供 `mtk_idr_register/unregister/find/replace` 操作
- 每个注册自动关联 debugfs 节点

硬件控制层 (`mtk_hw_ctrl`) 管理的 IDR 池:
- **uwtbl_mgmt**: 单播 WTBL (Wireless Table) 索引
- **group_mgmt**: 组播/广播 WTBL 索引
- **bss_mgmt**: BSS FW 索引
- **mld_remap_mgmt**: MLD 重映射表索引
- **mat_tb_mgmt**: MAC 地址转换表 (MLD/Link 地址)
- **phy_mgmt**: PHY 频段管理器 (每个 PHY 管理 omac/ext_omac/rept_omac)

---

## 2. PCIe DMA 引擎

### 2.1 架构概览

PCIe DMA 引擎由 `bus/mtk_pci_dma.c` (2813行) 实现，是整个 hwifi 层最核心的数据通路组件。

**描述符格式** (`struct pci_dma_desc`, `mtk_pci_dma.h:138`):

> **DMA 引擎的消费者**：`mtk_pci_dma.c` 的 TX/RX 函数被 `mtk_ge_tx_data()`（`mac_ops_connac.c:145`）调用完成数据发送；RX 路径由中断 handler `mtk_pci_dma_irq_handler()` 触发，回调到 `mtk_ge_rx_data()`（`mac_ops.c`）。整条链路：`ndo_start_xmit` → `hwifi_tx_data()`（hwifi_main.c:1954）→ `mtk_ge_tx_data()`（mac_ops_connac.c:145）→ PCIe DMA ring 写入。见 第0节 行 42 的完整桥接链。
>
> **更正**：`hwifi_main.c` 实际位于 `hw_ctrl/` 目录（属于 hw_ctrl 层），不属于 wlan_hwifi 层。本文档属 wlan_hwifi 层分析，引用 `hwifi_main.c` 是因其实现在 hw_ctrl 层、但接口供 wlan_hwifi 层消费。详见 `docs/05-research/0508-HwCtrl硬件控制深度.md`。
```c
struct pci_dma_desc {
    __le32 dw0;  // SDP0 (数据缓冲区物理地址低32位)
    __le32 dw1;  // SDL0/SDL1 + LS + DDONE
    __le32 dw2;  // SDP1 / Token ID
    __le32 dw3;  // SDP0_H/SDP1_H / RX Info / Magic Count
} __packed __aligned(4);
```

### 2.2 TX DMA 描述符 (TXDMAD)

| DW | 字段 | 位 | 说明 |
|----|------|-----|------|
| 0 | SDP0[31:0] | [31:0] | 数据缓冲区物理地址低32位 |
| 1 | SDL1 | [13:0] | 数据段1长度 |
| 1 | LS1 | [14] | 最后一段标志1 |
| 1 | SDL0 | [29:16] | 数据段0长度 |
| 1 | LS0 | [30] | 最后一段标志0 |
| 1 | DDONE | [31] | 描述符完成标志 |
| 2 | SDP1[31:0] | [31:0] | 数据段1物理地址 |
| 3 | SDP0_H | [15:0] | 数据缓冲区物理地址高16位 |
| 3 | SDP1_H | [31:16] | 数据段1物理地址高16位 |

### 2.3 RX DMA 描述符 (RXDMAD)

| DW | 字段 | 位 | 说明 |
|----|------|-----|------|
| 0 | SDP0[31:0] | [31:0] | 接收缓冲区物理地址 |
| 1 | VER | [7] | 版本标识 |
| 1 | TO_HOST | [8] | 发给 Host (vs WA) |
| 1 | SDL0 | [29:16] | 数据长度 |
| 1 | LS0 | [30] | 最后一段 |
| 1 | DDONE | [31] | 完成标志 |
| 2 | SDP0_H[3:0] | [3:0] | 地址高4位 |
| 2 | TOKEN_ID | [31:16] | RX Token ID |

**RRO 3.X 扩展字段**:
- `RXDMAD_V1_RING_INFO` (bit 9-10): 环选择信息
- `RXDMAD_DST_SEL` (bit 11-12): 目标选择 (Host/WA/WO)
- `RXDMAD_PN_CHK_FAIL` (bit 13): PN 检查失败
- `RXDMAD_HEAD_MSDU` (bit 14): MSDU 头部标志
- `RXDMAD_MAGIC_CNT` (bit 28-31): Magic 计数器

**RX 信息 (DW3)**:
- `RXDMAD_CS_STATUS` (bit 0-3): 连接状态
- `RXDMAD_CS_TYPE` (bit 4-7): 连接类型
- `RXDMAD_C/F/UN` (bit 8-10): 控制/分片/单播标志
- `RXDMAD_CSRN` (bit 11-15): 连接序列号
- `RXDMAD_PPE_ENTRY` (bit 16-30): PPE 条目号
- `RXDMAD_PPE_VLD` (bit 31): PPE 条目有效

### 2.4 队列管理

**队列类型**:
| 类型 | 说明 |
|------|------|
| `pci_tx_queue` | TX 环，按 band/AC 分组 |
| `pci_rx_queue` | RX 环，支持多种 RX 处理模式 |

**RX 队列处理算子** (`struct pci_rxq_ops`):
- `data_rxq_ops` — 标准数据接收 (DDone 模式)
- `data_cp_rxq_ops` — 数据拷贝模式
- `rro_rxq_ops` — RRO 路径 (RRO 3.1)
- `evt_rxq_ops` — 事件队列 (WM/WA Event, TX Free Done, SDO Event)
- `ind_cmd_rxq_ops` — 指示命令 (RRO Indication Command)
- `rxdmad_c_rxq_ops` — 特殊 RXDMAD C 队列

**RQ 标志**:
- `RQ_FLAG_INIT_AFTER_FWDL_CPLT` — FW 下载完成后才初始化
- `RQ_FLAG_RX_DATA_COPY` — 使用数据拷贝模式
- `RQ_FLAG_RX_DATA_TKID` — 使用 RX Token ID 管理

**队列分配流程**:
```
pci_dma_alloc_resource()
  ├── 设置中断掩码映射 (int_mask_map[2])
  ├── 分配 TX/RX 队列描述符环 (DMA coherent)
  │   ├── pci_dma_alloc_tx_queue() — txq_num 个 TX 环
  │   ├── pci_dma_tx_alloc_cb() — 每个 TX 槽位的 DMA 控制块
  │   ├── pci_dma_alloc_rx_queue() — rxq_num 个 RX 环
  │   └── pci_dma_rx_alloc_cb() — 每个 RX 槽位的 DMA 控制块
  └── rro_alloc_resource() — RRO 硬件资源
```

### 2.5 TX 数据路径

`mtk_ge_tx_data()` (`mac_ops_connac.c:145`):
```
1. 从 txq 获取 TX_BLK (待发送帧链表)
2. mtk_ge_request_txres() — 请求 TX Token
   ├── BMC 资源 → mtk_tk_bmc_request_entry()
   ├── 高优先级 → mtk_tk_rsv_request_entry()
   └── 普通资源 → mtk_tk_request_entry()
3. dma_sync_single_for_cpu() — Cache 无效化
4. mtk_hw_write_txd() + mtk_hw_write_txp() — 填充 TXD/TXP
5. dma_sync_single_for_device() — Cache 刷新
6. mtk_bus_dma_tx_data_queue() — 排入 DMA 环
```

**Token 管理**:
- TX Token: 16384 个 (MT7992 默认)
- TX BMC Token: 1024 个
- 预留 Token (每 band): 100 个
- Token 池: list_head + idr 管理

#### Token 管理器架构（tk_mgmt.c，1253行）

> 源码：`src/wlan_hwifi/tk_mgmt.c`。管理三个独立池：通用 TX 池（`TK_MGMT_CMM`）、BMC 池（`TK_MGMT_BMC`）、RX 池。

**TX Token 条目**（`tk_mgmt.h:62-88`）：
```c
struct mtk_tk_entry {
    struct list_head list;       // 空闲池链表
    struct sk_buff_head tx_q;    // 待发送 skb 队列
    dma_addr_t dma_addr;         // TXD 物理地址
    u8 *txd_ptr;                 // TXD 虚拟地址（与 tk_entry 连续分配，L1_CACHE_ALIGN）
    u16 wcid;                    // 无线客户端 ID
    u8 band_idx : 4;             // 频段
    u8 is_rsv : 1;               // 是否为预留 token
    u8 rdy : 1;                  // 就绪标志
    // ... tid, hf, amsdu_en, is_fixed_rate 等 TX 属性
};
```

分配时 `TXD + tk_entry` 在同一块 `kzalloc` 中连续分配（`tk_mgmt.c:289`）。

**核心分配/回收**（`tk_mgmt.c:618-634`）：统一从 `tx_cache` 链表头取条目，`list_empty` 为真即 Token 耗尽，返回 NULL 并递增 `request_err_cnt`。回收时根据 `is_rsv` 标志分流：预留 token 回 `rsv_res->cache`，普通 token 回 `tk->tx_cache`（`tk_mgmt.c:448-456`）。

**BMC 独立池**：与通用池共用同一套 `_mtk_tk_request_entry`，但使用独立的 IDR 范围（`"tx_tkinfo_bmc"`）和独立的 `tx_cache` 链表。若 `tx_token_bmc.end == 0` 则 BMC 池不存在（`tk_mgmt.c:867-869`）。

**预留机制**：`mtk_tk_rsv_cache_init()` 从通用池划拨 `rsv_nums` 个 token 到 `rsv_res->cache`，打 `is_rsv = true`。分配时走独立的自旋锁 `rsv_res->lock`。每 band 独立管理预留配额。

**动态调整**：`mtk_tk_res_ctl_req(phy, max_nums, rsv_nums)` 通过 debugfs `echo "band max rsv" > tk_mgmt` 运行时覆写配额上限（`tk_mgmt.c:587-613`）。只改上限，不自动调整缓存量。

**耗尽检测**：`_mtk_tk_check_resource()` 检查 `used < max_nums - rsv_nums` 且 `!list_empty(&tx_cache)`（`tk_mgmt.c:465-481`）。恢复靠 `mtk_tk_release_entry()` 回收后自然补充缓存。

**初始化调用链**：`mtk_tk_mgmt_init()` → `mtk_tk_init()` → 依次初始化 CMM 池、预留池、BMC 池、RX 池。TX token 从 `hwres_cap->tx_token.start/end` 读取硬件范围，RX token 从 `hwres_cap->rx_token`。

### 2.6 中断处理

**中断向量结构** (`pci_irq_vector_data`):
```c
struct pci_irq_vector_data {
    struct mtk_bus_trans *bus_trans;
    char irq_name[32];
    u8 attr;         // VEC_ATTR_TXD_RING / RXD_RING / RX_TFD_RING / ...
    union attr_info info;  // band bitmap 或 MCU bitmap
    u8 isr_map_idx;  // LEGACY_IDX=0 或 RSS_IDX=1
    u8 ring_num;     // 此向量对应的环数量
    u32 ring_id;     // 环 ID 位图
    u32 irq;
    u32 int_ena_mask;
    u32 int_dis_mask;
};
```

**中断属性**:
| 属性 | 值 | 说明 |
|------|-----|------|
| VEC_ATTR_NOUSED | 0 | 未使用 |
| VEC_ATTR_TXD_RING | 1 | TX 数据环中断 |
| VEC_ATTR_RXD_RING | 2 | RX 数据环中断 |
| VEC_ATTR_RX_TFD_RING | 3 | TX Free Done 环中断 |
| VEC_ATTR_TX_CMD_RING | 4 | TX 命令环中断 |
| VEC_ATTR_RX_EVT_RING | 5 | RX 事件环中断 |
| VEC_ATTR_TX_FWDL_RING | 6 | 固件下载环中断 |
| VEC_ATTR_RRO_RSS | 7 | RRO RSS 中断 |
| VEC_ATTR_LUMP | 8 | 集中式中断 |

**MSI 配置** (MT7992): 通过 `WF_WFDMA_EXT_WRAP_CSR_MSI_INT_CFG0~3` 寄存器，将各 ring 映射到 MSI 向量。

**中断流程**:
```
pci_dma_irq_handler()  (注册为 Linux IRQ handler)
  ├── 读取中断状态寄存器
  ├── 遍历 isr_map 中的 NAPI 对象
  ├── 对于每个触发的环:
  │   ├── napi_schedule() → NAPI poll
  │   ├── pci_dma_rx_process() 或 TX 完成处理
  │   └── 对于 RX: mtk_bus_rx_process() → mtk_hw_rx_pkt/rx_event
  └── 清除中断
```

**软件中断**:
- MCU-to-Host 软件中断: `mcu2host_sw_int_sta_addr`
- SER/WDT 中断: 由 `int_ser_mask` / `mcu2host_sw_wdt_ser_mask` 控制
- NAPI 处理: `swi_napi`

---

## 3. RRO (RX Reorder) 重排序机制

### 3.1 概述

RRO (RX Reorder Offload) 是 MTK Wi-Fi 硬件的关键特性，将 802.11 帧重排序卸载到硬件完成。hwifi 层负责 RRO 硬件初始化、状态管理和异常处理。

**RRO 模式** (`enum`, `mtk_rro.h:56`):
| 模式 | 值 | 说明 |
|------|-----|------|
| HW_RRO_OFF | 0 | RRO 关闭 |
| HW_RRO_V3_0_PRE_LINK | 1 | RRO 3.0 预链接 (Token 链表管理) |
| HW_RRO_V3_0_BUF_PG | 2 | RRO 3.0 缓冲页模式 |
| HW_RRO_V3_0_BUF_PG_DBG | 3 | RRO 3.0 调试模式 |
| HW_RRO_V3_1_BUF_PG_EMUL | 4 | RRO 3.1 模拟模式 |
| HW_RRO_V3_1 | 5 | RRO 3.1 正式版 (MT7992 默认) |

### 3.2 RRO 会话管理

**关键结构**:
```c
struct hw_rro_cfg {
    // BA Bitmap Cache: 每个会话的 BA 位图 (HW_RRO_BA_BITMAP_CR_CNT=2个CR)
    void *ba_bitmap_cache_va[2];
    dma_addr_t ba_bitmap_cache_pa[2];

    // Address Element: 每个会话的数据包地址链接表 (HW_RRO_ADDR_ELEM_CR_CNT=128个CR)
    void *addr_elem_alloc_va[128];
    dma_addr_t addr_elem_alloc_pa[128];

    // MSDU Page: RRO 3.1 引入的 MSDU 页管理 (HW_RRO_MSDU_PG_CR_CNT=8)
    void *msdu_pg_alloc_va[8];
    dma_addr_t msdu_pg_alloc_pa[8];

    u16 session_cnt;   // 最大会话数: MAX_HW_RRO_SESSION_CNT=1024
    u16 win_sz;        // 窗口大小: MAX_HW_RRO_WIN_SIZE=1024
};
```

**会话 ID**: `rro_get_se_id(wcid, part_id)` — 由 WCID + 分区 ID 组合。

### 3.3 RRO 数据流

**正常路径** (RRO 3.1, `rro_rxq_ops`):
```
HW 完成重排序
  ↓
RXDMAD 描述符到达 RX RRO Ring (Q_RX_DATA_RRO)
  ↓ 中断 → NAPI poll
pci_dma_rx_process()
  ↓
rro_rxq_ops.get_data() → 解析 RXDMAD → 写入 mtk_bus_rx_info
rro_rxq_ops.process() → skb 分配 → mtk_bus_rx_process()
  ↓
Q_RX_DATA 路径 → mtk_hw_rx_pkt() → 驱动层处理
```

### 3.4 指示命令 (Indication Command)

RRO 硬件通过 Indication Command Ring 向驱动报告状态：
```
Indication Command (IND_REASON)
  ├── IND_REASON_STEP_ONE (0) — 新帧到达
  ├── IND_REASON_REPEAT (1) — 重复帧
  ├── IND_REASON_OLDPKT (2) — 过期帧
  ├── IND_REASON_WITHIN (3) — 窗口内帧
  ├── IND_REASON_SURPASS (4) — 超出窗口
  ├── IND_REASON_SURPASS_BY_BAR (5) — BAR 触发超出
  ├── IND_REASON_SURPASS_BIG_SN_GAP (6) — 大序列号跳变
  ├── IND_REASON_DISCONNECT (7) — 断连
  ├── IND_REASON_CANNOT_DO_REORDER (8) — 无法重排序
  ├── IND_REASON_TIMEOUT_STEP_ONE (9) — 超时 flush
  ├── IND_REASON_TIMEOUT_FLUSH_ALL (10) — 超时全部 flush
  ├── IND_REASON_BUF_RUN_OUT (11) — 缓冲区耗尽
  └── IND_REASON_PN_CHK_FAIL (13) — PN 检查失败
```

**处理流程**:
```
Q_RX_IND → ind_cmd_rxq_ops
  ├── 解析 ind_cmd 结构 (se_id, start_sn, ind_reason, ind_cnt)
  ├── get_addr_elem() → 获取地址元素链表
  ├── 遍历链表: 提交每个数据包到驱动
  └── 更新 BA session 表 (ack_sn)
```

### 3.5 Token 状态机

RRO 预链接模式使用 token 状态：
- `TOKEN_STATE_NONE` (0) — 空闲
- `TOKEN_STATE_IN_RRO` (1) — 在 RRO 处理中
- `TOKEN_STATE_IN_FREE_POOL` (2) — 空闲池

Token 链表管理:
```
fp_head → token_N → token_N+1 → ... → token_M
                                    ↑ tail_sid
```

### 3.6 MSDU 页管理 (RRO 3.1)

RRO 3.1 引入 MSDU 页 (MSDU Page) 机制：
- `struct msdu_info_page`: 每页 5 个 HIF RXD
- `struct hif_rxd`: 包含完整的 RX 描述符信息
- MSDU 页链表: `pg_hash_head[MSDU_PAGE_HASH_SIZE=127]`
- 每 CR 的 MSDU 页大小: `HW_RRO_MSDU_PG_SIZE_PER_CR = 0x10000`

---

## 4. WED at hwifi 层

### 4.1 WED 架构

WED (Wi-Fi Ethernet DMA) 是 MTK SoC 内部的数据加速引擎。hwifi 层通过 `mtk_wed.c` (1472行) 实现与 WED 驱动的桥接。

**WED 虚拟总线** (`struct wed_trans`, `mtk_wed.h:78`):
```c
struct wed_trans {
    union { struct pci_trans trans; } u;  // 真实 PCI 总线
    char irq_name[32];
    u32 bus_type;
    u32 irq;
    bool enable;
    u8 wed_ver;         // WARP 主版本
    u8 wed_sub_ver;     // WARP 子版本
    const struct mtk_bus_io_ops *io_ops;   // 真实总线的 IO 操作（备份）
    const struct mtk_bus_dma_ops *dma_ops; // 真实总线的 DMA 操作（备份）
    struct wifi_hw *wifi_hw;  // WHNAT 层硬件句柄
};
```

### 4.2 WED 与 HIF TXD 版本

**版本映射表** (`wed_hif_txd_info_list`):
| WARP 版本 | 主版本 | 子版本 | HIF TXD 版本 |
|-----------|--------|--------|-------------|
| WARP_V1_0 | 1 | 0 | HIF_TXD_V0_0 |
| WARP_V2_0 | 2 | 0 | HIF_TXD_V0_0 |
| WARP_V2_1 | 2 | 1 | HIF_TXD_V0_0 |
| WARP_V2_2 | 2 | 2 | HIF_TXD_V0_0 |
| WARP_V2_3 | 2 | 3 | HIF_TXD_V0_1 |
| WARP_V3_0 | 3 | 0 | HIF_TXD_V2_1 |
| WARP_V3_1 | 3 | 1 | HIF_TXD_V2_1 |

### 4.3 I/O 代理模式

WED 的 IO 操作通过代理模式实现：
```c
wed_io_read():
  1. 调用 warp_proxy_read() — WED 驱动代理读
  2. 如果返回 WED_INVAL → 回退到真实总线 (pci_read)
  
wed_io_write():
  1. 调用 warp_proxy_write() — WED 驱动代理写
  2. 如果返回 WED_INVAL → 回退到真实总线 (pci_write)
```

### 4.4 WED 与 WHNAT 的关系

```
                    ┌──────────────┐
                    │   WHNAT      │  (Wi-Fi HW NAT — 数据面加速)
                    │  (warp.ko)   │
                    └──────┬───────┘
                           │ warp_proxy_read/write
                           │ wifi_hw 句柄
            ┌──────────────┼──────────────┐
            │              │              │
    ┌───────▼──────┐ ┌────▼─────┐ ┌─────▼──────┐
    │  WED TX 卸载  │ │WED RX    │ │WED 寄存器   │
    │  (数据发送)   │ │(数据接收)│ │  (间接)     │
    └──────────────┘ └──────────┘ └────────────┘
            │              │              │
    ┌───────▼──────────────▼──────────────▼───────┐
    │           mtk_wed.c (hwifi 层)               │
    │  - wed_io_ops (IO 代理)                      │
    │  - wed_config_atc() (ATC 配置)               │
    │  - HIF TXD/TXP 版本协商                      │
    └──────────────────────┬──────────────────────┘
                           │
                    ┌──────▼──────┐
                    │  mtk_pci.c  │  (真实 PCIe 总线)
                    └─────────────┘
```

### 4.5 多总线支持

hwifi 层原生支持多总线架构 (Multi-BUS):
```c
enum node_type {
    MASTER_NODE = BIT(0),   // 主总线节点 (通常 PCIe0)
    SLAVE_NODE  = BIT(1),   // 从总线节点 (通常 PCIe1)
    DISABLE_NODE = BIT(2),  // 禁用
    SHRINK_NODE = BIT(3),   // 压缩模式
};
```

`bus.c` 中的组管理:
- `mtk_bus_trans_group()` — 将 slave 挂接到 master 的 `next` 链表
- `mtk_bus_dma_match()` — 通过 `pci_chip_dma_match()` 确认匹配

---

## 5. BMAC/FMAC 芯片抽象

### 5.1 两种 MAC 类型

| 类型 | 值 | 说明 | 使用芯片 |
|------|-----|------|---------|
| MAC_TYPE_FMAC | 1 | Full MAC (旧版) | MT7915/MT7916 |
| MAC_TYPE_BMAC | 2 | Broadcom-style MAC (新版) | MT7990/MT7992/MT7993 |

### 5.2 BMAC (WiFi6/BE 硬件)

**文件**: `chips/bmac.c` (35KB) + `chips/bmac_connac.c` (54KB)

BMAC 使用 BESRA 描述符格式（详见第10章）。

**BMAC RXD 分组结构** (5个分组):
| 分组 | 位掩码 | DW 范围 | 内容 |
|------|--------|---------|------|
| G0 | 0x01 | DW0-DW7 | 基础信息: 字节数、WCID、BSSID、TID、频段等 |
| G1 | 0x02 | DW10-DW13 | 安全: 加密信息、Key ID、ICV/TKIP 错误 |
| G2 | 0x04 | DW14-DW15 | PHY 信息: 速率、NSS、带宽、RCPI |
| G3 | 0x08 | DW16-DW17 | 扩展: PPE、帧控制 |
| G4 | 0x10 | DW6-DW9 | RX Vector: MIMO、STBC、GI 等 |
| G5 | 0x20 | DW18-DW47 | BE 扩展: EHT 信息、时间戳等 |

**BMAC TX Free Done 版本**:
| 版本 | 结构 | DW 数 | 说明 |
|------|------|-------|------|
| V0 | bmac_tx_free_v0 | 2+token[] | 基础格式 |
| V4 | bmac_tx_free_v4 | 3+token[] | 增加 info DW |
| V7 | bmac_tx_free_v7 | 4+token[] | 扩展格式 |

**BMAC TXS** (`struct bmac_txs`): 4 DW + info[] 可变长

**BMAC SDO Event**: 事件框架，支持 BA Trigger (0x0) 和 Cache Override (0x1)

### 5.3 FMAC (旧版 Wi-Fi 硬件)

**文件**: `chips/fmac.c` + `chips/fmac_connac.c`

FMAC 使用 MediaTek 专有 TXD/RXD 格式：
- `MT_TXD_SIZE = 8*4 = 32 bytes`
- `MT_RXD _DW0~DW4` — 5 DW 基础 RXD
- `fmac_rxv` — RX Vector (20 DW, 包含 P-RXV 和 C-RXV)

**FMAC TX Free Do ne**:
| 版本 | 结构 | Token 宽度 |
|------|------|-----------|
| V0 | fmac_tx_free_v0 | 16-bit |
| V3 | fmac_tx_free | 32-bit |

### 5.4 Mac TXD/TXP 结构

公共结构 (`chips/mac.h`):
```c
// HIF TXP (Host Interface TX Payload Descriptor)
struct hif_txp {
    __le16 flags;                          // 标志
    __le16 token;                          // Token ID
    u8     bss_idx;                        // BSS 索引
    __le16 rept_wds_wcid;                  // Repeater/WDS WCID
    u8     nbuf;                           // 缓冲区数量
    __le32 buf[MT_TXP_MAX_BUF_NUM=6];      // 缓冲区物理地址
    __le16 len[MT_TXP_MAX_BUF_NUM=6];      // 缓冲区长度
} __packed __aligned(4);

// 大小:
#define MAC_TXP_SIZE  (8*4)    // 32 bytes
#define HIF_TXP_SIZE  (11*4)   // 44 bytes (V1)
#define HIF_TXP_V2_SIZE (24*4) // 96 bytes (V2)
#define HIF_TXP_V3_SIZE (23*4) // 92 bytes (V3)
```

### 5.5 Ops 初始化

`bmac_ops_init()` 根据 MAC 类型填充 `mtk_hw_ops`:
```c
void bmac_ops_init(struct mtk_hw_dev *dev) {
    // 根据芯片类型:
    // - FMAC: fmac_write_txd / fmac_write_txp
    // - BMAC: bmac_write_txd / bmac_write_txp
    // 根据 HIF TXD 版本选择:
    //   HIF_TXD_V0_0 → bmac_write_hif_txd
    //   HIF_TXD_V2_X → bmac_write_hif_txd_v2
    //   HIF_TXD_V3_0 → bmac_write_hif_txd_v3
}
```

---

## 6. MT7992 hwifi 驱动

### 6.1 MT7992 芯片概述

**MT7992** 是 MediaTek WiFi7 三频 (2G+5G+6G) 4T4R 芯片，通过 PCIe 连接主机 SoC (MT7988D)。

**芯片 ID**: `0x7992`

**配置参数** (`mt7992.c`):
| 参数 | 默认值 | 说明 |
|------|--------|------|
| mac_type | MTK_INTERFACE_CONNAC | MAC 接口类型 |
| option_type | 动态 | 选项类型 (见 option table) |
| intr_option_set | 动态 | 中断选项集 |
| rro_mode | HW_RRO_V3_1 | RRO 模式 |
| sdb_band_sel | MT7992_SDB_BAND_SEL_DEFAULT | SDB 频段选择 |

### 6.2 Token 配置

**MT7992 SW Token 分配** (`mt7992.h`):
```
正常模式:
  SW TX Token:       16384  (start=0)
  SW TX Token/band:  16384
  SW TX BMC Token:   1024   (start=16384)
  SW RX Token:       3104   (4个 legacy RX Ring)
  SW RRO RX Token:   32768

内存压缩模式 (CONFIG_HWIFI_MEM_SHRINK):
  SW TX Token:       12288
  SW TX Token/band:  12288
  SW TX BMC Token:   1024
  SW RX Token:       800    (2个 legacy RX Ring)
  SW RRO RX Token:   5200

预留 Token/band:     100
```

### 6.3 固件文件

```c
#define MT7992_FIRMWARE_WA    "WIFI_MT7992_WACPU_RAM_CODE_1_1.bin"
#define MT7992_FIRMWARE_WM    "WIFI_RAM_CODE_MT7992_1_1.bin"
#define MT7992_FIRMWARE_WM_TM "WIFI_RAM_CODE_MT7992_1_1_TESTMODE.bin"
#define MT7992_ROM_PATCH      "WIFI_MT7992_PATCH_MCU_1_1_hdr.bin"
#define MT7992_FIRMWARE_DSP   "WIFI_MT7992_PHY_RAM_CODE_1_1.bin"
```

### 6.4 MT7992 MSI 中断配置

`_mt7992_pdma_msi_int_config()` 配置 4 个 MSI 配置寄存器:
- **MSI_CFG0**: RX TFD Ring (TX Free Done) + RX EVT Ring (WM/WA Event)
- **MSI_CFG1**: TX Ring (BAND0/BAND1 各自的 TX Ring ID 范围)
- **MSI_CFG2**: TX CMD Ring (WM/WA) + FWDL TX Ring
- **MSI_CFG3**: RX Ring + TX Ring 高位

### 6.5 MT7992 PCIe 识别

```c
get_rid_value(): 读 WF_WFDMA_EXT_WRAP_CSR_WFDMA_PCIE_RECOG_ADDR
set_rid_value(): 写 PCIe 识别寄存器 (设置 SEM + RID)
```

### 6.6 MT799A (MT7992 变体)

**芯片 ID**: `0x799A`

与 MT7992 的区别:
- MSI 配置方式略有不同 (读取-修改-写入 vs 直接设置)
- 可能缺少某些 MT7992 特性

### 6.7 Option Table 机制

芯片驱动通过 `mtk_chip_option_table` 支持多种配置选项 (`mt7992_option_table.h`):
```c
struct mtk_chip_desc {
    u8 rx_path_type;               // RX 路径类型 (PP/RRO)
    u8 rro_bypass_type;            // RRO 绕过类型
    u8 mld_dest_type;              // MLD 目标类型
    enum txfreedone_path txfreedone_path; // TxFreeDone 路径
    bool force_rro_disable;         // 强制禁用 RRO
    u16 max_ba_wsize_scene_mlo;     // MLO 场景最大 BA 窗口
};
```

**Chip Option Table** 同时包含 Master 和 Slave PCIe 的 `mtk_bus_desc`（包含 TX Ring 数量、每个 TX Ring 的 band_idx_bmp 和 q_type_bmp）。

---

## 7. MCU 通信框架

### 7.1 MCU 架构

MT7992 包含 4 个 MCU 处理器：

| MCU | 名称 | 功能 |
|-----|------|------|
| MCU_WM | Wi-Fi MAC | 卸载 Wi-Fi 协议/算法和硬件接口 |
| MCU_WA | WA（WACPU） | TX 数据面 offload、统计查询 |
| MCU_WO | Wi-Fi Ordering | 卸载 RX 重排序 (配合 WARP/RRO) |
| MCU_DSP | DSP | PHY 校准 |

### 7.2 MCU 框架结构

```c
struct mtk_mcu_ctrl {
    u32 mcu_support;                       // 支持的 MCU 位图
    struct mtk_mcu_entry entries[MCU_MAX]; // 各 MCU 的入口
};

struct mtk_mcu_entry {
    enum mtk_mcu_type type;
    const struct mtk_mcu_ops *ops;         // 特定 MCU 操作
    const char *fw_ram[MCU_FW_MODE_MAX];   // FW RAM 文件
    const char *fw_patch;                  // ROM Patch 文件
    bool need_patch;                       // 是否需要 Patch
    u32 state;                             // MCU 状态
    struct mutex mutex;
    struct sk_buff_head res_q;             // 响应队列
    wait_queue_head_t wait;                // 等待队列
    u32 msg_seq;                           // 消息序列号
    u32 option;                            // MCU 特定选项
    u32 rx_ignore_sz;                      // 接收载荷需跳过的字节
    u32 mcu_rxd_sz;                        // MCU RXD 描述符大小
};
```

### 7.3 MCU 状态机

```
MCU_STATE_NONE ──init──→ MCU_STATE_INIT ──fwdl_patch──→ MCU_STATE_PATCH
                                                              │
                                                          fwdl_ram
                                                              ↓
MCU_STATE_STOP ←──stop── MCU_STATE_START ←──start── MCU_STATE_FWDL
                              │
                          suspend/resume
                              ↓
                        MCU_STATE_SUSPEND
```

### 7.4 命令格式

**命令传输块** (`struct mtk_mcu_txblk`):
```c
struct mtk_mcu_txblk {
    int cmd;              // 命令 ID
    int ext_cmd;          // 扩展命令 ID
    int len;              // 载荷长度
    u8 dest;              // 目标 MCU (MCU_DEST_WM/WA/WO/WA_WM)
    u8 path;              // 路径 (MCU_PATH_WM/WA/WO/DSP)
    u8 action;            // 动作 (SET/QUERY)
    bool uni_cmd;         // 统一命令格式
    u8 seq;               // 序列号
    bool wait_resp;       // 等待响应
    bool ack;             // 需要 ACK
    bool fwdl;            // 固件下载命令 (跳过状态检查)
    int timeout;          // 响应超时
    struct mtk_mcu_resp *resp; // 响应存储
    const void *data;     // 命令载荷
    struct sk_buff *skb;  // 最终发送的 SKB
};
```

### 7.5 命令 Path vs Destination

**Dest-to-Path 映射** (`struct mtk_mcu_dest_2_path`):
```
dest=MCU_DEST_WM     → path=MCU_PATH_WM   (直接到 WM)
dest=MCU_DEST_WA     → path=MCU_PATH_WA   (直接到 WA)
dest=MCU_DEST_WA_WM  → path=MCU_PATH_WA   (先到 WA, WA 转发到 WM)
dest=MCU_DEST_WO     → path=MCU_PATH_WO   (直接到 WO)
```

### 7.6 TX 流程

```
mtk_mcu_tx() (带状态检查，正常模式)
  ├── 检查目标 MCU 状态 >= MCU_STATE_START
  ├── mtk_hw_write_mcu_txd() → 填充 MCU TXD
  ├── 分配 SKB → 复制命令数据
  ├── 获取 seq (原子递增 msg_seq)
  ├── mtk_bus_dma_tx_mcu_queue() → 排入 DMA 命令队列
  └── 如果 wait_resp:
      └── mcu_get_response() → wait_event_timeout()

mtk_mcu_tx_nocheck() (不检查状态，FWDL 使用)
  └── 直接通过 DMA 发送
```

### 7.7 RX 流程

```
中断 → Q_RX_EVENT_WM / Q_RX_EVENT_WA → mtk_bus_rx_process()
  ├── mtk_hw_rx_event() → mtk_mcu_rx_event()
  │   ├── 获取目标 MCU 入口
  │   ├── mcu_entry->ops->rx() → 特定 MCU 处理
  │   │   ├── 如果是 solicited 响应 → 入 res_q → wake_up()
  │   │   └── 如果是 unsolicited 事件 → mtk_interface_rx_event()
  │   └── ...
```

### 7.8 WM MCU 固件下载

**WM 固件下载流程** (`mcu_wm.c`):
```
1. mcu_wm_patch_sem_ctrl(get) → 获取 Patch 信号量
2. mtk_hw_get_mem() → 读取目标 CR 值
3. mcu_wm_init_download(PATCH) → 通知 WM 开始 Patch 下载
4. mcu_fwdl_transfer() → 通过 DMA 传输 Patch 数据
5. mcu_wm_init_download(RAM) → 通知 WM 开始 RAM 下载
6. mcu_emi_config_pda() → 配置 DMA 模式
7. mcu_fwdl_transfer() → 传输 RAM 固件
8. mcu_wm_patch_sem_ctrl(release) → 释放信号量
9. 等待 WM 就绪
```

### 7.9 WA/WO/DSP 入口

- **WA** (`mcu_wo.c`/`mcu_wa.c`): WO CPU 的 RX 重排序处理入口
- **WO** (`mcu_wo.c`): WA CPU 的 TX 加速处理入口
- **DSP** (`mcu_dsp.c`): DSP 固件下载和运行

### 7.10 mcu_ops

每个 MCU 提供 `struct mtk_mcu_ops`:
```c
struct mtk_mcu_ops {
    int (*init)();          // 初始化
    int (*exit)();          // 退出
    int (*fwdl_patch)();    // 固件 Patch 下载
    int (*start)();         // 启动
    int (*stop)();          // 停止
    int (*suspense)();      // 挂起
    int (*reset)();         // 复位
    int (*tx)();            // TX 命令
    int (*rx)();            // RX 事件
    int (*rx_prepare)();    // RX 事件预处理
    void (*get_fw_info)();  // 获取固件版本信息
    void (*set_fw_mode)();  // 设置固件模式 (Normal/Test)
};
```

---

## 8. connac_if 连接抽象接口

### 8.1 接口注册

connac_if 是更高层的连接抽象，通过 `mtk_interface_register()` 注册到 hwifi 框架 (`interface/connac_if.c`, 1589行)。

**接口类型**:
```c
enum mtk_interface_type {
    MTK_INTERFACE_MAC80211,  // 标准 Linux mac80211 接口
    MTK_INTERFACE_CONNAC,    // MTK 专有 connac 接口
};
```

### 8.2 connac_if 回调

| 回调 | 功能 |
|------|------|
| `connac_if_rx()` | 接收数据帧 → 解析 RXD → 提交到 mac_hw |
| `connac_if_rx_event()` | 接收 unsolicited 事件 |
| `connac_if_rx_uni_event()` | 接收统一格式事件 |
| `connac_if_rx_ser_event()` | 接收系统错误恢复事件 |
| `connac_if_tx_status()` | TX 状态上报 |
| `connac_if_dequeue_by_tk_free()` | Token 释放时重新调度发送 |

### 8.3 内存管理

connac_if 管理 PHY/BSS/STA 的内存布局：
```c
phy_size = sizeof(mtk_hw_phy) * radio_num
bss_size = sizeof(mtk_hw_bss) * phy_num + sizeof(connac_bss_wrap)
sta_size = sizeof(mtk_hw_sta) * phy_num
```

`connac_bss_wrap` 提供 BSS 级别的封装，支持 `cur_bss` 指针切换（用于 MLD 场景）。

### 8.4 SER 事件处理

系统错误恢复 (System Error Recovery) 事件三级分类:
| 级别 | 值 | 说明 | 回调 |
|------|-----|------|------|
| HW_SER_LV_0_5 | 5 | WDT 触发 | mtk_interface_rx_wdt_ser_event() |
| HW_SER_LV_1_0 | 10 | 软件中断触发 | mtk_interface_rx_swi_ser_event() |
| HW_SER_LV_10_0 | 100 | 主机检测到错误 | RRO PA 不匹配等 |

### 8.5 connac_if_md_coex

`interface/connac_if_md_coex.c`: 处理 MTK 内部的 multi-device coexistence (多设备共存) 机制，包括 PC 值监控（`last_pc_value`, `same_pc_cnt`）以检测 MCU 挂死。

---

## 9. 调试工具与入口

### 9.1 Debug 框架

**debugfs 层次结构**:
```
/sys/kernel/debug/mtk_hwifi/
  ├── bus/           → 总线驱动信息
  ├── bus_trans/     → 总线传输信息 (trans_id, name, flag)
  ├── chips/         → 芯片信息 (id, device_id, hw_cap, hwres_cap)
  ├── interface/     → 接口信息 (mac80211_if / connac_if)
  ├── wsys/          → Wi-Fi 系统管理
  │   ├── hw_dev/    → 设备信息
  │   │   ├── dev0/
  │   │   │   ├── add_phy      → 动态添加 PHY
  │   │   │   ├── queues       → 队列状态
  │   │   │   ├── trinfo       → Token/计数器状态
  │   │   │   ├── dbg_ctl      → 调试掩码控制
  │   │   │   ├── dbg_mask     → 当前调试掩码
  │   │   │   ├── dbg_info     → 通用调试命令
  │   │   │   ├── phy/         → PHY 调试
  │   │   │   ├── tx_tkinfo/   → TX Token 管理
  │   │   │   ├── rx_tkinfo/   → RX Token 管理
  │   │   │   ├── uwtbl/       → UWTBL 条目
  │   │   │   ├── bss/         → BSS 条目
  │   │   │   ├── mat_mld/     → MAT 表 (MLD 地址)
  │   │   │   ├── mat_non_mld/ → MAT 表 (Link 地址)
  │   │   │   ├── matinfo      → MAT 表信息
  │   │   │   └── ... (芯片特定 debugfs)
  │   │   └── ...
  │   ├── hw_bss/    → 全局 BSS IDR
  │   ├── hw_sta/    → 全局 STA IDR
  │   ├── hw_phy/    → 全局 PHY IDR
  │   ├── mld_bss/   → MLD BSS 组
  │   └── mld_sta/   → MLD STA 组
```

### 9.2 调试掩码

`mtk_dbg_mask` (`debug.h:41`):
| 掩码 | 位 | 说明 |
|------|-----|------|
| MTK_CORE | 0 | 核心日志 |
| MTK_MCU | 1 | MCU 通信 |
| MTK_BUS | 2 | 总线操作 |
| MTK_MAC | 3 | MAC 层 |
| MTK_TX | 4 | 发送路径 |
| MTK_RX | 5 | 接收路径 |
| MTK_TXD | 6 | TX 描述符 |
| MTK_TXD_DUMP | 7 | TX 描述符 dump |
| MTK_RXD | 8 | RX 描述符 |
| MTK_RXD_DUMP | 9 | RX 描述符 dump |
| MTK_TK_TX | 10 | TX Token |
| MTK_TK_RX | 11 | RX Token |
| MTK_MSDUPG_DUMP | 12 | MSDU Page dump |
| MTK_RRO | 13 | RRO 调试 |
| MTK_RRO_ERR | 14 | RRO 错误 |
| MTK_SDO | 15 | SDO 事件 |

**使用**: `echo 0xFFFF > /sys/kernel/debug/mtk_hwifi/wsys/hw_dev/dev0/dbg_ctl`

### 9.3 调试信息命令

`mtk_dbg_info` 支持的命令 (`debug.c:125`):
| 命令 | 功能 |
|------|------|
| `isrinfo` | 显示 ISR 中断信息 (需 CONFIG_HWIFI_DBG_ISR) |

### 9.4 Token 管理监控

`trinfo` 节点显示:
- Token 池状态: request/release/free 计数器
- Token ID 分布: 已用和空闲
- 每个 band 的 max_nums / used / rsv_nums / rsv_used

`tk_mgmt` 节点读写:
- 读: 每个 band 的 Token 配置
- 写: `echo "band max_nums rsv_nums" → 动态调整 token 限制`

### 9.5 队列调试

`queues` 节点: 通过 `mtk_bus_dma_queues_read()` 遍历所有 TX/RX 队列，显示:
- head/tail 指针
- 描述符状态 (DDONE 标志)
- 缓冲区分配信息

### 9.6 芯片特定调试

**mtk_dbg_ops** (`core.h:375`):
```c
struct mtk_dbg_ops {
    void (*rxd_info)(u32 *data);    // 解析并打印 RXD
    void (*txd_info)(struct mtk_hw_dev *dev, u32 *data); // 解析并打印 TXD
    void (*dbgfs_init)(struct mtk_hw_dev *dev);   // 创建芯片特定 debugfs
    void (*dbgfs_exit)(struct mtk_hw_dev *dev);   // 清理
    int (*dbgfs_alloc)(struct mtk_hw_dev *dev);   // 分配调试资源
    void (*dbgfs_free)(struct mtk_hw_dev *dev);   // 释放
    int (*show_isr_info)(struct mtk_bus_trans *trans, u8 bus_id); // ISR 信息
    u32 debugfs_reg;                               // 当前调试寄存器
};
```

### 9.7 mt7992_dbg.c (137KB)

`tools/mt7992_dbg.c` 是 MT7992 的芯片特定调试入口:
- 寄存器读取/写入
- PHY 寄存器 dump
- DMA 环状态 dump
- RRO 状态 dump (会话、BA bitmap、地址元素)
- MIB 计数器
- WTBL 表 dump
- 固件日志 (fwlog) 收集

---

## 10. BESRA 描述符格式

### 10.1 BESRA 概述

BESRA (Bandwidth Efficient SRAM Access) 是 MTK 新一代 Wi-Fi 芯片 (MT7990/MT7992/MT7993) 使用的描述符格式。与传统固定偏移不同，BESRA 使用"DW-ADDR-MASK-SHIFT"四元组来定义每个字段的位置。

### 10.2 TX 描述符 (BESRA)

`wf_tx_descriptor_besra.h` (1988行) 定义了完整的 BESRA TX 描述符。

**命名规范**:
```c
#define WF_TX_DESCRIPTOR_V${VER}_${FIELD}_DW     ${DW_OFFSET}
#define WF_TX_DESCRIPTOR_V${VER}_${FIELD}_ADDR   ${BYTE_ADDR}
#define WF_TX_DESCRIPTOR_V${VER}_${FIELD}_MASK   ${BIT_MASK}
#define WF_TX_DESCRIPTOR_V${VER}_${FIELD}_SHIFT  ${BIT_SHIFT}
```

**DW0 示例** (V6):
```
DW0: [tx_byte_count(15:0)] [ether_type_offset(22:16)] [pkt_ft(24:23)] [q_idx(31:25)]
```

**DW1 示例** (V6):
```
DW1: [mld_id(11:0)] [tgid(13:12)] [hf(15:14)] [header_length(20:16)]
     [tid_mgmt_type(24:21)] [om(30:25)] [fr(31:31)]
```

**V5/V6 新增字段** (DW6, V6):
- `RTS_DIS` (bit 4): 禁用 RTS
- `FIX_PRI` (bit 5): 固定优先级
- `OTF_CAL` (bit 6): 在线校准
- `NO_DROP` (bit 7): 不丢弃
- `TIMESTAMP_OFFSET_IDX` (bit 8-12): 时间戳偏移索引
- `TID_ADDBA` (bit 8-10): ADDBA 请求的 TID
- `TIMESTAMP_OFFSET_EN` (bit 13-15): 时间戳偏移使能

### 10.3 RX 描述符 (BESRA)

`wf_rx_descriptor_besra.h` (1638行) 定义 RX 描述符。

**DW0**:
```
DW0: [rx_byte_count(15:0)] [cosr(16)] [rsvd(26:17)] [packet_type(31:27)]
```

**DW1**:
```
DW1: [mld_id(11:0)] [rsvd(15:12)] [group_vld(20:16)] [kid(22:21)]
     [cm(23)] [clm(24)] [i(25)] [t(26)] [bn(28:27)] [bipn_fail(29)]
```

**RXD 分组** (与 BMAC 对齐):
- G0: DW0-DW7 基本帧信息
- G1: DW10-DW13 安全信息
- G2: DW14-DW15 PHY 信息
- G3: DW16-DW17 扩展信息
- G4: DW6-DW9 RX Vector (覆盖部分 G0 区域)
- G5: DW18-DW47 BE/EHT 扩展

### 10.4 TX Free Done Event (BESRA)

`tx_free_done_event_besra.h`: TX Free Done 事件在使用 BESRA 格式时的字段定义。

### 10.5 DS AGG TXS / DS TXS MPDU

- `wf_ds_agg_txs.h`: 聚合 TXS 报告格式 (DS = Data Structure)
- `wf_ds_txs_mpdu.h`: 每个 MPDU 的 TXS 格式

---

## 11. 故障诊断指南

### 11.1 常见问题分类

| 问题类型 | 症状 | 排查入口 |
|---------|------|---------|
| 固件加载失败 | MCU 状态停在 PATCH/FWDL | mcu entry 状态, FW 文件 |
| DMA 环卡死 | TX/RX 无进展, DDONE 不翻转 | queues debugfs, ISR 统计 |
| TX 挂死 | Token 耗尽, 发送队列阻塞 | trinfo 计数器, tx_tkinfo |
| RX 丢失 | 丢包率高, RRO 错误 | RRO 统计, ind_cmd 计数 |
| WED 不工作 | WHNAT 无流量 | WED 状态, ATC 配置 |
| 中断风暴 | CPU 100%, IRQ high | ISR 中断计数 |

### 11.2 排查步骤

**1. 检查整体状态**:
```
cat /sys/kernel/debug/mtk_hwifi/wsys/hw_dev/dev0/trinfo
→ 检查 Token 计数器是否正常
→ 检查 TX/RX 计数器是否递增
→ 检查 error 计数器
```

**2. 检查队列状态**:
```
cat /sys/kernel/debug/mtk_hwifi/wsys/hw_dev/dev0/queues
→ 检查 TX/RX 队列 head/tail
→ 检查是否有 DDONE 未清理的描述符
```

**3. 检查 Token 池**:
```
cat /sys/kernel/debug/mtk_hwifi/wsys/hw_dev/dev0/tx_tkinfo/statistic
→ Token used cnt 是否等于 max token cnt
→ 如果相等 → Token 耗尽 → 检查 free_tkid 计数器
```

**4. 检查中断**:
```
echo isrinfo > /sys/kernel/debug/mtk_hwifi/wsys/hw_dev/dev0/dbg_info
→ 各 ring 的中断触发频率
→ 是否有 ring 未触发中断
```

**5. RRO 诊断** (mt7992_dbg):
- 检查 BA Session 表 (ack_sn 寄存器)
- 检查 Address Element 链表完整性
- 检查 MSDU Page 分配/释放统计

**6. MCU 诊断**:
```
cat /sys/kernel/debug/mtk_hwifi/wsys/hw_dev/dev0/*/mcu_*
→ MCU 状态 (NONE/INIT/PATCH/FWDL/START/STOP)
→ FW 版本信息
```

### 11.3 关键寄存器

**WDMA 基础寄存器**:
| 寄存器 | 说明 |
|--------|------|
| WF_WFDMA_HOST_DMA0_WPDMA_GLO_CFG | 全局 DMA 配置 |
| WF_WFDMA_HOST_DMA0_WPDMA_TX_RINGx_CTRL | TX Ring x 控制 |
| WF_WFDMA_HOST_DMA0_WPDMA_RX_RINGx_CTRL | RX Ring x 控制 |
| WF_WFDMA_EXT_WRAP_CSR_MSI_INT_CFG0~3 | MSI 中断配置 |
| WF_WFDMA_EXT_WRAP_CSR_WFDMA_PCIE_RECOG | PCIe 识别 (RID) |

**MCU 通信寄存器**:
| 寄存器 | 说明 |
|--------|------|
| MCU-to-Host SW INT ENA/STA | 软件中断使能/状态 |
| LP FW Own | 低功耗 FW 拥有权控制 |

### 11.4 SER 事件诊断

当系统触发 SER (System Error Recovery) 时:
1. 记录 `ser_level` (0.5/1.0/10.0)
2. 检查 `ser_event` 具体原因
3. 对于 `HW_SER_LV_1_0`: 通常是固件异常 → dump MCU 状态
4. 对于 `HW_SER_LV_10_0`: 主机检测到异常 → 检查 RRO PA 不匹配日志
5. 通过 `mt7992_dbg` dump 芯片状态

### 11.5 性能调优

| 参数 | 位置 | 建议 |
|------|------|------|
| Token 数量 | hwres_cap | 增大 → 更强突发能力, 更多内存 |
| RRO 窗口大小 | hw_rro_cfg.win_sz | 增大 → 更好的重排序, 更多延迟 |
| RRO 模式 | module_param rro_mode | V3_1 最优, V3_0 兼容 |
| PCIe Gen/Width | auto-detect | 确保 Gen3 x2 (MT7988D→MT7992) |
| 中断合并 (coalescing) | DMA_CFG | 平衡 CPU 使用率和延迟 |

### 11.6 日志收集

开启全量调试日志 (`echo 0xffffffff > dbg_ctl` 或 `0x8007` 只开 RRO/BUS) 以收集以下关键信息：
1. `dmesg` 中的 TXD/RXD dump
2. Token 生命周期日志
3. RRO indication command 日志
4. 中断及 NAPI 调度日志

---

## 附录 A: 文件清单

### 顶层文件
| 文件 | 大小 | 说明 |
|------|------|------|
| main.c | 375L | 驱动入口，全局 hwifi_drv 管理 |
| main.h | 89L | hwifi_drv 结构定义 |
| bus.c | 964L | 总线框架，多总线组管理 |
| bus.h | 1054L | 总线接口定义，DMA 操作回调 |
| chips.c | 298L | 芯片注册/注销框架 |
| chips.h | 380L | 芯片驱动结构，中断向量 |
| wsys.c | 1306L | 全局 Wi-Fi 系统管理器 |
| wsys.h | 191L | MLD BSS/STA 管理 |
| config.h | 71L | 系统容量配置 |
| core.h | 507L | 核心数据结构 (hw_dev/hw_phy/hw_bss/hw_sta) |
| hw_ops.h | 173L | 芯片硬件操作回调 |
| hwres_mgmt.c | 753L | 硬件资源管理 (OMAC/WTBL/PHY 分配) |
| hwres_mgmt.h | 225L | MAT 表、OM Remap 管理 |
| tk_mgmt.c | 1253L | TX/RX Token 管理器 |
| tk_mgmt.h | 358L | Token 条目定义 |
| mac_if.c | 214L | MAC 接口注册/分配 |
| mac_if.h | 307L | MAC 接口回调 (rx_pkt/tx_status/...) |
| mac_ops.c | 415L | MAC 操作实现 (通用部分) |
| mac_ops_connac.c | 297L | MAC 操作实现 (connac 特定) |
| mac_ops.h | 408L | MAC 操作接口定义 |
| utility.c | 222L | IDR 工具函数库 |
| utility.h | 157L | IDR 管理结构，bitfield 宏 |
| debug.c | 167L | 调试框架，调试掩码 |
| debug.h | 88L | 调试掩码枚举 |
| debugfs.c | 351L | 调试文件系统入口 |
| debugfs.h | 43L | 调试初始化接口 |

### bus/ 子目录
| 文件 | 大小 | 说明 |
|------|------|------|
| mtk_pci.c | 279L | PCIe 总线驱动注册/探测 |
| mtk_pci.h | 45L | PCIe 基本定义 |
| mtk_pci_dma.c | 2813L | **PCIe DMA 引擎** (核心) |
| mtk_pci_dma.h | 714L | DMA 描述符、队列、中断结构 |
| mtk_rro.c | 1896L | **RX 重排序引擎** |
| mtk_rro.h | 321L | RRO 会话、指示命令 |
| mtk_wed.c | 1472L | **WED 虚拟总线** |
| mtk_wed.h | 127L | WED 版本、HIF TXD 版本映射 |
| en_npu.c | - | NPU 虚拟总线 (Airoha) |
| en_npu.h | 59L | NPU 定义 |

### chips/ 子目录
| 文件 | 大小 | 说明 |
|------|------|------|
| bmac.c | 35KB | BMAC TXD/TXP/RXD/FREE 操作实现 |
| bmac_connac.c | 54KB | BMAC connac 接口适配 |
| bmac.h | 415L | BMAC TX/RX 描述符字段，PAO 定义 |
| fmac.c | - | FMAC TXD/TXP 实现 |
| fmac_connac.c | - | FMAC connac 适配 |
| fmac.h | 356L | FMAC RXD/TX_FREE/TXS 字段定义 |
| mac.h | 169L | 通用 MAC 定义 (TXD_SIZE, HIF_TXP) |
| wf_tx_descriptor_besra.h | 1988L | **BESRA TX 描述符** |
| wf_rx_descriptor_besra.h | 1638L | **BESRA RX 描述符** |
| tx_free_done_event_besra.h | - | BESRA TX Free Done 事件 |
| wf_ds_agg_txs.h | - | 聚合 TXS 数据结构 |
| wf_ds_txs_mpdu.h | - | MPDU TXS 数据结构 |

### chips/mt7992/ 子目录
| 文件 | 大小 | 说明 |
|------|------|------|
| mt7992.c | 1739L | **MT7992 芯片驱动** |
| mt7992.h | 135L | MT7992 Token/FW 定义 |
| mt799a.c | 805L | MT799A 变体驱动 |
| mt7992_option_table.h | - | 选项表 (RX/TX 路径配置) |
| mt7992_wfdma_wa.h | - | WDMA WA 寄存器 |
| conn_host_csr_top.h | - | CONN Host CSR 寄存器 |
| hal_common.h | - | HAL 通用定义 |
| wf_ple_top.h | - | PLE (Packet Length Engine) 寄存器 |
| wf_rro_top.h | - | RRO Top 寄存器 |
| wf_wfdma_*.h | - | WDMA 各模块寄存器定义 |

### mcu/ 子目录
| 文件 | 大小 | 说明 |
|------|------|------|
| mcu.h | 521L | MCU 框架定义 (entry/ops/state) |
| mcu.c | 628L | MCU 框架实现 (init/exit/start/stop/tx) |
| mcu_ops.c | - | MCU 操作选择 |
| mcu_wm.c | 941L | WM MCU 固件下载 |
| mcu_wm.h | - | WM 命令/事件定义 |
| mcu_wo.c | - | WO MCU 实现 |
| mcu_wo.h | - | WO 命令定义 |
| mcu_wa.c | - | WA MCU 实现 |
| mcu_wa.h | - | WA 命令定义 |
| mcu_dsp.c | - | DSP MCU 实现 |
| mcu_dsp.h | - | DSP 定义 |

### interface/ 子目录
| 文件 | 大小 | 说明 |
|------|------|------|
| connac_if.c | 1589L | connac 接口实现 |
| connac_if.h | - | connac 接口定义 |
| connac_if_md_coex.c | - | 多设备共存 |
| connac_if_md_coex.h | - | 共存定义 |

### tools/ 子目录
| 文件 | 大小 | 说明 |
|------|------|------|
| mt7992_dbg.c | 137KB | MT7992 调试工具 |
| mt7990_dbg.c | - | MT7990 调试工具 |
| mt7915_dbg.c | - | MT7915 调试工具 |

---

## 附录 B: 关键常量速查

```c
// TXD/TXP 大小
#define MT_TXD_SIZE         (8*4)    // 32 bytes
#define MAC_TXP_SIZE        (8*4)    // 32 bytes
#define HIF_TXP_SIZE        (11*4)   // 44 bytes
#define HIF_TXP_V2_SIZE     (24*4)   // 96 bytes
#define HIF_TXP_V3_SIZE     (23*4)   // 92 bytes

// 描述符
#define DESC_TX_MAX         2        // 每个总线的 TX Ring 描述符数
#define DESC_RX_MAX         2
#define MT_TXP_MAX_BUF_NUM  6        // TXP 最大缓冲区数

// DMA
#define SKB_HEADROOM_RSV    192      // SKB 预留空间 (EHT TLV)
#define MT_CT_PARSE_LEN     72       // Cut-Through 解析长度
#define MT_CT_DMA_BUF_NUM   2        // CT DMA 缓冲区数
#define MT_TX_BUF_LEN       1920     // TX 缓冲区长度

// HCCA/Queue
#define MAX_VEC_NUM         8        // 最大中断向量数
#define MAX_ISR_NUM         32       // 最大 ISR 数

// RRO
#define MAX_HW_RRO_SESSION_CNT   1024
#define MAX_HW_RRO_WIN_SIZE      1024
#define HW_RRO_ADDR_ELEM_CR_CNT  128
#define HW_RRO_BA_BITMAP_CR_CNT  2
```

---

*文档基于 wlan_hwifi 层全部源文件逐行阅读生成。覆盖 bus → chips → mcu → interface 四层架构，包含 PCIe DMA 引擎、RRO 重排序、WED 加速、BMAC/FMAC 芯片抽象、MT7992 驱动初始化、MCU 四核通信、connac_if 接口、调试工具入口、BESRA 描述符格式及故障诊断全部内容。*

---

## 12. wlan_hwifi 驱动框架核心

### 12.1 文件分工（共 ~4.8K 行）

wlan_hwifi 位于 `src/wlan_hwifi/`，采用全局单例 `struct mtk_hwifi_drv` 汇聚 4 个子系统：

| 文件 | 行数 | 职责 |
|------|------|------|
| `main.c` | 375 | 驱动入口：`mtk_hwifi_drv_init()` 依次调用 bus_init→interface_init→chip_init→wsys_init |
| `chips.c` | 298 | 芯片注册：`mtk_chip_register(chip_drv)` → IDR 注册 → `mtk_bus_register_chip` → PCI/USB 驱动注册 |
| `bus.c` | 964 | 总线抽象：`mtk_bus_io_ops`（寄存器读写 rr/wr）+ `mtk_bus_dma_ops`（28 个 DMA 回调，含 alloc/init/start/stop/tx_mcu/tx_data/tx_kick/irq_handler），支持 PCI/USB/WED/AXI/SDIO |
| `mac_if.c` | 214 | 上层接口：`struct mtk_interface_ops`（alloc_device/register_device/rx_pkt/tx_status/rx_event/add_phy 等），连接 mac80211 |
| `mac_ops.c` | 415 | 下层操作：`struct mtk_mac_ops`（start/stop/add_sta/remove_sta/add_interface/remove_interface/tx_data/add_mld 等 20+ 函数），由 `mtk_hdev_ops_init()` 赋给 dev→dev_ops |
| `mac_ops_connac.c` | 297 | CONNAC 扩展：`mtk_ge_tx_check_resource/tx_data/set_dma_tk/hw_reset` 等 |
| `hwres_mgmt.c` | 753 | 硬件资源 IDR 管理：uwtbl/group/bss/phy/mld_remap/omac/mat_tb/token 八类资源 |
| `wsys.c` | 1306 | 无线系统实体管理：dev_mgmt/bss_mgmt/sta_mgmt/phy_mgmt/mld_bss/mld_sta 六个 IDR 管理器，MLD 组的创建/销毁/BSS 加入/链接变更 |
| `utility.c` | 222 | IDR 通用封装：`mtk_idrm_init/exit`、`mtk_idr_entry_register/unregister`、`mtk_idr_for_each_entry` 宏 |

> **更正**：`hwifi_main.c` 不属于 wlan_hwifi 层。该文件位于 `hw_ctrl/hwifi_main.c`（hw_ctrl 层，属 mt_wifi 层），提供 hwifi 抽象（`struct mtk_mac_ops` 的回调实现如 `hwifi_tx_data`/`hwifi_start`/`hwifi_add_interface`）。本文档正文中引用 `hwifi_main.c` 之处均为该文件作为 hw_ctrl 层接口被 wlan_hwifi 消费的场景。

### 12.2 完整初始化调用链

```
module_init → mtk_hwifi_drv_init()
  → bus_init()          # bus.driver/trans IDR
  → interface_init()    # inf.interfaces[2] 数组
  → chip_init()         # chips.idrm
  → wsys_init()         # 6 个 IDR + MLD 预分配
  ↓ 等待芯片驱动调用 mtk_chip_register()
    → mtk_bus_alloc_trans()     # 分配 bus_trans + hw_dev
    → mtk_hwifi_register_device()
      → wsys_register_device()  # IDR 注册 dev
      → hw_init_device()        # hw_init + mcu_init + hwctrl_init + dbg_init
        → hw_init()             # chip_reset → hw_init → mcu_hw_ops_init → hdev_ops_init
        → hwctrl_init_device()  # 初始化 uwtbl/group/phy/bss/mld_remap/mat_tb IDR
      → interface_register_device() # 注册到 mac80211
  ↓ mac80211 调用 hdev_start()
    → bus_stop → tk_init → bus_preinit → bus_init → bus_start → mcu_start → init_after_fwdl → RUNNING
```

### 12.3 硬件资源 IDR（hwres_mgmt.c）

每种硬件资源使用独立的 IDR 管理器，分配范围由 `chip_drv→hw_caps→hwres` 提供的 start/end 决定。运行时通过 `mtk_idr_register`（spinlock 保护的内核 idr）分配槽位。

**八类硬件资源**:

| 资源 | IDR 管理器 | 说明 |
|------|-----------|------|
| uwtbl | uwtbl_mgmt | 单播 WTBL（Wireless Table）索引 |
| group | group_mgmt | 组播/广播 WTBL 索引 |
| bss | bss_mgmt | BSS FW 索引 |
| phy | phy_mgmt | PHY 频段管理器（含 omac/ext_omac/rept_omac 子 IDR） |
| mld_remap | mld_remap_mgmt | MLD 重映射表索引 |
| omac | (per-phy) | OMAC（On-chip MAC）索引，每个 PHY 独立管理 |
| mat_tb | mat_tb_mgmt | MAC 地址转换表（MLD/Link 地址映射） |
| token | tk_mgmt | TX/RX Token 池（由 tk_mgmt.c 独立管理） |

### 12.4 IDR 宏体系（utility.c）

`utility.c` 提供完整的 IDR 封装层，所有硬件资源管理均基于此体系：

```c
// 单条资源记录
struct mtk_idr_entry {
    s32 idx;              // 分配的索引
    void *data;           // 关联数据指针
    struct dentry *dentry; // debugfs 节点
    struct list_head list; // 链表节点
};

// IDR 池管理器
struct mtk_idr_mgmt {
    spinlock_t lock;      // 自旋锁保护
    u32 start;            // 起始索引
    u32 end;              // 结束索引
    u32 cnt;              // 已分配计数
    struct idr idr;       // 内核 IDR
    struct dentry *dentry;
};
```

**核心操作**:

| 操作 | 函数 | 说明 |
|------|------|------|
| 注册条目 | `mtk_idr_entry_register()` | 分配索引 + 注册 data + 创建 debugfs |
| 注销条目 | `mtk_idr_entry_unregister()` | 释放索引 + 清理 debugfs |
| 注册裸 ID | `mtk_idr_register()` | 仅分配索引（不创建 debugfs） |
| 注销裸 ID | `mtk_idr_unregister()` | 仅释放索引 |
| 替换数据 | `mtk_idr_replace()` | 更新已注册条目的 data 指针 |
| 查找 | `mtk_idr_entry_find()` / `mtk_idr_find()` | 按索引查找 |
| 遍历 | `mtk_idr_for_each_entry(pos, mgmt, idx)` | 遍历所有已注册条目 |
| 空闲计数 | `mtk_idr_free_pool_count()` | 查询空闲槽位数量 |

---

## 13. BMAC/FMAC 硬件抽象层深度

### 13.1 层次总览

MT7992（CONNAC3 代）使用 BMAC 路径，FMAC 用于旧平台（mt7990）。两层通过 `#ifndef HWIFI_SUPPORT` 条件编译隔离。

```
┌──────────────────────────────────────────────────────────────┐
│                  mt_wifi 层 (上层 FMAC 全 MAC)                 │
│  mt_fmac.c (3986行): RXD→RX_BLK 转换、TMAC TXD、TX完成处理    │
│  → 通过 chip_*() 调用链桥接到下层                              │
├──────────────────────────────────────────────────────────────┤
│                  wlan_hwifi 层 (BMAC 硬件抽象)                  │
│  bmac.c (1037行):    BMAC 基类 ops 注册                        │
│  bmac_connac.c (1883行): CONNAC BMAC 扩展 (mt7992 实际使用)    │
│  fmc.c (578行):      非 CONNAC FMAC (mt7990 使用)              │
│  → 通过 bmac_ops_init() 注册函数指针到 dev→hw_ops              │
└──────────────────────────────────────────────────────────────┘
```

### 13.2 bmac.c（1037行）— BMAC 基类

`bmac_ops_init(dev)` 是 BMAC 的入口，负责注册核心 ops：

**核心 ops 注册**:
```c
void bmac_ops_init(struct mtk_hw_dev *dev) {
    hw_ops->rx_pkt   = bmac_rx_skb;      // RX 数据包处理
    hw_ops->rx_event = bmac_rx_event;     // RX 事件处理
    hw_ops->write_mcu_txd = ...;         // MCU TXD 写入

    if (CAP_OFFLOAD_TXD 置位) {
        write_txd = bmac_write_txd;      // 走 bmac_connac.c 的 HIF TXD V1/V2/V3
    } else {
        write_txd = bmac_write_mac_txd;  // 直接写 MAC TXD（802.11 帧格式）
    }
}
```

**TXD 路径分流**:
- `CAP_OFFLOAD_TXD` 置位 → `bmac_write_txd`（bmac_connac.c 中的 HIF TXD 实现）
- 否则 → `bmac_write_mac_txd`（直接写 MAC TXD，完整 802.11 帧描述符）

**bmac_write_mac_txd()**（L465-772）— 写 MAC TXD（802.11 帧）:
- DW0-DW7 完整填充：MLD ID、TID、OM（QoS 映射）、加密信息、固定速率、序列号 SN、包号 PN、AMSDU 标志
- 支持 `tmac_info` 配置：固定速率标志（`FIX_RATE`）、带宽/模式/速率索引等

### 13.3 bmac_connac.c（1883行）— CONNAC BMAC 扩展

**mt7992 实际使用此文件**。提供 HIF TXD 多版本实现和完整 RX 数据处理。

**TX Free Done 多版本**:

| 版本 | token 宽度 | DW 数 | 说明 |
|------|-----------|-------|------|
| V0 | 2B | 2 + token[] | 基础格式 |
| V1 | 4B | - | 4 字节 token |
| V4 | 4B + 扩展 | 3 + token[] | 增加 info DW（含 wcid + qid + tx_status） |
| V7 | 4B + 扩展 | 4 + token[] | 4 DW header，含 band/qid 信息 |

**HIF TXD 版本实现**:

| 版本 | 函数 | DW 数 | 说明 |
|------|------|-------|------|
| V1 | `bmac_write_hif_txd()` | 8 | 原始 HIF TXD |
| V2 | `bmac_write_hif_txd_v2()` | 4 | 最小化：仅填 SDP0/SDP1/byte_count/pkt_ft/tid/sn |
| V3 | `bmac_write_hif_txd_v3()` | 4 | V2 变体，适配 V3 格式 |

V2/V3 属于"最小化 HIF TXD"：FW 负责填充 TXD 的大部分字段，驱动只填基础 DMA 信息。

**RX 数据处理**（`bmac_rx_data()`, L1673-1770）:
```
bmac_rx_data(skb)
  ├── bmac_rxd_parser()          → 解析 RXD group → 填充 RX_BLK
  ├── 检查 drop 条件              → 超长帧 / RN 错误 / BIPN 失败
  ├── bmac_update_radiotap()     → 写入 radiotap header（信号强度/速率/噪声）
  ├── MLO 分发判断                → 根据 MLD ID 分发到对应 link
  └── mtk_mac_rx()               → 提交到上层 MAC 处理
```

**RXD Parser**（`bmac_mac_rxd_parser()`）— 解析 RXD group 并填充 RX_BLK:
- G0: wcid、bss_idx、band_idx、packet_type
- G1: 加密信息（key_id、ICV 错误、TKIP 错误）
- G2: PHY 信息（rx_rate、nss、bw、rcpi、rssi）
- G3: 扩展信息（PPE entry、帧控制字段）
- G4: RX Vector（MIMO、STBC、GI、LDPC）
- 额外: AMSDU 标志、PN (Packet Number) 提取

### 13.4 fmc.c（578行）— 非 CONNAC FMAC

用于旧平台（mt7990），与 BMAC **互斥**：

- `fmc_ops_init(dev)` → 注册 FMAC 专属 ops
- 使用 MediaTek 专有 TXD/RXD 格式（非 BESRA）
- 不支持 MLD / WiFi7 特性

**启用条件**: `chip_drv→mac_type == MAC_TYPE_FMAC`（MT7915/MT7916 等）

### 13.5 mt_wifi 层 mt_fmac.c（3986行）

上层 FMAC 全 MAC 实现，位于 `mt_wifi/` 而非 `wlan_hwifi/`。通过 `chip_*()` 调用链桥接到下层 BMAC。

**核心函数**:

| 函数 | 行范围 | 功能 |
|------|--------|------|
| `mtf_trans_rxd_into_rxblk()` | L1552-2059 | RXD→RX_BLK 核心转换（~500 行） |
| `mtf_write_tmac_info_fixed_rate()` | L1029-1261 | TMAC TXD 固定速率模式写入 |
| `mtf_txdone_handle()` | - | TX 完成处理（Token 释放 + 统计） |
| `mtf_txs_handler()` | - | TXS（TX Status）报告处理 |
| `mtf_rx_event_handler()` | - | RX 事件分发 |
| `mtf_fill_cmd_header()` | - | MCU 命令头填充（通用格式） |
| `mtf_fill_uni_cmd_header()` | - | MCU 命令头填充（统一格式） |

**RXD→RX_BLK 转换** (`mtf_trans_rxd_into_rxblk()`):
```
RXD DW0-DW47 (BESRA 格式)
  ↓ 逐字段提取
RX_BLK {
    .wcid       ← G0.wcid
    .bss_idx    ← G0.bss_idx
    .band_idx   ← G0.band
    .rx_rate    ← G2.rx_rate
    .rcpi       ← G2.rcpi
    .rssi       ← G2.rssi
    .sn         ← G0.sn
    .tid        ← G0.tid
    .amsdu      ← G0.amsdu
    .pkt_type   ← G0.packet_type
    .fc         ← G3.frame_control
    .key_id     ← G1.key_id
    .pn         ← G1.pn
    ...
}
```

**TMAC TXD 写入** (`mtf_write_tmac_info_fixed_rate()`):
- 填充 TXD DW0-DW7（TMAC_TXD_SIZE=32 bytes）
- 支持固定速率模式：`FIX_RATE`、带宽（20/40/80/160/320 MHz）、MCS/NSS、GI/LTF 类型
- CCK/OFDM 兼容模式：自动转换为 fixed_rate_mode 对应的速率表

### 13.6 层次关系总结

```
mt_wifi/mt_fmac.c (上层 FMAC)
    │  chip_tx() → chip_rx() → chip_mcu_tx()
    │
    ▼  (HWIFI_SUPPORT 条件编译桥接)
    │
wlan_hwifi/chips/bmac_connac.c (CONNAC BMAC)
    │  bmac_write_hif_txd_v2/v3()  → HIF TXD 写入
    │  bmac_rx_data()              → RX 数据解析
    │  bmac_rxd_parser()           → RXD group 解析
    │
    ▼
wlan_hwifi/chips/bmac.c (BMAC 基类)
    │  bmac_ops_init()             → 注册 ops 函数指针到 dev→hw_ops
    │  bmac_write_mac_txd()        → MAC TXD 直接写入
    │
    ▼
wlan_hwifi/bus/mtk_pci_dma.c (PCIe DMA)
    │  DMA 描述符环读写 → 硬件寄存器
```

两层通过 `#ifndef HWIFI_SUPPORT` 条件编译隔离：当 `HWIFI_SUPPORT` 未定义时，`mt_fmac.c` 直接使用 FMAC 路径；定义时通过 `chip_*()` 函数指针桥接到 `wlan_hwifi` 层的 BMAC 实现。

---

## 14. SKU 固件选择与构建系统

### 14.1 mt_hwifi/Makefile 的 SKU 分发逻辑

`package/mtk/drivers/mt_hwifi/Makefile` 负责将正确的固件二进制文件打包到固件中。SKU 类型由 `CONFIG_MTK_WIFI7_SKU_TYPE` 控制（在 `.config` 中设置为 `BE7200`）。该 Makefile 的两阶段 SKU 分发：

1. **编译阶段**（`Build/Compile/mt7992`，行 614）：根据 SKU 类型选择正确的 C 头文件（`mcu_hdr/*_*.h`），这些头文件包含 MCU 固件的编译参数和内存布局。
2. **安装阶段**（`KernelPackage/mt_hwifi/install`，行 417）：将对应的 `.bin` 固件文件复制到 `/lib/firmware/`。

**7230v2 使用的 SKU（BE7200-20260310）的固件文件：**

| 文件 | 用途 |
|------|------|
| `WIFI_MT7992_PATCH_MCU_1_1_hdr.bin` | MCU 补丁头 |
| `WIFI_MT7992_PHY_RAM_CODE_1_1.bin` | PHY DSP 固件（基带信号处理） |
| `WIFI_MT7992_WACPU_RAM_CODE_1_1.bin` | WA CPU 固件（TX 数据面卸载） |
| `WIFI_RAM_CODE_MT7992_1_1.bin` | WM CPU 固件（WiFi 协议主控） |
| `WIFI_RAM_CODE_MT7992_1_1_TESTMODE.bin` | 测试模式固件 |

MT7992 支持 4 种 SKU，各有独立固件目录：

| SKU | 目录 | 适用场景 |
|-----|------|---------|
| BE7200 | `BE7200-20260310/` | TL-7DR7230 v2 默认（2.4G+5G DBDC） |
| BE5040 | `BE5040-*/` | MT7992 + MT7991 EEPROM |
| BE6500 | `BE6500-*/` | 高功率版本 |
| BE3600SDB | `BE3600SDB-*/` | 三频设备 |

### 14.2 调试要点

- **自定义固件路径**：`CONFIG_MTK_HWIFI_FW_PATH_BE*` 系列配置项可覆盖固件路径。如果设置了自定义路径，编译系统会绕过版本化固件选择逻辑，直接复制该路径下的所有文件。排障时先检查此配置项是否意外启用。
- **编译与安装两阶段不匹配**：编译阶段选择的 C 头文件（来自 `mcu_hdr/`）必须与安装阶段复制的 `.bin` 文件来自同一 SKU，否则会导致 MCU 固件参数与实际代码不匹配，表现为射频静默失败而非加载错误。两阶段由同一 `.config` 的 `SKU_TYPE` 控制，正常不会失配。
- **固件日志类型与 CASAN**：`CONFIG_MTK_WIFI7_FW_LOG_TYPE` 和 `CONFIG_MTK_WIFI7_FW_CASAN_SUPPORT` 会修改 RAM_CODE 二进制文件名，若意外启用会导致 `firmware: failed to load` 错误。
- **模块加载顺序**：mt_wifi_cmn(60) → mtk_warp(60) → mt_wifi(61) → mtk_hwifi(62) → mtk_pci(63) → mtk_wed(64) → en_npu(65) → mt7992(66)

## 交叉引用

| 文档 | 关联内容 |
|------|---------|
| 0501-MT7992芯片驱动深度 | 芯片驱动与 wlan_hwifi 的接口边界（chip_op → wlan_hwifi 调用链） |
| 0508-HwCtrl硬件控制深度 | hw_ctrl 层是 wlan_hwifi 的下层服务（hwifi_main.c 归属） |
| 0514-OS集成与协议深度 | OS 层 OS abstraction（RtmpOS* API 实现）与 wlan_hwifi 的关系 |

## 修改记录

> （本文档创建以来暂无修改）
