# 全链追溯报告：andes_mt.c（5670 行）

**文件路径：** `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/andes_mt.c`
**构建阶段：** AMP（独立 MCU）  
**MCU 目标：** Andes N9 / CR4（双 MCU 架构）  
**角色：** Host ↔ MCU 之间的命令/事件桥梁

---

## 一、文件概览

| 指标 | 值 |
|---|---|
| 总行数 | 5670 |
| 函数数 | ~90+ |
| 条件编译宏 | 40+ |
| 有源码调用点 | ~25+ |
| 核心数据结构 | `cmd_msg`, `EVENT_RXD`, `RTMP_ADAPTER`, `_RTMP_CHIP_OP`, `MCU_CTRL` |

### 依赖链

```
andes_mt.c
 ├─ rt_config.h                     ← 核心驱动头（含所有 RTMP 数据结构）
 ├─ hdev/hdev_basic.h               ← TXRX_STAT_SUPPORT 时引入
 └─ phy/rlm_cal_cache.h             ← RLM_CAL_CACHE_SUPPORT || PRE_CAL_TRX_SET2_SUPPORT 时引入
      └─ 有源码：rlm_cal_cache_*.o（预校准缓存写 flash）
```

---

## 二、条件编译分支全清单

按功能域分组，列出所有 `#ifdef`/`#if defined` 条件及覆盖的行范围：

### 2.1 基础设施 / 总线

| 宏 | 范围 | 作用 |
|---|---|---|
| `RTMP_PCI_SUPPORT \|\| RTMP_RBUS_SUPPORT` | 4295–4299 | PCI/RBUS 总线数据包释放 |
| `CFG_BIG_ENDIAN` | 多处 | 大小端转换（事件 RXD、MURU、EDCCA、TMR 等） |
| `CONFIG_TRACE_SUPPORT` | 4253–4261 | Trace 事件记录 |

### 2.2 STA / AP 模式

| 宏 | 范围 | 作用 |
|---|---|---|
| `CONFIG_STA_SUPPORT` | 73–87, 141–173, 1272–1276, 3657–3661, 参 `ExtEventRoamingDetectionHandler` | STA 漫游检测、Beacon 丢失 STA 分支 |
| `CONFIG_AP_SUPPORT` | 92–95, 104–140, 1278–1281, 1808–1813, 1893–1897, 1908–1912, 1925–1934, 2265–2268, 2290–2331 | AP 模式 Beacon、CSA、MURU |

### 2.3 Wi-Fi 标准特性

| 宏 | 范围 | 作用 |
|---|---|---|
| `DOT11_HE_AX` | 1454–1458, 1809–1811, 1823–1825, 1876–1878, 1929–1933, 2272–2334, 3815–3823, 3880–3886, 5645–5670 | HE (Wi-Fi 6) 特性：BCC notify、MURU、TWT |
| `DOT11_EHT_BE` | 1727–1740 | EHT (Wi-Fi 7) MLO BA 处理 |
| `DOT11V_MBSSID_SUPPORT` | 1780–1951 | 多 BSSID Beacon offload |
| `BCN_V2_SUPPORT` | 1817–1938 | Beacon V2 格式（1.5K Beacon） |
| `TXBF_SUPPORT` (with `MT_MAC`) | 1430–1528 | 波束成形状态读取 |
| `WIFI_TWT_SUPPORT` | 3881–3886, 5645–5670 | TWT（目标唤醒时间）恢复 |
| `WIFI_SPECTRUM_SUPPORT` | 227–607 | 频谱捕获 |

### 2.4 测试 / 调试

| 宏 | 范围 | 作用 |
|---|---|---|
| `CONFIG_ATE` | 1117–1119, 1451–1459, 3714–3717 | ATE 测试模式 |
| `CONFIG_WLAN_SERVICE` | 3695–3711 | WLAN 服务 RF 测试（覆盖 ATE 分支） |
| `FW_LOG_DUMP` | 多处 1173–1176, 1232–1243, 1637–1659, 1651–1659 | FW 日志主机制程 / Ethernet 输出 |
| `FW_DUMP_SUPPORT` | 1356–1386 | FW assert dump 缓冲区 |
| `PHY_ICS_SUPPORT` | 1138–1260 | PHY ICS 调试数据 |
| `INTERNAL_CAPTURE_SUPPORT` | 609–1136 | 内部捕获（ICAP）I/Q 数据 |

### 2.5 校准 / 射频

| 宏 | 范围 | 作用 |
|---|---|---|
| `RLM_CAL_CACHE_SUPPORT` | 26–28, 3269–3561 | 预校准缓存 |
| `PRE_CAL_TRX_SET2_SUPPORT` | 26–28, 3269–3561 | 预校准 TRX Set 2 |
| `PRE_CAL_TRX_SET1_SUPPORT` | 1661–1664 | 预校准 TRX Set 1 |
| `MT_DFS_SUPPORT` | 180–209, 3720–3725 | DFS 雷达检测 |
| `NF_SUPPORT_V2` | 2650–2653 | Noise Floor V2 |
| `OFFCHANNEL_SCAN_FEATURE` | 2646–2659 | 离道扫描 NF |

### 2.6 共存

| 宏 | 范围 | 作用 |
|---|---|---|
| `COEX_SUPPORT` | 1675–1778, 3642–3647 | 蓝牙共存 |
| `WIFI_MD_COEX_SUPPORT` | 3869–3873, 4812–4859 | LTE/Wi-Fi 共存 |
| `DABS_QOS` | 3797–3802 | DABS QoS |

### 2.7 协议 / 上层

| 宏 | 范围 | 作用 |
|---|---|---|
| `CONFIG_HOTSPOT_R2` | 2380–2478, 3787–3796 | Hotspot 2.0 报文重处理 |
| `IGMP_TVM_SUPPORT` | 2511–2534, 3859–3863 | IGMP 组播表 offload |
| `IGMP_SNOOP_SUPPORT && IGMP_SNOOPING_OFFLOAD` | 2495–2497 | IGMP 侦听统计 |
| `CONFIG_MAP_SUPPORT` | 2673–2762 | EasyMesh MAP TX/RX rate |
| `EAP_STATS_SUPPORT` | 2767–2788, 2794–2806 | EAP 统计 |

### 2.8 驱动特性

| 宏 | 范围 | 作用 |
|---|---|---|
| `WIFI_UNIFIED_COMMAND` | 480–499, 660–664, 669–673, 679–684, 1180–1198, 4190–4196, 4214–4227, 4247–4251, 4987–4995 | 统一命令接口（替代旧 MtCmd*） |
| `RACTRL_FW_OFFLOAD_SUPPORT` | 1262–1335, 3563–3625, 3666–3675, 3810–3814 | 速率控制 FW offload |
| `SW_CONNECT_SUPPORT` | 1538–1541, 1596–1598, 1615–1619, 2147–2149, 2163–2167, 3599–3602 | 软件连接 STA |
| `CFG_SUPPORT_FALCON_MURU` | 2290–2331 | Falcon MU-RU 调度 |
| `CFG_SUPPORT_FALCON_SR` | 3851–3855 | Falcon SR |
| `CFG_SUPPORT_CSI` | 3875–3879, 5264–5643 | CSI（信道状态信息） |
| `LED_CONTROL_SUPPORT` | 4961–5262 | LED 控制 |
| `WIFI_IAP_STA_DUMP_FEATURE` | 2776–2781, 2865–2869, 2893–2895 | IAP STA 转储 |

### 2.9 Flash / 存储

| 宏 | 范围 | 作用 |
|---|---|---|
| `RTMP_FLASH_SUPPORT` | 3414–3418 | Flash 写入（预校准数据） |
| `E2P_FLASH_MODE / E2P_BIN_MODE` | 3416–3426 | EEPROM 访问模式分支 |

---

## 三、函数调用链分析

### 3.1 顶层事件入口（从 IRQ/中断到底层分发）

```
IRQ handler（驱动层）
  └─ AndesMTRxEventHandler(L4294)           ← 原始二进制事件数据入口
       ├─ AndesAllocCmdMsg                   ← 分配 cmd_msg（闭源：调 OS 内存）
       ├─ AndesAppendCmdMsg                  ← 拷贝 payload
       └─ AndesMTRxProcessEvent(L4229)       ← 核心事件路由
            ├─ [WIFI_UNIFIED_COMMAND] AndesMTRxProcessUniEvent(L4215)
            │    ├─ UniEventUnsolicitMainHandler    ← 非请求事件统一路径
            │    └─ HandleSeqNonZeroNormalEvents    ← 带序列号应答事件
            ├─ IsUnsolicitedEvent(L3255)           ← 判断是否非请求事件
            │   条件：seq==0 || EXT_EVENT_FW_LOG_2_HOST || THERMAL_PROTECT || ASSERT_DUMP || PS_SYNC || HERA_INFO_CTRL
            ├─ HandlSeq0AndOtherUnsolicitedEvents(L4006)
            │    └─ UnsolicitedEventHandler(L3960)
            │         ├─ EVENT_CH_PRIVILEGE → EventChPrivilegeHandler
            │         └─ EXT_EVENT → EventExtEventHandler(L3627)    ← 主分发器
            └─ HandleSeqNonZeroNormalEvents(L4165)  ← 序列号匹配 Ack 队列
                 ├─ HandleLayer1Events(L4088)
                 │    ├─ HandleNormalLayer1Events → CallEventHookHandlerOrDumpErrorMsg
                 │    │    └─ msg->attr.rsp.handler(msg, data, len)  ← 回调 cmd_msg 注册的 handler
                 │    └─ EventLenVariableHandler
                 └─ HandleLayer0Events(L4121)
                      ├─ GenericEventHandler → EventGenericEventHandler / EventExtGenericEventHandler
                      └─ HandleNormalLayer1Events / EventLenVariableHandler
```

### 3.2 EventExtEventHandler 分支总表（主事件分发器）

这是文件中最关键的函数（L3627–L3896），将近 40 个 case 分支：

| ExtEID | Handler | 边界类型 |
|---|---|---|
| EXT_EVENT_CMD_RESULT | `EventExtCmdResult` | 无（打印） |
| EXT_EVENT_ID_PS_SYNC | `ExtEventPsSyncHandler` | → `qm_ops->get_psq_pkt / enq_dataq_pkt` |
| EXT_EVENT_FW_LOG_2_HOST | `ExtEventFwLog2HostHandler` | → `RTEnqueueInternalCmd(CMDTHRED_FW_LOG_TO_FILE)` / `fw_log_to_ethernet` |
| EXT_EVENT_BT_COEX [COEX] | `ExtEventBTCoexHandler` | → `wlan_config_set_ba_txrx_wsize`, `ba_*_session_tear_down` |
| EXT_EVENT_THERMAL_PROTECT | `EventThermalProtectHandler` | → 子分发（见 3.3） |
| EXT_EVENT_PRETBTT_INT | `ExtEventPretbttIntHandler` | → `RTMP_HANDLE_PRETBTT_INT_EVENT`（宏→寄存器操作） |
| EXT_EVENT_ID_ROAMING_DETECTION [STA] | `ExtEventRoamingDetectionHandler` | 无（STA 标志位） |
| EXT_EVENT_BEACON_LOSS | `ExtEventBeaconLostHandler` | → `UpdateBeaconHandler`（AP）/ 标志位（STA） |
| EXT_EVENT_RA_THROUGHPUT_BURST [RACTRL] | `ExtEventThroughputBurst` | → `HW_SET_RTS_THLD`（宏→寄存器） |
| EXT_EVENT_G_BAND_256QAM_PROBE [RACTRL] | `ExtEventGBand256QamProbeResule` | 无（entry 标志位） |
| EXT_EVENT_ID_ASSERT_DUMP | `ExtEventAssertDumpHandler` | → `RTMP_OS_FWDUMP_PROCCREATE` |
| EXT_EVENT_ID_BF_STATUS_READ [MT_MAC+TXBF] | `ExtEventBfStatusRead` | → `ops->dump_pfmu_tag/data`, `ops->iBFPhaseCalReport`, `TxBf*` |
| EXT_EVENT_ID_MEC_INFO_READ | `ExtEventMecInfoRead` | 无（打印+标志位） |
| EXT_EVENT_ID_RF_TEST [WLAN_SERVICE/ATE] | `ops->op_evt_rf_test_cb` / `MT_ATERFTestCB` | → chip_ops / ATE 有源码 |
| EXT_EVENT_ID_RDD_REPORT [DFS] | `ExtEventRddReportHandler` | → `WrapDfsRddReportHandle`, `dfs_update_radar_info` |
| EXT_EVENT_ID_RDD_IPI_HIST_CTRL | `ExtEventIdlePwrReportHandler` | 无（打印） |
| EXT_EVENT_ID_MAX_AMSDU_LENGTH_UPDATE | `ExtEventMaxAmsduLengthUpdate` | 无（entry 字段更新） |
| EXT_EVENT_ID_BA_TRIGGER | `ExtEventBaTriggerHandler` | → `ba_ori_session_start` |
| EXT_EVENT_ID_WIFI_SPECTRUM [SPECTRUM] | `ExtEventWifiSpectrumHandler` | → `RTEnqueueInternalCmd(CMDTHRED_WIFISPECTRUM_DUMP_RAW_DATA)` |
| EXT_EVENT_CSA_NOTIFY | `ExtEventCswNotifyHandler` | → `ChannelSwitchingCountDownProc` |
| EXT_EVENT_TMR_CALCU_INFO | `ExtEventTmrCalcuInfoHandler` | → `TmrReportParser` |
| EXT_EVENT_ID_BSS_ACQ_PKT_NUM | `ExtEventBssAcQPktNumHandler` | → `mt_dynamic_wmm_be_tx_op` |
| EXT_EVENT_ID_TXLPF/_TXIQ/_TXDC/_RXFI/_RXFD_CAL_INFO [CALCACHE] | `ExtEvent*CalInfoHandler` (5个) | → `RTEnqueueInternalCmd(CMDTHRED_PRECAL_*)` / `RlmCalCache*` |
| EXT_EVENT_ID_THERMAL_FEATURE_CTRL | `EventThermalHandler` | → 子分发（见 3.3） |
| EXT_EVENT_ID_TX_POWER_FEATURE_CTRL | `EventTxPowerHandler` | → 子分发（见 3.3） |
| EXT_EVENT_ID_INFORM_HOST_REPROCESS_PKT [HOTSPOT] | `ExtEventReprocessPktHandler` | → `token_tx_deq`, `send_data_pkt` |
| EXT_EVENT_ID_GET_CR4_HOTSPOT_CAPABILITY [HOTSPOT] | `ExtEventGetHotspotCapabilityHandler` | 无（打印） |
| EXT_EVENT_ID_FASTPATH_RPT [DABS_QOS] | `ExtEventFastPathRptHandler` | → DABS 有源码 |
| EXT_EVENT_ID_HERA_INFO_CTRL | `HeRaEventDispatcher` | → `ExtEventGetRuRaInfo` / `ExtEventGetMuRaInfo`（纯打印） |
| EXT_EVENT_GET_CR4_TX_STATISTICS | `ext_event_get_cr4_multi_tx_statistics` | 无（entry 统计更新） |
| EXT_EVENT_GET_TX_STATISTIC [RACTRL] | `event_get_tx_statistic_handle` | 无（entry 统计更新） |
| EXT_EVENT_ID_BCC_NOTIFY [HE_AX] | `ExtEventBccNotifyHandler` | → `bcn_bpcc_ct_switch` |
| EXT_EVENT_ID_MURU_CTRL [HE_AX+FALCON] | `ExtEventMuruHandler` | → `muru_*_handler` |
| EXT_EVENT_ID_TPC_INFO | `ExtEvenTpcInfoHandler` | → 子分发 |
| EXT_EVENT_ID_RX_STAT_INFO | `EventRxvHandler` | → `EventRxvReport`（打印） |
| EXT_EVENT_ID_ECC_RESULT | `event_ecc_result` | 无（打印） |
| EXT_EVENT_ID_GET_STA_TX_STAT [TXRX_STAT] | `ExtEventGetStaTxStat` | 无（统计更新） |
| EXT_EVENT_ID_GET_ALL_STA_STATS | `ExtEventGetAllStaStats` | 无（统计更新） |
| EXT_EVENT_ID_ENABLE_NOISEFLOOR | `ExtEventNFAvgPwr` | 无（NF 计算） |
| EXT_EVENT_ID_EDCCA | `ExtEventEDCCA` | 无（阈值更新） |
| EXT_EVENT_ID_SR_INFO [FALCON_SR] | `EventSrHandler` | → Falcon SR 有源码 |
| EXT_EVENT_ID_PHY_STAT_INFO | `EventPhyStatHandler` | → PHY 统计有源码 |
| EXT_EVENT_ID_IGMP_MULTICAST_RESP [IGMP] | `ext_event_get_igmp_multicast_table` | → `IgmpSnoopingGetMulticastTable` |
| EXT_EVENT_ID_RXFE_LOSS_COMP | `EventRxFeCompHandler` | → `ops->get_RxFELossComp_data` |
| EXT_EVENT_ID_LTE_UNSAFE_CHN_REPORT [MD_COEX] | `EventLteSafeChnHandler` | → `LteSafeChnEventHandle` |
| EXT_EVENT_ID_CSI_CTRL [CSI] | `ExtEventCSICtrl` | → `wlanPushCSIData` |
| EXT_EVENT_ID_TWT_RESUME_INFO [HE_AX+TWT] | `event_twt_resume_info` | → `twt_get_resume_event` |
| EXT_EVENT_ID_GET_WTBL_TX_COUNTER | `ExtEventGetWtblTxCounter` | 无（counter 更新） |

### 3.3 子分发器树（多个子功能的 Event ID 二次分发）

```
EventThermalProtectHandler(L2061)
  ├─ THERMAL_PROTECT_EVENT_REASON_NOTIFY → EventThermalProtectReasonNotify(L2099)
  │    └─ RTMP_SET_THERMAL_RADIO_OFF（宏→寄存器）
  ├─ TXPOWER_EVENT_THERMAL_PROT_SHOW_INFO → EventThermalProtectInfo(L2117)  [打印]
  ├─ THERMAL_PROTECT_EVENT_DUTY_NOTIFY → EventThermalProtDutyNotify(L1964)  [打印]
  ├─ THERMAL_PROTECT_EVENT_RADIO_NOTIFY → EventThermalRadioNotify(L1990)   [打印]
  ├─ THERMAL_PROTECT_EVENT_MECH_INFO → EventThermalProtInfo(L2011)         [打印]
  └─ THERMAL_PROTECT_EVENT_DUTY_INFO → EventThermalProtDutyInfo(L2043)     [打印]

EventTxPowerHandler(L4371)
  ├─ TXPOWER_EVENT_SHOW_INFO → EventTxPowerShowInfo(L4416)
  │    └─ ops->txpower_show_info                          → chip_ops 闭源
  ├─ TXPOWER_EVENT_UPDATE_COMPENSATE_TABLE → EventTxPowerCompTable(L4740)  [内存拷贝]
  ├─ TXPOWER_EVENT_UPDATE_EPA_STATUS → EventTxPowerEPAInfo(L4432)          [标志位]
  ├─ TXPOWER_EVENT_POWER_BACKUP_TABLE_SHOW_INFO → EventPowerTableShowInfo(L4613) [打印]
  ├─ TXPOWER_EVENT_SHOW_ALL_RATE_TXPOWER_INFO → EventTxPowerAllRatePowerShowInfo(L4424)
  │    └─ arch_ops->arch_txpower_all_rate_info             → arch_ops 闭源
  ├─ TXPOWER_EVENT_THERMAL_COMPENSATE_TABLE_SHOW_INFO → EventThermalCompTableShowInfo(L4699) [打印]
  └─ TXPOWER_EVENT_TXV_BBP_POWER_SHOW_INFO → EventTxvBbpPowerInfo(L4441)  [打印]

EventThermalHandler(L4303)
  ├─ THERMAL_EVENT_THERMAL_SENSOR_BASIC_INFO → EventThermalSensorShowInfo(L4343) [打印]
  └─ THERMAL_EVENT_THERMAL_SENSOR_TASK_RESPONSE → EventThermalSensorTaskResp(L4327)
       └─ ThermalTaskAction(pAd, ...)                                       → 有源码函数指针

ExtEvenTpcInfoHandler(L4764)
  ├─ TPC_EVENT_DOWNLINK_TABLE → EventTpcDownLinkTbl(L4861)  [打印]
  └─ TPC_EVENT_UPLINK_TABLE → EventTpcUpLinkTbl(L4891)      [打印]

EventRxvHandler(L4785)
  └─ TESTMODE_RXV_EVENT_RXV_REPORT → EventRxvReport(L4912)  [打印]
```

### 3.4 Beacon Offload 路径

```
MtUpdateBcnToMcu[V2](L1781/1802)   [DOT11V_MBSSID_SUPPORT]
  ├─ AsicBssInfoUpdate(pAd, &bss)                            → 闭源：写 MAC 寄存器
  ├─ [V2] MtCmdBcnV2OffloadSet(pAd, bcn_offload_v2)          → FW 命令
  └─ [V1] MtCmdBcnOffloadSet(pAd, &bcn_offload)              → FW 命令
```

### 3.5 预校准存储路径（RLM_CAL_CACHE_SUPPORT || PRE_CAL_TRX_SET2_SUPPORT）

```
ExtEvent*CalInfoHandler(L3477-3560)           ← FW→Host 事件
  ├─ RLM_PRECAL_*_TO_FLASH_CHECK → TRUE
  │    └─ RTEnqueueInternalCmd(CMDTHRED_PRECAL_*, ...)      ← 异步任务队列
  │         → 最终 PreCal*StoreProcHandler(L3448-3476)
  │            → ExtEventPreCalStoreProc(L3269)
  │               ├─ RtmpFlashWrite(...) / rtmp_cal_write_to_bin(...)  ← 闭源：Flash/Bin 写入
  │               └─ RT28xx_EEPROM_WRITE16(...)                        ← 闭源：EEPROM 写入
  └─ RLM_PRECAL_*_TO_FLASH_CHECK → FALSE
       └─ RlmCalCache*(pAd->rlmCalCache, Data, Length)      ← 闭源：缓存更新
```

### 3.6 LED 控制命令路径（LED_CONTROL_SUPPORT）

```
AndesLedEnhanceOP(L4962)
  ├─ [WIFI_UNIFIED_COMMAND] UniCmdLedCtrl(...)               ← 统一命令路径
  └─ AndesAllocCmdMsg → AndesAppendCmdMsg → AndesSendCmdMsg  ← 传统 MCU 命令路径
       └─ EXT_CMD_ID_LED 命令发往 N9 MCU

AndesLedGpioMap(L5190)
  └─ 同上路径，pattern_category=LED_CATEGORY_5_GPIO_SETTING
```

### 3.7 CSI 控制/事件路径（CFG_SUPPORT_CSI）

```
// 控制（Host→FW）
AndesCSICtrl(L5278)
  └─ AndesAllocCmdMsg → AndesAppendCmdMsg → AndesSendCmdMsg
       └─ EXT_CMD_ID_CSI_CTRL 命令发往 N9 MCU

// 数据（FW→Host）
ExtEventCSICtrl(L5315)
  └─ TLV 解析 → wlanCheckCSISegmentData → wlanPushCSIData(L5629)  ← 闭源：CSI 数据推送
       └─ csi_timestamp_filter → wlanPushCSIData（当 usr_offset 设置时）
```

### 3.8 WIFI_SPECTRUM 路径

```
// 非请求事件
ExtEventWifiSpectrumHandler(L235)
  └─ SPECTRUM_CTRL_FUNCID_DUMP_RAW_DATA
       → RTEnqueueInternalCmd(CMDTHRED_WIFISPECTRUM_DUMP_RAW_DATA, ...)

// CMD 队列处理
WifiSpectrumRawDataHandler(L267)
  └─ ops->SpectrumEventRawDataHandler(...)                   → chip_ops 闭源

// 非请求原始/IQ 数据
ExtEventWifiSpectrumUnSolicitRawDataHandler(L290)     [纯文件 I/O]
ExtEventWifiSpectrumUnSolicitIQDataHandler(L469)       [纯文件 I/O]
```

### 3.9 INTERNAL_CAPTURE (ICAP) 路径

```
ICapRawDataHandler(L617)
  └─ ops->ICapEventRawDataHandler(...)                      → chip_ops 闭源

ExtEventICap96BitDataParser(L640)
  ├─ MtCmdMultipleMacRegAccessRead / UniCmdMultipleMacRegAccessRead  → FW 命令读寄存器
  └─ I/Q 数据解析 → 存储到 pIQ_Array

ExtEventICapUnSolicit96BitRawDataHandler(L883)
  └─ 缓冲管理 → 完成后调用 ExtEventICap96BitDataParser

ExtEventICapUnSolicitIQDataHandler(L1017)          [纯数据缓冲]
ExtEventICapUnSolicitStatusHandler(L1105)           [CONFIG_ATE 完成通知]
```

---

## 四、有源码汇总表

所有通过函数指针/vtable/有源码函数调用跨越到二进制模块的接入点：

### 4.1 `struct _RTMP_CHIP_OP *ops`（chip_ops vtable）

| 函数指针 | 在 andes_mt.c 中的调用位置 | 用途 |
|---|---|---|
| `ops->SpectrumEventRawDataHandler` | L275 | 频谱原始数据处理 |
| `ops->ICapEventRawDataHandler` | L625 | 内部捕获事件处理 |
| `ops->PhyIcsEventRawDataHandler` | L1152 | PHY ICS 数据处理 |
| `ops->dump_pfmu_tag` | L1463 | BF PFMU tag 转储 |
| `ops->dump_pfmu_data` | L1470 | BF PFMU 数据转储 |
| `ops->iBFPhaseCalReport` | L1491 | BF 相位校准报告 |
| `ops->txpower_show_info` | L4420 | TX 功率信息查询 |
| `ops->get_RxFELossComp_data` | L4808 | RX FE Loss 补偿数据 |

### 4.2 `struct _RTMP_ARCH_OP *arch_ops`（arch_ops vtable）

| 函数指针 | 调用位置 | 用途 |
|---|---|---|
| `arch_ops->arch_txpower_all_rate_info` | L4428 | 全速率 TX 功率信息 |

### 4.3 `struct qm_ops`（Queue Manager vtable）

| 函数指针 | 调用位置 | 用途 |
|---|---|---|
| `qm_ops->get_psq_pkt` | L1411 | PS 队列取包 |
| `qm_ops->enq_dataq_pkt` | L1421 | 数据队列入包 |

### 4.4 `struct _RTMP_CHIP_DBG *chip_dbg`（chip_dbg vtable）

| 函数指针 | 调用位置 | 用途 |
|---|---|---|
| `chip_dbg->get_lpon_frcr` | L1237 | 获取 LPON free-run counter（时间戳） |

### 4.5 FW 命令函数（闭源符号 + 头文件声明）

| 函数 | 调用位置 | 用途 |
|---|---|---|
| `AndesAllocCmdMsg` | L4288, L5129, L5193, L5285, 等 | 分配 MCU 命令消息 |
| `AndesInitCmdMsg` | L5144, L5227, L5301, 等 | 初始化命令消息属性 |
| `AndesAppendCmdMsg` | L4293, L5179, L5250, L5308, 等 | 追加命令 payload |
| `AndesSendCmdMsg` | L5180, L5251, L5309, 等 | 发送命令到 MCU |
| `AndesFreeCmdMsg` | L4300, L4323, 等 | 释放命令消息 |
| `RTEnqueueInternalCmd` | L250, L1250, L1656, L3484, 等 | 入队内核线程命令 |
| `MtCmdBcnOffloadSet` | L1914, L1936 | Beacon offload 设置 |
| `MtCmdBcnV2OffloadSet` | L1899 | Beacon V2 offload 设置 |
| `MtCmdMultipleMacRegAccessRead` | L665, L674, L685 | MAC 寄存器批量读 |
| `UniCmdMultipleMacRegAccessRead` | L662, L672, L682 | 统一接口 MAC 寄存器批量读 |
| `UniCmdLedCtrl` | L4992 | LED 统一命令控制 |
| `WrapDfsRddReportHandle` | L206 | DFS RDD 报告处理 |
| `dfs_update_radar_info` | L194 | 更新雷达脉冲信息 |
| `TmrReportParser` | L2220 | TMR 报告解析 |
| `ba_ori_session_start` | L2205 | BA 发起方 session 启动 |
| `ChannelSwitchingCountDownProc` | L2267 | CSA 倒计时处理 |
| `bcn_bpcc_ct_switch` | L2284 | BSS Color 切换 |
| `IgmpSnoopingGetMulticastTable` | L2526 | IGMP 组播表获取 |
| `muru_*_handler` (statistic/mimo/dbg) | L2305-2325 | MURU 统计处理 |
| `LteSafeChnEventHandle` | L4835 | LTE 安全信道处理 |
| `Coex_IDC_Info_Handle` | L4851 | IDC 信息处理 |
| `RtmpFlashWrite` | L3417 | Flash 写入 |
| `rtmp_cal_write_to_bin` | L3421 | Bin 文件校准写入 |
| `RT28xx_EEPROM_READ16/WRITE16` | L3427-3429 | EEPROM 读写 |
| `RlmCalCache*` (TxLpf/TxIq/TxDc/RxFi/RxFd) | L3486-3554 | 预校准缓存更新 |
| `ThermalTaskAction` | L4337 | 热敏任务回调 |
| `wlanPushCSIData` | L5629 | CSI 数据推送 |
| `twt_get_resume_event` | L5667 | TWT 恢复事件处理 |
| `wlanCheckCSISegmentData` | L5606 | CSI 分段检查 |
| `prepare_csi_data_to_push` | L5619-5621 | CSI 数据组装 |
| `token_tx_deq` | L2403 | Token TX 队列出队 |
| `send_data_pkt` | L2437 | 直接发包 |

### 4.6 宏→寄存器操作（展开后为闭源寄存器读写）

| 宏 | 位置 | 作用 |
|---|---|---|
| `HW_SET_RTS_THLD` | L1301 | RTS 阈值寄存器写入 |
| `RTMP_SET_THERMAL_RADIO_OFF` | L2112 | 热关无线电寄存器 |
| `RTMP_HANDLE_PRETBTT_INT_EVENT` | L1961 | Pre-TBTT 中断处理 |
| `RTMP_OS_FWDUMP_PROCCREATE` | L1365-1369 | FW dump 进程创建 |
| `RTMP_OS_COMPLETE` | L447, L591, L994, L1084, L1133 | OS completion 通知 |

---

## 五、关键数据流总结

### 5.1 FW→Host（上行事件）

```
MCU（N9/CR4）生成事件
  → DMA / IPC 传输到 host 内存
  → IRQ → AndesMTRxEventHandler(L4274)
    → AndesMTRxProcessEvent(L4229)
      ├─ IsUnsolicitedEvent == TRUE → UnsolicitedEventHandler(L3960)
      │    → EventExtEventHandler(L3627) → [case by ExtEID]
      │       → 对应 Handler（本次件的处理函数）
      │          └─ 有源码（chip_ops / FW_CMD / 寄存器写 / 文件 I/O / 统计更新）
      │
      └─ HandleSeqNonZeroNormalEvents(L4165)
           → ack queue 匹配 msg->seq == peerSeq
             → HandleLayer1Events(L4088)
               → msg->attr.rsp.handler(msg, data, len)  ← 命令注册的回调
```

### 5.2 Host→FW（下行命令）

```
发起方（本文件或外部模块调用）
  → AndesAllocCmdMsg + AndesInitCmdMsg + AndesAppendCmdMsg + AndesSendCmdMsg
    → MCU_CTRL 发送队列 → DMA/IPC → MCU
    → MCU 处理完成后发回事件
    → 匹配 ack queue → msg->attr.rsp.handler
```

### 5.3 异步内部命令路径

```
RTEnqueueInternalCmd(pAd, CMDTHRED_*, data, len)
  → 内核 worker queue
    → 最终调用 PreCal*StoreProcHandler / WifiSpectrumRawDataHandler / ICapRawDataHandler 等
```

---

## 六、静态代码度量

| 度量 | 值 |
|---|---|
| 事件 handler 函数总数 | ~60+ |
| 直接有源码调用点 | ~25+ |
| 条件编译分支数 | 40+ |
| `#ifdef`/`#if defined` 出现次数 | ~60+ |
| `ops->` 函数指针调用 | 10 |
| `chip_dbg->` 函数指针调用 | 1 |
| `arch_ops->` 函数指针调用 | 1 |
| `qm_ops->` 函数指针调用 | 2 |
| `hc_get_*` 辅助函数调用 | ~20+ |

---

## 七、TODO / 潜在问题

1. **WIFI_SPECTRUM_SUPPORT 的 IQ 数据处理函数未对齐**：L469 `ExtEventWifiSpectrumUnSolicitIQDataHandler` 中有 `WIFI_UNIFIED_COMMAND` 条件分支，但旧路径（L495-498）和统一路径（L490-493）结构体不同，存在潜在兼容性风险。
2. **ExtEventCSICtrl** 中 TLV 解析若遇到过长 body_len 会 `goto out` 但已分配内存未标记清理（虽然最外层的 `currnet_data` 和 `final_data` 在 `out:` 处释放，但中间的 TLV 循环如果中途退出，已解析的部分没有影响）。
3. **PreCal 存储路径**：`ExtEventPreCalStoreProc` 在 `PRECAL_RXFI` 事件时触发 Flash 写入，但 RXFI 不一定总是最后一个校准事件——从逻辑上看 MediaTek FW 设计确实以 RXFI 为最后一项，但硬编码依赖于此。
4. **`max_line` 全局变量**（L1337）：`ExtEventAssertDumpHandler` 使用了一个全局变量控制打印行数，初始为 130，每次 assert dump 递减——这个变量不是 per-adapter 的，在多实例场景下会串扰。

---

*追溯完成时间：2026-07-11 15:36 UTC*
*逐行读取：57 段 × 100 行*
