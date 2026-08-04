# 补覆盖缺口分析报告

> 目标文件：`cmm_fw_uni_event.c` / `cmm_asic_mt_fw.c` / `ap_mumimo.c`  
> 日期：2026-07-12  
> 方法：逐行通读全文（不用 Grep）

---

## 1. `cmm_fw_uni_event.c`（9235 行）

**路径**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/cmm_fw_uni_event.c`

### 1.1 函数总表（按出现顺序）

| 行号 | 函数名 | 性质 | 说明 |
|---|---|---|---|
| 35 | `UniCmdResultToRsp` | 全局 | CMD 超时回调（SER 期间跳过） |
| 66 | `UniCmdResultRsp` | 全局 | 通用 CMD 结果解析 |
| 84 | `UniCmdStaRecRsp` | 全局 | **v9.2 本地修改点**：WCID 越界校验 + 字节序修复 + StaRec 更新 |
| 183 | `UniEventFwLogFormatProc` | static | FW 日志格式化输出（N9/CR4） |
| 240 | `UniEventFwLogMemoryProc` | static | FW 日志写内存（ConnSys 路径） |
| 265 | `UniEventFwLog2HostHandler` | 全局 | unsolicit：FW_LOG_2_HOST 分发 |
| 306 | `UniEventStaRecUpdateMaxAmsduLenProc` | static | AMSDU 长度更新处理 |
| 334 | `UniEventStaRecUnsolicitHandler` | 全局 | unsolicit：STAREC 事件分发 |
| 377 | `UniEventAccessRegBasicProc` | static | MAC 寄存器读取结果 |
| 390 | `UniEventAccessRfRegBasicProc` | static | RF 寄存器读取结果 |
| 405 | `UniEventAccessRegHandler` | 全局 | 寄存器访问事件回调 |
| 443 | `UniEventSmeshInfoParamProc` | static | Smesh 参数（AIR_MONITOR） |
| 458 | `UniEventSmeshInfoRsp` | 全局 | smesh 查询响应（AIR_MONITOR） |
| 488 | `UniEventIECountDownCSAProc` | static | CSA 倒计时处理 |
| 550 | `UniEventIECountDownBCCProc` | static | BCC 倒计时（DOT11_HE_AX） |
| 565 | `UniEventIECountDownPPCSAProc` | static | 静态穿孔 CSA 倒计时 |
| 610 | `UniEventIECountDownHandler` | 全局 | unsolicit：IE_COUNTDOWN 分发 |
| 661 | `UniEventAssertContentProc` | static | Assert 内容处理（含 FW_DUMP_SUPPORT） |
| 705 | `UniEventAssertDumpHandler` | 全局 | unsolicit：ASSERT_DUMP 分发 |
| 736 | `UniEventBeaconTimeoutInfoProc` | static | Beacon 超时原因处理 |
| 809 | `UniEventBeaconTimeoutHandler` | 全局 | unsolicit：BEACON_TIMEOUT 分发 |
| 840 | `UniEventClientPSInfoProc` | static | 单 STA PS 同步 |
| 898 | `UniEventMultiClientPSInfoProc` | static | 多 STA PS 同步 |
| 973 | `UniEventPSSyncHandler` | 全局 | unsolicit：PS_SYNC 分发 |
| 1008 | `UniEventECCCalGroupPointResultProc` | static | ECC 校准结果打印 |
| 1018 | `UniEventECCCalHandler` | 全局 | unsolicit：ECC_CAL 分发 |
| 1049 | `UniEventRDDReportProc` | static | RDD 脉冲雷达检测（MT_DFS_SUPPORT） |
| 1081 | `UniEventRDDReportHandler` | 全局 | unsolicit：RDD 分发 |
| 1209 | `UniEventIDCHandler` | 全局 | IDC 共存事件（WIFI_MD_COEX_SUPPORT） |
| 1249 | `UniEventIDCRsp` | 全局 | IDC 查询响应 |
| 1283 | `UMT_ATEInsertRDD` | 全局 | ATE RDD 日志插入（CONFIG_ATE） |
| 1316 | `MT_ATEInsertRddLog` | 全局 | RDD 日志回写 |
| 1395 | `UniEventSerQueryCmmProc` | static | SER 查询 CMM 打印 |
| 1410 | `UniEventSerQueryBandProc` | static | SER 查询 Band 打印 |
| 1424 | `UniEventSerQueryWFDMAProc` | static | SER 查询 WFDMA 打印 |
| 1435 | `UniEventSERHandler` | 全局 | SER 查询响应回调 |
| 1472 | `UniEventMacInfoTSFProc` | static | TSF 信息处理 |
| 1487 | `UniEventMacInfoTSFDiffProc` | static | TSF 差值处理 |
| 1501 | `UniEventMACInfoHandler` | 全局 | MAC 信息查询回调 |
| 1534 | `UniEventTxCmdDbgHandler` | 全局 | TX CMD 调试（CFG_SUPPORT_FALCON_TXCMD_DBG） |
| 1554 | `UniEventEDCCAEnableProc` | static | EDCCA 使能状态打印 |
| 1561 | `UniEventEDCCAThresholdProc` | static | EDCCA 阈值打印 |
| 1570 | `UniEventACKCTSTimeoutProc` | static | ACK/CTS 超时处理 |
| 1583 | `UniEventDumpStaPauseProc` | static | STA Pause 位图 dump |
| 1679 | `UniEventBandConfigHandler` | 全局 | Band 配置查询回调 |
| 1730 | `UniEventMibHandler` | 全局 | MIB 查询回调 |
| 1791 | `UniEventSCSGetGloAddrProc` | static | SCS 全局地址（SMART_CARRIER_SENSE_SUPPORT） |
| 1801 | `UniEventSCSHandler` | 全局 | SCS 查询回调 |
| 1830 | `UniEventEepromAccessRead` | 全局 | EEPROM 读取结果 |
| 1847 | `UniEventEepromAccessWrite` | 全局 | EEPROM 写入结果 |
| 1873 | `UniEventEepromHandleEvent` | 全局 | EEPROM 事件分发 |
| 1904 | `UniEventEfuseAccessRead` | 全局 | eFuse 读取结果 |
| 1921 | `UniEventFreeBlockCount` | 全局 | eFuse 空闲块数 V1 |
| 1938 | `UniEventFreeBlockCountV2` | 全局 | eFuse 空闲块数 V2（多 bank） |
| 1968 | `UniEventEfuseBufferRDRsp` | 全局 | eFuse buffer 模式读取 |
| 2005 | `UniEventEfuseAccessWrite` | 全局 | eFuse 写入结果 |
| 2030 | `UniEventEffuseHandleEvent` | 全局 | eFuse 事件分发 |
| 2068 | `UniEventEfuseHandleEventV2` | 全局 | eFuse 事件分发 V2 |
| 2101 | `UniEventEapHandleEvent` | 全局 | EAP 事件（WIFI_EAP_FEATURE） |
| 2139 | `UniEventTxPowerUnsolicitHandler` | 全局 | unsolicit：TX 功率事件 |
| 2170 | `UniEventGetTxPowerRsp` | 全局 | TX 功率查询响应 |
| 2183 | `UniEventTxPowerHandleEvent` | 全局 | TX 功率事件分发 |
| 2227 | `UniEventRDDGetIpiHist` | 全局 | RDD IPI 直方图查询 |
| 2259 | `UniEventRDDGetIpiScan` | 全局 | RDD IPI 扫描查询（IPI_MAINRADIO_SCAN_SUPPORT） |
| 2286 | `UniEventTPCDlTableProc` | static | TPC 下行表打印 |
| 2316 | `UniEventTPCUlTableProc` | static | TPC 上行表打印 |
| 2337 | `UniEventTPCHandler` | 全局 | TPC 查询回调 |
| 2370 | `uni_event_rx_addba` | 全局 | 接收 ADDBA 事件 |
| 2414 | `uni_event_rx_delba` | 全局 | 接收 DELBA 事件 |
| 2447 | `uni_event_tx_addba` | 全局 | 发送 ADDBA 事件 |
| 2478 | `UniEventBaOffload` | 全局 | unsolicit：BA offload 事件分发 |
| 2551 | `uni_event_rro_status` | 全局 | RRO BA session 状态更新 |
| 2635 | `uni_event_rro_del_chk` | 全局 | RRO BA 删除确认 |
| 2740 | `UniEventRROHandler` | 全局 | unsolicit：RRO 事件分发 |
| 2799 | `UniEventRxFeCompHandler` | 全局 | unsolicit：RXFE 补偿事件 |
| 2824 | `uni_event_mlr_fsm_update` | 全局 | MLR FSM 状态更新（MLR_SUPPORT） |
| 2857 | `UniEventBssErHandler` | 全局 | unsolicit：BSS ER 事件（MLR_SUPPORT） |
| 2909 | `UniEventHwcfgRDRsp` | 全局 | HWCFG 读取响应 |
| 2948 | `UniEventSpectrumGetData` | 全局 | unsolicit：频谱数据事件 |
| 3009 | `UniEventSpectrumStatus` | 全局 | 频谱捕获状态查询回调 |
| 3026 | `UniEventSpectrumHandler` | 全局 | 频谱事件分发 |
| 3058 | `muruUniEventDispatcher` | 全局 | MURU 事件分发（DOT11_HE_AX） |
| 3097 | `UniEventMuruUnsolicitHandler` | 全局 | unsolicit：MURU 事件（DOT11_HE_AX） |
| 3158 | `get_txbf_cmd_adapt_band_num` | static | 获取 band 数量（TXBF_SUPPORT） |
| 3177 | `get_txbf_cmd_adapt_pfmu_num_max` | static | 获取 PFMU 最大数（TXBF_SUPPORT） |
| 3196 | `UniEventBfStaRecHandle` | 全局 | BF STA 记录处理 |
| 3205 | `UniEventBFCtrlTxSndHandle` | 全局 | BF TX 探测控制处理 |
| 3335 | `UniEventBfPfmuTagReadHandle` | 全局 | BF PFMU tag 读取 |
| 3355 | `UniEventBfPfmuDataReadHandle` | 全局 | BF PFMU 数据读取 |
| 3369 | `UniEventBfCalPhase` | 全局 | BF 相位校准报告 |
| 3405 | `UniEventBfPlyInfo` | 全局 | BF 探测交互信息 |
| 3478 | `UniEventBFMuMetricInfo` | 全局 | BF MU 度量报告 |
| 3512 | `UniEventBfTxCmdCfgInfo` | 全局 | BF TX CMD 配置信息 |
| 3529 | `UniEventTxBfSndCntInfo` | 全局 | BF 探测计数信息 |
| 3567 | `UniEventBFCtrlFbRptDbgInfoHandle` | 全局 | BF 反馈报告调试信息 |
| 3619 | `UniEventBFHandleEvent` | 全局 | unsolicit：BF 事件分发 |
| 3701 | `UniEventGBand256QamProbeResult` | static | 2.4G 256QAM 探测结果 |
| 3763 | `getTxNss` | static inline | 从 TX rate 提取 NSS |
| 3768 | `getTxMode` | static inline | 从 TX rate 提取 MODE |
| 3774 | `getTxModeRemap` | static inline | 模式重映射 |
| 3798 | `getTxDcm` | static inline | 提取 DCM 标志 |
| 3804 | `getTxMcs` | static inline | 提取 MCS |
| 3812 | `getTxBw` | static inline | 提取 BW |
| 3824 | `getTone` | static inline | RU tone 转索引 |
| 3838 | `UniEventGetRuRaInfo` | static | RU RA 信息打印 |
| 3960 | `UniEventGetMuRaInfo` | static | MU RA 信息打印 |
| 4055 | `UniEventRAHandler` | 全局 | unsolicit：RA 事件分发 |
| 4093 | `UniEventThemalSensorRsp` | 全局 | 温度传感器查询响应 |
| 4120 | `UniEventThemalTempAdcRsp` | 全局 | 温度 ADC 查询响应 |
| 4166 | `UniEventThermalUnsolicitHandler` | 全局 | unsolicit：温度事件分发 |
| 4221 | `UniEventNFAvgPwr` | 全局 | NF 平均功率计算 |
| 4336 | `UniEventNoiseFloorHandler` | 全局 | unsolicit：噪声底噪事件 |
| 4375 | `UniEventTpcDownLinkTbl` | static | TPC 下行表 unsolicit |
| 4406 | `UniEventTpcUpLinkTbl` | static | TPC 上行表 unsolicit |
| 4428 | `UniEventTpcUnsolicitHandler` | 全局 | unsolicit：TPC 事件 |
| 4466 | `UniMecInfoAmsduEnPrint` | static | MEC AMSDU 使能状态打印 |
| 4504 | `UniMecInfoAmsduThrPrint` | static | MEC AMSDU 阈值打印 |
| 4532 | `UniEventMecUnsolicitHandler` | 全局 | unsolicit：MEC 事件 |
| 4565 | `UniEventTestModeUnsolicitHandler` | 全局 | unsolicit：测试模式 RF 事件 |
| 4611 | `UniEventBcnTxStatus` | static | Beacon TX 状态（ZERO_PKT_LOSS_SUPPORT） |
| 4660 | `UniEventClientTWTInfoProc` | static | TWT 客户端信息（WIFI_TWT_SUPPORT） |
| 4682 | `UniEventTWTMgmtFrameTxsProc` | static | TWT 管理帧 TX 状态（WIFI_TWT_SUPPORT） |
| 4759 | `UniEventTWTSyncHandler` | 全局 | unsolicit：TWT 同步事件 |
| 4810 | `UniEventCSIDataProc` | static | CSI 数据解析（CFG_SUPPORT_CSI） |
| 5142 | `UniEventCSIHandler` | 全局 | unsolicit：CSI 事件 |
| 5185 | `wapp_send_dscb_bitmap_info` | static | WAPP DSCB 位图通知（WAPP_SUPPORT） |
| 5269 | `UniEventSCSAHandler` | 全局 | unsolicit：SCSA 事件（ZERO_PKT_LOSS_SUPPORT） |
| 5301 | `set_cur_chn_bw_to_csa_info` | static | 当前信道 BW 写入 CSA 信息 |
| 5336 | `UniEventDscbProc` | static | DSCB 穿孔位图处理 |
| 5439 | `UniEventPpInfo` | static | PP 算法信息打印 |
| 5461 | `UniEventPpStat` | static | PP 算法统计打印 |
| 5547 | `UniEventStaticPpHandler` | 全局 | unsolicit：静态穿孔事件 |
| 5589 | `UniEventLocDone` | static | **v9.2 本地修改点**：FTM LocDone WCID 守卫 |
| 5656 | `UniEventLocResult` | static | FTM 定位结果处理 |
| 5741 | `UniEventLocTrigger` | static | FTM 定位触发 |
| 5770 | `UniEventLocRangeReqMCBurst` | static | FTM 范围请求多播突发 |
| 5822 | `UniEventLocUnsolicitHandler` | 全局 | unsolicit：FTM 定位事件 |
| 5889 | `UniEventLocCapa` | static | FTM 能力查询回调 |
| 5926 | `UniEventLocHandler` | 全局 | FTM 查询回调 |
| 5969 | `UniEventMldAt2lmTo` | 全局 | MLD AT2LM 超时事件 |
| 6006 | `UniEventMldReconfigTo` | 全局 | MLD 重配置超时事件 |
| 6051 | `UniEventMldUnsolicitHandler` | 全局 | unsolicit：MLD 事件 |
| 6087 | `UniEventMloMldRec` | 全局 | MLO MLD 记录打印 |
| 6176 | `UniEventMloMldAlgoHandler` | 全局 | unsolicit：MLO 算法事件 |
| 6211 | `uni_event_state_print_rate_cnt_2g` | static | 2G 速率计数打印（TXRX_STAT_RATE_CNT_DBG） |
| 6262 | `uni_event_state_print_rate_cnt_6g` | static | 6G 速率计数打印 |
| 6288 | `uni_event_state_print_rate_cnt_5g` | static | 5G 速率计数打印 |
| 6470 | `rate_report_stat_update` | 全局 | 速率统计更新 |
| 6484 | `uni_event_state_all_rate_cnt_report` | 全局 | 全速率计数报告回调 |
| 6632 | `uni_event_state_stbc_cnt_report` | 全局 | STBC 计数报告回调 |
| 6653 | `uni_event_state_gi_cnt_report` | 全局 | GI 计数报告回调 |
| 6684 | `uni_event_state_cn_info_handler` | 全局 | OFDMLQ CN 信息回调 |
| 6697 | `uni_event_state_total_tx_cnt_handler` | 全局 | 总 TX 计数回调 |
| 6717 | `uni_event_state_last_tx_rate_handler` | 全局 | 最后 TX 速率回调 |
| 6735 | `uni_event_state_tx_rate_info` | static | unsolicit TX 速率（调试） |
| 6752 | `uni_event_state_rx_rate_info` | static | unsolicit RX 速率（调试） |
| 6771 | `uni_event_state_rx_stat_info` | static | unsolicit RX 统计 |
| 6806 | `UniEventStateUnsolicitHandler` | 全局 | unsolicit：STATE 事件分发 |
| 6850 | `uni_per_sta_info_multi_rssi_handler` | 全局 | 多 STA RSSI 查询回调 |
| 6890 | `uni_event_per_sta_multi_tx_rate_handler` | 全局 | 多 STA TX 速率回调 |
| 6927 | `uni_event_per_sta_multi_tx_cnt_handler` | 全局 | 多 STA TX 计数回调 |
| 6963 | `uni_event_per_sta_multi_pkt_cnt_handler` | 全局 | 多 STA 包计数回调 |
| 6999 | `uni_event_per_sta_rssi_handler` | 全局 | 单 STA RSSI 回调 |
| 7030 | `uni_event_per_sta_contention_rxrate_handler` | 全局 | 单 STA 竞争 RX 速率 |
| 7052 | `uni_event_multi_sta_contention_rxrate_handler` | 全局 | 多 STA 竞争 RX 速率 |
| 7091 | `uni_event_per_sta_per_handler` | 全局 | PER 查询回调 |
| 7104 | `uni_event_per_sta_snr_handler` | 全局 | SNR 查询回调 |
| 7122 | `uni_event_per_sta_txrate_handler` | 全局 | TX 速率查询回调 |
| 7142 | `uni_event_per_sta_txcnt_handler` | 全局 | TX 计数查询回调 |
| 7159 | `uni_event_per_sta_pkt_cnt_handler` | 全局 | 包计数查询回调 |
| 7176 | `uni_event_per_sta_tid_sn_handler` | 全局 | TID SN 查询回调 |
| 7195 | `uni_event_parse_per_sta_update_txcnt` | static | 每 STA TX 计数更新（RACTRL_FW_OFFLOAD_SUPPORT） |
| 7294 | `UniEventPerStaUnsolicitHandler` | 全局 | unsolicit：PerStaInfo 事件分发 |
| 7332 | `uni_event_parse_all_sta_tx_rate` | static | **v9.2 本地修改点**：全 STA TX 速率解析（字节序修复 + WCID 校验） |
| 7480 | `uni_event_parse_all_sta_tx_stat` | static | 全 STA TX 统计解析 |
| 7540 | `uni_event_parse_all_sta_txrx_adm_stat` | static | 全 STA TXRX ADM 统计解析 |
| 7655 | `uni_event_parse_all_sta_txrx_air_time` | static | 全 STA TXRX 空口时间解析 |
| 7696 | `uni_event_parse_all_sta_trx_msdu_count` | static | 全 STA TRX MSDU 计数解析 |
| 7897 | `uni_event_parse_all_sta_data_tx_retry_count` | static | 全 STA TX 重试计数 |
| 7942 | `UniEventAllStaUnsolicitHandler` | 全局 | **v9.2 本地修改点**：unsolicit 全 STA 事件分发（含 StaNum clamp 守卫） |
| 8059 | `arEventTable` | static 数组 | UNI_EVENT_ID → handler 映射表 |
| 8123 | `UniEventUnsolicitMainHandler` | 全局 | 总入口：从 RXD 取 eid 查表分发 |
| 8139 | `UniEventGetTssiHandle` | 全局 | ATE TSSI 查询响应 |
| 8154 | `UniEventGetDpdHandle` | 全局 | ATE DPD 查询响应 |
| 8170 | `UniEventGetThermoCompHandle` | 全局 | ATE 温度补偿查询 |
| 8183 | `UniEventGetFreqOffsetHandle` | 全局 | ATE 频率偏移查询 |
| 8199 | `UniEventGetTrParamHandle` | static | ATE TR 参数查询分发 |
| 8228 | `UniEventTrParamHandleEvent` | 全局 | ATE TR 参数事件分发 |
| 8282 | `UniEventGetRxStat` | static | RX 统计（ATE 诊断） |
| 8339 | `UniEventGetRxStatBand` | static | RX 统计 per band |
| 8366 | `UniEventGetRxStatPath` | static | RX 统计 per path |
| 8377 | `UniEventGetRxStatUser` | static | RX 统计 per user |
| 8393 | `UniEventGetRxStatComm` | static | RX 统计公共部分 |
| 8409 | `UniEventGetRxStatAll` | static | RX 统计全部 |
| 8466 | `UniEventTestmodeRxStat` | 全局 | ATE 测试模式 RX 统计事件 |
| 8536 | `UniEventStaRecEvent` | 全局 | STA 记录事件（PN 信息等） |
| 8591 | `UniEventVowRxAtReportRxNonwifiTime` | static | VOW 非 WiFi 时间报告 |
| 8609 | `UniEventVowRxAtReportRxObssTime` | static | VOW OBSS 时间报告 |
| 8627 | `UniEventVowRxAtReportMibObssTime` | static | VOW MIB OBSS 时间 |
| 8644 | `UniEventVowHandler` | 全局 | VOW 查询回调 |
| 8679 | `UniEventCmdPollTxRxIdleRsp` | 全局 | TXRX 空闲轮询响应 |
| 8691 | `UniEventTwtAgrtAllocInfo` | static | TWT AGRT 分配信息 |
| 8707 | `UniEventTwtAgrtMgmtRsp` | 全局 | TWT AGRT 管理响应 |
| 8748 | `UniEventRfTestSolicitICapStatusCb` | 全局 | RF 测试 ICAP 状态 |
| 8769 | `UniEventRfTestSolicitICapIQDataCb` | 全局 | RF 测试 ICAP IQ 数据 |
| 8786 | `UniEventRfTestTxToneCb` | static | RF 测试 TX 单音 |
| 8801 | `UniEventATERFTestResp` | static | ATE RF 测试响应 |
| 8826 | `UniEventTestCtrlHandleEvent` | 全局 | 测试控制事件分发 |
| 8880 | `UniEventCmdFastPathCalMICRsp` | 全局 | 快速路径 MIC 计算回调 |
| 8919 | `UniEventTestEngineHandleEvent` | 全局 | 测试引擎事件 |
| 8946 | `UniEventNicCapHwVersion` | 全局 | NIC 能力 HW 版本 |
| 8964 | `UniEventNicCapEfuseVersion` | 全局 | NIC 能力 eFuse 版本 |
| 8982 | `UniEventNicCapHandler` | 全局 | NIC 能力查询回调 |
| 9021 | `uni_event_epcs_result` | 全局 | EPCS 结果处理 |
| 9063 | `UniEventEPCSHandler` | 全局 | unsolicit：EPCS 事件 |
| 9113 | `UniEventBssMatchHandler` | 全局 | unsolicit：BSS 匹配事件 |
| 9157 | `UniEventMldAt2lmResRspProc` | static | MLD AT2LM 资源响应 |
| 9188 | `UniEventMldHandler` | 全局 | MLD 事件回调 |
| 9219 | `uni_event_wcid_skip_tx_status_handler` | 全局 | WCID skip TX 状态（ZERO_PKT_LOSS_SUPPORT） |

### 1.2 条件编译宏

| 宏 | 保护区域 | 影响函数 |
|---|---|---|
| `WIFI_UNIFIED_COMMAND` | 整个文件头尾 | 文件整体条件（#28 和 #9235） |
| `ERR_RECOVERY` | L37-L61 | `UniCmdResultToRsp` |
| `SW_CONNECT_SUPPORT` | L113-L137, L859-L862, L934-L936, L4474-L4496 | `UniCmdStaRecRsp`, `UniEventClientPSInfoProc`, `UniEventMultiClientPSInfoProc`, `UniMecInfoAmsduEnPrint` |
| `AIR_MONITOR` | L442-L486 | `UniEventSmeshInfoParamProc`, `UniEventSmeshInfoRsp` |
| `ZERO_PKT_LOSS_SUPPORT` | L522-L533, L4610-L4656, L5268-L5299, L9218-L9235 | IECountDown、BcnTxStatus、SCSA、wcid_skip_tx |
| `DOT11_HE_AX` | L549-L563, L642-L646, L3057-L3155, L4658-L4807 | BCCProc、MURU、TWT |
| `FW_LOG_DUMP` | L188-L222 | `UniEventFwLogFormatProc` |
| `PRE_CAL_TRX_SET1_SUPPORT` | L223-L228 | `UniEventFwLogFormatProc` |
| `FW_DUMP_SUPPORT` | L674-L702 | `UniEventAssertContentProc` |
| `CONFIG_AP_SUPPORT` | L539-L545, L741, L792-L804 | CSA、BeaconTimeout |
| `CONFIG_ATE` / `MT_DFS_SUPPORT` | L1048-L1393 | RDD 报告 + ATE 日志 |
| `WIFI_MD_COEX_SUPPORT` | L1208-L1280 | IDC 处理 |
| `SMART_CARRIER_SENSE_SUPPORT` | L1790-L1828 | SCS 处理 |
| `CFG_SUPPORT_FALCON_TXCMD_DBG` | L1533-L1552 | TX CMD 调试 |
| `TXBF_SUPPORT` | L3157-L3699 | BF 事件处理 |
| `WIFI_EAP_FEATURE` | L2100-L2137 | EAP 处理 |
| `IPI_MAINRADIO_SCAN_SUPPORT` | L2258-L2285 | RDD IPI 扫描 |
| `MLR_SUPPORT` | L2823-L2907 | MLR FSM、BSS ER |
| `DOT11_EHT_BE` | L2581-L2728, L5183-L5626, L6109 | MLO、PP、DSCB |
| `WAPP_SUPPORT` | L5184-L5265, L5431-L5435 | WAPP DSCB 通知 |
| `FTM_SUPPORT` | L5588-L5961 | FTM 定位处理 |
| `CFG_SUPPORT_CSI` | L4809-L5182 | CSI 数据处理 |
| `TXRX_STAT_SUPPORT` | L6208-L6682, L6771-L6803, L7896-L7940 | 速率/GI/STBC/统计 |
| `TXRX_STAT_RATE_CNT_DBG` | L6209-L6467 | 调试打印 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | L7194-L7292 | 每 STA TX 计数更新 |
| `CONFIG_MAP_SUPPORT` | L7338-L7477 | MAP STA TX 速率 |
| `TR181_SUPPORT` | L7896-L7940, L826-L835 | TR181 计数 |
| `CFG_SUPPORT_FALCON_SR` | L8072-L8074 | SR 事件 |
| `CFG_BIG_ENDIAN` | L6864-L6866, L8290-L8336, L8386-L8390, L8402-L8406, L8418-L8463 | 大端转换 |

### 1.3 空函数 / 非函数实体

| 行号 | 名称 | 原因 |
|---|---|---|
| L3058 | `muruUniEventDispatcher` | 仅内部调用 + 调试打印 |
| L3158 | `get_txbf_cmd_adapt_band_num` | 辅助函数 |
| L3177 | `get_txbf_cmd_adapt_pfmu_num_max` | 辅助函数 |
| L5185 | `wapp_send_dscb_bitmap_info` | WAPP 辅助 |

未发现真正的空函数（{}或{return 0;}）。

### 1.4 跨模块引用（`extern` 方式调用的外部函数）

- `entry_get()`、`tr_entry_get()` — 全局 WTBL 查表
- `hc_is_sw_sta_enable()` / `hc_get_chip_sw_bcast_wcid_by_hw()` — SW 连接
- `ap_delayq_handle()` — AP 延迟队列
- `RTEnqueueInternalCmd()` — 内部命令队列
- `fw_log_to_ethernet()` — FW 日志网口输出
- `physical_device_get_first_mac_adapter()`、`physical_device_get_mac_adapter_by_band()` — 设备层
- `wdev_search_by_band_omac_idx()`、`wdev_search_by_omac_idx()` — WDEV 查找
- `UpdateBeaconHandler()`、`UpdateBeaconHandler_BPCC()` — Beacon 更新
- `RtmpPsIndicate()` — PS 指示
- `bcn_bpcc_ct_switch()` — Beacon BPCC 切换
- `EventLteSafeChnHandler()` — LTE 共存
- `EventRxFeCompHandler()` — RXFE 补偿
- `UniEventSCSGetGloAddrHandler()` — SCS 全局地址
- `eapEventDispatcher()` — EAP 分发
- `EventTxPowerEPAInfo()` / `EventTxPowerShowInfo()` / `EventPowerTableShowInfo()` — TX 功率
- `TxBFPlyGetGrpStr()` / `TxBFPlyGetPlyStr()` — BF 探测字符串
- `StaRecBfRead()` — BF PKC 读取
- `hc_get_chip_ops()->dump_pfmu_tag/data` — Chip Ops 回调
- `wlan_config_get_*` / `wlan_config_set_*` — WLAN 配置 API
- `ba_resrc_rec_add()` / `ba_resrc_rec_del()` / `ba_ori_session_start()` — BA 管理
- `MT_ATERFTestCB()` — ATE RF 回调
- `twt_get_resume_event()` / `twt_wait_ack_inform()` — TWT
- `mac_entry_delete()` — MAC 表删除
- `FtmSwitchChannel()` / `FtmEntrySearch()` — FTM
- `wapp_send_wapp_qry_rsp()` — WAPP 响应
- `get_scan_tab_by_wdev()` / `BssTableDeleteEntry()` — 扫描表
- `mtk_cfg80211_update_ftm_min_delta()` — cfg80211
- `wlanCheckCSISegmentData()` / `prepare_csi_data_to_push()` / `csi_timestamp_filter()` / `wlanPushCSIData()` — CSI 链
- `WtblDwSet()` — WTBL 直接写
- `eht_mcs_map()` / `eht_mcs_map_bw20()` / `eht_cent_ch_freq()` — EHT 工具函数

### 1.5 v9.2 本地修改详情

根据文件头注释（L1-L10）和代码中的标注注释，v9.2 的本地修改集中在 **4 处**：

1. **`UniCmdStaRecRsp`**（L84-L181）
   - 新增 WCID 越界校验 `IS_WCID_VALID(pAd, hw_wcid)` — L110
   - SW 连接模式下 BC/MC WCID 映射 — L113-L137
   - 在解引用 pEntry 之前先做 entry_get() 然后校验

2. **`uni_event_parse_all_sta_tx_rate`**（L7351-L7364）
   - 字节序修复：`u2WlanIdx = le2cpu16(...)` — L7359-L7360
   - 注释明确指出"与 tx_stat 解析器（第 7453 行已有此转换）不一致"

3. **`UniEventAllStaUnsolicitHandler`**（L7963-L8056）
   - 每个 tag case 新增 StaNum 上限 clamp：`if (sta_num > XXX_PER_EVENT) sta_num = XXX_PER_EVENT;`
   - 注释说明：防止固件 Malformed 事件驱动越界访存导致 kernel panic

4. **`UniEventLocDone`**（L5616-L5618）
   - 新增 WCID LocDone 守卫：`if (!IS_WCID_VALID(pAd, wcid)) return;`

这些修改均标注了 `merge=ours` 保护策略。

---

## 2. `cmm_asic_mt_fw.c`（2209 行）

**路径**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/cmm_asic_mt_fw.c`

### 2.1 函数总表

| 行号 | 函数名 | 性质 | 说明 |
|---|---|---|---|
| 32 | `MtAsicSetDevMacByFw` | 全局 | 设置 DEV MAC（uni_cmd / ext_cmd 二选一） |
| 64 | `MtAsicSetBssidByFw` | 全局 | 设置 BSSID |
| 81 | `MtAsicUpdateDscbInfo` | 全局 | 更新 DSCB 穿孔（DOT11_EHT_BE） |
| 102 | `MtAsicSetStaRecByFw` | 全局 | 设置 STA 记录 |
| 119 | `MtAsicUpdateStaRecBaByFw` | 全局 | 更新 STA BA 记录 |
| 136 | `MtSetTmrCRByFw` | 全局 | 设置 TMR CR |
| 142 | `AsicAutoBATrigger` | 全局 | 自动 BA 触发 |
| 155 | `MtAsicDelWcidTabByFw` | 全局 | 删除 WCID 表 |
| 175 | `MtAsicSetWcidAAD_OMByFw` | 全局 | 设置 WCID AAD OM（HTC_DECRYPT_IOT） |
| 200 | `MtAsicUpdateStaRecAadOmByFw` | 全局 | 更新 STA AAD OM（HTC_DECRYPT_IOT） |
| 220 | `MtAsicUpdateStaRecPsmByFw` | 全局 | 更新 STA PSM |
| 242 | `MtAsicSetWcid4Addr_HdrTransByFw` | 全局 | 4地址 HDR 转换 |
| 273 | `MtAsicUpdateRxWCIDTableByFw` | 全局 | 更新 RX WCID 表（主要函数，~315行） |
| 592 | `MtAsicUpdateBASessionByWtblTlv` | 全局 | WTBL TLV 方式更新 BA |
| 651 | `MtAsicUpdateBASessionByFw` | 全局 | 固件命令更新 BA |
| 718 | `MtAsicUpdateBASessionOffloadByFw` | 全局 | BA offload 方式 |
| 771 | `MtAsicAddRemoveKeyTabByFw` | 全局 | 添加/删除密钥 |
| 829 | `MtAsicSetSMPSByFw` | 全局 | 设置 SMPS |
| 842 | `MtAsicGetTxTscByFw` | 全局 | 获取 TX TSC（PN） |
| 911 | `mtf_read_skip_tx` | 全局 | 读取 skip TX 状态（ZERO_PKT_LOSS_SUPPORT） |
| 920 | `mtf_update_skip_tx` | 全局 | 更新 skip TX（ZERO_PKT_LOSS_SUPPORT） |
| 926 | `mt_wtbltlv_debug` | 全局 | 调试：WTBL TLV 读写（220行） |
| 1300 | `MtAsicUpdateRtsThldByFw` | 全局 | 更新 RTS 阈值 |
| 1330 | `MtAsicSetRDGByFw` | 全局 | 设置 RDG |
| 1345 | `MtAsicGetWmmParamByFw` | 全局 | 获取 WMM 参数 |
| 1381 | `MtAsicSetWmmParam` | 全局 | 设置 WMM 参数 |
| 1439 | `MtAsicUniCmdSetWmmParam` | 全局 | UniCmd 设置 WMM（WIFI_UNIFIED_COMMAND） |
| 1494 | `MtAsicSetEdcaParm` | 全局 | 设置 EDCA 参数 |
| 1522 | `MtAsicUniCmdSetEdcaParm` | 全局 | UniCmd 设置 EDCA（WIFI_UNIFIED_COMMAND） |
| 1550 | `MtAsicGetTsfTimeByFirmware` | 全局 | 获取 TSF 时间 |
| 1579 | `MtAsicGetTsfDiffTime` | 全局 | 获取 TSF 差值 |
| 1606 | `MtAsicSetSlotTime` | 全局 | 设置 Slot 时间 |
| 1614 | `MtAsicUniCmdSetSlotTime` | 全局 | UniCmd 设置 Slot（WIFI_UNIFIED_COMMAND） |
| 1623 | `MtAsicGetChBusyCntByFw` | 全局 | 获取信道繁忙计数 |
| 1631 | `MtAsicGetCCACnt` | 全局 | 获取 CCA 计数 |
| 1658 | `MtAsicSetMacTxRxByFw` | 全局 | 设置 MAC TX/RX 使能 |
| 1672 | `MtAsicSetRxvFilter` | 全局 | 设置 RXV 过滤器 |
| 1686 | `MtAsicDisableSyncByFw` | 全局 | 禁用 BSS 同步 |
| 1717 | `MtAsicEnableBssSyncByFw` | 全局 | 启用 BSS 同步 |
| 1754 | `MtAsicSetAid` | 全局 | 设置 AID（MT_MAC && TXBF_SUPPORT） |
| 1763 | `MtAsicRxHeaderTransCtl` | 全局 | RX HDR 转换控制 |
| 1790 | `MtAsicRxHeaderTaranBLCtl` | 全局 | RX HDR 转换黑名单控制 |
| 1813 | `mt_asic_update_vlan_id_by_fw` | 全局 | 更新 VLAN ID（VLAN_SUPPORT） |
| 1824 | `mt_asic_update_vlan_priority_by_fw` | 全局 | 更新 VLAN 优先级 |
| 1837 | `mtf_asic_sta_eml_op_update` | 全局 | STA EML 操作更新（DOT11_EHT_BE） |
| 1868 | `mtf_asic_tx_cap_update` | 全局 | TX 能力更新（DOT11_EHT_BE） |
| 1900 | `mtf_asic_at2lm_res_req` | 全局 | AT2LM 资源请求（DOT11_EHT_BE） |
| 1908 | `mtf_asic_nt2lm_req` | 全局 | NT2LM 请求 |
| 1915 | `mtf_asic_reconfig_rm_link_req` | 全局 | 重配置移除 link 请求 |
| 1922 | `mtf_asic_set_reconfig_tmr` | 全局 | 设置重配置定时器 |
| 1930 | `MtAsicSetLpi` | 全局 | 设置 LPI |
| 1944 | `mt_asic_get_mib_txrx_cnts` | 全局 | 获取 MIB TXRX 计数（TXRX_STAT_SUPPORT） |
| 2190 | `mt_asic_get_all_rate_cnts` | 全局 | 获取全部速率计数 |
| 2196 | `mt_asic_get_stbc_cnts` | 全局 | 获取 STBC 计数 |
| 2202 | `mt_asic_get_gi_cnts` | 全局 | 获取 GI 计数 |

### 2.2 条件编译宏

- `WIFI_UNIFIED_COMMAND` — 几乎所有函数中 uni_cmd / ext_cmd 二选一
- `DOT11_EHT_BE` — DSCB、EML OP、TX CAP、MLD 功能
- `CFG_SUPPORT_FALCON_PP` — 穿孔控制
- `HTC_DECRYPT_IOT` — WCID AAD OM 设置
- `MBSS_AS_WDS_AP_SUPPORT` / `APCLI_AS_WDS_STA_SUPPORT` — WDS 4地址
- `HDR_TRANS_TX_SUPPORT` / `HDR_TRANS_RX_SUPPORT` — HDR 转换
- `DOT11_N_SUPPORT` / `DOT11_VHT_AC` — HT/VHT
- `TXBF_SUPPORT` — BF WTBL 字段
- `ZERO_PKT_LOSS_SUPPORT` — skip TX
- `SW_CONNECT_SUPPORT` — 软件连接
- `VLAN_SUPPORT` — VLAN 更新
- `TXRX_STAT_SUPPORT` — MIB 统计
- `MT_MAC` — AID 设置

### 2.3 空函数

无明显的空函数。`MtAsicSetDevMacByFw` 等是桥接/代理函数而非空函数。

### 2.4 跨模块引用

- `hc_get_chip_cap()` / `hc_get_chip_ops()` — 芯片能力
- `UniCmdDevInfoUpdate()` / `UniCmdBssInfoUpdate()` 等 UniCmd 系列
- `CmdExtDevInfoUpdate()` / `CmdExtWtblUpdate()` 等 CmdExt 系列
- `CmdAutoBATrigger()` / `MtCmdSetRdg()` / `MtCmdEdcaParameterSet()` 等 MCU 命令
- `chip_fill_key_install_cmd()` — 密钥安装
- `WtblDwSet()` — WTBL 直接寄存器写
- `AsicGetHwqFromAc()` / `HC_GET_BAND_BY_WDEV()` — 硬件队列映射
- `PD_GET_*` 系列 — Physical Device 属性访问

---

## 3. `ap_mumimo.c`（5176 行）

**路径**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/txbf/ap_mumimo.c`

### 3.1 函数总表

| 行号 | 函数名 | 性质 | 说明 |
|---|---|---|---|
| 62 | `eventDispatcher` | static | 通用 MU MIMO 事件分发器（[前向声明](L62)） |
| 65 | `SetMuProfileProc` | 全局 | `iwpriv set_mu_profile` 处理 |
| 148 | `ShowMuProfileProc` | 全局 | `iwpriv show_mu_profile` 处理 |
| 208 | `SetGroupTblEntryProc` | 全局 | `iwpriv` 设置 Group TBL |
| 506 | `ShowGroupTblEntryProc` | 全局 | `iwpriv` 显示 Group TBL |
| 562 | `SetClusterTblEntryProc` | 全局 | `iwpriv` 设置 Cluster TBL |
| 699 | `ShowClusterTblEntryProc` | 全局 | `iwpriv` 显示 Cluster TBL |
| 761 | `SetMuEnableProc` | 全局 | `iwpriv set_mu_enable` |
| 801 | `ShowMuEnableProc` | 全局 | `iwpriv show_mu_enable` |
| 836 | `SetGroupUserThresholdProc` | 全局 | 设置 Group User 阈值 |
| 908 | `ShowGroupUserThresholdProc` | 全局 | 显示阈值 |
| 943 | `SetCalculateInitMCSProc` | 全局 | 计算 Init MCS |
| 999 | `SetGroupNssThresholdProc` | 全局 | 设置 Group NSS 阈值 |
| 1064 | `ShowGroupNssThresholdProc` | 全局 | 显示 |
| 1105 | `SetTxReqMinTimeProc` | 全局 | 设置 TX 请求最小时间 |
| 1147 | `ShowTxReqMinTimeProc` | 全局 | 显示 |
| 1190 | `ShowCalcInitMCSProc` | 全局 | 显示计算 Init MCS |
| 1248 | `SetSuNssCheckProc` | 全局 | 设置 SU NSS 检查 |
| 1299 | `ShowSuNssCheckProc` | 全局 | 显示 |
| 1341 | `SetTriggerGIDMgmtFrameProc` | 全局 | 触发 GID 管理帧 |
| 1415 | `SetTriggerSndProc` | 全局 | 触发探测 |
| 1452 | `SetMuNdpDeltaTxPwr` | 全局 | 设置 MU NDP Delta TX 功率 |
| 1500 | `SetTriggerBbpProc` | 全局 | 触发 BBP |
| 1545 | `SetTriggerGroupProc` | 全局 | 触发分组 |
| 1590 | `SetTriggerDegroupProc` | 全局 | 触发解组 |
| 1629 | `SetTriggerMuTxProc` | 全局 | 触发 MU TX |
| 1764 | `SetTxopDefaultProc` | 全局 | 设置默认 TXOP |
| 1810 | `ShowTxopDefaultProc` | 全局 | 显示 |
| 1852 | `SetSuLossThresholdProc` | 全局 | 设置 SU 丢包阈值 |
| 1898 | `ShowSuLossThresholdProc` | 全局 | 显示 |
| 1940 | `SetMuGainThresholdProc` | 全局 | 设置 MU 增益阈值 |
| 1986 | `ShowMuGainThresholdProc` | 全局 | 显示 |
| 2028 | `SetSecondaryAcPolicyProc` | 全局 | 设置 Secondary AC 策略 |
| 2074 | `ShowSecondaryAcPolicyProc` | 全局 | 显示 |
| 2116 | `SetGroupTblDmcsMaskProc` | 全局 | 设置 Group TBL DMCS 掩码 |
| 2162 | `ShowGroupTblDmcsMaskProc` | 全局 | 显示 |
| 2204 | `SetMaxGroupSearchCntProc` | 全局 | 设置最大组搜索计数 |
| 2250 | `ShowMaxGroupSearchCntProc` | 全局 | 显示 |
| 2284 | `ShowMuProfileTxStsCntProc` | 全局 | 显示 MU Profile TX 状态计数 |
| 2336 | `ShowHqaMURxPktCnt` | 全局 | 显示 HQA MU RX 包计数 |
| 2347 | `ShowHqaMUTxPktCnt` | 全局 | 显示 HQA MU TX 包计数 |
| 2366 | `ShowGroupTblEntryCallback` | static | GroupTbl 查询结果回显示 |
| 2406 | `ShowMuProfileEntryCallback` | static | MuProfile 查询回显示 |
| 2429 | `ShowMuEnableCallback` | static | MuEnable 查询回显示 |
| 2445 | `ShowGroupUserThresholdCallback` | static | 阈值查询回显示 |
| 2455 | `ShowSecondaryAcPolicyCallback` | static | 策略查询回显示 |
| 2464 | `ShowGroupTblDmcsMaskCallback` | static | DMCS 掩码回显示 |
| 2473 | `ShowMaxGroupSearchCntCallback` | static | 组搜索计数回显示 |
| 2482 | `ShowTxReqMinTimeCallback` | static | TX 请求最小时间回显示 |
| 2490 | `ShowMuProfileTxStsCntCallback` | static | TX 状态计数回显示 |
| 2514 | `ShowSuNssCheckCallback` | static | SU NSS 检查回显示 |
| 2522 | `ShowGroupNssThresholdCallback` | static | NSS 阈值回显示 |
| 2532 | `ShowClusterTblEntryCallback` | static | Cluster TBL 回显示 |
| 2549 | `ShowTxopDefaultCallback` | static | TXOP 默认值回显示 |
| 2557 | `ShowSuLossThresholdCallback` | static | SU 丢包阈值回显示 |
| 2566 | `ShowMuGainThresholdCallback` | static | MU 增益阈值回显示 |
| 2575 | `ShowStatusOfCommand` | static | 命令状态回显示 |
| 2583 | `ShowStatusOfHqaCommand` | static | HQA 命令状态回显示 |
| 2592 | `hqa_wifi_test_mu_cal_init_mcs` | 全局 | HQA MU 计算 Init MCS |
| 2665 | `hqa_wifi_test_mu_get_init_mcs_callback` | static | HQA InitMCS 回调 |
| 2704 | `hqa_wifi_test_mu_get_init_mcs` | 全局 | HQA 获取 Init MCS |
| 2758 | `hqa_wifi_test_mu_cal_lq` | 全局 | HQA MU 计算 LQ |
| 2832 | `hqa_wifi_test_su_cal_lq` | 全局 | HQA SU 计算 LQ |
| 2895 | `hqa_wifi_test_mu_get_su_lq_callback` | static | HQA SU LQ 回调 |
| 2936 | `hqa_wifi_test_su_get_lq` | 全局 | HQA SU 获取 LQ |
| 2985 | `hqa_wifi_test_mu_get_lq_callback` | static | HQA MU LQ 回调 |
| 3077 | `hqa_wifi_test_mu_get_lq` | 全局 | HQA MU 获取 LQ |
| 3127 | `hqa_wifi_test_snr_offset_set` | 全局 | HQA 设置 SNR 偏移 |
| 3170 | `hqa_wifi_test_mu_set_zero_nss` | 全局 | HQA 设置零 NSS |
| 3215 | `hqa_wifi_test_mu_speed_up_lq` | 全局 | HQA 加速 LQ |
| 3261 | `hqa_wifi_test_mu_table_set` | 全局 | HQA 设置 MU/SU 表 |
| 3396 | `hqa_wifi_test_mu_group_set` | 全局 | HQA 设置 MU 组 |
| 3482 | `hqa_wifi_test_mu_get_qd_callback` | static | HQA 获取 QD 回调 |
| 3538 | `hqa_wifi_test_mu_get_qd` | 全局 | HQA 获取 QD |
| 3591 | `hqa_wifi_test_mu_set_enable` | 全局 | HQA 设置 MU 使能 |
| 3636 | `hqa_wifi_test_mu_trigger_mu_tx` | 全局 | HQA 触发 MU TX |
| 3711 | `eventDispatcher` | static | 主事件分发器（真正的定义） |
| 3862 | `hqa_mu_get_init_mcs` | 全局 | HQA 用户接口：获取 Init MCS |
| 3894 | `hqa_mu_cal_init_mcs` | 全局 | HQA 用户接口：计算 Init MCS |
| 4073 | `hqa_mu_cal_lq` | 全局 | HQA 用户接口：计算 LQ |
| 4253 | `hqa_mu_get_lq` | 全局 | HQA 用户接口：获取 LQ |
| 4270 | `hqa_su_cal_lq` | 全局 | HQA 用户接口：SU 计算 LQ |
| 4372 | `hqa_su_get_lq` | 全局 | HQA 用户接口：SU 获取 LQ |
| 4395 | `hqa_mu_set_snr_offset` | 全局 | HQA 用户接口：设置 SNR 偏移 |
| 4418 | `hqa_mu_set_zero_nss` | 全局 | HQA 用户接口：设置零 NSS |
| 4441 | `hqa_mu_set_speedup_lq` | 全局 | HQA 用户接口：加速 LQ |
| 4464 | `hqa_mu_set_mu_table` | 全局 | HQA 用户接口：设置 MU 表 |
| 4557 | `hqa_mu_set_group` | 全局 | HQA 用户接口：设置 MU 组 |
| 4853 | `hqa_mu_get_qd` | 全局 | HQA 用户接口：获取 QD |
| 4895 | `hqa_mu_set_enable` | 全局 | HQA 用户接口：设置 MU 使能 |
| 4919 | `hqa_mu_set_gid_up` | 全局 | HQA 用户接口：设置 GID/UP |
| 5017 | `hqa_mu_set_trigger_mu_tx` | 全局 | HQA 用户接口：触发 MU TX |
| 5131 | `hqa_mu_reset_murx_cnt` | 全局 | HQA 用户接口：重置 MU RX 计数 |
| 5153 | `hqa_mu_reset_mutx_cnt` | 全局 | HQA 用户接口：重置 MU TX 计数 |

### 3.2 条件编译宏

| 宏 | 保护区域 | 影响函数 |
|---|---|---|
| `CFG_SUPPORT_MU_MIMO` | L56-L5176 | 整个文件 |
| `CFG_BIG_ENDIAN` | L137-L139, L187-L189, L460-L462, L495-L497, L548-L549, L657-L663, L688-L689, L741-L742, L790-L792, L826-L827, L897-L898, L933-L934, L980-L982, L1053-L1054, L1088-L1089, L1136-L1137, L1172-L1173, L1229-L1230, L1280-L1281, L1323-L1324, L1404-L1405, L1440-L1441, L1488-L1489, L1534-L1535, L1579-L1580, L1618-L1619, L1743-L1747, L1792-L1793, L1834-L1835, L1880-L1881, L1922-L1923, L1968-L1969, L2010-L2011, L2056-L2057, L2098-L2099, L2144-L2145, L2186-L2187, L2232-L2233, L2274-L2275, L2324-L2325, L2536-L2537, L2653-L2654, L2746-L2747, L2820-L2821, L2883-L2884, L2974-L2975, L3115-L3116, L3158-L3159, L3203-L3204, L3248-L3250, L3378-L3379, L3470-L3471, L3579-L3580, L3624-L3625, L3699-L3700, L3720-L3721 | 大端字节序转换 |
| `CONFIG_AP_SUPPORT` | L1153 → 被间接包含，未出现直接 #ifdef | 假定全局有效 |

### 3.3 空函数

无真正的空函数。所有函数均有实现体。

### 3.4 跨模块引用

- `AndesAllocCmdMsg()` / `AndesInitCmdMsg()` / `AndesAppendCmdMsg()` / `AndesSendCmdMsg()` — MCU 消息基础设施
- `SET_CMD_ATTR_*` — 命令属性宏
- `strsep()` / `os_str_tol()` / `simple_strtol()` — 字符串解析
- `cpu2le32()` / `cpu2le16()` — 字节序转换
- 所有命令都通过 `EXT_CID` + `EXT_CMD_ID_MU_MIMO` 发送到 MCU(N9)

### 3.5 文件结构特点

- **前半部分（L65-L835）**：`iwpriv` 调试命令的 Set/Show 成对函数（mu_profile、group_tbl、cluster_tbl、mu_enable 等）
- **中部（L836-L1986）**：更多阈值/策略的 Set/Show 成对函数
- **回调函数群（L2366-L2590）**：约 16 个 `ShowXxxCallback`，均从 `eventDispatcher` 分发
- **HQA 测试函数群（L2592-L3710）**：约 12 个 `hqa_wifi_test_*` 底层操作函数
- **`eventDispatcher`（L3711-L3860）**：主事件分发器，约 20 个 case 分发到回调
- **HQA 用户接口（L3862-L5174）**：约 18 个 `hqa_mu_*` / `hqa_su_*` 用户命令处理函数

---

## 4. 综合分析

### 4.1 文件角色对比

| 文件 | 角色 | 性质 |
|---|---|---|
| `cmm_fw_uni_event.c` | 固件事件处理中枢 | 9235 行，最大文件，含 ~120 个函数，覆盖所有 UniEvent 类型 |
| `cmm_asic_mt_fw.c` | ASIC 操作桥接层 | 2209 行，约 40 个函数，统一 UniCmd / CmdExt 两种路径 |
| `ap_mumimo.c` | MU-MIMO 调试/HQA 测试命令 | 5176 行，约 60 个函数，纯 iwpriv 调试接口 |

### 4.2 v9.2 本地修改（仅 `cmm_fw_uni_event.c`）

共 **4 处**修改，全部为了加固内核稳定性：

1. **`UniCmdStaRecRsp`**：WCID 越界校验 + SW 连接 BC/MC 映射
2. **`uni_event_parse_all_sta_tx_rate`**：`u2WlanIdx` 字节序修复
3. **`UniEventAllStaUnsolicitHandler`**：每个 tag 的 `StaNum` clamp
4. **`UniEventLocDone`**：WCID LocDone 守卫

### 4.3 未覆盖风险

- `cmm_asic_mt_fw.c` 和 `ap_mumimo.c` 目前无本地修改，但若上游有大版本更新仍需重新审核
- `ap_mumimo.c` 中所有调试命令硬编码 `HOST2N9` 目标，如果后续芯片切换 MCU 架构需要全量更新
- 三个文件均无单元测试覆盖，唯一的质量保障来自运行时日志

### 4.4 建议后续动作

- `cmm_fw_uni_event.c` 的 4 处 v9.2 修改已打 `merge=ours` 标记，后续合入上游时需重点检查这几段
- 对 `cmm_asic_mt_fw.c` 中的 `WIFI_UNIFIED_COMMAND` / `CmdExt` 二选一路径，可在适当时机清理仅保留 UniCmd 路径
- `ap_mumimo.c` 的 HQA 测试函数有大量字符串解析样板代码，可考虑统一抽取公共模式
