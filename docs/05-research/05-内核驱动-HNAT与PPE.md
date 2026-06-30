# MTK HNAT与PPE硬件加速研究记录

> **研究目标**：整理 MT7988D（TL-7DR7230 v2）上 HNAT（Hardware NAT）和 WHNAT（WiFi HNAT）的完整架构，包括 PPE 引擎分派机制、FOE 表项结构、数据路径、接口约定、调试接口与常见故障排查。HNAT 与 WED/WiFi 深度耦合，很多"吞吐低""NAT 不通""flow offload 不生效""虚拟接口异常"问题最终都与 HNAT 表项和接口注册有关。

> **版本：V2（2026-06-30 重组）** — 按仓库代码路径重新分块，合并 `tmp/ai-sessions/` 精读/深读笔记。上一版本：V1（原 03-14 旧编号文档）。
> **阅读前提**：本仓库使用 MTK 闭源 `mt_wifi7` + `WARP` + `WHNAT` 插件，HNAT 驱动为 `kmod-mediatek_hnat`（源码目录 `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/`）。平台为 `CONFIG_MEDIATEK_NETSYS_V3`，对应 HNAT V3。

---

## 1. 驱动文件全景

### 1.1 文件列表与职责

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
| `Makefile` | 5 | `mtkhnat-objs := hnat.o hnat_nf_hook.o hnat_debugfs.o hnat_mcast.o` |

### 1.2 编译与版本体系

**编译条件**：`CONFIG_NET_MEDIATEK_HNAT`。`hnat_stag.o` 额外需要 `CONFIG_NET_DSA_MT7530`。

**版本宏体系**：

| 宏 | 对应芯片 | MAX_PPE_NUM | 表项大小 | whnat |
|----|----------|-------------|----------|-------|
| `CONFIG_MEDIATEK_NETSYS_V3` | MT7988（本仓） | 3 | 128 B | true |
| `CONFIG_MEDIATEK_NETSYS_V2` | MT7981/MT7986 | 2 | 96 B | true |
| 无上述宏 | MT7621/MT7622/MT7629 | 1 | 80 B | false |

**平台数据（hnat.c:984-1022）**：

| 变体 | compatible | 版本 | whnat | per_flow_accounting | num_of_sch |
|------|-----------|------|-------|---------------------|------------|
| hnat_data_v5 | `mtk-hnat_v5` | V3 | true | true | 4 |

MT7988（TL-7DR7230 v2）使用 `mediatek,mtk-hnat_v5`。

### 1.3 DTS 配置

相关补丁：`target/linux/mediatek/patches-6.6/9991-dsa-hnat.patch`，注入节点到 `mt7988a.dtsi`：

```dts
hnat: hnat@15000000 {
    compatible = "mediatek,mtk-hnat_v5";
    reg = <0 0x15100000 0 0x80000>;
    resets = <&ethsys 0>;
    reset-names = "mtketh";
    mtketh-wan = "eth1";
    mtketh-lan = "lan";
    mtketh-lan2 = "eth2";
    mtketh-max-gmac = <3>;
    mtketh-ppe-num = <3>;
    ext-devices-prefix = "usb","wwan","rmnet","eth3","eth4","phy";
};
```

`hnat_probe()` 读取的 DTS 属性：

| 属性 | 当前值 | 说明 |
|------|--------|------|
| `mtketh-wan` | `"eth1"` | WAN 接口名 |
| `mtketh-lan` | `"lan"` | LAN 接口名 |
| `mtketh-lan2` | `"eth2"` | LAN2 接口名 |
| `mtketh-ppd` | **未提供（走默认 NULL）** | PPD 接口名（已知潜在坑：缺失可能触发 NULL 指针路径，驱动侧已加 NULL 检查） |
| `mtketh-max-gmac` | `<3>` | GMAC 数量 |
| `mtketh-ppe-num` | `<3>` | PPE 数量 |
| `ext-devices-prefix` | `"usb","wwan","rmnet","eth3","eth4","phy"` | 外部设备前缀（仅用于 USB/WWAN/额外以太网，不含 WiFi） |

> **注意**：设备层 dts（v2.dts / v1.dts / common.dtsi）不应也不需要修改 hnat 节点，全部交给 SoC dtsi + 9991 补丁。

### 1.4 关键配置宏

- `DEF_ETRY_NUM` = 32768（默认 FOE 表项数）
- `HASH_SEED_KEY` = 0x12345678
- `HNAT_EXCEPTION_TAG` = 0x99（skb->mark 阻止加速）
- `MAX_EXT_DEVS` = 63
- `MAX_IF_NUM` = 64
- `MAX_PPE_NUM` = 3（V3）

---

## 2. PPE 引擎与 FOE 表

### 2.1 PPE 硬件参数（MT7988 / HNAT V3）

| 参数 | 值/说明 |
|------|---------|
| PPE 数量 | 3 个，基址 `fe_base + 0x2200 / 0x2600 / 0x2E00` |
| FOE 表项数 | 默认 32K（`DEF_ETRY_NUM = 32768`） |
| V3 表项大小 | 128 字节（`ENTRY_128B`） |
| 支持的封装 | IPv4 NAT/NAPT、IPv6 路由/NAT、DS-Lite、MAP-E、6RD、PPPoE、VLAN |

PPE 基地址初始化（`hnat.c:849-856`）：

```c
hnat_priv->ppe_base[0] = hnat_priv->fe_base + 0x2200;
if (CFG_PPE_NUM > 1)
    hnat_priv->ppe_base[1] = hnat_priv->fe_base + 0x2600;
if (CFG_PPE_NUM > 2)
    hnat_priv->ppe_base[2] = hnat_priv->fe_base + 0x2e00;
```

单 PPE 表占 4 MiB（32768 × 128 B），3 个 PPE 最坏占用 12 MiB SRAM。DMA 分配失败时表项数减半重试（32K→16K→8K→…→1K）。

### 2.2 PPE 选择机制：入口 GMAC → 固定 PPE

PPE 引擎的选择是**入口 GMAC → 固定 PPE** 的 1:1 硬绑定，软硬件两处一致写死，没有 hash、没有轮询、没有运行时开关。

**软件侧裁决**（`nf_hnat_mtk.h:116-121`）：

```c
#define skb_hnat_ppe2(skb)  ((skb_hnat_sport(skb) == NR_GMAC3_PORT) && (CFG_PPE_NUM >= 3))
#define skb_hnat_ppe1(skb)  ((skb_hnat_sport(skb) == NR_GMAC2_PORT) && (CFG_PPE_NUM >= 2))
#define skb_hnat_ppe(skb)   (skb_hnat_ppe2(skb) ? 2 : (skb_hnat_ppe1(skb) ? 1 : 0))
```

- `skb_hnat_ppe(skb)` 是唯一裁决：入口源端口 `sport==NR_GMAC3_PORT(15)` 且 PPE 数≥3 → **2**；`==NR_GMAC2_PORT(2)` 且≥2 → **1**；其他一切 → **0**（兜底）。
- `sport` 来自硬件 RX 描述符，即 PSE 上报的入口端口号。
- 该宏作为 FOE 表第一维下标用于所有绑定/读取处。

**硬件侧配置**（`hnat.c:179-216 set_gmac_ppe_fwd()`）：

| 驱动端口常量 | GDM 寄存器 | FRC 位 | → PPE |
|-------------|-----------|--------|-------|
| `NR_GMAC1_PORT`(1) | `GDMA1_FWD_CFG` | `BITS_GDM_ALL_FRC_P_PPE`(NR_PPE0_PORT=3) | **PPE0** |
| `NR_GMAC2_PORT`(2) | `GDMA2_FWD_CFG` | `BITS_GDM_ALL_FRC_P_PPE1`(NR_PPE1_PORT=4) | **PPE1** |
| `NR_GMAC3_PORT`(15) | `GDMA3_FWD_CFG` | `BITS_GDM_ALL_FRC_P_PPE2`(NR_PPE2_PORT=0xC) | **PPE2** |

软硬件两处映射完全一致：GDMA(n) ↔ PPE(n-1)。

### 2.3 PPE ↔ GMAC/端口映射（TL-7DR7230 v2）

| DT 节点 | 驱动 ID | GDM | PPE | 本设备接什么 | 是否在用 |
|---------|---------|-----|-----|-------------|----------|
| `gmac0`(mac@0) | MTK_GMAC1_ID=0 | GDMA1 | **PPE0** | 内置交换机 CPU 口，下挂 LAN1-4 | ✅ |
| `gmac1`(mac@1) | MTK_GMAC2_ID=1 | GDMA2 | **PPE1** | 内置 2.5G PHY，netdev 名 `wan` | ✅ |
| `gmac2`(mac@2) | MTK_GMAC3_ID=2 | GDMA3 | **PPE2** | SFP/10G usxgmii，DT disabled | ❌ |

**WiFi/WED 走哪个 PPE**：WED（WiFi 直连 DMA）的 sport 被软件改写成 WDMA 口（`NR_WDMA0/1/2_PORT`=8/9/13），`skb_hnat_ppe()` 走兜底 → **所有 WiFi offload 流量绑到 PPE0**。

### 2.4 FOE 表项结构

#### 2.4.1 表项大小（按 NETSYS 版本）

| HNAT 版本 | 表项大小 | 寄存器值 | 宏 |
|-----------|----------|----------|-----|
| V1 | 80 B | 1 | `ENTRY_80B` |
| V2 | 96 B | 1 | `ENTRY_96B` |
| V3（本仓） | **128 B** | 0 | `ENTRY_128B` |

#### 2.4.2 V3 IPv4 HNAPT 全 128 字节布局

| 字节偏移 | 字段 | 大小 | 含义 |
|---------|------|------|------|
| 0-3 | `info_blk1`（bfib1/udib1） | 4 B | 公共头：state、pkt_type、timestamp、vlan_layer 等 |
| 4-7 | `sip` | 4 B | 原始源 IP |
| 8-11 | `dip` | 4 B | 原始目的 IP |
| 12-13 | `dport` | 2 B | 原始目的端口 |
| 14-15 | `sport` | 2 B | 原始源端口 |
| 16-19 | `info_blk2`（iblk2） | 4 B | dp(4bit)、qid(7bit)、dscp(8bit)、winfoi、rxid 等 |
| 20-23 | `new_sip` | 4 B | NAT 后新源 IP |
| 24-27 | `new_dip` | 4 B | NAT 后新目的 IP |
| 28-31 | `new_dport`+`new_sport` | 4 B | NAT 后端口 |
| 40-43 | `act_dp` | 1 B | UDF：bits[6:0]=ifindex, bit[7]=PRE_FILLED |
| 44-47 | `vlan1`+`etype` | 4 B | VLAN tag + ethertype |
| 48-55 | `dmac_hi`+`dmac_lo` | 6 B | 目的 MAC |
| 56-63 | `smac_hi`+`smac_lo` | 6 B | 源 MAC |
| 60-61 | `pppoe_id` | 2 B | PPPoE session ID |
| 68-71 | **`winfo`** | 4 B | wcid(16) + bssid(8) + resv(8) |
| 72-75 | **`winfo_pao`** | 4 B | usr_info(16) + tid(4) + rate flags(5) + resv(7) |
| 76-79 | `cdrt_id`/`tops_entry`/`tport_id` | 4 B | V3 新增 |

#### 2.4.3 info_blk1 位定义（V3 共用）

**BIND 状态（bfib1）**：

| bit | 字段 | 含义 |
|-----|------|------|
| [7:0] | time_stamp | 8 bit 时间戳（aging 用） |
| [11:8] | sp | source PSE port |
| [13] | ka | keep alive 标志 |
| [16:14] | vlan_layer | VLAN 层数 0-2 |
| [17] | psn | egress PPPoE session |
| [18] | vpm | VLAN ethertype 模式 |
| [21] | rmt | remove tunnel IP header |
| [22] | ttl | TTL decrement |
| [27:23] | pkt_type | 5 bit：IPV4_HNAPT=0 … IPV6_HNAT=11 |
| [29:28] | state | 2 bit：INVALID=0/UNBIND=1/BIND=2/FIN=3 |
| [30] | udp | 0=TCP, 1=UDP |
| [31] | sta | static entry |

#### 2.4.4 info_blk2 位定义

| bit | 字段 | 含义 |
|-----|------|------|
| [6:0] | qid | QoS 队列 ID |
| [12:9] | dp | 目标 PSE 端口（destination port） |
| [15] | mibf | MIB counter 开关 |
| [18:17] | rxid | WiFi Ring idx |
| [19] | winfoi | WiFi HNAT 支持使能 |
| [23:20] | port_ag | port account group |
| [31:24] | dscp | DSCP 值 |

#### 2.4.5 条目类型（pkt_type 编码）

```c
IPV4_HNAPT = 0,     // IPv4 NAT + Port（最常用）
IPV4_HNAT  = 1,     // IPv4 1:1 NAT
IPV4_DSLITE = 3,    // DS-Lite 隧道
IPV6_3T_ROUTE = 4,  // IPv6 3元组路由
IPV6_5T_ROUTE = 5,  // IPv6 5元组路由
IPV6_6RD = 7,       // 6RD 隧道
IPV4_MAP_T = 8,     // MAP-T
IPV4_MAP_E = 9,     // MAP-E
IPV6_HNAPT = 10,    // IPv6 NAPT（V3 独有）
IPV6_HNAT  = 11,    // IPv6 1:1 NAT（V3 独有）
```

#### 2.4.6 PSE 端口号

| 宏名 | 值 | 说明 |
|------|---|------|
| NR_PDMA_PORT | 0 | CPU PDMA |
| NR_GMAC1_PORT | 1 | GMAC1 |
| NR_GMAC2_PORT | 2 | GMAC2 |
| NR_PPE0_PORT | 3 | PPE0 |
| NR_PPE1_PORT | 4 | PPE1 |
| NR_QDMA_PORT | 5 | QDMA |
| NR_DISCARD | 7 | 丢弃 |
| NR_WDMA0_PORT | 8 | WDMA0 |
| NR_WDMA1_PORT | 9 | WDMA1 |
| NR_WDMA2_PORT | 13 | WDMA2 |
| NR_PPE2_PORT | 0xC | PPE2 |
| NR_GMAC3_PORT | 15 | GMAC3 |

#### 2.4.7 hnat_winfo（WiFi 直通元数据，V3）

```c
struct hnat_winfo {
    u32 wcid  : 16;   // WiFi wtable 索引（决定发给哪个 STA）
    u32 bssid : 8;    // BSS 索引（决定从哪个 VAP 发出）
    u32 resv  : 8;
};

struct hnat_winfo_pao {
    u32 usr_info     : 16;
    u32 tid          : 4;   // Traffic ID（0-15）
    u32 is_fixedrate : 1;
    u32 is_prior     : 1;
    u32 is_sp        : 1;
    u32 hf           : 1;
    u32 amsdu        : 1;
    u32 resv         : 7;
};
```

> V2 版本：`wcid` 10 bit, `bssid` 6 bit。V3 扩展 wcid 到 16 bit（支持 65535 STA）。

#### 2.4.8 Hash 计算（V3 实现）

```c
// IPv4: hv1=(sport<<16)|dport, hv2=dip, hv3=sip
// IPv6: hv1=sip3^dip3^((sport<<16)|dport), hv2=sip2^dip2^dip0, hv3=sip1^dip1^sip0
hash = (hv1 & hv2) | ((~hv1) & hv3);
hash = (hash >> 24) | ((hash & 0xffffff) << 8);
hash ^= hv1 ^ hv2 ^ hv3;
hash ^= hash >> 16;
hash <<= 2;   // 每个 hash 桶 4 条目（4-way set associative）
hash &= hnat_priv->foe_etry_num - 1;
```

### 2.5 表项生命周期

```c
enum FoeEntryState { INVALID = 0, UNBIND = 1, BIND = 2, FIN = 3 };
```

```
INVALID(0) ──首包命中未绑定表项──→ UNBIND(1)
  POSTROUTING hook                  │
  skb_to_hnat_info 写五元组         │ 反向流量经过且 pps ≥ BIND_RATE（默认 30 pps）
                                   ▼
                              BIND(2) ──── keepalive 命中刷新 ────→ (保持 BIND)
                                   │
                        TCP FIN/RST │
                        接口 down   │
                        MAC/VLAN 变 │
                                   ▼
                              FIN(3) ── 快速老化（FIN_DLTA=1）──→ INVALID/UNBIND
```

**关键参数**：

| 参数 | 默认值 | debugfs 调整方式 | 含义 |
|------|--------|-----------------|------|
| `BIND_RATE` | 30 pps | `echo 1 30 > hnat_setting` | UNBIND→BIND 速率阈值 |
| TCP bind lifetime | TCP_DLTA=7 | `echo 2 30 > hnat_setting` | TCP BIND 老化 |
| UDP bind lifetime | UDP_DLTA=12 | `echo 4 30 > hnat_setting` | UDP BIND 老化 |
| FIN lifetime | FIN_DLTA=1 | `echo 3 1 > hnat_setting` | FIN 快速老化 |
| keepalive interval | KA_T=1 | `echo 5 5 > hnat_setting` | keep-alive 扫描周期 |

### 2.6 MIB 计数器

V3 表项自身不直接放 packets/bytes 计数，counter 走独立 MIB 表（每条 16 B）：

```c
struct mib_entry {
    u32 byt_cnt_l;     // bytes low 32
    u16 byt_cnt_h;     // bytes high 16（总 48 bit）
    u32 pkt_cnt_l;     // packets low 32
    u8  pkt_cnt_h;     // packets high 8（总 40 bit）
    u8  resv0;
    u32 resv1;
};
```

MIB 表 DMA 分配，`info_blk2.mibf=1` 才启用该条目计数。软件累加器 `struct hnat_accounting` 维护 64 bit packets/bytes。

---

## 3. HNAT 数据路径

### 3.1 关键硬件模块

| 模块 | 全称 | 作用 |
|------|------|------|
| **GDMA** | General DMA / GMAC DMA | 以太网口 RX/TX，将包送至 PPE 或从 PPE 取出 |
| **QDMA** | Queue DMA | CPU 路径的 TX 队列调度 |
| **PDMA** | Packet DMA | CPU 路径的 RX/TX |
| **PPE** | Packet Processing Engine | HNAT 核心，维护 FOE 转发表，做 NAT/NAPT/VLAN/PPPoE 修改 |
| **WDMA** | WiFi DMA | PPE 与 WED 之间的 DMA 通道 |
| **WED** | WiFi Ethernet Dispatch | WiFi offload 引擎，把包直接映射到 WPDMA ring |
| **WHNAT** | WiFi HNAT | `mt_wifi7` 的插件，负责把 WiFi 接口注册到 HNAT |

### 3.2 有线数据路径

#### 下行（WAN/LAN → LAN/WAN）

```
GDMA (GE) ──→ PPE ──→ GDMA ──→ GE/DSA
```

1. GDMA 收到以太网包，根据 `GDMAx_FWD_CFG` 强制转发到所属 PPE。
2. PPE 查 FOE 表：
   - 命中 BIND：直接做 NAT/NAPT、改 MAC、封装 VLAN/PPPoE，按 `info_blk2.dp` 送目标 GDMA。
   - 未命中/需学习：上送 CPU（PDMA/QDMA），由 Netfilter 处理。

#### 上行

对称反向，PPE 查反向 FOE 表，命中后做反向 NAT、改目的 MAC/VLAN，转发到 GDMA 出端口。

### 3.3 WiFi 加速路径

#### WiFi RX 加速（STA → AP → WAN/LAN）

```
WiFi ──→ PCIe WPDMA RX ──→ WED ──→ WDMA ──→ PPE ──→ GDMA ──→ GE/DSA
```

1. WED 从 WPDMA RX 环读取帧，通过 WDMA 注入 PPE。
2. PPE 查找 FOE 表：
   - 命中 BIND：硬件 NAT 改写，按 `dp` 送目标 GMAC → 完全绕过 CPU。
   - UN_HIT / HIT_UNBIND_RATE_REACH：上 CPU。
3. CPU 路径：WARP `wifi_rx_tuple_add()` 填充 `FOE_MAGIC_WEDx` 到 skb headroom → `mtk_sw_nat_hook_rx()` 设 `sport=NR_WDMAx_PORT` → 协议栈 NF_PRE_ROUTING → 路由 → NF_POST_ROUTING 建表。

#### WiFi TX 加速（WAN/LAN → AP → STA）

```
GDMA ──→ PPE ──→ WDMA ──→ WED ──→ PCIe WPDMA TX ──→ WiFi
```

1. PPE 命中 BIND：`dp = NR_WDMA0/1/2_PORT`，硬件直接转发到 WDMA。
2. WED TX 根据 `winfo`（wcid/bssid）把帧送入 WPDMA TX 环，WiFi 芯片直接发给目标 STA。
3. 首包（UN_HIT）：上 CPU → POST_ROUTING 两阶段绑定（见第 4 节）。

### 3.4 FOE 表项创建流程

#### 3.4.1 有线路径（skb_to_hnat_info，693 行）

1. 从 `nf_conntrack` 获取原始/转换后五元组。
2. 从 `dst` / neighbor 获取下一跳 MAC。
3. 根据出接口类型填充 `info_blk2.dp`：GE 口 → `NR_GMACx_PORT`，WiFi/extdev → `NR_WDMAx_PORT`。
4. 处理 VLAN、PPPoE、DS-Lite、MAP-E、HQOS qid。
5. 两步写入硬件：
   - wmb() → 先写 bfib1 以外的所有字段
   - wmb() → 再写 bfib1（设置 BIND 状态）
   - dma_wmb() → 重置 MIB 统计

#### 3.4.2 CPU Reason 码

| 码值 | 宏名 | 含义 |
|------|------|------|
| 0x0D | UN_HIT | FOE 未命中 |
| 0x0E | HIT_UNBIND | 命中未绑定 |
| 0x0F | HIT_UNBIND_RATE_REACH | 命中未绑定且速率达标 |
| 0x10 | HIT_BIND_TCP_FIN | TCP FIN |
| 0x12 | HIT_BIND_WITH_VLAN_VIOLATION | VLAN 违规 |
| 0x15 | HIT_BIND_KEEPALIVE_DUP_OLD_HDR | Keep Alive 重复 |
| 0x16 | HIT_BIND_FORCE_TO_CPU | 强制到 CPU |
| 0x1C | HIT_BIND_EXCEED_MTU | 超过 MTU |

### 3.5 hnathw_init（PPE 硬件初始化完整序列）

`hnat_hw_init()`（`hnat.c:351-462`）执行以下步骤：

1. HASH 配置：`TB_ETRY_NUM`=TABLE_32K, `HASH_MODE`=1, `HASH_SEED`=0x12345678, `TB_ENTRY_SIZE`=0（128B）
2. SMA = `SMA_FWD_CPU_BUILD_ENTRY`（未命中上 CPU 建表）
3. 流类型使能（`PPE_FLOW_CFG`）：IPv4 NAT/NAPT/DSL/MAPE/MAPT + IPv6 3T/5T/6RD/NAT/NAPT
4. 老化配置：NTU_AGE=1, UNB_MNP=1000, UNB_DLTA=3, UDP_DLTA=12, TCP_DLTA=7, FIN_DLTA=1
5. Keep Alive：SCAN_MODE=2, KA_CFG=3, KA_T=1
6. 绑定速率：BIND_RATE=0x1E（30 pps）
7. PPE 全局使能：PPE_EN=1, PPE_DFT_CPORT=0, MCAST_TB_EN=1
8. V3 额外：SB_MED_FULL_DRP_EN=1, NEW_IPV4_ID_INC_EN=1, TSID_EN=1

### 3.6 NF Hook 注册

共注册 11 个 NF hook：

| # | hooknum | priority | 用途 |
|---|---------|----------|------|
| 1-2 | PRE_ROUTING | MANGLE-1 | conntrack 统计更新（IPv4/IPv6） |
| 3-4 | PRE_ROUTING | FIRST+1 | 入口学习/外部接口处理（IPv4/IPv6） |
| 5-6 | POST_ROUTING | LAST | FOE 表项绑定（IPv6/IPv4） |
| 7-8 | LOCAL_OUT | LAST | 本地发出（IPv4/IPv6） |
| 9-10 | BR_LOCAL_IN/BR_LOCAL_OUT | FIRST/LAST-1 | 桥接处理 |
| 11 | BR_PRE_ROUTING | FIRST+1 | HQOS magic tag |

WHNAT 模式下 `whnat_adjust_nf_hooks()` 将 bridge hook 从 LOCAL_IN/LOCAL_OUT 移到 PRE_ROUTING/POST_ROUTING/FORWARD。

### 3.7 NF POST_ROUTING 核心调度

`mtk_hnat_nf_post_routing()`（`hnat_nf_hook.c:3011-3108`）按 CPU reason 分发：

| reason | 处理 |
|--------|------|
| HIT_UNBIND_RATE_REACH | 已绑定→跳过；否则 get_nexthop + skb_to_hnat_info 创建表项 |
| HIT_BIND_KEEPALIVE_DUP_OLD_HDR | 更新 nf_conntrack 计数、DSCP、组播时间戳 |
| HIT_BIND_MULTICAST_TO_CPU | 组播到 CPU：若出 LAN/WAN 则丢弃（PPE 已转发） |

不加速的情况：XFRM（IPsec）策略、有 conntrack helper（FTP/SIP 等 ALG）、skb->mark=0x99（`HNAT_EXCEPTION_TAG`）。

### 3.8 VLAN/PPPoE/DS-Lite/MAP-E 处理

- **VLAN**：PPE 支持 0-2 层 VLAN tag（`vlan1`/`vlan2`），`bfib1.vlan_layer` 记录层数。VLAN 变更会清除相关表项。
- **PPPoE**：`pppoe_id` + `bfib1.psn`（egress 加 PPPoE session）。
- **DS-Lite**：IPV4_DSLITE 条目，`tunnel_sipv6[4]`/`tunnel_dipv6[4]`。
- **MAP-E**：V2/V3 支持，比 DS-Lite 多了 `new_sip/new_dip/new_sport/new_dport`。
- **6RD**：IPV6_6RD 条目，`tunnel_sipv4/tunnel_dipv4/hdr_chksum/ttl/dscp`。
- **464XLAT**：xlat_toggle 控制，维护 map46 链表（IPv4↔IPv6 映射）。

### 3.9 表项清除触发条件

| 函数 | 触发条件 | 范围 |
|------|----------|------|
| `foe_clear_all_bind_entries` | hnat_disable_hook / NETDEV_GOING_DOWN | 所有 PPE 所有表项 |
| `foe_clear_ethdev_bind_entries` | NETDEV_CHANGE（链路 down） | 特定 GMAC/DSA 端口 |
| `foe_clear_entry` | NETEVENT_NEIGH_UPDATE | 特定目的 IP |
| `entry_delete_by_mac` | roaming（RTM_NEWNEIGH） | 特定 MAC |

---

## 4. WHNAT 接口约定

### 4.1 WHNAT vs 普通 HNAT

**普通 HNAT**（`whnat=false`）：
- POST_ROUTING 中一次性填充 FOE 表项并直接 BIND。
- WiFi 接口作为外部设备，数据包走 CPU 路径。

**WHNAT**（`whnat=true`，本仓 MT7988 使用）：
- **两阶段绑定**：第一阶段 POST_ROUTING 预填充（设 `UDF_HNAT_PRE_FILLED` 但不 BIND），第二阶段 WiFi TX 路径 `mtk_sw_nat_hook_tx()` 填入 WiFi 元信息（wcid/bssid）后才 BIND。
- WiFi 接口通过 WED 硬件直接与 PPE 对接，WiFi 收发包绕过 CPU。
- FOE 表项包含 `hnat_winfo`（wcid/bssid）和 `hnat_winfo_pao`（V3：usr_info/tid/is_fixedrate/amsdu 等）。

### 4.2 函数指针导出（hnat.c:651-676）

HNAT 通过 `EXPORT_SYMBOL`（非 `_GPL`）导出 8 个函数指针供 WiFi 驱动和 WARP 调用：

| 全局指针 | 签名 | 调用方 | 用途 |
|----------|------|--------|------|
| `ra_sw_nat_hook_rx` | `int (*)(struct sk_buff *)` | mt_wifi7 `mt_data.c:485-506` | WiFi RX 进入协议栈前设置 hnat 元数据 |
| `ra_sw_nat_hook_tx` | `int (*)(struct sk_buff *, int gmac_no)` | WARP `warp_mtk.c:202` | WiFi TX 时完成 FOE 第二阶段绑定 |
| `ppe_dev_register_hook` | `void (*)(struct net_device *)` | WiFi 驱动 | WiFi 接口 up 时注册到 `wifi_hook_if[]` |
| `ppe_dev_unregister_hook` | `void (*)(struct net_device *)` | WiFi 驱动 | 接口 down 时注销 |
| `ra_sw_nat_clear_bind_entries` | `void (*)(void)` | WiFi SER 恢复 | 清除所有 PPE BIND 表项 |
| `hnat_get_wdma_tx_port` | `int (*)(u32 wdma_idx)` | WARP `warp_mt6988.c:540` | 获取 WDMA→PPE TX 端口 |
| `hnat_get_wdma_rx_port` | `int (*)(u32 wdma_idx)` | WARP `warp_mt6988.c:533` | 获取 WDMA RX 端口 |
| `hnat_set_wdma_pse_port_state` | `int (*)(u32, bool)` | WARP `warp_mtk.c:218` | SER 期间控制 WDMA PSE 端口状态 |

> **GPL 屏蔽约束**：此 8 个指针必须保持 `EXPORT_SYMBOL`（非 `_GPL`），否则闭源 `mt_wifi_cmn` / `mtk_warp` 加载时 modpost taint 会被拒绝。拉上游 patch 时优先核对。

### 4.3 IS_WHNAT 判据

```c
#define IS_WHNAT(dev)  ((hnat_priv->data->whnat &&
                         (get_wifi_hook_if_index_from_dev(dev) != 0)) ? 1 : 0)
```

两个条件必须同时满足：
1. `hnat_priv->data->whnat == true`（由 DTS compatible `mtk-hnat_v5` 决定）
2. 该 `net_device` 已在 `hnat_priv->wifi_hook_if[]` 数组中注册

注册途径：WiFi 接口 up 时 WiFi 驱动调用 `ppe_dev_register_hook()`；或 debugfs 手动 `echo "ra0 1" > whnat_interface`。

**关键陷阱**：未注册前 `IS_WHNAT()==false` 导致 `skb_to_hnat_info()` 把 entry 直接置 BIND（不走预填充分支），之后 WiFi TX hook 因 state 已 BIND 直接返回，WDMA 元数据永不写入 PPE。

### 4.4 WDMA 端口映射

| WDMA idx | RX PSE Port | TX PSE Port | 说明 |
|----------|-------------|-------------|------|
| 0 | NR_WDMA0_PORT (8) | NR_PPE0_PORT (3) | WiFi band 0 |
| 1 | NR_WDMA1_PORT (9) | NR_PPE0_PORT (3) | WiFi band 1 |
| 2 | NR_WDMA2_PORT (13) | NR_PPE0_PORT (3) | WiFi band 2 |

所有 WDMA TX 映射到 `NR_PPE0_PORT(3)`，意味着 PPE 硬件从任何 GMAC 收到的包都可以通过 PPE0 转发到任何 WDMA 端口。

### 4.5 两阶段绑定时序

```
阶段 A（POST_ROUTING, skb_to_hnat_info, hnat_nf_hook.c:1549-2242）：
  whnat = IS_WHNAT(dev)
  if (whnat && is_hnat_pre_filled(foe)) return 0  // 已预填充，等 WiFi TX 补齐
  填 5-tuple / smac / dmac / info_blk ...
  if (!whnat):
      state = BIND       // 普通 HNAT：直接 BIND
  else:
      act_dp |= UDF_HNAT_PRE_FILLED   // WHNAT：标预填充，不 BIND

阶段 B（WiFi TX, mtk_sw_nat_hook_tx, hnat_nf_hook.c:2244-2573）：
  spin_lock(&entry_lock)
  entry.winfo.bssid = skb_hnat_bss_id(skb)   // 填 WiFi 元信息
  entry.winfo.wcid  = skb_hnat_wc_id(skb)
  entry.iblk2.dp    = gmac_no               // WDMA 端口号
  entry.bfib1.ttl   = 1
  entry.bfib1.state = BIND                   // 正式 BIND
  act_dp &= ~UDF_HNAT_PRE_FILLED             // 清预填充标记
  wmb();
  memcpy(hw_entry, &entry, sizeof(...))      // 写回 PPE 硬件
  spin_unlock(&entry_lock)
```

### 4.6 已知风险

1. **NULL hook 风险**：`hnat_disable_hook()` 把指针置 NULL 不通知 WiFi，调用者未判空导致空指针解引用。
2. **接口热插拔残留**：`unregister` 不清 `ext_if[]` 条目只置 `dev=NULL`，再次 up 复用旧 entry。
3. **模块加载顺序**：HNAT probe 末尾才 `hnat_enable_hook()`；若 WiFi 已先 up，`ppe_dev_register_hook` 因 hook 为 NULL 而 no-op，必须 `iwpriv ra0 set hw_nat_register=1` 手动补注册。
4. **`IS_WHNAT` 误判**：最隐蔽的问题，定位线索 = `cat /proc/mtkhnat/foe_dump` 看 entry.winfo 是否全 0。

### 4.7 启动时序

```
HNAT (AUTOLOAD=20) probe → PPE 初始化 / NF hook / debugfs
   ↓
WARP (AUTOLOAD=60) 加载 WOCPU 固件，初始化 WED
   ↓
mt_wifi7 (AUTOLOAD=61-66) WHNAT 插件把 ra0/rai0/rax0 注册到 HNAT
   ↓
netifd / mtwifi-cfg 根据 UCI 生成 .dat，up 接口
```

风险：HNAT 尚未 ready 时 WHNAT 调 hook 会取到 NULL；WARP 加载失败时同理。本仓 AUTOLOAD 顺序（HNAT=20, WiFi 链最早=60）默认满足。

---

## 5. PPE2 空转分析

### 5.1 现象

LUCI turboacc 状态面板里 PPE0、PPE1 有绑定数，**PPE2 的绑定数恒为 `0/32768`**，从不被使用。

### 5.2 根因

PPE 引擎的选择是"入口 GMAC → 固定 PPE"的 1:1 硬绑定。PPE2 专门服务第三个 GMAC（DT `gmac2`/`mac@2`，SFP/10G usxgmii 路径），而 TL-7DR7230 v2 这条物理口**未引出、设备树里是 `disabled`**，没有任何报文从 GDMA3 进来，所以 PPE2 永远拿不到 flow。

本设备 NAT 流量只有两条入口：
- LAN 侧首包从 gmac0(GDMA1) 进 → PPE0
- WAN 侧首包从 gmac1(GDMA2) 进 → PPE1

GDMA3 虽被 `set_gmac_ppe_fwd(NR_GMAC3_PORT,1)` 配成"转发到 PPE2"，但 gmac2 物理未接、DT disabled，永远没有包从 GDMA3 进来。`skb_hnat_sport` 永不等于 15 → `skb_hnat_ppe()` 永不返回 2 → `foe_table_cpu[2]` 永不写入 → PPE2 绑定数恒 0。

### 5.3 PPE2 本身没问题

驱动按 `mtketh-ppe-num=<3>` 把 PPE2 完整初始化并使能了（基址 `+0x2E00`、`PPE_EN=1`、32768 项 FOE 表都就位），它只是"空转"。这是本设备只用 2 个 GMAC 的必然结果，**不是 bug，也不是 LUCI 限制**。

### 5.4 turboacc "Number of HNAT PPE" 下拉

`turboacc.js:234-240` 只列 1/2，默认 2——这是**不生效的摆设**：`/etc/init.d/turboacc` 从不读取 `fastpath_mh_eth_hnat_ppenum`，也没有任何改设备树的逻辑。真正的 PPE 数由 DT `mtketh-ppe-num=<3>` 在内核启动时定死。

### 5.5 实验性启用方案

**方案 A：把 WAN 从 PPE1 改绑到 PPE2（最低风险）**
- 改硬件：`set_gmac_ppe_fwd()` 中 `NR_GMAC2_PORT` 分支写 `BITS_GDM_ALL_FRC_P_PPE2`
- 改软件：`nf_hnat_mtk.h skb_hnat_ppe()` 令 `sport==NR_GMAC2_PORT → 2`
- 效果：WAN 流量改走 PPE2，PPE2 出现绑定；PPE1 转为空闲。

**方案 B：把 WiFi/WED 导到 PPE2（真正点亮 3 PPE，风险更高）**
- 在 `skb_hnat_ppe()` 增加"sport 为 WDMA 口→2"判定。
- 难点：WED 流量的硬件 PPE 归属由 WED/WDMA 自身配置决定，需同步改。

**方案 C：按 hash 三路负载分担（改动最大）**
- 把 `skb_hnat_ppe()` 改为 hash 分流，并改所有在用 GDM 的 FRC 配置。
- 风险：需 GDM 支持非 FRC 的 hash-to-PPE 模式，软硬件 hash 算法必须完全一致。

> **前提**：GMAC↔PPE 是硬绑定，软件 `skb_hnat_ppe()` 与硬件 `set_gmac_ppe_fwd()` **必须同步**，否则 entry 错乱、加速失效甚至卡死。所有改动必须实机刷机验证。

---

## 6. debugfs 与 proc 调试接口

### 6.1 debugfs 文件完整列表

挂载点：`/sys/kernel/debug/hnat/`（前提 debugfs 已挂载、`kmod-mediatek_hnat` 已加载）

| # | 文件名 | 权限 | 用途 |
|---|--------|------|------|
| 1-3 | `regdump{0,1,2}` | 0444 | PPE0/1/2 寄存器转储 |
| 4 | `all_entry` | 0444 | 所有 FOE 表项（全 PPE） |
| 5 | `external_interface` | 0444 | 外部接口列表 |
| 6 | `whnat_interface` | 读写 | WiFi hook 接口列表/注册/注销 |
| 7 | `cpu_reason` | 读写 | CPU reason 计数与跟踪 |
| 8 | `hnat_entry` | 读写 | 表项列表/查询（PPE0-2）/删除 |
| 9 | `hnat_stats` | 0444 | BIND/UNBIND/INVALID 计数 |
| 10 | `hnat_setting` | 读写 | PPE 寄存器转储/参数配置（多子命令） |
| 11 | `mcast_table` | 0444 | 组播表转储 |
| 12 | `hook_toggle` | 读写 | HNAT NF hook 总开关 |
| 13 | `mape_toggle` | 读写 | MAP-E/DS-Lite 切换 |
| 14 | `qos_toggle` | 读写 | QoS 模式切换 |
| 15 | `hnat_version` | 0444 | 软硬件版本 |
| 16 | `hnat_ppd_if` | 读写 | PPD 接口设置 |
| 17 | `static_entry` | 读写 | 静态表项注入 |
| 18 | `xlat_toggle` | 读写 | 464XLAT 开关 |
| 19 | `xlat_cfg` | 读写 | 464XLAT 配置 |

### 6.2 hnat_setting 子命令

格式：`echo [type] [option] > hnat_setting`

| type | 函数 | option | 说明 |
|------|------|--------|------|
| 0 | cr_set_usage | 0~7 | debug_level |
| 1 | binding_threshold | 0~65535 | BIND_RATE（PPE_BNDR） |
| 2 | tcp_bind_lifetime | 0~65535 | TCP 绑定寿命 |
| 3 | fin_bind_lifetime | 0~65535 | FIN 绑定寿命 |
| 4 | udp_bind_lifetime | 0~65535 | UDP 绑定寿命 |
| 5 | tcp_keep_alive | 0~255 | TCP Keep Alive |
| 6 | udp_keep_alive | 0~255 | UDP Keep Alive |
| 7 | nf_update_toggle | 0~1 | nf_conntrack 计数器更新 |
| 8 | ipv6_toggle | 0~1 | IPv6 加速 |
| 9 | guest_toggle | 0~1 | Guest WiFi 加速 |
| 10 | dscp_toggle | 0~1 | DSCP QoS |
| 11 | bind_rate_setting | 1~30 | 绑定速率（pps） |
| 12 | macvlan_support | 0~1 | MAC VLAN 支持 |

### 6.3 hnat_entry 子命令

格式：`echo [type] [option] > hnat_entry`

| type | 说明 |
|------|------|
| 1 | 设置跟踪状态（0=INVALID, 1=UNBIND, 2=BIND, 3=FIN） |
| 2 | 显示 PPE0 指定表项 |
| 3 | 删除 PPE0 指定表项（-1=清除全部） |
| 4/5 | 显示/删除 PPE1 表项 |
| 6/7 | 显示/删除 PPE2 表项 |

### 6.4 hnat_stats 输出示例

```
PPE_NUM=3
ALL_PPE0=32768
BIND_PPE0=123
ALL_PPE1=32768
BIND_PPE1=45
ALL_PPE2=32768
BIND_PPE2=0
```

### 6.5 常用命令

```bash
# 查看统计
cat /sys/kernel/debug/hnat/hnat_stats

# 查看所有绑定表项
cat /sys/kernel/debug/hnat/hnat_entry

# 设置 debug_level=7 查看详细原因
echo 0 7 > /sys/kernel/debug/hnat/cpu_reason
cat /sys/kernel/debug/hnat/cpu_reason

# 查看/删除单条表项（PPE0 index 123）
echo 2 123 > /sys/kernel/debug/hnat/hnat_entry   # show
echo 3 123 > /sys/kernel/debug/hnat/hnat_entry   # delete

# 清除所有表项
echo 3 -1 > /sys/kernel/debug/hnat/hnat_entry

# 调整绑定阈值（pps）
echo 1 30 > /sys/kernel/debug/hnat/hnat_setting

# 开关 macvlan 支持
echo 12 1 > /sys/kernel/debug/hnat/hnat_setting

# 查看已注册的 WiFi 接口
cat /sys/kernel/debug/hnat/whnat_interface

# 手动注册 WiFi 接口
echo "ra0 1" > /sys/kernel/debug/hnat/whnat_interface

# 开关 HNAT hook
echo 1 > /sys/kernel/debug/hnat/hook_toggle   # 启用
echo 0 > /sys/kernel/debug/hnat/hook_toggle   # 禁用

# 查看 HNAT 版本
cat /sys/kernel/debug/hnat/hnat_version
```

### 6.6 如何判断 HNAT 是否生效

1. **表项存在**：`cat hnat_entry` 能看到 `state=BIND` 且五元组正确。
2. **CPU reason 无异常**：`cat cpu_reason` 不应有大量 `FOE Un-hit` / `Hit unbind`。
3. **流量计数增长**：`hnat_entry` 输出中有 `bytes=...|packets=...`。
4. **CPU 占用低**：高速转发时 CPU 使用率应显著低于纯软件转发。

### 6.7 WARP proc 节点（WHNAT 补充调试）

| 路径 | 子节点 | 用途 |
|------|--------|------|
| `/proc/warp_ctrl/warp{0,1,2}/` | `wed` | TX_RING_BASIC(0) / TX_FREE_CNT(8) / RXBM(15) / SER(18) |
| 同上 | `ctrl` | `echo 0 0` 关 HW_TX_EN |
| 同上 | `cr` | 直读写 WED/WDMA/WiFi CR（误写可 panic） |
| 同上 | `stat` | 日志/SER 触发 |

---

## 7. 常见故障排查

### 7.1 加速不工作

| 症状 | 检查位置 | 原因 |
|------|----------|------|
| 表项数为 0 | `hnat_stats` | hook 未注册或 PPE 未使能 |
| 表项全 UNBIND | `hnat_entry` | 绑定速率未达 30 pps |
| reason=UN_HIT(0x0D) | `cpu_reason` | PPE 未命中，检查 HASH |
| reason=HIT_UNBIND_RATE_REACH 但不 BIND | skb_to_hnat_info 返回 0 | 检查 is_ppe_support_type/ALG/XFRM |
| ALG=1 | hnat_set_alg | conntrack helper 或隧道接口 |
| magic_tag 无效 | is_magic_tag_valid | headroom 被覆盖 |
| IPv6 不加速 | set_ipv6_toggle | ipv6_en=false |
| Guest WiFi 不加速 | set_guest_toggle | guest_en=false |
| XFRM 流不加速 | mtk_hnat_accel_type | IPsec 策略阻止（设计如此） |
| skb->mark==0x99 | mtk_hnat_nf_post_routing | HNAT_EXCEPTION_TAG 标记跳过 |

### 7.2 WiFi offload 不生效

- 检查 WHNAT 是否正确 probe：`dmesg | grep -i whnat`。
- 检查 WiFi 接口是否注册：`cat /sys/kernel/debug/hnat/whnat_interface`。
- 检查 `hnat_winfo` 是否正确：查看 TX 路径 `ra_sw_nat_hook_tx` 返回值是否为 1。
- 检查 WED/WDMA ring：`cat /proc/warp_ctrl/warp0/wed`。

### 7.3 绑定后流量中断 / 单向通

- **MAC 变化**：neighbor 更新会清除旧表项，可手动删除相关 FOE 项。
- **VLAN/PPPoE 配置变化**：PPE 表项中缓存了 VLAN/PPPoE ID，变化后需清除表项。
- **MTU 问题**：`HIT_BIND_EXCEED_MTU` 导致包上 CPU。
- **HQOS magic tag 冲突**：若 `qos_toggle` 开启，确认 HQOS tag 处理正确。

### 7.4 表项老化过快 / 大量 UNBIND

```bash
echo 2 30 > /sys/kernel/debug/hnat/hnat_setting   # TCP bind lifetime
echo 4 30 > /sys/kernel/debug/hnat/hnat_setting   # UDP bind lifetime
echo 5 5  > /sys/kernel/debug/hnat/hnat_setting   # keepalive interval
```

### 7.5 两阶段绑定卡在第一阶段

**症状**：FOE 表项停留在 UNBIND + `UDF_HNAT_PRE_FILLED`，不进入 BIND。

**可能原因**：
- `mtk_sw_nat_hook_tx` 未被调用（WARP/WiFi 驱动问题）
- `skb_hnat_reason(skb) != HIT_UNBIND_RATE_REACH`（流量未达 30 pps）
- `!is_magic_tag_valid(skb)` 或 `!IS_SPACE_AVAILABLE_HEAD(skb)`（skb headroom 不可用）
- `gmac_no` 不是 WDMA 端口（WARP 传入的 wdma_rx_port 错误）

### 7.6 PPD / `g_ppdev` NULL 指针 panic

- **现象**：启动早期 `br-lan` 未建立或物理口未 up 时，`hnat_priv->g_ppdev` / `ppd_dev` 为 NULL，导致 `do_hnat_ext_to_ge` 等路径 panic。
- **修复状态**：`hnat_nf_hook.c` 已增加 NULL 检查。
- **排查**：`dmesg | grep -E "g_ppdev|ppd_dev"`。

### 7.7 外部设备（USB/PCIe 网卡）转发异常

- 确认设备名在 DTS `ext-devices-prefix` 中（不含 WiFi）。
- 检查 `external_interface` 注册状态。
- 若出现 bridge FDB 错误，确认 `99999-hnat-extdevice-fix-fdberr.patch` 已应用，且 skb mark 为 `0x78681415`。

### 7.8 SER 后流量不恢复

1. WDMA PSE 端口是否重新启用：WARP 日志中 `wdma_pse_port_config_state(warp->idx, true)` 是否执行。
2. FOE 表是否被清除：`foe_clear_all_bind_entries()` 会清除所有 PPE 所有表项。
3. SMA 是否恢复：3 秒后定时器应恢复 SMA 为 `SMA_FWD_CPU_BUILD_ENTRY`。
4. WiFi 接口是否重新注册：WiFi SER 恢复后 `ppe_dev_register_hook` 应重新注册。

### 7.9 调试技巧

```bash
# 打开最大跟踪
echo 0 7 > /sys/kernel/debug/hnat/cpu_reason

# 跟踪特定 CPU reason
echo 1 22 > /sys/kernel/debug/hnat/cpu_reason

# 实时查看 dmesg
dmesg -w

# 查看 PPE 寄存器
cat /sys/kernel/debug/hnat/hnat_setting
```

### 7.10 表项错误

| 症状 | 原因 |
|------|------|
| DMAC/SMAC 错误 | neighbour 表未更新或无效 MAC |
| DSA tag 缺失 | DSA 未启用或 port_reg 缺失 |
| dp 端口错误 | 接口类型判断错误（IS_LAN/IS_WAN/IS_EXT） |
| WHNAT 表项不 BIND | WiFi 驱动未调用 hook 或 gmac_no 不匹配 |

### 7.11 性能低

| 症状 | 原因 |
|------|------|
| 大量 KEEPALIVE 包到 CPU | PPE 反复 keep-alive，流量持续但状态不稳定 |
| 表项频繁老化 | 老化时间太短 |
| FOE 表太小 | DMA 分配失败导致表减半（check `etry_num_cfg`） |

---

## 8. 待进一步研究

### 8.1 已解决项

| 编号 | 问题 | 状态 | 解决方式 |
|------|------|------|----------|
| E1 | PPD `g_ppdev` NULL 指针 panic | ✅ 已修复 | `hnat_nf_hook.c` 增加 NULL 检查 |
| E2 | extdev 转发导致 bridge FDB 错误 | ✅ 已修复 | 补丁 `99999-hnat-extdevice-fix-fdberr.patch`：skb mark `0x78681415` |
| E3 | "只有 2 个 PPE"的误解 | ✅ 已澄清 | 源码核实 3 个 PPE 均已实例化，PPE2 因 gmac2 disabled 而空转 |
| E4 | DBDC 死锁 TODO | ✅ 已修复 | `mtwifi_cfg` 现已用 `timeout 30 lock -w + 后台 wifi up + .failed 标记` |
| E5 | turboacc "Number of HNAT PPE" 下拉 | ✅ 已澄清 | `/etc/init.d/turboacc` 不读取该值，PPE 数由 DT 在内核启动时定死 |

### 8.2 待研究项

| 编号 | 问题 | 优先级 | 说明 |
|------|------|--------|------|
| T1 | `mtketh-ppd` 字段缺失风险 | 低 | 9991 补丁未提供 `mtketh-ppd`，驱动 NULL 检查已就绪，运行期监控 |
| T2 | 组播加速未自动启用 | 中 | 所有平台数据 mcast=false，需手动 `PPE_GLO_CFG.MCAST_TB_EN=1` |
| T3 | mt_wifi7 驱动 V3 wcid 16 bit 兼容性 | 高 | V2 旧路径 wcid 10 bit，若未适配 V3 高位会丢失（不影响丢包但影响性能） |
| T4 | winfo_pao 字段是否被 mt_wifi7 正确填充 | 高 | V3 新增 PAO 字段（tid/is_fixedrate/amsdu），若仍按 V2 路径填写 QoS/聚合参数取默认值 |
| T5 | 组播 mc_port 逻辑或错误 | 中 | `hnat_mcast.c:160` 用 `||` 而非 `|`，可能导致 eth+wifi 共存时组播转发异常 |
| T6 | 补丁 9999-reset 重构 SER | 中 | `target/linux/mediatek/patches-6.6/9999-reset.patch` 用 `netdevice_notifier` 替代 `mtk_wed_fe_reset()`，原 WED reset 调用被注释掉。若新路径未正确注册 notifier，SER 后 FE reset 可能不触发 |
| T7 | FOE 表 4-way set associative 冲突处理 | 低 | 默认 32K 表项通常足够，极端多流场景需验证冲突丢弃策略 |
| T7 | MT7988 CMA 内存碎片风险 | 中 | 3 PPE 共 12 MiB DMA 一致性内存，极端场景回退到 1K 表 |

---

## 勘误记录

按时间排序，合并自旧文档 11（HNAT/WHNAT）和 12（PPE 分流）的勘误。

| 日期 | 来源 | 勘误内容 | 修正 |
|------|------|----------|------|
| 2026-06-23 | 旧 11 §澄清 | 误认为 TL-7DR7230 v2 "只有 2 个 PPE"。经源码核实：设备树 `mtketh-ppe-num=<3>`、内核 `CONFIG_MEDIATEK_NETSYS_V3` → `MAX_PPE_NUM=3`、驱动 `hnat.c:850-856` 映射 3 个 `ppe_base`。混淆来源：①与 MT7987（真只有 2 个）混淆；②误看开源 `mtk_eth_soc` 的 `ppe_num`（已被 `#if !defined(CONFIG_NET_MEDIATEK_HNAT)` 条件编译禁用）。 | 修正为"本固件实例化 3 个 PPE"，PPE2 因 gmac2 disabled 而空转。 |
| 2026-06-23 | 旧 12 §结论速览 | turboacc 状态面板 "Number of HNAT PPE" 下拉（只列 1/2）被误认为限制 PPE 数。经核实 `/etc/init.d/turboacc` 从不读取 `fastpath_mh_eth_hnat_ppenum`，也没有任何改设备树的逻辑。 | 确认该下拉是不生效的摆设，真正 PPE 数由 DT `mtketh-ppe-num=<3>` 定死。 |
| 2026-06-23 | 旧 12 §四 | `x/32768` 含义被误解为"3 个 PPE 共享 32768 条目"。经核实 `ALL_PPEi = hnat_priv->foe_etry_num = 32768` 是**每个 PPE 独立**的 FOE 哈希表总项数，`BIND_PPEi` 是该 PPE 自己表里 state==BIND 的项数。每 PPE 独立计数、互不共享。 | 澄清 `x/32768` 是每个 PPE 独立 32768 项。 |
| 2026-06-23 | 旧 11 §4.2+勘误检查 | 旧 11 第 4.2 节提到 `mtketh-ppd` 字段由 `hnat_probe()` 读取，但 9991-dsa-hnat.patch 未提供。经核实 `of_property_read_string` 返回值未做必填检查，缺失时 ppd 走默认 NULL，与 §9.1 的 panic 风险点一致。驱动侧已加 NULL 检查（`hnat_nf_hook.c` rz 修改：`ppd_dev_setting()` 遍历桥接子接口设置 g_ppdev）。 | 属"已知防御已就绪"，不是 v8.1 回归。仍需运行期关注。 |
| 2026-06-23 | 旧 11 §DTS | 旧 11 第 4.2 节 DTS 补丁中的 `ext-devices-prefix` 仅用于 USB/WWAN/额外以太网，不包含 WiFi 接口前缀。但第 8.2 节 `whnat_interface` 描述存在歧义（"手动注册/查看"未强调常规路径）。 | WiFi 接口由 WHNAT/WARP 通过 `ppe_dev_register_hook()` 动态注册；debugfs `whnat_interface` 仅调试用，非常规入口。 |
| 2026-06-23 | 旧 12 §WiFi/WED | WED 流量 sport 改写后 `skb_hnat_ppe()` 选 PPE 的逻辑：`NR_WDMA0/1/2_PORT=8/9/13` 都不等于 2 或 15 → 走兜底 → PPE0。仅 464xlat/NAT64 的 `headroom_ppe`+WED2 特例会到 2。 | 添加说明：普通上网 WiFi 流量永远绑 PPE0。 |

---

## 参考

- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat.c`
- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat.h`
- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_nf_hook.c`
- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_debugfs.c`
- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_mcast.c`
- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/nf_hnat_mtk.h`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/woe_main.c`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/wed.c`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/wdma.c`
- `package/mtk/drivers/warp/src/warp_platform/warp_mtk.c`
- `target/linux/mediatek/patches-6.6/9991-dsa-hnat.patch`
- `target/linux/mediatek/patches-6.6/999-3020-flow-offload-add-mtkhnat-macvlan-support.patch`
- `target/linux/mediatek/patches-6.6/999-2741-mtkhnat-add-support-for-virtual-interface-a.patch`
- `target/linux/mediatek/patches-6.6/999-2742-mtkhnat-tnl-interface-offload-check.patch`
- `target/linux/mediatek/patches-6.6/9996-ext-hnat.patch`
- `target/linux/mediatek/patches-6.6/99999-hnat-extdevice-fix-fdberr.patch`
- `tmp/ai-sessions/精读-HNAT深度.md`
- `tmp/ai-sessions/深读-HNAT-WHNAT模式.md`
- `tmp/ai-sessions/REREAD_02_hnat_debugfs.md`
- `tmp/ai-sessions/REREAD_07_ppe_v3_entry.md`
- `tmp/ai-sessions/REREAD_03_wifi7_wed_wocpu_hnat_hook.md`
