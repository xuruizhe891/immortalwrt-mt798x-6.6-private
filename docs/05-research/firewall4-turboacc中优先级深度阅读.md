# firewall4 / turboacc 中优先级 深度阅读记录

> 第 4 轮 中优先级 代码研究产物。2026-06-22 会话 17 归档。
> 来源：子 agent 仔细阅读后输出。
> 目的：记录 firewall4 fullcone + flow-offload-disable + turboacc init.d 的关键事实，供写入固件后实机调试参考。

---

## 1. 研究范围

子 agent 速读 7 篇 docs/05-research/ 报告后筛出 24 条重读候选（最高优先级 11 + 高优先级 9 + 中优先级 4），中优先级 实际是 2 个研究问题分布在 4 个源文件：

| # | 路径 | 行数 | 来源 |
|---|---|---|---|
| 1 | docs/05-research/firewall4-fullcone-NAT与HNAT兼容性研究.md | 482 | 子 agent 清单 #23 (§6.1+§6.5) + #24 (§3) |
| 2 | package/network/config/firewall4/patches/001-firewall4-add-support-for-fullcone-nat.patch | 216 | firewall4-fullcone 研究 §2 引用 |
| 3 | package/network/config/firewall4/patches/002-forbid-using-flow-offload.patch | 22 | firewall4-fullcone 研究 §3 引用 |
| 4 | package/mtk/applications/luci-app-turboacc-mtk/root/etc/init.d/turboacc | 137 | firewall4-fullcone 研究 §7 引用 |

---

## 2. firewall4-fullcone 研究关键事实

### 2.1 fullcone 实现路径

- fullcone **不是** nftables 内核表达式：仓内 target/linux/ 树搜索 `nft_fullcone|NFTA_FULLCONE|eval_fullcone` 全部 0 命中（firewall4-fullcone 研究 §4.3）
- fullcone 实际由内核 682 patch `nf_conntrack_nat_mode` sysctl + `nf_nat_masquerade_ipv4()` 中的 fullcone 实现
- 用户态 nft 规则里的 `fullcone` 关键字大概率在 `nft_try_fullcone()` 探测时失败，从而被 firewall4 全局回退到普通 `masquerade`
- 真实路径：firewall4 退 masquerade + 内核 sysctl `nf_conntrack_nat_mode=2`

### 2.2 002 patch 作用

- 002 patch 强制移除 `flags offload` 与让 `resolve_offload_devices()` 永远返回空
- firewall4 完全不参与 nftables flowtable 的 software/hardware offload
- 加速路径只剩 MTK HNAT/WHNAT 一家

### 2.3 HNAT FOE entry 填充

- HNAT FOE entry 由 skb 上的 post-NAT 头部填充（`hnat_nf_hook.c` 中 `entry.ipv4_hnapt.new_sip = ntohl(iph->saddr)` 等）
- fullcone 在 conntrack 层选择的映射必须先生效，HNAT 才能正确编程 PPE
- fullcone permanent expectation 会延长 conntrack 生命周期，对 `fastpath_mh_eth_hnat_bind_rate=30`（默认）产生影响

### 2.4 WED + fullcone 互动风险（firewall4-fullcone 研究 §9.2，写入固件后必测）

- WED 卸载启用时 skb 自带 WED tag，进入 HNAT 时再叠加 fullcone permanent expectation
- 是否会导致 `HIT_UNBIND_RATE_REACH` 阶段绑错接口需要实机流量测试
- 测试方法：iperf3 UDP 双向流 + `cat /sys/kernel/debug/hnat/foe_dump`
- 这是 v8.1 写入固件后必须实测的"尚未识别的风险"

---

## 3. 001 patch 关键函数

`package/network/config/firewall4/patches/001-firewall4-add-support-for-fullcone-nat.patch`（216 行）

From Syrone Wong (2022-04-09) / Renew ZiMing Mo @ immortalwrt.org

### 3.1 defaults 段新增字段

```
option flow_offloading      0
option flow_offloading_hw   0
option fullcone             1   ← 默认开
option fullcone6            0
```

### 3.2 ruleset.uc:327-353

当 `zone.masq && fw4.default_option("fullcone")` 时：
- dstnat 链插入 zone-fullcone.uc
- srcnat 链改为不生成 zone-masq.uc（fullcone 替代 masquerade）

### 3.3 zone-fullcone.uc

仅一行规则：`meta nfproto ipv4 fullcone comment "..."`

### 3.4 fw4.uc:489-510 nft_try_fullcone()

构造最小 nft 测试规则 `add chain ... { fullcone; }`，用 `/usr/sbin/nft -c` 试，失败则 warn 并返回 false。

### 3.5 fw4.uc:1995-2031 回退逻辑

在 defaults 解析后调 `nft_try_fullcone()`，失败就 `delete defs.fullcone`，全局回退到 masquerade。

### 3.6 fw4.uc:1523 zone target 枚举

把 `fullcone` 加进 zone target 允许列表。

### 3.7 fw4.uc:2261-2275 zone dnat 强制

让 zone 在 fullcone 启用时强制开 `zone.dflags.dnat`（fullcone 需要 dstnat 链）。

### 3.8 与 7230v2 的关联

- v8.1 出厂 `/etc/config/firewall` 默认带 `fullcone=1`、`fullcone6=0`
- 内核 682 patch 已在仓内：`target/linux/generic/pending-6.6/682-add-bcm-fullconenat-support.patch`
- fullcone 对 UDP（无 helper 的）有效，对 TCP 仍是普通 masquerade
- 需实机 `nft list ruleset | grep fullcone` 确认探测是 ok 还是 fallback

---

## 4. 002 patch 关键事实

`package/network/config/firewall4/patches/002-forbid-using-flow-offload.patch`（22 行）

仅 2 处删除：

### 4.1 ruleset.uc:22-28

删除 `flags offload;` 一行——即使配置开了 `flow_offloading_hw`，生成的 flowtable 也不带 `flags offload`，彻底关掉 nftables 硬件 flowtable 路径。

### 4.2 fw4.uc:527-532

删除 `resolve_offload_devices()` 函数体里的 `if (!this.default_option("flow_offloading")) return [];` 改成无条件 `return [];`——任何配置下 firewall4 都不会把接口加进 software flowtable。

### 4.3 结论

- 这两处删除等于把 firewall4 的 flow offload 能力彻底锁死为不可用，无论 UCI 怎么配
- 配合 turboacc init.d 里仅当 `fastpath=mediatek_hnat` 时设置 hook_toggle，MTK HNAT 成为唯一加速器
- 一旦删除该 patch，firewall4 + nftables flowtable 与 MTK HNAT 会双加速器并存，已知会破坏 PPE entry
- **必须保留**

---

## 5. turboacc init.d 关键代码段

`package/mtk/applications/luci-app-turboacc-mtk/root/etc/init.d/turboacc`（137 行）

`START=90`（mtk-smp=99 之前），`STOP=10`

| 行 | 作用 |
|---|---|
| 14-22 | 互斥清退：若 fastpath != fast_classifier，rmmod fast_classifier；若 != shortcut_fe_cm，rmmod shortcut_fe_cm |
| 24-25 | 每次启动都 hook_toggle 0→1 一次复位——强制重置 HNAT hook |
| 26-28 | 若 fastpath != mediatek_hnat 但 mtkhnat ko 已加载，关 hook_toggle |
| 30-66 | case "$fastpath" 三分支：fast_classifier / shortcut_fe_cm / mediatek_hnat |
| 47-65 | mediatek_hnat 分支：写 hook_toggle、hnat_setting 8 v6开关、hnat_setting 7 bind_rate，读 fastpath_mh_eth_hnat_ap 字段 |
| 68-70 | fullcone 开关：config_get fullcone "config" "fullcone" "2" → 写入 /proc/sys/net/netfilter/nf_conntrack_nat_mode。默认 2 表示开 fullcone（682 patch 检查 != 0 即启用） |
| 72-77 | tcpcca 拥塞算法（默认 cubic）+ firewall restart |
| 79-116 | **破坏性逻辑**：若 fastpath_mh_eth_hnat_ap 是合法 IPv4 → 删 wan/wwan/wan6 + 把所有可用接口塞进 br-lan + 把 wireless.wifinet1/2 改到 lan——**用户不要给 fastpath_mh_eth_hnat_ap 填 IPv4** |
| 117-120 | wgetrc 强制 IPv4 + min_free_kbytes=4096 + drop_caches=3 |
| 128-133 | stop_service 会 ifconfig rai0 down; ra0 down——与 mtwifi 重启冲突 |

### 5.1 v8.1 出厂默认行为

- `/etc/config/turboacc.config.fastpath=mediatek_hnat`
- `fastpath_mh_eth_hnat=1`
- `fastpath_mh_eth_hnat_v6=1`
- `fastpath_mh_eth_hnat_bind_rate=30`
- `fullcone=2`

### 5.2 写入固件后必查项

- `cat /etc/config/turboacc` 验证默认值
- **不要给 `fastpath_mh_eth_hnat_ap` 填 IPv4**——会删 WAN 把设备变成纯 AP
- `service turboacc stop` 会断 WiFi（ra0/rai0 down），与 mtwifi 重启冲突

---

## 6. 写入固件后实测清单

1. `nft list ruleset | grep fullcone` — 验证 nft 探测路径（ok 还是 fallback masquerade）
2. `cat /etc/config/turboacc` — 验证默认值
3. `cat /proc/sys/net/netfilter/nf_conntrack_nat_mode` — 应为 2
4. `cat /sys/kernel/debug/hnat/hook_toggle` — 应为 1
5. iperf3 UDP 双向流 + `cat /sys/kernel/debug/hnat/foe_dump` — WED+fullcone bind 异常检查（firewall4-fullcone 研究 §9.2）
