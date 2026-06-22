# REREAD 07：MTK PPE V3 表项结构详解（HNAT V3 / NETSYS V3 / mt7988）

> 仓库：`tmp/v8.1-work` @ `61b1f2d7`
> 来源 A：研究报告 `docs/05-research/MTK_AP_Data_Path_Offload_Panorama.md` 第 3.4 节，行 513-731（重点 3.4.4 行 701-728）
> 来源 B：仓内内核驱动 `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat.h`（1351 行）行 1-240、240-540、650-870、880-1010、1010-1160
> 来源 C：`mtk_hnat/hnat.c` 行 355-364（V3 表项大小寄存器配置）、行 470-480 / 600-610 / 720-725 / 770-780（FOE table 大小、回退分配、初始化）
> 来源 D：`mtk_hnat/hnat_debugfs.c` 行 1600-1780（`dbg_dump_entry()` 一行输出）、行 1805-1850（`hnat_entry_read()` 主循环）、行 2706-2742（`hnat_get_ppe_hash()` 完整算法）
>
> **避免重复**：本篇不展开 `hnat_winfo` / `hnat_winfo_pao` 的逐位语义（已在 REREAD_02 第 1 节详述）、不展开 FOE 状态机 BIND/UNBIND/INVALID/FIN 触发条件（已在 REREAD_02 第 2 节详述）、不展开 WED hook / EXPORT_SYMBOL（已在 REREAD_03 详述）。本篇聚焦"表项整体字节布局 + 版本差异 + 条目类型 + hash + aging/counter + debugfs 输出对照"。
>
> 用途：v8.1 上设备后 `cat /sys/kernel/debug/hnat/hnat_entry` 输出排查的字段速查。

---

## 0. 报告本节信息密度评估

研究报告 3.4.4 节（行 701-728）实际只展开了 `hnat_winfo` / `hnat_winfo_pao` 两个嵌入式子结构的位定义（与 REREAD_02 第 1 节 100% 重叠），**没有覆盖**：整体表项字节布局、各条目类型差异、hash 算法、aging/counter 字段位置、表大小、SRAM 映射方式。

→ 本文以仓内 `hnat.h` 内核驱动头文件为权威信息源，把这些缺口补齐，作为 v8.1 调试储备最后一项 P1。

---

## 1. PPE 表项总览

### 1.1 表项大小（按 NETSYS 版本分档）

| HNAT 版本 | NETSYS 版本 | 对应芯片 | 表项大小 | `PPE_TB_CFG.TB_ENTRY_SIZE` 寄存器值 | 仓内宏 |
|---|---|---|---|---|---|
| `MTK_HNAT_V1_1/V1_2/V1_3` | V1 | mt7621 / mt7622 / mt7629 | **80 字节** | `1` | `ENTRY_80B` |
| `MTK_HNAT_V2` | V2 | mt7981 / mt7986 | **96 字节** | `1`（与 V1 同值，硬件按 NETSYS 解释） | `ENTRY_96B` |
| `MTK_HNAT_V3` | V3 | **mt7988（本仓 TL-7DR7230 v2）** | **128 字节** | `0` | `ENTRY_128B` |

来源：`hnat.h:1016-1018` 宏定义 + `hnat.c:355-364` 寄存器配置代码。`ENTRY_80B` 与 `ENTRY_96B` 寄存器值同为 `1`，硬件按 NETSYS 版本解释 → 注意：寄存器值不能直接反推表项大小，必须结合 NETSYS 版本判断。

### 1.2 表内最大条目数

`hnat.h:866-871`：

```c
#define DEF_ETRY_NUM        32768
#define DEF_ETRY_NUM_CFG    TABLE_32K
/* feasible: 32768, 16384, 8192, 4096, 2048, 1024
 * cfg:      TABLE_32K, TABLE_16K, TABLE_8K, TABLE_4K, TABLE_2K, TABLE_1K
 */
```

→ V3 默认 **32K 条目**（每条 128 B），单 PPE 表占 SRAM **4 MiB**；本仓 `mt7988d` 启用 3 个 PPE（`MAX_PPE_NUM=3`，`hnat.h:875-876`），最坏占用 12 MiB SRAM。

回退策略：`hnat.c:475-477` 在 `dma_alloc_coherent()` 失败时把 `foe_etry_num` 减半重试（32K → 16K → 8K …），同时减小 `etry_num_cfg`。

### 1.3 地址映射到 SRAM 的方式

- DMA 分配：`hnat.c:473-490` 用 `dma_alloc_coherent(dev, foe_etry_num * sizeof(struct foe_entry), &foe_table_dev[ppe_id], GFP_KERNEL)` 分配一致性内存，CPU 侧地址放 `foe_table_cpu[ppe_id]`，PPE 硬件侧物理地址写入 `PPE_TB_BASE` 寄存器（`hnat.h:39`，offset `0x20`）。
- 一致性内存映射使得 PPE 硬件 DMA 写入计数器/timestamp 后，CPU 读 `foe_table_cpu[ppe_id][hash]` 立即可见，无需缓存刷新。
- 表项物理基址通过 PPE 寄存器 `PPE_TB_BASE` 告诉硬件，hash 索引由硬件按 hash 函数（见第 5 节）算出后乘以 128 B 寻址表项。

---

## 2. V3 表项完整字节布局（128 B / 32 dword）

V3 表项是一个 union：所有条目类型共享前 4 字节 `info_blk1`（state 在其中），后续字段按 `pkt_type` 解释为不同 IP 类型结构。

### 2.1 公共头（所有条目类型一致）：byte 0-3 = `info_blk1`

byte 0-3 是 `union { struct hnat_bind_info_blk bfib1; struct hnat_unbind_info_blk udib1; u32 info_blk1; }`，**同一块内存按 state 解释为 bfib1 或 udib1**。

#### V3 / V2 共用的 `hnat_unbind_info_blk`（`hnat.h:242-253`）

| bit | 字段 | 含义 |
|---|---|---|
| `[7:0]` | `time_stamp` | 8 bit 时间戳（aging 用，UNBIND 滴答） |
| `[11:8]` | `sp` | source port（PSE port 编号，4 bit） |
| `[19:12]` | `pcnt` | packet count（8 bit，UNBIND 阶段统计触发 BIND 的 rate） |
| `[20]` | `ilgf` | illegal flag |
| `[21]` | `mc` | multicast |
| `[22]` | `preb` | pre-bind 标志（mtk_sw_nat_hook_tx 用这个判断"已预填可绑定"） |
| `[27:23]` | `pkt_type` | 5 bit（V3 扩展，原 V1 只有 3 bit），编码 IPV4_HNAPT=0 ... IPV6_HNAT=11 |
| `[29:28]` | `state` | 2 bit：INVALID=0 / UNBIND=1 / BIND=2 / FIN=3 |
| `[30]` | `udp` | UDP/TCP 区分 |
| `[31]` | `sta` | static entry（用户手动 echo 进来的不老化） |

#### V3 / V2 共用的 `hnat_bind_info_blk`（`hnat.h:255-271`）—— 与 udib1 同内存，按 state 不同解释

| bit | 字段 | 含义 |
|---|---|---|
| `[7:0]` | `time_stamp` | 8 bit BIND 阶段时间戳（aging 用） |
| `[11:8]` | `sp` | source port (PSE) |
| `[12]` | `mc` | multicast |
| `[13]` | `ka` | keep alive（KA 包专用标记） |
| `[16:14]` | `vlan_layer` | VLAN 层数 0-2 |
| `[17]` | `psn` | egress 加 PPPoE session |
| `[18]` | `vpm` | VLAN ethertype 0x8100/remark |
| `[19]` | `ps` | packet sampling |
| `[20]` | `cah` | cacheable |
| `[21]` | `rmt` | remove tunnel ip header (6rd/dslite) |
| `[22]` | `ttl` | TTL decrement |
| `[27:23]` | `pkt_type` | 与 udib1 同义（5 bit） |
| `[29:28]` | `state` | 2 bit |
| `[30]` | `udp` | UDP |
| `[31]` | `sta` | static |

> **关键差异 vs V1**：udib1 `pcnt` 8 bit（V1 是 16 bit），让出位给 `sp/ilgf/mc/preb`；bfib1 `time_stamp` 8 bit（V1 是 15 bit），让出位给 `sp/mc/cah/rmt/ttl`。V1 的 16 bit pcnt / 15 bit timestamp 已被 V3 拆分细化。

### 2.2 IPv4 HNAPT/HNAT 全 128 字节布局（`struct hnat_ipv4_hnapt`，`hnat.h:380-438`）

V3 条件编译路径（`#if defined(CONFIG_MEDIATEK_NETSYS_V3)`）下：

| 字节偏移 | 字段 | 大小 | 含义 |
|---|---|---|---|
| 0-3 | `info_blk1`（bfib1/udib1） | 4 B | 公共头（见 2.1） |
| 4-7 | `sip` | 4 B | 源 IP（原始，匹配键） |
| 8-11 | `dip` | 4 B | 目的 IP（原始，匹配键） |
| 12-13 | `dport` | 2 B | 目的端口（匹配键） |
| 14-15 | `sport` | 2 B | 源端口（匹配键） |
| 16-19 | `info_blk2`（iblk2/iblk2w） | 4 B | QoS/DSCP/PSE port/winfoi/port_ag |
| 20-23 | `new_sip` | 4 B | NAT 后新源 IP |
| 24-27 | `new_dip` | 4 B | NAT 后新目的 IP |
| 28-29 | `new_dport` | 2 B | NAT 后新目的端口 |
| 30-31 | `new_sport` | 2 B | NAT 后新源端口 |
| 32-33 | `m_timestamp` | 2 B | multicast 时间戳 |
| 34-35 | `resv1` | 2 B | 保留 |
| 36-39 | `resv2` | 4 B | 保留 |
| 40-43 | `resv3_1:9 / eg_keep_ecn:1 / eg_keep_dscp:1 / resv3_2:13 / act_dp:8` | 4 B | V3 新增 ECN/DSCP 保留位 + UDF |
| 44-45 | `vlan1` | 2 B | 外层 VLAN |
| 46-47 | `etype` | 2 B | ethertype |
| 48-51 | `dmac_hi` | 4 B | 目的 MAC 高 4 字节 |
| 52-53 | `vlan2`（V3 无 winfo 嵌入此 union） | 2 B | 内层 VLAN（V3 winfo 移至末尾） |
| 54-55 | `dmac_lo` | 2 B | 目的 MAC 低 2 字节 |
| 56-59 | `smac_hi` | 4 B | 源 MAC 高 4 字节 |
| 60-61 | `pppoe_id` | 2 B | PPPoE session ID |
| 62-63 | `smac_lo` | 2 B | 源 MAC 低 2 字节 |
| **64-65** | **`minfo`** | 2 B | meta info（V3 移到此处） |
| 66-67 | `resv4` | 2 B | 保留 |
| **68-71** | **`winfo`** | 4 B | `wcid:16 / bssid:8 / resv:8`（见 REREAD_02） |
| **72-75** | **`winfo_pao`** | 4 B | V3 新增：`usr_info:16 / tid:4 / is_fixedrate / is_prior / is_sp / hf / amsdu / resv:7` |
| 76-79 | `cdrt_id:8 / tops_entry:6 / resv5:2 / tport_id:4 / resv6:12` | 4 B | V3 新增：CDRT / TOPS / tunnel port ID |
| 80-127 | （结构未显式声明的 padding 区） | 48 B | 由 union 与 `struct foe_entry` 整体对齐到 128 B（其他类型如 ipv6_hnapt 占满，IPv4 HNAPT 在此段未使用） |

> 实际 V3 `struct foe_entry` 大小由 union 中最大成员（`hnat_ipv6_hnapt`，`hnat.h:788-847`，含 `new_ipv6_ip0..3` + 末尾 `resv9/resv10/resv11` 3 个 u32 padding）决定，正是 128 B。

### 2.3 `info_blk2`（byte 16-19）位定义（V2/V3 共用 `hnat_info_blk2`，`hnat.h:273-286`）

| bit | 字段 | 含义 |
|---|---|---|
| `[6:0]` | `qid` | 7 bit QoS port queue ID |
| `[7]` | `port_mg` | port meter group flag |
| `[8]` | `fqos` | force to PSE QoS port |
| `[12:9]` | `dp` | 4 bit destination port（PSE 输出端口） |
| `[13]` | `mcast` | multicast to CPU |
| `[14]` | `pcpl` | OSBN |
| `[15]` | `mibf` | MIB counter enable |
| `[16]` | `alen` | accounting length 模式 |
| `[18:17]` | `rxid` | WiFi Ring idx（V2/V3） |
| `[19]` | `winfoi` | winfo invalid 标志 |
| `[23:20]` | `port_ag` | port account group |
| `[31:24]` | `dscp` | DSCP |

> `winfoi=1` 表示该流要把 winfo 字段写入硬件 WiFi TX descriptor（WHNAT 路径必置 1）。

### 2.4 其他条目类型（差异要点）

- **`hnat_ipv4_dslite`**（`hnat.h:440 起`）：byte 4-15 同 HNAPT，byte 16-47 替换为 tunnel IPv6 src/dst（每个 16 B），新加 `tunnel_sipv6_0..3` / `tunnel_dipv6_0..3`，其余尾部布局类同。
- **`hnat_ipv6_5t_route`**（`hnat.h:650-713`）：byte 4-35 共 32 B 是 `ipv6_sip0..3` + `ipv6_dip0..3`（每个 IPv6 16 B），byte 36-39 sport/dport，无 new_sip/new_dip（纯路由不 NAT），保留区 byte 40-51，act_dp/info_blk2 起始 byte 52；尾部 V3 同样有 `winfo + winfo_pao + cdrt_id + tops_entry + tport_id`。
- **`hnat_ipv6_3t_route`**（与 5t 类似但只比对 src/dst/proto 三元组，无 sport/dport 匹配键）。
- **`hnat_ipv6_6rd`**（`hnat.h:715-786`）：5T-route 基础上把 byte 52 起替换为 `tunnel_sipv4 / tunnel_dipv4 / hdr_chksum / dscp / ttl / flag / per_flow_6rd_id`，V3 新增 `eg_keep_tnl_qos`。
- **`hnat_ipv6_hnapt`**（**V3 独有**，`hnat.h:788-847`）：是 union 中最大的一个，128 B 占满。新增 `eg_ipv6_dir`（IPV6_SNAT / IPV6_DNAT 标志，决定 new_ipv6_ip 用作 new_sip 还是 new_dip）+ `new_ipv6_ip0..3` + `new_dport / new_sport`，专门支持 IPv6 NAPT（V1/V2 不支持，V1/V2 IPv6 只有 3T/5T 纯路由）。
- **`hnat_ipv4_mape`**（**V2/V3 新增**）：MAP-E IPv4 over IPv6 隧道。

### 2.5 `pkt_type` 编码（`enum FoeIpAct`，`hnat.h:994-1005`）

```c
IPV4_HNAPT = 0,
IPV4_HNAT  = 1,
IPV4_DSLITE = 3,
IPV6_3T_ROUTE = 4,
IPV6_5T_ROUTE = 5,
IPV6_6RD = 7,
IPV4_MAP_T = 8,     // V2/V3 新增
IPV4_MAP_E = 9,     // V2/V3 新增
IPV6_HNAPT = 10,    // V3 新增
IPV6_HNAT  = 11,    // V3 新增
```

> 注意 V1 时 `pkt_type` 字段只有 3 bit（最大值 7），所以 V1 无法表达 IPV6_HNAPT/IPV6_HNAT/MAPE/MAPT；V2/V3 把 `pkt_type` 扩到 5 bit 才放下这些新类型。

---

## 3. V1/V2/V3 关键差异速查

| 维度 | V1（mt7621/7622/7629） | V2（mt7981/7986） | V3（**mt7988，本仓**） |
|---|---|---|---|
| 表项大小 | 80 B | 96 B | **128 B** |
| 表项数（典型） | 16K（DEF_ETRY 之前的版本） | 16K-32K | **32K**（`DEF_ETRY_NUM=32768`） |
| `pkt_type` 字段宽度 | 3 bit | 5 bit | 5 bit |
| `time_stamp`（unbind） | 8 bit | 8 bit | 8 bit |
| `time_stamp`（bind） | 15 bit | 8 bit | 8 bit |
| `pcnt`（unbind） | 16 bit | 8 bit | 8 bit |
| 拆分让出的位 | — | 给 sp/mc/cah/rmt/ttl/preb/ilgf/mc | 同 V2 |
| `info_blk2.qid` | 4 bit | 7 bit（V2 扩展） | 7 bit |
| `info_blk2.dp` | 3 bit（0:PSE 1:GSW 2:GMAC 4:PPE 5:QDMA 7:DROP） | 4 bit | 4 bit |
| `info_blk2.port_ag` | 6 bit | 4 bit | 4 bit |
| `info_blk2.winfoi` | 在 iblk2_whnat 中 | 在 iblk2 中 | 在 iblk2 中 |
| `info_blk2.rxid` | （在 winfo 中 2 bit） | 2 bit（已移入 iblk2） | 2 bit |
| `winfo.wcid` | 8 bit | 10 bit | **16 bit**（支持更多 STA） |
| `winfo.bssid` | 6 bit | 6 bit | **8 bit** |
| `winfo.rxid` | 2 bit（在 winfo 内） | 已搬到 iblk2 | 已搬到 iblk2 |
| `winfo_pao`（新结构） | 无 | 无 | **新增 32 bit**（tid/is_fixedrate/amsdu 等） |
| `cdrt_id / tops_entry / tport_id` | 无 | 无 | **新增 32 bit**（CDRT 流分类 + TOPS 卸载入口 + tunnel port） |
| IPv6 NAPT | 不支持 | 不支持 | **支持**（IPV6_HNAPT/IPV6_HNAT 新条目类型） |
| MAP-E / MAP-T | 不支持 | 支持 | 支持 |
| `eg_keep_ecn` / `eg_keep_dscp` / `eg_keep_cls` | 无 | 部分有 | 全有（V3 ECN/DSCP/QoS class 透传） |
| PPE 实例数 | 1 | 2 | **3**（`MAX_PPE_NUM=3`） |
| PPE 基址 | `fe_base + 0x2200` | +0x2200 / +0x2600 | +0x2200 / +0x2600 / +0x2E00 |

来源汇总：`hnat.h:241-310, 313-358, 875-908, 1016-1018`、研究报告 3.4.1 节 541-545 行。

---

## 4. 条目类型与字段使用对照

| 条目类型 (`pkt_type`) | 匹配键（输入比较字段） | 改写字段（输出修改字段） | 关键扩展 |
|---|---|---|---|
| `IPV4_HNAPT` (0) | sip+dip+sport+dport+proto(udp) | new_sip/new_dip/new_sport/new_dport + dmac/smac + vlan1/2 + pppoe_id | 标准 5 元组 NAPT，最常见 |
| `IPV4_HNAT` (1) | sip+dip（端口不参与） | new_sip/new_dip（仅 1:1 NAT） | 极少用 |
| `IPV4_DSLITE` (3) | sip+dip+sport+dport | + tunnel_sipv6/tunnel_dipv6（IPv4-in-IPv6 封装） | ISP DS-Lite |
| `IPV6_3T_ROUTE` (4) | sip6+dip6+proto | dmac/smac/vlan/pppoe（纯路由不改 IP） | 桥/路由透传 |
| `IPV6_5T_ROUTE` (5) | sip6+dip6+sport+dport | 同上 | 一般 IPv6 路由 |
| `IPV6_6RD` (7) | sip6+dip6+sport+dport | + tunnel_sipv4/tunnel_dipv4 + 6RD 头校验 | 6RD 隧道 |
| `IPV4_MAP_T` (8) / `IPV4_MAP_E` (9) | IPv4 五元组 | new_sip/new_dip + IPv6 tunnel 字段 | MAP-T/E 翻译 |
| `IPV6_HNAPT` (10) | sip6+dip6+sport+dport | new_ipv6_ip + new_sport/new_dport + `eg_ipv6_dir` 指示 SNAT/DNAT | **V3 独有** IPv6 NAPT |
| `IPV6_HNAT` (11) | sip6+dip6 | new_ipv6_ip | **V3 独有** IPv6 1:1 NAT |

> "桥接 vs 5-tuple 路由"在 PPE 概念里没有独立 `pkt_type`：**桥接卸载**是用 `IPV4_HNAPT` 或 `IPV6_5T_ROUTE` 等条目，但 new_sip/new_dip = 原 sip/dip（即 NAT 部分恒等），仅改 dmac/smac/vlan 实现 L2 桥转发；**纯路由**类同，只是 dmac/smac 因下一跳变化。`mc` 位 + 多播表（`pmcast`）则负责多播复制。

---

## 5. Hash 计算与索引（V3 实现）

来源：`hnat_debugfs.c:2706-2742` `hnat_get_ppe_hash()` 完整算法。

### 5.1 输入字段（按 pkt_type）

```c
IPV4_HNAPT / IPV4_HNAT / IPV4_DSLITE:
    hv1 = (sport << 16) | dport
    hv2 = dip
    hv3 = sip
IPV6_3T_ROUTE / IPV6_5T_ROUTE / IPV6_6RD:
    hv1 = ipv6_sip3 ^ ipv6_dip3 ^ ((sport << 16) | dport)
    hv2 = ipv6_sip2 ^ ipv6_dip2 ^ ipv6_dip0
    hv3 = ipv6_sip1 ^ ipv6_dip1 ^ ipv6_sip0
```

### 5.2 Hash 函数（CRC-like，3 个 32 bit 输入混合）

```c
hash = (hv1 & hv2) | ((~hv1) & hv3);          /* multiplexer */
hash = (hash >> 24) | ((hash & 0xffffff) << 8); /* rotate left 8 */
hash ^= hv1 ^ hv2 ^ hv3;                       /* fold */
hash ^= hash >> 16;                            /* fold high to low */
hash <<= 2;                                    /* bucket = 4 entries */
hash &= hnat_priv->foe_etry_num - 1;           /* mask to table size */
```

### 5.3 bucket 大小 & 索引方式

- `hash <<= 2` 表示**每个 hash 桶含 4 个条目**（HW 4-way set associative）。冲突时 HW 在 4 个 way 中查找空位。
- 最终 `hash & (32K-1)` 落到 32K 的某条 entry，地址 `foe_table_cpu[ppe_id] + hash * 128`。
- 硬件 hash 模式由 `PPE_TB_CFG.HASH_MODE` 选择，`hnat.c:358` 写入 `HASH_MODE_1`；`PPE_HASH_SEED` 寄存器 (`hnat.h:48` offset 0x44) 写入 `HASH_SEED_KEY = 0x12345678`（`hnat.h:1012`）。
- skb 路径上 PPE 把算出的 hash 通过 GMAC RX 描述符的 `skb_hnat_entry(skb)` 字段（15 bit，`0x7fff` 表示无效，见 `hnat.h:1116-1117`）回传给 CPU，让 CPU 直接读 `foe_table_cpu[skb_hnat_ppe(skb)][skb_hnat_entry(skb)]` 而无需自己 hash。

---

## 6. Aging 与 Counter 字段

### 6.1 表项内 aging 字段

- `udib1.time_stamp` (byte 0-3, bit [7:0])：UNBIND 状态下的时间戳，被 `hnat_reset_timestamp_timer` 定期清零，配合 `PPE_UNB_AGE.UNB_DLTA` 老化。
- `bfib1.time_stamp` (byte 0-3, bit [7:0])：BIND 状态下的时间戳，被 `PPE_BND_AGE_0.UDP_DLTA / NTU_DLTA` 与 `PPE_BND_AGE_1.TCP_DLTA / FIN_DLTA` 老化（`hnat.h:172-182`）。
- `bfib1.ka` (bit [13])：keep-alive 标志，PPE 周期性发 KA 包刷新 timestamp。
- `bfib1.sta` (bit [31])：static entry，老化器跳过。

### 6.2 表项内 counter 字段

V3 表项**自身不直接放 packets/bytes 计数**，counter 走独立 **MIB 表**（`struct mib_entry`，`hnat.h:888-895`，每条 16 B）：

```c
struct mib_entry {
    u32 byt_cnt_l;     /* bytes low 32 */
    u16 byt_cnt_h;     /* bytes high 16  → 总 48 bit bytes */
    u32 pkt_cnt_l;     /* packets low 32 */
    u8  pkt_cnt_h;     /* packets high 8 → 总 40 bit packets */
    u8  resv0;
    u32 resv1;
};
```

- MIB 表 DMA 分配，基址写入 `PPE_MIB_TB_BASE`（`hnat.h:98`，offset 0x138），由 HW 按 hash 索引同步更新。
- 软件累加器 `struct hnat_accounting` (`hnat.h:897-900`) 维护 64 bit packets/bytes，`hnat_get_count()` 读 MIB 差值累加。
- `info_blk2.mibf` (bit [15]) = 1 才启用该条目的 MIB；`mibf=0` 的流不计数（节省 MIB 表空间）。
- `info_blk2.alen` (bit [16])：accounting length 模式（pre-NAT vs post-NAT 长度）。

### 6.3 state 字段（aging 状态机的核心）

`bfib1.state` / `udib1.state` (byte 0-3, bit [29:28]) ：`INVALID=0 / UNBIND=1 / BIND=2 / FIN=3`，状态机详见 REREAD_02 第 2 节。

---

## 7. `cat /sys/kernel/debug/hnat/hnat_entry` 输出格式与字段对照

来源：`hnat_debugfs.c:1805-1850` 主循环 + `1600-1780` `dbg_dump_entry()` 各类型分支。

### 7.1 主循环输出结构

```
============================
PPE_ID = 0
NAPT(<hash_index>): <sip>:<sport>-><dip>:<dport> => <new_sip>:<new_sport>-><new_dip>:<new_dport>
...
Total State = BIND cnt = <n>
============================
PPE_ID = 1
...
```

每行 `dbg_dump_entry()` 输出**仅含**：表项类型字符串 + `hash_index`（即 PPE table 下标，0..32767）+ 原始 IP/port + 改写后 IP/port。**不显示** MAC / VLAN / PPPoE / winfo / counter / state / timestamp（这些字段要看 `hnat_static_entry` / `hnat_ext_entry` 或自己加 `seq_printf`）。

### 7.2 实战字段对照（一行 NAPT 输出 → 表项字段）

```
NAPT(12345): 192.168.1.100:54321->8.8.8.8:443 => 1.2.3.4:54321->8.8.8.8:443
```

| 输出片段 | 对应表项字段 |
|---|---|
| `NAPT` | `bfib1.pkt_type == IPV4_HNAPT (0)` 且 state==BIND |
| `(12345)` | 表项在 `foe_table_cpu[ppe_id][]` 下标 = HW hash 结果 |
| `192.168.1.100` | `ipv4_hnapt.sip`（byte 4-7） |
| `:54321` | `ipv4_hnapt.sport`（byte 14-15） |
| `8.8.8.8` | `ipv4_hnapt.dip`（byte 8-11） |
| `:443` | `ipv4_hnapt.dport`（byte 12-13） |
| `1.2.3.4` | `ipv4_hnapt.new_sip`（byte 20-23，SNAT 外网公网 IP） |
| `:54321` | `ipv4_hnapt.new_sport`（byte 30-31） |
| `8.8.8.8` | `ipv4_hnapt.new_dip`（byte 24-27） |
| `:443` | `ipv4_hnapt.new_dport`（byte 28-29） |

### 7.3 过滤输出 state

默认只显示 `dbg_entry_state == BIND` 的条目。要看 UNBIND/INVALID/FIN 需要先 `echo <state_num> > /sys/kernel/debug/hnat/qdma_sch`（具体写法见 REREAD_01 第 3 节 hnat debugfs 命令清单），然后再 `cat hnat_entry`。

### 7.4 输出条目类型枚举

`dbg_dump_entry` 的分支字符串：`NAPT` / `NAT` / `IPv4 Ds-Lite` / `IPv4 MAP-E` / `IPv6_3T` / `IPv6_5T` / `IPv6_6RD` / **`IPv6_HNAPT`**（V3 新）/ **`IPv6_HNAT`**（V3 新）。

---

## 8. 与 REREAD_02 第 1 节 `hnat_winfo` 的关系

### 8.1 位置（V3 IPv4 HNAPT 条目）

`winfo` 是 **128 B 表项中的 byte 68-71**（4 字节），是 `struct hnat_ipv4_hnapt` 的一个 union 成员（`hnat.h:427`），紧随 `minfo` (byte 64-65) + `resv4` (byte 66-67)。

`winfo_pao` 是 **byte 72-75**（4 字节），V3 新增（`hnat.h:428`）。

→ winfo+winfo_pao 共 **8 字节**，是 V3 128 B 表项尾部 16 字节（68-83）的核心 WiFi 直通信息区，配合最后的 `cdrt_id/tops_entry/tport_id` (byte 76-79)。

### 8.2 与表项整体的关系

- REREAD_02 详细给了 winfo 的逐位语义：`wcid:16 / bssid:8 / resv:8` + winfo_pao 的 8 个子字段。
- **本篇补充的视角**：winfo **只是 V3 128 B 表项中的 1 个 dword**，整张表项还有 31 个 dword 描述 5-tuple / NAT 改写 / VLAN / MAC / PPPoE / DSCP / aging / state 等正交信息。winfo 不参与 hash（hash 只用 sip/dip/sport/dport），只在 PPE 命中后用于"把流量直接喂给 WiFi WTBL[wcid] / VAP[bssid]"，跳过 CPU 协议栈。
- `info_blk2.winfoi` 必须 = 1 才让 PPE 把 winfo 写入 WiFi TX descriptor；普通有线条目 `winfoi=0`，winfo 字段保持 0 即可。

### 8.3 BIND 时谁来填 winfo

研究报告 3.4.3 节（行 644-699）+ REREAD_02 第 1 节明确：**`mtk_sw_nat_hook_tx()` 在 WHNAT TX 路径**（`gmac_no == NR_WDMA0/1/2_PORT`、表项处于 UNBIND+PRE_FILLED）把 `skb_hnat_wc_id(skb)` / `skb_hnat_bss_id(skb)` / `skb_hnat_tid(skb)` 写入 `entry.ipv4_hnapt.winfo.wcid/bssid` 与 `winfo_pao.tid` 等，**然后才把 state 置 BIND**。所以在 `cat hnat_entry` 看到 state=BIND 的条目，winfo 必然已正确填好（否则 mtk_sw_nat_hook_tx 不会让它进 BIND）。

---

## 9. v8.1 实机 `cat hnat_entry` 排查关键字段速查

按"出问题时优先看什么"排序：

1. **看是否有条目**：`cat /sys/kernel/debug/hnat/hnat_entry | grep -c NAPT`。0 条说明 PPE 完全没卸载，先查 hnat.ko 加载、`wifi_hook_if[]` 注册（REREAD_02 第 5 节）。
2. **看 PPE_ID 分布**：3 个 PPE 是否都有流量。若只 PPE0 有，PPE1/PPE2 全空，可能 GDMA → PPE 端口映射 `GDMA*_FWD_CFG`（`hnat.h:112-114`）配置错（应 round-robin 到 NR_PPE0/1/2_PORT，`hnat.h:1156-1158`）。
3. **看条目类型**：WiFi 转发应该是 `NAPT` (IPV4_HNAPT) 或 `IPv6_5T` / `IPv6_HNAPT`；若只看到大量 `IPv6_5T` 而无 `IPv6_HNAPT`，且实际有 IPv6 NAT 用户，说明 IPv6 NAPT V3 新特性未启用。
4. **看 hash_index 分布**：若集中在前 1024 项，表大小可能被回退到 1K（DMA 分配失败回退路径 `hnat.c:475-480`），`cat /sys/kernel/debug/hnat/hnat_setting` 确认 `foe_etry_num`。
5. **看转换是否生效**：`NAPT(x): A:p1->B:p2 => C:p1->B:p2`，C 应为 WAN 公网 IP；若 C == A，说明 SNAT 未生效或 hairpin 流。
6. **看 wifi_hook_if**：`cat /sys/kernel/debug/hnat/external_interface` 看 `ra0/rax0/rai0` 是否登记（与 winfo 写入的前提对应）。若该接口未登记，对应 WiFi 流量永远停在 UNBIND 不会进 BIND（即使 `hnat_entry` 显示有条目，state 也是 UNBIND，需切 state 过滤才能看到）。
7. **看 state 分布**：BIND/UNBIND/INVALID 比例（需要切换 dbg_entry_state 后重读）。健康状态下 BIND ≫ UNBIND ≫ INVALID。
8. **看 cnt 增长**：`watch -n 1 'cat /sys/kernel/debug/hnat/hnat_entry | tail -3'`，BIND cnt 不增长说明新流没被卸载（hash 冲突、配置过滤、或 `mibf=0`）。

### 9.1 winfo 相关字段间接验证

`cat hnat_entry` 默认不打印 winfo，但可通过侧面验证：

- 若 BIND 条目持续累积但 STA 实际收不到包 → winfo.wcid / bssid 错（看 WED 描述符 dump，REREAD_03 第 3 节）。
- `dmesg | grep "mtk_sw_nat_hook_tx"` 应看到 hook 调用计数，若 0 → WHNAT 模块未绑定 hook 函数指针（`hnat.c:570-580` `hnat_enable_hook()` 未执行）。

### 9.2 v8.1 现阶段重点关注（mt7988 / TL-7DR7230 v2）

- `MAX_PPE_NUM=3`（V3 三 PPE 实例），DTS 必须 `mtketh-ppe-num=<3>`；研究报告 3.4.1 节（行 538-545）证实 `ppe_base[2] = fe_base + 0x2e00`。
- `wcid` V3 扩到 16 bit，可支持 65535 个 STA（V2 只到 1024）；若 mt_wifi7 驱动还用 V2 旧路径写 wcid 高位会丢失，需对照 `package/mtk/drivers/mt_wifi7/.../woe_main.c` 的 wcid 赋值代码。
- `winfo_pao.tid` / `is_fixedrate` / `amsdu` 是 V3 新字段，若 mt_wifi7 driver 没有针对 V3 设置（仍按 V2 路径 winfo 只填 wcid+bssid），WiFi TX 描述符 QoS/聚合参数会取默认值，性能下降但不至于丢包。

---

## 10. 与已有 REREAD 文档的关系

| 已有文档 | 已覆盖内容 | 本篇增量 |
|---|---|---|
| REREAD_02 第 1 节 | winfo / winfo_pao 逐位语义 + 写入时机 | 不复读位定义，只说 winfo 在 128 B 表项中的字节位置（68-75）与"非 hash 键，仅出向 WiFi 直通" |
| REREAD_02 第 2 节 | FOE 状态机 INVALID/UNBIND/BIND/FIN 转换 | 不复读状态机，只说 state 字段在表项 byte 0-3 bit[29:28] |
| REREAD_02 第 5 节 | hnat debugfs 命令清单 | 不复读命令，只说 `hnat_entry` 一行的字段对照表（见第 7 节） |
| REREAD_03 全篇 | WED 数据路径 + EXPORT_SYMBOL + hook 链 | 不复读 WED，只说 winfo 通过 WED 直通 WiFi descriptor |

→ 本篇是 REREAD_02 / REREAD_03 在"PPE 表项整体布局"维度的补全，三篇并读即可覆盖 V3 HNAT 数据路径排查所需全部硬件结构知识。

---

（END）
