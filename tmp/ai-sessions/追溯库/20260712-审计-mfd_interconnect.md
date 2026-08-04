# MFD / Interconnect 模块全函数风险审计报告

**审计时间**: 2026-07-12
**目标目录**: `target/linux/mediatek/files-6.6/drivers/mfd/` 和 `target/linux/mediatek/files-6.6/drivers/interconnect/`
**审计焦点**: 子设备注册容错、返回值丢弃
**原则**: 只读不修改

---

## 目录结构

| 目录 | 文件数 | 说明 |
|---|---|---|
| `mfd/` | 1 | `airoha-an8855.c` (278 行) |
| `interconnect/` | 0 | 目录为空，无 mtk 相关文件 |

**结论**: 仅需审计 `airoha-an8855.c` 一个文件。

---

## 文件: `target/linux/mediatek/files-6.6/drivers/mfd/airoha-an8855.c`

### 综述

Airoha AN8855 Switch 的 MFD 驱动，通过 MDIO 总线访问芯片寄存器。提供 regmap 接口，并注册三个子设备：`an8855-efuse`、`an8855-switch`、`an8855-mdio`。整体代码风格清晰、错误检查密度高，但 probe 函数中存在两个关键缺陷。

---

### 逐函数审计

#### (1) `an8855_mii_set_page` (line 26-40)

```c
int an8855_mii_set_page(struct an8855_mfd_priv *priv, u8 phy_id, u8 page)
```

- **功能**: 通过 MDIO 写入选择页寄存器，切换到指定 page。
- **返回值检查**: `__mdiobus_write` 返回值正确检查。
- **发现 [警告] — 缓存与硬件状态可能不一致 (第38行)**
  ```c
  ret = __mdiobus_write(bus, phy_id, AN8855_PHY_SELECT_PAGE, page);
  if (ret < 0)
      dev_err_ratelimited(&bus->dev, "failed to set an8855 mii page\n");
  priv->current_page = page;   // ← 即使 MDIO 写失败也更新缓存
  return ret < 0 ? ret : 0;
  ```
  **问题**: `__mdiobus_write` 失败后，`current_page` 仍被置为目标页，但硬件实际并未切换。依赖 `current_page` 做缓存判断的调用者（如 `an855_phy_restore_page`）将误认为页已切换，导致后续读写操作在错误页上执行。
  **影响等级**: 中。在 MDIO 通信偶发故障场景下可能引发难以排查的寄存器读写错误。

#### (2) `an8855_mii_read32` (line 43-80)

- **功能**: 通过 PBUS 协议读取 32 位寄存器值。
- **返回值检查**: 每一步 `__mdiobus_write`/`__mdiobus_read` 返回值均正确检查；失败统一 goto `err` 标签。
- `*val` 在失败路径不被赋值，无野指针风险。
- **未发现风险**。

#### (3) `an8855_regmap_read` (line 82-100)

- **功能**: regmap 读回调，加锁后调用 `an8855_mii_set_page` + `an8855_mii_read32`。
- **返回值规范**: `return ret < 0 ? ret : 0`，符合 regmap 回调成功返回 0 的契约。
- 互斥锁管理正确（`goto exit` 统一解锁）。
- **未发现风险**。

#### (4) `an8855_mii_write32` (line 102-135)

- **功能**: 通过 PBUS 协议写入 32 位寄存器值。
- **返回值检查**: 4 次 `__mdiobus_write` 全部检查，失败 goto `err`。
- **未发现风险**。

#### (5) `an8855_regmap_write` (line 137-156)

- **功能**: regmap 写回调，加锁后调用 `an8855_mii_set_page` + `an8855_mii_write32`。
- 与 regmap_read 同样稳健的锁管理和返回值规范。
- **未发现风险**。

#### (6) `an8855_regmap_update_bits` (line 158-184)

- **功能**: regmap update_bits 回调，read-modify-write 模式。
- 每一步返回值均检查，失败 `goto exit` 确保解锁。
- **未发现风险**。

#### (7) `an8855_mfd_probe` (line 233-259) — **高风险区域**

```c
static int an8855_mfd_probe(struct mdio_device *mdiodev)
{
    struct an8855_mfd_priv *priv;
    struct regmap *regmap;

    priv = devm_kzalloc(&mdiodev->dev, sizeof(*priv), GFP_KERNEL);
    if (!priv)
        return -ENOMEM;

    priv->bus = mdiodev->bus;
    priv->dev = &mdiodev->dev;
    priv->switch_addr = mdiodev->addr;
    priv->dev->dma_mask = &priv->dev->coherent_dma_mask;

    regmap = devm_regmap_init(priv->dev, NULL, priv, &an8855_regmap_config);
    if (IS_ERR(regmap))
        dev_err_probe(priv->dev, PTR_ERR(priv->dev),  // ← 两个问题集中在此
                      "regmap initialization failed\n");

    dev_set_drvdata(&mdiodev->dev, priv);

    return devm_mfd_add_devices(priv->dev, PLATFORM_DEVID_AUTO,
                                an8855_mfd_devs,
                                ARRAY_SIZE(an8855_mfd_devs),
                                NULL, 0, NULL);
}
```

##### [红] 关键缺陷 1: `devm_regmap_init` 失败后 probe 继续执行 (第 248-252 行)

| 条目 | 内容 |
|---|---|
| **位置** | `an8855_mfd_probe()`, lines 248-252 |
| **代码** | `if (IS_ERR(regmap)) dev_err_probe(...);` — 缺少 `return` |
| **问题实质** | 当 `devm_regmap_init` 返回 ERR_PTR（例如 `-ENOMEM`、`-EINVAL` 或 `-EPROBE_DEFER`），函数仅调用 `dev_err_probe` 打印日志，然后**继续执行**后面 `dev_set_drvdata` 和 `devm_mfd_add_devices`。 |
| **影响** | 1) MFD 子设备注册时可能依赖 regmap，但 regmap 不可用，子设备 probe 时行为不可预测（空指针引用、静默失败等）。<br>2) `devm_regmap_init` 返回 `-EPROBE_DEFER` 时，该 defer 信号丢失——当前 probe"成功"返回，但 regmap 根本不存在，后续必然失败且无法通过 probe deferral 重试。<br>3) 违背了"初始化失败不应继续注册子设备"的 MFD 驱动基本安全模式。 |
| **修复建议** | 第 251 行应改为 `return dev_err_probe(priv->dev, PTR_ERR(regmap), "regmap initialization failed\n");` |

##### [红] 关键缺陷 2: `dev_err_probe` 的 `PTR_ERR` 参数传错 (第 251 行)

| 条目 | 内容 |
|---|---|
| **位置** | `dev_err_probe(priv->dev, PTR_ERR(priv->dev), ...)` |
| **错误** | 第二个参数应传递真正的错误码 `PTR_ERR(regmap)`，但代码传入了 `PTR_ERR(priv->dev)`。 |
| **后果** | `priv->dev` 是一个有效内核指针（`&mdiodev->dev`），`PTR_ERR` 将其作为 ERR_PTR 解码，产生一个无意义的整数值。`dev_err_probe` 依赖第二个参数判断是否是 `-EPROBE_DEFER`——传入无效错误码将导致：<br>1) probe deferral 状态判断错误；<br>2) 错误日志中打印的错误码与实际原因无关，干扰排障。 |
| **修复建议** | 改为 `PTR_ERR(regmap)`。 |

#### (8) 模块注册 (line 267-274)

```c
static struct mdio_driver an8855_mfd_driver = {
    .probe = an8855_mfd_probe,
    ...
};
mdio_module_driver(an8855_mfd_driver);
```

- 标准 MDIO 驱动模板宏，无自定义异常路径。
- **未发现风险**。

---

### 子设备注册容错分析

`devm_mfd_add_devices` 调用 (line 256-258):

```c
return devm_mfd_add_devices(priv->dev, PLATFORM_DEVID_AUTO,
                            an8855_mfd_devs,
                            ARRAY_SIZE(an8855_mfd_devs),
                            NULL, 0, NULL);
```

| 检查项 | 状态 |
|---|---|
| 返回值是否丢弃 | [正确] 返回值直接由 probe 返回，未被丢弃 |
| 是否传递有效 dev | [正确] `priv->dev` 已初始化 |
| 子设备表是否静态/合法 | [正确] `an8855_mfd_devs[]` 是 `static const`，内容有效 |
| 是否使用 PLATFORM_DEVID_AUTO | [正确] 避免 ID 冲突 |
| **前置条件检查** | **[红] 不满足** — regmap 初始化失败后仍调用此函数，子设备注册可能看似成功，但底层的 regmap 不可用（详见缺陷 1） |

---

### 返回值丢弃检查汇总

| 函数调用点 | 文件行 | 返回值是否处理 | 备注 |
|---|---|---|---|
| `devm_kzalloc` | 238 | [正确] 检查 NULL | |
| `__mdiobus_write` → an8855_mii_set_page | 32 | [正确] 检查 `< 0` | |
| `__mdiobus_write` → an8855_mii_read32 | 48, 53, 57 | [正确] 检查 `< 0` | |
| `__mdiobus_read` → an8855_mii_read32 | 62, 67 | [正确] 检查 `< 0` | |
| `an8855_mii_set_page` → an8855_regmap_read | 90 | [正确] 检查 `< 0` | |
| `an8855_mii_read32` → an8855_regmap_read | 94 | [正确] 赋值 ret | |
| `__mdiobus_write` → an8855_mii_write32 | 107, 112, 116, 121, 125 | [正确] 检查 `< 0` | |
| `an8855_mii_set_page` → an8855_regmap_write | 146 | [正确] 检查 `< 0` | |
| `an8855_mii_write32` → an8855_regmap_write | 150 | [正确] 赋值 ret | |
| `an8855_mii_set_page` → an8855_regmap_update_bits | 168 | [正确] 检查 `< 0` | |
| `an8855_mii_read32` → an8855_regmap_update_bits | 172 | [正确] 检查 `< 0` | |
| `an8855_mii_write32` → an8855_regmap_update_bits | 178 | [正确] 赋值 ret | |
| `devm_regmap_init` → an8855_mfd_probe | 249 | [警告] IS_ERR 检查但**未 return** | 缺陷 1 |
| `dev_err_probe` 的 PTR_ERR 参数 | 251 | [警告] **参数错误** | 缺陷 2 |
| `dev_set_drvdata` | 254 | [正确] (void 函数，无需检查) | |
| `devm_mfd_add_devices` | 256 | [正确] 直接 return | |

---

## 整体风险评估

| 等级 | 数量 | 详情 |
|---|---|---|
| [红] **关键** | 2 | 缺陷 1: regmap 失败后继续 probe；缺陷 2: PTR_ERR 参数错误 |
| [黄] **中等** | 1 | `current_page` 在失败时仍更新缓存 |
| [绿] **正常** | — | MDIO 读写辅助函数、regmap 回调、锁管理均正确 |

**根源分析**: 两个关键缺陷都集中在 `an8855_mfd_probe` 中。这个函数很可能是编写时先写了 `dev_err_probe` 做错误打印、后续改为 `dev_err_probe` + `return` 时漏改了。`PTR_ERR(priv->dev)` 则是典型的 copy-paste 失误（从上下文看，本想写 `PTR_ERR(regmap)` 但写成了与第一参数相同的 `priv->dev`）。

**修复难度**: 两个缺陷的修复只涉及 2 行代码变更，零风险：
1. `dev_err_probe(...)` → `return dev_err_probe(...)`
2. `PTR_ERR(priv->dev)` → `PTR_ERR(regmap)`

---

## 附录: 跨文件引用

`airoha-an8855.c` 的子设备 `an8855-mdio` 实际实现在 `target/linux/mediatek/files-6.6/drivers/net/mdio/mdio-an8855.c`（已审阅，该子设备驱动逻辑正确，无返回值丢弃问题）。

---
*审计完成。*
