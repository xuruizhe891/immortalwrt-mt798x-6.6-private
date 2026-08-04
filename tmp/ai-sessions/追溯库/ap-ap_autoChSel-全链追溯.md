# ap_autoChSel.c 全链追溯报告

- **源文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_autoChSel.c`
- **总行数**: 4528
- **SDK 有源码标记**: `Hc*` / `hc_*` 前缀 → HC (Host Control) 层
- **分析日期**: 2026-07-11

---

## 1. 调用链全景图

```
[应用层/内核接口]
    │
    ├── APAutoSelectChannel()          [行2715] ← 对外接口 (phy_op 多态)
    │   └── pAd->phy_op->AutoCh()
    │       └── MTAPAutoSelectChannel()  [行2729] ← 主选信道路径
    │           ├── APAutoChannelInit()    [行2688]
    │           │   ├── AutoChBssTableReset()
    │           │   ├── ChannelInfoReset()
    │           │   ├── CheckPhyModeIsABand()
    │           │   └── build_acs_scan_ch_list() [ACS_CTCC_SUPPORT]
    │           ├── AutoChSelBuildChannelList()  [行2911]
    │           │   ├── AutoChSelBuildChannelListFor2G()  [行2950]
    │           │   └── AutoChSelBuildChannelListFor56G() [行3311]
    │           │       └── build_acs_scan_ch_list_by_bw() [行3079]
    │           ├── 逐信道扫描循环:
    │           │   ├── UpdatePreACSInfo()    [行153]
    │           │   │   ├── MtCmdMultipleMibRegAccessRead()    ← 闭源 (HAL)
    │           │   │   └── UniCmdMib()                        ← 闭源 (Firmware Cmd)
    │           │   ├── OS_WAIT(wait_time)
    │           │   └── UpdateChannelInfo()    [行241]
    │           │       ├── AsicGetCCACnt()                    ← 闭源 (HAL)
    │           │       ├── MtCmdMultipleMibRegAccessRead()    ← 闭源
    │           │       └── UniCmdMib()                        ← 闭源
    │           └── SelectBestChannel()    [行2612]
    │               ├── SelectClearChannelApCnt()     [行626]  ← dirtyness 算法
    │               └── SelectClearChannelBusyTime()  [行1844] ← busy_time 算法
    │                   ├── SelectClearChannelForBW320() [行1630] [DOT11_EHT_BE]
    │                   ├── SelectClearChannelForPSC6G() [行2551] [CONFIG_6G_SUPPORT]
    │                   └── [普通 BW 选择]
    │
    ├── AutoChSelScanStart()              [行3812] ← 扫描启动 (定时器/触发)
    │   ├── AutoChSelBuildChannelList()
    │   ├── MlmeEnqueueWithWdev(SCAN_REQ)
    │   └── AutoChSelScanReqAction()      [行3675]
    │       └── AutoChSelScanNextChannel() [行3490]
    │           ├── wlan_operate_scan() / wlan_operate_full_bw_scan()  ← 闭源
    │           ├── UpdatePreACSInfo()
    │           ├── UpdateChannelInfo()
    │           └── RTMPSetTimer(ScanTimer, wait_time)
    │
    └── AutoChSelScanTimeoutAction()       [行3742] ← 扫描超时
        └── AutoChSelScanNextChannel()
            └── [状态机结束 → SelectClearChannelBusyTime/... 选择]
```

---

## 2. 条件编译分支全景

| 条件宏 | 行范围 | 功能 | 编译时影响 |
|--------|--------|------|-----------|
| `TR181_SUPPORT` | 25-27, 3502-3504, 3573-3587, 4402-4410 | TR-181 ACS 触发计数 | 遥测接口 |
| `AP_SCAN_SUPPORT` | 35-37, 3551-3553, 3602-3606, 3992-4050, 4333-4467 | 扫描恢复、ACS 检查 | MLME 扩展 |
| `DFS_VENDOR10_CUSTOM_FEATURE` | 39-43, 501-611, 1945-1969, 2152-2178, 2810-2814, 2848-2873, 3159-3164, 3423-3468 | V10 DFS ACS（信道跳过/排序/加权） | 特定 DFS 实现 |
| `A_BAND_SUPPORT` | 51-63, 72-81 | 5G 信道偏移计算 | 5G 频段 |
| `WIFI_UNIFIED_COMMAND` | 157-178, 249-306, 264-297 | 统一命令 MIB 读取 | 固件命令接口 |
| `RT_CFG80211_SUPPORT` | 229-236, 357-360 | nl80211 ACS 事件 | cfg80211 回传 |
| `ACS_CTCC_SUPPORT` | 252-262, 310-356, 347-354, 957-1627, 2617-2678, 2696-2698, 2769-2795, 3182-3185, 3409-3411, 3505-3545 | 中国电信 ACS 扩展（评分表/分组） | 特定运营商 |
| `OFFCHANNEL_SCAN_FEATURE` | 279-281, 316-345, 334-345, 3470-3482 | 离信道扫描扩展 | 扫描增强 |
| `AP_QLOAD_SUPPORT` | 324-332, 709-715, 730-781, 2801-2805, 3516-3522 | QLOAD 告警 → busy time 调整 | 负载均衡 |
| `DOT11_N_SUPPORT` | 465-469, 988-1009, 2992-2996 | HT40 信道组检查 | 802.11n |
| `DOT11_VHT_AC` | 990-1025, 1854-1861, 2116-2149, 2621-2623, 3094-3101, 3509-3511 | VHT80/160/80+80 布局 | 802.11ac |
| `DOT11_EHT_BE` | 1629-1840, 1902-1906, 2307-2313, 3203-3220, 3325-3366 | EHT320 选信道 | 802.11be/WiFi7 |
| `CONFIG_6G_SUPPORT` | 2238-2591, 2652-2677, 2782-2794, 3128-3130, 3238-3244, 3536-3539, 3616-3629, 4257-4284, 4437-4439 | 6G PSC 信道选择 | 6G 频段 |
| `CONFIG_6G_AFC_SUPPORT` | 3141-3219, 3334-3337 | AFC（自动频率协调）可用 BW 查询 | 6G 法规 |
| `WIFI_MD_COEX_SUPPORT` | 3116-3119 | 多设备共存信道安全 | 共存场景 |
| `BACKGROUND_SCAN_SUPPORT` | 3111-3114 | 背景扫描时的 DFS 跳过 | 扫描扩展 |
| `OCE_SUPPORT` | 3019-3061 | OCE（优化连接体验）仅扫描 ch1/6/11 | WiFi 认证 |
| `MICROWAVE_OVEN_SUPPORT` | 2626-2631, 2748-2751 | 微波炉检测 | 2.4G 干扰 |
| `SCAN_SUPPORT` | 3783-3789, 3847-3853 | 扫描运行状态检查 | 扫描互斥 |
| `CONFIG_AP_SUPPORT` | 2859-2871 | V10 DFS 下的 BSS 信道更新 | AP 模式 |

---

## 3. 有源码函数调用汇总

所有 `Hc*` 和 `hc_*` 前缀函数均跨越到闭源 HC（Host Control）层。以下是本文件中的所有边界调用：

### 3.1 HC 层数据获取 (闭源入口)

| 函数调用 | 行号 | 用途 | 返回类型 |
|---------|------|------|---------|
| `HcGetAutoChCtrl(pAd)` | 104,163,217,248,264,370,390,629,835,865,882,900,916,927,942,1179,1210,1363,1638,1848,2278,2515,2555,2605,2616,2737,2917,2958,3093,3323,3403,3474,3501,3604,3687,3718,3754,3769,3818,3884,3906,3933,3959,3978,4001,4106,4133,4160,4187,4252,4276,4355,4423,4474 | 获取 ACS 控制结构体指针 | `AUTO_CH_CTRL *` |
| `HcGetBandByWdev(pwdev)` | 162,247,2853,2864,3437,4493 | 获取 wdev 对应的频段索引 | `UCHAR` |
| `HcGetRadioPhyModeByBandIdx(pAd)` | 2606 | 获取 PHY 模式 (5G/2G) | `USHORT` |
| `hc_get_channel_ctrl(pAd->hdev_ctrl)` | 261,371,389,444,636,967,1211,2957,3092,3322 | 获取信道控制结构 | `CHANNEL_CTRL *` |
| `hc_get_chip_cap(pAd->hdev_ctrl)` | 165,250 | 获取芯片能力（含 unicmd support） | `RTMP_CHIP_CAP *` |
| `hc_get_channel_ctrl` 变体 | 261 | 用于 ACS_CTCC_SUPPORT | — |

### 3.2 HAL 层（硬件抽象层）调用

| 函数调用 | 行号 | 用途 |
|---------|------|------|
| `MtCmdMultipleMibRegAccessRead(pAd, BandIdx, Reg, 6)` | 188, 306 | 批量读取 MIB 寄存器 |
| `AsicGetCCACnt(pAd, BandIdx)` | 275 | 获取 CCA 计数器 |
| `UniCmdMib(pAd, BandIdx, Reg, 7)` | 178, 296 | 统一命令 MIB 读取 |
| `wlan_operate_scan(pwdev, channel)` | 2787, 2794, 3621, 3630 | 触发硬件扫描 |
| `wlan_operate_full_bw_scan(pwdev, channel)` | 2784, 2791, 3618, 3627 | 全带宽扫描（6G PSC） |
| `wlan_operate_get_prim_ch(pwdev)` | 4010 | 获取主信道 |
| `wlan_operate_set_prim_ch(pwdev, ch)` | 4013 | 设置主信道 |
| `wlan_operate_get_ht_bw(pwdev)` | 635 | 获取 HT BW |
| `wlan_operate_get_ext_cha(pwdev)` | 635 | 获取扩展信道方向 |
| `rtmp_set_channel(pAd, pwdev, NewCh)` | 3568 | 切换信道 |
| `mt_cmd_set_rdd_ipi_hist(pAd, ...)` | 4519 | RDD 空闲功率历史（set_idle_pwr_test） |
| `get_ch_array(BW_80/160, ucChBand, &size)` | 3096-3097 | 获取 VHT 信道布局表 |
| `get_eht_ch_array(BW_320, ucChBand, &size)` | 1641, 3099 | 获取 EHT 信道布局表 |
| `vht_cent_ch_freq(ch, bw, band)` | 1016, 2131, 3177, 3196 | VHT 中心频率计算 |
| `eht_cent_ch_freq(pwdev, ch, EHT_BW_320, ucChBand)` | 3213 | EHT 中心频率计算 |

### 3.3 系统层调用

| 函数调用 | 行号 | 用途 |
|---------|------|------|
| `NdisEqualMemory` / `NdisMoveMemory` / `NdisZeroMemory` | 多个 | 内存操作 |
| `os_alloc_mem` / `os_free_mem` / `os_zero_mem` | 多个 | OS 内存管理 |
| `RTMPSetTimer` / `RTMPInitTimer` / `RTMPReleaseTimer` / `RTMPCancelTimer` | 多个 | 定时器管理 |
| `MlmeEnqueueWithWdev` / `RTMP_MLME_HANDLER` | 多个 | MLME 消息队列 |
| `RTMPSendWirelessEvent` | 2682, 3590 | 无线事件通知 |
| `UpdateBeaconHandler` | 多个 | Beacon 控制 |
| `RandomByte(pAd)` | 445, 478, 803 | 随机数 |
| `mt_ktime_get` / `ktime_to_ms` / `ktime_sub` | 320, 340-341 | 时间戳 |
| `OS_WAIT` | 2806 | 等待 |
| `nl80211_send_event_ACS_per_channel_info` | 230-231 | cfg80211 ACS 事件 |
| `StateMachineInit` / `StateMachineSetAction` | 3937-3943 | 状态机框架 |

### 3.4 软件算法（开源可追踪）

| 函数 | 行号 | 算法复杂度 | 说明 |
|------|------|-----------|------|
| `SelectClearChannelApCnt()` | 626-822 | O(n²) | dirtyness + AP count 评分 |
| `SelectClearChannelBusyTime()` | 1844-2236 | O(n·g) | 分组繁忙度排序选信道 |
| `SelectClearChannelForBW320()` | 1630-1839 | O(g·n) | 320MHz 组扫描选信道 |
| `SelectClearChannelRandom()` | 437-486 | O(n) | 随机选信道（DFS 过滤） |
| `FindBestPSC6G()` | 2508-2549 | O(n) | PSC 6G 最小繁忙度 |
| `FindBestPSC6GByGroupSorting()` | 2260-2506 | O(g·n) | PSC 6G 组排序 |
| `build_acs_scan_ch_list_by_bw()` | 3079-3298 | O(n·l) | 递归降 BW 构建信道表 |
| `acs_generate_group_channel_list()` | 1170-1194 | O(n) | ACS_CTCC 分组 |
| `find_best_channel_of_all_grp()` | 1196-1351 | O(n²) | 全局最高评分信道 |

---

## 4. 关键数据结构边界

### 4.1 开源侧定义（在本文件内使用）

| 结构体 | 用途 | 在本文件中的引用 |
|--------|------|----------------|
| `AUTO_CH_CTRL` | ACS 总控制块 | `HcGetAutoChCtrl()` 返回值 |
| `CHANNELINFO` | 信道信息（dirtyness/busytime/ApCnt/score） | `pAutoChCtrl->pChannelInfo` |
| `AUTOCH_SEL_CTRL` | ACS 选择控制（ChList/AutoChSelChList/state machine） | `pAutoChCtrl->AutoChSelCtrl` |
| `AUTOCH_SEL_CH_LIST` | ACS 信道列表项 | `AutoChSelCtrl.AutoChSelChList[]` |
| `BSSINFO` / `BSSENTRY` | BSS 表 | `pAutoChCtrl->pBssInfoTab` |
| `RTMP_MIB_PAIR` | MIB 读取对 | `UpdatePreACSInfo` 等 |
| `CHANNEL_CTRL` | 信道控制（来自 HC 层） | `hc_get_channel_ctrl()` 返回值 |

### 4.2 闭源侧定义（通过 HC 接口返回）

| 结构体 | 在本文件中的使用模式 |
|--------|---------------------|
| `RTMP_ADAPTER` | `pAd` — 整个 OpenWrt 适配器结构（开源侧持有指针） |
| `RTMP_CHIP_CAP` | 芯片能力（`hc_get_chip_cap` → `uni_cmd_support`） |
| `struct wifi_dev` | WiFi 设备（开源侧操作） |
| `struct hdev_ctrl` | HC 设备控制（`pAd->hdev_ctrl` → HC 层） |
| `PDFS_PARAM` | DFS 参数（`pAd->CommonCfg.DfsParameter`） |
| `V10_CHANNEL_LIST` | V10 DFS 信道列表（全在 DFS_VENDOR10_CUSTOM_FEATURE 内） |

---

## 5. 状态机定义

```
状态: AUTO_CH_SEL_SCAN_IDLE (0) ↔ AUTO_CH_SEL_SCAN_LISTEN (1)
Msg:   AUTO_CH_SEL_SCAN_REQ (0) → 触发扫描
Msg:   AUTO_CH_SEL_SCAN_TIMEOUT (1) → 扫描超时
Msg:   AUTO_CH_SEL_SCAN_RESTORE (2) → 恢复超时 (Partial Scan)

迁移:
    IDLE   + SCAN_REQ     → AutoChSelScanReqAction → LISTEN
    LISTEN + SCAN_TIMEOUT → AutoChSelScanTimeoutAction → 继续 LISTEN / IDLE
    LISTEN + SCAN_RESTORE → AutoChSelRestoreTimeoutAction → 恢复 → 继续 LISTEN
```

---

## 6. 汇总表

| 维度 | 统计 |
|------|------|
| **总行数** | 4528 |
| **static 函数** | 24 个 |
| **extern 声明** | 5 个（`ZeroSsid`, `Country_Region_ChDesc_*`, `scan_ch_restore`, `DfsV10AddWeighingFactor`） |
| **条件编译宏数** | 22 个 |
| **有源码函数入口 (Hc/hc 前缀)** | 7 个 |
| **HAL 层调用 (Asic/MtCmd/wlan_)** | 15+ 个 |
| **OS 抽象层调用** | 10+ 个 |
| **纯软件算法函数** | 15+ 个 |
| **选信道算法种类** | 6 种（ApCnt/BusyTime/BW160/BW320/PSC6G/Random） |

---

## 7. 有源码分析结论

**主要有源码**: `HcGetAutoChCtrl()` — 本文件所有 ACS 状态都通过此函数获取闭源分配的 `AUTO_CH_CTRL` 指针。`hc_get_channel_ctrl()` 是其闭源依赖。

**数据流向**:
```
[固件/硬件] → AsicGetCCACnt / MtCmdMultipleMibRegAccessRead / UniCmdMib
     → pAd->RalinkCounters / pAutoChCtrl->AutoChSelCtrl.pre_* 
     → 开源算法 (SelectClearChannelBusyTime/SelectClearChannelApCnt)
     → rtmp_set_channel / phy_op 写回硬件
```

**软件/固件分工**: 开源侧完成 **算法决策**（信道评分、排序、选择逻辑）；闭源侧（HC/HAL）完成 **硬件抽象**（计数器读取、扫描触发、信道切换）。

**不可见的闭源依赖项**:
1. `AUTO_CH_CTRL` / `CHANNELINFO` 结构体完整定义
2. `hc_get_channel_ctrl` → `ChList` / `ChListNum` 的来源
3. `AsicGetCCACnt` / `MtCmdMultipleMibRegAccessRead` 的实现
4. `wlan_operate_scan` / `wlan_operate_full_bw_scan` 的固件命令细节
5. `vht_ch_layout` / `eht_ch_layout` 表的结构体定义和 `get_ch_array` 实现
