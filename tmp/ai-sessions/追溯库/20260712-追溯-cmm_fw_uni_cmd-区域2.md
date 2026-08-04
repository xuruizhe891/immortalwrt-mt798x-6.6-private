# cmm_fw_uni_cmd.c 区域2 追溯报告（L12001-25000）

> 文件: `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/cmm_fw_uni_cmd.c`
> 本区域共约 13000 行，涵盖第 0x20-0x99 号 UNI_CMD_ID 的众多命令

---

## 一、函数总表

### 1. TXCMD 调试控制（`CFG_SUPPORT_FALCON_TXCMD_DBG`）

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `UniCmdTxCmdDbgCtrl` | 12007-12201 | 非静态 | TXCMD 调试入口，含分片处理 |
| `UniCmdTxCmdDbgTab[]` | 11983-12005 | 静态表 | 27 个 tag 的 handlers |

**条件编译**: `#endif /* CFG_SUPPORT_FALCON_TXCMD_DBG */` 在 L12202

### 2. SCS 智能载波侦听（`SMART_CARRIER_SENSE_SUPPORT`）

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `UniCmdSCSEventSendData` | 12205-12228 | 静态 | SCS 数据发送 |
| `UniCmdSCSGetGloAddrCtrl` | 12230-12247 | 静态 | 获取全局地址控制 |
| `UniCmdSCSEventSetPDThrRange` | 12249-12270 | 静态 | 设置 PD 阈值范围 |
| `UniCmdSCSSmartCarrierEnable` | 12272-12290 | 静态 | 智能载波使能 |
| `UniCmdSCSTab[]` | 12292-12313 | 静态表 | 4 个 tag |
| `UniCmdSCS` | 12315-12517 | 非静态 | SCS 主入口，标准 6-step 流程 |

**条件编译**: `#endif /* SMART_CARRIER_SENSE_SUPPORT */` 在 L12518

### 3. 模块 DVT（`WIFI_MODULE_DVT`）

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `UniCmdMDVT` | 12521-12585 | 非静态 | 模块 DVT 测试命令，简化 4-step |

**条件编译**: `#endif /* WIFI_MODULE_DVT */` 在 L12585

### 4. MIB（UNI_CMD_ID_MIB 0x22）

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `UniCmdMib` | 12590-12750 | 非静态 | MIB 计数器查询，标准 6-step 含分片 |

- 一对多 `RegPair[]`，响应 handler = `UniEventMibHandler`
- 每个 pair 包含 `Tag/Length/Counter`

### 5. Sniffer 模式（`CONFIG_HW_HAL_OFFLOAD`）

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `UniCmdSetSnifferMode` | 12756-12817 | 非静态 | 嗅探器模式，简化 4-step |

**条件编译**: `#endif /* CONFIG_HW_HAL_OFFLOAD */` 在 L12818

### 6. GPIO 控制（`WIFI_GPIO_CTRL`）

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `UniCmdGPIOEnable` | 12821-12835 | 静态 | GPIO 使能 handler |
| `UniCmdGPIOSetValue` | 12837-12851 | 静态 | GPIO 设值 handler |
| `UniCmdGPIOTab[]` | 12853-12864 | 静态表 | 2 个 tag |
| `UniCmdGPIO` | 12866-13039 | 非静态 | GPIO 主入口，标准 6-step |

**注意**: L12926 存在疑似笔误 `UniCmdWsysCfgTab[i]`，应改为 `UniCmdGPIOTab[i]`

**条件编译**: `#endif /* WIFI_GPIO_CTRL */` 在 L13040

### 7. EEPROM/EFUSE 访问

| 函数 | 行号 | 类型 | UNI_CMD_ID | 说明 |
|------|------|------|------------|------|
| `UniCmdEepromAccessRead` | 13042-13114 | 非静态 | UNI_CMD_ID_EEPROM_CONTROL | EEPROM 读 |
| `UniCmdEepromAccessWrite` | 13116-13185 | 非静态 | 同上 | EEPROM 写 |
| `UniCmdEfuseAccessRead` | 13187-13257 | 非静态 | UNI_CMD_ID_EFUSE_CONTROL | EFUSE 读 |
| `UniCmdEfuseAccessWrite` | 13259-13326 | 非静态 | 同上 | EFUSE 写 |
| `UniCmdEfuseFreeBlockCount` | 13328-13426 | 非静态 | 同上 | 空闲块计数，v0/v1/v2 三版本 |
| `UniCmdEfuseBufferModeSet` | 13428-13548 | 非静态 | 同上 | 缓冲区模式设置，支持多 seq |
| `UniCmdEfusBufferModeGet` | 13550-13633 | 非静态 | 同上 | 缓冲区模式读取 |

- 响应 handler: `UniEventEepromHandleEvent`, `UniEventEepromAccessWrite`, `UniEventEffuseHandleEvent`, `UniEventEfuseAccessWrite`, `UniEventEffuseHandleEvent`, `UniEventEfuseHandleEventV2`
- 均为简化 4-step 流程（无分片处理）

### 8. HW 芯片能力查询

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `getHWSupportByChip` | 13635-13646 | 非静态 | 返回 UNI_HW_CHIP_SUPP_EHT 或 UNI_HW_CHIP_SUPP_HE |

### 9. RA/RU 速率自适应

#### 9.1 主入口函数（非静态）

| 函数 | 行号 | UNI_CMD_ID | 说明 |
|------|------|------------|------|
| `UniCmdGetRuRaInfo` | 13649-13773 | UNI_CMD_ID_RA | 获取 RU/RA 信息 |
| `UniCmdHeraDbgCtrl` | 14019-14092 | UNI_CMD_ID_RA | HERA 调试控制 |
| `UniCmdHeraSupportRateTable` | 14094-14178 | UNI_CMD_ID_RA | MCS 能力表控制 |
| `UniCmdRAFixRateUpdateWoSta` | 14180-14258 | UNI_CMD_ID_RA | 无 STA 的固定速率更新 |
| `UniCmdGetMuRaInfo` | 14376-14498 | UNI_CMD_ID_RA | 获取 MU RA 信息 |
| `UniCmdRAParameterSet` | 14888-15034 | UNI_CMD_ID_RA | RA 参数通用发送，标准 6-step |
| `UniCmdRAFixedRateProc` | 15036-15045 | 包装器 | 调用 `UniCmdRAParameterSet` |
| `UniCmdRAFixedRateUlProc` | 15047-15056 | 包装器 | 同上 |
| `UniCmdRAAutoRateProc` | 15058-15067 | 包装器 | 同上 |

#### 9.2 静态 handler（Tag 处理函数）

| 函数 | 行号 | Tag |
|------|------|-----|
| `UniCmdGetHeraRelatedInfo` | 13775-13847 | UNI_CMD_RA_GET_HERA_RELATED_INFO |
| `UniCmdSetHeraStbcPriorityCtrl` | 13849-13882 | UNI_CMD_RA_HERA_STBC_PRIORITY |
| `UniCmdHeraSetUseVhtRateFor2G` | 13884-13901 | UNI_CMD_RA_SET_VHT_RATE_FOR_2G |
| `UniCmdSetHeraVht1024QamSupportCtrl` | 13903-13920 | UNI_CMD_RA_SET_VHT_1024_QAM |
| `UniCmdSetHeraMuInitRateIntervalCtrl` | 13922-13958 | UNI_CMD_RA_CFG_MU_INIT_RATE_INTV |
| `UniCmdHeraSetMaxPhyRate` | 13960-13985 | UNI_CMD_RA_SET_MAX_PHY_RATE |
| `UniCmdSetRAOption` | 13987-14017 | UNI_CMD_RA_OPTION_CTRL |
| `UniCmdHeraGetAllStaStats` | 14260-14281 | UNI_CMD_RA_GET_TX_RATE |
| `UniCmdHeraProtectionPerPpduDis` | 14283-14337 | UNI_CMD_RA_CFG_PTEC_PER_PPDU |
| `UniCmdSetHeraMuDisableSwitchSu` | 14339-14374 | UNI_CMD_RA_CFG_MU_DIS_SWITCH_SU |
| `UniCmdSetFixedRate` | 14500-14679 | UNI_CMD_RA_SET_FIXED_RATE |
| `UniCmdSetFixedRateUl` | 14681-14753 | UNI_CMD_RA_SET_FIXED_RATE_UL_TRIG |
| `UniCmdSetAutoRate` | 14755-14816 | UNI_CMD_RA_SET_AUTO_RATE |

#### 9.3 UniCmdRATab（13 个成员）

L14818-L14886，按顺序：
0. UNI_CMD_RA_GET_HERA_RELATED_INFO
1. UNI_CMD_RA_SET_MAX_PHY_RATE
2. UNI_CMD_RA_SET_VHT_RATE_FOR_2G
3. UNI_CMD_RA_CFG_MU_INIT_RATE_INTV
4. UNI_CMD_RA_CFG_MU_DIS_SWITCH_SU
5. UNI_CMD_RA_CFG_PTEC_PER_PPDU
6. UNI_CMD_RA_SET_VHT_1024_QAM
7. UNI_CMD_RA_GET_TX_RATE
8. UNI_CMD_RA_HERA_STBC_PRIORITY
9. UNI_CMD_RA_OPTION_CTRL
10. UNI_CMD_RA_SET_FIXED_RATE (结构体包含 V1 扩展)
11. UNI_CMD_RA_SET_FIXED_RATE_UL_TRIG (结构体包含 V1 扩展)
12. UNI_CMD_RA_SET_AUTO_RATE

### 10. Spectrum/PHY ICS

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `UniCmdWifiSpectrumStart` | 15069-15162 | 非静态 | 启动频谱捕获 |
| `UniCmdWifiSpectrumCapStatus` | 15164-15229 | 非静态 | 查询频谱状态 |
| `UniCmdSpectrumGetRawData` | 15231-15294 | 非静态 | 获取原始频谱数据 |
| `UniCmdPhyIcsStart` | 15946-16021 | 非静态 | 启动 PHY ICS |
| `UniCmdPhyIcsEventEnable` | 16023-16104 | 非静态 | 使能 PHY ICS 事件 |
| `UniCmdPhyIcsGetRawData` | 16106-16169 | 非静态 | 获取 PHY ICS 原始数据 |

- 共用 UNI_CMD_ID_SPECTRUM
- 均为简化 4-step

### 11. MURU 系列（UNI_CMD_ID_MURU）

#### 11.1 Set 静态 Handler（30+ 个函数）

| 函数 | 行号 | Tag |
|------|------|-----|
| `UniCmdMuruBsrpCtrl` | 15296-15403 | UNI_CMD_MURU_BSRP_CTRL |
| `UniCmdMuruSetArbOpMode` | 15405-15424 | UNI_CMD_MURU_SET_ARB_OP_MODE |
| `UniCmdMuruSetAlgoDbgCtrl` | 15426-15476 | UNI_CMD_MURU_SET_ALGO_DBG_CTRL |
| `UniCmdMuruSuTxCtrl` | 15478-15506 | UNI_CMD_MURU_SUTX_CTRL |
| `UniCmdMuruSetFixedRate` | 15508-15533 | UNI_CMD_MURU_FIXED_RATE_CTRL |
| `UniCmdMuruSetFixedGroupRate` | 15702-15847 | UNI_CMD_MURU_FIXED_GROUP_RATE_CTRL |
| `UniCmdMuruSetDbgInfo` | 15849-15888 | UNI_CMD_MURU_DBG_INFO |
| `UniCmdMuruSetMdvtInfo` | 15890-15944 | UNI_CMD_MURU_MDVT_INFO |
| `UniCmdMuruSetForceMu` | 16171-16189 | UNI_CMD_MURU_SET_FORCE_MU |
| `UniCmdMuruShowUlRuStatus` | 16191-16206 | UNI_CMD_MURU_GET_UL_RU_STATUS |
| `UniCmdMuruSetDlUlLimits` | 16208-16232 | UNI_CMD_MURU_CFG_DLUL_LIMIT |
| `UniCmdMuruSetDlUlConfig` | 16234-16256 | UNI_CMD_MURU_SET_DLUL_EN |
| `UniCmdMuruSetUlTxTrigger` | 18937-18954 | UNI_CMD_MURU_SET_ULTX_TRIGGER |
| `UniCmdMuruSetUlTxCntReset` | 18956-18973 | UNI_CMD_MURU_SET_ULTX_CNT_RESET |
| `UniCmdMuruSetAggPolicy` | 18975-18995 | UNI_CMD_MURU_SET_AGGPOLICY |
| `UniCmdMuruSetMuTxPktCnt` | 18997-19020 | UNI_CMD_MURU_SET_MU_TX_PKT_CNT |
| `UniCmdMuruSetMuTxPktEn` | 19022-19045 | UNI_CMD_MURU_SET_MU_TX_PKT_EN |
| `UniCmdMuruTestModeTBRXConfig` | 19047-19065 | UNI_CMD_TEST_MODE_TBRX_CONFIG |
| `UniCmdMuruSetBsrpPerTxop` | 19067-19084 | UNI_CMD_MURU_SET_BSRP_PER_TXOP |
| `UniCmdMuruTxcTxStatsEn` | 19086-19104 | UNI_CMD_MURU_SET_TXC_TX_STATS_EN |
| `UniCmdMuruSetDvBlacklistCtrl` | 19106-19124 | UNI_CMD_MURU_SET_DRV_BLACKLIST_CTRL |
| `UniCmdMuruSetQosCfg` | 19126-19144 | UNI_CMD_MURU_SET_QOS_CFG |
| `UniCmdMuruSetStatisticConfig` | 19146-19205 | UNI_CMD_MURU_SET_STATISTIC_CONFIG |
| `UniCmdMuruSetIgnoreNav` | 19207-19225 | UNI_CMD_MURU_SET_IGNORE_NAV |
| `UniCmdMuruCertSendFrameCtrl` | 19227-19246 | UNI_CMD_MURU_CERT_SEND_FRAME_CTRL |
| `UniCmdMuruCertMuEdcaOverRide` | 19248-19265 | UNI_CMD_MURU_SET_CERT_MU_EDCA_OVERRIDE |
| `UniCmdMuruSetMuDlAckPolicy` | 19267-19286 | UNI_CMD_MURU_SET_MUDL_ACK_POLICY |
| `UniCmdMuruSetTrigType` | 19288-19307 | UNI_CMD_MURU_SET_TRIG_TYPE |
| `UniCmdMuruSetTrigVariant` | 19309-19328 | UNI_CMD_MURU_SET_TRIG_VARIANT |
| `UniCmdMuruSet20MDynAlgo` | 19330-19358 | UNI_CMD_MURU_SET_20M_DYN_ALGO |
| `UniCmdMuruProtFrameThr` | 19360-19392 | UNI_CMD_MURU_PROT_FRAME_THR |
| `UniCmdMuruSetTxopOnOff` | 19394-19422 | UNI_CMD_MURU_SET_TXOP_ONOFF |
| `UniCmdMuruSetUlOnOff` | 19424-19464 | UNI_CMD_MURU_UL_ONOFF |
| `UniCmdMuruSetCtsRetry` | 19506-19524 | UNI_CMD_MURU_CTS_RETRY_CTRL |
| `UniCmdMuruSetBfInACQ` | 19526-19543 | UNI_CMD_MURU_SET_BF_IN_AC01 |

#### 11.2 Get 静态 Handler

| 函数 | 行号 | Tag |
|------|------|-----|
| `UniCmdMuruGetGroupTblEntry` | 19886-19903 | UNI_CMD_MURU_GET_GROUP_TBL_ENTRY |
| `UniCmdMuruGetUlTxCnt` | 19905-19932 | UNI_CMD_MURU_GET_ULTX_CNT |
| `UniCmdMuruGetTxcTxStats` | 19934-19961 | UNI_CMD_MURU_GET_TXC_TX_STATS |
| `UniCmdMuruGetFwBlacklistCtrl` | 19963-19981 | UNI_CMD_MURU_GET_FW_BLACKLIST_CTRL |

#### 11.3 主入口函数

| 函数 | 行号 | 说明 |
|------|------|------|
| `UniCmdMuruParameterSet` | 19733-19884 | Set 类型通用发送，标准 6-step |
| `UniCmdMuruParameterGet` | 20021-20184 | Get 类型通用发送，含 rsp 分配 |
| `UniCmdMuruGetRspSize` | 20009-20019 | 计算 get 响应大小 |

#### 11.4 MURU 手动配置辅助函数

| 函数 | 行号 | 说明 |
|------|------|------|
| `uni_hqa_muru_parse_cmd_param_dltx` | 16265-16631 | DL TX 手动配置解析 |
| `uni_hqa_muru_parse_cmd_param_ultx` | 16633-16879 | UL TX 手动配置解析 |
| `uni_muru_parse_cmd_param_muru_manual_config` | 16881-18417 | 通用手动配置解析（30+ 命令字） |
| `uni_hqa_muru_set_dl_tx_muru_config` | 18419-18505 | DL 配置 set 入口 |
| `uni_hqa_muru_set_ul_tx_muru_config` | 18507-18602 | UL 配置 set 入口 |
| `uni_hqa_muru_set_mu_tx_pkt_en` | 18604-18630 | MU TX 包使能 |
| `uni_hqa_muru_set_mu_tx_pkt_cnt` | 18632-18656 | MU TX 包计数 |
| `uni_set_pqs_manual_scs` | 18658-18703 | PQS 手动 SCS 设置 |
| `uni_set_muru_manual_config` | 18705-18832 | MURU 手动配置统一入口 |
| `uni_muru_update_he_cfg` | 18835-18894 | 更新 HE 配置 |
| `UniCmdMuruSetManualConfig` | 18896-18915 | 手动配置 handler |
| `UniCmdPqsSetManualScsConfig` | 18917-18935 | PQS SCS handler |
| `uni_muru_set_drv_black_list_ctrl` | 19466-19504 | 驱动黑名单控制 |

### 12. IDC 共存（`WIFI_MD_COEX_SUPPORT`）

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `UniCmdIdc` | 15536-15615 | 静态 | IDC 通用命令收发 |
| `UniCmdQuerySafeChannel` | 15617-15631 | 非静态 | 查询安全信道 |
| `UniCmdQueryIdcInfo` | 15633-15647 | 非静态 | 查询 IDC 信息 |
| `UniCmdUpdateIdcState` | 15649-15665 | 非静态 | 更新 IDC 状态 |
| `UniCmdSetIdcPwrBackoff` | 15667-15687 | 非静态 | 设置 IDC 功率回退 |

**条件编译**: `#endif` 在 L15689

### 13. PP 包保护（`CFG_SUPPORT_FALCON_PP`）

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `UniCmdPPEnCtrl` | 20187-20206 | 静态 | PP 使能控制 handler |
| `UniCmdPpDscbCtrl` | 20208-20237 | 静态 | DSCB 控制 handler |
| `UniCmdPpMuCtrl` | 20239-20260 | 静态 | MU 控制 handler |
| `UniCmdChangePpCapCtrl` | 20262-20281 | 静态 | 更改 PP 能力 handler |
| `UniCmdPPCapCtrlTab[]` | 20283-20309 | 静态表 | 5 个成员（Reserve + 4 命令） |
| `UniCmdPPCapCtrl` | 20311-20507 | 非静态 | PP 能力控制主入口，标准 6-step |
| `UniCmdPPAlgCtrl` | 20509-20589 | 非静态 | PP 算法控制 |

**条件编译**: `#endif /* CFG_SUPPORT_FALCON_PP */` 在 L20590

### 14. TxBF 波束成形（`TXBF_SUPPORT`）

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `UniCmdETxBfSoundingPeriodicTriggerCtrl` | 20594-20691 | 非静态 | 周期探测触发控制 |
| `UniCmdTxBfTxApplyCtrl` | 20693-20775 | 非静态 | TXBF 应用控制 |
| `UniCmdPfmuMemAlloc` | 20777-20851 | 非静态 | PFMU 内存分配 |
| `UniCmdPfmuMemRelease` | 20853-20925 | 非静态 | PFMU 内存释放 |
| `UniCmdETxBfPfmuProfileTagRead` | 20927-21009 | 非静态 | PFMU profile tag 读 |
| `UniCmdETxBfPfmuProfileTagWrite` | 21011-21098 | 非静态 | PFMU profile tag 写 |
| `UniCmdETxBfPfmuProfileDataRead` | 21100-21186 | 非静态 | PFMU profile 数据读 |
| `UniCmdETxBfPfmuProfileDataWrite` | 21188-21266 | 非静态 | PFMU profile 数据写 |
| `UniCmdPfmuMemAllocMapRead` | 21268-21330 | 非静态 | PFMU 分配映射读 |
| `UniCmdETxBfAidSetting` | 21332-21409 | 非静态 | AID 设置 |
| `UniCmdITxBfPhaseCal` | 21411-21496 | 非静态 | iBF 相位校准 |
| `UniCmdTxBfLnaGain` | 21498-21571 | 非静态 | LNA 增益设置 |
| `UniCmdITxBfPhaseComp` | 21573-21667 | 非静态 | iBF 相位补偿 |
| `UniCmdETxBfPfmuProfileDataWrite20MAll` | 21669-21746 | 非静态 | 20M 全带宽 profile 写 |
| `UniCmdETxBfPfmuProfileDataWrite20MAll_5x5` | 21749-21826 | 非静态 | 5x5 20M profile 写 |
| `UniCmdTxBfApClientCluster` | 21829-21903 | 非静态 | AP-Client 集群设置 |
| `UniCmdTxBfHwEnableStatusUpdate` | 21905-21978 | 非静态 | HW 使能状态更新 |
| `UniCmdTxBfeeHwCtrl` | 21980-22052 | 非静态 | BFee HW 控制 |
| `UniCmd_txbf_config` | 22054-22133 | 非静态 | TxBF 配置 |
| `UniCmdETxBfPfmuFullDimDataWrite` | 22135-22219 | 非静态 | 全维数据写 |
| `UniCmdETxBfPlyInfo` | 22221-22312 | 非静态 | 策略信息命令 |
| `UniCmdHeRaMuMetricInfo` | 22314-22419 | 非静态 | HE RA MU 度量信息 |
| `UniCmdETxBfTxCmd` | 22421-22503 | 非静态 | TxBF TX 命令 |
| `UniCmdETxBfCfgBfPhy` | 22505-22582 | 非静态 | 配置 BF PHY |
| `UniCmdETxBfSndCnt` | 22584-22666 | 非静态 | 探测计数 |
| `UniCmdTxBfModuleEnCtrl` | 22668-22745 | 非静态 | 模块使能控制 |
| `UniCmdETxBfTxSndInfo` | 22747-22848 | 非静态 | TX 探测信息 |
| `UniCmdETxBfFbRptDbgInfo` | 22850-22957 | 非静态 | 反馈报告调试信息 |
| `UniCmdETxBfPseudoTagWrite` | 22959-23048 | 非静态 | 伪标签写 |
| `UniCmdETxBfStaRecRead` | 23050-23122 | 非静态 | STA 记录读 |

**条件编译**: `#endif /* TXBF_SUPPORT */` 在 L23124

### 15. EAP 功能（`WIFI_EAP_FEATURE`）

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `UniCmdEapInitIPICtrl` | 23127-23194 | 非静态 | 初始化 IPI 控制 |
| `UniCmdEapGetIPIValue` | 23196-23263 | 非静态 | 获取 IPI 值 |
| `UniCmdEapSetDataTxPwrOffset` | 23265-23336 | 非静态 | 设置数据 TX 功率偏移 |
| `UniCmdEapSetRaTable` | 23338-23420 | 非静态 | 设置 RA 速率表 |
| `UniCmdEapGetRaTblInfo` | 23422-23495 | 非静态 | 获取 RA 表信息 |

**条件编译**: `#endif` 在 L23496

### 16. TX 功率控制（UNI_CMD_ID_TXPOWER）

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `UniCmdTxPowerSKUCtrl` | 23498-23572 | 非静态 | SKU 功率限制控制 |
| `UniCmdTxPowerPercentCtrl` | 23574-23648 | 非静态 | 功率百分比控制 |
| `UniCmdTxPowerDropCtrl` | 23650-23724 | 非静态 | 功率降低控制 |
| `UniCmdTxBfBackoffCtrl` | 23726-23800 | 非静态 | BF 回退控制 |
| `UniCmdPwrLimitTblUpdate` | 23802-23867 | 非静态 | 功率限制表更新 |
| `UniCmdATEModeCtrl` | 23869-23941 | 非静态 | ATE 模式控制 |
| `UniCmdTxPwrShowInfo` | 23943-24017 | 非静态 | 功率信息显示（Query 类型） |

### 17. TPC（`TPC_SUPPORT`）

| 函数 | 行号 | 说明 |
|------|------|------|
| `UniCmdTpcFeatureCtrl` | 24020-24107 | TPC 特征控制 |

**条件编译**: `#endif` 在 L24107

### 18. HWCFG

| 函数 | 行号 | 说明 |
|------|------|------|
| `UniCmdHwcfgGet` | 24109-24178 | HW 配置读取 |

### 19. ATE 测试（UNI_CMD_ID_TEST_TR_PARAM）

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `UniCmdSetTestTrParam` | 24180-24315 | 非静态 | Set TR 参数 handler（27 个 feature） |
| `UniCmdATESetTestTab[]` | 24317-24467 | 静态表 | 28 个 set feature tab |
| `UniCmdGetTestTrParam` | 24469-24509 | 非静态 | Get TR 参数 handler |
| `UniCmdATEGetTestTab[]` | 24511-24537 | 静态表 | 5 个 get feature tab |
| `UniCmdSetATETest` | 24541-24971 | 非静态 | ATE Set 主入口，标准 6-step 含分片 |
| `UniCmdGetATETest` | 24973-25000+ | 非静态 | ATE Get 主入口 |

---

## 二、调用链分析

### 通用模式

本区域绝大多数函数遵循两种模式：

#### 模式 A：标准 6-step 流程（用于多 TLV + 分片场景）

```
Step 1: Count max buffer size (u4CmdNeedMaxBufSize)
Step 2: Allocate temp buffer (os_alloc_mem)
Step 3: Fill common header (pCmdHeader struct)
Step 4: Traverse TLVs / fill per-TLV data
Step 5: Calculate real size (u4RealUseBufSize)
Step 6: Split + send (fragment loop)
  ├── AndesAllocUniCmdMsg
  ├── SET_CMD_ATTR_*
  ├── AndesInitCmdMsg
  ├── AndesAppendCmdMsg
  └── chip_cmd_tx / AndesSendCmdMsg
error: cleanup + return
```

典型函数：`UniCmdSCS`, `UniCmdMib`, `UniCmdTxCmdDbgCtrl`, `UniCmdGPIO`, `UniCmdPPCapCtrl`, `UniCmdMuruParameterSet`, `UniCmdRAParameterSet`, `UniCmdSetATETest`

#### 模式 B：简化 4-step 流程（单一 TLV，无分片）

```
Step 1: Count
Step 2: Alloc
Step 3: Fill TLV
Step 4: Send (无 fragment loop)
error: cleanup
```

典型函数：`UniCmdSetSnifferMode`, `UniCmdMDVT`, `UniCmdEepromAccessRead/Write`, `UniCmdEfuse*`, `UniCmdWifiSpectrumStart/CapStatus`, `UniCmdPhyIcs*`, 所有 TxBF 函数, EAP 函数, TXPOWER 函数

### Tab 驱动的函数表调用链

```
UniCmdRAParameterSet
  └── PFN_RA_HANDLE (from UniCmdRATab[i])
       ├── UniCmdGetHeraRelatedInfo
       ├── UniCmdHeraSetMaxPhyRate
       ├── UniCmdSetFixedRate
       └── ... (13 handlers)

UniCmdMuruParameterSet
  └── PFN_MURU_HANDLE (from UniCmdSetMuruTab[i])
       ├── UniCmdMuruBsrpCtrl
       ├── UniCmdMuruSuTxCtrl
       └── ... (30+ handlers)
```

### SCS 主函数调用链

```
UniCmdSCS (非静态，外部入口)
  ├── UniCmdCheckInitReady
  ├── for each valid tag:
  │    └── UniCmdSCSTab[i].pfHandler (UniCmdSCSEventSendData / GetGloAddrCtrl / SetPDThrRange / SmartCarrierEnable)
  ├── fragment send loop
  └── chip_cmd_tx
```

### HQA MURU 手动配置链

```
uni_hqa_muru_set_dl_tx_muru_config
  └── uni_hqa_muru_parse_cmd_param_dltx
       ├── comm_cfg / comm_sigb_cfg / comm_toneplan / user 解析
       └── 填充 UNI_MURU_MANUAL_CONFIG_T

uni_hqa_muru_set_ul_tx_muru_config
  └── uni_hqa_muru_parse_cmd_param_ultx
       ├── comm_cfg / comm_ta / ul_trig_cfg / user 解析
       └── 填充 UNI_MURU_MANUAL_CONFIG_T

uni_set_muru_manual_config
  └── uni_muru_parse_cmd_param_muru_manual_config
       ├── 30+ 命令字 (global_comm_*, dl_comm_*, dl_user_*, ul_comm_*, ul_user_*)
       └── 最终调用 UniCmdMuruParameterSet → chip_cmd_tx
```

---

## 三、条件编译快照

| 宏 | 行范围 | 影响的函数 |
|----|--------|-----------|
| `CFG_SUPPORT_FALCON_TXCMD_DBG` | 119XX-12202 | `UniCmdTxCmdDbgCtrl` + 表 |
| `SMART_CARRIER_SENSE_SUPPORT` | 12204-12518 | `UniCmdSCS*` 全部 6 个函数 |
| `WIFI_MODULE_DVT` | 12520-12585 | `UniCmdMDVT` |
| `CONFIG_HW_HAL_OFFLOAD` | 12752-12818 | `UniCmdSetSnifferMode` |
| `WIFI_GPIO_CTRL` | 12820-13040 | `UniCmdGPIO*` 全部 4 个函数 |
| `WIFI_MD_COEX_SUPPORT` | 15535-15689 | `UniCmdIdc*` 全部 5 个函数 |
| `CFG_SUPPORT_FALCON_PP` | 20186-20590 | `UniCmdPP*` 全部 6 个函数 |
| `TXBF_SUPPORT` | 20592-23124 | 全部 30+ TxBF 函数 |
| `WIFI_EAP_FEATURE` | 23126-23496 | `UniCmdEap*` 全部 5 个函数 |
| `TPC_SUPPORT` | 24019-24107 | `UniCmdTpcFeatureCtrl` |
| `CONFIG_ATE` | 多处 | `UniCmdGetATETest` 中影响 rsp handler |
| `CFG_BIG_ENDIAN` | 多处 | 影响 u2Tag/u2Length 的字节序转换 |

---

## 四、return 点模式

- **正常成功**: `return Ret`（`NDIS_STATUS_SUCCESS`）
- **失败跳转**: `goto error` → `os_free_mem(pTempBuf)` → `return Ret`
- **空函数/准空函数**（纯 TLV 填充，不分配内存）:
  - `UniCmdSCSEventSendData`, `UniCmdSCSGetGloAddrCtrl`, `UniCmdSCSEventSetPDThrRange`, `UniCmdSCSSmartCarrierEnable`
  - `UniCmdGPIOEnable`, `UniCmdGPIOSetValue`
  - `UniCmdGetHeraRelatedInfo`, `UniCmdSetHeraStbcPriorityCtrl`, `UniCmdHeraSetUseVhtRateFor2G`
  - 所有 `UniCmdMuruSet*` 静态 handler
  - `UniCmdPPEnCtrl`, `UniCmdPpDscbCtrl`, `UniCmdPpMuCtrl`, `UniCmdChangePpCapCtrl`
  - `UniCmdMuruSetManualConfig`, `UniCmdPqsSetManualScsConfig`
  - `UniCmdSetTestTrParam`, `UniCmdGetTestTrParam`
- **返回 TRUE/FALSE**: `UniCmdMuruParameterSet`, `UniCmdMuruParameterGet` 在成功时返回 `TRUE`，失败返回 `FALSE`

---

## 五、空函数/准空函数清单

这些函数只填充 TLV 结构体（tag, length, data），不分配内存、不发送命令——由调用者统一发送：

1. `UniCmdSCSEventSendData` (L12205)
2. `UniCmdSCSGetGloAddrCtrl` (L12230)
3. `UniCmdSCSEventSetPDThrRange` (L12249)
4. `UniCmdSCSSmartCarrierEnable` (L12272)
5. `UniCmdGPIOEnable` (L12821)
6. `UniCmdGPIOSetValue` (L12837)
7. `UniCmdGetHeraRelatedInfo` (L13775)
8. `UniCmdSetHeraStbcPriorityCtrl` (L13849)
9. `UniCmdHeraSetUseVhtRateFor2G` (L13884)
10. `UniCmdSetHeraVht1024QamSupportCtrl` (L13903)
11. `UniCmdSetHeraMuInitRateIntervalCtrl` (L13922)
12. `UniCmdHeraSetMaxPhyRate` (L13960)
13. `UniCmdSetRAOption` (L13987)
14. `UniCmdHeraGetAllStaStats` (L14260)
15. `UniCmdHeraProtectionPerPpduDis` (L14283)
16. `UniCmdSetHeraMuDisableSwitchSu` (L14339)
17. `UniCmdSetFixedRate` (L14500)
18. `UniCmdSetFixedRateUl` (L14681)
19. `UniCmdSetAutoRate` (L14755)
20. `UniCmdMuruBsrpCtrl` (L15296)
21. `UniCmdMuruSetArbOpMode` (L15405)
22. `UniCmdMuruSetAlgoDbgCtrl` (L15426)
23. `UniCmdMuruSuTxCtrl` (L15478)
24. `UniCmdMuruSetFixedRate` (L15508)
25. `UniCmdMuruSetFixedGroupRate` (L15702)
26. `UniCmdMuruSetDbgInfo` (L15849)
27. `UniCmdMuruSetMdvtInfo` (L15890)
28~64. 所有 UniCmdMuruSet*/Get* 静态 handler + PP handler + ATE handler
65. `UniCmdSetTestTrParam` (L24180)
66. `UniCmdGetTestTrParam` (L24469)

---

## 六、代码缺陷笔记

1. **L12926**: `UniCmdGPIOTab[i]` 误写为 `UniCmdWsysCfgTab[i]`
2. **L20013-20016**: `UniCmdMuruGetRspSize` 中 if 条件始终为真（UNI_CMD_MURU_GET_GROUP_TBL_ENTRY 非零），逻辑错误
3. **L14694**: `cap = hc_get_chip_cap` 重复赋值（L14692 已赋值一次）
4. **L14766**: `UniCmdSetAutoRate` 中 `prRaSetAutoRate.u2WlanIdx` 应加 `->`（缺少指针引用）
