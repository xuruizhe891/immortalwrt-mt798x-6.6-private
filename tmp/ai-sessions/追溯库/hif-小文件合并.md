# 追溯：hif/ 小文件合并

> 追溯日期：2026-07-11
> 目标分支：`main`
> 范围：`package/mtk/drivers/mt_wifi7/src/mt_wifi/hif/` 下两个小文件

---

## 文件 1：`cmm_mac_pci.c`（67 行）

### 概览

PCI 平台的 MAC 层辅助函数，面向 STA（站点）模式下的电源管理和 TX 描述符调试。全文件受 `#ifdef RTMP_MAC_PCI` 保护。

### 函数清单

| 函数 | 行号 | 说明 |
|---|---|---|
| `dump_txd()` | 30–41 | 打印 TXD（发送描述符）各字段：SDPtr0/1、SDLen0/1、LastSec0/1、DMADONE、Burst。纯调试用途。 |
| `RT28xxPciStaAsicWakeup()` | 51–55 | PCI STA 唤醒。调用 `RTMPOffloadPm()` 进入 `EXIT_PM_STATE`。受 `CONFIG_STA_SUPPORT` 控制。 |
| `RT28xxPciStaAsicSleepAutoWakeup()` | 58–64 | PCI STA 自动唤醒睡眠。调用 `RTMPOffloadPm()` 进入 `ENTER_PM_STATE`。同样受 `CONFIG_STA_SUPPORT` 控制。 |

### 编译条件

- 外层：`#ifdef RTMP_MAC_PCI` — 整个文件
- 内层：`#ifdef CONFIG_STA_SUPPORT` — STA PM 函数

### 依赖

- `rt_config.h`（MTK 驱动公共头文件）

### 合并建议

可被 `hif_pci.c` 吸收。具体：
- `dump_txd()` → 放入 `hif_pci.c` 中 `dump_rxd()` 系列附近，作为 TX/RX 调试对
- `RT28xxPciStaAsicWakeup/SleepAutoWakeup()` → 放入同文件的 PM 相关区域（前提是目标文件已包含 `RTMP_MAC_PCI` 区域，或改为无条件编译）

**影响**：无外部引用变化，函数均为文件内 static 级（未显式 static，但未在任何头文件声明）。

---

## 文件 2：`hif_pci.c`（230 行）

### 概览

PCI HIF（主机接口）层的核心小件，包含 RX 描述符调试、中断处理分派、TX 资源管理三组功能。

### 函数清单

#### RX 描述符调试（3 个）

| 函数 | 行号 | 说明 |
|---|---|---|
| `dump_rxd()` | 25–33 | 基础 RXD 打印：SDPtr0/1、SDLen0/1、LastSec0/1、DDONE。 |
| `dump_rxd_debug()` | 35–43 | 详细 RXD 打印，额外输出 QID/DIDX/CIDX/SW_INFO。 |
| `dump_rxd_wed()` | 45–61 | WED（WiFi EDMA）路径的 RXD 打印，按 DW0–DW3 四字输出原始值。 |

#### 中断处理（6 个）

| 函数 | 行号 | 说明 |
|---|---|---|
| `pci_handle_msi_irq()` | 64–112 | MSI 中断处理。区分主片/从片（`is_main`），按 MSI message 号（IRQ0–7）分发到 `isr` / `msi_isr_message3` / `msi_isr_message4` / `msi_isr_message2_pcie1` 等回调。受 `CONFIG_WIFI_MSI_SUPPORT` 控制。 |
| `pci_handle_irq()` | 119–124 | 传统 INTx 中断处理，直接调用 `isr`。 |
| `pci_handle_multi_irq()` | 130–135 | 多中断第一路，调用 `multi_isr`。受 `MULTI_INTR_SUPPORT` 控制。 |
| `pci_handle_multi_irq_2nd()` | 140–145 | 多中断第二路，调用 `multi_isr_2nd`。 |
| `pci_handle_multi_irq_3rd()` | 150–155 | 多中断第三路，调用 `multi_isr_3rd`。 |
| `pci_handle_multi_irq_4th()` | 160–165 | 多中断第四路，调用 `multi_isr_4th`。 |

#### TX 资源管理（5 个）

| 函数 | 行号 | 说明 |
|---|---|---|
| `pci_get_tx_resource_free_num_nolock()` | 171–183 | 计算 TX 环空闲描述符数量（环形缓冲减法，无锁）。 |
| `pci_inc_resource_full_cnt()` | 188–194 | 递增 TX 环满计数。 |
| `pci_dec_resource_full_cnt()` | 197–203 | 递减 TX 环满计数。 |
| `pci_get_resource_state()` | 207–213 | 读取 TX 环状态位（`test_bit(0)`）。 |
| `pci_set_resource_state()` | 218–229 | 设置/清除 TX 环状态位（`set_bit` / `clear_bit`），`TX_RING_LOW` 时置位。 |

### 编译条件

- `CONFIG_WIFI_MSI_SUPPORT`：包围 `pci_handle_msi_irq`
- `MULTI_INTR_SUPPORT`：包围 multi_irq 系列（4 个函数）
- 其余函数无条件编译

### 依赖

- `rt_config.h`、`common/link_list.h`、`multi_hif.h`
- `mac_mt/fmac/mt_fmac.h`（仅在 `RX_RPS_SUPPORT` 下）

### 合并建议

作为接收方，从 `cmm_mac_pci.c` 移入的函数应放置于：
- `dump_txd()` → 放在 `dump_rxd()`（行 25）之前，形成 TXD/RXD 调试块
- PM 函数（`RT28xxPciStaAsicWakeup/SleepAutoWakeup`） → 放在文件末尾，单独用 `#ifdef CONFIG_STA_SUPPORT` 保护

---

## 合并后目标文件结构建议

```
hif_pci.c (合并后)

1.  License / includes            // 保留原 hif_pci.c 的头文件，追加 cmm_mac_pci.c 所需的 stdarg 等
2.  dump_txd()                    // 从 cmm_mac_pci.c 移入
3.  dump_rxd() / dump_rxd_debug() / dump_rxd_wed()
4.  pci_handle_msi_irq()          // #ifdef CONFIG_WIFI_MSI_SUPPORT
5.  pci_handle_irq()
6.  pci_handle_multi_irq_*()      // #ifdef MULTI_INTR_SUPPORT
7.  pci_get_tx_resource_free_num_nolock()
8.  pci_inc/dec_resource_full_cnt()
9.  pci_get/set_resource_state()
10. RT28xxPciStaAsicWakeup/SleepAutoWakeup()   // #ifdef CONFIG_STA_SUPPORT
```

---

## 注意事项

1. **`#ifdef RTMP_MAC_PCI`**：`cmm_mac_pci.c` 的整个文件被此宏保护，而 `hif_pci.c` 没有这一层。合并后如果仍需保持条件编译，需要在 `hif_pci.c` 中对应区域加 `#ifdef RTMP_MAC_PCI` / `#endif`。
2. **函数链接属性**：当前所有函数未显式声明 `static`，但也不在任何头文件中声明。合并时无需调整外部接口。
3. **`mmiowb()` 兼容性**：`cmm_mac_pci.c` 有一段内核版本宏（`KERNEL_VERSION(5,4,0)`）定义空 `mmiowb()`，合并时需保留。
4. **`dump_txd()` 的 `TXD_STRUC`**：确认此结构体在合并后的文件中已可见（通过 `rt_config.h` 间接包含，应无问题）。
