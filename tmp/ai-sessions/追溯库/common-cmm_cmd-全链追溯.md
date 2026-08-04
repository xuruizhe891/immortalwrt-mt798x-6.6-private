# 全链追溯报告：`cmm_cmd.c`（1031行）

## 追溯信息

| 项目 | 内容 |
|------|------|
| 文件 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_cmd.c` |
| 行数 | 1031行 |
| 所属模块 | `mt_wifi` 内核驱动 -> `mt7990_ap.ko` |
| 构建引用 | `common/rules.mk` -> `obj_common += $(COMMON_PATH)/cmm_cmd.o` |
| 包含头 | `#include "rt_config.h"`（该头文件是 SDK 配置中枢，包含所有子模块接口声明） |

---

## 一、文件内部结构总览

```
行号范围        内容                          条件编译守卫
───────        ─────                         ────────────
  1-33         License / 注释 / `#include`
 34-61         cmdq_starv_timeout_handle()     `#ifdef DBG_STARVATION`
 49-60         cmdq_starv_block_init()        `#ifdef DBG_STARVATION`
 79-86         RTInitializeCmdQ()              ─（无条件）
104-117        RTThreadDequeueCmd()            ─（无条件）
135-202        RTEnqueueInternalCmd()          ─（无条件）
212-228        SetPortSecuredHdlr()            `#ifdef CONFIG_STA_SUPPORT`
235-295        MBO_Send_Disassoc()             `#ifdef CONFIG_AP_SUPPORT` + `#ifdef MBO_SUPPORT`
297-318        BssTerminate()                  `#ifdef CONFIG_AP_SUPPORT` + `#ifdef MBO_SUPPORT`
320-329        _802_11_CounterMeasureHdlr()     `#ifdef CONFIG_AP_SUPPORT`
332-355        UpdteMaxRA()                    `#if defined(RACTRL_LIMIT_MAX_PHY_RATE) || defined(CONFIG_RA_PHY_RATE_SUPPORT)`
359-373        ApSoftReStart()                 `#ifdef CONFIG_AP_SUPPORT`
377-390        CmdMlmeRstStateMacHandler()      `#ifdef APCLI_SUPPORT` + `#ifdef WSC_INCLUDED`
392-428        ApCliPbcApFoundHandler()         `#ifdef APCLI_SUPPORT` + `#ifdef WSC_INCLUDED`
430-442        ApCliSetChannel()                `#ifdef APCLI_SUPPORT` + `#ifdef WSC_INCLUDED`
444-473        CmdApCliIfDown()                 `#ifdef APCLI_SUPPORT`
476-486        CmdWscApCliLinkDown()            `#ifdef WSC_AP_SUPPORT`
494-502        SetPSMBitHdlr()                  `#ifdef CONFIG_STA_SUPPORT`
504-508        QkeriodicExecutHdlr()            `#ifdef CONFIG_STA_SUPPORT`
513-544        ChannelRescanHdlr()              `#ifdef CONFIG_AP_SUPPORT`
549-553        RegHintHdlr()                    `#ifdef LINUX` + `#ifdef RT_CFG80211_SUPPORT`
555-559        RegHint11DHdlr()                 `#ifdef LINUX` + `#ifdef RT_CFG80211_SUPPORT`
561-565        RT_Mac80211_ScanEnd()            `#ifdef LINUX` + `#ifdef RT_CFG80211_SUPPORT`
567-574        RT_Mac80211_ConnResultInfom()    `#ifdef LINUX` + `#ifdef RT_CFG80211_SUPPORT`
579-600        sta_deauth_act_handle()          `#ifdef CONFIG_STA_SUPPORT`
604-643        sta_deassoc_act_handle()          `#ifdef CONFIG_STA_SUPPORT`
648-664        MldApReconfigHandler()           `#ifdef DOT11_EHT_BE`
666-677        MldApAt2lmToHandler()            `#ifdef DOT11_EHT_BE`
681-687        类型定义: CMDHdlr / MT_CMD_TABL_T   ─（无条件）
689-779        CMDHdlrTable[] 命令分发表        多条件守卫（见下文）
781-806        ValidCMD()                       ─（无条件）
809-872        CMDHandler()                     ─（无条件）
874-882        RtmpCmdQExit()                   ─（无条件）
884-895        RtmpCmdQInit()                   ─（无条件）
910-971        RtmpMgmtTaskInit()               ─（无条件）
987-1030       RtmpMgmtTaskExit()               ─（无条件）
```

---

## 二、调用链逐层追溯

### 2.1 命令队列核心路径

```
RTEnqueueInternalCmd()                    ← 外部模块调用入口 (cmm_cmd.c:135)
  ├── os_alloc_mem()                      ← OS 抽象层（rt_os_util.c / os abstraction）
  ├── NdisZeroMemory()                    ← NDIS 兼容层
  ├── NdisMoveMemory()                    ← NDIS 兼容层
  ├── RTMP_SPIN_LOCK_IRQSAVE()            ← 加锁宏
  ├── EnqueueCmd()                        ← 宏 (cmm_cmd.h:63)，操作 cmdq 链表
  │   ├── cmdq->head = cmdqelmt
  │   ├── cmdq->tail->next = cmdqelmt
  │   └── cmdq->size++
  ├── RTCMDUp()                           → 唤醒 cmdQ 内核线程
  └── RTMP_SPIN_UNLOCK_IRQRESTORE()
```

### 2.2 管理任务生命周期

```
RtmpMgmtTaskInit()                        ← 模块初始化入口 (cmm_cmd.c:910)
  ├── hc_get_hw_band_idx()                → hw_ctrl 层
  ├── [RTMP_TIMER_TASK_SUPPORT]
  │   ├── RtmpTimerQInit()                → common/rtmp_timer.c
  │   ├── RTMP_OS_TASK_INIT()             → OS 抽象层
  │   └── RtmpOSTaskAttach(..., RtmpTimerQThread, ...)  → OS 抽象层
  ├── RtmpCmdQInit()                      → 当前文件:884
  │   ├── NdisAllocateSpinLock()
  │   ├── RTInitializeCmdQ()
  │   └── [DBG_STARVATION] cmdq_starv_block_init()
  ├── RTMP_OS_TASK_INIT()
  └── RtmpOSTaskAttach(..., hif_cmd_thread, ...)    → hif/hdev_ctrl.c

RtmpMgmtTaskExit()                        ← 模块卸载入口 (cmm_cmd.c:987)
  ├── RtmpCmdQExit()                      → 当前文件:874
  │   └── [DBG_STARVATION] unregister_starv_block()
  ├── RtmpOSTaskKill()                    → 终止 cmdQ 内核线程
  ├── [RTMP_TIMER_TASK_SUPPORT]
  │   ├── RtmpTimerQExit()
  │   └── RtmpOSTaskKill()                → 终止 timerQ 内核线程
  └── [WSC_INCLUDED] WscThreadExit()
```

### 2.3 命令调度循环

```
hif_cmd_thread()                          ← hif/hdev_ctrl.c（线程入口）
  └── CMDHandler()                        → 当前文件:809
      ├── NdisAcquireSpinLock() / NdisReleaseSpinLock()
      ├── RTThreadDequeueCmd()             → 当前文件:104
      ├── ValidCMD()                       → 当前文件:781（查 CMDHdlrTable）
      │   └── CMDHdlrTable[] (689-779)     → 命令 ID → 函数指针映射表
      └── Handler(pAd, cmdqelmt)           → 分发到具体 handler（见 2.4）
```

### 2.4 CMDHdlrTable 命令分发表完整追溯

每个表项标注：命令ID → Handler → Handler内部调用 → 被调用方所在文件（[模块路径]）

| 命令ID | Handler | 内部调用链 | 被调用方 |
|--------|---------|-----------|---------|
| `CMDTHREAD_SET_PSM_BIT` | `SetPSMBitHdlr` | → `MlmeSetPsmBit()` | `[CONFIG_STA]` → `common/mlme.c` |
| `CMDTHREAD_QKERIODIC_EXECUT` | `QkeriodicExecutHdlr` | → `StaQuickResponeForRateUpExec()` | `[CONFIG_STA]` → `sta/sta_cfg.c` |
| `CMDTHREAD_SET_PORT_SECURED` | `SetPortSecuredHdlr` | → `wdev_search_by_address()` → `STA_PORT_SECURED_BY_WDEV()` | `[CONFIG_STA]` → `common/wdev.c` / `sta/sta.h` |
| `CMDTHREAD_CHAN_RESCAN` | `ChannelRescanHdlr` | → `HcGetAutoChCtrl()` → `APAutoSelectChannel()` → `APStop()` / `APStartUp()` | `[CONFIG_AP]` → `hw_ctrl/cmm_chip_mt.c` / `ap/ap.c` |
| `CMDTHREAD_802_11_COUNTER_MEASURE` | `_802_11_CounterMeasureHdlr` | → `HandleCounterMeasure()` | `[CONFIG_AP]` → `common/security/cmm_wpa.c` |
| `CMDTHREAD_AP_RESTART` | `ApSoftReStart` | → `APStop()` / `APStartUp()` | `[CONFIG_AP]` → `ap/ap.c` |
| `CMDTHREAD_APCLI_IF_DOWN` | `CmdApCliIfDown` | → `ApCliIfDown()` | `[APCLI_SUPPORT]` → `ap/ap_repeater.c` |
| `CMDTHREAD_APCLI_PBC_TIMEOUT` | `ApCliSetChannel` | → `rtmp_set_channel()` | `[WSC_INCLUDED]` → `common/mlme.c` |
| `CMDTHREAD_APCLI_PBC_AP_FOUND` | `ApCliPbcApFoundHandler` | → `rtmp_set_channel()` → `ApCliIfDown()` | `[WSC_INCLUDED]` → `common/mlme.c` / `ap/ap_repeater.c` |
| `CMDTHREAD_MLME_RESET_STATE_MACHINE` | `CmdMlmeRstStateMacHandler` | → `RTMP_MLME_RESET_STATE_MACHINE()` → `MlmeRestartStateMachine()` | `[WSC_INCLUDED]` → `common/mlme.c` |
| `CMDTHREAD_WSC_APCLI_LINK_DOWN` | `CmdWscApCliLinkDown` | → `WscApCliLinkDownById()` | `[WSC_AP_SUPPORT]` → `feature/wps/wsc.c` |
| `CMDTHREAD_REG_HINT` | `RegHintHdlr` | → `RT_CFG80211_CRDA_REG_HINT()` | `[CFG80211]` → `os/linux/cfg80211/` |
| `CMDTHREAD_REG_HINT_11D` | `RegHint11DHdlr` | → `RT_CFG80211_CRDA_REG_HINT11D()` | `[CFG80211]` → `os/linux/cfg80211/` |
| `CMDTHREAD_SCAN_END` | `RT_Mac80211_ScanEnd` | → `RT_CFG80211_SCAN_END()` | `[CFG80211]` → `os/linux/cfg80211/` |
| `CMDTHREAD_CONNECT_RESULT_INFORM` | `RT_Mac80211_ConnResultInfom` | → `CFG80211_CONN_RESULT_INFORM()` | `[CFG80211]` → `os/linux/cfg80211/` |
| `CMDTHRED_PHY_ICS_DUMP_RAW_DATA` | `PhyIcsRawDataHandler` | （PHY ICS 外部接口） | `[PHY_ICS_SUPPORT]` → **有源码** |
| `CMDTHRED_WIFISPECTRUM_DUMP_RAW_DATA` | `WifiSpectrumRawDataHandler` | （频谱分析接口） | `[WIFI_SPECTRUM_SUPPORT]` → **有源码** |
| `CMDTHRED_ICAP_DUMP_RAW_DATA` | `ICapRawDataHandler` | （内部捕获接口） | `[INTERNAL_CAPTURE_SUPPORT]` → **有源码** |
| `CMDTHRED_PRECAL_TXLPF` | `PreCalTxLPFStoreProcHandler` | （预校准接口） | `[RLM_CAL_CACHE_SUPPORT]` → **有源码** |
| `CMDTHRED_PRECAL_TXIQ` | `PreCalTxIQStoreProcHandler` | （预校准接口） | 同上 → **有源码** |
| `CMDTHRED_PRECAL_TXDC` | `PreCalTxDCStoreProcHandler` | （预校准接口） | 同上 → **有源码** |
| `CMDTHRED_PRECAL_RXFI` | `PreCalRxFIStoreProcHandler` | （预校准接口） | 同上 → **有源码** |
| `CMDTHRED_PRECAL_RXFD` | `PreCalRxFDStoreProcHandler` | （预校准接口） | 同上 → **有源码** |
| `CMDTHRED_DOT11H_SWITCH_CHANNEL` | `Dot11HCntDownTimeoutAction` | → DFS/频谱管理 | `[CONFIG_AP]` → 模块内部 |
| `CMDTHRED_DFS_CAC_TIMEOUT` | `DfsChannelSwitchTimeoutAction` | → DFS | `[MT_DFS_SUPPORT]` → **有源码** |
| `CMDTHRED_DFS_RADAR_DETECTED_SW_CH` | `DfsSwitchChAfterRadarDetected` | → DFS | `[MT_DFS_SUPPORT]` → **有源码** |
| `CMDTHRED_DFS_AP_RESTART` | `DfsAPRestart` | → DFS | `[MT_DFS_SUPPORT]` → **有源码** |
| `CMDTHRED_STA_DEAUTH_ACT` | `sta_deauth_act_handle` | → `wdev_search_by_address()` → `GetStaCfgByWdev()` → `cntl_disconnect_request()` | `[CONFIG_STA]` → `common/fsm/sta_mgmt_cntl.c` |
| `CMDTHRED_STA_DEASSOC_ACT` | `sta_deassoc_act_handle` | → `wdev_search_by_address()` → `GetStaCfgByWdev()` → `cntl_disconnect_request()` | `[CONFIG_STA]` → `common/fsm/sta_mgmt_cntl.c` |
| `CMDTHRED_FW_LOG_OPEN_CLOSE_FILE` | `fw_log_open_close_file` | → FW 日志 | `[FW_LOG_DUMP]` → **有源码** |
| `CMDTHRED_FW_LOG_TO_FILE` | `fw_log_write_file` | → FW 日志 | `[FW_LOG_DUMP]` → **有源码** |
| `CMDTHRED_FW_LOG_ALLOC_MEMORY` | `fw_log_alloc_memory` | → FW 日志 | `[FW_LOG_DUMP]` → **有源码** |
| `CMDTHRED_FW_LOG_TO_MEMORY` | `fw_log_write_memory` | → FW 日志 | `[FW_LOG_DUMP]` → **有源码** |
| `CMDTHREAD_BSS_TERM` | `BssTerminate` | → `MBO_Send_Disassoc()` → `APStop()` | `[MBO_SUPPORT]` → 当前文件 + `ap/ap.c` |
| `CMDTHREAD_UPDATE_MAXRA` | `UpdteMaxRA` | → `tr_entry_get()` → `AsicStaRecUpdate()` → `WifiSysRaInit()` | `[RA_PHY_RATE]` → `hw_ctrl/cmm_asic.c` / `hw_ctrl/phy/rate_ctrl/ra_ctrl_mt_drv.c` |
| `CMDTHREAD_LTE_SAFE_CHN_CHG` | `LteSafeChannelChangeProcess` | → LTE/WiFi 共存 | `[WIFI_MD_COEX_SUPPORT]` → **有源码** |
| `CMDTHREAD_APCLI_MLO_CSA_SWITCH_CHANNEL` | `ApcliMloCsaSwitchChannelHandler` | → MLO CSA | 无条件 → `common/mlme.c` 附近 |
| `CMDTHREAD_DROP_RADAR_EVENT` | `DropRadarEventHandler` | → 雷达事件丢弃 | `[MT_DFS_SUPPORT]` → **有源码** |
| `CMDTHREAD_MLD_RECONFIG_TIMEOUT` | `MldApReconfigHandler` | → `eht_ap_mld_exec_link_reconfiguration()` | `[DOT11_EHT_BE]` → `ap/ap.c` / `include/eht.h` |
| `CMDTHREAD_MLD_AT2LM_TIMEOUT` | `MldApAt2lmToHandler` | → `at2lm_tsf_expiry()` | `[DOT11_EHT_BE]` → **有源码**（声明于 eht.h） |
| `CMDTHREAD_BSS_RECONF_SM` | `MBSS_Reconfig_SM_Handler` | → BSS 重配置状态机 | 无条件 → `hw_ctrl` 层 |
| `CMDTHREAD_FORCE_SCAN_STOP` | `scan_stop_handle` | → 扫描停止 | 无条件 → `common/scan.c` |
| `CMDTHREAD_LAST_BCN_TX_SWITCH_CHANNEL` | `LastBcnTxChannelSwitch` | → 零丢包信道切换 | `[ZERO_PKT_LOSS_SUPPORT]` → **有源码** |
| `CMDTHREAD_DISABLE_ZERO_LOSS_STA_TRAFFIC` | `DisableZeroLossStaTraffic` | → 零丢包流量控制 | `[ZERO_PKT_LOSS_SUPPORT]` → **有源码** |

---

## 三、条件编译全分支矩阵

### 3.1 本文件使用的条件符

| 条件宏 | 位置（行号） | 控制内容 |
|--------|-------------|---------|
| `DBG_STARVATION` | 34, 49, 181, 856, 878, 892 | 命令队列饥饿调试 |
| `CONFIG_STA_SUPPORT` | 212, 493, 504, 578, 692, 745 | STA 模式命令处理 |
| `CONFIG_AP_SUPPORT` | 233, 320, 490, 512, 698, 737 | AP 模式命令处理 |
| `MBO_SUPPORT` | 234, 755 | MBO 关联终止 |
| `APCLI_SUPPORT` | 375, 488, 702 | AP Client 中继 |
| `WSC_INCLUDED` | 376, 704, 966, 1027 | WSC/WPS 功能 |
| `WSC_AP_SUPPORT` | 475, 709 | WSC AP 侧 |
| `RACTRL_LIMIT_MAX_PHY_RATE` / `CONFIG_RA_PHY_RATE_SUPPORT` | 331, 758 | 最大速率控制 |
| `LINUX` | 547, 576, 715 | Linux 平台 |
| `RT_CFG80211_SUPPORT` | 548, 575, 715 | cfg80211 接口 |
| `MAC_REPEATER_SUPPORT` | 607, 622 | MAC 层中继 |
| `DOT11_EHT_BE` | 647, 679, 768 | EHT/BE（Wi-Fi 7）特性 |
| `PHY_ICS_SUPPORT` | 721 | PHY 内部捕获 |
| `WIFI_SPECTRUM_SUPPORT` | 724 | 频谱分析 |
| `INTERNAL_CAPTURE_SUPPORT` | 727 | 内部捕获 |
| `RLM_CAL_CACHE_SUPPORT` / `PRE_CAL_TRX_SET2_SUPPORT` | 730, 736 | 预校准缓存 |
| `MT_DFS_SUPPORT` | 740, 765 | DFS 雷达检测 |
| `FW_LOG_DUMP` | 749 | FW 日志导出 |
| `WIFI_MD_COEX_SUPPORT` | 761 | LTE/WiFi 共存 |
| `ZERO_PKT_LOSS_SUPPORT` | 774 | 零丢包切换 |
| `CONFIG_MAP_SUPPORT` | 448, 454, 466 | EasyMesh MAP |
| `FT_R1KH_KEEP` | 303 | FT 快速漫游 |
| `RTMP_TIMER_TASK_SUPPORT` | 925, 1013 | 独立 Timer 内核线程 |

### 3.2 分支嵌套树

```
无条件入口层:
  RTInitializeCmdQ / RTThreadDequeueCmd / RTEnqueueInternalCmd
  ValidCMD / CMDHandler / RtmpCmdQInit / RtmpCmdQExit
  RtmpMgmtTaskInit / RtmpMgmtTaskExit

STA 分支    ─┬─ SetPSMBitHdlr          → MlmeSetPsmBit           (common/mlme.c)
             ├─ QkeriodicExecutHdlr    → StaQuickResponeForRateUp(sta/sta_cfg.c)
             ├─ SetPortSecuredHdlr     → wdev_search_by_address  (common/wdev.c)
             ├─ sta_deauth_act_handle  → cntl_disconnect_request (fsm/sta_mgmt_cntl.c)
             └─ sta_deassoc_act_handle → cntl_disconnect_request (fsm/sta_mgmt_cntl.c)

AP 分支      ─┬─ ChannelRescanHdlr     → APAutoSelectChannel+APStop/Start (ap/ap.c)
              ├─ _802_11_CounterMeasure → HandleCounterMeasure   (security/cmm_wpa.c)
              ├─ ApSoftReStart          → APStop/APStartUp       (ap/ap.c)
              ├─ MBO_Send_Disassoc      → MiniportMMRequest      (ap/ap.c → 有源码)
              ├─ BssTerminate           → MBO_Send_Disassoc+APStop
              └─ [MBO] / [APCLI] / [WSC] / [DFS] / [EHT] 等子分支

cfg80211 分支 ─┬─ RegHintHdlr           → RT_CFG80211_CRDA_REG_HINT
               ├─ RegHint11DHdlr        → RT_CFG80211_CRDA_REG_HINT11D
               ├─ RT_Mac80211_ScanEnd   → RT_CFG80211_SCAN_END
               └─ RT_Mac80211_ConnResult→ CFG80211_CONN_RESULT_INFORM

EHT/BE 分支   ─┬─ MldApReconfigHandler  → eht_ap_mld_exec_link_reconfiguration (有源码)
               └─ MldApAt2lmToHandler   → at2lm_tsf_expiry       (有源码)

预校准分支    ─── PreCal*StoreProcHandler (RLM_CAL_CACHE/PRE_CAL_TRX_SET2 → 有源码)

零丢包分支    ─── LastBcnTxChannelSwitch / DisableZeroLossStaTraffic (有源码)

FW日志分支    ─── fw_log_* 系列 (FW_LOG_DUMP → 有源码)
```

---

## 四、有源码分析

### 4.1 有源码识别标准

根据以下特征判断调用是否跨入闭源区域：

1. **函数在 `.c` 源文件中无定义**，仅在 `.h` 头文件中 `extern` 声明
2. **函数名含有芯片特定前缀**（如 `Asic*`, `HwCtrl*`, `hif_*`），实现位于硬件抽象层
3. **调用了预构建目标文件**（`dl/` 中 `mt79xx_*obj.tar.xz`、`bin/` 中 firmware blob）
4. **函数属于 `chip/`、`hif/`、`hw_ctrl/phy/` 中的硬件操作层**，部分为 `wlan_hwifi` 模块

### 4.2 确定的有源码调用点

| 文件行 | 调用语句 | 被调用方 | 闭源证据 |
|--------|---------|---------|---------|
| `cmm_cmd.c:289` | `MiniportMMRequest()` | AP 发送管理帧 | 定义在 `ap/ap.c` 但进一步调用硬件接口 |
| `cmm_cmd.c:347` | `AsicStaRecUpdate()` | ASIC STA 记录同步 | 声明 `include/hw_ctrl/cmm_asic.h`，实现无 `.c` 源（经过 `hw_ctrl_ops_v*.c` 间接调用） |
| `cmm_cmd.c:348` | `WifiSysRaInit()` | 速率自适应初始化 | `common/wifi_sys_info.c` 有定义，但调硬件回调 |
| `cmm_cmd.c:663` | `eht_ap_mld_exec_link_reconfiguration()` | MLD 链路重配置 | 声明 `include/eht.h`，实现不在本源码树中 |
| `cmm_cmd.c:671` | `at2lm_tsf_expiry()` | AT2LM TSF 超时处理 | 声明在 `include/eht.h`，实现不在本源码树中 |
| `cmm_cmd.c:958` | `hif_cmd_thread` | HIF 命令线程入口 | 实现位于 `hif/hdev_ctrl.c` 但进一步调用 HIF 硬件操作 |
| `cmm_cmd.c:937` | `RtmpOSTaskAttach(..., RtmpTimerQThread, ...)` | Timer 内核线程 | OS 抽象层桥接，部分为内联 |
| 所有 `PhyIcsRawDataHandler` / `WifiSpectrumRawDataHandler` / `ICapRawDataHandler` 类 | PHY 内部捕获/频谱分析 | 芯片级闭源功能 |
| 所有 `PreCal*StoreProcHandler` 类 | 预校准参数处理 | 芯片级射频校准闭源功能 |
| 所有 `fw_log_*` 类 | FW 日志导出 | 固件接口，固件为有源码 | 
| `LteSafeChannelChangeProcess` | LTE 共存信道切换 | LTE 共存闭源算法 |
| `DfsChannelSwitchTimeoutAction` / `DfsSwitchChAfterRadarDetected` / `DfsAPRestart` | DFS 雷达处理 | DFS 检测算法有源码 |

### 4.3 预构建对象与闭源源

| SDK 存档 | 内容 | 是否本文件调用链涉及 |
|----------|------|-------------------|
| `dl/mt7990_20240805-e24961.tar.xz` (~100MB) | MT7990 芯片源码+预构建对象 | [正确] 命令内许多 handler 最终调用此芯片层 |
| `dl/mt798x-7.6.6.1-src.tar.xz` (~10MB) | MT798x 通用源码 | [正确] chip/mac_mt/ 等通用芯片层 |
| `dl/mt79xx_20231229-4012a0.tar.xz` (~17MB) | MT79xx 旧版预构建 | 部分通用代码 |
| `dl/mt79xx_20220907-8b55f5.tar.xz` (~18MB) | MT79xx 旧版预构建 | 部分通用代码 |
| `dl/mt7981_20220425-4c770b-obj.tar.xz` (~7.5MB) | MT7981 预构建对象 | 可能含 HIF 层实现 |
| `dl/mt7981-7.6.7.0-20221209-b9c02f-obj.tar.xz` (~7.5MB) | MT7981 预构建对象 | 可能含 HIF 层实现 |
| `dl/mt7986-7.6.7.0-20221209-b9c02f-obj.tar.xz` (~8MB) | MT7986 预构建对象 | 可能含 HIF 层实现 |
| `src/bin/mt7990/` / `src/bin/mt7992/` | 固件 blob (.bin) | 最终执行体，纯有源码 |

### 4.4 模块间边界总图

```
┌─────────────────────────────────────────────────────────┐
│  cmm_cmd.c  (本文件)                                    │
│  命令队列管理 + 命令分发表 + handler 集合                  │
│  依赖: cmm_cmd.h (命令ID枚举)                            │
│        rt_config.h (全局配置)                             │
├─────────────────────────────────────────────────────────┤
│                      OS 抽象层                           │
│  os_alloc_mem / os_free_mem / MTWF_DBG / ...            │
│  common/rt_os_util.c / os/linux/                        │
├─────────────────────────────────────────────────────────┤
│                    通用功能模块                           │
│  common/mlme.c          MLME 状态机                     │
│  common/wdev.c          WiFi 设备管理                    │
│  common/scan.c          扫描管理                         │
│  common/security/       安全/WPA/PMF/SAE                │
│  ap/ap.c                AP 生命周期                      │
│  sta/sta_cfg.c          STA 配置                         │
│  feature/               WSC/MBO/MAP/FT/...              │
├─────────────────────────────────────────────────────────┤
│                  硬件控制层 (hw_ctrl/)                   │
│  cmm_asic.c / hw_ctrl_ops_v1.c / hw_ctrl_ops_v2.c      │
│  AsicStaRecUpdate / ...                                 │
├─────────────────────────────────────────────────────────┤
│               芯片接口层 (chip/ + hif/)                  │
│  chip/mac_mt/  chip/mcu/  chip/mt7990/  chip/mt7992/    │
│  hif/pci  HIF 总线接口                                  │
├─────────────────────────────────────────────────────────┤
│  ████ 有源码 (预编译对象 + 固件 blob) ████             │
│  WIFI_RAM_CODE_MT7990*.bin                              │
│  WIFI_MT7990_PHY_RAM_CODE*.bin                          │
│  WIFI_MT7990_WACPU_RAM_CODE*.bin                        │
│  WIFI_MT7990_PATCH_MCU*.bin                             │
└─────────────────────────────────────────────────────────┘
```

---

## 五、汇总表

### 5.1 函数导出/内部接口汇总

| 函数名 | 行号 | 可见性 | 被调用方 | 条件编译 |
|--------|------|-------|---------|---------|
| `RTInitializeCmdQ` | 79 | `VOID` | `RtmpCmdQInit` 内部 | 无条件 |
| `RTThreadDequeueCmd` | 104 | `VOID` | `CMDHandler` 内部 | 无条件 |
| `RTEnqueueInternalCmd` | 135 | `NDIS_STATUS` | **外部模块公共入口** | 无条件 |
| `CMDHandler` | 809 | `VOID` | `hif_cmd_thread()` 调用 | 无条件 |
| `RtmpCmdQInit` | 884 | `VOID` | `RtmpMgmtTaskInit()` 内部 | 无条件 |
| `RtmpCmdQExit` | 874 | `VOID` | `RtmpMgmtTaskExit()` 内部 | 无条件 |
| `RtmpMgmtTaskInit` | 910 | `NDIS_STATUS` | **模块初始化入口** | 无条件 |
| `RtmpMgmtTaskExit` | 987 | `VOID` | **模块卸载入口** | 无条件 |

### 5.2 Handler 函数汇总

| Handler | 行号 | 条件编译 | 内部调用外部函数数 | 是否直接触碰有源码 |
|---------|------|---------|-----------------|-------------------|
| `SetPortSecuredHdlr` | 212 | `CONFIG_STA_SUPPORT` | 2 | 否 |
| `MBO_Send_Disassoc` | 235 | `CONFIG_AP+MBO` | 4 | [正确] `MiniportMMRequest` |
| `BssTerminate` | 297 | `CONFIG_AP+MBO` | 2 | 否（通过 MBO_Send_Disassoc） |
| `_802_11_CounterMeasureHdlr` | 320 | `CONFIG_AP_SUPPORT` | 1 | 否 |
| `UpdteMaxRA` | 332 | `RACTRL_LIMIT/CONFIG_RA` | 4 | [正确] `AsicStaRecUpdate` |
| `ApSoftReStart` | 359 | `CONFIG_AP_SUPPORT` | 2 | 否 |
| `CmdMlmeRstStateMacHandler` | 377 | `APCLI+WSC` | 1 | 否 |
| `ApCliPbcApFoundHandler` | 392 | `APCLI+WSC` | 2 | 否 |
| `ApCliSetChannel` | 430 | `APCLI+WSC` | 1 | 否 |
| `CmdApCliIfDown` | 444 | `APCLI_SUPPORT` | 1 | 否 |
| `CmdWscApCliLinkDown` | 476 | `WSC_AP_SUPPORT` | 1 | 否 |
| `SetPSMBitHdlr` | 494 | `CONFIG_STA_SUPPORT` | 1 | 否 |
| `QkeriodicExecutHdlr` | 504 | `CONFIG_STA_SUPPORT` | 1 | 否 |
| `ChannelRescanHdlr` | 513 | `CONFIG_AP_SUPPORT` | 4 | 否 |
| `RegHintHdlr` | 549 | `LINUX+CFG80211` | 1 | 否 |
| `RegHint11DHdlr` | 555 | `LINUX+CFG80211` | 1 | 否 |
| `RT_Mac80211_ScanEnd` | 561 | `LINUX+CFG80211` | 1 | 否 |
| `RT_Mac80211_ConnResultInfom` | 567 | `LINUX+CFG80211` | 1 | 否 |
| `sta_deauth_act_handle` | 579 | `CONFIG_STA_SUPPORT` | 3 | 否 |
| `sta_deassoc_act_handle` | 604 | `CONFIG_STA_SUPPORT` | 3 | 否 |
| `MldApReconfigHandler` | 648 | `DOT11_EHT_BE` | 1 | [正确] `eht_ap_mld_exec_link_reconfiguration` |
| `MldApAt2lmToHandler` | 666 | `DOT11_EHT_BE` | 1 | [正确] `at2lm_tsf_expiry` |
| `PhyIcsRawDataHandler` | (721引用) | `PHY_ICS_SUPPORT` | 外部引用 | [正确] |
| `WifiSpectrumRawDataHandler` | (724引用) | `WIFI_SPECTRUM_SUPPORT` | 外部引用 | [正确] |
| `ICapRawDataHandler` | (728引用) | `INTERNAL_CAPTURE_SUPPORT` | 外部引用 | [正确] |
| `PreCal*StoreProcHandler`(×5) | (731-735引用) | `RLM_CAL_CACHE/PRE_CAL` | 外部引用 | [正确] |
| `Dot11HCntDownTimeoutAction` | (738引用) | `CONFIG_AP_SUPPORT` | 1 | 否 |
| `DfsChannelSwitchTimeoutAction` | (741引用) | `MT_DFS_SUPPORT` | 外部引用 | [正确] |
| `DfsSwitchChAfterRadarDetected` | (742引用) | `MT_DFS_SUPPORT` | 外部引用 | [正确] |
| `DfsAPRestart` | (743引用) | `MT_DFS_SUPPORT` | 外部引用 | [正确] |
| `fw_log_*` (×4) | (750-753引用) | `FW_LOG_DUMP` | FW 固件接口 | [正确] |
| `LteSafeChannelChangeProcess` | (762引用) | `WIFI_MD_COEX_SUPPORT` | 外部引用 | [正确] |
| `ApcliMloCsaSwitchChannelHandler` | (764引用) | unconditional | 1 | 否 |
| `DropRadarEventHandler` | (766引用) | `MT_DFS_SUPPORT` | 外部引用 | [正确] |
| `MBSS_Reconfig_SM_Handler` | (772引用) | unconditional | 1 | 否 |
| `scan_stop_handle` | (773引用) | unconditional | 1 | 否 |
| `LastBcnTxChannelSwitch` | (775引用) | `ZERO_PKT_LOSS_SUPPORT` | 外部引用 | [正确] |
| `DisableZeroLossStaTraffic` | (776引用) | `ZERO_PKT_LOSS_SUPPORT` | 外部引用 | [正确] |

### 5.3 调用深度统计

| 层级 | 描述 | 本文件跨入条目数 |
|------|------|---------------|
| L0 | 本文件内部函数 / 宏 | 8 个内部函数 |
| L1 | 同一模块（common/） | 15+ 跨文件调用 |
| L2 | 同驱动其他模块（ap/ sta/ feature/） | 20+ 跨模块调用 |
| L3 | OS 抽象层（os_alloc_mem, Ndis*, spinlock） | 10+ |
| L4 | Linux 内核接口（cfg80211, tasklet, timer） | 8+ |
| L5 | HW Ctrl 层（asic/chip/hif 硬件操作） | 10+ |
| L6 | **有源码**（firmware blob / 预编译对象） | **15+** 个 handler 直接触及 |

---

## 六、关键调用链示例

### 示例1：STA 去认证路径

```
用户空间 → nl80211 → cfg80211drv.c → RTEnqueueInternalCmd() [cmm_cmd.c:135]
                                                    ↓
                                            EnqueueCmd() [宏, cmm_cmd.h:63]
                                                    ↓
                                            RTCMDUp() [唤醒 cmdQ 线程]
                                                    ↓
                                            hif_cmd_thread() → CMDHandler() [cmm_cmd.c:809]
                                                    ↓
                                            ValidCMD() → CMDHdlrTable[]
                                                    ↓
                              CMDTHRED_STA_DEAUTH_ACT → sta_deauth_act_handle() [cmm_cmd.c:579]
                                                    ↓
                              wdev_search_by_address() → GetStaCfgByWdev()
                                                    ↓
                              cntl_disconnect_request() [common/fsm/sta_mgmt_cntl.c]
                                                    ↓
                              fsm 状态机 → MlmeTransmitDEAUTH() → MiniportMMRequest()
                                                    ↓
                              ██ hif 层 → PCIe DMA → 固件 ██ (有源码)
```

### 示例2：AP 信道重扫描路径

```
ioctl/procfs → ChannelRescanHdlr() [cmm_cmd.c:513]
                    ↓
     HcGetAutoChCtrl() → APAutoSelectChannel()
                    ↓
     APStop() → APStartUp() [ap/ap.c]
                    ↓
     ██ cmm_asic.c → chip/mt7990/ → WIFI_RAM_CODE ██ (有源码)
```

### 示例3：MLD 链路重配置（EHT/BE）

```
MLD reconfig timer → CmdQ → CMDTHREAD_MLD_RECONFIG_TIMEOUT
                    ↓
     MldApReconfigHandler() [cmm_cmd.c:648]
                    ↓
     ██ eht_ap_mld_exec_link_reconfiguration() ██ (有源码)
     (声明于 include/eht.h，实现位于预构建对象中)
```

---

## 七、追溯结论

1. **`cmm_cmd.c` 是 MT7621/MT798x 系列 WiFi 驱动的命令调度中枢**，实现了一个基于内核线程的消息队列 + 分发表的命令处理模式。

2. **核心设计模式**：
   - 外部模块通过 `RTEnqueueInternalCmd()` 提交命令到队列
   - 内核线程 `hif_cmd_thread` 运行 `CMDHandler()` 轮询队列
   - `CmdQElmt` 携带命令 ID + buffer 参数
   - `CMDHdlrTable[]` 静态分发表实现命令 ID 到 handler 的映射（O(n) 线性查找）
   - Handler 执行完毕后自动释放内存

3. **条件编译复杂性**：共使用 **30+ 个条件编译宏**，最深层嵌套 4 层（`CONFIG_AP` → `APCLI` → `WSC` → `CONFIG_MAP`）。实际编译后的代码路径完全取决于 `.config` 中的 Kconfig 选项。

4. **有源码分析**：
   - 本文件自身 **完全开源**（1031行全部有源码）
   - **直接有源码**：约15个 handler（PHY ICS、频谱分析、预校准、DFS、FW日志、LTE共存、零丢包切换、部分 EHT/BE 函数）调用外部符号，其实现位于预编译 `.o` 或固件 blob 中
   - **间接有源码**：所有 handler 经 1~3 层中间调用后，最终均落入 `chip/`（芯片寄存器操作）或 `hif/`（总线 DMA）层，这两层虽部分有 `.c` 源码，但关键硬件路径调用最终由固件 blob 闭源执行
   - **固件 blob** 位于 `src/bin/mt7990/` 和 `src/bin/mt7992/`，包括 PHY RAM CODE、WA CPU RAM CODE、PATCH MCU 等 `.bin` 文件

5. **不涉及本文件的闭源区域**（未从 cmm_cmd.c 调用）：
   - `wlan_hwifi/` 模块（独立的 `mtk_hwifi.ko`）
   - `warp_driver/` 模块（WARP offload 引擎）
   - `plug_in/debugger/`（内核调试器插件）
