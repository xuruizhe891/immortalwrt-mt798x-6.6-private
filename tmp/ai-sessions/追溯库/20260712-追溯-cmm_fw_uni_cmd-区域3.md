# 追溯分析：`cmm_fw_uni_cmd.c` —— 区域3（L25001-36689）

> 文件末尾：第36689行 `#endif /* WIFI_UNIFIED_COMMAND */`
> 读取范围：L25001 至文件末

---

## 一、函数总表（按出现顺序）

| 行号 | 函数签名 | 类型 | 所属模块 |
|---|---|---|---|
| 25001-25177 | `UniCmdGetATETest`（续区域2） | 全局 | ATE Test（Get模式，含分片发送流程） |
| 25179-25188 | `UniCmdATETest` | 全局 | ATE Test 调度器（Set/Get分发） |
| 25190-25201 | `UniCmdTestmodeRxStatInfo` | 全局 | Testmode RX Stat |
| 25203-25214 | `UniCmdTestmodeRxvCtrl` | 全局 | Testmode RXV Ctrl |
| 25216-25227 | `UniCmdTestmodeRxvRuCtrl` | 全局 | Testmode RXV RU Ctrl |
| 25229-25240 | `UniCmdTestmodeRxStatInfoBand` | 全局 | Testmode RX Stat Band |
| 25242-25253 | `UniCmdTestmodeRxStatInfoPath` | 全局 | Testmode RX Stat Path |
| 25255-25266 | `UniCmdTestmodeRxStatInfoUser` | 全局 | Testmode RX Stat User |
| 25268-25278 | `UniCmdTestmodeRxStatInfoComm` | 全局 | Testmode RX Stat Comm |
| 25280-25292 | `UniCmdTestmodeRxStatUserCtrl` | 全局 | Testmode RX Stat User Ctrl |
| 25294-25305 | `UniCmdTestmodeRxStatGetAll` | 全局 | Testmode RX Stat GetAll |
| 25307-25353 | `UniCmdTestmodeRxStatTab[]` | **表格** | Testmode RX Stat 分发表 |
| 25355-25623 | `UniCmdTestmodeRxStat` | 全局 | Testmode RX Stat 主命令 |
| 25626-25692 | `UniCmdSetSwlnaTestMode` | 全局 | **[SWACI_MECHANISM]** SWLNA TestMode |
| 25694-25762 | `UniCmdSwlnaTimerCtrl` | 全局 | **[SWACI_MECHANISM]** SWLNA Timer Ctrl |
| 25764-25830 | `UniCmdSwlnaEnable` | 全局 | **[SWACI_MECHANISM]** SWLNA Enable |
| 25832-25898 | `UniCmdSetSwlnaThresh` | 全局 | **[SWACI_MECHANISM]** SWLNA Threshold |
| 25900-25972 | `UniCmdSetSwlnaCondition` | 全局 | **[SWACI_MECHANISM]** SWLNA Condition |
| 25974-26050 | `UniCmdSetSwlnaDenseParam` | 全局 | **[SWACI_MECHANISM]** SWLNA Dense Param |
| 26052-26128 | `UniCmdSetSwlnaTable` | 全局 | **[SWACI_MECHANISM]** SWLNA Table |
| 26130-26208 | `UniCmdSetSwaciGain` | 全局 | **[SWACI_MECHANISM]** SWACI Gain Adjust |
| 26210-26281 | `UniCmdSetTestModeRcpi` | 全局 | **[SWACI_MECHANISM]** TestMode RCPI |
| 26284-26360 | `UniCmdMuPwrCtrl` | 全局 | MU Power Ctrl（UNI_CMD_ID_TXPOWER） |
| 26362-26441 | `UniCmdTxPwrDataPktCtrl` | 全局 | TX Power Data Packet Ctrl |
| 26443-26518 | `UniCmdTxPwrMinDataPktCtrl` | 全局 | TX Power Min Data Packet Ctrl |
| 26520-26625 | `UniCmdTxPwrUpCtrl` | 全局 | TX Power Up Table Ctrl（含V2分支） |
| 26628-26706 | `UniCmdSetTxPowerCtrl` | 全局 | TX Power Set Target Power |
| 26708-26785 | `UniCmdGetTxPower` | 全局 | TX Power Get（Query模式） |
| 26787-26867 | `UniCmdSetForceTxPowerCtrl` | 全局 | TX Power Force TX Rate Power Ctrl |
| 26869-26888 | `UniCmdTPCManCtrlHook` | **static** | TPC Manual Mode Handler |
| 26890-26912 | `UniCmdTPCUlAlgoCtrlHook` | **static** | TPC UL Algo Ctrl Handler |
| 26914-26936 | `UniCmdTPCUlTargetRSSIConfigHook` | **static** | TPC UL Target RSSI Config |
| 26938-26960 | `UniCmdTPCUlUPHMinPwrFGConfigHook` | **static** | TPC UL UPH MinPwr FG Config |
| 26962-26984 | `UniCmdTPCDlTxPwrCmdCtrlConfigHook` | **static** | TPC DL TX Power Cmd Ctrl Config |
| 26986-27008 | `UniCmdTPCDlTxPwrConfigHook` | **static** | TPC DL TX Power Config |
| 27010-27032 | `UniCmdTPCDlTxPwrAlphaConfigHook` | **static** | TPC DL TX Power Alpha Config |
| 27034-27052 | `UniCmdTPCManTblInfoHook` | **static** | TPC Man Tbl Info |
| 27054-27075 | `UniCmdTPCManWlanIDCtrlHook` | **static** | TPC WlanID Ctrl |
| 27077-27097 | `UniCmdTPCUlUnitTestConfigHook` | **static** | TPC UL Unit Test Config |
| 27099-27117 | `UniCmdTPCUlUnitTestGoHook` | **static** | TPC UL Unit Test Go |
| 27119-27138 | `UniCmdTPCEnableConfigHook` | **static** | TPC Enable Config |
| 27140-27201 | `UniCmdTPCTab[]` | **表格** | TPC 分发表（12项，映射UNI_CMD_TPC_ALGO_ACTION_NUM） |
| 27203-27439 | `UniCmdTPC` | 全局 | TPC 主命令（核心调度器） |
| 27441-27464 | `UniCmdTPCManCtrl` | 全局 | TPC Manual Ctrl 包装 |
| 27466-27504 | `UniCmdTPCUlAlgoCtrl` | 全局 | TPC UL Algo Ctrl 包装 |
| 27506-27544 | `UniCmdTPCDlAlgoCtrl` | 全局 | TPC DL Algo Ctrl 包装 |
| 27546-27569 | `UniCmdTPCManTblInfo` | 全局 | TPC Man Tbl Info 包装 |
| 27571-27600 | `UniCmdTPCWlanIdCtrl` | 全局 | TPC WlanId Ctrl 包装 |
| 27602-27628 | `UniCmdTPCUlUtVarCfg` | 全局 | TPC UL UnitTest VarCfg 包装 |
| 27630-27652 | `UniCmdTPCUlUtGo` | 全局 | TPC UL UnitTest Go 包装 |
| 27654-27676 | `UniCmdTPCEnableCfg` | 全局 | TPC Enable Cfg 包装 |
| 27678-27887 | `UniCmdMecCtrl` | 全局 | MEC Ctrl（UNI_CMD_ID_MEC） |
| 27890-28058 | `UniCmdCSICtrl` | **[CFG_SUPPORT_CSI]** | CSI Control |
| 28062-28137 | `UniCmdVLANUpdate` | **[VLAN_SUPPORT]** | VLAN Update |
| 28140-28216 | `UniCmdThermalGetTemp` | 全局 | Thermal Get Temperature |
| 28218-28294 | `UniCmdThermalGetAdcTemp` | 全局 | Thermal Get ADC Temp |
| 28296-28372 | `UniCmdThermalManCtrl` | 全局 | Thermal Manual Ctrl |
| 28374-28445 | `UniCmdThermalBasicInfo` | 全局 | Thermal Basic Info |
| 28447-28524 | `UniCmdThermalTaskCtrl` | 全局 | Thermal Task Ctrl |
| 28526-28619 | `UniCmdThermalProtect` | 全局 | Thermal Protect Param Ctrl |
| 28621-28692 | `UniCmdThermalProtectAdmitDutyInfo` | 全局 | Thermal Protect Admit Duty Info |
| 28694-28785 | `UniCmdThermalProtectEnable` | 全局 | Thermal Protect Enable |
| 28787-28869 | `UniCmdThermalProtectDisable` | 全局 | Thermal Protect Disable |
| 28871-28953 | `UniCmdThermalProtectDutyCfg` | 全局 | Thermal Protect Duty Config |
| 28955-29029 | `UniCmdThermalProtectInfo` | 全局 | Thermal Protect Info |
| 29031-29105 | `UniCmdThermalProtectDutyInfo` | 全局 | Thermal Protect Duty Info |
| 29107-29192 | `UniCmdThermalProtectStateAct` | 全局 | Thermal Protect State Act |
| 29198-29275 | `UniCmdSetNoiseFloorMode` | 全局 | Noise Floor（UNI_CMD_ID_NOISE_FLOOR 036） |
| 29278-29360 | `UniCmdSetNoiseFloorControl` | 全局 | Noise Floor Control |
| 29367-29444 | `UniCmdSetCalMode` | 全局 | CAL（UNI_CMD_ID_CAL 04C） |
| 29451-29577 | `uni_cmd_vow_set_sta` | **[CONFIG_AP_SUPPORT]** | VOW STA DRR Ctrl |
| 29580-29605 | `uni_cmd_vow_set_sta_DWRR_max_time` | **[CONFIG_AP_SUPPORT]** | VOW STA DWRR Max Time |
| 29607-29631 | `uni_cmd_vow_set_drr_dbg` | **[CONFIG_AP_SUPPORT]** | VOW DRR Debug |
| 29633-29665 | `uni_cmd_vow_set_group_DWRR_max_time` | **[CONFIG_AP_SUPPORT]** | VOW Group DWRR Max Time |
| 29670-29707 | `UniCmdVowDrrCtrl` | **static** | VOW DRR Ctrl Handler |
| 29709-29868 | `uni_cmd_vow_set_feature_all` | **[CONFIG_AP_SUPPORT]** | VOW Feature Ctrl |
| 29873-29903 | `UniCmdVowFeatureCtrl` | **static** | VOW Feature Ctrl Handler |
| 29905-30178 | `uni_cmd_vow_set_group` | **[CONFIG_AP_SUPPORT]** | VOW BSSGroup Ctrl |
| 30183-30207 | `UniCmdVowBssGroupCtrl` | **static** | VOW BSSGroup Ctrl Handler（TAG 0x02） |
| 30212-30238 | `UniCmdVowBssGroupTokenCtrl` | **static** | VOW BSSGroup Token Ctrl Handler（TAG 0x03） |
| 30243-30270 | `UniCmdVowBssGroupCtrlAllGroup` | **static** | VOW BSSGroup Ctrl All Group Handler（TAG 0x04） |
| 30275-30298 | `UniCmdVowBssGroupBwGroupQuantum` | **static** | VOW BSSGroup BW Group Quantum Handler（TAG 0x05） |
| 30303-30325 | `UniCmdVowBssGroupBwGroupQuantumALL` | **static** | VOW BSSGroup BW Group Quantum All Handler（TAG 0x06） |
| 30327-30355 | `uni_cmd_vow_set_at_estimator` | **[CONFIG_AP_SUPPORT]** | VOW AT Estimator |
| 30360-30382 | `UniCmdVowATProcEstFeature` | **static** | VOW AT Proc Est Feature Handler（TAG 0x07） |
| 30387-30410 | `UniCmdVowATProcEstMonitorPeriod` | **static** | VOW AT Proc Est Monitor Period Handler（TAG 0x08） |
| 30412-30450 | `uni_cmd_vow_set_at_estimator_group` | **[CONFIG_AP_SUPPORT]** | VOW AT Estimator Group |
| 30455-30482 | `UniCmdVowATProcEstGroupRatio` | **static** | VOW AT Proc Est Group Ratio Handler（TAG 0x09） |
| 30487-30510 | `UniCmdVowATProcEstGroupToBandMapping` | **static** | VOW AT Proc Est GroupToBand Mapping Handler（TAG 0x0A） |
| 30512-30609 | `uni_cmd_vow_set_rx_airtime` | **[CONFIG_AP_SUPPORT]** | VOW RX Airtime |
| 30611-30634 | `uni_cmd_vow_set_wmm_selection` | **[CONFIG_AP_SUPPORT]** | VOW WMM Selection |
| 30636-30658 | `uni_cmd_vow_set_mbss2wmm_map` | **[CONFIG_AP_SUPPORT]** | VOW MBSS2WMM Map |
| 30660-30762 | `uni_cmd_vow_set_backoff_time` | **[CONFIG_AP_SUPPORT]** | VOW Backoff Time |
| 30764-30815 | `uni_cmd_vow_get_rx_time_counter` | **[CONFIG_AP_SUPPORT]** | VOW Get RX Time Counter |
| 30820-30843 | `UniCmdVowRxATAirtimeEn` | **static** | VOW RX AT Airtime En Handler（TAG 0x0B） |
| 30848-30870 | `UniCmdVowRxATMibtimeEn` | **static** | VOW RX AT Mibtime En Handler（TAG 0x0C） |
| 30875-30897 | `UniCmdVowRxATEarlyendEn` | **static** | VOW RX AT Earlyend En Handler（TAG 0x0D） |
| 30902-30924 | `UniCmdVowRxAtAirtimeClrEn` | **static** | VOW RX AT Airtime Clr En Handler（TAG 0x0E） |
| 30929-30952 | `UniCmdVowRxAtStaWmmCtrl` | **static** | VOW RX AT STA WMM Ctrl Handler（TAG 0x0F） |
| 30957-30979 | `UniCmdVowRxAtMbssWmmCtrl` | **static** | VOW RX AT MBSS WMM Ctrl Handler（TAG 0x10） |
| 30984-31006 | `UniCmdVowRxAtEdOffset` | **static** | VOW RX AT ED Offset Handler（TAG 0x11） |
| 31011-31033 | `UniCmdVowRxAtSwTimer` | **static** | VOW RX AT SW Timer Handler（TAG 0x12） |
| 31038-31068 | `UniCmdVowRxAtBackoffTimer` | **static** | VOW RX AT Backoff Timer Handler（TAG 0x13） |
| 31073-31095 | `UniCmdVowRxAtReportRxNonwifiTime` | **static** | VOW RX AT Report RX NonWiFi Time（TAG 0x14） |
| 31100-31122 | `UniCmdVowRxAtReportRxObssTime` | **static** | VOW RX AT Report RX OBSS Time（TAG 0x15） |
| 31127-31149 | `UniCmdVowRxAtReportMibObssTime` | **static** | VOW RX AT Report MIB OBSS Time（TAG 0x16） |
| 31154-31177 | `UniCmdVowRxAtReportPerStaRxTime` | **static** | VOW RX AT Report Per STA RX Time（TAG 0x17） |
| 31179-31195 | `UniCmdSetRedEnable` | **[CONFIG_AP_SUPPORT]** | VOW RED Enable（TAG 0x18） |
| 31197-31220 | `UniCmdVowRedEnable` | **static** | VOW RED Enable Handler（TAG 0x18） |
| 31222-31296 | `UniCmdExtEventRedTxReportHandler` | **static** | VOW Ext Event RED TX Report Handler |
| 31301-31325 | `UniCmdVowRedTxRpt` | **static** | VOW RED TX Report Handler（TAG 0x19） |
| 31327-31459 | `UniCmdVowTab[]` | **表格** | VOW 分发表（共 26 项） |
| 31461-31469 | `UniCmdVowExtraAllocDynSizeCheck` | **static** | VOW 动态大小检查 |
| 31472-31641 | `UniCmdVOWUpdate` | 全局 | VOW Update 核心命令 |
| 31645-31955 | `UniCmdLedCtrl` | **[LED_CONTROL_SUPPORT]** | LED Control |
| 31957-32027 | `UniCmdLedGpio` | **[LED_CONTROL_SUPPORT]** | LED GPIO |
| 32030-32045 | `UniCmdTestmodeRFCtrl` | 全局 | Testmode RF Ctrl Handler |
| 32047-32053 | `UniCmdTestCtrlTab[]` | **表格** | Test Ctrl 分发表 |
| 32055-32246 | `UniCmdTestmodeCtrl` | 全局 | Testmode Ctrl 主命令 |
| 32248-32309 | `UniCmdMldRec` | 全局 | MLO MLD Recovery |
| 32311-32370 | `UniCmdMloAgcTx` | 全局 | MLO AGC TX |
| 32372-32431 | `UniCmdMloAgcTrig` | 全局 | MLO AGC Trig |
| 32434-32491 | `UniCmdMloConfigOperation` | **[DOT11_EHT_BE]** | MLO Config Operation |
| 32494-32553 | `UniCmdMloOptionCtrl` | 全局 | MLO Option Ctrl |
| 32560-32659 | `UniCmdSetPreCalSetResult` | **[PRE_CAL_*]** | Pre-Cal Set Result |
| 32669-32720 | `UniCmdPreCfgSetCmdByRaw` | **[PRE_CFG_SUPPORT]** | Pre-Cfg Set Cmd By Raw |
| 32723-32801 | `UniCmdStateGetTxRxPhyRate` | 全局 | State Get TxRx Phy Rate |
| 32803-32880 | `UniCmdStateGetCnInfo` | 全局 | State Get Cn Info |
| 32883-32975 | `UniCmdStateAllRateCntGet` | **[TXRX_STAT_SUPPORT]** | State All Rate Cnt Get |
| 32977-33060 | `UniCmdStateStbcCntGet` | **[TXRX_STAT_SUPPORT]** | State STBC Cnt Get |
| 33062-33145 | `UniCmdStateGiCntGet` | **[TXRX_STAT_SUPPORT]** | State GI Cnt Get |
| 33149-33223 | `UniCmdStateSetTxTdCck` | **[SPECIAL_11B_OBW_FEATURE]** | State Set Tx Td Cck |
| 33226-33308 | `UniCmdStateGetTotalTxCnt` | 全局 | State Get Total Tx Count |
| 33310-33392 | `UniCmdStateGetLastTxRate` | 全局 | State Get Last Tx Rate |
| 33394-33467 | `UniCmdStateGetRxStat` | 全局 | State Get Rx Stat |
| 33469-33553 | `UniCmdPerStaGetMultiRssi` | 全局 | Per-STA Get Multi RSSI |
| 33555-33633 | `UniCmdPerStaGetRssi` | 全局 | Per-STA Get RSSI |
| 33635-33713 | `UniCmdPerStaGetSN` | 全局 | Per-STA Get SN |
| 33715-33796 | `UniCmdPerStaGetRxRate` | 全局 | Per-STA Get RxRate |
| 33798-33905 | `UniCmdMultiStaGetRxRate` | 全局 | Multi-STA Get RxRate |
| 33907-33985 | `UniCmdPerStaGetPER` | 全局 | Per-STA Get PER |
| 33987-34065 | `UniCmdPerStaGetSNR` | 全局 | Per-STA Get SNR |
| 34067-34176 | `UniCmdPerStaGetTxRate` | 全局 | Per-STA Get TxRate |
| 34178-34287 | `UniCmdPerStaGetTxCnt` | 全局 | Per-STA Get Tx Cnt |
| 34289-34391 | `UniCmdPerStaGetPktCnt` | 全局 | Per-STA Get Pkt Cnt |
| 34394-34462 | `UniCmdAllStaInfoGetInfo` | 全局 | All STA Info Get Info |
| 34464-34538 | `UniCmdTrigAssert` | 全局 | Trig Assert/Coredump |
| 34540-34608 | `uni_cmd_rro_rx_path` | 全局 | RRO RX Path |
| 34610-34677 | `uni_cmd_release_rro_setbl` | 全局 | RRO Release Session |
| 34681-34748 | `uni_cmd_rro_bypass_mode` | 全局 | RRO Bypass Mode |
| 34750-34817 | `uni_cmd_rro_tx_free_done_path` | 全局 | RRO TX Free Done Path |
| 34819-34885 | `uni_cmd_rro_flush_timeout` | 全局 | RRO Flush Timeout |
| 34887-34953 | `uni_cmd_rro_rss_map` | 全局 | RRO RSS Map |
| 34955-35020 | `uni_cmd_set_nic_cap_query` | 全局 | NIC Capability Query（UNI_CMD_ID_CHIP_CONFIG） |
| 35022-35096 | `uni_cmd_chip_config_dup_wtbl_range` | 全局 | Chip Config Dup WTBL Range |
| 35098-35236 | `uni_cmd_fr_table_add_for_duptx` | 全局 | FR Table Add for DupTX |
| 35238-35391 | `uni_cmd_fr_table_add` | 全局 | FR Table Add（固定速率条目） |
| 35394-35413 | `UniCmdSetLpi` | 全局 | Set LPI（Channel Ctrl包装） |
| 35415-35479 | `UniCmdRASandBoxCtrl` | **static** | RA SandBox Ctrl Handler |
| 35481-35487 | `UniCmdSandBoxTab[]` | **表格** | SandBox 分发表（1项） |
| 35489-35634 | `UniCmdSandBoxCtrl` | 全局 | SandBox Ctrl 主命令 |
| 35636-35645 | `UniCmdRASandBoxCtrlProc` | 全局 | RA SandBox Ctrl 包装 |
| 35648-35663 | `UniCmdLocGetCapable` | **static** | **[FTM_SUPPORT]** FTM Get Capable |
| 35665-35733 | `LocGetChannelWidth` | **static** | **[FTM_SUPPORT]** Loc Get Channel Width |
| 35735-35816 | `UniCmdLocRangeReqMC` | **static** | **[FTM_SUPPORT]** FTM Range Req MC |
| 35818-35928 | `UniCmdLocRangeReqResp` | **static** | **[FTM_SUPPORT]** FTM Range Req RSP |
| 35930-35951 | `UniCmdLocRspEnable` | **static** | **[FTM_SUPPORT]** FTM RSP Enable |
| 35953-35981 | `UniCmdLocDebug` | **static** | **[FTM_SUPPORT]** FTM Debug |
| 35983-36030 | `UniCmdLocRangeReqMCBurst` | **static** | **[FTM_SUPPORT]** FTM Range Req MC Burst |
| 36032-36062 | `UniCmdLocTOAECal` | **static** | **[FTM_SUPPORT]** FTM TOAE Cal |
| 36064-36100 | `UniCmdLocTab[]` | **表格** | **[FTM_SUPPORT]** FTM 分发表（7项） |
| 36102-36354 | `UniCmdFTM` | **[FTM_SUPPORT]** | FTM 主命令 |
| 36357-36444 | `uni_cmd_epcs_ctrl` | 全局 | EPCS Ctrl |
| 36446-36527 | `UniCmdGetSdo` | 全局 | SDO Get（UNI_CMD_ID_SDO，发往CR4） |
| 36529-36611 | `UniCmdSetSdo` | 全局 | SDO Set（发往CR4） |
| 36613-36687 | `UniCmdSetSdoAutoBA` | 全局 | SDO Auto BA（发往CR4） |

---

## 二、静态函数分发表（Tables）

| 表格名 | 行号 | 条目数 | 用途 |
|---|---|---|---|
| `UniCmdATEGetTestTab` | 前置区域 | 6（TSSI/DPD/THERMO/FREQ/RATE_POWER） | ATE Get Test 分发表 |
| `UniCmdTestmodeRxStatTab` | 25307-25353 | 9 | Testmode RX Stat 分发表 |
| `UniCmdTPCTab` | 27140-27201 | 12 | TPC Algo Action 分发表（UNI_CMD_TPC_ALGO_ACTION_NUM） |
| `UniCmdVowTab` | 31327-31459 | 26 | VOW 分发表（UNI_CMD_VOW_MAX_NUM） |
| `UniCmdTestCtrlTab` | 32047-32053 | 1 | Test Ctrl 分发表（UNI_CMD_RF_TEST_NUM） |
| `UniCmdSandBoxTab` | 35481-35487 | 1 | SandBox 分发表（UNI_CMD_SANDBOX_CMD_MAX_NUM） |
| `UniCmdLocTab` | 36064-36100 | 7 | FTM Location 分发表（UNI_CMD_LOC_TAG_NUM） |

**`UniCmdTPCTab` 的 12 项映射明细：**
- UNI_CMD_TPC_ACT_MANUAL_MODE → `UniCmdTPCManCtrlHook`
- UNI_CMD_TPC_ACT_UL_TX_POWER_CONFIG → `UniCmdTPCUlAlgoCtrlHook`
- UNI_CMD_TPC_ACT_UL_TARGET_RSSI_CONFIG → `UniCmdTPCUlTargetRSSIConfigHook`
- UNI_CMD_TPC_ACT_UL_UPH_MIN_PWR_FG_CONFIG → `UniCmdTPCUlUPHMinPwrFGConfigHook`
- UNI_CMD_TPC_ACT_DL_TX_POWER_CMD_CTRL_CONFIG → `UniCmdTPCDlTxPwrCmdCtrlConfigHook`
- UNI_CMD_TPC_ACT_DL_TX_POWER_CONFIG → `UniCmdTPCDlTxPwrConfigHook`
- UNI_CMD_TPC_ACT_DL_TX_POWER_ALPHA_CONFIG → `UniCmdTPCDlTxPwrAlphaConfigHook`
- UNI_CMD_TPC_ACT_MAN_TBL_INFO → `UniCmdTPCManTblInfoHook`
- UNI_CMD_TPC_ACT_WLANID_CTRL → `UniCmdTPCManWlanIDCtrlHook`
- UNI_CMD_TPC_ACT_UL_UNIT_TEST_CONFIG → `UniCmdTPCUlUnitTestConfigHook`
- UNI_CMD_TPC_ACT_UL_UNIT_TEST_GO → `UniCmdTPCUlUnitTestGoHook`
- UNI_CMD_TPC_ACT_ENABLE_CONFIG → `UniCmdTPCEnableConfigHook`

---

## 三、调用链

```
UniCmdATETest
 ├─ UniCmdSetATETest（如 Set）
 └─ UniCmdGetATETest（如 Get）

UniCmdTPCManCtrl / UniCmdTPCUlAlgoCtrl / UniCmdTPCDlAlgoCtrl / ...
 └─ UniCmdTPC（核心调度器）
      └─ 遍历 UniCmdTPCTab[]，按 TPCTagValid[i] 调用对应 handler

UniCmdVOWUpdate（VOW 核心调度器）
 ├─ UniCmdVowExtraAllocDynSizeCheck（额外动态大小计算）
 └─ 遍历 UniCmdVowTab[]，按 VOWTagValid[i] 调用对应 handler

UniCmdTestmodeCtrl
 └─ 遍历 UniCmdTestCtrlTab[]，按 feature bit 调用对应 handler

UniCmdSandBoxCtrl
 └─ 按 u4EnableFeature 匹配 UniCmdSandBoxTab[]，调用 handler

UniCmdFTM
 └─ 按 u4Action 匹配 UniCmdLocTab[]，调用对应 handler

UniCmdMecCtrl
 └─ 按 MecTagValid[i] 填充不同 TLV

UniCmdMldRec / UniCmdMloAgcTx / UniCmdMloAgcTrig / ...
 └─ 单 TLV 命令，直接构造并发送

UniCmdLedCtrl / UniCmdLedGpio / UniCmdVLANUpdate / UniCmdCSICtrl
 └─ 单 TLV 命令，直接构造并发送

UniCmdSetLpi
 └─ UniCmdBandConfig（包装调用）

统一发送路径：所有函数最终调用 chip_cmd_tx(pAd, msg) 或 AndesSendCmdMsg(pAd, msg)
```

---

## 四、条件编译块

| 条件宏 | 行范围 | 影响函数 |
|---|---|---|
| `#ifdef SWACI_MECHANISM ... #endif` | 25625-26282 | UniCmdSetSwlnaTestMode, UniCmdSwlnaTimerCtrl, UniCmdSwlnaEnable, UniCmdSetSwlnaThresh, UniCmdSetSwlnaCondition, UniCmdSetSwlnaDenseParam, UniCmdSetSwlnaTable, UniCmdSetSwaciGain, UniCmdSetTestModeRcpi |
| `#ifdef CFG_SUPPORT_CSI ... #endif` | 27889-28059 | UniCmdCSICtrl |
| `#ifdef VLAN_SUPPORT ... #endif` | 28061-28138 | UniCmdVLANUpdate |
| `#ifdef CONFIG_AP_SUPPORT ... #endif` | 29446-31642 | ~50个 VOW 相关函数 |
| `#ifdef LED_CONTROL_SUPPORT ... #endif` | 31644-32028 | UniCmdLedCtrl, UniCmdLedGpio |
| `#ifdef DOT11_EHT_BE ... #endif` | 32433-32492 | UniCmdMloConfigOperation |
| `#if defined(PRE_CAL_MT7915_SUPPORT) \|\| ... #endif` | 32555-32660 | UniCmdSetPreCalSetResult |
| `#ifdef PRE_CFG_SUPPORT ... #endif` | 32668-32721 | UniCmdPreCfgSetCmdByRaw |
| `#ifdef TXRX_STAT_SUPPORT ... #endif` | 32882-33146 | UniCmdStateAllRateCntGet, UniCmdStateStbcCntGet, UniCmdStateGiCntGet |
| `#ifdef SPECIAL_11B_OBW_FEATURE ... #endif` | 33148-33224 | UniCmdStateSetTxTdCck |
| `#ifdef FTM_SUPPORT ... #endif` | 35647-36355 | UniCmdLocGetCapable, LocGetChannelWidth, UniCmdLocRangeReqMC, UniCmdLocRangeReqResp, UniCmdLocRspEnable, UniCmdLocDebug, UniCmdLocRangeReqMCBurst, UniCmdLocTOAECal, UniCmdFTM |

---

## 五、return 点模式

所有函数的 return 模式高度统一，分以下两类：

### 模式 A：带 goto cleanup 的标准模式（占 >90%）

```c
INT32 Ret = NDIS_STATUS_SUCCESS;
// ... allocate temp buf ...
os_alloc_mem(pAd, (UCHAR **)&pTempBuf, u4CmdNeedMaxBufSize);
if (!pTempBuf) {
    Ret = NDIS_STATUS_RESOURCES;
    goto error;
}
// ... main logic ...
error:
    if (pTempBuf)
        os_free_mem(pTempBuf);
    MTWF_DBG(...);
    return Ret;
```

### 模式 B：直接分配 msg、无 tmp buf 的简化模式

用于 CSI、VLAN、LED、MLO、SDO 等较短命令。无分片处理。

```c
msg = AndesAllocUniCmdMsg(pAd, u4CmdNeedMaxBufSize);
if (!msg) {
    ret = NDIS_STATUS_RESOURCES;
    goto error;
}
// ... setup ...
error:
    MTWF_DBG(...);
    return ret;
```

---

## 六、空函数 / 最小函数

以下函数功能极简，仅有 TLV 填充 + 固定 return NDIS_STATUS_SUCCESS：

| 函数 | 行号 | 行数 | 说明 |
|---|---|---|---|
| `UniCmdTestmodeRxStatInfo` | 25190-25201 | 11行 | 填 TLV + return |
| `UniCmdTestmodeRxvCtrl` | 25203-25214 | 11行 | 同上 |
| `UniCmdTestmodeRxvRuCtrl` | 25216-25227 | 11行 | 同上 |
| `UniCmdTestmodeRxStatInfoBand` | 25229-25240 | 11行 | 同上 |
| `UniCmdTestmodeRxStatInfoPath` | 25242-25253 | 11行 | 同上 |
| `UniCmdTestmodeRxStatInfoUser` | 25255-25266 | 11行 | 同上 |
| `UniCmdTestmodeRxStatInfoComm` | 25268-25278 | 10行 | 同上（无成员赋值） |
| `UniCmdTestmodeRxStatUserCtrl` | 25280-25292 | 12行 | 同上 + 两字段赋值 |
| `UniCmdTestmodeRxStatGetAll` | 25294-25305 | 11行 | 同上 |
| `UniCmdTestmodeRFCtrl` | 32030-32045 | 15行 | 同上 + memcpy |
| `UniCmdLocGetCapable` | 35648-35663 | 15行 | static，填 TLV |

---

## 七、命令 ID（UNI_CMD_ID_*）汇总

本区域涉及的 UNI 命令 ID：

| 命令 ID | 用途 | 主要函数 |
|---|---|---|
| UNI_CMD_ID_TEST_TR_PARAM | ATE Test/TR Param | UniCmdSetATETest/GetATETest |
| UNI_CMD_ID_TESTMODE_RX_STAT | Testmode RX Stat | UniCmdTestmodeRxStat |
| UNI_CMD_ID_SWACI_CTRL | SW LNA SWACI Ctrl | 9个 SWACI 函数 |
| UNI_CMD_ID_TXPOWER | TX Power 系列 | MuPwrCtrl, TxPwrDataPktCtrl, TxPwrUpCtrl, SetTxPowerCtrl, GetTxPower, SetForceTxPowerCtrl |
| UNI_CMD_ID_TPC | TPC（Transmit Power Control） | UniCmdTPC |
| UNI_CMD_ID_MEC | MEC（MAC Efficiency Ctrl） | UniCmdMecCtrl |
| UNI_CMD_ID_CSI | CSI（Channel State Info） | UniCmdCSICtrl |
| UNI_CMD_ID_VLAN_CFG | VLAN 配置 | UniCmdVLANUpdate |
| UNI_CMD_ID_THERMAL | Thermal 传感器 | 12个 Thermal 函数 |
| UNI_CMD_ID_NOISE_FLOOR | Noise Floor 管理 | UniCmdSetNoiseFloorMode/Ctrl |
| UNI_CMD_ID_CAL | Calibration 模式设置 | UniCmdSetCalMode |
| UNI_CMD_ID_VOW | VOW（Voice over WiFi） | UniCmdVOWUpdate |
| UNI_CMD_ID_LED | LED 控制 | UniCmdLedCtrl/Gpio |
| UNI_CMD_ID_TESTMODE_CTRL | Testmode Ctrl | UniCmdTestmodeCtrl |
| UNI_CMD_ID_MLO | MLO 多链路操作 | ~5个 MLO 函数 |
| UNI_CMD_ID_HANDLE_PRECAL_RESULT | Pre-Cal 结果处理 | UniCmdSetPreCalSetResult |
| UNI_CMD_ID_STATE | State/统计查询 | ~10个 State 函数 |
| UNI_CMD_ID_PER_STA_INFO | Per-STA 信息查询 | ~11个 Per-STA 函数 |
| UNI_CMD_ID_ALL_STA_INFO | All STA 信息查询 | UniCmdAllStaInfoGetInfo |
| UNI_CMD_ID_TRIG_ASSERT | Trigger Assert/Coredump | UniCmdTrigAssert |
| UNI_CMD_ID_RRO | RRO（Reorder/Retry Offload） | ~6个 RRO 函数 |
| UNI_CMD_ID_CHIP_CONFIG | Chip Config（NIC Cap/FR Table） | uni_cmd_set_nic_cap_query, uni_cmd_chip_config_dup_wtbl_range |
| UNI_CMD_ID_FR_TABLE | FR Table 管理 | uni_cmd_fr_table_add_for_duptx, uni_cmd_fr_table_add |
| UNI_CMD_ID_SANDBOX_CTRL | RA SandBox Ctrl | UniCmdSandBoxCtrl |
| UNI_CMD_ID_LOCATION | FTM Location | UniCmdFTM |
| UNI_CMD_ID_EPCS | EPCS Ctrl | uni_cmd_epcs_ctrl |
| UNI_CMD_ID_SDO | SDO（SDIO/PCIe 调试） | UniCmdGetSdo/SetSdo/SetSdoAutoBA |

---

## 八、分片（Fragment）逻辑

区域 3 中有分片处理的函数均使用通用模式，关键区别：

| 函数 | 分片阈值 | MCU目标 | 使用场景 |
|---|---|---|---|
| UniCmdGetATETest | UNI_CMD_MAX_INBAND_CMD_LEN | HOST2N9 | Get ATE Test（大响应） |
| UniCmdTestmodeRxStat | UNI_CMD_MAX_INBAND_CMD_LEN | HOST2N9 | Testmode Rx Stat |
| UniCmdTPC | cap->u4MaxInBandCmdLen | HOST2N9 | TPC 命令（动态阈值） |
| UniCmdMecCtrl | cap->u4MaxInBandCmdLen | HOST2N9 | MEC 命令 |
| UniCmdVOWUpdate | cap->u4MaxInBandCmdLen | 可配置(McuDest) | VOW 命令 |
| UniCmdSandBoxCtrl | cap->u4MaxInBandCmdLen | HOST2N9 | SandBox |
| UniCmdFTM | cap->u4MaxInBandCmdLen | HOST2N9 | FTM |
| uni_cmd_fr_table_add_for_duptx | cap->u4MaxInBandCmdLen | HOST2N9 | FR Table |

**分片模式细节**：
- 最后一个分片（bLastFrag）使用 `*_AND_WAIT_RETRY_RSP` 标志 + 响应 handler
- 中间分片使用 `*_AND_RETRY` 标志 + 无 handler
- 序列号（seq）在所有分片中保持一致

---

## 九、CFG_BIG_ENDIAN 条件

几乎所有 TLV 填充分支都包含 `#ifdef CFG_BIG_ENDIAN` 保护：
- `u2Tag` 和 `u2Length` 调用 `cpu2le16()` 转换
- `u4` 字段调用 `cpu2le32()` 转换
- 少数函数在大端条件下也转换 payload 长度字段

例外（无大端保护）：`UniCmdTPCManCtrlHook` 等 TPC handler 中包含了该保护，但 `UniCmdMecCtrl` 使用 `os_move_mem` 直接拷贝无需转换。区域3较新的函数（如 RRO、EPCS）也含大端保护。

---

## 十、发送路径差异

| 发送调用 | 使用分布 | 区别 |
|---|---|---|
| `chip_cmd_tx(pAd, msg)` | 多数新函数（TPC, MEC, VOW, State, PerSta, FTM, RRO, SDO等） | 直接调用 chip 层 |
| `AndesSendCmdMsg(pAd, msg)` | ATE, Testmode Rx Stat, Testmode Ctrl | 通过 Andes 中间层 |

`UniCmdVOWUpdate` 特殊：在发送前调用 `call_fw_cmd_notifieriers(WO_CMD_DEV_INFO, pAd, msg->net_pkt)`，然后调用 `chip_cmd_tx`。

---

## 十一、关键设计模式

1. **二级分派模式**：主命令（如 `UniCmdTPC`/`UniCmdVOWUpdate`）遍历分发表，按 TagValid 或 Feature bit 调用对应的 static handler 填充 TLV
2. **Temp Buffer 模式**：大多数长命令先用 `os_alloc_mem` 分配临时缓冲区，填完 TLV 后再构造 `cmd_msg`，支持分片
3. **Direct Append 模式**：短命令（CSI/VLAN/LED/MLO/SDO）直接分配 `cmd_msg`，用 `AndesAppendCmdMsg` 追加内容
4. **Wrapper 模式**：`UniCmdTPCManCtrl` 等包装函数填充参数结构体后调用核心调度器
5. **静态 Handler 模式**：分发表中的 handler 均为 `static`，只在文件内可见
