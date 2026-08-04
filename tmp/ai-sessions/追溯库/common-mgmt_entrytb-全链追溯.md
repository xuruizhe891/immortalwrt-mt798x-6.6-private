# mgmt_entrytb.c 全链追溯报告

## 元信息

| 项目 | 值 |
|------|-----|
| 源文件 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/mgmt/mgmt_entrytb.c` |
| 总行数 | **4355** |
| 外部头文件 | `<rt_config.h>`, `<ap_vow.h>` |
| 版权 | MediaTek Inc. [2020] |
| 编译器条件宏 | 93个全局函数/静态函数/内联函数 |
| 条件编译宏数量 | **约45+** 个不同宏开关 |
| 有源码类型 | Linux内核API、MTK闭源库函数、硬件操作函数 |

---

## 逐段追溯记录

### 第 1–300 行：工具函数 + TR表操作

| 行号 | 函数 | 类型 | 说明 |
|------|------|------|------|
| 31–41 | `aid_is_assigned()` | static | AID位图查询，位图操作 |
| 43–50 | `aid_set()` | static | AID位图置位 |
| 53–60 | `aid_clear()` | static | AID位图清位 |
| 62–85 | `aid_dump()` | static | AID位图dump，调用`MTWF_PRINT` |
| 87–170 | `TRTableEntryDump()` | 全局导出 | TR表条目dump → 调`entry_get()`, `tr_entry_get()`, `mld_entry_ext_get()`, `PD_GET_QM_OPS`, `PD_GET_CHIP_CAP_PTR`, `qm_ops->sta_dump_queue`, `ge_tx_swq_dump` |
| 172–216 | `TRTableResetEntry()` | 全局导出 | TR表条目重置 → 调`tr_entry_get()`, `NdisFreeSpinLock`(×4) |
| 219–270 | `TRTableInsertEntry()` | 全局导出 | TR表条目插入 → 调`tr_entry_get()`, `seq_ctrl_init()`, `NdisMoveMemory`, `NdisAllocateSpinLock`(×5), `InitializeQueueHeader`(×6) |
| 273–342 | `TRTableInsertMcastEntry()` | 全局导出 | 组播TR表条目插入 → 调`tr_entry_get()`, `seq_ctrl_init()`, `HcGetBandByWdev()` |

**条件编译分支（1–300）：**
- `VOW_SUPPORT` (#28, #334): 引入`<ap_vow.h>`
- `DOT11_EHT_BE` (#106, #113): MLO条目扩展
- `SW_CONNECT_SUPPORT` (#116–119, #132–144): 软件连接调试计数
- `MT_MAC` (#234–241):  HIF_MT平台OmacIdx设置

---

### 第 301–600 行：MCast/MAC表条目 + 查找函数

| 行号 | 函数 | 类型 | 说明 |
|------|------|------|------|
| 344–379 | `MgmtTableSetMcastEntry()` | 全局导出 | 管理组播条目设置 → 调`entry_get()`, `NdisAcquireSpinLock`, `NdisReleaseSpinLock`, `wlan_operate_get_unsolicit_tx_mode()`, `TRTableInsertMcastEntry()` |
| 382–399 | `MacTableSetEntryPhyCfg()` | 全局导出 | PHY配置设置（CCK/OFDM） |
| 402–452 | `MacTableSetEntryRaCap()` | 全局导出 | RA能力设置(vendor IE) → 调`NdisCopyMemory()`, `CLIENT_CAP_*`宏 |
| 455–478 | `MacTableEntryCheck2GVHT()` | 全局导出 | 2.4G VHT/256QAM检查 |
| 480–524 | `MacTableLookupForTx()` | 全局导出 | MAC表发路径查找(含MLO) → 调`mt_rcu_read_lock/unlock`, `rcu_dereference`, `get_mld_entry_by_mac()`, `mld_entry_link_select()` |
| 534–561 | `MacTableLookup()` | 全局导出 | MAC表地址查找(基础版) |
| 563–609 | `MacTableLookup2()` | 全局导出 | MAC表地址查找(含wdev过滤) |

**条件编译分支（301–600）：**
- `CONFIG_6G_SUPPORT` (#347–348, #371–376): 6G IOB模式
- `DOT11_VHT_AC` (#406–408, #426–451): VHT/256QAM/Broadcom兼容
- `G_BAND_256QAM` (#457–476): 2.4G 256QAM
- `DOT11_EHT_BE` (#485–486, #507–521): MLO查找链

---

### 第 601–900 行：STA更新 + MAC表重置

| 行号 | 函数 | 类型 | 说明 |
|------|------|------|------|
| 612–633 | `is_ht_supported()` | static | HT能力判断 |
| 635–877 | `StaUpdateMacTableEntry()` | 全局导出 | STA MAC表条目更新（核心函数，~240行） → 调`GetStaCfgByWdev()`, `hc_get_chip_cap()`, `dot11_2_ra_rate()`, `MacTableSetEntryPhyCfg()`, `ht_mode_adjust()`, `vht_mode_adjust()`, `he_mode_adjust()`, `eht_update_peer_caps()`, `set_vht_cap()`, `mt_WrapClientSupportsETxBF()`, `mt_WrapTxBFInit()`, `RTMPUpdateLegacyTxSetting()` 等 |
| 881–929 | `MacTableResetEntry()` | 全局导出 | MAC表条目重置 → 调`ba_session_tear_down_all()`, `mt_aead_key_free()` |

**条件编译分支（601–900）：**
- `CONFIG_STA_SUPPORT` (#611–878): 整个STA更新部分
- `DOT11_N_SUPPORT` (#672–676, #698–780): 11n/HT
- `DOT11_VHT_AC` (#721–734): VHT/AC
- `DOT11_HE_AX` (#735–742, #762–769): HE/AX
- `DOT11_EHT_BE` (#743–760, #773–778): EHT/BE
- `TXBF_SUPPORT` && `MT_MAC` (#644–646, #706–710, #797–799): TxBF
- `MT_MAC` (#800–819): MTK硬件速率控制
- `HTC_DECRYPT_IOT` (#826–848): HTC解密IoT
- `DOT1X_SUPPORT` (#862–864): 802.1X
- `MFB_SUPPORT` (#783–795): MFB反馈
- `SW_CONNECT_SUPPORT` (#906–913): 加密上下文
- `CONFIG_LINUX_CRYPTO` (#908–912): Linux加密API

---

### 第 901–1200 行：VOW + MacTableInsertEntry核心

| 行号 | 函数 | 类型 | 说明 |
|------|------|------|------|
| 931–965 | `vow_set_bss_group()` | 全局导出 | VOW BSS组设置 → 调`RTMP_SET_STA_DWRR()` |
| 967–1410 | `MacTableInsertEntry()` | 全局导出 | **MAC表条目插入（核心函数，~440行）** |
| | | | → 调`HcAcquireUcastWcid()`, `MacTableResetEntry()`, `entrytb_aid_aquire()`, `TRTableInsertEntry()`, `get_starec_by_wcid()`, `del_starec()`, `vow_set_bss_group()` |

**内部do/while分支（1099–1312）：**
| ent_type | 分支 | 说明 |
|----------|------|------|
| `ENTRY_INFRA` | CONFIG_STA_SUPPORT | APCLI基础设施条目 |
| `ENTRY_AP/ADHOC` | CONFIG_STA_SUPPORT | AP/adhoc |
| `ENTRY_REPEATER` | MAC_REPEATER_SUPPORT | 中继器 |
| `ENTRY_WDS` | WDS_SUPPORT | WDS |
| `ENTRY_CLIENT` | CONFIG_AP_SUPPORT | **普通客户端（核心路径）** |
| `ENTRY_MONITOR` | AIR_MONITOR | 监听模式 |
| `ENTRY_ATE` | CONFIG_ATE | ATE测试模式 |

**条件编译分支（901–1200）：**
- `VOW_SUPPORT` (#933–964, #1266–1281): 多级VOW设置
- `CONFIG_STA_SUPPORT` (#984–986, #1100–1134): STA路径
- `CONFIG_AP_SUPPORT` (#988–990, #1135–1301): AP路径
- `MAC_REPEATER_SUPPORT` (#1137–1173): 中继器
- `WDS_SUPPORT` (#1074–1076, #1175–1184): WDS
- `AIR_MONITOR` (#1293–1300): 空口监控
- `CONFIG_ATE` (#1302–1311): ATE测试
- `UAPSD_SUPPORT` (#1319–1329): UAPSD
- `WSC_AP_SUPPORT` (#1337–1341, #1376–1383): WSC
- `MTFWD` (#1384–1395): MTK转发
- `PRE_CFG_SUPPORT` (#1033–1035): 预配置
- `ROAMING_ENHANCE_SUPPORT` (#1286–1291): 漫游增强
- `WH_EVENT_NOTIFIER` (#1282–1285): WH事件
- `CCN67_BS_SUPPORT` (#1261–1263): 客户端计数
- `CONFIG_FAST_NAT_SUPPORT` (#1028–1031): 快速NAT
- `CUSTOMISED_MGMT_TRANS_SUPPORT` (#1036–1038): 自定义管理帧
- `WMM` (#1247): WMM组
- `IGMP_SNOOP_SUPPORT` (#1091–1094): IGMP
- `CONFIG_MAP_SUPPORT` (#1095–1097): MAP
- `RACTRL_FW_OFFLOAD_SUPPORT` (#1086–1090): FW速率控制
- `DOT11W_PMF_SUPPORT` (#1046–1050): PMF
- `QOS_R1`/`MSCS_PROPRIETARY` (#1051–1055): MSCS
- `RT_CFG80211_SUPPORT` (#1041–1045): cfg80211
- `DOT11_EHT_BE` (#1367–1371): MLO标志

---

### 第 1201–1500 行：MacTableInsertEntry续 + 哈希删除

| 行号 | 函数 | 类型 | 说明 |
|------|------|------|------|
| (续) | `MacTableInsertEntry()` | 全局导出 | 客户端条目超出检查(AID/WCID/BSS满) |
| 1412–1484 | `MacTableDelEntryFromHash()` | 全局导出 | 从哈希链删除MAC条目 → 调`get_mld_entry_by_mac()`, `remove_link_mld_entry()`, `hlist_del_rcu()`, `create_mld_entry()`, `update_link_mld_entry()`, `hlist_replace_rcu()`, `mt_call_rcu()`, `free_mld_entry()` |

**检查点（1201–1312）：**
- 行1201: BSS MaxStaNum超限检查
- 行1210: BandMaxStaNum超限检查
- 行1221: func_tb_idx超限检查
- 行1231: ASSERT wdev一致性

**条件编译分支（1201–1500）：**
- `DOT11_EHT_BE` (#1427–1461): MLO条目哈希管理

---

### 第 1501–1800 行：MAC条目删除核心

| 行号 | 函数 | 类型 | 说明 |
|------|------|------|------|
| 1493–1550 | `mac_entry_disconn_act()` | static | MAC条目断开动作 → 调`twt_resource_release_at_link_down()`, `tr_entry_get()`, `ba_session_tear_down_all()`, `GetStaCfgByWdev()`, `wdev_do_disconn_act()` |
| 1552–1635 | `MacTableDeleteEntry()` | 全局导出 | MAC条目删除(含MLO) → 调`MacTableDelEntryFromHash()`, `entry_get()`, `bss_mngr_mld_disconn_op()`, `sta_mld_disconn_req()` |
| 1637–2031 | `_MacTableDeleteEntry()` | 全局导出 | **MAC条目删除主体（~400行）** |

**条件编译分支（1501–1800）：**
- `DOT11_HE_AX` && `WIFI_TWT_SUPPORT` (#1507–1511): TWT释放
- `DOT11_EHT_BE` (#1556–1559, #1597–1627): MLO删除
- `CONFIG_MAP_SUPPORT` (#1578–1580): MAP
- `CONFIG_STA_SUPPORT` (#1520–1549, #1628–1632): STA断开
- `WOW_SUPPORT` (#1527–1539): WoWLAN
- `DABS_QOS` (#1691–1693): DABS
- `QOS_R1`/`MSCS_PROPRIETARY` (#1694–1702): MSCS
- `BAND_STEERING` (#1706–1709): 频段引导
- `MWDS` (#1710–1712): MWDS
- `CONFIG_MAP_SUPPORT` // `A4_CONN` (#1713–1722): MAP A4
- `MTFWD` (#1726–1740): MTK转发
- `MAC_REPEATER_SUPPORT` (#1729–1732): 中继器
- `PRE_CFG_SUPPORT` (#1743–1745): 预配置
- `CONFIG_DOT11V_WNM`/`CONFIG_PROXY_ARP` (#1749–1759): WNM/ProxyARP
- `CUSTOMISED_MGMT_TRANS_SUPPORT` (#1761–1763): 自定义管理帧
- `CLIENT_WDS` (#1765–1768): 客户端WDS

---

### 第 1801–2100 行：_MacTableDeleteEntry续 + 重置

| 行号 | 函数 | 类型 | 说明 |
|------|------|------|------|
| (续) | `_MacTableDeleteEntry()` | 全局导出 | → `DOT1X_InternalCmdAction()`, `IgmpGroupDelMembers()`, `MacTableDelEntryFromHash()`, `APCleanupPsQueue()`, `APCleanupQueue()`, `TRTableResetEntry()`, `CFG80211_ApStaDelSendEvent()`, `aid_clear()`, `HcReleaseUcastWcid()` |
| 2041–2118 | `MacTableResetWdev()` | 全局导出 | 重置wdev所有条目 → `MacTableDeleteEntry()`, `MlmeAllocateMemory()`, `MgtMacHeaderInit()`, `MakeOutgoingFrame()`, `MiniportMMRequest()` |

**条件编译分支（1801–2100）：**
- `RT_CFG80211_SUPPORT` (#1828–1835, #1929–1941): cfg80211事件
- `DOT11W_PMF_SUPPORT` (#1836–1841): PMF计时器
- `SW_CONNECT_SUPPORT`/`CONFIG_LINUX_CRYPTO` (#1842–1849): Linux加密
- `WSC_AP_SUPPORT` (#1852–1881): WSC
- `WH_EVENT_NOTIFIER` (#1874–1877): WH事件
- `MBO_SUPPORT` (#1943–1951): MBO
- `WAPP_SUPPORT` (#1952–1967): WAPP
- `CONFIG_MAP_SUPPORT` (#1953–1966): MAP
- `R1KH_HARD_RETRY` (#1981–1983): 11r硬重试
- `GREENAP_SUPPORT` (#1990–1993): Green AP
- `CONFIG_VLAN_GTK_SUPPORT` (#1995–1997): VLAN

---

### 第 2101–2400 行：MacTableReset + 辅助函数

| 行号 | 函数 | 类型 | 说明 |
|------|------|------|------|
| 2121–2268 | `MacTableReset()` | 全局导出 | 全局MAC表重置 → `os_alloc_mem()`, `NdisCopyMemory()`, `NdisZeroMemory()` |
| 2270–2281 | `SetHtVhtForWdev()` | static | HT/VHT设置 |
| 2283–2292 | `SetCommonHtVht()` | 全局导出 | 公共HT/VHT设置 |
| 2294–2297 | `get_scan_ctrl_by_wdev()` | inline | 扫描控制器 |
| 2299–2304 | `get_scan_tab_by_wdev()` | inline | 扫描表 |
| 2308–2322 | `GetStaCfgByWdev()` | inline | STA配置 |
| 2326–2342 | `GetAssociatedAPByWdev()` | 全局导出 | 关联AP查找 |
| 2344–2369 | `sta_mac_entry_lookup()` | 全局导出 | STA MAC查找 |
| 2372–2388 | `mac_entry_lookup()` | 全局导出 | 通用MAC查找 |
| 2393–2414 | `mac_entry_delete()` | 全局导出 | MAC条目删除→工作队列提交 |

**条件编译分支（2101–2400）：**
- `CONFIG_STA_SUPPORT` (#2306–2369): STA配置
- `MAC_REPEATER_SUPPORT` (#2314–2319): 中继器查找

---

### 第 2401–2700 行：AID管理 + 遍历调试函数

| 行号 | 函数 | 类型 | 说明 |
|------|------|------|------|
| 2416–2444 | `entrytb_aid_bitmap_init()` | 全局导出 | AID位图初始化 → `os_alloc_mem()` |
| 2446–2454 | `entrytb_aid_bitmap_free()` | 全局导出 | AID位图释放 |
| 2456–2490 | `entrytb_aid_bitmap_reserve()` | 全局导出 | AID位图预留(11v) |
| 2492–2510 | `_entrytb_aid_aquire()` | 全局导出 | AID分配核心 |
| 2512–2531 | `entrytb_aid_aquire()` | 全局导出 | AID分配(含MLO) → `bss_mngr_query_mld_sta_aid()` |
| 2533–2550 | `show_aid_info()` | 全局导出 | AID信息显示 |
| 2552–2563 | `traversal_func_find_entry_by_aid()` | 全局导出 | 按AID查找遍历函数 |
| 2565–2845 | `traversal_func_dump_entry_associated_to_bss()` | 全局导出 | BSS关联条目dump(~280行，含FW offload速率格式) |

**条件编译分支（2401–2700）：**
- `DOT11V_MBSSID_SUPPORT` (#2461–2489): 11v多BSSID
- `DOT11_EHT_BE` (#2517–2521): MLO AID
- `CONFIG_HOTSPOT_R2` (#2582–2586): Hotspot 2.0格式
- `RACTRL_FW_OFFLOAD_SUPPORT` (#2612–2805): FW卸载速率

---

### 第 2701–3000 条：速率dump续

| 行号 | 函数 | 类型 | 说明 |
|------|------|------|------|
| (续) | `traversal_func_dump_entry_associated_to_bss()` | 全局导出 | OFDM/CCK速率映射FW offload |
| 2847–2877 | `traversal_func_dump_entry_psm_by_aid()` | 全局导出 | PSM调试遍历 |
| 2879–3159 | `traversal_func_dump_entry_rate_by_aid()` | 全局导出 | 速率调试遍历(~280行，与上面结构相同) |

**条件编译分支（2701–3000）：**
- `DOT11_VHT_AC` (#2685–2694, #2702–2716): VHT NSS格式
- `DOT11_N_SUPPORT` (#2718–2729): HT格式
- `RACTRL_FW_OFFLOAD_SUPPORT` (#2892–3117): FW卸载

---

### 第 3001–3300 行：entrytb_traversal + seq_ctrl + MLO同步

| 行号 | 函数 | 类型 | 说明 |
|------|------|------|------|
| 3161–3186 | `entrytb_traversal()` | 全局导出 | MAC表遍历接口(回调模式) |
| 3188–3209 | `seq_ctrl_init()` | 全局导出 | 序列号控制器初始化 |
| 3212–3229 | `entry_sync_apps()` | static | MLO APSD同步 |
| 3231–3274 | `entry_sync_wmm()` | static | MLO WMM同步 |
| 3276–3297 | `entry_sync_sst()` | static | MLO SST同步 |
| 3299–3323 | `entry_sync_af()` | static | MLO AMPDU因子同步 |

**条件编译分支（3001–3300）：**
- `SW_CONNECT_SUPPORT` (#3196–3198): RX序列号
- `DOT11_EHT_BE` (#3211): 整个MLO同步部分

---

### 第 3301–3600 行：MLO同步全部回调

| 行号 | 函数 | 类型 | 说明 |
|------|------|------|------|
| 3325–3355 | `entry_sync_ht()` | static | MLO HT能力同步 |
| 3357–3398 | `entry_sync_he()` | static | MLO HE能力同步(80/160/80+80) |
| 3400–3477 | `entry_sync_eht()` | static | MLO EHT能力同步 | 
| 3479–3513 | `entry_sync_vht()` | static | MLO VHT能力同步 |
| 3515–3538 | `entry_sync_sr()` | static | MLO SR同步 |
| 3540–3566 | `entry_sync_mu_edca()` | static | MLO MU-EDCA同步 |
| 3568–3591 | `entry_sync_amsdu()` | static | MLO A-MSDU同步 |
| 3593–3648 | `_entrytb_mlo_sync()` | static | MLO同步调度器(switch main_cat) |
| 3650–3668 | `entrytb_mlo_sync()` | 全局导出 | MLO同步入口(串行调用10个子同步) |

**条件编译分支（3301–3600）：**
- `DOT11_HE_AX` (#3311–3313): HE AMPDU扩展
- `DOT11_EHT_BE`: 整个MLO同步段

---

### 第 3601–3900 行：MLD条目管理

| 行号 | 函数 | 类型 | 说明 |
|------|------|------|------|
| 3670–3675 | `mld_entry_ctrl_get()` | 全局导出 | MLD控制块单例 |
| 3677–3686 | `mld_entry_ext_get_by_idx()` | 全局导出 | MLD扩展条目 |
| 3688–3700 | `mld_entry_ext_init()` | 全局导出 | MLD扩展初始化 |
| 3702–3720 | `mld_entry_ext_get()` | 全局导出 | MLD扩展获取 |
| 3722–3731 | `mld_entry_init()` | 全局导出 | MLD系统初始化(哈希表) |
| 3733–3750 | `mld_entry_exit()` | 全局导出 | MLD系统退出 |
| 3752–3767 | `get_mld_entry_by_mac()` | 全局导出 | MAC查找MLD条目 |
| 3769–3778 | `create_mld_entry()` | 全局导出 | 创建MLD条目 |
| 3780–3833 | `update_mld_entry()` | 全局导出 | 更新MLD条目(setup/link) |
| 3835–3848 | `update_link_mld_entry()` | 全局导出 | 更新MLD链接指针 |
| 3850–3855 | `remove_link_mld_entry()` | 全局导出 | 移除MLD链接 |
| 3858–3907 | `update_mld_entry_apcli()` | 全局导出 | APCLI MLO更新 |

**关键有源码（3601–3900）：**
- `rcu_read_lock/unlock`, `spin_lock_bh/unlock`, `hlist_*`, `rcu_*_pointer`, `mt_call_rcu`

---

### 第 3901–4355 行：MLO + 硬件初始化/反初始化

| 行号 | 函数 | 类型 | 说明 |
|------|------|------|------|
| 3909–3914 | `free_mld_entry()` | 全局导出 | RCU回调释放 |
| 3916–3944 | `mld_update_roaming_entry()` | 全局导出 | MLO漫游更新 |
| 3946–3986 | `mld_entry_fill_fields()` | 全局导出 | MLD字段填充 |
| 3988–4017 | `mld_entry_link_select()` | 全局导出 | MLD链路选择(由MacTableLookupForTx调用) |
| 4029–4074 | `is_mld_link_entry_on_traffic()` | 全局导出 | MLO链路流量检查 |
| 4076–4103 | `mld_entry_match_to_source_addr()` | 全局导出 | MLO源地址匹配 |
| 4105–4120 | `MacTableAuthReqClearMloEntry()` | 全局导出 | MLO认证清理 |
| 4124–4168 | `check_mld_link_entry_per_times()` | 全局导出(EAP_STATS) | MLD链路错误率检查 |
| 4171–4189 | `entry_del_hw_ppe_entry()` | 全局导出 | 硬件PPE条目删除 → `ppe_del_entry_by_mac()` |
| 4190–4194 | `entry_get()` | INLINE | MAC条目数组访问 |
| 4196–4200 | `entry_addr_get()` | INLINE | MAC地址获取 |
| 4202–4206 | `entry_wdev_get()` | INLINE | wdev获取 |
| 4208–4212 | `entry_func_tb_idx_get()` | INLINE | func索引获取 |
| 4214–4218 | `tr_entry_get()` | INLINE | TR条目获取 |
| 4220–4251 | `entry_table_init()` | 全局导出 | 条目表初始化 → `vmalloc()`, `os_zero_mem()` |
| 4253–4263 | `entry_table_deinit()` | 全局导出 | 条目表反初始化 → `vfree()` |
| 4265–4333 | `pause_bitmap_init()` | 全局导出 | 暂停位图初始化(AC/TWT) |
| 4335–4355 | `pause_bitmap_deinit()` | 全局导出 | 暂停位图反初始化 |

**条件编译分支（3901–4355）：**
- `A4_CONN` (#3937–3939): A4代理
- `DOT11_EHT_BE` (#4169): 整个MLO段
- `EAP_STATS_SUPPORT` (#4123–4168): EAP统计
- `WHNAT_SUPPORT`/`CONFIG_FAST_NAT_SUPPORT` (#4180–4184): PPE硬件NAT
- `TCSUPPORT_RA_HWNAT` (#4185–4188): Ralink硬件NAT
- `DOT11_EHT_BE` (#4227–4230, #4235–4237): MLD扩展内存
- `DOT11_HE_AX`/`WIFI_TWT_SUPPORT` (#4055–4062): TWT

---

## 外部函数调用链（闭源/内核边界）

### 按调用频率排列

| 外部符号 | 类型 | 调用处 | 模块归属 |
|----------|------|--------|----------|
| `tr_entry_get()` | INLINE | 文件内4190 | 本文件定义 |
| `entry_get()` | INLINE | 文件内4190 | 本文件定义 |
| `NdisAcquireSpinLock` / `NdisReleaseSpinLock` | 内核锁 | 多处 | **rt_config.h (MTK抽象层)** |
| `NdisAllocateSpinLock` / `NdisFreeSpinLock` | 内核锁 | 多处 | **rt_config.h (MTK抽象层)** |
| `NdisMoveMemory` | memcpy封装 | 多处 | **rt_config.h (MTK抽象层)** |
| `NdisZeroMemory` | memset封装 | 多处 | **rt_config.h (MTK抽象层)** |
| `NdisCopyMemory` | memcpy封装 | 多处 | **rt_config.h (MTK抽象层)** |
| `NdisGetSystemUpTime` | 时间函数 | 1处 | **rt_config.h (MTK抽象层)** |
| `MTWF_PRINT` / `MTWF_DBG` | 日志宏 | 全文件 | **rt_config.h (MTK抽象层)** |
| `os_alloc_mem` / `os_free_mem` | 内存分配 | 多处 | **rt_config.h (MTK抽象层)** |
| `os_zero_mem` / `os_move_mem` | 内存操作 | 多处 | **rt_config.h (MTK抽象层)** |
| `vmalloc` / `vfree` | Linux内核 | 多处 | **Linux内核API** |
| `kfree` | Linux内核 | 1处 | **Linux内核API** |
| `dump_stack` | Linux内核 | 1处 | **Linux内核API** |
| `spin_lock_bh` / `spin_unlock_bh` | Linux内核 | 多处 | **Linux内核API** |
| `rcu_read_lock` / `rcu_read_unlock` | Linux内核 | 多处 | **Linux内核API** |
| `mt_rcu_read_lock` / `mt_rcu_read_unlock` | MTK RCU容器 | 多处 | **MTK闭源抽象** |
| `mt_call_rcu` | MTK RCU | 多处 | **MTK闭源抽象** |
| `rcu_dereference` / `rcu_assign_pointer` | Linux RCU | 多处 | **Linux内核API** |
| `hlist_*` | Linux链表 | 多处 | **Linux内核API** |
| `HcAcquireUcastWcid` / `HcReleaseUcastWcid` | HC模块 | 2处 | **MTK闭源: host_control** |
| `hc_get_chip_cap` / `hc_get_chip_dbg` | HC模块 | 多处 | **MTK闭源: host_control** |
| `HcGetBandByWdev` | HC模块 | 1处 | **MTK闭源: host_control** |
| `PD_GET_*` | device抽象层 | 多处 | **MTK闭源: physical_device** |
| `qm_ops->sta_dump_queue` | QM ops | 1处 | **MTK闭源: queue_manager** |
| `get_starec_by_wcid` / `del_starec` | STA记录 | 1处 | **MTK有源码** |
| `ba_session_tear_down_all` | BA会话 | 2处 | **MTK闭源: BA mgmt** |
| `wdev_do_disconn_act` | wdev断开 | 2处 | **MTK闭源: wdev** |
| `twt_resource_release_at_link_down` | TWT | 1处 | **MTK闭源: TWT** |
| `InitializeQueueHeader` | 队列初始化 | 多处 | **MTK抽象层** |
| `RTMP_SET_STA_DWRR` | DWRR | 多处 | **MTK闭源: QoS调度** |
| `RTMPInitTimer` / `RTMPCancelTimer` / `RTMPReleaseTimer` | 定时器 | 多处 | **MTK闭源: timer** |
| `GET_TIMER_FUNCTION` | 定时器回调 | 多处 | **MTK闭源: timer** |
| `MlmeAllocateMemory` / `MlmeFreeMemory` | MLME内存 | 2处 | **MTK闭源: mlme** |
| `MiniportMMRequest` / `MakeOutgoingFrame` | 管理帧发送 | 2处 | **MTK闭源: mgmt_tx** |
| `MgtMacHeaderInit` | 管理帧头部 | 2处 | **MTK闭源: mgmt** |
| `RtmusecDelay` | 微秒延时 | 2处 | **MTK闭源/内核** |
| `ht_mode_adjust` / `vht_mode_adjust` / `he_mode_adjust` / `eht_mode_adjust` | 速率调整 | 多处 | **MTK闭源: rate_adapt** |
| `eht_update_peer_caps` / `update_peer_he_caps` / `update_peer_he_operation` | 能力更新 | 多处 | **MTK闭源: capability** |
| `set_sta_ht_cap` / `set_vht_cap` | 能力设置 | 多处 | **MTK闭源: capability** |
| `seq_ctrl_init` | 本文件定义 | 本文件 | 本文件 |
| `get_mld_entry_by_mac` | 本文件定义 | 本文件 | 本文件 |
| `create_mld_entry` / `free_mld_entry` | 本文件定义 | 本文件 | 本文件 |
| `CFG80211_ApStaDelSendEvent` | cfg80211 | 1处 | **MTK闭源: cfg80211** |
| `wlan_operate_get_unsolicit_tx_mode` | wlan操作 | 1处 | **MTK有源码: wlan_ops** |
| `RtmpOSWrielessEventSend` | 无线事件 | 2处 | **MTK闭源: event** |
| `OsTrace` | 追踪 | 多处 | **MTK闭源: trace** |
| `physical_device_workq_add_job` | 工作队列 | 1处 | **MTK闭源: workqueue** |
| `ppe_del_entry_by_mac` (函数指针) | PPE NAT | 1处 | **外部: hw_nat** |
| `ra_sw_nat_hook_clean_entry_by_mac` (函数指针) | Ralink NAT | 1处 | **外部: ra_nat** |

---

## 条件编译宏全集

| 宏名 | 行号 | 用途 |
|------|------|------|
| `VOW_SUPPORT` | 28, 334, 933, 1266 | Vow语音QoS |
| `DOT11_EHT_BE` | 106, 485, 507, 743, 773, 1367, 1427, 1556, 1597, 1986, 2517, 3211, 4169, 4227, 4235 | Wi-Fi 7 EHT/BE/MLO |
| `SW_CONNECT_SUPPORT` | 116, 132, 149, 190, 906, 1842, 3196 | 软件连接 |
| `MT_MAC` | 234, 314, 706, 797, 800 | MediaTek MAC平台 |
| `CONFIG_6G_SUPPORT` | 347, 371 | 6 GHz 频段 |
| `DOT11_VHT_AC` | 406, 426, 438, 451, 454, 721, 1811, 2274, 2685, 2702, 2811, 2995, 3014, 3123 | Wi-Fi 5 VHT/AC |
| `G_BAND_256QAM` | 457 | 2.4G 256QAM |
| `CONFIG_STA_SUPPORT` | 611, 878, 984, 1100, 1495, 1520, 1628, 2306 | STA模式 |
| `DOT11_N_SUPPORT` | 672, 698, 2008, 2272, 2718, 3031 | Wi-Fi 4 HT/N |
| `TXBF_SUPPORT` | 644, 706, 797 | TxBF发射波束赋形 |
| `DOT11_HE_AX` | 735, 762, 1507, 3311, 4055 | Wi-Fi 6 HE/AX |
| `MFB_SUPPORT` | 783 | MFB反馈 |
| `HTC_DECRYPT_IOT` | 826 | HTC解密兼容 |
| `DOT1X_SUPPORT` | 862, 1771 | 802.1X认证 |
| `RT_CFG80211_SUPPORT` | 888, 1041, 1650, 1828, 1929 | cfg80211支持 |
| `QOS_R1` | 893, 1694 | QOS R1 |
| `MSCS_PROPRIETARY` | 894, 1052, 1695 | MSCS私有 |
| `DOT11W_PMF_SUPPORT` | 899, 1046, 1836 | PMF管理帧保护 |
| `CONFIG_LINUX_CRYPTO` | 907, 1843 | Linux加密API |
| `CONFIG_FAST_NAT_SUPPORT` | 1028, 4179 | 快速NAT |
| `PRE_CFG_SUPPORT` | 1033, 1675, 1743 | 预配置 |
| `CUSTOMISED_MGMT_TRANS_SUPPORT` | 1036, 1761 | 自定义管理帧 |
| `WDS_SUPPORT` | 1074, 1175 | WDS |
| `IGMP_SNOOP_SUPPORT` | 1091, 1787 | IGMP监听 |
| `CONFIG_MAP_SUPPORT` | 1095, 1578, 1713, 1953 | MAP协议 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | 1086, 2576, 2612, 2892 | FW速率控制卸载 |
| `WH_EVENT_NOTIFIER` | 1282, 1874 | WH事件通知 |
| `ROAMING_ENHANCE_SUPPORT` | 1286 | 漫游增强 |
| `APCLI_SUPPORT` | 1136, 1288 | APCLI接口 |
| `MAC_REPEATER_SUPPORT` | 1137, 1729, 1799, 1822, 2314 | MAC中继器 |
| `AIR_MONITOR` | 1293 | 空口监控 |
| `CONFIG_ATE` | 1302 | ATE测试模式 |
| `UAPSD_SUPPORT` | 1319, 1817 | U-APSD |
| `WSC_AP_SUPPORT` | 1337, 1376, 1852, 2103, 2231 | WSC |
| `MTFWD` | 1384, 1658, 1726 | MTK转发 |
| `DABS_QOS` | 1691 | DABS QoS |
| `BAND_STEERING` | 1706 | 频段引导 |
| `MWDS` | 1710 | Mesh WDS |
| `A4_CONN` | 1713, 2027, 3937 | A4连接(802.11) |
| `MTK_MLO_MAP_SUPPORT` | 1715 | MLO MAP |
| `CONFIG_DOT11V_WNM` | 1749 | 802.11v WNM |
| `CONFIG_PROXY_ARP` | 1749 | 代理ARP |
| `CONFIG_HOTSPOT_R2` | 1756, 2582, 2898 | Hotspot 2.0 |
| `CLIENT_WDS` | 1765 | 客户端WDS |
| `RADIUS_ACCOUNTING_SUPPORT` | 1776 | RADIUS记账 |
| `OCE_FILS_SUPPORT` | 1779 | OCE FILS |
| `CCN67_BS_SUPPORT` | 1261, 1795 | CCN67广播 |
| `WIFI_DIAG` | 2164 | Wi-Fi诊断 |
| `CONN_FAIL_EVENT` | 2169 | 连接失败事件 |
| `MAP_R2` | 2177 | MAP R2 |
| `MBO_SUPPORT` | 1653, 1886, 1943 | MBO |
| `WAPP_SUPPORT` | 1650, 1883, 1952 | WAPP |
| `R1KH_HARD_RETRY` | 1981 | 11r硬重试 |
| `GREENAP_SUPPORT` | 1990 | Green AP |
| `CONFIG_VLAN_GTK_SUPPORT` | 1995 | VLAN GTK |
| `DOT11V_MBSSID_SUPPORT` | 2461 | 11v多BSSID |
| `EAP_STATS_SUPPORT` | 4123 | EAP统计 |
| `WHNAT_SUPPORT` | 4179 | WH NAT |
| `TCSUPPORT_RA_HWNAT` | 4185 | Ralink HW NAT |
| `WIFI_TWT_SUPPORT` | 1508, 4055 | TWT |
| `NEW_WOW_SUPPORT` / `MT_WOW_SUPPORT` | 1527 | WoWLAN |
| `VOW_FEATURE_BWCG` | 333, 962, 1275 | VOW带宽控制组 |

---

## 调用链分层图

```
[Linux内核]
  ├─ vmalloc/vfree/kfree/dump_stack
  ├─ spin_lock_bh/spin_unlock_bh
  ├─ hlist_* / rcu_* / mt_call_rcu
  ├─ ppe_del_entry_by_mac (外部钩子)
  └─ ra_sw_nat_hook_clean_entry_by_mac (外部钩子)
        │
[MTK抽象层: rt_config.h]
  ├─ Ndis* (锁/内存/时间)
  ├─ MTWF_PRINT/MTWF_DBG (日志)
  ├─ os_alloc/os_free/os_zero/os_move (内存)
  └─ InitializeQueueHeader
        │
[MTK有源码模块]
  ├─ host_control: HcAcquireUcastWcid, hc_get_chip_cap, HcGetBandByWdev
  ├─ physical_device: PD_GET_* (QM_OPS/CHIP_CAP/HW_WTBL/BAND/DRR/WHNAT)
  ├─ sta_rec: get_starec_by_wcid, del_starec
  ├─ ba_session: ba_session_tear_down_all
  ├─ wdev: wdev_do_disconn_act
  ├─ twt: twt_resource_release_at_link_down
  ├─ rate_adapt: ht_mode_adjust, vht_mode_adjust, he_mode_adjust, eht_mode_adjust
  ├─ capability: eht_update_peer_caps, update_peer_he_caps, set_vht_cap, set_sta_ht_cap
  ├─ cfg80211: CFG80211_ApStaDelSendEvent
  ├─ mlme: MlmeAllocateMemory/MlmeFreeMemory
  ├─ mgmt_tx: MiniportMMRequest, MakeOutgoingFrame, MgtMacHeaderInit
  ├─ qm: qm_ops->sta_dump_queue
  ├─ timer: RTMPInitTimer, RTMPCancelTimer
  ├─ event: RtmpOSWrielessEventSend
  ├─ workqueue: physical_device_workq_add_job
  ├─ wlan_ops: wlan_operate_get_unsolicit_tx_mode, wlan_operate_get_tx_stream
  └─ trace: OS_TRACE
        │
[本文件 mgmt_entrytb.c]
  ├── AID管理 (aid_is_assigned/set/clear/dump, entrytb_aid_bitmap_*)
  ├── TR表操作 (TRTableEntryDump/ResetEntry/InsertEntry/InsertMcastEntry)
  ├── MAC表查找 (MacTableLookup/ForTx/2, mac_entry_lookup, sta_mac_entry_lookup)
  ├── MAC条目CRUD
  │   ├── MacTableInsertEntry (~440行, 核心插入)
  │   ├── MacTableDeleteEntry / _MacTableDeleteEntry (~400行, 核心删除)
  │   ├── MacTableResetEntry (重置)
  │   └── MacTableResetWdev / MacTableReset (批量重置)
  ├── STA更新 (StaUpdateMacTableEntry ~240行)
  ├── VOW (vow_set_bss_group)
  ├── MLO同步框架 (entrytb_mlo_sync → _entrytb_mlo_sync → 10个entry_sync_*)
  ├── MLD条目管理 (create/update/remove/get mld_entry, mld_entry_*)
  ├── 遍历函数 (entrytb_traversal + 4个traversal_func_*)
  ├── 硬件初始化 (entry_table_init/deinit, pause_bitmap_init/deinit)
  └── INLINE访问器 (entry_get, tr_entry_get, entry_addr_get, entry_wdev_get, entry_func_tb_idx_get)
```

---

## 文件架构总览

| 段 | 行范围 | 行数 | 核心逻辑 |
|----|--------|------|----------|
| AID位图 | 31–85 | 55 | STA关联ID位图管理 |
| TR表调试/重置/插入 | 87–342 | 256 | 传输记录(TR)表操作 |
| MCast管理 | 344–379 | 36 | 组播条目管理 |
| MAC表PHY/RA配置 | 382–478 | 97 | 物理层/速率能力设置 |
| MAC表查找 | 480–609 | 130 | 哈希链查找(3种变体) |
| STA MAC表更新 | 611–877 | 267 | STA条目全能力更新(**含有源码最多**) |
| MAC表重置/插入/VOW | 881–1410 | 530 | **核心插入路径(~440行)** |
| MAC表哈希删除 | 1412–1484 | 73 | 哈希链删除 |
| MAC表条目删除 | 1493–2031 | 539 | **核心删除路径(~540行)** |
| MAC表批量重置 | 2041–2268 | 228 | 全表/按wdev重置 |
| HT/VHT/STA辅助 | 2270–2414 | 145 | 配置获取、查找辅助 |
| AID分配系统 | 2416–2550 | 135 | AID分配/释放/预留 |
| 调试遍历函数 | 2552–3159 | 608 | 4个遍历函数(速率/PSM/AID/BSS) |
| 遍历引擎+seq_ctrl | 3161–3209 | 49 | 遍历引擎+序列号初始化 |
| MLO同步框架 | 3211–3668 | 458 | 11个entry_sync_* + 调度器 |
| MLD条目管理 | 3670–4168 | 499 | MLD生命周期管理 |
| 硬件接口+INLINE | 4171–4355 | 185 | 硬件NAT/INLINE访问器/初始化 |

---

## 关键发现

1. **没有隐藏的SAE/AKM握手代码**：SAE握手不在本文件中，通过与`wdev_do_disconn_act()`、`DOT1X_InternalCmdAction()`等有源码函数交互实现。

2. **MLO代码集中但gated**：所有MLO相关代码在`DOT11_EHT_BE`宏保护下(行106–4169)，约占文件25%的代码量，有独立的同步框架(`entrytb_mlo_sync` → 10个`entry_sync_*`回调)。

3. **有源码最密集在`StaUpdateMacTableEntry()`(635–877)**：该函数是外部调用的最高密度点，调用了约15个不同的有源码模块函数(ht/vht/he/eht模式调整、TxBF、速率控制)。

4. **条件编译规模**: 共检测到**>80个**不同的条件编译宏，覆盖Wi-Fi 4/5/6/7、Mesh、MAP、VoW、WSC、PMF、TWT、PPE NAT等特性。

5. **直接硬件NAT钩子**: `entry_del_hw_ppe_entry()`(4171)通过函数指针`ppe_del_entry_by_mac`和`ra_sw_nat_hook_clean_entry_by_mac`与外部硬件NAT模块交互，这两个可以是空指针(无需NAT时安全)。

6. **内核RCU使用**: MLO路径大量使用RCU原语(`mt_rcu_read_lock`/`rcu_dereference`/`rcu_assign_pointer`/`hlist_*`)，与主线内核RCU机制一致但经MTK封装。
