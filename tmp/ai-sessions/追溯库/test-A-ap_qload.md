# 调用链追溯报告：`ap_qload.c`

**文件路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
**总行数**: 1055
**编译条件**: 整体包裹在 `#ifdef AP_QLOAD_SUPPORT` 内

---

## 一、模块概述

本文件实现 **QBSS (QBSS Load)** 信道负载信息生成与告警逻辑，符合 IEEE 802.11e 标准。核心职责：

1. **信道利用率计算** — 统计 primary/secondary 信道的忙时（ChannelBusyTime），归一化为 0-255 的利用率值。
2. **QBSS Load IE 生成** — 将负载信息填入 Beacon / Probe Response 帧的 Element ID 11。
3. **负载告警**（条件编译 `QLOAD_FUNC_BUSY_TIME_ALARM`） — 当信道持续忙时超过阈值，自动降带宽至 20MHz 或发起信道切换。

---

## 二、函数清单

### 2.1 全局导出函数（非 `static`，供外部调用）

| 序号 | 函数名 | 行号 | 功能简述 |
|---|---|---|---|
| 1 | `QBSS_LoadInit` | 278 | 初始化 QBSS 负载计算机制 |
| 2 | `QBSS_LoadAlarmReset` | 341 | 重置告警状态与阈值 |
| 3 | `QBSS_LoadAlarmResume` | 370 | 恢复告警功能 |
| 4 | `QBSS_LoadBusyTimeGet` | 420 | 获取平均忙时 |
| 5 | `QBSS_LoadIsAlarmIssued` | 448 | 检查是否有告警发生并清除标志 |
| 6 | `QBSS_LoadIsBusyTimeAccepted` | 478 | 检查忙时是否可接受 |
| 7 | `MakeQBSSLoadIe` | 495 | 构造 QBSS Load IE 并追加到 Beacon 帧 |
| 8 | `QBSS_LoadElementAppend_HSTEST` | 521 | **条件编译** (`CONFIG_HOTSPOT_R2`) — 追加 HS2.0 测试用 QBSS Load IE |
| 9 | `QBSS_LoadElementAppend` | 570 | 追加标准 QBSS Load IE |
| 10 | `update_ap_qload_to_bcn` | 597 | 定时更新 QBSS 负载到 Beacon |
| 11 | `QBSS_LoadUpdate` | 646 | 核心更新函数：计算信道利用率、忙时统计、告警逻辑 |
| 12 | `QBSS_LoadStatusClear` | 898 | 清除某个 wifi_dev 的 QBSS 负载信息 |
| 13 | `Show_QoSLoad_Proc` | 934 | **Procfs** — 显示忙时统计数据 |
| 14 | `Set_QloadClr_Proc` | 985 | **Procfs** — 清除忙时统计数据 |
| 15 | `Set_QloadAlarmTimeThreshold_Proc` | 1015 | **Procfs** — 设置告警时间阈值（百分比） |
| 16 | `Set_QloadAlarmNumThreshold_Proc` | 1043 | **Procfs** — 设置告警次数阈值 |

### 2.2 文件内部静态函数

| 序号 | 函数名 | 行号 | 功能简述 |
|---|---|---|---|
| S1 | `QBSS_LoadAlarmSuspend` | 395 | 挂起告警功能 |
| S2 | `QBSS_LoadAlarm` | 114 | **条件编译** — 处理告警：降带宽或切换信道 |
| S3 | `QBSS_LoadAlarmBusyTimeThresholdReset` | 249 | **条件编译** — 重新计算忙时阈值（μs） |

---

## 三、完整调用链分析

### 3.1 初始化链路

```
外部调用者
    │
    ▼
QBSS_LoadInit(pAd)                        [L278]
    │
    ├── HcGetQloadCtrlByRf(pAd, rfic)      [L290]  获取 RF 对应的 QLOAD_CTRL
    │
    ├── AsicSetChBusyStat(pAd, TRUE)        [L301]  开启 ASIC 级信道忙统计
    │
    ├── NdisZeroMemory()                    [L309-310] 清零忙时统计数组
    │
    └── QBSS_LoadAlarmReset(pAd)            [L318]
         │
         ├── HcGetQloadCtrl(pAd)            [L345]
         │
         └── QBSS_LoadAlarmBusyTimeThresholdReset(pAd, BeaconPeriod) [L351]
              │
              └── HcGetQloadCtrl(pAd)       [L253]
```

### 3.2 定时更新链路（Beacon 周期调用）

```
update_ap_qload_to_bcn(pAd)                [L597]   →  每 TBTT 由上层定时器调用
    │
    ├── HcGetQloadCtrl(pAd)                 [L603]
    │
    ├── NdisGetSystemUpTime(&UpTime)         [L605]
    │
    └── QBSS_LoadUpdate(pAd, UpTime)         [L606]   → 核心更新
         │
         ├── HcGetQloadCtrl(pAd)             [L662]
         ├── HcGetAutoChCtrl(pAd)            [L668]  条件: ACS_CTCC_SUPPORT || OCE_SUPPORT
         │
         ├── [TimePeriod 重新计算]            [L692-707]
         │    └── QBSS_LoadAlarmBusyTimeThresholdReset(pAd, TimePeriod)  [L703]  如果时间周期变化
         │
         ├── [Secondary 信道忙时统计]         [L712-761]
         │    ├── hc_radio_query_by_wdev()    [L716]
         │    ├── scan_in_run_state()          [L722]  条件: OFFCHANNEL_SCAN_FEATURE
         │    └── [更新 QloadBusyCountSec[]]   [L739-747]  条件: QLOAD_FUNC_BUSY_TIME_STATS
         │
         ├── [Primary 信道忙时统计]           [L764-792]
         │    ├── 从 OneSecMibBucket 读数
         │    └── [更新 QloadBusyCountPri[]]   [L771-780]  条件: QLOAD_FUNC_BUSY_TIME_STATS
         │
         ├── [积累并归一化信道利用率]          [L793-832]
         │    ├── ChanUtil = (ChanUtilNu * 255) / (BeaconInt * 1000000)
         │    └── [UpdateBeaconHandler()]       [L829]  条件: OCE_SUPPORT && SameChanUtil 变化
         │
         └── [告警检查 & 触发]                [L834-880]  条件: QLOAD_FUNC_BUSY_TIME_ALARM
              │
              └── QBSS_LoadAlarm(pAd)          [L873]  当 FlgIsAlarmNeeded == TRUE
                   │
                   ├── HcGetQloadCtrl(pAd)     [L117]
                   ├── hc_is_sw_sta_enable()   [L131]  条件: SW_CONNECT_SUPPORT
                   ├── QBSS_LoadAlarmSuspend   [L128]  先挂起告警防止重入
                   │
                   ├── [路径A：降带宽至 20MHz]  [L137-218]
                   │    ├── wlan_operate_get_ext_cha(wdev)
                   │    ├── wlan_operate_get_ht_bw(wdev)
                   │    ├── wlan_config_get_ch_band(wdev)
                   │    ├── entry_get(pAd, StaId)      遍历 MAC 表
                   │    ├── IS_ENTRY_CLIENT(pEntry)
                   │    ├── RTMPSendWirelessEvent()     发送无线事件
                   │    ├── MlmeAllocateMemory()        分配 MLME 内存
                   │    ├── MgtMacHeaderInit()          初始化 Deauth 帧头
                   │    ├── MakeOutgoingFrame()         构造 Deauth 帧
                   │    ├── MiniportMMRequest()         发送 Deauth
                   │    ├── MlmeFreeMemory()            释放内存
                   │    ├── wapp_handle_sta_disassoc()  条件: MAP_R2
                   │    ├── mac_entry_delete()          删除客户端
                   │    ├── wlan_operate_set_ht_bw()    设置为 20MHz
                   │    ├── QBSS_LoadAlarmResume(pAd)   [L218]  恢复告警
                   │    └── pQloadCtrl->FlgQloadAlarm = TRUE
                   │
                   └── [路径B：跳信道]                 [L222-228]
                        └── RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...)
```

### 3.3 Beacon IE 组装链路

```
外部调用者 (Beacon/ProbeResp 构建)
    │
    ▼
MakeQBSSLoadIe(pAd, wdev, pMbss, apidx, pFrameLen, pFrame)    [L495]
    │
    ├── hc_get_qload_by_wdev(wdev)          [L506]  获取 wdev 对应的 QLOAD_CTRL
    │
    ├── [CONFIG_HOTSPOT_R2]                  [L510-514]
    │    ├── 如果 QLoadTestEnable == 1:
    │    │    └── QBSS_LoadElementAppend_HSTEST(pAd, buf, apidx)   [L511]
    │    │         ├── HcGetQloadCtrl(pAd)    [L528]
    │    │         ├── le2cpu16()             [L541-544]
    │    │         └── MakeOutgoingFrame()    [L546]
    │    │
    │    └── 如果 QLoadTestEnable == 0:
    │         └── QBSS_LoadElementAppend(pAd, buf, pQloadCtrl, apidx)  [L514]
    │              ├── le2cpu16()             [L585, L588]
    │              └── MakeOutgoingFrame()    [L591]
    │
    └── [无 CONFIG_HOTSPOT_R2]               直接调用
         └── QBSS_LoadElementAppend(pAd, buf, pQloadCtrl, apidx)
```

### 3.4 Procfs 命令链路

```
Set_QloadAlarmTimeThreshold_Proc(pAd, Arg)   [L1015]
    ├── HcGetQloadCtrl(pAd)                   [L1018]
    ├── os_str_tol(Arg, 0, 10)                [L1020]  字符串 → 数值
    └── QBSS_LoadAlarmReset(pAd)              [L1021]  重置阈值

Set_QloadAlarmNumThreshold_Proc(pAd, Arg)    [L1043]
    ├── HcGetQloadCtrl(pAd)                   [L1046]
    └── os_str_tol(Arg, 0, 10)                [L1048]

Set_QloadClr_Proc(pAd, arg)                   [L985]
    └── for each wdev:
         └── QBSS_LoadStatusClear(wdev)       [L993]
              └── hc_get_qload_by_wdev(wdev)  [L900]

Show_QoSLoad_Proc(pAd, arg)                   [L934]
    ├── HcGetQloadCtrl(pAd)                   [L939]
    └── MTWF_PRINT(...) 循环打印 Pri/Sec 统计
```

### 3.5 辅助查询链路

```
QBSS_LoadBusyTimeGet(pAd)                    [L420]
    └── HcGetQloadCtrl(pAd)                   [L423]
    └── 返回 QloadChanUtilTotal / QloadChanUtilBeaconCnt

QBSS_LoadIsAlarmIssued(pAd)                  [L448]
    └── HcGetQloadCtrl(pAd)                   [L452]
    └── 返回并清除 FlgQloadAlarm

QBSS_LoadIsBusyTimeAccepted(pAd, BusyTime)   [L478]
    └── HcGetQloadCtrl(pAd)                   [L483]
    └── 比较 BusyTime >= QloadBusyTimeThreshold
```

---

## 四、汇总调用关系图（文本式）

```
update_ap_qload_to_bcn()
  └─ QBSS_LoadUpdate()
       ├─ QBSS_LoadAlarmBusyTimeThresholdReset()          [条件 QLOAD_FUNC_BUSY_TIME_ALARM]
       └─ QBSS_LoadAlarm()                                [条件 QLOAD_FUNC_BUSY_TIME_ALARM]
            ├─ QBSS_LoadAlarmSuspend()
            └─ QBSS_LoadAlarmResume()

QBSS_LoadInit()
  └─ QBSS_LoadAlarmReset()
       └─ QBSS_LoadAlarmBusyTimeThresholdReset()

Set_QloadAlarmTimeThreshold_Proc()            [procfs 写接口]
  └─ QBSS_LoadAlarmReset()
       └─ QBSS_LoadAlarmBusyTimeThresholdReset()

MakeQBSSLoadIe()
  ├─ QBSS_LoadElementAppend_HSTEST()          [条件 CONFIG_HOTSPOT_R2]
  └─ QBSS_LoadElementAppend()

Set_QloadClr_Proc()                           [procfs 写接口]
  └─ QBSS_LoadStatusClear()                   [逐 wdev 调用]
```

---

## 五、跨文件外部依赖（被调用的外部接口）

| 外部函数 | 在本文本中的使用位置 | 所属模块推测 |
|---|---|---|
| `HcGetQloadCtrl(pAd)` | L117, L253, L345, L374, L399, L423, L452, L483, L528, L603, L662, L939, L1018, L1046 | `hc_` 系列 — 无线主机控制抽象层 |
| `HcGetQloadCtrlByRf(pAd, rfic)` | L290 | 同上，按 RF 索引 |
| `hc_get_qload_by_wdev(wdev)` | L506, L900 | 同上，按 wifi_dev 索引 |
| `HcGetAutoChCtrl(pAd)` | L668 | 自动信道控制 |
| `hc_radio_query_by_wdev(wdev, &oper)` | L716 | 无线射频查询 |
| `hc_is_sw_sta_enable(pAd)` | L131 | 软件 STA 模式检测 |
| `AsicSetChBusyStat(pAd, enable)` | L301 | ASIC 层信道忙统计使能 |
| `NdisGetSystemUpTime(&t)` | L605 | 系统时间戳 |
| `NdisZeroMemory(ptr, sz)` | L309-310, L905-906 | 内存清零 |
| `RTMPSendWirelessEvent(...)` | L172 | 无线事件通知 |
| `MlmeAllocateMemory / MlmeFreeMemory` | L180, L200 | MLME 层内存管理 |
| `MgtMacHeaderInit(...)` | L191 | 管理帧头部初始化 |
| `MakeOutgoingFrame(...)` | L195, L546, L591 | 帧构造器 |
| `MiniportMMRequest(...)` | L199 | 发送管理帧 |
| `mac_entry_delete(pAd, pEntry, TRUE)` | L209 | MAC 表项删除 |
| `entry_get(pAd, StaId)` | L153 | MAC 表项查询 |
| `wlan_operate_get_ext_cha / get_ht_bw / set_ht_bw` | L139-140, L215 | HT 带宽操作 |
| `wlan_config_get_ch_band(wdev)` | L144 | 信道频段查询 |
| `RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...)` | L227 | 内核命令队列 |
| `UpdateBeaconHandler(pAd, wdev, reason)` | L615, L829 | Beacon 更新通知 |
| `le2cpu16(val)` | L541-544, L585, L588 | 字节序转换 |
| `os_str_tol(Arg, 0, 10)` | L1020, L1048 | 字符串转整数 |
| `scan_in_run_state(pAd, NULL)` | L722 | 扫描状态检测 |
| `wapp_handle_sta_disassoc(...)` | L207 | MAP R2 关联的 STA 解关联处理 |
| `IS_MAP_ENABLE / IS_MAP_R2_ENABLE` | L206 | MAP 功能宏 |
| `IS_OCE_ENABLE(wdev)` | L806, L828 | OCE 功能宏 |
| `IS_RRM_ENABLE(wdev)` | L287 | RRM 功能宏 |
| `MTWF_DBG(...)` | 多处 | 调试日志宏 |
| `MTWF_PRINT(...)` | 多处 | 用户态打印宏 |

---

## 六、条件编译路径总结

| 宏 | 影响范围 | 作用 |
|---|---|---|
| `AP_QLOAD_SUPPORT` | 整个文件 | 文件级编译开关 |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | 告警函数族 | `QBSS_LoadAlarm`, `QBSS_LoadAlarmBusyTimeThresholdReset`, `QBSS_LoadAlarmReset`, `QBSS_LoadAlarmResume`, `QBSS_LoadAlarmSuspend` 及告警检查逻辑 |
| `QLOAD_FUNC_BUSY_TIME_STATS` | `Show_QoSLoad_Proc` 及统计数组 | 忙时直方图统计 |
| `CONFIG_HOTSPOT_R2` | `QBSS_LoadElementAppend_HSTEST` | HS2.0 测试负载 IE |
| `DOT11_N_SUPPORT / DOT11N_DRAFT3` | 告警处理中带宽相关逻辑 | 20/40 带宽判定与控制 |
| `SW_CONNECT_SUPPORT` | 告警中软件 STA 跳过 | 软件 STA 不断开 |
| `MAP_R2` | 告警中 MAP 关联处理 | MAP R2 STA 解关联通知 |
| `OFFCHANNEL_SCAN_FEATURE` | `QBSS_LoadUpdate` | 离信道扫描期间跳过辅信道忙检查 |
| `ACS_CTCC_SUPPORT` | `QBSS_LoadUpdate` | 中国电信 ACS 自动信道选择 |
| `OCE_SUPPORT` | `QBSS_LoadUpdate` | OCE 优化信道利用率上报 |
| `DOT11K_RRM_SUPPORT` | `QBSS_LoadInit` | RRM 使能时也允许 QBSS 负载 |

---

## 七、数据流概要

```
ASIC 硬件寄存器
    │  (ChannelBusyTime)
    ▼
OneSecMibBucket (每秒钟的 MIB 桶)
    │
    ▼
QBSS_LoadUpdate()
    │  QloadChanUtilTotal += BusyTime
    │  QloadChanUtilTotalCcaNavTx += BusyTimeCcaNavTx
    │
    ├── 每 QloadChanUtilBeaconInt 个 TBTT 归一化:
    │    ChanUtil = (total * 255) / (BeaconInt * 1000000)  →  写入 QloadChanUtil / QloadChanUtilCcaNavTx
    │
    ├── [告警通道]
    │    BusyTime ≥ QloadBusyTimeThreshold  持续 QloadAlarmBusyNumThreshold 次
    │    → QBSS_LoadAlarm() → 降带宽 或 切换信道
    │
    └── [IE 输出通道]
         MakeQBSSLoadIe()
           → QBSS_LoadElementAppend()
             → 将 StationCount, ChanUtil, AvalAdmCap 填入 Beacon/ProbeResp
```

---

*报告生成日期: 2026-07-12*
*工具: kimi-code CLI · Read-only 追溯*
