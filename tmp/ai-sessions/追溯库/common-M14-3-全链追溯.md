# common-M14-3 全链追溯报告

> **时间**: 2026-07-11  
> **范围**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/`  
> **文件**: `rt_led.c` (942行), `scan_util.c` (380行)  
> **性质**: MediaTek SDK, Ralink NDIS 架构, Linux WiFi 驱动  
> **边界**: 只读不修改, 所有条件编译分支均追溯

---

## 目录

1. [rt_led.c 全链追溯](#1-rt_ledc-全链追溯)
   - 1.1 [全局数据](#11-全局数据)
   - 1.2 [RTMPSetLEDStatus](#12-rtmpsetledstatus)
   - 1.3 [RTMPSetSignalLED](#13-rtmpsetsignalled)
   - 1.4 [RTMPInitLEDMode](#14-rtmpinitledmode)
   - 1.5 [RTMPExitLEDMode](#15-rtmpexitledmode)
   - 1.6 [RTMPSetLED](#16-rtmpsetled)
   - 1.7 [rtmp_control_led_cmd](#17-rtmp_control_led_cmd)
   - 1.8 [LEDControlTimer](#18-ledcontroltimer)
   - 1.9 [LED_WLAN_xG_init](#19-led_wlan_xg_init)
   - 1.10 [WPS 辅助函数](#110-wps-辅助函数)
   - 1.11 [rtmp_read_led_setting_from_eeprom](#111-rtmp_read_led_setting_from_eeprom)
2. [scan_util.c 全链追溯](#2-scan_utilc-全链追溯)
   - 2.1 [StaSiteSurvey](#21-stasitesurvey)
   - 2.2 [ApSiteSurvey](#22-apsitesurvey)
   - 2.3 [ApSiteSurvey_by_wdev](#23-apsitesurvey_by_wdev)
   - 2.4 [ApSiteSurveyNew_by_wdev](#24-apsitesurveynew_by_wdev)
   - 2.5 [Channel2Index](#25-channel2index)
   - 2.6 [TriEventInit / TriEventTableSetEntry / build_trigger_event_table](#26-trieventinit--trieventtablesetentry--build_trigger_event_table)
3. [跨文件依赖汇总](#3-跨文件依赖汇总)
4. [关键结构体类型](#4-关键结构体类型)
5. [统计摘要](#5-统计摘要)

---

## 1. rt_led.c 全链追溯

### 1.1 全局数据

#### LED_Array[16][16] (行 56-73)

| 属性 | 值 |
|------|-----|
| 类型 | `INT [16][16]` — `static` 隐式全局 |
| 用途 | `[LedMode][Status]` 查找表, 映射到 `LED_CMD` 枚举值 |
| 有效行 | 行1(索引1), 行10(索引10), 行14(索引14), 行15(索引15) |
| 填充模式 | 其余全 `-1` (无效) |
| 典型值 | `LED_SOLID_OFF(1)`, `LED_TX_BLINKING(2)`, `LED_SOLID_ON(3)`, `LED_BLINKING_170MS_ON_170MS_OFF(5)`, `LED_WPS_5S_ON_3S_OFF_THEN_BLINKING(17)` 等 |

**访问点**: `RTMPSetLEDStatus` 行 139 — `LED_CMD = LED_Array[LedMode][Status]`

#### LED 初始化表 (条件编译)

| 条件 | 表名 | 条目 | GPIO 映射 |
|------|------|------|-----------|
| `#if defined(MT7990)` | `mt7990_led_init_table[3]` | 2G→GPIO(20), 5G→GPIO(21), 6G→GPIO(22) | 全部 `HW_LED` |
| `#if defined(MT7992)` | `mt7992_led_init_table[2]` | 2G→GPIO(6), 5G→GPIO(7) | 全部 `HW_LED` |
| `#if defined(MT7993)` | `mt7993_led_init_table[2]` | 2G→GPIO(6), 5G_6G→GPIO(7) | 全部 `HW_LED` |

**结构体**: `LED_INIT_TABLE` (定义在 `include/mcu/andes_mt.h:163-170`)

```c
typedef struct _LED_INIT_TABLE {
    VOID (*gpio_inti_func)(struct _RTMP_ADAPTER *pAd, UINT8 led_index);  // GPIO 初始化函数指针
    UINT8 band_idx;        // 频段索引: BAND0/BAND1/BAND2
    UINT8 led_idx;         // LED_IDX_0/1/2
    UINT16 map_idx;        // GPIO 映射号 (通过 GPIO(n) 宏)
    BOOLEAN control_type;  // FALSE=HW_LED, TRUE=FW_LED
    BOOLEAN is_wps_led;    // 是否为 WPS LED
} LED_INIT_TABLE, *PLED_INIT_TABLE;
```

---

### 1.2 RTMPSetLEDStatus

| 属性 | 值 |
|------|-----|
| **行号** | 95-400 |
| **原型** | `VOID RTMPSetLEDStatus(RTMP_ADAPTER *pAd, UCHAR Status, UCHAR BandIdx)` |
| **返回值** | `VOID` |
| **同步** | 无锁 (IRQL = PASSIVE/DISPATCH_LEVEL) |

#### 调用链

```
RTMPSetLED (行 677)
  └→ RTMPSetLEDStatus(pAd, Status, BandIdx)
```

#### 代码摘要

```
1. 声明局部变量: LinkStatus, LedMode, bIgnored, LED_CMD, wdev
2. [条件: WSC_INCLUDED+WSC_LED_SUPPORT] 取 pWscControl
   - CONFIG_AP_SUPPORT: pAd->ApCfg.MBSSID[MAIN_MBSSID].wdev.WscControl
   - CONFIG_STA_SUPPORT: pAd->StaCfg[0].wdev.WscControl
3. [条件: CONFIG_ATE] 若 ATE_ON(pAd) → 直接 return (行 121)
4. 读 LedMode = LED_MODE(pAd) = pAd->LedCntl.MCULedCntl.field.LedMode & 0x7F (行 124)
5. 芯片判断 (行 126-140):
   IS_MT7915 || IS_MT7990 || IS_MT7992 || IS_MT7993 → LedMode=1
     - 若 Status > LED_POWER_UP(7) [WSC禁用] 或 Status > LED_WPS_SUCCESS(11) [WSC启用] → return (行 137)
     - 否则 LED_CMD = LED_Array[LedMode][Status] (行 139)
6. switch(Status) (行 143-343):
   ┌─────────────────────────────────────┬──────────────────────────────────────┐
   │ LED_LINK_DOWN (0)                   │ LinkStatus=0x20, IndicatorStrength=0 │
   │ LED_LINK_UP (1)                     │ get_default_wdev(pAd) → wdev        │
   │                                     │ wdev==NULL → return (行 153-156)     │
   │                                     │ WMODE_CAP_6G → 0xb0                 │
   │                                     │ WMODE_CAP_5G → 0xa0                 │
   │                                     │ else → 0x60                         │
   │ LED_RADIO_ON (3)                    │ LinkStatus=0x20                     │
   │ LED_HALT (4)                        │ LedMode=0, fallthrough              │
   │ LED_RADIO_OFF (2)                   │ LinkStatus=0x00                     │
   │ LED_WPS (5)                         │ LinkStatus=0x10                     │
   │ LED_ON_SITE_SURVEY (6)              │ LinkStatus=0x08                     │
   │ LED_POWER_UP (7)                    │ LinkStatus=0x04                     │
   │ [WSC] LED_WPS_IN_PROCESS (8)        │ WscSupportWPSLEDMode → Y:0x00/N:bIgnored │
   │ [WSC] LED_WPS_ERROR (9)             │ WscSupportWPSLEDMode → Y:0x02/N:bIgnored │
   │ [WSC] LED_WPS_SESSION_OVERLAP (10)  │ WscSupportWPSLEDMode → Y:0x03/N:bIgnored │
   │ [WSC] LED_WPS_SUCCESS (11)          │ 多模式分支 (mode 7/8/9/11/12)        │
   │                                     │ → 启动 WSC_SUCCESSFUL_LED_PATTERN_TIMEOUT 定时器 │
   │ [WSC] LED_WPS_TURN_LED_OFF (12)     │ LinkStatus=0x04                     │
   │ [WSC] LED_WPS_TURN_ON_BLUE_LED (13) │ LinkStatus=0x01                     │
   │ [WSC] LED_NORMAL_CONN_NO_SEC (14)   │ LinkStatus=0x06                     │
   │ [WSC] LED_NORMAL_CONN_WITH_SEC (15) │ LinkStatus=0x0E                     │
   │ [WSC] LED_WPS_MODE10_TURN_ON (16)   │ WscSupportWPSLEDMode10 → Y:0x00/N:bIgnored │
   │ [WSC] LED_WPS_MODE10_FLASH (17)     │ WscSupportWPSLEDMode10 → Y:0x01/N:bIgnored │
   │ [WSC] LED_WPS_MODE10_TURN_OFF (18)  │ WscSupportWPSLEDMode10 → Y:0x02/N:bIgnored │
   │ default                             │ 日志警告                             │
   └─────────────────────────────────────┴──────────────────────────────────────┘

7. 芯片判断 (行 345-392):
   IS_MT7915 || IS_MT7990 || IS_MT7992 || IS_MT7993:
     - IS_MT7915 → led_idx = BandIdx
     - else → led_idx = pAd->LedCntl.Led_Init_Ops->led_idx (需非NULL)
     - LED_RADIO_OFF/LED_LINK_DOWN: 遍历 wdev_list, HcGetBandByWdev 匹配
       - (RADIO_OFF && 无同band): → AndesLedEnhanceOP(... LED_CMD)
       - (LINK_DOWN && 1个同band): → AndesLedEnhanceOP(... LED_CMD)
     - 其他 Status (且 MT7990/7992/7993):
       - LED_LINK_UP 或 LED_RADIO_ON → AndesLedEnhanceOP
     - 其他 (MT7915): → AndesLedEnhanceOP

8. 保存状态 (行 398-399):
   if (Status != LED_ON_SITE_SURVEY && Status != LED_POWER_UP && !bIgnored)
       pAd->LedCntl.LedStatus = Status
```

#### 异常路径

| 条件 | 行为 | 行号 |
|------|------|------|
| `ATE_ON(pAd)` | 直接 return (不操作) | 120-122 |
| `Status > LED_POWER_UP` (非WSC) | return | 135-137 |
| `Status > LED_WPS_SUCCESS` (WSC) | return | 133-137 |
| `wdev == NULL` (LED_LINK_UP) | 打错误日志后 return | 152-156 |
| `Led_Init_Ops == NULL` (MT7990+) | 不调用 AndesLedEnhanceOP | 354-356 |
| WSC 函数返回不支持 | bIgnored = TRUE, 不设 LinkStatus | 199-201, 217-218, 227-229, 267-268 等 |

#### 被调函数

| 函数 | 位置 | 用途 |
|------|------|------|
| `get_default_wdev(pAd)` | `common/wdev.c:67` | 返回默认 wifi_dev (AP→ApCfg.MBSSID[0], STA→StaCfg[0]) |
| `LED_MODE(pAd)` | `include/rt_led.h:44` | 宏: `pAd->LedCntl.MCULedCntl.field.LedMode & 0x7F` |
| `IS_MT7915/7990/7992/7993(pAd)` | `include/rtmp_chip.h:76-135` | 宏: `(ChipID & 0xffff) == 0x7915/7990/7992/7993` |
| `WscSupportWPSLEDMode(pAd)` | `feature/wps/wsc.c` | WPS LED 模式 7/8/9/11/12 支持判断 |
| `WscSupportWPSLEDMode10(pAd)` | `feature/wps/wsc.c` | WPS LED 模式 10 支持判断 |
| `WscAPHasSecuritySetting(pAd, pWscControl)` | `feature/wps/wsc.c` | AP 是否有安全设置 |
| `RTMPSetTimer()` | `common/tmr.c` | 内核定时器设置 |
| `HcGetBandByWdev(wdev)` | `hw_ctrl/hdev_ctrl.c` | 获取 wdev 对应频段 |
| `AndesLedEnhanceOP(pAd, ...)` | `chip/mcu/andes_mt.c:4962` | 向 MCU 发送 LED 控制命令 |
| `ATE_ON(pAd)` | `ate/include/ate.h:47/49` | ATE 测试模式检查 |
| `WMODE_CAP_6G/5G(x)` | `include/rtmp_def.h:305-308` | 无线模式能力宏 |
| `get_default_wdev(pAd)` | `common/wdev.c:67` | 返回主 wifi_dev |

#### `AndesLedEnhanceOP` 实现摘要 (andes_mt.c:4962-5188)

```
1. [条件: WIFI_UNIFIED_COMMAND] 若芯片支持 uni_cmd → 转到 UniCmdLedCtrl()
2. 构造 led_control_event (led_ver=2, led_idx, reverse_polarity)
3. switch(led_control_mode):
   - LED_SOLID_ON:       category=CATEGORY_0
   - LED_SOLID_OFF:      category=CATEGORY_1
   - LED_TX_BLINKING:    category=CATEGORY_2, 填充 tx_blink_pattern
   - LED_BLINKING_xxx:   category=CATEGORY_3, 填充 pure_blink_pattern
   - LED_GENERAL_FIX:    category=CATEGORY_2, 自定义 on/off_time
4. AndesAllocCmdMsg → 分配 cmd_msg
5. 填充 CMD 属性: HOST2N9, EXT_CID, EXT_CMD_ID_LED
6. os_alloc_mem → 分配数据 buf, 拷贝 event + pattern
7. AndesAppendCmdMsg → AndesSendCmdMsg → 发送给 MCU (N9 核)
8. os_free_mem(buf)

异常:
- msg == NULL → ret = NDIS_STATUS_RESOURCES, goto error → return NDIS_STATUS_RESOURCES
- buf == NULL → return NDIS_STATUS_RESOURCES
```

#### 被调函数: `get_default_wdev` (wdev.c:67-80)

```c
struct wifi_dev *get_default_wdev(struct _RTMP_ADAPTER *ad) {
    CONFIG_AP_SUPPORT:  return &ad->ApCfg.MBSSID[MAIN_MBSSID].wdev;
    CONFIG_STA_SUPPORT: return &ad->StaCfg[MAIN_MSTA_ID].wdev;
    return NULL;
}
```

---

### 1.3 RTMPSetSignalLED

| 属性 | 值 |
|------|-----|
| **行号** | 430-457 |
| **原型** | `VOID RTMPSetSignalLED(RTMP_ADAPTER *pAd, NDIS_802_11_RSSI Dbm)` |
| **返回值** | `VOID` |
| **IRQL** | `PASSIVE_LEVEL` |

#### 代码摘要

```
1. if LedMode == LED_MODE_SIGNAL_STRENGTH (0x40)  (行 434)
2.   根据 Dbm 值映射 nLed:
     Dbm <= -90 → 0; <= -81 → 1; <= -71 → 3; <= -67 → 7; <= -57 → 15; else → 31
3.   if (pAd->LedCntl.LedIndicatorStrength != nLed)  (行 451)
       AsicSendCommandToMcu(pAd, MCU_SET_LED_GPIO_SIGNAL_CFG, ...)
       pAd->LedCntl.LedIndicatorStrength = nLed
```

#### 异常路径: 无显式错误路径; LedMode 不匹配则静默跳过。

#### 被调函数

| 函数 | 位置 | 用途 |
|------|------|------|
| `AsicSendCommandToMcu(pAd, Command, Token, Arg0, Arg1, in_atomic)` | `hw_ctrl/cmm_asic.c` | 向 MCU 发送短命令 (5参数). 声明在 `include/hw_ctrl/cmm_asic.h:319-325` |

---

### 1.4 RTMPInitLEDMode

| 属性 | 值 |
|------|-----|
| **行号** | 540-640 |
| **原型** | `void RTMPInitLEDMode(IN RTMP_ADAPTER *pAd)` |
| **返回值** | `void` |
| **注意** | 初始化入口, 通常在驱动启动时调用 |

#### 调用链

```
驱动初始化
  └→ RTMPInitLEDMode(pAd)
```

#### 代码摘要

```
1. cur_band = hc_get_hw_band_idx(pAd) = pAd->band_idx  (行 546)
   - INVALID_WIFI_RAM_BAND_NUM → 错误日志 + return (行 548-552)
2. pAd->LedCntl.Led_Init_Ops = NULL
   pAd->LedCntl.Led_WPS_Init_Ops = NULL

3. [条件编译] 选择 LED 表 (行 557-576):
   MT7990:  pled_table = &mt7990_led_init_table[0]
   MT7992:  pled_table = &mt7992_led_init_table[0]
   MT7993:  pled_table = &mt7993_led_init_table[0]
   pled_table == NULL → 错误日志 + return (行 579-583)

4. 初始化 WPS LED Ops (行 586-595):
   for i=0..led_table_count:
     if is_wps_led && (band_idx 匹配 cur_band 或 band_idx==LED_BAND_NONE)
       → pAd->LedCntl.Led_WPS_Init_Ops = &pled_table[i]; break

5. 初始化 Normal LED Ops (行 598-605):
   for i=0..led_table_count:
     if band_idx != LED_BAND_NONE && band_idx == cur_band
       → pAd->LedCntl.Led_Init_Ops = &pled_table[i]; break
   cur_pled_table == NULL → 错误日志 + return (行 607-611)

6. EEPROM 默认值 (行 613-620):
   if MCULedCntl.word == 0xFF:
     → 设为默认值: 0x01, 0x5555, 0x2221
     → [RTMP_MAC_PCI] LedPolarity = 0xA9F8

7. 向 MCU 发送 4 个配置命令 (行 621-624):
   AsicSendCommandToMcu(MCU_SET_LED_AG_CFG, ...)
   AsicSendCommandToMcu(MCU_SET_LED_ACT_CFG, ...)
   AsicSendCommandToMcu(MCU_SET_LED_POLARITY, ...)
   AsicSendCommandToMcu(MCU_SET_LED_GPIO_SIGNAL_CFG, ...)

8. pAd->LedCntl.LedIndicatorStrength = 0xFF (行 625)
9. RTMPSetSignalLED(pAd, -100)  (行 626)  — 强制关信号强度 LED
10. RTMPStartLEDMode(pAd)  (行 627)  — 空函数

11. [条件: MT7915||MT7990||MT7992||MT7993] (行 629-639):
    - cur_pled_table->gpio_inti_func(pAd, led_idx)
      → LED_WLAN_2G_init / LED_WLAN_5G_init / LED_WLAN_6G_init
    - 遍历 led_table, 对 is_wps_led 条目调用 gpio_inti_func
      → LED_WLAN_WPS_init
```

#### 异常路径

| 条件 | 行为 | 行号 |
|------|------|------|
| `cur_band == INVALID_WIFI_RAM_BAND_NUM` | 错误日志 + return | 548-552 |
| `pled_table == NULL` (无匹配芯片) | 错误日志 + return | 579-583 |
| `cur_pled_table == NULL` (无匹配 normal LED) | 错误日志 + return | 607-611 |
| `gpio_inti_func == NULL` | 跳过调用 (不崩溃) | 631, 636 |

#### 被调函数

| 函数 | 位置 | 用途 |
|------|------|------|
| `hc_get_hw_band_idx(pAd)` | `include/hdev_ctrl.h:180` | **宏**: `((RTMP_ADAPTER *)_pAd)->band_idx` |
| `AsicSendCommandToMcu(...)` | `hw_ctrl/cmm_asic.c` | MCU 短命令发送 |
| `RTMPSetSignalLED(pAd, -100)` | 同文件:430 | 信号强度 LED 关闭 |
| `RTMPStartLEDMode(pAd)` | 同文件:535 | **空函数** (什么也不做) |
| `LED_WLAN_2G/5G/6G_init(pAd, led_idx)` | 同文件:904-929 | GPIO LED 初始化 |
| `LED_WLAN_WPS_init(pAd, led_idx)` | 同文件:931-939 | WPS LED 初始化 |
| `hc_get_hw_band_idx` | `hdev_ctrl.h:180` | 直接读 `pAd->band_idx` |

---

### 1.5 RTMPExitLEDMode

| 属性 | 值 |
|------|-----|
| **行号** | 643-659 |
| **原型** | `inline void RTMPExitLEDMode(IN RTMP_ADAPTER *pAd)` |

#### 代码摘要

```
1. BandIdx = hc_get_hw_band_idx(pAd)
2. INVALID → 错误日志 + return
3. RTMPSetLED(pAd, LED_RADIO_OFF, BandIdx)  — 关所有 LED
4. [CONFIG_CPE_SUPPORT] wps_led_control(pAd, 1)  — 关 WPS LED
```

#### 异常路径: `hc_get_hw_band_idx` 无效 → 错误日志 + return (行 647-651)

---

### 1.6 RTMPSetLED

| 属性 | 值 |
|------|-----|
| **行号** | 671-683 |
| **原型** | `INT RTMPSetLED(RTMP_ADAPTER *pAd, UCHAR Status, UCHAR BandIdx)` |
| **返回值** | 始终返回 `TRUE` (1) |

#### 代码摘要

```
[条件: RTMP_PCI_SUPPORT || RTMP_RBUS_SUPPORT]
  if (IS_PCI_INF || IS_RBUS_INF || IS_HWIFI_INF)
    [条件: LED_CONTROL_SUPPORT]
      RTMPSetLEDStatus(pAd, Status, BandIdx)
return TRUE
```

#### 异常路径: 非 PCI/RBUS/HWIFI 接口 → 静默跳过, 返回 TRUE。

---

### 1.7 rtmp_control_led_cmd

| 属性 | 值 |
|------|-----|
| **行号** | 686-844 |
| **条件编译** | `#if defined(MT7915) || defined(MT7990) || defined(MT7992) || defined(MT7993)` |
| **原型** | `INT rtmp_control_led_cmd(RTMP_ADAPTER *pAd, UCHAR led_idx, UCHAR tx_over_blink, UCHAR reverse_polarity, UCHAR band, UCHAR blink_mode, UCHAR off_time, UCHAR on_time, UCHAR led_control_mode)` |
| **返回值** | `INT` (ret=0 成功, NDIS_STATUS_RESOURCES 失败) |

#### 代码摘要

```
1. 参数日志 (行 702-711)
2. is_wps_led = (Led_WPS_Init_Ops && Led_WPS_Init_Ops->led_idx == led_idx)  (行 713-715)
3. switch(led_control_mode):
   ┌──────────────────────────────────────┬──────────────────────────────────────┐
   │ LED_WPS_3_BLINKING_PER_SEC_4S (16)   │ AndesLedEnhanceOP → 4s 定时器      │
   │ LED_WPS_5S_ON_3S_OFF_THEN_BLINK(17)  │ AndesLedEnhanceOP(SOLID_ON) → 5s   │
   │ LED_WPS_5S_ON (18)                   │ AndesLedEnhanceOP(SOLID_ON) → 5s   │
   │ LED_SOLID_ON (0)                     │ is_wps_led → wps_led_control       │
   │ LED_SOLID_OFF (1)                    │ is_wps_led → wps_led_control       │
   │ LED_BLINKING_500MS_ON_500MS_OFF (3)  │ is_wps_led → 500ms 定时器          │
   │ LED_BLINKING_1000MS_ON_1000MS_OFF (8)| is_wps_led → 1000ms 定时器         │
   │ LED_BLINKING_2000MS_ON_2000MS_OFF (9)| is_wps_led → 2000ms 定时器         │
   │ default                              │ led_drv_ctrl 保持 FALSE            │
   └──────────────────────────────────────┴──────────────────────────────────────┘
4. if !led_drv_ctrl → AndesLedEnhanceOP(pAd, ...) (fallback)
5. return ret
```

#### 异常路径

| 条件 | 行为 | 行号 |
|------|------|------|
| LED_WPS_* 非 WPS LED (is_wps_led=FALSE) | 不进入分支, led_drv_ctrl=FALSE → fallback 到 AndesLedEnhanceOP | 766-834 |
| `Led_WPS_Init_Ops==NULL` | is_wps_led=FALSE, 不影响 | 713-714 |

#### 定时器操作

- `pAd->LedCntl.LEDControlTimerRunning` 跟踪定时器状态
- 每个 WPS 定时模式前先 `RTMPCancelTimer` 取消已有定时器
- 然后 `RTMPSetTimer` 设置新定时器

---

### 1.8 LEDControlTimer

| 属性 | 值 |
|------|-----|
| **行号** | 846-902 |
| **条件编译** | `#if defined(MT7915) || defined(MT7990) || defined(MT7992) || defined(MT7993)` |
| **原型** | `VOID LEDControlTimer(IN PVOID SystemSpecific1, IN PVOID FunctionContext, IN PVOID SystemSpecific2, IN PVOID SystemSpecific3)` |
| **类型** | 定时器回调函数 |

#### 状态机

```
LED_MODE16_ACTION_1 ──(4s)──→ AndesLedEnhanceOP(SOLID_OFF) → LED_CONTROL_SUCCESS
LED_MODE17_ACTION_1 ──(5s)──→ AndesLedEnhanceOP(SOLID_OFF) → LED_MODE17_ACTION_2 ──(3s)──→ AndesLedEnhanceOP(TX_BLINKING) → LED_CONTROL_SUCCESS
LED_MODE18_ACTION_1 ──(5s)──→ AndesLedEnhanceOP(SOLID_OFF) → LED_CONTROL_SUCCESS
LED_BLINK_ACTION_500 ──(500ms)──→ wps_led_control(REVERSE) → 重设 500ms 定时器 (循环)
LED_BLINK_ACTION_1000 ──(1000ms)──→ wps_led_control(REVERSE) → 重设 1000ms 定时器 (循环)
LED_BLINK_ACTION_2000 ──(2000ms)──→ wps_led_control(REVERSE) → 重设 2000ms 定时器 (循环)
```

#### 关键变量

| 变量 | 类型 | 作用 |
|------|------|------|
| `pAd->LedCntl.LEDActionType` | UINT8 | 当前定时器动作类型 |
| `pAd->LedCntl.LEDControlTimerRunning` | BOOLEAN | 定时器是否运行中 |
| `pAd->LedCntl.LEDIndex` | UINT8 | 操作的 LED 索引 |
| `pAd->LedCntl.LEDBand` | UINT8 | 操作的频段 |

---

### 1.9 LED_WLAN_xG_init

#### LED_WLAN_2G_init (行 904-911)

```c
void LED_WLAN_2G_init(RTMP_ADAPTER *pAd, UINT8 led_index) {
    PLED_INIT_TABLE pled_table = pAd->LedCntl.Led_Init_Ops;
    if (pled_table)
        RTMP_LED_GPIO_MAP(pAd, led_index, pled_table->map_idx, pled_table->control_type);
}
```

#### LED_WLAN_5G_init (行 913-920)

```c
// 同上, 仅绑定的 pled_table/map_idx/control_type 不同 (由 Init_Ops 决定)
```

#### LED_WLAN_6G_init (行 922-929)

```c
// 同上
```

#### LED_WLAN_WPS_init (行 931-939)

```c
void LED_WLAN_WPS_init(RTMP_ADAPTER *pAd, UINT8 led_index) {
    struct _RTMP_CHIP_OP *ops = hc_get_chip_ops(pAd->hdev_ctrl);
    if (ops->wps_led_init)
        ops->wps_led_init(pAd);           // 芯片特定 WPS LED 初始化
    else
        AsicNotSupportFunc(pAd, __func__); // 不支持回调
}
```

#### 被调函数: `RTMP_LED_GPIO_MAP` (hw_ctrl_cmd.c:117-125)

```c
VOID RTMP_LED_GPIO_MAP(RTMP_ADAPTER *pAd, UINT8 led_index, UINT16 map_index, BOOLEAN ctr_type) {
    MT_LED_GPIO_MAP led_gpio_map;
    led_gpio_map.led_index = led_index;
    led_gpio_map.map_index = map_index;
    led_gpio_map.ctr_type = ctr_type;
    HW_CTRL_BASIC_ENQ(pAd, HWCMD_TYPE_PERIPHERAL, HWCMD_ID_LED_GPIO_MAP,
                      sizeof(MT_LED_GPIO_MAP), &led_gpio_map);
}
```

- 通过 `HW_CTRL_BASIC_ENQ` 将 GPIO 映射命令入队到硬件控制队列
- 异常: `HW_CTRL_BASIC_ENQ` 返回值未检查

#### 被调函数: `hc_get_chip_ops(pAd->hdev_ctrl)` (hdev_ctrl.h:230)

```c
struct _RTMP_CHIP_OP *hc_get_chip_ops(void *hdev_ctrl);
// 从 hdev_ctrl 中获取芯片操作函数表
```

---

### 1.10 WPS 辅助函数

#### wps_led_control (行 661-669)

```c
void wps_led_control(struct _RTMP_ADAPTER *pAd, UCHAR flag) {
    struct _RTMP_CHIP_OP *ops = hc_get_chip_ops(pAd->hdev_ctrl);
    if (ops->wps_led_control)
        ops->wps_led_control(pAd, flag);  // 芯片特定 WPS LED 控制
    else
        AsicNotSupportFunc(pAd, __func__);
}
```

flag 值: `WPS_LED_OFF(0)` / `WPS_LED_ON(1)` / `WPS_LED_STATUS(2)` / `WPS_LED_REVERSE(3)`

#### LEDConnectionStart (行 465-485) [条件: WSC_STA_SUPPORT + WSC_LED_SUPPORT]

```
1. 仅在 WSC 禁用时 (WscConfMode == WSC_DISABLE) 且 LED mode 9 时触发
2. 根据 AP 加密状态 → WPSLEDStatus = LED_WPS_TURN_LED_OFF 或 LED_WPS_IN_PROCESS
3. RTMPSetLED(pAd, WPSLEDStatus, ...)
```

#### LEDConnectionCompletion (行 491-513) [条件: WSC_STA_SUPPORT + WSC_LED_SUPPORT]

```
1. 仅在 WSC 禁用且 LED mode 9 时触发
2. bSuccess==TRUE → LED_NORMAL_CONNECTION_WITH/WITHOUT_SECURITY
   bSuccess==FALSE → LED_WPS_TURN_LED_OFF
3. RTMPSetLED(pAd, WPSLEDStatus, ...)
```

---

### 1.11 rtmp_read_led_setting_from_eeprom

| 行号 | 518-532 |
|------|---------|

```c
void rtmp_read_led_setting_from_eeprom(RTMP_ADAPTER *pAd) {
    RT28xx_EEPROM_READ16(pAd, EEPROM_FREQ_OFFSET, Value);
    pLedCntl->MCULedCntl.word = (Value >> 8);
    RT28xx_EEPROM_READ16(pAd, EEPROM_LEDAG_CONF_OFFSET, Value);
    pLedCntl->LedAGCfg = Value;
    RT28xx_EEPROM_READ16(pAd, EEPROM_LEDACT_CONF_OFFSET, Value);
    pLedCntl->LedACTCfg = Value;
    RT28xx_EEPROM_READ16(pAd, EEPROM_LED_POLARITY_OFFSET, Value);
    pLedCntl->LedPolarity = Value;
}
```

**被调**: `RT28xx_EEPROM_READ16` — EEPROM 读取宏, 定义在平台层。

---

## 2. scan_util.c 全链追溯

### 2.1 StaSiteSurvey

| 属性 | 值 |
|------|-----|
| **行号** | 29-76 |
| **条件编译** | `#ifdef CONFIG_STA_SUPPORT` (行 28) |
| **原型** | `VOID StaSiteSurvey(IN PRTMP_ADAPTER pAd, IN PNDIS_802_11_SSID pSsid, IN UCHAR ScanType, IN struct wifi_dev *wdev)` |
| **返回值** | `VOID` |

#### 代码摘要

```
1. pStaCfg = GetStaCfgByWdev(pAd, wdev)
2. if RTMP_TEST_FLAG(fRTMP_ADAPTER_BSS_SCAN_IN_PROGRESS) (行 38-46):
     日志 "Scanning now"
     if GetCurrentChannelOpOwner == CH_OP_OWNER_SCAN → ReleaseChannelOpChargeByBand
     return
3. [CONFIG_MAP_SUPPORT] if !IS_MAP_ENABLE → INFRA_ON → ScanType=SCAN_IMPROVED (行 49-55)
4. [WSC_STA_SUPPORT] if ScanType==SCAN_WSC_ACTIVE → ScanType=SCAN_ACTIVE (行 57-62)
5. 填充 ScanReq.Ssid / SsidLen (行 64-70):
   - pSsid 非空且 SsidLength 有效 → 拷贝 SSID
6. ScanReq.BssType = BSS_ANY
7. cntl_scan_request(wdev, &ScanReq)  (行 74)
```

#### 异常路径

| 条件 | 行为 | 行号 |
|------|------|------|
| 扫描进行中 (fRTMP_ADAPTER_BSS_SCAN_IN_PROGRESS) | 日志 + ReleaseChannelOpChargeByBand + return | 38-46 |

---

### 2.2 ApSiteSurvey

| 属性 | 值 |
|------|-----|
| **行号** | 78-116 |
| **原型** | `VOID ApSiteSurvey(IN PRTMP_ADAPTER pAd, IN PNDIS_802_11_SSID pSsid, IN u16 duration, IN UCHAR ScanType, IN struct wifi_dev *wdev)` |

#### 代码摘要

```
1. ScanCtrl = get_scan_ctrl_by_wdev(pAd, wdev)  (行 86)
2. if RTMP_TEST_FLAG(fRTMP_ADAPTER_BSS_SCAN_IN_PROGRESS) (行 88-97):
     日志 + ReleaseChannelOpChargeByBand + return
3. ScanCtrl->ScanTime[0] = duration  (行 103)
4. 填充 ScanReq.Ssid / SsidLen (行 105-111)
5. ScanReq.BssType = BSS_ANY
6. cntl_scan_request(wdev, &ScanReq)  (行 115)
```

#### 异常路径: 扫描进行中 → 日志 + ReleaseChannelOpChargeByBand + return (行 88-97)

---

### 2.3 ApSiteSurvey_by_wdev

| 属性 | 值 |
|------|-----|
| **行号** | 120-199 |
| **条件编译** | `#ifdef CONFIG_AP_SUPPORT` (行 119) |
| **原型** | `VOID ApSiteSurvey_by_wdev(PRTMP_ADAPTER pAd, PNDIS_802_11_SSID pSsid, UCHAR ScanType, BOOLEAN ChannelSel, struct wifi_dev *wdev)` |

#### 代码摘要

```
1. ScanCtrl = get_scan_ctrl_by_wdev(pAd, wdev)  (行 128)
   ScanTab = get_scan_tab_by_wdev(pAd, wdev)    (行 129)
2. [CON_WPS] ifIdx = wdev->func_idx (行 131)
3. bSupport5G = HcIsRfSupport(pAd, RFIC_5GHZ)  (行 134)

4. wdev == NULL → 错误日志 + return  (行 135-139)

5. DFS 静默检查 (行 141-153):
   if bSupport5G && IEEE80211H && DfsEnable && ChannelMode==SILENCE
     → return

6. [SCAN_SUPPORT] scan_in_run_state(pAd, wdev) → 日志 + return (行 155-159)

7. TakeChannelOpCharge(pAd, wdev, CH_OP_OWNER_SCAN, FALSE) → 失败则日志 + return (行 162-165)

8. [CON_WPS] 条件性跳过 BssTableInit (行 168-179):
   - 非 ConWpsApCliDisabled 且 conWscStatus & CON_WPS_STATUS_APCLI_RUNNING → 跳过
   - 否则: PartialScan 条件 → BssTableInit(ScanTab)

9. pAd->ApCfg.bAutoChannelAtBootup = ChannelSel (行 181)

10. [OFFCHANNEL_SCAN_FEATURE] (行 182-189):
    - 使能: ChannelInfoResetNew(pAd), RTMPZeroMemory(&ScanReq)
    - 未使能: RTMPZeroMemory(ScanReq.Ssid)

11. 填充 SSID (行 191-194)

12. cntl_scan_request(wdev, &ScanReq)  (行 198)
```

#### 异常路径 (4个提前 return)

| 条件 | 行为 | 行号 |
|------|------|------|
| `wdev == NULL` | 错误日志 + return | 136-139 |
| DFS CAC 进行中 (Silent Mode) | 警告日志 + return | 150-153 |
| `scan_in_run_state()` 返回 TRUE | 警告日志 + return | 155-159 |
| `TakeChannelOpCharge()` 失败 | 警告日志 + return | 162-165 |

#### 被调函数

| 函数 | 位置 | 用途 |
|------|------|------|
| `get_scan_ctrl_by_wdev(pAd, wdev)` | `common/mgmt/mgmt_entrytb.c:2294` | 返回 `&pAd->ScanCtrl` |
| `get_scan_tab_by_wdev(pAd, wdev)` | `common/mgmt/mgmt_entrytb.c:2299` | 返回 `&ScanCtrl->ScanTab` |
| `scan_in_run_state(pAd, wdev)` | `common/scan.c:1241` | 检查扫描状态机非空闲 |
| `TakeChannelOpCharge(pAd, wdev, owner, FALSE)` | `common/cmm_sync.c` | 获取信道操作权 |
| `BssTableInit(ScanTab)` | `common/scan.c` | 初始化 BSS 表 |
| `ChannelInfoResetNew(pAd)` | `common/scan.c` | 重置信道信息 |
| `HcIsRfSupport(pAd, RFIC_5GHZ)` | `hw_ctrl/hdev_ctrl.c` | 检查 RF 支持 |
| `cntl_scan_request(wdev, &ScanReq)` | `common/fsm/fsm_cntl.c:469` | 入队扫描请求到 MLME 状态机 |

---

### 2.4 ApSiteSurveyNew_by_wdev

| 属性 | 值 |
|------|-----|
| **行号** | 216-266 |
| **条件编译** | `#ifdef OFFCHANNEL_SCAN_FEATURE` (行 215) + `#ifdef CONFIG_AP_SUPPORT` (行 268) |
| **原型** | `INT ApSiteSurveyNew_by_wdev(IN PRTMP_ADAPTER pAd, IN UINT channel, IN UINT timeout, IN UCHAR ScanType, IN BOOLEAN ChannelSel, struct wifi_dev *wdev)` |
| **返回值** | `INT` — `CHANNEL_MONITOR_STRG_SUCCESS(1)` 或 `FALSE(0)` |

#### 代码摘要

```
1. BandIdx = HcGetBandByWdev(wdev)  (行 228)
2. [SCAN_SUPPORT] scan_in_run_state → return FALSE (行 231-235)
3. RTMPZeroMemory(&ScanReq) (行 238)
4. BssTableInit(ScanTab) (行 240)
5. ChannelInfoResetNew(pAd) (行 241)
6. ScanCtrl->CurrentGivenChan_Index = 0 (行 244)
7. 设置 ScanReq.BssType/ScanType (行 246-247)
8. if !ScanCtrl->ScanTime[0]:
     ScanTime[0]=timeout, ScanGivenChannel[0]=channel (行 249-252)
9. pAd->ApCfg.bAutoChannelAtBootup = ChannelSel (行 254)
10. if channel: Channel2Index(pAd, channel) → current_channel_index (行 258-263)
11. cntl_scan_request(wdev, &ScanReq) (行 264)
12. return CHANNEL_MONITOR_STRG_SUCCESS (行 265)
```

#### 异常路径

| 条件 | 行为 | 行号 |
|------|------|------|
| `scan_in_run_state()` 返回 TRUE | return FALSE | 231-235 |

---

### 2.5 Channel2Index

| 属性 | 值 |
|------|-----|
| **行号** | 201-214 |
| **原型** | `UCHAR Channel2Index(IN PRTMP_ADAPTER pAd, IN UCHAR channel)` |
| **返回值** | `UCHAR` — 索引或 `-1` (0xFF) |

#### 代码摘要

```
1. pChCtrl = hc_get_channel_ctrl(pAd->hdev_ctrl)
2. for i=0..ChListNum-1:
     if channel == ChList[i].Channel → return i
3. return -1  (0xFF)
```

- 无异常路径 (线性搜索, 找不到返回 -1)

---

### 2.6 TriEventInit / TriEventTableSetEntry / build_trigger_event_table

**条件编译**: `CONFIG_STA_SUPPORT || APCLI_SUPPORT` + `DOT11_N_SUPPORT` + `DOT11N_DRAFT3`

#### TriEventInit (行 275-284)

```c
VOID TriEventInit(RTMP_ADAPTER *pAd) {
    for i=0..MAX_TRIGGER_EVENT: EventA[i].bValid = FALSE
    EventANo = 0
    EventBCountDown = 0
}
```

#### TriEventTableSetEntry (行 286-338)

| 参数 | 说明 |
|------|------|
| `has_ht_cap` | FALSE → Event A (遗留 AP) |
| `pHtCapability->HtCapInfo.Forty_Mhz_Intolerant` | TRUE → Event B (40MHz intolerant) |

**Event A 逻辑**:
```
1. 查重: 已存在相同 Channel+RegClass 的条目 → return 0
2. 插槽: EventANo < MAX_TRIGGER_EVENT:
   - 拷贝 BSSID
   - 设 bValid=TRUE, Channel, RegClass
   - EventANo++
```

**Event B 逻辑**: `EventBCountDown = Dot11BssWidthChanTranDelay`

**返回值**: 始终 0

#### build_trigger_event_table (行 340-375)

```
1. pChCtrl = hc_get_channel_ctrl(pAd->hdev_ctrl)
2. if bBssCoexEnable && channel 在 1-14 范围内 (2.4G):
   - 查找 channel 在 ChList 中的索引
   - 若 bEffectedChannel == TRUE (20/40 coex 受影响信道):
     - PeerBeaconAndProbeRspSanity2 → 解析信标
     - TriEventTableSetEntry → 插入事件表
3. return TRUE
```

---

## 3. 跨文件依赖汇总

### rt_led.c 依赖的外部函数

| 函数 | 定义文件 | 类型 |
|------|----------|------|
| `AndesLedEnhanceOP` | `chip/mcu/andes_mt.c:4962` | MCU 命令: LED 增强控制 |
| `AndesLedGpioMap` | `chip/mcu/andes_mt.c:5190` | MCU 命令: GPIO 映射 |
| `AsicSendCommandToMcu` | `hw_ctrl/cmm_asic.c` | MCU 短命令 (5参数) |
| `RTMP_LED_GPIO_MAP` | `hw_ctrl/hw_ctrl_cmd.c:117` | HW Ctrl 命令: LED GPIO 映射 |
| `hc_get_chip_ops` | `hw_ctrl/hdev_ctrl.c` | 获取芯片操作表指针 |
| `hc_get_hw_band_idx` | `include/hdev_ctrl.h:180` | **宏**: `pAd->band_idx` |
| `HcGetBandByWdev` | `hw_ctrl/hdev_ctrl.c` | wdev → 频段索引 |
| `get_default_wdev` | `common/wdev.c:67` | 获取主 wifi_dev |
| `RTMPSetTimer` / `RTMPCancelTimer` | `common/tmr.c` | 内核定时器管理 |
| `WscSupportWPSLEDMode` | `feature/wps/wsc.c` | WPS LED 模式支持检查 |
| `WscSupportWPSLEDMode10` | `feature/wps/wsc.c` | WPS LED 模式10支持 |
| `WscAPHasSecuritySetting` | `feature/wps/wsc.c` | AP 安全设置检查 |
| `RT28xx_EEPROM_READ16` | 平台层宏 | EEPROM 读取 |
| `AsicNotSupportFunc` | `hw_ctrl/cmm_asic.c` | 不支持回调桩函数 |

### scan_util.c 依赖的外部函数

| 函数 | 定义文件 | 类型 |
|------|----------|------|
| `cntl_scan_request` | `common/fsm/fsm_cntl.c:469` | 扫描请求入队 MLME 状态机 |
| `get_scan_ctrl_by_wdev` | `common/mgmt/mgmt_entrytb.c:2294` | **inline**: `&pAd->ScanCtrl` |
| `get_scan_tab_by_wdev` | `common/mgmt/mgmt_entrytb.c:2299` | **inline**: `&ScanCtrl->ScanTab` |
| `GetStaCfgByWdev` | `common/mgmt/mgmt_entrytb.c:2308` | wdev → STA 配置 |
| `scan_in_run_state` | `common/scan.c:1241` | 扫描状态机是否运行中 |
| `BssTableInit` | `common/scan.c` | BSS 表初始化 |
| `ChannelInfoResetNew` | `common/scan.c` | 信道信息重置 |
| `TakeChannelOpCharge` | `common/cmm_sync.c` | 获取信道操作权 |
| `ReleaseChannelOpChargeByBand` | `common/cmm_sync.c` | 释放信道操作权 |
| `GetCurrentChannelOpOwner` | `common/cmm_sync.c` | 获取当前信道操作者 |
| `HcIsRfSupport` | `hw_ctrl/hdev_ctrl.c` | RF 支持检查 |
| `HcGetBandByWdev` | `hw_ctrl/hdev_ctrl.c` | wdev → 频段 |
| `hc_get_channel_ctrl` | `hw_ctrl/hdev_ctrl.c` | 获取信道控制结构 |
| `PeerBeaconAndProbeRspSanity2` | `common/cmm_sanity.c` | 信标/探测响应解析 |
| `HcGetAutoChCtrl` | `hw_ctrl/hdev_ctrl.c` | 获取自动信道控制 |

---

## 4. 关键结构体类型

### LED 控制相关

```c
// include/rt_led.h:222-240 — LED_CONTROL
typedef struct _LED_CONTROL {
    MCU_LEDCS_STRUC     MCULedCntl;     // LED 模式 (EEPROM 0x3b)
    USHORT              LedAGCfg;       // LED A/G 配置 (EEPROM 0x3c)
    USHORT              LedACTCfg;      // LED ACT 配置 (EEPROM 0x3e)
    USHORT              LedPolarity;    // LED 极性 (EEPROM 0x40)
    UCHAR               LedIndicatorStrength;  // 信号强度指示
    UCHAR               RssiSingalstrengthOffet;
    BOOLEAN             bLedOnScanning;
    UCHAR               LedStatus;
    [MT7915/7990/7992/7993]:
        BOOLEAN             LEDControlTimerRunning;
        RALINK_TIMER_STRUCT LEDControlTimer;
        UINT8               LEDActionType;
        UINT8               LEDIndex;
        UINT8               LEDBand;
        PLED_INIT_TABLE     Led_Init_Ops;     // 当前频段 LED 初始化表
        PLED_INIT_TABLE     Led_WPS_Init_Ops; // WPS LED 初始化表
} LED_CONTROL, *PLED_CONTROL;

// include/mcu/andes_mt.h:163-170 — LED_INIT_TABLE
typedef struct _LED_INIT_TABLE {
    VOID (*gpio_inti_func)(struct _RTMP_ADAPTER *pAd, UINT8 led_index);
    UINT8   band_idx;
    UINT8   led_idx;
    UINT16  map_idx;
    BOOLEAN control_type;
    BOOLEAN is_wps_led;
} LED_INIT_TABLE, *PLED_INIT_TABLE;
```

### 扫描相关

```c
// MLME_SCAN_REQ_STRUCT (定义在相应头文件)
typedef struct _MLME_SCAN_REQ_STRUCT {
    UCHAR   Ssid[MAX_LEN_OF_SSID];
    UCHAR   SsidLen;
    UCHAR   BssType;     // BSS_ANY / BSS_INFRA / BSS_IBSS
    UCHAR   ScanType;    // SCAN_ACTIVE / SCAN_PASSIVE / SCAN_IMPROVED 等
    // ... 其他字段
} MLME_SCAN_REQ_STRUCT;
```

---

## 5. 统计摘要

### rt_led.c

| 项目 | 计数 | 说明 |
|------|------|------|
| 总行数 | 942 | |
| 函数定义 | 16 | 含 1 个空函数 (RTMPStartLEDMode) |
| 条件编译块 | 12 | `LED_CONTROL_SUPPORT`, `MT7990/2/3`, `WSC_INCLUDED`, `CONFIG_ATE` 等 |
| 提前 return 点 | 8 | ATE_ON(1), Status 越界(1), wdev==NULL(1), band 无效(2), pled_table==NULL(1), cur_pled_table==NULL(1) |
| 被调外部函数 | ~18 | 跨越 chip/mcu, hw_ctrl, common, feature/wps 等模块 |
| 循环 | 3 | wdev_list 遍历 (行 363-371), LED 表遍历 (行 586-595, 598-605, 634-638) |
| 锁/同步 | 0 | 无显式锁操作 (IRQL 注释提及 PASSIVE/DISPATCH_LEVEL) |
| 堆分配 | 2+ | `AndesLedEnhanceOP` 中 os_alloc_mem(buf); `AndesLedGpioMap` 中 os_alloc_mem(buf) |
| EXPORT_SYMBOL | 0 | 无导出符号 (内部模块) |

### scan_util.c

| 项目 | 计数 | 说明 |
|------|------|------|
| 总行数 | 380 | |
| 函数定义 | 8 | 含 3 个条件编译函数 (ApSiteSurvey_by_wdev, ApSiteSurveyNew_by_wdev, TriEvent*) |
| 条件编译块 | 10+ | `CONFIG_STA_SUPPORT`, `CONFIG_AP_SUPPORT`, `CONFIG_MAP_SUPPORT`, `WSC_STA_SUPPORT`, `SCAN_SUPPORT`, `OFFCHANNEL_SCAN_FEATURE`, `CON_WPS`, `DOT11_N_SUPPORT`, `DOT11N_DRAFT3` 等 |
| 提前 return 点 | 6 | 扫描进行中(2), wdev==NULL(1), DFS(1), scan_in_run(2), TakeChannelOpCharge(1) |
| 被调外部函数 | ~20 | 跨越 common/fsm, common/scan, hw_ctrl, feature 等模块 |
| 循环 | 5+ | channel 搜索 (行 209-212, 351-354), BSS 表初始化 (行 279-280), 事件表查重 (行 302-309) |
| 锁/同步 | 0 | 无显式锁 |
| EXPORT_SYMBOL | 0 | 无导出符号 |

### 整体追溯路径图

```
[应用/配置层]
    │
    ├── StaSiteSurvey / ApSiteSurvey / ApSiteSurvey_by_wdev (scan_util.c)
    │       └── cntl_scan_request (fsm_cntl.c)
    │               └── MlmeEnqueueWithWdev → RTMP_MLME_HANDLER  [MLME 状态机调度]
    │
    ├── RTMPSetLED (rt_led.c)  [用户/内核入口]
    │       └── RTMPSetLEDStatus (rt_led.c)
    │               ├── get_default_wdev (wdev.c)
    │               ├── AndesLedEnhanceOP (andes_mt.c) → AndesSendCmdMsg → MCU(N9)
    │               ├── HcGetBandByWdev (hdev_ctrl.c)
    │               └── WscSupportWPSLEDMode (wsc.c)
    │
    ├── RTMPInitLEDMode (rt_led.c)  [驱动初始化]
    │       ├── AsicSendCommandToMcu (cmm_asic.c) → MCU 命令
    │       ├── RTMPSetSignalLED (rt_led.c)
    │       ├── LED_WLAN_*_init (rt_led.c)
    │       │       └── RTMP_LED_GPIO_MAP (hw_ctrl_cmd.c) → HW_CTRL_BASIC_ENQ
    │       └── LED_WLAN_WPS_init → ops->wps_led_init [芯片回调]
    │
    └── rtmp_control_led_cmd (rt_led.c)  [WPS 定时控制]
            ├── AndesLedEnhanceOP (andes_mt.c)
            ├── wps_led_control → ops->wps_led_control [芯片回调]
            └── RTMPSetTimer / RTMPCancelTimer (tmr.c)
```

---

*追溯完成。两条文件中均无 EXPORT_SYMBOL, 无显式锁, 错误路径均前置 return。rt_led.c 的核心是向 N9 MCU 发送 LED 控制命令, scan_util.c 的核心是向 MLME 状态机入队扫描请求。*
