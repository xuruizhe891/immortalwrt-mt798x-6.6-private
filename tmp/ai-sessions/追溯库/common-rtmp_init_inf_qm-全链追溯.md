# 全链追溯报告：rtmp_init_inf.c + qm.c

> 追溯日期：2026-07-11  
> 源文件路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/`  
> 文件：`rtmp_init_inf.c`（1422 行），`qm.c`（2106 行）  
> 目标：逐行读 + 调用链追踪到有源码

---

## 一、rtmp_init_inf.c 逐行摘要

### 1-100 行 | 初始化入口

| 行号 | 内容 | 说明 |
|------|------|------|
| 27 | `#include "rt_config.h"` | 总包含头（开放源码） |
| 28-33 | `DOT11R_FT_SUPPORT`, `CFG_SUPPORT_FALCON_SR` 条件编译 | FT 快速漫游 + Falcon SR 功能 |
| 43 | `rtmp_cfg_exit()` | 配置退出 → `UserCfgExit()`（open） |
| 50 | `rtmp_cfg_init()` | 配置初始化 → `UserCfgInit()` → `RTMPReadParametersHook()` |
| 59-68 | `FTM_SUPPORT`, `MBO_SUPPORT`, `OCE_SUPPORT`, `DPP_SUPPORT` | 条件编译功能初始化 |
| 96-98 | `OCE_SUPPORT → OceTimerInit()` | OCE 定时器 |
| 99-100 | `entrytb_aid_bitmap_init/reserve` | AID 位图 |

### 101-200 行 | 子系统初始化

| 行号 | 内容 | 说明 |
|------|------|------|
| 106 | `rtmp_mgmt_init()` | 空壳函数 |
| 112 | `rtmp_sys_exit()` | 逆序释放: `MeasureReqTabExit` → `TpcReqTabExit` → `bss_color_table_deinit` → `twt_ctrl_exit` → `rtmp_cfg_exit` → `HwCtrlExit` → `bcn_bpcc_TaskExit` → `RtmpMgmtTaskExit` |
| 135 | `rtmp_sys_init()` | 核心 init 函数： |
| 143 | → `RtmpMgmtTaskInit()` | 管理任务初始化 |
| 148 | → `bcn_bpcc_TaskInit()` | Beacon/BPCC 任务 |
| 153 | → `HwCtrlInit()` | **HW 控制初始化（进入 hw_ctrl 层）** |
| 159 | → `rtmp_cfg_init()` | 用户配置加载 |
| 165 | → `MeasureReqTabInit()` | 测量请求表 |
| 173 | → `TpcReqTabInit()` | TPC 请求表 |
| 181-186 | `DOT11_HE_AX`: `bss_color_table_init`, `twt_ctrl_init` | HE 特性 |
| 189 | → **`qm_init_perband(pAd)`** | **关键：QM 初始化跳转到 qm.c** |
| 195 | → `tm_init(pAd)` | TM（Task Manager）初始化 |
| 201 | `ERR_RECOVERY` → `ErrRecoveryCtl` | 错误恢复 |

### 201-300 行 | 系统就绪 + Service 层

| 行号 | 内容 | 说明 |
|------|------|------|
| 219 | `mt_sys_ready()` → `RTMPEnableRxTx()` | 启用 RxTx（有源码：`RTMPEnableRxTx` 在 asic 层） |
| 224 | 设置 `PH_DEV_SYSTEM_START_UP` 标志 | physical device 状态 |
| 228-395 | `CONFIG_WLAN_SERVICE`: `mt_service_open/init/close` | WLAN 服务层：分配 `service_test` 内存，填充 `chip_cap`，调用 `mt_agent_init_service` → **agent 服务注册（有源码）** |

### 301-400 行 | Service 初始化细节

| 行号 | 内容 | 说明 |
|------|------|------|
| 310-332 | 填充 `chip_cap` 字段：`ra_offload`, `swq_per_band`, `tx_wi_size`, `rx_wi_size`, `tx_hw_hdr_len`, `rx_hw_hdr_len`, `num_of_tx_ring`, `num_of_rx_ring`, `tx_ring_size`, `ht_ampdu_exp`, `vht_ampdu_exp`, `he_ampdu_exp` | Chip capability 信息（部分来自 `hc_get_chip_cap()` → hdev_ctrl 层） |
| 351 | → **`mt_agent_init_service(serv)`** | **有源码：agent service 初始化** |

### 401-600 行 | `mt_wifi_init()` 主初始化

| 行号 | 内容 | 说明 |
|------|------|------|
| 406 | `mt_wifi_init()` | 主入口函数 |
| 428-442 | 选择 `wdev`：AP 模式或 STA 模式 | 条件编译路径分叉 |
| 444 | → `hc_get_chip_cap()` | hdev_ctrl 接口 |
| 446 | → `asic_show_mac_info(pAd)` | **asic 层（hw_ctrl）** |
| 452 | → `rtmp_sys_init()` | 见上文 |
| 455 | → **`hw_start(pAd)`** | **有源码：硬件启动（hw_ctrl 有源码）** |
| 464 | → `MlmeInit(pAd)` | MLME 初始化 |
| 472 | → `tr_ctl_init(pAd)` | TX/RX 控制初始化 |
| 494-498 | `TXBF_SUPPORT → bf_init()` | Beamforming 初始化 |
| 501-503 | `SMART_CARRIER_SENSE_SUPPORT → SCS_init()` | SCS |
| 504-506 | `CFG_SUPPORT_FALCON_SR → SrInit()` | SR 初始化 |
| 507-512 | `MAC_INIT_OFFLOAD → AsicSetMacTxRx()` | **asic 层** |
| 516-528 | `rtmp_ap_init(pAd)` / `rtmp_sta_init()` | AP/STA 模式初始化 |
| 529-552 | `INTERFACE_SPEED_DETECT` | PCIe 或 AXI 接口速度检测 |
| 554 | → `mt_sys_ready()` | 系统就绪 |
| 562-564 | `UAPSD_SUPPORT → UAPSD_Init()` | UAPSD |
| 566-569 | `MAT_SUPPORT → RTMP_MATOpsInit()` | MAT 操作指针 |
| 576-578 | `AutoChSelInit()` | 自动信道选择 |
| 582-584 | `CFG_SUPPORT_CSI → csi_support_init()` | CSI 支持 |

### 601-700 行 | `mt_wifi_init()` 收尾

| 行号 | 内容 | 说明 |
|------|------|------|
| 597 | `HeraInitStbcPriority(pAd)` | STBC 优先级 |
| 598-603 | `ACK_CTS_TIMEOUT_SUPPORT → set_datcfg_ack_cts_timeout()` | ACK/CTS 超时配置 |
| 605-609 | `MtCmdSetUseVhtRateFor2G`, `MtCmdSetVht1024QamSupport` | **MCU 命令（有源码）** |
| 612-618 | 错误路径：`MlmeHalt` → `rtmp_sys_exit` | 清理 |

### 701-800 行 | `RTMPDrvOpen()` / `RTMPDrvClose()` 开始

| 行号 | 内容 | 说明 |
|------|------|------|
| 622 | `RTMPDrvOpen()` | 驱动打开入口 |
| 628-643 | `CONFIG_STA_SUPPORT`: `FT_RIC_Init`, `CFG80211_InitTxSCallBack` | STA 专有初始化 |
| 644 | 设置 `fRTMP_ADAPTER_START_UP` | 状态标志 |
| 653-656 | `MlmeAutoReconnectLastSSID()` | STA 自动重连 |
| 658-690 | `DOT11W_PMF_SUPPORT`: PMF 配置 | PMF 参数设置 |
| 691-705 | `WSC_INCLUDED: WscInit`, `WSC_HDR_BTN_Init` | WSC 按钮初始化 |
| 710-712 | `CONFIG_AP_SUPPORT → vow_init()` | VoW 初始化 |
| 713-716 | `CFG_RED_SUPPORT → red_init()` | RED 初始化 |
| 718-721 | `DABS_QOS → dabs_init()` | DABS |
| 723-726 | `asic_set_rts_retrylimit()` | **asic 层** |
| 728-735 | `MtCmdCr4Set()` for retry limit | **MCU 命令（有源码）** |
| 737-741 | `cp_support`, `gn_mixmode` | 条件编译 |
| 747-754 | `BAND_STEERING` | 波段引导 |
| 755-757 | `WIFI_DIAG → diag_proc_init()` | 诊断 |

### 801-1000 行 | `RTMPDrvClose()` 驱动关闭

| 行号 | 内容 | 说明 |
|------|------|------|
| 760 | `RTMPDrvClose()` | 驱动关闭入口 |
| 781-803 | 遍历 STA，`RTMP_FORCE_WAKEUP` | STA 强制唤醒 |
| 804-811 | 清理 `ExtendMBssAddr`, `ApcliAddr` | 内存清零 |
| 813-868 | `CUSTOMER_VENDOR_IE_SUPPORT` | 遍历 BSS 释放 Vendor IE |
| 870-878 | `EXT_BUILD_CHANNEL_LIST` | 信道列表释放 |
| 881-893 | `DOT11N_DRAFT3: BSS2040CoexistTimer` | 共存定时器取消 |
| 894-904 | `MacTableReset` | 动态度表重置 |
| 905-921 | AP 模式：`APShutdown()` | AP 关闭 |
| 923-925 | `ATEExit` | ATE 退出 |
| 926 | → `MlmeHalt()` | MLME 停止 |
| 947 | → `TpcReqTabExit()` | TPC 表退出 |
| 948-953 | `DOT11_HE_AX: bss_color_table_deinit`, `twt_ctrl_exit` | HE 退出 |
| 957 | `bcn_bpcc_TaskExit` | Beacon/BPCC 任务退出 |
| 959 | `RtmpMgmtTaskExit` | 管理任务退出 |
| 960-970 | RTMP_MAC_PCI 中断处理 | 关闭中断 |
| 973-975 | 释放 IRQ 注册 | 中断解除 |
| 977-980 | `SINGLE_SKU_V2` | SKU 参数重置 |
| 983 | → **`tm_exit(pAd)`** | TM 退出 |
| 986 | → **`qm_exit_perband(pAd)`** | QM 退出 → qm.c |
| 988 | `tr_ctl_exit(pAd)` | TX/RX 控制退出 |
| 991 | → `hw_stop(pAd)` | **有源码：硬件停止** |
| 996 | `UserCfgExit` | 用户配置退出 |

### 1001-1100 行 | 更多释放

| 行号 | 内容 | 说明 |
|------|------|------|
| 1001-1003 | `DOT11R_FT_SUPPORT: FT_RIC_Release` | FT 释放 |
| 1005-1007 | `BACKGROUND_SCAN_SUPPORT: BackgroundScanDeInit` | 后台扫描 |
| 1009-1010 | `AutoChSelRelease` | 自动信道选择 |
| 1011-1013 | `MAC_REPEATER_SUPPORT → RepeaterCliReset` | MAC 中继 |
| 1018-1023 | 释放 spinlock | `CmdQLock`, `BPCC_CmdQLock`, `TimerQLock` |
| 1025 | → `HwCtrlExit` | HW 控制退出 |
| 1028-1030 | `ReduceAckExit` | 减少 ACK 退出 |
| 1031-1033 | `WIFI_MODULE_DVT → mdvt_exit` | DVT 退出 |
| 1035-1062 | `PRE_CAL_TRX_SET1/2_SUPPORT` | 校准内存释放 |
| 1064-1076 | `physical_device_all_timer_list_release` | physical device 定时器 |
| 1079-1085 | rxv raw data 释放 | debug 数据 |
| 1087-1099 | `INTERNAL_CAPTURE_SUPPORT / WIFI_SPECTRUM_SUPPORT` | IQ/L32/M32/H32 数组释放 |

### 1101-1200 行 | 更多释放 + 配置写入

| 行号 | 内容 | 说明 |
|------|------|------|
| 1101-1103 | `OCE_SUPPORT: OceRelease` | OCE 释放 |
| 1110-1115 | `DABS_QOS` | QoS 参数表清理 |
| 1116-1119 | `MT_DFS_SUPPORT: Nop_List_Backup` | DFS NOP 列表备份 |
| 1120-1122 | `WIFI_DIAG: diag_proc_exit` | 诊断退出 |
| 1123-1125 | `WF_RESET_SUPPORT: ser_mngr_free_event_cb` | SER 事件 |
| 1128 | `RtmpPhyNetDevMainCreate()` | 物理 netdev 创建 |
| 1156-1386 | `CONFIG_STA_SUPPORT + PROFILE_STORE`: `WriteConfToDatFile()`, `WriteDatThread()` | STA 配置写入回 DAT 文件 |

### 1388-1422 行 | 错误恢复

| 行号 | 内容 | 说明 |
|------|------|------|
| 1388-1421 | `ERR_RECOVERY`: `Set_ErrDetectOn_Proc`, `Set_ErrDetectMode_Proc` | 错误检测 proc 接口，调用 `CmdExtGeneralTestOn/Mode` |

---

## 二、qm.c 逐行摘要

### 1-100 行 | AMSDU 调试 + STA 队列清理

| 行号 | 内容 | 说明 |
|------|------|------|
| 17 | `#include "rt_config.h"` | 总包含头 |
| 19-54 | `DBG_AMSDU: amsdu_history_exec()` | AMSDU 历史统计定时器回调（调试用） |
| 57 | `ge_sta_clean_queue()` | 清理指定 WCID 的 TX 队列和 PS 队列 |
| 66-77 | WCID_ALL 或单 WCID 模式 | 
| 85-97 | 遍历 `WMM_QUE_NUM` 个 AC 队列，`RemoveHeadQueue` 释放包 | 
| 99-111 | PS 队列清理 |

### 101-200 行 | QM 退出 + 管理帧入队

| 行号 | 内容 | 说明 |
|------|------|------|
| 115 | `ge_qm_exit()` | QM 退出：释放 MGMT SWQ → HIGH PRI SWQ → STA 队列 → TX SWQ FIFO |
| 134-135 | `DBG_AMSDU: RTMPReleaseTimer` | 调试定时器释放 |
| 137-139 | `CONFIG_TX_DELAY`: 释放 `que_agg_timer` | TX 延迟定时器 |
| 141-153 | `MGMT_SWQ` 清空释放 | Mgmt 软件队列 |
| 155-167 | `HIGH_PRI_SWQ` 清空释放 | 高优先级软件队列 |
| 169 | → `ge_sta_clean_queue(pAd, WCID_ALL)` | STA 队列清理 |
| 171-176 | 释放所有 AC 的 TX SWQ spinlock 和 FIFO 内存 | |
| 182 | `ge_enq_mgmtq_pkt()` | 管理帧入队：检查 wlan 状态 → MGMT_QUE_MAX_NUMS 上限 → `InsertTailQueue` → `schedule_tx_que` |
| 193-196 | MGMT_SWQ 长度检查 | |
| 202 | → `qm_ops->schedule_tx_que()` | 触发 TX 调度 |

### 201-300 行 | 数据帧入队

| 行号 | 内容 | 说明 |
|------|------|------|
| 211 | `ge_enq_dataq_pkt()` | 数据帧入队 |
| 220-224 | `wlan_operate_get_state()` 检查 wlan 状态 | |
| 226-238 | 非高优先级：`TxSwQueue` 长度检查 → `ge_enq_req()` → `schedule_tx_que()` |
| 239-251 | 高优先级：直接入 `HIGH_PRI_SWQ` |
| 257 | `ge_enq_pkt()` | 通用入队函数（加锁 + InsertTailQueue） |
| 266 | `ge_enq_psq_pkt()` | PS 队列入队 |
| 273 | `ge_enq_delayq_pkt()` | 延迟队列入队 |
| 280 | `ge_schedule_tx_que()` | TX 队列调度：遍历 4 个 AC 找非空 WCID → 通过 `tm_ops->schedule_task()` 或 `schedule_task_async_on()` 触发 TM |

### 301-400 行 | 队列 dump + 调试

| 行号 | 内容 | 说明 |
|------|------|------|
| 311 | `ge_sta_dump_queue()` | 调试 dump：根据 `pkt_type` 打印 MGMT/HIGH_PRI/PS/DATA 队列内容 |
| 333-432 | 分 `TX_DATA` / `TX_DATA_PS` / `TX_DATA_HIGH_PRIO` / `TX_MGMT` 四种类型 dump |

### 401-500 行 | 全局队列 dump

| 行号 | 内容 | 说明 |
|------|------|------|
| 441 | `ge_dump_all_sw_queue()` | dump 所有软件队列 |
| 449-477 | MGMT SWQ dump | |
| 480-505 | HIGH_PRI SWQ dump | |
| 507-585 | 遍历所有 STA，dump PS 队列和每个 AC 的 DATA 队列 | |

### 501-600 行 | TX SWQ dump + 状态检查

| 行号 | 内容 | 说明 |
|------|------|------|
| 590 | `ge_tx_swq_dump()` | 打印 TX SWQ FIFO 内容 |
| 618 | `ge_get_swq_state()` | 获取 SWQ 状态 |
| 623 | `ge_set_swq_state()` | 设置 SWQ 状态 |
| 629 | `ge_get_swq_free_num()` | 获取 SWQ 空闲数量 |
| 644 | `ge_check_swq_state()` | 检查 SWQ 高/低水位状态，返回 `TX_QUE_HIGH_TO_HIGH/LOW_TO_HIGH` 等 |

### 601-700 行 | `ge_enq_req()` 入队请求

| 行号 | 内容 | 说明 |
|------|------|------|
| 669 | `ge_enq_req()` | 核心入队逻辑 |
| 685-691 | `enqCount > SQ_ENQ_NORMAL_MAX` 且队列深度 > RESERVE → 丢弃 | 流控 |
| 693 | 获取 `fifo_swq->enqIdx` |
| 695-711 | 空槽位 + `enq_cap` → `TR_ENQ_COUNT_INC` → `InsertTailQueueAc` → `swq[enq_idx] = wcid` → `INC_RING_INDEX` → 如果 SWQ 满则 `tx_flow_set_state_block` |
| 713-719 | 槽位被占 → 丢弃（`tx_sw_dataq_drop++`） |

### 701-800 行 | `ge_deq_req()` 出队请求

| 行号 | 内容 | 说明 |
|------|------|------|
| 746 | `ge_deq_req()` | 查询下一个要出队的 wcid 和队列 |
| 756-785 | `info` 初始化：target_que/wcid 判断 |
| 799-827 | 特定 WCID 模式：遍历优先级查找非空队列 |
| 837-858 | 全局模式：遍历 4 个 AC 的 `fifo_swq` 找第一个非空 wcid |

### 801-900 行 | 继续 `ge_deq_req()` + `ge_deq_report()`

| 行号 | 内容 | 说明 |
|------|------|------|
| 889 | `ge_deq_report()` | 出队报告：更新 `fifo_swq` 的 deqIdx，重置水位状态 |
| 910-925 | 循环：`swq[deqIdx] == cur_wcid` → 清零 → `INC_RING_INDEX` → 如果 `NO_ENOUGH_SWQ_SPACE` 解除则 `tx_flow_set_state_block(FALSE)` |
| 937-943 | 更新 quota 计数 |

### 901-1000 行 | AMSDU 限制 + 调试

| 行号 | 内容 | 说明 |
|------|------|------|
| 946 | `check_amsdu_limit()` | AMSDU 大小和数量限制检查 |
| 958-975 | 判断 `hw_max_amsdu_nums` 和 `amsdu_limit_len_adjust` |
| 978-991 | `RANDOM_PKT_GEN`: `random_write_resource_idx()` | 随机 TX 资源索引（调试用） |
| 993-1008 | `CONFIG_TX_DELAY: que_agg_timeout()` | TX 延迟聚合超时处理 |

### 1001-1100 行 | TX 延迟出队 + `deq_packet_gatter()`

| 行号 | 内容 | 说明 |
|------|------|------|
| 1010 | `ge_tx_deq_delay()` | TX 延迟判断 |
| 1046-1054 | `HWIFI_SUPPORT: pad_to_mac_dev()` | hwifi mac_dev 转换 |
| 1056 | `deq_packet_gatter()` | 核心出队函数：从 tr_entry→tx_queue 取出包 |
| 1080 | `RTMP_IRQ_LOCK` → `RemoveHeadQueue` |
| 1091-1100 | 出队 → `TR_ENQ_COUNT_DEC` → `wdev_search_by_pkt` |
| 1103 | → `tx_pkt_classification()` | TX 帧类型分类 |
| 1105-1114 | AMSDU 帧判定 → `check_amsdu_limit` |
| 1116-1131 | **`HWIFI_SUPPORT`: `mac_dev->ops->tx_check_resource()` → 闭源 hwifi 接口** |
| 1134-1161 | 资源不足 → 放回队列 → `full_qid[q_idx] = TRUE` / `q_max_cnt[q_idx] = 0` |
| 1163-1176 | 资源充足 → 累加统计 → `InsertTailQueue(&TxPacketList)` |

### 1101-1200 行 | `deq_packet_gatter()` 续

| 行号 | 内容 | 说明 |
|------|------|------|
| 1191-1194 | AMSDU 连续出队：goto `dequeue` |
| 1198-1218 | AMSDU → Legacy 降级 + DBG_AMSDU 统计 |

### 1201-1300 行 | 高优先级包出队

| 行号 | 内容 | 说明 |
|------|------|------|
| 1236 | `get_high_prio_pkt()` | 从 HIGH_PRI_SWQ 取包 |
| 1250 | `first_high_prio_pkt()` | 查看 HIGH_PRI_SWQ 头包 |
| 1264 | `ge_deq_high_prio_pkt()` | 高优先级出队：`first_high_prio_pkt` → `tx_check_resource(TX_HIGHPRIO_RESOURCE)` → `get_high_prio_pkt` |
| 1286-1300 | `hif_get_resource_idx()` → `tx_check_resource()` | **HIF 层和 hwifi 层接口** |
| 1327-1338 | 填充 `tx_blk` → `InsertTailQueue` |

### 1301-1400 行 | 高优先级出队续 + 管理帧出队

| 行号 | 内容 | 说明 |
|------|------|------|
| 1349 | `ge_deq_pkt()` | 通用出队 |
| 1365 | `ge_get_psq_pkt()` | PS 队列出队 |
| 1370 | `get_mgmt_pkt()` | 管理帧出队 |
| 1378 | `ge_deq_delayq_pkt()` | 延迟队列出队 |
| 1383 | `first_mgmt_pkt()` | 查看管理帧头包 |
| 1398 | `ge_deq_mgmt_pkt()` | 管理帧出队：`first_mgmt_pkt` → `wdev_search_by_pkt` → `IS_WCID_VALID` → `HWIFI_SUPPORT: tx_check_resource` → `get_mgmt_pkt` |

### 1401-1500 行 | 管理帧出队续 + 数据包 V2 出队

| 行号 | 内容 | 说明 |
|------|------|------|
| 1454-1455 | **`HWIFI_SUPPORT`: `mac_dev->ops->tx_check_resource(&mac_dev->hw, txq, TX_HIGHPRIO_RESOURCE)`** → **闭源 hwifi 接口** |
| 1484 | `ge_deq_data_pkt_v2_process()` | 数据包 V2 处理：从 `TxPacketList` 取包 → `wdev_search_by_pkt` → `hif_get_resource_idx` → `tx_pkt_classification` → `hif_get_tx_buf` |

### 1501-1600 行 | 数据包 V2 批量出队

| 行号 | 内容 | 说明 |
|------|------|------|
| 1523 | `ge_deq_data_pkt_v2()` | V2 批量数据出队：遍历 4 AC → 检查 SWQ → `CUT_THROUGH: mt_ct_get_hw_resource_free_num()` → **有源码** |
| 1560-1594 | 每 AC 循环：检查资源 → `CUT_THROUGH` 资源检查 |
| 1597-1654 | while 循环：→ `tr_entry_get` → `CONFIG_TX_DELAY` 检查 → 出队 → `InsertTailQueue` → `swq[deqIdx]` 清零 → `INC_RING_INDEX` |

### 1601-1700 行 | `ge_deq_data_pkt()` + `ge_tx_pkt_deq_func()` 开始

| 行号 | 内容 | 说明 |
|------|------|------|
| 1659 | `ge_deq_data_pkt()` | V1 数据出队包装：`ge_deq_req` → `deq_packet_gatter` → `ge_deq_report` |
| 1681 | `RTMPRxDataDeqOffloadToOtherCPU()` | RX 数据出队卸载到其他 CPU |
| 1688 | **`ge_tx_pkt_deq_func()`** | **主 TX 出队函数（核心调度循环）** |
| 1713-1723 | 停止检查：`TX_FLAG_STOP_DEQUEUE`, `ERR_RECOVERY` |
| 1729-1752 | while 循环：`ge_deq_mgmt_pkt` → `ge_deq_high_prio_pkt` → `qm_ops->deq_data_pkt` → `wdev_ops->tx_pkt_handle()` |
| 1750 | **→ `wdev_ops->tx_pkt_handle(pAd, wdev, pTxBlk)`** | **有源码：wdev 操作表中的 TX 处理** |

### 1701-1800 行 | `ge_tx_pkt_deq_func()` 续 + `ge_bss_clean_queue()`

| 行号 | 内容 | 说明 |
|------|------|------|
| 1774-1777 | `HWIFI_SUPPORT: mac_dev->ops->tx_kick()` | **闭源 hwifi 接口** |
| 1779-1780 | 资源不足 → `tm_ops->schedule_task()` 重新调度 |
| 1789 | `ge_bss_clean_queue()` | BSS 队列清理：遍历 STA → `qm_leave_queue_pkt` |

### 1801-1900 行 | `ge_qm_init()` + TX 延迟初始化

| 行号 | 内容 | 说明 |
|------|------|------|
| 1812 | `ge_qm_init()` | QM 初始化：分配 MGMT SWQ → HIGH_PRI SWQ → TX SWQ FIFO |
| 1820-1823 | 初始化 spinlock 和队列头 | |
| 1826 | `TxSwQMaxLen = MAX_PACKETS_IN_QUEUE` | |
| 1829-1846 | 动态分配 `tx_swq_fifo` + 初始化 4 AC 的 SWQ | |
| 1849-1853 | `DBG_AMSDU` 定时器 | |
| 1854-1856 | `amsdu_fix_num`, `max_tx_process` | |
| 1866 | `RTMPDeQueuePacket()` | 空壳函数 |
| 1875 | `ge_tx_delay_init()` | TX 延迟初始化：`chip_tx_deley_parm_init` → `MtCmdCr4Set()` 向 MCU 写入延迟配置 |

### 1901-2000 行 | `ge_qm_ops` 结构体 + `qm_leave_queue_pkt()` + 通知链

| 行号 | 内容 | 说明 |
|------|------|------|
| 1910 | **`struct qm_ops ge_qm_ops`** | **QM 操作表（GENERIC_QM）**：包含 `init_perband`, `exit_perband`, `enq_mgmtq_pkt`, `enq_dataq_pkt`, `deq_tx_pkt`, `schedule_tx_que`, `deq_data_pkt`, `deq_data_pkt_v2` 等 |
| 1931 | `ge_qm_ops` 声明为 `extern` 的同名变量 `ge_qm_ops` | 注意：line 1910 定义，line 1931 声明 extern `fp_qm_ops` |
| 1932 | **`extern struct qm_ops fp_qm_ops;`** | **↗ FAST_PATH_QM 操作表声明（在 fp_qm.c 中定义）↗** |
| 1934 | `qm_leave_queue_pkt()` | 从队列中移除属于指定 wdev 的所有包 |

### 2001-2106 行 | 通知链 + QM 初始化接口

| 行号 | 内容 | 说明 |
|------|------|------|
| 1972 | `qm_for_wsys_notify_handle()` | WSYS 通知处理：`WSYS_NOTIFY_CLOSE` → `bss_clean_queue`；`WSYS_NOTIFY_DISCONNT_ACT` → `sta_clean_queue` |
| 2004 | `qm_notify_register()` | 注册 WSYS 通知链 |
| 2018 | `qm_notify_unregister()` | 注销 WSYS 通知链 |
| 2029 | **`qm_init(VOID *ph_dev)`** | **QM 模块级初始化**：根据 `cap->qm` 选择 `ge_qm_ops`（GENERIC_QM）或 `fp_qm_ops`（FAST_PATH_QM） |
| 2035-2038 | 选择分支：`GENERIC_QM` → `PD_SET_QM_OPS(ph_dev, &ge_qm_ops)`；`FAST_PATH_QM` → `PD_SET_QM_OPS(ph_dev, &fp_qm_ops)` |
| 2042-2043 | 回调 `qm_ops->init_physical_dev()` | |
| 2048 | `qm_exit()` | QM 模块级退出 |
| 2059 | `qm_init_perband()` | per-band 初始化：`qm_ops->init_perband` → `CONFIG_TX_DELAY: tx_delay_init` → `qm_notify_register` |
| 2078 | `qm_exit_perband()` | per-band 退出：`qm_notify_unregister` → `qm_ops->exit_perband` |
| 2089 | `remove_queue_head()` | 通用队列头移除函数 |
| 2106 | `EXPORT_SYMBOL(remove_queue_head)` | **唯一导出符号** |

---

## 三、条件编译分支表

### rtmp_init_inf.c 条件编译分支

| 宏/条件 | 行号范围 | 作用域 | 说明 |
|---------|---------|--------|------|
| `DOT11R_FT_SUPPORT` | 28-30 | 全篇 | FT 快速漫游 include |
| `CFG_SUPPORT_FALCON_SR` | 31-33 | 全篇 | Falcon SR include |
| `CONFIG_STA_SUPPORT` | 37-41 | 全篇 | STA 模式专用块 |
| `PROFILE_STORE` | 38-40 | rtmp_cfg_init 后 | 配置写入 |
| `CONFIG_PROFILE_OFF` | 52-54, 86-94 | rtmp_cfg_init | 关闭配置读取 |
| `FTM_SUPPORT` | 59-61 | rtmp_cfg_init | FTM |
| `MBO_SUPPORT` | 62-64 | rtmp_cfg_init | MBO |
| `OCE_SUPPORT` | 65-68, 96-98 | rtmp_cfg_init | OCE |
| `DPP_SUPPORT` | 69-71 | rtmp_cfg_init | DPP |
| `DOT11_HE_AX` | 117-121, 181-186 | rtmp_sys_exit/init | HE(AX) |
| `WIFI_TWT_SUPPORT` | 118-121, 183-186 | rtmp_sys_exit/init | TWT |
| `RTMP_TIMER_TASK_SUPPORT` | 127-130 | rtmp_sys_exit | 定时器任务 |
| `DBG_STARVATION` | 139-141 | rtmp_sys_init | 饥饿调试 |
| `ERR_RECOVERY` | 200-202, 1388-1421 | 多处 | 错误恢复 |
| `CONFIG_WLAN_SERVICE` | 228-395 | 整块 | WLAN 服务 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | 310-312 | mt_service_init | RA 固件卸载 |
| `DOT11_VHT_AC` | 323-326 | mt_service_init | VHT(AC) |
| `INTERFACE_SPEED_DETECT` | 397-404, 414-420, 529-552 | mt_wifi_init | 接口速度检测 |
| `RTMP_PCI_SUPPORT` | 416-419, 530-545 | mt_wifi_init | PCI 支持 |
| `RTMP_RBUS_SUPPORT` | 546-551 | mt_wifi_init | RBUS 支持 |
| `CONFIG_AP_SUPPORT` | 428-432, 516-520, 576-578 | mt_wifi_init | AP 模式 |
| `CONFIG_STA_SUPPORT` | 433-437, 521-525, 628-702 | 多处 | STA 模式 |
| `TXBF_SUPPORT` | 494-498, 591-595 | mt_wifi_init | Beamforming |
| `SMART_CARRIER_SENSE_SUPPORT` | 501-503 | mt_wifi_init | SCS |
| `LED_CONTROL_SUPPORT` | 475-478, 954-956 | 多处 | LED 控制 |
| `MAC_INIT_OFFLOAD` | 510-512 | mt_wifi_init | MAC 卸载 |
| `WIFI_MODULE_DVT` | 513-515, 1031-1033 | 多处 | DVT |
| `CONFIG_ATE` | 526-528, 923-925 | 多处 | ATE |
| `DYNAMIC_VGA_SUPPORT` | 555-560 | mt_wifi_init | VGA |
| `UAPSD_SUPPORT` | 562-564 | mt_wifi_init | UAPSD |
| `MAT_SUPPORT` | 566-569 | mt_wifi_init | MAT |
| `MT_WOW_SUPPORT` | 570-572, 707-709, 896-903 | 多处 | WoW |
| `REDUCE_TCP_ACK_SUPPORT` | 579-581, 1028-1030 | 多处 | TCP ACK 减少 |
| `CFG_SUPPORT_CSI` | 582-584 | mt_wifi_init | CSI |
| `ACK_CTS_TIMEOUT_SUPPORT` | 598-603 | mt_wifi_init | ACK/CTS 超时 |
| `WSC_INCLUDED` | 691-705 | RTMPDrvOpen | WSC |
| `CFG_RED_SUPPORT` | 713-716 | RTMPDrvOpen | RED |
| `DABS_QOS` | 718-721, 1110-1115 | 多处 | DABS |
| `GN_MIXMODE_SUPPORT` | 738-741 | RTMPDrvOpen | GN 混合模式 |
| `MT_DFS_SUPPORT` | 742-745, 1116-1119 | 多处 | DFS |
| `BACKGROUND_SCAN_SUPPORT` | 742-745, 1005-1007 | 多处 | 后台扫描 |
| `BAND_STEERING` | 747-754 | RTMPDrvOpen | 波段引导 |
| `WIFI_DIAG` | 755-757, 1120-1122 | 多处 | 诊断 proc |
| `CUSTOMER_VENDOR_IE_SUPPORT` | 767-773, 818-868 | RTMPDrvClose | 客户定制 IE |
| `EXT_BUILD_CHANNEL_LIST` | 870-878 | RTMPDrvClose | 外部信道列表 |
| `DOT11N_DRAFT3` | 884-892 | RTMPDrvClose | 802.11n 共存 |
| `WOW_IFDOWN_SUPPORT` | 896-903 | RTMPDrvClose | WoW 接口 down |
| `CLIENT_WDS` | 910-912 | RTMPDrvClose | WDS |
| `DOT11V_MBSSID_SUPPORT` | 815-817, 907-909 | RTMPDrvClose | 11v MBSSID |
| `SINGLE_SKU_V2` | 977-980 | RTMPDrvClose | SKU V2 |
| `WLAN_SKB_RECYCLE` | 993-995 | RTMPDrvClose | SKB 回收 |
| `MAC_REPEATER_SUPPORT` | 1011-1013 | RTMPDrvClose | MAC 中继 |
| `PRE_CAL_TRX_SET1_SUPPORT` | 1035-1048 | RTMPDrvClose | 预校准 SET1 |
| `PRE_CAL_TRX_SET2_SUPPORT` | 1049-1062 | RTMPDrvClose | 预校准 SET2 |
| `RT_CFG80211_SUPPORT` | 1070-1074, 1141-1151 | 多处 | cfg80211 |
| `DOT11_SAE_SUPPORT` | 1071-1073 | RTMPDrvClose | SAE |
| `INTERNAL_CAPTURE_SUPPORT` | 1087-1099 | RTMPDrvClose | 内部捕获 |
| `WIFI_SPECTRUM_SUPPORT` | 1087-1099 | RTMPDrvClose | 频谱 |
| `OCE_SUPPORT` | 1101-1103 | RTMPDrvClose | OCE 释放 |
| `WIFI_DIAG` | 1120-1122 | RTMPDrvClose | 诊断释放 |
| `WF_RESET_SUPPORT` | 1123-1125 | RTMPDrvClose | WF 重置 |
| `HOSTAPD_MBSS_SUPPORT` | 1142-1150 | RtmpPhyNetDevMainCreate | hostapd |
| `PROFILE_STORE` | 1157-1385 | 大块 | DAT 配置写入 |
| `WPS_UNCONFIG_FEATURE_SUPPORT` | (Makefile) | 全局 | WPS |

### qm.c 条件编译分支

| 宏/条件 | 行号范围 | 说明 |
|---------|---------|------|
| `DBG_AMSDU` | 18-54, 122-135, 1849-1853, 1201-1218 | AMSDU 历史调试 |
| `CONFIG_TX_DELAY` | 126-139, 993-1043, 1616-1619, 1784-1786, 1876-1906, 1927-1929 | TX 延迟聚合 |
| `RANDOM_PKT_GEN` | 978-991 | 随机 TX 资源 |
| `HWIFI_SUPPORT` | 1047-1054, 1068-1069, 1081-1084, 1116-1131, 1271-1275, 1404-1409, 1435-1461, 1701-1702, 1774-1777 | hwifi 适配层 |
| `DBG_DIAGNOSE` | 729-735, 1148-1158, 1759-1770 | 诊断 |
| `DBG_TXQ_DEPTH` | 731-733, 1153-1155 | TX 队列深度 |
| `CUT_THROUGH` | 1529-1531, 1572-1594 | 透传模式 |
| `ERR_RECOVERY` | 1718-1723 | 错误恢复 |
| `CONFIG_TP_DBG` | 1704-1706 | 吞吐量调试 |
| `DBG_DEQUE` | 1754-1771 | 出队调试 |
| `IP_ASSEMBLY` | 1858-1861 | IP 组包 |
| `MEMORY_OPTIMIZATION` | (qm.h 101-107) | 队列上限缩减 |
| `GENERIC_QM` / `FAST_PATH_QM` | 2035-2038, (qm.h 42-43) | **QM 模式选择** |

---

## 四、有源码分析

### 4.1 调用链图

```
mt_wifi_init()  [rtmp_init_inf.c:406]
  ├── rtmp_sys_init()  [rtmp_init_inf.c:452]
  │     ├── RtmpMgmtTaskInit()
  │     ├── bcn_bpcc_TaskInit()
  │     ├── HwCtrlInit()  ──────────→ 【hw_ctrl 层：open source】
  │     ├── rtmp_cfg_init()
  │     ├── MeasureReqTabInit()
  │     ├── TpcReqTabInit()
  │     ├── qm_init_perband() ──────→ qm.c:2059
  │     │     └── ge_qm_init() ─────→ qm.c:1812
  │     └── tm_init() ──────────────→ 【tm.c: open source】
  ├── hw_start() ───────────────────→ 【hw_ctrl 层：有源码 ↗】
  ├── MlmeInit()
  ├── tr_ctl_init()
  ├── qm_init_perband()  (already)
  ├── AsicSetMacTxRx() ────────────→ 【asic 层】
  ├── rtmp_ap_init() / rtmp_sta_init()
  └── MtCmdCr4Set() ───────────────→ 【MCU 命令：有源码 ↗】

TX 数据路径:
ge_enq_dataq_pkt()  [qm.c:211]
  └── ge_enq_req()   [qm.c:669]
        └── InsertTailQueueAc()
              └── tx_flow_set_state_block()

ge_tx_pkt_deq_func()  [qm.c:1688]
  ├── ge_deq_mgmt_pkt() → get_mgmt_pkt()
  ├── ge_deq_high_prio_pkt()
  │     └── hif_get_resource_idx() → tx_check_resource()
  │           └── mac_dev->ops->tx_check_resource()  → 【hwifi 闭源 ↗】
  ├── qm_ops->deq_data_pkt()
  │     └── deq_packet_gatter()
  │           └── mac_dev->ops->tx_check_resource()  → 【hwifi 闭源 ↗】
  └── wdev_ops->tx_pkt_handle()  ─→ 【wdev 闭源 ↗】
        └── mac_dev->ops->tx_kick()  → 【hwifi 闭源 ↗】
```

### 4.2 有源码标记（↗）

以下接口位于开放源码和有源码的边界：

| 边界函数/符号 | 所在文件 | 闭源方 | 说明 |
|-------------|---------|-------|------|
| `hw_start()` | hw_ctrl/ | hw_ctrl 层 | 硬件启动入口 |
| `hw_stop()` | hw_ctrl/ | hw_ctrl 层 | 硬件停止 |
| `HwCtrlInit/Exit()` | hw_ctrl/ | hw_ctrl 层 | HW 控制初始化 |
| `AsicSetMacTxRx()` | hw_ctrl/ | ASIC 层 | MAC TX/RX 设置 |
| `asic_show_mac_info()` | hw_ctrl/ | ASIC 层 | MAC 信息打印 |
| `asic_set_rts_retrylimit()` | hw_ctrl/ | ASIC 层 | RTS 重试限制 |
| `MtCmdCr4Set()` | chip/mcu/ | MCU FW 通信 | CR4 命令（FW 交互） |
| `mt_agent_init_service()` | ate/wlan_service/ | Agent 服务 | WLAN 测试服务 |
| `mac_dev->ops->tx_check_resource()` | wlan_hwifi/ | **hwifi 有源码模块** | TX 资源检查 |
| `mac_dev->ops->tx_kick()` | wlan_hwifi/ | **hwifi 有源码模块** | TX 启动通知 |
| `wdev_ops->tx_pkt_handle()` | wdev | **wdev ops 有源码** | TX 包处理最终分派 |
| `hif_get_resource_idx()` | hif/ | HIF 层 | 硬件资源索引获取 |
| `hif_get_tx_buf()` | hif/ | HIF 层 | TX 缓冲区获取 |
| `PD_GET_QM_OPS()`/`PD_SET_QM_OPS()` | physical_device.h | 物理设备结构 | QM 操作表挂载点 |
| `mt_ct_get_hw_resource_free_num()` | chip/mac_mt/ | **CUT_THROUGH 路径** | 硬件资源空闲计数 |
| `chip_tx_deley_parm_init()` | chip/ | **有源码** | TX 延迟参数初始化 |
| `fp_qm_ops`（FAST_PATH_QM 表） | common/fp_qm.c | 内部边界 | 与 ge_qm_ops 同级同目录，但函数指针跨 `chip/` 层 |

### 4.3 有源码说明

**第一层：hw_ctrl → 物理硬件**
- `hw_start()`, `hw_stop()`, `HwCtrlInit/Exit()` 是软件到硬件的抽象边界。
- 这些函数的实现在 `hw_ctrl/` 目录内，参考 `chip/mt7992/mt7992.c` 中的 `chip_cap` 配置。
- mt7992.c（约 12000 行）和 mt7990.c（约 11000 行）是**芯片级完整源码**。

**第二层：MCU/FW 命令**
- `MtCmdCr4Set()` 通过 MCU 与内部 CR4 处理器通信，写入固件参数。
- MCU 固件本身是预编译 `.o`（如 `mt_cmm_mac.o`），源码不在仓库中。

**第三层：hwifi（WLAN HW 抽象接口）**
- `mac_dev->ops->tx_check_resource()`、`tx_kick()` 通过函数指针表调用。
- 实现位于 `wlan_hwifi/` 有源码模块（独立 Makefile：`src/wlan_hwifi/Makefile`）。

**第四层：FAST_PATH_QM vs GENERIC_QM 选择**
- `qm_init()`（qm.c:2029）根据 `cap->qm` 选择：
  - `GENERIC_QM` → `ge_qm_ops`（qm.c 内实现，全开放）
  - `FAST_PATH_QM` → `fp_qm_ops`（fp_qm.c 内实现，开放源码但调用链进 `chip/mac_mt/` 的闭源路径）
- mt7992 和 mt7990 芯片配置 `cap->qm = FAST_PATH_QM`

### 4.4 预编译有源码对象

| 对象文件 | 来源 | 说明 |
|---------|------|------|
| `chip/mt_cmm_mac.o` | `dl/*.tar.xz` | 内部 MAC 层预编译对象（芯片通用） |
| `wlan_hwifi` 模块 | `src/wlan_hwifi/` | 独立有源码模块，hwifi 操作表实现 |

---

## 五、汇总表

### 5.1 文件基本信息

| 项目 | rtmp_init_inf.c | qm.c |
|------|----------------|------|
| 总行数 | 1422 | 2106 |
| 函数数 | ~23（含 static） | ~50（含 static） |
| 条件编译分支 | ~45+ | ~18+ |
| EXPORT_SYMBOL | 0 | 1（`remove_queue_head`） |
| 头文件 | `rt_config.h` | `rt_config.h` |

### 5.2 调用关系总结

```
rtmp_init_inf.c:
  mt_wifi_init() ─── rtmp_sys_init() ─── qm_init_perband() ───→ qm.c
                                      └── tm_init()           → tm.c
               └── hw_start()         → 【有源码：hw_ctrl】
               └── MlmeInit()         → mlme.c
               └── tr_ctl_init()      → tr_ctl

  RTMPDrvOpen()  ─── MLME / WSC / WoW / BAND_STEERING

  RTMPDrvClose() ─── tm_exit() → qm_exit_perband() → qm.c
                  └── hw_stop() → 【有源码】

qm.c:
  qm_init() ─── PD_SET_QM_OPS(ge_qm_ops / fp_qm_ops)
            └── qm_ops->init_physical_dev() → 【有源码】

  qm_init_perband() ─── ge_qm_init() → SWQ 分配 / spinlock
                    └── qm_notify_register() → WSYS 通知链

  qm_exit_perband() ─── ge_qm_exit() → SWQ 释放

  ge_enq_mgmtq_pkt() ─── InsertTailQueue → qm_ops->schedule_tx_que
  ge_enq_dataq_pkt() ─── ge_enq_req() → InsertTailQueueAc
                                        → tx_flow_set_state_block

  ge_tx_pkt_deq_func() ─── ge_deq_mgmt_pkt()
                        └── ge_deq_high_prio_pkt()
                        └── qm_ops->deq_data_pkt()
                        └── wdev_ops->tx_pkt_handle() → 【有源码】

  ge_schedule_tx_que() ─── tm_ops->schedule_task() → TM 层
```

### 5.3 关键闭源穿越点

| 穿越方向 | 调用点 | 有源码接口 |
|---------|--------|---------|
| open → closed | `hw_start(pAd)` | hw_ctrl 硬件启动 |
| open → closed | `hw_stop(pAd)` | hw_ctrl 硬件停止 |
| open → closed | `MtCmdCr4Set()` | MCU CR4 命令 |
| open → closed | `mac_dev->ops->tx_check_resource()` | hwifi 资源检查 |
| open → closed | `mac_dev->ops->tx_kick()` | hwifi TX 启动 |
| open → closed | `wdev_ops->tx_pkt_handle()` | wdev TX 分派 |
| open → closed | `hif_get_resource_idx()` | HIF 资源索引 |
| open → closed | `qgm_ops->init_physical_dev()` | chip 级 QM 初始化 |
| closed → open | `qm_ops->enq_dataq_pkt/enq_mgmtq_pkt` 等 | QM 操作表回调 |

### 5.4 QM 两种实现对比

| 特性 | GENERIC_QM（ge_qm_ops） | FAST_PATH_QM（fp_qm_ops） |
|------|------------------------|--------------------------|
| 定义位置 | qm.c:1910 | fp_qm.c:1445 |
| 功能完整度 | 全功能 | 子集（依赖 hwifi） |
| 数据路径 | 软件队列 → tm_ops → wdev_ops | 软件队列 → hwifi/mac_dev 直通 |
| 适用芯片 | 旧平台 / 调试 | mt7992, mt7990 |
| 源码开放 | 全开放（本文件） | 开放（fp_qm.c），但调用链入有源码 |

---

## 六、路径清单

| 路径 | 说明 |
|------|------|
| `mt_wifi/common/rtmp_init_inf.c` | 驱动初始化和关闭主入口 |
| `mt_wifi/common/qm.c` | Queue Manager（GENERIC_QM 路径） |
| `mt_wifi/common/fp_qm.c` | Fast Path QM（FAST_PATH_QM 路径） |
| `mt_wifi/include/qm.h` | QM 操作表结构体和常量定义 |
| `mt_wifi/include/hw_ctrl/physical_device_api.h` | PD_GET/SET_* 宏，QM 数据结构 |
| `mt_wifi/include/hdev_ctrl.h` | hc_get_hw_band_idx/chip_cap/hif_ctrl 声明 |
| `mt_wifi/hw_ctrl/hw_ctrl.c` | HW 控制层（含 hw_start/stop） |
| `mt_wifi/hw_ctrl/cmm_asic.c` | ASIC 级操作（AsicSetMacTxRx 等） |
| `mt_wifi/chip/mt7992/mt7992.c` | MT7992 芯片适配（cap->qm = FAST_PATH_QM） |
| `mt_wifi/chip/mt7990/mt7990.c` | MT7990 芯片适配 |
| `mt_wifi/chip/mac_mt/` | 内部 MAC 层（`mt_fmac.c`, `mt_bmac.c`） |
| `mt_wifi/chip/mcu/` | MCU/FW 通信（`andes_mt.c`, `cmm_fw_uni_cmd/event.c`, `mt_cmd.c`） |
| `mt_wifi/chip/rules.mk` | `mt_cmm_mac.o` 预编译对象引用 |
| `mt_wifi/os/linux/tm.c` | Task Manager（TM，开放源码） |
| `wlan_hwifi/` | **有源码模块**：hwifi MAC 设备操作表 |
| `mt_wifi/common/rules.mk` | 编译对象清单（qm.o, fp_qm.o, rtmp_init_inf.o） |
