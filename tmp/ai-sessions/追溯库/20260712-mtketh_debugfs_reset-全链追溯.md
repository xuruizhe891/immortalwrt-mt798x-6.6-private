# mtketh_debugfs_reset 全链追溯

> 生成日期：2026-07-12
> 追溯起点：`target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_eth_dbg.c:776`
> 函数：`mtketh_debugfs_reset` — debugfs "reset" 文件的写处理函数

---

## 调用链编号-001

### 入口

`mtk_eth_dbg.c:776` → `mtk_eth_dbg.c:776`

### 函数签名

```c
static ssize_t mtketh_debugfs_reset(struct file *file, const char __user *ptr,
                                    size_t len, loff_t *off)
{
    struct mtk_eth *eth = file->private_data;
    unsigned long dbg_level = 0;
    char buf[8] = "";
    int count = len;

    len = min((size_t)count, sizeof(buf) - 1);
    if (copy_from_user(buf, ptr, len))
        return -EFAULT;

    buf[len] = '\0';
    if (kstrtoul(buf, 0, &dbg_level))
        return -EINVAL;

    switch (dbg_level) {
    case 0:
        atomic_set(&eth->reset.force, 0);
        break;
    case 1:
        if (atomic_read(&eth->reset.force) && !test_bit(MTK_RESETTING, &eth->state))
            schedule_work(&eth->pending_work);
        else
            pr_info(" stat:disable\n");
        break;
    case 2:
        atomic_set(&eth->reset.force, 1);
        break;
    default:
        pr_info("Usage: echo [level] > /sys/kernel/debug/mtketh/reset\n");
        pr_info("Commands:   [level]\n");
        pr_info("        0    disable FE force reset\n");
        pr_info("        1    trigger FE and WDMA force reset\n");
        pr_info("        2    enable FE force reset\n");
        break;
    }

    return count;
}
```

### 调用者代码摘要

通过 `fops_eth_reset`（`mtk_eth_dbg.c:840-845`）注册为 debugfs 文件 `reset`（路径 `/sys/kernel/debug/mtketh/reset`）的写处理函数。

```c
static const struct file_operations fops_eth_reset = {
    .owner = THIS_MODULE,
    .open = simple_open,
    .write = mtketh_debugfs_reset,
    .llseek = noop_llseek,
};
```

注册点：`mtketh_debugfs_init()` 第 882 行：
```c
debugfs_create_file("reset", 0444,
                    eth_debug.root, eth, &fops_eth_reset);
```

注意：`0444` 权限位是只读（owner=4, group=4, other=4），但实际却有写处理函数 `fops_eth_reset.write`。这意味着虽然文件权限显示为只读，但通过 `echo` 写入仍然可以触发——因为 debugfs 的 `file_operations.write` 是独立于文件权限检查的，实际由 debugfs 挂载点的权限设置决定。

### 返回值处理

- `copy_from_user` 失败时返回 `-EFAULT`
- `kstrtoul` 失败时返回 `-EINVAL`
- 正常返回 `count`（写入的字节数）

### 异常路径

| 条件 | 返回值 | 说明 |
|------|--------|------|
| `copy_from_user` 失败 | `-EFAULT` | 用户空间缓冲区复制失败 |
| `kstrtoul` 解析失败 | `-EINVAL` | 输入不是有效的数字 |
| level=1 且 `reset.force==0` 或 `MTK_RESETTING` 已置位 | 打印 "stat:disable" 但返回成功 | 不触发 reset，但没告诉用户为什么 |

### 关键变量

- `eth->reset.force`（`atomic_t`）：强制复位开关，由补丁 `999-2706` 添加到 `struct mtk_eth`。定义在 `mtk_eth_soc.h` 中。在 `mtk_probe()` 中初始化为 0。

- `eth->state`（`unsigned long` 位图）：`MTK_RESETTING` 位在此设置，防止重复重置。

- `eth->pending_work`（`struct work_struct`）：工作队列项，处理函数为 `mtk_pending_work`。

---

## 调用链编号-002

### 入口

`mtk_eth_dbg.c:798` → `mtk_eth_soc.c`（上游内核源文件）

### 调用者代码摘要

```c
case 1:
    if (atomic_read(&eth->reset.force) && !test_bit(MTK_RESETTING, &eth->state))
        schedule_work(&eth->pending_work);
```

执行条件（**两者同时满足**）：
1. `atomic_read(&eth->reset.force) != 0` — 即 level=2 已先执行过，或 `reset.force` 已被其他路径置位
2. `!test_bit(MTK_RESETTING, &eth->state)` — 当前没有正在进行的复位操作

### 处理函数 mtk_pending_work

**定义位置**：上游 `mtk_eth_soc.c`（此仓库中仅有补丁修改片段，无完整源文件）

**补丁修改摘要**：

| 补丁 | 修改 |
|------|------|
| 999-2707 | 在函数体开头添加 `mtk_hw_dump_all(eth)` |
| 999-2720 | 删除局部变量 `u32 val` 和 "set FE PPE ports link up" 循环段 |
| 999-2721 | 在 MAC 循环中添加 `mt7988_esw_force_link(eth, true)` |
| 999-2722 | 在 `mtk_prepare_for_reset` 前加 `mtk_save_qdma_cfg`，在 `rtnl_unlock` 前加 `mtk_restore_qdma_cfg` |

**从补丁上下文重建的函数框架**：

```c
static void mtk_pending_work(struct work_struct *work)
{
    struct mtk_eth *eth = container_of(work, struct mtk_eth, pending_work);
    unsigned long restart = 0;
    int i;

    rtnl_lock();
    set_bit(MTK_RESETTING, &eth->state);

    /* 999-2707: 复位前 dump 所有硬件寄存器 */
    mtk_hw_dump_all(eth);

    /* 999-2722: 保存 QDMA 配置 */
    mtk_save_qdma_cfg(eth);

    mtk_prepare_for_reset(eth);
    mtk_wed_fe_reset();

    /* ... 重新应用复位前配置 ... */

    for (i = 0; i < MTK_MAX_DEVS; i++) {
        if (!eth->netdev[i])
            continue;
        /* ... 复位恢复逻辑 ... */
        /* 999-2721: ESW force link for MT7988 */
        if (mtk_is_netsys_v3_or_greater(eth) &&
            mtk_interface_mode_is_xgmii(eth->mac[i]->interface) &&
            eth->mac[i]->id == MTK_GMAC1_ID)
            mt7988_esw_force_link(eth, true);
    }

    clear_bit(MTK_RESETTING, &eth->state);

    mtk_wed_fe_reset_complete();
    mtk_restore_qdma_cfg(eth);  /* 999-2722 */

    rtnl_unlock();
}
```

### 关键子函数说明

| 函数 | 来源 | 说明 |
|------|------|------|
| `mtk_hw_dump_all()` | 补丁 999-2707 | 复位前 dump FE/ADMA/QDMA/WDMA/PPE/GMAC/XGMAC 寄存器 |
| `mtk_save_qdma_cfg()` | 补丁 999-2722 | 保存 QDMA 调度器配置 |
| `mtk_prepare_for_reset()` | 上游内核 | 准备复位：关闭 GDMA、清理 PPE、停用 NAPI、关闭端口等 |
| `mtk_wed_fe_reset()` | WED 驱动（有源码） | 触发 WED/FE 硬件热复位 |
| `mtk_wed_fe_reset_complete()` | WED 驱动（有源码） | WED/FE 复位完成确认 |
| `mtk_restore_qdma_cfg()` | 补丁 999-2722 | 恢复 QDMA 调度器配置 |
| `mt7988_esw_force_link()` | 补丁 999-2721 | MT7988 内置交换机的强制链路恢复 |

### 返回值处理

- `schedule_work` 的返回值（`bool`）在此处被忽略
- `rtnl_lock` 可能睡眠等待，但不会出错返回

### 异常路径

- **`reset.force == 0`**：level=1 写入时打印 "stat:disable"，不触发复位。用户可能误以为复位已执行。
- **`MTK_RESETTING` 已置位**：跳过本次调度，但不通知用户。
- `mtk_pending_work` 内部出错（如 `dev_close` 返回错误）：仅打印错误信息，不中止流程。

### 边界标注

- `mtk_prepare_for_reset()` 函数体在本仓库不可见（上游 `mtk_eth_soc.c`）
- `mtk_wed_fe_reset()` / `mtk_wed_fe_reset_complete()` 在 WED 闭源驱动中
- 硬件寄存器操作（`regmap_update_bits`）是内核框架层

---

## 调用链编号-003

### 入口

`mtk_eth_dbg.c:794/803` → `eth->reset.force` 直接写入

### 代码摘要

```c
case 0:
    atomic_set(&eth->reset.force, 0);
    break;
case 2:
    atomic_set(&eth->reset.force, 1);
    break;
```

### 外部读取路径

`eth->reset.force` 还被以下路径读取：

1. **`mtk_tx_timeout()`**（补丁 999-2706）：
   ```c
   if (atomic_read(&eth->reset.force))
       schedule_work(&eth->pending_work);
   ```

2. **`mtk_hw_reset_monitor_work()`**（补丁 999-2706）：
   ```c
   if (mtk_hw_check_dma_hang(eth) && atomic_read(&eth->reset.force))
       schedule_work(&eth->pending_work);
   ```

即只有当 `reset.force=1` 时，TX 超时和 DMA hang 监控才会自动触发复位。

### 边界标注

- `atomic_set` / `atomic_read`：标准内核原子操作 API，追到此处停止。
- 初始化：`atomic_set(&eth->reset.force, 0)` 在 `mtk_probe()` 中（补丁 999-2706）。

---

## 文件全局结构

### struct mtk_eth 中与 reset 相关的字段

| 字段 | 类型 | 初始化位置 | 用途 |
|------|------|-----------|------|
| `reset.force` | `atomic_t` | `mtk_probe()` 中 `atomic_set(..., 0)` | 强制复位开关 |
| `reset.monitor_work` | `struct delayed_work` | `INIT_DELAYED_WORK(...)` | 周期监控 DMA hang |
| `reset.wdidx` | `u32` | 未显式初始化 | WDMA 写指针记录 |
| `reset.wdma_hang_count` | `u8` | 未显式初始化 | WDMA hang 计数 |
| `reset.qdma_hang_count` | `u8` | 未显式初始化 | QDMA hang 计数 |
| `pending_work` | `struct work_struct` | `INIT_WORK(..., mtk_pending_work)` | 复位工作项 |
| `state` | `unsigned long` | 位图 | `MTK_RESETTING` 位表示复位进行中 |

### debugfs 注册的文件（mtketh 目录下）

| 文件 | 操作 | 处理函数 |
|------|------|---------|
| `phy_regs` | 读 | `mtketh_debug_show` |
| `phy_reg_w` | 写 | `mtketh_debugfs_write` |
| `reset` | 写 | **`mtketh_debugfs_reset`** ← 本追溯起点 |
| `tx_full_cnt` | 读 | `tx_full_cnt_read` |
| `mt7530sw_regs` | 读 | `mtketh_mt7530sw_debug_show` |
| `mt7530sw_reg_w` | 写 | `mtketh_mt7530sw_debugfs_write` |
| `qdma_pppq` | 读写 | `qdma_pppq_show/write` |
| `qdma_sch<N>` | 读写 | `qdma_sched_show/write` |
| `qdma_txq<N>` | 读写 | `qdma_queue_show/write` |

---

## 锁/内存/循环边界记录

| 位置 | 类型 | 行号 | 说明 |
|------|------|------|------|
| `mtketh_debugfs_reset` | 无锁 | 776-815 | 此函数不持有任何锁。`atomic_set/read` 是原子操作，`schedule_work` 提交到工作队列 |

---

## 补丁变更清单

| 补丁文件 | 影响 | 关联行 |
|---------|------|-------|
| `999-2705` | 添加 `mtk_eth_dbg.c`，在 `mtk_probe()` 中调用 `mtketh_debugfs_init()` | 注册 debugfs 文件 |
| `999-2706` | 添加 `reset.force` 字段；`mtk_tx_timeout` / `mtk_hw_reset_monitor_work` 读取它 | 作用条件 |
| `999-2707` | `mtk_hw_dump_all` 在复位前 dump 寄存器 | 调用链-002 子函数 |
| `999-2720` | 删除 "set FE PPE ports link up" 循环 | 调用链-002 重构 |
| `999-2721` | `mt7988_esw_force_link` 交换机链路恢复 | 调用链-002 子函数 |
| `999-2722` | `mtk_save/restore_qdma_cfg` QDMA 配置保存/恢复 | 调用链-002 子函数 |

---

## 总结

`mtketh_debugfs_reset` 是一个简单的 debugfs 写接口，用于控制以太网驱动的强制复位功能。它不直接执行复位操作，而是：

1. **设置 `reset.force` 标志位**（level 0/2）— 控制自动复位是否启用
2. **调度 `pending_work` 工作队列**（level 1，条件满足时）— 触发异步复位流程

level=1 的触发条件有两层防护：
- `reset.force` 必须已为 1（否则不触发）
- `MTK_RESETTING` 位不能已置位（否则不触发）

实际复位操作由 `mtk_pending_work` 异步执行，该函数在上游 `mtk_eth_soc.c` 中，本仓库通过补丁增强。完整复位路径：`mtk_pending_work` → `mtk_hw_dump_all` → `mtk_save_qdma_cfg` → `mtk_prepare_for_reset` → `mtk_wed_fe_reset` → `mtk_wed_fe_reset_complete` → `mtk_restore_qdma_cfg`。

**不在本仓库内的代码**：`mtk_pending_work`、`mtk_prepare_for_reset`、`mtk_hw_reset` / `mtk_hw_warm_reset` 等函数体在上游 `mtk_eth_soc.c` 中，本仓库仅包含补丁修改片段。WED 相关函数（`mtk_wed_fe_reset` 等）在闭源驱动中。
