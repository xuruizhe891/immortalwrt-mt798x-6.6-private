# mtk_ppe_dev_register_hook 全链追溯报告

---

## 前置声明

我已完整阅读以下规则文件：
- `.kimi-code/skills/` 下的所有 skill 文件（目录不存在，无匹配结果）
- `docs/01-rules.md`（AI 工作规则）
- `docs/02-engineering.md`（工程工作流）
- `docs/03-知识文档使用指南.md`（知识文档查阅路径）

---

## 入口函数：`mtk_ppe_dev_register_hook`

**文件**：`target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_nf_hook.c:2596-2645`

```c
void mtk_ppe_dev_register_hook(struct net_device *dev)
{
    int i, number = 0;
    struct extdev_entry *ext_entry;

    if (!hnat_priv->guest_en) {
        if (!strcmp(dev->name, "ra1") || !strcmp(dev->name, "rax1"))
            return;
    }
    for (i = 1; i < MAX_IF_NUM; i++) {
        if (hnat_priv->wifi_hook_if[i] == dev) {
            pr_info("%s : %s has been registered in wifi_hook_if table[%d]\n",
                __func__, dev->name, i);
            return;
        }
    }

    for (i = 1; i < MAX_IF_NUM; i++) {
        if (!hnat_priv->wifi_hook_if[i]) {
            if (find_extif_from_devname(dev->name)) {
                extif_set_dev(dev, 0);
                goto add_wifi_hook_if;
            }

            number = get_ext_device_number();
            if (number >= MAX_EXT_DEVS) {
                pr_info("%s : extdev array is full. %s is not registered\n",
                    __func__, dev->name);
                return;
            }

            ext_entry = kzalloc(sizeof(*ext_entry), GFP_KERNEL);
            if (!ext_entry)
                return;

            strncpy(ext_entry->name, dev->name, IFNAMSIZ - 1);
            dev_hold(dev);
            ext_entry->dev = dev;
            ext_if_add(ext_entry);

    add_wifi_hook_if:
            dev_hold(dev);
            hnat_priv->wifi_hook_if[i] = dev;

            break;
        }
    }
    pr_info("%s : ineterface %s register (%d)\n", __func__, dev->name, i);
}
```

---

## 调用链编号-1：入口 → 顶层调用者

### 调用者1：`hnat_enable_hook()`（初始化路径）

**文件**：`hnat.c:651-674`

```c
int hnat_enable_hook(void)
{
    if (hnat_priv->data->whnat) {
        ra_sw_nat_hook_rx = (hnat_priv->data->version == MTK_HNAT_V2 ||
                             hnat_priv->data->version == MTK_HNAT_V3) ?
                            mtk_sw_nat_hook_rx : NULL;
        ra_sw_nat_hook_tx = mtk_sw_nat_hook_tx;
        ppe_dev_register_hook = mtk_ppe_dev_register_hook;  // ← 赋值函数指针
        ppe_dev_unregister_hook = mtk_ppe_dev_unregister_hook;
        ra_sw_nat_clear_bind_entries = foe_clear_all_bind_entries;
        hnat_get_wdma_tx_port = mtk_get_wdma_tx_port;
        hnat_get_wdma_rx_port = mtk_get_wdma_rx_port;
        hnat_set_wdma_pse_port_state = mtk_set_wdma_pse_port_state;
    }
    if (hnat_register_nf_hooks())
        return -1;
    ppe_del_entry_by_mac = entry_delete_by_mac;
    hook_toggle = 1;
    ...
}
```

**触发条件**：`hnat_priv->data->whnat` 为真时执行赋值。

**`hnat_enable_hook` 的上一级调用者**：
- `hnat.c:914`：在 `hnat_probe()` 中，初始化 PPE、注册 netdev notifier 之前调用
- `hnat_debugfs.c:2275`：debugfs 节点 `hnat_hook_toggle` 写入 `"1"` 时手动重新启用

**函数指针 `ppe_dev_register_hook`**：
- 声明：`hnat.c:48` → `void (*ppe_dev_register_hook)(struct net_device *dev) = NULL;`
- `EXPORT_SYMBOL`：`hnat.c:49` → **符号边界**——外部模块（WiFi 驱动）通过此符号调用
- 外部声明：`rt_linux.h:1055` → `extern void (*ppe_dev_register_hook)(VOID *dev);`

### 调用者2：`mtk_ppe_dev_hook()`（guest_en 切换路径）

**文件**：`hnat_debugfs.c:905-917`

```c
void mtk_ppe_dev_hook(const char *name, int toggle)
{
    struct net_device *dev;
    dev = dev_get_by_name(&init_net, name);
    if (dev) {
        if (toggle) {
            mtk_ppe_dev_register_hook(dev);
        } else {
            mtk_ppe_dev_unregister_hook(dev);
        }
    }
    return;
}
```

**调用者**：`set_guest_toggle()` — `hnat_debugfs.c:919-935`
- 写入 `ra1` 和 `rax1` 两个名称固定的接口
- 触发条件：`hnat_priv->guest_en` 开关切换时
- `guest_en` 默认值：`devm_kzalloc` 分配 → 0（false）
- 仅在用户通过 debugfs 文件手动修改 `guest_en` 时触发

### 调用者3：`hnat_whnat_write()`（debugfs 手动注册）

**文件**：`hnat_debugfs.c:1439-1477`

```c
static ssize_t hnat_whnat_write(struct file *file, const char __user *buf,
                                size_t length, loff_t *offset)
{
    ...
    if (sscanf(line, "%15s %1d", name, &enable) != 2)
        return -EFAULT;
    dev = dev_get_by_name(&init_net, name);
    if (dev) {
        if (enable) {
            mtk_ppe_dev_register_hook(dev);   // ← 直接调用
            ...
```

**调用路径**：用户态写入 debugfs 文件 → 内核解析设备名和开关 → 直接调用本函数
**特征**：不经过函数指针，直接调用 `mtk_ppe_dev_register_hook`

### 调用者4～9：WiFi 驱动侧宏 `RT_MOD_HNAT_REG`

**符号边界**——通过 `EXPORT_SYMBOL(ppe_dev_register_hook)` 导出函数指针。

**宏定义**（`rt_linux.h:249-253`）：
```c
#define RT_MOD_HNAT_REG(_net_dev) \
    do {\
        if (ppe_dev_register_hook != NULL) \
            ppe_dev_register_hook(_net_dev); \
    } while (0)
```

**调用位置** | **文件** | **行号** | **场景**
---|---|---|---
`pci_main_dev.c:202` | `os/linux/pci_main_dev.c` | 202 | PCI probe 恢复后注册主 net_dev
`rt_main_dev.c:185` | `os/linux/rt_main_dev.c` | 185 | 主虚拟接口初始化完成
`ap_mbss_inf.c:147` | `ap/ap_mbss_inf.c` | 147 | 多 BSS（Multi-BSS）虚拟接口创建
`ap_wds_inf.c:79` | `ap/ap_wds_inf.c` | 79 | WDS 扩展接口创建
`mt_data.c:551` | `os/linux/mt_data.c` | 551 | Monitor 虚拟接口创建
`sta.c:141` | `sta/sta.c` | 141 | STA 模式接口创建

**调用者5（直接函数指针调用）**：`set_hnat_register()` — `cmm_cfg.c:10311-10346`
- 这是一个可被 `iwpriv` 调用的命令处理函数
- 遍历所有 `wdev_list`，对每个 `if_up_down_state` 为真的 wdev 调用 `ppe_dev_register_hook(wdev->if_dev)`
- `reg_en` 参数决定注册（1）还是注销（0）

---

## 调用链编号-2：函数内部逐行分析

### 第2598行：局部变量声明
```c
int i, number = 0;
struct extdev_entry *ext_entry;
```

### 第2602-2605行：Guest 接口跳过
```c
if (!hnat_priv->guest_en) {
    if (!strcmp(dev->name, "ra1") || !strcmp(dev->name, "rax1"))
        return;
}
```
- **条件**：`hnat_priv->guest_en == 0`（默认值）
- **触发**：如果设备名为 `"ra1"` 或 `"rax1"`，函数直接返回
- **返回值**：void，不产生任何日志
- **备注**：`ra1`/`rax1` 是 MTK WiFi 的默认主接口名。此处的意图是：在 guest 功能未启用时，不将主 WiFi 接口注册到 PPE 的 ext_if 表中
- **当前状态**：默认不注册 `ra1`/`rax1`。如需注册，需用户先通过 debugfs 设置 `guest_en = 1`

### 第2606-2612行：重复注册检查
```c
for (i = 1; i < MAX_IF_NUM; i++) {
    if (hnat_priv->wifi_hook_if[i] == dev) {
        pr_info(...);
        return;
    }
}
```
- **`MAX_IF_NUM`** = 64（`hnat.h:873`）
- **遍历范围**：索引 1～63（跳过索引 0）
- **匹配方式**：比较 `struct net_device *` 指针，非设备名
- **返回值**：如果已注册，打印日志并 return
- **未检查的情况**：不检查 device 是否在其他路径已存在，只查 `wifi_hook_if` 表

### 第2614-2643行：主注册逻辑

#### 外层循环
```c
for (i = 1; i < MAX_IF_NUM; i++) {
    if (!hnat_priv->wifi_hook_if[i]) {
```

#### 分支A：`find_extif_from_devname(dev->name)` 返回真（第2616-2618行）
```c
if (find_extif_from_devname(dev->name)) {
    extif_set_dev(dev, 0);
    goto add_wifi_hook_if;
}
```
- **含义**：设备名已存在于 ext_if 表（前缀匹配入口之前注册过）
- **行为**：调用 `extif_set_dev(dev, 0)` 更新 ext_entry 的 `dev` 指针，然后跳转到 `add_wifi_hook_if` 将 dev 加入 `wifi_hook_if` 表
- **`extif_set_dev(dev, 0)` 详解**（见下方调用链编号-3）

#### 分支B：ext_if 表未满（第2621-2635行）
```c
number = get_ext_device_number();
if (number >= MAX_EXT_DEVS) {
    pr_info("...");
    return;
}

ext_entry = kzalloc(sizeof(*ext_entry), GFP_KERNEL);
if (!ext_entry)
    return;

strncpy(ext_entry->name, dev->name, IFNAMSIZ - 1);
dev_hold(dev);
ext_entry->dev = dev;
ext_if_add(ext_entry);
```
- **`MAX_EXT_DEVS`** = 0x3f（63，`hnat.h:872`）
- **`get_ext_device_number()`**：遍历 `hnat_priv->ext_if[0..MAX_EXT_DEVS)` 计数非空指针
- **内存分配失败**：`kzalloc` 返回 NULL → 静默 return，不打印日志
- **设备名复制**：`strncpy` → `IFNAMSIZ - 1`，不含空终止符检查（标准 strncpy 行为）
- **`dev_hold`**：增加设备引用计数，防止设备在注册期间被注销
- **`ext_if_add`**：将 ext_entry 添加到 ext_if 表的下一个空位

#### add_wifi_hook_if 标签（第2637-2641行）
```c
dev_hold(dev);
hnat_priv->wifi_hook_if[i] = dev;
break;
```
- 不论分支 A 还是 B，最终都执行此段
- 再次调用 `dev_hold` — **引用计数 +2**（一次在 ext_entry->dev，一次在 wifi_hook_if[i]）
- `break` 退出外层循环

#### 注册完成日志（第2644行）
```c
pr_info("%s : ineterface %s register (%d)\n", __func__, dev->name, i);
```
- 打印注册完成信息，`i` 是 wifi_hook_if 表中的索引
- 注意：代码中 `ineterface` 为拼写错误（应为 `interface`）

### 异常路径汇总

| 行号 | 条件 | 行为 | 是否记录日志 |
|------|------|------|------------|
| 2603 | guest_en=0 且 dev名称为 ra1/rax1 | 直接return | [错误] |
| 2608 | wifi_hook_if 已存在 | 打印并return | [正确] |
| 2616 | dev名已在ext_if表中 | extif_set_dev + goto wifi_hook | [正确] (在extif_set_dev内) |
| 2623 | ext_if 表满 | 打印并return | [正确] |
| 2629 | kzalloc 失败 | 静默return | [错误] |
| 2644 | 成功 | 打印注册位置 | [正确] |

---

## 调用链编号-3：`find_extif_from_devname`

**文件**：`hnat_nf_hook.c:85-96`

```c
static inline int find_extif_from_devname(const char *name)
{
    int i;
    struct extdev_entry *ext_entry;

    for (i = 0; i < MAX_EXT_DEVS && hnat_priv->ext_if[i]; i++) {
        ext_entry = hnat_priv->ext_if[i];
        if (!strcmp(name, ext_entry->name))
            return 1;
    }
    return 0;
}
```

**调用者**：`mtk_ppe_dev_register_hook:2616`

**行为**：
- 遍历 `hnat_priv->ext_if[0..MAX_EXT_DEVS)`，遇到空指针停止
- 逐一比较设备名（`strcmp`）
- 返回 1（找到）或 0（未找到）

**返回值处理**：
- 在 `mtk_ppe_dev_register_hook` 中：返回 1 → 走分支 A（`extif_set_dev`），返回 0 → 走分支 B（注册新 ext_entry）

---

## 调用链编号-4：`extif_set_dev`

**文件**：`hnat_nf_hook.c:168-206`

```c
static inline int extif_set_dev(struct net_device *dev, int try_prefix)
{
    struct extdev_entry *ext_entry;
    int extif_index, number;

    extif_index = extif_match(dev->name);

    if (extif_index < 0) {
        if (try_prefix && extif_prefix_match(dev->name)) {
            number = get_ext_device_number();
            if (number >= MAX_EXT_DEVS) {
                pr_info("...");
                return -1;
            }
            ext_entry = kzalloc(sizeof(*ext_entry), GFP_KERNEL);
            if (!ext_entry)
                return -1;
            strncpy(ext_entry->name, dev->name, IFNAMSIZ - 1);
            dev_hold(dev);
            ext_entry->dev = dev;
            ext_vlan = 0;
            ext_if_add(ext_entry);
            pr_info("...");
            return dev->ifindex;
        }
    } else {
        dev_hold(dev);
        hnat_priv->ext_if[extif_index]->dev = dev;
        pr_info("...");
        return dev->ifindex;
    }
    return -1;
}
```

**调用者**：`mtk_ppe_dev_register_hook:2617` → 参数 `try_prefix=0`

**由于 `try_prefix=0`**，当 `extif_index < 0` 时，`try_prefix && extif_prefix_match` 为 false，直接返回 -1。

**真正执行的分支**：`extif_index >= 0` 时（即设备名已在 ext_if 表中通过名称匹配找到）

- `extif_match` → 遍历 `hnat_priv->ext_if[i]`，查找 `!strcmp(name, ext_entry->name) && !ext_entry->dev`
  - 注意：`extif_match` 查找的是**有名无设备**的条目（`ext_entry->dev == NULL`）
  - 返回匹配的索引 i，或 -1（未找到）
- 找到后：`dev_hold(dev)` → `hnat_priv->ext_if[extif_index]->dev = dev`（挂接设备指针）

**`extif_set_dev` 的`try_prefix=0`路径在实际调用中只执行`else`分支**（因为只有 `find_extif_from_devname` 先返回真才会进入此函数，而该函数找到的是 `ext_entry->dev != NULL` 的条目；但 `extif_match` 找的是 `ext_entry->dev == NULL` 的条目——两者不完全重叠）。

**注意**：`extif_set_dev(dev, 0)` 被调用时，`find_extif_from_devname` 刚刚确认设备名已存在于 ext_if 表。但 `extif_match` 找的是 `dev==NULL` 的条目。如果条目已有关联 `dev` 指针，`extif_match` 返回 -1，由于 `try_prefix=0`，函数直接返回 -1。**这意味着 `extif_set_dev(dev, 0)` 实际上可能是一个空操作（no-op）**，后续代码仍会执行 `add_wifi_hook_if` 将设备加入 `wifi_hook_if` 表。

### `extif_match` 详解

**文件**：`hnat_nf_hook.c:138-151`

```c
static inline int extif_match(const char *name)
{
    int i;
    struct extdev_entry *ext_entry;

    for (i = 0; i < MAX_EXT_DEVS && hnat_priv->ext_if[i]; i++) {
        ext_entry = hnat_priv->ext_if[i];
        if (!strcmp(name, ext_entry->name) && !ext_entry->dev) {
            return i;
        }
    }
    return -1;
}
```

**查找条件**：名称匹配 **且** `dev == NULL`（条目被预留但尚未关联设备）

### `extif_prefix_match` 详解

**文件**：`hnat_nf_hook.c:153-166`

```c
static inline bool extif_prefix_match(const char *name)
{
    int i;

    for (i = 0; i < MAX_EXT_PREFIX_NUM && hnat_priv->ext_if_prefix[i]; i++)
    {
        if (strlen(hnat_priv->ext_if_prefix[i]) &&
            !strncmp(name, hnat_priv->ext_if_prefix[i],
                strlen(hnat_priv->ext_if_prefix[i])))
            return true;
    }
    return false;
}
```

- `MAX_EXT_PREFIX_NUM` = 8
- 前缀表由 `hnat_priv->ext_if_prefix[]` 提供，初始化值未在当前代码中追踪到赋值点

---

## 调用链编号-5：`get_ext_device_number`

**文件**：`hnat_nf_hook.c:76-83`

```c
static inline int get_ext_device_number(void)
{
    int i, number = 0;

    for (i = 0; i < MAX_EXT_DEVS && hnat_priv->ext_if[i]; i++)
        number += 1;
    return number;
}
```

**返回值处理**：
- 在 `mtk_ppe_dev_register_hook:2621-2625`：如果 >= `MAX_EXT_DEVS`（63），打印错误并 return
- 在 `extif_set_dev:178-183`：同上
- 在 `ext_if_add:229`：用作 ext_if 表的新条目索引

---

## 调用链编号-6：`ext_if_add`

**文件**：`hnat_nf_hook.c:227-235`

```c
int ext_if_add(struct extdev_entry *ext_entry)
{
    int len = get_ext_device_number();

    if (len < MAX_EXT_DEVS)
        hnat_priv->ext_if[len++] = ext_entry;

    return len;
}
```

**数据结构**：`hnat_priv->ext_if[MAX_EXT_DEVS]` — `struct extdev_entry *` 指针数组
- 类型定义：`hnat.h:966`
- `ext_if` 使用**顺序数组**存储，无哈希/散列

---

## 调用链编号-7：`mtk_ppe_dev_unregister_hook`（反向操作）

**文件**：`hnat_nf_hook.c:2647-2662`

```c
void mtk_ppe_dev_unregister_hook(struct net_device *dev)
{
    int i;

    for (i = 1; i < MAX_IF_NUM; i++) {
        if (hnat_priv->wifi_hook_if[i] == dev) {
            hnat_priv->wifi_hook_if[i] = NULL;
            dev_put(dev);
            break;
        }
    }

    extif_put_dev(dev);
    pr_info("%s : ineterface %s set null (%d)\n", __func__, dev->name, i);
}
```

**对称性检查**：
- 注册时 `dev_hold` 两次（一次 ext_entry、一次 wifi_hook_if），注销时 `dev_put` 一次（wifi_hook_if）+ `extif_put_dev` 一次（ext_entry）→ 对称
- `extif_put_dev`（`hnat_nf_hook.c:208-225`）：遍历 `ext_if` 表，找到匹配设备后 `dev_put` 并置 `dev = NULL`

---

## 数据结构总览

### `struct mtk_hnat`（hnat_priv 的类型）

**文件**：`hnat.h:930-979`

关键成员：
| 成员 | 类型 | 用途 |
|------|------|------|
| `wifi_hook_if[MAX_IF_NUM]` | `struct net_device *[64]` | WiFi 接口的 PPE hook 表 |
| `ext_if[MAX_EXT_DEVS]` | `struct extdev_entry *[63]` | 外部设备扩展表 |
| `ext_if_prefix[MAX_EXT_PREFIX_NUM]` | `const char *[8]` | 扩展设备名前缀表 |
| `guest_en` | `bool` | Guest 接口开关，默认关闭 |
| `whnat` | `bool`（通过 `data->whnat`） | WHNAT 功能启用标志 |
| `wan` | `char[IFNAMSIZ]` | WAN 口设备名 |
| `lan` / `lan2` | `char[IFNAMSIZ]` | LAN 口设备名 |

### `struct extdev_entry`（hnat.h:981-985）

```c
struct extdev_entry {
    char name[IFNAMSIZ];
    struct net_device *dev;
    u16 vlan_id;
};
```

### `hnat_priv` 作用域

- 声明：`hnat.h:1270` → `extern struct mtk_hnat *hnat_priv;`
- 分配：`hnat.c:769` → `hnat_priv = devm_kzalloc(&pdev->dev, sizeof(struct mtk_hnat), GFP_KERNEL);`
- 类型信息可作为全局变量引用

---

## 条件编译

### 在 `hnat_nf_hook.c` 中

此文件中无 `#ifdef` / `#ifndef` / `#if` 条件编译指令。

### 在 WiFi 驱动侧

**`CONFIG_FAST_NAT_SUPPORT`**：
- `rt_linux.h:254-257`：未定义时 `RT_MOD_HNAT_REG` 和 `RT_MOD_HNAT_DEREG` 展开为空操作
- `rt_linux.h:249-253`：已定义时宏调用 `ppe_dev_register_hook`
- `cmm_cfg.c:10330,10339`：`set_hnat_register` 函数在 `#if defined(CONFIG_FAST_NAT_SUPPORT)` 保护下调用函数指针

**`CONFIG_MEDIATEK_NETSYS_V3`**：
- `hnat.h:875-876`：定义 `MAX_PPE_NUM = 3`（适用于 MT7988D NETSYS V3）
- 当前配置：MT7988D 使用 NETSYS V3，`MAX_PPE_NUM = 3`

---

## 符号边界（`EXPORT_SYMBOL`）

| 符号名 | 文件:行号 | 说明 |
|--------|----------|------|
| `ppe_dev_register_hook` | `hnat.c:49` | 函数指针，外部模块（WiFi 驱动）通过此符号调用注册 |
| `ppe_dev_unregister_hook` | `hnat.c:51` | 同上，注销用 |
| `hnat_get_wdma_tx_port` | `hnat.c:41` | WDMA TX 端口查询 |
| `hnat_get_wdma_rx_port` | `hnat.c:43` | WDMA RX 端口查询 |
| `ppe_del_entry_by_mac` | `hnat.c:46` | MAC 地址条目删除 |
| `hnat_set_wdma_pse_port_state` | `hnat.c:54` | WDMA PSE 端口状态设置 |

---

## 锁/内存/循环边界记录

| 类型 | 位置 | 内容 |
|------|------|------|
| 循环 | `hnat_nf_hook.c:2606` | `for (i = 1; i < MAX_IF_NUM; i++)` — 重复注册检查 |
| 循环 | `hnat_nf_hook.c:2614` | `for (i = 1; i < MAX_IF_NUM; i++)` — 主注册循环 |
| 内存分配 | `hnat_nf_hook.c:2628` | `kzalloc(sizeof(*ext_entry), GFP_KERNEL)` — ext_entry 分配 |
| 内存操作 | `hnat_nf_hook.c:2632` | `strncpy(ext_entry->name, dev->name, IFNAMSIZ - 1)` — 设备名复制 |
| 引用操作 | `hnat_nf_hook.c:2633,2638` | `dev_hold(dev)` × 2 — 设备引用计数增加 |
| 循环 | `get_ext_device_number:80` | `for (i = 0; i < MAX_EXT_DEVS && hnat_priv->ext_if[i]; i++)` |
| 循环 | `find_extif_from_devname:90` | 同上 |
| 循环 | `extif_match:143` | 同上 |

**注意**：此函数及其子函数中**没有** spin_lock/mutex_lock/rcu_read_lock、memset/dma_alloc 操作。

---

## 返回值追踪

| 函数 | 返回类型 | 返回值 | 上一层处理 |
|------|---------|--------|-----------|
| `mtk_ppe_dev_register_hook` | `void` | 无 | N/A |
| `find_extif_from_devname` | `int` | 1=找到, 0=未找到 | 1→extif_set_dev; 0→注册新ext_entry |
| `extif_set_dev` | `int` | dev->ifindex 或 -1 | -1时静默丢弃，goto add_wifi_hook_if 继续执行 |
| `get_ext_device_number` | `int` | 已注册 ext 设备数 | <MAX_EXT_DEVS→继续分配; >=→打印并return |
| `ext_if_add` | `int` | 添加后的长度 | 返回值被忽略（调用者不检查） |
| `extif_match` | `int` | 匹配索引或 -1 | -1 走 try_prefix 分支 |
| `extif_prefix_match` | `bool` | true/false | try_prefix=0 时不执行此检查 |

### 返回值未被检查的地方
1. **`extif_set_dev` 的返回值**在 `mtk_ppe_dev_register_hook:2617` 未被检查（即使返回 -1，也继续执行 `add_wifi_hook_if`）
2. **`ext_if_add` 的返回值**在 `mtk_ppe_dev_register_hook:2635` 和 `extif_set_dev:193` 均未被检查
3. **`dev_hold`** 无返回值

### 错误被静默消耗的地方
1. `kzalloc` 失败（`hnat_nf_hook.c:2629`）→ 静默 return，无日志
2. `extif_set_dev` 返回 -1（`hnat_nf_hook.c:2617`）→ 静默忽略
3. `strncpy` 截断（`hnat_nf_hook.c:2632`）→ 不检查源字符串长度

---

## `ext_vlan` 静态变量

**文件**：`hnat_nf_hook.c:63`
```c
static u16 ext_vlan=0;
```

用途：在特定数据路径中记录 VLAN tag，用于后续 skb 重标记。在 `mtk_ppe_dev_register_hook` 调用链中仅在 `extif_set_dev:192` 被清零。

---

## 相关模块名称

| 模块 | 路径 | 关系 |
|------|------|------|
| **mtk_hnat**（硬件 NAT） | `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/` | 主模块，包含本函数 |
| **mtk_eth_soc**（以太网 SoC 驱动） | `files-6.6/.../mtk_eth_soc.h` | 通过 `#include "../mtk_eth_soc.h"` 引用，提供 `mtk_mac` 结构体 |
| **mtk_wifi**（WiFi 驱动） | `package/mtk/drivers/mt_wifi7/` | 外部调用者，通过 `EXPORT_SYMBOL(ppe_dev_register_hook)` 调用 |
| **mtk_hwifi**（WiFi 硬件抽象层） | `package/mtk/drivers/mt_hwifi/` | 同样通过 `EXPORT_SYMBOL` 调用，是 mt_wifi7 的镜像副本 |

---

## 完整调用链图示

```
STARTUP:
  hnat_probe()
    └─ hnat_enable_hook()                       [hnat.c:914]
         └─ ppe_dev_register_hook = mtk_ppe_dev_register_hook  [hnat.c:661]

DEBUGFS:
  set_guest_toggle()
    └─ mtk_ppe_dev_hook("ra1"/"rax1", toggle)   [hnat_debugfs.c:932-933]
         └─ mtk_ppe_dev_register_hook(dev)       [hnat_debugfs.c:911]

DEBUGFS (manual):
  hnat_whnat_write()
    └─ mtk_ppe_dev_register_hook(dev)            [hnat_debugfs.c:1463]

DEBUGFS (hook toggle):
  hnat_hook_toggle_write() → hnat_enable_hook()  [hnat_debugfs.c:2275]
    └─ ppe_dev_register_hook = mtk_ppe_dev_register_hook

WIFI DRIVER (via EXPORT_SYMBOL):
  PCI probe complete → RT_MOD_HNAT_REG(net_dev)  [pci_main_dev.c:202]
  Virtual IF init → RT_MOD_HNAT_REG(net_dev)     [rt_main_dev.c:185]
  MBSS IF create → RT_MOD_HNAT_REG(pDev)         [ap_mbss_inf.c:147]
  WDS IF create → RT_MOD_HNAT_REG(pDev)          [ap_wds_inf.c:79]
  Monitor IF create → RT_MOD_HNAT_REG(dev_p)     [mt_data.c:551]
  STA IF up → RT_MOD_HNAT_REG(pDev)              [sta.c:141]
  iwpriv set_hnat_register → ppe_dev_register_hook(wdev->if_dev)  [cmm_cfg.c:10335]
    └─ 每个宏展开为:
         if (ppe_dev_register_hook != NULL)
             ppe_dev_register_hook(net_dev);
```

---

## 注意事项

1. **`guest_en` 默认关闭**：`ra1`/`rax1` 不会被注册到 PPE ext_if 表。如需绕过，需修改 `guest_en`。
2. **引用计数对称性**：注册时两次 `dev_hold`，注销时一次 `dev_put`（wifi_hook_if）+ `extif_put_dev`（ext_entry），对称。
3. **`extif_set_dev(dev, 0)` 可能无效果**：当 `extif_match` 找不到 `dev==NULL` 条目时返回 -1，由于 `try_prefix=0`，函数直接返回 -1。执行仍继续到 `add_wifi_hook_if`。
4. **索引 0 被跳过**：`wifi_hook_if[0]` 不使用，所有循环从 i=1 开始。
5. **`ppe_dev_register_hook` 闭源/未在本仓库完全实现**：函数指针在 `hnat.c` 中定义和赋值，但外部调用分布在 WiFi 驱动闭源部分（`rt_linux.h` 中的宏），调用时机的完整上下文需查看 WiFi 驱动的模块加载/接口创建流程。
6. **文件头部 rz 修改标注**：文件第一行标注 `rz-modified: TL-7DR7230 v2 HNAT PPD NULL pointer fix`，但该修改与当前追踪的函数无直接关系（PPD fix 涉及 `ppd_dev` 空指针检查，位于文件其他部分）。

---

## 未在本仓库实现的函数/符号

| 符号 | 说明 |
|------|------|
| `ra_sw_nat_hook_rx` | 在 `hnat.c:656-659` 赋值，外部声明在 WiFi 驱动，本仓库无定义 |
| `ra_sw_nat_hook_tx` | 同上 |
| `ra_sw_nat_clear_bind_entries` | 同上 |

报告结束。
