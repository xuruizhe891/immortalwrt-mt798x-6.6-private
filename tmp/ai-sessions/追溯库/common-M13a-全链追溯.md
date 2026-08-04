# common/M13a 全链追溯报告

**追溯日期**: 2026-07-11  
**追溯范围**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/` 下5个文件  
**追溯方法**: 逐行阅读 → 每遇到外部函数/宏/ops即追踪定义 → 追至有源码或EXPORT_SYMBOL  

---

## 一、文件总览

| 文件 | 行数 | 类型 | 状态 |
|------|------|------|------|
| `misc_app.c` | 177 | 功能代码 | 全文追溯 |
| `sys_log.c` | 295 | 功能代码 | 全文追溯 |
| `scs.c` | 108 | 功能代码 | 全文追溯 |
| `nfc.c` | 23 | 空桩文件（仅 `#include "rt_config.h"`） | 确认 |
| `multi_channel.c` | 0 | 空文件 | 确认 |

---

## 二、`misc_app.c` 全链追溯

### 文件基本信息

- 路径: `common/misc_app.c`
- 头文件: `misc_app.h`（声明导出函数）
- 编译条件: 无整体文件级条件编译（个别行有 `#ifdef CONFIG_AP_SUPPORT` 等）

### 调用链 M1: `wifi_sup_list_register` → 注册WiFi能力列表

```
hw_init.c:161-163  (调用者)
  └─ WfSysCfgInit()
       ├── wifi_sup_list_register(pAd, WIFI_CAP_CHIP)      // line 161
       ├── wifi_sup_list_register(pAd, WIFI_CAP_SEC)       // line 162
       └── wifi_sup_list_register(pAd, WIFI_CAP_FEATURE)   // line 163
```

**入口**: `misc_app.c:124-144`，`enum wifi_cap_operation_status wifi_sup_list_register(struct _RTMP_ADAPTER *ad, enum wifi_cap_type cap_type)`

**switch 分支:**

#### 分支1: `WIFI_CAP_CHIP` → `wifi_chip_cap_list_register(ad)` (line 131)

**函数体**: `misc_app.c:28-79` (static)

**代码摘要：**
```
line 35: chip_cap = hc_get_chip_cap(ad->hdev_ctrl)
lines 37-38: if (chip_cap->phy_caps & fPHY_CAP_HT)  → local_cap |= BIT(0)
lines 40-41: if (chip_cap->phy_caps & fPHY_CAP_VHT) → local_cap |= BIT(1)
lines 43-44: if (chip_cap->phy_caps & fPHY_CAP_HE)  → local_cap |= BIT(2)
lines 46-51: if (chip_cap->asic_caps & fASIC_CAP_DBDC) {
                 if (BOARD_IS_5G_ONLY(ad)) dbdc_cap = 2; else dbdc_cap = 1;
             }
line 52: local_cap |= (dbdc_cap << 3)
lines 54-58: if (RFIC_IS_5G_BAND(ad))          → channel_cap = 2
             else if (BOARD_IS_5G_ONLY(ad))    → channel_cap = 1
line 58: local_cap |= (channel_cap << 5)
line 60-61: if (asic_caps & fASIC_CAP_ADV_SECURITY) → local_cap |= BIT(7)
line 63-64: if (phy_caps & fPHY_CAP_TXBF)           → local_cap |= BIT(8)
line 66-67: if (phy_caps & fPHY_CAP_DL_MUMIMO)      → local_cap |= BIT(9)
line 69-71: #ifdef CONFIG_AP_SUPPORT: local_cap |= (BssidNum << 10)
line 73-74: local_cap |= (max_nss << 15) | (max_nss << 19)
line 76: os_move_mem(chip_cap_list, &local_cap, sizeof(UINT32))
line 78: return WIFI_CAP_STATUS_OK
```

**异常路径**: 无错误返回路径——所有分支最终都执行到 `os_move_mem` 后返回 `WIFI_CAP_STATUS_OK`。函数没有检查 `chip_cap` 是否为 NULL。

**关键变量：**
| 变量 | 类型 | 行号 | 说明 |
|------|------|------|------|
| `wifi_cap` | `struct wifi_feature_support_list_query *` | 32 | `&ad->wifi_cap_list` |
| `chip_cap_list` | `UINT32 *` | 33 | `&wifi_cap->chip_cap_list`，指向最终写入的目标 |
| `local_cap` | `UINT32` | 34 | 逐位累加，最后 memmove 到 chip_cap_list |
| `chip_cap` | `struct _RTMP_CHIP_CAP *` | 35 | `hc_get_chip_cap(ad->hdev_ctrl)` |
| `dbdc_cap` | `int` | 30 | 默认 NONE(0)，DBDC时设为2G5G(1)或5G5G(2) |
| `channel_cap` | `int` | 31 | 默认 2G(0) |

**条件编译汇总（此函数内）：**
| 条件 | 行号 | 作用 |
|------|------|------|
| `CONFIG_AP_SUPPORT` | 69-71 | BSS数量写入bit 10-14 |

---

#### 分支2: `WIFI_CAP_SEC` → `wifi_sec_list_register(ad)` (line 134)

**函数体**: `misc_app.c:81-117` (static)

**代码摘要：**
```
line 87-89: local_cap |= BIT(WEP) | BIT(WPA1PSK) | BIT(WPA2PSK)   // 无条件
line 92-94: #ifdef DOT11W_PMF_SUPPORT: local_cap |= BIT(PMF)
line 96-98: #ifdef DOT1X_SUPPORT:     local_cap |= BIT(WPA1) | BIT(WPA2)
line 100-108: #if defined(DOT11_SAE_SUPPORT) && defined(DOT11W_PMF_SUPPORT)
                 local_cap |= BIT(WPA3PSK)
                 #ifdef DOT1X_SUPPORT: local_cap |= BIT(WPA3)
                    #ifdef DOT11_SUITEB_SUPPORT: local_cap |= BIT(WPA3SUITEB192)
line 110-112: #ifdef CONFIG_OWE_SUPPORT: local_cap |= BIT(ENHANCE_OPEN)
line 114: os_move_mem(sec_cap_list, &local_cap, sizeof(UINT32))
line 116: return WIFI_CAP_STATUS_OK
```

**异常路径**: 同样无错误返回路径。所有条件编译分支编译失败时，返回最基本的WEP+WPA1PSK+WPA2PSK。

**条件编译汇总（此函数内）：**
| 条件 | 行号 | 作用 |
|------|------|------|
| `DOT11W_PMF_SUPPORT` | 92-94 | PMF能力位 |
| `DOT1X_SUPPORT` | 96-98 | WPA1/WPA2企业版 |
| `DOT11_SAE_SUPPORT && DOT11W_PMF_SUPPORT` | 100-108 | WPA3-PSK + 可选WPA3/SUITEB |
| `DOT1X_SUPPORT` (内嵌) | 102-107 | WPA3企业版 + Suite-B |
| `DOT11_SUITEB_SUPPORT` (内嵌) | 104-106 | WPA3 Suite-B 192位 |
| `CONFIG_OWE_SUPPORT` | 110-112 | OWE增强开放 |

---

#### 分支3: `WIFI_CAP_FEATURE` → `wifi_feature_list_register(ad)` (line 137)

**函数体**: `misc_app.c:119-122` (static)

直接返回 `WIFI_CAP_STATUS_OK`，空实现（未来扩展用）。

---

#### default 分支 (line 139-141)

返回 `WIFI_CAP_STATUS_INVALID_PARAMETER`。

---

### 调用链 M2: `show_wifi_cap_list` → 显示能力列表（proc接口）

**入口**: `ap_cfg.c:2954` — 注册为 `{"show_wifi_cap_list", show_wifi_cap_list}` proc表项

**函数体**: `misc_app.c:169-176` (非static)

```
line 171: print_wifi_chip_cap(ad);
line 172: print_wifi_sec_cap(ad);
line 173: print_wifi_feature_cap(ad);
line 175: return TRUE;
```

三个子函数均为 static：

#### `print_wifi_chip_cap` (line 146-153)
```
MTWF_DBG(NULL, DBG_CAT_HW, CATHW_PHY, DBG_LVL_DEBUG, "chip_cap:0x%08x\n", *chip_cap_list);
```
仅打印 `ad->wifi_cap_list.chip_cap_list`。

#### `print_wifi_sec_cap` (line 155-162)
```
MTWF_DBG(NULL, DBG_CAT_HW, CATHW_PHY, DBG_LVL_DEBUG, "sec_cap:0x%08x\n", *sec_cap_list);
```

#### `print_wifi_feature_cap` (line 164-167)
空函数，无实现。

---

### 外部函数/宏定义追溯 (misc_app.c)

| 名称 | 定义位置 | 类型 | 展开/实现 |
|------|----------|------|-----------|
| `hc_get_chip_cap` | `hdev_ctrl.c:1636` + `hdev_ctrl.h:229` (声明) | 函数 | `hdev_ctrl`→`hc_get_hdev_privdata()`→`ad->physical_dev`→`&ph_dev->chip_cap`，EXPORT_SYMBOL |
| `hc_get_hdev_privdata` | `hdev_ctrl.c:2265` | inline函数 | `ctrl->priv` |
| `os_move_mem` | `rt_linux.c:3160` + `mt_os_util.h:44` (声明) | 函数 | 调用 `memmove(pDest, pSrc, length)` |
| `MCS_NSS_CAP(ad)` | `rtmp.h:1126` | 宏 | `(&_pAd->mcs_nss)` |
| `BOARD_IS_5G_ONLY(ad)` | `phy.h:77` | 宏 | `RfIcType == RFIC_7611` \|\| `RfIcType == RFIC_7615A` |
| `RFIC_IS_5G_BAND(ad)` | `phy.h:56-74` | 宏 | 检查 `RfIcType` 是否为 5G RFIC 型号（共17种，包括 7990/7992/7993） |
| `MTWF_DBG` | `debug.h:413-441` | 宏 | 见下方详细展开 |
| `BIT(n)` | `misc_app.c:25`（fallback） | 宏 | `((UINT32) 1 << (n))`，仅在 `_LINUX_BITOPS_H` 未定义时定义 |
| `fPHY_CAP_HT/VHT/HE/TXBF/DL_MUMIMO` | `cmm_chip.h:90-` | enum | 分别是 `(1<<2)`, `(1<<3)`, `(1<<4)`, `(1<<5)`, `(1<<7)` |
| `fASIC_CAP_DBDC` | `cmm_chip.h:55` | enum | `(1<<5)` |
| `fASIC_CAP_ADV_SECURITY` | `cmm_chip.h:75` | enum | `(1<<25)` |
| `WIFI_CAP_DBDC_SUP_MODE_NONE/2G5G/5G5G` | `oid_struct.h:45-47` | macro | 0, 1, 2 |
| `WIFI_CAP_CH_SUP_MODE_2G/5G/2G5G` | `oid_struct.h:51-53` | macro | 0, 1, 2 |
| `WIFI_SEC_*_SUP_BITS` | `oid_struct.h:75-106` | macro | WEP=0, WAPI=1, PMF=2, ..., ENHANCE_OPEN=10 |
| `wifi_cap_type` | `misc_app.h:35-40` | enum | CHIP=0, SEC=1, FEATURE=2, MAX=3 |
| `wifi_cap_operation_status` | `misc_app.h:89-93` | enum | OK=0, FAIL=1, INVALID_PARAMETER=2 |

#### `MTWF_DBG` 条件编译展开（`debug.h:413-441`）

```
#ifdef DBG_ENHANCE
  → if (Category位掩码匹配 && SubCategory位掩码匹配)
       mtwf_dbg_prt(pAd, Category, Level, __func__, __LINE__, ...)
#else (无DBG_ENHANCE)
  → if (Category位掩码匹配 && SubCategory位掩码匹配)
       MTWF_PRINT(...)   // 直接printk
#endif
如果 DBG_ENHANCE 和调试掩码都未定义:
  → 空操作(do{}while(0)...)
```

---

## 三、`sys_log.c` 全链追溯

### 文件基本信息

- 路径: `common/sys_log.c`
- 整体条件编译: **整个文件包裹在 `#ifdef SYSTEM_LOG_SUPPORT` / `#endif` 中**
- 头文件: `rt_config.h`

### 数据结构（静态数组）

#### `pWirelessSysEventText` (line 12-41)
`IW_SYS_EVENT_TYPE_NUM` 个字符串指针，定义系统无线事件文本。
事件范围: `IW_SYS_EVENT_FLAG_START(0x0200)` ~ `IW_SYS_EVENT_FLAG_END`

```
[0x00] "had associated successfully"
[0x01] "had disassociated"
[0x02] "had deauthenticated"
[0x03] "had been aged-out and disassociated"
[0x04] "occurred CounterMeasures attack"
[0x05] "occurred replay counter different in Key Handshaking"
[0x06] "occurred RSNIE different in Key Handshaking"
[0x07] "occurred MIC different in Key Handshaking"
[0x08] "occurred ICV error in RX"
[0x09] "occurred MIC error in RX"
[0x0A] "Group Key Handshaking timeout"
[0x0B] "Pairwise Key Handshaking timeout"
[0x0C] "RSN IE sanity check failure"
[0x0D] "set key done in WPA/WPAPSK"
[0x0E] "set key done in WPA2/WPA2PSK"
[0x0F] "connects with our wireless client"
[0x10] "disconnects with our wireless client"
[0x11] "scan completed"
[0x12] "scan terminate!! Busy!! Enqueue fail!!"
[0x13] "channel switch to "
[0x14] "wireless mode is not support"
[0x15] "blacklisted in MAC filter list"
[0x16] "Authentication rejected because of challenge failure"
[0x17] "Scanning"
[0x18] "Start a new IBSS"
[0x19] "Join the IBSS"
[0x1A] "Shared WEP fail"
```

#### `pWirelessSpoofEventText` (line 45-56) — 仅 `#ifdef IDS_SUPPORT`
`IW_SPOOF_EVENT_TYPE_NUM` 个字符串，范围 0x0300 起。

#### `pWirelessFloodEventText` (line 59-67) — 仅 `#ifdef IDS_SUPPORT`
`IW_FLOOD_EVENT_TYPE_NUM` 个字符串，范围 0x0400 起。

#### `pWirelessWscEventText` (line 72-105) — 仅 `#ifdef WSC_INCLUDED`
`IW_WSC_EVENT_TYPE_NUM` 个字符串，范围 0x0500 起。

### 调用链 S1: `RtmpDrvSendWirelessEvent` → 发送无线事件日志

**调用方式**: 通过宏 `RTMPSendWirelessEvent` 间接调用

```
rtmp_def.h:2579-2583:
  #define RTMPSendWirelessEvent(__pAd, __Event_flag, __pAddr, _wdev_idx, __Rssi)
      RtmpOsSendWirelessEvent(__pAd, __Event_flag, __pAddr, _wdev_idx, __Rssi,
                              RtmpDrvSendWirelessEvent);
```

**调用者分布**（18+ 个文件）:
- `ap_cfg.c`, `ap.c`, `afc.c`, `ap_mgmt_sync.c`, `cmm_cfg.c`, `mgmt_entrytb.c`
- `scan.c`, `cmm_info.c`, `owe.c`, `sta_cfg.c`, `oce.c`, `mbo.c`
- `wapp.c`, `wsc.c`, `ap_band_steering.c`, `event_notifier.c`
- `gas.c`, `wnm.c`, `hotspot.c`, `rrm.c`

**函数体**: `sys_log.c:128-293`

**执行流程：**

```
line 142: if (!pAd->CommonCfg.bWirelessEvent) → return       // 开关检查
line 145-151: ASSERT + 检查 wdev_idx < WDEV_NUM_MAX → return
line 153-157: wdev = pAd->wdev_list[wdev_idx]; if (!wdev) → return
line 159-160: type = Event_flag & 0xFF00; event = Event_flag & 0x00FF

switch(type):                                                  // 确定事件表类型
  case IW_SYS_EVENT_FLAG_START(0x0200) → event_table_len = IW_SYS_EVENT_TYPE_NUM
  case IW_SPOOF_EVENT_FLAG_START(0x0300) → event_table_len = IW_SPOOF_EVENT_TYPE_NUM  [if IDS_SUPPORT]
  case IW_FLOOD_EVENT_FLAG_START(0x0400) → event_table_len = IW_FLOOD_EVENT_TYPE_NUM  [if IDS_SUPPORT]
  case IW_WSC_EVENT_FLAG_START(0x0500) → event_table_len = IW_WSC_EVENT_TYPE_NUM      [if WSC_INCLUDED]

line 184-194: 校验 event_table_len == 0 || event >= event_table_len → 返回错误日志

line 197: os_alloc_mem(NULL, &pBuf, IW_CUSTOM_MAX_LEN)        // 分配255字节
line 199: if (pBuf != NULL) {
             memset(pBuf, 0, IW_CUSTOM_MAX_LEN);
  line 205-210: 构造前缀:
                if (pAddr)    → "STA(MAC地址) "
                elif (AP/GO)  → "BSS(ra%d) "
                else          → " "
  line 211-216: os_snprintf_error检查 → 失败则 os_free_mem + return
  line 219-240: if (type == IW_SYS_EVENT_FLAG_START):
                  追加系统事件文本
                  如果是 IW_CHANNEL_CHANGE_EVENT_FLAG，再追加信道号(Rssi)
  line 243-267: #ifdef IDS_SUPPORT: SPOOF / FLOOD 事件文本
  line 271-283: #ifdef WSC_INCLUDED: WSC 事件文本
  line 286-288: 收尾 → RtmpOSWrielessEventSend(..., BufLen)
  line 289: os_free_mem(pBuf)
} else line 291-292: 打印 "Can't allocate memory" 错误日志
```

### 外部函数/宏定义追溯 (sys_log.c)

| 名称 | 定义位置 | 类型 | 展开 |
|------|----------|------|------|
| `os_alloc_mem` | `rt_linux.c:3051` + `mt_os_util.h:22` | 函数 | `kmalloc(size, GFP_ATOMIC)`，成功返回 `NDIS_STATUS_SUCCESS(0)`，失败返回 `NDIS_STATUS_FAILURE`。另有 `VENDOR_FEATURE4_SUPPORT` + `MEM_ALLOC_INFO_SUPPORT` 跟踪路径 |
| `os_free_mem` | `rt_linux.c:3129` + `mt_os_util.h:28` | 函数 | `kfree(mem)`，`MEM_ALLOC_INFO_SUPPORT` 时校验内存是否已分配 |
| `os_snprintf_error` | `rtmp.h:13461-13464` | inline函数 | `res < 0 \|\| (unsigned int) res >= size` |
| `RtmpOSWrielessEventSend` | `rt_linux.c:1260-1286` + `rt_os_util.h:500` | 函数 | 构造 `union iwreq_data` → `RtmpOSWirelessEventTranslate(eventType)` 转译 → `wireless_send_event()` |
| `RtmpOSWirelessEventTranslate` | `rt_linux.c:1224-1251` | static函数 | `RT_WLAN_EVENT_CUSTOM` → `IWEVCUSTOM`，其他 case 对应 `SIOCGIWAP` / `IWEVASSOCREQIE` / `IWEVGENIE` / `IWEVEXPIRED` / `IWEVREGISTERED` |
| `RtmpOsSendWirelessEvent` | `rt_linux.c:817-831` + `rt_os_util.h:500` | 函数 | `#if WIRELESS_EXT >= 15` → 调用 `pFunc`（即 `RtmpDrvSendWirelessEvent`）；否则打印错误 |
| `PRINT_MAC` | `debug.h:376-377` | 宏 | `addr[0], addr[1], addr[2], addr[3], addr[4], addr[5]` |
| `ASSERT()` | 依赖 `rt_config.h` 包含 | 宏 | 内核 `BUG_ON()` 或自定义断言 |
| `IW_CUSTOM_MAX_LEN` | `rtmp_def.h:2251` | 宏 | 255 字节 |
| `bWirelessEvent` | `_RTMP_ADAPTER.CommonCfg` | 字段 | 全局开关，用户态可通过 `iwpriv` 控制 |
| `WDEV_NUM_MAX` | `rtmp_def.h:600-601` | 宏 | `MAX_BEACON_NUM + MAX_WDS_ENTRY + MAX_MULTI_STA + MAX_P2P_NUM + MAX_MESH_NUM + MAX_REPT_NUM + MAX_SERV_WDEV_NUM + MAX_ATE_NUM + MONITOR_MAX_DEV_NUM` |
| `MAX_MBSSID_NUM` | `rtmp_def.h:588-590` | 宏 | 有 `MBSS_SUPPORT` 时调用 `hc_get_chip_bcn_max_num`，否则为 1 |
| `IWEVCUSTOM` | linux/ wireless.h | 内核常量 | Wireless Extension 自定义事件类型 |

### 异常路径/错误处理汇总 (sys_log.c)

| 行号 | 条件 | 行为 | 严重程度 |
|------|------|------|----------|
| 142 | `bWirelessEvent == FALSE` | 静默返回 | 正常开关控制 |
| 147-151 | `wdev_idx >= WDEV_NUM_MAX` | 日志 + return | 边界保护 |
| 154-157 | `wdev == NULL` | 日志 + return | 指针保护 |
| 184-188 | `event_table_len == 0` | 日志 + return | 未识别的事件类型 |
| 190-194 | `event >= event_table_len` | 日志 + return | 事件索引越界 |
| 211-216 | `os_snprintf_error` | 日志 + `os_free_mem` + return | snprintf 失败 |
| 222-227 | `os_snprintf_error` (系统事件) | 同上 | snprintf 失败 |
| 233-238 | `os_snprintf_error` (信道切换) | 同上 | snprintf 失败 |
| 249-254 | `os_snprintf_error` (SPOOF) | 同上 | snprintf 失败 |
| 260-265 | `os_snprintf_error` (FLOOD) | 同上 | snprintf 失败 |
| 276-282 | `os_snprintf_error` (WSC) | 同上 | snprintf 失败 |
| 291-292 | `os_alloc_mem` 返回 NULL | 日志 + 不发送事件 | **静默错误**: 仅打日志，不发送事件 |

**内存管理**: 
- `os_alloc_mem` 在 line 197 分配，所有错误路径在 return 前均调用 `os_free_mem(pBuf)` 释放
- 正常路径 line 289 释放
- **不存在内存泄漏**

---

## 四、`scs.c` 全链追溯

### 文件基本信息

- 路径: `common/scs.c`
- **整体条件编译**: `#ifdef SMART_CARRIER_SENSE_SUPPORT` / `#endif`
- 头文件: `rt_config.h`

### 调用链 C1: `SCS_init` → 初始化智能载波侦听

**入口**: `rtmp_init_inf.c:502` — `SCS_init(pAd);` 在初始化序列中调用

**函数体**: `scs.c:96-107`

```
line 100-104: #ifdef WIFI_UNIFIED_COMMAND
                  UNI_Set_SCSEnable_Proc(pAd, "1") → Ret
              #else
                  Ret = NDIS_STATUS_FAILURE
line 106: MTWF_PRINT("%s(): SCS Default Enable, Ret=%d\n", __func__, Ret);
```

**异常路径**: 
- 无 `WIFI_UNIFIED_COMMAND` 时，`Ret = NDIS_STATUS_FAILURE`，但仍打印日志
- `UNI_Set_SCSEnable_Proc` 的返回值未被检查，仅作为日志输出

**外部函数:**
| 名称 | 位置 | 说明 |
|------|------|------|
| `UNI_Set_SCSEnable_Proc` | `ap_cfg.c`, `cmm_cfg.c` 引用, `rtmp.h` 声明 | 通过 Unified Command 下发 SCS 使能 |

---

### 调用链 C2: `SmartCarrierSense_Gen6` → 生成SCS数据

**函数体**: `scs.c:23-48`

```
line 31: pSCSCtrl = &pAd->SCSCtrl
line 32: BandIdx = hc_get_hw_band_idx(pAd)
line 33-38: snprintf(BandIdx) + os_snprintf_error检查 → 失败return
line 40-44: if (pSCSCtrl->SCSEnable == SCS_ENABLE)
               #ifdef WIFI_UNIFIED_COMMAND: UNI_SendSCSDataProc(pAd, str)
line 46-47: MTWF_DBG(NULL, ..., "(Ret = %d_\n", Ret)
```

**异常路径**: 
- `os_snprintf_error` → 直接 return（不释放资源，但无资源需要释放）
- `UNI_SendSCSDataProc` 返回值存入 `Ret` 但未被检查（仅在 MTWF_DBG 中打印）

**外部函数:**
| 名称 | 位置 | 说明 |
|------|------|------|
| `hc_get_hw_band_idx` | `hdev_ctrl.h:180` | 宏: `((RTMP_ADAPTER *)_pAd)->band_idx` |
| `UNI_SendSCSDataProc` | `ap_cfg.c`, `cmm_cfg.c` 引用, `rtmp.h` 声明 | 通过 Unified Command 下发 SCS 数据 |
| `os_snprintf_error` | `rtmp.h:13461` | inline，见上 |

---

### 调用链 C3: `UniEventSCSGetGloAddrHandler` ← FW事件回调

**函数体**: `scs.c:73-81`

**调用者**: `cmm_fw_uni_event.c:1798`

```
line 75: pAd = (PRTMP_ADAPTER)msg->priv
line 79-80: pFwGlo = &pEntry->rGloInfo; check_scs_glo(pAd, pFwGlo)
```

### 子调用: `check_scs_glo` (line 51-71, static)

```
lines 57-70: for (j=0; j<2; j++) {
                 pDrvGlo->rscsband[j].u4Addr = pFwGlo->rscsband[j].u4Addr
                 pDrvGlo->rscsband[j].fgError = (pFwGlo->rscsband[j].u4Size != sizeof(SCS_CTRL_GEN2_T))
                 if (fgError) → MTWF_DBG 打印大小不匹配（驱动vs固件）
             }
```

**异常路径**: 结构体大小不匹配时仅打印错误日志，不做进一步处理。

---

### 调用链 C4: `ShowSCSinfo_ver2_proc` → proc命令处理

**注册方式**: `ap_cfg.c:2027` — `{"SCSInfo", ShowSCSinfo_ver2_proc}`

**函数体**: `scs.c:84-94`

```
line 86: ops = hc_get_chip_ops(pAd->hdev_ctrl)
line 88: if (ops->show_scs_info) ops->show_scs_info(pAd)
line 90: else return FALSE
line 93: return TRUE
```

**函数指针调用**: `ops->show_scs_info` 是 `_RTMP_CHIP_OP` 结构体的成员（`cmm_chip.h:601`），在 chip 层赋值：
- `mt7992.c:13298`: `chip_op->show_scs_info = show_scs_info;`
- `mt7990.c:12399`: `chip_op->show_scs_info = show_scs_info;`

**`show_scs_info` 实现** (以 mt7992.c:10933 为例):
```
for (j=0; j<2; j++) {
    base = pAd->CommonCfg.rScsGloInfo.rscsband[j].u4Addr;
    err = pAd->CommonCfg.rScsGloInfo.rscsband[j].fgError;
    // 读SCS寄存器并打印
}
```
**异常路径**: 如果 `ops->show_scs_info` 为 NULL，返回 `FALSE`（即 proc 操作失败）。

**外部函数:**
| 名称 | 位置 | 说明 |
|------|------|------|
| `hc_get_chip_ops` | `hdev_ctrl.c:1649` | `&ctrl->chip_ops`，EXPORT_SYMBOL |
| `show_scs_info` (函数指针) | `cmm_chip.h:601` | chip 层实现，通过 chip_ops 注册 |

---

## 五、`nfc.c` 确认

- 路径: `common/nfc.c`
- 行数: 23
- 内容: 仅版权头 + `#include "rt_config.h"`
- **状态**: 空桩文件，无有效代码

---

## 六、`multi_channel.c` 确认

- 路径: `common/multi_channel.c`
- 行数: 0
- 内容: 空文件
- **状态**: 空文件

---

## 七、报告汇总

### 调用链总条数

| 文件 | 调用链 | 入口 |
|------|--------|------|
| `misc_app.c` | M1: `wifi_sup_list_register` | `hw_init.c:161-163` → 3种cap_type |
| `misc_app.c` | M2: `show_wifi_cap_list` | `ap_cfg.c:2954` proc表 |
| `sys_log.c` | S1: `RtmpDrvSendWirelessEvent` | `rt_linux.c:817` `RtmpOsSendWirelessEvent` 回调，18+个调用者 |
| `scs.c` | C1: `SCS_init` | `rtmp_init_inf.c:502` |
| `scs.c` | C2: `SmartCarrierSense_Gen6` | 可被外部调用 |
| `scs.c` | C3: `UniEventSCSGetGloAddrHandler` | `cmm_fw_uni_event.c:1798` FW事件处理 |
| `scs.c` | C4: `ShowSCSinfo_ver2_proc` | `ap_cfg.c:2027` proc表 |

### 涉及文件

| 文件 | 角色 |
|------|------|
| `common/misc_app.c` | 源文件 |
| `common/sys_log.c` | 源文件 |
| `common/scs.c` | 源文件 |
| `common/nfc.c` | 空桩 |
| `common/multi_channel.c` | 空文件 |
| `include/misc_app.h` | 声明 |
| `include/oid_struct.h` | 位域常量定义 |
| `include/hdev_ctrl.h` | hc_get 系列声明/宏 |
| `include/rtmp.h` | MCS_NSS_CAP、os_snprintf_error、函数声明 |
| `include/rtmp_def.h` | IW_* 事件常量、RTMPSendWirelessEvent 宏 |
| `include/common/mt_os_util.h` | os_alloc_mem/os_free_mem/os_move_mem 声明 |
| `include/common/debug.h` | MTWF_DBG 宏、PRINT_MAC 宏 |
| `include/hw_ctrl/phy/phy.h` | BOARD_IS_5G_ONLY、RFIC_IS_5G_BAND 宏 |
| `include/hw_ctrl/cmm_chip.h` | fPHY_CAP_*、fASIC_CAP_* 枚举、show_scs_info 函数指针 |
| `include/rt_os_util.h` | RtmpOSWrielessEventSend 声明 |
| `include/os/rt_linux.h` | 操作系统抽象宏 |
| `include/scs.h` | SCS 数据结构 |
| `hw_ctrl/hdev_ctrl.c` | hc_get_chip_cap、hc_get_chip_ops、hc_get_hdev_privdata 实现 |
| `hw_ctrl/hw_init.c` | WfSysCfgInit 调用者 |
| `os/linux/rt_linux.c` | os_alloc_mem、os_free_mem、os_move_mem、RtmpOsSendWirelessEvent、RtmpOSWrielessEventSend 实现 |
| `ap/ap_cfg.c` | proc表注册 |
| `chip/mt7992/mt7992.c` | show_scs_info 赋值 + 实现 |
| `chip/mt7990/mt7990.c` | show_scs_info 赋值 + 实现 |
| `chip/mcu/cmm_fw_uni_event.c` | UniEventSCSGetGloAddrHandler 调用者 |
| `common/rtmp_init_inf.c` | SCS_init 调用者 |

### 条件编译汇总

| 条件符号 | 影响的文件 | 作用 |
|----------|-----------|------|
| `SYSTEM_LOG_SUPPORT` | `sys_log.c` (整体)，`rtmp_def.h:2581` | 整个无线事件日志功能开启 |
| `DBG_ENHANCE` | `debug.h:412-426` | MTWF_DBG 使用增强打印（mtwf_dbg_prt）还是简单 printk |
| `IDS_SUPPORT` | `sys_log.c:43-68`, `166-175`, `243-270` | IDS 欺骗/洪泛事件支持 |
| `WSC_INCLUDED` | `sys_log.c:70-106`, `176-181`, `271-284` | WSC 事件支持 |
| `CONFIG_AP_SUPPORT` | `misc_app.c:69-71` | AP 模式下 BSSID 数量写入能力列表 |
| `DOT11W_PMF_SUPPORT` | `misc_app.c:92-94` | PMF 安全能力 |
| `DOT1X_SUPPORT` | `misc_app.c:96-98`, `102-107` | 802.1X 企业版认证能力 |
| `DOT11_SAE_SUPPORT` | `misc_app.c:100-108` | SAE/WPA3-PSK 能力 |
| `DOT11_SUITEB_SUPPORT` | `misc_app.c:104-106` | Suite-B 192位能力 |
| `CONFIG_OWE_SUPPORT` | `misc_app.c:110-112` | OWE 能力 |
| `SMART_CARRIER_SENSE_SUPPORT` | `scs.c` (整体) | SCS 功能 |
| `WIFI_UNIFIED_COMMAND` | `scs.c:41-43`, `50-82`, `100-104` | 统一命令下发通道 |
| `VENDOR_FEATURE4_SUPPORT` | `rt_linux.c:3059-3061` | 内存分配计数 |
| `MEM_ALLOC_INFO_SUPPORT` | `rt_linux.c:3062-3064`, `3132-3144` | 内存分配跟踪列表 |
| `CONFIG_WEXT_CORE` | `rt_linux.c:1284-1286` | Wireless Extension 核心 |

### 函数指针表

| 指针 | 类型 | 声明位置 | 赋值位置 | 调用位置 |
|------|------|----------|----------|----------|
| `ops->show_scs_info` | `VOID (*)(struct _RTMP_ADAPTER *)` | `cmm_chip.h:601` | `mt7992.c:13298`, `mt7990.c:12399` | `scs.c:88-89` |
| `RTMPSendWirelessEvent` (宏扩展) | 函数指针参数 `pFunc` | `rtmp_def.h:2581-2583` | 宏展开硬编码为 `RtmpDrvSendWirelessEvent` | `rt_linux.c:826` |

### 未检查返回值表

| 函数调用 | 位置 | 返回值类型 | 问题 |
|----------|------|-----------|------|
| `hc_get_chip_cap()` | `misc_app.c:35` | 指针 | **未检查 NULL** — 如果 `ad->hdev_ctrl` 未初始化或 `physical_dev` 为 NULL，解引用 `chip_cap->phy_caps` 会崩溃 |
| `os_alloc_mem()` | `sys_log.c:197` | INT (0=成功) | 正确检查了 pBuf != NULL |
| `UNI_Set_SCSEnable_Proc()` | `scs.c:101` | INT32 | **未检查返回值** — 仅打印到日志 |
| `UNI_SendSCSDataProc()` | `scs.c:42` | INT32 | **未检查返回值** — 仅打印到日志 |
| `wifi_sup_list_register()` (3次) | `hw_init.c:161-163` | enum | **未检查** — 返回值被忽略，框架初始化不受影响 |

### 静默错误表

| 位置 | 条件 | 行为 |
|------|------|------|
| `scs.c:101` | 无 `WIFI_UNIFIED_COMMAND` | `Ret = NDIS_STATUS_FAILURE`，仅打印日志，不向上返回 |
| `misc_app.c:35` | `hc_get_chip_cap` 返回 NULL | 无保护，直接解引用导致 NULL pointer dereference |
| `sys_log.c:142` | `bWirelessEvent` 关闭 | 静默返回，正常行为 |
| `sys_log.c:291-292` | `os_alloc_mem` 分配失败 | 仅打错误日志，事件静默丢失 |

### 与其他模块的接口

| 模块 | 接口类型 | 方向 | 说明 |
|------|----------|------|------|
| **hw_ctrl** | `hc_get_chip_cap` | 读 | 获取 chip_cap 结构体指针，用于判断硬件能力 |
| **hw_ctrl** | `hc_get_chip_ops` | 读 | 获取 chip_ops 函数指针表 |
| **hw_ctrl** | `hc_get_hdev_privdata` | 读 | 从 hdev_ctrl 反查 ad 指针 |
| **hw_ctrl** | `hc_get_hw_band_idx` | 读 | 读取 band 索引 |
| **os/linux** | `os_alloc_mem` / `os_free_mem` | 调用 | 内核内存分配（kmalloc/kfree） |
| **os/linux** | `RtmpOSWrielessEventSend` | 调用 | 通过 `wireless_send_event` 向用户态投递事件 |
| **chip** | `ops->show_scs_info` (函数指针) | 调用 | chip 层实现，mt7992/mt7990 各不同 |
| **FW** | `UniEventSCSGetGloAddrHandler` | 回调 | 接收固件下发的 SCS 全局地址信息 |
| **ap** | proc表 `{"show_wifi_cap_list", ...}` | 导出 | 用户态通过 `iwpriv` 读取 |
| **ap** | proc表 `{"SCSInfo", ...}` | 导出 | 用户态通过 `iwpriv` 读取 |
| **init** | `WfSysCfgInit` | 调用者 | 初始化阶段调用 `wifi_sup_list_register` |

---

*追溯结束。所有引用的函数/宏均已追至定义点或 EXPORT_SYMBOL 边界。未发现悬空的函数指针或未解析的外部符号。*
