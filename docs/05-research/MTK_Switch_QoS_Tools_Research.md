# MTK 交换 / QoS / 加速工具研究记录（MT7988 / TL-7DR7230 v2）

> **研究目标**：梳理 `package/mtk/applications` 下与交换、QoS、加速相关的用户态工具与 LuCI 插件的定位、安装路径、核心源码、常用命令，以及它们与 HNAT、DSA、2.5G PHY 的耦合关系。这些工具是现场调试吞吐、VLAN、PHY、offload 问题的直接入口。
>
> **阅读前提**：本仓库 Linux 6.6，MT7988 平台使用 `mt7988-switch` DSA、内置 2.5G PHY、闭源 `mt_wifi7` + `WARP` + `WHNAT`，HNAT 驱动为 `kmod-mediatek_hnat`。DSA 与 HNAT 细节可参考 `docs/archive/MT7988_Ethernet_DSA_Research.md` 与 `docs/archive/MTK_HNAT_Research.md`。

---

## 5 行摘要

- `mii_mgr` / `switch` / `regs` 是 MTK 提供的底层 PHY/交换/SoC 寄存器调试工具，直接操作硬件或内核私有 ioctl。
- `mtkhqos_util` 通过 `/sys/kernel/debug/hnat/qdma_sch*`、`qdma_txq*` 配置 HNAT 的 QDMA 调度器与 HQoS。
- `luci-app-turboacc-mtk` 在 LuCI 层提供 HNAT / Shortcut-FE / Fast classifier / fullcone / TCP CCA 的开关与状态展示。
- `mtk-smp` 在启动后期绑定以太网/Wi-Fi IRQ 亲和性与 RPS，影响 HNAT/WHNAT 吞吐稳定性。
- 这些工具与 DSA 驱动、HNAT debugfs、`mtkhnat` 内核模块共享同一组控制面，误用会导致 VLAN/bridge 配置被覆盖或 HNAT 表项无法建立。

---

## 1. 工具总览

| 工具 | 定位 | 安装路径 | 核心源码 / 脚本 |
|------|------|----------|-----------------|
| `mii_mgr` | PHY MDIO/MDIO-Clause45 寄存器读写 | `/usr/sbin/mii_mgr`（同时以 `mii_mgr_cl45` 同名安装） | `package/mtk/applications/mii_mgr/src/mii_mgr.c`、`mii_mgr.h` |
| `switch` | MT7530/7531/MT7988 GSW 寄存器、VLAN、MAC、ACL、QoS、PHY、MIB 操作 | `/usr/sbin/switch`、`/usr/sbin/switch_ctl.sh`、`/etc/init.d/switch_ctl` | `package/mtk/applications/switch/src/switch_753x.c`、`switch_fun.c`、`switch_ioctl.c`、`switch_netlink.c` |
| `regs` | 通过 `/dev/mem` 直接读写 SoC 物理地址 | `/usr/bin/regs` | `package/mtk/applications/regs/src/regs.c` |
| `mtkhqos_util` | HNAT/HQoS 调度器配置 | `/sbin/mtkhqos`、`/etc/init.d/mtkhqos`、`/etc/config/mtkhqos` | `package/mtk/applications/mtkhqos_util/files/mtkhqos`、`mtkhqos.init`、`mtkhqos.config` |
| `luci-app-turboacc-mtk` | LuCI 加速插件：HWNAT / SFE / fullcone / TCP CCA | `/usr/share/luci/menu.d/luci-app-turboacc.json`、`/usr/libexec/rpcd/luci.turboacc`、`/etc/init.d/turboacc`、`/etc/config/turboacc` | `package/mtk/applications/luci-app-turboacc-mtk/htdocs/luci-static/resources/view/turboacc.js`、`root/etc/init.d/turboacc`、`root/usr/libexec/rpcd/luci.turboacc` |
| `mtk-smp` | 多核 IRQ 亲和性与 RPS 配置 | `/sbin/smp.sh`、`/etc/init.d/mtk_smp` | `package/mtk/applications/mtk-smp/files/smp.sh`、`mtk_smp.init` |

---

## 2. `mii_mgr` — PHY 寄存器读写

### 2.1 定位

`mii_mgr` 是一个用户态 MDIO 工具，通过 `eth0`/`wan` 等 netdevice 的私有 ioctl（`MTKETH_MII_READ`/`MTKETH_MII_WRITE` `0x89F3`/`0x89F4`）访问 PHY Clause 22 寄存器；加上 `-d` 参数后即为 Clause 45（`MTKETH_MII_READ_CL45`/`MTKETH_MII_WRITE_CL45` `0x89FC`/`0x89FD`）。Makefile 将其同时安装为 `mii_mgr` 与 `mii_mgr_cl45` 两个文件名，实际为同一个二进制。

### 2.2 核心源码

- `package/mtk/applications/mii_mgr/Makefile`
- `package/mtk/applications/mii_mgr/src/mii_mgr.c`：主函数、参数解析、`__phy_op()` 调用 `ioctl()`。
- `package/mtk/applications/mii_mgr/src/mii_mgr.h`：定义 MTK 私有 ioctl 命令与 `mtk_mii_ioctl_data`。

### 2.3 常用命令示例

```bash
# Clause 22 读 PHY 3 的寄存器 4（默认接口 eth0）
mii_mgr -g -p 3 -r 4

# 指定接口读取（例如 wan）
mii_mgr -g -i wan -p 3 -r 4

# Clause 22 写 PHY 4 的寄存器 1 为 0xff11
mii_mgr -s -p 4 -r 1 -v 0xff11

# Clause 45 读端口 3、device 0x5、寄存器 0x4
mii_mgr_cl45 -g -p 3 -d 0x5 -r 0x4

# Clause 45 写
mii_mgr_cl45 -s -p 4 -d 0x6 -r 0x1 -v 0xff11

# 静默模式
mii_mgr -z -g -p 0 -r 0
```

### 2.4 与 DSA / 2.5G PHY 的关系

- 对 **MT7988 内置 GSW（lan1~lan4）**，PHY 为内置千兆 PHY，通常通过 DSA 子系统管理，`mii_mgr` 在 `eth0` 上可访问外部 MDIO 总线上的 PHY。
- 对 **内置 2.5G PHY（WAN）**，DTS 使用 `phy-mode = "internal"`，通过内部 pbus 与 `mtk-2p5ge` 驱动交互，不占用外部 MDIO（参考 `MT7988_Ethernet_DSA_Research.md` 第 3.1 节）。因此 `mii_mgr -i wan` 在该 PHY 上可能无法返回寄存器，需要直接用 `regs` 读写 SoC 侧 PHY 控制寄存器，或查看 `mtk-2p5ge` 暴露的 debugfs。

---

## 3. `switch` — GSW 寄存器 / VLAN / QoS 调试

### 3.1 定位

`switch` 是 MTK 为 MT7530/MT7531/MT7988 内置 GSW 编写的调试工具，支持：

- 读/写交换机寄存器；
- Clause 22/45 PHY 寄存器读写与 dump；
- VLAN、MAC、ACL、DIP/SIP 表、IGMP snoop、STP、PFC、EEE、MIB counter；
- QoS 调度器、端口镜像、流控。

它优先通过 **generic netlink** 与内核 `mt753x` / `mt753x_dsa` 驱动通信，回退到 `ioctl`（`ETH_DEVNAME = eth0`）。启动脚本 `switch_ctl` 用于在 `lan` 接口变化时重启所有 GSW 端口。

### 3.2 核心源码

- `package/mtk/applications/switch/Makefile`：依赖 `libnl-tiny`，安装 `switch`、`switch_ctl.sh`、`switch_ctl.init`。
- `package/mtk/applications/switch/src/Makefile`：编译 `switch_fun.c switch_753x.c switch_ioctl.c switch_netlink.c`。
- `package/mtk/applications/switch/src/switch_753x.c`：`main()`、命令分发、`get_chip_name()` 检测 `mt7988`。
- `package/mtk/applications/switch/src/switch_fun.c`：所有子命令实现（VLAN、QoS、MAC、PHY 等）。
- `package/mtk/applications/switch/src/switch_ioctl.c` / `switch_ioctl.h`：ioctl 后端与寄存器/PHY 命令定义。
- `package/mtk/applications/switch/src/switch_netlink.c` / `switch_netlink.h`：netlink 后端，`MT753X_GENL_NAME = "mt753x"`、`MT753X_DSA_GENL_NAME = "mt753x_dsa"`。
- `package/mtk/applications/switch/files/switch_ctl.sh`：`sw_poweroff_ports`、`sw_poweron_ports`、`sw_restart_port`。
- `package/mtk/applications/switch/files/switch_ctl.init`：procd 服务，启动时关闭再开启端口 0~4。

### 3.3 常用命令示例

```bash
# 查看当前探测到的芯片与访问方式（netlink / ioctl）
switch devs
switch sysctl

# 读/写/倾倒交换机寄存器（默认 eth0）
switch reg r 0x7ffc          # 读芯片 ID
switch reg w 0x2004 0x80ff   # 写端口 0 PCR
switch reg d 0x2000          # dump 0x2000 开始的 64 字节

# 指定 devid（多片 switch 场景）
switch dev 0 reg r 0x781c

# PHY 操作（Clause 22）
switch phy                   # dump 所有 PHY
switch phy 3                 # dump PHY 3
switch phy cl22 r 3 0        # 读 PHY 3 寄存器 0
switch phy cl22 w 3 0 0x2100 # 写 PHY 3 寄存器 0

# PHY 操作（Clause 45）
switch phy cl45 r 3 0x1e 0x400

# VLAN
switch vlan dump             # 倾倒 VLAN 表与端口 egress tag
switch vlan set 0 100 10000100   # fid=0, vid=100, 成员端口 map（7 位，CPU 口包含在内）
switch vlan pvid dump
switch vlan pvid 3 100       # 端口 3 的 PVID = 100
switch vlan acc-frm 3 0      # 端口 3 允许所有帧

# QoS
switch qos sch 0 0 max sp    # 端口 0 队列 0 使用 strict priority
switch qos base 0 1          # 端口 0 使用 tag-based QoS
switch qos port-prio 0 7     # 端口 0 默认用户优先级 7
switch qos dscp-prio 46 5    # DSCP 46 -> priority 5

# MIB / MAC / 镜像
switch esw_cnt get
switch dump                  # dump MAC 表
switch clear                 # 清除 MAC 表
switch mirror monitor 4      # 端口 4 作为镜像监控口

# 端口电源/重启（switch_ctl.sh 提供的辅助函数）
source /usr/sbin/switch_ctl.sh
sw_poweroff_ports "0 1 2 3 4"
sw_poweron_ports "0 1 2 3 4"
```

### 3.4 与 HNAT / DSA 的交互

- **DSA 冲突风险**：`switch vlan` 直接写 GSW VLAN 表，会绕过内核 DSA 的 bridge/VLAN 配置。对 MT7988 的 `lan1~lan4` 使用 DSA 时，通常应通过 `bridge vlan` / UCI 配置，而不是 `switch vlan`，否则可能出现同一 VID 重复 tagged/untagged 或 HNAT 表项 `dp` 错误。
- **HNAT 端口命名**：HNAT 驱动通过 `mtketh-lan`/`mtketh-wan` 等 DTS 属性识别 netdev 名（参考 `MTK_HNAT_Research.md` 第 4.1 节）。`switch` 修改底层端口状态后，若导致 DSA 子接口 down/up，会触发 HNAT 清除相关 FOE 表项。

---

## 4. `regs` — SoC 寄存器直接读写

### 4.1 定位

`regs` 是 `devmem2`/`pcimem` 风格的工具，通过 `/dev/mem` 以页对齐 mmap 直接访问 SoC 物理地址。可用于读写 HNAT PPE、GMAC、QDMA、WDMA、WED、内置 2.5G PHY 等寄存器。依赖 `CONFIG_DEVMEM`。

### 4.2 核心源码

- `package/mtk/applications/regs/Makefile`：安装到 `/usr/bin/regs`，依赖 `+@KERNEL_DEVMEM`。
- `package/mtk/applications/regs/src/regs.c`：实现 `dump_page()`、`reg_mod_bits()`、`main()`。

### 4.3 常用命令示例

```bash
# 读取并 dump 0x1b100000 所在页的 64 字节
regs d 0x1b100000

# 写 32 位寄存器
regs w 0x1b100000 0x1234

# 修改指定位段：0x1b100000[29:31] = 0
regs m 0x1b100000 0x0 29 3
```

### 4.4 注意事项

- `/dev/mem` 访问没有任何保护，写错地址可能立即崩溃或损坏 PHY/GMAC 状态。
- 对 MT7988 内置 2.5G PHY 的 PMB 区域（`0x0f100000`）或 MD32 控制寄存器（`0x0f0f0018`）操作时，应先停止 MCU 再写固件，详见 `MT7988_Ethernet_DSA_Research.md` 第 5.2 节。

---

## 5. `mtkhqos_util` — HNAT / HQoS 调度

### 5.1 定位

`mtkhqos_util` 不是编译型 C 程序，而是一套 OpenWrt init + UCI 配置 + shell 脚本。它通过 `/sys/kernel/debug/hnat/qdma_sch*`、`qdma_txq*`、`hook_toggle`、`qos_toggle` 控制 HNAT 的 QDMA 硬件调度器，实现基于队列的最小/最大带宽、WRR/SP 调度。

### 5.2 核心文件

- `package/mtk/applications/mtkhqos_util/Makefile`
- `package/mtk/applications/mtkhqos_util/files/mtkhqos`：主脚本，读取 `/etc/config/mtkhqos` 并写 debugfs。
- `package/mtk/applications/mtkhqos_util/files/mtkhqos.init`：procd 服务，`START=19`。
- `package/mtk/applications/mtkhqos_util/files/mtkhqos.config`：默认配置，16 个 TXQ，sch0/sch1。

### 5.3 配置语义

```text
config global
    option hnat       1      # 1=启用 HNAT，0=全部关闭
    option hqos       0      # 1=启用 HQoS，0=仅启用 HNAT
    option txq_num    16     # 队列总数
    option sch0_enable 0
    option sch0_mode   0     # 0=wrr, 1=sp
    option sch0_bw     1000000  # Kbps
    option sch1_enable 0
    option sch1_mode   0
    option sch1_bw     1000000

config queue
    option id       0
    option minrate  30       # 占 sch 带宽百分比
    option maxrate  100
    option weight   4
    option resv     4        # 为 HW/SW 路径保留的 buffer
```

### 5.4 常用命令示例

```bash
# 启动 / 重载 HQoS 配置
/etc/init.d/mtkhqos start
/etc/init.d/mtkhqos reload

# 手动关闭 HNAT hook（会停止硬件 offload）
echo 0 > /sys/kernel/debug/hnat/hook_toggle

# 手动打开 HNAT（不启用 HQoS）
echo 1 > /sys/kernel/debug/hnat/hook_toggle
echo 0 > /sys/kernel/debug/hnat/qos_toggle

# 直接配置 scheduler 0：启用、WRR、带宽 1 Gbps
echo 1 wrr 1000000 > /sys/kernel/debug/hnat/qdma_sch0

# 直接配置 txq0：绑定到 sch0，启用 min/max，带宽按 sch 百分比计算，weight=4，resv=4
echo 0 1 300000 1 1000000 4 4 > /sys/kernel/debug/hnat/qdma_txq0
```

### 5.5 与 HNAT 的交互

- `mtkhqos` 在启动时会 `modprobe mtkhnat`，并设置 `hook_toggle`；若 `turboacc` 随后也修改 `hook_toggle`，后者会覆盖前者。
- 当 `hqos=1` 时，脚本会重新启用 bridge netfilter（`bridge-nf-call-iptables` 等），以便 skb mark 进入 HNAT；这对依赖 bridge firewall 的场景有副作用。
- `qdma_txq*` 的队列号分配为：低半区归属 `sch0`，高半区归属 `sch1`（MT7981 除外，仅 `sch0`）。

---

## 6. `luci-app-turboacc-mtk` — 加速 LuCI 插件

### 6.1 定位

`luci-app-turboacc-mtk` 是 ImmortalWrt 为 MTK 平台定制的加速管理插件，提供一个页面统一选择 fastpath 引擎、开关 fullcone NAT、选择 TCP CCA，并在状态栏展示当前 fastpath / PPE bind 条目数。

### 6.2 核心文件

- `package/mtk/applications/luci-app-turboacc-mtk/Makefile`：`LUCI_TITLE:=LuCI support for MTK HNAT`，依赖大量 kmod 与 `luci-app-ttyd`，并互斥 `@!PACKAGE_luci-app-turboacc`。
- `package/mtk/applications/luci-app-turboacc-mtk/root/etc/init.d/turboacc`：启动脚本，根据 UCI 选择并加载 fastpath。
- `package/mtk/applications/luci-app-turboacc-mtk/root/etc/uci-defaults/turboacc`：首次启动时根据内核模块自动选择 `fastpath`。
- `package/mtk/applications/luci-app-turboacc-mtk/root/etc/config/turboacc`：空配置骨架。
- `package/mtk/applications/luci-app-turboacc-mtk/root/usr/libexec/rpcd/luci.turboacc`：RPC 后端，提供 `getSystemFeatures`、`getFastPathStat`、`getFullConeStat`、`getTCPCCAStat`、`getMTKPPEStat`。
- `package/mtk/applications/luci-app-turboacc-mtk/htdocs/luci-static/resources/view/turboacc.js`：前端页面。

### 6.3 提供的功能

| 功能 | UCI 选项 / 实现 | 说明 |
|------|-----------------|------|
| Fastpath 引擎 | `turboacc.config.fastpath` | `disabled` / `flow_offloading` / `fast_classifier` / `shortcut_fe_cm` / `mediatek_hnat` |
| HWNAT 开关 | `fastpath_mh_eth_hnat` | 写 `/sys/kernel/debug/hnat/hook_toggle` |
| IPv6 HNAT | `fastpath_mh_eth_hnat_v6` | `echo 8 $v6 > /sys/kernel/debug/hnat/hnat_setting` |
| HNAT bind 阈值 | `fastpath_mh_eth_hnat_bind_rate` | `echo 7 $rate > hnat_setting`（pps） |
| HNAT PPE 数量 | `fastpath_mh_eth_hnat_ppenum` | 仅前端提示“重启生效” |
| AP 模式 hack | `fastpath_mh_eth_hnat_ap` | 填入 IP 后会把所有可用接口桥接进 LAN（风险较高） |
| Full cone NAT | `fullcone` | `0`=关闭，`1`/ Boardcom 模式写 `/proc/sys/net/netfilter/nf_conntrack_nat_mode` |
| TCP CCA | `tcpcca` | 通过 `sysctl -w net.ipv4.tcp_congestion_control` |
| PPE 状态 | `getMTKPPEStat` | 读取 `/sys/kernel/debug/hnat/hnat_stats` 的 `PPE_NUM`、`ALL_PPE*`、`BIND_PPE*` |

### 6.4 启动逻辑要点

```bash
# uci-defaults 首次运行时根据模块自动选择
if [ -e "/lib/modules/$kernel_ver/mtkhnat.ko" ]; then
    uci set turboacc.config.fastpath="mediatek_hnat"
    uci set turboacc.config.fastpath_mh_eth_hnat="1"
    uci set turboacc.config.fastpath_mh_eth_hnat_v6="1"
    uci set turboacc.config.fastpath_mh_eth_hnat_bind_rate="30"
    uci set turboacc.config.fastpath_mh_eth_hnat_ppenum="2"
elif [ -e fast-classifier.ko ]; then
    uci set turboacc.config.fastpath="fast_classifier"
elif [ -e shortcut-fe-cm.ko ]; then
    uci set turboacc.config.fastpath="shortcut_fe_cm"
fi
```

- 当 `fastpath=mediatek_hnat` 时，init 脚本会先 `echo 0/1`  toggling `hook_toggle`，再写 `hnat_setting`。
- `flow_offloading` 在 `mt798x` 上被前端禁用（`hasFLOWOFFLOADING = false`），避免与 HNAT 冲突。
- `stop_service` 会 down 掉 `rai0`/`ra0` 并关闭 `hook_toggle`。

---

## 7. `mtk-smp` — 多核 IRQ 与 RPS 调优

### 7.1 定位

`mtk-smp` 是一个纯 shell 的 IRQ 亲和性 / RPS（Receive Packet Steering）配置包。启动时根据 `board_name` 与 Wi-Fi band 数量，把以太网 RX/TX IRQ、Wi-Fi IRQ、USB IRQ 绑定到指定 CPU，并设置各接口 `queues/rx-0/rps_cpus`，以提升 HNAT/WHNAT 路径吞吐。

### 7.2 核心文件

- `package/mtk/applications/mtk-smp/Makefile`
- `package/mtk/applications/mtk-smp/files/smp.sh`：主脚本，包含 MT7990/MT7986/MT7981/MT7622/MT7623 等平台的调度表。
- `package/mtk/applications/mtk-smp/files/mtk_smp.init`：`START=99` 的 procd 服务，仅调用 `/sbin/smp.sh`。

### 7.3 关键行为

- 默认以太网接口为 `eth0/eth1/eth2`，Wi-Fi 接口优先从 `l1dat` 读取；若 `l1dat` 不存在则回退到 `ra0/rai0/rae0`。
- MT7988 的 `board_name` 匹配 `*7988*`，会进入 `MT7990_whnat` 分支（四核 A73）。
- 启动时会同时调用 `disable_gro_fraglist()`，对支持 `rx-gro-list` 的接口关闭该特性。

### 7.4 常用命令示例

```bash
# 手动重新运行 SMP 配置
/sbin/smp.sh
/sbin/smp.sh dbg     # 打印调试信息
/sbin/smp.sh dbg2    # 打印更详细的信息

# 查看当前 IRQ 亲和性
cat /proc/interrupts
cat /proc/irq/*/smp_affinity

# 查看 RPS 设置
cat /sys/class/net/eth0/queues/rx-0/rps_cpus
```

---

## 8. 与 HNAT / DSA / 2.5G PHY 的交互关系

### 8.1 DSA 与 `switch` 工具共享同一块 GSW

- TL-7DR7230 v2 的 LAN 口通过 `mt7988-switch` DSA 驱动管理，`lan1~lan4` 对应 switch port@3~@0（参考 `MT7988_Ethernet_DSA_Research.md` 第 2.2 节）。
- `switch vlan` / `switch reg` 直接写硬件 VLAN/MAC/PCR 寄存器，会绕过 DSA 与 `bridge vlan`。调试后建议重启 `network` 恢复 DSA 视角一致性。

### 8.2 2.5G WAN PHY 不经过外部 MDIO

- `int_2p5g_phy` 在 DTS 中 `phy-mode = "internal"`，走内部 pbus，由 `mtk-2p5ge` 驱动加载 `mediatek/mt7988/i2p5ge-phy-pmb.bin` 固件。
- `mii_mgr` 与 `switch phy` 主要用于外部 MDIO/DSA 侧 PHY；对 2.5G PHY 的寄存器调试优先使用 `regs` 或 PHY 驱动自带接口。

### 8.3 HNAT 控制面共享同一组 debugfs

- `mtkhqos_util` 与 `turboacc` 都操作 `/sys/kernel/debug/hnat/hook_toggle`、`qos_toggle`、`hnat_setting`。
- 若两者同时启用或顺序不对，会出现“LuCI 显示 HNAT 开但实际 hook 被关”的现象。排查时应直接读 `cat /sys/kernel/debug/hnat/hook_toggle`。
- HNAT 需要 conntrack + flow offload + 正确的 netdev 命名才能建立 FOE 表项；`turboacc` 重启 firewall 后会触发 flow offload 重新学习，`mtk-smp` 的 IRQ/RPS 配置影响学习阶段 CPU 负载。

### 8.4 WHNAT 路径与 SMP

- 无线 offload 路径为 `WiFi → WPDMA → WED → WDMA → PPE → GDMA`。`mtk-smp` 把 Wi-Fi 与以太网 RX/TX IRQ 分散到不同 CPU，若 IRQ 过于集中，会出现高吞吐时单核 CPU 满载、WHNAT 表项学习不及时。

---

## 9. 排查命令与常见问题

### 9.1 通用状态检查

```bash
# 1. 确认 mtkhnat 已加载
lsmod | grep mtkhnat

# 2. 确认 HNAT hook 已使能
cat /sys/kernel/debug/hnat/hook_toggle

# 3. 查看 HNAT 统计与 PPE bind 数量
cat /sys/kernel/debug/hnat/hnat_stats

# 4. 查看已注册的外部 / WHNAT 接口
cat /sys/kernel/debug/hnat/external_interface
cat /sys/kernel/debug/hnat/whnat_interface

# 5. 查看 FOE 表项（BIND 状态）
cat /sys/kernel/debug/hnat/hnat_entry

# 6. 查看 CPU reason 计数（判断包为何 fallback 到 CPU）
cat /sys/kernel/debug/hnat/cpu_reason

# 7. 查看 QDMA 调度器与队列配置
for f in /sys/kernel/debug/hnat/qdma_sch* /sys/kernel/debug/hnat/qdma_txq*; do
    echo "$f: $(cat $f)"
done

# 8. 查看 turboacc / mtkhqos 当前配置
uci show turboacc
uci show mtkhqos

# 9. 查看 switch 探测结果与 PHY 状态
switch devs
switch sysctl
switch phy

# 10. 查看 2.5G PHY 固件是否已加载
ls -l /lib/firmware/mediatek/mt7988/i2p5ge-phy-pmb.bin
dmesg | grep -i mtk-2p5ge
```

### 9.2 常见问题

| 现象 | 可能原因 | 排查 / 处理 |
|------|----------|-------------|
| LuCI 显示 HNAT 已启用，但 `hnat_stats` 无 BIND | `hook_toggle` 实际为 disabled，或被 `mtkhqos` 覆盖 | `cat /sys/kernel/debug/hnat/hook_toggle`；检查 init 启动顺序 |
| 有线转发 CPU 占用高 | HNAT 未生效，包走 CPU 路径 | 检查 `external_interface` 是否包含实际网口名；检查 flow offload / firewall 规则 |
| WiFi 下载速度低 | WHNAT 未注册、WED/WDMA IRQ 未分散 | `cat whnat_interface`；`cat /proc/interrupts` 查看 Wi-Fi IRQ 分布 |
| LAN 口 VLAN 异常 | `switch vlan` 与 DSA 配置冲突 | 优先使用 `bridge vlan` / UCI；必要时 `switch vlan dump` 对比 |
| WAN 口协商 1G 或不通 | 2.5G PHY 固件缺失或内部 pbus 未初始化 | 检查固件 `/lib/firmware/.../i2p5ge-phy-pmb.bin`；`dmesg` 查看 `mtk-2p5ge` |
| `mii_mgr -i wan` 读不到 PHY | WAN 走内部 pbus，不经过 `eth0` MDIO | 用 `regs` 或 `mtk-2p5ge` debugfs |
| HQoS 启用后 bridge firewall 失效 | `mtkhqos` 关闭了 bridge netfilter | 确认 `bridge-nf-call-iptables` 设置，必要时在脚本后手动开启 |
| `turboacc` 重启后接口 IP 被改 | 误启用 `fastpath_mh_eth_hnat_ap` AP 模式 | 检查 UCI `turboacc.config.fastpath_mh_eth_hnat_ap` |

---

## 10. 待进一步研究

1. **`switch` 在 MT7988 DSA 模式下的 netlink 协议细节**：`mt753x_dsa` generic netlink 在 DSA 驱动中的注册点、权限、与标准 DSA 用户态 API 的兼容性。
2. **内置 2.5G PHY 的用户态调试接口**：`mtk-2p5ge` 是否暴露 sysfs/debugfs 寄存器节点，能否替代 `mii_mgr` 用于 WAN PHY。
3. **`mtkhqos_util` 与 `turboacc` 的启动时序冲突**：两者都写 `hook_toggle`，需要明确在目标设备上的加载顺序与覆盖关系。
4. **HQoS magic tag 与 HNAT `info_blk2.qid` 的映射关系**：在开启 `qos_toggle` 后，PPE 表项中的 QID 如何影响实际转发队列。
5. **`mtk-smp` 对 WHNAT/WARP 中断的适配**：MT7988 四核场景下，当前 `MT7990_whnat` 的 IRQ affinity 表是否最优，是否存在与 `irqbalance` 冲突。
6. **`luci-app-turboacc-mtk` 的 AP 模式逻辑安全性**：`fastpath_mh_eth_hnat_ap` 会修改 `network`/`dhcp`/`wireless` 配置并提交，需要评估误触风险。

---

## 参考

- `docs/archive/MTK_HNAT_Research.md`
- `docs/archive/MT7988_Ethernet_DSA_Research.md`
- `package/mtk/applications/mii_mgr/Makefile`
- `package/mtk/applications/mii_mgr/src/mii_mgr.c`
- `package/mtk/applications/switch/Makefile`
- `package/mtk/applications/switch/src/switch_753x.c`
- `package/mtk/applications/switch/src/switch_fun.c`
- `package/mtk/applications/regs/Makefile`
- `package/mtk/applications/regs/src/regs.c`
- `package/mtk/applications/mtkhqos_util/files/mtkhqos`
- `package/mtk/applications/mtkhqos_util/files/mtkhqos.config`
- `package/mtk/applications/luci-app-turboacc-mtk/root/etc/init.d/turboacc`
- `package/mtk/applications/luci-app-turboacc-mtk/root/usr/libexec/rpcd/luci.turboacc`
- `package/mtk/applications/luci-app-turboacc-mtk/htdocs/luci-static/resources/view/turboacc.js`
- `package/mtk/applications/mtk-smp/files/smp.sh`
- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_debugfs.c`
