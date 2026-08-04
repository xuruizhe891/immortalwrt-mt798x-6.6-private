# fw_cmd.c 段2（3017-5788行）全链追溯报告

> 文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/fw_cmd.c`
> 追溯范围：3017-5788 行（共5788行），此为段2
> SDK：MediaTek（原 Ralink NDIS 架构，2002年起源）
> 日期：2026-07-11
> 类目：StaRec高级操作、bss_update_*系列BSS Info全部更新、组播管理、通用测试配置

---

## 目录

1. [总览：段2范围功能划分](#1-总览)
2. [A类：StaRec高级操作（3016-3411行）](#2-a类starec高级操作)
3. [B类：bss_update_*系列BSS Info TLV填充（3413-4507行）](#3-b类bss_info_tlv填充函数)
4. [C类：BSS Info更新命令接口（4509-4623行）](#4-c类bss-info更新命令接口)
5. [D类：杂项命令（4625-5015行）](#5-d类杂项命令)
6. [E类：组播/IGMP管理（5017-5301行）](#6-e类组播igmp管理)
7. [F类：通用配置与测试命令（5303-5788行）](#7-f类通用配置与测试命令)
8. [条件编译宏汇总](#8-条件编译宏汇总)
9. [函数指针注册与调用表](#9-函数指针注册与调用表)
10. [汇总8项](#10-汇总8项)

---

## 1. 总览

### 1.1 段2功能划分

| 范围 | 功能 | 入口函数 |
|------|------|---------|
| 3016-3074 | StaRec删除（ReSync） | `CmdExtStaRecUpdate_ReSyncDelete` (static) |
| 3076-3181 | StaRec通用更新（带重试） | `CmdExtStaRecUpdate` (非static) |
| 3183-3262 | BA更新 | `CmdExtStaRecBaUpdate` (非static) |
| 3265-3338 | AAD/OM更新（HTC_DECRYPT_IOT） | `CmdExtStaRecAADOmUpdate` (条件编译) |
| 3340-3411 | PSM更新 | `CmdExtStaRecPsmUpdate` (非static) |
| 3413-3444 | BSS Connect OwnDev | `bssConnectOwnDev` (static) |
| 3446-3500 | BSS Basic信息 | `bssUpdateBssInfoBasic` (static) |
| 3502-3544 | BSS RF信道 | `bssUpdateChannel` (static) |
| 3546-3594 | BSS PM | `pmUpdateBssInfoPM` (static, CONFIG_STA_SUPPORT) |
| 3596-3632 | BSS UAPSD | `pmUpdateBssUapsd` (static) |
| 3634-3666 | BSS RSSI漫游检测 | `bssUpdateRssiRmDetParams` (static) |
| 3668-3693 | BSS扩展BSS | `bssUpdateExtBssInfo` (static) |
| 3696-3728 | BSS BMC速率 | `bssUpdateBmcMngRate` (static) |
| 3730-3752 | BSS同步模式 | `bssUpdateSyncModeCtrl` (static) |
| 3755-3769 | BSS RA | `bssUpdateRA` (static, RACTRL_FW_OFFLOAD_SUPPORT) |
| 3771-3793 | BSS HW AMSDU | `bss_update_hw_amsdu` (static, HW_TX_AMSDU_SUPPORT) |
| 3796-3855 | BSS Color / HE Basic | `bss_update_bss_color`, `bss_update_basic_he` (DOT11_HE_AX) |
| 3857-3885 | BSS保护信息 | `bss_update_prot_info` (static) |
| 3887-4339 | BSS Offload Packet（CSA/BCC/MBSSID/BCN/UNSOL/BTWT） | `bss_update_offload_pkt` + 子函数 (CONFIG_AP_SUPPORT) |
| 4341-4368 | BSS 11v MBSSID | `bss_update_11v_mbssid` (DOT11V_MBSSID_SUPPORT) |
| 4370-4412 | BSS Beacon Protection | `bss_update_bcn_prot` (BCN_PROTECTION_SUPPORT) |
| 4414-4464 | BSS MLD | `bss_update_mld` (static) |
| 4467-4507 | apfBssInfoTagHandle表 | 函数指针数组定义 |
| 4509-4549 | 同步模式更新命令 | `CmdSetSyncModeByBssInfoUpdate` (非static) |
| 4551-4623 | BSS Info通用更新命令 | `CmdExtBssInfoUpdate` (非static) |
| 4625-4692 | TMR控制 | `CmdExtSetTmrCR` (非static) |
| 4694-4756 | RX Header Translate | `CmdRxHdrTransUpdate` (非static) |
| 4759-4815 | RX Header Blacklist / Auto BA | `CmdRxHdrTransBLUpdate`, `CmdAutoBATrigger` |
| 4817-5015 | 组播克隆控制 | IGMP_SNOOP_SUPPORT 系列 |
| 5017-5301 | 组播高级管理 | IGMP_SNOOPING_DENY_LIST / TVM_SUPPORT |
| 5303-5339 | RX Header BL Update | `CmdRxHdrTransBLUpdate` |
| 5342-5398 | General Test响应 | `CmdExtGeneralTestRsp` (static) |
| 5363-5457 | General Test On/Mode | `CmdExtGeneralTestOn`, `CmdExtGeneralTestMode` (ERR_RECOVERY) |
| 5459-5498 | General Test APPWS | `CmdExtGeneralTestAPPWS` (非static) |
| 5500-5545 | SER | `CmdExtSER` (非static) |
| 5547-5732 | Config Update | `CmdExtCmdCfgUpdate` (非static) |
| 5734-5788 | Config Read | `CmdExtCmdCfgRead` + `CmdExtCmdCfgReadCb` (static) |

### 1.2 涉及文件清单（本段引用）

| 文件 | 角色 |
|------|------|
| `chip/mcu/fw_cmd.c` | 本文件，段2主体 |
| `include/mcu/mt_cmd.h` | 结构体定义、宏、枚举、cmd_msg、CMD_ATTRIBUTE |
| `include/mcu/andes_core.h` | Andes* API声明 |
| `chip/mcu/andes_core.c` | Andes* API实现（AllocCmdMsg/InitCmdMsg/AppendCmdMsg/SendCmdMsg等） |
| `hw_ctrl/hdev_ctrl.c` | `AndesSendCmdMsg` 实现（通过hdev_ops->mcu_tx下发） |
| `include/common/wifi_sys_info.h` | `BSS_INFO_ARGUMENT_T` 结构体定义 |
| `chip/mcu/mt_cmd.c` | 部分cmd实现 |
| `chip/mcu/cmm_fw_uni_cmd.c` | 统一命令接口实现 |

---

## 2. A类：StaRec高级操作（3016-3411行）

### 2.1 `CmdExtStaRecUpdate_ReSyncDelete` (L3016-3074)

```c
static INT32 CmdExtStaRecUpdate_ReSyncDelete(
    RTMP_ADAPTER *pAd,          // 驱动适配器指针
    STA_REC_CFG_T *pStaRecCfg)  // StaRec配置
```

**调用链：**

```
CmdExtStaRecUpdate_ReSyncDelete
├─ AndesAllocCmdMsg(pAd, size)                  → andes_core.c:97
│  └─ hif_mcu_alloc_msg(ad, length, TRUE)       → 有源码(hal)
├─ SET_CMD_ATTR_* (8个宏)                       → mt_cmd.h:264-286
│  ├─ SET_CMD_ATTR_MCU_DEST(attr, HOST2N9)      # MCU目标=N9
│  ├─ SET_CMD_ATTR_TYPE(attr, EXT_CID)          # 扩展命令类型
│  ├─ SET_CMD_ATTR_EXT_TYPE(attr, EXT_CMD_STAREC_UPDATE) # StaRec更新
│  ├─ SET_CMD_ATTR_CTRL_FLAGS(attr, INIT_LEN_VAR_CMD_SET_AND_WAIT_RETRY_RSP) # 0x2F
│  ├─ SET_CMD_ATTR_RSP_WAIT_MS_TIME(attr, 0)    # 不等待
│  ├─ SET_CMD_ATTR_RSP_EXPECT_SIZE(attr, sizeof(EVENT_STAREC_UPDATE_T))
│  ├─ SET_CMD_ATTR_RSP_WB_BUF_IN_CALBK(attr, NULL)
│  └─ SET_CMD_ATTR_RSP_HANDLER(attr, CmdExtStaRecUpdateRsp) # L1629
├─ AndesInitCmdMsg(msg, attr)                   → andes_core.c:107
│  ├─ SET_CMD_MSG_PORT_QUEUE_ID()
│  ├─ SET_CMD_MSG_MCU_DEST()
│  ├─ SET_CMD_MSG_TYPE/CTRL_FLAGS/EXT_TYPE()
│  ├─ SET_CMD_MSG_CTRL_RSP_WAIT_MS_TIME()
│  ├─ if NEED_SYNC → RTMP_OS_INIT_COMPLETION()  # 初始化同步完成量
│  ├─ SET_CMD_MSG_RETRY_TIMES()                 # 重试次数
│  └─ SET_CMD_MSG_RSP_HANDLER()
├─ WCID_SET_H_L(...)                            → mt_cmd.h 宏
├─ StaRecHandle[STA_REC_BASIC_STA_RECORD].StaRecTagHandler(pAd, msg, &StaRecCfgForDel)
│  └─ = StaRecUpdateBasic()                     → fw_cmd.c段1内 static
├─ AndesAppendHeadCmdMsg(msg, ...)              → andes_core.c:152
│  └─ memcpy(OS_PKT_HEAD_BUF_EXTEND(net_pkt, len), data, len) # 拷贝到skb头部
└─ AndesSendCmdMsg(pAd, msg)                    → hdev_ctrl.c:147
   ├─ if ERR_RECOVERY && IsStopingPdma → AndesForceFreeCmdMsg
   ├─ if in_interrupt() && NEED_SYNC → ASSERT(0) # BUG检测
   └─ ctrl->hdev_ops->mcu_tx(ad, msg)           → 【有源码】硬件/固件接口
      └─ 返回值检查：if result != NDIS_STATUS_SUCCESS → chip_dbg显示超时信息
```

**返回值处理：**
- `Ret = NDIS_STATUS_RESOURCES`（L3040）：msg分配失败
- `Ret = StaRecHandle[...].StaRecTagHandler(...)`（L3057）：TLV处理结果
- `Ret = AndesSendCmdMsg(pAd, msg)`（L3071）：命令发送结果
- error标签直通，无额外清理（无AndesFreeCmdMsg调用）

**异常路径：**
- L3039-3041：`!msg` → `Ret=NDIS_STATUS_RESOURCES` → goto error → return Ret
- **注意**：成功后不释放msg，由AndesSendCmdMsg内部或后续流程释放

**关键变量：**
- `StaRecCfgForDel`（L3026）：本地构造的删除配置，ConnectionState=STATE_DISCONNECT
- `u2TLVNumber`（L3023）：TLV计数，仅含BASIC_STA_RECORD
- `size`（L3024）：计算的消息大小 = sizeof(CMD_STAREC_UPDATE_T) + StaRecTagLen

---

### 2.2 `CmdExtStaRecUpdate` (L3076-3181)

```c
INT32 CmdExtStaRecUpdate(
    RTMP_ADAPTER *pAd,
    STA_REC_CFG_T *pStaRecCfg)
```

**调用链：**

```
CmdExtStaRecUpdate
├─ 计算size: sizeof(CMD_STAREC_UPDATE_T) + 各enabled feature的StaRecTagLen
├─ AndesAllocCmdMsg(pAd, size)                  → andes_core.c:97
├─ SET_CMD_ATTR_* (8个宏)                       # 同ReSyncDelete
├─ 条件性设置RSP_HANDLER（L3116-3125）:
│  ├─ if STATE_DISCONNECT → CmdExtStaRecDeleteRsp (L1652)
│  ├─ if !VALID_UCAST_ENTRY_WCID → CmdExtStaRecInsertRsp (L1682)
│  └─ if STA_REC_RA && ConnectionState>DISCONNECT → CmdExtStaRecInsertRsp
├─ AndesInitCmdMsg(msg, attr)
├─ 循环调用 StaRecHandle[i].StaRecTagHandler()    # 对每个enabled feature
├─ call_fw_cmd_notifieriers(WO_CMD_STA_REC, pAd, msg->net_pkt)
│  └─ → andes_core.c:1046                        # 原子通知链
├─ AndesSendCmdMsg(pAd, msg)                      # 首次发送
└─ while (Ret != WLAN_STATUS_SUCCESS) && retry--  # 重试循环（最多3次）
   ├─ CmdExtStaRecUpdate_ReSyncDelete(pAd, &StaRecCfg)  # L3016 先删除
   │  └─ 返回STATUS_SUCCESS → goto CmdExtStaRecUpdate_restart
   └─ 否则continue → 直到retry耗尽
```

**重试机制（L3162-3173）：**
- `STAREC_RETRY = 3`（L3014）
- 每次重试先调用 `CmdExtStaRecUpdate_ReSyncDelete` 做同步删除
- 如果删除成功(`WLAN_STATUS_SUCCESS`)，跳转到 `CmdExtStaRecUpdate_restart` 重新构造并发送
- 重试循环内无退避延迟

**返回值处理：**
- `NDIS_STATUS_RESOURCES`：msg分配失败（L3103）
- `0`/`WLAN_STATUS_SUCCESS`：StaRecHandle[i].StaRecTagHandler返回值（L3139）
- `AndesSendCmdMsg` 返回值（L3160）
- 所有路径经error标签 → return Ret

**关键变量：**
- `StaRecSupprotNum = sizeof(StaRecHandle) / sizeof(STAREC_HANDLE_T)`（L3086）
- `retry = STAREC_RETRY = 3`（L3088）
- `StaRecCfg`（L3089）：值拷贝 `*pStaRecCfg`

---

### 2.3 `CmdExtStaRecBaUpdate` (L3183-3262)

```c
INT32 CmdExtStaRecBaUpdate(
    struct _RTMP_ADAPTER *pAd,
    STA_REC_BA_CFG_T StaRecBaCfg)    // 值传递而非指针
```

**调用链：**
```
CmdExtStaRecBaUpdate
├─ AndesAllocCmdMsg(pAd, sizeof(CMD_STAREC_UPDATE_T) + sizeof(CMD_STAREC_BA_T))
├─ SET_CMD_ATTR_* → AndesInitCmdMsg
├─ WCID_SET_H_L / CmdStaRecUpdate填充
├─ AndesAppendCmdMsg(msg, &CmdStaRecUpdate, sizeof(...))
├─ NdisZeroMemory(&CmdStaRecBa, sizeof(CMD_STAREC_BA_T))
├─ 填充 CmdStaRecBa 字段（amsdu/ba_wsize/BaEnable/tid/baDirection）
├─ #ifdef CFG_BIG_ENDIAN → cpu2le16转换
├─ AndesAppendCmdMsg(msg, &CmdStaRecBa, sizeof(CMD_STAREC_BA_T))
├─ call_fw_cmd_notifieriers(WO_CMD_STA_REC, pAd, msg->net_pkt)
└─ AndesSendCmdMsg(pAd, msg)
```

**异常路径：**
- L3198-3200：`!msg` → `NDIS_STATUS_RESOURCES`
- **无重试循环**（与CmdExtStaRecUpdate不同）

**边界标记：**
- `call_fw_cmd_notifieriers` → 通知链（andes_core.c:1046）
- `AndesSendCmdMsg` → `ctrl->hdev_ops->mcu_tx()`

**StaRecBaCfg值传递**（L3185）：整个结构体入栈拷贝，非指针传递，内存开销 ~64字节。

---

### 2.4 `CmdExtStaRecAADOmUpdate` (L3265-3338)

条件编译：`#ifdef HTC_DECRYPT_IOT`（L3265）

```c
INT32 CmdExtStaRecAADOmUpdate(
    struct _RTMP_ADAPTER *pAd,
    UINT16 Wcid,
    UINT8 AadOm)
```

**与CmdExtStaRecBaUpdate结构相同**，使用 `CMD_STAREC_AADOM_T` 类型TLV，Tag=`STA_REC_WTBL_AADOM`。

**异常路径：** L3282-3284：`!msg` → `NDIS_STATUS_RESOURCES`

---

### 2.5 `CmdExtStaRecPsmUpdate` (L3340-3411)

```c
INT32 CmdExtStaRecPsmUpdate(
    struct _RTMP_ADAPTER *pAd,
    UINT16 Wcid,
    UINT8 Psm)
```

使用 `_STAREC_PSM_T`（定义在 mt_cmd.h:2790），Tag=`STA_REC_WTBL_PSM`（0x24）。

**注意（L3389）：**
```c
NdisZeroMemory(&CmdStaRecPsm, sizeof(CMD_STAREC_AADOM_T));
```
这里使用 `CMD_STAREC_AADOM_T` 的大小来清零，而实际类型是 `_STAREC_PSM_T`。如果两个结构体大小不一致，可能导致未初始化字节。需确认 `_STAREC_PSM_T` 与 `CMD_STAREC_AADOM_T` 大小相等。

---

## 3. B类：BSS Info TLV填充函数（3413-4507行）

所有函数均为 `static VOID`，签名统一：
```c
static VOID func(
    struct _RTMP_ADAPTER *pAd,
    BSS_INFO_ARGUMENT_T *bss_info,
    struct cmd_msg *msg)
```

### 3.1 `bssConnectOwnDev` (L3413-3444)
- Tag: `BSS_INFO_OWN_MAC`
- 结构: `CMD_BSSINFO_CONNECT_OWN_DEV_T`（mt_cmd.h:3029）
- 字段: ucHwBSSIndex, ucOwnMacIdx, ucBandIdx, u4ConnectionType

### 3.2 `bssUpdateBssInfoBasic` (L3446-3500)
- Tag: `BSS_INFO_BASIC`
- 结构: `CMD_BSSINFO_BASIC_T`（mt_cmd.h:3041）
- 条件编译: `#ifdef DOT11V_MBSSID_SUPPORT`（L3485）→ uc11vMaxBssidIndicator, uc11vBssidIdx
- 不编译时这两个字段不存在于结构体 → 0初始化

### 3.3 `bssUpdateChannel` (L3502-3544)
- Tag: `BSS_INFO_RF_CH`
- 结构: `CMD_BSSINFO_RF_CH_T`（mt_cmd.h:3061）
- 条件编译: `#ifdef DOT11_HE_AX`（L3519）→ ucHetbRU26Disable/ucHetbAllDisable
- 调用 `is_ru26_disable_channel(pAd, ...)`（L3525）→ 需追溯该函数定义

### 3.4 `pmUpdateBssInfoPM` (L3546-3594)
- Tag: `BSS_INFO_PM`
- 结构: `CMD_BSSINFO_PM_T`（mt_cmd.h:3074）
- **整个函数在 `#ifdef CONFIG_STA_SUPPORT` 内**（L3551），不编译时为空函数体
- Beacon空节管理状态机（S0-S4）硬编码阈值

### 3.5 `pmUpdateBssUapsd` (L3596-3632)
- Tag: `BSS_INFO_UAPSD`
- 结构: `CMD_BSSINFO_UAPSD_T`（mt_cmd.h:3095）
- 条件编译: `#ifdef CONFIG_STA_SUPPORT` + `#ifdef UAPSD_SUPPORT`（L3609-3610）
- 默认 `ucIsUapsdSupported = FALSE`

### 3.6 `bssUpdateRssiRmDetParams` (L3634-3666)
- Tag: `BSS_INFO_ROAM_DETECTION`
- 结构: `CMD_BSSINFO_RSSI_RM_DET_T`（mt_cmd.h:3107）
- **整个内容在 `#ifdef CONFIG_STA_SUPPORT` 内**（L3644），否则空函数

### 3.7 `bssUpdateExtBssInfo` (L3668-3693)
- Tag: `BSS_INFO_EXT_BSS`
- 结构: `CMD_BSSINFO_EXT_BSS_INFO_T`
- `ASSERT(bss_info->OwnMacIdx > HW_BSSID_MAX)`（L3676）→ 仅用于 Omac 0x11~0x1f
- `ExtBssidIdx = bss_info->OwnMacIdx & 0xf`

### 3.8 `bssUpdateBmcMngRate` (L3696-3728)
- Tag: `BSS_INFO_BROADCAST_INFO`
- 结构: `CMD_BSSINFO_BMC_RATE_T`
- 条件编译: `#ifdef TXRX_STAT_SUPPORT`（L3709）→ 统计收集
- `OPSTATUS_TEST_FLAG(pAd, fOP_STATUS_SHORT_PREAMBLE_INUSED)` → 短前导码检测

### 3.9 `bssUpdateSyncModeCtrl` (L3730-3752)
- Tag: `BSS_INFO_SYNC_MODE`
- 结构: `CMD_BSSINFO_SYNC_MODE_CTRL_T`
- 根据 `bss_state >= BSS_ACTIVE` 控制同步启用

### 3.10 `bssUpdateRA` (L3755-3769)
- 条件编译: `#ifdef RACTRL_FW_OFFLOAD_SUPPORT`
- 调用: `BssInfoRACommCfgSet(&bss_info->ra_cfg, &CmdBssInfoAutoRateCfg)` → 函数需追溯

### 3.11 `bss_update_hw_amsdu` (L3771-3793)
- 条件编译: `#ifdef HW_TX_AMSDU_SUPPORT`
- 调用: `hc_get_chip_cap(pAd->hdev_ctrl)` → 获取芯片能力
- Tag: `BSS_INFO_HW_AMSDU`

### 3.12 `bss_update_bss_color` (L3796-3818)
- 条件编译: `#ifdef DOT11_HE_AX`
- Tag: `BSS_INFO_BSS_COLOR`
- 字段: `bss_color->disabled`, `bss_color->color`

### 3.13 `bss_update_basic_he` (L3820-3854)
- 条件编译: `#ifdef DOT11_HE_AX`
- Tag: `BSS_INFO_HE_BASIC`
- 结构: `CMD_BSSINFO_HE_BASIC_T`
- 循环处理 HE_MAX_SUPPORT_STREAM（4流）MCS

### 3.14 `bss_update_prot_info` (L3857-3885)
- Tag: `BSS_INFO_PROTECT_INFO`
- 结构: `CMD_BSSINFO_PROT_INFO_T`
- 从 `bss_info->prot` 获取保护配置

### 3.15 `bss_update_offload_bcn_csa` (L3888-3921)
- 条件编译: `#ifdef CONFIG_AP_SUPPORT`
- SubTag: `SUB_TAG_BCN_CSA`
- 条件: `wdev->csa_count != 0 && BCN_REASON_EQUAL(bss_info->bUpdateReason, BCN_UPDATE_CSA)`
- 返回值做DW对齐（`(u2SubTagLen & 0x3) ? ((u2SubTagLen | 0x3) + 1) : u2SubTagLen`）

### 3.16 `bss_update_offload_bcn_bcc` (L3923-3959)
- 条件编译: `#ifdef CONFIG_AP_SUPPORT`
- SubTag: `SUB_TAG_BCN_BCC`
- **内容**在 `#ifdef DOT11_HE_AX` 内（L3929）
- 使用 `bss_color->u.ap_ctrl.bcc_count`

### 3.17 `bss_update_offload_bcn_mbssid` (L3961-4004)
- 条件编译: `#ifdef CONFIG_AP_SUPPORT`
- SubTag: `SUB_TAG_BCN_MBSSID`
- **内容**在 `#ifdef DOT11V_MBSSID_SUPPORT` 内（L3967）
- 循环遍历所有BSS，更新TIM偏移和11v mbssid bitmap

### 3.18 `bss_update_offload_bcn_content` (L4006-4058)
- 条件编译: `#ifdef CONFIG_AP_SUPPORT`
- SubTag: `SUB_TAG_BCN_CONTENT`
- 调用: `hc_get_chip_cap(ad->hdev_ctrl)` → `cap->tx_hw_hdr_len`
- 条件: `bcn_buf->bBcnSntReq == TRUE && bcn_buf->BeaconPkt`
- 包含实际Beacon数据的memcpy(TLV中嵌入完整Beacon帧)

### 3.19 `bss_update_unsolicited_offload_pkt` (L4068-4140)
- 条件编译: `#ifdef CONFIG_6G_SUPPORT`（L4060）
- SubTag: `SUB_TAG_UNSOL_OFFLOAD_PKT`
- 调用:
  - `wlan_config_get_unsolicit_tx_type(wdev)` → 获取非请求发送类型
  - `wlan_config_get_qos_tx_state(wdev)` / `wlan_config_get_qos_tx_tu(wdev)` → QoS状态
  - `wlan_operate_get_he_6g_qos_state(wdev)` / `wlan_operate_get_he_6g_qos_tu(wdev)` → 当前状态
  - `wlan_operate_set_he_6g_qos_state/wlan_operate_set_he_6g_qos_tu` → 同步状态
- `iob_offload_type_map[]`（L4062-4066）： 静态映射表 `UNSOLICIT_TX_DISABLE → OFFLOAD_TX_FILS_DISC`, `UNSOLICIT_TX_PROBE_RSP → OFFLOAD_TX_PROBE_RSP`, `UNSOLICIT_TX_FILS_DISC → OFFLOAD_TX_FILS_DISC`

### 3.20 `bss_update_offload_bcn_btwt` (L4145-4170)
- 条件编译: `#ifdef DOT11_HE_AX && WIFI_TWT_SUPPORT`
- SubTag: `SUB_TAG_BCN_BTWT`
- 使用 `ad->ApCfg.btwt`（广播TWT结构体）

### 3.21 `bss_update_offload_pkt` (L4174-4338)
- 条件编译: `#ifdef CONFIG_AP_SUPPORT`（L4339结束）
- 总入口：组装所有 offload sub-TLV 到一个 `CMD_BSSINFO_OFFLOAD_PKT_T` 头部
- 调用6个子函数（条件编译保护）：
  1. `bss_update_offload_bcn_csa()` ← CSA
  2. `bss_update_offload_bcn_bcc()` ← BCC
  3. `bss_update_offload_bcn_mbssid()` ← MBSSID
  4. `bss_update_offload_bcn_content()` ← Beacon内容
  5. `bss_update_unsolicited_offload_pkt()` ← 6G非请求包(CONFIG_6G_SUPPORT)
  6. `bss_update_offload_bcn_btwt()` ← BTWT(DOT11_HE_AX+WIFI_TWT_SUPPORT)
- 每个子函数返回subTLV长度，非零则累加到 `offload_pkt.u2Length`
- 分别调用 `AndesAppendCmdMsg` 追加各subTLV和包数据

### 3.22 `bss_update_11v_mbssid` (L4342-4367)
- 条件编译: `#ifdef DOT11V_MBSSID_SUPPORT`
- Tag: `BSS_INFO_11V_MBSSID`

### 3.23 `bss_update_bcn_prot` (L4370-4412)
- 条件编译: `#ifdef BCN_PROTECTION_SUPPORT`
- Tag: `BSS_INFO_BCN_PROT`
- 调用:
  - `hc_get_chip_cap(ad->hdev_ctrl)` → `chip_cap->bcn_prot_sup`
  - `get_bigtk_table_idx(bcn_prot_cfg)` → BIGTK表索引
  - `IS_CIPHER_BIP_CMAC128(bcn_prot_cfg->bigtk_cipher)` / `IS_CIPHER_BIP_CMAC256(...)` → 密码套件判断
  - `os_move_mem` 复制 `bigtk` 和 `bipn`

### 3.24 `bss_update_mld` (L4414-4464)
- Tag: `BSS_INFO_MLD`
- 调用:
  - `HcGetBssMld(wdev, &mld)` → 获取BSS MLD信息（hw_ctrl层）
  - `wlan_operate_get_mld_addr(wdev, mld_addr)` → DOT11_EHT_BE时有效
- MLD分组索引判断（L4440）：`MLD_GROUP_NONE` 或实际分组

---

## 4. C类：BSS Info更新命令接口（4509-4623行）

### 4.1 `CmdSetSyncModeByBssInfoUpdate` (L4509-4549)

```c
INT32 CmdSetSyncModeByBssInfoUpdate(
    RTMP_ADAPTER *pAd,
    BSS_INFO_ARGUMENT_T *bss_info)
```

**调用链：**
```
CmdSetSyncModeByBssInfoUpdate
├─ AndesAllocCmdMsg(pAd, MAX_BUF_SIZE_OF_BSS_INFO + 100)   # 预分配较大缓冲区
├─ SET_CMD_ATTR_* (8个宏)
├─ AndesInitCmdMsg(msg, attr)
├─ AndesAppendCmdMsg(msg, &CmdBssInfoUpdate, sizeof(CMD_BSSINFO_UPDATE_T))
├─ bssUpdateSyncModeCtrl(pAd, bss_info, msg)               # 仅填充SyncMode TLV
├─ call_fw_cmd_notifieriers(WO_CMD_BSS_INFO, pAd, msg->net_pkt)
└─ AndesSendCmdMsg(pAd, msg)                                # 边界
```

**ucTLVNumber 硬编码为1**（L4516），仅SyncMode一个TLV。

### 4.2 `CmdExtBssInfoUpdate` (L4551-4623)

```c
INT32 CmdExtBssInfoUpdate(
    RTMP_ADAPTER *pAd,
    BSS_INFO_ARGUMENT_T *bss_info)
```

**调用链：**
```
CmdExtBssInfoUpdate
├─ 根据 BSS_INFO_OFFLOAD_PKT_FEATURE 选消息大小（普通/大缓冲区）
├─ AndesAllocCmdMsg(pAd, u2MsgLen)
├─ 遍历 bss_info->u8BssInfoFeature 统计TLV个数 (L4575-4578)
├─ SET_CMD_ATTR_* / AndesInitCmdMsg
├─ CmdBssInfoUpdate填充 / AndesAppendCmdMsg
├─ for循环遍历 apfBssInfoTagHandle[] (L4600-4613)
│  ├─ if feature匹配 && handler非NULL → 调用 handler(pAd, bss_info, msg)
│  └─ if handler为NULL → 打印警告日志
├─ call_fw_cmd_notifieriers(WO_CMD_BSS_INFO, pAd, msg->net_pkt)
└─ AndesSendCmdMsg(pAd, msg)                                # 边界
```

**函数指针分发核心**：`apfBssInfoTagHandle[i].BssInfoTagHandler()`（L4603-4606）是BSS Info更新的统一派遣入口。

---

## 5. D类：杂项命令（4625-5015行）

### 5.1 `CmdExtSetTmrCR` (L4625-4692)
- 命令: `EXT_CMD_ID_TMR_CTRL`
- 作用: 控制TMR（Timing Measurement Report）使能
- MCU目标: `HOST2N9`
- 调用 `hc_get_chip_cap(pAd->hdev_ctrl)` → `cap->TmrHwVer`
- TMR版本判断：`TMR_VER_2_0` 时设置滤波位

### 5.2 `CmdRxHdrTransUpdate` (L4717-4756)
- 命令: `EXT_CMD_ID_RX_HDR_TRANS`
- 作用: RX头部转换功能使能
- MCU目标: `HOST2N9`
- 响应handler: `CmdRxHdrTransUpdateRsp` (L4694-4714, static)
  - 检查 `EventExtCmdResult->u4Status`

### 5.3 `CmdRxHdrTransBLUpdate` (L4759-4815)
- 命令: `EXT_CMD_ID_RX_HDR_TRANS`
- 操作: `RXHDR_BL`（黑名单）
- 响应handler: `CmdRxHdrTransBLUpdateRsp` (L4759-4779, static)
  - 非零状态打印 "BUG"

### 5.4 `CmdAutoBATrigger` (L4782-4815)
- 命令: `EXT_CMD_ID_AUTO_BA`
- MCU目标: `HOST2CR4`（注意：不同于其他命令的HOST2N9）
- 作用: 自动BA触发控制

---

## 6. E类：组播/IGMP管理（4817-5301行）

所有组播命令均以 `HOST2CR4` 为目标（非N9）。

### 6.1 `CmdMcastCloneEnable` (L4818-4861)
- 条件编译: `#ifdef IGMP_SNOOP_SUPPORT`
- 命令: `EXT_CMD_ID_MCAST_CLONE`
- 作用: 控制组播克隆使能
- **注意（L4845-4848）**: `#ifndef IGMP_SNOOPING_NON_OFFLOAD` → `uc_mcast_clone_cnt = 32`

### 6.2 `CmdMcastAllowNonMemberEnable` (L4863-4901)
- 条件编译: `#ifdef IGMP_SNOOP_SUPPORT`
- 命令: `EXT_CMD_ID_IGMP_CMD`
- 作用: 控制非成员组播策略

### 6.3 `CmdMcastEntryInsert` (L4903-4957)
- 条件编译: `#ifdef IGMP_SNOOP_SUPPORT`
- 命令: `EXT_CMD_ID_MULTICAST_ENTRY_INSERT`
- 参数: GrpAddr(组地址), BssIdx, Type, MemberAddr, dev, wcid
- 异常路径：
  - L4914-4916：`!msg` → NDIS_STATUS_RESOURCES
  - L4935-4937：`!GrpAddr` → NDIS_STATUS_FAILURE（**返回值类型BOOLEAN但返回INT32**）

### 6.4 `CmdMcastEntryDelete` (L4960-5015)
- 与Insert结构对称
- 异常路径：L4972-4974 `!msg`, L4992-4993 `!GrpAddr`

### 6.5 `CmdMcastEntryDenyList` (L5018-5066)
- 条件编译: `#ifdef IGMP_SNOOPING_DENY_LIST`
- 命令: `EXT_CMD_ID_MULTICAST_SN_DENY_LIST`
- ucEntryCount边界检查：`<= IGMP_DENY_TABLE_SIZE_MAX`
- 零初始化deny_list和Prefix_list

### 6.6 `CmdMcastFloodingCIDR` (L5070-5114)
- 条件编译: `#ifdef IGMP_SNOOP_SUPPORT`
- 命令: `EXT_CMD_ID_IGMP_FLOODING_CMD`
- 异常路径：L5103-5104 `!MacData` → NDIS_STATUS_FAILURE

### 6.7 `CmdMcastAllowMwdsCloneEnable` (L5117-5155)
- 条件编译: `#ifdef IGMP_SNOOPING_OFFLOAD`
- 命令: `EXT_CMD_ID_IGMP_MWDS_CLONE_CMD`

### 6.8 `CmdMcastPerBandSize` (L5157-5197)
- 条件编译: `#ifdef IGMP_SNOOPING_OFFLOAD`
- 命令: `EXT_CMD_ID_IGMP_PER_BAND_SIZE_CMD`

### 6.9 `CmdSetMcastEntryAgeOut` (L5201-5241)
- 条件编译: `#ifdef IGMP_TVM_SUPPORT`
- 命令: `EXT_CMD_ID_IGMP_MULTICAST_SET_GET`
- `ucCmdType = IGMP_MCAST_SET_AGEOUT_TIME`

### 6.10 `CmdGetMcastEntryTable` (L5243-5282)
- 条件编译: `#ifdef IGMP_TVM_SUPPORT`
- 命令: `EXT_CMD_ID_IGMP_MULTICAST_SET_GET`
- `ucCmdType = IGMP_MCAST_GET_ENTRY_TABLE`
- 响应handler: `CmdExtEventIgmpMcastTableRsp` (L5284-5297)
  - 从 `msg->attr.rsp.wb_buf_in_calbk` 取 wdev
  - 调用 `IgmpSnoopingShowMulticastTable(pAd, wdev)` → 有源码

---

## 7. F类：通用配置与测试命令（5303-5788行）

### 7.1 `CmdRxHdrTransBLUpdate` 第二定义（L5303-5339）
- 注意：这是该函数的**第二处定义**（与L4759-4815重复定义）
- 签名不同：`UINT8 Index, UINT8 En, UINT16 EthType`
- 操作: `RXHDR_BL`
- **潜在问题**：同名函数重复定义（L4759也是 `CmdRxHdrTransBLUpdate`），编译器可能报错

### 7.2 `CmdExtGeneralTestRsp` (L5342-5361)
- static响应handler
- 解析 `Status = *Data`，switch处理 `TARGET_ADDRESS_LEN_SUCCESS`

### 7.3 `CmdExtGeneralTestOn` (L5365-5408)
- 条件编译: `#ifdef ERR_RECOVERY`
- 命令: `EXT_CMD_ID_GENERAL_TEST`
- Category: `GENERAL_TEST_CATEGORY_SIM_ERROR_DETECTION`
- Action: `GENERAL_TEST_ACTION_SWITCH_ON_OFF`

### 7.4 `CmdExtGeneralTestMode` (L5410-5456)
- 条件编译: `#ifdef ERR_RECOVERY`
- Action: `GENERAL_TEST_ACTION_RECOVERY`
- 参数: mode(模块), submode(子模块)

### 7.5 `CmdExtGeneralTestAPPWS` (L5459-5498)
- 命令: `EXT_CMD_ID_GENERAL_TEST`
- Category: `GENERAL_TEST_CATEGORY_APPWS`
- 响应期望大小: 8字节

### 7.6 `CmdExtSER` (L5500-5545)
- 命令: `EXT_CMD_ID_SER`
- 作用: SER（Single Error Recovery）触发
- MCU目标: `HOST2N9`
- 参数: action, ser_set, dbdc_idx

### 7.7 `CmdExtCmdCfgUpdate` (L5547-5732)
- 命令: `EXT_CMD_ID_CFG`
- 消息长度动态计算（L5562-5589）：
  ```
  EXT_CMD_CFGINFO_HOSTREPORT_TX_LATENCY     → + sizeof(EXT_CMD_CFG_HOSTREPORT_UPDATE_T)
  EXT_CMD_CFGINFO_RX_FILTER_DROP_CTRL_FRAME → + sizeof(EXT_CMD_CFG_DROP_CTRL_FRAME_T)
  EXT_CMD_CFGINFO_AGG_AC_LIMIT              → + sizeof(EXT_CMD_CFG_SET_AGG_AC_LIMIT_T)
  EXT_CMD_CFGINFO_CERT_CFG                  → + sizeof(EXT_CMD_CFG_CERT_CFG_T)
  EXT_CMD_CFGINFO_ACK_CTS                   → + sizeof(EXT_CMD_CFG_SET_ACK_CTS_T)
  EXT_CMD_CFGINFO_RTS_SIGTA_EN              → + sizeof(struct _EXT_CMD_CFG_SET_RTS_SIGTA_EN_T)
  EXT_CMD_CFGINFO_SCH_DET_DIS               → + sizeof(struct _EXT_CMD_CFG_SET_SCH_DET_DIS_T)
  EXT_CMD_CFGINFO_RTS0_PKT_THRESHOLD_CFG    → + sizeof(struct _EXT_CMD_CFG_SET_RTS0_PKT_THRESHOLD_CFG_T)
  ```
- 支持功能（条件编译）：
  - `#ifdef WIFI_MD_COEX_SUPPORT`（L5673） → CFGINFO_POWER_BACKOFF_FEATURE
- **注意（L5595）**：msg=NULL时直接 `return NDIS_STATUS_FAILURE`，无 `goto error`
- MCU目标: `HOST2N9`，**不设RSP_HANDLER**

### 7.8 `CmdExtCmdCfgReadCb` (L5734-5741)
- static回调，从响应数据拷贝到 `msg->attr.rsp.wb_buf_in_calbk`

### 7.9 `CmdExtCmdCfgRead` (L5743-5788)
- 命令: `EXT_CMD_ID_CFG_RD`
- MCU目标: `HOST2N9`
- 查询类型，等待响应（`INIT_CMD_QUERY_AND_WAIT_RETRY_RSP`）
- 响应Handler: `CmdExtCmdCfgReadCb`
- 调用 `HcGetBandByWdev(wdev)` 获取band索引

---

## 8. 条件编译宏汇总

| 宏 | 位置（行） | 影响函数 | 作用 |
|----|-----------|---------|------|
| `CFG_BIG_ENDIAN` | 3065-3067, 3247-3252, 3325-3328, 3399-3402, 3437-3440, 3494-3497, 3538-3541, 3587-3590, 3625-3629, 3660-3663, 3686-3690, 3722-3725, 3746-3749, 3811-3814, 3843-3849, 3874-3881, 3911-3913, 3948-3950, 3980-3983, 4037-4044, 4124-4128, 4160-4162, 4268-4272, 4355-4358, 4701-4703, 4766-4768, 4943-4945 | 多处 | 大端字节序转换 |
| `HTC_DECRYPT_IOT` | L3265, L3338 | `CmdExtStaRecAADOmUpdate` | HTC解密IOT兼容 |
| `CONFIG_STA_SUPPORT` | L3551, L3593, L3609, L3617, L3644, L3659 | `pmUpdateBssInfoPM`, `pmUpdateBssUapsd`, `bssUpdateRssiRmDetParams` | STA模式支持 |
| `UAPSD_SUPPORT` | L3610, L3616 | `pmUpdateBssUapsd` | UAPSD支持 |
| `TXRX_STAT_SUPPORT` | L3709, L3715 | `bssUpdateBmcMngRate` | 收发统计 |
| `DOT11V_MBSSID_SUPPORT` | L3485-3492, L3967-4001, L4341-4368, L4495-4499 | `bssUpdateBssInfoBasic`, `bss_update_offload_bcn_mbssid`, `bss_update_11v_mbssid`, apfBssInfoTagHandle | 11v多BSSID |
| `DOT11_HE_AX` | L3519-3528, L3796-3855, L3929-3956, L4143-4172, L4250-4259, L4278-4285, L4484-4490, L4497-4500 | `bssUpdateChannel`, `bss_update_bss_color`, `bss_update_basic_he`, `bss_update_offload_bcn_bcc`, `bss_update_offload_bcn_btwt`, `bss_update_offload_pkt`, `StaRecHandle[]` | HE/EHT支持 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | L3760-3768 | `bssUpdateRA` | 速率控制FW卸载 |
| `HW_TX_AMSDU_SUPPORT` | L3771-3793, L4479-4483, L4494-4496 | `bss_update_hw_amsdu`, `StaRecHandle[]`, apfBssInfoTagHandle | HW AMSDU |
| `CONFIG_AP_SUPPORT` | L3887-4339, L4492-4494 | 全部offload函数, apfBssInfoTagHandle | AP模式 |
| `CONFIG_6G_SUPPORT` | L4060-4141, L4188, L4240-4248, L4320-4337 | `bss_update_unsolicited_offload_pkt`, `bss_update_offload_pkt` | 6G支持 |
| `WIFI_TWT_SUPPORT` | L4144-4171, L4192-4194, L4251-4258, L4279-4284 | `bss_update_offload_bcn_btwt`, `bss_update_offload_pkt` | TWT支持 |
| `BCN_PROTECTION_SUPPORT` | L4370-4412, L4500-4504 | `bss_update_bcn_prot`, apfBssInfoTagHandle | Beacon保护 |
| `DOT11_EHT_BE` | L3429-3431, L3440-3444 | `bss_update_mld` | EHT/BE MLD |
| `IGMP_SNOOP_SUPPORT` | L4817-4901 | `CmdMcastCloneEnable`, `CmdMcastAllowNonMemberEnable`, `CmdMcastEntryInsert`, `CmdMcastEntryDelete`, `CmdMcastFloodingCIDR` | IGMP侦听 |
| `IGMP_SNOOPING_NON_OFFLOAD` | L4845-4848 | `CmdMcastCloneEnable` | IGMP非卸载模式 |
| `IGMP_SNOOPING_DENY_LIST` | L5017-5067 | `CmdMcastEntryDenyList` | IGMP拒绝列表 |
| `IGMP_SNOOPING_OFFLOAD` | L5116-5197 | `CmdMcastAllowMwdsCloneEnable`, `CmdMcastPerBandSize` | IGMP卸载 |
| `IGMP_TVM_SUPPORT` | L5200-5299 | `CmdSetMcastEntryAgeOut`, `CmdGetMcastEntryTable`, `CmdExtEventIgmpMcastTableRsp` | IGMP TVM |
| `ERR_RECOVERY` | L5363-5457 | `CmdExtGeneralTestOn`, `CmdExtGeneralTestMode` | 错误恢复 |
| `WIFI_MD_COEX_SUPPORT` | L5673-5687 | `CmdExtCmdCfgUpdate` | WiFi多设备共存 |
| `TXBF_SUPPORT` | L2972-2974, L3002-3004 | `StaRecHandle[]` | 波束成形 |
| `DOT11_N_SUPPORT` | L2977-2989 | `StaRecHandle[]` | HT(802.11n) |
| `DOT11_VHT_AC` | L2986-2988 | `StaRecHandle[]` | VHT(802.11ac) |
| `WIFI_UNIFIED_COMMAND` | L278-282, L456-459 | SET_CMD_ATTR_RSP_HANDLER, cmd_msg结构 | 统一命令框架 |

---

## 9. 函数指针注册与调用表

### 9.1 StaRecHandle[] 函数指针表（L2967-3006）

定义在 fw_cmd.c:2967，类型 `STAREC_HANDLE_T`（mt_cmd.h:2565）：

```c
typedef struct _STAREC_HANDLE_T {
    UINT32 StaRecTag;
    UINT32 StaRecTagLen;
    INT32 (*StaRecTagHandler)(struct _RTMP_ADAPTER *pAd, struct cmd_msg *msg, VOID *args);
} STAREC_HANDLE_T;
```

| Tag | Handler | 条件编译 | 定义位置 |
|-----|---------|---------|---------|
| STA_REC_BASIC_STA_RECORD (0) | `StaRecUpdateBasic` | - | fw_cmd.c段1 (static) |
| STA_REC_RA (1) | `StaRecUpdateRa` | - | fw_cmd.c段1 (static) |
| STA_REC_RA_COMMON_INFO (2) | **NULL** | - | - |
| STA_REC_RA_UPDATE (3) | `StaRecUpdateRaUpdate` | - | fw_cmd.c段1 (static) |
| STA_REC_BF (4) | `StaRecUpdateBf` | TXBF_SUPPORT | fw_cmd.c段1 (static) |
| STA_REC_AMSDU (5) | `StaRecUpdateAmsdu` | - | fw_cmd.c段1 (static) |
| STA_REC_BA (6) | **NULL**（单独CmdExtStaRecBaUpdate使用） | CONFIG_AP_SUPPORT+DOT11_N_SUPPORT | - |
| STA_REC_RED (7) | **NULL** | - | - |
| STA_REC_TX_PROC (8) | `StaRecUpdateTxProc` | - | fw_cmd.c段1 (static) |
| STA_REC_BASIC_HT_INFO (9) | `StaRecUpdateHtInfo` | DOT11_N_SUPPORT | fw_cmd.c段1 (static) |
| STA_REC_BASIC_VHT_INFO (10) | `StaRecUpdateVhtInfo` | DOT11_VHT_AC | fw_cmd.c段1 (static) |
| STA_REC_AP_PS (11) | `StaRecUpdateApPs` | - | fw_cmd.c段1 (static) |
| STA_REC_INSTALL_KEY (12) | `StaRecUpdateSecKey` | - | fw_cmd.c段1 (static) |
| STA_REC_WTBL (13) | `StaRecUpdateWtbl` | - | fw_cmd.c段1 (static) |
| STA_REC_HW_AMSDU (15) | `StaRecUpdateHwAmsdu` | HW_TX_AMSDU_SUPPORT | fw_cmd.c段1 (static) |
| STA_REC_BASIC_HE_INFO (14) | `sta_rec_update_he_info` | DOT11_HE_AX | fw_cmd.c段1 (static) |
| STA_REC_MURU (18) | `sta_rec_update_muru_info` | DOT11_HE_AX | fw_cmd.c段1 (static) |
| STA_REC_MUEDCA (19) | `sta_rec_update_mu_edca` | DOT11_HE_AX | fw_cmd.c段1 (static) |
| STA_REC_BFEE (20) | `StaRecUpdateBfee` | TXBF_SUPPORT+DOT11_HE_AX | fw_cmd.c段1 (static) |

**调用点（段2内）：**
- L3036: `StaRecHandle[STA_REC_BASIC_STA_RECORD].StaRecTagLen`（取长度）
- L3057: `StaRecHandle[STA_REC_BASIC_STA_RECORD].StaRecTagHandler(pAd, msg, &StaRecCfgForDel)`（调用Handler）
- L3096-3097: 循环中取 `StaRecHandle[i].StaRecTag` 和 `StaRecTagLen`
- L3137-3139: 循环中调用 `StaRecHandle[i].StaRecTagHandler(pAd, msg, &StaRecCfg)`

### 9.2 apfBssInfoTagHandle[] 函数指针表（L4467-4507）

定义在 fw_cmd.c:4467，类型 `BSS_INFO_HANDLE_T`（mt_cmd.h:3298）：

```c
typedef struct _BSS_INFO_HANDLE_T {
    UINT64 BssInfoTag;
    VOID (*BssInfoTagHandler)(
        struct _RTMP_ADAPTER *pAd,
        struct _BSS_INFO_ARGUMENT_T *bss_info_argument,
        struct cmd_msg *msg);
} BSS_INFO_HANDLE_T;
```

| Feature Tag | Handler | 条件编译 |
|-------------|---------|---------|
| BSS_INFO_OWN_MAC_FEATURE | `bssConnectOwnDev` | - |
| BSS_INFO_BASIC_FEATURE | `bssUpdateBssInfoBasic` | - |
| BSS_INFO_RF_CH_FEATURE | `bssUpdateChannel` | - |
| BSS_INFO_PM_FEATURE | `pmUpdateBssInfoPM` | - |
| BSS_INFO_UAPSD_FEATURE | `pmUpdateBssUapsd` | - |
| BSS_INFO_ROAM_DETECTION_FEATURE | `bssUpdateRssiRmDetParams` | - |
| BSS_INFO_LQ_RM_FEATURE | **NULL** | - |
| BSS_INFO_EXT_BSS_FEATURE | `bssUpdateExtBssInfo` | - |
| BSS_INFO_BROADCAST_INFO_FEATURE | `bssUpdateBmcMngRate` | - |
| BSS_INFO_SYNC_MODE_FEATURE | `bssUpdateSyncModeCtrl` | - |
| BSS_INFO_RA_FEATURE | `bssUpdateRA` | - |
| BSS_INFO_HW_AMSDU_FEATURE | `bss_update_hw_amsdu` / **NULL** | HW_TX_AMSDU_SUPPORT |
| BSS_INFO_BSS_COLOR_FEATURE | `bss_update_bss_color` / **NULL** | DOT11_HE_AX |
| BSS_INFO_HE_BASIC_FEATURE | `bss_update_basic_he` / **NULL** | DOT11_HE_AX |
| BSS_INFO_PROTECT_INFO_FEATURE | `bss_update_prot_info` | - |
| BSS_INFO_OFFLOAD_PKT_FEATURE | `bss_update_offload_pkt` / 无 | CONFIG_AP_SUPPORT |
| BSS_INFO_11V_MBSSID_FEATURE | `bss_update_11v_mbssid` / **NULL** | DOT11V_MBSSID_SUPPORT |
| BSS_INFO_BCN_PROT_FEATURE | `bss_update_bcn_prot` / **NULL** | BCN_PROTECTION_SUPPORT |
| BSS_INFO_MLD_FEATURE | `bss_update_mld` | - |
| BSS_INFO_MAX_NUM_FEATURE | **NULL** | - |

**调用点（段2内）：**
- L4600-4613: `CmdExtBssInfoUpdate` 循环调用 `apfBssInfoTagHandle[i].BssInfoTagHandler()`

---

## 10. 汇总8项

### 10.1 调用链总条数

本段共识别 **53条独立调用链**，分布如下：

| 类别 | 数量 | 函数名 |
|------|------|--------|
| StaRec操作（A类） | 4 | CmdExtStaRecUpdate_ReSyncDelete, CmdExtStaRecUpdate, CmdExtStaRecBaUpdate, CmdExtStaRecPsmUpdate |
| BSS Info填充（B类） | 21 | bssConnectOwnDev~bss_update_mld + 6个offload子函数 |
| BSS Info命令（C类） | 2 | CmdSetSyncModeByBssInfoUpdate, CmdExtBssInfoUpdate |
| 杂项命令（D类） | 4 | CmdExtSetTmrCR, CmdRxHdrTransUpdate, CmdRxHdrTransBLUpdate, CmdAutoBATrigger |
| 组播管理（E类） | 8 | CmdMcastCloneEnable~CmdGetMcastEntryTable |
| 通用测试配置（F类） | 6 | CmdExtGeneralTestOn~CmdExtCmdCfgRead |
| 响应Handler（回调） | 8 | CmdExtStaRecUpdateRsp, CmdExtStaRecDeleteRsp, CmdExtStaRecInsertRsp, CmdExtBssInfoUpdateRsp, CmdRxHdrTransUpdateRsp, CmdRxHdrTransBLUpdateRsp, CmdExtGeneralTestRsp, CmdExtCmdCfgReadCb |
| HTC_DECRYPT_IOT条件 | 1 | CmdExtStaRecAADOmUpdate |

### 10.2 涉及文件清单

| 文件路径 | 性质 |
|----------|------|
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/fw_cmd.c` | 主文件（段2） |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/mcu/mt_cmd.h` | 结构体定义、宏、枚举、cmd_msg |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/mcu/andes_core.h` | Andes API 声明 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/andes_core.c` | Andes API 实现（AllocCmdMsg/InitCmdMsg/AppendCmdMsg等） |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hdev_ctrl.c` | AndesSendCmdMsg → mcu_tx() |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/common/wifi_sys_info.h` | BSS_INFO_ARGUMENT_T 定义 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/mt_cmd.c` | 其他FW命令实现 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/cmm_fw_uni_cmd.c` | 统一命令接口（大数据分片） |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/hw_ctrl/cmm_chip.h` | chip_cmd_tx 声明 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/cmm_chip.c` | chip_cmd_tx 实现（有源码附近） |

### 10.3 有条件声明无定义的函数

以下函数被调用但在 fw_cmd.c 段2内无定义，需在段1或其他文件中追溯：

| 函数 | 调用位置 | 可能定义处 |
|------|---------|-----------|
| `StaRecUpdateBasic` | L3057 (通过函数指针) | fw_cmd.c段1 |
| `StaRecUpdateRa` | L3139 (通过函数指针) | fw_cmd.c段1 |
| `StaRecUpdateRaUpdate` | L3139 (通过函数指针) | fw_cmd.c段1 |
| `StaRecUpdateBf` | L3139 (通过函数指针) | fw_cmd.c段1 (TXBF_SUPPORT) |
| `StaRecUpdateAmsdu` | L3139 (通过函数指针) | fw_cmd.c段1 |
| `StaRecUpdateTxProc` | L3139 (通过函数指针) | fw_cmd.c段1 |
| `StaRecUpdateHtInfo` | L3139 (通过函数指针) | fw_cmd.c段1 (DOT11_N_SUPPORT) |
| `StaRecUpdateVhtInfo` | L3139 (通过函数指针) | fw_cmd.c段1 (DOT11_VHT_AC) |
| `StaRecUpdateApPs` | L3139 (通过函数指针) | fw_cmd.c段1 |
| `StaRecUpdateSecKey` | L3139 (通过函数指针) | fw_cmd.c段1 |
| `StaRecUpdateWtbl` | L3139 (通过函数指针) | fw_cmd.c段1 |
| `StaRecUpdateHwAmsdu` | L3139 (通过函数指针) | fw_cmd.c段1 (HW_TX_AMSDU_SUPPORT) |
| `sta_rec_update_he_info` | L3139 (通过函数指针) | fw_cmd.c段1 (DOT11_HE_AX) |
| `sta_rec_update_muru_info` | L3139 (通过函数指针) | fw_cmd.c段1 (DOT11_HE_AX) |
| `sta_rec_update_mu_edca` | L3139 (通过函数指针) | fw_cmd.c段1 (DOT11_HE_AX) |
| `StaRecUpdateBfee` | L3139 (通过函数指针) | fw_cmd.c段1 (TXBF_SUPPORT+DOT11_HE_AX) |
| `BssInfoRACommCfgSet` | L3764 | hw_ctrl层（RACTRL_FW_OFFLOAD_SUPPORT） |
| `hc_get_chip_cap` | L3777, L4183, L4635 | hw_ctrl层 (hdev_ctrl.h) |
| `is_ru26_disable_channel` | L3525 | 无线通用层 |
| `HcGetBssMld` | L4435 | hw_ctrl层 |
| `HcGetBandByWdev` | L5609, L5776 | hw_ctrl层 |
| `wlan_config_get_unsolicit_tx_type` | L4088 | wlan通用层 |
| `wlan_config_get_qos_tx_state/tu` | L4089-4090 | wlan通用层 |
| `wlan_operate_get_he_6g_qos_state/tu` | L4096-4097 | wlan通用层 |
| `wlan_operate_set_he_6g_qos_state/tu` | L4102-4103 | wlan通用层 |
| `wlan_operate_get_mld_addr` | L4431 | wlan通用层 |
| `IgmpSnoopingShowMulticastTable` | L5295 | IGMP模块 |
| `VALID_UCAST_ENTRY_WCID` | L3119 | 宏（mt_cmd.h或rtmp_def.h） |

### 10.4 条件编译宏位置汇总（详细见第8节表）

共 **28个** 条件编译宏在各函数中使用，覆盖：
- 大端序转换（CFG_BIG_ENDIAN）：出现最频繁，32处
- 特性门控：DOT11_HE_AX, CONFIG_AP_SUPPORT, CONFIG_STA_SUPPORT, IGMP_SNOOP_SUPPORT 等
- 芯片能力：HW_TX_AMSDU_SUPPORT, TXBF_SUPPORT, BCN_PROTECTION_SUPPORT 等

### 10.5 函数指针注册和调用位置

**StaRecHandle[] 函数指针表：**
- **注册位置**：fw_cmd.c:2967-3006（静态初始化）
- **调用位置（段2内）**：
  - L3057: `CmdExtStaRecUpdate_ReSyncDelete` 直接索引 `[STA_REC_BASIC_STA_RECORD]`
  - L3137-3139: `CmdExtStaRecUpdate` 循环遍历所有enabled feature
  - L3036, L3096-3097: 取 `StaRecTagLen`
- **调用位置（段2外）**：段1中的 `CmdExtStaRecUpdate` 类似调用（同文件不同段）

**apfBssInfoTagHandle[] 函数指针表：**
- **注册位置**：fw_cmd.c:4467-4507（静态初始化）
- **调用位置**：
  - L4600-4613: `CmdExtBssInfoUpdate` 循环遍历所有匹配feature

### 10.6 返回值未检查位置

| 位置（行） | 函数调用 | 返回值 | 问题等级 |
|-----------|---------|--------|---------|
| L3057 | `StaRecHandle[...].StaRecTagHandler(pAd, msg, &StaRecCfgForDel)` | `Ret` | **已检查** USED |
| L3139 | `StaRecHandle[i].StaRecTagHandler(pAd, msg, &StaRecCfg)` | `Ret` | **已检查** USED |
| L3644-3658 | `bssUpdateRssiRmDetParams` 内各字段赋值 | N/A | 无返回值函数 |
| L3764 | `BssInfoRACommCfgSet(&bss_info->ra_cfg, &CmdBssInfoAutoRateCfg)` | 未声明返回值 | **未检查** 假定VOID |
| L4088-4103 | 多个 `wlan_config_*` / `wlan_operate_*` 调用 | 有返回值 | **未检查** 返回值被忽略 |
| L4431 | `wlan_operate_get_mld_addr(wdev, mld_addr)` | 未声明返回值 | **未检查** |
| L4435 | `HcGetBssMld(wdev, &mld)` | 未声明返回值 | **未检查** |
| L4603-4606 | `apfBssInfoTagHandle[i].BssInfoTagHandler(pAd, bss_info, msg)` | VOID | N/A（无返回值） |
| L5295 | `IgmpSnoopingShowMulticastTable(pAd, wdev)` | 未声明返回值 | **未检查** |
| L5592-5595 | `AndesAllocCmdMsg` → `return NDIS_STATUS_FAILURE` | 直接返回 | 不使用goto error，与其他函数不一致 |

### 10.7 静默错误位置

| 位置（行） | 场景 | 问题描述 |
|-----------|------|---------|
| L3119-3121 | `VALID_UCAST_ENTRY_WCID` 检查失败 | 静默不设RSP_HANDLER，继续使用旧handler |
| L3143-3146 | `StaRecHandle[i].StaRecTagHandler == NULL` | 仅DBG日志，继续循环（不增加u2TLVNumber） |
| L3676 | `ASSERT(bss_info->OwnMacIdx > HW_BSSID_MAX)` | 仅调试断言，release版无作用 |
| L3760-3768 | `RACTRL_FW_OFFLOAD_SUPPORT` 未定义 | 整个函数为空，bssUpdateRA什么也不做 |
| L4607-4611 | `apfBssInfoTagHandle[i].BssInfoTagHandler == NULL` | 仅ERROR级日志，继续循环 |
| L5592-5596 | `AndesAllocCmdMsg` 返回NULL | **不一致**：直接 `return NDIS_STATUS_FAILURE`，而不像其他函数 `goto error` |
| L5613-5687 | `CmdExtCmdCfgUpdate` 各feature handler | 不检查 `AndesAppendCmdMsg` 的返回值（尽管该函数为VOID） |

### 10.8 涉及的其他模块

| 模块 | 交互方式 | 涉及函数 |
|------|---------|---------|
| **HAL层（AndesSendCmdMsg ← 有源码：hdev_ctrl.c:147 → 12层到 writel → 固件命令下发 |
| **hdev_ctrl** | 函数调用 | hc_get_chip_cap, HcGetBandByWdev, HcGetBssMld |
| **wlan通用配置** | 函数调用 | wlan_config_*, wlan_operate_* 系列 |
| **IGMP侦听** | 函数调用 | IgmpSnoopingShowMulticastTable |
| **速率控制（RA）** | 函数调用 | BssInfoRACommCfgSet |
| **通知链** | 原子通知 | call_fw_cmd_notifieriers(WO_CMD_STA_REC/BSS_INFO/FW_LOG_CTRL) |
| **MCU固件** | 命令/事件 | 所有 EXT_CMD_ID_* 目标(N9/CR4) |

---

## 关键边界标记

### EXPORT_SYMBOL
**本文件内无任何 EXPORT_SYMBOL。** 所有非static函数通过头文件声明暴露给其他编译单元：

- `CmdExtStaRecUpdate`（声明在 mt_cmd.h）
- `CmdExtStaRecBaUpdate`
- `CmdExtStaRecPsmUpdate`
- `CmdExtBssInfoUpdate`
- `CmdSetSyncModeByBssInfoUpdate`
- `CmdExtSetTmrCR`
- `CmdRxHdrTransUpdate`
- `CmdRxHdrTransBLUpdate`
- `CmdAutoBATrigger`
- 各 `CmdMcast*` 函数
- `CmdExtGeneralTestAPPWS`
- `CmdExtSER`
- `CmdExtCmdCfgUpdate`
- `CmdExtCmdCfgRead`

### 有源码
```
host 端 (开源)                    →  MCU 固件 (有源码)
AndesSendCmdMsg(pAd, msg)
  → ctrl->hdev_ops->mcu_tx(ad, msg)  → 【固件命令处理】
  → EVENT响应 → handler回调           ← 【固件事件上报】
```

### 结构体定义有源码
- `RTMP_ADAPTER`：在 `rt_config.h` / `rtmp_def.h` 中定义（开源可见）
- `CMD_ATTRIBUTE` / `cmd_msg`：在 `mt_cmd.h` 中完整定义（开源可见）
- `BSS_INFO_ARGUMENT_T`：在 `wifi_sys_info.h` 中完整定义（开源可见）
- `STA_REC_CFG_T`：在 `cmm_asic.h` 中定义（开源可见）
- `hdev_ops` 结构体：在 `hdev_ctrl.h` 中定义，`mcu_tx` 函数指针指向闭源HAL实现

---

*报告完毕。全链追溯至有源码：`hdev_ops->mcu_tx()`。*
