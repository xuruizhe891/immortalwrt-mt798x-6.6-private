# hwifi_ser_handler 全链追溯报告

> 生成日期：2026-07-12
> 文件：`package/mtk/drivers/mt_hwifi/src/mt_wifi/hw_ctrl/hwifi_main.c`
> 目标函数：`hwifi_ser_handler`（行 2044-2050）
> 工具限制：未使用 Grep 工具，全部通过 Read 逐行读

---

## 调用链编号-1：hwifi_ser_handler 函数体

### 入口
**文件**: `package/mtk/drivers/mt_hwifi/src/mt_wifi/hw_ctrl/hwifi_main.c:2044-2050`

```c
int
hwifi_ser_handler(struct _RTMP_ADAPTER *pAd, u32 action, u32 status)
{
    struct mtk_mac_dev *mac_dev = pad_to_mac_dev(pAd);

    return mac_dev->ops->ser_handler(&mac_dev->hw, action, status);
}
```

### 调用者代码摘要
`hwifi_ser_handler` 是一个薄封装函数，接收三个参数：
- `pAd`：指向 `_RTMP_ADAPTER` 的主适配器结构指针（MTK 驱动核心结构）
- `action`：SER 动作码，类型 `u32`
- `status`：SER 状态/标志，类型 `u32`

### 关键变量
- `mac_dev`：通过 `pad_to_mac_dev(pAd)` 获取的 `struct mtk_mac_dev *`
- `ops->ser_handler`：`struct mtk_mac_hw_ops` 中的函数指针（`hwifi_mac.h:509`）

### 返回值处理
- 直接返回 `mac_dev->ops->ser_handler()` 的返回值，未做任何检查或转换

### 异常路径
- 如果 `mac_dev->ops` 为 NULL，会导致空指针解引用崩溃（**返回值未检查，错误被传播到调用者**）
- 如果 `pad_to_mac_dev` 返回 NULL（即 `ad->OS_Cookie` 或 `handle->mac_dev` 为 NULL），同样会导致空指针解引用
- 函数不做任何参数有效性检查，完全信任调用方传入的指针合法

### EXPORT_SYMBOL 标注
- **无**。`hwifi_ser_handler` 没有直接 EXPORT_SYMBOL
- 它通过 `arch_ops->ser_handler` 函数指针被间接暴露（见调用链编号-2）

---

## 调用链编号-2：arch_ops->ser_handler 注册点

### 入口
**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c:13423-13431`

```c
if (IS_HWIFI_INF(ad)) {
    arch_ops->hw_tx = hwifi_tx_data;
    arch_ops->mlme_hw_tx = hwifi_tx_mgmt;
#ifdef ERR_RECOVERY
    arch_ops->ser_handler = hwifi_ser_handler;
#endif /* ERR_RECOVERY */
} else
    MTWF_DBG(ad, DBG_CAT_HW, CATHW_PHY, DBG_LVL_ERROR,
        "Not support infType(=%d)\n", ad->infType);
```

### 条件编译
- **宏**: `#ifdef ERR_RECOVERY` —— 行 13426
- 如果未定义 `ERR_RECOVERY`，`arch_ops->ser_handler` 保持为 NULL（初始值为 0）
- 当前配置 **包含此宏**（因为 `asic_ser_handler` 在 `cmm_asic.c:4020` 也有 `#ifdef ERR_RECOVERY` 保护，且该函数被调用了）

### 调用者代码摘要
在 `mt7992_init` 函数（行 13479）内：
- 行 13484：获取 `arch_ops = hc_get_arch_ops(ctrl)`
- 行 13423-13431：判定 `IS_HWIFI_INF(ad)` 后注册函数指针
- `arch_ops` 是 `struct _RTMP_ARCH_OP` 类型（`cmm_asic.h:465-693`）

### 相关结构体
`RTMP_ARCH_OP` 中的 `ser_handler` 成员（`cmm_asic.h:681`）：
```c
INT (*ser_handler)(struct _RTMP_ADAPTER *pAd, u32 action, u32 status);
```

### 返回值处理
- 如果 `arch_ops->ser_handler` 为 NULL，`asic_ser_handler` 会调用 `AsicNotSupportFunc` 并返回 `NDIS_STATUS_FAILURE`（见调用链编号-3）

---

## 调用链编号-3：asic_ser_handler——中间分发层

### 入口
**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/cmm_asic.c:4020-4029`

```c
INT asic_ser_handler(struct _RTMP_ADAPTER *ad, u32 action, u32 status)
{
    RTMP_ARCH_OP *arch_ops = hc_get_arch_ops(ad->hdev_ctrl);

    if (arch_ops->ser_handler)
        return arch_ops->ser_handler(ad, action, status);

    AsicNotSupportFunc(ad, __func__);
    return NDIS_STATUS_FAILURE;
}
```

### 条件编译
- **宏**: `#ifdef ERR_RECOVERY` —— 行 4030（函数结束处，表示整个函数在此宏保护下）

### 调用者代码摘要
`asic_ser_handler` 是一个中间分发函数：
1. 从 `ad->hdev_ctrl` 获取 `arch_ops`
2. 检查 `arch_ops->ser_handler` 是否非 NULL
3. 如果非 NULL，调用它（此时会转发到 `hwifi_ser_handler`）
4. 如果为 NULL，打印"不支持"消息并返回 `NDIS_STATUS_FAILURE`

### 关键变量
- `arch_ops`：`ad->hdev_ctrl` 中保存的架构操作函数表

### 返回值处理
- 如果函数指针非 NULL，**直接透传** `ser_handler()` 的返回值，不做检查
- 如果函数指针为 NULL，返回 `NDIS_STATUS_FAILURE`（值为 1）

### 调用点汇总
`asic_ser_handler` 在整个代码库中被多处调用（通过 `mt7992_ser.c` 观察）：

**来自 mt7992_ser_1_0_v1（ser_mngr 状态机）：**
| 行号 | 动作 | 场景 |
|------|------|------|
| mt7992_ser.c:74 | `SER_ACTION_L1_START_END, 1` | L1 SER 开始 |
| mt7992_ser.c:113 | `SER_ACTION_IO_SWITCH, 0` | 关闭 IO 访问（遍历所有 pAd） |
| mt7992_ser.c:121 | `SER_ACTION_IO_SWITCH, 1` | 恢复 IO 访问（遍历所有 pAd） |
| mt7992_ser.c:175 | `SER_ACTION_SET_DMA_TK, 0` | 断开 DMA/Token |
| mt7992_ser.c:182 | `SER_ACTION_SET_DMA_TK, 1` | 恢复 DMA/Token |
| mt7992_ser.c:289 | `SER_ACTION_L1_START_END, 0` | L1 SER 结束 |
| mt7992_ser.c:495 | `SER_ACTION_SET_TRAFFIC, 0` | 停止流量 |
| mt7992_ser.c:505 | `SER_ACTION_SET_TRAFFIC, 1` | 恢复流量 |

**来自 ser_ack_event（ser_mngr.c:322）：**
| 行号 | 动作 | 场景 |
|------|------|------|
| ser_mngr.c:322 | `SER_ACTION_INT_TO_MCU, ack_event` | 向 MCU 发送 ACK 事件 |

**来自 mt7992_wf_subsys_reset（mt7992.c:11148）：**
| 行号 | 动作 | 场景 |
|------|------|------|
| mt7992.c:11148 | `SER_ACTION_HW_RESET, 0` | WF 子系统复位（`#ifdef WF_RESET_SUPPORT`） |

### 错误被静默消耗的地方
- `ser_ack_event` 调用 `asic_ser_handler(..., SER_ACTION_INT_TO_MCU, ...)` 后检查返回值，失败则打日志。但如果是其他调用点（如 SER 状态机遍历中的 IO_SWITCH 或 SET_DMA_TK），返回值未被记录或处理

---

## 调用链编号-4：pad_to_mac_dev——辅助函数

### 入口
**文件**: `package/mtk/drivers/mt_hwifi/src/mt_wifi/hw_ctrl/hwifi_main.c:36-42`

```c
static inline struct mtk_mac_dev *
pad_to_mac_dev(struct _RTMP_ADAPTER *ad)
{
    struct os_cookie *handle = ad->OS_Cookie;

    return handle->mac_dev;
}
```

### 调用者代码摘要
- 从 `ad->OS_Cookie` 获取 `struct os_cookie *`
- 返回其 `mac_dev` 字段（`struct mtk_mac_dev *`）

### 关键变量
- `os_cookie` 结构：OpenWrt 的 `net_device` 与 MTK 适配器之间的粘合结构
- `mac_dev` 字段类型：`struct mtk_mac_dev`（`hwifi_mac.h:543-548`）

### 异常路径
- 不检查 `ad`、`handle`、`handle->mac_dev` 是否为 NULL
- 如果任何一个为 NULL，函数返回 NULL 或崩溃

---

## 调用链编号-5：struct mtk_mac_dev 及 ops->ser_handler 结构体定义

### 入口
**文件**: `package/mtk/drivers/mt_hwifi/src/mt_wifi/include/os/hwifi_mac.h:487-528, 543-548`

`mtk_mac_dev` 结构体（行 543-548）：
```c
struct mtk_mac_dev {
    struct mtk_mac_hw_ops *ops;
    struct _RTMP_ADAPTER *ad;
    struct mtk_mac_phy mac_phy;
    struct mtk_mac_hw hw;
};
```

`mtk_mac_hw_ops.ser_handler` 成员（行 509）：
```c
int (*ser_handler)(struct mtk_mac_hw *hw, u32 action, u32 status);
```

### 文档注释（行 469-471）
```
@ser_handler: Called when wlan driver enable/disable CR access, write INT to MCU or
              or init/exit DMA and token.
```

### 关键变量
- `ops` 在 `mtk_mac_alloc_hw`（行 2101-2141）中通过参数传入，保存为 `mac_dev->ops = hw_ops`
- 实际 ops 来自 `connac_if.c:1272` 的全局 `struct mtk_mac_hw_ops hw_ops`

---

## 调用链编号-6：connac_if_ser_handler——最终硬件操作层

### 入口
**文件**: `package/mtk/drivers/mt_hwifi/src/wlan_hwifi/interface/connac_if.c:942-1009`

```c
connac_if_ser_handler(struct mtk_mac_hw *hw, u32 action, u32 status)
{
    struct mtk_hw_phy *hw_phy = hw->priv;
    struct mtk_hw_dev *hw_dev = hw_phy->hw_dev;
    struct mtk_bus_trans *trans = hw_dev->bus_trans;
    int ret;
    bool enable = status;

    switch (action) {
    case SER_ACTION_IO_SWITCH:
        ...
    case SER_ACTION_INT_TO_MCU:
        return mtk_bus_dma_int_to_mcu(trans, status);
    case SER_ACTION_SET_DMA_TK:
        ...
    case SER_ACTION_PAUSE_TRXQ:
        return 0;  // stub - included in bus_init flow
    case SER_ACTION_SET_DMA_SW_RXQ:
        return 0;  // stub - included in bus_init/exit flow
    case SER_ACTION_HW_RESET:
        return mtk_hdev_hw_reset(hw_dev);
    case SER_ACTION_L1_START_END:
        ...
    case SER_ACTION_SET_TRAFFIC:
        return mtk_hdev_set_traffic(hw_dev, enable);
    default:
        ...
        return -EOPNOTSUPP;
    }
}
```

### 注册点
**文件**: `package/mtk/drivers/mt_hwifi/src/wlan_hwifi/interface/connac_if.c:1291`
```c
.ser_handler = connac_if_ser_handler,
```
在 `struct mtk_mac_hw_ops hw_ops` 结构体初始化中注册（行 1272-1309）。
通过 `mtk_mac_alloc_hw(priv_sz, &hw_ops)`（行 1326）传入。

### 各 action 分支详解

| Action | 值 | 实现 | 调用点 |
|--------|-----|------|-------|
| `SER_ACTION_IO_SWITCH` | 0 | 设置/清除 `BUS_TRANS_FLAG_START` 位 | SER 状态机暂停/恢复 IO 访问 |
| `SER_ACTION_INT_TO_MCU` | 1 | `mtk_bus_dma_int_to_mcu(trans, status)` | ser_ack_event 向 MCU 发送确认 |
| `SER_ACTION_SET_DMA_TK` | 2 | `mtk_hdev_set_dma_tk(hw_dev, hw_phy, enable)` | 断开/恢复 DMA 和 Token |
| `SER_ACTION_PAUSE_TRXQ` | 3 | **stub** — 注释说包含在 bus_init 流程中 | 无实际操作 |
| `SER_ACTION_SET_DMA_SW_RXQ` | 4 | **stub** — 注释说包含在 bus_init/exit 流程中 | 无实际操作 |
| `SER_ACTION_HW_RESET` | 5 | `mtk_hdev_hw_reset(hw_dev)` | mt7992_wf_subsys_reset |
| `SER_ACTION_L1_START_END` | 6 | 设置/清除 `HWIFI_STATE_RESET` 状态位 | L1 SER 开始/结束 |
| `SER_ACTION_SET_TRAFFIC` | 7 | `mtk_hdev_set_traffic(hw_dev, enable)` | 暂停/恢复流量 |

### 条件编译
- `CONFIG_HWIFI_MD_COEX_SUPPORT`：在 `SER_ACTION_SET_DMA_TK` 启用时注册/注销 MD 共存信息（行 964-971）

### 返回值处理
- `SER_ACTION_IO_SWITCH`：返回 0，成功恒成立
- `SER_ACTION_INT_TO_MCU`：透传 `mtk_bus_dma_int_to_mcu` 返回值
- `SER_ACTION_SET_DMA_TK`：运行多重路径（enable/disable 分支不同），出错返回 `-EIO` 如果之前标记了 `HWIFI_STATE_RESET_FAILED`
- `SER_ACTION_HW_RESET`：透传 `mtk_hdev_hw_reset` 返回值
- `SER_ACTION_L1_START_END`：恒返回 0
- `SER_ACTION_SET_TRAFFIC`：透传 `mtk_hdev_set_traffic` 返回值
- `default`：返回 `-EOPNOTSUPP`（内核标准"操作不支持"错误码）

### 异常路径
- `switch` 没有 `case SER_ACTION_END`（值为 8），会落入 `default`，返回 `-EOPNOTSUPP`
- `SER_ACTION_SET_DMA_TK` enable 失败时，不会自动执行 disable 路径做回滚

---

## 调用链编号-7：SER 事件入口——mtk_rx_ser_event

### 入口
**文件**: `package/mtk/drivers/mt_hwifi/src/mt_wifi/hw_ctrl/hwifi_main.c:2731-2745`

```c
int
mtk_rx_ser_event(
    uint32_t chip_id,
    uint32_t ser_level,
    uint32_t ser_event,
    uint32_t hw_id)
{
#ifdef ERR_RECOVERY
    return ser_event_enq(chip_id, ser_level, ser_event, hw_id);
#else
    MTWF_DBG(NULL, DBG_CAT_HIF, CATHIF_HWIFI, DBG_LVL_ERROR, "ERR_RECOVERY OFF now.\n");
    return NDIS_STATUS_FAILURE;
#endif
}
EXPORT_SYMBOL(mtk_rx_ser_event);
```

### EXPORT_SYMBOL
- **符号边界**：`mtk_rx_ser_event` 被 `EXPORT_SYMBOL` 导出
- 调用方在外部模块（以太网驱动或网卡驱动，通过符号查找调用）

### 调用流
```
外部模块（eth driver）
  → mtk_rx_ser_event(chip_id, ser_level, ser_event, hw_id)  [hwifi_main.c:2731]
    → ser_event_enq(chip_id, ser_level, ser_event, hw_id)    [ser_mngr.c:86-123]
      → 分配 event_cb，加入 event_q
      → RTCMDUp(&ser_task) 唤醒 SER 任务线程
```

### 条件编译
- **宏**: `#ifdef ERR_RECOVERY`（行 2738）—— 如果未定义，直接返回失败

---

## 调用链编号-8：SER 任务调度与状态机派发

### 入口
**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/ser_mngr/ser_mngr.c`

```
ser_mngr_ctrl_task (行 867)        ← SER 内核任务线程
  → ser_action (行 844)             ← 从 event_q 出队
    → ser_handler (行 763)          ← 查 ser_tbl 获取芯片特定 handler
      → mt7992_ser_1_0_v1 (行 27)   ← MT7992 芯片 L1 SER 状态机
        → 多次调用 asic_ser_handler()  ← 回到调用链编号-3
```

### SER 状态机（mt7992_ser_1_0_v1，文件 mt7992_ser.c:27-536）

状态机通过 `ser_tbl`（ser_mngr.c:33-76）注册，MT7992 的 handler 链：
```
ser_tbl[chip_id=0x7992] {
    .ser_1_0 = mt7992_ser_1_0_v1,
    .ser_0_5 = mt7992_ser_0_5_v1,
    .ser_0_0 = mt7992_ser_0_0_v1,
    .ser_10_0 = mt7992_ser_10_0_v1,
    .fe_fe_reset = mt7992_fe_reset,
    .fe_fe_wdma_reset = mt7992_fe_wdma_reset,
}
```

### 条件编译
- 整个 ser_mngr.c 在 `#ifdef ERR_RECOVERY`（行 31）保护下
- MT7992 的 SER 文件在 `#ifdef MT7992`（行 19）和 `#ifdef ERR_RECOVERY`（行 26）保护下
- `MTK_FE_RESET_RECOVER`：启用 FE（以太网/前端）协同复位路径（行 136-146, 308-320）

---

## 调用链编号-9：arch_ops->ser_handler 完整体系（双重 ops 模型）

整个调用链展示了一种 **双重 ops 模型**：

```
上层（wlan driver / ser_mngr）
  │
  └─→ asic_ser_handler(ad, action, status)          ← cmm_asic.c:4020
        │  [通用 ASIC 层，属于 mt_wifi7 模块]
        │
        └─→ arch_ops->ser_handler(ad, action, status)  ← 函数指针
              │  [arch_ops 属于 hdev_ctrl，注册点 mt7992.c:13427]
              │
              └─→ hwifi_ser_handler(pAd, action, status)  ← hwifi_main.c:2044
                    │  [薄封装层，属于 mt_hwifi 模块]
                    │  功能：将 `_RTMP_ADAPTER *` 转换为 `mtk_mac_hw *`
                    │
                    └─→ mac_dev->ops->ser_handler(&mac_dev->hw, action, status)
                          │  [mac_dev->ops 属于 mtk_mac_hw_ops，注册点 connac_if.c:1291]
                          │
                          └─→ connac_if_ser_handler(hw, action, status)  ← connac_if.c:942
                                │  [硬件抽象层，最终操作 DMA/总线/复位]
                                │
                                └─→ 各 action 对应函数：
                                      ├─ mtk_bus_dma_int_to_mcu()
                                      ├─ mtk_hdev_set_dma_tk()
                                      ├─ mtk_hdev_hw_reset()
                                      ├─ mtk_hdev_set_traffic()
                                      └─ ...
```

### 设计目的
- **模块隔离**：`mt_wifi7`（通用 WiFi 核心）与 `mt_hwifi`（MediaTek 硬件抽象层）通过两个中间层解耦
- **符号绕过 GPL**：`mt_wifi_cmn.ko`（GPL）→ `mtk_warp.ko` → `mt_wifi.ko`（有源码）→ `mtk_hwifi.ko` 的加载顺序要求接口通过函数指针而非直接符号调用
- **双重视角**：`arch_ops` 是"芯片架构"的操作表，`mac_dev->ops` 是"MAC 设备"的操作表

---

## 调用链编号-10：SER_ACTION 枚举定义

### 入口
**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/hw_ctrl/ser_cmm.h:21-31`

```c
enum SER_ACTION {
    SER_ACTION_IO_SWITCH      = 0,  // 切换 IO 访问（开/关 CR 读写）
    SER_ACTION_INT_TO_MCU     = 1,  // 向 MCU 发送中断事件
    SER_ACTION_SET_DMA_TK     = 2,  // 设置 DMA/Token（开/关）
    SER_ACTION_PAUSE_TRXQ     = 3,  // 暂停 TRX 队列（stub）
    SER_ACTION_SET_DMA_SW_RXQ = 4,  // 设置 DMA 软 RX 队列（stub）
    SER_ACTION_HW_RESET       = 5,  // 硬件复位
    SER_ACTION_L1_START_END   = 6,  // L1 SER 开始/结束状态标记
    SER_ACTION_SET_TRAFFIC    = 7,  // 设置流量（开/关）
    SER_ACTION_END,                 // 边界标记
};
```

---

## 全局条件编译宏清单

| 宏名 | 出现文件 | 影响 |
|------|---------|------|
| `ERR_RECOVERY` | ser_mngr.c, mt7992_ser.c, cmm_asic.c, hwifi_main.c:2738, mt7992.c:13426 | 控制整个 SER 恢复功能的编译。**未定义则整个 SER 路径不存在** |
| `WF_RESET_SUPPORT` | mt7992.c:11145 | 控制 WF 子系统复位和心跳检测 |
| `MT7992` | mt7992_ser.c:19 | 芯片选择宏，控制 MT7992 专用文件 |
| `CONFIG_HWIFI_MD_COEX_SUPPORT` | connac_if.c:964 | MD 共存注册 |
| `MTK_FE_RESET_RECOVER` | ser_mngr.c:308, mt7992_ser.c:136 | 前端（以太网）协同复位 |
| `CONFIG_ATE` | mt7992_ser.c:56 | ATE 测试模式 |

---

## 函数指针注册位置汇总

| 函数指针 | 结构体 | 注册文件 | 注册行号 | 实现函数 |
|---------|--------|---------|---------|---------|
| `arch_ops->ser_handler` | `RTMP_ARCH_OP` | `mt7992.c` | 13427 | `hwifi_ser_handler` |
| `mac_dev->ops->ser_handler` | `mtk_mac_hw_ops` | `connac_if.c` | 1291 | `connac_if_ser_handler` |

---

## 闭源/未在本仓库实现的函数

| 函数名 | 说明 |
|--------|------|
| `mtk_bus_dma_int_to_mcu()` | connac_if.c:960 调用。属于 bus_trans 层，在 `mtk_hwifi` 或 `warp_driver` 模块中 |
| `mtk_hdev_set_dma_tk()` | connac_if.c:963/973 调用。硬件 DMA/Token 设置，在 `mtk_hwifi` 模块中 |
| `mtk_hdev_hw_reset()` | connac_if.c:991 调用。硬件复位，在 `mtk_hwifi` 模块中 |
| `mtk_hdev_set_traffic()` | connac_if.c:1002 调用。流量控制，在 `mtk_hwifi` 模块中 |
| `hc_get_arch_ops()` | 返回 `hdev_ctrl` 中的 `arch_ops` 指针。在 `mt_hwifi` 模块中 |
| `hc_get_chip_ops()` | 获取芯片操作表。在 `mt_hwifi` 模块中 |
| `hc_is_sw_sta_enable()` | STA 软件路径检测。在 `mt_hwifi` 模块中 |

注意：`connac_if.c` 有两个副本（`mt_wifi7/src/wlan_hwifi/` 和 `mt_hwifi/src/wlan_hwifi/`），追溯时读取的是 `mt_hwifi` 路径下的副本。

---

## 错误被静默消耗的地方

1. **hwifi_main.c:2049**: `mac_dev->ops->ser_handler()` 的返回值**未在 hwifi_ser_handler 层做任何检查**，直接透传给 `asic_ser_handler`，再由 `asic_ser_handler` 透传给 SER 状态机
2. **cmm_asic.c:4024**: `arch_ops->ser_handler(ad, action, status)` 的返回值被直接 return，除非函数指针为 NULL 则打 `AsicNotSupportFunc`
3. **mt7992_ser.c 中的 SER 状态机多次调用 `asic_ser_handler`**（行 74, 113, 121, 175, 182, 289, 495, 505）——这些调用的返回值**大部分被忽略**。只有个别路径（如行 495 的 `SER_ACTION_SET_TRAFFIC`）检查了返回值
4. **ser_mngr.c:322**: `SER_ACTION_INT_TO_MCU` 的返回值被检查，失败时打错误日志——但不影响 SER 状态机继续执行

---

## 返回值隔代追踪

`asic_ser_handler(ad, action, status)` 的返回值追溯：

| 调用者 | 是否检查返回值 | 如何处理 |
|--------|--------------|----------|
| mt7992_ser.c:74 L1_START_END=1 | 否 | 忽略 |
| mt7992_ser.c:113 IO_SWITCH=0 | 否 | 忽略 |
| mt7992_ser.c:121 IO_SWITCH=1 | 否 | 忽略 |
| mt7992_ser.c:175 SET_DMA_TK=0 | 是 (ret=) | 如果 ret 非零则跳转错误处理 |
| mt7992_ser.c:182 SET_DMA_TK=1 | 是 (ret=) | 如果 ret 非零则跳转错误处理 |
| mt7992_ser.c:289 L1_START_END=0 | 否 | 忽略 |
| mt7992_ser.c:495 SET_TRAFFIC=0 | 是 (if) | 失败则打日志 |
| mt7992_ser.c:505 SET_TRAFFIC=1 | 是 (if) | 失败则打日志 |
| ser_mngr.c:322 INT_TO_MCU | 是 (if) | 失败则打日志 |
| mt7992.c:11148 HW_RESET=0 | 是（通过调用者） | mt7992_wf_subsys_reset 返回值传递到上层 |

---

## 涉及的其他模块

| 模块名 | 路径 | 关系 |
|--------|------|------|
| `mt_wifi7`（通用核心） | `package/mtk/drivers/mt_wifi7/` | 提供 `asic_ser_handler`、SER 状态机、芯片初始化 |
| `mt_hwifi`（硬件抽象层） | `package/mtk/drivers/mt_hwifi/` | 提供 `hwifi_ser_handler` 封装层、`connac_if_ser_handler` 硬件操作 |
| `warp_driver`（WARP/WED） | `package/mtk/drivers/mt_wifi7/src/warp_driver/` | 提供总线传输和 DMA 操作（`mtk_bus_dma_int_to_mcu` 等） |
| `warp_driver`（mt_hwifi） | `package/mtk/drivers/mt_hwifi/src/warp_driver/` | mt_hwifi 版本的总线传输（同族但副本不同） |
| 外部模块（eth driver） | `package/network/` 或 `target/linux/` | 通过 `EXPORT_SYMBOL(mtk_rx_ser_event)` 调用 SER 入口 |

---

## 文件遍历记录

本次追溯过程中读取的文件及已读行号范围：

| 文件 | 行号范围 | 用途 |
|------|---------|------|
| `mt_hwifi/.../hw_ctrl/hwifi_main.c` | 1-2745（全部） | 主入口文件，包含 hwifi_ser_handler |
| `mt_hwifi/.../include/os/hwifi_main.h` | 1-66（全部） | hwifi_ser_handler 声明 |
| `mt_hwifi/.../include/os/hwifi_mac.h` | 1-684（全部） | mtk_mac_hw_ops 结构体定义 |
| `mt_hwifi/.../include/hw_ctrl/hdev/hdev.h` | 1-45（全部） | hdev 头文件 |
| `mt_wifi7/.../chip/mt7992/mt7992.c` | 11130-11178, 13410-13489 | ser_handler 注册点和 wf_subsys_reset |
| `mt_wifi7/.../hw_ctrl/cmm_asic.c` | 4020-4029 | asic_ser_handler 定义 |
| `mt_wifi7/.../hw_ctrl/ser_mngr/ser_mngr.c` | 1-959（全部） | SER 管理器（状态机、事件队列、任务线程） |
| `mt_wifi7/.../chip/mt7992/mt7992_ser.c` | 1-150 | MT7992 SER 状态机 |
| `mt_wifi7/.../include/hw_ctrl/ser_cmm.h` | 1-33（全部） | SER_ACTION 枚举定义 |
| `mt_wifi7/.../include/hw_ctrl/cmm_asic.h` | 465-693 | RTMP_ARCH_OP 结构体 |
| `mt_hwifi/.../wlan_hwifi/interface/connac_if.c` | 942-1009, 1250-1342 | connac_if_ser_handler 定义和注册 |
| `mt_hwifi/.../include/hw_ctrl/hdev/hdev_basic.h` | 169 | arch_ops 成员位置 |
