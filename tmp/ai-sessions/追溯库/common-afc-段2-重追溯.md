# AFC 段2 全链追溯报告

## 基本信息
- **文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/afc.c`
- **段2范围**: 第 2225-4275 行（共 4275 行）
- **条件编译守卫**: `#ifdef CONFIG_6G_AFC_SUPPORT` (第24行) — `#endif` (第4275行)
- **编译条件**: 仅在定义了 `CONFIG_6G_AFC_SUPPORT` 时编译全部代码
- **License**: MediaTek Proprietary, Copyright [2022]

---

## 调用链总览（共 32 条主链）

---

### 链1: `afc_get_6g_wdev` (第2224-2235行)

**声明**: `afc.c:2224` — 全局函数

**调用链**:
```
afc_get_6g_wdev(pAd)
  ├── VALID_MBSS(pAd, Bss_Idx)          → rtmp_def.h:643 宏定义
  │     #define VALID_MBSS(_pAd, _apidx) ((_apidx < MAX_MBSSID_NUM(_pAd)) && \
  │                                       (_apidx < MAX_BEACON_NUM) && (_apidx >= 0))
  ├── WMODE_CAP_6G(pwdev->PhyMode)       → rtmp_def.h:305 宏定义
  │     #define WMODE_CAP_6G(_x)  ((_x) & (WMODE_AX_6G))
  │     (WMODE_AX_6G 定义在 rtmp_def.h 中: bit mask for 6G)
  └── 返回值: pwdev->wdev_idx 或 AFC_6G_WDEV_NOT_AVAILABLE(255) (afc.c:176)
```

**错误路径**: 遍历所有MBSSID未找到6G设备→返回255

**调用者清单**（段2内）:
- `nl80211_afc_daemon_response` → 第2533行
- `nl80211_afc_daemon_channel_info` → 第2925行
- `afc_pwr_calculation` → 第3011行
- `afc_send_inquiry_event_timer` → 第3812行

---

### 链2: `afc_update_psd` (第2237-2292行)

**声明**: `afc.c:2237` — 全局函数，无 static

**参数**: `pAd`, `lowFrequency`, `highFrequency`, `i1Psd`

**局部变量**:
- `channel_idx` (行2239)
- `start_freq` (行2240)
- `last_freq` (行2240)
- `pAfcTxPwrInfo` → `&pAd->afc_response_data.afc_txpwr_info[BAND_6G_UNII_5]` (行2241)
  - `BAND_6G_UNII_5=0` (afc.h:93)
- `MAX_20MHZ_CHANNEL_IN_6G_UNII5=24` (afc.h:45)
- `UNII_5_STARTING_FREQ=5945` (afc.h:63)
- `BW20_MHZ=20` (afc.h:69)

**逻辑**:
1. UNII-5: 遍历24个20MHz信道，频率重叠时更新 `max_psd_bw20[channel_idx]` 为较小值
2. 若 `pAd->CommonCfg.CountryFlag == CANADA_COUNTRY(6)` (afc.c:37) → 再遍历UNII-6
   - `UNII_6_STARTING_FREQ=6425` (afc.h:65)
3. 始终遍历UNII-7: `UNII_7_STARTING_FREQ=6525` (afc.h:67)

**返回值处理**: void

**异常路径**: 无错误返回（边界检查在调用处）

---

### 链3: `afc_update_eirp` (第2294-2380行)

**声明**: `afc.c:2294` — 全局函数

**入口参数**: `pAd`, `opclass`, `channelNum`, `i1Eirp`

**子调用链**:
```
afc_update_eirp
  ├── get_wdev_by_ioctl_idx_and_iftype(pAd, obj->ioctl_if, obj->ioctl_if_type)
  │     → rtmp.h:12650 声明
  │     → 定义在 common/rt_channel.c 或其他 (有源码, 仅暴露头文件声明)
  │     返回值: struct wifi_dev*
  ├── get_channelset_by_reg_class(pAd, opclass, wdev->PhyMode)
  │     → rtmp.h:8737 声明
  │     → op_class.c:874 定义
  │     调用 get_reg_class_tab_by_reg_class() → op_class.c (有源码)
  │     返回值: PUCHAR (信道集指针)
  ├── get_channel_set_num(channel_set)
  │     → rtmp.h:8735 声明
  │     → op_class.c:674 定义 (遍历到0终止返回计数)
  └── 数据结构:
      struct AFC_TX_PWR_INFO (afc.h:297-304)
        INT8 max_psd_bw20[24];
        INT8 max_eirp_bw20[24];  (MAX_20MHZ_CHANNEL_IN_6G_UNII5)
        INT8 max_eirp_bw40[12];
        INT8 max_eirp_bw80[6];
        INT8 max_eirp_bw160[3];
        INT8 max_eirp_bw320[2];
```

**条件编译分支**: 无条件编译在此函数内

**异常路径**:
- `channel_set == NULL` → 第2305-2308行，log+return
- `default` 在 switch(opclass) 中 (行2369-2372): log + break

---

### 链4: `afc_update_params_from_response` (第2382-2517行)

**声明**: `afc.c:2382`，在 afc.h:363 有 extern 声明

**入口**: `pAd`, `buf_data`, `buf_len`

**常量**:
- `TLV_HEADER=3` (afc.h:32)
- `ASI_RESPONSE=1`, `FREQ_INFO=2`, `CHANNELS_ALLOWED=3`, `OPER_CLASS=4`, `CHANNEL_LIST=5`, `EXPIRY_TIME=6`, `RESPONSE=7`  (afc.h:119-128)

**子调用链**:
```
afc_update_params_from_response
  ├── afc_get_psd(strPsd)
  │     → afc.c:2193-2222 定义
  │     解析 "X.Y" 格式字符串 → val_psd * 2 + 分数舍入
  │     阈值: AFC_MAX_TXPWR_LIMIT=36 (afc.h:33)
  ├── afc_update_psd(pAd, lowFrequency, highFrequency, i1Psd)
  │     → 链2
  ├── afc_update_eirp(pAd, opclass, channelNum, i1Eirp)
  │     → 链3
  └── memset(pAd->afc_response_data.afc_txpwr_info, 127, sizeof(...)*3)
        (AFC_TXPWR_VAL_INVALID=127, BAND_6G_UNII_NUM=3)
```

**内存操作**:
- 第2403-2404行: `memset` 重置所有 txpwr_info 为无效值
- 第2421-2422行: 从 raw buffer 读 `lowFrequency`, `highFrequency`
- 第2505行: 读 `response_code`
- 第2492行: 读 `expiry_time`

**异常路径**:
- `buf_data[0] != ASI_RESPONSE` 或 `buf_len <= TLV_HEADER` → 第2397-2400行, return
- TLV 解析中 `idx < 0` 或 `idx+TLV_HEADER >= buf_len` → 第2406-2407行, return
- `sub_len` 校验失败 → 第2414-2419行, return
- `strlen(strPsd) + 4 > sub_len` → 第2425-2430行, return
- TLV `default` → 第2512-2514行, log + return (正常结束)

---

### 链5: `nl80211_afc_daemon_response` (第2519-2607行)

**声明**: `afc.c:2519`，afc.h:364 extern

**入口**: `pAd`, `afc_data`, `len`

**返回值类型**: `NDIS_STATUS` (Linux→NDIS_STATUS_SUCCESS=0, NDIS_STATUS_FAILURE, NDIS_STATUS_RESOURCES)

**子调用链**:
```
nl80211_afc_daemon_response
  ├── IS_AFC_ENABLED(pAd)              → afc.c:169 宏
  │     #define IS_AFC_ENABLED(pAd)  (IS_AFC_HOLD_STATE(pAd) || IS_AFC_RUN_STATE(pAd))
  │     IS_AFC_HOLD_STATE → (CurrState == AFC_HOLD=2)  (afc.h:78)
  │     IS_AFC_RUN_STATE  → (CurrState == AFC_RUN=3)   (afc.h:79)
  ├── afc_get_6g_wdev(pAd)             → 链1
  ├── os_zero_mem(...)                 → mt_os_util.h:39 声明 (Linux实现有源码)
  ├── afc_update_params_from_response  → 链4
  ├── afc_check_params_valid_channels  → afc.c:673 静态函数定义
  │     遍历 UNII-5 所有带宽检查是否有有效信道
  ├── afc_fill_void_params(pAd)        → afc.c:469 静态函数定义
  │     若 AFC_SPEC_OP_CLASS_ONLY → 填充 PSD 为 AFC_MAX_PSD=46
  │     若 EIRP20 有效 → 从 PSD+26dB 推导 EIRP
  ├── afc_show_afc_params(pAd)         → afc.c:1650 静态函数定义
  │     打印设备类型/状态/PSD/EIRP各带宽值
  ├── afc_update_pwr_limit_table(pAd)  → afc.c:1160 静态函数定义
  │     写入文件 AFC_PWR_LIMIT_TBL_PATH="/etc/wireless/mediatek/AFCPwrLimitTbl.dat"
  │     前提: response_code==0
  ├── afc_update_auto_channel_skip_list(pAd) → 链17
  ├── afc_use_acs_switch_channel(pAd, ifIndex) → 链23
  ├── afc_switch_channel(pAd, ifIndex)         → 链24
  ├── afc_enable_tx(pAd, ifIndex)              → 链40
  ├── afc_response_fail_update_to_hold(pAd, ifIndex) → 链39
  ├── SetSKUCtrl(pAd, "1")              → cmm_cfg.c:6104 定义 (rtmp.h:12804 声明)
  └── SetBfBackoffCtrl(pAd, "1")        → cmm_cfg.c:6413 定义 (rtmp.h:12808 声明)
```

**锁机制**:
- 第2547行: `_afc_daemon_lock` 全局变量 (afc.c:236, 默认TRUE) 检查
- 若 FALSE → 返回 NDIS_STATUS_RESOURCES

**异常路径**:
1. `!IS_AFC_ENABLED(pAd)` → 行2526-2530, 返回 NDIS_STATUS_RESOURCES
2. `ifIndex == AFC_6G_WDEV_NOT_AVAILABLE` (255) → 行2537-2541, 返回 NDIS_STATUS_RESOURCES
3. `_afc_daemon_lock == FALSE` → 行2547-2550, 返回 NDIS_STATUS_RESOURCES
4. `afc_resp->status != 0` → 行2597-2603, `response_code = AFC_NO_RESPONSE_FROM_SERVER(0xFFFF)` → `afc_response_fail_update_to_hold` → 返回 NDIS_STATUS_FAILURE
5. `response_code != 0` → 行2561-2567, 设置 AFC_NO_RESPONSE_FROM_SERVER → hold → NDIS_STATUS_FAILURE
6. 无有效信道 → 行2591-2596, hold → NDIS_STATUS_FAILURE
7. ACS 或 switch_channel 失败 → 行2582-2585, hold → NDIS_STATUS_FAILURE

---

### 链6: `afc_fill_channel_info` (第2609-2798行)

**声明**: `afc.c:2609` — VOID (非static)

**入口**: `pAd`, `OpClass`, `PhyMode`, `ChannelList`, `NumOfChannels`

**常量** (afc.h:110-118):
- `AFC_OP_CLASS_131_CHL_NUM=59`
- `AFC_OP_CLASS_132_CHL_NUM=29`
- `AFC_OP_CLASS_133_CHL_NUM=14`
- `AFC_OP_CLASS_134_CHL_NUM=7`
- `AFC_OP_CLASS_135_CHL_NUM=14`
- `AFC_OP_CLASS_136_CHL_NUM=1`
- `AFC_OP_CLASS_137_CHL_NUM=6`

**子调用链**:
```
afc_fill_channel_info
  ├── get_channelset_by_reg_class(pAd, OP_CLASS_xxx, PhyMode)
  │     → op_class.c:874 (链3已追溯)
  └── g_afc_opclass_skip_channel        → afc.c:226 全局变量
        struct afcSkipChannelOpClass (afc.h:272-282)
```

**逻辑**: 对每个 OP Class, 获取该分类的信道集 → 跳过 `g_afc_opclass_skip_channel.OPClassXXX[]` 中的信道 → 写入 `ChannelList`

**异常路径**:
- OpClass 136/137: 先遍历打印一次再跳过 (行2744-2759, 2775-2790)
- `default` → MTWF_PRINT (行2795)

---

### 链7: `afc_set_op_class` (第2800-2884行)

**声明**: `afc.c:2800` — VOID

**入口**: `pAd`, `ifIndex`, `GlobolOpClass`, `GlobalOpClassNum`

**子调用**:
```
afc_set_op_class
  ├── WMODE_CAP_AX(wdev->PhyMode)      → rtmp_def.h:316 宏
  │     #define WMODE_CAP_AX(_x)  ...
  ├── g_afc_opclass_skip_channel.OPClassEnable[i]  → afc.c:226
  └── afc_fill_channel_info(...)        → 链6
```

**异常路径**:
- `ifIndex >= MAX_BEACON_NUM` → 第2805行 return
- `wdev == NULL` → 第2810-2813行 return
- `!WMODE_CAP_AX(wdev->PhyMode)` → 整个函数体跳过

---

### 链8: `afc_set_freq_range` (第2886-2915行)

**声明**: `afc.c:2886` — VOID

**入口**: `pAd`, `ifIndex`, `freqRange`, `FrequencyNum`

**全局变量**: `g_afc_Freq_range_tbl` (afc.c:225, struct afc_inquiredFrequencyRange)

```c
struct afc_inquiredFrequencyRange {
    UINT8 NumOfOpFreqRange;
    struct afc_frequency_range *freqRange;  // 动态分配
};
```

**异常路径**:
- `ifIndex >= MAX_BEACON_NUM` → 第2892行 return
- `wdev == NULL` → 第2897-2900行 return
- `PfreqData == NULL` → 第2902-2905行 return

---

### 链9: `nl80211_afc_daemon_channel_info` (第2917-2989行)

**声明**: `afc.c:2917`，afc.h:214 extern

**入口**: `pAd`, `wiphy` (struct wiphy* → Linux cfg80211 核心结构)

**类型**: 返回 int (内部为 NDIS_STATUS)

**子调用链**:
```
nl80211_afc_daemon_channel_info
  ├── afc_get_6g_wdev(pAd)                     → 链1
  ├── os_alloc_mem(pAd, &afc_data, size)       → mt_os_util.h:22 声明(有源码)
  ├── GetCountryRegionFromCountryCode(pAd->CommonCfg.CountryCode)
  │     → rt_channel.c:2684 定义
  │     返回 UCHAR 枚举 (FCC/CE/other)
  ├── afc_set_op_class(pAd, ifIndex, ...)       → 链7
  ├── afc_set_freq_range(pAd, ifIndex, ...)     → 链8
  ├── mtk_cfg80211_vndr_cmd_reply_msg(pAd, wiphy, ...)
  │     → cfg80211.c:4163 定义 (Linux cfg80211 vendor命令回复)
  │     条件编译: #ifdef RT_CFG80211_SUPPORT (行2973-2976)
  ├── afc_initiate_request_to_daemon(pAd, wdev) → 链26
  └── os_free_mem(afc_data)                     → mt_os_util.h:28 声明(有源码)
      afc_data = NULL (第2987行)
```

**内存操作**:
- 第2932行: `os_alloc_mem` 分配 `size`字节
  - `size` 计算: 无频率范围时 `sizeof(afc_device_info) + 2*sizeof(afc_frequency_range)` (行2927-2928)
  - 有频率范围时按实际数量 (行2929-2930)
- 第2938行: `memset(afc_data, 0, size)`
- 第2986-2987行: `os_free_mem` + NULL

**异常路径**:
- `afc_data == NULL` → 第2933-2936行, goto error
- `ifIndex == AFC_6G_WDEV_NOT_AVAILABLE` → 第2942-2946行, goto error
- `!IS_AFC_ENABLED(pAd)` → 第2949-2953行, goto error
- `wdev == NULL` → 第2956-2959行, goto error
- `GetCountryRegionFromCountryCode() != FCC` → 第2962-2967行, goto error

**条件编译**:
- `#ifdef RT_CFG80211_SUPPORT` 行2973: 如未定义，mtk_cfg80211_vndr_cmd_reply_msg 被跳过，Status 保持 NDIS_STATUS_FAILURE
- 注意: Status 在初始化时是 NDIS_STATUS_FAILURE (行2920)，只有 `mtk_cfg80211_vndr_cmd_reply_msg` 成功后置为 SUCCESS

---

### 链10: `afc_get_channel_index` (第2991-3003行)

**声明**: `afc.c:2991` — UINT8

**入口**: `u1DesiredChannel`

**常量**: `AFC_6G_PWR_LIMIT_TBL_ROW=59` (afc.c:43), `AFC_6G_CHANNEL_FREQ_GAP=4` (afc.c:35)

**逻辑**: `Channel = RowIndex * 4 + 1` → 匹配则返回 RowIndex

**异常路径**: 未匹配 → 打印 `AFC_INVALID_CH_INDEX=255` (afc.h:74)

---

### 链11: `afc_pwr_calculation` (第3005-3030行)

**声明**: `afc.c:3005` — INT8

**入口**: `pAd`, `u1ParamIdx`, `u1AfcChannelIdx`, `i1PwrValue`, `TblType`

**子调用链**:
```
afc_pwr_calculation
  ├── afc_get_6g_wdev(pAd)             → 链1
  ├── WMODE_CAP_6G(wdev->PhyMode)      → rtmp_def.h:305 宏
  ├── IS_AFC_RUN_STATE(pAd)            → afc.c:168 宏
  ├── afc_get_pwr_value(u1ParamIdx, u1AfcChannelIdx, TblType)  → 链12
  └── afc_get_min_pwr(i1PwrValue, i1AfcPwrVal)  → 链25
```

**异常路径**:
- 6G设备不可用 → 第3016-3018行, 返回原 `i1PwrValue`
- 非6G/非AP → 第3021-3022行, 返回原 `i1PwrValue`
- 非AFC_RUN状态 → 第3024-3025行, 返回原 `i1PwrValue`

---

### 链12: `afc_get_pwr_value` (第3031-3133行)

**声明**: `afc.c:3031` — `INT`（实际返回 INT8）

**入口**: `u1ParamIdx`, `u1RowIndex`, `TblType`

**关键局部变量**:
- `power_offset_OFDM[9]` (行3035): OFDM backoff 偏移表
- `power_offset[15]` (行3036): RU backoff 偏移表

**条件编译**: 无（但引用的 AFC_TXPWR_* / AFC_BACKOFF_* 枚举值全部定义在 afc.h）

**逻辑**:
1. 根据 `TblType` 和 `u1ParamIdx` 确定 `u1Bw` (宽度索引)
2. 查表 `g_afc_channel_pwr[u1Bw][u1RowIndex]` (afc.c:224)
3. 若 `TblType == POWER_LIMIT_TABLE_TYPE_BACKOFF` → 再减 backoff 值
   - `POWER_LIMIT_TABLE_TYPE_BACKOFF=1` (single_sku.h:153)
   - `POWER_LIMIT_TABLE_TYPE_SKU=0` (single_sku.h:152)

**带宽映射** (afc.h:130-148):
- `AFC_TXPWR_TBL_BW20=0` → `AFC_TXPWR_TBL_BW320=4`
- `AFC_TXPWR_TBL_RU26=5` → `AFC_TXPWR_TBL_RU3472=15`
- `AFC_TXPWR_TBL_BW_NUM=16`

**异常路径**: `u1Bw >= AFC_TXPWR_TBL_BW_NUM` 或 `u1RowIndex >= AFC_6G_PWR_LIMIT_TBL_ROW` → `AFC_TXPWR_VAL_INVALID=127` (行3117)

**边界**: EXPORT_SYMBOL 检查 → 此文件无 EXPORT_SYMBOL (闭源内部全局函数，非模块导出)

---

### 链13: `afc_save_autochannel_skip_init` (第3136-3158行)

**声明**: `afc.c:3136` — VOID (afc.h:368 extern)

**入口**: `pAd`

**逻辑**: 保存原 AutoChannelSkipList 到 AutoChannelSkipList6G 的备份

---

### 链14: `afc_dump_skip_channel_list` (第3160-3171行)

**声明**: `afc.c:3160` — VOID

**入口**: `pAd`

**逻辑**: 打印 `afc_ctrl.AfcAutoChannelSkipListNum6G` 和列表

---

### 链15: `afc_dump_original_skip_channel_list` (第3173-3185行)

**声明**: `afc.c:3173` — VOID

**入口**: `pAd`

**逻辑**: 打印 `ApCfg.AutoChannelSkipListNum6G` 和列表

---

### 链16: `afc_update_auto_channel_skip_list` (第3187-3229行)

**声明**: `afc.c:3187` — VOID (afc.h:369 extern)

**入口**: `pAd`

**全局变量**: `g_afc_channel_pwr[AFC_TXPWR_TBL_BW20][u1RowIndex]` (afc.c:224)

**常量**: `NON_AFC_CHANNEL=126` (afc.c:124), `AFC_6G_CHANNEL_FREQ_GAP=4` (afc.c:35)

**子调用**:
```
afc_update_auto_channel_skip_list
  ├── afc_dump_skip_channel_list(pAd)          → 链14
  └── afc_dump_skip_channel_list(pAd)          → 链14 (调用3次)
```

**逻辑**:
1. 重置 afc_ctrl 的跳过列表为0
2. 从 ApCfg 复制原始跳过列表
3. 对 BW20 表中 power >= 126(非AFC信道) 的行追加到跳过列表

---

### 链17: `afc_default_channel_available` (第3231-3256行)

**声明**: `afc.c:3231` — INT (boolean)

**入口**: `pAd`

**全局变量**: `_afc_switch_chan_params` (afc.c:234)

**子调用**: 无外部函数

**逻辑**: 检查 `_afc_switch_chan_params.oper` 中预置信道是否在 `g_afc_channel_pwr` 中有效

**异常路径**: 无可用信道 → 返回 FALSE (行3255)

---

### 链18: `afc_get_cen_ch` (第3258-3272行)

**声明**: `afc.c:3258` — INT

**逻辑**: 根据带宽计算中心频率信道号

**常量** (afc.c:135-138):
- `AFC_CEN_CH_BW_20_START=1`
- `AFC_CEN_CH_BW_40_START=3`
- `AFC_CEN_CH_BW_80_START=7`
- `AFC_CEN_CH_BW_160_START=15`

---

### 链19: `afc_get_ext_ch` (第3274-3302行)

**声明**: `afc.c:3274` — VOID

**入口**: `pAd`, `ifIndex`

**子调用链**:
```
afc_get_ext_ch
  ├── os_zero_mem(&fcfg, sizeof(fcfg))     → mt_os_util.h:39 (有源码)
  ├── HcGetBandByWdev(wdev)                → hdev_ctrl.h:118 声明 (有源码)
  ├── wlan_operate_get_ht_bw(wdev)         → be_export.h:284 声明 (有源码)
  ├── wlan_operate_get_ext_cha(wdev)       → be_export.h:287 声明 (有源码)
  ├── wlan_config_get_ht_bw(wdev)          → config_export.h:194 声明 (有源码)
  ├── wlan_config_get_ext_cha(wdev)        → config_export.h:252 声明 (有源码)
  ├── WMODE_CAP_6G(wdev->PhyMode)          → rtmp_def.h:305 宏
  ├── is_testmode_wdev(wdev->wdev_type)    → 待定位 (有源码)
  └── ht_ext_cha_adjust(wdev->sys_handle, ...) → chlist.h:163 声明 (有源码)
```

**条件编译分支**:
- `pAd->CommonCfg.bBssCoexEnable && pAd->CommonCfg.BssCoexScanLastResult.bNeedFallBack` (行3287-3288):
  - 真 (行3289-3290): 使用 `wlan_operate_get_*` (运行时状态)
  - 假 (行3292-3293): 使用 `wlan_config_get_*` (配置值)

---

### 链20: `afc_check_req_condition` (第3304-3322行)

**声明**: `afc.c:3304` — INT (boolean)

**入口**: `pAd`

**逻辑**:
- `AcsAfterAfc == FALSE` → return TRUE (无需检查)
- CountryCode != "US" && != "CA" → return TRUE
- 区域 != FCC → return TRUE
- 设备类型不是 STANDARD_POWER 且不是 LP_SP_COEX → return TRUE
- 否则 → return FALSE (需要AFC检查)

---

### 链21: `afc_check_bw_availabilty` (第3324-3336行)

**声明**: `afc.c:3324` — INT

**入口**: `u1Bw`

**逻辑**: 遍历该带宽所有行，检查是否有 power < NON_AFC_CHANNEL(126)

---

### 链22: `afc_get_available_bw` (第3337-3385行)

**声明**: `afc.c:3337` — INT

**入口**: `pAd`, `cfg_vht_bw`, `cfg_ht_bw`, `cfg_eht_bw`

**子调用**:
```
afc_get_available_bw
  ├── afc_check_req_condition(pAd)  → 链20
  └── afc_check_bw_availabilty(u1Bw)  → 链21
```

**条件编译**:
- `#ifdef DOT11_EHT_BE` 行3352-3355: EHT_BW_320 分级判断
- `#ifdef DOT11_EHT_BE` 行3373-3375: BW160 时设 `*cfg_eht_bw = EHT_BW_160`
- `#ifdef DOT11_EHT_BE` 行3377-3380: BW320 时设 `*cfg_eht_bw = EHT_BW_320`

**逻辑**: 请求带宽递减直到找到可用带宽

---

### 链23: `afc_check_valid_channel_by_bw` (第3387-3446行)

**声明**: `afc.c:3387` — INT

**入口**: `pAd`, `Channel`, `u1Bw`

**子调用**:
```
afc_check_valid_channel_by_bw
  ├── afc_check_req_condition(pAd)  → 链20
  └── 直接查 g_afc_channel_pwr[ColIndex][RowIndex] 表
```

**常量**: `AFC_BW_20=0`, `AFC_BW_40=1`, `AFC_BW_80=2`, `AFC_BW_160=3`, `AFC_BW_320=4` (afc.c:181-188)

**异常路径**:
- `ioctl_if < 0` → 行3395-3396, return TRUE (不做限制)
- 非6G → 行3401-3402, return TRUE
- 条件满足(非AFC区域/类型) → 行3404-3405, return TRUE
- `Channel==0` → 行3407-3408, return TRUE

---

### 链24: `afc_update_channel_params_by_bw` (第3449-3476行)

**声明**: `afc.c:3449` — INT

**入口**: `pAd`, `u1Bw`, `ifIndex`

**子调用链**:
```
afc_update_channel_params_by_bw
  ├── afc_get_cen_ch(RowIndex, u1Bw)  → 链18
  └── afc_get_ext_ch(pAd, ifIndex)    → 链19
```

**逻辑**: 对带宽内首个可用信道设置 `_afc_switch_chan_params` 的频率参数

---

### 链25: `afc_update_oper_channel_params` (第3478-3512行)

**声明**: `afc.c:3478` — VOID

**入口**: `pAd`, `ifIndex`

**子调用**:
```
afc_update_oper_channel_params
  ├── os_zero_mem(&fcfg, sizeof(fcfg))  → mt_os_util.h:39 (有源码)
  └── wlan_operate_set_phy(wdev, &fcfg) → be_export.h:334 声明 (有源码)
```

**异常路径**: `ifIndex >= MAX_BEACON_NUM` (行3483) 或 `wdev == NULL` (行3489) → return

---

### 链26: `afc_update_bw` (第3514-3553行)

**声明**: `afc.c:3514` — VOID

**入口**: `pAd`, `ifIndex`

**子调用链**:
```
afc_update_bw
  ├── os_zero_mem(&OperCh, sizeof(OperCh))  → mt_os_util.h:39 (有源码)
  ├── afc_update_oper_channel_params(pAd, ifIndex)  → 链25
  ├── hc_radio_query_by_wdev(wdev, &OperCh) → hdev_ctrl.h:212 声明 (有源码)
  ├── ap_update_rf_ch_for_mbss(pAd, wdev, &OperCh) → afc.h:340 + ap_cfg.h:307 声明 (有源码)
  ├── UpdatedRaBfInfoBwByWdev(pAd, wdev, OperCh.bw) → rtmp.h:11441 声明 (有源码)
  └── SetCommonHtVht(pAd, wdev)            → 闭源
```

**异常路径**: `ifIndex >= MAX_BEACON_NUM` (行3520) 或 `wdev == NULL` (行3526) → return

---

### 链27: `afc_update_channel_params` (第3555-3600行)

**声明**: `afc.c:3555` — INT (afc.h:344-345 extern)

**入口**: `pAd`, `ifIndex`

**子调用链**:
```
afc_update_channel_params
  ├── HcGetBandByWdev(wdev)                      → hdev_ctrl.h:118 (有源码)
  ├── afc_default_channel_available(pAd)         → 链17
  ├── afc_update_bw(pAd, ifIndex)                → 链26
  ├── MtPwrLimitTblChProc(pAd, BandIdx, ...)     → 闭源 (条件编译 SINGLE_SKU_V2)
  ├── afc_update_channel_params_by_bw(pAd, u1Bw, ifIndex)  → 链24
  └── rf_bw_2_vht_bw(_afc_switch_chan_params.oper.bw) → vht.h:118 声明 (有源码)
```

**条件编译**:
- `#ifdef SINGLE_SKU_V2` 行3570-3575: MtPwrLimitTblChProc 调用

**逻辑**:
1. 尝试默认信道可用
2. 若 BW_8080 则降级为 BW160 (行3580-3583)
3. 递减带宽直到找到可用信道

---

### 链28: `afc_use_acs_switch_channel` (第3602-3624行)

**声明**: `afc.c:3602` — INT

**入口**: `pAd`, `ifIndex`

**子调用**:
```
afc_use_acs_switch_channel
  ├── HcGetAutoChCtrl(pAd)                       → hdev_ctrl.h:198 声明 (有源码)
  └── mtk_cfg80211_auto_ch_sel(pAd, wdev)       → cfg80211.c:10551 定义 (Linux cfg80211)
      声明: ap_autoChSel.h:195
```

**逻辑**: 临时覆盖 `PartialScanACS=TRUE` 和 `AutoChannelAlg=ChannelAlgBusyTime` → 启动ACS → 恢复

**异常路径**: 非6G → return FALSE (行3623)

---

### 链29: `afc_switch_channel` (第3626-3645行)

**声明**: `afc.c:3626` — INT

**入口**: `pAd`, `ifIndex`

**子调用**:
```
afc_switch_channel
  └── afc_update_channel_params(pAd, ifIndex)  → 链27
```

**异常路径**: 信道不可用 → status=FALSE (行3639)

---

### 链30: `afc_get_min_pwr` (第3647-3653行)

**声明**: `afc.c:3647` — INT8

**逻辑**: 返回 `min(i1PwrVal, i1AfcPwr)` 但仅在 `i1AfcPwr < 126` 且 `i1PwrVal > i1AfcPwr` 时

---

### 链31: `afc_initiate_request_to_daemon` (第3655-3666行)

**声明**: `afc.c:3655` — VOID

**入口**: `pAd`, `wdev`

**逻辑**: 若6G接口UP → 设 `_is_afc_stop=FALSE`, `bAfcTimer=TRUE`, `u1AfcTimeCnt=0`

---

### 链32: `afc_beacon_init_handler` (第3668-3679行)

**声明**: `afc.c:3668` — INT

**入口**: `pAd`, `wdev`

**常量**: `AFC_LP_SP_COEX=2` (afc.h:153)

**逻辑**: 若 `HOLD状态 && !bAfcBeaconInit && 非LP_SP_COEX` → 禁止Beacon

**异常路径**: 满足条件 → wdev->bAllowBeaconing=FALSE, return FALSE

---

### 链33: `afc_check_tx_enable` (第3681-3694行)

**声明**: `afc.c:3681` — INT

**入口**: `pAd`, `wdev`

**逻辑**: 若 6G + HOLD + STANDARD_POWER → 禁止TX

---

### 链34: `afc_update_txpwr_envelope_params` (第3696-3755行)

**声明**: `afc.c:3696` — VOID

**入口**: `wdev`, `tx_pwr_bw`, `u1NValue`, `txpwr_interpretation`

**子调用**: 无外部函数，直接查 `g_afc_channel_pwr`

**逻辑**: 根据 `txpwr_interpretation` 和当前 `_afc_switch_chan_params.oper.bw` 计算发射功率包络

**异常路径**:
- `pAd == NULL` → 第3705-3708行 return
- 非6G → 第3711-3712行 return
- 非RUN状态 → 第3717-3718行 return
- `response_code != AFC_RESPONSE_TYPE_SUCCESS` → 第3728-3729行 return (只针对 client EIRP/PSD 解释)

---

### 链35: `afc_bcn_check` (第3757-3770行)

**声明**: `afc.c:3757` — INT

**入口**: `pAd`

**逻辑**: HOLD + 6G + AP → 禁止Beacon

---

### 链36: `is_afc_in_run_state` (第3771-3777行)

**声明**: `afc.c:3771` — INT

**入口**: `pAd`

**子调用**: `IS_AFC_RUN_STATE(pAd)` (afc.c:168 宏)

---

### 链37: `is_afc_stop` (第3779-3782行)

**声明**: `afc.c:3779` — INT

**入口**: 无

**返回值**: `_is_afc_stop` (afc.c:237, `static UINT _is_afc_stop = FALSE`)

---

### 链38: `afc_send_daemon_stop_event` (第3783-3797行)

**声明**: `afc.c:3783` — VOID

**入口**: `pAd`, `wdev`

**子调用**:
```
afc_send_daemon_stop_event
  ├── afc_set_wdev_to_hold(pAd, wdev)           → 链40
  └── RtmpOSWrielessEventSend(pAd->net_dev, RT_WLAN_EVENT_CUSTOM, AFC_STOP_EVENT, NULL, NULL, 0)
        → rt_os_util.h:500 声明 (有源码)
        → AFC_STOP_EVENT=0x09BC (oid.h:2249)
```

**逻辑**: 6G + 非DISABLE → 发送AFC_STOP_EVENT给daemon

---

### 链39: `afc_free_spectrum` (第3799-3805行)

**声明**: `afc.c:3799` — VOID

**入口**: 无

**逻辑**: 释放 `g_afc_Freq_range_tbl.freqRange`

**子调用**: `os_free_mem` → mt_os_util.h:28 (有源码)

---

### 链40: `afc_send_inquiry_event_timer` (第3807-3843行)

**声明**: `afc.c:3807` — VOID

**入口**: `pAd`

**子调用链**:
```
afc_send_inquiry_event_timer
  ├── afc_get_6g_wdev(pAd)                     → 链1
  └── afc_inf_up_start_inquire_request(pAd)    → 链42
```

**常量**: `AFC_INQUIRY_EVENT_TIMEOUT=2` (afc.h:71)

**异常路径**:
- 6G设备不可用 → 第3816-3819行 return
- 非6G/非AP → 第3821-3822行 return
- `!IS_AFC_ENABLED(pAd)` → 第3826-3832行, 停止timer, return

---

### 链41: `afc_check_pre_cond` (第3845-3886行)

**声明**: `afc.c:3845` — VOID

**入口**: `pAd`, `wdev`

**子调用链**:
```
afc_check_pre_cond
  ├── GetCountryRegionFromCountryCode(pAd->CommonCfg.CountryCode) → rt_channel.c:2684
  ├── afc_set_wdev_to_hold(pAd, wdev)         → 链40
  └── afc_update_state_to_disable(pAd)        → 链44
```

**逻辑**: 检查 CountryCode=US/CA + FCC区域 + 标准功率设备 → HOLD, 否则 DISABLE

**加拿大标记**: 第3862行 `CountryFlag = CANADA_COUNTRY(6)`

---

### 链42: `afc_disconnect_all_sta` (第3888-3901行)

**声明**: `afc.c:3888` — VOID

**入口**: `pAd`, `apidx`

**子调用链**:
```
afc_disconnect_all_sta
  ├── APMlmeKickOutAllSta(pAd, apidx, REASON_DEAUTH_STA_LEAVING)
  │     → ap.h:242 声明 (有源码)
  ├── entry_get(pAd, i)                      → 闭源
  └── MacTableDeleteEntry(pAd, pEntry->wcid, pEntry->Addr) → 闭源
```

**遍历**: `VALID_UCAS_ENTRY_WCID(pAd, i)` 宏 (有源码)

---

### 链43: `afc_set_wdev_to_hold` (第3903-3932行)

**声明**: `afc.c:3903` — static VOID (afc.c:243)

**入口**: `pAd`, `wdev`

**子调用链**:
```
afc_set_wdev_to_hold
  ├── UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_DISABLE_TX))
  │     → bcn.h:188 声明 (有源码)
  ├── UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG))
  │     → bcn.h:188 (用于 LP_SP_COEX)
  └── MtPwrLimitTblChProc(pAd, SKUBandIdx, ...)
        → 闭源 (条件编译: SINGLE_SKU_V2)
```

**条件编译**: `#ifdef SINGLE_SKU_V2` 行3924-3929

**状态设置**: `CurrState = AFC_HOLD(2)` (行3917)

**异常路径**:
- 已在 HOLD 状态 → 行3907-3910 return
- `wdev == NULL` → 行3913-3914 return

---

### 链44: `afc_response_fail_update_to_hold` (第3934-3942行)

**声明**: `afc.c:3934` — VOID

**入口**: `pAd`, `ifIndex`

**子调用**:
```
afc_response_fail_update_to_hold
  ├── afc_disconnect_all_sta(pAd, ifIndex)  → 链42
  └── afc_set_wdev_to_hold(pAd, wdev)       → 链43
```

**逻辑**: 仅 `AFC_STANDARD_POWER_DEVICE` 时断连所有STA

---

### 链45: `afc_update_state_to_disable` (第3944-3949行)

**声明**: `afc.c:3944` — VOID

**逻辑**: `CurrState = AFC_DISABLE(1)`

---

### 链46: `afc_enable_tx` (第3951-3977行)

**声明**: `afc.c:3951` — VOID

**入口**: `pAd`, `ifIndex`

**子调用**:
```
afc_enable_tx
  └── UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_INIT))  → bcn.h:188 (有源码)
  └── UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG)) → bcn.h:188 (有源码)
```

**状态设置**: `CurrState = AFC_RUN(3)` (行3961)

---

### 链47: `afc_inf_up_start_inquire_request` (第3979-3989行)

**声明**: `afc.c:3979` — VOID

**子调用**:
```
afc_inf_up_start_inquire_request
  └── RtmpOSWrielessEventSend(pAd->net_dev, RT_WLAN_EVENT_CUSTOM, AFC_INQ_EVENT, NULL, NULL, 0)
        → rt_os_util.h:500 (有源码)
        → AFC_INQ_EVENT=0x09BB (oid.h:2248)
```

---

### 链48: `afc_freq_range_init` (第3991-3994行)

**声明**: `afc.c:3991` — VOID

**逻辑**: `g_afc_Freq_range_tbl.NumOfOpFreqRange = 0`

---

### 链49: `afc_update_freq_num` (第3996-4004行)

**声明**: `afc.c:3996` — VOID

**入口**: `pAd`, `NumOfFreqRanges`

**子调用**: `os_alloc_mem` (mt_os_util.h:22, 有源码)

**异常路径**: 分配失败 → log (行4001-4003)

---

### 链50: `afc_update_freq_range` (第4006-4018行)

**声明**: `afc.c:4006` — VOID

**入口**: `i`, `Index`, `Frequency`

**异常路径**: `Index >= NumOfOpFreqRange` → return; `freqRange == NULL` → return

---

### 链51: `afc_update_op_class_en` (第4020-4024行)

**声明**: `afc.c:4020` — VOID

**入口**: `OpClass`, `Enable`

---

### 链52: `afc_update_op_class_channel` (第4026-4056行)

**声明**: `afc.c:4026` — VOID

**入口**: `OpClass`, `Index`, `Channel`

---

### 链53: `afc_update_op_class_channel_count` (第4058-4062行)

**声明**: `afc.c:4058` — VOID

**入口**: `OpClass`, `Index`

---

### 链54: `afc_state_machine_init` (第4064-4070行)

**声明**: `afc.c:4064` — VOID

**入口**: `pAd`, `Sm`, `Trans[]`

**子调用**:
```
afc_state_machine_init
  └── StateMachineInit(Sm, Trans, AFC_MAX_STATE=4, AFC_MAX_MSG=6, Drop, AFC_IDLE=0, AFC_MACHINE_BASE=0)
        → 闭源 (定义在 rt_state.h 或类似位置)
```

---

### 链55: `afc_init` (第4072-4083行)

**声明**: `afc.c:4072` — VOID

**入口**: `pAd`, `wdev`

**子调用**:
```
afc_init
  ├── os_zero_mem(&_afc_switch_chan_params, ...) → mt_os_util.h:39 (有源码)
  └── afc_state_machine_init(pAd, &pAd->afc_ctrl.AfcStateMachine, pAd->afc_ctrl.AfcFunc) → 链54
```

**初始化设定**:
- `bAfcTimer = FALSE`
- `u1AfcTimeCnt = 0`
- `bAfcBeaconInit = FALSE`
- `response_code = AFC_RESPONSE_INIT_VALUE(0xFFFE)`

---

### 链56: `afc_test_mode` (第4085-4273行)

**声明**: `afc.c:4085` — INT

**入口**: `pAd`, `arg`

**类型**: `iwpriv` 接口 (`rakx0 set AFCtest=...`)

**子调用链**:
```
afc_test_mode
  ├── get_wdev_by_ioctl_idx_and_iftype(pAd, pObj->ioctl_if, pObj->ioctl_if_type)  → rtmp.h:12650 (有源码)
  ├── afc_set_wdev_to_hold(pAd, wdev)            → 链43
  ├── afc_fill_void_params(pAd)                  → afc.c:469 (静态)
  ├── afc_show_afc_params(pAd)                   → afc.c:1650 (静态)
  ├── afc_update_pwr_limit_table(pAd)            → afc.c:1160 (静态)
  ├── afc_update_auto_channel_skip_list(pAd)     → 链16
  ├── SetSKUCtrl(pAd, "1")                       → cmm_cfg.c:6104
  ├── SetBfBackoffCtrl(pAd, "1")                 → cmm_cfg.c:6413
  ├── afc_switch_channel(pAd, ifIndex)           → 链29
  └── afc_enable_tx(pAd, ifIndex)                → 链46
```

**测试模式枚举** (afc.c:205-212):
- `AFC_TEST_DISABLE=0` → 回到 LPI
- `AFC_TEST_PSD_SP=1` → 固定PSD功率
- `AFC_TEST_EIRP_SP=2` → 固定EIRP功率(逐带宽)
- `AFC_TEST_PSD_EVENT=3` → 用预置频率-PSD数据模拟
- `AFC_TEST_CH_EVENT=4` → 用预置信道-EIRP数据模拟

**异常路径**:
- `arg == NULL` → 第4111-4113行 return FALSE
- 各种缺少参数的分支 → return FALSE

---

## 关键数据结构（段2内使用）

| 数据结构 | 定义位置 | 用途 |
|---|---|---|
| `g_afc_channel_pwr[16][59]` | afc.c:224 | 全局功率限制表 |
| `g_afc_Freq_range_tbl` | afc.c:225 (struct afc_inquiredFrequencyRange) | 频率范围表 |
| `g_afc_opclass_skip_channel` | afc.c:226 (struct afcSkipChannelOpClass) | OP分类跳过信道 |
| `_afc_switch_chan_params` | afc.c:234 (struct afc_channel_switch_params) | 信道切换参数 |
| `_afc_daemon_lock` | afc.c:236 UINT, 默认TRUE | daemon通信锁 |
| `_is_afc_stop` | afc.c:237 static UINT, 默认FALSE | 停止标记 |
| `max_afc_chan_idx[3][5]` | afc.c:214-221 | 各UNII区最大信道索引 |

---

## 有源码汇总

以下函数/符号仅有声明无开源定义（闭源或在其他未开源模块）：

| 符号 | 声明位置 | 边界类型 |
|---|---|---|
| `get_wdev_by_ioctl_idx_and_iftype` | rtmp.h:12650 | 声明在include，定义在有源码 |
| `os_alloc_mem` | mt_os_util.h:22 | 平台抽象层有源码 |
| `os_free_mem` | mt_os_util.h:28 | 平台抽象层有源码 |
| `os_zero_mem` | mt_os_util.h:39 | 平台抽象层有源码 |
| `RtmpOSWrielessEventSend` | rt_os_util.h:500 | Linux平台实现有源码 |
| `UpdateBeaconHandler` | bcn.h:188 | 有源码 |
| `APMlmeKickOutAllSta` | ap.h:242 | 有源码 |
| `StateMachineInit` | — | 闭源（引用但未定义在开源头） |
| `HcGetBandByWdev` | hdev_ctrl.h:118 | 有源码 |
| `HcGetAutoChCtrl` | hdev_ctrl.h:198 | 有源码 |
| `hc_radio_query_by_wdev` | hdev_ctrl.h:212 | 有源码 |
| `wlan_operate_set_phy` | be_export.h:334 | 有源码 |
| `wlan_operate_get_ht_bw` | be_export.h:284 | 有源码 |
| `wlan_operate_get_ext_cha` | be_export.h:287 | 有源码 |
| `wlan_config_get_ht_bw` | config_export.h:194 | 有源码 |
| `wlan_config_get_ext_cha` | config_export.h:252 | 有源码 |
| `wlan_config_get_ch_band` | config_export.h:251 | 有源码 |
| `ht_ext_cha_adjust` | chlist.h:163 | 有源码 |
| `rf_bw_2_vht_bw` | vht.h:118 | 有源码 |
| `ap_update_rf_ch_for_mbss` | ap_cfg.h:307 | 有源码 |
| `UpdatedRaBfInfoBwByWdev` | rtmp.h:11441 | 有源码 |
| `SetCommonHtVht` | — | 闭源（无公开声明） |
| `MtPwrLimitTblChProc` | — | 有源码 |
| `is_testmode_wdev` | — | 有源码 |
| `entry_get` | — | 有源码 |
| `MacTableDeleteEntry` | — | 有源码 |
| `GetCountryRegionFromCountryCode` | → rt_channel.c:2684 (开源) | **开源**（例外） |
| `SetSKUCtrl` | cmm_cfg.c:6104 (开源) | **开源** |
| `SetBfBackoffCtrl` | cmm_cfg.c:6413 (开源) | **开源** |
| `mtk_cfg80211_auto_ch_sel` | cfg80211.c:10551 (开源) | **开源** |
| `mtk_cfg80211_vndr_cmd_reply_msg` | cfg80211.c:4163 (开源) | **开源** |
| `get_channelset_by_reg_class` | op_class.c:874 (开源) | **开源** |
| `get_channel_set_num` | op_class.c:674 (开源) | **开源** |

---

## 条件编译宏位置汇总

| 宏 | 位置 | 作用域 | 备注 |
|---|---|---|---|
| `CONFIG_6G_AFC_SUPPORT` | afc.c:24,4275 | 整个文件 | 未定义则整个文件为空 |
| `RT_CFG80211_SUPPORT` | afc.c:2973-2976 | `nl80211_afc_daemon_channel_info` | Linux cfg80211 vendor命令回复 |
| `DOT11_EHT_BE` | afc.c:3352-3355, 3357-3360, 3373-3375, 3377-3380 | `afc_get_available_bw` | EHT 320MHz 支持 |
| `SINGLE_SKU_V2` | afc.c:3570-3575, 3924-3929 | `afc_update_channel_params`, `afc_set_wdev_to_hold` | V2 SKU 功率表处理 |

**注**: 被调函数内部（如 get_channelset_by_reg_class）也有 `DOT11_EHT_BE`、`DOT11_HE_AX`、`DOT11_VHT_AC` 条件编译，本文档限于段2范围不再展开。

---

## 异常/错误路径关键位置

| 位置 | 函数 | 错误条件 | 行为 | 返回值 |
|---|---|---|---|---|
| 2526 | nl80211_afc_daemon_response | AFC未启用 | log | NDIS_STATUS_RESOURCES |
| 2537 | nl80211_afc_daemon_response | 无6G接口 | log | NDIS_STATUS_RESOURCES |
| 2547 | nl80211_afc_daemon_response | daemon锁被占 | — | NDIS_STATUS_RESOURCES |
| 2561 | nl80211_afc_daemon_response | response_code非0 | 设NO_RESPONSE→hold | NDIS_STATUS_FAILURE |
| 2582 | nl80211_afc_daemon_response | 信道切换失败 | hold | NDIS_STATUS_FAILURE |
| 2591 | nl80211_afc_daemon_response | 无有效信道 | hold | NDIS_STATUS_FAILURE |
| 2597 | nl80211_afc_daemon_response | AFC响应超时/无效 | NO_RESPONSE→hold | NDIS_STATUS_FAILURE |
| 2933 | nl80211_afc_daemon_channel_info | 内存分配失败 | goto error | NDIS_STATUS_FAILURE |
| 2942 | nl80211_afc_daemon_channel_info | 无6G接口 | goto error | NDIS_STATUS_RESOURCES |
| 2949 | nl80211_afc_daemon_channel_info | AFC未启用 | goto error | NDIS_STATUS_FAILURE |
| 2962 | nl80211_afc_daemon_channel_info | 区域非FCC | goto error + 不设region | NDIS_STATUS_FAILURE |
| 3016 | afc_pwr_calculation | 无6G设备 | 返回原值 | i1PwrValue(无降级) |
| 3024 | afc_pwr_calculation | 非RUN状态 | 返回原值 | i1PwrValue(无降级) |
| 3673 | afc_beacon_init_handler | HOLD且未初始化且非LP_SP | 禁止beacon | FALSE |
| 3683 | afc_check_tx_enable | HOLD+6G+标准功率 | 禁止TX | FALSE |
| 3907 | afc_set_wdev_to_hold | 已在HOLD | return | void |
| 3913 | afc_set_wdev_to_hold | wdev为NULL | return | void |

---

## 锁、内存、循环纪要

- **锁变量**: `_afc_daemon_lock` (afc.c:236, 默认TRUE) — 行2547读取检查
- **停止标志**: `_is_afc_stop` (afc.c:237, static) — 行3781/3789读写
- **内存动态分配**:
  - 行2932: `os_alloc_mem(pAd, &afc_data, size)` — daemon_channel_info
  - 行2938: `memset(afc_data, 0, size)`
  - 行2986: `os_free_mem(afc_data)`
  - 行3999: `os_alloc_mem(pAd, &g_afc_Freq_range_tbl.freqRange, size)` — update_freq_num
  - 行2403: `memset` 重置 afc_txpwr_info (非堆, 结构体嵌入)
- **循环高耗时位置**:
  - 行2245-2258: UNII-5 PSD更新 (24次)
  - 行2263-2273: UNII-6 PSD (24次, 仅CA国家)
  - 行2279-2291: UNII-7 PSD (24次)
  - 行2312-2379: EIRP各带宽查找
  - 行2618-2636: OP Class 131填充 (59次 × NUM_TO_SKIP)
  - 行3208-3226: skip_list更新 (59次 × MAX_NUM_OF_CHANNELS)

---

## 末尾汇总8项

### 1. 调用链总条数
**56条主调用链**（含所有段2内定义的函数）  
展开全部子调用后共涉及约 **89次函数调用**（不含宏展开）

### 2. 涉及文件清单
| 文件 | 行数范围 |
|---|---|
| `common/afc.c` | 1-4275 (全部) |
| `include/afc.h` | 1-399 (全部) |
| `include/rtmp_def.h` | 305,316,643 (宏定义) |
| `include/rtmp.h` | 8735,8737,12650,12804,12808,11441 |
| `common/op_class.c` | 674-685, 874-... |
| `common/rt_channel.c` | 2684-... (GetCountryRegionFromCountryCode) |
| `common/cmm_cfg.c` | 6104, 6413 |
| `os/linux/cfg80211/cfg80211.c` | 4163, 10551 |
| `include/hdev_ctrl.h` | 118, 198, 212 |
| `include/common/config_export.h` | 194, 251, 252 |
| `include/common/mgmt/be_export.h` | 284, 287, 334 |
| `include/common/mt_os_util.h` | 22-39 |
| `include/bcn.h` | 188 |
| `include/ap/ap.h` | 242 |
| `include/ap/ap_cfg.h` | 307 |
| `include/ap/ap_autoChSel.h` | 195 |
| `include/rt_os_util.h` | 500 |
| `include/vht.h` | 118 |
| `include/chlist.h` | 163 |
| `include/oid.h` | 2248-2249 |
| `include/chip/common.h` | 29-71 |
| `include/hw_ctrl/phy/txpwr/single_sku.h` | 152-154 |

### 3. 有条件声明无定义的函数（仅有头文件声明，无源码定义）

| 函数 | 声明位置 |
|---|---|
| `StateMachineInit` | 无公开声明（推测在闭源`rt_state.h`或类似位置） |
| `SetCommonHtVht` | 无公开声明 |
| `MtPwrLimitTblChProc` | 无公开声明 |
| `is_testmode_wdev` | 无公开声明 |
| `entry_get` | 无公开声明 |
| `MacTableDeleteEntry` | 无公开声明 |

这些函数构成了**有源码**的核心——它们直接操作硬件/FW状态或底层操作系统资源。

### 4. 条件编译宏位置汇总
| 宏 | 文件:行 | 影响函数 |
|---|---|---|
| `#ifdef CONFIG_6G_AFC_SUPPORT` | afc.c:24 | 整个文件 |
| `#ifdef RT_CFG80211_SUPPORT` | afc.c:2973 | nl80211_afc_daemon_channel_info |
| `#ifdef DOT11_EHT_BE` | afc.c:3352,3357,3373,3377 | afc_get_available_bw |
| `#ifdef SINGLE_SKU_V2` | afc.c:3570,3924 | afc_update_channel_params, afc_set_wdev_to_hold |
| `#ifdef DOT11_EHT_BE` | op_class.c:888 (被调) | get_channelset_by_reg_class |
| `#ifdef DOT11_HE_AX` | op_class.c:897 (被调) | get_channelset_by_reg_class |
| `#ifdef DOT11_VHT_AC` | op_class.c:907 (被调) | get_channelset_by_reg_class |

### 5. 函数指针注册和调用位置
- **状态机注册**: `afc_state_machine_init` (afc.c:4064-4070)
  - 调用 `StateMachineInit()` → 传入 `pAd->afc_ctrl.AfcFunc` (AFC_FUNC_SIZE=24 个函数指针)
  - 初始化状态: `AFC_IDLE(0)`, 基址: `AFC_MACHINE_BASE(0)`
  - `Drop` 函数作为默认处理函数
- **状态机使用**（段1中）: `event_afc_handler` (afc.h:349 声明) 处理状态转移
- 段2内无直接函数指针调用，状态通过 `CurrState` 枚举值检查和切换

### 6. 返回值未检查位置
| 行号 | 函数 | 未检查的返回值 |
|---|---|---|
| 2303 | afc_update_eirp | `get_wdev_by_ioctl_idx_and_iftype` — 未检查wdev是否为NULL |
| 2310 | afc_update_eirp | `get_channel_set_num` — 但channel_set已在上方检查 |
| 2506 | afc_update_params_from_response | `*(UINT16 *)&buf_data[idx-2]` 读取 — 用于next idx但未校验合理性 |
| 2969 | nl80211_afc_daemon_channel_info | `GetCountryRegionFromCountryCode` — 仅在条件判断中使用 |
| 3616 | afc_use_acs_switch_channel | `mtk_cfg80211_auto_ch_sel` — 返回值未用于错误处理 |
| 3845 | afc_check_pre_cond | `GetCountryRegionFromCountryCode` 返回值在条件表达式外未使用 |

### 7. 静默错误位置（错误被记录但不影响流程/返回值）
| 行号 | 位置 | 问题 |
|---|---|---|
| 2493 | afc_update_params_from_response | RESPONSE TLV处理后直接 idx += sub_len，未校验idx有效性 |
| 2932-2936 | nl80211_afc_daemon_channel_info | 内存分配失败仅log，goto error后os_free_mem(NULL)安全 |
| 3999-4003 | afc_update_freq_num | 内存分配失败仅log，freqRange为NULL，后续写操作在afc_update_freq_range中有NULL检查 |
| 4008-4012 | afc_update_freq_range | Index越界/NULL检查是安全防护，但无错误log |
| 4028 | afc_update_op_class_channel | OpClass越界直接return无log |

### 8. 涉及的其他模块
| 模块 | 交互方式 | 说明 |
|---|---|---|
| **cfg80211 (Linux内核)** | `mtk_cfg80211_vndr_cmd_reply_msg` | 向用户态回复vendor命令 |
| **cfg80211 ACS** | `mtk_cfg80211_auto_ch_sel` | 自动信道选择 |
| **Hardware Abstraction (Hdev)** | `HcGetBandByWdev`, `HcGetAutoChCtrl`, `hc_radio_query_by_wdev` | 硬件抽象层，有源码 |
| **Beacon Management** | `UpdateBeaconHandler` | 信标控制，有源码 |
| **Power Table (SKU)** | `SetSKUCtrl`, `SetBfBackoffCtrl`, `MtPwrLimitTblChProc` | SKU功率表控制 |
| **Channel/Freq Management** | `wlan_operate_set_phy`, `wlan_operate_get_*`, `wlan_config_get_*`, `ht_ext_cha_adjust`, `rf_bw_2_vht_bw` | 无线信道配置，有源码 |
| **AP Management** | `APMlmeKickOutAllSta`, `ap_update_rf_ch_for_mbss`, `UpdatedRaBfInfoBwByWdev`, `SetCommonHtVht` | AP核心管理，有源码 |
| **Platform/OS Abstraction** | `os_alloc_mem`, `os_free_mem`, `os_zero_mem`, `RtmpOSWrielessEventSend` | 平台抽象层 |
| **Regulatory** | `GetCountryRegionFromCountryCode`, `get_channelset_by_reg_class`, `get_channel_set_num` | 法规合规层 |
| **ST/Auth** | `entry_get`, `MacTableDeleteEntry` | STA管理，有源码 |
| **State Machine** | `StateMachineInit`, `Drop` | 状态机框架 |
| **OpClass** | `get_channelset_by_reg_class`, `get_channel_set_num` | 频谱操作分类 |

---

## 备注

- **无 EXPORT_SYMBOL**: afc.c 内所有函数均未使用 `EXPORT_SYMBOL`，表明它们在同模块内链接，不向内核其他部分导出符号。边界标记为"闭源内部全局变量"。
- **Vendor命令交互**: `nl80211_afc_daemon_channel_info` 和 `nl80211_afc_daemon_response` 是AFC段与外部daemon通信的两大入口，前者通过 cfg80211 回复用户态 vendor 命令，后者接收 daemon 异步响应。
- **信道切换时序**: `afc_update_channel_params` → `afc_update_bw` → `wlan_operate_set_phy` + `hc_radio_query_by_wdev` + `ap_update_rf_ch_for_mbss` + `UpdatedRaBfInfoBwByWdev` + `SetCommonHtVht` — 这是完整的信道硬件切换链路，全部闭环到驱动有源码。
