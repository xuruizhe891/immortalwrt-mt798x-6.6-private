# net_adaption_logan.c — 全链追溯报告

## 基本信息

| 属性 | 值 |
|------|-----|
| 源文件 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/ate/wlan_service/glue/osal/logan/net_adaption_logan.c` |
| 对称档 | `package/mtk/drivers/mt_hwifi/src/mt_wifi/ate/wlan_service/glue/osal/logan/net_adaption_logan.c` |
| 总行数 | 5346 |
| 原始模块名 | `net_adaption_jedi.c`（注释遗留） |
| 层次 | OSAL（操作系统适配层）→ Logan 实现 |
| 调用者 | `wlan_service/service/`（test_engine.c, service_test.c） |
| 下层 | `hal/logan/`（operation_logan.c, test_fmac.c, test_dmac.c）→ 闭源驱动 |

---

## 文件结构总览

```
1-16   头文件包含 + extern 声明
17-60  全局数据：g_test_thread, test_ant_to_spe_idx_map
62-1011 Internal functions（内部函数）
1013-5346 Extern functions（外部接口函数）
```

---

## 一、内部函数（Internal Functions, L62-L1011）

### 1.1 net_ad_concurrent_status (L65-L81)
- 功能：检查双频并发状态
- 有源码：`GET_PAD_FROM_NET_DEV`（宏，获取 adapter 指针）→ `TESTMODE_GET_PARAM` 宏 → 最终读 `ad->CommonCfg`

### 1.2 net_ad_mps_check_stat (L83-L128)
- 功能：MPS（多包调度）完成状态检查
- 调用链：→ `net_ad_mps_tx_operation()`（本文件 L4344）
- 有源码：无

### 1.3 net_ad_mps_dump_setting (L130-L189)
- 功能：dump MPS 配置参数（纯日志）

### 1.4 net_ad_mps_load_setting (L191-L289)
- 功能：加载 MPS 配置项，设 tx_mode/tx_ant/mcs/nss/pwr/bw 等
- 关键调用：`mt_serv_tx_power_operation()`（L261）→ 闭源 service_test 层
- 有源码：无直接硬件操作

### 1.5 net_ad_thread_set_service (L291-L305)
- 功能：设置服务线程 band 位掩码

### 1.6 net_ad_thread_proceed_tx (L307-L318)
- 功能：唤醒 TX 服务线程
- 调用：`sys_ad_wakeup_os_task()`（sys_adaption_logan.c 中的 OS 抽象）

### 1.7 net_ad_thread_handler (L325-L546) ★核心TX循环
- 功能：ATE 测试模式发包主循环
- 调用链：
  - `GET_PAD_FROM_NET_DEV()` → 获取 adapter
  - `PD_GET_QM_PARM()` / `PD_GET_QM_MGMT_SWQ()` → QM 队列管理
  - `hif_get_resource_idx()` / `hif_get_tx_resource_free_num()` → HIF 层
  - `hc_get_chip_cap()` → chip_cap 获取
  - `hc_get_ct_cb()` → token 控制块
  - `token_tx_get_queue_by_band()` / `token_tx_get_free_cnt()` → Token 管理
  - **`net_ad_enq_pkt()`**（L422）→ 入队发包
- 条件编译分支：
  - `#ifdef WHNAT_SUPPORT`（L455）：WHNAT 加速路径的 PLE 配额控制

### 1.8 net_ad_thread_get_band_idx (L548-L576)
- 功能：轮询获取下一个待处理的 band 索引

### 1.9 net_ad_thread (L578-L669) ★线程入口
- 功能：ATE TX 内核线程主函数
- 调用链：
  → `net_ad_thread_handler()` → `net_ad_mps_check_stat()` → `net_ad_mps_load_setting()`
- 有源码：`SERV_OS_TASK_IS_KILLED` / `sys_ad_wait_os_task`（OS 抽象）

### 1.10 net_ad_init_payload (L671-L723)
- 功能：初始化包 payload（随机/用户/固定模式）
- 调用：`RandomByte(ad)`（L696）→ 闭源驱动

### 1.11 net_ad_fill_tmac_info (L725-L930) ★TX关键
- 功能：填充 TMAC_INFO（硬件 TX 描述符）
- 填充字段：LongFmt, WifiHdrLen, PktLen, FrmType, SubType, VhtNss, AntPri, SpeEn, TxRadioSet(RateCode, PhyMode, BW, ShortGI, Stbc, Ldpc), Wcid, QueIdx 等
- 天线选择逻辑：`test_ant_to_spe_idx_map[]` 查表（L852-L865）
- 有源码：`asic_get_hwq_from_ac(ad, ...)`（L881）→ ASIC 层函数

### 1.12 net_ad_fill_non_offload_tx_blk (L932-L961)
- 功能：填充非卸载 TX_BLK（旧版路径）
- 调用：`RTMP_QueryPacketInfo()` / `RTMP_GET_PACKET_WCID()` → 闭源宏

### 1.13 net_ad_fill_offload_tx_blk (L963-L1011)
- 功能：填充卸载 TX_BLK（新版路径，含 retry 控制）
- 调用：`HcGetWmmIdx()` / 各种 `TX_BLK_SET_FLAG/CLEAR_FLAG`

---

## 二、外部接口函数（Extern Functions, L1013-L5346）

### 2.1 net_ad_wrap_service (L1016-L1022)
- 功能：从 adapter 获取 service_test 指针

### 2.2 serv_wdev_ops (L1024-L1031)
- 结构体：`wifi_dev_ops` 函数表
  - `.open = net_ad_open_inf`
  - `.close = net_ad_close_inf`
  - `.send_mlme_pkt = net_ad_enqueue_mlme_pkt`
  - `.tx_pkt_handle = net_ad_tx_pkt_handle`
  - `.ate_tx = net_ad_tx`（在 init_wdev 中可重定向为 v2/v3）

### 2.3 net_ad_open_inf / net_ad_close_inf (L1033-L1072)
- 调用：`wifi_sys_open()` / `wifi_sys_close()` → 闭源
- `MlmeRadioOn()` → 闭源 MLME

### 2.4 net_ad_enqueue_mlme_pkt (L1074-L1089)
- 功能：管理帧入队
- 调用：`qm_ops->enq_mgmtq_pkt()` → 闭源 QM 操作函数指针

### 2.5 net_ad_tx_pkt_handle (L1091-L1108)
- 转发到 `ops->ate_tx()`

### 2.6 net_ad_tx (L1110-L1138) ★TX路径1（非卸载）
- 调用链：
  → `RemoveHeadQueue()` → 取包
  → `net_ad_fill_non_offload_tx_blk()`（L1126）
  → `net_ad_fill_tmac_info()`（L1133）
  → **`arch_ops->ate_hw_tx(ad, &tmac_info, tx_blk)`**（L1137）
- **有源码：`arch_ops->ate_hw_tx` 函数指针**

### 2.7 net_ad_tx_v2 (L1140-L1210) ★TX路径2（卸载，MT7915/MT7986/MT7916/MT7981）
- 调用链：
  → `#ifdef TESTMODE_V1` → `mt_engine_search_stack()`（L1158）
  → `net_ad_fill_offload_tx_blk()`（L1196/1198）
  → **`arch_ops->hw_tx(ad, tx_blk)`**（L1209）
- 条件编译：
  - `#ifdef TESTMODE_V1`（L1157）：搜索 stack 中 wcid
  - `#if defined(CONFIG_AP_SUPPORT)`（L1202）：MBSS 关联
- **有源码：`arch_ops->hw_tx` 函数指针**

### 2.8 net_ad_tx_v3 (L1212-L1296) ★TX路径3（卸载，BELLWETHER/MT7988）
- 调用链：
  → `#ifdef TESTMODE_V1` → `mt_engine_search_stack()`（L1231）
  → `net_ad_fill_offload_tx_blk()`（L1282/1284）
  → **`arch_ops->hw_tx(ad, tx_blk)`**（L1295）
- 新增：`tx_blk->fr_tbl_idx = TEST_MODE_FR_TABLE_INDEX`（L1251），支持 EHT MU DL OFDMA
- **有源码：`arch_ops->hw_tx` 函数指针**

### 2.9 net_ad_init_thread (L1298-L1373)
- 调用链：
  → `sys_ad_init_os_task()` → `kthread_create`
  → `sys_ad_attach_os_task()` → 绑定 `net_ad_thread`
  → `RTMP_OS_WAIT_FOR_COMPLETION_TIMEOUT()`
- 有源码：`NdisAllocateSpinLock()` / `RTMPMsecsToJiffies()`

### 2.10 net_ad_release_thread (L1375-L1394)
- `sys_ad_kill_os_task()` → `kthread_stop`
- `NdisFreeSpinLock()`

### 2.11 net_ad_backup_cr (L1396-L1463) ★寄存器备份
- 功能：备份 Chip 寄存器值
- 条件编译：无
- 有源码（5种 IO 类型）：

| Type | 宏 | 闭源路径 |
|------|----|---------|
| `SERV_TEST_MAC_BKCR` | `MAC_IO_READ32` | → hdev_ctrl → mac_read32 |
| `SERV_TEST_HIF_BKCR` | `HIF_IO_READ32` | → hdev_ctrl → hif_read32 |
| `SERV_TEST_PHY_BKCR` | `PHY_IO_READ32` | → hdev_ctrl → phy_read32 |
| `SERV_TEST_HW_BKCR` | `HW_IO_READ32` | → hdev_ctrl → hw_read32 |
| `SERV_TEST_MCU_BKCR` | `MCU_IO_READ32` | → hdev_ctrl → mcu_read32 |

### 2.12 net_ad_restore_cr (L1465-L1527) ★寄存器恢复
- 同上5种 IO 类型的 WRITE32 版本
- 恢复后重置 entry type

### 2.13 net_ad_cfg_queue (L1529-L1587)
- 功能：启停网络队列（TX/RX path）
- 条件编译：
  - `#ifdef CONFIG_AP_SUPPORT`（L1534, 1543, 1553, 1565, 1569）：多 BSSID 队列启停

### 2.14 net_ad_startup_ap (L1589-L1622)
- 调用链：
  → `NICInitializeAdapter(ad)` → 闭源
  → `RTMPSetTimer()` → 闭源定时器
  → `#ifdef CONFIG_AP_SUPPORT` → `APStartUp()` → 闭源 AP 启动
  → `net_ad_cfg_queue(TRUE)`

### 2.15 net_ad_stop_ap (L1624-L1691)
- 调用链：
  → `net_ad_cfg_queue(FALSE)` → `APStop()` → `RTMPCancelTimer()`
- 条件编译：
  - `#ifdef CONFIG_6G_SUPPORT`（L1661）：6G 非传输 BSSID 更新
  - `#ifdef CONFIG_AP_SUPPORT`（L1640, 1648, 1682）
- 有源码：`APStop()`, `in_band_discovery_update_oper()`

### 2.16 net_ad_enter_normal (L1693-L1727)
- 功能：恢复 normal 模式（从 ATE 退出）
- 条件编译：`#if defined(GREENAP_SUPPORT)`（L1717）

### 2.17 net_ad_exit_normal (L1729-L1767)
- 功能：保存当前状态，进入 ATE 模式
- 条件编译：`#if defined(GREENAP_SUPPORT)`（L1754）

### 2.18 net_ad_update_wdev (L1769-L1937) ★wdev配置
- 功能：更新 wifi_dev 参数（band/信道/NSS/stream）
- 调用链：
  → `wlan_config_set_ch_band()` / `wlan_config_set_tx_stream()` / `wlan_config_set_rx_stream()` / `wlan_config_set_ht_bw()` / `wlan_config_set_vht_bw()` / `wlan_config_set_ap_bw()` / `wlan_config_set_ap_cen()`
  → `wdev_attr_update()` / `wdev_edca_acquire()`
- 条件编译：
  - `#if defined(DOT11_HE_AX)`（L1776, 1789, 1838, 1874, 1894, 1928）：HE AX 双 wdev（wdev + wdev_txc）配置
- 有源码：所有 `wlan_config_set_*` / `wdev_attr_update()` / `wdev_edca_acquire()` 函数

### 2.19 net_ad_init_wdev (L1939-L2034) ★wdev初始化
- 功能：初始化 ATE wdev
- 调用链：
  → `wdev_init()`（L1963）
  → `wdev_ops_register()`（L1975）→ **注册 serv_wdev_ops**（含 ate_tx 函数指针）
  → `wdev_do_open()`（L2006）
  → `wifi_sys_linkup()`（L2024）
- 芯片分支：
  - `IS_MT7915 || IS_MT7986 || IS_MT7916 || IS_MT7981` → `ate_tx = net_ad_tx_v2`（L1968-1970）
  - `IS_BELLWETHER(ad)` → `ate_tx = net_ad_tx_v3`（L1972-1973）
- 条件编译：
  - `#ifdef CONFIG_AP_SUPPORT`（L1991）：addr3 作为 own_mac
  - `#ifdef CONFIG_STA_SUPPORT`（L1996）：addr2 作为 own_mac
- 有源码：`wdev_init()`, `wdev_ops_register()`, `wdev_do_open()`, `wifi_sys_linkup()`

### 2.20 net_ad_release_wdev (L2036-L2075)
- 调用：`wifi_sys_linkdown()` → `wdev_do_close()` → `wdev_deinit()`

### 2.21 net_ad_alloc_wtbl (L2077-L2149) ★WTBL分配
- 功能：分配 MAC table entry（ATE 类型）
- 调用链：
  → `mac_entry_lookup()` → 查找已存在 entry
  → `MacTableInsertEntry(ad, da, wdev, ENTRY_ATE, OPMODE_ATE, ...)` → 插入新 entry
- 有源码：`mac_entry_lookup()`, `MacTableInsertEntry()`

### 2.22 net_ad_free_wtbl (L2151-L2181)
- 调用：`MacTableDeleteEntry()`

### 2.23 net_ad_apply_wtbl (L2183-L2349) ★WTBL应用
- 功能：配置 WTBL 速率/能力/BA Session
- 调用链：
  → `wifi_sys_conn_act()`（L2237）→ 闭源连接动作
  → `RAInit()`（L2244，`#if defined(DOT11_VHT_AC)`）→ 速率自适应初始化
  → `AsicUpdateBASession()`（L2255）→ BA session 更新
  → `#ifdef RACTRL_FW_OFFLOAD_SUPPORT`（L2264）→ `RAParamUpdate()`（L2342）FW 卸载速率参数
- 条件编译：
  - `#if defined(DOT11_HE_AX)`（L2225, 2249, 2283）：HE 能力设置（HE AMPDU exp, ShortGI/LTF）
  - `#if defined(DOT11_VHT_AC)`（L2242）：RAInit
  - `#ifdef RACTRL_FW_OFFLOAD_SUPPORT`（L2264）：FW 卸载速率控制
  - `#if defined(DOT11_HE_AX)`（L2314）：HE LDPC 映射
- 有源码：`wifi_sys_conn_act()`, `RAInit()`, `AsicUpdateBASession()`, `RAParamUpdate()`

### 2.24 net_ad_match_wtbl (L2351-L2378)
- 功能：匹配 wcid

### 2.25 net_ad_get_wmm_idx (L2380-L2396)
- 调用：`HcGetWmmIdx()`

### 2.26 net_ad_get_band_idx (L2398-L2413)
- 调用：`HcGetBandByWdev()`

### 2.27 net_ad_get_omac_idx (L2415-L2439)
- 调用：`HcGetOmacIdx()`

### 2.28 net_ad_fill_phy_info (L2441-L2499)
- 功能：填充 phy_params（phy_mode, stbc, ldpc, bw, nss, gi, ltf, rate, dcm, tone）
- 条件编译：
  - `#ifdef TXBF_SUPPORT`（L2455）：ibf/ebf
  - `#if defined(DOT11_HE_AX)`（L2467）：HE 速率（dcm, su_ext_tone）

### 2.29 net_ad_get_speidx (L2501-L2535)
- 功能：查询 SPE（空间扩展）索引
- 查表：`winfos->chip_cap.spe_map_list`

### 2.30 net_ad_fill_spe_antid (L2538-L2580)
- 功能：设置 WTBL 的 SPE/天线优先级
- 条件编译：`#ifdef RACTRL_FW_OFFLOAD_SUPPORT`（L2548, 2570）→ `RAParamUpdate()`

### 2.31 net_ad_compose_pkt (L2583-L2649) ★包组装
- 功能：组装 TX 包（TMAC_INFO + 802.11 header + payload）
- 调用链：
  → `net_ad_init_payload()`（L2633）
  → `#ifdef CFG_BIG_ENDIAN`（L2639）→ `RTMPFrameEndianChange()` + `MTMacInfoEndianChange()`

### 2.32 net_ad_alloc_pkt (L2651-L2702)
- 功能：分配 NDIS packet
- 调用：`RTMPAllocateNdisPacket()` → 闭源

### 2.33 net_ad_free_pkt (L2704-L2719)
- 调用：`RTMPFreeNdisPacket()`

### 2.34 net_ad_enq_pkt (L2721-L2794) ★发包入队
- 功能：克隆 skb → 设 wcid/wdev/band/txtype → `send_mlme_pkt()`
- 调用链：
  → `SERV_OS_PKT_CLONE()` → `skb_clone()`
  → `send_mlme_pkt(ad, pkt, wdev, q_idx, FALSE)`（L2786）
- 有源码：`send_mlme_pkt()`

### 2.35 net_ad_post_tx (L2796-L2890) ★TX完成回调
- 功能：TX 完成后的后处理（计数 + 继续发包）
- 两条策略分支：
  - `TEST_TX_STRA_THREAD`：唤醒线程 `net_ad_thread_proceed_tx()`
  - `TEST_TX_STRA_TASKLET`：直接 `net_ad_enq_pkt()` 继续发包
- MPS 完成信号：`SERV_OS_COMPLETE()`

### 2.36 net_ad_rx_done_handle (L2892-L2936) ★RX完成回调
- 功能：RX 完成处理（band 判定）
- 芯片分支：
  - MT7915/MT7986/MT7916/MT7981/MT7990/MT7992/MT7993：直接从 `rxblk->band` 获取
  - 其他：读 `RMAC_CHFREQ0/1` 寄存器 → 比较 `channel_freq`
- 有源码：`MAC_IO_READ32()` → 寄存器读取

### 2.37 net_ad_get_chip_info (L2938-L2993)
- 功能：获取 chip 信息（band 数、ChipId、MLO 支持）
- 调用链：
  → `hc_get_chip_ops()` → `chip_ops->get_testmode_chip_info()`（L2969）
  → `PD_GET_BAND_NUM()` / `hc_get_hw_band_idx()` / `physical_device_get_mac_adapter_by_band()`
- **有源码：`chip_ops->get_testmode_chip_info` 函数指针**

### 2.38 net_ad_get_band_mode (L2995-L3082) ★Band类型判定
- 功能：根据 chip 型号和 band_idx 返回 band_type
- 芯片分支表：

| 芯片 | Band0 | Band1 | Band2 |
|------|-------|-------|-------|
| MT7915/MT7986/MT7916/MT7981 | 按 chip_info | 按 chip_info | UNUSE |
| BELLWETHER (MT7988) | 5G_6G | UNUSE | 2_4G_5G |
| MT7990 | ad->BandSel 映射 | ... | ... |
| MT7992 (SKU BE3600SDB) | 2_4G_5G | 5G_6G | UNUSE |
| MT7992 (default) | 2_4G | 5G_6G | UNUSE |
| MT7993 | 2_4G | 5G_6G | UNUSE |

- 条件编译：`#if defined(MT7992_SKU_BE3600SDB)`（L3050）

### 2.39 net_ad_set_band_mode (L3084-L3106)
- 调用：`Set_WirelessMode_Proc()` → 闭源 proc 接口

### 2.40 net_ad_set_txpwr_sku (L3108-L3125)
- 调用：`MtCmdTxPowerSKUCtrl()` → **闭源 FW 命令**

### 2.41 net_ad_set_txpwr_power_drop (L3127-L3144)
- 调用：`MtCmdTxPowerDropCtrl()` → **闭源 FW 命令**

### 2.42 net_ad_set_txpwr_percentage (L3146-L3163)
- 调用：`MtCmdTxPowerPercentCtrl()` → **闭源 FW 命令**

### 2.43 net_ad_set_txpwr_backoff (L3165-L3182)
- 调用：`MtCmdTxBfBackoffCtrl()` → **闭源 FW 命令**

### 2.44 net_ad_init_txpwr (L3184-L3221)
- 顺序调用上述4个 txpwr 设置

### 2.45 net_ad_handle_mcs32 (L3223-L3254)
- 功能：设置 MCS32 WTBL 寄存器（DW5）
- 调用：`WtblDwSet()` → **闭源 FW 命令**

### 2.46 net_ad_cfg_wtbl (L3256-L3465) ★WTBL详细配置
- 功能：配置 WTBL 的 HT/VHT/ANT/BA/RATE 能力
- 调用：`#ifdef CONFIG_HW_HAL_OFFLOAD`（L3455）→ `MtCmdATETest()` / `UniCmdATETest()`
- 条件编译：
  - `#ifndef WIFI_UNIFIED_COMMAND` vs `#else`（L3265-3268）：新旧 cmd 接口
  - `#ifdef CONFIG_HW_HAL_OFFLOAD`（L3455）：HAL 卸载开关
- **有源码：`MtCmdATETest()` / `UniCmdATETest()` FW 命令**

### 2.47 net_ad_set_wmm_param_by_qid (L3467-L3555)
- 调用：`AsicSetWmmParam()` → ASIC WMM 参数设置
- 条件编译：`#ifdef WIFI_UNIFIED_COMMAND`（L3478, 3514）

### 2.48 net_ad_clean_sta_q (L3557-L3585)
- 调用：`qm_ops->sta_clean_queue()` / `qm_ops->bss_clean_queue()` → 闭源 QM 函数指针

### 2.49 net_ad_set_auto_resp (L3587-L3598)
- 调用：`ops->op_set_tr_mac()` → 闭源操作函数指针

### 2.50 net_ad_set_device_info (L3600-L3663)
- 功能：设置设备 MAC 地址，MLO 禁用
- 调用链：
  → `HcGetOmacIdx()` → `AsicDevInfoUpdate()`（L3638）→ 闭源 ASIC
  → `chip_ops->testmode_disable_mlo()`（L3659）→ 闭源芯片操作函数指针

### 2.51 ～ 2.63 TXBF 相关函数 (L3665-L3933)
全部包裹在 `#ifdef TXBF_SUPPORT` 内：

| 函数 | 行号 | 有源码调用 |
|------|------|---------|
| net_ad_set_bss_info | L3667-L3705 | `AsicBssInfoUpdate()` |
| mt_ad_set_txbf_tx_apply | L3707-L3734 | `CmdTxBfTxApplyCtrl()` |
| net_ad_set_txbf_lna_gain | L3737-L3754 | `CmdTxBfLnaGain()` |
| net_ad_set_ibf_phase_comp | L3757-L3779 | `CmdITxBfPhaseComp()` |
| net_ad_set_txbf_profile_tag_read | L3782-L3796 | `TxBfProfileTagRead()` |
| net_ad_set_txbf_profile_tag_mcs_thrd | L3799-L3816 | `TxBfProfileTag_McsThd()`（条件：`#ifndef DOT11_HE_AX`）|
| net_ad_set_sta_rec_bf_update | L3819-L3833 | `Set_StaRecBfUpdate()` |
| net_ad_set_sta_rec_bf_read | L3836-L3850 | `Set_StaRecBfRead()` |
| mt_ad_set_ibf_inst_cal | L3853-L3881 | `CmdITxBfPhaseCal()` |
| mt_ad_set_txbf_profile_data_write_20m_all | L3884-L3906 | `TxBfProfileDataFormatTranslate()` + `CmdETxBfPfmuProfileDataWrite20MAll()` |
| mt_ad_set_txbf_profile_data_write_20m_all_5x5 | L3909-L3931 | `TxBfProfileDataFormatTranslate_5x5()` + `CmdETxBfPfmuProfileDataWrite20MAll_5x5()` |

### 2.64 net_ad_set_low_power (L3935-L3952)
- 调用：`MlmeLpEnter()` / `MlmeLpExit()` → 闭源 MLME低功耗

### 2.65 net_ad_read_mac_bbp_reg (L3954-L3994) ★寄存器读
- 功能：读 MAC/BBP 寄存器
- 条件编译：
  - `#ifdef WIFI_UNIFIED_COMMAND`（L3970）：WF_PHY_DSP CR 通过 WM（`UniCmdMultipleMacRegAccessRead()`）
  - `#else`（L3987）：`RTMP_IO_READ32()` → 直接 IO 读
- **有源码：`UniCmdMultipleMacRegAccessRead()` / `RTMP_IO_READ32()`**

### 2.66 net_ad_write_mac_bbp_reg (L3996-L4029) ★寄存器写
- 同上，WRITE 版本
- **有源码：`UniCmdMultipleMacRegAccessWrite()` / `RTMP_IO_WRITE32()`**

### 2.67 net_ad_read_bulk_mac_bbp_reg (L4031-L4077)
- 批量读 MAC/BBP 寄存器（REG_BLOCK_SIZE=128）

### 2.68 net_ad_read_bulk_rf_reg (L4079-L4118)
- 批量读 RF 寄存器
- 条件编译：
  - `#ifndef WIFI_UNIFIED_COMMAND` → `MtCmdRFRegAccessRead()`
  - `#else` → `UniCmdRFRegAccessRead()`
- **有源码：`MtCmdRFRegAccessRead()` / `UniCmdRFRegAccessRead()`**

### 2.69 net_ad_write_bulk_rf_reg (L4120-L4159)
- 批量写 RF 寄存器
- **有源码：`MtCmdRFRegAccessWrite()` / `UniCmdRFRegAccessWrite()`**

### 2.70 net_ad_read_ca53_reg (L4161-L4170)
- 功能：ioremap CA53 GPIO → 读寄存器 → iounmap
- **有源码：`RTMP_SYS_IO_READ32()`**

### 2.71 net_ad_write_ca53_reg (L4172-L4181)
- 同上，WRITE 版本
- **有源码：`RTMP_SYS_IO_WRITE32()`**

### 2.72 net_ad_read_write_eeprom (L4183-L4204)
- 调用：`RT28xx_EEPROM_READ16()` / `RT28xx_EEPROM_WRITE16()` → 闭源

### 2.73 net_ad_read_write_bulk_eeprom (L4206-L4247)
- 批量 EEPROM 读写（先停队列，操作完再启队列）

### 2.74 net_ad_get_free_efuse_block (L4249-L4291)
- 调用：`eFuseGetFreeBlockCount()` → 闭源

### 2.75 net_ad_w_cali_2_efuse / _bin / _i2c_eeprom (L4293-L4342)
- 调用：`rtmp_ee_write_to_efuse()` / `rtmp_ee_write_to_bin()` / `rtmp_ee_write_to_i2c_eeprom()` → 闭源

### 2.76 net_ad_mps_tx_operation (L4344-L4411)
- 功能：MPS TX 启停控制
- 调用：`net_ad_mps_load_setting()` + `net_ad_mps_dump_setting()`

### 2.77 net_ad_set_tmr (L4413-L4457)
- 功能：TMR（时序测量）参数设置
- 调用链：
  → `TmrUpdateParameter()` → `setTmrVerProc()` → `setTmrEnableProc()` → 闭源

### 2.78 net_ad_get_rxv_cnt / net_ad_get_rxv_content (L4459-L4493)
- 调用：`chip_get_rxv_cnt()` / `chip_get_rxv_content()` → 闭源

### 2.79 net_ad_rf_test_cb (L4495-L4853) ★RF测试回调
- 功能：处理 RF 测试事件（RDD/ICAP/PHY_ICS/RE_CALIBRATION/BYPASS）
- 事件类型：
  - `RDD_TEST_MODE`（L4538）：RDD 雷达检测日志
  - `#ifdef INTERNAL_CAPTURE_SUPPORT`（L4578）：ICAP 内部捕获
  - `#ifdef PHY_ICS_SUPPORT`（L4589）：PHY ICS 数据
  - `RE_CALIBRATION`（L4597）：重新校准数据（DNL/TSSI/RXGain/DPD/PreCal）
  - `CALIBRATION_BYPASS`（L4838）
- 条件编译（重校准阶段）：
  - `#if defined(MT7990) || defined(MT7992) || defined(MT7993)`（L4734）
  - `#if defined(PRE_CAL_MT7915_SUPPORT) || defined(PRE_CAL_MT7986_SUPPORT) || ...` 多芯片 PRE_CAL（L4760-4763）
  - `#if defined(PRE_CAL_MT7986_SUPPORT) || defined(PRE_CAL_MT7981_SUPPORT) || ...`（L4782-4784）

### 2.80 net_ad_insert_test_log (L4855-L4938)
- 功能：插入测试日志到 ring buffer
- 日志类型：`fTEST_LOG_RDD` → `net_ad_insert_rdd_log`

### 2.81 net_ad_insert_rdd_log (L4941-L4978)
- 功能：插入 RDD 雷达脉冲日志

### 2.82 net_ad_set_preamble (L4980-L5002)
- 功能：设置短前导码标志

### 2.83 net_ad_get_virtual_dev (L5004-L5021)
- 功能：返回 `&ad->ate_wdev`

### 2.84 net_ad_check_txv (L5023-L5089) ★TX向量检查
- 功能：通过 `chip_dbg->check_txv()` 打印 TX 向量
- **有源码：`chip_dbg->check_txv()` 函数指针**

### 2.85 net_ad_get_chip_capability (L5091-L5111)
- 调用：`chip_ops->get_chip_capability()` → 有源码函数指针

### 2.86 net_ad_get_rf_type_capability (L5113-L5137)
- 功能：读取天线数（排除 MT7915）

### 2.87 net_ad_set_test_mode_dnlk (L5139-L5172)
- 功能：进入 DNLK（数字预失真环路）测试模式
- 调用：`chip_ops->test_mode_dnlk()`（L5167）→ 有源码函数指针

### 2.88 net_ad_do_cal_item (L5174-L5218)
- 功能：执行校准项
- 分支：
  - `item == (1<<25)` → 2G DNL+TSSI → `net_ad_set_test_mode_dnlk()`
  - `item == (1<<26)` → 5G DNL+TSSI → `net_ad_set_test_mode_dnlk()`
  - 其他 → `MtCmdDoCalibration()` → **闭源 FW 命令**

### 2.89 net_ad_group_prek (L5220-L5254)
- 调用：`chip_ops->ate_group_prek()` → 有源码函数指针

### 2.90 net_ad_dpd_prek (L5257-L5290)
- 调用：`chip_ops->ate_dpd_prek()` → 有源码函数指针

### 2.91 net_ad_set (L5292-L5311)
- 调用：`MtCmdSetTestEngine()` → **闭源 FW 命令**

### 2.92 net_ad_get (L5313-L5332)
- 调用：`MtCmdGetTestEngine()` → **闭源 FW 命令**

### 2.93 net_ad_multi_inf_get_pAd_by_Band (L5334-L5346)
- 调用：`physical_device_get_mac_adapter_by_band()` → 闭源

---

## 三、条件编译全景表

| 条件编译宏 | 出现位置 | 覆盖路径 |
|-----------|---------|---------|
| `WHNAT_SUPPORT` | L455 | PLE 配额控制的 WHNAT 加速路径 |
| `CONFIG_AP_SUPPORT` | L1202, 1288, 1534, 1543, 1553, 1565, 1569, 1594, 1603, 1614, 1630, 1640, 1648, 1682, 1991, 2009 | AP 模式相关（MBSS, APStartUp, APStop, MAC地址） |
| `CONFIG_STA_SUPPORT` | L1996, 2014 | STA 模式相关（MAC 地址） |
| `CONFIG_6G_SUPPORT` | L1661 | 6G 非传输 BSSID 更新 |
| `GREENAP_SUPPORT` | L1717, 1754 | Green AP 节能 |
| `DOT11_HE_AX` | L1776, 1789, 1838, 1874, 1894, 1928, 2225, 2249, 2283, 2314, 2467 | HE/AX 模式 wdev 配置、WTBL 能力、速率参数 |
| `DOT11_VHT_AC` | L2242 | VHT AC RAInit |
| `TESTMODE_V1` | L1157, 1230 | V1 测试模式 wcid stack 搜索 |
| `CFG_BIG_ENDIAN` | L2639 | 大端序帧格式转换 |
| `TXBF_SUPPORT` | L2455, 3665, 3933 | TxBF 波束成形全套（共 13 个函数） |
| `RACTRL_FW_OFFLOAD_SUPPORT` | L2264, 2548, 2570 | FW 卸载速率控制 |
| `WIFI_UNIFIED_COMMAND` | L3265-3268, 3478, 3514, 3970, 4008, 4051, 4096, 4099, 4139, 4142 | 新旧命令接口切换 |
| `CONFIG_HW_HAL_OFFLOAD` | L3455 | HAL 卸载开关 |
| `MT7992_SKU_BE3600SDB` | L3050 | BE3600 SKU band 映射 |
| `INTERNAL_CAPTURE_SUPPORT` | L4578 | 内部捕获（ICAP） |
| `PHY_ICS_SUPPORT` | L4589 | PHY ICS 数据捕获 |
| `PRE_CAL_MT7915_SUPPORT` 等 7 个变体 | L4760-4763 | 各芯片 PRE_CAL / DPD 校准 |
| `MT7990`, `MT7992`, `MT7993` | L4734 | 平台特定 RX 增益校准偏移 |

---

## 四、有源码汇总

### 4.1 函数指针表（通过结构体间接调用）

| 函数指针 | 所属结构体 | 在本文中用途 | 调用位置 |
|---------|-----------|------------|---------|
| `arch_ops->ate_hw_tx` | `RTMP_ARCH_OP` | ATE 硬件发送（非卸载路径） | L1137 |
| `arch_ops->hw_tx` | `RTMP_ARCH_OP` | 硬件发送（卸载路径 v2/v3） | L1209, L1295 |
| `qm_ops->enq_mgmtq_pkt` | `qm_ops` | 管理帧入队 | L1086 |
| `qm_ops->sta_clean_queue` | `qm_ops` | STA 队列清理 | L3575 |
| `qm_ops->bss_clean_queue` | `qm_ops` | BSS 队列清理 | L3581 |
| `chip_ops->get_testmode_chip_info` | `RTMP_CHIP_OP` | 获取芯片信息 | L2969 |
| `chip_ops->get_chip_capability` | `RTMP_CHIP_OP` | 获取芯片能力 | L5108 |
| `chip_ops->testmode_disable_mlo` | `RTMP_CHIP_OP` | 禁用 MLO | L3659 |
| `chip_ops->test_mode_dnlk` | `RTMP_CHIP_OP` | DNLK 测试模式 | L5167 |
| `chip_ops->ate_group_prek` | `RTMP_CHIP_OP` | 组预校准 | L5244 |
| `chip_ops->ate_dpd_prek` | `RTMP_CHIP_OP` | DPD 预校准 | L5281 |
| `chip_dbg->check_txv` | `RTMP_CHIP_DBG` | TX 向量调试打印 | L5050-5084 |
| `ops->op_set_tr_mac` | `test_operation` | TR MAC 设置 | L3595 |

### 4.2 MtCmd* / UniCmd* FW 命令（直接调用）

| 函数 | 用途 | 在本文位置 |
|------|------|-----------|
| `MtCmdTxPowerSKUCtrl()` | SKU 功率控制 | L3120 |
| `MtCmdTxPowerDropCtrl()` | 功率跌落控制 | L3139 |
| `MtCmdTxPowerPercentCtrl()` | 功率百分比控制 | L3158 |
| `MtCmdTxBfBackoffCtrl()` | TXBF 回退控制 | L3177 |
| `WtblDwSet()` | WTBL 寄存器写 | L3248 |
| `MtCmdATETest()` / `UniCmdATETest()` | ATE WTBL 配置命令 | L3457, L3460 |
| `MtCmdRFRegAccessRead()` / `UniCmdRFRegAccessRead()` | RF 寄存器读 | L4097, L4099 |
| `MtCmdRFRegAccessWrite()` / `UniCmdRFRegAccessWrite()` | RF 寄存器写 | L4140, L4142 |
| `UniCmdMultipleMacRegAccessRead()` | MAC 批量寄存器读（DSP） | L3979, L4060 |
| `UniCmdMultipleMacRegAccessWrite()` | MAC 批量寄存器写（DSP） | L4016 |
| `MtCmdDoCalibration()` | 校准命令 | L5210 |
| `MtCmdSetTestEngine()` | 测试引擎设置 | L5305 |
| `MtCmdGetTestEngine()` | 测试引擎获取 | L5326 |
| `CmdTxBfTxApplyCtrl()` | TXBF 应用控制 | L3726 |
| `CmdTxBfLnaGain()` | TXBF LNA 增益 | L3751 |
| `CmdITxBfPhaseComp()` | IBF 相位补偿 | L3769 |
| `CmdITxBfPhaseCal()` | IBF 相位校准 | L3871 |
| `CmdETxBfPfmuProfileDataWrite20MAll()` | TxBF profile 写 | L3900, L3925 |
| `TxBfProfileTagRead()` | TxBF profile tag 读 | L3793 |
| `TxBfProfileTag_McsThd()` | TxBF MCS 阈值 | L3811 |
| `Set_StaRecBfUpdate()` | STA 记录 BF 更新 | L3830 |
| `Set_StaRecBfRead()` | STA 记录 BF 读 | L3847 |

### 4.3 IO 读写宏（寄存器层）

| 宏 | 分类 | 用途 | 位置 |
|----|------|------|------|
| `MAC_IO_READ32` / `MAC_IO_WRITE32` | MAC | MAC 层寄存器 | L1439, 1494, 2914 |
| `HIF_IO_READ32` / `HIF_IO_WRITE32` | HIF | HIF 层寄存器 | L1443, 1498 |
| `PHY_IO_READ32` / `PHY_IO_WRITE32` | PHY | PHY 层寄存器 | L1447, 1502 |
| `HW_IO_READ32` / `HW_IO_WRITE32` | HW | 硬件层寄存器 | L1451, 1506 |
| `MCU_IO_READ32` / `MCU_IO_WRITE32` | MCU | MCU 固件寄存器 | L1455, 1510 |
| `RTMP_IO_READ32` / `RTMP_IO_WRITE32` | 通用 | 通用 IO | L3987, 4022, 4067 |
| `RTMP_SYS_IO_READ32` / `RTMP_SYS_IO_WRITE32` | 系统 | 系统 IO（ioremap） | L4168, 4179 |
| `RT28xx_EEPROM_READ16` / `RT28xx_EEPROM_WRITE16` | EEPROM | EEPROM 读写 | L4198, 4201, 4228, 4240 |

### 4.4 其他有源码函数

| 函数 | 用途 | 位置 |
|------|------|------|
| `wifi_sys_open/close/linkup/linkdown/conn_act` | WiFi 系统接口 | L1038, 1064, 2024, 2056, 2237 |
| `MlmeRadioOn` | MLME 无线开启 | L1048 |
| `NICInitializeAdapter` | 适配器初始化 | L1607 |
| `APStartUp` / `APStop` | AP 启停 | L1615, 1683 |
| `AsicUpdateBASession` | BA Session 更新 | L2255 |
| `AsicSetWmmParam` | WMM 参数设置 | L3516-3546 |
| `AsicDevInfoUpdate` | 设备信息更新 | L3638 |
| `AsicBssInfoUpdate` | BSS 信息更新 | L3701 |
| `send_mlme_pkt` | 管理帧发送 | L2786 |
| `RAParamUpdate` | 速率参数更新 | L2342, 2575 |
| `RAInit` | 速率自适应初始化 | L2244 |
| `MacTableInsertEntry` / `MacTableDeleteEntry` | MAC 表操作 | L2111, 2176 |
| `MlmeLpEnter` / `MlmeLpExit` | 低功耗控制 | L3947, 3949 |
| `RTMPAllocateNdisPacket` / `RTMPFreeNdisPacket` | NDIS 包分配释放 | L2687, 2716 |
| `TmrUpdateParameter` / `setTmrVerProc` / `setTmrEnableProc` | TMR 参数 | L4448-4454 |
| `eFuseGetFreeBlockCount` | eFuse 空闲块查询 | L4268 |
| `rtmp_ee_write_to_efuse/bin/i2c_eeprom` | 校准数据持久化 | L4305, 4322, 4339 |
| `chip_get_rxv_cnt` / `chip_get_rxv_content` | RXV 统计 | L4472, 4490 |

---

## 五、调用链图（简略）

```
ATE Agent / Test Engine
    │
    ├── net_ad_init_thread() ──→ sys_ad_init_os_task() ──→ kthread_create
    │                               └── sys_ad_attach_os_task(net_ad_thread)
    │
    ├── net_ad_init_wdev() ──→ wdev_init()
    │                           └── wdev_ops_register(serv_wdev_ops)
    │                               └── ate_tx = net_ad_tx | v2 | v3
    │
    ├── net_ad_startup_ap() ──→ NICInitializeAdapter()
    │                            └── APStartUp()
    │
    ├── net_ad_update_wdev() ──→ wlan_config_set_*() + wdev_attr_update()
    │
    ├── net_ad_alloc_wtbl() ──→ MacTableInsertEntry()
    ├── net_ad_apply_wtbl() ──→ AsicUpdateBASession() + RAParamUpdate()
    ├── net_ad_cfg_wtbl() ──→ MtCmdATETest() / UniCmdATETest()
    │
    ├── net_ad_compose_pkt() ──→ net_ad_init_payload()
    ├── net_ad_alloc_pkt() ──→ RTMPAllocateNdisPacket()
    │
    ├── net_ad_tx()          ──→ arch_ops->ate_hw_tx()    [non-offload]
    ├── net_ad_tx_v2()       ──→ arch_ops->hw_tx()        [offload, MT7915/etc]
    ├── net_ad_tx_v3()       ──→ arch_ops->hw_tx()        [offload, BELLWETHER]
    │
    ├── net_ad_enq_pkt()     ──→ send_mlme_pkt()
    ├── net_ad_post_tx()     ──→ wakeup thread / tasklet
    │
    ├── net_ad_thread()      ──→ net_ad_thread_handler()
    │                               └── net_ad_enq_pkt() [loop]
    │
    ├── net_ad_backup_cr() / net_ad_restore_cr()
    │       └── MAC_IO_READ32 / HIF_IO_READ32 / PHY_IO_READ32 / HW_IO_READ32 / MCU_IO_READ32
    │
    ├── net_ad_read_mac_bbp_reg() / net_ad_write_mac_bbp_reg()
    │       └── RTMP_IO_READ32 / WRITE32  or  UniCmdMultipleMacRegAccess*
    │
    ├── net_ad_read_bulk_rf_reg() / net_ad_write_bulk_rf_reg()
    │       └── MtCmdRFRegAccess* / UniCmdRFRegAccess*
    │
    ├── net_ad_set_txpwr_*() ──→ MtCmdTxPower*Ctrl()
    ├── net_ad_do_cal_item() ──→ MtCmdDoCalibration()
    ├── net_ad_set/get()      ──→ MtCmdSet/GetTestEngine()
    │
    ├── net_ad_rf_test_cb()  ──→ FW event handler (RDD / RE_CAL / ICAP / PHY_ICS)
    │
    └── TXBF functions (13) ──→ CmdTxBf*() / AsicBssInfoUpdate() / Set_StaRecBf*()
```

---

## 六、关键发现与架构结论

### 6.1 OSAL 层角色
`net_adaption_logan.c` 是 **OSAL（操作系统适配层）的 Logan 实现**，属于 ATE 测试框架的 **"glue"（胶水层）** 代码。它不直接操作硬件寄存器（少数 IO 宏除外），而是通过以下 4 种机制调用有源码：
1. **函数指针表**（arch_ops / chip_ops / qm_ops / chip_dbg）
2. **FW 命令函数**（MtCmd* / UniCmd*）
3. **IO 读写宏**（MAC_IO_READ32 等）
4. **闭源封装函数**（wifi_sys_*、Asic*、Mlme*、APStartUp 等）

### 6.2 三条 TX 路径
| 路径 | 函数 | 目标芯片 | 最后一步 |
|------|------|---------|---------|
| 非卸载 | `net_ad_tx` | 通用（ATE legacy） | `arch_ops->ate_hw_tx` |
| 卸载 v2 | `net_ad_tx_v2` | MT7915/MT7986/MT7916/MT7981 | `arch_ops->hw_tx` |
| 卸载 v3 | `net_ad_tx_v3` | BELLWETHER(MT7988) | `arch_ops->hw_tx` + fr_tbl |

### 6.3 寄存器访问架构
```
net_ad_backup_cr / restore_cr ──→ MAC / HIF / PHY / HW / MCU 分类 IO 宏
net_ad_read/write_mac_bbp_reg ──→ 统一 RTMP_IO 或 WM 命令
net_ad_read/write_bulk_rf_reg ──→ MtCmdRFRegAccess*（走 FW 命令）
```

### 6.4 校准数据流
```
FW 事件 (RE_CALIBRATION)
    │
    └── net_ad_rf_test_cb()
        ├── DNL  → ad->TxDnlCal + ad->DnlCalOfst
        ├── TSSI → ad->TssiCal2G / TssiCal5G
        ├── RX Gain → ad->RXGainCal
        ├── PreCal → ad->PreCalImage
        └── TxDPD → ad->TxDPDImage
            │
            └── net_ad_w_cali_2_efuse / bin / i2c_eeprom → rtmp_ee_write_to_*
```

### 6.5 芯片平台适配点
`net_ad_get_band_mode()` 中包含了 6 种芯片平台的 band 映射逻辑：
MT7915、MT7986、MT7916、MT7981、BELLWETHER(MT7988)、MT7990、MT7992、MT7993

并且 `net_ad_cfg_wtbl()` 通过 `switch(tx_mode)` 支持 HTMIX / HTGREENFIELD / VHT / HE_SU / EHT_MU 五种模式。

---

## 七、有源码数据统计

| 闭源类型 | 数量 | 典型示例 |
|---------|------|---------|
| 函数指针（struct 间接） | 14 | `arch_ops->hw_tx` |
| FW 命令函数（MtCmd*/UniCmd*） | 23 | `MtCmdATETest`, `MtCmdDoCalibration` |
| IO 读写宏 | 12 | `MAC_IO_READ32`, `RTMP_IO_READ32` |
| 其他闭源封装函数 | 30+ | `wifi_sys_open`, `AsicUpdateBASession`, `APStartUp` |
| **合计有源码调用点** | **~80+** | |

---

*报告生成时间：2026-07-11*
*阅读方式：每 100 行为一节，每 300 行输出中间报告，逐行分析全部 5346 行*
*覆盖了文件中所有 #ifdef/#ifndef 条件编译分支*
