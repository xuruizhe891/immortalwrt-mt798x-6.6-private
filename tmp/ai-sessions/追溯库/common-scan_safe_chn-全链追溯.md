# 全链追溯报告：scan.c + safe_chn.c

> 生成日期：2026-07-11
> 文件路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/`
> 本次追溯覆盖两个文件共 3195 行（scan.c 1903 行 + safe_chn.c 1292 行）

---

## 目录

1. [文件总览](#1-文件总览)
2. [scan.c 全调用链](#2-scan-c-全调用链)
3. [safe_chn.c 全调用链](#3-safe_chn-c-全调用链)
4. [条件编译分支清单](#4-条件编译分支清单)
5. [有源码识别](#5-有源码识别)
6. [汇总表](#6-汇总表)

---

## 1. 文件总览

### 1.1 scan.c（1903 行）

```
#ifdef SCAN_SUPPORT  (L28~L1902)
```

- 公共 API 函数：10 个
- 内部 static 函数：6 个
- 条件编译分支：28 组 `#ifdef` / `#ifndef`

**公共 API 列表：**

| 行号 | 函数签名 | 调用者位置 |
|------|----------|-----------|
| 57 | `UINT32 diffu32(UINT32 New, UINT32 Old)` | 仅在 `ZERO_PKT_LOSS_SUPPORT` 内 |
| 65 | `void read_channel_stats(RTMP_ADAPTER *pAd, UINT8 BandIdx, void *ChStat)` | 仅在 `ZERO_PKT_LOSS_SUPPORT` 内 |
| 91 | `void update_scan_channel_stats(RTMP_ADAPTER *pAd, UINT8 BandIdx, SCAN_CTRL *ScanCtrl)` | 仅在 `ZERO_PKT_LOSS_SUPPORT` 内 |
| 164 | `INT scan_ch_restore(RTMP_ADAPTER *pAd, UCHAR OpMode, struct wifi_dev *pwdev)` | `scan_next_channel` |
| 412 | `INT ch_switch_monitor_scan_ch_restore(...)` | `CHANNEL_SWITCH_MONITOR_CONFIG` 内 |
| 811 | `void scan_extra_probe_req(...)` | `CONFIG_STA_SUPPORT` 内 |
| 835 | `BOOLEAN scan_active_probe_disallowed(...)` | `scan_type_stay_time_checker` |
| 865 | `BOOLEAN scan_next_channel(...)` | MLME 调度层 |
| 1241 | `BOOLEAN scan_in_run_state(...)` | `safe_chn.c` 等外部模块 |
| 1297 | `UCHAR scan_find_next_channel(...)` | MLME 调度层 |
| 1381 | `VOID scan_partial_trigger_checker(...)` | 定时器回调 |
| 1482 | `INT scan_partial_init(...)` | 初始化流程 |
| 1497 | `INT scan_release_mem(...)` | 卸载流程 |
| 1509 | `VOID sta_2040_coex_scan_check(...)` | `CONFIG_STA_SUPPORT` 内 |
| 1565 | `VOID ScanParmFill(...)` | 工具函数 |
| 1580 | `void wait_scan_stop(...)` | 外部模块 |
| 1592 | `void mark_scan_start_on_wdev(...)` | 外部模块 |
| 1601 | `void mark_scan_end_on_wdev(...)` | 外部模块 |
| 1634 | `void force_scan_stop(...)` | 外部模块 |
| 1646 | `NTSTATUS scan_stop_handle(...)` | 内部命令队列 |
| 1674 | `INT RTMPIoctlQueryScanResult(...)` | `CUSTOMER_VENDOR_IE_SUPPORT` 内 |
| 1843 | `VOID phy_update_channel_info(...)` | `scan_next_channel` |

### 1.2 safe_chn.c（1292 行）

```
#ifdef WIFI_MD_COEX_SUPPORT  (L21~L1291)
```

- 公共 API 函数：12 个
- 内部 static 函数：22 个
- 条件编译分支：4 组 `#ifdef` / `#ifndef`

**公共 API 列表：**

| 行号 | 函数签名 | 说明 |
|------|----------|------|
| 596 | `VOID band_safe_chn_event_process(...)` | 扫描完成后检查是否需要入队 |
| 622 | `VOID LteSafeChannelInit(...)` | 初始化 LTE safe channel 控制块 |
| 654 | `VOID LteSafeChannelDeinit(...)` | 去初始化 |
| 687 | `VOID CheckSafeChannelChange(...)` | 轮询入口，调用 `band_safe_chn_event_process` |
| 702 | `VOID LteSafeBuildChnBitmask(...)` | 建立可用信道 bitmask |
| 743 | `BOOLEAN IsChannelSafe(...)` | 查询某信道是否 safe |
| 777 | `BOOLEAN IsPwrChannelSafe(...)` | 查询某信道是否 power-backoff safe |
| 811 | `VOID LteSafeChnEventHandle(...)` | 接收 FW event 更新 DB |
| 856 | `NTSTATUS LteSafeChannelChangeProcess(...)` | 出队处理（核心切换逻辑） |
| 1039 | `INT Set_UnsafeChannel_State(...)` | iwpriv debug |
| 1081 | `INT Set_UnsafeChannel_Proc(...)` | iwpriv debug |
| 1165 | `INT Show_UnsafeChannel_Info(...)` | iwpriv debug |
| 1222 | `INT Trigger_UnsafeChannel_Event(...)` | iwpriv debug |
| 1249 | `VOID MakeUpSafeChannelEvent(...)` | iwpriv debug |

---

## 2. scan.c 全调用链

### 2.1 核心扫描流程

```
scan_next_channel()                           [865]
  ├── scan_ch_restore()                       [164]  ← 扫描结束时调用
  │     ├── get_scan_ctrl_by_wdev()           [外部] 有源码
  │     ├── get_scan_tab_by_wdev()            [外部] 有源码
  │     ├── wlan_operate_get_cen_ch_1()       [外部] 有源码
  │     ├── wlan_operate_get_bw()             [外部] 有源码
  │     ├── HcCrossChannelCheck()             [外部] 有源码
  │     ├── wlan_operate_get_prim_ch()        [外部] 有源码
  │     ├── wlan_operate_set_prim_ch()        [外部] 有源码
  │     ├── wlan_operate_get_ht_bw()          [外部] 有源码
  │     ├── wlan_operate_get_ext_cha()        [外部] 有源码
  │     ├── wlan_operate_set_ht_bw()          [外部] 有源码
  │     ├── UpdateBeaconHandler()             [外部] 有源码
  │     ├── RadarChannelCheck()               [外部] 有源码
  │     ├── RtmpOSWrielessEventSend()         [外部] 有源码
  │     ├── RTMPSendNullFrame()               [外部] 有源码
  │     ├── GetAssociatedAPByWdev()           [外部] 有源码
  │     ├── WscPBCBssTableSort()              [外部]
  │     ├── greenap_resume()                  [外部]
  │     ├── wapp_send_scan_complete_notification() [外部]
  │     ├── lppe_send_scan_complete_notification() [外部]
  │     ├── ApCliAutoConnectExec()            [外部]
  │     └── GetStaCfgByWdev()                 [外部]
  │
  ├── wlan_operate_scan()                     [外部] 有源码  ← 切换 RF 信道
  ├── scan_type_stay_time_checker()           [676]  ← 计算驻留时间
  │     ├── get_scan_ctrl_by_wdev()           [外部]
  │     ├── HcGetBandByWdev()                 [外部]
  │     ├── HcGetAutoChCtrl()                 [外部]
  │     ├── scan_active_probe_disallowed()    [835]  ← 内部函数
  │     │     ├── RadarChannelCheck()         [外部]
  │     │     └── CHAN_PropertyCheck()        [外部]
  │     ├── phy_update_channel_info()         [1843] ← 内部函数，也在文件内
  │     │     ├── UniCmdMib()                 [外部] 有源码（FW 接口）
  │     │     └── MtCmdMultipleMibRegAccessRead() [外部] 有源码（FW 接口）
  │     ├── AsicGetCCACnt()                   [外部] 有源码
  │     ├── EnableNF()                        [外部] 有源码
  │     ├── read_channel_stats()              [65]   ← 内部，仅 ZERO_PKT_LOSS
  │     │     └── UniCmdMib()                 [外部] 有源码
  │     ├── UniCmdSetNoiseFloorControl()      [外部] 有源码
  │     └── MtCmdMultipleMibRegAccessRead()   [外部] 有源码
  │
  ├── scan_active()                           [487]  ← 发送 Probe Request
  │     ├── MlmeAllocateMemory()              [外部] 有源码
  │     ├── MgtMacHeaderInitExt()             [外部] 有源码
  │     ├── MakeOutgoingFrame()               [外部] 有源码
  │     ├── build_support_rate_ie()           [外部]
  │     ├── build_support_ext_rate_ie()       [外部]
  │     ├── build_ht_ies()                    [外部]  DOT11_N_SUPPORT
  │     ├── build_vht_ies()                   [外部]  DOT11_VHT_AC
  │     ├── add_probe_req_he_ies()            [外部]  DOT11_HE_AX
  │     ├── build_wsc_ie()                    [外部]  WSC_INCLUDED
  │     ├── build_extra_ie()                  [外部]
  │     ├── build_extended_cap_ie()           [外部]  MBO_SUPPORT
  │     ├── MakeMboOceIE()                    [外部]  MBO_SUPPORT
  │     ├── eht_add_probe_req_ies()           [外部]  DOT11_EHT_BE
  │     ├── build_mtk_tlv1_vendor_ie()        [外部]  DOT11_EHT_BE
  │     ├── MiniportMMRequest()               [外部] 有源码  ← TX 帧
  │     ├── RTMPSendNullFrame()               [外部] 有源码
  │     └── MlmeFreeMemory()                  [外部]
  │
  └── scan_find_next_channel()                [1297]
        ├── FirstChannel()                    [外部] 有源码
        ├── NextChannel()                     [外部] 有源码
        └── IsValidChannel()                  [外部] 有源码
```

### 2.2 Partial Scan 流程

```
scan_partial_init()                           [1482]
  └── RTMPInitTimer()                          [外部]

restart_partial_scan()                         [41]  ← 定时器回调
  └── (设置 bScanning = TRUE)

scan_partial_trigger_checker()                [1381]
  ├── scan_in_run_state()                     [1241]
  │     └── get_scan_ctrl_by_wdev() / HcGetAutoChCtrl()  [外部]
  ├── MlmeEnqueueWithWdev()                   [外部] 有源码
  └── ScanParmFill()                          [1565] ← 内部工具
```

### 2.3 Scan Stop 流程

```
force_scan_stop()                             [1634]
  └── RTEnqueueInternalCmd()                  [外部] 有源码

scan_stop_handle()                            [1646]  ← 命令队列处理
  ├── sync_fsm_reset()                        [外部]
  └── cntl_scan_conf()                        [外部]
```

### 2.4 其他独立路径

```
phy_update_channel_info()                    [1843]
  ├── UniCmdMib() / MtCmdMultipleMibRegAccessRead()   [外部] 有源码
  └── update_survey_active_time()            [1834]  ← 内部，仅 RT_CFG80211_SUPPORT

wait_scan_stop()                              [1580]
mark_scan_start_on_wdev()                     [1592]
mark_scan_end_on_wdev()                       [1601]
  └── RTMP_OS_COMPLETE / RTMP_OS_WAIT_FOR_COMPLETION_TIMEOUT  [外部] OS 抽象层
```

---

## 3. safe_chn.c 全调用链

### 3.1 初始化/去初始化

```
LteSafeChannelInit()                          [622]
  └── NdisFillMemory / NdisAcquireSpinLock    [外部] OS 抽象层

LteSafeChannelDeinit()                        [654]
  └── 同上
```

### 3.2 FW Event 处理链

```
LteSafeChnEventHandle()                      [811]  ← FW 上报 LTE 信道事件
  ├── update_safe_chn_db()                   [374]
  │     ├── NdisAcquireSpinLock / NdisReleaseSpinLock
  │     ├── convert_chn_6g_80M_to_20M()      [183] ← 6G 80MHz→20MHz bitmask 转换
  │     │     ├── cmm_utl_cal_max_min_bit_num() [92]
  │     │     ├── cmm_utl_is_bit_set()          [53]
  │     │     ├── cmm_utl_clear_bit()           [66]
  │     │     └── cmm_utl_set_bit()             [79]
  │     └── (修改 pAd->LteSafeChCtrl 中的 bitmask)
  ├── set_safe_chn_chg_flag()                 [454]
  └── set_pwr_chn_chg_flag()                  [461]
```

### 3.3 主动轮询处理链

```
CheckSafeChannelChange()                     [687]  ← 定时轮询
  ├── hc_get_hw_band_idx()                    [外部] 有源码
  └── band_safe_chn_event_process()           [596]
        ├── (检查 WaitForSafeChOpCnt / WaitForPwrChOpCnt)
        └── RTEnqueueInternalCmd(CMDTHREAD_LTE_SAFE_CHN_CHG)  [外部] 有源码
```

### 3.4 信道切换核心逻辑

```
LteSafeChannelChangeProcess()                [856]  ← 从命令队列出队
  ├── is_chn_op_state_idle()                 [574]
  │     └── scan_in_run_state()              [scan.c:1241] ← 跨文件引用
  ├── TakeChannelOpCharge()                  [外部] 有源码
  ├── is_all_available_chn_unsafe()          [543]
  │     └── get_channel_type_by_band()       [204]
  │           └── wlan_config_get_ch_band()  [外部] 有源码
  │
  ├── case LTE_SAFE_CH_OP_RECOVER_FROM_ALL_UNSAFE:
  │     └── band_recover_from_all_unsafe()   [501]
  │           ├── IsChannelSafe()            [743]
  │           │     ├── get_channel_type_by_band()
  │           │     ├── get_chn_bitmask_pos()
  │           │     └── cmm_utl_is_bit_set()
  │           └── switch_unsafe_channel()    [468]
  │                 ├── IsPwrChannelSafe()   [777]
  │                 ├── select_safe_channel() [357]
  │                 │     ├── hc_get_hw_band_idx() [外部]
  │                 │     ├── WrapDfsRandomSelectChannel() [外部/MT_DFS_SUPPORT]
  │                 │     └── get_first_safe_channel() [297] [!MT_DFS_SUPPORT]
  │                 │           ├── get_channel_type_by_band()
  │                 │           (bitmask 运算→get_first_safe_channel_number)
  │                 │           └── IsPwrChannelSafe()
  │                 └── rtmp_set_channel()   [外部] 有源码 ← !! 硬件切换
  │
  ├── case LTE_SAFE_CH_OP_TURN_INTO_ALL_UNSAFE:
  │     └── band_turn_into_all_unsafe()      [524]
  │
  ├── case LTE_SAFE_CH_OP_UNSAFE_SWITCH:
  │     ├── IsChannelSafe()                  [743]
  │     └── switch_unsafe_channel()          [468]
  │
  └── ReleaseChannelOpCharge()              [外部]
```

### 3.5 可用信道 bitmask 重建

```
LteSafeBuildChnBitmask()                     [702]
  ├── hc_get_channel_ctrl()                  [外部] 有源码
  └── safe_chn_list_to_bitmask()             [220]
        ├── get_channel_type_by_band()
        ├── get_chn_bitmask_pos()            [135]
        │     ├── is_24g_channel() / is_5g0_channel() / is_5g1_channel() / is_6g_channel()
        │     └── (返回 band_idx + bit_pos)
        └── cmm_utl_set_bit()
```

### 3.6 Debug/iwpriv 接口

```
Set_UnsafeChannel_State()                    [1039]
  ├── HW_QUERY_LTE_SAFE_CHANNEL()            [外部] 有源码（宏/硬件访问）
  └── NdisFillMemory()

Set_UnsafeChannel_Proc()                     [1081]
  ├── os_str_tol / strsep / strlcpy / rstrtok
  └── EventLteSafeChnHandler()               [外部] 有源码

Show_UnsafeChannel_Info()                    [1165]
  ├── get_channel_type_by_band()
  └── (打印 pAd->LteSafeChCtrl 全部字段)

Trigger_UnsafeChannel_Event()               [1222]

MakeUpSafeChannelEvent()                     [1249]  ← 模拟 FW event（debug）
  ├── MtRandom32()                           [外部]
  └── EventLteSafeChnHandler()               [外部]
```

---

## 4. 条件编译分支清单

### 4.1 scan.c（28 组）

| 分支宏 | 作用域 | 影响代码 |
|--------|--------|----------|
| `SCAN_SUPPORT` | L28~L1902 | 全局开关 |
| `ZERO_PKT_LOSS_SUPPORT` | L56~L162, L784~L788, L1017~L1031 | 零丢包扫描统计 |
| `CONFIG_AP_SUPPORT` | L175~L187, L232~L256, L435~L483, L744~L753, L908~L911 | AP 模式 |
| `CONFIG_STA_SUPPORT` | L194~L200, L294~L404, L503~L511, L648~L671, L732~L742, L810~L831, L884~L935, L954~L971, L1100~L1104, L1220~L1232, L1508~L1555 | STA 模式 |
| `OFFCHANNEL_SCAN_FEATURE` | L202~L214, L686~L790, L877~L882, L980~L999, L1005~L1072, L1106~L1129 | Off-channel 扫描 |
| `WIFI_UNIFIED_COMMAND` | L687~L689, L761~L777, L794~L798, L984~L996, L1006~L1062, L1849~L1874 | 新/旧 FW command 接口 |
| `CUSTOMER_VENDOR_IE_SUPPORT` | L230~L257, L494~L499, L615~L639, L1673~L1832 | 客户厂商 IE |
| `CONFIG_MAP_SUPPORT` | L302~L304, L370~L393, L982~L1000, L1065~L1070, L1109~L1116, L1147~L1161, L1191~L1216 | MAP 协议 |
| `CONFIG_CPE_SUPPORT` | L305~L307 | CPE 通知 |
| `GREENAP_SUPPORT` | L308~L310 | Green AP |
| `APCLI_AUTO_CONNECT_SUPPORT` | L338~L347, L1179~L1183 | APCLI 自动连接 |
| `APCLI_SUPPORT` | L348~L397, L495~L638, L872~L876, L1146~L1162, L1173~L1189, L1191~L1217, L1692~L1695 | AP-Client |
| `WSC_AP_SUPPORT` | L349~L396, L1439~L1456 | WSC AP |
| `CON_WPS` | L351~L356 | Concurrent WPS |
| `DOT11_N_SUPPORT` | L530~L584, L1511~L1553 | 802.11n |
| `DOT11N_DRAFT3` | L531~L536, L1512~L1552 | 11n draft 3 |
| `DOT11_VHT_AC` | L578~L582 | 802.11ac |
| `DOT11_HE_AX` | L586~L591 | 802.11ax |
| `WSC_INCLUDED` | L593~L596 | WSC IE |
| `MBO_SUPPORT` | L600~L606 | MBO/OSEN |
| `DOT11_EHT_BE` | L607~L613 | 802.11be (EHT) |
| `MT_MAC_BTCOEX` | L642~L647 | BT Coexistence |
| `RT_CFG80211_SUPPORT` | L734~L742, L954~L971, L1833~L1900 | cfg80211 接口 |
| `WIFI_REGION32_HIDDEN_SSID_SUPPORT` | L849~L855 | 区域隐藏 SSID |
| `CHANNEL_SWITCH_MONITOR_CONFIG` | L411~L486, L1246~L1280 | 信道切换监视 |
| `CONFIG_ATE` | L922~L928 | ATE 测试模式 |
| `MAP_R2` | L1033~L1043 | MAP R2 MIB bucket |
| `WSC_STA_SUPPORT` | L543~L544 | WSC STA |

### 4.2 safe_chn.c（4 组）

| 分支宏 | 作用域 | 影响代码 |
|--------|--------|----------|
| `WIFI_MD_COEX_SUPPORT` | L21~L1291 | 编译开关 |
| `MT_DFS_SUPPORT` | L233~L355, L362~L366 | DFS 支持 |
| `CONFIG_MAP_SUPPORT` | L862~L868, L944~L978, L985~L1006 | MAP 通知 |

**关键：`MT_DFS_SUPPORT` 分支**是一个二选一路径：
- 有 DFS：调用 `WrapDfsRandomSelectChannel()`（有源码）
- 无 DFS：使用本文件的 `get_first_safe_channel()` + `bit_pos_to_channel()` + `ffsll()` 纯 bitmask 运算

---

## 5. 有源码识别

以下函数不在本文件定义，调用链末端，属于 MediaTek SDK 有源码。

### 5.1 硬件/Firmware 直接接口

| 函数 | 被调用于 | 作用 |
|------|----------|------|
| `UniCmdMib()` | scan.c L79, L773, L1872 | 统一 MIB 计数器读 |
| `MtCmdMultipleMibRegAccessRead()` | scan.c L780, L1882 | 传统 MIB 读 |
| `MiniportMMRequest()` | scan.c L641, L645 | 发送管理帧 |
| `AsicGetCCACnt()` | scan.c L789 | 读取 CCA 计数 |
| `EnableNF()` / `UniCmdSetNoiseFloorControl()` | scan.c L797, L795 | 噪声底噪检测 |
| `rtmp_set_channel()` | safe_chn.c L488 | 硬件信道切换 |
| `HW_QUERY_LTE_SAFE_CHANNEL()` | safe_chn.c L1052 | 查询 LTE 信道 |
| `EventLteSafeChnHandler()` | safe_chn.c L1153, L1288 | FW event 处理 |
| `WrapDfsRandomSelectChannel()` | safe_chn.c L363 | DFS 随机选信道 |
| `MtCmdFwLog2Host()` / `MtUniCmdFwLog2Host()` | scan.c L995, L992, L1058, L1061 | FW log |
| `MtRandom32()` | safe_chn.c L1255 | 硬件随机数 |

### 5.2 操作抽象层（HAL / wlan_ops）

| 函数 | 被调用于 |
|------|----------|
| `wlan_operate_get_cen_ch_1()` | scan.c L191, L226, L431 |
| `wlan_operate_get_bw()` | scan.c L192, L432 |
| `wlan_operate_get_prim_ch()` | scan.c L210, L213, L427 |
| `wlan_operate_set_prim_ch()` | scan.c L222, L430, L1114, L1121 |
| `wlan_operate_get_ht_bw()` / `get_ext_cha()` / `set_ht_bw()` | scan.c L217~L225 |
| `wlan_operate_scan()` | scan.c L1122, L1133 |
| `wlan_config_get_ch_band()` | scan.c L261, safe_chn.c L210 |
| `FirstChannel()` / `NextChannel()` | scan.c L1345, L1347 |
| `IsValidChannel()` | scan.c L963 |
| `CHAN_PropertyCheck()` | scan.c L846 |
| `RadarChannelCheck()` | scan.c L263, L447, L841, L1151 |
| `HcGetBandByWdev()` / `HcGetAutoChCtrl()` / `HcIsRadioAcq()` / `HcCrossChannelCheck()` | 多处 |
| `hc_get_hw_band_idx()` / `hc_get_channel_ctrl()` | safe_chn.c L360, L689, L707 |

### 5.3 MLME/协议处理

| 函数 | 被调用于 |
|------|----------|
| `MlmeAllocateMemory()` / `MlmeFreeMemory()` | scan.c L525, L672 |
| `MlmeEnqueueWithWdev()` | scan.c L1399, L1466 |
| `MgtMacHeaderInitExt()` / `MakeOutgoingFrame()` | scan.c L549, L553 |
| `UpdateBeaconHandler()` | scan.c L276, L290, L463, L479 |
| `RTMPSendNullFrame()` | scan.c L331, L662 |
| `build_*_ie()` 系列 | scan.c L559~L612 |

### 5.4 OS 抽象层

| 函数 | 被调用于 |
|------|----------|
| `NdisMoveMemory` / `NdisZeroMemory` / `NdisFillMemory` / `NdisCopyMemory` | 多处 |
| `NdisAcquireSpinLock` / `NdisReleaseSpinLock` | 多处 |
| `RTMPSetTimer` / `RTMPInitTimer` | scan.c L377, L804, L1081, L1491 |
| `RTMP_OS_COMPLETE` / `RTMP_OS_WAIT_FOR_COMPLETION_TIMEOUT` | scan.c L1586, L1628 |
| `os_alloc_mem` / `os_free_mem` | safe_chn.c L1097, safe_chn.c L1102 |
| `copy_to_user` | scan.c L1823 |
| `MTWF_DBG` / `MTWF_PRINT` | 几乎每函数 |

### 5.5 内部命令队列

| 函数 | 被调用于 |
|------|----------|
| `RTEnqueueInternalCmd()` | safe_chn.c L612, scan.c L1640 |

### 5.6 上层协议通知

| 函数 | 被调用于 |
|------|----------|
| `wapp_send_scan_complete_notification()` | scan.c L303 |
| `wapp_send_event_offchannel_info()` | scan.c L1044 |
| `wapp_send_wsc_scan_complete_notification()` | scan.c L372, L389 |
| `wapp_send_lte_safe_chn_event()` | safe_chn.c L946, L969, L987 |
| `wapp_send_band_status_event()` | safe_chn.c L948, L970, L988 |
| `lppe_send_scan_complete_notification()` | scan.c L306 |
| `RtmpOSWrielessEventSend()` | scan.c L249 |

---

## 6. 汇总表

### 6.1 文件基本统计

| 指标 | scan.c | safe_chn.c | 合计 |
|------|--------|------------|------|
| 总行数 | 1903 | 1292 | 3195 |
| 公共函数 | 20 | 14 | 34 |
| static 函数 | 6 | 22 | 28 |
| 条件编译分支 | 28 | 4 | 32 |
| 有源码函数引用 | ~45 | ~15 | ~60 |

### 6.2 scan.c → safe_chn.c 交叉引用

safe_chn.c 引用 scan.c 中的 `scan_in_run_state()` (L579, L911, L1428) — 这是 scan.c 输出的唯一点。反之，scan.c 不直接引用 safe_chn.c 的任何函数。

### 6.3 调用深度拓扑

```
[A] scan.c 调用链深度拓扑
    ┌──────────────┐
    │ MLME 调度层   │ ← scan_next_channel, scan_find_next_channel
    ├──────────────┤
    │ scan_ch_restore│ ← 信道恢复（含 beacon、事件通知）
    ├──────────────┤
    │ scan_active    │ ← 构建 Probe Request 帧并发送
    ├──────────────┤
    │ 有源码       │ ← wlan_ops, UniCmdMib, MiniportMMRequest
    └──────────────┘

[B] safe_chn.c 调用链深度拓扑
    ┌──────────────────┐
    │ FW Event Handler  │ ← LteSafeChnEventHandle
    ├──────────────────┤
    │ update_safe_chn_db│ ← DB 更新 + bitmask 转换
    ├──────────────────┤
    │ LteSafeChannelChangeProcess │ ← 核心切换决策
    ├──────────────────┤
    │ switch_unsafe_channel │ ← select_safe_channel → rtmp_set_channel
    ├──────────────────┤
    │ 有源码          │ ← hc_*, rtmp_set_channel, EventLteSafeChnHandler
    └──────────────────┘
```

### 6.4 关键有源码分层汇总

| 分层 | 典型函数数量 | 说明 |
|------|-------------|------|
| HAL (wlan_ops) | ~12 个 | `wlan_operate_*`, `Hc*` 系列 |
| Firmware 命令 | ~6 个 | `UniCmd*`, `MtCmd*` |
| 硬件寄存器 | ~3 个 | `Asic*`, `rtmp_set_channel` |
| 协议帧构建 | ~10 个 | `build_*_ie`, `MgtMacHeaderInitExt` |
| OS 抽象层 | ~15 个 | `Ndis*`, `RTMP*`, `os_*` |
| 上层通知 | ~8 个 | `wapp_*`, `lppe_*` |

---

## 7. 重要发现

1. **scan.c 是 scan 框架核心**：提供 `scan_next_channel` 作为主入口，内部依赖 HAL 层做信道切换和帧收发，依赖 FW 命令读 MIB 计数器。

2. **safe_chn.c 独立于 scan.c 运行**：除 `scan_in_run_state()` 外无直接耦合。两个模块通过 `RTEnqueueInternalCmd()` 共享命令队列，由 `LteSafeChannelChangeProcess` 在收到命令后检查 `is_chn_op_state_idle()` 防止与扫描冲突。

3. **信道切换的两条路径**：
   - 扫描路径：`scan_next_channel → wlan_operate_scan()`（扫描临时切换）
   - LTE safe 路径：`switch_unsafe_channel → rtmp_set_channel()`（长期切换）
   - 两者最终都落到**不同的有源码函数**，说明 MTK SDK 区分了"扫描时"和"驻留时"的频道切换路径。

4. `#ifdef MT_DFS_SUPPORT` 是 safe_chn.c 中唯一的二选一逻辑分支，其余都是附加通知/调试。

5. **有源码清晰**：wlan_ops 操作表在 HAL 层（`common/wlan_ops*.c`），寄存器读写在 `chip/` 目录，FW 命令在 `firmware/` 目录——这些目录均不在当前 `common/` 考察范围内。
