# ap_qload.c — 全链追溯报告

> 文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`（1055行）
> 日期：2026-07-11
> 目标：追溯调用链到有源码，列出所有条件编译分支

---

## 一、文件结构总览

| 区间（行号） | 内容 | 条件编译守卫 |
|---|---|---|
| 1–27 | 版权 + Abstract | 无 |
| 29 | `#include "rt_config.h"` | 无 |
| 31 | `#ifdef AP_QLOAD_SUPPORT` — 全文件编译开关 | `AP_QLOAD_SUPPORT` |
| 33–56 | `struct _ELM_QBSS_LOAD` — IE 结构体 | 无 |
| 58–74 | 常量：Element ID=11，Length=5，告警阈值 | 部分 `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` |
| 77–87 | 函数前向声明 | `QLOAD_FUNC_BUSY_TIME_ALARM` |
| 94–260 | `QBSS_LoadAlarm()` + `QBSS_LoadAlarmBusyTimeThresholdReset()` | `QLOAD_FUNC_BUSY_TIME_ALARM` |
| 278–323 | `QBSS_LoadInit()` | 无（内部含子守卫） |
| 341–353 | `QBSS_LoadAlarmReset()` | 含 `QLOAD_FUNC_BUSY_TIME_ALARM` |
| 370–378 | `QBSS_LoadAlarmResume()` | 含 `QLOAD_FUNC_BUSY_TIME_ALARM` |
| 395–403 | `QBSS_LoadAlarmSuspend()` | 含 `QLOAD_FUNC_BUSY_TIME_ALARM` |
| 420–429 | `QBSS_LoadBusyTimeGet()` | 无 |
| 448–460 | `QBSS_LoadIsAlarmIssued()` | 含 `QLOAD_FUNC_BUSY_TIME_ALARM` |
| 478–493 | `QBSS_LoadIsBusyTimeAccepted()` | 含 `QLOAD_FUNC_BUSY_TIME_ALARM` |
| 495–518 | `MakeQBSSLoadIe()` | 含 `CONFIG_HOTSPOT_R2` |
| 521–551 | `QBSS_LoadElementAppend_HSTEST()` | `CONFIG_HOTSPOT_R2` |
| 570–595 | `QBSS_LoadElementAppend()` | 无 |
| 597–621 | `update_ap_qload_to_bcn()` | 无 |
| 646–881 | `QBSS_LoadUpdate()` | 内部含多分支 |
| 898–916 | `QBSS_LoadStatusClear()` | 含子守卫 |
| 934–967 | `Show_QoSLoad_Proc()` | 含 `QLOAD_FUNC_BUSY_TIME_STATS` |
| 985–997 | `Set_QloadClr_Proc()` | 无 |
| 1015–1025 | `Set_QloadAlarmTimeThreshold_Proc()` | `QLOAD_FUNC_BUSY_TIME_ALARM` |
| 1043–1051 | `Set_QloadAlarmNumThreshold_Proc()` | `QLOAD_FUNC_BUSY_TIME_ALARM` |
| 1054 | `#endif /* AP_QLOAD_SUPPORT */` | 无 |

---

## 二、调用链追溯（函数级别）

### 2.1 `QBSS_LoadInit()` (L278)

→ 来自外部调用者（注册点未在此文件内，声明于 `include/ap/ap.h:446`）

```
ap_qload.c:QBSS_LoadInit(pAd)
├── pQloadCtrl = HcGetQloadCtrlByRf(pAd, wmode_2_rfic(...))
│   ├── [OPEN] hw_ctrl/hdev_ctrl.c:1239  — 通过 pAd->hdev_ctrl->HwResourceCfg.PhyCtrl.QloadCtrl 获取
│   └── wmode_2_rfic(...) — 宏，将 PhyMode 映射到 RFIC 位掩码 [OPEN: rtmp.h]
├── AsicSetChBusyStat(pAd, enabled)
│   ├── [OPEN] hw_ctrl/cmm_asic.c:500
│   │   └── → arch_ops->archSetChBusyStat(pAd, enable)
│   │       └── [CLOSED] 函数指针，由闭源二进制填充（chip/mac_mt/ 或 prebuilt obj）
├── NdisZeroMemory(...) → memset [OPEN, include/os/rt_linux.h:512]
└── QBSS_LoadAlarmReset(pAd)  [L341, 本文件内，条件编译]
    └── QBSS_LoadAlarmBusyTimeThresholdReset() [L249, 本文件内]
```

### 2.2 `MakeQBSSLoadIe()` (L495) + `update_ap_qload_to_bcn()` (L597)

```
ap_qload.c:MakeQBSSLoadIe(pAd, wdev, pMbss, apidx, pFrameLen, pFrame)
├── pQloadCtrl = hc_get_qload_by_wdev(wdev)
│   └── [OPEN] hw_ctrl/hdev_ctrl.c:1253 — 通过 wdev→hdev_ctrl→HwResourceCfg.PhyCtrl.QloadCtrl
├── [CONFIG_HOTSPOT_R2] QBSS_LoadElementAppend_HSTEST()
│   └── MakeOutgoingFrame() [OPEN: common/mlme.c:5000]
└── QBSS_LoadElementAppend()
    └── MakeOutgoingFrame() [OPEN: common/mlme.c:5000]
```

```
ap_qload.c:update_ap_qload_to_bcn(pAd)
├── NdisGetSystemUpTime(&UpTime)
│   └── [OPEN] RtmpOsGetSystemUpTime() [macro, include/os/rt_drv.h:236]
├── QBSS_LoadUpdate(pAd, UpTime) [L646, 本文件]
└── UpdateBeaconHandler(pAd, wdev, BCN_UPDATE_IE_CHG)
    └── [OPEN] common/bcn.c:1556 — 更新信标帧
```

### 2.3 `QBSS_LoadUpdate()` (L646) — 核心函数

```
ap_qload.c:QBSS_LoadUpdate(pAd, UpTime)
├── HcGetQloadCtrl(pAd) [OPEN: hdev_ctrl.c:1274]
├── [OCE_SUPPORT] HcGetAutoChCtrl(pAd) [OPEN: hdev_ctrl.c:1286]
│
├── 计算 TimePeriod
│   └── [QLOAD_FUNC_BUSY_TIME_ALARM] QBSS_LoadAlarmBusyTimeThresholdReset() [本文件]
│
├── hc_radio_query_by_wdev(wdev, &oper)
│   └── [OPEN] hdev_ctrl.c:424
│       └── → ctrl->hdev_ops->radio_info(wdev, oper)
│           └── [CLOSED] 函数指针表 mtk_hdev_ops，由闭源层填充
│
├── 读取忙时数据:
│   ├── pAd->OneSecMibBucket.ChannelBusyTimeCcaNavTx  [仅读取]
│   │   └── 该结构体由有源码层 / MCU 命令 每 1 秒更新
│   └── pAd->OneSecMibBucket.ChannelBusyTime [仅读取]
│       └── 同样由闭源层填充 (参见 chip/mcu/andes_mt.c 填充 PdCount 等字段)
│
├── [QLOAD_FUNC_BUSY_TIME_STATS] 忙时统计直方图
│   └── 仅在内存中累加 pQloadCtrl->QloadBusyCountPri/Sec[]
│
└── [QLOAD_FUNC_BUSY_TIME_ALARM] 告警逻辑
    ├── 累加 QloadAlarmBusyNum
    ├── 累加 QloadAlarmDuration
    └── 触发 QBSS_LoadAlarm() [L114, 本文件]
        ├── HcGetQloadCtrl(pAd) [OPEN]
        ├── QBSS_LoadAlarmSuspend() [L395, 本文件]
        ├── [SW_CONNECT_SUPPORT] hc_is_sw_sta_enable() [OPEN?]
        ├── [DOT11_N_SUPPORT/DOT11N_DRAFT3] 遍历 BSS/MAC 表:
        │   ├── wlan_operate_get_ext_cha() / wlan_operate_get_ht_bw()
        │   │   └── [OPEN: wdev?] 操作函数
        │   ├── wlan_config_get_ch_band() [OPEN]
        │   ├── entry_get() → pMacTable [OPEN]
        │   ├── IS_ENTRY_CLIENT() [OPEN: macro]
        │   ├── RTMPSendWirelessEvent() [OPEN: rtmp_def.h macro]
        │   ├── MlmeAllocateMemory()
        │   │   └── [OPEN: include/os/rt_linux.h:518] → os_alloc_mem()
        │   ├── MgtMacHeaderInit() [OPEN: common/mlme.c:4937]
        │   ├── MakeOutgoingFrame() [OPEN: common/mlme.c:5000]
        │   ├── MiniportMMRequest() [OPEN: common/cmm_data.c:947]
        │   ├── MlmeFreeMemory() [OPEN: include/os/rt_linux.h:519] → os_free_mem()
        │   ├── [MAP_R2] wapp_handle_sta_disassoc() [OPEN: feature/wapp/]
        │   ├── mac_entry_delete() [OPEN: common/mgmt/mgmt_entrytb.c:2393]
        │   └── wlan_operate_set_ht_bw() [OPEN]
        └── [非D3分支] RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...)
            └── [OPEN: common/cmm_cmd.c:135]
```

### 2.4 Proc 函数（ioctl 接口）

```
Set_QloadClr_Proc()          ─→ QBSS_LoadStatusClear() [本文件]
Set_QloadAlarmTimeThreshold_Proc() ─→ os_str_tol() [OPEN: mt_os_util.h]
                                   └→ QBSS_LoadAlarmReset() [本文件]
Set_QloadAlarmNumThreshold_Proc()  ─→ os_str_tol() [OPEN]
Show_QoSLoad_Proc()           ─→ 读取 QloadBusyCountPri/Sec[] [本文件 - OPEN]
```

所有以上 proc 函数注册于 `ap/ap_cfg.c` 的 `iwpriv` 命令表：
```
{"qload",                  Show_QoSLoad_Proc}
{"qloadclr",               Set_QloadClr_Proc}
{"qloadalarmtimethres",    Set_QloadAlarmTimeThreshold_Proc}
{"qloadalarmnumthres",     Set_QloadAlarmNumThreshold_Proc}
```

---

## 三、外部调用汇总表

### 3.1 OPEN 源码 — 函数实现完全在仓库内

| 被调函数 | 定义文件 | 行号 | 归属模块 |
|---|---|---|---|
| `HcGetQloadCtrl()` | `hw_ctrl/hdev_ctrl.c` | 1274 | MTK HDEV CTRL |
| `HcGetQloadCtrlByRf()` | `hw_ctrl/hdev_ctrl.c` | 1239 | MTK HDEV CTRL |
| `hc_get_qload_by_wdev()` | `hw_ctrl/hdev_ctrl.c` | 1253 | MTK HDEV CTRL |
| `HcGetAutoChCtrl()` | `hw_ctrl/hdev_ctrl.c` | 1286 | MTK HDEV CTRL |
| `HcIsRadioAcq()` | `hw_ctrl/hdev_ctrl.c` | 同上 | MTK HDEV CTRL |
| `hc_radio_query_by_wdev()` | `hw_ctrl/hdev_ctrl.c` | 424 | MTK HDEV CTRL |
| `AsicSetChBusyStat()` | `hw_ctrl/cmm_asic.c` | 500 | MTK ASIC |
| `MakeOutgoingFrame()` | `common/mlme.c` | 5000 | MLME |
| `MgtMacHeaderInit()` | `common/mlme.c` | 4937 | MLME |
| `MiniportMMRequest()` | `common/cmm_data.c` | 947 | DATA |
| `mac_entry_delete()` | `common/mgmt/mgmt_entrytb.c` | 2393 | MGMT |
| `RTEnqueueInternalCmd()` | `common/cmm_cmd.c` | 135 | CMD |
| `UpdateBeaconHandler()` | `common/bcn.c` | 1556 | BEACON |
| `NdisZeroMemory()` | 宏 → `memset()` | — | OS 适配 |
| `NdisGetSystemUpTime()` | 宏 → `RtmpOsGetSystemUpTime()` | — | OS 适配 |
| `os_str_tol()` | `include/common/mt_os_util.h` | 102 | OS 工具 |
| `MlmeAllocateMemory()` | 宏 → `os_alloc_mem()` | — | OS 适配 |
| `MlmeFreeMemory()` | 宏 → `os_free_mem()` | — | OS 适配 |
| `RTMPSendWirelessEvent()` | 宏 → `RtmpOsSendWirelessEvent()` | — | OS 适配 |
| `wlan_operate_get_ext_cha()` | 见 `wdev` 模块 | — | WDEV OPS |
| `wlan_operate_get_ht_bw()` | 见 `wdev` 模块 | — | WDEV OPS |
| `wlan_config_get_ch_band()` | 见 `wdev` 模块 | — | WDEV OPS |
| `wlan_operate_set_ht_bw()` | 见 `wdev` 模块 | — | WDEV OPS |
| `entry_get()` | `mgmt_entrytb.c:2393` | — | MGMT |
| `IS_ENTRY_CLIENT()` | 宏 | — | MAC TAB |
| `VALID_UCAST_ENTRY_WCID()` | 宏 | — | MAC TAB |
| `hw_get_qload_by_wdev()` / `HcIsRadioAcq()` | `hdev_ctrl.c` | — | HDEV CTRL |

### 3.2 CLOSED — 函数指针 / 闭源二进制填充

| 调用链 | 有源码形态 | 被填充/实现的层 |
|---|---|---|
| `AsicSetChBusyStat()` → `arch_ops->archSetChBusyStat` | `_RTMP_ARCH_OP` vtable，open 代码调用，closure 由闭源 obj 注册 | `chip/mac_mt/` 或 prebuilt `.o` |
| `hc_radio_query_by_wdev()` → `ctrl->hdev_ops->radio_info` | `mtk_hdev_ops` vtable | 闭源 HW 抽象层（HWIFI 模块） |
| `pAd->OneSecMibBucket.ChannelBusyTime` / `ChannelBusyTimeCcaNavTx` | 内存字段，open 读有源码写 | MCU 命令事件处理器（有源码）或有源码 1 秒定时器 |
| `pAd->ApCfg.MBSSID[].StaCount` | 直接读取，由关联/去关联处理更新 | FSM 层（open 驱动流程） |

### 3.3 条件编译分支汇总

| 守卫宏 | 功能 | 启用状态（源码默认） |
|---|---|---|
| `AP_QLOAD_SUPPORT` | 全文件编译开关 | 需要 config 使能 |
| `QLOAD_FUNC_BUSY_TIME_STATS` | 忙时统计直方图（20 buckets） | **已启用**（`rtmp.h:5449` 定义） |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | 忙时超限告警 | **已启用**（`rtmp.h:5453` 定义） |
| `DOT11_N_SUPPORT` + `DOT11N_DRAFT3` | 40→20MHz 降带宽逻辑 | 取决于 config |
| `CONFIG_HOTSPOT_R2` | HotSpot 2.0 QLoad 测试模式 | 取决于 config |
| `SW_CONNECT_SUPPORT` | 软件连接模式（跳过 SW STA） | 取决于 config |
| `MAP_R2` | MAP R2 协议通知 | 取决于 config |
| `OCE_SUPPORT` | OCE 优化（信道利用率不变时不更新） | 取决于 config |
| `ACS_CTCC_SUPPORT` | CTCC 自动信道选择 | 取决于 config |
| `OFFCHANNEL_SCAN_FEATURE` | 扫描时跳过二次信道检测 | 取决于 config |
| `DOT11K_RRM_SUPPORT` | 802.11k RRM 使能 WMM 无条件 | 取决于 config |

---

## 四、有源码分析

### 边界 1：`arch_ops` 虚函数表

路径：`AsicSetChBusyStat()` → `arch_ops->archSetChBusyStat`

- `cmm_asic.h:524` 声明函数指针
- `cmm_asic.c:505-506` 通过 `hc_get_arch_ops(pAd->hdev_ctrl)` 获取 vtable 并调用
- **赋值发生在有源码**：`arch_ops` 指针指向 `_RTMP_ARCH_OP` 结构，该结构在 `hw_ctrl/hw_ctrl.c` 或 `chip/mac_mt/mt_fmac.c` 中初始化的部分字段可能是 open 的，但 `archSetChBusyStat` 在 open 源码中 **没有任何赋值**。

这意味着 `archSetChBusyStat` 的实现完全在闭源二进制（prebuilt `.o` 文件，如 `mt7981-7.6.7.0-*-obj.tar.xz` 中的对象）。

### 边界 2：`mtk_hdev_ops` 虚函数表

路径：`hc_radio_query_by_wdev()` → `ctrl->hdev_ops->radio_info`

- `hdev_ctrl.h:54-91` 声明 `struct mtk_hdev_ops`
- `hdev_ctrl.c:424-438` 通过 `ctrl->hdev_ops->radio_info` 调用
- 该 ops 表通过 `hc_set_hdev_ops()` 在 `hw_ctrl/hw_ctrl.c` 中注册
- `radio_info` 的回调最终需要 `HWIFI_SUPPORT` 配置，由有源码模块提供

### 边界 3：`OneSecMibBucket` 硬件数据

- `MT_MIB_BUCKET_ONE_SEC` 定义于 `rtmp.h:1051`（open）
- `ChannelBusyTime` 和 `ChannelBusyTimeCcaNavTx` 字段在 open 侧只 **读取和清零**，**从未写入非零值**
- 实际数据由 HW/MCU 每 1 秒周期的中断/事件处理器填入，相关代码：
  - `chip/mcu/andes_mt.c` 有对 `PdCount`、`MdrdyCount` 的赋值，说明 MCU 事件处理层部分在 open 侧
  - 但 `ChannelBusyTime` 的填充代码可能在 `chip/mac_mt/` 或闭源 obj 中

### 边界 4：`MiniportMMRequest()` 数据路径

- `cmm_data.c:947`（open）实现帧发送
- 但其内部调用 `pAd->TxRx.TxPkt` 函数指针或 `RTMPWriteFrag` → 经 WED（Wireless Engine Dispatch）下发到 HW
- WED 层在 `chip/mac_mt/` 中部分 open，部分依赖有源码固件

---

## 五、数据流图

```
用户态 (iwpriv)
  │
  ▼
ap_cfg.c: 命令注册表
  │ {"qload", "qloadclr", "qloadalarmtimethres", "qloadalarmnumthres"}
  ▼
ap_qload.c: proc 函数
  │
  ├── Show_QoSLoad_Proc ──→ QloadBusyCountPri/Sec[] (内部数据)
  ├── Set_QloadClr_Proc ──→ QBSS_LoadStatusClear()
  ├── Set_QloadAlarmTimeThreshold_Proc ──→ QBSS_LoadAlarmReset()
  └── Set_QloadAlarmNumThreshold_Proc

Beacon 更新路径
===============
Periodic Timer (1 sec / TBTT)
  │
  ▼
update_ap_qload_to_bcn()          ← 被 ap/ap.c 周期性调用
  ├── QBSS_LoadUpdate(pAd, UpTime)
  │   ├── hc_radio_query_by_wdev()  → [闭源 vtable]
  │   ├── pAd->OneSecMibBucket.ChannelBusyTime    ← [有源码/MCU 写入]
  │   ├── pAd->OneSecMibBucket.ChannelBusyTimeCcaNavTx  ← [有源码/MCU 写入]
  │   ├── QBSS_LoadAlarm()  (若忙时超限)
  │   │   ├── → 降带宽 (20MHz)
  │   │   ├── → 踢出不支持 40MHz 共存 STA
  │   │   └── → 或切信道 (CMDTHREAD_CHAN_RESCAN)
  │   └── 忙时累计 → QloadChanUtil / QloadChanUtilCcaNavTx
  └── UpdateBeaconHandler()
      └── MakeQBSSLoadIe()
          └── QBSS_LoadElementAppend()
              └── MakeOutgoingFrame() → 写入 Beacon/ProbeResp
```

```
初始化路径
==========
QBSS_LoadInit()
  ├── HcGetQloadCtrlByRf()  → [OPEN]
  ├── AsicSetChBusyStat()   → arch_ops->archSetChBusyStat  → [有源码]
  └── QBSS_LoadAlarmReset()
```

---

## 六、关键结论

1. **ap_qload.c 本身完全开源**，1055 行全部可见。
2. **调用链上共 4 个有源码点**：
   - `arch_ops->archSetChBusyStat` — ASIC 寄存器操作（启用/禁用信道忙统计）
   - `ctrl->hdev_ops->radio_info` — 射频信息查询（带宽、扩展信道）
   - `OneSecMibBucket.ChannelBusyTime[CcaNavTx]` — 硬件每 1 秒采集的信道忙时数据
   - 部分 `wdev` 操作函数可能间接依赖闭源 ops 表
3. **条件编译分支共 12 个守卫宏**，其中 `QLOAD_FUNC_BUSY_TIME_STATS` 和 `QLOAD_FUNC_BUSY_TIME_ALARM` 在 `rtmp.h` 中默认使能，其余取决于 `menuconfig` 配置。
4. **函数注册路径清晰**：所有 proc 函数通过 `ap_cfg.c` 的静态命令表注册到 `iwpriv`；`MakeQBSSLoadIe()` 被 Beacon 构建流程调用；`update_ap_qload_to_bcn()` 被 AP 定期处理函数调用。
5. **数据依赖单向**：open 代码从 `OneSecMibBucket` 读取 HW 统计数据，经算术转换后写入 Beacon/ProbeResp 帧，不直接操作硬件寄存器。
