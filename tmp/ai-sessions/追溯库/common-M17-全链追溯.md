# common-M17：`cmm_peak_adjust.c` 全链追溯报告

**追溯日期**：2026-07-11  
**目标文件**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/performance/cmm_peak_adjust.c`（639行）  
**代码性质**：MediaTek SDK，Ralink NDIS 架构，无 API 文档  
**边界标记**：EXPORT_SYMBOL / extern / 宏展开

---

## 一、文件概况

整文件被 `#ifdef PEAK_ENHANCE` / `#endif /* PEAK_ENHANCE */`（第22行/639行）包裹，关闭此编译标志则整个文件编译为空。

文件定义了 **10 个函数 + 9 个 proc 接口**：

| # | 函数名 | 行号 | 类型 |
|---|--------|------|------|
| 1 | `peak_adjust_init_ph_dev` | 54-64 | 初始化 |
| 2 | `peak_adjust_init_mac_ad` | 66-87 | 初始化 |
| 3 | `peak_adjust_txop` | 89-234 | 核心 TXOP 调整 |
| 4 | `reset_txop_all_txrx_counter` | 236-257 | 辅助 |
| 5 | `_update_txop_stats` | 259-278 | 辅助 (static-like) |
| 6 | `update_txop_stats` | 280-318 | 辅助 |
| 7 | `sum_txop_all_txrx_counter` | 320-367 | 核心里程碑统计 |
| 8 | `Set_peak_adjust_enable_Proc` | 369-380 | proc 写接口 |
| 9 | `Set_peak_adjust_aifsn_Proc` | 382-399 | proc 写接口 |
| 10 | `Set_peak_adjust_rx_avg_len_th_Proc` | 401-419 | proc 写接口 |
| 11 | `Set_peak_adjust_rx_low_bound_th_Proc` | 421-440 | proc 写接口 |
| 12 | `Set_peak_adjust_rx_high_bound_th_Proc` | 442-460 | proc 写接口 |
| 13 | `Set_peak_adjust_sim_avg_rx_pkt_len` | 462-475 | proc 写接口 |
| 14 | `Set_peak_adjust_sim_avg_tx_pkt_len` | 477-490 | proc 写接口 |
| 15 | `Set_peak_adjust_sim_tx_count` | 492-511 | proc 写接口 |
| 16 | `Set_peak_adjust_tx_pkt_len_th_Proc` | 513-526 | proc 写接口 |
| 17 | `Set_peak_adjust_tx_count_th_Proc` | 528-547 | proc 写接口 |
| 18 | `show_peak_adjust_ctrl_info` | 549-569 | proc 读接口 |
| 19 | `peak_adjust_rx_drop_handle` | 572-637 | WHNAT 专用 |

---

## 二、调用链详细追溯

### 调用链 1：`peak_adjust_init_ph_dev`

```
peak_adjust_init_ph_dev(void *dev_obj)  [54]
  └─ ph_dev = (struct physical_device *)dev_obj          [57]  强转 void*
  └─ rx_ctrl = &ph_dev->peak_rx_ctrl                     [58]  挂载到物理设备
  └─ rx_ctrl->enable = FALSE                             [60]  初始禁用
  └─ #ifdef WHNAT_SUPPORT
      └─ rx_ctrl->rx_drop = TRUE                         [62]  PSE drop 初始开启
  └─ #endif
```

**调用者推测**：物理设备初始化阶段调用，传入 `&ph_dev`（struct physical_device\*）。  
**返回值**：void，无错误返回。  
**异常路径**：无（强转不检查）。  
**关键变量**：`rx_ctrl->enable = FALSE`，`rx_ctrl->rx_drop = TRUE`。  
**边界**：`peak_rx_enhance_ctrl` 在 `physical_device` 中受 `PEAK_ENHANCE` 保护，在头文件中又受嵌套 `PEAK_ENHANCE` 保护。

---

### 调用链 2：`peak_adjust_init_mac_ad`

```
peak_adjust_init_mac_ad(struct _RTMP_ADAPTER *ad)        [66]
  ├─ ctrl = &ad->CommonCfg.peek_enhance                  [69]  挂载到 adapter
  ├─ chip_cap = PD_GET_CHIP_CAP_PTR(ad->physical_dev)    [70]  宏展开：
  │     &((struct physical_device *)ad->physical_dev)->chip_cap
  ├─ os_zero_mem(ctrl, sizeof(struct peak_enhance_ctrl)) [72]  清零整块控制结构
  ├─ ctrl->enable_adjust = (ENABLE_MLO_ENTRY_ADJUST_ONLY | ENABLE_TXOP_ADJUST)
  │     = 0x80 | 0x01 = 0x81                              [73]  默认启 MLO 入口调整 + TXOP 调整
  ├─ ctrl->aifsn = 0x5                                    [74]  AIFSN 默认值 5
  ├─ if (ad->CommonCfg.bEnableTxBurst)                    [75]
  │   └─ ctrl->txop = chip_cap->peak_txop                [76]  取芯片能力
  │   └─ ctrl->txop = 0                                   [78]  TxBurst 未启则 TXOP=0
  ├─ ctrl->avg_rx_pkt_len = PEAK_TP_AVG_RX_PKT_LEN       [79]  = 1000（peak_adjust.h:23）
  ├─ ctrl->avg_tx_pkt_len = PEAK_TP_AVG_TX_PKT_LEN       [80]  = 700（peak_adjust.h:22）
  ├─ ctrl->sim_avg_rx_pkt_len = 0                         [81]  仿真默认关闭
  ├─ ctrl->rx_low_bound = 20                              [82]  低阈值 20
  ├─ ctrl->rx_high_bound = 1450                           [83]  高阈值 1450
  └─ ctrl->tx_count_th[BAND0..2] = PEAK_TP_TX_COUNT_TH   [84-86] = 100000（peak_adjust.h:25）
```

**调用者推测**：MAC adapter 初始化时调用，`ad` 是 `struct _RTMP_ADAPTER *`。  
**返回值**：void，无错误返回。  
**异常路径**：无。  
**锁**：无。  
**边界**：`PD_GET_CHIP_CAP_PTR` 宏不检查 `physical_dev` 是否为 NULL（line 70）。

---

### 调用链 3：`peak_adjust_txop`（核心函数）

```
peak_adjust_txop(struct _RTMP_ADAPTER *pAd)               [89]
  ├─ ctrl = &pAd->CommonCfg.peek_enhance                  [92]
  ├─ band_idx = hc_get_hw_band_idx(pAd)                   [93]  宏展开：
  │     ((RTMP_ADAPTER *)pAd)->band_idx
  ├─ UINT32 avg_rx_msdu_len                               [94]
  ├─ txop_ctl = &pAd->txop_ctl                            [95]
  ├─ mu_edca                                              [96]
  │
  ├─ [Guard] if (!ctrl->enable_adjust                     [109-111]
  │              || (band_idx >= CFG_WIFI_RAM_BAND_NUM))  (CFG_WIFI_RAM_BAND_NUM=3)
  │   └─ return;                    ← 静默返回
  │
  ├─ #ifndef ADJUST_TXOP_NEW_ARCH  (=========================================)
  │   └─ 分支 A：传统架构 [113-197]
  │
  │   if (txop_ctl->mlo_entry == TRUE)  [114]    ← MLO 入口模式
  │   ├─ if NULL guard: cur_wdev==NULL || main_entry==NULL → return [116-117]
  │   ├─ wdev = txop_ctl->cur_wdev                       [119]
  │   ├─ entry = pAd->peak_tp_ctl.main_entry              [120]
  │   ├─ avg_rx_pkt_len = entry->avg_rx_pkt_len           [121]
  │   ├─ wmm_idx = HcGetWmmIdx(pAd, wdev)                [122]  宏：
  │   │     ((wdev)->WmmIdx)
  │   ├─ tx_count_th = ctrl->tx_count_th[band_idx]        [123]
  │   ├─ entry_tx_count 选择：                             [124-127]
  │   │   sim_tx_count[band_idx] 优先 → entry->avg_tx_mpdu_pkts 后备
  │   ├─ entry_tx_mpdu_pkt_len = entry->AvgTxBytes / entry_tx_count
  │   │   [128]   除零保护：entry_tx_count? 否则 0
  │   │
  │   ├─ if WDEV_TYPE_AP:  [130]
  │   │   ├─ mu_edca = wlan_config_get_he_mu_edca(wdev)   [131]
  │   │   ├─ if (mu_edca == NULL) → return                [133-134]
  │   │   └─ if (mu_edca->mu_ac_rec[ACI_AC_BE].mu_edca_timer != 0)
  │   │         skip = TRUE                               [136-137]
  │   │
  │   └─ if (ctrl->txop && (ctrl->enable_adjust & ENABLE_TXOP_ADJUST))  [140]
  │       ├─ if (entry_tx_mpdu_pkt_len <= avg_tx_pkt_len_th && !skip)   [152-153]
  │       │   └─ HW_SET_TX_BURST(pAd, wdev, AC_BE, PRIO_DEFAULT, 0, 1) [157]
  │       │         → 关闭 TXOP（level=0, enable=1: 使能 0 值）
  │       └─ else
  │           └─ HW_SET_TX_BURST(pAd, wdev, AC_BE, PRIO_DEFAULT,
  │                              ctrl->txop, 1)           [162]
  │               → 设置 TXOP = chip_cap->peak_txop
  │
  │   else (非 MLO 入口模式)  [165-196]
  │   ├─ spot_ap_wdev != NULL:  [166-184]
  │   │   ├─ all_rx_pkts_ap != 0:  [167]
  │   │   │   mu_edca = wlan_config_get_he_mu_edca(...)   [168]
  │   │   │   avg_rx_msdu_len = all_rx_bytes_ap / all_rx_pkts_ap  [169]
  │   │   │   if (mu_edca == NULL) → return               [171-172]
  │   │   │   if (avg_rx_msdu_len > UL_AVG_RX_PKT_LEN(1000)
  │   │   │       && mu_edca_timer==0)
  │   │   │     HW_SET_TX_BURST(..., PRIO_UL, 0, 1)       [176]  → 关闭TXOP (UL)
  │   │   │   else
  │   │   │     HW_SET_TX_BURST(..., PRIO_UL, 0, 0)       [178]  → 保持
  │   │   └─ else if rx_bytes > tx_bytes * 10:             [180]
  │   │       HW_SET_TX_BURST(..., PRIO_UL, 0, 1)         [181]  → 关闭TXOP (UL)
  │   │     else:
  │   │       HW_SET_TX_BURST(..., PRIO_UL, 0, 0)         [183]  → 保持
  │   │
  │   └─ spot_sta_wdev != NULL:  [186-196]
  │       └─ 与 AP 侧逻辑对称，操作 PRIO_UL
  │
  │ #else (ADJUST_TXOP_NEW_ARCH)  [198-233]
  │   └─ 分支 B：新架构（简化版，无 MLO 入口判断）
  │     仅当 ctrl->txop && enable_adjust & ENABLE_TXOP_ADJUST 时执行
  │     对于 spot_ap_wdev 和 spot_sta_wdev 分别判 UL_AVG_RX_PKT_LEN
  │
  └─ #endif /* ADJUST_TXOP_NEW_ARCH */
```

**调用者**：周期性 MLME 定时器/任务，`pAd` 为 MAC adapter。  
**返回值**：void。  
**异常路径**：
- 第109-111行：`!ctrl->enable_adjust` 或 `band_idx>=3` → 静默返回（无日志，上层不知跳过）
- 第116-117行：MLO 入口模式中 `cur_wdev==NULL` 或 `main_entry==NULL` → 静默返回
- 第133-134行：AP 模式中 `mu_edca==NULL` → 静默返回
- 第171-172行：新/旧架构中 AP 侧 `mu_edca==NULL` → 静默返回
- 第206-207行：新架构中 `mu_edca==NULL` → 静默返回

**关键变量**：
- `band_idx`：来自 `pAd->band_idx`，范围 0-2，否则跳过
- `wmm_idx`：来自 `wdev->WmmIdx`
- `entry_tx_count`：仿真优先 `sim_tx_count[band_idx]`，否则 `entry->avg_tx_mpdu_pkts`
- `entry_tx_mpdu_pkt_len`：除零保护为0，零值将使条件 `<= avg_tx_pkt_len_th` 成立 → TXOP=0
- `skip = TRUE`：当 `mu_edca_timer != 0` → 跳过减 TXOP 的分支

**锁**：无。此函数运行于进程/定时器上下文。

**边界标记**：
- `hc_get_hw_band_idx` 是宏 → 头文件 `hdev_ctrl.h:180`
- `HcGetWmmIdx` 是宏 → 头文件 `hdev_ctrl.h:161`
- `HW_SET_TX_BURST` 是函数声明 → `hw_ctrl.h:717`，实现在各芯片目录（如 `mt7992/`）

---

### 调用链 4：`reset_txop_all_txrx_counter`

```
reset_txop_all_txrx_counter(struct _RTMP_ADAPTER *ad)     [236]
  ├─ if (ad == NULL) → return                    [240-241]  NULL 保护
  ├─ ctl = &ad->txop_ctl                        [243]
  └─ 清零 ctl 的 10 个计数器为 0                [247-256]
     spot_ap_wdev = NULL
     spot_sta_wdev = NULL
     all_tx_bytes_ap = 0
     ... 等
```

**注释**：第244行 `if (ctl == NULL) → return` 是死代码保护——`&ad->txop_ctl` 不可能为 NULL。  
**调用者**：周期性重置（通常每秒一次）。

---

### 调用链 5：`_update_txop_stats`

```
_update_txop_stats(struct txop_ctl *ctl,
                   struct _MAC_TABLE_ENTRY *entry)        [259]
  ├─ if (!ctl || !entry) → return               [261-262]  NULL 保护
  ├─ if (IS_ENTRY_CLIENT(entry)):               [264]  宏：
  │     ((entry)->EntryType == (0x001 | 0x10000))
  │   └─ 累加 AP 侧（下行）计数器               [265-268]
  │
  └─ #ifdef APCLI_SUPPORT
      ├─ if (IS_ENTRY_PEER_AP(entry)):          [271]  宏：
      │     ((entry)->EntryType == 0x002)
      │   └─ 累加 STA 侧（上行）计数器           [272-275]
      └─ #endif
```

**调用者**：仅从 `update_txop_stats` 调用。  
**返回值**：void。  
**异常路径**：`ctl==NULL` 或 `entry==NULL` → 静默返回。

---

### 调用链 6：`update_txop_stats`

```
update_txop_stats(struct txop_ctl *ctl,
                  struct _MAC_TABLE_ENTRY *entry)          [280]
  ├─ if (!entry) → return                       [288-289]  NULL 保护
  │
  ├─ #ifdef ADJUST_TXOP_NEW_ARCH  [282-317]
  │   ├─ if (entry->mlo.mlo_en):                [291]
  │   │   ├─ mt_rcu_read_lock()                [292]  → Linux rcu_read_lock()
  │   │   ├─ mld_entry = rcu_dereference(entry->mld_entry)  [293]  → (entry->mld_entry)
  │   │   ├─ if (!mld_entry) {                 [294]
  │   │   │     mt_rcu_read_unlock(); → return [295-296]  RCU 泄露风险：unlock 后 return ✓
  │   │   │   }
  │   │   ├─ for i in 0..MLD_LINK_MAX-1:       [298-299]
  │   │   │     mac_entries[i] = mld_entry->link_entry[i]
  │   │   │   }
  │   │   └─ mt_rcu_read_unlock()             [300]
  │   │
  │   │   for each mac_entry in mac_entries:   [302-311]
  │   │     if (!mac_entry || !mac_entry->mlo.mlo_en) → continue  [304-305]
  │   │     _update_txop_stats(ctl, mac_entry) [311]
  │   │   }
  │   └─ else:
  │       _update_txop_stats(ctl, entry)       [314]
  │
  └─ #else
      _update_txop_stats(ctl, entry)           [316]  传统路径直接调用
      └─ #endif
```

**RCU 分析**：
- 第292行：`mt_rcu_read_lock()` 在第292行获取
- 第293行：从 `entry->mld_entry` 读指针（RCU 保护）
- 第300行：读取完成后释放。从 292-300 临界区很短——仅复制指针到局部数组，不访问 `mac_entries`
- 第302-311行：在 RCU 解锁后安全访问 `mac_entries[i]`（已有局部副本）
- 第294-296行：`mld_entry==NULL` 时已解锁再 return ✓

**调用者**：`sum_txop_all_txrx_counter`。  
**返回值**：void。  
**异常路径**：`entry==NULL` → 静默返回；MLO 条目中 `mld_entry==NULL` → 解锁后返回。

---

### 调用链 7：`sum_txop_all_txrx_counter`

```
sum_txop_all_txrx_counter(struct _RTMP_ADAPTER *ad,
                          struct _MAC_TABLE_ENTRY *entry)  [320]
  ├─ if (ad == NULL) → return                  [324-325]
  ├─ ctl = &ad->txop_ctl                       [327]
  │
  ├─ if (IS_ENTRY_CLIENT(entry)):              [331]
  │   ├─ if (ctl->spot_ap_wdev == NULL && entry->wdev != NULL)
  │   │     ctl->spot_ap_wdev = entry->wdev   [332-333]  首客户端绑定
  │   ├─ 打印调试日志                          [335-339]
  │   ├─ if ((entry->AvgRxBytes+entry->AvgTxBytes)>>17 < LEGACY_TPUT_THRESHOLD(500))
  │   │     → return                           [342-343]  吞吐过低跳过
  │   └─ update_txop_stats(ctl, entry)         [344]
  │
  └─ #ifdef APCLI_SUPPORT
      └─ if (IS_ENTRY_PEER_AP(entry)):         [348]
          ├─ update_txop_stats(ctl, entry)     [349]
          ├─ if spot_sta_wdev==NULL && entry->wdev != NULL:  [350]
          │   if WDEV_BSS_STATE(entry->wdev) == BSS_READY:   [351]
          │     ctl->spot_sta_wdev = entry->wdev             [352]
          │     if throughput < LEGACY_TPUT_THRESHOLD:       [354]
          │       ctl->all_rx_bytes_sta = 0;                 [355]
          │       ctl->all_rx_pkts_sta = 0;                  [356]
          │     }
          │   }
          └─ 打印调试日志                     [360-364]
      └─ #endif
```

**调用者**：每秒一次的监控任务，遍历所有 STA 条目，通常由 `RTMPUpdatePeriodic` 或类似定时器驱动。  
**参数**：`ad`=MAC adapter，`entry`=当前遍历的 STA 条目。  
**异常路径**：`ad==NULL` → 静默返回；客户端吞吐过低跳过累计。  
**关键变量**：
- `(AvgRxBytes+AvgTxBytes)>>17`：右移 17 等价于除 131072。以字节为单位的吞吐，假设一秒间隔，>>17 将结果缩放为约 kbps/128? 实际上这是 MediaTek SDK 特有的粗略吞吐估计公式。
- `LEGACY_TPUT_THRESHOLD = 500`（peak_adjust.h:30）

---

### 调用链 8-17：Proc 写/读接口

全部 10 个 Proc 接口遵循统一模式：

```
INT Set_peak_adjust_*_Proc(struct _RTMP_ADAPTER *pAd,
                           RTMP_STRING *arg)
  ├─ 局部变量声明
  ├─ value = os_str_tol(arg, 0, 10)   // 字符串转十进制整数
  ├─ 可选的参数范围检查（部分 Proc 有，部分没有）
  ├─ ctrl->xxx = value                // 直接写入控制结构
  ├─ MTWF_PRINT(日志)
  └─ return TRUE / FALSE
```

**完整性分析**：

| Proc 接口 | 行号 | 范围检查 | 返回值 | 说明 |
|-----------|------|---------|--------|------|
| `Set_peak_adjust_enable_Proc` | 369 | 无 | TRUE | 写 `enable_adjust` |
| `Set_peak_adjust_aifsn_Proc` | 382 | ≤0 或 >15 拒绝 | TRUE/FALSE | 写 `aifsn` |
| `Set_peak_adjust_rx_avg_len_th_Proc` | 401 | ≤0 或 >1600 拒绝 | TRUE/FALSE | 写 `avg_rx_pkt_len` |
| `Set_peak_adjust_rx_low_bound_th_Proc` | 421 | >3000 拒绝 | TRUE/FALSE | 写 `rx_low_bound` |
| `Set_peak_adjust_rx_high_bound_th_Proc` | 442 | >3000 拒绝 | TRUE/FALSE | 写 `rx_high_bound` |
| `Set_peak_adjust_sim_avg_rx_pkt_len` | 462 | 无 | TRUE | 写 `sim_avg_rx_pkt_len` |
| `Set_peak_adjust_sim_avg_tx_pkt_len` | 477 | 无 | TRUE | 写 `sim_avg_tx_pkt_len` |
| `Set_peak_adjust_sim_tx_count` | 492 | `band_idx>=3` 拒绝 | TRUE/FALSE | 写 `sim_tx_count[band_idx]` |
| `Set_peak_adjust_tx_pkt_len_th_Proc` | 513 | 无 | TRUE | 写 `avg_tx_pkt_len` |
| `Set_peak_adjust_tx_count_th_Proc` | 528 | `band_idx>=3` 拒绝 | TRUE/FALSE | 写 `tx_count_th[band_idx]` |
| `show_peak_adjust_ctrl_info` | 549 | `BandIdx==255` 拒绝 | TRUE/FALSE | 读所有控制值 |

**发现的问题**：
1. `Set_peak_adjust_sim_avg_rx_pkt_len`（第462行）无范围检查 → 可以写任意值
2. `Set_peak_adjust_sim_avg_tx_pkt_len`（第477行）无范围检查 → 可以写任意值
3. `Set_peak_adjust_tx_pkt_len_th_Proc`（第513行）无范围检查 → 可以写任意值
4. `Set_peak_adjust_enable_Proc`（第369行）无范围检查 → `enable_adjust` 是 u8，参数是 LONG 直接截断

---

### 调用链 19：`peak_adjust_rx_drop_handle`

```
#ifdef WHNAT_SUPPORT  [封闭于 571-637]
peak_adjust_rx_drop_handle(void *dev_obj)                [572]
  ├─ ph_dev = (struct physical_device *)dev_obj          [576]
  ├─ rx_ctrl = &ph_dev->peak_rx_ctrl                    [577]
  ├─ #ifdef APCLI_SUPPORT
  │     mld = &mld_device;                              [579]  全局 extern
  │     peer = &mld->peer_mld;                          [580]
  │ #endif
  ├─ has_mlo_sta = FALSE                                [582]
  │
  ├─ if (rx_ctrl->enable == FALSE) → return             [584-585]  禁用直接返回
  │
  ├─ #ifdef DOT11_EHT_BE  [588-615]
  │   └─ for each mld_sta in bss_mngr.mld_sta[]:        [588-603]
  │       if mld_sta->valid:
  │         for each mld_link in mld_sta->mld_link[]:
  │           if mld_link->active:
  │             has_mlo_sta = TRUE
  │             goto check;            ← 双break跳转 [599]
  │
  │   #ifdef APCLI_SUPPORT
  │   if (mld->valid_link_num):                          [605-613]
  │     for each peer->single_link[i]:
  │       if active:
  │         has_mlo_sta = TRUE
  │         goto check;
  │   #endif
  │ #endif /* DOT11_EHT_BE */
  │
  ├─ check:  [617-636]
  │   if (has_mlo_sta):                                  [618]
  │   ├─ if rx_drop == TRUE:                             [619]
  │   │   mtk_set_pse_drop(0x0)                          [622]  关闭 drop
  │   │   rx_ctrl->rx_drop = FALSE                       [623]
  │   └─ else: DEBUG 日志                                [625-626]
  │
  │   else (无 MLO STA):                                 [627]
  │   ├─ if rx_drop == FALSE:                            [628]
  │   │   mtk_set_pse_drop(0x300)                        [631]  开启 drop
  │   │   rx_ctrl->rx_drop = TRUE                        [632]
  │   └─ else: DEBUG 日志                                [634-635]
  │
  └─ #endif /* WHNAT_SUPPORT */
```

**调用者**：WHNAT 相关的周期性监控任务。  
**外部依赖**：
- `bss_mngr`：全局 `struct bss_manager`（`bss_mngr.h:1152`），在 `bss_mngr.h` 中声明 `extern`
- `mld_device`：全局 `struct mld_dev`（`mld_link_mgr.h:82`），在 `be_internal.h:24` 中声明 `extern`
- `mtk_set_pse_drop`：条件编译两分支
  - `CONFIG_CPE_SUPPORT` 定义时 → 空宏（第32行）
  - 否则 → extern 函数（第34行）

**异常路径**：
- `rx_ctrl->enable == FALSE` → 静默返回（第584行）
- `CONFIG_CPE_SUPPORT` 定义时 `mtk_set_pse_drop` 为空操作

**锁**：无。假设调用者已持有必要的锁。

**返回值**：void。调用者不知道 drop 状态是否实际被改变。

---

## 三、条件编译表

| 条件编译标志 | 位置 | 影响 |
|-------------|------|------|
| `PEAK_ENHANCE` | L22, L639 | 整文件开关 |
| `WHNAT_SUPPORT` | L30, L36, L61-63（peak_adjust.h:52-54）, L571, L638 | PSE drop 相关代码开关；`rx_drop` 成员；`peak_adjust_rx_drop_handle` |
| `CONFIG_CPE_SUPPORT` | L32 | `mtk_set_pse_drop` 为空宏（CPE 模式不做 PSE drop） |
| `ADJUST_TXOP_NEW_ARCH` | L97, L113, L198, L233, L282, L315 | TXOP 调整的两套算法版本 |
| `DOT11_EHT_BE` | L588, L615 | MLO STA 遍历（`bss_mngr.mld_sta[]`） |
| `APCLI_SUPPORT` | L270, L277, L347, L366, L578, L581, L604, L614 | AP-Client（中继）模式支持 |

**组合矩阵**（仅有效组合）：

| 组合 | PEAK_ENHANCE | WHNAT_SUPPORT | ADJUST_TXOP_NEW_ARCH | DOT11_EHT_BE | APCLI_SUPPORT | 行数贡献 |
|------|:---:|:---:|:---:|:---:|:---:|:---:|
| 最小 | Y | - | n | - | - | L54-87(init)+L89-234(txop旧)+L236-367(统计)+L369-569(proc) ≈ 500行 |
| 新架构 | Y | - | Y | - | - | 同上，txop替代为~35行 |
| 含WHNAT | Y | Y | Y/n | - | - | +rx_drop_handle ~66行 |
| 含MLO | Y | Y/n | Y/n | Y | - | +mld_sta遍历循环 |
| 含APCLI | Y | Y/n | Y/n | Y | Y | +peer_mld + IS_ENTRY_PEER_AP |

---

## 四、结构体定义表

| 结构体 | 头文件 | 行号 | 本文件使用成员 |
|--------|--------|------|--------------|
| `struct physical_device` | `physical_device_api.h` | 62-283 | `chip_cap`(L86), `peak_rx_ctrl`(L260) |
| `struct peak_enhance_ctrl` | `peak_adjust.h` | 36-48 | 全部成员 |
| `struct peak_rx_enhance_ctrl` | `peak_adjust.h` | 50-55 | `enable`, `rx_drop` |
| `struct _RTMP_CHIP_CAP` | `rtmp_chip.h` | - | `peak_txop` |
| `struct txop_ctl` | `rtmp.h` | 5696-5725 | 全部计数器 + `spot_ap_wdev`/`spot_sta_wdev` |
| `struct peak_tp_ctl` | `rtmp.h` | 5596-5601 | `main_entry`, `main_wdev` |
| `struct mu_edca_cfg` | `config_export.h` | 116-118 | `mu_ac_rec[ACI_AC_BE].mu_edca_timer` |
| `struct mu_ac_param` | `config_export.h` | 108-114 | `mu_edca_timer` |
| `struct wifi_dev` | `rtmp.h` | - | `WmmIdx`, `wdev_type`, `if_addr`, `bss_info_argument.bss_state` |
| `typedef struct _MAC_TABLE_ENTRY` | `mgmt_entrytb.h` | 235+ | `OneSecTxBytes`, `OneSecRxBytes`, `AvgTxBytes`, `AvgRxBytes`, `one_sec_tx_pkts`, `one_sec_rx_pkts`, `avg_tx_mpdu_pkts`, `avg_rx_pkt_len`, `wcid`, `wdev`, `EntryType`, `mlo.mlo_en`, `mld_entry` |
| `struct mld_entry_t` | `eht.h` | 79-93 | `link_entry[MLD_LINK_MAX]` |
| `struct bss_manager` | `bss_mngr.h` | 1152-1165 | `mld_sta[BMGR_MAX_MLD_STA_CNT]` |
| `struct bmgr_mld_sta` | `bss_mngr.h` | 1124-1140 | `valid`, `mld_link[BSS_MNGR_MAX_BAND_NUM]` |
| `struct bmgr_mld_link` | `bss_mngr.h` | 1111-1121 | `active` |
| `struct mld_dev` | `mld_link_mgr.h` | 82-93 | `valid_link_num`, `peer_mld` |
| `struct peer_mld_entry` | `mld_link_mgr.h` | 69-80 | `single_link[MLD_LINK_MAX]` |
| `struct _RTMP_ADAPTER` | `rtmp.h` | - | `physical_dev`, `CommonCfg.peek_enhance`, `txop_ctl`, `peak_tp_ctl` |

---

## 五、宏与内联函数表

| 宏/内联 | 头文件:行 | 展开 |
|---------|----------|------|
| `PD_GET_CHIP_CAP_PTR(_ph_dev)` | `physical_device_api.h:322` | `&((struct physical_device *)_ph_dev)->chip_cap` |
| `hc_get_hw_band_idx(_pAd)` | `hdev_ctrl.h:180` | `((RTMP_ADAPTER *)_pAd)->band_idx` |
| `HcGetWmmIdx(_pAd, _pwdev)` | `hdev_ctrl.h:161` | `((_pwdev)->WmmIdx)` |
| `IS_ENTRY_CLIENT(_x)` | `rtmp_def.h:2146` | `((_x)->EntryType == (0x001|0x10000))` |
| `IS_ENTRY_PEER_AP(_x)` | `rtmp_def.h:2151` | `((_x)->EntryType == 0x002)` |
| `WDEV_BSS_STATE(__wdev)` | `wifi_sys_info.h:152` | `__wdev->bss_info_argument.bss_state` |
| `MAC2STR(addr)` 打印版 | `debug.h:393` | `(addr)[0], (addr)[3], (addr)[4], (addr)[5]` |
| `MAC2STR(addr)` 非打印版 | `debug.h:396` | `addr` |
| `mt_rcu_read_lock()` | `mt_linux.h:113` | `rcu_read_lock()` |
| `mt_rcu_read_unlock()` | `mt_linux.h:114` | `rcu_read_unlock()` |
| `rcu_dereference(p)` | `rt_none.h:683` | `(p)` |
| `BMGR_VALID_MLD_STA(_idx)` | `bss_mngr.h:807` | 宏判断 STAn 是否有效 |
| `GET_MLD_STA_BY_IDX(_idx)` | `bss_mngr.h:918` | `(&bss_mngr.mld_sta[_idx])` |

---

## 六、函数指针表

本文件**没有直接使用函数指针**。所有外部调用都是直接函数调用或宏展开。

---

## 七、未检查返回值表

| 函数调用 | 所在行 | 问题 |
|----------|--------|------|
| `wlan_config_get_he_mu_edca(wdev)` | L131 | 结果赋给 `mu_edca`，之后有 `==NULL` 检查 ✓ |
| `wlan_config_get_he_mu_edca(txop_ctl->spot_ap_wdev)` | L168, L203 | 结果赋给 `mu_edca`，之后有 `==NULL` 检查 ✓ |
| `mtk_set_pse_drop(0x0/0x300)` | L622, L631 | void 无返回值 |
| `HW_SET_TX_BURST(...)` | L157, L162, L176, L178, L181, L183, L191-195, L211, L213, L216, L218, L226, L228, L230 | 函数声明 `VOID`，无返回值 |

所有外部调用返回值都有正确处理。✓

---

## 八、静默错误表

| 位置 | 条件 | 后果 |
|------|------|------|
| L109-111 | `!ctrl->enable_adjust` 或 `band_idx>=3` | 函数直接 return，无日志 |
| L116-117 | MLO 模式且 `cur_wdev==NULL` 或 `main_entry==NULL` | 同上 |
| L133-134 | AP 模式 `mu_edca==NULL` | 同上 |
| L171-172 | 非 MLO AP 侧 `mu_edca==NULL` | 同上 |
| L206-207 | 新架构 AP 侧 `mu_edca==NULL` | 同上 |
| L584-585 | `rx_ctrl->enable == FALSE` | 同上 |
| L240-241 | `ad == NULL` | return |
| L243-245 | `ctl == NULL`（死代码保护） | return |
| L261-262 | `!_update_txop_stats` 参数 NULL | return |
| L288-289 | `update_txop_stats` entry==NULL | return |
| L294-296 | MLO 条目 `mld_entry==NULL` | unlock + return |
| L324-325 | `sum_txop_all_txrx_counter` ad==NULL | return |

---

## 九、关键常量表

| 常量 | 值 | 定义位置 |
|------|:---:|---------|
| `CFG_WIFI_RAM_BAND_NUM` | 3 | `rtmp_def.h:1988` |
| `INVALID_WIFI_RAM_BAND_NUM` | 255 | `rtmp_def.h:1989` |
| `PEAK_TP_MAX_BAND_NUM` | 4(=3+1) | `peak_adjust.h:26` |
| `PEAK_TP_AVG_TX_PKT_LEN` | 700 | `peak_adjust.h:22` |
| `PEAK_TP_AVG_RX_PKT_LEN` | 1000 | `peak_adjust.h:23` |
| `PEAK_TP_TX_COUNT_TH` | 100000 | `peak_adjust.h:25` |
| `UL_AVG_RX_PKT_LEN` | 1000 | `peak_adjust.h:29` |
| `LEGACY_TPUT_THRESHOLD` | 500 | `peak_adjust.h:30` |
| `ENABLE_TXOP_ADJUST` | 0x01 | `peak_adjust.h:32` |
| `ENABLE_AIFS_ADJUST` | 0x02 | `peak_adjust.h:33`（未在函数中使用） |
| `ENABLE_MLO_ENTRY_ADJUST_ONLY` | 0x80 | `peak_adjust.h:34` |
| `BSS_READY` | 3 | `wifi_sys_info.h:166` |
| `BAND0/BAND1/BAND2` | 0/1/2 | `mt_cmd.h:71-73` |
| `MLD_LINK_MAX` | 16（协议定义） | `dot11be_eht.h:30` |
| `BSS_MNGR_MAX_BAND_NUM` | 3 | `bss_mngr.h:39` |
| `ACI_AC_BE` | (未搜到定义) | - |
| `WDEV_TYPE_AP` | (1<<0)=1 | `rtmp.h:2168` |
| `ENTRY_CLIENT` | 0x10001 | `rtmp_def.h:2130` |
| `ENTRY_CAT_AP` | 0x002 | `rtmp_def.h:2098` |
| `ENTRY_CAT_STA` | 0x001 | `rtmp_def.h:2097` |

---

## 十、涉及文件清单

| 文件路径 | 关系 |
|----------|------|
| `.../common/performance/cmm_peak_adjust.c` | 本文件 |
| `.../include/rt_config.h` | 中心头文件 |
| `.../include/bss_mngr.h` | `struct bss_manager`, `struct bmgr_mld_sta/link`, BMGR 宏 |
| `.../include/common/mgmt/be_internal.h` | `extern struct mld_dev mld_device` |
| `.../include/peak_adjust.h` | `struct peak_enhance_ctrl`, `struct peak_rx_enhance_ctrl`, 所有 PEAK 常量 |
| `.../include/hw_ctrl/physical_device_api.h` | `struct physical_device`, `PD_GET_CHIP_CAP_PTR` |
| `.../include/rtmp.h` | `struct txop_ctl`, `struct peak_tp_ctl`, `WDEV_TYPE_AP` |
| `.../include/rtmp_def.h` | `CFG_WIFI_RAM_BAND_NUM`, `INVALID_WIFI_RAM_BAND_NUM`, `IS_ENTRY_CLIENT`, `IS_ENTRY_PEER_AP`, `ENTRY_CLIENT`, `ENTRY_CAT_AP` |
| `.../include/hdev_ctrl.h` | `hc_get_hw_band_idx`(宏), `HcGetWmmIdx`(宏) |
| `.../include/hw_ctrl.h` | `HW_SET_TX_BURST`(函数声明), `hw_set_tx_burst`(函数声明) |
| `.../include/common/config_export.h` | `struct mu_edca_cfg`, `struct mu_ac_param`, `wlan_config_get_he_mu_edca`(声明) |
| `.../include/common/wifi_sys_info.h` | `WDEV_BSS_STATE`, `BSS_READY`, `PRIO_DEFAULT`, `PRIO_UL` |
| `.../include/common/debug.h` | `MTWF_DBG`, `MTWF_PRINT`, `CATMLME_TXOP`, `CATMLME_RX_DROP`, `MAC2STR` |
| `.../include/common/mt_os_util.h` | `os_zero_mem`(声明), `os_str_tol`(声明) |
| `.../include/os/mt_linux.h` | `mt_rcu_read_lock`, `mt_rcu_read_unlock` |
| `.../include/os/rt_none.h` | `rcu_dereference`, `MTWF_PRINT`(none) |
| `.../include/os/rt_linux.h` | `MTWF_PRINT`(printk) |
| `.../include/eht.h` | `struct mld_entry_t` |
| `.../include/mld_link_mgr.h` | `struct mld_dev`, `struct peer_mld_entry` |
| `.../include/common/mgmt/mgmt_entrytb.h` | `typedef struct _MAC_TABLE_ENTRY` |
| `.../include/mcu/mt_cmd.h` | `BAND0/1/2` |
| `.../protocol/ax/config_he.c` | `wlan_config_get_he_mu_edca`(实现) |

---

## 十一、汇总

### 调用链条数

| 链编号 | 函数 | 类型 | 被谁调用（推测） |
|--------|------|------|-----------------|
| 1 | `peak_adjust_init_ph_dev` | 初始化 | `physical_device` 初始化流程 |
| 2 | `peak_adjust_init_mac_ad` | 初始化 | `_RTMP_ADAPTER` 初始化流程 |
| 3 | `peak_adjust_txop` | 周期性调整 | `RTMPUpdatePeriodic` / MLME 定时器 |
| 4 | `reset_txop_all_txrx_counter` | 重置 | 每秒定时器 |
| 5 | `_update_txop_stats` | 累计 | 仅 `update_txop_stats` |
| 6 | `update_txop_stats` | 累计 | `sum_txop_all_txrx_counter` |
| 7 | `sum_txop_all_txrx_counter` | 逐个累计 | STA 遍历循环 |
| 8-17 | `Set/Show_*_Proc` | proc 接口 | proc 文件系统写/读 |
| 18 | `peak_adjust_rx_drop_handle` | 状态监控 | WHNAT 任务 |

### 边界状态

- **有源码**：`HW_SET_TX_BURST` 的实现 -> `hw_set_tx_burst` 在各芯片目录（如 `chip/mt7992/`），这些实现涉及直接硬件寄存器操作，属于有源码。`mtk_set_pse_drop` 的 extern 实现同样在闭源侧。
- **开源边界**：所有结构体定义、宏、proc 接口都在 include 目录中可见。所有本文件中的逻辑都是开源的。

### 架构评估

1. **设计模式**：纯函数式配置接口。本文件仅做计算和策略判断，不持有任何硬件锁，不直接操作寄存器。真正的硬件操作委托给 `HW_SET_TX_BURST` 和 `mtk_set_pse_drop`。
2. **线程安全性**：所有函数都不加锁，假设调用者已持有 `pAd->irq_lock` 或 `mlme_lock`。
3. **错误处理**：全部早期 return 不设日志，调试依赖 `MTWF_DBG`（编译时可关）。生产环境中静默错误无法追溯。
4. **可配置性**：通过 proc 接口调节全部控制参数（需启用内核 proc 支持）。`enable_adjust` 位图控制功能开关粒度：bit0=TXOP, bit1=AIFS(预留), bit7=MLO入口调整仅模式。

### 未检查返回值

全部已确认正确处理或无返回值。✓

### 潜在缺陷

1. **L128 整数溢出**：`entry_tx_mpdu_pkt_len = entry->AvgTxBytes / entry_tx_count`。`AvgTxBytes` 和 `avg_tx_mpdu_pkts` 都是 `ULONG`，除法结果强制转为 `UINT32`，不会溢出，但 `entry_tx_count` 若为 0 则除零（有保护）。
2. **L169 除零风险**：`avg_rx_msdu_len = all_rx_bytes_ap / all_rx_pkts_ap`。当 `all_rx_pkts_ap != 0` 时执行，外层 if 保护了除零 ✓。
3. **L342 移位性能优化**：`(entry->AvgRxBytes + entry->AvgTxBytes) >> 17` 是 SDK 特有的快速吞吐估算，右移 17 = 除 131072。当 `AvgRxBytes+AvgTxBytes` 以字节/秒计，除以 131072 ≈ 以 kbps/128 为单位，阈值 500 对应约 64Mbps? 这是一个经验公式，可能与 MIB 采样周期（1秒）和硬件计数器精度相关。
4. **无 proc 写保护**：所有 `Set_*` Proc 接口无权限检查、无锁保护、无并发安全措施。多线程并发写可能导致控制结构数据撕裂（`sim_tx_count[band_idx]` 等个别 u32 成员在 32b 平台上写入是原子的，但多层写入不保证）。
