# TL-7DR7230 DTS 完整精读

> 日期：2026-06-23
> 来源：代码阅读计划-24模块总览 第一层 1.1
> 文件：
> - `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v2.dts`（20 行，v2 专用）
> - `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr-common.dtsi`（345 行，v1/v2 共享）
> - `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v1.dts`（62 行，v1 专用）
> - `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-rev1.0-sp2.dts`（431 行，SP2 独立版）
> - `target/linux/mediatek/files-6.6/arch/arm64/boot/dts/mediatek/mt7988a.dtsi`（1752 行，基线 dtsi）
> - `target/linux/mediatek/patches-6.6/9993.patch`（333 行，WED/wbsys 补丁）
> - `target/linux/mediatek/image/filogic_a73.mk`（镜像构建定义）

## 1. 文件结构概览

### 1.1 包含关系

```
mt7988a.dtsi  (files-6.6, MediaTek 官方基线 SoC dtsi, 1752 行)
  │
  ├── mt7988d-tplink-tl-7dr7230-rev1.0-sp2.dts  (独立完整 DTS, 直接 #include mt7988a.dtsi)
  │
  └── mt7988d-tplink-tl-7dr-common.dtsi  (v1/v2 共享, #include mt7988a.dtsi)
        │
        ├── mt7988d-tplink-tl-7dr7230-v1.dts  (#include common.dtsi)
        │     │
        │     └── mt7988d-tplink-tl-7dr7230-v2.dts  (#include v1.dts, 覆盖 LED GPIO)
        │
        └── (v1.dts 可被其他设备复用, 如 tl-7dr7250-v1)
```

### 1.2 各文件职责

| 文件 | 职责 |
|---|---|
| `mt7988a.dtsi` | MT7988A SoC 基线：CPU/CCI/时钟/pinctrl/UART/SPI/I2C/PCIe/USB/ethernet/switch/WED/thermal 等 |
| `mt7988d-tplink-tl-7dr-common.dtsi` | v1/v2 共享配置：内存、按键、LED、以太网、PCIe/WiFi、SPI NAND 分区、I2C/RT5190A、thermal cooling、wbsys disable |
| `mt7988d-tplink-tl-7dr7230-v1.dts` | v1 专用：model/compatible、gmac1 为 WAN 口、4 个 GSW LAN 口、hnat wan 指定 |
| `mt7988d-tplink-tl-7dr7230-v2.dts` | v2 专用：model/compatible、覆盖两个 LED 的 GPIO 引脚和活跃电平 |
| `mt7988d-tplink-tl-7dr7230-rev1.0-sp2.dts` | 早期原型板：独立完整 DTS，不依赖 common.dtsi；有额外 gmac2 + Airoha PHY、bootargs、NMBM 风格 rootdisk |

### 1.3 编译产物（来自 filogic_a73.mk）

| 设备 | DTS | BL2 类型 | BL31-U-Boot |
|---|---|---|---|
| v1 | `mt7988d-tplink-tl-7dr7230-v1` | `spim-nand-ddr4` | `tplink_tl-7dr7230-v1` |
| v2 | `mt7988d-tplink-tl-7dr7230-v2` | `spim-nand-ddr3` | `tplink_tl-7dr7230-v2` |
| rev1.0-sp2 | `mt7988d-tplink-tl-7dr7230-rev1.0-sp2` | （无 ARTIFACTS preloader/fip） | 额外含 `kmod-phy-airoha-en8811h airoha-en8811h-firmware` |

**关键发现：v1 用 DDR4，v2 用 DDR3**——这是 v1/v2 最根本的硬件差异，体现在 BL2 preloader 类型不同。

---

## 2. 完整 pinmux/GPIO/LED/按键定义

### 2.1 按键（gpio-keys）

两个版本共用相同按键定义（common.dtsi 第 38-54 行）：

| 按键 label | linux,code | GPIO 引脚 | 活跃电平 | pinctrl |
|---|---|---|---|---|
| `mesh` | `BTN_9` | `pio 14` | `GPIO_ACTIVE_LOW` | `button_pins` |
| `reset` | `KEY_RESTART` | `pio 13` | `GPIO_ACTIVE_LOW` | `button_pins` |

`button_pins` 定义（common.dtsi 第 240-243 行）：
```dts
button_pins: button-pins {
    pins = "GPIO_WPS", "GPIO_RESET";
    mediatek,pull-down-adv = <0>;
};
```
- `GPIO_WPS` → mesh 按键
- `GPIO_RESET` → reset 按键
- pull-down-adv = 0 表示禁用下拉

### 2.2 LED（gpio-leds）

#### v1 / common.dtsi 默认值（第 56-70 行）

| LED 标签 | 颜色 | 功能 | GPIO 引脚 | 活跃电平 |
|---|---|---|---|---|
| `led_status_red` (led-0) | RED | STATUS | `pio 53` | `GPIO_ACTIVE_HIGH` |
| `led_status_green` (led-1) | GREEN | STATUS | `pio 54` | `GPIO_ACTIVE_HIGH` |

#### v2 覆盖（v2.dts 第 14-19 行）

| LED 标签 | GPIO 引脚 | 活跃电平 | 与 v1 差异 |
|---|---|---|---|
| `led_status_green` | `pio 54` | **`GPIO_ACTIVE_LOW`** | 电平反转 |
| `led_status_red` | `pio 28` | **`GPIO_ACTIVE_LOW`** | 引脚从 53→28，电平反转 |

**v2 关键差异：红色 LED 从 GPIO 53 改到 GPIO 28，且两个 LED 的活跃电平都从 HIGH 改为 LOW。** 这意味着 v2 的 LED 硬件电路做了改动（可能是灌电流驱动改为拉电流驱动，或换了 GPIO 控制器引脚）。

#### LED aliases（common.dtsi 第 16-21 行）

| alias | 指向 | 含义 |
|---|---|---|
| `led-boot` | `led_status_red` | 启动时红色 |
| `led-failsafe` | `led_status_red` | failsafe 模式红色 |
| `led-running` | `led_status_green` | 正常运行绿色 |
| `led-upgrade` | `led_status_green` | 升级时绿色 |

### 2.3 GSW PHY LED（千兆交换口 LED）

#### v1（v1.dts 第 20-38 行 + common.dtsi 第 118-136 行）

| PHY | pinctrl | LED | 颜色 | 状态 |
|---|---|---|---|---|
| `gsw_phy0` | `gbe0_led0_pins` | `gsw_phy0_led0` | GREEN | okay |
| `gsw_phy1` | `gbe1_led0_pins` | `gsw_phy1_led0` | GREEN | okay |
| `gsw_phy2` | `gbe2_led0_pins` | `gsw_phy2_led0` | GREEN | okay |
| `gsw_phy3` | `gbe3_led0_pins` | `gsw_phy3_led0` | GREEN | okay |

#### v2（继承 common.dtsi，只有 phy0 和 phy1）

| PHY | pinctrl | LED | 颜色 | 状态 |
|---|---|---|---|---|
| `gsw_phy0` | `gbe0_led0_pins` | `gsw_phy0_led0` | GREEN | okay |
| `gsw_phy1` | `gbe1_led0_pins` | `gsw_phy1_led0` | GREEN | okay |
| `gsw_phy2` | — | — | — | 未配置 |
| `gsw_phy3` | — | — | — | 未配置 |

### 2.4 2.5G PHY LED（common.dtsi 第 196-204 行）

| 对象 | pinctrl | LED | 颜色 | 状态 |
|---|---|---|---|---|
| `int_2p5g_phy` | `i2p5gbe_led0_pins` | `i2p5gbe_led0` | GREEN | okay |

v1 额外将 `i2p5gbe_led0` 的 function 设为 `LED_FUNCTION_WAN`（v1.dts 第 60-61 行），因为 2.5G 口在 v1 做 WAN。

### 2.5 PCIe reset GPIO

| 引脚 | 功能 | 活跃电平 |
|---|---|---|
| `pio 7` | PCIe0 reset | `GPIO_ACTIVE_LOW` |

### 2.6 pinctrl 定义汇总（来自 mt7988a.dtsi）

| pinctrl 名称 | function | groups | 用途 |
|---|---|---|---|
| `mdio0_pins` | eth | `mdc_mdio0` | MDIO 总线 |
| `i2c0_pins` | i2c | `i2c0_1` | I2C0 总线 |
| `spi0_flash_pins` | spi | `spi0`, `spi0_wp_hold` | SPI NAND 闪存 |
| `gbe0_led0_pins` | led | `gbe0_led0` | GSW PHY0 LED |
| `gbe1_led0_pins` | led | `gbe1_led0` | GSW PHY1 LED |
| `gbe2_led0_pins` | led | `gbe2_led0` | GSW PHY2 LED |
| `gbe3_led0_pins` | led | `gbe3_led0` | GSW PHY3 LED |
| `i2p5gbe_led0_pins` | led | `2p5gbe_led0` | 2.5G PHY LED |
| `pcie0_1_pins` | pcie | `pcie_2l_0_pereset`, `pcie_clk_req_n0_0` | PCIe0 reset + clk req（设备自定义，非 dtsi 默认） |
| `button_pins` | — | `GPIO_WPS`, `GPIO_RESET` | 按键 |

注意：`pcie0_1_pins` 是设备 DTS 自定义的（common.dtsi 第 245-250 行 / rev1.0-sp2 第 319-324 行），比 dtsi 中的 `pcie0_pins` 少了 `pcie_wake_n0_0` 组。

### 2.7 rev1.0-sp2 额外 GPIO

| 引脚 | 功能 | 活跃电平 | 说明 |
|---|---|---|---|
| `pio 66` | Airoha EN8811H PHY reset | `GPIO_ACTIVE_LOW` | gmac2 外接 2.5G PHY 的复位引脚 |

---

## 3. NAND/NMBM 分区布局

### 3.1 v1/v2 分区（common.dtsi，SPI NAND）

SPI NAND 挂在 `spi0` 上，`spi-max-frequency = 52000000`，4-bit 总线宽度。

| 分区 | label | offset | size | 属性 | 说明 |
|---|---|---|---|---|---|
| 0 | `bl2` | `0x000000` | `0x100000` (1 MB) | read-only | ATF BL2 preloader |
| 1 | `u-boot-env` | `0x100000` | `0x080000` (512 KB) | read-only | U-Boot 环境变量 |
| 2 | `factory` | `0x180000` | `0x400000` (4 MB) | read-only | 出厂校准数据（EEPROM + MAC） |
| 3 | `fip` | `0x580000` | `0x200000` (2 MB) | read-only | BL31 + U-Boot FIP 镜像 |
| 4 | `ubi` | `0x780000` | `0x7080000` (112.5 MB) | linux,ubi | UBI 卷（含 rootdisk） |

**总 NAND 容量：约 128 MB**（0x780000 + 0x7080000 = 0x7800000 = 120 MB，但 bl2 从 0 开始，总范围 0x0 ~ 0x7800000 = 120 MB）。

UBI 卷定义：
```dts
volumes {
    ubi_rootdisk: ubi-volume-fit {
        volname = "fit";
    };
};
```
- rootdisk 类型为 `ubi-volume-fit`，volname = "fit"，即 FIT 格式内核镜像

### 3.2 factory 分区 nvmem-layout（v1/v2）

| nvmem cell | offset (相对 factory) | size | compatible | 说明 |
|---|---|---|---|---|
| `eeprom_factory_0` | `0x0` | `0x10000` (64 KB) | — | WiFi EEPROM 数据 |
| `macaddr_factory_1e001c` | `0x1e001c` | `0x6` | `mac-base` | 基础 MAC 地址 |

`mac-base` compatible 表示这是一个 MAC 地址基础 cell，可通过 `#nvmem-cell-cells = <1>` 传入索引参数来派生不同 MAC。

MAC 地址使用方式：
- `gmac0`: `macaddr_factory_1e001c 0` → 基础 MAC（LAN）
- WiFi `band@0`: `macaddr_factory_1e001c 0` → 与 gmac0 相同
- WiFi `band@1`: `macaddr_factory_1e001c 1` → 基础 MAC + 1
- v1 `gmac1` (WAN): `macaddr_factory_1e001c 1` → 基础 MAC + 1

### 3.3 rev1.0-sp2 分区（差异部分）

分区布局与 v1/v2 相同，但 nvmem-layout 不同：

| nvmem cell | offset | size | compatible | 说明 |
|---|---|---|---|---|
| `eeprom_factory_0` | `0x0` | **`0x1e00`** (7680 B) | — | 比 v1/v2 的 64 KB 小得多 |
| `macaddr_factory_4` | `0x4` | `0x6` | `mac-base` | MAC 地址 1 |
| `macaddr_factory_a` | `0xa` | `0x6` | `mac-base` | MAC 地址 2 |
| `macaddr_factory_1e001c` | `0x1e001c` | `0x6` | `mac-base` | MAC 地址 3 |

rev1.0-sp2 的 WiFi band@0 使用 `macaddr_factory_4 0`，band@1 使用 `macaddr_factory_a 0`（有 FIXME 注释说 "this does not work"）。

### 3.4 NMBM 配置

**v1/v2 和 rev1.0-sp2 的 DTS 中均未直接配置 NMBM。** NMBM（NAND Mapping Block Management）在此设备上通过 BL2 preloader 层管理，不在 Linux DTS 中体现。`ubi` 分区使用 `compatible = "linux,ubi"`，直接走 UBI 层。

rev1.0-sp2 的 `chosen` 中有 `rootdisk-spim-nand = <&ubi_rootdisk>` 属性，而 v1/v2 使用 `rootdisk = <&ubi_rootdisk>`——属性名不同但功能类似。

### 3.5 chosen 节点

| 属性 | v1/v2 (common.dtsi) | rev1.0-sp2 |
|---|---|---|
| `rootdisk` / `rootdisk-spim-nand` | `rootdisk = <&ubi_rootdisk>` | `rootdisk-spim-nand = <&ubi_rootdisk>` |
| `stdout-path` | `"serial0:115200n8"` | `&uart0`（引用） |
| `bootargs` | 无（由 bootloader 传递） | `"console=ttyS0,115200n1 loglevel=6 earlycon=uart8250,mmio32,0x11000000 pci=pcie_bus_perf ubi.block=0,firmware root=/dev/fit0 rootwait"` |

rev1.0-sp2 硬编码了 bootargs，包括 `ubi.block=0,firmware` 和 `root=/dev/fit0`。v1/v2 不在 DTS 中设置 bootargs，更灵活。

---

## 4. PCIe 节点配置

### 4.1 MT7988D PCIe 拓扑（来自 rev1.0-sp2 注释，第 262-277 行）

MT7988A 支持 4 个 PCIe + 2 个 USB：
- pcie0: `pcie@11300000` - Gen3 2 lanes, domain 0
- pcie1: `pcie@11310000` - Gen3 2 lanes, domain 1
- pcie2: `pcie@11280000` - Gen3 1 lane, domain 3（与 ssusb0 U3 口共享）
- pcie3: `pcie@11290000` - Gen3 1 lane, domain 2

MT7988D 仅支持 2 个 PCIe + 1 个 USB：
- pcie0: `pcie@11300000` - Gen3 2 lanes, domain 0
- pcie3: `pcie@11290000` - Gen3 1 lane, domain 2
- ssusb1: `usb@11200000`（仅 U2 + U3）

### 4.2 TL-7DR7230 PCIe0 配置（common.dtsi 第 206-237 行）

```dts
&pcie0 {
    pinctrl-names = "default";
    pinctrl-0 = <&pcie0_1_pins>;
    reset-gpios = <&pio 7 GPIO_ACTIVE_LOW>;
    status = "okay";

    pcie@0,0 {
        reg = <0x0000 0 0 0 0>;
        #address-cells = <3>;
        #size-cells = <2>;

        mt7992@0,0 {
            reg = <0x0000 0 0 0 0>;
            #address-cells = <1>;
            #size-cells = <0>;
            nvmem-cells = <&eeprom_factory_0>;
            nvmem-cell-names = "eeprom";

            band@0 {
                reg = <0>;
                nvmem-cells = <&macaddr_factory_1e001c 0>;
                nvmem-cell-names = "mac-address";
            };

            band@1 {
                reg = <1>;
                nvmem-cells = <&macaddr_factory_1e001c 1>;
                nvmem-cell-names = "mac-address";
            };
        };
    };
};
```

| 配置项 | 值 | 说明 |
|---|---|---|
| 使用的 PCIe slot | pcie0 (`pcie@11300000`, domain 0, Gen3 2-lane) | MT7988D 的主 PCIe |
| pinctrl | `pcie0_1_pins` = `pcie_2l_0_pereset` + `pcie_clk_req_n0_0` | 不含 wake_n |
| reset-gpios | `pio 7`, `GPIO_ACTIVE_LOW` | PCIe 设备复位 |
| 挂载设备 | MT7992 WiFi 芯片 | 通过 PCIe 挂载 |
| EEPROM 来源 | `eeprom_factory_0` (factory 分区 offset 0) | WiFi 校准数据 |
| band@0 MAC | `macaddr_factory_1e001c 0` (基础 MAC) | 2.4G / 5G |
| band@1 MAC | `macaddr_factory_1e001c 1` (基础 MAC + 1) | 6G |

**只有 pcie0 被启用，pcie1/pcie2/pcie3 均保持 disabled（dtsi 默认）。** MT7992 是唯一的 PCIe 设备。

### 4.3 rev1.0-sp2 PCIe 差异

- PCIe0 配置结构相同
- MT7992 的 band@0 MAC 来源不同：`macaddr_factory_4 0`（offset 0x4）
- band@1 MAC 来源不同：`macaddr_factory_a 0`（offset 0xa），且有 `/* FIXME: this does not work */` 注释

### 4.4 dtsi 中 pcie0 基线属性（mt7988a.dtsi 第 1058-1096 行）

| 属性 | 值 |
|---|---|
| compatible | `mediatek,mt7988-pcie`, `mediatek,mt7986-pcie`, `mediatek,mt8192-pcie` |
| reg | `0x11300000` size `0x2000` |
| linux,pci-domain | `0` |
| interrupts | `GIC_SPI 168` |
| bus-range | `0x00 ~ 0xff` |
| ranges (IO) | `0x30000000 ~ 0x30200000` (2 MB) |
| ranges (mem) | `0x30200000 ~ 0x38000000` (126 MB) |
| clocks | PIPE_P0, GFMUX_TL_P0, PERI_26M_CK_P0, 133M_PCIE_CK_P0, PEXTP_P0_SEL |

---

## 5. 以太网节点

### 5.1 gmac0（common.dtsi 第 105-109 行）

| 属性 | 值 | 说明 |
|---|---|---|
| phy-mode | `internal`（dtsi 默认） | 内部连接到 GSW switch |
| nvmem-cells | `macaddr_factory_1e001c 0` | 基础 MAC |
| status | `okay` | 启用 |
| fixed-link | speed=10000, full-duplex, pause | 10G 连接到 switch port@6 |
| 用途 | LAN 网桥（label-mac-device） | OpenWrt 中作为 LAN 的 MAC 基准 |

dtsi 中 gmac0 通过 switch port@6 以 10G 内部连接到 GSW 交换芯片。

### 5.2 gmac1（common.dtsi + v1 覆盖）

#### common.dtsi 默认（第 111-116 行）

| 属性 | 值 | 说明 |
|---|---|---|
| phy-mode | `internal` | 连接内部 2.5G PHY |
| phy-connection-type | `internal` | |
| phy | `&int_2p5g_phy` | 内部 2.5G PHY (ethernet-phy@15) |
| status | `okay` | 启用 |

dtsi 中 gmac1 的 pcs-handle 指向 `sgmiipcs1` + `usxgmiisys1`，phys 指向 `xfi_tphy1`。但 common.dtsi 覆盖为 internal 模式，使用内部 2.5G PHY。

#### v1 覆盖（v1.dts 第 14-18 行）

| 属性 | 值 | 说明 |
|---|---|---|
| nvmem-cells | `macaddr_factory_1e001c 1` | 基础 MAC + 1 |
| openwrt,netdev-name | `wan` | 接口名强制为 wan |

**v1 中 gmac1 = 2.5G WAN 口**，MAC 地址为基础 MAC + 1。

#### v2 继承 common.dtsi

v2 不覆盖 gmac1，保持 common.dtsi 默认（internal 2.5G PHY，无自定义 netdev-name，无 nvmem MAC）。
v2 的网络配置由 `02_network` 脚本定义：`ucidef_set_interfaces_lan_wan "lan1 lan2 lan3 lan4" "wan"`，WAN 使用 gmac1。

#### rev1.0-sp2 的 gmac1（第 108-116 行）

| 属性 | 值 | 说明 |
|---|---|---|
| phy-mode | `internal` | |
| phy | `&int_2p5g_phy` | 内部 2.5G PHY |
| nvmem-cells | `macaddr_factory_1e001c 0` | 基础 MAC（注意：与 v1 不同，用 0 而非 1） |
| label | `lan3` | 接口名 |
| status | `okay` | |

rev1.0-sp2 的 2.5G 口做 LAN3 而非 WAN。

### 5.3 gmac2

#### v1/v2：未配置（保持 dtsi 默认 disabled）

#### rev1.0-sp2（第 118-128 行）

| 属性 | 值 | 说明 |
|---|---|---|
| phy-mode | `2500base-x` | 2500base-x 模式 |
| nvmem-cells | `macaddr_factory_1e001c 1` | 基础 MAC + 1 |
| status | `okay` | 启用 |
| fixed-link | speed=2500, full-duplex, pause | |

rev1.0-sp2 的 gmac2 通过 `mdio_bus` 连接外挂 Airoha EN8811H 2.5G PHY（phy@13），做 WAN 口。

### 5.4 GSW 交换芯片端口映射

#### dtsi 默认（mt7988a.dtsi）

| port | reg | label | phy-mode | phy-handle |
|---|---|---|---|---|
| port@0 | 0 | `lan0` | internal | `gsw_phy0` |
| port@1 | 1 | `lan1` | internal | `gsw_phy1` |
| port@2 | 2 | `lan2` | internal | `gsw_phy2` |
| port@3 | 3 | `lan3` | internal | `gsw_phy3` |
| port@6 | 6 | — | internal | → gmac0 (10G fixed-link) |

#### v1 覆盖（v1.dts 第 40-54 行）

| port | label | 说明 |
|---|---|---|
| port@0 | `lan4` | 改名为 lan4 |
| port@1 | `lan3` | 改名为 lan3 |
| port@2 | `lan2` | 保持 |
| port@3 | `lan1` | 改名为 lan1 |

v1 将端口编号反转：物理端口 0→lan4, 1→lan3, 2→lan2, 3→lan1。配合 02_network 中 `"lan1 lan2 lan3 lan4"` = 4 个千兆 LAN 口。

#### v2 继承 v1

v2 不覆盖端口 label，使用 v1 的端口映射。

#### rev1.0-sp2（第 178-192 行）

| port | label / status | 说明 |
|---|---|---|
| port@0 | `lan1` | 正序 |
| port@1 | `lan2` | 正序 |
| port@2 | **disabled** | 禁用 |
| port@3 | **disabled** | 禁用 |

rev1.0-sp2 只有 2 个千兆 LAN 口（lan1, lan2），phy2/phy3 被禁用。02_network 配置为 `"lan1 lan2 lan3" eth2`，其中 lan3 是 gmac1 的 2.5G 口。

### 5.5 HNAT

仅 v1 配置（v1.dts 第 56-58 行）：
```dts
&hnat {
    mtketh-wan = "wan";
};
```
v2 和 rev1.0-sp2 均未配置 hnat。

### 5.6 内部 2.5G PHY（int_2p5g_phy）

dtsi 定义（第 1578-1599 行）：
- `compatible = "ethernet-phy-ieee802.3-c45"`
- `reg = <15>` (MDIO 地址 15)
- `phy-mode = "internal"`
- 有 led0 / led1 子节点

common.dtsi 启用 `i2p5gbe_led0`，v1 将其 function 设为 WAN。

需要 `mt798x-2p5g-phy-firmware-internal` 包来加载 PHY 固件。

---

## 6. WiFi (MT7992) 节点

### 6.1 挂载位置

MT7992 通过 PCIe0 挂载，DTS 中位于 `&pcie0 → pcie@0,0 → mt7992@0,0`。

### 6.2 v1/v2 配置（common.dtsi 第 217-235 行）

| 属性 | 值 | 说明 |
|---|---|---|
| 节点名 | `mt7992@0,0` | |
| reg | `<0x0000 0 0 0 0>` | PCIe BDF 0:0:0 |
| nvmem-cells | `eeprom_factory_0` | factory 分区 offset 0 |
| nvmem-cell-names | `eeprom` | |
| band@0 | reg=0, MAC=`macaddr_factory_1e001c 0` | 2.4G + 5G（或 2.4G） |
| band@1 | reg=1, MAC=`macaddr_factory_1e001c 1` | 6G（或 5G） |

**注意：DTS 中没有显式 `compatible` 字段给 mt7992 节点**——这意味着内核通过 PCIe ID 自动匹配驱动。MT7992 的 PCIe vendor/device ID 由 `kmod-mt7992-firmware` 包提供固件支持。

### 6.3 rev1.0-sp2 WiFi 配置差异

| 属性 | v1/v2 | rev1.0-sp2 |
|---|---|---|
| band@0 MAC | `macaddr_factory_1e001c 0` | `macaddr_factory_4 0` (offset 0x4) |
| band@1 MAC | `macaddr_factory_1e001c 1` | `macaddr_factory_a 0` (offset 0xa) |
| band@1 状态 | 正常 | `/* FIXME: this does not work */` |

rev1.0-sp2 的 MAC 地址来源完全不同，且 band@1 有已知问题。

### 6.4 wbsys 节点（补丁 9993 注入）

补丁 9993 在 `mt7988a.dtsi` 中注入了 `wbsys` 节点（详见第 11 节）。common.dtsi 第 340-345 行明确将其禁用：

```dts
/* Disable the MT7981 wbsys RBUS residue injected by patch 9993;
 * TL-7DR7230 uses PCIe MT7992, the internal wbsys device is not used.
 */
&wbsys {
    status = "disabled";
};
```

**关键设计决策：TL-7DR7230 使用 PCIe 外挂 MT7992，不使用 SoC 内置的 wbsys（MT7981 RBUS 残留）。** 补丁 9993 注入的 wbsys 节点 chip_id=0x7981，与 MT7988D SoC 不匹配，必须禁用。

---

## 7. 时钟/稳压器/thermal

### 7.1 稳压器（RT5190A PMIC）

RT5190A 通过 I2C0 挂载，地址 0x64（common.dtsi 第 143-193 行）。

| 稳压器 | 名称 | 电压范围 | 模式 | boot-on | always-on | 用途 |
|---|---|---|---|---|---|---|
| buck1 | `rt5190a-buck1` | 5090 mV (固定) | AUTO/FPWM | 是 | 是 | 主供电（vin2/vin3/vin4 的输入源） |
| buck2 | `vcore` | 600~1400 mV | — | 是 | 是 | SoC 核心 |
| buck3 | `vproc` | 600~1400 mV | — | 是 | 否 | CPU proc-supply |
| buck4 | `rt5190a-buck4` | 850 mV (固定) | AUTO/FPWM | 是 | 是 | — |
| ldo | `rt5190a-ldo` | 1200 mV (固定) | — | 是 | 是 | — |

供电链：
- `rt5190_buck3` → `cpu0/proc-supply`, `cpu1/proc-supply`, `cpu2/proc-supply`, `cci/proc-supply`
- `rt5190_buck1` → `vin2-supply`, `vin3-supply`, `vin4-supply`（级联供电）

RT5190A 的中断引脚被注释掉：`/*interrupts-extended = <&gpio26 0 IRQ_TYPE_LEVEL_LOW>;*/`

### 7.2 CPU 供电与 OPP

dtsi 中 CPU OPP 表（第 92-115 行）：

| OPP | 频率 | 电压 |
|---|---|---|
| opp00 | 800 MHz | 850 mV |
| opp01 | 1100 MHz | 850 mV |
| opp02 | 1500 MHz | 850 mV |
| opp03 | 1800 MHz | 900 mV |

CCI OPP 表（第 118-141 行）：

| OPP | 频率 | 电压 |
|---|---|---|
| opp00 | 480 MHz | 850 mV |
| opp01 | 660 MHz | 850 mV |
| opp02 | 900 MHz | 850 mV |
| opp03 | 1080 MHz | 900 mV |

### 7.3 CPU 核心数

common.dtsi 和 rev1.0-sp2 均执行：
```dts
&cpus {
    /delete-node/ cpu@3;
};
```

**MT7988D 实际为 3 核 Cortex-A73**（删除了第 4 个核心）。dtsi 默认定义 4 核，设备 DTS 删除 cpu@3。

### 7.4 Thermal Zone

dtsi 定义 `cpu_thermal`（第 1684-1742 行），使用 LVTS 传感器：

| Trip | 温度 | 类型 | 动作 |
|---|---|---|---|
| crit | 125°C | critical | 关机 |
| hot | 120°C | hot | — |
| active-high | 115°C | active | fan level 3 (100% duty) |
| active-med | 85°C | active | fan level 2 (50% duty) |
| active-low | 40°C | active | fan level 1 (30% duty) |

common.dtsi 覆盖 cooling-maps（第 89-97 行），将 `cpu-active-hot` 的 cooling-device 改为 CPU 频率限制：
```dts
cpu-active-hot {
    cooling-device = <&cpu0 THERMAL_NO_LIMIT THERMAL_NO_LIMIT>,
                     <&cpu1 THERMAL_NO_LIMIT THERMAL_NO_LIMIT>,
                     <&cpu2 THERMAL_NO_LIMIT THERMAL_NO_LIMIT>;
};
```

注意：dtsi 原始的 `cpu-active-hot` 使用 fan 作为 cooling-device，common.dtsi 覆盖为 CPU 频率降频。但 dtsi 中 `fan` 节点的默认状态是 `disabled`，且设备 DTS 中未启用 fan。

### 7.5 关键时钟节点（dtsi）

| 节点 | 地址 | 说明 |
|---|---|---|
| `clk40m` | — | 40 MHz 固定时钟 (XTAL) |
| `infracfg` | `0x10001000` | 基础设施时钟/复位 |
| `topckgen` | `0x1001b000` | 顶层时钟 |
| `apmixedsys` | `0x1001e000` | PLL 时钟 |
| `mcusys` | `0x100e0000` | MCU 时钟 |
| `ethwarp` | `0x15031000` | 以太网 warp 时钟 |
| `ethsys` | `0x15000000` | 以太网系统时钟/复位 |
| `xfi_pll` | `0x11f40000` | XFI PLL 时钟 |
| `sgmiisys0` | `0x10060000` | SGMII0 PCS |
| `sgmiisys1` | `0x10070000` | SGMII1 PCS |

---

## 8. I2C/SPI 总线

### 8.1 I2C0

| 属性 | 值 |
|---|---|
| 节点 | `i2c0` (`i2c@11003000`) |
| pinctrl | `i2c0_pins` = function `i2c`, group `i2c0_1` |
| 状态 | `okay` |
| 挂载设备 | RT5190A PMIC @ 0x64 |
| compatible (dtsi) | `mediatek,mt7988-i2c`, `mediatek,mt7981-i2c` |
| reg (dtsi) | `0x11003000` + `0x10217080` |
| 中断 | GIC_SPI 136 |

### 8.2 SPI0

| 属性 | 值 |
|---|---|
| 节点 | `spi0` (`spi@11007000`) |
| pinctrl | `spi0_flash_pins` = function `spi`, group `spi0` + `spi0_wp_hold` |
| 状态 | `okay` |
| 挂载设备 | SPI NAND flash @ 0 |
| compatible (dtsi) | `mediatek,ipm-spi-quad`, `mediatek,spi-ipm` |
| reg (dtsi) | `0x11007000` |
| 中断 | GIC_SPI 140 |
| spi-max-frequency | 52 MHz |
| 总线宽度 | 4-bit (tx + rx) |

SPI NAND flash 配置：
```dts
spi_nand: flash@0 {
    compatible = "spi-nand";
    reg = <0>;
    spi-max-frequency = <52000000>;
    spi-tx-bus-width = <4>;
    spi-rx-bus-width = <4>;
};
```

### 8.3 SPI 引脚驱动强度

`spi0_flash_pins` 中的 conf 配置（dtsi 第 540-548 行）：
- `SPI0_CSB`, `SPI0_HOLD`, `SPI0_WP`: drive-strength = 4mA (pull-up)
- `SPI0_CLK`, `SPI0_MOSI`, `SPI0_MISO`: drive-strength = 4mA (pull-down)

### 8.4 其他总线（未启用）

| 总线 | 节点 | 状态 | 说明 |
|---|---|---|---|
| I2C1 | `i2c@11004000` | disabled | dtsi 默认禁用 |
| I2C2 | `i2c@11005000` | disabled | dtsi 默认禁用 |
| SPI1 | `spi@11008000` | disabled | dtsi 默认禁用 |
| SPI2 | `spi@11009000` | disabled | dtsi 默认禁用 |
| SNFI | `spi@11001000` | disabled | 使用 SPI0 而非 SNFI |
| MMC0 | `mmc@11230000` | disabled | 无 eMMC/SD 卡 |

### 8.5 UART

| UART | 节点 | 状态 | 说明 |
|---|---|---|---|
| uart0 | `serial@11000000` | okay | 控制台，115200n8 |
| uart1 | `serial@11000100` | disabled | |
| uart2 | `serial@11000200` | disabled | |

uart0 在 dtsi 中默认引用 `uart0_pins` pinctrl。

---

## 9. memory/reserved-memory

### 9.1 内存布局

| 属性 | v1/v2 (common.dtsi) | rev1.0-sp2 |
|---|---|---|
| 起始地址 | `0x40000000` | `0x40000000` |
| 大小 | `0x20000000` (512 MB) | `0x20000000` (512 MB) |

**所有版本均为 512 MB DDR 内存，起始地址 0x40000000。**

### 9.2 reserved-memory（dtsi 原始定义）

| 名称 | 地址 | 大小 | 属性 | 说明 |
|---|---|---|---|---|
| `secmon_reserved` | `0x43000000` | `0x50000` (320 KB) | no-map | ATF BL31/BL32 安全监控 |
| `wmcpu_emi` | `0x47cc0000` | `0x100000` (1 MB) | no-map | Wireless CPU EMI（补丁后改为 `0x50000000`） |
| `wo_emi0` | `0x4f600000` | `0x40000` (256 KB) | no-map | WED0 EMI |
| `wo_emi1` | `0x4f640000` | `0x40000` (256 KB) | no-map | WED1 EMI |
| `wo_emi2` | `0x4f680000` | `0x40000` (256 KB) | no-map | WED2 EMI |
| `wo_data` | `0x4f700000` | `0x800000` (8 MB) | no-map, shared=1 | WED 共享数据 |

### 9.3 补丁 9993 对 reserved-memory 的修改

补丁将 reserved-memory 节点重命名并添加 compatible（详见第 11 节）：

| 原名 | 补丁后名 | 地址变化 | 新增属性 |
|---|---|---|---|
| `wmcpu_emi` (@47cc0000) | `wmcpu_emi` (@50000000) | 地址改为 0x50000000 | `compatible = "mediatek,wmcpu-reserved"` |
| `wo_emi0` (@4f600000) | `wocpu0_emi` (@4F600000) | 无变化 | `compatible = "mediatek,wocpu0_emi"`, `shared = <0>` |
| `wo_emi1` (@4f640000) | `wocpu1_emi` (@4F640000) | 无变化 | `compatible = "mediatek,wocpu1_emi"`, `shared = <0>` |
| `wo_emi2` (@4f680000) | `wocpu2_emi` (@4F680000) | 无变化 | `compatible = "mediatek,wocpu2_emi"`, `shared = <0>` |
| `wo_data` (@4f700000) | `wocpu_data` (@4F700000) | 无变化 | `compatible = "mediatek,wocpu_data"`, `shared = <1>` |

### 9.4 无 pstore/ramoops

DTS 中没有配置 pstore 或 ramoops 保留区域。仅有 secmon_reserved 和 WED 相关的 reserved-memory。

---

## 10. v1 vs v2 vs rev1.0-sp2 差异对比

### 10.1 综合差异表

| 差异项 | v1 | v2 | rev1.0-sp2 |
|---|---|---|---|
| **DDR 类型** | DDR4 | DDR3 | — |
| **BL2** | `spim-nand-ddr4` | `spim-nand-ddr3` | 无 ARTIFACTS |
| **DTS 结构** | #include common.dtsi | #include v1.dts | 独立完整 DTS |
| **model** | "TP-Link TL-7DR7230 v1" | "TP-Link TL-7DR7230 v2" | "TP-Link TL-7DR7230 Rev1.0 sp2" |
| **compatible** | `tplink,tl-7dr7230-v1` | `tplink,tl-7dr7230-v2` | `tplink,tl-7dr7230-rev1.0-sp2` |
| **红色 LED GPIO** | `pio 53`, ACTIVE_HIGH | `pio 28`, ACTIVE_LOW | `pio 53`, ACTIVE_HIGH |
| **绿色 LED GPIO** | `pio 54`, ACTIVE_HIGH | `pio 54`, ACTIVE_LOW | `pio 54`, ACTIVE_HIGH |
| **gmac1 用途** | WAN (netdev-name="wan") | 继承 common（2.5G，02_network 设为 wan） | LAN3 (label="lan3") |
| **gmac1 MAC** | factory+1e001c idx 1 | 无自定义 | factory+1e001c idx 0 |
| **gmac2** | disabled | disabled | **启用** (2500base-x, 外挂 Airoha PHY) |
| **GSW port 数量** | 4 (lan1~lan4) | 4 (继承 v1) | 2 (lan1, lan2) |
| **GSW port label** | 反序 (0→lan4, 1→lan3, 2→lan2, 3→lan1) | 继承 v1 | 正序 (0→lan1, 1→lan2) |
| **GSW phy2/3** | 启用 | 启用 | **disabled** |
| **hnat** | `mtketh-wan = "wan"` | 无 | 无 |
| **2.5G LED function** | WAN | 默认 LAN | 默认 LAN |
| **WiFi band@0 MAC** | factory+1e001c idx 0 | 继承 | factory+0x4 idx 0 |
| **WiFi band@1 MAC** | factory+1e001c idx 1 | 继承 | factory+0xa idx 0 (FIXME) |
| **eeprom 大小** | 0x10000 (64 KB) | 继承 | 0x1e00 (7680 B) |
| **factory nvmem cells** | 2 个 (eeprom + macaddr@1e001c) | 继承 | 4 个 (eeprom + 3 个 macaddr) |
| **bootargs** | 无 | 无 | 硬编码完整 bootargs |
| **chosen rootdisk 属性** | `rootdisk` | 继承 | `rootdisk-spim-nand` |
| **wbsys** | disabled | 继承 | **未禁用**（潜在问题！） |
| **额外 PHY** | 无 | 无 | Airoha EN8811H @ mdio 13 |
| **DEVICE_PACKAGES** | common 包集 | 继承 common | 额外 `kmod-phy-airoha-en8811h airoha-en8811h-firmware` |

### 10.2 v1 → v2 关键差异总结

v2 相对 v1 只有 **3 处变化**：
1. **model/compatible**：v1 → v2
2. **红色 LED**：GPIO 53 ACTIVE_HIGH → GPIO 28 ACTIVE_LOW（硬件改板）
3. **绿色 LED**：GPIO 54 ACTIVE_HIGH → GPIO 54 ACTIVE_LOW（电平反转）
4. **BL2**：DDR4 → DDR3（内存类型变更）

v2 继承 v1 的所有其他配置（gmac1 WAN、4 个 LAN 口、hnat、端口 label 等）。

### 10.3 v1/v2 vs rev1.0-sp2 架构差异

rev1.0-sp2 是早期原型板，与 v1/v2 有根本性架构差异：
1. rev1.0-sp2 使用外挂 Airoha EN8811H 2.5G PHY（gmac2），v1/v2 使用内部 2.5G PHY（gmac1）
2. rev1.0-sp2 只有 2 个千兆 LAN 口，v1/v2 有 4 个
3. rev1.0-sp2 的 2.5G 口做 LAN，v1/v2 做 WAN
4. rev1.0-sp2 的 WiFi MAC 来源不同（factory offset 0x4/0xa vs 0x1e001c）
5. rev1.0-sp2 未禁用 wbsys（补丁 9993 注入的 MT7981 wbsys 残留），可能导致驱动冲突

---

## 11. 补丁 9993 对 DTS 的修改

### 11.1 补丁概述

`patches-6.6/9993.patch` 对 `arch/arm64/boot/dts/mediatek/mt7988a.dtsi` 进行大幅修改，主要目的是将 MT7988 的 WED（Wireless Ethernet Dispatch）从标准 mainline 实现替换为 MediaTek SDK 风格的 mtwifi 实现。

### 11.2 修改内容详解

#### 11.2.1 新增 include

```diff
+#include <dt-bindings/reset/ti-syscon.h>
```

#### 11.2.2 WED 节点替换

**删除的 mainline WED 节点：**
- `wed0: wed@15010000`（compatible `mediatek,mt7988-wed`, syscon, 单个 reg, 单个中断, 引用 wo_emi/wo_data/wo_ccif/wo_ilm/wo_dlm/wo_cpuboot）
- `wed1: wed@15012000`（同上）
- `wed2: wed@15014000`（同上）

**新增的 SDK 风格 WED 节点：**

| 节点 | compatible | reg（3 段） | 中断（3 个） | 特殊属性 |
|---|---|---|---|---|
| `wed: wed@15010000` | `mediatek,wed` | 0x15010000, 0x15012000, 0x15014000 (各 0x2000) | SPI 205, 206, 270 | `wed_num = <3>`, `pci_slot_map = <0>, <1>, <2>` |
| `wed2: wed2@15012000` | `mediatek,wed2` | 同上 | 同上 | `wed_num = <3>` |
| `wed3: wed3@15014000` | `mediatek,wed3` | 同上 | 同上 | `wed_num = <3>` |

**关键变化：**
- mainline 的 `wed0/wed1/wed2` 各有独立 reg/中断/memory-region → SDK 的 `wed/wed2/wed3` 共享相同的 3 段 reg 和 3 个中断
- SDK 版本新增 `wed_num` 和 `pci_slot_map` 属性
- SDK 版本移除了 `memory-region`, `mediatek,wo-ccif/ilm/dlm/cpuboot` 引用（改为独立节点）

#### 11.2.3 新增 WO（Wireless Offload）相关节点

| 节点 | compatible | reg | 说明 |
|---|---|---|---|
| `wdma: wdma@15104800` | `mediatek,wed-wdma` | 0x15104800/0x15104c00/0x15105000 (各 0x400) | WED WDMA |
| `ap2woccif: ap2woccif@151A5000` | `mediatek,ap2woccif` | 0x151A5000/0x152A5000/0x153A5000 (各 0x1000) | AP↔WO 通信接口, 中断 211/212/272 |
| `wocpu0_ilm: wocpu0_ilm@151E0000` | `mediatek,wocpu0_ilm` | 0x151E0000 (0x8000) | WO CPU0 ILM |
| `wocpu1_ilm: wocpu1_ilm@152E0000` | `mediatek,wocpu1_ilm` | 0x152E0000 (0x8000) | WO CPU1 ILM |
| `wocpu2_ilm: wocpu2_ilm@153E0000` | `mediatek,wocpu2_ilm` | 0x153E0000 (0x8000) | WO CPU2 ILM |
| `wocpu_dlm: wocpu_dlm@151E8000` | `mediatek,wocpu_dlm` | 0x151E8000/0x152E8000/0x153E8000 (各 0x2000) | WO CPU DLM, resets = ethsysrst |
| `cpu_boot: wocpu_boot@15194000` | `mediatek,wocpu_boot` | 0x15194000/0x15294000/0x15394000 (各 0x1000) | WO CPU boot |

#### 11.2.4 删除的 mainline WO 节点

补丁删除了以下 mainline 节点：
- `wo_ccif0/1/2` (syscon, `mediatek,mt7988-wo-ccif`)
- `wo_ilm0/1/2` (syscon, `mediatek,mt7988-wo-ilm`)
- `wo_dlm0/1/2` (syscon, `mediatek,mt7988-wo-dlm`)
- `wo_cpuboot0/1/2` (syscon, `mediatek,mt7988-wo-cpuboot`)

这些被上面新的 SDK 风格节点替换。

#### 11.2.5 reserved-memory 修改

如第 9.3 节所述，补丁将 reserved-memory 节点重命名并添加 compatible 属性。`wmcpu_emi` 地址从 `0x47cc0000` 改为 `0x50000000`。

#### 11.2.6 ethsys 修改

```diff
-		compatible = "mediatek,mt7988-ethsys", "syscon";
-		reg = <0 0x15000000 0 0x1000>;
+		compatible = "mediatek,mt7988-ethsys", "syscon";
+		reg = <0 0x15000000 0 0x1000>;
		#clock-cells = <1>;
		#reset-cells = <1>;
+		ethsysrst: reset-controller {
+			compatible = "ti,syscon-reset";
+			#reset-cells = <1>;
+			ti,reset-bits = <0x34 4 0x34 4 0x34 4
+			 (ASSERT_SET | DEASSERT_CLEAR | STATUS_SET)>;
+		};
```

新增 `ethsysrst` 子节点，使用 TI syscon-reset 驱动，操作 ethsys 寄存器 0x34 bit 4。

#### 11.2.7 ethernet 节点 wed 引用修改

```diff
-			mediatek,wed = <&wed0>, <&wed1>, <&wed2>;
+			mediatek,wed = <&wed>;
```

从引用 3 个独立 WED 节点改为引用单个 `wed` 节点（SDK 风格，内含 wed_num=3）。

#### 11.2.8 新增 wbsys 和 wed_pcie 节点

```dts
wbsys: wbsys@18000000 {
    compatible = "mediatek,wbsys";
    reg = <0 0x18000000 0 0x1000000>;
    linux,pci-domain = <4>;
    interrupts = <GIC_SPI 213 IRQ_TYPE_LEVEL_HIGH>,
                 <GIC_SPI 214 IRQ_TYPE_LEVEL_HIGH>,
                 <GIC_SPI 215 IRQ_TYPE_LEVEL_HIGH>,
                 <GIC_SPI 216 IRQ_TYPE_LEVEL_HIGH>;
    chip_id = <0x7981>;
};

wed_pcie: wed_pcie@10003000 {
    compatible = "mediatek,wed_pcie";
    reg = <0 0x10003000 0 0x10>;
};
```

**关键发现：`wbsys` 的 `chip_id = <0x7981>`，但 TL-7DR7230 使用的是 MT7988D SoC。** 这是 MT7981 的 RBUS 无线设备残留注入。common.dtsi 明确禁用此节点。rev1.0-sp2 未禁用，可能导致问题。

**另一个关键发现：wbsys 的中断号 213-216 与 crypto 节点的中断号 213-217 冲突！** crypto 节点（dtsi 第 1669-1681 行）使用 GIC_SPI 213~217。补丁新增的 wbsys 使用 213~216，这可能导致中断冲突。但由于 wbsys 被 common.dtsi 禁用，实际不会触发。

### 11.3 补丁应用后的最终 DTS 与源文件差异

对于 TL-7DR7230 v2，补丁应用后的最终效果：
1. `mt7988a.dtsi` 中的 WED 节点从 mainline 风格变为 SDK 风格
2. `wbsys` 节点被注入但被 common.dtsi 禁用
3. `ethsysrst` 子节点被添加到 ethsys
4. `ethernet` 节点的 `mediatek,wed` 引用从 `<&wed0>, <&wed1>, <&wed2>` 变为 `<&wed>`
5. reserved-memory 节点重命名并添加 compatible
6. WO 相关节点从 syscon 风格变为独立 compatible 风格

**由于 TL-7DR7230 使用 PCIe MT7992 而非内置 wbsys，WED 节点的实际使用情况取决于 mtwifi 驱动是否正确绑定 PCIe WiFi 到 WED。**

---

## 12. 编译/启动影响分析

### 12.1 影响编译的配置

| 配置 | 影响 |
|---|---|
| `DEVICE_DTS = mt7988d-tplink-tl-7dr7230-v2` | 指定编译的 DTS 文件 |
| `DEVICE_DTS_DIR = ../dts` | DTS 搜索路径 |
| `DEVICE_DTS_LOADADDR = 0x45f00000` | DTB 加载地址 |
| `KERNEL_LOADADDR = 0x46000000` | 内核加载地址 |
| `ARTIFACT/preloader.bin = mt7988-bl2 spim-nand-ddr3` | v2 使用 DDR3 BL2 |
| `ARTIFACT/bl31-uboot.fip = mt7988-bl31-uboot tplink_tl-7dr7230-v2` | v2 专用 BL31+U-Boot |
| `DEVICE_PACKAGES` | `mt798x-2p5g-phy-firmware-internal kmod-mt7992-firmware mt7988-wo-firmware mtwifi-cfg luci-app-mtwifi-cfg` |
| `UBINIZE_OPTS = -E 5` | UBI 额外空间 5% |
| `BLOCKSIZE = 128k`, `PAGESIZE = 2048` | NAND 页面参数 |
| `KERNEL_IN_UBI = 1` | 内核在 UBI 卷中 |
| `UBOOTENV_IN_UBI = 1` | U-Boot 环境在 UBI 卷中 |
| `IMAGES = sysupgrade.itb` | 产出 sysupgrade 镜像 |
| `KERNEL_INITRAMFS_SUFFIX = -recovery.itb` | recovery 镜像后缀 |

### 12.2 影响启动的配置

| 配置 | 影响启动 |
|---|---|
| `memory@40000000 reg = <0 0x40000000 0 0x20000000>` | 512MB DDR 从 0x40000000 开始 |
| `cpus /delete-node/ cpu@3` | 3 核启动（非 4 核） |
| `chosen stdout-path = "serial0:115200n8"` | 控制台 ttyS0 115200 |
| `chosen rootdisk = <&ubi_rootdisk>` | rootfs 来自 UBI fit 卷 |
| `pcie0 status = "okay"` | PCIe0 启用以挂载 MT7992 |
| `wbsys status = "disabled"` | 禁用内置 wbsys 残留 |
| `eth status = "okay"` | 以太网启用 |
| `switch status = "okay"` | GSW 交换芯片启用 |
| `spi0 status = "okay"` | SPI0 启用以访问 NAND |
| `i2c0 status = "okay"` | I2C0 启用以访问 RT5190A PMIC |
| `uart0 status = "okay"` | UART0 启用 |
| `watchdog status = "okay"` | 看门狗启用 |
| RT5190A `regulator-always-on` | buck1/buck2/buck4/ldo 常开 |
| `rt5190_buck3` boot-on | CPU 供电启动时开启 |

### 12.3 启动流程推断

1. BL2 (DDR3) 从 SPI NAND offset 0x0 加载，初始化 DDR3 内存
2. BL2 加载 FIP (offset 0x580000)，包含 BL31 + U-Boot
3. U-Boot 读取 u-boot-env (offset 0x100000)
4. U-Boot 加载 UBI 中的 fit 卷（内核 + DTB）
5. DTB 加载地址 0x45f00000，内核加载地址 0x46000000
6. 内核启动，解析 DTB：
   - 初始化 3 核 Cortex-A73
   - 通过 I2C0 配置 RT5190A PMIC
   - 初始化 SPI0 访问 NAND
   - 初始化 PCIe0 枚举 MT7992
   - 初始化以太网（gmac0 → GSW → 4 LAN, gmac1 → 2.5G WAN）
   - 禁用 wbsys
7. 挂载 UBI fit 卷作为 rootfs

### 12.4 DDR 类型差异的启动影响

v1 (DDR4) vs v2 (DDR3) 的差异完全体现在 BL2 preloader 中。BL2 负责内存初始化时序，DDR3 和 DDR4 的初始化参数完全不同。如果 v2 设备误刷 v1 的 BL2（DDR4），将导致内存初始化失败，设备无法启动。

---

## 13. 排障索引

### 13.1 排障时需要查看的节点/属性清单

| 故障现象 | 检查节点/属性 | 文件位置 |
|---|---|---|
| **LED 不亮/行为异常** | `led_status_red` / `led_status_green` 的 gpios 和 ACTIVE 电平 | v2.dts 第 14-19 行 |
| **按键无响应** | `button_pins` pinctrl, `pio 13/14` GPIO | common.dtsi 第 38-54, 240-243 行 |
| **WiFi 不工作** | `pcie0` status, `reset-gpios = pio 7`, MT7992 nvmem eeprom | common.dtsi 第 206-237 行 |
| **WiFi MAC 错误** | `macaddr_factory_1e001c` nvmem cell, factory 分区 offset 0x1e001c | common.dtsi 第 299-303 行 |
| **以太网不通** | `eth` status, `gmac0/1` status, `switch` status, `mdio0_pins` | common.dtsi 第 99-103, 105-116, 328-330 行 |
| **LAN 口数量不对** | `gsw_phy0~3` status, `gsw_port0~3` label | v1.dts 第 20-54 行 |
| **WAN 口不工作** | `gmac1` 配置, `int_2p5g_phy`, `openwrt,netdev-name` | v1.dts 第 14-18 行 |
| **2.5G PHY 不工作** | `int_2p5g_phy` (mdio addr 15), `phyfw` 节点, `mt798x-2p5g-phy-firmware-internal` 包 | dtsi 第 1578-1599, 252-256 行 |
| **无法启动/卡在 BL2** | BL2 类型 (DDR3 vs DDR4), `memory@40000000` reg | filogic_a73.mk 第 342 行 |
| **NAND 读取错误** | `spi0` pinctrl, `spi0_flash_pins`, `spi-max-frequency` | common.dtsi 第 253-266 行 |
| **分区找不到** | `partitions` 中的 offset/size, `ubi_rootdisk` volname | common.dtsi 第 268-324 行 |
| **PMIC/电压问题** | `i2c0` 上的 RT5190A, `rt5190_buck1~4`, `ldo` | common.dtsi 第 138-194 行 |
| **过热/降频** | `cpu_thermal` cooling-maps, `lvts` 传感器 | common.dtsi 第 89-97 行, dtsi 第 862-873 行 |
| **WED 相关问题** | 补丁 9993 的 `wed/wed2/wed3` 节点, `mediatek,wed = <&wed>` | 9993.patch, dtsi 第 1540 行 |
| **wbsys 冲突** | `wbsys` status (必须 disabled), `chip_id = 0x7981` | common.dtsi 第 340-345 行 |
| **HNAT 不生效** | `hnat` 节点 `mtketh-wan` 属性 | v1.dts 第 56-58 行 |
| **串口无输出** | `uart0` status, `stdout-path`, `uart0_pins` pinctrl | common.dtsi 第 25-28, 332-334 行 |
| **USB 不工作** | `ssusb1` 节点（dtsi 默认 disabled, 设备 DTS 未启用） | dtsi 第 900-922 行 |

### 13.2 关键地址速查

| 设备/区域 | 物理地址 |
|---|---|
| DDR 内存 | 0x40000000 ~ 0x60000000 (512 MB) |
| DTB 加载地址 | 0x45f00000 |
| 内核加载地址 | 0x46000000 |
| secmon_reserved | 0x43000000 (320 KB) |
| wmcpu_emi (补丁后) | 0x50000000 (1 MB) |
| WED 寄存器 | 0x15010000 / 0x15012000 / 0x15014000 |
| ethsys | 0x15000000 |
| switch (GSW) | 0x15020000 |
| ethernet | 0x15100000 |
| pinctrl (pio) | 0x1001f000 (+ IOCFG 区域) |
| PCIe0 MAC | 0x11300000 |
| SPI0 | 0x11007000 |
| I2C0 | 0x11003000 |
| UART0 | 0x11000000 |
| watchdog | 0x1001c000 |
| efuse | 0x11f50000 |
| LVTS | 0x1100a000 |

### 13.3 MDIO 地址速查

| PHY | MDIO 地址 | 类型 | 接口 |
|---|---|---|---|
| gsw_phy0 | 0 | ieee802.3-c22 | GSW 内部千兆 |
| gsw_phy1 | 1 | ieee802.3-c22 | GSW 内部千兆 |
| gsw_phy2 | 2 | ieee802.3-c22 | GSW 内部千兆 |
| gsw_phy3 | 3 | ieee802.3-c22 | GSW 内部千兆 |
| int_2p5g_phy | 15 (0xf) | ieee802.3-c45 | 内部 2.5G |
| phy13 (仅 rev1.0-sp2) | 13 (0xd) | `ethernet-phy-id03a2.a411` (Airoha EN8811H) | 外挂 2.5G |

---

## 附录：值得注意的发现

1. **v2 仅改 LED + DDR 类型**：v2.dts 只有 20 行，相比 v1 仅修改 model/compatible 和两个 LED 的 GPIO/电平。真正的硬件差异在 BL2（DDR3 vs DDR4）。

2. **wbsys 中断冲突**：补丁 9993 注入的 wbsys 节点使用 GIC_SPI 213-216，与 crypto 节点的 213-217 冲突。common.dtsi 禁用 wbsys 规避了此问题，但 rev1.0-sp2 未禁用，存在隐患。

3. **wbsys chip_id 不匹配**：wbsys 的 chip_id=0x7981（MT7981），但 SoC 是 MT7988D。这是 mtwifi 补丁的全局注入，对非 MT7981 设备需手动禁用。

4. **rev1.0-sp2 未禁用 wbsys**：rev1.0-sp2 DTS 中没有 `&wbsys { status = "disabled"; }`，可能导致 wbsys 驱动尝试初始化 MT7981 RBUS 设备而失败或冲突。

5. **pcie0_1_pins 缺少 wake_n**：设备自定义的 `pcie0_1_pins` 只包含 `pcie_2l_0_pereset` 和 `pcie_clk_req_n0_0`，比 dtsi 默认的 `pcie0_pins` 少了 `pcie_wake_n0_0`。这可能导致 PCIe wake 事件不被处理。

6. **RT5190A 中断被注释**：`/*interrupts-extended = <&gpio26 0 IRQ_TYPE_LEVEL_LOW>;*/` 被注释掉，PMIC 中断不工作，异常情况只能靠轮询。

7. **fan 节点未启用**：dtsi 中 `fan: pwm-fan` 默认 disabled，设备 DTS 未启用。common.dtsi 的 thermal cooling-map 改用 CPU 降频替代风扇，但 dtsi 中仍保留 fan 的 cooling-map 定义（`cpu-active-high/low/passive`），可能造成 thermal 框架混乱。

8. **v1 端口 label 反序**：v1 将 GSW 端口 0→lan4, 1→lan3, 2→lan2, 3→lan1，这通常是因为 PCB 布局中物理端口顺序与 SoC 端口编号相反。v2 继承此映射。

9. **rev1.0-sp2 的 gmac1 用 LAN3 label**：rev1.0-sp2 将 gmac1 标签设为 `lan3`，与 02_network 中 `"lan1 lan2 lan3" eth2` 对应。但 v1/v2 中 gmac1 无 label，由 02_network 脚本设为 wan。

10. **补丁 9993 修改了 wmcpu_emi 地址**：从 0x47cc0000 改为 0x50000000，这意味着 Wireless CPU 的 EMI 区域在补丁后位于 512MB DDR 范围之外（0x50000000），需要确保内存映射覆盖此区域。

11. **eeprom 大小差异**：v1/v2 的 eeprom_factory_0 为 64KB (0x10000)，rev1.0-sp2 为 7680B (0x1e00)。这可能反映不同出厂固件版本的 factory 分区布局变化。

12. **v2 继承 v1 的 hnat 和 WAN 配置**：v2 通过 `#include "mt7988d-tplink-tl-7dr7230-v1.dts"` 继承了 v1 的所有网络配置，包括 `hnat mtketh-wan = "wan"` 和 gmac1 的 `openwrt,netdev-name = "wan"`。v2 的网络行为应与 v1 一致。
