# MT7988 PCIe / DTS 研究记录（TL-7DR7230 v2 / MT7992 接入）

> **研究目标**：把 TL-7DR7230 v2 上 PCIe0 接入 MT7992 WiFi 芯片的设备树配置、关键补丁、常见 probe 失败原因梳理清楚。MT7992 通过 PCIe 挂在 SoC 上，DTS 中的 `pcie0`、`reset-gpios`、`nvmem-cells`、MAC 分配、`band@0/1` 任一环节出错都会导致 WiFi 无法识别或 EEPROM/MAC 异常。
>
> **阅读前提**：本仓库使用 Linux 6.6，MT7988A 通用 DTSI 为 `target/linux/mediatek/files-6.6/arch/arm64/boot/dts/mediatek/mt7988a.dtsi`，TL-7DR7230 v2 共用设备树为 `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr-common.dtsi`。

---

## 5 行摘要

- MT7992 挂在 `pcie0`（domain 0），PERST 由 GPIO 7 控制。
- EEPROM/MAC 来自 factory 分区；基础 MAC 在 `0x1e001c`。
- PERST 100ms 与 coherent DMA 补丁是 PCIe 稳定 probe 的关键。
- 闭源 `mt_wifi7` 通过 `request_firmware("e2p")` 读取 `/lib/firmware/e2p`（大小 `0x15c800`，由 preinit/hotplug 提取）。
- `band@0`/`band@1` 的 MAC 分配和 `nvmem-cells` 引用需与 factory 分区一致。

---

## 1. TL-7DR7230 v2 的 PCIe0 / MT7992 节点全景

### 1.1 关键配置代码

```dts
// target/linux/mediatek/dts/mt7988d-tplink-tl-7dr-common.dtsi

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

### 1.2 逐项说明

| 字段 | 含义 | 排错要点 |
|------|------|----------|
| `&pcie0` | 引用 MT7988A 通用 DTSI 中定义的 `pcie@11300000`，`linux,pci-domain = <0>` | 确认不是 `pcie1`/`pcie2`/`pcie3`，否则 MT7992 会出现在错误 domain |
| `pinctrl-0 = <&pcie0_1_pins>` | 使用 `pcie_2l_0_pereset` + `pcie_clk_req_n0_0` group | 引脚复用必须正确，GPIO 被其他功能占用会导致 PERST/CLKREQ 无效 |
| `reset-gpios = <&pio 7 GPIO_ACTIVE_LOW>` | PERST# 由 GPIO_7 控制，低电平有效 | GPIO 编号错误会导致 PCIe 设备无法退出 reset |
| `pcie@0,0` | 对应 PCIe root port 下的 bus 0, device 0, function 0 | 这是 MT7992 在 PCIe 拓扑中的位置 |
| `mt7992@0,0` | MT7992 设备节点，驱动 `mt7992` / `mt792x` 会匹配它 | 子节点名必须让 WiFi 驱动 probe 到 |
| `nvmem-cells = <&eeprom_factory_0>` | 从 factory 分区取 EEPROM/e2p | e2p 缺失会导致随机 MAC 或 SKU 错误 |
| `band@0` / `band@1` | 2.4G / 5G 两个 band 的 MAC 来源 | band1 MAC 用 `macaddr_add(base, 1)` |

### 1.3 MAC 与 EEPROM 来源

```dts
// factory 分区中的 nvmem-layout
partition@180000 {
    label = "factory";
    ...
    nvmem-layout {
        eeprom_factory_0: eeprom@0 {
            reg = <0x0 0x10000>;
        };

        macaddr_factory_1e001c: eeprom@1e001c {
            compatible = "mac-base";
            reg = <0x1e001c 0x6>;
            #nvmem-cell-cells = <1>;
        };
    };
};
```

- **真实 MAC 位置**：TP-Link factory 分区偏移 `0x1e001c`（6 字节）。
- **Band 0（2.4G）**：`macaddr_factory_1e001c + 0`，即基础 MAC。
- **Band 1（5G）**：`macaddr_factory_1e001c + 1`，基础 MAC + 1。
- **EEPROM**：DTS 中的 `eeprom_factory_0`（`0x0 ~ 0x10000`）是 nvmem 层面的 EEPROM 单元，主要用于 MAC / open-source 驱动；闭源 `mt_wifi7` 实际通过 `request_firmware("e2p")` 读取 `/lib/firmware/e2p`，该文件大小为 `0x15c800`（由 `85_wifi_e2p` / `10-mt7992-e2p` 从 factory 分区提取），与 `eeprom_factory_0` 不是同一概念。

如果 `/lib/firmware/e2p` 缺失或内容错误，驱动会 fallback 到默认 BIN，导致 MAC 变成 MTK 默认或随机地址。

### 1.4 禁用 wbsys RBUS 节点

`target/linux/mediatek/patches-6.6/9993.patch` 向 MT7988A 通用 DTSI 注入了 `wbsys@18000000` 节点，兼容字符串为 `"mediatek,wbsys"`，默认启用。该节点会被 `pci_mediatek_rbus.c` 虚拟成一个 RBUS PCI host controller，并在总线上扫描出一个假的 PCI 设备（默认 `14c3:7981`）。TL-7DR7230 v2 实际通过 PCIe0 外接 MT7992，不需要这个内部 RBUS 控制器，因此需要在公共 DTSI 中显式禁用：

```dts
// target/linux/mediatek/dts/mt7988d-tplink-tl-7dr-common.dtsi

&wbsys {
    status = "disabled";
};
```

如果保持启用，内核会多出一个虚假的 RBUS PCI 设备，可能与真实的 PCIe MT7992 在资源分配或驱动匹配上产生干扰。该改动已在公共 DTSI 中应用，后续若升级 patch 9993 或移植到同平台其他机型，需要检查是否同样需要禁用 `&wbsys`。

---

## 2. 与 MT7988A 通用 DTSI 的关系

### 2.1 MT7988A 定义了 4 个 PCIe controller

```dts
// target/linux/mediatek/files-6.6/arch/arm64/boot/dts/mediatek/mt7988a.dtsi

pcie2: pcie@11280000 { linux,pci-domain = <3>; ... status = "disabled"; };
pcie3: pcie@11290000 { linux,pci-domain = <2>; ... status = "disabled"; };
pcie0: pcie@11300000 { linux,pci-domain = <0>; ... status = "disabled"; };
pcie1: pcie@11310000 { linux,pci-domain = <1>; ... status = "disabled"; };
```

TL-7DR7230 v2 只启用了 `pcie0`（domain 0），其余保持 `disabled`。

### 2.2 pcie0 关键默认属性

| 属性 | 值 | 说明 |
|------|-----|------|
| `compatible` | `"mediatek,mt7988-pcie"`, `"mediatek,mt7986-pcie"`, `"mediatek,mt8192-pcie"` | 驱动按 fallback 链匹配 |
| `reg` | `0x11300000`, size `0x2000` | PCIe MAC 寄存器基址 |
| `ranges` | IO `0x30000000` + MEM `0x30200000` | 映射到 CPU 地址空间 |
| `clocks` | `pl_250m`, `tl_26m`, `peri_26m`, `top_133m`, `pextp_clk` | 时钟全由 `infracfg`/`topckgen` 提供 |
| `interrupt-map` | 4 个 INT 映射到 `pcie_intc0` | 对应传统 MSI/INTx |

### 2.3 引脚复用

```dts
pcie0_pins: pcie0-pins {
    mux {
        function = "pcie";
        groups = "pcie_2l_0_pereset", "pcie_clk_req_n0_0",
                 "pcie_wake_n0_0";
    };
};
```

TL-7DR7230 v2 用的是精简版 `pcie0_1_pins`：

```dts
pcie0_1_pins: pcie0-pins-g1 {
    mux {
        function = "pcie";
        groups = "pcie_2l_0_pereset", "pcie_clk_req_n0_0";
    };
};
```

只声明了 PERST 和 CLKREQ，未声明 WAKE#。如果后续需要 WoWLAN，可能要补 WAKE 引脚。

---

## 3. 关键补丁分析

### 3.1 PERST 100ms 补丁

#### 3.1.1 `601-PCI-mediatek-Assert-PERST-for-100ms-for-power-and-cl.patch`

```c
// drivers/pci/controller/pcie-mediatek.c
msleep(100);
```

在 `mtk_pcie_startup_port_v2()` 中，PHY/PE/PIPE/MAC reset 之前再 `msleep(100)`。

**依据**：PCIe CEM spec 2.2 / 2.2.1，PERST# deassertion 需要延迟 `TPVPERL`（100ms），让电源和时钟稳定。某些对时序敏感的 WiFi 模块（如 MT7992）如果没有这 100ms，会出现 link up 后配置空间读写失败、设备枚举不到或 probe 超时。

#### 3.1.2 `611-pcie-mediatek-gen3-PERST-for-100ms.patch`

```c
// drivers/pci/controller/pcie-mediatek-gen3.c
val &= ~(PCIE_MAC_RSTB | PCIE_PHY_RSTB | PCIE_BRG_RSTB);
writel_relaxed(val, pcie->base + PCIE_RST_CTRL_REG);

msleep(100);

val &= ~(PCIE_PE_RSTB);
writel_relaxed(val, pcie->base + PCIE_RST_CTRL_REG);
```

这个补丁把 Gen3 控制器内部 reset 拆成两步：

1. 先 deassert MAC/PHY/Bridge reset。
2. 再等 100ms 后 deassert PERST#（`PCIE_PE_RSTB`）。

**作用**：避免 PERST# 过早释放导致下游设备还没准备好就收到参考时钟，引发 link training 失败。

### 3.2 Coherent DMA 补丁

#### 3.2.1 `710-pci-pcie-mediatek-add-support-for-coherent-DMA.patch`

```dts
// mt7988a.dtsi 中的 pcie0 默认没有 dma-coherent，但补丁为 mt7622 等添加了：
dma-coherent;
mediatek,hifsys = <&hifsys>;
mediatek,cci-control = <&cci_control2>;
```

```c
// drivers/pci/controller/pcie-mediatek.c
if (of_dma_is_coherent(node)) {
    // 1. 通过 mediatek,cci-control 开启 CPU/总线一致性
    // 2. 通过 mediatek,hifsys 设置 HIFSYS_DMA_AG_MAP_PCIE0/1
}
```

**作用**：

- 开启 CCI（Cache Coherent Interconnect）后，PCIe 设备与 CPU 之间做 DMA 不需要软件刷 cache，降低延迟、提升吞吐。
- `HIFSYS_DMA_AG_MAP` 寄存器把 PCIe0/PCIe1 映射到一致性强 snoop group。

**对 TL-7DR7230 v2 的影响**：MT7992 走 PCIe0，如果一致性问题存在，高并发 WiFi 流量下会出现数据损坏、低吞吐或 WED 卸载异常。当前分支的 MT7988A 通用 DTSI 尚未显式给 `pcie0` 加 `dma-coherent`，如果后续需要更高性能，可参考 mt7622 的补丁方式补充。

---

## 4. 常见 Probe 失败原因与排查命令

### 4.1 现象分类

| 现象 | 可能原因 |
|------|----------|
| `lspci` 完全看不到 MT7992 | PERST GPIO 错误、时钟未出、PCIE PHY 未初始化、引脚复用冲突 |
| `lspci` 能看到设备但 WiFi 驱动不 probe | DTS 中 `mt7992@0,0` 节点缺失或 `nvmem-cells` 错误 |
| WiFi 驱动 probe 但 MAC 随机 | `macaddr_factory_1e001c` 偏移错误、e2p 提取失败 |
| WiFi 启动后吞吐极低 / WED 异常 | coherent DMA 未开启、PERST 时序不够、CLKREQ 未连 |
| 高负载下 PCIe AER 报错 | 电源/时钟不稳定、PERST 100ms 补丁未生效 |

### 4.2 常用排查命令

```bash
# 1. 查看 PCIe 设备是否枚举到
lspci -nnk
lspci -vv -s 00:00.0

# 2. 查看 PCIe 树和 domain
lspci -tv

# 3. 查看内核 PCIe 相关日志
dmesg | grep -i pcie
dmesg | grep -i mtk
dmesg | grep -i mt7992

# 4. 查看 PERST GPIO 状态（假设 sysfs 导出 GPIO 7）
cat /sys/kernel/debug/gpio | grep -i pcie
cat /sys/class/gpio/gpio7/value

# 5. 查看设备树中 pcie0 是否 okay
cat /proc/device-tree/soc/pcie@11300000/status | xargs echo
cat /proc/device-tree/soc/pcie@11300000/pcie@0,0/mt7992@0,0/status 2>/dev/null || echo "no mt7992 node"

# 6. 查看 nvmem / MAC
cat /sys/bus/nvmem/devices/*1e001c*/nvmem | hexdump -C | head
cat /sys/class/net/ra0/address 2>/dev/null
cat /sys/class/net/rai0/address 2>/dev/null

# 7. 查看 e2p 是否存在且大小正确
ls -l /lib/firmware/e2p
hexdump -C /lib/firmware/e2p | head

# 8. 查看 PCIe link 状态
lspci -vv -s 00:00.0 | grep -i "LnkSta\|LnkCap"
cat /sys/kernel/debug/pci/0000:00:00.0/link
```

### 4.3 排查步骤

1. **检查 lspci 输出**：如果 `lspci` 没有 MT7992，问题在 PCIe 物理层/控制器/reset/clock。
2. **检查 dmesg 日志**：如果 `lspci` 有设备但 `mt_wifi7` 没加载，检查 `mt7992@0,0` 节点和 `nvmem-cells`。
3. **检查 MAC 和 e2p**：如果驱动加载但 MAC 随机，检查 factory 分区偏移和 e2p 提取脚本。

---

## 5. 关键结论

1. **TL-7DR7230 v2 的 MT7992 挂在 `pcie0`（domain 0）上**，PERST# 由 `&pio 7 GPIO_ACTIVE_LOW` 控制，引脚复用为 `pcie0_1_pins`。
2. **EEPROM 和 MAC 都来自 factory 分区**：e2p 用 `eeprom_factory_0`（0x0~0x10000），MAC 用 `macaddr_factory_1e001c`，band1 MAC = base + 1。
3. **MT7988A 通用 DTSI 提供 4 个 PCIe controller**，TL-7DR7230 v2 只启用 `pcie0`，其余 disabled。
4. **PERST 100ms 补丁是 MT7992 稳定枚举的必要条件**，未应用时可能出现 link training 失败或配置空间访问异常。
5. **Coherent DMA 补丁可提升 PCIe WiFi 高并发性能**，当前 MT7988A 通用 DTSI 未默认开启，后续可按需补充。

---

## 6. 待进一步研究

1. MT7988 PCIe Gen3 PHY 的 SSC/spread spectrum 配置是否需要为 MT7992 做特殊调整。
2. `pcie_clk_req_n0_0` 在 ASPM L1/L1ss 中的实际行为，以及它对 WiFi 低功耗/稳定性的影响。
3. 是否需要给 `pcie0` 显式添加 `dma-coherent` 和 `mediatek,cci-control`，以及性能收益量化。
4. MT7992 在 PCIe 枚举失败时的 fallback 流程（是否尝试其他 domain 或重新 PERST）。
5. PERST GPIO 在 warm reset / 重启流程中的时序，是否与 WHNAT/WARP shutdown 存在竞态。
