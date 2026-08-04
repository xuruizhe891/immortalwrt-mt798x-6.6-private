# ap_qload.c 全链路追溯报告

**文件版本**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`（1055 行）
**同路径副本**：`package/mtk/drivers/mt_hwifi/src/mt_wifi/ap/ap_qload.c`（内容一致）
**编译前置宏**：`#ifdef AP_QLOAD_SUPPORT`（整个文件）
**有源码说明**：MediaTek SDK，底层 Ralink NDIS 架构（2002 年起源）

---

## 0. 数据结构

### `struct _QLOAD_CTRL`（`include/rtmp.h:5426-5482`）

```c
typedef struct _QLOAD_CTRL {
    UINT8  FlgQloadEnable;              // 1=任意BSS启用WMM
    ULONG  QloadUpTimeLast;             // 上次更新时间
    UINT8  QloadChanUtil;               // 上次信道利用率(主信道)
    UINT8  QloadChanUtilCcaNavTx;       // 上次信道利用率(含CCA/NAV/TX)
    UINT32 QloadChanUtilTotal;          // 累加总忙时(主信道)
    UINT32 QloadChanUtilTotalCcaNavTx;  // 累加总忙时(含CCA/NAV/TX)
    UINT8  QloadChanUtilBeaconCnt;      // 当前计数(1~100)
    UINT8  QloadChanUtilBeaconInt;      // 周期(默认5)
    UINT32 QloadLatestChannelBusyTimePri;
    UINT32 QloadLatestChannelBusyTimeSec;

    // QLOAD_FUNC_BUSY_TIME_STATS 块
    #define QLOAD_BUSY_INTERVALS 20
    UINT32 QloadBusyCountPri[20];
    UINT32 QloadBusyCountSec[20];

    // QLOAD_FUNC_BUSY_TIME_ALARM 块
    BOOLEAN FlgQloadAlarmIsSuspended;
    UINT8   QloadAlarmBusyTimeThreshold;
    UINT8   QloadAlarmBusyNumThreshold;
    UINT8   QloadAlarmBusyNum;
    UINT8   QloadAlarmDuration;
    UINT32  QloadAlarmNumber;
    BOOLEAN FlgQloadAlarm;
    UINT32  QloadTimePeriodLast;
    UINT32  QloadBusyTimeThreshold;
} QLOAD_CTRL;
```

**字段解读**：该结构体既是忙时统计容器，也是忙时告警状态机。`QloadChanUtil*` 系列存储归一化后的信道利用率（0-255），`QloadBusyCount*` 存储分桶直方图，`QloadAlarm*` 系列是噪声环境下的迟滞告警状态机。

---

## 1. 全部调用链

### 调用链 #1：`QBSS_LoadInit`（入口）

```
ap/ap.c:546 → ap_qload.c:278 QBSS_LoadInit
调用处代码：QBSS_LoadInit(pAd);
返回值处理：VOID，无返回值
异常路径：函数内部 NULL 检查通过后 continue 跳过不满足条件的BSS
关键变量：pAd->ApCfg.BssidNum, pQloadCtrl->FlgQloadEnable
```

内部调用：

```
QBSS_LoadInit:290 → hdev_ctrl.c:1239 HcGetQloadCtrlByRf
   参数：pAd, wmode_2_rfic(PhyMode)
   返回值：QLOAD_CTRL* 或 NULL
   返回值处理：if (!pQloadCtrl) continue; —— 静默跳过
   [有源码] wmode_2_rfic 定义在 rtmp.h，实现可能跨文件

QBSS_LoadInit:301 → cmm_asic.c:500 AsicSetChBusyStat
   参数：pAd, FlgQloadEnable
   返回值：INT
   返回值处理：未检查（第301行）
   内部：cmm_asic.c:505 arch_ops->archSetChBusyStat(pAd, enable)
        → 函数指针，注册点未在源码中找到 → [有源码]

QBSS_LoadInit:318 → ap_qload.c:341 QBSS_LoadAlarmReset

QBSS_LoadAlarmReset:351 → ap_qload.c:249 QBSS_LoadAlarmBusyTimeThresholdReset
```

### 调用链 #2：`update_ap_qload_to_bcn`（入口）

```
common/mlme.c:2469 → ap_qload.c:597 update_ap_qload_to_bcn
   调用上下文：OneSecPeriodicRound 每1秒循环
   返回值处理：VOID（621行 return;）
```

内部调用：

```
update_ap_qload_to_bcn:605 → NdisGetSystemUpTime(&UpTime)
   返回值处理：未检查（系统调用，假定成功）

update_ap_qload_to_bcn:606 → ap_qload.c:646 QBSS_LoadUpdate

QBSS_LoadUpdate:662 → hdev_ctrl.c:1274 HcGetQloadCtrl
   返回值：QLOAD_CTRL*（不返回 NULL）→ 但 683 行做了 if (!pQloadCtrl) return;

QBSS_LoadUpdate:668 → hdev_ctrl.c:1286 HcGetAutoChCtrl
   受 ACS_CTCC_SUPPORT 或 OCE_SUPPORT 条件编译保护

QBSS_LoadUpdate:716 → hc_radio_query_by_wdev (hdev_ctrl.h:212)
   返回值：INT (HC_STATUS_OK or not)
   返回值处理：第717行 if (...) return; —— 错误时直接返回，不更新

QBSS_LoadUpdate:767 → pAd->OneSecMibBucket.ChannelBusyTime（直接读MIB桶）
   无函数调用，是内存读取

QBSS_LoadUpdate:703 → ap_qload.c:249 QBSS_LoadAlarmBusyTimeThresholdReset
   仅在 QLOAD_FUNC_BUSY_TIME_ALARM 且 TimePeriod 变化时调用

QBSS_LoadUpdate:873 → ap_qload.c:114 QBSS_LoadAlarm（当 FlgIsAlarmNeeded）
   → 内部调用链：
      QBSS_LoadAlarm:128 → ap_qload.c:395 QBSS_LoadAlarmSuspend（static）
      QBSS_LoadAlarm:180 → MlmeAllocateMemory（宏→os_alloc_mem）
         返回值处理：第182行 if (NStatus != NDIS_STATUS_SUCCESS) continue;
      QBSS_LoadAlarm:191 → MgtMacHeaderInit（封装管理帧头）
      QBSS_LoadAlarm:195 → MakeOutgoingFrame（组帧宏）
      QBSS_LoadAlarm:199 → MiniportMMRequest → [有源码 - NDIS层]
      QBSS_LoadAlarm:200 → MlmeFreeMemory（宏→os_free_mem）
      QBSS_LoadAlarm:207 → wapp_handle_sta_disassoc（wapp.h:230）
         受 MAP_R2 条件编译保护
      QBSS_LoadAlarm:209 → mac_entry_delete → [有源码]
      QBSS_LoadAlarm:215 → wlan_operate_set_ht_bw → [有源码]
      QBSS_LoadAlarm:218 → ap_qload.c:370 QBSS_LoadAlarmResume
      QBSS_LoadAlarm:227 → RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...)
         返回值处理：未检查（第227行）
         [有源码] CMDTHREAD_CHAN_RESCAN 内部命令ID

update_ap_qload_to_bcn:615 → UpdateBeaconHandler (bcn.h:188)
   返回值处理：VOID
   [有源码 - Beacon管理模块]
```

### 调用链 #3：`QBSS_LoadUpdate`（也可被 `hotspot.c:1145` 调用）

```
feature/hs_r2/hotspot.c:1137 → hotspot_update_ap_qload_to_bcn
   每隔2个 OneSecPeriodicRound 调用
   内部：hotspot.c:1145 → ap_qload.c:646 QBSS_LoadUpdate(pAd, UpTime)
```

### 调用链 #4：`MakeQBSSLoadIe`（Beacon/Probe Response 中插入 QBSS Load IE）

```
ap_qload.c:495 → MakeQBSSLoadIe
   参数：pAd, wdev, pMbss, apidx, pFrameLen, pFrame
   内部调用：
   MakeQBSSLoadIe:506 → hdev_ctrl.c:1253 hc_get_qload_by_wdev
       返回值：VOID*（实际是 QLOAD_CTRL*）
       返回值处理：第508行 if (pQloadCtrl && pQloadCtrl->FlgQloadEnable != 0)
       受 CONFIG_HOTSPOT_R2 保护的分支：
          第511行 → QBSS_LoadElementAppend_HSTEST
       常规分支：
          第514行 → QBSS_LoadElementAppend
```

### 调用链 #5：`QBSS_LoadElementAppend` 和 `QBSS_LoadElementAppend_HSTEST`

```
QBSS_LoadElementAppend_HSTEST:521 (受 CONFIG_HOTSPOT_R2 保护)
   → MakeOutgoingFrame(组帧宏)
   返回：ElmLen（实际帧长度）

QBSS_LoadElementAppend:570
   → MakeOutgoingFrame(组帧宏)
   返回：ElmLen
```

### 调用链 #6：`QBSS_LoadStatusClear`

```
ap_qload.c:898 → QBSS_LoadStatusClear(wdev)
   → hc_get_qload_by_wdev(wdev) 取值
   返回值处理：if (pQloadCtrl) 检查后才操作
   被 Set_QloadClr_Proc 调用
```

### 调用链 #7：`Set_QloadClr_Proc` / `Show_QoSLoad_Proc` / `Set_QloadAlarmTimeThreshold_Proc` / `Set_QloadAlarmNumThreshold_Proc`

```
ap_cfg.c:1680-1682 → ap_qload.c 中的 iwpriv 命令处理函数
   注册方式：ap_cfg.c 中 iwpriv 命令表
   {"qloadclr", Set_QloadClr_Proc}
   {"qloadalarmtimethres", Set_QloadAlarmTimeThreshold_Proc}
   {"qloadalarmnumthres", Set_QloadAlarmNumThreshold_Proc}
   {"qload", Show_QoSLoad_Proc} (ap_cfg.c:2752)

   这些函数的返回值全部是 return TRUE; —— 永远返回成功
```

### 调用链 #8：`cfg80211drv.c` 读取信道忙时

```
os/linux/cfg80211/cfg80211drv.c:3010
   → HcGetQloadCtrl(pAd)
   → pQloadCtrl->QloadLatestChannelBusyTimePri
   → pQloadCtrl->QloadLatestChannelBusyTimeSec
   返回值处理：无检查，直接赋值到 pSurveyInfo
```

### 调用链 #9：OCE 模块读取信道利用率

```
feature/oce/oce.c:806 → HcGetQloadCtrl(pAd)
   → pQloadCtrl->QloadChanUtilCcaNavTx
   → pQloadCtrl->QloadChanUtil
   返回值处理：无 NULL 检查（oce.c:806）
```

### 调用链 #10：`ap_mgmt_sync.c` 插入 QBSS Load IE（构建 Association Response/Beacon 帧）

```
common/fsm/ap_mgmt_sync.c:960 → hc_get_qload_by_wdev(wdev)
   → 条件判断 pQloadCtrl && pQloadCtrl->FlgQloadEnable != 0
   → QBSS_LoadElementAppend_HSTEST 或 QBSS_LoadElementAppend
   受 AP_QLOAD_SUPPORT + CONFIG_HOTSPOT_R2 控制
```

### 调用链 #11：`QBSS_LoadAlarm`（异常处理主路径，已在 #2 中展开）

### 调用链 #12：`mlme.c` 调试打印

```
common/mlme.c:2501 → ap_qload.c:934 Show_QoSLoad_Proc
   上下文：MAC异常条件触发时打印qload统计信息
```

---

## 2. 涉及文件清单（行号范围）

| 文件 | 行号范围 | 角色 |
|---|---|---|
| `ap/ap_qload.c` | 1-1055 | 主分析文件 |
| `include/rtmp.h` | 5426-5482 | QLOAD_CTRL 结构体定义 |
| `include/ap/ap.h` | 443-463 | 函数声明（AP_QLOAD_SUPPORT 保护） |
| `include/hdev_ctrl.h` | 33, 195-197, 212, 262-263 | HcGetQloadCtrl 等函数声明 |
| `include/hw_ctrl/cmm_asic.h` | 524 | archSetChBusyStat 函数指针声明 |
| `include/bcn.h` | 188-200 | UpdateBeaconHandler 声明 |
| `include/feature/wapp/wapp.h` | 230-232 | wapp_handle_sta_disassoc 声明 |
| `include/os/rt_none.h` | 722-724 | MlmeAllocateMemory/MlmeFreeMemory 宏 |
| `hw_ctrl/hdev_ctrl.c` | 1234-1281, 2046-2062 | HcGetQloadCtrlByRf, hc_get_qload_by_wdev, HcGetQloadCtrl, hc_is_sw_wcid, hc_is_sw_sta_enable |
| `hw_ctrl/cmm_asic.c` | 500-511 | AsicSetChBusyStat（含函数指针调用） |
| `ap/ap.c` | 546 | QBSS_LoadInit 调用点 |
| `ap/ap_cfg.c` | 607-618, 1679-1683, 2751-2753 | iwpriv 命令注册 |
| `common/mlme.c` | 2469, 2501 | update_ap_qload_to_bcn / Show_QoSLoad_Proc 调用点 |
| `common/fsm/ap_mgmt_sync.c` | 753-972 | 帧构造中插入 QBSS Load IE |
| `feature/oce/oce.c` | 806, 821-833 | OCE ESP 信息元素中读取 QloadChanUtil |
| `feature/hs_r2/hotspot.c` | 1137-1145 | hotspot_update_ap_qload_to_bcn |
| `os/linux/cfg80211/cfg80211drv.c` | 3009-3017 | survey info 填充信道忙时 |

---

## 3. 有条件声明但函数定义未在当前搜索范围找到的函数

| 函数名 | 声明位置 | 类型 | 说明 |
|---|---|---|---|
| `archSetChBusyStat` (函数指针) | `cmm_asic.h:524` | `_RTMP_ARCH_OP` 成员 | 注册点未在开放源码中找到 → 有源码 |
| `wapp_handle_sta_disassoc` | `wapp.h:230` | 普通函数 | WAPP 模块，闭源或另建编译单元 |
| `mac_entry_delete` | (rtmp.h) | 普通函数 | MAC 表操作，有源码 |
| `wlan_operate_set_ht_bw` | (hdev_ctrl) | 普通函数 | 硬件控制层，有源码 |
| `MgtMacHeaderInit` | (mgmt.h) | 普通函数 | 管理帧头构造，有源码 |
| `MiniportMMRequest` | `rtmp.h:8966` | NDIS 接口 | 底半部管理帧发送 → 有源码 |
| `RTEnqueueInternalCmd` | (rtmp.h) | 系统命令队列 | 内部命令队列，有源码 |
| `UpdateBeaconHandler` | `bcn.h:188` | 普通函数 | Beacon 更新，有源码 |
| `NdisGetSystemUpTime` | (os/rt_*) | OS 抽象 | 系统时钟，由 OS 抽象层实现 |
| `NdisZeroMemory` | (os/rt_*) | OS 抽象宏 | 内存清零 |
| `os_str_tol` | (os/rt_*) | OS 抽象 | 字符串转数字 |
| `entry_get` | (rtmp.h) | 宏/内联 | MAC 表条目获取 |
| `VALID_UCAST_ENTRY_WCID` | (rtmp.h) | 宏 | WCID 合法性检查 |

---

## 4. 条件编译宏出现位置汇总

| 宏名 | 影响位置（行号） | 作用 |
|---|---|---|
| `AP_QLOAD_SUPPORT` | 31, 1054 | 整个文件编译开关 |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | 80-87, 94, 260, 307-319, 344-352, 373-377, 398-402, 451-460, 482-493, 655-658, 699-706, 749-759, 782-792, 834-880, 909-914, 1017-1023, 1045-1050 | 告警功能控制 |
| `QLOAD_FUNC_BUSY_TIME_STATS` | 307-311, 5456-5459, 739-748, 771-781, 904-907, 936-964 | 忙时分桶统计 |
| `DOT11_N_SUPPORT` / `DOT11N_DRAFT3` | 119-126, 134-221, 712-763 | HT 20/40 带宽切换逻辑 |
| `SW_CONNECT_SUPPORT` | 130-132, 162-165 | 软件 STA 模式跳过断开 |
| `MAP_R2` | 205-208 | EasyMesh R2 通知 |
| `CONFIG_HOTSPOT_R2` | 509-514, 520-551, 963-968 | HotSpot 2.0 QLoad 测试模式 |
| `DOT11K_RRM_SUPPORT` | 286-288 | 802.11k RRM 使能时也启动 QBSS Load |
| `ACS_CTCC_SUPPORT` | 666-669, 728-730 | 中国电信 ACS 自动信道选择 |
| `OCE_SUPPORT` | 659-661, 666-669, 806-813, 828-830 | OCE 信道利用率变化时触发 Beacon 更新 |
| `OFFCHANNEL_SCAN_FEATURE` | 722-724 | offchannel 扫描期间跳过辅信道检查 |
| `MT_MAC` | cmm_asic.c:502 | 架构操作函数指针调用 |
| `CONFIG_HOTSPOT` | hotspot.c:1136 | HotSpot 功能整体开关 |

---

## 5. 所有函数指针注册和调用位置

### 5.1 `arch_ops->archSetChBusyStat`

- **声明**：`include/hw_ctrl/cmm_asic.h:524` — `INT (*archSetChBusyStat)(struct _RTMP_ADAPTER *pAd, BOOLEAN enable);`
- **调用**：`hw_ctrl/cmm_asic.c:505-506`
  ```
  if (arch_ops->archSetChBusyStat)
      return arch_ops->archSetChBusyStat(pAd, enable);
  ```
- **注册点**：**未在开放源码中找到** → `[有源码]`。这意味着 `archSetChBusyStat` 的实现在编译的预编译对象或芯片专属二进制中。
- **调用此函数指针的父函数**：`AsicSetChBusyStat`（`cmm_asic.c:500`）
- **父函数被调用处**：`ap_qload.c:301`

### 5.2 其他函数指针（声明但不在本文件直接调用）

不在 `ap_qload.c` 直接调用的 `_RTMP_ARCH_OP` 成员不在本报告范围内。如需完整追踪 `struct _RTMP_ARCH_OP` 所有函数指针，需单独审计 `include/hw_ctrl/cmm_asic.h`。

---

## 6. 所有返回值没被检查的地方

| 行号 | 调用者 | 未检查的调用 | 风险 |
|---|---|---|---|
| 301 | `QBSS_LoadInit` | `AsicSetChBusyStat(pAd, pQloadCtrl->FlgQloadEnable)` | ASIC 配置失败无告警 |
| 605 | `update_ap_qload_to_bcn` | `NdisGetSystemUpTime(&UpTime)` | 获取系统时间失败可能使用垃圾值 |
| 615 | `update_ap_qload_to_bcn` | `UpdateBeaconHandler(pAd, wdev, BCN_REASON(...))` | Beacon 更新失败无反馈 |
| 199 | `QBSS_LoadAlarm` | `MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL)` | Deauth 帧发送失败无告警 |
| 200 | `QBSS_LoadAlarm` | `MlmeFreeMemory(pOutBuffer)` | 宏展开，通常不失败 |
| 209 | `QBSS_LoadAlarm` | `mac_entry_delete(pAd, pEntry, TRUE)` | STA 删除失败无反馈 |
| 215 | `QBSS_LoadAlarm` | `wlan_operate_set_ht_bw(...)` | 带宽切换失败无反馈 |
| 218 | `QBSS_LoadAlarm` | `QBSS_LoadAlarmResume(pAd)` | 恢复告警失败无反馈 |
| 227 | `QBSS_LoadAlarm` | `RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...)` | 信道切换命令入队失败无反馈 |
| 506-514 | `MakeQBSSLoadIe` | `hc_get_qload_by_wdev(wdev)` 返回值做了 NULL 检查但 `HcGetQloadCtrlByRf` 在 290 行的返回值检查只 `continue`（可接受） | — |
| 806 | `oce.c` (外部) | `HcGetQloadCtrl(pAd)` 的返回值未做 NULL 检查 | OCE 中指针解引用可能崩溃 |
| 3010-3016 | `cfg80211drv.c` (外部) | `HcGetQloadCtrl(pAd)` 的返回值未做 NULL 检查 | Survey 信息可能使用无效数据 |

---

## 7. 所有错误被静默消耗的地方

这里的"静默消耗"定义为：函数确实检查了错误条件，但仅通过 `MTWF_DBG` 打印一行日志（且仅在特定 DBG_LVL 下可见）就继续执行，没有任何通知机制。

| 行号 | 位置 | 代码片段 | 说明 |
|---|---|---|---|
| 183-188 | `QBSS_LoadAlarm` | `if (NStatus != NDIS_STATUS_SUCCESS) { MTWF_DBG(... "MlmeAllocateMemory fail"); continue; }` | 内存分配失败，打一行 DBG 日志后跳过当前 STA；日志级别 `DBG_LVL_INFO`，在发布固件中可能不可见 |
| 291-292 | `QBSS_LoadInit` | `if (!pQloadCtrl) continue;` | HcGetQloadCtrlByRf 返回 NULL 时完全静默跳过 |
| 680 | `QBSS_LoadUpdate` | `if ((wdev == NULL) ...) { MTWF_DBG(... "wdev is NULL\n"); return; }` | wdev 为 NULL 时打印一行 `DBG_LVL_ERROR` 后返回 |
| 684 | `QBSS_LoadUpdate` | `if (!pQloadCtrl) return;` | 虽然 HcGetQloadCtrl 几乎不返回 NULL，但检查后无日志直接返回 |
| 679 | `QBSS_LoadUpdate` | `MTWF_DBG(pAd, DBG_CAT_CFG, DBG_SUBCAT_MISC, DBG_LVL_ERROR, "wdev is NULL\n");` | 仅日志，无状态反馈 |
| 509-514 | `MakeQBSSLoadIe` | 当 `pQloadCtrl` 为 NULL 或 `FlgQloadEnable==0`，什么都不插入，原有 FrameLen 不变 | 静默跳过 IE 插入 |
| 576-577 | `QBSS_LoadElementAppend` | `if (pQloadCtrl->FlgQloadEnable == 0) return 0;` | 禁用状态返回 0 字节长度，调用者不做区分 |
| 579-580 | `QBSS_LoadElementAppend` | `if (!(apidx < MAX_BEACON_NUM)) return 0;` | apidx 越界返回 0，调用者不做区分 |
| 532-535 | `QBSS_LoadElementAppend_HSTEST` | 同上 | 同样的静默返回 |

---

## 8. 涉及的其他模块名称

| 模块 | 文件 | 与本文件的交互方式 |
|---|---|---|
| **hdev_ctrl** (硬件设备控制) | `hw_ctrl/hdev_ctrl.c` | 提供 `HcGetQloadCtrl`, `HcGetQloadCtrlByRf`, `hc_get_qload_by_wdev`, `HcGetAutoChCtrl`, `hc_is_sw_wcid`, `hc_is_sw_sta_enable`, `hc_radio_query_by_wdev` |
| **cmm_asic** (ASIC操作) | `hw_ctrl/cmm_asic.c` | 提供 `AsicSetChBusyStat`，内部调用 `arch_ops->archSetChBusyStat` 函数指针 |
| **ap_cfg** (iwpriv 配置) | `ap/ap_cfg.c` | 注册 `qload`, `qloadclr`, `qloadalarmtimethres`, `qloadalarmnumthres` 命令 |
| **mlme** (MLME状态机) | `common/mlme.c` | 每秒调用 `update_ap_qload_to_bcn`；异常时调用 `Show_QoSLoad_Proc` |
| **ap_mgmt_sync** (管理帧同步) | `common/fsm/ap_mgmt_sync.c` | 在 Beacon/Probe Response/Assoc Response 帧构造中插入 QBSS Load IE |
| **oce** (OCE优化) | `feature/oce/oce.c` | 读取 `QloadChanUtilCcaNavTx` 和 `QloadChanUtil` 计算 ESP 信息元素 |
| **hotspot** (HotSpot 2.0) | `feature/hs_r2/hotspot.c` | 独立的 `hotspot_update_ap_qload_to_bcn` 也调用 `QBSS_LoadUpdate` |
| **cfg80211** (内核无线框架) | `os/linux/cfg80211/cfg80211drv.c` | 读取 `QloadLatestChannelBusyTimePri/Sec` 填充 survey info |
| **wapp** (无线应用层协议) | (wapp模块) | `wapp_handle_sta_disassoc` 在 MAP_R2 场景下被调用 |
| **bcn** (Beacon管理) | (bcn模块) | `UpdateBeaconHandler` 在 QBSS Load 更新后触发 Beacon 刷新 |
| **NDIS OS 抽象层** | `include/os/rt_none.h` 等 | `MlmeAllocateMemory`, `MlmeFreeMemory`, `NdisGetSystemUpTime`, `NdisZeroMemory`, `os_str_tol` |

---

## 附：关键数据流总结

### 数据流方向

```
AP启动 → ap.c → QBSS_LoadInit → AsicSetChBusyStat(enable)
                                   ↓
每秒心跳 → mlme.c → update_ap_qload_to_bcn → QBSS_LoadUpdate
                                                ↓
                                          OneSecMibBucket.ChannelBusyTime
                                          (MIB 桶, 硬件定期更新)
                                                ↓
                                          累积 → 归一化 → QloadChanUtil(0-255)
                                                ↓
                                          (可选告警) → QBSS_LoadAlarm
                                                ↓
Beacon/Probe Resp 构建 → MakeQBSSLoadIe → QBSS_LoadElementAppend → 帧写入
                                                ↓
iwpriv 查询 → Show_QoSLoad_Proc → 打印忙时分桶统计
iwpriv 设置 → Set_Qload*_Proc → 修改告警阈值
```

### 告警状态机

```
(QloadAlarmDuration == 0) + (BusyOverThreshold计数 >= NumThreshold)
    → FlgIsAlarmNeeded = TRUE → QBSS_LoadAlarm
    → 挂起告警 → 尝试切20M或切信道 → 恢复告警
    → 锁定 QBSS_LOAD_ALARM_DURATION(100 TBTT) 内不重复触发
```

---

*报告生成时间：2026-07-12*
*追溯深度：完整函数调用链 + 条件编译全分支 + 返回值处理 + 有源码标注*
