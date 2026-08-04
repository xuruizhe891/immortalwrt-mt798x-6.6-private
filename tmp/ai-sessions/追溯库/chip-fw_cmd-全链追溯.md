# fw_cmd.c 全链追溯报告

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/fw_cmd.c`
**总行数**: 5788  
**追溯日期**: 2026-07-11  
**分析目标**: 逐段读取每 100 行、每 300 行中间报告，追调用链至硬件操作，含条件编译全分支。
**2026-07-15 修正**: 所有"AndesSendCmdMsg ← 有源码：hdev_ctrl.c:147 → 12层到 writel 等函数均有源码，最终追到 writel → PCIe WFDMA CIdx 寄存器（12层）。

---

## 1. 文件总览（结构分层）

```c
#include "rt_config.h"    // 唯一头文件引用
```

fw_cmd.c 是 MediaTek MTK Wi-Fi 7 (mt_wifi) 驱动的**固件命令封装层**，实现 host→MCU 命令构造/发送的标准模式：

```
调用者 (OS/Stack/MLME)
  └─> Cmd*() 系列函数          ← 本文件实现（Open Source）
       ├─ AndesAllocCmdMsg()    ← 有源码：andes_core.c:97（分配 cmd_msg + net_pkt）
       ├─ SET_CMD_ATTR_*()      ← 宏，属性赋值
       ├─ AndesInitCmdMsg()     ← 有源码：andes_core.c:107（初始化 cmd_msg 属性）
       ├─ AndesAppendCmdMsg()   ← 有源码：andes_core.c:138（追加数据到 net_pkt）
       ├─ AndesSendCmdMsg()     ← 有源码：hdev_ctrl.c:147
       │    └── 12层到 writel → PCIe WFDMA CIdx 寄存器（详见 20260712-mt7992-区域1 报告第二十九节）
       └─ AndesFreeCmdMsg()     ← 有源码：andes_core.c:160（释放 cmd_msg + net_pkt）
```

**核心消息流**: `Alloc → Init/SetAttr → Append payload → Send → (response callback)`

---

## 2. 逐段读取记录

| 段号 | 行范围 | 内容概要 |
|------|--------|----------|
| 1 | 1-100 | 版权、`CmdInitAccessRegWrite` (初始化阶段写寄存器)、`CmdInitAccessRegReadCb`、`CmdInitAccessRegRead` |
| 2 | 101-200 | `CmdInitAccessRegRead` 收尾、`CmdHIFLoopbackRsp`、`CmdHIFLoopbackReq`、`CmdChPrivilege` 开始 |
| 3 | 201-300 | `CmdChPrivilege` 完、`CmdAccessRegWrite`、`CmdAccessRegReadCb`、`CmdAccessRegRead` |
| **4** | **301-400** | `CmdIORead32` / `CmdIOWrite32` (统一IO接口)、`EventExtNicCapability`、`CmdExtRtsThenCtsRetryCnt` |
| **5** | **401-500** | `CmdNicCapability`、`#ifdef CONFIG_ATE` 开始：`EventExtCmdResult`、`CmdTxContinous` |
| 6 | 501-600 | `CmdTxContinous` (ATE连续发送) |
| 7 | 601-700 | `CmdTxTonePower` (ATE单音)、`#endif CONFIG_ATE`、`#ifdef COEX_SUPPORT` -> `AndesCoexOP` |
| 8 | 701-800 | `AndesCoexProtectionFrameOP` |
| 9 | 801-900 | `AndesCoexBSSInfo`、`#endif COEX`、`WtblTlvBufferAlloc` / `Append` / `Free`、`pTlvAppend` |
| 10 | 901-1000 | `CmdExtTlvUpdateRsp`、`CmdExtTlvBufferSend`、`CmdExtWtblUpdateCb`、`CmdExtWtblUpdate` 开始 |
| 11 | 1001-1100 | `CmdExtWtblUpdate`: 操作类型选择 (RESET/SET/QUERY/RESET_ALL)、TLV解析循环 |
| 12 | 1101-1200 | `CmdExtWtblUpdate`: TLV Tag switch 开始 (Tag 0 WTBL_GENERIC, Tag 1 WTBL_RX, Tag 2 WTBL_HT) |
| 13 | 1201-1300 | Tag 3 WTBL_VHT, Tag 4 WTBL_PEER_PS, Tag 5 WTBL_TX_PS, Tag 6 WTBL_HDR_TRANS, Tag 7 WTBL_SECURITY_KEY |
| 14 | 1301-1400 | Tag 7 完, Tag 8 WTBL_BA (Recipient/Originator), Tag 9 WTBL_RDG, Tag 10 WTBL_PROTECTION, Tag 11 WTBL_CLEAR, Tag 12 WTBL_BF, Tag 13 WTBL_SMPS |
| 15 | 1401-1500 | Tag 14 WTBL_RAW_DATA_RW, Tag 15 WTBL_PN, Tag 16 WTBL_SPE, Tag 17 WTBL_SECURITY_KEY_V2, `#ifdef MGMT_TXPWR_CTRL`: Tag 18/19 |
| 16 | 1501-1600 | TLV循环收尾、`call_fw_cmd_notifieriers`、`WtblDwQuery`、`WtblDwSet`、`WtblResetAndDWsSet` |
| 17 | 1601-1700 | `CmdExtDevInfoUpdateRsp`、`CmdExtStaRecUpdateRsp`、`CmdExtStaRecDeleteRsp` |
| 18 | 1701-1800 | `CmdExtStaRecInsertRsp`、`CmdExtBssInfoUpdateRsp`、`CmdExtDevInfoUpdate` 开始 |
| 19 | 1801-1900 | `CmdExtDevInfoUpdate` 完、`StaRecUpdateBasic` |
| 20 | 1901-2000 | `StaRecUpdateRa`、`StaRecUpdateRaUpdate`、`#ifdef TXBF_SUPPORT` `StaRecUpdateBf`/`StaRecUpdateBfee`、`StaRecUpdateAmsdu` |
| 21 | 2001-2100 | `#ifdef HW_TX_AMSDU_SUPPORT` `StaRecUpdateHwAmsdu`、`StaRecUpdateTxProc` (VLAN/MAP_R2/CSO/ACM) |
| 22 | 2101-2200 | `StaRecUpdateHtInfo`、`StaRecUpdateVhtInfo`、`sta_rec_update_he_info` 开始 |
| 23 | 2201-2300 | `sta_rec_update_he_info` 完 (MAC/PHY/MCS/GI/STBC) |
| 24 | 2301-2400 | `sta_rec_update_muru_info` (DL/UL OFDMA+MIMO)、`sta_rec_update_mu_edca` |
| 25 | 2401-2500 | `StaRecUpdateApPs`、`fill_key_install_cmd` (v1) |
| 26 | 2501-2600 | `fill_key_install_cmd_v2` (v2 with cipher-specific sizes)、`fill_key_install_uni_cmd_dynsize_check_v2`、`fill_key_install_uni_cmd_v2` |
| 27 | 2601-2700 | `StaRecUpdateSecKey`、`StaRecUpdateWtbl` 开始 (WTBL TLV 组装) |
| 28 | 2701-2800 | `StaRecUpdateWtbl` 续：BCMC/单播分支、wdev 类型判断 |
| 29 | 2801-2900 | `StaRecUpdateWtbl` 续：HT/VHT/BF/SMPS 标记 |
| 30 | 2901-3000 | `StaRecUpdateWtbl` TLV追加完成、`StaRecHandle[]` 表定义 |
| 31 | 3001-3100 | `CmdExtStaRecUpdate_ReSyncDelete`、`CmdExtStaRecUpdate` 开始 |
| 32 | 3101-3200 | `CmdExtStaRecUpdate` (主入口，含 retry 循环) |
| 33 | 3201-3300 | `CmdExtStaRecBaUpdate` |
| 34 | 3301-3400 | `CmdExtStaRecAADOmUpdate` (HTC_DECRYPT_IOT) |
| 35 | 3401-3500 | `CmdExtStaRecPsmUpdate`、`bssConnectOwnDev`、`bssUpdateBssInfoBasic` |
| 36 | 3501-3600 | `bssUpdateChannel`、`pmUpdateBssInfoPM` |
| 37 | 3601-3700 | `pmUpdateBssUapsd`、`bssUpdateRssiRmDetParams`、`bssUpdateExtBssInfo` |
| 38 | 3701-3800 | `bssUpdateBmcMngRate`、`bssUpdateSyncModeCtrl`、`bssUpdateRA`、`bss_update_hw_amsdu` |
| 39 | 3801-3900 | `bss_update_bss_color`、`bss_update_basic_he`、`bss_update_prot_info`、`bss_update_offload_bcn_csa` |
| 40 | 3901-4000 | `bss_update_offload_bcn_bcc`、`bss_update_offload_bcn_mbssid` |
| 41 | 4001-4100 | `bss_update_offload_bcn_content`、`bss_update_unsolicited_offload_pkt` 开始 |
| 42 | 4101-4200 | `bss_update_unsolicited_offload_pkt` 完、`bss_update_offload_bcn_btwt` |
| 43 | 4201-4300 | `bss_update_offload_pkt` 组装 |
| 44 | 4301-4400 | `bss_update_offload_pkt` 续 (6G/TWT)、`bss_update_11v_mbssid`、`bss_update_bcn_prot` |
| 45 | 4401-4500 | `bss_update_bcn_prot` 完、`bss_update_mld` (Wi-Fi 7 MLD)、`apfBssInfoTagHandle[]` 表 |
| 46 | 4501-4600 | `CmdSetSyncModeByBssInfoUpdate`、`CmdExtBssInfoUpdate` (主入口) |
| 47 | 4601-4700 | `CmdExtBssInfoUpdate` 完、`CmdExtSetTmrCR` |
| 48 | 4701-4800 | `CmdRxHdrTransUpdateRsp`、`CmdRxHdrTransUpdate`、`CmdRxHdrTransBLUpdateRsp`、`CmdAutoBATrigger` |
| 49 | 4801-4900 | `CmdAutoBATrigger` 完、`CmdMcastCloneEnable`、`CmdMcastAllowNonMemberEnable` (IGMP) |
| 50 | 4901-5000 | `CmdMcastEntryInsert`、`CmdMcastEntryDelete` |
| 51 | 5001-5100 | `CmdMcastEntryDenyList` (IGMP_SNOOPING_DENY_LIST)、`CmdMcastFloodingCIDR` |
| 52 | 5101-5200 | `CmdMcastAllowMwdsCloneEnable`、`CmdMcastPerBandSize` (IGMP_SNOOPING_OFFLOAD) |
| 53 | 5201-5300 | `CmdSetMcastEntryAgeOut`、`CmdGetMcastEntryTable`、`CmdExtEventIgmpMcastTableRsp` (IGMP_TVM_SUPPORT) |
| 54 | 5301-5400 | `CmdRxHdrTransBLUpdate`、`CmdExtGeneralTestRsp`、`CmdExtGeneralTestOn` (ERR_RECOVERY) |
| 55 | 5401-5500 | `CmdExtGeneralTestMode`、`CmdExtGeneralTestAPPWS` |
| 56 | 5501-5600 | `CmdExtSER`、`CmdExtCmdCfgUpdate` 开始 |
| 57 | 5601-5700 | `CmdExtCmdCfgUpdate` (HostReport/DropCtrl/AggAC/Cert/PowerBackoff/AckCts) |
| 58 | 5701-5788 | `CmdExtCmdCfgUpdate` 续 (RtsSigta/SchDet/RTS0Threshold)、`CmdExtCmdCfgReadCb`、`CmdExtCmdCfgRead` (文件结束) |

> 共 58 个读取段，每段约 100 行。每 300 行在读取过程中已实时报告进度。

---

## 3. 条件编译全分支表

以下为本文件中出现的所有条件编译宏及其影响范围：

### 3.1 功能使能宏

| 条件宏 | 出现行号 | 功能 | 影响代码块 |
|--------|----------|------|------------|
| `CONFIG_ATE` | 460, 666 | ATE 测试模式 | `EventExtCmdResult`, `CmdTxContinous`, `CmdTxTonePower` |
| `COEX_SUPPORT` | 669, 864 | 蓝牙/Wi-Fi 共存 | `AndesCoexOP`, `AndesCoexProtectionFrameOP`, `AndesCoexBSSInfo` |
| `RACTRL_FW_OFFLOAD_SUPPORT` | 1890, 1909, 3760 | 速率控制 FW 卸载 | `StaRecUpdateRa`, `StaRecUpdateRaUpdate`, `bssUpdateRA` |
| `TXBF_SUPPORT` | 1927, 1961, 2643, 2839, 2938 | 发送波束成形 | `StaRecUpdateBf`, `StaRecUpdateBfee`, WTBL_BF TLV 追加 |
| `DOT11_HE_AX` | 1944, 1960, 2183, 2406, 2997, 3519, 3796, 3855, 4143, 4484 | Wi-Fi 6 (HE) 支持 | HE info、MU-RU、MU-EDCA、BSS color、HE basic、offload bcn bcc、btwt |
| `DOT11_VHT_AC` | 2139, 2181, 2637, 2819, 2914, 2986 | Wi-Fi 5 (VHT) 支持 | VHT info、VHT TLV |
| `DOT11_N_SUPPORT` | 2112, 2137, 2634, 2789, 2834, 2892, 2985 | Wi-Fi 4 (HT) 支持 | HT info、HT TLV |
| `HW_TX_AMSDU_SUPPORT` | 1991, 2015, 2994, 3771, 4479 | 硬件 TX A-MSDU | `StaRecUpdateHwAmsdu`, `bss_update_hw_amsdu` |
| `CONFIG_AP_SUPPORT` | 1840, 2976, 3887, 4339, 4492 | AP 模式 | STA Rec AP PS、Bcn offload、ba |
| `CONFIG_STA_SUPPORT` | 1821, 1850, 2024, 2078, 3551, 3617, 3644 | STA 模式 | EDCA、ACM、PM、UAPSD、Roam |
| `VLAN_SUPPORT` | 2028, 2042, 2049 | VLAN 支持 | TX Proc VLAN 策略 |
| `APCLI_AS_WDS_STA_SUPPORT` | 2028, 2063, 2775 | AP-Client as WDS STA | 4地址模式 |
| `MBSS_AS_WDS_AP_SUPPORT` | 2028, 2063 | MBSS as WDS AP | Hdr Trans |
| `CONFIG_CSO_SUPPORT` | 2021, 2070 | Checksum Offload | TX Proc IP/TCP/UDP CSO |
| `HDR_TRANS_RX_SUPPORT` | 2781, 2788 | Rx Hdr Trans | TKIP Disable Rhtr |
| `A4_CONN` | 2769, 2774 | A4 连接 | Hdr Trans STA FD+TD |
| `MGMT_TXPWR_CTRL` | 1464, 1490 | 管理帧 TX 功率 | Tag 18 WTBL_RATE, Tag 19 WTBL_PWR_OFFSET |
| `CFG_BIG_ENDIAN` | 多处 | 大端字节序 | cpu2le32/cpu2le16 转换 |

### 3.2 特化功能宏

| 条件宏 | 出现行号 | 功能 |
|--------|----------|------|
| `IGMP_SNOOP_SUPPORT` | 4817 | IGMP 监听基本支持 |
| `IGMP_SNOOPING_NON_OFFLOAD` | 4845 | IGMP 非卸载模式 |
| `IGMP_SNOOPING_DENY_LIST` | 5017, 5067 | IGMP 拒绝列表 |
| `IGMP_SNOOPING_OFFLOAD` | 5116, 5197 | IGMP 卸载 |
| `IGMP_TVM_SUPPORT` | 5200, 5299 | IGMP TVM |
| `ERR_RECOVERY` | 5363, 5457 | 错误恢复框架 |
| `WIFI_MD_COEX_SUPPORT` | 5673, 5687 | 多设备共存 |
| `UAPSD_SUPPORT` | 3610, 3617 | U-APSD 支持 |
| `DOT11V_MBSSID_SUPPORT` | 3485, 3492, 3967, 4341, 4368, 4495 | 802.11v MBSSID |
| `BCN_PROTECTION_SUPPORT` | 4370, 4412, 4500 | Beacon 保护 (BIGTK) |
| `DOT11_EHT_BE` | 4429, 4434 | Wi-Fi 7 (EHT) MLD |
| `CONFIG_6G_SUPPORT` | 4060, 4141, 4188, 4240, 4320 | 6 GHz 支持 |
| `WIFI_TWT_SUPPORT` | 4144, 4171, 4192, 4251 | TWT 支持 |
| `HTC_DECRYPT_IOT` | 3265, 3338 | HTC Decrypt IOT |
| `WIFI_UNIFIED_COMMAND` | 326, 336, 349, 359, 1030, 1036, 2543, 2600 | 统一命令新路径 |
| `TX_AGG_ADJUST_WKR` | 1975, 1980 | TX Agg 调整 |
| `MAP_R2` | 2050, 2061 | MAP R2 规范 |

---

## 4. 调用链全景图：3 层架构

### 4.1 有源码标识

所有 `Andes*` 前缀函数均为 **MediaTek 有源码** 边界：

```
AndesAllocCmdMsg()        — 分配 cmd_msg 内存 (有源码)
AndesInitCmdMsg()         — 初始化消息头 (有源码)
AndesAppendCmdMsg()       — 追加 payload (有源码)
AndesAppendHeadCmdMsg()   — 在头部插入 (有源码)
AndesSendCmdMsg()         — ← 有源码：hdev_ctrl.c:147，12层到 writel
AndesFreeCmdMsg()         — 释放消息 (有源码)
```

### 4.2 完整函数调用链（按功能域分组）

#### 域 A：寄存器访问（行 24–365）

```
Linux IO 接口
  ├─ CmdIOWrite32(hdev_ctrl, Offset, Value)          [321]
  │   └─ If FW running → a. MtCmdMultipleMacRegAccessWrite / b. UniCmdMultipleMacRegAccessWrite
  │   └─ Else → CmdInitAccessRegWrite(ad, addr, data) [24]
  │              └─ AndesAllocCmdMsg -> AndesInitCmdMsg -> AndesAppendCmdMsg -> AndesSendCmdMsg
  └─ CmdIORead32(hdev_ctrl, Offset, Value)            [344]
      └─ If FW running → a. MtCmdMultipleMacRegAccessRead / b. UniCmdMultipleMacRegAccessRead
      └─ Else → CmdInitAccessRegRead(ad, addr, data)  [72]
                 └─ CmdInitAccessRegReadCb              [62]  ← 回调闭源
```

#### 域 B：ATE 测试（行 460–666, `#ifdef CONFIG_ATE`）

```
CmdTxContinous(pAd, PhyMode, BW, PriCh, Mcs, WFSel, onoff)  [476]
  └─ AndesAllocCmdMsg -> SET_CMD_ATTR_*(EXT_CMD_RF_TEST) -> AndesInitCmdMsg -> AndesAppendCmdMsg -> AndesSendCmdMsg
  └─ RSP → EventExtCmdResult                               [461]

CmdTxTonePower(pAd, type, dec)                               [607]
  └─ AndesAllocCmdMsg -> ... -> AndesSendCmdMsg
  └─ RSP → EventExtCmdResult
```

#### 域 C：Coexistence（行 669–864, `#ifdef COEX_SUPPORT`）

```
AndesCoexOP(pAd, Status)                                      [670]
  └─ AndesAllocCmdMsg -> EXT_CMD_BT_COEX -> -> AndesSendCmdMsg

AndesCoexProtectionFrameOP(pAd, Mode, Rate)                  [768]
  └─ AndesAllocCmdMsg -> EXT_CMD_BT_COEX -> -> AndesSendCmdMsg

AndesCoexBSSInfo(pAd, Enable, bQoS)                          [814]
  └─ AndesAllocCmdMsg -> EXT_CMD_BT_COEX -> -> AndesSendCmdMsg
```

#### 域 D：WTBL（Wireless Table，行 867–1601）

```
WtblTlvBufferAlloc / WtblTlvBufferAppend / WtblTlvBufferFree — 辅助函数 [868-916]
pTlvAppend — 通用 TLV 追加 [918]

CmdExtTlvBufferSend(pAd, ExtCmdType, pTlvBuffer, u4TlvLength) [955]
  └─ AndesAllocCmdMsg -> ... -> AndesSendCmdMsg

CmdExtWtblUpdate(pAd, u2WlanIdx, ucOperation, pBuffer, u4BufferLen) [1015]
  ├─ (WIFI_UNIFIED_COMMAND && uni_cmd_support) → UniCmdWtblUpdate()  [1034] ← 闭源分支
  └─ AndesAllocCmdMsg -> EXT_CMD_ID_WTBL_UPDATE -> AndesInitCmdMsg
     └─ TLV 循环 (Tag 0..19)  → AndesAppendCmdMsg -> AndesSendCmdMsg
     └─ RSP → CmdExtWtblUpdateCb                                   [992]

WtblDwQuery / WtblDwSet / WtblResetAndDWsSet — 快捷包装 [1536-1601]
  └─ → CmdExtWtblUpdate
```

#### 域 E：Device Info（行 1604–1812）

```
CmdExtDevInfoUpdate(pAd, OwnMacIdx, OwnMacAddr, BandIdx, Active, u8EnableFeature) [1733]
  └─ AndesAllocCmdMsg -> EXT_CMD_ID_DEVINFO_UPDATE -> AndesInitCmdMsg
  └─ call_fw_cmd_notifieriers(WO_CMD_DEV_INFO, ...)       [1806]  ← 通知框架
  └─ AndesAppendCmdMsg -> AndesSendCmdMsg
  └─ RSP → CmdExtDevInfoUpdateRsp                          [1610]
```

#### 域 F：STA Record（行 1814–3411）— 最大功能域

```
CmdExtStaRecUpdate(pAd, pStaRecCfg)                          [3076]  ← 主入口
  └─ AndesAllocCmdMsg -> EXT_CMD_STAREC_UPDATE -> AndesInitCmdMsg
  └─ 遍历 StaRecHandle[] 表 → 逐个调用 handler:
  │   ├─ StaRecUpdateBasic        [1816] → CMD_STAREC_COMMON_T
  │   ├─ StaRecUpdateRa           [1888] → RACTRL_FW_OFFLOAD_SUPPORT
  │   ├─ StaRecUpdateRaUpdate     [1907] → RACTRL_FW_OFFLOAD_SUPPORT
  │   ├─ StaRecUpdateBf           [1928] → TXBF_SUPPORT
  │   ├─ StaRecUpdateBfee         [1945] → TXBF_SUPPORT + DOT11_HE_AX
  │   ├─ StaRecUpdateAmsdu        [1963]
  │   ├─ StaRecUpdateHwAmsdu      [1992] → HW_TX_AMSDU_SUPPORT
  │   ├─ StaRecUpdateTxProc       [2017]
  │   ├─ StaRecUpdateHtInfo       [2113] → DOT11_N_SUPPORT
  │   ├─ StaRecUpdateVhtInfo      [2140] → DOT11_VHT_AC
  │   ├─ sta_rec_update_he_info   [2184] → DOT11_HE_AX
  │   ├─ sta_rec_update_muru_info [2266] → DOT11_HE_AX
  │   ├─ sta_rec_update_mu_edca   [2376] → DOT11_HE_AX
  │   ├─ StaRecUpdateApPs         [2410]
  │   ├─ StaRecUpdateSecKey       [2602]
  │   └─ StaRecUpdateWtbl         [2626]
  └─ call_fw_cmd_notifieriers(WO_CMD_STA_REC, ...)         [3159]
  └─ AndesSendCmdMsg
  └─ RSP → CmdExtStaRecUpdateRsp / CmdExtStaRecInsertRsp / CmdExtStaRecDeleteRsp

CmdExtStaRecBaUpdate(pAd, StaRecBaCfg)                      [3183]  ← BA 单独入口
CmdExtStaRecAADOmUpdate(pAd, Wcid, AadOm)                   [3266]  ← HTC_DECRYPT_IOT
CmdExtStaRecPsmUpdate(pAd, Wcid, Psm)                       [3340]
```

#### 域 G：BSS Info（行 3413–4623）

```
CmdExtBssInfoUpdate(pAd, bss_info)                          [4551]  ← 主入口
  └─ AndesAllocCmdMsg -> EXT_CMD_ID_BSSINFO_UPDATE -> AndesInitCmdMsg
  └─ 遍历 apfBssInfoTagHandle[] 表 → 逐个调用 handler:
  │   ├─ bssConnectOwnDev         [3413] → BSS_INFO_OWN_MAC
  │   ├─ bssUpdateBssInfoBasic    [3446] → BSS_INFO_BASIC
  │   ├─ bssUpdateChannel         [3502] → BSS_INFO_RF_CH
  │   ├─ pmUpdateBssInfoPM        [3546] → BSS_INFO_PM (CONFIG_STA_SUPPORT)
  │   ├─ pmUpdateBssUapsd         [3596] → BSS_INFO_UAPSD
  │   ├─ bssUpdateRssiRmDetParams [3634] → BSS_INFO_ROAM_DETECTION
  │   ├─ bssUpdateExtBssInfo      [3668] → BSS_INFO_EXT_BSS
  │   ├─ bssUpdateBmcMngRate      [3696] → BSS_INFO_BROADCAST_INFO
  │   ├─ bssUpdateSyncModeCtrl    [3730] → BSS_INFO_SYNC_MODE
  │   ├─ bssUpdateRA              [3755] → BSS_INFO_RA (RACTRL_FW_OFFLOAD_SUPPORT)
  │   ├─ bss_update_hw_amsdu      [3772] → HW_TX_AMSDU_SUPPORT
  │   ├─ bss_update_bss_color     [3797] → DOT11_HE_AX
  │   ├─ bss_update_basic_he      [3820] → DOT11_HE_AX
  │   ├─ bss_update_prot_info     [3857]
  │   ├─ bss_update_offload_pkt   [4174] → CONFIG_AP_SUPPORT
  │   ├─ bss_update_11v_mbssid    [4342] → DOT11V_MBSSID_SUPPORT
  │   ├─ bss_update_bcn_prot      [4371] → BCN_PROTECTION_SUPPORT
  │   └─ bss_update_mld           [4414]
  └─ call_fw_cmd_notifieriers(WO_CMD_BSS_INFO, ...)         [4616]
  └─ AndesSendCmdMsg
```

#### 域 H：Timer / RX Header Trans / Auto BA（行 4625–4815）

```
CmdExtSetTmrCR(pAd, enable, BandIdx)                        [4625]
CmdRxHdrTransUpdate(pAd, En, ...)                           [4717]
CmdAutoBATrigger(pAd, Enable, Timeout)                      [4782]
```

#### 域 I：IGMP / Multicast（行 4817–5299）

```
CmdMcastCloneEnable(pAd, Enable, band_idx, omac_idx)        [4818] ← IGMP_SNOOP_SUPPORT
CmdMcastAllowNonMemberEnable(pAd, Msg_type, Enable)         [4863]
CmdMcastEntryInsert(pAd, GrpAddr, BssIdx, ...)              [4903]
CmdMcastEntryDelete(pAd, GrpAddr, BssIdx, ...)              [4960]
CmdMcastEntryDenyList(pAd, BssIdx, ...)                     [5018] ← IGMP_SNOOPING_DENY_LIST
CmdMcastFloodingCIDR(pAd, ...)                              [5070]
CmdMcastAllowMwdsCloneEnable(pAd, ...)                      [5117] ← IGMP_SNOOPING_OFFLOAD
CmdMcastPerBandSize(pAd, ...)                               [5157]
CmdSetMcastEntryAgeOut(pAd, ...)                            [5201] ← IGMP_TVM_SUPPORT
CmdGetMcastEntryTable(pAd, ...)                             [5243]
CmdExtEventIgmpMcastTableRsp(msg, Data, Len)                [5284]  ← 回调
```

#### 域 J：General Test / SER / Config（行 5303–5788）

```
CmdRxHdrTransBLUpdate(pAd, Index, En, EthType)              [5303]
CmdExtGeneralTestOn(pAd, enable)                            [5365] ← ERR_RECOVERY
CmdExtGeneralTestMode(pAd, mode, submode)                   [5410]
CmdExtGeneralTestAPPWS(pAd, action)                         [5459]
CmdExtSER(pAd, action, ser_set, dbdc_idx)                   [5500]
CmdExtCmdCfgUpdate(pAd, wdev, eFeature, param)              [5547]
CmdExtCmdCfgRead(pAd, wdev, Type, Value)                    [5744]
```

---

## 5. 关键设计模式与路由图

### 5.1 命令构造模板

所有 Cmd 函数均遵循同一模板：

```c
INT32 CmdXxx(RTMP_ADAPTER *pAd, ...args...)
{
    struct cmd_msg *msg = NULL;
    struct _CMD_ATTRIBUTE attr = {0};
    INT32 ret = 0;
    // 1. 分配消息
    msg = AndesAllocCmdMsg(pAd, sizeof(payload_struct));
    if (!msg) { ret = NDIS_STATUS_RESOURCES; goto error; }

    // 2. 设置属性
    SET_CMD_ATTR_MCU_DEST(attr, HOST2N9);      // MCU 目标: N9 (Andes core)
    SET_CMD_ATTR_TYPE(attr, ...);              // 命令类型
    SET_CMD_ATTR_EXT_TYPE(attr, ...);          // 扩展命令 ID
    SET_CMD_ATTR_CTRL_FLAGS(attr, ...);        // 控制标志
    SET_CMD_ATTR_RSP_WAIT_MS_TIME(attr, 0);    // 等待时间
    SET_CMD_ATTR_RSP_EXPECT_SIZE(attr, ...);   // 期望响应大小
    SET_CMD_ATTR_RSP_WB_BUF_IN_CALBK(attr, ...); // 写回缓冲区
    SET_CMD_ATTR_RSP_HANDLER(attr, XxxRsp);    // 响应回调
    AndesInitCmdMsg(msg, attr);

    // 3. 填充 payload 并追加
    os_zero_mem(&payload, sizeof(payload));
    payload.field = value;
    AndesAppendCmdMsg(msg, (char *)&payload, sizeof(payload));

    // 4. 发送
    call_fw_cmd_notifieriers(WO_CMD_XXX, pAd, msg->net_pkt);  // 通知框架（选择性）
    ret = AndesSendCmdMsg ← 有源码：hdev_ctrl.c:147 → 12层到 writel

error:
    return ret;
}
```

### 5.2 MCU 目标路由

```
SET_CMD_ATTR_MCU_DEST(attr, HOST2N9)    → 发送至 N9 (Andes Core，Wi-Fi主MCU)  — 绝大多数
SET_CMD_ATTR_MCU_DEST(attr, HOST2CR4)   → 发送至 CR4 (网络协处理器)           — IGMP/组播/部分BA
```

### 5.3 控制标志路由

| 标志 | 语义 | 使用场景 |
|------|------|----------|
| `INIT_CMD_SET` | 纯设置，无响应 | 写寄存器、共存、基本配置 |
| `INIT_CMD_SET_AND_WAIT_RETRY_RSP` | 设置+等待重试响应 | WTBL更新、BSS更新、STAREC |
| `INIT_CMD_QUERY_AND_WAIT_RETRY_RSP` | 查询+等待重试响应 | 寄存器读、WTBL查询 |
| `INIT_LEN_VAR_CMD_SET_AND_WAIT_RETRY_RSP` | 变长设置+等待 | STAREC/BSSINFO 批量TLV更新 |
| `INIT_CMD_QUERY_AND_WAIT_RSP` | 查询+等待响应 | IGMP 表查询 |
| `INIT_CMD_NA_AND_WAIT_RETRY_RSP` | 无额外动作+等待 | HIF Loopback |

### 5.4 通知框架（`call_fw_cmd_notifieriers`）

命令发送前可能调用此函数，注册的 WO_CMD 类型：

| WO_CMD 类型 | 调用位置 | 用途 |
|-------------|----------|------|
| `WO_CMD_STA_REC` | line 1517, 3159, 3256 | STA Record 更新前通知 |
| `WO_CMD_DEV_INFO` | line 1806 | Device Info 更新前通知 |
| `WO_CMD_BSS_INFO` | line 4543, 4616 | BSS Info 更新前通知 |

---

## 6. 汇总表

### 6.1 命令函数统计

| 函数 | 行号 | MCU 目标 | 类型 | 扩展类型 | 控制标志 | 响应回调 |
|------|------|----------|------|----------|----------|----------|
| `CmdInitAccessRegWrite` | 24 | HOST2N9 | INIT_CMD_ACCESS_REG | EXT_CMD_NA | SET | NULL |
| `CmdInitAccessRegRead` | 72 | HOST2N9 | INIT_CMD_ACCESS_REG | EXT_CMD_NA | QUERY_AND_WAIT_RETRY_RSP | `CmdInitAccessRegReadCb` |
| `CmdHIFLoopbackReq` | 130 | HOST2N9 | MT_HIF_LOOPBACK | EXT_CMD_NA | NA_AND_WAIT_RETRY_RSP | `CmdHIFLoopbackRsp` |
| `CmdChPrivilege` | 169 | HOST2N9 | CMD_CH_PRIVILEGE | EXT_CMD_NA | SET | NULL |
| `CmdAccessRegWrite` | 236 | HOST2N9 | CMD_ACCESS_REG | EXT_CMD_NA | SET | NULL |
| `CmdAccessRegRead` | 284 | HOST2N9 | CMD_ACCESS_REG | EXT_CMD_NA | QUERY_AND_WAIT_RETRY_RSP | `CmdAccessRegReadCb` |
| `CmdExtRtsThenCtsRetryCnt` | 387 | HOST2N9 | EXT_CID | EXT_CMD_ID_RTS_THEN_CTS | SET | NULL |
| `CmdNicCapability` | 431 | HOST2N9 | EXT_CID | EXT_CMD_NIC_CAPABILITY | QUERY_AND_WAIT_RETRY_RSP | `EventExtNicCapability` |
| `CmdTxContinous` | 476 | HOST2N9 | EXT_CID | EXT_CMD_RF_TEST | SET_AND_WAIT_RETRY_RSP | `EventExtCmdResult` |
| `CmdTxTonePower` | 607 | HOST2N9 | EXT_CID | EXT_CMD_RF_TEST | SET_AND_WAIT_RETRY_RSP | `EventExtCmdResult` |
| `CmdExtTlvBufferSend` | 955 | HOST2N9 | EXT_CID | dynamic | SET_AND_WAIT_RETRY_RSP | `CmdExtTlvUpdateRsp` |
| `CmdExtWtblUpdate` | 1015 | HOST2N9 | EXT_CID | EXT_CMD_ID_WTBL_UPDATE | SET_AND_WAIT_RETRY_RSP | `CmdExtWtblUpdateCb` |
| `CmdExtDevInfoUpdate` | 1733 | HOST2N9 | EXT_CID | EXT_CMD_ID_DEVINFO_UPDATE | LEN_VAR_CMD_SET_AND_WAIT_RETRY_RSP | `CmdExtDevInfoUpdateRsp` |
| `CmdExtStaRecUpdate` | 3076 | HOST2N9 | EXT_CID | EXT_CMD_STAREC_UPDATE | LEN_VAR_CMD_SET_AND_WAIT_RETRY_RSP | 条件选择 |
| `CmdExtStaRecBaUpdate` | 3183 | HOST2N9 | EXT_CID | EXT_CMD_STAREC_UPDATE | LEN_VAR_CMD_SET_AND_WAIT_RETRY_RSP | `CmdExtStaRecUpdateRsp` |
| `CmdExtStaRecAADOmUpdate` | 3266 | HOST2N9 | EXT_CID | EXT_CMD_STAREC_UPDATE | LEN_VAR_CMD_SET_AND_WAIT_RETRY_RSP | `CmdExtStaRecUpdateRsp` |
| `CmdExtStaRecPsmUpdate` | 3340 | HOST2N9 | EXT_CID | EXT_CMD_STAREC_UPDATE | LEN_VAR_CMD_SET_AND_WAIT_RETRY_RSP | `CmdExtStaRecUpdateRsp` |
| `CmdExtBssInfoUpdate` | 4551 | HOST2N9 | EXT_CID | EXT_CMD_ID_BSSINFO_UPDATE | LEN_VAR_CMD_SET_AND_WAIT_RETRY_RSP | `CmdExtBssInfoUpdateRsp` |
| `CmdSetSyncModeByBssInfoUpdate` | 4509 | HOST2N9 | EXT_CID | EXT_CMD_ID_BSSINFO_UPDATE | SET_AND_WAIT_RETRY_RSP | `CmdExtBssInfoUpdateRsp` |
| `CmdExtSetTmrCR` | 4625 | HOST2N9 | EXT_CID | EXT_CMD_ID_TMR_CTRL | SET | NULL |
| `CmdRxHdrTransUpdate` | 4717 | HOST2N9 | EXT_CID | EXT_CMD_ID_RX_HDR_TRANS | SET_AND_WAIT_RETRY_RSP | `CmdRxHdrTransUpdateRsp` |
| `CmdAutoBATrigger` | 4782 | **HOST2CR4** | EXT_CID | EXT_CMD_ID_AUTO_BA | SET | NULL |
| `CmdMcastCloneEnable` | 4818 | **HOST2CR4** | EXT_CID | EXT_CMD_ID_MCAST_CLONE | SET | NULL |
| `CmdMcastAllowNonMemberEnable` | 4863 | **HOST2CR4** | EXT_CID | EXT_CMD_ID_IGMP_CMD | SET | NULL |
| `CmdMcastEntryInsert` | 4903 | **HOST2CR4** | EXT_CID | EXT_CMD_ID_MULTICAST_ENTRY_INSERT | SET | NULL |
| `CmdMcastEntryDelete` | 4960 | **HOST2CR4** | EXT_CID | EXT_CMD_ID_MULTICAST_ENTRY_DELETE | SET | NULL |
| `CmdMcastEntryDenyList` | 5018 | **HOST2CR4** | EXT_CID | EXT_CMD_ID_MULTICAST_SN_DENY_LIST | SET | NULL |
| `CmdMcastFloodingCIDR` | 5070 | **HOST2CR4** | EXT_CID | EXT_CMD_ID_IGMP_FLOODING_CMD | SET | NULL |
| `CmdMcastAllowMwdsCloneEnable` | 5117 | **HOST2CR4** | EXT_CID | EXT_CMD_ID_IGMP_MWDS_CLONE_CMD | SET | NULL |
| `CmdMcastPerBandSize` | 5157 | **HOST2CR4** | EXT_CID | EXT_CMD_ID_IGMP_PER_BAND_SIZE_CMD | SET | NULL |
| `CmdSetMcastEntryAgeOut` | 5201 | **HOST2CR4** | EXT_CID | EXT_CMD_ID_IGMP_MULTICAST_SET_GET | SET | NULL |
| `CmdGetMcastEntryTable` | 5243 | **HOST2CR4** | EXT_CID | EXT_CMD_ID_IGMP_MULTICAST_SET_GET | QUERY_AND_WAIT_RSP | `CmdExtEventIgmpMcastTableRsp` |
| `CmdRxHdrTransBLUpdate` | 5303 | HOST2N9 | EXT_CID | EXT_CMD_ID_RX_HDR_TRANS | SET_AND_WAIT_RETRY_RSP | `CmdRxHdrTransBLUpdateRsp` |
| `CmdExtGeneralTestOn` | 5365 | HOST2N9 | EXT_CID | EXT_CMD_ID_GENERAL_TEST | SET_AND_WAIT_RETRY_RSP | `CmdExtGeneralTestRsp` |
| `CmdExtGeneralTestMode` | 5410 | HOST2N9 | EXT_CID | EXT_CMD_ID_GENERAL_TEST | SET_AND_WAIT_RETRY_RSP | `CmdExtGeneralTestRsp` |
| `CmdExtGeneralTestAPPWS` | 5459 | HOST2N9 | EXT_CID | EXT_CMD_ID_GENERAL_TEST | SET_AND_WAIT_RETRY_RSP | `CmdExtGeneralTestRsp` |
| `CmdExtSER` | 5500 | HOST2N9 | EXT_CID | EXT_CMD_ID_SER | SET | NULL |
| `CmdExtCmdCfgUpdate` | 5547 | HOST2N9 | EXT_CID | EXT_CMD_ID_CFG | SET | NULL |
| `CmdExtCmdCfgRead` | 5744 | HOST2N9 | EXT_CID | EXT_CMD_ID_CFG_RD | QUERY_AND_WAIT_RETRY_RSP | `CmdExtCmdCfgReadCb` |

### 6.2 条件编译覆盖统计

| 条件宏 | 活跃代码块数 | 影响行数 |
|--------|-------------|----------|
| `CFG_BIG_ENDIAN` | ~40+ 处 | ~350+ |
| `DOT11_HE_AX` | 14 处 | ~380 |
| `DOT11_N_SUPPORT` | 8 处 | ~110 |
| `TXBF_SUPPORT` | 7 处 | ~70 |
| `CONFIG_STA_SUPPORT` | 7 处 | ~80 |
| `CONFIG_AP_SUPPORT` | 5 处 | ~60 |
| `DOT11_VHT_AC` | 5 处 | ~50 |
| `CONFIG_ATE` | 3 处 | ~205 |
| `COEX_SUPPORT` | 3 处 | ~195 |
| `IGMP_SNOOP_SUPPORT` | 4 处 | ~480 |
| `HW_TX_AMSDU_SUPPORT` | 4 处 | ~40 |
| `WIFI_UNIFIED_COMMAND` | 3 处 | ~30 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | 3 处 | ~25 |
| `ERR_RECOVERY` | 3 处 | ~95 |
| `DOT11V_MBSSID_SUPPORT` | 3 处 | ~50 |
| `BCN_PROTECTION_SUPPORT` | 2 处 | ~40 |
| `CONFIG_6G_SUPPORT` | 3 处 | ~80 |
| 其他 | 每宏 1-2 处 | 各 10-40 |

### 6.3 有源码总汇

所有本文件调用的闭源 (`Andes*`) 函数：

| 有源码函数 | 本文件中被调用次数 | 作用 |
|----------|-------------------|------|
| `AndesAllocCmdMsg` | 37 次 | 分配命令消息 |
| `AndesInitCmdMsg` | 37 次 | 初始化命令属性 |
| `AndesAppendCmdMsg` | 数十次 | 追加 payload 数据 |
| `AndesAppendHeadCmdMsg` | 2 次 | 头部插入 (STAREC Update) |
| `AndesSendCmdMsg` | 37 次 | **发送至 MCU 并等待** |
| `AndesFreeCmdMsg` | 1 次 | 错误路径释放 (line 1524) |

另外调用的跨层有源码函数：
- `hc_get_mcu_ctrl`
- `hc_get_hdev_privdata`
- `hc_get_chip_cap`
- `HcGetBandByWdev`
- `HcGetBssMld`
- `UniCmdWtblUpdate` (WIFI_UNIFIED_COMMAND)
- `UniCmdMultipleMacRegAccessWrite/Read`
- `chip_fill_key_install_cmd`

---

## 7. 追溯结论

1. **文件性质**: fw_cmd.c 是 mt_wifi 驱动的**MCU 命令构造/发送层**，将所有 host 侧请求封装为标准消息格式发送给内部 MCU (N9/CR4)。

2. **有源码明确**: 所有 `Andes*` 前缀函数构成不可穿透的有源码。有源码函数提供 6 个操作原语（alloc/init/append/appendHead/send/free），本文件在此基础上构建了约 37 个具体命令函数。

3. **两阶段命令路径**:
   - **初始阶段** (`FWDL_STAGE_FW_RUNNING` 之前): 使用 `CmdInitAccessReg*` 直接访问寄存器
   - **运行时阶段**: 使用 `CmdAccessReg*` 或更上层 `CmdIORead32/CmdIOWrite32` 统一接口

4. **WIFI_UNIFIED_COMMAND 分支**: 为较新固件提供替代路径（`UniCmd*`），在 3 个关键函数中可见：`CmdIOWrite32`/`CmdIORead32`/`CmdExtWtblUpdate`。

5. **两个 MCU 目标**:
   - **HOST2N9** (Andes N9): Wi-Fi 主控，绝大多数命令
   - **HOST2CR4** (Cortex-R4): 网络协处理器，IGMP/组播/BA 命令

6. **命令类型**: 几乎全部使用 `EXT_CID` 扩展命令类型，通过 `EXT_CMD_*` 枚举标识具体命令，形成统一扩展命令框架。

7. **通知机制**: `call_fw_cmd_notifieriers` 在 3 类命令前注册通知 (WO_CMD_STA_REC / WO_CMD_DEV_INFO / WO_CMD_BSS_INFO)。

---

*报告完成。文件共 5788 行，分为 58 个读取段，36 个命令函数，40+ 条件编译分支，7 个闭源原语。*
