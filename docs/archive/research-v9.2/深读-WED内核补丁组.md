# WED 内核驱动补丁组深度精读

> 日期：2026-06-23
> 来源：用户要求深读 HNAT/WED/MT7988/MT7992 交互代码
> 文件：target/linux/mediatek/patches-6.6/9993 + 999-3050~3067 + 9991/9996

## 1. 补丁总览和依赖关系

### 1.1 补丁清单（20 个）

| 序号 | 补丁文件 | 大小 | 主题 |
|---|---|---|---|
| 1 | 9993.patch | 333 行 | DTS WED 节点替换 + wbsys 注入 |
| 2 | 999-3050 | 1396B | DMA mask 限制 + GFP_DMA32 |
| 3 | 999-3052 | 1823B | WED assign 重构（不基于 PCI domain） |
| 4 | 999-3056 | 3497B | MT7992 hw_path 支持 |
| 5 | 999-3055 | 909B | Eagle MLO TX 吞吐修复 |
| 6 | 999-3051 | 703B | SER double-free hwrro buf 修复 |
| 7 | 999-3053 | 1557B | WDMA RX hang on WED1 after SER |
| 8 | 999-3054 | 2572B | WiFi module reinsert 内存泄漏 |
| 9 | 999-3064 | 2277B | WDMA disable flow for WiFi L1 SER |
| 10 | 999-3065 | 904B | WED IRQ get 重构（避免误报） |
| 11 | 999-3058 | 4815B | hwpath WMM 支持（PPE offload） |
| 12 | 999-3062 | 4103B | PPE drop 机制 |
| 13 | 999-3060 | 819B | RRO_RX_D_DRV init 重构 |
| 14 | 999-3066 | 899B | AMSDU init value 重构 |
| 15 | 999-3059 | 32765B | Extended WED debugfs |
| 16 | 999-3061 | 63082B | MT7987 hwpath（V3_1 架构） |
| 17 | 999-3067 | 3984B | 构建警告修复 |
| 18 | 999-3057 | 665B | DTS option type 2 |
| 19 | 9991-dsa-hnat | 927B | DSA HNAT 节点 |
| 20 | 9996-ext-hnat | 2920B | External HNAT（ext_ppe） |

### 1.2 依赖关系图

```
9993 (DTS基础)
 ├── 999-3057 (DTS option type 2)
 ├── 9991-dsa-hnat (HNAT节点)
 └── 9996-ext-hnat (ext_ppe数据通路)

999-3050 (DMA mask) ──┐
999-3052 (assign重构) ┤
999-3051 (SER fix 1)  ┤── 999-3056 (MT7992 hw_path)
999-3053 (SER fix 2)  │    ├── 999-3055 (MLO TX修复)
999-3054 (memleak)    │    ├── 999-3060 (RRO init重构)
999-3065 (IRQ重构)    │    └── 999-3066 (AMSDU init重构)
                      │
                      ├── 999-3058 (hwpath WMM) ── 999-3062 (PPE drop)
                      ├── 999-3064 (WDMA disable SER)
                      ├── 999-3059 (debugfs扩展)
                      └── 999-3061 (V3_1架构) ── 999-3067 (build fix)
```

**关键依赖链**：
- 9993（DTS）是一切基础，定义 WED/WDMA/wocpu/wbsys 硬件节点
- 999-3052（assign 重构）必须在 999-3056 之前，因为 999-3056 依赖 hw_list 线性查找
- 999-3061（V3_1）是最大型补丁，引入 `mtk_wed_is_v3_1()` 分支，改变了大量 `mtk_wed_is_v3_or_greater` 的语义
- 999-3059（debugfs）引入 `wed_rev_id` 到 soc_data，999-3061 也修改了同一个结构体

### 1.3 作者和提交时间线

- Rex Lu（rex.lu@mediatek.com）：999-3050/3051/3052/3053/3054/3055/3056/3057/3058/3059/3060/3061/3065/3066
- Bo-Cun Chen（bc-bocun.chen@mediatek.com）：999-3062/3064
- sKy：999-3067

时间跨度：2024-06-05（999-3059）→ 2025-08-14（9996-ext-hnat），约 14 个月。

---

## 2. 9993.patch — DTS WED 节点替换 + wbsys 注入

### 2.1 修改了哪些 DTS 文件

- `arch/arm64/boot/dts/mediatek/mt7988a.dtsi`（唯一文件）

### 2.2 WED 节点替换前后对比

**删除的旧节点**（内核主线风格）：
```
wed0: wed@15010000  compatible="mediatek,mt7988-wed","syscon"
wed1: wed@15012000  compatible="mediatek,mt7988-wed","syscon"
wed2: wed@15014000  compatible="mediatek,mt7988-wed","syscon"
wo_ccif0/1/2, wo_ilm0/1/2, wo_dlm0/1/2, wo_cpuboot0/1/2
```

**新增的节点**（MTK SDK 风格）：
```
wed:  wed@15010000   compatible="mediatek,wed"     wed_num=<3>  pci_slot_map=<0>,<1>,<2>
wed2: wed2@15012000  compatible="mediatek,wed2"    wed_num=<3>
wed3: wed3@15014000  compatible="mediatek,wed3"    wed_num=<3>
```

**关键差异**：
1. **所有 WED 节点共享全部 3 个 reg**：每个 wed/wed2/wed3 节点都映射了 `0x15010000`、`0x15012000`、`0x15014000` 三个地址区间，而不再是各自独立映射
2. **`pci_slot_map`**：新增属性 `<0>, <1>, <2>`，让 WED 获取 PCI slot 编号
3. **`wed_num = <3>`**：声明 WED 实例总数为 3
4. **eth 节点引用变更**：`mediatek,wed = <&wed0>, <&wed1>, <&wed2>` → `mediatek,wed = <&wed>`

**新增的其他节点**：
- `wdma@15104800`：3 个 WDMA 寄存器区间（0x400 每个）
- `ap2woccif@151A5000`：AP↔WO 通信接口，3 个实例（SPI 211/212/272）
- `wocpu0_ilm@151E0000` / `wocpu1_ilm@152E0000` / `wocpu2_ilm@153E0000`：WO CPU ILM（指令本地存储），各 0x8000
- `wocpu_dlm@151E8000`：WO CPU DLM（数据本地存储），3 个实例各 0x2000，resets = `<&ethsysrst 0>`
- `cpu_boot@15194000`：WO CPU boot 地址，3 个实例

### 2.3 wbsys 注入内容

```dts
wbsys: wbsys@18000000 {
    compatible = "mediatek,wbsys";
    reg = <0 0x18000000 0 0x1000000>;   /* 16MB */
    linux,pci-domain = <4>;
    interrupts = <GIC_SPI 213~216 IRQ_TYPE_LEVEL_HIGH>;  /* 4 个中断 */
    chip_id = <0x7981>;                  /* 注意：这里写的是 0x7981，不是 0x7988 */
};
wed_pcie: wed_pcie@10003000 {
    compatible = "mediatek,wed_pcie";
    reg = <0 0x10003000 0 0x10>;
};
```

**重要发现**：`chip_id = <0x7981>` — wbsys 节点声明的 chip_id 是 0x7981（MT7981/MT7986 级别），而非 0x7988。这可能是因为 wbsys 是 WiFi 子系统的标识，而非 SoC 标识。

### 2.4 wmcpu_emi 地址修改

| 项目 | 旧值 | 新值 |
|---|---|---|
| wmcpu_emi 地址 | `0x47cc0000` | `0x50000000` |
| wmcpu_emi compatible | 无 | `"mediatek,wmcpu-reserved"` |
| wo_emi0 → wocpu0_emi | `0x4f600000`（无 compatible） | `0x4F600000`（`compatible="mediatek,wocpu0_emi"`, `shared=<0>`） |
| wo_emi1 → wocpu1_emi | `0x4f640000` | `0x4F640000`（`shared=<0>`） |
| wo_emi2 → wocpu2_emi | `0x4f680000` | `0x4F680000`（`shared=<0>`） |
| wo_data → wocpu_data | `0x4f700000`（`shared=<1>`） | `0x4F700000`（`compatible="mediatek,wocpu_data"`, `shared=<1>`） |

### 2.5 ethsysrst 替换

旧 ethsys 节点保留，但新增子节点 `ethsysrst`：
```dts
ethsysrst: reset-controller {
    compatible = "ti,syscon-reset";
    #reset-cells = <1>;
    ti,reset-bits = <0x34 4 0x34 4 0x34 4 (ASSERT_SET | DEASSERT_CLEAR | STATUS_SET)>;
};
```
这用于 `wocpu_dlm` 的 `resets = <&ethsysrst 0>`，取代了原来的 Wo CPU reset 机制。同时在文件头引入 `#include <dt-bindings/reset/ti-syscon.h>`。

---

## 3. WED 架构基础（999-3050/3052）

### 3.1 DMA mask 限制（999-3050）

**文件**：`drivers/net/ethernet/mediatek/mtk_wed.c`

**修改内容**：
1. `mtk_wed_tx_buffer_alloc()`：`__dev_alloc_page(GFP_KERNEL)` → `__dev_alloc_pages(GFP_KERNEL | GFP_DMA32, 0)`
2. `mtk_wed_hwrro_buffer_alloc()`：同上
3. `mtk_wed_attach()`：新增 `dma_set_mask_and_coherent(hw->dev, DMA_BIT_MASK(32))`

**原因**：≥4GB DRAM 的板子上，WED 硬件只能访问 32 位地址空间（4GB 以下）。如果不加 `GFP_DMA32`，内核可能分配到 4GB 以上的物理页面，WED DMA 访问会失败。`dma_set_mask_and_coherent` 确保 DMA 一致性分配也限制在 32 位。

### 3.2 WED assign 重构（999-3052）

**文件**：`drivers/net/ethernet/mediatek/mtk_wed.c`

**旧逻辑**（基于 PCI domain）：
```c
if (dev->wlan.bus_type == MTK_WED_BUS_PCIE) {
    hw = hw_list[pci_domain_nr(dev->wlan.pci_dev->bus)];
    // 直接按 PCI domain 编号选 hw
}
// MT7986 PCIE 或 AXI：遍历找空闲
for (i = 0; i < ARRAY_SIZE(hw_list); i++) {
    hw = hw_list[i];
    if (hw && !hw->wed_dev)
        goto out;
}
```

**新逻辑**（线性查找）：
```c
for (i = 0; i < ARRAY_SIZE(hw_list); i++) {
    struct mtk_wed_hw *hw = hw_list[i];
    if (!hw || hw->wed_dev)
        continue;
    hw->wed_dev = dev;
    hw->pcie_base = MTK_WED_PCIE_BASE;
    return hw;
}
return NULL;
```

**同时移除了** `mtk_wed_attach()` 中的 PCI domain > 1 检查：
```c
// 旧代码：限制 pci_domain_nr <= 1
if ((dev->wlan.bus_type == MTK_WED_BUS_PCIE &&
     pci_domain_nr(dev->wlan.pci_dev->bus) > 1) ||
    !try_module_get(THIS_MODULE))
    ret = -ENODEV;

// 新代码：只检查 module_get
if (!try_module_get(THIS_MODULE))
    ret = -ENODEV;
```

**原因**：MT7988 有 3 个 WED 实例（wed/wed2/wed3），对应 3 个 PCI slot。旧的 PCI domain 映射方式无法正确处理 3 个实例。新方式直接按 hw_list 顺序分配第一个空闲的 WED。

---

## 4. MT7992 hw_path 绑定（999-3056）

### 4.1 chip_id 0x7992 的注册

**文件**：`mtk_wed.c`、`mtk_wed.h`、`include/linux/soc/mediatek/mtk_wed.h`

MT7992 的 chip_id `0x7992` 出现在以下位置：

1. **AMSDU Eagle E1 流控修复**（`mtk_wed_amsdu_init()`）：
```c
/* eagle E1 PCIE1 tx ring 22 flow control issue */
if (dev->wlan.id == 0x7991 || dev->wlan.id == 0x7992)
    wed_clr(dev, MTK_WED_AMSDU_FIFO, MTK_WED_AMSDU_IS_PRIOR0_RING);
```
原来只对 0x7991（MT7991/Eagle）做此修复，现在扩展到 0x7992（MT7992/Eagle 的变体）。

### 4.2 wpdma_rx_ring1（MT7988 专用）

**新增 `wpdma_rx_ring1` 到 `mtk_wed_soc_data.regmap`**：

| SoC | wpdma_rx_ring0 | wpdma_rx_ring1 |
|---|---|---|
| mt7622_data | 0x770 | **0**（不支持） |
| mt7986_data | 0x770 | **0**（不支持） |
| mt7988_data | 0x7d0 | **0x7d8** |

**`wpdma_rx` 从标量改为数组**：
```c
// 旧：u32 wpdma_rx;
// 新：u32 wpdma_rx[MTK_WED_RX_QUEUES];
```

**`mtk_wed_set_wpdma()` 修改**：
```c
// 旧：
wed_w32(dev, dev->hw->soc->regmap.wpdma_rx_ring0, dev->wlan.wpdma_rx);

// 新：
wed_w32(dev, dev->hw->soc->regmap.wpdma_rx_ring0, dev->wlan.wpdma_rx[0]);
if (mtk_wed_is_v3(dev->hw))
    wed_w32(dev, dev->hw->soc->regmap.wpdma_rx_ring1, dev->wlan.wpdma_rx[1]);
```

**含义**：MT7988 WED 支持 2 个 WPDMA RX ring（ring0 + ring1），对应 MT7992 的双频/多链路接收。其他 SoC 只有 ring0。

### 4.3 RRO MSDU Page Ring 初始化

在 `mtk_wed_start()` 中新增：
```c
if (dev->wlan.hw_rro) {
    for (i = 0; i < MTK_WED_RX_PAGE_QUEUES; i++) {
        u32 count = MTK_WED_RRO_MSDU_PG_CTRL0(i) + MTK_WED_RING_OFS_COUNT;
        if (!wed_r32(dev, count))
            wed_w32(dev, count, 1);
    }
}
```
**含义**：对于 hw_rro 模式，检查所有 MSDU page ring 的 count 值，如果为 0 则设为 1。防止 WED 硬件因 count=0 而挂起。

### 4.4 AMSDU Eagle E1 Flow Control 修复（999-3055）

**文件**：`mtk_wed.c` → `mtk_wed_dma_enable()`

```c
// 旧：清除 TX_DDONE_CHK_LAST
wed_clr(dev, MTK_WED_WPDMA_GLO_CFG, MTK_WED_WPDMA_GLO_CFG_TX_DDONE_CHK_LAST);

// 新：设置 TX_DDONE_CHK_LAST
wed_set(dev, MTK_WED_WPDMA_GLO_CFG, MTK_WED_WPDMA_GLO_CFG_TX_DDONE_CHK_LAST);
```

**含义**：Eagle（MT7991/MT7992）MLO（Multi-Link Operation）模式下，TX 吞吐过低。原因是 `TX_DDONE_CHK_LAST` 被清除，导致 WED 对每个 desc 都做 DDONE 检查而非只检查 last。设置该位后只检查聚合包的最后一个 desc，减少检查开销，提升吞吐。

### 4.5 WPDMA 路径设置

MT7992 在 MT7988 上的 WPDMA 路径：
- **TX**：CPU → WED TX ring → WED WPDMA TX → WiFi WPDMA TX ring
- **RX**：WiFi WPDMA RX ring0/ring1 → WED WPDMA RX → WED WDMA RX → PSE → CPU
- **TX FREE**：WiFi WPDMA TXFREE → WED WPDMA TXFREE → WED RX ring → CPU

---

## 5. SER/Reset 联动（999-3051/3053/3054/3064/3065）

### 5.1 SER double-free hwrro buf 修复（999-3051）

**文件**：`mtk_wed.c` → `mtk_wed_rx_reset()`

```c
// 删除了这行：
mtk_wed_hwrro_free_buffer(dev);
```

**原因**：`mtk_wed_rx_reset()` 在 SER 恢复流程中被调用。此时 `mtk_wed_free_rx_buffer()` 已经释放了 RX buffer，再调用 `mtk_wed_hwrro_free_buffer()` 会 double-free hwrro 描述符和页面。

### 5.2 WDMA RX hang on WED1 after SER（999-3053）

**文件**：`mtk_wed.c`

**Bug 1 — 逻辑反转**：
```c
// mtk_wdma_rx_reset() 中：
// 旧（错误）：跳过有 desc 的 ring
if (dev->rx_wdma[i].desc)
    continue;
// 新（正确）：跳过没有 desc 的 ring
if (!dev->rx_wdma[i].desc)
    continue;
```

**Bug 2 — prefetch 缺少 reset**：
在 `mtk_wed_reset_dma()` 中，WED1 SER 后 prefetch index 和 FIFO 没有被清除，导致 WDMA RX hang。新增：
```c
/* Reset prefetch index */
wed_set(dev, MTK_WED_WDMA_RX_PREF_CFG,
    MTK_WED_WDMA_RX_PREF_RX0_SIDX_CLR | MTK_WED_WDMA_RX_PREF_RX1_SIDX_CLR);
wed_clr(dev, MTK_WED_WDMA_RX_PREX_CFG,
    MTK_WED_WDMA_RX_PREF_RX0_SIDX_CLR | MTK_WED_WDMA_RX_PREF_RX1_SIDX_CLR);

/* Reset prefetch FIFO */
wed_w32(dev, MTK_WED_WDMA_RX_PREF_FIFO_CFG,
    MTK_WED_WDMA_RX_PREF_FIFO_RX0_CLR | MTK_WED_WDMA_RX_PREF_FIFO_RX1_CLR);
wed_w32(dev, MTK_WED_WDMA_RX_PREF_FIFO_CFG, 0);
```

### 5.3 WiFi module reinsert memory leak（999-3054）

**文件**：`mtk_wed.c`

**问题**：WiFi 模块 rmmod → insmod 时，`mtk_wed_free_tx_rings()` 和 `mtk_wed_free_rx_rings()` 试图释放所有 ring，但部分 ring 可能未被 setup（`desc == NULL`），导致访问空指针或跳过已分配的 ring。

**解决方案**：引入 `MTK_WED_RING_CONFIGURED` 标志位（`BIT(0)`），在 ring setup 时设置，在 free 时检查：
```c
// free 时检查标志
if ((dev->tx_ring[i].flags & MTK_WED_RING_CONFIGURED))
    mtk_wed_free_ring(dev, &dev->tx_ring[i]);

// setup 时设置标志
ring->flags |= MTK_WED_RING_CONFIGURED;
```

**影响的函数**：
- `mtk_wed_free_rx_rings()`：新增释放 `rx_ring[]` 和 `tx_wdma[]`（之前遗漏）
- `mtk_wed_free_tx_rings()`：添加 CONFIGURED 检查
- `mtk_wed_wdma_rx_ring_setup()`：设置 CONFIGURED
- `mtk_wed_wdma_tx_ring_setup()`：设置 CONFIGURED
- `mtk_wed_tx_ring_setup()`：设置 CONFIGURED

### 5.4 WDMA disable flow for WiFi L1 SER（999-3064）

**文件**：`mtk_eth_soc.h`、`mtk_wed.c`

**新增 inline 函数** `mtk_pse_wdma_enable()`：
```c
static inline void mtk_pse_wdma_enable(struct mtk_eth *eth, int id, bool enable)
{
    u32 val = mtk_r32(eth, MTK_FE_GLO_CFG(PSE_WDMA_PORT(id)));
    if (enable)
        val &= ~MTK_FE_LINK_DOWN_P(PSE_WDMA_PORT(id));
    else
        val |= MTK_FE_LINK_DOWN_P(PSE_WDMA_PORT(id));
    mtk_w32(eth, val, MTK_FE_GLO_CFG(PSE_WDMA_PORT(id)));
}
```

**调用点**：
1. `mtk_wed_reset_dma()` 开头：`mtk_pse_wdma_enable(dev->hw->eth, dev->wdma_idx, false)` — SER 时断开 PSE→WDMA 端口
2. `mtk_wed_start()` 结尾：`mtk_pse_wdma_enable(dev->hw->eth, dev->wdma_idx, true)` — 恢复时重新连接

**原理**：WiFi L1 SER 期间，如果不断开 PSE 的 WDMA 端口，不完整的包会继续流入 PSE，导致 PSE buffer 管理进入混乱状态。通过 `MTK_FE_LINK_DOWN_P` 标志模拟链路断开，阻止包进入。

### 5.5 WED IRQ get 重构（999-3065）

**文件**：`mtk_wed.c` → `mtk_wed_irq_get()`

```c
// 旧：
ext_mask = MTK_WED_EXT_INT_STATUS_RX_DRV_COHERENT |
           MTK_WED_EXT_INT_STATUS_TKID_WO_PYLD;

// 新：
ext_mask = MTK_WED_EXT_INT_STATUS_RX_DRV_COHERENT;
```

**原因**：`TKID_WO_PYLD`（TKID 无 payload）在 V3+ 上不是致命错误，保留在 ext_mask 中会导致 WED 状态误报为异常。移除后避免误触发 SER 或其他恢复流程。

### 5.6 完整 SER→WED reset 流程图

```
WiFi SER 触发
    │
    ├─ WiFi 驱动调用 mtk_wed_device_dma_reset()
    │   └─ mtk_wed_reset_dma()
    │       ├─ 1. mtk_pse_wdma_enable(eth, wdma_idx, false)  [999-3064]
    │       │      断开 PSE→WDMA 端口，阻止不完整包进入 PSE
    │       ├─ 2. reset WED TX DMA
    │       ├─ 3. reset WDMA RX DMA
    │       │   ├─ mtk_wdma_rx_reset()  [修复逻辑反转 999-3053]
    │       │   ├─ reset prefetch index + FIFO  [999-3053]
    │       │   └─ V3_1: mtk_wed_reset_wdma_rx_dma_v3_1()  [999-3061]
    │       ├─ 4. reset WED TX BM + TX Free Agent
    │       └─ 5. reset WED WPDMA TX (mtk_wed_wpdma_tx_reset)
    │
    ├─ WiFi 驱动调用 mtk_wed_device_rx_reset() → mtk_wed_rx_reset()
    │   ├─ WO state → SER_RESET  (如果有 wo_support)
    │   ├─ V3_1: disable RRO3.1 Drv + Prefetch, reset WPDMA_RRO3_1_RX_D_DRV
    │   ├─ V3: disable RRO IND CMD, reset RRO RX TO PG
    │   ├─ disable WPDMA RX_D_DRV, reset prefetch
    │   ├─ reset RRO QM
    │   ├─ reset route QM
    │   ├─ reset WED RX DMA
    │   ├─ reset RX BM
    │   ├─ V3: reset RX PG BM
    │   ├─ WO state → ENABLE  (如果有 wo_support)
    │   └─ wed_rx_ring_reset
    │   注意：不再调用 mtk_wed_hwrro_free_buffer()  [999-3051]
    │
    ├─ WiFi 驱动重新初始化 WED rings
    │   └─ 检查 MTK_WED_RING_CONFIGURED 标志避免重复 free  [999-3054]
    │
    └─ WiFi 驱动调用 mtk_wed_device_start() → mtk_wed_start()
        ├─ mtk_wed_hw_init()
        ├─ mtk_wed_amsdu_init()
        ├─ mtk_wed_dma_enable()
        │   └─ wed_set(TX_DDONE_CHK_LAST)  [999-3055, MT7992 MLO修复]
        └─ mtk_pse_wdma_enable(eth, wdma_idx, true)  [999-3064]
               重新连接 PSE→WDMA 端口
```

---

## 6. 数据通路和 PPE 交互（999-3058/3062/3060/3066）

### 6.1 hwpath WMM 支持（999-3058）

**修改文件**：`mtk_ppe.c`、`mtk_ppe.h`、`mtk_ppe_offload.c`、`mtk_wed.h`、`include/linux/netdevice.h`

**核心变更**：在 PPE FOE entry 中增加 TID（Traffic Identifier）字段，实现 WMM（WiFi Multimedia）QoS 硬件加速。

**1. `mtk_wdma_info` 结构体新增 `tid` 字段**：
```c
struct mtk_wdma_info {
    u8 wdma_idx;
    u8 queue;
    u16 wcid;
    u8 bss;
    u8 amsdu;
    u8 tid;       // 新增
};
```

**2. `net_device_path.mtk_wdma` 新增 `tid`**：
```c
struct net_device_path {
    struct {
        u8 wdma_idx;
        u8 queue;
        u16 wcid;
        u8 bss;
        u8 amsdu;
        u8 tid;   // 新增
    } mtk_wdma;
};
```

**3. `mtk_foe_entry_set_wdma()` 签名变更**：
```c
// 旧：int txq → 新：int tid
int mtk_foe_entry_set_wdma(struct mtk_eth *eth, struct mtk_foe_entry *entry,
                           int wdma_idx, int txq, int bss, int wcid,
                           int tid, bool amsdu_en);
```
在 V3 分支中，TID 写入 `l2->amsdu` 的 `MTK_FOE_WINFO_AMSDU_TID` 字段：
```c
case 3:
    l2->w3info = FIELD_PREP(MTK_FOE_WINFO_WCID_V3, wcid) |
                 FIELD_PREP(MTK_FOE_WINFO_BSS_V3, bss);
    l2->amsdu = FIELD_PREP(MTK_FOE_WINFO_AMSDU_EN, amsdu_en);
    l2->amsdu |= FIELD_PREP(MTK_FOE_WINFO_AMSDU_TID, tid);  // 新增
    break;
```

**4. `mtk_flow_get_wdma_info()` 重构**：
- 旧：使用 `dev_fill_forward_path()` + `net_device_path_stack`
- 新：使用 `net_device_path_ctx` + 单个 `net_device_path`

关键改动是先设置 `path.mtk_wdma.tid = info->tid`，然后调用 `ndo_fill_forward_path()`，这样 WiFi 驱动可以在 path 中保留或修改 TID。最终 `memcpy(info, &path.mtk_wdma, sizeof(*info))` 一次性拷贝全部字段。

**5. TID 来源**：
```c
// mtk_flow_set_output_device() 中：
info.tid = dscp;  // DSCP (IP 头的 DSCP 字段) 直接作为 TID
```
DSCP（Differentiated Services Code Point）到 TID 的映射由 WiFi 驱动或上层完成。这里直接将 DSCP 值传入，由 WiFi 驱动的 `ndo_fill_forward_path` 回调处理实际的 TID 映射。

### 6.2 PPE drop 机制（999-3062）

**修改文件**：`mtk_eth_soc.h`、`mtk_wed.c`、`include/linux/soc/mediatek/mtk_wed.h`

**1. 新增 `mtk_ppe_drop_config()` inline 函数**：
```c
static inline void mtk_ppe_drop_config(struct mtk_eth *eth, u32 config)
{
    if (mtk_is_netsys_v1(eth))
        return;
    mtk_w32(eth, config, PSE_PPE_DROP(0));
    if (MTK_HAS_CAPS(eth->soc->caps, MTK_RSTCTRL_PPE1))
        mtk_w32(eth, config, PSE_PPE_DROP(1));
    if (MTK_HAS_CAPS(eth->soc->caps, MTK_RSTCTRL_PPE2))
        mtk_w32(eth, config, PSE_PPE_DROP(2));
}
```
写入 PSE_PPE_DROP 寄存器（PPE0/PPE1/PPE2），控制 PSE 对 PPE 的丢包策略。

**2. 新增 `mtk_wed_ppe_drop()` 回调**：
```c
static void mtk_wed_ppe_drop(struct mtk_wed_device *dev, bool enable)
{
    u32 val = mtk_wed_is_v3_1(dev->hw) ? 0x100 : 0x2300;
    mtk_ppe_drop_config(dev->hw->eth, enable ? val : 0x0);
}
```

**drop 值差异**：
- V3（MT7988）：`0x2300`
- V3_1（MT7987）：`0x100`

**3. 注册为 WED ops**：
```c
.ppe_drop = mtk_wed_ppe_drop,
```
WiFi 驱动可通过 `mtk_wed_device_ppe_drop(dev, true/false)` 控制丢包。

**含义**：当 WiFi 驱动检测到拥塞或需要丢包时，通过此接口让 PSE 层面的 PPE 端口直接丢弃包，避免包继续在 PSE→PPE→CPU 之间消耗带宽。

### 6.3 RRO_RX_D_DRV init 重构（999-3060）

**文件**：`mtk_wed.c` → `mtk_wed_start_hw_rro()`

```c
// 删除了这行：
wed_set(dev, MTK_WED_RRO_RX_D_CFG(2), MTK_WED_RRO_MSDU_PG_DRV_CLR);
```

保留：
```c
wed_w32(dev, MTK_WED_RRO_MSDU_PG_RING2_CFG, MTK_WED_RRO_MSDU_PG_DRV_CLR);
```

**原因**：`MTK_WED_RRO_RX_D_CFG(2)` 的 `DRV_CLR` 和 `MSDU_PG_RING2_CFG` 的 `DRV_CLR` 是两个不同的清除操作。原来两处都写，实际只需要 `MSDU_PG_RING2_CFG` 处清除即可。删除冗余的 `RRO_RX_D_CFG(2)` 清除避免潜在的副作用。

**注意**：999-3061 补丁进一步将 `MTK_WED_RRO_MSDU_PG_RING2_CFG` 替换为 `dev->hw->soc->regmap.msdu_pg_ring2_cfg`（V3 = 0xe58，V3_1 = 0xe2c），使寄存器地址可配置。

### 6.4 AMSDU init value 重构（999-3066）

**文件**：`mtk_wed.c` → `mtk_wed_amsdu_init()`

```c
// 旧：
wed_w32(dev, MTK_WED_AMSDU_STA_INFO_INIT, MTK_WED_AMSDU_STA_RMVL |
    MTK_WED_AMSDU_STA_WTBL_HDRT_MODE | ...);

// 新：移除 MTK_WED_AMSDU_STA_RMVL
wed_w32(dev, MTK_WED_AMSDU_STA_INFO_INIT,
    MTK_WED_AMSDU_STA_WTBL_HDRT_MODE | ...);
```

**原因**：`MTK_WED_AMSDU_STA_RMVL`（Remove VLAN）在 AMSDU 初始化时不应该被设置，因为 VLAN 标签需要保留在 AMSDU 子帧中以便正确路由。移除后 AMSDU 聚合不再剥离 VLAN tag。

### 6.5 完整数据通路图：WiFi RX → WED → WDMA → PPE → HNAT → eth TX

```
═══════════════════════════════════════════════════════════════════════
WiFi RX 加速路径（V3 / MT7988 + MT7992）
═══════════════════════════════════════════════════════════════════════

[WiFi MAC] ──收到无线帧──→ [WiFi WPDMA RX Ring0/Ring1]
                                    │
                    ┌───────────────┘
                    ▼
            [WED WPDMA RX]  (reg 0x7d0/0x7d8)
                    │ WED 从 WPDMA ring 读取 RX 描述符
                    ▼
            [WED WPDMA RX_D Engine]
                    │ prefetch → process → desc done
                    ▼
            [WED WDMA RX]  (WED→WDMA 桥接)
                    │ WED 将帧通过 WDMA 发送给 PSE
                    ▼
            [WDMA RX Ring]  (reg WDMA_RING_RX)
                    │ WDMA DMA 传输到内存
                    ▼
            [PSE (Packet Switch Engine)]
                    │ PSE 根据 sport 路由
                    ├──→ [PPE0/PPE1/PPE2]  (HNAT 硬件加速)
                    │       │ PPE 查找 FOE 表
                    │       │ HIT → 直接转发（硬件 fast path）
                    │       │ MISS → 送 CPU 处理
                    │       ▼
                    │   [HNAT FOE Entry]
                    │       ├─ wdma_idx: 哪个 WDMA
                    │       ├─ wcid: WiFi Client ID
                    │       ├─ bss: BSS ID
                    │       ├─ tid: Traffic ID (WMM QoS)  [999-3058]
                    │       └─ amsdu_en: AMSDU 聚合标志
                    │
                    └──→ [GDM (Gigabit Data MAC)]
                            │ → eth0/eth1/eth2 TX
                            ▼
                        [外部网络]

═══════════════════════════════════════════════════════════════════════
RRO (Reliable Receive Offload) 路径（hw_rro = V3）
═══════════════════════════════════════════════════════════════════════

[WiFi MAC] ──→ [WPDMA RRO RX Ring]  (MSDU 级别的重排)
                    │
                    ▼
            [WED RRO RX_D Engine]  (reg RRO_RX_D_RX)
                    │ 重排后的有序 MSDU
                    ├──→ [WED RRO MSDU Page Ring 0/1/2]
                    │       │ MSDU 页面管理
                    │       ▼
                    │   [WED RRO PG BM]  (Page Buffer Manager)
                    │
                    └──→ [WED RRO IND CMD]
                            │ 重排指示命令
                            ▼
                        [WED RRO QM]  (Queue Manager)
                            │ → WDMA → PSE → PPE → eth

═══════════════════════════════════════════════════════════════════════
TX 加速路径（eth → PPE → WED → WiFi）
═══════════════════════════════════════════════════════════════════════

[外部网络] ──→ [eth RX]
                    │
                    ▼
            [PSE] ──→ [PPE HNAT]
                    │ FOE entry 查找
                    │ HIT → 修改目标为 WDMA
                    ▼
            [WED WDMA TX Ring]
                    │ WDMA TX → WED
                    ▼
            [WED TX BM]  (Token Buffer Manager)
                    │ 分配 TKID
                    ▼
            [WED WPDMA TX Ring0/Ring1]
                    │ WED → WiFi WPDMA TX
                    ▼
            [WED AMSDU Engine]  (可选聚合)
                    │ MT7992: Eagle E1 flow control fix
                    ▼
            [WiFi MAC TX] ──→ [无线发射]

═══════════════════════════════════════════════════════════════════════
TX FREE 路径（WiFi → WED → CPU 确认发送完成）
═══════════════════════════════════════════════════════════════════════

[WiFi MAC] ──TX 完成中断──→ [WPDMA TXFREE Ring]
                                    │
                                    ▼
                            [WED WPDMA RX (TX FREE)]
                                    │ 回收 TKID
                                    ▼
                            [WED TX TKID Free]
                                    │
                                    ▼
                            [WED RX Ring] ──→ [CPU napi]
```

---

## 7. Extended WED debugfs（999-3059，只 MT7988 部分）

### 7.1 debugfs 节点完整列表

补丁在 `mtk_wed_hw_add_debugfs()` 中注册的节点：

| 节点名 | 权限 | 适用版本 | 内容 |
|---|---|---|---|
| `txinfo` | 0400 | 所有（V2+） | TX 环/队列状态 + ring Qcnt 计算 |
| `rxinfo` | 0400 | 所有（V2+） | RX 环/RRO/WDMA/BM 状态 |
| `cfg` | 0600 | 所有（V2+） | **新增** 全面的硬件配置寄存器 dump |
| `amsdu` | 0400 | V3+ | AMSDU 引擎状态 |
| `rro` | 0400 | V3+ | RRO 状态 |
| `reg_set` | 0200 | 所有 | 写 WED 寄存器 |

### 7.2 每个节点的读取内容（V3/MT7988 部分）

#### 7.2.1 txinfo（V3 额外部分 `regs_v3[]`）
- `WED_TX_TKID_STATUS`：Total Free Tx TKID number

#### 7.2.2 txinfo（通用部分重构后新增）

**WPDMA RX (TX FREE)**：
- `WPDMA_RX1` ring: BASE/CNT/CIDX/DIDX/Qcnt

**WED WPDMA RX (TX FREE)**：
- `WED_WPDMA_RX_MIB(0/1)`
- `WED_WPDMA_RING_RX(0/1)`: ring BASE/CNT/CIDX/DIDX/Qcnt（RX_TYPE1 计算）
- `WED_WPDMA_RX_COHERENT_MIB(0)`
- `WED_WPDMA_RX_EXTC_FRE`

**WED RX (TX FREE)**：
- `WED_RX_MIB(0/1)`
- `WED_RING_RX(0/1)`: ring（RX_TYPE2 计算）

**WED WDMA RX**：
- `WED_WDMA_RX_MIB(0/1)`
- `WED_WDMA_RING_RX(0/1)`: ring（RX_TYPE1 计算）
- `WED_WDMA_RX_THRES(0/1)`
- `WED_WDMA_RX_RECYCLE_MIB(0/1)`
- `WED_WDMA_RX_PROCESSED_MIB(0/1)`

**WDMA RX**：
- `WDMA_GLO_CFG`
- `WDMA_RING_RX(0/1)`: ring（WDMA_RX 类型计算）

#### 7.2.3 rxinfo（V3 额外部分 `regs_wed_v3[]`）

**WED PG BM**（RRO Page Buffer Manager）：
- `WED_RRO_PG_BM_BASE`, `WED_RRO_PG_BM_ADD_BASE_H`
- `WED_RRO_PG_BM_PTR` (HEAD/TAIL)
- `WED_RRO_PG_BM_STATUS`, `WED_RRO_PG_BM_INTF`
- `WED_RRO_PG_BM_ERR_STATUS`, `WED_RRO_PG_BM_OPT_CTRL`
- `WED_RRO_PG_BM_TOTAL_DMAD`

**WED RX RRO DATA**：
- `WED_RRO_RX_D_RX_CNT(0/1)`: MAX_CNT + MAGIC_CNT
- `WED_RRO_RX_D_RX(0/1)`: ring (RRO_DATA_RING 类型)
- `WED_RRO_RX_D_CFG(0/1/2)`

**WED RX MSDU PAGE**：
- `WED_RRO_MSDU_PG_RING_CFG(0/1/2)` + `RING_CFG1(0/1/2)`
- `WED_RRO_MSDU_PG_CTRL0/1/2(0/1/2)`：9 组寄存器

**WED RX IND CMD**：
- `RRO_IND_CMD_SIGNATURE`: VLD, MAGIC_CNT, SW_PROC_IDX, DMA_IDX
- `WED_IND_CMD_RX_CTRL0`: MAGIC_CNT_PROC_IDX, MAGIC_CNT, PREFETCH_FREE_CNT, PROC_IDX
- `WED_IND_CMD_RX_CTRL1/2`: BASE_M, MAX_CNT
- `WED_RRO_CFG0`, `WED_RRO_CFG1`: MAX_WIN_SZ, ACK_SN_BASE_M, PARTICL_SE_ID

**WED ADDR ELEM**：
- `WED_ADDR_ELEM_CFG0`, `WED_ADDR_ELEM_CFG1`: PREFETCH_FREE_CNT, PARTICL_SE_ID_BASE_M

**WED Route QM**：
- `WED_RTQM_ENQ_I2Q_DMAD_CNT` 等计数器

#### 7.2.4 rxinfo（通用部分重构后新增）

**WED RX INT info**：
- `WED_PCIE_INT_CTRL`, `WED_PCIE_INT_REC`
- `WED_WPDMA_INT_STA_REC`, `WED_WPDMA_INT_MON`
- `WED_WPDMA_INT_CTRL`, `WED_WPDMA_INT_CTRL_TX/RX/TX_FREE`
- `WED_WPDMA_STATUS`, `WED_WPDMA_D_ST`
- `WED_WPDMA_RX_D_GLO_CFG`

**WED RX**：
- `WED_RING_RX_DATA(0/1)`: ring（RX_TYPE2 计算）

**WED WPDMA RX**：
- `WED_WPDMA_RING_RX_DATA(0/1)`: ring（RX_TYPE1 计算）
- `WED_WPDMA_RX_D_MIB(0/1)`
- `WED_WPDMA_RX_D_RECYCLE_MIB(0/1)` — 新增
- `WED_WPDMA_RX_D_PROCESSED_MIB(0/1)`
- `WED_WPDMA_RX_D_COHERENT_MIB`
- `WED_WPDMA_RX_D_ERR_STATUS` — 新增

**WED WO RRO**：
- `WED_RROQM_FDBK_MIB`, `WED_RROQM_FDBK_COHERENT_MIB` — 新增

#### 7.2.5 cfg 节点（完全新增）

全面的寄存器 dump，包含 6 个分组：

1. **WED basic info**：REV_ID, CTRL, CTRL2, EXT_INT_STATUS/MASK, STATUS, GLO_CFG, INT_STATUS/MASK, AXI_CTRL
2. **WED TX buf info**：BM_STATUS, TX_BM_BASE/CTRL/STATUS/DYN_THR/RECYC, TX_TKID_CTRL/TKID/DYN_THR/INTF/RECYC, 各 MIB 计数器
3. **WED RX BM info**：RX_BM_RX_DMAD, RX_BM_BASE, RX_BM_INIT_PTR, RX_BM_PTR, RX_BM_BLEN, RX_BM_STS, RX_BM_INTF2/INTF, RX_BM_ERR_STS
4. **WED RRO QM**：RROQM_GLO_CFG, MIOD_CTRL0~3, FDBK_CTRL0~3, RROQ_BASE_L/H, MIOD_CFG
5. **WED PCI Host Control**：PCIE_CFG_BASE/INTM, PCIE_INT_TRIGGER/REC/INTM_REC, PCIE_INT_CTRL
6. **WED_WPDMA basic info**：WPDMA_STATUS, INT_STA_REC, GLO_CFG, CFG_BASE/INT_MASK/TX/TX_FREE, CTRL, RX_GLO_CFG, RX_RING0/RING1
7. **WED_WDMA basic info**：WDMA_STATUS, WDMA_INFO, GLO_CFG, RESET_IDX, LOAD_DRV_IDX/CRX_IDX, SPR, INT_STA_REC/TRIGGER/CTRL/CLR, CFG_BASE, OFFSET0/1
8. **WDMA basic info**：GLO_CFG, INT_MASK/STATUS, INFO, FREEQ_THRES, INT_STS_GRP0/1/2, INT_GRP1/2, SCH_Q01/Q23_CFG

### 7.3 Ring Qcnt 计算

新增 3 种 ring 队列深度计算方式：

```c
// TX ring: cidx 是写指针，didx 是读指针
#define CAL_TX_QCNT(cidx, didx, cnt) ((cidx >= didx) ? (cidx - didx) : (cidx - didx + cnt))

// RX TYPE1: cidx 低 12 位有效
#define CAL_RX_QCNT_TYPE1(cidx, didx, cnt) (_didx > (_cidx & 0xfff) ? ...)

// RX TYPE2: 直接比较
#define CAL_RX_QCNT_TYPE2(cidx, didx, cnt) ((_didx > _cidx) ? ...)
```

### 7.4 重要寄存器地址修正

| 寄存器 | 旧地址 | 新地址 | 说明 |
|---|---|---|---|
| MTK_WED_WPDMA_STATUS | 0x068 | 0x064 | 移到正确位置 |
| MTK_WED_WDMA_STATUS | 无 | 0x068 | 新增（占用旧的 WPDMA_STATUS 地址） |
| MTK_WED_RX_BM_PTR_HEAD | GENMASK(32,16) | GENMASK(31,16) | 修正位宽（32 位寄存器不可能 32:16） |

### 7.5 wed_rev_id per-SoC

| SoC | wed_rev_id |
|---|---|
| mt7622_data | 0（无版本寄存器） |
| mt7986_data | 0x4 |
| mt7988_data | 0x4 |
| mt7987_data（999-3061 新增） | 0x4 |

`mtk_wed_attach()` 中使用 `wed_r32(dev, dev->hw->soc->regmap.wed_rev_id)` 读取版本，而不是固定读 `MTK_WED_REV_ID`（0x004）。对 mt7622（rev_id=0）则跳过读取。

---

## 8. MT7987 V3_1 架构对 MT7988 的影响（999-3061，只 MT7988 部分）

### 8.1 V3 → V3_1 架构变化

**新增版本枚举**：
```c
enum mtk_wed_hw_version {
    MTK_WED_DISABLE,
    MTK_WED_HW_V1,     // = 1
    MTK_WED_HW_V2,     // = 2
    MTK_WED_HW_V3,     // = 3 (MT7988)
    MTK_WED_HW_V3_1 = 5, // MT7987
};

enum mtk_wed_hwrro_mode {
    MTK_WED_HWRRO_DISABLE,
    MTK_WED_HWRRO_V3,    // MT7988 RRO
    MTK_WED_HWRRO_V3_1,  // MT7987 RRO
};
```

**MT7988 vs MT7987 SoC 数据对比**：

| 字段 | mt7988_data | mt7987_data |
|---|---|---|
| wed_rev_id | 0x4 | 0x4 |
| tx_bm_tkid | 0x0c8 | 0x0c8 |
| wpdma_rx_ring0 | 0x7d0 | **0**（不支持） |
| wpdma_rx_ring1 | 0x7d8 | **0**（不支持） |
| reset_idx_tx_mask | GENMASK(1,0) | GENMASK(1,0) |
| reset_idx_rx_mask | GENMASK(7,6) | GENMASK(7,6) |
| msdu_pg_ring2_cfg | **0xe58** | **0xe2c** |
| tx_ring_desc_size | sizeof(mtk_wed_bm_desc) | sizeof(mtk_wed_bm_desc) |
| wdma_desc_size | 2 * sizeof(mtk_wdma_desc) | 2 * sizeof(mtk_wdma_desc) |
| wo_support | **1** | **0** |

**版本选择逻辑**：
```c
case 3:
    hw->soc = MTK_HAS_CAPS(eth->soc->caps, MT7988_CAPS) ?
              &mt7988_data : &mt7987_data;
    hw->version = MTK_HAS_CAPS(eth->soc->caps, MT7988_CAPS) ?
                  MTK_WED_HW_V3 : MTK_WED_HW_V3_1;
    break;
```

### 8.2 MT7988 受影响的代码路径

999-3061 大量将 `mtk_wed_is_v3_or_greater()` 替换为 `mtk_wed_is_v3()`，使 V3_1 走不同分支。以下是 MT7988（V3）受影响的关键路径：

#### 8.2.1 `mtk_wed_get_pcie_base()`
```c
// 旧：if (!mtk_wed_is_v3_or_greater(dev->hw)) return MTK_WED_PCIE_BASE;
// 新：if (!mtk_wed_is_v3(dev->hw)) return MTK_WED_PCIE_BASE;
```
**影响**：V3_1（MT7987）使用默认 `MTK_WED_PCIE_BASE`，V3（MT7988）按 index 选择 BASE0/1/2。MT7988 行为不变。

#### 8.2.2 `mtk_wed_amsdu_init()`
- V3：使用 `MTK_WED_AMSDU_HIFTXD_BASE_L` 寄存器
- V3_1：使用 `MTK_WED_HIFTXD_BASE_L` 寄存器（不同地址）
- V3：执行 sta 参数初始化 + qmem 初始化
- V3_1：跳过 sta 参数初始化和 qmem 初始化

#### 8.2.3 `mtk_wed_hwrro_buffer_alloc/free/init()`
- V3（`MTK_WED_HWRRO_V3`）：执行 hwrro buffer 分配
- V3_1（`MTK_WED_HWRRO_V3_1`）：直接返回 0，跳过 hwrro

V3_1 的 `mtk_wed_hwrro_init()` 新增：
```c
if (dev->wlan.hw_rro == MTK_WED_HWRRO_V3_1) {
    wed_set(dev, MTK_WED_RRO_CTRL, MTK_WED_RRO_CTRL_VER_SEL);
    wed_set(dev, MTK_WED_WPDMA_RRO3_1_RX_PREF_CFG, MTK_WED_WPDMA_RRO3_1_RX_PREF_EN);
    return;
}
```

#### 8.2.4 `mtk_wed_set_wpdma()`
V3_1 新增完整函数 `mtk_wed_v3_1_set_wpdma()`：
- TX：设置 `WPDMA_CFG_TX0_CIDX/DIDX`、`WPDMA_CFG_TX1_CIDX/DIDX`
- TX FREE：设置 `WPDMA_CFG_TX_FREE_CIDX/DIDX`
- RX：设置 `WPDMA_RRO3_1_RX_GLO_CFG_BASE`
- RRO data rings：设置 `WPDMA_RRO_RX_RING_CIDX/DIDX`
- V3 HWRRO：设置 MSDU PG ring CIDX/DIDX
- V3_1 HWRRO：设置 `WPDMA_RRO3_1_RX_RING_CIDX/DIDX`

**MT7988 影响**：V3 仍走原路径，但 `wpdma_tx` 从标量改为 `wpdma_tx[0]`（数组），与 999-3056 的 `wpdma_rx[]` 变更一致。

#### 8.2.5 `mtk_wed_hw_init()`
- V3：TKID CTRL 使用 `VLD_GRP_NUM_V3`/`RSV_GRP_NUM_V3`
- V3_1：TKID CTRL 使用 `VLD_GRP_NUM_V3`/`RSV_GRP_NUM_V3`，但阈值用 `nbuf/128` 而非 `size/128`
- V3：切换到 new BM architecture，清除 `LEGACY_EN`
- V3_1：保持 legacy BM，使用 `TX_BM_RANGE_CFG` + `TX_BM_PKT_CNT_V3_1`(17408)
- V3：执行 WPDMA RX_D reset/prefetch reset
- V3_1：跳过 WPDMA RX_D reset，跳过 `mtk_wed_rro_hw_init()`

#### 8.2.6 `mtk_wed_rx_reset()`
- V3_1 HWRRO：disable RRO3.1 Drv + Prefetch，reset `WPDMA_RRO3_1_RX_D_DRV`
- V3 HWRRO：disable RRO IND CMD，reset RRO RX TO PG
- V3_1：跳过 WPDMA RX_D disable/reset 和 RRO QM reset
- V3_1：route QM 和 RX DMA 总是走 reset 路径（`if (ret || mtk_wed_is_v3_1(dev->hw))`）
- V3_1：跳过 RX PG BM reset（只有 V3 HWRRO 才执行）
- V3_1：跳过 WO state 切换（`wo_support=0`）

#### 8.2.7 `mtk_wed_reset_dma()`
原 `mtk_wed_reset_dma()` 被拆分为：
- `mtk_wed_reset_dma()`：主函数，调用子函数
- `mtk_wed_reset_wdma_rx_dma()`：V3 及以下使用
- `mtk_wed_reset_wdma_rx_dma_v3_1()`：V3_1 专用，使用 recycle mode
- `mtk_wed_wpdma_tx_reset()`：提取出来的 WPDMA TX reset

V3_1 的 WPDMA TX reset 额外清除 `MTK_WED_CTRL_WPDMA_INT_AGENT_EN`。

#### 8.2.8 `mtk_wed_dma_enable()`
- V3_1：跳过 `WPDMA_GLO_CFG_RX_DRV_R0_PKT_PROC/CRX_SYNC` 设置
- V3_1：prefetch 设置 `DDONE2_EN`（V3 清除它）
- V3_1：设置 `WPDMA_GLO_CFG_TXD_VER`
- V3_1：跳过 `WPDMA_RX_D_GLO_CFG` 配置
- V3：设置 `WPDMA_RX_D_PREF_CFG`（V3_1 跳过）
- V3_1：跳过 `mtk_wed_check_wfdma_rx_fill()` 检查

#### 8.2.9 `mtk_wed_start_hw_rro()`
- V3 HWRRO：enable `msdu_pg_ring2_cfg` DRV_EN
- V3_1 HWRRO：enable `WPDMA_RRO3_1_RX_GLO_CFG_RX_DRV_EN`
- V3_1：使用 `WPDMA_INT_CTRL_RX_RRO_3_1_EN/CLR/TRIG` 中断
- V3_1：跳过 MSDU PG ring setup

#### 8.2.10 `mtk_wed_configure_irq()`
- V3_1：使用 `MTK_WED_INT_CTRL`（0x218）寄存器配置 RX 中断
- V3：使用 `MTK_WED_WPDMA_INT_CTRL_RX`（0x530）寄存器

#### 8.2.11 `mtk_wed_bus_init()`
V3_1 额外设置 `MTK_WED_PCIE_INT_CLR`（0x550），在 PCIE 中断触发后需要显式清除。

#### 8.2.12 `mtk_wed_set_ext_int()`
```c
// 旧 V3：
mask = MTK_WED_EXT_INT_STATUS_RX_DRV_COHERENT | MTK_WED_EXT_INT_STATUS_TKID_WO_PYLD;
// 新 V3 + V3_1：
mask = MTK_WED_EXT_INT_STATUS_RX_DRV_COHERENT;
```
（与 999-3065 一致，但 999-3061 独立做了同样的修改）

#### 8.2.13 WO 支持
- `mtk_wed_wo_init()`：V3_1（wo_support=0）直接返回 0
- `mtk_wed_wo_deinit()`：V3_1 直接返回
- `mtk_wed_wo_reset()`：V3_1 在 reset 后直接返回
- `mtk_wed_mcu_msg_update()`：V3_1 直接返回 0
- `mtk_wed_start()`：V3_1 跳过 MID RDY 设置

#### 8.2.14 `mtk_wed_rx_ring_setup()`
V3_1 提前返回（不设置 WPDMA rx ring base/count），因为 V3_1 的 ring 由 `mtk_wed_v3_1_set_wpdma()` 统一配置。

#### 8.2.15 `mtk_wed_get_rx_capa()`
```c
// V3 和 V3_1 都需要 hw_rro 才返回 true
case MTK_WED_HW_V3:
case MTK_WED_HW_V3_1:
    return dev->wlan.hw_rro;
```

#### 8.2.16 `mtk_wed_is_amsdu_supported()`
```c
// 旧：return dev->version == 3;
// 新：return dev->version > MTK_WED_HW_V2;  // V3 和 V3_1 都支持 AMSDU
```

#### 8.2.17 V3_1 新增寄存器（`mtk_wed_regs.h`）
```c
MTK_WED_INT_CTRL              0x218
MTK_WED_HIFTXD_BASE_L(_n)     0x320 + n*4
MTK_WED_TX_BM_RANGE_CFG       0x098
MTK_WED_WPDMA_CFG_TX0_CIDX    0x588
MTK_WED_WPDMA_CFG_TX_FREE_CIDX 0x58c
MTK_WED_WPDMA_CFG_TX_FREE_DIDX 0x594
MTK_WED_WPDMA_CFG_TX1_CIDX    0x5A0
MTK_WED_WPDMA_CFG_TX0_DIDX    0x5b0
MTK_WED_WPDMA_CFG_TX1_DIDX    0x5cc
MTK_WED_WPDMA_RRO3_1_RX_D_RX  0x814
MTK_WED_WPDMA_RRO3_1_RX_GLO_CFG 0x824
MTK_WED_WPDMA_RRO3_1_RX_GLO_CFG_BASE 0x834
MTK_WED_WPDMA_RRO3_1_RX_D_RX_MIB 0x840
MTK_WED_WPDMA_RRO3_1_RX_PREF_CFG 0x850
MTK_WED_WPDMA_RRO3_1_RX_RING_CIDX 0x864
MTK_WED_WPDMA_RRO3_1_RX_RING_DIDX 0x888
MTK_WED_RRO_CTRL              0x8fc
MTK_WED_WPDMA_RRO_RX_RING_CIDX(_n) 0xea0 + n*4
MTK_WED_WPDMA_RRO_RX_RING_DIDX(_n) 0xef8 + n*4
MTK_WED_RRO_MSDU_PG_RING_CFG_CIDX(_n) 0xde8 + n*8
MTK_WED_RX_BM_RANGE_CFG       0xda0
MTK_WED_RRO_MSDU_PG_RING_CFG_DIDX(_n) 0xe44 + n*8
MTK_WED_RRO_PG_BM_RANGE_CFG   0xec8
MTK_WED_PCIE_INT_CLR          0x550
MTK_WED_RESET_WPDMA_RRO3_1_RX_D_DRV BIT(7)
```

---

## 9. DTS option type 2（999-3057）

### 9.1 MT7988 DTS option type 2 是什么

**文件**：`arch/arm64/boot/dts/mediatek/mt7988d-rfb.dts`

```dts
&pcie0 {
    slot0: pcie@0,0 {
        reg = <0x0000 0 0 0 0>;
        mt7996@0,0 {
            option_type = <2>;
        };
    };
};
```

**含义**：在 PCIE0 slot0 下声明 MT7996（MT7992 的 WiFi 驱动名称）设备，`option_type = <2>` 是 MTK SDK 的自定义属性。

`option_type` 告诉 WED 驱动 WiFi 设备的连接方式：
- **type 1**：传统方式，WED 直接通过 PCI domain 映射
- **type 2**：新方式，WED 通过 `pci_slot_map` DTS 属性映射（对应 9993.patch 中的 `pci_slot_map = <0>, <1>, <2>`）

这与 999-3052（assign 重构不再基于 PCI domain）配合：WiFi 驱动在 `mtk_wed_device_attach()` 时不再需要 PCI domain 信息，而是通过 `option_type` + `pci_slot_map` 让 DTS 声明映射关系。

**注意**：此补丁只启用了 `pcie0`（slot0），`pcie1` 保持 `status = "disabled"`。这意味着 MT7992 只使用一个 PCIe slot。

---

## 10. HNAT 相关补丁（9991/9996）

### 10.1 DSA HNAT（9991-dsa-hnat）

**文件**：`arch/arm64/boot/dts/mediatek/mt7988a.dtsi`

新增 HNAT 节点：
```dts
hnat: hnat@15000000 {
    compatible = "mediatek,mtk-hnat_v5";
    reg = <0 0x15100000 0 0x80000>;    /* PPE 寄存器空间，512KB */
    resets = <&ethsys 0>;
    reset-names = "mtketh";
    mtketh-wan = "eth1";
    mtketh-lan = "lan";
    mtketh-lan2 = "eth2";
    mtketh-max-gmac = <3>;
    mtketh-ppe-num = <3>;              /* 3 个 PPE 引擎 */
    ext-devices-prefix = "usb","wwan","rmnet","eth3","eth4","phy";
};
```

**关键信息**：
- `compatible = "mediatek,mtk-hnat_v5"`：HNAT v5 版本（对应 MT7988 netsys V3）
- `mtketh-ppe-num = <3>`：3 个 PPE 引擎（PPE0/PPE1/PPE2），与 WED 的 3 个实例对应
- `reg = 0x15100000`：PPE 寄存器基地址（不是 ethsys 的 0x15000000）
- WAN = eth1，LAN = "lan"（DSA bridge），LAN2 = eth2

### 10.2 External HNAT（9996-ext-hnat）

**文件**：`drivers/net/ethernet/mediatek/mtk_eth_soc.c`、`mtk_eth_soc.h`

**核心概念**：`ext_ppe` 标志标识需要通过外部 PPE（而非内置 PPE）转发的包。

**1. TX 路径修改**：
```c
// mtk_tx_dma 结构体新增字段
struct mtk_tx_dma_desc_info {
    ...
    u8 ext_ppe:1;   // 新增
};

// 在 mtk_prepare_dma_info() 中设置
.ext_ppe = HNAT_SKB_CB2(skb)->magic == 0x78681415,
```
当 skb 的 CB2（control buffer 2）中 magic 值为 `0x78681415` 时，标记为 ext_ppe 包。

**2. TX DMA 描述符修改**：
```c
// ext_ppe 包的 FPORT 设置
if (info->ext_ppe) {
    data &= ~(0xf << TX_DMA_FPORT_SHIFT_V2);
    data |= 0x3 << TX_DMA_FPORT_SHIFT_V2;   // FPORT = 3（外部 PPE）
}

// ext_ppe 包不设置 SPTAG
if (info->ext_ppe != 1)
    data |= TX_DMA_SPTAG_V3;
```

**3. RX 路径修改**：
```c
// 从 PPE 返回的包，sport = 4 或 PPE_CPU_REASON = HIT_BIND_FORCE_TO_CPU
if ((mac == 4) || ((FIELD_GET(MTK_RXD5_PPE_CPU_REASON, trxd.rxd5)) == HIT_BIND_FORCE_TO_CPU)) {
    mac = 1;          // 重定向到 GDM1
    sent_ppd = 1;     // 标记为 PPE 转发包
}

// 后续处理
if (sent_ppd) {
    skb->protocol = eth_hdr(skb)->h_proto;   // 重新解析协议
    skb->dev = eth->netdev[1];               // 发到 eth1
}
```

**4. PSE reset 移除**：
```c
// 删除了 PSE reset（原来在 eth restart 时执行）
// mtk_w32(eth, RST_GL_PSE, MTK_RST_GL);
// mtk_w32(eth, 0, MTK_RST_GL);
```
移除 PSE 全局 reset 可能是为了避免影响 HNAT 表和其他 PSE 用户。

**含义**：External HNAT 机制允许包从内置 PPE 流出，经过外部处理后再通过特定 magic 标记回流到 eth 驱动，由 eth 驱动重定向到正确的网络接口。这用于支持外接网络处理器或特殊的数据通路需求。

---

## 11. MT7992 + MT7988 完整加速链路

### 11.1 初始化序列

```
1. DTS 解析（9993 + 999-3057 + 9991）
   ├─ 解析 wed/wed2/wed3 节点，获取 reg/interrupt/pci_slot_map
   ├─ 解析 wbsys 节点（chip_id=0x7981, pci-domain=4）
   ├─ 解析 wdma、ap2woccif、wocpu_ilm/dlm/boot 节点
   ├─ 解析 hnat 节点（mtk-hnat_v5, ppe_num=3）
   └─ 解析 pcie0 slot0 mt7996（option_type=2）

2. eth 驱动 probe
   ├─ mtk_wed_add_hw() × 3（index=0/1/2）
   │   ├─ 根据 MT7988_CAPS 选择 mt7988_data + MTK_WED_HW_V3
   │   ├─ 注册 wed_ops（含 ppe_check, ppe_drop, start_hw_rro 等）
   │   └─ 创建 debugfs 节点（txinfo/rxinfo/cfg/amsdu/rro）
   ├─ 初始化 PPE × 3
   └─ 初始化 HNAT（mtk-hnat_v5）

3. WiFi 驱动（mt7996/mt7992）probe
   ├─ mtk_wed_device_attach()
   │   ├─ mtk_wed_assign()：线性查找 hw_list 找空闲 WED  [999-3052]
   │   ├─ mtk_wed_attach()
   │   │   ├─ dma_set_mask_and_coherent(32bit)  [999-3050]
   │   │   ├─ 读取 wed_rev_id
   │   │   ├─ mtk_wed_tx_buffer_alloc()（GFP_DMA32）  [999-3050]
   │   │   ├─ mtk_wed_rro_alloc()
   │   │   └─ mtk_wed_wo_init()（wo_support=1）
   │   └─ 设置 dev->wlan.id = 0x7992
   ├─ mtk_wed_device_rx_ring_setup() × N
   ├─ mtk_wed_device_rro_rx_ring_setup() × N
   ├─ mtk_wed_device_msdu_pg_rx_ring_setup() × N
   ├─ mtk_wed_device_ind_rx_ring_setup()
   └─ mtk_wed_device_start_hw_rro()
       ├─ mtk_wed_start()
       │   ├─ mtk_wed_bus_init()（PCIE 中断路由）
       │   ├─ mtk_wed_set_wpdma()
       │   │   ├─ wpdma_rx[0] → WED_WPDMA_RX_RING0 (0x7d0)
       │   │   ├─ wpdma_rx[1] → WED_WPDMA_RX_RING1 (0x7d8)  [999-3056]
       │   │   └─ RRO rings 配置
       │   ├─ mtk_wed_hw_init()
       │   │   ├─ TX BM 初始化（TKID CTRL, V3 new BM architecture）
       │   │   ├─ RX BM 初始化
       │   │   └─ RRO 初始化
       │   ├─ mtk_wed_amsdu_init()
       │   │   └─ Eagle E1 fix: 0x7992 清除 IS_PRIOR0_RING  [999-3056]
       │   ├─ mtk_wed_dma_enable()
       │   │   └─ wed_set(TX_DDONE_CHK_LAST)  [999-3055]
       │   └─ mtk_pse_wdma_enable(eth, wdma_idx, true)  [999-3064]
       └─ WiFi FW 下载完成后 enable RRO MSDU PG DRV
```

### 11.2 TX 加速路径

```
[应用程序 send()]
    │
    ▼
[TCP/IP 协议栈]
    │
    ▼
[路由查找] → 确定输出设备为 WiFi 接口
    │
    ▼
[HNAT hook (PRE_ROUTING)]
    │ 查找 FOE 表
    ├─ MISS → 走慢速路径 → CPU → WiFi 驱动 → WED WDMA TX → WiFi
    │
    └─ HIT → 硬件加速
        │ FOE entry 含 wdma_idx/wcid/bss/tid/amsdu_en  [999-3058]
        │ TX DMA FPORT 指向 WDMA
        ▼
    [PSE] → [WDMA TX]
        │
        ▼
    [WED WDMA TX Ring] → [WED TX BM]（分配 TKID）
        │
        ▼
    [WED WPDMA TX Ring] → [WED AMSDU Engine]（可选聚合）
        │ Eagle E1: TX_DDONE_CHK_LAST 已设置  [999-3055]
        ▼
    [WiFi WPDMA TX Ring] → [WiFi MAC TX] → [无线发射]
```

### 11.3 RX 加速路径

```
[无线接收]
    │
    ▼
[WiFi MAC RX] → [WiFi WPDMA RX Ring0/Ring1]
    │                ring0: 主 RX ring
    │                ring1: MT7988 专用第二 RX ring  [999-3056]
    ▼
[WED WPDMA RX_D Engine]
    │ prefetch → process → DDONE
    ▼
[WED WDMA RX] → [WDMA RX Ring]
    │
    ▼
[PSE (Packet Switch Engine)]
    │ sport 标识来自 WDMA
    ├─ PPE drop 检查  [999-3062]
    │   mtk_ppe_drop_config: V3 drop value = 0x2300
    │
    ▼
[PPE0/PPE1/PPE2] HNAT 查找
    │ FOE entry 查找
    ├─ HIT_BIND → 硬件转发
    │   │ 修改 DMAC/SMAC/端口
    │   ▼
    │   [PSE] → [GDM] → [eth0/eth1/eth2 TX] → [外部网络]
    │
    └─ MISS → 送 CPU
        │ mtk_wed_ppe_check() → mtk_ppe_check_skb()
        ▼
    [CPU napi] → [协议栈] → [应用]

RRO 路径（hw_rro = MTK_WED_HWRRO_V3）:
[WiFi MAC] → [WPDMA RRO RX] → [WED RRO Engine]
    │ MSDU 重排
    ├─ [WED RRO RX_D] → [WDMA] → [PSE] → [PPE] → [eth]
    ├─ [WED RRO MSDU PG] → 页面管理
    └─ [WED RRO IND CMD] → 重排指示
```

### 11.4 SER 恢复路径

```
[WiFi 检测到异常] → 触发 SER (Station Error Recovery)
    │
    ├─ L1 SER（轻度恢复）
    │   ├─ mtk_wed_device_dma_reset()
    │   │   └─ mtk_wed_reset_dma()
    │   │       ├─ mtk_pse_wdma_enable(false)  [999-3064]
    │   │       ├─ reset WED TX DMA
    │   │       ├─ mtk_wed_reset_wdma_rx_dma()  [V3 路径]
    │   │       │   ├─ mtk_wdma_rx_reset()  [修复逻辑反转 999-3053]
    │   │       │   ├─ disable WDMA RX DRV
    │   │       │   ├─ reset prefetch index + FIFO  [999-3053]
    │   │       │   └─ reset WDMA RX DRV
    │   │       ├─ reset WED TX BM + TX Free Agent
    │   │       └─ mtk_wed_wpdma_tx_reset()
    │   │
    │   ├─ mtk_wed_device_rx_reset() → mtk_wed_rx_reset()
    │   │   ├─ WO → SER_RESET state
    │   │   ├─ disable RRO IND CMD, reset RRO
    │   │   ├─ disable WPDMA RX_D, reset prefetch
    │   │   ├─ reset RRO QM, Route QM
    │   │   ├─ reset WED RX DMA, RX BM, RX PG BM
    │   │   ├─ WO → ENABLE state
    │   │   └─ wed_rx_ring_reset
    │   │   注意：不 free hwrro buffer  [999-3051]
    │   │
    │   ├─ WiFi 固件重载
    │   │
    │   └─ mtk_wed_device_start()
    │       ├─ mtk_wed_hw_init()
    │       ├─ mtk_wed_amsdu_init()  [999-3066: 移除 RMVL]
    │       ├─ mtk_wed_dma_enable()  [999-3055: 设置 TX_DDONE_CHK_LAST]
    │       └─ mtk_pse_wdma_enable(true)  [999-3064]
    │
    └─ L0 SER（完全恢复，类似 rmmod/insmod）
        ├─ mtk_wed_device_detach()
        │   ├─ mtk_wed_wo_reset()
        │   ├─ mtk_wed_free_rx_rings()  [999-3054: 检查 CONFIGURED]
        │   └─ mtk_wed_free_tx_rings()  [999-3054: 检查 CONFIGURED]
        └─ 重新走完整初始化序列
```

---

## 12. 排障索引

### 12.1 常见问题 → 补丁映射

| 症状 | 根因 | 修复补丁 | 关键函数 |
|---|---|---|---|
| ≥4GB DRAM 板子 WED DMA 失败 | DMA 地址超 32 位 | 999-3050 | `dma_set_mask_and_coherent`, `GFP_DMA32` |
| 3 个 WED 实例无法正确分配 | PCI domain 映射不支持 3 实例 | 999-3052 | `mtk_wed_assign()` 线性查找 |
| MT7992 RX 只有一个 ring | 缺少 wpdma_rx_ring1 | 999-3056 | `wpdma_rx[MTK_WED_RX_QUEUES]`, `wpdma_rx_ring1=0x7d8` |
| MT7992 MLO TX 吞吐低 | TX_DDONE_CHK_LAST 被清除 | 999-3055 | `wed_set(TX_DDONE_CHK_LAST)` |
| SER 后 hwrro double-free | rx_reset 重复释放 | 999-3051 | 移除 `mtk_wed_hwrro_free_buffer` |
| SER 后 WED1 WDMA RX hang | rx_wdma 条件反转 + prefetch 未清除 | 999-3053 | 修复 `!desc` + prefetch reset |
| rmmod/insmod WiFi 后内存泄漏 | 未初始化的 ring 被 free | 999-3054 | `MTK_WED_RING_CONFIGURED` 标志 |
| L1 SER 后 PSE 混乱 | WDMA 端口未断开 | 999-3064 | `mtk_pse_wdma_enable(false)` |
| WED 状态误报 | TKID_WO_PYLD 误判 | 999-3065 | 移除 `TKID_WO_PYLD` 从 ext_mask |
| WMM QoS 无法硬件加速 | FOE entry 无 TID 字段 | 999-3058 | `tid` 字段 + `MTK_FOE_WINFO_AMSDU_TID` |
| PPE 无法控制丢包 | 缺少 PPE drop 接口 | 999-3062 | `mtk_ppe_drop_config()`, `mtk_wed_ppe_drop()` |
| RRO init 副作用 | 冗余 DRV_CLR | 999-3060 | 移除 `RRO_RX_D_CFG(2)` 的 DRV_CLR |
| AMSDU 剥离 VLAN | STA_RMVL 被设置 | 999-3066 | 移除 `MTK_WED_AMSDU_STA_RMVL` |
| debugfs 信息不足 | 缺少 cfg 节点和 Qcnt | 999-3059 | 新增 `wed_hw_cfg_fops` + ring Qcnt |
| MT7987 WED 不工作 | 缺少 V3_1 架构支持 | 999-3061 | `mtk_wed_is_v3_1()` + mt7987_data |
| QDMA PPPQ 数组越界 | 循环 64 但数组 16 | 999-3067 | `MTK_QDMA_NUM_QUEUES` |
| HNAT FORTIFY 警告 | memcpy 绕过 FORTIFY | 999-3067 | `hnat_copy_foe_info()` with `offsetof` |
| ext PPE 包路由错误 | 无 ext_ppe 标识 | 9996 | `ext_ppe` flag + magic `0x78681415` |

### 12.2 关键寄存器速查

| 寄存器 | 地址 | 说明 |
|---|---|---|
| WED_REV_ID | 0x004 | WED 版本 ID |
| WED_CTRL | 0x008 | WED 全局控制 |
| WED_GLO_CFG | 0x020→（实际在别处） | 全局 DMA 配置 |
| WED_WPDMA_GLO_CFG | 0x? | WPDMA 全局配置（含 TX_DDONE_CHK_LAST） |
| WED_WPDMA_RX_RING0 | 0x7d0 | WPDMA RX Ring0 基地址 |
| WED_WPDMA_RX_RING1 | 0x7d8 | WPDMA RX Ring1 基地址（MT7988 专用） |
| WED_RRO_MSDU_PG_RING2_CFG | 0xe58 (V3) / 0xe2c (V3_1) | RRO MSDU Page Ring2 配置 |
| WED_AMSDU_FIFO | ? | AMSDU FIFO 配置（含 IS_PRIOR0_RING） |
| WED_WDMA_RX_PREF_CFG | 0xa14 | WDMA RX Prefetch 配置 |
| WED_WDMA_RX_PREF_FIFO_CFG | 0xa1c | WDMA RX Prefetch FIFO |
| PSE_PPE_DROP(0/1/2) | ? | PSE PPE 丢包配置 |
| MTK_FE_GLO_CFG(PSE_WDMA_PORT) | ? | PSE WDMA 端口链路控制 |

### 12.3 MT7992 chip_id 0x7992 出现位置汇总

| 位置 | 代码 | 作用 |
|---|---|---|
| mtk_wed_amsdu_init() | `if (dev->wlan.id == 0x7991 \|\| dev->wlan.id == 0x7992)` | Eagle E1 PCIE1 TX ring 22 flow control 修复 |

### 12.4 MT7988 (V3) 特有代码路径汇总

1. `wpdma_rx_ring1 = 0x7d8`（双 RX ring）
2. `mtk_wed_is_v3()` → new BM architecture（清除 LEGACY_EN）
3. `mtk_wed_is_v3()` → WPDMA RX_D prefetch 配置
4. `mtk_wed_is_v3()` → RRO IND CMD + MSDU PG 初始化
5. `mtk_wed_is_v3()` → PCIE base 按 index 选择（BASE0/1/2）
6. `wo_support = 1` → WO CPU 固件加载和通信
7. `mtk_wed_is_v3()` → IRQ 配置使用 `WPDMA_INT_CTRL_RX`（非 `INT_CTRL`）
8. `mtk_wed_is_v3()` → `mtk_wed_check_wfdma_rx_fill()` 检查
9. PPE drop value = `0x2300`
10. `mtketh-ppe-num = <3>` → 3 个 PPE 引擎

### 12.5 值得注意的发现

1. **wbsys chip_id = 0x7981 而非 0x7988**：DTS 中 wbsys 节点声明的 chip_id 是 0x7981，这是 WiFi 子系统标识，不是 SoC 标识。MT7988 SoC 的 WED 版本通过 `MTK_HAS_CAPS(eth->soc->caps, MT7988_CAPS)` 判断。

2. **所有 WED 节点共享全部 3 个 reg 映射**：每个 wed/wed2/wed3 节点都映射了全部 3 个 WED 地址区间，这与内核主线做法完全不同。SDK 通过 `wed_num` 和 `pci_slot_map` 来区分实例。

3. **999-3061 和 999-3065 都做了 ext_mask 修改**：两个补丁独立地将 V3+ 的 ext_mask 从 `RX_DRV_COHERENT | TKID_WO_PYLD` 改为只 `RX_DRV_COHERENT`。这是补丁序列中的重复修改，不会冲突但说明此修改在不同开发分支中独立完成。

4. **999-3055 反转了 999-3061 中的同一位**：999-3061 在 `mtk_wed_dma_enable()` 中设置了 `TX_DDONE_CHK | TX_DDONE_CHK_LAST | RX_DRV_EVENT_PKT_FMT_CHK | RX_DRV_UNS_VER_FORCE_4`，而 999-3055 将 `TX_DDONE_CHK_LAST` 从 `wed_clr` 改为 `wed_set`。两者结合后最终效果是设置 `TX_DDONE_CHK_LAST`。

5. **9996-ext-hnat 的 magic 0x78681415**：这是一个硬编码的 magic number，用于标识从外部 PPE 回流的包。没有对应的文档或宏定义，是 HNAT 模块和 eth 驱动之间的私有协议。

6. **PSE reset 被移除**（9996-ext-hnat）：原来 eth restart 时会执行 `RST_GL_PSE` 全局 reset，被移除。这可能是为了避免 reset PSE 时影响 HNAT 表项和其他 PSE 用户（如 WED 数据通路）。

7. **V3_1 的 recycle mode**：`mtk_wed_reset_wdma_rx_dma_v3_1()` 使用了特殊的 recycle mode 来安全清除 WDMA RX，这是 V3 没有的。V3_1 的 WDMA 硬件行为不同，需要先进入 recycle mode 排空 outstanding 描述符再 disable。

8. **option_type = 2 只在 pcie0 启用**：mt7988d-rfb.dts 中只启用了 pcie0 的 slot0，pcie1 保持 disabled。这意味着当前配置只支持单 WiFi 模块（单 WED 实例激活），尽管硬件有 3 个 WED 实例。

9. **hnat reg 地址 0x15100000 与 ethsys 0x15000000 不同**：HNAT 节点的 reg 是 PPE 寄存器空间，不是 ethsys。ethsys 是 SoC 级别的时钟/reset 控制器，PPE 是包处理引擎。

10. **wpdma_tx 从标量改为数组**：999-3061 将 `u32 wpdma_tx` 改为 `u32 wpdma_tx[MTK_WED_TX_QUEUES]`，与 999-3056 的 `wpdma_rx[]` 变更对称。这支持多 TX queue 的 WPDMA 配置。
