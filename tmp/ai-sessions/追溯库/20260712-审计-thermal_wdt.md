# Thermal / Watchdog 模块全函数风险审计报告

**审计日期**: 2026-07-12
**审计范围**: 
- `target/linux/mediatek/patches-6.6/` 下 MT7988 相关 thermal 和 watchdog patch
- 关联 DTS: `target/linux/mediatek/files-6.6/arch/arm64/boot/dts/mediatek/mt7988a.dtsi`

**审计方法**: 逐文件 .patch 静态分析，聚焦超时处理与错误恢复路径。

---

## 1. 文件清单与依赖链

| 文件 | 类型 | 对 MT7988 的重要性 |
|---|---|---|
| `830-v6.7-39` `.patch` | 上游 backport: remove 回调返回 void | 间接 |
| `830-v6.7-40` `.patch` | 上游 backport: 温度系数可配置化 | 前提 |
| `830-v6.7-41` `.patch` | 上游: dt-bindings sensor 常量 | 前提 |
| `830-v6.7-42` `.patch` | 上游: MT7988 初始支持（基础版） | 基础 |
| `830-v6.7-43` `.patch` | 上游: debugfs 错误检查修复 | 间接 |
| `830-v6.7-45` `.patch` | 上游: suspend/resume 支持 | 直接 |
| `830-v6.7-47` `.patch` | 上游: MT8192 支持（无关） | 无关 |
| `830-v6.7-48` `.patch` | 上游: 校准数据文档 | 无关 |
| `999-2100` `.patch` | **Mediatek 下游: MT7988 LVTS 大重构** | **核心** |
| `999-2101` `.patch` | Mediatek 下游: MT7987 LVTS 支持 | 参考 |
| `999-2005` `.patch` | Mediatek 下游: cpufreq cooling device | 关联 |
| `251-v6.8` `.patch` | 上游: MT7988 WDT 支持 | **核心** |

---

## 2. Thermal 模块审计

### 2.1 整体架构

MT7988 的 thermal 方案通过 999-2100 patch 做了重大重构：

- 引入 `platform_ops` 虚函数表，各 SoC 可注册不同的 connect/initialize/start 实现
- MT7988 使用的配置：`irq_enable = 0`（**不启用中断**）、`hw_protection = 1`（**硬件保护启用**，125°C 关断）
- 温度读取通过虚拟传感器 `lvts_vir_tz_ops` → `lvts_get_max_temp()` 轮询实现
- 硬件关断阈值：125°C（从上游的 105°C 提高到 125°C）
- 校准数据 fallback：efuse 无效时使用默认值（golden_temp=60, cal_data=19380）

---

### 2.2 函数级风险分析

#### 高风险项

##### [H1] `lvts_get_max_temp()` — 全传感器失效时返回未定义温度

```c
int current_temp, max_temp = THERMAL_TEMP_INVALID;
for (i = 0; i < lvts_td->num_lvts_ctrl; i++) {
    for (j = 0; j < lvts_td->lvts_ctrl[i].num_lvts_sensor; j++) {
        rc = readl_poll_timeout(msr, value, value & BIT(16), ...);
        if (rc)
            continue;       // <-- 跳过失败传感器
        current_temp = lvts_raw_to_temp(value & 0xFFFF, ...);
        max_temp = max(max_temp, current_temp);
    }
}
*temp = max_temp;
return 0;                  // <-- 固定返回成功
```

**风险**: 所有传感器的 `readl_poll_timeout` 超时或失败时，`max_temp` 保持 `THERMAL_TEMP_INVALID`（通常是 `INT_MIN`），但函数返回 0（成功）。调用方（thermal core）收到一个极低的负值而不是错误码。

**影响**: MT7988 依赖此函数作为虚拟温度传感器的 `get_temp` 回调。如果所有传感器硬件故障（如 LVTS 时钟丢失），thermal core 可能基于 `INT_MIN` 触发错误的 governor 动作。

**修复建议**: 在循环后检查 `max_temp == THERMAL_TEMP_INVALID`，如果是则返回 `-EIO`。

---

##### [H2] `mt7988_lvts_ctrl_start()` — 错误指针传递给 `devm_thermal_add_hwmon_sysfs`

```c
tz = devm_thermal_of_zone_register(dev, 0, vir_sensor, &lvts_vir_tz_ops);
if (IS_ERR(tz) && PTR_ERR(tz) != -ENODEV)
    return PTR_ERR(tz);     // <-- 提前返回，但仍执行了上面的 register！

devm_thermal_add_hwmon_sysfs(dev, tz);    // 当 tz == ERR_PTR(-ENODEV) 时传入 err ptr
vir_sensor->tz = tz;
```

**风险**:
1. 当 `devm_thermal_of_zone_register` 返回 `-ENODEV` 时，代码继续执行，将 ERR_PTR 传入 `devm_thermal_add_hwmon_sysfs` 和赋值给 `vir_sensor->tz`。
2. `devm_thermal_add_hwmon_sysfs` 接收 ERR_PTR 参数的行为未定义，可能 panic 或静默失败。
3. `vir_sensor->tz = ERR_PTR(-ENODEV)` 导致后续任何使用 `vir_sensor->tz` 的操作崩溃。

**实际触发条件**: 仅当 DTS 中没有定义 `cpu-thermal` thermal zone 时才会走此 fallback 路径。MT7988 的 DTS 已定义 `cpu_thermal: cpu-thermal`，正常情况下 `thermal_zone_get_zone_by_name("cpu-thermal")` 会成功，不会进入此分支。但如果 probe 顺序问题导致 thermal zone 尚未注册，则可能触发。

**修复建议**: 将 `devm_thermal_add_hwmon_sysfs` 和 `vir_sensor->tz = tz` 也放入 `IS_ERR(tz)` 检查块内，或重整控制流。

---

##### [H3] `lvts_suspend()` / `lvts_resume()` — 恢复后未重新初始化硬件

```c
static int lvts_resume(struct device *dev)
{
    lvts_td = dev_get_drvdata(dev);
    ret = clk_prepare_enable(lvts_td->clk);
    if (ret)
        return ret;
    for (i = 0; i < lvts_td->num_lvts_ctrl; i++)
        lvts_ctrl_set_enable(&lvts_td->lvts_ctrl[i], true);
    return 0;
}
```

**风险**: Suspend 期间 LVTS 硬件丢失电源/时钟域，所有寄存器回到复位值。Resume 仅恢复时钟和 enable bit，但以下关键步骤全部缺失：
- `ops->lvts_ctrl_connect()` — 重新连接 LVTS 控制器
- `ops->lvts_ctrl_initialize()` — 写入设备初始化命令序列
- `lvts_ctrl_calibrate()` — 重新写入校准值
- `lvts_ctrl_wait_bus_idle()` — 等待总线空闲
- `lvts_ctrl_configure()` — 配置采样间隔、滤波、中断阈值
- `ops->lvts_ctrl_start()` — 重新注册 thermal zone

**结果**: Resume 后的 LVTS 处于半初始化状态，温度读数不可靠，硬件保护可能失效。

**修复建议**: Resume 应完整重放 `lvts_domain_init` 的初始化序列，而非仅恢复时钟和 enable。

---

##### [H4] `lvts_ctrl_wait_bus_idle()` — 超时处理可能返回误导性错误码

```c
for (i = 0; i < 2; i++) {
    ret = readl_poll_timeout(LVTS_MSRCTL1(lvts_ctrl->base),
                             error_code,
                             !(error_code & mask), 2, 200);
    error_code = ((error_code & BIT(10)) >> 8) + ...;
    if (ret) {
        dev_err(dev, "Bus status is not idle, error code 0x%x\n", error_code);
        return -EBUSY;
    }
}
```

**风险**:
1. 当第一次循环 `readl_poll_timeout` 超时时，`ret` 非零，`error_code` 被解码后，输出的是**上一次（即超时那次）** 的 error_code 快照。如果在第一次循环中超时，但 error_code 实际上已经是 idle 状态（只是 poll 刚好超时），解码值可能为 0（IDLE），但函数仍然返回 `-EBUSY`，条件竞争。
2. 注释显示 error_code 有 7 种状态（000-111），但解码使用 3 个独立 bits 求和，可能产生 0-3 的值，无法区分全部 7 种状态。
3. 总超时时间仅 2×200µs = 400µs，在重负载或慢速总线上可能不足以让控制器完成内部状态转换。

---

#### 中风险项

##### [M1] `lvts_ctrl_configure()` — 始终使用第一个控制器的配置数据

```c
static int lvts_ctrl_configure(struct device *dev, struct lvts_ctrl *lvts_ctrl)
{
    const struct lvts_ctrl_data *lvts_ctrl_data =
        lvts_ctrl->lvts_data->lvts_ctrl;   // <-- 总是 lvts_ctrl_data[0]
```

**风险**: `lvts_ctrl->lvts_data->lvts_ctrl` 指向 `lvts_ctrl_data` 数组的起始地址，而非当前控制器的对应元素。对 MT7988 而言两个控制器的 `hw_speed` 相同（都是 `{0xc, 0x1, 0x1, 0x1}`），所以不会出错。但若未来 SoC 的各控制器有不同 timing 参数，第二个及以后的控制器会用错配置。

**修复建议**: 应通过某种方式获取当前控制器的索引，或传递正确的 `lvts_ctrl_data` 指针。

---

##### [M2] `lvts_golden_temp_init()` — 移除错误返回后，efuse 损坏被静默容忍

```c
// 上游版本（831-v6.7-40）：
if (!gt) return -ENODATA;
if (gt < LVTS_GOLDEN_TEMP_MAX) golden_temp = gt;

// 下游版本（999-2100）：
if (gt == 0 || gt > LVTS_GOLDEN_TEMP_MAX) {
    golden_temp = lvts_data->cal_data.default_golden_temp;  // 60
    use_fake_efuse = 1;
} else {
    golden_temp = gt;
}
```

**影响**: 此改动本意是提高容错性，但也意味着 eFuse 损坏（全 0 或全 1）不会产生任何错误日志。当使用 `use_fake_efuse` 时，`lvts_calibration_init` 会用固定默认值替代 eFuse 校准值，可能导致温度读数偏差。

---

##### [M3] `lvts_irq_handler()` / `lvts_ctrl_irq_handler()` — MT7988 完全不使用

`irq_enable = 0` 导致：
- `platform_get_irq` 被跳过
- `devm_request_threaded_irq` 被跳过
- `writel(LVTS_MONINT_CONF, LVTS_MONINT(...))` 被跳过
- `lvts_set_trips()` 中不写入硬件阈值寄存器

这意味着 MT7988 **完全依赖轮询**，没有温度中断。当 CPU 温度快速上升时，polling 间隔（DTS 中 `polling-delay-passive = 1000ms`）可能导致响应延迟。

---

##### [M4] `lvts_ctrl_irq_handler()` 中的注释代码

```c
// writel(0x0, LVTS_PROTTA(lvts_ctrl->base));
// writel(0x0, LVTS_PROTTB(lvts_ctrl->base));
```

被注释掉的 Stage 1/2 阈值写入代码。这可能意味着硬件存在三个关断阶段，但驱动只配置了 Stage 3。如果硬件文档要求所有 stages 都必须配置，可能造成硬件保护行为异常。

---

##### [M5] `lvts_raw_to_temp()` / `lvts_temp_to_raw()` — 精度问题

```c
temperature = ((s64)(raw_temp & 0xFFFF) * temp_factor) >> 14;
temperature += golden_temp_offset;
```

- MT7988 系数：`COEFF_A = -204650`, `COEFF_B = 204650`
- `golden_temp_offset = golden_temp * 500 + 204650`
- 分辨率约 `204650 / 2^14 ≈ 12.5°C` 每 LSB

以假 eFuse golden_temp=60 为例：`golden_temp_offset = 60*500 + 204650 = 234650`。当 raw_temp=0 时返回 234650 m°C ≈ 234°C，明显异常。实际上 raw_temp 应为某个非零校准值，但若校准数据也是假值 19380，可能导致温度基线偏移。

---

### 2.3 超时分析汇总

| 函数 | 超时机制 | 超时值 | 行为 |
|---|---|---|---|
| `lvts_get_temp()` | `readl_poll_timeout` | 400µs | 返回 `-EAGAIN` |
| `lvts_get_max_temp()` | `readl_poll_timeout` | 400µs/sensor | `continue` 跳过，最终可能返回 `THERMAL_TEMP_INVALID` |
| `lvts_ctrl_wait_bus_idle()` | `readl_poll_timeout` × 2 | 2×200µs = 400µs | 返回 `-EBUSY` |
| DTS polling-delay-passive | kernel timer | 1000ms | 无超时概念，timer-driven |

**评价**: 温度传感器的单次读取超时 400µs 是合理的（I2C 风格总线通常数 µs 到数十 µs），但 `lvts_ctrl_wait_bus_idle` 的 400µs 总超时在系统繁忙时可能不足。

---

## 3. Watchdog 模块审计

### 3.1 整体架构

`251-v6.8` patch 为 MT7988 的 watchdog（mtk_wdt.c）增加了：
- `WDT_SWSYSRST_EN` 寄存器控制（0xfc offset），用于独立使能每个 reset 位
- `has_swsysrst_en` 标志（MT7988 独有）
- 软件复位数量：24

上游 mtk_wdt.c 的已有功能（start/stop/ping/set_timeout）未做修改。

---

### 3.2 函数级风险分析

#### 高风险项

##### [H5] `toprgu_reset_sw_en_unlocked()` — 无 bounds check 可能导致越位访问

```c
static void toprgu_reset_sw_en_unlocked(struct mtk_wdt_dev *data,
                    unsigned long id, bool enable)
{
    u32 tmp;
    tmp = readl(data->wdt_base + WDT_SWSYSRST_EN);
    if (enable)
        tmp |= BIT(id);     // <-- id 无限制，BIT(32) 为 UB
    else
        tmp &= ~BIT(id);    // <-- 同上
    writel(tmp, data->wdt_base + WDT_SWSYSRST_EN);
}
```

**风险**: 
1. `toprgu_reset_update()` 从 `rcdev->ops->assert/deassert` 接收 `id`，未校验 `id < toprgu_sw_rst_num`（MT7988 为 24）。
2. 如果 `id >= 32`，`BIT(id)` 产生 undefined behavior（C 标准：移位量 ≥ 类型宽度）。
3. 即使 `id < 32` 但 `id >= 24`，操作的是**未定义的保留位**，可能触发未知硬件行为。
4. `id` 来自 reset controller 框架的用户（如其他驱动调用 `reset_control_assert`），异常输入理论上可能来自有 bug 的 consumer 驱动。

**实际上游代码检查**: `reset_controller_ops.assert` 回调由 reset core 调用，reset core 在 `__reset_control_assert_internal` 中有检测 `id >= rcdev->nr_resets` 的检查（CONFIG_DEBUG_FS 或 CONFIG_DEBUG_RSEQ 时）。但此检测是否在 MT7988 使用的内核配置中启用不确定。

**修复建议**: 在 `toprgu_reset_update` 和 `toprgu_reset_sw_en_unlocked` 中添加 `if (id >= data->toprgu_sw_rst_num) return -EINVAL`。

---

#### 中风险项

##### [M6] `toprgu_reset_update()` — SWSYS_RST_KEY 仅用于主复位寄存器

```c
static int toprgu_reset_update(struct reset_controller_dev *rcdev,
                   unsigned long id, bool assert)
{
    spin_lock_irqsave(&data->lock, flags);
    if (assert && data->has_swsysrst_en)
        toprgu_reset_sw_en_unlocked(data, id, true);  // 无 key
    
    tmp = readl(data->wdt_base + WDT_SWSYSRST);
    if (assert) tmp |= BIT(id);
    else        tmp &= ~BIT(id);
    tmp |= WDT_SWSYS_RST_KEY;                         // key 在此
    writel(tmp, data->wdt_base + WDT_SWSYSRST);
    
    if (!assert && data->has_swsysrst_en)
        toprgu_reset_sw_en_unlocked(data, id, false); // 无 key
    spin_unlock_irqrestore(&data->lock, flags);
    return 0;
}
```

**解读**: 根据 Mediatek 硬件设计，`WDT_SWSYS_RST_KEY` 只对 `WDT_SWSYSRST` 寄存器需要，`WDT_SWSYSRST_EN` 不需要 key。所以这是正确行为。但建议在 `toprgu_reset_sw_en_unlocked` 的注释中说明此设计。

---

## 4. DTS 配置审计

### 4.1 thermal-zones

`mt7988a.dtsi` 的 thermal zone 配置：

| Trip 点 | 温度 | 类型 | 冷却措施 |
|---|---|---|---|
| `cpu_trip_active_low` | 40°C | active | fan level 1（被动） |
| `cpu_trip_active_med` | 85°C | active | fan level 2 |
| `cpu_trip_active_high` | 115°C | active | fan level 3 |
| `cpu_trip_hot` | 120°C | hot | 内核信号（可触发 notify） |
| `cpu_trip_crit` | 125°C | critical | 内核强制关机或重启 |

**cpufreq cooling（999-2005 patch）** 新增：

| Trip 点 | 温度 | 类型 | 冷却措施 |
|---|---|---|---|
| `cpu_trip_active_hot` | 117°C | active | `cpufreq` 降频（无限制） |

**问题**:
1. `cpu_trip_active_hot`（117°C）与 `cpu_trip_active_high`（115°C）之间有竞态条件。当温度从 125°C 下降时，先触发 `active-high`（115°C + 2 hysteresis = 117°C)，然后是 `active-hot`（117°C + 2 hysteresis = 119°C），两个 trip 的温度区间几乎重叠。
2. CPU 的 `#cooling-cells = <2>` 允许 cpufreq 作为冷却设备，但 DTS 中只使用 `THERMAL_NO_LIMIT`，未限制最低频率，可能导致降频过于激进或不够。

### 4.2 LVTS device node

```dts
lvts: lvts@1100a000 {
    compatible = "mediatek,mt7988-lvts-ap";
    reg = <0 0x1100a000 0 0x1000>;
    interrupts = <GIC_SPI 138 IRQ_TYPE_LEVEL_HIGH>;  // 注册了中断但驱动不用
    resets = <&infracfg MT7988_INFRA_RST1_THERM_CTRL_SWRST>;
    ...
};
```

**问题**: `interrupts` 属性存在，但驱动中 `irq_enable = 0`，中断未被请求。这不会导致错误，但会造成混淆（DTS 声明了中断但驱动不使用）。DT binding 验证工具可能不会标记此问题。

---

## 5. 自动恢复/故障处理路径总表

| 故障场景 | 处理方式 | 有效性 | 备注 |
|---|---|---|---|
| **eFuse 校准数据无效** | 使用默认值（golden_temp=60, cal_data=19380） | 可用，精度下降 | 无错误日志 |
| **温度传感器读取超时** | `lvts_get_temp` 返回 `-EAGAIN` | 有效 | thermal core 会重试 |
| **温度传感器读取超时（虚拟传感器）** | `lvts_get_max_temp` 跳过故障传感器 | **有风险** | 全故障时返回无效值 |
| **LVTS 总线繁忙** | 等待 400µs 后返回 `-EBUSY` | 有限 | probe 失败，驱动不加载 |
| **LVTS 连接失败** | 返回 `-EIO`，probe 失败 | 有效 | 错误日志清晰 |
| **IRQ 请求失败（其他 SoC）** | `dev_err_probe` 返回错误 | 有效 | 不影响 MT7988 |
| **时钟使能失败** | `dev_err_probe` 返回错误 | 有效 | probe 失败 |
| **Suspend/Resume** | 仅恢复 enable 和 clock | **无效** | 硬件状态未完全恢复 |
| **Watchdog 复位 ID 超限** | 无保护，可能越位写寄存器 | **无保护** | 依赖 reset core 的调试检查 |
| **cpufreq 冷却 OPP 无效** | thermal core 跳过无效 OPP | 有效 | 内核级保护 |

---

## 6. 汇总与建议

### Critical（必须修复）

| # | 位置 | 问题 | 严重性 |
|---|---|---|---|
| H1 | `lvts_get_max_temp()` | 全传感器故障返回 `INT_MIN` 但报成功 | 可能导致 thermal 误动作 |
| H2 | `mt7988_lvts_ctrl_start()` | ERR_PTR 传递给 hwmon sysfs | 潜在内核 panic |
| H3 | `lvts_resume()` | 未重初始化硬件状态 | Suspend/Resume 后 thermal 功能异常 |
| H5 | `toprgu_reset_sw_en_unlocked()` | 无 bounds check，可能 UB | 潜在寄存器越位 |

### Recommended（建议修复）

| # | 位置 | 问题 | 优先级 |
|---|---|---|---|
| M1 | `lvts_ctrl_configure()` | 硬编码使用第一个控制器配置 | 中（当前无实际影响） |
| M2 | `lvts_golden_temp_init()` | Efuse 损坏无告警 | 低（设计如此） |
| M3 | DT `interrupts` 属性 | 声明中断但驱动未使用 | 低（仅混淆） |
| M4 | `lvts_ctrl_wait_bus_idle()` | 超时值偏短（400µs） | 低（根据实测调整） |
| M5 | DTS trip 点 | `active-hot` 与 `active-high` 区间重叠 | 低 |

### 未发现的问题类别

- **Watchdog timeout**: 上游驱动 `mtk_wdt_start/ping/set_timeout` 未修改，属于久经考验的代码。
- **Memory leak**: 所有分配使用 `devm_*` 系列，remove 时自动释放。
- **并发安全**: `lvts_ctrl_irq_handler` 在自旋锁保护下操作。Watchdog 的 `toprgu_reset_update` 在 `spin_lock_irqsave` 下。Resume 不存在并发问题（单线程 PM 序列）。
- **NULL 解引用**: 除 H2 外，其余指针使用前均有 IS_ERR 或 NULL 检查。

---

## 附: patch 时间线（帮助上下文理解）

```
v6.7-rc1 upstream:
  830-v6.7-39  remove 回调返回 void
  830-v6.7-40  温度系数可配置化
  830-v6.7-41  dt-bindings sensor 常量
  830-v6.7-42  MT7988 初始支持
  830-v6.7-43  debugfs 错误检查修复
  830-v6.7-45  suspend/resume
  830-v6.7-47  MT8192 支持
  830-v6.7-48  校准数据文档更新
v6.8-rc1 upstream:
  251-v6.8    MT7988 WDT 支持

Mediatek downstream (堆叠在 upstream 之上):
  999-2005    cpufreq cooling device
  999-2100    MT7988 LVTS 大重构 (核心)
  999-2101    MT7987 LVTS 支持
```
