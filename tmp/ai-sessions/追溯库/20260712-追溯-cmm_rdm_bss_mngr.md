# 20260712 追溯分析报告: cmm_rdm_mt.c + bss_mngr.c

---

## 文件1: `cmm_rdm_mt.c` — DFS雷达检测

**路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_rdm_mt.c`
**总行数**: 9488 行

---

### 1.1 条件编译宏清单

| 宏名 | 出现位置 | 用途 |
|------|----------|------|
| `MT_DFS_SUPPORT` | L18~L9488 | 整个文件的编译总闸 |
| `WIFI_UNIFIED_COMMAND` | L46, L2674, L8508 | 统一命令接口（uCmd） |
| `DFS_SLAVE_SUPPORT` | L245, L355, L4044, L5434 | 从属模式DFS |
| `DFS_DBG_LOG_0` | L415, L423, L432, L9093 | 调试日志级别 |
| `BACKGROUND_SCAN_SUPPORT` | L376, L462, L1206, L1300, L2155, L3564, L3806, L4069, L4331, L5257, L5865, L6161, L6262, L6813, L7386, L8243 | 后台扫描 |
| `RDD_2_SUPPORTED` | L377, L467, L1241, L1557, L1574, L2368, L2915, L3160, L3453, L5602, L5640, L6069, L6185, L8902, L9312 | 第2个RDD支持 |
| `CONFIG_AP_SUPPORT` | L1365, L2196, L2479, L4296, L5101, L5564, L6497, L7486, L7669 | AP模式支持 |
| `DFS_VENDOR10_CUSTOM_FEATURE` | L1675, L2158, L5582, L5812, L6837 | 厂商定制DFS V10 |
| `DFS_SDB_SUPPORT` | L1706, L3895, L5615, L6189, L6725, L7942 | 同时双频支持 |
| `ZERO_PKT_LOSS_SUPPORT` | L1669, L6101 | 零丢包支持 |
| `DFS_ADJ_BW_ZERO_WAIT` | L1091, L1305, L1363, L3888, L4030, L4107, L4461, L4505, L4540, L5061, L5341, L5893, L6366, L7867, L8008 | 自适应BW零等待DFS |
| `DFS_ZEROWAIT_DEFAULT_FLOW` | L948, L2155, L3806, L3840, L4069, L4331, L4968, L5065, L5759, L6280, L6349, L6745, L6813, L8383 | 零等待默认流程 |
| `MAP_R2` | L867, L1069, L1096, L3271, L3415, L5595, L7921, L8874 | MAP R2规范 |
| `WIFI_MD_COEX_SUPPORT` | L1143, L4114, L6400, L6446, L6645 | Wi-Fi介质协调共存 |
| `CONFIG_MAP_SUPPORT` | L4519, L5006, L5162, L5196, L5576, L5974, L6334, L8059 | MAP协议支持 |
| `FTM_SUPPORT` | L3978 | 精细时间测量 |
| `DOT11_VHT_AC` | L2264, L2305, L3983, L4637, L4668, L6217, L7856 | VHT/AC 802.11ac |
| `TR181_SUPPORT` | L5588, L6017, L6053 | TR-181管理协议 |
| `OFFCHANNEL_SCAN_FEATURE` | L5586, L5682 | 离线信道扫描 |
| `DFS_CAC_R2` | L5787, L6319, L6365, L8684 | DFS CAC版本2 |
| `RDD_PROJECT_TYPE_1` | L9304 | RDD项目类型1 |
| `DOT11_N_SUPPORT` | L8531 | 802.11n支持 |
| `A_BAND_SUPPORT` | L8532 | A频段支持 |
| `CONFIG_STA_SUPPORT` | L5981 | STA模式支持 |
| `CONFIG_6G_SUPPORT` | L884 | 6GHz支持 |
| `ONDEMAND_DFS` | L7388 | 按需DFS |
| `CONFIG_RCSA_SUPPORT` | L2137, L5805 | RCSA支持 |
| `CONFIG_ATE` | L2174, L2182 | ATE测试模式 |
| `RDD_PROJECT_TYPE_2` | L8218 | RDD项目类型2 |

**整文件外围**: `#ifdef MT_DFS_SUPPORT` ... `#endif` (L18~L9488)，即整文件受此宏控制。

---

### 1.2 函数总表

以下按行号顺序列出所有函数（含 static/非static/INLINE）。**功能列用中文描述。**

#### 回调注册函数（简单赋值函数）
| 行号 | static | 函数签名 | 功能 |
|------|--------|----------|------|
| L63 | 否 | `k_ZeroWait_DFS_Collision_Report_Callback_Function_Registeration(...)` | 注册雷达检测碰撞回调 |
| L68 | 否 | `k_ZeroWait_DFS_CAC_Time_Meet_Report_Callback_Function_Registeration(...)` | 注册CAC超时回调 |
| L73 | 否 | `k_ZeroWait_DFS_NOP_Timeout_Report_Callback_Function_Registeration(...)` | 注册NOP超时回调 |
| L82 | INLINE | `do_cac_op(...)` | 更新/检查CAC完成标记（对单个ch_info） |
| L98 | 否 | `dfs_cac_op(...)` | DFS级CAC操作：按bw遍历通道列表更新/检查CAC状态 |
| L246 | INLINE | `ch_rdd_flag_op(...)` | RDD标记操作（reset/set/check） |
| L260 | 否 | `slave_rdd_op(...)` | 从属模式RDD操作，按bw设置/重置/检查雷达标记 |
| L357 | 否 | `IsChABand(phy_mode, channel)` | 检查是否为A频段（5G，非6G） |
| L367 | static | `ZeroWaitDfsEnable(...)` | 处理零等待DFS使能消息 |
| L383 | static | `ZeroWaitDfsInitAvalChListUpdate(...)` | 零等待初始化可用通道列表更新 |
| L444 | static | `ZeroWaitDfsMonitorChUpdate(...)` | 零等待监视通道更新 |
| L484 | static | `ZeroWaitDfsSetNopToChList(...)` | 强制设置NOP到通道列表 |
| L503 | static | `ZeroWaitDfsPreAssignNextTarget(...)` | 预分配下一目标通道 |
| L522 | static | `ZeroWaitShowTargetInfo(...)` | 显示目标通道信息 |
| L536 | 否 | `ZeroWaitDfsMsgHandle(...)` | 零等待DFS消息处理分发函数 |
| L570 | 否 | `ZeroWaitDfsCmdHandler(...)` | 零等待DFS命令处理（ioctl入口） |
| L595 | static | `ZeroWaitDfsQueryNopOfChList(...)` | 查询通道NOP状态 |
| L614 | 否 | `ZeroWaitDfsQueryAvalChListNonDbdc(...)` | 非DBDC模式查询可用通道列表 |
| L681 | static | `ZeroWaitDfsQueryAvalChList(...)` | 查询可用通道列表（含DBDC分支） |
| L831 | 否 | `ZeroWaitDfsQueryMsgHandle(...)` | 零等待DFS查询消息分发 |
| L848 | 否 | `DfsCheckHitBandBWDbdcMode(...)` | 检查DBDC模式下DFS碰撞频段BW |
| L859 | 否 | `ZeroWaitDfsQueryCmdHandler(...)` | 零等待DFS查询命令处理 |
| L881 | 否 | `DfsGetChCtrl(...)` | 获取通道控制器指针 |
| L891 | 否 | `DfsGetNonDfsDefaultCh(...)` | 获取非DFS默认通道 |
| L949 | 否 | `zero_wait_dfs_update_inband_nondfsch(...)` | 零等待更新带内非DFS通道 |
| L1029 | 否 | `mt_validate_dfs_channel_for_zw_dfs(...)` | 验证零等待DFS通道（STA/Repeater模式下扫描冲突检测） |
| L1056 | 否 | `zero_wait_dfs_update_ch(...)` | 零等待更新通道（核心状态机） |
| L1207 | 否 | `zero_wait_dfs_switch_ch(...)` | 零等待切换通道（受BACKGROUND_SCAN_SUPPORT保护） |
| L1307 | 否 | `Adj_ZeroWait_Status_Update(...)` | 自适应BW零等待状态更新 |
| L1366 | static INLINE | `AutoChannelSkipListCheck(...)` | 自动通道跳过列表检查 |
| L1381 | static INLINE | `CentToPrim(...)` | 中心频率转主通道 |
| L1387 | static | `DfsCheckChAvailableByBw(...)` | 按BW检查通道是否在列表中可用 |
| L1498 | static | `ByPassChannelByBw(...)` | 检查通道是否不支持指定BW（绕过） |
| L1516 | 否 | `DfsPrimToCent(...)` | 主通道转中心通道（含40/80/160） |
| L1552 | 否 | `DfsGetBgndParameter(...)` | 获取后台扫描参数 |
| L1594 | 否 | `DfsGetSysParameters(...)` | 获取并设置系统DFS参数 |
| L1651 | 否 | `DfsParamInit(...)` | DFS参数初始化（含所有雷达阈值） |
| L2148 | 否 | `DfsStateMachineInit(...)` | DFS状态机初始化 |
| L2166 | 否 | `Set_RadarDetectMode_Proc(...)` | 设置雷达检测模式（proc） |
| L2235 | 否 | `Set_RadarDetectStart_Proc(...)` | 启动雷达检测（proc） |
| L2285 | 否 | `Set_RadarDetectStop_Proc(...)` | 停止雷达检测（proc） |
| L2318 | 否 | `Set_ByPassCac_Proc(...)` | 设置旁路CAC（proc） |
| L2336 | 否 | `Set_RDDReport_Proc(...)` | 设置RDD报告（雷达模拟）（proc） |
| L2392 | 否 | `Trigger_RDD_Event(...)` | 触发RDD事件（调试）（proc） |
| L2419 | 否 | `MakeUpRDDEvent(...)` | 制造RDD事件（调试） |
| L2445 | 否 | `Set_DfsChannelShow_Proc(...)` | 显示DFS通道（proc） |
| L2458 | 否 | `Set_DfsBwShow_Proc(...)` | 显示DFS带宽（proc） |
| L2480 | 否 | `Set_DfsRDModeShow_Proc(...)` | 显示RD模式（proc） |
| L2510 | 否 | `Set_DfsRDDRegionShow_Proc(...)` | 显示RDD区域（proc） |
| L2520 | 否 | `Show_DfsNonOccupancy_Proc(...)` | 显示非占用状态（proc） |
| L2555 | 否 | `Nop_List_Backup(...)` | NOP列表备份 |
| L2604 | 否 | `show_dfs_ch_info_proc(...)` | 显示DFS通道信息（proc） |
| L2674 | 否 | `uni_dfs_dump_radar_sw_pls_info(...)` | 统一命令——dump软件雷达脉冲信息 |
| L2853 | 否 | `uni_dfs_dump_radar_hw_pls_info(...)` | 统一命令——dump硬件雷达脉冲信息 |
| L2902 | 否 | `uni_dfs_update_radar_info(...)` | 统一命令——更新雷达信息 |
| L2929 | 否 | `dfs_dump_radar_sw_pls_info(...)` | dump软件雷达脉冲信息 |
| L3103 | 否 | `dfs_dump_radar_hw_pls_info(...)` | dump硬件雷达脉冲信息 |
| L3146 | 否 | `dfs_update_radar_info(...)` | 更新雷达信息 |
| L3173 | 否 | `show_dfs_debug_proc(...)` | 显示DFS调试信息（proc） |
| L3217 | static | `dfs_ch_in_nop_status(...)` | 检查通道是否在NOP状态 |
| L3242 | static | `IsAllChannelUnavailable(...)` | 检查是否所有通道不可用 |
| L3272 | 否 | `mtk_nl80211_easymesh_set_nop_state_by_bw(...)` | EasyMesh设置NOP状态（MAP_R2） |
| L3417 | 否 | `Set_DfsNOP_Proc(...)` | 设置NOP（proc） |
| L3447 | 否 | `Set_DfsZeroWaitEnable_Proc(...)` | 设置零等待DFS使能（proc） |
| L3483 | 否 | `Set_DfsChSelPrefer_Proc(...)` | 设置通道选择偏好（proc） |
| L3499 | 否 | `Set_DfsZeroWaitCert_Proc(...)` | 设置零等待认证（proc） |
| L3521 | 否 | `Set_DfsZeroWaitCacTime_Proc(...)` | 设置零等待CAC时间（proc） |
| L3533 | 否 | `Set_DedicatedBwCh_Proc(...)` | 设置专用BW通道（proc） |
| L3586 | 否 | `Set_DfsZeroWaitDynamicCtrl_Proc(...)` | 零等待动态控制（proc） |
| L3602 | 否 | `Set_DfsZeroWaitNOP_Proc(...)` | 设置零等待NOP（proc） |
| L3633 | 否 | `Set_DfsTargetCh_Proc(...)` | 设置目标通道（proc） |
| L3665 | 否 | `DfsSetCalibration(...)` | 设置DFS校准 |
| L3676 | 否 | `DfsSetZeroWaitCacSecond(...)` | 设置二次零等待CAC |
| L3683 | 否 | `DfsBypassRadarStateCheck(...)` | 旁路雷达状态检查 |
| L3701 | 否 | `DfsZwBypassCac(...)` | DFS零等待旁路CAC |
| L3758 | 否 | `DfsSetZeroWaitInitMbssCh(...)` | 设置零等待初始化MBSS通道 |
| L3799 | 否 | `Set_Zwdfs_Proc(...)` | 设置零等待DFS（wdev级别） |
| L3947 | 否 | `DfsSyncCh1stBss(...)` | 同步通道到第一个BSS |
| L3963 | 否 | `DfsRadarChannelCheck(...)` | DFS雷达通道检查 |
| L4009 | 否 | `DfsCacEndUpdate(...)` | CAC结束更新 |
| L4070 | 否 | `dfs_off_cac_end_update(...)` | 离线CAC结束更新 |
| L4217 | 否 | `DfsSetOutbandCacDone(...)` | 设置带外CAC完成 |
| L4286 | 否 | `dfs_get_band_by_ch(...)` | 按通道获取频段 |
| L4297 | 否 | `DfsChannelSwitchTimeoutAction(...)` | 通道切换超时处理 |
| L4348 | 否 | `DfsSwitchChAfterRadarDetected(...)` | 雷达检测后的通道切换 |
| L4392 | 否 | `DfsAPRestart(...)` | DFS重启AP |
| L4427 | 否 | `DfsCacNormalStart(...)` | 正常CAC启动 |
| L4541 | 否 | `DfsAdjBwCacDone(...)` | 自适应BW CAC完成处理 |
| L4633 | 否 | `DfsCacRestrictBand(...)` | 限制频段（气象频段5600~5650MHz） |
| L4651 | 否 | `DfsCacRestrictBandForCentralCh(...)` | 中心通道的气象频段限制 |
| L4682 | 否 | `DfsBuildChannelList(...)` | 构建通道列表（含NOP恢复） |
| L4764 | 否 | `DfsBuildChannelGroupByBw(...)` | 按BW构建通道组 |
| L4832 | 否 | `DfsCheckBwGroupAllAvailable(...)` | 检查BW组是否全部可用 |
| L4888 | 否 | `DfsSwitchCheck(...)` | DFS切换检查（TX校准旁路） |
| L4930 | 否 | `DfsStopWifiCheck(...)` | 停止WiFi检查 |
| L4948 | static | `RestoreCfgCh(...)` | 恢复配置通道 |
| L5102 | 否 | `DfsNonOccupancyCountDown(...)` | NOP倒计时 |
| L5270 | static | `DfsSetNOPSaveForRestore(...)` | 设置NOP恢复保存（ch36~64 BW160） |
| L5298 | 否 | `WrapDfsSetNonOccupancy(...)` | 包装设置非占用时间 |
| L5381 | 否 | `DfsSetNonOccupancy(...)` | 设置非占用时间（核心实现） |
| L5565 | 否 | `WrapDfsRddReportHandle(...)` | 包装雷达检测报告处理（核心事件处理） |
| L6080 | 否 | `DfsRddReportHandle(...)` | RDD报告处理（检查雷达是否真检测到） |
| L6210 | 否 | `WrapDfsSelectChannel(...)` | 包装选通道 |
| L6227 | 否 | `DfsSelectChannel(...)` | 选通道（核心实现） |
| L6387 | 否 | `WrapDfsRandomSelectChannel(...)` | 包装随机选通道（含目标通道检查） |
| L6418 | static | `DfsCheckChPriorityByCh(...)` | 按通道检查优先级 |
| L6436 | 否 | `DfsRandomSelectChannel(...)` | 随机选通道（核心选道算法） |
| L6849 | 否 | `DfsV10FindNonNopChannel(...)` | V10查找非NOP通道 |
| L6870 | 否 | `DfsV10W56FindMaxNopDuration(...)` | V10 W56最大NOP时长 |
| L6897 | 否 | `DfsV10CheckGrpChnlLeft(...)` | V10检查组内剩余通道 |
| L6940 | 否 | `DfsV10CheckChnlGrpW52(...)` | V10检查W52组（ch36~48） |
| L6954 | 否 | `DfsV10CheckChnlGrpW53(...)` | V10检查W53组（ch52~64） |
| L6968 | 否 | `DfsV10CheckChnlGrpW56UA(...)` | V10检查W56 UA组（100~112） |
| L6982 | 否 | `DfsV10CheckChnlGrpW56UB(...)` | V10检查W56 UB组（116~128） |
| L6997 | 否 | `DfsV10CheckChnlGrpW56UC(...)` | V10检查W56 UC组（132~144） |
| L7021 | 否 | `DfsV10CheckW56Grp(...)` | V10检查W56组综合 |
| L7039 | 否 | `DfsV10CheckChnlGrp(...)` | V10检查通道组 |
| L7057 | 否 | `DfsV10W56APDownStart(...)` | V10 W56 AP下线开始 |
| L7085 | 否 | `DfsV10SelectBestChannel(...)` | V10选择最佳通道 |
| L7124 | 否 | `DfsV10AddWeighingFactor(...)` | V10添加权重因子 |
| L7163 | 否 | `DfsV10W56APDownTimeCountDown(...)` | V10 W56 AP下线倒计时 |
| L7179 | 否 | `DfsV10W56APDownEnbl(...)` | V10 W56 AP下线使能 |
| L7214 | 否 | `DfsV10W56APDownPass(...)` | V10 W56 AP下线结束 |
| L7229 | 否 | `DfsV10APBcnUpdate(...)` | V10 AP信标更新 |
| L7436 | 否 | `DfsBwChQueryByDefault(...)` | 按BW查询默认可用通道（递进降BW） |
| L7651 | 否 | `DfsBwChQueryAllList(...)` | 查询所有BW的可用通道列表 |
| L7720 | 否 | `DfsDedicatedCheckChBwValid(...)` | 检查专用DFS通道BW有效性 |
| L7755 | 否 | `DfsAdjustBwSetting(...)` | 调整BW设置（cfg配置层） |
| L7790 | 否 | `DfsAdjustOpBwSetting(...)` | 调整操作BW设置（运行层） |
| L7824 | 否 | `WrapDfsRadarDetectStart(...)` | 包装启动雷达检测 |
| L7891 | 否 | `DfsRadarDetectStart(...)` | 启动雷达检测（核心实现） |
| L7974 | 否 | `WrapDfsRadarDetectStop(...)` | 包装停止雷达检测 |
| L7981 | 否 | `DfsRadarDetectStop(...)` | 停止雷达检测 |
| L7999 | 否 | `DfsDedicatedOutBandRDDStart(...)` | 启动专用带外RDD |
| L8042 | 否 | `DfsDedicatedOutBandRDDRunning(...)` | 运行专用带外RDD（管理outband CAC） |
| L8214 | 否 | `DfsDedicatedOutBandRDDStop(...)` | 停止专用带外RDD |
| L8226 | 否 | `DfsIsRadarHitReport(...)` | 查询雷达碰撞报告标记 |
| L8233 | 否 | `DfsRadarHitReportReset(...)` | 重置雷达碰撞报告标记 |
| L8240 | 否 | `DfsReportCollision(...)` | 报告DFS碰撞（通知上层） |
| L8253 | 否 | `DfsIsTargetChAvailable(...)` | 目标通道是否可用 |
| L8263 | 否 | `DfsIsOutBandAvailable(...)` | 带外通道是否可用 |
| L8275 | 否 | `DfsOutBandCacReset(...)` | 重置带外CAC |
| L8283 | 否 | `DfsSetCacRemainingTime(...)` | 设置CAC剩余时间 |
| L8312 | 否 | `DfsOutBandCacCountUpdate(...)` | 带外CAC计数更新（每秒轮询） |
| L8399 | 否 | `DfsDedicatedExamineSetNewCh(...)` | 检查设置新通道 |
| L8426 | 否 | `DfsDedicatedSetNewChStat(...)` | 设置新通道状态 |
| L8500 | 否 | `mtRddControl(...)` | RDD控制入口（统一/传统命令分发） |
| L8523 | 否 | `DfsGetCentCh(...)` | 获取中心通道 |
| L8562 | 否 | `DfsDedicatedScanStart(...)` | 专用扫描启动 |
| L8604 | 否 | `DfsInitDedicatedScanStart(...)` | 初始化专用扫描启动 |
| L8613 | 否 | `DfsSetInitDediatedScanStart(...)` | 设置初始化专用扫描启动标记 |
| L8619 | 否 | `DfsDedicatedInBandSetChannel(...)` | 设置专用带内通道 |
| L8816 | 否 | `DfsDedicatedOutBandSetChannel(...)` | 设置专用带外通道 |
| L8903 | 否 | `DfsDedicatedDynamicCtrl(...)` | 专用DFS动态控制 |
| L8934 | 否 | `Set_ModifyChannelList_Proc(...)` | 修改通道列表（proc） |
| L8958 | 否 | `Show_available_BwCh_Proc(...)` | 显示可用BW通道（proc） |
| L8970 | 否 | `Show_NOP_Of_ChList(...)` | 显示通道NOP列表（proc） |
| L8991 | 否 | `Show_Target_Ch_Info(...)` | 显示目标通道信息（proc） |
| L8997 | 否 | `ZeroWait_DFS_Initialize_Candidate_List(...)` | 零等待初始化候选列表 |
| L9111 | 否 | `DfsProvideAvailableChList(...)` | 提供可用通道列表 |
| L9146 | 否 | `DfsProvideNopOfChList(...)` | 提供通道NOP列表 |
| L9188 | 否 | `ZeroWait_DFS_set_NOP_to_Channel_List(...)` | 零等待设置NOP到通道列表 |
| L9237 | 否 | `ZeroWait_DFS_Pre_Assign_Next_Target_Channel(...)` | 预分配下一目标通道 |
| L9248 | 否 | `ZeroWait_DFS_Next_Target_Show(...)` | 显示下一目标 |
| L9259 | 否 | `ZeroWait_DFS_collision_report(...)` | 零等待碰撞报告 |
| L9274 | 否 | `DfsZeroHandOffRecovery(...)` | 零等待hand-off恢复 |
| L9300 | 否 | `dfs_rddidx_to_dbdc(...)` | RDD索引映射到DBDC索引 |
| L9335 | 否 | `DfsSetNewChInit(...)` | 设置新通道初始化标记 |
| L9343 | 否 | `get_dfs_range(...)` | 获取DFS通道范围索引 |
| L9429 | 否 | `judge_dfs_range_change(...)` | 判断DFS范围变化（扩展/缩小/不变） |
| L9458 | 否 | `update_cac_ctrl_status(...)` | 更新CAC控制状态 |

**总计约 140+ 个函数**。其中 static 约 15 个，INLINE 约 3 个，其余为非static（全局可见）。

---

### 1.3 空函数/直接return函数

| 行号 | 函数 | 说明 |
|------|------|------|
| L3665~L3673 | `DfsSetCalibration(...)` | 仅检查参数是否非0，走不同日志分支 |
| L3676~L3681 | `DfsSetZeroWaitCacSecond(...)` | 仅设置一个flag = TRUE |
| L8226~L8231 | `DfsIsRadarHitReport(...)` | 直接返回布尔值读取 |
| L8233~L8238 | `DfsRadarHitReportReset(...)` | 直接设置flag = FALSE |
| L8253~L8261 | `DfsIsTargetChAvailable(...)` | 简单逻辑判断后返回 |
| L8263~L8273 | `DfsIsOutBandAvailable(...)` | 简单逻辑判断后返回 |
| L8275~L8281 | `DfsOutBandCacReset(...)` | 设置两个字段=0 |
| L9237~L9246 | `ZeroWait_DFS_Pre_Assign_Next_Target_Channel(...)` | 仅赋值三个字段 |
| L9248~L9257 | `ZeroWait_DFS_Next_Target_Show(...)` | 仅打印一行调试信息 |
| L9335~L9341 | `DfsSetNewChInit(...)` | 设置一个flag=INIT |
| L4286~L4291 | `dfs_get_band_by_ch(...)` | 直接调hc_get_hw_band_idx返回 |

**注**: 该文件大部分函数为较大的逻辑函数（100~500行），特别是DFS状态机处理、通道选择、雷达检测处理等。没有真正意义上的空函数（仅有函数体声明无代码）。

---

### 1.4 跨模块引用

**EXPORT_SYMBOL 导出的符号**:
1. L78: `k_ZeroWait_DFS_Collision_Report_Callback_Function_Registeration`
2. L79: `k_ZeroWait_DFS_CAC_Time_Meet_Report_Callback_Function_Registeration`
3. L80: `k_ZeroWait_DFS_NOP_Timeout_Report_Callback_Function_Registeration`

**外部函数调用（跨模块）**:
- `hc_get_channel_ctrl()` — hdev模块获取通道控制器
- `HcGetBandByWdev()` — 按wdev获取频段索引
- `hc_get_hw_band_idx()` — 获取硬件频段索引
- `mtRddControl()` — RDD硬件控制（本文件也定义了该函数，但内部转调MtCmdRddCtrl/UniCmdRddCtrl）
- `MlmeEnqueue()` / `RTMP_MLME_HANDLER()` — MLME队列管理
- `RTEnqueueInternalCmd()` — 内部命令队列
- `RTMPInitTimer()` / `RTMPSetTimer()` — 定时器管理
- `perform_channel_change()` / `rtmp_set_channel()` — 通道切换
- `DfsDedicatedInBandSetChannel()` / `DfsDedicatedOutBandSetChannel()` — 专用DFS通道设置
- `BuildChannelList()` — 构建通道列表
- `RadarStateCheck()` — 雷达状态检查
- `AutoChSelUpdateChannel()` — 自动通道选择更新
- `APStartUp()` / `APStop()` — AP启动/停止
- `UpdateBeaconHandler()` — 信标更新
- `wapp_send_*()` — MAP/WAPP通知
- `os_alloc_mem()` / `os_free_mem()` / `os_zero_mem()` — 内存操作
- `copy_from_user()` / `copy_to_user()` — 用户空间拷贝

**全局变量**:
- `g_radar_info[HW_RDD_NUM]` — 全局雷达报告信息
- `uni_g_radar_info[HW_RDD_NUM]` — 统一命令版本
- `radar_detected_callback_func`, `DfsCacTimeOutCallBack`, `DfsNopTimeOutCallBack` — 回调函数指针

---

## 文件2: `bss_mngr.c` — BSS管理

**路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/bss_mngr/bss_mngr.c`
**总行数**: 7373 行

---

### 2.1 条件编译宏清单

| 宏名 | 出现位置 | 用途 |
|------|----------|------|
| `DOT11V_MBSSID_SUPPORT` | L733, L1314, L3678, L7321 | 802.11v多BSSID |
| `DOT11_EHT_BE` | L143, L259, L283, L370, L381, L426, L446, L468, L577, L591, L627, L662, L711, L904, L1060, L1145, L1211, L1255, L1284, L1319, L1628, L1715, L1774, L1805, L1831, L1861, L1870, L1897, L1921, L1956, L2098, L2155, L2167, L2209, L2305, L2372, L2505, L2596, L2658, L2833, L2950, L3162, L3296, L3430, L3444, L3574, L3602, L3644, L3688, L3780, L4044, L4095, L4114, L4169, L4484, L4504, L4657, L4704, L4734, L4759, L4783, L4838, L4973, L5049, L5091, L5149, L5185, L5233, L5346, L5533, L5579, L5632, L5685, L5732, L5779, L5846, L5911, L5948, L5971, L6028, L6125, L6231, L6435, L6504, L6557, L6829, L6929, L7016, L7082, L7149, L7186, L7309, L7332 | 802.11be EHT（Wi-Fi 7）所有MLO相关功能 |
| `CONFIG_6G_SUPPORT` | L883, L2981, L3180, L3223 | 6GHz支持 |
| `CONFIG_AP_SUPPORT` | L不适用（仅.h中） | AP模式 |
| `PRE_CFG_SUPPORT` | L7149, L7186, L7307 | 预配置支持 |
| `APCLI_SUPPORT` | L7186 | AP Client支持 |
| `MWDS` | L6504, L7360 | Mesh WDS |
| `CONFIG_AP_SUPPORT`（隐含在DOT11V_MBSSID_SUPPORT中） | — | — |

**关键说明**: 约60%的代码受 `#ifdef DOT11_EHT_BE` 保护（Wi-Fi 7 MLO特性），这意味着在非Wi-Fi 7固件中大部分MLO相关功能不会被编译。

---

### 2.2 函数总表

#### 2.2.1 内部静态辅助函数（BSS索引管理）

| 行号 | static | 函数签名 | 功能 |
|------|--------|----------|------|
| L36 | static | `bss_idx_assigned(u8 idx)` | 检查BSS索引是否已分配 |
| L46 | static | `bss_idx_set(u8 idx)` | 设置BSS索引bitmap位 |
| L52 | static | `bss_idx_clear(u8 idx)` | 清除BSS索引bitmap位 |
| L58 | static | `bss_idx_aquire(void)` | 从bitmap分配一个未使用的BSS索引 |
| L80 | static | `bss_idx_bitmap_init(void)` | 初始化BSS索引bitmap |
| L104 | static | `bss_idx_bitmap_deinit(void)` | 去初始化BSS索引bitmap |
| L120 | static | `get_tx_bss_idx(struct bmgr_entry *entry)` | 获取NT-BSS对应的TX-BSS索引 |
| L358 | static | `bss_idx_mld_inited(struct bmgr_entry *entry)` | 检查entry的MLD缓冲是否初始化 |

#### 2.2.2 MLD组管理（#ifdef DOT11_EHT_BE）

| 行号 | static | 函数签名 | 功能 |
|------|--------|----------|------|
| L144 | static | `bmgr_event_ops_get(void)` | 获取事件操作函数表指针 |
| L149 | static | `mld_grp_assigned(u8 idx)` | 检查MLD组索引是否已分配 |
| L159 | static | `mld_grp_set(u8 idx)` | 设置MLD组bitmap位 |
| L165 | static | `mld_grp_clear(u8 idx)` | 清除MLD组bitmap位 |
| L175 | static | `mld_grp_aquire(u8 base)` | 分配MLD组索引 |
| L201 | static | `mld_grp_bitmap_init(void)` | 初始化MLD组bitmap |
| L225 | static | `mld_grp_bitmap_deinit(void)` | 去初始化MLD组bitmap |
| L238 | static | `mld_sta_clear(u16 mld_sta_idx)` | 清除MLD STA条目 |
| L251 | static | `mld_sta_init(void)` | 初始化所有MLD STA |
| L259 | static | `mld_twt_init(struct bss_mlo_twt *mlo_twt_ctrl)` | 初始化MLD TWT控制 |
| L268 | static | `mld_twt_deinit(struct bss_mlo_twt *mlo_twt_ctrl)` | 去初始化MLD TWT控制 |
| L284 | static | `mld_sta_acquire(u8 *mld_addr, u8 frm_subtype, u8 *setup_link_addr)` | 获取/重用MLD STA索引 |
| L342 | static | `mld_sta_release(u16 mld_sta_idx)` | 释放MLD STA索引 |
| L370 | static | `bmgr_mld_reset(struct bmgr_mlo_dev *mld)` | 重置MLD设备结构 |
| L381 | static | `alloc_bcn_appl_elem_per_sta_pf(struct bmgr_entry *entry)` | 分配信标Per-STA Profile缓冲区 |
| L426 | static | `free_bcn_appl_elem_per_sta_pf(struct bmgr_entry *entry)` | 释放信标Per-STA Profile缓冲区 |
| L446 | static | `clean_bcn_appl_elem_per_sta_pf(struct bmgr_entry *entry)` | 清空信标Per-STA Profile缓冲区 |
| L468 | static | `mld_add_appl_elem(struct bmgr_entry *repted_entry, u8 *buf, u16 buf_len)` | 向MLO汇报链路添加应用元素到Per-STA Profile |
| L579 | static | `mld_remove_appl_elem(struct bmgr_entry *repted_entry)` | 移除MLO汇报链路的Per-STA Profile |
| L591 | static | `mld_free_reconfig_ml_ie(struct bmgr_mlo_dev *mld)` | 释放重配置ML IE缓冲区 |
| L627 | static | `mld_clean_reconfig_ml_ie(struct bmgr_mlo_dev *mld)` | 清空重配置ML IE |
| L662 | static | `mld_alloc_reconfig_ml_ie(struct bmgr_mlo_dev *mld)` | 分配重配置ML IE缓冲区 |
| L1717 | static | `tid_map_sanity(struct bmgr_entry *entry)` | TID映射完整性检查 |
| L1774 | static | `mld_attr_sanity(struct bmgr_mld_attr *mld_attr)` | MLD属性完整性检查 |
| L1805 | static | `bss_mngr_is_mld_addr_used(u8 *addr)` | 检查MLD MAC地址是否已使用 |
| L1831 | static | `bss_mngr_is_link_addr_used(u8 *addr)` | 检查链路MAC地址是否已使用 |
| L1870 | static | `bss_mngr_con_fill_attr_to_mld(...)` | 填充MLD属性 |
| L1897 | static | `bss_mngr_con_fill_update_info(...)` | 填充BSS更新信息 |
| L1921 | static | `bss_mngr_con_mld_sync_ie(u8 mld_grp)` | 同步MLD内所有链路的IE |
| L1956 | static | `bss_mngr_con_mld_group_create(...)` | 创建MLD组 |
| L2098 | static | `bss_mngr_con_mld_group_destroy(...)` | 销毁MLD组 |
| L2167 | static | `bss_mngr_con_mld_attr_merge(...)` | 合并MLD属性 |
| L2209 | static | `bss_mngr_con_mld_group_attr_set(...)` | 设置MLD组属性 |
| L2305 | static | `bss_mngr_con_mld_get_tsf_offset(...)` | 获取MLD TSF偏移（Per-STA Profile用） |
| L2372 | static | `bss_mngr_con_mld_group_add_link(...)` | 向MLD组添加链路 |
| L2505 | static | `bss_mngr_con_mld_group_del_link(...)` | 从MLD组删除链路 |
| L2596 | 否 | `bss_mngr_con_sync_mld_relation(...)` | 同步entry的MLD关系（创建/加入/离开/销毁） |
| L2658 | static | `bss_mngr_con_mld_reconfig_ie_op(...)` | MLD重配置IE操作 |
| L2803 | 否 | `bss_mngr_con_mld_reconfig_peer_mld(...)` | MLR时处理peer MLD的ML重配置 |

#### 2.2.3 IE构建/更新函数

| 行号 | static | 函数签名 | 功能 |
|------|--------|----------|------|
| L713 | static | `get_bss_entry_by_netdev(PNET_DEV pNetDev)` | 按netdev查找BSS条目 |
| L734 | 否 | `bss_mngr_con_ie_update_mbss(struct bmgr_entry *entry)` | 更新多BSSID IE |
| L862 | static | `is_6g_rnr_required(repting_entry, repted_entry)` | 判断是否需要6G RNR报告 |
| L958 | static | `bss_mngr_con_build_rnr_for_6g(repting_entry)` | 构建6G RNR IE |
| L1023 | 否 | `bss_mngr_con_ie_update_rnr_for_6g(entry)` | 更新6G RNR IE |
| L1064 | 否 | `bss_mngr_con_build_rnr_for_mld(entry)` | 构建MLD内RNR IE |
| L1145 | 否 | `bss_mngr_con_ie_update_rnr_for_mld(entry)` | 更新MLD RNR IE |
| L1211 | 否 | `bss_mngr_con_ie_update_mld(entry)` | 更新ML IE |
| L1255 | 否 | `bss_mngr_con_ie_update_tid_to_link_map(entry)` | 更新TID-to-Link映射IE |
| L1286 | static | `bss_mngr_con_sync_ie(entry)` | 同步单个entry的所有IE |
| L1341 | static | `bss_mngr_con_ie_update(PNET_DEV pNetDev)` | 按netdev更新IE |
| L1356 | 否 | `bss_mngr_con_ie_buf_alloc(entry)` | 分配IE缓冲区 |
| L1554 | 否 | `bss_mngr_con_ie_buf_free(entry)` | 释放IE缓冲区 |
| L1635 | 否 | `bss_mngr_con_ie_buf_clean(entry)` | 清空IE缓冲区 |

#### 2.2.4 信标更新相关

| 行号 | static | 函数签名 | 功能 |
|------|--------|----------|------|
| L2839 | static | `is_peer_bcn_update_require(peer_entry, entry)` | 判断peer是否需要信标更新 |
| L2876 | 否 | `bss_mngr_con_bcn_update(entry)` | 触MLD组内信标更新 |
| L2920 | 否 | `bss_mngr_con_sync_bcn_update(PNET_DEV pNetDev)` | 按netdev同步信标更新 |
| L2942 | 否 | `bss_mngr_con_sync_entry(entry)` | 同步单个entry（关系+IE+信标） |

#### 2.2.5 设备注册/更新/信息

| 行号 | static | 函数签名 | 功能 |
|------|--------|----------|------|
| L2963 | 否 | `bss_mngr_get_pad_by_band_idx(u8 band_idx)` | 按频段索引获取pAd指针 |
| L2982 | static | `bss_mngr_is_ap_6g_only(void)` | 检查AP是否仅6G运行 |
| L3004 | static | `bss_mngr_update_iob_disc(void)` | 更新带内发现规则 |
| L3079 | 否 | `bss_mngr_con_update_oob_6g_disc(...)` | 更新带外6G发现规则 |
| L3098 | static | `bss_mngr_con_dev_reg(...)` | BSS设备注册（核心） |
| L3205 | static | `bss_mngr_con_dev_dereg(...)` | BSS设备注销 |
| L3238 | 否 | `bss_mngr_con_dev_update(...)` | BSS设备更新 |
| L3275 | static | `bss_mngr_ext_entry_init(void)` | 扩展entry初始化（无效索引占位） |
| L3331 | static | `bss_mngr_con_init(void)` | BSS管理器初始化 |
| L3354 | static | `bss_mngr_con_deinit(void)` | BSS管理器去初始化 |
| L3431 | static | `bss_mngr_get_mld_type_str(...)` | MLD类型转字符串 |
| L3446 | static | `bss_mngr_con_info_show(u8 type)` | 显示BSS管理器信息 |

#### 2.2.6 查询/接口函数

| 行号 | static | 函数签名 | 功能 |
|------|--------|----------|------|
| L3679 | 否 | `bss_mngr_con_query_mbss_ie(...)` | 查询多BSSID IE（信标/探测响应） |
| L3790 | 否 | `bss_mngr_con_query_rnr_ie(...)` | 查询RNR IE |
| L3914 | 否 | `bss_mngr_con_query_is_repted_ssid(...)` | 查询SSID是否被报告 |
| L3957 | 否 | `bss_mngr_con_query_is_mld_enabled(...)` | 查询MLD是否使能 |
| L3964 | 否 | `bss_mngr_con_query_is_in_mlo_csa(...)` | 查询是否在MLO CSA中 |
| L4006 | 否 | `bss_mngr_con_query_netdev_by_band(...)` | 按频段查询netdev |
| L4045 | 否 | `bss_mngr_con_mld_query_netdev_by_link(...)` | 按MLD组+链路查询netdev |
| L4076 | static | `bss_mngr_con_bss_lookup(u8 *link_addr)` | 按链路MAC查找BSS |
| L4096 | static | `bss_mngr_con_mld_lookup(u8 *mld_addr)` | 按MLD MAC查找MLD |
| L4114 | static | `bss_mngr_con_mld_conn_query(...)` | 查询MLD连接 |
| L4148 | static | `get_bss_idx_by_requested_dot11be_mld_id(...)` | 按请求的MLD ID查找BSS索引 |
| L4169 | 否 | `bss_mngr_con_query_mld_info(...)` | 查询MLD信息（多类型） |
| L4467 | 否 | `bss_mngr_con_query_tid_to_link_map_ie(...)` | 查询TID-to-Link映射IE |
| L4485 | 否 | `bss_mngr_con_query_multi_link_traffic_ie(...)` | 查询多链路流量IE |

#### 2.2.7 MLD STA连接管理（#ifdef DOT11_EHT_BE）

| 行号 | static | 函数签名 | 功能 |
|------|--------|----------|------|
| L4504 | 否 | `bss_mngr_con_add_mld_sta(...)` | 添加MLD STA到硬件 |
| L4657 | static | `mld_conn_sanity(...)` | MLD连接完整性检查 |
| L4704 | static | `mld_assign_peer_str_bitmap(...)` | 分配peer STR bitmap |
| L4734 | 否 | `bss_mngr_con_mld_bss_linkup(...)` | MLD链路UP |
| L4759 | 否 | `bss_mngr_con_mld_bss_linkdown(...)` | MLD链路DOWN |
| L4783 | 否 | `bss_mngr_con_mld_bmc_sn_qry(...)` | 查询BMC序列号 |
| L4838 | 否 | `bss_mngr_con_mld_conn_req(...)` | MLD连接请求 |
| L4973 | 否 | `bss_mngr_con_mld_conn_act(...)` | MLD连接激活 |
| L5049 | 否 | `bss_mngr_con_mld_disconn_all_mld_sta(...)` | 断开所有MLD STA |
| L5091 | static | `bss_mngr_con_del_mld_sta_link(...)` | 删除MLD STA的一个链路 |
| L5149 | 否 | `bss_mngr_con_del_mld_sta(...)` | 删除MLD STA所有链路 |
| L5185 | 否 | `bss_mngr_con_mld_disconn_op(...)` | MLD断开操作 |
| L5233 | 否 | `bss_mngr_con_mld_add_sta_profile(...)` | 添加STA Profile |
| L5322 | 否 | `bss_mngr_con_mld_remove_sta_profile(...)` | 移除STA Profile |
| L5346 | 否 | `bss_mngr_con_sync_ml_probe_rsp_per_sta_profile(...)` | 同步ML探测响应Per-STA Profile |

#### 2.2.8 BA/TWT/EML操作

| 行号 | static | 函数签名 | 功能 |
|------|--------|----------|------|
| L5533 | 否 | `bss_mngr_con_mld_ba_ori_setup(...)` | MLD BA发起方设置 |
| L5579 | 否 | `bss_mngr_con_mld_ba_resrc_ori_add(...)` | MLD BA发起方资源添加 |
| L5632 | 否 | `bss_mngr_con_mld_ba_resrc_rec_add(...)` | MLD BA接收方资源添加 |
| L5685 | 否 | `bss_mngr_con_mld_ba_resrc_ori_del(...)` | MLD BA发起方资源删除 |
| L5732 | 否 | `bss_mngr_con_mld_ba_resrc_rec_del(...)` | MLD BA接收方资源删除 |
| L5779 | 否 | `bss_mngr_con_mld_ba_add_to_asic(...)` | MLD BA写入ASIC |
| L5846 | 否 | `bss_mngr_con_mld_ba_del_from_asic(...)` | MLD BA从ASIC删除 |
| L5911 | 否 | `bss_mngr_con_twt_agg_timeout_fun(...)` | TWT聚合超时处理函数（workqueue） |
| L5937 | static | `bss_mngr_con_twt_agg_timer_cancel(...)` | 取消TWT聚合定时器 |
| L5948 | static | `bss_mngr_con_twt_agg_timeout_exec(...)` | TWT聚合超时执行（定时器回调） |
| L5971 | 否 | `bss_mngr_con_mld_twt_action_frm_forward(...)` | MLD TWT动作帧转发 |
| L6028 | static | `action_frame_breakdown_with_linkid(...)` | 按linkid分解TWT动作帧 |
| L6125 | 否 | `bss_mngr_con_mld_twt_action_frm_breadown(...)` | MLD TWT动作帧分解（1→N） |
| L6231 | 否 | `bss_mngr_con_mld_twt_action_frm_agg(...)` | MLD TWT动作帧聚合（N→1） |
| L6435 | 否 | `bss_mngr_con_mld_twt_wait_ack_inform(...)` | MLD TWT等待ACK通知 |

#### 2.2.9 其他操作

| 行号 | static | 函数签名 | 功能 |
|------|--------|----------|------|
| L6505 | 否 | `bss_mngr_con_mwds_cap_sync(...)` | MWDS能力同步 |
| L6557 | 否 | `bss_mngr_con_mld_critical_update(...)` | MLD关键更新触发 |
| L6738 | 否 | `bss_mngr_con_mld_critical_update_op_lock(...)` | MLD关键更新操作锁 |
| L6929 | 否 | `bss_mngr_con_mld_eml_op_update(...)` | MLD EML操作更新 |
| L7016 | static | `mld_link_recomm_sanity(...)` | 链路推荐完整性检查 |
| L7082 | 否 | `bss_mngr_con_mld_tx_link_recomm(...)` | MLD发送链路推荐 |
| L7150 | 否 | `pre_cfg_mld_sta_add(...)` | 预配置MLD STA添加 |
| L7187 | 否 | `pre_cfg_mld_ap_add(...)` | 预配置MLD AP添加 |

#### 2.2.10 操作表

| 行号 | static | 对象 | 功能 |
|------|--------|------|------|
| L7311~L7372 | 否 | `struct bss_mngr_ops bmgr_ops` | BSS管理器全部操作函数表（导出接口） |

**总计约 110+ 个函数**。其中 static 约 60+ 个（内部使用），非 static 约 50 个（通过`bmgr_ops`表导出或全局可见）。

---

### 2.3 空函数/直接return函数

该文件中函数体通常较小，但多数有实际逻辑。以下为较简单的函数：

| 行号 | 函数 | 说明 |
|------|------|------|
| L36~L44 | `bss_idx_assigned` | 约4行，简单bitmap检查 |
| L46~L50 | `bss_idx_set` | 约4行，简单bitmap设置 |
| L52~L56 | `bss_idx_clear` | 约4行，简单bitmap清除 |
| L144~L147 | `bmgr_event_ops_get` | 直接返回全局指针 |
| L149~L157 | `mld_grp_assigned` | 简单bitmap检查 |
| L159~L163 | `mld_grp_set` | 简单bitmap设置 |
| L165~L169 | `mld_grp_clear` | 简单bitmap清除 |
| L2963~L2979 | `bss_mngr_get_pad_by_band_idx` | 简单遍历查找 |
| L3957~L3962 | `bss_mngr_con_query_is_mld_enabled` | 直接返回entry有效性 |

**注**: 该文件没有完全空函数体，所有函数都有实质性操作（至少包含`MTWF_DBG`日志）。

---

### 2.4 跨模块引用

**全局变量**:
- `struct bss_manager bss_mngr` (L22) — BSS管理器的全局实例，包含所有entry、MLD、STA信息

**导出接口表**: `struct bss_mngr_ops bmgr_ops` (L7311~L7372)
导出函数包括:
- `bmgr_init` / `bmgr_deinit` — 初始化/去初始化
- `bmgr_bss_reg` / `bmgr_bss_dereg` / `bmgr_bss_update` — 设备注册/注销/更新
- `bmgr_show_info` — 显示调试信息
- `bmgr_ie_update` — IE更新入口
- `bmgr_sync_bcn_update` — 同步信标更新
- `bmgr_get_pad_by_band_idx` — 获取pAd指针
- `bmgr_query_mbss_info` — 多BSSID信息查询
- `bmgr_query_rnr_info` — RNR信息查询
- `bmgr_query_is_repted_ssid` — SSID报告状态查询
- `bmgr_query_is_mld_wdev` — MLD wdev查询
- `bmgr_query_is_in_mlo_csa` — MLO CSA状态查询
- `bmgr_update_oob_6g_disc` — 6G带外发现更新
- `bmgr_query_netdev_by_band` — 按频段查询netdev
- `bmgr_mld_group_create/destroy/attr_set/add_link/del_link` — MLD组管理
- `bmgr_query_mld_info/tid_to_link_info/multi_link_traffic_ie` — MLD信息查询
- `bmgr_mld_reconfig_ie_op` — 重配置IE操作
- `bmgr_mld_query_netdev_by_link` — 按链路查询netdev
- `bmgr_mld_conn_req/conn_act/disconn_op` — MLD连接管理
- `bmgr_mld_add_sta_profile/remove_sta_profile/sync_ml_probe_rsp_per_sta_profile` — STA Profile管理
- `bmgr_mld_ba_*` — BA系列操作
- `bmgr_mld_forward_action_to_link/breakdown_action_frame/aggregate_action_frame` — TWT动作帧管理
- `bmgr_mld_twt_wait_ack_inform` — TWT ACK等待通知
- `bmgr_mld_mwds_cap_sync` — MWDS同步
- `bmgr_mld_critical_update_trigger/op_lock` — 关键更新
- `bmgr_mld_eml_op_update` — EML操作更新
- `bmgr_mld_bss_linkup/linkdown` — BSS链路状态
- `bmgr_mld_bmc_sn_qry` — BMC序列号查询
- `bmgr_mld_tx_link_recomm` — 发送链路推荐
- `bmgr_mld_reconfig_peer_mld` — 重配置peer MLD

**外部模块调用**:
- `NdisMoveMemory()` / `NdisZeroMemory()` / `NdisEqualMemory()` — NDIS内存操作
- `os_alloc_mem()` / `os_free_mem()` — 内存分配
- `MlmeAllocateMemory()` / `MlmeFreeMemory()` — MLME内存
- `RtmpOsGetNetDevWdev()` / `RTMP_OS_NETDEV_GET_WDEV()` — netdev→wdev
- `RtmpOsGetNetDevName()` / `RtmpOsGetNetIfIndex()` — netdev信息
- `RTMPInitTimer()` / `RTMPSetTimer()` / `RTMPCancelTimer()` — 定时器
- `mutex_lock()` / `mutex_unlock()` — 互斥锁
- `wmode_2_str()` — phymode转字符串
- `MTWF_DBG()` / `MTWF_PRINT()` — 日志输出
- `hex_dump_with_cat_and_lvl()` — hex dump
- `build_multi_link_ie()` / `build_multi_bssid_ie()` / `build_rnr_ie()` 等— IE构建函数（外部模块）
- `parse_multi_link_ie()` / `parse_tid_to_link_map_ie()` — IE解析函数
- `MacTableLookup2()` — MAC表查找
- `AsicGetTsfDiffTime()` — TSF差异时间获取

---

## 核心差异总结

| 维度 | `cmm_rdm_mt.c` | `bss_mngr.c` |
|------|----------------|--------------|
| **主题** | DFS雷达检测（5G频谱监管合规） | BSS/MLD管理（Wi-Fi 7 MLO） |
| **行数** | 9488 | 7373 |
| **函数数** | ~140+ | ~110+ |
| **static占比** | ~10% | ~55% |
| **条件编译密度** | 极高（30+宏，层叠嵌套） | 中等（主要受DOT11_EHT_BE控制） |
| **核心状态机** | DFS状态机（`DfsStateMachineInit`） | MLD关系管理（创建/加入/离开/销毁） |
| **外部接口** | `EXPORT_SYMBOL` ± proc处理函数 | `struct bss_mngr_ops bmgr_ops` 操作表 |
| **全局变量** | `g_radar_info[]`, 3个回调函数指针 | `bss_mngr` 全局实例 |
| **调试入口** | 大量proc函数 (`Set_*_Proc`, `Show_*_Proc`) | `bss_mngr_con_info_show()` |
| **复杂度** | 单文件密集算法（通道选择、NOP管理、DFS状态转换） | 面向对象风格结构（entry/mld/sta三层模型+操作表） |
| **空/简单函数** | ~10个（多为赋值/检查） | ~10个（多为bitmap操作/简单查询） |
