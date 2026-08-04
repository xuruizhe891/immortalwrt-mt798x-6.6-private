# struct mtk_eth 字段地图（反向契约推导，2026-07-11）

> 来源：pre-nuclear 仓库 `docs/archive/MTK_ETH_SOC_DeepRead_2026-06-18-段①架构数据通路复位.md` §A.1.1
> 方法：从 `mtk_eth_dbg.c`、`mtk_eth_reset.c`、`nf_hnat_mtk.h` 等客户端代码反向推导
> 注意：行号为2026-06-18时的行号，当前代码可能有偏移。仅作索引，不作精确引用。

## struct mtk_eth（驱动顶层句柄）

代表整个 Frame Engine + N 个 GMAC 的运行时实例。MT7988 上对应 `0x15100000` 起的 `0x80000` 字节寄存器窗。一颗 SoC 一个实例。

| 字段 | 类型 | 来源行号（参考） | 用途 |
|------|------|-----------------|------|
| `dev` | `struct device *` | dbg.c:874 | OF/DT 设备指针 |
| `fq_ring` | `struct mtk_fq_ring`（含 `phy_scratch_ring`、`scratch_ring`） | dbg.c:1391-1394 | QDMA 硬件 free queue scratch ring |
| `hwlro` | bool/int | dbg.c:2453 | 硬件 LRO 开关 |
| `mii_bus` | `struct mii_bus *` | dbg.c:467 | MDIO 总线，含 `mdio_lock` |
| `pending_work` | `struct work_struct` | reset.c:76 | SER/强制复位的延迟工作项 |
| `qdma_shaper` | 含 `speed[64]`、`refcnt[64]`、`threshold` | dbg.c:74-76 | 64 个 QDMA TX queue 的 PPPQ 硬件路径速率/引用计数/阈值 |
| `reset` | 复合（含 `force` atomic_t、`netdevice_notifier`、`event` u32、`monitor_work`、hang_counters） | dbg.c:794, reset.c:42 | SER/强制复位状态 + WiFi↔ETH notifier |
| `rx_ring[]` | `struct mtk_rx_ring [MTK_MAX_RX_RING_NUM]` | dbg.c:1432 | 多 RX 环（含 RSS/HWLRO 子环） |
| `soc` | `const struct mtk_soc_data *` | dbg.c:122 | 平台/版本能力描述 |
| `state` | `unsigned long`（位图） | reset.c:74 | FSM 标志位（`MTK_RESETTING`等） |
| `tx_ring` | `struct mtk_tx_ring` | dbg.c:1341 | 单一 TX 环（QDMA 主环） |

## reset 子结构（复位相关字段展开）

```c
struct {
    struct delayed_work    monitor_work;      // DMA hang 检测定时器
    struct notifier_block  netdevice_notifier; // WiFi↔ETH 复位通知
    atomic_t               force;             // 门控：非0才允许复位（默认0）
    u32                    event;             // MTK_FE_STOP_TRAFFIC / MTK_FE_START_RESET
    u8                     wdma_hang_count[3];
    u8                     qdma_hang_count;
    u32                    wdidx[3];
    bool                   rstctrl_eth;
    // ... 其他 hang 计数器
} reset;
```

## reset.event 枚举值速查

| 事件值 | 宏名 | 触发场景 | 影响 |
|--------|------|---------|------|
| `0x2000` | `MTK_FE_START_RESET` | echo 1/2 > reset, WDMA Tx hang | 复位 FE+PPE+WDMA0/1/2，有 `wait_ack_done` 阻塞 |
| `0x2005` | `MTK_FE_STOP_TRAFFIC` | QDMA/GMAC/GDM/CDMA/ADMA hang | 复位 FE+PPE，**不复位 WDMA0/1/2**，无 `wait_ack_done` |

## 参考

深读报告原文在 pre-nuclear 仓库：
`docs/archive/MTK_ETH_SOC_DeepRead_2026-06-18-段①架构数据通路复位.md`
包含 `struct mtk_mac`、`struct mtk_soc_data`、`struct mtk_reg_map` 的字段地图。
