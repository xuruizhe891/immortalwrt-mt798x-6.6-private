# 追溯报告：mtk remoteproc 入口函数调用链

**日期：** 2026-07-12  
**任务类型：** 入口函数调用链追溯（逐行 + 全分支）  
**源码来源：** 内核 6.6.94 上游源码  
**实际路径：** `build_dir/.../linux-6.6.94/drivers/remoteproc/`  
**项目目标路径状态：** `target/linux/mediatek/files-6.6/drivers/remoteproc/` 在项目中**不存在**，本项目无任何 remoteproc 覆盖文件。  
**内核配置：** `CONFIG_REMOTEPROC=y`，`CONFIG_MTK_SCP` 未设置（MT798x 无 SCP 驱动支持）

---

## 目录

1. [入口总览](#1-入口总览)
2. [模块入口：module_platform_driver](#2-模块入口module_platform_driver)
3. [scp_probe() 完整调用链](#3-scp_probe-完整调用链)
4. [rproc_add → auto_boot 调用链](#4-rproc_add--auto_boot-调用链)
5. [rproc_ops 函数指针表](#5-rproc_ops-函数指针表)
6. [mtk_scp_of_data 函数指针表](#6-mtk_scp_of_data-函数指针表)
7. [条件编译分支清单](#7-条件编译分支清单)
8. [边界状态追踪](#8-边界状态追踪)
9. [外部依赖模块清单](#9-外部依赖模块清单)
10. [有条件声明无定义的函数](#10-有条件声明无定义的函数)
11. [锁/内存/循环行号记录](#11-锁内存循环行号记录)

---

## 1. 入口总览

### 全局入口点

```
module_platform_driver(mtk_scp_driver)
  └── mtk_scp.c:1019
```

展开为 Linux 内核宏：
```c
module_init(__initcall_mtk_scp_driver)
module_exit(__exitcall_mtk_scp_driver)
```

### platform_driver 结构体

**文件：** `mtk_scp.c:1010-1017`

```c
static struct platform_driver mtk_scp_driver = {
    .probe      = scp_probe,       // line 822
    .remove_new = scp_remove,      // line 924
    .driver = {
        .name          = "mtk-scp",
        .of_match_table = mtk_scp_of_match,  // line 1000
    },
};
```

### of_match_table → compatible 表

**文件：** `mtk_scp.c:1000-1007`

| compatible | of_data | 行号 |
|---|---|---|
| `mediatek,mt8183-scp` | `&mt8183_of_data` | 1001 |
| `mediatek,mt8186-scp` | `&mt8186_of_data` | 1002 |
| `mediatek,mt8188-scp` | `&mt8188_of_data` | 1003 |
| `mediatek,mt8192-scp` | `&mt8192_of_data` | 1004 |
| `mediatek,mt8195-scp` | `&mt8195_of_data` | 1005 |
| `{}` (sentinel) | | 1006 |

**关键发现：MT798x 系列无任何 compatible 条目。** 本项目使用的 MT798x SoC 不在驱动支持列表中。

---

## 2. 模块入口：module_platform_driver

### 2.1 宏展开

`module_platform_driver(mtk_scp_driver)` (mtk_scp.c:1019)

展开为：
```c
static int __init mtk_scp_driver_init(void)
{
    return platform_driver_register(&mtk_scp_driver);
}
module_init(mtk_scp_driver_init);

static void __exit mtk_scp_driver_exit(void)
{
    platform_driver_unregister(&mtk_scp_driver);
}
module_exit(mtk_scp_driver_exit);
```

### 2.2 匹配与 probe 触发

`platform_driver_register()` → 内核驱动核心将 `mtk_scp_driver` 注册到 platform bus。当 DeviceTree 中有节点 compatible 匹配 `mtk_scp_of_match[]` 中的条目时，内核调用 `scp_probe()`。

**触发先决条件：** DTS 节点必须有 `compatible = "mediatek,mt8192-scp"` 等值之一。

---

## 3. scp_probe() 完整调用链

**文件：** `mtk_scp.c:822-922`

```
scp_probe(struct platform_device *pdev)
├── [832] rproc_of_parse_firmware(dev, 0, &fw_name)
│   └── 外部依赖：remoteproc_internal.h:59 → remoteproc_core.c
│   └── 如果 DT 有 firmware-name 属性则使用，否则默认 "scp.img"
│   └── 错误路径：ret < 0 && ret != -EINVAL → 直接 return ret
├── [836] devm_rproc_alloc(dev, np->name, &scp_ops, fw_name, sizeof(*scp))
│   └── 外部依赖：remoteproc.h:669-671 → remoteproc_core.c
│   └── 功能：分配 struct rproc + 内嵌 struct mtk_scp (priv)
│   └── 设置 auto_boot = true (rproc 核心行为)
│   └── 注册 devm 清理回调 → 触发自动释放
│   └── 失败路径：!rproc → return dev_err_probe(dev, -ENOMEM, ...)
├── [840] scp = rproc->priv                 ← 获取私有数据指针
├── [841] scp->rproc = rproc                ← 反向链接
├── [842] scp->dev = dev
├── [843] scp->data = of_device_get_match_data(dev)
│   └── 外部依赖：of_device.h → of_device_get_match_data()
│   └── 返回 mt8183/8186/8188/8192/8195_of_data 之一
│   └── 若无匹配 → 返回 NULL → 后续 scp->data->xxx 崩溃
├── [844] platform_set_drvdata(pdev, scp)   ← 设备驱动数据绑定
│
├── [846-866] SRAM 内存资源映射
│   ├── [846] platform_get_resource_byname(pdev, IORESOURCE_MEM, "sram")
│   │       └── 错误：PTR_ERR(scp->sram_base)
│   ├── [847] devm_ioremap_resource(dev, res)
│   │       └── 失败路径：IS_ERR → return dev_err_probe(...)
│   ├── [852] scp->sram_size = resource_size(res)
│   ├── [853] scp->sram_phys = res->start
│   │
│   ├── [856-866] L1TCM (可选)
│   │   ├── [856] platform_get_resource_byname(pdev, IORESOURCE_MEM, "l1tcm")
│   │   ├── [857] devm_ioremap_resource(dev, res)
│   │   ├── [858-862] 失败路径判断：
│   │   │   ├── IS_ERR → ret = PTR_ERR(...)
│   │   │   ├── ret != -EINVAL → return dev_err_probe(...)  ← 真正的错误
│   │   │   └── ret == -EINVAL → 忽略（l1tcm 可选）
│   │   └── [863-865] 成功时 → l1tcm_size/l1tcm_phys 赋值
│   │
│   └── [868] devm_platform_ioremap_resource_byname(pdev, "cfg")
│           └── 失败路径：IS_ERR → return dev_err_probe(...)
│
├── [873] scp->data->scp_clk_get(scp)       ← 函数指针调用
│   ├── mt8183: mt8183_scp_clk_get() → devm_clk_get(dev, "main") [323-335]
│   ├── mt8186: mt8195_scp_clk_get() → scp->clk = NULL [342-347]
│   ├── mt8188: mt8195_scp_clk_get() → scp->clk = NULL [342-347]
│   ├── mt8192: mt8192_scp_clk_get() → = mt8183_scp_clk_get() [337-340]
│   └── mt8195: mt8195_scp_clk_get() → scp->clk = NULL [342-347]
│   └── 失败路径: ret != 0 → return ret
│
├── [877] scp_map_memory_region(scp)        [737-762]
│   ├── [741] of_reserved_mem_device_init(scp->dev)
│   │   ├── ret == -ENODEV → dev_info("skipping...") → return 0  ← 可选
│   │   ├── ret != 0 → return -ENOMEM
│   │   └── ret == 0 → 继续
│   ├── [755] scp->dram_size = MAX_CODE_SIZE (0x500000)
│   ├── [756] dma_alloc_coherent(scp->dev, dram_size, &dma_addr, GFP_KERNEL)
│   │   └── 失败路径: !cpu_addr → return -ENOMEM
│   │       [警告] 注意：失败时 dram_size 未清 0 → 后续 scp_unmap() 中
│   │          dma_free_coherent(NULL) 是 UB (见风险 #6)
│   └── return 0
│
├── [881-883] mutex 初始化
│   ├── [881] mutex_init(&scp->send_lock)
│   └── [882-883] for 循环 → mutex_init(&scp->ipi_desc[i].lock) (0 到 SCP_IPI_MAX-1)
│
├── [886] scp_ipi_register(scp, SCP_IPI_INIT, scp_init_ipi_handler, scp)
│   └── mtk_scp_ipi.c:32-49
│   └── 注册 SCP 初始化完成回调 (scp_init_ipi_handler, line 75-85)
│   └── 失败路径: ret != 0 → goto release_dev_mem
│
├── [892] init_waitqueue_head(&scp->run.wq)
├── [893] init_waitqueue_head(&scp->ack_wq)
│
├── [895] scp_add_rpmsg_subdev(scp)         [804-811]
│   ├── [807] mtk_rpmsg_create_rproc_subdev(to_platform_device(scp->dev),
│   │                                        &mtk_scp_rpmsg_info)
│   │   └── mtk_rpmsg.c:377-398
│   │   └── 分配 mtk_rpmsg_rproc_subdev（包含 subdev.prepare/stop/unprepare）
│   │   └── 设置 subdev.prepare = mtk_rpmsg_prepare [309-327]
│   │   └── 设置 subdev.stop    = mtk_rpmsg_stop [339-375]
│   │   └── 设置 subdev.unprepare = mtk_rpmsg_unprepare [329-337]
│   │   └── 失败: 返回 NULL
│   └── [809-810] 成功时 → rproc_add_subdev(scp->rproc, scp->rpmsg_subdev)
│
├── [897-899] devm_request_threaded_irq(...) ← 注册中断
│   ├── irq = platform_get_irq(pdev, 0)
│   ├── handler = NULL (threaded only)
│   ├── thread_fn = scp_irq_handler [223-239]
│   ├── IRQF_ONESHOT
│   │   └── scp_irq_handler() [223-239]:
│   │       ├── clk_prepare_enable(scp->clk)     ← 失败 → return IRQ_NONE
│   │       └── scp->data->scp_irq_handler(scp)  ← 函数指针
│   │           ├── mt8183: mt8183_scp_irq_handler [187-200]
│   │           │   ├── 读 MT8183_SCP_TO_HOST
│   │           │   ├── IPC_INT_BIT → scp_ipi_handler [87-120]
│   │           │   └── WDT_INT_BIT → scp_wdt_handler [69-73]
│   │           └── mt8192: mt8192_scp_irq_handler [202-221]
│   │               ├── 读 MT8192_SCP2APMCU_IPC_SET
│   │               ├── IPC_INT_BIT → scp_ipi_handler [87-120]
│   │               └── else → scp_wdt_handler [69-73]
│   └── 失败路径: ret != 0 → goto remove_subdev
│
└── [906] rproc_add(rproc)                   ← 触发 auto_boot
    └── 外部依赖：remoteproc.h:664 → remoteproc_core.c
    └── 成功 → return 0
    └── 失败 → goto remove_subdev
```

### scp_probe() 错误路径

**统一标签出口：**
- `remove_subdev:` (line 912-913): `scp_remove_rpmsg_subdev()` + `scp_ipi_unregister(SCP_IPI_INIT)`
- `release_dev_mem:` (line 915-919): `scp_unmap_memory_region()` + 销毁所有 mutex
- 最终 `return ret`

```
┌───────────────────────────────────────────────────────────────┐
│ scp_probe() 成功路径                                          │
│                                                               │
│ return 0 (line 910)                                           │
│   → scp_ipi_register(SCP_IPI_INIT) [886]                     │
│   → init_waitqueue_head ×2 [892-893]                         │
│   → scp_add_rpmsg_subdev() [895]                              │
│   → devm_request_threaded_irq() [897]                         │
│   → rproc_add() [906]                                         │
│                                                               │
│ 错误路径（从后往前 unwind）：                                   │
│   remove_subdev: → scp_remove_rpmsg_subdev                    │
│                 → scp_ipi_unregister(SCP_IPI_INIT)            │
│   release_dev_mem: → scp_unmap_memory_region                  │
│                    → mutex_destroy × (SCP_IPI_MAX + 1)         │
└───────────────────────────────────────────────────────────────┘
```

---

## 4. rproc_add → auto_boot 调用链

**remoteproc 核心（外部依赖，源码在 remoteproc_core.c）：**

```
rproc_add(rproc)
└── rproc_trigger_auto_boot(rproc)
    └── request_firmware_nowait(THIS_MODULE, FW_ACTION_UEVENT,
                                 rproc->firmware, &rproc->dev,
                                 GFP_KERNEL, rproc, rproc_auto_boot_callback)
        └── rproc_auto_boot_callback(const struct firmware *fw, void *context)
            └── rproc_boot(rproc)
                └── rproc_fw_boot(rproc, fw)
                    │
                    ├── [1] rproc->ops->sanity_check(rproc, fw)
                    │   └── scp_ops.sanity_check = rproc_elf_sanity_check
                    │   └── 外部依赖：remoteproc_elf_helpers.c
                    │
                    ├── [2] rproc->ops->parse_fw(rproc, fw)
                    │   └── scp_parse_fw() [mtk_scp.c:490-504]
                    │       ├── clk_prepare_enable(scp->clk)
                    │       │   └── 失败：return ret
                    │       └── scp_ipi_init(scp, fw) [126-157]
                    │           ├── scp_elf_read_ipi_buf_addr(scp, fw, &offset)
                    │           │   │  [297-321] — 在 ELF 中找到 .ipi_buffer section
                    │           │   │  失败 return -ENOENT
                    │           │   └── ret != 0 → 回退到 scp->data->ipi_buf_offset
                    │           ├── buf_sz = sizeof(recv_buf + send_buf) [142]
                    │           ├── sram_size < buf_sz + offset → -EOVERFLOW [144-147]
                    │           └── recv_buf/send_buf 赋值 [149-152]
                    │           └── memset_io 清零 [153-154]
                    │       └── clk_disable_unprepare(scp->clk)
                    │
                    ├── [3] rproc->ops->load(rproc, fw)
                    │   └── scp_load() [mtk_scp.c:464-488]
                    │       ├── clk_prepare_enable(scp->clk)
                    │       │   └── 失败：return ret
                    │       ├── scp->data->scp_reset_assert(scp)  ← SoC 专用复位断言
                    │       │   ├── mt8183: 写 MT8183_SW_RSTN & ~BIT(0) [159-166]
                    │       │   └── mt8192: 写 1 到 CORE0_SW_RSTN_SET [177-180]
                    │       ├── scp->data->scp_before_load(scp)  ← SoC 专用加载前准备
                    │       │   ├── mt8183 [349-374]: 清中断/时钟/TCM/SRAM上电/缓存
                    │       │   ├── mt8186 [394-421]: mt8183 + L1_SRAM_PD_P1/P2
                    │       │   ├── mt8192 [423-441]: SPM/SRAM上电/MPU
                    │       │   ├── mt8188: = mt8192
                    │       │   └── mt8195 [443-462]: mt8192 + 保留 RSI bits
                    │       │   └── 失败 → goto leave
                    │       ├── scp_elf_load_segments(rproc, fw) [241-295]
                    │       │   ├── 遍历 ELF phdr: PT_LOAD 段
                    │       │   ├── 校验 filesz > memsz [268-273]
                    │       │   ├── 校验 offset + filesz > fw->size [275-280]
                    │       │   ├── rproc_da_to_va(rproc, da, memsz) → ptr [283]
                    │       │   │   → scp_da_to_va() → scp->data->scp_da_to_va()
                    │       │   └── scp_memcpy_aligned(ptr, elf_data + offset, filesz) [291]
                    │       └── leave: clk_disable_unprepare [484-485]
                    │
                    ├── [4] rproc->ops->start(rproc)
                    │   └── scp_start() [mtk_scp.c:507-548]
                    │       ├── clk_prepare_enable(scp->clk)
                    │       │   └── 失败：return ret
                    │       ├── run->signaled = false [520]
                    │       ├── scp->data->scp_reset_deassert(scp)  ← SCP 开始执行
                    │       │   ├── mt8183: 写 MT8183_SW_RSTN | BIT(0) [168-175]
                    │       │   └── mt8192: 写 1 到 CORE0_SW_RSTN_CLR [182-185]
                    │       ├── wait_event_interruptible_timeout(run->wq,
                    │       │       run->signaled, msecs_to_jiffies(2000))
                    │       │   ├── ret == 0 (超时 2s) → -ETIME → goto stop
                    │       │   ├── ret == -ERESTARTSYS (信号中断) → goto stop
                    │       │   └── ret > 0 (正常收到 SCP_INIT IPI) → 继续
                    │       ├── clk_disable_unprepare(scp->clk) [539]
                    │       └── return 0 [542]
                    │
                    │   stop: (错误路径) [544-547]
                    │       ├── scp->data->scp_reset_assert(scp)   ← 强行复位
                    │       ├── clk_disable_unprepare(scp->clk)
                    │       └── return ret
                    │
                    └── [5] rproc->ops->prepare (未实现)
                    └── [6] 子设备 subdev.prepare (rpmsg)
                        └── mtk_rpmsg_prepare() [mtk_rpmsg.c:309-327]
                            └── 若 info->ns_ipi_id >= 0:
                                └── __mtk_create_ept() → 注册 NS 服务通道
                                    └── info->register_ipi → scp_register_ipi [774-780]
                                        → scp_ipi_register() [mtk_scp_ipi.c:32-49]
```

---

## 5. rproc_ops 函数指针表

**文件：** `mtk_scp.c:654-661`

| ops 成员 | 赋值 | 实现函数 | 函数行号 |
|---|---|---|---|
| `.start` | `scp_start` | `scp_start()` | 507-548 |
| `.stop` | `scp_stop` | `scp_stop()` | 636-652 |
| `.load` | `scp_load` | `scp_load()` | 464-488 |
| `.da_to_va` | `scp_da_to_va` | `scp_da_to_va()` | 596-601 |
| `.parse_fw` | `scp_parse_fw` | `scp_parse_fw()` | 490-504 |
| `.sanity_check` | `rproc_elf_sanity_check` | **外部** (remoteproc_elf_helpers) | N/A |

**未实现的 ops（kernel rproc_ops 声明但未赋值 = NULL）：**
- `.prepare` — 未提供
- `.unprepare` — 未提供
- `.attach` — 未提供
- `.detach` — 未提供
- `.kick` — 未提供
- `.handle_rsc` — 未提供
- `.find_loaded_rsc_table` — 未提供
- `.get_loaded_rsc_table` — 未提供
- `.get_boot_addr` — 未提供
- `.panic` — 未提供
- `.coredump` — 未提供

---

## 6. mtk_scp_of_data 函数指针表

**文件：** `mtk_scp.c:938-998`

函数指针在 `struct mtk_scp_of_data` (mtk_common.h:79-92) 中定义。

| 字段 | mt8183 | mt8186 | mt8188 | mt8192 | mt8195 |
|---|---|---|---|---|---|
| `.scp_clk_get` | `mt8183_scp_clk_get` [323] | `mt8195_scp_clk_get` [342] | `mt8195_scp_clk_get` [342] | `mt8192_scp_clk_get` [337] | `mt8195_scp_clk_get` [342] |
| `.scp_before_load` | `mt8183_scp_before_load` [349] | `mt8186_scp_before_load` [394] | `mt8192_scp_before_load` [423] | `mt8192_scp_before_load` [423] | `mt8195_scp_before_load` [443] |
| `.scp_irq_handler` | `mt8183_scp_irq_handler` [187] | `mt8183_scp_irq_handler` [187] | `mt8192_scp_irq_handler` [202] | `mt8192_scp_irq_handler` [202] | `mt8192_scp_irq_handler` [202] |
| `.scp_reset_assert` | `mt8183_scp_reset_assert` [159] | `mt8183_scp_reset_assert` [159] | `mt8192_scp_reset_assert` [177] | `mt8192_scp_reset_assert` [177] | `mt8192_scp_reset_assert` [177] |
| `.scp_reset_deassert` | `mt8183_scp_reset_deassert` [168] | `mt8183_scp_reset_deassert` [168] | `mt8192_scp_reset_deassert` [182] | `mt8192_scp_reset_deassert` [182] | `mt8192_scp_reset_deassert` [182] |
| `.scp_stop` | `mt8183_scp_stop` [603] | `mt8183_scp_stop` [603] | `mt8192_scp_stop` [609] | `mt8192_scp_stop` [609] | `mt8195_scp_stop` [622] |
| `.scp_da_to_va` | `mt8183_scp_da_to_va` [550] | `mt8183_scp_da_to_va` [550] | `mt8192_scp_da_to_va` [567] | `mt8192_scp_da_to_va` [567] | `mt8192_scp_da_to_va` [567] |
| `.host_to_scp_reg` | `MT8183_HOST_TO_SCP (0x28)` | `MT8183_HOST_TO_SCP` | `MT8192_GIPC_IN_SET (0x4098)` | `MT8192_GIPC_IN_SET` | `MT8192_GIPC_IN_SET` |
| `.host_to_scp_int_bit` | `MT8183_HOST_IPC_INT_BIT (BIT(0))` | `MT8183_HOST_IPC_INT_BIT` | `MT8192_HOST_IPC_INT_BIT (BIT(0))` | `MT8192_HOST_IPC_INT_BIT` | `MT8192_HOST_IPC_INT_BIT` |
| `.ipi_buf_offset` | `0x7bdb0` | `0x3bdb0` | 0 (未初始化) | 0 (未初始化) | 0 (未初始化) |

### 函数指针注册位置

**rproc_ops:** `mtk_scp.c:654-661` — 静态赋值，编译时固定  
**mtk_scp_of_data:** `mtk_scp.c:938-998` — 静态赋值，由 `of_device_id.data` 索引  
**mtk_rpmsg_info:** `mtk_scp.c:797-802` — 静态赋值  

### 函数指针调用位置

| 函数指针 | 调用位置（文件:行号） |
|---|---|
| `rproc_ops.start` | remoteproc_core.c (内核核心) |
| `rproc_ops.stop` | remoteproc_core.c |
| `rproc_ops.load` | remoteproc_core.c |
| `rproc_ops.da_to_va` | rproc_da_to_va() (remoteproc_core.c) |
| `rproc_ops.parse_fw` | remoteproc_core.c |
| `rproc_ops.sanity_check` | remoteproc_core.c |
| `scp->data->scp_clk_get` | `mtk_scp.c:873` |
| `scp->data->scp_reset_assert` | `mtk_scp.c:477, 647` |
| `scp->data->scp_reset_deassert` | `mtk_scp.c:522` |
| `scp->data->scp_before_load` | `mtk_scp.c:479` |
| `scp->data->scp_irq_handler` | `mtk_scp.c:234` |
| `scp->data->scp_stop` | `mtk_scp.c:648` |
| `scp->data->scp_da_to_va` | `mtk_scp.c:600` |
| `info->register_ipi` | `mtk_rpmsg.c:108` |
| `info->unregister_ipi` | `mtk_rpmsg.c:134` |
| `info->send_ipi` | `mtk_rpmsg.c:143, 156` |

---

## 7. 条件编译分支清单

本驱动源文件中**没有发现任何 #ifdef / #if 条件编译宏**。整个驱动在 `CONFIG_REMOTEPROC=y` 下内建编译（未设置 `CONFIG_REMOTEPROC_CDEV`），所有代码路径均可达。

**注意：** 引用的内核核心头文件 `include/linux/remoteproc.h` 和 `remoteproc_internal.h` 包含少量条件编译：
- `remoteproc_internal.h:79-100` — `#ifdef CONFIG_REMOTEPROC_CDEV`，控制 cdev init/exit/add/remove
- `include/linux/remoteproc.h` — 包含 `#ifdef CONFIG_REMOTEPROC_CDEV` 条件声明
- 但这些不在本驱动源文件范围内，不影响驱动自身编译路径

---

## 8. 边界状态追踪

### 8.1 正常启动路径（无错误）

```
module_init → platform_drv_reg → of_match → scp_probe()
  → 资源映射成功 → scp_clk_get 成功 → scp_map_memory 成功
  → IPI 注册成功 → rpmsg_subdev 创建成功 → IRQ 注册成功
  → rproc_add 成功
    → request_firmware_nowait → rproc_auto_boot_callback
      → sanity_check OK → parse_fw OK → load OK
        → start: SCP 启动 → IPI 到达 → signaled = true
          → clk_disable → return 0
```

### 8.2 各失败边界

| 失败点 | 行号 | 错误码 | 影响 |
|---|---|---|---|
| `rproc_of_parse_firmware` ret < -EINVAL | 833-834 | 原错误透传 | probe 失败 |
| `devm_rproc_alloc` 失败 | 837-838 | -ENOMEM | probe 失败 |
| SRAM `devm_ioremap_resource` 失败 | 848-850 | PTR_ERR | probe 失败 |
| L1TCM 真正的错误（非 -EINVAL） | 860-861 | PTR_ERR | probe 失败 |
| CFG `ioremap` 失败 | 869-871 | PTR_ERR | probe 失败 |
| `scp_clk_get` 失败 | 874 | 原错误透传 | probe 失败 |
| `scp_map_memory_region` -ENODEV | 744 | 0 (跳过) | 继续，dram_size=0 |
| `scp_map_memory_region` 其他失败 | 751 | -ENOMEM | probe 失败 |
| `dma_alloc_coherent` 失败 | 758-759 | -ENOMEM | probe 失败，[警告] dram_size 残留 |
| `scp_ipi_register` 失败 | 887-889 | 原错误 | goto release_dev_mem |
| IRQ 注册失败 | 901-903 | 原错误 | goto remove_subdev |
| `rproc_add` 失败 | 907-908 | 原错误 | goto remove_subdev |

### 8.3 Boot 时序边界

| 阶段 | 行为 | 超时/失败处理 |
|---|---|---|
| `scp_load` → `scp_reset_assert` | SCP 置位复位 | 无超时，写寄存器即时 |
| `scp_load` → `scp_before_load` | SRAM 上电 + 缓存配置 | 写寄存器，失败 goto leave → 关时钟 |
| `scp_load` → `scp_elf_load_segments` | 固件段拷贝到 SRAM | ELF 校验失败 → goto leave |
| `scp_start` → `scp_reset_deassert` | SCP 释放复位 | 无超时 |
| `scp_start` → `wait_event` | 等待 SCP_INIT IPI | **2秒超时** → goto stop → 断言复位 + 关时钟 |
| `scp_start` → `-ERESTARTSYS` | 被信号中断 | goto stop → 断言复位 + 关时钟 |

---

## 9. 外部依赖模块清单

| 模块/接口 | 文件 | 角色 |
|---|---|---|
| **remoteproc 核心框架** | `drivers/remoteproc/remoteproc_core.c` | rproc 分配/添加/boot/释放 |
| **rproc_elf_helpers** | `drivers/remoteproc/remoteproc_elf_helpers.c` | ELF 固件合法性初检 |
| **platform_device 框架** | `drivers/base/platform.c` | 驱动注册/匹配/probe |
| **clock 框架** | `drivers/clk/` | `devm_clk_get`, `clk_prepare_enable`, `clk_disable_unprepare` |
| **DMA API** | `kernel/dma/` | `dma_alloc_coherent`, `dma_free_coherent` |
| **of_reserved_mem** | `drivers/of/of_reserved_mem.c` | `of_reserved_mem_device_init/release` |
| **IRQ 子系统** | `kernel/irq/` | `devm_request_threaded_irq` |
| **firmware 框架** | `drivers/base/firmware_loader/` | `request_firmware_nowait` |
| **IO 内存访问** | `arch/arm64/include/asm/io.h` | `readl/writel`, `readl_relaxed/writel_relaxed`, `memcpy_fromio`, `memset_io`, `__iowrite32_copy` |
| **iopoll** | `include/linux/iopoll.h` | `readl_poll_timeout_atomic` |
| **rpmsg 框架** | `drivers/rpmsg/rpmsg_core.c` / `rpmsg_internal.h` | `rpmsg_register_device` |
| **DTS 解析** | `drivers/of/` | `of_device_get_match_data`, `of_parse_phandle`, `platform_get_resource_byname` |
| **devm (managed resources)** | `drivers/base/devres.c` | `devm_ioremap_resource`, `devm_clk_get`, `devm_rproc_alloc` |
| **wait_queue** | `include/linux/wait.h` | `wait_event_interruptible_timeout`, `init_waitqueue_head`, `wake_up_interruptible`, `wake_up` |

---

## 10. 有条件声明无定义的函数

以下函数在头文件中声明（或前向声明），但本驱动范围内无定义——它们由外部模块提供：

| 函数名 | 声明位置 | 定义位置 |
|---|---|---|
| `rproc_of_parse_firmware` | `remoteproc_internal.h:59` | `remoteproc_core.c` |
| `devm_rproc_alloc` | `remoteproc.h:669` | `remoteproc_core.c` |
| `rproc_add` | `remoteproc.h:664` | `remoteproc_core.c` |
| `rproc_del` | `remoteproc.h:665` | `remoteproc_core.c` |
| `rproc_report_crash` | `remoteproc.h` | `remoteproc_core.c` |
| `rproc_da_to_va` | `remoteproc.h` | `remoteproc_core.c` |
| `rproc_add_subdev` | `remoteproc.h` | `remoteproc_core.c` |
| `rproc_remove_subdev` | `remoteproc.h` | `remoteproc_core.c` |
| `rproc_elf_sanity_check` | `remoteproc.h` | `remoteproc_elf_helpers.c` |
| `mtk_rpmsg_create_rproc_subdev` | `mtk_rpmsg.c:377` | `mtk_rpmsg.c:377`（同一文件） |
| `mtk_rpmsg_destroy_rproc_subdev` | `mtk_rpmsg.c:401` | `mtk_rpmsg.c:401` |
| `rpmsg_register_device` | `rpmsg_internal.h` | `rpmsg_core.c` |
| `rpmsg_unregister_device` | `rpmsg_internal.h` | `rpmsg_core.c` |
| `devm_request_threaded_irq` | `linux/interrupt.h` | `kernel/irq/manage.c` |
| `platform_get_irq` | `linux/platform_device.h` | `drivers/base/platform.c` |
| `of_reserved_mem_device_init` | `linux/of_reserved_mem.h` | `drivers/of/of_reserved_mem.c` |
| `of_device_get_match_data` | `linux/of_device.h` | `drivers/of/device.c` |

---

## 11. 锁/内存/循环行号记录

### 11.1 锁

| 锁对象 | 类型 | 初始化位置 | 获取位置 | 释放位置 | 保护内容 |
|---|---|---|---|---|---|
| `scp->send_lock` | `struct mutex` | `mtk_scp.c:881` | `mtk_scp_ipi.c:177` | `mtk_scp_ipi.c:210` | IPI 发送序列化 |
| `scp->ipi_desc[i].lock` | `struct mutex` | `mtk_scp.c:883` (循环) | `mtk_scp_ipi.c:123` | `mtk_scp_ipi.c:139` | IPI handler 注册/注销/调用 |
| `mtk_subdev->channels_lock` | `struct mutex` | `mtk_rpmsg.c:395` | `mtk_rpmsg.c:232,262,356` | `mtk_rpmsg.c:247,264,374` | rpmsg 通道列表 |

### 11.2 内存分配

| 分配 | 类型 | 位置 | 释放位置 | 说明 |
|---|---|---|---|---|
| `devm_rproc_alloc` | devm 管理 | `mtk_scp.c:836` | 自动 (devm) | rproc 本体 + mtk_scp 内嵌 |
| `dma_alloc_coherent` | DMA | `mtk_scp.c:756` | `scp_unmap_memory_region:769` | DRAM，大小 0x500000 |
| `kzalloc(mtk_rpmsg_rproc_subdev)` | slab | `mtk_rpmsg.c:383` | `mtk_rpmsg_destroy:405` | rpmsg 子设备 |
| `kzalloc(mtk_rpmsg_endpoint)` | slab | `mtk_rpmsg.c:94` | `__mtk_ept_release:69` | rpmsg 端点 |
| `kzalloc(mtk_rpmsg_device)` | slab | `mtk_rpmsg.c:204` | `mtk_rpmsg_release_device:171` | rpmsg 设备 |
| `kzalloc(mtk_rpmsg_channel_info)` | slab | `mtk_rpmsg.c:255` | `mtk_rpmsg_stop:372` | rpmsg 通道 |

### 11.3 循环

| 循环 | 位置 | 迭代范围 | 用途 |
|---|---|---|---|
| `scp_elf_load_segments` for | `mtk_scp.c:253` | `i = 0; i < ehdr->e_phnum; i++, phdr++` | 遍历 ELF program header 加载段 |
| `scp_elf_read_ipi_buf_addr` for | `mtk_scp.c:312` | `i = 0; i < ehdr->e_shnum; i++, shdr++` | 遍历 ELF section header 找 .ipi_buffer |
| `scp_sram_power_on` for | `mtk_common.h:380` | `i = 31; i >= 0; i--` | 逐 bit 打开 SRAM 电源 |
| `scp_sram_power_off` for | `mtk_common.h:390` | `i = 0; i < 32; i++` | 逐 bit 关闭 SRAM 电源 |
| probe: mutex_init 循环 | `mtk_scp.c:882` | `i = 0; i < SCP_IPI_MAX; i++` | 初始化所有 IPI desc 锁 |
| error path: mutex_destroy 循环 | `mtk_scp.c:917` | `i = 0; i < SCP_IPI_MAX; i++` | 销毁所有 IPI desc 锁 |
| remove: mutex_destroy 循环 | `mtk_scp.c:933` | `i = 0; i < SCP_IPI_MAX; i++` | 销毁所有 IPI desc 锁 |
| rpmsg channel 遍历 | `mtk_rpmsg.c:233` | list_for_each_entry | 注册所有待注册通道 |
| rpmsg channel 遍历+释放 | `mtk_rpmsg.c:357,369` | list_for_each_entry + _safe | 反注册+释放所有通道 |

---

## 附录 A：关键数据结构定义

### `struct mtk_scp` (mtk_common.h:94-122)

```c
struct mtk_scp {
    struct device *dev;              // 内核设备
    struct rproc *rproc;             // 反向链接 rproc
    struct clk *clk;                 // SCP 时钟（可为 NULL）
    void __iomem *reg_base;          // CFG 寄存器基址
    void __iomem *sram_base;         // SRAM (TCM) 基址
    size_t sram_size;                // SRAM 大小
    phys_addr_t sram_phys;           // SRAM 物理地址
    void __iomem *l1tcm_base;        // L1TCM 基址（可选）
    size_t l1tcm_size;
    phys_addr_t l1tcm_phys;
    const struct mtk_scp_of_data *data;  // SoC 平台数据
    struct mtk_share_obj __iomem *recv_buf;  // IPI 接收缓冲（SRAM）
    struct mtk_share_obj __iomem *send_buf;  // IPI 发送缓冲（SRAM）
    struct scp_run run;              // SCP 启动状态
    struct mutex send_lock;          // IPI 发送锁
    struct scp_ipi_desc ipi_desc[SCP_IPI_MAX];  // IPI handler 表
    bool ipi_id_ack[SCP_IPI_MAX];    // IPI 应答位图
    wait_queue_head_t ack_wq;        // IPI 应答等待队列
    void *cpu_addr;                  // DRAM (DMA coherent) 虚拟地址
    dma_addr_t dma_addr;             // DRAM (DMA coherent) 总线地址
    size_t dram_size;                // DRAM 大小
    struct rproc_subdev *rpmsg_subdev;  // rpmsg 子设备
};
```

### `struct mtk_scp_of_data` (mtk_common.h:79-92)

```c
struct mtk_scp_of_data {
    int (*scp_clk_get)(struct mtk_scp *scp);
    int (*scp_before_load)(struct mtk_scp *scp);
    void (*scp_irq_handler)(struct mtk_scp *scp);
    void (*scp_reset_assert)(struct mtk_scp *scp);
    void (*scp_reset_deassert)(struct mtk_scp *scp);
    void (*scp_stop)(struct mtk_scp *scp);
    void *(*scp_da_to_va)(struct mtk_scp *scp, u64 da, size_t len);
    u32 host_to_scp_reg;         // AP→SCP 中断触发寄存器偏移
    u32 host_to_scp_int_bit;     // AP→SCP 中断位
    size_t ipi_buf_offset;       // IPI buffer 在 SRAM 中的偏移
};
```

### `struct mtk_rpmsg_info` (mtk_scp.c:797-802)

```c
static struct mtk_rpmsg_info mtk_scp_rpmsg_info = {
    .send_ipi      = scp_send_ipi,         // → scp_ipi_send()
    .register_ipi  = scp_register_ipi,     // → scp_ipi_register()
    .unregister_ipi = scp_unregister_ipi,  // → scp_ipi_unregister()
    .ns_ipi_id     = SCP_IPI_NS_SERVICE,   // 0xFF
};
```

---

## 附录 B：完整调用链图形

```
module_platform_driver(mtk_scp_driver)               [mtk_scp.c:1019]
  └─ platform_driver_register()
       └─ (DTS 匹配) → scp_probe()                  [mtk_scp.c:822]
            ├─ rproc_of_parse_firmware()             [832]
            ├─ devm_rproc_alloc(&scp_ops)           [836]
            ├─ of_device_get_match_data()            [843]
            ├─ devm_ioremap_resource("sram")         [847]
            ├─ devm_ioremap_resource("l1tcm") (opt)  [857]
            ├─ devm_platform_ioremap("cfg")          [868]
            ├─ scp->data->scp_clk_get()              [873]
            ├─ scp_map_memory_region()               [877]
            │    ├─ of_reserved_mem_device_init()    [741]
            │    └─ dma_alloc_coherent()             [756]
            ├─ mutex_init × (SCP_IPI_MAX + 1)        [881-883]
            ├─ scp_ipi_register(SCP_IPI_INIT)        [886]
            │    └─ mtk_scp_ipi.c                    [32]
            ├─ init_waitqueue_head ×2                [892-893]
            ├─ scp_add_rpmsg_subdev()                [895]
            │    └─ mtk_rpmsg_create_rproc_subdev()  [mtk_rpmsg.c:377]
            │         └─ rproc_add_subdev()           [mtk_scp.c:810]
            ├─ devm_request_threaded_irq(scp_irq_handler) [897]
            │    └─ scp_irq_handler()                [223]
            │         └─ scp->data->scp_irq_handler()
            │              ├─ mt8183_scp_irq_handler [187]
            │              │    └─ scp_ipi_handler() [87]
            │              │         ├─ readl(id/len)
            │              │         ├─ scp_ipi_lock → handler()
            │              │         └─ wake_up(ack_wq)
            │              └─ mt8192_scp_irq_handler [202]
            │                   └─ scp_ipi_handler() [87]
            └─ rproc_add()                           [906]
                 └─ rproc_trigger_auto_boot()
                      └─ request_firmware_nowait()
                           └─ rproc_auto_boot_callback()
                                └─ rproc_boot()
                                     └─ rproc_fw_boot()
                                          ├─ sanity_check
                                          │    └─ rproc_elf_sanity_check (core)
                                          ├─ parse_fw
                                          │    └─ scp_parse_fw()            [490]
                                          │         └─ scp_ipi_init()       [126]
                                          │              ├─ scp_elf_read_ipi_buf_addr [297]
                                          │              └─ memset_io recv/send  [153]
                                          ├─ load
                                          │    └─ scp_load()               [464]
                                          │         ├─ scp_reset_assert()
                                          │         ├─ scp_before_load()
                                          │         │    ├─ mt8183_*       [349]
                                          │         │    ├─ mt8186_*       [394]
                                          │         │    ├─ mt8192_*       [423]
                                          │         │    └─ mt8195_*       [443]
                                          │         └─ scp_elf_load_segments() [241]
                                          │              └─ rproc_da_to_va()
                                          │                   └─ scp_da_to_va() [596]
                                          │                        └─ scp->data->scp_da_to_va()
                                          │                             ├─ mt8183_* [550]
                                          │                             └─ mt8192_* [567]
                                          ├─ start
                                          │    └─ scp_start()              [507]
                                          │         ├─ scp_reset_deassert()
                                          │         └─ wait_event(run->signaled, 2s)
                                          │              ├─ IPI到达: scp_init_ipi_handler [75]
                                          │              │    → run->signaled = true
                                          │              │    → wake_up(run.wq)
                                          │              ├─ 超时2s → -ETIME → scp_reset_assert()
                                          │              └─ -ERESTARTSYS → scp_reset_assert()
                                          └─ subdev prepare
                                               └─ mtk_rpmsg_prepare()     [mtk_rpmsg.c:309]
                                                    └─ __mtk_create_ept(NS_SERVICE)
                                                         └─ register_ipi(SCP_IPI_NS_SERVICE)
```

---

## 附录 C：关键行号速查表

| 内容 | 文件 | 行号 |
|---|---|---|
| 模块入口 | `mtk_scp.c` | 1019 |
| platform_driver 定义 | `mtk_scp.c` | 1010-1017 |
| of_match_table | `mtk_scp.c` | 1000-1007 |
| scp_ops (rproc_ops) | `mtk_scp.c` | 654-661 |
| scp_probe | `mtk_scp.c` | 822-922 |
| scp_remove | `mtk_scp.c` | 924-936 |
| scp_start | `mtk_scp.c` | 507-548 |
| scp_stop (wrapper) | `mtk_scp.c` | 636-652 |
| scp_load | `mtk_scp.c` | 464-488 |
| scp_parse_fw | `mtk_scp.c` | 490-504 |
| scp_da_to_va (wrapper) | `mtk_scp.c` | 596-601 |
| scp_elf_load_segments | `mtk_scp.c` | 241-295 |
| scp_elf_read_ipi_buf_addr | `mtk_scp.c` | 297-321 |
| scp_ipi_init | `mtk_scp.c` | 126-157 |
| scp_irq_handler (IRQ wrapper) | `mtk_scp.c` | 223-239 |
| scp_ipi_handler | `mtk_scp.c` | 87-120 |
| scp_wdt_handler | `mtk_scp.c` | 69-73 |
| scp_init_ipi_handler | `mtk_scp.c` | 75-85 |
| scp_map_memory_region | `mtk_scp.c` | 737-762 |
| scp_unmap_memory_region | `mtk_scp.c` | 764-772 |
| scp_add_rpmsg_subdev | `mtk_scp.c` | 804-811 |
| mtk_scp_rpmsg_info | `mtk_scp.c` | 797-802 |
| mt8183_of_data | `mtk_scp.c` | 938-949 |
| mt8186_of_data | `mtk_scp.c` | 951-962 |
| mt8188_of_data | `mtk_scp.c` | 964-974 |
| mt8192_of_data | `mtk_scp.c` | 976-986 |
| mt8195_of_data | `mtk_scp.c` | 988-998 |
| mt8183_scp_reset_assert | `mtk_scp.c` | 159-166 |
| mt8192_scp_reset_assert | `mtk_scp.c` | 177-180 |
| mt8183_scp_before_load | `mtk_scp.c` | 349-374 |
| mt8192_scp_before_load | `mtk_scp.c` | 423-441 |
| struct mtk_scp | `mtk_common.h` | 94-122 |
| struct mtk_scp_of_data | `mtk_common.h` | 79-92 |
| struct mtk_share_obj | `mtk_common.h` | 131-135 |
| scp_ipi_register | `mtk_scp_ipi.c` | 32-49 |
| scp_ipi_unregister | `mtk_scp_ipi.c` | 60-72 |
| scp_ipi_send | `mtk_scp_ipi.c` | 159-214 |
| scp_memcpy_aligned | `mtk_scp_ipi.c` | 86-108 |
| SCP_IPI_INIT = 0 | `mtk_scp.h` | 30 |
| SCP_IPI_NS_SERVICE = 0xFF | `mtk_scp.h` | 46 |
| SCP_IPI_MAX = 0x100 | `mtk_scp.h` | 47 |
| mtk_rpmsg_create_rproc_subdev | `mtk_rpmsg.c` | 377-398 |
| mtk_rpmsg_prepare | `mtk_rpmsg.c` | 309-327 |
| mtk_rpmsg_stop | `mtk_rpmsg.c` | 339-375 |
| mtk_rpmsg_register_device | `mtk_rpmsg.c` | 197-222 |
| SCP_TIMEOUT_US (2s) | `mtk_scp_ipi.c` | 18 |
| MAX_CODE_SIZE (0x500000) | `mtk_scp.c` | 23 |

---

## 操作记录

- **追溯方式：** 只读源码追溯
- **修改的文件：** 无
- **实际文件路径：** `/tmp/openwrt-build-0621/build_dir/target-aarch64_generic+cortex-a73_musl/linux-mediatek_filogic_a73/linux-6.6.94/drivers/remoteproc/`
- **项目目标路径状态：** `target/linux/mediatek/files-6.6/drivers/remoteproc/` 不存在
- **结论：** MT798x 设备（如 TL-7DR7230 v2）不支持此驱动。如 MT798x 的 WOCPU 硬件与 SCP 兼容，需添加新的 `mtk_scp_of_data` 条目和 compatible 绑定；如完全不同，则需独立的 remoteproc 驱动。
