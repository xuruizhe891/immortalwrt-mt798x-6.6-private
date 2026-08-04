# 全链追溯报告：wlan_ioctl.c（2143 行）

> **文件路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/wlanif/wlan_ioctl.c`
> **总行数**: 2143 | **状态**: 逐行已读完毕（6 轮 Read）
> **追溯时间**: 2026-07-11

---

## 一、文件概述

该文件是 **TP-LINK 编写的 WLAN ioctl 调度层**（版权 TP-LINK Technologies），位于 **OpenWrt 用户态管理平面与 MediaTek Wi-Fi 7 驱动核心** 之间的桥梁层。编译进 `mt_wifi.ko` 内核模块。

### 包含的头文件链条

```
wlan_ioctl.c
 ├── rt_config.h          → rtmp_comm.h → rtmp_def.h, rtmp_chip.h, wlan_tr.h, ...
 ├── rtmp_comm.h          → 通用 RTMP 基础设施
 ├── wlanif/wlan_headers.h
 │    ├── wlan_common.h   → 通用 WLAN 类型/宏
 │    ├── wlan_exdep.h    → 外部依赖（有源码接口声明）
 │    ├── wlan_opts.h     → 编译选项
 │    ├── wlan_debug.h    → 调试/日志
 │    ├── wlan_event.h    → 事件定义
 │    ├── wlan_if.h       → WLAN 接口抽象（有源码）
 │    ├── wlan_8023.h     → 802.3 封装
 │    └── wlan_ioctl.h    → WIOCTL 命令枚举
 ├── mirrorEnd.h
 ├── bridge.h
 └── gpio.h               → GPIO 操作
```

---

## 二、调用链追溯（完整）

### 2.0 主入口：`wlan_ioctl()`（第 1969 行）

```c
STATUS wlan_ioctl(RTMP_ADAPTER *pAd, UINT32 unit, UINT32 cmd, void *arg, UINT32 len)
```

**调用者**：由上层调用（通过 `wlanif/wlan_headers.h`→`wlan_if.h` 声明接口），来源不详——可能是 `net_device->do_ioctl` 或 cfg80211 包装层。

**作用**: 中央分发器，`switch(cmd)` 将 ~50 个 WIOCTL 命令路由到对应的 `_ioctl*` 处理函数。

**命令范围**: 
- `WIOCTL_START` (0x1000) ~ `WIOCTL_SET_VAP_MAXSTA` (0x1000 + 99) = 核心范围
- `WIOCTL_PRIVATE_START` (0x2000) ~ `WIOCTL_SET_WPS_IN_PROGRESS` (0x2000 + 10) = 私有扩展
- 已实现 45/110+ 个命令

---

### 2.1 接口识别层

#### `wlGetInfAdapter()`（第 104 行）

```
调用者: wlSetSSID, wlSetBssid, wlSetApCli* 等 WLAN API 层函数
功能: 根据 pEndObj->pFuncTable 识别接口类型
路径:
 ├── MAIN_MBSSID       → RtmpMAINEndFuncTable（主 BSSID）
 ├── MBSS_SUPPORT      → RtmpMBSSEndFuncTable（多 BSSID）
 └── APCLI_SUPPORT     → RtmpApCliEndFuncTable（AP Client）
边界: 代码均在本文件内，开源
```

---

### 2.2 各 `_ioctl*` 处理函数调用链（完整枚举）

#### 2.2.0 调试类

| 命令 | 处理函数 | 行 | 向下调用链 | 边界 |
|------|---------|----|-----------|------|
| `WIOCTL_GET_DEBUG` | `_ioctlGetDebug` | 303 | 读全局变量 `g_tpwdDebug` | **本文件内** |
| `WIOCTL_SET_DEBUG` | `_ioctlSetDebug` | 309 | 写 `g_tpwdDebug` | **本文件内** |
| `WIOCTL_SHOW_DBG_LVLS` | `_ioctlShowDbgLvls` | 315 | `my_printf()` → 条件编译 `TPWD_DEBUG` | **本文件内** |

#### 2.2.1 SSID/BSSID 操作

| 命令 | 处理函数 | 行 | 向下调用链 | 边界 |
|------|---------|----|-----------|------|
| `WIOCTL_GET_SSID` | `_ioctlGetSsid` | 336 | `NdisMoveMemory()` → **`rtmp_comm.h`** → 内存复制宏 | 开源宏 |
| `WIOCTL_GET_BSSID` | `_ioctlGetBssid` | 356 | `NdisMoveMemory()` | 开源宏 |
| `WIOCTL_SET_SSID` | `_ioctlSetSsid` | 377 | `NdisMoveMemory/NdisZeroMemory` → `pAd->ApCfg.MBSSID[].Ssid` | 开源宏 |
| `WIOCTL_SET_HIDESSID` | `_ioctlSetHideSsid` | 593 | 写 `bHideSsid` + `WscControl`（`#ifdef WSC_V2_SUPPORT`） | **本文件内** |

#### 2.2.2 WLAN 启停

| 命令 | 处理函数 | 行 | 向下调用链 | 边界 |
|------|---------|----|-----------|------|
| `WIOCTL_START_WLAN` | `_ioctlStartWlan` | 515 | `os_wlanStart(pAd, unit)` → **`ap_cfg.c`** (开源) | 开源 → 闭源（os_wlanStart 内含 FW 下载） |
| `WIOCTL_STOP_WLAN` | `_ioctlStopWlan` | 522 | `APStop(pAd, ..., AP_BSS_OPER_BY_RF)` → **`ap.c:1842`** → 内部调用 `MlmeDeauthAllStation`, `BSSDestroy` | 开源(`ap.c`) → 闭源(HW ops) |
| `WIOCTL_START_VAP` | `_ioctlStartVap` | 462 | `APUpdate → APStop+APStartUp`, `UpdateBeaconHandler`, `bridgePortAdd`(通过 `netJobAdd`) | 开源→有源码 |
| `WIOCTL_STOP_VAP` | `_ioctlStopVap` | 407 | `MbssKickOutStas`, `UpdateBeaconHandler`, `ApCliIfDown`, `bridgePortRemove` | 开源→有源码 |

**有源码穿透**: `update_beacon_handler` 在 `bcn.c` 中开源，但内部调用 `HcUpdateBeacon` 等函数在 `hw_ctrl/` 模块中——该模块可能来自预编译对象。

#### 2.2.3 信道操作

| 命令 | 处理函数 | 行 | 向下调用链 | 边界 |
|------|---------|----|-----------|------|
| `WIOCTL_GET_CHANNEL` | `_ioctlGetChannel` | 528 | `wlan_operate_get_prim_ch(wdev)` → **`wlan_if.h`** 声明 | **有源码**接口 |
| `WIOCTL_SET_CHANNEL` | `_ioctlSetChannel` | 552 | 写 `wdev->channel`，`pAd->ApCfg.AutoChannelAlg`，MBSS 同步 | **本文件内**逻辑 |

#### 2.2.4 射频参数

| 命令 | 处理函数 | 行 | 向下调用链 | 边界 |
|------|---------|----|-----------|------|
| `WIOCTL_SET_DOMAIN` | `_ioctlSetDomain` | 611 | `snprintf` → `RT_CfgSetCountryNum()` → **`cmm_info.c`** (开源) → `RTMPSetCountryCode()` → **`cmm_info.c`** (开源) | 开源 |
| `WIOCTL_SET_RTS` | `_ioctlSetRTS` | 636 | `wlan_config_set_rts_len_thld()` → **`wlan_if.h`** 声明 | **有源码**接口 |
| `WIOCTL_SET_FRAG` | `_ioctlSetFrag` | 659 | `wlan_config_set_frag_thld()` → **`wlan_if.h`** 声明 | **有源码**接口 |
| `WIOCTL_SET_SGI` | `_ioctlSetShortGI` | 1124 | `wlan_config_set_vht_sgi()` → 有源码接口 | **有源码**接口 |
| `WIOCTL_SET_INTVAL` | `_ioctlSetInterval` | 1090 | 写 `pAd->CommonCfg.BeaconPeriod` | **本文件内** |
| `WIOCTL_SET_DTIM` | `_ioctlSetDtim` | 1106 | 写 `pAd->ApCfg.DtimPeriod` | **本文件内** |

#### 2.2.5 模式/带宽/功率

| 命令 | 处理函数 | 行 | 向下调用链 | 边界 |
|------|---------|----|-----------|------|
| `WIOCTL_SET_BGNMODE` | `_ioctlSetUMode` | 917 | `cfgmode_2_wmode()` → **`cmm_info.c`** (开源) → `RT_CfgSetMbssWirelessMode` → **`cmm_info.c`** (开源) | 开源 |
| `WIOCTL_SET_CHANWIDTH` | `_ioctlSetChanWidth` | 986 | `wlan_config_set_ht_bw()`, `wlan_config_set_vht_bw_all()` → **有源码接口** | **有源码** |
| `WIOCTL_SET_TXPWR` | `_ioctlSetTxPwr` | 1052 | `TxPowerDropCtrl()` → **`cmm_info.c:21054`** (开源) → 内部调用 `HcSetTxPwr` 等 HW 接口 | 开源→闭源(hw_ctrl) |

#### 2.2.6 安全配置

| 命令 | 处理函数 | 行 | 向下调用链 | 边界 |
|------|---------|----|-----------|------|
| `WIOCTL_SET_AUTH` | `_ioctlSetAuth` | 807 | → `_setMbssAuth` / `_setApcliAuth` → `SetWdevAuthMode()` → **`sec.h`** 声明 | **有源码**接口 |
| `WIOCTL_SET_CIPHER` | `_ioctlSetCipher` | 826 | `SetWdevEncrypMode()` → **`sec.h`** 声明 | **有源码**接口 |
| `WIOCTL_SET_KEY` | `_ioctlSetKey` | 872 | 写 `pSecConfig->PSK`，`WscControl.WpaPsk` | 本文件内 |
| `WIOCTL_SET_KEYIDX` | `_ioctlSetKeyIdx` | 1148 | 写 `pSecConfig->PairwiseKeyId` | 本文件内 |

#### 2.2.7 STA 信息/扫描

| 命令 | 处理函数 | 行 | 向下调用链 | 边界 |
|------|---------|----|-----------|------|
| `WIOCTL_GET_STAINFO` | `_ioctlGetStaInfo` | 1206 | `entry_get()` → **`rtmp.h`** 声明 → `getRate()` → **`cmm_info.c`** (开源) | 开源 |
| `WIOCTL_SCAN_REQ` | `_ioctlScanReq` | 1252 | `ApSiteSurvey_by_wdev()` → **`cmm_info.c`** (开源) | 开源→闭源(FW cmd) |
| `WIOCTL_SCAN_RESULTS` | `_ioctlScanResults` | 1285 | `get_scan_tab_by_wdev()` → **有源码**, `IS_AKM_*`, `HAS_VHT_CAPS_EXIST` → **`rtmp.h`** 宏 | 开源宏+有源码 |
| `WIOCTL_GET_WLAN_STATUS` | `_ioctlGetWlanStatus` | 1948 | 读 `wlanDrvStartDone` → **全局 IMPORT** | **闭源变量** |
| `WIOCTL_GET_CAPINFO` | `_ioctlGetCapInfo` | 1955 | 读 `pAd->ApCfg.MBSSID[].CapabilityInfo` | 本文件内 |

#### 2.2.8 AP 隔离/ACL

| 命令 | 处理函数 | 行 | 向下调用链 | 边界 |
|------|---------|----|-----------|------|
| `WIOCTL_SET_ISOLATE` | `_ioctlSetIsolate` | 1184 | 写 `IsolateInterStaTraffic`/`IsolateInterStaTrafficBTNBSSID` | **本文件内** |
| `WIOCTL_SET_ACLPOLICY` | `_ioctlSetAclPolicy` | 1720 | `ApUpdateAccessControlList()` → **`ap_cfg.c`** (开源) | 开源 |
| `WIOCTL_ADD_ACLMAC` | `_ioctlAddAclMac` | 1607 | `snprintf` + `iwpriv()` → **回环到 ioctl** | 回环 |
| `WIOCTL_DEL_ACLMAC` | `_ioctlDelAclMac` | 1631 | `snprintf` + `iwpriv()` | 回环 |
| `WIOCTL_SET_WME` | `_ioctlSetWme` | 1750 | 写 `bWmmCapable`/`CommonCfg.bWmm` | **本文件内** |
| `WIOCTL_SET_LANACCESS` | `_ioctlSetLanAccess` | 1591 | 写 `bLanAccessForbidden` | **本文件内** |

#### 2.2.9 WPS（条件编译 `#ifndef EXCLUDE_WPS`）

| 命令 | 处理函数 | 行 | 向下调用链 | 边界 |
|------|---------|----|-----------|------|
| `WIOCTL_SET_BCNIE` | `_ioctlSetBcnIe` | 1490 | `UpdateBeaconHandler()` → **`bcn.c`** (开源) | 开源→有源码 |
| `WIOCTL_SET_RSPIE` | `_ioctlSetRspIe` | 1524 | 写 `WscIEProbeResp` | **本文件内** |
| `WIOCTL_SHOW_PKT` | `_ioctlSendEvent` | 1553 | `wlStartWPSByPBC()` → **有源码** | **有源码** |
| `WIOCTL_SEND_EAP` | `_ioctlEapSend` | 1560 | `MacTableLookup()` → **`rtmp.h`** → `APEapPacketSend()` → **`ap_sec.c`**(开源) | 开源 |
| `WIOCTL_SET_WPS_IN_PROGRESS` | `_ioctlSetWpsInProgress` | 1576 | 写 `bWscInProgress` | **本文件内** |

#### 2.2.10 APCLI（条件编译 `#ifdef APCLI_SUPPORT`）

| 命令 | 处理函数 | 行 | 向下调用链 | 边界 |
|------|---------|----|-----------|------|
| `WIOCTL_GET_STATUS` | `_ioctlGetStatus` | 1439 | 读 `ApcliInfStat.Valid`、`PortSecured`、`cntl_machine.CurrState` | **本文件内** |

#### 2.2.11 其他/私有

| 命令 | 处理函数 | 行 | 向下调用链 | 边界 |
|------|---------|----|-----------|------|
| `WIOCTL_DEAUTH` | `_ioctlSendDeAuth` | 1790 | `MacTableLookup()` → `MlmeAllocateMemory()` → `MgtMacHeaderInit()` → `MakeOutgoingFrame()` → `MiniportMMRequest()` → `MlmeFreeMemory()` → `RtmpusecDelay()` → `MacTableDeleteEntry()` | **全部有源码**（仅 MacTableLookup 声明在 rtmp.h） |
| `WIOCTL_SET_MUMIMO` | `_ioctlSetMuMimo` | 1857 | 写 `pAd->CommonCfg.MUTxRxEnable` | **本文件内** |
| `WIOCTL_SET_SKU` | `_ioctlSetSKU` | 1864 | `SetSKUCtrl()` → **`cmm_info.c`** (开源) | 开源 |
| `WIOCTL_NEW_STA_NOTIFY_ENABLE` | `_ioctlSetVapNewStaNotify` | 1849 | 写 `newStaNotifyEnable` | **本文件内** |
| `WIOCTL_SET_TURBO_LED` | `_ioctlSetTurboLed` | 1404 | `gpioWrite(TLED_BIT, ...)` → **`gpio.h`** | 开源 |
| `WIOCTL_GET_MFG_STATUS` | `_ioctlGetMfgStatus` | 1413 | 读 `ATE_ON(pAd)` 条件编译 | 本文件内 |
| `WIOCTL_SET_SHORT_PREAMBLE` | `_ioctlSetShortPreamble` | 1776 | 写 `CommonCfg.TxPreamble` | **本文件内** |

#### 2.2.12 TP_FEATURE_STEER（条件编译）

| 命令 | 处理函数 | 行 | 向下调用链 | 边界 |
|------|---------|----|-----------|------|
| `WIOCTL_WSS_COMMON` | `_ioctlWssCommon` | 1879 | → `tps_enable()` / `tps_set_bs_params()` / `tps_set_tp_params()` / `tps_send_beacon_req()` / `tps_send_btm_req()` / `tps_send_nbr_resp()` | **全部有源码** |
| `WIOCTL_WSS_GET_STALIST` | `_ioctlWssGetStaList` | 1910 | `entry_get()` → 遍历 `MAC_TABLE_ENTRY` 填充 `tps_assoc_list` | 本文件内+有源码 |
| `WIOCTL_ADD_ACLMAC_STEER` | `_ioctlAddAclMacSteer` | 1657 | `iwpriv()` 回环 | 回环 |
| `WIOCTL_DEL_ACLMAC_STEER` | `_ioctlDelAclMacSteer` | 1678 | `iwpriv()` 回环 | 回环 |
| `WIOCTL_SHOW_ACL_STEER` | `_ioctlShowAclMacSteer` | 1699 | `iwpriv()` 回环 | 回环 |

---

### 2.3 外层 API 函数（供其他模块调用）

```
wlSetSSID()          → wlGetInfAdapter() → Set_AP_SSID_Proc()      [ap_cfg.c, 开源]
wlSetBssid()         → wlGetInfAdapter() → RT_CfgSetMacAddress()   [cmm_info.c, 开源]
                                          → APStop() + APStartUp() [ap.c, 开源]
wlSetApCliSSID()     → wlGetInfAdapter() → Set_ApCli_Ssid_Proc()   [ap_cfg.c, 开源]
wlSetApCliEnable()   → wlGetInfAdapter() → Set_ApCli_Enable_Proc() [ap_cfg.c, 开源]
wlSetApCliBSSID()    → wlGetInfAdapter() → Set_ApCli_Bssid_Proc()  [ap_cfg.c, 开源]
wlSetSSIDAdv()       → wlGetInfAdapter() → Set_HideSSID_Proc()     [ap_cfg.c, 开源]
```

---

## 三、条件编译分支全景

| #ifdef/#ifndef 守卫 | 行号范围 | 长度 | 影响内容 |
|---------------------|---------|------|---------|
| `MBSS_SUPPORT` | 125-148 | 23 行 | `wlGetInfAdapter()` 中 MBSSID 接口识别 |
| `APCLI_SUPPORT` | 149-171 | 22 行 | `wlGetInfAdapter()` 中 APCLI 接口识别 |
| `APCLI_SUPPORT` | 226-271 | 45 行 | `wlSetApCliSSID/Enable/BSSID` 三个 API |
| `TPWD_DEBUG` | 317-330 | 13 行 | `_ioctlShowDbgLvls` 两种实现（带/不带调试输出） |
| `APCLI_SUPPORT` | 338-351 | 13 行 | `_ioctlGetSsid` 中 APCLI 分支 |
| `APCLI_SUPPORT` | 379-402 | 23 行 | `_ioctlSetSsid` 中 APCLI 分支 |
| `APCLI_SUPPORT` | 409-458 | 49 行 | `_ioctlStopVap` 中 APCLI 分支 |
| `APCLI_SUPPORT` | 464-511 | 47 行 | `_ioctlStartVap` 中 APCLI 分支 |
| `CONFIG_AP_SUPPORT` + `IF_DEV_CONFIG_OPMODE_ON_AP` | 533-546 | 13 行 | `_ioctlGetChannel` AP 模式 |
| `CONFIG_AP_SUPPORT` | 556-591 | 35 行 | `_ioctlSetChannel` AP 模式 + MBSS 同步 |
| `WSC_V2_SUPPORT` | 599-601 | 3 行 | `_ioctlSetHideSsid` WPS V2 禁用 |
| `APCLI_SUPPORT` | 741-805 | 64 行 | `_setApcliAuth` 完整函数 |
| `APCLI_SUPPORT` | 817-822 | 6 行 | `_ioctlSetAuth` APCLI 分支 |
| `WSC_AP_SUPPORT` | 889-897 | 8 行 | `_ioctlSetKey` WSC PSK 清零/复制 |
| `APCLI_SUPPORT` | 899-911 | 12 行 | `_ioctlSetKey` APCLI 分支 |
| `MBSS_SUPPORT` | 956-966 | 10 行 | `_ioctlSetUMode` MBSS 同步 |
| `CONFIG_AP_SUPPORT` + `IF_DEV_CONFIG_OPMODE_ON_STA` | 1024-1038 | 14 行 | `_ioctlSetChanWidth` STA 频宽同步 |
| `DOT11N_DRAFT3` | 1046-1048 | 3 行 | `_ioctlSetChanWidth` 共存关闭 |
| `TLED_BIT` | 1056-1085 | 29 行 | `_ioctlSetTxPwr` TLED 跳过分支 |
| `CONFIG_STA_SUPPORT` + `IF_DEV_CONFIG_OPMODE_ON_STA` | 1074-1079 | 5 行 | `_ioctlSetTxPwr` STA 默认功率 |
| `APCLI_SUPPORT` | 1158-1163 | 5 行 | `_ioctlSetKeyIdx` APCLI 分支 |
| `APCLI_SUPPORT` | 1260-1265 | 5 行 | `_ioctlScanReq` APCLI 分支 |
| `APCLI_SUPPORT` | 1299-1304 | 5 行 | `_ioctlScanResults` APCLI 分支 |
| `APCLI_SUPPORT` | 1391-1392 | 1 行 | 空 `#ifdef` 块（可能残留） |
| `TLED_BIT` + `CONFIG_ATE` | 1417-1432 | 15 行 | `_ioctlGetMfgStatus` MFG 状态判断 |
| `APCLI_SUPPORT` | 1438-1486 | 48 行 | `_ioctlGetStatus` 完整函数 |
| `#ifndef EXCLUDE_WPS` | 1489-1589 | 100 行 | 5 个 WPS 相关 ioctl 处理函数 |
| `TP_FEATURE_STEER` | 1656-1718, 1878-1946, 2114-2130 | 116 行 | 智能漫游 steering 功能 |
| `MULTI_CLIENT_SUPPORT` | 1761-1763 | 3 行 | `_ioctlSetWme` Multi-Client 支持 |
| `CONFIG_AP_SUPPORT` | 1808-1840 | 32 行 | `_ioctlSendDeAuth` AP 模式 DeAuth 发送 |
| `APCLI_SUPPORT` | 2070-2074 | 5 行 | WIOCTL_GET_STATUS 命令 |
| `#ifndef EXCLUDE_WPS` | 2084-2100 | 16 行 | WPS 相关 WIOCTL 命令 |
| `TP_FEATURE_STEER` | 2114-2130 | 16 行 | Steering 相关 WIOCTL 命令 |

条件编译 **总分支数**: 33 个 | **累计守卫行数**: ~720 行（占文件 33%）

---

## 四、有源码详细分析

### 4.1 有源码层级

```
┌──────────────────────────────────────────────────────────────┐
│  OpenWrt Application / netifd / ubus / iw / iwpriv          │  ← 完全开源
├──────────────────────────────────────────────────────────────┤
│  WLAN API 层 (wlan_ioctl.c 外层函数)                         │  ← TP-LINK 开源
│  wlSetSSID / wlSetBssid / wlSetApCli*                       │
├──────────────────────────────────────────────────────────────┤
│  wlan_ioctl() 中央分发器                                     │  ← TP-LINK 开源
│  _ioctl* 处理函数群 (45 个)                                  │  ← 本文件内
├──────────────────────────────────────────────────────────────┤
│  MTK 开源驱动层                                              │  ← MediaTek GPL 源码
│  ap_cfg.c / ap.c / cmm_info.c / ap_sec.c / bcn.c            │
│  Set_AP_SSID_Proc / APStop / APStartUp / TxPowerDropCtrl    │
├╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌╌┤
│  ❖ 有源码 ❖                                              │  ← 预编译对象 / 二进制
├──────────────────────────────────────────────────────────────┤
│  HW 抽象层 (hw_ctrl/)                                       │  ← 闭源
│  HcUpdateBeacon / HcSetTxPwr / HcGetBandByWdev              │
│  wlan_operate_get_prim_ch / wlan_config_set_*                │
├──────────────────────────────────────────────────────────────┤
│  802.11 帧处理 (硬件路径)                                     │  ← 闭源
│  MiniportMMRequest / MlmeAllocateMemory / MakeOutgoingFrame │
│  MgtMacHeaderInit / MlmeFreeMemory / MacTableDeleteEntry    │
├──────────────────────────────────────────────────────────────┤
│  FW 通信 / DMA / PCIe 寄存器                                 │  ← 闭源 (含 FW blob)
│  os_wlanStart (FW 下载部分) / ApSiteSurvey (FW 扫描部分)    │
├──────────────────────────────────────────────────────────────┤
│  Wi-Fi 7 芯片物理层 (MT7992/MT7990/MT7976/MT7977)           │  ← 硬件/闭源 FW
└──────────────────────────────────────────────────────────────┘
```

### 4.2 已确认的开源文件

| 文件 | 路径 | 包含的关键函数 |
|------|------|--------------|
| `ap_cfg.c` | `ap/ap_cfg.c` | `Set_AP_SSID_Proc`, `Set_ApCli_*_Proc`, `APUpdateAccessControlList` |
| `ap.c` | `ap/ap.c` | `APStop`(1842行), `APStartUp` |
| `cmm_info.c` | `common/cmm_info.c` | `TxPowerDropCtrl`(21054行), `RT_CfgSetMbssWirelessMode`, `RT_CfgSetCountryNum`, `RTMPSetCountryCode`, `cfgmode_2_wmode`, `getRate` |
| `ap_sec.c` | `ap/ap_sec.c` | `APEapPacketSend` |
| `bcn.c` | `common/bcn.c` | `UpdateBeaconHandler` |
| `ap_mbss.c` | `ap/ap_mbss.c` | `MbssKickOutStas` |
| `ap_mlme.c` | `ap/ap_mlme.c` | 802.11 MLME 状态机 |
| `os/linux/` | `os/linux/` | Linux OS 抽象层 |

### 4.3 有源码函数/符号列表（完整）

| 函数/符号 | 所在接口头 | 使用位置 | 用途 |
|-----------|-----------|---------|------|
| `wlan_operate_get_prim_ch()` | `wlan_if.h` | `_ioctlGetChannel:548` | 获取主信道 |
| `wlan_config_set_rts_len_thld()` | `wlan_if.h` | `_ioctlSetRTS:649` | 设置 RTS 阈值 |
| `wlan_config_set_frag_thld()` | `wlan_if.h` | `_ioctlSetFrag:673` | 设置分片阈值 |
| `wlan_config_set_ht_bw()` | `wlan_if.h` | `_ioctlSetChanWidth:1020` | 设置 HT 带宽 |
| `wlan_config_set_ht_bw_all()` | `wlan_if.h` | `_ioctlSetChanWidth:1034` | 设置所有 wdev HT 带宽 |
| `wlan_config_set_vht_bw_all()` | `wlan_if.h` | `_ioctlSetChanWidth:1043` | 设置 VHT 带宽 |
| `wlan_config_set_vht_sgi()` | `wlan_if.h` | `_ioctlSetShortGI:1137` | 设置 Short GI |
| `SetWdevAuthMode()` | `sec.h` | `_setMbssAuth:733` | 设置认证模式 |
| `SetWdevEncrypMode()` | `sec.h` | `_setApcliAuth:799` | 设置加密模式 |
| `get_scan_tab_by_wdev()` | `wlan_if.h` | `_ioctlScanResults:1323` | 获取扫描结果表 |
| `scan_in_run_state()` | `wlan_if.h` | `_ioctlScanResults:1318` | 检测扫描进行中 |
| `MiniportMMRequest()` | `rtmp.h` | `_ioctlSendDeAuth:1835` | 发送管理帧（硬件） |
| `MlmeAllocateMemory()` | `rtmp.h` | `_ioctlSendDeAuth:1815` | 分配 MLME 内存 |
| `MlmeFreeMemory()` | `rtmp.h` | `_ioctlSendDeAuth:1836` | 释放 MLME 内存 |
| `MgtMacHeaderInit()` | `rtmp.h` | `_ioctlSendDeAuth:1826` | 初始化管理帧头 |
| `MakeOutgoingFrame()` | `rtmp.h` | `_ioctlSendDeAuth:1830` | 构建外出帧 |
| `RtmpusecDelay()` | `rtmp.h` | `_ioctlSendDeAuth:1837` | 微秒级延迟 |
| `MacTableDeleteEntry()` | `rtmp.h` | `_ioctlSendDeAuth:1844` | 删除 MAC 表条目 |
| `HcGetBandByWdev()` | `hdev_ctrl.h` | `_ioctlSetChanWidth:1027` | 获取 wdev 所属频段 |
| `HcIsRadioAcq()` | `hdev_ctrl.h` | `_ioctlSetChanWidth:1031` | 检查射频是否 acquired |
| `hc_get_hw_band_idx()` | `hdev_ctrl.h` | `_ioctlSetTxPwr:1054` | 获取硬件频段索引 |
| `tps_enable()` | `wlan_if.h` | `_ioctlWssCommon:1887` | 智能漫游使能 |
| `tps_set_bs_params()` | `wlan_if.h` | `_ioctlWssCommon:1890` | 设置 BS 参数 |
| `tps_set_tp_params()` | `wlan_if.h` | `_ioctlWssCommon:1893` | 设置 TP 参数 |
| `tps_send_beacon_req()` | `wlan_if.h` | `_ioctlWssCommon:1896` | 发送 Beacon Request |
| `tps_send_btm_req()` | `wlan_if.h` | `_ioctlWssCommon:1899` | 发送 BTM Request |
| `tps_send_nbr_resp()` | `wlan_if.h` | `_ioctlWssCommon:1902` | 发送 Neighbor Report |
| `wlStartWPSByPBC()` | `wlan_if.h` | `_ioctlSendEvent:1555` | WPS PBC 触发 |
| `wlanDrvStartDone` (IMPORT) | — | `_ioctlStartVap:471`, `_ioctlScanReq:1273`, `_ioctlGetWlanStatus:1950` | 驱动初始化完成标志 |

### 4.4 预编译对象来源

SDK 分发中包含的预编译对象压缩包（位于 `dl/` 目录）：

| 压缩包 | 内容说明 |
|--------|---------|
| `mt798x-7.6.6.1-src.tar.xz` | mt798x 系列 7.6.6.1 SDK 源码（含开源部分+有源码对象） |
| `mt7981_20220425-4c770b-obj.tar.xz` | MT7981 预编译对象 |
| `mt7981-7.6.7.0-20221209-b9c02f-obj.tar.xz` | MT7981 7.6.7.0 预编译对象 |
| `mt7986-7.6.7.0-20221209-b9c02f-obj.tar.xz` | MT7986 7.6.7.0 预编译对象 |

这些 `-obj` 包是 MediaTek 分发的闭源二进制对象，构建时解压到源码树中链接进 `mt_wifi.ko`。

---

## 五、汇总表

| 维度 | 统计 |
|------|------|
| 文件总行数 | 2143 |
| 主分发函数 | `wlan_ioctl()` 1 个 |
| `_ioctl*` 处理函数数量 | 45 个 |
| 外层 API 函数 | 6 个 (`wlSetSSID`, `wlSetBssid`, `wlSetApCli*`, `wlSetSSIDAdv`) |
| 辅助/条件编译函数 | 6 个 (`wlGetInfAdapter`, 回调转发等) |
| 条件编译守卫 | **33 个** `#ifdef/#ifndef/#endif` 块 |
| 累计条件守卫行数 | ~720 行（33%） |
| 涉及的条件宏种类 | 16 种 (`APCLI_SUPPORT`, `MBSS_SUPPORT`, `WSC_V2_SUPPORT`, `TP_FEATURE_STEER`, `#ifndef EXCLUDE_WPS`, `TLED_BIT`, `CONFIG_ATE`, `DOT11N_DRAFT3`, `MULTI_CLIENT_SUPPORT`, `CONFIG_AP_SUPPORT`, `CONFIG_STA_SUPPORT`, `TPWD_DEBUG`, `WSC_AP_SUPPORT`, `MAC_REPEATER_SUPPORT`, `HWIFI_SUPPORT`) |

### 按层统计调用分布

| 层级 | 实现位置 | 调用数 | 占比 |
|------|---------|--------|------|
| **本文件内**（TP-LINK 开源） | `wlan_ioctl.c` | ~25 个 | 30% |
| **MTK SDK 开源** | `ap/*.c`, `common/*.c` | ~15 个 | 18% |
| **有源码接口**（`wlan_if.h` / `sec.h` / `hdev_ctrl.h` 声明） | 预编译对象 | ~25 个 | 30% |
| **宏/内联**（`NdisMoveMemory` / `IS_APVAP_UNIT` / `VALID_MBSS` 等） | `rtmp_comm.h` / `rtmp_def.h` | ~18 个 | 22% |

### 关键闭源穿透点（Top 5）

1. **`_ioctlSendDeAuth`** (1790-1847) — 57 行，调用 7 个有源码函数：`MacTableLookup`→`MlmeAllocateMemory`→`MgtMacHeaderInit`→`MakeOutgoingFrame`→`MiniportMMRequest`→`MlmeFreeMemory`→`RtmpusecDelay`→`MacTableDeleteEntry`
2. **`_ioctlSetChanWidth`** (986-1050) — 64 行，调用 4 个有源码函数：`wlan_config_set_ht_bw`, `wlan_config_set_vht_bw_all`, `HcGetBandByWdev`, `HcIsRadioAcq`
3. **`_ioctlWssCommon`** (1879-1908) — 29 行，6 个 steering 函数全部闭源
4. **`_ioctlScanResults`** (1285-1389) — 104 行，`get_scan_tab_by_wdev`, `scan_in_run_state` 闭源
5. **`_ioctlSetAuth`** (807-824) → `SetWdevAuthMode` / `SetWdevEncrypMode` 闭源

---

## 六、构建设置

- **构建产物**: `mt_wifi.ko`（约 2-4 MB，含有源码对象链接）
- **构建系统**: OpenWrt kernel package + Linux kernel module Makefile (`src/mt_wifi_ap/Makefile`)
- **模块子目录**: `obj_ap`(AP 逻辑), `obj_common`(通用), `obj_chip`(芯片), `obj_hw_ctrl`(硬件控制→含有源码), `obj_os`(OS 适配), `obj_protocol`(协议栈)
- **预编译注入**: SDK `-obj.tar.xz` 文件解压覆盖部分 `.o` 文件
- **本文件编译方式**: `wlanif/wlan_ioctl.c` → `wlanif/wlan_ioctl.o` → 链接到 `mt_wifi.ko`

---

## 七、遗留 / 需要后续关注的条目

1. `#ifdef APCLI_SUPPORT` / `#endif` 在 1391-1392 行是空的，可能是有残留未删除的代码段
2. `_ioctlResetDev` (1395) 注释标注 "no context calls this routine, remove it?"
3. 函数 `bridgePortRemove` 和 `bridgePortAdd` 在第 454 和 508 行被前向声明（非标准做法）
4. `wlanDrvStartDone` (405 行 IMPORT) — 这个闭源变量的初始化时机和状态管理需要追踪
5. 文件作者是 TP-LINK（非 MediaTek 原生），表明 TP-LINK 在 SDK 之上增加了管理面抽象层

---

*追溯完成时间: 2026-07-11T15:37:49+00:00*
*读取方式: 逐行 Read × 6 次 (每 300 行报告一次进度)*
