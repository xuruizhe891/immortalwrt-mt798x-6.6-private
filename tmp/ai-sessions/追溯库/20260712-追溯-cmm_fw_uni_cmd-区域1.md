# 追溯报告：`cmm_fw_uni_cmd.c` 区域1（L1~L12000）

- **文件路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/cmm_fw_uni_cmd.c`
- **文件总行数**: 36689 行
- **区域1范围**: 第1行 ~ 第12000行（约32.7%）
- **读取日期**: 2026-07-12
- **前置条件宏**: `#ifdef WIFI_UNIFIED_COMMAND`（L17），整个文件在此宏保护下编译

---

## 一、函数总表（区域1内所有函数）

### 1.1 非静态（Non-static）导出函数

| # | 函数名 | 行号 | 功能简述 | 条件宏保护 |
|---|--------|------|---------|-----------|
| 1 | `UniCmdCheckInitReady` | L23-35 | 检查 MCU 是否已初始化就绪，`HWIFI_SUPPORT` 下直接返回 TRUE | `HWIFI_SUPPORT` |
| 2 | `uni_cmd_wdev_band_by_ad` | L37-52 | 通过 adapter 获取对应 wifi_dev（基于 ioctl_if/ioctl_if_type） | 无条件 |
| 3 | `AndesAllocUniCmdMsg` | L54-57 | 分配 Andes 统一命令消息缓冲区 | 无条件 |
| 4 | `UniCmdDevInfoUpdate` | L87-258 | **DEVINFO 更新命令**：构建 TLV 格式的 Device Info 命令，支持分片发送 | 无条件 |
| 5 | `UniCmdBssInfoUpdate` | L1568-1841 | **BSSINFO 更新命令**：遍历 `UniCmdBssInfoTab`，按 feature bitmap 组装 TLV 并分片发送 | 无条件 |
| 6 | `MtUniCmdPmStateCtrl` | L1846-1920 | **BSSINFO Power Save（Tag 0x15）**：设置电源管理状态（PSP_CONTINUOUS_POWER_SAVE / ACTIVE） | 无条件 |
| 7 | `MtUniCmdSlotTimeSet` | L1925-1999 | **BSSINFO IFS Time（Tag 0x17）**：设置 SlotTime、SifsTime、RifsTime、EifsTime | 无条件 |
| 8 | `MtUniCmdFrameOffloadSet` | L2004-2109 | **BSSINFO Frame Offload（Tag 0x19）**：UPR/FILS 帧卸载 | 无条件 |
| 9 | `MtUniCmdMldLinkOp` | L2116-2226 | **BSSINFO MLD Link Operation（Tag 0x24）**：MLD Add/Delete Link 操作 | `DOT11_EHT_BE` |
| 10 | `UniCmdMldAt2lmReq` | L2234-2324 | **MLD AT2LM Resource Request（Tag 0x02）**：发送 AT2LM 资源请求并接收响应 | `DOT11_EHT_BE` |
| 11 | `UniCmdMldReconfigTmr` | L2331-2415 | **MLD Reconfig Timer（Tag 0x03）**：设置 Reconfiguration Multi-Link IE 的 AP Removal Timer | `DOT11_EHT_BE` |
| 12 | `UniCmdMldReconfigRmLinkReq` | L2423-2497 | **MLD Reconfig Remove Link（Tag 0x04）**：发送移除链路请求 | `DOT11_EHT_BE` |
| 13 | `UniCmdPeerMldNt2lmReq` | L2507-2591 | **Peer MLD NT2LM Request（Tag 0x00）**：发送协商 T2LM 请求 | `DOT11_EHT_BE` |
| 14 | `UniCmdStaRecWTBLHeaderTrans` | L3718-3855 | WTBL Header Translation 设置（独立命令路径，非 TLV handler） | 无条件 |
| 15 | `UniCmdStaRecUpdateMuruInfo` | L3422-3547 | **MU-RU 信息更新**（TAG 0x12），设置 DL/UL OFDMA、DL/UL MIMO 能力 | 无条件 |
| 16 | `UniCmdStaRecForceMlrState` | L3976-4056 | 强制设置 MLR（Multi-Link Reconfiguration）状态 | `MLR_SUPPORT` |
| 17 | `UniCmdStaRecMldSetup` | L4140-4253 | **STA_REC_MLD_SETUP（0x20）**：MLD Setup 信息填充 | `DOT11_EHT_BE` |
| 18 | `UniCmdStaRecEhtMld` | L4258-4344 | **STA_REC_EHT_MLD（0x21）**：EHT MLD 信息，含 STR capability bitmap | `DOT11_EHT_BE` |
| 19 | `UniCmdStaRecUpdate` | L5000-5205 | **StaRec 主更新入口**：按 feature bitmap 遍历 `UniCmdStaRecTab`，组装 TLV 并发送。支持重试和 ReSync Delete 逻辑 | 无条件 |
| 20 | `UniCmdStaRecUpdate_ReSyncDelete` | L4818-4998 | StaRec 重同步删除命令 | 无条件 |
| 21 | `UniCmdStaRecBaUpdate` | L5208-5306 | **BA 更新命令**：发送 Block ACK 参数（TID、窗口大小、方向等） | 无条件 |
| 22 | `UniCmdStaRecAADOmUpdate` | L5310-5387 | **AAD/OM 更新（Tag 0x10）**：设置 AAD OM 值 | `HTC_DECRYPT_IOT` |
| 23 | `UniCmdStaRecPsmUpdate` | L5390-5471 | **PSM 更新（Tag 0x2a）**：设置 Power Save Mode | 无条件 |
| 24 | `UniCmdWtblUpdate` | L5473-5520 | WTBL 通用 TLV 更新，解析 TLV buffer 并校验 | 无条件 |
| 25 | `UniCmdSetRecSecPnInfo` | L5521-5695 | **SEC PN 信息设置**：设置 TSC/PN 计数器值 | 无条件 |
| 26 | `UniCmdStaRecEmlOp` | L5699-5815 | **EML Operation**：设置 EMLSR bitmap 和链路天线数 | `DOT11_EHT_BE` |
| 27 | `UniCmdStaRecTxCapUpdate` | L5818-5902 | **TX Cap 更新**：设置聚合限制使能 | `DOT11_EHT_BE` |
| 28 | `UniCmdStaRecTxPwrUpdate` | L5906-5989 | **TX Power 更新**：设置每 STA TX Power Offset | 无条件 |
| 29 | `UniCmdStaSNSet` | L5991-6079 | **Sequence Number 设置**：设置/重置/随机化 STA TID 的 SN | 无条件 |
| 30 | `UniCmdStaRecDualCTSUpdate` | L6080-6163 | **Dual CTS 更新**：启用/禁用 Dual CTS | 无条件 |
| 31 | `MtUniCmdEdcaParameterSet` | L6224-6388 | **EDCA 参数设置**：设置各 AC（BE/BK/VI/VO）的 AIFSN/CWmin/CWmax/TXOP | 无条件 |
| 32 | `UniCmdChannelSwitch` | L6390-6641 | **信道切换命令**：填充分/中心信道、带宽、TX/RX 流、频段等信息，含 DFS/Zero-Wait 逻辑 | 无条件 |
| 33 | `UniCmdSetTxRxPath` | L6643-6832 | **TX/RX 路径设置**：独立设置 TX/RX 路径，与 ChannelSwitch 类似但不触发信道切换 | 无条件 |
| 34 | `UniCmdBandConfig` | L7281-7621 | **Band Config 通用框架**：遍历 `UniCmdBandCfgTab`，按 TagValid bitmap 组装并发送 | 无条件 |
| 35 | `UniCmdRadioOnOff` | L7626-7645 | **Radio On/Off**：封装 `UniCmdBandConfig` 设置 `UNI_CMD_BAND_CONFIG_RADIO_ONOFF` | 无条件 |
| 36 | `UniCmdRxvCtrl` | L7650-7683 | **RXV 控制**：设置 TX/RX RXV 使能 | 无条件 |
| 37 | `UniCmdSetEDCCAThreshold` | L7685-7713 | **设置 EDCCA 阈值** | 无条件 |
| 38 | `UniCmdGetEDCCAThreshold` | L7715-7736 | **查询 EDCCA 阈值**（Query 模式） | 无条件 |
| 39 | `UniCmdSetEDCCAEnable` | L7738-7759 | **设置 EDCCA 使能** | 无条件 |
| 40 | `UniCmdGetEDCCAEnable` | L7761-7781 | **查询 EDCCA 使能状态**（Query 模式） | 无条件 |
| 41 | `UniCmdACKCTSTimeoutRead` | L7784-7808 | **ACK/CTS 超时读取**（Query 模式） | `ACK_CTS_TIMEOUT_SUPPORT` |
| 42 | `UniCmdUpdateRTSThreshold` | L7811-7834 | **RTS 阈值更新** | 无条件 |
| 43 | `UniCmdConfigSetRtsSignalEn` | L7836-7853 | **RTS Signal 使能** | 无条件 |
| 44 | `UniCmdConfigSetSchDetDis` | L7855-7873 | **Schedule Detect 禁用** | 无条件 |
| 45 | `UniCmdSetRTS0PktThresholdCfg` | L7875-7892 | **RTS0 包阈值配置** | 无条件 |
| 46 | `UniCmdSetMacTxRx` | L7894-7911 | **MAC TX/RX 使能** | 无条件 |
| 47 | `UniCmdSetRxAckToHost` | L7913-7930 | **RX ACK 上报主机** | 无条件 |
| 48 | `UniCmdSetBarRetry` | L7932-7948 | **BAR 重试限制** | 无条件 |
| 49 | `UniCmdGetStaPause` | L7950-7969 | **查询 STA Pause 状态**（Query 模式） | 无条件 |
| 50 | `UniCmdWsysConfig` | L8218-8476 | **WSYS 配置通用框架**：遍历 `UniCmdWsysCfgTab`，按 TagValid bitmap 组装发送 | 无条件 |
| 51 | `UniCmdAccessReg` | L8533-8721 | **寄存器访问通用框架**：MAC/RF 寄存器读写 | 无条件 |
| 52 | `UniCmdMultipleMacRegAccessRead` | L8723-8735 | 批量 MAC 寄存器读 | 无条件 |
| 53 | `UniCmdMultipleMacRegAccessWrite` | L8737-8749 | 批量 MAC 寄存器写 | 无条件 |
| 54 | `UniCmdMultipleRfRegAccessRead` | L8751-8763 | 批量 RF 寄存器读 | 无条件 |
| 55 | `UniCmdMultipleRfRegAccessWrite` | L8765-8777 | 批量 RF 寄存器写 | 无条件 |
| 56 | `UniCmdRFRegAccessRead` | L8779-8790 | 单个 RF 寄存器读 | 无条件 |
| 57 | `UniCmdRFRegAccessWrite` | L8792-8803 | 单个 RF 寄存器写 | 无条件 |
| 58 | `UniCmdRestartDLReqNoRsp` | L8805-8865 | **Restart DL（Power Off）**：直接发 Power Off 命令，不等响应 | 无条件 |
| 59 | `UniCmdClockSwitchDisable` | L8867-8930 | **时钟切换禁用** | 无条件 |
| 60 | `UniCmdWifiHifCtrl` | L8932-8950 | **WiFi HIF 控制**（**空函数**，只做了 InitReady 检查就直接跳转到 error） | 无条件 |
| 61 | `UniCmdGreenAPOnOffCtrl` | L8953-9017 | **Green AP 开关控制** | `GREENAP_SUPPORT` |
| 62 | `UniCmdCfgInfoUpdate` | L9019-9104 | **扩展配置信息更新**：统一分发 `EXT_CMD_CFGINFO_*` 到 `UniCmdWsysConfig` / `UniCmdBandConfig` | 无条件 |
| 63 | `UniCmd3wireFunctionSet` | L9107-9180 | **3-Wire 扩展功能设置** | `CONFIG_3_WIRE_SUPPORT` |
| 64 | `MtUniCmdFwLog2Host` | L9182-9207 | **FW 日志到主机**：设置 FW LOG 开关 | 无条件 |
| 65 | `MtUniCmdFwDbgCtrl` | L9209-9224 | **FW 调试控制** | 无条件 |
| 66 | `MtUniCmdFwBasicConfig` | L9226-9242 | **FW 基础配置**（Checksum 等） | 无条件 |
| 67 | `MtUniCmdFwTimeSync` | L9244-9260 | **FW 时间同步** | 无条件 |
| 68 | `MtUniCmdFwMbssBcnDup` | L9262-9277 | **MBSS Beacon 复制**（DUP） | 无条件 |
| 69 | `MtUniCmdSmeshConfigSet` | L9281-9362 | **SMESH 配置**（设置/查询，含 RSP 回调） | `AIR_MONITOR` |
| 70 | `UniCmdRxHdrTrans` | L9447-9629 | **RX Header Translation 配置框架**：遍历 `UniCmdRxHdrTransTab` | 无条件 |
| 71 | `UniCmdSER` | L9730-9942 | **SER（Software Error Recovery）操作**：Query/Enable/EnableMask/Trigger | 无条件 |
| 72 | `UniCmdTwtAgrtUpdate` | L9946-10035 | **TWT AGRT 更新** | `DOT11_HE_AX` + `WIFI_TWT_SUPPORT` |
| 73 | `UniCmdTwtAgrtMgmt` | L10037-10184 | **TWT AGRT 管理**：分配/释放 AGRT 资源（有 HW 模拟路径和 FW 路径两套实现） | `DOT11_HE_AX` + `WIFI_TWT_SUPPORT` |
| 74 | `UniCmdTwtMgmtFrameOffload` | L10186-10291 | **TWT 管理帧卸载** | `DOT11_HE_AX` + `WIFI_TWT_SUPPORT` |
| 75 | `UniCmdMuarConfigSet` | L10298-10471 | **MUAR 配置**：批量设置 MUAR 表项（Repeater/Normal 模式） | 无条件 |
| 76 | `UniCmdCalculateECC` | L10487-10598 | **ECC 椭圆曲线计算**：DG/DQ 模式标量乘 | 无条件 |
| 77 | `UniCmdRddCtrl` | L10601-10686 | **RDD（Radar Detection）控制**：On/Off | `MT_DFS_SUPPORT` |
| 78 | `UniCmdSetRddIpiHist` | L10688-10760 | **设置 RDD IPI 历史配置** | `MT_DFS_SUPPORT` |
| 79 | `UniCmdGetRddIpiHist` | L10762-10835 | **获取 RDD IPI 历史数据**（Query 模式） | `MT_DFS_SUPPORT` |
| 80 | `UniCmdSetRddIpiScan` | L10839-10910 | **设置 RDD IPI Scan** | `MT_DFS_SUPPORT` + `IPI_MAINRADIO_SCAN_SUPPORT` |
| 81 | `UniCmdGetRddIpiScan` | L10912-10984 | **获取 RDD IPI Scan 结果**（Query 模式） | `MT_DFS_SUPPORT` + `IPI_MAINRADIO_SCAN_SUPPORT` |
| 82 | `UniCmdSetFcc5MinIpn` | L10989-11062 | **设置 FCC5 最小 LPN** | `MT_DFS_SUPPORT` |
| 83 | `UniCmdSetRadarThresParam` | L11064-11148 | **设置雷达阈值参数** | `MT_DFS_SUPPORT` |
| 84 | `UniCmdSetPlsThresParam` | L11150-11239 | **设置脉冲阈值参数** | `MT_DFS_SUPPORT` |
| 85 | `UniCmdSetRddLogConfig` | L11241-11321 | **设置 RDD 日志配置** | `MT_DFS_SUPPORT` |
| 86 | `UniCmdTestRadarPattern` | L11323-11409 | **雷达测试模式**：注入脉冲模式 | `MT_DFS_SUPPORT` |
| 87 | `UniCmdOffChScan` | L11412-11496 | **Off-Channel Scan 控制** | 无条件 |
| 88 | `UniCmdZeroLossEnable` | L11499-11565 | **Zero Packet Loss 使能** | `ZERO_PKT_LOSS_SUPPORT` |
| 89 | `UniCmdMacTxEnable` | L11567-11634 | **MAC TX 使能** | `ZERO_PKT_LOSS_SUPPORT` |
| 90 | `UniCmdWcidSkipTx` | L11636-11713 | **WCID Skip TX**：设置/查询 WTBL Skip TX | `ZERO_PKT_LOSS_SUPPORT` |
| 91 | `UniCmdGetTsfTime` | L11716-11788 | **获取 TSF 时间**（Query 模式） | 无条件 |
| 92 | `UniCmdGetTsfDiffTime` | L11790-11856 | **获取 TSF 时间差**（Query 模式） | 无条件 |
| 93 | `UniCmdTxCmdDbgCtrl` | L12007+ | **TX CMD 调试控制**：23 个子 Tag 的通用框架 | `CFG_SUPPORT_FALCON_TXCMD_DBG` |

### 1.2 静态（static）内部函数

| # | 函数名 | 行号 | 功能简述 | 条件宏保护 |
|---|--------|------|---------|-----------|
| 1 | `UniCmdDevInfoActive` | L59-77 | TLV handler：填充 DEVINFO ACTIVE 信息 | 无条件 |
| 2 | `UniCmdBssInfoBasic` | L260-308 | TLV handler：填充 BSS Basic 信息（Active、OwnMacIdx、ConnectionType、BSSID 等） | 无条件 |
| 3 | `UniCmdBssInfoRate` | L310-365 | TLV handler：填充 BSS Rate 信息（BC/MC 速率、Preamble、优先级） | 无条件 |
| 4 | `UniCmdBssInfoSec` | L367-388 | TLV handler：填充 BSS Security 信息 | 无条件 |
| 5 | `UniCmdBssInfoTxCmd` | L390-428 | TLV handler：填充 BSS TX CMD 模式 | 无条件 |
| 6 | `UniCmdBssInfoBasicWrapAll` | L430-462 | **Wrap 函数**：依次调用 Basic/Rate/Sec/TxCmd，打包为单个 TLV | 无条件 |
| 7 | `UniCmdBssInfoRA` | L465-503 | TLV handler：BSS RA（Rate Adapt）信息 | `RACTRL_FW_OFFLOAD_SUPPORT` |
| 8 | `UniCmdBssInfoRLM` | L506-555 | TLV handler：BSS RLM（Radio Link Management）信息 | 无条件 |
| 9 | `UniCmdBssInfoProtect` | L557-575 | TLV handler：BSS Protect Mode | 无条件 |
| 10 | `UniCmdBssInfoBSSColor` | L578-595 | TLV handler：BSS Color | `DOT11_HE_AX` |
| 11 | `UniCmdBssInfoHEBasic` | L597-623 | TLV handler：HE Basic 信息 | `DOT11_HE_AX` |
| 12 | `UniCmdBssInfo11vMBSSID` | L627-687 | TLV handler：11v MBSSID | `DOT11V_MBSSID_SUPPORT` |
| 13 | `UniCmdBssInfoBcnContent` | L690-753 | TLV handler：Beacon Content 卸载 | `CONFIG_AP_SUPPORT` |
| 14 | `UniCmdBssInfoBcnCSA` | L755-800 | TLV handler：Beacon CSA（Channel Switch Announcement） | `CONFIG_AP_SUPPORT` |
| 15 | `UniCmdBssInfoBcnMloCSA` | L803-839 | TLV handler：Beacon MLO CSA | `CONFIG_AP_SUPPORT` + `DOT11_EHT_BE` |
| 16 | `UniCmdBssInfoBcnBCC` | L843-873 | TLV handler：Beacon BCC（BSS Color Change） | `CONFIG_AP_SUPPORT` + `DOT11_HE_AX` |
| 17 | `UniCmdBssInfoBcnMBSSID` | L876-944 | TLV handler：Beacon MBSSID | `CONFIG_AP_SUPPORT` + `DOT11V_MBSSID_SUPPORT` |
| 18 | `UniCmdBssInfoBcnMLT` | L946-1009 | TLV handler：Beacon MLT（Multi-Link Trampoline） | `CONFIG_AP_SUPPORT` + `DOT11V_MBSSID_SUPPORT` |
| 19 | `UniCmdBssInfoBcnOffloadBTWT` | L1014-1051 | TLV handler：Beacon BTWT（Broadcast TWT） | `CONFIG_AP_SUPPORT` + `DOT11_HE_AX` + `WIFI_TWT_SUPPORT` |
| 20 | `UniCmdBssInfoBcnCritUpd` | L1057-1111 | TLV handler：Beacon Critical Update（EHT） | `CONFIG_AP_SUPPORT` + `DOT11_EHT_BE` |
| 21 | `UniCmdBssInfoBcnReconfigTmr` | L1123-1178 | TLV handler：Beacon Reconfig ML IE AP Removal Timer | `CONFIG_AP_SUPPORT` + `DOT11_EHT_BE` |
| 22 | `UniCmdBssInfoBcnAt2lm` | L1189-1221 | TLV handler：Beacon AT2LM IE Offset | `CONFIG_AP_SUPPORT` + `DOT11_EHT_BE` |
| 23 | `UniCmdBssInfoBcnOffloadWrapAll` | L1224-1313 | **Wrap 函数**：依次调用所有 Beacon TLV handler | `CONFIG_AP_SUPPORT` |
| 24 | `UniCmdBssInfoBcnProt` | L1316-1381 | TLV handler：Beacon Protection | `CONFIG_AP_SUPPORT` + `BCN_PROTECTION_SUPPORT` |
| 25 | `UniCmdBssInfoMld` | L1385-1435 | TLV handler：BSS MLD 信息 | 无条件 |
| 26 | `UniCmdBssInfoExtraAllocDynSizeCheck` | L1531-1566 | **动态大小计算**：为 Beacon Content 和 Reconfig ML IE 计算额外缓冲区 | 无条件 |
| 27 | `UniCmdStaRecBasic` | L2598-2716 | TLV handler：STA_REC_BASIC | 无条件 |
| 28 | `UniCmdStaRecBasicBmc` | L2718-2779 | TLV handler：STA_REC_BASIC（BMC 版本） | 无条件 |
| 29 | `MloRcpiCalculate` | L2782-2922 | **辅助函数**：计算 MLO RCPI（跨链路 RCPI 补偿） | `DOT11_EHT_BE` |
| 30 | `UniCmdStaRecRA` | L2929-2970 | TLV handler：STA_REC_RA | `RACTRL_FW_OFFLOAD_SUPPORT` |
| 31 | `UniCmdStaRecRAUpdate` | L2976-3003 | TLV handler：STA_REC_RA_UPDATE | `RACTRL_FW_OFFLOAD_SUPPORT` |
| 32 | `UniCmdStaRecHTBasic` | L3009-3043 | TLV handler：STA_REC_HT_BASIC | 无条件 |
| 33 | `UniCmdStaRecVHTBasic` | L3049-3098 | TLV handler：STA_REC_VHT_BASIC | 无条件 |
| 34 | `UniCmdStaRecWTBL` | L3103-3147 | TLV handler：STA_REC_WTBL（含 AADOM + HDRT） | 无条件 |
| 35 | `UniCmdStaRecBMCWTBL` | L3148-3168 | TLV handler：STA_REC_WTBL（BMC 版本，仅 HDRT） | 无条件 |
| 36 | `UniCmdStaRecHEInfo` | L3174-3263 | TLV handler：STA_REC_HE_BASIC（旧版） | 无条件 |
| 37 | `UniCmdStaRecHwAmsdu` | L3269-3301 | TLV handler：STA_REC_HW_AMSDU | 无条件 |
| 38 | `UniCmdStaRecInstallKeyFeature` | L3309-3336 | TLV handler：STA_REC_INSTALL_KEY | 无条件 |
| 39 | `UniCmdStaRecUpdateBf` | L3343-3359 | TLV handler：STA_REC_BF | `TXBF_SUPPORT` |
| 40 | `UniCmdStaRecUpdateApPs` | L3366-3416 | TLV handler：STA_REC_AP_PS | 无条件 |
| 41 | `UniCmdStaRecUpdateBfee` | L3554-3579 | TLV handler：STA_REC_BFEE | `TXBF_SUPPORT` |
| 42 | `UniCmdStaRecUpdate6GCap` | L3585-3611 | TLV handler：STA_REC_HE_6G_CAP | 无条件 |
| 43 | `StaRecHeBasicCapAdjust` | L3613-3657 | **辅助函数**：根据设备配置调整 HE Basic Cap（LDPC/STBC/SMPS） | 无条件 |
| 44 | `UniCmdStaRecHeBasic` | L3663-3716 | TLV handler：STA_REC_HE_BASIC（新版） | 无条件 |
| 45 | `UniCmdStaRecHdrTrans` | L3857-3949 | TLV handler：STA_REC_HDR_TRANS | 无条件 |
| 46 | `UniCmdStaRecMlrInfo` | L3952-3974 | TLV handler：STA_REC_MLR_INFO | `MLR_SUPPORT` |
| 47 | `UniCmdStaRecA4Info` | L4058-4079 | TLV handler：STA_REC_A4_INFO | `DOT11_EHT_BE` |
| 48 | `UniCmdStaRecRCA1` | L4081-4100 | TLV handler：STA_REC_RCA1 | 无条件 |
| 49 | `link2band` | L4108-4135 | **辅助函数**：将 MLD link_id 转换为 hardware band_id | `DOT11_EHT_BE` |
| 50 | `UniCmdStaRecEhtBasic` | L4349-4418 | TLV handler：STA_REC_EHT_BASIC | `DOT11_EHT_BE` |
| 51 | `UniCmdStaRecMldTeardown` | L4423-4448 | TLV handler：STA_REC_MLD_TEARDOWN | `DOT11_EHT_BE` |
| 52 | `UniCmdStaRecUpdateTxProc` | L4450-4562 | TLV handler：STA_REC_TX_PROC | 无条件 |
| 53 | `UniCmdStaRecExtraAllocDynSizeCheck` | L4758-4806 | **动态大小检查**：计算 Install Key 和 MLD Setup 的额外缓冲区 | 无条件 |
| 54 | `UniCmdEDCAAcSet` | L6168-6214 | TLV handler：EDCA AC 参数填充 | 无条件 |
| 55 | `UniCmdBandCfgRadioOnOff` | L6834-6852 | TLV handler：Band Config Radio On/Off | 无条件 |
| 56 | `UniCmdBandCfgRXVCtrl` | L6854-6873 | TLV handler：Band Config RXV Control | 无条件 |
| 57 | `UniCmdBandCfgSetRxFilter` | L6875-6893 | TLV handler：Band Config RX Filter | 无条件 |
| 58 | `UniCmdBandCfgDropCtrlFrame` | L6895-6915 | TLV handler：Band Config Drop Ctrl Frame | 无条件 |
| 59 | `UniCmdBandCfgAGGACLimit` | L6917-6937 | TLV handler：Band Config AGG AC Limit | 无条件 |
| 60 | `UniCmdBandCfgEDCCAEnable` | L6939-6958 | TLV handler：Band Config EDCCA Enable | 无条件 |
| 61 | `UniCmdBandCfgEDCCAThreshold` | L6960-6981 | TLV handler：Band Config EDCCA Threshold | 无条件 |
| 62 | `UniCmdBandCfgRTSSigEn` | L6983-7000 | TLV handler：Band Config RTS Signal Enable | 无条件 |
| 63 | `UniCmdBandCfgSchDetDis` | L7003-7022 | TLV handler：Band Config SCH Detection Disable | 无条件 |
| 64 | `UniCmdBandCfgRTS0PktThreshold` | L7024-7045 | TLV handler：Band Config RTS0 Packet Threshold | 无条件 |
| 65 | `UniCmdBandCfgAckCtsTimeout` | L7047-7066 | TLV handler：Band Config ACK/CTS Timeout | 无条件 |
| 66 | `UniCmdBandCfgRtsThreshold` | L7068-7087 | TLV handler：Band Config RTS Threshold | 无条件 |
| 67 | `UniCmdBandCfgMacEnableCtrl` | L7089-7107 | TLV handler：Band Config MAC Enable Ctrl | 无条件 |
| 68 | `UniCmdBandCfgLpiCtrl` | L7109-7128 | TLV handler：Band Config LPI Ctrl | 无条件 |
| 69 | `UniCmdBandCfgRxAckToHost` | L7129-7147 | TLV handler：Band Config RX ACK to Host | 无条件 |
| 70 | `UniCmdBandCfgBarRetryLimit` | L7149-7167 | TLV handler：Band Config BAR Retry Limit | 无条件 |
| 71 | `UniCmdBandCfgStaPauseDump` | L7169-7186 | TLV handler：Band Config Dump STA Pause | 无条件 |
| 72 | `UniCmdFwLogCtrl` | L7971-7990 | TLV handler：FW Log Control | 无条件 |
| 73 | `UniCmdFwDbgCtrl` | L7992-8011 | TLV handler：FW Debug Control | 无条件 |
| 74 | `UniCmdFwLogUICtrl` | L8013-8032 | TLV handler：FW Log UI Control | 无条件 |
| 75 | `UniCmdFwBasicConfig` | L8034-8054 | TLV handler：FW Basic Config | 无条件 |
| 76 | `UniCmdHostReportTxLatencyConfig` | L8056-8074 | TLV handler：Host Report TX Latency | 无条件 |
| 77 | `UniCmdFwLogBufferCtrl` | L8076-8094 | TLV handler：FW Log Buffer Ctrl（**空函数**，只有 TODO 注释） | 无条件 |
| 78 | `UniCmdCertCfgCtrl` | L8096-8114 | TLV handler：Cert Config | 无条件 |
| 79 | `UniCmdFwTimeSync` | L8116-8137 | TLV handler：FW Time Sync | 无条件 |
| 80 | `UniCmdFwDup11vMbssBcn` | L8140-8163 | TLV handler：FW DUP MBSS Beacon | 无条件 |
| 81 | `UniCmdAccessRegBasic` | L8478-8496 | TLV handler：Access Reg Basic | 无条件 |
| 82 | `UniCmdAccessRfRegBasic` | L8498-8518 | TLV handler：Access RF Reg Basic | 无条件 |
| 83 | `UniCmdRxHdrTranEnable` | L9364-9383 | TLV handler：RX Header Translation Enable | 无条件 |
| 84 | `UniCmdRxHdrTranVlanConfig` | L9385-9405 | TLV handler：RX Header Translation VLAN Config | 无条件 |
| 85 | `UniCmdRxHdrTranBlackListConfig` | L9407-9427 | TLV handler：RX Header Translation BlackList Config | 无条件 |
| 86 | `UniCmdSERSetQuery` | L9631-9646 | TLV handler：SER Query | 无条件 |
| 87 | `UniCmdSERSetEnable` | L9648-9665 | TLV handler：SER Enable | 无条件 |
| 88 | `UniCmdSERSetEnableMask` | L9667-9684 | TLV handler：SER Enable Mask | 无条件 |
| 89 | `UniCmdSERSetTrigger` | L9686-9705 | TLV handler：SER Trigger | 无条件 |
| 90 | `UniCmdSetTxCmdCommon` | L11860-11877 | TLV handler：TX CMD Debug Control（通用 handler，所有子 Tag 共用） | `CFG_SUPPORT_FALCON_TXCMD_DBG` |

---

## 二、条件编译宏标注

以下列出区域1内出现的所有条件编译宏及其"当前配置是否编译"评估。**注意**：当前 `.config` 未做完整 check，以下评估基于 `.config` 已知内容 + 工程经验。

| 宏名 | 出现位置 | 功能域 | 典型默认状态 |
|------|---------|--------|------------|
| `WIFI_UNIFIED_COMMAND` | L17 | 整个文件的 guard | [正确] **开启**（否则文件空）|
| `HWIFI_SUPPORT` | L25, L27 | INIT READY 检查 | [正确] **开启** |
| `CFG_BIG_ENDIAN` | 多处 | 大端字节序转换 | [错误] 通常关闭（小端平台） |
| `CONFIG_RA_PHY_RATE_SUPPORT` | L313, L336 | RA PHY 速率 | [正确] 通常开启 |
| `TXRX_STAT_SUPPORT` | L349 | TX/RX 统计 | [正确] 通常开启 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | L464, L504, L534, L1447, L2935, L2968, L2982, L3001 | RA offload 到 FW | ❓ 取决于配置 |
| `DOT11_HE_AX` | L577, L624, L723, L842, L873, L1012, L1053, L1248, L1300, L1310, L1464, L1475, L1501, L9944 | 802.11ax 支持 | [正确] 通常开启 |
| `DOT11V_MBSSID_SUPPORT` | L626, L687, L875, L945, L1010, L1256, L1262, L1476, L1482, L1493 | 11v MBSSID | ❓ 取决于配置 |
| `CONFIG_AP_SUPPORT` | L632, L653, L671, L689, L1383, L1483, L1509, L1515, L1523 | AP 模式 | [正确] 通常开启 |
| `DOT11_EHT_BE` | L469, L490, L767, L770, L783, L802, L840, L1055, L1112, L1179, L1222, L1240, L1246, L1264, L1290, L1398, L1488, L1489, L1495, L1551, L2111, L2159, L2592, L2781, L2942, L4140, L4448, L4710, L4746, L4777, L4800, L5697, L5904, L6457, L6493, L6721, L6750, L10018, L10165 | 802.11be EHT | [正确] 通常开启 |
| `WIFI_TWT_SUPPORT` | L1013, L1052, L1301, L1309, L1502, L1504, L9945, L10291 | TWT | ❓ 取决于配置 |
| `BCN_PROTECTION_SUPPORT` | L1315, L1382, L1516, L1522 | Beacon 保护 | ❓ 取决于配置 |
| `SOFT_BIP_GMAC` | L1345 | Soft BIP GMAC | ❓ 取决于配置 |
| `CONFIG_WLAN_SERVICE` | L395, L413 | WLAN 服务 | [正确] 通常开启 |
| `CONFIG_STA_SUPPORT` | L2607, L2611, L2656, L2667, L2686, L2726, L2730, L2747, L2760, L3812, L3836, L3907, L3946, L4468, L4470, L4476, L4486, L4531 | STA 模式 | [正确] 通常开启 |
| `SW_CONNECT_SUPPORT` | L2627, L2640, L2670, L2682 | SW connect | ❓ 取决于配置 |
| `TXBF_SUPPORT` | L3342, L3360, L3553, L3580, L4643, L4651, L4666, L4674 | TX Beamforming | ❓ 通常开启 |
| `MLR_SUPPORT` | L3951, L4056, L4747, L4755 | Multi-Link Reconfig | `DOT11_EHT_BE` 相关 |
| `VLAN_SUPPORT` | L4468, L4484 | VLAN | ❓ 取决于配置 |
| `MAP_R2` | L4492 | MAP R2 | ❓ 取决于配置 |
| `WHNAT_SUPPORT` | L4513 | WHNAT | ❓ 取决于配置 |
| `CONFIG_CSO_SUPPORT` | L4458, L4523 | Checksum Offload | [正确] 通常开启 |
| `MWDS` | L3797, L3809, L3822, L3834, L3870, L3890, L3912, L3931 | 4-Address WDS | ❓ 取决于配置 |
| `CONFIG_MAP_SUPPORT` | L3800, L3825, L3873, L3892, L3915, L3933 | MAP 协议 | ❓ 取决于配置 |
| `MBSS_AS_WDS_AP_SUPPORT` | L3802, L3828, L3875, L3886, L3918, L3927 | MBSS as WDS AP | ❓ 取决于配置 |
| `APCLI_AS_WDS_STA_SUPPORT` | L3803, L3829, L3876, L3887, L3919, L3928, L4469, L4505 | APCLI as WDS STA | ❓ 取决于配置 |
| `HTC_DECRYPT_IOT` | L5308, L5387 | HTC decrypt IOT | ❓ 通常关闭 |
| `ACK_CTS_TIMEOUT_SUPPORT` | L7783, L7809 | ACK/CTS Timeout | ❓ 取决于配置 |
| `GREENAP_SUPPORT` | L8952, L9017 | Green AP | ❓ 取决于配置 |
| `CONFIG_3_WIRE_SUPPORT` | L9106, L9180 | 3-Wire 接口 | ❓ 取决于配置 |
| `AIR_MONITOR` | L9280, L9362 | Air Monitor | ❓ 取决于配置 |
| `MT_DFS_SUPPORT` | L6533, L6786, L10600, L10687, L10761, L10837, L10988, L11063, L11149, L11240, L11322, L11410 | DFS 支持 | [正确] 通常开启 |
| `IPI_MAINRADIO_SCAN_SUPPORT` | L10837, L10985 | IPI Main Radio Scan | ❓ 取决于配置 |
| `ZERO_PKT_LOSS_SUPPORT` | L11498, L11714 | Zero Packet Loss | ❓ 取决于配置 |
| `CFG_SUPPORT_FALCON_TXCMD_DBG` | L11858, L12000+ | TX CMD Debug | ❓ 通常关闭 |
| `CONFIG_ATE` | L6412, L6503, L6715, L6764 | ATE 测试模式 | [错误] 通常关闭 |
| `SINGLE_SKU_V2` | L6408, L6595, L6617 | Single SKU V2 | ❓ 取决于配置 |
| `ANTENNA_CONTROL_SUPPORT` | L6464 | 天线控制 | ❓ 取决于配置 |
| `DFS_ADJ_BW_ZERO_WAIT` | L6546, L6802 | DFS 相邻带宽零等待 | ❓ 取决于配置 |
| `COMPOS_TESTMODE_WIN` | L6522, L6775 | Compos Testmode | [错误] 通常关闭 |
| `BACKGROUND_SCAN_SUPPORT` | L6631 | 后台扫描 | ❓ 取决于配置 |
| `NEW_SET_RX_STREAM` | L6627 | 新 RX Stream 设置 | ❓ 取决于配置 |
| `TWT_AGRT_ALLOC_SIM` | L10042, L10087 | TWT AGRT 分配模拟 | [错误] 通常关闭（模拟模式）|

---

## 三、所有 return 点标注（返回值处理）

### 3.1 返回值约定

文件使用以下返回值宏：
- `NDIS_STATUS_SUCCESS` = 成功（0）
- `NDIS_STATUS_FAILURE` = 一般失败
- `NDIS_STATUS_RESOURCES` = 资源不足
- `NDIS_STATUS_INVALID_DATA` = 无效数据
- `NDIS_STATUS_INVALID_ADDRESS` | `-EINVAL` = 无效参数

### 3.2 关键 return 模式

1. **InitReady 检查（统一模式）**：几乎所有非静态函数入口都：
   ```c
   if (UniCmdCheckInitReady(pAd) == FALSE) {
       // DBG error log
       ret = NDIS_STATUS_FAILURE;
       goto error;
   }
   ```
   `error:` label 统一打印 `"(Ret = %d)\n"` 并返回 `ret`。

2. **内存分配失败**：
   - `os_alloc_mem` 失败 → `NDIS_STATUS_RESOURCES` → goto error
   - `AndesAllocUniCmdMsg` 失败 → `NDIS_STATUS_RESOURCES` → goto error

3. **TLV Handler 返回值**：
   - TLV handler 成功返回 `NDIS_STATUS_SUCCESS`
   - 失败返回 `NDIS_STATUS_FAILURE`（或 `-EINVAL`）
   - 调用方检查 ret 决定是否推进 `pNextHeadBuf` 和 `u2TLVNumber`

4. **goto error 模式**：几乎所有函数统一在尾部用 `error:` label 释放临时缓冲 `pTempBuf`（如果有），然后打印 ret 并返回。

### 3.3 特殊 return 处理

- **`UniCmdBssInfoRate`** (L319-347)：当 `bss_state < BSS_ACTIVE` 时返回 `NDIS_STATUS_FAILURE`，但 TLV 不填充。
- **`UniCmdBssInfoBcnCSA`** (L766-799)：当 `BCN_REASON_EQUAL` 不匹配时返回 `NDIS_STATUS_FAILURE`（非 EHT 分支直接 return，不 goto error）。
- **`UniCmdBssInfoBcnMloCSA`** (L817-838)：当 `!IS_BCN_CRIT_UPD` 或 `ml_csa_ie_offset == 0` 时返回 `NDIS_STATUS_FAILURE`。
- **`UniCmdStaRecUpdate`** (L5170-5176)：检测到 `FW_STATUS_NOT_ACCEPTED` + CONNECTED 状态时跳出循环，触发 ReSync Delete 重试逻辑（最多 `STAREC_RETRY=3` 次）。
- **`UniCmdFwLogBufferCtrl`** (L8076-8094)：**空实现**，只有 "TODO" 注释，始终返回 SUCCESS。
- **`UniCmdWifiHifCtrl`** (L8932-8950)：**空实现**，直接 goto error，始终返回 `NDIS_STATUS_FAILURE`。
- **`UniCmdBandCfgStaPauseDump`** (L7169-7186)：**空实现**，只是填充 TLV Tag/Length，无实际参数，始终返回 SUCCESS。
- **`UniCmdBandCfgDualCtsCfg`** (L7270-7272)：**TBD**，handler 为 NULL，struct size = 0。

---

## 四、空函数/静默错误路径

### 4.1 完全空函数（只有壳）

| 函数 | 行号 | 说明 |
|------|------|------|
| `UniCmdFwLogBufferCtrl` | L8076-8094 | 函数体填充 TLV，但注释 `/* TODO */`，无任何参数赋值 |
| `UniCmdWifiHifCtrl` | L8932-8950 | 只做了 InitReady 检查，直接 goto error，**永远返回 FAILURE** |

### 4.2 静默错误路径

| 路径 | 位置 | 说明 |
|------|------|------|
| Boot up 特定信道跳过校准 | L6424-6425 | `doNotCal = doNotCal & (1<<6)` —— 如果 EEPROM 0x1A5[6]=1，ch36~ch48 在启动时不校准，不打印任何信息 |
| TWT AGRT 模拟模式 | L10042-10087 | 当 `TWT_AGRT_ALLOC_SIM` 编译时，直接在 host 模拟 AGRT 分配/释放，不发送任何 FW 命令 |
| `UniCmdBandCfgDualCtsCfg` (TBD) | L7270-7272 | Tag 被定义但 handler = NULL, struct size = 0，switch 中注释 `TBD` 完全跳过 |

### 4.3 潜在静默失败

| 场景 | 说明 |
|------|------|
| TLV handler 返回 FAILURE | 调用方只在 debug 级别打印"return fail"，**不返回整体错误**，继续处理下一个 Tag |
| default case 不匹配 | 多数 switch 的 default 只打印 debug 信息，设置 `Ret = NDIS_STATUS_SUCCESS`，**不中断流程** |
| `MTWF_DBG` 在 `DBG_LVL_ERROR` 时才报错 | 很多路径只在 `DBG_LVL_INFO/DEBUG` 打印，默认日志级别可能不显示 |

---

## 五、数据结构与命令表

### 5.1 命令 ID 表

| 命令 ID 宏 | 对应命令组 | 框架函数 |
|-----------|-----------|---------|
| `UNI_CMD_ID_DEVINFO` | Device Info | `UniCmdDevInfoUpdate` |
| `UNI_CMD_ID_BSSINFO` | BSS Info | `UniCmdBssInfoUpdate`, `MtUniCmdPmStateCtrl`, `MtUniCmdSlotTimeSet`, `MtUniCmdFrameOffloadSet`, `MtUniCmdMldLinkOp` |
| `UNI_CMD_ID_MLD` | MLD | `UniCmdMldAt2lmReq`, `UniCmdMldReconfigTmr`, `UniCmdMldReconfigRmLinkReq` |
| `UNI_CMD_ID_PEER_MLD` | Peer MLD | `UniCmdPeerMldNt2lmReq` |
| `UNI_CMD_ID_STAREC_INFO` | STA Record | `UniCmdStaRecUpdate`, `UniCmdStaRecBaUpdate`, `UniCmdStaRecAADOmUpdate`, `UniCmdStaRecPsmUpdate`, `UniCmdStaRecEmlOp`, `UniCmdStaRecTxCapUpdate`, `UniCmdStaRecTxPwrUpdate`, `UniCmdStaRecDualCTSUpdate` |
| `UNI_CMD_ID_PER_STA_INFO` | Per-STA | `UniCmdStaSNSet` |
| `UNI_CMD_ID_EDCA_SET` | EDCA | `MtUniCmdEdcaParameterSet` |
| `UNI_CMD_ID_CHAN_SWITCH` | Channel Switch | `UniCmdChannelSwitch`, `UniCmdSetTxRxPath` |
| `UNI_CMD_ID_BAND_CONFIG` | Band Config | `UniCmdBandConfig` |
| `UNI_CMD_ID_WSYS_CONFIG` | WSYS Config | `UniCmdWsysConfig` |
| `UNI_CMD_ID_ACCESS_REG` | Access Register | `UniCmdAccessReg` |
| `UNI_CMD_ID_POWER_CTRL` | Power Control | `UniCmdRestartDLReqNoRsp`, `UniCmdClockSwitchDisable`, `UniCmdGreenAPOnOffCtrl` |
| `UNI_CMD_ID_3WIRE_EXT` | 3-Wire | `UniCmd3wireFunctionSet` |
| `UNI_CMD_ID_CFG_SMESH` | SMESH | `MtUniCmdSmeshConfigSet` |
| `UNI_CMD_ID_RX_HDR_TRAN` | RX Header Trans | `UniCmdRxHdrTrans` |
| `UNI_CMD_ID_SER` | SER | `UniCmdSER` |
| `UNI_CMD_ID_TWT` | TWT | `UniCmdTwtAgrtUpdate`, `UniCmdTwtAgrtMgmt`, `UniCmdTwtMgmtFrameOffload` |
| `UNI_CMD_ID_REPT_MUAR` / `UNI_CMD_ID_NORM_MUAR` | MUAR | `UniCmdMuarConfigSet` |
| `UNI_CMD_ID_ECC_OPER` | ECC | `UniCmdCalculateECC` |
| `UNI_CMD_ID_RDD_ON_OFF_CTRL` | RDD/DFS | `UniCmdRddCtrl` + all DFS helpers |
| `UNI_CMD_ID_OFF_CH_SCAN_CTRL` | Off-Ch Scan | `UniCmdOffChScan` |
| `UNI_CMD_ID_SCSA` | SCSA | `UniCmdZeroLossEnable`, `UniCmdMacTxEnable`, `UniCmdWcidSkipTx` |
| `UNI_CMD_ID_GET_MAC_INFO` | Get MAC Info | `UniCmdGetTsfTime`, `UniCmdGetTsfDiffTime` |

### 5.2 静态注册表（TLV handler 表）

| 表格名 | 行号 | 元素个数 | 用途 |
|--------|------|---------|------|
| `UniCmdDevInfoTab` | L79-85 | 1 | DevInfo Active TLV handler |
| `UniCmdBssInfoTab` | L1437-1529 | ~10 | BSS Info 各 Feature TLV handler |
| `UniCmdStaRecTab` | L4564-4756 | ~24 | StaRec 各 Feature TLV handler |
| `UniCmdEDCATab` | L6216-6222 | 1 | EDCA AC TLV handler |
| `UniCmdBandCfgTab` | L7188-7279 | 17 | Band Config 各 Tag TLV handler（1 个 TBD）|
| `UniCmdWsysCfgTab` | L8165-8216 | 10 | WSYS Config 各 Tag TLV handler（1 个 TODO）|
| `UniCmdAccessRegTab` | L8520-8531 | 2 | Access Reg TLV handler |
| `UniCmdRxHdrTransTab` | L9429-9445 | 3 | RX Header Trans TLV handler |
| `UniCmdSerTab` | L9707-9728 | 4 | SER TLV handler |
| `UniCmdTxCmdDbgTab` | L11879-12005 | 24 | TX CMD Debug TLV handler |

---

## 六、整体架构观察

1. **统一命令框架**：所有函数遵循"Step 1~6"模式——计算大小、分配内存、填公共头、遍历 Tag handler、算真实大小、分片发送。

2. **分片机制**：当 `u4RealUseBufSize > cap->u4MaxInBandCmdLen` 时自动分片，每片携带 `total_frag`/`frag_num`/`seq`。

3. **TLV Handler 注册模式**：每个命令组对应一个静态 `UniCmdXxxTab`，将 feature bitmap 映射到 handler 函数和结构体大小。

4. **响应回调**：大多数 SET 命令使用 `UniCmdResultRsp` 作为通用响应 handler；QUERY 命令使用专用 event handler（`UniEventXXXHandler`）。

5. **区域1范围**：覆盖了 DEVINFO、BSSINFO、MLD、PeerMLD、STAREC、EDCA、Channel Switch、Band Config、WSYS Config、Access Reg、Power Control、3-Wire、SMESH、RX Header Trans、SER、TWT、MUAR、ECC、RDD/DFS、Off-Ch Scan、SCSA、Get MAC Info、TX CMD Debug 共 **23 个命令组**，约 93 个非静态 + 90 个静态函数。
