# 全链追溯报告：`cmm_info_element.c` + `capi.c`

> 追溯日期：2026-07-11  
> SDK 分支：MediaTek mt_wifi7 (GPL) → mt_hwifi (闭源 HAL)  
> 文件路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/`  
> 总行数：1790 (cmm_info_element.c) + 2567 (capi.c) = 4357 行

---

## 目录

1. [架构总览](#1-架构总览)
2. [cmm_info_element.c 全链追溯](#2-cmm_info_elementc-全链追溯)
   - 2.1 文件概览
   - 2.2 函数清单
   - 2.3 条件编译分支
   - 2.4 调用链 → 有源码
3. [capi.c 全链追溯](#3-capic-全链追溯)
   - 3.1 文件概览
   - 3.2 函数清单
   - 3.3 CAPI 命令表体系
   - 3.4 条件编译分支
   - 3.5 调用链 → 有源码
4. [有源码汇总表](#4-有源码汇总表)
5. [条件编译分支汇总表](#5-条件编译分支汇总表)

---

## 1. 架构总览

```
┌─────────────────────────────────────────────────────────────┐
│  用户空间 iwpriv / nl80211                                   │
└──────────────────────┬──────────────────────────────────────┘
                       │ ioctl
┌──────────────────────▼──────────────────────────────────────┐
│  mt_wifi7.ko (GPL-2.0)                                      │
│  ┌───────────────────────────────────────────────────────────┤
│  │ cmm_info_element.c    — IE 构建/解析引擎                  │
│  │ capi.c                — CAPI 命令调度框架                 │
│  │ ... (common/, ap/, sta/, feature/, hw_ctrl/)              │
│  └──────────────────────┬────────────────────────────────────┤
│                         │ 函数调用跨越                         │
│  ┌──────────────────────▼────────────────────────────────────┐
│  │ 有源码 (mt_hwifi HAL) — wlan_config_* / set_muru_* /    │
│  │ snd_ra_fw_cmd / AsicSetWmmParam / UpdateBeaconHandler ... │
│  └───────────────────────────────────────────────────────────┘
└─────────────────────────────────────────────────────────────┘
┌─────────────────────────────────────────────────────────────┐
│  mt_hwifi.ko (闭源 — Hardware Abstraction Layer)             │
│  路径: package/mtk/drivers/mt_hwifi/                         │
│  - wlan_config_*  系列: WiFi 配置读写 (固件/寄存器)           │
│  - set_muru_*     系列: Falcon MU-MIMO/MU-OFDMA 控制         │
│  - snd_ra_fw_cmd:  发送 Rate-Adaptation 命令到固件            │
│  - AsicSetWmmParam: ASIC WMM 参数设置                        │
│  - UpdateBeaconHandler: Beacon 更新触发                      │
│  - MiniportMMRequest: 管理帧发送                              │
│  - MacTableLookup/entry_get: MAC 表查找                      │
│  - in_band/out_band_discovery_*: 6G 发现机制                  │
└─────────────────────────────────────────────────────────────┘
```

**关键依赖关系**：
- `kmod-mt_wifi7` → 依赖 `kmod-mt_hwifi` → 依赖 `kmod-mt_wifi_cmn`
- `mt_hwifi.ko` 是 HAL，`mt_wifi7.ko` 是 MLME/MAC 协议栈

---

## 2. `cmm_info_element.c` 全链追溯

### 2.1 文件概览

| 项目 | 值 |
|------|-----|
| 路径 | `common/cmm_info_element.c` |
| 行数 | 1790 |
| 用途 | 802.11 IE (Information Element) 构建、解析、过滤引擎 |
| 包含头 | `rt_config.h`, `mgmt/be_internal.h` |

### 2.2 函数清单 (共 44 个函数)

#### 2.2.1 IE 过滤引擎 (行 31-355)
| 函数 | 行号 | 作用域 | 功能 |
|------|------|--------|------|
| `ie_filter_init` | 31 | global | 初始化 AP IE 过滤器 |
| `ie_filter_get_rule_by_eid` | 40 | static | 按 EID 查找过滤规则 |
| `ie_filter_show` | 59 | static | 打印当前过滤规则 |
| `ie_filter_update_rule` | 91 | static | 更新/设置过滤规则 |
| `ie_filter_add_rule` | 121 | static | 添加规则到链表 |
| `ie_filter_sanity` | 162 | static | 规则参数合法性检查 |
| `ie_filter_del_rule` | 179 | static | 删除规则 |
| `ie_filter_oper_proc` | 209 | global | iwpriv 入口：设置 filter_mode |
| `ie_filter_rule_proc` | 242 | global | iwpriv 入口：增删改过滤规则 |
| `makeup_ie` | 315 | global | 按规则生成/修改 IE 内容 |

#### 2.2.2 速率 IE (行 357-402)
| 函数 | 行号 | 作用域 | 功能 |
|------|------|--------|------|
| `SupportRate` | 357 | global | 构建支持速率列表 (SuppRates + ExtSuppRates) |

#### 2.2.3 信道切换 IE (行 404-745)
| 函数 | 行号 | 作用域 | 功能 |
|------|------|--------|------|
| `build_ext_channel_switch_ie` | 405 | global (`DOT11_N_SUPPORT`) | 构建扩展信道切换通知 IE |
| `build_max_channel_switch_time_ie` | 445 | global | 构建最大信道切换时间 IE |
| `build_wide_bandwidth_ie` | 457 | global | 构建宽带宽信道切换 IE |
| `MakeCSAIe` | 500 | global | CSA IE 主入口（信道切换通知） |
| `build_channel_switch_relatd_ie` | 534 | global | 构建所有 CSA 相关 IE 的集合 |

#### 2.2.4 WSC/WPS IE (行 747-940)
| 函数 | 行号 | 作用域 | 功能 |
|------|------|--------|------|
| `build_wsc_probe_req_ie` | 747 | static | 构建 WSC Probe Request IE |
| `build_wsc_probe_rsp_ie` | 842 | static | 构建 WSC Probe Response IE |
| `build_wsc_assoc_req_ie` | 901 | static | 构建 WSC Association Request IE |
| `build_wsc_ie` | 928 | global | WSC IE 分发入口 |

#### 2.2.5 RSN/安全 IE (行 943-1050)
| 函数 | 行号 | 作用域 | 功能 |
|------|------|--------|------|
| `build_rsn_ie` | 943 | global | 构建 RSN/WPA IE (AP/STA/ADHOC) |
| `build_rsn_override_ie` | 1011 | global (`CFG_RSNO_SUPPORT`) | 构建 RSN 覆盖 IE (RSNE/RSNXE) |

#### 2.2.6 扩展能力 IE (行 1052-1413)
| 函数 | 行号 | 作用域 | 功能 |
|------|------|--------|------|
| `build_extra_probe_req_ie` | 1052 | static | 构建额外 Probe Request IE |
| `build_extra_ie` | 1082 | global | 额外 IE 分发入口 |
| `build_ap_extended_cap_ie` | 1094 | global (`CONFIG_AP_SUPPORT`) | AP 端扩展能力 IE |
| `build_sta_extended_cap_ie` | 1287 | global (`CONFIG_STA_SUPPORT`) | STA 端扩展能力 IE |
| `build_extended_cap_ie` | 1392 | global | 扩展能力 IE 分发入口 |

#### 2.2.7 WMM IE (行 1415-1505)
| 函数 | 行号 | 作用域 | 功能 |
|------|------|--------|------|
| `build_ap_wmm_cap_ie` | 1416 | static (`CONFIG_AP_SUPPORT`) | AP WMM 参数 IE |
| `build_sta_wmm_cap_ie` | 1449 | static (`CONFIG_STA_SUPPORT`) | STA WMM 能力 IE |
| `build_wmm_cap_ie` | 1479 | global | WMM IE 分发入口 |

#### 2.2.8 其他 IE (行 1507-1618)
| 函数 | 行号 | 作用域 | 功能 |
|------|------|--------|------|
| `build_supp_op_class_ie` | 1509 | global (`MBO_SUPPORT`) | 支持操作分类 IE |
| `build_support_rate_ie` | 1534 | global | 支持速率 IE (SuppRates) |
| `build_support_ext_rate_ie` | 1565 | global | 扩展支持速率 IE (ExtSuppRates) |
| `build_bss_max_idle_ie` | 1596 | global | BSS Max Idle Period IE |

#### 2.2.9 IE 解析器 (行 1620-1790)
22 个 `parse_*_ie` 函数，每个对应一个 IE 类型的合法性校验：

| 函数 | 行号 | 校验条件 |
|------|------|----------|
| `parse_ssid_ie` | 1620 | Len <= MAX_LEN_OF_SSID |
| `parse_ds_parm_ie` | 1625 | Len == 1 |
| `parse_cf_parm_ie` | 1630 | Len == 6 |
| `parse_ibss_parm_ie` | 1635 | Len == 2 |
| `parse_qbss_load_ie` | 1640 | Len == 5 |
| `parse_tpc_report_ie` | 1645 | Len == 2 |
| `parse_ch_switch_announcement_ie` | 1650 | Len == 3 |
| `parse_ext_ch_switch_announcement_ie` | 1655 | Len == 4 |
| `parse_measurement_ie` | 1660 | Len >= 3 && Len < 255 |
| `parse_erp_ie` | 1665 | Len == 1 |
| `parse_overlapbss_scan_parm_ie` | 1670 | Len == 14 |
| `parse_rm_enable_cap_ie` | 1675 | Len == 5 |
| `parse_wapi_ie` | 1680 | Len == 4 |
| `parse_ht_info_ie` | 1685 | Len == SIZE_ADD_HT_INFO_IE |
| `parse_sec_ch_offset_ie` | 1690 | Len == 1 |
| `parse_ft_timeout_ie` | 1695 | Len == 5 |
| `parse_ft_ie` | 1700 | Len >= 82 |
| `parse_md_ie` | 1705 | Len == 3 |
| `parse_country_ie` | 1710 | Len >= 3 |
| `parse_rsn_ie` | 1715 | Len >= MIN_LEN_OF_RSNIE |
| `parse_qos_cap_ie` | 1720 | Len == 1 |
| `parse_ht_cap_ie` | 1725 | Len >= SIZE_HT_CAP_IE |
| `parse_support_rate_ie` | 1730 | Len <= MAX_LEN_OF_SUPPORTED_RATES && > 0 |
| `parse_support_ext_rate_ie` | 1762 | 同上 + 滤除 membership selector |

### 2.3 条件编译分支

| #ifdef 符号 | 行范围 | 功能域 |
|------------|--------|--------|
| `DOT11_N_SUPPORT` | 404-443, 604-741 | HT 信道切换 IE (Extended CSA) |
| `ZERO_PKT_LOSS_SUPPORT` | 413-438, 546-671 | 零丢包 CSA |
| `DOT11_EHT_BE` | 432-435, 518-520, 549-551, 590-593, 704-722 | EHT CSA + BW Indication |
| `DOT11_VHT_AC` | 673-728, 1166-1172, 1312-1318 | VHT 信道切换 Wrapper |
| `WSC_INCLUDED` | 750-838, 844-898, 904-940 | WSC IE 构建 |
| `CONFIG_MAP_SUPPORT` | 752-762 | MAP 协议下禁用 WSC |
| `APCLI_SUPPORT` | 765-778 | APCLI WSC |
| `WSC_V2_SUPPORT` | 773-777 | WSC V2 |
| `CON_WPS` | 779-796 | 并发 WPS |
| `CONFIG_STA_SUPPORT` | 797-821, 988-1004, 1056-1079, 1286-1390, 1448-1477, 1488-1495 | STA 模式 IE |
| `WSC_STA_SUPPORT` | 802-820, 884-895, 904-926 | STA WSC |
| `DISABLE_HOSTAPD_PROBE_RESP` | 848-879 | 主机代管 Probe Response |
| `DOT1X_SUPPORT` | 854 | 802.1X 检测 |
| `CONFIG_AP_SUPPORT` | 952-987, 1092-1285, 1415-1446, 1498-1501 | AP 模式 IE |
| `CONFIG_HOTSPOT_R2` | 959-971, 1130-1138 | HotSpot 2.0 R2 |
| `CFG_RSNO_SUPPORT` | 1010-1050 | RSN 覆盖 IE |
| `RT_CFG80211_SUPPORT` | 1057-1070 | cfg80211 额外 IE |
| `APCLI_CFG80211_SUPPORT` | 1063-1068 | APCLI cfg80211 |
| `BCN_EXTCAP_VAR_LEN` | 1100-1104 | 可变长扩展能力 IE |
| `DOT11N_DRAFT3` | 1111-1119, 1290-1307 | 802.11n D3.0 BSS 共存 |
| `CONFIG_DOT11V_WNM` | 1121-1139 | WNM |
| `CONFIG_PROXY_ARP` | 1121-1125 | Proxy ARP |
| `QOS_R1` | 1141-1149 | QoS R1 |
| `QOS_R2` | 1145-1148 | QoS R2 |
| `WAPP_SUPPORT` | 1151-1156 | WAPP |
| `CONFIG_DOT11U_INTERWORKING` | 1153-1156 | 802.11u |
| `DOT11V_WNM_SUPPORT` | 1157-1165 | WNM DMS |
| `FTM_SUPPORT` | 1173-1188 | Fine Timing Measurement |
| `OCE_FILS_SUPPORT` | 1190-1193 | FILS |
| `DOT11V_MBSSID_SUPPORT` | 1196-1206 | MBSSID |
| `DOT11_HE_AX` | 1209-1223, 1327-1344 | HE (WiFi 6) 扩展能力 |
| `WIFI_TWT_SUPPORT` | 1211-1221, 1332-1342 | TWT |
| `DOT11_SAE_SUPPORT` | 1225-1244, 1346-1360, 1549-1579 | SAE |
| `BCN_PROTECTION_SUPPORT` | 1246-1255 | Beacon Protection |
| `CFG_BIG_ENDIAN` | 1257-1259 | 大端序 |
| `MBO_SUPPORT` | 1308-1311, 1508-1531 | MBO |
| `UAPSD_SUPPORT` | 1427-1428 | U-APSD |
| `BAND_STEERING` | (via rt_config.h) | 频段引导 |

### 2.4 调用链 → 有源码

```
cmm_info_element.c
  │
  ├── [open] OS_* / Ndis* / os_* 系列
  │     ├── os_alloc_mem / os_free_mem / os_move_mem / os_zero_mem
  │     │     → OS 抽象层 (open, 在 rt_os_util.h 等头文件中)
  │     ├── os_str_tol
  │     │     → OS 工具 (open)
  │     ├── NdisMoveMemory / NdisCopyMemory / NdisZeroMemory
  │     │     → NDIS 抽象 (open)
  │     ├── OS_NdisAllocateSpinLock / OS_SEM_LOCK / OS_SEM_UNLOCK
  │     │     → OS 同步原语 (open)
  │     └── OS_TRACE
  │           → OS trace (open)
  │
  ├── [open] 本地静态函数 (same file)
  │     └── ie_filter_* / build_* / parse_* 系列
  │
  ├── [open→open] 宏/内联
  │     ├── MakeOutgoingFrame → frame 构建宏 (open)
  │     ├── MAKE_IE_TO_BUF → IE 追加宏 (open)
  │     ├── initList / insertTailList / delEntryList → 链表操作 (open)
  │     ├── IF_DEV_CONFIG_OPMODE_ON_AP / IF_DEV_CONFIG_OPMODE_ON_STA
  │     ├── WMODE_CAP_AC / WMODE_CAP_AX / WMODE_CAP_BE / WMODE_CAP_N
  │     ├── IS_AKM_* / IS_CIPHER_*
  │     ├── AtoH / sscanf
  │     └── IS_MAP_TURNKEY_ENABLE → MAP 宏 (open)
  │
  ├── [open→open] 同模块调用 (mt_wifi7 common/)
  │     ├── GetStaCfgByWdev → sta_cfg (open)
  │     ├── GetAssociatedAPByWdev → sta 模式 (open)
  │     ├── IF_COMBO_HAVE_AP_STA → combo 检测 (open)
  │     ├── EXT_CAP_MIN_SAFE_LENGTH → 常量 (open)
  │     └── wlan_operate_get_ht_bw / wlan_operate_get_ext_cha → common (open)
  │
  └── ★ 有源码 (→ mt_hwifi.ko) ★
        ├── wlan_config_get_eht_csa_dscb_enable(wdev)          [L:434,519,562]
        ├── wlan_config_get_eht_csa_dis_subch_bitmap(wdev)      [L:707]
        ├── wlan_config_get_ch_band(wdev)                       [L:1115,1304]
        ├── wlan_config_get_asic_twt_caps(wdev)                 [L:1213,1217,1334,1338]
        ├── wlan_config_get_he_twt_support(wdev)                [L:1214,1218,1335,1339]
        ├── wlan_config_get_ht_edca(wdev)                       [L:1422]
        ├── get_regulatory_class_for_newCh(pAd,...)             [L:439]
        ├── get_regulatory_class(pAd,...)                       [L:1516]
        ├── get_operating_class_list(pAd,...)                   [L:1518]
        ├── build_txpwr_envelope(pAd, wdev, &tpe_ie)            [L:696]
        │     → TX Power Envelope IE (HAL 构建)
        ├── build_bw_indication_ie(pAd, wdev, &bw_ind_ie, bw)   [L:710]
        │     → 带宽指示 IE (HAL 构建)
        ├── WscBuildProbeReqIE()                                [L:830]
        │     → WSC ProbeReq (WPS 库, 可能在闭源中)
        └── WscBuildAssocReqIE()                                [L:916]
              → WSC AssocReq (WPS 库, 可能在闭源中)
```

---

## 3. `capi.c` 全链追溯

### 3.1 文件概览

| 项目 | 值 |
|------|-----|
| 路径 | `common/capi.c` |
| 行数 | 2567 |
| 用途 | CAPI (Command API) 调度框架 — 将 iwpriv 字符串命令映射到具体处理函数 |
| 包含头 | `rt_config.h` |

### 3.2 函数清单 (共 88+ 个函数)

#### 3.2.1 命令调度表 (行 93-189)

| 命令表 | 条目数 | 行范围 | 用途 |
|--------|--------|--------|------|
| `ap_set_wireless_capi[]` | 12 项 | 93-104 | AP 无线参数 (MCS/OFDMA/PPDU/MU-MIMO) |
| `ap_set_rfeature_capi[]` | ~56 项 | 106-182 | AP RF 特性 (ACK/PPDU/Trigger/LTF/GI/EDCA...) |
| `dev_send_frame_capi[]` | 4 项 | 184-189 | 设备发送帧 (SMPDU/Deauth/QoS Null) |

#### 3.2.2 调度入口函数 (行 191-257)

| 函数 | 行号 | 说明 |
|------|------|------|
| `dev_send_frame` | 191 | 设备帧发送入口 — 查表 `dev_send_frame_capi[]` |
| `set_ap_wireless` | 212 | AP 无线参数入口 — 查表 `ap_set_wireless_capi[]` |
| `set_ap_rfeatures` | 227 | AP RF 特性入口 — 查表 `ap_set_rfeature_capi[]` |

#### 3.2.3 辅助函数 (行 259-330)

| 函数 | 行号 | 说明 |
|------|------|------|
| `get_mac_entry_by_mac_addr` | 259 | static — MAC 地址 → MAC_TABLE_ENTRY |
| `construct_htc_ie` | 279 | 构建 HT Control IE (HE/EHT/UPH OM) |
| `dev_send_frame_qos_null` | 332 | 发送 QoS Null 帧 (含 HTC) |

#### 3.2.4 dev_send_frame 实现 (行 402-619)

| 函数 | 行号 | 说明 |
|------|------|------|
| `dev_send_frame_smpdu` | 402 | SMPDU 发送 (→ `set_muru_cert_send_frame_ctrl`) |
| `dev_send_frame_uncast_deauth` | 456 | 单播 Deauth |
| `dev_send_frame_om_qos_null` | 470 | OM QoS Null 帧 (HE/EHT/UPH) |
| `dev_send_frame_non_support` | 614 | 不支持 |

#### 3.2.5 ap_set_wireless 实现 (行 622-882)

| 函数 | 行号 | 说明 |
|------|------|------|
| `ap_set_wireless_fixed_mcs` | 622 | 固定 MCS |
| `ap_set_wireless_ofdma_direction` | 648 | OFDMA 方向 |
| `ap_set_wireless_ppdu_tx_type` | 675 | PPDU 类型 (Legacy/SU/MU) |
| `ap_set_wireless_mumimo` | 712 | MU-MIMO |
| `ap_set_wireless_nusers_ofdma` | 785 | OFDMA 用户数 |
| `ap_set_wireless_mu_edca_override` | 818 | MU EDCA Override |
| `ap_set_wireless_discovery_apply` | 842 | 6G 发现应用 |
| `ap_set_wireless_act_ind_unsolicited_probe_rsp` | 863 | 非请求 Probe Rsp |
| `ap_set_wireless_non_txbss_idx` | 875 | No-op |
| `ap_set_wireless_non_support` | 880 | No-op |

#### 3.2.6 导出配置函数 (行 884-905)

| 函数 | 行号 | 说明 |
|------|------|------|
| `ap_set_wireless_sta_configs` | 885 | AP → STA 配置导出 |
| `ap_set_wireless_bss_configs` | 892 | AP → BSS 配置导出 (调用多个 set_ap_wireless) |

#### 3.2.7 ap_set_rfeature 实现 (行 909-2225)
~56 个函数，按功能分组：

| 分组 | 函数范围 | 行范围 | 功能 |
|------|----------|--------|------|
| ACK | `ap_set_rfeature_ack_type/policy` | 909-935 | ACK 策略 (→ `set_muru_mudl_ack_policy`) |
| PPDU | `ap_set_rfeature_ppdu_tx_type` | 937-968 | PPDU TX 类型 |
| Trigger | `ap_set_rfeature_trig_type/variant` | 970-1039 | 触发帧类型 (→ `set_muru_trig_type`) |
| LTF/GI | `ap_set_rfeature_he_ltf/gi/coding` | 1041-1201 | HE LTF/GI/Coding (→ `snd_ra_fw_cmd`) |
| Fixed GI/LTF | `ap_set_he_fixed_gi_ltf_by_wcid_or_bss` | 1205-1329 | 按 WCID/BSS 设置固定 GI/LTF |
| TXBF | `ap_set_rfeature_trig_txbf` | 1332-1339 | No-op |
| Dis Trig | `ap_set_rfeature_dis_trig_type` | 1342-1359 | 禁用触发帧 |
| OFDMA | `ap_set_rfeature_ofdma_direction` | 1361-1375 | OFDMA 方向 |
| Chnum/BW | `ap_set_rfeature_chnum_band/tx_bandwidth` | 1377-1385 | No-op |
| NAV | `ap_set_rfeature_ignore_nav` | 1387-1416 | 忽略 NAV (→ `set_muru_ignore_nav`) |
| 6G | `ap_set_rfeature_unsolicited_probe_rsp/fils/qos_null` | 1418-1502 | 6G 发现帧 |
| BSS Max Idle | 3 个函数 | 1504-1563 | BSS Max Idle Period IE |
| MU EDCA | 32 个函数 (12 params × 4 AC) | 1565-1881 | MU EDCA 参数设置 |
| WMM PE | 20 个函数 (5 params × 4 AC) | 1883-2074 | WMM PE 参数设置 |
| AP WMM PE TXOP | 4 个函数 + 1 个 static | 2076-2155 | AP WMM PE TXOP (→ `AsicSetWmmParam`) |
| EHT | `mcs14_disable/mcs15_in_mru/extra_eht_ltf/nominal_pad` | 2157-2218 | EHT 参数 (→ `wlan_config_set_*`) |
| Non-support | `ap_set_rfeature_non_support` | 2220-2225 | 不支持 |

#### 3.2.8 STA 模式 CAPI (行 2228-2567)

| 函数 | 行号 | 说明 |
|------|------|------|
| `sta_set_wireless_capi[]` | 2229-2237 | STA 无线命令表 (6 项) |
| `sta_set_rfeature_capi[]` | 2239-2243 | STA RF 特性命令表 (3 项) |
| `set_sta_wireless` | 2245 | STA 无线入口 |
| `set_sta_rfeatures` | 2268 | STA RF 特性入口 |
| `sta_set_wireless_addbareq_bufsize` | 2293 | ADDBA Req Buffer Size |
| `sta_set_wireless_addbaresp_bufsize` | 2307 | ADDBA Resp Buffer Size |
| `sta_set_wireless_bcc_ldpc` | 2322 | BCC/LDPC |
| `sta_set_wireless_fixed_mcs_ie` | 2337 | 固定 MCS |
| `sta_set_wireless_fixed_mcs_run_time` | 2353 | 运行时固定 MCS (→ `snd_ra_fw_cmd`) |
| `sta_set_wireless_rxsp_stream` | 2380 | RX 空间流 |
| `sta_set_wireless_txsp_stream` | 2405 | TX 空间流 |
| `sta_set_wireless_bandwidth` | 2430 | 带宽 |
| `sta_set_wireless_sta_configs` | 2446 | STA 配置导出 |
| `sta_set_rfeature_txsuppdu` | 2453 | TX SU PPDU (TODO) |
| `sta_set_rfeature_ltf` | 2460 | LTF (→ `snd_ra_fw_cmd`) |
| `sta_set_rfeature_gi` | 2514 | GI (→ `snd_ra_fw_cmd`) |

### 3.3 CAPI 命令表体系

```
iwpriv ra0 set <cmd>=<arg>
       │
       ▼
  ioctl → capi.c 调度入口
       │
       ├── dev_send_frame=...    → dev_send_frame()
       │                            → dev_send_frame_capi[] 查表
       │
       ├── set_ap_wireless=...   → set_ap_wireless()
       │                            → ap_set_wireless_capi[] 查表
       │
       ├── set_ap_rfeature=...   → set_ap_rfeatures()
       │                            → ap_set_rfeature_capi[] 查表
       │
       ├── set_sta_wireless=...  → set_sta_wireless()
       │                            → sta_set_wireless_capi[] 查表
       │
       └── set_sta_rfeature=...  → set_sta_rfeatures()
                                     → sta_set_rfeature_capi[] 查表
```

### 3.4 条件编译分支

| #ifdef | 行范围 | 功能 |
|--------|--------|------|
| `DOT11_EHT_BE` | 130-135, 176-180, 1025-1037, 1614-1646, 2157-2218 | EHT 特性 (OM Ctrl/EPCS/Max MPDU/MCS14/MCS15/EHT LTF) |
| `DOT11_HE_AX` | 402-453, 650-709, 714-783, 787-815, 820-835, 918-935, 939-967, 971-1019, 1041-1100, 1102-1162, 1164-1201, 1332-1337, 1342-1359, 1361-1375, 1387-1416, 1443-1457, 1673-1689, 2322-2335, 2337-2351, 2353-2378, 2380-2403, 2405-2428, 2430-2444, 2460-2511, 2514-2565 | HE (WiFi 6) 核心特性 |
| `CFG_SUPPORT_FALCON_MURU` | 445-448, 663-669, 685-707, 728-780, 797-813, 831-833, 924-934, 945-966, 981-1017, 1350-1355, 1369-1372, 1393-1414, 1449-1455, 1680-1687 | Falcon MU-MIMO/MU-OFDMA |
| `TXBF_SUPPORT` | 1011-1017 | TX Beamforming |
| `WIFI_UNIFIED_COMMAND` | 1046-1059, 1071-1076, 1107-1121, 1132-1137, 1220-1245, 1267-1279, 2098-2100, 2464-2502, 2518-2555 | 统一命令接口 |
| `SW_CONNECT_SUPPORT` | 1064-1091, 1125-1154, 1173-1188, 1210-1314 | 软件连接 STA |
| `CONFIG_AP_SUPPORT` | 844-861, 863-872, 1440-1441, 1506-1611, 1617-1628, 1633-1644, 1648-1670, 1691-1881, 1883-2074, 2076-2205 | AP 模式 |
| `CONFIG_6G_SUPPORT` | 844-861, 863-872, 1420-1441, 1461-1482, 1486-1502 | 6G 支持 |
| `FIXED_HE_GI_SUPPORT` | 1204-1329 | 固定 HE GI/LTF |
| `DBG` | 1194-1197 | 调试 (Set_Fixed_Ecc_Update) |
| `APCLI_SUPPORT` | 2228-2567 | APCLI 模式 |
| `CONFIG_STA_SUPPORT` | 2228-2567 | STA 模式 |
| `DOT11_VHT_AC` | (in ap_set_wireless_mumimo) | VHT |

### 3.5 调用链 → 有源码

```
capi.c
  │
  ├── [open] CAPI 调度框架 (本文件)
  │     └── set_ap_wireless / set_ap_rfeatures / dev_send_frame / 查表实现
  │
  ├── [open] 字符串/内存操作
  │     ├── strsep / strcmp / strlen / sscanf / snprintf
  │     ├── os_str_tol
  │     ├── NdisCopyMemory / NdisZeroMemory
  │     └── os_snprintf_error
  │
  ├── [open→open] 本模块 (mt_wifi7 common/)
  │     ├── get_wdev_by_ioctl_idx_and_iftype → wlanif (open)
  │     ├── entry_get → 入口表 (open)
  │     ├── IS_WCID_VALID → WCID 校验 (open)
  │     ├── MgtMacHeaderInit → 管理帧头构造 (open)
  │     ├── RtCalcTxopSize / RTMPCalcDuration → 速率计算 (open)
  │     ├── ap_send_unicast_deauth → AP deauth (open)
  │     ├── ba_get_default_max_ba_wsize → BA 窗口 (open)
  │     ├── GetAssociatedAPByWdev → 关联 AP (open)
  │     └── HcGetWmmIdx → WMM 索引 (open)
  │
  ├── [open→open] 外部头文件宏/内联
  │     ├── WMODE_CAP_AC / WMODE_CAP_AX / WMODE_CAP_BE
  │     ├── IS_ENTRY_CLIENT / IS_ENTRY_NONE
  │     ├── VALID_UCAST_ENTRY_WCID
  │     ├── IS_PHY_CAPS
  │     └── PD_GET_CHIP_CAP_PTR
  │
  └── ★ 有源码 (→ mt_hwifi.ko) ★

        A. wlan_config_* 系列 (配置读写 → HAL/固件)
        ├── wlan_config_get_fixed_mcs(wdev)                    [L:637,2369]
        ├── wlan_config_get_ofdma_direction(wdev)               [L:657]
        ├── wlan_config_get_ppdu_tx_type(wdev)                  [L:684,727]
        ├── wlan_config_get_mu_dl_mimo(wdev)                    [L:726]
        ├── wlan_config_get_ht_bw(wdev)                         [L:748]
        ├── wlan_config_get_vht_bw(wdev)                        [L:750]
        ├── wlan_config_get_he_bw(wdev)                         [L:763]
        ├── wlan_config_get_ofdma_user_cnt(wdev)                [L:796]
        ├── wlan_config_get_mu_edca_override(wdev)              [L:830]
        ├── wlan_config_get_rnr_in_probe_rsp(wdev)              [L:867]
        ├── wlan_config_get_phy_caps(wdev)                      [L:1432,1473,1497]
        ├── wlan_config_get_unsolicit_tx_mode(wdev)             [L:1433,1474]
        ├── wlan_config_set_eht_om_ctrl(wdev, ...)              [L:1626]
        ├── wlan_config_set_nsep_priority_access(wdev, ...)     [L:1642]
        ├── wlan_config_set_he_mu_edca(wdev, ...)              [L:1699,1711,...] (32x)
        ├── wlan_config_set_ht_edca(wdev, ...)                 [L:1892,1904,...] (20x)
        ├── wlan_config_set_mcs14_disable(wdev, ...)            [L:2170]
        ├── wlan_config_set_mcs15_in_mru_disable(wdev, ...)     [L:2187]
        ├── wlan_config_set_extra_eht_ltf_disable(wdev, ...)    [L:2203]
        ├── wlan_config_set_eht_cmm_nominal_pad(wdev, ...)      [L:2217]
        ├── wlan_config_set_ba_txrx_wsize(wdev, ...)           [L:2303,2317]
        ├── wlan_config_set_he_ldpc(wdev, ...)                  [L:2332]
        ├── wlan_config_set_fixed_mcs(wdev, ...)                [L:2348]
        ├── wlan_config_set_rx_stream(wdev, ...)                [L:2399]
        ├── wlan_config_set_tx_stream(wdev, ...)                [L:2424]
        └── wlan_config_set_he_bw(wdev, ...)                    [L:2441]

        B. set_muru_* / SetMuru* / SetMuMimo* 系列 (Falcon MURU → FW)
        ├── set_muru_cert_send_frame_ctrl(pAd, ...)             [L:447]
        ├── SetMuruProtFrameThr(adapt, "9999")                  [L:665]
        ├── SetMuru20MDynAlgo(adapt, "1")                      [L:668]
        ├── SetMuruSuTx(adapt, ...)                             [L:693,699,800,951,957]
        ├── set_muru_manual_config(adapt, ...)                 [L:694,701,741,742,811,812,952,959]
        ├── set_muru_mudl_ack_policy(adapt, ...)               [L:745,810,928,930]
        ├── SetMuMimoFixedRate(adapt, ...)                      [L:776]
        ├── SetMuMiMoFixedGroupRateProc(adapt, ...)             [L:777]
        ├── SetMuMimoForceMUEnable(adapt, ...)                  [L:779]
        ├── set_muru_cert_muedca_override(adapt, ...)           [L:832]
        ├── set_muru_trig_type(adapt, ...)                      [L:993,1409]
        ├── SetMuruBsrpCtrl(adapt, ...)                        [L:1000,1007,1354,1402,1413]
        ├── set_muru_trig_variant(adapt, ...)                   [L:1036]
        ├── Set_TxBfTxSndInfo(adapt, ...)                       [L:1015]
        ├── set_muru_cert_bsrp_per_txop(adapt, ...)             [L:1454]
        ├── set_muru_ignore_nav(adapt, ...)                     [L:1405]
        └── set_muru_bf_in_acq(adapt, ...)                      [L:1685]

        C. snd_ra_fw_cmd 系列 (Rate-Adaptation FW 命令)
        ├── snd_ra_fw_cmd(RA_PARAM_MCS_UPDATE, ...)            [L:643,2375]
        ├── snd_ra_fw_cmd(RA_PARAM_HELTF_UPDATE, ...)          [L:1094,1293,1320,2509]
        └── snd_ra_fw_cmd(RA_PARAM_GI_UPDATE, ...)             [L:1157,1292,1319,2563]

        D. Beacon/发现帧管理
        ├── in_band_discovery_update_oper(wdev, ...)            [L:857]
        ├── in_band_discovery_update_conf(wdev, ...)           [L:1435,1437,1476,1478]
        ├── out_band_discovery_update(wdev, ...)                [L:870]
        ├── qos_injector_update(wdev, ...)                      [L:1498]
        ├── UpdateBeaconHandler(ad, wdev, ...)                 [L:1522,1541,1560,1627,1643,1668]
        └── UpdateBeaconHandler_BPCC(ad, wdev, ...)            [L:1608]

        E. ASIC/硬件层
        ├── AsicSetWmmParam(adapt, ...)                        [L:2099,2102]
        ├── hwifi_get_edca(adapt, wdev)                        [L:2082]
        └── hc_get_chip_cap(adapt->hdev_ctrl)                  [L:1047,1108,1221,1268,2465,2519]

        F. MLME 内存管理
        ├── MlmeAllocateMemory(pAd, &pFrame)                    [L:344]
        └── MlmeFreeMemory(pFrame)                              [L:361,398]

        G. 杂项 HAL
        ├── MiniportMMRequest(pAd, ...)                         [L:397]
        ├── MacTableLookup(ad, mac_addr)                        [L:276]
        ├── rstrtok                                                (L:266)
        ├── Set_HtRxStream_Proc(ad, temp)                       [L:2400]
        └── Set_HtTxStream_Proc(ad, temp)                       [L:2425]
```

---

## 4. 有源码汇总表

| 有源码模块 | 前缀/模式 | 被调用次数 (两文件合计) | 功能描述 |
|---------|----------|----------------------|---------|
| `wlan_config_*` | `wlan_config_(get\|set)_` | ~90+ | WiFi 配置参数读写 → HAL/固件寄存器 |
| `set_muru_* / SetMuru*` | `set_muru_*`, `SetMuru*` | ~30+ | Falcon MURU (MU-MIMO/MU-OFDMA) 控制 |
| `snd_ra_fw_cmd` | `snd_ra_fw_cmd` | 9 | RA (Rate Adaptation) 固件命令 |
| `UpdateBeaconHandler*` | `UpdateBeaconHandler` | 8 | Beacon 更新触发器 |
| `AsicSetWmmParam` | `AsicSetWmmParam` | 2 | ASIC WMM 参数设置 |
| `MlmeAllocate/FreeMemory` | `MlmeAllocate`, `MlmeFree` | 2 | MLME 帧内存管理 |
| `hc_get_chip_cap` | `hc_get_chip_cap` | 5 | 芯片能力查询 |
| `in_band_discovery_*` | `in_band_discovery` | 4 | 6G 带内发现机制 |
| `out_band_discovery_*` | `out_band_discovery` | 1 | 6G 带外发现机制 |
| `qos_injector_update` | `qos_injector_update` | 1 | QoS 注入器 |
| `MiniportMMRequest` | `MiniportMMRequest` | 1 | 管理帧发送 |
| `MacTableLookup` | `MacTableLookup` | 1 | MAC 表查找 |
| `SetMuMimo*` | `SetMuMimo*` | 2 | MU-MIMO 控制 |
| `Set_HtRx/TxStream_Proc` | `Set_HtRx/TxStream_Proc` | 2 | HT 流设置 |
| `WscBuild*` | `WscBuildProbeReqIE`, `WscBuildAssocReqIE` | 2 | WSC IE 构建 |

**总计：~160+ 次有源码函数调用从这两个文件跨越有源码。**

---

## 5. 条件编译分支汇总表

### 5.1 `cmm_info_element.c` 条件编译

| 编译标志 | 开放/有源码 | 说明 |
|---------|----------|------|
| `DOT11_N_SUPPORT` | 开放 | HT (WiFi 4) |
| `DOT11_VHT_AC` | 开放 | VHT (WiFi 5) |
| `DOT11_HE_AX` | 半有源码 | HE (WiFi 6) — 宏开放, wlan_config_* 有源码 |
| `DOT11_EHT_BE` | 半有源码 | EHT (WiFi 7) — 同上 |
| `ZERO_PKT_LOSS_SUPPORT` | 开放 | 零丢包 |
| `WSC_INCLUDED` | 半有源码 | WSC 框架开放, WscBuild* 有源码 |
| `CONFIG_AP_SUPPORT` | 开放 | AP 模式 |
| `CONFIG_STA_SUPPORT` | 开放 | STA 模式 |
| `MBO_SUPPORT` | 开放 | MBO |
| `FTM_SUPPORT` | 开放 | Fine Timing Measurement |
| `DOT11_SAE_SUPPORT` | 开放 | SAE (WPA3) |
| `WIFI_TWT_SUPPORT` | 半有源码 | TWT — wlan_config_get_asic_twt_caps 有源码 |
| `CFG_BIG_ENDIAN` | 开放 | 大端序 |
| `DOT11V_MBSSID_SUPPORT` | 开放 | MBSSID |
| `QOS_R1/R2` | 开放 | QoS |

### 5.2 `capi.c` 条件编译

| 编译标志 | 开放/有源码 | 说明 |
|---------|----------|------|
| `DOT11_HE_AX` | 半有源码 | → wlan_config_*, snd_ra_fw_cmd |
| `DOT11_EHT_BE` | 半有源码 | → wlan_config_set_eht_* |
| `CFG_SUPPORT_FALCON_MURU` | **有源码** | → set_muru_*, SetMuru*, SetMuMimo* |
| `TXBF_SUPPORT` | 半有源码 | → Set_TxBfTxSndInfo |
| `WIFI_UNIFIED_COMMAND` | 半有源码 | → hc_get_chip_cap |
| `SW_CONNECT_SUPPORT` | 开放 | SW STA 连接 |
| `CONFIG_AP_SUPPORT` | 开放 | AP 模式 |
| `CONFIG_6G_SUPPORT` | 半有源码 | → in_band_discovery_* |
| `FIXED_HE_GI_SUPPORT` | 半有源码 | → snd_ra_fw_cmd |
| `APCLI_SUPPORT` | 开放 | APCLI |
| `CONFIG_STA_SUPPORT` | 开放 | STA 模式 |

### 5.3 有源码条件编译关系图

```
条件编译标志                       有源码函数调用
─────────────                     ──────────────
DOT11_HE_AX ──────┬──→ wlan_config_get_ppdu_tx_type
                  ├──→ wlan_config_get_fixed_mcs
                  ├──→ snd_ra_fw_cmd(RA_PARAM_*)
                  └──→ UpdateBeaconHandler

CFG_SUPPORT_FALCON_MURU ──┬──→ set_muru_trig_type
                          ├──→ SetMuruBsrpCtrl
                          ├──→ set_muru_manual_config
                          └──→ SetMuruSuTx

DOT11_EHT_BE ────────────┬──→ wlan_config_set_eht_om_ctrl
                          └──→ wlan_config_set_nsep_priority_access

CONFIG_6G_SUPPORT ───────┬──→ in_band_discovery_update_conf
                          └──→ out_band_discovery_update
```

### 5.4 从 GPL 到闭源的"隧道"总结

```
                    Open (GPL mt_wifi7)                 │  Closed (mt_hwifi.ko)
                    ─────────────────                   │  ────────────────────
上层入口              iwpriv → ioctl                     │
                    │                                   │
命令调度             capi.c 命令表 (open)                │
                    ├── set_ap_wireless_capi[]          │
                    ├── ap_set_rfeature_capi[]          │
                    └── dev_send_frame_capi[]           │
                    │                                   │
处理函数             ap_set_wireless_* /                │
                    ap_set_rfeature_* /                  │
                    sta_set_wireless_* /                 │
                    sta_set_rfeature_*                   │
                    (open — 框架代码)                    │
                    │                                   │
                    ▼                                   │
闭源隧道 ───────────────────────────────────────────────┤
                    wlan_config_*  ←→  HAL → 固件       │
                    set_muru_*      ←→  Falcon FW       │
                    snd_ra_fw_cmd   ←→  RA FW           │
                    UpdateBeaconHandler → Beacon 更新    │
                    AsicSetWmmParam  →  ASIC 寄存器     │
                    MiniportMMRequest → 管理帧发送路径   │
                    in_band_discovery → 6G 发现帧        │
                    ────────────────────────────────────┤
                    │                                   │
                    ▼                                   │
底层硬件              MT7988 SoC + MT7992 WiFi 芯片      │
                    (完全有源码固件 + 硬件)                │
```

---

## 附录

### A. 关键数据结构路径

```
_RTMP_ADAPTER
  ├── OS_Cookie → POS_COOKIE (ioctl_if, ioctl_if_type)
  ├── CommonCfg → COMMON_CONFIG
  ├── ApCfg.MBSSID[].wdev → struct wifi_dev
  ├── hdev_ctrl → RTMP_HDEV_CTRL (→ hc_get_chip_cap)
  └── physical_dev → chip_cap

struct wifi_dev
  ├── ap_ie_filter (IE 过滤规则表)
  ├── pDot11_H → DOT11_H (信道切换相关)
  ├── SecConfig → _SECURITY_CONFIG (RSN/SAE)
  ├── WscControl → WSC_CTRL
  ├── PhyMode (WMODE_*)
  ├── func_dev → BSS_STRUCT
  └── BcnExtCapLen / BcnBuf
```

### B. 关键宏

| 宏 | 位置 | 说明 |
|----|------|------|
| `IE_FILTER_DISABLE/ENABLE_ALL/ENABLE_RULE` | cmm_info_element.c | IE 过滤模式 |
| `IE_FILTER_RULE_MODIFY/DELETE/APPEND` | cmm_info_element.c | IE 过滤动作 |
| `HTC_ENABLE_HE_OM_IE` (0x1) | capi.c:3 | HTC OM 位图 |
| `HTC_ENABLE_EHT_OM_IE` (0x2) | capi.c:4 | HTC EHT OM 位图 |
| `HTC_ENABLE_UPH_OM_IE` (0x4) | capi.c:5 | HTC UPH OM 位图 |
| `CAPI_MCS_AUTO` (=0xFF) | 隐式 | MCS 自动 |
| `CAPI_OFDMA_AUTO/DL_20n80` | 隐式 | OFDMA 方向 |
| `RA_PARAM_*` | ra_ctrl.h | RA 固件命令参数 |

### C. 补丁标记 (cap.c:352-363)

```
/* rz: v9.0 | WCID 越界访问致无效指针解引用 | TL-7DR7230 v2
 * reason: u4wcid 来自 iwpriv 测试命令，无范围限制；边界外值时 entry_get()
 *         返回不在 WTBL 分配范围内的无效指针，后续 MgtMacHeaderInit() 解引用
 *         触发 kernel panic。
 * history: v9.1-debug 日志分析锁定 panic 直接触发点后，增加 IS_WCID_VALID 校验
 * date: 2026-06-26
 * protect: merge=ours
 */
```
