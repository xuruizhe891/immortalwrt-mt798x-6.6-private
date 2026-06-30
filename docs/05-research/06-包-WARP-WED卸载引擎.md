# MTK WARP/WED 硬件卸载引擎研究记录

> **研究目标**：系统梳理 TL-7DR7230 v2（MT7988D + MT7992）上 WARP/WED/WDMA/WOCPU 各层架构、初始化流程、数据路径、调试接口和常见故障排查。
>
> **研究范围**：`package/mtk/drivers/warp/`（核心卸载驱动）、`target/linux/mediatek/patches-6.6/`（WED 内核补丁组）、`package/mtk/drivers/mt_wifi7/`（WHNAT 耦合部分）。
>
> **前置条件**：本仓库使用 Linux 6.6，MTK 闭源 `mt_wifi7` + `WARP` + `WHNAT` 插件，`kmod-mediatek_hnat` 对应 HNAT V3（`CONFIG_MEDIATEK_NETSYS_V3`）。平台为 MT7988D。
>
> **合并来源**：本文档合并了旧 `14-加速-数据路径卸载.md` 和 `05-WiFi-闭源栈架构.md` 的 WARP/WED 部分、以及 `tmp/ai-sessions/` 中的 WARP 精读、MT7988 专用代码、WED 内核补丁组三篇深度分析。

> **版本：V2（2026-06-30 重组）** — 按仓库代码路径重新分块，合并 `tmp/ai-sessions/` 精读/深读笔记。上一版本：V1（原 03-14 旧编号文档）。
---

## 1. WARP/WED 架构全景

### 1.1 术语表

| 术语 | 说明 |
|------|------|
| **WARP** | WiFi Accelerator Resource Pool。MTK WiFi offload 的总称，包含 WED/WDMA/WOCPU 等模块。顶层框架对应 `mtk_warp.ko`。 |
| **WED** | WiFi Ethernet Dispatch。把 WPDMA ring 映射到 WDMA，实现 WiFi ↔ 以太网方向的数据包直接转发。WARP 的核心子组件，管理 TX/RX DMA ring 和 buffer pool。 |
| **WDMA** | WiFi DMA。PPE 与 WED 之间的 DMA 通道，负责把包注入或抽出 PPE。 |
| **WOCPU** | WiFi Offload CPU。WARP 子系统里的独立 MCU，负责 WED 卸载的辅助控制/中断聚合/RRO 重排序。 |
| **WHNAT** | WiFi HNAT。`mt_wifi7` 的插件，负责把 WiFi 接口注册到 HNAT，协调 WED/WDMA ring。（注：MT7988/WARP V3 中旧 WHNAT 插件目录已被注释，实际由 WARP 驱动实现。） |
| **HNAT** | Hardware NAT。即 PPE 硬件转发，负责 NAT/NAPT/路由/VLAN/PPPoE 等二层/三层修改。 |
| **PPE** | Packet Processing Engine。HNAT 的核心硬件，维护 FOE 转发表并执行转发决策。 |
| **FOE** | Forwarding Operation Entry。PPE 转发表项，包含五元组、NAT 转换、目的端口、`hnat_winfo` 等。 |
| **PAO** | Packet Aggregation Offload。WED 的硬件 AMSDU 聚合引擎，V3 新增。 |
| **RRO** | Reliable Receive Offload。WOCPU 固件提供的 RX 方向 MSDU 硬件重排序引擎。V3 支持 RRO 2.0 + 3.0。 |
| **WPDMA** | WiFi Packet DMA。WiFi 芯片与 WED 之间的 DMA 通路。 |
| **DSA** | Distributed Switch Architecture。Linux 对 MT7988 内置 switch 的抽象，`lan1`~`lan4` 为 slave 接口。 |
| **GMAC** | Gigabit MAC。以太网 MAC 控制器，`gmac0` 接 DSA switch，`gmac1` 接内置 2.5G PHY（WAN）。 |
| **QDMA** | Queue DMA。CPU 路径的 TX 队列调度引擎。 |
| **PDMA** | Packet DMA。CPU 路径的 RX/TX DMA，处理非卸载流量。 |
| **WEXT** | Wireless Extensions。`mt_wifi7` 通过 `wireless_handlers` 暴露 `iwpriv`/`iwconfig` 等用户态接口。 |

### 1.2 WARP 架构与模块划分

WARP 是一个独立的 kernel package（`package/mtk/drivers/warp/`），编译为 `mtk_warp.ko`（autoload 优先级 60）。其内部包含三个核心硬件子系统：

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

**关键源文件（`package/mtk/drivers/warp/src/`）**：

| 文件 | 职责 |
|------|------|
| `warp_main.c` | 模块入口，platform driver 注册/注销，WiFi chip probe/remove |
| `wed.c` | WED 核心：TX/RX ring 初始化/退出/reset/proc |
| `wdma.c` | WDMA 驱动实现 |
| `warp_tx_bm_v2.c` | TX Buffer Manager v2（V3 使用） |
| `warp_rx_bm.c` | RX Buffer Manager |
| `warp_rx_tkid.c` | RX Token ID 管理 |
| `warp_rx_page_bm.c` | RX Page Buffer Manager |
| `warp_ser.c` | SER (System Error Recovery) 监控线程 |
| `warp_wifi.c` | WiFi 接口实现 |
| `warp_proc.c` | procfs 接口 `/proc/warp_ctrl/` 完整实现 |
| `warp_bus.c` | 总线初始化，CPU tracer |
| `src/regs/reg_v3/` | MT7988 V3 寄存器定义 |
| `src/regs/reg_v3/warp_mt7988.c` | MT7988 平台专用代码 |
| `src/mcu/warp_fwdl.c` | WOCPU 固件下载 |
| `src/mcu/warp_woif.c` | WO (WOCPU) 接口主逻辑 |
| `src/mcu/warp_woctrl.c` | WO 状态机 |
| `src/mcu/warp_ccif.c` | AP↔WO CCIF 总线驱动 |
| `src/mcu/warp_msg.c` | 消息机制（kthread + 消息队列） |
| `src/mcu/warp_evt.c` | 事件处理 |

### 1.3 WARP vs WED 职责分工

| 维度 | WARP | WED |
|------|------|------|
| **层次** | 顶层框架，`mtk_warp.ko` 模块 | WARP 的子组件，`wed_entry` 结构 |
| **入口** | `warp_main.c` platform driver | `wed_init()` / `wed_exit()` |
| **职责** | 协调 WED + WDMA + WOCPU + WiFi | 管理 TX/RX DMA ring 和 buffer pool |
| **数据结构** | `warp_entry`（含 wifi/wdma/wed/woif/sw_conf） | `wed_entry`（含 res_ctrl/ser_ctrl/hw_cap） |
| **Buffer 管理** | 通过 WED 间接管理 | 直接管理 TX BM / RX BM / RX Page BM / RX TKID |
| **MCU 通信** | 通过 woif 子系统 | 不直接参与 |
| **procfs** | `/proc/warp_ctrl/warp{N}/` 顶层 | `/proc/warp_ctrl/warp{N}/wed` 子节点 |
| **与 WiFi 关系** | 注册/注销 WiFi client | 通过 `wifi_ops` 调用 WiFi 回调 |
| **与 HNAT 关系** | 通过 `warp_mtk.c` 中的 hook | 不直接交互 |
| **SER** | 通过 WED SER ctrl | 直接运行 SER 监控线程（100ms 周期 kthread） |

简言之：**WARP 是框架，WED 是引擎**。

### 1.4 数据路径全景图

#### 1.4.1 下行（WAN / LAN → WiFi 空口）

```
外部 RJ45
   │
   ▼
┌─────────────┐
│  GMAC       │  gmac0（DSA switch）或 gmac1（WAN）
└──────┬──────┘
       │
       ▼
┌─────────────────────────────────────────────┐
│  PPE（Packet Processing Engine）            │
│  查 FOE 表：BIND 命中 → 按 dp 转发           │
│  未命中 → 上送 CPU（QDMA/PDMA）              │
└─────────────┬───────────────────────────────┘
              │
              ▼
┌─────────────────────────────┐
│  WDMA（WiFi DMA）            │  PPE 与 WED 之间的 DMA 通道
└─────────────┬───────────────┘
              │
              ▼
┌─────────────────────────────┐
│  WED（WiFi Ethernet Dispatch）│  维护 WPDMA ring 映射
│  + WED TX BM（token/buffer）  │  填充 hnat_winfo（wcid/bssid）
│  + WED AMSDU Engine（可选）   │
└─────────────┬───────────────┘
              │
              ▼
┌─────────────────────────────┐
│  PCIe WPDMA TX ring          │  mt_wifi7 TX DMA
└─────────────┬───────────────┘
              │
              ▼
┌─────────────────────────────┐
│  MT7992 WiFi 基带/射频        │  空口 TX
└─────────────────────────────┘
```

#### 1.4.2 上行（WiFi 空口 → WAN / LAN）

```
WiFi 空口 RX
   │
   ▼
┌─────────────────────────────┐
│  MT7992 WiFi 基带/射频        │  空口 RX
└─────────────┬───────────────┘
              │
              ▼
┌─────────────────────────────┐
│  PCIe WPDMA RX ring          │  mt_wifi7 RX DMA
└─────────────┬───────────────┘
              │
              ▼
┌─────────────────────────────┐
│  WED WPDMA RX_D Engine       │  + RRO 重排序（WOCPU 固件）
│  → WED RX BM（buffer/token）  │  → WED WDMA RX 桥接
└─────────────┬───────────────┘
              │
              ▼
┌─────────────────────────────┐
│  WDMA → PSE → PPE             │  查反向 FOE 表
│  HIT_BIND → 硬件转发到 GMAC   │  MISS → 上送 CPU
└─────────────────────────────┘
```

#### 1.4.3 控制面（Netfilter / Flow Offload）

- 首个未命中包上 CPU 后，经过 `NF_INET_PRE_ROUTING` / `FORWARD` / `POST_ROUTING`。
- `hnat_nf_hook.c` 在 `POST_ROUTING` 调用 `skb_to_hnat_info()`，把 conntrack + route + neighbor 信息写入 FOE。
- WHNAT 路径：WARP 代理在 WiFi TX 时调用 `ra_sw_nat_hook_tx()`，把 `hnat_winfo` 写入 FOE，最终把表项置为 `BIND`。

---

## 2. WED 硬件初始化

### 2.1 版本与能力

MT7988 使用 `WARP_VERSION=3`，对应 `src/regs/reg_v3/` 寄存器目录。

**WARP_VERSION 映射**：

| SoC | WARP_VERSION | reg 目录 | WOCPU 数 | RRO |
|-----|-------------|----------|---------|-----|
| MT7622 | 1 | reg_v1 | 0 | 无 |
| MT7986 | 2 | reg_v2 | 1 | HW_RRO_2.0 |
| MT7988 | 3 | reg_v3 | 3 (WED0/1/2) | HW_RRO_2.0 + 3.0 |
| MT7987 | 3_1 | reg_v3_1 | 0 (wo_support=0) | HW_RRO_3.1 |

### 2.2 硬件能力位（hw_cap）

`warp_conf_hwcap()` 中设置的能力位：

```c
WED_HW_CAP_32K_TXBUF      = BIT(0),   // 32K TX buffer 描述符
WED_HW_CAP_RX_OFFLOAD     = BIT(1),   // RX 卸载到 WED
WED_HW_CAP_RX_BYPASS      = BIT(2),
WED_HW_CAP_RX_KO          = BIT(3),
WED_HW_CAP_RX_WOCPU       = BIT(4),   // RX 路径由 WOCPU 处理
WED_HW_CAP_TXD_PADDING    = BIT(5),
WED_HW_CAP_DYN_TXBM       = BIT(6),   // 动态 TX buffer manager
WED_HW_CAP_DYN_RXBM       = BIT(7),   // 动态 RX buffer manager
WED_HW_CAP_PASSIVE_INT    = BIT(8),
```

MT7988 实际启用：

```c
wed->hw_cap |= WED_HW_CAP_32K_TXBUF;
wed->hw_cap |= WED_HW_CAP_RX_OFFLOAD;
wed->hw_cap |= WED_HW_CAP_RX_WOCPU;
if (wed->sub_ver)
    wed->hw_cap |= WED_HW_CAP_TXD_PADDING;
```

### 2.3 V3 编译配置（`warp_cfg.h`）

```c
#define CFG_WDMA_DUAL_RX_RING    1   // WDMA 双 RX ring
#define CFG_HIF_TXD_SUPPORT      1   // HIF TXD 支持（32 个 64KB segment）
#define CFG_PAO_SUPPORT          1   // PAO (Packet Aggregation Offload)
#define CFG_RX_D_SUPPORT         1   // RX D 支持
#define CFG_RX_HW_RRO_2_0        1   // HW RRO 2.0
#define CFG_RX_HW_RRO_3_0        1   // HW RRO 3.0
```

### 2.4 WED platform driver probe 流程

**module_init 序列**（`warp_main.c`）：

```
warp_module_init()
  ├── memset(&sys_wc, 0, ...)           // 清零全局 warp_ctrl
  ├── spin_lock_init(&warp_ctrl->warp_lock)
  ├── warp_ctrl_proc_init(warp_ctrl)    // 创建 /proc/warp_ctrl/
  ├── warp_ctrl_init(warp_ctrl)
  │     ├── warp_ctrl->warp_num = wed_get_entry_num()  // 从 DTS 获取 WED 数量
  │     ├── 分配 warp_ctrl->entry[] 数组
  │     └── 对每个 entry: warp_entry_init()
  │           ├── warp->idx = idx
  │           ├── warp->slot_id = wed_get_slot_map(idx)
  │           ├── 初始化 sw_conf（默认值）
  │           └── warp_get_swconf_from_dts()
  └── bus_config_init(&warp_ctrl->bus)
```

**warp_probe() 序列**：

1. `warp_entry_assign_by_pdev(pdev)` — 绑定 pdev 到 warp entry
2. `warp_msg_init(warp->idx)` — 初始化消息系统
3. `warp_set_dma_mask(pdev, hw)` — 设置 DMA mask（支持 64-bit）
4. `warp_mtable_build_hw(warp)` — 构建 CR 映射表
5. `wed_init(pdev, warp->idx, wed)` — WED 初始化（ioremap、hw_cap、ring 分配、SER init）
6. `wdma_init(pdev, warp->idx, wdma, wed->ver)` — WDMA 初始化
7. `wifi_chip_set_irq(wifi, WIFI_REQUEST_IRQ, wed->irq)` — 请求 IRQ
8. `warp_bus_msi_set()` — MSI 设置
9. `wifi_chip_probe()` — WiFi 芯片探测
10. `warp_pdma_mask_set_hw()` — WPDMA mask 设置
11. `warp_bus_set_hw()` — 总线硬件配置
12. `warp_wifi_set_hw()` — WiFi 硬件配置
13. `woif_init(warp, bus)` — WO 接口初始化（固件下载）
14. `wifi->ops->set_attach(true)` — 通知 WiFi 已绑定

### 2.5 `wed_init()` 详细流程

```c
int wed_init(struct platform_device *pdev, u8 idx, struct wed_entry *wed)
{
    // 1. 获取 platform resource（IORESOURCE_MEM + IRQ）
    // 2. ioremap 寄存器地址空间
    // 3. 初始化硬件能力（warp_conf_hwcap）
    // 4. 分配并初始化 ring（TX ring + RX ring）
    // 5. RRO 初始化（V2+）
    // 6. 动态 TXBM tasklet 注册
    // 7. SER (System Error Recovery) 初始化
}
```

### 2.6 Ring 初始化层次

`warp_ring_init()` 驱动硬件 ring 配置的完整序列：

```
warp_ring_init()
  ├── warp_wdma_ring_init_hw(wed, wdma)      // WDMA ring 配置
  ├── warp_wed_init_hw(wed, wdma)             // WED 基础配置
  ├── warp_wdma_init_hw(wed, wdma, idx)       // WDMA 偏移配置
  ├── wed_txbm_init(wed, hw)                  // TX BM 软件初始化
  ├── wed_rx_bm_init(wed, hw)                 // RX BM 软件初始化
  ├── [DYN_RXBM] regist_ul_dybm_task(wed)     // 动态 RXBM tasklet
  ├── warp_wpdma_ring_init_hw(wed, wifi)      // WPDMA ring 初始化
  │     ├── warp_tx_ring_init_hw()             //   TX ring
  │     ├── warp_rx_ring_init_hw()             //   RX ring
  │     ├── warp_tx_bm_init_hw()               //   TX BM 硬件
  │     ├── warp_rx_data_ring_init_hw()        //   RX data ring
  │     ├── [RRO_3.0] warp_rx_rro_data_ring_init_hw()
  │     ├── [RRO_3.0] warp_rx_rro_page_ring_init_hw()
  │     ├── [RRO_3.0] warp_rx_ind_cmd_init_hw()
  │     ├── [RRO_3.0] warp_rx_page_bm_init_hw()
  │     ├── [RRO_3.1] warp_rx_rro_3_1_ring_init_hw()
  │     ├── warp_rx_rro_init_hw()
  │     └── warp_rx_route_qm_init_hw()
  ├── warp_int_ctrl_hw(ALL_INT_AGENT, true)   // 中断使能
  ├── warp_eint_init_hw(wed)
  ├── warp_eint_ctrl_hw(wed, true)
  └── [PAO] warp_pao_init_hw(wed, wifi)
```

### 2.7 MT7988 专用：3 个 WED 实例 + WDMA 端口映射

MT7988 支持 **3 个 WED 实例**（WARP_WED0=0, WARP_WED1=1, WARP_WED2=2），每个 WED 对应一个 WOCPU。

**WDMA 端口映射**（`warp_mt7988.c`）：

| WED idx | WDMA TX Port | WDMA RX Port |
|---------|-------------|-------------|
| WARP_WED0 | WDMA_PORT3 (0x3) | WDMA_PORT8 (0x8) |
| WARP_WED1 | WDMA_PORT3 (0x3) | WDMA_PORT9 (0x9) |
| WARP_WED2 | WDMA_PORT3 (0x3) | WDMA_PORT13 (0xd) |

TX 端口共享 PORT3，RX 端口各不同——因为 TX 是 WiFi → WED → eth 共用通道，RX 是 eth → WED → WiFi 需要区分目标 WOCPU。

**PCIE 基地址**（3 个 PCIE 槽位）：
- `PCIE_BASE_ADDR0 = 0x11300000`
- `PCIE_BASE_ADDR1 = 0x11310000`
- `PCIE_BASE_ADDR2 = 0x11290000`

### 2.8 RRO 初始化参数

```c
rro_ctrl->miod_cnt = MIOD_CNT;           // 16
rro_ctrl->mod_size = 16;
rro_ctrl->mid_size = mod_size + hw->max_rxd_size;
rro_ctrl->miod_entry_size = 128;
rro_ctrl->fdbk_cnt = FB_CMD_CNT;         // 1024
rro_ctrl->rro_que_cnt = RRO_QUE_CNT;     // 8192
rro_ctrl->miod_desc_base_mcu_view = 0x8000;
```

MIOD/FDBK 基地址从 DTS `mediatek,wocpu_dlm` 节点获取。

---

## 3. TX 数据路径

### 3.1 从协议栈到 WED 的简要流程

1. 协议栈通过 `ra0`/`rai0` 调用 `ndo_start_xmit()`。
2. WHNAT/WARP 判断 `hw_tx_en` 和 `wifi_hw_tx_allow()`；若允许硬件卸载，skb 进入 WED。
3. WED 从 TX BM 取一个 token，把 skb 映射到预分配 buffer，构造 `warp_bm_txdmad`。
4. 把 descriptor 写入对应 TX ring，更新 producer index。
5. WED/WDMA 把帧送到 PPE / GMAC；HNAT 若已绑定，直接根据 PPE entry 转发。
6. TX done 中断时，WED 根据 token id 回收 buffer。

### 3.2 TX Buffer Manager v2

MT7988 使用 `warp_tx_bm_v2.c`（ring-based BM，区别于 v1 的 page-based BM）。

**初始化参数**（`wed_txbm_init()`）：

```c
res->tkn_grp_sz = 0x80;                         // 128 token/组
res->token_num = hw->tx_token_nums - hw->sw_tx_token_nums;
res->tkn_vld_grp = res->token_num / res->tkn_grp_sz;
res->token_start = 0;
res->token_end = res->token_start + res->token_num - 1;

bm->ring_len = 65536;                           // 描述符环深度
bm->txd_len = sizeof(struct warp_bm_txdmad);
bm->pkt_num = hw->tx_buf_nums;                  // 实际预分配 buffer 数
bm->pkt_size = hw->tx_pkt_size;
bm->hif_dev = hw->hif_dev;
```

### 3.3 Token 机制

每个 TX descriptor（`warp_bm_txdmad`，2 DW）：

```
DW0: sdp0  — packet buffer DMA 地址低 32 位
DW1: token — token_id | sdp0 高 4 位（64bit 地址时）
```

`wed_tx_bm_dma_cb_init()` 用 `idr_alloc()` 把 token id 映射到 packet buffer，并把 `pkt_pa` 写入 descriptor。v2 使用 Linux `idr` 机制（区别于 v1 的 page-based group 管理）。

```c
pkt = page_frag_alloc(&bm->tx_page, dma_cb->pkt_size, GFP_ATOMIC | GFP_DMA32);
skb_id = idr_alloc(&bm->id, pkt, 0, bm->pkt_num, GFP_ATOMIC);
txd = (struct warp_bm_txdmad *)dma_cb->alloc_va;
WRITE_ONCE(txd->sdp0, dma_cb->pkt_pa & PARTIAL_TXDMAD_SDP0_L_MASK);
value = (skb_id << PARTIAL_TXDMAD_TOKEN_ID_SHIFT) & PARTIAL_TXDMAD_TOKEN_ID_MASK;
WRITE_ONCE(txd->token, value);
```

> **关键点**：token 耗尽或 BM ring 溢出时，WED 会阻塞新包，表现为"ping 正常但 iperf 吞吐极低"。

### 3.4 TX Ring 操作

`wed.c` 中的 `wed_tx_ring_init()` 按 WiFi chip 的 TX ring 数量（`hw->tx_ring_num`）分配 `warp_txdmad` descriptor ring。每个 descriptor 初始标记为 `WED_CTL_DMA_DONE`。

WiFi 驱动把要发送的帧填入 ring 后，WED 读取 descriptor 并通过 WDMA 送往 HNAT / GMAC。

### 3.5 TX BM v2 硬件初始化序列

1. `warp_txm_tkid_init_hw()` — 设置 TKID（PAUSE BM → 设置 VLD_GRP → 使能 FREE_FORMAT → 设置 START/END_ID）
2. 设置 `WED_MOD_RST.TX_BM=1`（复位 TX BM 模块）
3. 设置 `WED_TX_BM_BLEN`（BYTE_LEN = hw->tx_pkt_size）
4. 设置 `WED_TX_BM_BASE`（PTR = ring 首 cell PA）
5. 设置 `WED_TX_BM_INIT_PTR`（SW_TAIL_IDX | INIT_SW_TAIL_IDX）
6. **清除 LEGACY_EN**（使用 new BM 模式，区别于 v1）
7. 再次 `warp_txm_tkid_init_hw()`（重新设置 token）
8. 使能 `WED_CTRL`: TX_BM_EN | TX_FREE_AGT_EN | TX_TKID_ALI_EN
9. 清除 `WED_TX_TKID_CTRL.PAUSE`

### 3.6 与 HNAT 的 TX 交互

`warp_mtk.c` 中 `wifi_tx_tuple_add()`：

1. 当 skb 的 FOE_AI == `HIT_UNBIND_RATE_REACH`（流量达到绑定阈值）
2. 将 WiFi 元组信息写入 skb 的 FOE 区域：`FOE_WDMA_ID`、`FOE_RX_ID`、`FOE_WC_ID`、`FOE_BSS_ID`
3. PAO 模式额外写入：`FOE_USR_INFO`、`FOE_TID`、`FOE_IS_FIXEDRATE`、`FOE_IS_PRIOR`、`FOE_IS_SP`、`FOE_HF`、`FOE_AMSDU`
4. 调用 `ra_sw_nat_hook_tx(skb, wdma_rx_port)` 完成 HNAT 绑定

### 3.7 TX DMA 使能序列

```c
wed_dma_ctrl() TX 使能：
  1. WED_GLO_CFG.TX_DMA_EN = 1
  2. WED_WPDMA_GLO_CFG: TX_DDONE_CHK | TX_DDONE_CHK_LAST | TX_DRV_EN | RX_DDONE2_WR
  3. 清除 TX_TKID_KEEP（new BM 不需要保留 token id）
  4. WED_WDMA_RX_PREF_CFG: LOW_THRES=8, BURST_SIZE=16, ENABLE
  5. WED_WDMA_GLO_CFG.RX_DRV_EN = 1
```

### 3.8 PAO（Packet Aggregation Offload）

PAO 在 WED CTRL 寄存器的 bit 22 使能，在 WED TX BM 和 WDMA 之间执行 AMSDU 聚合，9 个聚合引擎并行处理，按 TID 分队列调度。

**PAO 初始化序列**：
1. `warp_pao_all_sta_info_init()` — 初始化所有 STA 的 AMSDU 参数
2. `warp_pao_set_hiftxd_src()` — 设置 HIF_TXD 源
3. `warp_pao_qmem_init()` — PSE QMEM 复位
4. MT7991/MT7992 特殊处理：清除 `WED_PAO_AMSDU_FIFO.IS_PRIOR0_RING`（Eagle E1 PCIE1 TxRing22 流控问题）
5. 使能 PAO：`WED_CTRL.WED_TX_PAO_EN=1`

---

## 4. RX 数据路径

### 4.1 RX Token

`warp_rx_tkid.c` 中的 `wed_rx_tkid_init()`：

```c
rx_tkid->tkn_grp_sz = 0x80;              // 128 token 一组
rx_tkid->token_num = hw->hw_rx_token_num;
rx_tkid->tkn_vld_grp = rx_tkid->token_num / rx_tkid->tkn_grp_sz;
rx_tkid->ring_len = rx_tkid->token_num;
rx_tkid->rxd_len = sizeof(struct warp_tkid_rxdmad);
```

RX 方向同样用 token 机制：硬件收到帧后返回 token，驱动用 token 找到对应的 skb buffer。

TKID 描述符（`warp_tkid_rxdmad`，2 DW）：
```
DW0: sdp0        — packet 物理地址低 32 位
DW1: sdp0_h[14:0] | source[15] | tkid[31:16]
```

### 4.2 WED RX Ring

`wed.c` 中的 `wed_rx_ring_init()`：

```c
ring_ctrl->ring_num = hw->rx_ring_num > min_ring_num ?
    hw->rx_ring_num : min_ring_num;
ring_ctrl->rxd_len = hw->rxd_size;
```

对于索引 `>= hw->rx_ring_num` 的 ring，标记为 `spare=true`，长度固定 `WED_MIN_RX_RING_SIZE=4`。

`rx_dma_cb_init()` 设置 `rxd->sdl0 |= (1 << TO_HOST_SHIFT)`，表示收到后上送主机。

### 4.3 RX 到 HNAT 的标记

WED 收到帧后，会在 skb 上设置 HNAT tag：`FOE_MAGIC_WED0`/`WED1`/`WED2`（`hnat.h` 中定义）。

```c
void wifi_rx_tuple_add(struct wifi_entry *wifi, u8 idx, unsigned char *rx_info)
{
    skb = (struct sk_buff *)info->pkt;
    if (IS_SPACE_AVAILABLE_HEAD(skb)) {
        if (idx == 2)
            FOE_MAGIC_TAG(skb) = FOE_MAGIC_WED2;
        else if (idx == 1)
            FOE_MAGIC_TAG(skb) = FOE_MAGIC_WED1;
        else
            FOE_MAGIC_TAG(skb) = FOE_MAGIC_WED0;

        FOE_ENTRY_NUM(skb) = info->ppe_entry;
        FOE_AI(skb) = info->csrn;
    }
}
```

HNAT 收到这类 skb 后，通过 `FROM_WED(skb)` 判断来源，并跳过 GMAC 专用处理。

`mtk_sw_nat_hook_rx()` 将 `FOE_MAGIC_WED0/1/2` 转换为对应的 `NR_WDMA0/1/2_PORT`，存入 `skb_hnat_sport(skb)`。

### 4.4 RX BM（Buffer Manager）

`warp_rx_bm.c`：

```c
res->ring_len = 65536;
res->rxd_len = sizeof(struct warp_bm_rxdmad);
res->pkt_num = hw->hw_rx_token_num;  // 硬件 RX token 数
res->pkt_len = hw->rx_pkt_size;

// DMA 描述符构造
rxd = (struct warp_bm_rxdmad *)dma_cb->alloc_va;
WRITE_ONCE(rxd->sdp0, dma_cb->pkt_pa & PARTIAL_RXDMAD_SDP0_L_MASK);
WRITE_ONCE(rxd->token, ...);
```

**动态 RXBM**（`WED_DYNAMIC_RXBM_SUPPORT`）：
- 初始 `vld_group=26`（26×128=3328 packets）
- `max_group=96`（96×128=12288 packets）
- 通过 tasklet 异步扩展/收缩 RX BM

### 4.5 RX DMA 使能序列

```c
wed_dma_ctrl() RX 使能：
  1. WED_GLO_CFG.RX_DMA_EN = 1
  2. WED_WPDMA_GLO_CFG: RX_DRV_EN | RX_DRV_RING0_PKT_PROC | RX_DRV_RING0_CRX_SYNC
  3. WED_WPDMA_RX_D_PREF_CFG: LOW_THRES=8, BURST_SIZE=16, ENABLE
  4. WPDMA_RX_D_GLO_CFG: INIT_PHASE_RXEN_SEL=0x2, RX_DRV_EN
  5. [RRO_3.0] RRO_RX_D_RING_CFG_ADDR_2.DRV_EN=1
```

### 4.6 RRO 3.0 RX 路径

1. WDMA RX → WED RX BM（分配 buffer）
2. WED RRO QM（硬件重排序，消除乱序，MSDU 级别）
3. WED Route QM（路由到正确的 WPDMA ring）
4. RRO RX_D Ring（重排序后的数据 ring）
5. RRO MSDU Page Ring（页面级 MSDU 管理，65536 ring, 8192 pages, 128 bytes/page）
6. RRO Ind Cmd Ring（指示命令）

---

## 5. WOCPU 固件加载

### 5.1 固件来源与命名

WOCPU 固件来自 `package/mtk/drivers/warp/src/bin/`，不是 `linux-firmware`：

```
7988_WOCPU0_RAM_CODE_release.bin
7988_WOCPU1_RAM_CODE_release.bin
7988_WOCPU2_RAM_CODE_release.bin
```

**安装规则**：`WED_HW_RRO_SUPPORT=y` 时，Makefile 安装固件到 `/lib/firmware/`：

```makefile
cp $(PKG_BUILD_DIR)/bin/*WOCPU*_RAM_CODE_release.bin $(1)/lib/firmware/;
```

### 5.2 运行时加载逻辑

`package/mtk/drivers/warp/src/mcu/warp_fwdl.c` 中 `warp_fw_init()`：

```c
// V3+ 命名：去掉 chip_name 前两位（如 mt7988 → 7988）
memcpy(bin_name, &chip_name[2], strlen(WARP_CHIP_SET)-2);
snprintf(bin_name + (strlen(WARP_CHIP_SET)-2), ...,
    "_WOCPU%d_RAM_CODE_release.bin", warp->idx);

if (request_firmware_direct(&fw_entry, bin_name, &pdev->dev) != 0) {
#ifdef CONFIG_WARP_WO_EMBEDDED_LOAD
    // fallback 到 build 时内嵌的 WO*_firmware.h
#else
    goto err_out;
#endif
}
```

MT7988 实际请求的文件名：
```
/lib/firmware/7988_WOCPU0_RAM_CODE_release.bin
/lib/firmware/7988_WOCPU1_RAM_CODE_release.bin
/lib/firmware/7988_WOCPU2_RAM_CODE_release.bin
```

### 5.3 固件格式（Tailer 结构）

`warp_fwdl_mcu_mode()` 从固件尾部解析 **common tailer**（36 字节）和 **region tailers**（每个 40 字节）：

**Common Tailer**：
```
chip_id, eco_ver, num_of_region, format_ver, ram_ver, build_date, crc
```

**Region Tailer**（每个 region）：
```
Decomp crc, Decomp size, Decomp block size, Target address, Download size, Feature set
```

### 5.4 加载流程（MCU Mode）

1. `warp_fwdl_ctrl_init_mcu_mode()`：通过 DTS 获取 3 个 region
   - `region[0]`：WO EMI（`mediatek,wocpu_emi`）— 主内存
   - `region[1]`：WO ILM（`mediatek,wocpu_ilm`）— 指令内存
   - `region[2]`：WO DATA（`mediatek,wocpu_data`）— 数据内存
   - `boot_setting`：WO BOOT（`mediatek,wocpu_boot`）— 启动配置

2. `warp_fw_init()`：`request_firmware_direct()` 或 fallback 到内嵌数组
3. `warp_fwdl_mcu_mode()`：按 region 把固件 `memcpy` 到 ioremap 区域
4. `warp_fwdl_write_start_address()` 写启动地址
5. `warp_fwdl_reset()` 释放 WOCPU reset
6. `warp_fwdl_ready_check_mcu_mode()` 轮询 `WED_DUMMY_CR_FWDL` 直到清零（超时 3 秒），值为 0 表示 WOCPU ready

### 5.5 Device Tree 节点（MT7988）

MT7988 支持 **3 个 WOCPU**（WOCPU0/WOCPU1/WOCPU2），每个有独立的 EMI 和 ILM，DLM 共享：

| DTS Compatible | 用途 |
|----------------|------|
| `mediatek,wocpu0_emi` / `wocpu1_emi` / `wocpu2_emi` | WOCPU 主内存（各有独立地址） |
| `mediatek,wocpu0_ilm` / `wocpu1_ilm` / `wocpu2_ilm` | WOCPU 指令本地内存（各 0x8000） |
| `mediatek,wocpu_dlm` | 数据本地内存（共享，各实例 0x2000） |
| `mediatek,wocpu_data` | 数据内存（`shared=<1>`） |
| `mediatek,wocpu_boot` / `mediatek,wocpu0/1/2_boot` | 启动地址 |
| `mediatek,ap2woccif` | AP↔WO CCIF 通信接口 |

**WOCPU 复位地址**：
- `WOCPU0_MCUSYS_RESET_ADDR = 0x15194050`
- `WOCPU1_MCUSYS_RESET_ADDR = 0x15294050`
- `WOCPU2_MCUSYS_RESET_ADDR = 0x15394050`

### 5.6 为什么不能用 linux-firmware 的 `mt7988_wo_*.bin`

1. **接口版本不同**：WARP 驱动按 `FW_V3_COMMON_TAILER_SIZE` / `FW_V3_REGION_TAILER_SIZE` 解析尾部，linux-firmware 的 bin 没有该 tailer。
2. **WOCPU 启动地址约定不同**：`warp_fwdl_write_start_address()` 写入的 reset 向量地址与 MTK SDK 固件匹配。
3. **运行时请求文件名不同**：驱动请求 `7988_WOCPU*_RAM_CODE_release.bin`，linux-firmware 通常是 `mt7988_wo_*.bin`。
4. **region 布局/解压格式不同**：即使重命名，region 地址和 feature set 也可能不一致，导致 WOCPU 无法启动。

### 5.7 WOCPU 状态机

WO 状态转换（`warp_woctrl.c`）：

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

---

## 6. WARP 与 mt_wifi7 WHNAT 的分工

### 6.1 功能分工表

| 功能 | WARP (`kmod-warp`) | mt_wifi7 WHNAT 插件（旧，已注释） |
|------|-------------------|---------------------------------|
| WED 硬件初始化 | ✅ `wed.c` | ❌ |
| WOCPU 固件加载 | ✅ `warp_wo.c` / `warp_fwdl.c` | ❌ |
| RX page/token buffer | ✅ `warp_rx_page_bm.c` | ❌ |
| WiFi chip TX/RX ring 绑定 | ❌（通过 `wifi_ops`） | ✅ `woe_wifi.h/.c` |
| 调用 HNAT hook | ✅ `warp_mtk.c` | ✅ `woe_main.c` |
| WDMA 端口映射 | ✅（独立 WDMA） | ✅ `wdma.c` |

> **说明**：旧 WHNAT 插件目录 `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/` 在当前 Makefile 中已被注释掉。WHNAT hook（调用 HNAT、注册 WiFi 接口）实际由 `package/mtk/drivers/warp/` 驱动实现。旧插件代码仅作历史参考。

### 6.2 实际启动顺序

1. `kmod-mediatek_hnat` 先加载，初始化 PPE，`hnat_enable_hook()` 注册 WHNAT hook 函数指针。
2. `kmod-warp` 加载，probe WED platform device，加载 WOCPU 固件。
3. `kmod-mt_wifi7` 加载，WARP 驱动中的 WED/WHNAT 接口绑定到 `mediatek,wed` platform device，调用 HNAT hook 注册 WiFi 接口。
4. WiFi 接口 up 后，PPE 学习流表，WHNAT/WED 开始卸载数据路径。

### 6.3 mt_wifi7 内嵌 WARP 与独立包的差异

mt_wifi7 内嵌版本位于 `package/mtk/drivers/mt_wifi7/src/warp_driver/warp/`，与独立包 `package/mtk/drivers/warp/` 文件结构几乎相同。

**内嵌版本独有文件**：
- `bin/7988_WOCPU{0,1,2}_RAM_CODE_release.bin` — WOCPU 固件二进制

**代码差异**（4 个文件）：

| 文件 | 差异 |
|------|------|
| `warp_woctrl.c` | 日志级别：reset control 获取失败（常见 -517）从 `WARP_DBG_OFF` 改为 `WARP_DBG_INF`（无害错误） |
| `warp_ser.c` | SER 线程 sleep 从 `msleep_interruptible` 改为 `msleep`（避免被信号中断） |
| `warp_proc.c` | procfs 实现有差异 |
| `Makefile` | 内嵌版本额外增加 `CONFIG_MTK_MEMORY_SHRINK` 条件判断块 |

### 6.4 WiFi 驱动绑定（EXPORT_SYMBOL 接口）

WiFi 驱动通过以下函数与 WARP 交互：

| 函数 | 用途 |
|------|------|
| `warp_alloc_client()` | 分配 wifi_hw 结构 |
| `warp_register_client()` | 注册 wifi_ops + 创建 platform driver |
| `warp_client_remove()` | 移除绑定 |
| `warp_ring_init()` / `warp_ring_exit()` | 初始化/释放所有 ring + BM + 中断 |
| `warp_wlan_tx()` / `warp_wlan_rx()` | TX/RX 路径入口 |
| `warp_isr_handler()` | 中断处理入口 |
| `warp_dma_handler()` | DMA 控制入口 |
| `warp_reset_handler()` | SER/reset 入口 |
| `warp_msg_send_cmd_handler()` | 发送消息到 WO |
| `warp_hb_chk_handler()` | 心跳检查 |
| `warp_set_pao_sta_info()` | 设置 PAO STA 信息 |

### 6.5 `wifi_hook_if[]` 注册机制

`mtk_ppe_dev_register_hook()` 在 HNAT 中执行：

1. 跳过非 WHNAT 接口（`IS_WHNAT(dev)` 为 false 时返回）。
2. 如果 `ext_if` 表中还没有该设备名，分配 `extdev_entry` 并加入 `ext_if[]`。
3. `dev_hold(dev)` 并把 `dev` 指针存入 `hnat_priv->wifi_hook_if[i]`。

**关键风险**：`IS_WHNAT()` 存在循环依赖——接口需要先被注册到 `wifi_hook_if[]`，`IS_WHNAT` 才为 true。在接口注册前，`IS_WHNAT(dev)` 永远返回 false。

### 6.6 关键配置开关

```
CONFIG_MTK_WIFI7_WHNAT_SUPPORT=m
CONFIG_MTK_WIFI7_FAST_NAT_SUPPORT=y
```

- 若关闭 `WHNAT_SUPPORT` 或 `FAST_NAT_SUPPORT`，`mt_wifi7` 不再依赖 HNAT，但 WED/WOCPU 仍可能工作（只做 WiFi 侧卸载，不走 PPE）。
- 若两者都开但 HNAT 加载失败，WiFi 数据路径会回退到 CPU 转发，吞吐大幅下降。

---

## 7. 调试 proc 接口

### 7.1 procfs 目录结构

procfs 根目录：`/proc/warp_ctrl/`

```
/proc/warp_ctrl/
├── tracer                  (CPU tracer)
├── conf                    (S/W 配置显示)
├── warp0/                  (每个 WARP 实例)
│   ├── warp                (基本信息)
│   ├── cfg                 (H/W 状态)
│   ├── cr                  (CR 读写)
│   ├── ctrl                (HW_TX_EN 开关)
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
└── warp2/                  (第三个 WARP 实例)
```

### 7.2 `wed` 节点命令列表

使用方式：`echo N [args] > /proc/warp_ctrl/warp{N}/wed`

| 编号 | 命令 | 说明 |
|------|------|------|
| 0 | WED_PROC_TX_RING_BASIC | dump WED 基本信息 |
| 1 | WED_PROC_TX_BUF_BASIC | dump buffer 资源 |
| 2 [tkid] | WED_PROC_TX_BUF_INFO | dump 每个 packet info |
| 3 [ringid] [idx] | WED_PROC_TX_RING_CELL | dump ring cell |
| 4 [ringid] [idx] | WED_PROC_TX_RING_RAW | dump ring raw 数据 |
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
| 19 [wcid] | WED_PROC_PAO_WCID_STAT | PAO WCID 统计 |
| 20 [wcid] [...] | WED_PROC_PAO_SET_WCID_STAT | 设置 PAO WCID |
| 21 | WED_PROC_MEM_INFO | 内存泄漏信息 |
| 22 [se_id] | WED_PROC_RRO_SE_GET_PN | RRO SE 获取 PN |

### 7.3 `wdma` 节点命令

| 编号 | 命令 | 说明 |
|------|------|------|
| 0 | WDMA_PROC_BASIC | 基本信息 |
| 1 [ringid] [idx] | WDMA_PROC_RX_CELL | RX ring cell |

### 7.4 `ctrl` 节点

```
echo "0 1" > /proc/warp_ctrl/warp0/ctrl   # 打开 HW_TX_EN
echo "0 0" > /proc/warp_ctrl/warp0/ctrl   # 关闭 HW_TX_EN（不调用 wifi_tx_tuple_add）
```

注意：`HW_TX_EN=0` 只是让 `warp_wlan_tx()` 不再调用 `wifi_tx_tuple_add()`，WED 硬件本身不会真正关闭。

### 7.5 `cr` 节点（寄存器读写）

```
echo [type] [rw] [addr] {value} > /proc/warp_ctrl/warp0/cr

type: 0=WED, 1=WDMA, 2=WIFI, 3=WOCPU
rw:   0=READ, 1=WRITE
```

### 7.6 `stat` 节点

```
echo 0~5 > stat    # Log level: OFF/ERR/WAR/INF/LOU/ALL
echo 10 > stat     # 触发 SER
echo 11 > stat     # SER dump
```

### 7.7 关键调试命令速查

```bash
# 查看 WARP 基本信息
cat /proc/warp_ctrl/warp0/warp

# 查看 WED 版本和调试命令列表
cat /proc/warp_ctrl/warp0/wed

# 读取 WED 寄存器
echo "0 0 0x100" > /proc/warp_ctrl/warp0/cr   # 读 WED offset 0x100
echo "0 0 0x208" > /proc/warp_ctrl/warp0/cr   # 读 WED_GLO_CFG

# 写入寄存器
echo "0 1 0x208 0x10" > /proc/warp_ctrl/warp0/cr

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

# 设置 log level
echo 5 > /proc/warp_ctrl/warp0/stat    # ALL
```

### 7.8 debugfs 节点（内核补丁 `999-3059` 新增）

路径前缀：`/sys/kernel/debug/`（具体挂载取决于 eth 驱动注册路径）

| 节点名 | 权限 | 内容 |
|--------|------|------|
| `txinfo` | 0400 | TX 环/队列状态 + ring Qcnt 计算 |
| `rxinfo` | 0400 | RX 环/RRO/WDMA/BM 状态 |
| `cfg` | 0600 | 全面的硬件配置寄存器 dump（6 个分组） |
| `amsdu` | 0400 | AMSDU 引擎状态（V3+） |
| `rro` | 0400 | RRO 状态（V3+） |
| `reg_set` | 0200 | 写 WED 寄存器 |

---

## 8. 常见故障排查

### 8.1 症状→检查点映射

| 现象 | 优先检查 |
|------|---------|
| WARP 模块未加载 | `lsmod \| grep mtk_warp`；检查 autoload 优先级（60） |
| WED probe 失败 | 检查 DTS `mediatek,wed` 节点；`dmesg \| grep warp` |
| WOCPU 固件下载失败 | 检查 `/lib/firmware/7988_WOCPU*_RAM_CODE_release.bin` 是否存在；`dmesg \| grep "WO FW DL"` |
| WOCPU 无响应 | 检查 `cat /proc/warp_ctrl/warp0/wo` 心跳；`dmesg \| grep "wo exception"` |
| ping 通但吞吐极低 | `/proc/warp_ctrl/warp0/wed` 的 token/budget（`echo 8 > wed`）；`dmesg` WED TX busy |
| 高并发 panic | WED ring 溢出、dynamic BM 失败、`g_ppdev` NULL |
| RX 丢包严重 | RX BM ring 是否耗尽（`echo 15 > wed`）；RRO 状态（`cat rro`） |
| SER 频繁触发 | `echo 18 > wed` 查看 SER 计数；`echo 11 > stat` SER dump |
| 内存泄漏 | `echo 21 > wed`（需启用 WED_MEM_LEAK_DBG） |
| 关闭 WHNAT 后正常 | `echo 0 0 > /proc/warp_ctrl/warp0/ctrl` 确认是 WED 路径问题 |
| DMA 停滞 | `echo 5 > wed`；`echo "0 0 0x60" > cr` 读 WED_ST |
| `reset control` 获取失败 (-517) | 无害，WARP 使用寄存器复位代替 |

### 8.2 关键日志关键字

| 关键字 | 含义 | 来源 |
|--------|------|------|
| `wocpu is ready` | WOCPU 固件下载成功 | warp_fwdl.c |
| `WO FW DL failed` | WOCPU 固件下载失败 | warp_fwdl.c |
| `wo exception happen` | WOCPU 异常 | warp_woif.c |
| `chip_id=xxx is in WHNAT support list` | WiFi 芯片被 WARP 支持 | warp_main.c |
| `probe fail since warp/pdev is Full` | WARP entry 已满 | warp_main.c |
| `reset control` | reset control 获取状态（-517 无害） | warp_woctrl.c |
| `Dynamic TXBM is enabled/disabled` | 动态 TXBM 状态 | wed.c |

### 8.3 常用排查命令

```bash
# 1. 确认 WARP 模块加载
lsmod | grep mtk_warp

# 2. 确认 WOCPU 固件存在
ls -l /lib/firmware/*WOCPU*.bin

# 3. 查看 WARP/WED 初始化日志
dmesg | grep -iE "warp|wed|wdma|wocpu|wo_cpu"

# 4. 查看 WED 状态
cat /proc/warp_ctrl/warp0/stat

# 5. 查看 TX free token 计数
echo 8 > /proc/warp_ctrl/warp0/wed

# 6. 查看 TXBM 动态统计
echo 14 > /proc/warp_ctrl/warp0/wed

# 7. 查看 RXBM 统计
echo 15 > /proc/warp_ctrl/warp0/wed

# 8. 查看 SER 错误计数
echo 18 > /proc/warp_ctrl/warp0/wed

# 9. 临时关闭 HW_TX_EN 排查
echo 0 0 > /proc/warp_ctrl/warp0/ctrl

# 10. 重新开启
echo 0 1 > /proc/warp_ctrl/warp0/ctrl
```

### 8.4 关键宏定义速查

| 宏 | 值 | 说明 |
|----|----|------|
| WED_POLL_MAX | 100 | 轮询最大次数 |
| MIOD_CNT | 16 | MIOD 条目数 |
| FB_CMD_CNT | 1024 | Feedback 命令数 |
| RRO_QUE_CNT | 8192 | RRO 队列数 |
| MAX_GROUP_SIZE | 256 | 最大 BM 组数（32768 packet） |
| WED_THREAD_PERIOD | 100 | SER 轮询周期（ms） |
| WED_MAX_ERR_CNT | 10 | SER 最大错误计数 |
| WED_SER_RECOVERY_DEFAULT | false | SER 恢复默认关闭 |

---

## 9. 待进一步研究

1. **WED 中断与 WOCPU 的精确分工**：WED 中断哪些由 Host CPU 处理、哪些由 WOCPU 直接响应，以及 SER（State Error Recovery）时如何同步。
2. **WPDMA ring 与 WED ring 的 descriptor 映射细节**：特别是 multi-BSS / MLO 场景下 `ringidx` 如何选择。
3. **`hnat_winfo_pao` 各字段的实际生效条件**：`is_fixedrate`、`is_prior`、`amsdu` 等在 WED 中如何影响 TX descriptor。
4. **PPD 路径在 DSA 场景下的完整流程**：`g_ppdev` 的选择逻辑，以及 `mtketh-ppd` 未显式配置时的默认行为。
5. **MT7988 三个 PPE 的负载均衡/分流策略**：`mtketh-ppe-num = <3>` 时，流如何 hash 到不同 PPE。
6. **IPv6 HNAT 在 AP 模式下的具体限制**：哪些 IPv6 封装/扩展头会导致 fallback 到 CPU。
7. **MLO（Multi-Link Operation）与 HNAT 的兼容性**：MLO 接口名是否会被 HNAT 正确识别为 `ext_if`。
8. **SER 恢复默认关闭的原因与启用风险评估**：`WED_SER_RECOVERY_DEFAULT = false`，需要了解自动恢复的副作用。
9. **RX token 释放未实现的后果**（`wed_release_rx_token()` 直接返回 -1）：长时间运行是否会导致 RX token 耗尽。
10. **动态 BM 双向（TX+RX）的实际触发条件和性能影响**：V3 同时支持动态 TX BM 和动态 RX BM，各自的 tasklet 调度策略需要深入分析。

---

## 10. 参考文件

**WARP 核心驱动**：
- `package/mtk/drivers/warp/src/warp_main.c`
- `package/mtk/drivers/warp/src/wed.c`
- `package/mtk/drivers/warp/src/wed.h`
- `package/mtk/drivers/warp/src/wdma.c`
- `package/mtk/drivers/warp/src/wdma.h`
- `package/mtk/drivers/warp/src/warp_tx_bm_v2.c`
- `package/mtk/drivers/warp/src/warp_rx_bm.c`
- `package/mtk/drivers/warp/src/warp_rx_tkid.c`
- `package/mtk/drivers/warp/src/warp_rx_page_bm.c`
- `package/mtk/drivers/warp/src/warp_ser.c`
- `package/mtk/drivers/warp/src/warp_wifi.c`
- `package/mtk/drivers/warp/src/warp_wifi.h`
- `package/mtk/drivers/warp/src/warp_proc.c`
- `package/mtk/drivers/warp/src/warp.h`

**MT7988 平台专用**：
- `package/mtk/drivers/warp/src/regs/reg_v3/warp_mt7988.c`
- `package/mtk/drivers/warp/src/regs/reg_v3/warp_hw.c`
- `package/mtk/drivers/warp/src/regs/reg_v3/pao_hw.c`
- `package/mtk/drivers/warp/src/regs/reg_v3/txbm_hw_v2.c`

**MCU 子系统**：
- `package/mtk/drivers/warp/src/mcu/warp_fwdl.c`
- `package/mtk/drivers/warp/src/mcu/warp_wo.c`
- `package/mtk/drivers/warp/src/mcu/warp_woif.c`
- `package/mtk/drivers/warp/src/mcu/warp_woctrl.c`
- `package/mtk/drivers/warp/src/mcu/warp_ccif.c`
- `package/mtk/drivers/warp/src/mcu/warp_msg.c`

**平台集成**：
- `package/mtk/drivers/warp/src/warp_platform/warp_mtk.c`

**HNAT 交互**：
- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat.c`
- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat.h`
- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_nf_hook.c`

**WED 内核补丁**：
- `target/linux/mediatek/patches-6.6/9993.patch`（DTS WED 节点）
- `target/linux/mediatek/patches-6.6/999-*`（WED 补丁组）

**WiFi 闭源栈交互**：
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/warp_proxy/warp_proxy.c`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/rt_main_dev.c`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/rt_linux_txrx_hook.h`

---

## 勘误记录

| 时间 | 位置 | 修正内容 | 原错误原因 |
|------|------|----------|------------|
| 2026-06-15 | 旧05 第5节 | DBDC 死锁问题标记为**已解决** | 该补丁已合并，但方向列表仍按待研究状态保留 |
| 2026-06-15 | 旧05 第3.6节 | `devname_ridx` 格式修正为 `<芯片名>_<mainidx>_<subidx>` | 未核对 `l1dat_parser.lua` 中 `dev.INDEX` 实际为芯片名 |
| 2026-06-15 | 旧05 第7.7、11.2节 | 说明 `plug_in/whnat/` 旧代码仅作历史参考 | 未核对 `mt_wifi7` 当前 Makefile 已注释掉旧 WHNAT 插件目录 |
| 2026-06-15 | 旧05 第11.4节 | 改为描述当前已合并的 DBDC 死锁修复实现 | 补丁合并后未及时重写该节 |
| 2026-06-30 | 新建本文档 | 合并旧14和旧05的WARP/WED部分，补充WARP精读、MT7988专用代码、WED内核补丁组三篇深度分析 | 原内容分散在多个文档中，需要统一入口 |

---

## 11. 深度技术解读

### 11.1 WOCPU 通信协议（CCIF 总线）

AP CPU 与 WOCPU 之间通过 **CCIF（Cross-Core InterFace）** 总线通信。`warp_ccif.c` 实现底层传输：

```
AP CPU                          WOCPU (Andes N9)
  │                                │
  ├─ ccif_write(TX) ──────────────→ ccif_read(RX)
  │  写入 CCIF TX 寄存器           │
  │                                │
  ├─ ccif_read(RX) ←────────────── ccif_write(TX)
  │  读取 CCIF RX 寄存器           │
  │                                │
  └─ 中断通知 ←────────────────── 中断通知
```

**CCIF 寄存器布局**（per WED instance）：
- `CCIF_TX_BASE + 0x00`：TX 控制/状态
- `CCIF_TX_BASE + 0x04`：TX 数据
- `CCIF_RX_BASE + 0x00`：RX 控制/状态
- `CCIF_RX_BASE + 0x04`：RX 数据

**消息机制**（`warp_msg.c`）：
- 使用内核线程（kthread）处理消息队列
- AP→WO：`warp_msg_send()` → 入队 → CCIF 写 → WO 中断
- WO→AP：CCIF 写 → AP 中断 → kthread 出队 → `warp_evt.c` 事件分发
- 支持超时重传（默认 3 次，每次 100ms）

### 11.2 WED SER 恢复机制

`warp_ser.c`（SER = System Error Recovery）运行一个 100ms 周期的监控 kthread：

**检测条件**（四项阈值）：
| 计数器 | 阈值 | 含义 |
|--------|------|------|
| `wpdma_idle_cnt` | 连续 5 次 | WPDMA 空闲（无数据流动） |
| `tx_dma_err_cnt` | 10 | TX DMA 错误计数 |
| `wdma_err_cnt` | 10 | WDMA 错误计数 |
| `tx_bm_err_cnt` | 10 | TX Buffer Manager 错误计数 |

**恢复流程**（`WED_SER_RECOVERY_DEFAULT = false` 时仅 dump）：
1. 打印全部 WED/WDMA 寄存器 dump
2. 打印 TX/RX ring 状态（CIDX/DIDX）
3. 打印 Token 使用情况
4. **不自动恢复**（需手动 `echo 10 > /proc/warp_ctrl/warp0/stat` 触发）

如果启用自动恢复：
1. 暂停 WED TX（`WED_CTRL_FLD_WED_TX_BM_EN = 0`）
2. 清空 TX/RX ring
3. 通知 WiFi 驱动暂停流量（`wifi_ops->stop_traffic`）
4. 重置 WDMA
5. 重新初始化 Buffer Manager
6. 恢复 WED TX
7. 通知 WiFi 驱动恢复流量

**为什么不默认开启自动恢复**：
- 恢复过程约 500ms-2s，期间 WiFi 完全中断
- WOCPU 固件可能处于未知状态，仅 reset WED 可能不够
- 虚假触发（如瞬间 burst 导致计数超阈值）会导致不必要的恢复
- 建议：先用 `WED_SER_RECOVERY_DEFAULT = false` 运行，如果 SER 频繁触发再考虑启用自动恢复

### 11.3 WDMA 端口与 PPE 交互

WDMA（WiFi DMA）是 WED 与 PPE 之间的桥梁：

```
WED ──TX──→ WDMA ──→ PPE（注入 FOE 查找）
PPE ──RX──→ WDMA ──→ WED ──→ WiFi
```

**端口映射**（所有 WDMA TX 都走 PPE0）：
| WDMA idx | RX PSE Port | TX PSE Port | 对应 WiFi |
|----------|-------------|-------------|-----------|
| 0 | NR_WDMA0_PORT (8) | NR_PPE0_PORT (3) | band0 |
| 1 | NR_WDMA1_PORT (9) | NR_PPE0_PORT (3) | band1 |
| 2 | NR_WDMA2_PORT (13) | NR_PPE0_PORT (3) | band2 |

**关键限制**：所有 WiFi 卸载流量都注入 **PPE0**。这意味着：
- PPE0 负载 = 有线 LAN/WAN + 所有 WiFi 流量
- PPE1 仅服务 WAN（gmac1）
- PPE2 空转（gmac2 disabled）
- 如果 WiFi 吞吐极高（>2 Gbps 双向），PPE0 可能成为瓶颈

### 11.4 已知陷阱

1. **RX token 释放未实现**：`wed_release_rx_token()` 直接返回 -1。RX token 由 WED 硬件自动回收（通过 RX BM free bitmap），但驱动侧无主动释放路径。如果 WED 硬件回收失败（如硬件 BUG），token 泄漏会导致 RX 路径阻塞。

2. **动态 BM 的 tasklet 调度竞争**：V3 同时支持 TX BM 和 RX BM 的动态分配。两者的 tasklet 可能同时触发，操作同一 `wed_entry` 的共享字段。代码中通过 `spin_lock(&wed->lock)` 保护，但 tasklet 优先级高于 kthread，高负载下可能长时间持有锁。

3. **WED 与 HNAT 加载顺序**：WARP（autoload 60）→ WiFi（autoload 61）→ HNAT hook 注册。如果 WARP 加载失败（固件缺失），`mt_wifi7` 的 WHNAT 插件调用 `ppe_dev_register_hook` 时 HNAT 可能尚未就绪，导致 WiFi 接口不被 HNAT 识别。表现为：`cat /sys/kernel/debug/hnat/whnat_interface` 为空。修复：`iwpriv ra0 set hw_nat_register=1`。

4. **WOCPU 固件版本不匹配的隐蔽故障**：如果三个 WOCPU 固件不是同一批次编译（`ram_built_date` 时差 > 90s），WOCPU 之间的消息格式不一致。此时 WOCPU0 可能正常 ready，但 WOCPU1 发送的 inter-WOCPU 消息被 WOCPU0 拒绝，导致 WED1 的某些功能静默失效（如 RRO 重排序不正确、PAO 聚合异常）。表现为吞吐量正常但偶发丢包或乱序——很难定位到固件版本。

5. **procfs `cr` 节点的危险性**：`/proc/warp_ctrl/warp0/cr` 允许直接读写 WED/WDMA/WiFi CR 寄存器。写错一个比特可能导致 DMA 地址错误、内存损坏或总线 hang。**仅调试用，生产环境应禁用或限制权限**。
