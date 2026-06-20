# MT7988 Ethernet / DSA / 内置 2.5G PHY 研究记录（TL-7DR7230 v2）

> **研究目标**：把 TL-7DR7230 v2 上以太网口布局、DSA switch 端口映射、内置 2.5G PHY 初始化、HNAT 接口命名关系梳理清楚。该设备使用 MT7988 内置 GSW（4×1G PHY）做 LAN，内置 2.5G PHY 做 WAN，任何一环的 DTS / 固件 / board.d 配置错误都会导致 LAN/WAN 不通或 HNAT 不加速。
>
> **阅读前提**：本仓库 Linux 6.6，MT7988A 通用 DTSI 为 `target/linux/mediatek/files-6.6/arch/arm64/boot/dts/mediatek/mt7988a.dtsi`，TL-7DR7230 v2 共用设备树为 `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr-common.dtsi`，v2 专用设备树包含 v1。

---

## 5 行摘要

- TL-7DR7230 v2 使用 `mt7988-switch` DSA，4×LAN 为内置 GSW PHY。
- WAN 走 `gmac1` + `int_2p5g_phy`，依赖 `mt798x-2p5g-phy-firmware-internal` 固件。
- `02_network` 把 `lan1~lan4` 桥接为 LAN，`wan` 单独作 WAN。
- HNAT PPE 绑定依赖 `ext_if` 与网口命名一致。
- MAC 分配：基础 MAC 在 factory `0x1e001c`，WAN 与 WiFi band1 使用 `base+1`。

---

## 1. 端口拓扑总览

```
┌─────────────────────────────────────────────────────────────┐
│                       MT7988D SoC                           │
│  ┌─────────────┐      ┌───────────────────────────────┐    │
│  │  gmac0      │◄────►│  switch@15020000 (mt7988-switch)│   │
│  │  10G fixed  │      │  ├─ port@0 → gsw_phy0 → lan4   │   │
│  │  link       │      │  ├─ port@1 → gsw_phy1 → lan3   │   │
│  └─────────────┘      │  ├─ port@2 → gsw_phy2 → lan2   │   │
│                       │  ├─ port@3 → gsw_phy3 → lan1   │   │
│  ┌─────────────┐      │  └─ port@6 → gmac0 (CPU port)   │   │
│  │  gmac1      │◄────►└───────────────────────────────┘   │
│  │  internal   │                                           │
│  │  phy-mode   │      ┌───────────────────────────────┐    │
│  └─────────────┘      │  int_2p5g_phy (ethernet-phy@15)│   │
│        │              │  内置 2.5G PHY                   │   │
│        ▼              └───────────────────────────────┘   │
│       WAN                                                 │
└─────────────────────────────────────────────────────────────┘
```

- **LAN**：4 个千兆口通过内置 GSW switch 连接到 `gmac0`（CPU port @ port 6）。
- **WAN**：1 个 2.5G 口通过 `gmac1` + `int_2p5g_phy` 直连 SoC 内置 PHY。

---

## 2. mt7988-switch（DSA）端口与 GSW PHY 对应关系

### 2.1 通用 DTSI 中的 switch 定义

```dts
// target/linux/mediatek/files-6.6/arch/arm64/boot/dts/mediatek/mt7988a.dtsi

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

### 2.2 TL-7DR7230 v1/v2 对端口的重命名

```dts
// target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v1.dts

&gsw_port0 { label = "lan4"; };
&gsw_port1 { label = "lan3"; };
&gsw_port2 { label = "lan2"; };
&gsw_port3 { label = "lan1"; };
```

| switch 物理端口 | 通用 DTSI label | TL-7DR7230 v2 label | 外部网口 |
|-----------------|-----------------|---------------------|----------|
| port@0          | lan0            | lan4                | LAN4     |
| port@1          | lan1            | lan3                | LAN3     |
| port@2          | lan2            | lan2                | LAN2     |
| port@3          | lan3            | lan1                | LAN1     |
| port@6          | —               | —                   | CPU 口   |

**注意**：TL-7DR7230 v2 把通用 DTSI 的 `lan0` 重命名为 `lan4`、`lan1` 重命名为 `lan3`，而 `lan2`/`lan3` 保持与通用 DTSI 一致。这导致 DSA 子接口名是 `lan1`~`lan4`，而不是 `lan0`~`lan3`。

### 2.3 PHY calibration 数据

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

- 每个 GSW PHY 的校准数据来自 `efuse` 节点中的 `phy_calibration_p0`~`p3`。
- 校准数据缺失时，PHY 可能无法正确协商速率或 VCM 异常，导致千兆/百兆不稳定。

---

## 3. gmac1 + int_2p5g_phy WAN 路径

### 3.1 通用 DTSI 中的 gmac1 / 2.5G PHY

```dts
// target/linux/mediatek/files-6.6/arch/arm64/boot/dts/mediatek/mt7988a.dtsi

gmac1: mac@1 {
    compatible = "mediatek,eth-mac";
    reg = <1>;
    status = "disabled";
    pcs-handle = <&sgmiipcs1>, <&usxgmiisys1>;
    phys = <&xfi_tphy1>;
};

int_2p5g_phy: ethernet-phy@15 {
    compatible = "ethernet-phy-ieee802.3-c45";
    reg = <15>;
    phy-mode = "internal";
    ...
};
```

### 3.2 TL-7DR7230 v2 中的覆盖

```dts
// target/linux/mediatek/dts/mt7988d-tplink-tl-7dr-common.dtsi

&gmac1 {
    phy-mode = "internal";
    phy-connection-type = "internal";
    phy = <&int_2p5g_phy>;
    status = "okay";
};
```

```dts
// target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v1.dts

&gmac1 {
    nvmem-cells = <&macaddr_factory_1e001c 1>;
    nvmem-cell-names = "mac-address";
    openwrt,netdev-name = "wan";
};
```

| 字段 | 含义 |
|------|------|
| `phy-mode = "internal"` | 不通过外部 MDIO，走内部 pbus |
| `phy = <&int_2p5g_phy>` | 绑定到 `ethernet-phy@15` |
| `openwrt,netdev-name = "wan"` | 内核 net_device 名为 `wan` |
| `nvmem-cells = <&macaddr_factory_1e001c 1>` | WAN MAC = base + 1 |

### 3.3 WAN 路径数据流

```
外部 RJ45 ──► int_2p5g_phy ──► gmac1 ──► eth 控制器 ──► HNAT/PPE ──► br-lan / CPU
```

- `gmac1` 不是通过 DSA switch，而是直连内置 2.5G PHY。
- 由于 `phy-mode = "internal"`，PHY 寄存器通过内部 pbus 访问，不占用外部 MDIO。

---

## 4. 02_network 的 LAN/WAN 桥分配

### 4.1 关键代码

```bash
# target/linux/mediatek/filogic_a73/base-files/etc/board.d/02_network

tplink,tl-7dr7230-v1|\
tplink,tl-7dr7230-v2)
    ucidef_set_interfaces_lan_wan "lan1 lan2 lan3 lan4" "wan"
    ;;
```

### 4.2 含义

| 接口 | 角色 | 对应硬件 |
|------|------|----------|
| `lan1`~`lan4` | LAN bridge 成员 | switch port@3~@0（注意顺序） |
| `wan` | WAN 口 | `gmac1` + `int_2p5g_phy` |

### 4.3 与 DSA label 的对应关系

| 外部丝印 | DSA label | UCI / netifd 名 |
|----------|-----------|-----------------|
| LAN1     | lan1      | lan1            |
| LAN2     | lan2      | lan2            |
| LAN3     | lan3      | lan3            |
| LAN4     | lan4      | lan4            |
| WAN      | —         | wan             |

### 4.4 默认 fallback

```bash
*)
    ucidef_set_interfaces_lan_wan "lan1 lan2 lan3 lan4" wan
    ;;
```

即使 board 匹配失败，fallback 也使用同样的 LAN/WAN 分配。

---

## 5. 2.5G PHY 固件加载与补丁要点

### 5.1 PHY 驱动补丁

`733-11-net-phy-add-driver-for-built-in-2.5G-ethernet-PHY-on.patch` 新增 `drivers/net/phy/mediatek/mtk-2p5ge.c`。

```c
#define MTK_2P5GPHY_ID_MT7988  (0x00339c11)
#define MT7988_2P5GE_PMB_FW        "mediatek/mt7988/i2p5ge-phy-pmb.bin"
#define MT7988_2P5GE_PMB_FW_SIZE   (0x20000)
#define MT7988_2P5GE_PMB_FW_BASE   (0x0f100000)
#define MT7988_2P5GE_MD32_EN_CFG_BASE  (0x0f0f0018)
```

### 5.2 固件加载流程

1. `request_firmware()` 请求 `/lib/firmware/mediatek/mt7988/i2p5ge-phy-pmb.bin`。
2. 如果 MCU 已运行（`MD32_EN` 置位），先复位 PHY。
3. 通过 `phy_write_mmd()` 写 magic number 安全暂停 MCU。
4. 把固件按 4 字节写入 `0x0f100000`（PMB 区域）。
5. 清除再置位 `MD32_EN`，启动 MCU。
6. `usleep_range(7000, 8000)` 等待 MCU 稳定。
7. 配置 LED、downshift、link-up fix 等寄存器。

### 5.3 固件包

```makefile
# package/mtk/applications/mt798x-2p5g-phy-firmware-internal/Makefile

ifeq ($(CONFIG_WARP_CHIPSET),mt7988)
    $(INSTALL_DIR) $(1)/lib/firmware/mediatek/mt7988;
    cp ./files/mt7988/i2p5ge-phy-pmb.bin $(1)/lib/firmware/mediatek/mt7988/;
endif
```

- 固件由 `mt798x-2p5g-phy-firmware-internal` 包安装。
- 驱动编译为 `mtk-2p5ge.ko`，`AUTOLOAD:=$(call AutoLoad,73,mtk-2p5ge)`。

### 5.4 关键补丁要点

| 要点 | 说明 |
|------|------|
| 内部 pbus | 不通过 MDIO，直接 ioremap 写 PHY 固件寄存器 |
| MD32 MCU | 固件运行在 PHY 内部 MCU 上，`MD32_EN` 控制启停 |
| 不支持 HDX | `get_features()` 清除 100baseT_Half，驱动强制全双工 |
| 速率读取 | 通过 vendor specific `PHY_AUX_CTRL_STATUS` 解析 10/100/1000/2500 |
| rate matching | 固件默认启用 rate adaptation，`RATE_MATCH_PAUSE` |

### 5.5 常见问题

| 现象 | 原因 |
|------|------|
| WAN 口不通 / 无法协商 | 固件 `i2p5ge-phy-pmb.bin` 缺失或大小不为 0x20000 |
| 只能协商 1G | 对端网口/网线不支持 2.5G，或固件未正确加载 |
| LED 不亮 | `i2p5gbe_led0` pinctrl 未正确设置或 function 未配 |

---

## 6. 与 HNAT `ext_if` / `ppd` 的命名关系

### 6.1 DTS 中的 HNAT 节点

```dts
// target/linux/mediatek/patches-6.6/9991-dsa-hnat.patch 为 mt7988a.dtsi 添加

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
// target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v1.dts

&hnat {
    mtketh-wan = "wan";
};
```

### 6.2 命名映射关系

| HNAT 属性 | 默认值 | TL-7DR7230 v2 有效值 | 对应网络接口 |
|-----------|--------|----------------------|--------------|
| `mtketh-wan` | `eth1` | `wan` | `wan`（2.5G WAN） |
| `mtketh-lan` | `lan` | `lan` | DSA LAN 子接口 `lan1`~`lan4`（`br-lan` 由 `IS_BR` 单独处理，不直接匹配 `lan` 前缀） |
| `mtketh-lan2` | `eth2` | `eth2` | 未使用 |
| `mtketh-ppd` | — | 未显式设置 | HNAT 内部 PPD 路径默认选择 |

### 6.3 ext_if 与接口注册

- HNAT 驱动在 `hnat_probe()` 中读取 `mtketh-wan/lan/lan2/ppd`。
- `ppd_dev_setting()` 在设备 UP/DOWN/REGISTER 时更新 `g_ppdev`。
- 对 TL-7DR7230 v2 来说，`wan` 是 HNAT 识别的 WAN 口，`lan1`~`lan4` 作为 `br-lan` slave 被识别为 LAN。

### 6.4 为什么命名一致很重要

1. 如果 `02_network` 把 WAN 口命名为 `eth1` 但 DTS 中 `mtketh-wan = "wan"`，HNAT 会找不到 WAN 设备，导致 NAT 流无法绑定到正确端口。
2. 如果 `br-lan` 成员名与 `mtketh-lan` 预期不一致，PPD 路径会 fallback 到 CPU，出现 `g_ppdev or ppd_dev is NULL`。
3. `ext-devices-prefix` 中的前缀用于识别外部设备（USB、WWAN、额外以太网）。TL-7DR7230 v2 主要关注 WiFi 接口（通过 WHNAT 动态注册）和 USB 网卡。

---

## 7. 调试命令

```bash
# 1. 查看所有网络接口和 MAC
ip link show

# 2. 查看 DSA switch 端口
ls /sys/class/net
bridge link show

# 3. 查看 PHY 状态
ethtool wan
ethtool lan1
ethtool -S wan
ethtool -m wan 2>/dev/null

# 4. 查看 2.5G PHY 固件是否加载
ls -l /lib/firmware/mediatek/mt7988/i2p5ge-phy-pmb.bin
dmesg | grep -i "2p5ge\|i2p5ge\|mtk-2p5ge"

# 5. 查看 HNAT 接口注册
cat /sys/kernel/debug/hnat/hnat_setting | head
cat /proc/mtkhnat/mib 2>/dev/null

# 6. 查看 PPE 表项
cat /sys/kernel/debug/hnat/hnat_entry
cat /sys/kernel/debug/hnat/hnat_stats

# 7. 查看 gmac/switch 寄存器/统计
cat /sys/kernel/debug/eth0/gdm 2>/dev/null
cat /sys/class/net/wan/statistics/rx_packets

# 8. 查看 board.d 生成的 UCI
uci show network
uci show network.lan
uci show network.wan

# 9. 重启网络验证配置
/etc/init.d/network restart

# 10. 查看 dmesg 中 eth/switch/phy 相关日志
dmesg | grep -i "mt7988-eth\|mt7988-switch\|mtk-2p5ge\|hnat"
```

---

## 8. 常见故障与排查思路

| 现象 | 优先检查 |
|------|----------|
| 4 个 LAN 口都不通 | `&switch` 是否 `status = "okay"`；`gmac0` 是否启用；DSA label 是否与 `02_network` 一致 |
| 单个 LAN 口不通 | 对应 `gsw_phyX` 的 calibration nvmem、LED pinctrl、外部网线/对端 |
| WAN 口不通 | `gmac1`/`int_2p5g_phy` 是否 okay；固件 `i2p5ge-phy-pmb.bin` 是否存在；MAC 是否正确 |
| WAN 只能 1G | 网线/对端是否支持 2.5G；固件是否正确加载；PHY 协商状态 |
| HNAT 不加速 / CPU 占用高 | `mtketh-wan` 是否为 `"wan"`；`br-lan` 成员是否为 `lan1`~`lan4`；PPE entry 是否 BIND |
| `g_ppdev or ppd_dev is NULL` | 启动早期正常，稳定后仍出现则检查 HNAT 节点命名与 `02_network` 是否一致 |
| LAN 口顺序反了 | `gsw_port0`~`gsw_port3` 的 label 覆盖是否正确 |

---

## 9. 关键结论

1. **TL-7DR7230 v2 的 LAN 口是 4×1G 内置 GSW PHY**，通过 DSA `mt7988-switch` 的 `port@0`~`port@3` 接入，CPU 口为 `port@6` → `gmac0`。
2. **WAN 口是内置 2.5G PHY**，通过 `gmac1` + `int_2p5g_phy`（`ethernet-phy@15`）直连，netdev 名为 `wan`。
3. **TL-7DR7230 v1/v2 重命名了 switch 端口 label**：`lan0`→`lan4`、`lan1`→`lan3`，最终 UCI 使用 `lan1`~`lan4`。
4. **2.5G PHY 需要固件 `mediatek/mt7988/i2p5ge-phy-pmb.bin`**，由 `mtk-2p5ge.ko` 通过内部 pbus 加载到 `0x0f100000`。
5. **HNAT 节点中 `mtketh-wan = "wan"`** 必须与 `02_network` 的 WAN 名一致，`br-lan` 成员也必须与 HNAT LAN 预期一致，否则 PPE 流表无法正确绑定。
6. **MAC 分配**：`gmac0`/DSA 使用基础 MAC，`gmac1`/WAN 和 WiFi band1 使用 `base + 1`。

DTS 中 `gmac1` 与 `mt7992 band@1` 均指向 `macaddr_factory_1e001c + 1`，这是原厂配置，二者共享 `base+1`。

---

## 10. 待进一步研究

1. `mt7988-switch` DSA 驱动中各端口的 VLAN/PVID 默认配置，以及它与 `br-lan` 的交互细节。
2. 2.5G PHY 固件 `i2p5ge-phy-pmb.bin` 的 tailer/版本格式，以及如何校验加载是否完整。
3. HNAT `ppd_dev` 在 DSA 场景下的选择逻辑：为什么默认优先 `eth0`/`eth1`/`eth2`/`hnat`，而不是 DSA master。
4. `gmac1` 的 `pcs-handle` 同时引用 `sgmiipcs1` 和 `usxgmiisys1` 的用途，是否支持 10G/5G fallback。
5. 内置 GSW PHY 的节能/EEE 配置对低延迟游戏/高并发小包的影响。
6. `02_network` 中 `mediatek_get_switch_type()` 对 `mt7988-switch` 的检测逻辑，以及它如何影响 fallback 配置。

---

## 勘误记录

| 时间 | 位置 | 修正内容 | 原错误原因 |
|------|------|----------|------------|
| 2026-06-15 | 第 6.2 节 | `mtketh-lan` 一行修正为匹配 DSA LAN 子接口 `lan1`~`lan4`，不直接匹配 `br-lan`（`br-lan` 由 `IS_BR` 处理） | 未核对 `hnat.h` 中 `IS_LAN` / `IS_BR` 宏的实现，误把桥接口也归入 `lan` 前缀匹配 |
