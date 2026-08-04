# ap_wds.c 全链追溯报告

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_wds.c`
**总行数**: 1750 行
**编译守卫**: `#ifdef WDS_SUPPORT` (第 27 行) ... `#endif /* WDS_SUPPORT */` (第 1749 行)
**日期**: 2026-07-11

---

## 1. 函数清单（35 个函数 / 1 个 ops 结构体 + 1 个字符串表）

| # | 函数名 | 行号 | 类型 | 可见性 | 功能简述 |
|---|--------|------|------|--------|----------|
| 1 | `wds_mode_2_str` | 36 | 查询 | 全局 | WDS 模式枚举→字符串 |
| 2 | `is_limited_by_security` | 44 | 查询 | static inline | TKIP 安全限制检查 |
| 3 | `get_wds_phymode` | 49 | 查询 | 全局 | 根据 op_mode 计算 WDS PHY 模式位掩码 |
| 4 | `wds_entry_is_valid` | 94 | 查询 | 全局 | 检查 WDS entry 是否有效 |
| 5 | `wds_fp_tx_pkt_allowed` | 116 | 动作 | 全局 | 快速路径 TX 允许检查 |
| 6 | `wds_tx_pkt_allowed` | 159 | 动作 | 全局 | 正常路径 TX 允许检查 |
| 7 | `wds_rx_foward_handle` | 199 | 动作 | 全局 | RX 转发处理（直接返回 TRUE） |
| 8 | `WdsEntryAlloc` | 207 | 动作 | 全局 | 分配 WDS entry |
| 9 | `WdsEntryDel` | 254 | 动作 | 全局 | 删除 WDS entry |
| 10 | `wds_bss_linkdown` | 277 | 动作 | 全局 | BSS 链路断开触发 |
| 11 | `MacTableInsertWDSEntry` | 306 | 动作 | 全局 | 插入 WDS MAC 表项（核心函数） |
| 12 | `WdsTableLookupByWcid` | 553 | 查询 | 全局 | 按 WCID 查 WDS 表 |
| 13 | `WdsTableLookup` | 603 | 查询 | 全局 | 按 MAC 地址查 WDS 表 |
| 14 | `wdev_search_by_address_for_WDS` | 632 | 查询 | 全局 | 按地址搜索 WDS wifi_dev |
| 15 | `FindWdsEntry` | 652 | 查询 | 全局 | 从 RX_BLK 查找 WDS entry（含懒学习） |
| 16 | `WdsTableMaintenance` | 721 | 动作 | 全局 | 定时器：超时老化 WDS entry |
| 17 | `AsicUpdateWdsEncryption` | 759 | 动作 | 全局 | 更新 WDS 加密密钥到 ASIC |
| 18 | `WdsGetPeerSuppPhyModeLegacy` | 821 | 查询 | static | 解析 Legacy 支持速率 |
| 19 | `WdsGetPeerSuppPhyMode` | 852 | 查询 | 全局 | 解析 Peer 完整 PHY 能力 |
| 20 | `WdsPeerBeaconProc` | 896 | 动作 | 全局 | 处理 WDS Peer Beacon（核心函数） |
| 21 | `APWdsInitialize` | 1178 | 初始化 | 全局 | 初始化 WDS 表 |
| 22 | `Show_WdsTable_Proc` | 1201 | 查询 | 全局 | procfs 显示 WDS 表 |
| 23 | `wds_find_cipher_algorithm` | 1307 | 动作 | 全局 | 查找 WDS 加密算法 |
| 24 | `wds_wdev_ops` | 1329 | 结构体 | static | WDS wifi_dev 操作表 |
| 25 | `WDS_Init` | 1361 | 初始化 | 全局 | WDS 模块初始化（核心入口） |
| 26 | `WDS_Remove` | 1479 | 销毁 | 全局 | WDS 模块移除 |
| 27 | `WDS_StatsGet` | 1507 | 查询 | 全局 | 获取 WDS 统计 |
| 28 | `wds_inf_open` | 1545 | 动作 | 全局 | WDS 接口打开（netdev up） |
| 29 | `wds_inf_close` | 1596 | 动作 | 全局 | WDS 接口关闭（netdev down） |
| 30 | `WdsMsgTypeSubst` | 1639 | 查询 | 全局 | 帧消息类型替换 |
| 31 | `ap_wds_rcv_uc_data_action` | 1661 | 动作 | 全局 | WDS UC 数据接收处理（状态机动作） |
| 32 | `ap_wds_wdev_linkdown` | 1706 | 动作 | 全局 | WDS wifi_dev 链路断开 |
| 33 | `ap_wds_bss_linkdown` | 1724 | 动作 | 全局 | WDS BSS 链路断开（状态机动作） |
| 34 | `WdsStateMachineInit` | 1736 | 初始化 | 全局 | WDS 状态机初始化 |

---

## 2. 完整调用链追踪

### 2.1 初始化路径

```
APWdsInitialize (1178)
  └── NdisAllocateSpinLock                     ← OS 抽象层 (open)
  └── NdisZeroMemory                           ← OS 抽象层 (open)

WDS_Init (1361)  ← 外部调用：AP 初始化时调用
  ├── hc_get_hw_band_idx                       ← 闭源: host/dev_ctrl
  ├── hc_get_chip_cap                          ← 闭源: host/dev_ctrl
  ├── get_dev_name_prefix                      ← 开源: ap/ap_netdev.c
  ├── RtmpOSNetDevCreate                       ← OS 抽象层 (open)
  ├── wdev_init                                ← 开源: ap/ap_wdev.c
  ├── wdev_ops_register                        ← 开源: ap/ap_wdev.c
  ├── update_att_from_wdev                      ← 开源: ap/ap_wdev.c
  ├── SetCommonHtVht                           ← 开源: ap/ap_ht_vht.c
  ├── RTMPUpdateRateInfo                       ← 开源: ap/ap_rate.c
  ├── rtmpeapupdaterateinfo (#ifdef CONFIG_RA_PHY_RATE_SUPPORT)
  ├── RtmpOSNetDevAttach                       ← OS 抽象层 (open)
  └── WDS_ENTRY_SET_INITED                     ← 本文件宏

WDS_StateMachineInit (1736)
  ├── StateMachineInit                         ← 开源: sme/mgmt/state_machine.c
  ├── StateMachineSetAction (×2)               ← 开源: sme/mgmt/state_machine.c
  │   ├── WDS_IDLE, APMT2_WDS_RECV_UC_DATA → ap_wds_rcv_uc_data_action
  │   └── WDS_IDLE, WDS_BSS_LINKDOWN     → ap_wds_bss_linkdown
```

### 2.2 数据路径

#### 2.2.1 TX 路径

```
wds_fp_tx_pkt_allowed (116) / wds_tx_pkt_allowed (159)  ← wds_wdev_ops 注册
  ├── wds_entry_is_valid                       ← 本文件
  ├── tr_entry_get                             ← 开源: ap/ap_tr_entry.c
  ├── get_frag_num                             ← 开源: ap/ap_frag.c
  ├── RTMPCheckEtherType                       ← 开源: ap/ap_data.c
  └── RTMP_SET_PACKET_* (宏)                   ← 宏

→ 之后由 ops 调用:
  ap_send_data_pkt / fp_send_data_pkt          ← 开源: ap/ap_data.c
  ap_tx_pkt_handle                             ← 开源: ap/ap_data.c
  ap_legacy_tx / ap_frag_tx / ap_amsdu_tx      ← 开源: ap/ap_tx.c
  ap_fill_non_offload_tx_blk / ap_fill_offload_tx_blk  ← 开源: ap/ap_tx.c
  ap_mlme_mgmtq_tx / ap_mlme_dataq_tx         ← 开源: ap/ap_mlme.c
  ap_ieee_802_11_data_tx / ap_ieee_802_3_data_tx     ← 开源: ap/ap_data.c

wds_find_cipher_algorithm (1307)              ← wds_wdev_ops 注册
  ├── 直接读取 pSecConfig → pTxBlk
  └── SET_CIPHER_NONE (宏)
```

#### 2.2.2 RX 路径

```
wds_rx_foward_handle (199)  ← wds_wdev_ops 注册: rx_pkt_foward
  └── return TRUE  (直接透传)

FindWdsEntry (652)  ← 外部调用: ap/ap_rx.c rx 处理中
  ├── WdsTableLookupByWcid                     ← 本文件
  ├── WdsTableLookup                           ← 本文件
  ├── wdev_search_by_address_for_WDS           ← 本文件
  ├── REPORT_MGMT_FRAME_TO_MLME (宏)           ← 闭源: hif/ 层宏
  └── 返回 pEntry 给调用方

ap_wds_rcv_uc_data_action (1661)  ← 状态机 WDS_IDLE/APMT2_WDS_RECV_UC_DATA
  ├── WdsTableLookupByWcid / WdsTableLookup    ← 本文件
  ├── WdsEntryAlloc                            ← 本文件
  ├── get_wds_phymode                          ← 本文件
  ├── MacTableInsertWDSEntry                   ← 本文件
  └── chip_ra_init                             ← 闭源: chip/ (rate adaptation)
```

### 2.3 WDS Entry 管理路径

```
MacTableInsertWDSEntry (306)  ★ 核心函数
  ├── MacTableInsertEntry                      ← 开源: ap/ap_mac_table.c
  ├── tr_entry_get                             ← 开源: ap/ap_tr_entry.c
  ├── wlan_operate_get_ht_cap                  ← 有源码: wlan/ (operate)
  ├── wlan_operate_get_tx_stream               ← 有源码: wlan/ (operate)
  ├── wlan_operate_set_ht_bw                   ← 有源码: wlan/ (operate)
  ├── wlan_operate_get_ext_cha                 ← 有源码: wlan/ (operate)
  ├── wlan_config_get_etxbf (#ifdef TXBF)      ← 有源码: wlan/ (config)
  ├── wlan_config_set_etxbf (#ifdef TXBF)      ← 有源码: wlan/ (config)
  ├── mt_WrapSetETxBFCap (#ifdef TXBF_SUPPORT) ← 闭源: mt/ (wrap)
  ├── bf_is_support (#ifdef TXBF)              ← 有源码: wlan/ (BF)
  ├── build_vht_cap_ie (#ifdef DOT11_VHT_AC)   ← 开源: ap/ap_vht.c
  ├── vht_mode_adjust                          ← 开源: ap/ap_vht.c
  ├── dot11_vht_mcs_to_internal_mcs            ← 开源: ap/ap_vht.c
  ├── set_vht_cap                              ← 开源: ap/ap_vht.c
  ├── get_own_he_ie (#ifdef DOT11_HE_AX)      ← 开源: ap/ap_he.c
  ├── update_peer_he_params                    ← 开源: ap/ap_he.c
  ├── he_mode_adjust                           ← 开源: ap/ap_he.c
  ├── ht_mode_adjust (#ifdef DOT11_N_SUPPORT)  ← 开源: ap/ap_ht.c
  ├── set_sta_ht_cap                           ← 开源: ap/ap_ht.c
  ├── RTMPSetSupportMCS                        ← 开源: ap/ap_mac_table.c
  ├── RTMPUpdateLegacyTxSetting                ← 开源: ap/ap_data.c
  ├── wdev_do_linkup                           ← 开源: ap/ap_wdev.c
  ├── wdev_do_conn_act                         ← 开源: ap/ap_wdev.c
  └── AsicUpdateWdsEncryption                  ← 本文件

WdsTableMaintenance (721)  ← 定时器: APMlmePeriodicExec 每秒调用
  ├── wds_entry_is_valid                       ← 本文件
  ├── tr_entry_get                             ← 开源: ap/ap_tr_entry.c
  ├── WdsEntryDel                              ← 本文件
  └── wds_bss_linkdown                         ← 本文件
```

### 2.4 Beacon / Peer 能力协商路径

```
WdsPeerBeaconProc (896)  ★ 核心函数
  ├── WdsGetPeerSuppPhyMode                    ← 本文件
  ├── dot11_2_ra_rate                          ← 开源: ap/ap_rate.c
  ├── MacTableSetEntryRaCap                    ← 开源: ap/ap_mac_table.c
  ├── wlan_operate_get_ht_bw                   ← 有源码: wlan/ (operate)
  ├── wlan_operate_set_ht_bw                   ← 有源码: wlan/ (operate)
  ├── wlan_operate_get_ext_cha                 ← 有源码: wlan/ (operate)
  ├── ht_mode_adjust (#ifdef DOT11_N_SUPPORT)  ← 开源: ap/ap_ht.c
  ├── set_sta_ht_cap                           ← 开源: ap/ap_ht.c
  ├── vht_mode_adjust (#ifdef DOT11_VHT_AC)   ← 开源: ap/ap_vht.c
  ├── dot11_vht_mcs_to_internal_mcs            ← 开源: ap/ap_vht.c
  ├── set_vht_cap                              ← 开源: ap/ap_vht.c
  ├── rtmp_set_vht                             ← 开源: ap/ap_vht.c
  ├── update_peer_he_caps (#ifdef DOT11_HE_AX)← 开源: ap/ap_he.c
  ├── update_peer_he_operation                 ← 开源: ap/ap_he.c
  ├── he_mode_adjust                           ← 开源: ap/ap_he.c
  ├── wlan_operate_get_tx_stream               ← 有源码: wlan/ (operate)
  ├── RTMPSetSupportMCS                        ← 开源: ap/ap_mac_table.c
  ├── wifi_sys_update_wds                      ← 闭源: wifi_sys/ (系统层)
  ├── AsicUpdateWdsEncryption                  ← 本文件
  └── chip_ra_init                             ← 闭源: chip/ (rate adaptation)
```

### 2.5 加密路径

```
AsicUpdateWdsEncryption (759)
  ├── entry_get                                ← 开源: ap/ap_mac_table.c
  ├── SET_AKM_OPEN / SET_CIPHER_NONE (宏)
  ├── SetWPAPSKKey                             ← 开源: ap/ap_security.c (?) 或半开源
  ├── WPAInstallKey                            ← 开源: ap/ap_security.c
  └── HW_ADDREMOVE_KEYTABLE (宏)               ← 闭源: hif/ (硬件接口)
```

### 2.6 链路管理路径

```
wds_inf_open (1545)  ← wds_wdev_ops.open
  ├── wifi_sys_open                            ← 闭源: wifi_sys/
  ├── RTMPSetIndividualHT                      ← 开源: ap/ap_ht.c
  ├── MacTableInsertWDSEntry                   ← 本文件
  ├── chip_ra_init                             ← 闭源: chip/
  └── WDS_ENTRY_SET_VALID  (宏)

wds_inf_close (1596)  ← wds_wdev_ops.close
  ├── wdev_do_linkdown                          ← 开源: ap/ap_wdev.c
  ├── WdsTableLookup                            ← 本文件
  ├── WdsEntryDel                               ← 本文件
  ├── MacTableResetWdev                         ← 开源: ap/ap_mac_table.c
  └── wifi_sys_close                            ← 闭源: wifi_sys/

ap_wds_wdev_linkdown (1706)
  ├── wdev_do_linkdown                          ← 开源: ap/ap_wdev.c
  ├── entry_get                                 ← 开源: ap/ap_mac_table.c
  └── mac_entry_delete                          ← 开源: ap/ap_mac_table.c
```

### 2.7 Procfs / 调试路径

```
Show_WdsTable_Proc (1201)
  ├── hc_get_hw_band_idx                        ← 闭源: host/dev_ctrl
  ├── HcIsRadioAcq                              ← 闭源: host/
  ├── wlan_operate_get_state                    ← 有源码: wlan/ (operate)
  ├── GetEncryModeStr                           ← 开源: ap/ap_security.c
  └── entry_get / IS_ENTRY_WDS                  ← 开源: ap/ap_mac_table.c

WDS_StatsGet (1507)
  └── 直接读取 WdsCounter 结构体字段
```

---

## 3. 有源码汇总（Closed-Source Boundary）

### 3.1 有源码模块 / 函数

| 有源码模块 | 调用的函数 | 调用位置 | 说明 |
|----------|-----------|----------|------|
| **`wlan/` (operate)** | `wlan_operate_get_ht_cap` | 415 | 获取 HT Capability IE |
| | `wlan_operate_get_tx_stream` | 486, 1106 | 获取 TX 流数 |
| | `wlan_operate_set_ht_bw` | 532, 1026 | 设置 HT 带宽 |
| | `wlan_operate_get_ext_cha` | 532, 1026 | 获取扩展信道 |
| | `wlan_operate_get_ht_bw` | 1019, 1024 | 获取 HT 带宽 |
| | `wlan_operate_get_state` | 1227 | 获取 wifi_dev 状态 |
| **`wlan/` (config)** | `wlan_config_get_etxbf` | 423, 446 | 获取 eTxBF 配置 |
| | `wlan_config_set_etxbf` | 424, 426, 449, 453 | 设置 eTxBF 配置 |
| **`wlan/` (BF)** | `bf_is_support` | 420, 448 | 检查 BF 支持 |
| **`mt/` (wrap)** | `mt_WrapSetETxBFCap` | 425 | 封装设置 eTxBF Cap |
| **`chip/`** | `chip_ra_init` | 1172, 1580, 1700 | 初始化 Rate Adaptation |
| **`wifi_sys/`** | `wifi_sys_open` | 1560 | WDS 系统层打开 |
| | `wifi_sys_close` | 1621 | WDS 系统层关闭 |
| | `wifi_sys_update_wds` | 1170 | 更新 WDS 到系统层 |
| **`hif/` (宏)** | `HW_ADDREMOVE_KEYTABLE` | 802 | 硬件密钥表操作 |
| | `HW_WIFISYS_LINKUP` | 1089 | 硬件 Wi-Fi 系统链路建立 |
| | `REPORT_MGMT_FRAME_TO_MLME` | 682 | 报告管理帧到 MLME |
| **`host/` (dev_ctrl)** | `hc_get_hw_band_idx` | 211, 1210, 1221 | 获取硬件 band 索引 |
| | `hc_get_chip_cap` | 1367 | 获取芯片能力 |
| | `HcIsRadioAcq` | 1217 | 检查 Radio 是否已获取 |

### 3.2 开源跨文件引用（SDK 内其他源文件）

| 源模块 | 被调函数 | 说明 |
|--------|---------|------|
| `ap/ap_mac_table.c` | `MacTableInsertEntry`, `MacTableResetWdev`, `entry_get`, `mac_entry_delete`, `MacTableSetEntryRaCap`, `RTMPSetSupportMCS` | MAC 表管理 |
| `ap/ap_wdev.c` | `wdev_init`, `wdev_ops_register`, `wdev_do_linkup`, `wdev_do_conn_act`, `wdev_do_linkdown`, `update_att_from_wdev` | wifi_dev 生命周期 |
| `ap/ap_data.c` | `RTMPCheckEtherType`, `RTMPUpdateLegacyTxSetting` | 数据帧处理 |
| `ap/ap_ht.c` | `ht_mode_adjust`, `set_sta_ht_cap`, `RTMPSetIndividualHT` | HT 802.11n 处理 |
| `ap/ap_vht.c` | `build_vht_cap_ie`, `vht_mode_adjust`, `dot11_vht_mcs_to_internal_mcs`, `set_vht_cap`, `rtmp_set_vht` | VHT 802.11ac 处理 |
| `ap/ap_he.c` | `get_own_he_ie`, `update_peer_he_params`, `update_peer_he_caps`, `update_peer_he_operation`, `he_mode_adjust` | HE 802.11ax 处理 |
| `ap/ap_frag.c` | `get_frag_num` | 分片处理 |
| `ap/ap_rate.c` | `RTMPUpdateRateInfo`, `dot11_2_ra_rate`, `rtmpeapupdaterateinfo` | 速率信息 |
| `ap/ap_tr_entry.c` | `tr_entry_get` | TR Entry 管理 |
| `ap/ap_security.c` | `SetWPAPSKKey`, `WPAInstallKey`, `GetEncryModeStr` | 安全/加密 |
| `ap/ap_netdev.c` | `get_dev_name_prefix` | netdev 命名 |
| `sme/mgmt/state_machine.c` | `StateMachineInit`, `StateMachineSetAction` | 状态机框架 |
| `os/` (OS抽象层) | `NdisAllocateSpinLock`, `NdisAcquireSpinLock`, `NdisReleaseSpinLock`, `NdisZeroMemory`, `NdisMoveMemory`, `RtmpOSNetDev*` | OS 抽象 |

---

## 4. 条件编译分支全表

| 条件宏 | 行范围 | 功能 | 影响函数 |
|--------|--------|------|----------|
| `#ifdef WDS_SUPPORT` | 27-1749 | 整个文件编译守卫 | 所有函数 |
| `#if defined(TXBF_SUPPORT) && defined(VHT_TXBF_SUPPORT)` | 320-322 | TXBF + VHT TXBF 局部变量 | `MacTableInsertWDSEntry` |
| `#ifdef DOT11_N_SUPPORT` | 406-440 | HT 802.11n 能力配置 | `MacTableInsertWDSEntry` |
| | 860-882 | Peer PHY 模式解析含 HT | `WdsGetPeerSuppPhyMode` |
| | 918-920, 1012-1039 | Beacon 处理含 HT | `WdsPeerBeaconProc` |
| `#ifdef TXBF_SUPPORT` (嵌套在 DOT11_N_SUPPORT 内) | 419-428 | 隐式 TXBF 支持 | `MacTableInsertWDSEntry` |
| `#ifdef DOT11_VHT_AC` | 442-470 | VHT 802.11ac 能力配置 | `MacTableInsertWDSEntry` |
| | 871-874 | Peer PHY 含 VHT | `WdsGetPeerSuppPhyMode` |
| | 912-913, 965-967, 1041-1068 | Beacon 含 VHT | `WdsPeerBeaconProc` |
| | 1130-1132 | MCS 支持含 VHT | `WdsPeerBeaconProc` |
| | 1265-1271, 1284-1290 | procfs 显示含 VHT | `Show_WdsTable_Proc` |
| `#ifdef DOT11_HE_AX` | 472-503 | HE 802.11ax 能力配置 | `MacTableInsertWDSEntry` |
| | 861-869 | Peer PHY 含 HE | `WdsGetPeerSuppPhyMode` |
| | 914-916, 968-970, 1092-1123 | Beacon 含 HE | `WdsPeerBeaconProc` |
| | 1272-1277, 1291-1296 | procfs 显示含 HE | `Show_WdsTable_Proc` |
| `#ifdef CONFIG_RA_PHY_RATE_SUPPORT` | 1447-1449, 1464-1466 | Ralink PHY 速率扩展 | `WDS_Init` |
| `#ifdef RT_CFG80211_SUPPORT` | 1494-1496 | cfg80211 模式下不释放 netdev | `WDS_Remove` |
| `#ifdef DPP_SUPPORT` | 1584-1586 | DPP 帧事件链表初始化 | `wds_inf_open` |

### 4.1 条件编译组合矩阵

| 组合 | DOT11_N_SUPPORT | DOT11_VHT_AC | DOT11_HE_AX | 生效的 PHY 能力 |
|------|:---:|:---:|:---:|:---:|
| 最低配置 | ✗ | ✗ | ✗ | 仅 CCK/OFDM (b/g/a) |
| HT only | ✓ | ✗ | ✗ | + HT (n) |
| HT+VHT | ✓ | ✓ | ✗ | + HT + VHT (n/ac) |
| **全量 (默认)** | ✓ | ✓ | ✓ | + HT + VHT + HE (n/ac/ax) |

---

## 5. 数据流架构总图

```
外部入口
    │
    ├── 初始化: AP 主初始化 → WDS_Init → WdsStateMachineInit
    │
    ├── TX:     OS netdev → wds_wdev_ops.tx_pkt_allowed → ap_send_data_pkt → ap_tx_pkt_handle
    │               ↓                                       ↓
    │           wds_find_cipher_algorithm            ap_fill_offload_tx_blk
    │                                                       ↓
    │                                              【有源码】→ hif/ (硬件发送)
    │
    ├── RX:     【有源码】hif/ 接收 → ap_rx → FindWdsEntry
    │               ↓
    │           ap_wds_rcv_uc_data_action (状态机)
    │               ↓
    │           MacTableInsertWDSEntry → 【有源码】chip_ra_init
    │
    └── 管理:   WdsPeerBeaconProc (Beacon 处理)
                    ↓
                【有源码】wifi_sys_update_wds, chip_ra_init
                    ↓
                AsicUpdateWdsEncryption → 【有源码】HW_ADDREMOVE_KEYTABLE
```

### 5.1 有源码穿行次数统计

| 调用路径 | 穿越有源码次数 |
|----------|:--------------:|
| `MacTableInsertWDSEntry` (新 WDS 连接) | ~8 次 (`wlan_operate_*` ×5, `wlan_config_*` ×2, `mt_WrapSetETxBFCap`×1) |
| `WdsPeerBeaconProc` (Beacon 更新) | ~5 次 (`wlan_operate_*` ×3, `wifi_sys_update_wds`×1, `chip_ra_init`×1) |
| `AsicUpdateWdsEncryption` (密钥安装) | ~1 次 (`HW_ADDREMOVE_KEYTABLE`×1) |
| `wds_inf_open` (接口打开) | ~2 次 (`wifi_sys_open`×1, `chip_ra_init`×1) |
| `WDS_Init` (模块初始化) | ~2 次 (`hc_get_*`×2) |

---

## 6. 关键发现

1. **代码复用模式**: `wds_fp_tx_pkt_allowed` 与 `wds_tx_pkt_allowed` 除 `RTMPCheckEtherType` 调用条件外完全一致（`wds_fp_tx_pkt_allowed` 在 frag_nums>1 时才检查 EtherType，`wds_tx_pkt_allowed` 始终检查）。

2. **有源码集中点**: 主要集中在三个方向：
   - `wlan_operate_*` — Wi-Fi 操作抽象（PHY 参数 get/set）
   - `wlan_config_*` — Wi-Fi 配置抽象
   - `chip_*` / `wifi_sys_*` — 芯片级 / 系统级操作
   - `hc_*` / `Hc*` — Host Controller 抽象
   - 宏 `HW_*`、`REPORT_*` — 硬件接口宏

3. **状态机架构**: WDS 使用两个状态（`WDS_IDLE` 仅为有效状态），处理两个消息：`APMT2_WDS_RECV_UC_DATA`（单播数据到达）和 `WDS_BSS_LINKDOWN`（BSS 断开），`Drop` 为默认处理函数。

4. **懒学习模式**: `WDS_LAZY_MODE` 支持自动学习 WDS 对端，`FindWdsEntry` 中通过 `REPORT_MGMT_FRAME_TO_MLME` 将未知来源的数据帧上报给 MLME 学习。

5. **加密处理**: WDS 使用预设口令 `"Ralink"`（第 758 行）作为 PSK Passphrase 计算 PMK，然后用 `WPAInstallKey` 安装密钥到硬件。

6. **无 Kconfig/条件编译默认值**: 所有 DOT11_N_SUPPORT、DOT11_VHT_AC、DOT11_HE_AX 在实际配置中通常全部开启；TXBF_SUPPORT 和 DPP_SUPPORT 为可选。

---

*报告结束。逐行读取 1750 行，中间报告节点：300 行 (17%) | 800 行 (45%) | 1400 行 (80%)。*
