# hnat_debugfs.c 全链追溯

- **文件路径**: `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_debugfs.c`
- **总行数**: 3210
- **版本**: HNAT (Hardware NAT) 驱动层的 debugfs 接口实现，隶属于 MediaTek MT798x 系列有线/无线 SoC 的 PPE (Packet Processing Engine) 驱动
- **追溯日期**: 2026-07-12

---

## 一、文件概述

本文件是 HNAT (Hardware NAT) 模块的 debugfs 用户态接口层，通过 `/sys/kernel/debug/hnat/` 下的多个虚拟文件向用户提供 FOE (Flow Entry) 表查询/删除、CPU 原因统计、寄存器 dump、HQoS 开关、464XLAT 配置、静态条目注入等功能。核心数据结构为 `struct foe_entry`（流表条目），核心硬件为最多 3 个 PPE 引擎。

### debugfs 文件清单（由 `hnat_init_debugfs` 注册）

| debugfs 路径 | 访问权限 | 读回调 | 写回调 | 功能 |
|---|---|---|---|---|
| `all_entry` | 0444 | `hnat_debug_show` | - | dump 所有 PPE 的所有 FOE 条目 |
| `external_interface` | 0444 | `hnat_ext_show` | - | 显示已注册的外部接口 |
| `whnat_interface` | 0444 | `hnat_whnat_show` | `hnat_whnat_write` | 显示/注册 WiFi hook 接口 |
| `cpu_reason` | 0444 | `cpu_reason_read` | `cpu_reason_write` | 统计/追踪 CPU reason |
| `hnat_entry` | 0444 | `hnat_entry_read` | `hnat_entry_write` | 按状态过滤显示/操作 FOE 条目 |
| `hnat_stats` | 0444 | `hnat_stats_read` | - | 统计每个 PPE 的 BIND 条目数 |
| `hnat_setting` | 0444 | `hnat_setting_read` | `hnat_setting_write` | 显示/设置 PPE 寄存器参数 |
| `mcast_table` | 0444 | `mcast_table_dump` | - | dump 组播表 |
| `hook_toggle` | 0444 | - | `hnat_hook_toggle_write` | 启用/禁用 hook |
| `mape_toggle` | 0444 | - | `hnat_mape_toggle_write` | MAP-E/DS-Lite 切换 |
| `qos_toggle` | 0444 | - | `hnat_qos_toggle_write` | HQoS 模式切换 |
| `hnat_version` | 0444 | `hnat_version_read` | - | 显示 HNAT 版本号 |
| `hnat_ppd_if` | 0444 | `hnat_ppd_if_read` | `hnat_ppd_if_write` | 设置 PPD 接口 |
| `static_entry` | 0444 | `hnat_static_entry_read` | `hnat_static_entry_write` | 手动注入 FOE 条目 |
| `xlat_toggle` | 0444 | - | `hnat_xlat_toggle_write` | 464XLAT 开关 |
| `xlat_cfg` | 0444 | - | `hnat_xlat_cfg_write` | 464XLAT 配置 |
| `regdump0/1/2` | S_IRUGO | debugfs regset32 | - | PPE 寄存器 dump |

---

## 二、全局变量与常量（L1-L44）

### 全局状态变量

| 变量 | 类型 | 默认值 | 用途 |
|---|---|---|---|
| `dbg_entry_state` | int | BIND (2) | hnat_entry 读操作过滤的 FOE 状态 |
| `debug_level` | int | 0 | 全局调试级别，控制输出详细程度 |
| `dbg_cpu_reason` | int | 0 | 当前追踪的 CPU reason 值 |
| `hook_toggle` | int | 0 | hook 启用标志 |
| `mape_toggle` | int | 0 | MAP-E 启用标志（0=DS-Lite, 1=MAP-E） |
| `qos_toggle` | int | 0 | HQoS 全局开关（0=禁用, 1=启用, 2=PPPQ） |
| `qos_dl_toggle` | int | 1 | HQoS 下行开关 |
| `qos_ul_toggle` | int | 1 | HQoS 上行开关 |
| `xlat_toggle` | int | 0 | 464XLAT 开关 |
| `dbg_cpu_reason_cnt[22]` | unsigned int | {0} | 各 CPU reason 的统计计数器 |

### 常量表

- **`entry_state[]`**: FOE 条目状态字符串 `{ "INVALID", "UNBIND", "BIND", "FIN" }`
- **`packet_type[]`**: 12 种包类型字符串，涵盖 IPv4 HNAPT/HNAT, IPv6 1T/3T/5T 路由, DS-Lite, 6RD, MAP-E/T, IPv6 HNAPT/HNAT

### 辅助宏

- `DEF_ETRY_NUM`: defines `headroom` 数组大小
- `MAX_CRSN_NUM`: 定义了 `dbg_cpu_reason_cnt` 数组大小

---

## 三、CPU Reason 处理子系统（L46-L302, L1489-L1598）

### 3.1 `show_cpu_reason(struct sk_buff *skb)`（L46-L104）

**功能**: 根据 skb 的 hnat reason 字段返回可读的 CPU reason 字符串。

支持 22 种 reason，每种映射一个硬件原因：

| reason 枚举值 | 含义 |
|---|---|
| TTL_0 | IPv4/IPv6 TTL(hop limit) = 0 |
| HAS_OPTION_HEADER | IPv4 option / IPv6 extension header |
| NO_FLOW_IS_ASSIGNED | 未分配流 |
| IPV4_WITH_FRAGMENT | 不支持 IPv4 分片 |
| IPV4_HNAPT_DSLITE_WITH_FRAGMENT | HNAPT/DS-Lite 不支持分片 |
| IPV4_HNAPT_DSLITE_WITHOUT_TCP_UDP | 找不到 TCP/UDP 端口 |
| IPV6_5T_6RD_WITHOUT_TCP_UDP | IPv6 5T/6RD 找不到端口 |
| TCP_FIN_SYN_RST | TCP FIN/SYN/RST 包 |
| UN_HIT | FOE 未命中 |
| HIT_UNBIND | FOE 命中但未绑定 |
| HIT_UNBIND_RATE_REACH | FOE 命中未绑定且达速率上限 |
| HIT_BIND_TCP_FIN | 命中已绑定的 TCP FIN 条目 |
| HIT_BIND_TTL_1 | 命中绑定条目且 TTL=1 |
| HIT_BIND_WITH_VLAN_VIOLATION | VLAN 替换违例 |
| HIT_BIND_KEEPALIVE_UC_OLD_HDR | Keepalive 单播旧头 |
| HIT_BIND_KEEPALIVE_MC_NEW_HDR | Keepalive 组播新头 |
| HIT_BIND_KEEPALIVE_DUP_OLD_HDR | Keepalive 重复旧头 |
| HIT_BIND_FORCE_TO_CPU | 强制送 CPU |
| HIT_BIND_EXCEED_MTU | 超过 MTU |
| HIT_BIND_MULTICAST_TO_CPU | 组播送 CPU |
| HIT_BIND_MULTICAST_TO_GMAC_CPU | 组播送 GMAC+CPU |
| HIT_PRE_BIND | 预绑定 |

### 3.2 `hnat_cpu_reason_cnt()` / `cpu_reason_read()`（L181-L253, L1489-L1536）

**`hnat_cpu_reason_cnt(skb)`**: 在数据路径中被调用，递增对应 reason 的计数器（22 个计数器，索引 0-21）。返回 0，不影响数据路径。

**`cpu_reason_read()`**: 输出累计的 CPU reason 计数并以 `pr_info` 打印，然后清零所有计数器。

### 3.3 `cpu_reason_write()`（L1543-L1590）

用户态写处理器。解析 `echo [type] [option]` 格式输入，通过 `hnat_set_func[]` 函数指针表派发：

- `type=0 → hnat_set_usage(option)`: 设置 debug_level
- `type=1 → hnat_cpu_reason(option)`: 设置追踪的 cpu_reason，同时将 debug_level 设为 7

### 3.4 `hnat_set_usage()` / `hnat_cpu_reason()`（L255-L302）

- **hnat_set_usage(level)**: 打印完整的使用帮助，列出 CPU reason 编号 2~28 的对应含义
- **hnat_cpu_reason(cpu_reason)**: 设置 `dbg_cpu_reason = cpu_reason`，`debug_level = 7`，启用追踪

---

## 四、foe_dump_pkt — 数据路径 skb FOE dump（L106-L179）

**函数签名**: `uint32_t foe_dump_pkt(struct sk_buff *skb)`

**调用场景**: 在驱动收包路径中被调用，当 debug 条件满足时触发。

**流程**:
1. 从 skb 提取 `hnat_entry`（FOE 索引）和 `hnat_ppe`（PPE ID），校验合法性
2. 获取 `foe_table_cpu[ppe][entry]` 条目指针
3. 用 `pr_info` 打印：接收接口名、PPE_ID、FOE_ENTRY、CPU Reason、ALG、SP
4. 如果 entry == 0x3fff（特殊告警值），跳过
5. 根据条目类型（IPv4 组或 IPv6 组）打印详情：
   - IPv4 组: SIP/DIP/SPORT/DPORT, info_blk1/2, state, proto
   - IPv6 组: IPv6 SIP/DIP (4 段 32bit), SPORT/DPORT, info_blk2, state, proto

**返回值**: 恒为 1（调用者以此判断已处理）

---

## 五、FOE 条目详情查询引擎（L337-L656）

### 5.1 包装函数（L337-L353）

提供 3 个包装函数分别对应 PPE0/1/2，适配 `debugfs_write_func` 接口：

- `wrapped_ppe0_entry_detail(index)` → `entry_detail(0, index)`
- `wrapped_ppe1_entry_detail(index)` → `entry_detail(1, index)`
- `wrapped_ppe2_entry_detail(index)` → `entry_detail(2, index)`

### 5.2 `entry_detail(u32 ppe_id, int index)`（L355-L656）

**核心查询函数**，通过 `hnat_entry` debugfs 文件的 type=2/4/6 触发。

**参数**: ppe_id (0/1/2)、entry index

**流程**:
1. 校验 ppe_id 和 index 范围
2. 获取 `foe_table_cpu[ppe][index]` 条目指针
3. 如果 debug_level >= 2，按原始 word 格式 dump 28 或 20 个 32-bit 寄存器值（取决于 V3 版本）
4. 基于条目类型（包类型字段 `pkt_type`）使用联合体解析：
   - **IPv4 HNAPT**: 打印原/新 SIP:Dport→DIP:Dport，info_blk2（含 FP/FQOS/QID）
   - **IPv4 HNAT**: 打印原/新 SIP→DIP
   - **IPv4 DS-Lite**: 打印 IPv4 原地址端口、IPv6 隧道端点地址
   - **IPv4 MAP-E** (V2/V3): 打印原/新 IPv4 地址端口及 IPv6 隧道
   - **IPv6 3T-Route**: 打印源/目的 IPv6 地址及协议号
   - **IPv6 5T-Route**: 打印源/目的 IPv6 地址及端口
   - **IPv6 6RD**: 打印源/目的 IPv6 地址端口及 IPv4 隧道端点
   - **IPv6 HNAPT** (V3): 打印原/新 IPv6 地址端口，区分 SNAT/DNAT 方向
   - **IPv6 HNAT** (V3): 打印原/新 IPv6 地址，区分 SNAT/DNAT
5. 打印 SMAC→DMAC（从 fo_entry 的 smac_hi/lo, dmac_hi/lo 解析）
6. 打印 state、vlan_layer、eth_type、vid1/2、multicast、pppoe、proto
7. V3 版本额外打印 `tport_id` / `tops_entry` / `cdrt_id`

---

## 六、FOE 条目删除子系统（L658-L703）

### 6.1 包装函数（L658-L674）

- `wrapped_ppe0_entry_delete` / `wrapped_ppe1_entry_delete` / `wrapped_ppe2_entry_delete`

### 6.2 `entry_delete(u32 ppe_id, int index)`（L676-L703）

**功能**: 删除指定 PPE 的 FOE 条目，由 `hnat_entry` 的 type=3/5/7 触发。

**流程**:
1. 校验 ppe_id（< CFG_PPE_NUM）和 index（≥ -1 且 < foe_etry_num）
2. index = -1: `memset` 清零整张 FOE 表（`foe_etry_num * sizeof(foe_entry)`）
3. index ≥ 0: `memset` 清零单个条目
4. 调用 `hnat_cache_ebl(1)` 清除硬件 NAT cache（使硬件重新从内存读取）

**导出符号**: `EXPORT_SYMBOL(entry_delete)`，供其他模块调用。

---

## 七、CR（Control Register）设置子系统（L706-L961）

### 7.1 `cr_set_usage()`（L706-L729）

打印 `hnat_setting` 文件的使用帮助，列举 13 种操作（type 0~12）：

| Type | 功能 | 范围 |
|---|---|---|
| 0 | 设置 debug_level | 0~7 |
| 1 | Binding threshold | 0~65535 |
| 2 | TCP bind lifetime | 0~65535 |
| 3 | FIN bind lifetime | 0~65535 |
| 4 | UDP bind lifetime | 0~65535 |
| 5 | TCP keepalive interval | 0~255 |
| 6 | UDP keepalive interval | 0~255 |
| 7 | NF conntrack 计数器同步 | 0/1 |
| 8 | IPv6 开关 | 0/1 |
| 9 | Guest 接口开关 (rax1/ra1) | 0/1 |
| 10 | DSCP 设置开关 | 0/1 |
| 11 | Bind rate | 1~30 |
| 12 | MACVLAN 支持模式 | 0/1 |

### 7.2 具体的 CR 设置函数（L731-L903）

各函数均通过 `cr_set_field()` 宏或 `writel()` 直接操作 PPE 寄存器。所有对寄存器的写都循环所有 PPE（`for i in 0..CFG_PPE_NUM-1`）。

- **binding_threshold**: 写 `PPE_BNDR` 寄存器
- **tcp_bind_lifetime**: 写 `PPE_BND_AGE_1` 的 `TCP_DLTA` 字段
- **fin_bind_lifetime**: 写 `PPE_BND_AGE_1` 的 `FIN_DLTA` 字段
- **udp_bind_lifetime**: 写 `PPE_BND_AGE_0` 的 `UDP_DLTA` 字段
- **tcp_keep_alive**: 写 `PPE_KA` 的 `TCP_KA` 字段（max 255）
- **udp_keep_alive**: 写 `PPE_KA` 的 `UDP_KA` 字段（max 255）
- **set_nf_update_toggle**: 设置 `hnat_priv->nf_stat_en` 标志
- **set_ipv6_toggle**: 设置 `hnat_priv->ipv6_en` 标志
- **set_dscp_toggle**: 设置 `hnat_priv->dscp_en` 标志
- **set_guest_toggle**: 设置 `hnat_priv->guest_en`，并调用 `mtk_ppe_dev_hook("ra1", toggle)` 和 `mtk_ppe_dev_hook("rax1", toggle)` 注册/注销 WiFi 接口 hook
- **bind_rate_setting**: 写 `PPE_BNDR` 的 `BIND_RATE` 字段（1~30）
- **set_macvlan_support**: 设置 `hnat_priv->macvlan_support` 标志

### 7.3 `mtk_ppe_dev_hook()`（L905-L917）

根据设备名获取 `net_device`，调用 `mtk_ppe_dev_register_hook` / `mtk_ppe_dev_unregister_hook`。

### 7.4 函数指针表（L937-L961）

- `hnat_set_func[2]`: 用于 `cpu_reason` debugfs 分派
- `entry_set_func[8]`: 用于 `hnat_entry` debugfs 分派（usage / state / detail0/delete0 / detail1/delete1 / detail2/delete2）
- `cr_set_func[13]`: 用于 `hnat_setting` debugfs 分派（0~12）

---

## 八、MIB / Accounting 子系统（L963-L1026）

### 8.1 `read_mib()`（L963-L996）

**功能**: 读取 PPE 硬件 MIB 计数器，获取指定索引的流量统计。

**流程**:
1. 向 `PPE_MIB_SER_CR` 写入索引（bit16 置 1 启动读取）
2. 轮询等待 `MIB_BUSY` 位清零（超时 10000μs）
3. 读取 `PPE_MIB_SER_R0/R1/R2/(R3)` 寄存器
4. V3 版本: bytes = R0 + (R1<<32), packets = R2 + (R3<<32)
5. 非 V3 版本: bytes = R0 + ((R1&0xffff)<<32), packets = ((R1>>16) + (R2&0xffffff)<<16)

### 8.2 `hnat_get_count()`（L999-L1026）

**功能**: 获取（并累积）指定条目的 MIB 计数。

**流程**:
1. 校验 ppe_id、index、`per_flow_accounting` 特性
2. 调用 `read_mib()` 读取硬件计数器
3. 累加到 `h->acct[ppe][index]` 的软件侧累积值
4. 如果 `diff` 非 NULL，返回本次差值
5. 返回 `hnat_accounting` 指针

**导出符号**: `EXPORT_SYMBOL(hnat_get_count)`

---

## 九、FOE 表全量 dump — all_entry 接口（L1028-L1416）

### 9.1 `__hnat_debug_show()`（L1031-L1394）

**all_entry 的核心遍历函数**，函数指针由 `file->private_data` 传入，遍历 `{ppe_id}` 中的所有 FOE 条目。

**流程**:
1. 从 `foe_table_cpu[ppe_id]` 开始遍历到 `+foe_etry_num`
2. 过滤: 状态为 INVALID 且 debug_level < 7 时跳过
3. 对每个有效条目，调用 `hnat_get_count()` 获取流量统计
4. 按包类型（7+ 种）分别格式化输出：
   - **IPv4 HNAPT**: `SIP:SP→DIP:DP => NSIP:NSP→NDIP:NDP` + SMAC→DMAC + etype + vlan1/2 + info1/2
   - **IPv4 HNAT**: 不含端口
   - **IPv6 5T-Route**: `SIP(sp)→DIP(dp)` 全 128bit IPv6 地址
   - **IPv6 3T-Route**: 无端口
   - **IPv6 6RD**: 附加隧道 IPv4 端点
   - **IPv6 HNAPT** (V3): 区分 SNAT/DNAT，显示 new SIP/DIP
   - **IPv6 HNAT** (V3): 同
   - **IPv4 DS-Lite**: 显示原始 IPv4 + IPv6 隧道端点
   - **IPv4 MAP-E** (V2/V3): 显示 IPv4 转换 + IPv6 隧道
   - 未知类型: 仅打印地址和状态

### 9.2 `hnat_debug_show()`（L1396-L1404）

遍历所有 PPE（`for i in 0..CFG_PPE_NUM-1`）调用 `__hnat_debug_show`。

### 9.3 file_operations

`hnat_debug_fops`: 只读（open→single_open, read→seq_read），外部通过 `cat /sys/kernel/debug/hnat/all_entry` 触发。

---

## 十、WiFi Hook 接口管理 — whnat_interface（L1418-L1487）

### 10.1 `hnat_whnat_show()`（L1418-L1432）

遍历 `hnat_priv->wifi_hook_if[MAX_IF_NUM]`，打印所有已注册的 WiFi hook 接口名称。

### 10.2 `hnat_whnat_write()`（L1439-L1478）

**格式**: `echo <ifname> <0|1> > /sys/kernel/debug/hnat/whnat_interface`

- enable=1: 调用 `mtk_ppe_dev_register_hook(dev)` 注册
- enable=0: 调用 `mtk_ppe_dev_unregister_hook(dev)` 注销

---

## 十一、hnat_entry 读/写 — 按状态过滤的 FOE 查询（L1600-L1918）

### 11.1 `dbg_dump_entry()`（L1600-L1780）

**辅助函数**，为 `__hnat_entry_read` 的每一条记录提供格式化输出。功能与 `__hnat_debug_show` 类似但输出格式更简洁（以 `seq_printf` 而非 `seq_printf` 中嵌入大量字段），仅支持 NAPT/NAT/DS-Lite/MAP-E/IPv6_3T/IPv6_5T/IPv6_6RD/IPv6_HNAPT/IPv6_HNAT 类型。

V3 条件编译段（`#if defined(CONFIG_MEDIATEK_NETSYS_V3)`）包含了 IPv6 HNAPT/HNAT 的 SNAT/DNAT 方向区分输出。

### 11.2 `hnat_stats_read()`（L1781-L1803）

遍历所有 PPE，统计 `bfib1.state == dbg_entry_state` 的条目数，输出 `ALL_PPEx=总数` 和 `BIND_PPEx=匹配数`。

### 11.3 `__hnat_entry_read()`（L1805-L1840）

**按状态过滤**遍历 PPE 的 FOE 表: 只显示 `bfib1.state == dbg_entry_state` 的条目，使用 `dbg_dump_entry` 格式化。输出末尾打印匹配总数。

### 11.4 `hnat_entry_read()` / `hnat_entry_write()`（L1842-L1905）

- **读**: 遍历所有 PPE 调用 `__hnat_entry_read`
- **写**: 解析 `echo [type] [arg]` 格式，通过 `entry_set_func[type](arg)` 分派

---

## 十二、hnat_setting 读/写（L1932-L2035）

### 12.1 `__hnat_setting_read()`（L1932-L1952）

以 0x10 字节为步长 dump PPE 寄存器 0x000~0x4FC（319*4 字节），每行 4 个 32-bit word。

### 12.2 `hnat_setting_write()`（L1969-L2027）

解析 `echo [type] [value]` 格式，通过 `cr_set_func[type](value)` 分派给具体的 CR 设置函数。

---

## 十三、组播表 dump — mcast_table（L2037-L2106）

### 13.1 `__mcast_table_dump()`（L2037-L2084）

遍历 PPE 的组播条目表：

- 前 16 条地址在 `PPE_MCAST_H/L_0` 到 `PPE_MCAST_H/L_F`（基于 `ppe_base + i*8`）
- 超过 16 条时地址在 `PPE_MCAST_H/L_10` 起（基于 `fe_base + (i-0x10)*8`）
- 每行列格式：MAC地址、VID、`PortMask(4bit)`、`QosPortMask(4bit)`、QID、mc_mpre_sel

---

## 十四、External Interface 显示（L2108-L2134）

遍历 `hnat_priv->ext_if[MAX_EXT_DEVS]`，显示已注册的外部设备（名称、dev 指针、ifindex）。用于管理路径上需要特殊处理的扩展接口。

---

## 十五、PPD 接口设置（L2136-L2194）

- **读**: 显示 `hnat_priv->ppd` 字符串和 `hnat_priv->g_ppdev` 设备名
- **写**: 接收接口名，通过 `dev_get_by_name` 获取 net_device，保存到 `hnat_priv->g_ppdev`，并更新 `hnat_priv->ppd`

PPD (Packet Process Direction) 用于指定一个特殊的网络设备进行硬件快速路径处理。

---

## 十六、MAP-E Toggle（L2196-L2249）

**写**: 接收 '0' 或 '1'：

- '1'：启用 MAP-E，通过 `PPE_FLOW_CFG` 寄存器清除 `BIT_IPV4_DSL_EN` 位（禁用 DS-Lite）
- '0'：启用 DS-Lite，设置 `BIT_IPV4_DSL_EN` 位

循环所有 PPE 写寄存器。

---

## 十七、Hook Toggle（L2251-L2300）

**写**: 接收 '0' 或 '1'：

- '1': 调用 `hnat_enable_hook()` 启用 hook；如果是 PPPQ 模式，对所有 PPPQ 端口调用 `hnat_qos_shaper_ebl(id, 1)` 使能 shaper
- '0': 调用 `hnat_disable_hook()` 禁用 hook；如果是 PPPQ 模式，禁用 shaper

---

## 十八、464XLAT 子系统（L2302-L2505）

### 18.1 `hnat_xlat_toggle`（L2302-L2355）

写：接收 '0' 或 '1'，对应禁用/启用 464XLAT。通过 `PPE_FLOW_CFG` 寄存器的 `BIT_IPV6_464XLAT_EN` 位控制，循环所有 PPE。

### 18.2 `mtk_ppe_get_xlat_v6_by_v4()` / `mtk_ppe_get_xlat_v4_by_v6()`（L2357-L2387）

**核心查询函数**（导出符号，供其他模块调用）：

- 遍历 `hnat_priv->xlat.map_list` 链表，进行 IPv4 ↔ IPv6 双向映射查找
- V4→V6: 同时返回 prefix
- V6→V4: 基于 `ipv6_addr_equal` 比较

### 18.3 `hnat_xlat_cfg` 配置接口（L2389-L2505）

**写**: 解析 5 种子命令：

| 命令 | 格式 | 功能 |
|---|---|---|
| `prefix <IPv6>` | `echo prefix 2001:db8:: > xlat_cfg` | 设置 464XLAT 前缀 |
| `pfx_len <len>` | `echo pfx_len 32 > xlat_cfg` | 设置前缀长度 |
| `map add <v4> <v6>` | `echo map add 10.0.0.1 2001::1 > xlat_cfg` | 添加 V4↔V6 映射（防重复） |
| `map del <v4> <v6>` | `echo map del 10.0.0.1 2001::1 > xlat_cfg` | 删除映射 |
| `show` | `echo show > xlat_cfg` | 显示当前配置和所有映射 |

所有映射存储在 `hnat_priv->xlat.map_list` 链表中，使用 `struct map46`。

---

## 十九、HQoS 子系统（L2507-L2685）

### 19.1 `hnat_qos_toggle_usage()`（L2507-L2524）

打印 HQoS 使用帮助：禁用、启用双向/仅上行/仅下行、PPPQ 模式。

### 19.2 `hnat_qos_shaper_ebl(u32 id, u32 enable)`（L2548-L2566）

**shaper 控制函数**:

1. 写 `QTX_CFG_PAGE` 选择 QDMA 页面
2. enable=1: 写 `QTX_SCH` 寄存器，设 min_rate/man/exp 和 max_rate/man/exp/wght 字段（硬编码: min=4<<27, max=25<<22, wght=4）
3. enable=0: 写 0 到 `QTX_SCH` 寄存器

### 19.3 `hnat_qos_disable()`（L2568-L2587）

禁用所有 PPPQ 端口的 shaper，恢复 WFQ 调度器到默认配置。

### 19.4 `hnat_qos_pppq_enable()`（L2589-L2612）

启用 Per-Port-Per-Queue 模式：使能 shaper（依赖 hook_toggle 状态），配置硬件/软件 reserved count 为 4，启用 WFQ 调度器。

### 19.5 `hnat_qos_toggle_write()`（L2614-L2677）

**写接口**: 解析写入值：

- `0`: 禁用 HQoS，清 qos_dl/ul_toggle，调用 `hnat_qos_disable()`
- `1 [uplink|downlink]`: 启用 HQoS，可选择方向，设 qos_toggle=1
- `2`: 启用 PPPQ，qos_toggle=2，调用 `hnat_qos_pppq_enable()`
- `3`: 打印使用帮助

---

## 二十、Version 显示（L2687-L2704）

`hnat_version_read()`: 输出 `HNAT_SW_VER`（软件版本字符串）和 `hnat_priv->data->version`（硬件版本）。

---

## 二十一、FOE 条目哈希计算（L2706-L2742）

### `hnat_get_ppe_hash(struct foe_entry *entry)`

**功能**: 为静态注入的 FOE 条目计算哈希索引。

**算法**:

1. 根据包类型提取哈希输入值：
   - IPv4 HNAPT/HNAT/DS-Lite: `hv1 = (sport<<16)|dport`, `hv2 = dip`, `hv3 = sip`
   - IPv6 3T/5T/6RD: `hv1 = sip3 XOR dip3 XOR (sport<<16|dport)`, `hv2 = sip2 XOR dip2 XOR dip0`, `hv3 = sip1 XOR dip1 XOR sip0`
2. 混合: `hash = (hv1 & hv2) | (~hv1 & hv3)`
3. 旋转: `hash = (hash>>24) | ((hash & 0xffffff) << 8)`
4. XOR 聚合: `hash ^= hv1 ^ hv2 ^ hv3`, `hash ^= hash>>16`
5. `hash <<= 2` 对齐到 4 字节
6. `hash &= (foe_etry_num - 1)` 限定表范围

返回 32-bit 哈希索引。

---

## 二十二、静态条目注入 — static_entry（L2744-L3006）

### 22.1 辅助函数

- **hnat_char2hex(c)**: 单个字符转 hex 值（0-9, a-f, A-F）
- **hnat_parse_mac(str, mac)**: 解析 `"00:11:22:33:44:55"` 格式 MAC 地址

### 22.2 `hnat_static_entry_help()`（L2769-L2797）

打印 13~16 个参数的说明（依 V3 而定）：

| 参数 | 含义 |
|---|---|
| $0 HASH | 哈希值（-1=自动计算） |
| $1 INFO1 | 信息块 1 (HEX) |
| $2 SIP | 源 IP (HEX) |
| $3 DIP | 目的 IP (HEX) |
| $4 SP | 源端口 (HEX) |
| $5 DP | 目的端口 (HEX) |
| $6 INFO2 | 信息块 2 (HEX) |
| $7 NSIP | 新源 IP (HEX) |
| $8 NDIP | 新目的 IP (HEX) |
| $9 NSP | 新源端口 (HEX) |
| $10 NDP | 新目的端口 (HEX) |
| $11 DMAC | 目的 MAC |
| $12 SMAC | 源 MAC |
| $13~15 (V3) | TPORT_IDX / TOPS_ENTRY / CDRT_IDX |

### 22.3 `hnat_static_entry_write()`（L2811-L2998）

**注入流程**:

1. 从用户态拷贝输入缓冲区
2. 解析 HASH 和 INFO1，判断包类型（IPV4_HNAPT 或 IPV6_5T_ROUTE）
3. 根据版本（V3/非 V3）使用 `sscanf` 解析 13/16 或 15/18 个参数
4. 校验 hash 范围和 V3 字段掩码（TPORT_ID/TOPS_ENTRY/CDRT_ID 宏）
5. 解析 MAC 地址并填充 fo_entry 的 smac/dmac 字段（用 `swab32/swab16` 处理字节序）
6. 如果 hash == -1，调用 `hnat_get_ppe_hash()` 自动计算哈希
7. V3 且 CFG_PPE_NUM==3 时，根据 `bfib1.sp`（源端口号）选择 PPE ID（GMAC1→PPE0, GMAC2→PPE1, GMAC3→PPE2）
8. 线性探测 4 次解决冲突（遇到 BIND 条目则 hash++）
9. `wmb()` 确保写入顺序后，`memcpy` 写入 `foe_table_cpu[ppe_id][hash]`
10. 设置 `debug_level=7` 并调用 `entry_detail()` 输出已写入的条目信息

---

## 二十三、导出符号 — 内核模块接口（L3008-L3055）

### 23.1 `get_ppe_mib(u32 ppe_id, int index, u64 *pkt_cnt, u64 *byte_cnt)`（L3008-L3036）

**导出的查询接口**:

1. 校验参数
2. 调用 `hnat_get_count()` 获取 MIB
3. 检查条目状态是否为 BIND（非 BIND 返回 -1）
4. 返回 packets 和 bytes 计数

**用途**: 供其他内核模块（如 QoS、连接跟踪）获取硬件流表流量统计。

### 23.2 `is_entry_binding(u32 ppe_id, int index)`（L3038-L3055）

**导出的状态查询接口**:

1. 校验参数
2. 获取 `foe_table_cpu[ppe][index]`
3. 检查 `bfib1.state == BIND`

**返回值**: 1 (BIND) 或 0 (非 BIND)

---

## 二十四、寄存器 dump 定义（L3057-L3095）

### `debugfs_reg32 hnat_regs[]`

定义 PPE 的可读寄存器列表，包含约 60+ 个寄存器：

| 寄存器名 | 功能 |
|---|---|
| GLO_CFG, FLOW_CFG | 全局/流配置 |
| IP_PROT_CHK, IP_PROT_0~3 | IP 协议检查 |
| TB_CFG, TB_BASE, TB_USED | 表配置 |
| BNDR, BIND_LMT_0/1 | 绑定限制 |
| KA | Keepalive |
| UNB_AGE, BND_AGE_0/1 | 老化时间 |
| HASH_SEED | 哈希种子 |
| DFT_CPORT | 默认控制端口 |
| MCAST_PPSE, MCAST_L/H_0~F | 组播表（16 组） |
| MTU_DRP, MTU_VLYR_0~2 | MTU 丢弃/有效载荷 |
| VPM_TPID | VLAN TPID |
| CAH_CTRL, CAH_TAG_SRH, CAH_LINE_RW, CAH_WDATA, CAH_RDATA | Cache 控制 |

---

## 二十五、debugfs 初始化/去初始化（L3097-L3210）

### 25.1 `hnat_init_debugfs(struct mtk_hnat *h)`（L3097-L3199）

**入口**: 在 HNAT 驱动初始化时调用。

**流程**:

1. 在 `/sys/kernel/debug/` 下创建 `hnat` 目录
2. 为每个 PPE（0~CFG_PPE_NUM-1）注册 regset32（`regdump0/1/2`）
3. 注册 13 个文件节点（`all_entry`、`external_interface`、`whnat_interface`、`cpu_reason`、`hnat_entry`、`hnat_stats`、`hnat_setting`、`mcast_table`、`hook_toggle`、`mape_toggle`、`qos_toggle`、`hnat_version`、`hnat_ppd_if`、`static_entry`、`xlat_toggle`、`xlat_cfg`）
4. 为每个 QDMA scheduler（`num_of_sch` 个）创建符号链接到 `/sys/kernel/debug/mtketh/qdma_sch<N>`
5. 为 64 个 TX 队列创建符号链接到 `/sys/kernel/debug/mtketh/qdma_txq<N>`
6. 错误处理：跳转到 `err1` 或 `err0` 标签，调用 `debugfs_remove_recursive`

### 25.2 `hnat_deinit_debugfs(struct mtk_hnat *h)`（L3201-L3210）

**清理**: 递归删除 `hnat` debugfs 目录，释放所有 regset 内存。

---

## 二十六、架构总结

### 分层结构

```
用户态 (echo/cat)
    ↓
debugfs 文件操作 (file_operations)
    ↓
写处理: 输入解析 → 函数指针表分派 (hnat_set_func / entry_set_func / cr_set_func)
读处理: seq_file 接口 → 内核数据/寄存器遍历
    ↓
核心数据: foe_table_cpu[PPE][INDEX] / hnat_priv 各字段
硬件接口: writel/readl PPE 寄存器 + cr_set_field 宏
    ↓
PPE 硬件引擎
```

### 关键设计特点

1. **函数指针表驱动的命令分派**: `hnat_set_func`、`entry_set_func`、`cr_set_func` 三个数组通过 type 索引直接调用对应处理函数，代码简洁但无边界检查（数组越界会触发 NULL 函数指针调用）
2. **seq_file 与 pr_info 混用**: 部分文件同时使用 `seq_printf`（为 `cat` 输出）和 `pr_info`（写入内核日志），输出风格不统一
3. **大段条件编译**: `CONFIG_MEDIATEK_NETSYS_V2` / `V3` 条件编译遍布代码，V3 版本增加了 IPv6 HNAPT/HNAT 支持和额外字段
4. **无并发保护**: 全局变量（`dbg_entry_state`、`debug_level` 等）无锁保护，多核并发访问存在竞态
5. **硬编码循环**: 所有 PPE 循环均使用 `CFG_PPE_NUM`（编译时常量）
6. **导出符号**: `entry_delete`、`hnat_get_count`、`get_ppe_mib`、`is_entry_binding` 被导出，是其他内核模块（如 nf_hnat、QoS）与硬件 NAT 交互的桥梁
