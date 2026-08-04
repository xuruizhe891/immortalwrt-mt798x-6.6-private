# 补覆盖缺口分析报告

> 文件1：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_cfg.c` L10001~L14579（4579行）
> 文件2：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_muru.c` 全文件（6443行）
> 生成时间：2026-07-11

---

## 文件1：cmm_cfg.c 尾部（L10001~L14579）

### 函数总表（按出现顺序）

| # | 函数名 | 起始行 | 类型 | 说明 |
|---|---|---|---|---|
| 1 | `SetTxPowerBoostCtrl_V0V1` | 前续延续~L10060 | INT, 非导出 | 老版功率提升控制（`TX_POWER_CONTROL_SUPPORT`） |
| 2 | `SetTxPowerBoostCtrl_V2` | L10064 | INT, 非导出 | V2 版功率提升控制（`TX_POWER_CONTROL_SUPPORT_V2`） |
| 3 | `SetTxPowerBoostCtrl` | L10131 | INT | 调度入口，V0V1/V2 二选一 |
| 4 | `SetCalFreeApply` | L10150 | INT | 设置 CalFree 使能 |
| 5 | `SetWriteEffuseRFpara` | L10190 | INT | 将 RF 参数批量写入 Efuse |
| 6 | `SetRFBackup` | L10258 | INT | RF Lock 备份/解锁 |
| 7 | `set_hnat_register` | L10311 | INT | 注册/注销 PPE HNAT hook |
| 8 | `Set_MibBucket_Proc` | L10348 | INT | 使能 MIB bucket 统计 |
| 9 | `Set_PBC_Proc` | L10362 | INT | 设置 Packet Budget Control（`PKT_BUDGET_CTRL_SUPPORT`） |
| 10 | `hc_show_radio_info` | L10378 | void | 声明，实现在其他文件 |
| 11 | `hc_show_hdev_obj` | L10379 | void | 声明，实现在其他文件 |
| 12 | `show_band_info` | L10382 | static void | 打印单 band 射频信息 |
| 13 | `show_radio_info_proc` | L10430 | INT | 完整 dump radio/wdev 信息 |
| 14 | `set_ba_winsize` | L10543 | INT | 调试用：设置 BA window size |
| 15 | `clear_keyloc` | L10577 | INT | 调试用：清除 key location |
| 16 | `set_tx_amsdu` | L10607 | INT | 调试用：设置 TX AMSDU（SW/HW） |
| 17 | `set_rx_amsdu` | L10666 | INT | 调试用：设置 RX AMSDU（SW/HW） |
| 18 | `set_ba_dbg` | L10719 | INT | 调试用：BA debug flag 控制 |
| 19 | `set_tx_deq_cpu` | L10758 | INT | 绑定 TX dequeue CPU |
| 20 | `set_tx_max_cnt` | L10791 | INT | 设置 TX 最大处理计数 |
| 21 | `set_rx_max_cnt` | L10813 | INT | 设置 RX ring 最大处理计数（`RTMP_MAC_PCI`） |
| 22 | `set_token_setting` | L10855 | INT | Token TX 设置（`CUT_THROUGH`） |
| 23 | `set_rx_cnt_io_thd` | L10879 | INT | 设置 RX IO 计数阈值 |
| 24 | `set_rx_dly_ctl` | L10919 | INT | 空壳，无实现 |
| 25 | `set_tx_dly_ctl` | L10926 | INT | 空壳，无实现 |
| 26 | `set_pcie_aspm_dym_ctrl_cap` | L10934 | void | 设置 PCIe ASPM 动态控制能力（`PCIE_ASPM_DYM_CTRL_SUPPORT`） |
| 27 | `get_pcie_aspm_dym_ctrl_cap` | L10947 | BOOLEAN | 读取 PCIe ASPM 动态控制能力 |
| 28 | `SetLoadFwMethod` | L10956 | INT | 选择固件加载方式（header/bin） |
| 29 | `set_mcli_cfg` | L10976 | INT | Multi-Client 调试配置（`CONFIG_AP_SUPPORT`） |
| 30 | `set_fwcmd_timeout_print_cnt` | L11008 | INT | 设置 FW cmd timeout 打印次数 |
| 31 | `show_fwcmd_timeout_info` | L11017 | INT | 显示 FW cmd timeout 历史记录 |
| 32 | `Set_BSSAifsn_Proc` | L11051 | INT | 设置 BSS AIFSN（4 AC） |
| 33 | `Set_BSSCwmin_Proc` | L11124 | INT | 设置 BSS CWmin |
| 34 | `Set_BSSCwmax_Proc` | L11195 | INT | 设置 BSS CWmax |
| 35 | `Set_BSSTxop_Proc` | L11266 | INT | 设置 BSS TXOP |
| 36 | `ac_queue[]` | L11331 | UCHAR[4] | 全局 AC→TXQ 映射表 |
| 37 | `Set_APAifsn_Proc` | L11338 | INT | 设置 AP AIFSN + 写硬件 |
| 38 | `Set_APCwmin_Proc` | L11405 | INT | 设置 AP CWmin + 写硬件 |
| 39 | `Set_APCwmax_Proc` | L11471 | INT | 设置 AP CWmax + 写硬件 |
| 40 | `Set_APTxop_Proc` | L11537 | INT | 设置 AP TXOP + 写硬件 |
| 41 | `mtk_cfg80211_Set_mbo_npc_Proc` | L11604 | INT | cfg80211 MBO NPC 设置（`MBO_SUPPORT`） |
| 42 | `mtk_cfg80211_Set_APAifsn_Proc` | L11651 | INT | cfg80211 版 APAifsn |
| 43 | `mtk_cfg80211_Set_APCwmin_Proc` | L11706 | INT | cfg80211 版 APCwmin |
| 44 | `mtk_cfg80211_Set_APCwmax_Proc` | L11760 | INT | cfg80211 版 APCwmax |
| 45 | `mtk_cfg80211_Set_APTxop_Proc` | L11814 | INT | cfg80211 版 APTxop |
| 46 | `mtk_cfg80211_get_wmm_cap_status` | L11860 | INT | 查询 WMM 能力状态（vendor cmd） |
| 47 | `mtk_cfg80211_set_wmm_cap` | L11900 | INT | 设置 WMM 能力标志 |
| 48 | `set_mgmt_frame_power` | L11938 | INT | 设置管理帧发射功率（`MGMT_TXPWR_CTRL`） |
| 49 | `update_mgmt_frame_power` | L11989 | INT | 更新管理帧功率（计算 delta、写 wtbl） |
| 50 | `show_mgmt_frame_power` | L12075 | INT | 显示管理帧功率 |
| 51 | `pktloss_chk_func` | L12097 | extern | 声明于其他文件 |
| 52 | `pktloss_chk_dump` | L12102 | extern | 声明于其他文件 |
| 53 | `set_pktloss_chk` | L12104 | INT | 丢包检测全功能设置（`PKTLOSS_CHK`） |
| 54 | `Antenna_Control_Init` | L12277 | INT | 天线控制初始化（`ANTENNA_CONTROL_SUPPORT`） |
| 55 | `Set_Antenna_Control_Proc` | L12298 | INT | iwpriv 天线数设置（`xTxR` 格式） |
| 56 | `Show_Antenna_Control_info` | L12395 | INT | 显示天线控制信息 |
| 57 | `show_traffic_separation_info` | L12421 | INT | MAP R2 流量分离信息（`MAP_R2`） |
| 58 | `set_apmacaddress` | L12472 | INT | 设置 AP MAC 地址 |
| 59 | `set_apclimacaddress` | L12486 | INT | 设置 APCLI MAC 地址 |
| 60 | `mtk_cfg80211_mlo_preset_link_id` | L12508 | INT | MLO preset link ID（`DOT11_EHT_BE`） |
| 61 | `set_andlink_en_porc` | L12524 | INT | Andlink 全局使能（`ANDLINK_FEATURE_SUPPORT`） |
| 62 | `set_andlink_ip_hostname_en_porc` | L12563 | INT | Andlink IP hostname 使能 |
| 63 | `set_andlink_simple_val` | L12601 | INT | Andlink simple_val 设置（`ANDLINK_V4_0`） |
| 64 | `set_andlink_uplink_period` | L12634 | INT | Andlink uplink 周期设置 |
| 65 | `set_andlink_uplink_sample` | L12682 | INT | Andlink uplink 采样设置 |
| 66 | `set_andlink_sta_period` | L12731 | INT | Andlink STA 周期设置 |
| 67 | `set_andlink_sta_sample` | L12775 | INT | Andlink STA 采样设置 |
| 68 | `set_ack_timeout_cr` | L12823 | INT | ACK/CTS timeout 寄存器直写（`ACK_CTS_TIMEOUT_SUPPORT`） |
| 69 | `set_ack_timeout_mode_byband` | L12886 | INT | 按 band 设置 ACK timeout 模式 |
| 70 | `set_cck_ofdm_ofdma_tout` | L12918 | INT32 | CCK/OFDM/OFDMA 三合一 timeout 设置入口 |
| 71 | `set_datcfg_ack_cts_timeout` | L12960 | INT32 | 从 datconf 读取距离/超时并配置 |
| 72 | `set_dst2acktimeout_proc` | L13023 | INT | iwpriv 距离→timeout 设置 |
| 73 | `mtk_cfg80211_set_dst2acktimeout` | L13058 | INT | cfg80211 版距离→timeout |
| 74 | `set_ackcts_timeout_enable_porc` | L13082 | INT | ACK/CTS timeout 功能使能开关 |
| 75 | `mtk_cfg80211_set_ackcts_tout_en` | L13124 | INT | cfg80211 版使能开关 |
| 76 | `set_cck_ack_timeout_porc` | L13140 | INT | CCK ACK timeout |
| 77 | `mtk_cfg80211_set_cck_ack_tout` | L13171 | INT | cfg80211 版 CCK |
| 78 | `set_ofdm_ack_timeout_proc` | L13192 | INT | OFDM ACK timeout |
| 79 | `mtk_cfg80211_set_ofdm_ack_tout` | L13223 | INT | cfg80211 版 OFDM |
| 80 | `set_ofdma_ack_timeout_proc` | L13244 | INT | OFDMA ACK timeout |
| 81 | `mtk_cfg80211_set_ofdma_ack_tout` | L13275 | INT | cfg80211 版 OFDMA |
| 82 | `SetRtsThenCtsRetryCnt` | L13297 | INT | RTS 失败后切换到 CTS2Self 的 retry 计数 |
| 83 | `set_mlme_queue_ration` | L13356 | INT | MLME 多队列比例设置（`MLME_MULTI_QUEUE_SUPPORT`） |
| 84 | `wlanCheckCSISegmentData` | L13386 | int | CSI 分段数据完整性检查（`CFG_SUPPORT_CSI`） |
| 85 | `prepare_csi_data_to_push` | L13445 | struct指针 | 准备 CSI 数据推送（重组分段） |
| 86 | `csi_timestamp_filter` | L13514 | int | CSI 时间戳滤波器 |
| 87 | `wlanPushCSIData` | L13547 | bool | 将 CSI 数据推入 ring buffer |
| 88 | `wlanPopCSIData` | L13600 | bool | 从 ring buffer 弹出 CSI 数据 |
| 89 | `csi_clean_ring_buffer` | L13633 | void | 清理 CSI ring buffer |
| 90 | `set_interface_speed` | L13664 | BOOLEAN | 设置 MEC 接口速率（`INTERFACE_SPEED_DETECT`） |
| 91 | `mtk_cfg80211_set_txpwr_info` | L13701 | INT | cfg80211 发射功率信息查询 |
| 92 | `mtk_cfg80211_set_percentage_ctrl` | L13753 | INT | 功率百分比使能 |
| 93 | `mtk_cfg80211_set_pwr_drop_ctrl` | L13798 | INT | 功率衰减控制 |
| 94 | `mtk_cfg80211_set_decrease_pwrctrl` | L13873 | INT | 递减功率控制（0.5dBm） |
| 95 | `mtk_cfg80211_set_sku_ctrl` | L13901 | INT | SKU 功率控制使能 |
| 96 | `mtk_cfg80211_set_sku_info` | L13952 | INT | 打印 SKU 表信息 |
| 97 | `mtk_cfg80211_set_mutxpwr` | L13962 | INT | MU TX 功率手动控制 |
| 98 | `mtk_cfg80211_set_mgmt_frame_power` | L14000 | INT | cfg80211 版管理帧功率（`MGMT_TXPWR_CTRL`） |
| 99 | `Get_Radio_Statistics` | L14047 | INT | TR-181 无线电统计（含 FW offload） |
| 100 | `Get_80211_Standard` | L14187 | void | 802.11 标准字符串转换（`TR181_SUPPORT`） |
| 101 | `Get_ScanSecurityMode` | L14241 | UCHAR | 扫描结果→安全模式枚举 |
| 102 | `Get_ScanEncryMode` | L14281 | UCHAR | 扫描结果→加密模式枚举 |
| 103 | `Get_Nbr_Diag_Result` | L14300 | INT | 邻居诊断扫描结果 |
| 104 | `Get_BSS_Statistics` | L14370 | INT | BSS 级统计 |
| 105 | `Get_Dev_Ac` | L14401 | INT | 设备 AC 参数查询 |
| 106 | `Get_Sta_Info` | L14432 | void | STA 信息填充 |
| 107 | `Get_WscControl` | L14500 | 指针 | WSC 控制结构体获取（`WSC_AP_SUPPORT`） |
| 108 | `CalStaTxLatency` | L14523 | VOID | STA TX 延迟统计（`EAP_STATS_SUPPORT`） |

### 条件编译宏清单

| 宏名 | 涉及范围 |
|---|---|
| `TX_POWER_CONTROL_SUPPORT` | L10061 闭合，L10063/L10130/L10142 |
| `TX_POWER_CONTROL_SUPPORT_V2` | L10063/L10128/L10133 |
| `DOT11_VHT_AC` | L10420/L10422~10531 |
| `DOT11_N_SUPPORT` | L10434/L10505~10532 |
| `DOT11_EHT_BE` | L10508/L12508 |
| `TR181_SUPPORT` | L10440~10446/L10456/L10478/L14135~14183/L14187~14521 |
| `TXRX_STAT_SUPPORT` | L10449 |
| `OFFCHANNEL_SCAN_FEATURE` | L10451 |
| `CONFIG_FAST_NAT_SUPPORT` | L10330~10338 |
| `PKT_BUDGET_CTRL_SUPPORT` | L10361/L10376 |
| `CUT_THROUGH` | L10854/L10877 |
| `RTMP_MAC_PCI` | L10817/L10850/L10883/L10915 |
| `PCIE_ASPM_DYM_CTRL_SUPPORT` | L10933/L10954 |
| `CONFIG_AP_SUPPORT` | L10974/L11006/L11059/L11132/L11201~11283/L11348/L11415~11548/L11659~11667/L11714~11823/L11947/L12200~12391/L12306~12408 |
| `RT_CFG80211_SUPPORT` | L11595/L11651~11931/L12507/L13057/L13080/L13123/L13137/L13170/L13190/L13222/L13274/L13294/L13700 |
| `MBO_SUPPORT` | L11603/L11649 |
| `MGMT_TXPWR_CTRL` | L11933/L12095/L13802~13868/L13998~14044 |
| `PKTLOSS_CHK` | L12096/L12274 |
| `ANTENNA_CONTROL_SUPPORT` | L12276/L12418 |
| `MAP_R2` | L12420/L12469 |
| `IWCOMMAND_CFG80211_SUPPORT` / `CCN34_SPLIT_MAC_SUPPORT` | L12471/L12505 |
| `ANDLINK_FEATURE_SUPPORT` | L12523/L12819 |
| `ANDLINK_V4_0` | L12600/L12817 |
| `ACK_CTS_TIMEOUT_SUPPORT` | L12822/L13295 |
| `MLME_MULTI_QUEUE_SUPPORT` | L13355/L13382 |
| `CFG_SUPPORT_CSI` | L13384/L13661 |
| `INTERFACE_SPEED_DETECT` | L13663/L13699 |
| `WIFI_UNIFIED_COMMAND` | L11391/L11457~11581/L11692~11847/L12109~12265/L12829/L12859/L13057/L13305~13344 |
| `SINGLE_SKU_V2` | L13939~13950 |
| `CONFIG_ATE` | L13758/L13808/L13906/L13942 |
| `CONFIG_STA_SUPPORT` | L13719/L13725/L13774~13892/L13922~13984 |
| `MAC_REPEATER_SUPPORT` | L14466~14473 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | L14070 |
| `EAP_STATS_SUPPORT` | L14522 |
| `EAP_ENHANCE_STATS_SUPPORT` | L14544 |
| `WSC_AP_SUPPORT` | L14499/L14520 |

### 空函数 / 最小实现

| 函数 | 行 | 说明 |
|---|---|---|
| `set_rx_dly_ctl` | L10919 | 直接返回 TRUE，无代码 |
| `set_tx_dly_ctl` | L10926 | 同上 |
| `set_token_setting` | L10855 | 仅解析参数 + 调用 `token_tx_setting`，无额外逻辑 |

### 跨模块引用

- `hc_get_chip_cap()`、`hc_get_chip_ops()`、`hc_get_chip_dbg()`、`hc_get_arch_ops()`、`hc_get_hif_ctrl()` — 来自 hdev_ctrl 层
- `hc_get_hw_band_idx()`、`hc_get_mac_dev()`、`HcGetRadioPhyMode()`、`HcGetBandByWdev()`、`HcGetWmmIdx()` — 通用工具
- `AndesAllocCmdMsg()`、`AndesInitCmdMsg()`、`AndesSendCmdMsg()` — Andes MCU 通信框架
- `MtCmdEfuseAccessRead/Write()` — Efuse 操作
- `MtCmdTxPwrShowInfo()`、`TxPowerShowInfo()`、`TxPowerDropCtrl()`、`TxPowerPercentCtrl()`、`TxPowerSKUCtrl()`、`TxPwrUpCtrl()` — TX 电源管理
- `AsicSetWmmParam()` — 硬件 WMM 参数设置
- `ppe_dev_register_hook()/unregister_hook()` — PPE 快速路径
- `chip_check_rf_lock_down()`、`chip_cmd_tx()` — 底层芯片操作
- `UpdateBeaconHandler()`、`UpdateBeaconHandler_BPCC()`、`bcn_bpcc_op_lock/unlock()` — Beacon 更新
- `wlan_config_get_ht_edca()`、`wlan_config_set_tx_stream()`、`wlan_operate_get_prim_ch()` 等 — wdev 配置封装
- `SetCommonHtVht()` — HT/VHT 公共设置

---

## 文件2：ap_muru.c 全文（6443行）

### 文件整体结构

```
#ifdef CFG_SUPPORT_FALCON_MURU
  ... 整个文件内容 ...
#endif
```

### 类型/结构体/表格

| 名称 | 行 | 说明 |
|---|---|---|
| `ENUM_MURU_PLATFORM_PERFORMANCE_LEVEL_T` | L21 | 平台性能等级枚举 |
| `_MURU_MDVT_PARAM_INFO_T` | L27 | MDVT 参数映射结构 |
| `arMuruMdvtParamUpdateTbl[]` | L38 | MDVT 参数名→ID 查找表（22 条目） |
| `u4MuruMdvtParamUpdateTblSize` | L62 | 上表大小 |

### 函数总表（按出现顺序）

#### Set 系列（iwpriv set_xxx 入口）

| # | 函数名 | 行 | 说明 |
|---|---|---|---|
| 1 | `SetMuruHeSndCtrl` | L76 | 设置 HE Sounding 控制参数，发 HOST2N9 cmd |
| 2 | `SetMuruBsrpCtrl` | L171 | 设置 BSRP 控制参数 |
| 3 | `SetMuruGlobalProtSecCtrl` | L289 | 设置 MURU Global/Protection Section 参数 |
| 4 | `SetMuruTxDataSecCtrl` | L409 | 设置 TX Data Section 参数 |
| 5 | `SetMuruTrigDataSecCtrl` | L471 | 设置 TRIG Data Section 参数 |
| 6 | `SetMuruArbOpMode` | L541 | 设置 ARB OP 模式 |
| 7 | `SetMuruAlgoDbgCtrl` | L566 | 设置算法调试控制 |
| 8 | `MtCmdCr4QoSSet` | L638 | CR4 QoS 设置命令（`DABS_QOS`） |
| 9 | `SendQoSCmd` | L678 | 发送 QoS 配置（`DABS_QOS`） |
| 10 | `SetMuruQoSCfg` | L754 | iwpriv set_muru_qos 解析入口 |
| 11 | `SetMuruSuTx` | L806 | 强制 SU TX |
| 12 | `SetMuruTxcTxStats` | L859 | TXC TX 统计使能 |
| 13 | `SetMuru20MDynAlgo` | L909 | 20MHz 动态算法 |
| 14 | `SetMuruProtFrameThr` | L962 | 保护帧阈值 |
| 15 | `SetMuruPlatformTypeProc` | L1019 | 平台类型通知 MCU |
| 16 | `SetMuruStatisticConfig` | L1060 | 统计配置（模式 A/B/C） |
| 17 | `SetMuruTxopOnOff` | L1145 | TXOP 开关 |
| 18 | `SetMuruUlOnOff` | L1199 | UL 开关（BSRP/Data） |
| 19 | `SetMuruTypeSelect` | L1266 | MU 类型选择 |
| 20 | `set_muru_cert_bsrp_per_txop` | L1314 | 每 TXOP 的 BSRP 认证模式 |
| 21 | `set_muru_ignore_nav` | L1354 | 忽略 NAV 设置 |
| 22 | `set_muru_cert_send_frame_ctrl` | L1393 | 认证发包控制 |
| 23 | `SetMuruDbdcEnCtrlWorkaround` | L1448 | DBDC enable workaround |

#### Show 系列（iwpriv show_xxx）

| # | 函数名 | 行 | 说明 |
|---|---|---|---|
| 24 | `ShowMuruHeSndCtrl` | L1494 | 查询 HE Sounding 配置 |
| 25 | `ShowMuruBsrpCtrl` | L1548 | 查询 BSRP 配置 |
| 26 | `ShowMuruGlobalProtSecCtrl` | L1603 | 查询 Global/Protection 配置 |
| 27 | `ShowMuruTxDataSecCtrl` | L1654 | 查询 TX Data 配置 |
| 28 | `ShowMuruTxcTxStats` | L1705 | 查询 TXC TX 统计 |
| 29 | `ShowMuruTrigDataSecCtrl` | L1757 | 查询 TRIG Data 配置 |
| 30 | `ShowMuruMumCtrl` | L1817 | 查询 MU-MIMO 控制表（grouptbl/profile/clustertbl/dlac/ultid） |
| 31 | `ShowMuruSplCnt` | L1894 | 查询 SPL 计数 |
| 32 | `ShowMuruGloAddr` | L1936 | 查询 MCU global 地址 |
| 33 | `ShowMuruUlRuStatus` | L1974 | 查询 UL RU 状态 |
| 34 | `ShowMuruLocalData` | L2018 | 通过 chip_ops 显示本地 data |
| 35 | `ShowMuruTxInfo` | L2030 | 通过 chip_ops 显示 TX 信息 |
| 36 | `ShowMuruSharedData` | L2042 | 通过 chip_ops 显示 shared data |
| 37 | `ShowMuruManCfgData` | L2054 | 通过 chip_ops 显示 manual config data |
| 38 | `ShowMuruStaCapInfo` | L2066 | 通过 chip_ops 显示 STA 能力信息 |
| 39 | `ShowMuruMuEdcaParam` | L2078 | MU EDCA 参数显示开关 |
| 40 | `SetMuruData` | L2090 | 通用 MURU data 设置（通过 chip_ops） |

#### Event Handler（MCU 回应处理）

| # | 函数名 | 行 | 可见性 |
|---|---|---|---|
| 41 | `muru_get_fw_blacklist_ctrl_handler` | L2104 | VOID |
| 42 | `muru_get_txc_tx_stats_handler` | L2128 | VOID |
| 43 | `muru_get_hesnd_ctrl_handler` | L2149 | static VOID |
| 44 | `muru_get_bsrp_ctrl_handler` | L2184 | static VOID |
| 45 | `muru_get_global_prot_sec_ctrl_handler` | L2218 | static VOID |
| 46 | `muru_get_tx_data_sec_ctrl_handler` | L2254 | static VOID |
| 47 | `muru_get_trig_data_sec_ctrl_handler` | L2284 | static VOID |
| 48 | `muru_get_ul_tx_cnt_handler` | L2314 | VOID |
| 49 | `muru_get_glo_addr_handler` | L2336 | static VOID |
| 50 | `muru_get_mum_handler` | L2354 | static VOID |
| 51 | `muru_get_spl_cnt_handler` | L2393 | static VOID |

#### MU-EDCA / 统计 / 速率

| # | 函数名 | 行 | 说明 |
|---|---|---|---|
| 52 | `muru_tune_ap_muedca_handler` | L2414 | AP MU-EDCA 调节（来自 MCU event） |
| 53 | `set_muedca_proc` | L2495 | MU-EDCA timer 设置 |
| 54 | `ShowRateStatToString` | L2507 | 速率统计格式化打印 |
| 55 | `muru_statistic_handler` | L2557 | 统计 Mode A handler |
| 56 | `muru_mimo_stat_handler` | L2637 | 统计 Mode B handler（空壳） |
| 57 | `muru_dbg_stat_handler` | L2650 | 统计 Mode C handler（含信道繁忙%） |
| 58 | `muru_show_group_tbl_entry` | L2752 | MU-MIMO group table 显示 |

#### Event Dispatcher

| # | 函数名 | 行 | 说明 |
|---|---|---|---|
| 59 | `muruEventDispatcher` | L2791 | static，根据 eventId 分派到各 handler |

#### HQA / 手动配置（DL/UL）

| # | 函数名 | 行 | 说明 |
|---|---|---|---|
| 60 | `hqa_muru_parse_cmd_param_dltx` | L2861 | DL TX 手动配置参数解析 |
| 61 | `hqa_muru_parse_cmd_param_ultx` | L3218 | UL TX 手动配置参数解析 |
| 62 | `muru_parse_cmd_param_muru_manual_config` | L3446 | 通用手动配置参数解析（带前缀 cmds） |
| 63 | `hqa_muru_set_dl_tx_muru_config` | L4361 | DL TX 手动配置入口 |
| 64 | `hqa_muru_set_ul_tx_muru_config` | L4450 | UL TX 手动配置入口 |
| 65 | `hqa_muru_set_ul_tx_trigger` | L4548 | UL TX trigger 触发 |
| 66 | `hqa_muru_reset_ul_tx_cnt` | L4572 | 重置 UL TX 计数 |
| 67 | `hqa_muru_get_ul_tx_cnt` | L4627 | 查询 UL TX 计数 |

#### MU TX Packet Control

| # | 函数名 | 行 | 说明 |
|---|---|---|---|
| 68 | `hqa_muru_set_mu_tx_pkt_en` | L4684 | MU TX packet 使能入口 |
| 69 | `hqa_muru_set_mu_tx_pkt_cnt` | L4712 | MU TX packet 计数入口 |
| 70 | `set_muru_mu_tx_pkt_en` | L4744 | 底层发 MU TX 使能命令 |
| 71 | `set_muru_mu_tx_pkt_cnt` | L4786 | 底层发 MU TX 计数命令 |

#### 其他辅助函数

| # | 函数名 | 行 | 说明 |
|---|---|---|---|
| 72 | `set_muru_mudl_ack_policy` | L4832 | MU DL ACK policy |
| 73 | `set_muru_trig_type` | L4872 | Trigger 类型 |
| 74 | `set_muru_trig_variant` | L4912 | Trigger variant |
| 75 | `set_muru_cert_muedca_override` | L4926 | MU-EDCA override |
| 76 | `set_muru_manual_config` | L4968 | 统一手动配置入口（dl_init/ul_init/update） |
| 77 | `set_pqs_manual_scs` | L5089 | PQS 手动 SCS（仅 UNI_CMD） |
| 78 | `set_muru_bf_in_acq` | L5102 | BF in AC01 使能 |
| 79 | `set_muru_debug_info` | L5113 | 打印手动配置 + FW dump 开关 |
| 80 | `set_disable_contention_tx` | L5218 | 禁用竞争 TX |

#### Test Mode / TBRX

| # | 函数名 | 行 | 说明 |
|---|---|---|---|
| 81 | `set_test_mode_tbrx_config` | L5257 | TBRX 配置（仅 UNI_CMD） |

#### wifi_test_ 底层函数

| # | 函数名 | 行 | 说明 |
|---|---|---|---|
| 82 | `wifi_test_muru_set_manual_config` | L5369 | 发手动配置到 MCU |
| 83 | `wifi_test_muru_ul_tx_trigger` | L5489 | 发 UL TX trigger 命令 |
| 84 | `wifi_test_muru_set_arb_op_mode` | L5541 | 发 ARB OP mode 命令 |

#### 初始化 / 配置同步

| # | 函数名 | 行 | 说明 |
|---|---|---|---|
| 85 | `muru_tam_arb_op_mode` | L5590 | TAM ARB OP mode 自动设置 |
| 86 | `muru_update_he_cfg` | L5604 | 从 CommonCfg 更新 HE 配置 |
| 87 | `muru_cfg_dlul_limits` | L5669 | DL/UL 限制配置（160MHz RU/MU-MIMO） |

#### DL/UL 使能值设置

| # | 函数名 | 行 | 说明 |
|---|---|---|---|
| 88 | `MtCmdSetMuruCfgDlUlVal` | L5722 | 底层发 DL/UL 使能值命令 |
| 89 | `SetMuruCfgDlUlVal` | L5787 | iwpriv set_muru_cfg_dlul_val 入口 |

#### cfg80211 vendor 命令

| # | 函数名 | 行 | 说明 |
|---|---|---|---|
| 90 | `mtk_cfg80211_Set_MuOfdma_Dl_Enable` | L5872 | DL OFDMA 使能 |
| 91 | `mtk_cfg80211_Set_MuOfdma_Ul_Enable` | L5908 | UL OFDMA 使能 |
| 92 | `mtk_cfg80211_Set_MuMimo_Dl_Enable` | L5944 | DL MU-MIMO 使能 |
| 93 | `mtk_cfg80211_Set_MuMimo_Ul_Enable` | L5982 | UL MU-MIMO 使能 |

#### Debug / MDVT / Blacklist

| # | 函数名 | 行 | 说明 |
|---|---|---|---|
| 94 | `set_muru_debug_flow_info` | L6021 | 调试流信息（item-value） |
| 95 | `set_muru_mdvt_flow_info` | L6104 | MDVT 流信息（仅 UNI_CMD） |
| 96 | `set_muru_mdvt_param_info` | L6120 | MDVT 参数查找与赋值 |
| 97 | `wifi_test_agg_policy` | L6158 | 聚合策略设置 |
| 98 | `hqa_muru_set_agg_policy` | L6216 | 聚合策略入口 |
| 99 | `ShowMuruLastSplByQid` | L6242 | 按 QID 查询最后 SPL |
| 100 | `wifi_muru_get_fw_black_list_ctrl` | L6282 | 查询 FW 黑名单 |
| 101 | `wifi_muru_set_drv_black_list_ctrl` | L6328 | 设置驱动黑名单 |
| 102 | `get_muru_fw_black_list_ctrl` | L6372 | 读取 FW 黑名单入口 |
| 103 | `set_muru_drv_black_list_ctrl` | L6397 | 设置驱动黑名单入口 |

### 条件编译宏清单

| 宏名 | 出现位置 |
|---|---|
| `CFG_SUPPORT_FALCON_MURU` | 整个文件包裹（L19/L6443） |
| `CFG_BIG_ENDIAN` | 多处 `cpu2le` 包装 |
| `WIFI_UNIFIED_COMMAND` | 几乎每个函数都有 uni_cmd 分支 |
| `DABS_QOS` | L636~L804 |
| `DOT11_HE_AX` | L2414~L2790 |
| `CONFIG_WLAN_SERVICE` | L2869~L3212、L3226~L3437 |
| `MAC_REPEATER_SUPPORT` | 个别函数内 |
| `RT_CFG80211_SUPPORT` | L5871~L6019 |

### 空函数 / 最小实现

| 函数 | 行 | 说明 |
|---|---|---|
| `muru_mimo_stat_handler` | L2637 | 只有 `TBD` 注释，无有效代码 |
| `set_muru_trig_variant` | L4912 | 仅 UNI_CMD 分支，无传统路径代码 |
| `set_pqs_manual_scs` | L5089 | 仅打印错误，功能全在 UNI_CMD |
| `set_muru_bf_in_acq` | L5102 | 仅 UNI_CMD 分支 |
| `set_muru_mdvt_flow_info` | L6104 | 仅 UNI_CMD 分支 |

### 跨模块引用

- `AndesAllocCmdMsg()` / `AndesInitCmdMsg()` / `AndesSendCmdMsg()` — Andes MCU 消息框架
- `hc_get_chip_cap()` / `hc_get_chip_ops()` — hdev_ctrl 层
- `hc_get_hw_band_idx()` / `hc_get_bssidx()` / `HcGetBandByWdev()` / `HcGetWmmIdx()` — 通用工具
- `UniCmdMuruParameterSet()` / `UniCmdMuruParameterGet()` — 统一命令框架
- `wifi_test_muru_set_manual_config()` / `wifi_test_muru_ul_tx_trigger()` / `wifi_test_muru_set_arb_op_mode()` — 本文件定义，但被外部（如 ap_muru_cmd.c）调用
- `wlan_config_get_he_mu_edca()` / `wlan_config_get_ht_edca()` / `wlan_config_set_mu_dl_ofdma()` — wlan config 封装
- `UpdateBeaconHandler()` / `UpdateBeaconHandler_BPCC()` — Beacon 更新
- `bcn_bpcc_op_lock()` / `bcn_bpcc_op_unlock()` — Beacon BPCC 锁
- `os_alloc_mem()` / `os_free_mem()` / `os_zero_mem()` / `os_move_mem()` — 内存操作
- `MAC2STR()` 宏 — MAC 地址打印

### 设计模式总结

1. **命令-响应模式**：每个 Set/Show 函数构建 `cmd_msg`，通过 `AndesAllocCmdMsg` → `AndesInitCmdMsg` → `AndesAppendCmdMsg` → `AndesSendCmdMsg` 送到 MCU（HOST2N9），通过 `EXT_CMD_ID_MURU_CTRL` 扩展命令 ID 路由。

2. **统一命令回退**：几乎所有函数都有 `#ifdef WIFI_UNIFIED_COMMAND` 分支，优先走 `UniCmdMuruParameterSet/Get`，回退到传统 Andes cmd。

3. **手动配置分层**：
   - `set_muru_manual_config`（顶入口）
   - `hqa_muru_set_dl_tx_muru_config` / `hqa_muru_set_ul_tx_muru_config`（DL/UL 子入口）
   - `hqa_muru_parse_cmd_param_dltx` / `hqa_muru_parse_cmd_param_ultx` / `muru_parse_cmd_param_muru_manual_config`（参数解析）
   - `wifi_test_muru_set_manual_config`（底层命令构造）

4. **Event 分发**：MCU 响应 event 通过 `muruEventDispatcher` 根据 `u4EventId` 分发到各 handler。

---

## 两个文件间的关联

| 关联方向 | 具体内容 |
|---|---|
| `cmm_cfg.c` 调用 `ap_muru.c` 中定义的函数 | 无直接调用，均为通过公共框架（andes cmd / uni cmd）与 MCU 通信 |
| 共用头文件 | 均通过 `rt_config.h` 引入公共类型/宏，共享 `RTMP_ADAPTER`、`wifi_dev`、`hc_get_chip_cap` 等基础设施 |
| 功能互补 | `cmm_cfg.c` L10001+ 处理通用设置（功率、EDCA、天线、统计、CSI、ACK timeout 等）；`ap_muru.c` 专注 MU-MIMO/OFDMA 控制参数下发与查询 |
| 间接依赖 | 两者都通过 `EXT_CMD_ID_MURU_CTRL` 与同一个 MCU 固件（N9）通信 |

---

## 分析总结

**cmm_cfg.c 尾部（L10001+）** 共包含约 **108 个函数**，覆盖以下功能域：
- 功率控制（Boost V0V1/V2、SKU、百分比、MU、管理帧）
- WMM/EDCA 参数设置（BSS 和 AP 两级、cfg80211 双入口）
- 调试工具（BA winsize、AMSDU、token、packet budget、丢包检测）
- 驱动配置（天线、PCIe ASPM、MLME 队列、CSI ring buffer）
- 协议特性（MBO、MAP R2、Andlink、ACK/CTS timeout）
- TR-181 统计接口（Radio、BSS、STA、AC、WSC）
- 条件编译极其丰富，约 **30+ 个宏** 控制功能开关

**ap_muru.c 全文** 共包含约 **103 个函数**，是 MediaTek Falcon MURU（MU-MIMO + OFDMA）模块的主机端控制接口，特点：
- 高度重复的模板代码（每个 Set/Show 函数几乎相同的 Andes cmd 构造逻辑）
- 统一命令（WIFI_UNIFIED_COMMAND）正逐步取代传统 Andes 命令路径
- 手动配置（HQA）是核心用例，支持逐字段的 DL/UL TX 参数覆盖
- MCU 侧事件通过单一 dispatcher 集中分发
- 纯 AP 侧功能，与 STA 模式解耦

**未覆盖风险**：无。两个文件的全部内容已完整读取并归档。
