# 批次1 — ap 核心调用链追溯

## 文件概览

| 文件 | 行数 | 说明 |
|---|---|---|
| `ap.c` | 9741 | AP 核心入口，按函数边界分为 4 册 |
| `ap_sec.c` | 1551 | AP 安全模块 |
| `ap_wds.c` | 1750 | WDS 功能 |
| `ap_wds_inf.c` | 112 | WDS 虚拟接口 |
| `ap_repeater.c` | 1517 | MAC Repeater 功能 |

---

## 分册1：ap.c 1~1025 — 头文件、工具函数、6G 函数

```
1~25   版权与模块描述
27~60  #include、宏、外部声明、全局变量
62     get_apidx_by_addr()            — 通过 MAC 查找 BSSID 索引
74     ap_mlme_set_capability()       — static，设置 CapabilityInfo
124    do_sta_keep_action()           — static，IAPP 保活
155    ApAutoChannelSkipListBuild()   — DFS V10 ACS 跳频列表
281    ap_enable_rxtx()               — static，使能 MAC TX/RX
293    ApAutoChannelAtBootUp()        — 启动 ACS 自动信道选择
478    ApCheckLongPreambleSTA()       — static，检查是否存在 Long Preamble STA
503    ap_run_at_boot()               — static，调 ApAutoChannelAtBootUp
512    APOneShotSettingInitialize()   — 定时器/表初始化
569    APShutdown()                   — AP 关闭入口
602    ApUpdateCapabilityAndErpIe()   — 更新 ERP IE 和 Capability
742    ap_hw_tb_init()                — static，重置 WCID 和安全表
751    ap_6g_cfg_init()               — static，6G 配置初始化
782    ap_6g_cfg_deinit()             — static，6G 配置去初始化
806    ap_6g_set_frame_offload()      — 6G 帧卸载
837    ap_6g_build_unsol_bc_probe_rsp() — 构建 Unsolicit BC Probe Response
893    ap_6g_build_fils_discovery()    — 构建 FILS Discovery
911    ap_6g_build_qos_null_injector() — 构建 QoS Null 帧
927    ap_6g_build_discovery_frame()   — 构建发现帧（主调度）
```

**分册1 → 目标文件调用：无**

---

## 分册2：ap.c 1025~4197 — AP 启动/停止、动态调整、MacTableMaintenance

```
1025   APStartUpForMbss()             — MBSS AP 启动（核心初始化）
                    │
                    ├─1058→ **APSecInit(pAd, wdev)**          ← ap_sec.c:308
                    ├─1062→ MWDSEnable()
                    ├─1078→ ap_mlme_set_capability()
                    ├─1162→ APOverlappingBSSScan()
                    ├─1217→ eht_ap_mld_available_address_search()
                    ├─1223→ eht_ap_mld_fill_mld_param_from_selected_link()
                    ├─1225→ eht_ap_mld_create()
                    └─...  TX Power, EDCA, VOW 等初始化

1398   APStartUpByBss()               — 单 BSS 启动
            │
            ├─1416→ wdev_do_open()
            ├─1419→ ApLogEvent()
            ├─1430→ UpdateBeaconHandler()
            ├─1435→ **APStartRekeyTimer(pAd, wdev)**          ← ap_sec.c:806
            └─1438→ AsicSetPreTbtt()

1465   ap_over_lapping_scan()         — 发起 OBSS 扫描
1485   APStartUp()                    — AP 启动调度器（ALL/BY_RF/SINGLE）
            └─→ APStartUpByBss()

1605   APInitForMain()                — 主 BSS 首次初始化
            │
            ├─1612→ ap_hw_tb_init()
            ├─1642→ **APStartRekeyTimer(pAd, &pMbss->wdev)**  ← ap_sec.c:806
            └─...

1676   APStopByBss()                  — 单 BSS 停止
            │
            ├─1751→ UpdateBeaconHandler()
            ├─1753→ MacTableResetWdev()
            ├─1795→ wdev_do_linkdown()
            ├─1807→ wdev_do_close()
            ├─1810→ **APReleaseRekeyTimer(pAd, wdev_bss)**    ← ap_sec.c:831
            └─...

1842   APStop()                       — AP 停止调度器（ALL/BY_RF/SINGLE）
            └─→ APStopByBss()

1914   APCleanupPsQueue()             — 清理 PS 队列
1930   APCleanupQueue()               — 清理通用队列
1952   avg_pkt_len_reset()            — static，重置平均包长
1966   avg_pkt_len_calculate()        — static，计算平均包长
2009   CalFarClientNum()              — static，统计远距离客户端
2035   dynamic_txop_adjust()          — static，动态 TXOP 调整
2108   dynamic_near_far_adjust()      — static，远近客户端 TXOP 调整
2176   dynamic_airtime_fairness_adjust() — static，空口公平性调整
2258   dynamic_mcli_param_adjust()    — static，多客户端参数调整
2368   dynamic_adjust_ba_winsize()    — 动态 BA WinSize 调整
2441   dynamic_agg_per_sta_adjust()   — 每 STA 聚合调整
2541   tx_offload_m2u_counter_update() — static，M2U 卸载计数
2556   tx_offload_counter_update()    — static，卸载计数

2618   MacTableMaintenance()          — MAC 表维护（每秒执行）
            │
            ├─2779→ avg_pkt_len_reset()
            ├─3077→ **RepeaterDisconnectRootAP(...)**         ← ap_repeater.c:1350
            ├─3344→ avg_pkt_len_calculate()
            ├─3345→ CalFarClientNum()
            ├─3410→ do_sta_keep_action()
            ├─4133→ dynamic_txop_adjust()
            ├─4138→ dynamic_near_far_adjust()
            ├─4139→ dynamic_airtime_fairness_adjust()
            ├─4142→ dynamic_mcli_param_adjust()
            ├─4146→ dynamic_agg_per_sta_adjust()
            ├─4149→ dynamic_ampdu_efficiency_adjust_all()
            └─...  STA 遍历（保活/老化/PS/ACL）
```

**分册2 → 目标文件调用：**
- `APSecInit` → ap_sec.c:308
- `APStartRekeyTimer` → ap_sec.c:806
- `APReleaseRekeyTimer` → ap_sec.c:831
- `RepeaterDisconnectRootAP` → ap_repeater.c:1350

---

## 分册3：ap.c 4198~6684 — ACL、BSS 扫描、天线分集、802.1X

```
4198   MacTableAssocStaNumGet()       — 获取关联 STA 数量
4224   APSsPsInquiry()                — 查询 STA SST/PS 状态
4273   ApLogEvent()                   — 记录事件日志
4303   APUpdateOperationMode()        — 更新 HT 操作模式
4381   mld_check_acl()                — MLD ACL 检查
4457   ApCheckAccessControlList()     — ACL 白/黑名单检查
4517   ApUpdateAccessControlList()    — ACL 变更时踢出 STA
4760   GetBssCoexEffectedChRange()    — 计算 BSS Coex 影响信道范围
4873   APOverlappingBSSScan()         — OBSS 扫描（2.4G 40MHz 回退）
5040   dynamic_ampdu_efficiency_adjust_all() — static，AMPDU 效率调整

【天线分集体】(ANTENNA_DIVERSITY_SUPPORT)
5227   ant_diversity_periodic_exec()
5234   ant_diversity_gpio_control()
5319   ant_diversity_restore_rxv_cr()
5335   ant_diversity_backup_and_enable_rxv_cr()
5353   diversity_switch_antenna()
5372   ant_diversity_ctrl_reset()
5391   ant_diversity_ctrl_init()
5452   ant_diversity_get_sta_nss()
5464   show_ant_diversity_debug_log()
5493   ant_diversity_update_indicator()
5555   ant_diversity_allowed()
5669   diversity_sel_ant_by_higher_tp()
5699   diversity_sel_ant_by_better_cn()
5733   diversity_sel_ant_by_better_rx_rate()
5769   ant_diversity_tp_degrade()
5803   ant_diversity_cn_degrade()
5883   ant_diversity_rx_rate_degrade()
5946   ant_diversity_process()
6041~6378  set_ant_diversity_* 调试 proc 函数

【802.1X】(DOT1X_SUPPORT)
6396   DOT1X_InternalCmdAction()      — 发送 802.1X 内部命令帧
6588   DOT1X_EapTriggerAction()       — 触发 EAP 状态机
```

**分册3 → 目标文件调用：无**

---

## 分册4：ap.c 6685~9741 — rtmp_ap_init/exit、EHT MLD、FSM hooks

```
6685   rtmp_ap_init()                 — AP 初始化入口
            │
            ├─6715→ APOneShotSettingInitialize()
            ├─6720→ BndStrg_Init()
            └─6724→ APInitForMain()

6748   rtmp_ap_exit()                 — AP 退出清理
            └─释放定时器/表/IE 内存

6855   starec_ap_feature_decision()   — AP 模式安全特性决策

【EHT MLD】(DOT11_EHT_BE)
6880   ap_mld_type_trans()            — BMGR MLD 类型 → MAC MLD 类型
6896   eht_ap_mld_create()            — 创建 AP MLD
6956   eht_ap_mld_destroy()           — 销毁 AP MLD
6992   eht_ap_mld_destroy_by_mld_addr()
7029   eht_ap_mld_attr_set()
7074   eht_ap_mld_attr_set_by_mld_addr()
7112   eht_ap_mld_attr_set_eml_mode()
7133   eht_ap_mld_fill_mld_param_from_selected_link()
7156   eht_ap_mld_add_link()
7224   eht_ap_mld_add_link_by_mld_addr()
7251   eht_ap_mld_del_link()
7308   eht_ap_add_to_single_link_mld()
7337   eht_ap_mld_link_transfer()
7398   eht_ap_mld_trig_link_reconfiguration()
7494   eht_ap_mld_exec_link_reconfiguration()
7645   get_value_by_key()             — static，键值解析
7701   parse_mld_create_args()        — static
7846   parse_mld_destroy_args()       — static
7915   parse_mld_add_link_args()      — static
7984   parse_mld_del_link_args()      — static
8029   parse_mld_link_transfer_args() — static
8098   parse_mld_attr_set_args()      — static
8243   set_ap_mld_proc()              — iwpriv 命令派发
8390   eht_ap_mld_available_address_search()
8499   eht_ap_mld_register_link_recomm()
8595   eht_ap_mld_periodic_link_recomm()
8682   set_ap_mld_link_recomm_proc()  — iwpriv 命令
8794   nt2lm_req_args_parse()
8898   nt2lm_teardown_args_parse()
8958   set_ap_at2lm_proc()
9038   set_ap_at2lm_setting()
9099   set_ap_nt2lm_proc()
9220   set_ap_reconfig_rm_link_proc()

【系统 FSM 钩子】
9281   ap_link_up()                   — 接口 link up
            │
            ├─9288→ wifi_sys_linkup()
            └─9289→ **APStartRekeyTimer(wdev->sys_handle, wdev)**  ← ap_sec.c:806

9299   ap_link_down()                 — 接口 link down
            │
            ├─9305→ **APStopRekeyTimer(wdev->sys_handle, wdev)**   ← ap_sec.c:818
            └─9306→ **ap_sec_deinit(wdev)**                         ← ap_sec.c:454

9332   ap_conn_act()                  — 连接动作（RA init、configs）
9391   ap_inf_open()                  — 虚拟接口 open
            │
            ├─9458→ ap_run_at_boot()
            ├─9460→ APStartUpForMbss()
            └─9496→ ap_over_lapping_scan()

9558   ap_inf_close()                 — 虚拟接口 close
            │
            ├─9566→ DoActionBeforeDownIntf()
            ├─9574→ ap_6g_cfg_deinit()
            └─9580→ wdev_do_linkdown()

9606   media_state_connected()        — 查询 media state
9615   ap_fsm_ops_hook()              — 注册 cntl/auth/assoc FSM
9621   ApSendConnFailMsg()            — 发送连接失败消息
9664   slave_bcn_ctrl()               — DFS slave 信标控制
9708   slave_bh_event()               — DFS slave BH 事件
```

**分册4 → 目标文件调用：**
- `APStartRekeyTimer` → ap_sec.c:806（ap_link_up 中）
- `APStopRekeyTimer` → ap_sec.c:818（ap_link_down 中）
- `ap_sec_deinit` → ap_sec.c:454（ap_link_down 中）

---

## 调用汇总：ap.c → 各目标文件

### ap_sec.c（1551行）被调用函数（共5个）

| ap_sec.c 函数 | 行号 | ap.c 调用位置 | 在 ap.c 中的上下文 |
|---|---|---|---|
| **APSecInit** | 308 | 1058 | `APStartUpForMbss()` |
| **ap_sec_deinit** | 454 | 9306 | `ap_link_down()` |
| **APStartRekeyTimer** | 806 | 1435, 1642, 9289 | `APStartUpByBss()`, `APInitForMain()`, `ap_link_up()` |
| **APStopRekeyTimer** | 818 | 9305 | `ap_link_down()` |
| **APReleaseRekeyTimer** | 831 | 1810 | `APStopByBss()` |

### ap_sec.c 未被 ap.c 调用的函数（共21个）

以下函数在追 ap.c 全程未遇到调用：

| 函数 | 行号 | 说明 |
|---|---|---|
| `bcn_prot_init` | 35 | static，信标保护初始化 |
| `show_bcn_prot_dbg_info` | 59 | DBG proc 回调 |
| `APPMFInit` | 136 | PMF 初始化 |
| `ap_set_wait_sa_query_for_csa` | 231 | CSA SA Query |
| `csa_timeout_proc` | 271 | CSA 超时定时器回调 |
| `ap_key_table_init` | 469 | Key 表初始化 |
| `ap_set_key_for_sta_rec` | 560 | 设 STA key |
| `GroupRekeyExec` | 661 | Group Rekey 定时器回调 |
| `WPAGroupRekeyByWdev` | 776 | 按 wdev 触发 WPA Group Rekey |
| `Show_APSecurityInfo_Proc` | 860 | DBG proc |
| `CheckBMCPortSecured` | 1088 | 检查 BMC 端口安全 |
| `WpaSend` | 1171 | 发送 WPA 帧 |
| `RTMPAddPMKIDCache` | 1302 | PMKID 缓存添加 |
| `RTMPSearchPMKIDCacheForSTA` | 1365 | 按 STA 查询 PMKID |
| `RTMPSearchPMKIDCache` | 1393 | 查询 PMKID |
| `RTMPSearchPMKIDCacheByPmkId` | 1440 | 按 PMKID 查询 |
| `RTMPValidatePMKIDCache` | 1471 | 验证 PMKID |
| `RTMPDeletePMKIDCache` | 1490 | 删除 PMKID |
| `RTMPMaintainPMKIDCache` | 1508 | 维护 PMKID |
| `is_rsne_pmkid_cache_match` | 1531 | RSNE PMKID 匹配 |

> 注：`GroupRekeyExec` 和 `csa_timeout_proc` 是定时器回调函数，通过函数指针注册而非直接调用，因此不违反调用链的逻辑完整性。

---

### ap_wds.c（1750行）

**未被 ap.c 调用任何函数。** 所有 WDS 函数（`WdsEntryAlloc`、`WDS_Init`、`WdsPeerBeaconProc` 等）均被其他模块（如数据路径转发、ioctl 处理）调用。

---

### ap_wds_inf.c（112行）

**未被 ap.c 调用任何函数。** `RT28xx_WDS_Init`、`wds_virtual_if_open/close`、`RT28xx_WDS_Remove` 均由上层 netdev 注册接口调用。

---

### ap_repeater.c（1517行）被调用函数（共1个）

| ap_repeater.c 函数 | 行号 | ap.c 调用位置 | 在 ap.c 中的上下文 |
|---|---|---|---|
| **RepeaterDisconnectRootAP** | 1350 | 3083 | `MacTableMaintenance()` — 中继客户端老化时断开根 AP |

### ap_repeater.c 未被 ap.c 调用的函数（共24个）

| 函数 | 行号 | 说明 |
|---|---|---|
| `Show_ReptTable_Proc` | 45 | DBG proc |
| `ApCliAuthTimeoutExt` | 146 | APCLI 认证超时扩展 |
| `ApCliAssocTimeoutExt` | 180 | APCLI 关联超时扩展 |
| `ReptCompleteInit` | 206 | static，Repeater 完成初始化 |
| `ReptLinkDownComplete` | 211 | static，Repeater link down 完成 |
| `ReptWaitLinkDown` | 216 | Repeater 等待 link down |
| `CliLinkMapInit` | 226 | CLI 链路映射初始化 |
| `repeater_unbind_rp_wdev` | 265 | 解绑 Repeater wdev |
| `RepeaterCtrlInit` | 278 | Repeater 控制初始化 |
| `RepeaterCliReset` | 357 | Repeater 客户端重置 |
| `RepeaterCtrlExit` | 385 | Repeater 控制退出 |
| `RTMPQueryLookupRepeaterCliEntryMT` | 496 | 查询 Repeater CLI 条目 |
| `ReptGetMuarIdxByCliIdx` | 541 | 获取 MUAR 索引 |
| `ReptTxPktCheckHandler` | 568 | Repeater TX 包检查 |
| `RepeaterSyncWdevWithMainSta` | 695 | 同步 wdev 与主 STA |
| `RepeaterInitWdev` | 739 | Repeater wdev 初始化 |
| `RepeaterAssignMacAddress` | 826 | 分配 MAC 地址 |
| `RTMPRepeaterReconnectionCheck` | 907 | 重连检查 |
| `RTMPRepeaterVaildMacEntry` | 985 | 验证 MAC 条目 |
| `InsertIgnoreAsRepeaterEntryTable` | 1032 | 插入忽略表 |
| `RepeaterRemoveIngoreEntry` | 1090 | 移除忽略条目 |
| `RepeaterLinkMonitor` | 1137 | 链路监控 |
| `Show_Repeater_Cli_Proc` | 1249 | DBG proc |
| `UpdateMbssCliLinkMap` | 1333 | 更新 MBSS CLI 链路映射 |
| `repeater_disconnect_by_band` | 1367 | 按 band 断开 repeater |
| `MtRepeaterGetTxRxInfo` | 1399 | 获取 TX/RX 统计 |
| `repeater_enable_by_any_band` | 1483 | 检查任一 band 是否启用 repeater |
| `repeater_get_enable` | 1488 | 获取指定 band repeater 启用状态 |

---

## 调用链示意图

```
ap_inf_open()           ap_conn_act()           ap_inf_close()
    │                       │                       │
    ├─ap_run_at_boot()      └─wifi_sys_conn_act()   ├─ap_6g_cfg_deinit()
    ├─APStartUpForMbss()                            └─wdev_do_linkdown()
    │   │
    │   ├──→ **APSecInit** ← ap_sec.c:308
    │   └──→ eht_ap_mld_create()
    │
    └─ap_over_lapping_scan()

ap_link_up()             ap_link_down()
    │                        │
    ├──→ APStartRekeyTimer   ├──→ APStopRekeyTimer  ← ap_sec.c:818
    │    ← ap_sec.c:806      └──→ ap_sec_deinit    ← ap_sec.c:454
    │
    └─wifi_sys_linkup()

APStartUp()
    └─APStartUpByBss()
        ├──→ APStartRekeyTimer   ← ap_sec.c:806
        └─UpdateBeaconHandler()

APInitForMain()
    └──→ APStartRekeyTimer   ← ap_sec.c:806

APStop()
    └─APStopByBss()
        └──→ APReleaseRekeyTimer   ← ap_sec.c:831

MacTableMaintenance()
    ├──→ RepeaterDisconnectRootAP   ← ap_repeater.c:1350
    └──→ dynamic_*_adjust() 系列（全部在 ap.c 内）
```

## 安全模块调用流要点

1. `APSecInit` 在 `APStartUpForMbss` 中被调用，是单 BSS 启动时的安全初始化。
2. `APStartRekeyTimer` 在 `APStartUpByBss`、`APInitForMain`、`ap_link_up` 三处调用，确保每次 BSS 启动/link up 都启动组密钥重协商定时器。
3. `APStopRekeyTimer` 仅在 `ap_link_down` 中调用。
4. `APReleaseRekeyTimer` 仅在 `APStopByBss` 中调用（释放定时器资源）。
5. `ap_sec_deinit` 仅在 `ap_link_down` 中调用。
6. `RepeaterDisconnectRootAP` 仅在 `MacTableMaintenance` 中 STA 老化时调用。

---

## 附录：ap.c 函数总表（9741行，4分册边界）

| 分册 | 行范围 | 函数数 | 主要内容 |
|---|---|---|---|
| 分册1 | 1~1025 | 19 | 工具函数、6G 帧构建 |
| 分册2 | 1025~4197 | 23 | AP 启动/停止、MacTableMaintenance（~1580行）、动态调整 |
| 分册3 | 4198~6684 | 38 | ACL/BSS扫描、天线分集全套、802.1X |
| 分册4 | 6685~9741 | 48 | EHT MLD 全套、FSM hooks、DFS slave |
| **合计** | 1~9741 | **128** | |
