# 全链追溯报告：rt_channel.c × afc.c

> 追溯日期：2026-07-11  
> 文件路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/`  
> 文件大小：rt_channel.c = 4309 行，afc.c = 4275 行  
> 说明：MediaTek SDK Wi-Fi 7（mt_wifi）驱动核心信道管理 + AFC（自动频率控制）模块。

---

## 一、整体架构定位

```
┌─────────────────────────────────────────────────────────┐
│                 用户态 (iwpriv / nl80211)                │
├─────────────────────────────────────────────────────────┤
│  cfg80211 vendor cmd / ioctl                            │
├─────────────────────────────────────────────────────────┤
│  rt_channel.c ───── 信道表 + 国家/区域 + 信道列表构建       │
│  afc.c ──────────── 6G AFC 功率管理 + 状态机 + Daemon 通信 │
│        ↑  共用头文件：rt_config.h / ap.h / cfg80211.h    │
│        ↓                                                 │
│  有源码：??f — HAL/FW 接口 (rtmp_set_channel,           │
│             hc_*, wlan_operate_*, MtPwrLimitTblChProc)   │
└─────────────────────────────────────────────────────────┘
```

---

## 二、rt_channel.c 调用链全景

### 2.1 数据表（静态数据）~L1-2310

| 区段 | 行号 | 内容 | 大小 |
|------|------|------|------|
| `CH_HZ_ID_MAP` | 11-96 | 信道→频率(KHz)映射表 | 2.4G CH1-14 + 5G CH 36-216 |
| 2.4G 区域描述 | 98-168 | `Country_Region0~33_ChDesc_2GHZ` | 11 组 |
| 5G 区域描述 | 172-384 | `Country_Region0~27_ChDesc_5GHZ` | 28 组 |
| 6G 区域描述 | 388-445 | `Country_Region0~7_ChDesc_6GHZ` | 8 组 |
| 全球CH_DESP表 | 512-2013 | 199 个国家/地区 × `CH_DESP` | AL→ZW + EU/NA/WO |
| `ChRegion[]` | 2015-2201 | ISO代码→描述符指针+监管域(CE/FCC/CHN/JAP) | ~183 条 |
| `allCountry[]` | 2204-2309 | 国家编号→ISO→5G/6G/2.4G区域映射 | ~100 条 |

### 2.2 函数调用链（内核态）

```
BuildChannelListEx(pAd, wdev)
 └─ GetChRegion(CountryCode)          // L2311：查 ChRegion[] 表，默认回退 WO
 └─ CreateChList(pAd, pChRegion, Geography, wdev)   // L2511
     └─ CeateChListByRf(RFIC_24GHZ/5GHZ)            // L2442
         ├─ ChBandCheck(rfic, &ChType)               // L2334：RF→频段类型
         └─ FillChList(pAd, pChDesp, offset, ...)    // L2353
             ├─ N_ChannelGroupCheck()                // L2749：HT40/VHT80/160能力检查
             ├─ vht40/80/160_channel_group()
             └─ CFG80211OS_ChanInfoInit()            // L2424：cfg80211 注册

BuildBeaconChList(pAd, wdev, pBuf, pBufLen)          // L2561
 ├─ GetChRegion()
 ├─ ChBandCheck()
 ├─ get_reg_class_list_for_6g()                      // 6G Beacon reg_class
 └─ MakeOutgoingFrame()                              // 组装 Beacon 帧

Set_CountryString_Proc(pAd, arg)                     // L3176
 ├─ allCountry[] 查表
 └─ 设置 pAd->CommonCfg.CountryCode / CountryRegion

Set_CountryCode_Proc(pAd, arg)                       // L3275
 └─ NdisMoveMemory(CountryCode)

Set_CountryRegion_Proc(pAd, arg)                     // L3314
 └─ RT_CfgSetCountryRegion() → BuildChannelList()

GetCuntryMaxTxPwr(pAd, PhyMode, wdev, ht_bw)         // L2908
 ├─ ChList 查信道 → MaxTxPwr
 └─ SINGLE_SKU：FCC BandedgeDelta / CE AntGain 衰减

mtk_cfg80211_vndr_cmd_set_country_code/region/string // L3571-3835
 └─ cfg80211 vendor 适配层 → 调上层 Set_Country*_Proc

mtk_cfg80211_vndr_cmd_set_channel_attributes         // L4183
 ├─ update_ht_extchan_cfg()                          // L3436
 ├─ update_bw_config()                               // L3950
 ├─ apply_chan_change()                              // L3845
 │   ├─ rtmp_set_channel(pAd, wdev, chan)            // ← 有源码
 │   └─ TakeChannelOpCharge / ReleaseChannelOpCharge
 ├─ apply_bw_cfg()                                   // L4053
 │   ├─ SetCommonHtVht()
 │   └─ UpdateBeaconHandler_BPCC()
 └─ apply_ht_coex_cfg()                              // L4135

辅助函数：
 ├─ RTMP_MapChannelID2KHZ() / RTMP_MapKHZ2ChannelID() // L2967-3000
 ├─ ChannelFreqToGroup()                             // L3002：频率→分组索引
 ├─ MTSetChGrp()                                     // L3041：信道组设置
 ├─ MTChGrpChannelChk()                              // L3149
 ├─ ht_ext_cha_adjust()                              // L2843：HT40扩展信道调整
 └─ init_ch_chg_info()                               // L4302
```

### 2.3 有源码（rt_channel.c → 有源码）

| 调用点 | 函数/接口 | 所在模块推测 |
|--------|----------|-------------|
| FillChList | `CFG80211OS_ChanInfoInit` | cfg80211 适配层 |
| L2424 | | |
| CeateChListByRf | `CFG80211OS_UpdateRegRuleByRegionIdx` | cfg80211 适配层 |
| L2489-2500 | | |
| apply_chan_change | `rtmp_set_channel` | 核心 SET_CHANNEL HAL |
| L3900/3914/3920 | | |
| apply_chan_change | `TakeChannelOpCharge / ReleaseChannelOpCharge` | 并发控制 |
| apply_bw_cfg | `SetCommonHtVht` | 公共 HT/VHT 配置 |
| L3491 | | |
| apply_bw_cfg | `UpdateBeaconHandler_BPCC` | Beacon 更新 |
| apply_bw_cfg | `phy_freq_get_cfg / operate_loader_phy` | PHY 频率配置 |
| apply_bw_cfg | `ap_send_broadcast_deauth` | AP 管理 |
| apply_ht_extchan_cfg | `SetCommonHtVht` | HT/VHT 配置 |
| MTSetChGrp | `hc_get_channel_ctrl` | HDEV 控制层 |
| N_ChannelGroupCheck | `vht40/80/160_channel_group` | VHT 信道分组 |

---

## 三、afc.c 调用链全景

### 3.1 宏/枚举/全局变量 ~L1-237

| 符号 | 行号 | 说明 |
|------|------|------|
| `CONFIG_6G_AFC_SUPPORT` | 24 | 整个文件的条件编译开关 |
| `AFC_PWR_LIMIT_TBL_PATH` | 32 | 功率表文件路径 `/etc/wireless/mediatek/AFCPwrLimitTbl.dat` |
| 6G UNII-5/6/7 信道计数 | 46-64 | 各 BW 的信道数（20/40/80/160/320MHz） |
| `enum AFC_BW` | 181 | BW20→BW320 + BW_NUM |
| `enum AFC_SET_PARAM_REF` | 190 | 10 种设置参数类型（复位/EIRP/PSD/Expiry/Response/信道切换/功率表/FW/TX使能/禁用/Lock） |
| `max_afc_chan_idx[][]` | 214 | UNII×BW → 最大信道索引表 |
| `g_afc_channel_pwr[][]` | 224 | 16 列 × 59 行功率限制表 |
| `_afc_daemon_lock` | 236 | Daemon 互斥锁 |

### 3.2 功率表计算函数族 ~L252-1158

```
afc_get_num20MHz_in_bw(bw)                             // L252
afc_get_eirp_val_per_bw(pAd, subband, afc_bw, &eirp)   // L287
afc_table_get_offset_params(subband, bw, ...)           // L320：查 RowOffset/PsdMax/BwOffset
afc_table_get_ru_txpwr_offset(ColIndex)                 // L400：RU 功率偏移

afc_fill_void_params(pAd)                               // L469
 ├─ AFC_SPEC_OP_CLASS_ONLY:  填 PSD=MAX (46)
 ├─ AFC_SPEC_FREQ_ONLY:      填 EIRP=MAX (72)
 ├─ AFC_SPEC_OP_CLASS_THEN_FREQ: PSD↔EIRP 互补填充
 └─ 级联填充 20→40→80→160→320MHz EIRP

afc_check_params_valid_channels(pAd)                    // L673：检查是否有有效信道

afc_table_update_non_afc_channels(pAd)                  // L760：标记非AFC信道(20/40/80/160/320MHz)

afc_table_update_bw20_txpwr_with_psd(pAd)               // L856：PSD→BW20 功率表
afc_table_update_txpwr_with_psd(pAd)                    // L906：PSD→40/80/160/320 功率表
afc_table_check_min_txpwr(start, bw, uniband)           // L929：取最小功率
afc_table_assign_txpwr_by_index(pAd, start, bw, txpwr)  // L952：赋值功率
afc_table_update_txpwr_with_eirp(pAd)                   // L966：EIRP 功率更新
afc_table_update_ru_txpwr(pAd)                          // L1003：RU 功率偏移更新
afc_table_update_unallowed_afc_channels(pAd)            // L1053：不允许信道标记

===> 主流程：
afc_table_update_tx_pwr_limits(pAd)                     // L1116
 Step 1: afc_table_update_non_afc_channels()
 Step 4: afc_table_update_txpwr_with_psd()
 Step 5: afc_table_update_txpwr_with_eirp()
 Step 6: afc_table_update_ru_txpwr()
 Step 7: afc_table_update_unallowed_afc_channels()

afc_update_pwr_limit_table(pAd)                         // L1160：写 AFCPwrLimitTbl.dat 文件
```

### 3.3 AFC 参数设置（ioctl 入口）~L1247-1648

```
afc_cmd_set_eirp_from_index(pAd, unii, bw, idx1, idx2, value)   // L1247
afc_cmd_set_psd_from_index(pAd, unii, idx1, idx2, value)        // L1333

afc_cmd_set_afc_params(pAd, arg)                                 // L1369 ← ioctl 入口
 ├─ 安全检查：IS_AFC_ENABLED / WMODE_CAP_6G
 ├─ _afc_daemon_lock 互斥
 ├─ AFC_RESET_AFC_PARAMS:    复位
 ├─ AFC_SET_EIRP_PARAM:      设 EIRP
 ├─ AFC_SET_PSD_PARAM:       设 PSD
 ├─ AFC_SET_EXPIRY_PARAM:     设过期时间
 ├─ AFC_SET_RESP_PARAM:      设响应码
 ├─ AFC_UPD_CHANNEL_PARAMS:  信道切换参数
 ├─ AFC_CFG_PWR_LMT_TBL:    配置功率表
 ├─ AFC_UPD_FW_TX_PWR:      更新 FW 发射功率
 ├─ AFC_SET_TX_ENABLE:       使能/禁止 TX
 ├─ AFC_SET_AFC_DISABLE:     禁用 AFC
 └─ AFC_SET_LOCK:            Lock/Unlock daemon
```

### 3.4 Daemon 通信 / nl80211 接口 ~L1650-3000

```
afc_show_afc_params(pAd)                               // L1650：打印 AFC 参数
afc_cmd_show_afc_params(pAd, arg)                      // L1732：ioctl 入口
afc_cmd_show_skip_channel(pAd, arg)                    // L1762：打印跳信道列表

afc_save_switch_channel_params(...)                     // L1800：保存6G信道切换参数
afc_set_beacon_bw(pAd, arg)                            // L1837：设 Beacon BW
set_afc_event(pAd, arg)                                // L1873：触发 AFC_INQ/STOP_EVENT
set_afc_device_type(pAd, arg)                          // L1904：设设备类型
set_afc_spectrum_type(pAd, arg)                        // L1926：设频谱类型
set_afc_freq_range(pAd, arg)                           // L1935：设频率范围
set_afc_op_class131~137(pAd, arg)                      // L1971-2191：OP Class 设置

afc_get_psd(strPsd)                                    // L2193：PSD 值解析(含小数)
afc_get_6g_wdev(pAd)                                   // L2224：找6G wdev
afc_update_psd(pAd, lowFreq, highFreq, psd)            // L2237：按频率更新 PSD
afc_update_eirp(pAd, opclass, channelNum, eirp)        // L2294：按 opclass 更新 EIRP

afc_update_params_from_response(pAd, buf, len)          // L2382：AFC Daemon 响应解析
 ├─ TLV 解析：FREQ_INFO / CHANNELS_ALLOWED / OPER_CLASS / CHANNEL_LIST / EXPIRY_TIME / RESPONSE
 └─ afc_update_psd / afc_update_eirp

nl80211_afc_daemon_response(pAd, afc_data, len)         // L2519 ← daemon 响应入口
 ├─ afc_get_6g_wdev()
 ├─ _afc_daemon_lock 检查
 ├─ afc_update_params_from_response()
 ├─ afc_check_params_valid_channels()
 ├─ afc_fill_void_params()
 ├─ afc_show_afc_params()
 ├─ afc_update_pwr_limit_table()
 ├─ afc_update_auto_channel_skip_list()
 ├─ afc_use_acs_switch_channel() / afc_switch_channel()
 ├─ afc_enable_tx()
 └─ SetSKUCtrl / SetBfBackoffCtrl

afc_fill_channel_info(pAd, OpClass, PhyMode, ...)       // L2609：OP Class 131-137 信道列表填充
afc_set_op_class(pAd, ifIndex, ...)                     // L2800：设全局 OP Class
afc_set_freq_range(pAd, ifIndex, ...)                   // L2886：设频率范围
nl80211_afc_daemon_channel_info(pAd, wiphy)             // L2917 ← daemon 查询入口
 └─ afc_initiate_request_to_daemon()
```

### 3.5 信道切换 / 功率落地 ~L3001-3600

```
afc_get_channel_index(channel)                          // L2991：信道→行索引
afc_pwr_calculation(pAd, paramIdx, channelIdx, ...)     // L3005 ← SKU 功率计算入口
 ├─ afc_get_pwr_value(paramIdx, rowIdx, TblType)        // L3031
 │    SKU:     HE26→EHT996X4 → 映射 BW/RU 类型 → g_afc_channel_pwr 查值
 │    BACKOFF: OFDM/RU26→996X4 → 映射 + BF_enable + power_offset 偏移
 └─ afc_get_min_pwr(i1PwrVal, i1AfcPwr)                // L3647

afc_update_auto_channel_skip_list(pAd)                  // L3187：更新跳信道列表
afc_default_channel_available(pAd)                      // L3231：检查默认信道
afc_get_cen_ch(RowIndex, bw)                            // L3258：RowIndex→中心信道
afc_get_ext_ch(pAd, ifIndex)                            // L3274：获取扩展信道
afc_check_req_condition(pAd)                            // L3304：检查 US/CA+FCC+SP 条件
afc_check_bw_availabilty(bw)                            // L3324：某 BW 可用性
afc_get_available_bw(pAd, &vht_bw, &ht_bw, &eht_bw)    // L3337：带宽降级查找
afc_check_valid_channel_by_bw(pAd, Channel, bw)         // L3387：按 BW 检查信道有效性
afc_update_channel_params_by_bw(pAd, bw, ifIndex)       // L3449：按 BW 更新信道参数
afc_update_oper_channel_params(pAd, ifIndex)            // L3478：更新操作信道→wdev
afc_update_bw(pAd, ifIndex)                             // L3514：带宽更新主入口
 ├─ afc_update_oper_channel_params()
 ├─ hc_radio_query_by_wdev()
 ├─ ap_update_rf_ch_for_mbss()
 ├─ UpdatedRaBfInfoBwByWdev()
 └─ SetCommonHtVht()

afc_update_channel_params(pAd, ifIndex)                 // L3555 ← 信道参数更新主入口
 ├─ afc_default_channel_available() → afc_update_bw()
 └─ for(u1Bw 降级) → afc_update_channel_params_by_bw() → afc_update_bw()

afc_use_acs_switch_channel(pAd, ifIndex)                // L3602：ACS 信道切换
afc_switch_channel(pAd, ifIndex)                        // L3626：AFC 信道切换入口
 └─ afc_update_channel_params()
```

### 3.6 状态机 / 初始化 / 辅助 ~L3601-4275

```
afc_initiate_request_to_daemon(pAd, wdev)               // L3655：启动 AFC 请求定时器
afc_beacon_init_handler(pAd, wdev)                      // L3668：Beacon 初始化（HOLD 阻止）
afc_check_tx_enable(pAd, wdev)                          // L3681：TX 使能检查
afc_update_txpwr_envelope_params(...)                    // L3696：TX 功率包络更新
afc_bcn_check(pAd)                                      // L3757：Beacon 检查
is_afc_in_run_state / is_afc_stop                       // L3771-3782
afc_send_daemon_stop_event(pAd, wdev)                   // L3783：向 daemon 发停止事件
afc_free_spectrum()                                     // L3799：释放频谱资源
afc_send_inquiry_event_timer(pAd)                       // L3807：查询定时器（1-2秒超时）
afc_check_pre_cond(pAd, wdev)                           // L3845：启动前置条件检查
 ├─ US/CA + FCC + Standard Power → HOLD
 └─ 否则 → DISABLE

afc_disconnect_all_sta(pAd, apidx)                      // L3888：断开所有 STA
afc_set_wdev_to_hold(pAd, wdev)                         // L3903：设 HOLD（停 beacon）
afc_response_fail_update_to_hold(pAd, ifIndex)          // L3934：响应失败→HOLD
afc_update_state_to_disable(pAd)                        // L3944：设 DISABLE
afc_enable_tx(pAd, ifIndex)                             // L3951：使能 TX（设 RUN + beacon 更新）
afc_inf_up_start_inquire_request(pAd)                   // L3979：向 daemon 发 AFC_INQ_EVENT
afc_freq_range_init / afc_update_freq_num               // L3991-4003
afc_update_freq_range / afc_update_op_class_*           // L4006-4062
afc_state_machine_init / afc_init                       // L4064-4083：AFC 状态机+初始化

afc_test_mode(pAd, arg)                                 // L4085 ← 测试模式入口
 ├─ AFC_TEST_DISABLE: 回退 LPI
 ├─ AFC_TEST_PSD_SP:   设 PSD
 ├─ AFC_TEST_EIRP_SP:  设 EIRP(含 Canada UNII-6)
 ├─ AFC_TEST_PSD_EVENT: 20 组频率测试
 └─ AFC_TEST_CH_EVENT: 信道事件测试
```

### 3.7 有源码（afc.c → 有源码）

| 调用点 | 函数/接口 | 所在模块推测 |
|--------|----------|-------------|
| afc_update_pwr_limit_table | `RtmpOSFileOpen / RtmpOSFileWrite` | OS 抽象层 |
| nl80211_afc_daemon_response | `SetSKUCtrl / SetBfBackoffCtrl` | SKU/BF 控制模块 |
| nl80211_afc_daemon_channel_info | `mtk_cfg80211_vndr_cmd_reply_msg` | cfg80211 vendor |
| afc_update_channel_params | `MtPwrLimitTblChProc` (SKU_V2) | SKU 功率表落地 |
| afc_update_bw | `hc_radio_query_by_wdev` | HDEV 控制层 |
| afc_update_bw | `ap_update_rf_ch_for_mbss` | AP RF 更新 |
| afc_update_bw | `UpdatedRaBfInfoBwByWdev` | RA/BF 信息 |
| afc_update_bw | `SetCommonHtVht` | HT/VHT 配置 |
| afc_update_oper_channel_params | `wlan_operate_set_phy` | PHY 操作层 |
| afc_enable_tx | `UpdateBeaconHandler` | Beacon 更新 |
| afc_set_wdev_to_hold | `UpdateBeaconHandler` | Beacon 更新 |

---

## 四、条件编译分支一览

### rt_channel.c

| 宏 | 行号 | 作用 |
|----|------|------|
| `EXT_BUILD_CHANNEL_LIST` | 2333-2642 | 替代信道列表构建方式（`ChBandCheck`/`FillChList`/`CeateChListByRf`/`CreateChList`/`BuildBeaconChList`） |
| `CONFIG_AP_SUPPORT` | 2386-2402 | FCC DFS Indoor/Outdoor 信道限制 |
| `DOT11_N_SUPPORT` | 2408-2422 | HT40 信道能力标志 |
| `DOT11_VHT_AC` | 2413-2421 | VHT80/160 信道能力标志 |
| `RT_CFG80211_SUPPORT` | 2423-2431 / 2487-2504 | cfg80211 信道/规则注册 |
| `SINGLE_SKU` / `ANTENNA_CONTROL_SUPPORT` | 2917-2964 | 单 SKU/天线控制 功率计算 |
| `DOT11_EHT_BE` | 3497-3537 | MLO CSA 准备/移除 |
| `TR181_SUPPORT` | 3848-3851 / 3899-3910 | TR181 信道变更计数 |
| `WIFI_MD_COEX_SUPPORT` | 3857-3869 | Modem-Coex 信道安全检查 |
| `MT_DFS_SUPPORT` + `BACKGROUND_SCAN_SUPPORT` | 3871-3877 | DFS CAC zero-wait |
| `DFS_ADJ_BW_ZERO_WAIT` | 3879-3882 | 160MHz zero-wait |
| `MTK_CFG80211_CHAN_SET_FLAG_*` | 4214-4290 | 信道属性设置标志位 |
| `CONFIG_MAP_SUPPORT` | 4254-4256 | MAP 架构信道切换 |
| `DFS_CAC_R2` | 3912-3921 | CAC R2 优化 |

### afc.c

| 宏 | 行号 | 作用 |
|----|------|------|
| `CONFIG_6G_AFC_SUPPORT` | 24, 4275 | 整个文件编译开关 |
| `DOT11_EHT_BE` | 1831-1834 / 3352-3379 | EHT 320MHz 支持 |
| `SINGLE_SKU_V2` | 3570-3575 / 3924-3929 | SKU V2 功率表 |
| `CANADA_COUNTRY` | 多个位置 | Canada UNII-6 特殊处理 |
| `RT_CFG80211_SUPPORT` | 2973-2976 | cfg80211 vendor cmd 回复 |

---

## 五、汇总表

| 维度 | rt_channel.c | afc.c |
|------|-------------|-------|
| **总行数** | 4309 | 4275 |
| **数据表占比** | ~60% (L1-2310) | ~5% (L1-237) |
| **函数数** | ~25 个函数 + 6 个辅助 | ~55 个函数 |
| **核心数据结构** | CH_FREQ_MAP, CH_DESC, CH_DESP, CH_REGION, COUNTRY_CODE_TO_COUNTRY_REGION | g_afc_channel_pwr[16][59], AFC_TX_PWR_INFO, afc_channel_switch_params |
| **条件编译宏** | 12+ | 5+ |
| **有源码调用点** | ~12 处 | ~12 处 |
| **主要有源码模块** | rtmp_set_channel, CFG80211OS_*, hc_*, phy_*, SetCommonHtVht | MtPwrLimitTblChProc, SetSKUCtrl, SetBfBackoffCtrl, UpdateBeaconHandler, hc_*, wlan_operate_* |
| **调用方向** | 上层→下层（iotctl/cfg80211→信道列表） | 上层↔daemon（nl80211 双向 + ioctl 控制） |
| **测试模式** | 无专用测试入口 | `afc_test_mode` (L4085) 5 种模式 |
| **状态机** | 无 | AFC_IDLE/HOLD/RUN/DISABLE 4 状态 |

---

## 六、关键调用链（完整路径示例）

### 示例 1：iwpriv 设置 AFC EIRP → 功率表更新

```
iwpriv ra0 set afcParams=1:0:0:23:0:0
  → afc_cmd_set_afc_params(pAd, arg)          // afc.c L1369
    → afc_cmd_set_eirp_from_index()           // L1247：设 UNII-5 BW20 EIRP=23
    → (随后 daemon 响应)
  → nl80211_afc_daemon_response()             // L2519
    → afc_update_params_from_response()       // L2382：TLV 解析
    → afc_check_params_valid_channels()        // L673
    → afc_fill_void_params()                   // L469：PSD/EIRP 互补填充
    → afc_update_pwr_limit_table()            // L1160
      → afc_table_update_tx_pwr_limits()      // L1116：7 步计算
    → afc_switch_channel()                    // L3626
      → afc_update_channel_params()           // L3555
      → afc_update_bw() → ... → wlan_operate_set_phy()
    → afc_enable_tx()                         // L3951：设 RUN 状态
```

### 示例 2：驱动启动 → AFC HOLD/信道列表构建

```
afc_init(pAd, wdev)                                    // afc.c L4072
afc_check_pre_cond(pAd, wdev)                          // L3845
  → US/CA+FCC+SP → afc_set_wdev_to_hold()             // L3903
  → 否则 → afc_update_state_to_disable()               // L3944

BuildChannelListEx(pAd, wdev)                          // rt_channel.c L2550
  → GetChRegion(CountryCode)                           // L2311
  → CreateChList()                                     // L2511
    → CeateChListByRf(RFIC_24GHZ)
    → CeateChListByRf(RFIC_5GHZ)
      → FillChList() → CFG80211OS_ChanInfoInit()
```

---

*追溯方式：逐100行读取 + 每300行中间报告 + 所有条件编译分支遍历。有源码标注为 `← 有源码` 或注明推测模块。*
