# 20260811 arEventTable 探索记录

> 任务：为下一轮"逐项函数体验证"提供地图。本轮不做逐项验证。
> 目标文件：package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/cmm_fw_uni_event.c（共 9235 行，末尾 `#endif /* WIFI_UNIFIED_COMMAND */`）
> 表体：8059-8121（`static PROCESS_RX_UNSOLICIT_EVENT_FUNCTION arEventTable[UNI_EVENT_ID_MAX_NUM]`）
> 分派点：8123-8137 `UniEventUnsolicitMainHandler`（`if (eid < UNI_EVENT_ID_MAX_NUM && arEventTable[eid] != NULL)`，未注册走 "Unknown Unsolicit Event" 分支）
> 全部行号为本会话当次 grep/Read 实测（2026-08-11）。

---

## 1. 表体验证结果

**实际注册数：34 个（25 无条件 + 9 条件编译开启）——与文档结论（34 = 25 + 9）一致。**

### 1.1 表体逐项计数（表体 8059-8121 全量读）

无条件注册 25 个：

| 表体行 | 事件 ID（表体原文） | 函数名（表体原文逐字） |
|---|---|---|
| 8061 | UNI_EVENT_ID_FW_LOG_2_HOST | UniEventFwLog2HostHandler |
| 8062 | UNI_EVENT_ID_STAREC | UniEventStaRecUnsolicitHandler |
| 8063 | UNI_EVENT_ID_IE_COUNTDOWN | UniEventIECountDownHandler |
| 8064 | UNI_EVENT_ID_ASSERT_DUMP | UniEventAssertDumpHandler |
| 8065 | UNI_EVENT_ID_BEACON_TIMEOUT | UniEventBeaconTimeoutHandler |
| 8066 | UNI_EVENT_ID_PS_SYNC | UniEventPSSyncHandler |
| 8067 | UNI_EVENT_ID_ECC_CAL | UniEventECCCalHandler |
| 8068 | UNI_EVENT_ID_RDD | UniEventRDDReportHandler |
| 8075 | UNI_EVENT_ID_TXPOWER | UniEventTxPowerUnsolicitHandler |
| 8076 | UNI_EVENT_ID_BA_OFFLOAD | UniEventBaOffload |
| 8077 | UNI_EVENT_ID_RA | UniEventRAHandler |
| 8078 | UNI_EVENT_ID_SPECTRUM | UniEventSpectrumGetData |
| 8085 | UNI_EVENT_ID_THERMAL | UniEventThermalUnsolicitHandler |
| 8086 | UNI_EVENT_ID_NOISE_FLOOR | UniEventNoiseFloorHandler |
| 8087 | UNI_EVENT_ID_TPC | UniEventTpcUnsolicitHandler |
| 8088 | UNI_EVENT_ID_MEC | UniEventMecUnsolicitHandler |
| 8089 | UNI_EVENT_ID_TESTMODE_CTRL | UniEventTestModeUnsolicitHandler |
| 8098 | UNI_EVENT_ID_RXFE_CTRL | UniEventRxFeCompHandler |
| 8102 | UNI_EVENT_ID_RRO | UniEventRROHandler |
| 8103 | UNI_EVENT_ID_MLO_ALGO | UniEventMloMldAlgoHandler |
| 8110 | UNI_EVENT_ID_STATE | UniEventStateUnsolicitHandler |
| 8111 | UNI_EVENT_ID_PER_STA_INFO | UniEventPerStaUnsolicitHandler |
| 8112 | UNI_EVENT_ID_ALL_STA_INFO | UniEventAllStaUnsolicitHandler |
| 8113 | UNI_EVENT_ID_EPCS | UniEventEPCSHandler |
| 8114 | UNI_EVENT_ID_BSS_MATCH | UniEventBssMatchHandler |

条件编译注册 11 个（全开上限），当前开启 9 个：

| 表体行 | 事件 ID | 函数名 | 包裹宏 | 当前状态 |
|---|---|---|---|---|
| 8070 | UNI_EVENT_ID_IDC | UniEventIDCHandler | WIFI_MD_COEX_SUPPORT | 关闭 |
| 8073 | UNI_EVENT_ID_SR | UniEventSRHandler | CFG_SUPPORT_FALCON_SR | 开启 |
| 8080 | UNI_EVENT_ID_MURU | UniEventMuruUnsolicitHandler | DOT11_HE_AX | 开启 |
| 8083 | UNI_EVENT_ID_BF | UniEventBFHandleEvent | TXBF_SUPPORT | 开启 |
| 8092 | UNI_EVENT_ID_TWT_SYNC | UniEventTWTSyncHandler | DOT11_HE_AX + WIFI_TWT_SUPPORT | 开启 |
| 8096 | UNI_EVENT_ID_CSI | UniEventCSIHandler | CFG_SUPPORT_CSI | 开启 |
| 8100 | UNI_EVENT_ID_BSS_ER | UniEventBssErHandler | MLR_SUPPORT | 开启 |
| 8105 | UNI_EVENT_ID_PP | UniEventStaticPpHandler | DOT11_EHT_BE | 开启 |
| 8108 | UNI_EVENT_ID_LOCATION | UniEventLocUnsolicitHandler | FTM_SUPPORT | 关闭 |
| 8116 | UNI_EVENT_ID_SCSA | UniEventSCSAHandler | ZERO_PKT_LOSS_SUPPORT | 开启 |
| 8119 | UNI_EVENT_ID_MLD | UniEventMldUnsolicitHandler | DOT11_EHT_BE | 开启 |

表头 `[0 ... UNI_EVENT_ID_MAX_NUM - 1] = NULL`（8060）——未显式注册的 eid 槽位为 NULL，分派函数统一走 else 分支。

### 1.2 条件宏编译状态裁判（本次实测，不采信文档）

裁判 1：编译树 `.cmm_fw_uni_event.o.cmd`（build_dir/target-aarch64_generic+cortex-a73_musl/linux-mediatek_filogic_a73/mt_wifi7/mt_wifi/chip/mcu/，隐藏文件，1862 行）的 -D 全量提取（grep -oE "\-D[A-Z0-9_]+" 全量输出）：

- 开启（-D 存在）：CFG_SUPPORT_FALCON_SR / DOT11_HE_AX / TXBF_SUPPORT / WIFI_TWT_SUPPORT / CFG_SUPPORT_CSI / MLR_SUPPORT / DOT11_EHT_BE / ZERO_PKT_LOSS_SUPPORT（另见 CFG_SUPPORT_FALCON_MURU、CONFIG_AP_SUPPORT——MURU handler 内层条件）
- 未传递（-D 不存在）：WIFI_MD_COEX_SUPPORT、FTM_SUPPORT

裁判 2：源码 #define 兜底检查（防止头文件定义绕过 -D 缺失）：

- `grep -rn "define WIFI_MD_COEX_SUPPORT" package/mtk/drivers/mt_wifi7/src/mt_wifi/ | wc -l` = 0
- `grep -rn "define FTM_SUPPORT" package/mtk/drivers/mt_wifi7/src/mt_wifi/ | wc -l` = 0

结论：IDC 与 LOCATION 两个 handler 确定不参与当前构建；其余 9 个条件项参与。**注册数 34 = 25 + 9，与文档 3.5 一致。**

### 1.3 编译归属（表体所在文件参与编译）

- `build_dir/.../mt_wifi7/mt_wifi/chip/mcu/cmm_fw_uni_event.o` 存在（mt_wifi7 树是编译树；mt_hwifi 树只有 .c 无 .o，不编译）
- `.cmm_fw_uni_event.o.cmd` 第 1 行 savedcmd 确认编译命令来自 mt_wifi_ap 目录编译 mt_wifi/chip/mcu/cmm_fw_uni_event.c，含 `-DWIFI_UNIFIED_COMMAND`、`-DMT7992` 等
- `build_dir/.../mt_wifi7/mt_wifi/hw_ctrl/sr_cmd.o` 存在（UniEventSRHandler 所在文件编译归属确认）

---

## 2. handler 清单（34 个：函数名 / 文件 / 定义行 / 函数行数 / 一级调用链）

函数名全部从表体 grep 输出逐字复制；定义行从 grep -n 输出定位；函数行数 = 定义行到函数结束 `}` 行之差（结束行均从 Read 输出确认）。

| # | 函数名 | 文件 | 定义行-结束行 | 行数 | 一级调用链（同文件辅助函数标注行号范围） |
|---|---|---|---|---|---|
| 1 | UniEventFwLog2HostHandler | cmm_fw_uni_event.c | 265-300 | 36 | UniEventFwLogFormatProc(183-238)、UniEventFwLogMemoryProc(240-262)；pAd NULL 检查有 |
| 2 | UniEventStaRecUnsolicitHandler | 同上 | 334-375 | 42 | UniEventStaRecUpdateMaxAmsduLenProc(306-332) |
| 3 | UniEventIECountDownHandler | 同上 | 610-659 | 50 | UniEventIECountDownCSAProc(488-547)、IECountDownBCCProc(550-562, HE_AX)、IECountDownPPCSAProc(565-608) |
| 4 | UniEventAssertDumpHandler | 同上 | 705-734 | 30 | UniEventAssertContentProc(661-703) |
| 5 | UniEventBeaconTimeoutHandler | 同上 | 809-838 | 30 | UniEventBeaconTimeoutInfoProc(736-807) |
| 6 | UniEventPSSyncHandler | 同上 | 973-1006 | 34 | UniEventClientPSInfoProc(840-896)、UniEventMultiClientPSInfoProc(898-971) |
| 7 | UniEventECCCalHandler | 同上 | 1018-1046 | 29 | UniEventECCCalGroupPointResultProc(1008-1016) |
| 8 | UniEventRDDReportHandler | 同上 | 1081-1206 | 126 | UniEventRDDReportProc(1049-1074, MT_DFS_SUPPORT)；CONFIG_ATE 分支(1158-1198)调 MT_ATEInsertRddLog |
| 9 | UniEventTxPowerUnsolicitHandler | 同上 | 2139-2168 | 30 | EventTxPowerEPAInfo(外部) |
| 10 | UniEventBaOffload | 同上 | 2478-2549 | 72 | uni_event_rx_addba(2370-2412)、uni_event_rx_delba(2414-2445)、uni_event_tx_addba(2447-2476) |
| 11 | UniEventRAHandler | 同上 | 4055-4091 | 37 | UniEventGBand256QamProbeResult(3701-3730)、UniEventGetRuRaInfo(3838-3957)、UniEventGetMuRaInfo(3960-4054) |
| 12 | UniEventSpectrumGetData | 同上 | 2948-3007 | 60 | RTEnqueueInternalCmd(CMDTHRED_WIFISPECTRUM_DUMP_RAW_DATA / CMDTHRED_PHY_ICS_DUMP_RAW_DATA) |
| 13 | UniEventThermalUnsolicitHandler | 同上 | 4166-4219 | 54 | EventThermalSensorShowInfo / TaskResp / ProtInfo / ProtDutyInfo / ProtDutyNotify / RadioNotify(全部外部) |
| 14 | UniEventNoiseFloorHandler | 同上 | 4336-4372 | 37 | UniEventNFAvgPwr(4221-4334) |
| 15 | UniEventTpcUnsolicitHandler | 同上 | 4428-4464 | 37 | UniEventTpcDownLinkTbl(4375-4404)、UniEventTpcUpLinkTbl(4406-4426) |
| 16 | UniEventMecUnsolicitHandler | 同上 | 4532-4563 | 32 | UniMecInfoAmsduEnPrint(4466-4502)、UniMecInfoAmsduThrPrint(4504-4530) |
| 17 | UniEventTestModeUnsolicitHandler | 同上 | 4565-4608 | 44 | CONFIG_WLAN_SERVICE 开启→ops->op_evt_rf_test_cb；否则 CONFIG_ATE→MT_ATERFTestCB |
| 18 | UniEventRxFeCompHandler | 同上 | 2799-2821 | 23 | EventRxFeCompHandler(外部) |
| 19 | UniEventRROHandler | 同上 | 2740-2797 | 58 | uni_event_rro_status(2551-2633)、uni_event_rro_del_chk(2635-2738) |
| 20 | UniEventMloMldAlgoHandler | 同上 | 6176-6206 | 31 | UniEventMloMldRec(6087-6174) |
| 21 | UniEventStateUnsolicitHandler | 同上 | 6806-6848 | 43 | uni_event_state_tx_rate_info(6735-6750)、rx_rate_info(6752-6769)、rx_stat_info(6771-6804) |
| 22 | UniEventPerStaUnsolicitHandler | 同上 | 7294-7330 | 37 | uni_event_parse_per_sta_update_txcnt(7195-7291, RACTRL_FW_OFFLOAD_SUPPORT) |
| 23 | UniEventAllStaUnsolicitHandler | 同上 | 7942-8057 | 116 | uni_event_parse_all_sta_tx_rate(7332-7478)、tx_stat(7480-7538)、txrx_adm_stat(7540-7653)、txrx_air_time(7655-7694)、trx_msdu_count(7696-7894)、data_tx_retry_count(7897-7940, TXRX_STAT/TR181) |
| 24 | UniEventEPCSHandler | 同上 | 9063-9111 | 49 | uni_event_epcs_result(9021-9061) |
| 25 | UniEventBssMatchHandler | 同上 | 9113-9147 | 35 | 无（只打印，见风险 R28） |
| 26 | UniEventSRHandler | **sr_cmd.c** | 13187-13373 | 187 | 40+ case 牵出 20+ 子函数（UniPrintSrEvent/UniCsrEventFixPwr/UniSrSrgBitmap/UniPrintSrCnt/UniSrEventSrSd/UniCsrEventCoordApInfo/UniCsrEventStaInfo/UniCsrEventCnt/UniCsrEventCoSrInfo/UniSrEventSrCap/SrPara/SrCond/SrRcpiTbl/SrRcpiTblOfst/UniSrCmdSrQCtrl/UniSrCmdSrIBPD/UniSrEventSrNRT/SrNRTCtrl/SrInd/SrFNQCtrl/SrFrmFilt/SrInterPsCtrl/SrInterPsDbg/SrSiga/UniSrMeshTopo/UniSrEventSrUlStatus/UniEventMeshUplinkTraffic/UniPrintSrTxCount/UniSrEventMeshStaThreshold/UniPrintSrSupportmodeEvent 等，均在同文件） |
| 27 | UniEventMuruUnsolicitHandler | cmm_fw_uni_event.c | 3097-3154 | 58 | muru_tune_ap_muedca_handler / muru_statistic_handler / muru_mimo_stat_handler / muru_dbg_stat_handler（外部；内层 #if CFG_SUPPORT_FALCON_MURU && CONFIG_AP_SUPPORT，两宏均开启） |
| 28 | UniEventBFHandleEvent | 同上 | 3619-3698 | 80 | UniEventBfStaRecHandle(3196-3203)、BFCtrlTxSndHandle(3205-3333)、BfPfmuTagReadHandle(3335-3353)、BfPfmuDataReadHandle(3355-3366)、BfCalPhase(3369-3403)、BfPlyInfo(3405-3476)、BFMuMetricInfo(3478-3510)、BfTxCmdCfgInfo(3512-3527)、TxBfSndCntInfo(3529-3565)、BFCtrlFbRptDbgInfoHandle(3567-3617) |
| 29 | UniEventTWTSyncHandler | 同上 | 4759-4805 | 47 | UniEventClientTWTInfoProc(4660-4680)、UniEventTWTMgmtFrameTxsProc(4682-4757) |
| 30 | UniEventCSIHandler | 同上 | 5142-5181 | 40 | UniEventCSIDataProc(4810-5140) |
| 31 | UniEventBssErHandler | 同上 | 2857-2906 | 50 | uni_event_mlr_fsm_update(2824-2855) |
| 32 | UniEventStaticPpHandler | 同上 | 5547-5586 | 40 | UniEventDscbProc(5336-5437)、UniEventPpStat(5461-5545)、UniEventPpInfo(5439-5459) |
| 33 | UniEventSCSAHandler | 同上 | 5269-5298 | 30 | UniEventBcnTxStatus(4611-4655) |
| 34 | UniEventMldUnsolicitHandler | 同上 | 6051-6084 | 34 | UniEventMldAt2lmTo(5969-5998)、UniEventMldReconfigTo(6006-6041) |

**变体模式执行记录**：
- UniEventSRHandler 在 cmm_fw_uni_event.c 内 grep 仅命中表体 8073（定义未在本文件）→ 按纪律跑变体：`grep -rn "UniEventSR" package/mtk/drivers/mt_wifi7/src/mt_wifi/` 全树搜 → 定义在 hw_ctrl/sr_cmd.c:13187，声明在 include/hw_ctrl/cmm_fw_uni_event.h:4240。**这是 34 个中唯一定义在别的文件的 handler。**
- 其余 33 个均在 cmm_fw_uni_event.c 内定位到定义行，无"定义未找到"项。
- 未发现需要前缀/大小写/拼写变体才命中的情况（本轮无 show_muru_/Unsolicit/IsValied/deley 型案例出现于表体函数名）。

**关闭的 2 个条件 handler（不参与当前构建，供对照）**：UniEventIDCHandler（cmm_fw_uni_event.c 1209-1247，WIFI_MD_COEX_SUPPORT 内）、UniEventLocUnsolicitHandler（cmm_fw_uni_event.c 5822-5887，FTM_SUPPORT 内，其辅助 UniEventLocDone/LocResult/LocTrigger/LocRangeReqMCBurst 在 5589-5820）。

---

## 3. 复杂度地图

### 3.1 handler 本体规模分布（34 个，按第 2 节表格行数逐个数）

- 小函数（≤50 行）：25 个（#1 36、#2 42、#3 50、#4 30、#5 30、#6 34、#7 29、#9 30、#11 37、#14 37、#15 37、#16 32、#17 44、#18 23、#20 31、#21 43、#22 37、#24 49、#25 35、#29 47、#30 40、#31 50、#32 40、#33 30、#34 34）
- 中函数（51-100 行）：6 个（#10 72、#12 60、#13 54、#19 58、#27 58、#28 80）
- 大函数（>100 行）：3 个（#8 126、#23 116、#26 187）

合计 25+6+3 = 34，与注册数一致。

### 3.2 长调用链（牵出深度 ≥2 或子函数上百行的）

| handler | 链形态 |
|---|---|
| #26 UniEventSRHandler（187 行） | 最深最宽：40+ case → 30 个子函数（同文件 sr_cmd.c），子函数再调 PrintSharedStaRaInfo/PrintSrCnt/PrintSrSd/wapp_send_sr_support_mode_query_rsp 等。**子函数体本轮只读了 13037-13186 一段（约 8 个），其余子函数（UniCsrEventFixPwr 等约 22 个）定义在 sr_cmd.c 更早区域未逐一读** |
| #23 UniEventAllStaUnsolicitHandler（116 行） | switch 6 个 case → 6 个 uni_event_parse_all_sta_*（各 43-199 行，合计约 600 行），每个内部循环 StaNum 次操作 pEntry 计数；tx_rate 分支还有 CONFIG_MAP_SUPPORT 内层 |
| #8 UniEventRDDReportHandler（126 行） | 内部自带 band 解析逻辑（RDD_INBAND/DFS_SDB/QA 三路径）+ CONFIG_ATE 分支（开启）→ MT_ATEInsertRddLog → UMT_ATEInsertRDD → insert_func |
| #28 UniEventBFHandleEvent（80 行） | 10 个子函数全在同文件 3196-3617（合计约 470 行），最大 UniEventBFCtrlTxSndHandle 129 行纯打印 |
| #30 UniEventCSIHandler（40 行） | 单链但子函数 UniEventCSIDataProc 331 行（本次读到的最大单函数），内嵌 25 个 TLV case + wlanCheckCSISegmentData/prepare_csi_data_to_push |
| #11 UniEventRAHandler（37 行） | UniEventGetRuRaInfo 120 行（phyMode[14] 索引解析）+ UniEventGetMuRaInfo 95 行，含 getTxModeRemap/getTxBw/getTone 等 10 个静态小工具函数（3763-3836） |
| #14 UniEventNoiseFloorHandler（37 行） | UniEventNFAvgPwr 114 行（band 循环 + IPI 历史数组 + nf[4]） |

### 3.3 与公共链 1 的关系（初步）

- 表体与分派函数（UniEventUnsolicitMainHandler）是公共链 1 的"FW 主动向 host 上报"通道的对端（unsolicited 事件消费点）；公共链 1（CONTEXT-20260730-02.md）记录的是命令下发链（chip_cmd_tx → AndesSendCmdMsg → writel 18 层）。
- 事件数据源头：GET_EVENT_HDR_ADD_PAYLOAD_TOTAL_LEN/GET_EVENT_HDR_ADDR（事件 rxd 头），即 Length/pData 均来自固件上报 —— 所有 handler 的 Length 校验问题都在"固件输入不可信"前提下评估。
- 分派处无事件去重/频率限制（每个事件直接回调），热事件（如 STA_REC/ALL_STA_INFO）的处理成本直接落在中断/软中断上下文（回调在哪个上下文执行需下一轮追 UniEventUnsolicitMainHandler 的调用者）。

---

## 4. 风险预判清单（只列本轮实际读到的，全部标注位置；结论均为"可疑点待验证"，非最终判定）

**A 类：Length 无下限校验（tags_len = Length - fixed_len 直接下溢）——出现于 12 个 handler 本体**
- R1：UniEventFwLog2HostHandler 279 行 `tags_len = Length - fixed_len`，Length < fixed_len 时 UINT32 下溢巨大值 → TAG_FOR_EACH 遍历失控。同文件 UniEventAllStaUnsolicitHandler(7954)、UniEventTrParamHandleEvent(8239) 有 `Length < fixed_len` 检查——同文件风格不一。
- R2：UniEventStaRecUnsolicitHandler 348 行同型。
- R3：UniEventIECountDownHandler 619 行同型。
- R4：UniEventAssertDumpHandler 714 行同型。
- R5：UniEventBeaconTimeoutHandler 818 行同型。
- R6：UniEventPSSyncHandler 982 行同型。
- R7：UniEventECCCalHandler 1026 行同型。
- R8：UniEventRDDReportHandler 1094 行同型，且 1096-1098 行在 Length 校验前直接 `TlvData = (void *)tag; rddidx = TlvData->rdd_idx;` 解引用（首个 tag 内容不可信）。
- R9：UniEventCSIHandler 5163 行同型（注意 5155 行先读了 pEventHdr->band_idx 再检查 Length——顺序颠倒，Length 校验在后）。
- R10：UniEventSCSAHandler 5281 行同型。
- R11：UniEventStaticPpHandler 5559 行同型。
- R12：UniEventMldUnsolicitHandler 6064 行同型。
- （对照）有 Length 检查的 handler：#9(2150)、#10(2491)、#11(4066)、#12(2967)、#13(4181)、#14(4351)、#15(4442)、#16(4546)、#17(4591, fixed_len 含 TLV 头更严)、#18(2812)、#19(2753)、#20(6187)、#21(6821)、#22(7309)、#23(7954)、#24(9076)、#25(9124)、#26(13200)、#27(3110)、#28(3632)、#29(4777)、#31(2870)。12 无检查 + 22 有检查 = 34，闭合。

**B 类：内部长度字段与总长不交叉核对（固件可注入巨大/下溢值）**
- R13：UniEventFwLogFormatProc 187 行 `u2MsgSize = le2cpu16(TlvData->u2Length) - sizeof(...)`，u2Length 固件值，UINT16 下溢；u2MsgSize 随后作为 RTEnqueueInternalCmd 复制长度（207-212 行）——与 TAG_LEN/总长无核对。
- R14：UniEventAssertContentProc 667/670 行 `u2MsgSize` 同源，且 670 行 `TlvData->aucBuffer[u2MsgSize] = 0` 用固件长度写 NUL——u2MsgSize 超过 aucBuffer 实际大小即越界写；694 行 os_move_mem 前只与 fw_dump_max_size 核对，未与 tag 实际长度核对。
- R15：UniEventRDDReportHandler CONFIG_ATE 分支 1173-1194 行：`len/dbg_len` 由固件 u4FuncLength 计算（`(u4FuncLength - sizeof + 8)>>3`），无与 TAG_LEN 交叉核对；1179-1180 行按 dbg_len 打印 tmp[i]、1189-1194 行按 len 复制 `data++`（UINT64 步进）——固件 u4FuncLength 巨大值时越界读。
- R16：UniEventMuruUnsolicitHandler 3119/3128 行 `tlv = tag + tlv_len` 后传 `(tags_len - tlv_len)`——Length ≥ fixed_len 不保证 tags_len ≥ tlv_len，下溢巨大值传子函数。
- R17：UniEventThermalUnsolicitHandler 4193-4213 行六个 case 均传 `(tags_len - sizeof(*tlv))`——同 R16 下溢模式（Length ≥ fixed_len 即 fixed_len 只含 event 头）。
- R18：UniEventNoiseFloorHandler 4363 行 `UniEventNFAvgPwr(pAd, tlv, tlv->u2Length)`——传固件 u2Length 而非 tags_len，未交叉核对。
- R19：UniEventTpcUnsolicitHandler 4454/4458 行 `UniEventTpcDownLinkTbl(pAd, (UINT8 *)tlv, Length)`——传整个 Length 而非 tags_len（子函数忽略该参数所以无直接危害，但参数语义错误）。
- R20：UniEventCSIHandler → UniEventCSIDataProc 4826 行 `UINT32 Length = TlvData->u2Length - sizeof(...)` 固件值下溢；4840 行 `while (Length >= u2Offset)` 循环 + 5093 行 `Length -= (u2Offset + body_len)`——body_len 巨大值时 Length 下溢回绕继续循环，prBuf 越界前进（5095-5096 行）。**CSI 是唯一做了大量 tag 长度校验（body_len 与期望值比较）的解析函数，但长度来源仍是固件自报。**
- R21：UniEventSpectrumGetData 3000-3006 行：TAG_FOR_EACH 循环结束后再次 `switch (*tag)`——循环后 tag 已前移（TAG_FOR_EACH 宏行为待确认），再次解引用疑似重复分派/越界读（疑似复制粘贴残留）。**需先读 TAG_FOR_EACH 宏定义确认循环后 tag 指向。**
- R22：UniEventMloMldAlgoHandler 6184 行 `fixed_len = sizeof(struct UNI_EVENT_RA)`——MLO_ALGO 事件用 RA 结构体大小作 fixed_len，疑似复制粘贴错结构体；若两者大小不同则解析错位（需对比两个结构体定义）。

**C 类：数组索引/越界（固件字段直接作索引）**
- R23：uni_event_state_tx_rate_info 6746 行 / rx_rate_info 6763 行 `os_move_mem(tx_mode_str, *(str + tx_mode), 20)`——str[6][20]，tx_mode 为固件 UINT8 无上限 → 越界读（且 20 字节复制目标 tx_mode_str[20] 恰好，源指针越界）。
- R24：UniMecInfoAmsduEnPrint 4498 行 `tlv->au4MecAlgoEnSta[u2WlanIdx>>5]`——u2WlanIdx 遍历到 wtbl 上界，数组大小未核对（需查结构体定义）。
- R25：UniEventBFHandleEvent 家族 10 个子函数均无长度参数（只传 tag 指针），内部直接按结构体解引用（如 3200 行 StaRecBfRead、3237 行 pBuf+sizeof 指针运算）——主 handler 只查总长不查 TAG_LEN，tag 短于结构体即越界读。
- R26：UniEventGetRuRaInfo 3882 行 `bw[getTxBw(...)]`——getTxBw(3812-3822) 返回 `bw_mapping - ((eTxRate >> 13) & 0x7)`，bw_mapping 最大 4，TX_BW 字段最大 7 → 结果可为负（UINT_8 回绕巨大值）→ bw[5] 数组越界读；phyMode[getTxModeRemap(...)] 的返回值范围 0-13 与 phyMode[14] 匹配（此路径安全）。
- R27：UniEventBssErHandler 2881 行 `case UNI_EVENT_BSS_ER_TX_MODE: break;`——空 case（事件被接收但无处理）。

**D 类：空壳/死代码迹象**
- R28：UniEventBssMatchHandler 9133-9140 行：case 命中后只 MTWF_PRINT 五条日志，无任何状态更新——空壳（同 03 教材 4.1 样本模式）。
- R29：UniEventMecUnsolicitHandler 4556-4557 行 `tlv->u2ReadType & MEC_EVENT_READ_TYPE_ALGO_EN`——位与判断（非 == 0），意图疑为位掩码但写法可能把非目标类型误判为命中。

**E 类：与公共链 1 的接口关系（下一轮验证点）**
- R30：所有 handler 的 Length/pData 来源（GET_EVENT_HDR_ADD_PAYLOAD_TOTAL_LEN 等宏）与公共链 1 的事件分发路径（UniEventUnsolicitMainHandler 的调用者）未追——"数据去哪"的一环待补。
- R31：本仓库用户修改痕迹（对比 03 教材 4.3 样板注释）：UniEventAllStaUnsolicitHandler 7963-7970 行中文注释"Defensive sanity check"（clamp 防御，用户加的）；uni_event_parse_all_sta_tx_rate 7352-7358 行中文注释"Fix u2WlanIdx endian conversion"（用户加的 le2cpu16）；UniEventLocDone 5616-5617 行 "rz: v9.2 | WCID LocDone 守卫"（FTM 关闭未生效）。**这些用户修改点正是 03 文档 5.2 说的"范围外错误"高发区，下一轮逐项验证时优先核对。**

---

## 5. 工作量估计与推进顺序

### 5.1 逐项验证成本分布（每项 = 做什么 / 数据去哪 / 缺陷 / 与公共链 1 的关系）

**快项（10-20 分钟/项，函数体已全读，只需核对结构体与宏）：**
- 快-1：#25 UniEventBssMatchHandler（空壳确认：查是否有外部状态机依赖其副作用——大概率无）
- 快-2：#7 UniEventECCCalHandler（29 行，子函数 9 行纯打印）
- 快-3：#18 UniEventRxFeCompHandler（23 行，子函数在外部 EventRxFeCompHandler——跨文件追）
- 快-4：#20 UniEventMloMldAlgoHandler（31 行，重点查 R22 的 UNI_EVENT_RA 结构体大小）
- 快-5：#9 UniEventTxPowerUnsolicitHandler（30 行，EventTxPowerEPAInfo 外部函数）
- 快-6：#15 UniEventTpcUnsolicitHandler（37 行，R19 参数语义）
- 快-7：#16 UniEventMecUnsolicitHandler（32 行，R24 数组大小 + R29 位与）
- 快-8：#33 UniEventSCSAHandler（30 行，R10 + UniEventBcnTxStatus 45 行）
- 快-9：#34 UniEventMldUnsolicitHandler（34 行，R12 + 两个子函数各 30/36 行）

**中项（20-40 分钟/项，子函数链中等，需要查结构体定义）：**
- 中-1：#1 UniEventFwLog2HostHandler（R1/R13 + 两个子函数 + FW_LOG_DUMP 条件分支 + RTEnqueueInternalCmd 消费点）
- 中-2：#2 UniEventStaRecUnsolicitHandler（R2 + amsdu_len 语义 + MAX_MSDU_SIZE 宏）
- 中-3：#3 UniEventIECountDownHandler（R3 + 三个子函数，其中 PPCSAProc 有 bcn_bpcc_op_lock 链）
- 中-4：#4 UniEventAssertDumpHandler（R4/R14——越界写风险最高之一，FW_DUMP_SUPPORT 分支）
- 中-5：#5 UniEventBeaconTimeoutHandler（R5 + BeaconTimeoutInfoProc 的 UpdateBeaconHandler 链）
- 中-6：#6 UniEventPSSyncHandler（R6 + ClientPSInfoProc/MultiClientPSInfoProc 的 qm_ops 链 + ps_sync_lock）
- 中-7：#14 UniEventNoiseFloorHandler（R18 + UniEventNFAvgPwr 114 行 + nf[] 消费点）
- 中-8：#19 UniEventRROHandler（已较规范：Length+TAG_LEN 校验都有，重点验 uni_event_rro_status 的 ba_entry 链）
- 中-9：#24 UniEventEPCSHandler（已较规范，uni_event_epcs_result 41 行）
- 中-10：#29 UniEventTWTSyncHandler（R16 同型检查 + TWTMgmtFrameTxsProc 76 行 + twt_cmd token 链）
- 中-11：#31 UniEventBssErHandler（R27 空 case + mlr_fsm_update 55 行）
- 中-12：#21 UniEventStateUnsolicitHandler（R23 越界 + 三个子函数）
- 中-13：#22 UniEventPerStaUnsolicitHandler（RACTRL 分支 + parse_per_sta_update_txcnt 97 行——注意它内部多处 `return` 提前退出 while 循环，行为待核）

**慢项（40-90 分钟/项，大函数或长链，需要跨文件）：**
- 慢-1：#26 UniEventSRHandler（187 行 + 30 个子函数分散在 sr_cmd.c 前 13000 行 + 部分子函数定义本轮未逐一读——**本轮最大未覆盖面**）
- 慢-2：#30 UniEventCSIHandler（UniEventCSIDataProc 331 行 + R20 下溢链 + wlanCheckCSISegmentData/prepare_csi_data_to_push 外部 + CSI_INFO 结构体）
- 慢-3：#23 UniEventAllStaUnsolicitHandler（116 行 + 6 个 parse 子函数约 600 行 + 用户 clamp 修改点 R31 优先核对 + CONFIG_MAP/TR181/TXRX 条件分支）
- 慢-4：#28 UniEventBFHandleEvent（80 行 + 10 个子函数约 470 行 + R25 家族无长度参数 + get_txbf_cmd_adapt_* 链）
- 慢-5：#8 UniEventRDDReportHandler（126 行 + band 解析三路径 + CONFIG_ATE 分支 R15 + MT_ATEInsertRddLog 链）
- 慢-6：#12 UniEventSpectrumGetData（R21 的 TAG_FOR_EACH 宏行为 + RTEnqueueInternalCmd 消费点 + 重复 switch 判定）
- 慢-7：#11 UniEventRAHandler（R26 越界 + UniEventGetRuRaInfo 120 行 + getTx* 工具函数族 + 结构体字段语义）
- 慢-8：#13 UniEventThermalUnsolicitHandler（R17 + 6 个 EventThermal* 外部函数——需跨文件定位，可能在 event.c/thermal 相关文件）
- 慢-9：#17 UniEventTestModeUnsolicitHandler（44 行本体小，但 op_evt_rf_test_cb 挂接链 + serv_test 结构 + CONFIG_WLAN_SERVICE 双路径）
- 慢-10：#27 UniEventMuruUnsolicitHandler（58 行 + 4 个 muru_* 外部函数 + R16 + CFG_SUPPORT_FALCON_MURU 内层）

**前置一次性工作（先做，约 30 分钟）：**
- 前-1：读 TAG_FOR_EACH / TAG_ID / TAG_LEN / TAG_HDR_LEN 宏定义（决定 R21 与所有 tags_len 遍历的正确性判定）
- 前-2：追 UniEventUnsolicitMainHandler 的调用者（事件在什么上下文分发——决定"数据去哪"的完整链路与中断上下文风险）
- 前-3：读 UNI_EVENT_ID_MAX_NUM 定义（决定表大小与 eid 上界）

### 5.2 建议推进顺序

1. 先做前-1/前-2/前-3（宏与分发上下文，一次投入全表受益）
2. 再扫快项（9 个），建立"规范 handler 长什么样"的基线（#19/#24 已是正面样本）
3. 然后中项按风险排序：#4（越界写）→ #21（越界读）→ #1 → #6 → #14 → 其余
4. 最后慢项按风险排序：#30（下溢回绕循环）→ #8（R15）→ #12（R21）→ #26（量最大）→ #28 → #11 → #23 → #13 → #17 → #27
5. 每项验证时优先核对 R31 的用户修改点（#23 的 clamp 与 le2cpu16、FTM 守卫）

---

## 6. 没做完的部分及停在哪

1. **sr_cmd.c 的 SR 子函数未逐一读**：#26 的约 22 个子函数（UniCsrEventFixPwr 等）定义在 sr_cmd.c 13000 行之前的区域，本轮只读了 13037-13186 段的 8 个（UniCsrEventCnt 尾部、UniCsrEventCoSrInfo、UniCsrEventCoordApInfo、UniSrEventSrSd、UniPrintSrCnt、UniSrSrgBitmap、UniPrintSrEvent、UniPrintSrSupportmodeEvent）。停在 sr_cmd.c 13037 行之前。
2. **cmm_fw_uni_event.c 8282-8912 区域**（UniEventGetRxStat 至 UniEventTestEngineHandleEvent 之间的 cmd 响应回调）已扫读但未逐函数记录——这些不是 arEventTable 成员，与 unsolicited 主链弱相关，仅作完整性记录（UniEventNicCapHwVersion 8946、UniEventNicCapEfuseVersion 8964 等）。
3. **外部函数未追**（下一轮才需要）：EventTxPowerEPAInfo、EventRxFeCompHandler、EventThermal*、muru_*、wlanCheckCSISegmentData、prepare_csi_data_to_push、MT_ATERFTestCB、StaRecBfRead 等。
4. **TAG_FOR_EACH 宏定义未读**（前-1，决定 R21 判定）。
5. **UniEventUnsolicitMainHandler 的调用者未追**（前-2，事件分发上下文）。
6. **结构体定义未核**：UNI_EVENT_RA（R22）、au4MecAlgoEnSta（R24）、UNI_EVENT_CSI_DATA_T/CSI_MAX_DATA_T（R20）、UNI_EVENT_STATE_TX_RATE_T 的 u1TxMode 字段范围（R23）等。

## 7. 异常、报错、hook 拦截、与预期不符项（原样返回）

1. **hook 拦截一次**：`grep -oE "\-D(WIFI_MD_COEX_SUPPORT|CFG_SUPPORT_FALCON_SR|DOT11_HE_AX|TXBF_SUPPORT|WIFI_TWT_SUPPORT|CFG_SUPPORT_CSI|MLR_SUPPORT|DOT11_EHT_BE|FTM_SUPPORT|ZERO_PKT_LOSS_SUPPORT)" build_dir/.../mt_wifi7/mt_wifi/chip/mcu/.cmm_fw_uni_event.o.cmd | sort | uniq -c`（grep+sort+uniq 3 个筛选工具组合）被 PreToolUse hook 拒绝，拒绝文本："拒绝执行筛选命令：复杂组合筛选（3 个筛选工具组合）——筛选面过小/过于复杂。正确做法：先全量输出查看，再逐级处理中间结果……依据 docs/03 第 2.4 节惯性 1"。改单工具 `grep -oE "\-D[A-Z0-9_]+"` 全量输出后通过。
2. **find 首次零输出**：`find ... -name "cmm_fw_uni_event.o.cmd"` 返回空——.o.cmd 是隐藏文件（`.cmm_fw_uni_event.o.cmd` 带点前缀），`-name` 精确名不匹配。改全量 `find ... -name "*cmm_fw_uni_event*"` 定位到隐藏文件。与预期不符项，已解决。
3. **UniEventSRHandler 定义不在 cmm_fw_uni_event.c**（预期在表体同文件）——34 个中唯一跨文件定义，已在第 2 节变体模式记录。这是本轮最大的与预期不符项。
4. **中断**：本会话曾因超时被暂停一次，恢复后重做最后一个工具调用（sr_cmd.o find，结果正常）。
5. **TodoList 提醒**：系统多次注入 TodoList 提醒（内容为旧会话遗留列表），任务禁止使用 TodoList，已全部忽略。
