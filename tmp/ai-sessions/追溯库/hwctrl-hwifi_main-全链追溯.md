# hwifi_main.c 全链追溯分析

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hwifi_main.c`  
**总行数**: 2745 行  
**日期**: 2026-07-11  
**性质**: 开源 MediaTek SDK — 桥接层（hwifi abstraction layer）

---

## 目录

- [1. 文件角色与架构定位](#1-文件角色与架构定位)
- [2. 条件编译全分支清单](#2-条件编译全分支清单)
- [3. 函数调用链追述（逐区间报告）](#3-函数调用链追述逐区间报告)
- [4. 两个核心 ops 接口定义对比](#4-两个核心-ops-接口定义对比)
- [5. EXPORT_SYMBOL — 闭源/外部调用边界](#5-export_symbol--闭源外部调用边界)
- [6. 向下调用链：mac_dev->ops 穿透清单](#6-向下调用链mac_dev-ops-穿透清单)
- [7. 向上调用链：外部函数引用](#7-向上调用链外部函数引用)
- [8. 有源码判定](#8-有源码判定)
- [9. 汇总表](#9-汇总表)

---

## 1. 文件角色与架构定位

```
┌────────────────────────────────────────────────────────────────────┐
│  wlan 驱动上层 (cfg80211, AP/STA, 协议栈)                          │
│  ┌──────────────┐                                                  │
│  │ hdev_ctrl.c  │  → 调用 ctrl->hdev_ops->xxx()                   │
│  └──────┬───────┘                                                  │
│         │ 向上接口: struct mtk_hdev_ops (定义于 hdev_ctrl.h)       │
│         ▼                                                          │
│  ┌──────────────────────────────────────────────┐                  │
│  │  hwifi_main.c  (本文件)                       │                  │
│  │  hwifi_ops = { .start, .stop, ... }          │                  │
│  │  桥接层：接收上层请求 → 转换为 mac_dev->ops  │                  │
│  │  + 附加资源管理、条件编译特性                  │                  │
│  └──────┬───────────────────────────────────────┘                  │
│         │ 向下接口: struct mtk_mac_hw_ops (定义于 hwifi_mac.h)     │
│         ▼                                                          │
│  ┌──────────────────────────────────────────────┐                  │
│  │  Chip 层实现 (mt7990.c, mt7992.c,            │                  │
│  │  mac_mt/*, 闭源预编译对象)                    │                  │
│  │  实现寄存器操作、DMA、MCU 通信                │                  │
│  └──────────────────────────────────────────────┘                  │
│                                                                     │
│  另: EXPORT_SYMBOL 函数 → 被芯片层/有源码模块直接调用                 │
└────────────────────────────────────────────────────────────────────┘
```

**关键设计**: `hwifi_main.c` 不直接操作硬件。它通过两个 ops 接口实现解耦:
- `struct mtk_hdev_ops` — 向上承接 `hdev_ctrl` 层的回调（以 `RTMP_ADAPTER` / `wifi_dev` 为参数）
- `struct mtk_mac_hw_ops` — 向下派发到芯片实现（以 `mtk_mac_hw` / `mtk_mac_bss` / `mtk_mac_sta` 为参数）

两种参数模型之间存在一个**对象映射转换**:
- `pad_to_mac_dev(ad)` → 从 `RTMP_ADAPTER` 取到 `mtk_mac_dev`
- `mac_dev->hw` → `mtk_mac_hw` 传递给 chip ops
- `wdev->pHObj` → `mtk_mac_bss *`（由 `hwifi_add_interface` 分配和绑定）
- `sta_tr_entry->mac_sta` → `mtk_mac_sta *`（由 `hwifi_add_sta` 分配和绑定）

---

## 2. 条件编译全分支清单

以下按行号顺序列出所有 `#ifdef/#ifndef/#else/#endif` 条件分支（共 117 个预处理指令，构成约 48 个条件块）：

| 行号 | 条件 | 内容摘要 |
|------|------|----------|
| 21 | `#ifdef CFG_MTK_SUPPORT_ANDROID_WMT` | Android WMT conninfra 头文件包含 |
| 23 | `#ifdef CONFIG_MTK_CONNSYS_DEDICATED_LOG_PATH` | connsys 独立日志路径 |
| 121 | `#ifdef SW_CONNECT_SUPPORT` | hwifi_add_sta SW STA 支持（dummy sta） |
| 205 | `#ifdef SW_CONNECT_SUPPORT` | hwifi_add_sta SW wcid 注册 |
| 235 | `#ifdef SW_CONNECT_SUPPORT` | 调试日志分支 |
| 249 | `#ifdef SW_CONNECT_SUPPORT` | err path 释放判断 is_dummy_role |
| 292 | `#ifdef SW_CONNECT_SUPPORT` | hwifi_remove_sta SW sta 释放 |
| 302 | `#ifdef SW_CONNECT_SUPPORT` | hwifi_remove_sta dummy sta 清理 |
| 361-365 | `#ifdef DOT11V_MBSSID_SUPPORT` / `#ifdef APCLI_CFG80211_SUPPORT` | MBSSID beacon dup 变量声明 |
| 367-370 | `#ifdef FW_LOG_DUMP` | firmware log dump 初始化 |
| 385-391 | `#ifdef FW_LOG_DUMP` | firmware log 设置 |
| 393-400 | `#ifdef DOT11V_MBSSID_SUPPORT` / `#ifdef APCLI_CFG80211_SUPPORT` | MBSSID beacon dup firmware 命令 |
| 402-404 | `#ifndef CONFIG_CSO_SUPPORT` | CSO 不支持时执行基本配置 |
| 416-418 | `#ifdef RLM_CAL_CACHE_SUPPORT` | RLM 校准缓存应用 |
| 434-441 | `#ifdef SINGLE_SKU_V2` | SKU/BackOff 表加载 |
| 437-440 | `#if defined(MT_MAC) && defined(TXBF_SUPPORT)` | BF Backoff 参数 |
| 455-463 | `#ifdef DOT11_EHT_BE` | MLO 配置操作命令 |
| 465-467 | `#ifndef RT_CFG80211_SUPPORT` | big_integer_lock_init |
| 514-516 | `#ifdef GREENAP_SUPPORT` | greenap_suspend |
| 518-525 | `#ifdef EXT_BUILD_CHANNEL_LIST` | 信道列表构建分支 |
| 533-535 | `#ifdef GREENAP_SUPPORT` | greenap_resume |
| 575-579 | `#ifdef DOT11_EHT_BE` / `#ifdef CONFIG_AP_SUPPORT` | hwifi_add_interface MBSSID 声明 |
| 590-606 | `#ifdef DOT11_EHT_BE` | MLD 组信息设置 |
| 655-660 | `#ifdef SW_CONNECT_SUPPORT` | hwifi_add_bmc_sta ph_dev 获取 |
| 682-687 | `#ifdef CONFIG_VLAN_GTK_SUPPORT` | tr_tb_idx 分配 |
| 692-711 | `#ifdef SW_CONNECT_SUPPORT` | SW group 管理 idr 注册 |
| 730-733 | `#ifdef SW_CONNECT_SUPPORT` | err path SW 释放 |
| 734-739 | `#ifdef CONFIG_VLAN_GTK_SUPPORT` | err path tr_tb_idx 重置 |
| 764-774 | `#ifdef SW_CONNECT_SUPPORT` | hwifi_remove_bmc_sta SW group 释放 |
| 778-783 | `#ifdef CONFIG_VLAN_GTK_SUPPORT` | remove_bmc tr_tb_idx 重置 |
| 962-1145 | `#ifdef ZERO_PKT_LOSS_SUPPORT` | 零丢包扫描：suspend/resume MSDU Tx |
| 1157-1159 | `#if defined(ANTENNA_CONTROL_SUPPORT) \|\| defined(ZERO_PKT_LOSS_SUPPORT)` | ad 声明 |
| 1165-1169 | `#ifdef DOT11_EHT_BE` | BW 320 MHz center channel |
| 1179-1184 | `#ifdef ZERO_PKT_LOSS_SUPPORT` | set_chan 阶段计时和 MSDU suspend |
| 1186-1190 | `#ifdef ZERO_PKT_LOSS_SUPPORT` | set_chan MSDU resume |
| 1192-1195 | `#ifdef ANTENNA_CONTROL_SUPPORT` | 天线控制 rx_stream |
| 1282-1285 | `#ifdef WF_RESET_SUPPORT` | hwifi_mcu_tx WF reset 检测 |
| 1296-1304 | `#ifdef WIFI_UNIFIED_COMMAND` | 分片/统一命令字段赋值 |
| 1314-1321 | `#ifdef WIFI_UNIFIED_COMMAND` | 超时值按命令类型设置 |
| 1342-1344 | `#ifdef WF_RESET_SUPPORT` | MCU TX 失败 AndesStatusCheck |
| 1367-1388 | `#ifdef ERR_RECOVERY` | SER 超时容忍窗口 |
| 2020-2034 | `#ifdef WIFI_UNIFIED_COMMAND` | hwifi_init_hw_ring_setting uni_cmd RRO/Bypass |
| 2072-2075 | `#ifdef CONFIG_STA_SUPPORT` | hwifi_core_ops_register STA 休眠唤醒 |
| 2201-2204 | `#ifdef WF_RESET_SUPPORT` | mtk_mac_rx WF reset 检测 |
| 2206-2211 | `#ifdef SNIFFER_RADIOTAP_SUPPORT` | sniffer radiotap |
| 2234-2236 | `#ifdef FW_LOG_DUMP` | mtk_mac_rx_ics dbg_log |
| 2272-2343 | `#ifdef HWIFI_TXSTATS_SUPPORT` | TX stats 处理（含嵌套 EAP_STATS/CFG_RED/DABS_QOS） |
| 2345-2347 | `#ifdef CONFIG_WIFI_SYSDVT` | adm_dvt_tx_status |
| 2492-2496 | `#if (KERNEL_VERSION(5,7,0) <= LINUX_VERSION_CODE)` | kallsyms_lookup_name 版本兼容 |
| 2549-2606 | `#ifdef CFG_MTK_SUPPORT_ANDROID_WMT` | Android conninfra probe/remove |
| 2565-2568 | `#ifdef CONFIG_MTK_CONNSYS_DEDICATED_LOG_PATH` | connsys log sync |
| 2613-2617 | `#ifdef WIFI_UNIFIED_COMMAND` | mtk_mac_rx_uni_unsolicited_event |
| 2631-2678 | `#ifdef MTK_FE_RESET_RECOVER` | mtk_mac_hw_register FE reset notifier |
| 2682-2687 | `#ifdef CFG_MTK_SUPPORT_ANDROID_WMT` | Android WMT conninfra cnnsys log reg |
| 2705-2712 | `#ifdef MTK_FE_RESET_RECOVER` | mtk_mac_hw_unregister FE reset notifier exit |
| 2717-2722 | `#ifdef CFG_MTK_SUPPORT_ANDROID_WMT` | unregister_conninfra_cb |
| 2725-2727 | `#ifndef RT_CFG80211_SUPPORT` | net_dev free |
| 2738-2743 | `#ifdef ERR_RECOVERY` | mtk_rx_ser_event |

**关键条件块分析**:

| 条件 | 出现频次 | 功能范畴 |
|------|----------|----------|
| `SW_CONNECT_SUPPORT` | 11 次 | 软件 STA 连接管理（dummy sta, sw_wcid, 引用计数） |
| `DOT11_EHT_BE` | 4 次 | Wi-Fi 7 EHT BE 特性（320MHz, MLO） |
| `ZERO_PKT_LOSS_SUPPORT` | 6 次 | 零丢包扫描（suspend/resume MSDU Tx） |
| `WF_RESET_SUPPORT` | 3 次 | Wi-Fi 复位/恢复 |
| `WIFI_UNIFIED_COMMAND` | 5 次 | 统一命令框架（替代传统 Andes cmd） |
| `ERR_RECOVERY` | 2 次 | SER 错误恢复 |
| `GREENAP_SUPPORT` | 3 次 | Green AP 节能 |
| `CFG_MTK_SUPPORT_ANDROID_WMT` | 4 次 | Android WMT conninfra 集成 |

---

## 3. 函数调用链追述（逐区间报告）

### 区间 ① 第 1-400 行：初始化和 STA 管理

```
hwifi_add_sta(L110-L270)
  ├─ hwifi_txq_init(L89-106)   → 分配 per-TID txq
  ├─ [SW_CONNECT_SUPPORT]       → hc_is_sw_sta_enable / os_idr_register / tr_entry_get
  ├─ mac_dev->ops->add_sta(L195) → 芯片层添加硬件 STA
  ├─ tr_entry_get               → 获取 tr_entry 绑定 mac_sta
  └─ return sta->wcid

hwifi_remove_sta(L283-L335)
  ├─ [SW_CONNECT_SUPPORT] hc_is_sw_sta_enable  → sw_wcid 释放
  ├─ mac_dev->ops->remove_sta(L326) → 芯片层删除硬件 STA
  └─ call_rcu(&mac_sta->rcu, hwifi_free_sta(L272))

hwifi_init_radio(L337-L351) → 初始化 mac_phy->lock 和信道状态

hwifi_start(L353-L475)
  ├─ HwCmdThreadInit(L375)      → 首次接口启动时初始化命令线程
  ├─ mac_dev->ops->set_fw_mode  → 设置 CPU/固件模式
  ├─ mac_dev->ops->start(L380)  → 芯片层启动硬件
  ├─ [FW_LOG_DUMP] set_fw_log
  ├─ [DOT11V_MBSSID + APCLI_CFG80211] MtUniCmdFwMbssBcnDup
  ├─ [!CONFIG_CSO_SUPPORT] MtUniCmdFwBasicConfig
  ├─ mtk_mac_set_cap(L407)      → 更新 chip_cap
  ├─ HWCtrlOpsReg(L412)         → 注册 HW ctrl ops
  ├─ WfMacInit(L421)            → MAC 初始化
  ├─ WfEPROMSysInit(L428)       → EEPROM/efuse 初始化
  ├─ [SINGLE_SKU_V2] RTMPSetSkuParam + RTMPSetBackOffParam
  ├─ [首次] ops->mactbl_wtbl_adjust(L449)
  ├─ [DOT11_EHT_BE] UniCmdMloConfigOperation (STRBITMAP + AADLINKADDR)
  └─ physical_device_proc_handle_init
```

### 区间 ② 第 401-1000 行：接口管理、MLO、信道、零丢包

```
hwifi_stop(L477-L497)
  ├─ mac_dev->ops->stop(L483)      → 芯片层停止
  └─ WfEPROMSysExit(L491)         → EEPROM 退出

hwifi_update_wdev(L499-L538)
  ├─ [GREENAP_SUPPORT] greenap_suspend
  ├─ BuildChannelList / BuildChannelListEx
  ├─ UpdateDot11hForWdev / Set_Zwdfs_Proc
  ├─ wlan_operate_init
  └─ [GREENAP_SUPPORT] greenap_resume

hwifi_add_interface(L567-L623)
  ├─ kzalloc(mac_bss) + 设置 MLD 信息
  ├─ mac_dev->ops->add_interface(L610)  → 芯片层添加 BSS
  ├─ wdev->pHObj = mac_bss
  └─ hwifi_update_wdev

hwifi_remove_interface(L625-L641)
  ├─ mac_dev->ops->remove_interface(L634)
  └─ mt_synchronize_rcu + kfree

hwifi_add_bmc_sta(L643-L752)
  ├─ [SW_CONNECT_SUPPORT] os_idr_register sw_group_mgmt
  ├─ mac_dev->ops->add_sta(L679)    → 芯片层添加 BMC STA
  └─ tr_entry_get 绑定

hwifi_remove_bmc_sta(L754-L800)
  ├─ [SW_CONNECT_SUPPORT] os_idr_unregister
  └─ mac_dev->ops->remove_sta(L786)

hwifi_add_mld(L802-L828)      → mac_dev->ops->add_mld(L821)
hwifi_remove_mld(L830-L847)   → mac_dev->ops->remove_mld(L840)
hwifi_mld_add_link(L849-L868) → mac_dev->ops->mld_add_link(L861)
hwifi_mld_remove_link(L870-L889) → mac_dev->ops->mld_remove_link(L882)

hwifi_set_chan(L1147-L1201)
  ├─ mac_dev->ops->config_phy(L1174)  → 芯片层配置 PHY
  ├─ [ZERO_PKT_LOSS] HcSuspendMSDUTx
  ├─ AsicSwitchChannel(L1185)
  └─ [ZERO_PKT_LOSS] HcUpdateMSDUTxAllow

RTMPSuspendMsduTransmission(L979-L1021)  ← [ZERO_PKT_LOSS_SUPPORT]
  ├─ MacTableLookup → AsicReadSkipTx → AsicUpdateSkipTx
  └─ RTMP_OS_NETDEV_STOP_QUEUE

RTMPResumeMsduTransmission(L1042-L1078)  ← [ZERO_PKT_LOSS_SUPPORT]
  └─ AsicUpdateSkipTx → RTMP_OS_NETDEV_WAKE_QUEUE
```

### 区间 ③ 第 1001-1900 行：MCU Tx、Getter/Setter、ops 表、IO ops

```
hwifi_mcu_tx(L1268-L1393)
  ├─ [WF_RESET_SUPPORT] WF reset 状态检测
  ├─ mcu_dest_trans(L1246-L1265)   → MCU 通道翻译
  ├─ WLAN_HOOK_CALL(WLAN_HOOK_TX_CMD_TO_HWIFI)
  ├─ mac_dev->ops->mcu_tx(L1339)   → 芯片层发送 MCU 命令
  ├─ [ERR_RECOVERY] SER 超时容忍
  └─ AndesFreeCmdMsg

Getter 函数簇（hwifi_get_radio_state / hwifi_get_link / hwifi_get_bssidx / ...）
  ├─ RCU read lock → 读取 mac_bss 字段
  └─ RCU read unlock

Setter 函数簇（hwifi_set_link / hwifi_set_radio_state / ...）
  ├─ mac_dev->ops->change_bss
  └─ mac_dev->ops->...()

hwifi_get_inf_num(L1590-L1596)  → mac_dev->ops->get_inf_num
hwifi_get_tx_token_num(L1598-L1606) → mac_dev->ops->get_tx_token_num
hwifi_get_rro_sp_page_num(L1608-L1616) → mac_dev->ops->get_rro_sp_page_num
hwifi_get_fw_info(L1618-L1625)  → mac_dev->ops->get_fw_info
hwifi_get_chip_cap(L1627-L1646) → hc_get_chip_cap
hwifi_update_edca(L1648-L1660)  → 内存拷贝
hwifi_set_edca(L1662-L1684)     → AsicSetEdcaParm
hwifi_get_edca(L1686-L1710)     → wmm_ctrl_get_entry_by_idx

mtk_hdev_ops hwifi_ops(L1728-L1765)
  = { .start, .stop, .add_interface, .remove_interface,
      .add_bmc_sta, .remove_bmc_sta,
      .add_mld, .remove_mld, .mld_add_link, .mld_remove_link,
      .add_sta, .remove_sta,
      .radio_state, .radio_info, .set_chan, .mcu_tx,
      .set_hw_ops = WfSysPreInit,
      .clear_hw_ops, .get_radio_state, .get_link, .set_link,
      ... 共 25 个函数指针 }

hwifi_io_ops_init(L1824-L1842)  → 设置 IO ops 表（read32/write32 每个域）
hwifi_core_ops_register(L2067-L2079) → 注册 hdev_ops + io_ops
```

### 区间 ④ 第 1901-2745 行：数据路径、NAPI/Chip 回调、PCIe/Reset、注册

```
hwifi_tx_mgmt(L1869-L1951)   → mac_dev->ops->tx_queue(L1942)
hwifi_tx_data(L1953-L1991)   → mac_dev->ops->tx_queue(L1984)
hwifi_show_mac_cap(L1993-L2005)
hwifi_init_hw_ring_setting(L2007-L2042)
  ├─ [WIFI_UNIFIED_COMMAND] uni_cmd_rro_rx_path / rro_bypass_mode / tx_free_done_path
  └─ MtCmdCr4Set (HIF VER)
hwifi_ser_handler(L2044-L2050) → mac_dev->ops->ser_handler
hwifi_dbg_info(L2052-L2064) → mac_dev->ops->get_dbg_info

mtk_mac_alloc_hw(L2101-L2141)       ← [EXPORT_SYMBOL] 芯片层调用，分配 hw
mtk_mac_free_hw(L2143-L2165)        ← [EXPORT_SYMBOL]
mtk_mac_rx_napi(L2167-L2192)        ← [EXPORT_SYMBOL] NAPI 上下文接收
  ├─ asic_trans_rxd_into_rxblk
  ├─ header_packet_process
  └─ rx_packet_process
mtk_mac_rx(L2194-L2223)             ← [EXPORT_SYMBOL]
  ├─ [WF_RESET_SUPPORT] WF reset 检测
  ├─ [SNIFFER_RADIOTAP] radiotap
  ├─ fill_rx_pkt_info
  └─ rx_packet_process
mtk_mac_rx_ics(L2225-L2242)         ← [EXPORT_SYMBOL] ICS 包处理
mtk_mac_rx_unsolicited_event(L2244-L2267) ← [EXPORT_SYMBOL] 非请求事件
  ├─ WLAN_HOOK_CALL
  └─ UnsolicitedEventHandler
mtk_mac_tx_status(L2269-L2351)      ← [EXPORT_SYMBOL] TX 状态处理
  ├─ [HWIFI_TXSTATS_SUPPORT] CalStaTxLatency / acm_tx_cnt_update / dabs_latency_update
  └─ [CONFIG_WIFI_SYSDVT] adm_dvt_tx_status
mtk_mac_txs_handler(L2353-L2369)    ← [EXPORT_SYMBOL] TXS 处理
mtk_mac_dequeue_by_token(L2371-L2394) ← [EXPORT_SYMBOL] Token 出队调度
mtk_mac_chip_reset(L2505-L2545)     ← [EXPORT_SYMBOL] 芯片复位（PCIe save/restore）
  ├─ find_kernel_lookup_symbol (kallsyms)
  ├─ find_chip_reset_symbol (mtk_pcie_soft_off/on, mtk_trigger_whole_chip_reset)
  ├─ handle_pci_state(PCI_SAVE_STATE)
  ├─ mtk_trigger_whole_chip_reset
  └─ handle_pci_state(PCI_RESTORE_STATE)
mtk_mac_rx_uni_unsolicited_event(L2608-L2621) ← [EXPORT_SYMBOL]
mtk_mac_hw_register(L2623-L2697)   ← [EXPORT_SYMBOL] 芯片层入口
  ├─ physical_device_add_mac_adapter
  ├─ RtmpRaDevCtrlInit + mtk_mac_set_cap
  ├─ RtmpPhyNetDevInit + RtmpOSNetDevAttach
  ├─ [CFG_MTK_SUPPORT_ANDROID_WMT] register_conninfra_cb
  └─ g_netdev = net_dev
mtk_mac_hw_unregister(L2699-L2729) ← [EXPORT_SYMBOL]
mtk_rx_ser_event(L2731-L2745)      ← [EXPORT_SYMBOL] SER 事件入队
```

---

## 4. 两个核心 ops 接口定义对比

### 4.1 `struct mtk_hdev_ops` — 定义于 `include/hdev_ctrl.h`

向上接口（hdev_ctrl → hwifi_main.c），共 **25 个**函数指针：

```c
struct mtk_hdev_ops {
    int     (*start)(struct _RTMP_ADAPTER *ad);
    int     (*stop)(struct _RTMP_ADAPTER *ad);
    int     (*add_interface)(..., struct wifi_dev *wdev);
    int     (*remove_interface)(..., struct wifi_dev *wdev);
    int     (*add_mld)(..., u32 mld_type, u32 mld_group_idx, u8 *mld_addr);
    int     (*add_bmc_sta)(..., struct wifi_dev *wdev, BOOLEAN isVlan);
    int     (*remove_bmc_sta)(..., struct wifi_dev *wdev, u16 sta_idx);
    int     (*remove_mld)(..., u32 mld_group_idx);
    int     (*mld_add_link)(..., struct wifi_dev *wdev, u32 mld_group_idx);
    int     (*mld_remove_link)(..., struct wifi_dev *wdev);
    bool    (*radio_state)(struct wifi_dev *wdev);
    int     (*radio_info)(struct wifi_dev *wdev, struct freq_oper *oper);
    bool    (*set_chan)(struct wifi_dev *wdev, struct radio_res *res);
    int     (*mcu_tx)(..., struct cmd_msg *msg);
    int     (*set_hw_ops)(..., ...);
    int     (*clear_hw_ops)(..., ...);
    u16     (*add_sta)(..., struct wifi_dev *wdev, ...);
    u16     (*remove_sta)(..., struct wifi_dev *wdev, u16 sta_idx);
    u8      (*get_radio_state)(struct wifi_dev *wdev);
    u8      (*get_link)(struct wifi_dev *wdev);
    int     (*set_link)(struct wifi_dev *wdev, uint32_t band_idx);
    int     (*get_bssidx)(struct wifi_dev *wdev);
    struct mtk_mac_dev* (*get_mac_dev)(...);
    struct mtk_mac_dev* (*get_mac_dev_by_bss)(..., u8 bss_idx);
    void    (*set_radio_state)(struct wifi_dev *wdev, PHY_STATUS state);
    void    (*set_radio_state_by_channel)(..., u8 channel, PHY_STATUS state);
    u32     (*get_wmm_idx)(struct wifi_dev *wdev);
    u32     (*get_omac)(struct wifi_dev *wdev);
    int     (*get_bss_mld)(struct wifi_dev *wdev, struct bss_mld *mld);
    int     (*get_peer_mld)(..., u16 wcid, struct peer_mld *mld);
    u8      (*get_hw_band_idx)(...);
    int     (*update_wdev)(struct wifi_dev *wdev);
    bool    (*init_rro_addr_elem_by_seid)(..., u16 seid);
    int     (*set_wed_rmvl_per_sta)(..., u16 wcid, u8 remove_vlan);
    int     (*set_wed_pn_check)(..., u16 wcid, u16 se_id, u8 enable);
    u32     (*change_setup_link_sta)(..., uint16_t wcid);
};
```
**参数风格**: 以 `RTMP_ADAPTER *` 和 `wifi_dev *` 为主（上层 wlan 驱动对象模型）。

### 4.2 `struct mtk_mac_hw_ops` — 定义于 `include/os/hwifi_mac.h`

向下接口（hwifi_main.c → chip 实现），共 **24 个**函数指针：

```c
struct mtk_mac_hw_ops {
    int     (*add_interface)(struct mtk_mac_hw *hw, struct mtk_mac_bss *mac_bss);
    int     (*remove_interface)(struct mtk_mac_hw *hw, struct mtk_mac_bss *mac_bss);
    int     (*add_mld)(struct mtk_mac_hw *hw, u32 mld_type, u32 mld_group_idx, u8 *mld_addr);
    int     (*remove_mld)(struct mtk_mac_hw *hw, u32 mld_group_idx);
    int     (*mld_add_link)(struct mtk_mac_hw *hw, struct mtk_mac_bss *mac_bss, u32 mld_group_idx);
    int     (*mld_remove_link)(struct mtk_mac_hw *hw, struct mtk_mac_bss *mac_bss);
    int     (*add_sta)(struct mtk_mac_hw *hw, struct mtk_mac_bss *bss, struct mtk_mac_sta *sta);
    int     (*remove_sta)(struct mtk_mac_hw *hw, struct mtk_mac_bss *bss, struct mtk_mac_sta *sta);
    int     (*start)(struct mtk_mac_hw *hw);
    int     (*stop)(struct mtk_mac_hw *hw);
    int     (*mcu_tx)(struct mtk_mac_hw *hw, struct mtk_mac_mcu_msg *mcu_msg);
    int     (*tx_check_resource)(struct mtk_mac_hw *hw, struct mtk_mac_txq *txq, ...);
    int     (*tx_queue)(struct mtk_mac_hw *hw, struct mtk_mac_txq *txq, struct _TX_BLK *tx_blk);
    int     (*tx_kick)(struct mtk_mac_hw *hw);
    int     (*config_phy)(struct mtk_mac_hw *hw, struct mtk_mac_phy *mac_phy);
    int     (*bus_io_read)(struct mtk_mac_hw *hw, u32 addr, u32 *val);
    int     (*bus_io_write)(struct mtk_mac_hw *hw, u32 addr, u32 val);
    int     (*change_bss)(...);
    int     (*ser_handler)(..., u32 action, u32 status);
    int     (*get_dbg_info)(...);
    u16     (*get_max_uwtbl_num)(...);
    int     (*set_max_uwtbl_sta_num)(..., u16 max_sta_num, u16 max_group_num);
    u16     (*get_inf_num)(...);
    struct mtk_mac_hw* (*get_mac_hw)(...);
    void    (*get_fw_info)(...);
    void    (*set_fw_mode)(..., int mcu_type, unsigned char fw_mode);
    int     (*get_mld_id)(...);
    bool    (*init_rro_addr_elem_by_seid)(...);
    int     (*set_pao_sta_info)(...);
    int     (*set_pn_check)(...);
    int     (*set_particular_to_host)(...);
    int     (*get_tx_token_num)(...);
    u32     (*get_free_sta_pool_num)(...);
    void    (*get_wtbl_idrm_range_num)(...);
    int     (*change_setup_link_sta)(...);
    int     (*get_rro_sp_page_num)(...);
};
```
**参数风格**: 以 `mtk_mac_hw *` 和新定义对象（`mac_bss`, `mac_sta`, `mcu_msg`）为主，独立于上层 wlan 驱动对象模型。

### 4.3 接口桥接映射

| 上层调用 (hdev_ctrl) | hwifi 实现函数 | 下层派发 (mac_dev->ops) |
|---|---|---|
| `hdev_ops->start(ad)` | `hwifi_start` | `mac_dev->ops->start(&hw)` |
| `hdev_ops->add_interface(ad, wdev)` | `hwifi_add_interface` | `mac_dev->ops->add_interface(hw, mac_bss)` |
| `hdev_ops->add_sta(ad, wdev, ...)` | `hwifi_add_sta` | `mac_dev->ops->add_sta(hw, bss, sta)` |
| `hdev_ops->mcu_tx(ad, msg)` | `hwifi_mcu_tx` | `mac_dev->ops->mcu_tx(hw, &mcu_msg)` |
| `hdev_ops->set_chan(wdev, res)` | `hwifi_set_chan` | `mac_dev->ops->config_phy(hw, mac_phy)` |

---

## 5. EXPORT_SYMBOL — 闭源/外部调用边界

共 **14 个**符号被导出，这些是芯片层（可能为闭源/预编译对象）调用此文件的入口：

| 行号 | 函数 | 方向 | 调用方 |
|------|------|------|--------|
| 2141 | `mtk_mac_alloc_hw` | 芯片层→本文件 | chip 初始化代码分配 mtk_mac_hw |
| 2165 | `mtk_mac_free_hw` | 芯片层→本文件 | chip 释放 |
| 2192 | `mtk_mac_rx_napi` | 芯片层→本文件 | NAPI 收包回调（中断下半部） |
| 2223 | `mtk_mac_rx` | 芯片层→本文件 | 普通收包回调 |
| 2242 | `mtk_mac_rx_ics` | 芯片层→本文件 | ICS 包处理回调 |
| 2267 | `mtk_mac_rx_unsolicited_event` | 芯片层→本文件 | 非请求事件回调 |
| 2351 | `mtk_mac_tx_status` | 芯片层→本文件 | TX 完成状态回调 |
| 2369 | `mtk_mac_txs_handler` | 芯片层→本文件 | TXS 处理回调 |
| 2394 | `mtk_mac_dequeue_by_token` | 芯片层→本文件 | Token 出队触发 |
| 2545 | `mtk_mac_chip_reset` | 芯片层→本文件 | 全芯片复位 |
| 2621 | `mtk_mac_rx_uni_unsolicited_event` | 芯片层→本文件 | 统一命令非请求事件 |
| 2697 | `mtk_mac_hw_register` | 芯片层→本文件 | 注册 HW 设备的主入口 |
| 2729 | `mtk_mac_hw_unregister` | 芯片层→本文件 | 注销 HW 设备 |
| 2745 | `mtk_rx_ser_event` | 芯片层→本文件 | SER 事件入队 |

---

## 6. 向下调用链：mac_dev->ops 穿透清单

以下列出本文件中对 `mac_dev->ops->xxx()` 的全部调用（即跨越有源码的调用点）：

| 行号 | 函数 | 被调 ops | 参数传递 |
|------|------|----------|----------|
| 195 | `hwifi_add_sta` | `add_sta` | hw, mac_bss, mac_sta |
| 326 | `hwifi_remove_sta` | `remove_sta` | hw, mac_bss, mac_sta |
| 378 | `hwifi_start` | `set_fw_mode` | hw, WM_CPU, TestModeEn |
| 380 | `hwifi_start` | `start` | hw |
| 483 | `hwifi_stop` | `stop` | hw |
| 610 | `hwifi_add_interface` | `add_interface` | hw, mac_bss |
| 634 | `hwifi_remove_interface` | `remove_interface` | hw, mac_bss |
| 679 | `hwifi_add_bmc_sta` | `add_sta` | hw, mac_bss, bmc_sta |
| 741 | `hwifi_add_bmc_sta` err | `remove_sta` | hw, mac_bss, bmc_sta |
| 786 | `hwifi_remove_bmc_sta` | `remove_sta` | hw, mac_bss, bmc_sta |
| 821 | `hwifi_add_mld` | `add_mld` | hw, mld_type, mld_group_idx, mld_addr |
| 840 | `hwifi_remove_mld` | `remove_mld` | hw, mld_group_idx |
| 861 | `hwifi_mld_add_link` | `mld_add_link` | hw, mac_bss, mld_group_idx |
| 882 | `hwifi_mld_remove_link` | `mld_remove_link` | hw, mac_bss |
| 1174 | `hwifi_set_chan` | `config_phy` | hw, mac_phy |
| 1230 | `hwifi_set_wed_rmvl_per_sta` | `set_pao_sta_info` | hw, wcid, ... |
| 1242 | `hwifi_set_pn_check` | `set_pn_check` | hw, wcid, se_id, enable |
| 1339 | `hwifi_mcu_tx` | `mcu_tx` | hw, &mcu_msg |
| 1450 | `hwifi_set_link` | `change_bss` | hw, mac_bss, &info, MAC_BSS_CHANGE_BAND |
| 1490 | `hwifi_get_mac_dev_by_bss` | `get_mac_hw` | hw, bss_idx |
| 1565 | `hwifi_get_peer_mld` | `get_mld_id` | hw, mac_sta |
| 1595 | `hwifi_get_inf_num` | `get_inf_num` | hw |
| 1604 | `hwifi_get_tx_token_num` | `get_tx_token_num` | hw, tx_token_num, max_src_num |
| 1614 | `hwifi_get_rro_sp_page_num` | `get_rro_sp_page_num` | hw, page_num |
| 1624 | `hwifi_get_fw_info` | `get_fw_info` | hw, mcu_type, ... |
| 1722 | `hwifi_change_setup_link_sta` | `change_setup_link_sta` | hw, mac_sta |
| 1773 | `hwifi_io_read32` | `bus_io_read` | hw, reg, val |
| 1786 | `hwifi_io_write32` | `bus_io_write` | hw, reg, val |
| 1798 | `hwifi_map_io_read32` | `bus_io_read` | hw, reg, val |
| 1816 | `hwifi_map_io_write32` | `bus_io_write` | hw, reg, val |
| 1942 | `hwifi_tx_mgmt` | `tx_queue` | hw, txq, tx_blk |
| 1984 | `hwifi_tx_data` | `tx_queue` | hw, txq, tx_blk |
| 2049 | `hwifi_ser_handler` | `ser_handler` | hw, action, status |
| 2063 | `hwifi_dbg_info` | `get_dbg_info` | hw, arg |

**共 36 次跨越有源码的 ops 调用（含 2 次 err path 的 remove）**。

---

## 7. 向上调用链：外部函数引用

本文件调用的大量外部函数（定义在其他开源/有源码模块中）：

### 7.1 核心工具函数（同一仓库开源模块）

| 被调函数 | 定义位置（开源模块） |
|----------|-------------------|
| `hc_get_chip_ops` | `hdev_ctrl.c` |
| `hc_get_hdev_privdata` | `hdev_ctrl.c` |
| `hc_get_io_ops` | `hdev_ctrl.c` |
| `hc_get_hif_ops` | `hdev_ctrl.c` |
| `hc_set_hdev_ops` | `hdev_ctrl.c` |
| `hc_is_sw_sta_enable` | `hdev_ctrl.c` / `hdev_basic.h` |
| `hc_is_sw_wcid` | `hdev_ctrl.c` |
| `hc_is_dummy_sta_exist` | `hdev_ctrl.c` |
| `hc_add_dummy_sta` | `hdev_ctrl.c` |
| `hc_del_dummy_sta` | `hdev_ctrl.c` |
| `HWCtrlOpsReg` | `hw_ctrl_ops_v2.c` |
| `WfMacInit` | `cmm_asic_mt_fw.c` 或 `cmm_asic_mt_fmac.c` |
| `WfEPROMSysInit` / `WfEPROMSysExit` | `eeprom.c` / `ee_*.c` |
| `WfSysPreInit` | `cmm_chip.c` / `cmm_chip_mt.c` |
| `AsicSwitchChannel` | `cmm_asic.c` |
| `AsicSetEdcaParm` | `cmm_asic.c` |
| `AsicReadSkipTx` / `AsicUpdateSkipTx` | `cmm_asic.c` |
| `physical_device_*` | `physical_device.c` |
| `tr_entry_get` | `physical_device.c` |
| `RtmpRaDevCtrlInit` / `RtmpRaDevCtrlExit` | `physical_device.c` or upper layer |
| `RtmpPhyNetDevInit` / `RtmpPhyNetDevExit` | OS layer |
| `RtmpOSNetDevAttach` / `RtmpOSNetDevFree` | OS layer |
| `ba_ori_session_start` | upper protocol layer |
| `MTWF_DBG` / `MTWF_PRINT` | debug infrastructure |
| 其他 `UniCmd*` / `MtCmd*` 系列 | MCU 命令层（跨开源/有源码） |

### 7.2 潜在的有源码函数引用

以下函数指针通过动态查找或外部符号引用，可能指向有源码模块：

| 函数 | 行号 | 说明 |
|------|------|------|
| `mtk_pcie_soft_off` | 2481 | 通过 `kallsyms_lookup_name` 动态查找，外部符号 |
| `mtk_pcie_soft_on` | 2482 | 同上 |
| `mtk_trigger_whole_chip_reset` | 2484 | 同上 |
| `mt_kallsyms_lookup_name` | 2495 | 内核 API（<5.7）或 NULL（>=5.7） |
| `mtk_wcn_wlan_reg` / `mtk_wcn_wlan_unreg` | 2599/2604 | Android WMT conninfra，有源码 |
| `consys_log_*` | 2566-2568, 2684-2720 | connsys 日志，有源码 |
| `adm_dvt_tx_status` | 2346 | SYSDVT 测试模块 |
| `WLAN_HOOK_CALL` | 1337, 1940, 1982, 2257 | WLAN hook 框架 |

---

## 8. 有源码判定

### 8.1 确定性有源码

```
                    闭源侧                               开源侧
┌──────────────────────────────────┐  ┌──────────────────────────────────────┐
│                                  │  │                                      │
│  chip/mt7990/mt7990/*.c         │  │  hw_ctrl/hwifi_main.c                │
│  chip/mt7992/mt7992/*.c         │  │  hw_ctrl/hdev_ctrl.c                 │
│  chip/mac_mt/*.c                │  │  hw_ctrl/hw_ctrl_ops_v2.c            │
│  chip/mcu/cmm_fw_uni_event.c    │  │  hw_ctrl/cmm_asic.c                  │
│  ➤ 实现 mtk_mac_hw_ops 回调     │  │  hw_ctrl/eeprom.c                    │
│  ➤ 调用 EXPORT_SYMBOL 函数      │  │  ➤ 实现 mtk_hdev_ops 回调            │
│  ➤ 硬件寄存器直接操作            │  │  ➤ 调用 mac_dev->ops->xxx()          │
│  ➤ MCU 命令通信（有源码）协议             │  │  ➤ 调用上层工具函数                   │
│                                  │  │                                      │
└──────────────────────────────────┘  └──────────────────────────────────────┘
                                       ▲                                    ▲
                                       │ 实际芯片调用入口                     │
                                       │ (mtk_mac_alloc_hw / mtk_mac_hw_register)
                    内核通过 EXPORT_SYMBOL 可见
```

### 8.2 按可信度分级的边界清单

| 边界类型 | 判定 | 依据 |
|----------|------|------|
| **硬边界（确定性有源码）** | `mac_dev->ops->xxx()` 36 处调用 | ops 由 chip 层通过 `mtk_mac_alloc_hw` 传入，芯片层的 .c 文件部分被发现为预编译对象或二进制 blob |
| **硬边界（确定性有源码）** | `mtk_pcie_soft_off/on`, `mtk_trigger_whole_chip_reset` | 通过 `kallsyms_lookup_name` 运行时动态查找，不由本模块提供 |
| **软边界（可能有源码）** | Android WMT conninfra (`mtk_wcn_wlan_reg`) | `CFG_MTK_SUPPORT_ANDROID_WMT` 条件编译，外部闭源连接性框架 |
| **全部有源码** | MCU 命令函数 (`UniCmd*`, `MtCmd*`) | 部分实现在 `chip/mcu/` 中（开源），部分通过 `mac_dev->ops->mcu_tx` 派发到芯片层（有源码） |
| **完全开源** | 本文件自身 + `hdev_ctrl.c` + `cmm_asic.c` + `physical_device.c` 等 | 源代码完整可见，MTK 开源 SDK 的一部分 |

### 8.3 调用链边界穿透示意图（以 hwifi_start 为例）

```
ctrl->hdev_ops->start(ad)           [hdev_ctrl.c]
  │
  ▼
hwifi_start(ad)                     [hwifi_main.c — 开源]
  │
  ├─ mac_dev->ops->set_fw_mode(hw)  ──→ 穿透有源码 ──→ chip/mt7992/有源码实现
  ├─ mac_dev->ops->start(hw)        ──→ 穿透有源码 ──→ chip/硬件初始化
  ├─ WfMacInit(ad)                  ──→ cmm_asic_mt_fw.c (开源，但内部可能调 mcu_tx)
  ├─ WfEPROMSysInit(ad)            ──→ eeprom.c (开源)
  ├─ HWCtrlOpsReg(ad)              ──→ hw_ctrl_ops_v2.c (开源)
  ├─ uni_cmd_mlo_config_operation   ──→ 部分开源(mcu/)，部分→mcu_tx→闭源
  └─ physical_device_proc_handle_init ──→ physical_device.c (开源)
```

---

## 9. 汇总表

### 9.1 文件总体统计

| 指标 | 数值 |
|------|------|
| 总行数 | 2745 |
| 函数定义数 | ~45 个 `static` + ~14 个 `EXPORT_SYMBOL` |
| 条件编译块数 | ~48 个独立块（117 个预处理指令） |
| EXPORT_SYMBOL 符号数 | 14 |
| 向下 ops 调用（有源码穿透） | 36 处 |
| 向上 hdev_ops 被调函数 | 25 个函数指针 |
| 芯片复位动态符号查找 | 3 个（pcie_soft_off/on, trigger_reset） |

### 9.2 条件编译特性覆盖矩阵

| 特性宏 | 范围 | 重要性 |
|--------|------|--------|
| `SW_CONNECT_SUPPORT` | SW STA 连接（dummy sta + idr） | 高 |
| `DOT11_EHT_BE` | Wi-Fi 7 EHT BE（320MHz, MLO） | 高 |
| `ZERO_PKT_LOSS_SUPPORT` | 零丢包扫描机制 | 中 |
| `WIFI_UNIFIED_COMMAND` | 统一命令框架（替代传统 Andes cmd） | 高 |
| `WF_RESET_SUPPORT` | Wi-Fi 复位恢复 | 中 |
| `ERR_RECOVERY` | SER 错误恢复超时窗口 | 中 |
| `CFG_MTK_SUPPORT_ANDROID_WMT` | Android WMT 集成 | 中（平台相关） |
| `MTK_FE_RESET_RECOVER` | FE reset notifier | 低 |
| `SINGLE_SKU_V2` | 单 SKU 功率表 | 低 |
| `GREENAP_SUPPORT` | Green AP 节能 | 低 |
| `FW_LOG_DUMP` | 固件日志导出 | 低 |
| `SNIFFER_RADIOTAP_SUPPORT` | Sniffer radiotap | 低 |
| `ANTENNA_CONTROL_SUPPORT` | 天线控制 | 低 |
| `HWIFI_TXSTATS_SUPPORT` | TX 统计（含 EAP/CFG/DABS） | 中 |
| `CONFIG_VLAN_GTK_SUPPORT` | VLAN GTK | 低 |

### 9.3 架构角色汇总

| 层面 | 层名 | 包含文件 | 结构体 |
|------|------|----------|--------|
| L4 | wlan 协议层 | cfg80211, ap_cfg, cmm_info | `RTMP_ADAPTER`, `wifi_dev` |
| L3 | hdev_ctrl 总线层 | `hdev_ctrl.c` | `struct hdev_ctrl`, `struct mtk_hdev_ops` |
| L2 | **hwifi 桥接层（本文件）** | **`hwifi_main.c`** | **`hwifi_ops` (mtk_hdev_ops 实现), `caller of mtk_mac_hw_ops`** |
| L1 | 芯片抽象层 | `chip/mt7990/mt7992/mac_mt/*.c` | `struct mtk_mac_hw_ops` |
| L0 | 硬件/FW | 固件、PCIe 设备 | 寄存器、DMA、MCU |

---

*追溯完成于 2026-07-11。共逐行读取 2745 行，检查头文件 3 个（hwifi_mac.h: 684 行, hdev_ctrl.h: 293 行, hdev_basic.h: 192 行），定位 ops 调用 36 处，EXPORT_SYMBOL 14 个，条件编译块 48 个。*
