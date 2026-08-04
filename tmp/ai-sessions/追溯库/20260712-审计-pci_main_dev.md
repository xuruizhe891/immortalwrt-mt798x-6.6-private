# pci_main_dev.c 全函数风险审计报告

**审计日期**：2026-07-11  
**目标文件**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/pci_main_dev.c`  
> 注：任务指定路径为 `.../mt_wifi/hif/pci_main_dev.c`，实际文件位于 `.../mt_wifi/os/linux/pci_main_dev.c`。按实际路径审计。

**文件总行数**：689  
**编译条件宏**：`HWIFI_SUPPORT`、`MULTI_INF_SUPPORT`、`CONFIG_PM`、`CONFIG_WIFI_MSI_SUPPORT`、`INTERFACE_SPEED_DETECT`、`WIFI_MD_COEX_SUPPORT`、`WF_RESET_SUPPORT`、`WIFI_DIAG`、`PRE_ASSIGN_MAC_ADDR`

---

## 非 static 函数清单

| # | 函数名 | 行号 | 返回类型 | 定义条件 |
|---|--------|------|----------|----------|
| 1 | `pci_iface_spd_detect` | 313 | `UINT` | `#ifdef INTERFACE_SPEED_DETECT` |
| 2 | `mt_get_active_pci_num` | 345 | `UCHAR` | `#ifdef WIFI_MD_COEX_SUPPORT` |
| 3 | `rt_pci_init_module` | 638 | `int` | 无条件 |
| 4 | `rt_pci_cleanup_module` | 665 | `void` | 无条件 |

---

## 逐函数审计

### 1. `pci_iface_spd_detect`（第 313–336 行）

```c
UINT pci_iface_spd_detect(struct pci_dev *pdev)
{
    UINT i = 0, ret = 0;
    UINT speed = 0, pci_width = 0, pci_linkspd = 0;
    UINT16 linksta = 0;

    ret = pcie_capability_read_word(pdev, PCI_EXP_LNKSTA, &linksta);
    if (ret != 0)
        return 0;

    pci_linkspd = linksta & PCI_EXP_LNKSTA_CLS;
    pci_width = (linksta & PCI_EXP_LNKSTA_NLW) >> PCI_EXP_LNKSTA_NLW_SHIFT;

    for (i = 0; i < PCI_BASE_SPEED_NUM; i++) {
        if ((pci_linkspd & (1 << i)) != 0) {
            speed = pci_width * pci_base_speed[i];
            break;
        }
    }
    MTWF_DBG(...);
    return speed;
}
```

**风险项评估：**

| 风险类别 | 风险等级 | 说明 |
|----------|----------|------|
| 固定返回值 | **低** | `pcie_capability_read_word` 失败时返回 0，这是一个有意义的回退值（表示未知速度），不是虚假的成功返回值。 |
| 函数指针 NULL | **无** | 函数体内未调用任何函数指针。 |
| 空函数体 | **无** | 函数体完整。 |

**其他发现**：
- `pci_base_speed[]` 数组使用 `static const` 存储于文件作用域（第 310 行），查找逻辑正确。
- 循环遍历所有 PCIe 速率代，找到匹配后即 `break`，行为合理。
- 无条件调用 `MTWF_DBG` 引用 `pdev`——但 `pdev` 已经在入口处通过参数传入，此处非空由内核保证，无风险。

**结论**：**低风险**。逻辑完整，无显著缺陷。

---

### 2. `mt_get_active_pci_num`（第 345–348 行）

```c
UCHAR mt_get_active_pci_num(void)
{
    return active_pci_num;
}
```

**风险项评估：**

| 风险类别 | 风险等级 | 说明 |
|----------|----------|------|
| 固定返回值 | **低** | 返回文件级静态变量 `active_pci_num`（第 344 行），该变量在 `rt_pci_probe`（第 390 行 `active_pci_num++`）和 `rt_pci_remove`（第 497 行 `active_pci_num--`）中更新。本质上是一个原子性无保证的计数器，但返回值是动态的，不属于"固定返回值"。 |
| 函数指针 NULL | **无** | 无函数指针调用。 |
| 空函数体 | **无** | 4 行完整函数体。 |

**其他发现**：
- 函数体极简，仅是一个访问器（getter）。
- `active_pci_num` 的增减在 probe/remove 中没有使用任何锁保护。但是 `probe` 和 `remove` 本身由 PCI 核心串行化，在单 PCI 总线场景下是安全的。

**结论**：**低风险**。getter 语义明确，非空，无间接调用。

---

### 3. `rt_pci_init_module`（第 638–663 行）

```c
int __init rt_pci_init_module(void)
{
    int ret = 0;

    MTWF_DBG(NULL, DBG_CAT_HIF, CATHIF_PCI, DBG_LVL_INFO, "register %s\n", RTMP_DRV_NAME);

#ifndef MULTI_INF_SUPPORT
    os_module_init();
#endif

#ifndef HWIFI_SUPPORT
#if (KERNEL_VERSION(2, 5, 0) <= LINUX_VERSION_CODE)
    ret = pci_register_driver(&mt_pci_slave_driver);
    return pci_register_driver(&rt_pci_driver);
#else
    ret = pci_module_init(&mt_pci_slave_driver);
    return pci_module_init(&rt_pci_driver);
#endif
#else /* HWIFI_SUPPORT defined */
    return ret;   /* ret = 0, 固定返回成功 */
#endif
}
```

**风险项评估：**

| 风险类别 | 风险等级 | 说明 |
|----------|----------|------|
| 固定返回值 | **中** [警告] | 当 `HWIFI_SUPPORT` 被定义时，函数直接返回 `ret`（初始值 0），**模块加载总是返回成功**，即使没有注册任何 PCI 驱动、没有初始化任何硬件。模块处于"空载"状态，`lsmod` 显示已加载，但对系统无实际贡献。这是 `HWIFI_SUPPORT` 编译路径下的设计问题。 |
| 函数指针 NULL | **无** | 调用的是内核符号 `pci_register_driver` / `pci_module_init`，不是 NULL 函数指针。 |
| 空函数体 | **无** | 函数体完整。 |

**其他发现**：

1. **`os_module_init()` 返回值未检查**（第 649 行）：  
   `os_module_init()` 的返回值被完全忽略。如果 `os_module_init()` 失败，函数仍继续执行并注册 PCI 驱动，可能产生不一致状态。风险等级：**低**（取决于 `os_module_init` 的实现）。

2. **第一个 `pci_register_driver` 的返回值被丢弃**（第 654 行）：  
   ```c
   ret = pci_register_driver(&mt_pci_slave_driver);  // ret 被赋值但不检查
   return pci_register_driver(&rt_pci_driver);        // 直接返回第二个注册结果
   ```
   如果 slave driver 注册失败（`ret` 非零），主 driver 仍继续注册。如果主 driver 注册成功，模块加载成功，但 slave driver 未注册。后续 `rt_pci_cleanup_module` 无条件调用 `pci_unregister_driver(&mt_pci_slave_driver)` 时，可能注销一个未注册的驱动，导致内核警告。风险等级：**中**。

3. **`ret` 变量冗余**（第 640 行）：  
   `ret = 0` 的初始值仅在 `#else /* HWIFI_SUPPORT */` 分支中使用；在主分支（`#ifndef HWIFI_SUPPORT`）中 `ret` 被赋值但不使用其最终值。可以视为代码整洁性问题。

**结论**：**中风险**。主要问题是 `HWIFI_SUPPORT` 路径下固定返回 0，以及 slave driver 注册失败时的不对称清理。

---

### 4. `rt_pci_cleanup_module`（第 665–674 行）

```c
void __exit rt_pci_cleanup_module(void)
{
#ifndef HWIFI_SUPPORT
    pci_unregister_driver(&mt_pci_slave_driver);
    pci_unregister_driver(&rt_pci_driver);
#endif /* !HWIFI_SUPPORT */
#ifndef MULTI_INF_SUPPORT
    os_module_exit();
#endif
}
```

**风险项评估：**

| 风险类别 | 风险等级 | 说明 |
|----------|----------|------|
| 固定返回值 | **无** | 返回 `void`，不适用。 |
| 函数指针 NULL | **无** | 调用的是内核符号 `pci_unregister_driver` / `os_module_exit`，不是 NULL 函数指针。 |
| 空函数体 | **中** [警告] | 当 `HWIFI_SUPPORT` **和** `MULTI_INF_SUPPORT` **同时定义**时，函数体完全为空（仅剩注释和 `#ifndef`/`#endif` 块，无任何可执行语句）。这意味着模块卸载时不执行任何清理操作。与 `rt_pci_init_module` 在 `HWIFI_SUPPORT` 下固定返回 0 的行为对应——"空加载、空卸载"。 |

**其他发现**：

1. **注销无条件执行**（第 668–669 行）：  
   当 `HWIFI_SUPPORT` 未定义时，两个 `pci_unregister_driver()` 调用是无条件的。如果 `rt_pci_init_module` 中 slave driver 注册失败（`pci_register_driver` 返回非零），`rt_pci_cleanup_module` 仍会尝试注销 slave driver，传入一个从未成功注册的 `pci_driver` 结构到内核 PCI 层。内核的 `pci_unregister_driver` 在 driver 未注册时的行为是未定义的（可能触发 WARN_ON 或 Oops）。  
   这与 `rt_pci_init_module` 的第 2 个发现形成连锁风险。

**结论**：**中风险**。条件编译下的空函数体属于设计层面的空操作，PCI 注销不对称是连锁缺陷。

---

## 综合风险总结

| 风险类别 | 涉及函数 | 风险等级 | 描述 |
|----------|----------|----------|------|
| **固定返回值** | `rt_pci_init_module` | 中 | `HWIFI_SUPPORT` 路径下始终返回 0，模块空载加载成功 |
| **空函数体** | `rt_pci_cleanup_module` | 中 | `HWIFI_SUPPORT` + `MULTI_INF_SUPPORT` 双宏定义下函数体为空 |
| **返回值未检查** | `rt_pci_init_module` | 低 | `os_module_init()` 返回值被忽略 |
| **slave 注册失败不对称** | `rt_pci_init_module` / `rt_pci_cleanup_module` | 中 | slave `pci_register_driver` 失败后仍继续注册主 driver；卸载时无条件注销 slave |
| **无锁计数器** | `mt_get_active_pci_num` | 低 | `active_pci_num` 无原子操作或锁保护，但 probe/remove 由 PCI 核心串行化 |

### 风险分布

```
高风险  ：0 个
中风险  ：3 个（集中在 init/cleanup 模块）
低风险  ：3 个
无风险  ：0 个
```

### 关键发现优先级

1. **`rt_pci_init_module` 固定返回 0（`HWIFI_SUPPORT` 路径）**——可导致模块空加载，用户无感知
2. **`rt_pci_init_module` 忽略 slave driver 注册失败 + `rt_pci_cleanup_module` 无条件注销**——配对缺陷，可能触发内核警告
3. **`rt_pci_cleanup_module` 条件空函数体**——模块卸载时无任何清理，与第 1 点对应

---

## 审计说明

- **审计范围**：仅包含非 `static` 函数（共 4 个），符合任务要求。
- **审计焦点**：固定返回值、函数指针 NULL 解引用、空函数体。
- **未审计**：静态函数（`rt_pci_probe`、`rt_pci_remove`、`rt_pci_slave_probe`、`mt_pci_slave_remove`、`mt_pci_dev_set`、`mt_pci_dev_free`、`rt_pci_suspend`、`rt_pci_resume`）不在本次范围内。
- **未分析**：函数内部调用的宏展开（如 `RTMP_DRIVER_PCI_SUSPEND`、`RTMPAllocAdapterBlock` 等）未展开分析，其内部风险不在本报告覆盖范围内。
- **未做修改**：只读审计。
