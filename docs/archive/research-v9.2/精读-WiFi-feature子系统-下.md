# WiFi feature 子系统精读（下半）

> 日期：2026-06-23
> 来源：代码阅读计划-24模块总览 第三层 3.1（下）
> 文件：package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/{mbss_11v,mbo,rrm,wapp,hs_r2,mlr,t2lm,oce,ps,whc,wps,cosr}/

---

## 1. MBSS 11v (多 BSS + 11v BSS Transition)

### 1.1 编译条件
- `#ifdef DOT11V_MBSSID_SUPPORT`（mbss_11v.c:24）
- 子宏：`APCLI_CFG80211_SUPPORT`（ApCli 侧多 BSSID 解析）、`DOT11_EHT_BE`（MLT IE offset）、`MAC_ADDR_ADJACENT_CHK`
- rules.mk 无条件编译 `mbss_11v.o`，由源文件内宏控制

### 1.2 dat 参数
| 参数名 | 说明 | 读取位置 |
|--------|------|----------|
| `dot11v_BssidNum[]` | per-band 11v BSSID 数量 | mbss_11v.c:316, `ad->ApCfg.dot11v_BssidNum[]` |
| `dot11v_mbssid_bitmap` | 11v MBSSID bitmap | mbss_11v.c:336 |
| `dot11v_max_indicator[]` | per-group Max BSSID Indicator | mbss_11v.c:490, `pAd->ApCfg.dot11v_max_indicator[]` |
| `transmitted_bss_bitmap` | 芯片能力：传输 BSS bitmap | hc_get_chip_cap() |

### 1.3 核心数据结构
- `struct mbss_11v_ctrl` — per-BSS 11v 控制器，嵌入 `BSS_STRUCT.mbss_11v`
  - `mbss_11v_enable` — 模式：MBSS_11V_NONE/T/NT/CH
  - `mbss_11v_member` — LIST_HEADER，成员 BSS 链表
  - `mbss_11v_t_bss` / `mbss_11v_t_bss_idx` — 传输 BSS 指针/索引
  - `mbss_11v_nt_bss_num` / `mbss_11v_ch_bss_num` — NT/CH 成员计数
  - `mbss_11v_max_bssid_indicator` — Max BSSID Indicator
  - `mbss_11v_grp_idx` — 传输组索引
- `struct mbss_11v_member_node` — 成员节点（role_bss 指针、role 枚举）
- `enum mbss_11v_mode` — MBSS_11V_NONE=0, MBSS_11V_T=1, MBSS_11V_NT=2, MBSS_11V_CH=3
- `struct mbss_query_info` — MBSSID IE 查询信息（tim_ie_offset、cap_info_offset、mlt_ie_offset）

### 1.4 核心函数
| 函数 | 逻辑 |
|------|------|
| `mbss_11v_init(ad, mbss)` | 初始化链表、自旋锁，设置 enable=MBSS_11V_NONE |
| `mbss_11v_exit(ad, mbss)` | 释放链表、自旋锁 |
| `mbss_11v_group_add(ad, wdev)` | 将 BSS 加入 11v 组，计算 max_bssid_indicator，返回 dot11v_mbssid_idx |
| `mbss_11v_group_remove(ad, wdev)` | 从 11v 组移除 BSS |
| `mbss_11v_get_tx_wdev(ad, wdev, mbss, bMakeBeacon)` | 非 TX BSS 返回 TX BSS 的 wdev（用于 beacon 更新） |
| `mbss_11v_tim_ie_handle(ad, wdev, mbss, pBeaconFrame, FrameLen)` | 处理 beacon 中 TIM IE 和 MBSSID IE，更新各 NT BSS 的 tim/cap/mlt offset |
| `mbss_11v_set_if_addr_gen3(ad, wdev)` | MT7915+ 芯片的 per-band 11v 地址分配（基于 max_indicator 的 LSB 位掩码） |
| `mbss_11v_bssid_num_to_max_indicator(bssid_num)` | 将 BSSID 数量转换为 max_bssid_indicator 值 |
| `parse_mbssid_data(ad, ftype, bssid, tsf, ...)` | 解析 Multiple BSSID IE（APCLI_CFG80211_SUPPORT），生成非 TX BSSID 的 probe response |
| `gen_new_bssid(bssid, max_bssid, mbssid_index, new_bssid)` | 根据 transmitted BSSID 和 index 计算非 TX BSSID |
| `gen_new_ie(ie, ielen, subelement, subie_len, new_ie)` | 合并 TX BSS IE 和非 TX BSS profile IE，生成完整 IE |

### 1.5 与 hw_ctrl 交互
- **不直接与 hw_ctrl 交互**
- 通过 `bss_mngr_query_mbssid_ie()` 查询 BSS 管理器获取 MBSSID IE
- 通过 `UpdateBeaconHandler()` 触发 beacon 更新
- `MtAsicSetMbssWdevIfAddrGen2()` — 设置 MBSS WDEV 接口地址（Asic 层）
- ApCli 侧通过 `REPORT_MGMT_FRAME_TO_MLME()` 上报解析后的非 TX BSS beacon

### 1.6 对 AP 模式的影响
- 11v MBSSID 允许多个 BSS 共享同一传输 BSS 的 beacon，减少空口开销
- 非 TX BSS 通过 MBSSID Index IE 标识，STA 可通过 transmitted BSS 发现所有非 TX BSS
- 对 AP 性能正面影响：减少多 BSS 的 beacon 空口开销
- 潜在风险：BSS 地址分配逻辑复杂，配置错误可能导致 BSSID 冲突

### 1.7 MT7992 兼容性
- **完全兼容**，无 MT7992 排除条件
- `mbss_11v_set_if_addr_gen3()` 适用于 MT7915 及后续芯片（包括 MT7992）
- `MAC_ADDR_ADJACENT_CHK` 宏控制多 band MAC 地址邻接检查

---

## 2. MBO (Mobile Offload)

### 2.1 编译条件
- `#if defined(MBO_SUPPORT) || defined(OCE_SUPPORT)`（mbo.c:28）— MBO 和 OCE 共享同一文件
- 子宏：`CONFIG_AP_SUPPORT`（AP 侧）、`CONFIG_STA_SUPPORT`（STA 侧）、`WAPP_SUPPORT`、`DOT11K_RRM_SUPPORT`、`DOT11R_FT_SUPPORT`、`DOT11W_PMF_SUPPORT`、`CONFIG_HOTSPOT_R2`、`CONFIG_DOT11V_WNM`、`AP_SCAN_SUPPORT`

### 2.2 dat 参数
- **无直接 dat 参数**，MBO 通过 ioctl/proc 命令和 daemon 通信
- `MBO_MsgHandle(pAd, Param, Value)` — 运行时参数设置（mbo.c:902）
  - `PARAM_MBO_AP_ASSOC_DISALLOW` — 关联禁止原因
  - `PARAM_MBO_AP_CAP` — MBO 能力指示
  - `PARAM_MBO_AP_CDCP` — Cellular Data Connection Preference
  - `PARAM_MBO_AP_BSS_TERM` — BSS 终止
- `SetMboNRIndicateProc()` — 触发 Neighbor Report 上报
- `SetMboChPrefProc()` — 设置信道偏好

### 2.3 核心数据结构
- `MBO_CTRL`（即 `struct _MBO_CTRL`）— per-wdev MBO 控制器，嵌入 `wdev->MboCtrl`
  - `bMboEnable` — MBO 使能
  - `MboCapIndication` — MBO 能力指示字节
  - `AssocDisallowReason` — 关联禁止原因
  - `CellularPreference` — 蜂窝偏好
  - `TransitionReason` — 转换原因
  - `ReAssocDelay` — 重关联延迟
  - `npc[MBO_NPC_MAX_LEN]` — 非偏好信道列表
  - `MBOIE[MAX_MBO_IE_LEN]` / `MboIELen` — 预构建 MBO IE
- `MBO_ATTR_STRUCT` — MBO 属性结构（AttrID、AttrLen、AttrBody）
- `MBO_STA_CH_PREF_CDC_INFO` — STA 信道偏好和 CDC 信息
- `MBO_MSG` — MBO 消息（ifindex、MsgType、MsgBody）
- `MBO_EVENT_STA_DISASSOC` — STA 断开关联事件
- `MBO_EVENT_BSS_TERM` — BSS 终止事件（TsfLowPart、TsfHighPart）
- `DAEMON_EVENT_NR_LIST` — Neighbor Report 列表
- `wapp_nr_info` — Neighbor Report 信息（Bssid、BssidInfo、RegulatoryClass、ChNum、PhyType、CandidatePref 等）
- MBO OUI：`{0x50, 0x6f, 0x9a, 0x16}`

### 2.4 核心函数
| 函数 | 逻辑 |
|------|------|
| `MboInit(pAd)` | 清零所有 BSS 和 STA 的 MboCtrl |
| `MakeMboOceIE(pAd, wdev, pEntry, pFrameBuf, pFrameLen, FrameType)` | 构造 MBO+OCE IE（OUI + 属性），同时调用 MBO 和 OCE 属性收集 |
| `MboCollectAttribute(pAd, wdev, pAttrLen, pAttrBuf, FrameType)` | 根据帧类型收集 MBO 属性（CAP/ASSOC_DISALLOW 等） |
| `MboInsertAttrById(wdev, pAttrTotalLen, pAttrBuf, AttrId)` | 按 AttrId 插入单个 MBO 属性 |
| `MboParseStaMboIE(pAd, wdev, pEntry, buf, len, MboFrameType)` | 解析 STA 的 MBO IE（CDC、NPC） |
| `MboParseStaNPCElement(pAd, wdev, PktContent, ElementLen, pMboStaCHInfo, MboFrameType)` | 解析非偏好信道元素 |
| `MboUpdateNRElement(pAd, pWdev, pBssEntry, pNeighborEntry, pMyOwnBssNum)` | 更新 Neighbor Report 元素（BssidInfo、PhyType、CandidatePref 等） |
| `MboIndicateNeighborReportToDaemon(pAd, pWdev, AppendMode, ReportNum)` | 上报 Neighbor Report 列表给 daemon |
| `MBO_MsgHandle(pAd, Param, Value)` | 处理 daemon 下发的 MBO 参数 |
| `MboBssTermStart(pAd, pWdev, countdown)` | 启动 BSS 终止倒计时 |
| `MboCheckBssTermination(pAd)` | 检查 BSS 终止倒计时，到期后通过 RTEnqueueInternalCmd 执行 |
| `MboIndicateStaInfoToDaemon(pAd, pStaInfo, MsgType)` | 上报 STA 信息给 daemon |
| `MboIndicateStaDisassocToDaemon(pAd, pStaDisassocInfo, MsgType)` | 上报 STA 断开关联事件 |
| `Send_WNM_Notify_Req_toAP(pAd, wdev)` | 发送 WNM Notification Request 帧 |

### 2.5 与 hw_ctrl 交互
- **不直接与 hw_ctrl/MCU 交互**
- 通过 `RtmpOSWrielessEventSend()` 向用户态 daemon 发送 wext 事件
- `RTEnqueueInternalCmd(pAd, CMDTHREAD_BSS_TERM, ...)` — BSS 终止通过内部命令执行
- `UpdateBeaconHandler()` — MBO 参数变更后更新 beacon
- 与 RRM 联动：`IS_RRM_ENABLE(wdev)` 检查 RRM 是否使能
- 与 FT 联动：Neighbor Report 中填充 FT Mobility Domain 信息
- nl80211 路径（RT_CFG80211_SUPPORT）：`nl80211_send_wapp_qry_rsp()` 发送事件

### 2.6 对 AP 模式的影响
- MBO（Wi-Fi Alliance Mobile Offload）实现 AP 引导 STA 在不同 AP 间切换
- BTM（BSS Transition Management）配合 MBO 实现 AP 主动引导 STA 漫游
- Neighbor Report 上报帮助 daemon 做出引导决策
- CDC（Cellular Data Connection）偏好允许 AP 了解 STA 的蜂窝连接状态
- 对 AP 性能正面影响：优化 STA 漫游决策，提升整体网络质量
- 潜在风险：daemon 不可用时 MBO 功能失效

### 2.7 MT7992 兼容性
- **完全兼容**，无 MT7992 排除条件
- MBO 是纯协议层特性，与芯片型号无关

---

## 3. RRM (Radio Resource Measurement)

### 3.1 编译条件
- `#ifdef DOT11K_RRM_SUPPORT`（rrm.c:22, rrm_sanity.c:23, rrm_tlv.c:22）
- 子宏：`CONFIG_AP_SUPPORT`、`CONFIG_STA_SUPPORT`、`AP_SCAN_SUPPORT`、`USE_BEACON_REPORT_FOR_NEIGHBOR_REPORT`、`RT_CFG80211_SUPPORT`、`CUSTOMER_VENDOR_IE_SUPPORT`、`CONFIG_MAP_SUPPORT`、`DOT11_VHT_AC`、`WAPP_SUPPORT`、`MTK_HOSTAPD_SUPPORT`

### 3.2 dat 参数
| 参数名 | 说明 | 读取位置 |
|--------|------|----------|
| `RRMEnable` | per-BSS RRM 使能（0/1），支持 `;` 分隔 | ap_profile.c:2398, `wdev.RrmCfg.bDot11kRRMEnable` |

### 3.3 核心数据结构
- `RRM_CONFIG` — per-wdev RRM 配置，嵌入 `wdev->RrmCfg`
  - `bDot11kRRMEnable` / `bDot11kRRMEnableSet` — 使能标志
  - `max_rrm_capabilities` / `rrm_capabilities` — RRM 能力位图（RRM_CAPABILITIES）
  - `bDot11kRRMNeighborRepTSFEnable` — Neighbor Report TSF 使能
  - `QuietCB` — Quiet 状态控制块
- `RRM_QUIET_CB` — Quiet 控制块（QuietPeriod、QuietDuration、QuietOffset、QuietState、QuietOffsetTimer、QuietTimer）
- `RRM_NEIGHBOR_REP_INFO` — Neighbor Report 信息
- `RRM_BSSID_INFO` — BSSID 信息位图（APReachAble、Security、HT、VHT、HE、EHT 等）
- `RRM_BEACON_REQ_INFO` — Beacon Request 信息
- `RRM_EVENT_HEADER` — RRM 事件头
- RRM 状态枚举：`RRM_QUIET_IDLE`、`RRM_QUIET_SILENT` 等

### 3.4 核心函数
| 函数 | 逻辑 |
|------|------|
| `RRM_CfgInit(pAd)` | 初始化所有 BSS/STA 的 RrmCfg，设置 Quiet 参数和默认能力 |
| `RRM_QuietUpdata(pAd)` | 更新 Quiet 状态机 |
| `Set_Dot11kRRM_Enable_Proc(pAd, arg)` | ioctl 设置 RRM 使能 |
| `Set_Dot11kRRM_Enable(pAd, enable)` | 使能/禁用 RRM，更新能力位图 |
| `set_rrm_capabilities(pAd, rrm_capabilities)` | 设置 RRM 能力位图 |
| `RRM_PeerNeighborReqAction(pAd, Elem)` | 处理 STA 的 Neighbor Report Request |
| `RRM_PeerMeasureRepAction(pAd, Elem)` | 处理 STA 的 Measurement Report |
| `RRM_PeerMeasureReqAction(pAd, Elem)` | 处理 STA 的 Measurement Request |
| `RRM_BeaconReportHandler(pAd, pBcnReq, pMeasureRep)` | 处理 Beacon Report |
| `rrm_send_beacon_req(pAd, ...)` | 发送 Beacon Request 给 STA |
| `rrm_send_nr_rsp_param(pAd, ...)` | 发送 Neighbor Report Response 参数 |
| `compose_rrm_nrrsp_ie(pAd, ...)` | 构造 Neighbor Report Response IE |
| `compose_rrm_BcnReq_ie(pAd, ...)` | 构造 Beacon Request IE |
| `RRMBcnReqStateMachineInit(pAd, ...)` | 初始化 Beacon Request 状态机 |
| `NRStateMachineInit(pAd, ...)` | 初始化 Neighbor Report 状态机 |
| `rrm_MsgHandle(pAd, wrq)` | 处理 RRM ioctl 消息 |
| `RRM_measurement_report_to_host(pAd, Elem)` | 上报测量报告到用户态 |

### 3.5 与 hw_ctrl 交互
- **不直接与 hw_ctrl/MCU 交互**
- 通过 `RtmpOSWrielessEventSend()` 向用户态发送 RRM 事件（Beacon Report、NR Request 等）
- `wext_send_nr_req_event()` / `wext_send_bcn_rsp_event()` — 发送 wext 事件
- 与 WAPP 联动：`WAPP_SUPPORT` 条件下上报 beacon report 给 wapp daemon
- 与 MBO 联动：`MBO_SUPPORT` 条件下填充 MBO 属性到 Neighbor Report

### 3.6 对 AP 模式的影响
- RRM（802.11k）允许 AP 收集无线资源测量信息（信道利用率、Beacon Report、Link Measurement 等）
- Neighbor Report 帮助 STA 发现周边 AP，优化漫游决策
- Beacon Request/Report 让 AP 了解周边 BSS 的 beacon 信息
- Quiet Period：AP 周期性静默，允许 STA 进行测量
- 对 AP 性能影响：Quiet 期间短暂停止发送，影响极小
- 潜在风险：RRM 默认关闭，需手动启用

### 3.7 MT7992 兼容性
- **完全兼容**，无 MT7992 排除条件
- RRM 是 802.11k 标准特性，与芯片型号无关

---

## 4. WAPP (WiFi App 通知)

### 4.1 编译条件
- `#ifdef WAPP_SUPPORT`（wapp.c:26）
- 子宏：`CONFIG_MAP_SUPPORT`、`MAP_R6`、`DOT11_HE_AX`、`EM_PLUS_SUPPORT`、`DOT11_EHT_BE`、`MTK_MLO_MAP_SUPPORT`、`RT_CFG80211_SUPPORT`

### 4.2 dat 参数
- **无直接 dat 参数**，WAPP 通过 ioctl/nl80211 命令控制
- WAPP 是事件通知框架，由其他模块调用 wapp_* 函数发送事件

### 4.3 核心数据结构
- `struct wapp_event` — WAPP 事件（event_id、ifindex、data）
- `struct wapp_event2` — WAPP 事件 v2
- `wapp_client_info` — 客户端信息（mac、bssid、rssi、tx_rate、rx_rate、mode 等）
- `wapp_cac_info` — CAC（Channel Availability Check）信息
- `wapp_nr_info` — Neighbor Report 信息（与 MBO 共享）
- WAPP 事件 ID 枚举：`WAPP_CAC_STOP`、`WAPP_CONFIG_NR_EVENT`、`WAPP_EVENT_BCN_RPT` 等
- `daemon_nr_list` — daemon Neighbor Report 列表（嵌入 wdev）

### 4.4 核心函数
| 函数 | 逻辑 |
|------|------|
| `wapp_send_wapp_qry_rsp(pAd, event)` | 发送 WAPP 查询响应事件 |
| `wapp_send_wdev_query_rsp(pAd, ...)` | 发送 wdev 查询响应 |
| `wapp_send_wdev_info_report(pAd, wdev)` | 发送 wdev 信息报告 |
| `wapp_send_wdev_ht_cap_rsp(pAd, ...)` | 发送 HT 能力响应 |
| `wapp_send_wdev_vht_cap_rsp(pAd, ...)` | 发送 VHT 能力响应 |
| `wapp_send_wdev_misc_cap_rsp(pAd, ...)` | 发送杂项能力响应 |
| `wapp_fill_client_info_new(pAd, ...)` | 填充客户端信息（新版本） |
| `wapp_send_cli_query_rsp(pAd, ...)` | 发送客户端查询响应 |
| `wapp_send_cli_join_event(pAd, ...)` | 发送客户端 join 事件 |
| `wapp_send_cli_leave_event(pAd, ...)` | 发送客户端 leave 事件 |
| `wapp_send_bcn_report(pAd, ...)` | 发送 Beacon Report |
| `wapp_send_bcn_report_complete(pAd, ...)` | 发送 Beacon Report 完成 |
| `wapp_send_cac_period_event(pAd, ...)` | 发送 CAC 周期事件 |
| `wapp_send_csa_event(pAd, ...)` | 发送 CSA 事件 |
| `wapp_send_ap_metric_query_rsp(pAd, ...)` | 发送 AP 指标查询响应 |
| `get_channel_utilization(pAd, ifindex)` | 获取信道利用率（基于 OBSS/Tx/Rx 空时统计） |
| `wapp_handle_sta_disassoc(pAd, wcid, Reason)` | 处理 STA 断开关联 |

### 4.5 与 hw_ctrl 交互
- **不直接与 hw_ctrl/MCU 交互**
- 通过 `nl80211_send_wapp_qry_rsp()` 发送 nl80211 事件（RT_CFG80211_SUPPORT）
- 通过 `RtmpOSWrielessEventSend()` 发送 wext 事件（非 cfg80211 路径）
- 间接影响：其他模块（RRM、MBO、MAP、WNM）通过 wapp_* 函数上报事件
- `Get_OBSS_AirTime()` / `Get_My_Tx_AirTime()` / `Get_My_Rx_AirTime()` — 读取空时统计

### 4.6 对 AP 模式的影响
- WAPP 是 WiFi App 通知框架，为用户态 daemon 提供 AP 状态和 STA 信息的实时通知
- 信道利用率、CAC 状态、CSA 事件、STA join/leave、Beacon Report 等事件
- 对 AP 性能无直接负面影响，是纯通知机制
- MAP 场景下 WAPP 是核心通信通道

### 4.7 MT7992 兼容性
- **完全兼容**，无 MT7992 排除条件
- WAPP 是纯软件层特性，与芯片型号无关

---

## 5. HS R2 (Hotspot 2.0 Release 2)

### 5.1 编译条件
- gas.c：`#ifdef CONFIG_DOT11U_INTERWORKING`（gas.c:26）
- hotspot.c：`#if defined(CONFIG_HOTSPOT) || defined(CONFIG_PROXY_ARP)`（hotspot.c:27）
- wnm.c：`#if defined(CONFIG_DOT11V_WNM) || defined(CONFIG_PROXY_ARA)`（wnm.c:27）
- 子宏：`CONFIG_HOTSPOT`、`CONFIG_HOTSPOT_R2`、`CONFIG_PROXY_ARA`、`CONFIG_DOT11V_WNM`、`DPP_SUPPORT`、`DOT11W_PMF_SUPPORT`、`MAP_R2`、`WAPP_SUPPORT`、`DOT11_HE_AX`

### 5.2 dat 参数
- **无直接 dat 参数**，Hotspot 2.0 通过 ioctl/daemon 配置
- `HSCtrlInit()` 初始化时设置 `HotSpotEnable = 0`（默认关闭）
- daemon 通过 wext 事件设置 Hotspot IE（P2P IE、HS Indication IE、QoS Map Set IE 等）

### 5.3 核心数据结构
- `HOTSPOT_CTRL` — per-BSS Hotspot 控制器，嵌入 `pAd->ApCfg.MBSSID[idx].HotSpotCtrl`
  - `HotSpotEnable` — Hotspot 使能
  - `HSCtrlState` — 状态机状态（HSCTRL_IDLE 等）
  - `IeLock` — IE 自旋锁
  - `P2PIE` / `HSIndicationIE` / `QosMapSetIE` — 各类 IE 缓冲
  - `Hessid` / `IsHessid` — HESSID
  - `ICMPv4Deny` — ICMPv4 过滤
  - `HotspotBSSFlags` — BSS 标志（CR4 offload）
- `GAS_CTRL` — per-BSS GAS 控制器，嵌入 `pAd->ApCfg.MBSSID[idx].GASCtrl`
- `GAS_PEER_ENTRY` — per-peer GAS 会话
- `GAS_EVENT` / `GAS_EVENT_DATA` — GAS 事件
- `QOS_MAP_TABLE_T` — QoS Map 表条目
- `WNM_FRAME` — WNM 帧结构
- `BTM_PEER_STATE_MACHINE` — BTM 状态机

### 5.4 核心函数
| 函数 | 文件 | 逻辑 |
|------|------|------|
| `HSCtrlInit(pAd)` | hotspot.c:687 | 初始化所有 BSS 的 HotSpotCtrl，清零并设置 IDLE 状态 |
| `HSCtrlExit(pAd)` | hotspot.c:729 | 释放所有 IE 和自旋锁 |
| `HSCtrlRemoveAllIE(pHSCtrl)` | hotspot.c:89 | 移除所有 Hotspot IE |
| `HotspotOnOffEvent(net_dev, onoff)` | hotspot.c:56 | 发送 Hotspot on/off wext 事件 |
| `HotspotAPReload(net_dev)` | hotspot.c:84 | 发送 AP reload wext 事件 |
| `HSIPv4Check(pAd, ...)` | hotspot.c:173 | IPv4 Proxy ARP 检查 |
| `L2FilterInspection(pAd, pHSCtrl, ...)` | hotspot.c:295 | L2 过滤检查（ICMPv4 Deny） |
| `ProbeReqforHSAP(pAd, APIndex, ProbeReqParam)` | hotspot.c:311 | 检查 Probe Request 是否匹配 HS AP |
| `GASStateMachineInit(pAd, ...)` | gas.c:1346 | 初始化 GAS 状态机 |
| `GASCtrlExit(pAd)` | gas.c:1318 | 释放 GAS 资源 |
| `ReceiveGASInitReq(pAd, ...)` | gas.c:483 | 处理 GAS Initial Request |
| `ReceiveGASCBReq(pAd, ...)` | gas.c:915 | 处理 GAS Comeback Request |
| `SendGASRsp(pAd, ...)` | gas.c:223 | 发送 GAS Response |
| `SendBTMQueryEvent(net_dev, ...)` | wnm.c:110 | 发送 BTM Query 事件 |
| `SendBTMConfirmEvent(net_dev, ...)` | wnm.c:223 | 发送 BTM Confirm 事件 |
| `SendWNMNotifyEvent(net_dev, ...)` | wnm.c:134 | 发送 WNM Notify 事件 |
| `IPv4ProxyARP(pAd, ...)` | wnm.c:1303 | IPv4 Proxy ARP 处理 |
| `IPv6ProxyARP(pAd, ...)` | wnm.c:1423 | IPv6 Proxy ARP 处理 |
| `WNMIPv4ProxyARPCheck(pAd, ...)` | wnm.c:1466 | IPv4 Proxy ARP 检查 |
| `WNMIPv6ProxyARPCheck(pAd, ...)` | wnm.c:1510 | IPv6 Proxy ARP 检查 |
| `BTMSetPeerCurrentState(pAd, ...)` | wnm.c:1861 | 设置 BTM peer 状态机 |
| `WaitPeerBTMReqTimeout(pAd, ...)` | wnm.c:1905 | BTM Request 超时处理 |
| `WaitPeerBTMRspTimeout(pAd, ...)` | wnm.c:1934 | BTM Response 超时处理 |

### 5.5 与 hw_ctrl 交互
- **不直接与 hw_ctrl/MCU 交互**
- 通过 `RtmpOSWrielessEventSend()` 向 daemon 发送 wext 事件
- GAS/WNM/BTM 帧通过 `MiniportMMRequest()` 发送管理帧
- `HotspotBSSFlags` 控制 CR4 offload（7615 芯片）
- Proxy ARP 在数据路径中拦截 ARP/ND 报文

### 5.6 对 AP 模式的影响
- Hotspot 2.0 Release 2 提供 ANQP/GAS 协议，允许 STA 查询 AP 的网络信息
- Proxy ARP：AP 代为响应 ARP/ND 请求，减少无线空口广播流量
- WNM（Wireless Network Management）：BTM（BSS Transition Management）、WNM Notification
- L2 Filter：ICMPv4 Deny 可阻止特定广播流量
- QoS Map Set：映射 DSCP 到 WMM AC
- 对 AP 性能正面影响：Proxy ARP 显著减少空口广播流量
- 潜在风险：GAS 会话占用内存，Proxy ARP 增加数据路径处理开销

### 5.7 MT7992 兼容性
- **完全兼容**，无 MT7992 排除条件
- Hotspot 2.0 是纯协议层特性，与芯片型号无关
- CR4 offload 标志由运行时判断

---

## 6. MLR (MLD Level Registration)

### 6.1 编译条件
- `#ifdef MLR_SUPPORT`（mlr.c:30）
- rules.mk 无条件编译 `mlr.o`，由源文件内宏控制

### 6.2 dat 参数
| 参数名 | 说明 | 读取位置 |
|--------|------|----------|
| `MLREnable` | MLR 使能（0=禁用, 1=启用） | cmm_profile.c:8070, `pAd->CommonCfg.bMLREnable` |
| `MLRVersion` | MLR 版本（1=V1, 2=V2） | cmm_profile.c:8077, `pAd->CommonCfg.MLRVersion` |

### 6.3 核心数据结构
- 使用 `pAd->CommonCfg.bMLREnable` — 全局 MLR 使能标志
- `pAd->CommonCfg.MLRVersion` — MLR 版本（MLR_MODE_MLR_V1 / MLR_MODE_MLR_V2）
- `MAC_TABLE_ENTRY.MlrMode` — per-STA MLR 模式
- Vendor IE 字段：`vendor_ie->mtk_mlr_cap` — STA 的 MLR 能力位图
  - `MEDIATEK_TLV1_TYPE1_MLR1` — MLR V1 能力位
  - `MEDIATEK_TLV1_TYPE1_MLR2` — MLR V2 能力位
  - `MEDIATEK_TLV1_TYPE1_LOWRCPI` — Low RCPI 状态位

### 6.4 核心函数
| 函数 | 逻辑 |
|------|------|
| `mlr_determine_version(pAd, vendor_ie, state)` | 根据 AP 和 STA 的 MLR 能力确定 MLR 版本和状态 |
| `set_mlr_ctl(pAd, arg)` | ioctl 设置 MLR 使能（0/1） |
| `set_mlr_ver(pAd, arg)` | ioctl 设置 MLR 版本（1=V1, 2=V2） |
| `set_mlr_force_state(pAd, arg)` | 强制设置 per-STA MLR 状态（wcid:state 格式） |

### 6.5 与 hw_ctrl 交互
- `UniCmdStaRecForceMlrState(pAd, wcid, state)` — 通过 UniCmd 设置 per-STA MLR 强制状态
- 仅在 STA 已关联且 `MlrMode == MLR_MODE_MLR_V2` 时执行

### 6.6 对 AP 模式的影响
- MLR（MLD Level Registration）是 MediaTek 私有特性，用于 MLO（Multi-Link Operation）场景下的 MLD 级别注册
- MLR V2 支持 Low RCPI 状态指示，用于低信号强度场景的链路管理
- 对 AP 性能影响：极小，仅在关联时确定 MLR 版本和状态
- 潜在风险：MLR 配置不当可能影响 MLO 链路管理

### 6.7 MT7992 兼容性
- **完全兼容**，无 MT7992 排除条件
- MLR 是 MLO 相关特性，MT7992 作为 WiFi 7 芯片原生支持 MLO

---

## 7. T2LM (TID-to-Link Mapping)

### 7.1 编译条件
- `#ifdef DOT11_EHT_BE`（t2lm.c:36）— 仅在 802.11be（WiFi 7）条件下编译
- 子宏：`RT_CFG80211_SUPPORT`、`WAPP_SUPPORT`
- rules.mk 无条件编译 `t2lm.o`，由源文件内宏控制

### 7.2 dat 参数
- **无直接 dat 参数**，T2LM 通过 nl80211/ioctl 命令配置
- `mtk_cfg80211_nt2lm_request()` — cfg80211 接口发起 T2LM Request

### 7.3 核心数据结构
- `struct at2lm_contract_ctrl_t` — AP MLD AT2LM 合约控制器，嵌入 `bmgr_mlo_dev.at2lm_crt_ctl`
  - `contract[BSS_MNGR_MAX_AT2LM_SET_NUM]` — AT2LM 合约数组
  - `lock` — mutex 锁
- `struct at2lm_contract_t` — AT2LM 合约（id、state、sts、tid_map[BSS_MNGR_MAX_BAND_NUM]）
  - state：`AT2LM_STE_NONE` 等
  - sts：`AT2LM_STS_FREE` / `AT2LM_STS_OCCUPY`
- T2LM IE 结构 — 通过 `build_t2lm_ie()` 构造
- T2LM 状态枚举：`tid_2_link_sts` — TID 到链路映射状态

### 7.4 核心函数
| 函数 | 逻辑 |
|------|------|
| `find_ap_mld_by_mld_addr(mld_addr, mld)` | 通过 MLD 地址查找 AP MLD |
| `a2tlm_contract_reset(mld)` | 重置 AP MLD 的所有 AT2LM 合约 |
| `a2tlm_contract_alloc(mld, at2lm_contract)` | 分配 AT2LM 合约 |
| `a2tlm_contract_get(mld, id, at2lm_contract)` | 按 ID 获取 AT2LM 合约 |
| `a2tlm_contract_release(mld, id)` | 释放 AT2LM 合约 |
| `at2lm_ie_buf_alloc(...)` | 分配 AT2LM IE 缓冲 |
| `at2lm_ie_buf_free(...)` | 释放 AT2LM IE 缓冲 |
| `at2lm_ie_build(...)` | 构建 AT2LM IE |
| `at2lm_ie_query(...)` | 查询 AT2LM IE |
| `build_t2lm_ie(...)` | 构建 T2LM IE |
| `at2lm_peer_tid_map_update(...)` | 更新 peer TID-to-Link 映射 |
| `at2lm_update_peer_mld_t2lm_at_assoc(...)` | 关联时更新 peer MLD T2LM |
| `at2lm_update_peer_mld_t2lm_at_expiry(...)` | 过期时更新 peer MLD T2LM |
| `at2lm_update_mld_t2lm(...)` | 更新 MLD T2LM |
| `_at2lm_req(...)` | AT2LM 请求处理（核心入口） |
| `at2lm_req(...)` | AT2LM 请求 |
| `at2lm_tsf_expiry(...)` | AT2LM TSF 过期处理 |
| `at2lm_req_certi(...)` | AT2LM 请求认证 |
| `nt2lm_t2lm_ie_link_map_to_tid_map(...)` | 将 non-T2LM IE 链路映射转换为 TID 映射 |
| `nt2lm_request_sanity_check(...)` | non-T2LM 请求合法性检查 |
| `nt2lm_peer_tid_map_update(...)` | 更新 non-T2LM peer TID 映射 |
| `nt2lm_peer_t2lm_request_action(...)` | 处理 non-T2LM peer Request Action 帧 |
| `nt2lm_peer_t2lm_response_action(...)` | 处理 non-T2LM peer Response Action 帧 |
| `nt2lm_peer_t2lm_teardown_action(...)` | 处理 non-T2LM peer Teardown Action 帧 |
| `nt2lm_t2lm_request(...)` | 发起 non-T2LM Request |
| `nt2lm_t2lm_teardown(...)` | 发起 non-T2LM Teardown |
| `mtk_cfg80211_nt2lm_request(ad, ...)` | cfg80211 接口发起 non-T2LM Request |
| `wapp_report_t2lm_response_status(...)` | 通过 WAPP 上报 T2LM Response 状态 |

### 7.5 与 hw_ctrl 交互
- 通过 `UniCmdStaRecEhtBasic` 更新 peer link tid_map（t2lm.c:1380 注释）
- 通过 bss_mngr 框架管理 MLD 和 BSS entry
- `bss_mngr_query_mld_basic()` — 查询 MLD 基本信息
- WAPP 上报：`wapp_report_t2lm_response_status()` — 通过 WAPP 通知 T2LM Response 状态
- cfg80211 接口：`mtk_cfg80211_nt2lm_request()` — 从用户态发起 T2LM 请求

### 7.6 对 AP 模式的影响
- T2LM（TID-to-Link Mapping）是 802.11be MLO 特性，允许将不同 TID 映射到不同链路
- AT2LM（AP T2LM）：AP 侧主动配置 TID-to-Link 映射，通过 beacon/assoc response 下发
- non-T2LM（non-AP T2LM）：STA 侧发起 T2LM Request/Response/Teardown
- 合约管理：通过 contract 机制管理 T2LM 协商状态，支持 TSF 过期自动切换
- 对 AP 性能影响：T2LM 优化多链路流量分配，可提升多链路吞吐
- 潜在风险：T2LM 配置不当可能导致流量集中在单链路

### 7.7 MT7992 兼容性
- **完全兼容**，无 MT7992 排除条件
- T2LM 是 802.11be（WiFi 7）标准特性，MT7992 原生支持
- 依赖 `DOT11_EHT_BE` 宏和 bss_mngr MLO 框架

---

## 8. OCE (Optimized Connectivity Experience)

### 8.1 编译条件
- oce.c：`#ifdef OCE_SUPPORT`（oce.c:28）
- oce_fils.c：`#ifdef OCE_FILS_SUPPORT`（oce_fils.c:2）
- 子宏：`CONFIG_AP_SUPPORT`、`CONFIG_STA_SUPPORT`、`DOT11W_PMF_SUPPORT`、`DOT1X_SUPPORT`、`RT_CFG80211_SUPPORT`、`BCN_V2_SUPPORT`、`DOT11_HE_AX`

### 8.2 dat 参数
- **无直接 dat 参数**，OCE 通过 ioctl/proc 命令配置
- `Set_OceRssiThreshold_Proc(pAd, arg)` — 设置 RSSI 阈值（per-BSS）
- `Set_OceAssocRetryDelay_Proc(pAd, arg)` — 设置关联重试延迟
- `Set_OceFdFrameCtrl_Proc(pAd, arg)` — 控制 FILS Discovery Frame
- `Set_OceDownlinkAvailCap_Proc(pAd, arg)` — 设置下行可用能力
- `Set_OceUplinkAvailCap_Proc(pAd, arg)` — 设置上行可用能力
- `Set_OceEspEnable_Proc(pAd, arg)` — 使能 ESP（Estimated Service Parameters）

### 8.3 核心数据结构
- `OCE_CTRL` — per-wdev OCE 控制器，嵌入 `wdev->OceCtrl`
  - `OceCapIndication` — OCE 能力指示（OCE_RELEASE、IS_STA_CFON、HLP_ENABLED、NONOCE_PRESENT、11B_ONLY_PRESENT）
  - `bOceEnable` / `bOceFilsHlpEnable` — OCE/FILS HLP 使能
  - `bApReducedWanEnable` / `bApRnrCompleteEnable` / `bApEspEnable` — AP 侧特性使能
  - `ShortSSIDEnabled` — Short SSID 使能
  - `AvailableCap` — 可用能力
  - `AssocRetryDelay` — 关联重试延迟
  - `bFdFrameEnable` — FILS Discovery Frame 使能
  - `FilsCacheId` / `FilsRealmsHash` / `FilsDhcpServerIp` — FILS 参数
  - `Scan11bOceAPTimer` / `MaxChannelTimer` / `FdFrameTimer` — 定时器
- `OCE_ATTR_STRUCT` — OCE 属性结构
- `FILS_INFORMATION` — FILS 信息（NumOfRealmID、CacheIDIncluded 等）
- `FILS_DIS_FRAME_CTRL` — FILS Discovery Frame 控制字段
- `FD_RSN_INFO` — FILS Discovery RSN 信息
- `FD_CAP_SUB_FIELD` — FILS Discovery 能力子字段
- `ESP_INFO` — Estimated Service Parameters 信息
- `struct fils_info` — per-STA FILS 信息（嵌入 `MAC_TABLE_ENTRY.filsInfo`）
  - `is_pending_auth` / `is_pending_assoc` / `is_pending_encrypt` / `is_pending_decrypt`
  - `pending_action` / `pending_decrypt` / `pending_ie` / `extra_ie`
- OCE/FILS 属性 ID：`OCE_ATTR_CAP_INDCATION`、`OCE_ATTR_AP_RSSI_REJCTION`、`OCE_ATTR_AP_REDUCED_WAN`、`OCE_ATTR_AP_RNR_COMPLETE`、`OCE_ATTR_STA_PRB_SUP_BSSID`、`OCE_ATTR_STA_PRB_SUP_SSID`

### 8.4 核心函数
| 函数 | 文件 | 逻辑 |
|------|------|------|
| `OceInit(pAd)` | oce.c:179 | 初始化所有 BSS/STA 的 OceCtrl，设置 OCE_RELEASE 和默认值 |
| `OceTimerInit(pAd)` | oce.c:220 | 初始化 Scan11bOceAP/MaxChannel/FdFrame/APAutoScanNeighbor 定时器 |
| `OceDeInit(pAd, wdev)` | oce.c:257 | 停止 FILS Discovery Frame offload |
| `OceRelease(pAd)` | oce.c:276 | 释放所有 OCE 定时器 |
| `OceCollectAttribute(pAd, wdev, pEntry, pAttrLen, pAttrBuf, FrameType)` | oce.c:406 | 根据帧类型收集 OCE 属性 |
| `OceInsertAttrById(wdev, pEntry, pAttrTotalLen, pAttrBuf, AttrId)` | oce.c:302 | 按 AttrId 插入 OCE 属性 |
| `OceParseStaOceIE(pAd, buf, len, ProbeReqParam)` | oce.c:469 | 解析 STA Probe Request 中的 OCE IE |
| `OceParseStaAssoc(pAd, wdev, pEntry, buf, len, OceFrameType)` | oce.c:558 | 解析 STA Assoc Request 中的 OCE IE |
| `OceCheckOceCap(pAd, wdev, buf, len)` | oce.c:615 | 检查 STA 是否具有 OCE 能力 |
| `OceApAutoChSelection2G(pAutoChCtrl, pACSChList)` | oce.c:661 | OCE 2.4G 自动信道选择（仅 1/6/11） |
| `OceSendFilsDiscoveryAction(pAd, wdev)` | oce_fils.c:225 | 发送 FILS Discovery Action 帧 |
| `build_rnr_element(pAd, wdev, buf, pos, subtype)` | oce.c:762 | 构建 Reduced Neighbor Report 元素 |
| `build_esp_element(pAd, wdev, buf)` | oce.c:798 | 构建 ESP（Estimated Service Parameters）元素 |
| `oce_build_ies(pAd, info, is_oce_sta)` | oce_fils.c:276 | 构建 OCE/FILS IE（FILS Indication、RNR、ESP） |
| `ap_auth_reply_at_pending_action(pAd, pEntry, mlmeEvent)` | oce_fils.c:556 | FILS 认证回复处理 |
| `ap_assoc_reply_at_pending_action(pAd, pEntry, mlmeEvent)` | oce_fils.c:441 | FILS 关联回复处理 |
| `ap_eapol_pairwise_2_process_at_pending_action(pAd, pEntry, mlmeEvent)` | oce_fils.c:336 | FILS EAPOL pairwise 2 处理 |
| `ap_eapol_pairwise_3_send_at_pending_action(pAd, pEntry, mlmeEvent)` | oce_fils.c:300 | FILS EAPOL pairwise 3 发送 |
| `RTMPIoctlStaMlmeEvent(pAd, wrq)` | oce_fils.c:627 | 处理 STA MLME 事件 ioctl |
| `RTMPIoctlRsneSyncEvent(pAd, wrq)` | oce_fils.c:703 | 处理 RSNE 同步事件 ioctl |
| `RTMPIoctlKeyEvent(pAd, wrq)` | oce_fils.c:812 | 处理 FILS Key 事件 ioctl |
| `RTMPIoctlPmkCacheEvent(pAd, wrq)` | oce_fils.c:914 | 处理 PMK Cache 事件 ioctl |

### 8.5 与 hw_ctrl 交互
- `HW_SET_FRAME_OFFLOAD(pAd, wdev_idx, ...)` — FILS Discovery Frame offload 到固件
  - `BSSINFO_UNSOLICIT_TX_FILS_DISC` — FILS Discovery 帧类型
  - `IS_FD_FRAME_FW_MODE(cap)` — 运行时判断是否使用 FW 模式
- 通过 `RtmpOSWrielessEventSend()` 发送 OCE STA 信息给 daemon
- `UpdateBeaconHandler()` — OCE 参数变更后更新 beacon
- FILS Key/PMK Cache/RSNE 同步通过 ioctl 与用户态交互
- `AsicGetTxTsc()` — 获取 TX TSC（FILS Key 事件处理）

### 8.6 对 AP 模式的影响
- OCE 优化 STA 连接体验：减少 Probe Request、加速关联、FILS Discovery
- FILS Discovery Frame：替代 Beacon，减少空口开销（适用于隐藏 SSID 场景）
- RSSI Rejection：低信号 STA 关联拒绝 + 重试延迟
- Probe Suppression：STA 可抑制 Probe Response
- Reduced Neighbor Report：精简 Neighbor Report
- ESP（Estimated Service Parameters）：告知 STA 估计的空时份额
- FILS（Fast Initial Link Setup）：快速认证和关联，减少连接延迟
- 对 AP 性能正面影响：减少空口开销（FILS Discovery）、加速连接
- 潜在风险：FILS 流程复杂，依赖用户态配合

### 8.7 MT7992 兼容性
- **完全兼容**，无 MT7992 排除条件
- OCE 是 WiFi Alliance 特性，与芯片型号无关
- FILS Discovery Frame FW offload 由 `IS_FD_FRAME_FW_MODE(cap)` 运行时判断

---

## 9. PS (Power Save)

### 9.1 编译条件
- ps.c：无编译宏保护（始终编译）
- uapsd.c：`#ifdef UAPSD_SUPPORT`（uapsd.c:20），`#define MODULE_WMM_UAPSD`
- 子宏：`CONFIG_STA_SUPPORT`（STA 侧 PS 模式）、`CONFIG_ATE`、`UAPSD_DEBUG`、`UAPSD_SP_ACCURATE`、`UAPSD_TIMING_RECORD_FUNC`、`RTMP_MAC_PCI`

### 9.2 dat 参数
| 参数名 | 说明 | 读取位置 |
|--------|------|----------|
| `UAPSDCapable` | STA 侧 UAPSD 能力（0/1） | cmm_profile.c:1337, `StaCfg[i].wdev.UapsdInfo.bAPSDCapable` |
| `ApCliUAPSDCapable` | ApCli 侧 UAPSD 能力（0/1） | cmm_profile.c:905, `ApCliTab[i].wdev.UapsdInfo.bAPSDCapable` |

### 9.3 核心数据结构
- `UAPSDEOSPLock` — UAPSD EOSP 自旋锁，嵌入 `pAd->UAPSDEOSPLock`
- `MAC_TABLE_ENTRY` PS 相关字段：
  - `PsMode` — 省电模式（PWR_ACTIVE / PWR_SAVE）
  - `UAPSDQueue[WMM_NUM_OF_AC]` — per-AC UAPSD 队列
  - `bAPSDCapablePerAC[4]` — per-AC UAPSD 能力
  - `bAPSDDeliverEnabledPerAC[4]` — per-AC UAPSD 投递使能
  - `bAPSDFlagSPStart` — SP（Service Period）开始标志
  - `bAPSDFlagEOSPOK` / `bAPSDFlagLegacySent` / `bAPSDFlagSpRoughUse`
  - `MaxSPLength` — 最大 SP 长度
  - `UAPSDTxNum` — SP 内待发 UAPSD 包数
  - `pUAPSDEOSPFrame` — EOSP 帧备份
  - `UAPSDTimeStampLast` — SP 开始时间戳
  - `UAPSDQIdleCount` — 空闲计数
- `STA_TR_ENTRY.PsMode` — TR entry 省电模式
- `APPSMode` — 芯片级 Advanced Power Save 模式（`cap->APPSMode`，APPS_MODE2）

### 9.4 核心函数
| 函数 | 文件 | 逻辑 |
|------|------|------|
| `RtmpCleanupPsQueue(pAd, pQueue)` | ps.c:33 | 清理省电队列，释放所有缓冲包 |
| `RtmpHandleRxPsPoll(pAd, pAddr, wcid, isActive)` | ps.c:63 | 处理 PS-Poll 帧（APPS_MODE2 时直接返回） |
| `RtmpPsIndicate(pAd, pAddr, wcid, Psm)` | ps.c:78 | 更新 STA 省电模式（APPS_MODE2 时更新 entry/tr_entry） |
| `RtmpPktPmBitCheck(pAd, pStaCfg)` | ps.c:123 | 检查 STA PM 位（STA 侧） |
| `RtmpPsModeChange(pAd, PsMode)` | ps.c:128 | STA 侧 PS 模式切换（MAX_PSP/Fast_PSP/Legacy_PSP/CAM） |
| `EnqueuePsPoll(pAd, pStaCfg)` | ps.c:184 | 发送 PS-Poll 帧 |
| `UAPSD_Init(pAd)` | uapsd.c:102 | 分配 UAPSDEOSPLock 自旋锁 |
| `UAPSD_Release(pAd)` | uapsd.c:137 | 释放自旋锁 |
| `UAPSD_SP_Close(pAd, pEntry)` | uapsd.c:227 | 关闭当前 Service Period |
| `UAPSD_SP_IsClosed(pAd, pEntry)` | uapsd.c:253 | 检查 SP 是否已关闭 |
| `UAPSD_AllPacketDeliver(pAd, pEntry)` | uapsd.c:286 | 投递所有 UAPSD 队列中的包 |
| `UAPSD_AssocParse(pAd, pEntry, pElm, FlgApsdCapable)` | uapsd.c:363 | 解析 Assoc Request 中的 UAPSD 参数 |
| `UAPSD_PacketEnqueue(pAd, pEntry, pPacket, IdAc, bFromHead)` | uapsd.c:442 | 将包入 UAPSD 队列 |
| `UAPSD_SP_AUE_Handle(pAd, pEntry, FlgSuccess)` | uapsd.c:524 | SP 内 Tx Done 处理（UAPSD_SP_ACCURATE） |
| `UAPSD_QueueStatusGet(pAd, pEntry, ...)` | uapsd.c:877 | 获取 per-AC UAPSD 队列状态 |
| `UAPSD_TriggerFrameHandle(pAd, pEntry, UpOfFrame)` | uapsd.c:929 | 处理 UAPSD Trigger Frame（核心函数） |
| `uapsd_config_get(wdev, cfg)` | uapsd.c:1381 | 获取 STA UAPSD 配置（STA 侧） |

### 9.5 与 hw_ctrl 交互
- **不直接与 hw_ctrl/MCU 交互**
- `ASIC_PS_CAN_SLEEP(pAd)` — 标记 ASIC 可进入睡眠（STA 侧）
- `cap->APPSMode` — 芯片级 PS 模式判断（APPS_MODE2 时 AP 侧 PS 处理简化）
- UAPSD 通过 `ge_enq_req()` 入队到软件发送队列
- `RTMPDeQueuePacket()` — 触发 UAPSD 包出队发送
- `RtmpEnqueueNullFrame()` — 发送 QoS Null 帧（EOSP）

### 9.6 对 AP 模式的影响
- PS（Power Save）：AP 侧管理 STA 省电模式，缓冲省电 STA 的下行数据
- UAPSD（Unscheduled Automatic Power Save Delivery）：STA 通过 Trigger Frame 触发 AP 发送缓冲数据
- Service Period（SP）：一个 SP 内 AP 连续发送多个帧，最后一个帧设置 EOSP 位结束 SP
- APPS_MODE2：芯片级高级省电模式，AP 侧 PS 处理简化（PS-Poll 直接返回）
- 对 AP 性能影响：UAPSD 增加数据路径复杂度，但允许 STA 更高效省电
- 潜在风险：UAPSD SP 管理复杂，SP 未正确关闭可能导致 STA 无法接收数据
- MAX_PACKETS_IN_UAPSD_QUEUE 限制单 AC 队列深度，防止内存耗尽

### 9.7 MT7992 兼容性
- **完全兼容**，无 MT7992 排除条件
- PS/UAPSD 是 802.11e/WMM 标准特性，与芯片型号无关
- APPS_MODE 由芯片能力运行时判断

---

## 10. WHC (Event Notifier)

### 10.1 编译条件
- `#ifdef WH_EVENT_NOTIFIER`（event_notifier.c:29）
- rules.mk 无条件编译 `event_notifier.o`，由源文件内宏控制

### 10.2 dat 参数
- **无直接 dat 参数**，通过 ioctl/proc 命令配置
- `SetCustomOUIProc(pAd, arg)` — 设置自定义 OUI
- `SetCustomVIEProc(pAd, arg)` — 设置自定义 Vendor IE
- `SetChannelLoadDetectPeriodProc(pAd, arg)` — 设置信道负载检测周期
- `SetStaRssiDetectThresholdProc(pAd, arg)` — 设置 STA RSSI 检测阈值
- `SetStaTxPktDetectPeriodProc(pAd, arg)` — 设置 STA TX 包检测周期
- `SetStaTxPacketDetectThresholdProc(pAd, arg)` — 设置 STA TX 包检测阈值
- `SetStaRxPktDetectPeriodProc(pAd, arg)` — 设置 STA RX 包检测周期
- `SetStaRxPacketDetectThresholdProc(pAd, arg)` — 设置 STA RX 包检测阈值

### 10.3 核心数据结构
- `EVENT_TABLE_T` — 事件处理表条目（EventID、EventHandler）
- `EventNotifierCfg` — 事件通知配置，嵌入 `pAd->ApCfg.EventNotifyCfg`
  - `CustomOUI` / `CustomOUILen` — 自定义 OUI
  - `ChLoadDetectPeriod` / `bChLoadDetect` / `ChLoadRound` — 信道负载检测
  - `StaRssiDetectThreshold` / `bStaRssiDetect` — STA RSSI 检测
  - `StaTxPktDetectPeriod` / `StaStateTxThreshold` / `bStaStateTxDetect` — STA TX 包检测
  - `StaRxPktDetectPeriod` / `StaStateRxThreshold` / `bStaStateRxDetect` — STA RX 包检测
  - `Chload` — 信道负载报告（`drvevnt_channel_load_report`）
- `drvevnt_type_buf` — 事件数据联合体（含各种事件子结构）
- 事件类型：`WHC_DRVEVNT_STA_PROBE_REQ`、`WHC_DRVEVNT_AP_PROBE_RSP`、`WHC_DRVEVNT_STA_JOIN`、`WHC_DRVEVNT_STA_LEAVE`、`WHC_DRVEVNT_EXT_UPLINK_STAT`、`WHC_DRVEVNT_STA_TIMEOUT`、`WHC_DRVEVNT_STA_AUTH_REJECT`、`WHC_DRVEVNT_STA_RSSI_TOO_LOW`、`WHC_DRVEVNT_STA_ACTIVITY_STATE`
- `StaActivityItem` — STA 活动状态（TX/RX 统计）

### 10.4 核心函数
| 函数 | 逻辑 |
|------|------|
| `GetEventNotiferHook(EventID)` | 通过 EventID 查表获取事件处理函数 |
| `WHCStaProbeReq(pAd, ...)` | 处理 STA Probe Request 事件，上报 RSSI/能力/自定义 IE |
| `WHCApProbeRsp(pAd, ...)` | 处理 AP Probe Response 事件 |
| `WHCStaJoin(pAd, ...)` | 处理 STA Join 事件，上报 MAC/AID/能力 |
| `WHCStaLeave(pAd, ...)` | 处理 STA Leave 事件 |
| `WHCExtUpLinkStatus(pAd, ...)` | 处理扩展上行链路状态事件 |
| `WHCStaTimeout(pAd, ...)` | 处理 STA 超时事件 |
| `WHCStaAuthReject(pAd, ...)` | 处理 STA Auth Reject 事件 |
| `WHCStaRssiTooLow(pAd, ...)` | 处理 STA RSSI 过低事件 |
| `WHCStaActivityState(pAd, ...)` | 处理 STA 活动状态事件（TX/RX 统计） |
| `SetCustomOUIProc(pAd, arg)` | 设置自定义 OUI |
| `SetCustomVIEProc(pAd, arg)` | 设置自定义 Vendor IE（per-wdev） |
| `WHCMlmePeriodicExec(pAd)` | 周期性执行，处理信道负载检测 |

### 10.5 与 hw_ctrl 交互
- **不直接与 hw_ctrl/MCU 交互**
- 通过 `RtmpOSWrielessEventSend()` 向用户态发送 wext 自定义事件
- `UpdateBeaconHandler()` — 自定义 VIE 变更后更新 beacon
- `HcIsRfRun(pAd, RFIC_24GHZ/RFIC_5GHZ)` — 检查 RF 是否运行
- `PD_GET_BAND_NUM()` — 获取 band 数量

### 10.6 对 AP 模式的影响
- WHC Event Notifier 为上层应用提供无线事件的实时通知
- 覆盖 STA 生命周期事件（Probe/Join/Leave/Timeout/Auth Reject）
- 信道负载检测和 STA RSSI/TX/RX 活动监控
- 自定义 OUI/VIE 允许上层注入自定义 IE
- 对 AP 性能影响：极小，事件通知是异步的
- 潜在风险：事件过多可能增加 wext 通信开销

### 10.7 MT7992 兼容性
- **完全兼容**，无 MT7992 排除条件
- WHC 是纯软件层特性，与芯片型号无关

---

## 11. WPS (Wi-Fi Protected Setup)

### 11.1 编译条件
- wsc.c：`#ifdef WSC_INCLUDED`（wsc.c:30）
- wsc_tlv.c：`#ifdef WSC_INCLUDED`（wsc_tlv.c:31）
- wsc_ufd.c：`#ifdef WSC_INCLUDED`（wsc_ufd.c:28）
- wsc_v2.c：`#ifdef WSC_V2_SUPPORT`（wsc_v2.c:23）
- 子宏：`CONFIG_AP_SUPPORT`、`CONFIG_STA_SUPPORT`、`APCLI_SUPPORT`、`CON_WPS`、`CON_WPS_AP_SAME_UUID`、`MULTI_INF_SUPPORT`、`WSC_V2_SUPPORT`、`RT_CFG80211_SUPPORT`、`MAP_R3`、`WSC_LED_SUPPORT`

### 11.2 dat 参数
| 参数名 | 说明 | 读取位置 |
|--------|------|----------|
| `WscVendorPinCode` | WPS Vendor PIN Code | cmm_profile.c:7744, `WscControl.WscPinCode` |

（大部分 WPS 参数通过 ioctl 设置，非 dat 文件）

### 11.3 核心数据结构
- `WSC_CTRL` — per-wdev WPS 控制器，嵌入 `pAd->ApCfg.MBSSID[idx].WscControl` / `pAd->StaCfg[idx].WscControl`
  - `WscState` — WPS 状态机状态
  - `WscStatus` — WPS 操作结果状态
  - `WscMode` — WPS 模式（PBC/PIN）
  - `WscPinCode` — PIN 码
  - `WscConfig` — WPS 配置信息（SSID、加密等）
  - `WscRegCode` — Registrar 信息
  - `Wsc2MinsTimer` / `WscEapMsgRetryTimer` 等 — WPS 定时器
- `WSC_PROFILE` — WPS 配置 profile
- `WSC_CREDENTIAL` — WPS 凭证
- `WSMIP_MSG` / `WSMIP_HDR` — WSM IP 消息
- `WSC_DEVICE_INFO` — WPS 设备信息
- `WSC_FRAME` — WPS 帧（EAPOL 帧）
- TLV 结构：`WSC_TLV` — WPS TLV（大量 TLV 类型定义在 wsc_tlv.c）

### 11.4 核心函数
| 函数 | 文件 | 逻辑 |
|------|------|------|
| `WscInit(pAd)` | wsc.c:6863 | WPS 主初始化 |
| `WscStateMachineInit(pAd, ...)` | wsc.c:402 | 初始化 WPS 状态机 |
| `WscInitCommonTimers(pAd, pWscControl)` | wsc.c:364 | 初始化通用 WPS 定时器 |
| `WscInitClientTimers(pAd, pWscControl)` | wsc.c:379 | 初始化客户端 WPS 定时器 |
| `WscInitRegistrarPair(pAd, pWscControl, apidx)` | wsc.c:4247 | 初始化 Registrar 配置对 |
| `WSC_HDR_BTN_Init(pAd, ...)` | wsc.c:11554 | WPS 硬件按钮初始化 |
| `WscUUIDInit(pAd, ...)` | wsc.c:12310 | WPS UUID 初始化 |
| `ApWscDefaultInit(ad, wdev)` | wsc.c:12392 | AP WPS 默认初始化 |
| `StaWscDefaultInit(ad, wdev)` | wsc.c:12468 | STA WPS 默认初始化 |
| `WscBuildProbeRespIE(pAd, ...)` | wsc_tlv.c | 构建 WPS Probe Response IE |
| `WscBuildBeaconIE(pAd, ...)` | wsc_tlv.c | 构建 WPS Beacon IE |
| `WscBuildAssocRespIE(pAd, ...)` | wsc_tlv.c | 构建 WPS Assoc Response IE |

### 11.5 与 hw_ctrl 交互
- `RTEnqueueInternalCmd(pAd, CMDTHREAD_AP_RESTART, ...)` — WPS 完成后重启 AP
- `RTEnqueueInternalCmd(pAd, CMDTHREAD_APCLI_IF_DOWN, ...)` — ApCli 接口关闭
- `RTEnqueueInternalCmd(pAd, CMDTHREAD_MLME_RESET_STATE_MACHINE, ...)` — 重置 MLME 状态机
- `RTEnqueueInternalCmd(pAd, CMDTHREAD_APCLI_PBC_AP_FOUND, ...)` — PBC AP 发现
- `RTEnqueueInternalCmd(pAd, CMDTHREAD_WSC_APCLI_LINK_DOWN, ...)` — ApCli 链路断开
- 不直接通过 MCU 命令交互，WPS 帧通过 `MiniportMMRequest()` / `RTMPToWirelessSta()` 发送

### 11.6 对 AP 模式的影响
- WPS（Wi-Fi Protected Setup）简化无线设备的安全配置
- PBC（Push Button Configuration）：按键触发 WPS 流程
- PIN：通过 PIN 码配置
- WPS 流程涉及 EAPOL 帧交换，通过状态机管理
- CON_WPS：并发 WPS，支持多频段同时 WPS
- WPS 完成后自动重启 AP 应用新配置
- 对 AP 性能影响：WPS 流程期间正常数据传输不受影响
- 潜在风险：WPS PBC 存在安全风险（WPSCrack），建议使用 PIN 模式
- WSC_V2_SUPPORT：WPS 2.0，增加安全性增强

### 11.7 MT7992 兼容性
- **完全兼容**，无 MT7992 排除条件
- WPS 是 Wi-Fi Alliance 标准特性，与芯片型号无关
- CON_WPS 支持多频段并发，适用于多 band 芯片

---

## 12. CoSR (Co-located Spatial Reuse)

### 12.1 编译条件
- **无编译宏保护**（cosr_core.c 始终编译）
- 但文件内容仅 15 行，实际代码在 `#ifdef RT_CFG80211_SUPPORT` / `#endif` 内为空

### 12.2 dat 参数
- 无

### 12.3 核心数据结构
- 无（文件内无数据结构定义）

### 12.4 核心函数
- 无有效函数实现

### 12.5 与 hw_ctrl 交互
- 无

### 12.6 对 AP 模式的影响
- **无影响**，CoSR 模块当前为空壳（placeholder）
- 文件仅有版权声明和空的 `#ifdef RT_CFG80211_SUPPORT` / `#endif` 块
- CoSR（Co-located Spatial Reuse）功能可能尚未实现或已迁移到其他模块

### 12.7 MT7992 兼容性
- **完全兼容**（空文件），无 MT7992 排除条件

---

## 13. 汇总对比表

| 特性 | 编译宏 | dat 参数数量 | hw_ctrl/MCU 命令 | MT7992 兼容 | 对 AP 影响 |
|------|--------|-------------|-------------------|-------------|-----------|
| **MBSS 11v** | `DOT11V_MBSSID_SUPPORT` | 0（ioctl/内部配置） | 无直接（bss_mngr/Asic） | ✅ 完全兼容 | 多 BSS beacon 共享，减少空口开销 |
| **MBO** | `MBO_SUPPORT` \|\| `OCE_SUPPORT` | 0（ioctl/daemon） | CMDTHREAD_BSS_TERM, wext 事件 | ✅ 完全兼容 | AP 引导 STA 漫游，BTM 配合 |
| **RRM** | `DOT11K_RRM_SUPPORT` | 1（RRMEnable） | 无直接（wext 事件） | ✅ 完全兼容 | 无线资源测量，Neighbor Report |
| **WAPP** | `WAPP_SUPPORT` | 0（事件通知框架） | nl80211/wext 事件 | ✅ 完全兼容 | 事件通知框架，MAP 核心通信 |
| **HS R2** | `CONFIG_DOT11U_INTERWORKING` / `CONFIG_HOTSPOT` / `CONFIG_DOT11V_WNM` | 0（daemon 配置） | 无直接（wext/管理帧） | ✅ 完全兼容 | ANQP/GAS，Proxy ARP，BTM，WNM |
| **MLR** | `MLR_SUPPORT` | 2（MLREnable, MLRVersion） | UniCmdStaRecForceMlrState | ✅ 完全兼容 | MLO MLD 级别注册，Low RCPI |
| **T2LM** | `DOT11_EHT_BE` | 0（nl80211/ioctl） | UniCmdStaRecEhtBasic, WAPP, cfg80211 | ✅ 完全兼容 | MLO TID-to-Link 映射，多链路优化 |
| **OCE** | `OCE_SUPPORT` + `OCE_FILS_SUPPORT` | 0（ioctl/proc） | HW_SET_FRAME_OFFLOAD (FD Frame) | ✅ 完全兼容 | 连接优化，FILS Discovery，RSSI 拒绝 |
| **PS** | 无（ps.c）/ `UAPSD_SUPPORT`（uapsd.c） | 2（UAPSDCapable, ApCliUAPSDCapable） | 无直接（ge_enq_req） | ✅ 完全兼容 | STA 省电管理，UAPSD SP 管理 |
| **WHC** | `WH_EVENT_NOTIFIER` | 0（ioctl/proc） | 无直接（wext 事件） | ✅ 完全兼容 | 事件通知，信道负载/STA 活动监控 |
| **WPS** | `WSC_INCLUDED` / `WSC_V2_SUPPORT` | 1（WscVendorPinCode） | CMDTHREAD_AP_RESTART 等内部命令 | ✅ 完全兼容 | 安全配置简化，PBC/PIN |
| **CoSR** | 无（空壳文件） | 0 | 无 | ✅ 完全兼容（空文件） | 无（未实现） |

---

## 14. 值得注意的发现

1. **所有 12 个模块均无 MT7992 排除条件**：与上半部分（D10a）中 TXBF 模块不同，下半部分的所有模块都没有 MT7992 特判逻辑。MT7992 作为 WiFi 7 芯片，原生支持所有这些特性。

2. **MBO 和 OCE 共享同一文件**：`mbo.c` 在 `#if defined(MBO_SUPPORT) || defined(OCE_SUPPORT)` 条件下编译，`MakeMboOceIE()` 同时构造 MBO 和 OCE 属性。两者使用相同的 OUI `{0x50, 0x6f, 0x9a, 0x16}`。

3. **CoSR 模块是空壳**：`cosr_core.c` 仅 15 行，除了版权声明外只有一个空的 `#ifdef RT_CFG80211_SUPPORT` / `#endif` 块。CoSR 功能可能尚未实现或已迁移。

4. **T2LM 是代码量最大的 WiFi 7 特性模块**：t2lm.c 有 4007 行，实现了完整的 AP/STA 侧 TID-to-Link Mapping 协议，包括 AT2LM（AP 侧）和 non-T2LM（STA 侧）两条路径，合约管理、TSF 过期处理、sanity check 等完整功能。

5. **HS R2 实际包含三个独立协议**：gas.c（GAS/ANQP）、hotspot.c（Hotspot 2.0 控制/Proxy ARP）、wnm.c（WNM/BTM/Proxy ARP 实现）。编译条件各不相同：`CONFIG_DOT11U_INTERWORKING`、`CONFIG_HOTSPOT`/`CONFIG_PROXY_ARA`、`CONFIG_DOT11V_WNM`/`CONFIG_PROXY_ARA`。

6. **WAPP 是事件通知枢纽**：WAPP 被 MBO、RRM、MAP、WNM、T2LM 等多个模块调用，是驱动向用户态 daemon 发送事件的核心通道。MAP 场景下 WAPP 是必需的。

7. **MBSS 11v 的 BSSID 生成逻辑复杂**：`mbss_11v_set_if_addr_gen3()` 基于 max_bssid_indicator 的 LSB 位掩码计算非 TX BSSID，支持多 band MAC 地址邻接检查（`MAC_ADDR_ADJACENT_CHK`），并处理多传输组场景。

8. **OCE FILS 是最复杂的连接优化模块**：oce_fils.c 实现了完整的 FILS（Fast Initial Link Setup）流程，包括认证、关联、EAPOL 密钥交换的异步处理（pending action 机制），需要用户态 daemon 配合完成加密解密。

9. **UAPSD 的 Service Period 管理高度复杂**：UAPSD_TriggerFrameHandle 实现了完整的 SP 管理，包括 Max SP Length 限制、per-AC 优先级排序、EOSP 帧标记、QoS Null 帧发送等。SP_ACCURATE 模式使用 Tx Done 统计精确控制 SP，但 MT_MAC 不支持（强制使用 rough 模式）。

10. **MLR 是 MLO 私有特性**：MLR（MLD Level Registration）是 MediaTek 私有特性，通过 Vendor IE 协商，支持 V1/V2 两个版本。V2 增加 Low RCPI 状态指示，用于低信号场景的链路管理。仅在 `MLR_MODE_MLR_V2` 时通过 `UniCmdStaRecForceMlrState` 设置 per-STA 强制状态。

11. **所有 rules.mk 均无条件编译**：与 D10a 一致，编译控制完全由源文件内 `#ifdef` 宏实现，rules.mk 仅列出 .o 文件列表。所有特性默认参与编译，由 Kconfig/Makefile 层面的宏定义决定是否生效。

12. **PS 模块的 APPS_MODE2 简化了 AP 侧 PS 处理**：当芯片支持 APPS_MODE2（高级省电模式 2）时，`RtmpHandleRxPsPoll()` 直接返回，`RtmpPsIndicate()` 仅更新 entry 状态而不执行传统 PS 队列管理，PS-Poll 处理由固件完成。

13. **WNM Proxy ARP 是数据路径优化**：HS R2 的 Proxy ARP 功能在数据路径中拦截 ARP Request / ND Solicitation / ND Advertisement 等报文，AP 代为响应，显著减少无线空口广播流量。同时支持 ICMPv4 Deny 过滤。

14. **WPS 通过 RTEnqueueInternalCmd 异步操作**：WPS 完成后通过 `CMDTHREAD_AP_RESTART` 异步重启 AP，ApCli 场景通过 `CMDTHREAD_APCLI_IF_DOWN` 关闭接口，避免在 WPS 状态机中直接执行阻塞操作。
