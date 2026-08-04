# MCU 命令发送通用路径（12层到 writel）

> 验证日期：2026-07-15（初版）/ 2026-07-15（补全）
> 适用范围：所有 MtCmd*/UniCmd* 系列函数
> 验证来源：20260712-mt7992-区域1 报告第二十九节 + 逐层源码验证
> 补全内容：mcu_wm_tx 中的 mtk_hw_write_mcu_txd 步骤、pci_dma_tx_queue_skb_raw 中的 dma_map_single + pci_dma_add_buf 步骤

## 完整调用链

```
上层函数（如 switch_channel、UniCmdChannelSwitch 等）
└── AndesSendCmdMsg (hdev_ctrl.c:147)
    └── hdev_ops->mcu_tx → hwifi_mcu_tx (hwifi_main.c:1269)
        └── mac_dev->ops->mcu_tx → mtk_ge_mcu_tx (mac_ops.c:295)
            └── mtk_mcu_tx (mcu.c:330)
                └── mtk_mcu_tx_nocheck (mcu.c:268)
                    └── mcu_send_message (mcu.c:177)
                        └── _mcu_msg_send (mcu.c:162)
                            └── mcu_entry->ops->tx → mcu_wm_tx (mcu_wm.c:764)
                                ├── mtk_hw_write_mcu_txd (hw_ops.h:100) ← 写入 MCU TX 描述符
                                │   └── dev->hw_ops.write_mcu_txd_uni_cmd → 实际写入 TXD 结构体字段
                                └── mtk_bus_dma_tx_mcu_queue (bus.h:758)
                                    └── trans->dma_ops->tx_mcu_queue
                                        └── pci_dma_tx_mcu_queue (mtk_pci_dma.c:2418)
                                            └── pci_dma_tx_queue_skb_raw (mtk_pci_dma.c:2381)
                                                ├── dma_map_single ← DMA 映射 skb 数据到物理地址
                                                ├── pci_dma_add_buf ← 将 DMA 地址+长度填入 descriptor ring
                                                └── pci_dma_kick_queue (mtk_pci_dma.c:1116)
                                                    └── bus_write (bus.h:625)
                                                        └── bus->io_ops->wr
                                                            └── pci_io_write (mtk_pci_dma.c:49)
                                                                └── writel(val, bus_to_regs(hw) + offset)
                                                                    ← 写入 PCIe WFDMA CIdx 寄存器
```

## 各层文件位置

| 层 | 函数 | 文件 | 行号 | 作用 |
|---|---|---|---|---|
| 1 | AndesSendCmdMsg | hw_ctrl/hdev_ctrl.c | 147 | 命令发送入口，路由到 hwifi 层 |
| 2 | hwifi_mcu_tx | hw_ctrl/hwifi_main.c | 1269 | HWIFI 适配层，构建 mcu_msg 结构体 |
| 3 | mtk_ge_mcu_tx | wlan_hwifi/mac_ops.c | 295 | MAC ops 分派，薄封装 |
| 4 | mtk_mcu_tx | wlan_hwifi/mcu/mcu.c | 330 | MCU 核心发送，选择 MCU 路径 |
| 5 | mtk_mcu_tx_nocheck | wlan_hwifi/mcu/mcu.c | 268 | 分配 skb，调用 mcu_send_message |
| 6 | mcu_send_message | wlan_hwifi/mcu/mcu.c | 177 | 加锁，调用 _mcu_msg_send，等待响应 |
| 7 | _mcu_msg_send | wlan_hwifi/mcu/mcu.c | 162 | 分配序列号，调用 mcu_entry->ops->tx |
| 8 | mcu_wm_tx | wlan_hwifi/mcu/mcu_wm.c | 764 | WM MCU 发送：写 TXD + DMA 入队 |
| 9 | mtk_hw_write_mcu_txd | wlan_hwifi/hw_ops.h | 100 | 写入 MCU TX 描述符结构体字段 |
| 10 | pci_dma_tx_mcu_queue | wlan_hwifi/bus/mtk_pci_dma.c | 2418 | 选择 TX 队列，调用 skb_raw |
| 11 | pci_dma_tx_queue_skb_raw | wlan_hwifi/bus/mtk_pci_dma.c | 2381 | DMA 映射 + 填入 descriptor ring |
| 12 | pci_dma_kick_queue | wlan_hwifi/bus/mtk_pci_dma.c | 1116 | 写入 CIdx 寄存器，触发 DMA |
| 13 | pci_io_write → writel | wlan_hwifi/bus/mtk_pci_dma.c | 49 | 最终 PCIe MMIO 写入 |

## 结论

所有 MCU 命令（MtCmd*/UniCmd*）最终汇聚到 writel → PCIe WFDMA CIdx 寄存器。无一处闭源。

