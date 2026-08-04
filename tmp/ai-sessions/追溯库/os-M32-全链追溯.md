# OS-M32 全链追溯报告：warp_proxy plug_in 层

- **追溯时间**：2026-07-11
- **源路径**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/warp_proxy/`
- **涉及文件**：6 个源文件 + 7 个头文件
- **总代码行数**：6 个 .c = 116 + 122 + 117 + 120 + 120 + 782 = **1377 行**
- **WiFi 框架**：mt_wifi7（另存 mt_hwifi 副本，结构完全一致）

---

## 目录

1. [文件清单与结构](#1-文件清单与结构)
2. [跨芯片模式对比](#2-跨芯片模式对比)
3. [条件编译全分支](#3-条件编译全分支)
4. [调用链追踪](#4-调用链追踪)
   - 4.1 模块入口 → 钩子注册
   - 4.2 SYS_UP → 驱动探测
   - 4.3 芯片初始化（外部调用者）
   - 4.4 TX/RX 数据路径
   - 4.5 ISR / SER / HB / DMA 控制路径
   - 4.6 IO 代理路径
   - 4.7 FW 命令通知路径
5. [有源码（<warp.h> API 表面）](#5-有源码-warph-api-表面)
6. [调用链汇总表](#6-调用链汇总表)

---

## 1. 文件清单与结构

### 源代码文件（6 个）

| # | 文件 | 行数 | 角色 |
|---|------|------|------|
| 1 | `chips/warp_wifi_mt7615.c` | 116 | MT7615 芯片适配 |
| 2 | `chips/warp_wifi_mt7915.c` | 122 | MT7915 芯片适配 |
| 3 | `chips/warp_wifi_mt7916.c` | 117 | MT7916 芯片适配 |
| 4 | `chips/warp_wifi_mt7981.c` | 120 | MT7981 芯片适配 |
| 5 | `chips/warp_wifi_mt7986.c` | 120 | MT7986 芯片适配 |
| 6 | `warp_proxy.c` | 782 | 代理主逻辑、钩子系统、client_* 实现 |

### 头文件依赖链

```
warp_proxy.c
 ├── warp_proxy.h                   ← 本地：client_* 函数声明 + 通用宏
 │    ├── <rt_config.h>             ← RTMP 配置（mt_wifi 框架）
 │    ├── <rtmp_comm.h>             ← RTMP 公共结构
 │    ├── <rt_os_util.h>            ← RTMP OS 工具
 │    ├── <rt_os_net.h>             ← RTMP 网络层
 │    ├── <hdev/hdev_basic.h>       ← HDEV 抽象（含 hc_get_* 系列）
 │    ├── <os/rt_linux_txrx_hook.h> ← mt_wlan_hook 框架
 │    ├── <wifi_sys_notify.h>       ← 系统通知
 │    ├── <mcu/andes_core.h>        ← MCU 核心定义
 │    ├── <mcu/mt_cmd.h>            ← FW 命令
 │    └── <warp_wifi.h>             ← 闭源？但文件存在，定义 wifi_hw/wifi_ops
 ├── <rtmp_def.h>                   ← RTMP 基本定义
 └── <warp.h>                       ← == 主有源码 ==
      ├── wdma.h / wed.h / warp_wifi.h / warp_info.h
      ├── warp_bus.h / warp_utility.h / warp_platform.h
      └── mcu/warp_wo.h / warp_woctrl.h / warp_cmd.h / warp_msg.h

chips/warp_wifi_mtXXXX.c
 ├── warp_wifi_mtXXXX.h            ← 芯片级寄存器映射
 │    ├── <rt_config.h> / <rtmp_comm.h> ...
 │    ├── <wifi_sys_notify.h> / <mcu/andes_core.h> / <mcu/mt_cmd.h>
 │    ├── "chip/mtXXXX_cr.h"       ← 芯片 CR 寄存器定义（OPEN，来自 SDK）
 │    ├── "token.h"                ← Token RX DMA 声明
 │    └── "mac_mt/fmac/mt_fmac.h"  ← MAC FMAC 层（MT7915/16/7981/7986）
 │       └── 或 "mac_mt/dmac/mt_dmac.h"（MT7615）
 ├── "../warp_proxy.h"             ← 上层代理头文件
 └── <warp.h>                      ← == 主有源码 ==
```

---

## 2. 跨芯片模式对比

所有 5 个 chip 文件遵循相同的三段式模板，但在寄存器地址和功能标志上有代际差异。

### 2.1 公共模板

```
static void mtXXXX_fbuf_init(u8 *fbuf, u32 pkt_pa, u32 tkid)     // TX 描述符初始化
static struct wifi_ops mtXXXX_jedi_ops = { ... }                   // 操作表绑定
void mtXXXX_chip_specific_get(struct wifi_hw *hw) { ... }          // 硬件参数填充
u32  mtXXXX_warp_register_client(struct wifi_hw *hw)               // 注册入口
     { return warp_register_client(hw, &mtXXXX_jedi_ops); }
```

### 2.2 关键差异矩阵

| 特性 | MT7615 | MT7915 | MT7916 | MT7981 | MT7986 |
|------|--------|--------|--------|--------|--------|
| **TXD 结构** | `TMAC_TXD_L`（legacy） | `struct txd_l` | `struct txd_l` | `struct txd_l` | `struct txd_l` |
| **TXD 初始化方式** | 逐字段赋值 | 位域掩码 | 位域掩码 | 位域掩码 | 位域掩码 |
| **WPDMA_OFFSET** | 0x4000 | 0xd7000 | 0xd7000 | 0x0 | 0x0 |
| **int_sta 方式** | `MT_INT_SOURCE_CSR`（绝对） | `MT_INT_SOURCE_CSR`（绝对） | `MT_INT_SOURCE_CSR`（绝对） | `WF_WFDMA_* - base_phy_addr`（相对） | `WF_WFDMA_* - base_phy_addr`（相对） |
| **int_ser** | `MT_MCU_INT_EVENT`（宏） | `WIFI_MCU_INT_EVENT`（宏） | `WIFI_MCU_INT_EVENT`（宏） | 相对地址 | 相对地址 |
| **rx_dma_glo_cfg** | [错误] 无（注释掉） | [正确] | [正确] | [正确] | [正确] |
| **rx data rings** | [错误] 无 | [正确] 2 个（ring0/1） | [正确] 2 个（ring4/5） | [正确] 2 个（ring4/5） | [正确] 2 个（ring4/5） |
| **MSI 中断位** | 固定编号 (bit 4/5/1/16/17) | WF_WFDMA_EXT_WRAP_CSR_*_SHFT | WF_WFDMA_HOST_DMA0_*_SHFT | WF_WFDMA_HOST_DMA0_*_SHFT | WF_WFDMA_HOST_DMA0_*_SHFT |
| **dbdc_mode** | [错误] | [错误] | [错误] | [正确] true | [正确] true |
| **update_wo_rxcnt** | [正确] | [正确] | [错误] | [正确] | [正确] |
| **do_wifi_reset** | [错误] | [错误] | [错误] | [错误] | [正确] |

### 2.3 条件编译差异

| 条件 | MT7615 | MT7915 | MT7916 | MT7981 | MT7986 |
|------|--------|--------|--------|--------|--------|
| `ERR_RECOVERY` 相关宏 | `.h` 中有定义 | `.h` 中有定义 | `.h` 中有定义（更完整） | 无 | 无 |

MT7615 和 MT7915/16 在 `.h` 中定义了 `WIFI_MCU_INT_EVENT` 和 `WIFI_TRIGGER_SER`（受 `ERR_RECOVERY` 保护），而 MT7981/MT7986 在 `.h` 中无 `ERR_RECOVERY` 相关定义。

---

## 3. 条件编译全分支

### 3.1 warp_proxy.c

| # | 行号 | 条件符号 | 所在函数 | 作用 |
|---|------|---------|---------|------|
| 1 | 36 | `WF_RESET_SUPPORT` | `client_get_wf_reset_in_progress` | 启用 WiFi 复位进行中检测 |
| 2 | 165 | `APCLI_SUPPORT` \|\| `CONFIG_STA_SUPPORT` | `client_txinfo_wrapper` | STA/AP-Client 模式的 WCID 提取 |
| 3 | 171 | `MAC_REPEATER_SUPPORT` | `client_txinfo_wrapper` | 中继模式的 WCID 提取 |
| 4 | 176 | `A4_CONN` | `client_txinfo_wrapper` | A4 连接的 WCID 提取 |
| 5 | 321 | `WF_RESET_SUPPORT` | `client_do_wifi_reset` | 执行 WiFi 复位逻辑 |
| 6 | 332 | `TR181_SUPPORT` | 全局 | TR-181 统计接口（含 tid_to_ac_mapping） |
| 7 | 333 | `STAT_ENHANCE_SUPPORT` | 全局 | 在 TR181 下的增强统计（嵌套条件） |
| 8 | 347 | `TR181_SUPPORT` | `client_update_wo_rxcnt` | TR-181 统计更新入口 |
| 9 | 348 | `STAT_ENHANCE_SUPPORT` | `client_update_wo_rxcnt` | 增强统计更新（嵌套在 TR181 内） |
| 10 | 372 | `TR181_SUPPORT` `STAT_ENHANCE_SUPPORT` | `client_update_wo_rxcnt` | 实际统计累加（条目/BSS 级别） |
| 11 | 452 | `CONFIG_WIFI_MSI_SUPPORT` | `client_cap_get` | MSI 中断能力标记 |
| 12 | 551 | `WF_RESET_SUPPORT` | `fw_cmd_notify_traffic_handler` | FW 命令在复位期间被抑制 |
| 13 | 675 | `ERR_RECOVERY` | `client_ser_handler` | SER 错误恢复处理 |
| 14 | 729 | `WF_RESET_SUPPORT` | `client_handle` | 心跳检查钩子支持 |

### 3.2 芯片头文件

| # | 条件 | 文件 | 作用 |
|---|------|------|------|
| 15 | `ERR_RECOVERY` | `warp_wifi_mt7615.h:29` | 定义 MT7615 的 MCU_INT_EVENT 和 TRIGGER_SER |
| 16 | `ERR_RECOVERY` | `warp_wifi_mt7915.h:40` | 定义 MT7915 的 MCU_INT_EVENT 和 TRIGGER_SER |
| 17 | `ERR_RECOVERY` | `warp_wifi_mt7916.h:36-43` | 定义 MT7916 的 MCU_INT_EVENT + 多阶段错误恢复宏 |

### 3.3 warp.h (有源码)

| # | 条件 | 作用 |
|---|------|------|
| 18 | `WED_RX_HW_RRO_2_0` | 包含 warp_ccif.h（RRO 硬件支持） |
| 19 | `CONFIG_WARP_NEW_DTS_FORMAT` | 替换 TO_RES_IDX/TO_NODE 宏（新 DTS 格式） |

---

## 4. 调用链追踪

### 4.1 模块入口 → 钩子注册

```
module_init(warp_proxy_init)           [warp_proxy.c:765-770]
  → mt_wlan_hook_register(&warp_ops)    ← EXT：MTK 钩子框架
     warp_ops.fun = client_handle       ← 中央调度函数
     warp_ops.priority = WLAN_HOOK_PRI_WOE
     钩子掩码：HIF_INIT | HIF_EXIT | DMA_SET | SYS_UP | SYS_DOWN |
               ISR | TX | RX | SER | SUSPEND | RESUME | HB_CHK | WARP_512_SUPPORT

module_exit(warp_proxy_exit)           [warp_proxy.c:772-775]
  → mt_wlan_hook_unregister(&warp_ops)  ← EXT：MTK 钩子框架
```

**open/closed 边界**：`mt_wlan_hook_register` 来自 `<os/rt_linux_txrx_hook.h>`（EXT：mt_wifi 框架的一部分，可能部分开放/部分二进制）。

### 4.2 SYS_UP → 驱动探测（client_driver_probe）

```
WLAN_HOOK_SYS_UP
  → client_handle(hook=WLAN_HOOK_SYS_UP, ad, priv)    [warp_proxy.c:710-711]
    → client_driver_probe(ad)                           [warp_proxy.c:599-627]

      ├─ 1. client_get_bus_type(ad)           ← OPEN：ad->infType 映射 BUS_TYPE
      │     RTMP_DEV_INF_PCI/PCIE → BUS_TYPE_PCIE
      │     RTMP_DEV_INF_RBUS    → BUS_TYPE_AXI
      │
      ├─ 2. client_get_chip_id(ad)            ← OPEN：ad->ChipID
      │
      ├─ 3. client_whnat_en_get(ad)           ← OPEN：PD_GET_WHNAT_ENABLE(ad->physical_dev)
      │     └─ 若 whnat=0 → 跳过（goto err）
      │
      ├─ 4. warp_alloc_client(chip_id, bus_type, slot_id, hif_dev)
      │                                         → CLOSED（<warp.h>）
      │     └─ 返回 struct wifi_hw *hw         → CLOSED 堆分配
      │     └─ 若 NULL → goto err
      │
      ├─ 5. client_cap_get(hw, ad)            [warp_proxy.c:433-501]
      │     ├─ client_get_chip_id(vad)        ← OPEN
      │     ├─ client_get_hif_dev(vad)        ← OPEN：ad->OS_Cookie->pci_dev
      │     ├─ hw->msi_enable (CONFIG_WIFI_MSI_SUPPORT) ← 条件
      │     ├─ 遍历 tx_ring_layout → hw->tx_ring_num    ← EXT（hif_chip 结构）
      │     ├─ 遍历 rx_ring_layout → hw->rx_ring_num    ← EXT
      │     ├─ hc_get_chip_tx_token_nums()    ← EXT（HDEV）
      │     ├─ hc_get_chip_sw_tx_token_nums() ← EXT
      │     ├─ hc_get_chip_mac_rxd_size()     ← EXT
      │     ├─ hw->p_int_mask = &hif_chip->int_enable_mask ← EXT
      │     ├─ hw->irq = hif_chip->irq        ← EXT
      │     ├─ client_hif_specific_get(hw, vad)  [warp_proxy.c:400-414]
      │     │   ├─ client_get_bus_type(vad)   ← OPEN
      │     │   ├─ hw->base_addr = pci_hif->CSRBaseAddress  ← EXT
      │     │   ├─ hw->base_phy_addr = pci_resource_start(...) ← OPEN（PCI）
      │     │   └─ hw->wpdma_base = base_phy_addr | dma_offset ← OPEN
      │     └─ client_chip_specific_get(hw)   [warp_proxy.c:417-427]
      │         └─ switch(chip_id) { default: return; }
      │            ⚠ 只有 default！芯片特定寄存器不在本路径设置
      │
      ├─ 6. client_register(hw)              [warp_proxy.c:585-593]
      │     └─ switch(chip_id) { default: return -1; }
      │        ⚠ 只有 default！不调用任何 mtXXXX_warp_register_client
      │        → 导致 probe 失败（-1），触发 whnat_en_set(ad, false)
      │
      └─ 7. register_fw_cmd_notifier(ad, &fw_cmd_ne) ← EXT（<mcu/mt_cmd.h>）
```

> **关键发现**：`client_register()` 和 `client_chip_specific_get()` 在 warp_proxy.c 中均只有 `default` case，不向任何芯片文件派发。这说明芯片特定的 `mtXXXX_chip_specific_get` / `mtXXXX_warp_register_client` **不是通过 proxy 的 `client_driver_probe` 路径调用的**，而是由 WiFi 驱动（mt_wifi）的芯片初始化代码**直接从外部调用**。

### 4.3 芯片初始化（外部调用者）

芯片注册的**实际路径**在 WiFi 驱动层（不在本 plug_in 范围内）：

```
[WiFi 驱动：芯片探测]
  → mtXXXX_chip_specific_get(hw)           ← 调用本目录芯片文件
     ├─ 设置 hw->dma_offset / int_sta / int_mask / tx_dma_glo_cfg
     ├─ 设置 tx ring / event ring / rx ring 寄存器基址
     ├─ 设置 wfdma 中断触发器位号
     └─ 设置 dbdc_mode（MT7981/MT7986）

  → mtXXXX_warp_register_client(hw)        ← 调用本目录芯片文件
    → warp_register_client(hw, &chip_ops)   ← CLOSED（<warp.h>）
       └─ warp 框架将 chip_ops 注册到 wifi_entry->ops
```

`warp_register_client` 是**跨有源码的关键调用**，将 chip_ops（含 fbuf_init 等回调）注入 WARP 引擎。WARP RX/TX 路径通过 `wifi_entry->ops` 反向调用 open 层的回调。

### 4.4 TX/RX 数据路径

```
TX 路径：
WLAN_HOOK_TX
  → client_handle(hook=WLAN_HOOK_TX, ad, priv)     [warp_proxy.c:702-703]
    → warp_wlan_tx(ad, priv)                         → CLOSED（<warp.h>）
      └─ WARP 内部调用 chip_ops->txinfo_wrapper()   ← 回调到 client_txinfo_wrapper
      └─ WARP 内部调用 chip_ops->fbuf_init()        ← 回调到芯片 fbuf_init
      └─ WARP 内部调用 chip_ops->hw_tx_allow()      ← 回调到 client_hw_tx_allow
      └─ WARP 内部调用 chip_ops->txinfo_set_drop()  ← 回调到 client_txinfo_set_drop

RX 路径：
WLAN_HOOK_RX
  → client_handle(hook=WLAN_HOOK_RX, ad, priv)     [warp_proxy.c:706-707]
    → warp_wlan_rx(ad, priv)                         → CLOSED（<warp.h>）
      └─ WARP 内部调用 chip_ops->rxinfo_wrapper()   ← 回调到 client_rxinfo_wrapper

TX 完成通知（Event Ring）：
  → WARP 内部调用 chip_ops->token_rx_dmad_lookup() ← 回调到 client_token_rx_dmad_lookup
  → WARP 内部调用 chip_ops->update_wo_rxcnt()      ← 回调到 client_update_wo_rxcnt
```

#### 回调实现详情

| 回调 | 函数 | 行号 | 作用 |
|------|------|------|------|
| `txinfo_wrapper` | `client_txinfo_wrapper` | 157-184 | 从 _TX_BLK 提取 pkt/bssidx/ringidx/wcid（含 3 条件分支） |
| `fbuf_init` | 芯片特定 | 各 chip 文件 | 初始化 TXD/TXP DMA 描述符 |
| `hw_tx_allow` | `client_hw_tx_allow` | 199-211 | 检查 frag_thld 是否为默认值 → 允许 HW TX |
| `txinfo_set_drop` | `client_txinfo_set_drop` | 189-194 | 设置 DropPkt=true |
| `rxinfo_wrapper` | `client_rxinfo_wrapper` | 307-314 | 从 rxdmad_info 提取 pkt/ppe_entry/csrn |
| `token_rx_dmad_init` | `client_token_rx_dmad_init` | 278-286 | 委托给 token_rx_dmad_init（→ CLOSED） |
| `token_rx_dmad_lookup` | `client_token_rx_dmad_lookup` | 291-302 | 委托给 token_rx_dmad_lookup（→ CLOSED） |
| `update_wo_rxcnt` | `client_update_wo_rxcnt` | 343-394 | 累加 wo_rxcnt 统计（TR181+STAT_ENHANCE 时更新 BSS 统计） |
| `warp_ver_notify` | `client_warp_ver_notify` | 257-273 | 根据版本号设置 TOKEN_RX BA_OFFLOAD 等能力标记 |
| `tx_ring_info_dump` | `client_tx_ring_info_dump` | 240-252 | 调试：dump TX ring 条目（含 dump_raw） |
| `config_atc` | `client_config_atc` | 126-138 | 切换 ATC 模式：覆盖/恢复 hif_io_read/write32 |
| `swap_irq` | `client_swap_irq` | 143-152 | 替换 IRQ 号到 net_device 和 hif_chip |
| `do_wifi_reset` | `client_do_wifi_reset` | 319-330 | 触发 chip_op->do_wifi_reset（WF_RESET_SUPPORT 保护） |

### 4.5 ISR / SER / HB / DMA 控制路径

```
WLAN_HOOK_ISR:
  → client_handle(hook=WLAN_HOOK_ISR, ad, priv)     [warp_proxy.c:718-719]
    → warp_isr_handler(ad)                            → CLOSED（<warp.h>）

WLAN_HOOK_SER:
  → client_handle(hook=WLAN_HOOK_SER, ad, priv)     [warp_proxy.c:726-727]
    → client_ser_handler(ad, ser_ctrl)                [warp_proxy.c:673-681]
      └─ #ifdef ERR_RECOVERY
        → warp_ser_handler(ad, ctrl->errRecovStage)   → CLOSED（<warp.h>）

WLAN_HOOK_HB_CHK:
  → client_handle(hook=WLAN_HOOK_HB_CHK, ad, priv)  [warp_proxy.c:729-732]
    └─ #ifdef WF_RESET_SUPPORT
      → warp_hb_chk_handler(ad, priv)                 → CLOSED（<warp.h>）

WLAN_HOOK_DMA_SET:
  → client_handle(hook=WLAN_HOOK_DMA_SET, ad, priv) [warp_proxy.c:722-723]
    → client_dma_handler(ad, wifi_dma)                [warp_proxy.c:644-667]
      └─ 映射 DMA_TX_RX/TX/RX → WARP_DMA_TXRX/TX/RX
        → warp_dma_handler(ad, warp_dma)              → CLOSED（<warp.h>）

WLAN_HOOK_HIF_INIT:
  → client_handle(hook=WLAN_HOOK_HIF_INIT, ad, priv) [warp_proxy.c:694-695]
    → warp_ring_init(ad)                               → CLOSED（<warp.h>）

WLAN_HOOK_HIF_EXIT:
  → client_handle(hook=WLAN_HOOK_HIF_EXIT, ad, priv) [warp_proxy.c:698-699]
    → warp_ring_exit(ad)                               → CLOSED（<warp.h>）

WLAN_HOOK_WARP_512_SUPPORT:
  → client_handle(hook=WLAN_HOOK_WARP_512_SUPPORT, ad, priv) [warp_proxy.c:734-735]
    → warp_512_support_handler(ad, priv)               → CLOSED（<warp.h>）

WLAN_HOOK_SYS_DOWN:
  → client_handle(hook=WLAN_HOOK_SYS_DOWN, ad, priv) [warp_proxy.c:713-714]
    → client_driver_remove(ad)                         [warp_proxy.c:633-637]
      ├─ unregister_fw_cmd_notifier(ad, &fw_cmd_ne)   ← EXT
      └─ warp_client_remove(ad)                        → CLOSED（<warp.h>）
```

### 4.6 IO 代理路径

```
client_config_atc(priv_data, enable)            [warp_proxy.c:126-138]
  ├─ enable=true : ops->hif_io_read32 = NULL     （直通 ATC 模式）
  └─ enable=false: ops->hif_io_read32 = client_io_read  （代理模式）
                   ops->hif_io_write32 = client_io_write

client_io_read(hw, addr, value)                 [warp_proxy.c:108-113]
  → warp_proxy_read(ctrl->priv, addr, value)    → CLOSED（<warp.h>）

client_io_write(hw, addr, value)                [warp_proxy.c:116-121]
  → warp_proxy_write(ctrl->priv, addr, value)   → CLOSED（<warp.h>）
```

### 4.7 FW 命令通知路径

```
driver_probe 时注册：
  register_fw_cmd_notifier(ad, &fw_cmd_ne)      ← EXT

回调触发：
fw_cmd_notify_traffic_handler(ne, cmd_id, data) [warp_proxy.c:537-573]
  ├─ #ifdef WF_RESET_SUPPORT: 复位中则跳过
  ├─ warp_get_wed_idx(ad)                       → CLOSED
  ├─ 构建 warp_msg_cmd（to_id=MODULE_ID_WO）
  └─ warp_msg_send_cmd(wed_idx, &cmd)           → CLOSED（<warp.h>）

命令响应：
fw_cmd_rsp_handler(msg, msg_len, user_data)     [warp_proxy.c:503-535]
  └─ 解析 WO_CMD_WED_RX_STAT 响应：打印 ACK/REV/ERR/DROP + 延迟分布
```

---

## 5. 有源码（<warp.h> API 表面）

`<warp.h>` 文件存在（283 行，带 MediaTek 闭源声明），但其实现位于 `warp_driver/warp/` 目录的 `.c` 文件中（可能作为预编译对象提供）。这是 plug_in 层调用有源码的唯一边界。

### 5.1 闭源 API 清单（warp.h 导出）

| API | warp_proxy.c 调用点 | 芯片文件调用点 | 参数含义 |
|-----|-------------------|--------------|---------|
| `warp_alloc_client` | client_driver_probe:612 | - | chip_id, bus_type, wed_id, slot_id, dev → wifi_hw* |
| `warp_register_client` | - | 各 mtXXXX_warp_register_client | hw, ops → status |
| `warp_client_remove` | client_driver_remove:636 | - | priv_data |
| `warp_ring_init` | client_handle:695 (HIF_INIT) | - | priv_data → status |
| `warp_ring_exit` | client_handle:699 (HIF_EXIT) | - | priv_data |
| `warp_wlan_tx` | client_handle:703 (TX) | - | priv_data, tx_info → status |
| `warp_wlan_rx` | client_handle:707 (RX) | - | priv_data, rx_info |
| `warp_isr_handler` | client_handle:718 (ISR) | - | priv_data |
| `warp_dma_handler` | client_dma_handler:666 | - | priv_data, dma_ctrl |
| `warp_ser_handler` | client_ser_handler:679 | - | priv_data, ser_stage |
| `warp_hb_chk_handler` | client_handle:731 (HB_CHK) | - | priv_data, stop |
| `warp_512_support_handler` | client_handle:735 | - | priv_data, enable |
| `warp_get_wed_idx` | fw_cmd_notify_traffic_handler:558 | - | priv_data → wed_idx |
| `warp_msg_send_cmd` | fw_cmd_notify_traffic_handler:572 | - | wed_idx, msg_cmd → status |
| `warp_proxy_read` | client_io_read:112 | - | priv, addr → value → status |
| `warp_proxy_write` | client_io_write:120 | - | priv, addr, value → status |
| `warp_suspend_handler` | (通过钩子掩码注册) | - | priv_data |
| `warp_resume_handler` | (通过钩子掩码注册) | - | priv_data |
| `warp_reset_handler` | (未调用) | - | priv_data, ser_status |
| `warp_get_info` | (未调用) | - | priv_data, info → status |
| `warp_set_info` | (未调用) | - | priv_data, info → status |

### 5.2 开放→闭源回调反向边界（wifi_ops）

WARP 引擎在 TX/RX 处理中通过 `wifi_entry->ops` 回调 open 层的函数：

```
WARP 闭源 →
  ops->config_atc(priv, enable)           ← client_config_atc
  ops->swap_irq(priv, irq)                ← client_swap_irq
  ops->fbuf_init(fbuf, pkt_pa, tkid)     ← mtXXXX_fbuf_init（芯片特定）
  ops->txinfo_wrapper(tx_info, info)      ← client_txinfo_wrapper
  ops->txinfo_set_drop(tx_info)           ← client_txinfo_set_drop
  ops->hw_tx_allow(tx_info) → bool        ← client_hw_tx_allow
  ops->tx_ring_info_dump(priv, ring, idx) ← client_tx_ring_info_dump
  ops->warp_ver_notify(priv, ver, ...)    ← client_warp_ver_notify
  ops->token_rx_dmad_init(...) → u32      ← client_token_rx_dmad_init
  ops->token_rx_dmad_lookup(...) → int    ← client_token_rx_dmad_lookup
  ops->rxinfo_wrapper(rx_info, info)      ← client_rxinfo_wrapper
  ops->do_wifi_reset(priv)                ← client_do_wifi_reset
  ops->update_wo_rxcnt(priv, rxcnt)       ← client_update_wo_rxcnt
```

### 5.3 mt_wifi 框架 EXT 调用（半开放）

以下函数来自 `mt_wifi` 框架（非 warp 闭源，但可能部分以二进制提供）：

| 符号 | 来源头文件 | 用途 |
|------|-----------|------|
| `mt_wlan_hook_register/unregister` | `<os/rt_linux_txrx_hook.h>` | 钩子注册 |
| `register_fw_cmd_notifier/unregister` | `<mcu/mt_cmd.h>` | FW 命令通知 |
| `hc_get_chip_ops / hc_get_hif_ctrl / hc_get_chip_cap / hc_get_ct_cb` | `<hdev/hdev_basic.h>` | HDEV 抽象层 |
| `hc_get_chip_tx_token_nums / sw_tx_token_nums / mac_rxd_size` | `<hdev/hdev_basic.h>` | 令牌/能力查询 |
| `pci_get_tx_ring_by_ridx` | PCI HIF 层 | TX ring 查询 |
| `PD_GET/SET_WHNAT_ENABLE` | `<rtmp_def.h>` | WHNAT 能力开关 |
| `PD_GET/SET_WF_RESET_*` | `<rtmp_def.h>` | WiFi 复位状态 |
| `token_rx_dmad_init / lookup` | `<token.h>` | Token RX DMA |
| `wlan_operate_get_frag_thld` | WiFi 驱动 | 分片阈值查询 |
| `entry_get / IS_VALID_ENTRY` | WiFi 驱动 | 条目管理 |
| `IS_MT7915(ad)` | WiFi 驱动 | 芯片类型判断 |

---

## 6. 调用链汇总表

### 6.1 正向调用链：入口到有源码

```
层级 0（模块入口）
  warp_proxy_init() [module_init]
    → mt_wlan_hook_register()                            [EXT → mt_wifi]

层级 1（SYS_UP → Probe）
  client_handle(SYS_UP)
    → client_driver_probe(ad)
      → warp_alloc_client()                              [→ CLOSED warp]
      → register_fw_cmd_notifier()                       [EXT → mt_wifi]

层级 2（芯片初始化 - 从外部调用）
  [WiFi 驱动] → mtXXXX_chip_specific_get(hw)            [OPEN 寄存器映射]
  [WiFi 驱动] → mtXXXX_warp_register_client(hw) 
    → warp_register_client(hw, &ops)                     [→ CLOSED warp]

层级 3（数据路径）
  client_handle(TX) → warp_wlan_tx(ad, tx_info)          [→ CLOSED]
  client_handle(RX) → warp_wlan_rx(ad, rx_info)          [→ CLOSED]

层级 4（控制路径）
  client_handle(ISR) → warp_isr_handler(ad)              [→ CLOSED]
  client_handle(DMA_SET) → client_dma_handler → warp_dma_handler [→ CLOSED]
  client_handle(SER) → client_ser_handler → warp_ser_handler [→ CLOSED]
  client_handle(HIF_INIT) → warp_ring_init(ad)            [→ CLOSED]
  client_handle(HIF_EXIT) → warp_ring_exit(ad)            [→ CLOSED]
  client_handle(SYS_DOWN) → warp_client_remove(ad)        [→ CLOSED]

层级 5（FW 命令）
  fw_cmd_notify_traffic_handler()
    → warp_get_wed_idx(ad)                               [→ CLOSED]
    → warp_msg_send_cmd(wed_idx, &cmd)                   [→ CLOSED]

层级 6（IO 代理）
  client_io_read/write → warp_proxy_read/write            [→ CLOSED]
```

### 6.2 反向调用链：闭源→开放回调

```
CLOSED WARP → ops->fbuf_init()            → mtXXXX_fbuf_init()      [芯片特定]
CLOSED WARP → ops->txinfo_wrapper()       → client_txinfo_wrapper() [OPEN]
CLOSED WARP → ops->rxinfo_wrapper()       → client_rxinfo_wrapper() [OPEN]
CLOSED WARP → ops->hw_tx_allow()          → client_hw_tx_allow()    [OPEN]
CLOSED WARP → ops->txinfo_set_drop()      → client_txinfo_set_drop()[OPEN]
CLOSED WARP → ops->token_rx_dmad_init()   → client_token_rx_dmad_init() → token_rx_dmad_init() [EXT]
CLOSED WARP → ops->token_rx_dmad_lookup() → client_token_rx_dmad_lookup() → token_rx_dmad_lookup() [EXT]
CLOSED WARP → ops->warp_ver_notify()      → client_warp_ver_notify()[OPEN]
CLOSED WARP → ops->update_wo_rxcnt()      → client_update_wo_rxcnt()[OPEN]
CLOSED WARP → ops->do_wifi_reset()        → client_do_wifi_reset()  [OPEN→EXT]
CLOSED WARP → ops->config_atc()           → client_config_atc()     [OPEN]
CLOSED WARP → ops->swap_irq()             → client_swap_irq()       [OPEN]
```

### 6.3 文件级调用关系

```
warp_proxy_init/exit [warp_proxy.c]
  ├── mt_wlan_hook_register/unregister       ← <os/rt_linux_txrx_hook.h> (EXT)
  │
  └── client_handle                         [warp_proxy.c:686-744]
       ├── warp_ring_init/exit              ← <warp.h> (CLOSED)
       ├── warp_wlan_tx/rx                  ← <warp.h> (CLOSED)
       ├── warp_isr_handler                 ← <warp.h> (CLOSED)
       ├── warp_dma_handler                 ← <warp.h> (CLOSED)
       ├── warp_ser_handler                 ← <warp.h> (CLOSED)
       ├── warp_hb_chk_handler              ← <warp.h> (CLOSED)
       ├── warp_512_support_handler         ← <warp.h> (CLOSED)
       ├── client_driver_probe              → warp_alloc_client (CLOSED)
       └── client_driver_remove             → warp_client_remove (CLOSED)

chips/warp_wifi_mtXXXX.c
  ├── mtXXXX_chip_specific_get(hw)          ← 纯 OPEN：寄存器地址映射
  └── mtXXXX_warp_register_client(hw)
       └── warp_register_client(hw, &ops)   ← <warp.h> (CLOSED) ← **主边界**
```

### 6.4 状态汇总

| 组件 | 状态 | 备注 |
|------|------|------|
| `warp_proxy.c` | **全开放**（GPL） | 782 行，全部可见 |
| 芯片 warp_wifi_mtXXXX.c | **全开放** | 116-122 行/个，全部可见 |
| 芯片头文件 mtXXXX_cr.h | **开放**（不在本目录，来自 SDK） | 寄存器 CR 宏定义 |
| `warp_proxy.h` | **全开放** | 62 行，client_* 声明 + 通用宏 |
| chip 头文件 warp_wifi_mtXXXX.h | **全开放** | 36-84 行，寄存器宏 + `ERR_RECOVERY` 条件 |
| `warp_wifi.h` | **开放**（存在源码） | 247 行，定义 wifi_hw/wifi_ops 等结构 |
| `<warp.h>` | **边界文件（存在源码）** | 283 行 API 声明，**实现有源码** |
| `<os/rt_linux_txrx_hook.h>` | **半开放** | 钩子框架（可能部分二进制） |
| `<hdev/hdev_basic.h>` | **半开放** | HDEV 抽象层 |
| `<token.h>` | **半开放** | Token RX DMA |
| `<mcu/mt_cmd.h>` | **半开放** | FW 命令基础设施 |
| `warp_driver/warp/*.c` | **闭源（二进制）** | warp 引擎实现，不在此源码树 |

**关键结论**：
1. 调用链跨越 **3 个信任域**：OPEN（GPL 开放代码）→ EXT（mt_wifi 框架，半开放）→ CLOSED（warp 引擎，二进制）
2. `client_register()`（warp_proxy.c:585-593）**不工作**——只有 default case 返回 -1，芯片注册实际由**外部 WiFi 驱动**直接调用 `mtXXXX_warp_register_client`
3. `client_chip_specific_get()`（warp_proxy.c:417-427）同样只有 default——芯片寄存器映射由**外部**调用 `mtXXXX_chip_specific_get` 完成
4. 从开放到闭源的单向边界是 `warp.h` 中声明的所有 `warp_*` 函数；反向回调通过 `wifi_ops` 函数指针表
5. `warp_proxy.c` 是**纯胶水层**：无业务逻辑，只在 WiFi 钩子和 WARP 引擎之间做数据格式转换和地址映射
