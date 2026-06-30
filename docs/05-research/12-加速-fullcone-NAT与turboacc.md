# MTK fullcone NAT与turboacc加速研究记录

> **研究目标**：梳理 ImmortalWrt mt798x-6.6-mtwifi 主线中 firewall4 fullcone NAT 补丁体系、内核 `682` patch 的 masquerade fullcone 机制、turboacc-mtk 的 LuCI 面板与 init 开关联动，以及这些改动与 MTK HNAT/WHNAT 硬件加速路径之间的耦合关系。
>
> **涉及核心路径**：
> - `package/network/config/firewall4/patches/`
> - `package/network/utils/nftables/patches/`
> - `package/libs/libnftnl/patches/`
> - `package/mtk/applications/luci-app-turboacc-mtk/`
> - `target/linux/generic/pending-6.6/682-add-bcm-fullconenat-support.patch`
> - `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_nf_hook.c`

> **版本：V2（2026-06-30 重组）** — 按仓库代码路径重新分块，合并 `tmp/ai-sessions/` 精读/深读笔记。上一版本：V1（原 03-14 旧编号文档）。
---

## 1. firewall4 与 nftables 基础

OpenWrt 21.02+ 使用基于 nftables 的 firewall4，其规则集由 ucode 模板生成。基本 NAT 语句包括 `snat`、`dnat`、`masquerade` 以及本补丁新增的 `fullcone`。

在 firewall4 模板中：

- `zone-masq.uc` 负责生成传统的 `masquerade` 规则；
- `zone-fullcone.uc` 负责生成 `fullcone` 规则，语义上相当于"full cone NAT 版的 masquerade"。

`fullcone` 改变了 NAT 映射行为：

- 普通 `masquerade` 通常只在原方向建立映射，回程必须命中已有的 conntrack；
- `fullcone` 通过预先建立 expectation，让任意外部源地址/端口的回程报文都能命中同一映射，常用于 P2P/游戏场景。

---

## 2. fullcone 补丁分析

### 2.1 001 补丁：firewall4 fullcone 支持与运行时探测

补丁文件：`package/network/config/firewall4/patches/001-firewall4-add-support-for-fullcone-nat.patch`

#### 配置开关

补丁在 `/etc/config/firewall` 的 `defaults` 段增加两个布尔选项：

```diff
+	option flow_offloading	0
+	option flow_offloading_hw	0
+	option fullcone		1
+	option fullcone6	0
```

- `fullcone`：IPv4 fullcone NAT 开关；
- `fullcone6`：IPv6 fullcone NAT 开关（多数场景不需要）。

#### 规则集模板

`root/usr/share/firewall4/templates/ruleset.uc` 中条件式插入 `fullcone`：

```diff
+{%   if (zone.masq && fw4.default_option("fullcone")): %}
+		{%+ include("zone-fullcone.uc", { fw4, zone, family: 4, direction: "dstnat" }) %}
+{%   endif %}
```

并在 `srcnat` 链中：当启用 `fullcone` 时，不再生成 `masquerade` 规则，而是使用新建的 `zone-fullcone.uc`：

```ucode
{# /usr/share/firewall4/templates/zone-fullcone.uc #}
		meta nfproto {{ fw4.nfproto(family) }} fullcone comment "!fw4: Handle {{
		zone.name
}} {{ fw4.nfproto(family, true) }} fullcone NAT {{ direction }} traffic"
```

#### 运行时探测 nft -c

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

这意味着：若当前系统里的 `nft` 或内核不支持 `fullcone` 表达式，`nft -c` 会返回非零；firewall4 会删除 `fullcone`/`fullcone6` 开关，全局回退到普通 `masquerade`；避免生成内核无法执行的 nftables 规则。

### 2.2 002 补丁：禁用 firewall4 自身 flow offload

补丁文件：`package/network/config/firewall4/patches/002-forbid-using-flow-offload.patch`

该补丁只做两处删除：

```diff
--- a/root/usr/share/firewall4/templates/ruleset.uc
+++ b/root/usr/share/firewall4/templates/ruleset.uc
-		flags offload;
```

```diff
--- a/root/usr/share/ucode/fw4.uc
+++ b/root/usr/share/ucode/fw4.uc
-		if (!this.default_option("flow_offloading"))
 			return [];
```

效果：即使配置里开了 `flow_offloading_hw`，生成的 flowtable 也不会带 `flags offload`；`resolve_offload_devices()` 直接返回空列表，firewall4 不会尝试把任何接口加入软件 flowtable。

原因：MTK HNAT/WHNAT 有自己的硬件转发路径（FOE/PPE），并依赖 skb 中的 HNAT magic tag、FOE entry 索引、interface magic 等元数据。如果 firewall4 同时启用 nftables 的 `flow offload`，则 nftables flowtable 会走 `nf_flow_table` 的通用硬件卸载接口，与 MTK HNAT hook 在 `pre_routing`、`post_routing`、`forward` 等位置的期望可能冲突；双加速器会导致部分流被重复/错误绑定、PPE entry 状态不一致，甚至丢包。因此该补丁让 firewall4 不再参与 offload，将加速交由 `mtkhnat` 驱动。

### 2.3 libnftnl / nftables fullcone 表达式支持

#### libnftnl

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

#### nftables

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

#### 用户态与内核态的缺口

在仓库中搜索内核实现：

```text
$ rg -l "nft_fullcone|NFTA_FULLCONE|eval_fullcone" target/linux/
（无结果）
```

只有 `package/libs/libnftnl/...` 和 `package/network/utils/nftables/...` 两个用户态补丁包含 `NFTA_FULLCONE`。因此用户态可以解析/生成 `fullcone` netlink 报文，但当前内核源码树中**没有**看到对应的 `nft_fullcone` 表达式 eval 函数。如果没有额外内核补丁，`nft -c` 中的 `fullcone` 规则很可能无法通过，firewall4 会按 2.1 节运行时探测回退到 `masquerade`。这说明了运行时探测的必要性。

---

## 3. 内核 fullcone 机制（682 补丁）

补丁文件：`target/linux/generic/pending-6.6/682-add-bcm-fullconenat-support.patch`

该补丁不是在 nf_tables 层面新增 `fullcone` 表达式，而是在 `nf_nat_masquerade_ipv4()` 中实现"基于 conntrack expectation 的 full cone NAT"。

### 3.1 nf_conntrack_nat_mode sysctl

```c
unsigned int nf_conntrack_nat_mode __read_mostly = 1;
EXPORT_SYMBOL(nf_conntrack_nat_mode);
```

```c
[NF_SYSCTL_CT_NAT_MODE] = {
	.procname	= "nf_conntrack_nat_mode",
	.data		= &nf_conntrack_nat_mode,
	.maxlen		= sizeof(int),
	.mode		= 0644,
	.proc_handler	= proc_dointvec,
},
```

默认值为 `1`，表示默认启用 fullcone（对无 helper 的 UDP 连接）。写入 `0` 则退化为普通 cone NAT。

### 3.2 在 nf_nat_masquerade_ipv4() 中启用 fullcone

实现要点：

1. 只对无 ALG helper 的 UDP 连接启用 fullcone；
2. 通过 `find_fullcone_exp()` 在 expectation hash 中查找已存在的映射；
3. 新映射时尽量保持端口奇偶性（RFC 4787 4.2.2）；
4. 使用 `nf_nat_setup_info()` 直接写入 NAT 映射；
5. 给连接挂上 `BCM-NAT` helper，通过 `bcm_nat_expect()` 处理后续 incoming 连接的 DNAT 映射。

### 3.3 xt_MASQUERADE 扩展

让 iptables 的 `MASQUERADE` target 也能把用户指定的 IP range 传入 `nf_nat_masquerade_ipv4()`，从而复用同一套 fullcone 逻辑。

---

## 4. turboacc LuCI 面板

### 4.1 架构概述

`luci-app-turboacc-mtk` 使用现代 LuCI 架构（JavaScript view + rpcd），不是传统 Lua CBI。

- 菜单注册：`root/usr/share/luci/menu.d/luci-app-turboacc.json`（Network → TurboACC）
- 前端视图：`htdocs/luci-static/resources/view/turboacc.js`
- 后端 RPC：`root/usr/libexec/rpcd/luci.turboacc`（Lua）

### 4.2 面板开关与 UCI 选项

turboacc.js 中定义的表单选项（`form.NamedSection, 'config'`）：

| UI 开关 | UCI 选项 | 默认值 | 可选值 | 依赖条件 |
|---------|----------|--------|--------|----------|
| Fastpath engine | `fastpath` | disabled | disabled / flow_offloading / fast_classifier / shortcut_fe_cm / mediatek_hnat | 无 |
| Hardware flow offloading | `fastpath_fo_hw` | 0 | 0/1 | fastpath=flow_offloading |
| Bridge Acceleration | `fastpath_fc_br` | 0 | 0/1 | fastpath=fast_classifier |
| IPv6 acceleration | `fastpath_fc_ipv6` | 0 | 0/1 | fastpath=fast_classifier + IPv6 可用 |
| Enable ethernet HNAT | `fastpath_mh_eth_hnat` | 1 | 0/1 | fastpath=mediatek_hnat |
| Enable ethernet IPv6 HNAT | `fastpath_mh_eth_hnat_v6` | 1 | 0/1 | fastpath_mh_eth_hnat=1 |
| Enable AP Mode | `fastpath_mh_eth_hnat_ap` | "" | IPv4 地址 | fastpath_mh_eth_hnat=1 |
| HNAT bind rate threshold | `fastpath_mh_eth_hnat_bind_rate` | 30 | 1–30 | fastpath_mh_eth_hnat=1 |
| Number of HNAT PPE | `fastpath_mh_eth_hnat_ppenum` | 2 | 1/2 | fastpath_mh_eth_hnat=1 |
| Full cone NAT | `fullcone` | 0 | 0(禁用) / 2(Boardcom) | 无 |
| TCP CCA | `tcpcca` | cubic | 动态检测 | 无 |

**关键注意事项**：

1. `flow_offloading` 选项在 mt798x 上被硬编码禁用（rpcd 中 `hasFLOWOFFLOADING = false`），UI 不会显示此选项。
2. `fullcone` 默认值不一致：JS 前端默认 `0`，但 uci-defaults 设置 `1`。首次启动后实际值为 `1`。
3. `fastpath_mh_eth_hnat_macvlan` 在 uci-defaults 中设置（=0），但 UI 中无对应开关，init.d 也未使用——它是遗留配置。
4. `fastpath_mh_eth_hnat_ppenum` 在 init.d 中未被使用（仅 uci-defaults 设置），UI 标注"重启后生效"。

### 4.3 PPE 数实时显示

rpcd 后端提供 `getMTKPPEStat` 方法，通过读取 `/sys/kernel/debug/hnat/hnat_stats` 获取：

- `PPE_NUM`：PPE 总数
- `BIND_PPE#`：每个 PPE 已绑定的连接数
- `ALL_PPE#`：每个 PPE 总连接数

前端每 3 秒轮询 `getMTKPPEStatus()`，以进度条形式显示已绑定/总数。

### 4.4 状态轮询与表单提交流程

1. **页面加载**：`uci.load('turboacc')` + `getSystemFeatures()` + `getMTKPPEStat()`
2. **定时轮询**：
   - `getServiceStatus()`：每默认间隔获取 FastPath/FullCone/TCPCCA 状态
   - `getMTKPPEStatus()`：每 3 秒获取 PPE 绑定统计
3. **状态显示**：
   - FastPath Engine：绿色=活跃，红色=Disabled，` / ` 分隔表示部分禁用
   - Full Cone NAT：绿色=活跃类型，红色=Disabled
   - TCP CCA：绿色=当前算法名（大写）
4. **表单提交**：通过标准 UCI 机制保存，触发 `procd_add_reload_trigger` → `reload_service()` → `start()`

---

## 5. turboacc init 脚本（HNAT/WHNAT/fullcone 联动逻辑）

脚本文件：`package/mtk/applications/luci-app-turboacc-mtk/root/etc/init.d/turboacc`

- **START=90**，**STOP=10**
- **USE_PROCD=1**（procd 管理）
- **reload_service()** = start()（重载即重启；注意：reload 路径不经 stop_service，不会触发 WiFi down）

### 5.1 start_service() 完整流程

```
1. config_load turboacc

2. 清理非选中的 fastpath 模块：
   - if fastpath != fast_classifier: rmmod fast_classifier, 清理 /dev/sfe_ipv6
   - if fastpath != shortcut_fe_cm: rmmod shortcut_fe_cm

3. HNAT hook 切换（先关后开）：
   echo 0 > /sys/kernel/debug/hnat/hook_toggle
   echo 1 > /sys/kernel/debug/hnat/hook_toggle
   if fastpath != mediatek_hnat: echo 0 > hook_toggle

4. 按 fastpath 类型加载模块：
   case "mediatek_hnat":
     echo $hnat > hook_toggle
     if hnat==1:
       echo "8 $v6" > hnat_setting         ← IPv6 HNAT
       echo "7 $bind_rate" > hnat_setting  ← 绑定速率
       读取 fastpath_mh_eth_hnat_ap

5. 设置全锥形 NAT：
   echo $fullcone > /proc/sys/net/netfilter/nf_conntrack_nat_mode

6. 设置 TCP CCA：
   sysctl -w net.ipv4.tcp_congestion_control=$tcpcca

7. 重启防火墙：
   uci commit firewall
   /etc/init.d/firewall restart

8. AP 模式陷阱（如果 fastpath_mh_eth_hnat_ap 是有效 IPv4）：
   ⚠️ 以下操作不可通过 UI 逆向：
   a. uci delete network.wan / wwan / wan6
   b. 检测 eth0/eth1/wan 接口，添加到 br-lan 桥接端口
   c. uci set dhcp.lan.ignore=1
   d. uci set network.lan.ipaddr="$ap_ip"
   e. uci set wireless.wifinet1/2.network='lan'
   f. uci commit

9. 其他设置：
   echo "prefer-family = IPv4" >> /etc/wgetrc
   echo 4096 > /proc/sys/vm/min_free_kbytes
   echo 3 > /proc/sys/vm/drop_caches
```

### 5.2 stop_service() 与 WiFi down

```sh
ifconfig rai0 down    ← 关闭 5G WiFi 接口
ifconfig ra0 down     ← 关闭 2.4G WiFi 接口
echo 0 > /sys/kernel/debug/hnat/hook_toggle  ← 关闭 HNAT
stop                  ← procd stop
```

**重要设计细节**：

- stop_service 会关闭 WiFi 接口（rai0/ra0）。这是上游 commit `bf810f6a` 有意为之的设计（原为 `wifi down`），用于 HNAT 关闭时重建 WiFi↔WED 硬件卸载数据路径。
- **stop 后 restart 时 `start_service` 不含 `ifconfig rai0/ra0 up`**，WiFi 不会自动恢复——需手动 `ifconfig rai0 up; ifconfig ra0 up`。
- reload 路径（LuCI 配置变更触发）不经过 stop_service，**不会踢 WiFi**。只有显式 `stop` 或 `restart` 才会。

### 5.3 fullcone 开关

```sh
local fullcone
config_get "fullcone" "config" "fullcone" "2"
echo "$fullcone" > /proc/sys/net/netfilter/nf_conntrack_nat_mode
```

默认值 `2` 写入 `nf_conntrack_nat_mode`，触发 682 patch 中的 fullcone 路径；写入 `0` 则关闭。随后脚本会 `firewall restart`，让 firewall4 重新生成规则并执行 `nft_try_fullcone()` 探测。

### 5.4 uci-defaults 自动检测

`root/etc/uci-defaults/turboacc` 在首次启动时自动检测并设置：

| 检测条件 | 设置值 |
|----------|--------|
| mtkhnat.ko 存在 | fastpath=mediatek_hnat, fastpath_mh_eth_hnat=1, fastpath_mh_eth_hnat_v6=1, fastpath_mh_eth_hnat_bind_rate=30, fastpath_mh_eth_hnat_ppenum=2 |
| fast-classifier.ko 存在 | fastpath=fast_classifier, fastpath_fc_br=1, fastpath_fc_ipv6=1/0(取决于 IPv6) |
| shortcut-fe-cm.ko 存在 | fastpath=shortcut_fe_cm |
| 都不存在 | fastpath=none |
| 始终 | fullcone=1 |

---

## 6. 与 HNAT/WHNAT 的耦合

核心驱动文件：`target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_nf_hook.c`

### 6.1 HNAT 从 post-NAT 报文填充 PPE entry

在 IPv4 路径中，HNAT 从当前 skb 的 IP/端口头部提取 NAT 后的值，填入 FOE entry：

```c
entry.ipv4_hnapt.new_sip = ntohl(iph->saddr);
entry.ipv4_hnapt.new_dip = ntohl(iph->daddr);
entry.ipv4_hnapt.new_sport = ntohs(pptr->src);
entry.ipv4_hnapt.new_dport = ntohs(pptr->dst);
```

对于 IPv6 SNAT 路径同样。这说明 HNAT 加速的合法性**依赖于 skb 头部与 conntrack NAT 状态一致**。如果 fullcone 在 conntrack 层选择的公网端口/地址与 skb 头部不一致，PPE entry 就会编程错误，导致硬件转发异常。

### 6.2 WHNAT/WED 与 ndo_flow_offload_check

`hnat_set_iif()` 区分 WHNAT、LAN、LAN2、PPD、EXT、WAN 以及虚拟设备：WHNAT 路径下，来自 WED（WiFi offload engine）的 skb 已经带 HNAT 信息，驱动不再重新设置 iif。

在 `post_routing` 路径中，驱动调用网卡的硬件卸载探测回调：

```c
if (out->netdev_ops->ndo_flow_offload_check) {
    out->netdev_ops->ndo_flow_offload_check(&hw_path);
    out = (IS_GMAC1_MODE) ? hw_path.virt_dev : hw_path.dev;
}
```

这是 WHNAT 与 WED 协作的关键点：无线驱动通过该回调告诉 HNAT 实际转发路径，HNAT 据此决定是否绑定/更新 FOE entry。

### 6.3 002 补丁与 fullcone 协同

firewall4 自己的 `flow offload` 会使用 flowtable 并把 skb 推入 `nf_flow_table`，这与 MTK HNAT 的 hook 点、FOE entry 生命周期、WED tag 处理可能冲突。关掉 software flow offload 后：

- 所有 NAT 仍由 firewall4/nftables 完成；
- HNAT 在 post_routing/forward 中根据 conntrack 与 skb 头部编程 PPE；
- fullcone 通过 `nf_conntrack_nat_mode` 在 conntrack 层固定映射，HNAT 看到的 post-NAT 头部就是一致的。

### 6.4 fullcone expectation 与 HNAT bind rate

HNAT 通常只在 `HIT_UNBIND_RATE_REACH` 时绑定 flow。fullcone 使用 permanent expectation 来维持映射，这会延长 conntrack 生命周期，因此也可能影响 HNAT entry 的老化与刷新节奏。turboacc 提供的 `fastpath_mh_eth_hnat_bind_rate` 配置（默认 30）会调节绑定速率，对 fullcone 产生的大量 UDP 期望条目影响更明显。

### 6.5 turboacc 与 WiFi 的交互点

| 交互点 | 机制 | 说明 |
|--------|------|------|
| WHNAT 状态读取 | rpcd grep dat 文件 | 检查 init dat 中 `WHNAT=1` 判断无线 HNAT |
| stop_service 关闭 WiFi | ifconfig rai0/ra0 down | 停止 turboacc 会断开无线（重建 WED DMA 路径所需） |
| AP 模式修改 wireless UCI | uci set wireless.wifinet1/2.network='lan' | AP 模式将无线绑定到 lan |
| WiFi restart 管理 WARP | mtwifi_restart() rmmod/modprobe | WiFi 重启联动 WARP 模块 |

WARP 模块加载/卸载顺序：
```
卸载：mt_whnat → fwdd stop → mtfwd → mtk_warp_proxy → mtk_warp → mt7915_mt_wifi → mt_wifi
加载：mt_wifi → mt7915_mt_wifi → mtk_warp → mtk_warp_proxy → mtfwd → fwdd start → mt_whnat
```

---

## 7. 常见问题排查

### 7.1 fullcone / firewall4 排查

| 命令 | 作用 |
|------|------|
| `nft list ruleset \| grep fullcone` | 检查 firewall4 是否生成了 `fullcone` 规则；若探测失败则回退到 `masquerade`，此处应无 `fullcone` |
| `cat /proc/sys/net/netfilter/nf_conntrack_nat_mode` | 查看当前 fullcone 模式：`0`=普通 cone，`非0`=fullcone |
| `cat /sys/kernel/debug/hnat/hook_toggle` | 查看 HNAT hook 是否开启 |
| `cat /sys/kernel/debug/hnat/hnat_setting` | 查看 IPv6 HNAT、bind rate 等子配置 |
| `conntrack -L` | 查看 conntrack 条目，重点观察 UDP 连接的 NAT 映射是否与期望一致 |
| `dmesg \| grep -i "bcm_nat\|hnat"` | 查看内核 fullcone helper 与 HNAT 调试/错误日志 |
| `cat /sys/kernel/debug/hnat/foe_dump` | 查看 PPE entry 的 new_sip/new_sport |

### 7.2 turboacc / HNAT 排查

| 症状 | 可能原因 | 排查方法 |
|------|----------|----------|
| HNAT 不工作 | mtkhnat.ko 未加载 | `lsmod \| grep mtkhnat`；`cat /sys/kernel/debug/hnat/hook_toggle` |
| HNAT 不工作 | hook_toggle=0 | `echo 1 > /sys/kernel/debug/hnat/hook_toggle` |
| 无线 HNAT 显示 Disabled | dat 中 WHNAT=0 | `grep WHNAT /etc/wireless/mediatek/*.dat` |
| UI 不显示 flow_offloading | mt798x 硬编码禁用 | 正常行为（rpcd hasFLOWOFFLOADING=false） |
| AP 模式启用后无法恢复 | WAN 被删除 | 需手动恢复 `uci set network.wan=...`，或重置路由器 |
| PPE 绑定数为 0 | 无流量或绑定阈值过高 | 降低 `fastpath_mh_eth_hnat_bind_rate` |
| stop turboacc 后 WiFi 断开 | stop_service 关闭 ra0/rai0 | 正常行为；restart 后需手动 `ifconfig rai0 up; ifconfig ra0 up` |
| fullcone 不生效 | nf_conntrack_nat_mode=0 | `cat /proc/sys/net/netfilter/nf_conntrack_nat_mode` |
| TCP CCA 不生效 | 内核不支持 | `cat /proc/sys/net/ipv4/tcp_available_congestion_control` |
| uci-defaults 未执行 | 首次启动未触发 | 手动执行 `/etc/uci-defaults/turboacc` |
| Firewall 规则不生效 | nft_try_fullcone 探测失败 | 检查 `dmesg` 中是否有 "nft_try_fullcone failed" 警告 |

---

## 8. 待进一步研究

1. **nftables `fullcone` 表达式在内核的完整实现路径**：当前仓库只找到用户态 libnftnl/nftables 补丁，内核源码中缺少 `nft_fullcone` eval 实现。需要确认在实际运行固件中是否另有内核补丁，或者 firewall4 的运行时探测总是失败并回退到 `masquerade + nf_conntrack_nat_mode` 模式。

2. **WHNAT/WED + fullcone expectation 的交互**：当 WiFi 启用 WED 卸载时，skb 从无线侧进入 HNAT 的数据路径已带有 WED tag。fullcone 产生的 permanent expectation 是否会导致 HNAT 在 `HIT_UNBIND_RATE_REACH` 阶段绑定到错误接口或无法刷新，需要实际流量测试验证。

3. **IPv6 fullcone 与 HNAT V3 的兼容性**：本仓库 HNAT 驱动支持 NETSYS_V3，`IPV6_HNAPT` 路径已预留 `new_ipv6_ip` 字段。`fullcone6` 在 firewall4 中默认关闭，其在内核 `nf_nat_masquerade_ipv6()` 中是否有对应 fullcone 逻辑尚需补充。

4. **fullconenat 包与 nftables 路径的取舍**：`package/network/utils/fullconenat/Makefile` 仍构建基于 iptables 的 `xt_FULLCONENAT.ko` 与用户态 so。在 firewall4/nftables 场景下，应确认该包是否仍被选中，还是完全由 682 patch 的 masquerade fullcone 替代。

5. **AP 模式不可逆陷阱**：`fastpath_mh_eth_hnat_ap` 一旦填入有效 IP 并保存，init.d 会删除 network.wan/wwan/wan6、禁用 DHCP、修改 LAN IP、修改 wireless 绑定。这些操作通过 `uci commit` 永久生效，无法通过 UI 逆向恢复。需明确是否应将此选项隐藏或增加警告。

6. **stop_service WiFi down 的恢复机制**：stop 后 restart 不会自动 up WiFi 接口。需确认这是否是预期行为，或应在 start_service 中增加 WiFi up 逻辑。

7. **turboacc Makefile 依赖过大**：依赖列表包含 wireguard、btrfs、ttyd、bonding 等包，可能并非严格必要但会拉入大量包。

---

## 勘误记录

| 日期 | 勘误内容 | 来源 |
|------|----------|------|
| 2026-06-30 | 新建文档，合并原 `13-加速-fullcone-NAT.md` 与 `精读-datconf与turboacc.md` 第二部分 | — |
| 2026-06-30 | 原 13 号文档中 firewall4 补丁编号 001/002 对应本节第 2 章，内核 682 补丁对应第 3 章 | 13-加速-fullcone-NAT.md |
| 2026-06-30 | turboacc 面板分析来源于 `精读-datconf与turboacc.md` §7–§8（UCI 选项表）、init 脚本分析来源于 §10、联动来源于 §11、排查来源于 §13.2 | 精读-datconf与turboacc.md |
| 2026-06-30 | 保留 V9.1 补充分析（reload 不触发 WiFi down、stop_service 上游演变 bf810f6a） | 精读-datconf与turboacc.md §13 附 |

---

*创建日期：2026-06-30*
*合并自：`docs/05-research/13-加速-fullcone-NAT.md`（原文档） + `tmp/ai-sessions/精读-datconf与turboacc.md`（第二部分）*
