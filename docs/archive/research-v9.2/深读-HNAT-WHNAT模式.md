# HNAT WHNAT 模式深度精读

> 日期：2026-06-23
> 来源：用户要求深读 HNAT/WED/MT7988/MT7992 交互代码
> 文件：mtk_hnat/hnat_nf_hook.c + hnat.h + hnat.c + hnat_debugfs.c + 补丁

## 1. WHNAT 模式概述

### 1.1 WHNAT vs 普通 HNAT

**普通 HNAT 模式**（`whnat=false`）：
- PPE 硬件完成 L3/L4 NAT 加速，FOE 表项在 `POST_ROUTING` NF hook 中一次性填充并直接设为 BIND 状态。
- WiFi 接口作为外部设备（ext device），数据包走 CPU 路径（PDMA/QDMA → CPU → netif_rx → WiFi 驱动）。
- WiFi 上行/下行流量不经过 WED 硬件加速，PPE 表项中不含 WiFi 元信息（wcid/bssid/rxid 等）。

**WHNAT 模式**（`whnat=true`，WiFi Hardware NAT）：
- WiFi 接口通过 WED（Wireless Ethernet Dispatcher）硬件直接与 PPE 对接，WiFi 收发包绕过 CPU。
- FOE 表项创建分**两阶段**：第一阶段在 `POST_ROUTING` hook 中预填充（设置 `UDF_HNAT_PRE_FILLED` 标记但不 BIND），第二阶段在 WiFi TX 路径（`mtk_sw_nat_hook_tx`）中填入 WiFi 元信息（wcid/bssid/rxid/wdmaid 等）后才设为 BIND。
- FOE 表项中包含 `hnat_winfo` 结构体（wcid/bssid）和 `hnat_winfo_pao`（V3 专用，含 usr_info/tid 等），用于 WED 硬件直接将包送入正确的 WiFi 队列和站点。
- NF hook 位置有调整（`whnat_adjust_nf_hooks`），bridge hook 从 LOCAL_IN/LOCAL_OUT 移到 PRE_ROUTING/POST_ROUTING/FORWARD。

### 1.2 启用条件（DTS/CONFIG/dat）

**DTS compatible 字符串决定 whnat 是否启用**：

| compatible | hnat_data | whnat | version | 对应芯片 |
|---|---|---|---|---|
| `mediatek,mtk-hnat` | v3 | **false** | V1_3 | mt7629 |
| `mediatek,mtk-hnat_v1` | v1 | false | V1_1 | mt7621/mt7623 |
| `mediatek,mtk-hnat_v2` | v2 | false | V1_2 | mt7622 |
| `mediatek,mtk-hnat_v3` | v3 | false | V1_3 | mt7629 |
| `mediatek,mtk-hnat_v4` | v4 | **true** | V2 | mt7981/mt7986 |
| `mediatek,mtk-hnat_v5` | v5 | **true** | V3 | **mt7988** |

**MT7988 DTS 配置**（来自 `9991-dsa-hnat.patch`，修改 `mt7988a.dtsi`）：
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

关键参数：
- `mtketh-ppe-num = <3>`：启用 3 个 PPE
- `mtketh-max-gmac = <3>`：3 个 GMAC
- `whnat=true` 由 compatible 字符串 `mtk-hnat_v5` 自动启用
- `CONFIG_MEDIATEK_NETSYS_V3` 在内核 config 中定义，控制 V3 特有数据结构和寄存器

### 1.3 MT7988+MT7992 是否使用 WHNAT

**是的，MT7988+MT7992 使用 WHNAT 模式**。

依据：
1. MT7988 DTS 使用 `mediatek,mtk-hnat_v5` → `hnat_data_v5.whnat = true`，`version = MTK_HNAT_V3`
2. `CONFIG_MEDIATEK_NETSYS_V3` 定义 → `MAX_PPE_NUM = 3`
3. WiFi 驱动（mt_wifi7）中 `WHNAT_SUPPORT` 编译选项启用
4. WARP 驱动（`package/mtk/drivers/warp`）负责 WED 硬件管理，通过 `ra_sw_nat_hook_tx` 与 HNAT 交互
5. `mt_data.c` 中检查 `PD_GET_WHNAT_ENABLE(pAd->physical_dev)` 判断 WHNAT RX 路径

---

## 2. 关键宏和函数

### 2.1 IS_WHNAT

```c
// hnat.h line 1182-1184
#define IS_WHNAT(dev)                              \
    ((hnat_priv->data->whnat &&                    \
     (get_wifi_hook_if_index_from_dev(dev) != 0)) ? 1 : 0)
```

**判断逻辑**：
1. 全局 `hnat_priv->data->whnat` 必须为 true（由 DTS compatible 决定）
2. 该 net_device 必须在 `hnat_priv->wifi_hook_if[]` 数组中注册过

**注册途径**：
- `mtk_ppe_dev_register_hook(dev)`：WiFi 接口 up 时由 WiFi 驱动调用 `ppe_dev_register_hook`（指向此函数）
- debugfs `whnat_interface` 节点手动注册：`echo "ra0 1" > /sys/kernel/debug/hnat/whnat_interface`
- `wifi_hook_if[]` 数组大小为 `MAX_IF_NUM=64`，索引从 1 开始（0 保留）

**与 WED 绑定的关系**：WiFi 接口注册到 `wifi_hook_if[]` 后，`IS_WHNAT(dev)` 返回 1，HNAT 在 NF hook 中据此判断该接口是 WED 加速接口而非普通 ext 接口。

### 2.2 FROM_WED

```c
// hnat.h line 1129-1131
#define FROM_WED(skb) ((skb_hnat_iface(skb) == FOE_MAGIC_WED0) ||  \
                        (skb_hnat_iface(skb) == FOE_MAGIC_WED1) ||  \
                        (skb_hnat_iface(skb) == FOE_MAGIC_WED2))
```

其中 `FOE_MAGIC_WED0=0x78`, `FOE_MAGIC_WED1=0x79`, `FOE_MAGIC_WED2=0x7A`。

**skb 中被 WED 标记的字段**：

WED RX 路径中，`wifi_rx_tuple_add()`（warp_mtk.c:106-130）填充 skb headroom 中的 `hnat_desc` 结构：
- `FOE_MAGIC_TAG(skb)` = `FOE_MAGIC_WED0/WED1/WED2`（对应 WDMA idx 0/1/2）
- `FOE_ENTRY_NUM(skb)` = PPE entry index（`info->ppe_entry`）
- `FOE_AI(skb)` = CPU reason（`info->csrn`）

这些宏定义在 WARP 中，实际操作 `skb->head` 中的 `hnat_desc` 结构体。

`skb_hnat_iface(skb)` 读取的是 `((struct hnat_desc *)(skb->head))->iface` 字段。

**mtk_sw_nat_hook_rx**（hnat_nf_hook.c:2575-2593）在 WiFi RX 路径中被调用，进一步设置：
- 检查 `IS_SPACE_AVAILABLE_HEAD(skb)` 和 `FROM_WED(skb)`
- 设置 `skb_hnat_sport(skb)` 为对应的 WDMA 端口号（NR_WDMA0_PORT=8 / NR_WDMA1_PORT=9 / NR_WDMA2_PORT=13）

### 2.3 is_hnat_pre_filled

```c
// hnat.h line 1272-1282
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

检查 FOE 表项的 `act_dp`（UDF，User Defined Field）字段的 bit 7 是否被设置。该标记表示表项已通过第一阶段预填充，等待第二阶段 WiFi TX hook 完成绑定。

### 2.4 UDF_HNAT_PRE_FILLED

```c
// hnat.h line 1253-1254
#define UDF_PINGPONG_IFIDX GENMASK(6, 0)   // bits[6:0] = ifindex
#define UDF_HNAT_PRE_FILLED BIT(7)          // bit[7] = pre-filled 标记
```

`act_dp` 字段（8 bit）的位布局：
- **bits[6:0]**：`UDF_PINGPONG_IFIDX` — 存储 ext 设备的 ifindex，用于 pingpong 快速路径中将包送回正确的 ext 设备
- **bit[7]**：`UDF_HNAT_PRE_FILLED` — WHNAT 两阶段绑定标记

---

## 3. WHNAT 初始化

### 3.1 hnat.c 中的 whnat 初始化

`hnat_probe()`（hnat.c:756）中的初始化流程：

1. 解析 DTS，获取 `hnat_data_v5`（whnat=true, version=V3）
2. 解析 `mtketh-ppe-num = <3>`，设置 `hnat_priv->ppe_num = 3`
3. 映射 PPE 基地址：
   - PPE0: fe_base + 0x2200
   - PPE1: fe_base + 0x2600
   - PPE2: fe_base + 0x2e00
4. 对每个 PPE 调用 `hnat_start(i)`：分配 FOE 表（32768 entries × 128B），初始化硬件寄存器
5. **whnat 模式特有**：调用 `whnat_adjust_nf_hooks()` 调整 NF hook 位置（见 3.4）
6. 调用 `hnat_enable_hook()`：注册 NF hooks + 注册 WHNAT 回调函数

### 3.2 ra_sw_nat_hook 注册

`hnat_enable_hook()`（hnat.c:651-676）中，当 `whnat=true` 时注册以下回调：

```c
if (hnat_priv->data->whnat) {
    ra_sw_nat_hook_rx = (version == V2 || V3) ? mtk_sw_nat_hook_rx : NULL;
    ra_sw_nat_hook_tx = mtk_sw_nat_hook_tx;
    ppe_dev_register_hook = mtk_ppe_dev_register_hook;
    ppe_dev_unregister_hook = mtk_ppe_dev_unregister_hook;
    ra_sw_nat_clear_bind_entries = foe_clear_all_bind_entries;
    hnat_get_wdma_tx_port = mtk_get_wdma_tx_port;
    hnat_get_wdma_rx_port = mtk_get_wdma_rx_port;
    hnat_set_wdma_pse_port_state = mtk_set_wdma_pse_port_state;
}
```

这些回调通过 `EXPORT_SYMBOL` 导出，由 WiFi 驱动和 WARP 驱动调用：

| 回调函数 | 调用方 | 用途 |
|---|---|---|
| `ra_sw_nat_hook_rx` | mt_wifi7 `mt_data.c:485-506` | WiFi RX 包进入协议栈前设置 hnat 元数据 |
| `ra_sw_nat_hook_tx` | WARP `warp_mtk.c:202` | WiFi TX 路径中完成 FOE 表项第二阶段绑定 |
| `ppe_dev_register_hook` | WiFi 驱动 | WiFi 接口 up 时注册到 `wifi_hook_if[]` |
| `ra_sw_nat_clear_bind_entries` | WiFi SER 恢复 | 清除所有 PPE BIND 表项 |
| `hnat_get_wdma_tx_port` | WARP `warp_mt6988.c:540` | 获取 WDMA 对应的 PPE TX 端口 |
| `hnat_get_wdma_rx_port` | WARP `warp_mt6988.c:533` | 获取 WDMA 对应的 RX 端口 |
| `hnat_set_wdma_pse_port_state` | WARP `warp_mtk.c:218` | SER 期间控制 WDMA PSE 端口状态 |

### 3.3 PPE 与 WED 绑定

**MT7988 有 3 个 PPE，PPE 基地址**：
- PPE0: fe_base + 0x2200（主 PPE，处理 GMAC1 流量）
- PPE1: fe_base + 0x2600（处理 GMAC2 流量）
- PPE2: fe_base + 0x2e00（处理 GMAC3 流量）

**WDMA port 到 PPE 的映射**（hnat.c:148-166）：

```c
static int mtk_get_wdma_tx_port(u32 wdma_idx) {
    if (wdma_idx == 0 || wdma_idx == 1 || wdma_idx == 2)
        return NR_PPE0_PORT;  // 所有 WDMA TX 都映射到 PPE0 (port 3)
    return -EINVAL;
}

static int mtk_get_wdma_rx_port(u32 wdma_idx) {
    if (wdma_idx == 2) return NR_WDMA2_PORT;  // 13
    else if (wdma_idx == 1) return NR_WDMA1_PORT;  // 9
    else if (wdma_idx == 0) return NR_WDMA0_PORT;  // 8
    return -EINVAL;
}
```

**PSE 端口编号**（hnat.h:1150-1168）：
```
NR_PDMA_PORT   = 0   (CPU PDMA)
NR_GMAC1_PORT  = 1
NR_GMAC2_PORT  = 2
NR_PPE0_PORT   = 3   (V2/V3)
NR_PPE1_PORT   = 4   (V2/V3)
NR_QDMA_PORT   = 5
NR_DISCARD     = 7
NR_WDMA0_PORT  = 8
NR_WDMA1_PORT  = 9
NR_WDMA2_PORT  = 13  (V3)
NR_GMAC3_PORT  = 15  (V2/V3)
NR_PPE2_PORT   = 0xC (V3)
```

**GMAC 到 PPE 的转发**（`set_gmac_ppe_fwd`）：
- GMAC1 → PPE0
- GMAC2 → PPE1（当 ppe_num >= 2）
- GMAC3 → PPE2（当 ppe_num >= 3）

**WDMA PSE 端口状态控制**（`mtk_set_wdma_pse_port_state`，hnat.c:168-177）：
在 SER 期间通过 `MTK_FE_LINK_DOWN1` 寄存器位控制 WDMA PSE 端口的 link 状态，通知 PPE 停止向该 WDMA 端口转发流量。

### 3.4 whnat_adjust_nf_hooks

```c
// hnat_nf_hook.c:3453-3472
int whnat_adjust_nf_hooks(void)
{
    struct nf_hook_ops *hook = mtk_hnat_nf_ops;
    unsigned int n = ARRAY_SIZE(mtk_hnat_nf_ops);

    while (n-- > 0) {
        if (hook[n].hook == mtk_hnat_br_nf_local_in) {
            hook[n].hooknum = NF_BR_PRE_ROUTING;      // LOCAL_IN → PRE_ROUTING
            hook[n].priority = NF_BR_PRI_FIRST + 1;
        } else if (hook[n].hook == mtk_hnat_br_nf_local_out) {
            hook[n].hooknum = NF_BR_POST_ROUTING;      // LOCAL_OUT → POST_ROUTING
        } else if (hook[n].hook == mtk_pong_hqos_handler) {
            hook[n].hook = mtk_hnat_br_nf_forward;     // 替换为 forward handler
            hook[n].hooknum = NF_BR_FORWARD;
            hook[n].priority = NF_BR_PRI_LAST - 1;
        }
    }
    return 0;
}
```

**调整原因**：

普通模式（非 WHNAT）下，bridge hook 位置：
- `mtk_hnat_br_nf_local_in`：`NF_BR_LOCAL_IN`，priority = `NF_BR_PRI_FIRST`
- `mtk_hnat_br_nf_local_out`：`NF_BR_LOCAL_OUT`，priority = `NF_BR_PRI_LAST - 1`
- `mtk_pong_hqos_handler`：`NF_BR_PRE_ROUTING`，priority = `NF_BR_PRI_FIRST + 1`

WHNAT 模式下，bridge hook 位置调整为：
- `mtk_hnat_br_nf_local_in` → 移到 `NF_BR_PRE_ROUTING`（在 bridge 转发决策前处理）
- `mtk_hnat_br_nf_local_out` → 移到 `NF_BR_POST_ROUTING`（在 bridge 转发决策后处理）
- `mtk_pong_hqos_handler` → 替换为 `mtk_hnat_br_nf_forward`，挂在 `NF_BR_FORWARD`

这是因为 WHNAT 模式下 WiFi 包通过 WED 直接进入 PPE，bridge 层的 LOCAL_IN/LOCAL_OUT hook 不再被正常触发，需要将处理提前到 PRE_ROUTING/POST_ROUTING 以确保 WiFi 加速包也能被 HNAT hook 处理。

---

## 4. WiFi RX 加速路径

### 4.1 WiFi → WED → WDMA → PPE → HNAT

**完整 RX 加速路径**（WiFi 上行，STA → AP → WAN/LAN）：

```
[WiFi 芯片收到无线帧]
    ↓ (硬件路径)
[WED RX: WED 从 WPDMA 环读取帧描述符]
    ↓
[WDMA: WDMA 将帧写入 DDR, 填充 skb headroom 中的 hnat_desc]
    ↓
[PPE: PPE 查找 FOE 表]
    ├─ HIT_BIND: 直接硬件转发到目标 GMAC (加速命中)
    │   ↓
    │   [GMAC TX → 以太网] (完全绕过 CPU)
    │
    └─ UN_HIT / HIT_UNBIND_RATE_REACH: 转发到 CPU (PDMA)
        ↓
[WARP wifi_rx_tuple_add(): 填充 skb->head 中的 FOE_MAGIC_TAG/ENTRY_NUM/AI]
    ↓
[mt_wifi7 mt_data.c: 调用 ra_sw_nat_hook_rx(skb)]
    ↓
[mtk_sw_nat_hook_rx(): 设置 skb_hnat_sport = NR_WDMAx_PORT, 设置 magic_tag]
    ↓
[Linux 协议栈: NF_PRE_ROUTING hook]
    ↓
[mtk_hnat_ipv4_nf_pre_routing() / mtk_hnat_br_nf_local_in()]
    → hnat_set_iif(): IS_WHNAT(state->in) && FROM_WED(skb) → return (不修改 iface)
    → IS_WHNAT(state->in) && !FROM_WED(skb) → iface = FOE_MAGIC_GE_LAN
    ↓
[mtk_hnat_nf_post_routing(): POST_ROUTING hook]
    → !IS_WHNAT(out) && IS_EXT(out) && FROM_WED(skb) → return 0 (跳过, 交给 TX hook)
    → !IS_WHNAT(out) && IS_EXT(out) → return 0 (跳过)
    → IS_LAN_GRP(out) || IS_WAN(out) → skb_to_hnat_info() 创建/更新 FOE 表项
    ↓
[正常路由转发到以太网]
```

### 4.2 IS_WHNAT(state->in) 分支处理

在 `hnat_set_iif()`（hnat_nf_hook.c:791-818）中：

```c
static inline void hnat_set_iif(const struct nf_hook_state *state,
                                struct sk_buff *skb, int val)
{
    if (IS_WHNAT(state->in) && FROM_WED(skb)) {
        return;  // WED 加速包：保留 WED 设置的 iface 不变
    } else if (IS_WHNAT(state->in)) {
        skb_hnat_iface(skb) = FOE_MAGIC_GE_LAN;  // 非 WED 的 WiFi 包：当作 LAN 处理
    } else if (IS_LAN(state->in)) {
        skb_hnat_iface(skb) = FOE_MAGIC_GE_LAN;
    }
    // ... 其他接口类型
}
```

**关键逻辑**：
- `IS_WHNAT(state->in) && FROM_WED(skb)`：包来自 WED 硬件加速路径，skb headroom 中已有 WED 设置的 `FOE_MAGIC_WEDx` 和 PPE entry 信息，**不覆盖**这些信息，直接 return。
- `IS_WHNAT(state->in) && !FROM_WED(skb)`：包来自 WiFi 接口但未经 WED 加速（如 WHNAT 关闭时的管理帧），设置 iface 为 `FOE_MAGIC_GE_LAN`，按普通 LAN 包处理。

### 4.3 FROM_WED 标记检查

FROM_WED 标记在以下位置被检查：

1. **`hnat_set_iif()`（PRE_ROUTING）**：判断是否保留 WED 设置的 iface
2. **`mtk_hnat_nf_post_routing()`（POST_ROUTING）**：`!IS_WHNAT(out) && IS_EXT(out) && FROM_WED(skb)` → return 0，跳过表项创建，因为 WED 加速的 WiFi→ext 流量由 WiFi TX hook 处理
3. **`mtk_hnat_br_nf_local_out()`**：`FROM_WED(skb)` 在条件判断中排除 WED 包的特殊处理
4. **`mtk_sw_nat_hook_rx()`**：只处理 `FROM_WED(skb)` 的包

### 4.4 FOE 表项查找和匹配

PPE 硬件使用 5 元组（或 3 元组）哈希查找 FOE 表：
- IPv4 HNAPT：SIP + DIP + Sport + Dport + Protocol
- IPv6 5T Route：SIPv6 + DIPv6 + Sport + Dport + Protocol
- IPv6 3T Route：SIPv6 + DIPv6 + Protocol

哈希命中后检查表项状态：
- `BIND`：硬件直接转发，修改 IP/TCP/UDP 头（NAT），通过 `iblk2.dp` 指定的目标端口送出
- `UNBIND` + 速率达到阈值（`HIT_UNBIND_RATE_REACH`）：转发到 CPU，由软件 hook 创建 BIND 表项
- `UN_HIT`：转发到 CPU，PPE 自动学习（SMA_FWD_CPU_BUILD_ENTRY）

---

## 5. WiFi TX 加速路径

### 5.1 HNAT → WED → WiFi

**完整 TX 加速路径**（WiFi 下行，WAN/LAN → AP → STA）：

```
[以太网收到数据包 (GMAC RX)]
    ↓
[PPE: 查找 FOE 表]
    ├─ HIT_BIND: 
    │   → iblk2.dp = NR_WDMA0/1/2_PORT → 硬件直接转发到 WDMA
    │   → WED TX: WED 将帧送入 WPDMA TX 环
    │   → WiFi 芯片: 根据 winfo (wcid/bssid) 直接发送给目标 STA
    │   (完全绕过 CPU)
    │
    └─ UN_HIT / HIT_UNBIND_RATE_REACH → 转发到 CPU
        ↓
[NF_PRE_ROUTING hook: hnat_set_iif() 设置入口 iface]
    ↓
[NF_POST_ROUTING hook: mtk_hnat_nf_post_routing()]
    → IS_WHNAT(out): 不在此处创建表项（whnat 模式下两阶段绑定）
    → !IS_WHNAT(out) && IS_EXT(out) && FROM_WED(skb) → return 0
    → !IS_WHNAT(out) && IS_EXT(out) → return 0
    → IS_LAN_GRP(out) || IS_WAN(out) → skb_to_hnat_info() (非 WiFi 出口)
    ↓
[Linux 协议栈路由到 WiFi 接口]
    ↓
[WARP wifi_tx_tuple_add(): 
    填充 FOE_WDMA_ID/RX_ID/WC_ID/BSS_ID 到 skb headroom
    调用 ra_sw_nat_hook_tx(skb, wdma_rx_port)]
    ↓
[mtk_sw_nat_hook_tx(): 第二阶段绑定 — 填入 WiFi 元信息, 设为 BIND]
    ↓
[WiFi 芯片发送无线帧]
```

### 5.2 ra_sw_nat_hook_tx 调用

`mtk_sw_nat_hook_tx()`（hnat_nf_hook.c:2244-2573）是 WHNAT 两阶段绑定的**第二阶段**：

**调用时机**：WARP 在 `wifi_tx_tuple_add()` 中调用（warp_mtk.c:202），即 WiFi TX 路径中每个包发送前。

**调用上下文**：WARP 先填充 skb headroom 中的 WiFi 元信息（wcid/bssid/rxid/wdmaid/tid 等），然后传入 `wdma_rx_port` 作为 `gmac_no` 参数。

**函数逻辑**：

1. **前置检查**：
   - `skb_hnat_alg(skb)` 为 1 → 跳过（ALG 流不加速）
   - `!is_magic_tag_valid(skb)` → 跳过
   - `!IS_SPACE_AVAILABLE_HEAD(skb)` → 跳过
   - `gmac_no` 不是 WDMA 端口 → 跳过
   - `!skb_hnat_is_hashed(skb)` → 跳过（无有效 PPE entry index）
   - 表项已 BIND → 跳过
   - `skb_hnat_reason(skb) != HIT_UNBIND_RATE_REACH` → 跳过
   - `!is_hnat_pre_filled(&entry)` → 跳过（必须经过第一阶段预填充）

2. **更新 smac**：某些 WiFi 虚拟接口（如 apcli）会修改源 MAC

3. **填充 WiFi 元信息**（根据 `gmac_no` 判断是 WDMA 端口）：
   - V3 模式下设置 `iblk2.winfoi = 1`，填充 `winfo.bssid`、`winfo.wcid`、`iblk2.rxid`
   - V3 还填充 `winfo_pao` 结构（usr_info/tid/is_fixedrate/is_prior/is_sp/hf/amsdu）
   - V3 设置 `tport_id` 和 `fqos`（HQOS DL 模式）
   - 设置 `iblk2.dp = gmac_no`（目标端口为 WDMA RX port）

4. **清除预填充标记**：`entry.ipv4_hnapt.act_dp &= ~UDF_HNAT_PRE_FILLED`

5. **设为 BIND**：`entry.bfib1.state = BIND`，`entry.bfib1.ttl = 1`

6. **写入硬件**：先写表项其他字段（wmb），再写 bfib1（BIND 状态）

### 5.3 IS_WHNAT(out) 分支处理

在 `mtk_hnat_nf_post_routing()`（hnat_nf_hook.c:3011-3108）中：

```c
// line 3033-3034: WiFi→ext 且来自 WED 的包跳过
if (!IS_WHNAT(out) && IS_EXT(out) && FROM_WED(skb))
    return 0;

// line 3050-3051: 非 WHNAT 的 ext 出口跳过
if (!IS_WHNAT(out) && IS_EXT(out))
    return 0;
```

**含义**：
- `!IS_WHNAT(out) && IS_EXT(out) && FROM_WED(skb)`：包从 WED（WiFi RX）来，目标是 ext 设备（非 WiFi）。这种流量已经在 WED→PPE 路径上被加速，不需要在 POST_ROUTING 中创建表项。
- `!IS_WHNAT(out) && IS_EXT(out)`：出接口是 ext 设备但不是 WHNAT 设备。普通 ext 设备的表项创建使用不同的路径（`IS_EXT(dev)` 分支在 `skb_to_hnat_info` 中）。
- **WHNAT 出口（`IS_WHNAT(out)`）的表项创建**：POST_ROUTING 中调用 `skb_to_hnat_info()` 时，`whnat=IS_WHNAT(dev)=1`，走两阶段绑定路径（不直接 BIND，设 `UDF_HNAT_PRE_FILLED`）。

---

## 6. 两阶段绑定机制

### 6.1 第一阶段：POST_ROUTING 预填充

在 `skb_to_hnat_info()`（hnat_nf_hook.c:1549-2242）中：

```c
int whnat = IS_WHNAT(dev);  // line 1557

// ... 填充 IP/Port/MAC/VLAN 等字段 ...

// line 2210-2222: 两阶段 vs 单阶段分支
if (!whnat) {
    // 普通 HNAT：直接 BIND
    entry.bfib1.ttl = 1;
    entry.bfib1.state = BIND;
} else {
    // WHNAT：预填充，不 BIND，设置标记
    if (IS_IPV4_GRP(foe))
        entry.ipv4_hnapt.act_dp |= UDF_HNAT_PRE_FILLED;
    else
        entry.ipv6_5t_route.act_dp |= UDF_HNAT_PRE_FILLED;
}
```

**第一阶段做了什么**：
- 填充 FOE 表项的 L3/L4 信息（sip/dip/sport/dport/new_sip/new_dip 等）
- 填充 L2 信息（dmac/smac/pppoe_id）
- 填充 info_blk（psn/vlan_layer/cah/time_stamp/port_ag 等）
- 设置 `iblk2.dp`（目标 PSE 端口）
- **不设置 BIND 状态**，而是设置 `act_dp |= UDF_HNAT_PRE_FILLED`
- 表项状态保持 `UNBIND`

**注意**：`whnat && is_hnat_pre_filled(foe)` 时直接 return 0（line 1586-1587），防止重复预填充。

### 6.2 第二阶段：WiFi TX hook 完成绑定

在 `mtk_sw_nat_hook_tx()` 中（见 5.2 节）：

1. 检查 `is_hnat_pre_filled(&entry)` 为 true（确认经过第一阶段）
2. 填充 WiFi 特有字段：
   - `winfo.bssid` = `skb_hnat_bss_id(skb)`（WiFi BSS index）
   - `winfo.wcid` = `skb_hnat_wc_id(skb)`（WiFi station table index）
   - `iblk2.rxid` = `skb_hnat_rx_id(skb)`（WiFi Ring index）
   - V3: `winfo_pao.usr_info/tid/is_fixedrate/is_prior/is_sp/hf/amsdu`
   - `iblk2.winfoi = 1`（使能 WiFi HNAT 支持）
3. 设置 `iblk2.dp = gmac_no`（WDMA RX port，如 NR_WDMA0_PORT=8）
4. 清除 `UDF_HNAT_PRE_FILLED` 标记
5. 设置 `bfib1.state = BIND`
6. 写入硬件 FOE 表

### 6.3 为什么需要两阶段

**核心原因：POST_ROUTING 时无法获取 WiFi TX 元信息**

在 `NF_INET_POST_ROUTING` hook 中，HNAT 可以从 IP/TCP 头和路由表获取 L3/L4/L2 信息，但**无法获取 WiFi 层面的元信息**：
- `wcid`（WiFi Connection ID）：哪个 WiFi 站点接收此包，由 WiFi 驱动的 TX 路径决定
- `bssid`（BSS ID）：哪个 BSS/AP 接口发送此包
- `rxid`（Ring ID）：使用哪个 WDMA RX ring
- `wdmaid`（WDMA ID）：使用哪个 WDMA 引擎（MT7988 有多个 WDMA）
- `tid`/`usr_info`/rate 相关参数（V3 PAO）

这些信息只在 WiFi 驱动准备发送帧时才确定（选择目标 STA、选择 TX ring、选择速率等）。

因此设计为：
1. **第一阶段**（POST_ROUTING）：HNAT 填充所有能确定的网络层信息，标记为 `PRE_FILLED` 但不 BIND → PPE 仍将包送 CPU
2. **第二阶段**（WiFi TX，`mtk_sw_nat_hook_tx`）：WiFi 驱动已确定 TX 元信息，填入 wcid/bssid/rxid 等，清除 `PRE_FILLED` 标记，设为 BIND → 之后同一流的包由 PPE 硬件直接加速到 WED/WiFi

---

## 7. FOE 表项 WHNAT 字段

### 7.1 UDF 位布局

`act_dp` 字段（8 bit，位于 FOE 表项中，所有表项类型都有）：

```
bit 7    : UDF_HNAT_PRE_FILLED  — WHNAT 预填充标记
bit 6:0  : UDF_PINGPONG_IFIDX   — ext 设备 ifindex（用于 pingpong 快速路径）
```

在 `skb_to_hnat_info()` 中设置（line 2073-2079）：
```c
// ext 设备出出口时设置 ifindex
entry.ipv4_hnapt.act_dp &= ~UDF_PINGPONG_IFIDX;
entry.ipv4_hnapt.act_dp |= dev->ifindex & UDF_PINGPONG_IFIDX;
```

### 7.2 WDMA/Ring/WCID/BSSID 元组

**V3 模式下的 WiFi 元信息结构体**：

```c
// hnat.h line 288-304 (CONFIG_MEDIATEK_NETSYS_V3)
struct hnat_winfo {
    u32 wcid : 16;   // WiFi wtable Idx (站表索引)
    u32 bssid : 8;   // WiFi Bssidx (BSS 索引)
    u32 resv : 8;
} __packed;

struct hnat_winfo_pao {
    u32 usr_info : 16;
    u32 tid : 4;             // Traffic ID
    u32 is_fixedrate : 1;
    u32 is_prior : 1;
    u32 is_sp : 1;
    u32 hf : 1;
    u32 amsdu : 1;
    u32 resv : 7;
} __packed;
```

**V3 FOE 表项中的 WiFi 相关字段**（以 `hnat_ipv4_hnapt` 为例）：
- `iblk2.rxid` (2 bit): WiFi Ring idx
- `iblk2.winfoi` (1 bit): WiFi HNAT 支持使能
- `winfo` (struct hnat_winfo): wcid + bssid
- `winfo_pao` (struct hnat_winfo_pao): usr_info + tid + rate flags
- `tport_id` (4 bit): TX port ID（HQOS 用）

**V2 模式下的 WiFi 元信息**（`hnat_winfo`）：
```c
struct hnat_winfo {
    u32 bssid : 6;   // WiFi Bssidx
    u32 wcid : 10;   // WiFi wtable Idx
} __packed;
```

**V1（非 NETSYS_V2/V3）模式下的 `hnat_info_blk2_whnat`**（旧架构）：
```c
struct hnat_info_blk2_whnat {
    u32 qid : 4;
    u32 fqos : 1;
    u32 dp : 3;
    u32 mcast : 1;
    u32 pcpl : 1;
    u32 mibf : 1;
    u32 alen : 1;
    u32 qid2 : 2;
    u32 resv : 2;
    u32 wdmaid : 1;    // 0:to pcie0 dev, 1:to pcie1 dev
    u32 winfoi : 1;    // 0:off 1:on Wi-Fi hwnat support
    u32 port_ag : 6;
    u32 dscp : 8;
} __packed;
```

### 7.3 表项创建和更新逻辑

**`skb_hnat_desc`（skb headroom 中的描述符）** — V3 版本（nf_hnat_mtk.h:26-49）：
```c
struct hnat_desc {
    u32 entry : 15;              // FOE entry index
    u32 filled : 3;              // 填充状态 (HNAT_INFO_FILLED=0x7)
    u32 crsn : 5;               // CPU reason
    u32 resv1 : 3;
    u32 sport : 4;              // 来源 PSE port
    u32 resv2 : 1;
    u32 alg : 1;                // ALG flag
    u32 iface : 8;              // 接口 magic (FOE_MAGIC_*)
    u32 wdmaid : 2;             // WDMA index
    u32 rxid : 2;               // WiFi Ring index
    u32 wcid : 16;              // WiFi wtable index
    u32 bssid : 8;              // WiFi BSS index
    u32 usr_info : 16;          // (V3 PAO)
    u32 tid : 4;                // (V3 PAO)
    u32 is_fixedrate : 1;       // (V3 PAO)
    u32 is_prior : 1;           // (V3 PAO)
    u32 is_sp : 1;              // (V3 PAO)
    u32 hf : 1;                 // (V3 PAO)
    u32 amsdu : 1;              // (V3 PAO)
    u32 resv3 : 19;
    u32 magic_tag_protect : 16; // 魔数保护 (HNAT_MAGIC_TAG=0x6789)
} __packed;
```

**数据流**：
1. WED/WARP RX：填充 `iface=FOE_MAGIC_WEDx`, `entry=PPE hash`, `crsn=CPU reason`
2. WiFi 驱动 RX hook (`ra_sw_nat_hook_rx`)：设置 `sport=NR_WDMAx_PORT`, `magic_tag=HNAT_MAGIC_TAG`
3. POST_ROUTING hook：读取 `iface`/`entry`/`sport`/`crsn` 决定是否创建表项
4. WiFi TX hook (`mtk_sw_nat_hook_tx`)：读取 `wdmaid`/`rxid`/`wcid`/`bssid`/`tid` 等填入 FOE 表项

---

## 8. MT7988 多 PPE 与 WED

### 8.1 3 个 PPE 的职责

MT7988 (`CONFIG_MEDIATEK_NETSYS_V3`, `MAX_PPE_NUM=3`)：

| PPE | 基地址偏移 | 绑定 GMAC | 主要职责 |
|---|---|---|---|
| PPE0 | 0x2200 | GMAC1 | 处理 GMAC1（WAN 或 LAN1）的流量 |
| PPE1 | 0x2600 | GMAC2 | 处理 GMAC2（LAN2）的流量 |
| PPE2 | 0x2e00 | GMAC3 | 处理 GMAC3（2.5G/5G）的流量 |

每个 PPE 有独立的 FOE 表（32768 entries × 128B = 4MB）和 MIB 表。

**PPE 选择逻辑**（由 `skb_hnat_ppe()` 宏决定，nf_hnat_mtk.h:116-121）：
```c
#define skb_hnat_ppe2(skb)  ((skb_hnat_sport(skb) == NR_GMAC3_PORT) && (CFG_PPE_NUM >= 3))
#define skb_hnat_ppe1(skb)  ((skb_hnat_sport(skb) == NR_GMAC2_PORT) && (CFG_PPE_NUM >= 2))
#define skb_hnat_ppe(skb)   (skb_hnat_ppe2(skb) ? 2 : (skb_hnat_ppe1(skb) ? 1 : 0))
```

根据 `skb_hnat_sport`（来源 PSE 端口）判断使用哪个 PPE 的 FOE 表。

### 8.2 WDMA port 到 PPE 映射

MT7988 有 3 个 WDMA 引擎（对应 3 个 PCIe WiFi 芯片或多个 WiFi band）：

| WDMA idx | RX PSE Port | TX PSE Port | 说明 |
|---|---|---|---|
| 0 | NR_WDMA0_PORT (8) | NR_PPE0_PORT (3) | WiFi band 0 |
| 1 | NR_WDMA1_PORT (9) | NR_PPE0_PORT (3) | WiFi band 1 |
| 2 | NR_WDMA2_PORT (13) | NR_PPE0_PORT (3) | WiFi band 2 |

**关键设计**：所有 WDMA 的 TX 都映射到 `NR_PPE0_PORT`（port 3），这意味着 PPE 硬件从任何 GMAC 收到的包都可以通过 PPE0 转发到任何 WDMA 端口。WiFi TX 方向的 FOE 表项都创建在 PPE0 中。

`mtk_get_wdma_tx_port()` 返回 `NR_PPE0_PORT`，这个值在 WARP 中作为 `wdma->wdma_tx_port`，最终作为 `gmac_no` 参数传入 `mtk_sw_nat_hook_tx()`，设置 FOE 表项的 `iblk2.dp`。

### 8.3 NR_WHNAT_WDMA_PORT

```c
// hnat.h line 1154-1162
#if defined(CONFIG_MEDIATEK_NETSYS_V2) || defined(CONFIG_MEDIATEK_NETSYS_V3)
#define NR_WHNAT_WDMA_PORT EINVAL    // V2/V3: 不使用此值
#define NR_PPE0_PORT 3
#else
#define NR_WHNAT_WDMA_PORT 3         // V1: WDMA port = 3
#define NR_PPE0_PORT 4
#endif
```

**V1 架构（MT7622）**：`NR_WHNAT_WDMA_PORT = 3`，WiFi TX hook 中用此值判断是否是 WDMA 端口。

**V2/V3 架构（MT7981/7986/7988）**：`NR_WHNAT_WDMA_PORT = EINVAL`，不再使用单一 WDMA port 概念，改为使用 `NR_WDMA0_PORT`/`NR_WDMA1_PORT`/`NR_WDMA2_PORT` 分别判断。

在 `mtk_sw_nat_hook_tx()` 中的判断（line 2259-2260）：
```c
if ((gmac_no != NR_WDMA0_PORT) && (gmac_no != NR_WDMA1_PORT) &&
    (gmac_no != NR_WDMA2_PORT) && (gmac_no != NR_WHNAT_WDMA_PORT))
    return NF_ACCEPT;
```

这个条件兼容 V1（`NR_WHNAT_WDMA_PORT=3`）和 V2/V3（`NR_WHNAT_WDMA_PORT=EINVAL`，永远不会匹配）。

---

## 9. debugfs WHNAT 接口

### 9.1 WHNAT 相关 debugfs 节点

**`/sys/kernel/debug/hnat/whnat_interface`**（hnat_debugfs.c:3135-3136）：
- **读取**（`hnat_whnat_show`）：列出 `wifi_hook_if[]` 数组中所有已注册的 WiFi 接口
  ```
  1:ra0
  2:rax0
  ```
- **写入**（`hnat_whnat_write`）：手动注册/注销 WiFi 接口
  ```
  echo "ra0 1" > whnat_interface   # 注册 ra0
  echo "ra0 0" > whnat_interface   # 注销 ra0
  ```
  内部调用 `mtk_ppe_dev_register_hook()` / `mtk_ppe_dev_unregister_hook()`

### 9.2 表项 WHNAT 字段显示

`entry_detail()`（hnat_debugfs.c:355-656）显示 FOE 表项详情，但**未显式显示 winfo/wcid/bssid 字段**。

V3 模式下显示的字段：
- `Information Block 2`（含 dp/fqos/qid）
- IP/Port 信息（原始和 NAT 后）
- SMAC/DMAC
- State/Vlan_Layer/Eth_type/Vid
- multicast/pppoe/proto
- `tport_id`/`tops_entry`/`cdrt_id`（V3 专有）

WHNAT 特有的 winfo（wcid/bssid）和 winfo_pao 字段未在 entry_detail 中显示，但可通过 `debug_level >= 2` 时打印的原始 32 位 word 数据（28 个 word for V3）手动解析。

在 `mtk_sw_nat_hook_tx()` 中，当 `debug_level >= 7` 时（line 2518-2569），会打印完整的 WHNAT 绑定信息：
```
dp:8 rxid:0 tid:0 usr_info:0 bssid:0 wcid:1 hsh-idx:12345 sp:8
```

---

## 10. SER 期间 HNAT 行为

### 10.1 WiFi SER 时表项处理

WiFi SER（Software Error Recovery）期间，HNAT 表项的处理路径：

**路径 1：通过 `ra_sw_nat_clear_bind_entries`**
- WiFi 驱动触发 SER 时调用 `ra_sw_nat_clear_bind_entries()`（即 `foe_clear_all_bind_entries`）
- 该函数（hnat_nf_hook.c:308-331）：
  1. 设置所有 PPE 的 SMA 为 `SMA_ONLY_FWD_CPU`（停止硬件建表）
  2. 遍历所有 PPE 的所有 FOE 表项，将 BIND 状态的设为 INVALID
  3. 刷新 HWNAT cache
  4. 3 秒后通过定时器恢复 SMA 为 `SMA_FWD_CPU_BUILD_ENTRY`

**路径 2：通过 `NETDEV_GOING_DOWN` 事件**
- `nf_hnat_netdevice_event()`（hnat_nf_hook.c:405-479）收到 `NETDEV_GOING_DOWN` 事件
- 如果设备是 LAN/WAN/ext/WHNAT 接口，调用 `foe_clear_all_bind_entries()`

**路径 3：通过 `MTK_FE_RESET_NAT_DONE` 事件**
- 以太网 reset 完成后发送 `MTK_FE_RESET_NAT_DONE`
- 调用 `hnat_warm_init()`（hnat.c:715-749）：重新初始化所有 PPE 的 FOE 表和硬件寄存器

### 10.2 WED reset 时 PPE 表项

WED SER 期间，WARP 驱动通过 `wdma_pse_port_config_state()` 控制 WDMA PSE 端口状态：

**SER 触发**（warp_ser.c:257-264）：
```c
if (wed_ser_check(wed) == true) {
    if (wed->ser_ctrl.recovery == true) {
        warp_ser_trigger_hw(&warp->wifi);  // 触发 WiFi SER
        wed_ser_dump(wed);
    }
}
```

**TX 流量 reset**（warp_hw.c:1675-1704）：
```c
static int reset_tx_traffic(struct wed_entry *wed, u32 reset_type) {
    // 1. 禁用 WDMA PSE 端口（通知 PPE 停止向 WDMA 转发）
    wdma_pse_port_config_state(warp->idx, false);
    
    // 2. Reset WED TX DMA
    reset_wed_tx_dma(wed, reset_type);
    
    // 3. Reset WDMA RX DMA
    reset_wdma_rx(wdma);
    
    // 4. Reset WED RX driver
    reset_wed_rx_drv(wed, reset_type);
}
```

`wdma_pse_port_config_state()` 调用 `hnat_set_wdma_pse_port_state()`（hnat.c:168-177）：
```c
static int mtk_set_wdma_pse_port_state(u32 wdma_idx, bool up) {
    int port = mtk_get_wdma_rx_port(wdma_idx);
    cr_set_field(hnat_priv->fe_base + MTK_FE_GLO_CFG(port),
                 MTK_FE_LINK_DOWN1((u32)port), !up);
    return 0;
}
```

设置 `MTK_FE_LINK_DOWN1` 位后，PPE 硬件认为该 WDMA 端口 link down，不再向其转发流量，已有的 BIND 表项中 dp 指向该 WDMA 端口的包会被 drop 或送 CPU。

### 10.3 恢复后表项重建

WED 恢复流程（warp_hw.c:3012-3014）：
```c
// 启用 WDMA PSE 端口
wdma_pse_port_config_state(warp->idx, true);
```

表项重建机制：
1. **PPE 自动学习**：PPE 的 SMA 模式 `SMA_FWD_CPU_BUILD_ENTRY` 会在包 UN_HIT 时自动创建 UNBIND 表项
2. **软件 hook 重建**：流量恢复后，UNBIND 表项达到速率阈值（30 pps）时触发 `HIT_UNBIND_RATE_REACH`，CPU 收到包后在 POST_ROUTING hook + WiFi TX hook 中重建 BIND 表项
3. **WiFi 驱动恢复**：WiFi SER 完成后，WiFi 接口重新 up，`ppe_dev_register_hook` 重新注册 `wifi_hook_if[]`

**注意**：`foe_clear_all_bind_entries()` 清除所有 PPE 的所有 BIND 表项，不仅限于 WHNAT 相关的。恢复后所有流都需要重新学习。

---

## 11. 完整加速链路图

### WiFi RX 加速链路（STA → AP → WAN/LAN）

```
WiFi 芯片 (MT7992)
    │
    ▼ 无线帧接收
WED (Wireless Ethernet Dispatcher)
    │  ← 从 WPDMA RX 环读取帧
    ▼
WDMA (WiFi DMA)
    │  ← 填充 skb headroom: iface=FOE_MAGIC_WEDx, entry=PPE_hash, crsn=reason
    │  ← 将帧 DMA 到 DDR
    ▼
PPE (Packet Processing Engine)
    │
    ├─[FOE 命中 BIND]──→ 硬件 NAT 改写 → iblk2.dp 指向目标端口
    │                    ├─ dp=NR_GMAC1_PORT(1) → GMAC1 TX → WAN
    │                    ├─ dp=NR_GMAC2_PORT(2) → GMAC2 TX → LAN
    │                    └─ dp=NR_GMAC3_PORT(15) → GMAC3 TX → LAN2
    │                    (完全绕过 CPU)
    │
    └─[UN_HIT/UNBIND_RATE_REACH]──→ PDMA → CPU
                    │
                    ▼
        WARP wifi_rx_tuple_add()  ← 填充 FOE_MAGIC_TAG/ENTRY_NUM/AI
                    │
                    ▼
        WiFi 驱动 ra_sw_nat_hook_rx()  ← 设置 sport=NR_WDMAx_PORT
                    │
                    ▼
        Linux 协议栈 (NF_PRE_ROUTING → 路由 → NF_POST_ROUTING)
                    │
                    ├─[出 WAN/LAN]→ skb_to_hnat_info() 创建 BIND 表项
                    │                (后续包由 PPE 硬件加速)
                    │
                    └─[出 WiFi]→ mtk_sw_nat_hook_tx() 两阶段绑定
```

### WiFi TX 加速链路（WAN/LAN → AP → STA）

```
以太网 (WAN/LAN)
    │
    ▼ GMAC RX
PPE (Packet Processing Engine)
    │
    ├─[FOE 命中 BIND]──→ 硬件 NAT 改写
    │                    │ iblk2.dp = NR_WDMA0/1/2_PORT (8/9/13)
    │                    │ iblk2.winfoi = 1
    │                    │ winfo.wcid = 目标 STA 站表索引
    │                    │ winfo.bssid = 目标 BSS 索引
    │                    │ iblk2.rxid = WiFi Ring index
    │                    ▼
    │                    WDMA TX → WED TX → WPDMA TX 环
    │                                    │
    │                                    ▼
    │                              WiFi 芯片发送无线帧
    │                              (完全绕过 CPU)
    │
    └─[UN_HIT/UNBIND_RATE_REACH]──→ PDMA → CPU
                    │
                    ▼
        Linux 协议栈 (NF_PRE_ROUTING → 路由 → NF_POST_ROUTING)
                    │
                    │ [IS_WHNAT(out): 第一阶段预填充]
                    │ skb_to_hnat_info():
                    │   - 填充 L3/L4/L2 信息
                    │   - 设置 act_dp |= UDF_HNAT_PRE_FILLED
                    │   - 不设 BIND
                    │
                    ▼
        WiFi 驱动 TX 路径
                    │
                    ▼
        WARP wifi_tx_tuple_add()
            - 填充 FOE_WDMA_ID/RX_ID/WC_ID/BSS_ID/TID 等
            - 调用 ra_sw_nat_hook_tx(skb, wdma_rx_port)
                    │
                    ▼
        mtk_sw_nat_hook_tx() [第二阶段绑定]
            - 检查 is_hnat_pre_filled() == true
            - 填入 winfo.bssid/wcid, iblk2.rxid, winfo_pao.*
            - 设 iblk2.dp = wdma_rx_port
            - 清除 UDF_HNAT_PRE_FILLED
            - 设 bfib1.state = BIND
            - 写入硬件 FOE 表
                    │
                    ▼
        WiFi 芯片发送无线帧
        (后续同流包由 PPE 硬件直接加速到 WED/WiFi)
```

---

## 12. 排障索引

### 12.1 WiFi 加速不生效

**检查项**：

1. **WHNAT 是否启用**：
   ```
   cat /sys/kernel/debug/hnat/whnat_interface
   ```
   应显示已注册的 WiFi 接口（如 ra0/rax0）。若为空，WiFi 接口未注册到 `wifi_hook_if[]`。

2. **DTS compatible**：
   ```
   grep mtk-hnat /proc/device-tree/*/compatible
   ```
   MT7988 应为 `mediatek,mtk-hnat_v5`（whnat=true）。

3. **PPE 数量**：
   ```
   dmesg | grep "ppe num"
   ```
   MT7988 应显示 `ppe num = 3`。

4. **FOE 表项状态**：
   ```
   echo "0 <hash_index>" > /sys/kernel/debug/hnat/hnat_setting
   ```
   检查 entry_detail 输出中 State 是否为 BIND，dp 是否为 WDMA 端口（8/9/13）。

5. **WiFi TX hook 是否被调用**：
   设置 `debug_level=7`：
   ```
   echo "0 7" > /sys/kernel/debug/hnat/hnat_setting
   ```
   观察 dmesg 中 `mtk_sw_nat_hook_tx` 的输出，确认第二阶段绑定是否执行。

### 12.2 两阶段绑定卡在第一阶段

**症状**：FOE 表项停留在 UNBIND + `UDF_HNAT_PRE_FILLED` 状态，不进入 BIND。

**可能原因**：
- `mtk_sw_nat_hook_tx` 未被调用（WARP/WiFi 驱动问题）
- `skb_hnat_reason(skb) != HIT_UNBIND_RATE_REACH`（流量未达到绑定阈值 30 pps）
- `!is_magic_tag_valid(skb)` 或 `!IS_SPACE_AVAILABLE_HEAD(skb)`（skb headroom 不可用）
- `gmac_no` 不是 WDMA 端口（WARP 传入的 wdma_rx_port 错误）

### 12.3 SER 后流量不恢复

**检查项**：
1. WDMA PSE 端口是否重新启用：
   - WARP 日志中 `wdma_pse_port_config_state(warp->idx, true)` 是否执行
2. FOE 表是否被清除：
   - `foe_clear_all_bind_entries()` 会清除所有 PPE 所有表项
3. SMA 是否恢复：
   - 3 秒后定时器应恢复 SMA 为 `SMA_FWD_CPU_BUILD_ENTRY`
4. WiFi 接口是否重新注册：
   - WiFi SER 恢复后 `ppe_dev_register_hook` 应重新注册

### 12.4 关键调试命令

```bash
# 查看 WHNAT 注册的 WiFi 接口
cat /sys/kernel/debug/hnat/whnat_interface

# 手动注册 WiFi 接口
echo "ra0 1" > /sys/kernel/debug/hnat/whnat_interface

# 设置 debug level (0-7)
echo "0 7" > /sys/kernel/debug/hnat/hnat_setting

# 查看特定 PPE+entry 的表项详情
echo "2 <entry_index>" > /sys/kernel/debug/hnat/hnat_setting

# 删除特定表项
echo "4 <entry_index>" > /sys/kernel/debug/hnat/hnat_setting

# 清除所有表项
echo "4 -1" > /sys/kernel/debug/hnat/hnat_setting

# 查看 CPU reason 统计
echo "6 0" > /sys/kernel/debug/hnat/hnat_setting

# 设置绑定阈值
echo "1 30" > /sys/kernel/debug/hnat/hnat_setting
```

### 12.5 关键代码位置索引

| 功能 | 文件 | 行号 |
|---|---|---|
| IS_WHNAT 宏 | hnat.h | 1182-1184 |
| FROM_WED 宏 | hnat.h | 1129-1131 |
| is_hnat_pre_filled | hnat.h | 1272-1282 |
| UDF_HNAT_PRE_FILLED | hnat.h | 1254 |
| hnat_set_iif (WED 分支) | hnat_nf_hook.c | 794-796 |
| hnat_data_v5 (MT7988) | hnat.c | 1016-1022 |
| hnat_enable_hook (WHNAT 注册) | hnat.c | 651-676 |
| whnat_adjust_nf_hooks | hnat_nf_hook.c | 3453-3472 |
| skb_to_hnat_info (两阶段-阶段1) | hnat_nf_hook.c | 1549-2242 |
| mtk_sw_nat_hook_tx (两阶段-阶段2) | hnat_nf_hook.c | 2244-2573 |
| mtk_sw_nat_hook_rx | hnat_nf_hook.c | 2575-2593 |
| mtk_ppe_dev_register_hook | hnat_nf_hook.c | 2595-2644 |
| foe_clear_all_bind_entries | hnat_nf_hook.c | 308-331 |
| mtk_get_wdma_tx_port | hnat.c | 148-154 |
| mtk_get_wdma_rx_port | hnat.c | 156-166 |
| mtk_set_wdma_pse_port_state | hnat.c | 168-177 |
| mtk_hnat_nf_post_routing | hnat_nf_hook.c | 3011-3108 |
| wifi_tx_tuple_add (WARP) | warp_mtk.c | 133-213 |
| wifi_rx_tuple_add (WARP) | warp_mtk.c | 106-130 |
| ra_sw_nat_hook_rx 调用 (WiFi) | mt_data.c | 485-506 |
| warp_reset_handler (SER) | warp_main.c | 1402-1457 |
| MT7988 HNAT DTS | 9991-dsa-hnat.patch | 8-19 |
| whnat_interface debugfs | hnat_debugfs.c | 1418-1487, 3135 |
