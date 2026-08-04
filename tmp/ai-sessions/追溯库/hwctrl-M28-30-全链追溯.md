# hw_ctrl 全链追溯报告

**日期**: 2026-07-11  
**路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/`  
**文件数**: 17 | **总行数**: 5,556  
**分析目标**: 从入口到MCU 命令边界（有源码，走 AndesSendCmdMsg）的全调用链追溯，含所有条件编译分支

---

## 目录

1. [总览: 四层调用栈](#1)
2. [文件清单与行数](#2)
3. [逐文件调用链](#3)
4. [条件编译分支矩阵](#4)
5. [有源码点汇总](#5)
6. [汇总表](#6)

---

<a name="1"></a>
## 1. 总览：四层调用栈

hw_ctrl 源码整体分为 **4 个子系统层级**，从 OpenWrt 驱动入口向下逐层逼近有源码固件：

```
┌─────────────────────────────────────────────────┐
│ L1: HW Device (hdev) 管理层                      │
│   hdev_basic.c  radio_ctrl.c  wmm_ctrl.c  coex.c │
│   初始化射频/WMM/共存，硬件资源顶层管理           │
├─────────────────────────────────────────────────┤
│ L2: HW Control Ops (hw_ctrl_ops) 流程编排层      │
│   hw_ctrl_ops_v1.c   hw_ctrl_ops_v2.c           │
│   条件编译 V1/V2，注册 open/close/link_up/down    │
│   等 7 个操作函数，封装 Asic* + wifi_sys* 调用    │
├─────────────────────────────────────────────────┤
│ L3: HW Init & PP & Phy 初始化/功能模块           │
│   hw_init.c  pp_cmd.c  mt_phy.c  phy.c           │
│   MAC/BBP 初始化、Preamble Puncture (PP) 控制   │
├─────────────────────────────────────────────────┤
│ L4: TxPwr & Rate Adapt (靠近有源码)                │
│   txpwr.c  single_sku.c  dat2h.c  data2h.c       │
│   ra_ctrl_mt_drv.c                               │
│   功率表装载/费率适配，通过 AndesCmdMsg → MCU(N9) │
└─────────────────────────────────────────────────┘
```

---

<a name="2"></a>
## 2. 文件清单与行数

| # | 实际路径 | 行数 | 角色 |
|---|---------|------|------|
| 1 | `hdev/hdev_basic.c` | 115 | HDEV 资源初始化/退出 |
| 2 | `hdev/radio_ctrl.c` | 182 | 射频控制器(Radio Control) |
| 3 | `hdev/wmm_ctrl.c` | 121 | WMM 队列控制 |
| 4 | `coex.c` | 25 | 共存框架（空壳） |
| 5 | `hw_ctrl_ops_v1.c` | 282 | V1 版 ops 注册 |
| 6 | `hw_ctrl_ops_v2.c` | 369 | V2 版 ops 注册 |
| 7 | `hw_init.c` | 179 | MAC/PHY/EEPROM 初始化 |
| 8 | `pp_cmd.c` | 705 | Preamble Puncture 控制 |
| 9 | `phy/mt_phy.c` | 69 | MTK PHY probe |
| 10 | `phy/phy.c` | 209 | 通用 PHY 操作封装 |
| 11 | `phy/txpwr/dat2h.c` | 236 | SKU 表 .dat→.h 转换工具 |
| 12 | `phy/txpwr/data2h.c` | 336 | 功率表 .dat→.h 转换工具 |
| 13 | `phy/txpwr/single_sku.c` | 973 | Single SKU 功率限制核心 |
| 14 | `phy/txpwr/txpwr.c` | 231 | 功率表更新命令 |
| 15 | `phy/rate_ctrl/ra_ctrl_mt_drv.c` | 691 | 速率自适应(RA)驱动 |
| 16 | `physical_device_thread.c` | 489 | 物理设备线程框架 |
| 17 | `physical_device_workq.c` | 344 | 物理设备工作队列框架 |
| | **合计** | **5,556** | |

---

<a name="3"></a>
## 3. 逐文件调用链（追溯至有源码）

### 3.1 hdev/hdev_basic.c（115行）

**入口函数**: `HdevHwResourceInit()` / `HdevHwResourceExit()` → 从上层 OS 调用

```
HdevHwResourceInit(ctrl)
  ├── os_zero_mem()                    // 内核内存操作 [边界外]
  ├── rc_init(ctrl)                    → radio_ctrl.c
  └── wmm_ctrl_init(ctrl, ...)         → wmm_ctrl.c

HdevHwResourceShow() → RcRadioShow()  → radio_ctrl.c

HdevInit(ctrl, pRadioCtrl)
  └── os_zero_mem()                    // 内核内存操作 [边界外]

hdev_obj_state_ready(obj) → return (obj && obj->mac_phy)
```

**有源码**: 无直接有源码调用，所有 `os_*` 系函数封装内核 API。

---

### 3.2 hdev/radio_ctrl.c（182行）

```
rc_init(ctrl)            → 零初始化 RTMP_PHY_CTRL，返回 NULL
rc_radio_init(ctrl, rfic, dbdc_mode)
  ├── hc_get_hw_band_idx(pAd)         → 外部 hc_* 函数族
  ├── rcGetBandSupport()              → 读 EEPROM 标志位
  │     ├── BOARD_IS_5G_ONLY(pAd)     → 宏/外部
  │     ├── BOARD_IS_2G_ONLY(pAd)
  │     └── RFIC_IS_5G_BAND(pAd)
  ├── rc_set_radio_default()          → rcGetDefaultPhyMode()
  ├── init_default_ppe()              // #ifdef DOT11_HE_AX
  ├── HdevInit(ctrl, radio_ctrl)      → hdev_basic.c
  └── // 无直接闭源
rc_radio_exit()
  └── os_free_mem(pe_info.pe_thld)    // #ifdef DOT11_HE_AX
```

**条件编译**: `DOT11_HE_AX` → PPE (Packet Process Engine) 初始化  
**有源码**: EEPROM 宏 (`BOARD_IS_*`) 在 `rt_config.h` 链中; `init_default_ppe` 在外部 .c

---

### 3.3 hdev/wmm_ctrl.c（121行）

```
wmm_ctrl_init(ctrl, wctrl)
  ├── wmm_ctrl_get_num(ctrl)
  │     ├── hc_get_hdev_privdata()     → 外部
  │     └── ph_dev->chip_cap.qos.WmmHwNum
  ├── os_alloc_mem() / os_zero_mem()
  └── // 纯内存操作，无有源码调用

wmm_ctrl_exit(ctrl) → os_free_mem()
wmm_ctrl_show_entry() → MTWF_PRINT()  // debug only
```

**有源码**: `WmmHwNum` 来自 `chip_cap` — 在芯片能力结构体中填充，源头在闭源 blob 或 DTS。

---

### 3.4 coex.c（25行）

**空壳文件** — 仅 License header，无任何函数。共存框架未在此版本实现。

---

### 3.5 hw_ctrl_ops_v1.c（282行）

**条件编译**: `#ifdef WIFI_SYS_FW_V1` / `#endif`

注册点: `hw_ctrl_ops_v1_register(hwctrl_ops)` 挂接 7 个回调。

```
hw_ctrl_flow_v1_open(wsys)
  ├── AsicDevInfoUpdate()             → 闭源（Asic* 前缀，芯片级操作）
  └── wifi_sys_update_devinfo()       → 闭源（wifi_sys* 前缀）

hw_ctrl_flow_v1_close(wsys)        → 同上

hw_ctrl_flow_v1_link_up(wsys)
  ├── AsicBssInfoUpdate()             → 闭源
  ├── hwifi_set_edca(wdev)            → 外部 hwifi_* 函数
  ├── wifi_sys_update_bssinfo()       → 闭源
  ├── AsicStaRecUpdate()              → 闭源
  ├── AsicAddRemoveKeyTab()           → 闭源
  ├── wifi_sys_update_starec()        → 闭源
  ├── hw_set_tx_burst()               → 外部
  └── UpdateBeaconHandler()           // #ifdef CONFIG_AP_SUPPORT → 外部

hw_ctrl_flow_v1_link_down(wsys)    → 类似
hw_ctrl_flow_v1_connt_act(wsys)    → 相似模式
hw_ctrl_flow_v1_disconnt_act(wsys) → 相似模式

hw_ctrl_flow_v1_peer_update(wsys)
  ├── AsicRaParamStaRecUpdate()       → 闭源  // #ifdef RACTRL_FW_OFFLOAD_SUPPORT
  └── AsicStaRecUpdate()              → 闭源
```

**条件编译分支**:
| 宏 | 影响 | 边界 |
|---|---|---|
| `WIFI_SYS_FW_V1` | 整个文件 | 编译开关 |
| `CONFIG_AP_SUPPORT` | Beacon处理 | compile-time |
| `RACTRL_FW_OFFLOAD_SUPPORT` | RA FW卸载路径 | compile-time |

---

### 3.6 hw_ctrl_ops_v2.c（369行）

**条件编译**: `#ifdef WIFI_SYS_FW_V2` / `#endif`

与 V1 结构相同，新增特性:
- 每条 flow 末尾加 `wifi_sys_op_unlock(wdev)` → 闭源
- V2 link_up 多了 BMC STA Record 拆分逻辑 (STA_REC_BASIC_STA_RECORD_BMC_FEATURE)
- V2 link_down 含 ActBssidNum 计数（多 BSS 场景 TXOP 控制）
- V2 connt_act 含 `AsicSetWcidPsm()` 有源码调用
- V2 peer_update 含 6G 模式判断 (`CONFIG_6G_SUPPORT`)

```
hw_ctrl_flow_v2_open(wsys)
  ├── AsicDevInfoUpdate()             → 闭源
  ├── wifi_sys_update_devinfo()       → 闭源
  └── wifi_sys_op_unlock(wdev)        → 闭源  [V2 新增]
```

**有源码**: 所有 `Asic*`、`wifi_sys_*` 函数均为闭源，构成主要边界墙。

---

### 3.7 hw_init.c（179行）

```
WfSysPreInit(pAd)
  ├── mt7990_init(pAd)     // #ifdef MT7990
  ├── mt7992_init(pAd)     // #ifdef MT7992
  ├── mt7993_init(pAd)     // #ifdef MT7993
  └── wifi_sup_list_register()  ×3   → 外部

WfMacInit(pAd)
  ├── AsicDMASchedulerInit()          → 闭源  // #ifdef DMA_SCH_SUPPORT
  ├── mac_init(pAd)
  │     ├── ops->AsicMacInit()        → 闭源 (通过 chip_ops 函数指针)
  │     ├── AsicAutoFallbackInit()    → 闭源
  │     └── AsicSetMacMaxLen()        → 闭源
  ├── asic_init_wtbl()                → 闭源
  ├── AsicRxHeaderTransCtl()          → 闭源  // #ifdef HDR_TRANS_RX_SUPPORT
  ├── AsicAutoBATrigger()             → 闭源
  ├── chip_do_extra_action()          → 外部
  ├── chip_set_rro_timeout()          → 外部
  ├── uni_cmd_fr_table_add()          → 外部  // #ifdef WIFI_UNIFIED_COMMAND
  └── chip_init_hw_ring_setting()     → 外部

WfEPROMInit(pAd)
  ├── WfEPROMSysInit()                → 外部
  └── NICInitAsicFromEEPROM()         → 闭源 [通过 phy_op->bbp_init 间接]

WfPhyInit(pAd)
  └── NICInitBBP(pAd)                 → phy.c (再分发到 phy_op)
```

**条件编译分支**:
| 宏 | 影响 |
|---|---|
| `MT7990` / `MT7992` / `MT7993` | 芯片特定的 pre-init |
| `DMA_SCH_SUPPORT` | DMA 调度器初始化 |
| `HDR_TRANS_RX_SUPPORT` | RX 头转换 |
| `WIFI_UNIFIED_COMMAND` | Unified Command 框架 |
| `CONFIG_3_WIRE_SUPPORT` | 3-wire 功能 |

**有源码**: `Asic*` 函数族、`chip_ops->AsicMacInit` 函数指针。

---

### 3.8 pp_cmd.c（705行）

**条件编译**: `#ifdef CFG_SUPPORT_FALCON_PP` / `#endif`

```
pp_mbss_init(pAd, wdev)
  ├── HcGetBandByWdev()               → 外部
  ├── UniCmdPPCapCtrl()               → 外部/闭源  // #ifdef WIFI_UNIFIED_COMMAND
  └── pp_cmd_cap_ctrl()               → 本文件下文

pp_cmd_cap_ctrl(pAd, pp_cmd_cap)     // 非 UNIFIED_COMMAND 时的回退路径
  ├── AndesAllocCmdMsg()              → 闭源 [AndesCmdMsg 接口]
  ├── AndesInitCmdMsg()
  ├── AndesAppendCmdMsg()
  └── AndesSendCmdMsg()               → 直接发往 MCU (N9)
```

**关键边界**: `Andes*CmdMsg` 构成最直接的有源码命令通道（走 AndesSendCmdMsg），命令发送到 N9 MCU。

PP 子命令:
- `PP_CMD_SET_PP_CAP_CTRL` — 设置 PP 能力
- `PP_CMD_SET_PP_MU_CTRL` — 设置 MU 控制（OFDMA/MUMIMO bitmap）
- `PP_CMD_CHANGE_PP_CAP_CTRL` — 动态修改 PP 能力

**条件编译**: `DOT11_EHT_BE` — PP 黑名单 / MU 控制相关函数  
`WIFI_UNIFIED_COMMAND` — 分支选择 UniCmd 或 AndesCmdMsg

---

### 3.9 phy/mt_phy.c（69行）

```
mt_phy_probe(pAd)
  └── mt_phy_ops() → 填充 phy_ops 结构体
        ├── MtPhyOp.bbp_init = MTBbpInit
        │     └── ops->AsicBbpInit()   → 闭源（通过 chip_ops）
        ├── MtPhyOp.AutoCh = MTAPAutoSelectChannel  // #ifdef CONFIG_AP_SUPPORT
        └── MtPhyOp.Smart_Carrier_Sense = MTSmartCarrierSense
              └── SmartCarrierSense_Gen6()  // #ifdef SMART_CARRIER_SENSE_SUPPORT
```

**核心模式**: 函数指针表 `phy_ops` 注册模式。`AsicBbpInit` 是有源码。

---

### 3.10 phy/phy.c（209行）

通用 PHY 操作分发层 — 所有函数都通过 `pAd->phy_op` 函数指针委派：

```
NICInitBBP(pAd)         → pAd->phy_op->bbp_init()
bbp_get_temp()           → phy_op->bbp_get_temp()
bbp_tx_comp_init()       → phy_op->bbp_tx_comp_init()
bbp_set_txdac()          → phy_op->bbp_set_txdac()
bbp_set_rxpath()         → phy_op->bbp_set_rxpath()
bbp_set_ctrlch()         → phy_op->bbp_set_ctrlch()
bbp_set_mmps()           → phy_op->bbp_set_mmps()
bbp_get_agc()            → phy_op->bbp_get_agc()
bbp_set_agc()            → phy_op->bbp_set_agc()
filter_coefficient_ctrl() → phy_op->filter_coefficient_ctrl()
dynamic_vga_enable()     → phy_op->dynamic_vga_enable()  // #ifdef DYNAMIC_VGA_SUPPORT
Smart_Carrier_Sense()    → phy_op->Smart_Carrier_Sense()  // #ifdef SMART_CARRIER_SENSE_SUPPORT
```

**有源码**: 所有 `phy_op->*` 函数指针，实现在 chip-specific 有源码模块中。

---

### 3.11 phy/txpwr/dat2h.c（236行）

**独立命令行工具** — 编译时 SKU 表转换器，无运行时调用链。

```
main() → dat2h() → fopen/fputs/fclose   // 纯 C 标准库操作
```

转换 `7615_SingleSKU_N.dat` → `SKUTable_N.h`  
路径通过环境变量 `TOP_DIR` 传入。完全用户空间、无内核调用。

---

### 3.12 phy/txpwr/data2h.c（336行）

**独立命令行工具** — `DataToHeaderTrans()` 功能类似 dat2h.c，但支持
- SKU 和 Backoff 两种表
- 输出集中到一个 `PowerLimit_sku.h`
- 21 个表索引（dat2h 为 20）

同样无运行时调用链。

---

### 3.13 phy/txpwr/single_sku.c（973行）

最大文件，Single SKU 功率限制核心逻辑。

```
RTMPSetSkuParam(pAd) / RTMPSetBackOffParam(pAd)  // #ifdef SINGLE_SKU_V2
  └── MtPwrLimitLoadParamHandle()
        └── MtShowPwrLimitTable()

MtCmdPwrLimitTblUpdate(pAd, ...) → txpwr.c 间接

MtPwrFillLimitParam(pAd, ...)     // 向 MCU 填充功率限制参数
  ├── chip_get_sku_tbl_idx()       → 外部
  └── memmove() → pwrLimit[]       // 从预编译表到命令结构体

SKUTxPwrOffsetGet()                // 计算每 MCS/NSS 的功率补偿
  └── pAd->CommonCfg.cTxPowerCompBackup[][]  // EEPROM 数据

InitSkuRateDiffTable()             // #ifdef SINGLE_SKU_V2
  └── RT28xx_EEPROM_READ16()       → 闭源（EEPROM 读取宏）
```

**数据类型**: `struct pwr_table_list {UINT8 chBand; UINT8 channel; INT8 pwrLimit[494];}`  
**表结构**: 预编译表 `pcptrSkuTbl[]` / `pcptrBackoffTbl[]` 从 `PowerLimit_sku.h` 导入。

**有源码**:
- `chip_get_sku_tbl_idx()` — 外部芯片函数
- `RT28xx_EEPROM_READ16()` — 闭源 EEPROM 访问宏
- `MtPowerLimitFormatTrans()` — 纯文本解析，在源码内
- 功率值最终通过 `MtCmdPwrLimitTblUpdate()` → `txpwr.c` → `UniCmdPwrLimitTblUpdate` 或 `AndesCmdMsg` → **MCU 有源码**

---

### 3.14 phy/txpwr/txpwr.c（231行）

```
MtCmdPwrLimitTblUpdate(pAd, band, type, ch_band, ctrl_ch, cent_ch)
  ├── hc_get_chip_cap()              → 外部
  ├── MtPwrFillLimitParam()          → single_sku.c  [#ifdef SINGLE_SKU_V2]
  ├── UniCmdPwrLimitTblUpdate()       → 外部/闭源  [#ifdef WIFI_UNIFIED_COMMAND]
  └── [else] AndesCmdMsg 路径:
        ├── AndesAllocCmdMsg()
        ├── AndesInitCmdMsg()
        ├── AndesAppendCmdMsg()
        └── chip_cmd_tx()             → 闭源 [芯片命令发送]

MtCmdTxPwrUpCtrl(pAd, ...)           // #if defined(TX_POWER_CONTROL_SUPPORT) || V2
  ├── UniCmdTxPwrUpCtrl()            → 外部/闭源
  └── [else] AndesCmdMsg 路径: 同上
```

**条件编译**:
| 宏 | 分支 |
|---|---|
| `WIFI_UNIFIED_COMMAND` | UniCmd 路径 |
| `SINGLE_SKU_V2` | 填充功率参数 |
| `TX_POWER_CONTROL_SUPPORT` / `V2` | Tx Power Up 控制 |

---

### 3.15 phy/rate_ctrl/ra_ctrl_mt_drv.c（691行）

**条件编译**: `#ifdef MT_MAC` / `#endif` — 整个文件

```
RAInit(pAd, pEntry)
  ├── hc_get_chip_cap()
  ├── raWrapperEntrySet()             → 外部 wrapper
  ├── raWrapperConfigSet()            → 外部 wrapper
  ├── WifiSysRaInit()                 → 闭源  [#ifdef RACTRL_FW_OFFLOAD_SUPPORT]
  └── [else] RA 软件路径:
        ├── raSetMcsGroupAGBS()       → 外部
        ├── SetTxRateMtCoreAGBS()     → 外部
        └── MtAsicMcsLutUpdateCoreAGBS() → 外部

RAParamUpdate(pAd, pEntry, prParam)
  ├── WifiSysUpdateRa()               → 闭源  [#ifdef RACTRL_FW_OFFLOAD_SUPPORT]
  └── [else] AGBS 更新路径

BssInfoRACommCfgSet(pRaCfg, pCmd)     // 填充 TLV 到命令结构体
StaRecAutoRateParamSet(pRaEntry, pCmd) // 填充 STA 速率参数 TLV
StaRecAutoRateUpdate(...)              // RA 参数部分更新（含 27 种字段类型）
CmdRaFixRateUpdateWoSta(pAd, ...)
  ├── UniCmdRAFixRateUpdateWoSta()    → 闭源
  └── [else] AndesCmdMsg 路径:
        ├── AndesAllocCmdMsg()
        ├── AndesInitCmdMsg()
        ├── AndesAppendCmdMsg()
        └── chip_cmd_tx()             → 闭源
```

**条件编译分支**（嵌套复杂）:
| 宏层级 | 影响函数 | 说明 |
|---|---|---|
| `MT_MAC` | 整个文件 | 条件编译 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | RAInit, RAParamUpdate | 选择 FW offload 或本地 AGBS |
| `RATE_ADAPT_AGBS_SUPPORT` | RA 算法选 AGBS | 子分支 |
| `MCS_LUT_SUPPORT` | LUT 表更新 | 子分支 |
| `CONFIG_RA_PHY_RATE_SUPPORT` | EAP-RA 封装 | 子分支 |
| `DOT11_N_SUPPORT` / `DOT11_VHT_AC` | TLV 字段 | compile-time |
| `WIFI_UNIFIED_COMMAND` | 命令路径 | 全局 |

**有源码**: `WifiSysRaInit`, `WifiSysUpdateRa`, `UniCmdRAFixRateUpdateWoSta`, `chip_cmd_tx`, `AsicRaParamStaRecUpdate`。

---

### 3.16 physical_device_thread.c（489行）

物理设备线程框架 — 通用任务处理。

```
physical_device_thread_init(ph_dev)
  ├── physical_device_thread_queue_init()
  │     ├── NdisAllocateSpinLock()     → 外部
  │     └── initList()                 → 内核链表
  ├── RtmpOSTaskInit()                 → 外部
  └── RtmpOSTaskAttach(main_thread)   → 外部

physical_device_main_thread(Context)
  └── loop:
        └── physical_device_thread_data_handle()
              └── handle_table[data->tag].handler()
                    ├── 目前仅: physical_device_thread_show_bcn_info_hdlr
                    │     └── chip_dbg->show_bcn_info()  → 闭源 (通过函数指针)
                    └── 周期性任务每10秒:
                          └── physical_device_trigger_fw_time_sync()
                                └── MtUniCmdFwTimeSync()  → 闭源

physical_device_thread_add_data()     // 向线程队列添加数据
  └── insertTailList() + OS_SEM_LOCK
```

**有源码**: `chip_dbg->show_bcn_info`, `MtUniCmdFwTimeSync`, `RtmpOSTask*` 系列。

---

### 3.17 physical_device_workq.c（344行）

工作队列框架 — 延迟执行模型。

```
physical_device_workq_init(ph_dev)
  ├── mt_create_workqueue()            → 外部 (内核 workqueue)
  ├── NdisAllocateSpinLock()
  ├── initList()
  └── mt_init_delayed_work(handler)

physical_device_workq_handle(work)     // 被工作队列调度
  └── physical_device_workq_get_data()
        └── workq_handle_table[tag].handler()
              └── 目前仅: physical_device_workq_delete_entry()
                    └── MacTableDeleteEntry()  → 外部

physical_device_workq_add_job()        // 向队列添加任务
  └── insertTailList() + mt_queue_delayed_work()
```

**有源码**: `MacTableDeleteEntry` 在外部 MAC 表管理模块中。

---

<a name="4"></a>
## 4. 条件编译分支矩阵

| 宏 | 所在文件 | 影响 |
|---|---|---|
| `WIFI_SYS_FW_V1` | ops_v1.c | 启用 V1 操作集 |
| `WIFI_SYS_FW_V2` | ops_v2.c | 启用 V2 操作集（可二者同时） |
| `CFG_SUPPORT_FALCON_PP` | pp_cmd.c | 启用 Preamble Puncture |
| `DOT11_EHT_BE` | pp_cmd.c | EHT BE 相关 PP 功能 |
| `DOT11_HE_AX` | radio_ctrl.c | HE AX PPE 初始化 |
| `GREENAP_SUPPORT` | radio_ctrl.c | Green AP 节能 |
| `DMA_SCH_SUPPORT` | hw_init.c | DMA 调度器 |
| `HDR_TRANS_RX_SUPPORT` | hw_init.c | RX 头转换 |
| `CONFIG_3_WIRE_SUPPORT` | hw_init.c | 3-wire 协议 |
| `WIFI_UNIFIED_COMMAND` | 多个 | Unified Command vs AndesCmdMsg 路径选择 |
| `MT7990/MT7992/MT7993` | hw_init.c | 芯片级 pre-init |
| `CONFIG_AP_SUPPORT` | ops_v1/v2, mt_phy.c | AP 模式 Beacon |
| `CONFIG_6G_SUPPORT` | ops_v2.c, ra_ctrl_mt_drv.c | 6GHz 频段支持 |
| `CONFIG_6G_AFC_SUPPORT` | single_sku.c | AFC 标准功率 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | ra_ctrl_mt_drv.c, ops_v1/v2 | RA FW 卸载 vs 本地 AGBS |
| `RATE_ADAPT_AGBS_SUPPORT` | ra_ctrl_mt_drv.c | AGBS 速率算法 |
| `MCS_LUT_SUPPORT` | ra_ctrl_mt_drv.c | MCS LUT 表更新 |
| `SINGLE_SKU_V2` | single_sku.c, txpwr.c | V2 功率表 |
| `TX_POWER_CONTROL_SUPPORT` / `V2` | txpwr.c | Tx Power Up 控制 |
| `SMART_CARRIER_SENSE_SUPPORT` | mt_phy.c, phy.c | 智能载波侦听 |
| `DYNAMIC_VGA_SUPPORT` | phy.c | 动态 VGA |
| `MT_MAC` | ra_ctrl_mt_drv.c | MTK MAC 层整个文件 |
| `PEAK_ENHANCE` | physical_device_thread.c | 峰值增强 |
| `WHNAT_SUPPORT` | physical_device_thread.c | WH NAT 支持 |
| `WF_RESET_SUPPORT` | physical_device_thread.c | WF 复位检测 |
| `PKT_BUDGET_CTRL_SUPPORT` | physical_device_thread.c | 包预算控制 |
| `RT_CFG80211_SUPPORT` | physical_device_thread.c | cfg80211 路径选择 |
| `CONFIG_ATE` | single_sku.c | ATE 测试模式 |

---

<a name="5"></a>
## 5. 有源码点汇总

所有交叉有源码的函数调用（按子系统分组）：

### 5.1 Asic* 函数族（芯片级硬件操作）

| 函数 | 调用者 | 说明 |
|---|---|---|
| `AsicDevInfoUpdate` | ops_v1.c, ops_v2.c | 设备信息更新到 HW |
| `AsicBssInfoUpdate` | ops_v1.c, ops_v2.c | BSS 信息更新 |
| `AsicStaRecUpdate` | ops_v1.c, ops_v2.c | STA 记录更新 |
| `AsicAddRemoveKeyTab` | ops_v1.c, ops_v2.c | 密钥表操作 |
| `AsicDelWcidTab` | ops_v1.c | WCID 表删除 |
| `AsicRaParamStaRecUpdate` | ops_v1.c, ops_v2.c | RA 参数更新 |
| `AsicMacInit` | hw_init.c (通过 chip_ops) | MAC 初始化 |
| `AsicAutoFallbackInit` | hw_init.c | 自动降级初始化 |
| `AsicSetMacMaxLen` | hw_init.c | MAC 最大长度 |
| `AsicDMASchedulerInit` | hw_init.c | DMA 调度器 |
| `asic_init_wtbl` | hw_init.c | WTBL 初始化 |
| `AsicRxHeaderTransCtl` | hw_init.c | RX 头转换 |
| `AsicAutoBATrigger` | hw_init.c | BA 触发 |
| `AsicBbpInit` | mt_phy.c (通过 chip_ops) | BBP 初始化 |
| `AsicSetWcidPsm` | ops_v2.c | WCID 电源状态 |
| `NICInitAsicFromEEPROM` | hw_init.c | EEPROM→ASIC |

### 5.2 wifi_sys* 函数族（WiFi 系统层）

| 函数 | 调用者 | 说明 |
|---|---|---|
| `wifi_sys_update_devinfo` | ops_v1.c, ops_v2.c | 设备信息同步 |
| `wifi_sys_update_bssinfo` | ops_v1.c, ops_v2.c | BSS 信息同步 |
| `wifi_sys_update_starec` | ops_v1.c, ops_v2.c | STA 记录同步 |
| `wifi_sys_update_starec_info` | ops_v1.c, ops_v2.c | STA 信息同步 |
| `wifi_sys_op_unlock` | ops_v2.c | 操作解锁 |
| `WifiSysRaInit` | ra_ctrl_mt_drv.c | RA FW 初始化 |
| `WifiSysUpdateRa` | ra_ctrl_mt_drv.c | RA 更新 |

### 5.3 AndesCmdMsg 命令通道（→ N9 MCU）

| 函数 | 调用者 | 说明 |
|---|---|---|
| `AndesAllocCmdMsg` | pp_cmd.c, txpwr.c, ra_ctrl_mt_drv.c | 分配命令消息 |
| `AndesInitCmdMsg` | 同上 | 初始化命令属性 |
| `AndesAppendCmdMsg` | 同上 | 追加载荷 |
| `AndesSendCmdMsg` | pp_cmd.c | 发送（无应答等待） |
| `chip_cmd_tx` | txpwr.c, ra_ctrl_mt_drv.c | 芯片命令发送 |

### 5.4 UniCmd* 统一命令接口

| 函数 | 调用者 | 说明 |
|---|---|---|
| `UniCmdPPCapCtrl` | pp_cmd.c | PP 能力控制 |
| `UniCmdPPAlgCtrl` | pp_cmd.c | PP 算法控制 |
| `UniCmdPwrLimitTblUpdate` | txpwr.c | 功率表更新 |
| `UniCmdTxPwrUpCtrl` | txpwr.c | 功率提升控制 |
| `UniCmdRAFixRateUpdateWoSta` | ra_ctrl_mt_drv.c | 固定速率更新 |
| `MtUniCmdFwTimeSync` | physical_device_thread.c | FW 时间同步 |

### 5.5 其他闭源/外部边界

| 函数/符号 | 调用者 | 说明 |
|---|---|---|
| `chip_ops->*` (函数指针表) | 多处 | 芯片特定操作 |
| `phy_op->*` (函数指针表) | phy.c | PHY 操作 |
| `hc_*` 函数族 | 多处 | hdev_ctrl 辅助函数 |
| `chip_dbg->show_bcn_info` | physical_device_thread.c | 调试信息 |
| `MacTableDeleteEntry` | physical_device_workq.c | MAC 表删除 |
| `RT28xx_EEPROM_READ16` | single_sku.c | EEPROM 读取宏 |
| `RtmpOSTask*` | physical_device_thread.c | OS 任务 API |

---

<a name="6"></a>
## 6. 汇总表

### 6.1 代码量汇总

| 层级 | 文件数 | 行数 | 占比 |
|---|---|---|---|
| L1: hdev 管理层 | 4 | 443 | 8.0% |
| L2: Ops 流程层 | 2 | 651 | 11.7% |
| L3: 初始化/功能模块 | 4 | 1,162 | 20.9% |
| L4: TxPwr + RA (靠近有源码) | 6 | 2,698 | 48.6% |
| 工具 (dat2h/data2h) | 2 | 572 | 10.3% |
| **总计** | **17** | **5,556** | **100%** |

### 6.2 有源码密度

| 边界类型 | 边界点计数 |
|---|---|
| Asic* 硬件操作 | 16 |
| wifi_sys* 系统同步 | 7 |
| AndesCmdMsg 命令通道 | 5 |
| UniCmd* 统一命令 | 6 |
| 函数指针表 (`chip_ops` / `phy_op`) | 2 (表) |
| 其他外部函数 | 6+ |
| **合计** | **~42 个有源码点** |

### 6.3 条件编译数

| 类别 | 数量 |
|---|---|
| #ifdef / #if defined | 27+ 宏 |
| 文件级条件编译 | 3 个文件（ops_v1, ops_v2, ra_ctrl_mt_drv） |
| 主路径分支 (UniCmd vs AndesCmdMsg) | 6 处 |

### 6.4 调用链深度

**最深层调用链**: `OpenWrt → hw_init.c → WfMacInit → mac_init → ops->AsicMacInit`  
**最复杂文件**: `ra_ctrl_mt_drv.c` (691行, 含 6+ 条件编译分支嵌套, 双重 RA 路径)  
**最大数据文件**: `single_sku.c` (973行, 功率限制表 + 5级查表逻辑)

---

## 关键发现

1. **架构模式**: hw_ctrl 采用分层函数指针表 + 条件编译的双重插件架构。`chip_ops` 和 `phy_op` 两个虚表分离芯片通用和 PHY 特定操作。

2. **两条命令通道并存**: 
   - 现代路径: `WIFI_UNIFIED_COMMAND` → `UniCmd*` 统一命令接口
   - 遗留路径: `AndesAllocCmdMsg → AndesSendCmdMsg` 直接命令 → N9 MCU
   - 在 `txpwr.c`、`pp_cmd.c`、`ra_ctrl_mt_drv.c` 中二者以 `#ifdef WIFI_UNIFIED_COMMAND` 切换

3. **收敛边界**: 所有有源码调用最终收敛于 4 组 API:
   - `Asic*` — 硬件寄存器操作 (最底层)
   - `wifi_sys*` — 驱动 → FW 状态同步
   - `chip_cmd_tx` / `AndesSendCmdMsg` — MCU 命令发送
   - `*_ops->` 函数指针 — 多态芯片操作

4. **工具文件**: `dat2h.c` 和 `data2h.c` 是编译时工具，生成预编译功率表头文件 `PowerLimit_sku.h`，在运行时无调用链——功率数据由 `single_sku.c` 索引这些预编译表。

5. **共存框架**: `coex.c` 为 25 行空壳，共存功能尚未在此树实现。
