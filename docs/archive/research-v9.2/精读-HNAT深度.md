# HNAT 深度精读

> 日期：2026-06-23
> 来源：代码阅读计划-24模块总览 第二层 2.2
> 文件：target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/

## 1. 文件结构概览

| 文件 | 行数 | 职责 |
|------|------|------|
| `hnat.h` | 1351 | 数据结构定义：FOE 表项、PPE 寄存器、驱动私有数据、所有宏/枚举 |
| `hnat.c` | 1049 | 模块加载/卸载、PPE 硬件初始化、DTS 解析、roaming、平台数据 |
| `hnat_nf_hook.c` | 3486 | NF hook 注册、包加速判断、FOE 表项创建（核心逻辑） |
| `hnat_debugfs.c` | 3210 | debugfs 调试接口、表项查询/删除、QoS/老化配置、HASH 计算 |
| `hnat_stag.c` | 65 | DSA Special Tag 填充（仅 CONFIG_NET_DSA_MT7530 时编译） |
| `hnat_mcast.c` | 354 | 组播加速：IGMP snooping 集成、PPE 组播寄存器配置 |
| `nf_hnat_mtk.h` | 180 | skb headroom 描述符结构、CPU reason 码、FOE_MAGIC 常量 |
| `hnat_mcast.h` | 69 | 组播表/组播寄存器数据结构 |
| `Makefile` | 5 | 编译规则：`mtkhnat-objs := hnat.o hnat_nf_hook.o hnat_debugfs.o hnat_mcast.o` |

**编译条件**：`CONFIG_NET_MEDIATEK_HNAT`。`hnat_stag.o` 额外需要 `CONFIG_NET_DSA_MT7530`。
**编译选项**：`-Werror -Wno-error=attribute-warning`。

**版本宏体系**：
- `CONFIG_MEDIATEK_NETSYS_V3` → MT7988（HNAT V3），MAX_PPE_NUM=3
- `CONFIG_MEDIATEK_NETSYS_V2` → MT7981/MT7986（HNAT V2），MAX_PPE_NUM=2
- 无上述宏 → MT7621/MT7622/MT7629（HNAT V1），MAX_PPE_NUM=1

---

## 2. hnat.h 数据结构

### 2.1 FOE_ENTRY 结构（IPv4/IPv6）

#### 2.1.1 foe_entry 联合体（hnat.h:849-861）

FOE 表项是一个 union，所有可能的表项类型共享同一块内存：

```c
struct foe_entry {
    union {
        struct hnat_unbind_info_blk udib1;   // 未绑定状态
        struct hnat_bind_info_blk bfib1;      // 绑定状态（info block 1）
        struct hnat_ipv4_hnapt ipv4_hnapt;    // IPv4 NAPT（最常用）
        struct hnat_ipv4_dslite ipv4_dslite;  // IPv4 DS-Lite
        struct hnat_ipv4_mape ipv4_mape;      // IPv4 MAP-E（V2/V3）
        struct hnat_ipv6_3t_route ipv6_3t_route; // IPv6 3元组路由
        struct hnat_ipv6_5t_route ipv6_5t_route; // IPv6 5元组路由
        struct hnat_ipv6_6rd ipv6_6rd;        // IPv6 6RD
        struct hnat_ipv6_hnapt ipv6_hnapt;    // IPv6 NAPT（仅 V3）
    };
};
```

#### 2.1.2 info block 1（绑定/未绑定共用首 4 字节）

**V2/V3 版本 hnat_bind_info_blk（hnat.h:255-271）**：
| bit 域 | 宽度 | 含义 |
|--------|------|------|
| time_stamp | 8 | 时间戳（老化用） |
| sp | 4 | 源端口（Source Port） |
| mc | 1 | 组播标志 |
| ka | 1 | keep alive |
| vlan_layer | 3 | VLAN 层数（0~3） |
| psn | 1 | 出方向 PPPoE session |
| vpm | 1 | VLAN tag 模式（0:ethertype remark, 1:0x8100） |
| ps | 1 | packet sampling |
| cah | 1 | cacheable |
| rmt | 1 | remove tunnel IP header（6rd/dslite） |
| ttl | 1 | TTL 减 1 |
| pkt_type | 5 | 包类型（FoeIpAct 枚举） |
| state | 2 | 表项状态（FoeEntryState 枚举） |
| udp | 1 | 0=TCP, 1=UDP |
| sta | 1 | 静态表项 |

**V1 版本 hnat_bind_info_blk（hnat.h:323-337）**：
- time_stamp 15 位（而非 8 位）
- 无 sp 字段
- pkt_type 3 位（而非 5 位）
- pcnt 16 位（V2/V3 移到 unbind info blk）

**hnat_unbind_info_blk**（V2/V3, hnat.h:242-253）：
- time_stamp 8 位
- sp 4 位
- pcnt 8 位（包计数，达到阈值后触发绑定）
- ilgf 1 位
- mc 1 位
- preb 1 位
- pkt_type 5 位
- state 2 位
- udp 1 位
- sta 1 位

#### 2.1.3 info block 2（hnat_info_blk2）

**V2/V3 版本（hnat.h:273-286）**：
| bit 域 | 宽度 | 含义 |
|--------|------|------|
| qid | 7 | QoS 队列 ID |
| port_mg | 1 | port meter group |
| fqos | 1 | force QoS port |
| dp | 4 | 目标 PSE 端口（destination port） |
| mcast | 1 | 组播到 CPU |
| pcpl | 1 | OSBN |
| mibf | 1 | MIB counter 开关 |
| alen | 1 | accounting 长度模式 |
| rxid | 2 | WiFi Ring idx |
| winfoi | 1 | WiFi info 开关 |
| port_ag | 4 | port account group |
| dscp | 8 | DSCP 值 |

**V1 版本（hnat.h:339-352）**：
- qid 4 位
- dp 3 位（0:PSE,1:GSW,2:GMAC,4:PPE,5:QDMA,7:DROP）
- port_mg 6 位
- port_ag 6 位

#### 2.1.4 hnat_winfo（WiFi 信息）

**V3（hnat.h:289-304）**：
- `hnat_winfo`：wcid(16) + bssid(8) + resv(8)
- `hnat_winfo_pao`：usr_info(16) + tid(4) + is_fixedrate(1) + is_prior(1) + is_sp(1) + hf(1) + amsdu(1) + resv(7)

**V2（hnat.h:306-309）**：
- `hnat_winfo`：bssid(6) + wcid(10)

**V1（hnat.h:354-358）**：
- `hnat_winfo`：bssid(6) + wcid(8) + rxid(2)

#### 2.1.5 hnat_ipv4_hnapt（最核心表项，hnat.h:380-438）

```
偏移   字段                      说明
0x00   info_blk1 (u32)           bfib1/udib1/info_blk1 联合体
0x04   sip (u32)                 原始源 IP
0x08   dip (u32)                 原始目的 IP
0x0C   dport (u16) + sport (u16) 原始端口
0x10   info_blk2 (u32)           iblk2/iblk2w 联合体
0x14   new_sip (u32)             NAT 后源 IP
0x18   new_dip (u32)             NAT 后目的 IP
0x1C   new_dport + new_sport     NAT 后端口
0x20   m_timestamp (u16)         组播时间戳
0x22   resv1 (u16)
0x24   resv2 (u32)
0x28   resv3 + act_dp (u32)      V3: eg_keep_ecn/eg_keep_dscp + act_dp(8)
0x2C   vlan1 (u16) + etype (u16) VLAN tag + ethertype
0x30   dmac_hi (u32)             目的 MAC 高 4 字节
0x34   vlan2/winfo (u16)         V1: winfo, V2/V3: vlan2
0x36   dmac_lo (u16)             目的 MAC 低 2 字节
0x38   smac_hi (u32)             源 MAC 高 4 字节
0x3C   pppoe_id + smac_lo        PPPoE session ID + 源 MAC 低 2 字节
--- V3 额外字段 ---
0x40   minfo (u16) + resv4 (u16)
0x44   winfo (hnat_winfo)
0x48   winfo_pao (hnat_winfo_pao)
0x4C   cdrt_id(8) + tops_entry(6) + resv5(2) + tport_id(4) + resv6(12)
```

**表项大小**：
- V3：128 字节（ENTRY_128B）
- V2：96 字节（ENTRY_96B）
- V1：80 字节（ENTRY_80B）

#### 2.1.6 其他表项类型差异

| 类型 | 使用场景 | 关键差异字段 |
|------|----------|-------------|
| ipv4_hnapt | IPv4 NAT + 端口转换 | new_sip/new_dip/new_sport/new_dport |
| ipv4_hnapt (HNAT) | IPv4 NAT（仅 IP） | 无端口转换字段 |
| ipv4_dslite | IPv4 over IPv6 隧道 | tunnel_sipv6[4]/tunnel_dipv6[4], rmt=1 |
| ipv4_mape | MAP-E（V2/V3） | 同 dslite + new_sip/new_dip/new_sport/new_dport |
| ipv6_3t_route | IPv6 三元组路由 | sip[4]/dip[4]/prot（无端口） |
| ipv6_5t_route | IPv6 五元组路由 | sip[4]/dip[4]/sport/dport |
| ipv6_6rd | IPv6 over IPv4 隧道 | tunnel_sipv4/tunnel_dipv4/hdr_chksum/ttl/dscp |
| ipv6_hnapt | IPv6 NAT+端口转换（仅V3） | new_ipv6_ip[4]/new_sport/new_dport/eg_ipv6_dir(SNAT/DNAT) |

### 2.2 PPE 相关结构

#### 2.2.1 PPE 寄存器偏移（hnat.h:26-96）

PPE 基地址通过 `PPE_BASE(x)` 宏计算：
- PPE0：fe_base + 0x2200（V2/V3）或 fe_base + 0xe00（V1）
- PPE1：fe_base + 0x2600
- PPE2：fe_base + 0x2e00

关键寄存器：
| 偏移 | 名称 | 用途 |
|------|------|------|
| 0x00 | PPE_GLO_CFG | PPE 全局使能、TTL0 丢弃、组播表使能 |
| 0x04 | PPE_FLOW_CFG | 流类型使能（IPv4 NAT/NAPT/DSL/MAPE/MAPT/IPv6 3T/5T/6RD/HNAPT） |
| 0x1C | PPE_TB_CFG | 表大小、HASH 模式、SCAN 模式、老化使能、KA 配置 |
| 0x20 | PPE_TB_BASE | FOE 表 DMA 物理地址 |
| 0x24 | PPE_TB_USED | 已用表项数 |
| 0x28 | PPE_BNDR | 绑定速率限制（默认 30 pps） |
| 0x34 | PPE_KA | Keep Alive 配置（KA_T/TCP_KA/UDP_KA） |
| 0x38 | PPE_UNB_AGE | 未绑定老化（UNB_MNP=1000, UNB_DLTA=3） |
| 0x3C | PPE_BND_AGE_0 | 绑定老化（UDP_DLTA=12, NTU_DLTA=1） |
| 0x40 | PPE_BND_AGE_1 | 绑定老化（TCP_DLTA=7, FIN_DLTA=1） |
| 0x44 | PPE_HASH_SEED | HASH 种子（0x12345678） |
| 0x48 | PPE_DFT_CPORT | 默认 CPU 端口（PDMA=0） |
| 0x84 | PPE_MCAST_PPSE | 组播端口映射 |
| 0x120 | PPE_CAH_CTRL | 缓存控制（CAH_EN/CAH_X_MODE） |
| 0x134 | PPE_MIB_CFG | MIB 计数器配置 |
| 0x138 | PPE_MIB_TB_BASE | MIB 表 DMA 地址 |
| 0x170 | PPE_SB_FIFO_DBG | Side Band FIFO 调试 |
| 0x174 | PPE_SBW_CTRL | Side Band 带宽控制 |

#### 2.2.2 MIB 结构（hnat.h:888-900）

```c
struct mib_entry {
    u32 byt_cnt_l;   // 字节计数低 32 位
    u16 byt_cnt_h;   // 字节计数高 16 位
    u32 pkt_cnt_l;   // 包计数低 32 位
    u8 pkt_cnt_h;    // 包计数高 8 位
    u8 resv0;
    u32 resv1;
} __packed;

struct hnat_accounting {
    u64 bytes;
    u64 packets;
};
```

### 2.3 hnat_priv 驱动私有数据（hnat.h:930-979）

```c
struct mtk_hnat {
    struct device *dev;
    void __iomem *fe_base;              // Frame Engine 基地址
    void __iomem *ppe_base[MAX_PPE_NUM]; // PPE 寄存器基地址
    struct foe_entry *foe_table_cpu[MAX_PPE_NUM]; // FOE 表 CPU 虚拟地址
    dma_addr_t foe_table_dev[MAX_PPE_NUM];        // FOE 表 DMA 物理地址
    u8 enable;
    u8 enable1;
    struct dentry *root;                 // debugfs 根目录
    struct debugfs_regset32 *regset[MAX_PPE_NUM];

    struct mib_entry *foe_mib_cpu[MAX_PPE_NUM];   // MIB 表 CPU 地址
    dma_addr_t foe_mib_dev[MAX_PPE_NUM];          // MIB 表 DMA 地址
    struct hnat_accounting *acct[MAX_PPE_NUM];    // 累计统计

    const struct mtk_hnat_data *data;   // 平台数据

    /* 网络设备名称（从 DTS 读取） */
    char wan[IFNAMSIZ];                 // WAN 接口名
    char lan[IFNAMSIZ];                 // LAN 接口名
    char lan2[IFNAMSIZ];                // LAN2 接口名
    char ppd[IFNAMSIZ];                 // PPD 接口名
    u16 lvid;                           // LAN VLAN ID（默认 1）
    u16 wvid;                           // WAN VLAN ID（默认 2）

    struct reset_control *rstc;
    u8 ppe_num;                         // 实际使用的 PPE 数量
    u8 gmac_num;                        // GMAC 数量
    u8 wan_dsa_port;                    // WAN DSA 端口号
    struct ppe_mcast_table *pmcast;     // 组播表

    u32 foe_etry_num;                   // FOE 表项数量（默认 32768）
    u32 etry_num_cfg;                   // 表大小配置值

    struct net_device *g_ppdev;         // 全局 PPD 设备
    struct net_device *g_wandev;        // 全局 WAN 设备
    struct net_device *wifi_hook_if[MAX_IF_NUM]; // WiFi hook 接口表
    struct extdev_entry *ext_if[MAX_EXT_DEVS];   // 外部接口表
    const char *ext_if_prefix[MAX_EXT_PREFIX_NUM]; // 接口名前缀

    struct timer_list hnat_sma_build_entry_timer;  // SMA 重建定时器
    struct timer_list hnat_reset_timestamp_timer;  // V1.3 时间戳重置
    struct timer_list hnat_mcast_check_timer;      // V1.3 组播检查

    bool nf_stat_en;                    // NF 统计更新开关
    spinlock_t cah_lock;                // 缓存操作锁
    struct xlat_conf xlat;              // 464XLAT 配置
    spinlock_t entry_lock;              // 表项写入锁
    bool ipv6_en;                       // IPv6 加速开关
    bool guest_en;                      // Guest WiFi 加速开关
    bool dscp_en;                       // DSCP QoS 开关
    bool macvlan_support;               // MAC VLAN 支持
};
```

### 2.4 关键枚举和宏

#### 2.4.1 FoeEntryState（hnat.h:992）

```c
enum FoeEntryState { INVALID = 0, UNBIND = 1, BIND = 2, FIN = 3 };
```

#### 2.4.2 FoeIpAct（hnat.h:994-1005）

```c
enum FoeIpAct {
    IPV4_HNAPT = 0,      // IPv4 NAT + Port Translation
    IPV4_HNAT = 1,       // IPv4 NAT（仅 IP）
    // 2 = IPV6_1T_ROUTE（旧名，未使用）
    IPV4_DSLITE = 3,     // IPv4 DS-Lite
    IPV6_3T_ROUTE = 4,   // IPv6 3-Tuple Route
    IPV6_5T_ROUTE = 5,   // IPv6 5-Tuple Route
    // 6 = REV
    IPV6_6RD = 7,        // IPv6 6RD
    IPV4_MAP_T = 8,      // IPv4 MAP-T
    IPV4_MAP_E = 9,      // IPv4 MAP-E
    IPV6_HNAPT = 10,     // IPv6 NAT + Port（仅 V3）
    IPV6_HNAT = 11,      // IPv6 NAT（仅 V3）
};
```

#### 2.4.3 PSE 端口号（hnat.h:1151-1168）

| 宏名 | 值 | 说明 |
|------|---|------|
| NR_PDMA_PORT | 0 | PDMA（CPU） |
| NR_GMAC1_PORT | 1 | GMAC1 |
| NR_GMAC2_PORT | 2 | GMAC2 |
| NR_PPE0_PORT | 3 (V2/V3) / 4 (V1) | PPE0 |
| NR_PPE1_PORT | 4 (V2/V3) | PPE1 |
| NR_PPE2_PORT | 0xC (V3) | PPE2 |
| NR_QDMA_PORT | 5 | QDMA |
| NR_DISCARD | 7 | 丢弃 |
| NR_WDMA0_PORT | 8 | WDMA0 |
| NR_WDMA1_PORT | 9 | WDMA1 |
| NR_WDMA2_PORT | 13 | WDMA2 |
| NR_GMAC3_PORT | 15 | GMAC3 |

#### 2.4.4 FOE_MAGIC 接口标识（hnat.h:1132-1141）

| 宏名 | 值 | 含义 |
|------|---|------|
| FOE_MAGIC_GE_LAN | 0x1 | 来自 GE LAN |
| FOE_MAGIC_GE_WAN | 0x2 | 来自 GE WAN |
| FOE_MAGIC_EXT | 0x3 | 来自外部接口（WiFi 等） |
| FOE_MAGIC_GE_VIRTUAL | 0x4 | 来自虚拟接口 |
| FOE_MAGIC_GE_PPD | 0x5 | 来自 PPD |
| FOE_MAGIC_GE_LAN2 | 0x6 | 来自 GE LAN2 |
| FOE_MAGIC_WED0 | 0x78 | 来自 WED0 |
| FOE_MAGIC_WED1 | 0x79 | 来自 WED1 |
| FOE_MAGIC_WED2 | 0x7A | 来自 WED2 |
| FOE_INVALID | 0xf | 无效 |

#### 2.4.5 CPU Reason 码（nf_hnat_mtk.h:144-168）

| 码值 | 宏名 | 含义 |
|------|------|------|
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

#### 2.4.6 关键配置宏

- `DEF_ETRY_NUM` = 32768（默认 FOE 表项数）
- `HASH_SEED_KEY` = 0x12345678
- `HNAT_EXCEPTION_TAG` = 0x99（skb->mark 阻止加速）
- `MAX_EXT_DEVS` = 63
- `MAX_IF_NUM` = 64
- `MAX_PPE_NUM`：V3=3, V2=2, V1=1

#### 2.4.7 SMA（Source MAC Action）模式（hnat.h:1025-1028）

| 值 | 宏名 | 含义 |
|---|------|------|
| 0 | SMA_DROP | 丢弃 |
| 1 | SMA_DROP2 | 丢弃 |
| 2 | SMA_ONLY_FWD_CPU | 仅转发到 CPU |
| 3 | SMA_FWD_CPU_BUILD_ENTRY | 转发到 CPU 并构建 FOE 表项 |

---

## 3. hnat.c 模块加载/卸载

### 3.1 module_init 流程

入口：`module_platform_driver(hnat_driver)` → `hnat_probe()`

**hnat_probe() 流程（hnat.c:756-955）**：

1. **分配 hnat_priv**（devm_kzalloc）
2. **设置默认 FOE 表项数** = DEF_ETRY_NUM（32768）
3. **of_match_device 匹配平台数据**
4. **DTS 属性解析**：
   - `mtketh-wan`：WAN 接口名（必选）
   - `mtketh-lan`：LAN 接口名（默认 "eth0"）
   - `mtketh-lan2`：LAN2 接口名（默认 "eth2"）
   - `mtketh-ppd`：PPD 接口名（默认 "eth0"）
   - `mtketh-max-gmac`：GMAC 数量（必选）
   - `mtkdsa-wan-port`：WAN DSA 端口号（可选，默认 NONE_DSA_PORT=0xff）
   - `mtketh-ppe-num`：PPE 数量（默认 1）
5. **ioremap fe_base**（Frame Engine 寄存器空间）
6. **设置 PPE 基地址**：
   - V2/V3：PPE0=fe_base+0x2200, PPE1=fe_base+0x2600, PPE2=fe_base+0x2e00
   - V1：PPE0=fe_base+0xe00
7. **默认开关设置**：
   - nf_stat_en = true
   - ipv6_en = true
   - guest_en = true
   - dscp_en = false
   - macvlan_support = false
8. **初始化 debugfs**（hnat_init_debugfs）
9. **解析 ext-devices 列表**（DTS `ext-devices` 属性，字符串列表）
10. **解析 ext-devices-prefix**（DTS `ext-devices-prefix` 属性）
11. **设置默认 VLAN**：lvid=1, wvid=2
12. **逐个 PPE 启动**（hnat_start）
13. **WHNAT hook 调整**（whnat_adjust_nf_hooks，仅 whnat=true 时）
14. **注册 NF hook**（hnat_enable_hook）
15. **注册 netdevice/netevent notifier**
16. **启动组播**（hnat_mcast_enable，仅 mcast=true 时）
17. **设置定时器**：
    - hnat_sma_build_entry_timer：SMA 重建
    - hnat_reset_timestamp_timer：仅 V1.3，4 小时周期
18. **HQoS packet type handler**（仅 IS_HQOS_MODE && IS_GMAC1_MODE 时 dev_add_pack）
19. **启动 roaming**（hnat_roaming_enable：netlink ROUTE socket 监听邻居更新）
20. **初始化 XLAT 链表**

### 3.2 PPE 表初始化

#### 3.2.1 hnat_start()（hnat.c:465-519）

1. **DMA 分配 FOE 表**：
   - 从 DEF_ETRY_NUM_CFG 开始尝试分配
   - 如果 DMA 分配失败，表项数减半重试（最小到 TABLE_1K=1024）
   - 分配成功后 memset 清零
2. **V1.1 边界表项排除**：exclude_boundary_entry() 将每 128 项中的 8 个边界项标记为 static
3. **MIB 表分配**（仅 per_flow_accounting=true 时）
4. **调用 hnat_hw_init()**

#### 3.2.2 hnat_hw_init()（hnat.c:351-462）

PPE 硬件初始化的完整序列：

1. **HASH 配置**：
   - TB_ETRY_NUM = etry_num_cfg（TABLE_32K=5）
   - HASH_MODE = HASH_MODE_1
   - HASH_SEED = 0x12345678
   - XMODE = 0
   - TB_ENTRY_SIZE：V3=ENTRY_128B(0), V2=ENTRY_96B(1), V1=ENTRY_80B(1)
   - SMA = SMA_FWD_CPU_BUILD_ENTRY(3)

2. **IP 协议检查**：PPE_IP_PROT_CHK = 0xFFFFFFFF（全协议检查）

3. **缓存使能**：hnat_cache_ebl(1)

4. **流类型使能**（PPE_FLOW_CFG）：
   - 基础：BIT_IPV4_NAT_EN | BIT_IPV4_NAPT_EN | BIT_IPV4_NAT_FRAG_EN | BIT_IPV4_HASH_GREK | BIT_IPV4_DSL_EN | BIT_IPV6_6RD_EN | BIT_IPV6_3T_ROUTE_EN | BIT_IPV6_5T_ROUTE_EN
   - V2/V3 额外：BIT_IPV4_MAPE_EN | BIT_IPV4_MAPT_EN
   - V3 额外：BIT_IPV6_NAT_EN | BIT_IPV6_NAPT_EN | BIT_CS0_RM_ALL_IP6_IP_EN

5. **老化配置**：
   - NTU_AGE=1, UNBD_AGE=1
   - UNB_MNP=1000（未绑定最大包数）
   - UNB_DLTA=3（未绑定老化 delta）
   - TCP_AGE=1, UDP_AGE=1, FIN_AGE=1
   - UDP_DLTA=12, NTU_DLTA=1
   - FIN_DLTA=1, TCP_DLTA=7

6. **Keep Alive 配置**：
   - 先全部清零，mdelay(10)
   - SCAN_MODE=2, KA_CFG=3, TICK_SEL=0
   - KA_T=1, TCP_KA=1, UDP_KA=1, NTU_KA=1

7. **绑定速率限制**：
   - QURT_LMT=16383, HALF_LMT=16383, FULL_LMT=16383
   - BIND_RATE=0x1E（30 pps，即 30 包/秒触发绑定）

8. **PPE 全局使能**：
   - PPE_EN=1
   - PPE_DFT_CPORT=0（PDMA）
   - TTL0_DRP=0
   - MCAST_TB_EN=1

9. **V2/V3 额外**：
   - PPE_DFT_CPORT1=0xcb777
   - PPE_SBW_CTRL=0x7f
   - SP_CMP_EN=1

10. **V3 额外**：
    - SB_MED_FULL_DRP_EN=1（Side Band FIFO 满丢弃）
    - NEW_IPV4_ID_INC_EN=1
    - TSID_EN=1

11. **MIB 计数器使能**（仅 per_flow_accounting=true 时）：
    - MIB_EN=1, MIB_READ_CLEAR=1, MIB_CAH_EN=1

12. **获取网络设备**：g_ppdev = dev_get_by_name(ppd), g_wandev = dev_get_by_name(wan)

13. **初始化锁**：cah_lock, entry_lock

### 3.3 多 PPE 支持

**MT7988（V3）支持 3 个 PPE**：
- MAX_PPE_NUM=3
- PPE0：fe_base+0x2200（GMAC1 流量）
- PPE1：fe_base+0x2600（GMAC2 流量）
- PPE2：fe_base+0x2e00（GMAC3 流量）

**PPE 与 GMAC 的绑定关系**（set_gmac_ppe_fwd, hnat.c:179-216）：
- CFG_PPE_NUM>=3 且 id==NR_GMAC3_PORT → 转发到 PPE2
- CFG_PPE_NUM>=2 且 id==NR_GMAC2_PORT → 转发到 PPE1
- 其他 → 转发到 PPE0

**skb 与 PPE 的映射**（nf_hnat_mtk.h:116-121）：
```c
#define skb_hnat_ppe2(skb)  ((skb_hnat_sport(skb) == NR_GMAC3_PORT) && (CFG_PPE_NUM >= 3))
#define skb_hnat_ppe1(skb)  ((skb_hnat_sport(skb) == NR_GMAC2_PORT) && (CFG_PPE_NUM >= 2))
#define skb_hnat_ppe(skb)   (skb_hnat_ppe2(skb) ? 2 : (skb_hnat_ppe1(skb) ? 1 : 0))
```

### 3.4 module_exit 流程

**hnat_remove()（hnat.c:957-982）**：

1. hnat_roaming_disable()：释放 netlink socket
2. unregister_netdevice_notifier / unregister_netevent_notifier
3. hnat_disable_hook()：注销 NF hook，清除所有绑定表项
4. hnat_mcast_disable()（仅 mcast=true）
5. 逐个 PPE hnat_stop()
6. hnat_deinit_debugfs()
7. hnat_release_netdev()：释放 ext_if 和 g_ppdev/g_wandev 引用
8. del_timer_sync 各定时器
9. dev_remove_pack（仅 HQOS+GMAC1 模式）

**hnat_stop()（hnat.c:543-621）**：
1. set_gmac_ppe_fwd(0)：所有 GMAC 回到 CPU PDMA
2. 所有表项 state=INVALID
3. hnat_cache_ebl(0)：禁用缓存
4. PPE_EN=0：禁用 PPE
5. SCAN_MODE=0, KA_CFG=0
6. ppe_busy_wait()：等待 PPE 空闲
7. 清除所有 FLOW_CFG 位
8. 清除所有老化位
9. dma_free_coherent 释放 FOE 表和 MIB 表

### 3.5 平台数据（hnat.c:984-1022）

| 变体 | compatible | 版本 | whnat | per_flow_accounting | mcast | num_of_sch |
|------|-----------|------|-------|---------------------|-------|------------|
| hnat_data_v1 | mtk-hnat_v1 | V1.1 | false | false | false | 2 |
| hnat_data_v2 | mtk-hnat_v2 | V1.2 | true | true | false | 2 |
| hnat_data_v3 | mtk-hnat / mtk-hnat_v3 | V1.3 | false | false | false | 4 |
| hnat_data_v4 | mtk-hnat_v4 | V2 | true | true | false | 4 |
| hnat_data_v5 | mtk-hnat_v5 | V3 | true | true | false | 4 |

**注意**：`compatible = "mediatek,mtk-hnat"` 匹配 hnat_data_v3（V1.3），MT7988 应使用 `mtk-hnat_v5`。
**注意**：所有平台数据的 mcast 字段均为 false，组播加速在 DTS 层面未启用。

### 3.6 Roaming 支持（hnat.c:266-349）

- 创建 AF_NETLINK socket 监听 RTNLGRP_NEIGH
- 收到 RTM_NEWNEIGH 消息后提取 NDA_LLADDR（MAC 地址）
- 调用 entry_delete_by_mac() 删除该 MAC 相关的所有 FOE 表项
- 实现了 STA 漫游时自动清除旧表项

### 3.7 导出的 Hook 函数（hnat.c:33-54）

| 函数指针 | 用途 |
|----------|------|
| ra_sw_nat_hook_rx | WiFi WED RX 路径调用 |
| ra_sw_nat_hook_tx | WiFi WED TX 路径调用（填充 winfo 后绑定表项） |
| ra_sw_nat_clear_bind_entries | 清除所有绑定表项 |
| hnat_get_wdma_tx_port | 获取 WDMA TX 端口号 |
| hnat_get_wdma_rx_port | 获取 WDMA RX 端口号 |
| ppe_del_entry_by_mac | 按 MAC 删除表项 |
| ppe_dev_register_hook | WiFi 接口注册 |
| ppe_dev_unregister_hook | WiFi 接口注销 |
| hnat_set_wdma_pse_port_state | 设置 WDMA PSE 端口状态 |

---

## 4. hnat_nf_hook.c 包加速

### 4.1 NF hook 注册

#### 4.1.1 hook ops 数组（hnat_nf_hook.c:3374-3441）

共注册 **11 个 NF hook**：

| # | hook 函数 | 协议族 | hooknum | priority |
|---|-----------|--------|---------|----------|
| 1 | mtk_hnat_nf_conntrack | IPV4 | PRE_ROUTING | NF_IP_PRI_MANGLE-1 |
| 2 | mtk_hnat_nf_conntrack | IPV6 | PRE_ROUTING | NF_IP_PRI_MANGLE-1 |
| 3 | mtk_hnat_ipv4_nf_pre_routing | IPV4 | PRE_ROUTING | NF_IP_PRI_FIRST+1 |
| 4 | mtk_hnat_ipv6_nf_pre_routing | IPV6 | PRE_ROUTING | NF_IP_PRI_FIRST+1 |
| 5 | mtk_hnat_ipv6_nf_post_routing | IPV6 | POST_ROUTING | NF_IP_PRI_LAST |
| 6 | mtk_hnat_ipv6_nf_local_out | IPV6 | LOCAL_OUT | NF_IP_PRI_LAST |
| 7 | mtk_hnat_ipv4_nf_post_routing | IPV4 | POST_ROUTING | NF_IP_PRI_LAST |
| 8 | mtk_hnat_ipv4_nf_local_out | IPV4 | LOCAL_OUT | NF_IP_PRI_LAST |
| 9 | mtk_hnat_br_nf_local_in | BRIDGE | BR_LOCAL_IN | NF_BR_PRI_FIRST |
| 10 | mtk_hnat_br_nf_local_out | BRIDGE | BR_LOCAL_OUT | NF_BR_PRI_LAST-1 |
| 11 | mtk_pong_hqos_handler | BRIDGE | BR_PRE_ROUTING | NF_BR_PRI_FIRST+1 |

**WHNAT 模式下的 hook 调整**（whnat_adjust_nf_hooks, hnat_nf_hook.c:3453-3472）：
- br_nf_local_in：BR_LOCAL_IN → BR_PRE_ROUTING（priority=FIRST+1）
- br_nf_local_out：BR_LOCAL_OUT → BR_POST_ROUTING
- pong_hqos_handler → mtk_hnat_br_nf_forward：BR_PRE_ROUTING → BR_FORWARD（priority=LAST-1）

#### 4.1.2 注册/注销函数

```c
int hnat_register_nf_hooks(void) {
    return nf_register_net_hooks(&init_net, mtk_hnat_nf_ops, ARRAY_SIZE(mtk_hnat_nf_ops));
}
void hnat_unregister_nf_hooks(void) {
    nf_unregister_net_hooks(&init_net, mtk_hnat_nf_ops, ARRAY_SIZE(mtk_hnat_nf_ops));
}
```

### 4.2 PRE_ROUTING hook 逻辑

#### 4.2.1 mtk_hnat_nf_conntrack（IPv4/IPv6 PRE_ROUTING, 最高优先级）

- 仅处理 `HIT_BIND_KEEPALIVE_DUP_OLD_HDR` 的包
- 如果 per_flow_accounting && nf_stat_en，调用 mtk_hnat_nf_update() 更新 nf_conntrack 计数器
- 始终返回 NF_ACCEPT

#### 4.2.2 mtk_hnat_ipv4_nf_pre_routing（IPv4 PRE_ROUTING）

流程：
1. **外部接口处理**：如果来自 EXT 设备且非 WHNAT，设置 magic_tag 和 alg=0
2. **magic_tag 验证**：is_magic_tag_valid → 否则 NF_ACCEPT
3. **PPE 支持类型检查**：is_ppe_support_type → 否则设 alg=1, NF_ACCEPT
4. **设置入接口标识**：hnat_set_iif → 设置 skb_hnat_iface
5. **L2TP 隧道检测**：如果 dev 有 ndo_flow_offload_check 且为隧道，设 alg=1
6. **EXT→GE 快速路径**：do_ext2ge_fast_try → do_hnat_ext_to_ge → NF_STOLEN
7. **GE→EXT 快速路径**：do_ge2ext_fast → do_hnat_ge_to_ext → NF_STOLEN
8. **464XLAT 预处理**：mtk_464xlat_pre_process
9. NF_ACCEPT

#### 4.2.3 mtk_hnat_ipv6_nf_pre_routing（IPv6 PRE_ROUTING）

与 IPv4 版本类似，额外处理：
- MapE WAN→LAN 快速路径（仅 V1）：do_mape_w2l_fast → do_hnat_mape_w2l_fast
- is_from_mape 标记清除

#### 4.2.4 mtk_hnat_br_nf_local_in（BRIDGE BR_LOCAL_IN）

桥接入站处理，WHNAT 模式下移至 BR_PRE_ROUTING：
1. HQoS magic tag 提取
2. PPE 支持类型检查
3. 设置入接口标识
4. CPU reason 计数和调试输出
5. EXT→GE 快速路径（FOE_MAGIC_EXT 且非 is_from_extge）
6. WHNAT 模式下 EXT→GE2 学习路径
7. WHNAT 模式下 GE→EXT 快速路径
8. V1 MapE WAN→LAN 处理

#### 4.2.5 hnat_set_iif()（设置入接口标识, hnat_nf_hook.c:791-819）

根据入接口类型设置 skb_hnat_iface：
- IS_WHNAT + FROM_WED → 不修改（WED 已设置）
- IS_WHNAT → FOE_MAGIC_GE_LAN
- IS_LAN → FOE_MAGIC_GE_LAN
- IS_LAN2 → FOE_MAGIC_GE_LAN2
- IS_PPD → FOE_MAGIC_GE_PPD
- IS_EXT → FOE_MAGIC_EXT
- IS_WAN → FOE_MAGIC_GE_WAN
- 有 ndo_flow_offload_check → FOE_MAGIC_GE_VIRTUAL
- 其他 → FOE_INVALID（清零 headroom）

#### 4.2.6 is_ppe_support_type()（加速类型判断, hnat_nf_hook.c:921-970）

可加速的协议：
- ETH_P_IP：TCP / UDP / IPPROTO_IPV6（DS-Lite/MapE）
- ETH_P_IPV6：TCP / UDP / NEXTHDR_IPIP（Map-E）
- ETH_P_8021Q：总是返回 1（带 VLAN 的包）

不可加速：
- 广播包
- magic_tag 无效
- headroom 空间不足

### 4.3 POST_ROUTING hook 逻辑

#### 4.3.1 mtk_hnat_nf_post_routing()（核心表项创建入口, hnat_nf_hook.c:3011-3108）

这是 FOE 表项创建的核心调度函数。被 IPv4/IPv6 post_routing 和 bridge local_out 调用。

**前置检查**：
1. 464XLAT 优先处理
2. ALG 包跳过
3. magic_tag/headroom 检查
4. mac_header 检查
5. WHNAT + EXT + FROM_WED 跳过
6. skb_hnat_is_hashed 检查
7. HNAT_EXCEPTION_TAG(0x99) 跳过
8. ndo_flow_offload_check 获取 hw_path
9. 出接口必须是 LAN/WAN/EXT

**按 CPU reason 分发**：

| reason | 处理 |
|--------|------|
| HIT_UNBIND_RATE_REACH | 已绑定→跳过；accel_type 检查；get_nexthop；skb_to_hnat_info 创建表项 |
| HIT_BIND_KEEPALIVE_DUP_OLD_HDR | 更新 nf_conntrack 计数；更新 DSCP；更新组播时间戳；已绑定→清 headroom 返回 |
| HIT_BIND_MULTICAST_TO_CPU / TO_GMAC_CPU | 如果出接口是 LAN/WAN，丢弃（PPE 已转发） |

#### 4.3.2 mtk_hnat_accel_type()（加速类型判断, hnat_nf_hook.c:2663-2687）

不加速的情况：
- XFRM（IPsec）策略的第一轮
- 有 conntrack helper 的流（如 FTP SIP 等ALG协议）

### 4.4 FOE 表项创建流程

#### 4.4.1 skb_to_hnat_info()（表项填充核心, hnat_nf_hook.c:1549-2242）

这是最核心的函数（693 行），负责将 skb 信息填充到 FOE 表项中。

**整体流程**：
1. 获取 conntrack、ethhdr、iphdr/ip6hdr
2. 检查组播（mcast 未启用时跳过组播包）
3. 检查 WHNAT pre-filled
4. 获取 pkt_type 和 state（必须为 UNBIND）
5. **按以太网协议类型填充**：
   - ETH_P_IP：
     - IPPROTO_UDP/UDP → 设置 etype=ETH_P_IP
     - DS-Lite/Map-E WAN→LAN：从 foe 复制隧道信息
     - 普通 IPv4 NAPT：从 foe 复制原始 5 元组，从 skb 获取 NAT 后 5 元组
   - ETH_P_IPV6：
     - NEXTHDR_UDP/TCP → 设置 etype=ETH_P_IPV6
     - IPv6 3T/5T/6RD 路由
     - V3 IPv6 SNAT：pkt_type 改为 IPV6_HNAPT
     - NEXTHDR_IPIP：DS-Lite/Map-E LAN→WAN
   - 其他（6RD LAN→WAN）
6. **填充 L2 信息**：ppe_fill_L2_info（DMAC/SMAC/PPPoE ID）
7. **填充 info block 2**：ppe_fill_info_blk（PSN/VLAN/CAH/timestamp/mcast/port_ag）
8. **确定目标端口（dp）**：
   - LAN/WAN → hnat_dsa_get_port + hnat_dsa_fill_stag + HNAT_GMAC_FP
   - EXT → NR_PDMA_PORT + act_dp 填入 ifindex
9. **QoS 处理**：
   - HQoS 模式：qid = skb->mark & MTK_QDMA_TX_MASK
   - PPPQ 模式：qid = port_id + gmac，ACK 包 qid+=6
   - DSCP 模式：qid = (dscp>>2) & mask
10. **设置 iblk2**：dp, port_mg, qid, fqos, tport_id(V3)
11. **WHNAT 处理**：
    - 非 WHNAT：bfib1.ttl=1, bfib1.state=BIND
    - WHNAT：act_dp |= UDF_HNAT_PRE_FILLED（标记为预填充，等 mtk_sw_nat_hook_tx 完成）
12. **写入硬件**：
    - wmb() 内存屏障
    - 先写 bfib1 以外的所有字段
    - wmb()
    - 再写 bfib1（设置 BIND 状态）
    - dma_wmb()
    - 重置 MIB 统计

#### 4.4.2 mtk_sw_nat_hook_tx()（WHNAT 路径, hnat_nf_hook.c:2244-2573）

WiFi 硬件加速路径，由 WiFi 驱动在 TX 时调用：
1. 检查 gmac_no 是否为 WDMA 端口
2. 检查表项状态：必须为 UNBIND + HIT_UNBIND_RATE_REACH + is_hnat_pre_filled
3. 填充 WiFi 信息（winfo: bssid/wcid, winfo_pao: usr_info/tid 等）
4. 更新 SMAC（WiFi 虚拟接口可能修改源 MAC）
5. VLAN tag 处理
6. 设置 dp = gmac_no（WDMA 端口号）
7. 清除 UDF_HNAT_PRE_FILLED
8. 写入硬件（同样的两步写策略）

#### 4.4.3 mtk_sw_nat_hook_rx()（WED RX 路径, hnat_nf_hook.c:2575-2593）

WED RX 路径处理：
- 检查 headroom 和 FROM_WED
- 设置 magic_tag = HNAT_MAGIC_TAG
- 根据 FOE_MAGIC_WEDx 设置 sport 为对应 WDMA 端口号

### 4.5 表项老化/刷新

#### 4.5.1 硬件老化

PPE 硬件自动执行老化扫描（SCAN_MODE=2）：
- TCP 绑定表项：TCP_DLTA=7 后老化
- UDP 绑定表项：UDP_DLTA=12 后老化
- FIN 状态表项：FIN_DLTA=1 后老化
- 未绑定表项：UNB_DLTA=3 后老化

#### 4.5.2 Keep Alive

- KA_T=1, TCP_KA=1, UDP_KA=1
- PPE 定期发送 keep-alive 包维持活跃流

#### 4.5.3 软件老化

- **hnat_reset_timestamp()**（V1.3 only, hnat.c:76-98）：每 4 小时重置所有绑定表项的时间戳
- **hnat_mcast_check_timestamp()**（V1.3 only, hnat_mcast.c:259-279）：每 10 秒检查静态组播表项
- **hnat_sma_build_entry()**（hnat.c:56-63）：SMA 模式重建，定期设置 SMA=FWD_CPU_BUILD_ENTRY

#### 4.5.4 表项清除

| 函数 | 触发条件 | 范围 |
|------|----------|------|
| foe_clear_all_bind_entries | hnat_disable_hook / NETDEV_GOING_DOWN | 所有 PPE 所有表项 |
| foe_clear_ethdev_bind_entries | NETDEV_CHANGE（链路 down） | 特定 GMAC/DSA 端口的表项 |
| foe_clear_entry | NETEVENT_NEIGH_UPDATE | 特定目的 IP 的表项 |
| entry_delete_by_mac | roaming（RTM_NEWNEIGH） | 特定 MAC 的表项 |
| entry_delete | debugfs 手动 | 单个表项 |

### 4.6 IPv4 vs IPv6 差异

| 方面 | IPv4 | IPv6 |
|------|------|------|
| 表项类型 | IPV4_HNAPT(0) / IPV4_HNAT(1) | IPV6_3T_ROUTE(4) / IPV6_5T_ROUTE(5) / IPV6_6RD(7) / IPV6_HNAPT(10, V3) |
| NAT 支持 | NAPT（IP+端口） | V3 才支持 IPv6 HNAPT/HNAT（SNAT/DNAT） |
| HASH 输入 | sip/dip/sport/dport | sip[4]/dip[4]/sport/dport |
| 隧道 | DS-Lite(IPv4 over IPv6) / MAP-E | 6RD(IPv6 over IPv4) |
| 5 元组 | sip+dip+sport+dport+proto | sip[4]+dip[4]+sport+dport |
| 默认开关 | 始终启用 | ipv6_en=true 时启用 |
| DSCP | iph->tos | ip6h->priority<<4 \| flow_lbl[0]>>4 |

### 4.7 VLAN/桥接处理

#### 4.7.1 VLAN tag 处理

- `bfib1.vlan_layer`：VLAN 层数（0=无VLAN, 1=单层, 2=双层）
- `bfib1.vpm`：0=ethertype remark, 1=0x8100
- `vlan1`/`vlan2`：VLAN tag 值
- `etype`：ethertype 或 DSA special tag

在 skb_to_hnat_info 中：
- 如果 skb_vlan_tagged，vlan_layer += 1
- hw_path->vlan_id 填入 vlan1
- DSA 场景：hnat_dsa_fill_stag 填入 special tag

#### 4.7.2 桥接处理

bridge hook（br_nf_local_in / br_nf_local_out / pong_hqos_handler）：
- 桥接流量在 br_nf_local_in 中设置 iif
- HQoS 模式下通过 HQOS_MAGIC_TAG(0x5678) 携带 entry index
- br_nf_local_out 处理 CPU→GE 的桥接流量（do_hnat_cpu_to_ge）
- pong_hqos_handler 处理 EXT→GE2 和 GE→EXT 的桥接快速路径

#### 4.7.3 DSA Special Tag（hnat_stag.c）

```c
int hnat_dsa_fill_stag(const struct net_device *netdev,
                       struct foe_entry *entry,
                       struct flow_offload_hw_path *hw_path,
                       u16 eth_proto, int mape)
```
- 从 DSA port 的 `reg` 属性获取端口号
- dsa_tag = BIT(port_index)
- 如果已有 vlan_layer，dsa_tag |= BIT(8)（VLAN 存在指示）
- 填入 entry->etype
- 设置 bfib1.vpm = 0

### 4.8 VPN/隧道处理

#### 4.8.1 DS-Lite（IPv4 over IPv6 隧道）

- WAN→LAN：pkt_type=IPV4_DSLITE，从 foe 复制隧道 IPv6 地址，bfib1.rmt=1
- LAN→WAN：在 mtk_hnat_ipv6_nf_local_out 中设置 pkt_type=IPV4_DSLITE，从 skb 获取隧道 IPv6 地址
- PPE_FLOW_CFG 中 BIT_IPV4_DSL_EN 使能

#### 4.8.2 MAP-E（IPv4 over IPv6 隧道 + NAT）

- 仅 V2/V3 支持（BIT_IPV4_MAPE_EN）
- 比 DS-Lite 多了 new_sip/new_dip/new_sport/new_dport（NAT 后地址）
- mape_toggle 控制切换 DS-Lite / MAP-E
- 在 hnat_mape_toggle_write 中切换 PPE_FLOW_CFG 的 BIT_IPV4_DSL_EN

#### 4.8.3 6RD（IPv6 over IPv4 隧道）

- LAN→WAN：pkt_type=IPV6_6RD
- 填入 tunnel_sipv4/tunnel_dipv4/hdr_chksum/ttl/dscp/flag
- per_flow_6rd_id=1

#### 4.8.4 464XLAT

- xlat_toggle 控制
- mtk_464xlat_post_process：根据 IPv4/IPv6 协议判断 l2w 方向
- 维护 map46 链表（IPv4↔IPv6 映射）
- 支持 prefix 和 pfx_len 配置

#### 4.8.5 IPsec/XFRM

- mtk_hnat_accel_type()：dst_xfrm(dst) 返回 0（不加速）
- 第一轮 XFRM 流量不加速

#### 4.8.6 L2TP

- 在 pre_routing 中检查 ndo_flow_offload_check 的 DEV_PATH_TNL 标志
- 如果是隧道，设 alg=1（不加速）

### 4.9 与 WED/WARP 交互

#### 4.9.1 WED 接口标识

- FOE_MAGIC_WED0(0x78) / WED1(0x79) / WED2(0x7A)
- mtk_sw_nat_hook_rx：WED RX 时设置 sport 为 WDMA 端口号
- mtk_sw_nat_hook_tx：WDMA TX 时填充 WiFi winfo 并绑定表项

#### 4.9.2 WHNAT 流程

1. POST_ROUTING 中 skb_to_hnat_info 预填充表项（act_dp |= UDF_HNAT_PRE_FILLED）
2. 表项不设 BIND 状态，等 WiFi 驱动调用
3. WiFi TX 时 mtk_sw_nat_hook_tx 被调用
4. 填充 WiFi 信息（winfo/winfo_pao: bssid/wcid/usr_info/tid 等）
5. 设置 dp = WDMA 端口号
6. 清除 UDF_HNAT_PRE_FILLED，设置 state=BIND
7. 写入硬件

#### 4.9.3 WDMA 端口映射

- mtk_get_wdma_tx_port：所有 WDMA(0/1/2) → NR_PPE0_PORT(3)
- mtk_get_wdma_rx_port：WDMA0→NR_WDMA0_PORT(8), WDMA1→NR_WDMA1_PORT(9), WDMA2→NR_WDMA2_PORT(13)
- mtk_set_wdma_pse_port_state：通过 MTK_FE_GLO_CFG 控制 WDMA PSE 端口 up/down

### 4.10 ext_if 注册机制

#### 4.10.1 extdev_entry 结构

```c
struct extdev_entry {
    char name[IFNAMSIZ];    // 接口名
    struct net_device *dev; // net_device 指针
    u16 vlan_id;            // VLAN ID（未使用）
};
```

#### 4.10.2 注册流程

1. **DTS 静态注册**：hnat_probe 中解析 `ext-devices` 属性，创建 extdev_entry 但 dev=NULL
2. **netdevice notifier 动态绑定**：NETDEV_UP 事件时 extif_set_dev 匹配接口名
3. **前缀匹配**：extif_prefix_match 按前缀匹配未注册的接口
4. **WiFi hook 注册**：mtk_ppe_dev_register_hook 将 WiFi 接口加入 wifi_hook_if 表

#### 4.10.3 快速路径函数

| 函数 | 方向 | 触发条件 |
|------|------|----------|
| do_hnat_ext_to_ge | EXT→GE | do_ext2ge_fast_try（IS_EXT && !is_from_extge） |
| do_hnat_ext_to_ge2 | EXT→GE2 | do_ext2ge_fast_learn（sport=PDMA/QDMA && vlan_id 匹配） |
| do_hnat_ge_to_ext | GE→EXT | do_ge2ext_fast（is_hashed && reason==HIT_BIND_FORCE_TO_CPU） |
| do_hnat_cpu_to_ge | CPU→GE | 桥接 output 时 "ra" 接口 |

#### 4.10.4 act_dp 的 UDF 用途

- `UDF_PINGPONG_IFIDX` = GENMASK(6,0)：存储外部接口的 ifindex
- `UDF_HNAT_PRE_FILLED` = BIT(7)：标记 WHNAT 预填充

---

## 5. hnat_debugfs.c 调试接口

### 5.1 debugfs 文件完整列表

在 `/sys/kernel/debug/hnat/` 下创建以下文件：

| # | 文件名 | 权限 | 读 | 写 | 用途 |
|---|--------|------|----|----|------|
| 1 | `regdump0` | 0444 | regset32 | - | PPE0 寄存器转储 |
| 2 | `regdump1` | 0444 | regset32 | - | PPE1 寄存器转储 |
| 3 | `regdump2` | 0444 | regset32 | - | PPE2 寄存器转储 |
| 4 | `all_entry` | 0444 | hnat_debug_show | - | 所有 FOE 表项（全 PPE） |
| 5 | `external_interface` | 0444 | hnat_ext_show | - | 外部接口列表 |
| 6 | `whnat_interface` | 0444 | hnat_whnat_show | hnat_whnat_write | WiFi hook 接口列表/注册 |
| 7 | `cpu_reason` | 0444 | cpu_reason_read | cpu_reason_write | CPU reason 计数/跟踪 |
| 8 | `hnat_entry` | 0444 | hnat_entry_read | hnat_entry_write | 表项列表/查询/删除 |
| 9 | `hnat_stats` | 0444 | hnat_stats_read | - | 表项统计计数 |
| 10 | `hnat_setting` | 0444 | hnat_setting_read | hnat_setting_write | CR 转储/参数配置 |
| 11 | `mcast_table` | 0444 | mcast_table_dump | - | 组播表转储 |
| 12 | `hook_toggle` | 0444 | hnat_hook_toggle_read | hnat_hook_toggle_write | hook 开关 |
| 13 | `mape_toggle` | 0444 | hnat_mape_toggle_read | hnat_mape_toggle_write | MAP-E/DS-Lite 切换 |
| 14 | `qos_toggle` | 0444 | hnat_qos_toggle_read | hnat_qos_toggle_write | QoS 模式切换 |
| 15 | `hnat_version` | 0444 | hnat_version_read | - | 软硬件版本 |
| 16 | `hnat_ppd_if` | 0444 | hnat_ppd_if_read | hnat_ppd_if_write | PPD 接口设置 |
| 17 | `static_entry` | 0444 | hnat_static_entry_read | hnat_static_entry_write | 静态表项注入 |
| 18 | `xlat_toggle` | 0444 | hnat_xlat_toggle_read | hnat_xlat_toggle_write | 464XLAT 开关 |
| 19 | `xlat_cfg` | 0444 | hnat_xlat_cfg_read | hnat_xlat_cfg_write | 464XLAT 配置 |
| 20 | `qdma_sch{0-3}` | symlink | - | - | → /sys/kernel/debug/mtketh/qdma_sch{N} |
| 21 | `qdma_txq{0-63}` | symlink | - | - | → /sys/kernel/debug/mtketh/qdma_txq{N} |

### 5.2 hnat_setting

#### 5.2.1 读（hnat_setting_read）

转储 PPE 寄存器，从偏移 0x000 到 0x4FC（319*4 字节），每行 4 个 32 位寄存器。

#### 5.2.2 写（cr_set_func[] 数组, hnat_debugfs.c:953-961）

格式：`echo [type] [option] > hnat_setting`

| type | 函数 | option 范围 | 说明 |
|------|------|------------|------|
| 0 | cr_set_usage | 0~7 | 设置 debug_level |
| 1 | binding_threshold | 0~65535 | 设置绑定阈值（PPE_BNDR） |
| 2 | tcp_bind_lifetime | 0~65535 | TCP 绑定寿命（TCP_DLTA） |
| 3 | fin_bind_lifetime | 0~65535 | FIN 绑定寿命（FIN_DLTA） |
| 4 | udp_bind_lifetime | 0~65535 | UDP 绑定寿命（UDP_DLTA） |
| 5 | tcp_keep_alive | 0~255 | TCP Keep Alive 间隔（TCP_KA） |
| 6 | udp_keep_alive | 0~255 | UDP Keep Alive 间隔（UDP_KA） |
| 7 | set_nf_update_toggle | 0~1 | nf_conntrack 计数器更新开关 |
| 8 | set_ipv6_toggle | 0~1 | IPv6 加速开关 |
| 9 | set_guest_toggle | 0~1 | Guest WiFi(ra1/rax1) 加速开关 |
| 10 | set_dscp_toggle | 0~1 | DSCP QoS 开关 |
| 11 | bind_rate_setting | 1~30 | 绑定速率（pps） |
| 12 | set_macvlan_support | 0~1 | MAC VLAN 支持开关 |

### 5.3 表项查询/清除

#### 5.3.1 hnat_entry（entry_set_func[] 数组, hnat_debugfs.c:942-951）

格式：`echo [type] [option] > hnat_entry`

| type | 函数 | 说明 |
|------|------|------|
| 0 | entry_set_usage | 显示用法 |
| 1 | entry_set_state | 设置跟踪状态（0:invalid 1:unbind 2:bind 3:fin） |
| 2 | wrapped_ppe0_entry_detail | 显示 PPE0 指定表项 |
| 3 | wrapped_ppe0_entry_delete | 删除 PPE0 指定表项（-1=清除全部） |
| 4 | wrapped_ppe1_entry_detail | 显示 PPE1 指定表项 |
| 5 | wrapped_ppe1_entry_delete | 删除 PPE1 指定表项 |
| 6 | wrapped_ppe2_entry_detail | 显示 PPE2 指定表项 |
| 7 | wrapped_ppe2_entry_delete | 删除 PPE2 指定表项 |

读 `cat hnat_entry` 显示所有匹配 dbg_entry_state 的表项摘要。

#### 5.3.2 all_entry

显示所有非零状态表项（debug_level>=7 时显示全部），包括：
- 地址、PPE ID、索引、状态、类型
- 5 元组信息（原始+NAT 后）
- MAC 地址、VLAN、etype、info_blk1/2
- per_flow_accounting 时显示 bytes/packets

#### 5.3.3 hnat_stats

```
PPE_NUM=3
ALL_PPE0=32768
BIND_PPE0=123
ALL_PPE1=32768
BIND_PPE1=45
...
```

#### 5.3.4 static_entry（静态表项注入）

格式（V3）：
```
echo $0 $1 $2 ... $15 > static_entry
$0:  HASH        (十进制，-1=自动计算)
$1:  INFO1       (十六进制)
$2:  ING SIPv4   (十六进制)
$3:  ING DIPv4   (十六进制)
$4:  ING SP      (十六进制)
$5:  ING DP      (十六进制)
$6:  INFO2       (十六进制)
$7:  EG SIPv4    (十六进制)
$8:  EG DIPv4    (十六进制)
$9:  EG SP       (十六进制)
$10: EG DP       (十六进制)
$11: DMAC        (00:11:22:33:44:55)
$12: SMAC        (00:11:22:33:44:55)
$13: TPORT IDX   (十六进制, V3 only)
$14: TOPS ENTRY  (十六进制, V3 only)
$15: CDRT IDX    (十六进制, V3 only)
```

支持 IPV4_HNAPT 和 IPV6_5T_ROUTE 两种类型。HASH 冲突时自动 +1 寻找空位（最多 4 次冲突）。

### 5.4 QoS toggle

#### 5.4.1 qos_toggle 写接口

| 输入 | 模式 | 说明 |
|------|------|------|
| `0` | 禁用 | qos_toggle=0, dl/ul_toggle=0, hnat_qos_disable() |
| `1` | HQoS 双向 | qos_toggle=1, dl/ul_toggle=1 |
| `1 uplink` | HQoS 仅上行 | qos_toggle=1, ul=1, dl=0 |
| `1 downlink` | HQoS 仅下行 | qos_toggle=1, dl=1, ul=0 |
| `2` | PPPQ | qos_toggle=2, dl/ul=1, hnat_qos_pppq_enable() |
| `3` | 用法 | 显示帮助 |

#### 5.4.2 QoS 实现

- `HQOS_FLAG(dev, skb, qid)`：判断是否需要 QoS
  - IS_HQOS_UL_MODE && IS_WAN(dev)：上行
  - IS_HQOS_DL_MODE && IS_LAN_GRP(dev)：下行
  - IS_PPPQ_MODE && IS_PPPQ_PATH(dev, skb)：PPPQ
- `hnat_qos_shaper_ebl(id, enable)`：配置 QTX_SCH 寄存器
- PPPQ 模式：6 个端口队列，ACK 包分配高优先级队列（qid+=6）
- V3 额外支持 tport_id 字段区分 QoS 路径

### 5.5 老化时间调整

通过 hnat_setting 接口：
- type 2：tcp_bind_lifetime → PPE_BND_AGE_1.TCP_DLTA
- type 3：fin_bind_lifetime → PPE_BND_AGE_1.FIN_DLTA
- type 4：udp_bind_lifetime → PPE_BND_AGE_0.UDP_DLTA
- type 5：tcp_keep_alive → PPE_KA.TCP_KA
- type 6：udp_keep_alive → PPE_KA.UDP_KA
- type 11：bind_rate_setting → PPE_BNDR.BIND_RATE（1~30 pps）

### 5.6 hook toggle

- `echo 1 > hook_toggle`：hnat_enable_hook() + PPPQ shaper
- `echo 0 > hook_toggle`：hnat_disable_hook() + PPPQ shaper 禁用
- `cat hook_toggle`：显示 enabled/disabled

### 5.7 其他接口

#### 5.7.1 hnat_get_ppe_hash()（软件 HASH 计算, hnat_debugfs.c:2706-2742）

```c
// IPv4: hv1=sport<<16|dport, hv2=dip, hv3=sip
// IPv6: hv1=sip3^dip3^(sport<<16|dport), hv2=sip2^dip2^dip0, hv3=sip1^dip1^sip0
hash = (hv1 & hv2) | ((~hv1) & hv3);
hash = (hash >> 24) | ((hash & 0xffffff) << 8);
hash ^= hv1 ^ hv2 ^ hv3;
hash ^= hash >> 16;
hash <<= 2;
hash &= foe_etry_num - 1;
```

#### 5.7.2 read_mib() / hnat_get_count()

- read_mib：通过 PPE_MIB_SER_CR 读取硬件 MIB 计数器
  - V3：bytes = R0 + (R1<<32), packets = R2 + (R3<<32)
  - V1/V2：bytes = R0 + (R1&0xffff)<<32, packets = (R1>>16) + (R2&0xffffff)<<16
- hnat_get_count：读取并累加到 acct 数组，返回差值

#### 5.7.3 cpu_reason

读：显示各 CPU reason 的计数（读后清零）
写：`echo 1 <reason>` 跟踪指定 reason 的表项（debug_level=7）

---

## 6. hnat_stag.c STAG 处理

### 6.1 hnat_dsa_get_port()（65 行, 第 9-21 行）

```c
int hnat_dsa_get_port(struct net_device **dev) {
    struct dsa_port *dp = dsa_port_from_netdev(*dev);
    *dev = dp->cpu_dp->master;  // 返回 master 设备
    return dp->index;            // 返回 DSA 端口索引
}
```

### 6.2 hnat_dsa_fill_stag()（第 22-65 行）

填充 DSA Special Tag 到 FOE 表项：
1. 获取 DSA port 的 `reg` 属性作为 port_index
2. MAPE LAN→WAN 场景不添加 STAG
3. dsa_tag = BIT(port_index)
4. 如果已有 vlan_layer，dsa_tag |= BIT(8)（表示 VLAN 存在）
5. 填入 entry->etype（IPv4 或 IPv6 表项）
6. 设置 bfib1.vpm = 0

---

## 7. hnat_mcast.c 组播加速

### 7.1 组播表结构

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

### 7.2 MAC 地址生成

```c
// IPv4 组播：mac_lo=0x0100, mac_hi=swab32((ip4 & 0xfffffe00) + 0x5e)
//   即 01:00:5e:xx:xx:xx
// IPv6 组播：mac_lo=0x3333, mac_hi=swab32(ip6.s6_addr32[3])
//   即 33:33:xx:xx:xx:xx
```

### 7.3 IGMP snooping 集成

通过 netlink RTMGRP_MDB 监听桥接组播数据库（MDB）变化：
1. `hnat_mcast_netlink_open()`：创建 NETLINK_ROUTE socket，绑定 RTMGRP_MDB 组
2. `hnat_mcast_nlmsg_rcv()`：数据就绪回调，调度 workqueue
3. `hnat_mcast_nlmsg_handler()`：解析 RTM_NEWMDB / RTM_DELMDB 消息
4. `hnat_mcast_table_update()`：更新组播组表

### 7.4 组播转发逻辑

```
hnat_mcast_table_update():
  RTM_NEWMDB:
    IS_LAN/IS_WAN → eif++
    其他 → oif++
  RTM_DELMDB:
    IS_LAN/IS_WAN → eif--
    其他 → oif--

  转发端口决策：
    eif && oif → mc_port = MCAST_TO_PDMA || MCAST_TO_GDMA1（CPU + GDMA1）
    only oif   → mc_port = MCAST_TO_PDMA（仅 CPU）
    only eif   → mc_port = MCAST_TO_GDMA1（仅 GDMA1）
    eif==0 && oif==0 → 清除表项
```

### 7.5 PPE 组播寄存器配置

`set_hnat_mtbl()`：
- index < 0x10：使用 PPE_MCAST_H_0 + index*8 / PPE_MCAST_L_0 + index*8
- index >= 0x10：使用 fe_base + PPE_MCAST_H_10 + (index-0x10)*8

PPE 组播端口映射（hnat_mcast_enable）：
- MC_P0_PPSE=0 → PDMA
- MC_P1_PPSE=1 → GMAC1
- MC_P2_PPSE=2 → GMAC2
- MC_P3_PPSE=5 → QDMA

### 7.6 V1.3 组播时间戳检查

`hnat_mcast_check_timestamp()`（每 10 秒）：
- 遍历所有静态（sta=1）组播表项
- 比较表项 m_timestamp 与当前 foe_timestamp
- 差值超过 20 则删除表项

---

## 8. 编译/运行时影响分析

### 8.1 编译依赖

- 必须启用 `CONFIG_NET_MEDIATEK_HNAT`
- `CONFIG_MEDIATEK_NETSYS_V3` 定义后启用 V3 特性（3 PPE、128B 表项、IPv6 HNAPT、MAP-E/MAP-T、tport_id/tops_entry/cdrt_id）
- `CONFIG_NET_DSA_MT7530` 启用 DSA STAG 支持
- 依赖 `mtk_eth_soc.h` 中的 mtk_mac/MTK_GMACx_ID 等定义
- 依赖 `mtk_eth_reset.h` 中的 MTK_FE_RESET_NAT_DONE 事件

### 8.2 运行时内存

- FOE 表：32768 * sizeof(foe_entry) = 32768 * 128 = 4MB（V3, 单 PPE）
- 3 个 PPE：最多 12MB FOE 表
- MIB 表：32768 * sizeof(mib_entry) = 32768 * 16 = 512KB（单 PPE）
- acct 数组：32768 * sizeof(hnat_accounting) = 32768 * 16 = 512KB（单 PPE）

### 8.3 DTS 要求

需要的 DTS 属性：
- `compatible = "mediatek,mtk-hnat_v5"`（MT7988）
- `mtketh-wan`：WAN 接口名
- `mtketh-lan`：LAN 接口名
- `mtketh-lan2`：LAN2 接口名
- `mtketh-ppd`：PPD 接口名
- `mtketh-max-gmac`：GMAC 数量
- `mtketh-ppe-num`：PPE 数量（MT7988 = 3）
- `mtkdsa-wan-port`：WAN DSA 端口号（可选）
- `ext-devices`：外部设备列表（可选）
- `ext-devices-prefix`：外部设备前缀（可选）
- reg：Frame Engine 寄存器地址范围

### 8.4 TL-7DR7230 v2 特有修改

hnat_nf_hook.c 文件头有 rz 修改标记（v7.0 HNAT PPD NULL pointer fix）：
- `ppd_dev_setting()` 函数（第 353-403 行）：br-lan 未建立时遍历桥接子接口和 eth2/eth1/eth0 设置 g_ppdev
- `get_dev_from_index()` 中 `if (index == 1234) dev = ppd_dev` 特殊处理
- `do_hnat_mape_w2l_fast()` 中增加 g_ppdev NULL 检查
- `extern struct net_device *ppd_dev` 全局变量

---

## 9. 排障索引

### 9.1 加速不工作

| 症状 | 检查位置 | 原因 |
|------|----------|------|
| 表项数为 0 | `cat /sys/kernel/debug/hnat/hnat_stats` | hook 未注册或 PPE 未使能 |
| 表项全 UNBIND | `cat /sys/kernel/debug/hnat/hnat_entry` | 绑定速率未达到 30pps，或 BIND_RATE 设置过高 |
| reason=UN_HIT(0x0D) | `cat /sys/kernel/debug/hnat/cpu_reason` | PPE 未命中，检查 HASH 配置 |
| reason=HIT_UNBIND_RATE_REACH 但不 BIND | skb_to_hnat_info 返回 0 | 检查 is_ppe_support_type、ALG、XFRM |
| reason=HIT_BIND_FORCE_TO_CPU | do_ge2ext_fast | ext_if 配置问题或 act_dp ifindex 错误 |
| ALG=1 | hnat_set_alg | 有 conntrack helper 或隧道接口 |
| magic_tag 无效 | is_magic_tag_valid | headroom 被覆盖或空间不足 |
| IPv6 不加速 | set_ipv6_toggle | ipv6_en=false（默认 true） |
| Guest WiFi 不加速 | set_guest_toggle | guest_en=false 或 ra1/rax1 未注册 |
| XFRM 流不加速 | mtk_hnat_accel_type | IPsec 策略阻止（设计如此） |
| skb->mark==0x99 | mtk_hnat_nf_post_routing | HNAT_EXCEPTION_TAG 标记跳过 |

### 9.2 表项错误

| 症状 | 检查位置 | 原因 |
|------|----------|------|
| DMAC/SMAC 错误 | ppe_fill_L2_info / hnat_ipv4_get_nexthop | neighbour 表未更新或无效 MAC |
| DSA tag 缺失 | hnat_dsa_fill_stag | DSA 未启用或 port_reg 属性缺失 |
| VLAN tag 错误 | skb_to_hnat_info VLAN 处理段 | vlan_layer/vpm 设置不正确 |
| dp 端口错误 | skb_to_hnat_info dp 决策段 | 接口类型判断错误（IS_LAN/IS_WAN/IS_EXT） |
| WHNAT 表项不 BIND | mtk_sw_nat_hook_tx | WiFi 驱动未调用 hook 或 gmac_no 不匹配 |
| QID 错误 | skb_to_hnat_info QoS 段 | skb->mark 或 DSCP 设置不正确 |

### 9.3 性能低

| 症状 | 检查位置 | 原因 |
|------|----------|------|
| 大量 KEEPALIVE 包到 CPU | reason=HIT_BIND_KEEPALIVE_DUP_OLD_HDR | 流量持续但 PPE 反复 keep-alive |
| 表项频繁老化 | tcp/udp_bind_lifetime | 老化时间太短 |
| BIND_RATE 太高 | `echo 11 30 > hnat_setting` | 默认 30pps，低速率流无法绑定 |
| 缓存未启用 | hnat_cache_ebl | 检查 PPE_CAH_CTRL.CAH_EN |
| MIB 读取频繁 | read_mib | per_flow_accounting 开销 |
| FOE 表太小 | DEF_ETRY_NUM | DMA 分配失败导致表减半 |

### 9.4 关键调试命令

```bash
# 查看 HNAT 版本
cat /sys/kernel/debug/hnat/hnat_version

# 查看所有表项
cat /sys/kernel/debug/hnat/all_entry

# 查看统计
cat /sys/kernel/debug/hnat/hnat_stats

# 查看 CPU reason 计数
cat /sys/kernel/debug/hnat/cpu_reason

# 查看特定表项（PPE0 index=100）
echo 2 100 > /sys/kernel/debug/hnat/hnat_entry

# 删除特定表项
echo 3 100 > /sys/kernel/debug/hnat/hnat_entry

# 清除所有表项
echo 3 -1 > /sys/kernel/debug/hnat/hnat_entry

# 设置 debug_level=7（最详细）
echo 0 7 > /sys/kernel/debug/hnat/hnat_setting

# 跟踪特定 CPU reason
echo 1 15 > /sys/kernel/debug/hnat/cpu_reason

# 查看 PPE 寄存器
cat /sys/kernel/debug/hnat/hnat_setting

# 开关 HNAT hook
echo 1 > /sys/kernel/debug/hnat/hook_toggle  # 启用
echo 0 > /sys/kernel/debug/hnat/hook_toggle  # 禁用

# 设置绑定速率
echo 11 10 > /sys/kernel/debug/hnat/hnat_setting  # 10pps

# 开关 QoS
echo 1 > /sys/kernel/debug/hnat/qos_toggle        # HQoS 双向
echo 2 > /sys/kernel/debug/hnat/qos_toggle        # PPPQ
echo 0 > /sys/kernel/debug/hnat/qos_toggle        # 禁用

# 设置 PPD 接口
echo eth0 > /sys/kernel/debug/hnat/hnat_ppd_if

# 注入静态表项
echo -1 0x01060000 0xC0A80101 0xC0A80102 0x1234 0x5678 0x00000000 0xC0A80103 0xC0A80104 0x9ABC 0xDEF0 00:11:22:33:44:55 66:77:88:99:AA:BB > /sys/kernel/debug/hnat/static_entry
```

---

## 10. 值得注意的发现

### 10.1 PPE_MCAST_H_E 寄存器偏移重复

hnat.h:81 `#define PPE_MCAST_H_E 0xE0`，但 hnat.h:80 `#define PPE_MCAST_L_E 0xFC`，而 `PPE_MCAST_H_D = 0xF8`。看起来 PPE_MCAST_H_E 应该是 0x100 而非 0xE0（与 PPE_MCAST_L_E 不连续）。但实际上 PPE_MCAST_H_E 和 PPE_MCAST_H_A(0xE0) 是同一个偏移值，这可能是一个 bug 或者硬件特殊设计。

### 10.2 set_hnat_mtbl 中的写值错误

hnat_mcast.c:98 `writel(mcast_h.u.value, reg)` 应该是 `writel(mcast_l.addr, reg)`，当前写的是 mcast_h 的值到 mcast_l 的寄存器。这是 index >= 0x10 的分支。

### 10.3 ppd_dev 全局变量

hnat_nf_hook.c:59 `extern struct net_device *ppd_dev` 引用了一个外部全局变量，该变量应该在以太网驱动或其他地方定义。这是 TL-7DR7230 v2 特有的修改。

### 10.4 mcast 平台数据全为 false

所有 5 个平台数据变体的 mcast 字段都是 false，意味着组播加速在当前代码中不会被 hnat_probe 自动启用。需要手动通过 `cr_set_field(PPE_GLO_CFG, MCAST_TB_EN, 1)` 启用。

### 10.5 V3 版本 compatible 匹配问题

`compatible = "mediatek,mtk-hnat"` 匹配 hnat_data_v3（V1.3），而非 hnat_data_v5（V3）。MT7988 必须使用 `compatible = "mediatek,mtk-hnat_v5"` 才能获得 V3 特性（3 PPE、128B 表项、per_flow_accounting 等）。

### 10.6 hnat_reset_timestamp 仅 V1.3

时间戳重置定时器仅对 V1.3（MT7629）启用，V2/V3 不需要。4 小时周期重置所有绑定表项的时间戳，防止时间戳回绕导致老化异常。

### 10.7 ppe_fill_info_blk 中的 V2/V3 port_ag 差异

V2/V3 的 port_ag 设为 0xF，V1 设为 0x3F。这影响 PPE 的端口统计分组。

### 10.8 skb_to_hnat_info 的两步写入策略

为防止硬件在表项写入过程中读到不一致的数据，采用两步写入：
1. 先写 bfib1 以外的所有字段（wmb 屏障）
2. 再写 bfib1（设置 state=BIND）

### 10.9 hnat_mcast_table_update 中的逻辑或错误

hnat_mcast.c:160 `group->mc_port = (MCAST_TO_PDMA || MCAST_TO_GDMA1)` 使用了逻辑或 `||` 而非按位或 `|`。`MCAST_TO_PDMA(1) || MCAST_TO_GDMA1(2)` 结果为 1（true），而非 3（1|2）。这意味着 eth+wifi 同时在组播组时，mc_port 只会设为 1（仅 PDMA/CPU），不会转发到 GDMA1。

### 10.10 debugfs 文件权限

所有 debugfs 文件权限设为 0444（只读），但 file_operations 中定义了 write 函数。这意味着 write 接口仍然可用（debugfs 不强制检查权限）。

### 10.11 whnat_adjust_nf_hooks 仅调整 hook 位置

WHNAT 模式下不增加新的 hook，只是将 bridge hook 的挂载点从 LOCAL_IN/LOCAL_OUT 调整为 PRE_ROUTING/POST_ROUTING，以适应 WiFi 数据路径。

### 10.12 FOE 表大小自适应

hnat_start 中从 DEF_ETRY_NUM_CFG（TABLE_32K）开始尝试 DMA 分配，失败则表项数减半重试。etry_num_cfg 会记录最终成功分配的配置值，后续用于 PPE_TB_CFG.TB_ETRY_NUM 设置。

### 10.13 do_hnat_cpu_to_ge 中的 VID 硬编码

hnat_nf_hook.c:1002 `(1234 & VLAN_VID_MASK)` 硬编码 VID=1234，配合 get_dev_from_index 中的 `if (index == 1234) dev = ppd_dev` 实现 CPU→PPD 的特殊转发路径。

### 10.14 V3 新增的 tport_id/tops_entry/cdrt_id

V3 版本在每个表项末尾新增了 tport_id(4bit)、tops_entry(6bit)、cdrt_id(8bit) 字段，用于 TOPS（Traffic Offload Processor System）和网络处理器卸载路径选择。

### 10.15 entry_delete 的 memset 清零

entry_delete 使用 memset 清零整个表项（而非仅设 state=INVALID）。这在 PPE 硬件看来等同于 INVALID 状态（state=0），但与 foe_clear_all_bind_entries 的方式不同（后者设 state=INVALID 并更新 time_stamp）。

---

> 本笔记基于源码逐行阅读，覆盖全部 9764 行代码。所有函数签名、结构体定义、宏值均来自源码原文。
