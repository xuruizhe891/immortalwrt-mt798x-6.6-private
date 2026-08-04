# 全链追溯报告 — MediaTek SDK common/ 剩余模块

**生成时间**: 2026-07-11  
**追溯对象**: 6 个 C 源文件（package/mtk/drivers/mt_wifi7/src/mt_wifi/common/）  
**追溯方法**: 逐行阅读，条件编译全分支覆盖，调用链至有源码截止

---

## 1 sniffer_radiotap.c（1953 行）

### 1.1 条件编译守卫

```
#ifdef SNIFFER_SUPPORT             ← 顶层使能开关
  #ifdef SNIFFER_MT7615            ← MT7615 嗅探器
    #ifdef SNIFFER_MT7615_RMAC_INC ← RMAC 信息是否嵌入 radiotap
    #endif
  #endif
  #ifdef SNIFFER_RADIOTAP_SUPPORT  ← 新版 radiotap 框架
  #endif
#ifdef DOT11_VHT_AC               ← VHT 分支
#ifdef CFG_BIG_ENDIAN             ← 大端处理
#ifdef WIRESHARK_1_12_2_1         ← Wireshark 兼容版本
#ifdef CONFIG_HW_HAL_OFFLOAD      ← 硬件加速嗅探
  #ifdef WIFI_UNIFIED_COMMAND      ← UFI 统一命令接口
  #endif
#endif
```

### 1.2 导出函数调用链

| 函数 | 行号 | 调用者（推测） | 向下到有源码 |
|------|------|---------------|---------------|
| `send_radiotap_mt7615_monitor_packets()` | 52 | RX 数据路径 → 嗅探器分发 | `RTPKT_TO_OSPKT()` → `skb_push/put/pull/trim()` → `netif_rx_ni()` |
| `send_radiotap_monitor_packets()` | 589 | RX 数据路径 → 嗅探器分发 | 同上 + `RtmpOSNetDevCreate()` |
| `Monitor_Init()` | 1135 | 驱动初始化阶段 | `RtmpOSNetDevCreate()` → `RtmpOSNetDevAttach()` → `wdev_idx_reg()` |
| `Monitor_Remove()` | 1187 | 驱动卸载阶段 | `RtmpOSNetDevDetach()` → `wdev_idx_unreg()` → `RtmpOSNetDevFree()` |
| `Monitor_Open()` | 1202 | netdev 的 open 回调 | `RTMP_OS_NETDEV_SET_TYPE()` |
| `Monitor_Close()` | 1211 | netdev 的 stop 回调 | `MtCmdSetSnifferMode()` / `UniCmdSetSnifferMode()` → MCU 命令 |
| `radiotap_fill_field()` | 1721 | RX 数据路径 | 构建 `IEEE80211_RADIOTAP_HEADER` → `OS_PKT_HEAD_BUF_EXTEND()` → `GET_OS_PKT_DATAPTR()` |

### 1.3 radiotap 字段填充器（内部函数）

`radiotap_fill_flags()` → `radiotap_fill_rate()` → `radiotap_fill_channel()` → `radiotap_fill_ant_signal_0/1()` → `radiotap_fill_antenna_0/1()` → `radiotap_fill_mcs()` → `radiotap_fill_ampdu()` → `radiotap_fill_vht()` → `radiotap_fill_timestamp()` → `radiotap_fill_he()` → `radiotap_fill_he_mu()` → `radiotap_fill_tlv_eht()` → `radiotap_fill_tlv_usig()` → `radiotap_fill_tlv_vendor()` → `radiotap_fill_vendor()`

### 1.4 有源码点

| 边界符号 | 类型 | 头文件推测 |
|----------|------|-----------|
| `RMAC_STRUCT` / `RxRMACBase` / `RxRMACGrp2` / `RxRMACGrp3` | 硬件描述符结构体 | `rt_config.h` → 闭源 HAL |
| `RTPKT_TO_OSPKT()` / `OSPКТ_TO_RTPKT()` | NDIS ↔ sk_buff 转换宏 | `rt_os_util.h` |
| `GET_OS_PKT_DATAPTR()` / `GET_OS_PKT_LEN()` | NDIS 包访问宏 | `rt_os_util.h` |
| `MEM_DBG_PKT_FREE_INC()` | 内存调试计数宏 | `rtmp_comm.h` |
| `RtmpOSNetDevCreate/Attach/Detach/Free()` | netdev 生命周期 | `rt_os_util.h` |
| `MtCmdSetSnifferMode()` / `UniCmdSetSnifferMode()` | MCU 命令 | `mcu/mt_cmd.h` / `epcs_cmm.h` |
| `IEEE80211_RADIOTAP_*` 常量定义 | Radiotap 协议常量 | `rt_config.h` → 内核头或有源码 |

---

## 2 dabs_qos.c（1690 行）

### 2.1 条件编译守卫

```
#ifdef DABS_QOS                     ← 顶层使能
  #ifdef WIFI_UNIFIED_COMMAND        ← UFI 路径
    #include "epcs_cmm.h"
  #endif
  #ifdef LINUX
    #include <net/ip.h>
  #endif
  #ifdef QOS_R1
    #ifdef MSCS_PROPRIETARY          ← MSCS 私有扩展
    #endif
  #endif
  #ifdef PROPRIETARY_DRIVER_SUPPORT  ← 私有驱动时间戳
  #endif
```

### 2.2 模块架构

DABS = Dynamic Access Based Service（QoS 参数管理）

**核心数据结构**: `qos_param_table[MAX_QOS_PARAM_TBL]` (全局数组，`qos_param_rec` 类型)  
**保护锁**: `qos_param_table_lock` (NDIS_SPIN_LOCK)

### 2.3 导出函数调用链

| 函数 | 行号 | 功能 | 有源码 |
|------|------|------|---------|
| `get_min_delaybound_by_ac()` | 47 | 按 AC 查找最小 delay bound | 纯查表 |
| `search_qos_param_tbl_idx_by_5_tuple()` | 72 | 5 元组查找 QoS 索引 | 纯查表 |
| `ioctl_search_qos_param_tbl_idx_by_5_tuple()` | 125 | ioctl 版 5 元组查找 | 纯查表 |
| `search_free_qos_param_tbl_idx()` | 177 | 找空闲表项 | 纯表操作 |
| `search_qos_param_tbl_idx_by_wlan_idx()` | 203 | 按 wlan_idx 查找 | 纯表操作 |
| `set_qos_param_tbl_wlan_idx_by_idx()` | 235 | 设 wlan_idx | `entry_get()` |
| `set_qos_param_tbl_ipaddr_by_idx()` | 256 | 设 IP 地址 | 纯表操作 |
| `set_qos_param_tbl_qos_by_idx()` | 279 | 设 QoS 参数 | 纯表操作 |
| `set_qos_param_tbl_by_idx()` | 327 | 批量设参数 | 纯表 memcpy |
| `delete_qos_param_tbl_by_wlan_idx()` | 340 | 按 wlan_idx 删除 | `entry_get()` + `HW_UPDATE_QOS_PARAM()` |
| `update_qos_param()` | 388 | 更新 + 提固件 | `MacTableLookup()` + `HW_UPDATE_QOS_PARAM()` |
| `delete_qos_param()` | 438 | 按 idx 删除 | `HW_UPDATE_QOS_PARAM()` |
| `enable/disable_qos_param_tbl_by_idx()` | 482/496 | 开关表项有效位 | 纯内存操作 |
| `set_qos_param_to_fw()` | 510 | 同步参数到固件 | `SendQoSCmd(QOS_CMD_PARAM_SETTING/DELETE)` |
| `set_dabs_qos_param()` | 551 | iwpriv 命令处理 | `HW_UPDATE_QOS_PARAM()` + `SendQoSCmd()` + `FastPathCheckMIC()` |
| `dabs_host_delay()` | 822 | 主机侧延迟统计 | `ktime_get_real_ts64()` / `net_timedelta()` |
| `dabs_latency_update()` | 922 | 固件侧延迟更新 | `entry_get()` |
| `dabs_active_qos_by_ipaddr()` | 1371 | IP 自动匹配激活 | `search_qos_param_tbl_idx_by_5_tuple()` |
| `Show_qos_dabs_table_Proc()` | 1425 | proc 显示 | `entry_get()` |
| `FastPathCheckMIC()` | 1455/1601 | MIC 快速路径校验 | `AndesAllocCmdMsg()` → `AndesInitCmdMsg()` → `AndesAppendCmdMsg()` → `chip_cmd_tx()`（完整 MCU 命令通道） |
| `ExtEventFastPathRptHandler()` | 1533 | 快速路径事件处理 | 固件事件上报解析 |
| `dabs_init()` | 1660 | 模块初始化 | `SendQoSCmd(QOS_CMD_ENABLE_DLY_POLICY)` + `FastPathCheckMIC()` |

### 2.4 有源码点

| 边界符号 | 类型 |
|----------|------|
| `SendQoSCmd()` | MCU 命令封装 |
| `HW_UPDATE_QOS_PARAM()` | 硬件 QoS 参数更新宏 |
| `entry_get()` / `MacTableLookup()` | MAC 表访问 |
| `AndesAllocCmdMsg()` / `AndesInitCmdMsg()` / `AndesAppendCmdMsg()` / `chip_cmd_tx()` | Andes MCU 命令通道 |
| `FastPathCheckMIC()` | MIC 计算命令（内有双向分支 `WIFI_UNIFIED_COMMAND` vs 传统 `EXT_CID`） |
| `uni_cmd_epcs_ctrl()` | EPCS 控制命令 |

---

## 3 cmm_tcprack.c（1326 行）

### 3.1 条件编译守卫

```
#ifdef REDUCE_TCP_ACK_SUPPORT       ← 顶层使能
  #ifdef REDUCE_ACK_DEBUG           ← 调试打印
  #endif
  #ifdef REMOVE_REDUCE_PROB         ← 概率控制移除分支
  #endif
  #if REDUCE_ACK_PKT_CACHE          ← 缓存 ACK 分支（编译时常量）
  #endif
```

### 3.2 RACK 算法模块

RACK = Reduce TCP ACK。通过累积 ACK 的可丢弃性来节省空口时间。

**核心数据结构**:
- `rack_packet` — 解析后的 TCP 包信息
- `rack_cnx` — TCP 连接跟踪条目
- **哈希表**: `pAd->ackCnxHashTbl[REDUCE_ACK_MAX_HASH_BUCKETS]`
- **链表**: `pAd->ackCnxList`

### 3.3 导出函数调用链

| 函数 | 行号 | 调用关系 | 有源码 |
|------|------|---------|---------|
| `match_black_list()` | 126 | 黑名单过滤（FTP/SSH/Telnet） | 纯函数 |
| `decide_to_drop()` | 158 | 8 级判决逻辑 | `random32()` 内核调用 |
| `hash_cnx()` | 251 | jhash 哈希 | `jhash()` 内核调用 |
| `find_cnx()` | 288 | 哈希查找 | `hlist_for_each_entry()` 内核遍历 |
| `calculate_bif()` | 342 | BIF 计算 | 纯逻辑 |
| `parse_tcp_options()` | 390 | TCP 选项解析 | 纯 TCP 协议解析 |
| `parse_tcp_packet()` | 485 | TCP 包解析 | `GET_OS_PKT_DATAPTR/LEN()` + `RTMP_GetCurrentSystemTick()` |
| `add_cnx()` | 563 | 创建连接条目 | `os_alloc_mem_suspend()` + `hlist_add_head()` + `list_add()` |
| `delete_cnx()` | 614 | 删除连接条目 | `hlist_del()` + `list_del()` + `RELEASE_NDIS_PACKET()` |
| `update_ack_ratio()` | 650 | ACK 比率更新 | 纯逻辑 |
| `update_cnx()` | 682 | 连接状态机 | 纯逻辑 + 时间比较宏 |
| **`ReduceTcpAck()`** | 773 | **主入口: 判决是否丢弃 ACK** | `RELEASE_NDIS_PACKET()` + `entry_get()` + `RTMP_GET_PACKET_WCID()` |
| **`ReduceAckUpdateDataCnx()`** | 922 | DATA 路径连接更新 | 同上 |
| `cnx_flush_task()` | 974 | 定期清理过期连接 | `schedule_delayed_work()` + `delete_cnx()` |
| `ack_flush_task()` | 1018 | 定期刷缓存 ACK | `schedule_delayed_work()` + `ap_data_pkt_enq()` |
| `rack_show_ex()` | 1067 | 调试统计显示 | `MTWF_PRINT()` |
| **`ReduceAckInit()`** | 1153 | **RACK 初始化** | `NdisAllocateSpinLock()` + `INIT_DELAYED_WORK()` |
| **`ReduceAckExit()`** | 1193 | **RACK 退出** | `cancel_delayed_work_sync()` + `NdisFreeSpinLock()` |
| **`ReduceAckSetEnable()`** | 1227 | 开关控制 | iwpriv 接口 |
| **`ReduceAckSetProbability()`** | 1271 | 概率设置 | iwpriv 接口 |
| **`ReduceAckShow()`** | 1308 | 统计查询 | `rack_show_ex()` |

### 3.4 有源码点

| 边界符号 | 类型 |
|----------|------|
| `GET_OS_PKT_DATAPTR()` / `GET_OS_PKT_LEN()` | NDIS 包宏 |
| `RTMP_GET_PACKET_WCID()` / `RTMP_GET_PACKET_WDEV()` | NDIS CB 宏 |
| `RELEASE_NDIS_PACKET()` | NDIS 包释放 |
| `ap_data_pkt_enq()` | 数据包入队（AP 路径） |
| `entry_get()` | MAC 表查找 |
| `NdisAllocate/FreeSpinLock()` | 锁 API |
| `INIT_DELAYED_WORK()` / `schedule_delayed_work()` / `cancel_delayed_work_sync()` | Linux 内核 workqueue |

---

## 4 a4_conn.c（1094 行）

### 4.1 条件编译守卫

```
#ifdef A4_CONN                     ← 顶层使能
  #ifdef APCLI_SUPPORT              ← AP Client 分支
    #ifdef CONFIG_MAP_3ADDR_SUPPORT  ← MAP 3 地址模式
    #endif
  #endif
  #ifdef WIFI_UNIFIED_COMMAND       ← UFI 命令分支
  #else                             ← 传统 CmdExtWtblUpdate 路径
  #endif
  #ifdef WSC_AP_SUPPORT             ← WSC 分支
    #ifdef CONFIG_MAP_SUPPORT
    #endif
  #endif
  #ifdef DOT11_EHT_BE               ← EHT/MLO 分支
  #endif
  #if (defined(IGMP_SNOOP_SUPPORT) && defined(IGMP_TX_QUERY_HOLD))  ← IGMP 分支
  #endif
  #ifdef MAP_TS_TRAFFIC_SUPPORT     ← MAP TS 流量分支
  #endif
  #ifdef WARP_512_SUPPORT           ← WARP 加速分支
  #endif
  #ifdef CONFIG_MAP_3ADDR_SUPPORT   ← 3 地址以太网条目
  #endif
```

### 4.2 模块功能

A4 = 4 地址连接管理（MWDS / MAP 特性）。管理 AP 侧和 APCLI 侧的 4 地址路由条目。

### 4.3 导出函数调用链

| 函数 | 行号 | 调用关系 | 有源码 |
|------|------|---------|---------|
| `a4_interface_init()` | 32 | 接口初始化 | `NdisAllocateSpinLock()` → `MtCmdSetA4Enable(HOST2CR4, TRUE)` |
| `a4_interface_deinit()` | 94 | 接口去初始化 | `a4_ap_peer_disable()` → `MtCmdSetA4Enable(HOST2CR4, FALSE)` |
| `a4_get_entry_count()` | 180 | 查询连接数 | `DlListLen()` |
| `a4_lookup_entry_by_wcid()` | 203 | 按 WCID 查找 | `entry_get()` |
| `a4_lookup_entry_by_addr()` | 229 | 按 MAC 查找 | `entry_get()` |
| `a4_add_entry()` | 260 | 添加连接 | `os_alloc_mem()` + `DlListAddTail()` |
| `a4_delete_entry()` | 288 | 删除连接 | `DlListDel()` + `os_free_mem()` |
| `a4_proxy_delete()` | 315 | 代理删除 | `RoutingTabSetOneFree()` |
| `a4_proxy_lookup()` | 327 | 代理查找 | `RoutingTabLookup()` |
| `a4_proxy_update()` | 348 | 代理更新（ARP 感知） | `RoutingTabLookup()` + `RoutingTabGetFree()` + `RoutingEntrySet()` + `RoutingTabARPLookupUpdate()` |
| `a4_proxy_maintain()` | 398 | 代理维护 | `RoutingTabMaintain()` |
| `a4_hard_transmit()` | 410 | 硬件发送 | `ops->fp_send_data_pkt()` / `ops->send_data_pkt()` |
| `a4_clone_packet()` | 462 | 包克隆 | `skb_copy()` |
| `a4_send_clone_pkt()` | 481 | 克隆包发送（广播/flood） | `RoutingTabLookup()` → `entry_get()` → `a4_clone_packet()` → `a4_hard_transmit()` |
| `a4_ap_peer_enable()` | 605 | AP 侧使能 A4 | `CmdExtWtblUpdate()` / `wifi_sys_header_trans_update()` + `a4_add_entry()` |
| `a4_ap_peer_disable()` | 679 | AP 侧禁用 A4 | `a4_delete_entry()` + `RoutingTabSetAllFree()` |
| `a4_apcli_peer_enable()` | 708 | APCLI 侧使能 A4 | `CmdExtWtblUpdate()` / `wifi_sys_header_trans_update()` |
| `a4_apcli_peer_disable()` | 761 | APCLI 侧禁用 A4 | 清标志位 |
| `Set_APProxy_Status_Show_Proc()` | 785 | proc 查询 | `entry_addr_get()` + `GetRoutingEntryAll()` |
| `Set_APProxy_Refresh_Proc()` | 884 | proc 刷新 | 设标志位 |
| `ReassignWcidForA4Entry()` | 897 | A4 条目重分配 WCID | `HcAcquireUcastWcid()` + `MacTableResetEntry()` + 完整 MAC 表操作 |
| `eth_lookup_entry_by_addr()` | 972 | 以太网地址查找 | 纯链表遍历 |
| `eth_add_entry()` | 1004 | 添加以太网条目 | `os_alloc_mem()` + `DlListAddTail()` |
| `eth_delete_entry()` | 1036 | 删除以太网条目 | `DlListDel()` + `os_free_mem()` |
| `eth_update_list()` | 1068 | 维护以太网列表 | `eth_delete_entry()` |

### 4.4 有源码点

| 边界符号 | 类型 |
|----------|------|
| `MtCmdSetA4Enable()` | MCU 寄存器写命令 |
| `CmdExtWtblUpdate()` | WTBL 扩展命令（MCU） |
| `wifi_sys_header_trans_update()` | UFI 系统头部转换命令 |
| `RoutingTab*` 系列函数 | 路由表管理（有源码模块） |
| `entry_get()` / `entry_addr_get()` | MAC 表访问 |
| `HcAcquireUcastWcid()` / `HcReleaseUcastWcid()` | WCID 分配（HAL） |
| `MacTableResetEntry()` / `MacTableDelEntryFromHash()` | MAC 表修改 |
| `ops->fp_send_data_pkt()` / `ops->send_data_pkt()` | WDEV 操作函数指针 |

---

## 5 cmm_radar.c（1893 行）

### 5.1 条件编译守卫

```
#include "rt_config.h"
#include "config_internal.h"
#ifdef ZERO_PKT_LOSS_SUPPORT
  #include "hdev/hdev_basic.h"
#endif
#ifdef MT_DFS_SUPPORT               ← DFS 主要守卫
  #ifdef DFS_ADJ_BW_ZERO_WAIT        ← 自适应 BW Zero-Wait DFS
  #endif
  #ifdef MAP_R2                      ← MAP R2
  #endif
  #if (DFS_ZEROWAIT_DEFAULT_FLOW == 1) && defined(BACKGROUND_SCAN_SUPPORT)
  #endif
  #ifdef DFS_SDB_SUPPORT             ← SDB (Simultaneous Dual Band)
  #endif
#endif /* MT_DFS_SUPPORT */
#ifdef CONFIG_AP_SUPPORT             ← AP 模式功能
  #ifdef ZERO_PKT_LOSS_SUPPORT       ← 零丢包信道切换
    #include "hdev/hdev_basic.h"
  #endif
  #ifdef DOT11W_PMF_SUPPORT          ← PMF (Protected Management Frames)
  #endif
  #ifdef CONFIG_MAP_SUPPORT          ← MAP 架构
  #endif
  #ifdef OFFCHANNEL_SCAN_FEATURE     ← 离信道扫描
  #endif
  #if (DFS_ZEROWAIT_SUPPORT_8080 == 1)  ← 8080 MHz Zero-Wait
  #endif
  #if (defined(DFS_SDB_SUPPORT) && defined(BACKGROUND_SCAN_SUPPORT))
  #endif
  #ifdef ZERO_PKT_LOSS_SUPPORT       ← 零丢包：最后 Beacon TX、NULL 帧等
  #endif
```

### 5.2 模块功能

CS/DFS（Channel Selection / Dynamic Frequency Selection）：雷达检测、信道选择、CAC、Zero-Wait DFS、信道切换。

### 5.3 导出函数调用链

| 函数 | 行号 | 功能 | 有源码 |
|------|------|------|---------|
| `RadarChannelCheck()` | 51 | 雷达信道检测 | `hc_get_channel_ctrl()` → `GetCurrentChannelOpOwner()` → `wlan_operate_get_vht_bw()` |
| `RadarChannelCheckWrapper160()` | 106 | 160MHz 雷达检测 | 同上 |
| `RadarChBwCheck()` | 134 | 按 BW 检测雷达 | `hc_get_channel_ctrl()` + `wlan_config_get_ch_band()` |
| `NeedDoDfsCac()` | 186 | 是否需要 CAC | 组合多个条件 + `IS_MAP_ENABLE()` |
| `dfs_get_outband_bw()` | 232 | Outband BW 获取 | `wlan_config_*()` + `get_channel_bw_cap()` |
| `CmmIsFirstBss()` | 273 | 判断是否首个 BSS | `HcGetBandByWdev()` |
| `RadarStateCheck()` | 322 | **主状态机** | `dfs_cac_op()` → `DfsRadarChannelCheck()` → 多层 Zero-Wait |
| `CheckNonOccupancyChannel()` | 492 | NOP 信道检查 | `hc_get_channel_ctrl()` |
| `JapRadarType()` | 537 | 日本雷达类型 | `HcIsRfSupport()` + `HcGetRadioChannel()` |
| `get_channel_by_reference()` | 562 | 参考信道选择 | `hc_get_channel_ctrl()` |
| `ChannelSwitchingCountDownProc()` | 614 | **CSA 倒计时** | `UpdateBeaconHandler()` → `RTEnqueueInternalCmd()` → `RTMPSetTimer()` |
| `DropRadarEventHandler()` | 699 | 雷达事件处理 | `MtCmdSetDfsTxStart()` |
| `Dot11HCntDownTimeoutAction()` | 711 | **CAC 倒计时结束动作** | `APStop()` → `APStartUp()` → `UpdateBeaconHandler()` → `DfsBuildChannelList()` → `zero_wait_dfs_switch_ch()` |
| `CSAEventTimeout()` | 1015 | CSA 超时恢复 | `RTEnqueueInternalCmd(CMDTHRED_DOT11H_SWITCH_CHANNEL)` |
| `PPCSAEventTimeout()` | 1086 | PP CSA 超时 | `wlan_config_set_eht_csa_dscb_enable()` |
| `CSALastBcnTxEventTimeout()` | 1116 | 最后 Beacon TX 超时 | `RTEnqueueInternalCmd()` |
| `ChnlSwitchStaNullAckWaitTimeout()` | 1136 | NULL Ack 等待超时 | `HANDLE_STA_NULL_ACK_TIMEOUT()` |
| `LastBcnTxChannelSwitch()` | 1153 | 最后 Beacon 后切换 | `RTEnqueueInternalCmd()` |
| `DisableZeroLossStaTraffic()` | 1159 | 零丢包 STA 暂停 TX | `AsicUpdateSkipTx()` + `AsicReadSkipTx()` |
| `ChnlSwitchStaNullDataTxTimeout()` | 1202 | NULL 数据帧发送 | `RTMPSendNullFrame()` |
| `Show_ChannelSwitchTime_Proc()` | 1239 | 信道切换时间显示 | proc 查询 |
| `Show_PerSTA_StopTx_Proc()` | 1265 | STA TX 暂停显示 | proc 查询 |
| `Show_ZeroLossStaList_Proc()` | 1285 | 零丢包 STA 列表 | proc 查询 |
| `Set_*_Proc()` 系列 | 1298+ | iwpriv 配置接口 | proc 读写 + `mt_cmd_set_*()` 系列 |
| `UpdateDot11hForWdev()` | 1535 | wdev 的 802.11H 关联 | 纯结构体赋值 |
| `set_radar_min_lpn_proc()` | 1559 | 设置雷达最小 LPN | `mt_cmd_set_fcc5_min_lpn()` |
| `set_radar_thres_param_proc()` | 1575 | 设置雷达阈值 | `mt_cmd_set_radar_thres_param()` |
| `set_radar_pls_thres_param_proc()` | 1656 | 设置脉冲阈值 | `mt_cmd_set_pls_thres_param()` |
| `set_radar_test_pls_pattern_proc()` | 1705 | 测试脉冲模式 | `mt_cmd_set_test_radar_pattern()` / `UniCmdTestRadarPattern()` |
| `set_radar_dbg_log_config_proc()` | 1749 | 雷达调试日志 | `mtRddControl()` + `mt_cmd_set_rdd_log_config()` |
| `show_radar_threshold_param_proc()` | 1802 | 显示阈值配置 | 纯打印 |

### 5.4 有源码点

| 边界符号 | 类型 |
|----------|------|
| `hc_get_channel_ctrl()` | HAL 通道控制获取 |
| `wlan_config_get_*()` / `wlan_config_set_*()` | Wi-Fi 配置 API |
| `wlan_operate_get_*()` | Wi-Fi 运行时查询 API |
| `HcGetBandByWdev()` / `HcGetRadioChannel()` | HAL 频段/信道查询 |
| `DfsRadarChannelCheck()` / `DfsIsOutBandAvailable()` / `DfsIsTargetChAvailable()` | DFS 算法（部分有源码） |
| `DfsBuildChannelList()` | 信道列表构建 |
| `dfs_cac_op()` | CAC 操作（固件命令） |
| `MtCmdSetDfsTxStart()` | DFS TX 启用命令 |
| `RTEnqueueInternalCmd()` | 内部命令队列 |
| `APStop()` / `APStartUp()` | AP 停启流程 |
| `UpdateBeaconHandler()` | Beacon 更新 |
| `AsicUpdateSkipTx()` / `AsicReadSkipTx()` | ASIC TX 跳越控制 |
| `mt_cmd_set_*()` 系列 | 雷达参数 MCU 命令 |
| `mtRddControl()` | RDD 控制命令 |

---

## 6 cmm_rvr_dbg.c（1141 行）

### 6.1 条件编译

无顶层守卫。`rt_config.h` 作为唯一包含。

### 6.2 模块功能

RvR（Receive-Verify-Receive）调试系统。提供 iwpriv `rd` 子命令组，用于实时查看 Wi-Fi 芯片内部状态（MAC 表、计数器、PHY 信息等）。

### 6.3 导出函数调用链

| 函数 | 行号 | 功能 | 有源码 |
|------|------|------|---------|
| **`RTMPIoctlRvRDebug_Init()`** | 56 | 初始化调试控制结构 | 纯结构体赋值 |
| **`RTMPIoctlRvRDebug()`** | 63 | **主入口: iwpriv rd 分发** | `copy_to_user()` 内核 → 用户 |
| `rd_dashboard()` | 105 | 仪表板显示 | `copy_to_user()` |
| `rd_view()` | 161 | 视图级别设置/显示 | `copy_to_user()` |
| `rd_view_plus()` | 241 | 启用视图类别 | `copy_to_user()` |
| `rd_view_minus()` | 355 | 禁用视图类别 | `copy_to_user()` |
| `rd_wcid()` | 471 | WCID 设置/显示 | `hc_get_chip_wtbl_max_num()` → `Show_MacTable_Proc()` |
| `rd_reset()` | 562 | 重置统计 | `Set_ResetStatCounter_Proc()` |
| `rd_help()` | 601 | 显示帮助 | `copy_to_user()` |
| `printBasicinfo()` | 702 | 基本调试信息 | `HCGetBandByWdev()` + `RTMP_GET_TEMPERATURE()` |
| `printView()` | 737 | 视图状态 | 纯打印 |
| `printWcid()` | 764 | WCID/MAC 表详情 | `entry_get()` → `StatRateToString()` → `GetTxRatePerSta()` |
| `printMacCounter()` | 844 | MAC 层计数器 | 读 `pAd->WlanCounters` |
| `printPhyCounter()` | 1000 | PHY 层计数器 | 读结构体 |
| `printNoise()` | 1019 | 噪声/信道占用 | 读 `pAd->OneSecMibBucket` |
| `printOthers()` | 1106 | 其他信息 | 预留 |
| `getViewLevelValue()` | 1133 | 字符串→视图位 | 纯字符串匹配 |

### 6.4 有源码点

| 边界符号 | 类型 |
|----------|------|
| `Show_MacTable_Proc()` / `Set_ResetStatCounter_Proc()` | proc 处理函数（有源码） |
| `StatRateToString()` | 速率格式化（HAL） |
| `GetTxRatePerSta()` | per-STA 速率查询 |
| `RTMP_GET_TEMPERATURE()` | 芯片温度读取 |
| `hc_get_chip_wtbl_max_num()` | WTBL 最大条目数（HAL） |
| `entry_get()` | MAC 表访问 |

---

## 汇总表

### 代码规模

| 文件 | 总行数 | 公开导出函数 | 条件编译分支数 | 主要功能 |
|------|-------|-------------|--------------|---------|
| sniffer_radiotap.c | 1953 | 8 | 8 | Radiotap 嗅探器 |
| dabs_qos.c | 1690 | 22 | 6 | QoS 参数管理（DABS） |
| cmm_tcprack.c | 1326 | 8 | 3 | TCP ACK 缩减（RACK） |
| a4_conn.c | 1094 | 24 | 10 | 4 地址连接管理（MWDS/MAP） |
| cmm_radar.c | 1893 | 36 | 12+ | DFS 雷达检测/信道切换 |
| cmm_rvr_dbg.c | 1141 | 18 | 0 | 调试接口（iwpriv rd） |
| **总计** | **9097** | **116** | **39+** | |

### 条件编译分支汇总

| 宏 | 出现文件 | 功能说明 |
|----|---------|---------|
| `SNIFFER_SUPPORT` | sniffer_radiotap.c | 嗅探器使能 |
| `SNIFFER_MT7615` | sniffer_radiotap.c | MT7615 嗅探器 |
| `SNIFFER_MT7615_RMAC_INC` | sniffer_radiotap.c | RMAC 信息嵌入 Radiotap |
| `SNIFFER_RADIOTAP_SUPPORT` | sniffer_radiotap.c | 新版 Radiotap 框架 |
| `DOT11_VHT_AC` | sniffer_radiotap.c | VHT 支持 |
| `WIRESHARK_1_12_2_1` | sniffer_radiotap.c | Wireshark 兼容性 |
| `CONFIG_HW_HAL_OFFLOAD` | sniffer_radiotap.c | 硬件嗅探卸载 |
| `DABS_QOS` | dabs_qos.c | DABS QoS 使能 |
| `WIFI_UNIFIED_COMMAND` | dabs_qos.c, a4_conn.c | UFI 统一命令 |
| `QOS_R1` / `MSCS_PROPRIETARY` | dabs_qos.c | MSCS 私有扩展 |
| `PROPRIETARY_DRIVER_SUPPORT` | dabs_qos.c | 私有驱动时间戳 |
| `REDUCE_TCP_ACK_SUPPORT` | cmm_tcprack.c | RACK 使能 |
| `REDUCE_ACK_DEBUG` | cmm_tcprack.c | RACK 调试日志 |
| `REMOVE_REDUCE_PROB` | cmm_tcprack.c | 移除概率控制 |
| `REDUCE_ACK_PKT_CACHE` | cmm_tcprack.c | ACK 缓存 |
| `A4_CONN` | a4_conn.c | 4 地址连接使能 |
| `APCLI_SUPPORT` | a4_conn.c | AP Client |
| `CONFIG_MAP_3ADDR_SUPPORT` | a4_conn.c | MAP 3 地址模式 |
| `WSC_AP_SUPPORT` | a4_conn.c | WSC 支持 |
| `DOT11_EHT_BE` | a4_conn.c | EHT/MLO |
| `WARP_512_SUPPORT` | a4_conn.c | WARP 硬件加速 |
| `MT_DFS_SUPPORT` | cmm_radar.c | DFS 使能 |
| `DFS_ADJ_BW_ZERO_WAIT` | cmm_radar.c | 自适应 BW Zero-Wait |
| `MAP_R2` | cmm_radar.c | MAP R2 |
| `BACKGROUND_SCAN_SUPPORT` | cmm_radar.c | 后台扫描 |
| `DFS_SDB_SUPPORT` | cmm_radar.c | SDB 支持 |
| `DFS_ZEROWAIT_SUPPORT_8080` | cmm_radar.c | 8080MHz Zero-Wait |
| `ZERO_PKT_LOSS_SUPPORT` | cmm_radar.c | 零丢包信道切换 |
| `CONFIG_MAP_SUPPORT` | cmm_radar.c, a4_conn.c | MAP 架构 |
| `OFFCHANNEL_SCAN_FEATURE` | cmm_radar.c | 离信道扫描 |
| `DOT11W_PMF_SUPPORT` | cmm_radar.c | 保护管理帧 |

### 有源码符号 TOP 10（按出现频率）

| 边界符号 | 出现文件数 | 类型 |
|----------|-----------|------|
| `entry_get()` | 5/6（除 sniffer_radiotap.c） | MAC 表条目访问 |
| `hc_get_channel_ctrl()` / `HcGetBandByWdev()` 等 `Hc*` 函数 | 3/6 | HAL 控制层 |
| `wlan_config_*()` / `wlan_operate_*()` | 2/6 | Wi-Fi 配置/运行时 API |
| `MtCmd*()` 系列 | 4/6 | MCU 命令（HOST→CR4/N9） |
| `SendQoSCmd()` | 1/6 | QoS MCU 命令 |
| `Andes*CmdMsg()` 系列 | 1/6 | Andes MCU 命令通道 |
| `RTEnqueueInternalCmd()` | 1/6 | 内部命令队列 |
| `RoutingTab*()` | 1/6 | 路由表管理 |
| `CmdExtWtblUpdate()` | 1/6 | WTBL 扩展命令 |
| `copy_to_user()` | 1/6 | 内核→用户空间数据拷贝 |

### 追溯示意图（简化）

```
应用层 (iwpriv / netdev ops)
  │
  ▼
公共层 (common/ 模块)
  ├── sniffer_radiotap.c ──→ [RTPKT_TO_OSPKT → skb_* → netif_rx_ni]  ← 内核网络栈
  │                        └── [MtCmdSetSnifferMode]                  ← MCU 命令
  │
  ├── dabs_qos.c ────→ [entry_get / MacTableLookup]                    ← MAC 表
  │                   └── [SendQoSCmd / HW_UPDATE_QOS_PARAM]          ← MCU 命令
  │                   └── [Andes*CmdMsg → chip_cmd_tx]               ← Andes 命令通道
  │
  ├── cmm_tcprack.c ──→ [entry_get / RELEASE_NDIS_PACKET]            ← NDIS 包管理
  │                    └── [INIT_DELAYED_WORK / schedule_delayed_work] ← 内核 workqueue
  │                    └── [ap_data_pkt_enq]                          ← AP 数据路径
  │
  ├── a4_conn.c ────→ [MtCmdSetA4Enable / CmdExtWtblUpdate]          ← MCU/WTBL 命令
  │                  └── [RoutingTab* → 路由表管理]                   ← 闭源路由模块
  │                  └── [HcAcquireUcastWcid / MacTableResetEntry]    ← HAL/MAC 表
  │
  ├── cmm_radar.c ──→ [hc_get_channel_ctrl / HcGetBandByWdev]        ← HAL 信道控制
  │                  └── [MtCmdSetDfsTxStart / mt_cmd_set_*]          ← MCU 雷达命令
  │                  └── [DfsRadarChannelCheck / DfsBuildChannelList] ← DFS 算法
  │                  └── [RTEnqueueInternalCmd → APStop/APStartUp]    ← 内部命令队列
  │
  └── cmm_rvr_dbg.c ─→ [entry_get / StatRateToString / RTMP_GET_TEMPERATURE] ← HAL
                       └── [Show_MacTable_Proc / copy_to_user]        ← proc 文件系统
                               │
                               ▼
                        有源码层 (HAL / MCU / 内核 API)
```

---

**结论**: 6 个模块共 9097 行代码，39+ 条件编译分支，116 个公开导出函数。全部在有源码处收敛于 4 类接口：(1) MCU 命令通道 (`MtCmd*` / `SendQoSCmd` / `Andes*CmdMsg`), (2) HAL 抽象层 (`Hc*` / `hc_*`), (3) MAC 表操作 (`entry_get` / `MacTable*`), (4) 内核/NDIS 封装宏 (`RTPKT_TO_OSPKT` / `RELEASE_NDIS_PACKET`)。所有模块均不直接操作硬件寄存器，所有硬件访问通过 MCU 命令或 HAL 函数指针转发。
