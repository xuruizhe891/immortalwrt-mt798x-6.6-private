# 全链追溯：`hw_ctrl_cmd.c` → 有源码

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hw_ctrl_cmd.c`
**全长**: 1500 行
**日期**: 2026-07-11

---

## 1. 文件总体结构

| 行区间 | 内容 | 公开符号数量 |
|---|---|---|
| L1-17 | 文件头、版权、`#include "rt_config.h"` | - |
| L19-21 | `extern NDIS_STATUS HwCtrlEnqueueCmd()` 声明 | 1 extern |
| L25-71 | 内部辅助：`HW_CTRL_BASIC_ENQ` 函数 + 3 个宏 | 1 static func + 3 macros |
| L75-115 | PCI/RBUS 排除分支 + `CONFIG_AP_SUPPORT` + LED 操作 | 4 funcs |
| L128-192 | `CONFIG_STA_SUPPORT` 电源管理 + `HOST_RESUME_DONE_ACK_SUPPORT` | 6 funcs |
| L194-282 | 温度/射频开关/TSF/预配置 | 7 funcs |
| L284-411 | 条件编译：`LINK_TEST`, `MBO`, `GREENAP`, `PCIE_ASPM`, `TWT`, 管理帧卸载 | 8 funcs |
| L414-520 | 计数器/信道统计/安全/Key/BCN offload | 10 funcs |
| L521-733 | 4Addr HDR/BCN offload/Frame offload/BSSINFO/DSCB/EHT/AT2LM/NT2LM/Reconfig | 11 funcs |
| L735-810 | BA Record/`ERR_RECOVERY`/SER | 4 funcs |
| L812-905 | VOW/DWRR/热保护/PER/RSSI/ETSI RX Blocker | 7 funcs |
| L907-1026 | NICUpdateRawCounters/DynamicTxRate/Slottime/TX Burst/FTM | 6 funcs |
| L1028-1155 | Part WMM/VOW QoS/PBC/RTS Threshold/Protect | 5 funcs |
| L1205-1380 | WIFISYS 系列（open/close/linkup/linkdown/peer_update/RA_update）+ NF/CSI/WA Query/WiFi-MD Coex | 13 funcs |
| L1392-1500 | IGMP Snoop/Mcast/QoS R3/RX Filter/SNR/VLAN | 7 funcs |

---

## 2. 所有公开导出函数清单（调用链入口）

所有函数均定义在 `hw_ctrl_cmd.c` 中，对外暴露供上层模块调用。下表按功能域分组：

### 2.1 射频（Radio）管理

| # | 函数名 | 行号 | 条件编译 | CmdType | CmdId |
|---|---|---|---|---|---|
| 1 | `RTMP_AP_ADJUST_EXP_ACK_TIME` | L81 | CONFIG_AP_SUPPORT | RADIO | AP_ADJUST_EXP_ACK_TIME |
| 2 | `RTMP_AP_RECOVER_EXP_ACK_TIME` | L87 | CONFIG_AP_SUPPORT | RADIO | AP_RECOVER_EXP_ACK_TIME |
| 3 | `RTMP_GET_TEMPERATURE` | L194 | - | RADIO | GET_TEMPERATURE |
| 4 | `RTMP_RADIO_ON_OFF_CTRL` | L206 | - | RADIO | RADIO_ON_OFF |
| 5 | `RTMP_FREE_RRO_SETBL` | L218 | - | RADIO | FREE_RRO_SETBL |
| 6 | `RTMP_SET_PRECFG_CMD` | L224 | PRE_CFG_SUPPORT | RADIO | SET_PRECFG_CMD |
| 7 | `HW_GET_TSF` | L237 | - | RADIO | GET_TSF |
| 8 | `HW_GET_TSF_DIFF` | L259 | - | RADIO | GET_TSF_DIFF |
| 9 | `RTMP_AUTO_LINK_TEST` | L285 | LINK_TEST_SUPPORT | RADIO | AUTO_LINK_TEST |
| 10 | `RTMP_BSS_TERMINATION` | L298 | MBO_SUPPORT | RADIO | BSS_TERMINATION |
| 11 | `RTMP_GREENAP_ON_OFF_CTRL` | L309 | GREENAP_SUPPORT | RADIO | GREENAP_ON_OFF |
| 12 | `RTMP_UPDATE_RAW_COUNTER` | L414 | - | RADIO | UPDATE_DAW_COUNTER |
| 13 | `RTMP_UPDATE_MIB_COUNTER` | L420 | - | RADIO | UPDATE_MIB_COUNTER |
| 14 | `RTMP_UPDATE_CHANNEL_STATS` | L428 | ZERO_PKT_LOSS_SUPPORT | RADIO | UPDATE_CHANNEL_STATS |
| 15 | `HANDLE_NULL_ACK_EVENT` | L435 | ZERO_PKT_LOSS_SUPPORT | RADIO | HANDLE_NULL_ACK_EVENT |
| 16 | `HANDLE_STA_NULL_ACK_TIMEOUT` | L444 | ZERO_PKT_LOSS_SUPPORT | RADIO | HANDLE_STA_NULL_ACK_TIMEOUT |
| 17 | `RTMP_UPDATE_CHANNEL_INFO` | L453 | - | RADIO | UPDATE_CHANNEL_INFO |
| 18 | `RTMP_SMART_CARRIER_SENSE` | L460 | - | RADIO | SMART_CARRIER_SENSE |
| 19 | `RTMP_FWLog2Host` | L467 | - | RADIO | FWLog2Host |
| 20 | `RTMP_SET_RRO_RECOVER` | L477 | - | RADIO | SET_RRO_RECOVER |
| 21 | `RTMP_GET_ALL_STA_STATS` | L484 | - | RADIO | ALL_STA_STATS |
| 22 | `HW_SET_BCN_OFFLOAD` | L533 | MT_MAC | RADIO | SET_BCN_OFFLOAD |
| 23 | `HW_SET_FRAME_OFFLOAD` | L557 | MT_MAC | RADIO | SET_FRAME_OFFLOAD |
| 24 | `HW_UPDATE_BSSINFO` | L609 | MT_MAC | RADIO | UPDATE_BSSINFO |
| 25 | `HW_UPDATE_DSCBINFO` | L617 | DOT11_EHT_BE | RADIO | DSCB_UPDATE |
| 26 | `HW_GET_AT2LM_RES` | L643 | DOT11_EHT_BE | RADIO | AT2LM_RES |
| 27 | `HW_SET_NT2LM` | L670 | DOT11_EHT_BE | RADIO | NT2LM |
| 28 | `HW_SET_RECONFIG_TMR` | L691 | DOT11_EHT_BE | RADIO | RECONFIG_TMR |
| 29 | `HW_REQ_RECONFIG_RM_LINK` | L713 | DOT11_EHT_BE | RADIO | RECONFIG_RM_LINK |
| 30 | `HW_SET_BA_REC` | L735 | MT_MAC | RADIO | SET_BA_REC |
| 31 | `HW_UPDATE_BSSINFO`（2nd） | L1192 | DOT11_HE_AX | RADIO | UPDATE_BSSINFO |
| 32 | `RTMP_HANDLE_PRETBTT_INT_EVENT` | L495 | MT_MAC | → `UpdateBeaconHandler` 直接调用 |
| 33 | `HW_SET_SLOTTIME` | L954 | - | RADIO | SET_SLOTTIME |
| 34 | `HW_SET_TX_BURST` | L965 | - | RADIO | SET_TX_BURST |
| 35 | `HW_SET_FTM_CHANNEL` | L990 | FTM_SUPPORT | RADIO | FTM_SET_CHANNEL |
| 36 | `HW_SET_FTM_MC_BURST` | L1010 | FTM_SUPPORT | RADIO | FTM_SET_MC_BURST |
| 37 | `HW_SET_VOW_SCHEDULE_CTRL` | L1048 | VOW_SUPPORT | RADIO | SET_VOW_SCHEDULE_CTRL |
| 38 | `HW_BEACON_UPDATE` | L1108 | - | RADIO | UPDATE_BEACON |
| 39 | `HW_SET_PROTECT`（PROT_PROTOCOL） | L1157 | - | PROTECT | HT_PROTECT |
| 40 | `HW_NF_UPDATE` | L1336 | NF_SUPPORT_V2 | RADIO | GET_NF_BY_FW |
| 41 | `HW_WIFI_COEX_APCCCI2FW` | L1345 | WIFI_MD_COEX_SUPPORT | RADIO | WIFI_COEX_APCCCI2FW |
| 42 | `HW_QUERY_LTE_SAFE_CHANNEL` | L1353 | WIFI_MD_COEX_SUPPORT | RADIO | QUERY_LTE_SAFE_CHANNEL |
| 43 | `HW_CSI_CTRL` | L1364 | CFG_SUPPORT_CSI | RADIO | GET_CSI_RAW_DATA |
| 44 | `HW_RX_FILTER_CTRL` | L1475 | - | RADIO | SET_RX_FILTER_CNTL |
| 45 | `HW_GET_STA_SNR` | L1481 | - | RADIO | GET_STA_SNR |

### 2.2 外设（Peripheral）

| # | 函数名 | 行号 | 条件编译 | CmdType | CmdId |
|---|---|---|---|---|---|
| 46 | `RTMP_SET_LED_STATUS` | L96 | !PCI/!RBUS | PERIPHERAL | SET_LED_STATUS |
| 47 | `RTMP_SET_LED` | L106 | !PCI/!RBUS | PERIPHERAL | LED_WPS_MODE10 |
| 48 | `RTMP_LED_GPIO_MAP` | L117 | - | PERIPHERAL | LED_GPIO_MAP |

### 2.3 电源管理（PS）

| # | 函数名 | 行号 | 条件编译 | CmdType | CmdId |
|---|---|---|---|---|---|
| 49 | `RTMP_PWR_MGT_BIT_WIFI` | L129 | CONFIG_STA_SUPPORT | PS | PWR_MGT_BIT_WIFI |
| 50 | `HW_ENTER_PS_NULL` | L143 | CONFIG_STA_SUPPORT | PS | ENTER_PS_NULL |
| 51 | `RTMP_FORCE_WAKEUP` | L156 | CONFIG_STA_SUPPORT | PS | FORCE_WAKE_UP |
| 52 | `RTMP_SLEEP_FORCE_AUTO_WAKEUP` | L170 | CONFIG_STA_SUPPORT | PS | FORCE_SLEEP_AUTO_WAKEUP |
| 53 | `rtmp_host_resume_done_ack` | L186 | HOST_RESUME_DONE_ACK_SUPPORT | PS | HOST_RESUME_DONE_ACK |
| 54 | `rtmp_pcie_aspm_dym_ctrl` | L322 | PCIE_ASPM_DYM_CTRL_SUPPORT | PS | PCIE_ASPM_DYM_CTRL |
| 55 | `rtmp_twt_agrt_update` | L348 | DOT11_HE_AX+WIFI_TWT_SUPPORT | → 直接调用 `asic_twt_agrt_update()` |
| 56 | `rtmp_twt_agrt_update_by_cmd_task` | L355 | DOT11_HE_AX+WIFI_TWT_SUPPORT | PS | TWT_AGRT_UPDATE |
| 57 | `rtmp_twt_agrt_mgmt` | L368 | DOT11_HE_AX+WIFI_TWT_SUPPORT | → 直接调用 `asic_twt_agrt_mgmt()` |
| 58 | `rtmp_mgmt_frame_offload` | L376 | DOT11_HE_AX+WIFI_TWT_SUPPORT | → 直接调用 `asic_twt_mgmt_frame_offload()` |
| 59 | `NICUpdateRawCountersNew` | L924 | - | PS | PERODIC_CR_ACCESS_NIC_UPDATE_RAW_COUNTERS |
| 60 | `MlmeDynamicTxRateSwitchingNew` | L944 | CONFIG_STA_SUPPORT | PS | PERODIC_CR_ACCESS_MLME_DYNAMIC_TX_RATE_SWITCHING |

### 2.4 安全（Security）

| # | 函数名 | 行号 | 条件编译 | CmdType | CmdId |
|---|---|---|---|---|---|
| 61 | `HW_ADDREMOVE_KEYTABLE` | L500 | MT_MAC | SECURITY | ADDREMOVE_ASIC_KEY |

### 2.5 HT Cap / WCID

| # | 函数名 | 行号 | 条件编译 | CmdType | CmdId |
|---|---|---|---|---|---|
| 62 | `HW_SET_DEL_ASIC_WCID` | L505 | MT_MAC | HT_CAP | DEL_ASIC_WCID |
| 63 | `HW_SET_ASIC_WCID_AAD_OM` | L514 | HTC_DECRYPT_IOT | HT_CAP | SET_ASIC_AAD_OM |
| 64 | `HW_SET_ASIC_WCID_4ADDR_HDR_TRANS` | L524 | MBSS_AS_WDS_AP_SUPPORT\|APCLI_AS_WDS_STA_SUPPORT | RADIO | UPDATE_4ADDR_HDR_TRANS |

### 2.6 WMM / QoS

| # | 函数名 | 行号 | 条件编译 | CmdType | CmdId |
|---|---|---|---|---|---|
| 65 | `HW_SET_PART_WMM_PARAM` | L1028 | - | WMM | PART_SET_WMM |
| 66 | `HW_UPDATE_QOS_PARAM` | L1078 | DABS_QOS | WMM | SET_DEL_QOS |
| 67 | `HW_SET_PBC_CTRL` | L1128 | PKT_BUDGET_CTRL_SUPPORT | WMM | PBC_CTRL |
| 68 | `HW_UPDATE_QOS_CHARA_IE` | L1457 | QOS_R3 | WMM | SET_QOS_CHARACTERISTICS_IE |

### 2.7 VOW（VoW DWRR）

| # | 函数名 | 行号 | 条件编译 | CmdType | CmdId |
|---|---|---|---|---|---|
| 69 | `RTMP_SET_STA_DWRR` | L812 | - | RADIO | SET_STA_DWRR |
| 70 | `RTMP_SET_STA_DWRR_QUANTUM` | L849 | VOW_SUPPORT | RADIO | SET_STA_DWRR_QUANTUM |

### 2.8 热保护 / 统计

| # | 函数名 | 行号 | 条件编译 | CmdType | CmdId |
|---|---|---|---|---|---|
| 71 | `RTMP_SET_THERMAL_RADIO_OFF` | L865 | - | RADIO | THERMAL_PROTECTION_RADIOOFF |
| 72 | `RTMP_SET_UPDATE_PER` | L874 | - | RADIO | UPDATE_TX_PER |
| 73 | `RTMP_SET_UPDATE_RSSI` | L884 | - | RADIO | UPDATE_RSSI |
| 74 | `RTMP_CHECK_RSSI` | L895 | ETSI_RX_BLOCKER_SUPPORT | RADIO | RX_CHECK_RSSI |

### 2.9 WIFISYS 系列

| # | 函数名 | 行号 | 条件编译 | CmdType | CmdId |
|---|---|---|---|---|---|
| 75 | `HW_WIFISYS_OPEN` | L1234 | - | WIFISYS | WIFISYS_OPEN |
| 76 | `HW_WIFISYS_CLOSE` | L1245 | - | WIFISYS | WIFISYS_CLOSE |
| 77 | `HW_WIFISYS_LINKDOWN` | L1256 | - | WIFISYS | WIFISYS_LINKDOWN |
| 78 | `HW_WIFISYS_LINKUP` | L1267 | - | WIFISYS | WIFISYS_LINKUP |
| 79 | `HW_WIFISYS_PEER_LINKUP` | L1278 | - | WIFISYS | WIFISYS_PEER_LINKUP |
| 80 | `HW_WIFISYS_PEER_LINKDOWN` | L1289 | - | WIFISYS | WIFISYS_PEER_LINKDOWN |
| 81 | `HW_WIFISYS_PEER_UPDATE` | L1299 | - | WIFISYS | WIFISYS_PEER_UPDATE |
| 82 | `HW_WIFISYS_RA_UPDATE` | L1309 | - | WIFISYS | WIFISYS_PEER_UPDATE |
| 83 | `HW_GET_TX_STATISTIC` | L1326 | - | WIFISYS | GET_TX_STATISTIC |
| 84 | `HW_VLAN_BMC_VLANTAG_SET` | L1492 | VLAN_SUPPORT | WIFISYS | UPDATE_STARECVLAN |

### 2.10 Protect

| # | 函数名 | 行号 | 条件编译 | CmdType | CmdId |
|---|---|---|---|---|---|
| 85 | `HW_SET_RTS_THLD` | L1143 | - | PROTECT | RTS_THLD |
| 86 | `HW_SET_PROTECT`（PROT_RTS_THLD） | L1178 | - | PROTECT | RTS_THLD |

### 2.11 WA（Wireless Agent / CR4 查询）

| # | 函数名 | 行号 | 条件编译 | CmdType | CmdId |
|---|---|---|---|---|---|
| 87 | `HW_WA_QUERY` | L1371 | - | WA | WA_QUERY |
| 88 | `HW_WA_MULTIQUERY` | L1382 | - | WA | WA_MULTIQUERY |
| 89 | `HW_WA_MCAST_ENTRY_ADD` | L1393 | IGMP_SNOOP_SUPPORT | WA_MCAST | WA_MCAST_ADD |
| 90 | `HW_WA_MCAST_ENTRY_DEL` | L1413 | IGMP_SNOOP_SUPPORT | WA_MCAST | WA_MCAST_DEL |
| 91 | `HW_WA_MCAST_Deny_LIST` | L1434 | IGMP_SNOOPING_DENY_LIST | WA_MCAST | WA_MCAST_DENY |

### 2.12 异常恢复

| # | 函数名 | 行号 | 条件编译 | 说明 |
|---|---|---|---|---|
| 92 | `RTMP_MAC_RECOVERY` | L759 | ERR_RECOVERY+MT_MAC | 触发 SER，非 cmd queue |
| 93 | `IsStopingPdma` | L792 | ERR_RECOVERY | 查询 SER 状态 |
| 94 | `ErrRecoveryCurStage` | L802 | ERR_RECOVERY | 查询 ERR Recovery 阶段 |

---

## 3. 调用链分析（Layered Dispatch Architecture）

### 3.1 调用链全景

```
┌─────────────────────────────────────────────────────────────────┐
│  上层模块调用（各种 RTMP_* / HW_* 公开函数）                    │
│  hw_ctrl_cmd.c  L1-L1500                                        │
└────────────┬────────────────────────────────────────────────────┘
             │
             ▼
┌─────────────────────────────────────────────────────────────────┐
│  入队层：HwCtrlEnqueueCmd()                                     │
│  hw_ctrl_basic.c L616-L751                                      │
│  - 分配 cmdqelmt                                                │
│  - 拷贝 buffer                                                  │
│  - 加锁入队 HwCtrlQ                                             │
│  - RTCMDUp(&pHwCtrl->HwCtrlTask)   ← 唤醒内核线程              │
│  - 如果 NeedWait，等待 completion / timeout                      │
└────────────┬────────────────────────────────────────────────────┘
             │
             ▼
┌─────────────────────────────────────────────────────────────────┐
│  内核线程：HwCtrlThread()                                        │
│  hw_ctrl_basic.c L181-L248                                      │
│  while(RUNNING) {                                               │
│      RtmpOSTaskWait()                                           │
│      HwCtrlCmdHandler(ph_dev)       ← 核心处理函数              │
│  }                                                              │
└────────────┬────────────────────────────────────────────────────┘
             │
             ▼
┌─────────────────────────────────────────────────────────────────┐
│  出队与派发：HwCtrlCmdHandler()                                   │
│  hw_ctrl_basic.c L113-L179                                      │
│  while(qlen) {                                                  │
│      HwCtrlDequeueCmd()           ← 出队                        │
│      Handler = HwCtrlValidCmd()   ← 查表得函数指针              │
│      Handler(pAd, cmdqelmt)       ← 调用具体 handler            │
│      if (CallbackFun) CallbackFun(pAd, CallbackArgs)            │
│      RTMP_OS_COMPLETE()           ← 唤醒 waiter                 │
│  }                                                              │
└────────────┬────────────────────────────────────────────────────┘
             │
             ▼
┌─────────────────────────────────────────────────────────────────┐
│  查表：HwCtrlValidCmd()                                          │
│  hw_ctrl_basic.c L28-L78                                        │
│  pHwTargetTable = HwCmdTable[CmdType]                           │
│  do { if(pHwTargetTable[CurIndex].CmdID == CmdIndex)            │
│          Handler = pHwTargetTable[CurIndex].CmdHdlr              │
│  } while(...)                                                   │
└────────────┬────────────────────────────────────────────────────┘
             │
             ▼
┌─────────────────────────────────────────────────────────────────┐
│  命令分发表：HwCmdTable[]                                         │
│  hw_ctrl.c L2419-L2431                                          │
│  HwCmdTable[HWCMD_TYPE_RADIO]     → HwCmdRadioTable[] (L2209)   │
│  HwCmdTable[HWCMD_TYPE_SECURITY]  → HwCmdSecurityTable[]        │
│  HwCmdTable[HWCMD_TYPE_PERIPHERAL]→ HwCmdPeripheralTable[]      │
│  HwCmdTable[HWCMD_TYPE_HT_CAP]    → HwCmdHtCapTable[]           │
│  HwCmdTable[HWCMD_TYPE_PS]        → HwCmdPsTable[]              │
│  HwCmdTable[HWCMD_TYPE_WIFISYS]   → HwCmdWifiSysTable[]         │
│  HwCmdTable[HWCMD_TYPE_WMM]       → HwCmdWmmTable[]             │
│  HwCmdTable[HWCMD_TYPE_PROTECT]   → HwCmdProtectTable[]         │
│  HwCmdTable[HWCMD_TYPE_WA]        → HwCmdWAQueryTable[]         │
│  HwCmdTable[HWCMD_TYPE_WA_MCAST]  → HwCmdWAMcastTable[]         │
└────────────┬────────────────────────────────────────────────────┘
             │
             ▼
┌─────────────────────────────────────────────────────────────────┐
│  Handler 函数（hw_ctrl.c 中定义）                                  │
│  e.g. HwCtrlUpdateRawCounters(pAd, CMDQelmt)  (L348)            │
│       → asic_update_raw_counters(pAd)                           │
│  e.g. HwCtrlSetBaRec(pAd, CMDQelmt)          (L918)            │
│       → entry_get() + 后续 asic_* 操作                          │
│  e.g. HwCtrlRadioOnOff(pAd, CMDQelmt)        (L1749)           │
│       → 各类 asic_*/chip_* 函数                                  │
└────────────┬────────────────────────────────────────────────────┘
             │
             ▼
┌─────────────────────────────────────────────────────────────────┐
│  ASIC 抽象层（cmm_asic.c）                                        │
│  VOID asic_update_raw_counters(pAd)            (L1363)          │
│    → arch_ops = hc_get_arch_ops(hdev_ctrl)                      │
│    → arch_ops->update_raw_counters(pAd)        ← 函数指针跳转   │
└────────────┬────────────────────────────────────────────────────┘
             │
             ▼
┌─────────────────────────────────────────────────────────────────┐
│  Arch Ops 实现                                                   │
│  mt_fmac.c (firmware-based MAC)                                 │
│    mtf_update_raw_counters(pAd)               (L871)            │
│      → chip_update_ampdu_raw_counters(pAd, BandIdx)              │
│  mt_dmac.c (DMA-based MAC)                                      │
│    mtd_update_raw_counters(pAd)                                  │
└────────────┬────────────────────────────────────────────────────┘
             │
             ▼
┌─────────────────────────────────────────────────────────────────┐
│  Chip Ops 抽象层（cmm_chip.c）                                    │
│  chip_update_ampdu_raw_counters(pAd, BandIdx)  (L382)           │
│    → ops = hc_get_chip_ops(hdev_ctrl)                           │
│    → ops->update_ampdu_raw_counters(pAd, BandIdx) ← 函数指针    │
└────────────┬────────────────────────────────────────────────────┘
             │
             ▼
┌─────────────────────────────────────────────────────────────────┐
│  Chip 具体实现（按 SoC 分文件）                                    │
│  chip/mt7990/mt7990.c                                           │
│    mt7990_update_ampdu_raw_counters(pAd, BandIdx) (L3801)       │
│      → UniCmdMib(pAd, BandIdx, Reg, len)    ← FW 命令           │
│  chip/mt7992/mt7992.c                                           │
│    mt7992_update_ampdu_raw_counters(pAd, BandIdx) (L3946)       │
│      → 类似操作                                                  │
└────────────┬────────────────────────────────────────────────────┘
             │
             ▼
┌═════════════════════════════════════════════════════════════════┐
║  有源码：Firmware 命令接口                                      ║
║                                                                  ║
║  UniCmdMib()           → 发送 MIB 查询到 Wi-Fi 固件              ║
║  wifi_sys_send_cmd()   → WIFISYS 命令发送到固件                  ║
║  wifi_sys_send_peer_cmd() → WIFISYS peer 命令到固件              ║
║  CR4 命令接口          → 通过 CR4 共享内存 / mailbox 通信        ║
║                                                                  ║
║  这些函数最终通过硬件 mailbox / PCIe BAR / CR4 共享内存           ║
║  与 Wi-Fi 固件（闭源二进制）通信                                  ║
╚═════════════════════════════════════════════════════════════════╝
```

---

## 4. 条件编译分支全景

| 条件宏 | 涉及行区间 | 影响函数数 | 说明 |
|---|---|---|---|
| `RTMP_PCI_SUPPORT \|\| RTMP_RBUS_SUPPORT` | L76-L115 | 2 | PCI/RBUS 下排除 USB 风格的 LED 函数 |
| `CONFIG_AP_SUPPORT` | L79-L93 | 2 | AP 模式 Exp ACK Time 调整 |
| `CONFIG_STA_SUPPORT` | L128-L183, L943-L950 | 6 | STA 模式电源管理 + 动态速率切换 |
| `HOST_RESUME_DONE_ACK_SUPPORT` | L185-L192 | 1 | 主机恢复完成确认 |
| `PRE_CFG_SUPPORT` | L223-L235 | 1 | 预配置命令 |
| `LINK_TEST_SUPPORT` | L284-L295 | 1 | 自动链路测试 |
| `MBO_SUPPORT` | L297-L306 | 1 | MBO BSS 终止 |
| `GREENAP_SUPPORT` | L308-L319 | 1 | Green AP 开关 |
| `PCIE_ASPM_DYM_CTRL_SUPPORT` | L321-L344 | 1 | PCIe ASPM 动态控制 |
| `DOT11_HE_AX && WIFI_TWT_SUPPORT` | L346-L411 | 4 | TWT 更新/管理/帧卸载 |
| `ZERO_PKT_LOSS_SUPPORT` | L427-L451 | 3 | 零丢包信道统计/NULL ACK 处理 |
| `MT_MAC` | L493-L810 | ~12 | MediaTek MAC 专用功能（Key/BA/BcnOffload/SER 等） |
| `HTC_DECRYPT_IOT` | L513-L520 | 1 | HTC 解密 IOT WCID AAD OM |
| `MBSS_AS_WDS_AP_SUPPORT \|\| APCLI_AS_WDS_STA_SUPPORT` | L523-L531 | 1 | 4地址头转换 |
| `DOT11_EHT_BE` | L616-L733 | 5 | EHT BE（Wi-Fi 7）DSCB/AT2LM/NT2LM/Reconfig |
| `ERR_RECOVERY` | L758-L809 | 3 | 错误恢复 SER |
| `HWIFI_SUPPORT`（内嵌于 ERR_RECOVERY） | L794-L798 | 1 | hwifi 层空闲状态查询 |
| `VOW_SUPPORT` | L827-L836, L848-L863, L1047-L1076 | 3 | VoW 带宽控制 / DWRR Quantum / 调度控制 |
| `ETSI_RX_BLOCKER_SUPPORT` | L894-L905 | 1 | ETSI RX 阻塞 RSSI 检测 |
| `FTM_SUPPORT` | L989-L1026 | 2 | Fine Timing Measurement |
| `DABS_QOS` | L1077-L1106 | 1 | DABS QoS 参数设置 |
| `PKT_BUDGET_CTRL_SUPPORT` | L1127-L1138 | 1 | 数据包预算控制 |
| `DOT11_HE_AX`（switch-case 内） | L1187-L1193 | 1 | HE TXOP Duration RTS Threshold |
| `NF_SUPPORT_V2` | L1335-L1340 | 1 | 噪声基底更新 v2 |
| `WIFI_MD_COEX_SUPPORT` | L1343-L1361 | 2 | WiFi-Modem 共存 |
| `CFG_SUPPORT_CSI` | L1363-L1369 | 1 | CSI 数据获取 |
| `IGMP_SNOOP_SUPPORT` | L1392-L1454 | 3 | IGMP Snooping 组播管理 |
| `IGMP_SNOOPING_DENY_LIST` | L1432-L1452 | 1 | IGMP 组播拒绝列表 |
| `QOS_R3` | L1456-L1474 | 1 | QoS R3 特性 IE |
| `VLAN_SUPPORT` | L1491-L1500 | 1 | VLAN BMC VLAN Tag 设置 |
| `WF_RESET_SUPPORT`（内嵌于 basic.c） | L728-L735 | - | WiFi Reset 期间降低 wait_time |
| `HwCmdTable[] HWIFI_SUPPORT`（全局） | hw_ctrl.c | - | 影响 HwCmdTable 注册 |

---

## 5. 关键数据结构定义位置

| 类型/符号 | 文件 | 行号 | 说明 |
|---|---|---|---|
| `HW_CTRL_TXD` | `include/hw_ctrl.h` | L285-L296 | 命令传输描述符 |
| `HW_CMD_TABLE_T` | `include/hw_ctrl.h` | ~L39-L49 | 命令表条目（CmdID, CmdHdlr, RfCnt） |
| `HwCmdQElmt` | `include/hw_ctrl.h` | ~L255-L275 | 命令队列元素 |
| `HwCmdQ` | `include/hw_ctrl.h` | L278-L283 | 命令队列 |
| `HW_CTRL_T` | `include/hw_ctrl.h` | 全局 | HW Ctrl 控制器 |
| `enum HWCMD_TYPE_*` | `include/hw_ctrl.h` | L72-L84 | 命令类型枚举 |
| `HwCmdTable[]` | `hw_ctrl/hw_ctrl.c` | L2419-L2431 | 全局命令分发表 |
| `HwCmdRadioTable[]` | `hw_ctrl/hw_ctrl.c` | L2209 | RADIO 类型 handler 表 |
| `struct _RTMP_CHIP_OP` | `include/chip/mac_mt/*.h` | 各文件 | Chip ops 函数指针表 |
| `struct _RTMP_ARCH_OP` | `include/hw_ctrl/cmm_asic.h` | ~L570-L590 | Arch ops 函数指针表 |

---

## 6. 有源码总结

### 6.1 直接有源码（Firmware 命令）

调用链的最终终点是通过以下接口与 Wi-Fi 固件（闭源二进制 blob）通信：

| 闭源入口函数 | 典型调用者 | 通信机制 |
|---|---|---|
| `UniCmdMib()` | `mt7990_update_ampdu_raw_counters` | FW mailbox / CR4 |
| `wifi_sys_send_cmd()` | WIFISYS handler 内部 | FW mailbox |
| `wifi_sys_send_peer_cmd()` | WIFISYS peer handler 内部 | FW mailbox |
| CR4 命令（通过共享内存） | WA Query / WA Multicast handler | CR4 共享内存 |

### 6.2 函数指针间接有源码

以下结构体的函数指针由芯片初始化代码（`mt7990.c`, `mt7992.c` 等）赋值，**注册的函数在开源文件内实现，但最终调用的底层硬件寄存器 / FW mailbox 是有源码接口**：

| 函数指针表 | 赋值位置 | 开源实现文件 | 最终有源码接口 |
|---|---|---|---|
| `arch_ops->update_raw_counters` | `mt7990.c:12512` | `mt_fmac.c:871` | → `UniCmdMib()` |
| `chip_op->update_ampdu_raw_counters` | `mt7990.c:12431` | `mt7990.c:3801` | → `UniCmdMib()` |
| `arch_ops->read_channel_stat_registers` | 同上 | `mt_fmac.c:884` | → `chip_read_channel_stat_registers()` → FW |
| `chip_op->SetRxAnt` | 各 chip init | 各 chip 文件 | → 硬件寄存器 |
| WIFISYS ops | `hw_ctrl_ops_v2.c:357` | `hw_ctrl_flow_v2_*.c` | → `wifi_sys_send_cmd()` |

### 6.3 开源 vs 有源码量估算

| 层级 | 文件 | 行数 | 性质 |
|---|---|---|---|
| `hw_ctrl_cmd.c` | 命令层（对外 API） | 1500 | 开源 |
| `hw_ctrl_basic.c` | 队列 + 派发 + 线程 | 844 | 开源 |
| `hw_ctrl.c` | Handler + 命令表 | 2433 | 开源 |
| `cmm_asic.c` | ASIC 抽象（dispatcher） | 4267 | 开源 |
| `cmm_chip.c` | Chip ops 抽象 | 858 | 开源 |
| `mt_fmac.c` | Firmware MAC 操作 | 3986 | 开源 |
| `mt_dmac.c` | DMA MAC 操作 | 开源 |
| `mt7990.c` | MT7990 芯片实现 | 12662 | **开源，但最终调 FW** |
| `mt7992.c` | MT7992 芯片实现 | ~15000 | **开源，但最终调 FW** |
| Wi-Fi 固件 | 闭源二进制（.bin） | N/A | **有源码** |

### 6.4 关键发现

1. **hw_ctrl_cmd.c 本身不包含任何有源码**，所有对外部符号的引用都通过 `extern` 声明和函数指针完成。

2. **真正的有源码在 Firmware 接口层**：`wifi_sys_send_cmd()` 和 `UniCmdMib()` 等函数虽然源码可见，但它们通过硬件 mailbox / CR4 共享内存与 Wi-Fi 固件通信，固件是闭源二进制。

3. **函数指针双层抽象**：`arch_ops` → `chip_ops` 设计允许同一套上层代码支持不同芯片（MT7990/MT7992/MT7986 等），具体芯片 ops 在芯片初始化时注册。

4. **条件编译密度极高**：75% 以上的函数受至少一个条件编译宏控制，移植到新平台时需要逐项确认。

5. **`rtmp_twt_agrt_update()` 和 `rtmp_twt_agrt_mgmt()`** 不经过 cmd queue，直接调用 `asic_twt_*()` 同步执行 — 这是唯一的特例。

---

## 7. 缩写对照表

| 缩写 | 全称 | 说明 |
|---|---|---|
| SER | Software Error Recovery | 软件错误恢复机制 |
| TWT | Target Wake Time | 802.11ax 目标唤醒时间 |
| DSCB | Downlink Scheduling Control Block | EHT 下行调度控制块 |
| AT2LM | Access Time to Link Margin | EHT 时间到链路裕量 |
| NT2LM | Noise to Link Margin | EHT 噪声到链路裕量 |
| VOW | Voice over Wi-Fi | Wi-Fi 语音 QoS |
| DWRR | Deficit Weighted Round Robin | 缺额加权轮询调度 |
| FTM | Fine Timing Measurement | 802.11mc 精细时间测量 |
| CR4 | Cortex-R4 | Wi-Fi SoC 上的实时处理器核心 |
| WA | Wireless Agent | 无线代理（CR4 端处理） |
| MBO | Multiband Operation | 多频段操作 |
| BSS | Basic Service Set | 基本服务集 |
| EHT | Extremely High Throughput | 802.11be（Wi-Fi 7） |
| HE | High Efficiency | 802.11ax（Wi-Fi 6） |
