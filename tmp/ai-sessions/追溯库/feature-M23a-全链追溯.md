# TXBF (Transmit Beamforming) 全链追溯分析

## 追溯目标

4 个源文件的调用链分析——从 OS 入口到有源码，覆盖所有条件编译分支。

## 文件清单

| # | 文件 | 行数 | 角色 |
|---|---|---|---|
| 1 | `bf.c` | 262 | BF 初始化/类型控制入口 |
| 2 | `cmm_mumimo.c` | 244 | MU-MIMO STA 参数命令 |
| 3 | `cmm_txbf_cal_mt.c` | 648 | iBF 相位校准（含 EEPROM） |
| 4 | `txbf_wrapper_embedded.c` | 278 | 芯片抽象层封装 |

---

## 调用链总揽

```
用户态 / iw / hostapd
    │
    ▼
[OS 网络栈 / cfg80211 / nl80211]
    │
    ▼
┌─────────────────────────────────────────────────────┐
│ Layer 1: 特征逻辑层 (bf.c, cmm_mumimo.c)            │
│         ┌────────────────────────────────────┐       │
│         │ cmm_txbf_cal_mt.c (相位校准逻辑)    │       │
│         └────────────────────────────────────┘       │
│         ┌────────────────────────────────────┐       │
│         │ txbf_wrapper_embedded.c (芯片抽象)   │       │
│         └────────────────────────────────────┘       │
├─────────────────────────────────────────────────────┤
│ Layer 2: 芯片抽象层 (cmm_chip.c / cmm_txbf_mt.c)     │
│   AsicTxBf* / mt_TxBFInit / mt_Trigger_Sounding_Pkt  │
├─────────────────────────────────────────────────────┤
│ Layer 3: MCU 命令构建层 (mt_cmd.c)                    │
│   CmdTxBfHwEnableStatusUpdate / CmdTxBfModuleEnCtrl  │
│   CmdETxBfCfgBfPhy / CmdETxBfSoundingPeriodicTrigger │
├─────────────────────────────────────────────────────┤
│ Layer 4: 命令分发层                                  │
│   AndesSendCmdMsg(hdev_ctrl.c) → hwifi_mcu_tx(hwifi) │
├═════════════════════════════════════════════════════┤
│ ★ 有源码 ★                                        │
│   mac_dev->ops->mcu_tx(...) → 内核MAC驱动 → 固件    │
└═════════════════════════════════════════════════════┘
                                   ▲
                                   │
┌──────────────────────────────────┴─────────────────┐
│ 芯片特定实现 (mt7992.c / mt7990.c)                   │
│  setETxBFCap / setVHTETxBFCap / get_he_etxbf_cap    │
│  get_eht_etxbf_cap / eBFPfmuMemAlloc / iBFPfmuMemAll│
│  (纯能力标记构造，不接触固件)                         │
└────────────────────────────────────────────────────┘
               ▲
               │ (ops 函数指针注册)
┌──────────────┴─────────────────────────────────────┐
│ EEPROM 操作 (cmm_chip.h 宏)                         │
│  → ops->eeread / eeread_range / eewrite / eewrite   │
│  → 最终到内核 MTD/NVMEM 或固件                      │
└────────────────────────────────────────────────────┘
```

---

## 逐文件详细追溯

### 1. `bf.c` (262 行, `#ifdef TXBF_SUPPORT`)

```
bf_init(pAd)
  ├── hc_get_hw_band_idx(pAd)          → 内部工具函数（hdev_ctrl）
  ├── bf_enable_ctrl(pAd, band_idx)
  │     ├── hwifi_get_chip_cap(pAd)    → 从 hdev_ctrl 读芯片能力
  │     ├── bf_get_hw_num(cap)         → 本文件 static: 解析 HW_BF_CAP 位域
  │     └── AsicTxBfModuleEnCtrl       → Layer 3 入口 [见下]
  ├── bf_phy_cfg_ctrl(pAd, band_idx)
  │     └── AsicTxBfCfgBfPhy           → Layer 3 入口 [见下]
  ├── mt_Trigger_Sounding_Packet       → Layer 2 → MCU 命令 [cmm_txbf_mt.c]
  └── bf_type_ctrl(pAd)
        ├── hc_get_hw_band_idx(pAd)    → 内部工具
        └── AsicTxBfHwEnStatusUpdate   → Layer 3 入口 [见下]
```

**条件编译分支**: 文件整体受 `#ifdef TXBF_SUPPORT` 保护，无不透明分支。

**外部接口声明**: 所有 `AsicTxBf*` 在 `include/hw_ctrl/cmm_chip.h` 声明。

---

### 2. `cmm_mumimo.c` (244 行, `#ifdef CFG_SUPPORT_MU_MIMO`)

```
SetMuStaParamProc(pAd, arg)           ← HQA/调试用 proc 接口
  ├── 解析 6 个下划线分隔的参数 (gid[2], up[4])
  ├── AndesAllocCmdMsg(pAd, size)     → 分配 MCU 命令消息
  ├── SET_CMD_ATTR_MCU_DEST(attr, HOST2N9)  → 目标: N9 MCU
  ├── SET_CMD_ATTR_TYPE(attr, EXT_CID)
  ├── SET_CMD_ATTR_EXT_TYPE(attr, EXT_CMD_ID_MU_MIMO)
  ├── AndesInitCmdMsg(msg, attr)
  ├── AndesAppendCmdMsg(msg, &cmd, sizeof)
  ├── AndesAppendCmdMsg(msg, &param, sizeof(CMD_MU_SET_STA_PARAM))
  └── AndesSendCmdMsg ← 有源码：hdev_ctrl.c:147 → 12层到 writel

hqa_wifi_test_mu_set_sta_gid_and_up(pAd, ptr)  ← HQA 接口
  └── 同上模式: Alloc → Init → Append → Send
```

**条件编译分支**:

| 行号 | 条件 | 含义 |
|---|---|---|
| 176-178 | `#ifdef CFG_BIG_ENDIAN` | 大小端转换，仅 BE 平台 |
| 51, 243 | `#ifdef CFG_SUPPORT_MU_MIMO` | 文件整体开关 |

**外部接口**: `Andes*` 系列在 `include/mcu/andes_core.h` 声明。

---

### 3. `cmm_txbf_cal_mt.c` (648 行, `#ifdef TXBF_SUPPORT`)

本文件包含 iBF 相位校准的所有逻辑 + EEPROM 读写。

#### 数据结构

```c
UINT_16 au2IBfCalEEPROMOffset[9] = {
    IBF_LNA_PHASE_G0_ADDR, ... G8_ADDR
};
```

#### 函数调用链

```
E2pMemWrite(pAd, addr, L, H)
  └── RT28xx_EEPROM_WRITE16(pAd, addr, val) → ops->eewrite(pAd, ...)

eBFPfmuMemAlloc(pAd, pPfmuMemRow, pPfmuMemCol)     ← 注册为 chip_op->iBfCaleBf
  └── 纯本地赋值: row[0..3] = 0,1,2,3; col[0..3] = 0,0,0,0

iBFPfmuMemAlloc(pAd, pPfmuMemRow, pPfmuMemCol)     ← 注册为 chip_op->iBfCaliBf
  └── 纯本地赋值: row[0..3] = 4,5,6,7; col[0..3] = 0,0,0,0

iBFPhaseComp(pAd, ucGroup, pCmdBuf)
  ├── 计算 struct IBF_PHASE_G0/Gx 长度
  └── os_move_mem(pCmdBuf, pAd->piBfPhaseG0/Gx, len)

iBFPhaseFreeMem(pAd)
  └── os_free_mem(pAd->piBfPhaseG0 / piBfPhaseGx)

iBFPhaseCalInit(pAd)
  ├── iBFPhaseFreeMem(pAd)
  ├── os_alloc_mem(pAd, &pAd->piBfPhaseG0, lenG0)
  ├── os_alloc_mem(pAd, &pAd->piBfPhaseGx, lenGx * 8)
  ├── NdisZeroMemory(...)
  └── pAd->fgCalibrationFail = FALSE

iBFPhaseCalE2PInit(pAd)
  ├── RT28xx_EEPROM_READ_WITH_RANGE(G0)     → chip_eeprom_read_with_range
  ├── RT28xx_EEPROM_READ_WITH_RANGE(G1~G7)
  └── RT28xx_EEPROM_READ_WITH_RANGE(G8)

iBFPhaseCalE2PUpdate(pAd, ucGroup, fgSX2, ucUpdateAllTye)
  ├── CONFIG_WLAN_SERVICE 分支: serv_test = pAd->serv.serv_handle
  ├── switch(ucUpdateAllTye):
  │   ├── IBF_PHASE_ONE_GROUP_UPDATE: RT28xx_EEPROM_WRITE_WITH_RANGE(单组)
  │   ├── IBF_PHASE_ALL_GROUP_UPDATE: if !fgCalibrationFail → WRITE_WITH_RANGE(全组)
  │   ├── IBF_PHASE_ALL_GROUP_ERASE: ZeroMemory → WRITE_WITH_RANGE(零数据)
  │   ├── IBF_PHASE_ALL_GROUP_READ_FROM_E2P: iBFPhaseCalE2PInit(pAd)
  │   └── default: CopyMemory from piBfPhaseGx/G0
  └── MTWF_PRINT 打印校准数据

iBFPhaseCalReport(pAd, ucGroupL_M_H, ucGroup, u1DbdcBandIdx, ucStatus, ucPhaseCalType, pBuf)
  ├── CONFIG_WLAN_SERVICE 分支: physical_device_get_mac_adapter_by_band
  ├── switch(ucPhaseCalType):
  │   ├── IBF_PHASE_CAL_NOTHING: break
  │   ├── IBF_PHASE_CAL_NORMAL / IBF_PHASE_CAL_NORMAL_INSTRUMENT:
  │   │     → 写 piBfPhaseG0/Gx ← pBuf 校准结果, MTWF_PRINT 输出
  │   ├── IBF_PHASE_CAL_VERIFY / IBF_PHASE_CAL_VERIFY_INSTRUMENT:
  │   │     → 更新 pAd->fgCalibrationFail / fgGroupIdPassFailStatus
  │   └── default: break
```

**条件编译分支**:

| 行号 | 条件 | 含义 |
|---|---|---|
| 21-30 | `COMPOS_WIN` / `COMPOS_TESTMODE_WIN` | Windows/Test 测试模式包含不同头文件 |
| 194-201 | `CONFIG_WLAN_SERVICE` | 服务测试句柄 |
| 415-435 | `CONFIG_WLAN_SERVICE` | 多 band 适配器映射 |

**EEEPROM 操作边界**: `RT28xx_EEPROM_READ/WRITE*` 宏最终到 `ops->eeread` / `ops->eewrite` / `ops->eeread_range` / `ops->eewrite_range` → 芯片特定实现 → 内核 MTD/NVMEM 子系统或固件。

---

### 4. `txbf_wrapper_embedded.c` (278 行, `TXBF_SUPPORT + MT_MAC`)

薄封装层，将通用 BF 能力查询路由到芯片特定实现。

```
mt_WrapTxBFInit(pAd, pEntry, ie_list, supportsETxBF)
  └── mt_TxBFInit(pAd, &TxBfInfo, &TxBfMacEntry, supportsETxBF)
        → cmm_txbf_mt.c (源可用, 含 NDPA 周期性触发逻辑)

mt_WrapClientSupportsETxBF(pAd, pTxBFCap)
  └── mt_clientSupportsETxBF(pAd, pTxBFCap, noncompress)
        → cmm_txbf_mt.c (源可用)

mt_WrapClientSupportsVhtETxBF(pAd, pTxBFCap)    ← VHT_TXBF_SUPPORT
  └── mt_clientSupportsVhtETxBF(pAd, pTxBFCap)
        → cmm_txbf_mt.c (源可用)

mt_Wrap_chk_itxbf_calibration(pAd, wdev)
  └── return TRUE (注释掉原 mt_chk_itxbf_calibration 调用)

mt_WrapSetETxBFCap(pAd, wdev, pTxBFCap)
  ├── wlan_config_get_etxbf(wdev)        → 配置查询
  └── ops->setETxBFCap(pAd, &TxBfInfo)  → 芯片特定 [mt7992/mt7990]

mt_WrapSetVHTETxBFCap(pAd, wdev, pTxBFCap)       ← VHT_TXBF_SUPPORT
  ├── CONFIG_STA_SUPPORT 分支: STA 模式下调整 bfee_sts_cap
  │   (Netgear R7000 IOT 兼容)
  └── ops->setVHTETxBFCap(pAd, &TxBfInfo)

mt_wrap_get_he_bf_cap(wdev, he_bf_struct)        ← DOT11_HE_AX + HE_TXBF_SUPPORT
  ├── mcs_nss->max_path[MAX_PATH_TX]
  ├── wlan_config_get_he_bw(wdev)
  ├── IS_PHY_CAPS(phy_caps, fPHY_CAP_DUALPHY) 分支
  │   → BW160 下限制 TxPath
  └── ops->get_he_etxbf_cap(wdev, &txbf_status)

mt_wrap_get_eht_bf_cap(wdev, eht_bf_struct)      ← DOT11_EHT_BE
  ├── mcs_nss->max_path[MAX_PATH_TX]
  ├── wlan_config_get_eht_bw(wdev)
  ├── IS_PHY_CAPS 分支: BW160 / BW320 NSS 限制
  │   (BW320: EHT_PORTING_TODO 占位)
  └── ops->get_eht_etxbf_cap(wdev, &txbf_status)

mt_WrapIBfCalGetEBfMemAlloc(pAd, pPfmuMemRow, pPfmuMemCol)
  └── ops->iBfCaleBfPfmuMemAlloc(pAd, ...)
        → 注册为 eBFPfmuMemAlloc (cmm_txbf_cal_mt.c)

mt_WrapIBfCalGetIBfMemAlloc(pAd, pPfmuMemRow, pPfmuMemCol)
  └── ops->iBfCaliBfPfmuMemAlloc(pAd, ...)
        → 注册为 iBFPfmuMemAlloc (cmm_txbf_cal_mt.c)
```

**条件编译分支**:

| 行号 | 条件 | 含义 |
|---|---|---|
| 61-62 | `TXBF_SUPPORT + MT_MAC` | 文件整体开关 |
| 92, 132, 186-221 | `VHT_TXBF_SUPPORT` | VHT 波束賦形 |
| 188-221 | `DOT11_HE_AX + HE_TXBF_SUPPORT` | HE(802.11ax) BF |
| 223-253 | `DOT11_EHT_BE` | EHT(802.11be) BF |
| 142-181 | `CONFIG_STA_SUPPORT` | STA 模式 IOT 兼容 |
| 146-151 | `ANTENNA_CONTROL_SUPPORT` | 天线控制 |

---

## 有源码精确定位

### 边界 1: 固件命令通道 (主要)

```
bf.c / cmm_mumimo.c / mt_cmd.c
  → AsicTxBf* / CmdTxBf* / AndesSendCmdMsg
    → hwifi_mcu_tx (hwifi_main.c:1269)
      → mac_dev->ops->mcu_tx(&mac_dev->hw, &mcu_msg)
                         ★★★ 有源码 ★★★
```

`hwifi_mcu_tx` 在 `hwifi_main.c:1339` 调用 `mac_dev->ops->mcu_tx()`。`mac_dev` 类型为 `struct mtk_mac_dev`，其 `ops->mcu_tx` 函数指针指向**内核 MAC 层驱动**。该驱动作为独立内核模块（`mt7992e` / `mt7990e` 等）提供，部分以闭源二进制形式分发，构成不可追溯的边界。

**关键代码行** (`hwifi_main.c:1339`):
```c
ret = mac_dev->ops->mcu_tx(&mac_dev->hw, &mcu_msg);
```

### 边界 2: EEPROM/NVRAM 访问

```
cmm_txbf_cal_mt.c
  → RT28xx_EEPROM_READ_WITH_RANGE / RT28xx_EEPROM_WRITE_WITH_RANGE
    → ops->eeread_range / ops->eewrite_range
      → 芯片特定实现 [mt7992/mt7990 ...]
        → 内核 MTD / NVMEM 或固件
                     ★★★ 次有源码 ★★★
```

### 边界 3: 芯片特定能力设置 (注: 非有源码)

`setETxBFCap`, `setVHTETxBFCap`, `get_he_etxbf_cap`, `get_eht_etxbf_cap` 在 `mt7992.c` / `mt7990.c` 中的实现**全部是源可用的**——它们仅设置协议能力结构体字段，不发送固件命令。但不排除芯片特化版本可能通过闭源 `.o` 或新子版本覆盖这些 ops。

---

## 调用链汇总表

| 调用者文件 | 函数 | 被调符号 | 被调位置 | 是否跨边界 | 边界类型 |
|---|---|---|---|---|---|
| `bf.c:237` | `bf_enable_ctrl` | `AsicTxBfModuleEnCtrl` | `cmm_chip.c:570` | 否→Layer 2 | — |
| `bf.c:242` | `bf_phy_cfg_ctrl` | `AsicTxBfCfgBfPhy` | `cmm_chip.c:587` | 否→Layer 2 | — |
| `bf.c:247` | `bf_init` | `mt_Trigger_Sounding_Packet` | `cmm_txbf_mt.c:245` | 否→Layer 2 | — |
| `bf.c:252` | `bf_init` | `bf_type_ctrl`→`AsicTxBfHwEnStatusUpdate` | `cmm_chip.c:554` | 否→Layer 2 | — |
| `bf.c:102` | `bf_type_ctrl` | `AsicTxBfHwEnStatusUpdate` | →`CmdTxBfHwEnableStatusUpdate` (`mt_cmd.c:5466`) | 否→Layer 3 | — |
| `cmm_chip.c:561` | `AsicTxBfHwEnStatusUpdate` | `CmdTxBfHwEnableStatusUpdate` | `mt_cmd.c:5466` | 否→Layer 3 | — |
| `cmm_chip.c:578` | `AsicTxBfModuleEnCtrl` | `CmdTxBfModuleEnCtrl` | `mt_cmd.c:5508` | 否→Layer 3 | — |
| `cmm_chip.c:593` | `AsicTxBfCfgBfPhy` | `CmdETxBfCfgBfPhy` | `mt_cmd.c:5158` | 否→Layer 3 | — |
| `mt_cmd.c:5500` | `CmdTxBfHwEnableStatusUpdate` | `chip_cmd_tx(pAd, msg)` | →`ops->MtCmdTx` | 否→Layer 4 | — |
| `mt_cmd.c:5548` | `CmdTxBfModuleEnCtrl` | `chip_cmd_tx(pAd, msg)` | →`ops->MtCmdTx` | 否→Layer 4 | — |
| `mt_cmd.c:5193` | `CmdETxBfCfgBfPhy` | `chip_cmd_tx(pAd, msg)` | →`ops->MtCmdTx` | 否→Layer 4 | — |
| `andes_core.c:1011` | `MtCmdSendMsg` | `AndesSendCmdMsg(ad, msg)` | `hdev_ctrl.c:147` | 否→Layer 4 | — |
| `hdev_ctrl.c:174-175` | `AndesSendCmdMsg` | `ctrl->hdev_ops->mcu_tx(ad, msg)` | `hwifi_mcu_tx` | 否→Layer 4 | — |
| **`hwifi_main.c:1339`** | **`hwifi_mcu_tx`** | **`mac_dev->ops->mcu_tx(...)`** | **内核MAC驱动** | **★有源码** | **固件命令** |
| `cmm_mumimo.c:181` | `SetMuStaParamProc` | `AndesSendCmdMsg` | `hdev_ctrl.c:147` | 同上链 | 同上 |
| `cmm_txbf_cal_mt.c:58` | `E2pMemWrite` | `RT28xx_EEPROM_WRITE16` | →`ops->eewrite` | **★次有源码** | **EEPROM** |
| `cmm_txbf_cal_mt.c:164-176` | `iBFPhaseCalE2PInit` | `RT28xx_EEPROM_READ_WITH_RANGE` | →`chip_eeprom_read_with_range`→`ops->eeread_range` | **★次有源码** | **EEPROM** |
| `cmm_txbf_cal_mt.c:219-345` | `iBFPhaseCalE2PUpdate` | `RT28xx_EEPROM_WRITE_WITH_RANGE` | →`ops->eewrite_range` | **★次有源码** | **EEPROM** |
| `txbf_wrapper_embedded.c:128-129` | `mt_WrapSetETxBFCap` | `ops->setETxBFCap` | `mt7992.c:4186` (源可用) | 否 | 纯标记 |
| `txbf_wrapper_embedded.c:183-184` | `mt_WrapSetVHTETxBFCap` | `ops->setVHTETxBFCap` | `mt7992.c:5060` (源可用) | 否 | 纯标记 |
| `txbf_wrapper_embedded.c:217-218` | `mt_wrap_get_he_bf_cap` | `ops->get_he_etxbf_cap` | `mt7992.c:5224` (源可用) | 否 | 纯标记 |
| `txbf_wrapper_embedded.c:250-251` | `mt_wrap_get_eht_bf_cap` | `ops->get_eht_etxbf_cap` | `mt7992.c:5335` (源可用) | 否 | 纯标记 |
| `txbf_wrapper_embedded.c:262-263` | `mt_WrapIBfCalGetEBfMemAlloc` | `ops->iBfCaleBfPfmuMemAlloc` | →`eBFPfmuMemAlloc`(`cmm_txbf_cal_mt.c:61`) | 否 | 同源内部间接 |
| `txbf_wrapper_embedded.c:273-274` | `mt_WrapIBfCalGetIBfMemAlloc` | `ops->iBfCaliBfPfmuMemAlloc` | →`iBFPfmuMemAlloc`(`cmm_txbf_cal_mt.c:74`) | 否 | 同源内部间接 |

---

## 条件编译分支总表

| 编译开关 | 影响的文件/范围 | 含义 |
|---|---|---|
| `TXBF_SUPPORT` | `bf.c` 整体, `cmm_txbf_cal_mt.c` 整体, `txbf_wrapper_embedded.c` 整体 | TXBF 总开关 |
| `CFG_SUPPORT_MU_MIMO` | `cmm_mumimo.c` 整体 | MU-MIMO 支持 |
| `MT_MAC` | `txbf_wrapper_embedded.c` 整体 | MediaTek MAC 架构 |
| `VHT_TXBF_SUPPORT` | `txbf_wrapper_embedded.c:92,132` | VHT 802.11ac 波束賦形 |
| `DOT11_HE_AX + HE_TXBF_SUPPORT` | `txbf_wrapper_embedded.c:188-221` | HE 802.11ax 波束賦形 |
| `DOT11_EHT_BE` | `txbf_wrapper_embedded.c:223-253` | EHT 802.11be 波束賦形 |
| `CONFIG_WLAN_SERVICE` | `cmm_txbf_cal_mt.c:194,415` | 服务测试框架 |
| `CONFIG_STA_SUPPORT` | `txbf_wrapper_embedded.c:142-181` | STA(客户端)模式 |
| `ANTENNA_CONTROL_SUPPORT` | `txbf_wrapper_embedded.c:146-151` | 天线控制 |
| `CFG_BIG_ENDIAN` | `cmm_mumimo.c:176-178` | 大端平台字节序转换 |
| `WIFI_UNIFIED_COMMAND` | `mt_cmd.c` (多处) | 统一命令框架分支 |
| `COMPOS_WIN` / `COMPOS_TESTMODE_WIN` | `cmm_txbf_cal_mt.c:21-30` | Win/Test 编译头文件选择 |

---

## Ops 函数指针注册表 (芯片间差异点)

从 `mt7992.c` 芯片初始化代码提取的 ops 注册:

| `chip_op` 字段 | 注册函数 | 函数位置 |
|---|---|---|
| `TxBFInit` | `mt_WrapTxBFInit` | `txbf_wrapper_embedded.c:66` |
| `setETxBFCap` | `setETxBFCap` | `mt7992.c:4186` / `mt7990.c:4029` |
| `setVHTETxBFCap` | `setVHTETxBFCap` | `mt7992.c:5060` / `mt7990.c:4862` |
| `get_he_etxbf_cap` | `get_he_etxbf_cap` | `mt7992.c:5224` / `mt7990.c:5026` |
| `get_eht_etxbf_cap` | `get_eht_etxbf_cap` | `mt7992.c:5335` / `mt7990.c:5133` |
| `iBfCaleBfPfmuMemAlloc` | `eBFPfmuMemAlloc` | `cmm_txbf_cal_mt.c:61` |
| `iBfCaliBfPfmuMemAlloc` | `iBFPfmuMemAlloc` | `cmm_txbf_cal_mt.c:74` |
| `MtCmdTx` | `MtCmdSendMsg` | `andes_core.c:1007` |

MT7990 注册模式与 MT7992 完全相同，函数名一致（位于 mt7990.c 不同行号）。

---

## MCU 命令协议摘要

发送到 N9 MCU 的 BF 相关 EXT_CID:

| EXT_CMD_ID | 用途 | 构建点 |
|---|---|---|
| `EXT_CMD_ID_BF_ACTION` | BF 硬件控制/配置 | `CmdTxBfHwEnableStatusUpdate`, `CmdTxBfModuleEnCtrl`, `CmdETxBfCfgBfPhy` |
| `EXT_CMD_ID_MU_MIMO` | MU-MIMO STA 参数 | `SetMuStaParamProc`, `hqa_wifi_test_mu_set_sta_gid_and_up` |

---

## 架构结论

1. **4个源文件全部在有源码以内**——它们构造数据和命令，但最终穿越边界的调用点是 `mac_dev->ops->mcu_tx()`（固件命令通道）和 `ops->eeread/eewrite`（EEPROM 通道）。

2. **`txbf_wrapper_embedded.c` 中的 chip_op 间接调用** (`setETxBFCap` 等) 在当前芯片 (MT7992/MT7990) 上**不构成有源码**——实现均源可见，仅设置能力位。但 ops 架构本身允许闭源子版本覆盖这些函数。

3. **`cmm_txbf_cal_mt.c` 的 EEPROM 访问**通过 chip_op 间接调用，最终可能到达固件或内核 MTD，属于次有源码。

4. **统一命令框架分支** (`WIFI_UNIFIED_COMMAND`) 在 `mt_cmd.c` 中提供替代路径：`UniCmd*` 系列函数——这些函数的闭源状态取决于具体实现，当前代码中未提供源代码。
