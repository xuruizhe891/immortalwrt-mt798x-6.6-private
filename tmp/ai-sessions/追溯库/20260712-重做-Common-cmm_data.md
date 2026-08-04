# cmm_data.c 完整追溯报告

**文件路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_data.c`
**总行数**: 7562
**读取时间**: 2026-07-12

---

## 一、文件总览

cmm_data.c 是 MTK WiFi 驱动中 TX/RX 数据路径的核心文件，涵盖：
- **TX 路径**: 数据包分类、VLAN 处理、管理帧发送、软件加密、IP 分片重组
- **RX 路径**: 帧类型分发、PN 重放检测、802.11→802.3 转换、AMSDU/AMPDU 处理、分片重组、EAPOL 处理
- **控制帧**: BAR/BA/PS-Poll/ACK 处理
- **流控**: TX 流控、tr_ctl 初始化和清理
- **调试/统计**: TX/RX 计数器、IXIA C50 调试、pktloss 检查
- **辅助**: RSSI/SNR 采样、OBSS AirTime、WMM 检测

---

## 二、条件编译宏完整清单

按出现位置列出文件中所有条件编译宏:

| 宏名 | 出现行号范围 | 备注 |
|------|------------|------|
| `HWIFI_SUPPORT` | 57-154 | fill_rx_pkt_info |
| `VLAN_SUPPORT` | 156-499, 1318-1328, 2882-2936, 2998, 6447-6474 | 多处 |
| `MAP_TS_TRAFFIC_SUPPORT` | 156-500, 1640, 2873-2880, 6447 | |
| `MAP_R3` | 36-38, 2853, 2948-2956 | include map.h |
| `TXRX_STAT_SUPPORT` | 29-31, 703-704, 3433-3434, 3472-3474, 3832-3882, 3954-3955, 4044-4062, 4095-4107, 4555-4580, 4637-4659, 4904-4913, 6052-6053, 6107-6108, 6130-6133, 6850-6966 | 多处 |
| `IXIA_C50_MODE` | 34, 7393-7562 | 空条件 + ixia调试 |
| `MT_MAC` | 586-921, 2271-2301, 2311-2323, 3339-3344, 4114-4162, 4186-4210, 4415-4704, 6190-6199 | 多处 |
| `DBG_DIAGNOSE` | 502-529 | dbg_diag_deque_log |
| `DBG_TXQ_DEPTH` | 506-527 | DBG_DIAGNOSE 内部 |
| `AIR_MONITOR` | 665-672, 2618-2620, 5915-5931, 6139-6166, 6225-6230, 6491-6495 | 多处 |
| `DOT11_EHT_BE` | 808-815, 1186-1197, 1247-1249, 1314-1317, 1339-1348, 1921, 3238-3290, 4988-4990, 5195-5197, 5648-5652, 5732-5752, 6563-6578, 6736-6748 | MLO/EHT 相关 |
| `PER_PKT_CTRL_FOR_CTMR` | 1035-1150 | do_pkt_tmac_ctrl |
| `ATE` / `CONFIG_ATE` | 1162-1165, 3437-6345 | ATE 测试模式 |
| `VERIFICATION_MODE` | 1167-1170 | 验证模式 |
| `IGMP_SNOOPING_NON_OFFLOAD` | 1229-1233, 6584-6592 | IGMP 侦听 |
| `SW_CONNECT_SUPPORT` | 1235-1238, 1972-2046, 5772-5774, 6602-6604 | 软件连接 |
| `DSCP_PRI_SUPPORT` | 1508-1522, 1649-1657, 1675-1683, 1696-1705, 1936-1938 | DSCP 优先级 |
| `CONFIG_HOTSPOT_R2` | 1524-1537, 3940-3951, 5540-5574 | Hotspot 2.0 |
| `CONFIG_HOTSPOT` / `CONFIG_HOTSPOT_R3` | 1751-1757, 1808-1815, 1850-1856, 2612-2616, 5463-5482, 5866-5887, 5473-5476, 5579 | 多处 |
| `CONFIG_AP_SUPPORT` | 412-494, 1720, 2384-2390, 2430-2435, 2462-2466, 2762-2777, 2989-3044, 3194-3236, 3567-3687, 3630-3687, 4006-4024, 4174-4227, 4827-4871, 5173-5283, 5418-5440, 5490-5512, 5968-6025, 6064-6082, 6120-6137, 6141-6166, 6225-6230 | 核心 AP 支持 |
| `CONFIG_STA_SUPPORT` | 238, 2392-2401, 2437-2444, 2729-2759, 2780-2787, 3538-3544, 3582-3614, 4026-4031, 4667-4669, 4672-4675, 4780-4809, 4872-4882, 4925-5338, 5284-5304, 5310-5321, 5400-5414, 5442-5462, 6200-6207 | STA 模式 |
| `CONFIG_DOT11V_WNM` | 1747-1749, 1787-1805 | WNM |
| `CONFIG_PROXY_ARP` | 1747-1749, 1787-1805, 1828-1848, 5463-5482, 5866-5887 | Proxy ARP |
| `CSO_TEST_SUPPORT` | 1712-1717, 1727-1734, 1770-1777, 1874-1881, 1884-1892, 4706-4720 | CSO 测试 |
| `CONFIG_CSO_SUPPORT` | 4705-4749 | CSO 支持 |
| `SOFT_ENCRYPT` | 1972-2046, 2048-2073 | 软件加密 |
| `IP_ASSEMBLY` | 2075-2262 | IP 分片重组 |
| `CONFIG_MAP_SUPPORT` | 2504-2526, 5210-5258, 6020 | MAP 支持 |
| `CONFIG_MAP_3ADDR_SUPPORT` | 4932-4936, 5217-5251, 6622-6628, 6749-6772 | MAP 3地址 |
| `UAPSD_SUPPORT` | 5135-5165 | UAPSD |
| `A4_CONN` | 1335-1337, 3560-3563, 4457-4469, 4980-5040, 5052-5055, 6711-6773 | A4 连接 |
| `CLIENT_WDS` | 4798-4806, 4972-4978, 5999 | Client WDS |
| `WDS_SUPPORT` | 4834-4836, 4858-4869, 5999-6012 | WDS |
| `MWDS` | 4984-4985, 5199-5208, 5391-5398, 6019-6022 | MWDS |
| `APCLI_SUPPORT` | 4980-5040, 5063-5114, 5174-5283, 5322-5326, 5484-5488, 5889-5893 | AP Client |
| `APCLI_AS_WDS_STA_SUPPORT` | 4966-4971, 5057-5061 | APCLI as WDS |
| `ROAMING_ENHANCE_SUPPORT` | 5485-5488, 5890-5893 | 漫游增强 |
| `DOT1X_SUPPORT` | 3632-3654 | 802.1X |
| `RT_CFG80211_SUPPORT` | 1584-1586, 1903-1906, 3238-3290, 3573-3622, 3891-3895, 3958-3963, 5901-5902, 6712-6728 | cfg80211 |
| `CFG80211_BYPASS` | 3574, 3620, 3893, 3960 | cfg80211 旁路 |
| `WSC_AP_SUPPORT` | 3642-3653 | WSC |
| `PN_UC_REPLAY_DETECTION_SUPPORT` | 798-829 | 单播 PN 重放检测 |
| `DOT11W_PMF_SUPPORT` | 3965-3968 | PMF |
| `DOT11_N_SUPPORT` | 2589-2592, 4110-4173, 4229-4291, 5513-5519, 5531-5537, | 802.11n |
| `HTC_DECRYPT_IOT` | 4471-4701 | HTC 解密 IOT |
| `WIFI_DIAG` | 1015-1017, 4032-4034, 4310-4312, 4418-4429 | WiFi 诊断 |
| `CONN_FAIL_EVENT` | 4430-4442 | 连接失败事件 |
| `SNIFFER_SUPPORT` | 4239-4285, 6201-6206, 6323-6326, 6346-6383 | 嗅探器 |
| `FW_LOG_DUMP` | 4297-4298 | FW 日志转储 |
| `CONFIG_WLAN_SERVICE` | 6238-6247 | WLAN 服务 |
| `STATS_COUNT_SUPPORT` | 4859-4869, 5491-5512, 6249-6251, 6060 | 统计计数 |
| `TR181_SUPPORT` | 5499-5506 | TR-181 |
| `HOSTAPD_MAP_SUPPORT` | 3576-3578 | Hostapd MAP |
| `HOSTAPD_HS_R2_SUPPORT` | 1857-1859, 5539-5574 | Hostapd HS |
| `VENDOR_FEATURE1_SUPPORT` | 1918-1920 | 厂商特性 |
| `CFG_BIG_ENDIAN` | 6220-6222 | 大端配置 |
| `REDUCE_TCP_ACK_SUPPORT` | 6618-6620, 6702-6709 | TCP ACK 减少 |
| `ERR_RECOVERY` | 6642-6648 | 错误恢复 |
| `PKTLOSS_CHK` | 6650-6653, 7203-7392 | 丢包检查 |
| `WH_EVENT_NOTIFIER` | 5018-5027 | WH 事件通知 |
| `ANDLINK_FEATURE_SUPPORT` | 6661-6679 | Andlink |
| `ANDLINK_HOSTNAME_IP` | 6662-6678 | Andlink 主机名 |
| `CONFIG_FAST_NAT_SUPPORT` | 2853, 2957-2960, 6684-6695 | 快速 NAT |
| `WHNAT_SUPPORT` | 6687-6689 | WHNAT |
| `CONFIG_TP_DBG` | 6979-7028, 7040-7047, 7081-7086, 7102-7105, 7123-7125 | TP 调试 |
| `TX_AGG_ADJUST_WKR` | 6781-6808 | TX 聚合调整 |
| `TXRX_STAT_SUPPORT` | 6850-6966 | RTMPGetUserPriority |
| `DABS_QOS` | 2942-2946 | DABS QoS |
| `MAC_REPEATER_SUPPORT` | 2975-2976, 2990-3042, 3197-3234, 3799-3817, 4118-4154, 4129-4154, 5937-5976 | MAC 中继 |
| `HDR_TRANS_SUPPORT` | 3094-3101, 3172-3183, 5362-5370 | 头转换 |
| `HDR_TRANS_RX_SUPPORT` | 3364-3371, 3485-3517 | RX 头转换 |
| `CONFIG_VLAN_GTK_SUPPORT` | 3185-3187 | VLAN GTK |
| `RATE_PRIOR_SUPPORT` | 6319-6321, 6390-6399 | 速率优先级 |
| `WIFI_UNIFIED_COMMAND` | 5259-5262 | WiFi 统一命令 |
| `DHCP_UC_SUPPORT` | 3035-3038 | DHCP 单播 |
| `SNIFFER_SUPPORT` | 6201-6206 | 嗅探器 |
| `INCLUDE_DEBUG_QUEUE` | 6209-6218 | 调试队列 |
| `DBG_CTRL_SUPPORT` | 6208-6218 | 调试控制 |
| `WF_RESET_SUPPORT` | 961-964 | WiFi 复位 |
| `PER_PKT_CTRL_FOR_CTMR` | 1035-1150 | 每包 CTMR 控制 |
| `MAP_R2` | 500 | MAP R2 |
| `MAP_TS_TRAFFIC_SUPPORT` | 2853, 2873-2880 | MAP TS 流量 |
| `DOT11_EHT_BE` | 1339-1348, 3238-3290, 3568, 5648-5652, 5732-5752 | EHT/BE |

---

## 三、函数级调用链分析

### 3.1 TX 路径

#### 3.1.1 wdev_tx_pkts() (6611-6779)
**TX 入口函数**, 由上层 netdev 调用
- **入口检查**: 第 6634-6648 行 — HALT_IN_PROGRESS、SYSTEM_READY、Radio 状态、ERR_RECOVERY、forbid_data_tx
- **第 6637-6639**: 系统未就绪时释放包并 continue
- **第 6680-6695**: FAST_NAT 支持 (将 skb 传递给 HW NAT hook)
- **第 6711-6773**: A4_CONN + MAP_3ADDR 处理
- **第 6774**: 调用 `send_data_pkt()`
- **返回值**: 始终返回 0

#### 3.1.2 send_data_pkt() (1303-1388)
- **VLAN 处理** (1319-1327): `ap_fp_tx_pkt_vlan_tag_handle()` 返回 FALSE 时释放包并 return FAILURE
- **EAPOL 处理** (1332-1350): MLD 模式下替换 SA 为 AP MLD 地址
- **组播帧处理** (1354-1383): 调用 `ap_group_frame_sn()`，MLD 场景下分发给多个 wdev
- **调用** `send_data_pkt_exec()` (1385)

#### 3.1.3 send_data_pkt_exec() (1266-1301)
- **MCU_OFFLOAD 路径** (1274-1285):
  - `ops->fp_tx_pkt_allowed()`: SUCCESS → `ops->fp_send_data_pkt()`
  - PKT_REQUEUE: return PKT_REQUEUE
  - 其他: drop + RELEASE
- **非 MCU_OFFLOAD 路径** (1286-1297): 类似但使用 `ops->tx_pkt_allowed()` 和 `ops->send_data_pkt()`

#### 3.1.4 fp_send_data_pkt() (6557-6608)
- MLO 路径下重定向 pAd/wdev (6569-6578)
- 组播计数 + IGMP_SNOOPING 处理 (6582-6595)
- EAPOL 包入 mgmtq (6599-6600)
- 其他包入 dataq (6602-6606)

#### 3.1.5 RTMPCheckEtherType() (1574-1970)
**以太网帧类型分类核心函数**
- 解析 802.3/LLC/SNAP/VLAN/IPv4/IPv6/EAPOL/1905 等
- 设置 PACKET_SPECIFIC 标志 (DHCP/ARP/PING/EAPOL/IPv4/TCP/VLAN 等)
- DSCP→UP 映射、QoS 映射
- **错误路径**: 第 1591-1595 行 pSrcBuf 为 NULL 时 return FALSE
- **错误路径**: 第 1754-1756 行 Hotspot 检查不通过时 return FALSE
- **错误路径**: 第 1801, 1812 行 ProxyARP/HS 检查 return FALSE
- **多处 return FALSE 无日志**
- 最后根据 UP 设置 WMM 队列 (1962-1968)

#### 3.1.6 MiniportMMRequest() (947-1033)
**管理帧发送入口**
- WF_RESET 检查 (961-964): 正在复位时 return SUCCESS (静默消耗)
- 分配 NDIS 包 (972-978): 失败 return FAILURE
- wdev 查找 (980-989): 失败时释放包 + return FAILURE
- TXS Callback (996-1013): 队列满时 return FAILURE
- 调用 `send_mlme_pkt()` (1025)
- TXS callback 失败时移除回调项 (1028-1029)

#### 3.1.7 tx_pkt_classification() (1152-1251)
**TX 包分类**
- ATE/VERIFICATION/BMC 帧直接返回
- MLO 路径下使用 mld_entry->ba_info
- 判断 TX_MLME_DATAQ_FRAME / TX_MLME_MGMTQ_FRAME
- 判断 TX_FRAG_FRAME / TX_AMSDU_FRAME
- MCU_OFFLOAD 标志设置 (1216-1219)
- 返回 TxFrameType

#### 3.1.8 fill_tx_blk() (1253-1264)
- **函数指针调用**: 根据 MCU_OFFLOAD 标志选择 `ops->fill_offload_tx_blk` 或 `ops->fill_non_offload_tx_blk`

#### 3.1.9 ap_fp_tx_pkt_vlan_tag_handle() (348-498)
详见第 1-500 行分析 — VLAN 标签处理完整逻辑
- 多处 return FALSE 错误路径

#### 3.1.10 RTMPExpandPacketForSwEncrypt() (1973-1994)
`#if defined(SOFT_ENCRYPT) || defined(SW_CONNECT_SUPPORT)`
- 扩展包头部/尾部空间用于软件加密
- 扩展失败 return FALSE

#### 3.1.11 tx_sw_encrypt() (1996-2045)
`#if defined(SOFT_ENCRYPT) || defined(SW_CONNECT_SUPPORT)`
- 插入 LLC/SNAP 封装
- ccmp_encrypt (SW_CONNECT)
- 或 RTMPSoftConstructIVHdr + RTMPSoftEncryptionAction
- 始终 return TRUE

#### 3.1.12 get_frag_num() (6531-6555)
计算分片数量 — 组播/广播不分片

#### 3.1.13 is_amsdu_capable() (892-920)
`#ifdef MT_MAC`
- 组播/广播/DHCP/ARP/EAPOL/PING/WAI 不聚合
- EXPORT_SYMBOL 导出

#### 3.1.14 do_pkt_tmac_ctrl() (1036-1149)
`#ifdef PER_PKT_CTRL_FOR_CTMR`
- **空函数变体**: 所有 `if (0)` 块永远不会执行
- 仅有框架代码，实际无任何包控制生效
- 调用处 (1220-1225): 若启用 PerPktCtrlEnable 则调用

---

### 3.2 RX 路径

#### 3.2.1 rx_packet_process() (6312-6506)
**RX 主分发函数**
- **第 6401-6502**: switch(FC->Type)
  - `FC_TYPE_DATA` (6402-6479):
    - 老包检测 (6425-6430): fRX_ERR_OLD_PKT 时释放并 return
    - `header_packet_process()` (6431-6435): 失败时释放
    - HDR_TRANS 分支 (6437-6477): VLAN/EAPOL 分类处理
    - 非 HDR_TRANS: dev_rx_802_11_data_frm
  - `FC_TYPE_MGMT` (6481-6488): dev_rx_mgmt_frm
  - `FC_TYPE_CNTL` (6490-6497): dev_rx_ctrl_frm
  - default (6499-6502): 释放
- **返回值**: 始终 NDIS_STATUS_SUCCESS (即使释放了包)

#### 3.2.2 header_packet_process() (6183-6310)
**RX 包头部处理/错误检查**
- DataSize == 0 检测 (6192-6197)
- AIR_MONITOR 处理 (6225-6230)
- 统计计数器更新 (6233-6236)
- 调用 `rtmp_chk_rx_err()` (6254-6308): 失败时可选 dump + return INVALID_DATA
- 返回 SUCCESS

#### 3.2.3 rtmp_chk_rx_err() (4404-4916)
**RX 错误检查核心函数**
- **ICV 错误** (4417-4601): 复杂逻辑链
  - 非鲁棒组播 Action 帧跳过 (4447-4456)
  - A4_CONN BMC 丢弃 (4457-4469)
  - HTC_DECRYPT_IOT: AAD_OM 触发逻辑 (4471-4552)
  - 统计计数器更新 (4555-4596)
  - Debug dump (4598-4599)
  - return NDIS_STATUS_FAILURE (4601)
- **CLM 错误** (4604-4623): 组播 Action 跳过 + return FAILURE
- **DeAmsduFail** (4625-4633): return FAILURE
- **TKIP MIC 错误** (4635-4670): 调用 `rtmp_handle_mic_error_event()` + return FAILURE
- **HTC 解密 OK** (4676-4701): 重置 AAD_OM 状态
- **CSO 错误** (4705-4749): Checksum/IP长度/未知下一头错误时 return FAILURE
- **CRC 错误** (4752-4778): RSSI 密度统计 + return FAILURE
- **STA 模式长度检查** (4780-4809): ToDs 包丢弃
- **解密失败** (4811-4902): 多种 CipherErr 处理 + return FAILURE/SUCCESS
- **成功路径** (4915): return NDIS_STATUS_SUCCESS

**返回值未检查问题**: 此函数大量 return NDIS_STATUS_FAILURE 但调用方 `header_packet_process()` 检查了返回值。

#### 3.2.4 indicate_rx_pkt() (3777-3789)
**RX 包分发到具体处理函数**
- AMSDU → `indicate_amsdu_pkt()`
- EAPOL → `indicate_eapol_pkt()`
- HDR_TRANS → `indicate_802_3_pkt()`
- 其他 → `indicate_802_11_pkt()`

#### 3.2.5 indicate_amsdu_pkt() (2817-2842)
- PN 检查 (2823-2829): 失败时释放
- HdrOffset 调整 (2836-2839)
- 调用 `deaggregate_amsdu_announce()`

#### 3.2.6 deaggregate_amsdu_announce() (2675-2815)
**AMSDU 解聚合**
- wdev_idx 有效性检查 (2698-2704)
- 循环解析每个 A-MSDU 子帧 (2711-2810)
  - PayloadSize 有效性检查 (2719)
  - 802.3 头转换 (2726)
  - STA 模式 EAPOL 处理 (2729-2757): MLME 队列
  - AP 模式 VLAN 处理 (2762-2777)
  - `ClonePacket()` + `announce_or_forward_802_3_pkt()` (2789-2793)
  - 子帧填充对齐 (2798-2801)
- 释放原始包 (2813)

#### 3.2.7 indicate_802_3_pkt() (2971-3053)
- PN 检查 (2979-2985)
- MAC_REPEATER DHCP 处理 (2990-3043)
- netdev 查找 (3045-3046): 失败时释放
- 调用 `announce_or_forward_802_3_pkt()` (3051)

#### 3.2.8 indicate_802_11_pkt() (3055-3295)
- wdev_idx 有效性检查 (3067-3073)
- PN 检查 (3075-3081)
- HDR_TRANS 数据路径 (3094-3101)
- AMSDU 转换 (3103-3116)
- 数据长度检查 (3121-3155): 超长时释放
- VLAN 信息获取 (3160-3163)
- 802.11→802.3 转换 (3172-3190)
- MAC_REPEATER 处理 (3194-3236)
- MLO EAPOL 重定向 (3238-3290)
- 调用 `announce_or_forward_802_3_pkt()` (3294)

#### 3.2.9 indicate_ampdu_pkt() (3297-3322)
- 非 AMSDU 大包检测 (3302-3319): 超过 20 次错误后限制日志
- 调用 `ba_reorder()` (3321)

#### 3.2.10 de_fragment_data_pkt() (3324-3522)
**分片重组**
- 首分片处理 (3359-3399): 保存到 FragFrame
- 后续分片 (3400-3459): 校验 SN/FN/PN/大小/重复 LLC
- 重组完成 (3468-3521): 分配新包、更新 RxBlk

#### 3.2.11 announce_or_forward_802_3_pkt() (2844-2968)
- wdev 检查 (2861-2865)
- MAP_TS 处理 (2873-2880)
- VLAN 处理 (2882-2936): 多种策略 (DROP/REPLACE_VID/REPLACE_ALL/ALLOW)
- **第 2929-2931 行**: VLAN 标签插入失败时仅 release 后 return (无错误传播)
- `ops->rx_pkt_foward()` (2938-2939): 决定是否上送 OS
- TRUE → `announce_802_3_packet()` (2961)
- FALSE → 释放包 (2966)

#### 3.2.12 indicate_eapol_pkt() (3730-3775)
- pAd 检查 (3738-3743)
- wcid 有效性检查 (3747-3753)
- PN 检查 (3755-3761)
- pEntry 检查 (3763-3771)
- 调用 `rx_eapol_frm_handle()` (3773)

#### 3.2.13 rx_eapol_frm_handle() (3525-3728)
- 数据大小/SNAP 检查 (3551-3558)
- CFG80211 路径 (3573-3622): STA 模式 EAPOL 队列
- AP 模式分发 (3629-3687): to_mlme / to_daemon 选择
- MLME 报告 (3694-3716)
- 默认释放包 (3726)

#### 3.2.14 rx_data_frm_announce() (5342-5581)
**RX 数据帧通告 — 安全/WPA/分发**
- wdev_idx 检查 (5355-5360)
- `RTMPCheckWPAframe()` (5376):
  - 返回 FALSE (非 EAP): CM 错误释放 / MWDS / STA 安全 / AP 802.1X / Hotspot / AMPDU→indicate_ampdu_pkt / 非 AMPDU→indicate_802_11_pkt
  - 返回 TRUE (EAP): 设置 fRX_EAP → rx_eapol_frm_handle
- **复杂的安全检查链** (5400-5462): 多模式、多条件

#### 3.2.15 rx_802_3_data_frm_announce() (5850-5899)
- CM 错误检查 (5855-5865)
- Hotspot/ProxyARP 处理 (5866-5887)
- AMPDU→indicate_ampdu_pkt / 非 AMPDU→indicate_802_3_pkt

#### 3.2.16 dev_rx_802_3_data_frm() (6038-6082)
- `check_rx_pkt_allowed()` (6048): 失败时 goto drop
- `ops->ieee_802_3_data_rx()` (6061): 返回 TRUE 时 return
- drop: 统计更新 + 释放 (6064-6081)

#### 3.2.17 dev_rx_802_11_data_frm() (6093-6137)
- `check_rx_pkt_allowed()` (6103): 失败时 goto drop
- `ops->ieee_802_11_data_rx()` (6116): 返回 TRUE 时 return
- drop: 统计更新 + 释放 (6119-6136)

#### 3.2.18 dev_rx_mgmt_frm() (3884-4041)
**管理帧处理**
- wcid/link_wcid 恢复 (3898-3899)
- pEntry 查找 (3907-3915)
- 数据大小检查 (3928-3933)
- 重复帧检测 (3936-3937): rx_chk_duplicate_mgmt_frame
- Hotspot DLS 处理 (3940-3951)
- CFG80211 管理帧处理 (3958-3963)
- PMF 处理 (3965-3968)
- AP: `ap_dev_rx_mgmt_frm()` (4007)
- STA: `sta_dev_rx_mgmt_frm()` (4028)
- 释放包 (4040)

#### 3.2.19 dev_rx_ctrl_frm() (4093-4313)
**控制帧处理**
- BAR (4112-4172): wcid 匹配、bar_process、tear_down
- PS-Poll (4176-4226): Aid 匹配、RtmpHandleRxPsPoll
- BlockAck (4231-4289): 调试输出
- TRIGGER (4292-4299)
- ACK (4302-4304): AckCounter
- 释放包 (4312)

#### 3.2.20 sta_rx_pkt_allow() (4926-5329)
`#if defined(CONFIG_STA_SUPPORT) || defined(APCLI_SUPPORT)`
**STA/APCLI 模式 RX 包准入检查**
- 返回 hdr_len (成功) 或 FALSE (丢弃)
- 复杂条件链: WDS/A4/MAP/APCLI/PS-Poll/UAPSD
- 多处 return FALSE 路径

#### 3.2.21 check_rx_pkt_allowed() (5904-6035)
**通用 RX 包准入 — pEntry 查找 + 权限检查**
- unicast → entry_get
- multicast/broadcast → research_entry
- AIR_MONITOR 查找
- MAC_REPEATER 重定向
- `ops->rx_pkt_allowed()` 回调 (5983-5989)
- WDS/MWDS 自动学习 (5999-6022)
- Class2/3 错误检查 (6017-6023)
- 返回 pEntry 或 NULL

#### 3.2.22 research_entry() (3791-3829)
**MAC 表查找 — AP/STA/Repeater 模式**

#### 3.2.23 check_rx_pkt_pn_allowed() (728-831)
**PN 重放检测**
- Wep=0 → TRUE (直接通过)
- 无效 wcid → TRUE
- 空 pEntry/wdev → TRUE
- 单播 PN 检查 (798-829): `#ifdef PN_UC_REPLAY_DETECTION_SUPPORT`
- 组播 PN 检查 (758-797): CCMP/GCMP/TKIP
- 第 754-756 行: key_idx > 3 直接 return TRUE (无条件)

#### 3.2.24 rx_chk_duplicate_frame() (5721-5805)
**重复帧检测**
- AMPDU 跳过 (5736-5737)
- MLO 路径 (5744-5756)
- NULL/QoS NULL 跳过 (5761-5763)
- AMSDU 特殊处理 (5776-5793)
- 重复帧返回 FAILURE (5803-5804)

#### 3.2.25 rx_chk_duplicate_mgmt_frame() (5807-5848)
管理帧重复检测 — 类似但更简化

#### 3.2.26 rx_chk_amsdu_invalid_frame() (5631-5719)
AMSDU 攻击检测

#### 3.2.27 rtmp_handle_mic_error_event() (4315-4353)
MIC 错误事件分发 — AP/STA 路径分别处理

---

### 3.3 AMPDU/AMSDU 相关函数

| 函数 | 行号 | 功能 |
|------|------|------|
| `indicate_ampdu_pkt()` | 3297-3322 | AMPDU 入口 → ba_reorder |
| `indicate_amsdu_pkt()` | 2817-2842 | AMSDU 入口 → deaggregate_amsdu_announce |
| `deaggregate_amsdu_announce()` | 2675-2815 | A-MSDU 子帧解聚合核心 |
| `rx_chk_amsdu_invalid_frame()` | 5631-5719 | AMSDU 攻击检测 |
| `amsdu_non_ampdu_sanity()` | 5583-5604 | 非 AMPDU AMSDU 完整性检查 |
| `is_amsdu_capable()` | 892-920 | 判断包是否可 AMSDU 聚合 |

---

### 3.4 辅助工具函数

| 函数 | 行号 | 功能 |
|------|------|------|
| `dump_rxblk()` | 531-557 | RX_BLK 调试 dump |
| `dump_txblk()` | 560-583 | TX_BLK 调试 dump |
| `parse_RXV_packet_v2()` | 652-725 | RXV 包解析 |
| `ParseRxVStat_v2()` | 588-650 | RX 向量统计解析 |
| `Update_Rssi_Sample()` | 2657-2673 | RSSI 采样更新 |
| `Update_Snr_Sample()` | 2623-2655 | SNR 采样更新 |
| `ComposeNullFrame()` | 2326-2340 | 空帧组装 |
| `RTMPCalcDuration()` | 1421-1446 | 传输持续时间计算 |
| `CheckQosMapUP()` | 1464-1506 | DSCP→UP 映射 |
| `check_dscp_mapped_up()` | 1509-1522 | DSCP 优先级映射 |
| `enable_tx_burst()` | 2265-2282 | TX Burst 启用 |
| `disable_tx_burst()` | 2284-2301 | TX Burst 禁用 |
| `query_tx_burst_prio()` | 2303-2324 | TX Burst 优先级查询 |
| `detect_wmm_traffic()` | 2533-2609 | WMM 流量检测 |
| `mt_detect_wmm_traffic()` | 2342-2352 | WMM 流量检测(精简) |
| `mt_dynamic_wmm_be_tx_op()` | 2354-2459 | 动态 WMM BE TX_OP |
| `call_traffic_notifieriers()` | 852-864 | 流量通知链调用 |
| `register_traffic_notifier()` | 870-878 | 注册流量通知 |
| `unregister_traffic_notifier()` | 883-890 | 注销流量通知 |
| `Get_OBSS_AirTime()` | 2461-2467 | 获取 OBSS 空中时间 |
| `Reset_OBSS_AirTime()` | 2469-2481 | 复位 OBSS 空中时间 |
| `Get_My_Tx_AirTime()` | 2483-2488 | 获取 TX 空中时间 |
| `Get_My_Rx_AirTime()` | 2490-2495 | 获取 RX 空中时间 |
| `Get_EDCCA_Time()` | 2497-2501 | 获取 EDCCA 时间 |
| `tmr_handler()` | 841-847 | 定时器帧处理 |
| `rx_time_pri_mgmt_frame()` | 5606-5629 | 时间优先级管理帧判断 |
| `AckCounter()` | 4064-4091 | ACK 计数 |
| `dev_rx_no_foward()` | 4919-4922 | 始终返回 TRUE |
| `rtmp_IpAssembleHandle()` | 2162-2261 | IP 分片重组处理 |
| `tr_ctl_init()` | 7030-7094 | tr_ctl 初始化 |
| `tr_ctl_exit()` | 7096-7128 | tr_ctl 清理 |
| `tx_flow_set_state_block()` | 7150-7183 | TX 流控设置 |
| `tx_flow_check_if_blocked()` | 7185-7188 | TX 流控检查 |
| `tx_flow_check_state()` | 7190-7199 | TX 流控状态查询 |
| `is_udp_packet()` | 6810-6849 | UDP 包判断 |
| `wifi_txrx_parmtrs_dump()` | 7402-7560 | IXIA C50 调试 |
| `pktloss_chk_func()` | 7271-7391 | 丢包检查函数 |
| `rx_delay_ctl_algo()` | 6973-6975 | 空函数 |
| `tp_dbg_history()` | 6982-7027 | TP 调试历史 |

---

## 四、所有空函数 / 直接 return 函数清单

| 函数名 | 行号 | 类型 | 说明 |
|--------|------|------|------|
| `rx_delay_ctl_algo()` | 6973-6975 | 完全空函数 | 声明了定时器函数但函数体为空 |
| `dev_rx_no_foward()` | 4919-4922 | 直接 return TRUE | 占位函数 |
| `do_pkt_tmac_ctrl()` | 1036-1149 | 框架函数 | 所有 `if(0)` 块永不执行 |
| `dbg_diag_deque_log()` | 503-528 | 条件空函数 | DBG_DIAGNOSE 宏关闭时为空 |
| `is_hotspot_disabled_for_wdev()` | 1539-1542 | 直接 return true | #else 分支 (CONFIG_HOTSPOT_R2 未定义时) |
| `sta_rx_fwd_hnd()` | 5331-5337 | 直接 return TRUE | STA 模式下直接上送 OS |

---

## 五、返回值未检查 / 错误静默消耗

### 5.1 函数指针 ops 调用 (多处)
- `ops->fp_tx_pkt_allowed()` (1275): 返回值 checked (3 路分支)
- `ops->fp_send_data_pkt()` (1278): 返回值返回给上层
- `ops->tx_pkt_allowed()` (1287): checked
- `ops->send_data_pkt()` (1290): 返回值返回给上层
- `ops->ieee_802_3_data_rx()` (6061): 返回值 checked
- `ops->ieee_802_11_data_rx()` (6116): 返回值 checked
- `ops->rx_pkt_foward()` (2938-2939): 返回值 checked (决定是否上送)
- `ops->rx_pkt_allowed()` (5983-5989): 返回值 checked
- `ops->mac_entry_lookup()` (2739, 4199): **第 2741 行先 ASSERT 再使用, 第 4199 行未检查返回值直接使用 pEntry**

### 5.2 潜在未检查返回值的函数调用

| 调用位置 | 函数 | 风险 |
|---------|------|------|
| 第 862 行 | `mt_notify_call_chain()` | ret 被返回给调用方，但调用链中某个处理器失败不会被记录 |
| 第 1029 行 | `TxsRemoveCbEntry()` | 不检查移除是否成功 |
| 第 2739 行 | `ops->mac_entry_lookup()` | 仅 ASSERT，release 版本可能无断言 |
| 第 3434 行 | `INC_COUNTER64()` | 宏无返回值 |
| 第 6234-6236 行 | 各种计数器 | 无条件累加 |

### 5.3 已知错误静默消耗

| 行号 | 场景 | 后果 |
|------|------|------|
| 961-964 | WF_RESET 时 MiniportMMRequest return SUCCESS | 静默丢弃管理帧 |
| 1303-1388 | send_data_pkt 中 VLAN 处理失败 | 包释放，错误计数增加 |
| 2668-2672 | Update_Rssi_Sample 中无保护 | 直接写入 |
| 6637-6639 | wdev_tx_pkts 系统未就绪 | 释放包，统计增加 |
| 6655-6658 | forbid_data_tx | 释放包，统计增加 |
| 6192-6197 | DataSize=0 时仅记录日志后返回 | INVALID_DATA |
| 6254-6308 | rtmp_chk_rx_err 返回 FAILURE | 包丢弃 |

---

## 六、所有函数指针注册和调用位置

### 6.1 wdev_ops 函数指针

本文件中通过 `wdev->wdev_ops` 调用的函数指针:

| 函数指针 | 调用位置 | 注册位置(外部) |
|---------|---------|--------------|
| `ops->fill_offload_tx_blk()` | 1259 | 外部注册 — **闭源/未在本仓库实现** |
| `ops->fill_non_offload_tx_blk()` | 1261 | 外部注册 |
| `ops->fp_tx_pkt_allowed()` | 1275 | 外部注册 |
| `ops->fp_send_data_pkt()` | 1278 | 外部注册 |
| `ops->tx_pkt_allowed()` | 1287 | 外部注册 |
| `ops->send_data_pkt()` | 1290 | 外部注册 |
| `ops->send_mlme_pkt()` | 1395 | 外部注册 |
| `ops->rx_pkt_allowed()` | 5983-5984 | 外部注册 |
| `ops->rx_pkt_foward()` | 2938-2939 | 外部注册 |
| `ops->ieee_802_3_data_rx()` | 6061 | 外部注册 |
| `ops->ieee_802_11_data_rx()` | 6116 | 外部注册 |
| `ops->mac_entry_lookup()` | 2739, 4199 | 外部注册 |

**所有 wdev_ops 函数指针均在本文件中作为调用方存在，定义在外部。**

### 6.2 chip_op 函数指针

| 函数指针 | 调用位置 | 备注 |
|---------|---------|------|
| `chip_dbg->dump_wtbl_mlo_omac` | 6284-6285, 6294-6295 | 条件调用，判空后调用 |

---

## 七、闭源 / 未在本仓库实现的函数

| 函数名 | 引用行号 | 说明 |
|--------|---------|------|
| `wdev_search_by_wcid()` | 93 | 外部定义 |
| `wdev_search_by_band_omac_idx()` | 101-102 | 外部定义 |
| `TmrReportParser()` | 845 | 外部定义 |
| `mt_notify_call_chain()` | 862 | 外部定义 |
| `mt_notify_chain_register()` | 875 | 外部定义 |
| `mt_notify_chain_unregister()` | 888 | 外部定义 |
| `wdev_search_by_address()` | 980 | 外部定义 |
| `TxsInsertCbEntry()` | 1001 | 外部定义 |
| `TxsRemoveCbEntry()` | 1029 | 外部定义 |
| `send_mlme_pkt()` (ops->send_mlme_pkt) | 1395 | 函数指针调用 |
| `bar_process()` | 4163 | 外部定义 |
| `ba_rec_session_tear_down()` | 4169 | 外部定义 |
| `ba_reorder()` | 3321 | 外部定义 |
| `RtmpHandleRxPsPoll()` | 4218 | 外部定义 |
| `RTMP_AP_ADJUST_EXP_ACK_TIME()` | 2594 | 宏/外部定义 |
| `RTMP_AP_RECOVER_EXP_ACK_TIME()` | 2601 | 宏/外部定义 |
| `ConvertToSnr()` | 2644 | 外部定义 |
| `ap_dev_rx_mgmt_frm()` | 4007 | 外部定义 |
| `sta_dev_rx_mgmt_frm()` | 4028 | 外部定义 |
| `ap_chk_cl2_cl3_err()` | 6018 | 外部定义 |
| `ap_group_frame_sn()` | 1360 | 外部定义 |
| `RtmpOsVLANInsertTag()` | 395, 2928 | 外部定义 |
| `igmp_snoop_non_offload()` | 6587 | 外部定义 |
| `qm_ops->enq_mgmtq_pkt()` | 6600 | 函数指针 |
| `qm_ops->enq_dataq_pkt()` | 6605 | 函数指针 |
| `HW_SET_TX_BURST()` | 2278, 2297 | 宏/外部 |
| `HW_SET_ASIC_WCID_AAD_OM()` | 4491, 4501 | 外部定义 |
| `HW_SET_PBC_CTRL()` | 2410, 2453 | 外部定义 |
| `MtCmdCr4Set()` | 2372, 2417 | 外部定义 |
| `CFG80211_HandleMgmtFrame()` | 3960 | 外部定义 |
| `announce_802_3_packet()` | 2961 | 外部定义 (仅调用，本文件未实现) |

**注意**: `announce_802_3_packet()` 是 `EXPORT_SYMBOL`，但定义不在本文件中 — 它是对外导出的接口，实现在其他模块。

---

## 八、锁 / 内存 / 循环边界

### 8.1 RCU 锁
| 行号 | 操作 |
|------|------|
| 1186 | `mt_rcu_read_lock()` (DOT11_EHT_BE) |
| 1191 | `rcu_dereference(pMacEntry->mld_entry)` |
| 1248 | `mt_rcu_read_unlock()` |
| 3248 | `mt_rcu_read_lock()` (DOT11_EHT_BE MLO) |
| 3253 | `mt_rcu_read_unlock()` |
| 3257 | `entry_get(pAd, mld_entry->setup_link_wcid)` RCU unlock 后使用 |

**第 3257 行潜在问题**: `rcu_read_unlock()` 后使用 `mld_entry->setup_link_wcid`，但 mld_entry 本身是在 RCU 临界区内通过 `rcu_dereference()` 获取的。解锁后 mld_entry 可能被释放。

### 8.2 循环边界

| 行号 | 循环 | 边界条件 |
|------|------|---------|
| 516 | `for (QueIdx = 0; QueIdx < 4; QueIdx++)` | 4 AC 队列 |
| 643 | `for (i = 0; i < MAX_RSSI_LEN; i++)` | RSSI 长度 |
| 2313 | `for (i = 0; i < MAX_PRIO_NUM; i++)` | 优先级数 |
| 2642 | `for (ant_idx = 0; ant_idx < ant_max; ant_idx++)` | 天线数 |
| 2711 | `while (DataSize > LENGTH_802_3)` | AMSDU 子帧循环 |
| 6630 | `for (Index = 0; Index < pkt_cnt; Index++)` | 包列表 |
| 7075 | `for (Index = 0; Index < num_of_tx_ring; Index++)` | TX ring 数 |
| 7108 | `for (Index = 0; Index < tx_res_num; Index++)` | TX 资源数 |
| 7136 | `for (wdev_idx = 0; wdev_idx < WDEV_NUM_MAX; wdev_idx++)` | wdev 列表 |

---

## 九、关键函数深度追溯

### 9.1 RTMPSendPackets — 未在本文件中找到

**`RTMPSendPackets` 函数名在本文件中未出现**。该函数作为数据发送核心入口在已知问题点中被提及，但其定义不在 `cmm_data.c` 中。

通过 Grep 定位:
```bash
# 此函数在 cmm_data.c 中不存在
# 可能在 os/linux/ 或其他文件中定义
```

与此相关的本文件 TX 入口为 `wdev_tx_pkts()` (第 6611 行)。

### 9.2 announce_802_3_packet() — 未在本文件中实现

第 2961 行调用 `announce_802_3_packet()`，声明为 EXPORT_SYMBOL，但定义不在本文件中。这是 GPL 兼容包装层的一部分。

### 9.3 RTMPFreeTXRxPacket — 未在本文件中找到

**`RTMPFreeTXRxPacket` 函数名在本文件中未出现**。本文件中包释放使用 `RELEASE_NDIS_PACKET()` 宏。

### 9.4 接收帧校验链 (rtmp_chk_rx_err → header_packet_process)

完整错误检查链:
```
header_packet_process() (6183)
  └─ rtmp_chk_rx_err() (4404) → 检查: ICV/CLM/DeAmsduFail/TKIP MIC/CSO/CRC/解密错误
      └─ chk_rx_group_addressed_non_robust_action() (4372) → 组播Action跳过ICV/CLM
      └─ rtmp_handle_mic_error_event() (4315) → MIC错误事件分发
```

### 9.5 帧类型分发链 (rx_packet_process)

```
rx_packet_process() (6312)
  ├─ FC_TYPE_DATA → header_packet_process() → dev_rx_802_3_data_frm() / dev_rx_802_11_data_frm()
  │                  └─ check_rx_pkt_allowed() → ops->ieee_802_3_data_rx()
  │                                              ops->ieee_802_11_data_rx()
  ├─ FC_TYPE_MGMT → header_packet_process() → dev_rx_mgmt_frm()
  └─ FC_TYPE_CNTL → dev_rx_ctrl_frm()
```

---

## 十、涉及的其它模块

| 模块 | 关联方式 |
|------|---------|
| `mt_wifi` (核心驱动) | 本文件所属模块 |
| `warp_driver` (WARP/WED) | QM ops、函数指针注册 |
| `hdev` (硬件抽象层) | hdev_ctrl、HW_IO_READ/WRITE |
| `chip/mt7992` | 芯片特定操作 (chip_op) |
| cfg80211 | `RT_CFG80211_SUPPORT` 路径 |
| OS 抽象层 | `sk_buff`、`net_device` 操作 |
| Linux 内核 crypto | `ccmp_encrypt` (SW_CONNECT) |

---

## 十一、EXPORT_SYMBOL

| 导出符号 | 行号 |
|---------|------|
| `is_amsdu_capable` | 920 |

本文件中仅 1 处 EXPORT_SYMBOL。

---

## 十二、总体评价

**代码质量**:
- cmm_data.c 是一个非常复杂的数据路径文件 (7562 行)，覆盖 TX/RX 全路径
- 错误检查总体较为完善，多数关键路径有返回值检查
- 存在少量错误静默消耗点 (WF_RESET、空函数)

**关键风险**:
1. `do_pkt_tmac_ctrl()` 是伪装成实现的空框架 — 所有 `if(0)` 块永不执行
2. `rx_delay_ctl_algo()` 是完全空函数，定时器注册了但什么都不做
3. `dev_rx_no_foward()` 始终返回 TRUE，是占位实现
4. 第 3257 行 RCU unlock 后使用 mld_entry 的潜在安全问题
5. 第 961-964 行 WF_RESET 时管理帧被静默丢弃 (return SUCCESS)
6. wdev_ops 所有函数指针都在外部注册 — 空指针风险由外部保证

**条件编译宏**: 共识别约 80+ 个不同的条件编译宏，其中 `CONFIG_AP_SUPPORT`、`CONFIG_STA_SUPPORT`、`MT_MAC`、`VLAN_SUPPORT` 使用最频繁。

---

*报告结束 — 文件 7562 行全部追溯完成*
