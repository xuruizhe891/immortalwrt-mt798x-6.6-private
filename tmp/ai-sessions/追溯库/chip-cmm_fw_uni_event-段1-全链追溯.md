# 全链追溯报告：cmm_fw_uni_event.c 段1（L1–L5000）

- **文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/cmm_fw_uni_event.c`
- **范围**: 第 1 行 ~ 第 5000 行（段1，总计 9235 行）
- **设备**: TL-7DR7230 v2（MT7988D）
- **生成日期**: 2026-07-11

---

## 一、文件概览

这是一个**固件事件统一回调处理层**，属于 MediaTek Wi-Fi 7（mt_wifi7）SDK 的 MCU 通信中间层。文件将固件通过 DMA/PCIe 送来的事件报文，按 TAG ID 分发到各个具体处理函数。

**架构模式**：`UniEventXxxHandler`（分发表）→ `UniEventXxxProc`（具体处理）→ 底层芯片操作有源码函数（`ops->xxx` / `hc_xxx` / `asic_xxx`）

**关键特征**：
- 所有公共入口函数以 `UniEvent` 前缀命名
- 分表模式：先取 `fixed_len` 头，再用 `TAG_FOR_EACH` 宏遍历 TLV
- `TAG_ID(tag)` / `TAG_LEN(tag)` 宏从 TLV 头解析
- 条件编译开关在段1中涉及 **15 个** `#ifdef`
- 回调写回通过 `msg->attr.rsp.wb_buf_in_calbk` 指针

---

## 二、条件编译开关全表

| #ifdef 开关 | 位置 | 保护内容 |
|---|---|---|
| `WIFI_UNIFIED_COMMAND` | L28 | 整个文件（首行守卫） |
| `ERR_RECOVERY` | L37 | `UniCmdResultToRsp` 中 SER 期间跳过超时 |
| `SW_CONNECT_SUPPORT` | L113, L859, L933, L4474 | SW/HW WCID 映射、PS 同步、MEC |
| `FW_LOG_DUMP` | L188, L201 | 固件日志到文件/网络 |
| `PRE_CAL_TRX_SET1_SUPPORT` | L223 | KtoFlashDebug |
| `AIR_MONITOR` | L442 | 网格监测信息（Smesh） |
| `ZERO_PKT_LOSS_SUPPORT` | L522, L4610 | 零丢包 CSA 触发电平 |
| `DOT11_HE_AX` | L549, L642, L3057, L4658 | HE AX 功能（BCC/MU-RU/TWT） |
| `FW_DUMP_SUPPORT` | L674 | 固件 dump 缓冲区 |
| `CONFIG_AP_SUPPORT` | L539, L741, L792 | AP 模式 Beacon 更新 |
| `MT_DFS_SUPPORT` | L1048 | 雷达检测（RDD） |
| `CONFIG_ATE` | L1158, L1282, L4604 | 产测模式 RDD 日志 |
| `DFS_SDB_SUPPORT` | L1105 | SDB 雷达频段选择 |
| `WIFI_MD_COEX_SUPPORT` | L1208 | 多模共存 (IDC) |
| `CFG_SUPPORT_FALCON_TXCMD_DBG` | L1533 | Falcon TX 命令调试 |
| `SMART_CARRIER_SENSE_SUPPORT` | L1790 | 智能载波感知 |
| `WIFI_EAP_FEATURE` | L2100 | EAP 特性 |
| `IPI_MAINRADIO_SCAN_SUPPORT` | L2258 | 主天线 IPI 扫描 |
| `DOT11_EHT_BE` | L2581, L2668, L2701, L4693, L4723 | EHT/BE（Wi-Fi 7 MLO） |
| `MLR_SUPPORT` | L2823 | MLR 多链路轮询 |
| `PHY_ICS_SUPPORT` | L2986 | PHY ICS dump |
| `TXBF_SUPPORT` | L3157 | 波束成形 |
| `CONFIG_WLAN_SERVICE` | L3377, L4576 | WLAN 服务层 |
| `ANTENNA_CONTROL_SUPPORT` | L4278 | 天线控制 |
| `NF_SUPPORT_V2` | L4317 | NF v2 |
| `OFFCHANNEL_SCAN_FEATURE` | L4324 | 离线信道扫描 |
| `WIFI_TWT_SUPPORT` | L4659 | TWT 目标唤醒时间 |
| `CFG_SUPPORT_CSI` | L4809 | CSI 信道状态信息 |

---

## 三、完整函数调用链（L1–L5000）

### 3.1 初始化段（L1–L33）

```
L1-L11   注释块（v9.2 修改历史：WCID 越界校验 + 字节序修复 + LocDone 守卫）
L12-L26   MediaTek 版权声明
L28      #ifdef WIFI_UNIFIED_COMMAND  ← 整个文件的编译入口
L29-L31  #include "rt_config.h" / "epcs_cmm.h" / "dot11be_eht.h"
L33      #define MAX_EVENT_FAIL_LOOP 32
```

> **入口守卫**: `WIFI_UNIFIED_COMMAND`，不在该配置下整个文件被跳过。

---

### 3.2 通用命令结果处理（L35–L181）

#### `UniCmdResultToRsp` (L35–L64)
```
UniCmdResultToRsp(msg)
├── #ifdef ERR_RECOVERY
│   ├── ser_get_time()                  ← 闭源：SER 时间戳
│   ├── ser_get_t0(pAd)                 ← 闭源
│   └── return (在 SER 窗口内跳过)
└── MTWF_DBG("cmd timeout")
```
→ **调用者**：消息超时回调框架（由 `cmd_msg` 机制触发）
→ **有源码**：`ser_get_time()` / `ser_get_t0()` — SER 模块内部函数

#### `UniCmdResultRsp` (L66–L181)
```
UniCmdResultRsp(msg, payload, payload_len)
├── le2cpu16 / le2cpu32 字节序转换
├── (v9.2 修改点)
│   ├── entry_get(pAd, hw_wcid)
│   └── if (!IS_WCID_VALID(pAd, hw_wcid)) return;   ← 越界守卫
├── #ifdef SW_CONNECT_SUPPORT
│   ├── hc_is_sw_sta_enable(pAd)                    ← 闭源
│   ├── hc_get_chip_sw_bcast_wcid_by_hw              ← 闭源
│   └── hc_is_sw_wcid(pAd, hw_wcid)                 ← 闭源
├── STA_REC_BASIC_STA_RECORD_FEATURE → pEntry->sta_rec_valid
├── STA_REC_RA_FEATURE
│   ├── tr_entry_get(pAd, hw_wcid)
│   └── ap_delayq_handle(pAd, pEntry->wdev, tr_entry)  ← 闭源/AP
└── STA_REC_INSTALL_KEY_FEATURE (仅 DBG 打印)
```
→ **调用者**：发往固件的 `StaRec` 命令的响应回调
→ **有源码**：`hc_is_sw_sta_enable`, `hc_get_chip_sw_bcast_wcid_by_hw`, `hc_is_sw_wcid`, `ap_delayq_handle`

---

### 3.3 固件日志事件（L183–L300）

#### `UniEventFwLogFormatProc` (L183–L238)
```
UniEventFwLogFormatProc(pAd, TlvData, event_rxd)
├── PD_GET_DEVICE_NAME(pAd->physical_dev)            ← 闭源宏
├── #ifdef FW_LOG_DUMP (N92HOST → s2d_index)
│   ├── FW_BIN_LOG_MAGIC_NUM 校验
│   ├── RTEnqueueInternalCmd(CMDTHRED_FW_LOG_TO_FILE) ← 闭源内部命令
│   └── fw_log_to_ethernet(pAd, ...)                  ← 闭源
├── #ifdef PRE_CAL_TRX_SET1_SUPPORT → KtoFlashDebug
└── MTWF_DBG (N9/CR4/unknown MCU LOG)
```
→ **有源码**: `PD_GET_DEVICE_NAME`, `RTEnqueueInternalCmd`, `fw_log_to_ethernet`

#### `UniEventFwLogMemoryProc` (L240–L262)
```
UniEventFwLogMemoryProc(pAd, TlvData, event_rxd)
├── #ifdef FW_LOG_DUMP
│   ├── RTEnqueueInternalCmd(CMDTHRED_FW_LOG_TO_FILE)
│   ├── RTEnqueueInternalCmd(CMDTHRED_FW_LOG_TO_MEMORY)
│   └── fw_log_to_ethernet(pAd, ...)
```
→ **有源码同上**

#### `UniEventFwLog2HostHandler` (L265–L300)
```
UniEventFwLog2HostHandler(physical_dev, pData, Length, event_rxd)
├── physical_device_get_first_up_mac_adapter(physical_dev)  ← 闭源
└── TAG_FOR_EACH 循环
    ├── case UNI_EVENT_FW_LOG_FORMAT → UniEventFwLogFormatProc
    └── case UNI_EVENT_FW_LOG_MEMORY → UniEventFwLogMemoryProc
```
> **调用者**：固件事件环形队列 `event_tasklet` → (上层的弱符号 / 函数指针表)

---

### 3.4 STA 记录更新事件（L302–L375）

#### `UniEventStaRecUpdateMaxAmsduLenProc` (L306–L332)
```
UniEventStaRecUpdateMaxAmsduLenProc(pAd, TlvData, sta_rec)
├── VALID_UCAST_ENTRY_WCID(pAd, wcid) 校验
├── entry_get(pAd, wcid)
└── 更新 mac_entry->amsdu_limit_len_adjust
```

#### `UniEventStaRecUnsolicitHandler` (L334–L375)
```
UniEventStaRecUnsolicitHandler(physical_dev, pData, Length, event_rxd)
├── physical_device_get_first_mac_adapter(physical_dev)  ← 闭源
└── TAG_FOR_EACH (含 MAX_EVENT_FAIL_LOOP 保护)
    └── case UNI_EVENT_STAREC_UPDATE_MAX_AMSDU_LEN → UniEventStaRecUpdateMaxAmsduLenProc
```
> **调用者**：固件主动上报（Unsolicited event）

---

### 3.5 寄存器读回事件（L377–L486）

#### `UniEventAccessRegBasicProc` (L377–L388)
```
UniEventAccessRegBasicProc(TlvData, RegPair)
├── le2cpu32(TlvData->u4Addr) / le2cpu32(TlvData->u4Value)
└── 写入 RegPair
```

#### `UniEventAccessRfRegBasicProc` (L390–L403)
```
UniEventAccessRfRegBasicProc(TlvData, RfRegPair)
├── le2cpu16/u32 字节序转换
└── 写入 RfRegPair
```

#### `UniEventAccessRegHandler` (L405–L440)
```
UniEventAccessRegHandler(msg, payload, payload_len)
└── TAG_FOR_EACH
    ├── case UNI_EVENT_ACCESS_REG_BASIC → UniEventAccessRegBasicProc
    └── case UNI_EVENT_ACCESS_RF_REG_BASIC → UniEventAccessRfRegBasicProc
```
> **调用者**：寄存器读写命令的响应回调

#### `#ifdef AIR_MONITOR`: `UniEventSmeshInfoRsp` (L442–L486)
```
UniEventSmeshInfoRsp(msg, payload, payload_len)
└── TAG_FOR_EACH
    └── case UNI_CMD_SMESH_PARAM → UniEventSmeshInfoParamProc
        └── os_move_mem(pSmeshResult, TlvData, sizeof(*pSmeshResult))
```
> **调用者**：Air monitor 网格信息查询响应

---

### 3.6 IE 倒计时事件（L488–L659）

#### `UniEventIECountDownCSAProc` (L488–L547)
```
UniEventIECountDownCSAProc(pAd, ucBand, TlvData)
├── wdev_search_by_band_omac_idx(pAd, ucBand, TlvData->ucOwnMacIdx)  ← 闭源
├── RTMP_TEST_FLAG 状态检查
├── #ifdef ZERO_PKT_LOSS_SUPPORT
│   └── ChannelSwitchTriggerCSACount → csa_count=0
├── #ifdef CONFIG_AP_SUPPORT
│   ├── pDot11h->CSCount = pDot11h->CSPeriod
│   └── ChannelSwitchingCountDownProc(pAd, wdev)                    ← 闭源
```
→ **有源码**: `wdev_search_by_band_omac_idx`, `ChannelSwitchingCountDownProc`

#### `#ifdef DOT11_HE_AX`: `UniEventIECountDownBCCProc` (L549–L563)
```
UniEventIECountDownBCCProc(pAd, ucBand, TlvData)
├── wdev_search_by_band_omac_idx
└── bcn_bpcc_ct_switch(pAd, wdev, BCN_BPCC_HEOP, BCN_BPCC_BSS_COLOR)  ← 闭源
```
→ **有源码**: `bcn_bpcc_ct_switch`

#### `UniEventIECountDownPPCSAProc` (L565–L608)
```
UniEventIECountDownPPCSAProc(pAd, ucBand, TlvData)
├── wdev_search_by_band_omac_idx
├── wlan_config_get/set_eht_* 函数族                        ← 闭源
├── bcn_bpcc_op_lock / bcn_bpcc_ct_switch                  ← 闭源
└── UpdateBeaconHandler_BPCC                                  ← 闭源
```
→ **有源码**: `wlan_config_*` 系列, `bcn_bpcc_*`, `UpdateBeaconHandler_BPCC`

#### `UniEventIECountDownHandler` (L610–L659)
```
UniEventIECountDownHandler(physical_dev, pData, Length, event_rxd)
├── physical_device_get_mac_adapter_by_band(physical_dev, band)   ← 闭源
└── TAG_FOR_EACH
    ├── case UNI_EVENT_IE_COUNTDOWN_CSA → UniEventIECountDownCSAProc
    ├── #ifdef DOT11_HE_AX: UNI_EVENT_IE_COUNTDOWN_BCC → UniEventIECountDownBCCProc
    └── case UNI_EVENT_IE_COUNTDOWN_STATIC_PUNCTURE_CSA → UniEventIECountDownPPCSAProc
```
> **调用者**：固件事件主分发

---

### 3.7 断言/Beacon 超时/PS 同步（L661–L1006）

#### `UniEventAssertContentProc` (L661–L703)
```
UniEventAssertContentProc(pAd, ucBssIndex, TlvData, event_rxd)
└── #ifdef FW_DUMP_SUPPORT
    ├── os_alloc_mem → pAd->fw_dump_buffer
    ├── RTMP_OS_FWDUMP_PROCCREATE(pAd, "_N9"/"_CR4")           ← 闭源
    └── os_move_mem 到 fw_dump_buffer
```
→ **有源码**: `RTMP_OS_FWDUMP_PROCCREATE`

#### `UniEventAssertDumpHandler` (L705–L734)
```
UniEventAssertDumpHandler(physical_dev, pData, Length, event_rxd)
└── TAG_FOR_EACH
    └── case UNI_EVENT_ASSERT_CONTENT_DUMP → UniEventAssertContentProc
```

#### `UniEventBeaconTimeoutInfoProc` (L736–L807)
```
UniEventBeaconTimeoutInfoProc(pAd, BssIndex, TlvData)
├── wdev_search_by_omac_idx(pAd, BssIndex)                     ← 闭源
└── switch(ucReasonCode) (9 个 UNI_ENUM_BCN_* 分支)
    ├── UNI_ENUM_BCN_LOSS_AP_ERROR → #ifdef CONFIG_AP_SUPPORT
    │   └── UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_ALL_AP_RENEW))  ← 闭源
    └── 其他分支仅 MTWF_PRINT 日志
```
→ **有源码**: `wdev_search_by_omac_idx`, `UpdateBeaconHandler`

#### `UniEventBeaconTimeoutHandler` (L809–L838)
```
UniEventBeaconTimeoutHandler(physical_dev, pData, Length, event_rxd)
└── TAG_FOR_EACH
    └── case UNI_EVENT_BEACON_TIMEOUT_INFO → UniEventBeaconTimeoutInfoProc
```

#### `UniEventClientPSInfoProc` (L840–L896)
```
UniEventClientPSInfoProc(pAd, BssIndex, TlvData)
├── VALID_UCAST_ENTRY_WCID → entry_get / tr_entry_get
├── #ifdef SW_CONNECT_SUPPORT → IS_SW_MAIN_STA / IS_SW_STA                 ← 闭源
├── RtmpPsIndicate(pAd, ...)                                              ← 闭源
├── qm_ops->get_psq_pkt / qm_ops->enq_dataq_pkt                          ← 有源码函数指针
└── OS_SEM_LOCK / UNLOCK
```
→ **有源码**: `RtmpPsIndicate`, `qm_ops->*` 函数指针，`IS_SW_*` 宏

#### `UniEventMultiClientPSInfoProc` (L898–L971)
同上，批量版（循环 `u2StaCnt` 个 STA）

#### `UniEventPSSyncHandler` (L973–L1006)
```
UniEventPSSyncHandler(physical_dev, pData, Length, event_rxd)
└── TAG_FOR_EACH
    ├── case UNI_EVENT_CLIENT_PS_INFO → UniEventClientPSInfoProc
    └── case UNI_EVENT_MULTI_CLIENT_PS_INFO → UniEventMultiClientPSInfoProc
```

#### `UniEventECCCalHandler` (L1008–L1046)
```
UniEventECCCalHandler(physical_dev, pData, Length, event_rxd)
└── TAG_FOR_EACH
    └── case UNI_EVENT_ECC_CAL_GROUP_POINT_RESULT → UniEventECCCalGroupPointResultProc
        └── hex_dump_with_lvl (Dqx/Dqy)
```

---

### 3.8 雷达检测（RDD）— `#ifdef MT_DFS_SUPPORT`（L1048–L1394）

#### `UniEventRDDReportProc` (L1049–L1074)
```
UniEventRDDReportProc(pAd, TlvData)
├── uni_dfs_update_radar_info(TlvData)                                    ← 闭源
├── uni_dfs_dump_radar_sw_pls_info(pAd, TlvData)                          ← 闭源
├── uni_dfs_dump_radar_hw_pls_info(pAd, TlvData)                          ← 闭源
└── WrapDfsRddReportHandle(pAd, rddidx)                                   ← 闭源
```
→ **完全在有源码内**

#### `UniEventRDDReportHandler` (L1081–L1206)
```
UniEventRDDReportHandler(physical_dev, pData, Length, event_rxd)
├── rddidx = RDD_INBAND_IDX_1 → BAND1 / RDD_INBAND_IDX_2 → BAND2
├── RDD_DEDICATED_IDX:
│   ├── #ifdef DFS_SDB_SUPPORT: physical_device_get_mac_adapter_by_band
│   └── 非 SDB: 从 1~2 找 ZeroWaitBandidx                              ← 闭源
├── physical_device_get_mac_adapter_by_band(physical_dev, hw_band_idx)   ← 闭源
└── TAG_FOR_EACH
    ├── case UNI_EVENT_RDD_SEND_PULSE → UniEventRDDReportProc
    └── #ifdef CONFIG_ATE: case UNI_EVENT_RDD_TAG_REPORT → ATE RDD 日志
        ├── le2cpu32 字节序转换
        ├── RTMPMoveMemory / MT_ATEInsertRddLog
        └── (ATE 测试日志插入环形缓冲区)
```

#### `#ifdef CONFIG_ATE`: `UMT_ATEInsertRDD` / `MT_ATEInsertRddLog` (L1282–L1392)
ATE 产测模式 RDD 日志环形缓冲

```
MT_ATEInsertRddLog(pAd, log, log_type, len)
├── switch(log_type) → fATE_LOG_RDD → insert_func = UMT_ATEInsertRDD
├── OS_SPIN_LOCK → insert_func → INC_RING_INDEX
└── (环形缓冲保护)
```

---

### 3.9 SER 查询 / MAC 信息 / TXCMD 调试（L1395–L1552）

#### `UniEventSERHandler` (L1435–L1470)
```
UniEventSERHandler(msg, payload, payload_len)
└── TAG_FOR_EACH
    ├── case UNI_EVENT_SER_QUERY_CMM → UniEventSerQueryCmmProc（打印 SER 计数）
    ├── case UNI_EVENT_SER_QUERY_BAND → UniEventSerQueryBandProc
    └── case UNI_EVENT_SER_QUERY_WFDMA → UniEventSerQueryWFDMAProc
```
(纯打印，不调有源码)

#### `UniEventMACInfoHandler` (L1501–L1531)
```
UniEventMACInfoHandler(msg, payload, payload_len)
└── TAG_FOR_EACH
    ├── case UNI_EVENT_MAC_INFO_TSF → UniEventMacInfoTSFProc（写 wb_buf_in_calbk）
    └── case UNI_EVENT_MAC_INFO_TSF_DIFF → UniEventMacInfoTSFDiffProc
```

#### `#ifdef CFG_SUPPORT_FALCON_TXCMD_DBG`: `UniEventTxCmdDbgHandler` (L1533–L1552)
```
UniEventTxCmdDbgHandler(msg, payload, payload_len)
└── TAG_FOR_EACH → UniEventTxCmdShow((void *)tag)                    ← 闭源
```
→ **有源码**: `UniEventTxCmdShow`

---

### 3.10 频段配置 / MIB / SCS（L1554–L1828）

#### `UniEventEDCCAEnableProc` / `UniEventEDCCAThresholdProc` / `UniEventACKCTSTimeoutProc` (L1554–L1581)
纯打印/写回调缓冲区

#### `UniEventDumpStaPauseProc` (L1583–L1677)
```
UniEventDumpStaPauseProc(msg, TlvData, band_idx)
├── DRR_MAX_DW_ALL_AC / DRR_MAX_DW_TWT / DRR_MAX_DW_PER_AC              ← 闭源宏
├── hc_get_hw_band_idx(pAd)                                              ← 闭源
├── pAd->physical_dev->pause_bitmap.pause[band] 写回
└── pAd->physical_dev->pause_bitmap.twt_pause[band] 写回
```
→ **有源码**: `DRR_*` 宏、`hc_get_hw_band_idx`

#### `UniEventBandConfigHandler` (L1679–L1728)
```
UniEventBandConfigHandler(msg, payload, payload_len)
└── TAG_FOR_EACH (含 MAX_EVENT_FAIL_LOOP)
    ├── case UNI_EVENT_BAND_CONFIG_EDCCA_ENABLE → UniEventEDCCAEnableProc
    ├── case UNI_EVENT_BAND_CONFIG_EDCCA_THRESHOLD → UniEventEDCCAThresholdProc
    ├── case UNI_EVENT_BAND_CONFIG_ACK_CTS_TIMEOUT → UniEventACKCTSTimeoutProc
    └── case UNI_EVENT_BAND_CONFIG_DUMP_STA_PAUSE → UniEventDumpStaPauseProc
```

#### `UniEventMibHandler` (L1730–L1788)
```
UniEventMibHandler(msg, payload, payload_len)
└── TAG_FOR_EACH (双保护: MAX_PAIR + MAX_EVENT_FAIL_LOOP)
    └── case UNI_EVENT_MIB_DATA
        ├── le2cpu32(pUniEventMibData->u4Counter)
        ├── le2cpu64(pUniEventMibData->u8Data)
        └── pMibResult++ 收集结果数组
```

#### `#ifdef SMART_CARRIER_SENSE_SUPPORT`: `UniEventSCSHandler` (L1790–L1828)
```
UniEventSCSHandler(msg, payload, payload_len)
└── TAG_FOR_EACH
    └── case UNI_EVENT_SCS_GET_GLO_ADDR → UniEventSCSGetGloAddrProc
        └── UniEventSCSGetGloAddrHandler(msg, (char *)TlvData)         ← 闭源
```
→ **有源码**: `UniEventSCSGetGloAddrHandler`

---

### 3.11 EFUSE / EEPROM / EAP（L1830–L2137）

#### `UniEventEepromAccessRead` (L1830–L1845) / `UniEventEepromHandleEvent` (L1873–L1901)
```
UniEventEepromHandleEvent(msg, payload, payload_len)
└── switch(*tag)
    └── case UNI_EVENT_EEPROM_ACCESS → UniEventEepromAccessRead
        └── os_move_mem(&pEepromValue->pValue[], ...)
```

#### `UniEventEfuseAccessRead` (L1904–L1919)
```
UniEventEfuseAccessRead(msg, Data, Len)
├── le2cpu32(pCmdAccessEfuse->u4Address / u4Valid)
└── os_move_mem(&pEfuseValue->pValue[], ..., EFUSE_BLOCK_SIZE)
```

#### `UniEventFreeBlockCount` / `UniEventFreeBlockCountV2` (L1921–L1966)
多 bank 支持（V2 用 `cap->efuse_total_bank_num`）

#### `UniEventEfuseBufferRDRsp` (L1968–L2003)
```
UniEventEfuseBufferRDRsp(msg, Data, Len)
├── le2cpu16(u2Offset) / le2cpu32(u2Count)
└── 循环拷贝到 pEepromData
```

#### `UniEventEffuseHandleEvent` / `UniEventEfuseHandleEventV2` (L2030–L2097)
```
UniEventEffuseHandleEvent
├── case UNI_EVENT_EFUSE_ACCESS → UniEventEfuseAccessRead
├── case UNI_EVENT_EFUSE_FREE_BLOCK → UniEventFreeBlockCount
└── case UNI_EVENT_EFUSE_BUFFER_MODE_READ → UniEventEfuseBufferRDRsp
UniEventEfuseHandleEventV2
└── case UNI_EVENT_EFUSE_FREE_BLOCK → UniEventFreeBlockCountV2
```

#### `#ifdef WIFI_EAP_FEATURE`: `UniEventEapHandleEvent` (L2100–L2137)
```
UniEventEapHandleEvent(msg, payload, payload_len)
└── switch(*tag)
    ├── case UNI_EVENT_EAP_GET_IPI_VALUE → eapEventDispatcher        ← 闭源
    └── case UNI_EVENT_EAP_SHOW_RATE_TABLE → eapEventDispatcher       ← 闭源
```
→ **有源码**: `eapEventDispatcher`

---

### 3.12 发射功率（L2139–L2225）

#### `UniEventTxPowerUnsolicitHandler` (L2139–L2168)
```
UniEventTxPowerUnsolicitHandler(physical_dev, pData, Length, event_rxd)
└── switch(*tag)
    └── case UNI_EVENT_TXPOWER_EVENT_UPDATE_EPA_STATUS → EventTxPowerEPAInfo(pAd, ...)  ← 闭源
```
→ **有源码**: `EventTxPowerEPAInfo`

#### `UniEventGetTxPowerRsp` (L2170–L2181)
写回调缓冲区

#### `UniEventTxPowerHandleEvent` (L2183–L2225)
```
UniEventTxPowerHandleEvent(msg, payload, payload_len)
└── switch(*tag)
    ├── case UNI_EVENT_TXPOWER_EVENT_SHOW_INFO → EventTxPowerShowInfo          ← 闭源
    ├── case UNI_EVENT_TXPOWER_EVENT_POWER_BACKUP_TABLE_SHOW_INFO → EventPowerTableShowInfo  ← 闭源
    ├── case UNI_EVENT_TXPOWER_EVENT_TARGET_POWER_INFO_GET → UniEventGetTxPowerRsp
    └── case UNI_EVENT_TXPOWER_EVENT_SHOW_ALL_RATE_TXPOWER_INFO → EventTxPowerAllRatePowerShowInfo ← 闭源
```
→ **有源码**: `EventTxPowerShowInfo`, `EventPowerTableShowInfo`, `EventTxPowerAllRatePowerShowInfo`

---

### 3.13 RDD IPI / TPC / BA 卸载（L2227–L2549）

#### `UniEventRDDGetIpiHist` (L2227–L2256)
```
UniEventRDDGetIpiHist(msg, payload, payload_len)
└── os_move_mem(pr_evt_rdd_ipi_hist, prUniEventIpiHist, sizeof(...))
```

#### `#ifdef IPI_MAINRADIO_SCAN_SUPPORT`: `UniEventRDDGetIpiScan` (L2258–L2285)
同上，`os_move_mem`

#### TPC 表事件（L2286–L2368）
```
UniEventTPCHandler(msg, payload, payload_len)
└── TAG_FOR_EACH
    ├── case UNI_EVENT_TPC_DOWNLINK_TABLE → UniEventTPCDlTableProc（打印）
    └── case UNI_EVENT_TPC_UPLINK_TABLE → UniEventTPCUlTableProc（打印）
```

#### BA（Block Ack）事件（L2370–L2549）

```
uni_event_rx_addba(ad, data, len)
├── VALID_UCAST_ENTRY_WCID → entry_get
├── wlan_config_get_ba_rx_wsize(entry->wdev)                    ← 闭源
├── cal_rec_ba_wsize(entry, ...)                                 ← 闭源
└── ba_resrc_rec_add(ad, entry->wcid, ...)                       ← 闭源
→ **有源码**: `wlan_config_get_ba_rx_wsize`, `cal_rec_ba_wsize`, `ba_resrc_rec_add`

uni_event_rx_delba(ad, data, len)
├── VALID_UCAST_ENTRY_WCID → entry_get
└── ba_resrc_rec_del(ad, entry->wcid, ...)                       ← 闭源
→ **有源码**: `ba_resrc_rec_del`

uni_event_tx_addba(ad, data, len)
├── VALID_UCAST_ENTRY_WCID → entry_get
└── ba_ori_session_start(ad, ...)                                ← 闭源
→ **有源码**: `ba_ori_session_start`

UniEventBaOffload(physical_dev, pData, Length, event_rxd)
└── TAG_FOR_EACH (含 MAX_EVENT_FAIL_LOOP 保护)
    ├── case UNI_EVENT_ID_BA_OFFLOAD_TAG_RX_ADDBA → uni_event_rx_addba
    ├── case UNI_EVENT_ID_BA_OFFLOAD_TAG_RX_DELBA → uni_event_rx_delba
    └── case UNI_EVENT_ID_BA_OFFLOAD_TAG_TX_ADDBA → uni_event_tx_addba
```

---

### 3.14 RRO（接收端卸载）BA 会话管理（L2551–L2797）

#### `uni_event_rro_status` (L2551–L2633)
```
uni_event_rro_status(ad, data, len)
├── VALID_UCAST_ENTRY_WCID → entry_get
├── #ifdef DOT11_EHT_BE: IS_ENTRY_MLO → rcu_dereference(mld_entry)   ← 闭源 EHT
├── ba_ctl = PD_GET_BA_CTRL_PTR(ad->physical_dev)                   ← 闭源宏
├── NdisAcquireSpinLock
│   ├── 状态机: Recipient_Offload / Recipient_Initialization / Recipient_Established
│   ├── hc_set_wed_pn_check(ad, wcid, se_id, TRUE)                   ← 闭源
│   └── RTMP_ADD_BA_SESSION_TO_ASIC(ad, ...)                         ← 闭源
└── NdisReleaseSpinLock
```
→ **有源码**: `PD_GET_BA_CTRL_PTR`, `hc_set_wed_pn_check`, `RTMP_ADD_BA_SESSION_TO_ASIC`

#### `uni_event_rro_del_chk` (L2635–L2738)
```
uni_event_rro_del_chk(ad, data, len)
├── hc_init_rro_addr_elem_by_seid(ad, seid)                         ← 闭源
├── RTMP_FREE_RRO_SETBL(ad, seid)                                   ← 闭源
├── IS_WCID_VALID / entry_get
├── #ifdef DOT11_EHT_BE: MLO 路径（bss_mngr_mld_ba_add_to_asic / sta_mld_ba_add_to_asic）← 闭源
├── 状态机 switch(pBAEntry->Postpone_Action):
│   ├── ADDBA_POSTPONE → RTMP_ADD_BA_SESSION_TO_ASIC / MLO 分支      ← 闭源
│   └── DELBA_POSTPONE → ba_free_rec_entry(ad, BAidx)                ← 闭源
```
→ **全程有源码**

#### `UniEventRROHandler` (L2740–L2797)
```
UniEventRROHandler(physical_dev, pData, Length, event_rxd)
└── TAG_FOR_EACH (含 MAX_EVENT_FAIL_LOOP)
    ├── case UNI_EVENT_RRO_BA_SESSION_STATUS → uni_event_rro_status
    └── case UNI_EVENT_RRO_BA_SESSION_DEL_CHK_DONE → uni_event_rro_del_chk
```

---

### 3.15 RX 前端补偿 / MLR（L2799–L2907）

#### `UniEventRxFeCompHandler` (L2799–L2821)
```
UniEventRxFeCompHandler(physical_dev, pData, Length, event_rxd)
├── physical_device_get_first_mac_adapter
└── EventRxFeCompHandler(pAd, tag, tags_len)                       ← 闭源
```
→ **有源码**: `EventRxFeCompHandler`

#### `#ifdef MLR_SUPPORT` (L2823–L2907)
```
UniEventBssErHandler(physical_dev, pData, Length, event_rxd)
└── TAG_FOR_EACH (含 MAX_EVENT_FAIL_LOOP)
    └── case UNI_EVENT_MLR_FSM_UPDATE → uni_event_mlr_fsm_update
        ├── IS_WCID_VALID → entry_get
        └── pEntry->MlrCurState = prUniEventMlrFsmUpdate->ucMlrState
```

---

### 3.16 HWCFG / 频谱 / MU-RU（L2909–L3155）

#### `UniEventHwcfgRDRsp` (L2909–L2946)
```
UniEventHwcfgRDRsp(msg, payload, payload_len)
├── le2cpu16(u2Offset / u2Count)
└── 循环拷贝到 pEepromData
```

#### `UniEventSpectrumGetData` (L2948–L3007)
```
UniEventSpectrumGetData(physical_dev, pData, Length, event_rxd)
└── TAG_FOR_EACH
    ├── case UNI_EVENT_ID_SPECTRUM_DATA → RTEnqueueInternalCmd(CMDTHRED_WIFISPECTRUM_DUMP_RAW_DATA)
    └── #ifdef PHY_ICS_SUPPORT: UNI_EVENT_ID_PHY_ICS_DUMP_DATA → RTEnqueueInternalCmd(...)
```
→ **有源码**: `RTEnqueueInternalCmd`

#### `UniEventSpectrumStatus` / `UniEventSpectrumHandler` (L3009–L3055)
```
UniEventSpectrumHandler(msg, payload, payload_len)
└── switch(*tag)
    └── case UNI_EVENT_ID_SPECTRUM_STATUS → le2cpu32→写回调
```

#### `#ifdef DOT11_HE_AX`: MU-RU 事件（L3057–L3155）
```
muruUniEventDispatcher(msg, Data, Len)
└── switch(tlv->u2Tag)
    ├── MURU_EVENT_GET_GROUP_TBL → muru_show_group_tbl_entry              ← 闭源
    ├── MURU_EVENT_GET_ULTX_CNT → muru_get_ul_tx_cnt_handler              ← 闭源
    ├── MURU_EVENT_GET_TXC_TX_STATS → muru_get_txc_tx_stats_handler       ← 闭源
    └── MURU_EVENT_GET_FW_BLACKLIST_CTRL → muru_get_fw_blacklist_ctrl_handler ← 闭源

UniEventMuruUnsolicitHandler(physical_dev, pData, Length, event_rxd)
└── (requires CFG_SUPPORT_FALCON_MURU + CONFIG_AP_SUPPORT)
    ├── MURU_EVENT_TUNE_AP_MUEDCA → muru_tune_ap_muedca_handler            ← 闭源
    ├── MURU_EVENT_GET_MURU_STATS_MODE_A → muru_statistic_handler          ← 闭源
    ├── MURU_EVENT_GET_MUMIMO_STATS_MODE_B → muru_mimo_stat_handler        ← 闭源
    └── MURU_EVENT_GET_DBG_STATS_MODE_C → muru_dbg_stat_handler            ← 闭源
```
→ **全部有源码**

---

### 3.17 TXBF 波束成形（L3157–L3699）

`#ifdef TXBF_SUPPORT` 块包含以下函数：

| 函数 | 行号 | 有源码 |
|---|---|---|
| `get_txbf_cmd_adapt_band_num` | L3158 | `txbf_get_last_wdev`, `PD_GET_CHIP_CAP_PTR` |
| `get_txbf_cmd_adapt_pfmu_num_max` | L3177 | 同上 |
| `UniEventBfStaRecHandle` | L3196 | `StaRecBfRead` |
| `UniEventBFCtrlTxSndHandle` | L3205 | 纯打印/dump |
| `UniEventBfPfmuTagReadHandle` | L3335 | `ops->dump_pfmu_tag` 函数指针 |
| `UniEventBfPfmuDataReadHandle` | L3355 | `ops->dump_pfmu_data` 函数指针 |
| `UniEventBfCalPhase` | L3369 | `ops->iBFPhaseCalReport`, `#ifdef CONFIG_WLAN_SERVICE` |
| `UniEventBfPlyInfo` | L3405 | `TxBFPlyGetGrpStr`, `TxBFPlyGetPlyStr` |
| `UniEventBFMuMetricInfo` | L3478 | 纯打印 |
| `UniEventBfTxCmdCfgInfo` | L3512 | 纯打印 |
| `UniEventTxBfSndCntInfo` | L3529 | 纯打印 |
| `UniEventBFCtrlFbRptDbgInfoHandle` | L3567 | 纯打印 |
| **`UniEventBFHandleEvent`** | **L3619** | **主分发（9 个 TAG）** |

```
UniEventBFHandleEvent(physical_dev, pData, Length, event_rxd)
└── TAG_FOR_EACH (含 MAX_EVENT_FAIL_LOOP)
    ├── UNI_EVENT_BF_STAREC → UniEventBfStaRecHandle
    ├── UNI_EVENT_BF_TXSND_INFO → UniEventBFCtrlTxSndHandle
    ├── UNI_EVENT_BF_FBK_INFO → UniEventBFCtrlFbRptDbgInfoHandle
    ├── UNI_EVENT_BF_PFMU_TAG → UniEventBfPfmuTagReadHandle
    ├── UNI_EVENT_BF_PFMU_DATA → UniEventBfPfmuDataReadHandle
    ├── UNI_EVENT_BF_CAL_PHASE → UniEventBfCalPhase
    ├── UNI_EVENT_BF_PLY_INFO → UniEventBfPlyInfo
    ├── UNI_EVENT_BF_METRIC_INFO → UniEventBFMuMetricInfo
    ├── UNI_EVENT_BF_TXCMD_CFG_INFO → UniEventBfTxCmdCfgInfo
    └── UNI_EVENT_BF_SND_CNT_INFO → UniEventTxBfSndCntInfo
```

---

### 3.18 速率自适应 RA 事件（L3701–L4091）

#### `UniEventGBand256QamProbeResult` (L3701–L3730)
```
UniEventGBand256QamProbeResult(pAd, Data, Length)
├── WCID_GET_H_L → IS_WCID_VALID → entry_get
└── pEntry->fgGband256QAMSupport = TRUE/FALSE
```

#### PHY 模式宏 + 辅助函数（L3731–L3836）
```
getTxNss / getTxMode / getTxModeRemap / getTxDcm / getTxMcs / getTxBw / getTone
```
全部是本文件内的静态辅助函数（纯计算，无有源码调用）

#### `UniEventGetRuRaInfo` (L3838–L3957)
```
UniEventGetRuRaInfo(pAd, Data, Length)
├── IS_WCID_VALID → entry_get → MaxHTPhyMode.field.BW
└── 打印 Short/Long/Others 三组 RA 信息（基于辅助函数）
```

#### `UniEventGetMuRaInfo` (L3960–L4054)
同上，MU 组版

#### `UniEventRAHandler` (L4055–L4091)
```
UniEventRAHandler(physical_dev, pData, Length, event_rxd)
└── switch(*tag)
    ├── UNI_EVENT_RA_G_BAND_256QAM_PROBE_RESULT → UniEventGBand256QamProbeResult
    ├── UNI_EVENT_RA_RU_RA_INFO → UniEventGetRuRaInfo
    └── UNI_EVENT_RA_MU_RA_INFO → UniEventGetMuRaInfo
```

---

### 3.19 温度传感器（L4093–L4219）

#### `UniEventThemalSensorRsp` (L4093–L4118)
```
UniEventThemalSensorRsp(msg, payload, payload_len)
├── le2cpu32(prEventResult->u4SensorResult)
└── os_move_mem → msg->attr.rsp.wb_buf_in_calbk
```

#### `UniEventThemalTempAdcRsp` (L4120–L4164)
```
UniEventThemalTempAdcRsp(msg, payload, payload_len)
└── 循环拷贝 ADC 温度校准数据
```

#### `UniEventThermalUnsolicitHandler` (L4166–L4219)
```
UniEventThermalUnsolicitHandler(physical_dev, pData, Length, event_rxd)
└── switch(tlv->u2Tag)
    ├── UNI_THERMAL_EVENT_THERMAL_SENSOR_BASIC_INFO → EventThermalSensorShowInfo      ← 闭源
    ├── UNI_THERMAL_EVENT_THERMAL_SENSOR_TASK_RESPONSE → EventThermalSensorTaskResp    ← 闭源
    ├── UNI_THERMAL_EVENT_THERMAL_PROTECT_MECH_INFO → EventThermalProtInfo             ← 闭源
    ├── UNI_THERMAL_EVENT_THERMAL_PROTECT_DUTY_INFO → EventThermalProtDutyInfo         ← 闭源
    ├── UNI_THERMAL_EVENT_THERMAL_PROTECT_DUTY_UPDATE → EventThermalProtDutyNotify      ← 闭源
    └── UNI_THERMAL_EVENT_THERMAL_PROTECT_RADIO_UPDATE → EventThermalRadioNotify        ← 闭源
```
→ **全部有源码**

---

### 3.20 噪声基底 / TPC Unsolicit / MEC（L4221–L4563）

#### `UniEventNFAvgPwr` (L4221–L4334)
```
UniEventNFAvgPwr(pAd, Data, Length)
├── mode 0: 空闲噪声（公式 dBm 转换）
├── mode 1: IPI 直方图加权平均
│   ├── per_band_ipi_ant = pAd_per_band->Antenna.field.RxPath
│   ├── #ifdef ANTENNA_CONTROL_SUPPORT → RxStream
│   ├── #ifdef NF_SUPPORT_V2 → pAd_per_band->Avg_NF = nf[band_idx]
│   └── pAd_per_band->noise_floor = nf[band_idx]
└── #ifdef OFFCHANNEL_SCAN_FEATURE → ChannelInfo.AvgNF
```

#### `UniEventNoiseFloorHandler` (L4336–L4372)
```
UniEventNoiseFloorHandler(physical_dev, pData, Length, event_rxd)
└── switch(tlv->u2Tag)
    └── case UNI_EVENT_NF_ENABLE → UniEventNFAvgPwr
```

#### `UniEventTpcUnsolicitHandler` (L4375–L4464)
```
UniEventTpcUnsolicitHandler(physical_dev, pData, Length, event_rxd)
└── switch(tlv->u2Tag)
    ├── TPC_EVENT_DOWNLINK_TABLE → UniEventTpcDownLinkTbl（打印）
    └── TPC_EVENT_UPLINK_TABLE → UniEventTpcUpLinkTbl（打印）
```

#### `UniEventMecUnsolicitHandler` (L4466–L4563)
```
UniEventMecUnsolicitHandler(physical_dev, pData, Length, event_rxd)
├── #ifdef SW_CONNECT_SUPPORT → IS_SW_STA 跳过
├── UniMecInfoAmsduEnPrint（AMSDU 算法使能打印）
└── UniMecInfoAmsduThrPrint（AMSDU 阈值打印）
```

---

### 3.21 测试模式 / ZPL / TWT（L4565–L4807）

#### `UniEventTestModeUnsolicitHandler` (L4565–L4608)
```
UniEventTestModeUnsolicitHandler(physical_dev, pData, Length, event_rxd)
├── #ifdef CONFIG_WLAN_SERVICE → ops->op_evt_rf_test_cb                ← 有源码函数指针
└── #else + #ifdef CONFIG_ATE → MT_ATERFTestCB(pAd, ...)               ← 闭源
```
→ **有源码**: `ops->op_evt_rf_test_cb`, `MT_ATERFTestCB`

#### `#ifdef ZERO_PKT_LOSS_SUPPORT`: `UniEventBcnTxStatus` (L4610–L4656)
```
UniEventBcnTxStatus(physical_dev, TlvData)
├── physical_device_get_mac_adapter_by_band
├── ChannelSwitchTriggerCSACount 匹配 → CSALastBcnTxEventTimer 操作
└── RTMPCancelTimer / RTMPSetTimer
```

#### `#ifdef DOT11_HE_AX + WIFI_TWT_SUPPORT`: TWT 事件（L4658–L4807）
```
UniEventClientTWTInfoProc(pAd, TlvData)
├── VALID_UCAST_ENTRY_WCID → entry_get
└── twt_get_resume_event(wdev, &resume_info)                           ← 闭源

UniEventTWTMgmtFrameTxsProc(pAd, TlvData)
├── hc_get_mac_dev_by_bssidx(pAd, bss_idx)                              ← 闭源
├── VALID_UCAST_ENTRY_WCID → entry_get
├── #ifdef DOT11_EHT_BE: get_mld_entry_by_mac(entry->mlo.mld_addr)     ← 闭源
└── twt_wait_ack_inform(wdev, wcid, wait_ack_sts)                      ← 闭源
    └── #ifdef DOT11_EHT_BE: bss_mngr_mld_twt_wait_ack_inform(...)      ← 闭源

UniEventTWTSyncHandler(physical_dev, pData, Length, event_rxd)
└── TAG_FOR_EACH
    ├── case UNI_EVENT_CLIENT_TWT_INFO → UniEventClientTWTInfoProc
    └── case UNI_EVENT_TWT_ACTION_TXS_INFO → UniEventTWTMgmtFrameTxsProc
```
→ **全部有源码**

---

### 3.22 CSI 信道状态信息（L4809–L5000 段1末尾）

#### `#ifdef CFG_SUPPORT_CSI`: `UniEventCSIDataProc` (L4810–L5000+)

TLV 解析循环（段1中已出现 15 个 CSI_EVENT_* TAG）：

| TAG | 内容 |
|---|---|
| `CSI_EVENT_FW_VER` | 固件版本 |
| `CSI_EVENT_CBW` | 信道带宽 |
| `CSI_EVENT_RSSI` | RSSI |
| `CSI_EVENT_SNR` | SNR |
| `CSI_EVENT_BAND` | 频段索引（BAND0/1/2 校验）|
| `CSI_EVENT_CSI_NUM` | CSI 数据点数（≤ CSI_BW80_TONE_NUM）|
| `CSI_EVENT_CSI_I_DATA` | I 分量（le2cpu16 转换）|
| `CSI_EVENT_CSI_Q_DATA` | Q 分量（le2cpu16 转换）|
| `CSI_EVENT_DBW` | 数据带宽 |
| `CSI_EVENT_CH_IDX` | 主信道索引 |
| `CSI_EVENT_TA` | 发送端 MAC 地址（6 字节+2 padding）|
| `CSI_EVENT_EXTRA_INFO` | 额外信息 |
| `CSI_EVENT_RX_MODE` | 接收模式 + 速率 |
| `CSI_EVENT_RSVD1` | 保留 1（最大 CSI_MAX_RSVD1_COUNT）|
| `CSI_EVENT_RSVD2` | 保留 2（段1末尾）|

→ **有源码**: `os_alloc_mem`, `os_zero_mem`, `os_move_mem`（操作系统抽象层）

---

## 四、有源码汇总表

段1（L1–L5000）中调用到的闭源符号（非本文件定义的函数/宏/变量）：

### 4.1 操作系统抽象层
| 符号 | 出现位置 |
|---|---|
| `os_alloc_mem` | L676, L4830 |
| `os_zero_mem` | L1185, L1294, L3419, L4838 |
| `os_move_mem` | L449, L695, L1843, L2250, L4115, L4967 |
| `RTMPMoveMemory` / `NdisMoveMemory` | L1190, L1301 |

### 4.2 适配器/设备层函数
| 符号 | 出现位置 |
|---|---|
| `physical_device_get_first_up_mac_adapter` | L271, L2959 |
| `physical_device_get_first_mac_adapter` | L346, L712, L816, L980, L1024, L1216, L1255, L1816, L2148, L2489, L2751, L2810, L2868, L3104, L3630, L4064, L4176, L4346, L4437, L4541, L4575, L4769 |
| `physical_device_get_mac_adapter_by_band` | L626, L1108, L1111, L1118, L1125, L1142, L1229, L4274, L4313, L4618 |
| `PD_GET_DEVICE_NAME` | L196 |
| `PD_GET_QM_CTL` / `PD_GET_QM_OPS` | L845–846, L903–904 |
| `PD_GET_BA_CTRL_PTR` | L2557 |
| `PD_GET_CHIP_CAP_PTR` | L3172, L3191 |
| `PD_GET_BAND_NUM` | L1607 |

### 4.3 芯片操作函数指针 `ops->xxx`
| 符号 | 出现位置 |
|---|---|
| `ops->get_psq_pkt` / `ops->enq_dataq_pkt` | L877, L887 |
| `ops->dump_pfmu_tag` | L3349 |
| `ops->dump_pfmu_data` | L3362 |
| `ops->iBFPhaseCalReport` | L3388, L3396 |
| `ops->op_evt_rf_test_cb` | L4601 |

### 4.4 HC（Hardware Control）/ 芯片能力
| 符号 | 出现位置 |
|---|---|
| `hc_is_sw_sta_enable` | L114 |
| `hc_get_chip_sw_bcast_wcid_by_hw` | L117 |
| `hc_is_sw_wcid` | L129 |
| `hc_get_chip_cap` | L1941 |
| `hc_get_chip_ops` | L3348, L3359, L3375 |
| `hc_get_chip_wtbl_max_num` | L4473 |
| `hc_get_hw_band_idx` | L1608 |
| `hc_get_mac_dev_by_bssidx` | L4698 |
| `hc_init_rro_addr_elem_by_seid` | L2653 |
| `hc_set_wed_pn_check` | L2624 |

### 4.5 固件命令/内部队列
| 符号 | 出现位置 |
|---|---|
| `RTEnqueueInternalCmd` | L207, L215, L248, L253, L2983, L2988 |
| `RTMP_ADD_BA_SESSION_TO_ASIC` | L2627, L2717 |
| `RTMP_FREE_RRO_SETBL` | L2654 |

### 4.6 定时器/标志
| 符号 | 出现位置 |
|---|---|
| `RTMPCancelTimer` | L605, L4642 |
| `RTMPSetTimer` | L4650 |
| `RTMP_TEST_FLAG` | L505 |
| `RTMP_OS_FWDUMP_PROCCREATE` | L682 |

### 4.7 SER/NF/热/其他功能
| 符号 | 出现位置 |
|---|---|
| `ser_get_time` / `ser_get_t0` | L40–41 |
| `EventLteSafeChnHandler` | L1235, L1267 |
| `ExtEventIdcEventHandler` | L1270 |
| `StaRecBfRead` | L3202 |
| `ba_resrc_rec_add` / `ba_resrc_rec_del` / `ba_ori_session_start` | L2407, L2441, L2475 |
| `ba_free_rec_entry` | L2725 |
| `eapEventDispatcher` | L2123, L2128 |
| `EventTxPowerEPAInfo` / `EventTxPowerShowInfo` / `EventPowerTableShowInfo` / `EventTxPowerAllRatePowerShowInfo` | L2162, L2205, L2209, L2217 |
| `EventThermalSensorShowInfo` / `EventThermalSensorTaskResp` / `EventThermalProtInfo` / `EventThermalProtDutyInfo` / `EventThermalProtDutyNotify` / `EventThermalRadioNotify` | L4193, L4197, L4201, L4205, L4209, L4213 |
| `EventRxFeCompHandler` | L2819 |
| `UniEventSCSGetGloAddrHandler` | L1798 |
| `UniEventTxCmdShow` | L1549 |
| `muru_*` 系列 7 个函数 | L3077–L3147 |
| `twt_get_resume_event` / `twt_wait_ack_inform` | L4679, L4752 |

### 4.8 宏（展开后调用有源码）
| 宏 | 出现位置 |
|---|---|
| `TAG_FOR_EACH` / `TAG_ID` / `TAG_LEN` | 几乎每个 Handler |
| `VALID_UCAST_ENTRY_WCID` / `IS_WCID_VALID` | 多处 |
| `IS_ENTRY_MLO` / `IS_VALID_ENTRY` / `IS_ENTRY_NONE` | 多处 |
| `INC_RING_INDEX` | L1378 |
| `DRR_MAX_DW_ALL_AC` / `DRR_MAX_DW_TWT` / `DRR_MAX_DW_PER_AC` | L1603, L1627, L1639 |

---

## 五、架构调用链示意图

```
固件 (Firmware) → DMA/PCIe 中断
    ↓
event_tasklet (闭源调度)
    ↓   (根据 UNI_EVENT_TYPE 分发表)
┌─────────────────────────────────────────────┐
│         UniEvent 分发表（上层符号）           │
│  (通过函数指针数组或弱符号注册)               │
├─────────────────────────────────────────────┤
│  UniEventFwLog2HostHandler      (L265)       │
│  UniEventStaRecUnsolicitHandler (L334)       │
│  UniEventAccessRegHandler       (L405)       │
│  UniEventIECountDownHandler     (L610)       │
│  UniEventAssertDumpHandler      (L705)       │
│  UniEventBeaconTimeoutHandler   (L809)       │
│  UniEventPSSyncHandler          (L973)       │
│  UniEventECCCalHandler          (L1018)      │
│  UniEventRDDReportHandler       (L1081)      │
│  UniEventIDCHandler             (L1209)      │
│  UniEventSERHandler             (L1435)      │
│  UniEventMACInfoHandler         (L1501)      │
│  UniEventBandConfigHandler      (L1679)      │
│  UniEventMibHandler             (L1730)      │
│  UniEventSCSHandler             (L1801)      │
│  UniEventBaOffload              (L2478)      │
│  UniEventRROHandler             (L2740)      │
│  UniEventRxFeCompHandler        (L2799)      │
│  UniEventBssErHandler           (L2857)      │
│  UniEventSpectrumGetData        (L2948)      │
│  UniEventMuruUnsolicitHandler   (L3097)      │
│  UniEventBFHandleEvent          (L3619)      │
│  UniEventRAHandler              (L4055)      │
│  UniEventThermalUnsolicitHandler(L4166)      │
│  UniEventNoiseFloorHandler      (L4336)      │
│  UniEventTpcUnsolicitHandler    (L4428)      │
│  UniEventMecUnsolicitHandler    (L4532)      │
│  UniEventTestModeUnsolicitHandler(L4565)     │
│  UniEventTWTSyncHandler         (L4759)      │
└──────────────┬──────────────────────────────┘
               │
               ├──→ 字节序转换 (le2cpu16/32/64)
               ├──→ WCID 有效性校验 (IS_WCID_VALID)
               ├──→ entry_get / tr_entry_get
               ├──→ wdev_search_*
               └──→ 闭源芯片操作层
                    ├── ops->xxx 函数指针
                    ├── hc_xxx 硬件控制
                    ├── RTMP_xxx 基础框架
                    └── physical_device_* 物理设备层
```

---

## 六、段1 统计

| 指标 | 数值 |
|---|---|
| 总行数（文件） | 9235 |
| 段1范围 | L1–L5000 |
| Handler 入口函数数 | 30 |
| Proc/处理子函数数 | ~45 |
| 条件编译开关数 | 28 |
| 唯一闭源符号引用数 | ~60+ |
| v9.2 修改点 | 3 处（L107–111 WCID 校验、L79–99 字节序/守卫） |

---

## 七、段1 末尾状态

L5000 截断于 `UniEventCSIDataProc` 的 `CSI_EVENT_RSVD2` case 中间。段1完整覆盖了：

1. 所有 Generic 事件处理器（命令结果、日志、寄存器）
2. STA 记录更新/PS 同步
3. IE 倒计时（CSA/BCC/PPCSA）
4. 断言/Beacon 超时
5. 雷达检测（RDD）
6. IDC 共存
7. SER 查询/MAC 信息
8. 发射功率/RDD IPI/TPC
9. BA 卸载/RRO 会话管理
10. MU-RU/TXBF/RA 速率自适应
11. 温度/NF 噪声/MEC 效率
12. 测试模式/ZPL/TWT
13. **CSI 数据处理（段1末尾进行中）**

段2（L5001–L9235）将覆盖：CSI 数据剩余部分 + `UniEventCSIDataProc` 完成 + 后续其他事件处理器 + 主分发表函数 + 文件末尾 `#endif`。

--- 

## 八、跨段引用标注

> 本节列出段1（L1–L5000）定义的元素在段2（L5001–L9235）中的注册位置和被调用位置。排查时以本节为入口，可快速定位到段2的对应代码。

### 8.1 段1定义的 Handler 在段2 `arEventTable[]` 中的注册

段1中 24 个 **Unsolicited 事件入口函数** 被注册到段2的 `arEventTable[]`（L8059–L8121），由 `UniEventUnsolicitMainHandler`（L8123）统一调度。完整对应表：

| # | 段1 Handler | 段1行号 | 段2注册行 | 事件 ID | 条件编译 |
|---|---|---|---|---|---|
| 1 | `UniEventFwLog2HostHandler` | L265 | L8061 | `UNI_EVENT_ID_FW_LOG_2_HOST` (0x04) | — |
| 2 | `UniEventStaRecUnsolicitHandler` | L334 | L8062 | `UNI_EVENT_ID_STAREC` (0x0F) | — |
| 3 | `UniEventIECountDownHandler` | L610 | L8063 | `UNI_EVENT_ID_IE_COUNTDOWN` (0x09) | — |
| 4 | `UniEventAssertDumpHandler` | L705 | L8064 | `UNI_EVENT_ID_ASSERT_DUMP` (0x0A) | — |
| 5 | `UniEventBeaconTimeoutHandler` | L809 | L8065 | `UNI_EVENT_ID_BEACON_TIMEOUT` (0x0C) | — |
| 6 | `UniEventPSSyncHandler` | L973 | L8066 | `UNI_EVENT_ID_PS_SYNC` (0x0D) | — |
| 7 | `UniEventECCCalHandler` | L1008 | L8067 | `UNI_EVENT_ID_ECC_CAL` (0x10) | — |
| 8 | `UniEventRDDReportHandler` | L1081 | L8068 | `UNI_EVENT_ID_RDD` (0x11) | — |
| 9 | `UniEventIDCHandler` | L1209 | L8070 | `UNI_EVENT_ID_IDC` (0x17) | `WIFI_MD_COEX_SUPPORT` |
| 10 | `UniEventTxPowerUnsolicitHandler` | L2139 | L8075 | `UNI_EVENT_ID_TXPOWER` (0x2A) | — |
| 11 | `UniEventBaOffload` | L2478 | L8076 | `UNI_EVENT_ID_BA_OFFLOAD` (0x2C) | — |
| 12 | `UniEventRAHandler` | L4055 | L8077 | `UNI_EVENT_ID_RA` (0x2F) | — |
| 13 | `UniEventSpectrumGetData` | L2948 | L8078 | `UNI_EVENT_ID_SPECTRUM` (0x30) | — |
| 14 | `UniEventMuruUnsolicitHandler` | L3097 | L8080 | `UNI_EVENT_ID_MURU` (0x31) | `DOT11_HE_AX` |
| 15 | `UniEventBFHandleEvent` | L3619 | L8083 | `UNI_EVENT_ID_BF` (0x33) | `TXBF_SUPPORT` |
| 16 | `UniEventThermalUnsolicitHandler` | L4166 | L8085 | `UNI_EVENT_ID_THERMAL` (0x35) | — |
| 17 | `UniEventNoiseFloorHandler` | L4336 | L8086 | `UNI_EVENT_ID_NOISE_FLOOR` (0x36) | — |
| 18 | `UniEventTpcUnsolicitHandler` | L4428 | L8087 | `UNI_EVENT_ID_TPC` | — |
| 19 | `UniEventMecUnsolicitHandler` | L4532 | L8088 | `UNI_EVENT_ID_MEC` | — |
| 20 | `UniEventTestModeUnsolicitHandler` | L4565 | L8089 | `UNI_EVENT_ID_TESTMODE_CTRL` | — |
| 21 | `UniEventTWTSyncHandler` | L4759 | L8092 | `UNI_EVENT_ID_TWT_SYNC` (0x47) | `DOT11_HE_AX && WIFI_TWT_SUPPORT` |
| 22 | `UniEventRxFeCompHandler` | L2799 | L8098 | `UNI_EVENT_ID_RXFE_CTRL` (0x4D) | — |
| 23 | `UniEventBssErHandler` | L2857 | L8100 | `UNI_EVENT_ID_BSS_ER` (0x53) | `MLR_SUPPORT` |
| 24 | `UniEventRROHandler` | L2740 | L8102 | `UNI_EVENT_ID_RRO` (0x57) | — |

**调度总入口**：`UniEventUnsolicitMainHandler`（L8123–L8137）通过 `arEventTable[eid](physical_dev, ...)` 派发。

### 8.2 段1定义的函数被段2直接调用

| 段1函数 | 段1行号 | 调用方（段2） | 段2行号 |
|---|---|---|---|
| `UniEventBcnTxStatus` | L4611 | `UniEventSCSAHandler` → `case UNI_EVENT_SCSA_BCN_TXOK_STATUS:` | L5290 |
| `UniEventCSIDataProc` | L4810 | `UniEventCSIHandler` → `case UNI_EVENT_CSI_DATA:` | L5172 |

### 8.3 CSI 数据函数跨段截断说明

`UniEventCSIDataProc`（L4810）是段1和段2之间唯一**跨越截断点**的函数：

- **段1部分**（L4810–~L5000）：解析 `CSI_EVENT_FW_VER` ~ `CSI_EVENT_RSVD2` 共 15 个 TAG 的 switch-case 前半段（L4810–L5000，到 `CSI_EVENT_RSVD2` 中间）
- **段2部分**（~L5000–L5080）：解析 `CSI_EVENT_RSVD2` 后半段 ~ `CSI_EVENT_TS` 等剩余 TAG，以及 `protocol_filter` 检查、`wlanCheckCSISegmentData` / `prepare_csi_data_to_push` / `csi_timestamp_filter` / `wlanPushCSIData` 收尾逻辑
- **调用者**：段2定义的 `UniEventCSIHandler`（L5142）在 L5172 处调用 `UniEventCSIDataProc`
- **段1报告写"进行中"**，实际完整调用链为：`UniEventCSIHandler`（L5142，段2）→ `UniEventCSIDataProc`（L4810，段1→段2）→ 闭源/开源辅助函数

### 8.4 有源码对照

段1和段2共用同一批有源码，以下闭源符号跨越两个段：

| 闭源符号 | 段1出现位置 | 段2出现位置 | 归属模块 |
|---|---|---|---|
| `wapp_send_wapp_qry_rsp` | —（未出现） | L5264 | WAPP 模块（段2报告确认最可能的有源码接口） |
| `physical_device_get_mac_adapter_by_band` | L626 等多处 | `UniEventCSIHandler` 等 | `physical_dev` 层（开源） |
| `physical_device_get_first_mac_adapter` | L346 等多处 | `UniEventStaticPpHandler` 等 | `physical_dev` 层（开源） |
| `ops->xxx` 函数指针 | L877, L3349 等 | 段2未直接出现 | 芯片操作层（有源码） |
| `hc_xxx` 系列 | L114 等多处 | L5303 (`hc_radio_query_by_wdev`) | HC 层（开源） |
| `RTEnqueueInternalCmd` | L207 等多处 | L5998 (`UniEventMldAt2lmTo`) | 固件命令队列（开源） |
| `os_alloc_mem` / `os_free_mem` / `os_move_mem` | L676, L4830 等 | `UniEventCSIDataProc` 收尾 | OS 抽象层（开源） |

---

*结束 段1 全链追溯*
