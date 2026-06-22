# REREAD 02：MTK HNAT 研究报告·hnat_winfo / 表项生命周期 / DTS / debugfs / 排查 / 时序

> 来源：`docs/05-research/MTK_HNAT_Research.md`（527 行）
> 精读范围：第 3.3 节（109-132）/ 第 3.4 节（134-143）/ 第 4.1 节（149-162）/ 第 4.2 节（164-185）/ 第 8 节（368-426）/ 第 9 节（430-483）/ 第 10 节（487-495）
> 用途：v8.1 阶段编译完成后上设备验证 HNAT/WHNAT 数据通路时的调试储备（与 REREAD_01 互补：REREAD_01 偏接口名 / debugfs 命令清单，本篇偏结构与时序）
> 仓库：`tmp/v8.1-work` @ `0ec9a2e7`

---

## 1. `hnat_winfo`（NETSYS V3）字段布局

报告 第 3.3 节 给出两个并列结构，均嵌在 V3 128 字节 FOE 表项尾部，用于把"这一流应送到哪个 WiFi 客户端/BSS/队列"硬件直传给 WED。

### 1.1 `struct hnat_winfo`（基础 winfo，必填）

| bit 范围 | 字段 | 语义 | 设值时机 |
|---|---|---|---|
| `[15:0]` | `wcid` | WiFi wtable 索引（无线客户端 ID） | WHNAT 在 TX 路径 `ra_sw_nat_hook_tx` 把目的 STA 的 wtable 索引写入 skb |
| `[23:16]` | `bssid` | BSSID / BSS 索引（决定出哪个 VAP） | 同上，由 WHNAT 根据 `wdev` 推导 |
| `[31:24]` | `resv` | 保留 | 0 |

### 1.2 `struct hnat_winfo_pao`（V3 新增的扩展 winfo，PAO=Per-packet Augmented Offload）

| bit 范围 | 字段 | 语义 | 设值时机 |
|---|---|---|---|
| `[15:0]` | `usr_info` | 用户自定义透传字段（驱动可借此传 ringidx/优先级辅助） | WHNAT/WED 在 RX 入 PPE 前 |
| `[19:16]` | `tid` | WiFi TID（0–15，QoS 流分类） | WHNAT 根据 IP DSCP / VLAN PCP 映射 |
| `[20]` | `is_fixedrate` | 强制固定速率（不走 rate adaptation） | profile 控制，默认 0 |
| `[21]` | `is_prior` | 高优先级 STA 标记 | 默认 0，由策略写入 |
| `[22]` | `is_sp` | Service Period（U-APSD 节能相关） | 节能流程中写入 |
| `[23]` | `hf` | head frag（A-MPDU/A-MSDU 头帧标记） | WED 描述符生成时写入 |
| `[24]` | `amsdu` | 允许 A-MSDU 聚合 | profile 控制 |
| `[31:25]` | `resv` | 保留 | 0 |

> **写入主体**：报告原文（109-132 行）明确"由 WHNAT/WED 在 TX 时写入 skb，最终由 PPE 用于直接生成 WiFi TX descriptor"。在本仓的具体路径是 `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/woe_main.c` + `wed.c`。
> **依赖前提**：`wcid`/`bssid` 要正确，要求 WHNAT 已经把目标 `if_dev` 通过 `ppe_dev_register_hook()` 注册进了 HNAT（REREAD_01 第 2 节 详述）。

---

## 2. PPE 表项生命周期完整状态机

源：第 3.4 节（134-143 行）+ 第 4.3 节（187-200 行）+ 第 9.3 节（445-450 行）。

### 2.1 状态枚举

```c
enum FoeEntryState { INVALID = 0, UNBIND = 1, BIND = 2, FIN = 3 };
```

### 2.2 状态机（带触发条件）

```
        ┌────────────────────────────────────────────────────────────┐
        │                                                            │
        │   首包命中未绑定表项                                       │
        │   (PPE 抛 HIT_UNBIND 或 HIT_UNBIND_RATE_REACH)             │
        │                                                            │
   ┌────▼─────┐  POSTROUTING hook         ┌────────────┐
   │ INVALID  │ ─── skb_to_hnat_info ───▶ │   UNBIND   │ ◀── 老化超时返回 ──┐
   │  (0)     │                            │    (1)     │                    │
   └──────────┘                            └─────┬──────┘                    │
                                                 │                           │
                  反向流量经过                    │                           │
                  且 pps ≥ PPE_BNDR.BIND_RATE     │                           │
                  (默认 0x1E = 30 pps)            │                           │
                                                 ▼                           │
                                          ┌────────────┐                     │
                                          │    BIND    │ ──── keepalive ─────┤
                                          │    (2)     │      命中刷新       │
                                          └─────┬──────┘                     │
                                                │                            │
                          TCP FIN/RST  ─────────┤                            │
                          接口 down / MAC 变化  ─┤                            │
                          VLAN 变化            ─┤                            │
                                                ▼                            │
                                          ┌────────────┐                     │
                                          │    FIN     │ ─── 快速老化 ───────┘
                                          │    (3)     │
                                          └────────────┘
```

### 2.3 关键参数（来源 第 4.3 节 与 第 9.4 节）

| 参数 | 值/路径 | 含义 |
|---|---|---|
| `PPE_BNDR.BIND_RATE` | 默认 `0x1E`（30 pps） | UNBIND → BIND 的速率阈值；debugfs `echo 1 30 > hnat_setting` 可调 |
| TCP bind lifetime | debugfs `echo 2 30 > hnat_setting` | BIND 状态 TCP 流空闲多少秒后老化 |
| UDP bind lifetime | debugfs `echo 4 30 > hnat_setting` | UDP 流空闲老化 |
| keepalive interval | debugfs `echo 5 5 > hnat_setting` | PPE 硬件扫描表项刷新时间戳的周期（秒） |
| `HASH_MODE` | 固定 `HASH_MODE_1` | FOE 表 hash 模式 |
| `TB_ENTRY_SIZE` | V3 = `ENTRY_128B` | 单条表项大小，与表项结构一致 |
| `SMA` | `SMA_FWD_CPU_BUILD_ENTRY` | 未命中行为：上送 CPU 让其建表（不是直接丢） |

### 2.4 主动失效（来自 第 9.3 节）

- **MAC 变化**：neighbor 更新触发表项清除（路径在 `hnat_nf_hook.c` 的 neighbor event 回调）。
- **VLAN/PPPoE 配置变化**：PPE 表项缓存了 VLAN/PPPoE ID，变化后老旧表项必须清除。
- **MTU 不匹配**：触发 `HIT_BIND_EXCEED_MTU` CPU reason，包上 CPU，但表项不一定立即销毁。
- **Bonding `IS_BOND`**：从 slave 接口 down 时清除关联表项。

---

## 3. DTS 节点字段对照（结合 CODE_REVIEW 第 7.5 节）

### 3.1 v8.1 设备 dts 实际情况

逐文件 grep `hnat`：

| 文件 | 是否有 hnat 节点 |
|---|---|
| `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v2.dts` | **无** |
| `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v1.dts` | **无** |
| `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr-common.dtsi` | **无** |
| `target/linux/mediatek/files-6.6/arch/arm64/boot/dts/mediatek/mt7988a.dtsi` | **原始无**，由补丁注入 |
| `target/linux/mediatek/patches-6.6/9991-dsa-hnat.patch` | 注入 `hnat: hnat@15000000 { ... }` 节点（实际 reg = `0x15100000`，节点 label `hnat`） |

设备 dts 链路与 WED 一样（CODE_REVIEW 第 7.5.1 节）：**设备层 dts 不需要、也不应改 hnat 节点**，全部交给上游 SoC dtsi + `9991-dsa-hnat.patch`。

### 3.2 `hnat_probe()` 期望字段 vs 当前补丁实供字段

报告 第 4.1 节 列出 `hnat_probe()` 通过 `of_property_read_*` 读取的属性：

| 期望字段 | 当前 patch 9991 是否提供 | 当前值 |
|---|---|---|
| `mtketh-wan` | ✅ | `"eth1"` |
| `mtketh-lan` | ✅ | `"lan"` |
| `mtketh-lan2` | ✅ | `"eth2"` |
| `mtketh-ppd` | **❌ 未列出** | 报告 第 4.1 节 文字提到 `mtketh-ppd`，但 9991-dsa-hnat.patch 补丁内未写。源码读取时若 missing 则 fall back 为 NULL，PPD 接口走默认（这是 第 9.1 节 "g_ppdev NULL panic" 的潜在源头之一；驱动侧已加 NULL 检查） |
| `mtketh-max-gmac` | ✅ | `<3>` |
| `mtketh-ppe-num` | ✅ | `<3>` |
| `ext-devices` | **❌ 未列出**（仅有 `ext-devices-prefix`） | —— |
| `ext-devices-prefix` | ✅ | `"usb","wwan","rmnet","eth3","eth4","phy"` |
| `compatible` | ✅ | `"mediatek,mtk-hnat_v5"`（注意：源码内部仍按 V3 处理，"_v5" 是 MTK 软件版本号，不是硬件版本；HNAT_V3 → ENTRY_128B 由 `hnat_priv->data->version` 决定） |
| `reg` | ✅ | `0x15100000 / 0x80000` |
| `resets` / `reset-names` | ✅ | `<&ethsys 0>` / `"mtketh"` |

### 3.3 与 CODE_REVIEW 第 7.5 节 的关系（互补点）

- 第 7.5 节 已完整覆盖 **WED 节点**（`wed0/1/2 @ 0x15010000 / 0x15012000 / 0x15014000`）、`mediatek,wed` phandle、`wo_emi*` / `wo_data` reserved memory、内核 WED vs hwifi mtk_wed 两条独立路径。
- 本报告补 **HNAT 节点本身**（`hnat @ 0x15100000`，即 eth 节点同地址段，但 reg 不同），以及 HNAT 读取的 6 个属性（mtketh-{wan,lan,lan2,ppd,max-gmac,ppe-num}）。
- HNAT 与 WED 是不同节点：WED 在 `0x1501x000`（SoC dtsi 原生），HNAT 在 `0x15100000`（由 9991 补丁注入），都不在设备 dts 里直接出现。

---

## 4. debugfs 节点功能逐条说明（第 8 节）

挂载点：`/sys/kernel/debug/hnat/`（前提 debugfs 已挂载、`kmod-mediatek_hnat` 已加载——AUTOLOAD=20，早于 wifi 链 60–66）。

| 节点 | 功能说明 | 典型读 | 典型写（示例） |
|---|---|---|---|
| `all_entry` | 所有 PPE 表项的概览（含每条 idx、state、五元组、计数） | `cat all_entry` | 只读 |
| `hnat_entry` | 指定状态/索引表项的查看与删除 | `cat hnat_entry` | `echo 2 <idx>`（查）/ `echo 3 <idx>`（删单条）/ `echo 3 -1`（删全部） |
| `hnat_stats` | 各 PPE 的 BIND / UNBIND / INVALID 计数 | `cat hnat_stats` | 只读 |
| `cpu_reason` | CPU reason 计数与跟踪开关 | `cat cpu_reason` | `echo 0 7`（最大跟踪等级）/ `echo 1 22`（只跟踪 HIT_BIND_FORCE_TO_CPU） |
| `hnat_setting` | 读写 PPE 寄存器/参数（多 op，第一字段是子命令号） | `cat hnat_setting` | `echo 1 30`（BIND_RATE）/ `echo 2 30`（TCP lifetime）/ `echo 4 30`（UDP lifetime）/ `echo 5 5`（keepalive）/ `echo 12 1`（macvlan_support） |
| `hook_toggle` | HNAT netfilter hook 总开关 | `cat hook_toggle` 应为 1 | `echo 1` / `echo 0` |
| `mape_toggle` | MAP-E 支持开关 | `cat mape_toggle` | `echo 1` / `echo 0` |
| `qos_toggle` | HQoS（PPE 内置队列调度）开关 | `cat qos_toggle` | `echo 1` / `echo 0` |
| `whnat_interface` | 注册到 HNAT 的 WiFi 接口列表 / 手动注册 | `cat whnat_interface` | `echo "ra0 1"`（注册 ra0） |
| `external_interface` | 外部设备接口（USB/WWAN/RMNET 等）注册状态 | `cat external_interface` | 由 `ppe_dev_register_hook` 自动写 |
| `hnat_ppd_if` | PPD 接口（br-lan 等用作 ppd 的接口）状态 | `cat hnat_ppd_if` | —— |

> 与 REREAD_01 第 3 节 的"排查命令清单"互补：那里给出"先 A 再 B"的排查序，本表给出每个节点的功能定义+典型语法。

---

## 5. 症状→排查矩阵（第 9 节 整理）

| 症状 | 关键 debugfs 检查 | 主因 / 根因方向 | 修复/动作 |
|---|---|---|---|
| 启动早期 panic：`g_ppdev or ppd_dev is NULL` | `dmesg \| grep -i ppdev` | br-lan 未建立或 ppd 接口未 up 时被 hook 路径解引用 | 第 9.1 节：源码已加 NULL 检查；确认 br-lan 启动先于 wifi up，或确认 `mtketh-ppd` 是否需要在 dts 补 |
| WiFi 不走 HNAT（`whnat_interface` 列表空） | `cat whnat_interface` / `dmesg \| grep -i whnat` | WHNAT probe 失败 / WARP 未起 / `WHNAT=0` / wifi 接口尚未 up | 第 9.2 节：按 REREAD_01 第 3.1 节→第 3.2 节 流程逐步排查 |
| `ra_sw_nat_hook_tx` 返回 0 | `dmesg`（需打开 debug） | `hnat_winfo` 没正确填（wcid/bssid 拿不到），或 wifi_hook_if[] 没该接口 | 第 9.2 节 后段：检查 WED/WDMA ring 是否真有包；查 `whnat_interface` 是否含该 if |
| 绑定后单向通 / 流量中断 | `cat hnat_entry`（看反向是否也 BIND）+ `cat cpu_reason` | MAC 变更 / VLAN 变 / MTU 不匹配 / HQoS magic tag 冲突 | 第 9.3 节：手动 `echo 3 <idx>` 删该流表项让其重新学习；MTU 问题查 `HIT_BIND_EXCEED_MTU` |
| 表项老化过快 / 大量 UNBIND | `cat hnat_stats` UNBIND 计数高 | bind lifetime 太短 / keepalive 太长 | 第 9.4 节：`echo 2 30 > hnat_setting`（TCP）/ `echo 4 30`（UDP）/ `echo 5 5`（keepalive） |
| USB/PCIe 网卡走不上加速 | `cat external_interface` | 设备名不在 `ext-devices` / `ext-devices-prefix` | 第 9.5 节：补 dts 字段；并确认 `99999-hnat-extdevice-fix-fdberr.patch` 已应用，skb mark 为 `0x78681415` |
| Counter 不动（bytes/packets 不涨）但 state=BIND | 两次采样 `cat hnat_entry \| grep -E 'bytes\|packets'` | PPE 老化把状态留 BIND 但命中失败 / hash 冲突 | 第 9.6 节：删该流表项（`echo 3 <idx>`）让其重学；或 `echo 3 -1` 清全表 |
| SKB mark 异常（extdev 转发） | `dmesg \| grep -i hnat` | `99999-hnat-extdevice-fix-fdberr.patch` 未应用 | 第 9.5 节：确认 mark `0x78681415` 在补丁中 |
| `cpu_reason` 大量 `FOE Un-hit` / `Hit unbind` | `echo 0 7 > cpu_reason; cat cpu_reason` | 流根本没进入 BIND；可能 turboacc/conntrack/防火墙规则把这些 hook 屏蔽 | 第 9.6 节 + REREAD_01 第 3.5 节 |
| MAP-E / DS-Lite 流不绑 | `cat mape_toggle` 是否为 1 | toggle 未开 / `999-2742-mtkhnat-tnl-interface-offload-check.patch` 未应用 | `echo 1 > mape_toggle`；确认 tunnel offload check patch 已应用 |
| macvlan 接口不走加速 | `cat hnat_setting` 看 macvlan_support | macvlan_support 默认关 | `echo 12 1 > hnat_setting`；要求 `999-3020-flow-offload-add-mtkhnat-macvlan-support.patch` 已应用 |

---

## 6. 启动时序与 ko 加载链对照（第 10 节 + CODE_REVIEW 第 0.3 节）

### 6.1 报告 第 10 节 给出的时序文字

```
1. mediatek_hnat probe → 初始化 PPE / 注册 netfilter hook / 出现 debugfs
2. mtk_warp 加载 → WOCPU 固件 → 初始化 WED
3. mt_wifi7 加载 → WHNAT 插件把 ra0/rai0/rax0 注册到 HNAT
4. netifd / mtwifi-cfg 根据 UCI 生成 .dat，up 接口
```

风险（第 10 节 末段）：HNAT 尚未 ready 时 WHNAT 调 hook 会取到 NULL；WARP 加载失败时同理。

### 6.2 与 CODE_REVIEW 第 0.3 节 ko 链对照

CODE_REVIEW 第 0.3 节 给出本仓 AUTOLOAD 序号（按 `AUTOLOAD,N`）：

```
kmod-mediatek_hnat (20)
        │
        │（PPE/debugfs/hook 全部就绪）
        ▼
mtk_warp (60)  →  mt_wifi_cmn (60)  →  mt_wifi (61)  →  mtk_hwifi (62)
        →  mtk_pci (63)  →  connac_if (63)  →  mtk_wed (64)
        →  en_npu (65)  →  mt7992 (66)
        │
        │（mt_wifi7 触发 WLAN_HOOK_SYS_UP）
        ▼
cmm_cfg.c::set_hnat_register()
        │ 条件 1：WHNAT=1（dat profile）
        │ 条件 2：ppe_dev_register_hook ≠ NULL（要求 HNAT 已加载）
        ▼
ppe_dev_register_hook(wdev->if_dev) → wifi_hook_if[] / ext_if[] 写入
        │
        ▼
netifd / mtwifi-cfg 按 UCI 生成 .dat 并 up 接口
```

### 6.3 关键时序约束（综合两份文档）

| 约束 | 来源 | 说明 |
|---|---|---|
| HNAT 必须先于 wifi 链加载 | 第 10 节 + CODE_REVIEW 第 0.3 节 | AUTOLOAD `mediatek_hnat=20`，wifi 链最早是 `mtk_warp=60`，本仓默认满足 |
| WARP 必须先于 mt_wifi7 加载 | 第 10 节 | AUTOLOAD `mtk_warp=60`，`mt_wifi=61` |
| `ppe_dev_register_hook` 函数指针由 HNAT 安装 | REREAD_01 第 2 节 | 加载前为 NULL，所有 wifi 侧调用静默丢弃 |
| `set_hnat_register()` 由 `WLAN_HOOK_SYS_UP` 触发 | REREAD_01 第 2 节 + 第 10 节 | `WHNAT=0` 时 WARP 代理在入口 return，不触达 HNAT |
| 反向：WiFi up 之前 `whnat_interface` 必然为空 | 第 10 节 + REREAD_01 第 3 节 | 是预期行为，不是故障 |

---

## 7. 与 v8.1 当前 dts 的矛盾检查（勘误）

逐条比对报告事实与本仓 dts：

| 报告事实 | 本仓 dts 实况 | 是否矛盾 |
|---|---|---|
| 第 4.2 节：hnat 节点由 9991-dsa-hnat.patch 注入 mt7988a.dtsi | `target/linux/mediatek/patches-6.6/9991-dsa-hnat.patch` 确实存在且 hunk 在 `@@ -1610,6 +1610,19 @@` 注入完整节点 | ✅ 一致 |
| 节点字段 `mtketh-wan="eth1"` / `mtketh-lan="lan"` / `mtketh-lan2="eth2"` | 补丁文本与报告示例 100% 相同 | ✅ 一致 |
| `mtketh-max-gmac=<3>` / `mtketh-ppe-num=<3>` | 补丁文本相同 | ✅ 一致 |
| `compatible="mediatek,mtk-hnat_v5"` | 补丁文本相同 | ✅ 一致（注意 `_v5` 是软件版本号字面，硬件仍按 V3 处理） |
| `ext-devices-prefix="usb","wwan","rmnet","eth3","eth4","phy"` | 补丁文本相同 | ✅ 一致；**不含 ra/rai/rax**，与 REREAD_01 第 1.4 节 结论吻合 |
| 报告 第 4.1 节 提到 `mtketh-ppd` 字段 | 9991 补丁**未提供**该字段 | ⚠️ 报告未声明 ppd 字段是否必填；从 `hnat_probe()` 用 `of_property_read_string` 返回值未检查必填来看，缺失会让 ppd 走默认 NULL，与 第 9.1 节 panic 风险点一致——属于"已知潜在坑"，不是本仓 v8.1 的回归 |
| 设备 dts（v2.dts / v1.dts / common.dtsi）应**不修改 hnat 节点** | 三文件 grep `hnat` 均为空 | ✅ 一致（设备层只 disable wbsys，对 hnat 不动） |
| 第 8.2 节：debugfs 节点完整可用 | 仅运行期能验证，编译期无矛盾 | — |
| 第 10 节 时序：HNAT(20) 先于 wifi 链(60-66) | `package/kernel/linux/modules/netdevices.mk:2094` `AUTOLOAD:=$(call AutoLoad,20,mtkhnat)` | ✅ 一致 |

**结论：本仓 v8.1 当前 dts 与 HNAT 研究报告完全一致，无矛盾、无勘误项**。唯一需要后续运行期关注的点是 `mtketh-ppd` 字段缺失是否会触发 第 9.1 节 路径，但驱动侧已加 NULL 检查（报告 第 9.1 节 明确"修复状态：已增加"），且本仓内核 `hnat_nf_hook.c` 含该补丁——属于已知防御性已就绪。

---

## 8. 与 CODE_REVIEW 第 7.5 节 / REREAD_01 的差异点

### 8.1 与 CODE_REVIEW 第 7.5 节（WED DTS 与两套 mtk_wed.ko）

| 维度 | CODE_REVIEW 第 7.5 节 | 本 REREAD 02 |
|---|---|---|
| 关注节点 | WED（`0x15010000` / `0x15012000` / `0x15014000`） | HNAT（`0x15100000`） |
| 关注模块 | 内核 `mtk_eth.ko` 内嵌 WED vs hwifi `mtk_wed.ko` | 内核 `mtkhnat.ko` + WHNAT 插件 |
| DTS phandle | `mediatek,wed = <&wed0>,<&wed1>,<&wed2>` 在 eth 节点 | 无 phandle，hnat 节点独立，靠 `compatible="mediatek,mtk-hnat_v5"` 自动 probe |
| 数据面交叠点 | WED 是 PPE↔WiFi 的 DMA 通道 | PPE 是 HNAT 的硬件实体；WED 在 PPE 表项命中后接管包 |
| 互补关系 | 第 7.5 节 已经说清 WED 部分，无需重读 | 本篇补 HNAT 节点 / FOE 表项 / debugfs / 排查矩阵 |

### 8.2 与 REREAD_01（接口名/调试命令清单）

| 维度 | REREAD_01 | 本 REREAD 02 |
|---|---|---|
| 主题 | 接口名生成链 + wifi_hook_if[] 注册时序 + 调试一键命令清单 + 症状→排查表 | hnat_winfo 字段 + 表项生命周期 + dts 字段对照 + debugfs 节点功能 + 启动时序 + dts 矛盾检查 |
| 详细度 | "做什么命令"（操作侧） | "为什么会这样"（结构侧） |
| 重叠点 | 第 3.4 节 PPE 表项实证、第 4 节 症状对应表 | 第 4 节 debugfs 节点功能、第 5 节 症状→排查矩阵、第 6 节 启动时序 |
| 互补点 | REREAD_01 详 WHNAT 注册短路条件、l1profile 接口名规则；REREAD_02 详 winfo bit layout、FOE 状态机、aging 参数、`mtketh-*` 字段对照 |
| 文档定位 | REREAD_01 是\"调试手册\"，REREAD_02 是\"内部机制手册\" | —— |

---

## 9. 与原报告的指针索引（方便翻阅）

- 第 3.3 节 hnat_winfo NETSYS V3 → 行 109-132
- 第 3.4 节 表项生命周期 → 行 134-143
- 第 4.1 节 hnat_probe() DTS 属性 → 行 149-162
- 第 4.2 节 DTS 补丁 → 行 164-185
- 第 4.3 节 hnat_start() 寄存器 → 行 187-200
- 第 8 节 Debugfs 节点与命令 → 行 368-426
- 第 9 节 常见问题排查 → 行 430-483
- 第 10 节 HNAT 与 WiFi 启动时序 → 行 487-495

---

## 10. 摘要（≤10 行）

1. hnat_winfo（V3）= `wcid:16 / bssid:8 / resv:8`，加扩展 `hnat_winfo_pao`（usr_info/tid/is_fixedrate/is_prior/is_sp/hf/amsdu），WHNAT 在 TX 写入 skb 供 WED/PPE 直生成 WiFi descriptor。
2. PPE 表项 4 态：INVALID→UNBIND（首包学习）→BIND（达 30 pps 阈值）→FIN（TCP 关 / 接口 down），keepalive 命中刷新时间戳。
3. dts 字段：9991-dsa-hnat.patch 已为 mt7988a.dtsi 注入完整 hnat 节点（`0x15100000`，6 个 mtketh-* + ext-devices-prefix），**v8.1 设备 dts 不需要、也未碰 hnat**，无矛盾。
4. 报告提到的 `mtketh-ppd` 字段在 9991 补丁中**未提供**，但驱动已加 NULL 检查（第 9.1 节），属已知防御已就绪。
5. debugfs 共 11 个节点，按"开关 / 表项 / 统计 / 寄存器 / 接口注册"五类；写入语法是"子命令号 + 参数"。
6. 症状→排查矩阵 11 条，覆盖 panic / 不绑定 / 单向通 / Counter 不动 / SKB mark / macvlan / MAP-E / 老化等。
7. 启动顺序：HNAT(AUTOLOAD=20) 早于 wifi 链 60–66；WHNAT 注册依赖 `WHNAT=1` + `ppe_dev_register_hook≠NULL` 两个短路条件。
8. 与 CODE_REVIEW 第 7.5 节 互补：那篇说 WED（0x1501x000），本篇说 HNAT（0x15100000），两节点同属 `0x15000000` 段但相互独立。
9. 与 REREAD_01 互补：那篇是"调试手册"（操作清单 + 接口名链），本篇是"机制手册"（bit 布局 + 状态机 + 时序）。
10. v8.1 当前 dts 与 HNAT 报告**完全一致**，无勘误项；仅运行期需关注 `mtketh-ppd` 缺失路径（驱动 NULL 检查已就绪，风险可控）。

---
（本文件仅作 v8.1 调试储备，不入 main，不改 docs/）
