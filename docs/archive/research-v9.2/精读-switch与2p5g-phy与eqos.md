# switch / mt798x-2p5g-phy-firmware-internal / luci-app-eqos-mtk

> 仓库：`/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2`
> 分支：`tmp/v8.1-work`，HEAD：`9d1202fe`
> 日期：2026-06-22
> 注意：三个包实际位于 `package/mtk/applications/` 下（非 `package/mtk/drivers/`）

---

## 模块 1: switch（MTK 交换芯片配置工具）

### 1.1 包路径与目录结构

```
package/mtk/applications/switch/
├── Makefile                 # OpenWrt 包定义
├── files/
│   ├── switch_ctl.init      # procd init 脚本（安装为 /etc/init.d/switch_ctl）
│   └── switch_ctl.sh        # 端口电源管理 shell 函数库
└── src/
    ├── Makefile             # 编译 4 个 .c → 可执行文件 switch
    ├── NOTICE               # GPLv2 许可证全文
    ├── switch_753x.c        # main() + 命令分发 + usage（708 行）
    ├── switch_fun.c         # 全部功能实现（3778 行）
    ├── switch_fun.h         # 功能函数声明
    ├── switch_extend.h      # 寄存器宏定义 + help 字符串（342 行）
    ├── switch_ioctl.c       # ioctl 访问后端（478 行）
    ├── switch_ioctl.h       # ioctl 数据结构 + ioctl 号定义
    ├── switch_netlink.c     # netlink 访问后端（445 行）
    └── switch_netlink.h     # netlink 协议定义（genl family "mt753x" / "mt753x_dsa"）
```

### 1.2 功能概述

MTK MT753x 系列交换芯片的用户空间命令行配置工具。支持 MT7530、MT7531 和 MT7988 内置交换芯片（jaguar embedded switch）。通过 netlink（优先）或 ioctl（回退）两种通道与内核驱动通信，直接读写交换芯片寄存器和 PHY 寄存器。

### 1.3 提供的文件/工具

| 安装路径 | 来源 | 说明 |
|---|---|---|
| `/usr/sbin/switch` | `src/` 编译产物 | 主命令行工具 |
| `/usr/sbin/switch_ctl.sh` | `files/switch_ctl.sh` | 端口电源管理函数库（sw_poweroff_ports / sw_poweron_ports / sw_restart_port） |
| `/etc/init.d/switch_ctl` | `files/switch_ctl.init` | procd 服务，START=25，启动时对端口 0-4 先 poweroff 再 poweron |

### 1.4 命令功能分类（switch_753x.c usage）

1. **基本操作**：`devs`（列出交换设备）、`sysctl`（显示访问方式）、`reset`（软复位）、`reg r/w/d`（寄存器读写转储）
2. **PHY 操作**：`phy`（dump）、`phy cl22 r/w`、`phy cl45 r/w`、`phy fc/an`（流控/自协商）、`trreg r/w`（token-ring）、`crossover`（MDI/MDIX）
3. **MAC 表操作**：`dump`、`clear`、`add`、`del`、`search`、`filt`、`arl aging`
4. **MIB 计数器**：`esw_cnt get/clear`、`output_queue_cnt get`、`free_page get`
5. **ACL**：`acl enable`、`acl etype/dmac/dip/port/L4 add`、ACL 表/掩码/规则/速率/TrTCM 表直接写入
6. **DIP/SIP 表**：`dip dump/add/del/clear`、`sip dump/add/del/clear`
7. **VLAN**：`vlan dump/set/clear/vid/pvid/acc-frm/port-attr/port-mode/eg-tag-pcr/eg-tag-pvc`
8. **速率限制**：`ingress-rate on/off`、`egress-rate on/off`、`ratectl`
9. **IGMP**：`igmpsnoop on/off/enable/disable`
10. **QoS**：`qos sch/base/port-weight/port-prio/dscp-prio/prio-qmap`
11. **端口镜像**：`mirror monitor/target/enable/port-based`
12. **STP**：`stp <port> <fid> <state>`
13. **碰撞池**：`collision-pool enable`、`collision-pool mac/dip/sip dump`
14. **PFC**（优先级流控）：`pfc enable`、`pfc rx_counter/tx_counter`
15. **EEE**（802.3az 节能以太网）：`eee enable/disable`、`eee dump`

### 1.5 芯片识别逻辑（get_chip_name）

- 读寄存器 `0x7ffc`，高 16 位 == `0x7530` → MT7530
- 读寄存器 `0x781c`，高 16 位 == `0x7531` → MT7531
- 读 `/proc/device-tree/compatible`，包含 `mt7988` → `0x7988`（jaguar 内置交换）
- **MT7988 特殊行为**：`switch reset` 命令对 MT7988 直接返回 -1（不支持软件复位），因为 MT7988 内置交换没有独立的 SYS_CTRL 复位寄存器

### 1.6 通信通道

- **优先 netlink**：尝试 genl family `mt753x_dsa`（DSA 模式），失败则尝试 `mt753x`（GSW 模式）
- **回退 ioctl**：通过 `eth0` 设备的自定义 ioctl（`RAETH_MII_READ=0x89F3`、`RAETH_MII_WRITE=0x89F4`、`RAETH_ESW_PHY_DUMP=0x89F7`）
- CL45 读写对 MT7531/MT7988 使用直接寄存器方式（`0x701c` 间接访问控制寄存器），对 MT7530 使用 ioctl 间接方式

### 1.7 对 MT7988 的影响

- ACL 表容量：MT7988 和 MT7531 一样，ACL 表 256 条目、掩码/规则表 128 条目（MT7530 为 64/32）
- 速率限制上限：MT7988 为 4000000 Kbps（4 Gbps），MT7531 为 2500000 Kbps，MT7530 为 1000000 Kbps
- 碰撞池、PFC、QoS UPW 寄存器等均支持 MT7988（与 MT7531 共用代码路径）
- `switch reset` 不支持 MT7988

### 1.8 编译依赖

- `DEPENDS:=+libnl-tiny`（netlink 通信需要 libnl-tiny）
- 编译时需要 `$(LINUX_DIR)/user_headers/include`（Linux 内核用户态头文件）
- 编译产物为单个 ELF 可执行文件 `switch`

### 1.9 默认配置

- `.config` 中 `CONFIG_PACKAGE_switch=y`（已启用）
- init 脚本 START=25，在 LAN 接口触发时 reload，启动时对端口 0-4 做 poweroff → sleep 2 → poweron

### 1.10 与 HNAT/加速链路的关系

- switch 工具本身不直接操作 HNAT，但它配置的 VLAN、QoS、速率限制、ACL 等会影响交换芯片层面的数据路径
- `switch_ctl.sh` 通过 PHY 寄存器 0 的 bit 11（power down）控制端口电源，bit 9 重启自协商
- QoS 配置（调度策略、优先级映射）与 HNAT 的 QoS 调度可能存在交互

### 1.11 排障需查看的文件

| 文件/路径 | 用途 |
|---|---|
| `switch sysctl` 输出 | 确认当前使用 netlink 还是 ioctl |
| `switch devs` 输出 | 确认交换设备是否注册 |
| `switch dump` 输出 | 查看 MAC 地址表 |
| `switch esw_cnt get` 输出 | 查看 MIB 计数器（丢包/CRC 错误等） |
| `switch phy` 输出 | 查看 PHY 寄存器状态 |
| `switch vlan dump` 输出 | 查看 VLAN 配置 |
| `/etc/init.d/switch_ctl` | 端口初始化脚本 |
| `logread | grep switch_ctl` | init 脚本日志 |

---

## 模块 2: mt798x-2p5g-phy-firmware-internal（2.5G PHY 固件）

### 2.1 包路径与目录结构

```
package/mtk/applications/mt798x-2p5g-phy-firmware-internal/
├── Makefile                          # 定义两个包：KernelPackage + firmware 包
└── files/
    ├── mt7987/
    │   ├── i2p5ge-phy-DSPBitTb.bin   # 28672 bytes（28 KB）
    │   └── i2p5ge-phy-pmb.bin        # 98304 bytes（96 KB）
    └── mt7988/
        └── i2p5ge-phy-pmb.bin        # 131072 bytes（128 KB）
```

### 2.2 功能概述

提供 MT798x 系列 SoC 内置 2.5G Ethernet PHY 所需的固件文件。这是一个"internal version"（内部版本），区别于可能存在的开源版本。固件由内核驱动 `mtk-2p5ge.ko` 在加载时请求。

### 2.3 Makefile 定义的两个包

#### 包 A: `kmod-mt798x-2p5g-phy`（KernelPackage）

| 属性 | 值 |
|---|---|
| SECTION | kernel |
| SUBMENU | Network Devices |
| DEPENDS | `@TARGET_mediatek +mt798x-2p5g-phy-firmware-internal` |
| KCONFIG | `CONFIG_MEDIATEK_2P5GE_PHY=m` |
| FILES | `$(LINUX_DIR)/drivers/net/phy/mediatek/mtk-2p5ge.ko` |
| AUTOLOAD | `$(call AutoLoad,73,mtk-2p5ge)` — 优先级 73 自动加载 |
| Build/Compile | 空（不编译，使用内核已编译的 .ko） |

#### 包 B: `mt798x-2p5g-phy-firmware-internal`（用户空间固件包）

| 属性 | 值 |
|---|---|
| SECTION | firmware |
| CATEGORY | Firmware |
| 安装逻辑 | 根据 `CONFIG_WARP_CHIPSET` 选择对应芯片的固件 |

### 2.4 安装到系统中的路径

**MT7988（当前设备 `CONFIG_WARP_CHIPSET="mt7988"`）**：
- `/lib/firmware/mediatek/mt7988/i2p5ge-phy-pmb.bin`（128 KB）

**MT7987（如果 `CONFIG_WARP_CHIPSET="mt7987"`）**：
- `/lib/firmware/mediatek/mt7987/i2p5ge-phy-pmb.bin`（96 KB）
- `/lib/firmware/mediatek/mt7987/i2p5ge-phy-DSPBitTb.bin`（28 KB）

### 2.5 对 MT7988 的影响

- **关键依赖**：MT7988 的 2.5G PHY 需要此固件才能工作。内核驱动 `mtk-2p5ge.ko` 在加载时会通过 `request_firmware()` 请求 `mediatek/mt7988/i2p5ge-phy-pmb.bin`
- **如果固件缺失**：2.5G PHY 驱动加载失败，2.5G 网口无法工作
- MT7988 只有 `i2p5ge-phy-pmb.bin` 一个固件文件（不需要 DSPBitTb）
- MT7987 额外需要 `i2p5ge-phy-DSPBitTb.bin`

### 2.6 是否影响编译

- **固件包**：`Build/Compile` 为空，不编译任何东西，仅安装预编译的 .bin 文件
- **内核模块包**：`Build/Compile` 也为空，使用内核构建系统已编译的 `mtk-2p5ge.ko`
- 编译前提：内核配置 `CONFIG_MEDIATEK_2P5GE_PHY=m` 必须启用

### 2.7 默认配置

- `.config` 中：
  - `CONFIG_DEFAULT_kmod-mt798x-2p5g-phy=y`
  - `CONFIG_DEFAULT_mt798x-2p5g-phy-firmware-internal=y`
  - `CONFIG_PACKAGE_mt798x-2p5g-phy-firmware-internal=y`
  - `CONFIG_PACKAGE_kmod-mt798x-2p5g-phy=y`
  - `CONFIG_WARP_CHIPSET="mt7988"`
- 即：**默认启用**，内核模块和固件都会安装

### 2.8 与 HNAT/加速链路的关系

- 2.5G PHY 是物理层器件，处于数据链路的最底层
- HNAT 工作在 MAC 层以上，PHY 固件不影响 HNAT 逻辑
- 但如果 PHY 固件加载失败导致 2.5G 口不工作，整个网络链路不通，HNAT 也无从加速

### 2.9 排障需查看的文件

| 文件/路径 | 用途 |
|---|---|
| `/lib/firmware/mediatek/mt7988/i2p5ge-phy-pmb.bin` | 确认固件文件存在 |
| `dmesg | grep -i "2p5ge\|phy\|firmware"` | 查看驱动加载和固件请求日志 |
| `lsmod | grep mtk-2p5ge` | 确认内核模块已加载 |
| `ip link show` | 查看 2.5G 网口接口状态 |
| `cat /sys/kernel/debug/ieee80211/phy*/mt7988` 或 PHY debugfs | PHY 调试信息 |

---

## 模块 3: luci-app-eqos-mtk（eQoS — Easy QoS with HNAT integration）

### 3.1 包路径与目录结构

```
package/mtk/applications/luci-app-eqos-mtk/
├── Makefile                                    # LuCI 包定义
├── htdocs/luci-static/resources/view/eqos.js   # LuCI 前端页面（96 行 JS）
├── po/
│   ├── templates/eqos.pot                      # 翻译模板
│   └── zh_Hans/eqos.po                         # 简体中文翻译
└── root/
    ├── etc/
    │   ├── config/eqos                         # UCI 默认配置
    │   ├── hotplug.d/iface/10-eqos             # 接口热插拔触发
    │   ├── init.d/
    │   │   ├── eqos                            # 主 init 脚本（102 行）
    │   │   └── dhcp_mark.sh                    # DHCP MAC-MARK 映射脚本（103 行）
    │   └── uci-defaults/luci-eqos              # 首次安装默认配置
    └── usr/
        ├── sbin/
        │   ├── eqos                            # 核心 QoS 控制脚本（187 行）
        │   └── loadbalance                     # 多 WAN 负载均衡脚本（45 行）
        └── share/
            ├── luci/menu.d/luci-app-eqos.json  # LuCI 菜单注册
            └── rpcd/acl.d/luci-app-eqos.json   # rpcd ACL 权限
```

### 3.2 功能概述

Easy QoS（eQoS）的 MTK 定制版，与 MediaTek HNAT 硬件加速深度集成。提供：
1. **总带宽限制**：设置下载/上传总带宽
2. **按 IP/MAC 限速**：对单个设备设置上下行限速
3. **硬件 QoS（SMART_HWQOS）**：利用 HNAT 的 QDMA 队列实现硬件公平调度
4. **多 WAN 负载均衡**：基于 iptables CONNMARK + ip rule 实现多线分流
5. **IPv6 支持**：通过 ip6tables + ebtables 对 IPv6 流量打标记

### 3.3 提供的文件/工具

| 安装路径 | 说明 |
|---|---|
| `/usr/sbin/eqos` | 核心 QoS 控制脚本（start/stop/add） |
| `/usr/sbin/loadbalance` | 多 WAN 负载均衡脚本 |
| `/etc/init.d/eqos` | procd 服务（START=50） |
| `/etc/init.d/dhcp_mark.sh` | DHCP 租约 MAC→MARK 映射管理 |
| `/etc/config/eqos` | UCI 配置文件 |
| `/etc/hotplug.d/iface/10-eqos` | 接口热插拔触发 eqos start |
| `/etc/uci-defaults/luci-eqos` | 首次安装：注册 ucitrack |
| `/etc/firewall.user` | eqos start 被追加到此文件（防火墙启动后自动启动 QoS） |
| LuCI 前端 | `eqos.js` 页面 + 菜单 + ACL |

### 3.4 核心实现机制

#### 3.4.1 QoS 架构（`/usr/sbin/eqos`）

**启动流程（`eqos start <dl_mbit> <up_mbit>`）**：

1. **stop_qos**：清理旧 tc 规则（br-lan root/ingress + br-lan-ifb）
2. **iptables_start_prepare**：在 FORWARD 链对 br-lan 入出流量打 DSCP 0
3. **start_qos**：
   - br-lan root qdisc：HTB，classid 1:1 速率 = 下载带宽 mbit
   - 创建 `br-lan-ifb`（IFB 虚拟接口）用于入向整形
   - br-lan-ifb root qdisc：HTB，classid 1:1 速率 = 上传带宽 mbit
   - br-lan ingress qdisc：将入向流量镜像到 br-lan-ifb
4. **iptables_start_inital**：
   - 创建 mangle 表 `eqos` 链，挂到 FORWARD
   - **写入 HNAT debugfs**：
     - `echo 1 > /sys/kernel/debug/hnat/qos_toggle` — 启用 HNAT QoS
     - `echo 0 wrr 25000000 > /sys/kernel/debug/hnat/qdma_sch0/1` — QDMA 调度器 0/1 设为 WRR
     - `echo 0 0 0 0 0 0 0 > /sys/kernel/debug/hnat/qdma_txq0` — 队列 0 清零
     - `echo 1 0 0 0 0 0 0 > /sys/kernel/debug/hnat/qdma_txq32` — 队列 32 清零
     - `echo "11 5" > /sys/kernel/debug/hnat/hnat_setting` — HNAT 设置
     - `uci set turboacc.config.fastpath_mh_eth_hnat_bind_rate=5` — 设置 HNAT 绑定速率
     - `echo "/etc/init.d/eqos start" >> /etc/firewall.user` — 防火墙启动后自动启动
     - `echo "10 1" > /sys/kernel/debug/hnat/hnat_setting` — HNAT 设置
5. 设置 QDMA 调度器 2/3 的 WRR 权重为上下行带宽 × 1000

**停止流程（`eqos stop`）**：
- 清理 tc 规则
- `echo 0 > /sys/kernel/debug/hnat/qos_toggle` — 关闭 HNAT QoS
- 恢复 HNAT 设置：`echo "10 0" > hnat_setting`、`echo "11 30" > hnat_setting`
- 重置所有 QDMA 队列（0-31 上行，32-63 下行）
- 重置 QDMA 调度器 0-3 为默认 WRR 25000000
- 从 `/etc/firewall.user` 删除 eqos start 行

#### 3.4.2 单设备限速（`eqos add`）

- 使用 MD5 哈希将 IP/MAC 映射到 1-31 的索引（`find_available_index`）
- 索引 < 32 时启用**硬件 QoS**：
  - 上行：`echo 2 0 0 1 <up> 4 1 > /sys/kernel/debug/hnat/qdma_txq<id>` + iptables DSCP 标记
  - 下行：`echo 3 0 0 1 <dl> 4 1 > /sys/kernel/debug/hnat/qdma_txq<id+32>` + iptables/ebtables DSCP 标记
- 索引 >= 32 时回退到**软件 QoS**（tc HTB class + tc filter）
- 支持指定接口号（interfacename）实现策略路由

#### 3.4.3 SMART_HWQOS（智能硬件 QoS）

- 启用时，为所有 DHCP 设备自动分配 1-31 的 DSCP mark
- 上行队列 1-31 设置：`echo 2 1 <upload*225> 1 <upload*1000> 4 1 > qdma_txq<i>`
- 下行队列 33-63 设置：`echo 3 1 <download*200> 1 <download*1000> 4 1 > qdma_txq<i>`
- 创建 `/etc/hotplug.d/dhcp/99-eqos`：DHCP 新增租约时自动调用 `dhcp_mark.sh`
- `dhcp_mark.sh`：MAC 地址哈希 → mark 1-31，iptables/ip6tables/ebtables 打 DSCP/MARK 标记

#### 3.4.4 负载均衡（`loadbalance`）

- 接收逗号分隔的接口名列表（如 `pppoe-wan,eth1`）
- 使用 iptables `statistic nth` 模式实现轮询分流
- CONNMARK 保存/恢复标记保证同连接走同一出口
- 为每个接口创建独立路由表（`table 2X0`）
- 特殊处理：443 端口固定走 mark 20（第一个接口）

### 3.5 对 MT7988 的影响

- **深度依赖 HNAT debugfs**：大量写入 `/sys/kernel/debug/hnat/` 下的控制节点
  - `qos_toggle`：HNAT QoS 总开关
  - `qdma_txq0` ~ `qdma_txq63`：64 个 QDMA 队列配置
  - `qdma_sch0` ~ `qdma_sch3`：4 个 QDMA 调度器
  - `hnat_setting`：HNAT 全局参数
- **依赖 turboacc**：设置 `turboacc.config.fastpath_mh_eth_hnat_bind_rate`
- **依赖 iptables/ip6tables/ebtables**：DSCP 标记和 CONNMARK 策略路由
- **依赖 tc + IFB**：入向整形和软件 QoS 回退
- MT7988 的 HNAT/QDMA 硬件是此 QoS 方案的核心

### 3.6 编译依赖

```
LUCI_DEPENDS:=+wget-ssl +tc +kmod-sched-core +kmod-ifb +ebtables-legacy-utils +ebtables-legacy @!PACKAGE_luci-app-eqos
```

- `wget-ssl`：可能用于速度测试
- `tc`：流量控制工具
- `kmod-sched-core`：内核调度器模块
- `kmod-ifb`：IFB（Intermediate Functional Block）虚拟接口
- `ebtables-legacy-utils` + `ebtables-legacy`：桥接层防火墙（IPv6 mark）
- `@!PACKAGE_luci-app-eqos`：与原版 `luci-app-eqos` 互斥

### 3.7 默认配置

**UCI 配置（`/etc/config/eqos`）**：
```
config eqos 'config'
    option enabled      0    # 默认禁用
    option download     100  # 默认下载 100 Mbit/s
    option upload       20   # 默认上传 20 Mbit/s
```

**包选择状态**：
- `.config` 中 `CONFIG_PACKAGE_luci-app-eqos` 未设置（`# CONFIG_PACKAGE_luci-app-eqos is not set`）
- `luci-app-eqos-mtk` 在 `target/linux/mediatek/image/filogic.mk` 中列为 MT798x 默认包
- 即：**默认安装但默认禁用**，需用户在 LuCI 中手动启用

### 3.8 与 HNAT/加速链路的关系

**这是三个包中与 HNAT 关系最密切的**：

1. **直接控制 HNAT QoS**：通过 debugfs 节点直接配置 QDMA 队列和调度器
2. **DSCP 标记 → QDMA 队列映射**：iptables 打的 DSCP 值直接对应 QDMA 队列号（1-31 上行，33-63 下行）
3. **与 turboacc 联动**：设置 HNAT 绑定速率，影响硬件加速转发行为
4. **启用时的影响**：
   - HNAT QoS 开启（`qos_toggle=1`）
   - QDMA 调度器从默认 SP 切换为 WRR
   - FORWARD 链增加 DSCP 打标规则（会增加软件转发路径开销）
   - 未限速设备的 DSCP 被设为 0，仍走硬件加速
5. **停止时恢复**：HNAT QoS 关闭，QDMA 队列和调度器恢复默认

### 3.9 排障需查看的文件

| 文件/路径 | 用途 |
|---|---|
| `/etc/config/eqos` | QoS 配置（是否启用、带宽设置、设备列表） |
| `cat /sys/kernel/debug/hnat/qos_toggle` | HNAT QoS 是否开启（1=开） |
| `cat /sys/kernel/debug/hnat/qdma_txq*` | 查看各 QDMA 队列配置 |
| `cat /sys/kernel/debug/hnat/qdma_sch*` | 查看 QDMA 调度器配置 |
| `iptables -t mangle -L eqos -v` | 查看 eqos 链规则和计数 |
| `tc qdisc show dev br-lan` | 查看根队列规则 |
| `tc class show dev br-lan` | 查看 HTB 类（软件 QoS 设备） |
| `tc qdisc show dev br-lan-ifb` | 查看入向整形队列 |
| `/tmp/dhcp_mac_mark_mapping` | DHCP MAC→MARK 映射表（SMART_HWQOS） |
| `/tmp/hash_records.txt` | IP/MAC→索引哈希记录 |
| `/etc/firewall.user` | 确认 eqos start 是否被追加 |
| `/etc/hotplug.d/dhcp/99-eqos` | DHCP 热插拔脚本（SMART_HWQOS 启用时创建） |
| `logread | grep eqos` | 系统日志 |
| `uci show turboacc` | 查看 HNAT 绑定速率设置 |

---

## 三模块对比总结

| 维度 | switch | mt798x-2p5g-phy-firmware-internal | luci-app-eqos-mtk |
|---|---|---|---|
| 类型 | 用户空间 CLI 工具 | 内核模块 + 固件 | LuCI 应用 + shell 脚本 |
| 默认启用 | 是（`CONFIG_PACKAGE_switch=y`） | 是（DEFAULT + PACKAGE 均 =y） | 安装但默认禁用（enabled=0） |
| 编译产物 | `/usr/sbin/switch` ELF | `.ko` + `.bin` 文件安装 | LuCI 页面 + shell 脚本 |
| 与 HNAT 关系 | 间接（配置交换芯片底层） | 无直接关系（物理层固件） | **直接**（控制 HNAT QDMA 队列/调度器） |
| 对 MT7988 影响 | 交换芯片配置工具，reset 不支持 | 2.5G PHY 必需固件 | 深度依赖 MT7988 HNAT debugfs |
| 编译影响 | 需 libnl-tiny + 内核头文件 | 需内核 CONFIG_MEDIATEK_2P5GE_PHY=m | 需 tc/kmod-ifb/ebtables 等依赖 |
| 排障关键 | `switch` 命令输出 + init 脚本 | dmesg + lsmod + 固件文件存在性 | HNAT debugfs + iptables/tc + UCI 配置 |

---

## 值得注意的发现

1. **包路径与任务描述不符**：switch 和 mt798x-2p5g-phy-firmware-internal 实际在 `package/mtk/applications/` 下，而非 `package/mtk/drivers/`。`package/mtk/drivers/` 下只有 WiFi 驱动包（mt_hwifi/mt_wifi7/mt_wifi_cmn/warp/wifi-profile）。

2. **switch 工具对 MT7988 的 reset 限制**：`switch_reset()` 函数在检测到 `chip_name == 0x7988` 时直接返回 -1，不执行任何操作。这是因为 MT7988 内置交换芯片没有独立的软件复位寄存器。

3. **eqos 与 firewall.user 的副作用**：`eqos start` 会将 `/etc/init.d/eqos start` 追加到 `/etc/firewall.user`，这意味着每次防火墙重载都会重启 QoS。`eqos stop` 会删除此行，但如果 eqos 异常退出，此行可能残留导致意外行为。

4. **SMART_HWQOS 动态创建热插拔脚本**：启用 SMART_HWQOS 时，`/etc/hotplug.d/dhcp/99-eqos` 是运行时动态生成的（通过 heredoc cat），并重启 dnsmasq。这种动态文件生成方式在排障时容易被忽略。

5. **QDMA 队列编号约定**：eqos 使用 0-31 队列对应上行（DSCP mark 1-31），32-63 队列对应下行（DSCP mark 33-63，即 mark+32）。硬件 QoS 最多支持 31 个设备（索引 1-31），超过则回退到软件 tc。

6. **2p5g-phy 固件 MT7988 vs MT7987 差异**：MT7988 只需 `i2p5ge-phy-pmb.bin`（128KB），MT7987 额外需要 `i2p5ge-phy-DSPBitTb.bin`（28KB），且 pmb 文件大小不同（96KB vs 128KB）。

7. **eqos 的负载均衡特殊规则**：`loadbalance` 脚本对 TCP/UDP 443 端口做了特殊处理，固定走 mark 20（第一个接口），这可能影响 HTTPS 流量的多线分流效果。

8. **switch 工具的双重通信通道**：netlink family 有两个：`mt753x_dsa`（DSA 模式）和 `mt753x`（GSW 模式）。优先尝试 DSA，失败后尝试 GSW，再失败回退到 ioctl。这决定了工具在不同内核配置下的可用性。

9. **eqos init 脚本 START 顺序**：eqos 的 START=50，switch_ctl 的 START=25。eqos 依赖 HNAT debugfs 节点存在，需要 HNAT 模块已加载。firewall.user 机制确保 eqos 在防火墙（包括 HNAT）启动后才启动。

10. **dhcp_mark.sh 中的 ebtables 命令可能有 bug**：第 91 行 `ebtables -t nat -A eqos -A ipv6 -d $MAC -j mark --mark-set ${idpair}` 中的 `-A ipv6` 应为 `-p ipv6`（协议匹配而非追加链），这是一个潜在的功能缺陷。
