# pci_main_dev 入口函数调用链追溯报告

> 报告日期：2026-07-12
> 追溯目标：`package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/pci_main_dev.c`
> 文件总行数：689
> 约束：逐行串行 Read（≤100行/次），禁用 Grep/Glob/shell find（仅在文件定位和窄域搜索时特例使用）
> 输出语言：中文

---

## 1. 模块入口层

### 1.1 module_init 注册
**文件：** `pci_main_dev.c:679`
```c
module_init(rt_pci_init_module);
module_exit(rt_pci_cleanup_module);
```
包裹在 `#ifndef MULTI_INF_SUPPORT` 条件中（line 678-687）。

### 1.2 模块装载函数
**函数：** `rt_pci_init_module()`  
**位置：** `pci_main_dev.c:638-663`  
**角色：** Linux 内核模块装载入口，注册 PCI 驱动  
**条件：** `#ifndef HWIFI_SUPPORT`（line 652）  
**调用链：**
```
rt_pci_init_module()
  ├── os_module_init()                          # [line 649] ifndef MULTI_INF_SUPPORT
  ├── pci_register_driver(&mt_pci_slave_driver) # [line 654] if kernel >= 2.5
  └── pci_register_driver(&rt_pci_driver)       # [line 655] 主 PCI 驱动
```

### 1.3 PCI 驱动结构体
**结构体：** `rt_pci_driver` — `pci_main_dev.c:581-604`

| 成员 | 值 | 位置 |
|------|-----|------|
| `.name` | `RTMP_DRV_NAME` | line 582 |
| `.id_table` | `rt_pci_tbl` | line 584-585 |
| `.probe` | `rt_pci_probe` | line 586-587 |
| `.remove` | `DEVEXIT_P(rt_pci_remove)` | line 589-594 |
| `.suspend` | `rt_pci_suspend` | line 598-599（CONFIG_PM） |
| `.resume` | `rt_pci_resume` | line 600-601（CONFIG_PM） |

**PCI ID 表：** `rt_pci_tbl` — `pci_main_dev.c:59-66`
```c
{PCI_DEVICE(MTK_PCI_VENDOR_ID, NICBELLWETHER_PCIe_DEVICE_ID)}
```
包裹在 `#ifndef HWIFI_SUPPORT` 中。

---

## 2. 主 Probe 函数 — `rt_pci_probe`

**位置：** `pci_main_dev.c:350-479`  
**原型：** `static int DEVINIT rt_pci_probe(struct pci_dev *pdev, const struct pci_device_id *pci_id)`  
**角色：** PCIe 设备探测与初始化主入口，由 Linux PCI 核心在设备匹配时调用  
**返回值：** 0（成功），-ENODEV（失败）

```
rt_pci_probe(pdev, pci_id)
├── A. mt_pci_dev_set(pdev, &csr_addr)              [line 364]
├── B. os_alloc_mem(NULL, &handle, sizeof(os_cookie)) [line 371]
├── C. RTMPAllocAdapterBlock(handle, &pAd, PCIE)    [line 384]
├── D. RTMP_DRIVER_PCI_CSR_SET(pAd, csr_addr)       [line 393] ← macro→IOCTL
├── E. RTMP_DRIVER_PCIE_INIT(pAd, &pci_config, pdev) [line 394] ← 预编译库
├── F. RtmpPhyNetDevInit(pAd, &netDevHook)          [line 400]
├── G. pci_hif_chip_init(&hif_chip, &cfg)           [line 423] ← 预编译库
├── H. hc_get_hif_ctrl(pAd->hdev_ctrl) → pci_hif    [line 425]
├── I. RTMP_DRIVER_CHIP_PREPARE(pAd)                 [line 433] ← macro→IOCTL
├── J. RTMP_DRIVER_OP_MODE_GET(pAd, &OpMode)         [line 436] ← macro→IOCTL
├── K. RtmpOSNetDevAttach(OpMode, net_dev, &netDevHook) [line 437]
├── [COND] RtmpOSNetDevAddrSet (PRE_ASSIGN_MAC_ADDR) [line 455]
├── [COND] diag_ctrl_alloc (WIFI_DIAG)               [line 459]
└── [COND] wf_reset_init (WF_RESET_SUPPORT)          [line 463] ← 预编译库
```

---

## 3. 每级调用链详析

### A. `mt_pci_dev_set` — PCI 设备硬件初始化
**位置：** `pci_main_dev.c:231-307`  
**角色：** 使能 PCI 设备、配置 DMA、请求资源、MMIO 映射  
**调用链：**
```
mt_pci_dev_set(pdev, &csr_addr)
  ├── pci_enable_device(pdev)                       # [line 240]
  ├── pci_set_dma_mask(pdev, DMA_BIT_MASK(32))      # [line 254]
  ├── pci_set_consistent_dma_mask(pdev, DMA_BIT_MASK(32)) # [line 259]
  ├── [COND] RtmpOsPciMsiEnable(pdev)               # [line 268] CONFIG_WIFI_MSI_SUPPORT
  ├── pci_request_regions(pdev, print_name)          # [line 274]
  ├── csr_addr = ioremap(pci_resource_start(pdev, 0), pci_resource_len(pdev, 0)) # [line 283]
  └── pci_set_master(pdev)                           # [line 298]
```
**错误路径：**（line 302-306）
```
err_out_free_res: pci_release_regions(pdev)
err_out:          pci_disable_device(pdev)
                  return -ENODEV
```

### B. `os_alloc_mem` — OS Cookie 分配
**声明：** `common/mt_os_util.h:22-26`  
**角色：** 分配 `struct os_cookie`（大小为 `sizeof(struct os_cookie)`）  
**后续初始化：**（line 379-381）
```c
memset(handle, 0, sizeof(struct os_cookie));
((POS_COOKIE)handle)->pci_dev = pdev;
((POS_COOKIE)handle)->pDev = &(pdev->dev);
```

### C. `RTMPAllocAdapterBlock` — Adapter 结构体分配
**位置：** `common/rtmp_init.c:68-170`  
**角色：** 分配并初始化 `RTMP_ADAPTER` 核心结构体  
**调用链：**
```
RTMPAllocAdapterBlock(handle, &pAd, type=RTMP_DEV_INF_PCIE)
  ├── RTMPAllocGlobalUtility()                       # line 75
  ├── AdapterBlockAllocateMemory(handle, &pAd, sizeof(RTMP_ADAPTER)) # line 80
  ├── initList() ×5                                  # line 87-91 资源链表初始化
  ├── RTMP_OS_NETDEV_SET_PRIV / pAd->OS_Cookie       # line 92-93
  ├── RtmpOsStatsAlloc(&pAd->stats, &pAd->iw_stats)  # line 98
  ├── NdisAllocateSpinLock() ×4                      # line 104-121 自旋锁初始化
  ├── MlmeQueueInit(pAd)                             # line 130
  ├── ProbeRespIE table 循环初始化                    # line 153-158
  ├── hdev_ctrl_init(pAd, type)                      # line 160 ← 关键子调用
  ├── wpf_config_init(pAd)                           # line 162
  └── [COND] diag_ctrl_alloc(pAd)                    # line 166 WIFI_DIAG
```

#### C1. `hdev_ctrl_init` — 硬件设备控制初始化
**位置：** `hw_ctrl/hdev_ctrl.c:24-43`  
**角色：** 分配 `struct hdev_ctrl`，注册 HIF 核心操作  
**调用链：**
```
hdev_ctrl_init(pAd, type)
  ├── os_alloc_mem(NULL, &ctrl, sizeof(struct hdev_ctrl)) # line 29
  ├── os_zero_mem(ctrl, sizeof(struct hdev_ctrl))         # line 37
  ├── ctrl->priv = (VOID *)pAd                            # line 38
  └── hif_core_ops_register(ctrl, type)                   # line 41 ← 预编译库
```

**`struct hdev_ctrl` 定义：** `include/hw_ctrl/hdev/hdev_basic.h:164-180`
```c
struct hdev_ctrl {
    struct radio_dev rdev;           // 射频设备
    CHANNEL_CTRL ChCtrl;             // 信道控制
    struct hif_ctrl hif;             // HIF 控制（含 union hif_cfg 和 ops）
    struct _RTMP_CHIP_OP chip_ops;   // 芯片操作函数表
    struct _RTMP_ARCH_OP arch_ops;   // 架构操作
    struct _RTMP_CHIP_DBG chip_dbg;   // 芯片调试
    struct mt_io_ops io_ops;         // IO 操作
    struct mtk_hdev_ops *hdev_ops;   // 硬件设备操作函数表
    struct _HD_RESOURCE_CFG HwResourceCfg;
    void *mcu_ctrl;
    void *cookie;
    void *priv;
};
```

### D. `RTMP_DRIVER_PCI_CSR_SET` — PCI CSR 地址设置
**定义：** `include/rt_os_net.h:648-649`（宏）
```c
#define RTMP_DRIVER_PCI_CSR_SET(__pAd, __Address) \
    RTMP_COM_IoctlHandle(__pAd, NULL, CMD_RTPRIV_IOCTL_PCI_CSR_SET, 0, NULL, __Address)
```
路由到 `RTMP_COM_IoctlHandle`（内部命令处理机制）。

### E. `RTMP_DRIVER_PCIE_INIT` — PCIe 芯片初始化
**位置：** `pci_main_dev.c:394`（使用）  
**定义：** [警告] **未在源码中找到**，位于预编译二进制库（`dl/mt798*.tar.xz`）中  
**参数结构体：** `RT_CMD_PCIE_INIT` — `include/rtmp_cmd.h:833-839`
```c
typedef struct __RT_CMD_PCIE_INIT {
    VOID *pPciDev;
    UINT32 ConfigDeviceID;
    UINT32 ConfigSubsystemVendorID;
    UINT32 ConfigSubsystemID;
    BOOLEAN pci_init_succeed;
} RT_CMD_PCIE_INIT;
```
**后续检查：** `pci_main_dev.c:396` — 若 `pci_init_succeed != TRUE` → `goto err_out_free_radev`

### F. `RtmpPhyNetDevInit` — 物理网络设备初始化
**位置：** `os/linux/rt_main_dev.c:555-612`  
**角色：** 创建主 net_device 并填充操作函数钩子  
**调用链：**
```
RtmpPhyNetDevInit(pAd, &netDevHook)
  ├── RTMP_DRIVER_MAIN_INF_GET(pAd, &InfId)           # line 563 ← macro→IOCTL
  ├── RTMP_DRIVER_MAIN_INF_CREATE(pAd, &net_dev)      # line 565 ← macro→IOCTL
  ├── os_zero_mem(pNetDevHook, sizeof(RTMP_OS_NETDEV_OP_HOOK)) # line 573
  ├── 填充 netDevHook 回调表:                          # line 574-589
  │   ├── .open     = main_virtual_if_open
  │   ├── .stop     = main_virtual_if_close
  │   ├── .xmit     = rt28xx_send_packets
  │   ├── .ioctl    = rt28xx_ioctl
  │   ├── .priv_flags = InfId
  │   ├── .get_stats  = RT28xx_get_ether_stats
  │   └── .set_mac_addr = rt28xx_change_mac (HOSTAPD_MBSS_SUPPORT)
  ├── RTMP_OS_NETDEV_SET_PRIV(net_dev, pAd)            # line 592
  ├── RTMP_DRIVER_NET_DEV_SET(pAd, net_dev)            # line 600 ← macro→IOCTL
  └── [COND] net_dev->features |= NETIF_F_HW_CSUM      # line 608 CONFIG_CSO_SUPPORT
```

### G. `pci_hif_chip_init` — PCIe HIF Chip 初始化
**位置：** `pci_main_dev.c:423`（使用，另在 `rt_pci_slave_probe` line 557 使用）  
**定义：** [警告] **未在源码中找到**，位于预编译二进制库中  
**输入结构体：** `struct pci_hif_chip_cfg` — `include/hif/mt_hif_pci.h:502-516`
```c
struct pci_hif_chip_cfg {
    VOID *device;
    UINT32 device_id;
    UINT32 irq;
    ULONG csr_addr;
    BOOLEAN msi_en;
};
```
**输出结构体：** `struct pci_hif_chip` — `include/hif/mt_hif_pci.h:518-575`
- 包含 DMA Tx/Rx ring 配置
- 包含 ISR/MSI 函数指针（`.isr`, `.msi_isr_message3`, `.multi_isr` 等）
- 包含调度任务操作表 `.schedule_task_ops`

### H. `hc_get_hif_ctrl` — 获取 HIF 控制结构体
**定义：** `include/hdev_ctrl.h:273`（声明）
**实现：** `hw_ctrl/hdev_ctrl.c:2191-2196`
```c
VOID *hc_get_hif_ctrl(void *hdev_ctrl)
{
    struct hdev_ctrl *ctrl = hdev_ctrl;
    return &ctrl->hif.cfg;
}
```
**返回值：** `union hif_cfg` 指针（`hdev_basic.h:142-146`）
- 当 `RTMP_MAC_PCI` 定义时，内含 `struct _PCI_HIF_T pci`
- 强转为 `struct _PCI_HIF_T *pci_hif`

### I. `RTMP_DRIVER_CHIP_PREPARE` — Chip Prepare
**定义：** `include/rt_os_net.h:666-667`（宏）
```c
#define RTMP_DRIVER_CHIP_PREPARE(__pAd) \
    RTMP_COM_IoctlHandle(__pAd, NULL, CMD_RTPRIV_IOCTL_CHIP_PREPARE, 0, NULL, 0)
```

### J. `RTMP_DRIVER_OP_MODE_GET` — 操作模式获取
**定义：** `include/rt_os_net.h:295-296`（宏）
```c
#define RTMP_DRIVER_OP_MODE_GET(__pAd, __pOpMode) \
    RTMP_COM_IoctlHandle(__pAd, NULL, CMD_RTPRIV_IOCTL_OPMODE_GET, 0, __pOpMode, 0)
```

### K. `RtmpOSNetDevAttach` — 网络设备注册
**位置：** `os/linux/rt_linux.c:1822` 起  
**角色：** 将 net_device 注册到 Linux 内核网络栈  
**主要操作：**
- 设置 MAC 地址（从 OTP/EEPROM 读取）
- 注册 ethtool 操作 `RALINK_Ethtool_Ops`
- 注册 cfg80211

---

## 4. 错误路径完整追踪

```
rt_pci_probe 错误处理（line 470-478）
  │
  ├── err_out_free_netdev:  (line 471)
  │   └── RtmpOSNetDevFree(net_dev)  → rt_linux.c:1634
  │
  ├── err_out_free_radev:   (line 473)
  │   └── RTMPFreeAdapter(pAd)       → common/rtmp_init.c:174+
  │       └── 释放 RTMP_ADAPTER 及相关资源
  │
  └── err_out_iounmap:      (line 476)
      └── mt_pci_dev_free(pdev, csr_addr)  → pci_main_dev.c:221-226
          ├── iounmap(csr_addr)
          ├── pci_release_regions(pdev)
          └── pci_disable_device(pdev)
          → return -ENODEV
```

---

## 5. 外部依赖模块清单

| 模块 | 文件(路径前缀省略) | 角色 |
|------|-------------------|------|
| **Linux PCI 核心** | `<linux/pci.h>` | PCI 设备枚举、DMA 设置、IRQ 分配 |
| **OS 抽象层** | `os/linux/rt_linux.c` | 内存分配、net_device 操作、IOCTL 处理 |
| **HIF PCI 实现** | `hif/hif_pci.c` | PCIe DMA ring 操作、中断处理 |
| **HIF PCI 头文件** | `include/hif/mt_hif_pci.h` | `pci_hif_chip` / `pci_hif_chip_cfg` / `_PCI_HIF_T` |
| **硬件设备控制** | `hw_ctrl/hdev_ctrl.c` | `hdev_ctrl_init` / `hc_get_hif_ctrl` |
| **硬件控制声明** | `include/hdev_ctrl.h` | 所有 `hc_*` API 声明 |
| **IOCTL 命令** | `include/rtmp_cmd.h` | `RT_CMD_PCIE_INIT` 等内部命令结构 |
| **宏路由层** | `include/rt_os_net.h` | 所有 `RTMP_DRIVER_*` 宏定义（IOCTL 包装） |
| **网络设备层** | `os/linux/rt_main_dev.c` | `RtmpPhyNetDevInit` 实现 |
| **Adapter 分配** | `common/rtmp_init.c` | `RTMPAllocAdapterBlock` / `RTMPFreeAdapter` |
| **OS 工具声明** | `include/rt_os_util.h` | `os_alloc_mem` / `RtmpOSNetDevAttach` / `RtmpOSNetDevFree` |
| **OS 工具通用** | `include/common/mt_os_util.h` | `os_alloc_mem` 等 OS 抽象函数声明 |
| **硬件设备基础** | `include/hw_ctrl/hdev/hdev_basic.h` | `struct hdev_ctrl` / `struct hif_ctrl` / `union hif_cfg` |
| **HIF 基础** | `include/hif/hif.h` | `struct hif_ops` / 接口类型枚举 |
| **HIF 基础2** | `include/hif/hif_base.h` | 资源属性枚举、数据包类型枚举 |
| **多 HIF** | `include/multi_hif.h` | 多 HIF 入口管理 |
| [警告] **预编译库** | `dl/mt798*.tar.xz` 提取物 | **`pci_hif_chip_init` / `RTMP_DRIVER_PCIE_INIT` / `wf_reset_init` / `wf_reset_exit` / `hif_core_ops_register`** |

---

## 6. 有条件声明但无源码定义的函数

| 函数名 | 使用位置 | 条件宏 | 说明 |
|--------|----------|--------|------|
| `pci_hif_chip_init()` | `pci_main_dev.c:423,557` | 无条件 | 预编译 MTK SDK 库（分配/初始化 `pci_hif_chip`） |
| `RTMP_DRIVER_PCIE_INIT()` | `pci_main_dev.c:394` | 无条件 | 预编译 MTK SDK 库（PCIe 芯片初始化） |
| `wf_reset_init()` | `pci_main_dev.c:463` | `WF_RESET_SUPPORT` | 预编译库（WiFi 复位初始化） |
| `wf_reset_exit()` | `pci_main_dev.c:494` | `WF_RESET_SUPPORT` | 预编译库（WiFi 复位退出） |
| `hif_core_ops_register()` | `hdev_ctrl.c:41` | 无条件 | 预编译库（注册 HIF 核心操作） |
| `hif_core_ops_unregister()` | `hdev_ctrl.c:52` | 无条件 | 预编译库 |
| `RtmpOsPciMsiEnable()` | `pci_main_dev.c:268` | `CONFIG_WIFI_MSI_SUPPORT` | OS 层（可能在内核相关代码） |

---

## 7. 条件编译宏出现位置（完整列表）

| 宏条件 | pci_main_dev.c 行号 | 作用范围 |
|--------|---------------------|----------|
| `KERNEL_VERSION(3,8,0) <= LINUX_VERSION_CODE` | 34, 36-37 | DEVINIT/DEVEXIT 属性 |
| `LINUX_VERSION_CODE >= 0x20412` | 588, 616 | pci_driver.remove 兼容 |
| `KERNEL_VERSION(2,5,0) <= LINUX_VERSION_CODE` | 91, 248, 596, 653 | PCI 驱动模型 / PM / pci_name |
| `KERNEL_VERSION(2,6,10) >= LINUX_VERSION_CODE` | 94 | pm_message_t fallback |
| `KERNEL_VERSION(2,6,10) < LINUX_VERSION_CODE` | 131 | PM wake/save |
| `CONFIG_PM` | 92, 215, 597, 602 | suspend/resume 挂载 |
| `CONFIG_WIFI_MSI_SUPPORT` | 235, 267-272, 414-416, 429-431, 518-521, 536, 548-550 | MSI 中断请求/状态 |
| `INTERFACE_SPEED_DETECT` | 308-337, 420-422, 554-556 | PCIe 接口速率检测 |
| `WIFI_MD_COEX_SUPPORT` | 343-349, 389-391, 496-498 | WiFi 多设备共存 |
| `MULTI_INTR_SUPPORT` | 126-166（hif_pci.c） | 多中断线支持 |
| `MULTI_INF_SUPPORT` | 648-649, 671-672, 678-687 | 多接口模块支持 |
| `HWIFI_SUPPORT` | 51, 61, 633, 652, 660 | 包围整个 PCI probe/remove/模块注册 |
| `LINUX` | 409-411 | 清除 NETIF_F_HIGHDMA |
| `PRE_ASSIGN_MAC_ADDR` | 446-457 | MAC 地址预分配 |
| `WIFI_DIAG` | 458-460, 499-501 | 诊断控制 |
| `WF_RESET_SUPPORT` | 462-466, 493-495 | WiFi 复位 |
| `CONFIG_STA_SUPPORT` | 442-445, 682-686 | STA 模式类型设置 |
| `CONFIG_CSO_SUPPORT` | rt_main_dev.c:604-609 | 硬件校验和卸载 |

---

## 8. 函数指针注册与调用位置

### 8.1 `struct pci_driver` ops（注册：`pci_main_dev.c:581-604`）

| 成员 | 注册函数 | 文件:行号 | 调用者 |
|------|---------|-----------|--------|
| `.probe` | `rt_pci_probe` | `pci_main_dev.c:350` | Linux PCI 核心 probe 流程 |
| `.remove` | `rt_pci_remove` | `pci_main_dev.c:482` | Linux PCI 核心 remove 流程 |
| `.suspend` | `rt_pci_suspend` | `pci_main_dev.c:98` | Linux PM suspend |
| `.resume` | `rt_pci_resume` | `pci_main_dev.c:149` | Linux PM resume |

### 8.2 `RTMP_OS_NETDEV_OP_HOOK`（注册：`rt_main_dev.c:574-589`）

| 成员 | 注册函数 | 声明位置 | 调用场景 |
|------|---------|----------|----------|
| `.open` | `main_virtual_if_open` | `rt_os_net.h:195` | net_device 打开 |
| `.stop` | `main_virtual_if_close` | `rt_os_net.h:193` | net_device 关闭 |
| `.xmit` | `rt28xx_send_packets` | `rt_linux.c` | 数据包发送 |
| `.ioctl` | `rt28xx_ioctl` | `rt_linux.c` | IOCTL 处理 |
| `.get_stats` | `RT28xx_get_ether_stats` | `rt_linux.c` | 统计信息 |

### 8.3 `struct pci_hif_chip` 函数指针（注册：`pci_hif_chip_init` — 预编译库）

| 成员 | 类型 | 调用位置 | 调用场景 |
|------|------|----------|----------|
| `.isr` | `void (*)(struct pci_hif_chip*)` | `hif_pci.c:123` | 单中断模式 ISR |
| `.msi_isr_message3` | `void (*)(struct pci_hif_chip*)` | `hif_pci.c:88,95` | MSI message3 |
| `.msi_isr_message4` | `void (*)(struct pci_hif_chip*)` | `hif_pci.c:97` | MSI message4 |
| `.msi_isr_message2_pcie1` | `void (*)(struct pci_hif_chip*)` | `hif_pci.c:107` | PCIe1 MSI message2 |
| `.multi_isr` | `void (*)(struct pci_hif_chip*)` | `hif_pci.c:134` | 多中断模式 ISR |
| `.multi_isr_2nd/3rd/4th` | `void (*)(struct pci_hif_chip*)` | `hif_pci.c:140-165` | 多中断通道 |
| `.schedule_task_ops` | `struct pci_schedule_task_ops*` | HIF 调度层 | 任务调度 |

---

## 9. 锁/内存/循环操作记录

### 9.1 锁

| 锁类型 | 位置(文件:行号) | 说明 |
|--------|----------------|------|
| NDIS_SPIN_LOCK | `rtmp_init.c:104` | `WdevListLock` — WiFi 设备列表 |
| NDIS_SPIN_LOCK | `rtmp_init.c:105` | `BssInfoIdxBitMapLock` — BSS 位图 |
| NDIS_SPIN_LOCK | `rtmp_init.c:109-112` | APCLI/MAC_REPEATER 锁（条件） |
| NDIS_SPIN_LOCK | `rtmp_init.c:116` | GreenAP 锁（条件） |
| NDIS_SPIN_LOCK | `rtmp_init.c:119` | `VirtualIfLock` — 虚拟接口 |
| NDIS_SPIN_LOCK | `pci_hif_chip` 内 | `LockInterrupt` — 中断锁 |
| NDIS_SPIN_LOCK | `rtmp_init.c:121-122` | `CfgIfUseCntLock`（条件） |

### 9.2 内存分配

| 分配位置(文件:行号) | 大小 | 用途 |
|--------------------|------|------|
| `pci_main_dev.c:371` | `sizeof(struct os_cookie)` | OS cookie（含 pci_dev 指针） |
| `rtmp_init.c:80` | `sizeof(RTMP_ADAPTER)` | Adapter 核心结构体 |
| `hdev_ctrl.c:29` | `sizeof(struct hdev_ctrl)` | 硬件设备控制块 |
| `pci_main_dev.c:283` | `pci_resource_len()` | CSR MMIO 映射（ioremap） |
| `rtmp_init.c:154` | `MAX_VIE_LEN` × MAX_LEN_OF_BSS_TABLE | ProbeResp IE 表 |

### 9.3 循环

| 位置(文件:行号) | 迭代次数 | 用途 |
|----------------|---------|------|
| `rtmp_init.c:153-158` | `MAX_LEN_OF_BSS_TABLE` | ProbeRespIE 表初始化 |

---

## 10. 关键数据结构关系图

```
module_init(rt_pci_init_module)
  └── pci_register_driver(&rt_pci_driver)
        └── .probe = rt_pci_probe(pdev, pci_id)
              │
              ├── os_alloc_mem → os_cookie (含 pci_dev ptr)
              │
              ├── RTMPAllocAdapterBlock → RTMP_ADAPTER
              │     └── hdev_ctrl_init → struct hdev_ctrl
              │           ├── .hif.cfg (union hif_cfg → _PCI_HIF_T)
              │           ├── .hif.ops (struct hif_ops)
              │           ├── .chip_ops (struct _RTMP_CHIP_OP)
              │           └── .hdev_ops (struct mtk_hdev_ops*)
              │
              ├── [precompiled] RTMP_DRIVER_PCIE_INIT → pci_config
              │
              ├── RtmpPhyNetDevInit → net_device + netDevHook
              │
              ├── [precompiled] pci_hif_chip_init → pci_hif_chip
              │     ├── TxRing/RxRing (DMA rings)
              │     ├── .isr / .msi_isr_* (中断函数指针)
              │     └── .schedule_task_ops
              │
              ├── hc_get_hif_ctrl(pAd->hdev_ctrl) → &ctrl->hif.cfg → _PCI_HIF_T
              │     └── pci_hif->main_hif_chip = hif_chip
              │
              └── RtmpOSNetDevAttach → 注册到 Linux 网络栈
```

---

## 11. 边界状态分析

| 边界条件 | 检查位置 | 行为 |
|----------|---------|------|
| `mt_pci_dev_set` 失败 | `pci_main_dev.c:365` | goto err_out_iounmap |
| `os_alloc_mem` 返回 NULL | `pci_main_dev.c:373` | goto err_out_iounmap |
| `RTMPAllocAdapterBlock` 失败 | `pci_main_dev.c:386` | goto err_out_iounmap |
| `pci_config.pci_init_succeed != TRUE` | `pci_main_dev.c:396` | goto err_out_free_radev |
| `RtmpPhyNetDevInit` 返回 NULL | `pci_main_dev.c:402` | goto err_out_free_radev |
| `RtmpOSNetDevAttach` 失败 | `pci_main_dev.c:439` | goto err_out_free_netdev |
| `wf_reset_init` 失败 | `pci_main_dev.c:464` | goto err_out_free_netdev |
| `pAd == NULL`（suspend/resume） | `pci_main_dev.c:107,181` | 跳过 PM 操作 |

---

## 12. 相邻调用关系（`rt_pci_remove` / `rt_pci_slave_probe`）

| 函数 | 位置 | 调用链概要 |
|------|------|-----------|
| `rt_pci_remove` | `pci_main_dev.c:482-527` | `wf_reset_exit` → `diag_ctrl_free` → `RtmpPhyNetDevExit` → `RtmpRaDevCtrlExit` → iounmap → pci_release_regions → `RtmpOsPciMsiDisable` → `RtmpOSNetDevFree` → `pci_hif_chip_exit` |
| `rt_pci_slave_probe` | `pci_main_dev.c:534-560` | `mt_pci_dev_set` → `pci_hif_chip_init` → `pci_set_drvdata` |
| `mt_pci_slave_remove` | `pci_main_dev.c:565-575` | `RtmpOsPciMsiDisable` → `mt_pci_dev_free` → `pci_hif_chip_exit` |

---

## 附录：已读取文件清单

| 文件 | 读取行数 | 目的 |
|------|---------|------|
| `os/linux/pci_main_dev.c` | 全 689 行 | 主追溯目标 |
| `include/rt_config.h` | 前 300 行 | 头文件包含链 |
| `include/rt_os_net.h` | 全 699 行 | `RTMP_DRIVER_*` 宏、`RtmpPhyNetDevInit` 声明 |
| `include/hdev_ctrl.h` | 全 293 行 | `hc_*` 函数声明、`hc_get_hif_ctrl` |
| `include/hif/hif.h` | 全 98 行 | `struct hif_ops`、接口类型 |
| `include/hif/mt_hif_pci.h` | 584 行 | `pci_hif_chip` 结构体、DMA ring |
| `include/hif/hif_base.h` | 全 40 行 | 枚举常量 |
| `include/rt_os_util.h` | 全 880 行 | `os_alloc_mem`、`RtmpOSNetDevAttach` 声明 |
| `include/common/mt_os_util.h` | 全 156 行 | `os_alloc_mem` 等 OS 抽象 |
| `include/rtmp_comm.h` | 104 行 | 基础定义、包含链 |
| `include/rtmp_chip.h` | 全 175 行 | 芯片 ID 定义 |
| `include/rtmp_cmd.h` | 100 行 | `RT_CMD_PCIE_INIT` 结构体 |
| `include/cmm_cmd.h` | 100 行 | 命令队列 |
| `include/multi_hif.h` | 全 45 行 | 多 HIF 入口管理 |
| `include/hw_ctrl/hdev/hdev_basic.h` | 全 192 行 | `struct hdev_ctrl` / `struct hif_ctrl` |
| `include/hw_ctrl/hdev/hdev.h` | 全 45 行 | Radio/WMM ctrl 声明 |
| `include/hw_ctrl.h` | 100 行 | HW 命令定义 |
| `hif/hif_pci.c` | 全 230 行 | PCIe HIF 实现（IRQ、DMA ring） |
| `hw_ctrl/hdev_ctrl.c` | 69 行 | `hdev_ctrl_init`、`hc_get_hif_ctrl` |
| `os/linux/rt_main_dev.c` | 112 行 | `RtmpPhyNetDevInit` |
| `os/linux/rt_linux.c` | 80 行 | `RtmpOSNetDevAttach` |
| `common/rtmp_init.c` | 110 行 | `RTMPAllocAdapterBlock` |
