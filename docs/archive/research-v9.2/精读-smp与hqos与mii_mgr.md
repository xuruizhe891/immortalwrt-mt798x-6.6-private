# mtk-smp / mtkhqos_util / mii_mgr / regs

> 仓库：`/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2`
> 分支：`tmp/v8.1-work`，HEAD：`9d1202fe`
> 日期：2026-06-22
> 实际路径：`package/mtk/applications/`（非 `drivers/`）

---

## 模块 1: mtk-smp（SMP IRQ 亲和性）

### 1.1 目录结构

```
package/mtk/applications/mtk-smp/
├── Makefile
└── files/
    ├── mtk_smp.init      # procd init 脚本（安装为 /etc/init.d/mtk_smp）
    └── smp.sh            # 主逻辑脚本（安装为 /sbin/smp.sh）
```

### 1.2 功能概述

mtk-smp 是一个纯 shell 脚本包，无 C 代码、无内核模块。它在系统启动时自动
为 MT7988/7986/7981/7622/7623 等芯片设置 **IRQ SMP 亲和性**（smp_affinity）
和 **RPS（Receive Packet Steering）CPU 映射**，将不同硬件中断（以太网 RX/TX、
Wi-Fi、USB、PCIe）绑定到不同 CPU 核心，以提升多核吞吐量并减少中断争用。

### 1.3 提供的文件/工具

| 文件 | 类型 | 说明 |
|---|---|---|
| `/sbin/smp.sh` | shell 脚本 | 主逻辑，可手动执行（支持 `dbg`/`dbg2` 调试参数） |
| `/etc/init.d/mtk_smp` | procd init 脚本 | START=99，启动时调用 `/sbin/smp.sh` |

无内核模块，无配置文件。

### 1.4 安装路径

- `/sbin/smp.sh`
- `/etc/init.d/mtk_smp`

### 1.5 对 MT7988 的影响

**这是 MT7988 性能调优的关键包。** 脚本中 MT7988 走 `MT7990_whnat()` 分支
（board_name 匹配 `*7988*`），针对 4 核 CPU 做如下绑定：

- 以太网 RSS 4 路 RX 中断（IRQ 221/222/223/224）分别绑到 CPU0–CPU3
- 以太网 TX 中断（IRQ 229）绑到 CPU2
- Wi-Fi 中断（IRQ 237/238，WARP 模式）绑到 CPU0/CPU1
- USB 中断（IRQ 204）绑到 CPU3
- RPS 映射将 eth/wifi 接口的 `rps_cpus` 设为对应 CPU 位图
- 最后调用 `disable_gro_fraglist()` 关闭所有网口的 GRO fraglist 以提升 SW 路径峰值吞吐

如果缺少此包，MT7988 的 4 核将无法有效分担网络中断，吞吐量可能大幅下降。

### 1.6 是否影响编译

- `Build/Compile` 为空（`define Build/Compile\nendef`），不编译任何东西
- 纯脚本安装，不影响编译流程
- `.config` 中 `CONFIG_PACKAGE_mtk-smp=y`，已选中

### 1.7 默认配置

- 无 UCI 配置文件
- START=99（在大部分服务之后启动）
- `DEFAULT_RPS=0`（不设默认 RPS 值，由各 CPU 分配决定）
- Wi-Fi 接口名通过 `l1dat` 工具从 layer1 profile 动态获取（MT7988 走 `zone2if dev00/dev01/dev02`）
- 如果 `l1dat` 不存在，回退到硬编码 `ra0/rai0/rae0`

### 1.8 排障时需要查看的文件

- `/proc/interrupts` — 确认中断号是否与脚本中硬编码的 IRQ 匹配
- `/proc/irq/<virq>/smp_affinity` — 确认亲和性是否已设置
- `/sys/class/net/<iface>/queues/rx-0/rps_cpus` — 确认 RPS 位图
- `/sbin/smp.sh` — 用 `smp.sh dbg` 或 `smp.sh dbg2` 手动运行查看详细日志
- `/etc/init.d/mtk_smp` — 确认 procd 服务是否 enabled
- `l1dat` 命令输出 — 确认 Wi-Fi 接口名映射
- `/proc/warp_ctrl/warp0` — 存在则 WARP 模式，影响 Wi-Fi IRQ 号选择

### 1.9 值得注意的发现

1. **IRQ 号硬编码**：脚本中所有 IRQ 号（221/222/223/224/229/237/238/204 等）是
   硬编码的。如果内核设备树或中断控制器配置变化，这些号可能偏移，导致亲和性
   设置失效。排障时必须对比实际 `/proc/interrupts`。

2. **`get_virtual_irq()` 做物理 IRQ→虚拟 IRQ 映射**：通过解析 `/proc/interrupts`
   的第 `NUM_OF_CPU+3` 列匹配物理 IRQ 号，再取第一列虚拟 IRQ 号。这意味着如果
   CPU 核心数变化，列偏移会自动适应。

3. **`disable_gro_fraglist()`** 对所有网口执行 `ethtool -K <iface> rx-gro-list off`，
   这是全局操作，可能影响依赖 GRO 的场景。

4. **`module_exist` 函数有 bug**：第 771 行 `mod_in_lib=\`find ...\`` 的命令替换
   实际不捕获 find 的 stdout（重定向到 /dev/null），导致 `mod_in_lib` 始终为空。
   但此函数仅在非 7988/7986/7981 的 fallback 路径中使用，MT7988 不受影响。

5. **MT7988 专属逻辑在 `*7988*)` 分支**，始终调用 `MT7990_whnat`（带 WARP 硬件
   加速），不检查 `mt_whnat` 模块是否存在。

---

## 模块 2: mtkhqos_util（HQoS 工具）

### 2.1 目录结构

```
package/mtk/applications/mtkhqos_util/
├── Makefile
└── files/
    ├── mtkhqos           # 主逻辑 shell 脚本（安装为 /sbin/mtkhqos）
    ├── mtkhqos.config    # UCI 配置模板（安装为 /etc/config/mtkhqos）
    └── mtkhqos.init      # procd init 脚本（安装为 /etc/init.d/mtkhqos）
```

### 2.2 功能概述

mtkhqos_util 是 MTK 硬件 QoS（HQoS）和硬件 NAT（HNAT）的用户空间配置工具。
它通过写 `/sys/kernel/debug/hnat/` 下的 debugfs 节点来控制 QDMA 调度器
（scheduler）和发送队列（tx queue），实现：

- **HNAT 开关**：硬件 NAT 加速
- **HQoS 开关**：硬件 QoS 流量整形
- **QDMA 调度器配置**：2 个调度器（sch0/sch1），支持 WRR（加权轮询）和 SP（严格优先级）
- **队列级配置**：最多 64 个 TX 队列，每队列可设最小/最大速率、权重、预留缓冲

### 2.3 提供的文件/工具

| 文件 | 类型 | 说明 |
|---|---|---|
| `/sbin/mtkhqos` | shell 脚本 | 主逻辑，读取 UCI 配置并写 debugfs |
| `/etc/config/mtkhqos` | UCI 配置 | 全局开关 + 16 个队列定义 |
| `/etc/init.d/mtkhqos` | procd init 脚本 | START=19，启动时执行 mtkhqos |

### 2.4 安装路径

- `/sbin/mtkhqos`
- `/etc/config/mtkhqos`
- `/etc/init.d/mtkhqos`

### 2.5 对 MT7988 的影响

**直接影响 MT7988 的网络转发性能。**

- **默认配置：HNAT=ON, HQoS=OFF**（`option hnat 1, option hqos 0`）
- HNAT 开启时，脚本写入 `hook_toggle=1`（启用 HNAT hook）和 `qos_toggle=0`
  （关闭 QoS hook），启用硬件 NAT 加速
- HQoS 关闭时，队列仍被分组到 sch0/sch1（前半队列绑 sch0，后半绑 sch1），
  MT7981 有 `DUAL_SCH` 判断，MT7988 无特殊处理（默认全走 sch0）
- 脚本启动时先关闭 bridge netfilter（降低 CPU 使用），HQoS 开启时再按需打开
- 设置 `rmem_max`/`wmem_max` 为 1035876 字节
- 如果 `/sys/kernel/debug/hnat` 不存在，自动 `modprobe mtkhnat`

**对稳定性的影响**：HNAT 与软件桥接/防火墙可能有兼容性问题（如 conntrack 冲突），
排障时可设 `option hnat 0` 关闭。

### 2.6 是否影响编译

- `Build/Compile` 为空（`define Build/Compile/Default\nendef`），不编译任何东西
- 纯脚本安装
- `.config` 中 `CONFIG_PACKAGE_mtkhqos_util=y`，且在 `target/linux/mediatek/filogic/target.mk`
  和 `filogic_a73/target.mk` 中作为 `DEFAULT_PACKAGES` 强制包含

### 2.7 默认配置（`/etc/config/mtkhqos`）

```
config 'global'
    option hnat 1          # HNAT 开启
    option hqos 0          # HQoS 关闭
    option txq_num 16      # 16 个 TX 队列（脚本可配到 64）
    option sch0_enable 0   # 调度器0 关闭
    option sch0_mode 0     # WRR 模式
    option sch0_bw 1000000 # 1 Gbps
    option sch1_enable 0   # 调度器1 关闭
    option sch1_mode 0     # WRR 模式
    option sch1_bw 1000000 # 1 Gbps

# 16 个队列（id 0-15），每队列：
#   minrate=30%  maxrate=100%  weight=2~8  resv=4
```

队列权重分布：id 0/3/8/11 weight=4，id 1/2/9/10 weight=2，id 4/5/12/13 weight=6，
id 6/7/14/15 weight=8。权重越高优先级越高。

### 2.8 排障时需要查看的文件

- `/etc/config/mtkhqos` — UCI 配置，确认 hnat/hqos 开关
- `/sys/kernel/debug/hnat/qdma_sch0` / `qdma_sch1` — 调度器状态
- `/sys/kernel/debug/hnat/qdma_txq0` ~ `qdma_txq63` — 队列配置
- `/sys/kernel/debug/hnat/hook_toggle` — HNAT hook 开关（1=ON）
- `/sys/kernel/debug/hnat/qos_toggle` — QoS hook 开关（0=OFF 默认）
- `/proc/sys/net/bridge/bridge-nf-call-iptables` — 桥接 netfilter 状态
- `logread | grep mtkhqos_util` — 脚本日志输出
- `lsmod | grep mtkhnat` — HNAT 内核模块是否加载
- `/proc/device-tree/ethernet*/compatible` — SOC 型号判断

### 2.9 值得注意的发现

1. **START=19（很早启动）**，在大部分服务之前执行，确保 HNAT 在网络服务就绪前
   已配置。mtk-smp 是 START=99，两者启动顺序相差很大。

2. **bridge netfilter 双向操作**：脚本开头无条件关闭 bridge-nf-call-*（6 项），
   然后在 HQoS 开启时重新打开 `bridge-nf-call-iptables` 和 `bridge-nf-call-ip6tables`。
   这意味着 HQoS=ON 时桥接流量会经过 iptables，CPU 开销增加。

3. **`txq_num` 配置不一致**：UCI 配置文件默认 `txq_num 16`，但脚本注释说可配到 64，
   且队列循环用 `seq 0 $((txq_num - 1))`。如果改为 64，需确保 debugfs 支持
   `qdma_txq0` ~ `qdma_txq63`。

4. **MT7981 有 DUAL_SCH 特殊处理**，MT7988/MT7986 没有。MT7988 的队列前半绑 sch0，
   后半绑 sch1（`echo 1 0 0 0 0 0 4 > qdma_txq$i`）。

5. **procd reload trigger**：`service_triggers()` 注册了 `mtkhqos` 的 reload trigger，
   意味着 `uci set mtkhqos.xxx; uci commit` 后会自动 reload。

---

## 模块 3: mii_mgr（MDIO 寄存器读写工具）

### 3.1 目录结构

```
package/mtk/applications/mii_mgr/
├── Makefile
└── src/
    ├── Makefile          # 编译规则
    ├── mii_mgr.c         # 主程序源码（204 行）
    └── mii_mgr.h         # ioctl 命令定义（20 行）
```

### 3.2 功能概述

mii_mgr 是一个用户空间 C 程序，通过 ioctl 接口读写以太网 PHY 芯片的 MDIO 寄存器。
支持两种访问模式：

- **Clause 22（C22）**：传统 MDIO，`-p [phy] -r [reg]`
- **Clause 45（C45）**：现代 MDIO，`-p [port] -d [dev] -r [reg]`

支持两种 ioctl 路径：
- **私有 ioctl**（默认）：MTK 自定义的 `MTKETH_MII_READ/WRITE`（0x89F3/0x89F4）
  和 `MTKETH_MII_READ_CL45/WRITE_CL45`（0x89FC/0x89FD）
- **标准 ioctl**（`-u` 参数）：使用 Linux 标准的 `SIOCGMIIREG/SIOCSMIIREG`

### 3.3 提供的文件/工具

| 文件 | 类型 | 说明 |
|---|---|---|
| `/usr/sbin/mii_mgr` | ELF 二进制 | C22 MDIO 读写工具 |
| `/usr/sbin/mii_mgr_cl45` | ELF 二进制 | C45 MDIO 读写工具（实际是 mii_mgr 的硬链接/拷贝） |

注意：`mii_mgr_cl45` 不是独立程序，Makefile 中将同一个 `mii_mgr` 二进制安装了
两个名字。程序通过 `-d` 参数判断是否为 C45 模式，与程序名无关。

### 3.4 安装路径

- `/usr/sbin/mii_mgr`
- `/usr/sbin/mii_mgr_cl45`

### 3.5 对 MT7988 的影响

- **功能影响**：用于排障和调试 MT7988 连接的 PHY 芯片（如 2.5G Aquantia PHY、
  内部 GE PHY）的寄存器状态。不影响正常运行时性能。
- **稳定性影响**：无。仅在手动执行时操作 PHY，不改变默认运行状态。
- **编译影响**：需要内核支持对应的 ioctl 接口。MTK 私有 ioctl（0x89F3 等）需要
  MTK 以太网驱动实现，标准内核可能不支持。

### 3.6 是否影响编译

- 有实际编译（C 代码），使用 `$(INCLUDE_DIR)/kernel.mk`
- 编译依赖内核头文件中的 `linux/ethtool.h`、`linux/mdio.h`、`linux/sockios.h`
- `CFLAGS += -Wall -Werror`（严格编译，警告即错误）
- `.config` 中 `CONFIG_PACKAGE_mii_mgr=y`，已选中

### 3.7 默认配置

- 无配置文件
- 默认 ifname 为 `eth0`（可通过 `-i` 参数修改）
- 默认使用私有 ioctl（`-u` 切换为标准 ioctl）
- 默认非 C45 模式（带 `-d` 参数切换为 C45）

### 3.8 排障时需要查看的文件

- `/usr/sbin/mii_mgr` — 工具本身
- `mii_mgr -g -p [phy] -r [reg]` — 读取 PHY 寄存器
- `mii_mgr -s -p [phy] -r [reg] -v [value]` — 写入 PHY 寄存器
- `mii_mgr_cl45 -g -p [port] -d [dev] -r [reg]` — 读取 C45 寄存器
- 源码 `mii_mgr.h` — ioctl 命令号定义（排障 ioctl 失败时参考）
- `/proc/interrupts` — 确认 eth0 中断是否正常（间接判断 PHY 状态）

### 3.9 值得注意的发现

1. **`-i` 参数有截断 bug**：第 132 行 `strncpy(ifname, optarg, 5)` 只拷贝 5 字节，
   意味着 ifname 最长只有 4 个字符（+ '\0'）。`eth0`（4 字符）刚好可用，但
   `eth10` 等长接口名会被截断。

2. **私有 ioctl 号（0x89F3-0x89FD）**不在标准 Linux 内核中定义，需要 MTK 定制
   的以太网驱动支持。如果使用上游主线驱动，私有 ioctl 会失败，需加 `-u` 使用
   标准 ioctl。

3. **`mdio_phy_id_c45(port, dev)`** 是内核头文件提供的宏，将 port 和 dev 编码为
   一个 phy_id，用于标准 C45 访问。

4. **安装为两个名字但无功能差异**：`mii_mgr_cl45` 和 `mii_mgr` 是同一个二进制，
   C45 模式完全由 `-d` 参数控制。这是历史兼容设计。

---

## 模块 4: regs（内存/PCI 寄存器读写工具）

### 4.1 目录结构

```
package/mtk/applications/regs/
├── Makefile
└── src/
    ├── Makefile          # 编译规则
    └── regs.c            # 主程序源码（170 行，基于 pcimem/devmem2）
```

### 4.2 功能概述

regs 是一个用户空间 C 程序，通过 `/dev/mem` 设备直接 mmap 物理内存地址，
实现对 SoC 寄存器的读/写/修改/转储。功能类似 `devmem2` 但增加了位域修改
和页面转储功能。支持三种操作：

- **d（dump）**：转储指定地址开始的 4096 字节（一页），每行 4 个 32 位字
- **w（write）**：向指定地址写入 32 位值
- **m（modify）**：位域修改，指定起始位和数据长度，读-改-写

### 4.3 提供的文件/工具

| 文件 | 类型 | 说明 |
|---|---|---|
| `/usr/bin/regs` | ELF 二进制 | 物理寄存器读写工具 |

### 4.4 安装路径

- `/usr/bin/regs`

### 4.5 对 MT7988 的影响

- **功能影响**：纯调试工具，用于在运行时直接读写 MT7988 SoC 的硬件寄存器
  （如以太网 MAC、QDMA、HNAT、Switch 等模块的 MMIO 寄存器）。不影响正常运行。
- **安全风险**：通过 `/dev/mem` 直接操作物理内存，可绕过所有内核保护。
  误操作可能导致系统崩溃。
- **编译依赖**：`DEPENDS:=+@KERNEL_DEVMEM`，需要内核开启 `CONFIG_DEVMEM`，
  否则 `/dev/mem` 不可用。

### 4.6 是否影响编译

- 有实际编译（C 代码）
- 依赖内核配置 `KERNEL_DEVMEM`（CONFIG_DEVMEM=y）
- `.config` 中 `# CONFIG_PACKAGE_regs is not set` — **默认未选中**

### 4.7 默认配置

- 无配置文件
- 无 init 脚本
- 默认不安装（需手动在 menuconfig 中选中）

### 4.8 排障时需要查看的文件

- `/usr/bin/regs` — 工具本身（如果安装了）
- `regs d 0x1b100000` — 转储寄存器页面
- `regs w 0x1b100000 0x1234` — 写入寄存器
- `regs m 0x1b100000 0x0 29 3` — 位域修改
- MT7988 datasheet / register manual — 确认寄存器地址和位域定义
- 内核 config 中 `CONFIG_DEVMEM` — 确认 /dev/mem 可用

### 4.9 值得注意的发现

1. **默认未安装**：`CONFIG_PACKAGE_regs is not set`。排障时需要先在
   menuconfig 中选中 `MTK Properties → Applications → regs` 并重新编译固件。

2. **基于 pcimem/devmem2**：源码注释表明基于 Bill Farrow 的 pcimem.c 和
   Jan-Derk Bakker 的 devmem2.c，是经过修改的版本，增加了 `reg_mod_bits()`
   位域修改功能。

3. **`reg_mod_bits()` 有语法瑕疵**：第 83 行 `value |= (data << start_bit) & mask;;`
   末尾有双分号，不影响编译但代码不整洁。

4. **mmap 大小为 `2*MAP_SIZE`**（8192 字节），但 munmap 只释放 `MAP_SIZE`
  （4096 字节），可能有轻微内存泄漏（单次运行，进程退出后自动回收）。

5. **安全提示**：此工具可直接操作物理内存，在生产环境中应谨慎使用。误写
   关键寄存器可能导致硬件不可恢复的故障。

---

## 总结对比

| 维度 | mtk-smp | mtkhqos_util | mii_mgr | regs |
|---|---|---|---|---|
| 类型 | shell 脚本 | shell 脚本 | C 程序 | C 程序 |
| 编译 | 不编译 | 不编译 | 编译 | 编译 |
| .config 选中 | ✅ y | ✅ y（DEFAULT_PACKAGES） | ✅ y | ❌ not set |
| init 脚本 | ✅ START=99 | ✅ START=19 | ❌ | ❌ |
| UCI 配置 | ❌ | ✅ /etc/config/mtkhqos | ❌ | ❌ |
| 对 MT7988 性能影响 | **关键**（IRQ 亲和性） | **关键**（HNAT/QoS） | 无（调试用） | 无（调试用） |
| 对 MT7988 稳定性影响 | 低 | 中（HNAT 可能冲突） | 无 | 高（直接操作硬件） |
| 排障关键路径 | /proc/interrupts | /sys/kernel/debug/hnat/ | PHY 寄存器 | SoC 寄存器 |
