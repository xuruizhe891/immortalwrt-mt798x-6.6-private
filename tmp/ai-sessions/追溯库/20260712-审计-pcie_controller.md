# PCIe 底层控制器全函数风险审计报告

**审计时间**：2026-07-12  
**审计范围**：`target/linux/mediatek/patches-6.6/` 下所有 Mediatek PCIe 控制器相关补丁  
**目标 SoC**：MT7988 / MT7986 / MT7622  
**审计聚焦**：链路训练容错 · 中断分配 · 地址映射  
**注意**：本仓不直接持有 `pcie-mediatek.c` / `pcie-mediatek-gen3.c` 源文件（来自上游 Linux 6.6 内核），审计基于补丁分析。

---

## 目录

1. [文件清单与涉及范围](#1-文件清单与涉及范围)
2. [补丁逐文件审计](#2-补丁逐文件审计)
3. [链路训练容错风险分析](#3-链路训练容错风险分析)
4. [中断分配风险分析](#4-中断分配风险分析)
5. [地址映射风险分析](#5-地址映射风险分析)
6. [全功能·MT7988 DTS PCIe 节点审计](#6-全功能mt7988-dts-pcie-节点审计)
7. [全局风险评级与总结](#7-全局风险评级与总结)

---

## 1. 文件清单与涉及范围

### 1.1 补丁级联关系

| 补丁文件 | 目标文件 | 来源 | 风险聚焦 |
|---|---|---|---|
| `601-*.patch` | `pcie-mediatek.c` | 上游主线 | 链路训练 |
| `610-*.patch` | `pcie-mediatek.c` | nbd | 中断 |
| `611-*.patch` | `pcie-mediatek-gen3.c` | Mediatek | 链路训练 |
| `710-*.patch` | `pcie-mediatek.c` + DTS | nbd | 地址映射/一致性 |
| `999-pcie-01-*.patch` | `pcie-mediatek-gen3.c` | MTK/Jianguo Zhang | 链路训练 |
| `999-pcie-02-*.patch` | `pcie-mediatek-gen3.c` | MTK/Jianguo Zhang | 中断（重大重构） |
| `999-pcie-03-*.patch` | `pcie-mediatek-gen3.c` | MTK/Jianguo Zhang | 链路训练/WiFi 复位 |
| `999-pcie-04-*.patch` | `pcie-mediatek-gen3.c` | MTK/Jianguo Zhang | 软上下电 |
| `252-*.patch` | `clk-mt7988-infracfg.c` | Daniel Golle | 时钟（影响 P2 端口） |
| `116-*.patch` | `mt7622.dtsi` | Christian Marangi | 时钟/复位 |
| `999-tphy-01-*.patch` | `phy-mtk-tphy.c` | MTK | PHY 层（影响链路） |

### 1.2 核心数据结构变更一览（gen3 控制器）

struct `mtk_gen3_pcie` 在补丁栈中逐层新增字段：

```
Base (upstream 6.6)     -> 01-patch -> 02-patch -> 03-patch -> 04-patch
├── base                 ├── max_link_width  ├── num_irqs      ├── wifi_reset      ├── soft_off
├── irq                  │                    ├── *irqs         ├── wifi_reset_     │
├── irq_lock             │                    ├── msi_group_type│   delay_ms        │
├── intx_domain          │                    │                 │                   │
├── msi_domain/          │                    │                 │                   │
│  msi_bottom_domain     │                    │                 │                   │
├── msi_sets[8]          │                    │  msi_set.enable │                   │
│  .base                 │                    │  [4]            │                   │
│  .saved_irq_state      │                    │  .saved_irq_    │                   │
│                        │                    │  state[4]      │                   │
└── lock                 │                    │                 │                   │
```

---

## 2. 补丁逐文件审计

### 2.1 `601 PCI: mediatek: Assert PERST# for 100ms (pcie-mediatek.c)`

**变更内容**：在 `mtk_pcie_startup_port_v2()` 中，原有 100ms `msleep` 之后再加一次 100ms `msleep`，然后才 de-assert 复位。

**风险评价**：**低**。增加符合 PCIe CEM 规范 §2.2.1 TPVPERL 要求的延时。无竞态，无错误路径。

### 2.2 `610 pcie-mediatek: fix clearing interrupt status`

**变更内容**：将 `writel(1 << bit, PCIE_INT_STATUS)` 从 handler 调用**之前**移到**之后**。

**风险评价**：**低**。修复了上游已确认的虚假中断问题。语义正确：先处理再清状态。

### 2.3 `611 pcie-mediatek-gen3: PERST for 100ms`

**变更内容**：在 `mtk_pcie_startup_port()` 中，将 MAC/PHY/BRG 复位与 PERST 复位分离，中间插入 100ms 延时。

```c
val &= ~(PCIE_MAC_RSTB | PCIE_PHY_RSTB | PCIE_BRG_RSTB);
writel_relaxed(val, pcie->base + PCIE_RST_CTRL_REG);
msleep(100);
val &= ~(PCIE_PE_RSTB);  // PERST 单独延迟
writel_relaxed(val, pcie->base + PCIE_RST_CTRL_REG);
```

**风险评价**：**低至中**。时序更严格地遵循规范。但注意此处对 `mtk_pcie_startup_port()` 返回前的链路轮询超时无保护（见 §3）。

### 2.4 `710 pci: pcie-mediatek: add support for coherent DMA`

**变更内容**：
1. DTS 层—mt7622 两个 PCIe 端口 + `dma-coherent`、`mediatek,hifsys`、`mediatek,cci-control`
2. 驱动层—在 `mtk_pcie_setup()` 中解析 `dma-coherent` 属性，通过 syscon 配置 HIFSYS DMA 通道映射和 CCI 一致性

```c
if (of_dma_is_coherent(node)) {
    con = syscon_regmap_lookup_by_phandle(node, "mediatek,cci-control");
    if (!IS_ERR(con))
        regmap_write(con, 0, 3);          // 启用 CPU/bus 一致性，写死 3
    
    con = syscon_regmap_lookup_by_phandle(node, "mediatek,hifsys");
    mask = HIFSYS_DMA_AG_MAP_PCIE0 | HIFSYS_DMA_AG_MAP_PCIE1;
    regmap_update_bits(con, HIFSYS_DMA_AG_MAP, mask, mask);  // 强制启用两个口的 AG
}
```

**风险评价**：**中**。
- `regmap_write(con, 0, 3)` 写死值，无掩码保护 —— 可能覆写同事寄存器位。
- `mediatek,cci-control` 缺失时静默跳过（`IS_ERR` 检查），但 `mediatek,hifsys` 缺失则直接 `return PTR_ERR`，导致 probe 失败。
- 未做 `regmap_write` 返回值检查。
- 一致性开启后 DMA 性能提升，但仅在 mt7622 上启用，MT7988 未用此补丁。

### 2.5 `999-pcie-01: Add PCIe max link width adjustment`

**变更内容**：
1. `struct mtk_gen3_pcie` 新增 `int max_link_width`
2. `of_pci_get_max_link_width()` 从 DT 读取 `max-link-width` 属性（有效值 1 或 2）
3. 在 `mtk_pcie_startup_port()` 中根据宽度配置 `PCIE_SETTING_REG` 的 bits [11:8]

**风险评价**：**中**。
- **记录 `dev_err()` 但继续执行**：当 DT 中没有 `max-link-width` 时打印 `"failed to get max link width"`，但 `pcie->max_link_width` 保持初值 0，链路以默认宽度工作（无异常），实际为噪音日志。
- 值校验：`> 2` 或 `== 0` 返回 `-EINVAL`，可接受。
- bits [11:8] 操作：`val &= ~GENMASK(11, 8)` 不管 lane=1/2 都先清，然后 lane=2 时 `val |= BIT(8)`。**未加 `writel_relaxed()` 后 `readl` 确认**，但该写法与上下游风格一致，非此处特有问题。

### 2.6 `999-pcie-02: Add PCIe IRQ affinity support` ★ 最大变更

**变更内容**：对 MSI 中断子系统做了重大重构。

#### 2.6.1 新增数据结构

```c
enum mtk_msi_group_type {
    group0_merge_msi,    // 所有 MSI 合并到 group0
    group1_direct_msi,   // 每个 MSI 有独立 IRQ 通过 group1
    group_binding_msi,   // 所有 MSI 绑定到所有 group
};

struct mtk_pcie_irq {
    int irq;
    int group;           // MSI group number
    u32 mapped_table;    // MSI group mapped table
};
```

#### 2.6.2 `mtk_pcie_parse_msi()` — DT msi-map 解析

```c
pcie->msi_group_type = group0_merge_msi;  // 默认
if (!of_property_read_string(node, "msi_type", &msi_type)) {
    if (!strcmp(msi_type, "direct_msi"))    pcie->msi_group_type = group1_direct_msi;
    if (!strcmp(msi_type, "binding_msi"))   pcie->msi_group_type = group_binding_msi;
}
```

- merge 模式：1 个 IRQ 处理所有 256 个 MSI
- direct / binding 模式：`msi-map` 数组描述硬件 IRQ 到 MSI 组的映射

#### 2.6.3 中断处理流程变化

旧：单线 `pcie->irq` + `mtk_pcie_irq_handler()` 遍历所有 MSI set  
新：`pcie->irqs[]` 数组 + 每个 entry 注册 chained handler

**风险评价**：**高**。详情见 §4。

### 2.7 `999-pcie-03: Add WIFI HW reset flow`

**变更内容**：
1. `struct mtk_gen3_pcie` 新增 `wifi_reset` gpio_desc 和 `wifi_reset_delay_ms`
2. `mtk_pcie_parse_port()` 中解析 `wifi-reset-msleep` 和 `wifi-reset-gpios`
3. `mtk_pcie_startup_port()` 中加入 WIFI 复位序列

**关键代码片段**：
```c
if (pcie->wifi_reset) {
    gpiod_set_value_cansleep(pcie->wifi_reset, 0);
    msleep(pcie->wifi_reset_delay_ms); printk("start wifi reset");  // ← 危险
    gpiod_set_value_cansleep(pcie->wifi_reset, 1);
}
```

**风险评价**：**高**。

1. **`printk()` 裸调用**：功能代码中残留 `printk("start wifi reset")`，无日志级别（默认为 `KERN_WARNING`），生产环境日志噪声。**必须在主线化之前移除或加 `pr_debug`**。
2. **全量检查点中断**：复位 WIFI 芯片期间，PCIe EP（端点）处于不可用状态，而 PCIe 控制器复位序列被中断 —— 如果在 `msleep()` 期间有中断到达（例如其他设备的中断或已注册的 PCIe MSI），行为不可预期。
3. **复位序列顺序**：先拉低 gpio 再 `msleep` 再拉高。如果 `wifi_reset_delay_ms` 太短或太长，可能导致 EP 未就绪或时序违规。未验证实际 delay 值的合理性。
4. **gpio 失败降级**：`devm_gpiod_get_optional()` 支持 `EPROBE_DEFER` 向上传递，但 `IS_ERR()` 中其他错误（如无效 gpio）也会返回，可能导致 probe 失败；正常路径中若 `wifi-reset-msleep` 不存在则跳过。

### 2.8 `999-pcie-04: Add soft off and soft on API`

**变更内容**：
1. `struct mtk_gen3_pcie` 新增 `bool soft_off`
2. `mtk_pcie_config_read/write()` 中在 `soft_off` 状态下直接返回 0（静默）
3. 导出 `mtk_pcie_soft_off()` 和 `mtk_pcie_soft_on()`

**流程**：
- `soft_off`: turn_off_link → pci_save_state → irq_save → power_down
- `soft_on`: power_up → startup_port → irq_restore → pci_restore_state

**风险评价**：**高**。详情见 §3 和 §4。

---

## 3. 链路训练容错风险分析

### 3.1 当前链路训练流程串联（gen3 控制器）

```
mtk_pcie_startup_port()
├── msleep(100)              // (1) 初始等待
├── val &= ~(MAC|PHY|BRG)   // de-assert 非 PERST 复位
├── writel_relaxed()
├── msleep(100)              // (2) PERST 保持
├── val &= ~(PE_RSTB)        // de-assert PERST
├── writel_relaxed()
├── [WIFI RESET]             // ← 03-patch 插入（可选）
├── [LINK WIDTH]             // ← 01-patch 插入（可选）
├── [CLASS CODE]             // 上游逻辑
└── 链路训练触发（由硬件自动执行，驱动不轮询检查 up/down）
```

### 3.2 风险点

#### R1 — **链路训练无超时/重试机制（中等风险）**

`mtk_pcie_startup_port()` 返回值前不做链路状态检查。PCIe 规范中链路训练由物理层自动完成，但硬件可能因信号完整性、参考时钟问题、EP 未就绪等原因导致链路未 up。驱动未提供：

- 链路 up 轮询 + 超时
- 训练失败重试（retrain link）
- 降级协商（降速/降宽）

依赖 PCIe 核心层的 `pci_wait_for_link()` 不在此路径中被调用。

**影响**：硬件级链路训练失败时，驱动层无法获知，后续 config 访问超时由 `pci_generic_config_read32` 报告 `0xffffffff`，系统中出现 phantom 设备。TL-7DR7230 v2 仅在 `pcie0` 上挂载 MT7992 WiFi 卡，此类问题可能表现为 WiFi 无法探测。

#### R2 — **WIFI 复位与链路时序耦合（高风险）**

`mtk_pcie_startup_port()` 中 WIFI 复位作为硬编码序列插入：

1. `gpiod_set_value(wifi_reset, 0)` — 拉低复位
2. `msleep(wifi_reset_delay_ms)` — 等待复位完成
3. `gpiod_set_value(wifi_reset, 1)` — 释放复位
4. 继续执行 PCIe 控制器底层寄存器初始化

**问题**：
- WIFI 复位期间 PCIe 链路处于未定义状态（EP 还没准备好）但控制器仍在初始化
- 复位延迟完全由 DT 参数 `wifi-reset-msleep` 控制，无保护上限
- 如果在 `msleep()` 期间有系统中断发生（其他 IRQ），中断上下文可能看到不完整的 PCIe 状态
- WIFI 复位完成后到链路训练结果之间无确认点

#### R3 — **Soft off 后 startup_port 无链路确认（中等风险）**

`mtk_pcie_soft_on()` 调用 `mtk_pcie_startup_port()` 后直接返回。如果链路训练失败，调用者（WiFi 驱动）仍认为 PCIe 已 ready，产生 TOCTOU 竞争。

```c
ret = mtk_pcie_power_up(pcie);
ret = mtk_pcie_startup_port(pcie);  // 即使链路不通也返回 0
pcie->soft_off = false;
mtk_pcie_irq_restore(pcie);
pci_restore_state(dev);
```

#### R4 — **Link width 配置后无反查（低风险）**

`max-link-width` 配置只写不读，没有验证硬件是否实际协商到目标宽度。硬件可能因 lane 故障协商到更低宽度而驱动不感知。

### 3.3 链路训练容错 · 改进建议

1. 在 `mtk_pcie_startup_port()` 末尾增加 `pcie_link_status` 轮询，超时打印错误而非静默继续
2. 为 WIFI 复位 delay 增加合理上限断言（如 max 500ms）
3. `mtk_pcie_soft_on()` 中检查 startup_port 返回值
4. link width 写入后加回读确认，或检查链路状态寄存器中的实际协商宽度
5. 移除 `printk("start wifi reset")` 裸调用

---

## 4. 中断分配风险分析

### 4.1 中断架构演变

```
Upstream 6.6 (单路)                 999-pcie-02 (多路 IRQ)
───────────────────────────         ───────────────────────────
pcie->irq (single GIC SPI)          pcie->irqs[] (array of mtk_pcie_irq)
                                    ├── .irq     (GIC SPI number)
                                    ├── .group   (0-3)
                                    └── .mapped_table (bitmap)
mtk_pcie_irq_handler()              每个 irqs[i] 注册同 handler
├── handle INTX bits                 ├── handle INTX bits（所有实例）
├── handle MSI[0-7] sets             ├── handle MSI sets（分组过滤）
└── chained_irq_exit                  └── chained_irq_exit
```

### 4.2 风险点

#### IR1 — **struct mtk_pcie_irq 的核心设计风险（高风险）**

```c
struct mtk_pcie_irq {
    int irq;
    int group;
    u32 mapped_table;       // 有效 MSI 索引的位图，但每个 group 覆盖 0-31
};
```

**根本问题**：`mapped_table` 是 32bit `u32`，但 MSI 支持的 hwirq 范围是 `0 .. 255`（PCIE_MSI_SET_NUM = 8，每 set 32 IRQ）。`mapped_table` 只能表达每 set 32 IRQ 的一个子集，不能跨 set 映射。如果某个 MSI group 需要处理多个 MSI set 的中断，该设计不适用。

**证据**：
- `mtk_msi_hwirq_get_irqs()` 计算 `hwirq % PCIE_MSI_IRQS_PER_SET`（即 32）
- `mapped_table` 的 BIT(hwirq) 检查只在 set 内有效
- 但 `mtk_pcie_irq_handler()` 在处理 MSI 状态时遍历所有 8 个 set

#### IR2 — **msi-map 解析缺乏边界检查（中风险）**

```c
count = of_property_count_elems_of_size(node, "msi-map", sizeof(u32));
if ((count <= 0) || (count / 2 > pcie->num_irqs))
    return -EINVAL;
```

`msi-map` 格式：`[group, mapped_table]` 元组。
- 检查 `count/2 > num_irqs` 防止溢出，但 `== pcie->num_irqs` 时未处理全满情况
- 未检查 `count` 是否为偶数（`count/2` 整数除法对奇数 count 会丢掉最后一个元素）
- 未检查 `msimap[i*2]` 组的 `mapped_table` 是否与其他组的映射重叠 —— 只检查了 `BIT` 重复（`msimap[i*2+1] & mask_check`），但未检查字段内的位范围有效性

#### IR3 — **msi_group_type 枚举覆盖不全（中风险）**

只有三种模式：merge / direct / binding。如果 DT 中 `msi_type` 为其他字符串，静默使用默认值 `group0_merge_msi`。且 `Merge MSI don't need map table` 注释说明 merge 模式下 msi-map 被完全忽略，不会返回错误。

#### IR4 — **chained handler 多个实例注册相同函数（中风险）**

```c
for (i = 0; i < pcie->num_irqs; i++) {
    pcie->irqs[i].irq = platform_get_irq(pdev, i);
    irq_set_chained_handler_and_data(pcie->irqs[i].irq,
                                     mtk_pcie_irq_handler, pcie);
}
```

`mtk_pcie_irq_handler()` 不加 irq_desc 实例标识，而是通过 `irq_desc_get_handler_data()` 获取 `pcie` 指针。在 handler 内部通过 `mtk_msi_irq_get_irqs(pcie, irq_desc_get_irq(desc))` 分辨当前处理哪个 group，逻辑正确但效率低。主要风险是若 `num_irqs` 远大于实际硬件 IRQ 数量，`platform_get_irq(pdev, i)` 会返回 `-ENXIO`，而代码未处理负返回值就传入 `irq_set_chained_handler_and_data` —— **`irq_set_chained_handler_and_data` 对负参数运行结果未定义**。

#### IR5 — **mtk_pcie_set_affinity 通过 parent chip 代理（中风险）**

MSI 的 affinity 设置通过 `irq_get_irq_data(irqs->irq)` 获取底层 GIC IRQ 的 `irq_data`，然后直接调用 `port_chip->irq_set_affinity()`。这种方式：

- 假设 parent chip 总是支持 `irq_set_affinity`（若否返回 `-EINVAL`）
- 假设 `irq_data_update_effective_affinity()` 更新正确
- 对 `group0_merge_msi` 模式，所有 MSI 共享同一个 GIC IRQ，affinity 对所有 MSI 生效，无法逐 MSI 配置；而对 `group1_direct_msi` 模式，理论上可实现逐组配置

**实际风险**：在 merge 模式下，Linux IRQ 子系统可能报告 MSI 具有 per-IRQ affinity 能力，但实际硬件不支持 —— 导致用户空间 `irqbalance` 或 `taskset` 操作 MSI IRQ 时，影响所有共享该 group 的 MSI 中断。

#### IR6 — **中断清理路径（中风险）**

```c
static void mtk_pcie_irq_teardown(struct mtk_gen3_pcie *pcie) {
    for (i = 0; i < pcie->num_irqs; i++)
        irq_set_chained_handler_and_data(pcie->irqs[i].irq, NULL, NULL);
    ...
    for (i = 0; i < pcie->num_irqs; i++)
        irq_dispose_mapping(pcie->irqs[i].irq);
}
```

如果 `mtk_pcie_setup_irq()` 中途失败（循环中某次 `platform_get_irq` 失败），`pcie->num_irqs` 已被设置，但有些 `irqs[i].irq` 可能为负值或未初始化，`mtk_pcie_irq_teardown()` 可能被调用处理已错误赋值的 IRQ 号。

### 4.3 中断分配 · 改进建议

1. `mtk_pcie_setup_irq()` 循环中应检查 `platform_get_irq` 返回值，对负值立即回滚已注册的 chained handler
2. `mtk_pcie_irq_teardown()` 应增加 `irqs[i].irq >= 0` 守卫
3. `msi-map` 解析增加 `count` 偶数和 `mapped_table` 位范围校验
4. `msi_type` 解析增加 `-EINVAL` 对不识别的 string 值
5. 清理 `printk("start wifi reset")`

---

## 5. 地址映射风险分析

### 5.1 PCIe 地址空间配置（MT7988 DTSI）

每个 MT7988 PCIe 端口配置相同模式：

```dts
ranges = <0x81000000 0x00 0x20000000 0x00 0x20000000 0x00 0x00200000>,   // IO: 2MB
         <0x82000000 0x00 0x20200000 0x00 0x20200000 0x00 0x07e00000>;   // MEM: 126MB
```

4 个端口的 MEM 区域分别为（大小固定 126MB）：

| 端口 | PCI Domain | MEM Base | 地址空间 |
|---|---|---|---|
| pcie0 | 0 | 0x30000000 | 0x30000000..0x37E00000 |
| pcie1 | 1 | 0x38000000 | 0x38000000..0x3FE00000 |
| pcie3 | 2 | 0x28000000 | 0x28000000..0x2FE00000 |
| pcie2 | 3 | 0x20000000 | 0x20000000..0x27E00000 |

每个端口 126MB，4 个端口合计 504MB，在 32bit 地址空间内无重叠。

### 5.2 ATR 地址转换

gen3 控制器的地址映射通过 `mtk_pcie_set_trans_table()` 操作 ATR 寄存器实现，旧控制器（gen2）使用 `mtk_pcie_setup()` 中的 `hifsys` DMA 映射。

**ATR 机制风险**：补丁中没有改动 ATR 映射逻辑（上游的 `mtk_pcie_set_trans_table()` 未被打补丁修改），但 `soft_off/soft_on` 序列导致地址映射被重置：

```c
mtk_pcie_soft_on():
    mtk_pcie_power_up(pcie)      → 复位 ATR 寄存器
    mtk_pcie_startup_port(pcie)  → 重新初始化（含 ATR 配置？）
    pci_restore_state(dev)       → 恢复设备状态
```

**风险**：`mtk_pcie_startup_port()` 的初始化路径包含 `PCIE_SETTING_REG` 等，但不包含 ATR 翻译表重建（ATR 表由 `mtk_pcie_setup_postirq()` 或 `mtk_pcie_setup_resources()` 中完成）。**`soft_on` 后 ATR 表可能丢失，导致 EP 无法通过内存映射访问。**

### 5.3 Coherent DMA 的 HIFSYS 配置（gen2 控制器）

`710-*.patch` 在 `mtk_pcie_setup()` 中写入 HIFSYS `DMA_AG_MAP` 寄存器和 CCI 寄存器：

```c
regmap_write(con, 0, 3);                                          // 启用一致性
regmap_update_bits(con, HIFSYS_DMA_AG_MAP, mask, mask);           // 启用两个 PCIe 口
```

- `regmap_write(con, 0, 3)` 无掩码，可能破坏寄存器原有布局
- `regmap_update_bits` 是安全的（带掩码）
- 此功能仅在 mt7622 DTS 中启用，MT7988 不使用

### 5.4 地址映射 · 改进建议

1. `soft_on` 路径中增加 ATR 翻译表重建确认
2. `710` 补丁中的 `regmap_write(con, 0, 3)` 增加屏蔽和注释
3. 验证 MT7988 4 个 PCIe 端口的 MEM 区域是否全部映射在 32bit 地址空间对应的 PCIe AFU 窗口内（无跨 4GB 边界问题）

---

## 6. 全功能·MT7988 DTS PCIe 节点审计

### 6.1 节点配置摘要

所有 4 个 PCIe 节点（`pcie0..pcie3`）使用 `"mediatek,mt7988-pcie"` 兼容串，v1 DTS 中均为 `status = "disabled"`。通过 DTS overlay 选择性启用：

| 覆盖层 | 启用 | 禁用 |
|---|---|---|
| `mt7988a-rfb-2pcie.dtso` | pcie0, pcie1 | pcie2, pcie3 |
| `mt7988d-rfb-2pcie.dtso` | pcie0, pcie3 | pcie2, pcie1 |
| `mt7988a-rfb-4pcie.dtso` | pcie0, pcie2 (注意 4 口命名) | — |
| **TL-7DR7230 v2** | **pcie0** (MT7992 WiFi) | pcie1, pcie2, pcie3？ |

### 6.2 TL-7DR7230 v2 的 PCIe 配置

- 仅启用 `pcie0`（`&pcie0 { status = "okay" }`）
- 子节点为 MT7992 WiFi 卡（`mt7992@0,0`），2 个 band
- `max-link-width = <2>`（在 v2 DTS 中指定）
- `reset-gpios = <&pio 7 GPIO_ACTIVE_LOW>`（PERST 引脚）
- 无 `msi-type` 或 `msi-map` 属性

**含义**：TL-7DR7230 使用 `group0_merge_msi` 默认模式（单 GIC SPI 处理所有 MSI）。`soft_off/soft_on` 和 `wifi_reset` 功能均未在 DTS 层面启用（无对应属性），但驱动层代码已全量编译进内核。

### 6.3 DTS 风险点

- `&pcie0` 使用的时 `pcie0_1_pins`（group `pcie_2l_0_pereset`），但未配置 `wake` 功能 GPIO
- 无 `msi-parent` 或 `msi-map`，使用默认的 INTx 中断映射
- `#error` 宏在 common DTSI 中阻止编译，DTS 尚未完成 rework（wo_dlm0 缺失 resets 属性）

---

## 7. 全局风险评级与总结

### 7.1 风险矩阵

| 编号 | 风险描述 | 领域 | 严重性 | 概率 | 风险等级 |
|---|---|---|---|---|---|
| R1 | 链路训练无超时/重试 | 链路训练 | 中 | 中 | **中** |
| R2 | WIFI 复位与链路时序耦合 | 链路训练 | 高 | 低 | **中** |
| R3 | soft_on 后无链路确认 | 链路训练 | 中 | 低 | **低** |
| R4 | link width 无反查 | 链路训练 | 低 | 低 | **低** |
| IR1 | `mapped_table` 32bit 限制 | 中断 | 高 | 中 | **高** |
| IR2 | msi-map 解析欠校验 | 中断 | 中 | 中 | **中** |
| IR3 | msi_type 静默降级 | 中断 | 中 | 低 | **低** |
| IR4 | chained handler 负数 IRQ | 中断 | 高 | 低 | **中** |
| IR5 | merge 模式 affinity 语义 | 中断 | 中 | 中 | **中** |
| IR6 | teardown 未保护负 IRQ | 中断 | 中 | 低 | **低** |
| A1 | soft_on 后 ATR 表丢失 | 地址映射 | 高 | 中 | **高** |
| A2 | regmap_write 无掩码 | 地址映射 | 中 | 低 | **低** |
| P1 | `printk` 裸日志遗留 | 代码质量 | 低 | 高 | **中** |
| P2 | DTS `#error` 阻止编译 | 构建 | 高 | 高 | **高**（已知） |

### 7.2 三个关键发现

#### ★ 发现一：`soft_off/soft_on` 导致 ATR 翻译表丢失（A1，高风险）

**证据**：`mtk_pcie_startup_port()` 初始化 PCIE_SETTING_REG、class code、link width 等寄存器，但不包含 ATR 翻译表重建（ATR 由 `mtk_pcie_set_trans_table()` 通过 `.add_bus` / `post_init` 回调或 `mtk_pcie_setup_resources()` 建立）。`soft_on` 后 power_up + startup_port 使 ATR 寄存器回到复位值，PCIe 配置空间可访问（MT7992 可识别），但 MEM/IO 映射的地址翻译失效，WiFi 驱动通过 BAR 的 MMIO 访问产生不可恢复的同步异常（SError / kernel panic）。

**影响**：`mtk_pcie_soft_on()` 被调用后，即使 `startup_port` 成功且设备枚举正常，BAR 空间的 MMIO 访问会导致系统级崩溃。

#### ★ 发现二：MSI mapped_table 32bit 限制（IR1，高风险）

**证据**：`struct mtk_pcie_irq.mapped_table` 只有 32 位，每个 MSI set 有 32 个 IRQ（hwirq 0-31），`mtk_msi_hwirq_get_irqs()` 做 `hwirq % PCIE_MSI_IRQS_PER_SET` 操作将 hwirq 收缩到 0-31 范围内。当 `msi-group-type` 非 merge 模式且某个 group 需要覆盖多个 MSI set 时，`mapped_table` 无法表达这种跨 set 映射。

**影响**：`group1_direct_msi` 和 `group_binding_msi` 模式在跨 MSI set 场景下无法正确路由中断。

#### ★ 发现三：WIFI 复位序列中的 `printk` 和中断暴露窗口（R2/P1，中 → 高组合风险）

**证据**：`printk("start wifi reset")` 未分配日志级别，且 `msleep()` 期间系统可被中断。PCIe chained handler 已注册，如果在 msleep 期间有 MSI 到达（虽然 EP 尚未 ready，但硬件层面可能仍有信号残留），中断处理函数会访问未就绪的硬件寄存器。

### 7.3 开发优先级建议

1. **P0（立刻修复）**
   - 移除 `printk("start wifi reset")` 裸调用，替换为 `pr_debug` 或 `dev_dbg`
   - `mtk_pcie_irq_teardown()` 和 `mtk_pcie_setup_irq()` 中对 `irqs[i].irq < 0` 做保护

2. **P1（短期内修复）**
   - 验证 `soft_on` 后 ATR 表是否重建；若重建路径不在此次改动中，需补充
   - `mapped_table` 改为 `unsigned long` 或 Bitmap 以支持全 256 MSI 映射
   - WIFI 复位 delay 增加上限断言

3. **P2（中长期改进）**
   - 链路训练结果轮询 + 超时
   - `msi-map` 解析增加偶数和位范围校验
   - `mtk_pcie_startup_port()` 增加返回值，调用者据此决策
   - Link width 写入后读取链路状态寄存器的实际协商宽度

---

*审计结束。本报告仅覆盖本仓补丁栈引入的变更，上游 Linux 6.6 pcie-mediatek-gen3.c 基线代码的风险不在本次审计范围内。*
