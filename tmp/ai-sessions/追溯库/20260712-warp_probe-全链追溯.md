# warp_probe 全链追溯报告

> 生成时间: 2026-07-10 (第一版)
> 文件位置: `package/mtk/drivers/warp/src/warp_main.c:398`
> 环境限制: 不使用 Grep，全量逐行 Read

---

## 前置声明

我已完整阅读以下规则文件：`docs/01-rules.md`、`docs/02-engineering.md`、`docs/03-知识文档使用指南.md`，以及 `.kimi-code/skills/` 下全部 8 个 skill 文件。

---

## 调用链编号-001: warp_probe 入口

**入口**: `warp_main.c:398-484`

```c
static int
warp_probe(struct platform_device *pdev)
```

### 函数签名与局部变量

| 变量 | 类型 | 行号 |
|------|------|------|
| `heart_beat` | `u32` | 402 (`#ifdef WED_RX_HW_RRO_2_0`) |
| `enable` | `u8` | 404，初始化为 1 |
| `warp` | `struct warp_entry *` | 405 |
| `wed` | `struct wed_entry *` | 406 |
| `wdma` | `struct wdma_entry *` | 407 |
| `wifi` | `struct wifi_entry *` | 408 |
| `hw` | `struct wifi_hw *` | 409 |
| `bus` | `struct warp_bus *` | 410, 初始化为 `warp_bus_get()` |

### 函数执行流程总览

```
line 410: bus = warp_bus_get()
line 412: warp = warp_entry_assign_by_pdev(pdev)
line 414-417: if (warp == NULL) return -1
line 419: memset(&warp->wdma.res_ctrl, 0, ...)  // [锁/内存边界]
line 421-423: #ifdef WED_RX_HW_RRO_2_0 → warp_msg_init(warp->idx)
line 426-427: wifi = &warp->wifi; hw = &wifi->hw;
line 429-430: if (warp_set_dma_mask(pdev, hw)) return -1
line 433: warp_mtable_build_hw(warp)
line 435-438: wed = &warp->wed; wed->warp = warp; wed->sw_conf = &warp->sw_conf; wed_init(pdev, warp->idx, wed)
line 439: wed_entry_proc_init(warp, wed)
line 440-442: #ifdef WED_RX_D_SUPPORT → rxbm_proc_init(warp, wed)
line 444-447: wdma = &warp->wdma; wdma_init(pdev, warp->idx, wdma, wed->ver)
line 448: wdma_entry_proc_init(warp, wdma)
line 449-464: #ifdef WED_INTER_AGENT_SUPPORT → (多个子调用)
line 466-478: #ifdef WED_RX_HW_RRO_2_0 → woif_init(warp, bus) + 错误处理
line 479-480: if (wifi->ops->set_attach) wifi->ops->set_attach(wifi->hw.priv, true)
line 482-483: 日志返回 0
```

### 条件编译宏列表

| 宏名 | 出现位置 | 是否为当前平台启用 | 说明 |
|------|---------|-------------------|------|
| `WED_RX_HW_RRO_2_0` | warp_main.c:401,421,466 | 需确认 | RRO 2.0 卸载路径 |
| `WED_RX_D_SUPPORT` | warp_main.c:440 | 需确认 | RX 数据面支持 |
| `WED_INTER_AGENT_SUPPORT` | warp_main.c:449 | 需确认 | 内部代理中断支持 |

---

## 调用链编号-002: warp_bus_get()

**入口**: `warp_main.c:112-116` → **调用来源**: 行 410

### 实现

```c
static inline struct warp_bus *
warp_bus_get(void)
{
    return &sys_wc.bus;
}
```

### 分析

- 返回全局 `struct warp_ctrl sys_wc` 的 `bus` 成员地址
- `sys_wc` 是文件级静态全局变量（`warp_main.c:62`）
- 内联函数，无错误路径
- **不涉及 EXPORT_SYMBOL**

### 关键变量

- `sys_wc` (static `struct warp_ctrl`): 全局 warp 控制结构体，在 `warp_main.c:62` 定义
- `sys_wc.bus` (struct warp_bus): 包含 PCIe 基地址、中断映射等

---

## 调用链编号-003: warp_entry_assign_by_pdev()

**入口**: `warp_main.c:193-213` → **调用来源**: 行 412

### 实现

```c
static struct warp_entry *
warp_entry_assign_by_pdev(void *pdev)
{
    u8 i;
    struct warp_ctrl *warp_ctrl = warp_ctrl_get();
    struct warp_entry *entry;

    for (i = 0; i < warp_ctrl->warp_num; i++) {
        entry = &warp_ctrl->entry[i];
        if (entry->pdev == NULL && entry->pdriver.probe != NULL) {
            entry->pdev = pdev;
            warp_dbg(WARP_DBG_OFF, "...prob success!...");
            return &warp_ctrl->entry[i];
        }
        else
            warp_dbg(WARP_DBG_INF, "...fail entry:[%d]\n", ...);
    }
    return NULL;
}
```

### 分析

1. 内部调 `warp_ctrl_get()` → 返回 `&sys_wc`
2. 遍历 `warp_ctrl->entry[0..warp_num-1]`
3. 条件: `entry->pdev == NULL && entry->pdriver.probe != NULL`
4. 找到则设置 `entry->pdev = pdev` 并返回该 entry
5. 找不到返回 `NULL`

### 返回值处理

- **NULL** → `warp_probe` 行 414-417: 打错误日志并 `return -1`，调用链结束
- **非 NULL** → 继续后续初始化

### 异常路径

- 如果所有 entry 均已占用（`pdev != NULL`），返回 NULL
- 如果所有 entry 的 `pdriver.probe == NULL`，始终跳过，返回 NULL

### 关键变量

- `warp_ctrl->warp_num`: WED 设备数量，从 DTS `wed_num` 属性读取（见 `wed_get_entry_num()`）
- `warp_ctrl->entry[i].pdev`: 当前绑定的 platform_device
- `warp_ctrl->entry[i].pdriver.probe`: 驱动 probe 函数指针，需外部注册

---

## 调用链编号-004: warp_set_dma_mask()

**入口**: `warp_main.c:351-392` → **调用来源**: 行 429 (若失败则 `return -1`)

### 实现

```c
static int
warp_set_dma_mask(struct platform_device *pdev, struct wifi_hw *hw)
{
    // 第一部分：streaming DMA mask
    if (hw->non_coherent_dma_addr_size > 32) {
        if (!dma_set_mask(&pdev->dev, DMA_BIT_MASK(hw->non_coherent_dma_addr_size))) {
            dev_info(... "Using %dbit DMA for streaming map\n", ...);
        } else if (!dma_set_mask(&pdev->dev, DMA_BIT_MASK(32))) {
            dev_info(... "Using 32bit DMA for streaming map\n");
        } else {
            dev_err(... "No usable streaming DMA configuration, aborting\n");
            return -1;
        }
    } else {
        if (!dma_set_mask(&pdev->dev, DMA_BIT_MASK(32))) {
            dev_info(... "Using 32bit DMA for streaming map\n");
        } else {
            dev_err(... "No usable streaming DMA configuration, aborting\n");
            return -1;
        }
    }
    // 第二部分：coherent DMA mask
    if (hw->coherent_dma_addr_size > 32) {
        // ... 尝试大尺寸，回退到 32bit
    } else {
        // ... 尝试 32bit
    }
    return 0;
}
```

### 返回值处理

- **非 0** → `warp_probe` 行 430: `return -1`，调用链终止
- **0** → 继续执行

### 异常路径

- streaming mask 和 coherent mask 各自独立尝试，任一失败则 `return -1`
- 有降级逻辑: 64bit → 32bit → 报错

---

## 调用链编号-005: warp_mtable_build_hw()

**入口**: `regs/reg_v3/warp_hw.c:4632-4699` → **调用来源**: warp_main.c:433

### 实现

```c
void
warp_mtable_build_hw(struct warp_entry *warp)
{
    struct wifi_entry *wifi = &warp->wifi;
    struct wifi_hw *hw = &wifi->hw;
    struct warp_wifi_cr_map *m = &warp->mtbl[0];
    int i;
    #define MTBL_ADD(_wifi_cr, _warp_cr) \
        do { m->warp_cr = _warp_cr; m->wifi_cr = _wifi_cr; m++; } while(0)

    // 中断状态/掩码映射
    MTBL_ADD(hw->int_sta,    WED_INT_STA);
    MTBL_ADD(hw->int_mask,   WED_INT_MSK);

    // #ifdef WED_RX_SUPPORT: RX event ring 映射
    MTBL_ADD(hw->event.base, WED_RX0_CTRL0);
    MTBL_ADD(hw->event.cnt,  WED_RX0_CTRL1);
    MTBL_ADD(hw->event.cidx, WED_RX0_CTRL2);
    MTBL_ADD(hw->event.didx, WED_RX0_CTRL3);

    // #ifdef WED_TX_SUPPORT: TX ring 映射 (最多2个)
    for (i = 0; i < hw->tx_ring_num; i++) { ... }

    // #ifdef WED_RX_D_SUPPORT: RX ring 映射 (最多2个)
    for (i = 0; i < hw->rx_ring_num; i++) { ... }

    // #ifdef WED_RX_HW_RRO_3_0_DBG_MEMCPY: RRO 3.0 debug 映射

    MTBL_ADD(0, 0);   // 表结束标记
}
```

### 分析

- 构建 `warp->mtbl[]` CR 映射表，将 WARP 域 CR 地址转换为 WiFi 域 CR 地址
- 每个表项: `struct warp_wifi_cr_map { u32 wifi_cr; u32 warp_cr; }`
- 表大小上限: `MAX_MAP_TABLE_SIZE` (32)
- 该表在后续 `wifi_cr_get()`（`warp_hw.c:2618`）中被查询，用于将 WED CR 地址翻译为 WiFi CR 地址

### 异常路径

- 无返回错误路径（void 函数）
- 如果 `tx_ring_num` 或 `rx_ring_num` 超过 2，打印错误日志但继续
- 如果表项超出 `MAX_MAP_TABLE_SIZE`，静默溢出（**返回值未检查**）

### 关键变量

- `warp->mtbl[0..]`: CR 映射数组
- `hw->tx_ring_num`, `hw->rx_ring_num`: 环形队列数量
- `WED_INT_STA`, `WED_INT_MSK` 等宏: WED 硬件寄存器地址（在 reg_v3/wed_hw.h 中定义）

---

## 调用链编号-006: wed_init()

**入口**: `wed.c:1240-1292` → **调用来源**: warp_main.c:438

### 实现

```c
int
wed_init(struct platform_device *pdev, u8 idx, struct wed_entry *wed)
{
    int ret = -1;
    struct resource *res;
    u32 irq;
    unsigned long base_addr;
    struct warp_entry *warp = NULL;

    // 获取 DTS 中的内存资源
    res = platform_get_resource(pdev, IORESOURCE_MEM, TO_RES_IDX(idx));
    if (!res) { return -EINVAL; }

    // 获取 IRQ
    irq = platform_get_irq(pdev, TO_RES_IDX(idx));
    // IO 映射
    base_addr = (unsigned long)devm_ioremap(&pdev->dev, res->start, resource_size(res));

    wed->base_addr = base_addr;
    wed->pdev = pdev;
    wed->irq = irq;
    wed->cr_base_addr = res->start;

    warp_conf_hwcap(wed);       // 配置硬件能力
    wed_ring_init(wed);         // 分配 TX/RX 环

    if (wed->warp)
        warp = (struct warp_entry *)wed->warp;
    else
        goto err;

    #ifdef WED_RX_D_SUPPORT
    #ifdef WED_RX_HW_RRO_2_0
        warp_wed_rro_init(wed);   // RRO 初始化（在 warp_mt7988.c 中）
    #endif
    #endif

    #ifdef WED_DYNAMIC_TXBM_SUPPORT
        if (IS_WED_HW_CAP(wed, WED_HW_CAP_DYN_TXBM))
            regist_dl_dybm_task(wed);
    #endif

    wed_ser_init(wed);          // SER (单错误恢复) 初始化 (extern)
    ret = 0;

err:
    return ret;
}
```

### 子调用分析

| 子函数 | 位置 | 说明 |
|--------|------|------|
| `platform_get_resource()` | 内核 API | 获取 DTS IORESOURCE_MEM |
| `platform_get_irq()` | 内核 API | 获取 DTS 中断号 |
| `devm_ioremap()` | 内核 API | IO 内存映射 |
| `warp_conf_hwcap()` | warp_hw.c:3044 | 设置 `wed->hw_cap` 能力位 |
| `wed_ring_init()` | wed.c:1086 | 分配 TX/RX DMA 环 |
| `warp_wed_rro_init()` | warp_mt7988.c:162 | RRO FIFO 分配 (仅 RRO 2.0) |
| `regist_dl_dybm_task()` | 待查 | 动态 TX BM 任务 (仅 DYN_TXBM) |
| `wed_ser_init()` | warp_ser.c (extern) | SER 初始化 |

### 异常路径

- `platform_get_resource` 失败 → `return -EINVAL`
- `wed->warp == NULL` → `goto err` → `return -1`
- `wed_ring_init` 内部失败 → 打印错误但函数继续 (返回初始值)

### 关键变量

- `TO_RES_IDX(idx)`: 宏，`CONFIG_WARP_NEW_DTS_FORMAT` 时返回 0，否则返回 `idx`
- `wed->ver`, `wed->sub_ver`, `wed->hw_cap`: 在 `warp_conf_hwcap()` 中填充

---

## 调用链编号-007: warp_conf_hwcap()

**入口**: `regs/reg_v3/warp_hw.c:3044-3075` → 在 `wed_init()` 中被调用

### 实现

```c
void
warp_conf_hwcap(struct wed_entry *wed)
{
    warp_wed_ver(wed);      // 读取 WED_REV_ID 寄存器获取版本
    wed->hw_cap = 0;
    if (wed->ver >= 2) {
        wed->hw_cap |= WED_HW_CAP_32K_TXBUF;
        #ifdef WED_RX_D_SUPPORT
            wed->hw_cap |= WED_HW_CAP_RX_OFFLOAD;
            wed->hw_cap |= WED_HW_CAP_RX_WOCPU;
        #endif
        if (wed->sub_ver)
            wed->hw_cap |= WED_HW_CAP_TXD_PADDING;
        if (wed->ver >= 3) {
            // RRO_3_0_DBG / RRO_3_0_DBG_MEMCPY 条件能力
        }
    }
}
```

### 分析

- `warp_wed_ver()` 读取 `WED_REV_ID` 寄存器获取 `ver`, `sub_ver`, `branch`, `eco`
- 根据版本号设置能力位，供后续代码分支使用

---

## 调用链编号-008: wed_ring_init()

**入口**: `wed.c:1086-1125` → 在 `wed_init()` 中被调用

### 实现

```c
static int wed_ring_init(struct wed_entry *entry)
{
    struct wed_res_ctrl *res_ctrl = &entry->res_ctrl;
    struct wed_tx_ctrl *tx_ctrl = &res_ctrl->tx_ctrl;
    int ret = 0;

    wed_tx_ring_init(entry, tx_ctrl);   // 分配 TX 环
    #ifdef WED_RX_D_SUPPORT
        #ifdef WED_RX_HW_RRO_2_0
            wed_rx_ring_init(entry, rx_ctrl);
        #endif
        #if defined(WED_RX_HW_RRO_3_0) || defined(WED_RX_HW_RRO_3_1)
            if (wifi_cap_rro_3_0 || wifi_cap_rro_3_1)
                wed_rx_rro_data_ring_init(entry, rx_ctrl);
        #endif
        #ifdef WED_RX_HW_RRO_3_0
            if (wifi_cap_rro_3_0) {
                wed_rx_rro_page_ring_init(entry, rx_ctrl);
                wed_rx_rro_ind_cmd_ring_init(entry, rx_ctrl);
            }
        #endif
        #ifdef WED_RX_HW_RRO_3_1
            if (wifi_cap_rro_3_1)
                wed_rx_rro_3_1_ring_init(entry, rx_ctrl);
        #endif
    #endif
    return ret;   // 始终返回 0 (即使是失败情况)
}
```

### 分析

- **条件编译路径繁多**: RRO 2.0 / 3.0 / 3.1 各自对应不同的 ring 初始化
- **返回值始终为 0**: 子函数失败（如 alloc fail）会打印错误但不影响返回值
- 这意味着 `wed_init()` 无法检测到 `wed_ring_init` 的内部失败

### 异常路径（静默消耗）

- `wed_tx_ring_init` 内部 alloc 失败 → 打印 `WARP_DBG_ERR` 日志 → 执行 `wed_tx_ring_exit` → 返回 -1 → **但 `wed_ring_init` 不检查返回值**
- `wed_rx_ring_init` 同理

---

## 调用链编号-009: wed_entry_proc_init()

**入口**: `warp_proc.c:1580-1596` → **调用来源**: warp_main.c:439

### 实现

```c
int
wed_entry_proc_init(struct warp_entry *warp, struct wed_entry *wed)
{
    struct proc_dir_entry *root = (struct proc_dir_entry *)warp->proc;
    struct proc_dir_entry *proc;

    proc = proc_create_data(PROC_WED_DIR, 0, root, &proc_wed_fops, wed);
    if (!proc) {
        warp_dbg(WARP_DBG_ERR, "create %s failed!\n", PROC_WED_DIR);
        return -1;
    }
    wed->proc = (void *)proc;
    return 0;
}
```

### 分析

- 在 `/proc/warp_ctrl/warp{N}/wed` 创建 proc 文件
- 失败打印错误并返回 -1
- **调用方 warp_probe 不检查该返回值**（行 439 无 if 判断）

---

## 调用链编号-010: wdma_init()

**入口**: `wdma.c:416-452` → **调用来源**: warp_main.c:447

### 实现

```c
int
wdma_init(struct platform_device *pdev, u8 idx, struct wdma_entry *wdma, u8 ver)
{
    struct device_node *node = NULL;
    struct resource res;
    int ret = 0;

    node = of_find_compatible_node(NULL, NULL, WDMA_DEV_NODE);
    ret = of_address_to_resource(node, idx, &res);
    if (ret) return -ENODEV;

    wdma->base_phy_addr = res.start;
    wdma->base_addr = (unsigned long)of_iomap(node, idx);
    wdma->pdev = pdev;
    wdma->ver = ver;

    ret = warp_get_wdma_port(wdma, idx);   // 设置 WDMA TX/RX 端口号
    if (ret) return ret;

    wdma_ring_init(wdma);   // 初始化 WDMA 环
    return 0;
}
```

### 子调用分析

| 子函数 | 位置 | 说明 |
|--------|------|------|
| `of_find_compatible_node()` | 内核 API | 查找 DTS 节点 "mediatek,wed-wdma" |
| `of_address_to_resource()` | 内核 API | 获取 DTS 地址资源 |
| `of_iomap()` | 内核 API | IO 内存映射 |
| `warp_get_wdma_port()` | warp_mt7988.c:457 | 设置 port 号 (MT7988: tx=3, rx=8/9/13) |
| `wdma_ring_init()` | wdma.c:358 | 配置 WDMA 环深度 |

### 异常路径

- `of_address_to_resource` 失败 → `return -ENODEV`
- `warp_get_wdma_port` 失败 → `return -EINVAL`
- `wdma_ring_init` 内部失败（打印日志但不影响返回值）→ **调用方不感知**

---

## 调用链编号-011: wdma_entry_proc_init()

**入口**: `warp_proc.c:1546-1562` → **调用来源**: warp_main.c:448

### 实现

```c
int
wdma_entry_proc_init(struct warp_entry *warp, struct wdma_entry *wdma)
{
    struct proc_dir_entry *root = (struct proc_dir_entry *)warp->proc;
    struct proc_dir_entry *proc;

    proc = proc_create_data(PROC_WDMA_DIR, 0, root, &proc_wdma_fops, wdma);
    if (!proc) { return -1; }
    wdma->proc = (void *)proc;
    return 0;
}
```

### 分析

- 在 `/proc/warp_ctrl/warp{N}/wdma` 创建 proc 文件
- **调用方 warp_probe 不检查返回值**

---

## 调用链编号-012: #ifdef WED_INTER_AGENT_SUPPORT 块

**入口**: `warp_main.c:449-464` → **条件编译**: 需确认 `WED_INTER_AGENT_SUPPORT` 是否定义

### 子调用链

```
line 451: wifi_chip_set_irq(wifi, WIFI_REQUEST_IRQ, wed->irq)
    → warp_wifi.c 中实现
    → 如果 hw->msi_enable 为真:
line 454: warp_bus_msi_set(warp, bus, enable)
    → warp_mt7988.c:69 → 空函数 (return 0;)
line 456-457: wifi_chip_probe(wifi, wed->irq, wed->ver, wed->sub_ver,
                               wed->branch, wed->hw_cap)
    → warp_wifi.c 中实现 → 最终调用 wifi->ops->chip_probe()
line 459: warp_pdma_mask_set_hw(wed, *wifi->hw.p_int_mask)
    → warp_hw.h 声明, warp_hw.c 实现
line 461: warp_bus_set_hw(wed, bus, warp->idx, wifi->hw.msi_enable, wifi->hw.hif_type)
    → warp_mt7988.c:349 → 配置 PCIe 中断映射
line 463: warp_wifi_set_hw(wed, wifi)
    → warp_hw.c:4573 → 配置 WED 到 WPDMA 的 CR 地址映射
```

### 当前配置状态

如果 `WED_INTER_AGENT_SUPPORT` **未定义**，整个块被跳过，其中包含关键的 `wifi_chip_probe()` 调用。这意味着 WiFi 芯片 probe 被延迟到其他地方执行。

---

## 调用链编号-013: #ifdef WED_RX_HW_RRO_2_0 woif_init 块

**入口**: `warp_main.c:466-478` → **条件编译**: `WED_RX_HW_RRO_2_0`

### 实现

```c
if (woif_init(warp, bus) < 0) {
    warp_dbg(WARP_DBG_INF, "%s(): WO FM DL failed!\n", __func__);
    warp_fwdl_get_wo_heartbeat(&warp->woif.fwdl_ctrl, &heart_beat, warp->idx);
    warp_dbg(WARP_DBG_ERR, "%s()wo heartbeat: 0x%x!\n", __func__, heart_beat);
    for (i = 0; i < 2; i++)
        warp_wo_pc_lr_cr_dump(warp->idx);
}
```

### 分析

- `woif_init()` → `mcu/warp_woif.c` 中的 WO 接口初始化
- 即使失败，**仅打日志，不终止 probe**
- `warp_fwdl_get_wo_heartbeat()` → `warp_mt7988.c:306` 读取 WOCPU 心跳寄存器
- `warp_wo_pc_lr_cr_dump()` → `warp_mt7988.c:61` → **空函数** (直接 return)

### 异常路径（静默消耗）

- `woif_init < 0` → 打印 "WO FM DL failed" → dump 心跳 → dump PC LR（空函数）→ 继续 probe
- 错误被完全静默消耗

---

## 调用链编号-014: wifi->ops->set_attach

**入口**: `warp_main.c:479-480`

```c
if (wifi->ops->set_attach)
    wifi->ops->set_attach(wifi->hw.priv, true);
```

### 分析

- **函数指针调用**，通过 `wifi->ops` 结构体
- `set_attach` 在 `warp_register_client()` 时由外部 WiFi 驱动注册
- 行 479 判空后调用，无异常路径
- 参数 `true` 表示"附加到 WARP"

---

## 符号边界记录

| 符号名 | 文件:行号 | 说明 |
|--------|---------|------|
| `wed_init` | wed.c:1240 | 非 static，在 warp_main.c 中直接调用 |
| `wed_exit` | wed.c:1297 | 非 static |
| `wdma_init` | wdma.c:416 | 非 static |
| `wed_entry_proc_init` | warp_proc.c:1580 | **EXPORT 声明**（warp_main.c:42 extern） |
| `wdma_entry_proc_init` | warp_proc.c:1546 | **EXPORT 声明**（warp_main.c:44 extern） |
| `rxbm_proc_init` | warp_proc.c:1508 | extern 声明于 warp_main.c:49 |
| `woif_init` | mcu/warp_woif.c | **未展开分析** |
| `wifi->ops->*` | - | 函数指针，由外部 WiFi 驱动通过 `warp_register_client()` 注入 |

---

## 返回值未检查的位置

| 文件:行号 | 函数调用 | 返回值 |
|----------|---------|--------|
| warp_main.c:439 | `wed_entry_proc_init()` | **未检查**，proc 创建失败不阻塞 probe |
| warp_main.c:448 | `wdma_entry_proc_init()` | **未检查** |
| warp_main.c:449-464 | WED_INTER_AGENT 块内所有调用 | **未检查** |
| warp_main.c:477 | `woif_init` 失败 | 打日志但继续 probe |
| wed.c:1086 | `wed_ring_init()` 的 `wed_tx_ring_init()` | 内部失败返回 -1 但 `wed_ring_init` 不传递 |

---

## 第一轮总结

已追溯 `warp_probe` 的主要调用链到第一层/第二层。涉及文件：
- `warp_main.c` (全局控制、DMA mask、entry 管理)
- `wed.c` (WED 引擎初始化)
- `wdma.c` (WDMA 引擎初始化)
- `warp_proc.c` (proc 文件系统接口)
- `regs/reg_v3/warp_hw.c` (硬件寄存器操作层)
- `regs/reg_v3/warp_mt7988.c` (MT7988 平台层)

**未在本仓库内实现的函数**（外部模块边界）:
- `wifi->ops->*` 系列操作: 由外部 WiFi 驱动 `mt_wifi.ko` / `mtk_hwifi.ko` 注册
- `platform_get_resource`, `platform_get_irq` 等: Linux 内核 API
- `wed_ser_init()`: 声明为 extern，定义在 `warp_ser.c`
- `woif_init()`: 在 `mcu/warp_woif.c` 中

---

> 已读行数累计: ~800+ 行 (含所有跨越文件)。下一轮继续深入: `warp_wifi.c` 函数实现、`woif_init` 追踪、条件编译宏的 `.config` 确认、`wifi_chip_probe` 的函数指针注册点。
