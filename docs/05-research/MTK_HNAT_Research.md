# MTK HNAT / WHNAT 研究记录（MT7988 / TL-7DR7230 v2）

> **研究目标**：整理 MT7988D 上 HNAT（Hardware NAT）和 WHNAT（WiFi HNAT）的架构、数据路径与常见问题。HNAT 与 WED/WiFi 深度耦合，很多“吞吐低”“NAT 不通”“flow offload 不生效”“虚拟接口异常”问题最终都与 HNAT 表项和接口注册有关。
>
> **阅读前提**：本仓库使用 MTK 闭源 `mt_wifi7` + `WARP` + `WHNAT` 插件，HNAT 驱动为 `kmod-mediatek_hnat`（`target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/`）。平台为 `CONFIG_MEDIATEK_NETSYS_V3`，对应 HNAT V3。

---

## 1. 为什么 HNAT 容易遇到问题

1. **硬件路径长**：包从 GDMA 进入 PPE，再经 WDMA/WED 到 WiFi，反向亦然；任一环节接口注册不正确，表项就建不起来。
2. **控制面依赖 Netfilter**：HNAT 需要 conntrack + flow offload 做流识别，如果防火墙规则、conntrack、QoS 标记冲突，硬件加速就无法绑定。
3. **虚拟接口限制多**：macvlan、AP_VLAN、WDS、隧道接口默认不走 HNAT，需要补丁和显式配置。
4. **调试信息分散**：驱动日志、debugfs、`/proc/mtkhnat/`、`/proc/whnat_ctrl/` 需结合查看。

---

## 2. 整体架构与数据通路

### 2.1 关键硬件模块

| 模块 | 全称 | 作用 |
|------|------|------|
| **GDMA** | General DMA / GMAC DMA | 以太网口 RX/TX，将包送至 PPE 或从 PPE 取出 |
| **QDMA** | Queue DMA | CPU 路径的 TX 队列调度 |
| **PDMA** | Packet DMA | CPU 路径的 RX/TX |
| **PPE** | Packet Processing Engine | HNAT 核心，维护 FOE 转发表，做 NAT/NAPT/VLAN/PPPoE 修改 |
| **WDMA** | WiFi DMA | PPE 与 WED 之间的 DMA 通道 |
| **WED** | WiFi Ethernet Dispatch | WiFi offload 引擎，把包直接映射到 WPDMA ring |
| **WHNAT** | WiFi HNAT | `mt_wifi7` 的插件，负责把 WiFi 接口注册到 HNAT，管理 WED/WDMA ring |

### 2.2 数据路径

#### 下行（WAN/LAN → WiFi）

```
GDMA (GE) ──→ PPE ──→ WDMA ──→ WED ──→ PCIe WPDMA TX ──→ WiFi
```

1. GDMA 收到以太网包，根据 `GDMAx_FWD_CFG` 强制转发到 PPE。
2. PPE 查 FOE 表：
   - 命中 BIND：直接做 NAT/NAPT、改 MAC、封装 VLAN/PPPoE，按 `info_blk2.dp` 送 WDMA。
   - 未命中/需学习：上送 CPU（PDMA/QDMA），由 Netfilter 处理。
3. 目标是 WiFi 且已建立 offload 流时，PPE 把包送 WDMA。
4. WDMA → WED → WPDMA TX ring，携带 `hnat_winfo`（wcid/bssid/ringidx）。

#### 上行（WiFi → WAN/LAN）

```
WiFi ──→ PCIe WPDMA RX ──→ WED ──→ WDMA ──→ PPE ──→ GDMA ──→ GE/DSA
```

1. WiFi RX 包经 WPDMA RX 到 WED。
2. WED 送 WDMA，WDMA 注入 PPE。
3. PPE 查反向 FOE 表，命中后做反向 NAT、改目的 MAC/VLAN，转发到 GDMA 出端口。
4. 未命中则上 CPU。

### 2.3 控制面

- Netfilter 在 `NF_INET_PRE_ROUTING`、`NF_INET_POST_ROUTING`、`NF_INET_FORWARD` 等 hook 点学习/绑定 FOE 表项。
- flow offload 触发时，调用 `skb_to_hnat_info()` 把 conntrack + route 信息写入 FOE。

---

## 3. PPE 表项结构与生命周期

### 3.1 PPE 硬件参数（MT7988 / HNAT V3）

| 参数 | 值/说明 |
|------|---------|
| PPE 数量 | 最多 3 个，基址 `0x2200` / `0x2600` / `0x2E00` |
| FOE 表项数 | 默认 32K（`DEF_ETRY_NUM = 32768`） |
| V3 表项大小 | 128 字节（`ENTRY_128B`） |
| 支持的封装 | IPv4 NAT/NAPT、IPv6 路由/NAT、DS-Lite、MAP-E、6RD、PPPoE、VLAN |

`hnat.c` 中初始化：

```c
hnat_priv->ppe_base[0] = hnat_priv->fe_base + 0x2200;
if (CFG_PPE_NUM > 1)
    hnat_priv->ppe_base[1] = hnat_priv->fe_base + 0x2600;
if (CFG_PPE_NUM > 2)
    hnat_priv->ppe_base[2] = hnat_priv->fe_base + 0x2e00;
```

### 3.2 表项结构

V3 的 FOE 表项是 128 字节的 `union foe_entry`，常见形态：

- `hnat_ipv4_hnapt`：IPv4 NAPT（最常用）
- `hnat_ipv4_hnat`：IPv4 1:1 NAT
- `hnat_ipv4_dslite` / `hnat_ipv4_mape`：DS-Lite / MAP-E
- `hnat_ipv6_3t_route` / `hnat_ipv6_5t_route`：IPv6 路由
- `hnat_ipv6_6rd`：6RD
- `hnat_ipv6_hnapt` / `hnat_ipv6_hnat`：V3 新增的 IPv6 NAT/NAPT

关键字段：

| 字段 | 含义 |
|------|------|
| `info_blk1` | state、pkt_type、keepalive、VLAN 层数、PPPoE、UDP/TCP 标志 |
| `info_blk2` | 目的端口 `dp`、QID、FQOS、组播、DSCP、winfo 索引 |
| `sip/dip/sport/dport` | 原始五元组 |
| `new_sip/new_dip/new_sport/new_dport` | NAT 转换后五元组 |
| `dmac_hi/dmac_lo/smac_hi/smac_lo` | 二层转发信息 |
| `vlan1/vlan2/etype` | VLAN/PPPoE 封装 |
| `winfo` / `winfo_pao` | WiFi offload 元数据（V3） |

### 3.3 `hnat_winfo`（NETSYS V3）

```c
struct hnat_winfo {
    u32 wcid  : 16;   /* WiFi wtable 索引 */
    u32 bssid : 8;    /* WiFi Bssidx */
    u32 resv  : 8;
} __packed;

struct hnat_winfo_pao {
    u32 usr_info     : 16;
    u32 tid          : 4;
    u32 is_fixedrate : 1;
    u32 is_prior     : 1;
    u32 is_sp        : 1;
    u32 hf           : 1;
    u32 amsdu        : 1;
    u32 resv         : 7;
} __packed;
```

- `wcid`：无线客户端索引，决定包发给哪个 STA。
- `bssid`：BSSID / BSS 索引，决定从哪个 VAP 发出。
- 这些信息由 WHNAT/WED 在 TX 时写入 skb，最终由 PPE 用于直接生成 WiFi TX descriptor。

### 3.4 表项生命周期

```c
enum FoeEntryState { INVALID = 0, UNBIND = 1, BIND = 2, FIN = 3 };
```

1. **UNBIND（学习）**：首个包命中未绑定表项，PPE 以 `HIT_UNBIND` 或 `HIT_UNBIND_RATE_REACH` 上送 CPU。POSTROUTING hook 调用 `skb_to_hnat_info()` 写入原始五元组，状态为 `UNBIND`。
2. **BIND（加速）**：反向流量经过且满足速率阈值（`PPE_BNDR.BIND_RATE`，默认 30 pps）后，表项转为 `BIND`。后续包由 PPE 全硬件转发。
3. **Keepalive / Aging**：PPE 硬件持续扫描表项，命中刷新时间戳，长时间无流量则老化回 `UNBIND`/`INVALID`。
4. **FIN / INVALID**：TCP FIN/RST 进入 `FIN` 状态快速老化；接口 down、MAC 变化、VLAN 变化会清除相关表项。

---

## 4. HNAT 初始化与 DTS 配置

### 4.1 `hnat_probe()` 读取的 DTS 属性

`target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat.c`：

```c
of_property_read_string(np, "mtketh-wan", &name);   /* WAN 接口名 */
of_property_read_string(np, "mtketh-lan", &name);   /* LAN 接口名 */
of_property_read_string(np, "mtketh-lan2", &name);  /* LAN2 接口名 */
of_property_read_string(np, "mtketh-ppd", &name);   /* PPD 接口名 */
of_property_read_u32_index(np, "mtketh-max-gmac", 0, &val);
of_property_read_u32_index(np, "mtketh-ppe-num", 0, &val);
```

`ext-devices` / `ext-devices-prefix`：把外部设备（如 USB/PCIe 网卡、WWAN、额外以太网）注册到 HNAT。WiFi 接口不由这里静态注册，而是由 WHNAT/WARP 通过 `ppe_dev_register_hook()` 动态注册。

### 4.2 DTS 补丁

相关补丁：`target/linux/mediatek/patches-6.6/9991-dsa-hnat.patch`

为 MT7988 设备树添加 HNAT 节点（真实补丁内容）：

```dts
&hnat {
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

> **注意**：上述补丁中的 `ext-devices-prefix` 仅用于 USB/WWAN/额外以太网等外部设备，**不包含 WiFi 接口前缀**。WiFi 接口（如 `ra0`/`rai0`）由 WHNAT/WARP 通过 `ppe_dev_register_hook()` 在运行时动态注册到 HNAT，不需要也不应在 DTS 中静态列出。

### 4.3 `hnat_start()` 关键寄存器配置

```c
cr_set_field(hnat_priv->ppe_base[ppe_id] + PPE_TB_CFG, TB_ETRY_NUM, hnat_priv->etry_num_cfg);
cr_set_field(hnat_priv->ppe_base[ppe_id] + PPE_TB_CFG, HASH_MODE, HASH_MODE_1);
writel(HASH_SEED_KEY, hnat_priv->ppe_base[ppe_id] + PPE_HASH_SEED);
cr_set_field(hnat_priv->ppe_base[ppe_id] + PPE_TB_CFG, TB_ENTRY_SIZE,
             (hnat_priv->data->version == MTK_HNAT_V3) ? ENTRY_128B :
             (hnat_priv->data->version == MTK_HNAT_V2) ? ENTRY_96B :
             ENTRY_64B);
cr_set_field(hnat_priv->ppe_base[ppe_id] + PPE_TB_CFG, SMA, SMA_FWD_CPU_BUILD_ENTRY);
cr_set_field(hnat_priv->ppe_base[ppe_id] + PPE_BNDR, BIND_RATE, 0x1E); /* 30 pps */
cr_set_field(hnat_priv->ppe_base[ppe_id] + PPE_GLO_CFG, PPE_EN, 1);
```

---

## 5. HNAT 与 Netfilter / Flow Offload 的交互

### 5.1 Hook 注册

`hnat_nf_hook.c` 注册了多个 hook：

- `NF_INET_PRE_ROUTING`（IPv4/IPv6/Bridge）：学习入口、处理外部设备 ping-pong。
- `NF_INET_POST_ROUTING`（IPv4/IPv6）：绑定 FOE 表项，调用 `skb_to_hnat_info()`。
- `NF_INET_FORWARD`：HQOS magic tag 处理。
- `NF_INET_LOCAL_IN/LOCAL_OUT`：部分特殊路径。

### 5.2 `mtk_hnat_nf_post_routing()`

```c
static unsigned int mtk_hnat_nf_post_routing(
    struct sk_buff *skb, const struct net_device *out,
    unsigned int (*fn)(...), const char *func)
{
    ...
    switch (skb_hnat_reason(skb)) {
    case HIT_UNBIND_RATE_REACH:
        if (entry_hnat_is_bound(entry))
            break;
        if (fn && !mtk_hnat_accel_type(skb))
            break;
        if (fn && fn(skb, arp_dev, &hw_path))
            break;
        spin_lock(&hnat_priv->entry_lock);
        skb_to_hnat_info(skb, out, entry, &hw_path);
        spin_unlock(&hnat_priv->entry_lock);
        break;
    case HIT_BIND_KEEPALIVE_DUP_OLD_HDR:
        mtk_hnat_nf_update(skb);   /* 更新 conntrack 统计 */
        mtk_hnat_dscp_update(skb, entry);
        ...
        break;
    }
}
```

### 5.3 `skb_to_hnat_info()`

完成：

1. 从 `nf_conntrack` 获取原始/转换后五元组。
2. 从 `dst` / neighbor 获取下一跳 MAC。
3. 根据出接口类型填充 `info_blk2.dp`：
   - GE 口 → `NR_GMACx_PORT`
   - WiFi / extdev → `NR_WDMAx_PORT`
   - PPE → `NR_PPE0_PORT`
4. 处理 VLAN、PPPoE、DS-Lite、MAP-E、HQOS qid。
5. 写回 FOE，状态置为 `BIND`。

### 5.4 Flow Offload 兼容性

- HNAT 依赖 `nf_flow_table` / `nf_conntrack`。
- `flow offloading` 开启时，HNAT POSTROUTING hook 在 flow offload 之后运行，利用 conntrack 状态绑定硬件表项。
- 对于 WHNAT 路径，若表项已由 WiFi 侧预填充（`UDF_HNAT_PRE_FILLED`），则跳过重复绑定。

---

## 6. WHNAT 插件与 WiFi Offload

### 6.1 WHNAT 模块注册

`package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/woe_main.c`

```c
static const struct of_device_id whnat_of_ids[] = {
    { .compatible = "mediatek,wed", },
    { .compatible = "mediatek,wed2", },
    { },
};
```

WHNAT 通过 `mt_wlan_hook_ops` 向 WiFi 驱动注册钩子：

```c
static struct mt_wlan_hook_ops whnat_ops = {
    .name   = "WHNAT",
    .hooks  = (1 << WLAN_HOOK_HIF_INIT) |
              (1 << WLAN_HOOK_HIF_EXIT) |
              (1 << WLAN_HOOK_TX) |
              (1 << WLAN_HOOK_SYS_UP) |
              ...
    .fun    = whnat_handle,
};
```

### 6.2 WHNAT probe 流程

`whnat_probe()`：

1. `wed_init()`：初始化 WED 数据结构。
2. `wdma_init()`：初始化 WDMA。
3. `wifi_chip_probe()`：探测 WiFi 芯片。
4. `whnat_hal_pdma_mask_set()`：把 WiFi 中断 mask 写入 WED。
5. `whnat_hal_pcie_map()`：PCIe 映射。

`whnat_ring_init()`：

1. `whnat_hal_wed_init()`
2. `whnat_hal_wdma_init()`
3. `whnat_hal_wdma_ring_init()`
4. `whnat_hal_wpdma_ring_init()`
5. `whnat_hal_int_ctrl(..., TRUE)`：使能 WED 中断

### 6.3 TX 路径写入 `hnat_winfo`

WARP 平台层（`package/mtk/drivers/warp/src/warp_platform/warp_mtk.c`）：

```c
if (IS_SPACE_AVAILABLE_HEAD(skb)) {
    FOE_WDMA_ID(skb) = idx;
    FOE_RX_ID(skb)   = info->ringidx;
    FOE_WC_ID(skb)   = info->wcid;
    FOE_BSS_ID(skb)  = info->bssidx;
}
if (ra_sw_nat_hook_tx(skb, wdma_rx_port) != 1)
    wifi->ops->txinfo_set_drop(tx_info);
```

- `wcid`：告诉 WED/PPE 这个包属于哪个无线客户端。
- `bssid`：标识从哪个 AP interface（如 ra0/rai0/rax0）发出。
- `ringidx`：选择 WPDMA TX ring。

### 6.4 接口注册

WiFi 接口需要注册到 HNAT 才能走硬件加速。当前 MT7988/WARP_V2 的实现中，WiFi 接口由 WHNAT/WARP 在接口 up 时通过 `ppe_dev_register_hook()` 动态注册到 HNAT，不需要在 DTS 中静态列出。debugfs `/sys/kernel/debug/hnat/whnat_interface` 仅用于手动查看或调试注册状态，并非常规注册入口：

```bash
# 查看已注册的 WHNAT 接口（只读/调试用，具体实现取决于驱动版本）
cat /sys/kernel/debug/hnat/whnat_interface
```

DTS 中的 `ext-devices` / `ext-devices-prefix` 仅用于 USB/WWAN/额外以太网等外部设备，**不应用于 WiFi 接口**。

---

## 7. 虚拟接口限制与相关补丁

### 7.1 补丁功能总结

| 补丁 | 解决的问题 |
|------|-----------|
| `999-2745-mtkhnat-add-mtkhnat-driver-support.patch` | 引入 `mtk_hnat` 驱动框架，在 `mtk_eth_soc.c` 的 RX/TX 路径中集成 HNAT，注册 platform device，添加 Kconfig/Makefile。 |
| `999-3020-flow-offload-add-mtkhnat-macvlan-support.patch` | 为 macvlan 接口添加 HNAT 支持，通过 `ndo_fill_forward_path` 暴露 `DEV_PATH_MACVLAN` 路径。 |
| `999-2741-mtkhnat-add-support-for-virtual-interface-a.patch` | 扩展 VLAN / AP_VLAN / WDS / DS-Lite / 6RD 等虚拟接口的加速支持，新增 `FOE_MAGIC_GE_VIRTUAL` 等入口标识。 |
| `999-2742-mtkhnat-tnl-interface-offload-check.patch.patch` | 为隧道类接口（L2TP 等）增加 offload 检查，避免错误绑定外层 IP。 |
| `9991-dsa-hnat.patch` | 在 MT7988 设备树中添加 HNAT 节点，配置 `mtketh-wan/lan/lan2/ppd`、`mtketh-max-gmac`、`mtketh-ppe-num`、`ext-devices` 等属性。 |
| `9992-dsa-exthnat-fix.patch` | 清理 PCIe 时钟依赖并添加 shutdown 回调，解决 HNAT/WHNAT 与外部 PCIe WiFi 模块在重启/关机时的时序问题。 |
| `9996-ext-hnat.patch` | 引入 `ext_ppe` 外部 PPE 转发路径和 PPD（Per-Packet Dispatch）RX 路径，支持 USB/PCIe 网卡通过 HNAT 转发。 |
| `99999-hnat-extdevice-fix-fdberr.patch` | 当包被 PPD 路径重定向到外部设备时，给 skb 打上特殊 mark `0x78681415`，避免 Linux bridge 错误更新 FDB 导致 MAC 学习异常。 |

### 7.2 虚拟接口常见问题

- **VLAN**：PPE 支持单层/双层 VLAN（`vlan1`/`vlan2`），但 VLAN 变更会导致相关表项被清除。
- **macvlan**：默认不支持，需要 patch 999-3020 并通过 debugfs 开启 `macvlan_support`。
- **AP_VLAN / WDS**：由 WHNAT/WARP 在接口 up 时通过 `ppe_dev_register_hook()` 动态注册到 HNAT；DTS 中的 `ext-devices` / `ext-devices-prefix` 不用于 WiFi 接口。
- **L2TP / 隧道**：需要 patch 999-2742，否则外层 IP 会被错误绑定，导致隧道流无法建立或数据错乱。
- **Bonding**：`IS_BOND` 宏特殊处理，接口 down 时会清除关联表项。

---

## 8. Debugfs 节点与常用命令

挂载后路径：`/sys/kernel/debug/hnat/`

### 8.1 常用节点

| 节点 | 功能 |
|------|------|
| `all_entry` | 显示所有 PPE 表项概览（含计数） |
| `hnat_entry` | 显示/操作指定状态表项 |
| `hnat_stats` | 各 PPE BIND/UNBIND/INVALID 数量统计 |
| `cpu_reason` | CPU reason 计数与跟踪 |
| `hnat_setting` | 读写 PPE 寄存器/参数 |
| `hook_toggle` | 开关 HNAT netfilter hook |
| `mape_toggle` | 开关 MAP-E 支持 |
| `qos_toggle` | 开关 HQOS |
| `whnat_interface` | 查看/注册 WiFi 接口到 HNAT |
| `external_interface` | 外部设备接口管理 |
| `hnat_ppd_if` | PPD 接口配置 |

### 8.2 常用命令示例

```bash
# 查看所有绑定表项
cat /sys/kernel/debug/hnat/hnat_entry

# 查看统计
cat /sys/kernel/debug/hnat/hnat_stats

# 设置 debug_level=7 查看详细原因
echo 0 7 > /sys/kernel/debug/hnat/cpu_reason
cat /sys/kernel/debug/hnat/cpu_reason

# 查看/删除单条表项（PPE0 index 123）
echo 2 123 > /sys/kernel/debug/hnat/hnat_entry   # show
echo 3 123 > /sys/kernel/debug/hnat/hnat_entry   # delete

# 清除所有表项
echo 3 -1 > /sys/kernel/debug/hnat/hnat_entry

# 查看 PPE 寄存器
cat /sys/kernel/debug/hnat/hnat_setting

# 调整绑定阈值（pps）
echo 1 30 > /sys/kernel/debug/hnat/hnat_setting

# 开关 macvlan 支持
echo 12 1 > /sys/kernel/debug/hnat/hnat_setting

# 查看已注册到 HNAT 的 WiFi 接口（只读/调试）
cat /sys/kernel/debug/hnat/whnat_interface
```

### 8.3 如何判断 HNAT 是否生效

1. **表项存在**: `cat hnat_entry` 能看到 `state=BIND` 且五元组正确。
2. **CPU reason 无异常**: `cat cpu_reason` 不应有大量 `FOE Un-hit` / `Hit unbind`。
3. **流量计数增长**: `hnat_entry` 输出中有 `bytes=...|packets=...`。
4. **CPU 占用低**: 高速转发时 CPU 使用率应显著低于纯软件转发。

---

## 9. 常见问题与排查方法

### 9.1 PPD / `g_ppdev` NULL 指针 panic

- **现象**: 启动早期 `br-lan` 未建立或物理口未 up 时，`hnat_priv->g_ppdev` / `ppd_dev` 为 NULL，导致 `do_hnat_ext_to_ge` 等路径 panic。
- **修复状态**: `hnat_nf_hook.c` 已增加 NULL 检查。
- **排查**: 查看 dmesg 中 `g_ppdev or ppd_dev is NULL`。

### 9.2 WiFi offload 不生效

- 检查 WHNAT 是否正确 probe：`dmesg | grep -i whnat`。
- 检查 WiFi 接口是否注册到 HNAT：`cat /sys/kernel/debug/hnat/whnat_interface`。
- 检查 `hnat_winfo` 是否正确：查看 TX 路径 `ra_sw_nat_hook_tx` 返回值是否为 1。
- 检查 WED/WDMA ring 是否有包：`cat /sys/kernel/debug/hnat/hnat_setting` 或 WHNAT proc 文件。

### 9.3 绑定后流量中断 / 单向通

- **MAC 变化**: neighbor 更新会清除旧表项，可手动删除相关 FOE 项。
- **VLAN/PPPoE 配置变化**: PPE 表项中缓存了 VLAN/PPPoE ID，变化后需清除表项。
- **MTU 问题**: `HIT_BIND_EXCEED_MTU` 会导致包上 CPU。
- **HQOS magic tag 冲突**: 若 `qos_toggle` 开启，确认 HQOS tag 处理正确。

### 9.4 表项老化过快 / 过多 UNBIND

```bash
# TCP bind lifetime
echo 2 30 > /sys/kernel/debug/hnat/hnat_setting
# UDP bind lifetime
echo 4 30 > /sys/kernel/debug/hnat/hnat_setting
# keepalive interval
echo 5 5  > /sys/kernel/debug/hnat/hnat_setting
```

### 9.5 外部设备（USB/PCIe 网卡）转发异常

- 确认设备名在 DTS `ext-devices` 或 `ext-devices-prefix` 中（`ext-devices-prefix` 用于 USB/WWAN/额外以太网等，不用于 WiFi）。
- 检查 `external_interface` 注册状态。
- 若出现 bridge FDB 错误，确认 `99999-hnat-extdevice-fix-fdberr.patch` 已应用，且 skb mark 为 `0x78681415`。

### 9.6 调试技巧

```bash
# 打开最大跟踪
echo 0 7 > /sys/kernel/debug/hnat/cpu_reason

# 跟踪特定 CPU reason，例如 HIT_BIND_FORCE_TO_CPU (22)
echo 1 22 > /sys/kernel/debug/hnat/cpu_reason

# 实时查看 dmesg
dmesg -w

# 查看 PPE 寄存器
cat /sys/kernel/debug/hnat/hnat_setting
```

---

## 10. HNAT 与 WiFi 启动时序

1. `mediatek_hnat` 先 probe，初始化 PPE、注册 netfilter hook。
2. `mtk_warp` 加载 WOCPU 固件，初始化 WED。
3. `mt_wifi7` 加载，WHNAT 插件把 `ra0`/`rai0`/`rax0` 注册到 HNAT。
4. `netifd` / `mtwifi-cfg` 根据 UCI 生成 `.dat`，up 接口。

如果 HNAT 尚未初始化完成 WHNAT 就开始注册，或者 WARP 加载失败，`mt_wifi7` 的 WHNAT 插件调用 HNAT hook 时可能拿到 NULL 指针，导致 panic。

---

## 11. 关键结论

1. **MT7988 HNAT V3** 在硬件上支持 3 个 PPE、128 字节表项、IPv4/IPv6 NAT/NAPT、DS-Lite/MAP-E/6RD、HQOS、WHNAT。
2. **WHNAT 的核心元数据是 `hnat_winfo`**（`wcid` + `bssid`），由 WARP 层在 WiFi TX 时写入 skb，最终由 WED/PPE 用于直接生成 WiFi TX descriptor。
3. **Netfilter + flow offload 是 HNAT 的控制面基础**：PPE 未命中包上 CPU 后，由 conntrack/route 信息填充 FOE 表，再转为硬件转发。
4. **虚拟接口和隧道是主要问题来源**：需要 patch 999-3020、999-2741、999-2742 等支持 macvlan/VLAN/WDS/L2TP，否则会出现错绑、不通或 panic。
5. **debugfs 用于现场定位**：`hnat_entry`、`cpu_reason`、`hnat_stats`、`whnat_interface` 可确认表项是否建立、以及 fallback 到 CPU 的原因。
6. **TL-7DR7230 v2 相关修复**：包括 PPD NULL 指针修复和 extdev FDB 修复。

---

## 12. 参考

- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat.c`
- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat.h`
- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_nf_hook.c`
- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_debugfs.c`
- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_mcast.c`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/woe_main.c`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/wed.c`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/wdma.c`
- `package/mtk/drivers/warp/src/warp_platform/warp_mtk.c`
- `target/linux/mediatek/patches-6.6/9991-dsa-hnat.patch`
- `target/linux/mediatek/patches-6.6/999-3020-flow-offload-add-mtkhnat-macvlan-support.patch`
- `target/linux/mediatek/patches-6.6/999-2741-mtkhnat-add-support-for-virtual-interface-a.patch`
- `target/linux/mediatek/patches-6.6/999-2742-mtkhnat-tnl-interface-offload-check.patch.patch`
- `target/linux/mediatek/patches-6.6/9996-ext-hnat.patch`
- `target/linux/mediatek/patches-6.6/99999-hnat-extdevice-fix-fdberr.patch`



---

## 澄清：本固件实例化 3 个 PPE（订正"只有 2 个"的误解）

经源码逐行核实（HEAD `4f880565`，分支 `tmp/v9-work`），TL-7DR7230 v2（MT7988D）当前固件**实例化 3 个 PPE（PPE0/PPE1/PPE2）**，依据：

- 设备树：`target/linux/mediatek/patches-6.6/9991-dsa-hnat.patch:17` 注入 `mtketh-ppe-num = <3>`，`hnat@15000000` 的 compatible 为 `mediatek,mtk-hnat_v5`；该 patch 自创建起即为 `<3>`，历史上从未是 2。
- 内核配置：`target/linux/mediatek/filogic_a73/config-6.6:261` `CONFIG_MEDIATEK_NETSYS_V3=y`，使闭源 `mtk_hnat/hnat.h:876` 的 `MAX_PPE_NUM=3`。
- 闭源驱动：`mtk_hnat/hnat.c:850-856` 按 `CFG_PPE_NUM` 映射 3 个 `ppe_base`（+0x2200 / +0x2600 / +0x2e00）。

"只有 2 个 PPE"的说法在本仓源码与历史文档中均无依据，属误解，来源可能是：

1. 与兄弟 SoC **MT7987** 混淆：MT7987 才是 `mtketh-ppe-num = <2>`（`mt7987-netsys.dtsi`）、`mt7987_data.ppe_num = 2`。
2. 误看了开源 `mtk_eth_soc` 驱动里的 `soc->ppe_num`：但本固件启用闭源 HNAT（`CONFIG_NET_MEDIATEK_HNAT`）时，开源 PPE 路径被 `patches-6.6/999-2745-mtkhnat-add-mtkhnat-driver-support.patch` 以 `#if !defined(CONFIG_NET_MEDIATEK_HNAT)` 条件编译禁用，其 `ppe_num` 与实际 PPE 数无关。

实机自证（不改文件）：开机 `dmesg | grep -i "ppe num"` 应显示 `ppe num = 3`；`cat /sys/kernel/debug/hnat/...` 的 `PPE_NUM` 应为 3。若实测为 2，再排查实机设备树 `mtketh-ppe-num` 与 9991 补丁是否真正进入该镜像。
