# ap_autoChSel.c 段2（3067-4528行）全链追溯报告

## 追溯日期：2026-07-11
## 目标文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_autoChSel.c`
## 总行数：4528行，段2：3067-4528行

---

## 段2覆盖范围（6个子模块）

| 编号 | 子模块 | 行区间 | 函数数 |
|------|--------|--------|--------|
| 2.1 | 信道列表构建by BW | 3067-3298 | 2 |
| 2.2 | 扫描驱动 | 3311-3383 | 1 |
| 2.3 | 扫描状态机(查找/选择/扫描/超时) | 3397-3912 | 8 |
| 2.4 | ACS状态机初始化 | 3926-3983 | 2 |
| 2.5 | ACS配置接口 | 4061-4284 | 10 |
| 2.6 | AutoChannelSelCheck/Debug proc | 4287-4528 | 5 |

---

## 2.1 信道列表构建by BW（3067-3298）

### 2.1.1 `update_channel_bw_by_group`（3067-3077）

**定义**: `ap_autoChSel.c:3067`
**签名**: `static VOID update_channel_bw_by_group(AUTOCH_SEL_CH_LIST *pACSChList, UCHAR ChIdx, UCHAR ChNum, UCHAR Bw, UCHAR CentralChannel)`
**调用链**: 段内被`build_acs_scan_ch_list_by_bw`调用

```
入口 → pACSChList[ChIdx]指针
  ├─ for (idx=0; idx<ChNum; idx++)               // 行3071
  │  ├─ pACSChList[ChIdx+idx].BwCap = TRUE;      // 行3072
  │  ├─ pACSChList[ChIdx+idx].Bw = Bw;           // 行3073
  │  ├─ pACSChList[ChIdx+idx].CentralChannel = CentralChannel; // 行3074
  │  └─ pACSChList[ChIdx+idx].BuildDone = TRUE;  // 行3075
  └─ 无返回值
```

**关键变量**: ChIdx+idx组合索引连续覆盖一个BW group内的所有信道
**异常路径**: 无（不校验pACSChList==NULL）
**边界**: 纯段内函数，无外部依赖

---

### 2.1.2 `build_acs_scan_ch_list_by_bw`（3079-3298）

**定义**: `ap_autoChSel.c:3079`
**签名**: `VOID build_acs_scan_ch_list_by_bw(IN RTMP_ADAPTER *pAd, IN struct wifi_dev *pwdev, IN UCHAR ucChBand, IN struct _AUTOCH_SEL_CH_LIST *pACSChList, IN UCHAR bw)`

**调用链**:

```
入口
  ├─ hc_get_channel_ctrl(pAd->hdev_ctrl)            // 行3092
  │   └─ 定义: hdev_ctrl.c:1693
  │       → return &ctrl->ChCtrl;                    // 结构体字段读取
  │
  ├─ HcGetAutoChCtrl(pAd)                            // 行3093
  │   └─ 定义: hdev_ctrl.c:1286
  │       → return &pHwResource->PhyCtrl.AutoChCtrl; // 三级指针追溯
  │
  ├─ [DOT11_VHT_AC] get_ch_array(BW_80/BW_160...)   // 行3096-3097
  │   └─ 定义: mgmt_vht.c:324
  │       → 按ch_band和bw返回vht_ch_40M/vht_ch_80M/vht_ch_160M等（静态数组）
  │
  ├─ [DOT11_EHT_BE] get_eht_ch_array(BW_320...)     // 行3099
  │   └─ 定义: mgmt_eht.c:2458
  │       → 按ch_band和bw返回eht_ch_40M/eht_ch_80M/eht_ch_160M/eht_ch_320M_6G等（静态数组）
  │
  └─ 第一层循环：遍历pChCtrl->ChList（行3103-3134）
      ├─ IsValidChannel(pAd, pChCtrl->ChList[ChIdx].Channel, pwdev)  // 行3105
      │   └─ 定义: rt_channel.c:2697
      │       → 检查信道在ChannelList中的有效性
      │
      ├─ AutoChannelSkipListCheck(pAd, ...)          // 行3108
      │   定义: ap_autoChSel.c (段1，260行附近)
      │   → 检查跳过列表
      │
      ├─ [BACKGROUND_SCAN_SUPPORT] RadarChannelCheck // 行3112
      │   定义: cmm_radar.c:51 → 检查是否雷达信道
      │
      ├─ [WIFI_MD_COEX_SUPPORT] IsChannelSafe / IsPwrChannelSafe // 行3117
      │   定义: safe_chn.c:743 / 777
      │   → 检查信道安全性（共存）
      │
      └─ 填充pACSChList[ChListNum56G]
          ├─ .Channel = pChCtrl->ChList[ChIdx].Channel  // 行3121
          ├─ .CentralChannel = ...Channel                // 行3122
          ├─ .BwCap = FALSE                              // 行3123
          ├─ .BuildDone = FALSE                          // 行3124
          ├─ .SkipChannel = FALSE                        // 行3125
          ├─ .Priority = pChCtrl->ChList[ChIdx].Priority // 行3126
          └─ [CONFIG_6G_SUPPORT] .PSC_Ch                 // 行3129

  └─ 第二层循环：按BW构建ACS信道列表（行3139-3221）
      ├─ bw==BW_20:                                    // 行3140-3146
      │   └─ [CONFIG_6G_AFC_SUPPORT] afc_check_valid_channel_by_bw(pAd, ch, BW_20)
      │       定义: afc.c:3387
      │       → 检查AFC允许的带宽
      │
      ├─ bw==BW_40:                                    // 行3147-3167
      │   ├─ 调用 Get56GBandChOffset()                 // 行3152
      │   │   定义: ap_autoChSel.c:67（static inline）
      │   │   → 5G: 36/44/52...返1, 40/48/56...返-1
      │   │   → 6G: ch%8==1返1, ch%8==5返-1
      │   ├─ 调用 update_channel_bw_by_group(..., 2, BW_40, ...) // 行3156
      │   └─ [DFS_VENDOR10_CUSTOM_FEATURE] IS_SUPPORT_V10_DFS   // 行3160
      │       定义: radar.h:89 → pAd->CommonCfg.DfsParameter.bDFSV10Support && bDfsEnable && bIEEE80211H
      │
      ├─ bw==BW_80:                                    // 行3167-3186
      │   ├─ vht_cent_ch_freq(prim_ch, VHT_BW_80, ucChBand)  // 行3177
      │   │   定义: mgmt_vht.c:549 → 查vht_ch_layout表找cent_freq_idx
      │   └─ update_channel_bw_by_group(..., 4, BW_80, ...)   // 行3178
      │
      ├─ bw==BW_160:                                   // 行3187-3201
      │   └─ vht_cent_ch_freq(..., VHT_BW_160, ...)           // 行3196
      │       update_channel_bw_by_group(..., 8, BW_160, ...)  // 行3197
      │
      └─ [DOT11_EHT_BE] bw==BW_320:                   // 行3204-3220
          └─ eht_cent_ch_freq(pwdev, ..., EHT_BW_320, ...)    // 行3213
              定义: mgmt_eht.c:2498 → 查eht_ch_layout表找cent_freq_idx
              update_channel_bw_by_group(..., 16, BW_320, ...) // 行3214

  └─ 第三层循环：筛选BwCap==TRUE的信道至AutoChSelChList（行3235-3258）
      ├─ [CONFIG_6G_SUPPORT] PSC_ACS跳过非PSC信道          // 行3239-3244
      └─ 比较CurMaxChPrio与MaxChPriority                   // 行3262-3263

  └─ 第四段：回退逻辑（行3268-3297）
      ├─ bw==BW_320 → 递归build_acs_scan_ch_list_by_bw(..., BW_160)  // 行3270
      ├─ bw==BW_160 → 递归build_acs_scan_ch_list_by_bw(..., BW_80)   // 行3272
      ├─ bw==BW_80  → 条件分支:
      │   ├─ Is40MHzForbid(pChCtrl) → BW_20              // 行3275-3276
      │   │   定义: cmm_sync.c:1673 → pChCfg->bw40_forbid
      │   └─ else → BW_40                                 // 行3278
      ├─ bw==BW_40  → BW_20                               // 行3281
      ├─ CurMaxChPrio过低 → MaxChPriority--再递归           // 行3284-3288
      └─ else → error log                                  // 行3292
```

**条件编译标注**:

| 宏 | 行号 | 作用 | 当前配置状态 |
|----|------|------|------------|
| `DOT11_VHT_AC` | 3094 | 启用VHT信道布局表 | 可能启用（MT7988支持VHT） |
| `DOT11_EHT_BE` | 3098, 3203 | 启用EHT 320MHz | 可能启用（MT7988是Wi-Fi 7） |
| `BACKGROUND_SCAN_SUPPORT` | 3111 | 启用后台扫描跳DFS | 不确定 |
| `WIFI_MD_COEX_SUPPORT` | 3116 | 启用多模共存安全检查 | 不确定 |
| `CONFIG_6G_SUPPORT` | 3128, 3238 | 启用6G支持 | 不确定 |
| `CONFIG_6G_AFC_SUPPORT` | 3141, 3148, 3168, 3188, 3205 | 启用AFC带宽检查 | 不确定 |
| `DFS_VENDOR10_CUSTOM_FEATURE` | 3159 | 启用Vendor10 DFS定制 | 不确定 |
| `ACS_CTCC_SUPPORT` | 3182 | 启用CTCC运营商ACS | 不确定 |

**返回值处理**: VOID无返回值，结果写入`pAutoChCtrl->AutoChSelCtrl.AutoChSelChList[]`和`.ChListNum`
**异常路径**: 
- ChListNum==0时递归降带宽重试（行3268-3293）
- CurMaxChPrio过低时降低MaxChPriority重试（行3286-3288）
- 无内存分配，无显式错误返回

---

## 2.2 扫描驱动 - 5G/6G信道列表构建（3311-3383）

### `AutoChSelBuildChannelListFor56G`（3311-3383）

**定义**: `ap_autoChSel.c:3311`
**签名**: `VOID AutoChSelBuildChannelListFor56G(IN RTMP_ADAPTER *pAd, IN struct wifi_dev *pwdev, IN UCHAR ucChBand)`

**调用链**:

```
入口
  ├─ wlan_config_get_ht_bw(pwdev)                    // 行3319
  │   定义: config_ht.c:350 → 读pwdev->ht_cfg字段
  ├─ wlan_config_get_vht_bw(pwdev)                   // 行3320
  │   定义: config_vht.c:144 → 读pwdev->vht_cfg字段
  ├─ [DOT11_EHT_BE] wlan_config_get_eht_bw(pwdev)    // 行3326
  │   定义: config_eht系列 → 读pwdev->eht_cfg字段
  ├─ hc_get_channel_ctrl(pAd->hdev_ctrl)             // 行3322
  ├─ HcGetAutoChCtrl(pAd)                            // 行3323
  ├─ NULL检查 pChCtrl → return                       // 行3329-3331
  ├─ [CONFIG_6G_AFC_SUPPORT] afc_get_available_bw    // 行3335-3336
  │   定义: afc.c:3337 → 按AFC限制调整可用带宽
  │
  ├─ 带宽优先级选择（行3351-3369）
  │   ├─ cfg_ht_bw != BW_40   → bw = BW_20
  │   ├─ cfg_vht_bw==VHT_BW_2040 → bw = BW_40
  │   ├─ cfg_vht_bw (80/8080) → bw = BW_80
  │   ├─ cfg_vht_bw==160 && cfg_eht_bw!=320 → bw = BW_160
  │   ├─ [DOT11_EHT_BE] cfg_eht_bw==320 → bw = BW_320
  │   └─ else → error log
  │
  ├─ Is40MHzForbid(pChCtrl) && bw==BW_40 → bw=BW_20 // 行3371-3372
  ├─ GetMaxChannelPriority(pAd)                      // 行3376
  │   定义: ap_ch_prio.c:379 → 遍历信道优先级表取最大值
  ├─ ACS_final_bw = bw                               // 行3380
  ├─ os_alloc_mem(NULL, &pACSChList, (MAX_NUM_OF_CHANNELS+1)*sizeof(AUTOCH_SEL_CH_LIST))  // 行3342
  │   定义: rt_linux.c:3051 → kmalloc包装
  │   异常: 返回NULL → error log + return             // 行3343-3347
  ├─ os_zero_mem(pACSChList, size)                    // 行3348
  │   定义: rt_linux.c:3153 → memset包装
  ├─ build_acs_scan_ch_list_by_bw(pAd, pwdev, ucChBand, pACSChList, bw)  // 行3381
  └─ os_free_mem(pACSChList)                         // 行3382
     定义: rt_linux.c:3129 → kfree包装
```

**内存管理**: 
- 行3342: `os_alloc_mem`分配MAX_NUM_OF_CHANNELS+1个条目
- 行3348: `os_zero_mem`清零
- 行3382: `os_free_mem`释放
- 行3343: NULL检查+提前返回（内存泄漏风险：跳过早期return后未释放已分配内存？——此处检查在分配后立即做，安全）

**返回值处理**: VOID
**异常路径**: pChCtrl==NULL（行3329-3331）、pACSChList==NULL（行3343-3347）
**有源码**: os_alloc_mem→kmalloc（Linux内核API），到此处已是内核边界

---

## 2.3 扫描状态机（3397-3912）

### 2.3.1 `AutoChSelFindScanChIdx`（3397-3421）

**定义**: `ap_autoChSel.c:3397`
**签名**: `CHAR AutoChSelFindScanChIdx(RTMP_ADAPTER *pAd, struct wifi_dev *pwdev, CHAR LastScanChIdx)`

```
入口
  ├─ HcGetAutoChCtrl(pAd)                           // 行3403
  ├─ LastScanChIdx==-1 → ScanChIdx=0                // 行3405-3406
  ├─ else → ScanChIdx = LastScanChIdx + 1            // 行3408
  │   [ACS_CTCC_SUPPORT] 比较 pChannelInfo->channel_list_num  // 行3410
  │   !ACS_CTCC_SUPPORT] 比较 AutoChSelCtrl.ChListNum         // 行3412
  │   超限 → ScanChIdx = -1                          // 行3414
  └─ return ScanChIdx                               // 行3420
```

### 2.3.2 `SelectBestV10Chnl_From_List`（3424-3468）`[DFS_VENDOR10_CUSTOM_FEATURE]`

**定义**: `ap_autoChSel.c:3424`
**签名**: `UINT8 SelectBestV10Chnl_From_List(RTMP_ADAPTER *pAd, UCHAR band_idx)`

```
入口
  ├─ 遍历MBSSID找band_idx匹配的wdev                 // 行3435-3440
  │  └─ HcGetBandByWdev(wdev)                       // 行3437
  │      定义: hdev_ctrl.c:594
  ├─ [IS_DFS_V10_ACS_VALID(pAd)]                    // 行3445
  │   定义: radar.h:94 → bV10ChannelListValid==TRUE
  │   ├─ 遍历DfsV10SortedACSList                    // 行3447-3464
  │   │  ├─ .isConsumed跳过                          // 行3449-3453
  │   │  └─ CheckNonOccupancyChannel(pAd, wdev, ch) // 行3455
  │   │      定义: cmm_radar.c:492 → 检查NOP状态
  │   └─ 找到→标记isConsumed=TRUE+break              // 行3461-3463
  └─ return Best_Channel                            // 行3466
```

### 2.3.3 `ChannelInfoResetNew`（3471-3482）`[OFFCHANNEL_SCAN_FEATURE]`

```
入口
  ├─ HcGetAutoChCtrl(pAd)                           // 行3474
  ├─ NdisZeroMemory(ch_info, sizeof(CHANNELINFO))    // 行3478
  │   定义: rt_linux.c → memset
  └─ current_channel_index = 0                      // 行3479
```

### 2.3.4 `AutoChSelScanNextChannel`（3490-3667）

**定义**: `ap_autoChSel.c:3490`
**签名**: `VOID AutoChSelScanNextChannel(RTMP_ADAPTER *pAd, struct wifi_dev *pwdev)`

这是段2最复杂的函数，覆盖177行（3490-3667）。

```
入口
  ├─ 变量声明（行3494-3512）
  │  ├─ HcGetAutoChCtrl(pAd)                        // 行3501
  │  ├─ RALINK_TIMER_STRUCT *ScanTimer              // 行3513
  │  ├─ Idx = ScanChIdx                             // 行3514
  │  └─ [AP_QLOAD_SUPPORT] QLOAD_DOES_ALARM_OCCUR    // 行3519
  │      定义: rtmp.h:5463 → FlgQloadAlarmIsSuspended==TRUE
  │      影响: wait_time 200→400ms
  │
  ├─ 分支1: ScanChIdx==-1（扫描结束→选最佳信道）    // 行3524-3601
  │   ├─ [ACS_CTCC_SUPPORT] 多分支选信道            // 行3526-3533
  │   │  ├─ select_clear_channel_busy_time(pAd, pwdev)    // 行3529
  │   │  │   定义: ap_autoChSel.c:1423（段1）
  │   │  ├─ select_clear_channel_bw_160M(pAd, pwdev)      // 行3531
  │   │  │   定义: ap_autoChSel.c:1353（段1）
  │   │  └─ SelectClearChannelBusyTime(pAd, pwdev)         // 行3533
  │   │      定义: ap_autoChSel.c:1844（段1）
  │   │
  │   ├─ [非ACS_CTCC]选信道分支                     // 行3536-3544
  │   │  ├─ [CONFIG_6G_SUPPORT] PSC_ACS → SelectClearChannelForPSC6G  // 行3537-3538
  │   │  │   定义: ap_autoChSel.c:2551（段1）
  │   │  ├─ ChannelAlgApCnt → SelectClearChannelApCnt(pAd, pwdev)      // 行3541-3542
  │   │  │   定义: ap_autoChSel.c:626（段1）
  │   │  └─ else → SelectClearChannelBusyTime(pAd, pwdev)              // 行3543-3544
  │   │      定义: ap_autoChSel.c:1844（段1）
  │   │
  │   ├─ [AP_SCAN_SUPPORT] scan_ch_restore(pAd, OPMODE_AP, pwdev)     // 行3551-3553
  │   │   定义: scan.c:164 → 恢复原信道
  │   │
  │   ├─ 恢复Beacon发送（行3555-3563）
  │   │  └─ UpdateBeaconHandler(pAd, bss_wdev, BCN_REASON(BCN_UPDATE_ENABLE_TX))
  │   │      定义: bcn.c:1556 → 重新使能Beacon发送
  │   │
  │   ├─ 切信道: rtmp_set_channel(pAd, pwdev, NewCh)  // 行3568
  │   │   定义: cmm_info.c:3027
  │   │   → 检查wdev/pDot11h/Radio状态→调用底层切信道
  │   │   返回值未检查 → 仅打印error log（行3569-3572）
  │   │
  │   ├─ [TR181_SUPPORT] ACS触发统计                // 行3573-3587
  │   │
  │   ├─ RTMPSendWirelessEvent(pAd, IW_CHANNEL_CHANGE_EVENT_FLAG, ...)  // 行3590
  │   ├─ ACSChStat = ACS_CH_STATE_SELECTED           // 行3591
  │   ├─ 状态机回IDLE + RTMP_OS_COMPLETE             // 行3593-3597
  │   └─ MibBucket恢复 + auto_ch_score_flag复位      // 行3599-3601
  │
  ├─ 分支2: PartialScanACS && RestoreFlag            // 行3602-3606
  │   └─ [AP_SCAN_SUPPORT] ACS_Restore_During_Partial_Scan(pAd, pwdev)
  │       定义: ap_autoChSel.c:3992（段2内）
  │
  └─ 分支3: 普通扫描（行3607-3666）
      ├─ CurrState = AUTO_CH_SEL_SCAN_LISTEN          // 行3609
      ├─ Idx范围检查 -> return                         // 行3610-3614
      ├─ [ACS_CTCC_SUPPORT]选扫描方式                 // 行3615-3631
      │  ├─ [CONFIG_6G_SUPPORT] PSC_ACS → wlan_operate_full_bw_scan  // 行3617-3618
      │  │   定义: be_phy.c:905 → 全带宽扫描
      │  └─ else → wlan_operate_scan(pwdev, ch)      // 行3621
      │      定义: be_phy.c:966 → 普通扫描
      ├─ [非ACS_CTCC]选扫描方式                       // 行3622-3631
      │  ├─ [CONFIG_6G_SUPPORT] PSC_ACS → wlan_operate_full_bw_scan  // 行3626-3627
      │  └─ else → wlan_operate_scan(pwdev, ch)      // 行3630
      │
      ├─ ScanningDwell非零→覆盖wait_time             // 行3633-3634
      ├─ PartialScanACS计数管理                       // 行3637-3651
      ├─ UpdatePreACSInfo(pAd, pwdev)                  // 行3652
      │   定义: ap_autoChSel.c:153（段1）→ 记录扫描前统计值
      └─ RTMPSetTimer(ScanTimer, wait_time)           // 行3665
          定义: rtmp_init.c:1765 → 设置扫描超时定时器
```

**关键锁/定时器**:
- `ScanTimer = &pAutoChCtrl->AutoChSelCtrl.AutoChScanTimer`（行3513）—— ACS扫描定时器
- `RTMPSetTimer(ScanTimer, wait_time)`（行3665）—— 单次定时器，超时后进入AutoChSelScanTimeout
- `RTMP_OS_COMPLETE(&pAd->ApCfg.set_ch_aync_done)`（行3596）—— 异步切信道完成信号量

**未检查返回值**:
- `rtmp_set_channel`返回值仅打error log（行3569-3572），未传递错误

---

### 2.3.5 `AutoChSelScanReqAction`（3675-3694）

```
入口(pElem)
  ├─ pwdev = pElem->wdev                            // 行3681
  ├─ NULL检查 → return                               // 行3683-3686
  ├─ HcGetAutoChCtrl(pAd)                            // 行3687
  ├─ RTMPCancelTimer(&AutoChScanTimer)                // 行3689
  │   定义: rtmp_init.c:1877
  ├─ [ACS_CTCC_SUPPORT] APAutoChannelInit(pAd, pwdev) // 行3691
  │   定义: ap_autoChSel.c:2688
  └─ AutoChSelScanNextChannel(pAd, pwdev)             // 行3693
```

### 2.3.6 `AutoChSelRestoreTimeoutAction`（3702-3734）

```
入口(pElem)
  ├─ pwdev = pElem->wdev                             // 行3709
  ├─ NULL检查 → return                                // 行3712-3716
  ├─ HcGetAutoChCtrl(pAd)                            // 行3718
  ├─ MibBucket关闭                                   // 行3720-3721
  ├─ 禁用所有BSS的Beacon                              // 行3723-3730
  │  └─ UpdateBeaconHandler(..., BCN_UPDATE_DISABLE_TX)
  ├─ RestoreFlag = FALSE                             // 行3732
  └─ AutoChSelScanNextChannel(pAd, pwdev)             // 行3733
```

### 2.3.7 `AutoChSelScanTimeoutAction`（3742-3760）

```
入口(pElem)
  ├─ pwdev = pElem->wdev                             // 行3748
  ├─ NULL检查 → return                                // 行3749-3752
  ├─ HcGetAutoChCtrl(pAd)                            // 行3754
  ├─ UpdateChannelInfo(pAd, Idx, ChannelAlgBusyTime, pwdev)  // 行3757
  │   定义: ap_autoChSel.c:241（段1）
  │   → 记录当前信道的busy time到pChannelInfo
  ├─ AutoChSelFindScanChIdx(pAd, pwdev, Idx)         // 行3758
  └─ AutoChSelScanNextChannel(pAd, pwdev)             // 行3759
```

### 2.3.8 `AutoChSelScanStartSkipBuildChList`（3763-3804）

```
入口
  ├─ HcGetAutoChCtrl(pAd)                            // 行3769
  ├─ 重置状态（行3771-3781）
  │  ├─ ACSChStat = ACS_CH_STATE_NONE                // 行3771
  │  ├─ MibBucket关闭                                 // 行3774-3775
  │  ├─ RestoreFlag = FALSE                          // 行3777
  │  ├─ CountofCh = 0                                // 行3779
  │  ├─ ScanChIdx = 0                                // 行3780
  │  └─ pScanReqwdev = pwdev                         // 行3781
  ├─ [SCAN_SUPPORT] scan_in_run_state检查 → return    // 行3783-3789
  │   定义: scan.c:1241
  ├─ 禁用所有BSS的Beacon                              // 行3792-3799
  │  └─ UpdateBeaconHandler(..., BCN_UPDATE_DISABLE_TX)
  └─ MlmeEnqueueWithWdev + RTMP_MLME_HANDLER          // 行3801-3803
      定义: mlme.c:5203 / rt_linux.c（mlme调度器）
```

### 2.3.9 `AutoChSelScanStart`（3812-3868）

```
入口
  ├─ HcGetAutoChCtrl(pAd)                            // 行3818
  ├─ 重置状态（同SkipBuildChList）+ AutoChSelBuildChannelList(pAd, pwdev)  // 行3832
  │   定义: ap_autoChSel.c:2911 → 构建ACS信道列表
  ├─ DEBUG打印信道列表                                // 行3835-3844
  ├─ [SCAN_SUPPORT] scan_in_run_state检查 → return    // 行3847-3853
  ├─ 禁用Beacon                                       // 行3856-3863
  └─ MlmeEnqueueWithWdev + RTMP_MLME_HANDLER          // 行3865-3867
```

### 2.3.10 `AutoChSelScanTimeout`（3876-3890）— 定时器回调

```
入口(系统定时器参数)
  ├─ FunctionContext → TIMER_FUNC_CONTEXT              // 行3882
  ├─ pAd = pContext->pAd                              // 行3883
  ├─ HcGetAutoChCtrl(pAd)                             // 行3884
  ├─ pwdev = pScanReqwdev                             // 行3885
  └─ MlmeEnqueueWithWdev(AUTO_CH_SEL_SCAN_TIMEOUT) + RTMP_MLME_HANDLER  // 行3887-3889
```

### 2.3.11 `AutoChSelRestoreTimeout`（3898-3912）— 恢复定时器回调

同AutoChSelScanTimeout结构，入队AUTO_CH_SEL_SCAN_RESTORE事件。

---

## 2.4 ACS状态机初始化（3926-3983）

### 2.4.1 `AutoChSelStateMachineInit`（3926-3946）

```
入口(pAd, BandIdx, Sm, Trans[])
  ├─ HcGetAutoChCtrl(pAd)                            // 行3933
  ├─ StateMachineInit                                 // 行3937-3938
  │   定义: mlme.c:6224 → 初始化状态机表
  ├─ StateMachineSetAction(IDLE, SCAN_REQ, AutoChSelScanReqAction)     // 行3940
  ├─ StateMachineSetAction(LISTEN, SCAN_TIMEOUT, AutoChSelScanTimeoutAction)  // 行3942
  ├─ StateMachineSetAction(LISTEN, SCAN_RESTORE, AutoChSelRestoreTimeoutAction) // 行3943
  │   三者定义: mlme.c:6262 → 注册状态转换函数
  ├─ RTMPInitTimer(&AutoChScanTimer, AutoChSelScanTimeout, ...)        // 行3944
  │   定义: rtmp_init.c
  └─ RTMPInitTimer(&AutoChResoreTimer, AutoChSelRestoreTimeout, ...)   // 行3945
```

**状态机表**:

| 当前状态 | 事件 | 动作函数 |
|---------|------|---------|
| IDLE | SCAN_REQ | AutoChSelScanReqAction |
| LISTEN | SCAN_TIMEOUT | AutoChSelScanTimeoutAction |
| LISTEN | SCAN_RESTORE | AutoChSelRestoreTimeoutAction |

### 2.4.2 `AutoChSelInit`（3955-3962）

```
入口(pAd)
  └─ HcGetAutoChCtrl(pAd) + AutoChSelStateMachineInit(pAd, BandIdx, ...)  // 行3959-3961
```

### 2.4.3 `AutoChSelRelease`（3972-3983）

```
入口(pAd)
  ├─ HcGetAutoChCtrl(pAd)                            // 行3978
  └─ RTMPReleaseTimer(&AutoChScanTimer)              // 行3980
      定义: rtmp_init.c:1918
```

### 2.4.4 `ACS_Restore_During_Partial_Scan`（3992-4050）

```
入口(pAd, pwdev)
  ├─ HcGetAutoChCtrl(pAd)                            // 行4001
  ├─ wlan_operate_get_prim_ch(pwdev)                 // 行4010
  │   定义: be_phy.c:724 → 获取原始主信道
  ├─ wlan_operate_set_prim_ch(pwdev, ch)              // 行4013
  │   定义: be_phy.c → 恢复原始主信道
  ├─ DFS 5G信道恢复Beacon                              // 行4020-4046
  │  └─ UpdateBeaconHandler(..., BCN_UPDATE_ENABLE_TX)
  └─ RTMPSetTimer(RestoreTimer, wait_time)             // 行4047
  return TRUE                                         // 行4049
```

**异常路径**: 
- pwdev==NULL时return FALSE（行4007-4008）
- pwdev->channel==0时wlan_operate_set_prim_ch不做任何操作（行4012-4013检查）

---

## 2.5 ACS配置接口（4061-4284）

所有配置接口共享统一模式：

```
├─ NULL检查buffer → error + return
├─ HcGetAutoChCtrl(pAd)（部分需要）
├─ kstrtol(buffer, 10, &value)（Linux内核字符串转long）
│   定义: Linux内核API → 有源码标记（EXPORT_SYMBOL级别）
└─ 赋值到pAd->ApCfg或pAutoChCtrl->AutoChSelCtrl字段
```

### 函数清单：

| 函数 | 行号 | 配置目标 | 输入验证 |
|------|------|---------|---------|
| `auto_ch_select_set_cfg` | 4061 | pAd->ApCfg.AutoChannelAlg + .bAutoChannelAtBootup | ChannelSel_Alg枚举范围检查 |
| `acs_set_scan_mode` | 4095 | pAutoChCtrl->AutoChSelCtrl.PartialScanACS | value>0→TRUE else FALSE |
| `acs_set_scan_dwell` | 4122 | .ScanningDwell | value>0 |
| `acs_set_restore_dwell` | 4149 | .RestoreDwell | value>0 |
| `acs_set_partial_scan_ch_num` | 4176 | .ScanningChNum | value>0 |
| `acs_set_ch_util_thr` | 4202 | pAd->ApCfg.AcsCfg.ChUtilThr | value<=255 |
| `acs_set_sta_num_thr` | 4225 | pAd->ApCfg.AcsCfg.StaNumThr | 无范围限制(USHORT) |
| `acs_config_init` | 4244 | 多个ACS配置 | 无条件编译 |
| `auto_ch_select_PSC_cfg` | 4267 | .PSC_ACS | [CONFIG_6G_SUPPORT] |

**条件编译**:

| 函数 | 条件宏 | 行号 |
|------|--------|------|
| `auto_ch_select_PSC_cfg` | `CONFIG_6G_SUPPORT` | 4257 |

**返回值处理**: 全部VOID，错误通过MTWF_DBG打印

---

## 2.6 AutoChannelSelCheck / Debug Proc（4287-4528）

### 2.6.1 `ch_util_over_thr_chk`（4287-4302）`[static]`

```
入口
  ├─ ChTimeByOther = OBSSAirtime + EDCCAtime       // 行4292
  ├─ ChUtilRatio = ChTimeByOther / 10000            // 行4293
  └─ return ChUtilRatio >= ChUtilThr                // 行4298-4301
```

**关键变量**: OneSecMibBucket（1秒MIB统计桶）
**阈值**: pAd->ApCfg.AcsCfg.ChUtilThr（默认0=不过滤）

### 2.6.2 `sta_num_over_thr_chk`（4305-4331）`[static]`

```
入口
  ├─ StaNumThr==0 → return FALSE                   // 行4310+4328
  ├─ MacTab->Size!=0时遍历（行4311-4325）
  │  ├─ VALID_UCAST_ENTRY_WCID(pAd, i)              // 行4312
  │  │   定义: rtmp_def.h:725 → wcid<GET_MAX_UCAST_NUM
  │  ├─ entry_get(pAd, i)                           // 行4313
  │  └─ IS_ENTRY_CLIENT(pEntry)                     // 行4314
  │      定义: rtmp_def.h:2146 → EntryType==ENTRY_CLIENT
  └─ return FALSE                                   // 行4330
```

**阈值**: pAd->ApCfg.AcsCfg.StaNumThr（默认1）
**异常路径**: MacTab->Size==0时跳过遍历

### 2.6.3 `AutoChannelSelCheck`（4345-4417）`[AP_SCAN_SUPPORT]`

```
入口(pAd)
  ├─ ACSCheckTime==0 → return                       // 行4352-4353
  ├─ HcGetAutoChCtrl(pAd)                            // 行4355
  ├─ ACSCheckCount++                                 // 行4356
  ├─ 条件: ACSCheckCount>ACSCheckTime && AutoChannelAlg==ChannelAlgBusyTime // 行4357-4358
  │  ├─ 找active的wdev（行4360-4364）
  │  │  └─ WDEV_BSS_STATE(pwdev)>=BSS_ACTIVE         // 行4362
  │  │      定义: wifi_sys_info.h:152 → pwdev->bss_state
  │  ├─ 无active BSS → return                        // 行4366-4370
  │  ├─ scan_in_run_state(pAd, pwdev) → return        // 行4373-4377
  │  ├─ OneSecMibBucket未启用 → 启用+return            // 行4380-4383
  │  ├─ ACSCheckCount=0                               // 行4386
  │  ├─ sta_num_over_thr_chk(pAd) || !ch_util_over_thr_chk(pAd) → return  // 行4389-4393
  │  ├─ AutoTriggerCount++                            // 行4399
  │  └─ ChannelAlgBusyTime → AutoChSelScanStart       // 行4401-4411
  │     [TR181_SUPPORT] ACSTriggerFlag = 1            // 行4407-4408
  │     !ChannelAlgBusyTime → ApSiteSurvey_by_wdev(pAd, NULL, SCAN_PASSIVE, TRUE, pwdev)  // 行4413
  │       定义: scan_util.c:120
  └─ return (隐含)                                    // 行4415
```

**定时周期**: ACSCheckCount基于1秒周期累加（外部调用），ACSCheckTime可配置（默认0=禁用）
**异常路径**: 
- ACSCheckTime==0（行4352）
- 无active BSS（行4366）
- scan正在运行（行4373）
- MibBucket未就绪（行4380）
- 阈值未超（行4389）

### 2.6.4 `show_acs_debug_proc`（4419-4466）`[AP_SCAN_SUPPORT]`

```
入口(pAd, arg)
  ├─ HcGetAutoChCtrl(pAd)                            // 行4423
  ├─ 打印ACS config（行4425-4439）
  │  ├─ AutoChannelAlg, auto_ch_score_flag
  │  ├─ ACSCheckTime, ChUtilThr, StaNumThr
  │  ├─ PartialScanACS, ScanningDwell, RestoreDwell, ScanningChNum
  │  └─ [CONFIG_6G_SUPPORT] PSC_ACS
  ├─ 打印动态信息（行4441-4448）
  │  ├─ AutoTriggerCount, ACSCheckCount, ChListNum
  │  ├─ CountofCh, RestoreFlag, MaxChPriority
  └─ 打印信道利用率（行4450-4463）
     └─ ChTimeByOther/10000
  return TRUE
```

### 2.6.5 `auto_ch_select_reset_sm`（4469-4478）

```
入口(pAd, pwdev)
  ├─ pwdev非空
  │  ├─ HcGetAutoChCtrl(pAd)                        // 行4474
  │  └─ CurrState = AUTO_CH_SEL_SCAN_IDLE            // 行4476
  └─ 无操作（pwdev==NULL时跳过）
```

### 2.6.6 `set_idle_pwr_test`（4480-4527）

**定义**: `ap_autoChSel.c:4480`
**签名**: `NDIS_STATUS set_idle_pwr_test(IN PRTMP_ADAPTER pAd, IN RTMP_STRING *arg)`

```
入口(pAd, arg)
  ├─ get_wdev_by_ioctl_idx_and_iftype(pAd, pObj->ioctl_if, pObj->ioctl_if_type)  // 行4484-4485
  │   定义: mgmt_dev.c:37
  ├─ wdev==NULL → return NDIS_STATUS_FAILURE         // 行4492-4495
  ├─ HcGetBandByWdev(wdev)                           // 行4493
  │   定义: hdev_ctrl.c:594
  ├─ arg != NULL
  │  ├─ sscanf(arg, "%d:%d:%d:%d", ...)               // 行4498
  │  │  格式: pwr_thres:time:cnt:cmd_type
  │  ├─ recv==4:
  │  │  ├─ os_zero_mem(&cmd_rdd_ipi_hist, sizeof(EXT_CMD_RDD_IPI_HIST_T))  // 行4511
  │  │  ├─ 填充EXT_CMD_RDD_IPI_HIST_T字段（行4512-4517）
  │  │  │  ├─ ipi_hist_idx = RDD_SET_IDLE_PWR
  │  │  │  ├─ idle_pwr_thres = pwr_thres
  │  │  │  ├─ idle_pwr_max_cnt = cnt
  │  │  │  ├─ idle_pwr_duration = time
  │  │  │  ├─ idle_pwr_cmd_type = cmd_type
  │  │  │  └─ band_idx = u1DbdcIdx
  │  │  └─ mt_cmd_set_rdd_ipi_hist(pAd, &cmd_rdd_ipi_hist)  // 行4519
  │  │      定义: mt_cmd.c:16756（芯片MCU命令）
  │  │      → 有源码：写入固件MCU命令
  │  └─ recv!=4 → error log + return TRUE             // 行4500-4505
  └─ arg==NULL → error log + FAILURE                   // 行4521-4522
  return status                                        // 行4526
```

**有源码**: `mt_cmd_set_rdd_ipi_hist`（mt_cmd.c）→ 写入硬件固件MCU，此为驱动到固件的API边界
**条件编译**: 无特殊宏
**未检查返回值**: `mt_cmd_set_rdd_ipi_hist`返回值未检查（行4519）

---

## 3. 函数指针/ops注册与调用位置

| 函数指针/ops | 注册位置 | 调用位置 |
|-------------|---------|---------|
| `phy_op->AutoCh` | 外部（phy层） | `APAutoSelectChannel`（行2723） |

**StateMachine函数指针注册**:

| 注册点 | 函数 | 注册行 |
|--------|------|-------|
| `StateMachineSetAction(IDLE, SCAN_REQ)` | `AutoChSelScanReqAction` | 3940 |
| `StateMachineSetAction(LISTEN, SCAN_TIMEOUT)` | `AutoChSelScanTimeoutAction` | 3942 |
| `StateMachineSetAction(LISTEN, SCAN_RESTORE)` | `AutoChSelRestoreTimeoutAction` | 3943 |

**定时器回调函数指针**:

| 注册点 | 回调函数 | 行号 |
|--------|---------|------|
| `RTMPInitTimer(&AutoChScanTimer, GET_TIMER_FUNCTION(AutoChSelScanTimeout))` | `AutoChSelScanTimeout` | 3944 |
| `RTMPInitTimer(&AutoChResoreTimer, GET_TIMER_FUNCTION(AutoChSelRestoreTimeout))` | `AutoChSelRestoreTimeout` | 3945 |

---

## 4. 条件编译宏位置汇总

| 宏 | 行号 | 符号含义 | 影响范围 |
|----|------|---------|---------|
| `DOT11_VHT_AC` | 3094、3095、3101 | VHT(802.11ac)支持 | get_ch_array调用, BW80/160 |
| `DOT11_EHT_BE` | 3098、3099、3100、3203、3220、3325、3326、3358 | EHT(802.11be)支持 | get_eht_ch_array, BW320, cfg_eht_bw |
| `BACKGROUND_SCAN_SUPPORT` | 3111、3114 | 后台扫描 | RadarChannelCheck跳过 |
| `WIFI_MD_COEX_SUPPORT` | 3116、3119 | 多模共存 | IsChannelSafe/IsPwrChannelSafe |
| `CONFIG_6G_SUPPORT` | 3128、3129、3238、3244、3536、3625、3626、4257、4258、4283、4267、4437 | 6G频段支持 | PSC_Ch/PSC_ACS/6G选择 |
| `CONFIG_6G_AFC_SUPPORT` | 3141、3148、3168、3188、3205、3334、3335 | AFC（自动频率协调） | afc_check_valid_channel_by_bw, afc_get_available_bw |
| `DFS_VENDOR10_CUSTOM_FEATURE` | 3159、3423、3423、3468、3159-3164 | DFS V10定制 | IS_SUPPORT_V10_DFS, SelectBestV10Chnl_From_List |
| `ACS_CTCC_SUPPORT` | 3182、3409、3505、3525、3609、3690、3615 | CTCC运营商ACS | select_clear_channel选择, APAutoChannelInit |
| `AP_QLOAD_SUPPORT` | 3516、3522 | QLOAD负载告警 | wait_time=400ms |
| `TR181_SUPPORT` | 3502、3504、3573、3587、4401、4410 | TR181运营管理 | ACSTriggerFlag统计 |
| `AP_SCAN_SUPPORT` | 3551、3552、3603、3604、3606、4333、4344、4418、4467 | AP扫描支持 | scan_ch_restore, AutoChannelSelCheck, show_acs_debug_proc |
| `SCAN_SUPPORT` | 3783、3789、3847、3853 | 扫描框架 | scan_in_run_state检查 |
| `OFFCHANNEL_SCAN_FEATURE` | 3470、3482 | 离线信道扫描 | ChannelInfoResetNew |
| `CONFIG_AP_SUPPORT` | 1293（hdev_ctrl.c） | AP模式支持 | HcGetAutoChCtrl的条件编译 |
| `A_BAND_SUPPORT` | 3072 | 5G A-band | Get56GBandChOffset中5G信道判断 |

---

## 5. 数据结构定义点

| 结构体 | 定义位置 | 行号 |
|--------|---------|------|
| `_AUTOCH_SEL_CH_LIST` | `ap_autoChSel_cmm.h` | 164-199 |
| `AUTOCH_SEL_CTRL` | `ap_autoChSel_cmm.h` | 206-240 |
| `vht_ch_layout` | `vht.h` | 44-48 |
| `eht_ch_layout` | `eht.h` | 130-134 |
| `EXT_CMD_RDD_IPI_HIST_T` | `mt_cmd.h` | 6815-6824 |
| `TIMER_FUNC_CONTEXT` | `rtmp.h` | 标准timer上下文 |
| `STATE_MACHINE_FUNC` | `rtmp.h` | 状态机函数指针类型 |

---

## 6. EXPORT_SYMBOL边界标记

段2中调用的函数未发现显式EXPORT_SYMBOL。有源码存在于以下层次：

| 层级 | 说明 | 示例 |
|------|------|------|
| **Linux内核API** | kstrtol, kmalloc(kfree包装), memset, sscanf | kstrtol（行4071、4108等） |
| **芯片MCU命令** | mt_cmd_set_rdd_ipi_hist → 固件交互 | mt_cmd.c:16756（行4519） |
| **状态机调度** | RTMP_MLME_HANDLER → 内核workqueue | rt_linux.c（行3803等） |
| **定时器** | RTMPSetTimer/RTMPCancelTimer → 内核timer_list | rtmp_init.c:1765 |
| **硬件信道切换** | rtmp_set_channel → hw_ctrl层→固件命令 | cmm_info.c:3027→...→FW |

**段2完全在开源驱动层内，无直接EXPORT_SYMBOL调用**。有源码在芯片固件接口(`mt_cmd.c`)和寄存器操作层(`hw_ctrl/`)。

---

## 7. 汇总8项

### 7.1 调用链总条数

| 段内函数 | 外部被调函数数 | 调用总次数 |
|---------|--------------|-----------|
| `build_acs_scan_ch_list_by_bw` | 12+ | ~20次调用 |
| `AutoChSelBuildChannelListFor56G` | 8 | 12 |
| `AutoChSelScanNextChannel` | 15+ | 25+ |
| 其余段内函数 | 5-10/个 | ~80总调用 |
| **总计** | **约45个唯一外部函数** | **约140次调用** |

### 7.2 涉及文件清单

| 文件 | 函数数 |
|------|-------|
| `ap/ap_autoChSel.c` | 28（段2定义） |
| `hw_ctrl/hdev_ctrl.c` | 3（HcGetAutoChCtrl, hc_get_channel_ctrl, HcGetBandByWdev） |
| `common/rt_channel.c` | 1（IsValidChannel） |
| `common/cmm_radar.c` | 2（RadarChannelCheck, CheckNonOccupancyChannel） |
| `common/safe_chn.c` | 2（IsChannelSafe, IsPwrChannelSafe） |
| `common/cmm_sync.c` | 1（Is40MHzForbid） |
| `common/cmm_info.c` | 1（rtmp_set_channel） |
| `common/scan.c` | 2（scan_ch_restore, scan_in_run_state） |
| `common/scan_util.c` | 1（ApSiteSurvey_by_wdev） |
| `common/bcn.c` | 1（UpdateBeaconHandler） |
| `common/rtmp_init.c` | 4（RTMPSetTimer, RTMPCancelTimer, RTMPReleaseTimer, RTMPInitTimer） |
| `common/mlme.c` | 3（StateMachineInit, StateMachineSetAction, MlmeEnqueueWithWdev） |
| `common/afc.c` | 2（afc_check_valid_channel_by_bw, afc_get_available_bw） |
| `protocol/ac/mgmt_vht.c` | 2（get_ch_array, vht_cent_ch_freq） |
| `protocol/be/mgmt_eht.c` | 2（get_eht_ch_array, eht_cent_ch_freq） |
| `protocol/leagcy/config_ht.c` | 1（wlan_config_get_ht_bw） |
| `protocol/ac/config_vht.c` | 1（wlan_config_get_vht_bw） |
| `common/config_phy.c` | 1（wlan_config_get_ch_band） |
| `common/mgmt/be_phy.c` | 4（wlan_operate_scan/full_bw_scan/get_prim_ch/set_prim_ch/get_bw） |
| `common/mgmt/mgmt_dev.c` | 1（get_wdev_by_ioctl_idx_and_iftype） |
| `os/linux/rt_linux.c` | 3（os_alloc_mem, os_free_mem, os_zero_mem） |
| `ap/ap_ch_prio.c` | 1（GetMaxChannelPriority） |
| `chip/mcu/mt_cmd.c` | 1（mt_cmd_set_rdd_ipi_hist） |
| **include头文件** | 17个（宏和结构体定义） |
| **合计** | **~24个.c文件 + 17个头文件** |

### 7.3 有条件声明无定义的函数

| 函数名 | 条件宏 | 声明位置 | 定义位置 | 状态 |
|--------|--------|---------|---------|------|
| `wlan_config_get_eht_bw` | `DOT11_EHT_BE` | `config_export.h` | 未找到显式定义（可能在其他目录） | [警告] 有条件声明 |
| `AutoChannelSkipListCheck` | 无条件 | `ap_autoChSel_cmm.h` | `ap_autoChSel.c`（段1） | [正确] 有定义 |
| `ChannelInfoReset` | 无条件 | `ap_autoChSel_cmm.h` | `ap_autoChSel.c`（段1） | [正确] 有定义 |
| `AutoChBssTableReset` | 无条件 | `ap_autoChSel_cmm.h` | 段1 | [正确] |
| `CheckPhyModeIsABand` | 无条件 | `ap_autoChSel_cmm.h` | `ap_autoChSel.c` | [正确] |
| `Drop` | 无条件 | `rtmp.h` | `mlme.c:6312` | [正确] |
| `build_acs_scan_ch_list` (`ACS_CTCC_SUPPORT`) | `ACS_CTCC_SUPPORT` | `ap_autoChSel_cmm.h` | 段1 | [警告] 条件编译 |
| `get_eht_ch_array` (`DOT11_EHT_BE`) | `DOT11_EHT_BE` | `eht.h:439` | `mgmt_eht.c:2458` | [正确] 有条件编译 |
| `SelectClearChannelBusyTime` | 无条件 | 内部static | 段1 | [正确] |
| `SelectClearChannelForPSC6G` | `CONFIG_6G_SUPPORT` | 条件编译 | 段1 | [警告] |
| `SelectClearChannelApCnt` | 无条件 | 内部static | 段1 | [正确] |
| `select_clear_channel_bw_160M` | 无条件 | 内部static | 段1 | [正确] |
| `select_clear_channel_busy_time` | 无条件 | 内部static | 段1 | [正确] |
| `UpdatePreACSInfo` | 无条件 | `ap_autoChSel_cmm.h` | 段1 | [正确] |
| `UpdateChannelInfo` | 无条件 | `ap_autoChSel_cmm.h` | 段1 | [正确] |

### 7.4 条件编译宏位置汇总（详见第4节）

共**17个条件编译宏**，分布在段2各处。

### 7.5 函数指针注册和调用位置

| 函数指针 | 注册位置（行） | 调用位置（行） |
|---------|--------------|--------------|
| `AutoChSelScanReqAction` | 3940 | MLME状态机调度 |
| `AutoChSelScanTimeoutAction` | 3942 | MLME状态机调度 |
| `AutoChSelRestoreTimeoutAction` | 3943 | MLME状态机调度 |
| `AutoChSelScanTimeout`（定时器回调） | 3944 | 定时器超时 |
| `AutoChSelRestoreTimeout`（定时器回调） | 3945 | 恢复定时器超时 |

### 7.6 返回值未检查位置

| 行号 | 函数调用 | 返回值类型 | 处理方式 |
|------|---------|-----------|---------|
| 3569-3572 | `rtmp_set_channel` | INT | 返回值检查`!ret`仅打error log，不向上传递 |
| 4519 | `mt_cmd_set_rdd_ipi_hist` | INT32 | 未检查返回值 |
| 3342 | `os_alloc_mem` | INT | 检查了（通过pACSChList==NULL） |
| 4071 | `kstrtol` | INT | 检查了，return |
| 4108 | `kstrtol` | INT | 检查了，仅打error log |

### 7.7 静默错误位置

| 行号 | 描述 | 影响 |
|------|------|------|
| 3569-3572 | `rtmp_set_channel`失败仅打error log不阻断 | ACS继续执行，信道可能未切换 |
| 4380-4383 | MibBucket未启用→启用后直接return | 延后一个ACSCheckTime周期 |
| 4389-4393 | 阈值未超→直接return（正常行为） | 无影响（设计如此） |
| 3268-3293 | ChListNum==0降带宽递归 | 递归深度最多3层（320→160→80→40/20），可能栈溢出但概率低 |
| 4366-4370 | 无active BSS→跳过 | 正常行为 |
| 4519 | `mt_cmd_set_rdd_ipi_hist`失败静默 | 空闲功率测试设置失效 |

### 7.8 涉及的其他模块

| 模块 | 交互方式 | 函数/接口数 |
|------|---------|-----------|
| **MLME状态机** | MlmeEnqueueWithWdev, StateMachineInit/SetAction | 3 |
| **信道控制(hw_ctrl)** | hc_get_channel_ctrl, HcGetAutoChCtrl, HcGetBandByWdev | 3 |
| **VHT协议层** | get_ch_array, vht_cent_ch_freq | 2 |
| **EHT协议层** | get_eht_ch_array, eht_cent_ch_freq | 2 |
| **扫描框架(SCAN)** | scan_in_run_state, scan_ch_restore | 2 |
| **Beacon管理** | UpdateBeaconHandler | 1 |
| **信道切换** | rtmp_set_channel | 1 |
| **定时器** | RTMPSetTimer/CancelTimer/ReleaseTimer/InitTimer | 4 |
| **内核API** | kstrtol, os_alloc_mem, os_free_mem, os_zero_mem, sscanf | 5 |
| **AFC** | afc_check_valid_channel_by_bw, afc_get_available_bw | 2 |
| **DFS/雷达** | RadarChannelCheck, CheckNonOccupancyChannel | 2 |
| **信道优先级** | GetMaxChannelPriority | 1 |
| **WiFi设备配置** | wlan_config_get_ht/vht/eht_bw, wlan_config_get_ch_band | 4 |
| **WiFi操作层** | wlan_operate_scan/full_bw_scan/get_prim_ch/set_prim_ch/get_bw | 5 |
| **MCU固件命令** | mt_cmd_set_rdd_ipi_hist | 1 |
| **信道安全(共存)** | IsChannelSafe, IsPwrChannelSafe | 2 |
| **Qload** | QLOAD_DOES_ALARM_OCCUR（宏） | 1 |

---

## 8. 有源码总结

段2（3067-4528行）全部代码在MediaTek开源驱动层内。有源码的三个层次：

1. **Linux内核API边界**: `kstrtol`、`kmalloc`(os_alloc_mem封装)、`sscanf`——标准内核EXPORT_SYMBOL
2. **硬件固件命令边界**: `mt_cmd_set_rdd_ipi_hist`（行4519）→ 写入芯片MCU固件，命令格式定义在`mt_cmd.h`，实现位于`mt_cmd.c:16756`，此为驱动到固件的单向通道
3. **信道切换边界**: `rtmp_set_channel`（行3568）→ 经过`cmm_info.c → hw_ctrl/ → 固件命令`，最终写入硬件寄存器

段2无任何代码直接访问硬件寄存器或固件mailbox——全部通过中间层`hw_ctrl/`、`chip/`和`common/`封装。如需追到更细的有源码，需要继续追溯`hw_ctrl/`层和`mt_cmd.c`层的函数，这些属于段3范围。
