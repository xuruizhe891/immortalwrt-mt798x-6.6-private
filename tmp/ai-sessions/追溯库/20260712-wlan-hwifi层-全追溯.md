# wlan_hwifi 层全追溯报告

> 阅读日期：2026-07-11
> 仓库根：`/home/rz/Openwrt Developer/0621V2-mt798x-6.6-mtwifi`
> 文件根：`package/mtk/drivers/mt_hwifi/src/wlan_hwifi/`
> 总阅读行数：6045 行（10 个文件）

---

## 阅读顺序

| 编号 | 文件 | 行数 |
|------|------|------|
| 1 | `main.c` | 375 |
| 2 | `core.h` | 507 |
| 3 | `main.h` | 89 |
| 4 | `bus.h` | 1054 |
| 5 | `hw_ops.h` | 173 |
| 6 | `mcu/mcu.c` | 628 |
| 7 | `mcu/mcu_wm.c` | 941 |
| 8 | `mcu/mcu_wa.c` | 410 |
| 9 | `bus/mtk_pci.c` | 279 |
| 10 | `interface/connac_if.c` | 1589 |

---

## 第1章：main.c — 全局入口与设备生命周期

### 1.1 全局结构体

`main.c:43`：唯一的全局实例 `static struct mtk_hwifi_drv hwifi_drv;`

```
struct mtk_hwifi_drv {
    struct mtk_interface_mgmt inf;
    struct mtk_bus_mgmt bus;
    struct mtk_chip_mgmt chips;
    struct mtk_wsys_mgmt wsys;
    struct dentry *debugfs_dir;
};
```

### 1.2 模块生命周期（module_init → module_exit）

**调用链编号-M1**: `mtk_hwifi_drv_init()`
- **入口**: `main.c:325-357`
- **调用顺序**:
  1. `mtk_hwifi_drv_register_debugfs(drv)` — 创建 `mtk_hwifi` debugfs 目录
  2. `mtk_bus_init(drv, &drv->bus)` — 初始化总线管理器
  3. `mtk_interface_init(drv, &drv->inf)` — 初始化接口管理器
  4. `mtk_chip_init(drv, &drv->chips)` — 初始化芯片管理器
  5. `mtk_wsys_init(drv, &drv->wsys)` — 初始化 WiFi 系统管理器
- **异常路径**：任何一步失败都 goto `err`，按逆序清理已初始化模块
- **关键变量**：`drv = &hwifi_drv`（全局单例）

**调用链编号-M2**: `mtk_hwifi_drv_exit()`
- **入口**: `main.c:359-368`
- **调用顺序**：wsys_exit → chip_exit → interface_exit → bus_exit → debugfs 注销

### 1.3 设备生命周期

**调用链编号-M3**: `mtk_hwifi_alloc_device()`
- **入口**: `main.c:244-276`
- **作用**：为 PCI probe 分配设备资源
- **调用**: `mtk_interface_alloc_device(pdev, chip)` — 通过接口管理器分配
- **关键字段初始化**：
  - `dev->chip_drv = chip->drv`
  - `dev->chip_opt`, `dev->intr_opt` 从 chip_drv 复制
  - `dev->rro_mode`, `dev->sdb_band_sel` 等
  - `trans = (struct mtk_bus_trans *)((char *)dev + ALIGN(sizeof(*dev), NETDEV_ALIGN))` — bus_trans 紧邻 hw_dev 之后
  - `spin_lock_init(&dev->lock)`, `mutex_init(&dev->mutex)`
- **异常路径**：`mtk_interface_alloc_device` 返回 NULL → return NULL

**调用链编号-M4**: `mtk_hwifi_register_device()`
- **入口**: `main.c:286-311`
- **调用顺序**:
  1. `mtk_wsys_register_device(dev)` — 注册到 WiFi 系统
  2. `mtk_hwifi_init_device(dev)` — 硬件初始化
  3. `mtk_interface_register_device(dev)` — 注册到 MAC 接口层
- **异常路径**：每步失败都 goto 对应 err，逆序清理

**调用链编号-M5**: `mtk_hwifi_unregister_device()`
- **入口**: `main.c:313-323`
- **调用顺序**: interface_unregister → hwifi_exit_device → wsys_unregister

### 1.4 设备初始化与退出

**调用链编号-M6**: `mtk_hwifi_init_device()`
- **入口**: `main.c:96-128`
- **调用顺序**:
  1. `clear_bit(HWIFI_STATE_RUNNING, &dev->state)`
  2. `mtk_hwifi_hw_init(dev)` — 底层硬件初始化
  3. `mtk_mcu_init_device(dev)` — MCU 固件加载（有源码）准备
  4. `mtk_hwctrl_init_device(dev)` — 硬件控制层
  5. `mtk_dbg_init_device(dev)` — 调试模块
- **异常路径**：逆序清理

**调用链编号-M7**: `mtk_hwifi_hw_init()`
- **入口**: `main.c:66-86`
- **调用顺序**:
  1. `mtk_hw_chip_reset(dev)` — 整芯片复位
  2. `mtk_hw_reset(dev)` — 重置 WF 子系统
  3. `mtk_hw_init(dev)` — MAC TX/RX ops 初始化
  4. `mtk_mcu_hw_ops_init(dev)` — 安装 MCU 硬件 ops
  5. `mtk_hdev_ops_init(dev)` — 安装 MAC ops
- **关键点**：这些全部通过函数指针间接调用（chip_drv->ctl_ops）

**调用链编号-M8**: `mtk_hwifi_free_tx()`
- **入口**: `main.c:169-211`
- **流程**:
  1. `mtk_tk_get_entry(dev, token_id)` — 通过 token 获取 entry
  2. `mtk_tk_unmap_tx_q(dev, tk_entry)` — 取消 DMA 映射
  3. `mtk_tk_get_tx_q(dev, tk_entry)` — 获取待释放的 skb 队列
  4. `skb_queue_walk_safe` 遍历释放所有 skb
  5. `mtk_interface_dequeue_by_free_notify(dev, tk_entry)` — 通知接口层
  6. `mtk_tk_release_entry(dev, tk_entry)` — 释放 token

**调用链编号-M9**: `mtk_hwifi_tx_status()`
- **入口**: `main.c:213-224`
- **流程**: `mtk_hwctrl_sta_entry_find(dev, wcid)` → 调用 `mtk_interface_tx_status()`

**调用链编号-M10**: `mtk_hwifi_queue_rx_data()`
- **入口**: `main.c:229-239`
- **流程**: 检查 RUNNING 状态 → 将 skb 放入 `dev->bus_trans->rx_skb` 队列尾

---

## 第2章：core.h — 核心数据结构

### 2.1 `struct mtk_hw_ops`（core.h:64-95）

11 个函数指针：query_wa, get_mem, rx_pkt, rx_event, write_txd 系列, write_txp 系列, skb_unmap_txp 系列, write_mcu_txd, fw_log_2_host, set_wa

### 2.2 `struct mtk_hw_phy`（core.h:132-147）

物理频段：band_idx, wmm_sta/ap, omac_mgmt, hw_dev, sys_idx, bus_res_ctl, tk_res_ctl, mac_hw

### 2.3 `struct mtk_hw_ctrl`（core.h:154-163）

硬件控制：tk_mgmt[2], rx_tk_mgmt, uwtbl_mgmt, group_mgmt, bss_mgmt, mld_remap_mgmt, mat_tb_mgmt, phy_mgmt

### 2.4 `struct mtk_hw_sta`（core.h:191-199）

sta_type, tx_info, link_wcid, mld_sta_idx, bss, mac_sta

### 2.5 `struct mtk_hw_bss`（core.h:307-320）

wmm_idx, type, fw_idx, omac_idx, group, hw_phy, mld_cfg, mld_bss_entry, mac_bss

### 2.6 `struct mtk_hw_dev`（core.h:417-467）

核心设备：state, flags, if_dev, chip_drv, inf_ops, mcu_ctrl, hw_ctrl, hw_ops, dbg_ops, dev_ops, bus_trans + 内嵌配置字段

### 2.7 枚举常量

- **HWIFI_STATE**: RUNNING, SCANNING, RESTART, RESET, RESET_FAILED, REMOVED, READING_STATS
- **HWIFI_FLAG**: HW_AMSDU, RXD_PARSER, MCU_TXD, BA_OFFLOAD, RX_OFFLOAD, MULTI_BUS, CHIP_OPTION, PARSE_TX_PAYLOAD, EFUSE_READY, IN_CHIP_RRO

---

## 第3章：main.h — 驱动顶层结构

- `struct mtk_hwifi_drv`（main.h:49-55）：4 个管理器 + debugfs 目录
- 声明了 6 个外部可见函数

---

## 第4章：bus.h — 总线框架

### 4.1 总线类型

MTK_BUS_WED=0, MTK_BUS_PCI, MTK_BUS_AXI, MTK_BUS_USB, MTK_BUS_SDIO, MTK_BUS_NPU

### 4.2 队列属性

Q_TX_DATA, Q_TX_CMD, Q_TX_CMD_WM, Q_TX_CMD_WO, Q_TX_FWDL, Q_RX_DATA, Q_RX_DATA_WED, Q_RX_DATA_RRO, Q_RX_DATA_MSDU_PG, Q_RX_IND, Q_RX_RXDMAD_C, Q_RX_EVENT_TX_FREE_DONE, Q_RX_EVENT_WM, Q_RX_EVENT_WA, Q_RX_EVENT_SDO

### 4.3 `struct mtk_bus_dma_ops`（bus.h:243-285）

41 个函数指针：资源分配、设备生命周期、数据传输、流量控制、中断、RRO/PAO/PN

### 4.4 内联封装

为 dma_ops 全部回调提供 NULL 检查封装，例如 `mtk_bus_dma_tx_mcu_queue()`, `mtk_bus_dma_tx_data_queue()`

---

## 第5章：hw_ops.h — 硬件操作封装

11 个内联函数封装 `mtk_hw_ops` 和 `chip_drv->ctl_ops`，全部带 NULL 检查

---

## 第6章：mcu/mcu.c — MCU 框架

### 6.1 MCU 状态机

NONE → INIT → PATCH → START（`mcu_state_trans` 带 mutex 保护）

### 6.2 MCU 类型

WM(N9), WA(CR4), WO, DSP

### 6.3 消息发送

**MCU1**: `mtk_mcu_tx_nocheck()`（mcu.c:267）
- 路径映射 → entry 查找 → skb 分配 → `mcu_send_message()` → `_mcu_msg_send()` + 可选 `mcu_wait_response()`

**MCU2**: `mtk_mcu_tx()`（mcu.c:329）
- 增加 state==START 检查 + WO 路径处理

**MCU3**: `mcu_wait_response()`（mcu.c:107）
- while(true) 循环等待 res_q，超时 20s，seq 不匹配重试

**MCU4**: `mtk_mcu_rx_event()`（mcu.c:230）
- ops->rx 处理非请求事件 → 失败则放入 res_q + wake_up

### 6.4 生命周期

**MCU5**: `mtk_mcu_init_device()`（mcu.c:489）— 遍历 fw_flags 初始化每个 MCU entry
**MCU6**: `mcu_entry_init()`（mcu.c:349）— 根据 type 分配 ops、firmware 方法、调用 ops->init
**MCU7**: `mtk_mcu_start_device()`（mcu.c:526）— 遍历 MCU 逐个启动，失败时逆序停止

---

## 第7章：mcu/mcu_wm.c — WM MCU（N9）

### 7.1 `mtk_wm_ops`（mcu_wm.c:928-941）

12 个回调：fwdl_patch, start, stop, suspense, reset, tx, rx, rx_prepare, init, exit, get_fw_info, set_fw_mode

### 7.2 补丁下载

**WM1**: `mcu_wm_load_patch()`（mcu_wm.c:287）
- 信号量保护 → 解析 patch header → 逐段下载 → start_patch → 释放信号量

### 7.3 RAM 加载

**WM2**: `mcu_wm_load_ram()`（mcu_wm.c:532）
- 获取固件 → 打印版本 → `mcu_wm_send_ram_firmware()` → 可选 bypass WA

**WM3**: `mcu_wm_send_ram_firmware()`（mcu_wm.c:443）
- 逐 region 处理：EMI 方式或直接 DMA 方式

### 7.4 TX/RX

**WM4**: `mcu_wm_tx()`（mcu_wm.c:763）
- FWDL 走 Q_TX_FWDL，其他走 Q_TX_CMD_WM

**WM5**: `mcu_wm_rx()`（mcu_wm.c:780）
- 检查 uni_cmd 标志 → 非请求事件处理 → 其余返回 -EOPNOTSUPP

---

## 第8章：mcu/mcu_wa.c — WA MCU（CR4）

### 8.1 `mtk_wa_ops`（mcu_wa.c:398-410）

与 WM 的主要差异：
- fwdl_patch 空实现（WA 不需要补丁）
- 固件下载通过 WM 转发（dest=MCU_DEST_WM）
- TX 走 Q_TX_CMD
- start 后设置 HWIFI_FLAG_MCU_TXD

### 8.2 关键函数

**WA1**: `mcu_wa_start()`（mcu_wa.c:245）
- 加载 RAM → 检查 WACPU_RDY → 设置 MCU_TXD

**WA2**: `mcu_wa_tx()`（mcu_wa.c:285）
- `mtk_hw_write_mcu_txd()` + `mtk_bus_dma_tx_mcu_queue(Q_TX_CMD)`

**WA3**: `mcu_wa_rx()`（mcu_wa.c:292）
- 委托给 WM entry 的 rx

---

## 第9章：bus/mtk_pci.c — PCIe 总线驱动

### 9.1 驱动注册

**PCI1**: `pci_drv_register()`（mtk_pci.c:181）
- 从 chip 获取 id_table/name → 设置 probe/remove → pci_register_driver()

### 9.2 PCI probe

**PCI2**: `pci_probe()`（mtk_pci.c:81）
- 启用设备 → iomap → DMA mask 设置 → `mtk_bus_alloc_trans()` → 设置 regs/id/pdev → `mtk_bus_register_trans()`

---

## 第10章：interface/connac_if.c — Connac3 MAC 接口

### 10.1 `connac_if`（connac_if.c:1555-1573）

14 个 ops + 24 个 mac_hw_ops（hw_ops 结构体）

### 10.2 设备分配与注册

**CONNAC1**: `connac_if_alloc_device()`（connac_if.c:1431）
- 内存布局: [mtk_mac_hw | mtk_hw_phy | ... | mtk_hw_dev]

**CONNAC2**: `connac_if_register_device()`（connac_if.c:1493）
- 循环注册每 band 的 phy → 添加扩展 phy

### 10.3 启动/停止

**CONNAC3**: `connac_if_start()`（connac_if.c:733）
- 已运行 → 仅设 EFUSE_READY
- 否则 → `mtk_hdev_start()` → 同步 hwifi 标志到 MAC 层

**CONNAC4**: `connac_if_stop()`（connac_if.c:798）
- 检查 bss_mgmt 计数 → 全部停止后执行 `mtk_hdev_stop()`

### 10.4 数据路径

**CONNAC5**: `connac_if_tx_queue()`（connac_if.c:838）
- 验证有效性 → `mtk_hdev_tx_data()`

**CONNAC6**: `connac_if_mcu_tx()`（connac_if.c:292）
- 转换消息格式 → `mtk_hdev_tx_cmd()`

### 10.5 SER 错误恢复（connac_if.c:941）

支持的 action: IO_SWITCH, INT_TO_MCU, SET_DMA_TK, HW_RESET, L1_START_END, SET_TRAFFIC

### 10.6 `connac_bss_wrap`

每个 mac_bss 的 drv_priv 指向此结构，含 bss[MAX_BAND_NUM] 和 cur_bss

---

## 第11章：汇总调用链关系

### 11.1 模块初始化全链路

```
module_init(mtk_hwifi_drv_init)    [main.c:370]
  └─ mtk_bus_init()               → 注册 WED/PCI/AXI/NPU 总线驱动
  └─ mtk_interface_init()         → 注册 CONNAC 接口
  └─ mtk_chip_init()              → 探测芯片（触发 PCI probe）
  └─ mtk_wsys_init()              → 初始化 WiFi 系统
```

### 11.2 PCI probe → 设备注册全链路

```
pci_probe()                          [mtk_pci.c:81]
  └─ mtk_bus_alloc_trans()
  └─ mtk_bus_register_trans()
      └─ mtk_hwifi_alloc_device()   [main.c:244]
      │   └─ connac_if_alloc_device() [connac_if.c:1431]
      │       └─ mtk_mac_alloc_hw()
      └─ mtk_hwifi_register_device() [main.c:286]
          ├─ mtk_wsys_register_device()
          └─ mtk_hwifi_init_device()  [main.c:96]
          │   ├─ mtk_hwifi_hw_init()  [main.c:66]
          │   │   ├─ mtk_hw_chip_reset()
          │   │   ├─ mtk_hw_reset()
          │   │   ├─ mtk_hw_init()
          │   │   ├─ mtk_mcu_hw_ops_init()
          │   │   └─ mtk_hdev_ops_init()
          │   ├─ mtk_mcu_init_device() [mcu.c:489]
          │   │   └─ mcu_entry_init()  [mcu.c:349]
          │   │       ├─ mcu_wm_init()
          │   │       └─ mcu_wa_init()
          │   ├─ mtk_hwctrl_init_device()
          │   └─ mtk_dbg_init_device()
          └─ connac_if_register_device() [connac_if.c:1493]
```

### 11.3 MCU TX 路径

```
mtk_mcu_tx_nocheck()                  [mcu.c:267]
  └─ mcu_send_message()              [mcu.c:176]
      ├─ _mcu_msg_send() → ops->tx()  → mcu_wm_tx / mcu_wa_tx
      │   ├─ mtk_hw_write_mcu_txd()
      │   └─ mtk_bus_dma_tx_mcu_queue()
      └─ mcu_wait_response()          [mcu.c:107]
```

### 11.4 MCU RX 路径

```
mtk_hw_rx_event() → dev->hw_ops.rx_event
  → mtk_mcu_rx_event()                [mcu.c:230]
      ├─ ops->rx() → 非请求事件处理
      └─ _mcu_rx_event() → res_q + wake_up
```

### 11.5 数据 TX/RX 路径

- TX: `connac_if_tx_queue()` → `mtk_hdev_tx_data()` → hw_ops + dma_ops
- RX: `mtk_hwifi_queue_rx_data()` → rx_skb 队列 → NAPI poll → `connac_if_rx()` → `mtk_mac_rx_napi()`

---

## 第12章：关键数据结构关系图

```
mtk_hwifi_drv
  ├── bus: mtk_bus_mgmt
  │   └── mtk_bus_trans → dev: mtk_hw_dev
  │       ├── io_ops | dma_ops
  │       └── rx_skb
  ├── inf: mtk_interface_mgmt → connac_if
  ├── chips: mtk_chip_mgmt → mtk_chip → mtk_chip_drv
  └── wsys: mtk_wsys_mgmt

mtk_hw_dev
  ├── if_dev → mtk_mac_hw
  ├── chip_drv → mtk_chip_drv
  ├── mcu_ctrl → entries[WM/WA/WO/DSP]
  ├── hw_ctrl → tk_mgmt, uwtbl/group/bss/mld_remap mgmt, phy_mgmt
  │   └── phy_mgmt → mtk_hw_phy
  │       └── mac_hw
  ├── hw_ops | dbg_ops | dev_ops
  └── bus_trans → mtk_bus_trans
```

---

## 第13章：边界条件与异常路径汇总

| 函数 | 文件:行号 | 异常条件 | 返回值 |
|------|----------|---------|--------|
| mtk_hwifi_alloc_device | main.c:244 | interface_alloc 失败 | NULL |
| mtk_hwifi_free_tx | main.c:169 | tk_entry/tx_q 空 | -EINVAL |
| mtk_hwifi_queue_rx_data | main.c:229 | 状态非 RUNNING | -EPERM |
| mtk_mcu_tx | mcu.c:329 | MCU 非 START | -EINVAL |
| mtk_mcu_tx_nocheck | mcu.c:267 | path/entry/skb 失败 | -EINVAL / -ENOMEM |
| mcu_wait_response | mcu.c:107 | 超时 | -ETIMEDOUT |
| mcu_entry_init | mcu.c:349 | 状态非 NONE | -EINVAL |
| mcu_wm_load_patch | mcu_wm.c:287 | 信号量失败 | -EAGAIN |
| pci_probe | mtk_pci.c:81 | DMA/资源失败 | -ENOMEM |
| connac_if_tx_queue | connac_if.c:838 | 参数无效 | -EINVAL |

---

## 第14章：编译选项影响

| 条件编译宏 | 影响范围 |
|-----------|---------|
| CONFIG_HWIFI_DBG | 调试日志和 SN 检查 |
| CONFIG_HWIFI_DBG_ISR | ISR 调试计数 |
| CONFIG_HWIFI_MD_COEX_SUPPORT | MODEM 共存（notifier） |
| CONFIG_HWIFI_RX_PROCESS_WORKQUEUE | RX 工作队列 |

---

## 第15章：未覆盖的跨文件引用（外部边界）

| 函数 | 调用点 | 定义位置 |
|------|--------|---------|
| mtk_chip_init() / mtk_chip_exit() | main.c:342/352 | chips.c |
| mtk_interface_init() | main.c:338 | mac_if.c |
| mtk_wsys_init() | main.c:346 | wsys.c |
| mtk_mac_alloc_hw() | connac_if.c:1326 | MAC 层（外部） |
| mtk_mac_hw_register() | connac_if.c:1364 | MAC 层（外部） |
| mtk_hdev_start() / stop() | connac_if.c:748/815 | wsys.c / mac_ops.c |
| chip_drv->ctl_ops->* | hw_ops.h | 芯片驱动层（mt7992.c 等） |
| pci_mmio_ops / pci_dma_ops | mtk_pci.c:141 | mtk_pci_dma.c |
