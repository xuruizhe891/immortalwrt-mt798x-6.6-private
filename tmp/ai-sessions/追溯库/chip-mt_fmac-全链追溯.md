# mt_fmac.c 全链追溯报告

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mac_mt/mt_fmac.c`
**总行数**: 3986
**分析日期**: 2026-07-11
**SDK 类型**: MediaTek WiFi 7 (mt_wifi7) SDK - 开源 C 源码 + 芯片固件有源码

---

## 一、文件结构总览

| 行号范围 | 函数/数据 | 作用域 | 条件编译 | 类型 |
|---|---|---|---|---|
| 1-17 | 版权声明 | — | — | 注释 |
| 18-19 | `#include` 头文件 | 全局 | — | 头文件引用 |
| 22-35 | `extern` 外部声明 | 全局 | DATA_TXPWR_CTRL | 数据 |
| 37-384 | `mtf_dump_tmac_info()` | 全局 | — | TX 描述符 dump |
| 386-437 | `mtf_dump_txp_info()` | static | `#ifndef HWIFI_SUPPORT` | TXP dump |
| 439-466 | `mtf_dump_rxinfo()` | 全局 | — | RX info dump |
| 468-609 | `mtf_dump_rmac_info_normal()` | static | — | RXD normal dump |
| 611-635 | `mtf_dump_rmac_info_for_ICVERR()` | 全局 | — | ICV 错误 dump |
| 637-640 | `dump_rmac_info_txs()` | static | — | TXS dump (stub) |
| 643-744 | `dump_rmac_info_rxv()` | static | — | RXV 向量 dump |
| 747-750 | `dump_rmac_info_rfb()` | static | — | RFB dump (stub) |
| 753-756 | `dump_rmac_info_tmr()` | static | — | TMR dump (stub) |
| 759-795 | `mtf_dump_rmac_info()` | 全局 | — | RMAC 调度器 |
| 798-832 | `mtf_dump_txs()` | 全局 | — | TXS dump (Format0/1) |
| 834-869 | `mtf_dump_dmac_amsdu_info()` | 全局 | — | AMSDU info |
| 871-881 | `mtf_update_raw_counters()` | 全局 | ERR_RECOVERY | 原始计数器 |
| 883-890 | `mtf_read_channel_stat_registers()` | 全局 | ZERO_PKT_LOSS_SUPPORT | 信道统计 |
| 907-928 | 速率宏定义 | — | — | 宏 |
| 931-966 | `mtf_get_nsts_by_mcs()` | 全局 | — | NSTS 计算 |
| 968-1020 | WMM-AC-HWQ 映射表 | static | — | 数据 |
| 1022-1027 | `mtf_get_hwq_from_ac()` | 全局 | — | 队列映射 |
| 1029-1261 | `mtf_write_tmac_info_fixed_rate()` | 全局 | — | TXD 写入 |
| 1263-1317 | `mtf_tx_rate_to_tmi_rate()` | 全局 | — | 速率编码转换 |
| 1319-1329 | `random_write_qidx()` | 全局 | RANDOM_PKT_GEN | 随机测试 |
| 1331-1349 | `mtf_dump_wtbl_base_info/info()` | 全局 | — | WTBL dump |
| 1352-1371 | `mtf_get_wtbl_entry234()` | 全局 | — | WTBL 查询 |
| 1379-1385 | `mtf_init_wtbl()` | 全局 | — | WTBL 初始化 |
| 1387-1392 | `mtf_show_mac_info()` | 全局 | — | MAC 版本 |
| 1395-1406 | `mtf_get_packet_type()` | 全局 | CFG_BIG_ENDIAN | 包类型 |
| 1408-1528 | `mtf_trans_rxd_into_radiotap()` | 全局 | SNIFFER_RADIOTAP_SUPPORT | 抓包 radiotap |
| 1530-1550 | `mtf_get_snr()` | 全局 | — | SNR 计算 |
| 1552-2059 | `mtf_trans_rxd_into_rxblk()` | 全局 | 多重条件编译 | RXD → RX_BLK 核心 |
| 2061-2256 | `tx_free_v1/v2_notify_handler()` | static | `#ifndef HWIFI_SUPPORT` | TX token 释放 v1/v2 |
| 2258-2412 | `tx_free_v3_notify_handler()` | static | `#ifndef HWIFI_SUPPORT` | TX token 释放 v3 (MT7986) |
| 2414-2510 | `tx_free_v0_notify_handler()` | static | `#ifndef HWIFI_SUPPORT` | TX token 释放 v0 (legacy) |
| 2513-2664 | `mtf_v0/v1/v2/v3_txdone_handle()` | static | `#ifndef HWIFI_SUPPORT` | TX done 事件处理 |
| 2666-2689 | `mtf_txdone_handle()` | inline 全局 | `#ifndef HWIFI_SUPPORT` | TX done 调度器 |
| 2691-2703 | `mtf_wa_cpu_update()` | 全局 | WFDMA_WED_COMPATIBLE | WED CPU 更新 |
| 2705-2852 | `mtf_txs_handler()` | 全局 | PKTLOSS_CHK | TXS 事件处理 |
| 2854-2887 | `mtf_rx_event_handler()` | 全局 | — | FW RX 事件处理 |
| 2889-3013 | `mtf_fill_txd_header/cmd_header()` | static/全局 | `#ifndef HWIFI_SUPPORT` + WIFI_UNIFIED_COMMAND | CMD TXD 填充 |
| 3015-3028 | `mtf_rxv_handler()` | 全局 | — | RXV 处理（→ chip_parse_rxv_packet） |
| 3030-3044 | `mtf_calculate_ecc()` | 全局 | WIFI_UNIFIED_COMMAND | ECC 计算 |
| 3046-3089 | `wtbl_update_pwr_offset()` | 全局 | MGMT_TXPWR_CTRL | WTBL 功率更新 |
| 3091-3311 | `mtf_txpower_boost*()` | 全局 | TX_POWER_CONTROL_SUPPORT | 功率提升控制 |
| 3313-3382 | `mtf_txpower_boost_rate_type/power_cat_type()` | 全局 | TX_POWER_CONTROL_SUPPORT | 功率类别映射 |
| 3384-3488 | `mtf_txpower_boost_profile()` | 全局 | TX_POWER_CONTROL_SUPPORT | profile 解析 |
| 3491-3524 | `mtf_txpower_sku_cfg_para()` | 全局 | SINGLE_SKU_V2 | SKU 参数配置 |
| 3525-3567 | `mtf_txpower_show_info()` | 全局 | — | 功率信息显示 |
| 3569-3985 | `mtf_txpower_all_rate_info()` | 全局 | DATA_TXPWR_CTRL / MGMT_TXPWR_CTRL / DOT11_EHT_BE | 全速率功率显示 |

---

## 二、调用链分析

### 2.1 发送路径 (TX)

```
上层驱动 (OS/netdev)
    ↓
[mtf_write_tmac_info_fixed_rate()]  (行 1029)
    ├── hc_get_chip_cap()          ← hdev_ctrl.c (开源)
    ├── entry_get()                ← mgmt_entrytb (开源)
    ├── tr_entry_get()             ← mgmt_entrytb
    ├── tmi_rate_map_cck_lp[]      ← extern (外部定义)
    └── mtf_tx_rate_to_tmi_rate()  (行 1263, 本文件)
        └── TMI_TX_RATE_HE_VAL / HT_VAL / VHT_VAL 宏
    
[mtf_fill_txd_header()]  (行 2890)  [ifndef HWIFI_SUPPORT]
    └── 填充 TXD (cmd/mgmt frame)

[mtf_fill_cmd_header() / mtf_fill_uni_cmd_header()]  (行 2964/2922)
    └── mtf_fill_txd_header() + FW_TXD / UNI_CMD_HEADER 填充
```

**发送完成 (TX Done)：**
```
硬件中断 → mtf_txdone_handle()  (行 2666)
    ├── ver==MT7615/MT7622 → mtf_v0_txdone_handle()  (行 2620)
    │   └── tx_free_v0_notify_handler()  (行 2414)
    │       └── token_tx_deq() → RELEASE_NDIS_PACKET()
    ├── ver==MT7986/MT7916/MT7981 → mtf_v3_txdone_handle()  (行 2586)
    │   └── tx_free_v3_notify_handler()  (行 2258)
    │       └── token_tx_deq() → RELEASE_NDIS_PACKET()
    ├── ver==MT7915_E2 → mtf_v2_txdone_handle()
    │   └── tx_free_v2_notify_handler()
    └── ver==MT7915_E1 → mtf_v1_txdone_handle()
        └── tx_free_v1_notify_handler()
```

### 2.2 接收路径 (RX)

```
硬件 → DMA → 中断
    ↓
[mtf_trans_rxd_into_rxblk()]  (行 1552)  ← 核心 RX 解析
    ├── mtf_dump_rmac_info_normal()    (VERIFICATION_MODE 调试)
    ├── 解析 RXD Group0~Group5 (条件编译分组)
    │   ├── RXD_GROUP4_VLD → rxd_grp4 (FC)
    │   ├── RXD_GROUP1_VLD → rxd_grp1 (PN)
    │   ├── RXD_GROUP2_VLD → rxd_grp2 (timestamp)
    │   ├── RXD_GROUP3_VLD → rxd_grp3 (rx_rate)
    │   └── RXD_GROUP5_VLD → rxd_grp5 (rx_mode)
    ├── 填充 RX_BLK 字段 (MPDUtotalByteCnt, wcid, bss_idx, sec_mode, key_idx, ...)
    ├── mtf_get_snr()                 (WIFI_DIAG / TR181_SUPPORT)
    ├── FC 解析 → Addr1/Addr2/Addr3/Addr4
    ├── PN 提取 (CCMP_PN)
    ├── RCPI → RSSI 转换
    └── RX 速率 profiling (tr_ctl)

[mtf_trans_rxd_into_radiotap()]  (行 1426)  [SNIFFER_RADIOTAP_SUPPORT]
    ├── 解析 RXD Group 结构
    ├── HAL_MAC_CONNAC2X_* 宏提取字段
    └── radiotap_fill_field()

[mtf_rx_event_handler()]  (行 2854)
    ├── EVENT_RXD 解析
    ├── AndesAllocCmdMsg / AndesAppendCmdMsg
    └── AndesMTRxProcessEvent()
```

### 2.3 TXS 路径

```
硬件 TXS 事件 → mtf_txs_handler()  (行 2705)
    ├── 解析 txs_header + txs_frame
    ├── 更新 tr_cnt (me/re/le/be/txop_limit_error/baf)
    └── Format0/1/2 TXS 信息 dump
```

### 2.4 RXV 路径

```
mtf_rxv_handler()  (行 3015)
    └── chip_parse_rxv_packet()  ← cmm_chip.c (开源)
```

### 2.5 WTBL 管理

```
mtf_init_wtbl()  (行 1379)
    ├── WTBL_BASE_ADDR + 偏移
    └── hc_get_chip_wtbl_max_num()

mtf_dump_wtbl_base_info() / mtf_dump_wtbl_info()  (行 1331/1341)
    └── chip_dbg->dump_wtbl_base_info / dump_wtbl_info  ← 函数指针
        └── 回退: "Not supported"

wtbl_update_pwr_offset()  (行 3047)  [MGMT_TXPWR_CTRL]
    └── CmdExtWtblUpdate()
```

### 2.6 功率控制

```
mtf_txpower_boost()  (行 3092)  [TX_POWER_CONTROL_SUPPORT]
    └── TxPwrUpCtrl()  × N (CCK, OFDM, HT20/40, VHT20/40/80/160, RU26/52/.../996X2)

mtf_txpower_boost_ctrl()  (行 3146)
    └── os_move_mem()  ← parameter copy

mtf_txpower_boost_info()  (行 3230)
    └── MTWF_PRINT()  ← debug dump

mtf_txpower_boost_profile()  (行 3384)
    └── RTMPGetKeyParameter() + rstrtok/strsep 解析

mtf_txpower_all_rate_info()  (行 3569)
    ├── [MGMT_TXPWR_CTRL] 保存 MgmtTxPwr
    ├── [DATA_TXPWR_CTRL] 更新 MinPwrlimitperRate
    └── [DOT11_EHT_BE] EHT 功率显示
```

---

## 三、条件编译分支全景

本文件使用 **46 个条件编译块**，覆盖以下功能开关：

| 条件宏 | 出现次数 | 功能 |
|---|---|---|
| `HWIFI_SUPPORT` | 2 | 控制 WFDMA/WED TX 完成处理（#ifndef 时启用本文件实现） |
| `DATA_TXPWR_CTRL` | 14 | 数据功率限制控制 |
| `CFG_BIG_ENDIAN` | 10 | 大端序字节序转换 |
| `CONFIG_ATE` | 5 | 产测模式 |
| `CONFIG_WLAN_SERVICE` | 4 | WLAN service 测试框架 |
| `CONFIG_HOTSPOT_R2` / `CONFIG_PROXY_ARP` | 4 | Hotspot 2.0 / Proxy ARP |
| `EAP_STATS_SUPPORT` | 4 | EAP 统计 |
| `VERIFICATION_MODE` | 2 | 验证模式调试 |
| `QOS_R1` / `MAP_R2` / `MAP_R3` | 3 | QoS/MAP 规范 |
| `WIFI_UNIFIED_COMMAND` | 3 | 统一命令接口 |
| `DOT11_EHT_BE` | 1 | Wi-Fi 7 EHT (802.11be) |
| `SINGLE_SKU_V2` | 1 | 单 SKU V2 |
| `TX_POWER_CONTROL_SUPPORT` | 1 | 功率控制 |
| `MGMT_TXPWR_CTRL` | 2 | 管理帧功率 |
| `ERR_RECOVERY` | 1 | 错误恢复 |
| `ZERO_PKT_LOSS_SUPPORT` | 1 | 零丢包 |
| `MT7915_E1_WORKAROUND` | 1 | MT7915 E1 芯片勘误 |
| `CONFIG_AP_SUPPORT` | 1 | AP 模式 |
| `RANDOM_PKT_GEN` | 1 | 随机包生成测试 |
| `SNIFFER_RADIOTAP_SUPPORT` | 1 | 嗅探器 radiotap |
| `VLAN_SUPPORT` | 1 | VLAN |
| `CONFIG_6G_SUPPORT` | 1 | 6GHz 信道 |
| `RATE_PRIOR_SUPPORT` | 1 | 速率优先级 |
| `WIFI_DIAG` / `TR181_SUPPORT` | 1 | WiFi 诊断 |
| `WFDMA_WED_COMPATIBLE` | 1 | WED 兼容 |
| `WHNAT_SUPPORT` | 1 | HW NAT |
| `PKTLOSS_CHK` | 1 | 丢包检测 |
| `CONFIG_TRACE_SUPPORT` | 1 | 跟踪 |
| `EAP_ENHANCE_STATS_SUPPORT` | 1 | EAP 增强统计 |
| `APCLI_SUPPORT` | 1 | AP Client |
| `WIFI_TWT_SUPPORT` | 1 | TWT |

---

## 四、有源码分析

### 4.1 层次架构

```
┌──────────────────────────────────────────────────────────────┐
│  OS 网络栈 (kernel netdev)                                    │
├──────────────────────────────────────────────────────────────┤
│  mt_fmac.c ← 本文件 (3986行，开源 C)                        │
│  函数命名: mtf_*                                              │
├──────────────────────────────────────────────────────────────┤
│  hw_ctrl/ 层 (开源 C)                                        │
│  ├── hdev_ctrl.c (2507行) — hc_get_chip_cap / hc_get_*      │
│  ├── cmm_chip.c — chip_parse_rxv_packet / chip_update_*      │
│  ├── hw_ctrl.c / hw_ctrl_cmd.c                               │
│  └── hw_ctrl_basic.c / hw_ctrl_ops_v1/v2.c                   │
├──────────────────────────────────────────────────────────────┤
│  include/ 层 (开源 C 头文件)                                   │
│  ├── hdev_ctrl.h — RTMP_CHIP_CAP 结构定义                     │
│  └── hw_ctrl/cmm_chip.h — chip_* 函数声明                     │
├─ - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -│
│  ★ 有源码 ★                                               │
├─ - - - - - - - - - - - - - - - - - - - - - - - - - - - - - -│
│  MMIO 硬件寄存器访问层 (硬件地址映射 + bit 定义)              │
│  寄存器地址宏: AMSDU_PACK_1_MSDU_CNT, WTBL_BASE_ADDR 等      │
│                                                              │
│  芯片固件 (firmware blobs in dl/)                             │
│  mt7981_20220425-4c770b-obj.tar.xz (预编译对象)              │
│  mt7986-7.6.7.0-20221209-b9c02f-obj.tar.xz                   │
│  mt798x-7.6.6.1-src.tar.xz                                    │
│  mt7990 / mt7992 等                                           │
└──────────────────────────────────────────────────────────────┘
```

### 4.2 有源码关键点

文件 `mt_fmac.c` **本身是完整的开源 C 源码**，没有预编译对象。有源码体现在：

1. **硬件寄存器定义** (`#define` 宏如 `TXD_TX_BYTE_COUNT_MASK`) — 虽在头文件中以源码形式呈现，但反映的是未公开的硬件寄存器布局
2. **MMIO 访问宏** (`RTMP_IO_READ32`, line 842-849) — 通过 `hdev_ctrl` 抽象层访问物理寄存器
3. **芯片固件二进制** — 驱动通过 `cmd_msg` 与 MCU 命令通信（有源码）（`mtf_fill_cmd_header` → FW_TXD），固件本体是有源码的
4. **预编译对象** — `dl/` 目录下的 `*-obj.tar.xz` 包含预编译的芯片初始化代码
5. **函数指针抽象** — `chip_dbg->dump_wtbl_base_info` (line 1335) 通过函数指针调用，具体实现可能在预编译对象中

### 4.3 有源码跨越点汇总

| 本文件符号 | 调用的外部符号 | 目标文件 | 边界类型 |
|---|---|---|---|
| `hc_get_chip_cap()` | `hdev_ctrl.c` | hdev_ctrl.c | 开源 → 开源 |
| `hc_get_chip_dbg()` | `hdev_ctrl.c` | hdev_ctrl.c | 开源 → 开源 |
| `hc_get_arch_ops()` | `hdev_ctrl.c` | hdev_ctrl.c | 开源 → 开源 |
| `hc_get_hw_band_idx()` | `hdev_ctrl.c` | hdev_ctrl.c | 开源 → 开源 |
| `hc_get_ct_cb()` | `hdev_ctrl.c` | hdev_ctrl.c | 开源 → 开源 |
| `hc_get_chip_wtbl_max_num()` | `hdev_ctrl.c` | hdev_ctrl.c | 开源 → 开源 |
| `chip_update_ampdu_raw_counters()` | `cmm_chip.c` | cmm_chip.c | 开源 → 开源 |
| `chip_read_channel_stat_registers()` | `cmm_chip.c` | cmm_chip.c | 开源 → 开源 |
| `chip_parse_rxv_packet()` | `cmm_chip.c` | cmm_chip.c | 开源 → 开源 |
| `AndesAllocCmdMsg/AppendCmdMsg/MTRxProcessEvent` | `sr_cmd.c` | sr_cmd.c (414794行) | 开源 → 开源 |
| `chip_dbg->dump_wtbl_*` | 函数指针 | 可能预编译对象 | 开源 → **有源码可能** |
| `arch_ops->arch_txpower_boost_info_V1` | 函数指针 | hw_ctrl_ops_v1.c | 开源 → 开源 |
| `CmdExtWtblUpdate` | hw_ctrl_cmd.c | hw_ctrl_cmd.c | 开源 → 开源 |
| `TxPwrUpCtrl` | hw_ctrl.c | hw_ctrl.c | 开源 → 开源 |
| `RTMP_IO_READ32` | MMIO 宏 | 寄存器映射 | 开源 → **硬件有源码** |
| 固件命令 (`mtf_fill_cmd_header`) | MCU 固件 | dl/*.bin | 开源 → **固件有源码** |

---

## 五、逐行关键位置索引

| 行号 | 内容 | 说明 |
|---|---|---|
| 37 | `mtf_dump_tmac_info()` | TXD 描述符全字段解析入口 |
| 289 (if FR) | 固定速率 TXD DW6 字段 | 条件分支 |
| 333 (if VTA==0) | SW TX Time vs TXD Arrival Time | 条件分支 |
| 386 | `#ifndef HWIFI_SUPPORT` | 第一个条件编译大块（TXP dump） |
| 468-609 | `mtf_dump_rmac_info_normal()` | RXD Group0 全字段解析 |
| 637-756 | `dump_rmac_info_*()` | TXS/RXV/RFB/TMR stub |
| 769 (switch pkt_type) | RMAC RXD 调度器 | 分派到 txs/rxv/normal/rfb/tmr |
| 842-849 | `RTMP_IO_READ32` 寄存器读取 | 有源码硬件寄存器边界 |
| 873-876 | `#ifdef ERR_RECOVERY` | 错误恢复保护 |
| 907-928 | TMI 速率宏 | TMI_TX_RATE_*_VAL |
| 1029-1261 | `mtf_write_tmac_info_fixed_rate()` | TXD 写入核心 |
| 1263-1317 | `mtf_tx_rate_to_tmi_rate()` | 速率模式→TMI 编码 |
| 1401-1403 | `#ifdef CFG_BIG_ENDIAN` | 大端序群组 1 |
| 1425-1528 | `#ifdef SNIFFER_RADIOTAP_SUPPORT` | 嗅探器 |
| 1552-2059 | `mtf_trans_rxd_into_rxblk()` | RX 核心转换（最大函数） |
| 1882-2054 | RX 速率 profiling | CCK/OFDM/HT/VHT/HE 分类 |
| 2061-2689 | `#ifndef HWIFI_SUPPORT` | 最大条件块：TX done 处理 |
| 2666-2688 | `mtf_txdone_handle()` | TX done 版本调度器 |
| 2705-2852 | `mtf_txs_handler()` | TXS 统计 |
| 2889-3013 | `#ifndef HWIFI_SUPPORT` | CMD TXD 填充 |
| 3015-3028 | `mtf_rxv_handler()` | RXV → `chip_parse_rxv_packet()` |
| 3030-3044 | `mtf_calculate_ecc()` | ECC 计算（UniCmd 分支） |
| 3091-3311 | `TX_POWER_CONTROL_SUPPORT` | 功率提升块 |
| 3491-3524 | `SINGLE_SKU_V2` | SKU 参数 |
| 3569-3985 | `mtf_txpower_all_rate_info()` | 全速率功率显示（含 DOT11_EHT_BE） |
| 3811-3968 | `#ifdef DOT11_EHT_BE` | Wi-Fi 7 EHT 功率 |

---

## 六、关键数据结构溯源

| 数据结构/类型 | 定义位置 | 用途 |
|---|---|---|
| `struct txd_l` | header 中 | TX 描述符 (low-level) |
| `TMAC_TXD_L` | header 中 | TX MAC 描述符 |
| `struct rxd_grp_0~5` | header 中 | RX 描述符分组 |
| `MAC_TX_PKT_T` | header 中 | TX 包结构 |
| `struct _RXINFO_STRUC` | header 中 | RX 信息 |
| `RXV_DWORD0/1`, `RX_VECTOR1_*` | header 中 | RX 向量 |
| `TXS_STRUC` | header 中 | TXS 状态 |
| `struct _RX_BLK` | header 中 | RX 块 |
| `struct wtbl_entry` | header 中 | 无线表入口 |
| `struct _RTMP_CHIP_CAP` | `include/hdev_ctrl.h` | 芯片能力 |
| `struct _RTMP_CHIP_DBG` | `include/hdev_ctrl.h` | Debug 函数指针 |
| `struct _RTMP_ARCH_OP` | `include/hdev_ctrl.h` | 架构操作函数指针 |

---

## 七、总结

### 调用链全景 (TX/RX 简化)

```
TX: 上层 → [mtf_write_tmac_info_fixed_rate] → TXD → [hc_*] → MMIO → 硬件 → TXS → [mtf_txs_handler]
RX: 硬件 → MMIO → [mtf_trans_rxd_into_rxblk] → RX_BLK → 上层网络栈
FW CMD: 上层 → [mtf_fill_cmd_header] → cmd_msg → AndesAppendCmdMsg → 固件

有源码: MMIO 寄存器访问层 + 芯片固件 + dl/ 预编译对象
```

### 关键发现

1. **本文件完全开源** — `mt_fmac.c` 3986 行均为 C 源码，无预编译对象
2. **横向调用** — 主要调用 `hw_ctrl/` 层的 `hc_*` / `chip_*` 函数，这些函数也全在 `hw_ctrl/` 目录下以 C 源码形式存在
3. **函数指针抽象** — `chip_dbg->dump_wtbl_*` 使用函数指针，具体实现在预编译对象中（唯一的可能有源码路径）
4. **条件编译密度** — 46 个条件编译块覆盖 30+ 功能开关，复杂度极高
5. **最大函数** — `mtf_trans_rxd_into_rxblk()` (line 1552-2059, ~500行) 是接收路径核心
6. **Wi-Fi 7 支持** — `#ifdef DOT11_EHT_BE` (line 3811) 为 802.11be 功率显示
