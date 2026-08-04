# DVT 代码追溯：应用层（APPS）、框架（FRAMEWORK）、低功耗（LP）

> 追溯日期：2026-07-11  
> 源文件版本：基于当前工作目录  
> 追溯顺序：`apps_dvt.c` → `framework_dvt.c` → `lp_dvt.c`，每个文件从第 1 行起逐段分析

---

## 目录

1. [apps_dvt.c — 应用层 DVT 测试](#1-apps_dvtc--应用层-dvt-测试)
2. [framework_dvt.c — DVT 框架核心](#2-framework_dvtc--dvt-框架核心)
3. [lp_dvt.c — 低功耗 DVT 测试](#3-lp_dvtc--低功耗-dvt-测试)
4. [跨文件调用关系总结](#4-跨文件调用关系总结)

---

## 1. apps_dvt.c — 应用层 DVT 测试

**文件路径：** `package/mtk/drivers/mt_wifi7/src/mt_wifi/dvt/apps_dvt.c`  
**总行数：** 156 行

### 1.1 文件头与包含（L1–L22）

```c
/*
 * Copyright (c) [2020], MediaTek Inc. All rights reserved.
...
 */
#include "rt_config.h"
#include "framework_dvt.h"

#define DVT_MODNAME "APPS"
#define DVT_APPS_WTBL_DEBUG_ACT_QUERY (QUERY_WTBL - 1)
```

- **许可证头**（L1–L12）：MediaTek 专有许可，标明本文档受版权保护，未经授权不得复制、修改或披露。
- **包含头文件**（L17–L18）：
  - `rt_config.h` — 全局 RT 配置头，提供适配器结构体 `_RTMP_ADAPTER`、WiFi 设备结构体 `wifi_dev`、MAC 地址宏等基本定义。
  - `framework_dvt.h` — DVT 框架头，定义了 `dvt_framework`、`dvt_feature_entry`、`dvt_notify_event`、`dvt_seudo_sta`、`dvt_wmcu_request` 等核心结构体，以及 `dvt_feature_register()`、`dvt_ut_notify_wait()`、`dvt_ut_wmcu_send()` 等框架导出 API。
- **宏定义**（L20–L22）：
  - `DVT_MODNAME "APPS"` — 日志模块标签，用于 `DVT_LOG` 宏输出，标识来源为 APPS 模块。
  - `DVT_APPS_WTBL_DEBUG_ACT_QUERY` — WTBL 调试动作：查询。用于查询 WTBL 中 peer 的电源管理状态（PSM）。

### 1.2 测试函数：`apps_dvt_1_3_basic_test()`（L24–L140）

这是 apps 模块唯一的测试用例，测试 AP 模式下对 STA 的电源管理状态变化的检测能力，以及 STA 模式下主动触发 PM 变化的能力。

**函数签名：**
```c
static INT apps_dvt_1_3_basic_test(struct _RTMP_ADAPTER *ad, struct wifi_dev *wdev, RTMP_STRING *arg)
```

- 第 3 参数 `arg` 决定测试方向：`"ap"` 或 `"sta"`。
- 返回 `DVT_STATUS_OK`（0）或 `DVT_STATUS_FAIL`（1）。

#### 1.2.1 变量声明与初始化（L26–L36）

```c
struct _STA_TR_ENTRY *tr_entry;
union _wtbl_debug_u debug_u;
UCHAR peer_psm_status = 0;
#ifdef CONFIG_STA_SUPPORT
struct os_cookie *os_cookie = (struct os_cookie *)ad->OS_Cookie;
struct _STA_ADMIN_CONFIG *sta_cfg;
#endif
UCHAR wtbl_debug_cmd_id = WTBL_PEER_PS;
UCHAR wtbl_debug_act = DVT_APPS_WTBL_DEBUG_ACT_QUERY;
NDIS_PACKET *rx_packet = NULL;

NdisZeroMemory(&debug_u, sizeof(union _wtbl_debug_u));
```

- `tr_entry` — STA 传输条目，保存与 STA 连接相关的状态。
- `debug_u` — WTBL 调试联合体，用于查询 WTBL 中 peer 信息。
- `peer_psm_status` — 对端电源管理模式（0 = Active，1 = PM）。
- `wtbl_debug_cmd_id = WTBL_PEER_PS` — 指定查询 peer 电源管理状态。
- `wtbl_debug_act = DVT_APPS_WTBL_DEBUG_ACT_QUERY` — 指定操作为查询。
- `rx_packet` — 接收数据包指针，用于接收通知的数据。

#### 1.2.2 AP 模式测试路径（L40–L86）

```c
if (strcmp("ap", arg) == 0) {
    ad->veri_ctrl.verify_mode_on = VERIFY_ON;
```

**Step 1（L43–L46）：等待 STA 连接**

```c
tr_entry = dvt_ut_notify_wait(ad, DVT_NOTIFY_WSYS_CONNECT_EVENT);
ad->veri_ctrl.dump_rx_debug = 1;
DVT_LOG("STA connected addr:"MACSTR"\n", MAC2STR(tr_entry->Addr));
```

- 调用 `dvt_ut_notify_wait()` 阻塞等待 `DVT_NOTIFY_WSYS_CONNECT_EVENT` 信号。
- 该信号由 `framework_dvt.c` 中的 `dvt_notify_wbsys_handler()` 在收到 `WSYS_NOTIFY_CONNT_ACT` 事件时触发（见下文 2.6 节）。
- 连接成功后，使能 RX 调试 dump，打印已连接 STA 的 MAC 地址。

**Step 2（L48–L57）：检查 STA 的 WTBL 内容（电源管理状态）**

```c
mt_wtbltlv_debug(ad, tr_entry->wcid, wtbl_debug_cmd_id, wtbl_debug_act, &debug_u);
peer_psm_status = debug_u.wtbl_peer_ps_t.ucPsm;
if (peer_psm_status == 1) {
    DVT_LOG("STA psm in WTBL is PM mode, out of expectation\n");
    ...
    goto end;
}
```

- 通过 `mt_wtbltlv_debug()` 查询刚连接 STA 的 WTBL 条目，获取 `ucPsm` 字段。
- 预期结果：`ucPsm == 0`（Active 模式）。刚连接的 STA 应处于 Active 状态。
- 如果 PSM 为 1（PM 模式），则测试失败。

**Step 3（L59）：等待 STA 的数据包**

```c
rx_packet = dvt_ut_notify_wait(ad, DVT_NOTIFY_TRAFFIC_RX_DATA_EVENT);
```

- 阻塞等待 `DVT_NOTIFY_TRAFFIC_RX_DATA_EVENT` 信号，表示收到 STA 发来的数据帧。
- 该信号由 `dvt_notify_traffic_handler()` 在收到 `TRAFFIC_NOTIFY_RX_DATA` 时触发（见下文 2.7 节）。
- 测试不直接检查包内容，而是等待包到来后，WTBL 中对应 STA 的 PSM 状态应变为 1（PM = Power Save）。

**Step 4（L61–L69）：再次检查 WTBL 中的 PSM 状态**

```c
mt_wtbltlv_debug(ad, tr_entry->wcid, wtbl_debug_cmd_id, wtbl_debug_act, &debug_u);
peer_psm_status = debug_u.wtbl_peer_ps_t.ucPsm;
if (peer_psm_status == 0) {
    DVT_LOG("Step 4: STA psm in WTBL is Active, out of expectation\n");
    ...
    goto end;
}
```

- 收到 STA 的数据包后，预期 STA 的 PSM 变为 1（PM 模式）。这是因为 STA 发送的数据帧中可能携带 PM 位，触发 WTBL 更新。
- 如果仍为 0（Active），测试失败。

**Step 5（L73）：等待下一个数据包**

```c
rx_packet = dvt_ut_notify_wait(ad, DVT_NOTIFY_TRAFFIC_RX_DATA_EVENT);
```

- 等待第二个数据包到来。

**Step 6（L75–L83）：检查 WTBL PSM 状态恢复为 Active**

```c
mt_wtbltlv_debug(ad, tr_entry->wcid, wtbl_debug_cmd_id, wtbl_debug_act, &debug_u);
peer_psm_status = debug_u.wtbl_peer_ps_t.ucPsm;
if (peer_psm_status == 1) {
    DVT_LOG("Step 6: STA psm in WTBL is PM mode, out of expectation\n");
    ...
    goto end;
}
```

- 预期 PSM 恢复为 0（Active）。WiFi 协议中 STA 发送数据时通常会在数据帧中清除 PM 位。
- 如果仍为 PM 模式，测试失败。

**结束（L86）：**

```c
ad->veri_ctrl.verify_mode_on = VERIFY_OFF;
```

- 关闭验证模式，正常退出（不经过 `end` 标签则为成功）。

#### 1.2.3 STA 模式测试路径（L87–L131）

```c
} else if (strcmp("sta", arg) == 0) {
#ifdef CONFIG_STA_SUPPORT
```

此路径仅在 `CONFIG_STA_SUPPORT` 编译选项启用时才可用，由 STA 驱动侧主动触发电源管理状态变化。

```c
if (os_cookie->ioctl_if < ARRAY_SIZE(ad->StaCfg)) {
    sta_cfg = &ad->StaCfg[os_cookie->ioctl_if];
    if (INFRA_ON(sta_cfg))
        DVT_LOG("STA connected addr:"MACSTR"\n", MAC2STR(sta_cfg->wdev.bssid));
```

- 通过 `ioctl_if` 索引获取对应 `StaCfg`，确认 STA 已连接到 AP。

**步骤（L102–L126）：**

```c
phead_input->veri_pkt_type = FC_TYPE_DATA;
phead_input->veri_pkt_subtype = SUBTYPE_QOS_NULL;
...
prepare_veri_pkt_head(ad, &head_input);
SET_VERI_PKT_CTRL_IDX(pkt_ctrl_map_input, VERI_PM_CTRL_BY_SW);
prepare_veri_pkt_ctrl_en(ad, pkt_ctrl_map_input);
...
assign_ctrl_input.assigned_pm = 1;
prepare_veri_pkt_ctrl_assign(ad, &assign_ctrl_input);
...
send_veri_pkt(ad, NULL);
msleep(2000);
...
assign_ctrl_input.assigned_pm = 0;
prepare_veri_pkt_ctrl_assign(ad, &assign_ctrl_input);
...
send_veri_pkt(ad, NULL);
```

1. 构造一个 QoS Null 数据帧（`FC_TYPE_DATA | SUBTYPE_QOS_NULL`）。
2. 启用 SW 控制的 PM 修改（`VERI_PM_CTRL_BY_SW`）。
3. 设置 `assigned_pm = 1`，发送 QoS Null 帧（PM 位 = 1，表示 STA 进入省电模式）。
4. 等待 2 秒。
5. 设置 `assigned_pm = 0`，发送第二个 QoS Null 帧（PM 位 = 0，表示 STA 退出省电模式）。

### 1.3 特性注册（L142–L156）

```c
static dvt_fun apps_dvt_table[] = {
    apps_dvt_1_3_basic_test
};

static struct dvt_feature_entry apps_dvt = {
    .feature_name = "apps",
    .dvt_cnt = sizeof(apps_dvt_table)/sizeof(dvt_fun),
    .dvt_table = apps_dvt_table,
};

VOID apps_dvt_init(struct dvt_framework *dvt_ctrl)
{
    dvt_feature_register(dvt_ctrl, &apps_dvt);
    DVT_LOG("apps dvt init,ok");
}
```

- `apps_dvt_table[]` — 包含一个测试函数指针（索引 0 → test ID 1）。
- `apps_dvt` — `dvt_feature_entry` 结构体，特性名称为 `"apps"`，含 1 个测试用例。
- `apps_dvt_init()`（L152–L156）—— 由框架初始化时调用（见 `framework_dvt.c:56`），通过 `dvt_feature_register()` 将 `apps_dvt` 注册到框架链表。
- 用户触发方式：`iwpriv ra0 set dvt_feature=apps-1-[arg]`。

---

## 2. framework_dvt.c — DVT 框架核心

**文件路径：** `package/mtk/drivers/mt_wifi7/src/mt_wifi/dvt/framework_dvt.c`  
**总行数：** 800 行

### 2.1 文件头与包含（L1–L24）

```c
#include "rt_config.h"
#include "framework_dvt.h"
#include "mcu/andes_core.h"
#include "mcu/mt_cmd.h"

#define DVT_MODNAME "FRAMEWORK"
```

- `rt_config.h` — RT 平台全局配置。
- `framework_dvt.h` — DVT 框架核心头文件（结构体定义见附录头文件分析）。
- `mcu/andes_core.h` — Andes MCU 核心接口，提供 `AndesAllocCmdMsg()`、`AndesInitCmdMsg()`、`AndesAppendCmdMsg()`、`AndesSendCmdMsg()` 等命令消息 API。
- `mcu/mt_cmd.h` — MTK 命令定义，包含 `CMD_SYSDVT_CTRL_EXT_T`、`EXT_CMD_ID_SYSDVT_TEST`、`EXT_CMD_ID_DBG_TXCMD` 等。

### 2.2 模块初始化声明与入口（L26–L31）

```c
VOID wrap_dvt_init(struct dvt_framework *dvt_ctrl);
VOID apps_dvt_init(struct dvt_framework *dvt_ctrl);
VOID lp_dvt_init(struct dvt_framework *dvt_ctrl);
VOID txcmdsu_dvt_init(struct dvt_framework *dvt_ctrl);
VOID mucop_dvt_init(struct dvt_framework *dvt_ctrl);
```

- 前向声明了 5 个 DVT 子模块的初始化函数。这些函数分别在各自的 `.c` 文件中实现：
  - `wrap_dvt_init()` — 封装/包装 DVT
  - `apps_dvt_init()` — 应用层 DVT（已在 1.3 节追溯）
  - `lp_dvt_init()` — 低功耗 DVT（见第 3 节）
  - `txcmdsu_dvt_init()` — TX 命令/SU DVT
  - `mucop_dvt_init()` — MU/COP DVT

### 2.3 `dvt_framework_init()` — 框架初始化（L37–L62）

```c
static INT dvt_framework_init(struct _RTMP_ADAPTER *ad)
{
    struct dvt_framework *dvt_ctrl;

    os_alloc_mem(ad, (UCHAR **)&ad->dvt_ctrl, sizeof(struct dvt_framework));
    if (!ad->dvt_ctrl) {
        printk("%s(): allocate fail!\n", __func__);
        return DVT_STATUS_RESOUCE_ERROR;
    }

    dvt_ctrl = ad->dvt_ctrl;
    os_zero_mem(dvt_ctrl, sizeof(struct dvt_framework));
    dvt_ctrl->ad = ad;
    DlListInit(&dvt_ctrl->dvt_head);
    dvt_notify_init(dvt_ctrl->ad);

    wrap_dvt_init(dvt_ctrl);
    apps_dvt_init(dvt_ctrl);
    lp_dvt_init(dvt_ctrl);
    txcmdsu_dvt_init(dvt_ctrl);
    mucop_dvt_init(dvt_ctrl);

    return 0;
}
```

**执行流程：**

1. 为 `dvt_framework` 结构体分配内存，挂到 `ad->dvt_ctrl`。
2. 清零结构体，初始化：
   - `dvt_ctrl->ad = ad` — 反向引用适配器。
   - `dvt_ctrl->dvt_head` — 特性链表头（双向链表）。
   - `dvt_notify_init()` — 注册 WiFi 系统和流量通知回调。
3. 依次调用 5 个子模块的 `_init()` 函数，每个函数内部调用 `dvt_feature_register()` 将自己的 `dvt_feature_entry` 加入 `dvt_head` 链表。
4. 注意：这是一个 `static` 函数，由 `dvt_feature_search()`（L89–L90）在检测到 `ad->dvt_ctrl == NULL` 时延迟初始化。

### 2.4 `dvt_framework_exit()` — 框架退出（L67–L73）

```c
VOID dvt_framework_exit(struct _RTMP_ADAPTER *ad, struct dvt_framework *dvt_ctrl)
{
    DlListInit(&dvt_ctrl->dvt_head);
    os_free_mem(dvt_ctrl);
    ad->dvt_ctrl = NULL;
}
```

- 清空特性链表，释放 `dvt_framework` 内存，将 `ad->dvt_ctrl` 置空。

### 2.5 `dvt_feature_search()` — 特性查找与测试分发（L78–L112）

```c
INT dvt_feature_search(struct _RTMP_ADAPTER *ad, RTMP_STRING *arg)
```

**参数格式：** `"feature-test_case-arg"`，例如 `"apps-1-ap"`。

**执行流程：**

1. **惰性初始化**（L89–L91）：如果 `ad->dvt_ctrl` 为空，执行 `dvt_framework_init()`。
2. **参数解析**（L97–L99）：
   - `strsep(&cur, "-")` 依次提取 `feature`、`test_case`。
   - `simple_strtol(test_case, NULL, 10)` 将测试用例编号转为整数，作为 `dvt_table` 的索引偏移（减 1 得到数组下标）。
3. **特性查找**（L101–L110）：遍历 `dvt_head` 链表，按 `feature_name` 字符串匹配。
4. **测试执行**（L106）：找到后，调用 `entry->dvt_table[test_id - 1](ad, wdev, cur)`，其中 `cur` 为剩余参数字符串。
5. 未找到或 test_id 超出范围则返回 0。

**架构意义：** 此函数是 DVT 框架的入口/调度器，将所有用户层 `iwpriv` 命令路由到对应子模块的测试函数。

### 2.6 `dvt_feature_register()` / `dvt_feature_unregister()`（L118–L130）

```c
INT dvt_feature_register(struct dvt_framework *dvt_ctrl, struct dvt_feature_entry *entry)
{
    DlListAdd(&dvt_ctrl->dvt_head, &entry->list);
    return 0;
}

VOID dvt_feature_unregister(struct dvt_feature_entry *entry)
{
    DlListDel(&entry->list);
}
```

- 简单的链表操作：`register` 将特性节点插入链表头，`unregister` 从链表删除。

### 2.7 WMCU 命令通信（L135–L260）

#### 2.7.1 `dvt_ut_wmcu_resp()` — 默认响应处理器（L135–L143）

```c
static VOID dvt_ut_wmcu_resp(struct cmd_msg *msg, char *data, UINT16 len)
{
    CMD_SYSDVT_CTRL_EXT_T *dvt_res = (CMD_SYSDVT_CTRL_EXT_T *)data;
    UINT16 head_len = sizeof(CMD_SYSDVT_CTRL_EXT_T);
    os_move_mem(msg->attr.rsp.wb_buf_in_calbk, data + head_len, len - head_len);
}
```

- 将 WMCU 回复中 payload 部分（跳过 `CMD_SYSDVT_CTRL_EXT_T` 头部）拷贝到调用者提供的缓冲区。

#### 2.7.2 `dvt_ut_wmcu_send()` — 发送 DVT 命令到 WMCU（L148–L202）

这是框架中的核心通信函数，用于向 MCU 发送 DVT 测试请求。

**执行流程：**

1. **构造命令缓冲区**（L153–L154）：计算总长度 `sizeof(CMD_SYSDVT_CTRL_EXT_T) + request->len`。
2. **分配内存**（L161–L174）：分配 `data` 缓冲区和 Andes 命令消息 `msg`。
3. **设置命令属性**（L176–L186）：
   - MCU 目标：`HOST2N9`（主机→N9 MCU）。
   - 命令类型：`EXT_CID` + `EXT_CMD_ID_SYSDVT_TEST`。
   - 控制标志：`INIT_CMD_SET_AND_WAIT_RETRY_RSP`（等待回复，可重试）。
   - 超时：10000ms。
   - 响应处理：使用自定义 `resp_handle`，默认为 `dvt_ut_wmcu_resp`。
4. **填充请求数据**（L188–L193）：
   - `u4FeatureIdx` — 特性 ID（如 `ENUM_SYSDVT_LP`）。
   - `u4Type` — 子类型。
   - `u4Lth` — payload 长度。
   - `u1cBuffer` — payload 数据。
5. **发送**（L195–L196）：`AndesAppendCmdMsg()` + `chip_cmd_tx()`。
6. **错误处理**：失败返回 `DVT_STATUS_REQ_MCPU_FAIL`。

#### 2.7.3 `dvt_txcmd_wmcu_send()` — 发送 TX 调试命令（L207–L260）

与 `dvt_ut_wmcu_send()` 结构类似，但：
- 使用 `EXT_CMD_ID_DBG_TXCMD` 扩展命令 ID。
- `cmd_len = sizeof(CMD_SYSDVT_CTRL_EXT_T) + max(request->resp_len, request->len)`。
- 响应长度计算稍有不同。

### 2.8 伪 STA 辅助函数（L266–L588）

DVT 框架提供一套创建和管理"伪 STA"（模拟 STA 设备）的工具函数，用于在 AP 模式下模拟 STA 连接，以进行各种 DVT 测试。

#### 2.8.1 `dvt_ut_seudo_sta_security_set()` — 设置安全配置（L266–L324）

```c
VOID dvt_ut_seudo_sta_security_set(struct _RTMP_ADAPTER *ad, struct dvt_seudo_sta *sta)
```

- 获取 `entry->wdev->SecConfig`。
- 如果安全配置为空，设置 AKM = OPEN，PairwiseCipher = NONE（开放网络）。
- 根据加密类型（WEP/TKIP/AES/GCMP）设置 ASIC 密钥：
  - WEP：直接调用 `HW_ADDREMOVE_KEYTABLE()`。
  - TKIP/CCMP/GCMP：通过 `SetWPAPSKKey()` 计算 PMK，调用 `WPAInstallKey()`。

#### 2.8.2 `dvt_ut_seudo_sta_he_template()` — HE 能力模板（L330–L373）

```c
static INT dvt_ut_seudo_sta_he_template(struct _RTMP_ADAPTER *ad, struct dvt_seudo_sta *sta)
```

- 为伪 STA 设置 HE（WiFi 6/6E）能力信息：
  - 双频段支持（2.4G + 5G）。
  - 信道带宽：40MHz（2.4G）+ 80MHz（5G/6G）。
  - AMSDU 支持。
  - HE 设备分类 A、LDPC、DCM。
  - HTC（HT 控制字段）、BQR（带宽查询报告）、BSR（缓冲状态报告）、OM（操作模式）控制。
  - 触发式 CQI 反馈、部分带宽 ER。
  - 最大 NSS/MCS：80MHz 下所有流为 2（即 2x2 配置）。

#### 2.8.3 `dvt_enable_sta_he_test()` — 启用/禁用 HE 测试模式（L375–L386）

```c
INT dvt_enable_sta_he_test(struct _RTMP_ADAPTER *ad, RTMP_STRING *arg)
```

- 简单的开关：置 `ad->bStaHeTest` 为 TRUE/FALSE。

#### 2.8.4 `dvt_ut_seudo_sta_connect()` — 连接伪 STA（L392–L561）

这是最复杂的辅助函数，模拟 STA 的连接过程。

**执行流程：**

1. **分配 MAC 条目**（L406–L408）：
   ```c
   entry = MacTableInsertEntry(ad, sta->addr, wdev,
       ENTRY_CLIENT, OPMODE_AP, TRUE, MLD_STA_NONE, NULL);
   ```

2. **获取传输条目**（L410–L413）：设置 `PortSecured` 和 `OmacIdx`。

3. **设置 PHY 速率模式**（L419–L465）：根据 `sta->phy_mode` 选择：
   - `WMODE_B` → CCK，MCS 3
   - `WMODE_GN | WMODE_AN` → HT Greenfield，MCS 7
   - `WMODE_CAP_AX` → HE，MCS 11（调用 `dvt_ut_seudo_sta_he_template`）
   - `WMODE_CAP_AC` → VHT，MCS 9
   - `WMODE_CAP_N` → HT Mixed，MCS 7
   - 其他 → OFDM，MCS 7

4. **配置 HT/VHT/HE 能力**（L471–L515）：
   - HT 模式：从 wdev 获取 HT Capability IE，调用 `ht_mode_adjust()` / `set_sta_ht_cap()`。
   - VHT 模式（5G 频段）：调用 `vht_mode_adjust()` / `set_vht_cap()`。
   - 支持 WMM 时设置 `fCLIENT_STATUS_WMM_CAPABLE` 标志。

5. **设置 MCS 与速率**（L517–L526）：调用 `RTMPSetSupportMCS()`。

6. **自动/固定速率控制**（L531–L538）：根据 wdev 配置选择。

7. **执行连接动作**（L547–L550）：
   ```c
   if (wdev_do_conn_act(wdev, entry) != TRUE) {
       DVT_LOG("connect fail\n");
       result = DVT_STATUS_CONN_FAIL;
   }
   ```

8. **安装安全配置**（L552）：`dvt_ut_seudo_sta_security_set()`。

9. **清除连接阻塞**（L553）：`MSDU_FORBID_CLEAR(wdev, MSDU_FORBID_CONNECTION_NOT_READY)`。

#### 2.8.5 `dvt_ut_seudo_sta_disconnect()` — 断开伪 STA（L566–L569）

```c
VOID dvt_ut_seudo_sta_disconnect(struct _RTMP_ADAPTER *ad, struct dvt_seudo_sta *sta)
{
    if (sta->mac_entry)
        mac_entry_delete(ad, sta->mac_entry, TRUE);
}
```

#### 2.8.6 `dvt_ut_seudo_sta_template_get()` — 获取伪 STA 模板（L575–L588）

- 将伪 STA MAC 地址设为 `00:0C:43:15:13:14`。
- 设置 PHY 模式为所有支持的协议（B/G/A/GN/AN/AC/AX_24G/AX_5G），与 wdev 的能力取交集。
- 设置 `DVT_STA_WMM_CAP` 标志。

### 2.9 通知机制（L593–L687）

DVT 框架利用通知（notify）机制实现测试函数的同步等待。通知表包含 `DVT_NOTIFY_EVENT_MAX` 个事件条目。

#### 2.9.1 `dvt_ut_notify_get_event()` — 获取通知事件对象（L593–L601）

```c
inline struct dvt_notify_event *dvt_ut_notify_get_event(struct _RTMP_ADAPTER *ad, UINT signal)
{
    if (signal >= DVT_NOTIFY_EVENT_MAX)
        return NULL;
    return &dvt_ctrl->notify_table[signal];
}
```

#### 2.9.2 `dvt_ut_notify_wait()` — 等待通知（L606–L622）

```c
VOID *dvt_ut_notify_wait(struct _RTMP_ADAPTER *ad, UINT signal)
{
    event->is_wait = TRUE;
    RTMP_OS_INIT_COMPLETION(&event->done);
    if (!RTMP_OS_WAIT_FOR_COMPLETION_TIMEOUT(&event->done, RTMPMsecsToJiffies(100000))) {
        DVT_LOG("signal,%d&wait,fail", signal);
    }
    return event->out_data;
}
```

- 设置 `is_wait = TRUE`。
- 初始化 completion 变量。
- 等待超时 100 秒（100000ms）。
- 返回 `event->out_data`（由 `dvt_ut_notify_complete()` 设置）。

#### 2.9.3 `dvt_ut_notify_wait_threshold()` — 带阈值的等待（L627–L645）

- 扩展版本，增加 `threshold` 和 `sta_id` 参数。
- 配合 `dvt_ut_notify_tput_complete()` 使用，当指定 STA 的吞吐量超过阈值时才完成。

#### 2.9.4 `dvt_ut_notify_complete()` — 通知完成（L650–L663）

```c
static INT dvt_ut_notify_complete(struct _RTMP_ADAPTER *ad, UINT signal, VOID *data)
{
    if (event->is_wait) {
        event->out_data = data;
        event->is_wait = FALSE;
        RTMP_OS_COMPLETE(&event->done);
    }
    return DVT_STATUS_OK;
}
```

- 设置输出数据，清除 `is_wait` 标志，唤醒等待者。

#### 2.9.5 `dvt_ut_notify_tput_complete()` — 吞吐量通知完成（L668–L687）

- 仅在 `entry->wcid == event->sta_id && entry->one_sec_tx_pkts > event->threshold` 时才完成通知。

### 2.10 WiFi 系统通知回调（L692–L742）

```c
static INT dvt_notify_wbsys_handler(struct notify_entry *ne, INT event_id, VOID *data)
```

**注册的通知事件处理：**（通过 `register_wsys_notifier()` 注册）

| event_id | 对应 DVT 信号 | data 类型 |
|---|---|---|
| `WSYS_NOTIFY_CONNT_ACT` | `DVT_NOTIFY_WSYS_CONNECT_EVENT` | `STA_TR_ENTRY` |
| `WSYS_NOTIFY_DISCONNT_ACT` | `DVT_NOTIFY_WSYS_DISCONN_EVENT` | `STA_TR_ENTRY` |
| `WSYS_NOTIFY_CLOSE` | `DVT_NOTIFY_WSYS_CLOSE_EVENT` | `wifi_dev` |
| `WSYS_NOTIFY_OPEN` | `DVT_NOTIFY_WSYS_OPEN_EVENT` | `wifi_dev` |
| `WSYS_NOTIFY_LINKUP` | `DVT_NOTIFY_WSYS_LINKUP_EVENT` | `wifi_dev` |
| `WSYS_NOTIFY_LINKDOWN` | `DVT_NOTIFY_WSYS_LINKDOWN_EVENT` | `wifi_dev` |
| `WSYS_NOTIFY_STA_UPDATE` | `DVT_NOTIFY_WSYS_STAUPDATE_EVENT` | `STA_TR_ENTRY` |

```c
struct notify_entry dvt_wsys_ne = {
    .notify_call = dvt_notify_wbsys_handler,
    .priority = WSYS_NOTIFY_PRIORITY_DVT,
    .priv = NULL,
};
```

### 2.11 流量通知回调（L747–L790）

```c
static INT dvt_notify_traffic_handler(struct notify_entry *ne, INT event_id, VOID *data)
```

**注册的通知事件处理：**（通过 `register_traffic_notifier()` 注册）

| event_id | 对应 DVT 信号 |
|---|---|
| `TRAFFIC_NOTIFY_RX_DATA` | `DVT_NOTIFY_TRAFFIC_RX_DATA_EVENT` |
| `TRAFFIC_NOTIFY_RX_EVENT` | `DVT_NOTIFY_TRAFFIC_RX_CMD_EVENT` |
| `TRAFFIC_NOTIFY_RX_TMR` | `DVT_NOTIFY_TRAFFIC_RX_TMR_EVENT` |
| `TRAFFIC_NOTIFY_RX_TXRXV` | `DVT_NOTIFY_TRAFFIC_RX_TRXV_EVENT` |
| `TRAFFIC_NOTIFY_RX_TXRX_NOTIFY` | `DVT_NOTIFY_TRAFFIC_RX_TRX_FREE_EVENT` |
| `TRAFFIC_NOTIFY_RX_TXS` | `DVT_NOTIFY_TRAFFIC_RX_TXS_EVENT` |
| `TRAFFIC_NOTIFY_TPUT_DETECT` | `DVT_NOTIFY_TRAFFIC_TPUT_DETECT_EVENT` |
| `TRAFFIC_NOTIFY_WMM_DETECT` | `DVT_NOTIFY_TRAFFIC_WMM_DETECT_EVENT` |

```c
struct notify_entry dvt_traffic_ne = {
    .notify_call = dvt_notify_traffic_handler,
    .priority = TRAFFIC_NOTIFY_PRIORITY_DVT,
    .priv = NULL,
};
```

### 2.12 `dvt_notify_init()` — 通知初始化（L795–L799）

```c
static VOID dvt_notify_init(struct _RTMP_ADAPTER *ad)
{
    register_wsys_notifier(ad->WifiSysInfo, &dvt_wsys_ne);
    register_traffic_notifier(ad, &dvt_traffic_ne);
}
```

- 在 `dvt_framework_init()` 中调用。
- 注册两个通知回调：WiFi 系统事件（连接/断开/链路状态等）和流量事件（数据接收/吞吐量等）。
- **这解释了为什么 `apps_dvt.c` 中的测试函数能被动接收 STA 连接和数据包到达的通知：** `dvt_ut_notify_wait()` 等待的 completion 由这两个回调函数触发完成。

---

## 3. lp_dvt.c — 低功耗 DVT 测试

**文件路径：** `package/mtk/drivers/mt_wifi7/src/mt_wifi/dvt/lp_dvt.c`  
**总行数：** 57 行

### 3.1 文件头与包含（L1–L21）

```c
#include "rt_config.h"
#include "lp_dvt.h"
#include "framework_dvt.h"

#define DVT_MODNAME "LP"
```

- `lp_dvt.h`（29 行）定义了 `ENUM_SYSDVT_LP_TYPE_T` 枚举：
  ```c
  typedef enum _ENUM_SYSDVT_LP_TYPE_T {
      ENUM_SYSDVT_LP_TYPE_LMAC_OWN = 0,
      ENUM_SYSDVT_LP_TYPE_LMAC_OWNBACK,
  } ENUM_SYSDVT_LP_TYPE_T;
  ```
  - `ENUM_SYSDVT_LP_TYPE_LMAC_OWN`（0）：LMAC 自主低功耗模式。
  - `ENUM_SYSDVT_LP_TYPE_LMAC_OWNBACK`（1）：LMAC 自主恢复模式。

### 3.2 测试函数：`lp_dvt_1_basic_test()`（L24–L40）

```c
static INT lp_dvt_1_basic_test(struct _RTMP_ADAPTER *ad, struct wifi_dev *wdev, RTMP_STRING *arg)
{
    struct dvt_wmcu_request req;

    DVT_LOG("arg,%s", arg);

    req.feature_id = ENUM_SYSDVT_LP;
    req.type = os_str_tol(arg, 0, 10);
    req.len = 0;
    req.payload = NULL;
    req.resp_handle = NULL;
    req.resp_len = 0;

    dvt_ut_wmcu_send(ad, &req);

    return DVT_STATUS_OK;
}
```

**执行流程：**

1. 构造 `dvt_wmcu_request`：
   - `feature_id = ENUM_SYSDVT_LP` — 标识为低功耗测试。
   - `type = os_str_tol(arg, 0, 10)` — 将用户参数转为整数类型值（即 `ENUM_SYSDVT_LP_TYPE_LMAC_OWN` 或 `ENUM_SYSDVT_LP_TYPE_LMAC_OWNBACK`）。
   - 无 payload，无响应处理。
2. 调用 `dvt_ut_wmcu_send()` 将请求发送到 WMCU（N9 协处理器）。
3. WMCU 端执行实际的低功耗控制逻辑（如 LMAC Own/Ownback）。

### 3.3 特性注册（L43–L57）

```c
static dvt_fun lp_dvt_table[] = {
    lp_dvt_1_basic_test,
};

static struct dvt_feature_entry lp_dvt = {
    .feature_name = "lp",
    .dvt_cnt = sizeof(lp_dvt_table)/sizeof(dvt_fun),
    .dvt_table = lp_dvt_table,
};

VOID lp_dvt_init(struct dvt_framework *dvt_ctrl)
{
    dvt_feature_register(dvt_ctrl, &lp_dvt);
    DVT_LOG("lp init,ok");
}
```

- 注册特性名 `"lp"`，含 1 个测试用例。
- 用户在 shell 中触发方式：`iwpriv ra0 set dvt_feature=lp-1-0`（发送 LMAC_OWN）或 `iwpriv ra0 set dvt_feature=lp-1-1`（发送 LMAC_OWNBACK）。

---

## 4. 跨文件调用关系总结

### 4.1 初始化关系

```
dvt_feature_search()                             [framework_dvt.c:89]
  └─ dvt_framework_init()                        [framework_dvt.c:37]
       ├─ dvt_notify_init()                      [framework_dvt.c:53→795]
       │    ├─ register_wsys_notifier(dvt_wsys_ne)     → dvt_notify_wbsys_handler [L738]
       │    └─ register_traffic_notifier(dvt_traffic_ne)→ dvt_notify_traffic_handler [L786]
       ├─ wrap_dvt_init(dvt_ctrl)                [framework_dvt.c:55]
       ├─ apps_dvt_init(dvt_ctrl)                [framework_dvt.c:56]
       │    └─ dvt_feature_register(dvt_ctrl, &apps_dvt)  [apps_dvt.c:154]
       ├─ lp_dvt_init(dvt_ctrl)                  [framework_dvt.c:57]
       │    └─ dvt_feature_register(dvt_ctrl, &lp_dvt)    [lp_dvt.c:55]
       ├─ txcmdsu_dvt_init(dvt_ctrl)             [framework_dvt.c:58]
       └─ mucop_dvt_init(dvt_ctrl)               [framework_dvt.c:59]
```

### 4.2 测试执行链路

```
用户 iwpriv 命令
  → dvt_feature_search(ad, "apps-1-ap")
    → 解析 feature="apps", test_id=1, arg="ap"
    → 遍历链表找 "apps"
    → apps_dvt_table[0](ad, wdev, "ap")
      → dvt_ut_notify_wait(ad, DVT_NOTIFY_WSYS_CONNECT_EVENT)
        → 等待 completion
        → dvt_notify_wbsys_handler() [收到 WSYS_NOTIFY_CONNT_ACT 时触发]
          → dvt_ut_notify_complete(ad, DVT_NOTIFY_WSYS_CONNECT_EVENT, data)
            → RTMP_OS_COMPLETE() → 唤醒等待者
      → mt_wtbltlv_debug() 查询 WTBL PSM
      → dvt_ut_notify_wait(ad, DVT_NOTIFY_TRAFFIC_RX_DATA_EVENT)
        → 等待 completion
        → dvt_notify_traffic_handler() [收到 TRAFFIC_NOTIFY_RX_DATA 时触发]
          → dvt_ut_notify_complete(ad, DVT_NOTIFY_TRAFFIC_RX_DATA_EVENT, data)
            → RTMP_OS_COMPLETE() → 唤醒等待者
      → ...
```

### 4.3 LP 模块的执行链路

```
用户 iwpriv 命令
  → dvt_feature_search(ad, "lp-1-0")
    → 解析 feature="lp", test_id=1, arg="0"
    → 找 "lp" → lp_dvt_table[0](ad, wdev, "0")
      → lp_dvt_1_basic_test()
        → dvt_ut_wmcu_send(ad, &req)
          → feature_id=ENUM_SYSDVT_LP, type=0 (LMAC_OWN)
          → AndesAllocCmdMsg → AndesInitCmdMsg → AndesAppendCmdMsg
          → chip_cmd_tx() → 发送到 N9 MCU
          → 等待 10s 超时回复
```

### 4.4 数据流总结

| 方向 | 路径 | 用途 |
|---|---|---|
| 用户→驱动 | `iwpriv → dvt_feature_search` | 下发测试命令 |
| 驱动→MCU | `dvt_ut_wmcu_send → chip_cmd_tx` | 发送 DVT 测试请求（如 LP 测试） |
| 驱动←系统事件 | `wsys_notifier → dvt_notify_wbsys_handler → dvt_ut_notify_complete` | 传递连接/断开等系统事件 |
| 驱动←流量事件 | `traffic_notifier → dvt_notify_traffic_handler → dvt_ut_notify_complete` | 传递数据到达/吞吐量等事件 |
| 驱动←MCU | `dvt_ut_wmcu_resp` | 接收 WMCU 测试响应 |

---

## 附录：关键头文件参考

### `framework_dvt.h`（`include/framework_dvt.h`，117 行）

| 结构体/枚举 | 用途 |
|---|---|
| `dvt_framework` | DVT 框架控制块，包含特性链表头、通知表、适配器指针 |
| `dvt_feature_entry` | 单个 DVT 特性条目，名称、测试函数数、函数表 |
| `dvt_notify_event` | 通知事件对象，含 completion 变量、输出数据、阈值 |
| `dvt_seudo_sta` | 伪 STA 描述符，含 MAC、PHY 模式、能力标志、MAC 条目指针 |
| `dvt_wmcu_request` | WMCU 请求描述，含特性 ID、类型、payload、响应处理 |
| `dvt_fun` | 测试函数指针类型：`INT (*)(struct _RTMP_ADAPTER *, struct wifi_dev *, RTMP_STRING *)` |
| `DVT_NOTIFY_*` 枚举 | 定义 15 种通知信号类型 |

### `lp_dvt.h`（`include/lp_dvt.h`，29 行）

| 枚举 | 用途 |
|---|---|
| `ENUM_SYSDVT_LP_TYPE_LMAC_OWN`（0） | LMAC 自主低功耗模式 |
| `ENUM_SYSDVT_LP_TYPE_LMAC_OWNBACK`（1） | LMAC 自主恢复模式 |
