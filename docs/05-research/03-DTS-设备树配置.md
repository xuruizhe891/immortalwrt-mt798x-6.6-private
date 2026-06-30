# MT7988 设备树（DTS）配置研究记录

> **研究目标**：完整记录 TL-7DR7230 v2 在 Linux 6.6 内核下的设备树（DTS）配置，覆盖 SoC 基线 DTSI 结构、设备覆盖配置、PCIe0 + MT7992 WiFi 接入、以太网 DSA 端口拓扑、HNAT 加速节点、MAC 地址分配、PHY calibration 与固件加载，以及编译/启动影响。目标是让后续 DTS 修改、补丁升级和故障排查有单一完整的参考。
>
> **阅读前提**：
> - 本仓库 Linux 6.6，MT7988A 通用 DTSI 为 `target/linux/mediatek/files-6.6/arch/arm64/boot/dts/mediatek/mt7988a.dtsi`（1752 行）
> - TL-7DR7230 v2 共用设备树为 `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr-common.dtsi`（345 行）
> - v2 专用 DTS 为 `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v2.dts`（20 行），包含 `v1.dts`
> - 后续涉及时：`mt7988d-tplink-tl-7dr7230-v1.dts`（62 行）、`mt7988d-tplink-tl-7dr7230-rev1.0-sp2.dts`（431 行，早期原型板）
> - 相关补丁路径：`target/linux/mediatek/patches-6.6/`
> - 相关脚本路径：`target/linux/mediatek/filogic_a73/base-files/etc/board.d/02_network`

> **版本：V2（2026-06-30 重组）** — 按仓库代码路径重新分块，合并 `tmp/ai-sessions/` 精读/深读笔记。上一版本：V1（原 03-14 旧编号文档）。
> **V2.1（2026-06-30 深度补充）** — 新增 SoC 级硬件资源总览、保留内存详解、efuse 完整布局、Thermal 配置、CPU OPP 表、pinctrl 引脚组清单、中断分配表。
---

## 0. SoC 级硬件资源总览

> 本节从 `mt7988a.dtsi`（1752 行，`target/linux/mediatek/files-6.6/arch/arm64/boot/dts/mediatek/mt7988a.dtsi`）完整提取，为开发者提供 MT7988A/D SoC 全部外设的寄存器基址、compatible 字符串、中断号和驱动绑定关系。
> **注意**：MT7988D 是 MT7988A 的子型号（3 核 A73 vs 4 核 A73），外设完全相同。

### 0.1 系统控制器与基础设施

| 设备 | 基址 | compatible | 驱动/子系统 | 说明 |
|------|------|-----------|------------|------|
| GICv3 | 0x0c000000 | `arm,gic-v3` | `drivers/irqchip/irq-gic-v3.c` | 中断控制器，5 个 reg 区域 |
| infracfg | 0x10001000 | `mediatek,mt7988-infracfg` | syscon + clk + rst | 基础设施时钟与复位 |
| topckgen | 0x1001b000 | `mediatek,mt7988-topckgen` | syscon + clk | 顶层时钟生成器 |
| watchdog | 0x1001c000 | `mediatek,mt7988-wdt` | `drivers/watchdog/mtk_wdt.c` | 看门狗 + TOPRGU 复位 |
| apmixedsys | 0x1001e000 | `mediatek,mt7988-apmixedsys` | clk | AP PLL（NET1/NET2/SGMII/MSDC/APLL1/APLL2） |
| pinctrl (pio) | 0x1001f000 | `mediatek,mt7988-pinctrl` | `drivers/pinctrl/mediatek/` | 引脚控制，7 个 reg 区域，84 GPIO |
| mcusys | 0x100e0000 | `mediatek,mt7988-mcusys` | syscon + clk | MCU 系统时钟（CPU/CCI 分频） |
| pwm | 0x10048000 | `mediatek,mt7988-pwm` | `drivers/pwm/pwm-mediatek.c` | 8 通道 PWM |
| topmisc | 0x11d10000 | `mediatek,mt7988-topmisc` | syscon + power-domain | 顶层杂项 + 电源域 |

### 0.2 以太网子系统

| 设备 | 基址 | compatible | 说明 |
|------|------|-----------|------|
| ethsys | 0x15000000 | `mediatek,mt7988-ethsys` | 以太网系统时钟与复位 |
| switch (GSW) | 0x15020000 | `mediatek,mt7988-switch` | DSA 交换芯片，4×1G PHY + port@6 CPU口 |
| eth (GMAC) | 0x15100000 | `mediatek,mt7988-eth` | 3 个 GMAC（gmac0/gmac1/gmac2） |
| ethwarp | 0x15031000 | `mediatek,mt7988-ethwarp` | WARP 时钟与复位控制器 |
| wed0/1/2 | 0x15010000/12000/14000 | `mediatek,mt7988-wed` | WED ×3（WiFi Ethernet DMA） |
| wo_ccif0/1/2 | 0x151a5000/152a5000/153a5000 | `mediatek,mt7988-wo-ccif` | WOCPU CCIF |
| wo_ilm0/1/2 | 0x151e0000/152e0000/153e0000 | `mediatek,mt7988-wo-ilm` | WOCPU ILM |
| wo_dlm0/1/2 | 0x151e8000/152e8000/153e8000 | `mediatek,mt7988-wo-dlm` | WOCPU DLM |
| wo_cpuboot0/1/2 | 0x15194000/15294000/15394000 | `mediatek,mt7988-wo-cpuboot` | WOCPU 启动控制 |

### 0.3 SGMII/USXGMII PCS

| 设备 | 基址 | 复位源 | 说明 |
|------|------|--------|------|
| sgmiisys0 | 0x10060000 | TOPRGU_SGMII0_GRST(1) | SGMII PCS 0（gmac2） |
| sgmiisys1 | 0x10070000 | TOPRGU_SGMII1_GRST(2) | SGMII PCS 1（gmac1） |
| usxgmiisys0 | 0x10080000 | TOPRGU_XFI0_GRST(12) | USXGMII PCS 0（gmac2） |
| usxgmiisys1 | 0x10081000 | TOPRGU_XFI1_GRST(13) | USXGMII PCS 1（gmac1） |
| xfi_tphy0 | 0x11f20000 | TOPRGU_XFI_PEXTP0_GRST(14) | XFI TPHY 0（gmac2 外部 SerDes） |
| xfi_tphy1 | 0x11f30000 | TOPRGU_XFI_PEXTP1_GRST(15) | XFI TPHY 1（gmac1 外部 SerDes） |
| xfi_pll | 0x11f40000 | TOPRGU_XFI_PLL_GRST(16) | XFI PLL |

**本设备实际使用**：gmac1（WAN）绑定了 `pcs-handle = <&sgmiipcs1>, <&usxgmiisys1>`，但 `phy-mode = "internal"` 走内置 pbus，不经过外部 SerDes。

### 0.4 PCIe 控制器

| 设备 | 基址 | domain | 中断 (GIC_SPI) | 说明 |
|------|------|--------|-----------------|------|
| **pcie0** | 0x11300000 | **0** | 168 | **本设备使用**，接 MT7992 WiFi |
| pcie1 | 0x11310000 | 1 | 169 | 未使用 |
| pcie2 | 0x11280000 | 3 | 170 | 未使用 |
| pcie3 | 0x11290000 | 2 | 171 | 未使用 |

### 0.5 低速外设

| 设备 | 基址 | compatible | 中断(GIC_SPI) | 本设备 |
|------|------|-----------|---------------|--------|
| uart0 | 0x11000000 | `mediatek,mt7986-uart` | 123 | ★ 调试串口 |
| uart1 | 0x11000100 | `mediatek,mt7986-uart` | 124 | 未使用 |
| uart2 | 0x11000200 | `mediatek,mt7986-uart` | 125 | 未使用 |
| snand | 0x11001000 | `mediatek,mt7986-snand` | 121 | SPI NAND 控制器 |
| bch | 0x11002000 | `mediatek,mt7686-ecc` | 120 | NAND BCH ECC |
| i2c0 | 0x11003000 | `mediatek,mt7988-i2c` | 136 | ★ RT5190A PMIC |
| i2c1 | 0x11004000 | `mediatek,mt7988-i2c` | 144 | 未使用 |
| i2c2 | 0x11005000 | `mediatek,mt7988-i2c` | 145 | 未使用 |
| spi0 | 0x11007000 | `mediatek,ipm-spi-quad` | 140 | ★ SPI NAND Flash |
| spi1 | 0x11008000 | `mediatek,ipm-spi-single` | 141 | 未使用 |
| spi2 | 0x11009000 | `mediatek,ipm-spi-quad` | 142 | 未使用 |
| mmc0 | 0x11230000 | `mediatek,mt7986-mmc` | 143 | 未使用 |
| efuse | 0x11f50000 | `mediatek,efuse` | — | ★ 校准数据 |

### 0.6 USB / Audio / Crypto

| 设备 | 基址 | compatible | 中断(GIC_SPI) | 说明 |
|------|------|-----------|---------------|------|
| ssusb0 | 0x11190000 | `mediatek,mt7988-xhci` | 173 | USB 3.0 Host 0 |
| ssusb1 | 0x11200000 | `mediatek,mt7988-xhci` | 172 | USB 3.0 Host 1 |
| afe | 0x11210000 | `mediatek,mt79xx-audio` | 106 | 音频前端（未使用） |
| crypto | 0x15600000 | `inside-secure,safexcel-eip197b` | 213-217 | EIP197b 硬件加密（5 ring） |

**中断冲突注意**：crypto 使用 GIC_SPI 213-217，与补丁 9993 注入的 wbsys（213-216）和 wo_ccif2（213）冲突。common.dtsi 禁用 wbsys 解决了 crypto 与 wbsys 的冲突。

### 0.7 保留内存区域（reserved-memory）

| 标签 | 地址范围 | 大小 | 属性 | 用途 |
|------|---------|------|------|------|
| `secmon_reserved` | 0x43000000 | 320 KiB | `no-map` | ARM Trusted Firmware（BL31 + BL32） |
| `wmcpu_emi` | 0x47cc0000→0x50000000 | 1 MiB | `no-map` | WM CPU EMI（补丁 9993 修改地址） |
| `wo_emi0` | 0x4f600000 | 256 KiB | `no-map` | WOCPU0 EMI（WED0） |
| `wo_emi1` | 0x4f640000 | 256 KiB | `no-map` | WOCPU1 EMI（WED1） |
| `wo_emi2` | 0x4f680000 | 256 KiB | `no-map` | WOCPU2 EMI（WED2） |
| `wo_data` | 0x4f700000 | 8 MiB | `no-map`, `shared` | WOCPU 共享数据区（3 WED 共享） |

**关键点**：
- **wmcpu_emi**：补丁 9993 将地址从 0x47cc0000 改为 0x50000000。需确认设备 DDR 映射覆盖此区域（512 MB 内存为 0x40000000-0x60000000，0x50000000 在范围内）。
- **wo_data 标记 shared=1**：防止被 3 个 WED 实例重复映射。
- **no-map**：这些区域不进入内核线性映射，仅通过 ioremap/DMA API 访问。

### 0.8 CPU 频率/电压表（OPP）

| 频率 | 电压 | 说明 |
|------|------|------|
| 800 MHz | 850 mV | 最低频率 |
| 1100 MHz | 850 mV | — |
| 1500 MHz | 850 mV | — |
| 1800 MHz | 900 mV | 最高频率（Turbo） |

CCI 对应频率：480 / 660 / 900 / 1080 MHz。RT5190A `rt5190_buck3`（vproc，600-1400 mV）为所有 CPU 核心和 CCI 供电。

### 0.9 Thermal 配置

| trip point | 温度 | 类型 | 说明 |
|------------|------|------|------|
| `cpu_trip_crit` | 125°C | critical | 紧急关机 |
| `cpu_trip_hot` | 120°C | hot | common.dtsi 覆盖为 THERMAL_NO_LIMIT |
| `cpu_trip_active_high` | 115°C | active | FAN 100%（本设备无风扇） |
| `cpu_trip_active_med` | 85°C | active | FAN 50% |
| `cpu_trip_active_low` | 40°C | active | FAN 30% |

**注意**：本设备 `fan` 节点 `status = "disabled"`，active cooling 不生效。实际仅靠 125°C 临界关机保护。

### 0.10 efuse 数据布局

| nvmem cell | efuse 偏移 | 大小 | 用途 |
|------------|-----------|------|------|
| `cpufreq_calibration` | 0x278 | 1 B | CPU 频率校准 |
| `lvts_calibration` | 0x918 | 40 B | LVTS 温度传感器校准 |
| `phy_calibration_p0` | 0x940 | 16 B | GSW PHY0（LAN4） |
| `phy_calibration_p1` | 0x954 | 16 B | GSW PHY1（LAN3） |
| `phy_calibration_p2` | 0x968 | 16 B | GSW PHY2（LAN2） |
| `phy_calibration_p3` | 0x97c | 16 B | GSW PHY3（LAN1） |

### 0.11 pinctrl 引脚组清单

> 从 `mt7988a.dtsi` 第 306-601 行提取。★ = 本设备使用。

**本设备使用的引脚组**：

| pinctrl | groups | 用途 |
|---------|--------|------|
| ★ `mdio0_pins` | `mdc_mdio0` | ETH MDIO 总线 |
| ★ `i2c0_pins` | `i2c0_1` | I2C0 → RT5190A |
| ★ `gbe0_led0_pins` | `gbe0_led0` | LAN4 LED |
| ★ `gbe1_led0_pins` | `gbe1_led0` | LAN3 LED |
| ★ `gbe2_led0_pins` | `gbe2_led0` | LAN2 LED |
| ★ `gbe3_led0_pins` | `gbe3_led0` | LAN1 LED |
| ★ `i2p5gbe_led0_pins` | `2p5gbe_led0` | WAN LED |
| ★ `uart0_pins` | `uart0` | 调试串口 |
| ★ `spi0_flash_pins` | `spi0`, `spi0_wp_hold` | SPI NAND Flash |
| ★ `pcie0_1_pins`（设备自定义） | `pcie_2l_0_pereset`, `pcie_clk_req_n0_0` | PCIe0 → MT7992 |
| ★ `button_pins`（设备自定义） | `GPIO_WPS`, `GPIO_RESET` | 按键 |

**平台定义但本设备未使用的引脚组**：
`pcie0_pins`（含 wake_n0_0）、`pcie1/2/3_pins`、`snfi_pins`、`spi0/1/2_pins`、uart1/2 系列、`mmc0` 系列、i2c1/2 系列。

### 0.12 中断分配速查

| 外设 | GIC_SPI | 说明 |
|------|---------|------|
| bch | 120 | NAND BCH ECC |
| snand | 121 | SPI NAND 控制器 |
| uart0/1/2 | 123/124/125 | 串口 |
| i2c0/1/2 | 136/144/145 | I2C |
| lvts | 138 | 温度传感器 |
| spi0/1/2 | 140/141/142 | SPI |
| mmc0 | 143 | eMMC/SD |
| **pcie0** | **168** | **MT7992 WiFi** |
| pcie1 | 169 | 未用 |
| pcie2 | 170 | 未用 |
| pcie3 | 171 | 未用 |
| ssusb1 | 172 | USB1 |
| ssusb0 | 173 | USB0 |
| eth FE 0-3 | 189-192 | 以太网 FE 中断 |
| eth PDMA 0-3 | 196-199 | 以太网 PDMA 中断 |
| wed0 | 205 | WED0 |
| wed1 | 206 | WED1 |
| switch | 209 | GSW 交换芯片 |
| wo_ccif0 | 211 | WOCPU0 CCIF |
| wo_ccif1 | 212 | WOCPU1 CCIF |
| wo_ccif2 | 213 | WOCPU2 CCIF（与 crypto 共用） |
| crypto global | 213 | EIP197b global |
| crypto ring0-3 | 214-217 | EIP197b ring |
| watchdog | 110 | 看门狗 |
| pinctrl | 225 | GPIO 中断 |

---

## 1. MT7988A 通用 DTSI 结构

### 1.1 包含关系总图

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

**关键事实**：`v2.dts` 第 7 行 `#include "mt7988d-tplink-tl-7dr7230-v1.dts"`，因此 v2 的端口 label、`openwrt,netdev-name`、`mtketh-wan` 全部继承 v1。v2 只覆盖两个 status LED 的 GPIO。

### 1.2 各文件职责

| 文件 | 职责 |
|---|---|
| `mt7988a.dtsi` | MT7988A SoC 基线：CPU/CCI/时钟/pinctrl/UART/SPI/I2C/PCIe/USB/ethernet/switch/WED/thermal 等 |
| `mt7988d-tplink-tl-7dr-common.dtsi` | v1/v2 共享：内存、按键、LED、以太网、PCIe/WiFi、SPI NAND 分区、I2C/RT5190A、thermal cooling、wbsys disable、删除 cpu@3 |
| `mt7988d-tplink-tl-7dr7230-v1.dts` | v1 专用：model/compatible、gmac1=WAN、4 GSW LAN label 覆盖、hnat wan 指定 |
| `mt7988d-tplink-tl-7dr7230-v2.dts` | v2 专用（20 行）：model/compatible、覆盖两个 LED 的 GPIO 和活跃电平 |
| `mt7988d-tplink-tl-7dr7230-rev1.0-sp2.dts` | 早期原型板：独立完整 DTS，不依赖 common.dtsi；有额外 gmac2 + Airoha PHY、bootargs、NMBM 风格 rootdisk |

### 1.3 MT7988A dtsi 中的关键节点

#### 1.3.1 switch (GSW) 节点

```dts
// mt7988a.dtsi
switch: switch@15020000 {
    compatible = "mediatek,mt7988-switch";
    reg = <0 0x15020000 0 0x8000>;
    interrupt-controller;
    #interrupt-cells = <1>;
    interrupt-parent = <&gic>;
    interrupts = <GIC_SPI 209 IRQ_TYPE_LEVEL_HIGH>;
    resets = <&ethwarp MT7988_ETHWARP_RST_SWITCH>;
    #address-cells = <1>;
    #size-cells = <1>;

    ports {
        #address-cells = <1>;
        #size-cells = <0>;

        gsw_port0: port@0 { reg = <0>; label = "lan0"; phy-mode = "internal"; phy-handle = <&gsw_phy0>; };
        gsw_port1: port@1 { reg = <1>; label = "lan1"; phy-mode = "internal"; phy-handle = <&gsw_phy1>; };
        gsw_port2: port@2 { reg = <2>; label = "lan2"; phy-mode = "internal"; phy-handle = <&gsw_phy2>; };
        gsw_port3: port@3 { reg = <3>; label = "lan3"; phy-mode = "internal"; phy-handle = <&gsw_phy3>; };

        port@6 {
            reg = <6>;
            ethernet = <&gmac0>;
            phy-mode = "internal";
            fixed-link { speed = <10000>; full-duplex; pause; };
        };
    };

    mdio {
        gsw_phy0: ethernet-phy@0 { reg = <0>; ... nvmem-cells = <&phy_calibration_p0>; };
        gsw_phy1: ethernet-phy@1 { reg = <1>; ... nvmem-cells = <&phy_calibration_p1>; };
        gsw_phy2: ethernet-phy@2 { reg = <2>; ... nvmem-cells = <&phy_calibration_p2>; };
        gsw_phy3: ethernet-phy@3 { reg = <3>; ... nvmem-cells = <&phy_calibration_p3>; };
    };
};
```

#### 1.3.2 gmac0 / gmac1 节点

```dts
// mt7988a.dtsi
gmac0: mac@0 { ... };  // 开关内部连接到 switch port@6，fixed-link 10G

gmac1: mac@1 {
    compatible = "mediatek,eth-mac";
    reg = <1>;
    status = "disabled";
    pcs-handle = <&sgmiipcs1>, <&usxgmiisys1>;
    phys = <&xfi_tphy1>;
};
```

#### 1.3.3 pcie0 节点

```dts
// mt7988a.dtsi
pcie0: pcie@11300000 {
    compatible = "mediatek,mt7988-pcie", "mediatek,mt7986-pcie", "mediatek,mt8192-pcie";
    reg = <0 0x11300000 0 0x2000>;
    linux,pci-domain = <0>;
    interrupts = <GIC_SPI 168 IRQ_TYPE_LEVEL_HIGH>;
    bus-range = <0x00 0xff>;
    ranges = <0x81000000 0 0x30000000 0 0x30000000 0 0x00200000>,  /* IO */
             <0x82000000 0 0x30200000 0 0x30200000 0 0x07e00000>;  /* MEM */
    clocks = <&infracfg CLK_INFRA_PCIE_PIPE_P0>,
             ...
    status = "disabled";
};
```

pcie0 关键默认属性：

| 属性 | 值 | 说明 |
|------|-----|------|
| `compatible` | 三重 fallback 链 | 驱动按 fallback 匹配 |
| `reg` | `0x11300000` size `0x2000` | PCIe MAC 寄存器基址 |
| `ranges` | IO `0x30000000` + MEM `0x30200000` | 映射到 CPU 地址空间 |
| `clocks` | `pl_250m`, `tl_26m`, `peri_26m`, `top_133m`, `pextp_clk` | 全由 `infracfg`/`topckgen` 提供 |
| `interrupt-map` | 4 个 INT 映射到 `pcie_intc0` | 传统 MSI/INTx |

MT7988A 支持 4 个 PCIe + 2 个 USB；MT7988D 仅支持 2 个 PCIe + 1 个 USB：
- pcie0: `pcie@11300000` - Gen3 2 lanes, domain 0
- pcie3: `pcie@11290000` - Gen3 1 lane, domain 2
- ssusb1: `usb@11200000`（仅 U2 + U3）

TL-7DR7230 v2 只启用 pcie0，其余保持 disabled。

#### 1.3.4 int_2p5g_phy 节点

```dts
// mt7988a.dtsi
int_2p5g_phy: ethernet-phy@15 {
    compatible = "ethernet-phy-ieee802.3-c45";
    reg = <15>;
    phy-mode = "internal";
    ...
};
```

### 1.4 引脚复用（pinctrl）汇总

来自 mt7988a.dtsi 的关键 pinctrl 定义：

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

### 1.5 时钟节点速查

| 节点 | 地址 | 说明 |
|---|---|---|
| `clk40m` | — | 40 MHz 固定时钟（XTAL） |
| `infracfg` | `0x10001000` | 基础设施时钟/复位 |
| `topckgen` | `0x1001b000` | 顶层时钟 |
| `apmixedsys` | `0x1001e000` | PLL 时钟 |
| `mcusys` | `0x100e0000` | MCU 时钟 |
| `ethwarp` | `0x15031000` | 以太网 warp 时钟 |
| `ethsys` | `0x15000000` | 以太网系统时钟/复位 |
| `xfi_pll` | `0x11f40000` | XFI PLL 时钟 |
| `sgmiisys0` | `0x10060000` | SGMII0 PCS |
| `sgmiisys1` | `0x10070000` | SGMII1 PCS |

### 1.6 CPU / 内存 / reserved-memory

- **CPU**：dtsi 默认 4 核 Cortex-A73；设备 DTS 删除 cpu@3 → 实际 3 核。
- **OPP 表**：800/1100/1500/1800 MHz，850~900 mV。
- **内存**：512 MB DDR @ 0x40000000（v1 用 DDR4，v2 用 DDR3，这由 BL2 preloader 管理，不在 DTS 体现）。
- **reserved-memory**：secmon_reserved（320 KB @ 0x43000000）+ WED 相关区域。补丁 9993 将 `wmcpu_emi` 地址从 0x47cc0000 改为 0x50000000，并给各 reserved-memory 节点添加 compatible 属性。

### 1.7 NAND 分区布局

SPI NAND 挂在 `spi0` 上，`spi-max-frequency = 52000000`，4-bit 总线宽度。

| 分区 | label | offset | size | 说明 |
|---|---|---|---|---|
| 0 | `bl2` | `0x000000` | `0x100000` (1 MB) | ATF BL2 preloader |
| 1 | `u-boot-env` | `0x100000` | `0x080000` (512 KB) | U-Boot 环境变量 |
| 2 | `factory` | `0x180000` | `0x400000` (4 MB) | 出厂校准数据 |
| 3 | `fip` | `0x580000` | `0x200000` (2 MB) | BL31 + U-Boot FIP |
| 4 | `ubi` | `0x780000` | `0x7080000` (112.5 MB) | UBI 卷（含 FIT 内核） |

factory 分区 nvmem-layout：

| nvmem cell | offset | size | compatible | 说明 |
|---|---|---|---|---|
| `eeprom_factory_0` | `0x0` | `0x10000` (64 KB) | — | WiFi EEPROM 数据 |
| `macaddr_factory_1e001c` | `0x1e001c` | `0x6` | `mac-base` | 基础 MAC 地址 |

### 1.8 v1 vs v2 关键硬件差异

**v2 相对 v1 只有 3 处 DTS 变化**：

1. **model/compatible**：v1 → v2
2. **红色 LED**：GPIO 53 ACTIVE_HIGH → GPIO 28 ACTIVE_LOW
3. **绿色 LED**：GPIO 54 ACTIVE_HIGH → GPIO 54 ACTIVE_LOW

**v1/v2 DDR 类型不同**：v1 用 DDR4，v2 用 DDR3，这由 BL2 preloader 管理（`spim-nand-ddr3` vs `spim-nand-ddr4`），不在 DTS 体现。如果 v2 设备误刷 v1 的 BL2，内存初始化失败，设备无法启动。

v2 继承 v1 的所有其他配置（gmac1 WAN、4 个 LAN 口、hnat、端口 label 等）。

### 1.9 编译产物（来自 filogic_a73.mk）

| 设备 | DTS | BL2 类型 | BL31-U-Boot |
|---|---|---|---|
| v1 | `mt7988d-tplink-tl-7dr7230-v1` | `spim-nand-ddr4` | `tplink_tl-7dr7230-v1` |
| v2 | `mt7988d-tplink-tl-7dr7230-v2` | `spim-nand-ddr3` | `tplink_tl-7dr7230-v2` |
| rev1.0-sp2 | `mt7988d-tplink-tl-7dr7230-rev1.0-sp2` | 无 ARTIFACTS | 额外含 `kmod-phy-airoha-en8811h airoha-en8811h-firmware` |

---

## 2. TL-7DR7230 v2 覆盖配置

### 2.1 v1/v2/common.dtsi 关系

```
common.dtsi（共享：内存、按键、LED默认、以太网、PCIe/WiFi、SPI NAND、I2C/RT5190A、thermal、wbsys disable、cpu@3删除）
  └── v1.dts（model、gmac1→WAN、4 GSW port label反序、hnat、2.5G LED function=WAN）
        └── v2.dts（model、LED GPIO/电平覆盖）
```

### 2.2 LED 覆盖

v1 / common.dtsi 默认：

| LED | 颜色 | GPIO | 活跃电平 |
|---|---|---|---|
| `led_status_red` | RED | `pio 53` | HIGH |
| `led_status_green` | GREEN | `pio 54` | HIGH |

v2 覆盖：

| LED | GPIO | 活跃电平 | 说明 |
|---|---|---|---|
| `led_status_green` | `pio 54` | **LOW** | 电平反转 |
| `led_status_red` | **`pio 28`** | **LOW** | 引脚从 53→28，电平反转 |

LED aliases（common.dtsi）：

| alias | 指向 |
|---|---|
| `led-boot` | `led_status_red` |
| `led-failsafe` | `led_status_red` |
| `led-running` | `led_status_green` |
| `led-upgrade` | `led_status_green` |

### 2.3 按键

| 按键 | linux,code | GPIO | 活跃电平 |
|---|---|---|---|
| `mesh` | `BTN_9` | `pio 14` | LOW |
| `reset` | `KEY_RESTART` | `pio 13` | LOW |

### 2.4 Switch 端口 label 重命名

v1.dts 对通用 DTSI 的 switch 端口 label 进行覆盖（v2 继承）：

```dts
&gsw_port0 { label = "lan4"; };
&gsw_port1 { label = "lan3"; };
&gsw_port2 { label = "lan2"; };  // 保持
&gsw_port3 { label = "lan1"; };
```

| switch 物理端口 | 通用 DTSI label | v1/v2 覆盖后 label | 外部丝印 |
|---|---|---|---|
| port@0 | `lan0` | `lan4` | LAN4 |
| port@1 | `lan1` | `lan3` | LAN3 |
| port@2 | `lan2` | `lan2` | LAN2 |
| port@3 | `lan3` | `lan1` | LAN1 |
| port@6 | — | — | CPU 口 |

端口编号反序（0→lan4, 3→lan1），通常是因为 PCB 布局中物理端口顺序与 SoC 端口编号相反。

### 2.5 gmac1 覆盖为 WAN 口

common.dtsi 中 gmac1 启用并绑定内置 2.5G PHY：

```dts
&gmac1 {
    phy-mode = "internal";
    phy-connection-type = "internal";
    phy = <&int_2p5g_phy>;
    status = "okay";
};
```

v1.dts 进一步覆盖（v2 继承）：

```dts
&gmac1 {
    nvmem-cells = <&macaddr_factory_1e001c 1>;
    nvmem-cell-names = "mac-address";
    openwrt,netdev-name = "wan";
};
```

### 2.6 wbsys 禁用

补丁 9993 在 `mt7988a.dtsi` 中注入了 `wbsys@18000000`（compatible = `"mediatek,wbsys"`，默认 `status = "okay"`，chip_id = `0x7981`）。该节点会被 `pci_mediatek_rbus.c` 虚拟成一个 RBUS PCI host controller，扫描出一个假的 PCI 设备。TL-7DR7230 v2 通过 PCIe0 外接 MT7992，不需要此内部 RBUS 控制器：

```dts
// common.dtsi
&wbsys {
    status = "disabled";
};
```

**禁用的 3 条根因**：
1. **设备不存在**：WiFi7 全经由 PCIe0 外接 MT7992
2. **资源/驱动冲突**：虚假的 `14c3:7981` 与真实的 `14c3:7992` 可能发生意外匹配
3. **EEPROM 错位**：若 wbsys 也声明 `nvmem-cells = <&eeprom_factory_0>`，会与 MT7992 共享 factory 偏移，但二者 e2p 布局/MAC 偏移不同

**注意**：wbsys 的 `chip_id = <0x7981>`（MT7981），但 SoC 是 MT7988D；且 wbsys 使用 GIC_SPI 213-216，与 crypto 节点的 213-217 冲突。common.dtsi 禁用规避了此问题。

### 2.7 CPU 核心数覆盖

```dts
&cpus {
    /delete-node/ cpu@3;
};
```

MT7988D 实际为 3 核 Cortex-A73。

### 2.8 稳压器（RT5190A PMIC）

通过 I2C0 挂载，地址 0x64：

| 稳压器 | 电压 | boot-on | always-on | 用途 |
|---|---|---|---|---|
| buck1 | 5090 mV | 是 | 是 | 主供电 |
| buck2 (vcore) | 600~1400 mV | 是 | 是 | SoC 核心 |
| buck3 (vproc) | 600~1400 mV | 是 | 否 | CPU proc-supply |
| buck4 | 850 mV | 是 | 是 | — |
| ldo | 1200 mV | 是 | 是 | — |

供电链：`rt5190_buck3 → cpu0/cpu1/cpu2/cci proc-supply`；`rt5190_buck1 → vin2/vin3/vin4`。RT5190A 中断引脚被注释（`/*interrupts-extended = <&gpio26 0 IRQ_TYPE_LEVEL_LOW>;*/`）。

---

## 3. PCIe0 + MT7992 接入

### 3.1 完整配置

```dts
// common.dtsi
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

### 3.2 逐项说明

| 字段 | 含义 | 排错要点 |
|------|------|----------|
| `&pcie0` | MT7988A dtsi 中 `pcie@11300000`，domain 0 | 确认不是 pcie1/2/3，否则 MT7992 会出现在错误 domain |
| `pinctrl-0 = <&pcie0_1_pins>` | 使用 `pcie_2l_0_pereset` + `pcie_clk_req_n0_0` group | 引脚复用必须正确，GPIO 被其他功能占用会导致 PERST/CLKREQ 无效 |
| `reset-gpios = <&pio 7 GPIO_ACTIVE_LOW>` | PERST# 由 GPIO_7 控制 | GPIO 编号错误会导致设备无法退出 reset |
| `pcie@0,0` | PCIe root port 下的 bus 0, device 0, function 0 | MT7992 在 PCIe 拓扑中的位置 |
| `mt7992@0,0` | MT7992 设备节点 | 子节点名必须让 WiFi 驱动 probe 到（无显式 compatible，通过 PCIe ID 自动匹配） |
| `nvmem-cells = <&eeprom_factory_0>` | 从 factory 分区取 EEPROM/e2p | e2p 缺失会导致随机 MAC 或 SKU 错误 |
| `band@0` / `band@1` | 两个 band 的 MAC 来源 | band1 MAC = base + 1 |

### 3.3 pcie0_1_pins 定义

```dts
pcie0_1_pins: pcie0-pins-g1 {
    mux {
        function = "pcie";
        groups = "pcie_2l_0_pereset", "pcie_clk_req_n0_0";
    };
};
```

只声明了 PERST 和 CLKREQ，未声明 WAKE#（`pcie_wake_n0_0`）。如果后续需要 WoWLAN，可能要补 WAKE 引脚。

### 3.4 PCIe 引脚复用对比

| pinctrl | groups | 说明 |
|---|---|---|
| `pcie0_pins`（dtsi 默认） | `pcie_2l_0_pereset`, `pcie_clk_req_n0_0`, `pcie_wake_n0_0` | 全功能 |
| `pcie0_1_pins`（设备自定义） | `pcie_2l_0_pereset`, `pcie_clk_req_n0_0` | 缺 WAKE# |

### 3.5 PERST 100ms 补丁

**为什么需要**：PCIe CEM spec 2.2.1，PERST# deassertion 需要延迟 `TPVPERL`（100ms），让下游设备电源和参考时钟稳定。MT7992 电源域复杂，PERST# 过早释放会导致 link training 失败、配置空间全 0xff、probe 超时。

两个补丁：

| 补丁 | 源文件 | 修改点 |
|------|--------|--------|
| `601-PCI-mediatek-Assert-PERST-for-100ms-for-power-and-cl.patch` | `drivers/pci/controller/pcie-mediatek.c` | `mtk_pcie_startup_port_v2()` 中 PHY/PE/PIPE/MAC reset 前 `msleep(100)` |
| `611-pcie-mediatek-gen3-PERST-for-100ms.patch` | `drivers/pci/controller/pcie-mediatek-gen3.c` | reset 拆两步：先 deassert MAC/PHY/Bridge → `msleep(100)` → 再 deassert `PCIE_PE_RSTB` |

TL-7DR7230 v2 走 `pcie0`（domain 0）+ MT7988-pcie 兼容链，实际生效的是 `611`。

### 3.6 Coherent DMA 补丁

补丁 `710-pci-pcie-mediatek-add-support-for-coherent-DMA.patch` 通过 DTS 属性 `dma-coherent`、`mediatek,hifsys`、`mediatek,cci-control` 开启 CCI（Cache Coherent Interconnect），让 PCIe 设备与 CPU 之间 DMA 不需要软件刷 cache。

**对 MT7992 的影响**：
- **性能**：高并发 WiFi7 流量下吞吐和 CPU 占用都依赖一致性 DMA
- **正确性**：与 WED 卸载强相关，若一致性弱，CPU 看到的描述符可能滞后，ring 卡死或丢包
- **当前状态**：MT7988A dtsi 的 pcie0 默认没有 `dma-coherent`，本仓也未补。建议先确认 link up + 基本吞吐，再按需引入

### 3.7 常见 Probe 失败原因

| 现象 | 可能原因 |
|------|----------|
| `lspci` 完全看不到 MT7992 | PERST GPIO 错误、时钟未出、PCIE PHY 未初始化、引脚复用冲突、`pcie0` DTS `status` 非 `okay` |
| `lspci` 有设备但 config space 全 `0xff` | PERST 100ms 不足、link training 失败、参考时钟抖动 |
| `lspci` 能看到设备但 WiFi 驱动不 probe | `mt7992@0,0` 子节点缺失或 `nvmem-cells` 错误 |
| WiFi 驱动 probe 但 MAC 随机 | `macaddr_factory_1e001c` 偏移错误、e2p 提取失败 |
| WiFi 吞吐极低 / WED 异常 | coherent DMA 未开启、PERST 时序不够 |
| 高负载下 AER 报错 | 电源/时钟不稳定、PERST 100ms 补丁未生效 |

### 3.8 PCIe Probe 排查命令链（按优先级 A→E）

**A. PCIe 控制器是否起来 + 设备是否枚举**
```bash
lspci -nnk                           # 看到 14c3:7992 即枚举成功
lspci -tv
dmesg | grep -iE 'pcie|mtk_pcie|pci 0000'
```

**B. Link 状态**
```bash
lspci -vv -s 00:00.0 | grep -iE 'LnkSta|LnkCap'
cat /sys/kernel/debug/pci/0000:00:00.0/link 2>/dev/null
```

**C. DTS 子节点**
```bash
cat /proc/device-tree/soc/pcie@11300000/status
cat /proc/device-tree/soc/pcie@11300000/pcie@0,0/mt7992@0,0/status 2>/dev/null \
    || echo "no mt7992 child node"
```

**D. nvmem / MAC**
```bash
cat /sys/bus/nvmem/devices/*1e001c*/nvmem | hexdump -C | head
cat /sys/class/net/{ra0,rai0}/address 2>/dev/null
ls -l /lib/firmware/e2p && hexdump -C /lib/firmware/e2p | head
```

**E. PERST GPIO / 物理层兜底**
```bash
cat /sys/kernel/debug/gpio | grep -iE 'pcie|perst'
dmesg | grep -iE 'mt7992|mt76|wifi7'
dmesg | grep -i AER
```

### 3.9 v8.1 实机首跑 PCIe 验证 5 步

1. `dmesg | grep -iE 'mtk_pcie|pcie-mediatek' | head -20` — 期望看到 `PCIe link up`
2. `lspci -nnk` — 期望出现 `[14c3:7992]`
3. `lspci -vv -s 00:00.0 | grep -iE 'LnkSta|LnkCap'` — 期望 Gen3 x2
4. `dmesg | grep -iE 'mt7992|mt7996|mt_wifi7' | head -20` — 期望驱动加载日志
5. `cat /sys/class/net/ra0/address /sys/class/net/rai0/address` — 期望 MAC 来自 factory

5 步全过，MT7992 PCIe + 驱动 probe 成功。

---

## 4. 以太网 DSA 端口拓扑

### 4.1 拓扑总览

```
┌─────────────────────────────────────────────────────────────┐
│                       MT7988D SoC                            │
│  ┌─────────────┐      ┌───────────────────────────────┐    │
│  │  gmac0      │◄────►│  switch@15020000 (mt7988-switch)│   │
│  │  10G fixed  │      │  ├─ port@0 → gsw_phy0 → LAN4   │   │
│  │  link       │      │  ├─ port@1 → gsw_phy1 → LAN3   │   │
│  └─────────────┘      │  ├─ port@2 → gsw_phy2 → LAN2   │   │
│                       │  ├─ port@3 → gsw_phy3 → LAN1   │   │
│  ┌─────────────┐      │  └─ port@6 → gmac0 (CPU port)   │   │
│  │  gmac1      │◄────►└──────────────────────────────────┘   │
│  │  internal   │                                            │
│  │  phy-mode   │      ┌────────────────────────────────┐    │
│  └─────────────┘      │  int_2p5g_phy (ethernet-phy@15)│    │
│        │              │  内置 2.5G PHY                   │    │
│        ▼              └────────────────────────────────┘    │
│       WAN                                                  │
└─────────────────────────────────────────────────────────────┘
```

- **LAN**：4 个千兆口通过内置 GSW switch 连接到 `gmac0`（CPU port @ port 6）
- **WAN**：1 个 2.5G 口通过 `gmac1` + `int_2p5g_phy` 直连 SoC 内置 PHY

### 4.2 DSA 接口名生成链

```
mt7988a.dtsi（GSW switch / mdio / gmac0/gmac1/int_2p5g_phy）
  └── common.dtsi（gmac1 → int_2p5g_phy, okay）
        └── v1.dts（label覆盖、openwrt,netdev-name="wan"、hnat覆盖）
              └── v2.dts（继承全部）
                    └── 内核 DSA / driver 注册 net_device
                          ├── DSA 子接口名 = port.label（lan1/lan2/lan3/lan4）
                          └── gmac1 通过 openwrt,netdev-name 覆盖为 "wan"
```

### 4.3 完整端口对照表

| 物理 RJ45 丝印 | switch 端口 | dtsi label | 覆盖后 label | 内核 net_device 名 | UCI / netifd 名 |
|---|---|---|---|---|---|
| LAN1 | `port@3` | `lan3` | `lan1` | `lan1` | `lan1` |
| LAN2 | `port@2` | `lan2` | `lan2` | `lan2` | `lan2` |
| LAN3 | `port@1` | `lan1` | `lan3` | `lan3` | `lan3` |
| LAN4 | `port@0` | `lan0` | `lan4` | `lan4` | `lan4` |
| — | `port@6`（CPU） | — | — | `eth0` | DSA master |
| WAN (2.5G) | 不经 switch | — | — | `wan` | `wan` |

### 4.4 02_network 桥分配

两个 board.d 路径都有相同 case：

```sh
# target/linux/mediatek/filogic/base-files/etc/board.d/02_network
# target/linux/mediatek/filogic_a73/base-files/etc/board.d/02_network

tplink,tl-7dr7230-v1|\
tplink,tl-7dr7230-v2)
    ucidef_set_interfaces_lan_wan "lan1 lan2 lan3 lan4" "wan"
    ;;
```

| 角色 | 接口集合 | 网桥 | 硬件路径 |
|---|---|---|---|
| LAN | `lan1 lan2 lan3 lan4` | `br-lan`（netifd 自动建） | DSA switch port@3~@0 → `eth0`（CPU） |
| WAN | `wan` | 单口 | `gmac1` → `int_2p5g_phy` |

默认回退配置（board 匹配失败时）：

```sh
*)
    ucidef_set_interfaces_lan_wan "lan1 lan2 lan3 lan4" wan
    ;;
```

回退配置与本设备 case 一致，但 `mediatek_get_switch_type()` 通配 `mediatek,mt7988*` 回退给 `lan0 lan1 lan2 lan3 eth2` + `eth1`，与 v8.1 实际命名不一致。因此 `/tmp/sysinfo/board_name` 必须正确输出 `tplink,tl-7dr7230-v2`。

### 4.5 gmac1 + int_2p5g_phy WAN 路径

```dts
// v1.dts（v2 继承）
&gmac1 {
    phy-mode = "internal";
    phy-connection-type = "internal";
    phy = <&int_2p5g_phy>;
    nvmem-cells = <&macaddr_factory_1e001c 1>;
    nvmem-cell-names = "mac-address";
    openwrt,netdev-name = "wan";
    status = "okay";
};
```

| 字段 | 含义 |
|---|---|
| `phy-mode = "internal"` | 不通过外部 MDIO，走内部 pbus |
| `phy = <&int_2p5g_phy>` | 绑定到 `ethernet-phy@15` |
| `openwrt,netdev-name = "wan"` | 内核 net_device 名为 `wan`，不依赖 udev rename |
| `nvmem-cells = <&macaddr_factory_1e001c 1>` | WAN MAC = base + 1 |

**WAN 路径数据流**：外部 RJ45 → int_2p5g_phy → gmac1 → eth 控制器 → HNAT/PPE → br-lan / CPU

### 4.6 GSW PHY LED 配置

| PHY | pinctrl | LED | 颜色 | v1 状态 | v2 状态 |
|---|---|---|---|---|---|
| `gsw_phy0` | `gbe0_led0_pins` | `gsw_phy0_led0` | GREEN | okay | okay |
| `gsw_phy1` | `gbe1_led0_pins` | `gsw_phy1_led0` | GREEN | okay | okay |
| `gsw_phy2` | `gbe2_led0_pins` | `gsw_phy2_led0` | GREEN | okay | —（未配置） |
| `gsw_phy3` | `gbe3_led0_pins` | `gsw_phy3_led0` | GREEN | okay | —（未配置） |

### 4.7 2.5G PHY LED

| 对象 | pinctrl | LED | 颜色 | 状态 |
|---|---|---|---|---|
| `int_2p5g_phy` | `i2p5gbe_led0_pins` | `i2p5gbe_led0` | GREEN | okay |

v1 将 `i2p5gbe_led0` 的 function 设为 `LED_FUNCTION_WAN`（v2 继承）。

### 4.8 接口名错位的连锁影响

**场景 A — DSA port label 写错**（例如忘了覆盖 `&gsw_port0`）：
- 通用 DTSI label 是 `lan0/lan1/lan2/lan3`，覆盖失败后 4 个 LAN 子接口仍叫 `lan0..lan3`
- 02_network 写的是 `"lan1 lan2 lan3 lan4"`，`lan4` 不存在导致 br-lan 只有 3 个 slave；`lan0` 不在桥成员里导致物理 LAN4 口变成游离设备

**场景 B — 02_network 重命名失败**：
- `mediatek,mt7988*` 通配回退给 `lan0 lan1 lan2 lan3 eth2` + `eth1`，与 v8.1 实际命名不一致
- br-lan 加入 `lan0..lan3` 但实际接口是 `lan1..lan4`；WAN 设为 `eth1` 但实际 WAN 是 `wan`
- 修复：确保 `/tmp/sysinfo/board_name` 输出 `tplink,tl-7dr7230-v2`

**场景 C — DTS `&hnat { mtketh-wan = ?; }` 写错**：
- 若没覆盖（用默认 `eth1`）：`IS_WAN(wan)` = false，所有 WAN 流量不进 PPE BIND
- 本仓 v1.dts `mtketh-wan = "wan"` 已正确，v2 继承

**场景 D — bridge-vlan 启用与否**：
- 本仓默认不开 `vlan_filtering`，所有 `lan1..lan4` 走透传
- 若手动启用，需要 mt7988-switch DSA 驱动支持 VLAN tagged 端口

**场景 E — 2.5G PHY 固件缺失或 `CONFIG_WARP_CHIPSET` 错**：
- 若 `CONFIG_WARP_CHIPSET=mt7987`：固件包安装 mt7987 路径，`request_firmware()` 找不到，WAN PHY MCU 不启动，wan 设备 link down 或只能 1G

### 4.9 rev1.0-sp2 差异

rev1.0-sp2 的 gmac1 做 LAN3（label = `lan3`），gmac2 通过 `2500base-x` + 外挂 Airoha EN8811H PHY（phy@13）做 WAN。这是早期原型板的架构，与 v1/v2 不同：

| 差异 | v1/v2 | rev1.0-sp2 |
|---|---|---|
| gmac1 用途 | WAN (netdev-name="wan") | LAN3 (label="lan3") |
| gmac1 MAC | factory+1e001c idx 1 | factory+1e001c idx 0 |
| gmac2 | disabled | 启用 (2500base-x, Airoha PHY) |
| GSW port 数量 | 4 (lan1~lan4) | 2 (lan1, lan2) |
| GSW port label | 反序 | 正序 |

---

## 5. HNAT 节点 DTS 配置

### 5.1 DTS 节点定义

```dts
// 由 9991-dsa-hnat.patch 注入 mt7988a.dtsi
hnat: hnat@15000000 {
    compatible = "mediatek,mtk-hnat_v5";
    reg = <0 0x15100000 0 0x80000>;
    resets = <&ethsys 0>;
    reset-names = "mtketh";
    mtketh-wan = "eth1";
    mtketh-lan = "lan";
    mtketh-lan2 = "eth2";
    mtketh-max-gmac = <3>;
    mtketh-ppe-num = <3>;
    ext-devices-prefix = "usb","wwan","rmnet","eth3","eth4","phy";
};
```

```dts
// v1.dts 覆盖（v2 继承）
&hnat {
    mtketh-wan = "wan";
};
```

### 5.2 TL-7DR7230 v2 最终生效值

| 字段 | dtsi 默认 | v2 有效值 | 驱动用途 |
|---|---|---|---|
| `mtketh-wan` | `"eth1"` | `"wan"` | `IS_WAN(dev)` 前缀匹配 |
| `mtketh-lan` | `"lan"` | `"lan"` | `IS_LAN(dev)` 前缀匹配（覆盖 lan1~lan4） |
| `mtketh-lan2` | `"eth2"` | `"eth2"` | 未使用 |
| `mtketh-max-gmac` | `<3>` | `<3>` | 物理 GMAC 数量上限 |
| `mtketh-ppe-num` | `<3>` | `<3>` | PPE 实例数（NETSYS V3） |
| `mtketh-ppd` | 未设置 | 未设置 | 回退为 `"eth0"`（DSA master） |
| `ext-devices-prefix` | `"usb","wwan","rmnet","eth3","eth4","phy"` | 不变 | `ext_if_prefix[]` |

### 5.3 ETH 侧设备分类（IS_* 宏映射）

| 设备名 | 命中宏 | 路径 |
|---|---|---|
| `wan` | `IS_WAN`（前缀 `"wan"`，长度 3） | HNAT WAN 端口 |
| `lan1/2/3/4` | `IS_LAN`（前缀 `"lan"`，长度 3） | DSA 子接口，进 br-lan 后由 `IS_BR` 间接命中 |
| `br-lan` | `IS_BR`（前缀 `"br"`，长度 2） | bridge 路径 |
| `eth0` | `IS_PPD`（前缀 `"eth0"`，长度 4） | DSA master / PPE 默认设备 |
| `eth1/eth2` | `IS_WAN`/`IS_LAN2`（默认 dtsi 值） | 本设备已覆盖 `mtketh-wan="wan"`，eth1 不会被认为 WAN |
| `ra*/rai*/rax*` | `IS_WHNAT`（通过 `wifi_hook_if[]` 命中） | WiFi 侧 |
| USB/WWAN/eth3/eth4/rmnet/phy | `IS_EXT`（通过 `ext_if_prefix[]`） | 外部设备 |

**关键澄清**：ETH 侧 `lan*/wan/eth0` 不走 `ext_if[]`，而是走 `IS_*` 宏前缀匹配。`ext_if[]` 的设计目标是 USB 网卡 / WWAN modem / 额外以太网等非主路径设备。WiFi 侧 `ra*` 也不在 `ext_if_prefix[]`，而是通过 mt_wifi 主动调用 `ppe_dev_register_hook()` 注册到 `wifi_hook_if[]`。

### 5.4 命名不一致的影响

1. 如果 `02_network` 把 WAN 口命名为 `eth1` 但 DTS 中 `mtketh-wan = "wan"`，HNAT 会找不到 WAN 设备，NAT 流无法绑定到正确端口
2. 如果 `br-lan` 成员名与 `mtketh-lan` 预期不一致，PPD 路径回退到 CPU，出现 `g_ppdev or ppd_dev is NULL`
3. `ext-devices-prefix` 用于识别外部设备，TL-7DR7230 v2 的外部设备主要是 WiFi 接口（通过 WHNAT 动态注册）和 USB 网卡

---

## 6. MAC 地址分配

### 6.1 基础 MAC 来源

factory 分区偏移 `0x1e001c`（6 字节，compatible = `mac-base`）：

```dts
partition@180000 {
    label = "factory";
    ...
    nvmem-layout {
        macaddr_factory_1e001c: eeprom@1e001c {
            compatible = "mac-base";
            reg = <0x1e001c 0x6>;
            #nvmem-cell-cells = <1>;
        };
    };
};
```

### 6.2 MAC 分配表

| 设备/接口 | nvmem 引用 | MAC 值 |
|---|---|---|
| gmac0 / DSA LAN | `macaddr_factory_1e001c 0` | 基础 MAC（base） |
| WiFi band@0 (2.4G/5G) | `macaddr_factory_1e001c 0` | 基础 MAC（与 gmac0 相同） |
| gmac1 / WAN | `macaddr_factory_1e001c 1` | base + 1 |
| WiFi band@1 (6G) | `macaddr_factory_1e001c 1` | base + 1 |

**注意**：gmac1 与 mt7992 band@1 均指向 `macaddr_factory_1e001c + 1`，这是原厂配置，二者共享 `base + 1`。

### 6.3 与 EEPROM 的关系

- DTS 中的 `eeprom_factory_0`（`0x0 ~ 0x10000`，64 KB）是 nvmem 层面的 EEPROM 单元，用于 MAC / 开源驱动
- 闭源 `mt_wifi7` 实际通过 `request_firmware("e2p")` 读取 `/lib/firmware/e2p`，该文件大小为 `0x15c800`（由 `85_wifi_e2p` / `10-mt7992-e2p` 从 factory 分区提取），与 `eeprom_factory_0` 不是同一概念
- 如果 `/lib/firmware/e2p` 缺失或内容错误，驱动会 fallback 到默认 BIN，导致 MAC 变成 MTK 默认或随机地址

---

## 7. PHY Calibration 与固件

### 7.1 GSW PHY Calibration

```dts
gsw_phy0: ethernet-phy@0 {
    compatible = "ethernet-phy-ieee802.3-c22";
    reg = <0>;
    interrupts = <0>;
    phy-mode = "internal";
    nvmem-cells = <&phy_calibration_p0>;
    nvmem-cell-names = "phy-cal-data";
};
```

- 每个 GSW PHY（0~3）的校准数据来自 `efuse` 节点中的 `phy_calibration_p0`~`p3`
- 校准数据缺失时，PHY 可能无法正确协商速率或 VCM 异常，导致千兆/百兆不稳定

### 7.2 2.5G PHY 驱动与固件

#### 7.2.1 驱动补丁

`733-11-net-phy-add-driver-for-built-in-2.5G-ethernet-PHY-on.patch` 新增 `drivers/net/phy/mediatek/mtk-2p5ge.c`：

```c
#define MTK_2P5GPHY_ID_MT7988  (0x00339c11)
#define MT7988_2P5GE_PMB_FW        "mediatek/mt7988/i2p5ge-phy-pmb.bin"
#define MT7988_2P5GE_PMB_FW_SIZE   (0x20000)
#define MT7988_2P5GE_PMB_FW_BASE   (0x0f100000)
#define MT7988_2P5GE_MD32_EN_CFG_BASE  (0x0f0f0018)
```

#### 7.2.2 模块与固件包

| 组件 | 路径 | 备注 |
|---|---|---|
| 驱动源码 | `drivers/net/phy/mediatek/mtk-2p5ge.c` | C45 PHY 驱动 |
| 内核模块 | `mtk-2p5ge.ko` | `AUTOLOAD:=$(call AutoLoad,73,mtk-2p5ge)` |
| 固件包 | `mt798x-2p5g-phy-firmware-internal` | 安装到 `/lib/firmware/mediatek/mt7988/i2p5ge-phy-pmb.bin` |

#### 7.2.3 固件加载流程

1. `request_firmware()` 请求 `/lib/firmware/mediatek/mt7988/i2p5ge-phy-pmb.bin`
2. 如果 MCU 已运行（`MD32_EN` 置位），先复位 PHY
3. 通过 `phy_write_mmd()` 写 magic number 安全暂停 MCU
4. 把固件按 4 字节写入 `0x0f100000`（PMB 区域）
5. 清除再置位 `MD32_EN`，启动 MCU
6. `usleep_range(7000, 8000)` 等待 MCU 稳定
7. 配置 LED、downshift、link-up fix 等寄存器

#### 7.2.4 驱动要点

| 要点 | 说明 |
|---|---|
| 内部 pbus | 不通过 MDIO，直接 ioremap 写 PHY 固件寄存器 |
| MD32 MCU | 固件运行在 PHY 内部 MCU 上，`MD32_EN` 控制启停 |
| 不支持 HDX | `get_features()` 清除 100baseT_Half，驱动强制全双工 |
| 速率读取 | 通过 vendor specific `PHY_AUX_CTRL_STATUS` 解析 10/100/1000/2500 |
| 速率匹配 | 固件默认启用 rate adaptation，`RATE_MATCH_PAUSE` |

#### 7.2.5 CONFIG_WARP_CHIPSET 触发

固件包 Makefile `package/mtk/applications/mt798x-2p5g-phy-firmware-internal/Makefile`：

```make
if [ "$(CONFIG_WARP_CHIPSET)" = "mt7988" ]; then
    $(INSTALL_DIR) $(1)/lib/firmware/mediatek/mt7988
    cp ./files/mt7988/i2p5ge-phy-pmb.bin $(1)/lib/firmware/mediatek/mt7988/
fi
```

**重要**：`CONFIG_WARP_CHIPSET` 同时控制 WiFi WED warp 编译目标和 2.5G PHY 固件包，二者必须同步为 `mt7988`。若设为 `mt7987`，固件路径不对，WAN PHY MCU 不启动。

#### 7.2.6 2.5G PHY 补丁完整清单

核心驱动补丁（启动必需）：
- `733-01..09-net-phy-mediatek-*.patch`：MediaTek PHY 驱动框架重构
- `733-11-net-phy-add-driver-for-built-in-2.5G-ethernet-PHY-on.patch`：新增 mtk-2p5ge.c

backport 类补丁（增强 c45 / EEE / forced-speed 支持）：
- `999-1700..1723` 共 24 个补丁：EEE backport、c45 PHY backport、SFP/2500base-X 适配

附加补丁：
- `999-2760-net-phy-mediatek-add-i2p5g-support-for-mt7987.patch`：mt7987 i2p5g 支持（本设备不依赖）
- `999-2776-net-phy-mediatek-2p5ge-add-sysfs-support-and-fix-led.patch`：mt7988 2.5G PHY sysfs + LED 修复

#### 7.2.7 常见问题

| 现象 | 原因 |
|---|---|
| WAN 口不通 / 无法协商 | 固件 `i2p5ge-phy-pmb.bin` 缺失或大小不为 0x20000 |
| 只能协商 1G | 对端不支持 2.5G 或固件未正确加载 |
| LED 不亮 | `i2p5gbe_led0` pinctrl 或 function 未正确配置 |

---

## 8. 调试命令

### 8.1 网络接口

```bash
# 查看所有网络接口和 MAC
ip link show

# 查看 DSA switch 端口
ls /sys/class/net | grep -E '^(eth0|lan[1-4]|wan|br-lan)$'
bridge link show | awk '/master br-lan/ {print $2}' | sort

# 查看 PHY 状态
ethtool wan | grep -E 'Speed|Link'
ethtool lan1
ethtool -S wan
ethtool -m wan 2>/dev/null
```

### 8.2 2.5G PHY

```bash
# 查看固件是否加载
ls -l /lib/firmware/mediatek/mt7988/i2p5ge-phy-pmb.bin
dmesg | grep -iE '2p5ge|i2p5ge|mtk-2p5ge'

# 查看 gmac/switch 寄存器/统计
cat /sys/kernel/debug/eth0/gdm 2>/dev/null
cat /sys/class/net/wan/statistics/rx_packets
```

### 8.3 HNAT

```bash
# 查看 HNAT 接口注册
cat /sys/kernel/debug/hnat/hnat_setting | head
cat /proc/mtkhnat/mib 2>/dev/null
dmesg | grep -iE 'hnat.*(wan|lan|ppd|ext device prefix)'

# 查看 PPE 表项
cat /sys/kernel/debug/hnat/hnat_entry | grep -i bind | head
cat /sys/kernel/debug/hnat/hnat_stats
```

### 8.4 PCIe / MT7992

```bash
# 查看 PCIe 设备是否枚举到
lspci -nnk
lspci -tv
lspci -vv -s 00:00.0 | grep -iE 'LnkSta|LnkCap'

# 查看内核 PCIe 日志
dmesg | grep -iE 'pcie|mtk_pcie|mt7992|mt76'

# 查看 DTS 中 pcie0 状态
cat /proc/device-tree/soc/pcie@11300000/status | xargs echo

# 查看 PERST GPIO
cat /sys/kernel/debug/gpio | grep -iE 'pcie|perst'

# 查看 nvmem / MAC
cat /sys/bus/nvmem/devices/*1e001c*/nvmem | hexdump -C | head
cat /sys/class/net/ra0/address /sys/class/net/rai0/address 2>/dev/null

# 查看 e2p
ls -l /lib/firmware/e2p && hexdump -C /lib/firmware/e2p | head
```

### 8.5 系统配置

```bash
# 查看 board.d 生成的 UCI
uci show network
uci show network.lan
uci show network.wan

# 查看 dmesg 中 eth/switch/phy 日志
dmesg | grep -i "mt7988-eth\|mt7988-switch\|mtk-2p5ge\|hnat"

# 重启网络
/etc/init.d/network restart
```

---

## 9. 常见故障排查

### 9.1 以太网

| 现象 | 优先检查 |
|---|---|
| 4 个 LAN 口都不通 | `&switch` 是否 `status = "okay"`；`gmac0` 是否启用；DSA label 是否与 `02_network` 一致 |
| 单个 LAN 口不通 | 对应 `gsw_phyX` 的 calibration nvmem、LED pinctrl、外部网线/对端 |
| WAN 口不通 | `gmac1`/`int_2p5g_phy` 是否 okay；固件 `i2p5ge-phy-pmb.bin` 是否存在且大小 0x20000；MAC 是否正确 |
| WAN 只能 1G | 网线/对端是否支持 2.5G；固件是否正确加载；PHY 协商状态 |
| HNAT 不加速 / CPU 占用高 | `mtketh-wan` 是否为 `"wan"`；`br-lan` 成员是否为 `lan1`~`lan4`；PPE entry 是否 BIND |
| `g_ppdev or ppd_dev is NULL` | 启动早期正常，稳定后仍出现则检查 HNAT 节点命名与 `02_network` 是否一致 |
| LAN 口顺序反了 | `gsw_port0`~`gsw_port3` 的 label 覆盖是否正确 |

### 9.2 PCIe / MT7992

| 现象 | 优先检查 |
|---|---|
| `lspci` 完全空 | PERST GPIO（极性/编号/复用冲突）、时钟未出、PHY 未初始化、`pcie0` DTS `status` 非 `okay` |
| `lspci` 有设备但 config space 全 `0xff` | PERST 100ms 补丁（611）是否应用、link training 失败 |
| 设备枚举 OK 但 `mt_wifi7` 不加载 | `mt7992@0,0` 子节点缺失、`nvmem-cells` 引用错 |
| 驱动 probe 但 MAC 随机 | `macaddr_factory_1e001c` 偏移错误、factory 分区未挂、e2p 脚本失败 |
| WiFi 吞吐极低 / WED 异常 | `dma-coherent` 未开、PERST 时序不够 |

### 9.3 启动 / 编译

| 现象 | 优先检查 |
|---|---|
| 无法启动 / 卡在 BL2 | BL2 类型（v1 DDR4 vs v2 DDR3）是否匹配、`memory@40000000` reg |
| NAND 读取错误 | `spi0` pinctrl、`spi0_flash_pins`、`spi-max-frequency` |
| 分区找不到 | `partitions` offset/size、`ubi_rootdisk` volname |
| PMIC/电压问题 | `i2c0` 上的 RT5190A、`rt5190_buck1~4` |
| 过热/降频 | `cpu_thermal` cooling-maps、`lvts` 传感器 |
| wbsys 冲突 | `wbsys` status（必须 disabled）、`chip_id = 0x7981` |
| 串口无输出 | `uart0` status、`stdout-path` |

### 9.4 排障关键地址速查

| 设备/区域 | 物理地址 |
|---|---|
| DDR 内存 | 0x40000000 ~ 0x60000000 (512 MB) |
| DTB 加载地址 | 0x45f00000 |
| 内核加载地址 | 0x46000000 |
| WED 寄存器 | 0x15010000 / 0x15012000 / 0x15014000 |
| ethsys | 0x15000000 |
| switch (GSW) | 0x15020000 |
| ethernet | 0x15100000 |
| pinctrl (pio) | 0x1001f000 |
| PCIe0 MAC | 0x11300000 |
| SPI0 | 0x11007000 |
| I2C0 | 0x11003000 |
| UART0 | 0x11000000 |
| efuse | 0x11f50000 |

### 9.5 MDIO 地址速查

| PHY | MDIO 地址 | 类型 | 接口 |
|---|---|---|---|
| gsw_phy0 | 0 | ieee802.3-c22 | GSW 内部千兆 |
| gsw_phy1 | 1 | ieee802.3-c22 | GSW 内部千兆 |
| gsw_phy2 | 2 | ieee802.3-c22 | GSW 内部千兆 |
| gsw_phy3 | 3 | ieee802.3-c22 | GSW 内部千兆 |
| int_2p5g_phy | 15 (0xf) | ieee802.3-c45 | 内部 2.5G |

### 9.6 v8.1 实机 ETH 接口名快速验证

```bash
# Step 1 — 确认所有 ETH net_device 名字正确
ls /sys/class/net | grep -E '^(eth0|lan[1-4]|wan|br-lan)$'
# 预期：eth0 lan1 lan2 lan3 lan4 wan br-lan

# Step 2 — 确认 br-lan 成员
bridge link show | awk '/master br-lan/ {print $2}' | sort
# 预期：lan1 lan2 lan3 lan4

# Step 3 — 确认 WAN 物理层
ethtool wan | grep -E 'Speed|Link'
ls -l /lib/firmware/mediatek/mt7988/i2p5ge-phy-pmb.bin
dmesg | grep -iE '2p5ge|mtk-2p5ge|i2p5ge'

# Step 4 — 确认 HNAT 命名
dmesg | grep -iE 'hnat.*(wan|lan|ppd|ext device prefix)'
# 预期：wan = wan, lan = lan, ppd = eth0

# Step 5 — 跑 NAT 流后看 PPE 表项
cat /sys/kernel/debug/hnat/hnat_entry | grep -i bind | head
```

---

## 10. 待进一步研究

### 10.1 以太网 / DSA（来自旧 03 的 10 节，共 6 项）

| # | 待研究项 | v9.2 状态 |
|---|----------|-----------|
| 1 | `mt7988-switch` DSA 驱动中各端口的 VLAN/PVID 默认配置，以及它与 `br-lan` 的交互细节 | **待实测**：本仓没开 bridge-vlan-filtering，DSA 驱动行为待上设备验证 |
| 2 | 2.5G PHY 固件 `i2p5ge-phy-pmb.bin` 的 tailer/版本格式，以及如何校验加载是否完整 | **待实测**：固件包没附带 metadata，只能靠 dmesg + 链路 up 判断 |
| 3 | HNAT `ppd_dev` 在 DSA 场景下的选择逻辑：为什么默认优先 `eth0`/`eth1`/`eth2`/`hnat`，而不是 DSA master | **部分验证**：`hnat.c:805-810` 确认未设置时回退 `"eth0"`，本设备命中回退路径 |
| 4 | `gmac1` 的 `pcs-handle` 同时引用 `sgmiipcs1` 和 `usxgmiisys1` 的用途，是否支持 10G/5G 速率回退 | **待实测** |
| 5 | 内置 GSW PHY 的节能/EEE 配置对时延敏感应用/高并发小包的影响 | **待实测**：EEE backport 补丁已就位（999-1700..1722），具体行为待 ethtool 验证 |
| 6 | `02_network` 中 `mediatek_get_switch_type()` 对 `mt7988-switch` 的检测逻辑，以及它如何影响回退配置 | **已代码验证**：`mediatek,mt7988*` 分支已用 `mediatek_get_switch_type()` 区分 dsa/swconfig，回退路径正确 |

### 10.2 PCIe / MT7992（来自旧 04 的 6 节，共 5 项）

| # | 待研究项 | v9.2 状态 |
|---|----------|-----------|
| 7 | MT7988 PCIe Gen3 PHY 的 SSC/spread spectrum 配置是否需要为 MT7992 做特殊调整 | **待研究** |
| 8 | `pcie_clk_req_n0_0` 在 ASPM L1/L1ss 中的实际行为，以及它对 WiFi 低功耗/稳定性的影响 | **待研究** |
| 9 | 是否需要给 `pcie0` 显式添加 `dma-coherent` 和 `mediatek,cci-control`，以及性能收益量化 | **待实测**：建议先确认 link up + 基本吞吐，再按需引入。改此项会牵动 hifsys/cci_control 两个新 phandle |
| 10 | MT7992 在 PCIe 枚举失败时的 fallback 流程（是否尝试其他 domain 或重新 PERST） | **待研究** |
| 11 | PERST GPIO 在 warm reset / 重启流程中的时序，是否与 WHNAT/WARP shutdown 存在竞态 | **待研究** |

### 10.3 DTS 深层细节（来自精读新发现）

| # | 待研究项 | v9.2 状态 |
|---|----------|-----------|
| 12 | `pcie0_1_pins` 未声明 `pcie_wake_n0_0`，若将来需要 WoWLAN 唤醒，需补 WAKE# 引脚 + DTS `wake-gpios` | **待需求确认** |
| 13 | patch 9993 注入的 wbsys 节点在未来上游同步时可能被刷新，每次拉上游后用 `git grep -n 'wbsys' target/linux/mediatek/dts/` 复核禁用是否仍在 | **维护提醒** |

---

## 勘误记录

| 时间 | 来源 | 位置 | 修正内容 | 原错误原因 |
|------|------|------|----------|------------|
| 2026-06-15 | 旧 03 第 6.2 节 | HNAT 命名映射 | `mtketh-lan` 修正为匹配 DSA LAN 子接口 `lan1`~`lan4`，不直接匹配 `br-lan`（`br-lan` 由 `IS_BR` 单独处理） | 未核对 `hnat.h` 中 `IS_LAN` / `IS_BR` 宏的实现，误将桥接口也归入 `lan` 前缀匹配 |
| 2026-06-30 | 本文 | 文档合并 | 旧 03（MT7988 Ethernet/DSA）与旧 04（MT7988 PCIe/DTS）合并为单一 03-DTS-设备树配置.md；整合精读-DTS-TL7DR7230（v1/v2/SP2 差异、9993 补丁对 DTS 的影响）、REREAD_05（PCIe PERST/Coherent DMA/Probe 排查）、REREAD_06（ETH DSA ifname 全链路/HNAT 注册路径）的新发现 | 旧 03/04 分开维护导致以太网与 PCIe 的 DTS 配置信息分散，MAC 分配和 HNAT 节点在两侧都有涉及，查阅不便 |

---

## 关键结论

1. **TL-7DR7230 v2 的 LAN 口是 4×1G 内置 GSW PHY**，通过 DSA `mt7988-switch` 的 `port@0`~`port@3` 接入，CPU 口为 `port@6` → `gmac0`。DSA label 反序覆盖（`lan0→lan4`、`lan1→lan3`），最终 UCI 使用 `lan1`~`lan4`。

2. **WAN 口是内置 2.5G PHY**，通过 `gmac1` + `int_2p5g_phy`（`ethernet-phy@15`）直连，netdev 名为 `wan`（来自 `openwrt,netdev-name`），不依赖 udev rename。

3. **MT7992 WiFi 挂在 `pcie0`（domain 0）**，PERST# 由 `&pio 7 GPIO_ACTIVE_LOW` 控制，引脚复用为 `pcie0_1_pins`（缺 WAKE#）。EEPROM 和 MAC 来自 factory 分区：e2p 用 `eeprom_factory_0`（0x0~0x10000），MAC 用 `macaddr_factory_1e001c`。

4. **PERST 100ms 补丁是 MT7992 稳定枚举的必要条件**，未应用时可能出现 link training 失败或配置空间访问异常。

5. **HNAT `mtketh-wan = "wan"`** 由 v1.dts 覆盖 dtsi 默认 `"eth1"`（v2 继承），`mtketh-lan = "lan"` 沿用默认。ETH 侧不走 `ext_if[]`，而是走 `IS_WAN/IS_LAN/IS_BR/IS_PPD` 前缀匹配。

6. **2.5G PHY 需要固件 `mediatek/mt7988/i2p5ge-phy-pmb.bin`**，由 `mtk-2p5ge.ko` 通过内部 pbus 加载到 `0x0f100000`。`CONFIG_WARP_CHIPSET=mt7988` 同时控制 WiFi WED warp 和 2.5G PHY 固件包。

7. **v2 仅改 LED + DDR 类型**：v2.dts 只有 20 行，相比 v1 仅修改 model/compatible 和两个 LED。真正的硬件差异在 BL2（DDR3 vs DDR4）。v2 继承 v1 所有网络配置。

8. **wbsys 节点（补丁 9993 注入）必须禁用**：chip_id=0x7981 与 MT7988D 不匹配，且与 crypto 节点中断冲突（GIC_SPI 213-217）。

9. **MAC 分配**：gmac0/DSA LAN 和 WiFi band@0 共享基础 MAC；gmac1/WAN 和 WiFi band@1 共享 base+1。
