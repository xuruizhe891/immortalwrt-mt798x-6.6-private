# firewall4 / nftables fullcone NAT 与 HNAT/WHNAT 硬件加速兼容性研究

> **研究目标**：梳理 ImmortalWrt mt798x-6.6-mtwifi 主线中，firewall4 如何通过补丁支持 `fullcone` NAT、为何必须关闭自身的 `flow offload`、nftables/libnftnl 用户态表达式的改动、内核 `682` patch 提供的 masquerade fullcone 机制，以及这些改动与 MTK HNAT/WHNAT 硬件加速路径之间的耦合关系。
>
> **阅读前提**：仓库根目录 `/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0613`，主线 `mt798x-mt799x-6.6-mtwifi`，HEAD `fd92c6fe4c`。
> 涉及的核心文件：
> - `package/network/config/firewall4/patches/001-firewall4-add-support-for-fullcone-nat.patch`
> - `package/network/config/firewall4/patches/002-forbid-using-flow-offload.patch`
> - `package/libs/libnftnl/patches/001-libnftnl-add-fullcone-expression-support.patch`
> - `package/network/utils/nftables/patches/002-nftables-add-fullcone-expression-support.patch`
> - `target/linux/generic/pending-6.6/682-add-bcm-fullconenat-support.patch`
> - `package/network/utils/fullconenat/Makefile`
> - `package/mtk/applications/luci-app-turboacc-mtk/root/etc/init.d/turboacc`
> - `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_nf_hook.c`

---

## 5 行摘要

- firewall4 通过 `001-firewall4-add-support-for-fullcone-nat.patch` 在 ucode 模板中引入 `fullcone` 规则，并在启动时用 `nft -c` 探测内核/用户态是否支持，不支持则全局回退到普通 masquerade。
- `002-forbid-using-flow-offload.patch` 主动禁用 firewall4 自身的 `flow offload`，避免与 HNAT/WHNAT 在 FOE/PPE 入口、flowtable 绑定上产生双加速器竞争。
- libnftnl 与 nftables 补丁分别在用户态增加 `fullcone` 表达式的 netlink 属性、词法/语法/线性化/反线性化支持，但当前仓库内核侧未找到对应的 `nft_fullcone` 表达式实现。
- 内核 `682-add-bcm-fullconenat-support.patch` 新增 `nf_conntrack_nat_mode` sysctl，在 `nf_nat_masquerade_ipv4()` 中通过 conntrack expectation 与 BCM-NAT helper 实现 UDP masquerade 的 fullcone 映射。
- turboacc-mtk 的 init 脚本通过切换 `nf_conntrack_nat_mode`、`hook_toggle`、IPv6 HNAT 与 bind rate 把“是否启用 fullcone”与“是否启用 HNAT/WHNAT”联动起来；HNAT 的 PPE entry 必须从 post-NAT 报文头中读取 `new_sip/new_sport`，因此 fullcone 的 NAT 结果必须与 conntrack/HW 表项保持一致。

---

## 1. firewall4 与 nftables 基础

OpenWrt 21.02+ 使用基于 nftables 的 firewall4，其规则集由 ucode 模板生成。基本 NAT 语句包括 `snat`、`dnat`、`masquerade` 以及本补丁新增的 `fullcone`。

在 firewall4 模板中：

- `zone-masq.uc` 负责生成传统的 `masquerade` 规则；
- `zone-fullcone.uc` 负责生成 `fullcone` 规则，语义上相当于“full cone NAT 版的 masquerade”。

`fullcone` 改变了 NAT 映射行为：

- 普通 `masquerade` 通常只在原方向建立映射，回程必须命中已有的 conntrack；
- `fullcone` 通过预先建立 expectation，让任意外部源地址/端口的回程报文都能命中同一映射，常用于 P2P/游戏场景。

---

## 2. `001` 补丁：运行时探测 `nft -c` 是否支持 `fullcone`，不支持则回退

补丁文件：`package/network/config/firewall4/patches/001-firewall4-add-support-for-fullcone-nat.patch`

### 2.1 配置开关

补丁在 `/etc/config/firewall` 的 `defaults` 段增加两个布尔选项：

```diff
--- a/root/etc/config/firewall
+++ b/root/etc/config/firewall
@@ -5,6 +5,10 @@ config defaults
 	option forward		REJECT
 # Uncomment this line to disable ipv6 rules
 #	option disable_ipv6	1
+	option flow_offloading	0
+	option flow_offloading_hw	0
+	option fullcone		1
+	option fullcone6	0
```

- `fullcone`：IPv4 fullcone NAT 开关；
- `fullcone6`：IPv6 fullcone NAT 开关（多数场景不需要）。

### 2.2 规则集模板：条件式插入 `fullcone`

`root/usr/share/firewall4/templates/ruleset.uc` 中：

```diff
+{%   if (zone.masq && fw4.default_option("fullcone")): %}
+		{%+ include("zone-fullcone.uc", { fw4, zone, family: 4, direction: "dstnat" }) %}
+{%   endif %}
```

并在 `srcnat` 链中：

```diff
-{%   if (zone.masq): %}
+{%   if (zone.masq && !fw4.default_option("fullcone")): %}
 {%    for (let saddrs in zone.masq4_src_subnets): %}
 {%     for (let daddrs in zone.masq4_dest_subnets): %}
 		{%+ include("zone-masq.uc", { fw4, zone, family: 4, saddrs, daddrs }) %}
```

当启用 `fullcone` 时，不再生成 `masquerade` 规则，而是使用新建的 `zone-fullcone.uc`：

```ucode
{# /usr/share/firewall4/templates/zone-fullcone.uc #}
		meta nfproto {{ fw4.nfproto(family) }} fullcone comment "!fw4: Handle {{
		zone.name
}} {{ fw4.nfproto(family, true) }} fullcone NAT {{ direction }} traffic"
```

### 2.3 运行时探测 `nft -c`

补丁在 `root/usr/share/ucode/fw4.uc` 中新增 `nft_try_fullcone()`：

```ucode
function nft_try_fullcone() {
	let nft_test =
		'add table inet fw4-fullcone-test; ' +
		'add chain inet fw4-fullcone-test dstnat { ' +
			'type nat hook prerouting priority -100; policy accept; ' +
			'fullcone; ' +
		'}; ' +
		'add chain inet fw4-fullcone-test srcnat { ' +
			'type nat hook postrouting priority -100; policy accept; ' +
			'fullcone; ' +
		'}; ';
	let cmd = sprintf("/usr/sbin/nft -c '%s' 2>/dev/null", replace(nft_test, "'", "'\\''"));
	let ok = system(cmd) == 0;
	if (!ok) {
		warn("nft_try_fullcone: cmd "+ cmd + "\n");
	}
	return ok;
}
```

在解析 `defaults` 后：

```ucode
+		if (!nft_try_fullcone()) {
+			delete defs.fullcone;
+			warn("nft_try_fullcone failed, disable fullcone globally\n");
+		}
```

这意味着：

1. 若当前系统里的 `nft` 或内核不支持 `fullcone` 表达式，`nft -c` 会返回非零；
2. firewall4 会删除 `fullcone`/`fullcone6` 开关，全局回退到普通 `masquerade`；
3. 避免生成内核无法执行的 nftables 规则。

---

## 3. `002` 补丁：为何禁用 firewall4 自身 flow offload

补丁文件：`package/network/config/firewall4/patches/002-forbid-using-flow-offload.patch`

该补丁只做两处删除：

```diff
--- a/root/usr/share/firewall4/templates/ruleset.uc
+++ b/root/usr/share/firewall4/templates/ruleset.uc
@@ -22,7 +22,6 @@
 		devices = {{ fw4.set(flowtable_devices, true) }};
 		counter;
 {% if (fw4.default_option("flow_offloading_hw")): %}
-		flags offload;
 {% endif %}
 	}
```

```diff
--- a/root/usr/share/ucode/fw4.uc
+++ b/root/usr/share/ucode/fw4.uc
@@ -527,7 +527,6 @@
 	},

 	resolve_offload_devices: function() {
-		if (!this.default_option("flow_offloading"))
 			return [];
```

效果：

- 即使配置里开了 `flow_offloading_hw`，生成的 flowtable 也不会带 `flags offload`；
- `resolve_offload_devices()` 直接返回空列表，firewall4 不会尝试把任何接口加入软件 flowtable。

原因：MTK HNAT/WHNAT 有自己的硬件转发路径（FOE/PPE），并依赖 skb 中的 HNAT magic tag、FOE entry 索引、interface magic 等元数据。如果 firewall4 同时启用 nftables 的 `flow offload`，则：

- nftables flowtable 会走 `nf_flow_table` 的通用硬件卸载接口；
- 这与 MTK HNAT hook 在 `pre_routing`、`post_routing`、`forward` 等位置的期望可能冲突；
- 双加速器会导致部分流被重复/错误绑定、PPE entry 状态不一致，甚至丢包。

因此该补丁主动让 firewall4 退出 offload 竞争，把加速完全交给 `mtkhnat` 驱动。

---

## 4. libnftnl / nftables `fullcone` 表达式支持

### 4.1 libnftnl

补丁文件：`package/libs/libnftnl/patches/001-libnftnl-add-fullcone-expression-support.patch`

新增 netlink 属性枚举：

```c
enum nft_fullcone_attributes {
	NFTA_FULLCONE_UNSPEC,
	NFTA_FULLCONE_FLAGS,
	NFTA_FULLCONE_REG_PROTO_MIN,
	NFTA_FULLCONE_REG_PROTO_MAX,
	__NFTA_FULLCONE_MAX
};
```

与 `masq`/`redir` 类似，支持 `flags`、`proto_min`、`proto_max` 三个属性。libnftnl 新增 `src/expr/fullcone.c`，注册：

```c
struct expr_ops expr_ops_fullcone = {
	.name		= "fullcone",
	.alloc_len	= sizeof(struct nftnl_expr_fullcone),
	.nftnl_max_attr	= __NFTNL_EXPR_FULLCONE_MAX - 1,
	...
};
```

### 4.2 nftables

补丁文件：`package/network/utils/nftables/patches/002-nftables-add-fullcone-expression-support.patch`

- 词法扫描器增加 `FULLCONE` token；
- 语法解析器增加 `fullcone_stmt`、`fullcone_stmt_alloc`、`fullcone_stmt_args`；
- `netlink_linearize.c` 把 `NFT_NAT_FULLCONE` 映射到 `alloc_nft_expr("fullcone")`；
- `netlink_delinearize.c` 新增 `netlink_parse_fullcone()`；
- `statement.c` 的 `nat_etype2str[]` 加入 `"fullcone"`。

这使 `nft` 命令行能够识别并生成如下规则：

```nft
meta nfproto ipv4 fullcone
```

### 4.3 关键观察：用户态与内核态的缺口

在仓库中搜索内核实现：

```text
$ rg -l "nft_fullcone|NFTA_FULLCONE|eval_fullcone" target/linux/
（无结果）
```

只有 `package/libs/libnftnl/...` 和 `package/network/utils/nftables/...` 两个用户态补丁包含 `NFTA_FULLCONE`。因此：

- 用户态可以解析/生成 `fullcone` netlink 报文；
- 当前内核源码树中**没有**看到对应的 `nft_fullcone` 表达式 eval 函数；
- 如果没有额外内核补丁，`nft -c` 中的 `fullcone` 规则很可能无法通过，firewall4 会按 2.3 节回退到 `masquerade`。

这也解释了为什么第 2 章的运行时探测如此重要。

---

## 5. 内核 `682` patch：masquerade fullcone 实现

补丁文件：`target/linux/generic/pending-6.6/682-add-bcm-fullconenat-support.patch`

该补丁不是在 nf_tables 层面新增 `fullcone` 表达式，而是在 `nf_nat_masquerade_ipv4()` 中实现“基于 conntrack expectation 的 full cone NAT”。

### 5.1 `nf_conntrack_nat_mode` sysctl

```diff
+unsigned int nf_conntrack_nat_mode __read_mostly = 1;
+EXPORT_SYMBOL(nf_conntrack_nat_mode);
```

```diff
+	[NF_SYSCTL_CT_NAT_MODE] = {
+		.procname	= "nf_conntrack_nat_mode",
+		.data		= &nf_conntrack_nat_mode,
+		.maxlen		= sizeof(int),
+		.mode		= 0644,
+		.proc_handler	= proc_dointvec,
+	},
```

默认值为 `1`，表示默认启用 fullcone（对无 helper 的 UDP 连接）。写入 `0` 则退化为普通 cone NAT。

### 5.2 在 `nf_nat_masquerade_ipv4()` 中启用 fullcone

```c
#define CHECK_PORT_PARITY(a, b) ((a%2)==(b%2))
       if (nf_conntrack_nat_mode != 0 /* nat_mode == full cone */
           && (nfct_help(ct) == NULL || nfct_help(ct)->helper == NULL)
           && nf_ct_protonum(ct) == IPPROTO_UDP) {
               ...
               /* 查找已有 expectation，复用映射端口 */
               exp = find_fullcone_exp(ct);
               if (exp) {
                       minport = maxport = exp->tuple.dst.u.udp.port;
               } else {
                       /* 从源端口开始扫描，保持奇偶性，避免冲突 */
                       for (newport = ntohs(minport), tmpport = ntohs(maxport);
                            newport <= tmpport; newport++) {
                               if (CHECK_PORT_PARITY(orgport, newport) &&
                                   !find_exp(newsrc, htons(newport), ct)) {
                                       minport = maxport = htons(newport);
                                       break;
                               }
                       }
               }
               ...
               nf_nat_setup_info(ct, &newrange, NF_NAT_MANIP_SRC);
               ...
               help->helper = &nf_conntrack_helper_bcm_nat;
       }
```

实现要点：

1. 只对无 ALG helper 的 UDP 连接启用 fullcone；
2. 通过 `find_fullcone_exp()` 在 expectation hash 中查找已存在的映射；
3. 新映射时尽量保持端口奇偶性（RFC 4787 4.2.2）；
4. 使用 `nf_nat_setup_info()` 直接写入 NAT 映射；
5. 给连接挂上 `BCM-NAT` helper，通过 `bcm_nat_expect()` 处理后续 incoming 连接的 DNAT 映射。

### 5.3 `xt_MASQUERADE` 扩展

```diff
+	range.min_addr.ip = mr->range[0].min_ip;
+	range.max_addr.ip = mr->range[0].max_ip;
```

让 iptables 的 `MASQUERADE` target 也能把用户指定的 IP range 传入 `nf_nat_masquerade_ipv4()`，从而复用同一套 fullcone 逻辑。

---

## 6. fullcone NAT 与 HNAT/WHNAT 的耦合

核心驱动文件：`target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_nf_hook.c`

### 6.1 HNAT 从 post-NAT 报文填充 PPE entry

在 `hnat_nf_hook.c` 的 IPv4 路径中，HNAT 从当前 skb 的 IP/端口头部提取 NAT 后的值，填入 FOE entry：

```c
entry.ipv4_hnapt.new_sip = ntohl(iph->saddr);
entry.ipv4_hnapt.new_dip = ntohl(iph->daddr);
...
entry.ipv4_hnapt.new_sport = ntohs(pptr->src);
entry.ipv4_hnapt.new_dport = ntohs(pptr->dst);
```

对于 IPv6 SNAT 路径同样：

```c
if (ct && (ct->status & IPS_SRC_NAT)) {
    entry.bfib1.pkt_type = IPV6_HNAPT;
    ...
    entry.ipv6_hnapt.new_sport = ntohs(pptr->src);
    entry.ipv6_hnapt.new_dport = ntohs(pptr->dst);
}
```

这说明 HNAT 加速的合法性**完全依赖于 skb 头部与 conntrack NAT 状态一致**。如果 fullcone 在 conntrack 层选择的公网端口/地址与 skb 头部不一致，PPE entry 就会编程错误，导致硬件转发异常。

### 6.2 HNAT/WHNAT 与 flow offload 的边界

`hnat_set_iif()` 区分了 WHNAT、LAN、LAN2、PPD、EXT、WAN 以及虚拟设备：

```c
if (IS_WHNAT(state->in) && FROM_WED(skb)) {
    return;
} else if (IS_WHNAT(state->in)) {
    skb_hnat_iface(skb) = FOE_MAGIC_GE_LAN;
} else if (IS_LAN(state->in)) {
    skb_hnat_iface(skb) = FOE_MAGIC_GE_LAN;
} ...
```

WHNAT 路径下，来自 WED（WiFi offload engine）的 skb 已经带 HNAT 信息，驱动不再重新设置 iif。

### 6.3 `ndo_flow_offload_check` 与 WHNAT/WED

在 `post_routing` 路径中，驱动调用网卡的硬件卸载探测回调：

```c
if (out->netdev_ops->ndo_flow_offload_check) {
    out->netdev_ops->ndo_flow_offload_check(&hw_path);
    out = (IS_GMAC1_MODE) ? hw_path.virt_dev : hw_path.dev;
}
```

这是 WHNAT 与 WED 协作的关键点：无线驱动通过该回调告诉 HNAT 实际转发路径，HNAT 据此决定是否绑定/更新 FOE entry。

### 6.4 为什么 002 补丁必须与 fullcone 协同

firewall4 自己的 `flow offload` 会占用 flowtable 并把skb 推入 `nf_flow_table`，这与 MTK HNAT 的 hook 点、FOE entry 生命周期、WED tag 处理可能冲突。关掉 software flow offload 后：

- 所有 NAT 仍由 firewall4/nftables 完成；
- HNAT 在 post_routing/forward 中根据 conntrack 与 skb 头部编程 PPE；
- fullcone 通过 `nf_conntrack_nat_mode` 在 conntrack 层固定映射，HNAT 看到的 post-NAT 头部就是一致的。

### 6.5 fullcone expectation 与 HNAT bind rate

HNAT 通常只在 `HIT_UNBIND_RATE_REACH` 时绑定 flow。fullcone 使用 permanent expectation 来维持映射，这会延长 conntrack 生命周期，因此也可能影响 HNAT entry 的老化与刷新节奏。turboacc 提供的 `fastpath_mh_eth_hnat_bind_rate` 配置（默认 30）会调节绑定速率，对 fullcone 大量 UDP 期望条目尤为重要。

---

## 7. `turboacc-mtk` init 脚本如何切换

脚本文件：`package/mtk/applications/luci-app-turboacc-mtk/root/etc/init.d/turboacc`

### 7.1 HNAT hook 总开关

启动时先把 hook 复位再打开：

```sh
echo 0 > /sys/kernel/debug/hnat/hook_toggle
echo 1 > /sys/kernel/debug/hnat/hook_toggle
```

如果 fastpath 不是 `mediatek_hnat`，则关闭：

```sh
if [ "$fastpath" != "mediatek_hnat" ] && lsmod | grep -q "mtkhnat"; then
    echo "0" > "/sys/kernel/debug/hnat/hook_toggle" 2>"/dev/null"
fi
```

### 7.2 HNAT 详细配置

当 `fastpath="mediatek_hnat"` 时：

```sh
"mediatek_hnat")
    ...
    echo "$fastpath_mh_eth_hnat" > "$hnat_path/hook_toggle"

    if [ "$fastpath_mh_eth_hnat" -eq "1" ]; then
        config_get_bool "fastpath_mh_eth_hnat_v6" ... "1"
        echo "8 $fastpath_mh_eth_hnat_v6" > "$hnat_path/hnat_setting"

        config_get "fastpath_mh_eth_hnat_bind_rate" ... "30"
        echo "7 $fastpath_mh_eth_hnat_bind_rate" > "$hnat_path/hnat_setting"

        config_get "fastpath_mh_eth_hnat_ap" ... ""
    fi
    ;;
```

- `hook_toggle`：HNAT 钩子总开关；
- `hnat_setting 8 <v6>`：IPv6 HNAT 开关；
- `hnat_setting 7 <rate>`：bind rate；
- `fastpath_mh_eth_hnat_ap`：AP 模式桥接配置。

### 7.3 fullcone 开关

```sh
local fullcone
config_get "fullcone" "config" "fullcone" "2"
echo "$fullcone" > /proc/sys/net/netfilter/nf_conntrack_nat_mode
```

默认值 `2` 写入 `nf_conntrack_nat_mode`，触发 682 patch 中的 fullcone 路径；写入 `0` 则关闭。

随后脚本会 `firewall restart`，让 firewall4 重新生成规则并执行 `nft_try_fullcone()` 探测。

---

## 8. 排查命令

| 命令 | 作用 |
|------|------|
| `nft list ruleset \| grep fullcone` | 检查 firewall4 实际是否生成了 `fullcone` 规则；若探测失败则回退到 `masquerade`，此处应无 `fullcone`。 |
| `cat /proc/sys/net/netfilter/nf_conntrack_nat_mode` | 查看当前 fullcone 模式：`0`=普通 cone，`非0`=fullcone。 |
| `cat /sys/kernel/debug/hnat/hook_toggle` | 查看 HNAT hook 是否开启。 |
| `cat /sys/kernel/debug/hnat/hnat_setting` | 查看 IPv6 HNAT、bind rate 等子配置。 |
| `conntrack -L` | 查看 conntrack 条目，重点观察 UDP 连接的 NAT 映射是否与期望一致。 |
| `dmesg \| grep -i "bcm_nat\|hnat"` | 查看内核 fullcone helper 与 HNAT 调试/错误日志。 |
| `cat /sys/kernel/debug/hnat/hook_toggle` | 配合 `/sys/kernel/debug/hnat/foe_dump` 可查看 PPE entry 的 `new_sip/new_sport`。 |

---

## 9. 待进一步研究

1. **nftables `fullcone` 表达式在内核的完整落地路径**：当前仓库只找到用户态 libnftnl/nftables 补丁，内核源码中缺少 `nft_fullcone` eval 实现。需要确认在实际运行固件中是否另有内核补丁，或者 firewall4 的运行时探测总是失败并回退到 `masquerade + nf_conntrack_nat_mode` 模式。

2. **WHNAT/WED + fullcone expectation 的交互**：当 WiFi 启用 WED 卸载时，skb 从无线侧进入 HNAT 的数据路径已带有 WED tag。fullcone 产生的 permanent expectation 是否会导致 HNAT 在 `HIT_UNBIND_RATE_REACH` 阶段绑定到错误接口或无法刷新，需要实际流量测试验证。

3. **IPv6 fullcone 与 HNAT V3 的兼容性**：本仓库 HNAT 驱动支持 NETSYS_V3，`IPV6_HNAPT` 路径已预留 `new_ipv6_ip` 字段。`fullcone6` 在 firewall4 中默认关闭，其在内核 `nf_nat_masquerade_ipv6()` 中是否有对应 fullcone 逻辑尚需补充。

4. **fullconenat 包与 nftables 路径的取舍**：`package/network/utils/fullconenat/Makefile` 仍构建基于 iptables 的 `xt_FULLCONENAT.ko` 与用户态 so。在 firewall4/nftables 场景下，应确认该包是否仍被选中，还是完全由 682 patch 的 masquerade fullcone 替代。

---

*文档编号：N07*  
*创建日期：2026-06-15*  
*对应分支：`docs/n07-firewall4-fullcone-20260615`*
