# common/mgmt 层全链追溯报告

## 元信息
- **追溯范围**: `mt_wifi7/src/mt_wifi/common/mgmt/` 下三个文件
- **文件列表**: `be_phy.c` (996行)、`mgmt_dev.c` (128行)、`mgmt_hw.c` (27行)
- **SDK层**: MediaTek WiFi 7 SDK (NDIS架构继承自Ralink 2002)
- **编译条件**: DOT11_N_SUPPORT / DOT11_VHT_AC / DOT11_HE_AX / DOT11_EHT_BE / CONFIG_ATE / ANTENNA_CONTROL_SUPPORT / CONFIG_MAP_SUPPORT / RT_CFG80211_SUPPORT / CONFIG_AP_SUPPORT / MT_DFS_SUPPORT / MGMT_TXPWR_CTRL / BW_VENDOR10_CUSTOM_FEATURE
- **报告生成**: 2026-07-11

---

# 第一部分：be_phy.c (996行)

## 1.1 概览

| 函数名 | 行号 | 类型 | 公开/内部 | 被调用者 |
|--------|------|------|-----------|---------|
| `phy_oper_init` | 25-75 | 初始化 | 内部导出 | mgmt层init流程 |
| `phy_oper_exit` | 77-80 | 析构 | 内部导出 | mgmt层exit流程 |
| `phy_bw_adjust` | 85-112 | 带宽调整 | static | `phy_freq_adjust` |
| `phy_bw_adjust_eht` | 119-141 | EHT带宽调整 | 内部导出 | `phy_freq_adjust`, peer协商 |
| `phy_ht_vht_bw_adjust` | 143-154 | HT/VHT带宽转换 | static | `phy_freq_adjust` |
| `cal_cent_ch_ate` | 156-161 | ATE中心信道 | static | `phy_freq_adjust`(test mode) |
| `phy_freq_adjust` | 163-322 | **核心**频率调整 | 内部导出 | `operate_loader_phy` |
| `phy_freq_update` | 325-413 | 频率更新到op | static | `operate_loader_phy` |
| `phy_freq_get_cfg` | 418-455 | 读取频率配置 | 内部导出 | `wlan_operate_set_*`系列 |
| `operate_loader_prim_ch` | 464-469 | 主信道加载 | 内部导出 | `phy_freq_update` |
| `operate_loader_phy` | 474-673 | **顶层**物理层加载 | 内部导出 | 外部ioctl/channel切换 |
| `wlan_config_get_bw` | 675-703 | 配置带宽读取 | 内部导出 | 外部查询 |
| `wlan_operate_get_bw` | 712-722 | 运行态带宽读取 | EXPORT | 外部查询 |
| `wlan_operate_get_prim_ch` | 724-734 | 主信道读取 | EXPORT | 外部查询 |
| `wlan_operate_get_ch_band` | 736-746 | 信道频段读取 | EXPORT | 外部查询 |
| `wlan_operate_set_ch_band` | 748-757 | 信道频段设置 | EXPORT | 外部配置 |
| `wlan_operate_set_prim_ch` | 759-787 | 主信道设置 | EXPORT | 外部配置 |
| `wlan_operate_set_phy` | 789-793 | 物理参数设置 | EXPORT | 外部配置 |
| `wlan_operate_set_tx_stream` | 796-807 | TX流设置 | EXPORT | 外部配置 |
| `wlan_operate_set_rx_stream` | 810-821 | RX流设置 | EXPORT | 外部配置 |
| `wlan_operate_get_cen_ch_2` | 824-834 | 中心信道2读取 | EXPORT | 外部查询 |
| `wlan_operate_set_cen_ch_2` | 836-854 | 中心信道2设置 | EXPORT | 外部配置 |
| `wlan_operate_get_cen_ch_1` | 856-866 | 中心信道1读取 | EXPORT | 外部查询 |
| `wlan_operate_get_eht_cen_ch` | 868-878 | EHT中心信道读取 | EXPORT | 外部查询 |
| `wlan_operate_get_tx_stream` | 880-890 | TX流读取 | EXPORT | 外部查询 |
| `wlan_operate_get_rx_stream` | 893-903 | RX流读取 | EXPORT | 外部查询 |
| `wlan_operate_full_bw_scan` | 905-965 | 全带宽扫描 | 内部导出 | 扫描流程 |
| `wlan_operate_scan` | 966-995 | 扫描 | 内部导出 | 扫描流程 |

---

## 1.2 调用链详解

### 调用链1: `phy_oper_init` → stream/路径初始化

```
phy_oper_init(wdev, obj)                   [L25]
 ├─ MCS_NSS_CAP(ad)->max_nss               ← 宏: &ad->mcs_nss.max_nss      [L32]
 ├─ MCS_NSS_CAP(ad)->max_path[MAX_PATH_TX]  ← 宏: &ad->mcs_nss.max_path     [L33-34]
 ├─ MCS_NSS_CAP(ad)->max_path[MAX_PATH_RX]  ← 宏: &ad->mcs_nss.max_path     [L35-36]
 ├─ [ANTENNA_CONTROL_SUPPORT] ad->bAntennaSetAPEnable   [L41]
 │   └→ 覆盖: ucTxPath=ad->TxStream, ucRxPath=ad->RxStream  [L42-43]
 ├─ wlan_config_get_tx_stream(wdev)          ← config_phy.c:305, return cfg->phy_conf.tx_stream [L49]
 ├─ wlan_config_get_rx_stream(wdev)          ← config_phy.c:317, return cfg->phy_conf.rx_stream [L50]
 ├─ obj->tx_stream = min(obj->tx_stream, ucTxPath)    [L56-57]
 ├─ obj->rx_stream = min(obj->rx_stream, ucRxPath)    [L59-60]
 └─ [CONFIG_ATE] !ATE_ON(ad)                 ← ate.h:47: ((ad->ATECtrl.op_mode & ATE_START) == ATE_START) [L63]
     ├─ wlan_config_set_tx_stream(wdev, tx)  ← 回写配置层          [L65]
     └─ wlan_config_set_rx_stream(wdev, rx)  ← 回写配置层          [L66]
```

**关键变量**:
- `max_nss`: 芯片NSS能力上限
- `ucTxPath/ucRxPath`: 芯片TX/RX路径数
- `obj->tx_stream/obj->rx_stream`: 最终运行值

**异常路径**: 无显式错误返回值(VOID)
**静默降级**: 当配置stream为0或超过芯片能力时，静默缩回到芯片最大值 [L56-60]

---

### 调用链2: `phy_oper_exit`

```
phy_oper_exit(obj)                         [L77]
 └─ os_zero_mem(obj, sizeof(*obj))          ← rt_linux.c:3153 → memset [L79]
```

**无异常路径**, 纯清零操作。

---

### 调用链3: `phy_bw_adjust` (static)

```
phy_bw_adjust(ht_bw, vht_bw)               [L85]
 ├─ ht_bw == HT_BW_40 → ht_bw=HT_BW_40     [L89-90]
 ├─ else → ht_bw=HT_BW_20                   [L91-92]
 ├─ ht_bw == HT_BW_20 → return BW_20        [L94-95]
 └─ [else: ht_bw==HT_BW_40]
    ├─ [DOT11_VHT_AC] vht_bw == VHT_BW_80  → return BW_80       [L98-99]
    ├─ [DOT11_VHT_AC] vht_bw == VHT_BW_160 → return BW_160      [L100-101]
    ├─ [DOT11_VHT_AC] vht_bw == VHT_BW_8080→ return BW_8080     [L102-103]
    └─ else → return BW_40                   [L106]
```

**关键**: 当 `DOT11_VHT_AC` 未定义时, ht_bw=HT_BW_40 的路径直接返回 BW_40 [L106], 跳过了 vht_bw 判断逻辑。

---

### 调用链4: `phy_bw_adjust_eht`

```
phy_bw_adjust_eht(bw, eht_bw, peer_coordinate)  [L119]  [仅在DOT11_EHT_BE下编译]
 ├─ eht_bw==EHT_BW_320 → wdev_eht_bw=BW_320     [L123-124]
 ├─ eht_bw==EHT_BW_160 → wdev_eht_bw=BW_160     [L125-126]
 ├─ eht_bw==EHT_BW_80  → wdev_eht_bw=BW_80      [L127-128]
 ├─ eht_bw==EHT_BW_2040→ wdev_eht_bw=BW_40      [L129-130]
 ├─ if (wdev_eht_bw>=BW_160 && bw==BW_160 && !peer_coordinate)
 │   └→ return wdev_eht_bw  (不取min, 直接返回EHT侧值)  [L132-133]
 └─ return min(bw, wdev_eht_bw)                  [L135]
```

**特殊逻辑**: 当 `peer_coordinate=FALSE`(自身配置查询而非与对端协商), 且当前宽带BW_160、EHT侧>=160时, 跳过min直接取EHT侧值 [L132-133]。此逻辑在 `phy_freq_adjust` [L216] 调用时为 `false`。

---

### 调用链5: 核心调用链 `operate_loader_phy` → `phy_freq_adjust` → `phy_freq_update`

这是 **be_phy.c 的核心路径**，负责从配置到硬件操作的全链路频率切换。

#### 5a: `operate_loader_phy(wdev, cfg)` — 入口 [L474-673]

```
operate_loader_phy(wdev, cfg)                    [L474]
 ├─ wdev==NULL → return                           [L484-488]
 ├─ old_bw = ch_chg_info.old_bw or wlan_operate_get_bw(wdev)  [L504-507]
 ├─ os_zero_mem(&oper_dev, ...)                   [L509]
 ├─ phy_freq_adjust(wdev, cfg, &oper_dev)         [L510]  ← 核心频率计算
 │   └→ FALSE → 打印错误 + return                  [L510-513]
 ├─ phy_freq_update(wdev, &oper_dev)              [L526]  ← 更新到operate结构
 │
 │  [CONFIG_AP_SUPPORT + MT_DFS_SUPPORT]
 ├─ DfsRadarChannelCheck(ad, wdev, cen_ch_2, bw)  [L543]
 │   └→ TRUE → DfsCacNormalStart(ad, wdev, CHAN_SILENCE_MODE)  [L544]
 │             DfsCacNormalStart(ad, wdev, CHAN_NOP_MODE)       [L545]
 │
 ├─ hc_radio_res_request(wdev, &res)              [L550]  ← 请求硬件无线电资源
 │   └→ != TRUE → phy_freq_update() + return       [L550-561]
 │
 │  [CONFIG_AP_SUPPORT + MT_DFS_SUPPORT]
 ├─ DfsCacNormalStart(ad, wdev, CHAN_NORMAL_MODE) [L566]
 ├─ DfsRadarChannelCheck(...) → WrapDfsRadarDetectStart [L569-570]
 │
 ├─ wdev_sync_prim_ch(ad, wdev)                   [L574]  ← 同步主信道
 ├─ for i in 0..WDEV_NUM_MAX:                     [L577-596]
 │   ├─ tdev = ad->wdev_list[i]
 │   ├─ if !tdev → continue
 │   ├─ if tdev != wdev → phy_freq_update(tdev, &oper_dev)  [L582-583]
 │   ├─ if BSS_ACTIVE:
 │   │   ├─ hc_radio_query_by_wdev(tdev, &oper_tmp_dev)      [L587]
 │   │   │   └→ HC_STATUS_OK → ap_update_rf_ch_for_mbss(...)  [L588]
 │   │   └─ if bw change → UpdatedRaBfInfoBwByWdev(...)        [L593]
 │
 ├─ if ch_change or bw_change:                    [L598]
 │   ├─ 更新 ch_chg_info                          [L599-601]
 │   └─ for i in 0..WDEV_NUM_MAX:                 [L608-620]
 │       └─ if BSS_ACTIVE:
 │           ├─ bss_mngr_dev_update(tdev)         [L614]
 │           └─ [DOT11_EHT_BE] bss_mngr_mld_sync_ml_probe_rsp(tdev) [L616]
 │
 └─ [RT_CFG80211_SUPPORT] if !wifi_cert:          [L622-671]
     ├─ wdev_chandef(...)  (kernel版本分支)        [L625-628]
     ├─ CFG80211_FindChan(ad, prim_ch)             [L640]
     │   └→ NULL → return                          [L640-644]
     ├─ ieee80211_channel_to_frequency(cen_ch_1)   [L649-653]
     ├─ phy_bw_2_nl_bw(new_bw)                     [L654]  ← rt_channel.c:3541
     └─ cfg80211_ch_switch_notify(net_dev, chandef) [L666/668]
```

**关键变量**:
- `old_bw`: 旧带宽 (来自 ch_chg_info 或 operate层)
- `oper_dev`: 计算后的频率操作参数
- `res`: 无线电资源请求结构

**异常路径**:
1. `wdev==NULL` → 直接return [L487]
2. `phy_freq_adjust`返回FALSE → 打印 + return [L510-513]
3. `hc_radio_res_request`失败 → 强制phy_freq_update + return [L550-562]
4. `CFG80211_FindChan`返回NULL → return [L640-644]
5. `chandef==NULL` → return [L635-638]

**循环追踪**: `WDEV_NUM_MAX` 次循环遍历所有wdev [L577, L608], 空wdev跳过。

---

#### 5b: `phy_freq_adjust(wdev, cfg, op)` — 频率计算引擎 [L163-322]

```
phy_freq_adjust(wdev, cfg, op)                     [L163]
 ├─ pChCtrl = hc_get_channel_ctrl(ad->hdev_ctrl)   [L167]
 │
 ├─ cfg->prim_ch == 0 → return FALSE                [L170-174]  ← 未配置主信道
 │
 ├─ 初始化 op 全部字段:                             [L176-192]
 │   ht_bw=HT_BW_20, ext_cha=EXTCHA_NONE
 │   [DOT11_VHT_AC] vht_bw=VHT_BW_2040
 │   ch_band/prim_ch/cen_ch_2/cen_ch_1/rx_stream
 │   [DOT11_HE_AX] ap_bw/ap_cen_ch
 │   [DOT11_EHT_BE] eht_cen_ch=0
 │
 ├─ [DOT11_N_SUPPORT]                              [L193-289]
 │   ├─ if WMODE_CAP_N || WMODE_CAP_6G:            [L195]
 │   │   ├─ op->ht_bw = cfg->ht_bw                 [L196]
 │   │   ├─ op->ext_cha = cfg->ext_cha             [L197]
 │   │   └─ if !is_testmode_wdev:
 │   │       └─ ht_ext_cha_adjust(pAd, prim_ch, &ht_bw, &ext_cha, wdev)  [L199]
 │   │           ← rt_channel.c:2843: 基于信道有效性裁剪HT带宽/扩展信道
 │   │
 │   ├─ [DOT11_VHT_AC] if WMODE_CAP_AC || WMODE_CAP_6G:
 │   │   └─ vht_bw = (ht_bw>=HT_BW_40) ? cfg->vht_bw : VHT_BW_2040  [L204-205]
 │   │
 │   ├─ op->bw = phy_bw_adjust(op->ht_bw, op->vht_bw)    [L208]
 │   │
 │   ├─ [DOT11_EHT_BE] if WMODE_CAP_BE:             [L214-217]
 │   │   ├─ op->eht_bw = cfg->eht_bw               [L215]
 │   │   └─ op->bw = phy_bw_adjust_eht(op->bw, op->eht_bw, false)  [L216]
 │   │
 │   ├─ op->vht_bw = rf_bw_2_vht_bw(op->bw)       [L220]
 │   │   ← mgmt_vht.c:1915: BW_80→VHT_BW_80, BW_160→VHT_BW_160, BW_8080→VHT_BW_8080
 │   │
 │   ├─ 区域信道能力检查 (!testmode):                [L223-247]
 │   │   ├─ reg_cap_bw = get_channel_bw_cap(wdev, prim_ch)  [L224]
 │   │   │   ← cmm_sync.c:1625: 查找信道带宽能力表
 │   │   ├─ if op->bw > reg_cap_bw:                [L226-234]
 │   │   │   ├─ 排除 BW_8080 回退到 80/160 的特例    [L227]
 │   │   │   ├─ op->bw = reg_cap_bw                [L229]
 │   │   │   └─ phy_ht_vht_bw_adjust(op->bw, &ht_bw, &vht_bw)  [L230]
 │   │   │
 │   │   └─ ZeroWait DFS带宽收缩:                   [L236-246]
 │   │       ├─ 条件: bDedicatedZeroWaitSupport + band匹配
 │   │       │       或 BW160ZeroWaitSupport
 │   │       │       且 ZwAdjBwFlag=TRUE
 │   │       └─ ZwAdjBw < op->bw → op->bw = ZwAdjBw + adjust [L240-245]
 │   │
 │   ├─ 40MHz禁令检查:                              [L251-252]
 │   │   └─ op->bw==BW_40 && Is40MHzForbid(pChCtrl) → BW_20
 │   │       ← cmm_sync.c:1673: 查 ch_cfg 是否禁止40MHz
 │   │
 │   ├─ [DOT11_EHT_BE] op->eht_bw = rf_bw_2_eht_bw(op->bw)  [L255]
 │   │
 │   ├─ TEST MODE 分支:                             [L259-266]
 │   │   ├─ cal_cent_ch_ate(prim_ch, ext_cha, &cen_ch_1) [L260]
 │   │   └─ if BW_8080 → cen_ch_2 = cfg->cen_ch_2  [L262-263]
 │   │   └→ return TRUE
 │   │
 │   ├─ 中心信道计算 (非测试模式):                    [L269-319]
 │   │   ├─ BW_40:                                  [L269-278]
 │   │   │   └─ cal_ht_cent_ch(prim_ch, bw, ext_cha, &cen_ch_1)
 │   │   │       ← mgmt_ht.c:232 (HT 40MHz 中心信道)
 │   │   │       → 失败时: return FALSE               [L273-277]
 │   │   │
 │   │   ├─ [DOT11_VHT_AC] BW_40<bw<BW_320:         [L281-285]
 │   │   │   ├─ cen_ch_1 = vht_cent_ch_freq(...)    [L282]
 │   │   │   │   ← mgmt_vht.c:549 (80/160/8080 中心信道)
 │   │   │   └─ BW_8080 → cen_ch_2 = cfg->cen_ch_2  [L284-285]
 │   │   │
 │   │   └─ [DOT11_EHT_BE] BW_320:                  [L291-315]
 │   │       ├─ cen_ch_1 = vht_cent_ch_freq(...)    [L295]
 │   │       ├─ chip_do_extra_action(..., CHIP_EXTRA_ACTION_EXTCHA_ADJUST, &ch_info, NULL)
 │   │       │   ← cmm_chip.h:1688 (通过 ops 函数指针调用芯片特定实现) [L302-303]
 │   │       ├─ op->ext_cha = ch_info.ext_cha        [L305]
 │   │       ├─ op->bw = ch_info.bw                  [L306]
 │   │       ├─ ch_info.cen_ch!=0 → eht_cen_ch = ch_info.cen_ch [L307-308]
 │   │       └─ else → eht_cen_ch = eht_cent_ch_freq(...)       [L310]
 │   │           ← mgmt_eht.c:2498 (320MHz中心信道)
 │   │
 │   └→ return TRUE                                 [L321]
```

**异常路径**:
1. `prim_ch==0` → return FALSE [L173]
2. `cal_ht_cent_ch` 失败 → return FALSE [L276-277]
3. `is_testmode_wdev`返回 TRUE/FALSE 决定分支走向 [L198, L223, L259, L270]

---

#### 5c: `phy_freq_update(wdev, oper)` — 更新 operate 结构 [L325-413]

```
phy_freq_update(wdev, oper)                        [L325]
 ├─ op = (struct wlan_operate *)wdev->wpf_op       [L327]
 ├─ if !op → return                                 [L334-335]
 ├─ op->phy_oper.{ch_band, prim_ch} = oper->{...}   [L337-338]
 ├─ operate_loader_prim_ch(op)                      [L339]
 │   └→ op->ht_status.addht.ControlChan = op->phy_oper.prim_ch  [L466-468]
 │
 ├─ [CONFIG_MAP_SUPPORT] MAP信道变更标记             [L341-349]
 │
 ├─ op->phy_oper.wdev_bw = oper->bw                 [L350]
 ├─ op->ht_oper.ht_bw = oper->ht_bw                 [L351]
 ├─ operate_loader_ht_bw(op)                        [L352]
 ├─ op->ht_oper.ext_cha = oper->ext_cha             [L353]
 ├─ operate_loader_ext_cha(op)                      [L354]
 │
 ├─ [DOT11_VHT_AC]                                  [L355-368]
 │   ├─ VHT PHY变化检测 (bw/cen_ch/160MHz CCFS变动)  [L356-365]
 │   ├─ op->vht_oper.vht_bw = oper->vht_bw          [L366]
 │   └─ wdev->DesiredHtPhyInfo.vht_bw = oper->vht_bw [L367]
 │
 ├─ op->phy_oper.{cen_ch_1, cen_ch_2} = oper->{..} [L369-370]
 │
 ├─ [DOT11_EHT_BE]                                  [L371-411]
 │   ├─ [CONFIG_MAP_SUPPORT] EHT信道变更标记          [L372-375]
 │   ├─ EHT PHY变化检测                               [L376-379]
 │   ├─ op->eht_oper.{eht_cen_ch, bw} = oper->{..}  [L380-381]
 │   └─ if eht_phy_change:
 │       └─ bcn_bpcc_op_lock → UpdateBeaconHandler_BPCC   [L400-411]
 │
 └─ if vht_phy_change:                              [L384-398]
     ├─ bcn_bpcc_op_lock(ad, wdev, TRUE, BCN_BPCC_VHTOP)  [L385]
     │   ← bcn.c:2735: Beacon BPCC操作锁
     │   └─ FALSE:
     │       ├─ in_interrupt() → 设置fail标志 + ct_switch + return  [L386-392]
     │       └─ 打印锁失败信息                       [L393-395]
     └─ UpdateBeaconHandler_BPCC(..., BCN_BPCC_VHTOP) [L396-397]
```

**异常路径**:
1. `op==NULL` → return [L334-335]
2. `bcn_bpcc_op_lock` 失败 → 在中断上下文中做ct_switch并return [L386-392], 否则仅打印 [L393-395]
3. `in_interrupt()` 路径: 使用 `OS_SEM_LOCK/UNLOCK` + `bpcc_vhtop_info.status` [L387-389]

**关键观察**: `bcn_bpcc_ct_switch` [L391] 会在中断路径中直接切换beacon模板而不等待BPCC锁, 这是一个不可阻塞路径的特殊处理。

---

### 调用链6: `phy_freq_get_cfg` — 读取配置到cfg结构

```
phy_freq_get_cfg(wdev, fcfg)                       [L418]
 ├─ cfg = (struct wlan_config *)wdev->wpf_cfg       [L420]
 ├─ if !cfg → return                                 [L423-426]
 ├─ fcfg->prim_ch = wdev->channel                    [L428]
 ├─ fcfg->ch_band = cfg->phy_conf.ch_band            [L429]
 ├─ fcfg->cen_ch_2 = cfg->phy_conf.cen_ch_2          [L430]
 │
 ├─ [BW_VENDOR10_CUSTOM_FEATURE] IS_APCLI_SYNC_PEER_DEAUTH_ENBL(pAd) OR [L432-435]
 │   BssCoexEnable + bNeedFallBack →                 [L436-437]
 │   ├─ ht_bw = wlan_operate_get_ht_bw(wdev)          [L438]
 │   ├─ ext_cha = wlan_operate_get_ext_cha(wdev)      [L439]
 │   └─ vht_bw = wlan_operate_get_vht_bw(wdev)        [L440]
 │
 ├─ else: (正常路径)                                  [L441-445]
 │   ├─ fcfg->ht_bw = cfg->ht_conf.ht_bw             [L442]
 │   ├─ fcfg->ext_cha = cfg->ht_conf.ext_cha         [L443]
 │   └─ fcfg->vht_bw = cfg->vht_conf.vht_bw          [L444]
 │
 ├─ [DOT11_HE_AX] ap_bw/ap_cen_ch                    [L448-450]
 ├─ fcfg->rx_stream = cfg->phy_conf.rx_stream        [L451]
 └─ [DOT11_EHT_BE] fcfg->eht_bw = cfg->eht_conf.bw  [L453-454]
```

**异常路径**: cfg==NULL → 直接return, fcfg未填充完整 [L423-426]

---

### 调用链7: `wlan_operate_set_prim_ch` — 主信道设置 (外部接口)

```
wlan_operate_set_prim_ch(wdev, prim_ch)             [L759]
 ├─ os_zero_mem(&cfg, ...)                          [L768]
 ├─ phy_freq_get_cfg(wdev, &cfg)                    [L769] ← 读当前配置
 ├─ cfg.prim_ch = prim_ch                           [L770] ← 覆盖主信道
 ├─ operate_loader_phy(wdev, &cfg)                  [L771] ← 触发全链路切换
 │
 └─ [MGMT_TXPWR_CTRL]                               [L772-785]
     ├─ 重置 txpwr 控制状态                           [L773-776]
     ├─ MtCmdTxPwrShowInfo(...)                      [L779]  ← 查询EPA TX Power
     ├─ if MgmtTxPwr != 0:
     │   ├─ RtmpusecDelay(50)                        [L782]
     │   └─ update_mgmt_frame_power(pAd, wdev)       [L783]
     └→ return WLAN_OPER_OK                          [L786]
```

---

### 调用链8: `wlan_operate_set_ch_band` — 频段设置

```
wlan_operate_set_ch_band(wdev, ch_band)             [L748]
 ├─ os_zero_mem(&cfg, ...)                          [L752]
 ├─ phy_freq_get_cfg(wdev, &cfg)                    [L753] ← 读当前配置
 ├─ cfg.ch_band = ch_band                           [L754] ← 覆盖频段
 └─ operate_loader_phy(wdev, &cfg)                  [L755] ← 触发全链路切换
```

---

### 调用链9: `wlan_operate_set_cen_ch_2` — 中心信道2设置

```
wlan_operate_set_cen_ch_2(wdev, cen_ch_2)           [L836]
 ├─ op = wdev->wpf_op                               [L838]
 ├─ if !op → return 0                                [L842-845]
 ├─ if op->phy_oper.cen_ch_2 == cen_ch_2 → return OK [L847-848]  ← 相同值直接返回
 ├─ phy_freq_get_cfg(wdev, &cfg)                    [L850]
 ├─ cfg.cen_ch_2 = cen_ch_2                         [L851]
 └─ operate_loader_phy(wdev, &cfg)                  [L852]
```

---

### 调用链10: `wlan_operate_full_bw_scan` — 全带宽扫描

```
wlan_operate_full_bw_scan(wdev, prim_ch)            [L905]
 ├─ 根据 PhyMode 设置 ch_band:                       [L918-923]
 │   6G→CMD_CH_BAND_6G, 5G→CMD_CH_BAND_5G, else→CMD_CH_BAND_24G
 ├─ cfg_ht_bw = wlan_config_get_ht_bw(wdev)          [L925]
 │   ← config_ht.c:350: return cfg->ht_conf.ht_bw
 ├─ cfg_vht_bw = wlan_config_get_vht_bw(wdev)        [L926]
 ├─ 选择扫描带宽:                                     [L929-934]
 │   ├─ ht_bw != HT_BW_40 → scan_bw = BW_20
 │   ├─ vht_bw == VHT_BW_2040 → scan_bw = BW_40
 │   └─ else → scan_bw = BW_80
 ├─ switch(scan_bw):                                 [L936-957]
 │   ├─ BW_20: 简单信道配置
 │   ├─ BW_40: vht_cent_ch_freq_40mhz(...)           [L947]
 │   │   ← mgmt_vht.c:580: 40MHz中心信道在5G/6G查找表
 │   ├─ BW_80: vht_cent_ch_freq(...)                 [L953]
 │   └─ default: return FALSE                        [L956]
 ├─ res->reason = REASON_NORMAL_SCAN                 [L962]
 └─ return hc_radio_res_request(wdev, res)           [L963]
```

**异常路径**: default case → return FALSE [L956]

---

### 调用链11: `wlan_operate_scan` — 简单扫描

```
wlan_operate_scan(wdev, prim_ch)                    [L966]
 ├─ 同full_bw_scan设置ch_band                         [L976-981]
 ├─ bw=BW_20, ht_bw=HT_BW_20                         [L983-986]
 ├─ [DOT11_VHT_AC] vht_bw=VHT_BW_2040                [L987-990]
 ├─ res->reason = REASON_NORMAL_SCAN                 [L992]
 └─ return hc_radio_res_request(wdev, res)           [L993]
```

**区别**: 固定 BW_20 扫描, 无带宽选择逻辑。

---

## 1.3 条件编译表 (be_phy.c)

| 条件标记 | 影响代码段 | 作用 |
|----------|-----------|------|
| `ANTENNA_CONTROL_SUPPORT` | L39-46 | 天线控制覆盖tx/rx路径数 |
| `CONFIG_ATE` | L62-71 | ATE测试模式跳过T/RX配置写入 |
| `DOT11_VHT_AC` | L97-105, L150-151, L178-179, L202-205, L280-286, L355-368, L987-989, L151 | VHT带宽转换/中心信道 |
| `DOT11_EHT_BE` | L114-141, L190-192, L213-217, L254-255, L290-319, L330-332, L371-412, L372-375, L453-454, L493-502, L515-524, L616-617, L695-696 | EHT 320MHz支持 |
| `DOT11_HE_AX` | L185-188, L447-450 | HE 6GHz参数 |
| `DOT11_N_SUPPORT` | L193-289 | HT/N 模式频宽调整 |
| `CONFIG_MAP_SUPPORT` | L341-349, L373-375 | MAP架构信道变更标记 |
| `CONFIG_AP_SUPPORT` | L540-548, L564-572 | AP模式的DFS流程 |
| `MT_DFS_SUPPORT` | L541-548, L565-572 | DFS雷达检测/CAC |
| `MGMT_TXPWR_CTRL` | L762-785 | 管理帧发射功率控制 |
| `BW_VENDOR10_CUSTOM_FEATURE` | L433-435 | 厂商定制带宽功能 |
| `RT_CFG80211_SUPPORT` | L622-671 | cfg80211内核接口通知 |
| `CONFIG_RA_PHY_RATE_SUPPORT` | (be_internal.h) | 速率自适应phy rate |

---

## 1.4 函数指针表

| 函数指针 | 位置(被调) | 注册/查找方式 | 实现层 | 说明 |
|----------|-----------|-------------|--------|------|
| `chip_do_extra_action` | L302-303 | `hc_get_chip_ops(ad->hdev_ctrl)` → `struct _RTMP_CHIP_OP` | 芯片驱动(hdev层) | BW_320的扩展信道调整，通过 `ops->chip_extra_action` |
| `hc_get_channel_ctrl` | L167 | `ad->hdev_ctrl` 传入 | hdev层 | 获取信道控制结构指针 |
| `hc_radio_res_request` | L550, L963, L993 | `wdev` → hdev_ctrl 链路 | hdev层 | 无线电资源请求(硬件设频) |
| `hc_radio_query_by_wdev` | L587 | `wdev` → hdev_ctrl 链路 | hdev层 | 查询无线电状态 |
| `bss_mngr_dev_update` | L614 | `wdev` → bss_mngr 模块 | mgmt/bss_mngr | 更新BSS管理器IE |
| `bss_mngr_mld_sync_ml_probe_rsp` | L616 | `wdev` → bss_mngr 模块 | mgmt/bss_mngr | ML探测响应同步 |
| `UpdateBeaconHandler_BPCC` | L396-397, L409-410 | `wdev` → bcn 模块 | common/bcn | BPCC Beacon处理更新 |
| `bcn_bpcc_op_lock` | L385, L401 | `wdev` → bcn 模块 | common/bcn | BPCC操作锁 |
| `bcn_bpcc_ct_switch` | L391, L403 | `wdev` → bcn 模块 | common/bcn | BPCC上下文切换 |
| `wdev_sync_prim_ch` | L574 | `wdev` → wdev 模块 | common/wdev | 主信道同步到wdev列表 |
| `ap_update_rf_ch_for_mbss` | L588 | `pAd` → ap 模块 | protocol/ap | MBSS射频信道更新 |
| `UpdatedRaBfInfoBwByWdev` | L593 | `pAd` → ra 模块 | protocol/ra | 速率自适应BF带宽更新 |
| `DfsRadarChannelCheck` | L543, L569 | `pAd` → dfs 模块 | common/cmm_rdm | DFS雷达信道判断 |
| `DfsCacNormalStart` | L544-545, L566 | `pAd` → dfs 模块 | common/cmm_rdm | DFS CAC启动 |
| `WrapDfsRadarDetectStart` | L570 | `pAd` → dfs 模块 | common/cmm_rdm | 雷达检测启动 |

---

## 1.5 未检查返回值表

| 函数调用 | 行号 | 返回值 | 忽略后果 |
|----------|------|--------|---------|
| `wlan_config_get_tx_stream` | L49 | `UINT8` | 若cfg=NULL返回0，下行L56会触发回退到ucTxPath [L56-57] |
| `wlan_config_get_rx_stream` | L50 | `UINT8` | 同上 [L59-60] |
| `ht_ext_cha_adjust` | L199 | `VOID` | 通过指针参数修改，无返回值问题 |
| `get_channel_bw_cap` | L224 | `UCHAR` | 默认返回BW_20，不影响后续比较 |
| `cal_ht_cent_ch` | L273 | `BOOLEAN` | **检查了！** FALSE→return |
| `vht_cent_ch_freq` | L282, L295 | `UCHAR` | 返回中心信道号，无需额外检查 |
| `chip_do_extra_action` | L302 | `INT` | **未检查！** 芯片额外操作返回值被丢弃 |
| `eht_cent_ch_freq` | L310 | `UCHAR` | 纯计算函数 |
| `hc_radio_res_request` | L550 | `BOOLEAN` | **检查了！** !=TRUE走失败路径 |
| `hc_radio_query_by_wdev` | L587 | `INT` | **检查了！** ==HC_STATUS_OK才更新RF |
| `bss_mngr_dev_update` | L614 | `NDIS_STATUS` | **未检查！** 返回值被丢弃 |
| `CFG80211_FindChan` | L640 | 指针 | **检查了！** NULL→return |
| `DfsRadarChannelCheck` | L543, L569 | `BOOLEAN` | **检查了！** TRUE才执行后续 |
| `wlan_config_set_tx_stream` | L65 | ? | 未检查 |
| `wlan_config_set_rx_stream` | L66 | ? | 未检查 |

**主要遗漏**: `chip_do_extra_action` 的返回值 [L302] 和 `bss_mngr_dev_update` [L614] 的返回值被直接丢弃。

---

## 1.6 静默错误表

| 场景 | 行号 | 行为 | 影响 |
|------|------|------|------|
| `wdev==NULL` 传入 | L484-488 | `return` | 不报错，函数静默退出 |
| `cfg==NULL` 在 `phy_freq_get_cfg` | L423-426 | `return` | fcfg未填充完整就返回 |
| `op==NULL` 在 `phy_freq_update` | L334-335 | `return` | operate更新静默跳过 |
| `bcn_bpcc_op_lock` 失败(非中断) | L393-395 | 仅打印 | Beacon IE更新静默跳过 |
| BW回退(区域能力限制) | L229-233 | WARN级别日志 | 带宽静默降低 |
| ZeroWait DFS带宽收缩 | L240-245 | WARN级别日志 | 带宽被DFS ZeroWait机制降低 |
| 40MHz被禁止→回退20MHz | L251-252 | 无日志 | **完全静默** |
| testmode的`cal_cent_ch_ate` | L260-263 | 只返回TRUE | 无失败路径 |
| `wlan_operate_set_prim_ch`中MGMT_TXPWR路径 | L780 | 50us延迟等待 | 若TxPwr event未到, power更新静默跳过 |

---

# 第二部分：mgmt_dev.c (128行)

## 2.1 概览

| 函数名 | 行号 | 类型 | 公开/内部 | 被调用者 |
|--------|------|------|-----------|---------|
| `get_wdev_by_ioctl_idx_and_iftype` | 37-74 | 设备查找 | 外部 | ioctl handler |
| `get_wdev_by_idx` | 76-127 | 设备查找 | 内部导出 | `get_wdev_by_ioctl_idx_and_iftype` |

## 2.2 调用链详解

### 调用链12: `get_wdev_by_ioctl_idx_and_iftype` — ioctl设备查找

```
get_wdev_by_ioctl_idx_and_iftype(pAd, idx, iftype)  [L37]
 ├─ switch(iftype):
 │   ├─ [CONFIG_AP_SUPPORT]
 │   │   ├─ INT_MAIN / INT_MBSSID:
 │   │   │   └─ net_device_offset = MIN_NET_DEVICE_FOR_MBSSID  [L45-46]
 │   │   ├─ [APCLI_SUPPORT] INT_APCLI:
 │   │   │   └─ net_device_offset = MIN_NET_DEVICE_FOR_APCLI   [L50-51]
 │   │   └─ [WDS_SUPPORT] INT_WDS:
 │   │       └─ net_device_offset = MIN_NET_DEVICE_FOR_WDS      [L56-57]
 │   ├─ [CONFIG_STA_SUPPORT] INT_MSTA:
 │   │   └─ net_device_offset = MIN_NET_DEVICE_FOR_MBSSID      [L63-64]
 │   └─ default:
 │       └─ MTWF_DBG error 打印 + break                       [L68-71]
 └─ return get_wdev_by_idx(pAd, idx + net_device_offset)      [L73]
```

**异常路径**: default未匹配 → net_device_offset未初始化(栈上随机值！), 日志打印后执行 `get_wdev_by_idx(pAd, idx + 未初始化值)` → 导致越界访问 [L73]

**严重问题**: default分支下 `net_device_offset` 是栈变量未被赋值即使用。这是 **未初始化栈变量使用** 的bug。

---

### 调用链13: `get_wdev_by_idx` — 核心设备查找

```
get_wdev_by_idx(pAd, idx)                                    [L76]
 ├─ do { ... } while(FALSE)  单轮循环用于break组织逻辑        [L80-121]
 │
 ├─ [CONFIG_AP_SUPPORT + APCLI_SUPPORT]                      [L81-93]
 │   ├─ if idx >= MIN_NET_DEVICE_FOR_APCLI:
 │   │   ├─ idx -= MIN_NET_DEVICE_FOR_APCLI                  [L85]
 │   │   └─ if idx < MAX_APCLI_NUM:
 │   │       └─ wdev = &pAd->StaCfg[idx].wdev; break         [L88-89]
 │
 ├─ [CONFIG_AP_SUPPORT] IF_DEV_CONFIG_OPMODE_ON_AP(pAd):     [L94-111]
 │   ├─ [WDS_SUPPORT]                                        [L95-105]
 │   │   ├─ if idx >= MIN_NET_DEVICE_FOR_WDS:
 │   │   │   ├─ idx -= MIN_NET_DEVICE_FOR_WDS                [L98]
 │   │   │   └─ if idx < MAX_WDS_ENTRY:
 │   │   │       └─ wdev = &pAd->WdsTab.WdsEntry[idx].wdev; break [L101-102]
 │   │
 │   └─ if (idx < pAd->ApCfg.BssidNum || idx == 0) && VALID_MBSS(pAd, idx):
 │       └─ wdev = &pAd->ApCfg.MBSSID[idx].wdev               [L107-108]
 │   └→ break (AP模式一定break)                                [L110]
 │
 ├─ [CONFIG_STA_SUPPORT] IF_DEV_CONFIG_OPMODE_ON_STA(pAd):   [L113-119]
 │   └─ if idx < MAX_MULTI_STA && idx >= 0:
 │       └─ wdev = &pAd->StaCfg[idx].wdev; break              [L115-117]
 │
 └─ if wdev==NULL:                                            [L123-124]
     └─ MTWF_DBG error 打印 "invalid idx"
 └→ return wdev                                               [L126]
```

**查找优先级**:
1. APCLI (仅AP模式)
2. WDS (仅AP模式)
3. MBSSID (仅AP模式)
4. STA (仅STA模式)

**异常路径**:
- `idx` 小于 `MIN_NET_DEVICE_FOR_APCLI` 时 APCLI 跳过
- `idx` 小于 `MIN_NET_DEVICE_FOR_WDS` 时 WDS 跳过
- 若 idx>=BssidNum 且 idx!=0 且 VALID_MBSS 返回 FALSE → wdev 保持 NULL
- 三种模式都未开启 → wdev 保持 NULL
- NULL 返回 + error日志 [L123-124]

---

## 2.3 条件编译表 (mgmt_dev.c)

| 条件标记 | 影响代码段 | 作用 |
|----------|-----------|------|
| `CONFIG_AP_SUPPORT` | L42-60, L81-111 | AP模式下的BSSID/APCLI/WDS查找 |
| `APCLI_SUPPORT` | L48-53, L82-93 | APCLI客户端查找 |
| `WDS_SUPPORT` | L54-59, L94-105 | WDS桥接查找 |
| `CONFIG_STA_SUPPORT` | L61-66, L113-119 | STA模式客户端查找 |

## 2.4 未检查返回值表

本文件无外部函数返回值检查问题，主要风险在调用者传递的 `iftype` 参数。

## 2.5 关键发现

- **行73**: default分支下 `net_device_offset` **未初始化即使用**——这是栈变量未初始化漏洞，可能导致任意内存访问。

---

# 第三部分：mgmt_hw.c (27行)

## 3.1 概览

该文件仅1行有效代码:

```
#include <rt_config.h>    [L26]
```

无任何函数定义。此文件作用可能为：
1. 编译占位
2. 确保 `rt_config.h` 被包含以便生成依赖
3. 预留扩展点

---

# 第四部分：汇总

## 4.1 调用链条数

| 编号 | 入口函数 | 文件 | 行号 |
|------|---------|------|------|
| 1 | `phy_oper_init` | be_phy.c | 25 |
| 2 | `phy_oper_exit` | be_phy.c | 77 |
| 3 | `phy_bw_adjust`(static) | be_phy.c | 85 |
| 4 | `phy_bw_adjust_eht` | be_phy.c | 119 |
| 5 | `operate_loader_phy`(核心) | be_phy.c | 474 |
| 5a | `phy_freq_adjust`(频率计算) | be_phy.c | 163 |
| 5b | `phy_freq_update`(op更新) | be_phy.c | 325 |
| 6 | `phy_freq_get_cfg` | be_phy.c | 418 |
| 7 | `wlan_operate_set_prim_ch` | be_phy.c | 759 |
| 8 | `wlan_operate_set_ch_band` | be_phy.c | 748 |
| 9 | `wlan_operate_set_cen_ch_2` | be_phy.c | 836 |
| 10 | `wlan_operate_full_bw_scan` | be_phy.c | 905 |
| 11 | `wlan_operate_scan` | be_phy.c | 966 |
| 12 | `get_wdev_by_ioctl_idx_and_iftype` | mgmt_dev.c | 37 |
| 13 | `get_wdev_by_idx` | mgmt_dev.c | 76 |

**总计: 13条完整调用链** (be_phy.c 11条, mgmt_dev.c 2条, mgmt_hw.c 0条)

## 4.2 涉及文件

| 文件 | 路径(相对于mt_wifi7/src/mt_wifi) | 角色 |
|------|----------------------------------|------|
| **be_phy.c** | common/mgmt/be_phy.c | 主追溯文件 |
| **mgmt_dev.c** | common/mgmt/mgmt_dev.c | 设备查找 |
| **mgmt_hw.c** | common/mgmt/mgmt_hw.c | 空的占位文件 |
| be_internal.h | include/common/mgmt/be_internal.h | wlan_config/wlan_operate结构定义 |
| be_export.h | include/common/mgmt/be_export.h | freq_cfg/freq_oper/phy_op结构定义 |
| config_phy.c | common/config_phy.c | config_get/set_tx/rx_stream |
| config_ht.c | protocol/leagcy/config_ht.c | config_get_ht_bw |
| mgmt_vht.c | protocol/ac/mgmt_vht.c | rf_bw_2_vht_bw, vht_cent_ch_freq |
| mgmt_eht.c | protocol/be/mgmt_eht.c | eht_cent_ch_freq |
| mgmt_ht.c | protocol/leagcy/mgmt_ht.c | cal_ht_cent_ch |
| rt_channel.c | common/rt_channel.c | ht_ext_cha_adjust, phy_bw_2_nl_bw |
| cmm_sync.c | common/cmm_sync.c | get_channel_bw_cap, Is40MHzForbid |
| bcn.c | common/bcn.c | bcn_bpcc_op_lock, UpdateBeaconHandler_BPCC |
| cmm_rdm_mt.c | common/cmm_rdm_mt.c | DfsRadarChannelCheck, DfsCacNormalStart |
| wdev.c | common/wdev.c | is_testmode_wdev |
| rt_linux.c | os/linux/rt_linux.c | os_zero_mem (memset封装) |
| rt_channel.c | common/rt_channel.c | phy_bw_2_nl_bw |
| cmm_chip.h | include/hw_ctrl/cmm_chip.h | chip_do_extra_action函数指针 |
| hdev_ctrl.h | include/hdev_ctrl.h | hc_* 系列函数声明, freq_oper前向声明 |
| hdev_basic.h | include/hw_ctrl/hdev/hdev_basic.h | radio_res结构定义 |
| rtmp_def.h | include/rtmp_def.h | WMODE_CAP_* 宏定义 |
| rtmp.h | include/rtmp.h | MCS_NSS_CAP宏 |
| ate.h | ate/include/ate.h | ATE_ON宏 |
| chlist.h | include/chlist.h | ht_ext_cha_adjust/phy_bw_2_nl_bw 声明 |
| vht.h | include/vht.h | rf_bw_2_vht_bw/vht_cent_ch_freq声明 |
| eht.h | include/eht.h | eht_cent_ch_freq声明 |
| ht.h | include/ht.h | cal_ht_cent_ch声明 |
| bcn.h | include/bcn.h | bcn_bpcc_* / UpdateBeaconHandler_BPCC声明 |
| mt_rdm.h | include/mt_rdm.h | DFS相关声明 |
| wifi_sys_info.h | include/common/wifi_sys_info.h | WDEV_BSS_STATE宏 |
| mt_os_util.h | include/common/mt_os_util.h | os_zero_mem声明 |
| bss_mngr.h | include/bss_mngr.h | bss_mngr_dev_update声明 |
| ap_cfg.h | include/ap/ap_cfg.h | ap_update_rf_ch_for_mbss声明 |
| afc.h | include/afc.h | UpdatedRaBfInfoBwByWdev声明 |
| config_export.h | include/common/config_export.h | wlan_config_get_* 导出声明 |

**总计: 约30+个文件** (包含头文件链)

## 4.3 条件编译表 (全局)

| 条件标记 | 文件分布 | 说明 |
|----------|---------|------|
| `DOT11_EHT_BE` | be_phy.c(11处) | WiFi 7 EHT 320MHz |
| `DOT11_VHT_AC` | be_phy.c(6处) | WiFi 5 VHT 80/160MHz |
| `DOT11_HE_AX` | be_phy.c(2处) | WiFi 6 HE |
| `DOT11_N_SUPPORT` | be_phy.c(1处) | WiFi 4 HT |
| `CONFIG_AP_SUPPORT` | be_phy.c+mgmt_dev.c | AP模式 |
| `CONFIG_STA_SUPPORT` | mgmt_dev.c | STA模式 |
| `APCLI_SUPPORT` | mgmt_dev.c | APCLI |
| `WDS_SUPPORT` | mgmt_dev.c | WDS |
| `CONFIG_ATE` | be_phy.c | ATE测试模式 |
| `ANTENNA_CONTROL_SUPPORT` | be_phy.c | 天线控制 |
| `CONFIG_MAP_SUPPORT` | be_phy.c | MAP架构 |
| `MT_DFS_SUPPORT` | be_phy.c | DFS雷达 |
| `MGMT_TXPWR_CTRL` | be_phy.c | 管理帧TX功率 |
| `BW_VENDOR10_CUSTOM_FEATURE` | be_phy.c | 厂商带宽定制 |
| `RT_CFG80211_SUPPORT` | be_phy.c | cfg80211内核接口 |
| `CONFIG_RA_PHY_RATE_SUPPORT` | be_internal.h | 速率PHY |

## 4.4 函数指针表 (完整)

| 函数指针 / ops回调 | 定义位置 | 被调位置(be_phy.c) | 绑定方式 |
|-------------------|---------|-------------------|---------|
| `chip_do_extra_action` | cmm_chip.h:1688 | L302 | `chip_ops->chip_extra_action` |
| `set_chan` | hdev_ctrl.h:67 | L550(L963,L993) via hc_radio_res_request | `mtk_hdev_ops->set_chan` |
| `radio_info` | hdev_ctrl.h:66 | L587 via hc_radio_query_by_wdev | `mtk_hdev_ops->radio_info` |
| `get_hw_band_idx` | hdev_ctrl.h:85 | L237 via hc_get_hw_band_idx | `mtk_hdev_ops->get_hw_band_idx` |

## 4.5 未检查返回值表 (再汇总)

| 调用位置 | 函数 | 文件:行 | 返回值类型 | 风险级别 |
|----------|------|---------|-----------|---------|
| `phy_freq_adjust` L302 | `chip_do_extra_action` | be_phy.c:302 | INT | **中** — 芯片扩展动作结果被丢弃 |
| `operate_loader_phy` L614 | `bss_mngr_dev_update` | be_phy.c:614 | NDIS_STATUS | **低** — 日志会反映问题 |
| `operate_loader_phy` L616 | `bss_mngr_mld_sync_ml_probe_rsp` | be_phy.c:616 | (隐式) | **低** |
| `operate_loader_phy` L65-66 | `wlan_config_set_tx/rx_stream` | be_phy.c:65-66 | 未知 | **低** — 不回写也无影响 |
| `get_wdev_by_ioctl_idx_and_iftype` L73 | `get_wdev_by_idx` | mgmt_dev.c:73 | 指针 | **高** — 但调用方自行判断 |

## 4.6 静默错误表 (再汇总)

| 场景 | 位置 | 影响 | 风险 |
|------|------|------|------|
| `wdev==NULL` 在 `operate_loader_phy` | be_phy.c:484 | 整个频率切换跳过 | **中** — 调用方应确保非NULL |
| 40MHz被禁止回退20MHz无日志 | be_phy.c:251 | 带宽静默降低 | **高** — 调试困难 |
| `cfg==NULL` 在 `phy_freq_get_cfg` | be_phy.c:423 | fcfg部分字段未填充 | **高** — 后续使用未初始化fcfg |
| `op==NULL` 在 `phy_freq_update` | be_phy.c:334 | operate更新跳过 | **中** |
| ZeroWait DFS收缩仅WARN日志 | be_phy.c:243 | 带宽收缩 | **低** — WARN可追踪 |
| MGMT_TXPWR 50us超时静默跳过 | be_phy.c:780-783 | TX功率未更新 | **低** |
| `get_wdev_by_ioctl_idx_and_iftype` default分支 `net_device_offset` 未初始化 | mgmt_dev.c:73 | 栈变量随机值→越界访问 | **严重** — 潜在崩溃 |

## 4.7 关键缺陷

1. **[严重] mgmt_dev.c:73 栈变量未初始化**: `get_wdev_by_ioctl_idx_and_iftype` 函数中，`net_device_offset` 在 default 分支下未赋值即传入 `get_wdev_by_idx`，导致 `idx + 随机值` 的数组越界访问。

2. **[中] be_phy.c:251 40MHz回退完全静默**: `Is40MHzForbid` 触发后带宽从40MHz回退到20MHz无任何日志，调试极其困难。

3. **[中] be_phy.c:423 配置空指针导致不完整读取**: `phy_freq_get_cfg` 在 `cfg==NULL` 时直接返回，但 `fcfg` 结构体可能被调用方后续继续使用不完整字段。

4. **[中] be_phy.c:302 chip_do_extra_action 返回值丢弃**: BW_320路径中芯片特定操作的返回值未被检查，若芯片调整失败不会被发现。

## 4.8 其他模块

| 模块 | 交互方式 | 说明 |
|------|---------|------|
| **hdev层** | `hc_*` 函数 | 硬件抽象层，通过hdev_ctrl接口操作芯片 |
| **bss_mngr** | `bss_mngr_*` | BSS管理器，负责IE更新和MLD同步 |
| **bcn模块** | `bcn_bpcc_*`, `UpdateBeaconHandler_BPCC` | Beacon BPCC操作锁和IE更新 |
| **cfg80211** | `cfg80211_ch_switch_notify` | Linux内核cfg80211接口(仅kernel side) |
| **DFS模块** | `Dfs*` | DFS雷达检测和CAC |
| **AP模块** | `ap_update_rf_ch_for_mbss` | MBSS信道更新 |
| **RA模块** | `UpdatedRaBfInfoBwByWdev` | 速率自适应/波束成形 |
| **ATE模块** | `ATE_ON` | 产测模式 |
| **MAP模块** | `IS_MAP_*` | EasyMesh MAP架构标记 |

---

## 4.9 数据流总结

```
外部配置(ioctl/cfg80211)
       ↓
  wlan_operate_set_prim_ch / set_ch_band / set_phy
       ↓
  phy_freq_get_cfg(wdev)   ← 从 wlan_config(wpf_cfg) 读取
       ↓
  operate_loader_phy(wdev, cfg)
       ├─ phy_freq_adjust(wdev, cfg, &oper_dev)
       │   ├─ ht_ext_cha_adjust           ← 基于信道有效性调整HT
       │   ├─ phy_bw_adjust               ← HT/VHT带宽映射
       │   ├─ phy_bw_adjust_eht           ← [EHT] EHT带宽协商
       │   ├─ get_channel_bw_cap          ← 区域法规限制
       │   ├─ Is40MHzForbid               ← 40MHz禁令检查
       │   └─ cal_ht/vht/eht_cent_ch_freq ← 中心信道计算
       │
       ├─ phy_freq_update(wdev, &oper_dev)
       │   └→ 更新 wlan_operate(wpf_op) 各子结构
       │   └→ [VHT/EHT changed] UpdateBeaconHandler_BPCC
       │
       ├─ hc_radio_res_request(wdev, &res)  ← 请求硬件设频
       │   └→ 芯片实际切换信道/带宽
       │
       ├─ [所有wdev] phy_freq_update + BSS更新
       │
       └─ [cfg80211] cfg80211_ch_switch_notify ← 通知内核
```

---

# 第五部分：原始文件统计

## be_phy.c — 996行

- 包含头文件: `rt_config.h`, `mgmt/be_internal.h`, `hdev/hdev.h`
- 总函数: 25个已命名 + 3个static
- 外部函数调用: ~30+个
- 宏: ~10个(MCS_NSS_CAP, WMODE_CAP_*, ATE_ON, etc.)
- 条件编译点: 25处
- 锁: `OS_SEM_LOCK/UNLOCK` (中断路径), `bcn_bpcc_op_lock`
- 循环: L577 `for(i<WDEV_NUM_MAX)`, L608 `for(i<WDEV_NUM_MAX)`

## mgmt_dev.c — 128行

- 包含头文件: `rt_config.h`
- 总函数: 2个
- 条件编译点: 5处
- 循环: `do { ... } while(FALSE)` 技巧用于break逻辑

## mgmt_hw.c — 27行

- 包含头文件: `<rt_config.h>`
- 有效代码: 0行函数定义
- 用途: 编译占位/依赖生成
