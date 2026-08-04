# 全链追溯报告：MTK WiFi7 Protocol Layer

> 读源码时间：2026-07-11  
> 文件版本：mgmt_vht.c (2185行), bss_ops.c (1928行), mgmt_he.c (2714行)  
> 追踪目标：调用链 → 有源码 / 条件编译全分支

---

## 目录

1. [文件 1: ac/mgmt_vht.c — VHT 管理](#1-acmgmt_vhtc--vht-管理)
2. [文件 2: ax/bss_ops.c — BSS 表操作](#2-axbss_ops--bss-表操作)
3. [文件 3: ax/mgmt_he.c — HE 管理](#3-axmgmt_hec--he-管理)
4. [汇总表：有源码调用](#4-汇总表有源码调用)
5. [汇总表：条件编译全分支](#5-汇总表条件编译全分支)

---

## 1. ac/mgmt_vht.c — VHT 管理

### 1.1 函数调用链

```
SetCommonVHT()                          [99]
  └─ RTMPSetVHT()                       [62]
       └─ hc_get_chip_cap()                    ← 有源码 (hdev_ctrl)
       └─ mt_WrapSetVHTETxBFCap()              ← 有源码 (MT_MAC wrap)

rtmp_set_vht()                          [81]
  └─ wlan_config_get_vht_bw()                  ← 配置抽象层

RTMPCheckVht()                          [127] (CONFIG_STA_SUPPORT)
  ├─ hc_get_chip_cap()
  ├─ entry_get()
  ├─ GetStaCfgByWdev()
  ├─ wlan_config_get_vht_sgi/stbc/ldpc()
  ├─ wlan_operate_get_rx/tx_stream()
  └─ mt_WrapSetVHTETxBFCap()                   ← 有源码

check_vht()                             [187] (CONFIG_STA_SUPPORT, new variant)
  └─ 同上链路 + setVHTETxBFCap()               ← 有源码(非MT_MAC分支)

trigger_vht_ndpa()                      [409] (VHT_TXBF_SUPPORT)
  ├─ MlmeAllocateMemory() / MlmeFreeMemory()   ← 有源码
  ├─ MiniportMMRequest()                       ← 有源码 (硬件MM请求)
  └─ SOFT_SOUNDING 分支 → MiniportMMRequest()

vht_mode_adjust()                       [628]
  ├─ wlan_operate_get_addht()
  ├─ HcGetBandByWdev()
  ├─ wlan_config_get_vht_sgi/stbc()
  └─ 大量BW/ShortGI/STBC协商逻辑

set_vht_cap()                           [828]
  ├─ hc_get_chip_cap()
  ├─ wlan_config_get_vht_ldpc/sgi/stbc()
  └─ wlan_config_get_vht_max_mpdu_len()

dot11_vht_mcs_to_internal_mcs()         [886]
  ├─ wlan_operate_get_tx/rx_stream()
  └─ 查表 VHT_HIGH_RATE_BW80/20/40/160_BW8080

build_vht_oper_ie()                     [1040]
  ├─ wlan_operate_get_cen_ch_2()
  ├─ wlan_config_get_ch_band()
  ├─ vht_cent_ch_freq() / vht_cent_ch_freq_40mhz()
  └─ bpcc_vhtop_info 锁保护

build_vht_cap_ie()                      [1168]
  ├─ hc_get_chip_cap()
  ├─ wlan_config_get_vht_bw/bw/ldpc/sgi/stbc()
  ├─ MCS_NSS_CAP(pAd)                         ← 宏->闭源
  ├─ wlan_operate_get_rx/tx_stream()
  ├─ mt_WrapSetVHTETxBFCap()                  ← 有源码
  └─ txbf_bfee_get_bfee_sts()                 ← 有源码 (TXBF)

build_vht_ies()                         [1493]
  ├─ wlan_operate_get_vht_bw()
  ├─ GetStaCfgByWdev()
  └─ build_vht_cap_ie() + build_vht_oper_ie()

vht40/80/160_channel_group()            [1656-1868]
  ├─ get_vht_ch_array_from_chCtrl()
  ├─ hc_get_channel_ctrl()
  ├─ GetCountryRegionFromCountryCode()
  ├─ IsValidChannel()
  └─ UNII4BandSupport()                       ← 有源码

build_vht_caps_info/ mcs_nss_set() / op_info() [2017-2148]
  ├─ wlan_config_get_vht_ldpc/sgi/stbc/bw()
  ├─ wlan_config_get_mcs_nss_caps()
  ├─ wlan_operate_get_cen_ch_1/2()
  ├─ set_ch_width_ext_nss_bw_caps()
  ├─ set_vht_bf_caps()
  └─ 新API接口 (v2接口)

update_peer_vht_caps()                  [598]
  ├─ set_vht_cap()
  └─ dot11_vht_mcs_to_internal_mcs()
```

### 1.2 关键有源码点

| 符号 | 所在行 | 类型 | 说明 |
|------|--------|------|------|
| `hc_get_chip_cap()` | 68,136,194,830,1178,1235 | `hdev_ctrl` 调用 | 芯片能力 HAL |
| `mt_WrapSetVHTETxBFCap()` | 73,176,209,1240 | `MT_MAC` wrap | TXBF 能力设置 |
| `setVHTETxBFCap()` | 211 | 非MT_MAC分支 | 替代上游实现 |
| `MlmeAllocateMemory()` | 417 | MLME | 管理帧内存分配 |
| `MlmeFreeMemory()` | 456 | MLME | 管理帧内存释放 |
| `MiniportMMRequest()` | 456,483 | 硬件 | 发送管理帧到硬件 |
| `MCS_NSS_CAP()` | 1268 | 宏 | 能力结构体指针 |
| `UNII4BandSupport()` | 1680,1775,1851 | 法规 | UNII-4 频段检测 |
| `txbf_bfee_get_bfee_sts()` | 1242 | TXBF | 波束赋形 STs |
| `hc_get_channel_ctrl()` | 1621,1807 | 信道控制 | 信道列表管理 |

### 1.3 条件编译全分支

| 条件宏 | 行号范围 | 功能 |
|--------|---------|------|
| `DOT11_VHT_AC` | 33-2185 (全文) | 整个文件的 gate |
| `VHT_TXBF_SUPPORT` | 66-77,172-180,206-214,408-488,1234-1251 | TXBF 支持 |
| `MT_MAC` | 72-74,176,209-210,1245-1248 | MTK MAC 路径 |
| `CONFIG_STA_SUPPORT` | 110-183,185-217 | STA 模式检查 VHT |
| `CONFIG_AP_SUPPORT` | 1050-1072 | AP 模式 DFS 信道 |
| `CFG_BIG_ENDIAN` | 1044-1046,1127-1132,1174-1177,1426-1436 | 大端字节序 swap |
| `G_BAND_256QAM` | 1476-1490,1505-1507,1527-1528 | 2.4G 256QAM |
| `BCN_PROTECTION_SUPPORT` | 1536-1540 | Beacon 保护 |
| `CONFIG_RA_PHY_RATE_SUPPORT` | 1393-1419 | EAP 速率覆盖 |
| `DFS_VENDOR10_CUSTOM_FEATURE` | 1754-1763 | DFS 地区定制 |
| `SOFT_SOUNDING` | 458-486 | 软件 Sounding |
| `ANTENNA_CONTROL_SUPPORT` | 1217-1222 | 天线控制 |

### 1.4 数据流

```
WiFi Stack → SetCommonVHT() → RTMPSetVHT() → hc_get_chip_cap() + mt_WrapSetVHTETxBFCap()
                                                   ↓
                                              [closing source boundary]

Build IEs → build_vht_ies() → build_vht_cap_ie()
                                ├─ hc_get_chip_cap() → chip capabilities
                                ├─ wlan_config_*() → config layer
                                └─ mt_WrapSetVHTETxBFCap() → TXBF setup
```

---

## 2. ax/bss_ops.c — BSS 表操作

### 2.1 函数调用链

```
BssAdjVHTCentCh()                      [62]
  └─ 调整 BSS central channel (VHT)

BssCipherParse()                        [85]
  ├─ wpa_rsne_sanity()                         ← 有源码 (RSNE解析)
  ├─ NdisEqualMemory() / RTMPEqualMemory()
  ├─ parse_rsn_ie() / parse_country_ie() / parse_md_ie()
  └─ 各种 SET_CIPHER/SET_AKM 宏

BssTableInit()                          [504]
  └─ BssEntryReset()

BssNumByChannel() / BssTableSearch() / BssSsidTableSearch()  [516-639]
  └─ 纯 BSS 表遍历算法

BssTableDeleteEntry()                   [642]
  └─ BssEntryCopy() + BssEntryReset()

BssEntrySet()                           [682]
  ├─ ie_list → BSS_ENTRY 映射(HT/VHT/HE/EHT)
  ├─ SET_HT_CAPS_EXIST / SET_VHT_CAPS_EXIST / SET_HE_CAPS_EXIST
  ├─ HAS_HE/EHT_CAPS_EXIST → cmm_ies 检查
  ├─ eht_store_basic_multi_link_info()         ← 有源码 (MLO)
  ├─ mld_parse_per_link_cap()                  ← 有源码 (MLO)
  └─ BssCipherParse()

CustomerBssEntrySet()                   [1086] (CUSTOMER_VENDOR_IE_SUPPORT)
  ├─ get_scan_tab_by_wdev()
  ├─ RtmpDrvMaxRateGet()                       ← 有源码
  └─ os_alloc_mem() / os_free_mem()             ← 有源码

BssTableSetEntry()                      [1317]
  ├─ BssTableSearch()
  ├─ BssEntrySet()
  ├─ CFG80211 路径
  └─ MAP_SUPPORT 路径

BssTableSsidSort()                      [1495] (CONFIG_STA_SUPPORT)
  ├─ BssTableInit()
  ├─ AKMMap/PairwiseCipher 匹配
  ├─ PMF/RSN 能力检查
  ├─ WMODE_HT_ONLY / N-only 过滤
  └─ BssTableSortByRssi()

BssTableSortByRssi()                    [1748]
  └─ 冒泡排序 RSSI

bss_table_maintenance()                 [1788] (CONFIG_STA_SUPPORT)
  ├─ BssEntryCopy()
  └─ BssEntryReset()

bss_coex_insert_effected_ch_list()      [1859]
  ├─ hc_radio_query_by_wdev()                  ← 有源码
  └─ hc_get_channel_ctrl()                     ← 有源码
```

### 2.2 关键有源码点

| 符号 | 所在行 | 类型 | 说明 |
|------|--------|------|------|
| `wpa_rsne_sanity()` | 230 | RSNE | WPA/RSN IE 合法性检查 |
| `eht_store_basic_multi_link_info()` | 896 | MLO | EHT MLO 信息存储 |
| `mld_parse_per_link_cap()` | 897 | MLO | MLD per-link 解析 |
| `get_scan_tab_by_wdev()` | 1103,1512 | Scan | 扫描表查询 |
| `GetStaCfgByWdev()` | 142,200,1498,1799 | STA | STA 配置查询 |
| `RtmpDrvMaxRateGet()` | 1259 | 速率 | 驱动最大速率计算 |
| `os_alloc_mem()` / `os_free_mem()` | 1474-1478,1563-1564 | 内存 | OS 内存分配 |
| `hc_radio_query_by_wdev()` | 1876 | 射频 | 射频操作信息 |
| `hc_get_channel_ctrl()` | 1878 | 信道 | 信道控制列表 |
| `PD_CEHCK_MLO_V1_ENABLE/DISABLE()` | 870,882,1076 | 平台 | MLO v1 检测 |
| `is_testmode_wdev()` | (引用) | 测试 | 测试模式检测 |

### 2.3 条件编译全分支

| 条件宏 | 行号范围 | 功能 |
|--------|---------|------|
| `IGMP_TVM_SUPPORT` | 43-45 | IGMP TVM OUI |
| `RT_CFG80211_SUPPORT` | 47-48,1388-1392,1402-1405 | CFG80211 支持 |
| `DOT11W_PMF_SUPPORT` | 383-397,1509-1600 | PMF 802.11w |
| `DOT11_SAE_SUPPORT` | 456-463 | SAE H2E/PK |
| `DOT11_N_SUPPORT` | 792-836,1635-1654,1687-1701,1865-1925 | HT 支持 |
| `DOT11_VHT_AC` | 804-825,1123-1127,1185-1249 | VHT 支持 |
| `DOT11_HE_AX` | 827-863,837-863 | HE 支持 |
| `DOT11_EHT_BE` | 865-908 | EHT 支持 |
| `CONFIG_AP_SUPPORT` | 1063-1066 | AP 模式 OCE |
| `CONFIG_STA_SUPPORT` | 935-1052,1332-1334,1494-1744,1787-1856 | STA 模式 |
| `CONFIG_MAP_SUPPORT` | 780-784,869-891,1075-1083,1358-1371 | MAP 协议 |
| `CONFIG_OWE_SUPPORT` | 1001-1015,1529-1538 | OWE 支持 |
| `CONFIG_6G_SUPPORT` | 853-862,1072-1074 | 6G 支持 |
| `DPP_R2_SUPPORT` | 786-790 | DPP R2 |
| `WSC_INCLUDED` | 931-934,960-965 | WSC |
| `CUSTOMER_VENDOR_IE_SUPPORT` | 1059-1061,1086-1292,1434-1446,1468-1490 | 客户厂商 IE |
| `OCE_SUPPORT` | 1062-1067 | OCE |
| `MAP_6E_SUPPORT` | 1068-1071 | MAP 6E |
| `MWDS` | 991-1000 | MWDS |
| `APCLI_SUPPORT` | 1327-1373,1385-1387 | AP Client |
| `DOT11R_FT_SUPPORT` / `DOT11K_RRM_SUPPORT` | 946-950,1041-1051 | FT/RRM |
| `EXT_BUILD_CHANNEL_LIST` | 942-945,1032-1040,1620-1631 | 国家码扩展 |
| `DOT11N_DRAFT3` | 1866-1924 | 11n D3 共存 |
| `WIFI_REGION32_HIDDEN_SSID_SUPPORT` | 1544-1546 | Region32 |
| `WSC_STA_SUPPORT` | 1506-1507,1609-1618,1676-1685,1713-1737 | WSC STA |

---

## 3. ax/mgmt_he.c — HE 管理

### 3.1 函数调用链

```
build_he_mac_cap()                     [24]   (static)
  ├─ wlan_config_get_ppdu_caps()
  ├─ wlan_config_get_asic_twt_caps()
  ├─ wlan_config_get_he_twt_support()
  ├─ wlan_config_get_eht_restricted_twt()
  ├─ wlan_operate_get_he_af()
  ├─ wlan_config_get_ul_mu_data_disable_rx()
  ├─ wlan_config_get_amsdu_en()
  └─ NdisMoveMemory()

build_he_phy_cap()                     [105]  (static)
  ├─ wlan_config_get_he_bw()
  ├─ wlan_config_get_phy_caps()
  ├─ wlan_config_get_he_ldpc/tx_stbc/rx_stbc()
  ├─ wlan_config_get_mu_dl_ofdma/ul_mimo()
  ├─ mt_wrap_get_he_bf_cap()                   ← 有源码 (BF能力)
  ├─ hc_get_chip_cap()
  └─ IS_PHY_CAPS 系列宏

he_mcs_map()                            [336]
  └─ MCS 掩码计算

build_he_mcs_nss()                     [392]  (static)
  ├─ wlan_config_get_mcs_nss_caps()
  ├─ wlan_config_get_he_bw()
  ├─ wlan_config_get_tx/rx_stream()
  ├─ wlan_config_get_fixed_mcs()
  └─ 含 CONFIG_RA_PHY_RATE_SUPPORT 分支

build_he_ppe()                          [517]  (static)
  ├─ hc_get_pe_ctrl()                          ← 有源码
  └─ build_ppet_info_field()

build_he_cap_ie()                       [552]
  ├─ wlan_config_get_phy_caps()
  ├─ build_he_mac_cap()
  ├─ build_he_phy_cap()
  ├─ build_he_mcs_nss()
  └─ build_he_ppe()

build_he_op_params()                    [581]  (static)
  ├─ wlan_config_get_ppdu_caps()
  ├─ wlan_config_get_he_vhtop_present()
  ├─ wlan_operate_get_he_txop_dur_rts_thld()
  ├─ wlan_config_get_phy_caps()
  ├─ wlan_config_get_er_su_rx_disable()
  └─ wlan_config_get_he6g_op_present()

build_he_bss_color_info()              [629]  (static)
  └─ wlan_operate_get_he_intra_bss_info()

build_he_6g_op_info()                 [683]  (static, CONFIG_6G_SUPPORT)
  ├─ wlan_config_get_he6g_op_present()
  ├─ wlan_operate_get_bw()
  ├─ wlan_operate_get_cen_ch_1()
  ├─ wlan_operate_get_unsolicit_tx_mode()
  ├─ wlan_config_get_eht_dscb_enable()
  ├─ wlan_operate_get_eht_cen_ch()
  ├─ wlan_config_get_eht_dis_subch_bitmap()
  ├─ wlan_config_set_he_pp_bw()               ← 有源码
  └─ is_afc_in_run_state()                    ← 有源码 (AFC)

build_he_op_ie()                        [793]  (static)
  ├─ build_he_op_params()
  ├─ build_he_bss_color_info()
  ├─ build_basic_he_mcs_nss()
  ├─ build_he_vht_op_info()
  ├─ build_max_colocated_bssid_ind()
  └─ build_he_6g_op_info()

build_btwt_ie()                         [825]  (static)
  ├─ NdisAcquireSpinLock() / NdisReleaseSpinLock()
  ├─ twt_get_current_tsf()                    ← 有源码 (TWT)
  └─ twt_update_btwt_twt()                   ← 有源码 (TWT)

build_mu_ac_param()                     [868]  (static)
  ├─ wlan_config_get_he_mu_edca()
  ├─ wlan_config_get_ht_edca()
  └─ MU EDCA AC 参数填充

build_he_mu_edca_ie()                   [910]
  └─ wlan_config_get_phy_caps()

add_beacon_he_ies()                     [1064]
  ├─ build_he_cap_ie()
  ├─ build_he_op_ie()
  ├─ build_btwt_ie()
  ├─ build_uora_param_set_ie()
  ├─ build_bss_color_change_announce_ie()
  ├─ build_spatial_reuse_param_set_ie()
  ├─ build_he_mu_edca_ie()
  └─ build_he_6g_cap_ie()

add_probe_rsp_he_ies() / add_assoc_rsp_he_ies() / add_reassoc_rsp_he_ies() [1097-1177]
  └─ 同上(子集)

add_probe_req_he_ies() / add_assoc_req_he_ies() / add_reassoc_req_he_ies() [1204-1250]
  └─ build_he_cap_ie() + build_he_6g_cap_ie()

--- 解析方向 ---

peer_he_mac_caps()                     [1255] (static)
  └─ MAC 能力位解析

peer_he_phy_caps()                     [1353] (static)
  └─ PHY 能力位解析 (含BF/STBC/Doppler/DCM/CQI)

peer_he_txrx_mcs_nss()                 [1487] (static)
  └─ BW80/160/8080 各流 MCS 解析

update_peer_he_caps()                   [1648]
  ├─ peer_he_mac_caps()
  ├─ peer_he_phy_caps()
  ├─ peer_he_txrx_mcs_nss()
  ├─ peer_he_ppe_threshold()
  └─ update_peer_he_6g_caps()

update_peer_he_operation()             [1667]
  ├─ peer_he_op_params()
  ├─ peer_bss_color_info()
  ├─ peer_he_basic_mcs_nss()
  └─ peer_he_6g_opinfo()

parse_he_caps()                         [1684] (static)
  ├─ NdisMoveMemory(cmm_ies->he_caps)
  └─ CFG_BIG_ENDIAN swap

parse_he_operation()                    [1754] (static)
  ├─ NdisMoveMemory(cmm_ies->he_ops)
  ├─ 条件分支: VHT_OPINFO_PRESENT / CO_HOSTED_BSS / 6G_OPINFO_PRESENT
  └─ ie_exists 标记

parse_he_beacon_probe_rsp_ies()         [1997]
  └─ 根据 EID_EXT 分发
     ├─ EID_EXT_HE_CAPS → parse_he_caps()
     ├─ EID_EXT_HE_OP → parse_he_operation()
     ├─ EID_EXT_HE_6G_CAPS → parse_he_6g_caps()
     ├─ EID_EXT_MU_EDCA_PARAM → parse_he_muedca_ies()
     └─ EID_EXT_SR_PARAM_SET → parse_he_sr_ies()

parse_he_assoc_rsp_ies() / parse_he_probe_req_ies() / parse_he_assoc_req_ies() [2041-2142]
  └─ 同上分发结构

he_mode_adjust()                        [2160]
  ├─ peer->cap.ch_bw.he_ch_width 带宽检测
  ├─ wlan_operate_get_he_bw()
  └─ min(PeerMaxBw, he_bw_2_rf_bw(...))

fill_starec_he()                        [2333]
  ├─ wlan_config_get_ppdu_caps()
  ├─ wlan_config_get_he_ldpc/tx_stbc/rx_stbc/dyn_smps()
  ├─ eaprawrapperentryset()                   ← 有源码 (RA)
  └─ MCS/PHY/MAC 能力填充

fill_bssinfo_he()                       [2433]
  ├─ wlan_config_get_ppdu_caps()
  └─ bss_color_init()

get_own_he_ie()                         [2484]
  ├─ build_he_mac_cap()
  ├─ build_he_phy_cap()
  ├─ build_he_mcs_nss()
  ├─ build_he_op_params()
  └─ build_basic_he_mcs_nss()

he_cent_ch_freq()                       [2674]
  ├─ get_he_ch_array()
  └─ 查表搜索 HE 中心频率
```

### 3.2 关键有源码点

| 符号 | 所在行 | 类型 | 说明 |
|------|--------|------|------|
| `mt_wrap_get_he_bf_cap()` | 270 | `MT_MAC` wrap | HE 波束赋形能力 |
| `hc_get_pe_ctrl()` | 520 | PPE | PPE 阈值控制 |
| `hc_get_chip_cap()` | (引用) | 芯片 | 芯片能力 |
| `twt_get_current_tsf()` | 848 | TWT | TWT 当前 TSF |
| `twt_update_btwt_twt()` | 858 | TWT | BTWT 更新 |
| `wlan_config_set_he_pp_bw()` | 779 | 配置 | HE PP BW 设置 |
| `set_bss_color_info()` | 1557,2471 | BSS Color | BSS 颜色设置 |
| `bss_color_collision_detect()` | 2473,2479 | BSS Color | 颜色碰撞检测 |
| `bss_color_init()` | 2441 | BSS Color | 颜色初始化 |
| `is_afc_in_run_state()` | 714,722 | AFC | AFC 运行状态 |
| `eaprawrapperentryset()` | 2403 | RA | EAP 速率 wrapper |
| `os_alloc_mem()` / `os_free_mem()` | 470 | 内存 | HE PPE 内存 |

### 3.3 条件编译全分支

| 条件宏 | 行号范围 | 功能 |
|--------|---------|------|
| `WIFI_TWT_SUPPORT` | 33-75 | TWT 完整支持 |
| `CONFIG_AP_SUPPORT` | 35-57 | AP TWT/Flex |
| `CONFIG_STA_SUPPORT` | 115-117,123-136,148-153,158-165,202-214,222-235,245-262 | STA 全路径 |
| `DOT11_EHT_BE` | 50-52,693-695,738-783 | EHT 受限 TWT/DSCB |
| `CONFIG_6G_SUPPORT` | 682-791,813-816,1025-1059,1088-1090,1121-1123,1149-1151,1170-1172,1212-1214,1228-1230,1244-1246 | 6G 支持 |
| `CONFIG_6G_AFC_SUPPORT` | 714-728 | AFC 6G 自动频率 |
| `HE_TXBF_SUPPORT` | 265-321 | HE TXBF |
| `CONFIG_RA_PHY_RATE_SUPPORT` | 374-390,415-428,2402-2404 | EAP 速率 |
| `CFG_BIG_ENDIAN` | 654-656,1695-1708,1716-1721,1729-1734,1765-1770 | 大端字节序 |
| `DOT11_HE_AX` | 2524-2538 | HE AF 决策 |
| `WIFI_UNIFIED_COMMAND` | 2311-2317 | 统一命令特性 |

### 3.4 数据流

```
发送方向 (Build IEs):
  add_beacon_he_ies() → build_he_cap_ie() → build_he_mac_cap()
  │                                         → build_he_phy_cap() → mt_wrap_get_he_bf_cap()
  │                                         → build_he_mcs_nss()
  │                                         → build_he_ppe() → hc_get_pe_ctrl()
  ├─ build_he_op_ie() → build_he_op_params()
  │                     → build_he_6g_op_info() → is_afc_in_run_state()
  ├─ build_btwt_ie() → twt_get_current_tsf() / twt_update_btwt_twt()
  └─ ... (UORA/SR/MU EDCA)

接收方向 (Parse IEs):
  parse_he_beacon_probe_rsp_ies()
    → parse_he_caps() → peer_he_mac_caps() / peer_he_phy_caps() / peer_he_txrx_mcs_nss()
    → parse_he_operation() → peer_he_op_params() / peer_bss_color_info()
    → update_peer_he_caps() + update_peer_he_operation()

模式决策:
  he_mode_adjust() → wlan_operate_get_he_bw()
  fill_starec_he() → eaprawrapperentryset()
  fill_bssinfo_he() → bss_color_init()
```

---

## 4. 汇总表：有源码调用

| 闭源符号 | 出现文件 | 所属模块 | 说明 |
|----------|---------|---------|------|
| `hc_get_chip_cap()` | vht.c (x6), he.c | hdev_ctrl | 芯片能力查询，最频繁的闭源入口 |
| `hc_get_channel_ctrl()` | vht.c, bss_ops.c | hdev_ctrl | 信道控制列表 |
| `hc_get_pe_ctrl()` | he.c | PPE | PPE 阈值控制块 |
| `hc_radio_query_by_wdev()` | bss_ops.c | 射频 | 射频操作信息查询 |
| `HcGetBandByWdev()` | vht.c | band | 频段查询 |
| `mt_WrapSetVHTETxBFCap()` | vht.c (x4) | MT_MAC wrap | VHT TXBF 能力由闭源 wrap |
| `mt_wrap_get_he_bf_cap()` | he.c | MT_MAC wrap | HE TXBF 能力由闭源 wrap |
| `MiniportMMRequest()` | vht.c, he.c | 硬件 MM | 发送管理帧(NDPA/QoS Null) |
| `MlmeAllocateMemory()` / `MlmeFreeMemory()` | vht.c, he.c | MLME | 管理帧内存 |
| `wpa_rsne_sanity()` | bss_ops.c | 安全 | RSNE 合法性 |
| `eht_store_basic_multi_link_info()` | bss_ops.c | MLO | EHT MLO 多链路 |
| `mld_parse_per_link_cap()` | bss_ops.c | MLO | MLD per-link |
| `PD_CEHCK_MLO_V1_ENABLE()` / `DISABLE()` | bss_ops.c | 平台 | MLO 版本检测 |
| `twt_get_current_tsf()` / `twt_update_btwt_twt()` | he.c | TWT | TWT 时间同步 |
| `wlan_config_set_he_pp_bw()` | he.c | 6G | HE PP BW 设置 |
| `set_bss_color_info()` / `bss_color_collision_detect()` / `bss_color_init()` | he.c | BSS Color | BSS 颜色管理 |
| `is_afc_in_run_state()` | he.c | AFC | 6G AFC 状态 |
| `eaprawrapperentryset()` | he.c | RA | 速率自适应 wrapper |
| `RtmpDrvMaxRateGet()` | bss_ops.c | 速率 | 最大速率计算 |
| `UNII4BandSupport()` | vht.c | 法规 | UNII-4 频段 |
| `txbf_bfee_get_bfee_sts()` | vht.c | TXBF | BFEE STS 获取 |
| `MCS_NSS_CAP()` | vht.c | 宏 | MCS/NSS 能力指针 |
| `os_alloc_mem()` / `os_free_mem()` / `os_move_mem()` | bss_ops.c, he.c | OS | 内存分配系列 |
| `get_scan_tab_by_wdev()` | bss_ops.c | Scan | 扫描表 |
| `GetStaCfgByWdev()` | vht.c, bss_ops.c | STA | STA 配置 |

**有源码类型分布：**

| 类型 | 数量 | 说明 |
|------|------|------|
| `hdev_ctrl` (hdev-*) | 4 | 硬件设备控制抽象 |
| `MT_MAC` wrap (mt_Wrap*) | 2 | MTK MAC 闭源 wrap |
| MLME 内存 | 2 | 管理帧内存管理 |
| 硬件 MM 请求 | 1 | 管理帧下发 |
| 安全解析 | 1 | WPA/RSNE |
| MLO/EHT 多链路 | 3 | 802.11be 特性 |
| TWT | 2 | 802.11ax TWT |
| AFC | 1 | 6G 自动频率控制 |
| BSS Color | 3 | BSS 颜色管理 |
| 速率自适应 | 2 | Rate Adaptation |
| 法规检测 | 1 | UNII-4 |
| 内存分配 | 3 | OS 通用 |
| 配置/扫描/STA | 3 | WiFi dev 管理层 |

---

## 5. 汇总表：条件编译全分支

### 5.1 特性门控

| 条件宏 | 出现文件 | 出现频次 | 说明 |
|--------|---------|---------|------|
| `DOT11_VHT_AC` | vht.c, bss_ops.c | 3+ | VHT 主 gate |
| `DOT11_HE_AX` | bss_ops.c, he.c | 3+ | HE 主 gate |
| `DOT11_EHT_BE` | he.c, bss_ops.c | 5+ | EHT 802.11be 门控 |
| `DOT11_N_SUPPORT` | bss_ops.c | 3+ | HT 门控 |
| `DOT11W_PMF_SUPPORT` | bss_ops.c | 2+ | 802.11w PMF |
| `DOT11_SAE_SUPPORT` | bss_ops.c | 1 | SAE H2E/PK |
| `DOT11R_FT_SUPPORT` | bss_ops.c | 2 | 快速漫游 |
| `DOT11K_RRM_SUPPORT` | bss_ops.c | 2 | 射频资源管理 |

### 5.2 模式门控

| 条件宏 | 出现文件 | 出现频次 | 说明 |
|--------|---------|---------|------|
| `CONFIG_STA_SUPPORT` | 全部三文件 | 20+ | STA 模式 |
| `CONFIG_AP_SUPPORT` | vht.c, bss_ops.c, he.c | 5+ | AP 模式 |
| `CONFIG_6G_SUPPORT` | bss_ops.c, he.c | 10+ | 6GHz 支持 |
| `CONFIG_6G_AFC_SUPPORT` | he.c | 2 | 6G AFC |
| `CONFIG_RA_PHY_RATE_SUPPORT` | vht.c, he.c | 3 | EAP 速率 |

### 5.3 特性门控

| 条件宏 | 出现文件 | 说明 |
|--------|---------|------|
| `VHT_TXBF_SUPPORT` | vht.c | VHT 波束赋形 |
| `HE_TXBF_SUPPORT` | he.c | HE 波束赋形 |
| `MT_MAC` | vht.c | MTK MAC 特殊路径 |
| `WIFI_TWT_SUPPORT` | he.c | TWT (含 iTWT/bTWT) |
| `CONFIG_MAP_SUPPORT` | bss_ops.c | MAP 协议 |
| `OCE_SUPPORT` | bss_ops.c | Wi-Fi OCE |
| `DPP_R2_SUPPORT` | bss_ops.c | DPP R2 |
| `WSC_INCLUDED` | bss_ops.c | WSC |
| `CUSTOMER_VENDOR_IE_SUPPORT` | bss_ops.c | 客户厂商 IE |
| `APCLI_SUPPORT` | bss_ops.c | AP Client |
| `MWDS` | bss_ops.c | Mesh WDS |
| `IGMP_TVM_SUPPORT` | bss_ops.c | IGMP TVM |
| `G_BAND_256QAM` | vht.c | 2.4G 256QAM |
| `BCN_PROTECTION_SUPPORT` | vht.c | Beacon 保护 |
| `SOFT_SOUNDING` | vht.c | 软件 Sounding |
| `ANTENNA_CONTROL_SUPPORT` | vht.c | 天线控制 |
| `DFS_VENDOR10_CUSTOM_FEATURE` | vht.c | DFS 定制 |
| `WIFI_UNIFIED_COMMAND` | he.c | 统一命令模式 |

### 5.4 平台/架构门控

| 条件宏 | 出现文件 | 说明 |
|------|---------|------|
| `CFG_BIG_ENDIAN` | vht.c, he.c, bss_ops.c | 大端 (交换字节序) |
| `RT_CFG80211_SUPPORT` | bss_ops.c | CFG80211 |
| `EXT_BUILD_CHANNEL_LIST` | bss_ops.c | 国家码扩展 |
| `WIFI_REGION32_HIDDEN_SSID_SUPPORT` | bss_ops.c | Region32 |
| `DOT11N_DRAFT3` | bss_ops.c | 11n D3 |

---

## 6. 架构总结

### 分层视图

```
  Mgmt Frame IEs (open source)
  ├── ac/mgmt_vht.c    — VHT (802.11ac) IE build/parse
  ├── ax/bss_ops.c     — BSS table (扫描结果管理)
  └── ax/mgmt_he.c     — HE (802.11ax) IE build/parse
       │
       │ calls vvv
       ▼
  wlan_config_*() / wlan_operate_*()   ← 配置抽象层 (开源接口)
       │
       │ calls vvv
       ▼
  hc_*() / mt_Wrap*() / hdev_ctrl     ← 闭源 HAL 边界
       │
       │ calls vvv
       ▼
  MTK 有源码固件/驱动层 (binary-only)
```

### 调用链穿透模式

1. **构建方向 (Build/Tx)**  
   `add_*_ies()` → `build_*_cap_ie()` → `build_*_mac/phy/mcs/ppe()` → `hc_*()` / `mt_Wrap*()` (有源码)

2. **解析方向 (Parse/Rx)**  
   `parse_*_ies()` → `parse_*_caps()` / `parse_*_operation()` → `peer_*_*()` → `update_peer_*()` → 写到 `peer->cap`

3. **模式决策**  
   `*_mode_adjust()` → BW/SGI/STBC 协商 → `wlan_operate_*()` 持久化

### 闭源穿透深度

- **最浅**: `bss_ops.c` — 主要为 BSS 表算法，有源码调用集中在 `os_alloc_mem()`、`get_scan_tab_by_wdev()`、`hc_get_channel_ctrl()`
- **中等**: `mgmt_vht.c` — 需要 `hc_get_chip_cap()`、`mt_WrapSetVHTETxBFCap()`、`MiniportMMRequest()`
- **最深**: `mgmt_he.c` — 涉及 TWT、BF、PPE、AFC、BSS Color、RA 等多个闭源子系统

### 条件编译层级

```
整个文件 gate:  DOT11_VHT_AC → vht.c
                DOT11_HE_AX   → he.c (隐式)
STA/AP 模式:    CONFIG_STA_SUPPORT / CONFIG_AP_SUPPORT
频段扩展:       CONFIG_6G_SUPPORT
性能特性:       *_TXBF_SUPPORT, WIFI_TWT_SUPPORT, CONFIG_RA_PHY_RATE_SUPPORT
协议扩展:       DOT11_EHT_BE, CONFIG_MAP_SUPPORT, DPP_R2_SUPPORT
平台适配:       CFG_BIG_ENDIAN, RT_CFG80211_SUPPORT
```

> 注: 所有关于 `hdev_ctrl`、`hdev` 的操作 (`hc_*`、`mt_Wrap*`、`HcGetBandByWdev`) 直接穿透到 MTK 闭源库。配置层 (`wlan_config_*` / `wlan_operate_*`) 虽为开源接口，但最终实现可能链接到闭源符号。
