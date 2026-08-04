# 全链追溯报告: qos.c + fp_qm.c

- **追溯时间**: 2026-07-11
- **文件路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/`
- **qos.c**: 1796 行 (全线读完)
- **fp_qm.c**: 1463 行 (全线读完)

---

## 目录

1. [条件编译宏总览](#1-条件编译宏总览)
2. [qos.c 结构解析(逐段)](#2-qosc-结构解析逐段)
   - 2.1 头文件与全局数据 (L1-106)
   - 2.2 QoS Map IE 配置 (L108-216)
   - 2.3 QOS_R2 proc 接口 (L218-372)
   - 2.4 Show_QoS_MapIE_Proc (L374-515)
   - 2.5 QoS Action Frame 收发 (L517-639)
   - 2.6 MSCS 描述符解析 (L641-700)
   - 2.7 Robust AV Stream 处理 (L701-872)
   - 2.8 MSCS Proprietary(DABS) (L874-1102)
   - 2.9 DABS proc & MSCS response (L1104-1268)
   - 2.10 QoS_mtk_prop_mscs_ies_parse (L1270-1442)
   - 2.11 QOS_R3 QoS Char IE (L1446-1501)
   - 2.12 EPCS 支持 (L1503-1662)
   - 2.13 测试帧 & Trigger (L1664-1796)
3. [fp_qm.c 结构解析(逐段)](#3-fpqmc-结构解析逐段)
   - 3.1 流控与入队/出队 (L1-170)
   - 3.2 DSCP 优先级映射 (L173-238)
   - 3.3 聚合超时 & 队列延迟 (L240-317)
   - 3.4 Post-Que 合并与 Peek (L318-416)
   - 3.5 TX Dequeue 主路径 (L418-679)
   - 3.6 TX Delay 支持 (L681-712)
   - 3.7 数据包入队 (L714-854)
   - 3.8 QM 初始化/退出 (L856-1116)
   - 3.9 调度与清理 (L1118-1385)
   - 3.10 诊断接口 (L1387-1442)
   - 3.11 fp_qm_ops 注册表 (L1445-1463)
4. [调用链全图](#4-调用链全图)
5. [有源码分析](#5-有源码分析)
6. [汇总表](#6-汇总表)

---

## 1. 条件编译宏总览

### qos.c 条件编译

| 宏 | 行范围 | 功能 |
|---|---|---|
| `EPCS_SUPPORT` | L42-44, L67-69, L526-572, L1503-1662, L1725-1733, L1781-1785 | EPCS(紧急优先级)帧处理 |
| `QOS_R1` | L46-L1796 (整个文件) | 顶层开关，整个文件被此宏包裹 |
| `QOS_R2` | L71-82, L218-372, L734-764, L806-821, L1684-1724, L1748-1756 | SCS/DSCP Policy 支持 |
| `DSCP_PRI_SUPPORT` | L83-106, L113-115, L160-182, L366-368, L466-510 | DSCP→UP 映射表 |
| `MAP_R5` | L101-104, L345-371, L1717-1723, L1771-1775 | MAP R5 扩展 reset/query |
| `DABS_QOS` | L203-205, L208-210, L1279-1283, L1327-1334, L1344-1435 | DABS QoS 参数表操作 |
| `DOT11_EHT_BE` | L523-525, L543-551, L793-803, L912-939, L1056-1059 | EHT/BE MLD 链路同步 |
| `MSCS_PROPRIETARY` | L774-778, L782-791, L844-854, L874-909, L944-956, L979-1073, L1078-1102, L1741-1743, L1757-1770 | MTK 私有 MSCS/DABS 扩展 |
| `WIFI_UNIFIED_COMMAND` | L949-953, L982-986 | 事件结构类型选择 |
| `QOS_R3` | L1446-1501, L1704-1716, L1776-1780 | QoS Characteristics IE |

### fp_qm.c 条件编译

| 宏 | 行范围 | 功能 |
|---|---|---|
| `IGMP_SNOOPING_OFFLOAD` | L112-126, L333-339, L378-392, L438-440, L455-457, L471-473, L506-515, L586-590, L613-616, L765-785, L969-974, L1065-1089, L1129-1132, L1155-1158, L1252-1258, L1369-1375, L1419-1424 | IGMP 嗅探 BMC 队列 |
| `HIGH_PRIO_QUEUE_SUPPORT` | L128-142, L341-347, L394-408, L441-443, L458-460, L468-470, L479-494, L581-585, L609-612, L786-804, L876-878, L975-980, L1090-1114, L1133-1136, L1159-1162, L1259-1265, L1376-1382, L1404-1406, L1425-1430 | 高优先级数据队列 |
| `DSCP_PRI_SUPPORT` | L173-238 | DSCP 优先级映射函数 |
| `HWIFI_SUPPORT` | L418-679 | HWIFI 模式 TX 出队主路径 |
| `CONFIG_TX_DELAY` | L681-712, L990-1001, L1459-1462 | 发送延迟/聚合控制 |
| `DABS_QOS` | L776-779, L796-799, L820-823 | DABS QoS 快速路径 |
| `IXIA_C50_MODE` | L835-838 | IXIA C50 测试模式计数 |
| `EXPERIMENTAL_FEATURES` | L867-873 | 实验性大队列参数 |
| `WHNAT_SUPPORT` | L942-951 | WHNAT 多 token 队列 |
| `SW_CONNECT_SUPPORT` | L636-644 | 软件连接统计 |

---

## 2. qos.c 结构解析(逐段)

### 2.1 头文件与全局数据 (L1-106)

```
#include "rt_config.h"           // 全局配置头(含 RTMP_ADAPTER、wifi_dev 等核心结构)
#include "hw_ctrl.h"             // 硬件控制抽象层
#ifdef EPCS_SUPPORT
#include "epcs_cmm.h"            // EPCS 公共头
#endif
```

- **L59-66**: `dft_mscs_desc_ie[]` — 默认 MSCS 描述符 IE 模板
- **L68**: `epcs_entry[EPCS_ENTRY_SIZE]` — EPCS 条目全局数组
- **L72-78**: `wfa_capa_ie[]` — WFA 能力 IE (QOS_R2)
- **L84-93**: `dft_dscp2up_tbl[64]` — 默认 DSCP→UP 映射表 (DSCP_PRI_SUPPORT)
- **L95-105**: `QoS_Init_DSCP2UP_Mapping()` — 初始化 DSCP 映射到所有 BSS/Multi-STA

### 2.2 QoS Map IE 配置 (L108-216)

**`QoS_MapIE_Config()`** (L108-183):
- 解析 QoS Map IE → `DscpException[]` + `DscpRange[]`
- `#ifdef DSCP_PRI_SUPPORT`: 合并到 `dscp_pri_map[]`，调 `MtCmdSetDscpPri()` 写入 CR4

**`Set_QoSEnable_Proc()`** (L190-216):
- 开关 QoS 功能
- `#ifdef DABS_QOS`: 调 `SendQoSCmd(QOS_CMD_PARAM_RESET/QOS_CMD_ENABLE_DLY_POLICY, ...)`

### 2.3 QOS_R2 proc 接口 (L218-372)

**`Set_DSCPPolicyEnable_Proc()`** (L219-261)
**`Set_QoSMapCapa_Proc()`** (L263-305)
**`Set_QoSMgmtCapa_Proc()`** (L307-344)
**`Reset_Dscp2Up_TBL_Proc()`** (L346-371, MAP_R5)

### 2.4 Show_QoS_MapIE_Proc (L374-515)

- 读 `DscpException` / `DscpRange` 格式化输出
- `#ifdef DSCP_PRI_SUPPORT`: 额外输出 `dscp_pri_map` 表

### 2.5 QoS Action Frame 收发 (L517-639)

**`QoS_send_action_frame()`** (L517-592):
- 分配 MLME 内存 → `MgtMacHeaderInitExt` → `MakeOutgoingFrame` → `MiniportMMRequest`
- `#ifdef DOT11_EHT_BE`: MacTableLookupForTx, 替换 DA 为 Link Address
- `#ifdef EPCS_SUPPORT`: 重写 MLD 地址和 Link ID

**`receive_qos_action_frame()`** (L594-639):
- 构造 `wapp_event` → `wapp_send_wapp_qry_rsp()` → 回 WAPP 守护进程

**`indicate_mscs_classifier_parameter()`** (L641-667):
- 与 `receive_qos_action_frame` 同模式

### 2.6 MSCS 描述符解析 (L669-700)

**`QoS_parse_mscs_descriptor_ies()`** (L669-700):
- 解析 MSCS Descriptor IE → `classifier_parameter`
- 支持 Add/Change/Remove 类型

### 2.7 Robust AV Stream 处理 (L701-872)

**`Peer_Robust_AV_Stream_Action()`**:
- `ACT_SCS_REQ/RSP` (QOS_R2): → `receive_qos_action_frame()`
- `ACT_MSCS_REQ`: 解析 MSCS Desc → 若含 TSPEC 走 `#ifdef MSCS_PROPRIETARY` 分支 (`QoS_mtk_prop_mscs_ies_parse`) → 否则转发 WAPP
- `ACT_MSCS_RSP`: 仅 STA 模式时转发 WAPP

### 2.8 MSCS Proprietary (DABS) (L874-1102)

**`Peer_DABS_Cfg_Timeout()`** (L875-908):
- DABS 配置超时重试 → `Send_DABS_Announce()`
- `dabs_trans_id` ≤ `DABS_RETRY_LIMIT`

**`Sync_Dabs_Cfg_To_All_Mld_Link()`** (L913-939, DOT11_EHT_BE):
- 将 DABS 配置同步到 MLD 所有链路

**`Peer_Vendor_Spec_Action()`** (L941-1076):
- WFA OUI: DSCP Policy Req/Rsp/Qry → `receive_qos_action_frame`
- MTK OUI (MSCS_PROPRIETARY): DABS Req/Cfm → 调 `FastPathCheckMIC()` → `Send_DABS_Rsp()`

**`RTMPDABSretry()`** (L1079-1102):
- 定时器回调 → `MlmeEnqueue(ACTION_STATE_MACHINE, MT2_MLME_DABS_CFG_TIMEOUT)`

### 2.9 DABS proc & MSCS Response (L1104-1268)

**`Set_DABSkeybitmap_Proc()`** (L1104-1128)
**`Set_Dabs_Drop_Thre_Proc()`** (L1130-1153)
**`indicate_vendor_spec_tclas_elment()`** (L1155-1179)
**`QoS_send_mscs_rsp()`** (L1181-1268):
- 构造 MSCS Response Action Frame → `MiniportMMRequest()`
- 可选附加 Proprietary TCLAS IE (classifier_para)

### 2.10 QoS_mtk_prop_mscs_ies_parse (L1270-1442)

- 解析 MSCS Desc + TCLAS + TSPEC + Classifier Type 4 (IPv4)
- `#ifdef DABS_QOS`: 5-tuple 匹配 → `search_free_qos_param_tbl_idx` / `update_qos_param` / `delete_qos_param` / `ioctl_search_qos_param_tbl_idx_by_5_tuple`

### 2.11 QOS_R3 (L1446-1501)

**`QoS_set_qos_characteristics_ie()`**:
- → `HW_UPDATE_QOS_CHARA_IE()` (调 firmware)

### 2.12 EPCS 支持 (L1503-1662)

- `alloc_epcs_entry()` / `fill_epcs_entry()` / `clean_epcs_entry()`
- `epcs_sta_state_sync()` → `uni_cmd_epcs_ctrl(EPCS_ENABLE_STA)`
- `Query_Epcs_Entry_Proc()`

### 2.13 测试帧 & Trigger (L1664-1796)

- 预定义测试帧: MSCS_ACT_FRM, SCS_ACT_FRM1/2/3 (QOS_R2/R3), DSCP_POLICY_QUERY (MAP_R5), EPCS_REQUEST
- `QoS_TriggerFrame_RDUT_Test()`: 根据 cmd → `receive_qos_action_frame()` / `indicate_vendor_spec_tclas_elment()`

---

## 3. fp_qm.c 结构解析(逐段)

### 3.1 流控与入队/出队 (L1-170)

**`fp_tx_flow_ctl_init()`** (L19-46):
- 初始化 `TxFlowBlockState` → 唤醒所有被阻塞的队列

**`fp_tx_flow_block()`** (L48-81):
- Block: stop netdev queue + 加入阻塞链表
- Unblock: 唤醒阻塞链表上所有 wdev

**`fp_get_queue_state()` / `fp_set_queue_state()`** (L83-96)
**`fp_get_tx_data_element()`** (L98-110):
- 从 `FP_POST_SWQ` 出队
- `#ifdef IGMP_SNOOPING_OFFLOAD`: `fp_get_tx_bmc_data_element()` (L112-126)
- `#ifdef HIGH_PRIO_QUEUE_SUPPORT`: `fp_get_tx_highpri_data_element()` (L128-142)
- `fp_get_tx_mgmt_element()` (L144-156)

**`fp_queue_deep_counting()`** (L158-170):
- 队列深度统计

### 3.2 DSCP 优先级映射 (L173-238)

**`get_dscp_mapped_priority()`**:
- 从 IP/TCP/UDP 头解析 DSCP → 查 `dscp_pri_map[]` → 返回 `pri` (0-7)

### 3.3 聚合超时 & 队列延迟 (L240-317)

**`fp_que_agg_timeout()`** (L242-256): Timer 回调 → `tm_ops->schedule_task(TX_DEQ_TASK)`
**`fp_ge_tx_deq_delay()`** (L258-296): 判断是否需要延迟出队(用于批量聚合)

### 3.4 Post-Que 合并与 Peek (L318-416)

**`fp_merge_post_que()`** (L298-317): 将 swq 合并到 post_swq
**`fp_init_post_que()`** (L319-348): 初始化 post_que(合并 mgmt/data/bmc/highpri)
**Peek 函数**: `fp_first_tx_mgmt()`, `fp_first_tx_data()`, `fp_first_tx_bmc_data()`, `fp_first_tx_highpri_data()`

### 3.5 TX Dequeue 主路径 (L418-679)

**`fp_hwifi_tx_pkt_deq_func()`** (`#ifdef HWIFI_SUPPORT`, L419-678):
1. `fp_init_post_que()` — 合并 swq → post_swq
2. `fp_queue_deep_counting()` — 统计
3. 主循环: `tx_process_cnt < max_tx_process_cnt`
   - 优先级: mgmt > highpri > bmc > legacy data
   - `wdev_search_by_pkt()` → `tr_entry_get()` → `mac_dev->ops->tx_check_resource()`
   - 资源不足时设定对应 resource flag = false 继续下一轮
4. 最终提交: `wdev_ops->tx_pkt_handle()` → `mac_dev->ops->tx_kick()`

### 3.6 TX Delay 支持 (L681-712)

**`fp_get_qm_delay_ctl()` / `fp_tx_delay_init()`** (`#ifdef CONFIG_TX_DELAY`)

### 3.7 数据包入队 (L714-854)

**`fp_enq_mgmtq_pkt()`** (L714-746):
- 检查 wdev 状态 → mgmt queue 上限 → `InsertTailQueue` → `tm_ops->schedule_task(TX_DEQ_TASK)`

**`fp_enq_dataq_pkt()`** (L748-854):
- 三种路径:
  - BMC (`#ifdef IGMP_SNOOPING_OFFLOAD`): `FP_BMC_SWQ`
  - HighPri (`#ifdef HIGH_PRIO_QUEUE_SUPPORT`): `FP_HIGHPRI_SWQ`
  - 普通: `FP_SWQ` + flow_block 判断
- `tm_ops->schedule_task_async_on()` / `tm_ops->schedule_task()`

### 3.8 QM 初始化/退出 (L856-1116)

**`fp_qm_init_physical_dev()`** (L856-922):
- `max_data_que_num = 4096 (8192 EXPERIMENTAL)`
- `max_tx_process_cnt = 8192 (512 EXPERIMENTAL)`
- 注册 ops: `enq_dataq_pkt= fp_enq_dataq_pkt`, `deq_tx_pkt= fp_hwifi_tx_pkt_deq_func`
- 分配 flow control 结构

**`fp_qm_exit_physical_dev()`** (L924-935)
**`fp_qm_init_perband()`** (L937-984):
- 初始化 per-band 队列 + spinlock
- `#ifdef WHNAT_SUPPORT`: 多 token 队列时缩小队列参数

**`fp_qm_exit_perband()`** (L986-1116):
- 清空所有队列并释放 packet

### 3.9 调度与清理 (L1118-1385)

**`fp_schedule_tx_que()`** (L1118-1142): 有数据时 → `tm_ops->schedule_task(TX_DEQ_TASK)`
**`fp_schedule_tx_que_on()`** (L1144-1168): 指定 CPU 调度
**`fp_qm_leave_queue_pkt()`** (L1170-1236): 按 wdev 过滤清理队列
**`fp_bss_clean_queue()`** (L1238-1268): BSS 离开时清理所有队列
**`fp_qm_sta_leave_queue_pkt()`** (L1270-1336): 按 wcid 过滤清理
**`fp_sta_clean_queue()`** (L1338-1385): STA 离开时清理

### 3.10 诊断接口 (L1387-1442)

**`fp_dump_all_sw_queue()`**: 打印所有队列状态

### 3.11 fp_qm_ops 注册表 (L1445-1463)

```c
struct qm_ops fp_qm_ops = {
    .init_physical_dev = fp_qm_init_physical_dev,
    .exit_physical_dev = fp_qm_exit_physical_dev,
    .init_perband     = fp_qm_init_perband,
    .exit_perband     = fp_qm_exit_perband,
    .enq_mgmtq_pkt    = fp_enq_mgmtq_pkt,
    .deq_tx_pkt       = fp_hwifi_tx_pkt_deq_func,
    .enq_delayq_pkt   = ge_enq_delayq_pkt,
    .deq_delayq_pkt   = ge_deq_delayq_pkt,
    .dump_all_sw_queue = fp_dump_all_sw_queue,
    .schedule_tx_que   = fp_schedule_tx_que,
    .schedule_tx_que_on = fp_schedule_tx_que_on,
    .bss_clean_queue   = fp_bss_clean_queue,
    .sta_clean_queue   = fp_sta_clean_queue,
#ifdef CONFIG_TX_DELAY
    .tx_delay_init     = fp_tx_delay_init,
    .get_qm_delay_ctl  = fp_get_qm_delay_ctl,
#endif
};
```

---

## 4. 调用链全图

### 4.1 TX 数据路径 (fp_qm.c)

```
[外部:netif_rx/netdev 等]
    ↓
fp_enq_dataq_pkt()              ← qm_ops->enq_dataq_pkt
    ├── wlan_operate_get_state() → WLAN_OPER_STATE_VALID 检查
    ├── hc_get_hw_band_idx()     → pAd->band_idx [闭源: RTMP_ADDER 域]
    ├── [IGMP] InsertTailQueue(FP_BMC_SWQ)
    ├── [HIGH_PRIO] InsertTailQueue(FP_HIGHPRI_SWQ)
    ├── InsertTailQueue(FP_SWQ) [默认]
    ├── fp_tx_flow_block()       ← 队列满时阻塞
    │   └── RTMP_OS_NETDEV_STOP_QUEUE() / WAKE_QUEUE()
    ├── dabs_active_qos_by_ipaddr() [DABS_QOS]
    └── tm_ops->schedule_task(TX_DEQ_TASK) [有源码接口]
        或 tm_ops->schedule_task_async_on()
             ↓
fp_hwifi_tx_pkt_deq_func()      ← qm_ops->deq_tx_pkt
    ├── fp_init_post_que()       → fp_merge_post_que() x4
    ├── fp_queue_deep_counting()
    └── 主循环 (max_tx_process_cnt)
        ├── Peek: fp_first_tx_mgmt/highpri/bmc/data
        ├── wdev_search_by_pkt()
        ├── tr_entry_get()       → mac_sta [有源码]
        ├── mac_dev->ops->tx_check_resource() [闭源: MAC 层 ops]
        ├── [实际出队] fp_get_tx_*_element()
        ├── tx_pkt_classification()
        ├── wdev_ops->tx_pkt_handle() [闭源: wdev ops]
        └── mac_dev->ops->tx_kick() [闭源: MAC 层 ops]
```

### 4.2 QoS Action Frame 路径 (qos.c)

```
[接收: MLME 队列 → MLME 状态机]
    ↓
Peer_Robust_AV_Stream_Action()
    ├── ACT_SCS_REQ/RSP [QOS_R2]
    │   └── receive_qos_action_frame() → wapp_send_wapp_qry_rsp()
    │
    ├── ACT_MSCS_REQ
    │   ├── [含 TSPEC + MSCS_PROPRIETARY]
    │   │   └── QoS_mtk_prop_mscs_ies_parse()
    │   │       ├── [DABS_QOS] ioctl_search_qos_param_tbl_idx_by_5_tuple()
    │   │       ├── [DABS_QOS] update_qos_param() / delete_qos_param()
    │   │       └── indicate_vendor_spec_tclas_elment() → wapp_send_wapp_qry_rsp()
    │   └── [不含 TSPEC]
    │       └── receive_qos_action_frame() → wapp_send_wapp_qry_rsp()
    │
    └── ACT_MSCS_RSP → receive_qos_action_frame() (仅 STA)

Peer_Vendor_Spec_Action()
    ├── WFA OUI → DSCP Policy → receive_qos_action_frame()
    └── MTK OUI [MSCS_PROPRIETARY]
        └── DABS Req/Cfm
            ├── FastPathCheckMIC() → Firmware [有源码]
            ├── Send_DABS_Rsp()
            └── Sync_Dabs_Cfg_To_All_Mld_Link() [EHT_BE]
```

### 4.3 帧发送路径 (qos.c)

```
QoS_send_action_frame()
    ├── MlmeAllocateMemory()       → OS 分配
    ├── MacTableLookupForTx()      [闭源: mac 表]
    ├── MgtMacHeaderInitExt()      → 802.11 头
    ├── MakeOutgoingFrame()
    └── MiniportMMRequest()        → MLME → FW [有源码]

QoS_send_mscs_rsp()
    ├── ActHeaderInit()
    ├── MakeOutgoingFrame()
    └── MiniportMMRequest()

QoS_set_qos_characteristics_ie() [QOS_R3]
    └── HW_UPDATE_QOS_CHARA_IE()  → Firmware [有源码]

epcs_sta_state_sync() [EPCS]
    └── uni_cmd_epcs_ctrl(EPCS_ENABLE_STA) → Firmware [有源码]
```

### 4.4 初始化/退出路径 (fp_qm.c)

```
[QM 子系统初始化]
    ├── fp_qm_init_physical_dev()
    │   ├── PD_GET_QM_PARM() → 设置队列大小 (4096/8192)
    │   ├── PD_SET_QM_OPS()  → fp_qm_ops
    │   ├── PD_GET_QM_FP_TX_FLOW_CTL() → 分配 flow control
    │   └── DlListInit() → 阻塞链表
    │
    ├── fp_qm_init_perband() [per band]
    │   ├── NdisAllocateSpinLock() x N
    │   ├── InitializeQueueHeader() x N
    │   └── fp_tx_flow_ctl_init()

[QM 子系统退出]
    ├── fp_qm_exit_perband()
    │   └── 清空所有队列 + 释放 packet
    └── fp_qm_exit_physical_dev()
        └── os_free_mem(flow_ctl)
```

---

## 5. 有源码分析

### 5.1 有源码接口清单 (从这两个文件发出的外部调用)

| 函数/宏 | 所在文件 | 目标(闭源推测) |
|---|---|---|
| `PD_GET_QM_*` 系列宏 | fp_qm.c | `physical_device` 结构体 → 闭源 `hw_ctrl` 层 |
| `PD_GET_TM_QM_OPS()` | fp_qm.c | `tm_qm_ops` → TM (Task Manager) 闭源层 |
| `PD_GET_CHIP_CAP_PTR()` | fp_qm.c | Chip Capability → 硬件抽象闭源层 |
| `hc_get_hw_band_idx()` | fp_qm.c | `pAd->band_idx` → RTMP_ADAPTER 结构 |
| `hc_get_chip_cap()` | fp_qm.c | HDEV CTRL → 有源码 |
| `tm_ops->schedule_task()` | fp_qm.c | Task Manager → 内核/闭源调度层 |
| `tm_ops->schedule_task_async_on()` | fp_qm.c | 同上 |
| `mac_dev->ops->tx_check_resource()` | fp_qm.c | MAC 层 ops → 闭源 MAC 驱动 |
| `mac_dev->ops->tx_kick()` | fp_qm.c | 同上 |
| `wdev_ops->tx_pkt_handle()` | fp_qm.c | Wi-Fi dev ops → 闭源 TX 路径 |
| `wdev_search_by_pkt()` | fp_qm.c | 有源码 |
| `tr_entry_get()` | fp_qm.c | 有源码 |
| `tx_pkt_classification()` | fp_qm.c | 有源码 |
| `RtMlmeAllocateMemory()` | qos.c | MLME 内存管理 → 有源码 |
| `MiniportMMRequest()` | qos.c | 发送管理帧 → 内核/FW 接口 |
| `MgtMacHeaderInitExt()` | qos.c | 802.11 帧头构造 → 有源码 |
| `MakeOutgoingFrame()` | qos.c | 帧组装 → 有源码 |
| `wapp_send_wapp_qry_rsp()` | qos.c | WAPP 通信 → 用户态 WAPP 守护进程 |
| `FastPathCheckMIC()` | qos.c | Firmware 快速路径 → [闭源: FW API] |
| `Send_DABS_Announce/Rsp()` | qos.c | DABS 帧发送 → 有源码 |
| `HW_UPDATE_QOS_CHARA_IE()` | qos.c | Firmware QoS 配置 → [闭源: FW CMD] |
| `uni_cmd_epcs_ctrl()` | qos.c | EPCS FW 命令 → [闭源: FW CMD] |
| `MtCmdSetDscpPri()` | qos.c | CR4 写命令 → [闭源: FW CMD] |
| `NdisCopyMemory/NdisZeroMemory/NdisAllocateSpinLock` | 通用 | OS 抽象层 |
| `InsertTailQueue/RemoveHeadQueue` | 通用 | 队列操作(开源, 在 rt_config.h 中) |

### 5.2 开源/有源码分类

```
                        ┌─────────────────────────────────────┐
                        │          开源侧 (SDK 公开代码)         │
                        │  qos.c, fp_qm.c, fp_qm.h, qm.h     │
                        │  数据结构操作, 逻辑判断, 条件编译     │
                        └───────┬────────────────────┬────────┘
                                │                    │
                     ┌──────────▼──────┐    ┌───────▼───────────┐
                     │  OS 抽象层       │    │  内部接口层        │
                     │  (部分开源)      │    │  (部分开源)        │
                     │  NdisXXX         │    │  PD_GET_QM_OPS    │
                     │  InsertTailQueue │    │  fp_qm_ops        │
                     │  OS_SPIN_LOCK    │    │  wdev_ops         │
                     └──────────────────┘    └───────┬───────────┘
                                                      │
                ┌─────────────────────────────────────▼──────────┐
                │              有源码 (以下为闭源/二进制模块)     │
                │                                               │
                │  1. hw_ctrl 层 (physical_device 结构体定义)     │
                │     - phy_dev->qm.* (队列、锁、ops)             │
                │     - phy_dev->mac_dev (MAC 层 ops)             │
                │                                               │
                │  2. TM (Task Manager)                         │
                │     - tm_ops->schedule_task / schedule_task_on │
                │                                               │
                │  3. Firmware 命令接口                          │
                │     - FastPathCheckMIC()                      │
                │     - HW_UPDATE_QOS_CHARA_IE()                │
                │     - uni_cmd_epcs_ctrl()                     │
                │     - MtCmdSetDscpPri()                       │
                │     - Send_DABS_Rsp()                         │
                │                                               │
                │  4. MLME 层 (内核态 802.11 管理)              │
                │     - MgtMacHeaderInitExt()                   │
                │     - MiniportMMRequest()                     │
                │     - MlmeAllocateMemory()                    │
                │     - ActHeaderInit()                         │
                │                                               │
                │  5. MAC 层驱动 (mtk_mac_dev.ops)              │
                │     - tx_check_resource()                     │
                │     - tx_kick()                               │
                │     - tx_pkt_handle() -> wdev_ops             │
                │                                               │
                │  6. WAPP 守护进程 (用户态)                     │
                │     - wapp_send_wapp_qry_rsp()                │
                └───────────────────────────────────────────────┘
```

### 5.3 关键闭源推测

1. **physical_device 结构体**: 位于 `hw_ctrl/physical_device_api.h` 中只暴露了宏，结构体完整定义在闭源库中。包含 qm (队列管理器)、tm (任务管理器)、mac_dev 等字段。

2. **mac_dev->ops**: `struct mtk_mac_dev_ops` 定义在闭源头中，`tx_check_resource` 直接操作硬件 TX descriptor 资源计数。

3. **wdev_ops->tx_pkt_handle**: `struct wifi_dev_ops` 中的 TX 处理函数，进行最终的 skb → TX descriptor 映射。

4. **tm_ops->schedule_task**: Task Manager 将 TX DEQ 任务调度到指定 CPU 的 tasklet/workqueue。

5. **Firmware CMD**: `FastPathCheckMIC()`, `HW_UPDATE_QOS_CHARA_IE()`, `uni_cmd_epcs_ctrl()` 等通过 H2D (Host-to-Device) Mailbox 机制下发到 WMAC firmware。

---

## 6. 汇总表

### 6.1 函数汇总 (qos.c)

| 函数名 | 行号 | 条件编译 | 功能 | 有源码调用 |
|---|---|---|---|---|
| `QoS_Init_DSCP2UP_Mapping` | 95 | DSCP_PRI_SUPPORT | 初始化 DSCP→UP 表 | NdisCopyMemory |
| `QoS_MapIE_Config` | 108 | — | 解析 QoS Map IE → CR4 | MtCmdSetDscpPri |
| `Set_QoSEnable_Proc` | 190 | — | QoS 总开关 | SendQoSCmd (DABS_QOS) |
| `Set_DSCPPolicyEnable_Proc` | 219 | QOS_R2 | DSCP Policy 开关 | — |
| `Set_QoSMapCapa_Proc` | 263 | QOS_R2 | QoS Map Capability | — |
| `Set_QoSMgmtCapa_Proc` | 307 | QOS_R2 | QoS Mgmt Capability | — |
| `Reset_Dscp2Up_TBL_Proc` | 346 | MAP_R5 | 重置 DSCP 映射 | — |
| `Show_QoS_MapIE_Proc` | 374 | — | 显示 QoS Map IE | — |
| `QoS_send_action_frame` | 517 | — | 发送 QoS Action 帧 | MgtMacHeaderInitExt, MakeOutgoingFrame, MiniportMMRequest, MacTableLookupForTx |
| `receive_qos_action_frame` | 594 | — | 接收 Action 帧 → WAPP | wapp_send_wapp_qry_rsp |
| `indicate_mscs_classifier_parameter` | 641 | — | MSCS 分类参数 → WAPP | wapp_send_wapp_qry_rsp |
| `QoS_parse_mscs_descriptor_ies` | 669 | — | 解析 MSCS Descriptor IE | — |
| `Peer_Robust_AV_Stream_Action` | 730 | — | Robust AV Stream 处理 | 多个有源码 |
| `Peer_DABS_Cfg_Timeout` | 875 | MSCS_PROPRIETARY | DABS 配置超时 | Send_DABS_Announce |
| `Sync_Dabs_Cfg_To_All_Mld_Link` | 913 | DOT11_EHT_BE | MLD DABS 同步 | rcu_dereference |
| `Peer_Vendor_Spec_Action` | 941 | MSCS_PROPRIETARY / QOS_R2 | Vendor 厂商特定 Action 帧 | FastPathCheckMIC, Send_DABS_Rsp |
| `RTMPDABSretry` | 1079 | MSCS_PROPRIETARY | DABS 重试定时器 | MlmeEnqueue |
| `Set_DABSkeybitmap_Proc` | 1104 | MSCS_PROPRIETARY | 设置 DABS key bitmap | — |
| `Set_Dabs_Drop_Thre_Proc` | 1133 | MSCS_PROPRIETARY | DABS 丢弃阈值 | — |
| `indicate_vendor_spec_tclas_elment` | 1155 | MSCS_PROPRIETARY | Vendor TCLAS → WAPP | wapp_send_wapp_qry_rsp |
| `QoS_send_mscs_rsp` | 1181 | MSCS_PROPRIETARY | 发送 MSCS Response | ActHeaderInit, MakeOutgoingFrame, MiniportMMRequest |
| `QoS_mtk_prop_mscs_ies_parse` | 1270 | MSCS_PROPRIETARY | MTK 私有 MSCS IE 解析 | update_qos_param, delete_qos_param, indicate_vendor_spec_tclas_elment |
| `QoS_set_qos_characteristics_ie` | 1447 | QOS_R3 | 设置 QoS Char IE → FW | HW_UPDATE_QOS_CHARA_IE |
| `alloc_epcs_entry` | 1504 | EPCS_SUPPORT | 分配 EPCS 条目 | — |
| `fill_epcs_entry` | 1526 | EPCS_SUPPORT | 填充 EPCS 条目 | — |
| `clean_epcs_entry` | 1540 | EPCS_SUPPORT | 清理 EPCS 条目 | — |
| `epcs_sta_state_sync` | 1554 | EPCS_SUPPORT | EPCS 状态同步 → FW | uni_cmd_epcs_ctrl, MacTableLookupForTx |
| `Query_Epcs_Entry_Proc` | 1631 | EPCS_SUPPORT | 查询 EPCS 条目 | uni_cmd_epcs_ctrl |
| `QoS_TriggerFrame_RDUT_Test` | 1735 | QOS_R1 | 触发测试帧 | receive_qos_action_frame, indicate_vendor_spec_tclas_elment |

### 6.2 函数汇总 (fp_qm.c)

| 函数名 | 行号 | 条件编译 | 功能 | 有源码调用 |
|---|---|---|---|---|
| `fp_tx_flow_ctl_init` | 19 | — | 初始化流控 | PD_GET_QM_FP_TX_FLOW_CTL, OS_SPIN_LOCK, DlList |
| `fp_tx_flow_block` | 48 | — | 阻塞/解阻塞队列 | RTMP_OS_NETDEV_STOP/WAKE_QUEUE |
| `fp_get_queue_state` | 83 | — | 获取队列状态 | test_bit |
| `fp_set_queue_state` | 88 | — | 设置队列状态 | set_bit/clear_bit |
| `fp_get_tx_data_element` | 98 | — | 数据出队 | PD_GET_QM_FP_POST_SWQ |
| `fp_get_tx_bmc_data_element` | 113 | IGMP | BMC 出队 | PD_GET_QM_FP_POST_BMC_SWQ |
| `fp_get_tx_highpri_data_element` | 129 | HIGH_PRIO | 高优出队 | PD_GET_QM_FP_POST_HIGHPRI_SWQ |
| `fp_get_tx_mgmt_element` | 144 | — | 管理帧出队 | PD_GET_QM_MGMT_POST_SWQ |
| `fp_queue_deep_counting` | 158 | — | 队列深度统计 | PD_GET_QM_FP_POST_SWQ_LEN |
| `get_dscp_mapped_priority` | 174 | DSCP_PRI | DSCP 映射优先级 | GET_OS_PKT_DATAPTR, get_wdev_by_idx |
| `fp_que_agg_timeout` | 242 | — | 聚合超时回调 | tm_ops->schedule_task |
| `fp_ge_tx_deq_delay` | 258 | — | 判断延迟出队 | PD_GET_QM_MGMT_POST_SWQ_LEN |
| `fp_merge_post_que` | 298 | — | 合并队列 | — |
| `fp_init_post_que` | 319 | — | 初始化 post_que | PD_GET_QM_* 系列 |
| `fp_first_tx_mgmt` | 350 | — | Peek 管理帧 | PD_GET_QM_MGMT_POST_SWQ |
| `fp_first_tx_data` | 364 | — | Peek 数据帧 | PD_GET_QM_FP_POST_SWQ |
| `fp_first_tx_bmc_data` | 379 | IGMP | Peek BMC | PD_GET_QM_FP_POST_BMC_SWQ |
| `fp_first_tx_highpri_data` | 395 | HIGH_PRIO | Peek 高优 | PD_GET_QM_FP_POST_HIGHPRI_SWQ |
| `pad_to_mac_dev` | 410 | — | Adapter→mac_dev | OS_Cookie |
| `fp_hwifi_tx_pkt_deq_func` | 419 | HWIFI | TX 出队主循环 | mac_dev->ops->tx_check_resource, wdev_ops->tx_pkt_handle, mac_dev->ops->tx_kick |
| `fp_get_qm_delay_ctl` | 682 | CONFIG_TX_DELAY | 获取延迟控制 | — |
| `fp_tx_delay_init` | 689 | CONFIG_TX_DELAY | 初始化延迟 | chip_tx_deley_parm_init |
| `fp_enq_mgmtq_pkt` | 714 | — | 管理帧入队 | tm_ops->schedule_task |
| `fp_enq_dataq_pkt` | 748 | — | 数据帧入队 | tm_ops->schedule_task/async_on |
| `fp_qm_init_physical_dev` | 856 | — | 物理设备 QM 初始化 | PD_SET_QM_OPS |
| `fp_qm_exit_physical_dev` | 924 | — | QM 退出 | os_free_mem |
| `fp_qm_init_perband` | 937 | — | Per-band QM 初始化 | NdisAllocateSpinLock |
| `fp_qm_exit_perband` | 986 | — | Per-band QM 退出 | RELEASE_NDIS_PACKET |
| `fp_schedule_tx_que` | 1118 | — | 调度 TX 队列 | tm_ops->schedule_task |
| `fp_schedule_tx_que_on` | 1144 | — | 指定 CPU 调度 | tm_ops->schedule_task_on |
| `fp_qm_leave_queue_pkt` | 1170 | — | BSS 离开清理队列 | RELEASE_NDIS_PACKET |
| `fp_bss_clean_queue` | 1238 | — | BSS 级清理 | fp_qm_leave_queue_pkt |
| `fp_qm_sta_leave_queue_pkt` | 1270 | — | STA 离开清理队列 | RELEASE_NDIS_PACKET |
| `fp_sta_clean_queue` | 1338 | — | STA 级清理 | fp_qm_sta_leave_queue_pkt |
| `fp_dump_all_sw_queue` | 1387 | — | 诊断 dump | PD_GET_QM_* 系列 |

### 6.3 闭源外部模块依赖汇总

| 外部模块 | 调用来源 | 用途 |
|---|---|---|
| **physical_device** (phy_dev) | fp_qm.c: 全篇 | 队列结构、ops、flow control |
| **mac_dev->ops** (mtk_mac_dev_ops) | fp_qm.c: L575, L670 | TX 资源检查 + TX kick |
| **wdev_ops** (wifi_dev_ops) | fp_qm.c: L663-664 | tx_pkt_handle → 最终 TX 提交 |
| **tm_ops** (Task Manager) | fp_qm.c: L246, L732, L740, L773, L793, L816, L842, L845, L1138, L1164 | 调度 DEQ 任务 |
| **MLME** | qos.c: L539, L588-589, L1219, L1264 | 管理帧内存分配/发送 |
| **WAPP** | qos.c: L636, L664, L811, L1177 | 用户态 Wi-Fi APP 守护进程 |
| **Firmware CMD** | qos.c: L1024, L1446-1501, L1566-1629 | DABS/EPCS/QoS Char IE FW 命令 |
| **CR4/HW CMD** | qos.c: L181 | MtCmdSetDscpPri → DSP 写 |

### 6.4 代码量统计

| 文件 | 总行数 | 条件编译占 | 函数数 | 有源码调用点(近似) |
|---|---|---|---|---|
| qos.c | 1796 | ~85 (#if 行) | 25 | ~20 |
| fp_qm.c | 1463 | ~110 (#if 行) | 30+ | ~25 |

---

## 附: 文件读取记录

| 文件 | 段号 | 行范围 | 状态 |
|---|---|---|---|
| qos.c | 1 | L1-100 | 已读 |
| qos.c | 2 | L101-200 | 已读 |
| qos.c | 3 | L201-300 | 已读 |
| qos.c | 4 | L301-400 | 已读 |
| qos.c | 5 | L401-500 | 已读 |
| qos.c | 6 | L501-600 | 已读 |
| qos.c | 7 | L601-700 | 已读 |
| qos.c | 8 | L701-800 | 已读 |
| qos.c | 9 | L801-900 | 已读 |
| qos.c | 10 | L901-1000 | 已读 |
| qos.c | 11 | L1001-1100 | 已读 |
| qos.c | 12 | L1101-1200 | 已读 |
| qos.c | 13 | L1201-1300 | 已读 |
| qos.c | 14 | L1301-1400 | 已读 |
| qos.c | 15 | L1401-1500 | 已读 |
| qos.c | 16 | L1501-1600 | 已读 |
| qos.c | 17 | L1601-1700 | 已读 |
| qos.c | 18 | L1701-1796 | 已读 |
| fp_qm.c | 1 | L1-100 | 已读 |
| fp_qm.c | 2 | L101-200 | 已读 |
| fp_qm.c | 3 | L201-300 | 已读 |
| fp_qm.c | 4 | L301-400 | 已读 |
| fp_qm.c | 5 | L401-500 | 已读 |
| fp_qm.c | 6 | L501-600 | 已读 |
| fp_qm.c | 7 | L601-700 | 已读 |
| fp_qm.c | 8 | L701-800 | 已读 |
| fp_qm.c | 9 | L801-900 | 已读 |
| fp_qm.c | 10 | L901-1000 | 已读 |
| fp_qm.c | 11 | L1001-1100 | 已读 |
| fp_qm.c | 12 | L1101-1200 | 已读 |
| fp_qm.c | 13 | L1201-1300 | 已读 |
| fp_qm.c | 14 | L1301-1400 | 已读 |
| fp_qm.c | 15 | L1401-1463 | 已读 |
