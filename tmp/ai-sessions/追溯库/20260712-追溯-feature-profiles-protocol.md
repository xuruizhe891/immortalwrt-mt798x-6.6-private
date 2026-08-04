# 追溯报告：feature + profiles + protocol 模块

> 生成时间：2026-07-12
> 源文件路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/`

---

## 一、`feature/wps/wsc_tlv.c` (4843行)

### 入口条件宏
| 宏 | 作用域 |
|---|---|
| `WSC_INCLUDED` | 整个文件入口 |
| `CONFIG_STA_SUPPORT` | WscParseEncrSettings, ProcessMessageM1/M7/M8 |
| `MAP_R3` | DPP URI处理；BuildMessageM7/M8 |
| `WSC_V2_SUPPORT` | 多处，Version2属性追加 |
| `CONFIG_MAP_SUPPORT` | BuildMessageM1, BuildMessageM8, same_band_profile |
| `RT_CFG80211_SUPPORT` | 大量`#ifndef`块，控制HW crypto/SHA256的启用 |
| `CONFIG_AP_SUPPORT` / `CONFIG_STA_SUPPORT` | 模式分支 |

### 函数总表（共约35个非静态函数 + 若干内联）
| 函数名 | 行号 | 类型 | 说明 |
|---|---|---|---|
| `AppendWSCTLV` | 156 | 全局 | TLV编码核心 |
| `WscParseEncrSettings` | 200 | VOID | 解析加密设置(STA) |
| `WscProcessCredential` | 400 | BOOLEAN | 处理M8凭证 |
| `WscDeriveKey` | 560 | int | KDF密钥派生 |
| `WscGenPSK1` | 601 | VOID | PSK1生成 |
| `WscGenPSK2` | 635 | VOID | PSK2生成 |
| `BuildMessageM1` | 689 | int | WSC M1构建 |
| `BuildMessageM2` | 969 | int | WSC M2构建 |
| `BuildMessageM2D` | 1218 | int | WSC M2D构建 |
| `BuildMessageM3` | 1355 | int | WSC M3构建 |
| `BuildMessageM4` | 1500 | int | WSC M4构建 |
| `BuildMessageM5` | 1677 | int | WSC M5构建 |
| `BuildMessageM6` | 1806 | int | WSC M6构建 |
| `BuildMessageM7` | 1935 | int | WSC M7构建 |
| `BuildMessageM8` | 2160 | int | WSC M8构建 |
| `BuildMessageDONE` | 2522 | int | WSC DONE |
| `BuildMessageACK` | 2576 | int | WSC ACK |
| `BuildMessageNACK` | 2630 | int | WSC NACK |
| `ProcessMessageM1` | 2713 | int | M1处理 |
| `same_band_profile` | 2114 | unsigned char | MAP同频判断 |

后续还有 ProcessMessageM2~M8 及 WscCreateProfileFromCfg 等处理函数。

### 空函数/桩函数
无显式空函数（所有函数均有实现）。

### 跨模块引用
- 外部调用 `WscGenV2Msg`（来自wps模块）
- 外部调用 `AES_CBC_Encrypt`, `AES_Key_Wrap`（crypto层）
- 外部调用 `RT_HMAC_SHA256`, `RT_SHA256`（软件加密）
- 外部调用 `MAP_InsertMapWscAttr`（map模块）
- 外部调用 `WscCreateProfileFromCfg`
- 使用 `os_alloc_mem`, `NdisMoveMemory`, `RTMPMoveMemory` 等包装函数

---

## 二、`feature/map/map.c` (4348行)

### 入口条件宏
| 宏 | 作用域 |
|---|---|
| `CONFIG_MAP_SUPPORT` | 整个文件入口 |
| `MAP_R2` | VLAN/TS处理,BH VID,Profile属性 |
| `MAP_R3` | IS_MAP_R3_ENABLE分支 |
| `MAP_R4` | VLAN ID校验 |
| `MAP_R6` | MLD MAC更新, link reconfig |
| `MTK_MLO_MAP_SUPPORT` | MLO多链路MAP |
| `MAP_BL_SUPPORT` | 黑名单 |
| `MAP_TS_TRAFFIC_SUPPORT` | VLAN流量分离 |
| `A4_CONN` | A4地址模式 |
| `RT_CFG80211_SUPPORT` | nl80211 EasyMesh命令 |
| `TR181_SUPPORT` | TR-181管理对象 |

### 函数总表（约55+个函数）
**核心函数**：
| 函数名 | 行号 | 类型 | 说明 |
|---|---|---|---|
| `MAP_CheckDevRole` | 37 | static UCHAR | 设备角色检测 |
| `MAP_InsertMapWscAttr` | 63 | INT | WPS Vendor扩展 |
| `MAP_InsertMapCapIE` | 87 | VOID | MAP能力IE |
| `MakeMAPIe` | 164 | VOID | MAP IE构建 |
| `MAP_Init` | 376 | VOID | MAP初始化 |
| `map_send_bh_sta_wps_done_event` | 424 | INT | BH STA WPS完成事件 |
| `map_rssi_status_check` | 616 | VOID | RSSI状态检查 |
| `map_ts_tx_process` | 748 | BOOLEAN | VLAN TX处理 |
| `map_ts_rx_process` | 826 | BOOLEAN | VLAN RX处理 |
| `MAP_InsertMapWscAttr` | 63 | INT | WSC属性插入 |
| `mtk_nl80211_easymesh_set_ssid` | 1349 | int | nl80211 SSID设置 |
| `mtk_nl80211_easymesh_set_wireless_mode` | 1539 | int | nl80211无线模式 |
| `mtk_nl80211_easymesh_set_channel` | 1709 | int | nl80211信道设置 |

**nl80211命令系列**（约25个函数）：set_channel, set_htbw, set_ehtbw, set_wpa_psk, set_radio_on, set_disconnect_sta, set_vhtbw, set_hidden_ssid, set_auth_mode, set_encrypt_type, set_default_key_id, set_key1, set_ts_bh_primary_vid, set_ts_bh_primary_pcp, set_ts_bh_vid, set_ts_fh_vid, set_transparent_vid, set_bcn_req, set_bcn_req, set_mld_group_create, set_mld_link_reconf, set_mld_group_delete, set_mld_del_link, set_mld_link_add, set_mld_link_transfer 等。

### 空函数
`map_rc_get_band_idx_by_chan` (184行) — 简单转发

### 跨模块引用
- 调用 `wapp_send_wapp_qry_rsp`, `wapp_send_rssi_steer_event` (wapp)
- 调用 `a4_ap_peer_enable`, `a4_apcli_peer_enable` (A4模块)
- 调用 `eht_ap_mld_create`, `eht_ap_mld_destroy` (EHT MLO)
- 调用 `qos_set_dscp2up_mapping` (QoS)
- `extern struct bss_manager bss_mngr` (MLO)
- 大量使用 `CFG80211OS_RxMgmt`, `wlan_config_*` 系列配置API
- `os_alloc_mem`, `NdisMoveMemory`, `DlListForEach` 等包装函数

---

## 三、`feature/hs_r2/wnm.c` (4202行)

### 入口条件宏
| 宏 | 作用域 |
|---|---|
| `CONFIG_DOT11V_WNM` / `CONFIG_PROXY_ARP` | 文件入口 (OR) |
| `CONFIG_AP_SUPPORT` | BTM/AP侧代码 |
| `MAP_R2` | WNM Notify事件 |
| `WAPP_SUPPORT` | 新旧API切换 |
| `CONFIG_DOT11V_WNM` | 802.11v BTM功能 |
| `CONFIG_HOTSPOT_R2` | Proxy ARP + Hotspot2 |
| `CONFIG_STA_SUPPORT` | STA侧BTM响应 |

### 函数总表（约60+个函数）
**事件发送函数族**：
| 函数名 | 行号 | 说明 |
|---|---|---|
| `wext_send_btm_query_event_newapi` | 47 | BTM查询(新API) |
| `wext_send_btm_query_event` | 85 | BTM查询(旧API) |
| `SendBTMQueryEvent` | 110 | BTM查询发送 |
| `SendWNMNotifyEvent` | 134 | WNM通知 |
| `wext_send_btm_cfm_event_newapi` | 161 | BTM确认(新API) |
| `wext_send_btm_cfm_event` | 198 | BTM确认(旧API) |
| `SendBTMConfirmEvent` | 223 | BTM确认发送 |
| `SendProxyARPEvent` | 297 | Proxy ARP事件 |
| `wext_send_proxy_arp_event` | 246 | Proxy ARP(wext) |

**报文检测函数族**：
| 函数名 | 说明 |
|---|---|
| `IsGratuitousARP` | Gratuitous ARP检测 |
| `IsUnsolicitedNeighborAdver` | IPv6 NA检测 |
| `IsIPv4ProxyARPCandidate` | IPv4 ARP候选 |
| `IsIpv6DuplicateAddrDetect` | IPv6 DAD |
| `IsIPv6ProxyARPCandidate` | IPv6 ARP候选 |
| `IsIPv6DHCPv6Solicitation` | DHCPv6探测 |
| `IsIPv6RouterSolicitation` | RS检测 |
| `IsIPv6RouterAdvertisement` | RA检测 |
| `IsTDLSPacket` | TDLS检测 |

**Proxy ARP管理函数族**：
`AddIPv4ProxyARPEntry`, `RemoveIPv4ProxyARPEntry`, `AddIPv6ProxyARPEntry`, `RemoveIPv6ProxyARPEntry`, `IPv4ProxyARPTableLen`, `IPv6ProxyARPTableLen`, `GetIPv4ProxyARPTable`, `GetIPv6ProxyARPTable`, `IPv4ProxyARP`, `IPv6ProxyARP`
, `WNMIPv4ProxyARPCheck`, `WNMIPv6ProxyARPCheck`

**BTM状态机函数族**：
`ReceiveBTMQuery`, `ReceiveBTMRsp`, `BTMStartWaitBTMReqTimer`, `BTMSetPeerCurrentState`, `SendBTMQueryIndication`, `WaitPeerBTMReqTimeout`, `WaitPeerBTMRspTimeout`, `SendBTMReq`, `SendBTMReqIE`, `SendBTMReqParam`, `SendBTMConfirm`, `BTMReqTimeout`, `ReceiveBTMRspTimeout`, `send_btm_req_ie`, `send_btm_req_param`, `wnm_handle_command`, `check_btm_custom_params`, `Send_BTM_Rsp`, `nr_peer_btm_req_action`, `build_btm_rsp`

### 空函数
无显式空函数，但 `receive_event_report` 中部分case只留桩。

### 跨模块引用
- 调用 `RtmpOSWrielessEventSend` (RT net event)
- 调用 `CFG80211OS_RxMgmt` (cfg80211)
- 调用 `MlmeEnqueue`, `MiniportMMRequest` (MLME)
- 调用 `MacTableLookup`, `MacTableInsertEntry` (sta管理)
- 使用 `BTM_free_Entry`, `BTM_PEER_ENTRY` 等类型

---

## 四、`feature/ft/ft.c` (3543行)

### 入口条件宏
| 宏 | 作用域 |
|---|---|
| `DOT11R_FT_SUPPORT` | 文件入口 |
| `CONFIG_AP_SUPPORT` | AP侧FT处理 |
| `CONFIG_STA_SUPPORT` | STA侧FT处理 |
| `RT_CFG80211_SUPPORT` | SW/HW crypto切换 |
| `FT_R1KH_KEEP` | R1KH表保活 |
| `HOSTAPD_11R_SUPPORT` | hostapd集成 |
| `BCN_PROTECTION_SUPPORT` | BIGTK构造 |
| `R1KH_HARD_RETRY` | 硬件重试 |

### 函数总表（约35个函数）
| 函数名 | 行号 | 类型 | 说明 |
|---|---|---|---|
| `FT_EnqueueAuthReply` | 88 | VOID | FT认证回复入队 |
| `FT_ReqActionParse` | 221 | BOOLEAN | FT请求解析 |
| `FT_MakeFtActFrame` | 323 | VOID | FT Action帧构建 |
| `FT_CfgInitial` | 436 | VOID | FT配置初始化 |
| `FT_Init` | 472 | VOID | FT初始化 |
| `FT_Release` | 485 | VOID | FT释放 |
| `FT_AuthReqHandler` | 510 | USHORT | FT认证请求处理 |
| `FT_AuthConfirmHandler` | 589 | USHORT | FT认证确认处理 |
| `FT_AssocReqHandler` | 741 | USHORT | FT关联请求处理 |
| `FT_R1khEntryTabInit` | 865 | VOID | R1KH表初始化 |
| `FT_R1khEntryInsert` | 897 | INT | R1KH条目插入 |
| `FT_R1khEntryDelete` | 973 | VOID | R1KH条目删除 |
| `FT_R1khEntryTabDestroy` | 1002 | VOID | R1KH表销毁 |
| `FT_R1khEntryTabLookup` | 1042 | PFT_R1HK_ENTRY | R1KH查找 |
| `FT_FtAction` | 1076 | VOID | FT Action分发 |
| `FT_RrbEnqueue` | 1297 | static VOID | RRB排队 |
| `FT_RrbHandler` | 1342 | VOID | RRB处理 |
| `FT_R1KHInfoMaintenance` | 1425 | VOID | R1KH维护 |
| `FT_ConstructGTKSubIe` | 1491 | VOID | GTK子IE构造 |
| `FT_ConstructIGTKSubIe` | 1563 | VOID | IGTK子IE构造 |
| `FT_ConstructBIGTKSubIe` | 1642 | VOID | BIGTK子IE构造 |
| `FT_ConstructOCISubIe` | 1721 | VOID | OCI子IE构造 |
| `FT_QueryKeyInfoForKDP` | 1761 | BOOLEAN | KDP密钥查询 |
| `FT_AuthReqRsnValidation` | 1839 | UINT16 | Auth请求RSN验证 |
| `FT_AuthConfirmRsnValidation` | 2173 | UINT16 | Auth确认RSN验证 |
| `FT_AssocReqRsnValidation` | 2285 | UINT16 | Assoc请求RSN验证 |
| `FT_FillMdIeInfo` | 2472 | BOOLEAN | MDIE填充 |
| `FT_FillFtIeInfo` | 2505 | BOOLEAN | FTIE填充 |
| `FT_FTIeParse` | 2626 | VOID | FTIE解析(STA) |
| `FT_CheckForRoaming` | 2693 | BOOLEAN | 漫游检查(STA) |
| `FT_GetMDIE` | 2759 | BOOLEAN | MDIE提取 |
| `FT_ExtractGTKSubIe` | 2789 | BOOLEAN | GTK提取 |
| `FT_ConstructAuthReqInRsn` | 2848 | VOID | Auth请求构建 |
| `FT_DerivePMKR0` | 2913 | VOID | PMK-R0派生 |

### 空函数
部分解析函数包含边界return。

### 跨模块引用
- `FT_KDP_EVENT_INFORM`, `FT_KDP_Init`, `FT_KDP_Release` (KDP)
- `FT_RIC_Init`, `FT_RIC_Release`, `FT_RIC_ResourceRequestHandle` (RIC)
- `FT_InsertMdIE`, `FT_InsertFTIE`, `FT_FTIE_InsertKhIdSubIE`, `FT_FTIE_InsertSubIE` (ft_ie)
- `FT_CalculateMIC`, `FT_DerivePMKR1`, `FT_DerivePMKR1Name`, `FT_DerivePTK`, `FT_SET_MDID`, `FT_MDID_EQU`
- `WPAValidateRSNIE`, `WPA_ExtractSuiteFromRSNIE`, `WPAInsertRSNIE` (WPA)
- `MacTableLookup`, `MacTableInsertEntry`
- `MlmeAllocateMemory`, `MiniportMMRequest`, `MgtMacHeaderInit`, `MakeOutgoingFrame`

---

## 五、`feature/txbf/cmm_txbf_mt.c` (3506行)

### 入口条件宏
| 宏 | 作用域 |
|---|---|
| `TXBF_SUPPORT` | 文件入口 |
| `VHT_TXBF_SUPPORT` | VHT BF处理 |
| `MFB_SUPPORT` | MFB查表 |
| `MT_MAC` | MTK MAC层 |
| `CONFIG_STA_SUPPORT` | STA模式BF |
| `HE_TXBF_SUPPORT` | HE BF能力查询 |
| `EHT_TXBF_SUPPORT` | EHT BF能力查询 |
| `DOT11_EHT_BE` | EHT模式 |
| `DOT11_HE_AX` | HE模式 |
| `DOT11_VHT_AC` | VHT模式 |
| `CONFIG_ATE` | ATE测试模式 |

### 函数总表（约60+个函数）
**BF能力查询函数族**：
| 函数 | 说明 |
|---|---|
| `txbf_peer_he_bfer_cap` | HE BFer能力 |
| `txbf_peer_he_bfee_cap` | HE BFee能力 |
| `txbf_peer_he_su_ng16_cap` | HE NG16 SU |
| `txbf_peer_he_mu_ng16_cap` | HE NG16 MU |
| `txbf_peer_he_su_codebook42_cap` | HE CB42 SU |
| `txbf_peer_he_mu_codebook75_cap` | HE CB75 MU |
| `txbf_peer_he_trigger_su_feedback` | HE Trigger SU |
| `txbf_peer_he_trigger_mu_feedback` | HE Trigger MU |
| `txbf_peer_he_ndp_ltf` | HE NDP LTF |
| `txbf_peer_eht_bfer_cap` | EHT BFer |
| `txbf_peer_eht_bfee_cap` | EHT BFee |
| `txbf_peer_eht_mu_bfee_cap` | EHT MU BFee |
| `txbf_peer_eht_su_ng16_cap` | EHT NG16 SU |
| `txbf_peer_eht_mu_ng16_cap` | EHT NG16 MU |
| ... (共约12个EHT BF查询函数) | |

**核心BF管理函数**：
| 函数 | 行号 | 说明 |
|---|---|---|
| `mt_Trigger_Sounding_Packet` | 245 | 触发Sounding |
| `mt_BfSoundingAdjust` | 272 | Sounding调整(STA) |
| `AsicTxBfEnCondProc` | 333 | 使能条件处理 |
| `mt_TxBFInit` | 382 | TxBF初始化 |
| `mt_TxBFFwInit` | 393 | FW初始化 |
| `mt_clientSupportsETxBF` | 421 | 客户端ETxBF支持 |
| `mt_clientSupportsVhtETxBF` | 439 | VHT ETxBF支持 |
| `mt_AsicBfStaRecUpdate` | 679 | STA Rec更新(~790行核心逻辑) |
| `mt_AsicBfeeStaRecUpdate` | 1471 | BFee STA Rec更新 |
| `mt_AsicBfStaRecRelease` | 1531 | STA Rec释放 |
| `mt_AsicClientBfCap` | 1571 | 客户端BF能力 |

**Profile Tag函数族**（约15个）：
`TxBfProfileTag_PfmuIdx`, `TxBfProfileTag_TxBfType`, `TxBfProfileTag_DBW`, `TxBfProfileTag_SuMu`, `TxBfProfileTag_InValid`, `TxBfProfileTag_Mem`, `TxBfProfileTag_Matrix`, `TxBfProfileTag_SNR`, `TxBfProfileTag_SmtAnt`, `TxBfProfileTag_SeIdx`, `TxBfProfileTag_RmsdThd`, `TxBfProfileTag_McsThd`, `TxBfProfileTag_TimeOut`, `TxBfProfileTag_DesiredBW`, `TxBfProfileTag_DesiredNc`, `TxBfProfileTag_DesiredNr`

**Profile管理函数**：
`TxBfProfileTagRead`, `TxBfProfileTagWrite`, `TxBfProfileTagPrint`, `TxBfProfilePnRead`, `TxBfProfilePnWrite`, `TxBfProfilePnPrint`, `TxBfProfileDataRead`, `TxBfProfileDataWrite`, `TxBfProfileDataWrite20MAll`

**调试打印函数族**：
`TxBfFbRptDbgInfoPrint`, `TxBfTxSndInfoPrint`, `TxBFPlyGetGrpStr`, `TxBFPlyGetPlyStr`, `TxBfPlyInfoPrint`, `TxBfSndCntInfoPrint`, `HeRaMuMetricInfoPrint`, `TxBfTxCmdCfgInfoPrint`

**ATE专用**：
`TxBfProfileDataFormatTranslate`, `TxBfProfileDataFormatTranslate_5x5`, `TxBf_Status_Update`

### 空函数
`TxBfProfileTag_McsThd` — HE_AX分支下留空。

### 跨模块引用
- `CmdETxBfSoundingPeriodicTriggerCtrl`, `CmdTxBfTxApplyCtrl`, `CmdExtStaRecUpdate` (FW命令)
- `mt_wrap_get_he_bf_cap`, `mt_wrap_get_eht_bf_cap`, `mt_WrapSetVHTETxBFCap`, `mt_WrapClientSupportsETxBF`, `mt_WrapClientSupportsVhtETxBF` (wrap层)
- `hc_get_chip_cap`, `hc_get_hw_band_idx` (hdev)
- `wlan_config_get_etxbf`, `wlan_config_get_itxbf`, `wlan_config_get_tx_stream` 等
- `entry_get`, `GetAssociatedAPByWdev`, `MacTableLookup`

---

## 六、`feature/rrm/rrm.c` (2584行)

### 入口条件宏
`DOT11K_RRM_SUPPORT` — 整个文件入口

### 函数总表（约50+个函数）
| 函数名 | 行号 | 说明 |
|---|---|---|
| `Set_Dot11kRRM_Enable_Proc` | 109 | iwpriv接口 |
| `Set_BeaconReq_RandInt_Proc` | 134 | 随机间隔设置 |
| `Set_BeaconReq_LastBcnRptInd_Proc` | 141 | LBRI设置 |
| `Set_BeaconReq_Proc` | 148 | 信标请求设置 |
| `Set_LinkMeasureReq_Proc` | 410 | 链路测量请求 |
| `Set_TxStreamMeasureReq_Proc` | 421 | 传输流测量请求 |
| `Set_RRM_Selftest_Proc` | 536 | 自测 |
| `RRM_InfoDisplay_Proc` | 560 | 信息显示 |
| `RRM_CfgInit` | 584 | RRM配置初始化 |
| `RRM_QuietUpdata` | 638 | Quiet更新 |
| `RRM_PeerNeighborReqAction` | 684 | 邻居请求处理 |
| `RRM_BeaconReportHandler` | 766 | 信标报告处理 |
| `RRM_PeerMeasureRepAction` | 939 | 测量报告处理 |
| `rrm_MsgHandle` | 1112 | IOCTL消息处理 |
| `Set_Dot11kRRM_Enable` | 1186 | RRM使能 |
| `set_rrm_capabilities` | 1209 | RRM能力设置 |
| `rrm_send_beacon_req` | 1233 | 发送信标请求 |
| `RRM_measurement_report_to_host` | 1313 | 测量上报 |
| `rrm_send_nr_rsp_param` | 1359 | 邻居报告响应参数 |
| `check_rrm_nrrsp_custom_params` | 1416 | 参数校验 |
| `compose_rrm_nrrsp_ie` | 1482 | NR响应IE组装 |
| `send_nr_resp_toair` | 1588 | NR响应发送 |
| `send_nr_rsp_param_toair` | 1665 | NR响应参数发送 |
| `rrm_send_nr_rsp_ie` | 1739 | NR响应IE发送 |
| `rrm_set_handle_nr_req_flag` | 1800 | NR请求处理标志 |
| `wext_send_nr_req_event` | 1809 | NR请求事件 |
| `NRRspTimeout` | 1845 | NR响应超时 |
| `WaitNRRspTimeout` | 1872 | NR响应超时定时器 |
| `NRPeerCurrentState` | 1904 | NR当前状态 |
| `check_rrm_BcnReq_custom_params` | 1929 | 信标请求参数校验 |
| `set_rrm_BcnReq_optional_params` | 1986 | 信标请求可选参数 |
| `compose_rrm_BcnReq_ie` | 2062 | 信标请求IE组装 |
| `wext_send_bcn_rsp_event` | 2149 | 信标响应事件 |
| `SendBcnReqToAir_SetParam` | 2248 | 信标请求发送(参数) |
| `SendBcnReqToAir_Raw` | 2351 | 信标请求发送(原始) |
| `BCNPeerCurrentState` | 2440 | BCN状态查询 |
| `RRMBcnReqStateMachineInit` | 2464 | BCN状态机初始化 |
| `NRStateMachineInit` | 2484 | NR状态机初始化 |
| `RRM_PeerMeasureReqAction` | 2503 | 测量请求处理(STA) |

### 空函数
`Set_RRM_Selftest_Proc` — 只有case 1有实现，其余为桩。
`peer_he_ppe_threshold`, `peer_he_basic_mcs_nss` — 仅return(在mgmt_he.c中)

### 跨模块引用
- `RRM_EnqueueBcnReq`, `RRM_EnqueueLinkMeasureReq`, `RRM_EnqueueTxStreamMeasureReq`
- `RRM_EnqueueNeighborRep`, `RRM_EnqueuePeerBeaconRep`
- `RRM_PeerBeaconReqSanity`, `RRM_PeerNeighborReqSanity`
- `RRM_InsertNeighborRepIE`, `RRM_InsertBcnReqIE`
- `MeasureReqInsert`, `MeasureReqLookUp`, `MeasureReqDelete`
- `wext_send_nr_req_event`, `wext_send_bcn_rsp_event`
- `MlmeEnqueue`, `MiniportMMRequest`, `ActHeaderInit`, `InsertActField`, `InsertDialogToken`
- `BssTableSetEntry`, `BssTableSearch`, `BssTableInit`
- `MacTableLookup`, `MacTableInsertEntry`

---

## 七、`profiles/ap_profile.c` (2510行)

### 入口条件宏
`CONFIG_PROFILE_OFF` — 取反(`#ifndef`)作为入口
`CONFIG_AP_SUPPORT` — 相关配置读取

### 函数总表（约25个函数）
| 函数名 | 行号 | 说明 |
|---|---|---|
| `rtmp_read_acl_parms_from_file` | 29 | ACL参数读取 |
| `rtmp_read_ap_edca_from_file` | 152 | AP EDCA参数读取 |
| `rtmp_read_bss_edca_from_file` | 281 | BSS EDCA参数读取 |
| `rtmp_read_ap_wmm_parms_from_file` | 413 | WMM参数读取 |
| `BndStrgSetProfileParam` | 660 | 频段引导设置 |
| `rtmp_read_ids_from_file` | 689 | IDS参数读取 |
| `rtmp_read_wds_from_file` | 765 | WDS参数读取 |
| `rtmp_read_mld_group_idx_from_file` | 990 | MLD组索引读取 |
| `rtmp_reset_mld_group` | 1029 | MLD组重置 |
| `rtmp_read_mld_addr_from_file` | 1048 | MLD地址读取 |
| `rtmp_read_tid_mapping_from_file` | 1097 | TID映射读取 |
| `read_ap_eht_config_from_file` | 1122 | EHT配置读取(大型函数，~460行) |
| `rtmp_read_vow_parms_from_file` | 1587 | VOW参数读取(~540行) |
| `rtmp_read_igmp_snoop_from_file` | 2127 | IGMP侦听读取 |
| `ReadSRMeshUlModeParameterFromFile` | 2180 | SR Mesh UL模式 |
| `ReadMapParameterFromFile` | 2197 | MAP参数读取 |
| `ReadMboParameterFromFile` | 2260 | MBO参数读取 |
| `rtmp_read_MWDS_from_file` | 2312 | MWDS参数读取 |
| `read_red_parms_from_file` | 2363 | RED参数读取 |
| `RRM_ReadParametersFromFile` | 2388 | RRM参数读取 |
| `WNM_ReadParametersFromFile` | 2455 | WNM参数读取 |
| `read_btm_rsp_param_from_file` | — | BTM响应参数读取 |

### 空函数
无。

### 跨模块引用
- `RTMPGetKeyParameter` — 配置键值读取
- `wlan_config_set_edca_valid`, `wlan_config_set_ack_policy`, `wlan_config_set_ht_edca`
- `wlan_config_set_nsep_priority_access`, `wlan_config_set_eht_om_ctrl` 等大量EHT配置API
- `wapp_set_ap_ie` (wapp)
- `WdsEntryAlloc`, `WdsEntryDel`, `WDS_ENTRY_IS_ASSIGNED`
- `vow_convert_rate_token`, `vow_convert_airtime_token` (VOW)
- `ReadSRMeshUlModeParameterFromFile`, `Set_DisConnectAllSta_Proc`

---

## 八、`profiles/sec_profile.c` (2436行)

### 入口条件宏
`CONFIG_PROFILE_OFF` — 取反入口

### 函数总表（约20个函数）
| 函数名 | 行号 | 说明 |
|---|---|---|
| `ReadWPAParameterFromFile` | 27 | WPA参数读取 |
| `insert_pwd_id` | 237 | SAE密码ID插入 |
| `rm_new_line` | 279 | 换行去除(static) |
| `read_sae_parma_from_file` | 293 | SAE参数读取(~450行) |
| `ReadRadiusParameterFromFile` | 749 | RADIUS参数读取(~470行) |
| `ReadApcliSecParameterFromFile` | 1221 | APCLI安全参数读取 |
| `ReadWDSSecParameterFromFile` | 1446 | WDS安全参数读取 |
| `rtmp_read_pmf_parameters_from_file` | 1557 | PMF参数读取 |
| `read_bcn_prot_parma_from_file` | 1642 | 信标保护参数 |
| `read_ocv_parma_from_file` | 1680 | OCV参数 |
| `read_td_parma_from_file` | 1718 | Transition Disable参数 |
| `ReadSecurityParameterFromFile` | 1754 | 安全参数总入口(~245行) |

**FT配置读取**：
| `FT_rtmp_read_parameters_from_file` | 2014 | FT参数读取 |

**OCE配置读取**：
| `Oce_read_parameters_from_file` | 2192 | OCE参数读取(~240行) |

### 空函数
无。

### 跨模块引用
- `SetWdevAuthMode`, `SetWdevEncrypMode`, `ParseWebKey` (安全配置)
- `Set_PMFMFPC_Proc`, `Set_PMFMFPR_Proc`, `Set_PMFSHA256_Proc`
- `sae_pk_pem_decode` (SAE PK)
- `str_to_bin` (二进制转换)
- `insert_pwd_id` (内部调用)
- `os_file_open`, `os_file_read`, `os_file_close` (文件I/O)
- `RTMPGetKeyParameter`, `RTMPGetKeyParameterWithOffset`

---

## 九、`protocol/be/mgmt_eht.c` (2677行)

### 入口条件宏
`DOT11_EHT_BE` — 整个文件入口

### 函数总表（约45个函数）
**IE构建函数族**：
| 函数 | 行号 | 说明 |
|---|---|---|
| `eht_build_sta_multi_link_ie` | 24 | STA多链路IE |
| `eht_build_multi_link_ie` | 30 | 多链路IE统一入口 |
| `eht_parse_multi_link_ie` | 79 | 多链路IE解析 |
| `eht_build_reconfig_multi_link_ie` | 97 | 重配置ML IE |
| `eht_build_tid_to_link_ie` | 140 | TID映射IE |
| `eht_build_multi_link_traffic_ie` | 150 | 多链路流量IE |
| `eht_build_at2lm_ie` | 160 | AT2LM IE |
| `eht_build_mac_cap` | 170 | MAC能力 |
| `eht_build_phy_cap` | 200 | PHY能力(~147行) |
| `eht_build_mcs_nss` | 414 | MCS NSS集 |
| `eht_build_ppe` | 492 | PPE阈值 |
| `eht_build_op_ie` | 501 | 操作IE |
| `eht_build_cap_ie` | 618 | 能力IE(统一入口) |

**帧IE添加函数族**：
| `eht_add_beacon_ies` | 1072 | Beacon IE |
| `eht_add_probe_rsp_ies` | 1106 | Probe Response IE |
| `eht_add_auth_req_ies` | 1145 | Auth请求IE |
| `eht_add_auth_rsp_ies` | 1166 | Auth响应IE |
| `eht_add_assoc_rsp_ies` | 1191 | Assoc响应IE |
| `eht_add_assoc_req_ml_ies` | 1232 | Assoc请求ML IE |
| `eht_add_assoc_req_cap_ies` | 1263 | Assoc请求Cap IE |
| `eht_add_probe_req_ies` | 2290 | Probe请求IE |

**解析函数族**：
| `eht_get_multi_link_ie` | 651 | ML IE获取 |
| `eht_get_caps_ie` | 712 | Caps IE获取(~84行) |
| `eht_get_op_ie` | 798 | OP IE获取 |
| `eht_get_ies` | 1898 | EHT IE统一解析入口 |

**MCS/NSS映射函数**：
`eht_mcs_map_bw20`, `eht_mcs_map`, `eht_mcs_eap_map_bw20`, `eht_mcs_eap_map`

**Peer能力更新**：
`eht_update_peer_mac_caps`, `eht_update_peer_phy_caps`, `eht_update_peer_caps`, `eht_update_peer_dscb_info`

**MLO STA Profile继承**：
`eht_mlo_query_link_probe_rsp_frame`, `eht_remove_ie_by_id_list`, `eht_mlo_sta_profile_inheritance_rule`, `eht_starec_feature_decision`

**IE分片/重组**：
`fragment_information_element`, `defragment_information_element`

**通道布局**：
`eht_ch_40M_6G`等静态表(6组), `get_eht_ch_array`, `eht_cent_ch_freq`, `eht320_channel_group`, `eht_mode_adjust`

### 空函数
`eht_build_ppe` — 仅含TODO标记。

### 跨模块引用
- `bss_mngr_query_mld_info`, `bss_mngr_mld_reconfig_ie_query`, `bss_mngr_query_tid_to_link_ie`, `bss_mngr_query_multi_link_traffic_ie` (BSS管理)
- `sta_mld_build_multi_link_ie`, `sta_mld_conn_req` (STA MLO)
- `at2lm_ie_query` (AT2LM)
- `mt_wrap_get_eht_bf_cap` (BF能力)
- `wlan_config_get_*` 系列配置API
- `ap_probe_response_xmit` (AP Probe Response)
- `mld_entry_fill_fields` (MLD Entry)

---

## 十、`protocol/ax/mgmt_he.c` (2714行)

### 入口条件宏
无外层宏(直接编译)；内部使用 `CONFIG_6G_SUPPORT`, `WIFI_TWT_SUPPORT`, `HE_TXBF_SUPPORT`, `CONFIG_STA_SUPPORT`, `CONFIG_RA_PHY_RATE_SUPPORT`, `DOT11_EHT_BE` 等

### 函数总表（约55个函数）
**构建函数族**：
| 函数 | 行号 | 说明 |
|---|---|---|
| `build_he_mac_cap` | 24 | HE MAC能力 |
| `build_he_phy_cap` | 105 | HE PHY能力(~230行) |
| `he_mcs_map` | 336 | HE MCS映射 |
| `build_he_mcs_nss` | 392 | HE MCS NSS |
| `init_default_ppe` | 463 | PPE默认初始化 |
| `build_ppet_info_field` | 484 | PPE信息字段 |
| `build_he_ppe` | 517 | PPE构建 |
| `build_he_cap_ie` | 552 | HE能力IE入口 |
| `build_he_op_params` | 581 | HE操作参数 |
| `build_he_bss_color_info` | 629 | BSS颜色 |
| `build_basic_he_mcs_nss` | 648 | 基本MCS NSS |
| `build_he_vht_op_info` | 664 | VHT操作信息 |
| `build_max_colocated_bssid_ind` | 675 | 最大共置BSSID指示 |
| `build_he_6g_op_info` | 683 | 6G操作信息(~108行) |
| `build_he_op_ie` | 793 | HE操作IE入口 |
| `build_btwt_ie` | 825 | 广播TWT IE |
| `build_mu_ac_param` | 868 | MU AC参数 |
| `build_he_mu_edca_ie` | 910 | MU EDCA IE |
| `build_bss_color_change_announce_ie` | 935 | BSS颜色变更声明 |
| `build_spatial_reuse_param_set_ie` | 969 | 空间复用参数 |
| `build_uora_param_set_ie` | 997 | UORA参数 |
| `build_he_6g_cap_ie` | 1026 | 6G能力IE |

**帧添加函数族**：
`add_beacon_he_ies`, `add_probe_rsp_he_ies`, `add_assoc_rsp_he_ies`, `add_reassoc_rsp_he_ies`, `add_fils_tpe_ie`, `add_probe_req_he_ies`, `add_assoc_req_he_ies`, `add_reassoc_req_he_ies`

**Peer能力处理**：
`peer_he_mac_caps`, `peer_he_phy_caps`, `peer_he_txrx_mcs_nss`, `peer_he_6g_caps`, `peer_he_ppe_threshold`, `peer_he_basic_mcs_nss`, `peer_bss_color_info`, `peer_he_op_params`, `peer_he_6g_opinfo`, `peer_he_vht_op_info`, `peer_max_bw_cap`

**更新函数**：
`update_peer_he_6g_caps`, `update_peer_he_caps`, `update_peer_he_operation`, `update_peer_he_muedca_ies`, `update_peer_he_sr_ies`

**解析函数族**：
`parse_he_caps`, `parse_he_6g_caps`, `parse_he_operation`, `parse_he_muedca_ies`, `parse_he_sr_ies`, `parse_he_beacon_probe_rsp_ies`, `parse_he_assoc_rsp_ies`, `parse_he_probe_req_ies`, `parse_he_assoc_req_ies`

**其他**：
`he_bw_2_rf_bw`, `he_mode_adjust`, `dump_he_ies`, `starec_he_feature_decision`, `fill_starec_he`, `bssinfo_he_feature_decision`, `fill_bssinfo_he`, `parse_he_bss_color_info`, `get_own_he_ie`, `update_peer_he_params`, `he_mac_cap_af_decision`, `he_cent_ch_freq`

### 空函数
`build_he_vht_op_info` — 仅返回pos（无实际内容）。
`build_max_colocated_bssid_ind` — 仅返回pos。
`peer_he_ppe_threshold` — 仅return。
`peer_he_basic_mcs_nss` — 仅return。

### 跨模块引用
- `mt_wrap_get_he_bf_cap` (BF能力)
- `wlan_config_get_*`, `wlan_operate_get_*` 配置API
- `bss_color_parse_collision_report`, `set_bss_color_info`, `bss_color_init` (BSS颜色)
- `twt_get_current_tsf`, `twt_update_btwt_twt` (TWT)
- `hc_get_pe_ctrl` (PE控制)
- `EHT_PORTING_TODO` — 宏标记

---

## 十一、`protocol/ac/mgmt_vht.c` (2185行)

### 入口条件宏
`DOT11_VHT_AC` — 整个文件入口

### 函数总表（约40个函数）
| 函数 | 行号 | 说明 |
|---|---|---|
| `VhtBw2Str` | 43 | VHT BW转字符串 |
| `RTMPSetVHT` | 62 | VHT设置 |
| `rtmp_set_vht` | 81 | VHT设置(新) |
| `SetCommonVHT` | 99 | 公共VHT设置 |
| `RTMPCheckVht` | 127 | VHT能力检查(STA) |
| `check_vht` | 187 | VHT检查(新,STA) |
| `get_ch_array` | 324 | 通道布局数组获取 |
| `dump_vht_cap` | 356 | VHT能力打印 |
| `dump_vht_op` | 391 | VHT操作打印 |
| `trigger_vht_ndpa` | 409 | VHT NDPA触发 |
| `vht_prim_ch_idx` | 495 | 主通道索引计算 |
| `vht_cent_ch_freq` | 549 | 中心频率计算 |
| `vht_cent_ch_freq_40mhz` | 580 | 40MHz中心频率 |
| `update_peer_vht_caps` | 598 | 更新Peer VHT能力 |
| `sta_vht_mode_adjust` | 615 | STA VHT模式调整 |
| `vht_mode_adjust` | 628 | VHT模式调整(~115行) |
| `vht_mode_adjust_sta_max_capab` | 744 | STA最大能力调整 |
| `set_vht_cap` | 828 | VHT能力设置 |
| `dot11_vht_mcs_to_internal_mcs` | 886 | MCS转换(~104行) |
| `get_vht_op_ch_width` | 993 | 操作宽度获取 |
| `build_quiet_channel` | 1006 | Quiet通道 |
| `build_ext_bss_load` | 1018 | 扩展BSS负载 |
| `build_ext_pwr_constraint` | 1029 | 扩展功率约束 |
| `build_vht_oper_ie` | 1040 | VHT操作IE(~96行) |
| `build_vht_cap_ie` | 1168 | VHT能力IE(~271行) |
| `build_vht_op_mode_ie` | 1441 | 操作模式IE |
| `build_vht_ies` | 1493 | VHT IE入口(~52行) |
| `update_vht_op_info` | 1556 | VHT操作信息更新 |
| `get_vht_ch_array_from_chCtrl` | 1616 | 通道控制数组 |
| `vht40_channel_group` | 1656 | 40MHz通道组验证 |
| `vht80_channel_group` | 1724 | 80MHz通道组验证(~71行) |
| `vht160_channel_group` | 1819 | 160MHz通道组验证(~49行) |
| `print_vht_op_info` | 1870 | 操作信息打印 |
| `starec_vht_feature_decision` | 1886 | STA Rec VHT特征决策 |
| `vht_bw_2_rf_bw` / `rf_bw_2_vht_bw` | 1899 | BW转换 |
| `set_ch_width_ext_nss_bw_caps` | 1934 | 通道宽度+NSS BW |
| `set_vht_bf_caps` | 1965 | VHT BF能力 |
| `set_vht_mcs_map` | 1979 | MCS MAP |
| `build_vht_caps_info` | 2017 | 能力信息构建 |
| `build_vht_mcs_nss_set` | 2055 | MCS NSS集构建 |
| `build_vht_caps_ie` | 2092 | 能力IE构建(新) |
| `build_vht_op_info` | 2102 | 操作信息构建(新) |
| `build_vht_op_ie` | 2142 | 操作IE构建(新) |
| `add_beacon_vht_ies` | 2153 | Beacon VHT IE |
| `update_peer_support_mcs` | 2164 | Peer MCS更新 |

### 空函数
`build_quiet_channel` — 始终返回0。
`build_ext_bss_load` — 始终返回0。
`build_ext_pwr_constraint` — 始终返回0。
`set_vht_bf_caps` — 仅含TODO注释。
`get_vht_op_ch_width` — 始终返回TRUE。

### 跨模块引用
- `mt_WrapSetVHTETxBFCap`, `mt_WrapSetVHTETxBFCap` (BF wrap)
- `wlan_config_get_*`, `wlan_operate_get_*` 配置API
- `hc_get_chip_cap`, `hc_get_channel_ctrl` (hdev)
- `MCS_NSS_CAP` (MCS NSS能力)
- `MakeOutgoingFrame`, `MiniportMMRequest`, `MlmeAllocateMemory`
- `HcGetBandByWdev`, `GetStaCfgByWdev`
- `IsValidChannel`, `GetCountryRegionFromCountryCode`

---

## 跨模块引用总结

```
                  ┌─────────────────────┐
                  │   rt_config.h       │ (所有模块共同依赖)
                  └──────┬──────────────┘
         ┌───────────────┼───────────────────┐
         ▼               ▼                   ▼
   ┌──────────┐   ┌──────────┐   ┌──────────────────┐
   │ feature/ │   │protocol/ │   │   profiles/      │
   │ 模块     │   │ 模块     │   │  (配置读取)       │
   └────┬─────┘   └────┬─────┘   └────────┬─────────┘
        │              │                  │
        │    协议IE构建/解析              │
        │    (mgmt_eht/he/vht)           │
        │              │                  │
        ▼              ▼                  ▼
   ┌───────────────────────────────────────────┐
   │        公共依赖层 (依赖关系)                │
   │  - wlan_config_* / wlan_operate_*          │
   │  - hc_* (hdev)                            │
   │  - MLME: MlmeEnqueue, MiniportMMRequest    │
   │  - Sta管理: MacTableLookup, entry_get       │
   │  - 内存: os_alloc_mem, NdisMoveMemory      │
   │  - FW命令: CmdETxBf*, CmdExtStaRecUpdate   │
   │  - WPA: WPAInsertRSNIE, parse_rsn_ie       │
   │  - cfg80211: CFG80211OS_RxMgmt             │
   └───────────────────────────────────────────┘
```

---

## 说明

1. **函数总表**：列出每个文件中所有非静态、重要静态函数及辅助函数。
2. **条件编译宏**：每个宏的作用域和功能已在各节列出。
3. **空函数**：`mgmt_vht.c` 中有最多空函数（占位桩），`mgmt_he.c` 和 `mgmt_eht.c` 各有两个。
4. **跨模块引用**：主要通过 `wlan_config_*` 配置API、`hdev` 硬件抽象层、`MLME` 消息队列、mac 表管理、加密库等公共接口交互。
