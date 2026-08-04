# 全链追溯报告：`rrm_sanity.c`

> **文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/rrm/rrm_sanity.c` (357行)  
> **组件**: MediaTek MT7915/MT7990/MT7992 Wi-Fi 7 SDK (mt_wifi7)  
> **BUILD UNIT**: `rrm_sanity.o` — 归属 `rules.mk` 中的 `obj_feature`  
> **编译标志**: `#ifdef DOT11K_RRM_SUPPORT` ... `#endif`  
> **阶段**: v9.x (TL-7DR7230 v2 设备适配)

---

## 一、文件结构总览

| 范围 | 符号 | 类型 | 行号 | 说明 |
|------|------|------|------|------|
| 条件编译 | `DOT11K_RRM_SUPPORT` | 编译开关 | L23, L356 | 整个文件在此开关内 |
| 函数 | `RRM_PeerNeighborReqSanity()` | `BOOLEAN` | L37-L123 | NEIGHTBOR_REQ 帧合法性校验 |
| 函数 | `RRM_PeerMeasureReportSanity()` | `BOOLEAN` | L126-L177 | 测量报告帧合法性校验 |
| 函数 | `RRM_PeerBeaconReqSanity()` | `BOOLEAN` | L179-L353 | Beacon 测量请求帧合法性校验 |

---

## 二、逐段代码简析

### 段 1（L1-L100）：`RRM_PeerNeighborReqSanity` + 头文件 + 版权

```
L23  #ifdef DOT11K_RRM_SUPPORT
L25  #include "rt_config.h"    → 间接 include rrm.h, rrm_cmm.h, dot11k_rrm.h
L37  BOOLEAN RRM_PeerNeighborReqSanity(...)
L53  if ((Fr == NULL) || (pDialogToken == NULL)) return result;
L56  MsgLen -= sizeof(HEADER_802_11);
L58-59  pFramePtr = Fr->Octet;  // skip category+action
L62   pEntry = MacTableLookup(pAd, Fr->Hdr.Addr2);
L66-68  GET RRM_CONFIG, SSID from MBSSID[pEntry->func_tb_idx]
L71   NdisMoveMemory(pDialogToken, pFramePtr, 1);  // copy Dialog Token
L82   while (IE parsing loop)：
         case RRM_NEIGHBOR_REQ_SSID_SUB_ID:    保存 SSID
         case RRM_NEIGHBOR_REQ_MEASUREMENT_REQUEST_SUB_ID: 解析 LCI/CIVIC 请求
         case RRM_NEIGHBOR_REQ_VENDOR_SUB_ID:  break (静默跳过)
```

### 段 2（L101-L200）：`RRM_PeerMeasureReportSanity` + `RRM_PeerBeaconReqSanity` 开头

```
L126  BOOLEAN RRM_PeerMeasureReportSanity(...)  — 注意：此函数在开源代码中无调用者
L152  IF parse_measurement_ie(eid_ptr->Len) == FALSE → goto len_error
L158  while (IE parsing loop)：
         case IE_MEASUREMENT_REPORT: 复制 Token/ReportMode/ReportType
L179  BOOLEAN RRM_PeerBeaconReqSanity(...)
L216  pEntry = MacTableLookup(pAd, Fr->Hdr.Addr2);
```

### 段 3（L201-L357）：`RRM_PeerBeaconReqSanity` 主体 + 文件结尾

```
L228  switch (eid_ptr->Eid)：
         case RRM_NEIGHBOR_REQ_MEASUREMENT_REQUEST_SUB_ID:
             解析 RegClass, ChNumber, RandomInterval, Duration, Mode, BSSID
             pBcnReqSubElem 子元素遍历：
                 case RRM_BCN_REQ_SUBID_SSID:       保存 SSID
                 case RRM_BCN_REQ_SUBID_BCN_REP_INFO:  检查 reporting info
                 case RRM_BCN_REQ_SUBID_RET_DETAIL:    检查 report detail
L352  return result;
L356  #endif /* DOT11K_RRM_SUPPORT */
```

---

## 三、调用链全景 (Full Call Chain)

### 3.1 北向调用链 (Upward: who calls this file's functions)

```
┌─────────────────────────────────────────────────────────────────────────┐
│                          cfg80211 / netdev                              │
│  (用户态 hostapd/wpa_supplicant → NL80211_CMD_FRAME)                    │
└──────────────────────────┬──────────────────────────────────────────────┘
                           │
┌──────────────────────────▼──────────────────────────────────────────────┐
│  MlmeEnqueueForRecv()                         [mlme.c:5296]            │
│  → preCheckMsgTypeSubset()                                              │
│     SUBTYPE_ACTION → Machine=ACTION_STATE_MACHINE                       │
│     MsgType = pFrame->Octet[0] & 0x7F  (= MT2_PEER_RM_CATE = 5)        │
│  → MlmeEnqueue (ACTION_STATE_MACHINE, MT2_PEER_RM_CATE)                │
└──────────────────────────┬──────────────────────────────────────────────┘
                           │  MLME 消息队列
┌──────────────────────────▼──────────────────────────────────────────────┐
│  MLME 主调度循环                                    [mlme.c:1431-1434] │
│  case ACTION_STATE_MACHINE:                                            │
│    StateMachinePerformAction(pAd, &pAd->Mlme.ActMachine,               │
│                              Elem, ACT_IDLE)                           │
└──────────────────────────┬──────────────────────────────────────────────┘
                           │
┌──────────────────────────▼──────────────────────────────────────────────┐
│  ActionStateMachineInit() Register          [action.c:62-83]           │
│  StateMachineSetAction(S, ACT_IDLE,                                     │
│    MT2_PEER_RM_CATE, (STATE_MACHINE_FUNC)PeerRMAction)                 │
└──────────────────────────┬──────────────────────────────────────────────┘
                           │
┌──────────────────────────▼──────────────────────────────────────────────┐
│  PeerRMAction() Dispatch                [action.c:1353-1393]           │
│  switch (Action) {                                                     │
│    case RRM_MEASURE_REP:   → RRM_PeerMeasureRepAction()   [rrm.c:939] │
│    case RRM_NEIGHTBOR_REQ: → RRM_PeerNeighborReqAction()  [rrm.c:684] │
│    case RRM_MEASURE_REQ:   → RRM_PeerMeasureReqAction()   [rrm.c:2503]│
│  }                                                                     │
└───────┬─────────────────────────┬─────────────────────┬────────────────┘
        │                         │                     │
        ▼                         ▼                     ▼
  ┌──────────────┐         ┌──────────────────┐  ┌──────────────────────┐
  │ RRM_Peer-    │         │ RRM_Peer-        │  │ RRM_Peer-            │
  │ MeasureRep-  │         │ NeighborReq-     │  │ MeasureReqAction()   │
  │ Action()     │         │ Action()         │  │ [rrm.c:2503-2584]    │
  │ [rrm.c:939]  │         │ [rrm.c:684-764]  │  │                      │
  │ DOES NOT call│         │    │             │  │    │                 │
  │ RRM_Peer-    │         │    ▼             │  │    ▼                 │
  │ Measure-     │         │ RRM_Peer-        │  │ RRM_Peer-            │
  │ ReportSanity │         │ NeighborReq-     │  │ BeaconReqSanity()    │
  └──────────────┘         │ Sanity()         │  │ [rrm_sanity.c:179]   │
                           │ [rrm_sanity.c:37]│  └──────────────────────┘
                           └──────────────────┘
```

### 3.2 南向依赖链 (Downward: types/functions called by rrm_sanity.c)

```
rrm_sanity.c (OPEN SOURCE)
│
├── MacTableLookup()         ← mgmt_entrytb.c (OPEN)
├── NdisMoveMemory()         ← memcpy/memmove (OPEN, inline macro)
├── MTWF_DBG()               ← debug.h (OPEN, inline conditional)
├── SWAP16()                 ← rtmp_comm.h / wlan_common.h (OPEN, inline)
├── COPY_MAC_ADDR()          ← os/*.h (OPEN, inline = memcpy)
├── parse_measurement_ie()   ← cmm_info_element.c:1660 (OPEN, simple range check)
│
├── PRTMP_ADAPTER / RTMP_ADAPTER    ← rtmp.h:132 (OPEN, core struct forward decl)
├── PFRAME_802_11 / FRAME_802_11     ← rtmp_def.h (OPEN)
├── PEID_STRUCT / EID_STRUCT          ← rtmp_type.h (OPEN)
├── PMAC_TABLE_ENTRY                 ← mgmt_entrytb.h:235 (OPEN)
├── PRRM_CONFIG / RRM_CONFIG          ← rrm_cmm.h:55 (OPEN)
├── PRRM_BEACON_REQ_INFO             ← dot11k_rrm.h:116 (OPEN)
├── PRRM_SUBFRAME_INFO               ← dot11k_rrm.h:110 (OPEN)
├── PMEASURE_REQ_INFO                ← spectrum_def.h:158 (OPEN)
├── PMEASURE_REPORT_INFO             ← spectrum_def.h:228 (OPEN)
│
└── 协议常量 (RRM_NEIGHBOR_REQ_*_SUB_ID, RRM_BCN_REQ_SUBID_*, etc.)
                                   ← dot11k_rrm.h (OPEN)
```

### 3.3 有源码 (Closed-Source Boundary)

```
REPORT_MGMT_FRAME_TO_MLME() macro  [rtmp.h:1216-1227]
│
├── ap_data.c:5328       (AP RX path, OPEN SOURCE)
├── sta_data.c:2309,2331  (STA RX path, OPEN SOURCE)
└── chip/ 目录
     └── mt7990/mt7990.c  (HAL RX → FIRMWARE → HARDWARE)
         This is the BOUNDARY: the actual HW/FW interaction
         resides in chip-specific code / firmware blobs.
```

---

## 四、条件编译分支全分析

### 4.1 编译开关层级

```
OpenWrt Kconfig                          Internal Makefile            C Source
───────────────────────────────────────  ──────────────────────       ─────────
[config.in:916]
CONFIG_MTK_WIFI7_DOT11K_RRM_SUPPORT
    │ select (MBO/MAP 自动选择)
    ├── CONFIG_DOT11K_RRM_SUPPORT=y  ── Makefile:139 ──→ CFLAGS: -DDOT11K_RRM_SUPPORT
    │   [config.mk:279-283]
    │   DOT11K_RRM_SUPPORT=y
    │   WFLAGS += -DDOT11K_RRM_SUPPORT -DAP_SCAN_SUPPORT -DSCAN_SUPPORT -DAPPLE_11K_IOT
    │
    └── CONFIG_AP_SUPPORT / CONFIG_STA_SUPPORT  [action.c 条件分支]
```

### 4.2 `DOT11K_RRM_SUPPORT` 的间接选择链

```
MTK_WIFI7_MBO_SUPPORT (config.in:536)
  └─ select MTK_WIFI7_DOT11K_RRM_SUPPORT (config.in:541)

MTK_WIFI7_MAP_SUPPORT (config.in:552)
  └─ select MTK_WIFI7_DOT11K_RRM_SUPPORT (config.in:557)
```

### 4.3 文件级别条件编译

| 条件 | 文件/区域 | 效果 |
|------|-----------|------|
| `#ifdef DOT11K_RRM_SUPPORT` | `rrm_sanity.c` L23-L356 | 整个文件编译/不编译 |
| 同上 | `rrm.c` L22-L2584 | 整个 RRM 核心 |
| 同上 | `rrm_tlv.c` L22-L1563 | RRM TLV 构建 |
| 同上 | `rrm_cmm.h` L27-L198 |  RRM 公共类型/结构 |
| 同上 | `dot11k_rrm.h` L25-L418 | 802.11k 协议常量 |
| 同上 | `rrm.h` L26-L621 | RRM API 声明 |
| `CONFIG_AP_SUPPORT` | `action.c:1371-1381` | RRM_MEASURE_REP/NEIGHTBOR_REQ handler |
| `CONFIG_STA_SUPPORT` | `action.c:1382-1388` | RRM_MEASURE_REQ handler |
| `USE_BEACON_REPORT_FOR_NEIGHBOR_REPORT` | `rrm.c:943` | RRM_PeerMeasureRepAction 内部分支 |

### 4.4 联动特性

`DOT11K_RRM_SUPPORT` 在 `config.mk:281` 同时 **强制开启**：
- `AP_SCAN_SUPPORT`
- `SCAN_SUPPORT`
- `APPLE_11K_IOT`

---

## 五、有源码汇总

| 边界层面 | 开源侧 | 闭源侧 |
|----------|--------|--------|
| **HL RX** | `MlmeEnqueueForRecv()` (mlme.c) | `REPORT_MGMT_FRAME_TO_MLME` 调用者 (chip/*.c) |
| **LL RX** | 无 | FW 中断 → DMA → chip 层 → `ap_data.c` |
| **类型定义** | 全部可在 `include/` 找到 | `RTMP_ADAPTER` 的某些字段可能在闭源 HAL 中使用 |
| **寄存器/FW 交互** | `AsicGetTsfTime()` 等接口声明 | `chip/` 目录实现 (二进制对象 .o) |
| **`RRM_PeerMeasureReportSanity`** | 定义 + 头文件声明 | **开源代码中无调用者** — 可能由闭源码调用或为死代码 |

---

## 六、关键发现

### 6.1 `RRM_PeerMeasureReportSanity` — 孤立函数

函数 `RRM_PeerMeasureReportSanity()` (L126-L177)：
- 在 `rrm.h:495` 有 **extern 声明**
- 在 `rrm_sanity.c:126` 有 **完整定义**
- **在全部开源代码中没有任何调用者**
- 近似的 `RRM_PeerMeasureRepAction()` (rrm.c:939) 并未调用它，而是直接内联解析
- **结论**: 此函数可能由闭源二进制模块调用，或属已废弃但未删除的死代码

### 6.2 `MacTableLookup` 在 3 个函数中的角色

3 个 sanity 函数均从 MAC 地址查 `MAC_TABLE_ENTRY`：
- `RRM_PeerNeighborReqSanity`: 从 `Fr->Hdr.Addr2` 查，获取 `func_tb_idx` → `pRrmCfg`/`Ssid`
- `RRM_PeerBeaconReqSanity`: 从 `Fr->Hdr.Addr2` 查，仅验证 entry 非空
- **共享的入口依赖**: 如果 MAC 表查找失败，所有 RRM 处理静默丢弃

### 6.3 端到端数据流

```
HW/FW RX
  → chip/*.c (有源码)
    → ap_data.c / sta_data.c
      → REPORT_MGMT_FRAME_TO_MLME 宏
        → MlmeEnqueueForRecv()
          → preCheckMsgTypeSubset()
            → MlmeEnqueue(ACTION_STATE_MACHINE, MT2_PEER_RM_CATE)
              → MLME 队列
                → StateMachinePerformAction(ActMachine)
                  → PeerRMAction()
                    → RRM_PeerNeighborReqAction / RRM_PeerMeasureReqAction
                      → rrm_sanity.c 的 3 个函数
```

---

## 七、汇总表

| 项目 | 详情 |
|------|------|
| **文件** | `rrm_sanity.c` (357行) |
| **编译条件** | `DOT11K_RRM_SUPPORT` — 由 `CONFIG_MTK_WIFI7_DOT11K_RRM_SUPPORT=y` 或 MBO/MAP 间接选择 |
| **函数数量** | 3 (均为 `BOOLEAN` 返回值，802.11k RRM action frame 解析) |
| **开源内部调用** | `MacTableLookup` / `NdisMoveMemory` / `MTWF_DBG` / `SWAP16` / `COPY_MAC_ADDR` / `parse_measurement_ie` |
| **开源类型** | `PRTMP_ADAPTER`, `PEID_STRUCT`, `PMAC_TABLE_ENTRY`, `PRRM_CONFIG`, `PMEASURE_REQ_INFO`, `PMEASURE_REPORT_INFO`, `PRRM_BEACON_REQ_INFO`, `PRRM_SUBFRAME_INFO` |
| **北向调用者** | `RRM_PeerNeighborReqAction()` (rrm.c:748) / `RRM_PeerMeasureReqAction()` (rrm.c:2537) |
| **北向调度** | `PeerRMAction()` (action.c:1353) via `ActionStateMachineInit` + `MT2_PEER_RM_CATE` |
| **北向入口** | `MlmeEnqueueForRecv()` (mlme.c:5296) |
| **硬件入口** | `REPORT_MGMT_FRAME_TO_MLME` 宏 → `ap_data.c` / `sta_data.c` |
| **有源码** | `chip/` HAL 层 (mt7990/mt7992) + FW interaction |
| **孤立函数** | `RRM_PeerMeasureReportSanity` — 开源代码中无调用者 |
| **RRM 编译单元** | `rrm.o` + `rrm_sanity.o` + `rrm_tlv.o` (rules.mk) |
| **DOT11K_RRM 同组特性** | `AP_SCAN_SUPPORT`, `SCAN_SUPPORT`, `APPLE_11K_IOT` |

---

*追溯时间: 2026-07-11 | 追溯范围: mt_wifi7 SDK feature/rrm 模块 | 生成工具: AI agent*
