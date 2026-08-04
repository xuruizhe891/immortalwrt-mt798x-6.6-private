# 全链追溯报告：`cmm_asic_mt_fw.c`

## 基本信息

| 项目 | 内容 |
|---|---|
| 源文件 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/cmm_asic_mt_fw.c` |
| 总行数 | 2209 |
| 模块 | `hw_ctrl` — ASIC ↔ 固件通信抽象层 |
| 源码性质 | 开源（MediaTek SDK 公开部分） |
| 编译条件核心宏 | `WIFI_UNIFIED_COMMAND`（新旧命令路径切换） |

## 条件编译宏清单

| 宏 | 作用域 | 用途 |
|---|---|---|
| `WIFI_UNIFIED_COMMAND` | 全文件 | **主开关**：UniCmd（统一命令）vs CmdExt（扩展命令）路径切换 |
| `DOT11_EHT_BE` | L80–L99, L1836–L1928 | EHT（WiFi 7）BE 特性：DSCB、EML OP、TX CAP、AT2LM、NT2LM |
| `HTC_DECRYPT_IOT` | L171–L218 | 旧芯片（MT7615/MT7622）WCID AAD/OM 兼容路径 |
| `MBSS_AS_WDS_AP_SUPPORT` / `APCLI_AS_WDS_STA_SUPPORT` | L241–L272 | WDS 4-Address 头转换 |
| `DOT11_N_SUPPORT` | L286+, L433–L468, L501–L532 | HT（802.11n）WTBL TLV |
| `DOT11_VHT_AC` | L289–L292, L456–L465, L523–L531 | VHT（802.11ac）WTBL TLV |
| `HDR_TRANS_TX_SUPPORT` | L296, L353, L381, L425 | Tx 头转换 |
| `HDR_TRANS_RX_SUPPORT` | L296, L425, L540 | Rx 头转换 |
| `TXBF_SUPPORT` | L304–L307, L475–L483, L557–L569, L1752–L1761 | 波束成形 |
| `CFG_SUPPORT_FALCON_PP` | L86–L95 (在 DOT11_EHT_BE 内) | Falcon PP（封包处理）引擎 |
| `ZERO_PKT_LOSS_SUPPORT` | L911–L924 | 零丢包：skip_tx 查询/设置 |
| `SW_CONNECT_SUPPORT` | L781–L795 | 软件连接模式密钥安装 |
| `VLAN_SUPPORT` | L1812–L1834 | VLAN ID/PCP 更新 |
| `TXRX_STAT_SUPPORT` | L1943–L2208 | Tx/Rx 统计计数器获取 |
| `MT_MAC` | L1752 | 与 TXBF_SUPPORT 联用 |
| `A4_CONN` | L392, L404 | A4 连接头转换 |
| `HWIFI_SUPPORT` | (cmm_fw_uni_cmd.c) | HWIFI 框架支持 |

---

## 调用链完整追溯

### 调用链总图

```
cmm_asic_mt_fw.c  (2209L, 当前文件)
├── MtAsic* / mtf_asic* / mt_asic*  — 公开 API（约 45 个函数）
│
├── 分支路径选择:
│   ├── [WIFI_UNIFIED_COMMAND]  →  UniCmd* / MtUniCmd*  (cmm_fw_uni_cmd.c)
│   └── [else]                  →  CmdExt* / MtCmd*     (fw_cmd.c / mt_cmd.c)
│
├── 下层公共汇聚点:
│   └── AndesSendCmdMsg()       (hdev_ctrl.c:147)
│       └── hdev_ops->mcu_tx()  — 函数指针 (hwifi_main.c:1744)
│           └── hwifi_mcu_tx()  (hwifi_main.c:1269)
│               └── mac_dev->ops->mcu_tx()  — 函数指针 (mac_ops.c:388)
│                   └── mtk_ge_mcu_tx()     (mac_ops.c:295)
│                       └── mtk_mcu_tx()    (mcu/mcu.c:330)
│                           └── mtk_mcu_tx_nocheck() (mcu/mcu.c:268)
│                               └── mcu_send_message() (mcu/mcu.c:177)
│                                   ├── _mcu_msg_send() (mcu/mcu.c:162)
│                                   │   └── mcu_entry->ops->tx()  — 函数指针
│                                   │       └── mcu_wm_tx()  (mcu_wm.c:764)
│                                   │           ├── mtk_hw_write_mcu_txd() (hw_ops.h:100)
│                                   │           │   └── dev->hw_ops.write_mcu_txd[_uni_cmd]()
│                                   │           │       ★ ★ ★ 有源码 A ★ ★ ★
│                                   │           └── mtk_bus_dma_tx_mcu_queue() (bus.h:758)
│                                   │               └── trans->dma_ops->tx_mcu_queue()
│                                   │                   ★ ★ ★ 有源码 B ★ ★ ★
│                                   └── mcu_wait_response()  (等待固件响应)
│
└── 最终硬件边界:
    └── pci_dma_kick_queue()  (mtk_pci_dma.c:1116)
        └── bus_write(mmio_addr, head_ptr)
            ★ ★ ★ 最终有源码：MMIO 寄存器写 (doorbell) ★ ★ ★
```

---

### 详细分函数调用链

#### 1. 设备信息（DEV Info）

| 函数 | 行 | 条件编译分支 | 下一级 |
|---|---|---|---|
| `MtAsicSetDevMacByFw()` | 32 | `WIFI_UNIFIED_COMMAND` + `uni_cmd_support` → `UniCmdDevInfoUpdate` | `cmm_fw_uni_cmd.c` |
| | | else → `CmdExtDevInfoUpdate` | `fw_cmd.c` |

#### 2. BSS 信息

| 函数 | 行 | 分支 | 下一级 |
|---|---|---|---|
| `MtAsicSetBssidByFw()` | 64 | `WIFI_UNIFIED_COMMAND` + `uni_cmd_support` → `UniCmdBssInfoUpdate` | `cmm_fw_uni_cmd.c` |
| | | else → `CmdExtBssInfoUpdate` | `fw_cmd.c` |

#### 3. DSCB（EHT BE）

| 函数 | 行 | 分支 | 下一级 |
|---|---|---|---|
| `MtAsicUpdateDscbInfo()` | 81 | `WIFI_UNIFIED_COMMAND` + `CFG_SUPPORT_FALCON_PP` + `uni_cmd_support` → `UniCmdPPCapCtrl` | `cmm_fw_uni_cmd.c` |
| | | else → `NDIS_STATUS_FAILURE` | |

#### 4. STA 记录

| 函数 | 行 | 分支 | 下一级 |
|---|---|---|---|
| `MtAsicSetStaRecByFw()` | 102 | `WIFI_UNIFIED_COMMAND` + `uni_cmd_support` → `UniCmdStaRecUpdate` | `cmm_fw_uni_cmd.c` |
| | | else → `CmdExtStaRecUpdate` | `fw_cmd.c` |
| `MtAsicUpdateStaRecBaByFw()` | 119 | `WIFI_UNIFIED_COMMAND` + `uni_cmd_support` → `UniCmdStaRecBaUpdate` | `cmm_fw_uni_cmd.c` |
| | | else → `CmdExtStaRecBaUpdate` | `fw_cmd.c` |
| `MtAsicUpdateStaRecPsmByFw()` | 220 | `WIFI_UNIFIED_COMMAND` + `uni_cmd_support` → `UniCmdStaRecPsmUpdate` | `cmm_fw_uni_cmd.c` |
| | | else → `CmdExtStaRecPsmUpdate` | `fw_cmd.c` |

#### 5. WCID（Wireless Client ID）操作

| 函数 | 行 | 分支 | 下一级 |
|---|---|---|---|
| `MtAsicDelWcidTabByFw()` | 155 | 无条件 → `CmdExtWtblUpdate` | `fw_cmd.c:1015` |
| `MtAsicSetWcidAAD_OMByFw()` (`HTC_DECRYPT_IOT`) | 175 | 无条件 → `WtblDwSet` | `fw_cmd.c:1550` |
| `MtAsicUpdateStaRecAadOmByFw()` (`HTC_DECRYPT_IOT`) | 200 | `WIFI_UNIFIED_COMMAND` + `uni_cmd_support` → `UniCmdStaRecAADOmUpdate` | `cmm_fw_uni_cmd.c` |
| | | else → `CmdExtStaRecAADOmUpdate` | `fw_cmd.c` |

#### 6. WTBL TLV 批量更新

| 函数 | 行 | 说明 |
|---|---|---|
| `MtAsicUpdateRxWCIDTableByFw()` | 273 | 构造完整 WTBL TLV（WTBL_GENERIC/RX/HT/VHT/TX_PS/HDR_TRANS/SECURITY/RDG/BF/SMPS/SPE），末尾调用 `CmdExtWtblUpdate()` |
| `MtAsicUpdateBASessionByWtblTlv()` | 592 | 构造 WTBL_BA TLV → `CmdExtWtblUpdate()` |
| `MtAsicUpdateBASessionByFw()` | 651 | 包含 BA win_size 计算 → `CmdExtWtblUpdate()` |
| `MtAsicUpdateBASessionOffloadByFw()` | 718 | BA winsize 卸载到 FW → `CmdExtWtblUpdate()` |

#### 7. 密钥安装

| 函数 | 行 | 分支 | 下一级 |
|---|---|---|---|
| `MtAsicAddRemoveKeyTabByFw()` | 771 | `SW_CONNECT_SUPPORT` 检查 dummy WCID 跳过 | |
| | | `WIFI_UNIFIED_COMMAND` + `uni_cmd_support` → `UniCmdStaRecUpdate`（含 `STA_REC_INSTALL_KEY_FEATURE`） | `cmm_fw_uni_cmd.c` |
| | | else → `chip_fill_key_install_cmd()` + `CmdExtWtblUpdate()` | `cmm_chip.c:653` / `fw_cmd.c:1015` |

#### 8. SMPS / TSC

| 函数 | 行 | 下一级 |
|---|---|---|
| `MtAsicSetSMPSByFw()` | 829 | `CmdExtWtblUpdate()` |
| `MtAsicGetTxTscByFw()` | 842 | `WIFI_UNIFIED_COMMAND` + `uni_cmd_support` → `UniCmdSetRecSecPnInfo` |
| | | else → `CmdExtWtblUpdate(QUERY_WTBL)` |

#### 9. 零丢包（ZERO_PKT_LOSS_SUPPORT）

| 函数 | 行 | 下一级 |
|---|---|---|
| `mtf_read_skip_tx()` | 912 | `UniCmdWcidSkipTx()` |
| `mtf_update_skip_tx()` | 920 | `UniCmdWcidSkipTx()` |

#### 10. WTBL 调试接口

| 函数 | 行 | 下一级 |
|---|---|---|
| `mt_wtbltlv_debug()` | 926 | 按 WTBL tag（0–15）分派 → `CmdExtWtblUpdate(SET_WTBL/QUERY_WTBL)` |

#### 11. RTS 阈值 / RDG / WMM / EDCA

| 函数 | 行 | 分支 | 下一级 |
|---|---|---|---|
| `MtAsicUpdateRtsThldByFw()` | 1300 | `WIFI_UNIFIED_COMMAND` + `uni_cmd_support` → `UniCmdUpdateRTSThreshold` | `cmm_fw_uni_cmd.c` |
| | | else → `MtCmdUpdateProtect()` | `mt_cmd.c:9158` |
| `MtAsicSetRDGByFw()` | 1330 | 无条件 → `MtCmdSetRdg()` | `mt_cmd.c:9191` |
| `MtAsicGetWmmParamByFw()` | 1345 | 无条件 → `MtCmdGetEdca()` | `mt_cmd.c:10181` |
| `MtAsicSetWmmParam()` | 1381 | 无条件 → `MtCmdEdcaParameterSet()` | `mt_cmd.c:5995` |
| `MtAsicUniCmdSetWmmParam()` (`WIFI_UNIFIED_COMMAND`) | 1439 | 无条件 → `MtUniCmdEdcaParameterSet()` | `cmm_fw_uni_cmd.c:6224` |
| `MtAsicSetEdcaParm()` | 1494 | 无条件 → `MtCmdEdcaParameterSet()` | `mt_cmd.c:5995` |
| `MtAsicUniCmdSetEdcaParm()` (`WIFI_UNIFIED_COMMAND`) | 1522 | 无条件 → `MtUniCmdEdcaParameterSet()` | `cmm_fw_uni_cmd.c:6224` |

#### 12. TSF / 时隙

| 函数 | 行 | 分支 | 下一级 |
|---|---|---|---|
| `MtAsicGetTsfTimeByFirmware()` | 1550 | `WIFI_UNIFIED_COMMAND` + `uni_cmd_support` → `UniCmdGetTsfTime` | `cmm_fw_uni_cmd.c` |
| | | else → `MtCmdGetTsfTime` | `mt_cmd.c:10056` |
| `MtAsicGetTsfDiffTime()` | 1579 | `WIFI_UNIFIED_COMMAND` + `uni_cmd_support` → `UniCmdGetTsfDiffTime` | `cmm_fw_uni_cmd.c` |
| `MtAsicSetSlotTime()` | 1606 | 无条件 → `MtCmdSlotTimeSet()` | `mt_cmd.c:6045` |
| `MtAsicUniCmdSetSlotTime()` (`WIFI_UNIFIED_COMMAND`) | 1614 | 无条件 → `MtUniCmdSlotTimeSet()` | `cmm_fw_uni_cmd.c:1925` |

#### 13. CCA / MAC TxRx 控制

| 函数 | 行 | 分支 | 下一级 |
|---|---|---|---|
| `MtAsicGetChBusyCntByFw()` | 1623 | 无条件 → `MtCmdGetChBusyCnt()` | `mt_cmd.c:10009` |
| `MtAsicGetCCACnt()` | 1631 | `WIFI_UNIFIED_COMMAND` + `uni_cmd_support` → `UniCmdMib` | `cmm_fw_uni_cmd.c` |
| | | else → `MtCmdMultipleMibRegAccessRead` | `mt_cmd.c:3012` |
| `MtAsicSetMacTxRxByFw()` | 1658 | `WIFI_UNIFIED_COMMAND` + `uni_cmd_support` → `UniCmdSetMacTxRx` | `cmm_fw_uni_cmd.c` |
| | | else → `MtCmdSetMacTxRx` | `mt_cmd.c:10285` |
| `MtAsicSetRxvFilter()` | 1672 | `WIFI_UNIFIED_COMMAND` + `uni_cmd_support` → `UniCmdRxvCtrl` | `cmm_fw_uni_cmd.c` |
| | | else → `MtCmdSetRxvFilter` | `mt_cmd.c:10323` |

#### 14. BSS 同步

| 函数 | 行 | 下一级 |
|---|---|---|
| `MtAsicDisableSyncByFw()` | 1686 | `CmdSetSyncModeByBssInfoUpdate()` |
| `MtAsicEnableBssSyncByFw()` | 1717 | `CmdSetSyncModeByBssInfoUpdate()` |

#### 15. Rx 头转换

| 函数 | 行 | 分支 | 下一级 |
|---|---|---|---|
| `MtAsicRxHeaderTransCtl()` | 1763 | `WIFI_UNIFIED_COMMAND` + `uni_cmd_support` → `UniCmdRxHdrTrans` | `cmm_fw_uni_cmd.c` |
| | | else → `CmdRxHdrTransUpdate` | `fw_cmd.c` |
| `MtAsicRxHeaderTaranBLCtl()` | 1790 | `WIFI_UNIFIED_COMMAND` + `uni_cmd_support` → `UniCmdRxHdrTrans` | `cmm_fw_uni_cmd.c` |
| | | else → `CmdRxHdrTransBLUpdate` | `fw_cmd.c` |

#### 16. VLAN（VLAN_SUPPORT）

| 函数 | 行 | 分支 | 下一级 |
|---|---|---|---|
| `mt_asic_update_vlan_id_by_fw()` | 1813 | `WIFI_UNIFIED_COMMAND` + `uni_cmd_support` → `UniCmdVLANUpdate` else → `cmd_vlan_update` | `cmm_fw_uni_cmd.c` |
| `mt_asic_update_vlan_priority_by_fw()` | 1824 | 同上 | |

#### 17. EHT BE MLD 操作（DOT11_EHT_BE）

| 函数 | 行 | 下一级 |
|---|---|---|
| `mtf_asic_sta_eml_op_update()` | 1837 | `UniCmdStaRecEmlOp()` |
| `mtf_asic_tx_cap_update()` | 1868 | `UniCmdStaRecTxCapUpdate()` |
| `mtf_asic_at2lm_res_req()` | 1900 | `UniCmdMldAt2lmReq()` |
| `mtf_asic_nt2lm_req()` | 1908 | `UniCmdPeerMldNt2lmReq()` |
| `mtf_asic_reconfig_rm_link_req()` | 1915 | `UniCmdMldReconfigRmLinkReq()` |
| `mtf_asic_set_reconfig_tmr()` | 1922 | `UniCmdMldReconfigTmr()` |

#### 18. LPI

| 函数 | 行 | 分支 | 下一级 |
|---|---|---|---|
| `MtAsicSetLpi()` | 1930 | `WIFI_UNIFIED_COMMAND` + `uni_cmd_support` → `UniCmdSetLpi` | `cmm_fw_uni_cmd.c` |

#### 19. Tx/Rx 统计（TXRX_STAT_SUPPORT）

| 函数 | 行 | 下一级 |
|---|---|---|
| `mt_asic_get_mib_txrx_cnts()` | 1944 | `UniCmdMib()` + `MtCmdGetTxStatistic()` |
| `mt_asic_get_all_rate_cnts()` | 2190 | `MtCmdGetAllRateInfo()` |
| `mt_asic_get_stbc_cnts()` | 2196 | `MtCmdGetStbcInfo()` |
| `mt_asic_get_gi_cnts()` | 2202 | `MtCmdGetGiInfo()` |

---

### 下层函数 → 有源码详细展开

#### A. `CmdExtWtblUpdate()` — `fw_cmd.c:1015`

```
CmdExtWtblUpdate(pAd, wcid, op, buf, len)
├── [WIFI_UNIFIED_COMMAND + uni_cmd_support] → UniCmdWtblUpdate()  ← 内部重定向到 UniCmd 路径
└── [else]
    ├── AndesAllocCmdMsg()              → 分配命令消息 (andes_core.c)
    ├── AndesInitCmdMsg() / AndesAppendCmdMsg() → 填充 TLV
    └── AndesSendCmdMsg(msg)            → 发送到硬件
```

#### B. `AndesSendCmdMsg()` — `hdev_ctrl.c:147`

```
AndesSendCmdMsg(ad, msg)
├── [ERR_RECOVERY] → 检查是否在 SER（系统错误恢复）期间
└── ctrl->hdev_ops->mcu_tx(ad, msg)   ★ 函数指针
    └── 注册为 hwifi_mcu_tx()  (hwifi_main.c:1744)
```

#### C. `hwifi_mcu_tx()` — `hwifi_main.c:1269`

```
hwifi_mcu_tx(ad, msg)
├── 构造 mtk_mac_mcu_msg 结构
├── WLAN_HOOK_CALL(TX_CMD_TO_HWIFI, ...)  ← 钩子点
└── mac_dev->ops->mcu_tx(&mac_dev->hw, &mcu_msg)   ★ 函数指针
    └── 注册为 mtk_ge_mcu_tx()  (mac_ops.c:388)
        └── mtk_mcu_tx()  (mcu/mcu.c:330)
```

#### D. `mtk_mcu_tx()` — `mcu/mcu.c:330`

```
mtk_mcu_tx(dev, mcu_txblk)
├── mtk_mcu_tx_wo()  (WO 卸载路径，特定命令走 WO 队列)
└── mtk_mcu_tx_nocheck()  (mcu/mcu.c:268)
    └── mcu_send_message()  (mcu/mcu.c:177)
        ├── _mcu_msg_send()  (mcu/mcu.c:162)
        │   └── mcu_entry->ops->tx(dev, mcu_entry, mcu_txblk)
        │       └── mcu_wm_tx()  (mcu_wm.c:764)  — WM MCU 队列发送
        │           ├── mtk_hw_write_mcu_txd(dev, mcu_txblk)  (hw_ops.h:100)
        │           │   ├── dev->hw_ops.write_mcu_txd_uni_cmd()  ★ 有源码 A
        │           │   └── dev->hw_ops.write_mcu_txd()          ★ 有源码 A
        │           └── mtk_bus_dma_tx_mcu_queue(trans, skb, Q_TX_CMD_WM)  (bus.h:758)
        │               └── trans->dma_ops->tx_mcu_queue()       ★ 有源码 B
        │                   └── pci_dma_tx_mcu_queue()  (mtk_pci_dma.c:2418)
        │                       └── pci_dma_tx_queue_skb_raw()  (mtk_pci_dma.c:2381)
        │                           └── pci_dma_kick_queue()  (mtk_pci_dma.c:1116)
        │                               └── bus_write(mmio_addr, head_ptr)
        │                                   ★ ★ ★ 最终 MMIO 写（doorbell） ★ ★ ★
        └── mcu_wait_response()  (mcu/mcu.c:108)
            └── 等待固件事件响应
```

---

## 有源码总结

### 边界层级

| 层级 | 边界类型 | 具体位置 | 文件 | 行 |
|---|---|---|---|---|
| **1** | hdev_ops 函数指针 | `ctrl->hdev_ops->mcu_tx()` | `hdev_ctrl.c` | 174 |
| **2** | mac_dev ops 函数指针 | `mac_dev->ops->mcu_tx()` | `hwifi_main.c` | 1339 |
| **3** | mcu_entry ops 函数指针 | `mcu_entry->ops->tx()` | `mcu/mcu.c` | 173 |
| **4** | hw_ops 函数指针（TXD 描述符写入） | `dev->hw_ops.write_mcu_txd[_uni_cmd]()` | `hw_ops.h` | 103–107 |
| **5** | dma_ops 函数指针（DMA 入队） | `trans->dma_ops->tx_mcu_queue()` | `bus.h` | 761 |
| **6** | **MMIO 寄存器写（最终硬件边界）** | `bus_write(q->hw_cidx_addr, q->head)` | `mtk_pci_dma.c` | 1119 |

### 边界性质

- **边界 1–3**：通过函数指针表间接调用，具体实现由芯片驱动（如 `bmac.c`/`fmac.c`）注册。这些实现**在源码树中存在部分定义**（如 `mtk_ge_mcu_tx`/`mtk_mcu_tx`/`mcu_wm_tx`），但仍通过 hw_ops / dma_ops 桥接到底层硬件代码。
- **边界 4–5**：`hw_ops.write_mcu_txd` 写入硬件 TX 描述符寄存器格式；`dma_ops.tx_mcu_queue` 将 SKB 提交到 DMA 队列。具体实现位于：
  - `mtk_pci_dma.c`（PCIe 总线）→ `pci_dma_tx_mcu_queue` → `pci_dma_tx_queue_skb_raw`
  - `en_npu.c`（NPU 总线）→ `npu_tx_mcu_queue`
  - `mtk_wed.c`（WED DMA 引擎）→ `wed_tx_mcu_queue`
- **边界 6（最终硬件边界）**：`bus_write(offset, value)` 是内联 MMIO 写操作（`writel`），直接写入芯片寄存器地址 `q->hw_cidx_addr`。此时命令已通过 DMA 放置到共享内存，doorbell 写操作唤醒固件处理。此后的执行完全在固件内部。

### UniCmd 路径 vs CmdExt 路径关系

重要发现：即使在 CmdExt 路径（`CmdExtWtblUpdate`/fw_cmd.c），内部仍会**再次检查** `WIFI_UNIFIED_COMMAND + uni_cmd_support`，若满足则**重定向到** `UniCmdWtblUpdate`。因此在实际运行时，两个路径最终汇聚到同一套 AndesSendCmdMsg 发送机制。CmdExt 仅在 `uni_cmd_support == 0` 时作为真后备路径。

### 代码结构结论

| 层次 | 文件 | 行数 | 源码性质 |
|---|---|---|---|
| API 抽象层 | `cmm_asic_mt_fw.c` | 2209 | 开源 |
| UniCmd 命令构造 | `cmm_fw_uni_cmd.c` | 36689 | 开源（含条件编译保护） |
| CmdExt 命令构造 | `fw_cmd.c` | 5788 | 开源 |
| MtCmd 基础命令 | `mt_cmd.c` | 约 10500 | 开源 |
| Andes 核心 + MCU 入口 | `andes_core.c` + `mcu/mcu.c` + `mcu/mcu_wm.c` | ~1700 | 开源 |
| **hw_ops / dma_ops 具体实现** | `hw_ops.h`/`bus.h` → 芯片级 `bmac.c`/`fmac.c` + 总线 `mtk_pci_dma.c` | 数千行 | 开源但通过函数指针调用 |
| **最终 MMIO doorbell** | `bus_write()` → `writel()` | 内联 | 标准 Linux MMIO |
| **固件内部** | MCU 固件二进制 | — | **完全有源码** |

**关键结论**：所有源码层的边界都可以被追溯。真正的"有源码"不在当前源码树中——有源码部分在固件镜像（Firmware binary）中，运行在芯片内部的 Andes MCU 上。主机侧（Linux 驱动侧）最终通过 `bus_write()` 进行 MMIO doorbell 操作来通知固件，这和 PCIe/NIC 驱动的通用模式一致。
