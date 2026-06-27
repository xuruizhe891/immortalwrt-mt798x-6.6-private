# MTK HNAT PPE 分流机制与 PPE2 启用研究

> 设备：TP-Link TL-7DR7230 v2（MT7988D，NETSYS V3，硬件 3 个 PPE）。
> 驱动：闭源 `mtk_hnat`（`CONFIG_NET_MEDIATEK_HNAT=m`，产物 `mtkhnat.ko`）。开源 `mtk_eth_soc` 的 PPE 路径被 patch `999-2745` 以 `#if !defined(CONFIG_NET_MEDIATEK_HNAT)` 禁用，故一切以闭源驱动为准。
> 核验基准：分支 `tmp/v9-work`，HEAD `de64cd69`（两份只读子代理逐行核对）。
> 驱动目录：`target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/`。

---

## 一、结论速览

1. **现象**：LUCI turboacc 状态面板里 PPE0、PPE1 有绑定数，**PPE2 的绑定数恒为 `0/32768`**，从不被使用。
2. **根因**：PPE 引擎的选择是「**入口 GMAC → 固定 PPE**」的 1:1 硬绑定（GDMA1→PPE0、GDMA2→PPE1、GDMA3→PPE2），软硬件两处一致写死，**没有 hash、没有轮询、没有运行时开关**。PPE2 专门服务第三个 GMAC（DT `gmac2`/`mac@2`，SFP/10G usxgmii 路径），而本设备这条物理口**未引出、设备树里是 `disabled`**，没有任何报文从 GDMA3 进来，所以 PPE2 永远拿不到 flow。
3. **PPE2 本身没问题**：驱动按 `mtketh-ppe-num=<3>` 把 PPE2 完整初始化并使能了（基址、PPE_EN、32768 项 FOE 表都就位），它只是"空转"。这是本设备只用 2 个 GMAC 的必然结果，**不是 bug，也不是 LUCI 限制**。
4. **turboacc 设置页的 "Number of HNAT PPE" 下拉**（`turboacc.js:234-240`，只列 1/2、默认 2）是个**不生效的摆设**：`/etc/init.d/turboacc` 从不读取 `fastpath_mh_eth_hnat_ppenum`，也没有任何改设备树的逻辑。真正的 PPE 数由 DT `mtketh-ppe-num=<3>` 在内核启动时定死。
5. **想让 PPE2 真正干活**：要么物理启用第三个 GMAC（本板做不到），要么改驱动把某条在用路径的流量重定向到 PPE2（实验性，须软硬件两处同步改、且必须实机验证，详见第六节）。

---

## 二、PPE 选择机制（决定一条 flow 绑到哪个 PPE）

### 2.1 软件侧裁决：`skb_hnat_ppe()`

`mtk_hnat/nf_hnat_mtk.h:116-121`：

```c
#define skb_hnat_ppe2(skb)  ((skb_hnat_sport(skb) == NR_GMAC3_PORT) && (CFG_PPE_NUM >= 3))
#define skb_hnat_ppe1(skb)  ((skb_hnat_sport(skb) == NR_GMAC2_PORT) && (CFG_PPE_NUM >= 2))
#define skb_hnat_ppe(skb)   (skb_hnat_ppe2(skb) ? 2 : (skb_hnat_ppe1(skb) ? 1 : 0))
```

- `skb_hnat_ppe(skb)` 是唯一裁决：入口源端口 `sport == NR_GMAC3_PORT(15)` 且 PPE 数≥3 → **2**；`== NR_GMAC2_PORT(2)` 且 PPE 数≥2 → **1**；**其它一切 → 0（兜底）**。无 hash、无取模、无轮询。
- 该宏作为 FOE 表第一维下标用在所有绑定/读取处：`hnat_nf_hook.c:675、697、910、3060、3138、3349`，例如
  `entry = &hnat_priv->foe_table_cpu[skb_hnat_ppe(skb)][skb_hnat_entry(skb)];`
  读计数：`hnat_nf_hook.c:1037 hnat_get_count(hnat_priv, skb_hnat_ppe(skb), ...)`。
- `sport` 来自硬件 RX 描述符：V3 上 eth 驱动把 `rxd5` 写进 `skb->head`（patch `999-2745`），`skb_hnat_sport`（`nf_hnat_mtk.h:99`）读其 `sport` 位域（`nf_hnat_mtk.h:26-49`）。即 **sport = PSE 上报的入口端口号**。
- 注意 `skb_hnat_entry`（FOE 槽位）与 `hnat_get_ppe_hash`（`hnat_debugfs.c:2706`）算的是**同一个 PPE 表内 0..32767 的 hash 槽**，与"选哪个 PPE 引擎"无关，名字易误导。

### 2.2 硬件侧：每个 GDM 强制转发到固定 PPE

`mtk_hnat/hnat.c:179-216 set_gmac_ppe_fwd()`：按 GMAC 把整条 GDM 的流量 FRC（force）到某个 PPE。

| 驱动端口常量 | 值 | GDM 寄存器 | 写入 FRC 位 | → PPE | 行号 |
|---|---|---|---|---|---|
| `NR_GMAC1_PORT` | 1 | `GDMA1_FWD_CFG`(0x500) | `BITS_GDM_ALL_FRC_P_PPE`(NR_PPE0_PORT=3) | **PPE0** | hnat.c:185,194-195 |
| `NR_GMAC2_PORT` | 2 | `GDMA2_FWD_CFG`(0x1500) | `BITS_GDM_ALL_FRC_P_PPE1`(NR_PPE1_PORT=4) | **PPE1** | hnat.c:186,192-193 |
| `NR_GMAC3_PORT` | 15 | `GDMA3_FWD_CFG`(0x540) | `BITS_GDM_ALL_FRC_P_PPE2`(NR_PPE2_PORT=0xC) | **PPE2** | hnat.c:186,190-191 |

- 常量定义 `hnat.h:1152-1158`、FRC 位 `hnat.h:1061-1079`。三个 GDM 在初始化时全部下发：`hnat_nf_hook.c:345/347/349`、`hnat.c:743-745`。
- DT mac→驱动端口：`HNAT_GMAC_FP`（`hnat.h:1262-1266`）：`MTK_GMAC1_ID=0→端口1`、`GMAC2_ID=1→端口2`、`GMAC3_ID=2→端口15`。
- 软硬件两处映射**完全一致**：GDMA(n) ↔ PPE(n-1)。

---

## 三、PPE ↔ GMAC/端口映射（本设备）

| DT 节点 | 驱动 ID | GDM | PPE | 本设备接什么 | 是否在用 |
|---|---|---|---|---|---|
| `gmac0`(mac@0) | MTK_GMAC1_ID=0 | GDMA1 | **PPE0** | 内置交换机 CPU 口（`port@6 ethernet=<&gmac0>`），下挂 LAN1-4 千兆 | ✅ |
| `gmac1`(mac@1) | MTK_GMAC2_ID=1 | GDMA2 | **PPE1** | 内置 2.5G PHY，netdev 名 `wan` | ✅ |
| `gmac2`(mac@2) | MTK_GMAC3_ID=2 | GDMA3 | **PPE2** | SFP/10G usxgmii 路径，**未引出，DT 保持 disabled** | ❌ |

DT 佐证：SoC 基座 `mt7988a.dtsi` 三个 mac 默认 `status="disabled"`（:1548/1560/1568）；本设备链 `…-v2.dts`→`…-v1.dts`→`…-common.dtsi` 只 `okay` 了 gmac0（common.dtsi:105）与 gmac1（common.dtsi:111-116、v1.dts:14-18 命名 wan），**从未 override `&gmac2`**（仅 7250/7299/rev1.0-sp2 等别的型号才启用 gmac2）。

---

## 四、为何 PPE2 恒为 0/32768

- 本设备 NAT 流量只有两条入口：LAN 侧首包从 gmac0(GDMA1) 进 → PPE0；WAN 侧首包从 gmac1(GDMA2) 进 → PPE1。
- GDMA3 虽被 `set_gmac_ppe_fwd(NR_GMAC3_PORT,1)` 配成"转发到 PPE2"，但 gmac2 物理未接、DT disabled，**永远没有包从 GDMA3 进来** → `skb_hnat_sport` 永不等于 15 → `skb_hnat_ppe()` 永不返回 2 → `foe_table_cpu[2]` 永不写入 → **PPE2 绑定数恒 0**。
- `x/32768` 含义（`hnat_debugfs.c:1781-1803`）：分母 `ALL_PPEi = hnat_priv->foe_etry_num = DEF_ETRY_NUM = 32768`（每个 PPE 独立的 FOE 哈希表总项数，`hnat.c:773`、`hnat.h:866/868`）；分子 `BIND_PPEi` = 该 PPE 自己表里 `state==BIND` 的项数。每 PPE 独立计数、互不共享。

### WiFi/WED 走哪个 PPE
WED（WiFi 直连 DMA）的 sport 被软件改写成 WDMA 口：`hnat_nf_hook.c:2575-2592` 把 `FOE_MAGIC_WED0/1/2` 分别设为 `NR_WDMA0/1/2_PORT`=8/9/13（`hnat.h:1165-1167`）。这三个值都不等于 2 或 15 → `skb_hnat_ppe()` 走兜底 → **所有 WiFi offload 流量绑到 PPE0**。（仅 464xlat/NAT64 的 `headroom_ppe`+WED2 特例会到 2，普通上网不走该路径。）

---

## 五、PPE2 已正确初始化（非"没启用"）

- `hnat.c:831-838` 读 DT `mtketh-ppe-num` → `ppe_num=3`；`CFG_PPE_NUM=3`、`MAX_PPE_NUM=3`（V3，hnat.h:875-876）。
- `hnat.c:849-856` `if (CFG_PPE_NUM>2) ppe_base[2]=fe_base+0x2e00`（PPE2 基址写入）。
- `hnat.c:902-906` `for (i=0;i<CFG_PPE_NUM;i++) hnat_start(i)` → i=2 执行：`hnat_start(2)`（:465-519）为 `foe_table_cpu[2]` 分配 32768 项表，`hnat_hw_init(2)` 置 `PPE_EN=1`（:427）、配 hash/age/MIB。
- 即 PPE2 内存、寄存器、使能位、扫描老化全部就位，只是无 ingress 流量。

---

## 六、如何让 PPE2 真正承载流量（实验性，须实机验证）

⚠ 前提：GMAC↔PPE 是硬绑定，软件 `skb_hnat_ppe()` 与硬件 `set_gmac_ppe_fwd()` **必须同步、保持一致**，否则硬件把包送到 PPE-X、软件却去 PPE-Y 的表查/绑 → entry 错乱、加速失效甚至卡死。所有改动必须实机刷机验证（LUCI 看 PPE2 出现绑定、且 NAT/吞吐正常、无 panic）。

**方案 A：把 WAN（gmac1/GDMA2）从 PPE1 改绑到 PPE2（最低风险，推荐用于"让 PPE2 干活"）**
- 改硬件：`hnat.c set_gmac_ppe_fwd()` 中 `NR_GMAC2_PORT` 分支写 `BITS_GDM_ALL_FRC_P_PPE2`（而非 `_PPE1`）。
- 改软件：`nf_hnat_mtk.h skb_hnat_ppe()` 令 `sport==NR_GMAC2_PORT → 2`（而非 1）。
- 效果：WAN 流量改走 PPE2，PPE2 出现绑定；代价是 PPE1 转为空闲。本质是"把那个空着的 PPE 换成 PPE2"，仍是 2 个 PPE 在用，但满足"我就是想看到 PPE2 工作"。一致性模型不变（仍是 1:1），风险最小。

**方案 B：把 WiFi/WED 流量导到 PPE2（真正同时点亮 3 个 PPE，风险更高）**
- 思路：LAN→PPE0、WAN→PPE1、WiFi(WED)→PPE2。
- 改软件：在 `skb_hnat_ppe()` 增加「sport 为 WDMA 口(8/9/13) → 2」的判定。
- 难点/风险：WED 流量的硬件 PPE 归属由 WED/WDMA 自身配置决定，未必走 `set_gmac_ppe_fwd` 的 GDM FRC 路径；若硬件实际仍把 WED 绑 PPE0、只改软件下标，会软硬件不一致。需进一步核 WED 初始化里是否有对应的 PPE 指定寄存器，并同步改。**不建议先做，除非愿意深挖 WED PPE 配置并反复实机调。**

**方案 C：真正按 hash 三路负载分担（改动最大，最易翻车）**
- 把 `skb_hnat_ppe()` 改为按 `skb_hnat_entry(skb) % CFG_PPE_NUM` 之类 hash 分流，并把所有在用 GDM 的 FRC 配置改成硬件 hash 分配位（`hnat.h:1073-1077` 各 FRC 位/MASK）。
- 风险：硬件 GDM 的 FRC 是"整条 GDM 强制到单一 PPE"，要做硬件级 hash 分流需确认 GDM 是否支持非 FRC 的 hash-to-PPE 模式；软硬件 hash 算法必须完全一致，否则查表错位。属重写驱动分流行为，须大量实机验证。

**无代码的物理办法**：在硬件上真正启用并接入第三个 GMAC（gmac2/SFP），让流量从 GDMA3 入口——本板无此物理口，不可行。

---

## 七、改动落地与验证守则（若决定动手）

1. 改前打 `wip/pre-*` 快照 + 仓库外 tar（受保护文件：驱动 .c/.h 属源码改动）。
2. 方案 A 仅改两处、保持软硬件一致；登记一条 ECR。
3. 必须 `make`（必要时单线程）后刷机实测：
   - LUCI turboacc 状态面板 PPE2 出现非零绑定（方案 A 是 WAN 流量上去后）；
   - `cat /sys/kernel/debug/hnat/...` 或 `BIND_PPE2` 非 0；
   - NAT 连通、吞吐正常、无 `mtk_ppe`/HNAT 报错、无 panic。
4. 若异常，用快照回退。
5. 这是"折腾"性质的实验改动，不影响设备正常使用；PPE2 空闲本身无害，开源 a73@3 核做 AP 性能本就充足。
