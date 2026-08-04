# cmm_fw_uni_cmd.c 完整文件扫描报告

**文件路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/cmm_fw_uni_cmd.c`  
**总行数**: 36689 行  
**外围编译条件**: 全文包裹在 `#ifdef WIFI_UNIFIED_COMMAND` / `#endif` 中（第 17 行 / 第 36689 行）  
**包含头文件**: `rt_config.h`, `hdev/hdev.h`, `bss_mngr.h`, `epcs_cmm.h`（第 18–21 行）

---

## 1. 文件结构分段

按条件编译块与功能区域划分如下：

| 分段 | 行号范围 | 主要内容 |
|------|---------|---------|
| 文件头注释 + include | 1–21 | 版权信息、模块名 `cmm_fw_uni_cmd.c`、4 个头文件 |
| **DevInfo 设备信息** | 23–258 | `UniCmdDevInfoUpdate` —— 设备活跃状态更新到 MCU |
| **BssInfo 基础信息** | 260–462 | `UniCmdBssInfoBasic/Rate/Sec/TxCmd` 等 TLV 填充函数 |
| **BssInfo RA (RACTRL_FW_OFFLOAD)** | 464–503 | 含 `#ifdef RACTRL_FW_OFFLOAD_SUPPORT` |
| **BssInfo RLM** | 506–555 | 射频/信道参数 |
| **BssInfo Protect** | 557–575 | 保护模式 |
| **BssInfo BSS Color (DOT11_HE_AX)** | 577–623 | HE BSS Color + HE Basic |
| **BssInfo 11v MBSSID (DOT11V_MBSSID_SUPPORT)** | 626–687 | 多BSSID |
| **BssInfo Beacon Content (CONFIG_AP_SUPPORT)** | 689–753 | Beacon 内容卸载 |
| **BssInfo Beacon CSA (CONFIG_AP_SUPPORT)** | 755–800 | CSA IE |
| **BssInfo Beacon MloCSA (DOT11_EHT_BE)** | 802–840 | MLO CSA |
| **BssInfo Beacon BCC (DOT11_HE_AX)** | 842–873 | BCC IE |
| **BssInfo Beacon MBSSID (DOT11V_MBSSID)** | 875–1009 | 11v MBSSID + MLT |
| **BssInfo Beacon BTWT (DOT11_HE_AX + WIFI_TWT)** | 1012–1053 | bTWT IE |
| **BssInfo Beacon CritUpd/Reconfig/At2lm (DOT11_EHT_BE)** | 1055–1222 | 关键更新、重配置 ML、AT2LM |
| **BssInfo Beacon Offload WrapAll** | 1224–1313 | `UniCmdBssInfoBcnOffloadWrapAll` —— 所有 Beacon TLV 的汇总发送 |
| **BssInfo Beacon Protection (BCN_PROTECTION)** | 1315–1382 | BIGTK 保护 |
| **BssInfo MLD** | 1385–1435 | MLD 信息 |
| **BssInfo Tab 定义** | 1437–1529 | `UniCmdBssInfoTab[]` 表 |
| **BssInfo ExtraAlloc 动态大小** | 1531–1566 | 动态大小计算 |
| **BssInfo Update 主入口** | 1568–1841 | `UniCmdBssInfoUpdate` —— 组装并发送 BSS Info 命令 |
| **BssInfo Power Save** | 1843–1920 | `MtUniCmdPmStateCtrl` —— 电源管理状态控制 |
| **BssInfo IFS Time** | 1922–1999 | `MtUniCmdSlotTimeSet` —— IFS 时间设置 |
| **BssInfo Frame Offload** | 2001–2109 | `MtUniCmdFrameOffloadSet` —— UPR/FILS 帧卸载 |
| **BssInfo MLD Link Op (DOT11_EHT_BE)** | 2111–2226 | `MtUniCmdMldLinkOp` —— MLO 链路操作 |
| **MLD AT2LM Req (DOT11_EHT_BE)** | 2228–2324 | `UniCmdMldAt2lmReq` |
| **MLD Reconfig Timer (DOT11_EHT_BE)** | 2326–2415 | `UniCmdMldReconfigTmr` |
| **MLD Reconfig Remove Link (DOT11_EHT_BE)** | 2417–2497 | `UniCmdMldReconfigRmLinkReq` |
| **Peer MLD NT2LM (DOT11_EHT_BE)** | 2499–2591 | `UniCmdPeerMldNt2lmReq` |
| **StaRec Basic** | 2594–2716 | `UniCmdStaRecBasic` —— 站点记录基本信息 |
| **StaRec Basic BMC** | 2718–2779 | `UniCmdStaRecBasicBmc` —— 广播/组播站点记录 |
| **MLO RCPI 计算 (DOT11_EHT_BE)** | 2781–2923 | `MloRcpiCalculate` |
| **StaRec RA** | 2925–2970 | `UniCmdStaRecRA` —— 速率自适应 |
| **StaRec RA Update** | 2972–3003 | `UniCmdStaRecRAUpdate` |
| **StaRec HT Basic** | 3005–3043 | `UniCmdStaRecHTBasic` |
| **StaRec VHT Basic** | 3045–3098 | `UniCmdStaRecVHTBasic` |
| **StaRec WTBL** | 3100–3168 | `UniCmdStaRecWTBL` + `UniCmdStaRecBMCWTBL` |
| **StaRec HE Info** | 3170–3263 | `UniCmdStaRecHEInfo` |
| **StaRec HW AMSDU** | 3265–3301 | `UniCmdStaRecHwAmsdu` |
| **StaRec Install Key** | 3303–3336 | `UniCmdStaRecInstallKeyFeature` |
| **StaRec BF (TXBF_SUPPORT)** | 3338–3360 | `UniCmdStaRecUpdateBf` |
| **StaRec AP PS** | 3362–3416 | `UniCmdStaRecUpdateApPs` |
| **StaRec MU-RU** | 3418–3547 | `UniCmdStaRecUpdateMuruInfo` |
| **StaRec BFEE (TXBF_SUPPORT)** | 3549–3580 | `UniCmdStaRecUpdateBfee` |
| **StaRec 6G Cap** | 3582–3611 | `UniCmdStaRecUpdate6GCap` |
| **StaRec HE Basic** | 3613–3716 | `StaRecHeBasicCapAdjust` + `UniCmdStaRecHeBasic` |
| **StaRec WTBL Header Trans** | 3718–3949 | `UniCmdStaRecWTBLHeaderTrans` + `UniCmdStaRecHdrTrans` |
| **StaRec MLR (MLR_SUPPORT)** | 3951–4056 | `UniCmdStaRecMlrInfo` + `UniCmdStaRecForceMlrState` |
| **StaRec A4 Info** | 4058–4079 | `UniCmdStaRecA4Info` |
| **StaRec RCA1** | 4081–4100 | `UniCmdStaRecRCA1` |
| **StaRec MLD Setup (DOT11_EHT_BE)** | 4102–4344 | `UniCmdStaRecMldSetup` + `UniCmdStaRecEhtMld` |
| **StaRec EHT Basic (DOT11_EHT_BE)** | 4346–4448 | `UniCmdStaRecEhtBasic` + `UniCmdStaRecMldTeardown` |
| **StaRec TX Proc** | 4450–4562 | `UniCmdStaRecUpdateTxProc` |
| **StaRec Tab 定义** | 4564–4756 | `UniCmdStaRecTab[]` 表 |
| **StaRec ExtraAlloc 动态大小** | 4758–4806 | `UniCmdStaRecExtraAllocDynSizeCheck` |
| **临时宏定义** | 4808–4816 | `WLAN_STATUS_SUCCESS`/`NOT_ACCEPTED`/`STAREC_RETRY` 兜底定义 |
| **StaRec ReSync Delete** | 4818–4998 | `UniCmdStaRecUpdate_ReSyncDelete` |
| **StaRec Update 主入口** | 5000–5205 | `UniCmdStaRecUpdate` —— 组装并发送 StaRec 命令 |
| **StaRec BA Update** | 5207–5306 | `UniCmdStaRecBaUpdate` |
| **StaRec AAD OM (HTC_DECRYPT_IOT)** | 5308–5387 | `UniCmdStaRecAADOmUpdate` |
| **StaRec PSM** | 5389–5471 | `UniCmdStaRecPsmUpdate` |
| **WTBL Update** | 5473–5520 | `UniCmdWtblUpdate` |
| **StaRec Sec PN Info** | 5521–5695 | `UniCmdSetRecSecPnInfo` |
| **StaRec EML Op (DOT11_EHT_BE)** | 5697–5815 | `UniCmdStaRecEmlOp` |
| **StaRec TX Cap (DOT11_EHT_BE)** | 5817–5904 | `UniCmdStaRecTxCapUpdate` |
| **StaRec TX Pwr** | 5906–5989 | `UniCmdStaRecTxPwrUpdate` |
| **StaRec SN Set** | 5991–6079 | `UniCmdStaSNSet` |
| **StaRec Dual CTS** | 6080–6163 | `UniCmdStaRecDualCTSUpdate` |
| **EDCA Set (UNI_CMD_ID_EDCA_SET)** | 6165–6388 | `UniCmdEDCAAcSet` + `MtUniCmdEdcaParameterSet` |
| **Channel Switch (UNI_CMD_ID_CHAN_SWITCH)** | 6390–6641 | `UniCmdChannelSwitch` |
| **Set Tx/Rx Path** | 6643–6832 | `UniCmdSetTxRxPath` |
| **Band Config (UNI_CMD_ID_BAND_CONFIG)** | 6834–7621 | 大量 `UniCmdBandCfg*` 函数 + `UniCmdBandCfgTab[]` + `UniCmdBandConfig` |
| **Band Config 快捷入口** | 7623–7969 | `UniCmdRadioOnOff`, `UniCmdRxvCtrl`, `UniCmdSetEDCCA*`, `UniCmdACKCTSTimeout*`, `UniCmdUpdateRTSThreshold` 等 |
| **WSYS Config (UNI_CMD_ID_WSYS_CONFIG)** | 7971–8476 | `UniCmdFwLogCtrl`, `UniCmdFwDbgCtrl`, `UniCmdFwLogUICtrl`, `UniCmdFwBasicConfig`, `UniCmdHostReportTxLatencyConfig`, `UniCmdFwLogBufferCtrl`, `UniCmdCertCfgCtrl`, `UniCmdFwTimeSync`, `UniCmdFwDup11vMbssBcn` + Tab + `UniCmdWsysConfig` |
| **Access Reg (UNI_CMD_ID_ACCESS_REG)** | 8478–? | 寄存器访问相关 |
| **TWT (DOT11_HE_AX + WIFI_TWT)** | ~9000–10291 | `UniCmdTwt*` 一系列 TWT 命令函数（含 bTWT AGRT、MgmtFrameOffload 等） |
| **MUAR (UNI_CMD_ID_REPT_MUAR/NORM_MUAR)** | 10294–10471 | `UniCmdMuarConfigSet` |
| **ECC (UNI_CMD_ID_ECC_OPER)** | 10473–? | `UniCmdCalculateECC` |
| **RA (UNI_CMD_ID_RA)** | ~12000–15034 | 大量 `UniCmd*` RA 相关函数：HeraDbgCtrl、SupportRateTable、FixRateUpdate、GetAllStaStats、ProtectionPerPpduDis、MuDisableSwitchSu、GetMuRaInfo、SetFixedRate、SetAutoRate 等 + `UniCmdRATab` + `UniCmdRAParameterSet` |
| **Spectrum (UNI_CMD_ID_SPECTRUM)** | 15069–15294 | 频谱分析相关函数 |
| **MU-RU (UNI_CMD_ID_MURU)** | 15296–? | `UniCmdMuru*` 系列函数 + MU-RU 手动配置解析 |
| **SandBox (UNI_CMD_ID_SANDBOX_CTRL)** | ~35300–35645 | 沙盒调试控制 |
| **FTM (FTM_SUPPORT)** | 35647–36355 | 定位/FTM 功能 |
| **EPCS (UNI_CMD_ID_EPCS)** | 36357–36444 | `uni_cmd_epcs_ctrl` |
| **SDO (UNI_CMD_ID_SDO)** | 36446–36687 | `UniCmdGetSdo`, `UniCmdSetSdo`, `UniCmdSetSdoAutoBA` |
| **文件尾** | 36689 | `#endif /* WIFI_UNIFIED_COMMAND */` |

---

## 2. 函数总表

以下列出每个函数名、行号、static 属性和功能简述。

### 2.1 辅助/工具类函数

| 函数名 | 行号 | static | 功能 |
|--------|------|--------|------|
| `UniCmdCheckInitReady` | 23 | ——(非static) | 检查 MCU 是否初始化完成（HWIFI_SUPPORT 时返回 TRUE） |
| `uni_cmd_wdev_band_by_ad` | 37 | 非static | 获取 `pAd` 对应 band 的 wifi_dev |
| `AndesAllocUniCmdMsg` | 54 | 非static | 分配统一命令消息（调用 `hif_mcu_alloc_msg`） |
| `UniCmdStaRecExtraAllocDynSizeCheck` | 4758 | 非static | 计算 StaRec 命令的动态额外大小 |
| `UniCmdBssInfoExtraAllocDynSizeCheck` | 1531 | static | 计算 BssInfo 命令的动态额外大小 |
| `StaRecHeBasicCapAdjust` | 3613 | static | 调整 HE Basic 能力（LDPC/STBC/SMPS） |
| `MloRcpiCalculate` | 2782 | static | MLO 场景的 RCPI 跨链路计算 |
| `link2band` | 4108 | static | 将协议 link_id 转换为硬件 band_id |
| `LocGetChannelWidth` | 35876 | static | FTM 中从 preamble 获取信道宽度 |

### 2.2 UniCmdDevInfo 系列

| 函数名 | 行号 | static | 功能 |
|--------|------|--------|------|
| `UniCmdDevInfoActive` | 59 | static | 填充 DevInfo Active TLV |
| `UniCmdDevInfoUpdate` | 87 | 非static | 组装并发送 DevInfo 命令 |

### 2.3 UniCmdBssInfo 系列

| 函数名 | 行号 | static | 功能 |
|--------|------|--------|------|
| `UniCmdBssInfoBasic` | 260 | static | 填充 BSS 基本信息 TLV |
| `UniCmdBssInfoRate` | 310 | static | 填充 BSS 速率信息 TLV |
| `UniCmdBssInfoSec` | 367 | static | 填充 BSS 安全信息 TLV |
| `UniCmdBssInfoTxCmd` | 390 | static | 填充 BSS TxCMD 模式 TLV |
| `UniCmdBssInfoBasicWrapAll` | 430 | static | 封装 Basic+Rate+Sec+TxCmd |
| `UniCmdBssInfoRA` | 465 | static | 填充 BSS RA TLV（RACTRL_FW_OFFLOAD） |
| `UniCmdBssInfoRLM` | 506 | static | 填充 BSS RLM TLV |
| `UniCmdBssInfoProtect` | 557 | static | 填充 BSS Protect TLV |
| `UniCmdBssInfoBSSColor` | 578 | static | 填充 BSS Color TLV（DOT11_HE_AX) |
| `UniCmdBssInfoHEBasic` | 597 | static | 填充 HE Basic TLV（DOT11_HE_AX) |
| `UniCmdBssInfo11vMBSSID` | 627 | static | 填充 11v MBSSID TLV（DOT11V_MBSSID） |
| `UniCmdBssInfoBcnContent` | 690 | static | 填充 Beacon 内容 TLV（CONFIG_AP_SUPPORT） |
| `UniCmdBssInfoBcnCSA` | 755 | static | 填充 Beacon CSA TLV |
| `UniCmdBssInfoBcnMloCSA` | 803 | static | 填充 MLO CSA TLV（DOT11_EHT_BE） |
| `UniCmdBssInfoBcnBCC` | 843 | static | 填充 BCC TLV（DOT11_HE_AX） |
| `UniCmdBssInfoBcnMBSSID` | 876 | static | 填充 MBSSID TLV（DOT11V_MBSSID） |
| `UniCmdBssInfoBcnMLT` | 946 | static | 填充 MLT TLV（DOT11V_MBSSID） |
| `UniCmdBssInfoBcnOffloadBTWT` | 1014 | static | 填充 bTWT TLV（DOT11_HE_AX + WIFI_TWT） |
| `UniCmdBssInfoBcnCritUpd` | 1057 | static | 填充关键更新 TLV（DOT11_EHT_BE） |
| `UniCmdBssInfoBcnReconfigTmr` | 1123 | static | 填充重配置 ML Timer TLV（DOT11_EHT_BE） |
| `UniCmdBssInfoBcnAt2lm` | 1189 | static | 填充 AT2LM IE TLV（DOT11_EHT_BE） |
| `UniCmdBssInfoBcnOffloadWrapAll` | 1224 | static | 封装所有 Beacon 相关 TLV 并发送 |
| `UniCmdBssInfoBcnProt` | 1316 | static | 填充 Beacon Protection TLV（BCN_PROTECTION） |
| `UniCmdBssInfoMld` | 1385 | static | 填充 MLD 信息 TLV |
| `UniCmdBssInfoUpdate` | 1568 | 非static | **BssInfo 命令主入口**：遍历 Tab 表组包并发送 |

### 2.4 BssInfo 快捷命令

| 函数名 | 行号 | static | 功能 |
|--------|------|--------|------|
| `MtUniCmdPmStateCtrl` | 1846 | 非static | 电源管理状态控制（Tag 0x15） |
| `MtUniCmdSlotTimeSet` | 1925 | 非static | IFS 时间设置（Tag 0x17） |
| `MtUniCmdFrameOffloadSet` | 2004 | 非static | 帧卸载设置（UPR/FILS，Tag 0x19） |
| `MtUniCmdMldLinkOp` | 2116 | 非static | MLD Link 操作（Add/Delete，Tag 0x24，DOT11_EHT_BE） |

### 2.5 MLD 系列命令

| 函数名 | 行号 | static | 功能 |
|--------|------|--------|------|
| `UniCmdMldAt2lmReq` | 2234 | 非static | AT2LM 资源请求（Tag 0x02） |
| `UniCmdMldReconfigTmr` | 2331 | 非static | 重配置 ML AP Removal Timer（Tag 0x03） |
| `UniCmdMldReconfigRmLinkReq` | 2423 | 非static | 重配置移除 Link 请求（Tag 0x04） |
| `UniCmdPeerMldNt2lmReq` | 2507 | 非static | Peer MLD NT2LM 请求（Tag 0x00） |

### 2.6 UniCmdStaRec TLV Handler 系列（所有 static）

| 函数名 | 行号 | 功能 |
|--------|------|------|
| `UniCmdStaRecBasic` | 2598 | 填充 StaRec Basic TLV |
| `UniCmdStaRecBasicBmc` | 2718 | 填充 BMC StaRec Basic TLV |
| `UniCmdStaRecRA` | 2929 | 填充 RA TLV（RACTRL_FW_OFFLOAD） |
| `UniCmdStaRecRAUpdate` | 2976 | 填充 RA Update TLV |
| `UniCmdStaRecHTBasic` | 3009 | 填充 HT Basic TLV |
| `UniCmdStaRecVHTBasic` | 3049 | 填充 VHT Basic TLV |
| `UniCmdStaRecWTBL` | 3103 | 填充 AAD_OM + HDRT TLV |
| `UniCmdStaRecBMCWTBL` | 3148 | 填充 BMC HDRT TLV |
| `UniCmdStaRecHEInfo` | 3174 | 填充 HE Info TLV（旧版） |
| `UniCmdStaRecHwAmsdu` | 3269 | 填充 HW AMSDU TLV |
| `UniCmdStaRecInstallKeyFeature` | 3309 | 填充 Install Key TLV |
| `UniCmdStaRecUpdateBf` | 3343 | 填充 BF TLV（TXBF_SUPPORT） |
| `UniCmdStaRecUpdateApPs` | 3366 | 填充 AP PS TLV |
| `UniCmdStaRecUpdateMuruInfo` | 3422 | 填充 MU-RU TLV（非static） |
| `UniCmdStaRecUpdateBfee` | 3554 | 填充 BFEE TLV（TXBF_SUPPORT） |
| `UniCmdStaRecUpdate6GCap` | 3585 | 填充 6G Cap TLV |
| `UniCmdStaRecHeBasic` | 3663 | 填充 HE Basic TLV（新版） |
| `UniCmdStaRecHdrTrans` | 3857 | 填充 HDR Trans TLV |
| `UniCmdStaRecMlrInfo` | 3952 | 填充 MLR Info TLV（MLR_SUPPORT） |
| `UniCmdStaRecA4Info` | 4058 | 填充 A4 Info TLV |
| `UniCmdStaRecRCA1` | 4081 | 填充 RCA1 TLV |
| `UniCmdStaRecMldSetup` | 4140 | 填充 MLD Setup TLV（DOT11_EHT_BE，非static） |
| `UniCmdStaRecEhtMld` | 4258 | 填充 EHT MLD TLV（DOT11_EHT_BE，非static） |
| `UniCmdStaRecEhtBasic` | 4349 | 填充 EHT Basic TLV（DOT11_EHT_BE） |
| `UniCmdStaRecMldTeardown` | 4423 | 填充 MLD Teardown TLV（DOT11_EHT_BE） |
| `UniCmdStaRecUpdateTxProc` | 4450 | 填充 TX Proc TLV |

### 2.7 StaRec 主入口 / 外部调用入口

| 函数名 | 行号 | static | 功能 |
|--------|------|--------|------|
| `UniCmdStaRecUpdate_ReSyncDelete` | 4818 | 非static | StaRec 重同步删除流程 |
| `UniCmdStaRecUpdate` | 5000 | 非static | **StaRec 命令主入口** |
| `UniCmdStaRecBaUpdate` | 5208 | 非static | BA 会话更新命令 |
| `UniCmdStaRecAADOmUpdate` | 5310 | 非static | AAD OM 更新（HTC_DECRYPT_IOT） |
| `UniCmdStaRecPsmUpdate` | 5390 | 非static | PSM 更新 |
| `UniCmdWtblUpdate` | 5473 | 非static | WTBL 更新 |
| `UniCmdSetRecSecPnInfo` | 5521 | 非static | 安全 PN 信息设置 |
| `UniCmdStaRecEmlOp` | 5699 | 非static | EML 操作（DOT11_EHT_BE） |
| `UniCmdStaRecTxCapUpdate` | 5818 | 非static | TX Cap 更新（DOT11_EHT_BE） |
| `UniCmdStaRecTxPwrUpdate` | 5906 | 非static | TX Power 更新 |
| `UniCmdStaSNSet` | 5991 | 非static | STA SN 设置 |
| `UniCmdStaRecDualCTSUpdate` | 6080 | 非static | Dual CTS 更新 |
| `UniCmdStaRecWTBLHeaderTrans` | 3718 | 非static | WTBL Header Trans 设置（外部入口） |
| `UniCmdStaRecForceMlrState` | 3976 | 非static | 强制 MLR 状态（MLR_SUPPORT） |

### 2.8 EDCA 系列

| 函数名 | 行号 | static | 功能 |
|--------|------|--------|------|
| `UniCmdEDCAAcSet` | 6168 | static | AC 参数 TLV 填充 |
| `MtUniCmdEdcaParameterSet` | 6224 | 非static | EDCA 命令主入口 |

### 2.9 Channel Switch 系列

| 函数名 | 行号 | static | 功能 |
|--------|------|--------|------|
| `UniCmdChannelSwitch` | 6390 | 非static | 信道切换命令 |
| `UniCmdSetTxRxPath` | 6643 | 非static | Tx/Rx 路径设置 |

### 2.10 Band Config 系列

| 函数名 | 行号 | static | 功能 |
|--------|------|--------|------|
| `UniCmdBandCfgRadioOnOff` | 6834 | static | Radio On/Off TLV |
| `UniCmdBandCfgRXVCtrl` | 6854 | static | RXV 控制 TLV |
| `UniCmdBandCfgSetRxFilter` | 6875 | static | 设置 RX Filter TLV |
| `UniCmdBandCfgDropCtrlFrame` | 6895 | static | 丢弃控制帧 TLV |
| `UniCmdBandCfgAGGACLimit` | 6917 | static | AGG AC 限制 TLV |
| `UniCmdBandCfgEDCCAEnable` | 6939 | static | EDCCA 使能 TLV |
| `UniCmdBandCfgEDCCAThreshold` | 6960 | static | EDCCA 阈值 TLV |
| `UniCmdBandCfgRTSSigEn` | 6983 | static | RTS 信号使能 TLV |
| `UniCmdBandCfgSchDetDis` | 7003 | static | 调度检测禁用 TLV |
| `UniCmdBandCfgRTS0PktThreshold` | 7024 | static | RTS0 包阈值 TLV |
| `UniCmdBandCfgAckCtsTimeout` | 7047 | static | Ack/CTS 超时 TLV |
| `UniCmdBandCfgRtsThreshold` | 7068 | static | RTS 阈值 TLV |
| `UniCmdBandCfgMacEnableCtrl` | 7089 | static | MAC 使能控制 TLV |
| `UniCmdBandCfgLpiCtrl` | 7109 | static | LPI 控制 TLV |
| `UniCmdBandCfgRxAckToHost` | 7129 | static | Rx Ack to Host TLV |
| `UniCmdBandCfgBarRetryLimit` | 7149 | static | BAR 重试限制 TLV |
| `UniCmdBandCfgStaPauseDump` | 7169 | static | STA Pause Dump TLV |
| `UniCmdBandConfig` | 7281 | 非static | Band Config 主入口（遍历 Tab 表） |
| `UniCmdRadioOnOff` | 7626 | 非static | Radio On/Off 快捷入口 |
| `UniCmdRxvCtrl` | 7650 | 非static | RXV 控制快捷入口 |
| `UniCmdSetEDCCAThreshold` | 7685 | 非static | 设置 EDCCA 阈值 |
| `UniCmdGetEDCCAThreshold` | 7715 | 非static | 查询 EDCCA 阈值 |
| `UniCmdSetEDCCAEnable` | 7738 | 非static | 设置 EDCCA 使能 |
| `UniCmdGetEDCCAEnable` | 7761 | 非static | 查询 EDCCA 使能 |
| `UniCmdACKCTSTimeoutRead` | 7784 | 非static | 读 ACK/CTS 超时（ACK_CTS_TIMEOUT_SUPPORT） |
| `UniCmdUpdateRTSThreshold` | 7811 | 非static | 更新 RTS 阈值 |
| `UniCmdConfigSetRtsSignalEn` | 7836 | 非static | 设置 RTS Signal 使能 |
| `UniCmdConfigSetSchDetDis` | 7855 | 非static | 设置调度检测禁用 |
| `UniCmdSetRTS0PktThresholdCfg` | 7875 | 非static | 设置 RTS0 包阈值 |
| `UniCmdSetMacTxRx` | 7894 | 非static | 设置 MAC Tx/Rx 使能 |
| `UniCmdSetRxAckToHost` | 7913 | 非static | 设置 Rx Ack to Host |
| `UniCmdSetBarRetry` | 7932 | 非static | 设置 BAR 重试限制 |
| `UniCmdGetStaPause` | 7950 | 非static | 查询 STA Pause |

### 2.11 WSYS Config 系列

| 函数名 | 行号 | static | 功能 |
|--------|------|--------|------|
| `UniCmdFwLogCtrl` | 7971 | static | FW Log 控制 TLV |
| `UniCmdFwDbgCtrl` | 7992 | static | FW Debug 控制 TLV |
| `UniCmdFwLogUICtrl` | 8013 | static | FW Log UI 控制 TLV |
| `UniCmdFwBasicConfig` | 8034 | static | FW 基本配置 TLV |
| `UniCmdHostReportTxLatencyConfig` | 8056 | static | Host Report TX Latency TLV |
| `UniCmdFwLogBufferCtrl` | 8076 | static | FW Log Buffer 控制 TLV |
| `UniCmdCertCfgCtrl` | 8096 | static | 认证配置 TLV |
| `UniCmdFwTimeSync` | 8116 | static | FW 时间同步 TLV |
| `UniCmdFwDup11vMbssBcn` | 8140 | static | 11v MBSS Beacon 复制 TLV |
| `UniCmdWsysConfig` | 8218 | 非static | WSYS Config 主入口 |

### 2.12 Access Reg 系列

| 函数名 | 行号 | static | 功能 |
|--------|------|--------|------|
| `UniCmdAccessRegBasic` | 8478 | static | 寄存器访问基本 TLV |
| `UniCmdAccessRfRegBasic` | 8498 | static | RF 寄存器访问 TLV |
| 以及其他 Access Reg 相关函数 |

### 2.13 TWT 系列（DOT11_HE_AX + WIFI_TWT）

| 函数名 | 行号 | static | 功能 |
|--------|------|--------|------|
| `UniCmdTwt*` 多个函数 | ~9000–10291 | 非static/static | TWT 设置/更新/广播 TWT 聚合/管理帧卸载 |
| `UniCmdTwtAgrtMgmt` | 10037 | 非static | TWT AGRT 管理 |
| `UniCmdTwtMgmtFrameOffload` | 10186 | 非static | TWT 管理帧卸载 |

### 2.14 MUAR 系列

| 函数名 | 行号 | static | 功能 |
|--------|------|--------|------|
| `UniCmdMuarConfigSet` | 10298 | 非static | MUAR 配置 |

### 2.15 ECC 系列

| 函数名 | 行号 | static | 功能 |
|--------|------|--------|------|
| `UniCmdCalculateECC` | 10487 | 非static | ECC 计算（ECDH） |

### 2.16 RA 系列（UNI_CMD_ID_RA）

大量函数，包括：

| 函数名 | 行号 | static | 功能 |
|--------|------|--------|------|
| `UniCmdHeraDbgCtrl` | 14019 | 非static | RA Hera 调试控制 |
| `UniCmdHeraSupportRateTable` | 14094 | 非static | RA 支持速率表控制 |
| `UniCmdRAFixRateUpdateWoSta` | 14180 | 非static | 无 STA 的固定速率更新 |
| `UniCmdHeraGetAllStaStats` | 14260 | static | 获取所有 STA 统计 |
| `UniCmdHeraProtectionPerPpduDis` | 14283 | static | 每 PPDU 保护禁用 |
| `UniCmdSetHeraMuDisableSwitchSu` | 14339 | static | MU 禁用切换到 SU |
| `UniCmdGetMuRaInfo` | 14376 | 非static | 获取 MU-RA 信息 |
| `UniCmdSetFixedRate` | 14500 | static | 设置固定速率 |
| `UniCmdSetFixedRateUl` | 14681 | static | 设置 UL 固定速率 |
| `UniCmdSetAutoRate` | 14755 | static | 设置自动速率 |
| `UniCmdRAParameterSet` | 14888 | 非static | RA 参数设置主入口 |
| `UniCmdRAFixedRateProc` | 15036 | 非static | RA 固定速率处理入口 |
| `UniCmdRAFixedRateUlProc` | 15047 | 非static | RA UL 固定速率处理入口 |
| `UniCmdRAAutoRateProc` | 15058 | 非static | RA 自动速率处理入口 |

### 2.17 Spectrum 系列

| 函数名 | 行号 | static | 功能 |
|--------|------|--------|------|
| `UniCmdWifiSpectrumStart` | 15069 | 非static | 频谱分析启动 |
| `UniCmdWifiSpectrumCapStatus` | 15164 | 非static | 频谱捕获状态查询 |
| `UniCmdSpectrumGetRawData` | 15231 | 非static | 获取频谱原始数据 |
| `UniCmdPhyIcsEventEnable` | 16023 | 非static | PHY ICS 事件使能 |
| `UniCmdPhyIcsGetRawData` | 16106 | 非static | 获取 PHY ICS 原始数据 |

### 2.18 MU-RU 系列

| 函数名 | 行号 | static | 功能 |
|--------|------|--------|------|
| `UniCmdMuruBsrpCtrl` | 15296 | static | BSRP 控制 |
| `UniCmdMuruSetArbOpMode` | 15405 | static | 设置仲裁操作模式 |
| `UniCmdMuruSetAlgoDbgCtrl` | 15426 | static | 算法调试控制 |
| `UniCmdMuruSuTxCtrl` | 15478 | static | SU Tx 控制 |
| `UniCmdMuruSetForceMu` | 16171 | static | 强制 MU |
| `UniCmdMuruShowUlRuStatus` | 16191 | static | 显示 UL RU 状态 |
| `UniCmdMuruSetDlUlLimits` | 16208 | static | 设置 DL/UL 限制 |
| `UniCmdMuruSetDlUlConfig` | 16234 | static | 设置 DL/UL 配置 |
| `uni_hqa_muru_parse_cmd_param_dltx` | 16265 | 非static | MU-RU 手动配置参数解析（DL Tx） |

### 2.19 SandBox 系列

| 函数名 | 行号 | static | 功能 |
|--------|------|--------|------|
| `UniCmdSandBoxCtrl` | ~35400 | 非static | 沙盒控制主入口 |
| `UniCmdRASandBoxCtrlProc` | 35636 | 非static | RA 沙盒控制处理 |

### 2.20 FTM/Location 系列（FTM_SUPPORT）

| 函数名 | 行号 | static | 功能 |
|--------|------|--------|------|
| `UniCmdLocGetCapable` | 35648 | static | 获取 FTM 能力 |
| `UniCmdLocRangeReqMC` | 35946 | static | FTM 范围请求（多客户端） |
| `UniCmdLocRangeReqResp` | 35949 | static | FTM 范围请求（响应端） |
| `UniCmdLocRspEnable` | 35930 | static | FTM 响应使能 |
| `UniCmdLocDebug` | 35953 | static | FTM 调试 |
| `UniCmdLocRangeReqMCBurst` | 35983 | static | FTM MC Burst 请求 |
| `UniCmdLocTOAECal` | 36032 | static | TOAE 校准配置 |
| `UniCmdFTM` | 36102 | 非static | FTM 命令主入口 |

### 2.21 EPCS / SDO / RRO / Chip Config 系列

| 函数名 | 行号 | static | 功能 |
|--------|------|--------|------|
| `uni_cmd_epcs_ctrl` | 36357 | 非static | EPCS 控制（节能） |
| `UniCmdGetSdo` | 36446 | 非static | SDO 查询 |
| `UniCmdSetSdo` | 36529 | 非static | SDO 设置 |
| `UniCmdSetSdoAutoBA` | 36613 | 非static | SDO 自动 BA 设置 |
| `uni_cmd_rro_set_bypass_mode` | ~34650 | 非static | RRO 旁路模式设置 |
| `uni_cmd_rro_tx_free_done_path` | 34750 | 非static | RRO Tx Free Done 路径设置 |
| `uni_cmd_rro_flush_timeout` | 34819 | 非static | RRO Flush 超时设置 |
| `uni_cmd_rro_rss_map` | 34887 | 非static | RRO RSS Map 设置 |
| `uni_cmd_set_nic_cap_query` | 34955 | 非static | NIC 能力查询 |
| `uni_cmd_chip_config_dup_wtbl_range` | 35022 | 非static | 芯片配置 Duplicate WTBL Range |
| `uni_cmd_fr_table_add_for_duptx` | 35098 | 非static | FR 表添加用于 Duplicate TX |

### 2.22 Tab 表定义

| 表名 | 行号 | 元素数 |
|------|------|--------|
| `UniCmdDevInfoTab` | 79–85 | 1 |
| `UniCmdBssInfoTab` | 1437–1529 | 8+（数项条件编译） |
| `UniCmdStaRecTab` | 4564–4756 | ~25+（数项条件编译） |
| `UniCmdEDCATab` | 6216–6222 | 1 |
| `UniCmdBandCfgTab` | 7188–7279 | ~18 |
| `UniCmdWsysCfgTab` | 8165–8216 | 10 |
| `UniCmdRATab` | 14818–14886 | 13 |
| `UniCmdSCSTab` | 12292–12313 | 4 |
| `UniCmdLocTab` | 36064–36100 | 7 |
| `UniCmdTxCmdDbgTab` | ~11900–12005 | ~25（CFG_SUPPORT_FALCON_TXCMD_DBG） |

---

## 3. 命令处理函数清单

以下为以 `UniCmd_` / `MtCmd_` / `fw_uni_cmd_` / `uni_cmd_` 开头的命令发送入口函数（即从驱动其他模块调用的公开接口）：

| 函数名 | 行号 | 对应 UNI_CMD_ID |
|--------|------|-----------------|
| `UniCmdDevInfoUpdate` | 87 | `UNI_CMD_ID_DEVINFO` (0x01) |
| `UniCmdBssInfoUpdate` | 1568 | `UNI_CMD_ID_BSSINFO` (0x02) |
| `MtUniCmdPmStateCtrl` | 1846 | `UNI_CMD_ID_BSSINFO` |
| `MtUniCmdSlotTimeSet` | 1925 | `UNI_CMD_ID_BSSINFO` |
| `MtUniCmdFrameOffloadSet` | 2004 | `UNI_CMD_ID_BSSINFO` |
| `MtUniCmdMldLinkOp` | 2116 | `UNI_CMD_ID_BSSINFO` |
| `UniCmdMldAt2lmReq` | 2234 | `UNI_CMD_ID_MLD` |
| `UniCmdMldReconfigTmr` | 2331 | `UNI_CMD_ID_MLD` |
| `UniCmdMldReconfigRmLinkReq` | 2423 | `UNI_CMD_ID_MLD` |
| `UniCmdPeerMldNt2lmReq` | 2507 | `UNI_CMD_ID_PEER_MLD` |
| `UniCmdStaRecUpdate` | 5000 | `UNI_CMD_ID_STAREC_INFO` (0x03) |
| `UniCmdStaRecUpdate_ReSyncDelete` | 4818 | `UNI_CMD_ID_STAREC_INFO` |
| `UniCmdStaRecBaUpdate` | 5208 | `UNI_CMD_ID_STAREC_INFO` |
| `UniCmdStaRecAADOmUpdate` | 5310 | `UNI_CMD_ID_STAREC_INFO` |
| `UniCmdStaRecPsmUpdate` | 5390 | `UNI_CMD_ID_STAREC_INFO` |
| `UniCmdStaRecEmlOp` | 5699 | `UNI_CMD_ID_STAREC_INFO` |
| `UniCmdStaRecTxCapUpdate` | 5818 | `UNI_CMD_ID_STAREC_INFO` |
| `UniCmdStaRecTxPwrUpdate` | 5906 | `UNI_CMD_ID_STAREC_INFO` |
| `UniCmdStaRecDualCTSUpdate` | 6080 | `UNI_CMD_ID_STAREC_INFO` |
| `UniCmdStaRecWTBLHeaderTrans` | 3718 | `UNI_CMD_ID_STAREC_INFO` |
| `UniCmdStaRecForceMlrState` | 3976 | `UNI_CMD_ID_STAREC_INFO` |
| `UniCmdStaSNSet` | 5991 | `UNI_CMD_ID_PER_STA_INFO` |
| `UniCmdWtblUpdate` | 5473 | `UNI_CMD_ID_STAREC_INFO` |
| `UniCmdSetRecSecPnInfo` | 5521 | `UNI_CMD_ID_STAREC_INFO` |
| `MtUniCmdEdcaParameterSet` | 6224 | `UNI_CMD_ID_EDCA_SET` (0x04) |
| `UniCmdChannelSwitch` | 6390 | `UNI_CMD_ID_CHAN_SWITCH` (0x05) |
| `UniCmdSetTxRxPath` | 6643 | `UNI_CMD_ID_CHAN_SWITCH` |
| `UniCmdBandConfig` | 7281 | `UNI_CMD_ID_BAND_CONFIG` (0x06) |
| `UniCmdRadioOnOff` | 7626 | `UNI_CMD_ID_BAND_CONFIG` 的快捷入口 |
| `UniCmdRxvCtrl` | 7650 | `UNI_CMD_ID_BAND_CONFIG` 的快捷入口 |
| `UniCmdSetEDCCAThreshold` | 7685 | `UNI_CMD_ID_BAND_CONFIG` 的快捷入口 |
| `UniCmdGetEDCCAThreshold` | 7715 | `UNI_CMD_ID_BAND_CONFIG` 的快捷入口（查询） |
| `UniCmdSetEDCCAEnable` | 7738 | `UNI_CMD_ID_BAND_CONFIG` 的快捷入口 |
| `UniCmdGetEDCCAEnable` | 7761 | `UNI_CMD_ID_BAND_CONFIG` 的快捷入口（查询） |
| `UniCmdACKCTSTimeoutRead` | 7784 | `UNI_CMD_ID_BAND_CONFIG` 的快捷入口（查询） |
| `UniCmdUpdateRTSThreshold` | 7811 | `UNI_CMD_ID_BAND_CONFIG` 的快捷入口 |
| `UniCmdConfigSetRtsSignalEn` | 7836 | `UNI_CMD_ID_BAND_CONFIG` 的快捷入口 |
| `UniCmdConfigSetSchDetDis` | 7855 | `UNI_CMD_ID_BAND_CONFIG` 的快捷入口 |
| `UniCmdSetRTS0PktThresholdCfg` | 7875 | `UNI_CMD_ID_BAND_CONFIG` 的快捷入口 |
| `UniCmdSetMacTxRx` | 7894 | `UNI_CMD_ID_BAND_CONFIG` 的快捷入口 |
| `UniCmdSetRxAckToHost` | 7913 | `UNI_CMD_ID_BAND_CONFIG` 的快捷入口 |
| `UniCmdSetBarRetry` | 7932 | `UNI_CMD_ID_BAND_CONFIG` 的快捷入口 |
| `UniCmdGetStaPause` | 7950 | `UNI_CMD_ID_BAND_CONFIG` 的快捷入口（查询） |
| `UniCmdWsysConfig` | 8218 | `UNI_CMD_ID_WSYS_CONFIG` (0x07) |
| `UniCmdCalculateECC` | 10487 | `UNI_CMD_ID_ECC_OPER` (0x18) |
| `UniCmdMuarConfigSet` | 10298 | `UNI_CMD_ID_REPT_MUAR` / `UNI_CMD_ID_NORM_MUAR` |
| `UniCmdRAParameterSet` | 14888 | `UNI_CMD_ID_RA` |
| `UniCmdRAFixedRateProc` | 15036 | `UNI_CMD_ID_RA` 快捷入口 |
| `UniCmdRAFixedRateUlProc` | 15047 | `UNI_CMD_ID_RA` 快捷入口 |
| `UniCmdRAAutoRateProc` | 15058 | `UNI_CMD_ID_RA` 快捷入口 |
| `UniCmdWifiSpectrumStart` | 15069 | `UNI_CMD_ID_SPECTRUM` |
| `UniCmdWifiSpectrumCapStatus` | 15164 | `UNI_CMD_ID_SPECTRUM`（查询） |
| `UniCmdSpectrumGetRawData` | 15231 | `UNI_CMD_ID_SPECTRUM` |
| `UniCmdPhyIcsEventEnable` | 16023 | `UNI_CMD_ID_SPECTRUM` |
| `UniCmdPhyIcsGetRawData` | 16106 | `UNI_CMD_ID_SPECTRUM` |
| `UniCmdSCS` | 12315 | `UNI_CMD_ID_SCS` |
| `UniCmdSandBoxCtrl` | ~35400 | `UNI_CMD_ID_SANDBOX_CTRL` |
| `UniCmdRASandBoxCtrlProc` | 35636 | `UNI_CMD_ID_SANDBOX_CTRL` 快捷入口 |
| `UniCmdFTM` | 36102 | `UNI_CMD_ID_LOCATION` |
| `uni_cmd_epcs_ctrl` | 36357 | `UNI_CMD_ID_EPCS` |
| `UniCmdGetSdo` | 36446 | `UNI_CMD_ID_SDO`（查询） |
| `UniCmdSetSdo` | 36529 | `UNI_CMD_ID_SDO` |
| `UniCmdSetSdoAutoBA` | 36613 | `UNI_CMD_ID_SDO` |
| `uni_cmd_rro_set_bypass_mode` | ~34650 | `UNI_CMD_ID_RRO` |
| `uni_cmd_rro_tx_free_done_path` | 34750 | `UNI_CMD_ID_RRO` |
| `uni_cmd_rro_flush_timeout` | 34819 | `UNI_CMD_ID_RRO` |
| `uni_cmd_rro_rss_map` | 34887 | `UNI_CMD_ID_RRO` |
| `uni_cmd_set_nic_cap_query` | 34955 | `UNI_CMD_ID_CHIP_CONFIG`（查询） |
| `uni_cmd_chip_config_dup_wtbl_range` | 35022 | `UNI_CMD_ID_CHIP_CONFIG` |
| `uni_cmd_fr_table_add_for_duptx` | 35098 | `UNI_CMD_ID_RRO` |

> 注：所有命令最终均通过 `AndesAllocUniCmdMsg` + `SET_CMD_ATTR_TYPE` + `chip_cmd_tx`（或 `AndesSendCmdMsg` 或 `call_fw_cmd_notifieriers`）发送给 MCU（CR4/N9 等）。

---

## 4. 条件编译宏清单

| 宏名 | 出现行号范围（示例） | 说明 |
|------|---------------------|------|
| `WIFI_UNIFIED_COMMAND` | 17, 36689 | **全文最外层**，整个文件在此宏内 |
| `HWIFI_SUPPORT` | 25–34 | 是否启用 HWIFI 层 |
| `CFG_BIG_ENDIAN` | 多处 | 大端字节序转换 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | 464, 534, 1447, 2935, 2982, 等 | 速率控制固件卸载 |
| `DOT11_HE_AX` | 577, 723, 842, 1012, 1248, 1300, 1464, 1501, 等 | 802.11ax HE 支持 |
| `DOT11V_MBSSID_SUPPORT` | 626, 875, 1256, 1476, 等 | 802.11v 多 BSSID |
| `CONFIG_AP_SUPPORT` | 632, 689, 1248, 1256, 1483, 等 | AP 模式支持 |
| `DOT11_EHT_BE` | 469, 490, 767, 783, 802, 1055, 1112, 1189, 1240, 1264, 1398, 1488, 1551, 2111, 2159, 2592, 2781, 2942, 4104, 4240, 4448, 4710, 4777, 5697, 5817, 5904, 6457, 6493, 6721, 6750, 等 | 802.11be EHT 支持 |
| `DOT11_N_SUPPORT` | 483 | 802.11n HT 支持 |
| `CONFIG_RA_PHY_RATE_SUPPORT` | 313, 336 | RA PHY 速率支持 |
| `TXRX_STAT_SUPPORT` | 349 | Tx/Rx 统计 |
| `WIFI_TWT_SUPPORT` | 1013, 1301, 1502, 10291 | TWT 支持 |
| `BCN_PROTECTION_SUPPORT` | 1315, 1516 | Beacon 保护（BIGTK） |
| `SOFT_BIP_GMAC` | 1345 | 软件 BIP GMAC |
| `CONFIG_STA_SUPPORT` | 2607, 2656, 2686, 2726, 2747, 3812, 3907, 4469, 4531, 等 | STA 模式支持 |
| `SW_CONNECT_SUPPORT` | 2627, 2670 | 软件连接 |
| `TXBF_SUPPORT` | 3342, 3553, 4643, 4666 | Tx 波束成形 |
| `MLR_SUPPORT` | 3951, 4747 | MLR（多链路收） |
| `HTC_DECRYPT_IOT` | 5308 | HTC 解密 IOT |
| `VLAN_SUPPORT` | 4468, 4484 | VLAN 支持 |
| `MAP_R2` | 4492 | MAP R2 规范 |
| `APCLI_AS_WDS_STA_SUPPORT` | 4468, 4505 | AP Client as WDS STA |
| `MBSS_AS_WDS_AP_SUPPORT` | 4468, 4505 | MBSS as WDS AP |
| `WHNAT_SUPPORT` | 4513 | WED/NAT 硬件卸载 |
| `CONFIG_CSO_SUPPORT` | 4458, 4523 | 校验和卸载 |
| `MWDS` | 3797, 3822, 3870, 3912 | 4地址 WDS |
| `CONFIG_MAP_SUPPORT` | 3800, 3825, 3872, 3914 | MAP 协议 |
| `CFG_SUPPORT_FALCON_TXCMD_DBG` | 11862, 12202 | Falcon TxCMD 调试 |
| `SMART_CARRIER_SENSE_SUPPORT` | 12204 | 智能载波侦听 (SCS) |
| `FTM_SUPPORT` | 35647, 36355 | FTM（精确时间测量/定位） |
| `SINGLE_SKU_V2` | 6408, 6595 | 单 SKU Tx 功率 V2 |
| `CONFIG_ATE` | 6412, 6503, 6715, 6764 | ATE 测试模式 |
| `ANTENNA_CONTROL_SUPPORT` | 6464 | 天线控制 |
| `MT_DFS_SUPPORT` | 6533, 6786 | DFS 支持 |
| `DFS_ADJ_BW_ZERO_WAIT` | 6546, 6802 | DFS 邻频 BW Zero Wait |
| `NEW_SET_RX_STREAM` | 6627 | 新 RX Stream 设置 |
| `BACKGROUND_SCAN_SUPPORT` | 6631 | 后台扫描 |
| `ACK_CTS_TIMEOUT_SUPPORT` | 7783 | Ack/CTS 超时支持 |
| `CONFIG_6G_SUPPORT` | 14514, 15044 | 6GHz 支持 |
| `CONFIG_6G_AFC_SUPPORT` | 14515, 15045 | 6G AFC 支持 |
| `COMPOS_TESTMODE_WIN` | 6522, 6775 | 测试模式（Windows） |
| `WMM_ACM_SUPPORT` | 1462 (注释中) | WMM ACM |
| `CONFIG_WLAN_SERVICE` | 395, 413, 16273 | WLAN 服务 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | 多处 | 速率控制卸载到 FW |

---

## 5. 跨模块引用

以下为从 `hdev`, `chip`, `hif`, `MAC`, `hwifi`, `wlan_config` 等模块调用的外部函数（按模块分类）：

### 5.1 hdev/hc 层（`hdev/hdev.h`）

| 外部函数 | 用途 |
|----------|------|
| `hc_get_chip_cap()` | 获取 chip cap 指针 |
| `hc_get_chip_ops()` | 获取 chip ops 指针 |
| `hc_get_txcmd_mode()` | 获取 TxCMD 模式 |
| `hc_get_peer_mld()` | 获取 Peer MLD 信息 |
| `hc_get_bss_mld()` | 获取 BSS MLD 信息 |
| `hc_set_wed_rmvl_per_sta()` | 设置 WED RMVL per STA |
| `hc_get_hw_band_idx()` | 获取硬件 band 索引 |
| `HcGetBandByWdev()` | 从 wdev 获取 band |
| `HcGetWmmIdx()` | 获取 WMM 索引 |
| `chip_fill_key_install_uni_cmd()` | 填充密钥安装统一命令 |
| `chip_fill_key_install_uni_cmd_dynsize_check()` | 密钥安装动态大小检查 |
| `chip_set_spe_fr_table()` | 设置 SPE FR 表 |
| `chip_cmd_tx()` | **发送命令到 MCU（最终出口之一）** |

### 5.2 hif 层（`hif`）

| 外部函数 | 用途 |
|----------|------|
| `hif_mcu_alloc_msg()` | 分配 MCU 消息（由 `AndesAllocUniCmdMsg` 调用） |

### 5.3 MAC/ASIC 层

| 外部函数 | 用途 |
|----------|------|
| `AsicGetTxTsc()` | 获取 Tx TSC |
| `AsicRxHeaderTransCtl()` | RX Header 传输控制 |
| `asic_dump_wtbl_info()` | 调试转储 WTBL |

### 5.4 hwifi / wlan_config 层

| 外部函数 | 用途 |
|----------|------|
| `hwifi_get_edca()` | 获取 EDCA 参数 |
| `wlan_config_get_*` 系列 | 各类能力/配置查询（mu_dl_ofdma, mu_ul_mimo, he_ldpc, eht_max_mcs 等） |
| `wlan_operate_get_mld_addr()` | 获取 MLD 地址 |
| `wlan_operate_get_bw()` | 获取带宽 |
| `wlan_config_get_nsep_priority_access()` | NSEP 优先级访问 |

### 5.5 bss_mngr / sta / 框架模块

| 外部函数 | 用途 |
|----------|------|
| `get_wdev_by_ioctl_idx_and_iftype()` | 从 ioctl_idx 获取 wdev |
| `wdev_search_by_band_omac_idx()` | 按 band+omac 索引搜索 wdev |
| `entry_get()` | 从 WCID 获取 MAC 表项 |
| `tr_entry_get()` | 获取 TR 表项 |
| `GetStaCfgByWdev()` | 从 wdev 获取 STA 配置 |
| `get_mld_entry_by_mac()` | 按 MAC 获取 MLD 表项 |
| `StaRecAutoRateParamSet()` | 设置自动速率参数 |
| `StaRecAutoRateUpdate()` | 更新自动速率 |
| `StaRecBfeeUpdate()` | 更新 BFEE |
| `StaRecBfUpdate()` | 更新 BF |
| `UniCmdStaRecBfUpdate()` | 内部 BF 更新函数 |
| `is_ru26_disable_channel()` | 检查 RU26 禁用信道 |
| `GetCfgBw2RawBw()` | 配置带宽转原始带宽 |
| `transmit_to_fr_idx()` | 传输参数转固定速率索引 |
| `get_bigtk_table_idx()` | 获取 BIGTK 表索引 |
| `scan_in_run_state()` | 扫描运行状态检查 |
| `call_fw_cmd_notifieriers()` | 通知 FW 命令 notifier（WO_CMD_*） |
| `os_alloc_mem` / `os_free_mem` / `os_move_mem` / `os_zero_mem` | OS 内存操作 |
| `NdisZeroMemory` / `NdisMoveMemory` / `NdisCopyMemory` | NDIS 兼容内存操作 |
| `MTWF_DBG` / `MTWF_PRINT` | 调试日志 |
| `hex_dump_with_cat_and_lvl` | 十六进制转储 |
| `ASSERT` | 断言 |
| `chip_ops->eeread()` | EEPROM 读取 |
| `RTMP_SEM_EVENT_WAIT` / `RTMP_SEM_EVENT_UP` | 信号量等待/释放 |
| `mt_rcu_read_lock` / `mt_rcu_read_unlock` | RCU 读锁 |
| `strsep` / `sscanf` / `os_str_tol` / `os_str_toul` | 字符串解析 |
| `mld_entry_link_select()` | 选择 MLD 表项链路 |

### 5.6 Andes 消息层（本文件使用的核心消息 API）

| 函数 | 用途 |
|------|------|
| `AndesGetCmdMsgSeq()` | 获取命令序列号 |
| `AndesInitCmdMsg()` | 初始化命令消息 |
| `AndesAllocUniCmdMsg()` | 分配统一命令消息（包装 `hif_mcu_alloc_msg`） |
| `AndesAppendCmdMsg()` | 附加数据到命令 |
| `AndesSendCmdMsg()` | 发送命令（最终出口之一） |
| `AndesFreeCmdMsg()` | 释放命令消息 |
| `AndesForceFreeCmdMsg()` | 强制释放 |

### 5.7 N9 响应处理器（注册的回调）

| 函数 | 行号 | 说明 |
|------|------|------|
| `UniCmdResultRsp` | (外部) | 通用命令结果响应处理 |
| `UniCmdStaRecRsp` | (外部) | StaRec 命令响应处理 |
| `UniEventMldHandler` | (外部) | MLD 事件处理 |
| `UniEventBandConfigHandler` | (外部) | Band Config 事件处理 |
| `UniEventStaRecEvent` | (外部) | StaRec 事件处理 |
| `UniEventTwtAgrtMgmtRsp` | (外部) | TWT AGRT 管理响应 |
| `UniEventSCSHandler` | (外部) | SCS 事件处理 |
| `UniEventTxCmdDbgHandler` | (外部) | TxCMD 调试事件处理 |
| `UniEventSpectrumHandler` | (外部) | 频谱事件处理 |
| `UniEventLocHandler` | (外部) | 位置事件处理 |
| `UniEventNicCapHandler` | (外部) | NIC 能力事件处理 |

---

## 6. 总结

`cmm_fw_uni_cmd.c` 是 MT798x Wi-Fi 7 驱动中的**统一固件命令（Unified FW Command）层**，实现了以下核心职责：

1. **TLV 构造**：将各种驱动层参数（BSS Info、Station Record、EDCA、Channel Switch、Band Config 等）打包成 TLV 格式数据
2. **命令发送**：通过 `AndesSendCmdMsg` / `chip_cmd_tx` 发送给 MCU（N9/CR4）
3. **分片处理**：当命令超过 `u4MaxInBandCmdLen` 时自动分片
4. **响应处理**：通过回调函数处理 FW 响应（Set/Query 两种模式）

**已扫描的命令 ID 涵盖**：
0x01 DevInfo → 0x02 BSSInfo → 0x03 StaRec → 0x04 EDCA → 0x05 ChanSwitch → 0x06 BandConfig → 0x07 WsysConfig → 0x08 AccessReg → 0x09/0x0A MUAR → 0x18 ECC → 0x?? RA → 0x?? Spectrum → 0x?? SCS → 0x?? MURU → 0x?? TXCMD_CTRL → 0x?? TWT → 0x?? SandBox → 0x?? Location/FTM → 0x?? EPCS → 0x?? SDO → 0x?? RRO → 0x?? ChipConfig。

**文件特点**：
- 全文件以 `WIFI_UNIFIED_COMMAND` 条件编译包裹
- 高度模块化的 Tab+Handler 设计模式（每个命令 ID 对应一个 Handler Tab 表，遍历匹配并调用 Handler）
- 涉及大量 Wi-Fi 功能特性（11ax/11be/MLO/TWT/FTM/EDCCA/SCS 等）
- 条件编译宏超过 40 个，极强可配置性
- 统一使用 `SET_CMD_ATTR_*` 宏设置命令属性
