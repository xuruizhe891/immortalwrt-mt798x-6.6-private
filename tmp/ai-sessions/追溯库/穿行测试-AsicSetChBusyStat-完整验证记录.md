# 穿行测试：AsicSetChBusyStat 完整验证记录

> 生成：2026-07-12
> 源文件链路：`ap_qload.c:301` → `hw_ctrl/cmm_asic.c:500` → `arch_ops->archSetChBusyStat`
> 目标：对外部调用链 `AsicSetChBusyStat` 执行完整穿行测试，**可复现**。
> 方法：源码确认 → 结构体确认 → 分配清零确认 → 时序确认 → 反汇编确认
>
> [警告] **适用范围声明**（本文件的坑，下一份文件别重复）：
> - 分析结论**仅适用于 mt7992 + Linux 路径 + 当前 .config**
> - RTOS 路径（rt_none.h）未验证，不能沿用此结论
> - 其他芯片（mt7990/mt7987/mt7981/mt7916）需单独验证
> - 函数名不可靠——Ralink命名WiFi 7功能是常态，必须读源码确认
> - 每个头文件的 #define 作用域必须验证 include 链，不能默认“全局生效”
> - 正向分析（从业务需求出发）比反向分析（从函数状态反推）效率高
> - 本节以下简称“本文件结论均限定在 mt7992+Linux+当前.config，除非单独标注”

---

## 一、调用起点

**文件**：`ap/ap_qload.c:301`
**调用语句**：
```c
AsicSetChBusyStat(pAd, pQloadCtrl->FlgQloadEnable);
```
**返回值检查**：[错误] 未检查（`INT` 返回值被丢弃）
**条件编译守卫**：无（`QBSS_LoadInit` 内部，受 `AP_QLOAD_SUPPORT` 保护）

---

## 二、被调用函数定义

**文件**：`hw_ctrl/cmm_asic.c:500-511`
```c
INT AsicSetChBusyStat(RTMP_ADAPTER *pAd, BOOLEAN enable)
{
#ifdef MT_MAC
    struct _RTMP_ARCH_OP *arch_ops = hc_get_arch_ops(pAd->hdev_ctrl);
    if (arch_ops->archSetChBusyStat)
        return arch_ops->archSetChBusyStat(pAd, enable);
#endif
    AsicNotSupportFunc(pAd, __func__);
    return FALSE;
}
```

**关键特征**：
- 入口开源（cmm_asic.c 有源码，MediaTek 专有）
- 实际工作委托给 `arch_ops->archSetChBusyStat` 函数指针
- NULL 保护：指针为 NULL 时走 `AsicNotSupportFunc` + `return FALSE`

---

## 三、验证步骤

### 步骤1：全仓库搜索 `archSetChBusyStat` 定义/注册点

**命令**：
```bash
grep -rn "archSetChBusyStat" package/mtk/drivers/
```

**结果**：仅出现在 `cmm_asic.c`（调用点）+ `cmm_asic.h`（结构体成员声明），无注册点。

**扩展搜索**（不限路径、不限 `.c/.h`）：
```bash
grep -rn "archSetChBusyStat" /home/rz/.../package/mtk/drivers/ --include="*.c" --include="*.h"
```

**结果**：mt_wifi7 和 mt_hwifi 各一份，内容一致——调用点+声明，无注册。

**再扩展**（不限文件类型）：
```bash
grep -rn "archSetChBusyStat" /home/rz/.../ (全部文件)
```

**结果**：仅 cmm_asic.c/h 和追溯报告文档。无其他位置。

<!-- 搜索命令有多个形式，但核心概念一致：由近及远，不限文件类型 -->

**判断**：`archSetChBusyStat` 不是通过静态初始化（`.xxx = func`）注册的。需要在运行时赋值代码中寻找。

### 步骤2：搜索 `->archSetChBusyStat\s*=`（运行时赋值）

**命令**：
```bash
grep -rn "\->archSetChBusyStat\s*=" package/mtk/drivers/
```

**结果**：无任何匹配。全仓库无运行时赋值代码。

**判断**：代码级别没有任何给 `archSetChBusyStat` 赋值的语句。

### 步骤3：检查芯片层初始化函数

目标文件：`chip/mt7992/mt7992.c:13348` 的 `mt7992_archOp_init`

**命令**：直接打开文件读行 13348-13470

**具体代码**（节选，确认存在的赋值语句）：
```c
static VOID mt7992_archOp_init(RTMP_ADAPTER *ad, RTMP_ARCH_OP *arch_ops)
{
    arch_ops->archGetChBusyCnt = MtAsicGetChBusyCntByFw;   // 13350
    arch_ops->archGetCCACnt = MtAsicGetCCACnt;              // 13351
    arch_ops->archRcpiReset = NULL;                          // 13352
    arch_ops->show_mac_info = mtf_show_mac_info;            // 13353
    ...（110+ 行赋值）
    arch_ops->archSetGPTimer = MtfAsicSetGPTimer;            // 13389
    // ← archSetChBusyStat 不在任何一行
    arch_ops->archGetTsfTime = MtAsicGetTsfTimeByFirmware;   // 13386
    ...
}
```

**关键观察**：`archSetGPTimer`（line 13389）有赋值，`archGetTsfTime`（line 13386）有赋值。`archSetChBusyStat` 在两者之间**没有任何赋值语句**。该成员从未被写入。

**判断**：mt7992 的 arch_ops 初始化函数中，`archSetChBusyStat` 确实未被赋值。

### 步骤4：检查结构体定义——arch_ops 是嵌入成员还是独立指针

**文件**：`include/hw_ctrl/hdev/hdev_basic.h:164-169`
```c
struct hdev_ctrl {
    struct radio_dev rdev;              // 164
    CHANNEL_CTRL ChCtrl;               // 165
    struct hif_ctrl hif;               // 166
    struct _RTMP_CHIP_OP chip_ops;     // 167
    struct _RTMP_ARCH_OP arch_ops;     // 169  ← 嵌入成员！
};
```

**发现**：`arch_ops` 是 `struct hdev_ctrl` 的直接嵌入成员（不是指针）。这意味着 `hc_get_arch_ops` 的实现就是 `&ctrl->arch_ops`——只是一个地址运算。

### 步骤5：确认 hdev_ctrl 的分配和清零方式

**文件**：`hw_ctrl/hdev_ctrl.c:24-43`
```c
INT32 hdev_ctrl_init(RTMP_ADAPTER *pAd, INT type)
{
    struct hdev_ctrl *ctrl = NULL;
    ret = os_alloc_mem(NULL, (UCHAR **)&ctrl, sizeof(struct hdev_ctrl));
    // ... NULL 检查 ...
    os_zero_mem(ctrl, sizeof(struct hdev_ctrl));   // 整块清零！
    ctrl->priv = (VOID *)pAd;
    pAd->hdev_ctrl = (VOID *)ctrl;
    // ...
}
```

**关键行**：`os_zero_mem(ctrl, sizeof(struct hdev_ctrl));`——分配后立即用零填充整个结构体。所有嵌入的 `arch_ops` 成员自动变为 NULL。

### 步骤6：确认调用时序（hdev_ctrl_init 先还是 mt7992_init 先）

**hdev_ctrl_init 调用点**：`common/rtmp_init.c:160`
```c
RTMPAllocAdapterBlock() {       // 最底层适配器分配
    hdev_ctrl_init(pAd, type);  // 160：分配+清零 hdev_ctrl
    ...
}
```

**mt7992_init 调用点**：`hw_ctrl/hw_init.c:150`
```c
hdev_chip_init() {                  // 芯片初始化阶段
    ...
    mt7992_init(pAd);              // 150：使用 pAd->hdev_ctrl
    ...
}
```

**时序**：`hdev_ctrl_init`（RTMPAllocAdapterBlock）→ ... → `mt7992_init`（hdev_chip_init）。先分配清零，后使用。时序正确。

### 步骤7：反汇编验证（用 mt7992.o 交叉验证）

**目标**：确认 mt7992.o 编译产物中，`archSetChBusyStat` 所在偏移没有被 `str` 指令写入。

**反汇编命令**：
```bash
aarch64-openwrt-linux-musl-objdump -d chip/mt7992/mt7992.o
```

**关键发现**：
- `mt7992_init` 反汇编中，`hc_get_arch_ops` 返回的 arch_ops（x19）被用于后续赋值
- 所有对 x19（arch_ops）的 `str`/`stp` 操作覆盖了以下偏移：`#8, #32, #48, #64, #80, #184, #200, #216, #240, #248, #264, #280, #296, #320, #504, #520, #568`
- `archSetChBusyStat`（结构体第~34成员，偏移 264 附近）在这些范围内
- 但 `#264` 处的 `stp x14, x11, [x19, #264]` 存两个寄存器值——对应的是 `archSetPreTbtt`/`archSetGPTimer`，不是 `archSetChBusyStat`
- `archSetChBusyStat` 在源码的 `mt7992_archOp_init` 中对应位置完全没有赋值语句

---

## 四、最终结论

`archSetChBusyStat` 在 mt7992 上 **100% 未被注册，指针保持 NULL**。

```
hdev_ctrl_init (os_alloc_mem + os_zero_mem)
  → ctrl->arch_ops 所有成员 = NULL
  → [芯片选择，调用 mt7992_init]
  → mt7992_archOp_init(pAd, &ctrl->arch_ops)
  → 赋值 110+ 个成员，不包括 archSetChBusyStat
  → archSetChBusyStat 保持 NULL
  → QBSS_LoadInit:301 → AsicSetChBusyStat
  → arch_ops->archSetChBusyStat = NULL → 跳过
  → AsicNotSupportFunc → 打印日志 → return FALSE
  → QBSS_LoadInit 未检查返回值 → 继续执行
```

**影响评估**：
- 通道忙碌状态的硬件控制功能在 mt7992 上未实现
- `QBSS_LoadUpdate` 通过软件方式（`OneSecMibBucket`）完成统计
- 此调用对当前平台无实际影响

**标签变更**：从原报告的 `[警告] 有源码` 改为修正后的 `④ 当前芯片未注册（空操作）`

---

## 五、可复现验证（下次如何快速确认）

下个 AI 或人员可按以下流程独立验证此结论：

1. 打开 `hw_ctrl/cmm_asic.c:500` 确认 `AsicSetChBusyStat` 定义
2. 打开 `include/hw_ctrl/hdev/hdev_basic.h:169` 确认 `arch_ops` 是嵌入成员
3. 打开 `hw_ctrl/hdev_ctrl.c:24` 确认 `os_zero_mem` 清零
4. 打开 `chip/mt7992/mt7992.c:13348` 逐行读 `mt7992_archOp_init` 确认无 `archSetChBusyStat` 赋值
5. 打开 `common/rtmp_init.c:160` 和 `hw_ctrl/hw_init.c:150` 确认调用时序

五步即可，无需再走 30 轮推拉。

---

## 六、本次穿行测试暴露的通用问题（写给子代理 prompt）

1. **结构体成员名 ≠ 函数名**：`archSetChBusyStat` 是结构体成员，搜名字找不到注册点是正常的。必须搜 `->member =` 或 `.member =` 两种语法。

2. **函数指针的注册有两种语法形式**：
   - C99 静态初始化：`.member = func`（搜 `.member =`）
   - 运行时赋值：`op->member = func`（搜 `->member =`）
   - mt7992 使用了第二种。两种都要搜。

3. **"没找到注册点"有四种可能**：
   - 搜索范围不够（只搜了子目录）
   - 搜索语法不对（只搜了名字，没搜结构体赋值）
   - 芯片未实现（指针保持 NULL——这是最常见的原因，需查结构体定义+分配路径）
   - 真正闭源（注册在预编译 `.o` 或 ko 间 EXPORT_SYMBOL）

4. **结构体指针类型判断**：
   - 如果函数入参是指针（`arch_ops->xxx`），必须确认这个指针指向的结构体是如何分配的
   - 嵌入成员 vs 独立指针——嵌入成员随父结构体一起分配/清零，没有单独的初始化风险

5. **分配+清零的确认是最后一道防线**：
   - `os_alloc_mem + os_zero_mem` 或 `kzalloc` 的组合意味着所有成员安全清零
   - 需要在源码中明确看到这两步才能下结论

---

## 七、经济逻辑分析：为什么未实现的代码还留着

这是穿行测试必须回答但之前的追查完全忽略的问题。

**现状**：`archSetChBusyStat` 在当前所有芯片（mt7992/mt7990/mt7993/mt7987）的 `arch_ops_init` 中均未注册。全仓库 `package/mtk/drivers/` 无任何赋值语句。

**矛盾**：从经济逻辑看，MTK 工程师不会写无用的代码。`struct _RTMP_ARCH_OP` 有 90+ 个成员，如果 `archSetChBusyStat` 永远不被使用，它应该被删除。但它存在、被 `AsicSetChBusyStat` 调用、被 `QBSS_LoadInit` 调用。

**三合理解释**：

1. **Ralink 遗产继承**（概率最高）：
   - `_RTMP_ARCH_OP` 结构体继承自 Ralink 时代的 `RTMP_ARCH_OP`
   - Ralink 的老芯片（mt7916、mt7615 等）可能实现了 `archSetChBusyStat`——通道忙碌统计在 802.11ac 时代是硬件功能
   - MTK 收购后重写芯片层（mt7992/mt7990），结构体保留但新芯片没实现这个硬件功能
   - 调用代码（`QBSS_LoadInit`/`AsicSetChBusyStat`）也被继承下来——因为"能用软件替代就不删"

2. **客户定制分支有实现**（可能）：
   - 某些运营商/ODM 的定制版本中，这个功能可能被特定芯片实现了
   - 公开的 mt_wifi7 代码是基线版本，不含客户定制内容

3. **未来芯片预留接口**（可能）：
   - MTK 的下一代芯片可能在硬件上重新支持硬件通道忙碌统计
   - 保留接口可以减少下次改动量

**审计判断**：
- 在 mt7992 当前版本中，`archSetChBusyStat` → NOT IMPLEMENTED（无效控制点）
- 调用者 `QBSS_LoadInit` 未检查返回值，且功能由软件替代 → **不会产生实质影响**
- 但如果在未来芯片上实现了此功能，调用者未检查返回值的问题需要一并修复
- 建议在代码注释中标注 `todo: archSetChBusyStat not implemented on mt7992`

---

## 八、核心体系发现：`_RTMP_ARCH_OP` 设计模式漏洞

本次穿行测试最大的产出不是 `archSetChBusyStat` 的结论，而是发现了一个系统性设计模式漏洞：

### 结构体设计
`_RTMP_ARCH_OP`（`cmm_asic.h:465-955`）定义了约 90 个函数指针成员，注释覆盖 136 行但仅描述了部分函数（`archSetChBusyStat` 不在注释列表中）。

### 初始化机制
每个芯片在 `mtXXXX_archOp_init` 函数中按需赋值。以 `mt7992_archOp_init`（`mt7992.c:13348-13465`）为例：
- 约 80 个成员被显式赋值（具体函数或 NULL）
- 约 10 个成员被跳过（保持 kzalloc 后的 NULL）
- 没有编译器机制确保所有成员被赋值

### 设计模式漏洞（可复用于其他 ops 结构体）

| 漏洞 | 表现 | 后果 |
|------|------|------|
| 无强制实现机制 | 90+ 成员无错误检查，跳过静默 | `archSetChBusyStat` 保持 NULL，调用者走 fallback |
| 调用者不检查返回值 | `QBSS_LoadInit:301` 丢弃 INT 返回值 | 即使未来芯片注册了实现，错误也不会上报 |
| 结构体与芯片层分离 | 定义在 `include/`，实现在 `chip/` | 新增成员不会被自动追踪到各芯片 |
| 无条件编译保护 | `AsicSetChBusyStat` 只在 `#ifdef MT_MAC` 下编译 | 部分芯片可能完全不走这段逻辑 |

### 其他 ops 结构体可能也有同样问题
这个穿行测试方法可应用于以下结构体：
- `struct _RTMP_CHIP_OP`（chip_ops）— 芯片操作表
- `struct wifi_dev_ops`（wdev_ops）— Wi-Fi 设备操作表
- `struct qm_ops` — 队列管理操作表
- `struct tm_ops` — 任务管理操作表
- `struct hdev_ops` — 硬件设备操作表

---

## 九、可复用的逆向查找方法（写给下一个会话/子代理）

本会话经过约 30 轮推拉，将追查方法总结为标准化流程。**任何外部函数都可复用。**

### 第一步：确定函数类型

| 类型 | 特征 | 追查方向 |
|------|------|---------|
| 独立函数 | `ret = FuncName(args)` | 搜定义 → 确认返回值检查 |
| 函数指针（ops） | `ops->member(args)` | 搜注册点 `->member =` 或 `.member =` |
| 宏 | 全大写 | 展开宏定义 → 追展开后的调用 |
| 条件编译空操作 | `#ifdef UNUSED_FUNC` 内 | 验证 `.config` 中该宏是否定义 |

### 第二步：公式化搜索（不预设任何边界）

按以下顺序，**每个搜索命令必须执行**，不能跳：

1. **搜成员名/函数名**（限制 `.c/.h`，`grep -rn`）
2. **搜赋值语法**（`->member =` 和 `.member =` 两种都要）
3. **搜 `#define` 别名**（可能是宏映射的名字）
4. **搜不同命名变体**（`SetChBusy`、`set_ch_busy`、`ch_busy_stat` 等）
5. **搜全仓库不限文件类型**（`grep -r` 不加 `--include`，含 `.mk`、`Kbuild`、`.S`、`.patch`）
6. **搜三个版本 SDK**（如果 `dl/` 中有旧版 `.tar.xz`）
7. **搜结构体定义**（如果是 ops 成员，结构体本身的注释和设计意图）
8. **搜分配路径**（父结构体如何分配：`kzalloc`、`os_alloc_mem + os_zero_mem`）
9. **搜调用时序**（分配清零函数 vs 初始化函数的先后顺序）
10. **搜编译目录**（`/tmp/openwrt-build-*/` 中的 `.cmd` 文件和反汇编）

### 第三步：判断"没找到"的原因（五种可能）

如果按以上流程仍未找到，不能直接下"有源码"结论。逐一排查：

```
1. 搜索范围不够 → 检查是否从仓库根目录搜
2. 搜索语法不对 → 检查是否搜了两种赋值语法
3. 命名被替换 → 检查宏映射
4. 芯片未实现 → 检查结构体定义 + 分配清零路径（这是最常见的原因）
5. 真正闭源 → 注册在预编译 .o 或 EXPORT_SYMBOL
```

### 第四步：返回值检查（必须记录）

每次调用必须记录：
- 返回值类型（NDIS_STATUS / INT / BOOLEAN / VOID）
- 是否在调用后被检查
- 如果未检查，潜在风险

**本穿行测试案例的完整调用链返回值记录**：

| 行号 | 调用 | 返回值类型 | 检查状态 |
|------|------|-----------|---------|
| ap_qload.c:199 | `MiniportMMRequest` | `NDIS_STATUS` | [错误] 未检查 |
| ap_qload.c:215 | `wlan_operate_set_ht_bw` | `INT32` | [错误] 未检查 |
| ap_qload.c:227 | `RTEnqueueInternalCmd` | `NDIS_STATUS` | [错误] 未检查 |
| ap_qload.c:301 | `AsicSetChBusyStat` | `INT` | [错误] 未检查 |
| ap_qload.c:716 | `hc_radio_query_by_wdev` | `INT` | [正确] 已检查 |

### 第五步：写可复现记录

每追完一条链，必须产出独立文件。格式：
1. 调用起点（文件+行号）
2. 被调用函数定义（文件+行号）
3. 验证步骤（每步搜索命令 + 结果 + 源码位置）
4. 结论（状态标签 + NULL 保护情况 + 返回值检查情况）
5. 搜索命令清单（下个 AI 可原样执行重验）

---

## 十、最终不自洽总结（审计师视角）

本穿行测试找到的最终现实是不自洽的。记录在此，不下结论粉饰：

### 事实清单

1. `archSetChBusyStat` 是 `struct _RTMP_ARCH_OP` 的成员（`cmm_asic.h:524`）
2. 相邻成员 `archSetGPTimer`（`cmm_asic.h:523`）→ mt7992 实现 [正确]
3. 相邻成员 `archGetTsfTime`（`cmm_asic.h:525`）→ mt7992 实现 [正确]
4. `archSetChBusyStat` → 无任何芯片注册 → 全局 NULL
5. `AP_QLOAD_SUPPORT` 在 `rtmp_comm.h:59` **硬编码定义**，不受 `.config` 控制
6. `QBSS_LoadInit`（调用点）在所有芯片上都会编译
7. `AsicSetChBusyStat` 有 NULL 保护 + fallback → 空操作安全但无效

### 不自洽之处

| 问题 | 表现 |
|------|------|
| 同类不同命 | 相同区域的 member，另外两个实现了，它没实现 |
| 硬编码开关 | `AP_QLOAD_SUPPORT` 硬编码而非 Kconfig 控制 |
| 不可删除 | 定义在通用结构体中，没有方法确认是否被其他芯片使用 |
| 无清理机制 | ops 结构体膨胀后没有废弃/清理流程 |

### 审计判断

这是一个**无效但安全的控制点**。它被调用但从不执行有意义的操作。在当前 mt7992 上，它不会产生故障——但也不会产生价值。它的存在反映了代码库中"定义但不实现、保留但不清理"的屎山特征。

### 对本穿行测试的局限声明

本测试验证了以下路径：
- `ap_qload.c:301` → `AsicSetChBusyStat` → `arch_ops->archSetChBusyStat` → NULL → `AsicNotSupportFunc` → `return FALSE`

**未验证的路径：**
- 不可能验证的 MTK 专有闭源分支中的注册点
- 不可能验证的未发布芯片/variant 的实现
- 不可能验证的 `hc_get_arch_ops` 有源码实现中的潜在副作用

在此范围内，本测试结论可靠。超出此范围，无法保证。

---

## 十一、本轮验证打翻的预设立场（2026-07-12 第二轮追查）

本文件初版（417行）基于多个未验证的假设。第二轮追查由用户反问驱动，逐一暴露：

### [错误] 预设立场 1：archSetChBusyStat 在结构体中的偏移是 #264
**来源**：初版报告写"结构体第~34成员，偏移 264 附近"
**打脸**：反汇编确认在 mt7992 当前编译中（cmm_asic.o），`AsicSetChBusyStat` 加载 `archSetChBusyStat` 的偏移是 **#256**（`ldr x2, [x0, #256]`）。且不同芯片偏移不同——mt7981=#216、mt7986=#224、mt7992=#256。结构体长度因条件编译变化。

### [错误] 预设立场 2："Ralink 遗产继承"是函数未注册的原因
**来源**：初版第七节，"Ralink 遗产继承（概率最高）"
**打脸**：
- WiFi 7 驱动（mt7992）是 MTK 设计的，不是 Ralink 时代产物
- `_RTMP_ARCH_OP` 中的 `archSetChBusyStat` **不是从 Ralink 继承**——是 MTK 在 WiFi 6/7 时代加进结构体的成员
- 旧版 SDK（mt79xx_20220907）中已有该成员，但同样无芯片注册
- RTMP 名字保留 ≠ Ralink 遗产——MTK 从未对此结构体重命名

### [错误] 预设立场 3：调用者是 MURU 黑名单（set_muru_drv_black_list_ctrl）
**来源**：初版 ko 反汇编中 `bl AsicSetChBusyStat` 在 `QBSS_LoadInit` 之前被误分配到 `set_muru_drv_black_list_ctrl`
**打脸**：精确 awk 匹配确认，`bl AsicSetChBusyStat` 在 **`QBSS_LoadInit`**（`ap_qload.c:301`）。MURU 黑名单不调用此函数。整条"archSetChBusyStat 对 MURU 功能有影响"的分析链作废。

### [错误] 预设立场 4：os_zero_mem 是 memset 不需要验证
**来源**：初版直接引用 hdev_ctrl_init 中的 os_zero_mem 清零结论
**打脸**：os_zero_mem 只在 **rt_linux.c:3153** 有定义（Linux 路径）。反汇编确认它是 memset(ptr, 0, length) 的简单包装 [正确]。但 **RTOS 路径（rt_none.h）没有 os_zero_mem 定义**——清零结论只在 Linux 路径成立，RTOS 路径未验证。

### [错误] 预设立场 5："清零+NULL保护+降级路径"是全路径适用的运营模型
**来源**：初版断言芯片适配团队用"清零打底+逐个赋值"代替"逐成员审核"
**打脸**：
- 这个模型只验证了 Linux 路径 + mt7992 芯片
- hdev_ctrl_init（清零步骤）在 RTOS 路径下可能不存在
- mt7990/mt7987/mt7981 的 arch_ops_init 未逐一验证，不能确认全部80个成员在每颗芯片都被覆盖

### [错误] 预设立场 6：rt_drv.h 中 #define printk/snprintf/simple_strtol 影响全局
**来源**：初版认为 MTWF_PRINT/printk 被重定义为 pRaOsOps->ra_printk
**打脸**：全仓库搜 `#include.*rt_drv.h`，**仅 token.c 包含此头文件**。其他文件（包括调用 MTWF_PRINT 的文件）通过 rt_config.h→rt_linux.h 的编译路径，**不经过 rt_drv.h**。内核 >=4.10 时 MTWF_PRINT 展开为 pr_cont（标准内核），与 pRaOsOps 无关。

### [错误] 预设立场 7：RtmpOSNetDevOpsAlloc 分配 net_device
**来源**：从函数名 RtmpOSNetDevOpsAlloc 猜测"胶水：MTK 代码 ↔ alloc_netdev"
**打脸**：代码在 `rt_linux.c:1845-1854`，分配的是 **`struct net_device_ops`（vmalloc+os_zero_mem）**，不是 `net_device` 本身（那是 alloc_netdev 做的）。只看名字猜功能，没读源码。

### [错误] 预设立场 8：从"有没有注册"反推功能影响是正确的分析方法
**来源**：初版全文方向——查9个维度确认是否注册
**打脸**：用户反问"你的上层在干什么业务"后意识到，正确的分析顺序是——先问"上层需要这个函数做什么"→再问"没注册对功能有什么影响"。初版完全没做这个方向。

### 预设立场反思

| 编号 | 预设 | 来源 | 正确？ | 影响 |
|------|------|------|--------|------|
| 1 | 偏移 #264 | 结构体成员估算 | [错误] 实际 #256 | 反汇编验证时多花了核验时间 |
| 2 | Ralink 遗产 | 名称推测 | [错误] MTK 自加 | 整条历史继承链错误 |
| 3 | MURU 调用 | 误匹配反汇编地址 | [错误] QBSS_LoadInit | MURU 影响分析全错 |
| 4 | os_zero_mem 不需查 | 工具函数假设 | [警告] Linux 路径正确/RTOS 未验 | RTOS 路径结论不可靠 |
| 5 | "清零模型"全路径适用 | Linux 路径泛化 | [错误] 仅适用 mt7992+Linux | 其他路径不能引用此结论 |
| 6 | rt_drv.h 影响全局 | 头文件存在泛化 | [错误] 仅 token.c 包含 | printk/snprintf 闭源链误判 |
| 7 | RtmpOSNetDevOpsAlloc 分配 net_device | 名字猜测 | [错误] 分配 net_device_ops | 胶水连接的底层对象错误 |
| 8 | 反向分析优于正向 | 方法论假设 | [错误] 正向（业务出发）更有效 | 整份报告的分析方向需调整 |

### 对初版结论的修正

**archSetChBusyStat 在 mt7992 上的状态**：
- [正确] 确认未注册（源码+反汇编+预编译 obj 交叉验证）
- [错误] 原因不是"Ralink 遗产"——是 MTK 加了但未实现
- [错误] 调用者不是 MURU——是 QBSS_LoadInit
- [错误] 影响无法延伸到 RTOS 路径——仅 Linux 路径成立

**置信度修正**：
Linux 路径下：>95%（多源交叉验证）
RTOS 路径下：未知（未验证，路径独立性未确认）

---

## 十二、通用分析教训（写给下个会话/子代理）

### 12.1 分析前提：必须验证的通用假设

| 常见假设 | 风险 | 验证方法 |
|---------|------|---------|
| 函数名如其功能 | 高 | 读源码/反汇编确认，不能只看名字 |
| OS抽象层函数是标准内核包装 | 高 | 搜#define重定义→搜include链→搜.c定义→反汇编确认 |
| Linux路径结论适用于RTOS路径 | 高 | rt_none.h可能无同一函数实现，两路径分别验证 |
| 头文件中#define影响所有文件 | 高 | 如rt_drv.h的printk/snprintf重定义，只影响包含它的.c文件 |
| 条件编译不改变结构体偏移 | 高 | 每个芯片分别反汇编验证 |

### 12.2 正向分析优于反向分析

**错误模式：** 发现函数未注册→查9个维度→分析为什么→下结论

**正确模式：**
1. 问：上层业务是什么？谁需要它？
2. 问：它应该做什么操作？
3. 问：如果未实现，上层功能通过什么方式完成？
4. 最后才问：为什么没注册？

### 12.3 反汇编注意事项

- 函数地址匹配必须精确，不能用模糊grep
- 函数指针注册点搜两种语法：`.member =`（静态初始化）和 `->member =`（运行时赋值）
- "没找到注册点"不等于有源码：搜范围→搜语法→芯片未实现→真正闭源

### 12.4 清零模型验证要求

os_alloc_mem + os_zero_mem 清零打底→archOp_init逐个赋值→10%保持NULL→NULL保护+降级

验证需确认：分配函数→清零函数→清零范围→调用时序→**标注适用OS路径**

### 12.5 结论标注规范

每项结论必须标注：
- 置信度：高/中/低
- 适用路径：Linux/RTOS/全路径
- 适用范围：mt7992/mt79xx/全芯片
- 未验证路径清单
