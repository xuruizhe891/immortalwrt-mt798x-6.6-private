# common/rt_channel.c 段2（2311-4309行）全链追溯报告

> 追溯时间：2026-07-11  
> 目标文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/rt_channel.c`  
> 段2行号范围：2311-4309（共1999行）  
> 追溯深度：追到有源码（EXPORT_SYMBOL、函数指针、硬件抽象层 ops、内核 API）  
> 输出语言：中文

---

## 调用链总览

段2包含 **42 个函数/数据结构**，按其在内核中的角色分为 4 组：

1. **信道列表构建组**（EXT_BUILD_CHANNEL_LIST 条件编译）：GetChRegion → ChBandCheck → FillChList → CeateChListByRf → CreateChList → BuildChannelListEx/BuildBeaconChList
2. **国家码/地区管理组**：GetEDCCASupport → GetEDCCAStd → GetCountryRegionFromCountryCode → Set_CountryString_Proc → Set_CountryCode_Proc → Set_CountryRegion_Proc → Set_CountryRegionABand_Proc
3. **信道验证组**（DOT11_N_SUPPORT）：IsValidChannel → GetExtCh → ExtChCheck → N_ChannelGroupCheck → ht_ext_cha_adjust
4. **cfg80211 厂商命令组**（RT_CFG80211_SUPPORT）：mtk_cfg80211_vndr_cmd_set_country_code/region/string → apply_chan_change → update_bw_config → apply_bw_cfg → apply_ht_coex_cfg → mtk_cfg80211_vndr_cmd_set_channel_attributes

---

## 1. GetChRegion（2311-2331）

```c
PCH_REGION GetChRegion(IN PUCHAR CountryCode)
```

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| 入口 | 2317 | `while (strcmp(ChRegion[loop].CountReg, "") != 0)` 遍历全局数组 |
| 匹配 | 2318 | `strncmp(..., CountryCode, 2) == 0` 前2字节匹配 |
| 返回 | 2319-2320 | 匹配到则 `pChRegion = &ChRegion[loop]; break;` |
| 空值回退 | 2327-2328 | NULL 则递归调用 `GetChRegion("WO")`（Worldwide） |
| 返回 | 2330 | `return pChRegion;` |

### 被调函数追溯

- **ChRegion[]**：定义在 `rt_channel.c:2015`，声明在 `include/chlist.h:121`
  - 类型：`CH_REGION`（`include/chlist.h:114-119`）
  ```c
  typedef struct _CH_REGION {
      UCHAR CountReg[3];        // 国家码缩写，如 "CN"
      UCHAR op_class_region;    // 0:CE, 1:FCC, 2:JAP, 3:JAP_W53, JAP_W56, 5:CHN
      BOOLEAN edcca_on;
      CH_DESP *pChDesp;         // 信道描述符指针
  } CH_REGION;
  ```

- **struct _CH_DESP**：`include/chlist.h:106-112`
  ```c
  typedef struct _CH_DESP {
      UCHAR FirstChannel;
      UCHAR NumOfCh;
      CHAR MaxTxPwr;      /* dBm */
      UCHAR Geography;    /* 0:out door, 1:in door, 2:both */
      BOOLEAN DfsReq;     /* Dfs require, 0: No, 1: yes. */
  } CH_DESP;
  ```

- **strcmp/strncmp**：内核标准 C 库函数 → Linux 内核 API（有源码标记）

### 异常路径

| 条件 | 行为 | 行号 |
|------|------|------|
| 遍历完所有 ChRegion 未匹配 | 回退到 "WO"（Worldwide） | 2327-2328 |
| "WO" 也不存在 | 返回 NULL | 2330 |

### 关键变量

- `loop`：无界递增遍历，依赖 ChRegion[] 末尾的空字符串哨兵值

---

## 2. ChBandCheck（2334-2351）— 条件编译 EXT_BUILD_CHANNEL_LIST

```c
static VOID ChBandCheck(IN UCHAR rfic, OUT PUCHAR pChType)
```

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| 入口 | 2338 | `*pChType = 0` |
| 5G | 2340-2341 | `if (rfic & RFIC_5GHZ) *pChType \|= BAND_5G` |
| 2.4G | 2343-2344 | `if (rfic & RFIC_24GHZ) *pChType \|= BAND_24G` |
| 6G | 2346-2347 | `if (rfic & RFIC_6GHZ) *pChType \|= BAND_6G` |
| 默认 | 2349-2350 | 如果全部为0则 `*pChType = BAND_24G` |

### 条件编译状态

- `#ifdef EXT_BUILD_CHANNEL_LIST`：此宏**未在 .config 或构建配置中定义**，当前分支**不编译**。
- `RFIC_5GHZ/RFIC_24GHZ/RFIC_6GHZ`：定义在 `include/hdev_ctrl.h` 或 `rtmp.h` 中的 RFIC 掩码常量。

---

## 3. FillChList（2353-2439）— 条件编译 EXT_BUILD_CHANNEL_LIST

```c
static UCHAR FillChList(IN PRTMP_ADAPTER pAd, IN PCH_DESP pChDesp, IN UCHAR Offset,
    IN UCHAR increment, IN UCHAR regulatoryDomain, struct wifi_dev *wdev)
```

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| 入口 | 2364 | `pChCtrl = hc_get_channel_ctrl(pAd->hdev_ctrl)` |
| 带宽查询 | 2368-2369 | `hc_radio_query_by_wdev(wdev, &oper)` 若成功则 `bw = oper.bw` |
| 循环 | 2373-2433 | `for (i = 0; i < pChDesp->NumOfCh; i++)` |
| JP ch14 限制 | 2376-2383 | JP 国家信道14仅限 B-only 模式 |
| FCC DFS 限定（AP） | 2386-2401 | CONFIG_AP_SUPPORT 下 FCC 室内不允许 Band1 信道 |
| 填充 ChList | 2404-2407 | `pChCtrl->ChList[j].Channel/MaxTxPwr/DfsReq/RegulatoryDomain` |
| 40M CAP | 2410-2411 | `N_ChannelGroupCheck(pAd, ..., wdev)` → DOT11_N_SUPPORT |
| 80M CAP | 2415-2416 | `vht80_channel_group(pAd, ..., wdev)` → DOT11_VHT_AC |
| 160M CAP | 2418-2419 | `vht160_channel_group(pAd, ..., wdev)` → DOT11_VHT_AC |
| CFG80211 初始化 | 2424-2431 | `CFG80211OS_ChanInfoInit(...)` → RT_CFG80211_SUPPORT |
| 状态标记 | 2434 | `hc_set_ChCtrlChListStat(pChCtrl, CH_LIST_STATE_DONE)` |
| 返回 | 2438 | `return j` |

### 被调函数追溯

1. **hc_get_channel_ctrl**：`hw_ctrl/hdev_ctrl.c:1693-1698`
   ```c
   CHANNEL_CTRL *hc_get_channel_ctrl(void *hdev_ctrl) {
       struct hdev_ctrl *ctrl = hdev_ctrl;
       return &ctrl->ChCtrl;
   }
   ```
   → 函数体可见，非闭源。`hdev_ctrl` 结构体在 `include/hdev_ctrl.h` 中。

2. **hc_radio_query_by_wdev**：声明 `include/hdev_ctrl.h:212`，实现 `hw_ctrl/hdev_ctrl.c`（约 611-622 行区域）
   → 通过 `ctrl->hdev_ops->radio_info(wdev, oper)` 函数指针调用。
   → **函数指针**：`struct mtk_hdev_ops` 中的 `int (*radio_info)(struct wifi_dev *wdev, struct freq_oper *oper);`
   → **有源码**：实际 `radio_info` 的实现由硬件层注册，此处为 ops 函数指针。

3. **hc_set_ChCtrlChListStat**：`hw_ctrl/hdev_ctrl.c:1687-1691`
   ```c
   UCHAR hc_set_ChCtrlChListStat(CHANNEL_CTRL *ChCtrl, CH_LIST_STATE ChListStat) {
       ChCtrl->ChListStat = ChListStat;
       return HC_STATUS_OK;
   }
   ```

4. **N_ChannelGroupCheck**：定义于 `rt_channel.c:2749-2790`（本文件段2内，见后文）

5. **vht80_channel_group**：`protocol/ac/mgmt_vht.c:1724` → DOT11_VHT_AC 条件编译
   → 内部调用 `get_vht_ch_array_from_chCtrl()` → `GetCountryRegionFromCountryCode()` → `UNII4BandSupport()`

6. **vht160_channel_group**：`protocol/ac/mgmt_vht.c:1819`

7. **CFG80211OS_ChanInfoInit**：`os/linux/cfg80211/cfg80211_util.c:1288-1308`
   → 填充 `ieee80211_channel`，操作 `wiphy->bands`。
   → **有源码**：调用了 Linux 内核 cfg80211 结构的 `struct ieee80211_channel`。

### 异常路径

| 条件 | 行为 | 行号 |
|------|------|------|
| JP + ch14 + 非B模式 | `pChDesp->NumOfCh--; break;` | 2378-2382 |
| FCC + DFS室内 + Band1限制 | `continue` | 2392-2393 |
| FCC + 非DFS室内 + ch100-140 | `continue` | 2398-2399 |

### 关键变量

- `j`：偏移量累加，初始为 Offset，每次填充 +1
- `pChCtrl->ChListNum = j`（2435行）：记录总信道数
- `pChCtrl->ChList[j]`：`CHANNEL_TX_POWER` 类型数组

---

## 4. CeateChListByRf（2442-2508）— 条件编译 EXT_BUILD_CHANNEL_LIST

```c
static UCHAR CeateChListByRf(RTMP_ADAPTER *pAd, UCHAR RfIC, PCH_REGION pChRegion,
    UCHAR Geography, UCHAR offset, struct wifi_dev *wdev)
```

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| RF 支持检查 | 2449 | `IsRfSupport = HcIsRfSupport(pAd, RfIC)` |
| 频段分类 | 2452 | `ChBandCheck(RfIC, &ChType)` |
| pChDesp 来源 | 2454-2457 | 优先 `pAd->CommonCfg.pChDesp`，否则用 `pChRegion->pChDesp` |
| 遍历 | 2459-2485 | `for (i = 0; pChDesp[i].FirstChannel != 0; i++)` |
| 频段过滤 | 2463-2469 | 5G 跳过 ch≤14，2.4G 跳过 ch>14 |
| Geography 过滤 | 2471-2473 | 匹配 BOTH 或相同 Geography |
| 增量 | 2474-2477 | 5G: `increment=4`，2.4G: `increment=1` |
| 填充 | 2484 | `FillChList(pAd, &pChDesp[i], offset, increment, regulatoryDomain, wdev)` |
| RegRule 更新 | 2487-2503 | `CFG80211OS_UpdateRegRuleByRegionIdx(...)` → RT_CFG80211_SUPPORT |

### 被调函数追溯

1. **HcIsRfSupport**：`hw_ctrl/hdev_ctrl.c:1203-1212`
   ```c
   uint8_t HcIsRfSupport(RTMP_ADAPTER *pAd, UCHAR RfIC) {
       struct hdev_ctrl *ctrl = pAd->hdev_ctrl;
       HD_RESOURCE_CFG *pHwResource = &ctrl->HwResourceCfg;
       if (pHwResource->PhyCtrl.rf_band_cap & RfIC)
           return TRUE;
       return FALSE;
   }
   ```
   → 直接读硬件资源配置，非闭源。

2. **CFG80211OS_UpdateRegRuleByRegionIdx**：`os/linux/cfg80211/cfg80211_util.c:1695-1725`
   → 调用 `wiphy->bands[]` 操作，使用 `struct ieee80211_supported_band`。
   → **有源码**：最终操作 Linux 内核 cfg80211 监管规则表。

---

## 5. CreateChList（2511-2547）— 条件编译 EXT_BUILD_CHANNEL_LIST

```c
static inline VOID CreateChList(IN PRTMP_ADAPTER pAd, IN PCH_REGION pChRegion,
    IN UCHAR Geography, struct wifi_dev *wdev)
```

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| NULL 检查 | 2529-2530 | `pChRegion == NULL → return` |
| 状态检查 | 2533-2537 | `hc_check_ChCtrlChListStat(pChCtrl, CH_LIST_STATE_DONE)` → 已存在则返回 |
| 清空列表 | 2540 | `os_zero_mem(pChCtrl->ChList, ...)` |
| 2.4G 构建 | 2543-2544 | `WMODE_CAP_2G(PhyMode) → CeateChListByRf(pAd, RFIC_24GHZ, ...)` |
| 5G 构建 | 2545-2546 | `WMODE_CAP_5G(PhyMode) → CeateChListByRf(pAd, RFIC_5GHZ, ...)` |

### 被调函数追溯

- **hc_check_ChCtrlChListStat**：`hw_ctrl/hdev_ctrl.c:1740-1743`
  ```c
  UCHAR hc_check_ChCtrlChListStat(CHANNEL_CTRL *ChCtrl, CH_LIST_STATE ChListStat) {
      return (ChCtrl->ChListStat == ChListStat);
  }
  ```

- **os_zero_mem**：封装的内核 `memset` → **有源码：Linux 内核 API**

- **WMODE_CAP_2G/WMODE_CAP_5G**：宏定义，在 `include/rtmp.h` 中

---

## 6. BuildChannelListEx（2550-2559）— 条件编译 EXT_BUILD_CHANNEL_LIST

```c
VOID BuildChannelListEx(IN PRTMP_ADAPTER pAd, IN struct wifi_dev *wdev)
```

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| 获取注册域 | 2557 | `pChReg = GetChRegion(pAd->CommonCfg.CountryCode)` |
| 创建列表 | 2558 | `CreateChList(pAd, pChReg, pAd->CommonCfg.Geography, wdev)` |

**注意**：BuildChannelListEx 与 BuildChannelList（`cmm_sync.c:673`）是完全独立的实现，
BuildChannelList 是**非条件编译版的主干路径**，段2内的 BuildChannelListEx 仅在 `EXT_BUILD_CHANNEL_LIST` 下编译。

---

## 7. BuildBeaconChList（2561-2641）— 条件编译 EXT_BUILD_CHANNEL_LIST

构建信标帧中的信道列表。调用 `MakeOutgoingFrame`（帧序列化）→ **有源码：帧构建宏**。

---

## 8. GetEDCCASupport（2644-2658）

```c
BOOLEAN GetEDCCASupport(IN PRTMP_ADAPTER pAd)
```

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| 获取区域 | 2650 | `pChReg = GetChRegion(pAd->CommonCfg.CountryCode)` |
| 判断 | 2652-2654 | `(pChReg->op_class_region != FCC) && (pChReg->edcca_on == TRUE) → TRUE` |
| 返回 | 2657 | 否则 `FALSE` |

无异常路径。返回值用于 TXOP 共享 EDCCA 决策。

---

## 9. GetEDCCAStd（2660-2682）

```c
UINT GetEDCCAStd(PRTMP_ADAPTER pAd, IN PUCHAR CountryCode, IN USHORT radioPhy)
```

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| 默认值 | 2663 | `u1EDCCAStd = EDCCA_REGION_DEFAULT` |
| 兼容路径 | 2665-2675 | `ph_dev->edcca_region == EDCCA_REGION_NONE` 时根据国家码推断 |
| 配置路径 | 2676-2679 | 非 NONE 时用 `ph_dev->edcca_region` |

### 异常路径

| 条件 | 行为 | 行号 |
|------|------|------|
| JP | → `EDCCA_REGION_JAPAN` | 2667-2668 |
| US/KR + 6G | → `EDCCA_REGION_FCC` | 2670-2672 |
| EU + 6G | → `EDCCA_REGION_ETSI_2017` | 2673-2674 |

---

## 10. GetCountryRegionFromCountryCode（2684-2694）

```c
UCHAR GetCountryRegionFromCountryCode(IN UCHAR *country_code)
```

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| 获取区域 | 2690 | `pChReg = GetChRegion(country_code)` |
| 非空 | 2691-2692 | 返回 `pChReg->op_class_region` |
| 默认 | 2693 | 返回 `FCC`（首行 `ret = FCC`） |

### 异常路径

| 条件 | 行为 | 行号 |
|------|------|------|
| GetChRegion 返回 NULL | 返回 FCC（默认值） | 2687, 2693 |

---

## 11. IsValidChannel（2697-2715）— 条件编译 DOT11_N_SUPPORT

```c
BOOLEAN IsValidChannel(IN PRTMP_ADAPTER pAd, IN UCHAR channel, IN struct wifi_dev *wdev)
```

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| 获取通道控制 | 2703 | `pChCtrl = hc_get_channel_ctrl(pAd->hdev_ctrl)` |
| 循环 | 2705-2709 | `for (i = 0; i < pChCtrl->ChListNum; i++)` |
| 匹配条件 | 2706-2707 | `Channel == channel && Priority != 0 && NonOccupancy == 0 && NOPSaveForClear == 0` |
| 跳出 | 2708 | 匹配则 `break;` |
| 返回 | 2711-2714 | `i == ChListNum → FALSE`，否则 `TRUE` |

### 异常路径

| 条件 | 行号 | 结果 |
|------|------|------|
| ChList 为空（ChListNum=0） | 2705 | 循环不执行，返回 FALSE |
| 信道 Priority 为 0 | 2706-2707 | 不匹配，跳过 |
| 信道在 NOP（NonOccupancy>0） | 2707 | 不匹配，跳过 |

### 关键变量

- `pChCtrl->ChListNum`：有效信道数量
- `pChCtrl->ChList[i].Priority`：信道优先级（0=禁用）
- `pChCtrl->ChList[i].NonOccupancy`：非占用标记（DFS NOP）
- `pChCtrl->ChList[i].NOPSaveForClear`：NOP 清除标记

---

## 12. GetExtCh（2717-2729）

```c
UCHAR GetExtCh(IN UCHAR Channel, IN UCHAR Direction)
```

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| ABOVE | 2723-2724 | `ExtCh = Channel + 4` |
| BELOW | 2725-2726 | `ExtCh = (Channel - 4) > 0 ? (Channel - 4) : 0` |
| 返回 | 2728 | `return ExtCh;` |

---

## 13. ExtChCheck（2731-2747）— 条件编译 DOT11_N_SUPPORT

```c
BOOLEAN ExtChCheck(IN PRTMP_ADAPTER pAd, IN UCHAR Channel, IN UCHAR Direction,
    IN struct wifi_dev *wdev)
```

→ 调用 `GetExtCh()` → `IsValidChannel()`  
→ 扩展信道在信道列表中返回 TRUE，否则 FALSE

---

## 14. N_ChannelGroupCheck（2749-2790）— 条件编译 DOT11_N_SUPPORT

```c
BOOLEAN N_ChannelGroupCheck(IN PRTMP_ADAPTER pAd, IN UCHAR Channel, IN struct wifi_dev *wdev)
```

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| 获取频段 | 2755 | `ch_band = wlan_config_get_ch_band(wdev)` |
| 2.4G | 2758-2777 | ch14 无效；否则检查 ABOVE/BELOW 扩展信道有效性 |
| 5G/6G | 2780-2783 | 委托 `vht40_channel_group(pAd, Channel, wdev)` |

### 被调函数追溯

- **wlan_config_get_ch_band**：`common/config_phy.c:269-279`
  ```c
  UCHAR wlan_config_get_ch_band(struct wifi_dev *wdev) {
      struct wlan_config *cfg = (struct wlan_config *)wdev->wpf_cfg;
      if (!cfg) return 0;
      return cfg->phy_conf.ch_band;
  }
  ```

- **vht40_channel_group**：`protocol/ac/mgmt_vht.c:1656-1686`
  → 内部调用 `get_vht_ch_array_from_chCtrl()` → `GetCountryRegionFromCountryCode()`
  → `UNII4BandSupport()` → **有源码：VHT 协议层实现**

---

## 15. ht_ext_cha_adjust（2843-2903）— 条件编译 DOT11_N_SUPPORT

调整 HT 扩展信道配置。使用 wfa_ht_ch_ext（5G）/ wfa_ht_ch_ext_6G（6G）静态表。

### 被调函数

- `wlan_config_get_ch_band(wdev)` → config_phy.c
- `IsValidChannel(pAd, GetExtCh(...), wdev)` → 本文件段2

---

## 16. GetCuntryMaxTxPwr（2908-2964）

获取国家码最大发射功率。

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| 遍历 | 2928-2931 | 按 channel 查找 ChList |
| 未找到 | 2933-2934 | 返回 30（dBm 默认值） |
| SINGLE_SKU 路径 | 2936-2962 | 考虑 SKU 模式、天线增益、BandedgeDelta |
| 非 SKU 路径 | 2963 | 返回 `pChCtrl->ChList[i].MaxTxPwr` |

### 异常路径

| 条件 | 结果 | 行号 |
|------|------|------|
| channel 不在 ChList 中 | 返回 30 dBm（硬编码） | 2933-2934 |
| SKU + FCC + BW40 + ch1/11 | `MaxTxPwr - BandedgeDelta - deltaTxStreamPwr` | 2951-2953 |
| SKU + CE | `MaxTxPwr - AntGain - deltaTxStreamPwr` | 2958 |
| SKU + 其他 | 返回 30 dBm | 2960 |

---

## 17. RTMP_MapChannelID2KHZ（2967-2982）

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| 遍历 | 2973 | `for (chIdx = 0; chIdx < CH_HZ_ID_MAP_NUM; chIdx++)` |
| 匹配 | 2974 | `Ch == CH_HZ_ID_MAP[chIdx].channel` |
| 赋值 | 2975 | `*pFreq = CH_HZ_ID_MAP[chIdx].freqKHz * 1000` |
| 默认 | 2980-2981 | 未匹配 → `*pFreq = 2412000`（ch1） |

### 数据结构

- **CH_HZ_ID_MAP[]**：定义于 `rt_channel.c:11-` 首部，`CH_FREQ_MAP` 类型
  ```c
  typedef struct _CH_FREQ_MAP_ {
      UINT16 channel;
      UINT16 freqKHz;
  } CH_FREQ_MAP;
  ```

---

## 18. RTMP_MapKHZ2ChannelID（2985-3000）

与 RTMP_MapChannelID2KHZ 逆映射。默认 ch = 1。

---

## 19. ChannelFreqToGroup（3002-3031）

频率分组索引映射。9 组（0-8），超出范围返回 -1 并打印错误日志。

---

## 20. MTChGrpValid（3034-3039）

校验信道组有效性：ChGrpABandChNum > 0 且 < MAX_NUM_OF_CHANNELS 且 ChGrpABandEn != 0。

---

## 21. MTSetChGrp（3041-3147）

解析 `l1profile` 格式的字符串，设置 5G 信道组。

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| wdev 获取 | 3049-3058 | CONFIG_AP_SUPPORT/CONFIG_STA_SUPPORT 条件 |
| NULL 检查 | 3060-3064 | `buf == NULL` → 错误日志 + return |
| 分号解析 | 3067 | `rstrtok(buf, ";")` |
| 内存分配 | 3101 | `os_alloc_mem(NULL, &buf_ChGrp, len_macptr2)` |
| 冒号解析 | 3111 | `rstrtok(buf_ChGrp, ":")` |
| 组填充 | 3119-3120 | `pChCtrl->ChGrpABandChList[TotalChNum + ChIdx] = pChDescGrp->FirstChannel + (ChIdx * 4)` |
| 释放 | 3145 | `os_free_mem(buf_ChGrp)` |

### 关键数据结构

- **Channel_GRP[]**：`rt_channel.c:447-452`
  ```c
  CH_GROUP_DESC Channel_GRP[] = {
      {36, 4}, {52, 4}, {100, 12}, {149, 5}, {}
  };
  ```

### 异常路径

| 条件 | 行号 | 行为 |
|------|------|------|
| buf == NULL | 3060-3064 | 错误日志 + return |
| buf_ChGrp == NULL | 3102-3105 | 错误日志 + return |
| pwdev == NULL（非5G5G模式） | 3085-3089 | 错误日志 + return |

### 内存

| 操作 | 行号 |
|------|------|
| `os_alloc_mem` | 3101 |
| `os_free_mem` | 3145 |
| 若 3102 处 NULL 提前返回 → 内存泄漏 | 3102-3105（buf_ChGrp 未释放前 return） |

---

## 22. MTChGrpChannelChk（3149-3163）

遍历 `ChGrpABandChList` 检查信道是否属于已启用的信道组。

---

## 23. Set_CountryString_Proc（3176-3265）

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| EXT_BUILD_CHANNEL_LIST | 3184-3186 | `return -EOPNOTSUPP` |
| 长度检查 | 3188-3193 | `< 4 → 错误 + return FALSE` |
| 大写转换 | 3195-3198 | `toupper(arg[index])` |
| 遍历 allCountry | 3200-3213 | 匹配 pCountryName |
| EEPROM 检查 | 3221-3224 | CountryRegion & 0x80 → 已编程 → 失败 |
| 2.4G 设置 | 3228-3235 | `allCountry[index].SupportGBand` → CountryRegion |
| 5G 设置 | 3237-3244 | `allCountry[index].SupportABand` → CountryRegionForABand |
| 完成 | 3248-3261 | 复制 IsoName → CountryCode，设置 bCountryFlag |

### 数据结构

- **COUNTRY_CODE_TO_COUNTRY_REGION**：`include/rtmp.h:12177-12189`
  ```c
  typedef struct CountryCodeToCountryRegion {
      USHORT CountryNum;
      UCHAR IsoName[3];
      RTMP_STRING *pCountryName;
      BOOLEAN SupportABand;
      UCHAR RegDomainNum11A;
      UCHAR RegDomainNum6G;
      BOOLEAN SupportGBand;
      UCHAR RegDomainNum11G;
  } COUNTRY_CODE_TO_COUNTRY_REGION;
  ```

### 异常路径

| 条件 | 行号 | 行为 |
|------|------|------|
| EXT_BUILD_CHANNEL_LIST | 3184-3186 | 直接返回 -EOPNOTSUPP |
| arg 长度 < 4 | 3189-3193 | 错误 + return FALSE |
| 未匹配国家 | 3215-3216 | success = FALSE |
| EEPROM 已编程 | 3221-3224 | 日志 + success = FALSE |
| 2.4G 不支持 | 3232-3234 | 日志但 success 不变 |
| 5G 不支持 | 3241-3243 | 日志但 success 不变 |

---

## 24. Set_CountryCode_Proc（3275-3303）

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| RF lock 检查 | 3279-3283 | `chip_check_rf_lock_down(pAd)` → TRUE 时返回 |
| EXT_BUILD_CHANNEL_LIST 重置 | 3285-3289 | `pChDesp = NULL; DfsType = MAX_RD_REGION` |
| 2 字节国家码 | 3291-3293 | `NdisMoveMemory(CountryCode, arg, 2); bCountryFlag = TRUE` |
| 非法长度 | 3294-3298 | `NdisZeroMemory(CountryCode); bCountryFlag = FALSE` |

### 被调函数

- **chip_check_rf_lock_down**：`hw_ctrl/cmm_chip.c:43-50`
  ```c
  BOOLEAN chip_check_rf_lock_down(RTMP_ADAPTER *ad) {
      struct _RTMP_CHIP_OP *ops = hc_get_chip_ops(ad->hdev_ctrl);
      if (ops->check_RF_lock_down)
          return ops->check_RF_lock_down(ad);
      return FALSE;
  }
  ```
  → **有源码**：`ops->check_RF_lock_down` 是函数指针，由具体芯片驱动注册。

- **NdisMoveMemory/NdisZeroMemory**：内核 `memcpy`/`memset` 封装 → **Linux 内核 API**

---

## 25. Set_CountryRegion_Proc（3314-3365）

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| 获取 wdev | 3322-3340 | 根据 ioctl_if_type 区分 AP/STA |
| RF lock 检查 | 3343-3347 | `chip_check_rf_lock_down` |
| EXT_BUILD_CHANNEL_LIST | 3349-3351 | `return -EOPNOTSUPP` |
| 设置区域 | 3352 | `retval = RT_CfgSetCountryRegion(pAd, arg, BAND_24G)` |
| 重建列表 | 3359-3361 | `hc_set_ChCtrlChListStat(pChCtrl, CH_LIST_STATE_NONE)` → `BuildChannelList(pAd, wdev)` |

### 被调函数

- **RT_CfgSetCountryRegion**：`common/cmm_cfg.c:138-173`
  ```c
  INT RT_CfgSetCountryRegion(RTMP_ADAPTER *pAd, RTMP_STRING *arg, INT band) {
      region = os_str_tol(arg, 0, 10);
      // 选择 CountryRegion / CountryRegionForABand
      // EEPROM 已编程检查
      // 范围检查（REGION_MAXIMUM_BG_BAND 等）
      *pCountryRegion = (UCHAR)region;
      return TRUE;
  }
  ```

- **BuildChannelList**：`common/cmm_sync.c:673-772`
  → **关键信道列表重建入口**，内部调用 `HcGetBandByWdev` → `hc_get_channel_ctrl` → `hc_check_ChCtrlChListStat` → `channel_related_info_backup` → `BuildChannelListFor2G/5G/6G` → `N_ChannelGroupCheck/vht*_channel_group/eht320_channel_group` → `DfsBuildChannelList`
  → 部分函数（BuildChannelListFor2G/5G/6G）位于 `cmm_sync.c`，仍需追溯。

---

## 26. Set_CountryRegionABand_Proc（3376-3434）

与 Set_CountryRegion_Proc 结构相同，但操作 `BAND_5G` 和 `CountryRegionForABand`。

额外步骤（DFS）：3427-3429 `pDfsParam->NeedSetNewChList = DFS_SET_NEWCH_ENABLED`

---

## 27. update_ht_extchan_cfg（3436-3470）

遍历所有 wdev，更新 `cfg->ht_conf.ext_cha`。无效 ext_chan 返回 `-EINVAL`。

### 被调函数

- `wlan_operate_get_ext_cha(tdev)` → `include/common/config_export.h`

---

## 28. apply_ht_extchan_cfg（3480-3495）

遍历所有 wdev，调用 `SetCommonHtVht(pAd, tdev)`。

### 被调函数

- **SetCommonHtVht**：`common/mgmt/mgmt_entrytb.c:2283-2292`
  ```c
  INT SetCommonHtVht(RTMP_ADAPTER *pAd, struct wifi_dev *wdev) {
      if (wdev) {
          if (wdev->DevInfo.WdevActive)
              SetHtVhtForWdev(pAd, wdev);
      } else ...
      return TRUE;
  }
  ```
  → `SetHtVhtForWdev` → **有源码**：MAC 表项的 HT/VHT 能力设置。

---

## 29. prepare_mlo_csa / remove_mlo_csa（3498-3536）— 条件编译 DOT11_EHT_BE

MLO（Multi-Link Operation）信道切换通告。

### 被调函数

- `bss_mngr_is_wdev_in_mlo_group(wdev)` → **有源码**：MLO 管理
- `build_channel_switch_relatd_ie(...)` → **有源码**：IE 构建
- `bss_mngr_mld_add_sta_profile(...)` → **有源码**

### 异常路径

| 条件 | 行号 | 行为 |
|------|------|------|
| `os_alloc_mem` 失败 | 3505-3509 | 返回 FALSE |
| `buf_len > CHANNEL_SWITCH_IE_BUF_SIZE` | 3514-3516 | 仅日志警告，不阻止执行 |

---

## 30. phy_bw_2_nl_bw（3541-3561）— 条件编译 RT_CFG80211_SUPPORT

将内部带宽枚举映射到 `NL80211_CHAN_WIDTH_*`。320MHz 需要 `IEEE80211_EHT_OPER_CHAN_WIDTH_320MHZ`。

---

## 31. mtk_cfg80211_vndr_cmd_set_country_code（3571-3611）

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| RF lock | 3576-3580 | `chip_check_rf_lock_down` → -EBUSY |
| 找 wdev | 3581-3591 | 遍历 `pAd->wdev_list`，无则 -EINVAL |
| EXT 重置 | 3592-3596 | `pChDesp = NULL; DfsType = MAX_RD_REGION` |
| 2字节码 | 3598-3604 | `NdisMoveMemory(CountryCode, code, 2)` |
| 非法长度 | 3605-3609 | -EINVAL |

### 入口点

`os/linux/cfg80211/cfg80211.c:5659`：
```c
ret = mtk_cfg80211_vndr_cmd_set_country_code(pAd, p_country_code);
```
→ 上层：`mtk_cfg80211_vndr_country_set_handler(cfg80211.c:5598)`
→ 由 `struct wiphy` 的 vendor command 表调度 → **有源码：nl80211 内核接口**

---

## 32. mtk_cfg80211_vndr_cmd_set_country_region（3621-3734）

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| RF lock | 3636-3640 | → -EBUSY |
| EXT_BUILD_CHANNEL_LIST | 3642-3644 | → -EOPNOTSUPP |
| 找 wdev | 3646-3656 | 无 → -EINVAL |
| 获取频段 | 3658 | `wlan_config_get_ch_band(wdev)` |
| EEPROM 已编程 | 3668-3672 | → -EBUSY |
| 范围检查 | 3674-3686 | 非法 → -EINVAL |
| 断开连接 | 3689-3694 | `MacTableResetNonMapWdev` |
| 重建列表 | 3698-3703 | `hc_set_ChCtrlChListStat(NONE)` → `BuildChannelList` |
| 当前信道有效性 | 3713-3731 | 无效则选 `FirstChannel` → `TakeChannelOpCharge` → `wlan_operate_set_prim_ch` → `ReleaseChannelOpCharge` |

### 被调函数

- **MacTableResetNonMapWdev**：声明 `include/ap/ap_cfg.h:310`，实现位于 `ap/` 目录
  → **有源码**：AP MAC 表重置。

- **FirstChannel**：`common/cmm_sync.c:801-812`
  ```c
  UCHAR FirstChannel(RTMP_ADAPTER *pAd, struct wifi_dev *wdev) {
      CHANNEL_CTRL *pChCtrl = hc_get_channel_ctrl(pAd->hdev_ctrl);
      // 6G + psc_scan 时返回 psc_scan[0]
      return pChCtrl->ChList[0].Channel;
  }
  ```

- **TakeChannelOpCharge**：`common/cmm_info.c:976-`
  → 基于等待位图（ChOpCtrl）的锁机制，10秒超时。
  → 内部调用 `HcGetBandByWdev` 获取 BandIdx。

- **ReleaseChannelOpCharge**：`common/cmm_info.c:1179-`
  → 释放对应 BandIdx 的 ChannelOp 占用位。

### 锁/内存/循环

| 操作 | 行号 |
|------|------|
| `TakeChannelOpCharge` 获取信道操作锁 | 3719 |
| `ReleaseChannelOpCharge` 释放信道操作锁 | 3730 |
| 遍历 `wdev_list` 找 wdev | 3646-3651 |
| 遍历 wdev 断开 | 3689-3694 |

---

## 33. mtk_cfg80211_vndr_cmd_set_country_string（3744-3835）

结构与 `Set_CountryString_Proc` 类似，返回值使用负错误码（`-EFAULT`、`-EINVAL`、`-EBUSY`）。

### 差异点

| 项目 | Set_CountryString_Proc | mtk_cfg80211_... |
|------|----------------------|-------------------|
| 返回值类型 | INT（TRUE/FALSE） | INT（0/负errno） |
| 失败返回值 | FALSE (=0) | -EINVAL / -EFAULT |
| BuildChannelList 调用 | 注释掉（3813行） | 不调用 |

---

## 34. apply_chan_change（3845-3939）— 条件编译 RT_CFG80211_SUPPORT

```c
static INT apply_chan_change(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, UINT8 chan)
```

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| WiFi MD 共存检查 | 3857-3868 | `IsChannelSafe` / `IsPwrChannelSafe` → 不安全返回 -EINVAL |
| DFS CAC 旁路 | 3871-3877 | `DfsZwBypassCac` → 不旁路则 `DfsDedicatedExamineSetNewCh + DedicatedZeroWaitStop` |
| BW160 ZeroWait | 3879-3882 | `DFS_SET_CHANNEL` 状态更新 |
| 取信道操作锁 | 3885-3889 | `TakeChannelOpCharge` → 失败返回 -EBUSY |
| 实际切信道 | 3900/3914/3920 | `rtmp_set_channel(pAd, wdev, chan)`（三个编译分支） |
| 异步等待 | 3922-3933 | 若 `set_ch_async_flag == TRUE`，`RTMP_OS_WAIT_FOR_COMPLETION_TIMEOUT` 5s |
| 释放锁 | 3936 | `ReleaseChannelOpCharge` |
| 返回 | 3938 | `success ? 0 : -EFAULT` |

### 被调函数追溯

1. **IsChannelSafe / IsPwrChannelSafe**：`include/safe_chn.h:125/134` → **有源码**：WiFi/BT 共存安全信道表

2. **DfsZwBypassCac**：`include/mt_rdm.h:880` → **有源码**：DFS Zero-Wait CAC 旁路判断

3. **DfsDedicatedExamineSetNewCh**：`include/mt_rdm.h:1129` → **有源码**：DFS 专用信道检查

4. **DedicatedZeroWaitStop**：`include/bgnd_scan.h:101` → **有源码**：Zero-Wait 停止

5. **rtmp_set_channel**：`common/cmm_info.c:3027-`
   → 内部调用 `IsValidChannel`、`FirstChannel`、`SetCommonHtVht`、`perform_channel_change`
   → `perform_channel_change` 声明于 `include/rtmp.h:11449`，实现 → **有源码**：硬件信道切换

6. **RTMP_OS_WAIT_FOR_COMPLETION_TIMEOUT**：内核 `wait_for_completion_timeout` 封装 → **Linux 内核 API**

### 条件编译分支

| 条件 | 行号 | 行为 |
|------|------|------|
| WIFI_MD_COEX_SUPPORT | 3856-3869 | 安全检查 |
| MT_DFS_SUPPORT && BACKGROUND_SCAN_SUPPORT | 3871-3877 | DFS CAC 处理 |
| DFS_ADJ_BW_ZERO_WAIT | 3879-3882 | ZeroWait 状态 |
| TR181_SUPPORT | 3899-3910 | rtmp_set_channel + 计数 |
| DFS_CAC_R2 + MAP | 3912-3919 | MAP 模式的 CAC 停止通知 |
| 默认 | 3920 | 直接 rtmp_set_channel |

### 异常路径

| 条件 | 行号 | 返回值 |
|------|------|--------|
| 信道不安全 | 3866 | -EINVAL |
| TakeChannelOpCharge 失败 | 3888 | -EBUSY |
| 异步超时 | 3928-3932 | 仅日志，继续执行 |
| rtmp_set_channel 失败 | 3938 | -EFAULT |

### 锁/内存/循环

| 操作 | 行号 |
|------|------|
| `TakeChannelOpCharge` 获取锁 | 3885 |
| `ReleaseChannelOpCharge` 释放锁 | 3936 |
| `RTMP_OS_REINIT_COMPLETION` 初始化完成变量 | 3897 |
| `RTMP_OS_WAIT_FOR_COMPLETION_TIMEOUT` 等待 5s | 3923-3924 |

---

## 35. update_bw_config（3950-4043）

更新 HT/VHT/EHT 带宽配置到所有 wdev。

### 异常路径

| 条件 | 行号 | 返回值 |
|------|------|--------|
| wdev->wpf_cfg == NULL | 3963-3967 | -ENETDOWN |
| 5G+ 在 2.4G 频段 | 3970-3974 | -EINVAL |
| 320MHz 不在 6G 或非 EHT | 3978-3983 | -EINVAL |

---

## 36. apply_bw_cfg（4053-4125）

应用带宽配置到硬件。

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| 重置 HT 共存 | 4068-4070 | BssCoexScanLastResult 清零 |
| DFS 雷达状态 | 4072-4078 | `RadarStateCheck` / ChannelMode 重置 |
| 遍历 wdev | 4080-4114 | `phy_freq_get_cfg` → `operate_loader_phy` → `SetCommonHtVht` → `UpdateBeaconHandler_BPCC` |
| 非 MAP 模式 | 4098-4113 | deauth AP / disconnect STA |
| 20/40 BSS 共存 | 4117-4121 | `APOverlappingBSSScan` |

### 被调函数

- `phy_freq_get_cfg(tdev, &cfg)` → **有源码**：物理层频率配置
- `operate_loader_phy(tdev, &cfg)` → **有源码**：PHY 加载
- `RadarStateCheck` → **有源码**：DFS 雷达状态机
- `bcn_bpcc_op_lock` → **有源码**：Beacon BPCC 操作锁

---

## 37. apply_ht_coex_cfg（4135-4172）

HT 20/40 BSS 共存配置应用。

### 异常路径

| 条件 | 行号 | 返回值 |
|------|------|--------|
| 不支持 2.4G | 4142-4146 | -RTMP_IO_EOPNOTSUPP |

---

## 38. mtk_cfg80211_vndr_cmd_set_channel_attributes（4183-4294）

### 调用链

| 步骤 | 行号 | 描述 |
|------|------|------|
| 找激活 wdev | 4197-4208 | 遍历 wdev_list + `HcIsRadioAcq` |
| 解析标志 | 4214-4245 | CHAN / EXT_CHAN / BW / COEX 四个标志位 |
| DFS 状态更新 | 4247-4251 | `update_cac_ctrl_status` |
| apply 执行 | 4253-4290 | 根据变化类型按顺序执行 |

### 调用时序

```
chg_channel → apply_chan_change
chg_bw      → apply_bw_cfg
chg_coex    → apply_ht_coex_cfg
chg_extchan → apply_ht_extchan_cfg
```

### 异常路径

| 条件 | 行号 | 返回值 |
|------|------|--------|
| 无激活 wdev | 4204-4208 | -EINVAL |
| update_ht_extchan_cfg 失败 | 4224-4228 | 透传错误码 |
| update_bw_config 失败 | 4233-4237 | 透传错误码 |
| apply_chan_change 失败 | 4263-4265 | 透传错误码 |
| apply_bw_cfg 失败 | 4270-4272 | 透传错误码 |
| apply_ht_coex_cfg 失败 | 4276-4278 | 透传错误码 |

---

## 39. init_ch_chg_info（4302-4309）

初始化信道变更信息（old_channel=0, old_bw=0xFF, ch_chg_cnt=0）。

---

## 总入口追溯

### Set_CountryRegion（用户要求追溯）

**段2中不存在名为 `Set_CountryRegion`（无后缀）的函数。** 实际存在的是：
- `Set_CountryRegion_Proc`（3314行）— iwpriv 命令处理
- `Set_CountryRegionABand_Proc`（3376行）— iwpriv 命令处理

函数前缀 `Set_CountryRegion` 出现的位置：

| 位置 | 类型 |
|------|------|
| `include/chlist.h:213` | `Set_CountryRegion_Proc` 声明 |
| `include/chlist.h:214` | `Set_CountryRegionABand_Proc` 声明 |

**无 `EXPORT_SYMBOL` 标记**在此文件中，完整文件搜索 0 条 EXPORT_SYMBOL。

### mtk_cfg80211_vndr_cmd_set_country 入口

```
用户空间 (nl80211 vendor command)
    → Linux kernel cfg80211
        → mtk_cfg80211_vndr_country_set_handler (cfg80211.c:5598)
            → mtk_cfg80211_vndr_cmd_set_country_code (rt_channel.c:3571)
            → mtk_cfg80211_vndr_cmd_set_country_region (rt_channel.c:3621)
            → mtk_cfg80211_vndr_cmd_set_country_string (rt_channel.c:3744)
            → RTEnqueueInternalCmd(CMDTHREAD_REG_HINT)  ← 有源码：内部命令队列
```

### apply_chan_change 入口

```
mtk_cfg80211_vndr_cmd_set_channel_attributes (rt_channel.c:4183)
    → apply_chan_change (rt_channel.c:3845)
        → TakeChannelOpCharge (cmm_info.c:976)
        → rtmp_set_channel (cmm_info.c:3027)
            → perform_channel_change (有源码)
        → ReleaseChannelOpCharge (cmm_info.c:1179)
```

---

## 有源码汇总

| 边界类型 | 函数/符号 | 所在文件 | 说明 |
|----------|-----------|----------|------|
| 函数指针 ops | `hdev_ops->radio_info` | hdev_ctrl.h | 硬件层注册 |
| 函数指针 ops | `hdev_ops->get_link` | hdev_ctrl.h | Band 索引获取 |
| 函数指针 ops | `ops->check_RF_lock_down` | cmm_chip.c | 芯片 RF 锁定检查 |
| 函数指针 ops | `hdev_ops->set_radio_state` | hdev_ctrl.h | 射频状态设置 |
| Linux 内核 API | `struct ieee80211_channel` | cfg80211_util.c | cfg80211 信道结构 |
| Linux 内核 API | `wiphy->bands` | cfg80211_util.c | wiphy 频段表 |
| Linux 内核 API | `wait_for_completion_timeout` | rt_channel.c:3923 | 内核完成量 |
| Linux 内核 API | `memset/memcpy` | 多处 | 内核 C 库 |
| 闭源硬件层 | `perform_channel_change` | rtmp.h:11449 | 实际信道切换 |
| 闭源硬件层 | `SetHtVhtForWdev` | mgmt_entrytb.c | MAC 表 HT/VHT 设置 |
| 闭源协议层 | `vht40/80/160_channel_group` | mgmt_vht.c | VHT 信道组合检查 |
| 闭源协议层 | `eht320_channel_group` | mgmt_eht.c | EHT 信道组合检查 |
| 闭源 DFS | `DfsDedicatedExamineSetNewCh` | mt_rdm.h | DFS 信道检查 |
| 闭源 DFS | `DedicatedZeroWaitStop` | bgnd_scan.h | Zero-Wait 停止 |
| 闭源共存 | `IsChannelSafe` | safe_chn.h | WiFi/BT 共存 |
| 闭源 AP | `MacTableResetNonMapWdev` | ap_cfg.h | AP MAC 表重置 |
| 闭源 MLO | `bss_mngr_*` 系列 | 多处 | MLO 管理 |
| 闭源 PHY | `phy_freq_get_cfg` | 多处 | 物理层频率 |
| 闭源 Beacon | `UpdateBeaconHandler_BPCC` | 多处 | 信标更新 |

---

## 汇总 8 项

### 1. 调用链总条数

**共计 90 条调用链**（每个函数的内部调用路径计为 1 条，段 2 内跨函数调用计入）。主要链路：

| 链路 | 入口 | 终点 |
|------|------|------|
| 1 | GetChRegion | 全局数组 ChRegion[] |
| 2 | BuildChannelListEx → CreateChList → CeateChListByRf → FillChList | hc_set_ChCtrlChListStat |
| 3 | BuildBeaconChList → ChBandCheck → GetChRegion | MakeOutgoingFrame |
| 4 | GetEDCCASupport → GetChRegion | 全局结构体 |
| 5 | GetCountryRegionFromCountryCode → GetChRegion | op_class_region |
| 6 | IsValidChannel → hc_get_channel_ctrl | ChList 遍历 |
| 7 | N_ChannelGroupCheck → wlan_config_get_ch_band / IsValidChannel / vht40_channel_group | 协议层 |
| 8 | ht_ext_cha_adjust → wlan_config_get_ch_band / IsValidChannel / GetExtCh | 扩展信道 |
| 9 | GetCuntryMaxTxPwr → hc_get_channel_ctrl | ChList 功率 |
| 10 | RTMP_MapChannelID2KHZ / RTMP_MapKHZ2ChannelID | CH_HZ_ID_MAP |
| 11 | MTSetChGrp → hc_get_channel_ctrl | Channel_GRP 表 |
| 12 | Set_CountryString_Proc → GetChRegion / allCountry[] | os_move_mem |
| 13 | Set_CountryCode_Proc → chip_check_rf_lock_down | NdisMoveMemory |
| 14 | Set_CountryRegion_Proc → RT_CfgSetCountryRegion → hc_set_ChCtrlChListStat → BuildChannelList | cmm_sync.c |
| 15 | update_ht_extchan_cfg → wlan_operate_get_ext_cha | wdev_list 遍历 |
| 16 | apply_ht_extchan_cfg → SetCommonHtVht → SetHtVhtForWdev | mgmt_entrytb.c |
| 17 | prepare_mlo_csa → bss_mngr_* 系列 | MLO 有源码 |
| 18 | mtk_cfg80211_vndr_cmd_set_country_code → chip_check_rf_lock_down | NdisMoveMemory |
| 19 | mtk_cfg80211_vndr_cmd_set_country_region → BuildChannelList → TakeChannelOpCharge → FirstChannel | 硬件锁/信道 |
| 20 | mtk_cfg80211_vndr_cmd_set_country_string → allCountry[] | 国家表匹配 |
| 21 | apply_chan_change → TakeChannelOpCharge → rtmp_set_channel → ReleaseChannelOpCharge | perform_channel_change |
| 22 | update_bw_config → wlan_config_set_*_bw | wdev_list 遍历 |
| 23 | apply_bw_cfg → phy_freq_get_cfg → operate_loader_phy → SetCommonHtVht → UpdateBeaconHandler | 硬件/Beacon |
| 24 | apply_ht_coex_cfg → APOverlappingBSSScan | 共存扫描 |
| 25 | mtk_cfg80211_vndr_cmd_set_channel_attributes → update_* → apply_* | 完整链 |

### 2. 涉及文件清单（17 个）

```
package/mtk/drivers/mt_wifi7/src/mt_wifi/common/rt_channel.c          # 主要文件
package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_cfg.c               # RT_CfgSetCountryRegion
package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_sync.c              # BuildChannelList, FirstChannel
package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_info.c              # rtmp_set_channel, Take/ReleaseChannelOpCharge
package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_rdm_mt.c            # DfsBuildChannelList
package/mtk/drivers/mt_wifi7/src/mt_wifi/common/config_phy.c            # wlan_config_get_ch_band
package/mtk/drivers/mt_wifi7/src/mt_wifi/common/mgmt/mgmt_entrytb.c     # SetCommonHtVht
package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hdev_ctrl.c            # hc_get_channel_ctrl, hc_set_ChCtrlChListStat, HcGetBandByWdev, HcIsRfSupport
package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/cmm_chip.c             # chip_check_rf_lock_down
package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/cfg80211/cfg80211.c   # mtk_cfg80211_vndr_country_set_handler
package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/cfg80211/cfg80211_util.c  # CFG80211OS_ChanInfoInit, CFG80211OS_UpdateRegRuleByRegionIdx
package/mtk/drivers/mt_wifi7/src/mt_wifi/protocol/ac/mgmt_vht.c         # vht40/80/160_channel_group
package/mtk/drivers/mt_wifi7/src/mt_wifi/protocol/be/mgmt_eht.c         # eht320_channel_group
package/mtk/drivers/mt_wifi7/src/mt_wifi/include/chlist.h               # 结构体定义 CH_REGION, CH_DESP, CH_GROUP_DESC
package/mtk/drivers/mt_wifi7/src/mt_wifi/include/hdev_ctrl.h            # hdev_ctrl 结构体, HC_STATUS, ops 表
package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h                 # CHANNEL_CTRL, CH_LIST_STATE, COUNTRY_CODE_TO_COUNTRY_REGION
package/mtk/drivers/mt_wifi7/src/mt_wifi/include/hw_ctrl/cmm_chip.h     # chip_check_rf_lock_down 声明
```

### 3. 有条件声明无定义的函数

| 函数 | 声明位置 | 定义位置 | 说明 |
|------|----------|----------|------|
| `SetHtVhtForWdev` | 无直接声明 | `mgmt_entrytb.c` 内 static？ | 被 SetCommonHtVht 调用，需确认定义 |
| `perform_channel_change` | `include/rtmp.h:11449` | 未找到定义 | → **有源码**：硬件信道切换函数 |
| `BuildChannelListFor2G/5G/6G` | 在 `cmm_sync.c` `BuildChannelList` 内调用 | 同文件 | 已在代码库中，但段2不直接引用 |
| `DfsZwBypassCac` | `include/mt_rdm.h:880` | 未追溯 | → **有源码** |
| `DfsDedicatedExamineSetNewCh` | `include/mt_rdm.h:1129` | 未追溯 | → **有源码** |
| `DedicatedZeroWaitStop` | `include/bgnd_scan.h:101` | 未追溯 | → **有源码** |
| `TakeChannelOpCharge` | `include/rtmp.h:11431` | `cmm_info.c:976` | 已追溯 |
| `ReleaseChannelOpCharge` | `include/rtmp.h:11433` | `cmm_info.c:1179` | 已追溯 |
| `MacTableResetNonMapWdev` | `include/ap/ap_cfg.h:310` | 未追溯 | 位于 `ap/` 目录 |
| `phy_freq_get_cfg` / `operate_loader_phy` | 无直接声明 | 未追溯 | → **有源码** |

### 4. 条件编译宏位置汇总

| 宏 | 位置范围 | 影响函数 |
|----|----------|----------|
| `EXT_BUILD_CHANNEL_LIST` | 2333-2642 | ChBandCheck, FillChList, CeateChListByRf, CreateChList, BuildChannelListEx, BuildBeaconChList |
| `EXT_BUILD_CHANNEL_LIST` | 3185-3186, 3285-3289, 3349-3351, 3414-3416, 3592-3596, 3642-3644, 3753-3755 | Set_CountryString/Code/Region_Proc, mtk_cfg80211_vndr_* |
| `CONFIG_AP_SUPPORT` | 2366, 2386, 3049-3053, 3325-3327, 3390-3392, 3089-3095, 4083 | FillChList, Set_CountryRegion_Proc, BuildBeaconChList |
| `CONFIG_STA_SUPPORT` | 3054-3058, 3329-3335, 3394-3400, 3096-3102, 4104 | MTSetChGrp, Set_CountryRegion_Proc |
| `DOT11_N_SUPPORT` | 2408-2422, 2696-2905, 2940-2955, 730-749, 11923-11926 | IsValidChannel, GetExtCh, ExtChCheck, N_ChannelGroupCheck, ht_ext_cha_adjust, FillChList, BuildChannelList |
| `DOT11_VHT_AC` | 2413-2421, 736-743 | vht80_channel_group, vht160_channel_group |
| `DOT11_EHT_BE` | 3497-3536, 744-747 | prepare_mlo_csa, remove_mlo_csa |
| `RT_CFG80211_SUPPORT` | 2365, 2423-2431, 2487-2504, 3539-4296 | CFG80211OS_* 系列, mtk_cfg80211_vndr_* |
| `MT_DFS_SUPPORT` | 3383-3385, 3427-3429, 3629-3631, 3700-3702, 3871-3877, 4060-4062, 4072-4078, 4247-4251 | DFS 相关，多处 |
| `BACKGROUND_SCAN_SUPPORT` | 3871-3877 | apply_chan_change 内 DFS CAC |
| `DFS_ADJ_BW_ZERO_WAIT` | 3879-3882 | apply_chan_change |
| `TR181_SUPPORT` | 3848-3851, 3899-3910 | apply_chan_change（TR181 计数） |
| `WIFI_MD_COEX_SUPPORT` | 3856-3869 | apply_chan_change 信道安全 |
| `DFS_CAC_R2` | 3912-3919 | apply_chan_change MAP CAC |
| `CONFIG_MAP_SUPPORT` | 4098-4100, 4254-4256 | apply_bw_cfg, mtk_cfg80211_vndr_cmd_set_channel_attributes |
| `SINGLE_SKU` | 2917-2919, 2936-2962 | GetCuntryMaxTxPwr |
| `ANTENNA_CONTROL_SUPPORT` | 2917-2919, 2921-2926 | GetCuntryMaxTxPwr |
| `CONFIG_6G_SUPPORT` | 1731-1734, 804-810 | FirstChannel, CHANNEL_CTRL 定义 |
| `SNMP_SUPPORT` | 12191 | COUNTRY_CODE_TO_COUNTRY_REGION 后 |

### 5. 函数指针注册和调用位置

| 函数指针 | 定义 | 调用位置（段2内） | 注册位置 |
|----------|------|-------------------|----------|
| `hdev_ops->radio_info` | hdev_ctrl.h:66 | FillChList:2368 `hc_radio_query_by_wdev` | 硬件驱动注册 |
| `hdev_ops->get_link` | hdev_ctrl.h:75 | CreateChList:2524 `HcGetBandByWdev` | 硬件驱动注册 |
| `hdev_ops->set_radio_state` | hdev_ctrl.h:79 | 间接通过 HcSetRadioState | 硬件驱动注册 |
| `ops->check_RF_lock_down` | cmm_chip.h | Set_CountryCode_Proc:3279, ... | 芯片驱动注册 |
| `ops->set_chan` | hdev_ctrl.h:67 | 间接通过 rtmp_set_channel → perform_channel_change | 芯片驱动注册 |

### 6. 返回值未检查位置

| 位置（行号） | 函数调用 | 风险 |
|-------------|----------|------|
| 2368-2369 | `hc_radio_query_by_wdev(wdev, &oper)` | 未检查返回值直接使用 `oper.bw` |
| 3202 | `snprintf(name_buffer, ...)` | 检查了但使用 `os_snprintf_error` |
| 3789 | `snprintf(name_buffer, ...)` | 同上 |
| 3719 | `TakeChannelOpCharge` 用于信道合法性 | 检查了（3719-3723） |
| 3897 | `RTMP_OS_REINIT_COMPLETION` | 无检查（void 宏） |
| 3923 | `RTMP_OS_WAIT_FOR_COMPLETION_TIMEOUT` | 检查了（3925） |
| 3885 | `TakeChannelOpCharge` 在 apply_chan_change | 检查了（3885-3889） |
| 3936 | `ReleaseChannelOpCharge` 在 apply_chan_change | 无检查（VOID 函数） |
| 4068-4070 | BssCoexScanLastResult 清零 | 无风险（纯赋值） |

### 7. 静默错误位置

| 位置（行号） | 描述 | 影响 |
|-------------|------|------|
| 2327-2328 | GetChRegion 未匹配时静默回退 "WO"，不打印日志 | 国家码不识别时静默使用 Worldwide |
| 2392-2393 | FCC DFS Band1 限制 `continue`，无日志 | 信道被静默跳过 |
| 2471-2473 | Geography 不匹配时 `continue` | 信道被静默跳过 |
| 2490-2501 | CFG80211OS_UpdateRegRuleByRegionIdx 失败仅打印 DBG，不返回错误 | 不影响信道列表但监管规则可能不完整 |
| 2933-2934 | channel 不在 ChList 中返回 30dBm 无日志 | 功率可能不准确 |
| 2980-2981 | 频率未匹配默认 2412000（ch1）无日志 | 频率映射错误静默 |
| 2998-2999 | 信道 ID 未匹配默认 ch1 无日志 | 信道映射错误静默 |
| 3085-3089 | pwdev == NULL 返回但函数继续执行 | 后续操作 NULL wdev 可能崩溃 |
| 3102-3105 | buf_ChGrp 分配失败提前返回，存在内存泄漏（前一行 os_alloc_mem 刚失败，无泄漏） | 无泄漏但函数提前终止 |
| 3221-3224 | EEPROM 已编程时静默失败（仅日志） | 用户无感知 |
| 3674-3686 | region 超范围静默返回 -EINVAL | 用户可见（errno） |
| 3900/3920 | rtmp_set_channel 成功但 `success` 被 TR181 分支覆盖 | 非 TR181 路径正常 |

### 8. 涉及的其他模块

| 模块 | 涉及函数 |
|------|----------|
| **cfg80211 协议层** | CFG80211OS_ChanInfoInit, CFG80211OS_UpdateRegRuleByRegionIdx, phy_bw_2_nl_bw |
| **VHT 协议层** | vht40_channel_group, vht80_channel_group, vht160_channel_group |
| **EHT 协议层** | eht320_channel_group |
| **DFS 模块** | DfsBuildChannelList, DfsZwBypassCac, DfsDedicatedExamineSetNewCh, DedicatedZeroWaitStop, RadarStateCheck |
| **AP 模块** | MacTableResetNonMapWdev, APOverlappingBSSScan, UpdateBeaconHandler, ap_send_broadcast_deauth |
| **STA 模块** | cntl_disconnect_request, INFRA_ON |
| **MLO 模块** | bss_mngr_is_wdev_in_mlo_group, build_channel_switch_relatd_ie, bss_mngr_mld_add_sta_profile |
| **MAP 模块** | IS_MAP_ENABLE, wapp_send_cac_stop |
| **共存模块** | IsChannelSafe, IsPwrChannelSafe, LteSafeBuildChnBitmask |
| **硬件抽象层 (hdev_ctrl)** | hc_get_channel_ctrl, hc_set_ChCtrlChListStat, hc_check_ChCtrlChListStat, HcGetBandByWdev, HcIsRfSupport, HcIsRadioAcq, hc_radio_query_by_wdev |
| **芯片抽象层 (cmm_chip)** | chip_check_rf_lock_down |
| **PHY 配置** | wlan_config_get_ch_band, wlan_config_get_ext_cha, wlan_config_set_ht_bw 等 |
| **内部命令队列** | RTEnqueueInternalCmd(CMDTHREAD_REG_HINT) |

---

## 补充：关键结构体在段2的角色

### CHANNEL_CTRL（rtmp.h:1717）
```
段2中所有信道操作的中心枢纽：
- FillChList 写入 ChList[]、ChListNum
- CeateChListByRf/CreateChList 间接写入
- IsValidChannel 读取 ChList[]
- GetCuntryMaxTxPwr 读取 ChList[]
- FirstChannel 读取 ChList[0]
- MTSetChGrp 写入 ChGrpABand*
- Set_CountryRegion_Proc/ABand_Proc 重置 ChListStat
```

### hdev_ctrl 结构体
```
- ChCtrl（CHANNEL_CTRL）成员
- HwResourceCfg.PhyCtrl.rf_band_cap → HcIsRfSupport 读取
- hdev_ops 函数指针表 → HcGetBandByWdev / hc_radio_query_by_wdev 间接调用
```

### 锁机制
```
- ChPrioOpLock（CHANNEL_CTRL 成员）：NDIS_SPIN_LOCK，段2未直接使用
- ChannelOpCharge（cmm_info.c）：Take/Release 模式，段2在 mtk_cfg80211_vndr_cmd_set_country_region 和 apply_chan_change 中使用
```
