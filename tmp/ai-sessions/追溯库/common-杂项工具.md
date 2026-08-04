# common/ 杂项工具文件追溯

> 路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/`  
> 批次：10 个杂项工具文件，各自独立  
> 追溯日期：2026-07-11

---

## 1. misc_app.c (177 行)

**功能**：Wi-Fi 能力列表（Chip/Security/Feature）的注册与查询接口。供上层管理面查询设备支持哪些功能。

**关键结构**：
- `struct wifi_feature_support_list_query` — 持有 `chip_cap_list`、`sec_cap_list` 等字段

**关键函数**：

| 函数 | 说明 |
|---|---|
| `wifi_chip_cap_list_register()` | 汇编 chip cap 位图：HT/VHT/HE、DBDC 模式、信道范围、波束成形、MU-MIMO、MBSS 数量、NSS |
| `wifi_sec_list_register()` | 汇编安全能力位图：WEP/WPA1/WPA2/WPA3/OWE/PMF/802.1X |
| `wifi_feature_list_register()` | 占位，当前直接返回 OK |
| `wifi_sup_list_register(ad, cap_type)` | 调度入口，根据 `cap_type` 分发到上面三个注册函数 |
| `show_wifi_cap_list()` | 调试输出，打印 chip cap 和 sec cap |

**调用链**：由 IOCTL 或初始化流程调用 `wifi_sup_list_register()` → 按类型填充本地位图 → `os_move_mem()` 写入 adapter 的 cap 域。

**依赖**：`misc_app.h`、`rt_config.h`、`hc_get_chip_cap()`、`hc_get_chip_ops()` 等 HAL 抽象。

---

## 2. multi_channel.c (0 行)

**状态**：空文件。仅含版权头和模块名注释（无实质内容）。可能是预留占位或未实现的多信道功能模块。

> 注意：与其 header（`multi_channel.h`）配合时需确认是否在其他地方有引用，若引用处有调用则可能存在链接错误。

---

## 3. multi_hif.c (173 行)

**功能**：Multi-HIF（多主机接口）管理。提供 HIF entry 的分配、释放、按 id/gid/rid 查询，以全局链表 `mhif_ctrl` 统一管理。

**核心结构**：
- `struct multi_hif_ctrl` — 全局控制器，含 `cur_id`（递增分配器）、`head`（链表头）、`lock`（自旋锁）
- `struct multi_hif_entry` — 每个 HIF 实例，含 `id`（唯一）、`gid`（组）、`rid`（保留）、`hif_ctrl[]`（柔性数组，用户数据）

**关键函数**：

| 函数 | 说明 |
|---|---|
| `multi_hif_init()` / `multi_hif_exit()` | 全局控制器初始化/销毁，exit 时遍历释放所有 entry |
| `multi_hif_entry_alloc()` / `multi_hif_entry_free()` | 分配 entry（附带 id 获取）、释放 entry |
| `multi_hif_entry_get_by_id()` | 线性查找特定 id 的 entry，返回 hif_ctrl 指针 |
| `multi_hif_entry_get_by_gid()` | 收集所有匹配 gid 的 entry 到调用者提供的链表头 |
| `multi_hif_entry_id_get()` / `gid_get/set()` / `rid_get/set()` | Entry 属性访问器 |

**设计要点**：
- 使用 `container_of` 宏从 `hif_ctrl[]` 地址回溯到 `multi_hif_entry`
- 支持分组（gid）匹配，一个 gid 可对应多个 entry
- 柔性数组设计，用户数据紧跟在 entry 之后，一次性分配
- 所有操作受自旋锁保护

---

## 4. nfc.c (23 行)

**状态**：基本为空文件。只有版权头、模块名注释（标注为 `wsc_v2.c` — 模块名与实际文件名不匹配，可能复制/重命名遗留）、以及 `#include "rt_config.h"`。

> 注意：模块名标注与文件名不一致，需确认是否为占位文件或废弃文件。无任何可调用符号。

---

## 5. scs.c (108 行)

**功能**：Smart Carrier Sense（智能载波侦听），由编译宏 `SMART_CARRIER_SENSE_SUPPORT` 控制。SCS 通过固件协同检测信道干扰，优化信道选择。

**关键函数**：

| 函数 | 说明 |
|---|---|
| `SmartCarrierSense_Gen6()` | Gen6 级别 SCS 触发：获取 band idx，通过 `UNI_SendSCSDataProc()` 将 SCS 数据发送给固件 |
| `check_scs_glo()` | 检查驱动和固件两侧 `SCS_GLO` 结构体大小是否一致，用于诊断版本同步问题 |
| `UniEventSCSGetGloAddrHandler()` | 统一事件处理：收到固件上报的 SCS 全局地址事件后调用 `check_scs_glo()` |
| `ShowSCSinfo_ver2_proc()` | 调试 proc 接口：通过 chip ops 的 `show_scs_info` 回调打印 SCS 信息 |
| `SCS_init()` | 初始化 SCS：通过 `UNI_Set_SCSEnable_Proc` 发送使能命令（默认使能） |

**调用链**：初始化 → `SCS_init()` → `UNI_Set_SCSEnable_Proc("1")`；驱动收到固件事件 → `UniEventSCSGetGloAddrHandler()` → `check_scs_glo()`；定时触发 → `SmartCarrierSense_Gen6()` → `UNI_SendSCSDataProc()`。

**依赖**：`WIFI_UNIFIED_COMMAND` 统一命令框架、固件 SCS 事件上报。

---

## 6. sys_log.c (295 行)

**功能**：系统日志与无线事件上报引擎，由 `SYSTEM_LOG_SUPPORT` 控制。将驱动内部事件通过标准 Wireless Extension `IWEVCUSTOM` 机制上报到用户空间。

**事件字符串表**（三类）：

| 表 | 宏开关 | 内容示例 |
|---|---|---|
| `pWirelessSysEventText[IW_SYS_EVENT_TYPE_NUM]` | 无条件 | 关联/去关联/去认证/超时/CounterMeasures/Key 握手/ICV错误/信道切换/扫描等 28 种 |
| `pWirelessSpoofEventText[IW_SPOOF_EVENT_TYPE_NUM]` | `IDS_SUPPORT` | SSID 冲突、伪造的 Assoc/Reassoc/Probe/Beacon/Deauth/Auth 帧检测等 10 种 |
| `pWirelessFloodEventText[IW_FLOOD_EVENT_TYPE_NUM]` | `IDS_SUPPORT` | Auth/Assoc/Probe/Disassoc/Deauth/EAP-Request 泛洪检测等 7 种 |
| `pWirelessWscEventText[IW_WSC_EVENT_TYPE_NUM]` | `WSC_INCLUDED` | WPS PBC 重叠/PIN/Success/Fail/M1-M8 收发/超时等 32 种 |

**核心函数**：

| 函数 | 说明 |
|---|---|
| `RtmpDrvSendWirelessEvent(pAdSrc, Event_flag, pAddr, wdev_idx, Rssi)` | 主入口。解析 Event_flag 高低字节（type + event），查对应表构造日志字符串，通过 `RtmpOSWrielessEventSend()` 发送 `RT_WLAN_EVENT_CUSTOM` 事件 |

**日志格式**：
- 有 MAC 地址时：`"STA(xx:xx:xx:xx:xx:xx) <事件描述>"`
- AP/GO BSS 时：`"BSS(raN) <事件描述>"`
- 信道变化时附加信道号：`"channel switch to NNN"`

**错误处理**：逐级检查 `snprintf` 返回值（`os_snprintf_error`），失败则立即释放内存并返回。

---

## 7. tmr.c (271 行)

**功能**：Timing Measurement（计时测量 / FTM Fine Timing Measurement），由 `MT_MAC` 编译控制，`FTM_SUPPORT` 开启 FTM 特有功能。用于 802.11mc/v RTT 定位的时间戳解析和 TOA/TOD 校准。

**数据结构**：
- `TMR_FRM_STRUC` — 固件上报的 TMR 帧原始结构，包含 TmrD0-D6、ToD0/ToA0、Ta16 等字段
- `TMR_CTRL_STRUCT` — 驱动侧控制结构，含 `TmrEnable`、`TmrThroughold`、`TmrIter`、`TmrCalResult`

**关键函数**：

| 函数 | 说明 |
|---|---|
| `tmr_raw_dump()` | 逐 16 字节打印 TMR RAW 数据（QA 工具前缀兼容） |
| `FillTodToa()` | 将高低32位拼合为 64 位 ToD/ToA 时间戳 |
| `TmrReportParser()` | **核心解析函数**。区分 Initiator（Tx）和 Responder（Rx）：计算 delta = |ToD - ToA|；输出各字段（ByteCnt/NC/TMF/Vld）、TA MAC、校准结果、delta 值 |
| `TmrCtrlInit()` / `TmrCtrlExit()` | 分配/释放 `TMR_CTRL_STRUCT`，调用 `AsicSetTmrCR()` 设置硬件 |
| `TmrCtrl()` | 统一控制入口（TMR_INITIATOR / TMR_RESPONDER / TMR_DISABLE） |
| `TmrUpdateParameter()` | 更新 threshold 和 iteration 参数 |

**设计要点**：
- 区分 Initiator（主动发出测距帧）和 Responder（回复测距帧），两者处理路径不同
- 使用静态变量 `lastest_TOA` 和 `lastest_sn` 实现简单的重复检测
- 支持 `TmrThroughold`（阈值）和 `TmrIter`（迭代次数）参数可调
- 通过 `AsicSetTmrCR()` 操作硬件寄存器

---

## 8. token.c (734 行)

**功能**：Token（数据包令牌）管理，Wi-Fi 数据路径的关键基础设施。为 TX/RX DMA 提供固定大小的令牌池，确保硬件和软件之间的数据包描述符同步。

**核心结构**：

| 结构 | 说明 |
|---|---|
| `PKT_TOKEN_CB` | Token 回调控制块，包含 TX 队列数组、RX 队列、pAd、调试标志 |
| `token_tx_pkt_queue` | TX 令牌队列：环形自由 ID 池（`free_id[]`）、令牌条目池（`pkt_token[]`）、入/出队锁、高低水位、统计 |
| `token_tx_pkt_entry` | 单个 TX 令牌条目：`pkt_buf` / `wcid` / `Type` / `pkt_phy_addr` / `pkt_len` |
| `token_rx_pkt_queue` | RX 令牌队列：`pkt_token[]` + `cur_free_idx` |
| `token_rx_pkt_entry` | 单个 RX 令牌条目：`pkt_buf` + `dma_buf`（AllocSize/Va/Pa） |

**TX 令牌管理**：

| 函数 | 说明 |
|---|---|
| `token_tx_init()` / `token_tx_deinit()` | 根据 `multi_token_ques` 判断是否创建双队列（DBDC 场景），否则单队列 |
| `token_tx_queue_init()` | 单队列初始化：分配 `free_id[]` 和 `pkt_token[]`，初始化环形索引，设置水位 |
| `token_tx_two_queues_init()` | 双队列初始化：band0 和 band1 各一个队列，token 范围按 `band0_token_cnt` 分割 |
| `token_tx_enq()` | 入队：从 `free_id[]` 头部取一个 token ID，填入 `pkt_buf/wcid/Type/phy_addr`，更新 `tr_entry->token_cnt` |
| `token_tx_deq()` | 出队：根据 token ID 找到对应 entry，取回 `pkt_buf`，unmap DMA，归还 ID 到 `free_id[]` 尾部 |
| `token_tx_queue_destroy()` | 销毁队列：释放所有残留 pkt、free_id、pkt_token、锁 |
| `token_tx_setting()` | 设置接口：调整水位/边界/调试标志 |
| *getter/setter 系列* | `token_tx_get_queue_by_band()` / `by_token_id()`、`token_tx_get/set_state()`、`token_tx_get_free_cnt()`、`token_tx_set/get_lwmark/hwmark()`、`token_tx_record_free_notify()` |

**RX 令牌管理**：

| 函数 | 说明 |
|---|---|
| `token_rx_init()` / `token_rx_deinit()` | 分配/释放 `pkt_token[]`，deinit 时 unmap DMA + 释放 frag buf |
| `token_rx_dmad_init()` | 初始化一个 RX DMA 令牌条目（pkt / size / va / pa），递增 `cur_free_idx` |
| `token_rx_dmad_lookup()` / `lookup_pa()` | 按 token_id 或物理地址查找 RX 令牌条目 |
| `token_rx_dmad_update()` | 更新已有 RX 令牌条目的 DMA 信息 |

**顶层管理**：

| 函数 | 说明 |
|---|---|
| `token_init()` | 分配 `PKT_TOKEN_CB` → `token_tx_init()` → `token_rx_init()` |
| `token_deinit()` | `token_tx_deinit()` → `token_rx_deinit()` → 释放 cb |

**设计要点**：
- 环形自由 ID 池（`id_head`/`id_tail`），入队从头部取、出队归还到尾部，避免碎片
- DBDC 双队列时，band0 和 band1 的 token ID 范围由 `band0_token_cnt` 分隔
- 水位机制（`low_water_mark` / `high_water_mark`）配合 `TX_TOKEN_LOW` 状态位，用于流控
- `token_tx_deq()` 遇到空 entry 时会触发 `MtCmdFwLog2Host()` dump 固件日志辅助排障
- RX 侧通过 `token_rx_dmad_*` 系列管理 DMA 缓冲环，`cur_free_idx` 单调递增

---

## 9. txs.c (421 行)

**功能**：TxS（传输状态 / Transmission Status）回调管理框架。为每个发送的数据包分配 PID，注册回调，等待固件返回传输结果（成功/失败），超时则模拟失败回调。

**数据结构**：

| 结构 | 说明 |
|---|---|
| `TXS_CB_LIST` | 每个 `physical_device` 一个，含锁、链表头、Entry 计数、PID 占用位图、最后分配索引 |
| `TXS_CB_LIST_ENTRY` | 链表节点：`pid` / `Callback` / `pAd` / `enq_timestamp` |
| `txs_callback_info_t` | 回调信息：`callback_func` / `callback_arg` / `timeout_cnt` / `txs_info` |

**状态机**（`TxsStateMachine`）：

- 状态：`TXS_FSM_IDLE` → 等待 `TXS_FSM_WAIT_TXS_RES`
- 消息：`TXS_FSM_WAIT_TXS_RES`
- 动作：`mlme_wait_txs_action()` — 调用 `Callback->callback_func()`

**关键函数**：

| 函数 | 说明 |
|---|---|
| `TxsStateMachineInit()` | 初始化 TxS 状态机 |
| `TxsCbListInit()` / `TxsCbListDestroy()` | 初始化/销毁 `TXS_CB_LIST` |
| `AcquirePid()` / `ReleasePid()` | PID 分配/释放（双轮扫描位图，`LastAssignedIdx` 加速） |
| `TxsInitCallbackInfo()` / `TxsFreeCallbackInfo()` | 分配/释放回调信息结构体（含 `callback_arg`） |
| `TxsInsertCbEntry()` | 插入回调条目：获取 PID → 分配链表节点 → 加入 `EntryHead` → 记录入队时间戳 |
| `TxsRemoveCbEntry()` | 按 PID 删除回调条目 |
| `TxsRetrieveCbEntry()` | 按 PID 检索回调条目：取回调信息 → 释放 PID → 删除节点 → 校验时延 |
| `TxsReceiveHandler()` | **固件上报入口**：`TxsRetrieveCbEntry()` → 分配 `txs_info` → `MlmeEnqueue()` 投递到状态机 |
| `mlme_wait_txs_action()` | 状态机动作：执行 `callback_func(callback_arg, txs_info)` → 释放内存 |
| `WaitTxsTOPeriodicHandler()` | **超时处理**：遍历所有 entry，递减 `timeout_cnt`，归零时构造 `TXS_STS_TO` 结果投递到状态机 |

**设计要点**：
- PID 范围：`MAX_TXS_CB_NUM`（由 `TXS_CB_IDX_TO_PID`/`PID_TO_TXS_CB_IDX` 宏映射）
- 入队时间戳用于校验固件返回时序，避免旧 PID 被误匹配
- `timeout_cnt` 实现多 tick 超时倒计时，超时后置 `txs_sts = TXS_STS_TO`
- `TxsInsertCbEntry()` 需检查 `IS_TXS_CB_LIST_FULL()`，防止溢出

---

## 10. client_wds.c (228 行)

**功能**：Client WDS（无线分布式系统客户端代理），由 `CLIENT_WDS` 编译开关控制。管理一个 MAC 地址 → AID（关联 ID）的代理表，用于 WDS 桥接下行帧的转发决策。

**数据结构**：

| 结构 | 说明 |
|---|---|
| `CLIWDS_PROXY_ENTRY` | 代理条目：`Addr`（MAC）/ `Aid` / `LastRefTime` / `pNext`（链表指针） |
| 空闲池 | `pAd->ApCfg.pCliWdsEntryPool` 预分配 `CLIWDS_POOL_SIZE` 个条目 |
| 哈希表 | `pAd->ApCfg.CliWdsProxyTb[CLIWDS_HASH_TAB_SIZE]`，哈希键 = MAC 地址最后一字节的低位 |

**关键函数**：

| 函数 | 说明 |
|---|---|
| `CliWds_ProxyTabInit()` | 初始化：分配空闲池 → 全部加入 `CliWdsEntryFreeList` → 初始化哈希表所有 bucket |
| `CliWds_ProxyTabDestory()` | 销毁：遍历每个 bucket 释放所有 entry、释放空闲池、销毁锁 |
| `CliWdsEntyAlloc()` / `CliWdsEntyFree()` | 从空闲池取/还条目（自旋锁保护） |
| `CliWdsEnryFreeAid()` | 按 AID 释放所有匹配条目 |
| `CliWds_ProxyLookupWithAid()` | 带 AID 校验的查找：哈希定位 → 线性遍历 → 校验 MAC + AID → 返回 `entry_addr_get()`；若 AID 不匹配则清理 |
| `CliWds_ProxyLookup()` | 仅按 MAC 查找（不校验 AID），刷新 `LastRefTime` |
| `CliWds_ProxyTabUpdate()` | 更新/插入条目：先查是否已存在（`CliWds_ProxyLookupWithAid`），不存在则从空闲池分配并插入哈希表 |
| `CliWds_ProxyTabMaintain()` | 老化维护：遍历所有 bucket，清除 `LastRefTime` 超时条目（阈值 `CLI_WDS_ENTRY_AGEOUT`） |

**设计要点**：
- 哈希表 + 空闲池（静态预分配）避免运行时频繁分配/释放
- `CliWds_ProxyLookupWithAid()` 同时校验 MAC 和 AID，用于确保信息一致性；`CliWds_ProxyLookup()` 只校验 MAC，用于快速转发查询
- 老化时间计算：`LastRefTime + CLI_WDS_ENTRY_AGEOUT * OS_HZ / 1000`
- 模块受 `CLIENT_WDS` 编译开关控制，不启用时完全不编译

---

## 汇总

| # | 文件 | 行数 | 编译开关 | 核心职责 |
|---|---|---|---|---|
| 1 | misc_app.c | 177 | — | Wi-Fi 能力列表注册/查询 |
| 2 | multi_channel.c | 0 | — | **空文件** |
| 3 | multi_hif.c | 173 | — | 多 HIF 实例管理（alloc/free/lookup） |
| 4 | nfc.c | 23 | — | **空文件**（模块名标注为 wsc_v2.c） |
| 5 | scs.c | 108 | `SMART_CARRIER_SENSE_SUPPORT` | 智能载波侦听（SCS） |
| 6 | sys_log.c | 295 | `SYSTEM_LOG_SUPPORT` | 无线事件日志上报 |
| 7 | tmr.c | 271 | `MT_MAC` + `FTM_SUPPORT` | 计时测量（FTM RTT） |
| 8 | token.c | 734 | — | TX/RX 数据包令牌池管理 |
| 9 | txs.c | 421 | — | 传输状态（TxS）回调框架 |
| 10 | client_wds.c | 228 | `CLIENT_WDS` | WDS 代理表（MAC→AID 转发映射） |
