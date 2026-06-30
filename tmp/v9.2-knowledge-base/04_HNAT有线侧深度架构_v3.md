# MTK HNAT 有线侧深度架构文档

> **设备**: TL-7DR7230 v2 (MT7988D SoC, NETSYS_V3)
> **HNAT 版本**: V3 (MTK_HNAT_V3)
> **PPE 实例数**: 3 (MAX_PPE_NUM=3)
> **FOE 表**: 默认 32768 条目, 每条目 128 字节
> **代码基线**: 0621V2-mt798x-6.6-mtwifi

---

## 目录

0. [编译与版本体系](#0-编译与版本体系)
1. [PPE 硬件架构](#1-ppe-硬件架构)
2. [FOE 条目格式完整](#2-foe-条目格式完整)
3. [数据路径](#3-数据路径)
    - [3.8 skb 标记生命周期](#38-skb-标记生命周期)
    - [3.9 FROM_WED 标记与 WED 接口识别](#39-from_wed-标记与-wed-接口识别)
4. [Netfilter 集成与 WHNAT 绑定](#4-netfilter-集成)
5. [外部接口管理](#5-外部接口管理)
6. [DSA 集成](#6-dsa-集成)
7. [QoS 集成](#7-qos-集成)
8. [DebugFS 接口全清单](#8-debugfs-接口全清单)
9. [故障诊断指南](#9-故障诊断指南)
10. [rz 修改标注](#10-rz-修改标注)
11. [已知缺陷与陷阱](#11-已知缺陷与陷阱)
12. [编译与运行时影响分析](#12-编译与运行时影响分析)

---

## 0. 编译与版本体系

> 来源：旧研究 05-内核驱动-HNAT与PPE.md 第 1.1-1.2 节 + 精读-HNAT深度.md 第 1 节

### 0.1 文件清单

| 文件 | 行数 | 职责 |
|------|------|------|
| `hnat.h` | 1351 | 数据结构定义：FOE 表项、PPE 寄存器、驱动私有数据、所有宏/枚举 |
| `hnat.c` | 1049 | 模块加载/卸载、PPE 硬件初始化、DTS 解析、roaming、平台数据 |
| `hnat_nf_hook.c` | 3486 | NF hook 注册、包加速判断、FOE 表项创建（核心逻辑） |
| `hnat_debugfs.c` | 3210 | debugfs 调试接口、表项查询/删除、QoS/老化配置、HASH 计算 |
| `hnat_stag.c` | 65 | DSA Special Tag 填充（仅 `CONFIG_NET_DSA_MT7530` 时编译） |
| `hnat_mcast.c` | 354 | 组播加速：IGMP snooping 集成、PPE 组播寄存器配置 |
| `nf_hnat_mtk.h` | 180 | skb headroom 描述符结构、CPU reason 码、FOE_MAGIC 常量 |
| `hnat_mcast.h` | 69 | 组播表/组播寄存器数据结构 |

编译目标：`mtkhnat-objs := hnat.o hnat_nf_hook.o hnat_debugfs.o hnat_mcast.o`（`hnat_stag.o` 为条件编译）。

### 0.2 版本宏体系

| 宏 | 对应芯片 | MAX_PPE_NUM | 表项大小 | whnat | per_flow_accounting | num_of_sch |
|----|----------|-------------|----------|-------|---------------------|------------|
| `CONFIG_MEDIATEK_NETSYS_V3` | MT7988（本仓） | 3 | 128 B | true | true | 4 |
| `CONFIG_MEDIATEK_NETSYS_V2` | MT7981/MT7986 | 2 | 96 B | true | true | 4 |
| 无上述宏 | MT7621/MT7622/MT7629 | 1 | 80 B | false | false | 2 |

### 0.3 平台数据与 DTS compatible 匹配

| 变体 | DTS compatible | NETSYS 版本 | 匹配芯片 |
|------|---------------|-------------|---------|
| hnat_data_v1 | `mtk-hnat_v1` | V1.1 | MT7621 等 |
| hnat_data_v2 | `mtk-hnat_v2` | V1.2 | MT7622 |
| hnat_data_v3 | `mtk-hnat` / `mtk-hnat_v3` | V1.3 | 旧版兼容 |
| hnat_data_v4 | `mtk-hnat_v4` | V2 | MT7981/MT7986 |
| **hnat_data_v5** | **`mtk-hnat_v5`** | **V3** | **MT7988（本设备）** |

**重要陷阱**：`compatible = "mediatek,mtk-hnat"` 匹配 hnat_data_v3（V1.3），而非 hnat_data_v5（V3）。MT7988 必须使用 `compatible = "mediatek,mtk-hnat_v5"` 才能获得 V3 特性（3 PPE、128B 表项、per_flow_accounting 等）。

### 0.4 关键配置宏

| 宏 | 值 | 说明 |
|----|-----|------|
| `DEF_ETRY_NUM` | 32768 | 默认 FOE 表项数 |
| `HASH_SEED_KEY` | 0x12345678 | HASH 种子 |
| `HNAT_EXCEPTION_TAG` | 0x99 | skb->mark 阻止加速标识 |
| `MAX_EXT_DEVS` | 63 | 最大外部设备数 |
| `MAX_IF_NUM` | 64 | 最大接口数 |
| `FOE_MAGIC_WED0/1/2` | 0x78/0x79/0x7A | WED 接口标识 |
| `SMA_FWD_CPU_BUILD_ENTRY` | 3 | 未命中转发 CPU 并建表项 |

---

## 1. PPE 硬件架构

### 1.1 全局架构概述

MT7988 (NETSYS_V3) 集成了 3 个 PPE (Packet Processing Engine) 实例。PPE 是 MediaTek 的硬件加速引擎，用于 bypass Linux 网络栈，直接在硬件中完成数据包的 NAT/路由/转发。

```
                   ┌──────────────────────────────────────────┐
                   │          MT7988 SoC (NETSYS_V3)          │
                   │                                          │
  ┌──────┐   GMAC1│  ┌─────────┐  ┌─────────┐  ┌─────────┐  │
  │ CPU  │◄──PDMA─┼──┤ PPE #0  │  │ PPE #1  │  │ PPE #2  │  │
  │(ARM) │        │  │ @0x2200 │  │ @0x2600 │  │ @0x2E00 │  │
  └──────┘        │  └────┬────┘  └────┬────┘  └────┬────┘  │
                  │       │            │            │        │
  ┌──────┐   GMAC2│  ┌────▼────────────▼────────────▼────┐   │
  │ WAN  │◄───────┼──┤         PSE (Port Switch)         │   │
  └──────┘        │  └────────────────┬──────────────────┘   │
                  │                  │                       │
  ┌──────┐   GMAC3│  ┌───────────────▼──────────────────┐   │
  │ LAN  │◄───────┼──┤      GDMA / QDMA / WDMA         │   │
  └──────┘        │  └──────────────────────────────────┘   │
                  └──────────────────────────────────────────┘
```

### 1.2 地址映射

| 组件 | 基址偏移 | 说明 |
|------|---------|------|
| `fe_base` | 0x0000 | Frame Engine 基址，包含全局寄存器 + 时间戳 (0x0010) |
| PDMA | 0x6800 | CPU 收发包 DMA |
| QDMA | 0x4400 | QoS-aware TX DMA (64 队列) |
| WDMA0 | 0x4800 | WiFi DMA Ch0 (对应 GMAC2) |
| WDMA1 | 0x4C00 | WiFi DMA Ch1 |
| **PPE0** | **0x2200** | GMAC1 的 PPE 实例 |
| **PPE1** | **0x2600** | GMAC2 (WAN) 的 PPE 实例 |
| **PPE2** | **0x2E00** | GMAC3 的 PPE 实例 |
| GDMA1 FWD | 0x500 | GMAC1 转发配置 |
| GDMA2 FWD | 0x1500 | GMAC2 转发配置 |
| GDMA3 FWD | 0x540 | GMAC3 转发配置 |

PPE 基址计算公式 (`hnat.h:30`):
```c
#define PPE_BASE(x) ((x == 2) ? 0x2E00 : 0x2200 + ((x) * 0x400))
// PPE0 = 0x2200, PPE1 = 0x2600, PPE2 = 0x2E00（间隔 0x400）
```

### 1.3 PPE 内部寄存器布局 (每个 PPE 实例)

#### 全局配置寄存器

| 偏移 | 名称 | 功能 |
|------|------|------|
| 0x00 | `PPE_GLO_CFG` | 全局使能: PPE_EN, TSID_EN, TTL0_DRP, MCAST_TB_EN, SP_CMP_EN, NEW_IPV4_ID_INC_EN |
| 0x04 | `PPE_FLOW_CFG` | 协议使能位: NAT/NAPT/DSL/6RD/3T/5T/MAP-E/MAP-T/IPv6-NAT/IPv6-NAPT |
| 0x08 | `PPE_IP_PROT_CHK` | IP 协议检查掩码 (默认 0xFFFFFFFF，全协议通过) |
| 0x0C-0x18 | `PPE_IP_PROT_0..3` | IP 协议号表 |

#### FOE 表配置寄存器

| 偏移 | 名称 | 功能 |
|------|------|------|
| 0x1C | `PPE_TB_CFG` | 表大小/条目尺寸/Hash模式/扫描模式/老化控制/SMA |
| 0x20 | `PPE_TB_BASE` | FOE 表物理地址 |
| 0x24 | `PPE_TB_USED` | 已用条目数 |

**TB_CFG 字段详解:**
- `TB_ETRY_NUM[2:0]`: 表大小 — TABLE_1K(0) 到 TABLE_32K(5)
- `TB_ENTRY_SIZE[3]`: 条目尺寸 — ENTRY_128B(0) / ENTRY_96B(0) / ENTRY_80B(1)
- `SMA[5:4]`: 查表未命中行为 — DROP(0)/DROP2(1)/ONLY_FWD_CPU(2)/FWD_CPU_BUILD_ENTRY(3)
- `NTU_AGE[7]`: 非 TCP/UDP 流老化使能
- `UNBD_AGE[8]`: 未绑定条目老化使能
- `TCP_AGE[9]`: TCP 流老化使能
- `UDP_AGE[10]`: UDP 流老化使能
- `FIN_AGE[11]`: TCP FIN 老化使能
- `HASH_MODE[15:14]`: 哈希算法 (默认 HASH_MODE_1)
- `SCAN_MODE[17:16]`: 扫描模式 (默认 2)
- `TICK_SEL[24]`: 时间戳源选择

#### 老化/绑定控制寄存器

| 偏移 | 名称 | 功能 |
|------|------|------|
| 0x28 | `PPE_BNDR` | 绑定速率 (BIND_RATE) + 周期绑定读取周期 |
| 0x2C | `PPE_BIND_LMT_0` | 1/4 限速 + 1/2 限速 |
| 0x30 | `PPE_BIND_LMT_1` | 全速限速 + NTU_KA |
| 0x34 | `PPE_KA` | keep-alive 间隔: KA_T + TCP_KA + UDP_KA |
| 0x38 | `PPE_UNB_AGE` | 未绑定老化: UNB_DLTA + UNB_MNP |
| 0x3C | `PPE_BND_AGE_0` | UDP 老化 Delta + NTU 老化 Delta |
| 0x40 | `PPE_BND_AGE_1` | TCP 老化 Delta + FIN 老化 Delta |
| 0x44 | `PPE_HASH_SEED` | 哈希种子 (默认 0x12345678) |

#### 默认转发端口寄存器

| 偏移 | 名称 | 功能 |
|------|------|------|
| 0x48 | `PPE_DFT_CPORT` | 默认 CPU 端口 (PDMA) |
| 0x4C | `PPE_DFT_CPORT1` | 默认 CPU 端口 1 (V2/V3: 0xcb777) |

#### 组播寄存器

| 偏移 | 名称 | 功能 |
|------|------|------|
| 0x84 | `PPE_MCAST_PPSE` | 组播端口映射: MC_P0_PPSE(PDMA) / MC_P1_PPSE(GMAC1) / MC_P2_PPSE(GMAC2) / MC_P3_PPSE(QDMA) |
| 0x88-0xFC | `PPE_MCAST_L/H_0..E` | 组播表条目 L/H 寄存器 (16对, 每对 8 字节偏移) |
| 0xC00-0xC04 | `PPE_MCAST_L/H_10` | FE 级别的第 17 个组播条目 (V2/V3 新增) |

#### MTU/VLAN 寄存器

| 偏移 | 名称 | 功能 |
|------|------|------|
| 0x108 | `PPE_MTU_DRP` | MTU 丢弃 |
| 0x10C-0x114 | `PPE_MTU_VLYR_0..2` | MTU VLAN 层 |

#### 缓存控制寄存器

| 偏移 | 名称 | 功能 |
|------|------|------|
| 0x120 | `PPE_CAH_CTRL` | 缓存控制: CAH_EN, CAH_X_MODE, CAH_CMD |
| 0x124 | `PPE_CAH_TAG_SRH` | 缓存 TAG/SRH: TAG_SRH + SRH_LNUM + SRH_HIT |
| 0x128 | `PPE_CAH_LINE_RW` | 缓存行读写: LINE_RW + OFFSET_RW |
| 0x12C-0x130 | `PPE_CAH_W/RDATA` | 缓存数据读写 |

**缓存协议 (hnat_write_cache_line, hnat.h:1306):**
- 写缓存行: tag(16bit) + state(16bit) + data[]
- SRH_HIT 标志表示缓存命中
- 最大缓存行数: MAX_PPE_CACHE_NUM = 128

#### MIB 统计寄存器

| 偏移 | 名称 | 功能 |
|------|------|------|
| 0x134 | `PPE_MIB_CFG` | MIB 使能 (MIB_EN, MIB_READ_CLEAR) |
| 0x138 | `PPE_MIB_TB_BASE` | MIB 表基址 |
| 0x13C | `PPE_MIB_SER_CR` | MIB 串行读取控制 |
| 0x140-0x14C | `PPE_MIB_SER_R0..3` | MIB 读取结果 (V3: R0+R1=bytes, R2+R3=packets) |
| 0x150-0x160 | `PPE_MIB_CAH_*` | MIB 缓存接口 |

#### Side Band FIFO

| 偏移 | 名称 | 功能 |
|------|------|------|
| 0x170 | `PPE_SB_FIFO_DBG` | SB FIFO 调试, SB_MED_FULL_DRP_EN |
| 0x174 | `PPE_SBW_CTRL` | SB 写控制 (V2/V3: 0x7f) |

### 1.4 GDMA 转发配置

```
GDMA1_FWD_CFG (0x500):  控制 GMAC1 的 Unicast/Broadcast/Multicast/Other 包的转发目标
GDMA2_FWD_CFG (0x1500): 控制 GMAC2 (WAN) 的转发
GDMA3_FWD_CFG (0x540):  控制 GMAC3 的转发
```

GDMA_FWD_CFG 格式 (每个域 4 位):
- `GDM_UFRC[15:12]`: Unicast 转发
- `GDM_BFRC[11:8]`:  Broadcast 转发
- `GDM_MFRC[7:4]`:   Multicast 转发
- `GDM_OFRC[3:0]`:   Other 转发

关键转发值 (PSE Port):
```
NR_PDMA_PORT     = 0  → CPU (PDMA)
NR_GMAC1_PORT    = 1  → 物理 GMAC1
NR_GMAC2_PORT    = 2  → 物理 GMAC2
NR_PPE0_PORT     = 3  → PPE0
NR_PPE1_PORT     = 4  → PPE1
NR_QDMA_PORT     = 5  → QDMA (QoS 队列 DMA)
NR_DISCARD       = 7  → 丢弃
NR_WDMA0_PORT    = 8  → WiFi DMA0
NR_WDMA1_PORT    = 9  → WiFi DMA1
NR_PPE2_PORT     = 0xC → PPE2
NR_WDMA2_PORT    = 13 → WiFi DMA2
NR_GMAC3_PORT    = 15 → 物理 GMAC3
```

`set_gmac_ppe_fwd()` (hnat.c:179) 设置 GMAC 端口将所有数据转发到对应 PPE:
- GMAC1 → PPE0 (BITS_GDM_ALL_FRC_P_PPE)
- GMAC2 → PPE1 (BITS_GDM_ALL_FRC_P_PPE1)
- GMAC3 → PPE2 (BITS_GDM_ALL_FRC_P_PPE2)

### 1.5 FOE 表组织

每个 PPE 有独立的 FOE 表:
- **条目数**: 32768 (默认), 可选 1K/2K/4K/8K/16K/32K
- **条目大小**: V3=128B, V2=96B, V1=80B
- **总表大小**: 32768 × 128B = 4MB per PPE

哈希冲突处理: 软件实现线性探测 (hnat_debugfs.c:2984 中，静态条目写入时冲突最多探测 4 次)

**边界条目保护** (hnat.c:126 `exclude_boundary_entry`):
- V1.1 特有: 每 128 条目块的 12, 25, 38, 51, 76, 89, 102, 115 位置标记为 static
- 这些条目不参与正常数据流加速

### 1.6 MIB 表

每个 PPE 有独立的 MIB 统计表:
- 每流条目对应一个 MIB 条目 (struct mib_entry, 16 字节)
- 包含: byt_cnt (40位) + pkt_cnt (36位)
- V3 读取方式: PPE_MIB_SER_R0..R3 (R0+R1=64bit bytes, R2+R3=64bit packets)
- V2 读取方式: R0+R1[15:0]=bytes, R1[31:16]+R2[23:0]=packets
- 读取后端到端开销: `read_mib()` 函数 (hnat_debugfs.c:963) 通过 `readx_poll_timeout_atomic` 轮询 BIT_MIB_BUSY

### 1.7 PPE 初始化流程 (hnat_hw_init)

```
hnat_hw_init(ppe_id):
  1. 配置 TB_CFG: 表大小/条目尺寸/HASH_MODE_1
  2. 写入 HASH_SEED_KEY (0x12345678)
  3. 设置 SMA = SMA_FWD_CPU_BUILD_ENTRY (查表未命中时转发到 CPU 并建立条目)
  4. IP_PROT_CHK = 0xFFFFFFFF (不限制协议)
  5. 启用缓存 (hnat_cache_ebl)
  6. 启用 FOE: NAT/NAPT/DSL/6RD/3T/5T + (V2+) MAPE/MAPT + (V3) IPv6_NAT/IPv6_NAPT/CS0_RM_ALL_IP6_IP
  7. 配置老化: UNB_AGE/TCP_AGE/UDP_AGE/FIN_AGE/NTU_AGE
  8. 配置 keep-alive: TCP_KA/UDP_KA/NTU_KA
  9. 配置限速: 绑定阈值 30 pps (BIND_RATE=0x1E)
  10. 启用 PPE: PPE_EN=1, SP_CMP_EN=1 (V2+), TSID_EN+NEW_IPV4_ID_INC_EN (V3)
  11. 配置默认转发: DFT_CPORT=0(PDMA), DFT_CPORT1=0xcb777, SBW_CTRL=0x7f
  12. 配置组播: MCAST_TB_EN=1
  13. (V3) SB_MED_FULL_DRP_EN=1
  14. 启用 MIB 统计 (per_flow_accounting=true 时)
```

### 1.8 哈希算法 (hnat_get_ppe_hash)

```c
// 3-input XOR hash (hnat_debugfs.c:2706)
hv1 = sport<<16 | dport
hv2 = dip
hv3 = sip

hash = (hv1 & hv2) | ((~hv1) & hv3)
hash = (hash >> 24) | ((hash & 0xffffff) << 8)
hash ^= hv1 ^ hv2 ^ hv3
hash ^= hash >> 16
hash <<= 2
hash &= (foe_etry_num - 1)
```

IPv6 变体使用 sip/dip 子段 XOR 组合。

### 1.9 PPE 入口选择机制

PPE 引擎的选择采用"入口 GMAC（Gigabit Media Access Controller，千兆以太网控制器）到固定 PPE"的硬绑定机制，软件（驱动侧宏）和硬件（GDMA 转发配置寄存器，GDMA 即 Gigabit DMA）两处保持一致。

**软件侧裁决**（`nf_hnat_mtk.h`）：

```c
#define skb_hnat_ppe2(skb)  ((skb_hnat_sport(skb) == NR_GMAC3_PORT) && (CFG_PPE_NUM >= 3))
#define skb_hnat_ppe1(skb)  ((skb_hnat_sport(skb) == NR_GMAC2_PORT) && (CFG_PPE_NUM >= 2))
#define skb_hnat_ppe(skb)   (skb_hnat_ppe2(skb) ? 2 : (skb_hnat_ppe1(skb) ? 1 : 0))
```

- `skb_hnat_sport(skb)` 取值为硬件 RX 描述符中 PSE（Packet Switch Engine，包交换引擎）上报的入口端口号
- sport 等于 `NR_GMAC3_PORT`（值为 15）且 PPE 数量不小于 3 时，选 PPE2
- sport 等于 `NR_GMAC2_PORT`（值为 2）且 PPE 数量不小于 2 时，选 PPE1
- 其余情况走默认分支，选 PPE0
- 该宏作为 FOE 表第一维下标，在所有绑定/读取路径中统一使用

**硬件侧配置**（`hnat.c` 中 `set_gmac_ppe_fwd()` 函数）：

| 驱动端口常量 | GDMA 寄存器 | 转发目标位 | 最终进入 |
|-------------|-----------|-----------|---------|
| NR_GMAC1_PORT (1) | GDMA1_FWD_CFG | BITS_GDM_ALL_FRC_P_PPE（NR_PPE0_PORT=3） | PPE0 |
| NR_GMAC2_PORT (2) | GDMA2_FWD_CFG | BITS_GDM_ALL_FRC_P_PPE1（NR_PPE1_PORT=4） | PPE1 |
| NR_GMAC3_PORT (15) | GDMA3_FWD_CFG | BITS_GDM_ALL_FRC_P_PPE2（NR_PPE2_PORT=0xC） | PPE2 |

软件宏和硬件 GDM 转发配置完全一致：GDMA(n) 对应当前 PPE(n-1)。

**TL-7DR7230 v2 上的实际映射**：

| DT 节点 | 驱动 ID | GDM | PPE | 本设备实际连接 |
|---------|---------|-----|-----|--------------|
| gmac0 (mac@0) | MTK_GMAC1_ID=0 | GDMA1 | PPE0 | 内置交换机 CPU 口，下挂 LAN1-LAN4 |
| gmac1 (mac@1) | MTK_GMAC2_ID=1 | GDMA2 | PPE1 | 内置 2.5G PHY，网络接口名 wan |
| gmac2 (mac@2) | MTK_GMAC3_ID=2 | GDMA3 | PPE2 | 设备树中 disabled，未使用 |

**WiFi/WED 流量走哪个 PPE**：WED（Wireless Ethernet Dispatch，无线以太网调度器）的源端口（sport）被软件改写成 WDMA（WiFi DMA）端口号（NR_WDMA0/1/2_PORT = 8/9/13）。这些值不等于 2 也不等于 15，走 `skb_hnat_ppe()` 兜底逻辑，因此所有 WiFi 卸载流量绑定到 PPE0。这意味着 PPE0 同时承载有线 LAN/WAN 和全部 WiFi 卸载流量的 FOE 表项。

### 1.10 PPE2 空转分析

在 LuCI（OpenWrt 网页管理界面）turboacc 状态面板中，PPE2 的绑定数恒为 `0/32768`，从不被使用。

**原因**：PPE2 专用于第三个 GMAC（DT gmac2/mac@2，对应 SFP/10G USXGMII 路径，USXGMII 即 Universal Serial 10 Gigabit Media Independent Interface）。TL-7DR7230 v2 的 gmac2 在设备树中是 `disabled` 状态，物理口未引出。没有任何报文从 GDMA3 进入，因此 PPE2 永远拿不到流量。

**PPE2 本身功能正常**：驱动按 `mtketh-ppe-num=<3>` 完整初始化了 PPE2（基址 +0x2E00、PPE_EN=1、32768 项 FOE 表均已就位）。PPE2 状态为"空转"而非故障。这是本设备仅使用 2 个 GMAC 的必然结果。

**重要安全提示**：软件宏 `skb_hnat_ppe()` 与硬件 `set_gmac_ppe_fwd()` 必须严格同步。若要通过 hash 分流等方式把 PPE2 利用起来，必须同时修改 GDMA 的硬件转发配置寄存器。仅改软件宏而不改硬件寄存器会导致 FOE 表项错乱、加速失效，甚至总线挂死。

---

## 2. FOE 条目格式完整

### 2.1 通用结构 (`struct foe_entry`)

`struct foe_entry` (hnat.h:849) 是一个大型联合体 (union)，包含 8 种协议格式:

```c
struct foe_entry {
    union {
        struct hnat_unbind_info_blk udib1;    // 未绑定状态
        struct hnat_bind_info_blk bfib1;      // 已绑定状态
        struct hnat_ipv4_hnapt ipv4_hnapt;    // IPv4 NAPT/NAT
        struct hnat_ipv4_dslite ipv4_dslite;  // IPv4 DS-Lite
        struct hnat_ipv4_mape ipv4_mape;      // IPv4 MAP-E/MAP-T
        struct hnat_ipv6_3t_route ipv6_3t_route;  // IPv6 3-tuple 路由
        struct hnat_ipv6_5t_route ipv6_5t_route;  // IPv6 5-tuple 路由
        struct hnat_ipv6_6rd ipv6_6rd;        // IPv6 6RD
        struct hnat_ipv6_hnapt ipv6_hnapt;    // IPv6 NAPT/NAT (V3)
    };
};
```

条目前 4 字节始终是 `info_blk1`，包含状态机信息。

### 2.2 Info Block 1 — `hnat_bind_info_blk` (V2/V3 版本)

```c
struct hnat_bind_info_blk {       // 绑定状态, 32 bits
    u32 time_stamp : 8;           // FOE 时间戳
    u32 sp          : 4;          // 源 PSE 端口 (哪个 GMAC 来的)
    u32 mc          : 1;          // 组播标志
    u32 ka          : 1;          // keep-alive 标志
    u32 vlan_layer  : 3;          // VLAN 层数 (0-2)
    u32 psn         : 1;          // egress 有 PPPoE session
    u32 vpm         : 1;          // VLAN 替换模式 (0=ethertype remark, 1=0x8100)
    u32 ps          : 1;          // 包采样
    u32 cah         : 1;          // 可缓存标志 (固定为 1)
    u32 rmt         : 1;          // 移除隧道 IP 头 (6rd/dslite only)
    u32 ttl         : 1;          // TTL 减 1 标志
    u32 pkt_type    : 5;          // 包类型 (见 FoeIpAct enum)
    u32 state       : 2;          // 条目状态: INVALID(0)/UNBIND(1)/BIND(2)/FIN(3)
    u32 udp         : 1;          // UDP 标志 (0=TCP, 1=UDP)
    u32 sta         : 1;          // 静态条目标志
} __packed;
```

**V1 版本差异：**
- `time_stamp`: V1=15bit, V2/V3=8bit
- `sp`: V1 不存在, V2/V3 新增 (用于 PPE 分发)
- `mc`: V1 不存在
- `ps/mc/cah/rmt/ttl`: V1 和 V2/V3 相同

### 2.3 Info Block 1 — `hnat_unbind_info_blk` (V2/V3 版本)

```c
struct hnat_unbind_info_blk {     // 未绑定状态, 32 bits
    u32 time_stamp : 8;           // FOE 时间戳
    u32 sp          : 4;          // 源 PSE 端口
    u32 pcnt        : 8;          // 包计数 (触发绑定阈值用)
    u32 ilgf        : 1;          // 非法包标志
    u32 mc          : 1;          // 组播
    u32 preb        : 1;          // 预绑定标志
    u32 pkt_type    : 5;          // 包类型
    u32 state       : 2;          // 条目状态
    u32 udp         : 1;          // UDP
    u32 sta         : 1;          // 静态条目
} __packed;
```

**V1 版本差异：** pcnt 为 16bit (无 ilgf/mc/preb/sp 字段)

### 2.4 Info Block 2 — `hnat_info_blk2` (V2/V3 版本)

```c
struct hnat_info_blk2 {           // 32 bits
    u32 qid      : 7;             // QoS 端口中的 Queue ID (V2/V3 扩展到 7bit)
    u32 port_mg  : 1;             // V2/V3: port meter group 简化为 1bit
    u32 fqos     : 1;             // 强制到 PSE QoS 端口
    u32 dp       : 4;             // 强制到 PSE port x (目标端口)
    u32 mcast    : 1;             // 组播此包到 CPU
    u32 pcpl     : 1;             // OSBN
    u32 mibf     : 1;             // 1=开启 MIB 计数
    u32 alen     : 1;             // 0=post 1=pre 包长度
    u32 rxid     : 2;             // WiFi Ring ID
    u32 winfoi   : 1;             // 1=开启 WiFi hwnat
    u32 port_ag  : 4;             // port account group (V2/V3: 4bit)
    u32 dscp     : 8;             // DSCP 值
} __packed;
```

**V1 版本差异：**
- `qid`: 4bit
- `dp`: 3bit
- `port_mg`: 6bit (accounting)
- `port_ag`: 6bit (accounting)
- 无 `rxid`/`winfoi` 字段

### 2.5 WHNAT Info Block 2 — `hnat_info_blk2_whnat`

用于 WiFi HNAT (MT7622):
```c
struct hnat_info_blk2_whnat {
    u32 qid      : 4;    // QID[3:0]
    u32 fqos     : 1;
    u32 dp       : 3;
    u32 mcast    : 1;
    u32 pcpl     : 1;
    u32 mibf     : 1;
    u32 alen     : 1;
    u32 qid2     : 2;    // QID[5:4]
    u32 resv     : 2;
    u32 wdmaid   : 1;    // 0=PCIE0, 1=PCIE1
    u32 winfoi   : 1;
    u32 port_ag  : 6;
    u32 dscp     : 8;
};
```

### 2.6 WiFi 信息块 V3 版本（`hnat_winfo` 无线客户端标识 + `hnat_winfo_pao` 包聚合卸载参数）

**V3 版本 (MT7988):**
```c
struct hnat_winfo {               // 16 bits
    u32 wcid : 16;                // WiFi wtable Index
    u32 bssid : 8;                // WiFi BSS Index
    u32 resv : 8;
};

struct hnat_winfo_pao {           // 32 bits
    u32 usr_info : 16;            // 用户信息
    u32 tid : 4;                  // TID
    u32 is_fixedrate : 1;
    u32 is_prior : 1;
    u32 is_sp : 1;
    u32 hf : 1;
    u32 amsdu : 1;
    u32 resv : 7;
};
```

**V2 版本 (MT7981/MT7986):**
```c
struct hnat_winfo {
    u32 bssid : 6;                // WiFi BSS Index
    u32 wcid : 10;                // WiFi wtable Index
};
```

**V1 版本:**
```c
struct hnat_winfo {
    u32 bssid : 6;
    u32 wcid : 8;
    u32 rxid : 2;                 // WiFi Ring ID
};
```

### 2.7 协议格式逐条

#### 2.7.1 `struct hnat_ipv4_hnapt` (IPV4_HNAPT/IPV4_HNAT, 128 Bytes on V3)

```
Offset  Size  Field        说明
0x00    4     info_blk1    bind/unbind info block 1
0x04    4     sip          ING 源 IPv4 (网络字节序倒置)
0x08    4     dip          ING 目的 IPv4
0x0C    2     dport        ING 目的端口
0x0E    2     sport        ING 源端口
0x10    4     info_blk2    转发信息 block 2
0x14    4     new_sip      EG 新源 IPv4
0x18    4     new_dip      EG 新目的 IPv4
0x1C    2     new_dport    EG 新目的端口
0x1E    2     new_sport    EG 新源端口
0x20    2     m_timestamp  组播时间戳 (仅 V1.3)
0x22    2     resv1
0x24    4     resv2/resv3  V3: eg_keep_ecn/eg_keep_dscp
0x28    1     act_dp       UDF: [6:0]=pingpong ifidx, [7]=pre_filled
0x29    2     vlan1        VLAN ID 1
0x2B    2     etype        EtherType / DSA tag
0x2D    4     dmac_hi      DMAC 高 32 位 (swab32)
0x31    2     vlan2/winfo  VLAN ID 2
0x33    2     dmac_lo      DMAC 低 16 位 (swab16)
0x35    4     smac_hi      SMAC 高 32 位 (swab32)
0x39    2     pppoe_id     PPPoE Session ID
0x3B    2     smac_lo      SMAC 低 16 位 (swab16)
--- V3 附加字段 (共 +16 Bytes) ---
0x3D    2     minfo        组播信息
0x3F    2     resv4
0x41    2     winfo        WiFi wcid/bssid
0x43    4     winfo_pao    WiFi PAO（包聚合卸载）信息
0x47    4     cdrt_id(8) + tops_entry(6) + resv5(2) + tport_id(4) + resv6(12)
```

**V3 关键新字段:**
- `eg_keep_ecn`: 保持 ECN 位 (固定 1)
- `eg_keep_dscp` / `eg_keep_cls`: 保持 DSCP/Class 位
- `cdrt_id` / `tops_entry` / `tport_id`: QoS Token/Port 标识

#### 2.7.2 `struct hnat_ipv4_dslite` (IPV4_DSLITE)

```
与 ipv4_hnapt 共用前半部分，差异:
0x10    16    tunnel_sipv6_0..3  隧道源 IPv6 (大端)
0x20    16    tunnel_dipv6_0..3  隧道目的 IPv6
0x30    3     flow_lbl          IPv6 flow label
0x33    1     priority          IPv6 priority
0x34    4     hop_limit(8) + resv2(16) + act_dp(8)
0x38    4     info_blk2
...
V3 尾部同 ipv4_hnapt
```

#### 2.7.3 `struct hnat_ipv4_mape` (IPV4_MAP_E/IPV4_MAP_T)

```
共用 ipv4_dslite 的隧道字段，新增:
- new_sip/new_dip/new_sport/new_dport (MAP-E 翻译后的 IPv4)
- V3: eg_keep_ecn/eg_keep_dscp
```

#### 2.7.4 `struct hnat_ipv6_3t_route` (IPV6_3T_ROUTE)

```
0x00    4     info_blk1
0x04    16    ipv6_sip0..3      ING 源 IPv6 (4 × u32)
0x14    16    ipv6_dip0..3      ING 目的 IPv6 (4 × u32)
0x24    4     prot(8) + hph(24) 协议号 + hash placeholder
0x28    4     resv1
0x2C    4     resv2
0x30    4     resv3
0x34    4     resv4 + act_dp
0x38    4     info_blk2
...
```

#### 2.7.5 `struct hnat_ipv6_5t_route` (IPV6_5T_ROUTE)

```
与 3t_route 共用 ipv6_sip/dip，新增:
- dport/sport: 端口对
```

#### 2.7.6 `struct hnat_ipv6_6rd` (IPV6_6RD)

```
与 5t_route 共用 sip/dip/port，新增:
0x28    4     tunnel_sipv4      隧道 IPv4 源
0x2C    4     tunnel_dipv4      隧道 IPv4 目的
0x30    2     hdr_chksum        IPv4 头校验和基值
0x32    1     dscp              IPv4 DSCP
0x33    1     ttl               IPv4 TTL
0x34    4     flag(3) + per_flow_6rd_id(1) + resv(7) + act_dp(8)
```

#### 2.7.7 `struct hnat_ipv6_hnapt` (IPV6_HNAPT/IPV6_HNAT, V3 only)

```
与 ipv6_5t_route 共用 sip/dip/port，新增:
0x3D    2     minfo
0x3F    2     resv6
0x41    16    new_ipv6_ip0..3   EG 新 IPv6 (SNAT 或 DNAT)
0x51    2     new_dport
0x53    2     new_sport
0x55    2     winfo
0x57    4     winfo_pao
0x5B    4     cdrt_id(8) + tops_entry(6) + resv(2) + tport_id(4) + resv(12)
0x5F    4     resv9
0x63    4     resv10
0x67    4     resv11
总计: 0x6B = 107 字节 (但条目对齐到 128 字节)
```

### 2.8 协议类型枚举

```c
enum FoeIpAct {
    IPV4_HNAPT     = 0,   // IPv4 NAT + PAT (最常用)
    IPV4_HNAT      = 1,   // IPv4 NAT only (不改端口)
    IPV4_DSLITE    = 3,   // DS-Lite 隧道 (IPv4-in-IPv6)
    IPV6_3T_ROUTE  = 4,   // IPv6 3-tuple 路由 (SIP/DIP/Proto)
    IPV6_5T_ROUTE  = 5,   // IPv6 5-tuple 路由 (SIP/DIP/SPORT/DPORT/Proto)
    IPV6_6RD       = 7,   // 6RD 隧道
    IPV4_MAP_T     = 8,   // MAP-T (无状态翻译)
    IPV4_MAP_E     = 9,   // MAP-E (封装)
    IPV6_HNAPT     = 10,  // IPv6 NAT + PAT (V3)
    IPV6_HNAT      = 11,  // IPv6 NAT only (V3)
};
```

### 2.9 NETSYS_V2 vs V3 主要差异总结

| 特性 | V2 (MT7981/7986) | V3 (MT7988) |
|------|-------------------|-------------|
| PPE 数量 | 2 (MAX_PPE_NUM=2) | 3 (MAX_PPE_NUM=3) |
| FOE 条目尺寸 | 96B (ENTRY_96B) | 128B (ENTRY_128B) |
| hnat_winfo | 16bit (bssid:6 + wcid:10) | 16bit (wcid:16 + bssid:8 + resv:8) |
| hnat_winfo_pao | 不存在 | 32bit (usr_info/tid/flags) |
| IPv6 NAPT/NAT | 不支持 | 支持 (IPV6_HNAPT/IPV6_HNAT) |
| eg_keep_ecn/dscp | 部分支持 | 全协议支持 |
| cdrt_id/tops_entry/tport_id | 不存在 | 存在 (QoS 硬件 offload) |
| SB_MED_FULL_DRP_EN | 不支持 | 支持 |
| NEW_IPV4_ID_INC_EN | 不支持 | 支持 |
| TSID_EN | 不支持 | 支持 |
| CS0_RM_ALL_IP6_IP_EN | 不支持 | 支持 |
| info_blk2.port_mg | 1bit | 1bit |
| info_blk2.port_ag | 4bit | 4bit |
| info_blk2.qid | 7bit | 7bit |
| info_blk2.dp | 4bit | 4bit |
| info_blk2.rxid | 2bit | 2bit |
| info_blk2.winfoi | 1bit | 1bit |
| mib 读取方式 | R0+R1[15:0]=bytes | R0+R1(32bit)=bytes (64bit) |
| QDMA scheduler | 4 | 4 |
| hnat_desc 格式 | 含 rxid/wcid (10bit)/bssid (6bit) | 含 usr_info/tid/flags/amsdu |

### 2.10 skb headroom 结构体 hnat_desc 版本差异

HNAT 在 skb（socket buffer，内核网络数据包缓冲区）的 headroom 区域（数据包头前的预留空间）存储 `struct hnat_desc`，用于在 WiFi 驱动、WARP 和 HNAT 之间传递流表元数据。该结构体在 `nf_hnat_mtk.h` 中通过条件编译分为三个版本：

**V3 版本**（`CONFIG_MEDIATEK_NETSYS_V3`，本设备 MT7988 使用）：

```c
struct hnat_desc {
    u32 entry : 15;            // FOE 表项索引 (0-32767)
    u32 filled : 3;            // 信息填充程度
    u32 crsn : 5;              // CPU 原因码（CPU reason，解释为何包被送到 CPU）
    u32 resv1 : 3;
    u32 sport : 4;             // 源 PSE 端口
    u32 resv2 : 1;
    u32 alg : 1;               // 0=硬件加速路径, 1=软件路径
    u32 iface : 8;             // 来源接口标识（FOE_MAGIC_* 系列常量）
    u32 wdmaid : 2;            // WDMA ID
    u32 rxid : 2;              // WiFi Ring ID
    u32 wcid : 16;             // WiFi 客户端 ID（16 位，V3 扩展）
    u32 bssid : 8;             // BSS 索引（8 位，V3 扩展）
    u32 usr_info : 16;         // 用户信息（PAO 使用）
    u32 tid : 4;               // 流量 ID（TID，Traffic Identifier）
    u32 is_fixedrate : 1;      // 固定速率标志
    u32 is_prior : 1;          // 高优先级标志
    u32 is_sp : 1;             // 空间复用标志
    u32 hf : 1;                // 高频率标志
    u32 amsdu : 1;             // AMSDU 聚合标志
    u32 resv3 : 19;
    u32 magic_tag_protect : 16; // 魔数保护（必须等于 HNAT_MAGIC_TAG = 0x6789）
} __packed;
```

**V2 版本**（`CONFIG_MEDIATEK_NETSYS_RX_V2`，MT7981/MT7986）：

```c
struct hnat_desc {
    u32 wcid : 10;             // WiFi 客户端 ID（10 位）
    u32 bssid : 6;             // BSS 索引（6 位）
    u32 resv5 : 20;
    // 不含 usr_info/tid/is_fixedrate/is_prior/is_sp/hf/amsdu 等 PAO 字段
};
```

**V1 版本**（无上述宏，MT7621/MT7622/MT7629）：

```c
struct hnat_desc {
    u32 wcid : 10;
    u32 bssid : 6;
    // 不含 PAO 字段，其余字段布局也与 V2/V3 不同
};
```

**关键差异总结**：

| 字段 | V1 | V2 | V3（本设备） |
|------|-----|-----|------------|
| wcid 宽度 | 10 位 | 10 位 | 16 位 |
| bssid 宽度 | 6 位 | 6 位 | 8 位 |
| PAO 字段（usr_info/tid/flags） | 无 | 无 | 完整支持 |
| magic_tag_protect | 有 | 有 | 有 |

V3 将 wcid 从 10 位扩展到 16 位（最大支持 65535 个 WiFi 客户端），bssid 从 6 位扩展到 8 位（最大 256 个 BSS），并新增了完整 PAO（Packet Aggregation Offload，包聚合卸载）字段用于硬件 AMSDU 聚合和 QoS 控制。

**数据流的完整性**：WARP 驱动通过 `FOE_WC_ID(skb) = info->wcid` 等宏写入 skb headroom，HNAT 通过 `skb_hnat_wc_id(skb)` 等宏读取。V3 全链路使用 16 位 wcid，不存在截断或兼容性问题。

---

## 3. 数据路径

### 3.1 总体流程

```
                        ┌───────────────────────────────────────────┐
                        │              Linux 网络栈                   │
                        │                                           │
  ┌─────────┐  pre_routing │  forward  │  post_routing  │  ┌─────────┐
  │  WAN    │──────────────┼───────────┼────────────────┼──│  LAN    │
  │ (GMAC2) │              │           │                │  │ (GMAC1) │
  └────┬────┘              └─────┬─────┘                │  └────┬────┘
       │                         │                      │       │
       │                    ┌────▼──────────────────────▼──┐    │
       │                    │         HNAT HOOKS           │    │
       │                    │  (netfilter + ndo hooks)     │    │
       │                    └─────────────┬────────────────┘    │
       │                                  │                      │
       │                    ┌─────────────▼────────────────┐    │
  ┌────▼────────────────────▼──┐  ┌─────────────────────┐  │    │
  │         PPE1 (WAN)         │  │    PPE0/PPE2 (LAN)  │  │    │
  │  FOE Table × 32768 × 128B  │  │  FOE Table × 32768  │  │    │
  └─────────────┬──────────────┘  └──────────┬──────────┘  │    │
                │                            │             │    │
        ┌───────▼────────────────────────────▼───────┐     │    │
        │              PSE (Port Switch Engine)       │     │    │
        └───────────────────────┬────────────────────┘     │    │
                                │                          │    │
                    ┌───────────▼──────────────────────┐   │    │
                    │  GDMA / QDMA / WDMA (DMA Engine) │   │    │
                    └──────────────────────────────────┘   │    │
```

### 3.2 端口到 PPE 的映射

每个 GMAC 端口被配置为将所有流量转发到其对应的 PPE:

| GMAC | PSE Port | PPE | 场景 |
|------|----------|-----|------|
| GMAC1 | NR_GMAC1_PORT (1) | PPE0 | LAN 口 (通常是 eth0/br-lan 的主控 MAC) |
| GMAC2 | NR_GMAC2_PORT (2) | PPE1 | WAN 口 |
| GMAC3 | NR_GMAC3_PORT (15) | PPE2 | LAN2 口 (eth2, 2.5G port) |

### 3.3 WAN→LAN (下行) 数据路径

```
1. 包从 WAN (GMAC2) 进入
2. GMAC2_FWD_CFG 转发所有流量到 PSE Port 4 (PPE1)
3. PPE1 查找 FOE 表:
   ┌─ HIT + BIND:  硬件执行 NAT + 转发到 iblk2.dp 指向的端口
   │               (如 LAN=GMAC1 → PSE Port 1，经 GDMA1 发出)
   ├─ HIT + UNBIND: pcnt++，若超过绑定阈值则标记 HIT_UNBIND_RATE_REACH
   │               转发到 CPU (PDMA)
   ├─ MISS:        创建 UNBIND 条目，转发到 CPU (PDMA)
   └─ HIT + FORCE_CPU: 转发到 CPU
4. CPU 收到包后进入 netfilter PRE_ROUTING hook
5. mtk_hnat_ipv4_nf_pre_routing / mtk_hnat_ipv6_nf_pre_routing 处理:
   ┌─ 外部设备包 (ext→ge): do_hnat_ext_to_ge → 加上 VLAN tag → 送到 g_ppdev
   ├─ 已绑定包 (ge→ext): do_hnat_ge_to_ext → 查 act_dp UDF → 送到外部设备
   └─ 其他: 走正常 netfilter 路径
6. POST_ROUTING: mtk_hnat_nf_post_routing 检查 HIT_UNBIND_RATE_REACH，
   如果阈值达到，调用 skb_to_hnat_info 建立 BIND 条目
```

### 3.4 LAN→WAN (上行) 数据路径

```
1. 包从 LAN (GMAC1) 进入
2. GMAC1_FWD_CFG 转发到 PSE Port 3 (PPE0)
3. PPE0 查表 (同上行逻辑)
4. CPU 收到后:
   - 如果 g_ppdev 存在: skb 从 br-lan→g_ppdev 管道传输
   - PRE_ROUTING: 根据 iif (FOE_MAGIC_GE_LAN) 设置路由方向
   - POST_ROUTING: 建立 BIND 条目时 iblk2.dp = GMAC2_PORT (NR_GMAC2_PORT=2)
```

### 3.5 WiFi→有线 数据路径

WiFi 包通过 WDMA 进入系统:

```
1. WiFi firmware 通过 WDMA (0/1/2) 发送包到主机
2. mtk_sw_nat_hook_rx (hnat_nf_hook.c:2575) 被调用:
   - 设置 skb_hnat_magic_tag = HNAT_MAGIC_TAG
   - 设置 skb_hnat_sport = NR_WDMA0/1/2_PORT (8/9/13)
   - 根据 FOE_MAGIC_WED0/1/2 设置 iif
3. 后续流程: PRE_ROUTING → POST_ROUTING
4. POST_ROUTING 建立 BIND 条目时:
   - mtk_sw_nat_hook_tx (hnat_nf_hook.c:2244) 填充 WiFi 信息:
     - winfo.bssid / winfo.wcid (WiFi 客户端标识)
     - winfo_pao: tid, is_fixedrate, is_prior, is_sp, hf, amsdu
     - rxid: WiFi Ring ID
     - winfoi = 1
     - iblk2.dp = gmac_no (WDMA port)
```

### 3.6 有线→WiFi 数据路径

```
1. 包从有线接口进入
2. PRE_ROUTING: br-lan local_in hook (mtk_hnat_br_nf_local_in)
   - 检查 WHNAT 模式
   - 外部设备包: 使用 do_hnat_ext_to_ge2 通过 VLAN ID 回环
3. POST_ROUTING: 建立 BIND 条目:
   - iblk2.dp = NR_PDMA_PORT (去 CPU)
   - act_dp 低 7 位 = 目标 WiFi 接口的 ifindex (pingpong 机制)
   - 如果目标设备在 ext_if 表中: 走 ext→ge pingpong 路径
```

### 3.7 pingpong (乒乓) 机制

当目标设备是 ext_if 中的外部设备（如 WiFi 接口）时:

```
方向1: GE → EXT (有线 → WiFi)
  1. PPE 匹配 BIND 条目，ibk2.dp = NR_PDMA_PORT (CPU)
  2. CPU 收到包, PRE_ROUTING: do_ge2ext_fast 触发
  3. do_hnat_ge_to_ext: 从 act_dp.UDF_PINGPONG_IFIDX 取目标 ifindex
  4. 查找对应 net_device，直接 dev_queue_xmit 发送

方向2: EXT → GE (WiFi → 有线)  
  1. 外部设备包进入 PRE_ROUTING (mtk_hnat_ipv4_nf_pre_routing)
  2. do_ext2ge_fast_try 触发: IS_EXT(dev) && !is_from_extge(skb)
  3. do_hnat_ext_to_ge: 包封装 VLAN tag (ifindex)，通过 g_ppdev 发送
  4. 交换机收到 → 再次进入 HNAT 处理
```

### 3.8 skb 标记 (hnat_desc) 生命周期

每个进入 HNAT 的 skb 在 headroom 中有 `struct hnat_desc` (FOE_INFO_LEN=16 字节):

```c
// V3 版本
struct hnat_desc {
    u32 entry : 15;         // FOE 条目索引 (0-32767)
    u32 filled : 3;         // 信息填充程度 (7=HNAT_INFO_FILLED)
    u32 crsn : 5;           // CPU reason (包被送到 CPU 的原因码)
    u32 resv1 : 3;
    u32 sport : 4;          // 源 PSE 端口
    u32 alg : 1;            // 0=硬件加速, 1=软件路径
    u32 iface : 8;          // 来源接口 magic (FOE_MAGIC_*)
    u32 wdmaid : 2;         // WDMA ID
    u32 rxid : 2;           // WiFi Ring ID
    u32 wcid : 16;          // WiFi wtable Index
    u32 bssid : 8;          // WiFi BSS Index
    u32 usr_info : 16;      // 用户信息
    u32 tid : 4;            // TID
    u32 is_fixedrate : 1;
    u32 is_prior : 1;
    u32 is_sp : 1;
    u32 hf : 1;
    u32 amsdu : 1;
    u32 resv3 : 19;
    u32 magic_tag_protect : 16; // 必须 = HNAT_MAGIC_TAG (0x6789)
};
```

### 3.9 FROM_WED 标记与 WED 接口识别

> 来源：深读-HNAT-WHNAT模式.md 第 2.2 节

WED（Wireless Ethernet Dispatch，无线以太网调度器）在 RX 路径中通过 `wifi_rx_tuple_add()`（warp_mtk.c:106-130）向 skb headroom 写入标识，使得 HNAT 能识别该包来自哪个 WED 实例：

```c
// hnat.h line 1129-1131
#define FROM_WED(skb) ((skb_hnat_iface(skb) == FOE_MAGIC_WED0) ||  \
                        (skb_hnat_iface(skb) == FOE_MAGIC_WED1) ||  \
                        (skb_hnat_iface(skb) == FOE_MAGIC_WED2))

// FOE_MAGIC_WED0 = 0x78, FOE_MAGIC_WED1 = 0x79, FOE_MAGIC_WED2 = 0x7A
```

`skb_hnat_iface(skb)` 读取的正是 hnat_desc 中的 `iface` 字段（bit 位置可变，取决于 V1/V2/V3 版本布局）。

WED RX 路径写入的字段：
- `FOE_MAGIC_TAG(skb)` = FOE_MAGIC_WED0/WED1/WED2（对应 WDMA idx 0/1/2）
- `FOE_ENTRY_NUM(skb)` = PPE entry index
- `FOE_AI(skb)` = CPU reason（csrn 码）

在 `mtk_sw_nat_hook_rx()`（hnat_nf_hook.c:2575-2593）中，`FROM_WED(skb)` 为真时将 `skb_hnat_sport(skb)` 设置为对应 WDMA 端口号（NR_WDMA0_PORT=8, NR_WDMA1_PORT=9, NR_WDMA2_PORT=13），这个 sport 值随后被 `skb_hnat_ppe()` 用于确定目标 PPE 实例。

---

## 4. Netfilter 集成

### 4.1 Hook 注册清单

`hnat_nf_hook.c:3374` 中注册了 **11 个** netfilter hooks:

| # | Hook 函数 | 协议族 | Hook 点 | 优先级 | 功能 |
|---|-----------|--------|---------|--------|------|
| 1 | `mtk_hnat_nf_conntrack` | IPv4 | PRE_ROUTING | `NF_IP_PRI_MANGLE-1` | Keepalive 更新 nf_conntrack 统计 |
| 2 | `mtk_hnat_nf_conntrack` | IPv6 | PRE_ROUTING | `NF_IP_PRI_MANGLE-1` | 同上 |
| 3 | `mtk_hnat_ipv4_nf_pre_routing` | IPv4 | PRE_ROUTING | `NF_IP_PRI_FIRST+1` | IPv4 包入口，设置 iif/alg，处理 ext↔ge |
| 4 | `mtk_hnat_ipv6_nf_pre_routing` | IPv6 | PRE_ROUTING | `NF_IP_PRI_FIRST+1` | IPv6 包入口，同上 |
| 5 | `mtk_hnat_ipv6_nf_post_routing` | IPv6 | POST_ROUTING | `NF_IP_PRI_LAST` | IPv6 出口，调用 mtk_hnat_nf_post_routing 建立绑定 |
| 6 | `mtk_hnat_ipv6_nf_local_out` | IPv6 | LOCAL_OUT | `NF_IP_PRI_LAST` | IPv6 本地发出，DS-Lite/Map-E 预处理 |
| 7 | `mtk_hnat_ipv4_nf_post_routing` | IPv4 | POST_ROUTING | `NF_IP_PRI_LAST` | IPv4 出口，建立绑定 |
| 8 | `mtk_hnat_ipv4_nf_local_out` | IPv4 | LOCAL_OUT | `NF_IP_PRI_LAST` | IPv4 本地发出，检测 6RD/DSLite |
| 9 | `mtk_hnat_br_nf_local_in` | BRIDGE | LOCAL_IN | `NF_BR_PRI_FIRST` | 桥接本地入站，ext↔ge pingpong |
| 10 | `mtk_hnat_br_nf_local_out` | BRIDGE | LOCAL_OUT | `NF_BR_PRI_LAST-1` | 桥接本地出站，CPU→GE 路径 |
| 11 | `mtk_pong_hqos_handler` | BRIDGE | PRE_ROUTING | `NF_BR_PRI_FIRST+1` | HQoS 桥接路径 pingpong |

### 4.2 WHNAT 模式调整 (`whnat_adjust_nf_hooks`)

当 `whnat=true` (V2/V3) 时，hook 行为改变:
- `mtk_hnat_br_nf_local_in` → `NF_BR_PRE_ROUTING` (钩子点前移)
- `mtk_hnat_br_nf_local_out` → `NF_BR_POST_ROUTING` (钩子点后移)
- `mtk_pong_hqos_handler` → `mtk_hnat_br_nf_forward` (替换为转发钩子)

### 4.3 iif (Ingress Interface) 设置逻辑

`hnat_set_iif` (hnat_nf_hook.c:791) 在 PRE_ROUTING 中根据入口设备设置 `skb_hnat_iface`:

| 入口设备 | skb_hnat_iface 值 |
|----------|-------------------|
| WHNAT (WiFi) + FROM_WED | 保持 (WiFi 自己设的) |
| WHNAT (WiFi) | FOE_MAGIC_GE_LAN (0x1) |
| IS_LAN | FOE_MAGIC_GE_LAN (0x1) |
| IS_LAN2 | FOE_MAGIC_GE_LAN2 (0x6) |
| IS_PPD | FOE_MAGIC_GE_PPD (0x5) |
| IS_EXT | FOE_MAGIC_EXT (0x3) |
| IS_WAN | FOE_MAGIC_GE_WAN (0x2) |
| ndo_flow_offload_check | FOE_MAGIC_GE_VIRTUAL (0x4) |
| 其他 | FOE_INVALID (0xF) |

### 4.4 FOE 条目创建流程 (`skb_to_hnat_info`)

`skb_to_hnat_info` (hnat_nf_hook.c:1549) 是核心绑定函数:

**前提条件:**
1. skb 有有效的 HNAT magic tag
2. `skb_hnat_is_hashed(skb)` — FOE 条目索引有效
3. `skb_hnat_reason(skb) == HIT_UNBIND_RATE_REACH` — 绑定阈值达到
4. `foe->bfib1.state == UNBIND` — 条目未绑定
5. 不是 WHNAT 预填充的条目
6. 非组播 (或PPE mcast启用)
7. skb->mark != HNAT_EXCEPTION_TAG (0x99)

**L3 信息填充 (switch eth->h_proto):**

```
ETH_P_IP:
  ├─ IPPROTO_TCP/UDP:
  │   ├─ pkt_type == IPV4_DSLITE/IPV4_MAP_E: DS-Lite WAN→LAN 绑定
  │   │   - 复制 sip/dip/sport/dport
  │   │   - 复制 tunnel_sipv6/tunnel_dipv6
  │   │   - rmt=1, iblk2.dscp=iph->tos
  │   │   - V3: eg_keep_ecn=1, eg_keep_cls=1
  │   ├─ pkt_type == IPV4_MAP_T: MAP-T 处理
  │   └─ 其他 (IPV4_HNAPT/IPV4_HNAT):
  │       - 复制 sip/dip/sport/dport
  │       - new_sip=iph->saddr, new_dip=iph->daddr
  │       - HNAPT: new_sport/src, new_dport=dst
  │       - V3: eg_keep_ecn=1, eg_keep_dscp=1
  │       - VLAN 处理: skb_vlan_tagged → vlan_layer+1
  └─ 其他协议: return -1

ETH_P_IPV6:
  ├─ NEXTHDR_TCP/UDP (IPv6 5T/3T):
  │   ├─ V3: 检查 conntrack IPS_SRC_NAT:
  │   │   ├─ IS_WAN: pkt_type=IPV6_HNAPT, eg_ipv6_dir=IPV6_SNAT
  │   │   └─ IS_LAN: pkt_type=IPV6_HNAPT, eg_ipv6_dir=IPV6_DNAT
  │   ├─ IS_IPV6_6RD: rmt=1, tunnel_sipv4/tunnel_dipv4
  │   └─ 标准: 复制 ipv6_sip/dip
  └─ NEXTHDR_IPIP:
      ├─ IPV4_DSLITE/IPV4_MAP_E (LAN→WAN):
      │   - 复制内层 sip/dip/sport/dport
      │   - tunnel_sipv6/dipv6 = ip6h->saddr/daddr
      │   - flow_lbl/priority/hop_limit
      │   - MAP-E: 记录 new_ipv4 信息
      └─ IPV4_HNAPT + mape_toggle (MapE LAN→WAN):
          - mape=1 (触发后续特殊处理)
          - 复制内层 IPv4 翻译信息
```

**L2 信息填充 (ppe_fill_L2_info):**
- 从 skb 的以太网头复制 dmac_hi/lo, smac_hi/lo (字节序转换: swab32/swab16)
- 复制 pppoe_id

**Info Blk 填充 (ppe_fill_info_blk):**
- `psn`: PPPoE 标志
- `vlan_layer`: +1 (如果有 DEV_PATH_VLAN)
- `vpm`: 如果有 VLAN layer 则为 1
- `cah`: 固定为 1 (可缓存)
- `time_stamp`: fe_base+0x0010 的低 8 位 (V2/V3) 或 15 位 (V1)
- `port_ag`: V2/V3=0xf, V1=0x3f
- `mcast`: 组播地址检测

**转发目标端口确定:**
- IS_LAN/IS_WAN: DSA STAG 填充 → gmac = HNAT_GMAC_FP(mac->id)
- IS_EXT: gmac = NR_PDMA_PORT (CPU)，act_dp 记录目标 ifindex
- MapE LAN→WAN 特殊: gmac = NR_PDMA_PORT，act_dp 记录 wan_dev ifindex

**QoS 处理:**
- HQoS 模式: qid = skb->mark & MTK_QDMA_TX_MASK (低 7 位)
- PPPQ 模式: qid = port_id + gmac 偏移 + TCP ACK 偏移
- HQoS + DSCP: qid = (dscp>>2) & MTK_QDMA_TX_MASK
- fqos = 1 (强制 QoS), tport_id = 1 (HQOS_FLAG)

**最终写入:**
```c
// 先写 info1 以外的所有字段
memcpy(&foe->ipv6_hnapt.ipv6_sip0, &entry.ipv6_hnapt.ipv6_sip0,
       sizeof(struct foe_entry) - sizeof(entry.bfib1));
wmb();  // 写屏障
// 最后写 info1 (状态变 BIND 的原子操作)
memcpy(&foe->bfib1, &entry.bfib1, sizeof(entry.bfib1));
dma_wmb();
```

**WHNAT 特殊路径 (WiFi → 有线):**
- 不直接 BIND，设置 `UDF_HNAT_PRE_FILLED` 标志
- 等待 `mtk_sw_nat_hook_tx` 补充 WiFi 信息后完成绑定

### 4.5 FOE 条目更新/老化

**老化寄存器配置 (hnat_hw_init):**
```
UNB_DLTA = 3      未绑定条目老化 delta (快)
UNB_MNP  = 1000   未绑定最大包数
UDP_DLTA = 12     UDP 绑定老化 delta (中)
NTU_DLTA = 1      非 TCP/UDP 老化 delta (快)
TCP_DLTA = 7      TCP 绑定老化 delta (中)
FIN_DLTA = 1      FIN 老化 delta (极快)
```

**DSCP 更新 (mtk_hnat_dscp_update):**
- POST_ROUTING 的 HIT_BIND_KEEPALIVE_DUP_OLD_HDR 路径中
- 检测 DSCP 变化，更新 entry->iblk2.dscp
- 更新后刷新缓存

**nf_conntrack 统计同步 (mtk_hnat_nf_update):**
- Keepalive 包到达时调用
- 从 PPE MIB 读取 diff 计数
- 更新到 nf_conntrack 的 atomic64 counter

**邻居变化处理 (foe_clear_entry):**
- NETEVENT_NEIGH_UPDATE 触发
- 遍历所有 PPE 的 BIND 条目
- 比较条目的 dmac 与新的 neigh->ha
- 不一致则清除条目

**设备 down 处理:**
- NETDEV_GOING_DOWN (nf_hnat_netdevice_event): 清除所有 BIND 条目
- NETDEV_CHANGE (bond slave down): `foe_clear_ethdev_bind_entries` 清除该端口相关条目
- NETDEV_UNREGISTER: 释放 g_ppdev/g_wandev 引用

### 4.6 WHNAT 两阶段绑定机制

WHNAT（Wireless Hardware NAT，无线硬件 NAT）模式下，FOE 表项的创建分为两个阶段，分别由不同的调用方完成：

**第一阶段**：POST_ROUTING 钩子（`skb_to_hnat_info`，软件路径）

```
1. 检查 IS_WHNAT(dev) 为真
2. 填充五元组（源/目的 IP 和端口）、源/目的 MAC、info_blk2
3. 不将 state 设为 BIND
4. 在 act_dp 字段中设置 UDF_HNAT_PRE_FILLED 标志（bit 7）
5. 回写 FOE 表项（state 保持 UNBIND）
```

**第二阶段**：WiFi TX 路径（`mtk_sw_nat_hook_tx`，WARP/WED 调用）

```
1. spin_lock 获取 entry_lock
2. 从 skb headroom 读取 WiFi 元信息：
   - entry.winfo.bssid = skb_hnat_bss_id(skb)
   - entry.winfo.wcid  = skb_hnat_wc_id(skb)
3. 设置 entry.iblk2.dp = gmac_no（WDMA 端口号）
4. 设置 entry.bfib1.ttl = 1
5. 设置 entry.bfib1.state = BIND（正式绑定）
6. 清除 act_dp 中的 UDF_HNAT_PRE_FILLED 标志
7. wmb() 内存屏障
8. memcpy 写回 PPE 硬件
9. spin_unlock
```

**对比普通 HNAT**（whnat=false）：POST_ROUTING 中一次性填充所有字段并直接 BIND，不需要第二阶段。

**卡在第一阶段的症状**：FOE 表项停留在 UNBIND + UDF_HNAT_PRE_FILLED，不进入 BIND。可能原因：
- `mtk_sw_nat_hook_tx` 未被调用（WARP/WiFi 驱动未加载或未注册）
- `skb_hnat_reason(skb) != HIT_UNBIND_RATE_REACH`（流量未达 30 pps 绑定阈值）
- skb headroom 空间不足（`IS_SPACE_AVAILABLE_HEAD` 返回假）
- gmac_no 不是 WDMA 端口号（WARP 传入的 wdma_rx_port 错误）

#### act_dp 字段位布局

> 来源：深读-HNAT-WHNAT模式.md 第 2.3-2.4 节

FOE 表项的 `act_dp` 字段（8 bit）在 WHNAT 两阶段绑定中承担关键角色，定义于 `hnat.h:1253-1254`：

```c
#define UDF_PINGPONG_IFIDX    GENMASK(6, 0)   // bits[6:0] = ifindex
#define UDF_HNAT_PRE_FILLED    BIT(7)          // bit[7] = pre-filled 标记
```

位布局：
- **bits[6:0]**：`UDF_PINGPONG_IFIDX` — 存储 ext 设备的 ifindex，用于 pingpong 快速路径将包送回正确的 ext 设备
- **bit[7]**：`UDF_HNAT_PRE_FILLED` — 两阶段绑定标记。第一阶段设置此位，第二阶段清除后写入 BIND

判断函数 `is_hnat_pre_filled()`（hnat.h:1272-1282）：

```c
static inline int is_hnat_pre_filled(struct foe_entry *entry)
{
    u32 udf = 0;
    if (IS_IPV4_GRP(entry))
        udf = entry->ipv4_hnapt.act_dp;
    else
        udf = entry->ipv6_5t_route.act_dp;
    return !!(udf & UDF_HNAT_PRE_FILLED);
}
```

该函数在 `skb_to_hnat_info()` 的 WHNAT 分支中被调用，判断表项是否已通过第一阶段预填充（需要跳到第二阶段），还是全新的 UNBIND 表项（需要从第一阶段开始）。

### 4.7 IS_WHNAT 判断与接口注册

`IS_WHNAT()` 宏的条件为：

```c
#define IS_WHNAT(dev)  ((hnat_priv->data->whnat &&
                         (get_wifi_hook_if_index_from_dev(dev) != 0)) ? 1 : 0)
```

两个条件必须同时满足：
1. `hnat_priv->data->whnat == true`（由 DTS compatible 属性 `mtk-hnat_v5` 决定，MT7988 为真）
2. 该网络设备已在 `hnat_priv->wifi_hook_if[]` 数组中注册

**注册途径**：WiFi 接口 up 时，WiFi 驱动通过 `ppe_dev_register_hook()` 函数指针将接口注册到 HNAT。该函数指针由 HNAT 驱动通过 `EXPORT_SYMBOL` 导出。

**常见陷阱**：HNAT probe 末尾才调用 `hnat_enable_hook()`。如果 WiFi 接口先于 HNAT 完成 up，`ppe_dev_register_hook` 因函数指针尚为 NULL 而成为空操作。此后 `IS_WHNAT()` 永远返回假，FOE 表项创建走普通 HNAT 路径（直接 BIND，不经过两阶段），WiFi 元数据（wcid/bssid）永不写入 PPE 硬件。需要通过 `iwpriv ra0 set hw_nat_register=1` 手动补注册，或确保模块加载顺序（HNAT AUTOLOAD=20 先于 WiFi AUTOLOAD=60+）。

### 4.8 导出的函数指针接口

HNAT 通过 `EXPORT_SYMBOL`（非 `EXPORT_SYMBOL_GPL`）导出八个全局函数指针，供 WiFi 驱动和 WARP 模块使用：

| 指针名称 | 调用方 | 用途 |
|----------|--------|------|
| ra_sw_nat_hook_rx | mt_wifi7 | WiFi RX 进入协议栈前设置 HNAT 元数据 |
| ra_sw_nat_hook_tx | WARP | WiFi TX 时完成 FOE 第二阶段绑定 |
| ppe_dev_register_hook | WiFi 驱动 | WiFi 接口 up 时注册到 `wifi_hook_if[]` |
| ppe_dev_unregister_hook | WiFi 驱动 | 接口 down 时注销 |
| ra_sw_nat_clear_bind_entries | WiFi SER 恢复 | 清除所有 PPE BIND 表项 |
| hnat_get_wdma_tx_port | WARP | 获取 WDMA 到 PPE 的 TX 端口号 |
| hnat_get_wdma_rx_port | WARP | 获取 WDMA 的 RX 端口号 |
| hnat_set_wdma_pse_port_state | WARP | SER 恢复期间控制 WDMA PSE 端口开关 |

这些指针必须使用 `EXPORT_SYMBOL`（非 GPL 变体），否则闭源的 `mt_wifi_cmn` 和 `mtk_warp` 模块加载时符号解析失败。

### 4.9 VPN/隧道处理路径

> 来源：精读-HNAT深度.md 第 4.8 节

#### 4.9.1 DS-Lite（IPv4 over IPv6 隧道）

- WAN→LAN：pkt_type=IPV4_DSLITE，从 FOE 复制隧道 IPv6 地址，bfib1.rmt=1
- LAN→WAN：在 `mtk_hnat_ipv6_nf_local_out` 中设置 pkt_type=IPV4_DSLITE，从 skb 获取隧道 IPv6 地址
- `PPE_FLOW_CFG` 中 BIT_IPV4_DSL_EN 使能

#### 4.9.2 MAP-E（IPv4 over IPv6 隧道 + NAT）

- 仅 V2/V3 支持（BIT_IPV4_MAPE_EN）
- 比 DS-Lite 多了 new_sip/new_dip/new_sport/new_dport（NAT 后地址）
- `mape_toggle` 控制切换 DS-Lite / MAP-E（`hnat_mape_toggle_write` 中切换 PPE_FLOW_CFG 的 BIT_IPV4_DSL_EN）

#### 4.9.3 6RD（IPv6 over IPv4 隧道）

- LAN→WAN：pkt_type=IPV6_6RD，填入 tunnel_sipv4/tunnel_dipv4/hdr_chksum/ttl/dscp/flag
- per_flow_6rd_id=1

#### 4.9.4 464XLAT

- `xlat_toggle` 控制
- `mtk_464xlat_post_process`：根据 IPv4/IPv6 协议判断 l2w 方向
- 维护 map46 链表（IPv4↔IPv6 映射），支持 prefix 和 pfx_len 配置

#### 4.9.5 IPsec/XFRM

- `mtk_hnat_accel_type()`：`dst_xfrm(dst)` 返回 0（不加速）
- 所有 XFRM 流量不加速，直接走 Linux 网络栈

#### 4.9.6 L2TP

- 在 pre_routing 中检查 `ndo_flow_offload_check` 的 DEV_PATH_TNL 标志
- 如果是隧道，设 alg=1（不加速）

---

## 5. 外部接口管理

### 5.1 数据结构

```c
struct mtk_hnat {
    struct net_device *wifi_hook_if[MAX_IF_NUM];   // WiFi 接口表 (最多 64)
    struct extdev_entry *ext_if[MAX_EXT_DEVS];     // 外部设备表 (最多 63)
    const char *ext_if_prefix[MAX_EXT_PREFIX_NUM]; // 外部设备前缀 (最多 8)
};

struct extdev_entry {
    char name[IFNAMSIZ];
    struct net_device *dev;
    u16 vlan_id;
};
```

### 5.2 外部设备注册机制

**精确匹配 (`extif_match`):**
- ext_if 表中的设备已注册名称
- 通过 `ext-devices` DT 属性初始化

**前缀匹配 (`extif_prefix_match`):**
- ext_if_prefix 表中的前缀
- 通过 `ext-devices-prefix` DT 属性初始化
- 设备名以前缀开头时自动注册

**注册流程 (`extif_set_dev`):**
1. 先尝试精确名称匹配 → 设置 ext_if[i]->dev
2. 失败则尝试前缀匹配 → 分配新 extdev_entry → ext_if_add
3. 同时 `mtk_ppe_dev_register_hook` 将设备加入 wifi_hook_if 表

### 5.3 WiFi Hook Interface

`wifi_hook_if[]` 数组用于 WiFi 驱动与 HNAT 的接口:
- `mtk_ppe_dev_register_hook(dev)`: WiFi 接口注册 (通过 `ppe_dev_register_hook` 函数指针)
- `mtk_ppe_dev_unregister_hook(dev)`: WiFi 接口注销
- Guest WiFi: guest_en=false 时跳过 ra1/rax1

`get_wifi_hook_if_index_from_dev(dev)` 返回设备在 wifi_hook_if 表中的索引。

### 5.4 PPD (Packet Path Device) 管理

`ppd_dev_setting()` (hnat_nf_hook.c:353) 按优先级设置 g_ppdev:
1. br-lan 下第一个 UP + carrier_ok 的子设备
2. eth2 (UP + carrier_ok)
3. hnat (UP + carrier_ok)
4. eth1 (UP + carrier_ok)
5. eth0 (UP + carrier_ok)

g_ppdev 用于 ext→ge 数据路径 (外部包通过此设备注入)。

### 5.5 Roaming 支持

> 来源：精读-HNAT深度.md 第 3.6 节，实现于 `hnat.c:266-349`

HNAT 通过 netlink 监听邻居发现事件，自动清除漫游 STA 的旧 FOE 表项：

1. 创建 `AF_NETLINK` socket，加入 `RTNLGRP_NEIGH` 多播组
2. 收到 `RTM_NEWNEIGH` 消息后，提取 `NDA_LLADDR`（MAC 地址）
3. 调用 `entry_delete_by_mac()` 删除该 MAC 相关的所有 FOE 表项

当 WiFi 客户端从一个 AP 漫游到另一个 AP 时，内核更新邻居表触发 RTM_NEWNEIGH 消息，HNAT 自动清除旧表项，防止流量被错误转发到旧端口。

---

## 6. DSA 集成

### 6.1 DSA 端口检测

```c
int hnat_dsa_get_port(struct net_device **dev) {
    struct dsa_port *dp = dsa_port_from_netdev(*dev);
    *dev = dp->cpu_dp->master;    // 更新为 CPU 端口的主设备
    return dp->index;              // 返回 DSA 端口索引
}
```

### 6.2 STAG (Service Tag) 填充

`hnat_dsa_fill_stag` (hnat_stag.c:22):

**流程:**
1. 从设备 OF node 的 "reg" 属性获取 `port_index`
2. 构造 DSA tag: `dsa_tag = BIT(port_index)`
3. 如果有 vlan_layer: `dsa_tag |= BIT(8)` (VLAN 存在指示)
4. 写入 `entry->etype = dsa_tag` (IPv4 用 ipv4_hnapt.etype, IPv6 用 ipv6_5t_route.etype)
5. 设置 `bfib1.vpm = 0` (不使用 0x8100 VLAN）
6. 设置 `bfib1.vlan_layer = 1` (如果之前为 0)

**MapE 特殊处理:** IS_WAN && mape 时不加 tag。

### 6.3 DSA 端口识别宏

```c
#define IS_DSA_LAN(dev)    (!strncmp(dev->name, "lan", 3))       // lan1-lan4
#define IS_DSA_1G_LAN(dev) (IS_DSA_LAN && strcmp(dev->name, "lan5"))  // 排除 2.5G
#define IS_DSA_WAN(dev)    (!strncmp(dev->name, "wan", 3))
#define NONE_DSA_PORT      0xff
```

### 6.4 wan_dsa_port

- 通过 DT 属性 `mtkdsa-wan-port` 设置
- 未设置则为 `NONE_DSA_PORT` (DSA 禁用)
- 用于 `hnat_dsa_is_enable()` 判断

### 6.5 DSA + HNAT 数据流

**DSA WAN (有 STAG):**
1. 包从 DSA WAN 端口进入
2. `hnat_dsa_get_port` 获取端口索引，`*dev` 更新为 CPU master
3. PRE_ROUTING: iif 基于 IS_DSA_WAN
4. POST_ROUTING 绑定: `hnat_dsa_fill_stag` 将 STAG 写入 etype 字段

**DSA LAN (有 STAG):**
1. POST_ROUTING: `hnat_dsa_fill_stag` 填充 STAG
2. PPPQ 模式: qid = port_id (DSA 端口号直接映射到队列)

**设备 down 时清除条目:**
`foe_clear_ethdev_bind_entries` (hnat_nf_hook.c:236):
- 遍历所有 PPE，找到 iblk2.dp 匹配该 GMAC 的条目
- 检查 vlan1/etype 的 DSA tag 是否匹配
- 匹配则设为 INVALID

---

## 7. QoS 集成

### 7.1 QoS 模式

```c
#define IS_HQOS_MODE   (qos_toggle == 1)    // Hierarchical QoS
#define IS_PPPQ_MODE   (qos_toggle == 2)    // Per-Port-Per-Queue
```

### 7.2 HQoS (qos_toggle == 1)

**启用流程:**
- `echo 1 > /sys/kernel/debug/hnat/qos_toggle`
- 可选: `echo 1 uplink` / `echo 1 downlink` 控制方向
- `qos_dl_toggle`/`qos_ul_toggle` 分别控制下行/上行

**HNAT 行为变化:**
- `info_blk2.fqos = 1` (强制 QoS)
- `info_blk2.qid = skb->mark & MTK_QDMA_TX_MASK` (从 skb mark 取队列 ID)
- V3: `tport_id = 1` (启用 Token Port)

**HQoS 与 ext→ge 交互:**
- GE→EXT 时，etype 被替换为 `HQOS_MAGIC_TAG (0x5678)`
- vlan1 被替换为 `skb_hnat_entry(skb)` (FOE 条目标索引作为 VLAN ID)
- 接收端通过 `mtk_pong_hqos_handler` 还原

### 7.3 PPPQ (Per-Port-Per-Queue, qos_toggle == 2)

**队列分配:**
```
qid = port_id (DSA 端口号) + gmac 偏移
- GMAC port=0: qid += 12
- TCP ACK (payload_len=0): qid += 6 (高优先级)
```

**PPPQ 路径条件 (`IS_PPPQ_PATH`):**
```c
#define IS_PPPQ_PATH(dev, skb) \
    ((IS_DSA_1G_LAN(dev) || IS_DSA_WAN(dev)) || \
     (FROM_WED(skb) && IS_DSA_LAN(dev)))
```

**启用/禁用:**
- `hnat_qos_pppq_enable()`: 配置 6 个 QDMA 队列的 shaper
- `hnat_qos_shaper_ebl(id, enable)`: 单独启用/禁用队列 shaper

### 7.4 DSCP QoS

当 `hnat_priv->dscp_en=true` 且 IS_HQOS_MODE:
```c
qid = (dscp >> 2) & MTK_QDMA_TX_MASK;
// DSCP 高 6 位映射到 QDMA 队列号
```

---

## 8. DebugFS 接口全清单

所有文件位于 `/sys/kernel/debug/hnat/`:

### 8.1 寄存器转储

| 文件 | 访问 | 说明 |
|------|------|------|
| `regdump0` | 只读 | PPE0 全部寄存器 dump (319×4 字节) |
| `regdump1` | 只读 | PPE1 全部寄存器 dump |
| `regdump2` | 只读 | PPE2 全部寄存器 dump (V3) |

含 66 个寄存器的完整列表: GLO_CFG, FLOW_CFG, IP_PROT_CHK, IP_PROT_0..3, TB_CFG, TB_BASE, TB_USED, BNDR, BIND_LMT_0/1, KA, UNB_AGE, BND_AGE_0/1, HASH_SEED, DFT_CPORT, MCAST_PPSE, MCAST_L/H_0..F, MTU_DRP, MTU_VLYR_0..2, VPM_TPID, CAH_CTRL, CAH_TAG_SRH, CAH_LINE_RW, CAH_W/RDATA。

### 8.2 条目管理

| 文件 | 访问 | 说明 |
|------|------|------|
| `all_entry` | 只读 | 所有 PPE 的全部条目 (BIND + debug_level≥7 时含 INVALID/UNBIND) |
| `hnat_entry` | 读写 | 条目查询/删除/调试 |
| `hnat_stats` | 只读 | 每个 PPE 的 BIND/总条目数统计 |
| `static_entry` | 读写 | 手动创建静态条目 |

**hnat_entry 写入命令:**
```
echo 0 <level>       设置 debug_level (0-7)
echo 1 <state>       设置查看状态 (0=INVALID,1=UNBIND,2=BIND,3=FIN)
echo 2 <idx>         查看 PPE0 的条目 <idx>
echo 3 <idx>         删除 PPE0 的条目 <idx> (idx=-1 清除全部)
echo 4 <idx>         查看 PPE1 的条目 <idx>
echo 5 <idx>         删除 PPE1 的条目 <idx>
echo 6 <idx>         查看 PPE2 的条目 <idx>
echo 7 <idx>         删除 PPE2 的条目 <idx>
```

**static_entry 写入格式 (V3 IPv4 HNAPT):**
```
echo "<hash> <info1> <sip> <dip> <sport> <dport> <info2> <new_sip> <new_dip> <new_sport> <new_dport> <dmac> <smac> <tport_id> <tops_entry> <cdrt_id>" > static_entry
```

**all_entry 输出格式 (每行):**
```
addr=0x...|ppe=N|index=N|state=BIND/UNBIND/INVALID|type=IPV4_HNAPT|SIP:DIP=>NSIP:NDIP|SMAC=>DMAC|etype=0x...|info1=0x...|info2=0x...|vlan1=N|vlan2=N
```

### 8.3 HNAT 配置

| 文件 | 访问 | 说明 |
|------|------|------|
| `hnat_setting` | 读写 | 调整绑定阈值/老化时间/KA 间隔 |
| `cpu_reason` | 读写 | CPU reason 计数器 + 调试追踪 |
| `hook_toggle` | 读写 | 启用/禁用 HNAT netfilter hooks |
| `mape_toggle` | 读写 | MAP-E / DS-Lite 切换 |
| `xlat_toggle` | 读写 | 464XLAT 启用/禁用 |
| `xlat_cfg` | 读写 | 464XLAT 映射表管理 |
| `qos_toggle` | 读写 | HQoS / PPPQ 模式切换 |
| `hnat_version` | 只读 | SW/HW 版本信息 |

**hnat_setting 写入命令:**
```
echo 0 <level>        设置 debug_level
echo 1 <threshold>    设置绑定阈值 (BIND_RATE, 0-65535)
echo 2 <tcp_life>     设置 TCP 绑定生命周期
echo 3 <fin_life>     设置 FIN 绑定生命周期
echo 4 <udp_life>     设置 UDP 绑定生命周期
echo 5 <interval>     设置 TCP keep-alive 间隔
echo 6 <interval>     设置 UDP keep-alive 间隔
echo 7 <0/1>          hnat counter 更新到 nf_conntrack
echo 8 <0/1>          禁用/启用 IPv6
echo 9 <0/1>          禁用/启用 guest WiFi (ra1/rax1)
echo 10 <0/1>         禁用/启用 HQoS DSCP
echo 11 <rate>        设置绑定速率 (1-30, default 30)
echo 12 <0/1>         禁用/启用 macvlan 支持
```

### 8.4 调试/监控

| 文件 | 访问 | 说明 |
|------|------|------|
| `hnat_ppd_if` | 读写 | PPD 接口设置和查看 |
| `external_interface` | 只读 | 外部设备列表 |
| `whnat_interface` | 读写 | WiFi HNAT 接口注册/列表 |
| `mcast_table` | 只读 | 组播表 dump |

### 8.5 QDMA 符号链接

```
qdma_sch0 → /sys/kernel/debug/mtketh/qdma_sch0
qdma_sch1 → ...
qdma_txq0 → /sys/kernel/debug/mtketh/qdma_txq0
qdma_txq1 → ...
...
qdma_txq63
```

### 8.6 CPU Reason 码完整列表

> 来源：精读-HNAT深度.md 第 2.4.5 节，定义于 `nf_hnat_mtk.h:144-168`

当 PPE 将包转发回 CPU 时，硬件在 FOE 表项中记录原因码。通过 debugfs `cpu_reason` 节点可追踪特定码值。

| 码 | 宏名 | 含义 |
|----|------|------|
| 0x02 | TTL_0 | TTL/hop limit = 0 |
| 0x03 | HAS_OPTION_HEADER | IPv4/IPv6 有扩展头 |
| 0x07 | NO_FLOW_IS_ASSIGNED | 无流分配 |
| 0x08 | IPV4_WITH_FRAGMENT | IPv4 分片 |
| 0x09 | IPV4_HNAPT_DSLITE_WITH_FRAGMENT | HNAPT/DS-Lite 分片 |
| 0x0A | IPV4_HNAPT_DSLITE_WITHOUT_TCP_UDP | 无 TCP/UDP 端口 |
| 0x0B | IPV6_5T_6RD_WITHOUT_TCP_UDP | IPv6 5T/6RD 无端口 |
| 0x0C | TCP_FIN_SYN_RST | TCP FIN/SYN/RST |
| 0x0D | UN_HIT | FOE 未命中 |
| 0x0E | HIT_UNBIND | 命中未绑定 |
| 0x0F | HIT_UNBIND_RATE_REACH | 命中未绑定且速率达标 |
| 0x10 | HIT_BIND_TCP_FIN | 命中绑定 TCP FIN |
| 0x11 | HIT_BIND_TTL_1 | 命中绑定 TTL=1 |
| 0x12 | HIT_BIND_WITH_VLAN_VIOLATION | VLAN 违规 |
| 0x13 | HIT_BIND_KEEPALIVE_UC_OLD_HDR | Keep Alive 单播旧头 |
| 0x14 | HIT_BIND_KEEPALIVE_MC_NEW_HDR | Keep Alive 组播新头 |
| 0x15 | HIT_BIND_KEEPALIVE_DUP_OLD_HDR | Keep Alive 重复旧头 |
| 0x16 | HIT_BIND_FORCE_TO_CPU | 强制到 CPU |
| 0x17 | HIT_BIND_WITH_OPTION_HEADER | 带扩展头 |
| 0x18 | HIT_BIND_MULTICAST_TO_CPU | 组播到 CPU |
| 0x19 | HIT_BIND_MULTICAST_TO_GMAC_CPU | 组播到 GMAC+CPU |
| 0x1A | HIT_PRE_BIND | 预绑定 |
| 0x1B | HIT_BIND_PACKET_SAMPLING | 包采样 |
| 0x1C | HIT_BIND_EXCEED_MTU | 超过 MTU |

追踪命令：`echo 1 <reason_code> > /sys/kernel/debug/hnat/cpu_reason`（设置后触发该 reason 的包会 dump 完整 FOE 信息）；`echo 0 7 > cpu_reason` 打开最大级别追踪。

---

## 9. 故障诊断指南

### 9.1 FOE 表满

**症状:** 新连接无法加速，CPU 软中断高，吞吐量下降

**排查:**
```bash
# 查看各 PPE 条目使用率
cat /sys/kernel/debug/hnat/hnat_stats
# 输出示例:
# PPE_NUM=3
# ALL_PPE0=32768
# BIND_PPE0=31500    ← 接近满
# BIND_PPE1=28000
# BIND_PPE2=12000

# 查看 CPU reason 统计
cat /sys/kernel/debug/hnat/cpu_reason
# 关注: NO_FLOW_IS_ASSIGNED(7) 和 UN_HIT(13) 是否暴增

# 查看全部条目 (可能输出量巨大)
cat /sys/kernel/debug/hnat/all_entry | wc -l
```

**解决:**
- 调整老化参数: `echo 4 <更小的udp_life>` 到 hnat_setting
- 清除全部条目: `echo 7 -1 > /sys/kernel/debug/hnat/hnat_entry`
- 检查是否有异常连接洪水

### 9.2 绑定失败 (HIT_UNBIND_RATE_REACH 无 BIND)

**症状:** `cpu_reason` 中 (15)FOE Hit unbind & rate reach 持续递增但不产生 BIND

**排查:**
```bash
# 启用详细调试
echo 0 7 > /sys/kernel/debug/hnat/hnat_setting

# 追踪特定 cpu_reason
echo 1 15 > /sys/kernel/debug/hnat/cpu_reason

# 查看内核日志
dmesg | grep "skb_to_hnat_info\|ppe_fill"
```

**常见原因:**
- `skb_hnat_alg(skb)=1` — 非 TCP/UDP 流量
- `skb->mark == 0x99` — 包被标记为 HNAT_EXCEPTION
- 无邻居信息 — `hnat_ipv4_get_nexthop` / `hnat_ipv6_get_nexthop` 失败
- 组播禁用 — `!hnat_priv->data->mcast` 且目标为组播 MAC
- PPPoE 检测失败 — `hw_path->flags & BIT(DEV_PATH_PPPOE)`
- 碎片包 — IP 分片未被 binding 处理

### 9.3 WiFi 包未被卸载 (WHNAT 不工作)

**症状:** WiFi 客户端流量全走 CPU，未硬件加速

**排查:**
```bash
# 检查 WiFi 接口是否注册
cat /sys/kernel/debug/hnat/whnat_interface
# 应列出所有 ra0/rax0 等 WiFi 接口

# 检查 extdev 表
cat /sys/kernel/debug/hnat/external_interface

# 检查 g_ppdev
cat /sys/kernel/debug/hnat/hnat_ppd_if
```

**常见原因:**
- WiFi 接口未注册到 wifi_hook_if (检查 `mtk_ppe_dev_register_hook` 调用)
- `wdma_idx` 映射问题 (WDMA0/1/2 端口号)
- `gmac_no != NR_WDMA0/1/2_PORT` — `mtk_sw_nat_hook_tx` 直接返回 NF_ACCEPT
- Guest WiFi: ra1/rax1 在 guest_en=false 时被跳过
- `hnat_desc` headroom 不足 (需要 FOE_INFO_LEN=16 字节)

### 9.4 DSA 端口不对

**症状:** 包被发到错误的 DSA 端口，设备无法收到

**排查:**
```bash
# 查看具体条目的 etype 字段 (DSA tag)
echo 2 <entry_idx> > /sys/kernel/debug/hnat/hnat_entry
# 查看输出中的 Eth_type 字段

# 检查 DSA port 设置
# 在 dts 中确认 mtkdsa-wan-port 值

# 查看设备 reg 属性
cat /sys/class/net/lan1/../of_node/reg (需转换为 hex)
```

**DSA tag 格式:**
- `etype = BIT(port_index)` (例如 lan1 port=0 → etype=0x0001)
- 有 VLAN 时: `etype = BIT(port_index) | BIT(8)`
- VPM 模式: `bfib1.vpm=1` 使用 0x8100 VLAN 替换

### 9.5 包被持续 Drop

**症状:** PRE_ROUTING / POST_ROUTING 出现大量 drop

**排查:**
```bash
# 追踪 drop 原因
echo 0 7 > /sys/kernel/debug/hnat/hnat_setting
# 查看 dmesg 中的 "drop" 消息
dmesg | grep "drop (in_dev\|out_dev"
```

**常见 drop 原因:**
- `do_ext2ge_fast_try` 失败: g_ppdev 为 NULL 或设备 down
- `do_hnat_ge_to_ext` 失败: 目标外部设备不存在或 down
- `skb_hnat_entry(skb) >= foe_etry_num`: 哈希越界
- `skb_hnat_ppe(skb) >= CFG_PPE_NUM`: PPE ID 越界
- 组播到 CPU 后重复 forward: `HIT_BIND_MULTICAST_TO_CPU` + IS_LAN/WAN
- MTU 超标: `HIT_BIND_EXCEED_MTU`

### 9.6 Netfilter Hook 问题

**症状:** hook_toggle 无法启用或 hook 丢失

**排查:**
```bash
cat /sys/kernel/debug/hnat/hook_toggle
# 输出 enabled/disabled

# 手动切换
echo 1 > /sys/kernel/debug/hnat/hook_toggle  # 启用
echo 0 > /sys/kernel/debug/hnat/hook_toggle  # 禁用
```

**注意:** hook 禁用在重置时自动清除所有条目，然后 3 秒后恢复 SMA。

### 9.7 MIB 统计异常

**症状:** per_flow_accounting 返回 0 计数

**排查:**
- 确认 `hnat_priv->data->per_flow_accounting == true` (V2/V3 默认 true)
- 确认 `hnat_priv->nf_stat_en == true`
- 确认 PPE_MIB_CFG MIB_EN=1
- read_mib 超时: MIB busy 位超时 10ms 未清除

### 9.8 SER 后流量不恢复

> 来源：旧研究 05-内核驱动-HNAT与PPE.md 第 7.8 节 + 深读-HNAT-WHNAT模式.md 第 10 节

**触发条件**: WiFi SER 恢复完成后，HNAT 表项仍指向旧 WiFi 状态（WDMA PSE 端口未恢复、FOE 表项未刷新）。

**SER 期间 FOE 表项的三条清除路径**：

**路径 1** — `ra_sw_nat_clear_bind_entries()`（即 `foe_clear_all_bind_entries`，hnat_nf_hook.c:308-331）：
1. 设置所有 PPE 的 SMA 为 `SMA_ONLY_FWD_CPU`（停止硬件建表）
2. 遍历所有 PPE 的所有 FOE 表项，将 BIND 状态的设为 INVALID
3. 刷新 HWNAT cache
4. 3 秒后通过定时器恢复 SMA 为 `SMA_FWD_CPU_BUILD_ENTRY`

**路径 2** — `NETDEV_GOING_DOWN` 事件（`nf_hnat_netdevice_event()`，hnat_nf_hook.c:405-479）：
- WiFi 接口 down 时内核发出 NETDEV_GOING_DOWN 通知
- 如果设备是 LAN/WAN/ext/WHNAT 接口，调用 `foe_clear_all_bind_entries()`

**路径 3** — `MTK_FE_RESET_NAT_DONE` 事件：
- 以太网 reset 完成后发送 `MTK_FE_RESET_NAT_DONE`
- 调用 `hnat_warm_init()`（hnat.c:715-749）：重新初始化所有 PPE 的 FOE 表和硬件寄存器

**WED reset 期间 WDMA PSE 端口控制**：

WARP 驱动通过 `wdma_pse_port_config_state()` → `hnat_set_wdma_pse_port_state()`（hnat.c:168-177）控制 WDMA PSE 端口：

```c
// SER 触发时关闭端口
wdma_pse_port_config_state(warp->idx, false);
// → 设置 MTK_FE_LINK_DOWN1 位
// → PPE 硬件认为该 WDMA 端口 link down，不再转发流量

// 恢复时重新启用
wdma_pse_port_config_state(warp->idx, true);
```

**排查步骤**:
1. 检查 WDMA PSE 端口是否重新启用：WARP 日志中 `wdma_pse_port_config_state(warp->idx, true)` 是否执行
2. 确认 FOE 表是否被清除：`foe_clear_all_bind_entries()` 会清除所有 PPE 所有表项（不限于 WHNAT 相关）
3. 确认 SMA 是否恢复：3 秒后定时器应恢复 SMA 为 `SMA_FWD_CPU_BUILD_ENTRY`
4. 确认 WiFi 接口是否重新注册：WiFi SER 恢复后 `ppe_dev_register_hook` 应重新注册

**表项重建机制**（清除后自动恢复）：
1. PPE 自动学习：SMA 模式 `SMA_FWD_CPU_BUILD_ENTRY` 在 UN_HIT 时自动创建 UNBIND 表项
2. 软件 hook 重建：UNBIND 表项达速率阈值（30 pps）→ `HIT_UNBIND_RATE_REACH` → POST_ROUTING + WiFi TX hook 重建 BIND
3. WiFi 驱动恢复：接口重新 up → `ppe_dev_register_hook` 重新注册 `wifi_hook_if[]`

**恢复方法**: `echo 1 > /sys/kernel/debug/hnat/hnat_reset` 或触发 `foe_clear_all_bind_entries`。

### 9.9 外部设备转发异常

> 来源：旧研究 05-内核驱动-HNAT与PPE.md 第 7.7 节

**触发条件**: USB/PCIe 网卡插入后，HNAT 对该接口流量转发异常。

**排查**:
- 确认设备名在 DTS `ext-devices-prefix` 中（不含 WiFi）
- 检查 `external_interface` 注册状态：`cat /sys/kernel/debug/hnat/hnat_setting` 查看 ext_if 列表
- 若出现 bridge FDB 错误：确认 `99999-hnat-extdevice-fix-fdberr.patch` 已应用，且 skb mark 为 `0x78681415`

---

## 10. rz 修改标注

### 10.1 PPD NULL Pointer Fix (v7.0)

**文件:** `hnat_nf_hook.c` 第 1-20 行

```
/* rz-modified: TL-7DR7230 v2 HNAT PPD NULL pointer fix
 * rz: v7.0 | HNAT PPD NULL pointer fix | TL-7DR7230 v2 | CRITICAL
 * reason: br-lan 未建立时 g_ppdev/ppd_dev 可能为 NULL，导致 panic
 * history: v7.0 增加 NULL 检查
 * protect: merge=ours
 */
```

**具体修改点:**
- `do_hnat_ext_to_ge` (line 591): 添加 `hnat_priv->g_ppdev` NULL 检查
- `do_hnat_ext_to_ge2` (line 627-629): 添加 `skb_hnat_entry < foe_etry_num` 和 `skb_hnat_ppe < CFG_PPE_NUM` 范围检查
- `do_hnat_ge_to_ext` (line 693-695): 同上范围检查
- `do_hnat_mape_w2l_fast` (line 884-890): 添加 g_ppdev NULL 检查
- `do_hnat_cpu_to_ge` (line 989): 添加 g_ppdev NULL 检查
- `mtk_hnat_br_nf_local_in` (line 1280-1281): 添加 g_ppdev NULL 检查
- `ppd_dev_setting` (line 353-403): 添加完整的 g_ppdev/ppd_dev NULL 链路

### 10.2 受保护范围 (merge=ours)

所有标记 `protect: merge=ours` 的文件/函数，在从上游合并时应使用本地版本。

### 10.3 调试辅助

**debug_level 全局变量:**
- 0-7 级，通过 `echo 0 <level> > hnat_setting` 设置
- level=7: 输出所有条目（含 INVALID）+ 详细 debug 信息

**dbg_cpu_reason 全局变量:**
- 设置后，当包触发该 reason 时会 dump 完整 FOE 信息
- `echo 1 <reason_code> > cpu_reason`

**hnat_priv 全局导出:**
- `extern struct mtk_hnat *hnat_priv` (hnat.h:1270)
- 可在内核模块中直接访问

---

## 附录 A: 关键全局变量

| 变量 | 类型 | 默认值 | 说明 |
|------|------|--------|------|
| `hnat_priv` | struct mtk_hnat* | - | 全局 HNAT 私有数据 |
| `debug_level` | int | 0 | 调试等级 (0-7) |
| `dbg_cpu_reason` | int | - | 追踪的 CPU reason |
| `hook_toggle` | int | 0→1 | Hook 启用状态 |
| `qos_toggle` | int | 0 | QoS 模式: 0=off, 1=HQoS, 2=PPPQ |
| `qos_dl_toggle` | int | 1 | HQoS 下行启用 |
| `qos_ul_toggle` | int | 1 | HQoS 上行启用 |
| `mape_toggle` | int | 0 | MAP-E (1) vs DS-Lite (0) |
| `xlat_toggle` | int | 0 | 464XLAT 启用 |
| `headroom[]` | struct hnat_desc[32768] | - | 464XLAT 使用的 skb headroom 缓冲区 |
| `dbg_cpu_reason_cnt[]` | unsigned int[32] | 0 | CPU reason 计数器 |

## 附录 B: 关键函数索引

| 函数 | 文件 | 行号 | 功能 |
|------|------|------|------|
| `hnat_hw_init` | hnat.c | 351 | PPE 硬件初始化 |
| `hnat_start` | hnat.c | 465 | FOE 表分配 + hw_init |
| `hnat_stop` | hnat.c | 543 | FOE 表释放 + 硬件停止 |
| `hnat_warm_init` | hnat.c | 715 | 热重启 FOE 表 |
| `cr_set_field` | hnat.c | 116 | 寄存器位域设置 |
| `set_gmac_ppe_fwd` | hnat.c | 179 | GMAC→PPE 转发配置 |
| `hnat_cache_ebl` | hnat.c | 65 | 缓存启用/禁用 |
| `hnat_probe` | hnat.c | 756 | 驱动 probe 入口 |
| `hnat_register_nf_hooks` | hnat_nf_hook.c | 3443 | 注册 11 个 netfilter hooks |
| `wnat_adjust_nf_hooks` | hnat_nf_hook.c | 3453 | WHNAT 模式调整 hook 点 |
| `hnat_set_iif` | hnat_nf_hook.c | 791 | 设置入口接口标记 |
| `skb_to_hnat_info` | hnat_nf_hook.c | 1549 | 核心绑定逻辑 |
| `mtk_hnat_nf_post_routing` | hnat_nf_hook.c | 3011 | POST_ROUTING 绑定入口 |
| `mtk_sw_nat_hook_tx` | hnat_nf_hook.c | 2244 | WiFi→有线 WHNAT TX hook |
| `mtk_sw_nat_hook_rx` | hnat_nf_hook.c | 2575 | WiFi→有线 WHNAT RX hook |
| `mtk_ppe_dev_register_hook` | hnat_nf_hook.c | 2595 | WiFi 接口注册 |
| `ppd_dev_setting` | hnat_nf_hook.c | 353 | PPD 设备发现 |
| `nf_hnat_netdevice_event` | hnat_nf_hook.c | 405 | 网络设备事件处理 |
| `do_hnat_ext_to_ge` | hnat_nf_hook.c | 588 | ext→ge pingpong (step 1) |
| `do_hnat_ext_to_ge2` | hnat_nf_hook.c | 618 | ext→ge pingpong (step 2) |
| `do_hnat_ge_to_ext` | hnat_nf_hook.c | 686 | ge→ext pingpong |
| `hnat_init_debugfs` | hnat_debugfs.c | 3097 | DebugFS 初始化 |
| `entry_detail` | hnat_debugfs.c | 355 | 单条目详细输出 |
| `hnat_get_ppe_hash` | hnat_debugfs.c | 2706 | 软件哈希计算 |
| `read_mib` | hnat_debugfs.c | 963 | MIB 硬件读取 |
| `hnat_dsa_fill_stag` | hnat_stag.c | 22 | DSA STAG 填充 |
| `hnat_dsa_get_port` | hnat_stag.c | 9 | DSA 端口获取 |
| `hnat_mcast_enable` | hnat_mcast.c | 281 | 组播表初始化 |
| `hnat_mcast_table_update` | hnat_mcast.c | 113 | 组播表更新 |
| `entry_delete_by_mac` | hnat.c | 242 | 按 MAC 删除条目 |
| `foe_clear_all_bind_entries` | hnat_nf_hook.c | 308 | 清除所有 BIND 条目 |
| `hnat_write_cache_line` | (extern) | - | 写 PPE 缓存行 |

---

---

## 11. 已知缺陷与陷阱

> 来源：精读-HNAT深度.md 第 10 节「值得注意的发现」，部分条目已通过源码逐行验证。

### 11.1 组播加速完整流程 (hnat_mcast.c, 354 行)

> 来源：精读-HNAT深度.md 第 7 节「hnat_mcast.c 组播加速」，两个 bug 已通过源码逐行验证确认。

#### 11.1.1 组播表结构

最大 64 个组播组（MAX_MCAST_ENTRY=64，V1.1 为 16）：

```c
struct ppe_mcast_group {
    u32 mac_hi;   // 组播 MAC 高 32 位
    u16 mac_lo;   // 组播 MAC 低 16 位（01:00 或 33:33）
    u16 vid;      // VLAN ID
    u8 mc_port;   // 转发端口掩码（1=PDMA, 2=GDMA1, 4=GDMA2）
    u8 eif;       // 以太网接口计数
    u8 oif;       // 其他接口（WiFi）计数
    bool valid;
};
```

#### 11.1.2 MAC 地址生成

```c
// IPv4 组播：mac_lo=0x0100, mac_hi=swab32((ip4 & 0xfffffe00) + 0x5e)
//   即 01:00:5e:xx:xx:xx
// IPv6 组播：mac_lo=0x3333, mac_hi=swab32(ip6.s6_addr32[3])
//   即 33:33:xx:xx:xx:xx
```

#### 11.1.3 IGMP snooping 集成

通过 netlink RTMGRP_MDB 监听桥接组播数据库（MDB）变化：

1. `hnat_mcast_netlink_open()`：创建 NETLINK_ROUTE socket，绑定 RTMGRP_MDB 组
2. `hnat_mcast_nlmsg_rcv()`：数据就绪回调，调度 workqueue
3. `hnat_mcast_nlmsg_handler()`：解析 RTM_NEWMDB / RTM_DELMDB 消息
4. `hnat_mcast_table_update()`：更新组播组表

#### 11.1.4 组播转发决策

```
hnat_mcast_table_update():
  RTM_NEWMDB:
    IS_LAN/IS_WAN → eif++
    其他 → oif++
  RTM_DELMDB:
    IS_LAN/IS_WAN → eif--
    其他 → oif--

  转发端口决策：
    eif && oif → mc_port = CPU + GDMA1（有线 + WiFi 双通道）
    only oif   → mc_port = CPU（仅 WiFi 卸载路径）
    only eif   → mc_port = GDMA1（仅有线转发）
    eif==0 && oif==0 → 清除表项
```

#### 11.1.5 PPE 组播寄存器配置

`set_hnat_mtbl()` 分两段写入：
- index < 0x10：`PPE_MCAST_H_0 + index*8` / `PPE_MCAST_L_0 + index*8`
- index >= 0x10：`fe_base + PPE_MCAST_H_10 + (index-0x10)*8`

PPE 组播端口映射（`hnat_mcast_enable()`）：
- MC_P0_PPSE=0 → PDMA（CPU）
- MC_P1_PPSE=1 → GMAC1
- MC_P2_PPSE=2 → GMAC2
- MC_P3_PPSE=5 → QDMA

#### 11.1.6 V1.3 组播时间戳检查

`hnat_mcast_check_timestamp()` 每 10 秒遍历所有静态（sta=1）组播表项，比较 `m_timestamp` 与当前 `foe_timestamp`，差值超过 20 则删除表项。

#### 11.1.7 已知 Bug ①：逻辑或错误 (hnat_mcast.c:160)

```c
group->mc_port = (MCAST_TO_PDMA || MCAST_TO_GDMA1);
// BUG: 使用了逻辑或 || 而非按位或 |
// MCAST_TO_PDMA = (0x1 << 0) = 1, MCAST_TO_GDMA1 = (0x1 << 1) = 2
// (1 || 2) 在 C 语言中返回 1，而非 3 (1|2)
// 导致 eth+wifi 同时在组播组时，mc_port 只含 bit0（仅 CPU），不会转发到 GDMA1
// 触发条件：组播加速启用 (MCAST_TB_EN=1)，当前各平台 mcast=false 故未触发
// 正确写法：group->mc_port = (MCAST_TO_PDMA | MCAST_TO_GDMA1);
```

#### 11.1.8 已知 Bug ②：写寄存器错误 (hnat_mcast.c:98)

```c
// index >= 0x10 分支（第 17-64 个组播表项）：
writel(mcast_h.u.value, reg)  // 第 98 行
// BUG: 应该是 writel(mcast_l.addr, reg)
// 对比 index < 0x10 分支第 92 行正确写的是 mcast_l.addr
// 导致第 17-64 个组播表项的 MAC 地址寄存器（PPE_MCAST_L_10）被覆写为 H 值
// 触发条件：组播表项超过 16 个（MAX_MCAST_ENTRY=64）时 index≥16 的分支才被执行
```

### 11.2 V3 compatible 匹配陷阱

`compatible = "mediatek,mtk-hnat"` 匹配 hnat_data_v3（V1.3），而非 hnat_data_v5（V3）。**MT7988 必须使用 `compatible = "mediatek,mtk-hnat_v5"`** 才能获得 V3 特性（3 PPE、128B 表项、per_flow_accounting 等）。

### 11.3 PPE_MCAST_H_E 寄存器偏移重复 — 确认无实际影响

hnat.h:81 `PPE_MCAST_H_E = 0xE0` 与 `PPE_MCAST_H_A(0xE0)` 值相同，应有误（
按正常顺序 H_E 应为 0x100）。但代码中全部通过 `PPE_MCAST_H_0 + index*8` 方式访问寄存器，不使用 PPE_MCAST_H_E 宏，因此无实际影响。

### 11.4 组播加速默认未启用

所有 5 个平台数据变体的 mcast 字段都是 false。需手动 `cr_set_field(PPE_GLO_CFG, MCAST_TB_EN, 1)` 启用。

### 11.5 FOE 表大小自适应降级

hnat_start 从 TABLE_32K 开始尝试 DMA 分配，失败则减半重试。内存不足时可能只有 4K 条目，影响加速容量。

### 11.6 do_hnat_cpu_to_ge VID 硬编码

`(1234 & VLAN_VID_MASK)` 硬编码 VID=1234，配合 `if (index == 1234) dev = ppd_dev` 实现 CPU→PPD 特殊转发路径。

### 11.7 V3 新增 TOPS 字段

V3 表项末尾新增 tport_id(4bit)、tops_entry(6bit)、cdrt_id(8bit)，用于 TOPS（Traffic Offload Processor System）卸载路径选择。

### 11.8 两步写入防竞态

skb_to_hnat_info 采用两步写入策略：先写 bfib1 以外的所有字段（wmb 屏障），再写 bfib1（设置 state=BIND），防止硬件读到不一致数据。

### 11.9 entry_delete 的 memset 差异

entry_delete 用 memset 清零整个表项，foe_clear_all_bind_entries 设 state=INVALID 并更新 time_stamp。两种方式对硬件等效，但行为语义不同。

### 11.10 ppd_dev 全局变量

hnat_nf_hook.c:59 `extern struct net_device *ppd_dev` 是 TL-7DR7230 v2 特有修改，用于 CPU→PPD 特殊转发路径。

### 11.11 WHNAT hook 仅调整位置

WHNAT 模式不增加新 hook，只将 bridge hook 从 LOCAL_IN/LOCAL_OUT 调整为 PRE_ROUTING/POST_ROUTING。

---

## 12. 编译与运行时影响分析

> 来源：精读-HNAT深度.md 第 8 节「编译/运行时影响分析」

### 12.1 编译依赖

- 必须启用 `CONFIG_NET_MEDIATEK_HNAT`，产出 `mtkhnat.ko`（`mtkhnat-objs := hnat.o hnat_nf_hook.o hnat_debugfs.o hnat_mcast.o`）
- `CONFIG_MEDIATEK_NETSYS_V3` 定义后启用 V3 特性：3 PPE、128B 表项、IPv6 HNAPT、MAP-E/MAP-T、tport_id/tops_entry/cdrt_id
- `CONFIG_NET_DSA_MT7530` 启用 DSA STAG 支持，额外编译 `hnat_stag.o`
- 依赖 `mtk_eth_soc.h` 中的 mtk_mac/MTK_GMACx_ID 等定义
- 依赖 `mtk_eth_reset.h` 中的 MTK_FE_RESET_NAT_DONE 事件

### 12.2 运行时内存

| 资源 | 公式 | 大小（单 PPE） | 3 PPE 合计 |
|------|------|---------------|-----------|
| FOE 表 | `32768 × sizeof(foe_entry)` | 32768 × 128 = **4 MB** | **12 MB** |
| MIB 表 | `32768 × sizeof(mib_entry)` | 32768 × 16 = **512 KB** | **1.5 MB** |
| acct 数组 | `32768 × sizeof(hnat_accounting)` | 32768 × 16 = **512 KB** | **1.5 MB** |

**内存自适应降级**：`hnat_start()` 从 TABLE_32K 开始尝试 DMA 分配，失败则减半重试（16K→8K→4K），内存不足时可能只有 4K 条目。

### 12.3 DTS 要求

需要的 DTS 属性（由 `hnat_probe()` 读取）：

| 属性 | 说明 | 本设备值 |
|------|------|---------|
| `compatible` | MT7988 必须为 `"mediatek,mtk-hnat_v5"` | `mtk-hnat_v5` |
| `mtketh-wan` | WAN 接口名 | `"wan"`（v1.dts 从默认 `"eth1"` 覆盖） |
| `mtketh-lan` | LAN 接口名 | `"lan"` |
| `mtketh-lan2` | LAN2 接口名 | `"eth2"` |
| `mtketh-ppd` | PPD 接口名 | 未提供（默认 NULL） |
| `mtketh-max-gmac` | GMAC 数量 | `<3>` |
| `mtketh-ppe-num` | PPE 数量 | `<3>` |
| `ext-devices` | 外部设备列表 | 可选 |
| `ext-devices-prefix` | 外部设备前缀 | `"usb","wwan","rmnet","eth3","eth4","phy"` |
| `reg` | Frame Engine 寄存器地址范围 | `<0 0x15100000 0 0x80000>` |

DTS 由补丁 `9991-dsa-hnat.patch` 注入 `mt7988a.dtsi`，`mtketh-wan` 默认为 `"eth1"`。设备层 dts 必须根据实际 WAN 接口名覆盖此值：v1.dts 第 56-58 行 `&hnat { mtketh-wan = "wan"; }` 将 WAN 识别前缀从 `"eth1"` 改为 `"wan"`（匹配 gmac1 的 `openwrt,netdev-name = "wan"`）。若不覆盖，`IS_WAN` 宏（`hnat.h:1171`，前缀匹配 `strncmp(dev->name, hnat_priv->wan, strlen(hnat_priv->wan))`）无法匹配实际接口名，WAN 流量全部回退 CPU 软件转发。

### 12.4 TL-7DR7230 v2 特有修改

hnat_nf_hook.c 文件头有 rz 修改标记（v7.0 HNAT PPD NULL pointer fix）：

| 修改点 | 位置 | 说明 |
|--------|------|------|
| `ppd_dev_setting()` | 第 353-403 行 | br-lan 未建立时遍历桥接子接口和 eth2/eth1/eth0 设置 g_ppdev |
| `get_dev_from_index()` | - | `if (index == 1234) dev = ppd_dev` 特殊处理 |
| `do_hnat_mape_w2l_fast()` | - | 增加 g_ppdev NULL 检查 |
| `extern struct net_device *ppd_dev` | hnat_nf_hook.c:59 | 全局变量声明，用于 CPU→PPD 特殊转发路径 |

---

> **文档版本**: v9.3-merged-20260630-v2
> **合并来源**: v9.2-04（1430行）原版为基础，合并以下来源的独有内容：
> - 精读-HNAT深度.md：hnat_desc headroom V1/V2/V3 三版本差异（2.10）、组播完整流程（11.1）、CPU Reason 码（8.6）、VPN/隧道处理（4.9）、Roaming 支持（5.5）、编译/运行时影响（12）、11 缺陷发现
> - 旧05-HNAT与PPE.md：编译与版本体系（0）、PPE 选择机制（1.9）、PPE2 空转分析（1.10）、WHNAT 两阶段绑定时序（4.6）、IS_WHNAT 陷阱（4.7）、EXPORT_SYMBOL 接口（4.8）、SER 排障（9.8）、外部设备排障（9.9）
> - 深读-HNAT-WHNAT模式.md：FROM_WED 标记机制（3.9）、act_dp 位布局（4.6）、SER 三路径清除（9.8）
> **源码验证**: 组播 bug（11.1.7/11.1.8）逐行确认、wcid 16bit 全链路验证排除、PPE_MCAST_H_E 无实际影响确认
> **覆盖文件**: hnat.h, hnat_nf_hook.c, hnat_debugfs.c, hnat.c, hnat_mcast.c, hnat_stag.c, nf_hnat_mtk.h
> **代码行数**: 约 13,500 行

---

## 13. Fullcone NAT 与 HNAT 耦合

> 来源：旧研究12-加速-fullcone-NAT与turboacc.md（505行）。fullcone NAT 通过内核 682 补丁实现，与 HNAT FOE entry 编程、PPE 绑定、WHNAT/WED 数据路径存在耦合。

### 13.1 内核 fullcone 机制（682 补丁）

补丁 `target/linux/generic/pending-6.6/682-add-bcm-fullconenat-support.patch` 在 `nf_nat_masquerade_ipv4()` 中实现基于 conntrack expectation 的 full cone NAT。核心机制：

1. 新增 `nf_conntrack_nat_mode` sysctl（`/proc/sys/net/netfilter/nf_conntrack_nat_mode`），默认 `1`（启用 fullcone），写入 `0` 退化为普通 cone NAT
2. 对无 ALG helper 的 UDP 连接，通过 `find_fullcone_exp()` 查找已存在的 expectation 映射，保持端口奇偶性（RFC 4787）
3. 给连接挂 `BCM-NAT` helper，`bcm_nat_expect()` 处理后续 incoming 连接的 DNAT 映射
4. 扩展 `xt_MASQUERADE` 让 iptables 的 MASQUERADE target 复用同一套 fullcone 逻辑

**注意**：这不是在 nf_tables 层新增 `fullcone` 表达式。用户空间 firewall4 的 `fullcone` 规则依赖 `nft_try_fullcone()` 运行时探测（`nft -c`），若内核不支持则回退到普通 `masquerade`，此时 fullcone 完全由 682 补丁的 conntrack 机制驱动。

### 13.2 对 HNAT FOE entry 的影响

HNAT 在 post-NAT 路径中从 skb 头部直接提取 IP/端口填充 FOE entry（`hnat_nf_hook.c`）：

```c
entry.ipv4_hnapt.new_sip   = ntohl(iph->saddr);
entry.ipv4_hnapt.new_dip   = ntohl(iph->daddr);
entry.ipv4_hnapt.new_sport = ntohs(pptr->src);
entry.ipv4_hnapt.new_dport = ntohs(pptr->dst);
```

**耦合点**：HNAT 填入 PPE 的 NAT 后地址端口必须与 conntrack 层一致。fullcone 通过 permanent expectation 固定映射，确保 conntrack 选择的公网端口与 skb 头部一致，PPE entry 不会编程错误。

**与 bind rate 的交互**：HNAT 只在 `HIT_UNBIND_RATE_REACH` 时绑定 flow。fullcone 使用 permanent expectation 延长 conntrack 生命周期，可能影响 HNAT entry 的老化与刷新节奏。`fastpath_mh_eth_hnat_bind_rate`（turboacc 配置，默认 30）调节绑定速率，对 fullcone 产生的大量 UDP 期望条目影响明显。

### 13.3 firewall4 双加速冲突

firewall4 自身的 `flow offload`（nftables flowtable）会使用 `nf_flow_table` 硬件卸载接口，与 MTK HNAT 在 `pre_routing`、`post_routing`、`forward` 等 hook 点可能冲突。仓库通过补丁 `002-forbid-using-flow-offload.patch` 删除 `flags offload` 和 `resolve_offload_devices()`，将加速完全交由 HNAT 驱动。

### 13.4 turboacc 配置联动

`luci-app-turboacc-mtk` 的 init 脚本（`/etc/init.d/turboacc`）管理 fullcone 与 HNAT 联动：

```
echo $fullcone > /proc/sys/net/netfilter/nf_conntrack_nat_mode  # fullcone 开关
echo 1 > /sys/kernel/debug/hnat/hook_toggle                      # HNAT hook 使能
echo "7 $bind_rate" > /sys/kernel/debug/hnat/hnat_setting        # 绑定速率
```

**重要行为**：
- `stop_service` 会 `ifconfig rai0/ra0 down`（重建 WED DMA 路径），restart 后 WiFi 不自动恢复
- `reload` 路径（LuCI 配置变更触发）不经过 stop_service，不会踢 WiFi
- 首次启动时 `uci-defaults/turboacc` 自动检测 `mtkhnat.ko` 并设置 `fastpath=mediatek_hnat`、`fullcone=1`
