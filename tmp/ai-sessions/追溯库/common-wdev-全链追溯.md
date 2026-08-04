# wdev.c 全链追溯报告

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/wdev.c`
**行数**: 1423 行
**生成时间**: 2026-07-11
**仓库**: immortalwrt MT798x, MediaTek SDK mt_wifi7

---

## 目录

1. [函数清单（按行号排序）](#1-函数清单按行号排序)
2. [调用链追溯](#2-调用链追溯)
3. [条件编译全分支表](#3-条件编译全分支表)
4. [有源码分析](#4-有源码分析)
5. [汇总表](#5-汇总表)

---

## 1. 函数清单（按行号排序）

| # | 行号 | 函数名 | 作用域 | 类型 |
|---|---|---|---|---|
| 1 | L19 | `is_testmode_wdev()` | 文件级 | 工具查询 |
| 2 | L33 | `wdev_edca_acquire()` | extern | EDCA 获取 |
| 3 | L67 | `get_default_wdev()` | 全局 | 默认 wdev 获取 |
| 4 | L83 | `wdev_idx_unreg()` | 本地 static | wdev 注销 |
| 5 | L124 | `RxTrackingInit()` | 本地 static | MAC_REPEATER 跟踪初始化 |
| 6 | L144 | `wdev_idx_reg()` | 全局 | wdev 注册 |
| 7 | L189 | `BssInfoArgumentLink()` | 全局 | BSS 信息绑定（核心） |
| 8 | L392 | `BssInfoArgumentUnLink()` | 全局 | BSS 信息解绑 |
| 9 | L404 | `wdev_ops_register()` | 全局 | ops 注册 |
| 10 | L432 | `wdev_init()` | 全局 | wdev 初始化 |
| 11 | L470 | `wdev_init_for_bound_wdev()` | 全局 | 轻量 wdev 初始化 |
| 12 | L486 | `wdev_attr_update()` | 全局 | 属性更新 |
| 13 | L540 | `wdev_deinit()` | 全局 | wdev 反初始化 |
| 14 | L565 | `wdev_config_init()` | 全局 | 配置初始化 |
| 15 | L592 | `WdevSearchByBssid()` | 全局 | RT_CFG80211 → 按 BSSID 搜索 |
| 16 | L616 | `wdev_fsm_init()` | 全局 | 状态机初始化 |
| 17 | L632 | `wdev_search_by_address()` | 全局 | 按 MAC 地址搜索 |
| 18 | L671 | `wdev_search_by_omac_idx()` | 全局 | 按 OmacIdx 搜索 |
| 19 | L694 | `wdev_search_by_band_omac_idx()` | 全局 | 按 Band+Omac 搜索 |
| 20 | L717 | `wdev_search_by_pkt()` | inline | 从 SKB 搜索 |
| 21 | L730 | `wdev_search_by_idx()` | inline | 按序号搜索 |
| 22 | L743 | `wdev_search_by_wcid()` | inline | 按 WCID 搜索 |
| 23 | L763 | `wdev_search_by_netdev()` | 全局 | 按 net_device 搜索 |
| 24 | L789 | `update_att_from_wdev()` | 全局 | wdev 属性同步 |
| 25 | L900 | `wdev_sync_prim_ch()` | 全局 | 主信道同步 |
| 26 | L922 | `DoActionBeforeDownIntf()` | 全局 | 接口关闭前动作 |
| 27 | L932 | `DoActionAfterDownIntf()` | 全局 | 接口关闭后动作 |
| 28 | L939 | `wdev_sync_ht_bw()` | 全局 | BW_VENDOR10 → HT 带宽同步 |
| 29 | L978 | `wdev_sync_vht_bw()` | 全局 | BW_VENDOR10 → VHT 带宽同步 |
| 30 | L1019 | `IS_SYNC_BW_POLICY_VALID()` | 全局 | BW_VENDOR10 → 策略校验 |
| 31 | L1035 | `phy_sync_wdev()` | 全局 | PHY 同步 |
| 32 | L1069 | `wdev_if_up_down()` | 全局 | 接口状态设置 |
| 33 | L1082 | `wdev_sync_ch_by_rfic()` | 全局 | 按 RFIC 同步信道 |
| 34 | L1102 | `wdev_do_open()` | 全局 | ops 分发 → open |
| 35 | L1110 | `wdev_do_close()` | 全局 | ops 分发 → close |
| 36 | L1118 | `wdev_do_linkup()` | 全局 | ops 分发 + EHT → linkup |
| 37 | L1135 | `wdev_do_linkdown()` | 全局 | ops 分发 + EHT → linkdown |
| 38 | L1148 | `wdev_do_conn_act()` | 全局 | ops 分发 + EHT MLD → conn_act |
| 39 | L1185 | `wdev_do_disconn_act()` | 全局 | ops 分发 + EHT MLD → disconn_act |
| 40 | L1202 | `wdev_phy_default_init()` | 全局 | PHY 默认初始化 |
| 41 | L1277 | `wdev_ap_default_init()` | 全局 | AP 默认初始化 |
| 42 | L1375 | `wdev_sta_default_init()` | 全局 | STA 默认初始化 |

---

## 2. 调用链追溯

### 2.1 核心生命周期链

```
wdev_init(L432)
├── [LOCAL]     wdev_idx_reg()                     → wdev_list[] 注册
│   └── [COND]  RxTrackingInit()                   → MAC_REPEATER_SUPPORT
├── [SAME-DIR]  init_vie_ctrl()                    → vendor.c
└── [RTMP]      Ndis* / RTMP_SEM_EVENT_INIT        → OS 抽象层

wdev_attr_update(L486)
├── [COND]  CONFIG_AP_SUPPORT
│   └── [HW-CTRL] AsicSetWdevIfAddr()              → cmm_asic.c (hw_ctrl)
├── [COND]  CONFIG_STA_SUPPORT
│   └── [HW-CTRL] AsicSetWdevIfAddr()              → cmm_asic.c (hw_ctrl)
├── [HW-CTRL] HcAcquireRadioForWdev()              → hdev_ctrl.c
└── [HW-CTRL] HcAcquireGroupKeyWcid()              → hdev_ctrl.c

wdev_deinit(L540)
├── [SAME-DIR]  deinit_vie_ctrl()                  → vendor.c
├── [RTMP]      RTMP_SEM_EVENT_DESTORY
├── [EXTERN]    wlan_operate_exit()                 → protocol layer
└── [LOCAL]     wdev_idx_unreg()                   → wdev_list[] 注销
```

### 2.2 BSS Info 核心链

```
BssInfoArgumentLink(L189)  [~200 行, 文件核心]
│
├── INTERNAL:
│   ├── hc_get_bssidx()                             → hdev_ctrl.c
│   ├── os_move_mem()                               → OS 抽象
│   ├── SecHWCipherSuitMapping()                    → security/cmm_sec.c
│   └── hc_radio_query_by_wdev()                    → hdev_ctrl.c
│
├── wdev_type 分支:
│   ├── WDEV_TYPE_STA:
│   │   ├── HcAcquireGroupKeyWcid() + HcAcquireGroupKeyWcid2()  → hdev_ctrl.c
│   │   ├── TRTableInsertMcastEntry()               → mgmt_entrytb.c
│   │   ├── [COND] CONFIG_KEEP_ALIVE_OFFLOAD
│   │   ├── [COND] CONFIG_STA_SUPPORT → uapsd_config_get()  → uapsd.c
│   │   └── [COND] DOT11_EHT_BE → wifi_sys_bss_query_mld()  → wifi_sys_info.c
│   ├── WDEV_TYPE_ADHOC:
│   │   └── HcAcquireGroupKeyWcid() + HcAcquireGroupKeyWcid2()
│   ├── WDEV_TYPE_WDS:       (仅设标志)
│   ├── WDEV_TYPE_GO:
│   │   ├── HcAcquireGroupKeyWcid() + HcAcquireGroupKeyWcid2()
│   │   └── MgmtTableSetMcastEntry()                → mgmt_entrytb.c
│   ├── WDEV_TYPE_GC:
│   │   └── HcAcquireGroupKeyWcid() + HcAcquireGroupKeyWcid2()
│   └── WDEV_TYPE_AP/default:
│       ├── HcAcquireGroupKeyWcid()
│       ├── MgmtTableSetMcastEntry()
│       └── [COND] CONFIG_AP_SUPPORT
│
├── 公共后处理:
│   ├── wdev_edca_acquire()                         → [self] L33
│   │   └── hwifi_update_edca()                    → hwifi_main.c (hw_ctrl)
│   ├── HcGetWmmIdx()                              → MACRO (hdev_ctrl.h:WmmIdx)
│   ├── [COND] MCAST_RATE_SPECIFIC
│   ├── [COND] RACTRL_FW_OFFLOAD_SUPPORT
│   │   └── raWrapperConfigSet()                   → ra_wrapper_embedded.c
│   │       └── → rate_ctrl 层 (hw_ctrl/phy/rate_ctrl/)
│   └── [COND] DOT11_HE_AX
│       └── fill_bssinfo_he()                      → mgmt_he.c (protocol/ax/)
│
│   └── [COND] BCN_PROTECTION_SUPPORT
```

### 2.3 搜索函数族

```
WdevSearchByBssid(L592)          → 遍历 pAd->wdev_list[], 匹配 bssid
  └── [RT_CFG80211_SUPPORT]

wdev_search_by_address(L632)     → 遍历 wdev_list[], 匹配 if_addr
  └── [COND] MAC_REPEATER_SUPPORT → lookup_rept_entry()

wdev_search_by_omac_idx(L671)    → 遍历 wdev_list[], 匹配 OmacIdx

wdev_search_by_band_omac_idx(L694) → 遍历 wdev_list[], 匹配 BandIdx+OmacIdx

wdev_search_by_pkt(L717)         → RTMP_GET_PACKET_WDEV(pkt) → wdev_list[idx]
wdev_search_by_idx(L730)         → wdev_list[idx] (直接索引)

wdev_search_by_wcid(L743)        → tr_entry_get(pAd, wcid) → mgmt_entrytb.c
  └── tr_entry->wdev

wdev_search_by_netdev(L763)      → 遍历 wdev_list[], 匹配 if_dev
  └── [COND] CONFIG_VLAN_GTK_SUPPORT → CFG80211_MatchVlandev()
```

### 2.4 Ops 分发链

```
wdev_ops_register(L404)
├── mt_detect_wmm_traffic()      → cmm_data.c (WMM_DETECT_METHOD1)
├── detect_wmm_traffic()         → cmm_data.c (WMM_DETECT_METHOD2)
└── wifi_mlme_ops_register()     → wifi_sys_info.c

wdev_do_open(L1102)         → wdev->wdev_ops->open(wdev)
wdev_do_close(L1110)        → wdev->wdev_ops->close(wdev)
wdev_do_linkup(L1118)       → [EHT] sta_mld_link_up() + wdev->wdev_ops->linkup()
wdev_do_linkdown(L1135)     → [EHT] sta_mld_link_down() + wdev->wdev_ops->linkdown()
wdev_do_conn_act(L1148)     → [EHT] get_mld_entry_by_mac() + bss_mngr_mld_conn_act() / sta_mld_connect_act() + wdev->wdev_ops->conn_act()
wdev_do_disconn_act(L1185)  → [EHT] sta_mld_disconnect_act() + wdev->wdev_ops->disconn_act()
```

### 2.5 PHY/CHANNEL 同步链

```
wdev_phy_default_init(L1202)
├── PD_GET_CHIP_CAP_PTR()                            → chip_cap
├── cfgmode_2_wmode()                                → cmm_cfg.c
├── wlan_config_set_ch_band()                        → be_phy.c
├── hc_get_channel_ctrl()                            → hdev_ctrl.c
│   └── hc_get_hdev_ctrl()
├── [COND] DOT11_HE_AX / CONFIG_AP_SUPPORT → wlan_config_set_he6g_op_present()
└── [COND] BW_VENDOR10_CUSTOM_FEATURE → SET_APCLI_SYNC_PEER_DEAUTH_ENBL()

phy_sync_wdev(L1035)
├── update_att_from_wdev()                           → [self] L789
│   ├── wlan_config_get/set_* 系列                    → protocol/*/be_*.c
│   ├── wlan_operate_* 系列                           → protocol/*/be_*.c
│   └── wlan_operate_update_ht_cap()
├── [COND] TXBF_SUPPORT  → wlan_config_get/set_etxbf/itxbf
├── [COND] DOT11_EHT_BE  → wlan_config_get/set_eht_*
├── [COND] DOT11_HE_AX   → wlan_config_get/set_he_*
│   └── [COND] WIFI_TWT_SUPPORT → wlan_config_set_he_twt_support()
└── [COND] MCAST_RATE_SPECIFIC

wdev_sync_prim_ch(L900)
└── HcGetBandByWdev()                                → hdev_ctrl.c

wdev_sync_ch_by_rfic(L1082)
└── wmode_2_rfic()                                   → cmm_cfg.c
```

### 2.6 AP/STA 默认初始化链

```
wdev_ap_default_init(L1277) [CONFIG_AP_SUPPORT]
├── wdev_phy_default_init()                          → [self] L1202
├── [COND] UAPSD_SUPPORT → UAPSD_INFO_INIT()
│   └── [COND] RT_CFG80211_SUPPORT → SecConfig.PairwiseKeyId_set_flag
├── [COND] CONFIG_MAP_SUPPORT → MAP_Init()           → map.c
├── [COND] DPP_R2_SUPPORT
├── [COND] DFS_VENDOR10_CUSTOM_FEATURE → SET_V10_OLD_CHNL_VALID()
├── [COND] DOT1X_SUPPORT → SecConfig 初始化
├── [COND] VLAN_SUPPORT → VLAN 初始化
├── [COND] CONFIG_VLAN_GTK_SUPPORT → vlan_gtk_list
├── [COND] CONFIG_RA_PHY_RATE_SUPPORT → eap 速率初始化
├── [COND] MCAST_RATE_SPECIFIC → mcast 速率初始化
├── ie_filter_init()                                 → IE 过滤初始化
└── [COND] WSC_INCLUDED → ApWscDefaultInit()         → wsc.c

wdev_sta_default_init(L1375) [CONFIG_STA_SUPPORT]
├── wdev_phy_default_init()                          → [self] L1202
├── [COND] CONFIG_MAP_SUPPORT → MAP_Init()           → map.c
├── [COND] VLAN_SUPPORT
├── [COND] APCLI_CFG80211_SUPPORT / DOT1X_SUPPORT
├── [COND] UAPSD_SUPPORT
├── pEapolPktFromAP → os_alloc_mem() / os_zero_mem()
└── [COND] WSC_INCLUDED → StaWscDefaultInit()       → wsc.c
```

---

## 3. 条件编译全分支表

### 3.1 完整条件宏清单

| 条件宏 | 出现位置 | 分支含义 |
|---|---|---|
| `CONFIG_AP_SUPPORT` | L38,L46,L69,L197,L305,L491,L507,L1256,L1263,L1279,L1372 | AP 模式支持 |
| `CONFIG_STA_SUPPORT` | L47,L55,L74,L195,L242,L508,L1377,L1421 | STA 模式支持 |
| `WDS_SUPPORT` | L42 | WDS 中继支持 |
| `MAC_REPEATER_SUPPORT` | L117,L164,L636,L653 | MAC 层中继支持 |
| `DOT11_EHT_BE` | L210,L257,L795,L838,L1120,L1137,L1150,L1187 | EHT (Wi-Fi 7) 支持 |
| `CONFIG_KEEP_ALIVE_OFFLOAD` | L235 | STA 保活卸载 |
| `DOT11V_MBSSID_SUPPORT` | L247 | 多 BSSID (802.11v) |
| `UAPSD_SUPPORT` | L253,L1285,L1397 | UAPSD 省电支持 |
| `DOT11_HE_AX` | L381,L397,L863,L1258 | HE (Wi-Fi 6) 支持 |
| `MCAST_RATE_SPECIFIC` | L348,L368,L884,L896,L1357,L1367 | 组播速率单独配置 |
| `MCAST_VENDOR10_CUSTOM_FEATURE` | L350,L359,L887,L889,L1358 | 组播速率 vendor 定制 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | L377 | 速率控制 FW 卸载 |
| `BCN_PROTECTION_SUPPORT` | L385 | Beacon 保护 |
| `GN_MIXMODE_SUPPORT` | L322 | G/N 混合模式 |
| `RT_CFG80211_SUPPORT` | L582,L614,L1287,L1307,L1313 | cfg80211 支持 |
| `BW_VENDOR10_CUSTOM_FEATURE` | L937,L1270 | 带宽 vendor 定制 |
| `DOT11_N_SUPPORT` | L938 | 802.11n 支持 |
| `DOT11_VHT_AC` | L792,L977 | 802.11ac 支持 |
| `VHT_BW_160` | L988 | 160MHz 带宽 |
| `TXBF_SUPPORT` | L805,L816 | 发射波束成形 |
| `WIFI_TWT_SUPPORT` | L870 | TWT 省电支持 |
| `CONFIG_VLAN_GTK_SUPPORT` | L778,L1327 | VLAN GTK 支持 |
| `CONFIG_MAP_SUPPORT` | L1292,L1379 | EasyMesh MAP 支持 |
| `DPP_R2_SUPPORT` | L1296 | DPP R2 支持 |
| `DFS_VENDOR10_CUSTOM_FEATURE` | L1300 | DFS vendor 定制 |
| `DOT1X_SUPPORT` | L1304,L1393 | 802.1X 支持 |
| `VLAN_SUPPORT` | L1320,L1384 | VLAN 支持 |
| `CONFIG_RA_PHY_RATE_SUPPORT` | L1280,L1337 | RA PHY 速率支持 |
| `WSC_INCLUDED` | L1369,L1418 | WSC/WPS 支持 |
| `APCLI_CFG80211_SUPPORT` | L1392 | AP Client cfg80211 |

### 3.2 条件编译组合路径

**AP 模式最小路径**: `CONFIG_AP_SUPPORT` + (无 UAPSD/MAP/DPP/DFS/DOT1X/VLAN/WSC)
→ 函数: `wdev_edca_acquire` → AP 分支, `get_default_wdev` → ApCfg, `BssInfoArgumentLink` → AP 分支, `wdev_ap_default_init` → 仅 PHY 初始化

**STA 模式最小路径**: `CONFIG_STA_SUPPORT` + (无 UAPSD/VLAN/WSC)
→ 函数: `wdev_edca_acquire` → STA 分支, `get_default_wdev` → StaCfg, `BssInfoArgumentLink` → STA 分支 + KeepAlive, `wdev_sta_default_init` → 仅 PHY 初始化

**Wi-Fi 7 (EHT) 全功能**: `DOT11_EHT_BE` + `DOT11_HE_AX` + `DOT11_VHT_AC` + `DOT11_N_SUPPORT`
→ 附加路径: `wdev_do_linkup/linkdown/conn_act/disconn_act` → MLD 预处理, `BssInfoArgumentLink` → MLD 信息查询, `update_att_from_wdev` → EHT BW/NSS 同步

**中继 (Repeater)**: `MAC_REPEATER_SUPPORT` + `WDS_SUPPORT`
→ 附加路径: `RxTrackingInit`, `wdev_search_by_address` → `lookup_rept_entry`

**EasyMesh**: `CONFIG_MAP_SUPPORT`
→ 附加路径: `wdev_ap_default_init` → `MAP_Init(AP)`, `wdev_sta_default_init` → `MAP_Init(STA)`

---

## 4. 有源码分析

### 4.1 边界定义

MediaTek mt_wifi7 SDK 的有源码在不同层级：

- **Layer 0**: `wdev.c` 自身代码 — 全部开源
- **Layer 1**: 同目录 `common/` 调用 — 开源 (`cmm_cfg.c`, `cmm_data.c`, `vendor.c`, `scan.c`, `mgmt_entrytb.c`, `wifi_sys_info.c`, `bss_mngr_main.c`, `fsm_*.c`, `security/cmm_sec.c` 等)
- **Layer 2**: `hw_ctrl/` 层 — 开源 (`hdev_ctrl.c`, `cmm_asic.c`, `hwifi_main.c`, `ra_wrapper_embedded.c` 等)
- **Layer 3**: `protocol/` 层 — 开源 (`be_ht.c`, `be_vht.c`, `be_he.c`, `be_eht.c`, `be_phy.c`, `bcolor_ctrl.c`, `mgmt_he.c` 等)
- **Layer 4**: `chip/` 层 — **部分有源码**（芯片特定代码，可能含预编译 .o）
- **Layer 5**: `mtk_hwifi` 独立模块 — **有源码** (`wlan_hwifi/src/`，编译为 `mtk_hwifi.ko`，与主驱动分离)
- **Layer 6**: MCU 固件 — **有源码**（无源代码）

### 4.2 wdev.c 调用链有源码穿越点

`wdev.c` 自身的调用最深到 **Layer 2 (hw_ctrl)**，而 hw_ctrl 再调用 Layer 5 (mtk_hwifi 有源码模块)。

**实际有源码穿越链**（wdev.c → ... → 有源码）：

```
wdev.c
  → hw_ctrl/hdev_ctrl.c  (开源)
    → hc_get_hdev_ctrl() → wdev->sys_handle (通过指针访问 hdev_ctrl)
    → HcAcquireRadioForWdev → [内部调用 hw_start/hw_stop → mtk_hwifi 有源码]

  → hw_ctrl/hwifi_main.c  (开源)
    → hwifi_update_edca() → [内部调用 MAC 层 → mtk_hwifi 有源码]

  → hw_ctrl/cmm_asic.c  (开源)
    → AsicSetWdevIfAddr() → [内部调用 MAC/PHY 寄存器 → mtk_hwifi 有源码]

  → hw_ctrl/phy/rate_ctrl/ra_wrapper_embedded.c  (开源)
    → raWrapperConfigSet() → [速率控制 → mtk_hwifi 有源码]

  → protocol/ax/be_he.c / mgmt_he.c  (开源)
    → fill_bssinfo_he() → [HE 配置 → 最终调 ASIC → mtk_hwifi 有源码]

  → common/bss_mngr/bss_mngr_main.c  (开源)
    → bss_mngr_mld_conn_act() → [MLD 连接 → mtk_hwifi 有源码]

  → common/mgmt/mgmt_entrytb.c  (开源)
    → tr_entry_get() → 内部查找 tr_entry 表
    → TRTableInsertMcastEntry() / MgmtTableSetMcastEntry() → [写 MCU → mtk_hwifi 有源码]
```

### 4.3 有源码模块接口

| 有源码模块 | 接口文件 | 从 wdev.c 经哪些函数到达 |
|---|---|---|
| `mtk_hwifi.ko` (MAC 层) | `include/os/hwifi_main.h` | `hwifi_update_edca()` (L62, L396) |
| `mtk_hwifi.ko` (ASIC 层) | `include/hw_ctrl/cmm_asic.h` | `AsicSetWdevIfAddr()` (L495, L510) |
| `mtk_hwifi.ko` (MCU 接口) | (间接) | `HcAcquireGroupKeyWcid()` → `hdev_ctrl.c` → 再向下 |
| `mtk_hwifi.ko` (PHY/RF) | (间接) | `hc_radio_query_by_wdev()` → `hdev_ctrl.c` → 再向下 |

### 4.4 关键观察

1. **wdev.c 不直接调用有源码函数** — 所有调用都有中间开源函数层
2. **有源码在 hw_ctrl 内部**：`hdev_ctrl.c`、`hwifi_main.c`、`cmm_asic.c` 再向下调用时触碰 `mtk_hwifi` 模块
3. **芯片层部分有源码**：`chip/` 目录下部分代码来自预编译包 `dl/mt798x-*-obj.tar.xz`
4. **所有 `wlan_config_*` / `wlan_operate_*` 函数开源** — 在 `protocol/` 和 `common/mgmt/` 下有完整源码

---

## 5. 汇总表

### 5.1 函数统计

| 指标 | 值 |
|---|---|
| 总函数 | 42 |
| static 本地函数 | 2 (`wdev_idx_unreg`, `RxTrackingInit`) |
| inline 函数 | 3 (`wdev_search_by_pkt`, `wdev_search_by_idx`, `wdev_search_by_wcid`) |
| extern/全局函数 | 37 |
| 条件编译函数 | 5 (`WdevSearchByBssid`: RT_CFG80211; `wdev_sync_ht_bw`: BW_VENDOR10; `wdev_sync_vht_bw`: BW_VENDOR10; `IS_SYNC_BW_POLICY_VALID`: BW_VENDOR10; `wdev_ap_default_init`: CONFIG_AP_SUPPORT) |

### 5.2 外部调用统计（去重）

| 目标子系统 | 函数数 | 代表性函数 |
|---|---|---|
| `hw_ctrl/hdev_ctrl.c` | 8 | `HcAcquireRadioForWdev`, `HcGetBandByWdev`, `hc_get_bssidx`, `hc_radio_query_by_wdev`, `hc_get_channel_ctrl`, `HcIsRadioAcq`, `HcAcquireGroupKeyWcid`, `HcAcquireGroupKeyWcid2` |
| `hw_ctrl/hwifi_main.c` | 1 | `hwifi_update_edca` |
| `hw_ctrl/cmm_asic.c` | 1 | `AsicSetWdevIfAddr` |
| `hw_ctrl/phy/rate_ctrl/ra_wrapper_embedded.c` | 1 | `raWrapperConfigSet` |
| `common/mgmt/mgmt_entrytb.c` | 3 | `tr_entry_get`, `TRTableInsertMcastEntry`, `MgmtTableSetMcastEntry` |
| `common/security/cmm_sec.c` | 1 | `SecHWCipherSuitMapping` |
| `common/fsm/fsm_*.c` | 4 | `sync_fsm_ops_init`, `cntl_state_machine_init`, `auth_fsm_init`, `assoc_fsm_init` |
| `common/vendor.c` | 2 | `init_vie_ctrl`, `deinit_vie_ctrl` |
| `common/scan.c` | 1 | `wait_scan_stop` |
| `common/cmm_cfg.c` | 2 | `cfgmode_2_wmode`, `wmode_2_rfic` |
| `common/cmm_data.c` | 2 | `mt_detect_wmm_traffic`, `detect_wmm_traffic` |
| `common/wifi_sys_info.c` | 2 | `wifi_mlme_ops_register`, `wifi_sys_bss_query_mld` |
| `common/bss_mngr/bss_mngr_main.c` | 1 | `bss_mngr_mld_conn_act` |
| `protocol/ax/be_he.c` | 1 | `fill_bssinfo_he` |
| `protocol/ax/bcolor_ctrl.c` | 1 | `bcolor_release_entry` |
| `protocol/*/be_*.c` | ~20 | `wlan_config_get/set_*`, `wlan_operate_*` |
| `feature/ps/uapsd.c` | 1 | `uapsd_config_get` |
| `feature/map/map.c` | 1 | `MAP_Init` |
| `feature/wps/wsc.c` | 2 | `ApWscDefaultInit`, `StaWscDefaultInit` |
| OS 抽象/内核 | ~10 | `Ndis*`, `RTMP_*`, `os_move_mem`, `os_zero_mem`, `dev_addr_set` |

### 5.3 条件编译组合统计

| 宏名 | 出现次数 | 影响函数数 |
|---|---|---|
| `CONFIG_AP_SUPPORT` | 12 | 8 |
| `CONFIG_STA_SUPPORT` | 7 | 4 |
| `DOT11_EHT_BE` | 7 | 5 |
| `DOT11_HE_AX` | 5 | 3 |
| `UAPSD_SUPPORT` | 3 | 3 |
| `MCAST_RATE_SPECIFIC` | 3 | 2 |
| `BW_VENDOR10_CUSTOM_FEATURE` | 3 | 3 |
| `MAC_REPEATER_SUPPORT` | 3 | 2 |
| `WSC_INCLUDED` | 2 | 2 |
| `CONFIG_MAP_SUPPORT` | 2 | 2 |
| `VLAN_SUPPORT` | 2 | 2 |
| `DOT1X_SUPPORT` | 2 | 2 |
| `TXBF_SUPPORT` | 2 | 1 |
| `WDS_SUPPORT` | 1 | 1 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | 1 | 1 |
| `BCN_PROTECTION_SUPPORT` | 1 | 1 |
| 其余 12 个 | 1 次/个 | 1 |
| **总计** | **~28 个不同宏** | |

### 5.4 函数复杂度排序

| 函数名 | 行数 | 条件编译分支数 | 外部调用数 |
|---|---|---|---|
| `BssInfoArgumentLink` | ~200 | 12+ | 15+ |
| `wdev_ap_default_init` | ~96 | 12 | 10+ |
| `update_att_from_wdev` | ~108 | 5 | 20+ |
| `wdev_phy_default_init` | ~73 | 4 | 8 |
| `wdev_sta_default_init` | ~47 | 6 | 6 |
| `BssInfoArgumentUnLink` | ~10 | 1 | 2 |
| `wdev_init` | ~36 | 0 | 4 |
| `wdev_deinit` | ~15 | 0 | 4 |
| `wdev_do_conn_act` | ~35 | 1 | 6 |
| 其余函数 | <25 | 0-3 | 1-4 |

---

## 附注

1. **有源码定位方法**: 对每个外部符号搜索 `**/*.c` 文件，若仅有头文件声明而无 `.c` 实现，则标记为有源码。
2. **`HcGetWmmIdx()`** 是宏定义在 `hdev_ctrl.h:161`，直接返回 `wdev->WmmIdx`。
3. **`wlan_config_*` 函数族** 分散在 `protocol/` 各子目录 (`be_ht.c`, `be_vht.c`, `be_he.c`, `be_eht.c`, `be_phy.c`)，均为开源。
4. **`wlan_operate_*` 函数族** 同样在 `protocol/` 和 `common/mgmt/` 下开源。
5. **主有源码模块 `mtk_hwifi.ko`** 是独立内核模块，主驱动通过 `hw_ctrl/` 层函数间接调用它，调用点封装在 `hwifi_main.c`、`cmm_asic.c`、`hdev_ctrl.c` 内部。
