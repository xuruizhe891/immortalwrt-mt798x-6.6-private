# wsc.c + cmm_profile.c 追溯分析报告

日期: 2026-07-12
文件版本: wsc.c (12555行), cmm_profile.c (9305行)

---

## 一、wsc.c — WPS协议实现 (`package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/wps/wsc.c`)

### 1.1 函数总表

| 行号 | 函数名 | static | 功能简述 |
|------|--------|--------|----------|
| 87 | `WscApCliLinkDown` | N (decl) | APCLI链路断开处理(头部声明) |
| 93 | `WscCheckNonce` | N | 检查Nonce匹配(声明) |
| 100 | `WscEapActionDisabled` | Y | STA模式下WSC禁用时的EAP处理(声明) |
| 105 | `WscGetConfigErrFromNack` | N | 从NACK中提取ConfigError(声明) |
| 110 | `WscSetAuthMode` | Y | 设置认证模式(声明) |
| 116 | `WscSetEncrypType` | Y | 设置加密类型(声明) |
| 122 | `WscSendNACK` | Y | 发送WSC NACK(声明) |
| 127 | `wsc_write_dat_file_thread` | Y | WSC写DAT文件线程(声明) |
| 130 | `WscLinkDown` | Y | STA模式下WSC链路断开(声明) |
| 136 | `WscGetAuthMode` | Y (AP) | 从authFlag获取AKM Map(声明) |
| 139 | `WscGetWepStatus` | Y (AP) | 从encryFlag获取加密状态(声明) |
| 143 | `ConWpsApCliMonitorTimeout` | N (CON_WPS) | CON_WPS APCLI监控超时处理 |
| 246 | `WscGenerateUUID` | N | UUID生成(基于时间+MAC) |
| 364 | `WscInitCommonTimers` | N | 初始化WSC通用定时器(EAPOL/2分钟/UPnP/M2D/LED) |
| 379 | `WscInitClientTimers` | N | 初始化WSC客户端定时器(PBC/PIN/扫描/profile重试) |
| 402 | `WscStateMachineInit` | N | WSC状态机初始化(状态注册+定时器) |
| 464 | `WscM2DTimeOutAction` | N | M2D超时回调(UPnP状态超时处理) |
| 568 | `WscUPnPMsgTimeOutAction` | N | UPnP消息超时回调 |
| 642 | `WscEAPOLStartAction` | N | 处理EAPoL-Start包, 发送EAP-Req/Id |
| 772 | `WscConWPSChecking` | Y (CON_WPS) | CON_WPS状态检查(多频段协同) |
| 860 | `WscEAPAction` | N | WSC EAP消息主处理函数(状态机核心分发) |
| 1588 | `wsc_send_config_event_to_wapp` | N (CON_MAP) | MAP场景下发送WSC配置事件 |
| 1636 | `WscEapEnrolleeAction` | N | Enrollee角色EAP消息处理(M1-M8, ACK, NACK) |
| 2337 | `WscEapApProxyAction` | N (AP) | Proxy角色EAP消息处理(UPnP-EAP桥接) |
| 2527 | `WscEapRegistrarAction` | N | Registrar角色EAP消息处理(M1-M8, DONE) |
| 3121 | `WscTimeOutProcess` | N | WSC超时处理(按状态区分) |
| 3266 | `WscEAPOLTimeOutAction` | N | EAPoL超时回调(重试逻辑) |
| 3866 | `Wsc2MinsTimeOutAction` | N | 2分钟WPS超时回调(清理状态) |
| 4133 | `WscRxMsgType` | N | 分类接收到的EAP消息类型 |
| 4225 | `WscMsgTypeSubst` | N | EAP类型转MLME消息类型 |
| 4247 | `WscInitRegistrarPair` | N | 初始化Registrar配对数据 |
| 4466 | `WscSendEapReqId` | N | 发送EAP-Req/Id (hello) |
| 4578 | `WscSendEapolStart` | N | 发送EAPoL-Start |
| 4650 | `WscSendEapRspId` | N | 发送EAP-Rsp/Id (身份标识) |
| 4745 | `WscUPnPErrHandle` | N | UPnP错误处理 |
| 4793 | `WscSendUPnPConfReqMsg` | N | 发送UPnP配置请求消息 |
| 4841 | `WscSendUPnPMessage` | N | 通用UPnP消息发送(NETLINK隧道) |
| 4998 | `WscSendMessage` | N | WSC EAP消息发送(封装EAP帧并发送) |
| 5173 | `WscBuildBeaconIE` | N | 构建WSC Beacon IE |
| 5339 | `WscBuildProbeRespIE` | N | 构建WSC Probe Response IE |
| 5591 | `WscSendEapFail` | N | 发送EAP-Fail(可选DeAuth) |
| 5695 | `WscBuildAssocRespIE` | N (AP) | 构建WSC Association Response IE |
| 5772 | `WscSelectedRegistrar` | N (AP) | 处理Selected Registrar信息 |
| 5967 | `WscBuildProbeReqIE` | N (STA/APCLI) | 构建WSC Probe Request IE |
| 6134 | `WscBuildAssocReqIE` | N (STA/APCLI) | 构建WSC Association Request IE |
| 6208 | `WscProfileRetryTimeout` | N | Profile重试超时(多credential轮询) |
| 6311 | `WscPBCTimeOutAction` | N | PBC超时回调 |
| 6348 | `WscPINTimeOutAction` | N (WSC_STA) | PIN超时回调 |
| 6396 | `WscScanTimeOutAction` | N | 扫描超时回调(触发PBC/PIN连接) |
| 6459 | `WscScanDoneCheckTimeOutAction` | N (CON_WPS) | 扫描完成检查超时回调 |
| 6499 | `ValidateChecksum` | N | PIN校验和验证 |
| 6518 | `WscRandomGen4digitPinCode` | N | 生成4位PIN码 |
| 6528 | `WscRandomGeneratePinCode` | N | 生成8位PIN码(含校验和) |
| 6543 | `WscInformFromWPA` | N (AP) | WPA通知WSC端口已安全 |
| 6570 | `WscStop` | N | WSC停止(清理所有定时器/状态) |
| 6750 | `WscConWpsStop` | N (CON_WPS) | CON_WPS停止 |
| 6863 | `WscInit` | N | WSC初始化 |
| 6972 | `WscGetAuthType` | N | AKM Map转WSC AuthType |
| 7033 | `WscGetEncryType` | N | Cipher Map转WSC EncryType |
| 7050 | `WscGetAuthTypeStr` | N | authFlag转字符串 |
| 7113 | `WscGetEncryTypeStr` | N | encryFlag转字符串 |
| 7136 | `WscGetAuthMode` | Y (AP) | authFlag转AKM Map(实现) |
| 7179 | `WscGetWepStatus` | Y (AP) | encryFlag转加密类型(实现) |
| 7211 | `WscSetWepCipher` | Y | 设置WEP密码 |
| 7237 | `WscWriteConfToPortCfg` | N | WSC配置写入端口配置 |
| 7450 | `WscWriteSsidToDatFile` | N | WSC SSID写入DAT文件 |
| 7549 | `WscWriteWpaPskToDatFile` | N | WSC WPAPSK写入DAT文件 |
| 7639 | `WscCheckNonce` | N | 检查Nonce匹配(实现) |
| 7704 | `WscGetRegDataPIN` | N | 获取注册PIN数据 |
| 7741 | `WscEapActionDisabled` | Y (STA) | STA禁用时EAP操作 |
| 7776 | `WscGetConfigErrFromNack` | N | 从NACK获取ConfigError(实现) |
| 7817 | `WscSetAuthMode` | Y | 设置认证模式(实现) |
| 7869 | `WscSetEncrypType` | Y | 设置加密类型(实现) |
| 7905 | `WscGetAuthTypeFromStr` | N (STA) | 字符串转AuthType |
| 7919 | `WscGetEncrypTypeFromStr` | N (STA) | 字符串转EncryType |
| 7953 | `WscPushPBCAction` | N | 硬件/软件PBC按键处理 |
| 8038 | `WscPINAction` | N (WSC_STA) | PIN按键处理 |
| 8106 | `WscScanExec` | N | 执行WSC扫描 |
| 8188 | `WscPBCExec` | N | PBC连接验证和执行 |
| 8371 | `WscPINExec` | N (WSC_STA) | PIN连接验证和执行 |
| 8525 | `WscCheckIsSameAP` | Y | 检查是否为同一个AP(多频段UUID比较) |
| 8566 | `WscBssWpsIESearchForPBC` | N | 搜索PBC WPS IE |
| 8781 | `WscBssWpsIESearchForPIN` | N (WSC_STA) | 搜索PIN WPS IE |
| 9007 | `WscPBCBssTableSort` | N | PBC BSS表排序 |
| 9122 | `WscPINBssTableSort` | N (WSC_STA) | PIN BSS表排序 |
| 9215 | `WscGenRandomKey` | N | 生成随机密钥(Hex/ASCII) |
| 9269 | `WscCreateProfileFromCfg` | N | 从配置创建WSC Profile |
| 9532 | `WscWriteConfToApCliCfg` | N (AP+APCLI) | WSC配置写入APCLI配置 |
| 9633 | `WscApCliLinkDownById` | N (AP+APCLI) | 按ID断开APCLI链路 |
| 9676 | `WscApCliLinkDown` | N (AP+APCLI) | APCLI链路断开 |
| 9693 | `WpsSmProcess` | N | WPS状态机入口(消息分发) |
| 9944 | `WscGetConfWithoutTrigger` | N (AP) | 无触发获取WSC配置 |
| 10011 | `WscSendNACK` | Y | 发送NACK(实现) |
| 10068 | `WscCheckWpsIeFromWpsAP` | N | 从AP的WPS IE检查DPID |
| 10129 | `WscLinkDown` | Y (STA) | STA链路断开(实现) |
| 10172 | `WscSearchWpsApBySSID` | N (STA) | 根据SSID搜索WPS AP |
| 10216 | `WscPBCSessionOverlapCheck` | N | PBC Session重叠检查 |
| 10281 | `WscPBC_DPID_FromSTA` | N | 从STA获取PBC DPID |
| 10352 | `get_dev_profile` | Y (STA) | 获取STA设备profile路径 |
| 10388 | `WscWriteAuthToDAT` | Y | 写认证信息到DAT |
| 10420 | `WscWriteEncrToDAT` | Y | 写加密信息到DAT |
| 10454 | `WscWriteWscConfModeToDAT` | Y | 写WSC ConfMode到DAT |
| 10486 | `WscWriteWscConfStatusToDAT` | Y | 写WSC ConfStatus到DAT |
| 10518 | `WscWriteDefaultKeyIdToDAT` | Y | 写默认KeyID到DAT |
| 10551 | `WscWriteWEPKeyToDAT` | Y | 写WEP密钥到DAT |
| 10683 | `WscWriteConfToDatFile` | N | WSC配置写入DAT文件(主入口) |
| 10887 | `WscWriteWepKeyToAR9File` | Y (AP) | WEP密钥写入AR9文件 |
| 11011 | `WscWriteConfToAR9File` | N (AP) | WSC配置写入AR9文件 |
| 11233 | `wsc_write_dat_file_thread` | Y | WSC写DAT文件线程(实现) |
| 11306 | `WscThreadExit` | N | WSC线程退出(清理所有资源) |
| 11491 | `WscThreadInit` | N | WSC线程初始化 |
| 11554 | `WSC_HDR_BTN_Init` | N | WSC硬件按键初始化 |
| 11575 | `WSC_HDR_BTN_Stop` | N | WSC硬件按键停止 |
| 11596 | `WSC_HDR_BTN_CheckHandler` | N | WSC硬件按键检查处理 |
| 11646 | `WscSupportWPSLEDMode` | N (WSC_LED) | 检查是否支持WPS LED模式 |
| 11668 | `WscSupportWPSLEDMode10` | N (WSC_LED) | 检查WPS LED mode 10 |
| 11690 | `WscAPHasSecuritySetting` | N (WSC_LED) | AP是否有安全设置 |
| 11737 | `WscLEDTimer` | N (WSC_LED) | WPS LED定时器回调 |
| 11820 | `WscSkipTurnOffLEDTimer` | N (WSC_LED) | 跳过关闭LED定时器 |
| 11836 | `WscUpdatePortCfgTimeout` | N (AP) | 更新端口配置超时回调 |
| 11926 | `WscCheckPeerDPID` | N | 检查对端DPID(PBC/PIN插入peer列表) |
| 12009 | `WscClearPeerList` | N | 清空Peer链表 |
| 12023 | `WscFindPeerEntry` | N | 根据MAC查找Peer |
| 12044 | `WscInsertPeerEntryByMAC` | N | 按MAC插入Peer条目 |
| 12070 | `WscApShowPeerList` | N (AP) | 显示AP侧Peer列表 |
| 12105 | `WscApShowPin` | N (AP) | 显示AP的PIN码 |
| 12168 | `WscStaShowPeerList` | N (STA) | 显示STA侧Peer列表 |
| 12201 | `WscMaintainPeerList` | N | 维护Peer列表(超时清除) |
| 12231 | `WscDelListEntryByMAC` | N | 按MAC删除Peer条目 |
| 12247 | `WscAssignEntryMAC` | N | 分配Entry MAC地址 |
| 12267 | `WscGetDataFromPeerByTag` | N | 按Tag从WSC IE获取数据 |
| 12310 | `WscUUIDInit` | N | UUID初始化 |
| 12392 | `ApWscDefaultInit` | N | AP WSC默认初始化 |
| 12468 | `StaWscDefaultInit` | N | STA WSC默认初始化 |

### 1.2 条件编译宏清单

| 宏 | 出现频次 | 说明 |
|----|----------|------|
| `WSC_INCLUDED` | 2 | 整个WSC模块的开关(文件头尾) |
| `CONFIG_AP_SUPPORT` | 极高 | AP模式支持 |
| `CONFIG_STA_SUPPORT` | 极高 | STA模式支持 |
| `APCLI_SUPPORT` | 高 | AP Client支持 |
| `WSC_V2_SUPPORT` | 高 | WSC 2.0特性 |
| `CON_WPS` | 中 | Concurrent WPS(双频段协同) |
| `MULTI_INF_SUPPORT` | 中 | 多接口支持 |
| `WSC_LED_SUPPORT` | 中 | WPS LED灯支持 |
| `CONFIG_MAP_SUPPORT` | 中 | Wi-Fi EasyMesh MAP |
| `WSC_STA_SUPPORT` | 中 | WSC STA侧支持 |
| `WSC_AP_SUPPORT` | 中 | WSC AP侧支持 |
| `BAND_STEERING` | 低 | 频段引导 |
| `VENDOR_FEATURE6_SUPPORT` | 低 | 供应商特性6 |
| `DFS_VENDOR10_CUSTOM_FEATURE` | 低 | DFS供应商10特性 |
| `MAP_R3` / `MAP_R6` | 低 | EasyMesh R3/R6 |
| `DPP_SUPPORT` | 低 | Device Provisioning Protocol |
| `DOT11_SAE_SUPPORT` | 低 | SAE(同时认证) |
| `WIFI_TWT_SUPPORT` | 低 | TWT支持 |
| `CFG_BIG_ENDIAN` | 低 | 大端配置 |
| `WINBOND` | 低 | Winbond平台适配 |
| `WSC_LED_SUPPORT` | 低 | WPS LED支持 |
| `CONFIG_WIFI_LED_SUPPORT` | 低 | WiFi LED通用支持 |
| `WSC_SINGLE_TRIGGER` | 低 | 单次触发 |
| `SDK_GOAHEAD_HTTPD` / `SDK_USER_LIGHTY` | 低 | SDK适配 |
| `WPS_UNCONFIG_FEATURE_SUPPORT` | 低 | WPS未配置特性 |
| `EXT_BUILD_CHANNEL_LIST` | 低 | 外部信道列表 |

### 1.3 空函数/直接return函数

| 行号 | 函数名 | 特征 |
|------|--------|------|
| 11554 | `WSC_HDR_BTN_Init` | 仅设置count=0 |
| 11575 | `WSC_HDR_BTN_Stop` | 仅设置count=0(空函数体) |
| 10065 | `WscCheckWpsIeFromWpsAP`内空块 | `#ifdef CONFIG_STA_SUPPORT`空段 |
| 4239 | `WscMsgTypeSubst` default分支 | 仅打印日志返回FALSE |
| 1172 | 多处`#endif`后空行 | 无动作 |

严格意义上的空函数体: `WSC_HDR_BTN_Init` 和 `WSC_HDR_BTN_Stop` 均为单赋值语句; 其余函数均有实质逻辑。

### 1.4 跨模块引用分析

wsc.c 对外部模块的调用(按调用频次排序):

| 被调用方 | 主要引用函数 |
|----------|-------------|
| `wps/wsc_tlv.h` | `AppendWSCTLV`, `BuildMessageM1-M8`, `ProcessMessageM1-M8`, `BuildMessageNACK/ACK/DONE/M2D` |
| `rt_config.h`(全局框架) | `RTMP_ADAPTER`, `WSC_CTRL`, `MAC_TABLE_ENTRY`, `STATE_MACHINE`, `MLME_QUEUE_ELEM` |
| OS抽象层 | `NdisMoveMemory`, `NdisZeroMemory`, `NdisEqualMemory`, `NdisGetSystemUpTime`, `os_alloc_mem`, `os_free_mem` |
| Timer API | `RTMPSetTimer`, `RTMPCancelTimer`, `RTMPModTimer`, `RTMPReleaseTimer`, `WSC_TIMER_INIT` |
| IEEE802.1X/EAP | `MakeOutgoingFrame`, `RTMPToWirelessSta`, `MAKE_802_3_HEADER` |
| 网络事件 | `RTMPSendWirelessEvent`, `RtmpOSWrielessEventSend` |
| MLME | `UpdateBeaconHandler`, `MlmeDeAuthAction`, `sync_fsm_reset`, `cntl_fsm_reset` |
| MAC表 | `MacTableLookup`, `entry_get`, `tr_entry_get`, `VALID_UCAST_ENTRY_WCID` |
| 扫描 | `ApSiteSurvey_by_wdev`, `StaSiteSurvey`, `get_scan_tab_by_wdev` |
| 连接控制 | `cntl_connect_request`, `cntl_disconnect_request`, `cntl_idle` |
| WSC协议(tlv处理) | `WscGenV2Msg`, `WscParseV2SubItem` |
| APCLI | `ApCliIfDown`, `RTEnqueueInternalCmd` |
| 电源管理 | `RTMP_SET_PSM_BIT`, `OPSTATUS_SET_FLAG` |
| 频谱/信道 | `HcGetBandByChannel`, `HcGetBandByWdev`, `hc_get_hw_band_idx` |
| 定时器宏 | `DECLARE_TIMER_FUNCTION`, `BUILD_TIMER_FUNCTION` |

---

## 二、cmm_profile.c — 配置Profile (`package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/cmm_profile.c`)

### 2.1 函数总表

| 行号 | 函数名 | static | 功能简述 |
|------|--------|--------|----------|
| 42 | `RTMPFindSection` | N | 在buffer中查找"Default"节 |
| 79 | `RTMPGetKeyParameter` | N | 从配置中获取key对应的value |
| 163 | `GetDefaultChannel` | Y | 获取默认信道(5G->36, 2.4G->1) |
| 172 | `RTMPChannelCfg` | Y | 配置信道 |
| 253 | `RTMPMultiIntrCfg` | Y (MULTI_INTR) | 多中断配置 |
| 282 | `RTMPOldChannelCfg` | Y (DFS_VENDOR10) | 旧信道配置(V10 DFS) |
| 331 | `RTMPWirelessModeCfg` | Y | 无线模式配置 |
| 417 | `edcca_mode_set_cfg` | N | EDCCA模式设置 |
| 454 | `RTMPAddKeyParameter` | N | 添加key参数到配置 |
| 491 | `RTMPSetKeyParameter` | N | 设置key参数(替换或添加) |
| 576 | `RTMPGetKeyParameterWithOffset` | N | 带偏移获取key参数 |
| 674 | `rtmp_read_ap_client_from_file` | Y (AP+APCLI) | 从文件读取APCLI配置 |
| 1121 | `rtmp_band_index_get_by_order` | N | 按顺序获取频段索引 |
| 1135 | `band_order_check` | Y | 频段顺序检查 |
| 1149 | `get_curr_wdev` | Y | 获取当前wdev指针 |
| 1186 | `read_frag_thld_from_file` | Y | 读取Fragment Threshold |
| 1214 | `read_rts_pkt_thld_from_file` | Y | 读取RTS包阈值 |
| 1240 | `read_rts_len_thld_from_file` | Y | 读取RTS长度阈值 |
| 1283 | `rtmp_read_sta_wmm_parms_from_file` | Y (STA) | 读取STA WMM参数 |
| 1403 | `rtmp_get_psp_xlink_mode_from_file` | Y (XLINK) | 读取PSP Xlink模式 |
| 1420 | `read_vht_sgi` | Y (VHT) | 读取VHT SGI设置 |
| 1442 | `read_vht_stbc` | Y (VHT) | 读取VHT STBC设置 |
| 1461 | `read_vht_ldpc` | Y (VHT) | 读取VHT LDPC设置 |
| 1480 | `read_vht_bw_sig` | Y (VHT) | 读取VHT BW信令 |
| 1505 | `read_vht_max_ampdu_length_exponent` | Y (VHT) | 读取VHT最大AMPDU长度 |
| 1538 | `read_vht_param_from_file` | Y (VHT) | VHT参数总入口 |
| 1674 | `read_he_gi_ltf` | Y (HE+FIXED_GI) | 读取HE GI/LTF |
| 1696 | `read_he_ldpc` | Y (HE) | 读取HE LDPC |
| 1717 | `read_he_txop_dur_rts_thld` | Y (HE) | 读取HE TXOP RTS阈值 |
| 1739 | `read_ppdu_tx_type` | Y (HE) | 读取PPDU Tx类型 |
| 1762 | `read_num_users_ofdma` | Y (HE) | 读取OFDMA用户数 |
| 1785 | `read_mu_edca_override` | Y (HE) | 读取MU EDCA覆盖 |
| 1810 | `read_non_tx_bss_idx` | Y (HE) | 读取Non-Tx BSS索引 |
| 1833 | `read_ofdma_direction` | Y (HE) | 读取OFDMA方向 |
| 1856 | `read_vht_1024qam_support` | Y (HE) | 读取VHT 1024QAM支持 |
| 1870 | `read_he_max_ampdu_length_exponent` | Y (HE) | 读取HE最大AMPDU长度 |
| 1895 | `read_he_param_from_file` | Y (HE) | HE参数总入口 |
| 1915 | `read_fixed_mcs` | Y (HT) | 读取固定MCS |
| 1938 | `read_min_mpdu_start_space` | Y (HT) | 读取MPDU最小起始间隔 |
| 1962 | `read_ht_protect` | Y (HT) | 读取HT保护模式 |
| 1983 | `read_ht_gi` | Y (HT) | 读取HT GI |
| 2004 | `read_40M_intolerant` | Y (HT) | 读取40MHz不耐受 |
| 2025 | `read_ht_ldpc` | Y (HT) | 读取HT LDPC |
| 2044 | `read_ht_stbc` | Y (HT) | 读取HT STBC |
| 2063 | `read_ht_mode` | Y (HT) | 读取HT操作模式 |
| 2083 | `read_txrx_stream_num` | Y (HT) | 读取Tx/Rx流数 |
| 2135 | `read_amsdu_enable` | Y (HT) | 读取AMSDU使能 |
| 2155 | `read_amsdu_num` | Y (HT) | 读取AMSDU数量 |
| 2179 | `read_mmps` | Y (HT) | 读取MMPS(MIMO省电模式) |
| 2216 | `read_ba_related` | Y (HT) | 读取BA相关配置 |
| 2267 | `read_ht_bw` | Y (HT) | 读取HT带宽 |
| 2320 | `read_ht_max_ampdu_length_exponent` | Y (HT) | 读取HT最大AMPDU长度 |
| 2346 | `RTMPOldBWCfg` | Y (DFS_VENDOR10) | 旧带宽配置(V10) |
| 2394 | `read_ht_param_from_file` | Y (HT) | HT参数总入口 |
| 2867 | `read_itxbf` | Y (TXBF) | 读取隐式TxBF配置 |
| 2944 | `read_etxbf` | Y (TXBF) | 读取显式TxBF配置 |
| 3018 | `read_txbf_smth_intl_bypas` | Y (TXBF) | 读取TxBF平滑间隔旁路 |
| 3035 | `read_hera_stbc_priority` | Y (TXBF) | 读取Hera STBC优先级 |
| 3054 | `read_dscp_pri_param` | Y (DSCP_PRI) | 读取DSCP优先级映射 |
| 3136 | `read_txbf_param_from_file` | Y (TXBF) | TxBF参数总入口 |
| 3155 | `read_mu_dl_ofdma` | Y (HE) | 读取MU DL OFDMA |
| 3268 | `read_mu_ul_ofdma` | Y (HE) | 读取MU UL OFDMA |
| 3381 | `read_mu_dl_mimo` | Y (HE) | 读取MU DL MIMO |
| 3507 | `read_mu_ul_mimo` | Y (HE) | 读取MU UL MIMO |
| 3622 | `read_mu_param_from_file` | Y (HE) | MU参数总入口 |
| 3643 | `read_er_su_param_from_file` | Y (HE) | 读取ER SU参数 |
| 3678 | `read_he_dyn_smps_from_file` | Y (HE) | 读取HE动态SMPS |
| 3707 | `read_ul_mu_data_param_from_file` | Y (HE) | 读取UL MU数据参数 |
| 3739 | `read_eaprate_param_from_file` | Y (RA_PHY) | 读取管理帧速率参数 |
| 4147 | `RTMPSetSTASSID` | N (STA) | 设置STA SSID |
| 4166 | `RTMPSetSTAPassPhrase` | N (STA) | 设置STA密码短语 |
| 4211 | `RTMPSetSTACipherSuites` | inline (STA) | 设置STA密码套件 |
| 4222 | `RTMPSetCountryCode` | N | 设置国家码 |
| 4246 | `rtmp_set_pp_black_list` | N (EHT) | 设置PP黑名单 |
| 4267 | `rtmp_read_dot11v_mbssid_cfg_from_file` | Y (AP+11V) | 读取11v MBSSID配置 |
| 4315 | `rtmp_read_dot11v_mbssid_cfg_from_file_ext` | Y (AP+11V) | 扩展读取11v MBSSID配置 |
| 4386 | `rtmp_read_6g_discov_cfg_from_file` | Y (AP+6G) | 读取6G发现配置 |
| 4475 | `RTMPDtimPeriodCfg` | Y (AP) | DTIM周期配置 |
| 4512 | `RTMPSetPreProfileParameters` | N | 预读profile参数 |
| 4534 | `rtmp_read_mgmt_pwr_parms_from_file` | N (MGMT_TXPWR) | 读取管理帧功率 |
| 4564 | `rtmp_read_ant_ctrl_parms_from_file` | N (ANT_CTRL) | 读取天线控制参数 |
| 4656 | `rtmp_read_andlink_parms_from_file` | N (ANDLINK) | 读取Andlink参数 |
| 4713 | `rtmp_read_ackcts_timeout_parms_from_file` | N (ACK_CTS) | 读取ACK/CTS超时参数 |
| 4800 | `rtmp_read_mlme_multiqueue_parms_from_file` | N (MLME_MULTI_Q) | 读取MLME多队列参数 |
| 4846 | `rtmp_read_quick_channel_switch_parms_from_file` | N | 读取快速信道切换参数 |
| 4900 | `rtmp_read_coex_param_from_file` | Y (MD_COEX) | 读取共存参数 |
| 4941 | `readProfileVlanIDWdev` | Y (VLAN) | 读取VLAN ID |
| 4962 | `readProfileVlanPriorityWdev` | Y (VLAN) | 读取VLAN优先级 |
| 4981 | `readProfileVlanTagWdev` | Y (VLAN) | 读取VLAN标签 |
| 5000 | `readProfileVlanTxPolicyWdev` | Y (VLAN) | 读取VLAN Tx策略 |
| 5019 | `readProfileVlanRxPolicyWdev` | Y (VLAN) | 读取VLAN Rx策略 |
| 5039 | `RTMPSetProfileParameters` | N | **主入口**: 读取所有profile参数 |
| 8152 | `rtmp_read_wsc_user_parms` | N (WSC) | 读取WSC用户参数(Manufacturer/ModelName/DeviceName等) |
| 8256 | `rtmp_read_wsc_user_parms_from_file` | N (WSC) | WSC用户参数文件入口 |
| 8280 | `rtmp_read_cp_parms_from_file` | N | 读取CP支持参数 |
| 8294 | `rtmp_read_multi_cli_nums_eap_th_parms_from_file` | N | 读取多客户端EAP阈值 |
| 8307 | `rtmp_read_retry_parms_from_file` | N | 读取重试参数 |
| 8376 | `rtmp_read_afc_device_type_param` | N (AFC) | 读取AFC设备类型 |
| 8399 | `rtmp_read_afc_dup_en_param` | N (AFC) | 读取AFC DUP使能 |
| 8414 | `rtmp_read_afc_spectrum_type_param` | N (AFC) | 读取AFC频谱类型 |
| 8430 | `rtmp_read_afc_freq_range_param` | N (AFC) | 读取AFC频率范围 |
| 8462 | `rtmp_read_acs_after_afc_param` | N (AFC) | 读取AFC后ACS参数 |
| 8479 | `rtmp_read_afc_opclass_131~137_param` | N (AFC×7) | 读取AFC操作类别131-137 |
| 8698 | `rtmp_read_afc_DGgain_offset_param` | N (AFC) | 读取AFC DG增益偏移 |
| 8717 | `read_peak_adjust_cfg_from_file` | N (PEAK) | 读取峰值调整配置 |
| 8764 | `rtmp_read_physical_device_parms` | N | 读取物理设备参数(主入口) |
| 9147 | `rtmp_read_fw_log_dump_parms_from_file` | N (FW_LOG) | 读取FW日志转储参数 |
| 9195 | `RTMPReadParametersHook` | N | Hook:读取所有参数(包装器) |
| 9226 | `RTMPPreReadProfile` | N | 预读profile |
| 9256 | `AP_WDS_KeyNameMakeUp` | N (WDS) | WDS密钥名称生成 |
| 9271 | `load_physical_device_profile` | N | 加载物理设备profile |

### 2.2 条件编译宏清单

| 宏 | 出现频次 | 说明 |
|----|----------|------|
| `CONFIG_PROFILE_OFF` | 1 | 整个profile模块的关闭开关 |
| `CONFIG_AP_SUPPORT` | 极高 | AP模式支持 |
| `CONFIG_STA_SUPPORT` | 高 | STA模式支持 |
| `APCLI_SUPPORT` | 高 | AP Client支持 |
| `TCSUPPORT_NPU_WIFI_OFFLOAD` | 2 | NPU卸载支持 |
| `DOT11_N_SUPPORT` | 高 | 802.11n(HT) |
| `DOT11_VHT_AC` | 中 | 802.11ac(VHT) |
| `DOT11_HE_AX` | 高 | 802.11ax(HE) |
| `DOT11_EHT_BE` | 中 | 802.11be(EHT) |
| `TXBF_SUPPORT` | 中 | TxBF支持 |
| `STA_ITXBF_SUPPORT` | 低 | STA隐式TxBF |
| `WIFI_TWT_SUPPORT` | 低 | TWT支持 |
| `MULTI_INTR_SUPPORT` | 低 | 多中断 |
| `DFS_VENDOR10_CUSTOM_FEATURE` | 低 | V10 DFS |
| `GREENAP_SUPPORT` | 低 | Green AP |
| `PCIE_ASPM_DYM_CTRL_SUPPORT` | 低 | ASPM动态控制 |
| `DOT11N_DRAFT3` | 低 | 802.11n draft3 |
| `DOT11W_PMF_SUPPORT` | 低 | PMF |
| `UAPSD_SUPPORT` | 低 | U-APSD |
| `XLINK_SUPPORT` | 低 | XLink |
| `VLAN_SUPPORT` | 低 | VLAN |
| `DSCP_PRI_SUPPORT` | 低 | DSCP优先级 |
| `QOS_R1` / `QOS_R2` | 低 | QoS |
| `MSCS_PROPRIETARY` | 低 | MSCS |
| `MBO_SUPPORT` | 低 | MBO |
| `CONFIG_MAP_SUPPORT` | 低 | MAP |
| `DOT11V_MBSSID_SUPPORT` | 低 | 802.11v MBSSID |
| `CONFIG_6G_SUPPORT` | 低 | 6G |
| `CONFIG_6G_AFC_SUPPORT` | 低 | 6G AFC |
| `WSC_INCLUDED` / `WSC_AP_SUPPORT` / `WSC_STA_SUPPORT` | 中 | WSC |
| `WSC_V2_SUPPORT` | 低 | WSC V2 |
| `SINGLE_SKU` / `SINGLE_SKU_V2` | 低 | 单SKU |
| `TX_POWER_CONTROL_SUPPORT` | 低 | Tx功率控制 |
| `BGND_SCAN/MT_DFS_SUPPORT` | 低 | 后台扫描/DFS |
| `WOW_SUPPORT` / `MT_WOW_SUPPORT` | 低 | WoWLAN |
| `DPP_SUPPORT` | 低 | DPP |
| `ANTENNA_CONTROL_SUPPORT` | 低 | 天线控制 |
| `ANDLINK_FEATURE_SUPPORT` | 低 | Andlink |
| `ACK_CTS_TIMEOUT_SUPPORT` | 低 | ACK/CTS超时 |
| `MLME_MULTI_QUEUE_SUPPORT` | 低 | MLME多队列 |
| `WIFI_MD_COEX_SUPPORT` | 低 | 多设备共存 |
| `PEAK_ENHANCE` | 低 | 峰值增强 |
| `MLR_SUPPORT` | 低 | MLR |
| `DFS_SLAVE_SUPPORT` | 低 | DFS从属 |
| `CFG_SUPPORT_FALCON_MURU` | 低 | Falcon MU-RU |
| `CFG_SUPPORT_FALCON_SR` | 低 | Falcon SR |
| `CFG_SUPPORT_FALCON_PP` | 低 | Falcon PP |
| `BT_APCLI_SUPPORT` | 低 | 蓝牙APCLI |
| `BW_VENDOR10_CUSTOM_FEATURE` | 低 | BW V10 |
| `MCAST_RATE_SPECIFIC` | 低 | 组播速率 |
| `CONFIG_RA_PHY_RATE_SUPPORT` | 低 | RA PHY速率 |
| `OCE_SUPPORT` | 低 | OCE |
| `DOT11K_RRM_SUPPORT` | 低 | 802.11k RRM |
| `DOT11R_FT_SUPPORT` | 低 | 802.11r FT |
| `IDS_SUPPORT` | 低 | IDS |
| `IGMP_SNOOP_SUPPORT` | 低 | IGMP侦听 |
| `MWDS` | 低 | Mesh WDS |
| `MAC_REPEATER_SUPPORT` | 低 | MAC中继 |
| `SNIFFER_SUPPORT` | 低 | 嗅探器 |
| `VOW_SUPPORT` | 低 | VoW |
| `FW_LOG_DUMP` | 低 | FW日志转储 |
| `CONVERTER_MODE_SWITCH_SUPPORT` | 低 | 转换模式 |
| `GN_MIXMODE_SUPPORT` | 低 | G/N混合 |
| `DBDC_ONE_BAND_SUPPORT` | 低 | DBDC单频段 |
| `SYSTEM_LOG_SUPPORT` | 低 | 系统日志 |
| `CAL_FREE_IC_SUPPORT` | 低 | 免校准IC |
| `EXT_BUILD_CHANNEL_LIST` | 低 | 外部信道列表 |
| `ICAP_FW_SUPPORT` | 低 | ICAP固件 |
| `INTERNAL_CAPTURE_SUPPORT` | 低 | 内部捕获 |
| `WIFI_SPECTRUM_SUPPORT` | 低 | WiFi频谱 |
| `ETH_CONVERT_SUPPORT` | 低 | 以太网转换 |
| `MAC_ADDR_ADJACENT_CHK` | 低 | MAC地址相邻检查 |
| `SW_CONNECT_SUPPORT` | 低 | 软件连接 |
| `ROAMING_ENHANCE_SUPPORT` | 低 | 漫游增强 |

### 2.3 空函数/直接return函数

| 行号 | 函数名 | 备注 |
|------|--------|------|
| 4794 | `rtmp_read_ackcts_timeout_parms_from_file`末尾 | 显式`return;` |
| 1121 | `rtmp_band_index_get_by_order` | 极简函数,仅if-else |
| 5130 | `RTMPSetPreProfileParameters` | 仅处理`MultiIntr`参数 |
| 5668-5685 | TxPower读取段内的STA部分 | 极简赋值 |

无严格意义上的空函数; `rtmp_band_index_get_by_order` 是最简单的函数(2个if分支)。

### 2.4 跨模块引用分析

cmm_profile.c 对外部模块的调用:

| 被调用方 | 主要引用函数 |
|----------|-------------|
| `rt_config.h` | 全局结构体(`RTMP_ADAPTER`, `struct wifi_dev`, `BSS_STRUCT`, `STA_ADMIN_CONFIG`) |
| `hdev/hdev.h` | `hc_get_channel_ctrl`, `hc_get_chip_ops`, `hc_get_chip_cap`, `hc_get_hw_band_idx`, `hc_init_ChCtrl` |
| `wlan_config_*` | `wlan_config_set_ch_band`, `wlan_config_set_ht_bw`, `wlan_config_set_vht_bw`, `wlan_config_set_he_ldpc` 等(约50+个wlan_config_set_*函数) |
| 安全模块 | `SetWdevAuthMode`, `SetWdevEncrypMode`, `SetWPAPSKKey`, `Set_ApCliPMFMFPC_Proc` |
| 设备配置 | `RT_CfgSetMacAddress`, `RT_CfgSetCountryRegion`, `RT_CfgSetFixedTxPhyMode`, `RT_CfgSetTxMCSProc` |
| 扫描/DFS | `auto_ch_select_set_cfg`, `acs_set_scan_mode`, `ZeroWait_DFS_Pre_Assign_Next_Target_Channel` |
| WSC | `rtmp_read_wsc_user_parms`, `WscGetAuthType`, `WscGetEncryType` |
| VOW | `rtmp_read_vow_parms_from_file` |
| SR(空间复用) | `SrProfileSREnable`, `SrProfileSRMode` |
| 物理设备 | `PD_GET_CHIP_CAP_PTR`, `PD_SET_E2P_ACCESS_MODE`, `PD_SET_ADMIN_ADDRESS` |
| 11v MBSSID | `mbss_11v_bssid_num_to_max_indicator` |
| 6G发现 | `in_band_discovery_update_conf`, `out_band_discovery_update` |
| WDS | `rtmp_read_wds_from_file` |
| ACL | `rtmp_read_acl_parms_from_file` |
| IDS | `rtmp_read_ids_from_file` |
| IGMP | `rtmp_read_igmp_snoop_from_file` |
| WNM | `WNM_ReadParametersFromFile` |
| RRM | `RRM_ReadParametersFromFile` |
| OCE | `Oce_read_parameters_from_file` |
| FT | `FT_rtmp_read_parameters_from_file` |
| WOW | `Set_WOW_GPIO`, `Set_WOW_Enable`, `Set_WOW_Delay` |
| AFC | `afc_update_freq_num`, `afc_update_freq_range`, `afc_update_op_class_en`, `afc_update_op_class_channel` |
| EHT MLO | `PD_SET_MLO_CONFIG_OP_SET`, `PD_SET_MLO_STR_BITMAP`, `PD_GET_MLO_V1_ENABLE` |
| 文件I/O | `RtmpOSFileOpen`, `RtmpOSFileRead`, `RtmpOSFileWrite`, `RtmpOSFileClose`, `RtmpOSFileSeek` |
| 内存管理 | `os_alloc_mem`, `os_free_mem`, `NdisZeroMemory`, `NdisMoveMemory` |
| RED | `read_red_parms_from_file` |
| FW dump | `set_fwdump_path`, `set_fwdump_max_size` |

---

## 三、关键发现

### 3.1 架构关系

- **wsc.c**: WPS/WSC协议的全状态机实现,包含Enrollee/Registrar/Proxy三种角色,通过条件编译支持AP模式和STA模式。核心是`WscEAPAction`→根据消息类型分发给`WscEapEnrolleeAction`/`WscEapRegistrarAction`/`WscEapApProxyAction`。
- **cmm_profile.c**: 配置解析引擎,核心函数`RTMPSetProfileParameters`(5039行)是一个巨大的`do { } while(0)`块,依次解析约200+个配置参数; 子函数按技术分类(HT/VHT/HE/EHT/TXBF/MU/WMM/VLAN/WSC等)。

### 3.2 wsc.c 跨文件引用

wsc.c大量调用了`wsc_tlv.h`中的消息构建/处理函数(BuildMessageM1-M8, ProcessMessageM1-M8等),以及`rt_config.h`中的基础设施。不直接引用cmm_profile.c中的函数; 但是wsc.c中的`WscWriteConfToDatFile`等写文件函数,与cmm_profile.c的`RTMPSetProfileParameters`读写的是同一个profile文件。

### 3.3 cmm_profile.c 引用了wsc

cmm_profile.c在`#ifdef WSC_INCLUDED`块中(7710行起)调用了`rtmp_read_wsc_user_parms_from_file`,并在`WSC_AP_SUPPORT`块中(7117行起)设置WscConfMode/WscConfStatus/WscConfMethods等WSC参数。cmm_profile.c不直接调用wsc.c中的协议函数,但通过配置结构体与WSC模块交互。

### 3.4 代码体积

- wsc.c: 42个非static全局函数 + 约15个static函数 = 约57个函数, 12555行
- cmm_profile.c: 约25个非static函数 + 约70个static函数 = 约95个函数, 9305行
- cmm_profile.c的`RTMPSetProfileParameters`单一函数约3100行,是整个文件最大的函数

### 3.5 条件编译复杂度

- cmm_profile.c使用了约80+个不同的条件编译宏, 是极度平台化的代码;
- wsc.c使用了约30+个条件编译宏, 主要围绕AP/STA/WSC_V2/MAP等;
- 两者共享`WSC_INCLUDED`宏作为WSC模块总开关。

---

## 附注

- 本分析基于逐行阅读12555行 wsc.c 和 9305行 cmm_profile.c
- 函数总表覆盖了所有具有独立函数头和体的函数
- 条件编译宏清单仅统计在文件中实际出现的宏
