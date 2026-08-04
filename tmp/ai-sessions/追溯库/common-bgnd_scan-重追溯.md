# `common/bgnd_scan.c` 全链追溯报告

> **文件信息**：2542 行，MediaTek MT WiFi SDK，两个副本完全一致
> mt_wifi7: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/bgnd_scan.c`
> mt_hwifi: `package/mtk/drivers/mt_hwifi/src/mt_wifi/common/bgnd_scan.c`
> 时间：2026-07-11
> 边界定义：`EXPORT_SYMBOL` 标记为有源码，函数指针 `ops->xxx` 为可替换层边界，FW/MCU 命令为固件边界

---

## 总调用链一览

| 模块 | 入口函数 | 行号 | 核心机制 |
|---|---|---|---|
| BackgroundScan 状态机 | `BackgroundScanStateMachineInit` | L422 | 状态+事件→动作函数 |
| BackgroundScan 初始化 | `BackgroundScanInit` | L447 | 容量判断→定时器+CR初始化 |
| BackgroundScan 启动 | `BackgroundScanStart` | L539 | 解析ScanType→MlmeEnqueue |
| BackgroundScan 扫描 | `BackgroundScanStartAction` | L590 | 首信道→GreenAP暂停→NextChannel |
| BackgroundScan 超时 | `BackgroundScanTimeoutAction` | L620 | 读IPI/寄存器→NextChannel |
| BackgroundScan 取消 | `BackgroundScanCancelAction` | L758 | 状态复位→取消定时器 |
| BackgroundScan NextChannel | `BackgroundScanNextChannel` | L775 | 停/扫/切换信道→off_ch_scan |
| BackgroundSwitchChannel | `BackgroundSwitchChannelAction` | L917 | rtmp_set_channel |
| DFS Pre-CAC | `dfs_pre_cac_start_detect` | L1731 | 前置CAC检测→DedicatedZeroWait |
| ZeroWait | `DedicatedZeroWaitStartAction` | L1753 | off_ch_scan+RDD启动 |
| ZeroWait Running | `DedicatedZeroWaitRunningAction` | L1810 | 出带RDD运行+状态转移 |
| ZeroWait Stop | `DedicatedZeroWaitStop` | L1882 | RDD停止+恢复SynA |
| ZeroWait Init超时 | `dfs_zero_wait_ch_init_timeout` | L1930 | 信道设置CAC_DONE |
| ChannelQualityDetection | `ChannelQualityDetection` | L1987 | IPI读取→触发连续/部分扫描 |
| Off-Ch-Scan | `mt_off_ch_scan` | L2059 | SynA/SynB分离→FW命令 |
| Off-Ch-Scan Dedicated | `mt_off_ch_scan_dedicated` | L2268 | RDD_2专用→Dedicated RX |
| Dedicated RX hist | `dedicated_rx_hist_scan_timeout_action` | L1455 | IPI直方图读取+信道负载 |
| MainRadio RX scan | `mainRadio_rx_hist_scan_timeout_action` | L1345 | IPI多天线扫描 |
| BF Switch | `BfSwitch` | L2462 | WTBL BF记录+开关 |
| MU Switch | `MuSwitch` | L2530 | SetMuEnableProc |
| IPI CR Init | `bgnd_scan_ipi_cr_init` | L2444 | RDD_2专用IPI CR初始化 |

---

## 第一章：状态机+数据结构（`bgnd_scan_cmm.h`）

### 状态定义（`include/bgnd_scan_cmm.h` L22–28）

```c
BGND_SCAN_IDLE   = 0  // 空闲，可接收扫描请求
BGND_SCAN_LISTEN = 1  // 扫描中（监听信道）
BGND_RDD_DETEC   = 2  // DFS 出带雷达检测（ZeroWait）
BGND_CS_ANN      = 3  // 信道切换宣告
BGND_SCAN_WAIT   = 4  // 等待下一次部分扫描
BGND_SCAN_MAX_STATE = 5
```

### 消息定义（`include/bgnd_scan_cmm.h` L30–49）

```c
BGND_SCAN_REQ             = 0   // 扫描请求（连续扫描）
BGND_SCAN_TIMEOUT         = 1   // 每信道扫描超时
BGND_SCAN_CNCL            = 2   // 取消扫描
BGND_SWITCH_CHANNEL       = 3   // 切换到最佳信道
BGND_RDD_REQ              = 4   // RDD请求（旧）
BGND_RDD_CNCL             = 5   // RDD取消
BGND_RDD_TIMEOUT          = 6   // RDD超时
BGND_OUTBAND_RADAR_FOUND  = 7   // 出带雷达发现
BGND_OUTBAND_SWITCH       = 8   // 出带信道切换
BGND_CH_SW_ANN            = 9   // 信道切换宣告
BGND_PARTIAL_SCAN         = 10  // 部分扫描触发
BGND_SCAN_DONE            = 11  // 扫描完成
BGND_DEDICATE_RDD_REQ     = 12  // Dedicated RX RDD请求
BGND_DEDICATE_RX_SCAN     = 13  // Dedicated RX扫描
BGND_MAINRADIO_RX_SCAN    = 14  // MainRadio RX扫描（条件编译IPI_MAINRADIO_SCAN_SUPPORT时）
BGND_SCAN_MAX_MSG         = 14/15
```

### 扫描类型枚举（`include/bgnd_scan_cmm.h` L75–80）

```c
TYPE_BGND_DISABLE_SCAN              = 0
TYPE_BGND_PARTIAL_SCAN              = 1
TYPE_BGND_CONTINUOUS_SCAN           = 2
TYPE_BGND_CONTINUOUS_SCAN_SWITCH_CH = 3
```

### 关键数据结构（`include/bgnd_scan_cmm.h`）

**`BGND_SCAN_SUPP_CH_LIST`** (L82–124)：每个信道的扫描结果/配置
- `GroupType`, `Channel`, `CenChannel`, `DfsReq`, `SkipChannel`
- `PccaTime/SccaTime/EDCCATime/Band0TxTime/Mdrdy`（RDD_2_SUPPORTED==0时）
- `ipi_hist_cnt/ipi_hist_free_cnt/ipi_noisy`（RDD_2_SUPPORTED==1时）
- `Flags`：信道属性标志（DISABLED/PASSIVE_SCAN/RADAR等）

**`BGND_SCAN_CH_GROUP_LIST`** (L126–140)：信道组聚合
- `BestCtrlChannel`, `CenChannel`, `DfsReq`
- `max_ipi_noisy/min_ipi_noisy`（RDD_2）或 `Max_PCCA_Time/Min_PCCA_Time`（非RDD_2）
- `SkipGroup`

**`BACKGROUND_SCAN_CTRL`** (L156–213)：背景扫描控制核心结构
- `ScanBW`, `ChannelListNum`, `BgndScanSupport`
- `BgndScanChList[160]`: 支持的信道列表
- `ScanChannel`, `ScanCenChannel`: 当前扫描信道
- `BgndScanFunc[]`: 状态机函数表
- `BgndScanStatMachine`: 状态机实例
- `BgndScanTimer`, `DfsZeroWaitTimer`, `hist_scan_timer`: 定时器
- `GroupChList[160]`: 组信道列表
- `CurrentSwChCfg[CFG_WIFI_RAM_BAND_NUM]`: 当前切换配置（每band）
- `ScanDuration`, `PartialScanInterval`, `Noisy/NoisyTH`
- `BFSTARecord[MAX_LEN_OF_MAC_TABLE]`: BF STA记录
- `ipi_th`, `dfs_ipi_period`, `band_idx`

### `MT_BGND_SCAN_NOTIFY` (L142–145)

```c
NotifyFunc: bit0-RA, bit1-MU, bit2-BF, bit3-Smart Ant, bit5-7=TxStream
BgndScanStatus: 0=stop, 1=start, 2=running
```

---

## 第二章：BackgroundScanStateMachineInit（L422–445）

### 入口函数 → 被调函数追溯

```
BackgroundScanStateMachineInit(pAd, Sm, Trans[])
  │
  ├─ StateMachineInit(Sm, Trans, BGND_SCAN_MAX_STATE, BGND_SCAN_MAX_MSG,
  │    Drop, BGND_SCAN_IDLE, BGND_SCAN_MACHINE_BASE)
  │    → 声明: include/rtmp.h L9288
  │    → 实现: common/mlme.c (查)
  │    → EXPORT_SYMBOL: 无，本文件内全局
  │
  └─ StateMachineSetAction(Sm, state, msg, func)
      多次调用，注册以下映射关系：
      → 声明: include/rtmp.h L9297
      → 实现: common/mlme.c
```

### 注册的完整状态转移表

| 当前状态 | 消息 | 动作函数 | 行号 |
|---|---|---|---|
| IDLE(0) | BGND_SCAN_REQ(0) | `BackgroundScanStartAction` | L428 |
| IDLE(0) | BGND_PARTIAL_SCAN(10) | `BackgroundScanWaitAction` | L429 |
| LISTEN(1) | BGND_SCAN_TIMEOUT(1) | `BackgroundScanTimeoutAction` | L430 |
| LISTEN(1) | BGND_SCAN_CNCL(2) | `BackgroundScanCancelAction` | L431 |
| LISTEN(1) | BGND_SCAN_DONE(11) | `BackgroundScanWaitAction` | L432 |
| WAIT(4) | BGND_SCAN_REQ(0) | `BackgroundScanPartialAction` | L433 |
| WAIT(4) | BGND_SCAN_CNCL(2) | `BackgroundScanCancelAction` | L434 |
| IDLE(0) | BGND_SWITCH_CHANNEL(3) | `BackgroundSwitchChannelAction` | L435 |
| LISTEN(1) | BGND_DEDICATE_RX_SCAN(13) | `dedicated_rx_hist_scan_timeout_action` | L436 |
| IDLE(0) | BGND_DEDICATE_RDD_REQ(12) | `DedicatedZeroWaitStartAction` | L441 |
| DETEC(2) | BGND_OUTBAND_RADAR_FOUND(7) | `DedicatedZeroWaitRunningAction` | L442 |
| DETEC(2) | BGND_OUTBAND_SWITCH(8) | `DedicatedZeroWaitRunningAction` | L443 |

**条件编译分支**：
- L437–439：`#ifdef IPI_MAINRADIO_SCAN_SUPPORT` → 注册 `mainRadio_rx_hist_scan_timeout_action`
- L440–444：`#ifdef MT_DFS_SUPPORT` → 注册 ZeroWait 三组状态转移

### 函数指针注册位置

状态机的函数指针触发机制：
- `StateMachinePerformAction` (`include/rtmp.h L9307`) 是运行时调度函数
- 通过 `BgndScanFunc[state * BGND_SCAN_MAX_MSG + msg]` 索引执行（`BACKGROUND_SCAN_CTRL` 的 `BgndScanFunc` 数组）

---

## 第三章：BackgroundScanInit（L447–529）

### 调用链

```
BackgroundScanInit(pAd, wdev)
  │
  ├─ hc_get_chip_ops(pAd->hdev_ctrl)  → L454
  │   → 声明: include/hdev_ctrl.h
  │   → 实现: hw_ctrl/hdev_ctrl.c L1649 → return &ctrl->chip_ops
  │   → EXPORT_SYMBOL(hc_get_chip_ops) ← 有源码（外部模块引用点）
  │
  ├─ wlan_config_get_vht_bw(wdev)  ← L462 @#ifdef DOT11_VHT_AC
  │   → 声明: include/common/config_export.h L205
  │   → 实现: protocol/ac/config_vht.c L144
  │   → 返回值: VHT_BW_2040 / VHT_BW_80 / VHT_BW_160 / VHT_BW_8080
  │
  ├─ os_zero_mem(&pAd->BgndScanCtrl, sizeof(BACKGROUND_SCAN_CTRL))
  │   → 声明: include/common/mt_os_util.h L39
  │   → 实现: os/linux/rt_linux.c L3153 → memset
  │
  ├─ BackgroundScanStateMachineInit(pAd, ...) ← L509
  │
  ├─ RTMPInitTimer(pAd, &BgndScanTimer, GET_TIMER_FUNCTION(BackgroundScanTimeout), pAd, FALSE) ← L510
  │   → GET_TIMER_FUNCTION 展开为 (PVOID)rtmp_timer_BackgroundScanTimeout
  │   → BUILD_TIMER_FUNCTION(BackgroundScanTimeout) 在 include/rtmp_timer.h 生成包装函数
  │   → RTMPInitTimer 实际调用 RTMP_OS_InitTimer (os/linux/rt_linux.c)
  │
  └─ ops->bgnd_scan_cr_init(pAd)  ← L513–514
      → 函数指针，注册点: include/hw_ctrl/cmm_chip.h L563
      → typedef struct _RTMP_CHIP_OP { ... VOID (*bgnd_scan_cr_init)(pAd); }
      → 实现: chip/ 目录下各芯片注册（有源码，chip层具体实现）
```

### 条件编译分支

| 宏 | 位置 | 效果 |
|---|---|---|
| `#ifdef DOT11_VHT_AC` | L461–463 | 读取 vht_bw，用于判断 80+80 |
| `#ifdef MT_DFS_SUPPORT` | L471–473 | 设置 DfsZeroWaitDuration = DEFAULT_OFF_CHNL_CAC_TIME |
| `#if (RDD_2_SUPPORTED == 1)` | L481–483 | BgndScanSupport = 1（Dedicated RX） |
| `#if (RDD_PROJECT_TYPE_2 == 1)` | L487–488 | DBDC 模式时仍可 BGND |
| `#ifdef DOT11_VHT_AC` | L494–499 | VHT_BW_8080 时不支持 |
| `#endif /* RDD_2_SUPPORTED */` | L506 | 闭合 |

### 关键变量

- `pAd->BgndScanCtrl.BgndScanSupport`：决定是否初始化背景扫描
- `pAd->BgndScanCtrl.RxPath = 0xc` (非RDD_2) → WF2/WF3
- `pAd->BgndScanCtrl.TxStream = 0x2`
- `DefaultScanDuration = 200ms`
- `DefaultBgndScanPerChInterval = 10s`
- `DefaultNoisyThreshold = 85%`
- `DefaultChBusyTimeThreshold = 600000`
- `DefaultIdleTimeThreshold = 80000`

### 错误/异常路径

- L457–459：`wdev == NULL` → 只打日志，return
- L526–528：`BgndScanSupport == 0` → 打日志，不初始化

---

## 第四章：BackgroundScanStart（L539–588）

### 调用链

```
BackgroundScanStart(pAd, wdev, bgnd_band_scan_info)
  │
  ├─ os_zero_mem(GroupChList, ...)  ← L552
  ├─ BuildBgndScanChList(pAd, wdev)  ← L556 (见下)
  ├─ MlmeEnqueue(pAd, BGND_SCAN_STATE_MACHINE, msg, 0, NULL, info)  ← L573–584
  │   → 声明: (嵌入式在 rtmp.h)
  │   → 实现: common/mlme.c L5143
  │   → 核心流程:
  │       1. 队列满检查 (MlmeQueueFull) → return FALSE
  │       2. 锁操作 (NdisAcquireSpinLock)
  │       3. 空闲元素出队 → 填充 Machine/MsgType/Priv
  │       4. 入工作队列 (list_add_tail)
  │       5. 释放锁
  │   → 返回: 入队成功 TRUE / 失败 FALSE（本文件不检查返回值—注意！）
  │
  └─ RTMP_MLME_HANDLER(pAd)  ← L587
      → 定义: include/mlme.h L2257: RtmpMLMEUp(&((pAd)->mlmeTask))
      → 最终: OS_RTMP_MlmeUp (os/linux/rt_linux_cmm.h L133)
      → 功能: 唤醒 MLME 工作队列
```

### 三种扫描类型分派

```c
if (bgnd_scan_type == TYPE_BGND_PARTIAL_SCAN):            // L571
    MlmeEnqueue(BGND_PARTIAL_SCAN) → 最终到 BackgroundScanWaitAction
else if (bgnd_scan_type == TYPE_BGND_CONTINUOUS_SCAN):    // L574
    MlmeEnqueue(BGND_SCAN_REQ) → 到 BackgroundScanStartAction
else if (bgnd_scan_type == TYPE_BGND_CONTINUOUS_SCAN_SWITCH_CH): // L577
    设置 IsSwitchChannel = TRUE
    修改为连续扫描类型 → MlmeEnqueue(BGND_SCAN_REQ)
else:                                                      // L582
    MlmeEnqueue(BGND_SCAN_CNCL) → 到 BackgroundScanCancelAction
```

### 异常路径

- L563–566：`bgnd_scan_type` 非零且与 `ScanType` 同掩码 → 扫描已运行，直接 return（防止重入）
- L573–584：`MlmeEnqueue` 返回值未检查（静默错误位置）

---

## 第五章：BuildBgndScanChList（L139–298）

### 调用链

```
BuildBgndScanChList(pAd, wdev)
  │
  ├─ HcGetBandByWdev(wdev)  ← L161
  │   → 声明: include/hdev_ctrl.h L118
  │   → 实现: hw_ctrl/hdev_ctrl.c L594 → return wdev_ch_to_band_map[wdev->channel]
  │
  ├─ hc_get_channel_ctrl(pAd->hdev_ctrl)  ← L162
  │   → 实现: hw_ctrl/hdev_ctrl.c L1693 → return &ctrl->ChCtrl
  │
  ├─ wlan_config_get_ch_band(wdev)  ← L164
  │   → 声明: include/common/config_export.h L251
  │   → 实现: common/config_phy.c L269 → return wdev->ch_band
  │
  ├─ wlan_config_get_ht_bw(wdev)  ← L167
  │   → 声明: include/common/config_export.h L194
  │   → 实现: protocol/leagcy/config_ht.c L350 → return wdev->ht_bw
  │
  ├─ wlan_config_get_vht_bw(wdev)  ← L169 (DOT11_VHT_AC)
  │   → 实现: protocol/ac/config_vht.c L144
  │
  ├─ wlan_config_get_eht_bw(wdev)  ← L172 (DOT11_EHT_BE)
  │   → 实现: protocol/be/mgmt_eht.c (查)
  │
  ├─ BackgroundScanSkipChannelCheck(pAd, ch)  ← L205 等多处
  │   → 本地函数 L29：检查 ch 是否在 SkipChannelList 中
  │
  ├─ N_ChannelGroupCheck(pAd, ch, wdev)  ← L215 (DOT11_N_SUPPORT)
  │   → 声明: include/chlist.h L162
  │   → 实现: common/rt_channel.c L2749
  │
  ├─ vht80_channel_group(pAd, ch, wdev)  ← L230 (DOT11_VHT_AC)
  │   → 声明: include/vht.h L114
  │   → 实现: protocol/ac/mgmt_vht.c L1724
  │
  ├─ vht160_channel_group(pAd, ch, wdev)  ← L243
  │   → 声明: include/vht.h L115
  │   → 实现: protocol/ac/mgmt_vht.c L1819
  │
  ├─ eht320_channel_group(pAd, ch, wdev)  ← L254 (DOT11_EHT_BE)
  │   → 声明: include/eht.h L429
  │   → 实现: protocol/be/mgmt_eht.c L2564
  │
  ├─ vht_cent_ch_freq(ch, VHT_BW_80/160, ch_band)  ← L233, L246
  │   → 声明: include/vht.h L85
  │   → 实现: protocol/ac/mgmt_vht.c L549
  │
  ├─ eht_cent_ch_freq(wdev, ch, EHT_BW_320, ch_band)  ← L258
  │   → 实现: protocol/be/mgmt_eht.c L2498
  │
  └─ GetABandChOffset(ch)  ← L218 等多处
      → 本地内联函数 L46，仅在 `#ifdef A_BAND_SUPPORT` 编译
```

### 异常路径

- L155–158：`wdev == NULL` → 打日志 return
- L285–289：`ChannelListNum == 0` → 打 WARN 日志，不 return（继续执行）

---

## 第六章：BackgroundScanStartAction（L590–603）

### 调用链

```
BackgroundScanStartAction(pAd, Elem)
  │
  ├─ FirstBgndScanChannel(pAd)  ← L597
  │   → 本地函数 L121：找到第一个非Skip信道
  │
  ├─ greenap_suspend(pAd, GREENAP_REASON_AP_BACKGROUND_SCAN)  ← L600 (GREENAP_SUPPORT)
  │   → 声明: include/hw_ctrl/greenap.h L47
  │   → 实现: hw_ctrl/phy/greenap.c (有源码)
  │
  └─ BackgroundScanNextChannel(pAd, bgnd_band_scan_info)  ← L602
```

---

## 第七章：BackgroundScanTimeout（L605–618）

### 调用链

```
BackgroundScanTimeout(SystemSpecific1, FunctionContext, SystemSpecific2, SystemSpecific3)
  │
  ├─ 被 BUILD_TIMER_FUNCTION(BackgroundScanTimeout) 包装
  │   → include/rtmp_timer.h L324: DECLARE_TIMER_FUNCTION(BackgroundScanTimeout)
  │   → 展开: void rtmp_timer_BackgroundScanTimeout(struct timer_list *_timer)
  │   → 注册于 BackgroundScanInit L510: RTMPInitTimer(..., GET_TIMER_FUNCTION(BackgroundScanTimeout), ...)
  │
  └─ MlmeEnqueue(pAd, BGND_SCAN_STATE_MACHINE, BGND_SCAN_TIMEOUT, ...)  ← L616
      RTMP_MLME_HANDLER(pAd)  ← L617
```

---

## 第八章：BackgroundScanTimeoutAction（L620–732）

### 调用链（核心函数，两种IPI读取模式）

```
BackgroundScanTimeoutAction(pAd, Elem)
  │
  ├─ hc_get_chip_ops(pAd->hdev_ctrl)  ← L639
  │
  │  #if (RDD_2_SUPPORTED == 1)   ← L652–686
  │  ├─ mt_cmd_get_rdd_ipi_hist(pAd, RDD_IPI_HIST_ALL_CNT, &rdd_ipi_hist_rlt)
  │  │   → 声明: include/mcu/mt_cmd.h L10082
  │  │   → 实现: chip/mcu/ (有源码，FW命令)
  │  │   → 参数: RDD_IPI_HIST_ALL_CNT 获取全部IPI直方图
  │  │   → 输出: rdd_ipi_hist_rlt.ipi_hist_val[IPI_HIST_TYPE_NUM]
  │  └─ 计算: ipi_hist_val = sum(ipi_th <= ipi_idx <= RDD_IPI_HIST_10)
  │
  │  #else (RDD_2_SUPPORTED == 0)  ← L688–706
  │  ├─ Reg[0-4] 硬编码寄存器地址
  │  │   0x820fd248 = MIB_M1SDR16 (PCCA Time)
  │  │   0x820fd24c = MIB_M1SDR17 (SCCA Time)
  │  │   0x820fd250 = MIB_M1SDR18 (ED Time)
  │  │   0x820fd094 = MIB_M0SDR35 (Band0 TxTime)
  │  │   0x820fd258 = MIB_M1SDR20 (Mdrdy)
  │  ├─ #ifdef WIFI_UNIFIED_COMMAND  ← L695–699
  │  │   if (cap->uni_cmd_support)
  │  │       UniCmdMultipleMacRegAccessRead(pAd, Reg, 5)
  │  │       → 声明: include/hw_ctrl/cmm_fw_uni_cmd.h L8773
  │  │   else
  │  │       MtCmdMultipleMacRegAccessRead(pAd, Reg, 5)
  │  │       → 声明: include/mcu/mt_cmd.h L9104
  │  │   → 两者都是FW命令（有源码）
  │  └─ 读取寄存器值到 p_bgnd_scan_ch->PccaTime/SccaTime/...
  │
  ├─ NextBgndScanChannel(pAd, pAd->BgndScanCtrl.ScanChannel)  ← L709
  │   → 本地函数 L98：找到下一个非Skip信道
  │
  ├─ 判断: ScanChannel == 0 || ScanType == CONTINUOUS_SCAN  ← L711
  │   ├─ true → BackgroundScanNextChannel(pAd, ...)  ← L712
  │   └─ false → ops->set_off_ch_scan(STOP)  ← L716–717
  │               BfSwitch(pAd, 1)  ← L723 (MT_MAC+TXBF_SUPPORT)
  │               MuSwitch(pAd, 1)  ← L727 (CFG_SUPPORT_MU_MIMO)
  │               MlmeEnqueue(BGND_SCAN_DONE)  ← L730
  │
  └─ 注意 L721–729 仅在 #if (RDD_2_SUPPORTED == 0) 编译
```

### 异常路径

- L646–650：`p_bgnd_scan_ch == NULL` → return（不继续扫描）

### 锁/内存

- L653：`os_zero_mem(&rdd_ipi_hist_rlt, ...)` 清零

---

## 第九章：BackgroundScanNextChannel（L775–914）

### 调用链（三种分支的off_ch_scan设置）

```
BackgroundScanNextChannel(pAd, bgnd_band_scan_info)
  │
  ├─ hc_get_chip_ops(pAd->hdev_ctrl)  ← L784
  │
  ├─ if (ScanChannel == 0):  扫描结束  ← L802
  │   ├─ ops->set_off_ch_scan(pAd, CH_SWITCH_BACKGROUND_SCAN_STOP, ENUM_BGND_BGND_TYPE)  ← L804–805
  │   ├─ GenerateGroupChannelList(pAd) → 本地函数 L399（聚合信道组）
  │   ├─ BgndSelectBestChannel(pAd, band_idx) → 本地函数 L62（选择Noisy最小的）
  │   ├─ if (BestChannel != CurrentCh && IsSwitchChannel)  ← L817
  │   │   → MlmeEnqueue(BGND_SWITCH_CHANNEL)
  │   └─ greenap_resume(pAd, GREENAP_REASON_AP_BACKGROUND_SCAN)  ← L825
  │
  ├─ else if (bgnd_scan_type == TYPE_BGND_PARTIAL_SCAN): 部分扫描  ← L827
  │   ├─ ops->set_off_ch_scan(pAd, CH_SWITCH_BACKGROUND_SCAN_START, ENUM_BGND_BGND_TYPE)  ← L830–831
  │   ├─ #if (RDD_2_SUPPORTED == 1): mt_cmd_set_rdd_ipi_hist(RDD_SET_IPI_HIST_RESET)  ← L834–839
  │   ├─ #else: 读寄存器清零  ← L840–851
  │   │   ├─ UniCmdMultipleMacRegAccessRead / MtCmdMultipleMacRegAccessRead
  │   └─ RTMPSetTimer(&pAd->BgndScanCtrl.BgndScanTimer, ScanDuration)  ← L853 (200ms)
  │
  ├─ else if (ScanChannel == FirstChannel): 首次连续扫描  ← L854
  │   ├─ ops->set_off_ch_scan(START)  ← L858–859
  │   ├─ #if (RDD_2_SUPPORTED == 1): mt_cmd_set_rdd_ipi_hist(RESET)  ← L862–867
  │   ├─ #else: 读寄存器  ← L868–879
  │   └─ RTMPSetTimer(..., ScanDuration)  ← L882
  │
  └─ else: 后续信道连续扫描  ← L883
      ├─ ops->set_off_ch_scan(CH_SWITCH_BACKGROUND_SCAN_RUNNING, ...)  ← L889–890
      ├─ #if (RDD_2_SUPPORTED == 1): mt_cmd_set_rdd_ipi_hist(RESET)  ← L893–898
      ├─ #else: 读寄存器  ← L900–910
      └─ RTMPSetTimer(..., ScanDuration)  ← L913
```

### 编译分支展开

| 宏 | 出现位置 | 说明 |
|---|---|---|
| `#if (RDD_2_SUPPORTED == 1)` | L785, 790, 834, 862, 893 | Dedicated RX模式，用IPI直方图 |
| `#ifdef WIFI_UNIFIED_COMMAND` | L787, 846, 874, 905 | Unified Command新接口 |
| `#if (RDD_2_SUPPORTED == 0)` | L785 (起始) | 传统模式，读寄存器 |
| `#ifdef GREENAP_SUPPORT` | L824–826 | GreenAP恢复 |

### `set_off_ch_scan` 函数指针

- 位于 `_RTMP_CHIP_OP` 结构体 (`include/hw_ctrl/cmm_chip.h L562`)
- 具体实现在各芯片目录（如 `chip/mt7990/`, `chip/mt7992/` 等），此为有源码
- 三个调用点传递 `ENUM_BGND_BGND_TYPE`

---

## 第十章：GenerateGroupChannelList（L399–419）

### 调用链

```
GenerateGroupChannelList(pAd)
  │
  ├─ os_zero_mem(pAd->BgndScanCtrl.GroupChList, ...)  ← L406
  │
  └─ 循环 channel_idx < ChannelListNum:  ← L409
      ├─ GroupChListSearch(pAd, SuppChList->CenChannel)  ← L410
      │   → 本地函数 L301：遍历GroupChList匹配CenChannel，返回index或0xff
      ├─ if (index == 0xff):
      │   → GroupChListInsert(pAd, SuppChList)  ← L413
      │      → 本地函数 L315：新增Group记录
      └─ else:
          → GroupChListUpdate(pAd, index, SuppChList)  ← L415
             → 本地函数 L352：更新已存在Group的Noisy/PCCA极值
```

---

## 第十一章：BackgroundScanCancelAction（L758–773）

### 调用链

```
BackgroundScanCancelAction(pAd, Elem)
  │
  ├─ RTMPCancelTimer(&BgndScanTimer, &Cancelled)  ← L768
  │   → OS层：RTMP_OS_Cancel_Timer
  ├─ greenap_resume(pAd, GREENAP_REASON_AP_BACKGROUND_SCAN)  ← L770 (GREENAP_SUPPORT)
  └─ 状态复位: CurrState=IDLE, ScanChannel=0, ScanType=0, IsSwitchChannel=FALSE
```

---

## 第十二章：BackgroundSwitchChannelAction（L917–928）

### 调用链

```
BackgroundSwitchChannelAction(pAd, Elem)
  │
  ├─ wdev = pAd->wdev_list[0]  ← L923
  ├─ rtmp_set_channel(pAd, wdev, pAd->BgndScanCtrl.BestChannel)  ← L926
  │   → 声明: include/rtmp.h L11461
  │   → 实现: common/rt_channel.c (查)
  │   → 返回值类型 INT — 本文件未检查返回值（静默错误位置）
  └─ CurrState = IDLE  ← L927
```

---

## 第十三章：DFS Pre-CAC（`#ifdef MT_DFS_SUPPORT`）

### 13.1 dfs_pre_cac_get_next_detect_channel（L1602–1677）

```c
dfs_pre_cac_get_next_detect_channel(pAd, wdev)
  │
  ├─ NdisGetSystemUpTime(&cur_time)  ← L1617
  │   → 实现: include/os/rt_linux.h L623: *time = jiffies
  │
  ├─ HcGetBandByWdev(wdev)  ← L1621
  ├─ hc_get_channel_ctrl(pAd->hdev_ctrl)  ← L1635
  ├─ dfs_get_band_by_ch(pAd, OutBandCh)  ← L1630 (wdev==NULL时)
  │   → 声明: include/mt_rdm.h L908
  │   → 实现: common/cmm_rdm_mt.c L4286
  │
  ├─ DfsPrimToCent(ch, band_bw)  ← L1652–1653
  │   → 声明: include/mt_rdm.h L799
  │   → 实现: common/cmm_rdm_mt.c L1516
  │
  └─ DIFF_TIME 宏  ← L1599
      处理32位时间戳回绕：(record <= cur) ? (cur-record) : (0xFFFFFFFF - record + cur)
```

### 选择逻辑（L1636–1671）
循环 `pChCtrl->ChList[]`：
1. 跳过非DFS信道（!DfsReq）
2. 跳过 NonOccupancy 信道
3. 跳过 inband_ch
4. 跳过同中心频率信道（DfsPrimToCent相等）
5. 未 CAC_DONE 的直接返回 → 优先做CAC
6. 否则选 cac_done_timestamp 最旧的

### 13.2 dfs_pre_cac_detect_next_channel（L1679–1729）

```c
dfs_pre_cac_detect_next_channel(pAd, wdev)
  │
  ├─ HcGetBandByWdev(wdev)  ← L1690
  ├─ dfs_pre_cac_get_next_detect_channel(pAd, wdev)  ← L1698
  ├─ 状态机转移 (ch_stat):
  │   DFS_OUTB_CH_CAC / DFS_INB_CH_SWITCH_CH / DFS_INB_DFS_OUTB_CH_CAC
  │   DFS_INB_DFS_RADAR_OUTB_CAC_DONE / DFS_INB_DFS_RADAR_OUTB_CAC_DONE_QUICK
  │   → *ch_stat = DFS_INB_DFS_OUTB_CH_CAC (fallthrough)
  │   → DfsDedicatedOutBandSetChannel(pAd, next_ch, pre_cac_BW, RDD_DEDICATED_RX)
  │      → 声明: include/mt_rdm.h L1175
  │      → 实现: common/cmm_rdm_mt.c L8816
  └─ 异常: OutBandCh==0 → 打错日志不操作
```

### 13.3 dfs_pre_cac_start_detect（L1731–1751）

```c
dfs_pre_cac_start_detect(pAd, wdev)
  │
  └─ if (bPreCacEn && CACMemoEn && bDedicatedZeroWaitDefault && ch_stat==DFS_INB_CH_INIT)
       → *ch_stat = DFS_INB_DFS_OUTB_CH_CAC
       → OutBandCh = 0
       → dfs_pre_cac_detect_next_channel(pAd, wdev)
```

---

## 第十四章：Dedicated ZeroWait

### 14.1 DedicatedZeroWaitStartAction（L1753–1808）

```c
DedicatedZeroWaitStartAction(pAd, Elem)
  │
  ├─ hc_get_chip_ops(pAd->hdev_ctrl)  ← L1757
  │
  │  #if (RDD_2_SUPPORTED == 0)  ← L1758–1781
  │  ├─ MtCmdBgndScanNotify(pAd, BgScNotify)  ← L1775
  │  │   → 声明: include/mcu/mt_cmd.h L9849
  │  │   → 通知FW扫描开始
  │  ├─ MuSwitch(pAd, 0)  ← L1779 (#ifdef CFG_SUPPORT_MU_MIMO)
  │  └─ (BF Switch未出现，后续RDD_2==0路径在Stop才恢复BF)
  │
  ├─ ops->set_off_ch_scan(pAd, CH_SWITCH_BACKGROUND_SCAN_START, ENUM_BGND_DFS_TYPE)  ← L1784–1785
  │   → 注意此处传的是 ENUM_BGND_DFS_TYPE，与背景扫描的 ENUM_BGND_BGND_TYPE 不同
  │
  ├─ DfsDedicatedOutBandRDDStart(pAd)  ← L1788
  │   → 声明: include/mt_rdm.h L1092
  │   → 实现: common/cmm_rdm_mt.c L7999
  │
  │  #if (DFS_ZEROWAIT_DEFAULT_FLOW == 1)  ← L1790–1806
  │  状态转移：
  │    DFS_INB_CH_INIT       → DFS_OUTB_CH_CAC
  │    DFS_INB_CH_SWITCH_CH  → DFS_INB_DFS_OUTB_CH_CAC
  │    DFS_INB_DFS_OUTB_CH_CAC / _DONE → DFS_INB_DFS_OUTB_CH_CAC
  │
  └─ CurrState = BGND_RDD_DETEC  ← L1767
```

### 14.2 DedicatedZeroWaitRunningAction（L1810–1879）

```c
DedicatedZeroWaitRunningAction(pAd, Elem)
  │
  ├─ hc_get_chip_ops(pAd->hdev_ctrl)  ← L1814
  │
  ├─ if (!bDfsDedicatedRxPreselectCh && ch_stat == DFS_INB_CH_SWITCH_CH)  ← L1823
  │   → 注：bDfsDedicatedRxPreselectCh 未在本地定义，需查 `DFS_PARAM`
  │   → DedicatedZeroWaitStop(pAd, FALSE)  ← L1829
  │   → 提前返回
  │
  ├─ if (SetChByCmd == TRUE)  ← L1833
  │   → 清除标志，不进新信道选择
  │
  ├─ DfsDedicatedOutBandRDDRunning(pAd)  ← L1840
  │   → 声明: include/mt_rdm.h L1095
  │   → 实现: common/cmm_rdm_mt.c L8042
  │
  ├─ GET_BGND_PARAM(pAd, OUTBAND_CH)  ← L1843
  │   → 展开: DfsGetBgndParameter(pAd, OUTBAND_CH)
  │   → 声明: include/mt_rdm.h L802
  │   → 实现: common/cmm_rdm_mt.c L1552
  │
  ├─ if (OutBandCh == 0)  ← L1844
  │   → *ch_stat = DFS_INB_CH_INIT
  │   → DedicatedZeroWaitStop(pAd, FALSE)
  │   → return
  │
  ├─ ops->set_off_ch_scan(pAd, CH_SWITCH_BACKGROUND_SCAN_RUNNING, ENUM_BGND_DFS_TYPE)  ← L1853–1854
  ├─ DfsDedicatedOutBandRDDStart(pAd)  ← L1857
  │
  │  if (bOcacEnable == 1) return  ← L1859–1860
  │
  │  #if (DFS_ZEROWAIT_DEFAULT_FLOW == 1)  ← L1862–1878
  │  状态转移：...→ DFS_INB_DFS_OUTB_CH_CAC
  │
  └─ CurrState = BGND_RDD_DETEC  ← L1852
```

### 14.3 DedicatedZeroWaitStop（L1882–1927）

```c
DedicatedZeroWaitStop(pAd, apply_cur_ch)
  │
  ├─ IS_SUPPORT_DEDICATED_ZEROWAIT_DFS(pAd)  ← L1903
  │   → 宏: include/radar.h L71: bDedicatedZeroWaitSupport == TRUE
  │
  ├─ GET_BGND_STATE(pAd, BGND_RDD_DETEC)  ← L1906
  │   → 宏: include/bgnd_scan.h L26: CurrState == BGND_RDD_DETEC
  │
  ├─ DfsDedicatedOutBandRDDStop(pAd)  ← L1911
  │   → 声明: include/mt_rdm.h L1098
  │   → 实现: common/cmm_rdm_mt.c L8214
  │
  ├─ ops->set_off_ch_scan(pAd, CH_SWITCH_BACKGROUND_SCAN_STOP, ENUM_BGND_DFS_TYPE)  ← L1914–1915
  │
  │  #if (RDD_2_SUPPORTED == 0)  ← L1917–1923
  │   ├─ MuSwitch(pAd, 1)
  │
  └─ CurrState = BGND_SCAN_IDLE  ← L1909
```

### 14.4 dfs_zero_wait_ch_init_timeout（L1929–1976）`#if (DFS_ZEROWAIT_DEFAULT_FLOW == 1)`

```c
dfs_zero_wait_ch_init_timeout(...)
  │
  ├─ RTMPCancelTimer(&DfsZeroWaitTimer, &Cancelled)  ← L1948
  │
  └─ switch (*ch_stat):
       DFS_OUTB_CH_CAC  → DfsDedicatedOutBandSetChannel(pAd, *ch_outband, *phy_bw_outband, RDD_DEDICATED_IDX)  ← L1952
       DFS_INB_DFS_RADAR_OUTB_CAC_DONE  →  ← L1955
         ├─ dfs_get_band_by_ch(pAd, OutBandCh) → BandIdx  ← L1958
         ├─ RddIdx = (BandIdx==BAND1)?RDD_INBAND_IDX_1:RDD_INBAND_IDX_2  ← L1959
         └─ DfsDedicatedInBandSetChannel(pAd, OutBandCh, OutBandBw, FALSE, RddIdx)  ← L1968
            → 声明: include/mt_rdm.h L1174
            → 实现: common/cmm_rdm_mt.c L8619
```

---

## 第十五章：ChannelQualityDetection（L1987–2056）

### 调用链

```
ChannelQualityDetection(pAd)
  │
  ├─ 从 OneSecMibBucket 读取:  ← L2001–2003
  │   ChBusyTime = ChannelBusyTime
  │   MyTxAirTime = MyTxAirtime
  │   MyRxAirTime = MyRxAirtime
  │
  ├─ HW_IO_READ32(pAd->hdev_ctrl, 0x12250, &lv0)  ← L2005
  │   ...连续11次读取 0x12250 ~ 0x12278 (IPI 直方图寄存器)
  │   → 宏定义: include/mt_io.h L74: hw_io_read32(_hdc, _R, _pV)
  │   → 实现: hif/mt_io.c L214 (闭源，硬件寄存器读取)
  │
  ├─ TotalIPI = lv0 + ... + lv10  ← L2016
  ├─ Noisy = (lv9 + lv10) * 100 / TotalIPI  ← L2019 (if TotalIPI != 0)
  │
  ├─ HW_IO_WRITE32(pAd->hdev_ctrl, PHY_RXTD_12, CrValue)  ← L2025–2026
  │   设置 B0IrpiSwCtrlOnlyOffset(bit29) 复位并重新触发IPI
  │   → PHY_RXTD_12 寄存器地址未在本地定义，需查 include (硬件依赖)
  │
  ├─ if (CurrState == BGND_SCAN_LISTEN) → return  ← L2028–2029
  │   (扫描进行中不触发新扫描)
  │
  ├─ if (DriverTrigger && (Noisy > NoisyTH) && (TotalIPI > IPIIdleTimeTH))  ← L2031
  │   ├─ state == IDLE:  ← L2032
  │   │   → MlmeEnqueue(BGND_SCAN_REQ, TYPE_BGND_CONTINUOUS_SCAN)  ← L2035
  │   │   → RTMP_MLME_HANDLER(pAd)  ← L2036
  │   └─ state == WAIT:  ← L2037
  │       → MlmeEnqueue(BGND_SCAN_CNCL)  ← L2041
  │       → MlmeEnqueue(BGND_SCAN_REQ, CONTINUOUS_SCAN)  ← L2042
  │       → RTMP_MLME_HANDLER(pAd)  ← L2043
  │
  └─ else if (state == WAIT)  ← L2046
      ├─ PartialScanIntervalCount++
      └─ if (IntervalCount >= PartialScanInterval
              && (MyTxAirTime + MyRxAirTime < DefaultMyAirtimeUsageThreshold))  ← L2049–2050
          → MlmeEnqueue(BGND_SCAN_REQ, TYPE_BGND_PARTIAL_SCAN)  ← L2052
          → RTMP_MLME_HANDLER(pAd)  ← L2053
```

### 条件编译

- L2031：`pAd->BgndScanCtrl.DriverTrigger` 无条件编译包裹，始终可用

### 异常路径

- L2028–2029：扫描中直接 return（不抢占）
- L2018：TotalIPI == 0 → Noisy 保持 0（不除零检查处理了）

---

## 第十六章：mt_off_ch_scan（L2058–2265）`#if OFF_CH_SCAN_SUPPORT`

### 调用链

```
mt_off_ch_scan(pAd, reason, bgnd_scan_type)
  │
  │  #if (RDD_2_SUPPORTED == 0)  ← L2064 (整个函数体包在此条件下)
  │
  ├─ hc_get_chip_cap(pAd->hdev_ctrl)  ← L2066 (#ifdef WIFI_UNIFIED_COMMAND)
  │   → 实现: hw_ctrl/hdev_ctrl.c L1636: return &ph_dev->chip_cap
  │   → EXPORT_SYMBOL(hc_get_chip_cap) ← 有源码
  │
  ├─ GET_BGND_PARAM(pAd, OUTBAND_CH) 等  ← L2077–2080 (#ifdef MT_DFS_SUPPORT)
  │
  ├─ switch (reason):  ← L2115
  │
  │  case CH_SWITCH_BACKGROUND_SCAN_STOP:  ← L2116
  │   ├─ 计算 rx_path = 1<<0..rx_stream_num-1
  │   ├─ 填充 offch_cmd_cfg.work_prim_ch / work_cntrl_ch / work_bw / work_tx_strm_pth / work_rx_strm_pth
  │   ├─ offch_cmd_cfg.scan_mode = off_ch_scan_mode_stop
  │   ├─ #ifdef WIFI_UNIFIED_COMMAND  → UniCmdOffChScan(pAd, &offch_cmd_cfg)  ← L2148
  │   │   else → mt_cmd_off_ch_scan(pAd, &offch_cmd_cfg)  ← L2151
  │   │   → 都是 FW 命令
  │   ├─ MtCmdBgndScanNotify(pAd, bgnd_scan_notify)  ← L2160
  │   ├─ BfSwitch(pAd, 1)  ← L2164 (#if defined(MT_MAC) && defined(TXBF_SUPPORT))
  │   └─ MuSwitch(pAd, 1)  ← L2167 (#ifdef CFG_SUPPORT_MU_MIMO)
  │
  │  case CH_SWITCH_BACKGROUND_SCAN_START:  ← L2171
  │   ├─ MtCmdBgndScanNotify(start)  ← L2178
  │   ├─ BfSwitch(pAd, 0)  ← L2182
  │   ├─ MuSwitch(pAd, 0)  ← L2186
  │   ├─ 填充 monitor(SynB) + work(SynA) 分离配置
  │   │   mntr_tx_strm_pth=1, mntr_rx_strm_pth=0x4 (WF2)
  │   │   work_tx_strm_pth=2, work_rx_strm_pth=0x3 (WF0+WF1)
  │   ├─ scan_mode = off_ch_scan_mode_start
  │   └─ UniCmdOffChScan / mt_cmd_off_ch_scan  ← L2219–2224
  │
  │  case CH_SWITCH_BACKGROUND_SCAN_RUNNING:  ← L2227
  │   ├─ monitor 配置同 START
  │   ├─ scan_mode = off_ch_scan_mode_running
  │   └─ FW 命令
  │
  └─ default: 错误日志  ← L2257
```

### SynA/SynB 分离说明

- SynA（work）：inband 主信道（3x3 模式：WF0 + WF1 TX，WF0 + WF1 + WF2 RX）
- SynB（monitor）：outband 扫描信道（WF2 only，1x1 简单 RX）
- `dbdc_idx = 1` 固定

---

## 第十七章：mt_off_ch_scan_dedicated（L2267–2442）`#if (RDD_2_SUPPORTED == 1)`

### RDD_2 专用的 off_ch_scan

```
mt_off_ch_scan_dedicated(pAd, reason, bgnd_scan_type)
  │
  ├─ hc_get_chip_cap(pAd->hdev_ctrl)  ← L2274
  ├─ HcGetRadioPhyModeByBandIdx(pAd)  ← L2316
  │   → 实现: hw_ctrl/hdev_ctrl.c L1182
  ├─ IsChABand(PhyMode, control_ch_outband)  ← L2343
  │   → 实现: common/cmm_rdm_mt.c L357
  │
  ├─ GET_BGND_PARAM(pAd, OUTBAND/INBAND_*)  ← L2288–2308
  │   分支:
  │   BandIdx==BAND1 || (DFS_SDB+BandIdx==BAND0): → INBAND_CH_BAND1
  │   BandIdx==BAND2: → INBAND_CH_BAND2
  │
  └─ switch (reason): 与 mt_off_ch_scan 结构相同
     STOP: 恢复所有RX路径, scan_mode=stop
     START: monitor=outband, work=inband, scan_mode=start, dbdc_idx=band_idx
     RUNNING: monitor=outband, scan_mode=running, dbdc_idx=band_idx
```

**主要区别**：RDD_2 版没有 `MtCmdBgndScanNotify`、`BfSwitch`、`MuSwitch` 的 BF/MU 开关操作，没有 `TxStream`/`RxPath` 计算。

---

## 第十八章：Dedicated RX 直方图扫描

### 18.1 dedicated_rx_hist_scan_timeout（L1436–1452）

定时器超时回调 → `MlmeEnqueue(BGND_DEDICATE_RX_SCAN)` → 状态机调度到 `dedicated_rx_hist_scan_timeout_action`

### 18.2 dedicated_rx_hist_scan_timeout_action（L1455–1594）

```c
dedicated_rx_hist_scan_timeout_action(pAd, Elem)
  │
  │  #ifdef WIFI_UNIFIED_COMMAND  ← L1459–1531
  │  ├─ UniCmdGetRddIpiHist(pAd, RDD_IPI_HIST_ALL_CNT, &uni_rdd_ipi_hist_rlt)
  │  │   → 声明: include/hw_ctrl/cmm_fw_uni_cmd.h L8857
  │  │   → FW 命令（有源码）
  │  ├─ 循环 ipi_idx < (IPI_HIST_TYPE_NUM-1):
  │  │   ├─ free_cnt += sum(all)
  │  │   ├─ ipi_hist_val += sum(ipi_th .. ipi_idx .. RDD_IPI_HIST_6..RDD_IPI_HIST_10)
  │  │   │  注: 这里条件与 BackgroundScanTimeoutAction 不同:
  │  │   │  BackgroundScanTimeoutAction L666: ipi_th <= idx && idx <= RDD_IPI_HIST_10
  │  │   │  这里是 L1488: ipi_th <= idx && idx > RDD_IPI_HIST_6 && idx <= RDD_IPI_HIST_10
  │  │   │  → 即多索引>6的条件(TODO:确认这是有意区别还是bug)
  │  └─ 计算 channel_load:
  │      ipi_percent = INC_PRECISION * 100 * ipi_hist_val / free_cnt
  │      ipi_idle_ratio = (100 * INC_PRECISION) - ipi_percent
  │      self_idle_ratio = INC_PRECISION * 100 * (period - tx_assert_time/1000) / period
  │      ch_load = self_idle_ratio - ipi_idle_ratio
  │      if (self_idle_ratio <= threshold * INC_PRECISION)
  │          → state = IDLE, return
  │      ch_load = 100 * ch_load / self_idle_ratio
  │
  │  #else (非WIFI_UNIFIED_COMMAND)  ← L1532–1590
  │  ├─ mt_cmd_get_rdd_ipi_hist(pAd, RDD_IPI_HIST_ALL_CNT, &rdd_ipi_hist_rlt)
  │  └─ 同样的 channel_load 计算逻辑
  │
  └─ CurrState = BGND_SCAN_IDLE  ← L1531 / L1590
```

### 18.3 mainRadio_rx_hist_scan_timeout_action（L1345–1432）

```
mainRadio_rx_hist_scan_timeout_action(pAd, Elem)
  │
  ├─ UniCmdGetRddIpiScan(pAd, &cmd_rdd_ipi_scan, &event_rdd_ipi_hist)  ← L1368
  │   → 声明: include/hw_ctrl/cmm_fw_uni_cmd.h L8867
  │   → FW 命令
  │
  ├─ 循环天线 (antena_count=1或4):  ← L1377
  │   ├─ band_idx==1 → start_idx=4（BAND1的天线偏移）
  │   ├─ antena_idx!=-1 → 只扫指定天线
  │   └─ 读取 au4IpiHistVal[start_idx][ipi_idx] 二维数组
  │
  └─ 同样 channel_load 计算（与dedicated版逻辑一致）
```

---

## 第十九章：BfSwitch（L2461–2528）`#if defined(MT_MAC) && defined(TXBF_SUPPORT)`

### 调用链

```
BfSwitch(pAd, enabled)
  │
  ├─ hc_get_chip_wtbl_max_num(pAd)  ← L2475 (函数声明查)
  ├─ os_alloc_mem(pAd, &wtbl_raw_dw, wtbl_len)  ← L2479
  │
  ├─ if (enabled == 0):  关闭BF  ← L2477
  │   ├─ 循环 wtbl_idx=1..end_idx:
  │   │   ├─ HW_IO_READ32(pAd->hdev_ctrl, addr, ...)  ← L2494（读WTBL条目）
  │   │   ├─ NdisCopyMemory  ← L2497
  │   │   ├─ 检查 trx_cap->wtbl_d2.tibf(隐含BF)/tebf(eBF)
  │   │   │   → 记录 BFSTARecord[idx]=1(iBF)/2(eBF)/0(无)
  │   │   └─ 有BF的: CmdTxBfTxApplyCtrl(pAd, idx, 0, 0, 0, 0)  ← L2509
  │   │       → 声明: include/mcu/mt_cmd.h L9169
  │   │       → FW命令关闭BF
  │   └─ os_free_mem(wtbl_raw_dw)  ← L2513
  │
  └─ if (enabled != 0):  开启BF  ← L2514
      ├─ BFSTARecord[idx]==1 → CmdTxBfTxApplyCtrl(pAd, idx, 0, 1, 0, 0)  ← L2519
      └─ BFSTARecord[idx]==2 → CmdTxBfTxApplyCtrl(pAd, idx, 1, 0, 0, 0)  ← L2523
```

### 异常路径

- L2481–2484：`os_alloc_mem` 失败（`wtbl_raw_dw == NULL`）→ return，不恢复BF

---

## 第二十章：MuSwitch（L2529–2538）`#ifdef CFG_SUPPORT_MU_MIMO`

```
MuSwitch(pAd, enabled)
  ├─ enabled==0 → SetMuEnableProc(pAd, "0")  ← L2535
  └─ enabled!=0 → SetMuEnableProc(pAd, "1")  ← L2537
      → 声明: include/ap/ap_mumimo.h L807
      → 实现: feature/txbf/ap_mumimo.c L761
```

---

## 第二十一章：bgnd_scan_ipi_cr_init（L2444–2458）`#if (RDD_2_SUPPORTED == 1)`

```c
bgnd_scan_ipi_cr_init(pAd)
  ├─ os_zero_mem(&cmd_rdd_ipi_hist, ...)
  ├─ cmd_rdd_ipi_hist.ipi_hist_idx = RDD_SET_IPI_CR_INIT
  ├─ cmd_rdd_ipi_hist.set_val = GET_BGND_PARAM(pAd, OUTBAND_BW)
  └─ mt_cmd_set_rdd_ipi_hist(pAd, &cmd_rdd_ipi_hist)
```

---

## 第二十二章：辅助函数

### 22.1 BackgroundScanSkipChannelCheck（L29–44）

```
循环 i < SkipChannelNum
  若 Ch == SkipChannelList[i] → return TRUE
否则 return FALSE
```

### 22.2 GetABandChOffset（L46–60）`#ifdef A_BAND_SUPPORT`

返回 5G 信道的扩展信道偏移（+1/-1/0）。

### 22.3 BgndSelectBestChannel（L62–97）

```
循环 GroupChList，选 Noisy(PCCA比例)最小
  #if (RDD_2_SUPPORTED == 1): 用 max_ipi_noisy
  #else: 用 Max_PCCA_Time * 100 / (ScanDuration*1000 - Band0_Tx_Time)
```

### 22.4 FirstBgndScanChannel（L121–137）

找到 `BgndScanChList` 中第一个 `SkipChannel != 1` 的信道。

### 22.5 NextBgndScanChannel（L98–119）

从当前 channel 的下一个开始，找到第一个非 Skip 的信道。

---

## 第二十三章：`set_dfs_dedicated_rx_proc`（L941–1088）

IOCTL 处理函数（iwpriv 接口），用于手动设置 Dedicated RX 扫描。

```c
set_dfs_dedicated_rx_proc(pAd, arg)
  │
  ├─ hc_get_chip_ops(pAd->hdev_ctrl)
  ├─ get_wdev_by_ioctl_idx_and_iftype(pAd, ioctl_if, ioctl_if_type)
  │   → 声明: include/rtmp.h L12650
  ├─ wlan_config_get_ch_band(wdev)
  ├─ HcGetBandByWdev(wdev)
  ├─ sscanf(arg, "%d:%d", &ch, &bw)
  │
  ├─ ch==0 && bw==0:  → ops->set_off_ch_scan(STOP) → 禁用dedicated RX
  │
  └─ 设置信道:
      ├─ 根据 BW_20/40/80/160 计算 cen_ch
      │   涉及 N_ChannelGroupCheck, GetABandChOffset,
      │   vht80_channel_group, vht160_channel_group,
      │   vht_cent_ch_freq, wlan_operate_get_ext_cha
      ├─ ops->set_off_ch_scan(START)
      └─ UniCmdSetRddIpiHist / mt_cmd_set_rdd_ipi_hist 复位
```

### 异常路径
- L961–964：`wdev == NULL` → NDIS_STATUS_FAILURE
- L979–986：`sscanf != 2` → 格式错误日志
- L1082–1084：`arg == NULL` → NDIS_STATUS_FAILURE

---

## 第二十四章：`set_dedicated_rx_hist_proc`（L1090–1164）

设置 Dedicated RX IPI 直方图阈值和周期。

```c
set_dedicated_rx_hist_proc(pAd, arg)
  ├─ RTMPInitTimer(..., GET_TIMER_FUNCTION(dedicated_rx_hist_scan_timeout), ...)
  ├─ get_wdev_by_ioctl_idx_and_iftype
  ├─ HcGetBandByWdev
  ├─ sscanf(arg, "%d:%d", &thres, &period)
  ├─ UniCmdSetRddIpiHist / mt_cmd_set_rdd_ipi_hist 清除直方图
  └─ RTMPSetTimer(&hist_scan_timer, period)
```

---

## 第二十五章：`set_ipi_scan_ctrl_proc`（L1167–1239）`#ifdef IPI_MAINRADIO_SCAN_SUPPORT`

设置 MainRadio IPI 扫描控制（信道/BW）。

```c
set_ipi_scan_ctrl_proc(pAd, arg)
  ├─ get_wdev_by_ioctl_idx_and_iftype
  ├─ HcGetBandByWdev
  ├─ 循环所有 wdev，设置 BW:
  │   WMODE_CAP_AC → wlan_config_set_vht_bw + wlan_operate_set_vht_bw
  │   非AC → wlan_config_set_ht_bw + wlan_operate_set_ht_bw + SetCommonHtVht
  └─ wlan_operate_set_prim_ch(tgt_wdev, ch)
```

### 条件编译

- L1166：`#ifdef IPI_MAINRADIO_SCAN_SUPPORT` 整个函数

---

## 第二十六章：`set_ipi_scan_hist_proc`（L1241–1326）`#ifdef IPI_MAINRADIO_SCAN_SUPPORT`

```c
set_ipi_scan_hist_proc(pAd, arg)
  ├─ RTMPInitTimer(..., GET_TIMER_FUNCTION(mainRadio_rx_hist_scan_timeout), ...)
  ├─ rstrtok(arg, ":") → threshold:period:ant_idx
  ├─ kstrtol 转换
  ├─ UniCmdSetRddIpiScan(pAd, &cmd_rdd_ipi_scan)
  └─ RTMPSetTimer(&hist_scan_timer, dfs_ipi_period) (if success)
```

---

## 汇总

### 1. 调用链总条数

| 编号 | 入口函数 | 行号 | 直接调用的外部函数数 | 本文件函数数 | 有源码 |
|---|---|---|---|---|---|
| 1 | `BackgroundScanStateMachineInit` | 422 | 2 | 0 | StateMachineInit/SetAction |
| 2 | `BackgroundScanInit` | 447 | 8 | 1 | ops->bgnd_scan_cr_init, RTMPInitTimer |
| 3 | `BackgroundScanStart` | 539 | 4 | 1 | MlmeEnqueue |
| 4 | `BuildBgndScanChList` | 139 | 11 | 1 | 多个wlan_config/vht函数 |
| 5 | `BackgroundScanStartAction` | 590 | 3 | 2 | greenap_suspend |
| 6 | `BackgroundScanTimeoutAction` | 620 | 8 | 2 | mt_cmd_*, ops->set_off_ch_scan |
| 7 | `BackgroundScanNextChannel` | 775 | 6 | 3 | ops->set_off_ch_scan, FW命令 |
| 8 | `GenerateGroupChannelList` | 399 | 1 | 2 | — |
| 9 | `BackgroundScanCancelAction` | 758 | 2 | 0 | RTMPCancelTimer |
| 10 | `BackgroundSwitchChannelAction` | 917 | 1 | 0 | rtmp_set_channel |
| 11 | `dfs_pre_cac_get_next_detect_channel` | 1602 | 5 | 0 | 多个DFS参数 |
| 12 | `dfs_pre_cac_detect_next_channel` | 1679 | 3 | 1 | DfsDedicatedOutBandSetChannel |
| 13 | `dfs_pre_cac_start_detect` | 1731 | 1 | 1 | — |
| 14 | `DedicatedZeroWaitStartAction` | 1753 | 4 | 0 | ops->set_off_ch_scan, Dfs* |
| 15 | `DedicatedZeroWaitRunningAction` | 1810 | 6 | 1 | ops->set_off_ch_scan, Dfs* |
| 16 | `DedicatedZeroWaitStop` | 1882 | 4 | 0 | DfsDedicatedOutBandRDDStop |
| 17 | `dfs_zero_wait_ch_init_timeout` | 1930 | 3 | 0 | DfsDedicated* |
| 18 | `ChannelQualityDetection` | 1987 | 3 | 0 | HW_IO_READ/WRITE32 |
| 19 | `mt_off_ch_scan` | 2059 | 8 | 0 | FW命令+BF/MU |
| 20 | `mt_off_ch_scan_dedicated` | 2268 | 6 | 0 | FW命令 |
| 21 | `dedicated_rx_hist_scan_timeout_action` | 1455 | 2 | 0 | UniCmdGetRddIpiHist |
| 22 | `mainRadio_rx_hist_scan_timeout_action` | 1345 | 2 | 0 | UniCmdGetRddIpiScan |
| 23 | `BfSwitch` | 2462 | 4 | 0 | HW_IO_READ32, CmdTxBfTxApplyCtrl |
| 24 | `MuSwitch` | 2530 | 1 | 0 | SetMuEnableProc |
| 25 | `bgnd_scan_ipi_cr_init` | 2444 | 1 | 0 | mt_cmd_set_rdd_ipi_hist |
| 26 | `set_dfs_dedicated_rx_proc` | 941 | 12 | 0 | 多个wlan/wdev函数 |
| 27 | `set_dedicated_rx_hist_proc` | 1090 | 6 | 0 | RTMPInitTimer, FW命令 |
| 28 | `set_ipi_scan_ctrl_proc` | 1167 | 7 | 0 | wlan_config* |
| 29 | `set_ipi_scan_hist_proc` | 1241 | 4 | 0 | UniCmdSetRddIpiScan |

### 2. 涉及文件清单（本文件交叉引用）

| 文件路径 | 角色 |
|---|---|
| `common/bgnd_scan.c` | 本文件，2542行 |
| `include/bgnd_scan_cmm.h` | 核心数据结构+常量定义，215行 |
| `include/bgnd_scan.h` | 函数声明+宏，106行 |
| `include/rtmp.h` | StateMachine/MlmeEnqueue/rtmp_set_channel 声明 (13505行巨大文件) |
| `include/rtmp_timer.h` | 定时器宏 (BUILD_TIMER_FUNCTION等)，361行 |
| `include/rtmp_def.h` | WMODE_CAP_5G/AC 宏 |
| `include/mlme.h` | RTMP_MLME_HANDLER 宏 |
| `include/mt_io.h` | HW_IO_READ32/WRITE32 宏 |
| `include/mt_rdm.h` | DFS相关函数声明+GET_BGND_PARAM |
| `include/radar.h` | IS_SUPPORT_DEDICATED_ZEROWAIT_DFS |
| `include/hw_ctrl/cmm_chip.h` | `_RTMP_CHIP_OP` 结构体（ops函数指针表） |
| `include/mcu/mt_cmd.h` | FW命令函数声明 |
| `include/hw_ctrl/cmm_fw_uni_cmd.h` | Unified Command FW声明 |
| `include/hdev_ctrl.h` | hc_get_* 声明+hc_get_hw_band_idx宏 |
| `include/common/config_export.h` | wlan_config_get_* 声明 |
| `include/common/mgmt/be_export.h` | wlan_operate_set_* 声明 |
| `include/vht.h` | vht_* 声明 |
| `include/eht.h` | eht_* 声明 |
| `include/chlist.h` | N_ChannelGroupCheck 声明 |
| `include/hw_ctrl/greenap.h` | greenap_suspend/resume 声明 |
| `include/os/rt_linux.h` | NdisGetSystemUpTime 实现 |
| `include/ap/ap_mumimo.h` | SetMuEnableProc 声明 |
| `hw_ctrl/hdev_ctrl.c` | hc_get_* 实现+EXPORT_SYMBOL |
| `common/mlme.c` | MlmeEnqueue+StateMachine* 实现 |
| `common/cmm_rdm_mt.c` | DFS函数实现 (DfsDedicated*, DfsGetBgndParameter, DfsPrimToCent) |
| `common/rt_channel.c` | N_ChannelGroupCheck 实现 |
| `common/config_phy.c` | wlan_config_get_ch_band 实现 |
| `protocol/ac/config_vht.c` | wlan_config_{get,set}_vht_bw 实现 |
| `protocol/ac/mgmt_vht.c` | vht80/160_channel_group, vht_cent_ch_freq 实现 |
| `protocol/be/mgmt_eht.c` | eht320_channel_group, eht_cent_ch_freq 实现 |
| `protocol/leagcy/config_ht.c` | wlan_config_get_ht_bw 实现 |
| `os/linux/rt_linux.c` | os_zero_mem 实现 |
| `hif/mt_io.c` | hw_io_read32/write32 实现（有源码） |
| `feature/txbf/ap_mumimo.c` | SetMuEnableProc 实现 |
| `chip/` 目录下各芯片 | `ops->set_off_ch_scan` / `ops->bgnd_scan_cr_init` 实现（有源码） |
| `chip/mcu/` | FW命令实现（有源码） |

### 3. 有条件声明无定义的函数

| 函数 | 条件声明位置 | 定义存在性 | 备注 |
|---|---|---|---|
| `wlan_config_get_eht_bw` | `config_export.h` | 需确认 | `mgmt_eht.c` 中未查到定义 |
| `hc_get_chip_wtbl_max_num` | BfSwitch 中调用 | 需确认 `/hw_ctrl/` | 未在此文件范围内查 |
| `wlan_operate_get_ext_cha` | `be_export.h:287` | 需确认 | 在协议层 |
| `wlan_operate_set_ht_bw` | `be_export.h:325` | 需确认 | 在协议层 |

### 4. 条件编译宏位置汇总

| 宏名 | 出现文件位置(bgnd_scan.c行) | 分支效果 |
|---|---|---|
| `BACKGROUND_SCAN_SUPPORT` | L21, L2542 | 整个文件开关 |
| `CONFIG_AP_SUPPORT` | L25, L2540 | 整个 AP 功能块 |
| `A_BAND_SUPPORT` | L49, L58 | GetABandChOffset |
| `DOT11_VHT_AC` | L145, L168, L180, L194, L228, L266, L451, L462, L494, L499 | VHT扫描+VHT BW构建 |
| `DOT11_N_SUPPORT` | L209, L267 | 40MHz 信道组 |
| `DOT11_EHT_BE` | L148, L171, L185, L189, L239, L252, L265 | EHT 320MHz |
| `RDD_2_SUPPORTED == 1` | L70, L332, L360, L481, L506, L624, L652, L688, L720, L785, L834, L862, L893, L1758, L1770, L1885, L1917, L1923, L2064, L2267, L2445, L2459 | Dedicated RX (IPI直方图) |
| `RDD_2_SUPPORTED == 0` | L720, L785, L1758, L1885, L1917, L2064 | 传统寄存器模式 |
| `RDD_PROJECT_TYPE_2 == 1` | L487 | DBDC兼容模式 |
| `MT_DFS_SUPPORT` | L440, L471, L1597, L1977, L2076, L2101, L2113, L2287, L2329, L2341 | DFS+ZeroWait+Pre-CAC |
| `DFS_ZEROWAIT_DEFAULT_FLOW == 1` | L1761, L1790, L1817, L1862, L1929, L1976 | ZeroWait默认流程 |
| `GREENAP_SUPPORT` | L599, L601, L750, L752, L769, L771, L824, L826 | GreenAP节能 |
| `WIFI_UNIFIED_COMMAND` | L631, L633, L695, L699, L788, L789, L847, L875, L906, L953, L970, L1068, L1099, L1108, L1141, L1459, L2065, L2146, L2219, L2273, L2367, L2401 | Unified Command新接口 |
| `IPI_MAINRADIO_SCAN_SUPPORT` | L437, L439, L1166, L1239, L1343 | MainRadio IPI扫描 |
| `CFG_SUPPORT_MU_MIMO` | L726, L728, L1778, L1780, L1919, L1921, L2166, L2168, L2185, L2187, L2529, L2539 | MU-MIMO开关 |
| `MT_MAC` | L722, L724, L2163, L2165, L2181, L2183, L2461, L2528 | MT MAC层 |
| `TXBF_SUPPORT` | L722, L724, L2163, L2165, L2181, L2183, L2461, L2528 | TXBF支持 |
| `OFF_CH_SCAN_SUPPORT` | L2058, L2265 | off_ch_scan 函数编译 |
| `DFS_SDB_SUPPORT` | L2298, L2301 | DFS SDB双频 |
| `DFS_VENDOR10_CUSTOM_FEATURE` | (radar.h) | 仅体现在radar.h中 |
| `RDD_PROJECT_TYPE_2` | L487 | 非RDD_2但支持DBDC切换的版本 |

### 5. 函数指针注册和调用位置

| 函数指针 | 结构体位置 | 注册点 | 调用点（bgnd_scan.c行） |
|---|---|---|---|
| `ops->set_off_ch_scan` | cmm_chip.h:562 | 芯片init函数 | L513, L716, L804, L830, L858, L889, L990, L1065, L1784, L1853, L1914 |
| `ops->bgnd_scan_cr_init` | cmm_chip.h:563 | 芯片init函数 | L514 |
| `BgndScanFunc[]`（状态机函数表） | bgnd_scan_cmm.h:172 | L427-443（StateMachineSetAction） | 通过 StateMachinePerformAction 间接调用 |
| `StateMachineInit/SetAction` | rtmp.h L9288/9297 | L427-443 | 运行时由 `StateMachinePerformAction` 调用 |

### 6. 返回值未检查位置

| 行号 | 调用 | 返回值类型 | 风险 |
|---|---|---|---|
| L426 | `StateMachineInit` | VOID | 无返回值 |
| L428–444 | `StateMachineSetAction` | VOID | 无返回值 |
| L510 | `RTMPInitTimer` | BOOLEAN | 未检查是否成功 |
| L535–536 | `RTMPReleaseTimer` | VOID | 无返回值 |
| L573–584 | `MlmeEnqueue` | BOOLEAN | **4次未检查**—队列满时静默丢弃 |
| L587 | `RTMP_MLME_HANDLER` | 宏内RtmpMLMEUp | INT返回值未检查 |
| L616–617 | `MlmeEnqueue` + `RTMP_MLME_HANDLER` | BOOLEAN+INT | 未检查 |
| L657 | `mt_cmd_get_rdd_ipi_hist` | INT32 | **未检查**—FW命令可能失败 |
| L700 | `MtCmdMultipleMacRegAccessRead` | INT32 | **未检查** |
| L730 | `MlmeEnqueue(BGND_SCAN_DONE)` | BOOLEAN | 未检查 |
| L768 | `RTMPCancelTimer` | VOID | 无返回值 |
| L819 | `MlmeEnqueue(BGND_SWITCH_CHANNEL)` | BOOLEAN | 未检查 |
| L839 | `mt_cmd_set_rdd_ipi_hist` | INT32 | **未检查** |
| L926 | `rtmp_set_channel` | INT | **未检查**—信道切换可能失败 |
| L1065 | `ops->set_off_ch_scan` | 函数指针 | 已有NULL检查，但返回值类型未定 |
| L1146 | `UniCmdSetRddIpiHist` | INT32 | **未检查** |
| L1311 | `UniCmdSetRddIpiScan` | NDIS_STATUS | **检查了但只有错误日志，仍继续执行** |
| L1368 | `UniCmdGetRddIpiScan` | INT32 | **未检查** |
| L1477 | `UniCmdGetRddIpiHist` | INT32 | **未检查** |
| L1717 | `DfsDedicatedOutBandSetChannel` | VOID | 无返回值 |
| L1788 | `DfsDedicatedOutBandRDDStart` | VOID | 无返回值 |
| L1840, L1857 | `DfsDedicatedOutBandRDDRunning/Start` | VOID | 无返回值 |
| L1911 | `DfsDedicatedOutBandRDDStop` | VOID | 无返回值 |
| L1952 | `DfsDedicatedOutBandSetChannel` | VOID | 无返回值 |
| L1968 | `DfsDedicatedInBandSetChannel` | BOOLEAN | **未检查** |
| L2035, L2041, L2042, L2052 | `MlmeEnqueue` 多处 | BOOLEAN | **未检查** |
| L2455 | `mt_cmd_set_rdd_ipi_hist` | INT32 | **ret读了但未处理**

**重点关注**：
- `MlmeEnqueue` 返回值在 **10处以上** 未检查 — 队列满时扫描请求会静默丢失
- `mt_cmd_get_rdd_ipi_hist`(L657)、`MtCmdMultipleMacRegAccessRead`(L700)、`uni_cmd_*` 系列的 FW 命令返回值大多未检查
- `rtmp_set_channel`(L926) 返回值未检查

### 7. 静默错误位置

| 行号 | 场景 | 错误类型 | 处理方式 |
|---|---|---|---|
| L563–566 | 扫描已运行时再次请求 | TYPE重复 | 打log，return，不取消旧扫描 |
| L646–650 | `p_bgnd_scan_ch == NULL` | 空指针 | 打ERROR log return |
| L155 | `wdev == NULL` (BuildBgndScanChList) | 空指针 | 打ERROR log return |
| L1611–1614 | `pDfsParam == NULL` | 空指针 | 打ERROR log return 0 |
| L1626–1628 | OutBandCh == 0 | 无效参数 | 打ERROR log return 0 |
| L1724–1726 | OutBandCh == 0 (dfs_pre_cac_detect) | 无效参数 | 打ERROR log，不操作 |
| L1844–1849 | OutBandCh == 0 (ZeroWaitRunning) | 无可用出带信道 | 打ERROR log，自动停止 |
| L2031 | DriverTrigger条件未满足 | 非错误 | 静默返回（设计如此） |
| L2028 | 扫描中 | 不可触发 | 静默return |
| L532–536 | BackgroundScanDeInit | 解初始化 | 无错误检查 |

### 8. 涉及的其他模块

| 模块 | 文件/目录 | 关系 |
|---|---|---|
| **HW CTRL** | `hw_ctrl/hdev_ctrl.c` | hc_get_* 函数族 |
| **HW CTRL** | `include/hw_ctrl/cmm_chip.h` | RTMP_CHIP_OP 结构体 |
| **MLME** | `common/mlme.c` | MlmeEnqueue, StateMachine* |
| **DFS/RDM** | `common/cmm_rdm_mt.c` | DfsDedicated*, DfsGetBgndParameter |
| **协议层(HT)** | `protocol/leagcy/config_ht.c` | wlan_config_get_ht_bw |
| **协议层(VHT)** | `protocol/ac/config_vht.c`, `mgmt_vht.c` | VHT BW/信道组 |
| **协议层(EHT)** | `protocol/be/mgmt_eht.c` | EHT 320MHz |
| **协议层(EHT)** | `protocol/be/config_eht.c` | wlan_config_get_eht_bw (需确认) |
| **信道管理** | `common/rt_channel.c` | N_ChannelGroupCheck |
| **信道管理** | `common/config_phy.c` | wlan_config_get_ch_band |
| **FW命令** | `include/mcu/mt_cmd.h` | mt_cmd_* 系列 FW 命令 |
| **FW命令(UCMD)** | `include/hw_ctrl/cmm_fw_uni_cmd.h` | UniCmd* 系列 FW 命令 |
| **芯片实现** | `chip/` 子目录 | ops->* 函数指针实际实现 |
| **固件侧** | (不在此仓库) | FW 命令处理（MCU 命令边界（有源码，走 AndesSendCmdMsg）） |
| **定时器** | `include/rtmp_timer.h` / `os/linux/` | 定时器管理 |
| **IO** | `include/mt_io.h` / `hif/mt_io.c` | HW_IO_READ/WRITE32 |
| **GreenAP** | `include/hw_ctrl/greenap.h` | greenap_suspend/resume |
| **TXBF** | `include/mcu/mt_cmd.h` / `feature/txbf/` | CmdTxBfTxApplyCtrl |
| **MU-MIMO** | `include/ap/ap_mumimo.h` | SetMuEnableProc |
| **PHY** | `include/vht.h`, `eht.h` | 信道组判断函数 |
| **PHY寄存器映射** | 芯片相关 | PHY_RXTD_12 等物理地址 |
| **AP配置** | `ap/ap_cfg.c` 等 | set_dfs_dedicated_rx_proc等ioctl处理 |

---

## 边界标记（EXPORT_SYMBOL）

| 符号 | 文件 | 行 | 说明 |
|---|---|---|---|
| `hc_get_chip_cap` | hw_ctrl/hdev_ctrl.c | 1644 | 获取芯片能力结构体指针 |
| `hc_get_chip_ops` | hw_ctrl/hdev_ctrl.c | 1655 | 获取 ops 函数表指针 |

以上两个 EXPORT_SYMBOL 标记点是本文件可触及的有源码。其他边界：
- `ops->set_off_ch_scan` → 芯片目录实现（未 EXPORT，通过结构体注册）
- `ops->bgnd_scan_cr_init` → 芯片目录实现
- 所有 FW 命令 (`mt_cmd_*`, `UniCmd*`) → 固件处理（完全有源码）
- `hw_io_read32/write32` → `hif/mt_io.c`（硬件寄存器映射）
- MT7915/MT7916/MT7986/MT7990/MT7992 等芯片的 HW_IO 地址 → 芯片数据集

---

## 备注

1. **IPI直方图阈值计算差异**：`BackgroundScanTimeoutAction` (L666) 使用 `ipi_th <= ipi_idx && ipi_idx <= RDD_IPI_HIST_10`，而 `dedicated_rx_hist_scan_timeout_action` (L1488) 使用 `ipi_th <= ipi_idx && ipi_idx > RDD_IPI_HIST_6 && ipi_idx <= RDD_IPI_HIST_10`。前者包含所有 >=ipi_th 的 bin，后者排除了 <=RDD_IPI_HIST_6 的 bin。需确认这是设计区别还是bug。

2. **`ChannelQualityDetection` 的 IPI 读取** (L2005–2015) 使用固定寄存器地址 0x12250–0x12278，该地址仅在特定芯片上有效，未通过 ops 间接访问，芯片迁移时需要修改。

3. **`set_ipi_scan_ctrl_proc` 中 `SetCommonHtVht` 调用** (L1225) 只发生在信道不变且更新 BW 时（`ch == wdev->channel`），非所有情况都调用。

4. **`MlmeEnqueue` 队列满** 会静默丢弃消息，没有重试机制，在负载高时可能导致扫描请求丢失。

5. **dfs_zero_wait_ch_init_timeout**(L1929–1976) 仅在 `#if (DFS_ZEROWAIT_DEFAULT_FLOW == 1)` 编译。

6. **本次追溯未覆盖** `GetBgndParameter`(`cmm_rdm_mt.c` L1552) 的完整实现细节（需要更大的上下文来理解 GET_BGND_PARAM 参数枚举），以及 `_RTMP_CHIP_OP` 中 `set_off_ch_scan` 的各种芯片实现（有源码）。
