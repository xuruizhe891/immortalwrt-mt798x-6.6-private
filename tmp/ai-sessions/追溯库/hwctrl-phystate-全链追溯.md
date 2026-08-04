# 全链追溯报告: hw_ctrl/phy/phystate/phystate.c

> **文件**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/phy/phystate/phystate.c`
> **总行数**：1235 行
> **分析日期**：2026-07-11
> **范围**：条件编译全分支读取，调用链追至有源码

---

## 1. 文件结构总览

| 区间 | 函数/段 | 角色 |
|------|---------|------|
| L1-70 | 头部注释、Include、类型前向声明 | 标准 OpenWrt/MediaTek 驱动头文件 |
| **L71-164** | **`PhyStatGetRssi()`** | **公开API：获取RSSI，上层调用入口** |
| **L166-177** | **`PhyStatGetCnInfo()`** | **公开API：获取C/N信息** |
| L179-223 | `ShowTxPhyRate()` | debugfs/iwinfo 回显函数 |
| L225-258 | `ShowLastRxPhyRate()` | debugfs/iwinfo 回显函数 |
| L260-374 | `ShowRxPhyRate()` | debugfs/iwinfo 回显函数 + rxv stat 解析 |
| **L376-425** | **`MtCmdPhyGetRxRate()`** | **命令通道：单STA RX速率查询** |
| **L427-494** | **`MtCmdPhyGetMutliRxRate()`** | **命令通道：多STA RX速率批量查询** |
| **L498-551** | **`MtCmdPhyShowInfo()`** | **命令通道：TX/RX PHY速率显示命令** |
| L553-582 | `EventPhyStatHandler()` | 固件事件派发器 |
| L584-598 | `EventPhyStatTxRate()` | TX 速率固件事件解析 |
| L600-615 | `EventPhyStatRxRate()` | RX 速率固件事件解析 |
| L617-625 | `EventPhyStatPER()` | PER 固件事件解析 |
| **L627-673** | **`MtCmdGetRssi()`** | **命令通道：单STA RSSI查询** |
| **L675-721** | **`MtCmdGetPER()`** | **命令通道：单STA PER查询** |
| **L723-771** | **`MtCmdMultiRssi()`** | **命令通道：多STA RSSI批量查询** |
| **L773-813** | **`MtCmdGetCnInfo()`** | **命令通道：C/N信息查询** |
| **L815-854** | **`MtCmdSetTxTdCck()`** | **条件编译：`#ifdef SPECIAL_11B_OBW_FEATURE`** |
| **L856-884** | **`MtCmdGetAllRateInfo/StbcInfo/GiInfo()`** | **条件编译：`#ifdef TXRX_STAT_SUPPORT`** |
| L886-1234 | **`Show_Phy_State_Dbg_Info()`** | **大型调试入口：PhyStateCat 0~12 分支分发** |

---

## 2. 条件编译分支清单（共24处 `#ifdef`/`#if`）

| # | 行号 | 条件宏 | 分支表现 | 影响函数 |
|---|------|--------|----------|---------|
| 1 | L98 | `CONFIG_WLAN_SERVICE` | ATE测试模式下取`rx_stat->RSSI[]`，否则遍历MAC表 | `PhyStatGetRssi()` |
| 2 | L188 | `CONFIG_AP_SUPPORT` | 取AP索引ioctl_if | `ShowTxPhyRate()` |
| 3 | L201 | `CONFIG_STA_SUPPORT` | AP未取到时fallback到STA | `ShowTxPhyRate()` |
| 4 | L272 | `CONFIG_AP_SUPPORT` | 同上 | `ShowRxPhyRate()` |
| 5 | L285 | `CONFIG_STA_SUPPORT` | 同上 | `ShowRxPhyRate()` |
| 6 | L385 | `WIFI_UNIFIED_COMMAND` | **主分支**：UniCmd vs Andes | `MtCmdPhyGetRxRate()` |
| 7 | L405 | `CFG_BIG_ENDIAN` | BE字节序转换 | `MtCmdPhyGetRxRate()` |
| 8-9 | L434/L482 | `WIFI_UNIFIED_COMMAND` / `CFG_BIG_ENDIAN` | 同上 | `MtCmdPhyGetMutliRxRate()` |
| 10 | L505 | `WIFI_UNIFIED_COMMAND` | 同上 | `MtCmdPhyShowInfo()` |
| 11-12 | L634/L651 | `WIFI_UNIFIED_COMMAND` / `CFG_BIG_ENDIAN` | 同上 | `MtCmdGetRssi()` |
| 13-14 | L682/L699 | `WIFI_UNIFIED_COMMAND` / `CFG_BIG_ENDIAN` | 同上 | `MtCmdGetPER()` |
| 15-16 | L730/L760 | `WIFI_UNIFIED_COMMAND` / `CFG_BIG_ENDIAN` | 同上 | `MtCmdMultiRssi()` |
| 17 | L780 | `WIFI_UNIFIED_COMMAND` | 同上 | `MtCmdGetCnInfo()` |
| 18 | L815 | `SPECIAL_11B_OBW_FEATURE` | 整个函数存在 | `MtCmdSetTxTdCck()` |
| 19-21 | L822/L837/L840 | `WIFI_UNIFIED_COMMAND` / 同上 / `CFG_BIG_ENDIAN` | 同上 | 同上 |
| 22 | L856 | `TXRX_STAT_SUPPORT` | 存在三个函数 | `MtCmdGetAllRateInfo/StbcInfo/GiInfo()` |
| 23-24 | L860/L869/L878 | `WIFI_UNIFIED_COMMAND` | 多内部条件 | 同上 |

---

## 3. 调用链追溯（8条完整路径）

### 路径 A：`PhyStatGetRssi()` → `chip_get_rssi()` → `ops->rssi_get()` → `MtCmdGetRssi()` → Andes → MCU

```
用户态/核心态
  │
  ├─ PhyStatGetRssi()  [L71, public API]
  │    ├── [#ifdef CONFIG_WLAN_SERVICE  ATE_ON() → 直接读rx_stat->RSSI]
  │    │
  │    └── [正常模式] 遍历MAC表 → entry_get(pAd, i) → chip_get_rssi()
  │          │
  │          └─ cmm_chip.c:L109  chip_get_rssi() 
  │               └── ops->rssi_get(pAd, Wcid, RssiSet)
  │                     │
  │                     └─ mt7992.c:L3191  mt7992_rssi_get()
  │                           │  (wraps MtCmdGetRssi + unpack rssi_rpt)
  │                           └─ MtCmdGetRssi()  [L627]
  │                                 │
  │                                 ├─ [#ifdef WIFI_UNIFIED_COMMAND]
  │                                 │    └─ UniCmdPerStaGetRssi()  ☯ 闭源
  │                                 │
  │                                 └─ [#else — Andes经典消息通道]
  │                                      AndesAllocCmdMsg()
  │                                      AndesInitCmdMsg() / AndesAppendCmdMsg()
  │                                      chip_cmd_tx()  ─── cmm_chip.c:L52
  │                                           └─ ops->MtCmdTx()
  │                                                 └─ MtCmdSendMsg()  ─── andes_core.c:L1007
  │                                                       └─ AndesSendCmdMsg()  ─── hdev_ctrl.c:L147
  │                                                             └─ ctrl->hdev_ops->mcu_tx()
  │                                                                   └─ hwifi_mcu_tx()  ─── hwifi_main.c:L1269
  │                                                                         └─ mac_dev->ops->mcu_tx()
  │                                                                               └─ ☯【有源码】MTK MAC层
  │                                                                                  (mtk_mac_dev_ops.mcu_tx)
  └──────────────────────────────────────────────────────────────────────
```

### 路径 B：`PhyStatGetCnInfo()` → `chip_get_cninfo()` → `ops->cninfo_get()` → `MtCmdGetCnInfo()` → Andes → MCU

```
PhyStatGetCnInfo()  [L166, public API]
  └─ chip_get_cninfo()  ─── cmm_chip.c:L118
       └─ ops->cninfo_get()
            └─ mt7992_cninfo_get()  ─── mt7992.c:L3601
                 └─ MtCmdGetCnInfo()  [L773]
                      ├─ UniCmdStateGetCnInfo()  ☯ 闭源 [WIFI_UNIFIED_COMMAND]
                      └─ Andes通道 → chip_cmd_tx() → MtCmdSendMsg()
                           → AndesSendCmdMsg() → hwifi_mcu_tx()
                           → mac_dev->ops->mcu_tx()  ☯ 闭源
```

### 路径 C：`ShowTxPhyRate()` → `MtCmdPhyShowInfo()` → Andes → MCU

```
ShowTxPhyRate()  [L179]
  └─ MtCmdPhyShowInfo(pAd, CMD_PHY_STATE_TX_PHYRATE, bandIdx)  [L498]
       ├─ UniCmdStateGetTxRxPhyRate()  ☯ 闭源 [WIFI_UNIFIED_COMMAND]
       └─ Andes通道 → chip_cmd_tx() → → mac_dev->ops->mcu_tx()  ☯ 闭源
```

### 路径 D：`ShowLastRxPhyRate()` → `MtCmdPhyGetRxRate()` → Andes → MCU

```
ShowLastRxPhyRate()  [L225]
  └─ MtCmdPhyGetRxRate(pAd, CMD_PHY_STATE_CONTENTION_RX_PHYRATE, ...)  [L376]
       ├─ UniCmdPerStaGetRxRate()  ☯ 闭源 [WIFI_UNIFIED_COMMAND]
       └─ Andes通道 → chip_cmd_tx() → → mac_dev->ops->mcu_tx()  ☯ 闭源
            └─ RSP_HANDLER: phyStateEventDispatcher
```

### 路径 E：`ShowRxPhyRate()` → `MtCmdPhyShowInfo()` + 本地rxv stat解析

```
ShowRxPhyRate()  [L260]
  ├─ MtCmdPhyShowInfo(CMD_PHY_STATE_RX_PHYRATE)  [L302]  ← 同上Andes/MCU
  └─ 本地解析: pAd->phy_stat_elem.rx_raw → rx_mode switch (CCK/OFDM/HT/VHT/HE)
```

### 路径 F：`Show_Phy_State_Dbg_Info()` → 12分支分发器

```
Show_Phy_State_Dbg_Info()  [L886]  PhyStateCat switch
  ├─ case 0 → MtCmdPhyShowInfo(CMD_PHY_STATE_TX_PHYRATE)
  ├─ case 1 → MtCmdPhyShowInfo(CMD_PHY_STATE_RX_PHYRATE)
  ├─ case 2 → MtCmdGetRssi()   [→ Andes/MCU]
  ├─ case 3 → MtCmdPhyGetRxRate()  [→ Andes/MCU]
  ├─ case 4 → MtCmdGetCnInfo()  [→ Andes/MCU]
  ├─ case 5 → MtCmdSetTxTdCck()  [#ifdef SPECIAL_11B_OBW_FEATURE]
  ├─ case 6 → MtCmdGetPER()  [→ Andes/MCU]
  ├─ case 7 → UniCmdPerStaGetSNR()  [仅WIFI_UNIFIED_COMMAND，否则unsupported]
  ├─ case 8 → MtCmdMultiRssi()  [→ Andes/MCU]
  ├─ case 9 → MtCmdGetTxStatistic()  [外部函数]
  ├─ case 10 → MtCmdGetMutiTxStatistic()  [外部函数]
  ├─ case 11 → mt_cmd_get_sta_tx_statistic()  [外部函数]
  └─ case 12 → MtCmdGetAllStaStats()  [→ Andes/MCU]
```

### 路径 G：固件事件上行（FW → Host）

```
固件MCU
  │
  │  [D2H event]
  ▼
EventPhyStatHandler()  [L553]
  ├─ EVENT_PHY_STATE_TX_PHYRATE(0) → EventPhyStatTxRate()
  ├─ EVENT_PHY_STATE_RX_PHYRATE(1) → EventPhyStatRxRate()
  └─ EVENT_PHY_STATE_PER(5) → EventPhyStatPER()
       * 事件结构在 phystate.h 定义为 EXT_EVENT_PHY_STATE_TX_RATE
         等，由FW填充后驱动解析打印
```

### 路径 H：条件编译 `TXRX_STAT_SUPPORT` 分支

```
MtCmdGetAllRateInfo() / MtCmdGetStbcInfo() / MtCmdGetGiInfo()
  └─ UniCmdStateAllRateCntGet() / UniCmdStateStbcCntGet() / UniCmdStateGiCntGet()
       └─ ☯ 仅支持 WIFI_UNIFIED_COMMAND 路径，无 Andes fallback
```

---

## 4. 有源码层级总表

| 层级 | 文件 | 关键函数 | 源码状态 |
|------|------|---------|---------|
| **L0 — 应用层** | `phystate.c` | `PhyStatGetRssi`, `PhyStatGetCnInfo`, `Show_*` | **开源** |
| **L1 — 命令构造层** | `phystate.c` | `MtCmd*` 系列 (10个函数) | **开源** |
| **L2 — 消息封装层** | `andes_core.c` | `AndesAllocCmdMsg`, `AndesInitCmdMsg`, `AndesAppendCmdMsg`, `MtCmdSendMsg` | **开源** |
| **L3 — 调度层** | `hdev_ctrl.c` | `AndesSendCmdMsg` → `ctrl->hdev_ops->mcu_tx()` | **开源** |
| **L4 — 桥接层** | `hwifi_main.c` | `hwifi_mcu_tx()` 构造 `mtk_mac_mcu_msg` | **开源** |
| **L5 — 硬件接口** | `mac_dev->ops->mcu_tx()` | `struct mtk_mac_dev_ops.mcu_tx` | **☯ 有源码** |
| **L6 — 芯片操作** | `cmm_chip.c` + `mt7992.c` | `chip_get_rssi`→`ops->rssi_get`→`mt7992_rssi_get` | **开源（包装层）** |
| **L6' — UniCmd路径** | `cmm_fw_uni_cmd.c`/`.h` | `UniCmdPerStaGetRssi` 等 | **☯ 有源码** |

**关键发现**：

1. **所有 `MtCmd*` 函数都有两条路径**：`WIFI_UNIFIED_COMMAND` → 闭源 UniCmd 函数；否则 → Andes 经典消息通道
2. **Andes 经典路径可完全追溯**到 `mac_dev->ops->mcu_tx()`，这是驱动 `mt_wifi.ko` 内部函数指针，属于已编译闭源的 MTK WiFi 内核模块
3. **`chip_get_rssi()` / `chip_get_cninfo()`** 经过 `cmm_chip.c` 通用层 → `mt7992.c` 芯片包装层 → 但最终又绕回 `MtCmdGetRssi()`/`MtCmdGetCnInfo()` 进 Andes 通道
4. **`TXRX_STAT_SUPPORT` 分支**（L856-884）**仅支持** `WIFI_UNIFIED_COMMAND`，无 Andes 回退（可能是新功能）
5. **`SPECIAL_11B_OBW_FEATURE` 分支**（L815-854）完整支持双路径

---

## 5. 数据结构/头文件依赖

| 头文件 | 路径 | 提供内容 |
|--------|------|---------|
| `rt_config.h` | (全局) | 驱动基础类型、`RTMP_ADAPTER` 等 |
| `phystate.h` | `include/hw_ctrl/phystate/` | 命令/事件结构体定义、函数原型 |
| `cmm_chip.h` | `include/hw_ctrl/` | `chip_cmd_tx`/`chip_get_rssi`/`chip_get_cninfo` 原型、`_RTMP_CHIP_OP` 结构 |
| `andes_core.h` | `include/mcu/` | `AndesAllocCmdMsg` 等、`cmd_msg`/`_CMD_ATTRIBUTE` 结构 |
| `cmm_fw_uni_cmd.h` | `include/hw_ctrl/` | `UniCmd*` 系列函数原型（有源码接口） |
| `hdev_ctrl.h` | `include/hw_ctrl/` | `hdev_ops` → `mcu_tx` 函数指针 |

---

## 6. 汇总统计

| 指标 | 数值 |
|------|------|
| 总函数数 | 20（含 static 内联） |
| 公开API回调 | 9（`ShowTxPhyRate`, `ShowRxPhyRate`, `EventPhyStatHandler` 等） |
| MtCmd* 系列 | 10 |
| UniCmd* 有源码调用点 | 12 |
| `chip_cmd_tx()` 调用点（有源码） | 8 |
| `WIFI_UNIFIED_COMMAND` 出现次数 | 24 |
| 条件编译宏种类 | 5（`CONFIG_WLAN_SERVICE`, `AP_SUPPORT`, `STA_SUPPORT`, `WIFI_UNIFIED_COMMAND`, `CFG_BIG_ENDIAN`, `SPECIAL_11B_OBW_FEATURE`, `TXRX_STAT_SUPPORT`） |
| 硬件事件处理函数 | 3（TX/RX Rate, PER） |

---

## 7. 关键结论

1. **phystate.c 完全处于开源层**，所有有源码位于 `mt7992.c` 中某些包装函数（如 `mt7992_rssi_get`）和 `mac_dev->ops->mcu_tx()` 函数指针
2. **驱动存在两套命令通道**：旧的 Andes 经典通道（`AndesAllocCmdMsg` + `chip_cmd_tx`）和新的 `WIFI_UNIFIED_COMMAND` 统一命令通道（`UniCmd*`）。两者最终都到达同一硬件接口 `mcu_tx`
3. **固件事件处理**（`EventPhyStatHandler`）只做打印解析，不修改驱动状态，是纯被动接收
4. **`chip_get_rssi` → `mt7992_rssi_get` → `MtCmdGetRssi`** 构成一个"曲线救国"的迂回路线：上层调用 `chip_get_rssi`，芯片层包装后重新调用回 `MtCmdGetRssi` 进入 Andes 通道发往 FW
