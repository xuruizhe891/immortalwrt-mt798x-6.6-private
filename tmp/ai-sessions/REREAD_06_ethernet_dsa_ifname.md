# REREAD 06：MT7988 Ethernet / DSA 接口名链路精读（ETH 侧 ext_if 注册）

> **日期**：2026-06-22
> **分支 / HEAD**：`tmp/v8.1-work` @ `de5cb6fb`
> **依据**：`docs/05-research/MT7988_Ethernet_DSA_Research.md`（433 行，本次报告自带勘误段，原任务字段写 482 行，实测 433 行）
> **本次精读范围**：
> - 第 2.2 节 TL-7DR7230 v1/v2 端口重命名（行 90–110）
> - 第 4 节 02_network 桥分配（行 193–234）
> - 第 5 节 2.5G PHY 固件加载与补丁（行 235–292）
> - 第 6 节 与 HNAT `ext_if` / `ppd` 的命名关系（行 293–344）
> - 勘误段（行 429–433）
> **用途**：v8.1 阶段编译完成后上设备验证以太网链路的调试储备。
> **互补关系**：
> - REREAD_01 偏 WiFi 侧（`ra*` / `rai*` 到 `wifi_hook_if[]`），并指出 `ext-devices-prefix` 缺 WiFi 前缀。
> - REREAD_02 偏 HNAT debugfs 与表项时序。
> - REREAD_05 偏 PCIe / wbsys（与 ETH 解耦）。
> - **本篇专注 ETH 物理层接口名 到 DSA 重命名 到 02_network 桥分配 到 HNAT ext_if 注册** 全链路。

---

## 1. TL-7DR7230 v1/v2 端口重命名表（来源 第 2.1–2.2 节 + 仓内 DTS 复核）

### 1.1 名字生成链（ETH 侧）

```
mt7988a.dtsi（GSW switch 节点 / mdio / gmac0 / gmac1 / int_2p5g_phy）
    └── mt7988d-tplink-tl-7dr-common.dtsi（设备共享：gmac1 到 int_2p5g_phy okay）
            └── mt7988d-tplink-tl-7dr7230-v1.dts（label 覆盖、openwrt,netdev-name = "wan"、hnat 覆盖）
                    └── mt7988d-tplink-tl-7dr7230-v2.dts（#include v1.dts，仅改 LED GPIO）
                            └── 内核 DSA / driver 注册 net_device
                                    ├── DSA 子接口名 = port.label（lan1/lan2/lan3/lan4）
                                    └── gmac1 通过 openwrt,netdev-name 覆盖默认 ethN 改为 wan
```

> 关键事实：`mt7988d-tplink-tl-7dr7230-v2.dts` 第 7 行 `#include "mt7988d-tplink-tl-7dr7230-v1.dts"`，所以 v2 的端口 label、`openwrt,netdev-name`、`mtketh-wan` 全部继承 v1。v2 只覆盖两个 status LED 的 GPIO，**不动 ETH 端口拓扑**。

### 1.2 完整对照表

| 物理 RJ45 丝印 | switch 物理端口 | 通用 DTSI（`mt7988a.dtsi`）label | v1/v2 覆盖后 label | 内核 net_device 名 | UCI / netifd 名 |
|----------------|-----------------|----------------------------------|--------------------|--------------------|-----------------|
| LAN1           | `port@3`        | `lan3`                           | `lan1`             | `lan1`             | `lan1`          |
| LAN2           | `port@2`        | `lan2`                           | `lan2`             | `lan2`             | `lan2`          |
| LAN3           | `port@1`        | `lan1`                           | `lan3`             | `lan3`             | `lan3`          |
| LAN4           | `port@0`        | `lan0`                           | `lan4`             | `lan4`             | `lan4`          |
| —              | `port@6`（CPU） | —（fixed-link 10G）              | —                  | `eth0`             | DSA master      |
| WAN（2.5G）    | 不经 switch     | —                                | —                  | `wan`（来自 `openwrt,netdev-name = "wan"`） | `wan` |

### 1.3 命名关键点

- `port@0` 的 label 从 `lan0` 改成 `lan4`，`port@1` 的 label 从 `lan1` 改成 `lan3`，`port@2/3` 保持。最终 4 个 LAN 子接口连续为 `lan1`~`lan4`。
- `gmac1` 走内置 2.5G PHY（`int_2p5g_phy = ethernet-phy@15`），DTS 通过 `openwrt,netdev-name = "wan"` 直接把 net_device 名固定为 `wan`，不依赖 udev / rename 脚本。
- DSA master 设备名是 `eth0`（gmac0），HNAT 里默认 `mtketh-ppd` 没在本设备 DTS 显式设置，驱动 `hnat.c:805-810` 回退到 `eth0`，与 DSA master 一致。

---

## 2. 02_network 桥分配逻辑（第 4 节 + 仓内 02_network 第 140–142 行）

### 2.1 设备分支

两个 board.d 路径都有相同 case：
- `target/linux/mediatek/filogic/base-files/etc/board.d/02_network` 行 230–233
- `target/linux/mediatek/filogic_a73/base-files/etc/board.d/02_network` 行 140–143

```sh
tplink,tl-7dr7230-v1|\
tplink,tl-7dr7230-v2)
    ucidef_set_interfaces_lan_wan "lan1 lan2 lan3 lan4" "wan"
    ;;
```

### 2.2 含义

| 角色 | 接口集合 | 网桥 | 硬件路径 |
|------|----------|------|----------|
| LAN  | `lan1 lan2 lan3 lan4` | `br-lan`（netifd 自动建） | DSA switch port@3~@0 → `eth0`（CPU） |
| WAN  | `wan`                 | 单口，不桥（默认 DHCP/PPPoE 客户端） | `gmac1` → `int_2p5g_phy` |

### 2.3 是否使用 bridge-vlan

- 本设备 case **不调用 `ucidef_add_switch`**（那是给 swconfig 用的），DSA 场景下默认不开 bridge-vlan-filtering。
- 默认每个 DSA 子接口直接进 `br-lan`，bridge-vlan filtering 关闭，VLAN 路径走传统 DSA tag 透传。`mt7988-switch` DSA 驱动是否打开 `vlan_filtering`，等到上设备后用 `bridge -d vlan show` 验证。

### 2.4 默认回退（fallback）

```sh
*)
    ucidef_set_interfaces_lan_wan "lan1 lan2 lan3 lan4" wan
    ;;
```

回退与本设备 case 一致，说明即使 `/tmp/sysinfo/board_name` 解析失败（compatible 没匹配上），LAN/WAN 划分仍正确。但 `01_leds`、`mtketh-wan = "wan"` 这些走的是 DTS / 设备专用，回退不影响 HNAT 命名。

### 2.5 与 v8.1 TL-7DR7230 v2 拓扑的对应

- 4×千兆 LAN：进 `br-lan`，作为 LAN AP / 客户端口。
- 1×2.5G WAN：独立 `wan` 设备，给上网 PPPoE / DHCP。
- 拓扑与原厂 ImmortalWrt 完全一致，本仓 v8.1 阶段没动 ETH 拓扑，只动 WiFi 和 PCIe。

---

## 3. 2.5G PHY 固件加载链（第 5 节 + 仓内 Makefile / 补丁复核）

### 3.1 模块与固件包

| 组件 | 路径 | 备注 |
|------|------|------|
| 驱动源码 | `drivers/net/phy/mediatek/mtk-2p5ge.c`（由补丁 `733-11-net-phy-add-driver-for-built-in-2.5G-ethernet-PHY-on.patch` 注入） | C45 PHY 驱动，识别 `MTK_2P5GPHY_ID_MT7988 = 0x00339c11` |
| Kconfig | `CONFIG_MEDIATEK_2P5GE_PHY=m` | 由 `package/mtk/applications/mt798x-2p5g-phy-firmware-internal/Makefile` 中 `KernelPackage/mt798x-2p5g-phy` 启用 |
| 内核模块 | `mtk-2p5ge.ko` | `AUTOLOAD:=$(call AutoLoad,73,mtk-2p5ge)`，启动时由 procd / autoload 加载 |
| 固件包 | `mt798x-2p5g-phy-firmware-internal` | 安装到 `/lib/firmware/mediatek/mt7988/i2p5ge-phy-pmb.bin` |

### 3.2 `CONFIG_WARP_CHIPSET=mt7988` 触发条件

固件包 Makefile `package/mtk/applications/mt798x-2p5g-phy-firmware-internal/Makefile`（行 41–47）：

```make
if   [ "$(CONFIG_WARP_CHIPSET)" = "mt7987" ]; then
    ... mt7987/i2p5ge-phy-pmb.bin + DSPBitTb.bin
elif [ "$(CONFIG_WARP_CHIPSET)" = "mt7988" ]; then
    $(INSTALL_DIR) $(1)/lib/firmware/mediatek/mt7988
    cp ./files/mt7988/i2p5ge-phy-pmb.bin $(1)/lib/firmware/mediatek/mt7988/
fi
```

- 本仓 `.config` 第 5952 行 `CONFIG_WARP_CHIPSET="mt7988"`，因此 mt7988 分支命中。
- 固件源文件位于 `package/mtk/applications/mt798x-2p5g-phy-firmware-internal/files/mt7988/i2p5ge-phy-pmb.bin`，安装为 `/lib/firmware/mediatek/mt7988/i2p5ge-phy-pmb.bin`，大小固定 `0x20000`（128 KiB）。
- `CONFIG_WARP_CHIPSET` 同时控制 `mt_wifi7` warp_driver 编译路径（`package/mtk/drivers/mt_wifi7/src/warp_driver/warp/Makefile` 行 108 mt7988 分支）。**即 WiFi WED warp 编译目标和 2.5G PHY 固件包共享同一开关**，二者必须同步为 `mt7988`。

### 3.3 加载时序

1. 内核启动 到 DSA / mtk_eth_soc 探测 到 解析 `mt7988a.dtsi` 的 `mdio { int_2p5g_phy: ethernet-phy@15 { compatible="ethernet-phy-ieee802.3-c45"; reg=<15>; } }`。
2. procd 触发 `AutoLoad 73 mtk-2p5ge`，`mtk-2p5ge.ko` 注册 PHY 驱动并被 `int_2p5g_phy` 节点绑定（match 通过 `MTK_2P5GPHY_ID_MT7988`）。
3. PHY probe 到 `request_firmware("mediatek/mt7988/i2p5ge-phy-pmb.bin")`。
4. 若 PHY MD32 MCU 已运行（`MD32_EN` 置位），先复位；通过 `phy_write_mmd()` 写 magic 安全暂停 MCU。
5. 把固件按 4 字节流式写入 `0x0f100000`（PMB 区域），写完清零再置位 `MD32_EN` 启动 MCU。
6. `usleep_range(7000, 8000)` 等待 MCU 稳定，再配置 LED / downshift / link-up fix。
7. `gmac1` mac@1 走 `phy = <&int_2p5g_phy>`，由 phylink 完成 link training（speeds: 10/100/1000/2500，不支持 100 HDX）。

### 3.4 与 mt7988a.dtsi mdio 节点的关系

- `int_2p5g_phy` 在通用 DTSI 中以 c45 PHY 形式存在于 `mdio` 子节点，`phy-mode = "internal"`，意为不走外部 MDIO 总线，PHY 寄存器通过 SoC 内部 pbus 访问。
- TL-7DR7230 v2（实际来自 v1.dts）只在 `&gmac1` 节点上加 `phy = <&int_2p5g_phy>` + MAC nvmem + `openwrt,netdev-name = "wan"`，没动 mdio 子节点本身。
- `&i2p5gbe_led0 { function = LED_FUNCTION_WAN; };` 在 v1.dts 末尾，把 WAN 口前面板 LED 绑定为 WAN function。

---

## 4. 2.5G PHY 相关补丁清单（patches-6.6 复核）

### 4.1 核心驱动补丁（启动 mt7988 2.5G PHY 必需）

| 补丁 | 作用 |
|------|------|
| `733-01..09-net-phy-mediatek-*.patch` | MediaTek PHY 驱动框架重构（lib / LED helper / token-ring helper / mt7530-mt7531 ID 等），mt7988 c45 驱动建立在这些基础设施之上 |
| `733-11-net-phy-add-driver-for-built-in-2.5G-ethernet-PHY-on.patch` | **新增 `drivers/net/phy/mediatek/mtk-2p5ge.c`**：定义 `MTK_2P5GPHY_ID_MT7988 = 0x00339c11`、固件路径 `mediatek/mt7988/i2p5ge-phy-pmb.bin`、PMB 基址 `0x0f100000`、MD32_EN 寄存器 `0x0f0f0018` |

### 4.2 backport 类补丁（提升 c45 / EEE / forced-speed 支持）

`999-1700..1723` 共 24 个补丁全部带 `2p5g` 关键字，覆盖：
- **EEE backport**（`1700..1716, 1721..1722`）：从 v6.8/v6.9/v6.12/v6.13/v6.14 backport EEE linkmode bitmap、`phy_advertise_eee_all`、`genphy_c45_ethtool_set_eee`、`eeecfg_mac_can_tx_lpi` 等，让 2.5G PHY 在 6.6 内核上具备完整 EEE 协商能力。
- **c45 PHY backport**（`1717..1720`）：`phy_check_link_status` 简化、自动协商时 supported list 检查、`SIOCGMIIREG` 读错误处理、`genphy_c45_an_config_eee_aneg` 修复。
- **SFP / 2500base-X 适配**（`1723`）：允许 SFP 用 2500base-X 代替 2500base-T 模块。

### 4.3 i2p5g 相关附加（mt7987 / 通用）

- `999-2760-net-phy-mediatek-add-i2p5g-support-for-mt7987.patch`：给 mt7987 加 i2p5g 支持，本设备（mt7988）不依赖，但同代码路径。
- `999-2776-net-phy-mediatek-2p5ge-add-sysfs-support-and-fix-led.patch`：mt7988 2.5G PHY 加 sysfs 接口 + LED bug 修复，影响 `/sys/class/net/wan/...` 的 PHY 调试入口。

### 4.4 与 HNAT / DSA 间接相关

- `9991-dsa-hnat.patch`：在 `mt7988a.dtsi` 注入 `hnat@15000000` 节点（含 `mtketh-wan = "eth1"` 默认值、`ext-devices-prefix = "usb","wwan","rmnet","eth3","eth4","phy"`）。本设备通过 `mt7988d-tplink-tl-7dr7230-v1.dts:&hnat { mtketh-wan = "wan"; };` 覆盖默认。
- `9992-dsa-exthnat-fix.patch`：DSA + HNAT 兼容修复（也含一段 pcie clock 修订，与 ETH 关系较弱）。
- `9996-ext-hnat.patch`、`99999-hnat-extdevice-fix-fdberr.patch`：外部设备 HNAT 兼容修复（与 WiFi ext_if 路径相关，REREAD_01 已覆盖）。

---

## 5. HNAT `ext_if` / `ppd` 命名关系（第 6 节 + `hnat.h:1169-1186` + `hnat.c:805-810,886` 复核）

### 5.1 HNAT DTS 字段最终生效值（TL-7DR7230 v2）

| 字段 | 通用 DTSI 默认（9991-dsa-hnat.patch） | TL-7DR7230 v2 覆盖（来自 v1.dts） | 驱动用途 |
|------|---------------------------------------|------------------------------------|----------|
| `mtketh-wan`         | `"eth1"`              | `"wan"`           | `IS_WAN(dev)` 前缀匹配（`strncmp(dev->name, hnat_priv->wan, strlen(hnat_priv->wan))`） |
| `mtketh-lan`         | `"lan"`               | （未覆盖，沿用 `"lan"`） | `IS_LAN(dev)` 前缀匹配，覆盖 `lan1/lan2/lan3/lan4` 全部 4 个 DSA 子接口 |
| `mtketh-lan2`        | `"eth2"`              | （未覆盖） | 第二 LAN（本设备未使用） |
| `mtketh-max-gmac`    | `<3>`                 | （未覆盖） | 物理 GMAC 数量上限 |
| `mtketh-ppe-num`     | `<3>`                 | （未覆盖） | PPE 实例数（NETSYS V3 三个 PPE） |
| `mtketh-ppd`         | （未设置）             | （未设置） | `hnat.c:805-810` 未设置时回退为 `"eth0"`，与 DSA master 一致；`IS_PPD(dev)` 用 `strncmp(...,4)` 前缀匹配 |
| `ext-devices-prefix` | `"usb","wwan","rmnet","eth3","eth4","phy"` | （未覆盖） | `hnat.c:886` `of_find_property(np, "ext-devices-prefix", ...)`，存入 `hnat_priv->ext_if_prefix[]` |

### 5.2 ext_if[] / wifi_hook_if[] 数组（`hnat.h:965-966`）

```c
struct net_device *wifi_hook_if[MAX_IF_NUM];      /* WiFi 侧动态注册：ra0/rai0/... */
struct extdev_entry *ext_if[MAX_EXT_DEVS];        /* 任意外部设备：USB/WWAN/PHY/eth3/eth4 */
```

- `ext_if[]` 由 `hnat.c:878 ext_if_add()` 在 netdev NOTIFY 中按 `ext_if_prefix[]` 前缀命中后注册。
- `wifi_hook_if[]` 由 mt_wifi / mt_wifi7 在 WLAN_HOOK_SYS_UP 后调用 `ppe_dev_register_hook()` 注册（REREAD_01 第 1.1 节已经描述完整链）。

### 5.3 ETH 侧设备分类（IS_* 宏，`hnat.h:1171-1186`）

| 设备名 | 命中宏 | 路径 |
|--------|--------|------|
| `wan`         | `IS_WAN`（前缀 `"wan"`，长度 3） | 直接走 HNAT WAN 端口（gmac1） |
| `lan1/2/3/4`  | `IS_LAN`（前缀 `"lan"`，长度 3） | DSA 子接口，进 `br-lan` 后由 `IS_BR` 间接命中 |
| `br-lan`      | `IS_BR`（前缀 `"br"`，长度 2） | bridge 路径，slave 是 `lan1..4` |
| `eth0`        | `IS_PPD`（前缀 `"eth0"`，长度 4，因 `mtketh-ppd` 回退） | DSA master / PPE 默认设备 |
| `eth1/eth2`   | `IS_WAN`/`IS_LAN2`（默认 DTSI 值） | 本设备已覆盖 `mtketh-wan="wan"`，所以 `eth1` 不会被认为是 WAN |
| `ra*/rai*/rax*` | `IS_WHNAT`（通过 `wifi_hook_if[]` 命中） | WiFi 侧（REREAD_01） |
| USB/WWAN/eth3/eth4 | `IS_EXT`（通过 `ext_if_prefix[]` 命中） | 外部设备路径 |

### 5.4 与 REREAD_01 的对照

- **WiFi 侧**（REREAD_01）：`l1profile.dat 到 mtwifi.sh 到 ra0/rai0 到 cmm_cfg.c::set_hnat_register() 到 ppe_dev_register_hook 到 wifi_hook_if[]`。
- **ETH 侧**（本篇）：`mt7988a.dtsi switch ports 到 设备 DTS label 覆盖 到 DSA 子接口名 到 02_network ucidef_set_interfaces_lan_wan 到 IS_WAN/IS_LAN 前缀匹配 到 不进 ext_if[]，走 HNAT 主路径`。
- **关键差异**：ETH 侧不需要注册到 `ext_if[]`，因为 `lan*/wan` 由 `IS_WAN`/`IS_LAN` 前缀直接命中；WiFi 侧 `ra*` 不在 `ext_if_prefix[]`（REREAD_01 已指出此缺口），靠 mt_wifi 主动 `ppe_dev_register_hook()` 注册到 `wifi_hook_if[]`。

---

## 6. 接口名错位的连锁影响

### 6.1 场景 A：DSA port label 写错（例如忘了覆盖 `&gsw_port0`）

- 通用 DTSI label 是 `lan0/lan1/lan2/lan3`，覆盖失败后 4 个 LAN 子接口仍叫 `lan0..lan3`。
- 02_network 写的是 `"lan1 lan2 lan3 lan4"`，`lan4` 不存在导致 `br-lan` 只能加进 3 个 slave；`lan0` 不在 LAN 桥成员里导致 物理 LAN4 口（port@0）变成游离设备，无 IP 配置，可以 UP 但不通。
- 影响 HNAT：`IS_LAN(lan0)` 仍命中（前缀 `lan`），但 `br-lan` 成员不全，桥外 `lan0` 流量走 CPU 不加速。
- 影响 WED offload：WED 对接 DSA master `eth0`，DSA 子接口名错位不影响 WED 链路本身，但 `br-lan` slave 错位会让上层 NAT 流找不到对应硬件流。

### 6.2 场景 B：`02_network` 重命名失败（compatible 没命中、回退分支也错）

- `mediatek_get_switch_type` 在 DSA 场景下返回 `sw_is_dsa`；`mediatek,mt7988*` 通配回退给 `lan0 lan1 lan2 lan3 eth2`+`eth1`，**与 v8.1 设备实际命名不一致**。
- 结果：`br-lan` 加入 `lan0..lan3` 但实际接口是 `lan1..lan4`导致 桥成员匹配失败；WAN 设为 `eth1` 但实际 WAN 设备名是 `wan`导致 DHCP/PPPoE 配置不到正确网卡。
- HNAT：DTS 已显式 `mtketh-wan = "wan"`，但 UCI 把 WAN 配到 `eth1`，二者错位导致 上层 firewall / netifd 看到 `eth1` 上没流量，`wan` 上没配置，全部走 CPU。
- 修复：确保 `/tmp/sysinfo/board_name` 输出 `tplink,tl-7dr7230-v2`（DTS compatible 已正确写入）。

### 6.3 场景 C：DTS `&hnat { mtketh-wan = ?; }` 写错

- 若没覆盖（用默认 `eth1`）：`IS_WAN(wan)` = false，`IS_WAN(eth1)` = true 但 `eth1` 在本设备根本不存在导致 所有 WAN 上行流量不进 PPE BIND，CPU 占用上升，2.5G WAN 速度上不去。
- 若写成 `"wa"`（误打字）：`IS_WAN` 前缀变 2 字符，会误命中 `wan` 也会误命中 `wakeup`、`watchdog` 等（虚拟设备），引起 PPE 表项错配。
- 修复：本仓 v1.dts 第 57 行 `mtketh-wan = "wan";` 已正确，v2.dts 继承，无需改动。

### 6.4 场景 D：bridge-vlan 启用与否的影响

- 本仓默认不开 `vlan_filtering`，所有 `lan1..lan4` 走透传。
- 若手动启用 bridge-vlan，需要 mt7988-switch DSA 驱动支持 VLAN tagged 端口；HNAT `IS_LAN` 仍按前缀命中，但 PPE 表项需要带 VLAN tag，`mtkhnat-add-support-for-virtual-interface-a` 这类补丁负责处理 VLAN/PPPoE。

### 6.5 场景 E：2.5G PHY 固件缺失或 `CONFIG_WARP_CHIPSET` 错

- 若 `CONFIG_WARP_CHIPSET=mt7987`：固件包安装 `mt7987/i2p5ge-phy-pmb.bin`，路径不对，`mt7988` 设备 `request_firmware()` 找不到导致 WAN PHY MCU 不启动，`wan` 设备永远 link down 或只能 1G。
- 若固件大小 ≠ `0x20000`：驱动 `mtk-2p5ge.c` 会拒绝加载，dmesg 报错。
- 若 `mtk-2p5ge.ko` 没 AUTOLOAD（procd 配置错）：PHY 设备探测失败，`wan` net_device 不创建导致 UCI 配 WAN 时报 `Interface 'wan' does not exist`。

---

## 7. v8.1 实机首跑 ETH 接口名验证步骤（3–5 步快速判定）

```sh
# Step 1：确认所有 ETH net_device 全部存在，名字与预期一致
ls /sys/class/net | grep -E '^(eth0|lan[1-4]|wan|br-lan)$'
# 预期输出（顺序无关）：eth0 lan1 lan2 lan3 lan4 wan br-lan
# 失败：缺 lan4 / 出现 lan0导致 DSA label 覆盖失败（场景 A）；缺 wan / 出现 eth1导致 openwrt,netdev-name 失效（场景 C）

# Step 2：确认 br-lan 成员就是 lan1..lan4
bridge link show | awk '/master br-lan/ {print $2}' | sort
# 预期：lan1 lan2 lan3 lan4
# 失败：成员不全导致 02_network 重命名失败（场景 B）

# Step 3：确认 WAN 物理层用的是 2.5G PHY + 固件已加载
ethtool wan | grep -E 'Speed|Link'
ls -l /lib/firmware/mediatek/mt7988/i2p5ge-phy-pmb.bin
dmesg | grep -iE '2p5ge|mtk-2p5ge|i2p5ge'
# 预期：link up 后可见 1000/2500，固件文件 0x20000 字节，dmesg 有 "loaded PMB firmware" 类日志
# 失败：固件缺失或 CONFIG_WARP_CHIPSET 错（场景 E）

# Step 4：确认 HNAT 看到的 WAN/LAN/PPD 命名与设备一致
dmesg | grep -iE 'hnat.*(wan|lan|ppd|ext device prefix)'
# 预期出现：
#   "wan = wan"  (来自 hnat.c:809 dev_info "wan = %s\n")
#   "lan = lan"
#   "ppd = eth0"
#   "ext device prefix = usb / wwan / rmnet / eth3 / eth4 / phy"
# 失败：wan = eth1导致 DTS 覆盖没生效（场景 C）

# Step 5（可选）：跑一条 NAT 流后看 PPE 表项是否绑定到 wan + lanX
# 先制造 LAN 客户端 到 公网的 TCP 流，然后：
cat /sys/kernel/debug/hnat/hnat_entry | grep -i bind | head
# 预期：能看到 BIND 状态、in: lanX out: wan（或反向）
# 失败：BIND 出不来或都是 UNBIND导致 端口命名 / PPE 注册不正确，回到 Step 4
```

---

## 8. 勘误记录是否已实现（第 429–433 行扫描）

报告自带一条勘误（2026-06-15）：

| 时间 | 位置 | 修正内容 | 状态 |
|------|------|----------|------|
| 2026-06-15 | 第 6.2 节 | `mtketh-lan` 一行修正为匹配 DSA LAN 子接口 `lan1`~`lan4`，**不直接匹配 `br-lan`**（`br-lan` 由 `IS_BR` 处理） | **已实现**：本仓 `hnat.h:1175-1180` `IS_LAN` 用 `LAN_DEV_NAME`（即 `hnat_priv->lan = "lan"`）前缀匹配，`IS_BR` 用 `"br"` 前缀独立匹配；二者不重叠。报告描述与代码一致。 |

报告第 10 节「待进一步研究」6 个项的 v8.1 状态：

| # | 待研究项 | v8.1 状态 |
|---|----------|-----------|
| 1 | `mt7988-switch` DSA VLAN/PVID 默认配置 | **未实现**，本仓没开 bridge-vlan-filtering，DSA 驱动行为待上设备实测 |
| 2 | `i2p5ge-phy-pmb.bin` tailer/版本格式 | **未实现**，固件包没附带 metadata，加载是否完整只能靠 dmesg + 链路 up 判断 |
| 3 | HNAT `ppd_dev` 在 DSA 场景下的选择逻辑 | **部分实现**：`hnat.c:805-810` 验证 `mtketh-ppd` 未设置时回退 `"eth0"`，本设备未显式设置，命中回退路径 |
| 4 | `gmac1` 同时引用 `sgmiipcs1` + `usxgmiisys1` 用途 | **未实现**，10G/5G 速率回退情况待实测 |
| 5 | 内置 GSW PHY EEE 配置对时延的影响 | **未实现**，EEE backport 补丁已就位（999-1700..1722），具体 EEE 行为待 ethtool 验证 |
| 6 | `mediatek_get_switch_type()` 对 mt7988-switch 的检测逻辑 | **部分实现**：02_network 行 154 `mediatek,mt7988*` 分支已用 `mediatek_get_switch_type()` 区分 dsa / swconfig，回退路径正确 |

> 结论：报告原结构与本仓代码一致，无新发现错误；待研究的 6 项中只有第 3、第 6 项在 v8.1 已能通过代码验证，其余 4 项需上设备实测。

---

## 9. 与既有 REREAD 文档的差异点

| 维度 | REREAD_01 | REREAD_02 | REREAD_05 | **REREAD_06（本篇）** |
|------|-----------|-----------|-----------|-----------------------|
| 主题 | WiFi 接口名生成链 + 调试命令 | HNAT debugfs / 表项时序 / DTS 字段 | PCIe PERST + Coherent DMA + wbsys 禁用 | **ETH 接口名生成链 + DSA 重命名 + 02_network + HNAT ext_if/IS_LAN/IS_WAN/IS_PPD** |
| 接口集合 | `ra0/rai0/rax0` 等 WiFi VIF | 所有 HNAT 表项 | PCIe 设备节点（不涉及 net_device） | `lan1..lan4`、`wan`、`br-lan`、`eth0`、`int_2p5g_phy` |
| 注册路径 | `ppe_dev_register_hook → wifi_hook_if[]` | 不涉及注册细节，偏 debugfs 输出 | 不涉及 HNAT | **直接走 `IS_WAN/IS_LAN/IS_BR/IS_PPD` 前缀匹配，不进 `ext_if[]`** |
| DTS 关键字 | `l1profile.dat` 不在 DTS | `mtketh-*` 全字段 | `pcie*` 节点、`dma-coherent`、`mediatek,cci-control` | `&gsw_port0..3 { label = ... }`、`&gmac1 { openwrt,netdev-name = "wan"; phy = <&int_2p5g_phy> }`、`&hnat { mtketh-wan = "wan" }` |
| 固件 | mt7992 WiFi 固件 | — | — | `mediatek/mt7988/i2p5ge-phy-pmb.bin`，由 `CONFIG_WARP_CHIPSET=mt7988` 控制 |
| 验证方法 | `iw dev`、`l1util get`、HNAT debugfs | HNAT debugfs / 表项命令 | `lspci`、dmesg PCIe 关键日志 | **`ls /sys/class/net`、`bridge link show`、`ethtool wan`、dmesg HNAT 行** |

REREAD_01 已识别「`ext-devices-prefix` 没有 WiFi 前缀」是因为 WiFi 走 `wifi_hook_if[]` 注册；本篇补充：**ETH 侧 `lan*/wan/eth0` 也不走 `ext_if[]`，而是走 `IS_*` 宏前缀匹配**。`ext_if[]`/`ext_if_prefix[]` 的设计目标主要是 USB 网卡 / WWAN modem / 第三个以太网（`eth3/eth4`）/ 通用 `phy` 这种非主路径设备。

---

## 10. 摘要（≤ 10 行）

1. v8.1 TL-7DR7230 v2 ETH 拓扑：4×1G LAN 通过 DSA `mt7988-switch` 到 `eth0`，1×2.5G WAN 通过 `gmac1 + int_2p5g_phy` 命名 `wan`。
2. DSA label 覆盖把通用 DTSI `lan0/lan1` 重命名为 `lan4/lan3`，最终 4 个子接口连续为 `lan1..lan4`。
3. `02_network` 用 `ucidef_set_interfaces_lan_wan "lan1 lan2 lan3 lan4" "wan"`，与 DTS label 严格保持一致。
4. WAN 走 `openwrt,netdev-name = "wan"` 强制命名，不依赖 udev rename。
5. 2.5G PHY 固件由 `mt798x-2p5g-phy-firmware-internal` 提供，`CONFIG_WARP_CHIPSET=mt7988` 触发安装到 `/lib/firmware/mediatek/mt7988/i2p5ge-phy-pmb.bin`；驱动 `mtk-2p5ge.ko` AUTOLOAD 73。
6. HNAT `mtketh-wan = "wan"`（v1.dts 覆盖默认 `"eth1"`），`mtketh-lan = "lan"`（默认沿用），`mtketh-ppd` 未设置回退 `"eth0"`。
7. ETH 侧不走 `ext_if[]`，而是走 `IS_WAN/IS_LAN/IS_BR/IS_PPD` 前缀匹配；`ext_if[]` 是 USB/WWAN/eth3/eth4/phy 通用入口。
8. 接口名错位的连锁影响：DSA label 错导致 `lan4` 不存在；02_network 回退到 `mediatek,mt7988*` 通配导致 全部命名错位；DTS `mtketh-wan` 错导致 HNAT 不识别 WAN。
9. 上设备 5 步验证：`/sys/class/net` 名字、`bridge link show` 桥成员、`ethtool wan` 速率、`dmesg` HNAT 命名行、`hnat_entry` BIND 状态。
10. 报告勘误已实现；待研究 6 项中 2 项可代码验证，4 项需实测。
