# 审计报告：remoteproc 模块全函数风险审计

**日期：** 2026-07-12  
**目标路径：** `target/linux/mediatek/files-6.6/drivers/remoteproc/`  
**实际审计源：** 内核 6.6.94 上游源码（此路径在项目中没有覆盖文件，所有代码来自 `drivers/remoteproc/` 内核主线）  
**审计范围：** `mtk_scp.c` / `mtk_scp_ipi.c` / `mtk_common.h` / `include/linux/remoteproc/mtk_scp.h` / `drivers/rpmsg/mtk_rpmsg.c`

---

## 一、文件结构与概览

| 文件 | 行数 | 职责 |
|---|---|---|
| `mtk_common.h` | 141 | 平台寄存器定义、`mtk_scp`/`mtk_scp_of_data` 数据结构、共享内存对象 |
| `mtk_scp.c` | 1022 | 主驱动程序：probe/remove、固件加载（ELF 解析与校验）、复位控制、IRQ 处理、boot 时序、地址映射 |
| `mtk_scp_ipi.c` | 218 | IPI（核间中断）注册/注销/发送，SRAM 对齐拷贝 |
| `mtk_scp.h` (uapi) | 68 | 对外 API 声明、IPI ID 枚举 |
| `mtk_rpmsg.c` | 410 | rpmsg 子设备：通道管理、名称服务、端点和消息收发 |

**支持的 SoC：** MT8183 / MT8186 / MT8188 / MT8192 / MT8195  
**MT798x 支持：** 无任何 `.compatible` 条目。**本审计的关键背景：本项目使用的 MT798x SoC 不在驱动支持列表中，如果 WOCPU/SCP 硬件数据路径与此不同，驱动无法直接使用。**

---

## 二、固件加载容错（Firmware Loading Fault Tolerance）

### 2.1 加载流程

```
rproc_add() → rproc_trigger_auto_boot()
  → request_firmware_nowait(async)
    → rproc_auto_boot_callback() → rproc_boot()
      → rproc_fw_boot()
        → parse_fw()    → scp_parse_fw()  → scp_ipi_init()
        → prepare()     → (subdevs)
        → load()        → scp_load()
                          → scp->data->scp_before_load()
                          → scp_elf_load_segments()
        → start()       → scp_start()
```

### 2.2 发现的风险

#### **风险 1（高危）：`scp_elf_load_segments()` 缺少 ELF 头部合法性前置校验**

文件：`mtk_scp.c:241-295`

```c
ehdr = (struct elf32_hdr *)elf_data;
phdr = (struct elf32_phdr *)(elf_data + ehdr->e_phoff);
```

- `ehdr->e_phoff` 来自不受信任的固件镜像，未经任何边界校验。如果镜像损坏特制，`e_phoff` 可能导致 `phdr` 读取越界。
- 同样，`phdr->p_offset` / `p_filesz` / `p_memsz` 虽然后续有 `filesz > memsz` 和 `offset + filesz > fw->size` 检查，但**检查前已通过 `phdr` 指针解引用访问了这些字段**，`phdr` 本身可能是越界的。
- 虽然位于此之前的 `rproc_elf_sanity_check()` 会做基本校验，但该检查只验证 ELF 魔数和少数关键字段，不保证 `e_phoff + e_phnum * sizeof(Elf32_Phdr) <= fw->size`。
- **影响：** 恶意或损坏的固件可能导致内核 OOB 读取或崩溃。

#### **风险 2（中危）：`scp_elf_read_ipi_buf_addr()` 同样缺少 ELF 段表边界校验**

文件：`mtk_scp.c:297-321`

```c
shdr = (struct elf32_shdr *)(elf_data + ehdr->e_shoff);
shdr_strtab = shdr + ehdr->e_shstrndx;
strtab = (const char *)(elf_data + shdr_strtab->sh_offset);
```

- `e_shoff`、`e_shstrndx`、`shdr->sh_offset` 均无边界校验。任何一项指向固件数据范围之外即可导致 OOB 读。
- **影响：** 与风险 1 类似，属于固件格式校验缺失。

#### **风险 3（中危）：固件加载路径 `scp_load()` 关键步骤间无完整错误恢复**

文件：`mtk_scp.c:464-488`

```c
static int scp_load(struct rproc *rproc, const struct firmware *fw)
{
    ret = clk_prepare_enable(scp->clk);
    scp->data->scp_reset_assert(scp);      // SCP 已处于复位
    ret = scp->data->scp_before_load(scp); // TCM/缓存/CG 初始化
    if (ret < 0)
        goto leave;                        // 跳到 leave，clk_disable
    ret = scp_elf_load_segments(rproc, fw);
leave:
    clk_disable_unprepare(scp->clk);       // 只关时钟，不复位恢复
    return ret;
}
```

- 如果 `scp_before_load()` 失败（概率低，通常是寄存器写失败），SCP 处于复位+SRAM 未上电状态。`goto leave` 正确关了时钟，但**不复位释放**——此时 `scp_start()` 如果被调用（实际不会，因为 load 失败会终止 boot），硬件状态不确定。
- 实际上 remoteproc 核心在 `load` 失败后不会调用 `start`，所以这只是一个代码健壮性问题，不构成运行时缺陷。

#### **风险 4（低危）：`scp_ipi_init()` 对未设置 `ipi_buf_offset` 的新平台行为**

文件：`mtk_scp.c:126-157`

```c
ret = scp_elf_read_ipi_buf_addr(scp, fw, &offset);
if (ret) {
    offset = scp->data->ipi_buf_offset;
    if (!offset)
        return ret;  // 直接透传 -ENOENT
}
```

- 对于 MT8188/MT8192/MT8195，`of_data` 中的 `ipi_buf_offset` 字段**未初始化**（结构体初始化 C 标准保证为 0）。如果固件中也不含 `.ipi_buffer` section，`parse_fw()` 返回 `-ENOENT`，导致 `rproc_boot()` 失败。
- 实际上各 SoC 的 SCP 固件应该包含 `.ipi_buffer`，但如果固件不兼容，错误信息清晰。

#### **风险 5（低危）：`scp_ipi_send()` 中 `id <= SCP_IPI_INIT` 的检查**

文件：`mtk_scp_ipi.c:166`

```c
if (WARN_ON(id <= SCP_IPI_INIT) || WARN_ON(id >= SCP_IPI_MAX) ||
    WARN_ON(id == SCP_IPI_NS_SERVICE) || ...)
```

- `id == 0`（即 `SCP_IPI_INIT`）被禁止发送。这是合理的——`SCP_IPI_INIT` 只由 SCP 发往 AP。但需要注意，枚举定义中 `SCP_IPI_NS_SERVICE = 0xFF`，如果调用者用 u8（或 `u32` 赋 255）会命中 `WARN_ON(id == SCP_IPI_NS_SERVICE)`。虽然使用了 `WARN_ON` 不易被忽略。

---

## 三、内存映射（Memory Mapping）

### 3.1 内存区域布局

| 区域 | 映射方式 | 说明 |
|---|---|---|
| SRAM (TCM) | `devm_ioremap_resource()` | SoC 内部 SRAM，用于代码+数据 |
| L1TCM | `devm_ioremap_resource()` | **可选**，MT8192+ 独有 |
| CFG 寄存器 | `devm_platform_ioremap_resource_byname()` | SCP 控制寄存器 |
| DRAM (DMA) | `dma_alloc_coherent()` + `of_reserved_mem_device_init()` | 可选保留内存，最大 5MB |

### 3.2 发现的风险

#### **风险 6（高危）：`scp_map_memory_region()` 中 `dma_alloc_coherent()` 失败后 `dma_free_coherent(NULL)` 调用**

文件：`mtk_scp.c:737-762`

```c
ret = of_reserved_mem_device_init(scp->dev);
// 假设成功
scp->dram_size = MAX_CODE_SIZE;  // = 0x500000
scp->cpu_addr = dma_alloc_coherent(scp->dev, scp->dram_size,
                                    &scp->dma_addr, GFP_KERNEL);
if (!scp->cpu_addr)
    return -ENOMEM;    // [警告] dram_size = 0x500000, cpu_addr = NULL
```

在 `scp_probe()` 的 `release_dev_mem` 错误处理路径中调用 `scp_unmap_memory_region()`：

```c
static void scp_unmap_memory_region(struct mtk_scp *scp)
{
    if (scp->dram_size == 0)
        return;
    dma_free_coherent(scp->dev, scp->dram_size, scp->cpu_addr, scp->dma_addr);
    //                          ^^^^^^^^^^^^^^   ^^^^^^^^^^^^^^^^
    //                          0x500000         NULL → UB！
    of_reserved_mem_device_release(scp->dev);
}
```

- **`dma_free_coherent()` 传入 NULL `cpu_addr` 的行为是未定义的**（见内核 DMA API 文档）。在大多数实现上它可能返回而不做任何事，但属于潜在的 UAF 或内核崩溃点。
- **修复建议：** `dma_alloc_coherent()` 失败时应在 `scp_map_memory_region()` 内将 `dram_size` 设回 0，或在 `scp_unmap_memory_region()` 中增加 `cpu_addr` 非 NULL 检查。

#### **风险 7（低危）：`mt8183_scp_da_to_va()` 中 `da` 隐式类型转换溢出**

文件：`mtk_scp.c:550-565`

```c
static void *mt8183_scp_da_to_va(struct mtk_scp *scp, u64 da, size_t len)
{
    int offset;
    if (da < scp->sram_size) {
        offset = da;  // u64 → int 隐式转换
        ...
    }
}
```

- 如果 `da` 大于 `INT_MAX`（2^31 - 1），虽然 `da < sram_size` 已经通过上限检查（sram_size 远小于 2^31），`offset` 始终为正，实际没问题。
- **表面问题**：使用 `int` 做地址偏移不符合内核惯例（`unsigned long`），但鉴于 SRAM 大小限制，此处无实际可利用路径。

#### **风险 8（低危）：`mt8192_scp_da_to_va()` 中 `da + len` 算术回绕**

文件：`mtk_scp.c:567-594`

```c
if (da >= scp->sram_phys &&
    (da + len) <= scp->sram_phys + scp->sram_size) {
```

- 如果 `len` 接近 `U64_MAX`，`da + len` 会回绕。但调用者通常传入来自 ELF segment 解析后的 `memsz`（32 位，`u32`），要触发回绕需要 `da + (u32)~0`，这在实际系统中不可能发生。
- 同样的模式在 `l1tcm` 和 `dram` 段检查中重复。
- **风险等级：** 理论问题，实际不可达。

#### **风险 9（低危）：`scp_memcpy_aligned()` 的在 SRAM 对齐写时可能修改邻接字节**

文件：`mtk_scp_ipi.c:86-108`

```c
if (!IS_ALIGNED((unsigned long)dst, 4)) {
    ptr = (void __iomem *)ALIGN_DOWN((unsigned long)dst, 4);
    i = 4 - (dst - ptr);
    val = readl_relaxed(ptr);
    memcpy((u8 *)&val + (4 - i), src, i);
    writel_relaxed(val, ptr);  // [警告] 读取+修改+写回整个 4B 字
}
```

- 当目标地址非 4 字节对齐时，会先读取字（含目标之前的 1-3 字节），修改目标部分后写回整个字。**如果 `dst` 在 SRAM 映射边界处**，读操作可能涉及邻接的 I/O 寄存器或无效内存。
  - 在 MTK SCP 方案中，SRAM 区域是连续映射的，边界通常对齐到页，所以实际不会跨区域。
- 同样的问题在尾部对齐处理中（`readl_relaxed(dst + len - remain)`）也存在。

---

## 四、Boot 时序（Boot Timing）

### 4.1 完整 Boot 序列

```
scp_probe()
├── rproc_of_parse_firmware()       ← 从 DT 读 firmware-name，默认 "scp.img"
├── devm_rproc_alloc()              ← 设置 auto_boot = true
├── 资源映射（SRAM / L1TCM / CFG）
├── scp_clk_get()
├── scp_map_memory_region()         ← 保留内存 + DMA 分配
├── scp_ipi_register(SCP_IPI_INIT)  ← 注册 SCP 初始化完成回调
├── 初始化等待队列
├── scp_add_rpmsg_subdev()          ← 添加 rpmsg 子设备
├── request_threaded_irq()          ← 注册中断（ONESHOT 线程化 IRQ）
└── rproc_add() → 触发 auto_boot
        └── 异步加载固件 → scp_load() → scp_start()
```

### 4.2 发现的风险

#### **风险 10（中危）：`scp_start()` 中 `run->signaled` 与 `deassert` 的时序窗口**

文件：`mtk_scp.c:507-548`

```c
    run->signaled = false;

    scp->data->scp_reset_deassert(scp);  // SCP 开始执行

    ret = wait_event_interruptible_timeout(
                    run->wq,
                    run->signaled,
                    msecs_to_jiffies(2000));
```

- SCP 复位释放后可能**瞬间**完成初始化并触发 IPI 中断。IRQ 路径 `scp_ipi_handler()` → `scp_init_ipi_handler()` 设置 `scp->run.signaled = true` 然后 `wake_up_interruptible(&scp->run.wq)`。
- `wait_event_interruptible_timeout()` 宏在进入睡眠**之前**会先检查 `condition`（`run->signaled`）。所以即使 IPI 在 `deassert` 和 `wait_event_*` 之间到达，`signaled` 已为 true，`wait_event_*` 立即返回 1，**没有竞态条件**——是安全的。
- **不构成缺陷**，但值得注意其正确性依赖于 `wait_event_*` 宏的行为语义。

#### **风险 11（中危）：`scp_start()` 中超时后未确保 SCP 已停止**

文件：`mtk_scp.c:528-547`

```c
    if (ret == 0) {
        dev_err(dev, "wait SCP initialization timeout!\n");
        ret = -ETIME;
        goto stop;
    }
stop:
    scp->data->scp_reset_assert(scp);  // 超时后强行复位 SCP
    clk_disable_unprepare(scp->clk);
    return ret;
```

- 超时 2 秒后，代码将 SCP 复位（`scp_reset_assert`）。但如果 SCP 只是因为内存访问延迟慢（而非真正故障），在复位瞬间它可能正在执行关键操作（如写入闪存）。不过 SCP 是协处理器，这种场景概率低。
- 更关键的问题是：`rproc_trigger_recovery()`（看门狗触发）会调用 `scp_stop()` 再 `scp_start()` 尝试恢复。但 `mtk_scp` **没有实现 `rproc_ops->recovery`**，用的是内核默认行为。如果 SCP 启动超时，没有自动重试机制。

#### **风险 12（低危）：`scp_irq_handler()` 中 `clk_prepare_enable()` 失败导致 IRQ_NONE**

文件：`mtk_scp.c:223-239`

```c
static irqreturn_t scp_irq_handler(int irq, void *priv)
{
    int ret = clk_prepare_enable(scp->clk);
    if (ret) {
        dev_err(scp->dev, "failed to enable clocks\n");
        return IRQ_NONE;     // 告诉核心层该 IRQ 未处理
    }
    scp->data->scp_irq_handler(scp);
    clk_disable_unprepare(scp->clk);
    return IRQ_HANDLED;
}
```

- 如果时钟使能失败，返回 `IRQ_NONE`。内核 IRQ 子系统可能因此禁用该中断线（如果它是共享 IRQ 或触发率过高）。
- 实际中 SCP 的 clock 注册通常稳定，但电源管理路径在高负载下可能瞬态失败。

#### **风险 13（低危）：`scp_probe()` 的中断注册在子设备添加之后**

文件：`mtk_scp.c:895-904`

```c
scp_add_rpmsg_subdev(scp);              // 1. 添加 rpmsg 子设备

ret = devm_request_threaded_irq(...);   // 2. 注册 IRQ
if (ret) {
    ...
    goto remove_subdev;
}

ret = rproc_add(rproc);                 // 3. 触发 auto_boot（异步加载）
```

- rpmsg 子设备在第 1 步添加，IRQ 在第 2 步注册，`rproc_add()` 在第 3 步。这意味着：
  - **在 IRQ 注册之前，SCP 不可能产生中断**（因为尚未 deassert reset），所以顺序安全。
  - 当第 3 步触发 auto_boot 后，固件异步加载，然后 `scp_load()` 和 `scp_start()` 执行——此时 IRQ 已注册就绪。
- **无竞态。**

#### **风险 14（信息性）：MT798x 平台上无对应 compatible**

- 当前 `scp_ops` 只注册了 MT8183/MT8186/MT8188/MT8192/MT8195 平台数据。
- 如果 MT798x 使用不同的 SCP/WOCPU 硬件接口（不同寄存器偏移、不同复位序列、不同内存映射），需要添加新的 `mtk_scp_of_data` 实例。
- 如果 WOCPU 是**完全不同的硬件 IP**（不仅仅是 SCP 的变体），则需要独立的 remoteproc 驱动，无法重用此 `mtk_scp`。

---

## 五、IPI 通信风险（mtk_scp_ipi.c）

### 5.1 `scp_ipi_send()` 流程

```
clk_prepare_enable()
mutex_lock(send_lock)
readl_poll_timeout_atomic(host_to_scp_reg, =0)  ← 等待上次命令完成
scp_memcpy_aligned(share_buf, buf, len)          ← 拷贝数据到 SRAM
writel(len, &send_obj->len)
writel(id, &send_obj->id)
writel(int_bit, host_to_scp_reg)                  ← 触发 SCP 中断
if (wait)
    wait_event_timeout(ack_wq, ipi_id_ack[id])    ← 等待 SCP 应答
mutex_unlock(send_lock)
clk_disable_unprepare()
```

### 5.2 风险

#### **风险 15（低危）：`readl_poll_timeout_atomic` SCP_TIMEOUT_US 过长导致系统阻塞**

文件：`mtk_scp_ipi.c:18`

```c
#define SCP_TIMEOUT_US  (2000 * USEC_PER_MSEC)  // = 2 秒
```

- `readl_poll_timeout_atomic()` 忙等 2 秒（spinlock 上下文不应长时间忙等）。虽然此函数在用 `udelay` 忙等，`mtk_scp_ipi.c` 中 IPI Send 在 `mutex_lock` 下运行（可以在等），但用了 `_atomic` 变体——看调用上下文，`clk_prepare_enable()` 可能睡眠，所以**实际不在原子上下文**，但 `_atomic` 版本仍可能导致高精度忙等。
- 如果 SCP 卡死且不清理 `host_to_scp_reg`，每次 IPI Send 都会忙等 2 秒。

#### **风险 16（低危）：`scp_ipi_unregister()` 不保证正在进行的 IPI handler 已完成**

```c
void scp_ipi_unregister(struct mtk_scp *scp, u32 id)
{
    scp_ipi_lock(scp, id);
    scp->ipi_desc[id].handler = NULL;
    scp->ipi_desc[id].priv = NULL;
    scp_ipi_unlock(scp, id);
}
```

- 如果在某个 IPI handler 正在执行（持有该 id 的锁）时调用 `scp_ipi_unregister()`，调用者会阻塞直到 handler 返回。**行为正确**——锁保护做到了互斥。
- 但如果在 `scp_ipi_unregister()` 刚释放锁之后，新的 IRQ 到达，此时 handler 为 NULL，`scp_ipi_handler()` 会打印错误并返回（见 `mtk_scp.c:108-111`）。不能阻止攻击或拒绝服务，但日志会被污染。

---

## 六、恢复与故障处理

### 6.1 看门狗路径

- `scp_wdt_handler()` → `rproc_report_crash(rproc, RPROC_WATCHDOG)` → `rproc_trigger_recovery()`
- **内核默认恢复行为：** `rproc_trigger_recovery()` 会尝试停止 remoteproc 并重新 boot。
- **但 mtk_scp 未提供 `rproc_ops->recovery` 方法**，只能走内核默认逻辑：异步工作队列→ 调用 `scp_stop()` → 调用 `scp_start()`。
- **风险：** `scp_stop()` → `scp_start()` 序列可能受 SRAM 内容残留影响（SRAM 断电后重上电，数据未清除干净）。`scp_before_load()` 会重新初始化 TCM 和 cache，所以风险较小。

### 6.2 `scp_remove()` 路径

```c
static void scp_remove(struct platform_device *pdev)
{
    rproc_del(scp->rproc);           // 停止 + 删除
    scp_remove_rpmsg_subdev(scp);    // 销毁 rpmsg 子设备
    scp_ipi_unregister(scp, SCP_IPI_INIT);
    scp_unmap_memory_region(scp);    // 释放 DMA 内存
    // 互斥体销毁，资源释放
}
```

- 调用顺序合理：先停用 remoteproc（停止 SCP），再销毁依赖 SCP 的子设备，最后回收资源。
- 但注意 `rproc_del()` 内部会同步等待 auto-boot 的固件加载完成（如果仍在进行），之后才执行 stop。

---

## 七、风险评估总结

| 风险编号 | 严重程度 | 分类 | 描述 |
|---|---|---|---|
| **#6** | **高危** | 内存映射 | `dma_alloc_coherent()` 失败后 `dram_size=0x500000` 残留，导致 `dma_free_coherent(NULL)` — 未定义行为 |
| **#1** | **高危** | 固件加载 | `scp_elf_load_segments()` ELF program header 地址未经边界校验，损坏固件可导致 OOB 读 |
| **#2** | **中危** | 固件加载 | `scp_elf_read_ipi_buf_addr()` ELF section header 地址未经边界校验 |
| **#10** | **中危** | Boot 时序 | `scp_start()` 中虽然是安全的，但理解其时序保证（依赖 `wait_event_*` 宏语义）对后续维护关键 |
| **#11** | **中危** | Boot 时序 | SCP 启动超时 2 秒后直接复位，无自动重试，无降级方案 |
| **#13** | **低危** | IRQ 时序 | 中断注册在 `rproc_add` 之前完成，实际安全的，但无明显保护措施 |
| **#15** | **低危** | IPI | `readl_poll_timeout_atomic` 2 秒忙等，SCP 异常时阻塞整个 IPI 路径 |
| **#3** | **低危** | 固件加载 | `scp_load()` 中 `scp_before_load()` 失败后 SCP 保持在复位状态 |
| **#4** | **低危** | 固件加载 | 无 `.ipi_buffer` 段的固件 + `ipi_buf_offset=0` 时初版失败路径清晰 |
| **#9** | **低危** | 内存映射 | `scp_memcpy_aligned()` 对齐写时 RMW 可能触及邻接区域 |
| **#14** | **信息** | 兼容性 | 驱动不支持 MT798x/WOCPU，需要新平台数据或新驱动 |

---

## 八、关于本项目使用的建议

1. **`target/linux/mediatek/files-6.6/drivers/remoteproc/` 目录不存在**：本项目没有在 `files-6.6` 下添加任何 remoteproc 覆盖文件，SCP 驱动完全来自内核主线。如果 MT798x 的 WOCPU 需要额外的配置/补丁，应在此路径添加 DTS 绑定或驱动补丁。

2. **MT798x 平台数据缺失**：若 MT798x WOCPU 硬件与 MT8192 SCP 兼容或接近，需要添加：
   ```c
   static const struct mtk_scp_of_data mt798x_of_data = { ... };
   { .compatible = "mediatek,mt798x-scp", .data = &mt798x_of_data },
   ```
   并在 DTS 中使用 `"mediatek,mt798x-scp"` 绑定。

3. **建议上游修复 #6**：在 `scp_map_memory_region()` 失败路径中将 `dram_size` 赋值后移：
   ```c
   scp->cpu_addr = dma_alloc_coherent(...);
   if (!scp->cpu_addr)
       return -ENOMEM;
   scp->dram_size = MAX_CODE_SIZE;  // 移到成功后
   ```

4. **建议上游修复 #1 和 #2**：在解引用 ELF header 指针前增加：
   ```c
   if (ehdr->e_phoff + ehdr->e_phnum * sizeof(Elf32_Phdr) > fw->size)
       return -EINVAL;
   ```
   同理校验 section header 表。

---

## 九、操作记录

- **审计方式：** 只读代码审核
- **修改的文件：** 无（审计不涉及修改）
- **审计基础：** Linux 6.6.94 内核源码（`/tmp/openwrt-build-0621/build_dir/target-aarch64_generic+cortex-a73_musl/linux-mediatek_filogic_a73/linux-6.6.94/drivers/remoteproc/` + `drivers/rpmsg/mtk_rpmsg.c`）
- **项目目标目录状态：** `target/linux/mediatek/files-6.6/drivers/remoteproc/` 在项目中不存在；本项目无任何 remoteproc 覆盖文件。
