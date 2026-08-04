# HIF 全链追溯报告

## 追溯目标

- **文件1**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/hif/cmm_mac_pci.c`（67行）
- **文件2**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/hif/hif_pci.c`（230行）
- **追踪深度**: 逐行阅读，被调函数追到定义/边界
- **外部边界**: 有源码接口、EXPORT_SYMBOL、内核框架

---

## 调用链编号-1：dump_txd — 调试转储

- **入口**: `cmm_mac_pci.c:30` → 定义于: `cmm_mac_pci.c:30-41`
- **调用者代码摘要**：
  ```c
  VOID dump_txd(RTMP_ADAPTER *pAd, TXD_STRUC *pTxD) {
      MTWF_PRINT("TxD:\n");
      MTWF_PRINT("\tSDPtr0=0x%x\n", pTxD->SDPtr0);
      // ... 打印 TxD 描述符各字段
  }
  ```
- **返回值处理**: `VOID`，无返回值
- **异常路径**: 无
- **关键变量**: `pTxD->SDPtr0`, `pTxD->SDLen0`, `pTxD->LastSec0`, `pTxD->SDPtr1`, `pTxD->SDLen1`, `pTxD->LastSec1`, `pTxD->DMADONE`, `pTxD->Burst`
- **边界**:
  - `MTWF_PRINT` 展开为 `printk`（Linux）或 `none_printk`（NoneOS）或 `pr_cont`（Linux备选）
    - 定义点: `rt_linux.h:683` / `rt_linux.h:685` / `rt_none.h:874` / `rt_drv.h:304`
  - 调用者在文件范围内没有被搜索到引用，**可能外部调用或从未被调用**
- **条件分支**: `TXD_STRUC` 结构体定义在 `mt_hif_pci.h:127-156`，分 `#ifdef CFG_BIG_ENDIAN`（行127-140）和 `#else`（行142-155）两个分支

---

## 调用链编号-2：RT28xxPciStaAsicWakeup — STA PS 唤醒

- **入口**: `cmm_mac_pci.c:51` → 定义于: `cmm_mac_pci.c:51-55`
- **调用者代码摘要**：
  ```c
  VOID RT28xxPciStaAsicWakeup(RTMP_ADAPTER *pAd, BOOLEAN bFromTx, PSTA_ADMIN_CONFIG pStaCfg) {
      if (pStaCfg)
          RTMPOffloadPm(pAd, pStaCfg, PM4, EXIT_PM_STATE);
  }
  ```
- **返回值处理**: `VOID`，无返回值
- **异常路径**:
  - 若 `pStaCfg == NULL`，函数直接返回，不做任何操作
- **关键变量**: `pStaCfg` 判空
- **`RTMPOffloadPm` 追溯**（`mlme.c:875-921`）:
  - 原型声明: `rtmp.h:8985`（`#ifdef CONFIG_STA_SUPPORT` 保护）
  - 定义: `mlme.c:875`
  - 内部调用链: `RTMPOffloadPm` → 分支 `case PM4:` →
    - `LowPowerDebug(pAd, pStaCfg)` — 调试函数
    - `RTMP_SET_PSM_BIT(pAd, pStaCfg, PWR_SAVE/PWR_ACTIVE)` — 设置驱动侧PS状态
    - `AsicExtPmStateCtrl(pAd, pStaCfg, ucPmNumber, ucPmState)` — 硬件PM控制
    - `pStaCfg->PwrMgmt.bDoze = TRUE/FALSE` — 设置doze状态
    - `NdisGetSystemUpTime(&pStaCfg->LastBeaconRxTime)` — (`#ifdef CONFIG_STA_SUPPORT`)
  - `AsicExtPmStateCtrl` 定义: `cmm_asic.c:2004-2058`
    - 内部调用: `MtUniCmdPmStateCtrl(pAd, PmStatCtrl)` 或 `MtCmdExtPmStateCtrl(pAd, PmStatCtrl)`（取决于 `WIFI_UNIFIED_COMMAND`）
    - **边界**：`MtUniCmdPmStateCtrl` / `MtCmdExtPmStateCtrl` — 有源码 MCU（走 AndesSendCmdMsg 路径） 命令接口，通过 FW 命令发送给芯片 MCU
    - 返回 `INT32`，但 `RTMPOffloadPm` 的调用者**不检查此返回值**
- **`PM4`, `EXIT_PM_STATE`, `ENTER_PM_STATE`**:
  - 定义: `mt_cmd.h:2211` — `#define PM4 4`
  - 定义: `mt_cmd.h:2215` — `#define ENTER_PM_STATE 1`
  - 定义: `mt_cmd.h:2216` — `#define EXIT_PM_STATE 2`

---

## 调用链编号-3：RT28xxPciStaAsicSleepAutoWakeup — STA PS 休眠

- **入口**: `cmm_mac_pci.c:58` → 定义于: `cmm_mac_pci.c:58-64`
- **调用者代码摘要**：
  ```c
  VOID RT28xxPciStaAsicSleepAutoWakeup(RTMP_ADAPTER *pAd, PSTA_ADMIN_CONFIG pStaCfg) {
      if (pStaCfg)
          RTMPOffloadPm(pAd, pStaCfg, PM4, ENTER_PM_STATE);
  }
  ```
- **返回值处理**: `VOID`，无返回值
- **异常路径**: 同编号-2，`pStaCfg == NULL` 时静默返回
- **边界**: 同编号-2，最终到达有源码 MCU（走 AndesSendCmdMsg 路径） 命令接口

---

## 调用链编号-4：dump_rxd — RxD 调试转储

- **入口**: `hif_pci.c:25` → 定义于: `hif_pci.c:25-33`
- **调用者代码摘要**：
  ```c
  VOID dump_rxd(RTMP_ADAPTER *pAd, RXD_STRUC *pRxD) {
      MTWF_PRINT("RxD:\n");
      MTWF_PRINT("\tSDPtr0/SDLen0/LastSec0=0x%x/0x%x/0x%x\n", pRxD->SDP0, pRxD->SDL0, pRxD->LS0);
      MTWF_PRINT("\tSDPtr1/SDLen1/LastSec1=0x%x/0x%x/0x%x\n", pRxD->SDP1, pRxD->SDL1, pRxD->LS1);
      MTWF_PRINT("\tDDONE=0x%x\n", pRxD->DDONE);
  }
  ```
- **`RXD_STRUC` 定义**：`mt_hif_pci.h:166-197`，分 `#ifdef CFG_BIG_ENDIAN`（行167-181）和 `#else`（行183-197）两个分支
- **返回值处理**: `VOID`
- **边界**: `MTWF_PRINT` → `printk`

---

## 调用链编号-5：dump_rxd_debug — RxD 详细调试转储

- **入口**: `hif_pci.c:35` → 定义于: `hif_pci.c:35-43`
- **调用者代码摘要**：同 dump_rxd，多打印 `QID/DIDX/CIDX/SW_INFO`
- **`RXD_DEBUG_STRUC` 定义**：`mt_hif_pci.h:210-246`，分 `#ifdef CFG_BIG_ENDIAN`（行211-227）和 `#else`（行229-246）
- **返回值处理**: `VOID`

---

## 调用链编号-6：dump_rxd_wed — RxD WED 调试转储

- **入口**: `hif_pci.c:45` → 定义于: `hif_pci.c:45-61`
- **调用者代码摘要**：通过 UINT32 指针按 DW0-DW3 打印原始 RxD 数据
- **返回值处理**: `VOID`

---

## 调用链编号-7：pci_handle_msi_irq — MSI 中断处理（主调用链）

- **入口**: `hif_pci.c:64` → 定义于: `hif_pci.c:64-112`
- **条件编译**: `#ifdef CONFIG_WIFI_MSI_SUPPORT`（行63-114）
- **调用者代码摘要**：
  ```c
  VOID pci_handle_msi_irq(int irq, void *hif_chip) {
      struct pci_hif_chip *pci_hif_chip = (struct pci_hif_chip *)hif_chip;
      UCHAR msi_message;
      struct _PCI_HIF_T *pci_hif = pci_hif_chip->hif;
      struct _RTMP_ADAPTER *pAd = RTMP_OS_NETDEV_GET_PRIV(pci_hif->net_dev);
      struct _RTMP_CHIP_OP *chip_ops = hc_get_chip_ops(pAd->hdev_ctrl);
      UINT32 value = DEFAULT_RID;

      msi_message = irq - pci_hif_chip->first_irq;

      if (msi_message >= ARRAY_SIZE(pAd->irq_num)) { ... return; }

      if (pci_hif_chip->is_main == TRUE) {
          pAd->irq_num[msi_message]++;                        // [行82]
          if (chip_ops->get_rid_value())                      // [行84] 函数指针
              value = chip_ops->get_rid_value();              // [行85] 函数指针
          if (value != DEFAULT_RID) {                          // [行86]
              // RID 非默认时：MSI_IRQ2→msi_isr_message3, 其它→isr
          } else {                                             // [行93]
              // RID 默认时：MSI_IRQ3→msi_isr_message3, MSI_IRQ4→msi_isr_message4, 其它→isr
          }
      } else {                                                 // [行103]
          pAd->irq_num_pcie1[msi_message]++;                   // [行104]
          // MSI_IRQ2→msi_isr_message2_pcie1, 其它→isr
      }
  }
  ```
- **返回值处理**: `VOID`
- **异常路径**:
  - 行75-79：`msi_message >= ARRAY_SIZE(pAd->irq_num)` 时打印错误并 `return`，不处理中断
  - 行84-85：`chip_ops->get_rid_value()` 为 NULL 时不调用，`value` 保持 `DEFAULT_RID`（走 else 分支）
- **关键变量**:
  - `msi_message`（行73）：MSI 向量号 = `irq - first_irq`
  - `value`（行71）：RID 寄存器值，初值 `DEFAULT_RID`
  - `pAd->irq_num[msi_message]`（行82）：主 PCIe 的 MSI 中断计数
  - `pAd->irq_num_pcie1[msi_message]`（行104）：从 PCIe 的 MSI 中断计数
- **函数指针注册**:

  ### 7.1 `chip_ops->get_rid_value` — chip_ops 成员指针

  - **声明**: `cmm_chip.h:635` — `UINT32 (*get_rid_value)(VOID);`
  - **注册**: 在 `mt7992_chipOp_init()`（`mt7992.c:13133-13346`）中**未赋值**，保持 `{ 0 }` 即 NULL
  - 在 `mt7990_chipOp_init()`（`mt7990.c:12234`）中同样**未赋值**
  - 实际调用时 `if (chip_ops->get_rid_value())` 会**访问 NULL 函数指针导致崩溃**（如果 `CONFIG_WIFI_MSI_SUPPORT` 使能且 MSI 中断到达）

  > **⚠ 代码缺陷**: `chip_ops->get_rid_value` 从未被初始化。`hif_pci.c:84` 通过 NULL 函数指针调用会导致内核 oops。

  ### 7.2 `pci_hif_chip->isr` — hif_chip 成员指针

  - **声明**: `mt_hif_pci.h:555` — `VOID (*isr)(struct pci_hif_chip *hif_chip);`
  - **注册**: 在 `pci_hif_chip_init()` 中赋值，但该函数**不在本仓库内**
  - **调用位置**: `hif_pci.c:91, 99-100, 109, 123`
  - **状态**: **外部边界** — 函数定义在有源码模块

  ### 7.3 `pci_hif_chip->msi_isr_message3` — hif_chip 成员指针

  - **声明**: `mt_hif_pci.h:539`
  - **注册**: 在 `pci_hif_chip_init()` 中赋值（外部边界）
  - **调用位置**: `hif_pci.c:88, 95`

  ### 7.4 `pci_hif_chip->msi_isr_message4` — hif_chip 成员指针

  - **声明**: `mt_hif_pci.h:540`
  - **注册**: 外部边界
  - **调用位置**: `hif_pci.c:97`

  ### 7.5 `pci_hif_chip->msi_isr_message2_pcie1` — hif_chip 成员指针

  - **声明**: `mt_hif_pci.h:541`
  - **注册**: 外部边界
  - **调用位置**: `hif_pci.c:107`

- **`RTMP_OS_NETDEV_GET_PRIV` 追溯**:
  - 宏定义: `rt_linux_cmm.h:216` → `RtmpOsGetNetDevPriv`
  - 函数实现: `rt_linux.c:1389-1392`
    ```c
    VOID *RtmpOsGetNetDevPriv(VOID *pDev) {
        return ((struct mt_dev_priv *)netdev_priv((struct net_device *)pDev))->sys_handle;
    }
    ```
  - **边界**: `netdev_priv()` — Linux 内核 API

- **`hc_get_chip_ops` 追溯**:
  - 函数实现: `hdev_ctrl.c:1649-1654`
    ```c
    struct _RTMP_CHIP_OP *hc_get_chip_ops(void *hdev_ctrl) {
        struct hdev_ctrl *ctrl = hdev_ctrl;
        return &ctrl->chip_ops;
    }
    ```
  - `EXPORT_SYMBOL(hc_get_chip_ops)` — `hdev_ctrl.c:1655`
  - **符号边界**: 其他 ko 可通过符号表调用

- **`DEFAULT_RID` 问题**:
  - `hif_pci.c:71,86` 使用 `DEFAULT_RID`
  - 定义仅在 `mt7992.c:6202` 和 `mt7990.c:5249` 中（每个文件各自 `#define DEFAULT_RID 0`）
  - 没有在公共头文件中定义，`rt_config.h` 及其包含链中未找到
  - **潜在编译依赖**: 必须确保芯片特定头文件被间接包含，否则编译错误

---

## 调用链编号-8：pci_handle_irq — 普通中断处理

- **入口**: `hif_pci.c:119` → 定义于: `hif_pci.c:119-124`
- **调用者代码摘要**：
  ```c
  VOID pci_handle_irq(void *hif_chip) {
      struct pci_hif_chip *pci_hif_chip = (struct pci_hif_chip *)hif_chip;
      pci_hif_chip->isr(pci_hif_chip);
  }
  ```
- **返回值处理**: `VOID`
- **异常路径**: 无检查，直接解引用 `pci_hif_chip`，若 `hif_chip==NULL` 则崩溃
- **函数指针**:
  - `pci_hif_chip->isr` — 声明: `mt_hif_pci.h:555`
  - **注册**: `pci_hif_chip_init()` — **外部边界**
  - **原型声明**: `mt_hif_pci.h:615`

---

## 调用链编号-9：pci_handle_multi_irq — 多中断处理

- **入口**: `hif_pci.c:130` → 定义于: `hif_pci.c:130-135`
- **条件编译**: `#ifdef MULTI_INTR_SUPPORT`（行126-166）
- **调用者代码摘要**：调用 `pci_hif_chip->multi_isr(pci_hif_chip);`
- **函数指针**:
  - `pci_hif_chip->multi_isr` — 声明: `mt_hif_pci.h:557`
  - **注册**: `pci_hif_chip_init()` — **外部边界**

## 调用链编号-10：pci_handle_multi_irq_2nd

- **入口**: `hif_pci.c:140` → 调用 `pci_hif_chip->multi_isr_2nd(pci_hif_chip);`
- **函数指针**: `mt_hif_pci.h:558` — **外部边界**

## 调用链编号-11：pci_handle_multi_irq_3rd

- **入口**: `hif_pci.c:150` → 调用 `pci_hif_chip->multi_isr_3rd(pci_hif_chip);`
- **函数指针**: `mt_hif_pci.h:559` — **外部边界**

## 调用链编号-12：pci_handle_multi_irq_4th

- **入口**: `hif_pci.c:160` → 调用 `pci_hif_chip->multi_isr_4th(pci_hif_chip);`
- **函数指针**: `mt_hif_pci.h:560` — **外部边界**

---

## 调用链编号-13：pci_get_tx_resource_free_num_nolock — TX 资源查询

- **入口**: `hif_pci.c:171` → 定义于: `hif_pci.c:171-183`
- **调用者代码摘要**：
  ```c
  inline UINT32 pci_get_tx_resource_free_num_nolock(RTMP_ADAPTER *pAd, UINT8 resource_idx) {
      UINT32 free_num;
      struct _PCI_HIF_T *hif = hc_get_hif_ctrl(pAd->hdev_ctrl);
      struct hif_pci_tx_ring *tx_ring = pci_get_tx_ring_by_ridx(hif, resource_idx);
      UINT16 tx_ring_size = tx_ring->ring_size;

      free_num = tx_ring->TxSwFreeIdx > tx_ring->TxCpuIdx ?
                 tx_ring->TxSwFreeIdx - tx_ring->TxCpuIdx - 1 :
                 tx_ring->TxSwFreeIdx + tx_ring_size - tx_ring->TxCpuIdx - 1;
      return free_num;
  }
  ```
- **返回值处理**: 返回 `UINT32` 空闲描述符数量。**调用者必须检查**返回值（但本函数不负责检查）
- **异常路径**: 无显式异常路径。若 `tx_ring==NULL` 或 `tx_ring_size==0` 则计算异常
- **关键变量**:
  - `tx_ring->TxSwFreeIdx`（行178-180）：软件空闲索引
  - `tx_ring->TxCpuIdx`（行178-180）：CPU 处理索引
  - `tx_ring->ring_size`（行176）：环形队列大小
  - 环形队列空闲判断：`(TxSwFreeIdx - TxCpuIdx - 1)` 或 `(TxSwFreeIdx + ring_size - TxCpuIdx - 1)`
- **`hc_get_hif_ctrl` 追溯**:
  - 函数实现: `hdev_ctrl.c:2191-2196`
    ```c
    VOID *hc_get_hif_ctrl(void *hdev_ctrl) {
        struct hdev_ctrl *ctrl = hdev_ctrl;
        return &ctrl->hif.cfg;
    }
    ```
  - `EXPORT_SYMBOL(hc_get_hif_ctrl)` — `hdev_ctrl.c:2197`
  - **符号边界**
- **`pci_get_tx_ring_by_ridx` 追溯**:
  - 定义: `mt_hif_pci.h:606-608` — `static inline`
    ```c
    static inline struct hif_pci_tx_ring* pci_get_tx_ring_by_ridx(struct _PCI_HIF_T * pci_hif, UINT8 resource_idx) {
        return pci_hif->tx_ring[resource_idx];
    }
    ```
  - 无边界检查：如果 `resource_idx >= tx_ring` 数组长度或 `tx_ring[resource_idx]==NULL`，则返回空指针
- **锁状态**: 函数名含 `_nolock`，**调用者必须持有相应锁**，函数本身不做加锁

---

## 调用链编号-14：pci_inc_resource_full_cnt — TX 满计数递增

- **入口**: `hif_pci.c:188` → 定义于: `hif_pci.c:188-194`
- **调用者代码摘要**：
  ```c
  inline VOID pci_inc_resource_full_cnt(RTMP_ADAPTER *pAd, UINT8 resource_idx) {
      struct _PCI_HIF_T *hif = hc_get_hif_ctrl(pAd->hdev_ctrl);
      struct hif_pci_tx_ring *tx_ring = pci_get_tx_ring_by_ridx(hif, resource_idx);
      tx_ring->tx_ring_full_cnt++;
  }
  ```
- **返回值处理**: `VOID`
- **异常路径**: 无。如果 `tx_ring==NULL` 则空指针崩溃

---

## 调用链编号-15：pci_dec_resource_full_cnt — TX 满计数递减

- **入口**: `hif_pci.c:197` → 定义于: `hif_pci.c:197-203`
- **代码同编号-14**，执行 `tx_ring->tx_ring_full_cnt--`
- **返回值处理**: `VOID`

---

## 调用链编号-16：pci_get_resource_state — TX ring 状态查询

- **入口**: `hif_pci.c:207` → 定义于: `hif_pci.c:207-213`
- **调用者代码摘要**：
  ```c
  inline BOOLEAN pci_get_resource_state(RTMP_ADAPTER *pAd, UINT8 resource_idx) {
      struct _PCI_HIF_T *hif = hc_get_hif_ctrl(pAd->hdev_ctrl);
      struct hif_pci_tx_ring *tx_ring = pci_get_tx_ring_by_ridx(hif, resource_idx);
      return test_bit(0, &tx_ring->tx_ring_state);
  }
  ```
- **返回值处理**: 返回 `BOOLEAN`（`TRUE`=TX_RING_LOW, `FALSE`=TX_RING_HIGH）
- **边界**: `test_bit()` — Linux 内核 API
- **异常路径**: 如果 `tx_ring==NULL`，空指针崩溃

---

## 调用链编号-17：pci_set_resource_state — TX ring 状态设置

- **入口**: `hif_pci.c:218` → 定义于: `hif_pci.c:218-229`
- **调用者代码摘要**：
  ```c
  inline INT pci_set_resource_state(RTMP_ADAPTER *pAd, UINT8 resource_idx, BOOLEAN state) {
      struct _PCI_HIF_T *hif = hc_get_hif_ctrl(pAd->hdev_ctrl);
      struct hif_pci_tx_ring *tx_ring = pci_get_tx_ring_by_ridx(hif, resource_idx);
      if (state == TX_RING_LOW)
          set_bit(0, &tx_ring->tx_ring_state);
      else
          clear_bit(0, &tx_ring->tx_ring_state);
      return NDIS_STATUS_SUCCESS;
  }
  ```
- **返回值处理**: 始终返回 `NDIS_STATUS_SUCCESS`（0x00），**实际上无错误路径**
- **边界**: `set_bit()` / `clear_bit()` — Linux 内核 API
- **`TX_RING_LOW`/`TX_RING_HIGH`**: 定义于 `mt_hif_pci.h:276-278`（枚举）

---

## 全局条件编译分支汇总

### `cmm_mac_pci.c` 中的条件编译

| 行号 | 条件 | 分支内容 |
|------|------|---------|
| 18 | `#ifdef RTMP_MAC_PCI` | 整个文件内容（除 license） |
| 21 | `#ifdef LINUX` | 内核版本判断 |
| 22 | `#if (KERNEL_VERSION(5,4,0) < LINUX_VERSION_CODE)` | 定义空 `mmiowb()` |
| 25 | `#endif` (LINUX) | |
| 49 | `#ifdef CONFIG_STA_SUPPORT` | `RT28xxPciStaAsicWakeup` 和 `RT28xxPciStaAsicSleepAutoWakeup` |
| 66 | `#endif` (CONFIG_STA_SUPPORT) | |
| 67 | `#endif` (RTMP_MAC_PCI) | |

### `hif_pci.c` 中的条件编译

| 行号 | 条件 | 分支内容 |
|------|------|---------|
| 21-23 | `#ifdef RX_RPS_SUPPORT` | 额外 include `mac_mt/fmac/mt_fmac.h` |
| 63 | `#ifdef CONFIG_WIFI_MSI_SUPPORT` | `pci_handle_msi_irq` 函数体 (64-112) |
| 114 | `#endif` (CONFIG_WIFI_MSI_SUPPORT) | |
| 126 | `#ifdef MULTI_INTR_SUPPORT` | `pci_handle_multi_irq*` 五个函数 (127-166) |

---

## 函数指针注册与调用位置

| 函数指针 | 声明位置 | 调用位置 | 注册位置 |
|----------|---------|---------|---------|
| `chip_ops->get_rid_value` | `cmm_chip.h:635` | `hif_pci.c:84,85` | **未注册(NULL)** |
| `pci_hif_chip->isr` | `mt_hif_pci.h:555` | `hif_pci.c:91,99,100,109,123` | **外部边界** (`pci_hif_chip_init()`) |
| `pci_hif_chip->msi_isr_message3` | `mt_hif_pci.h:539` | `hif_pci.c:88,95` | **外部边界** |
| `pci_hif_chip->msi_isr_message4` | `mt_hif_pci.h:540` | `hif_pci.c:97` | **外部边界** |
| `pci_hif_chip->msi_isr_message2_pcie1` | `mt_hif_pci.h:541` | `hif_pci.c:107` | **外部边界** |
| `pci_hif_chip->multi_isr` | `mt_hif_pci.h:557` | `hif_pci.c:134` | **外部边界** |
| `pci_hif_chip->multi_isr_2nd` | `mt_hif_pci.h:558` | `hif_pci.c:144` | **外部边界** |
| `pci_hif_chip->multi_isr_3rd` | `mt_hif_pci.h:559` | `hif_pci.c:154` | **外部边界** |
| `pci_hif_chip->multi_isr_4th` | `mt_hif_pci.h:560` | `hif_pci.c:164` | **外部边界** |

---

## 返回值未被检查的位置

| 文件 | 行号 | 调用 | 问题 |
|------|------|------|------|
| `cmm_mac_pci.c` | 54 | `RTMPOffloadPm()` 返回值 `VOID` | 无返回值，没有错误指示 |
| `cmm_mac_pci.c` | 63 | `RTMPOffloadPm()` 返回值 `VOID` | 同上 |
| `mlme.c` | 896,907 | `AsicExtPmStateCtrl()` 返回 `INT32` | **在 `RTMPOffloadPm` 中被忽略**，返回 0 或 MCU 命令结果，调用者不检查 |
| `hif_pci.c` | 84-85 | `chip_ops->get_rid_value()` 返回 `UINT32` | 存在 NULL 指针解引用风险 |
| `hif_pci.c` | 178-180 | 环形队列计算 | 无溢出的运行时检查 |
| `hif_pci.c` | 193 | `tx_ring->tx_ring_full_cnt++` | 无溢出保护 |
| `hif_pci.c` | 202 | `tx_ring->tx_ring_full_cnt--` | 无下溢保护 |
| `hif_pci.c` | 212 | `test_bit()` 返回 `int` | 直接作为 BOOLEAN 返回，OK |
| `hif_pci.c` | 224-226 | `set_bit()`/`clear_bit()` 无返回值 | OK |
| `pci_main_dev.c` | 423,557 | `pci_hif_chip_init()` 返回值未检查 | 如果初始化失败，后续使用 `hif_chip` 可能崩溃 |

---

## 错误被静默消耗的地方

| 位置 | 描述 |
|------|------|
| `cmm_mac_pci.c:54,63` | `pStaCfg==NULL` 时整个调用被跳过，无错误日志 |
| `hif_pci.c:75-79` | MSI 向量号越界时打印错误并 `return`，中断丢失 |
| `mlme.c:896,907` | `AsicExtPmStateCtrl()` 返回值被直接丢弃 |
| `mlme.c:909-911` | PM4 非预期状态组合时仅打印一次 `No Need to handle this.`，不下发硬件 |

---

## 涉及的其他模块

| 模块 | 文件 | 关系 |
|------|------|------|
| **hw_ctrl** | `hdev_ctrl.c`, `cmm_asic.c`, `cmm_chip.c` | `hc_get_chip_ops`, `hc_get_hif_ctrl`, `AsicExtPmStateCtrl` |
| **chip/mt7992** | `mt7992.c` | `get_rid_value`（不同签名），`mt7992_chipOp_init` |
| **chip/mt7990** | `mt7990.c` | `get_rid_value`（不同签名），`mt7990_chipOp_init` |
| **os/linux** | `rt_linux.c`, `pci_main_dev.c` | `RtmpOsGetNetDevPriv`, PCI probe/remove |
| **include** | `rtmp.h`, `mt_hif_pci.h`, `cmm_chip.h`, `hdev_ctrl.h`, `mt_cmd.h`, `rt_linux.h` | 宏、结构体、函数声明 |
| **mac_mt/fmac** | `mt_fmac.h` | 条件包含（`#ifdef RX_RPS_SUPPORT`） |
| **Linux 内核** | — | `printk`, `test_bit`, `set_bit`, `clear_bit`, `netdev_priv`, PCI 框架 |
| **有源码模块（外部边界）** | — | `pci_hif_chip_init()`, 所有 `pci_hif_chip->*` 函数指针注册, MCU FW 命令接口 |

---

## 汇总

### 1. 调用链总条数

**17 条**

编号 1-17（包含编号7内部的5个子函数指针追溯）。

### 2. 涉及文件清单（含行号范围）

| 文件 | 行号范围 |
|------|---------|
| `hif/cmm_mac_pci.c` | 1-67 |
| `hif/hif_pci.c` | 1-230 |
| `include/os/rt_linux.h` | 683-694 |
| `include/os/rt_none.h` | 874 |
| `include/os/rt_drv.h` | 304 |
| `include/os/rt_linux_cmm.h` | 216 |
| `include/mcu/mt_cmd.h` | 2211,2215-2216 |
| `include/rtmp.h` | 8985 |
| `include/hw_ctrl/cmm_chip.h` | 635 |
| `include/hif/mt_hif_pci.h` | 127-630 |
| `include/hdev_ctrl.h` | 230,273 |
| `hw_ctrl/hdev_ctrl.c` | 1649-1655, 1660-1665, 2191-2197 |
| `hw_ctrl/cmm_asic.c` | 2004-2058 |
| `hw_ctrl/cmm_chip_mt.c` | 118,195 |
| `common/mlme.c` | 875-921 |
| `chip/mt7992/mt7992.c` | 6202-6206, 13131-13346 |
| `chip/mt7990/mt7990.c` | 5249-5253, 12234-... |
| `os/linux/rt_linux.c` | 1389-1392 |
| `os/linux/pci_main_dev.c` | 1-689 |

### 3. 有条件声明无定义的函数名

| 函数名 | 声明处 | 定义状态 |
|--------|-------|---------|
| `pci_hif_chip_init()` | 仅在 `pci_main_dev.c:423,557` 调用 | **仓库内无定义** — 有源码模块边界 |
| `pci_hif_chip_exit()` | 仅在 `pci_main_dev.c:526,574` 调用 | **仓库内无定义** — 有源码模块边界 |
| `MtCmdExtPmStateCtrl()` | 在 `cmm_asic.c:2052` 调用 | 有源码 MCU（走 AndesSendCmdMsg 路径） 命令接口 |
| `MtUniCmdPmStateCtrl()` | 在 `cmm_asic.c:2049` 调用 | 有源码 MCU（走 AndesSendCmdMsg 路径） 命令接口 |
| `LowPowerDebug()` | 在 `mlme.c:888` 调用 | 需追踪其定义 |

### 4. 条件编译宏出现位置汇总

| 宏 | 文件 | 行号 |
|----|------|------|
| `RTMP_MAC_PCI` | `cmm_mac_pci.c` | 18, 67 |
| `LINUX` | `cmm_mac_pci.c:21`, `mt_hif_pci.h:27` | |
| `(KERNEL_VERSION(5,4,0) < LINUX_VERSION_CODE)` | `cmm_mac_pci.c` | 22 |
| `CONFIG_STA_SUPPORT` | `cmm_mac_pci.c` | 49, 66 |
| `RX_RPS_SUPPORT` | `hif_pci.c` | 21 |
| `CONFIG_WIFI_MSI_SUPPORT` | `hif_pci.c` | 63, 114; `mt_hif_pci.h` | 92, 535, 539, 611 |
| `MULTI_INTR_SUPPORT` | `hif_pci.c` | 126, 166; `mt_hif_pci.h` | 506, 548, 556 |
| `CFG_BIG_ENDIAN` | `mt_hif_pci.h` | 126, 156, 166, 198, 210, 246 |
| `ERR_RECOVERY` | `mt_hif_pci.h` | 30, 39, 41, 57, 60, 82, 469 |
| `CUT_THROUGH` | `mt_hif_pci.h` | 447; `hdev_ctrl.c` | 2199 |
| `TXBF_SUPPORT` | `mt7992.c` | 13168 |
| `HWIFI_SUPPORT` | `pci_main_dev.c` | 51, 60, 65, 633, 652, 660 |
| `CONFIG_PM` | `pci_main_dev.c` | 92, 215 |
| `CONFIG_WIFI_MSI_SUPPORT` | `pci_main_dev.c` | 235, 267, 414, 429, 518 |
| `WIFI_UNIFIED_COMMAND` | `cmm_asic.c` | 2029, 2047 |
| `MT_MAC` | `cmm_asic.c` | 2025 |

### 5. 所有函数指针注册和调用位置

（见上方"函数指针注册与调用位置"表格）

### 6. 所有返回值没被检查的地方

（见上方"返回值未被检查的位置"表格）

### 7. 所有错误被静默消耗的地方

（见上方"错误被静默消耗的地方"表格）

### 8. 涉及的其他模块名称

（见上方"涉及的其他模块"表格）

---

## 关键发现

### [红] 严重：`get_rid_value` 函数指针未初始化

`chip_ops->get_rid_value`（声明于 `cmm_chip.h:635`）在 `mt7992_chipOp_init()` 和 `mt7990_chipOp_init()` 中从未被赋值。如果 `CONFIG_WIFI_MSI_SUPPORT=y` 且 MSI 中断触发，`hif_pci.c:84` 通过 NULL 函数指针调用会导致内核崩溃。

同时，本地定义的 `get_rid_value(struct pci_hif_chip *pci_hif)`（`mt7992.c:6203`）签名是 `(struct pci_hif_chip *)`，而 `chip_ops` 中声明的签名是 `(VOID)`，这两个是不同的函数。

### [黄] 注意：`DEFAULT_RID` 未在公共头文件中定义

`hif_pci.c:71,86` 使用 `DEFAULT_RID`，但该宏只定义在芯片特定源文件中（`mt7992.c:6202`, `mt7990.c:5249`），不在任何头文件中。编译依赖芯片特定源文件先于 `hif_pci.c` 被编译或 `rt_config.h` 间接包含。

### [黄] 注意：所有 `pci_hif_chip->*` 函数指针均为外部边界

`pci_hif_chip->isr`, `->msi_isr_message3/4`, `->msi_isr_message2_pcie1`, `->multi_isr*` 全部通过外部函数 `pci_hif_chip_init()` 初始化，该函数在本仓库中无定义。

### [黄] 注意：`pci_get_tx_ring_by_ridx` 无边界检查

`mt_hif_pci.h:606-608` 的 `static inline` 函数直接返回 `pci_hif->tx_ring[resource_idx]`，不做数组越界判断，调用者需自行保证 `resource_idx` 有效。
