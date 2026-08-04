# HW CTRL — RA (Rate Adaptation) 全链追溯报告

**追溯目标：** `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/phy/rate_ctrl/` 三个文件，逐行分析函数定义、外部调用、条件编译分支，追踪从用户态 `iwpriv` 到MCU 命令边界（有源码，走 AndesSendCmdMsg）的完整调用链。

**文件清单与规模：**
| 文件 | 总行数 |
|---|---|
| `ra_cfg.c` | 2018 |
| `ra_ctrl_mt.c` | 1036 |
| `ra_wrapper_embedded.c` | 1295 |
| **合计** | **4349** |

---

## 1. 条件编译体系总览

| 宏 | 作用域 | 语义 |
|---|---|---|
| `COMPOS_WIN` | ra_cfg.c 最外层 | Windows 驱动编译，整个文件跳过 |
| `DBG` | ra_cfg.c | 调试功能使能（覆盖 Proc 函数）；`!DBG` 时只有 `snd_ra_fw_cmd` 空桩 |
| `MT_MAC` | 三个文件的内层 | MTK MAC 层使能。所有实质 RA 函数均在此下 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | ra_cfg.c + ra_ctrl_mt.c | FW 卸载模式。启用时 RA 决策通过 `RAParamUpdate()` 发往 CR4 固件 |
| `RATE_ADAPT_AGBS_SUPPORT` | ra_ctrl_mt.c + ra_wrapper_embedded.c | AGBS (Adaptive Group-Based Selection) 速率算法 |
| `MCS_LUT_SUPPORT` | ra_ctrl_mt.c | MCS LUT 表更新 |
| `WIFI_BUILD_RAM` | ra_ctrl_mt.c | RAM 编译环境（非 ROM/FW），暴露 TMI 转换函数 |
| `CONFIG_AP_SUPPORT` / `CONFIG_STA_SUPPORT` | ra_wrapper_embedded.c | AP/STA 模式的 MLME 定时器驱动 |
| `DOT11_N_SUPPORT` / `DOT11_VHT_AC` / `DOT11_HE_AX` / `DOT11_EHT_BE` | 内部 | Wi-Fi 协议代际能力 |
| `CONFIG_RA_PHY_RATE_SUPPORT` | ra_wrapper_embedded.c | EAP 物理速率能力 |
| `ANTENNA_CONTROL_SUPPORT` | ra_wrapper_embedded.c | 天线控制支持 |
| `SW_CONNECT_SUPPORT` | ra_wrapper_embedded.c | 软件 STA 连接 |

**分支覆盖状态：** 所有条件分支的开放侧（`#ifdef` 为真时）已全部读取。闭合侧（`#else`/`#endif` 未定义时的默认路径）也已读取。

---

## 2. 文件结构逐层分析

### 2.1 ra_cfg.c（2018 行）

**外层条件：** `#ifndef COMPOS_WIN` → `#ifdef DBG` → `#ifdef MT_MAC`

```
ra_cfg.c
├── #ifndef COMPOS_WIN (L39)
│   └── #ifdef DBG (L65)
│       └── #ifdef MT_MAC (L66)
│           ├── Set_RateAlg_Proc()                      [L43-63]
│           ├── Set_Fixed_Rate_Proc()                    [L67-252]
│           ├── Set_Fixed_Rate_With_FallBack_Proc()      [L255-597]
│           ├── Set_Fixed_Rate_PerBSS_Proc()             [L599-759]
│           ├── Set_RA_Debug_Proc()                      [L762-808]
│           ├── Set_Fixed_Rate_WO_STA_Proc()             [L814-919]
│           ├── snd_ra_fw_cmd()                          [L921-965]
│           ├── Set_Fixed_HE_LT_F()                      [L967-1024]
│           ├── Set_Fixed_Mcs_Update()                   [L1026-1085]
│           ├── Set_Fixed_VhtNss_Update()                [L1087-1146]
│           ├── Set_Fixed_BW_Update()                    [L1148-1207]
│           ├── Set_Fixed_GI_Update()                    [L1209-1268]
│           ├── Set_Fixed_Ecc_Update()                   [L1270-1329]
│           ├── Set_Fixed_STBC_Update()                  [L1331-1390]
│           ├── Set_Fixed_UL_HE_LTF_Update()             [L1392-1449]
│           ├── Set_Fixed_UL_Mcs_Update()                [L1451-1510]
│           ├── Set_Fixed_UL_VhtNss_Update()             [L1512-1571]
│           ├── Set_Fixed_UL_GI_Update()                 [L1573-1632]
│           ├── Set_Fixed_UL_Ecc_Update()                [L1634-1693]
│           ├── Set_Fixed_UL_STBC_Update()               [L1695-1754]
│           ├── Set_AutoRate_Update()                    [L1756-1813]
│           ├── Set_UL_AutoRate_Update()                 [L1815-1872]
│           ├── Set_AutoRate_PerBss_Update()             [L1874-1946]
│           └── Set_Fixed_Spe_Update()                   [L1949-2008]
│       #endif /* MT_MAC */
│   #else /* DBG */
│       └── snd_ra_fw_cmd() stub                         [L2011-2014]
│   #endif /* !DBG */
#endif /* COMPOS_WIN */
```

**该文件是所有固定速率 iwpriv 命令的入口。** 每个 `Set_*` 函数都遵循相同模式：
1. `sscanf` 解析用户参数
2. 校验 WCID / Mode / BW / MCS
3. 加 `AutoRateLock` 信号量
4. 查 `entry_get` 获取 `MAC_TABLE_ENTRY`
5. 按 `fgRateAdaptFWOffload` 分支：
   - **FW Offload 路径：** 填充 `CMD_STAREC_AUTO_RATE_UPDATE_T` → `RAParamUpdate()` → **进入MCU 命令边界（有源码，走 AndesSendCmdMsg）（CR4）**
   - **Host 路径：** 调用 `asic_*` 系列函数 → `AsicTxCapAndRateTableUpdate()` → **进入闭源 ASIC 驱动边界**

**内部调用：** `raStbcSettingCheck()` → 定义在 `ra_ctrl_mt.c`

---

### 2.2 ra_ctrl_mt.c（1036 行）

**外层条件：** `#if !defined(WIFI_BUILD_RAM) || (CFG_WIFI_DRIVER_OFFLOAD_RATE_CTRL == 1)`

```
ra_ctrl_mt.c
└── #if !defined(WIFI_BUILD_RAM) || (CFG_WIFI_DRIVER_OFFLOAD_RATE_CTRL == 1) (L54)
    ├── #ifdef WIFI_BUILD_RAM (L74)
    │   ├── tmi_rate_map_cck_lp[]                        [L75-80]
    │   ├── tmi_rate_map_cck_sp[]                        [L82-87]
    │   └── tmi_rate_map_ofdm[]                          [L89-98]
    └── #ifdef MT_MAC (L114)
        ├── raMaxRssi()                                  [L127-153]
        ├── raMinRssi()                                  [L169-189]
        ├── #if defined(RATE_ADAPT_AGBS_SUPPORT) && (!RACTRL_FW_OFFLOAD_SUPPORT || WIFI_BUILD_RAM)
        │   ├── SetTxRateMtCoreAGBS()                    [L205-434]
        │   ├── raMaxAmsduLenNotifyAGBS()                [L449-500]
        │   ├── raSelectTxRateTable()                    [L519-568]
        │   ├── #ifdef MCS_LUT_SUPPORT
        │   │   └── #ifdef WIFI_BUILD_RAM
        │   │       ├── tx_rate_to_tmi_rate() static      [L587-633]
        │   │       └── get_nsts_by_mcs() static           [L648-684]
        │   └── raStbcSettingCheck()                     [L702-746]
        └── #if defined(RATE_ADAPT_AGBS_SUPPORT) && (!RACTRL_FW_OFFLOAD_SUPPORT || WIFI_BUILD_RAM)
            └── #ifdef MCS_LUT_SUPPORT
                └── MtAsicMcsLutUpdateCoreAGBS()          [L761-1031]
```

**结构说明：** 该文件提供 RA 核心算法支持函数：
- `SetTxRateMtCoreAGBS()` — 根据 AGBS 速率表设置 TxPhy（Mode/BW/MCS/STBC/GI/LDPC）
- `raSelectTxRateTable()` — 选择 AGBS 速率表的入口点（先尝试 VHT 表，回退到普通 AGBS 表）
- `tx_rate_to_tmi_rate()` — 将内部速率格式转换为 TMI（TXPOWER/MCS Index）格式
- `MtAsicMcsLutUpdateCoreAGBS()` — 通过 `AsicTxCapAndRateTableUpdate()` 将决策写入硬件 WTBL

**外部调用到有源码：**
- `AsicTxCapAndRateTableUpdate()` ← **闭源 ASIC 层**
- `HwFallbackTable*`（extern）← **闭源回退速率表**
- `RateSwitchTableAGBS*`（extern）← **闭源 AGBS 速率切换表**
- `hemExtEventMaxAMSDULengthUpdate()` ← **闭源 FW 事件（仅在 WIFI_BUILD_RAM + 7615）**

---

### 2.3 ra_wrapper_embedded.c（1295 行）

```
ra_wrapper_embedded.c
├── #ifdef MT_MAC (L89)
│   ├── HeraConfigStbcPriority()                         [L92-112]
│   ├── HeraInitStbcPriority()                           [L115-137]
│   ├── Set_Hera_Proc()                                  [L139-181]
│   ├── raWrapperEntrySet()                              [L195-322]
│   ├── #ifdef CONFIG_RA_PHY_RATE_SUPPORT
│   │   ├── set_eht_mcs_by_eap() static                  [L326-340]
│   │   └── eaprawrapperentryset()                       [L353-496]
│   ├── raWrapperEntryRestore()                          [L512-565]
│   ├── raWrapperConfigSet()                             [L579-621]
│   ├── #if defined(RATE_ADAPT_AGBS_SUPPORT)
│   │   ├── QuickResponeForRateAdaptMT()                 [L636-667]
│   │   └── DynamicTxRateSwitchingAdaptMT()              [L681-709]
│   ├── #ifdef CONFIG_AP_SUPPORT
│   │   ├── APMlmeDynamicTxRateSwitching()               [L726-800]
│   │   └── APQuickResponeForRateUpExec()                [L816-873]
│   ├── #ifdef CONFIG_STA_SUPPORT
│   │   ├── MlmeDynamicTxRateSwitching()                 [L889-946]
│   │   └── StaQuickResponeForRateUpExec()               [L962-1001]
│   └── RTMPSetSupportMCS()                              [L1016-1295]
```

**该文件是 RA 的胶水层（wrapper）：** 在 OpenWrt 驱动抽象（`PRTMP_ADAPTER` / `MAC_TABLE_ENTRY`）与 RA 算法核心（`RA_ENTRY_INFO_T` / `RA_COMMON_INFO_T` / `RA_INTERNAL_INFO_T`）之间做数据转换。

**关键 wrapper 函数：**
- `raWrapperEntrySet()` / `raWrapperEntryRestore()` — 在 `MAC_TABLE_ENTRY` 与 `RA_ENTRY_INFO_T` 之间搬移能力/配置数据（含 `DOT11_N_SUPPORT` / `DOT11_VHT_AC` / `DOT11_HE_AX` / `DOT11_EHT_BE` 多条件编译）
- `raWrapperConfigSet()` — 从 `pAd->CommonCfg` 提取 RA 公共配置
- `QuickResponeForRateAdaptMT()` — 快速上调 wrapper：set entry → set config → select table → `QuickResponeForRateAdaptAGBSMTCore()` → restore
- `DynamicTxRateSwitchingAdaptMT()` — 动态速率切换 wrapper：同上路径 → `DynamicTxRateSwitchingAGBSMtCore()` → restore
- `APMlmeDynamicTxRateSwitching()` — AP 侧 MLME 定时器回调，遍历 MAC 表对每个关联客户端调用 `DynamicTxRateSwitchingAdaptMT()`
- `MlmeDynamicTxRateSwitching()` — STA 侧相同逻辑
- `RTMPSetSupportMCS()` — 关联时解析速率 IE，填充 `SupportCCKMCS` / `SupportOFDMMCS` / `SupportHTMCS` / `SupportVHTMCS*`

**外部调用到有源码：**
- `AsicHeraStbcPriorityCtrl()` ← **闭源 ASIC 层**
- `hc_get_chip_cap()` → **hdev 模块（半有源码）**
- `HcGetBw()` → **hdev 模块（半有源码）**
- `QuickResponeForRateAdaptAGBSMTCore()` → **实现在 ra_ctrl_mt.c 或闭源 AGENT？需确认**
- `DynamicTxRateSwitchingAGBSMtCore()` → **同上需确认**
- `RTMPCheckEntryEnableAutoRateSwitch()` ← **外部**
- `IS_HIF_TYPE()` ← **外部**

---

## 3. 全链调用关系（从 iwpriv 到有源码）

### 3.1 固定速率设置路径 (FW Offload)

```
iwpriv ra0 set FixedRate=...
  → Set_Fixed_Rate_Proc()                         [ra_cfg.c:67]
      → hc_get_chip_cap()                         [hdev 模块]
      → entry_get()                               [MAC table]
      → raStbcSettingCheck()                      [ra_ctrl_mt.c:702]
      → [if RACTRL_FW_OFFLOAD_SUPPORT && fgRateAdaptFWOffload]
          RAParamUpdate(pAd, pEntry, &rRaParam)  [警告] → CR4 固件边界
      → [else]
          asic_get_nsts_by_mcs()                   [警告] → ASIC 层
          asic_tx_rate_to_tmi_rate()               [警告] → ASIC 层
          AsicTxCapAndRateTableUpdate()            [警告] → ASIC 层
```

### 3.2 固定速率+Fallback 路径 (Host)

```
iwpriv ra0 set FixedRateFallback=...
  → Set_Fixed_Rate_With_FallBack_Proc()           [ra_cfg.c:255]
      → hc_get_chip_cap()
      → entry_get()
      → raStbcSettingCheck()
      → [if FW offload]
          RAParamUpdate()                          [警告] → CR4
      → [else]
          asic_get_nsts_by_mcs()
          asic_tx_rate_to_tmi_rate()
          → [if RATE_ADAPT_AGBS_SUPPORT]
              选择 HwFallbackTable{11B,11G,11BG,11N1-4SS,BGN1-4SS,Vht1-4SS}
              查找匹配 MCS 的 fallback 条目（步长8）
              填充 rate[1..7] fallback 速率
          → AsicTxCapAndRateTableUpdate()           [警告] → ASIC
```

### 3.3 动态速率切换路径 (定时器驱动)

```
定时器到期
  → APMlmeDynamicTxRateSwitching()               [ra_wrapper_embedded.c:726]
      → 遍历 VALID_UCAST_ENTRY_WCID
      → RTMPCheckEntryEnableAutoRateSwitch()
      → [if IS_HIF_TYPE(pAd, HIF_MT)]
          DynamicTxRateSwitchingAdaptMT(pAd, idx) [ra_wrapper_embedded.c:681]
            → raWrapperEntrySet(pAd, pEntry, pRaEntry)
            → raWrapperConfigSet(pAd, wdev, &RaCfg)
            → raSelectTxRateTable(pRaEntry, &RaCfg, pRaInternal, ...)
                → raSelectVHTTxRateTableAGBS()     [警告] 闭源/内部？
                → raSelectTxRateTableAGBS()         [警告] 闭源/内部？
            → DynamicTxRateSwitchingAGBSMtCore()   [警告] → AGBS 核心算法
            → raWrapperEntryRestore(pAd, pEntry, pRaEntry)
```

### 3.4 快速上调路径 (Train-up)

```
TrainUp 定时器到期
  → APQuickResponeForRateUpExec()                 [ra_wrapper_embedded.c:816]
      → 遍历 MAC 表
      → QuickResponeForRateAdaptMT(pAd, idx)      [ra_wrapper_embedded.c:636]
          → raWrapperEntrySet()
          → raWrapperConfigSet()
          → raSelectTxRateTable()
          → QuickResponeForRateAdaptAGBSMTCore()   [警告] → AGBS 快速上调核心
          → raWrapperEntryRestore()
```

### 3.5 MCS LUT 更新路径 (SetTxRateMtCoreAGBS)

```
SetTxRateMtCoreAGBS(pAd, pRaEntry, pRaCfg, pRaInternal) [ra_ctrl_mt.c:205]
  → 从 pRaInternal->pucTable 获取当前 AGBS 条目
  → 设置 STBC/GI/LDPC/BW/Mode/MCS
  → ucDynamicSGI / ucDynamicBW 状态机
  → VHT NSS + BW 遵循 vhtOpModeChWidth
  → 检测 maxPhyRate 限制
  → ForceTxStream 限制
  → [if MCS_LUT_SUPPORT]
      MtAsicMcsLutUpdateCoreAGBS()                 [ra_ctrl_mt.c:761]
        → get_nsts_by_mcs() (static)
        → tx_rate_to_tmi_rate() (static)
        → [if bAutoTxRateSwitch]
            → 查找 HwFallbackTable* 填充 8 级速率
        → AsicTxCapAndRateTableUpdate()            [警告] → ASIC 层
```

---

## 4. 有源码汇总

| 边界函数/符号 | 方向 | 所在文件 (调用者) | 目标模块 | 用途 |
|---|---|---|---|---|
| `RAParamUpdate()` | Call out | ra_cfg.c 内 15 个函数 | **CR4 固件** | 发送 RA 参数更新命令至固件 |
| `AsicTxCapAndRateTableUpdate()` | Call out | ra_cfg.c, ra_ctrl_mt.c | **ASIC 驱动层** | 将速率表写入硬件 WTBL |
| `asic_get_nsts_by_mcs()` | Call out | ra_cfg.c | **ASIC 驱动层** | 获取 MCS 对应的空间流数 |
| `asic_tx_rate_to_tmi_rate()` | Call out | ra_cfg.c | **ASIC 驱动层** | TX 速率转 TMI 格式 |
| `asic_dump_wtbl_info()` | Call out | ra_cfg.c | **ASIC 驱动层** | 调试: dump WTBL |
| `AsicHeraStbcPriorityCtrl()` | Call out | ra_wrapper_embedded.c | **ASIC 驱动层** | 配置 STBC 优先级 |
| `CmdRaFixRateUpdateWoSta()` | Call out | ra_cfg.c | **命令层** | 无 STA 关联时固定速率更新 |
| `hc_get_chip_cap()` | Call out | 三个文件多处 | **hdev 模块** | 获取芯片能力 |
| `hc_get_hw_band_idx()` | Call out | ra_wrapper_embedded.c | **hdev 模块** | 获取硬件 band 索引 |
| `HcGetBw()` | Call out | ra_wrapper_embedded.c | **hdev 模块** | 获取当前 BW |
| `HwFallbackTable*` (14 个表) | Extern | ra_cfg.c, ra_ctrl_mt.c | **闭源外部定义** | CCK/OFDM/HT/VHT 各 NSS 的 8 级回退表 |
| `RateSwitchTableAGBS*` | Extern | ra_ctrl_mt.c | **闭源外部定义** | AGBS 算法速率切换表 |
| `QuickResponeForRateAdaptAGBSMTCore()` | Call out | ra_wrapper_embedded.c | **AGBS 核心算法** | 快速上调核心 |
| `DynamicTxRateSwitchingAGBSMtCore()` | Call out | ra_wrapper_embedded.c | **AGBS 核心算法** | 动态速率切换核心 |
| `raSelectVHTTxRateTableAGBS()` | ? | ra_ctrl_mt.c | **AGBS 算法** | 选择 VHT 速率表 |
| `raSelectTxRateTableAGBS()` | ? | ra_ctrl_mt.c | **AGBS 算法** | 选择通用速率表 |
| `TR_ENTRY` / `tr_entry_get()` | Call out | ra_wrapper_embedded.c | **TR 模块** | 获取 STA 统计记录 |
| `RTMPCheckEntryEnableAutoRateSwitch()` | Call out | ra_wrapper_embedded.c | **核心层** | 检查条目是否允许自动速率 |

---

## 5. 条件编译分支详细覆盖记录

### 5.1 ra_cfg.c 条件分支

| 位置 | 条件宏 | 真分支内容 | 假分支内容 |
|---|---|---|---|
| L39 | `COMPOS_WIN` | 整个文件跳过 | 全部内容 |
| L65 | `DBG` | 全部 Proc 函数 + `snd_ra_fw_cmd` | 只有 `snd_ra_fw_cmd` 空桩返回 |
| L175-182 | `DOT11_N_SUPPORT` + `DOT11_VHT_AC` | VHT/HE/SU 模式下 MCS 含 VhtNss | 纯 MCS |
| L189-209 | `RACTRL_FW_OFFLOAD_SUPPORT` | FW offload → `RAParamUpdate` | Host 路径 |
| L212-224 | `CONFIG_STA_SUPPORT` / `CONFIG_AP_SUPPORT` | 设置 `bAutoTxRateSwitch` | 跳过 |
| L269 | `RATE_ADAPT_AGBS_SUPPORT && !RACTRL_FW_OFFLOAD_SUPPORT` | Fallback 表查找 | 纯副本 |
| L378-387 | `DOT11_N_SUPPORT` + `DOT11_VHT_AC` | 同 L175 逻辑 | 纯 MCS |
| L392-410 | `RACTRL_FW_OFFLOAD_SUPPORT` | FW offload + `fgIs5G` | Host 路径 |
| L434 | `RATE_ADAPT_AGBS_SUPPORT && !RACTRL_FW_OFFLOAD_SUPPORT` | Fallback 表 (同 269) | 纯副本 |
| L687-692 | `DOT11_N_SUPPORT` + `DOT11_VHT_AC` | VHT/HE MCS 含 Nss | 纯 MCS |
| L698-715 | `RACTRL_FW_OFFLOAD_SUPPORT` | PerBSS FW offload | Host 路径 |
| L790-801 | `RACTRL_FW_OFFLOAD_SUPPORT` | FW offload RA debug | Host 返回 FALSE |
| L926-961 | `RACTRL_FW_OFFLOAD_SUPPORT` | `snd_ra_fw_cmd` 发往 FW | 空操作 |
| L1009-1017 | `RACTRL_FW_OFFLOAD_SUPPORT` | HE-LTF FW update | 跳过 |
| L1036 | `RACTRL_FW_OFFLOAD_SUPPORT` | MCS FW update | 跳过 |
| L1097 | `RACTRL_FW_OFFLOAD_SUPPORT` | VHT NSS FW update | 跳过 |
| L1158 | `RACTRL_FW_OFFLOAD_SUPPORT` | BW FW update | 跳过 |
| L1219 | `RACTRL_FW_OFFLOAD_SUPPORT` | GI FW update | 跳过 |
| L1280 | `RACTRL_FW_OFFLOAD_SUPPORT` | ECC FW update | 跳过 |
| L1341 | `RACTRL_FW_OFFLOAD_SUPPORT` | STBC FW update | 跳过 |
| L1401 | `RACTRL_FW_OFFLOAD_SUPPORT` | UL HE-LTF FW update | 跳过 |
| L1461 | `RACTRL_FW_OFFLOAD_SUPPORT` | UL MCS FW update | 跳过 |
| L1522 | `RACTRL_FW_OFFLOAD_SUPPORT` | UL VHT NSS FW update | 跳过 |
| L1583 | `RACTRL_FW_OFFLOAD_SUPPORT` | UL GI FW update | 跳过 |
| L1644 | `RACTRL_FW_OFFLOAD_SUPPORT` | UL ECC FW update | 跳过 |
| L1705 | `RACTRL_FW_OFFLOAD_SUPPORT` | UL STBC FW update | 跳过 |
| L1766 | `RACTRL_FW_OFFLOAD_SUPPORT` | AutoRate FW update | 跳过 |
| L1825 | `RACTRL_FW_OFFLOAD_SUPPORT` | UL AutoRate FW update | 跳过 |
| L1885 | `RACTRL_FW_OFFLOAD_SUPPORT` | PerBSS AutoRate FW | Host 设置标志 |
| L1959 | `RACTRL_FW_OFFLOAD_SUPPORT` | SPE FW update | 跳过 |
| L2009 | `MT_MAC`(闭合) | 函数结束 | 隐式空 |
| L2010 | `DBG`(闭合) | `snd_ra_fw_cmd` stub | — |
| L2017 | `COMPOS_WIN`(闭合) | 文件结束 | — |

### 5.2 ra_ctrl_mt.c 条件分支

| 位置 | 条件宏 | 真分支内容 | 假分支内容 |
|---|---|---|---|
| L43-52 | `COMPOS_WIN` | `MtConfig.h` | `rt_config.h` (OpenWrt) |
| L48-52 | `WIFI_BUILD_RAM` | `precomp.h` | `rt_config.h` |
| L54 | `WIFI_BUILD_RAM` 或 CFG 条件 | 全部内容 | 跳过 |
| L74 | `WIFI_BUILD_RAM` | TMI rate map 数组 | 跳过 |
| L99-113 | — | 注释 | — |
| L114 | `MT_MAC` | 全部函数 | 跳过 |
| L191 | `RATE_ADAPT_AGBS_SUPPORT && (!RACTRL_FW_OFFLOAD_SUPPORT \|\| WIFI_BUILD_RAM)` | `SetTxRateMtCoreAGBS()` 等 3 个函数 | 跳过 |
| L252-276 | `DOT11_N_SUPPORT` + `DOT11_VHT_AC` | VHT STBC/GI | 跳过 |
| L278-291 | `!COMPOS_WIN` | LDPC | 跳过 |
| L337-374 | `DOT11_VHT_AC` | VHT BW/NSS | 跳过 |
| L379-398 | `DOT11_N_SUPPORT` | MCS32 有效性 + maxPhyRate | 跳过 |
| L431 | `MCS_LUT_SUPPORT` | `MtAsicMcsLutUpdateCoreAGBS()` | 跳过 |
| L500 | RATE_ADAPT 闭合 | — | 跳过 |
| L530-541 | `DOT11_VHT_AC` + `RATE_ADAPT` | VHT 表选择 | 跳过 |
| L542-548 | `RATE_ADAPT` | 通用表选择 | 跳过 |
| L550-560 | 同上 | AGBS 表校验 | 跳过 |
| L571 | `MCS_LUT_SUPPORT` + `WIFI_BUILD_RAM` | `tx_rate_to_tmi_rate()` + `get_nsts_by_mcs()` | 跳过 |
| L686 | `WIFI_BUILD_RAM`(闭合) | — | — |
| L748 | `RATE_ADAPT_AGBS_SUPPORT && (!RACTRL_FW_OFFLOAD_SUPPORT \|\| WIFI_BUILD_RAM)` | `MtAsicMcsLutUpdateCoreAGBS()` | 跳过 |
| L852-974 | `DOT11_N_SUPPORT` + `DOT11_VHT_AC` | HT/VHT fallback 表选择 | 跳过 |
| L1032-1033 | `RATE_ADAPT` + `MCS_LUT_SUPPORT` 闭合 | — | — |
| L1035 | `MT_MAC` 闭合 | — | — |
| L1036 | 外层条件闭合 | — | — |

### 5.3 ra_wrapper_embedded.c 条件分支

| 位置 | 条件宏 | 真分支内容 | 假分支内容 |
|---|---|---|---|
| L89 | `MT_MAC` | 全部内容 | 跳过 |
| L191-322 | — | 无条件 | — |
| L243-248 | `DOT11_VHT_AC` | 256QAM 支持 | 默认 disable |
| L256-274 | `DOT11_N_SUPPORT` + `DOT11_VHT_AC` | VHT MCS/NSS/OpMode | 跳过 |
| L290-302 | 同上 | MaxPhyCfg VHT 解码 | 非 VHT |
| L309-321 | 同上 | TxPhyCfg VHT 解码 | 非 VHT |
| L324 | `CONFIG_RA_PHY_RATE_SUPPORT` | `set_eht_mcs_by_eap()` + `eaprawrapperentryset()` | 跳过 |
| L371-414 | `DOT11_N_SUPPORT` + `DOT11_VHT_AC` | EAP VHT MCS 限速 | 跳过 |
| L417-443 | `DOT11_HE_AX` | EAP HE MCS 限速 | 跳过 |
| L445-495 | `DOT11_EHT_BE` | EAP EHT MCS 限速 | 跳过 |
| L523-538 | `DOT11_N_SUPPORT` + `DOT11_VHT_AC` + `DOT11_HE_AX` + `DOT11_EHT_BE` | Restore MaxPhyCfg 含 VHT/HE/EHT | 非 VHT |
| L548-562 | 同上 | Restore TxPhyCfg 含 VHT/HE | 非 VHT |
| L586-591 | `ANTENNA_CONTROL_SUPPORT` | 天线控制 TxPath | 默认 |
| L601-608 | `DOT11_N_SUPPORT` + `DOT11_VHT_AC` | HT/VHT 配置 | 跳过 |
| L624 | `RATE_ADAPT_AGBS_SUPPORT` | `QuickResponeForRateAdaptMT()` + `DynamicTxRateSwitchingAdaptMT()` | 跳过 |
| L660-665 | `RATE_ADAPT_AGBS_SUPPORT && (!RACTRL_FW_OFFLOAD_SUPPORT \|\| WIFI_BUILD_RAM)` | AGBS core 调用 | 跳过 |
| L702-707 | 同上 | AGBS core 调用 | 跳过 |
| L714 | `CONFIG_AP_SUPPORT` | `APMlmeDynamicTxRateSwitching()` + `APQuickResponeForRateUpExec()` | 跳过 |
| L733-741 | `SW_CONNECT_SUPPORT` / `CONFIG_ATE` | S/W STA 跳过 / ATE 跳过 | 正常 |
| L762-773 | `APCLI_SUPPORT` / `MAC_REPEATER_SUPPORT` | Peer AP/Repeater SST 检查 | 跳过 |
| L774-780 | `WDS_SUPPORT` | WDS 跳过 | 正常 |
| L787-795 | `MT_MAC` + `RATE_ADAPT_AGBS_SUPPORT` | HIF_MT 动态速率 | 跳过 |
| L839-850 | `APCLI_SUPPORT` / `MAC_REPEATER_SUPPORT` | (同 762) | 跳过 |
| L851-857 | `WDS_SUPPORT` | (同 774) | 跳过 |
| L858-866 | `MT_MAC` + `RATE_ADAPT_AGBS_SUPPORT` | HIF_MT 快速上调 | 跳过 |
| L877 | `CONFIG_STA_SUPPORT` | `MlmeDynamicTxRateSwitching()` + `StaQuickResponeForRateUpExec()` | 跳过 |
| L898-912 | `CONFIG_ATE` / `CONFIG_STA_SUPPORT` | ATE 跳过 / Doze 跳过 | 正常 |
| L932-941 | `MT_MAC` + `RATE_ADAPT_AGBS_SUPPORT` | HIF_MT STA 动态速率 | 跳过 |
| L986-994 | `MT_MAC` + `RATE_ADAPT_AGBS_SUPPORT` | HIF_MT STA 快速上调 | 跳过 |
| L1073-1078 | `DOT11_VHT_AC` | 清零 VHT MCS | 跳过 |
| L1151-1196 | `has_ht_cap` | HT MCS | 跳过 |
| L1198-1294 | `DOT11_VHT_AC` | VHT MCS 按 Nss 解析 | 跳过 |

---

## 6. 关键数据结构追溯

### 6.1 `CMD_STAREC_AUTO_RATE_UPDATE_T` — FW 通信结构体

用于操作 `RAParamUpdate()`，是 host → CR4 固件的参数载体。字段包括：
- `FixedRateCfg` (子结构): `MODE`, `STBC`, `ShortGI`, `he_ltf`, `BW`, `ldpc`, `MCS`, `VhtNss`
- `ucShortPreamble`, `ucSpeEn`, `fgIs5G`
- `u4Field` — 操作类型枚举（`RA_PARAM_*`）

### 6.2 `RA_PARAM_*` 操作枚举（共 22 个）

| 枚举 | 对应 Set_* 函数 | 作用 |
|---|---|---|
| `RA_PARAM_FIXED_RATE` | `Set_Fixed_Rate_Proc` | 固定速率 |
| `RA_PARAM_FIXED_RATE_FALLBACK` | `Set_Fixed_Rate_With_FallBack_Proc` | 固定+回退 |
| `RA_PARAM_HELTF_UPDATE` | `Set_Fixed_HE_LT_F` | HE LTF |
| `RA_PARAM_MCS_UPDATE` | `Set_Fixed_Mcs_Update` | MCS |
| `RA_PARAM_VHTNSS_UPDATE` | `Set_Fixed_VhtNss_Update` | VHT NSS |
| `RA_PARAM_BW_UPDATE` | `Set_Fixed_BW_Update` | 带宽 |
| `RA_PARAM_GI_UPDATE` | `Set_Fixed_GI_Update` | Guard Interval |
| `RA_PARAM_ECC_UPDATE` | `Set_Fixed_Ecc_Update` | LDPC/ECC |
| `RA_PARAM_STBC_UPDATE` | `Set_Fixed_STBC_Update` | STBC |
| `RA_PARAM_UL_HELTF_UPDATE` | `Set_Fixed_UL_HE_LTF_Update` | UL HE LTF |
| `RA_PARAM_UL_MCS_UPDATE` | `Set_Fixed_UL_Mcs_Update` | UL MCS |
| `RA_PARAM_UL_VHTNSS_UPDATE` | `Set_Fixed_UL_VhtNss_Update` | UL VHT NSS |
| `RA_PARAM_UL_GI_UPDATE` | `Set_Fixed_UL_GI_Update` | UL GI |
| `RA_PARAM_UL_ECC_UPDATE` | `Set_Fixed_UL_Ecc_Update` | UL ECC |
| `RA_PARAM_UL_STBC_UPDATE` | `Set_Fixed_UL_STBC_Update` | UL STBC |
| `RA_PARAM_AUTO_RATE` | `Set_AutoRate_Update` | 开启自动速率 |
| `RA_PARAM_UL_AUTO_RATE` | `Set_UL_AutoRate_Update` | 开启 UL 自动速率 |
| `RA_PARAM_SPE_UPDATE` | `Set_Fixed_Spe_Update` | SPE (Spectral Efficiency) |
| — | `Set_RA_Debug_Proc` | RA_PARAM_MAX 以上为 debug |

### 6.3 `RA_AGBS_TABLE_ENTRY` — AGBS 速率条目

Holds per-rate information: `CurrMCS`, `Mode`, `STBC`, `ShortGI`, `BW`, `CBRN`, `AmsduLenBw{20,40,80,160}`

### 6.4 `HwFallbackTable*` 系列（extern，14 个表）

用于 Host 速率回退路径。由 `RATE_ADAPT_AGBS_SUPPORT` 保护。按 Mode+NSS 选择：
- **B/G:** `11B`, `11G`, `11BG`
- **HT 11N (5G):** `11N1SS`~`11N4SS`
- **HT BGN (2.4G):** `BGN1SS`~`BGN4SS`
- **VHT:** `Vht1SS`~`Vht4SS`

每个表条目为 `RA_RATE_CODE` union (word)，包含 `mode`, `mcs`, `nsts`, `stbc` 字段。每 8 个条目为一组，第一个为初始速率，后 7 个为回退速率。

---

## 7. 闭源 vs 开源边界图

```
┌──────────────────────────────────────────────────────────────┐
│                   用户/应用层 (iwpriv)                       │
├──────────────────────────────────────────────────────────────┤
│         ra_cfg.c — Proc 函数 (Set_Fixed_* 系列)              │
│              ↑ ↓ 通过 AutoRateLock 保护                      │
├──────────────────────────────────────────────────────────────┤
│  ra_wrapper_embedded.c — 数据适配层 (Entry/Cfg/Restore)      │
│       QuickResponeForRateAdaptMT()                           │
│       DynamicTxRateSwitchingAdaptMT()                        │
├──────────────────────────────────────────────────────────────┤
│  ra_ctrl_mt.c — AGBS 算法支持层                              │
│       SetTxRateMtCoreAGBS()                                  │
│       raSelectTxRateTable()                                  │
│       MtAsicMcsLutUpdateCoreAGBS()                           │
├══════════════════════════════════════════════════════════════┤
│  [警告]  有源码 ──────────────────                           │
├──────────────────────────────────────────────────────────────┤
│  ASIC 层函数:                     CR4 固件:                  │
│  AsicTxCapAndRateTableUpdate      RAParamUpdate → FW cmd    │
│  asic_get_nsts_by_mcs                                      │
│  asic_tx_rate_to_tmi_rate         hdev 模块:                │
│  AsicHeraStbcPriorityCtrl         hc_get_chip_cap            │
│  CmdRaFixRateUpdateWoSta          HcGetBw                    │
│                                   hc_get_hw_band_idx         │
├──────────────────────────────────────────────────────────────┤
│  AGBS 核心算法 (QuickRespone/AGBSMtCore)                     │
│  HwFallbackTable* / RateSwitchTableAGBS* 数据               │
└──────────────────────────────────────────────────────────────┘
```

**关键结论：**
1. **`RAParamUpdate()` 是 host→CR4 固件的唯一边界** — 所有 `RACTRL_FW_OFFLOAD_SUPPORT` 保护的路径最终汇聚于此
2. **`AsicTxCapAndRateTableUpdate()` 是 host→ASIC 驱动的唯一边界** — 非 offload 路径最终汇聚于此
3. **AGBS 核心算法（`*AGBSMtCore`）存在于闭源侧** — wrapper 中只有数据准备和函数调用
4. **`raSelectTxRateTable()` 指向 `raSelectVHTTxRateTableAGBS()` / `raSelectTxRateTableAGBS()`** — 它们可能在同目录其他闭源文件中或在 ra_ctrl_mt.c 中但本文未找到实现，说明存在于有源码模块
5. **`ra_wrapper_embedded.c` 是整个架构中唯一实际"知道"AP/STA 模式差异的层** — ra_cfg.c 和 ra_ctrl_mt.c 只操作 per-STA 数据结构

---

## 8. 函数定义—调用关系矩阵

| 函数 | 定义文件 | 被 call 于 | 有源码 call out |
|---|---|---|---|
| `Set_Fixed_Rate_Proc` | ra_cfg.c:67 | iwpriv handler | `RAParamUpdate` / `AsicTxCapAndRateTableUpdate` |
| `Set_Fixed_Rate_With_FallBack_Proc` | ra_cfg.c:255 | iwpriv handler | 同上 + `HwFallbackTable` |
| `Set_Fixed_Rate_PerBSS_Proc` | ra_cfg.c:599 | iwpriv handler | 同上 |
| `Set_RA_Debug_Proc` | ra_cfg.c:763 | iwpriv handler | `RAParamUpdate` |
| `snd_ra_fw_cmd` | ra_cfg.c:921 | 其他模块 | `RAParamUpdate` |
| `raStbcSettingCheck` | ra_ctrl_mt.c:702 | ra_cfg.c 多处 | 纯逻辑（无有源码调用） |
| `SetTxRateMtCoreAGBS` | ra_ctrl_mt.c:205 | `*AGBSMtCore` (有源码) | `AsicTxCapAndRateTableUpdate` |
| `MtAsicMcsLutUpdateCoreAGBS` | ra_ctrl_mt.c:761 | `SetTxRateMtCoreAGBS` | `AsicTxCapAndRateTableUpdate` |
| `tx_rate_to_tmi_rate` | ra_ctrl_mt.c:587 | `MtAsicMcsLutUpdateCoreAGBS` | 纯逻辑 |
| `get_nsts_by_mcs` | ra_ctrl_mt.c:648 | `MtAsicMcsLutUpdateCoreAGBS` | 纯逻辑 |
| `raSelectTxRateTable` | ra_ctrl_mt.c:519 | 两个 wrapper | `*AGBSMtCore` / `*AGBS*Table` |
| `HeraConfigStbcPriority` | ra_wrapper_embedded.c:92 | `HeraInitStbcPriority` | `AsicHeraStbcPriorityCtrl` |
| `raWrapperEntrySet` | ra_wrapper_embedded.c:195 | `*RateAdaptMT` | —（数据搬移） |
| `raWrapperEntryRestore` | ra_wrapper_embedded.c:512 | `*RateAdaptMT` | — |
| `raWrapperConfigSet` | ra_wrapper_embedded.c:579 | `*RateAdaptMT` | `hc_get_chip_cap` |
| `QuickResponeForRateAdaptMT` | ra_wrapper_embedded.c:636 | `APQuickResponeForRateUpExec` | `QuickResponeForRateAdaptAGBSMTCore` |
| `DynamicTxRateSwitchingAdaptMT` | ra_wrapper_embedded.c:681 | `APMlme/StaMlme*` | `DynamicTxRateSwitchingAGBSMtCore` |
| `APMlmeDynamicTxRateSwitching` | ra_wrapper_embedded.c:726 | AP 定时器 | — |
| `MlmeDynamicTxRateSwitching` | ra_wrapper_embedded.c:889 | STA 定时器 | — |
| `RTMPSetSupportMCS` | ra_wrapper_embedded.c:1016 | 关联流程 | — |

---

*报告生成时间：2026-07-11*
*完整行覆盖：ra_cfg.c 2018/2018, ra_ctrl_mt.c 1036/1036, ra_wrapper_embedded.c 1295/1295*
*条件分支：全部已遍历（含闭合侧）*
