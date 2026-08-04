# 全链追溯报告：mucop_dvt.c

**源文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/dvt/mucop_dvt.c`（368 行）  
**SDK**: MediaTek MT798x Wi-Fi 7 SDK（mt_wifi7）  
**追溯时间**: 2026-07-11  
**追溯范围**: 8 个文件、4 个调用层次、全条件编译分支

---

## 一、调用链总览

```
iwpriv ra0 set dvt=mucop-<sub_type>-<params>
         │
         ▼
┌─────────────────────────────────────────┐
│  Layer 0: DVT 框架调度 (framework_dvt.c) │
│  dvt_feature_search → mucop_dvt_table[] │
└─────────────────┬───────────────────────┘
                  │
                  ▼
┌─────────────────────────────────────────┐
│  Layer 1: MUCOP 子命令 (mucop_dvt.c)     │
│  8 个 handler → mucop_dvt_send()        │
└─────────────────┬───────────────────────┘
                  │
                  ▼
┌─────────────────────────────────────────┐
│  Layer 2: WMCU 命令封装                  │
│  dvt_ut_wmcu_send (framework_dvt.c:148)  │
│  填充 CMD_SYSDVT_CTRL_EXT_T             │
│  Andes 命令操作 (andes_core.c)           │
└─────────────────┬───────────────────────┘
                  │
                  ▼
┌─────────────────────────────────────────┐
│  Layer 3: 芯片 Ops 分发                  │
│  chip_cmd_tx → MtCmdTx → MtCmdSendMsg  │
│  → AndesSendCmdMsg (hdev_ctrl.c:147)    │
└─────────────────┬───────────────────────┘
                  │
                  ▼
┌═════════════════════════════════════════┐
║  Layer 4: 有源码                      ║
║  hdev_ops->mcu_tx(ad, msg)             ║
║  → DMA 写入 N9 MCU 固件                ║
║  → 固件处理 → 中断 → 回调完成           ║
└═════════════════════════════════════════┘
```

---

## 二、逐层详细调用链

### Layer 0 — DVT 框架注册与调度

**注册流程**（framework_dvt.c）：
```c
dvt_framework_init(ad)                    // L37
  ├─ os_alloc_mem → ad->dvt_ctrl
  ├─ DlListInit(&dvt_ctrl->dvt_head)
  ├─ dvt_notify_init(ad)                  // 注册 wsys/traffic 通知
  ├─ wrap_dvt_init(dvt_ctrl)
  ├─ apps_dvt_init(dvt_ctrl)
  ├─ lp_dvt_init(dvt_ctrl)
  ├─ txcmdsu_dvt_init(dvt_ctrl)
  └─ mucop_dvt_init(dvt_ctrl)             // mucop_dvt.c:363
       └─ dvt_feature_register(dvt_ctrl, &mucop_dvt)
```

**分发流程**（framework_dvt.c）：
```c
dvt_feature_search(ad, "mucop-1-...")     // L78
  ├─ strsep → feature="mucop", test_case="1", test_id=1
  ├─ DlListForEach 查找 feature_name == "mucop"
  └─ entry->dvt_table[0](ad, wdev, cur)   // 调用 sub_type handler
```

### Layer 1 — MUCOP DVT 子命令表（mucop_dvt.c:330-338）

| 索引 | 宏常量 | 值 | Handler 函数 | 行号 |
|------|--------|---|--------------|------|
| 0 | `DVT_TYPE_DL_AC_LEN` | 0 | `mucop_dvt_0_get_dlacqlen` | 102 |
| 1 | `DVT_TYPE_UL_TID_LEN` | 1 | `mucop_dvt_1_get_ultidqlen` | 127 |
| 2 | `DVT_TYPE_PFID_TABLE` | 2 | `mucop_dvt_2_pfid_table` | 152 |
| 3 | `DVT_TYPE_GROUP_TABLE` | 3 | `mucop_dvt_3_group_table` | 184 |
| 4 | `DVT_TYPE_CLUSTER_TABLE` | 4 | `mucop_dvt_4_cluster_table` | 209 |
| 5 | `DVT_TYPE_GROUP_SELECT_CONTROL` | 5 | `mucop_dvt_5_group_select_control` | 255 |
| 6 | `DVT_TYPE_TRIGGER_TABLE` | 6 | `mucop_dvt_6_trigger_table` | 282 |
| 7 | `DVT_TYPE_OUTPUT_TABLE` | 7 | `mucop_dvt_7_output_table` | 306 |

每个 handler 模式一致：
```c
// 例: mucop_dvt_0_get_dlacqlen (L102)
sub_type = simple_strtol(str, NULL, 10);     // 从 arg 分离
type = DVT_TYPE_DL_AC_LEN * 10 + sub_type;   // 计算 type
return mucop_dvt_send(ad, arg, type);
```

`type` 编码：`DVT_TYPE_xxx * 10 + sub_type`

### Layer 2 — 命令发送

```c
mucop_dvt_send(ad, arg, dvt_type)            // mucop_dvt.c:52
  │
  ├─ 解析 arg 为 10 个 UINT32 参数 → apps.p0..p9
  │
  ├─ 填充 dvt_wmcu_request:
  │    feature_id = ENUM_SYSDVT_MURU (= 6)  // mt_cmd.h:8730
  │    type      = dvt_type
  │    len       = sizeof(apps) = 40 bytes
  │    payload   = &apps
  │    resp      = &apps_resp
  │    resp_len  = sizeof(apps_resp) = 40 bytes
  │    resp_handle = NULL                    // 使用默认回调
  │
  └─ dvt_ut_wmcu_send(ad, &request)         // framework_dvt.c:148
       │
       ├─ AndesAllocCmdMsg(ad, cmd_len)     // 分配 cmd_msg + net_pkt
       │    └─ hif_mcu_alloc_msg(ad, len, TRUE)  // hdev_ctrl.c:2390
       │
       ├─ SET_CMD_ATTR_MCU_DEST(attr, HOST2N9)
       ├─ SET_CMD_ATTR_TYPE(attr, EXT_CID)
       ├─ SET_CMD_ATTR_EXT_TYPE(attr, EXT_CMD_ID_SYSDVT_TEST = 0x99)
       ├─ SET_CMD_ATTR_CTRL_FLAGS(attr, INIT_CMD_SET_AND_WAIT_RETRY_RSP)
       ├─ SET_CMD_ATTR_RSP_WAIT_MS_TIME(attr, 10000)  // 10s
       ├─ SET_CMD_ATTR_RSP_EXPECT_SIZE(attr, res_len)
       ├─ SET_CMD_ATTR_RSP_WB_BUF_IN_CALBK(attr, request->resp)
       ├─ SET_CMD_ATTR_RSP_HANDLER(attr, dvt_ut_wmcu_resp)  // L135
       │
       ├─ AndesInitCmdMsg(msg, attr)        // andes_core.c:107
       │
       ├─ 填充 CMD_SYSDVT_CTRL_EXT_T:
       │    u4FeatureIdx = cpu2le32(ENUM_SYSDVT_MURU)
       │    u4Type       = cpu2le32(dvt_type)
       │    u4Lth        = cpu2le32(40)
       │    u2CmdLen     = cpu2le16(cmd_len)
       │    ucCmdVer     = 0
       │    u1cBuffer[0..39] = apps.p0..p9
       │
       ├─ AndesAppendCmdMsg(msg, dvt_req, cmd_len)  // andes_core.c:138
       │
       └─ chip_cmd_tx(ad, msg)              // → 进入 Layer 3
```

### Layer 3 — 芯片 Ops 分发

```c
chip_cmd_tx(ad, msg)                        // cmm_chip.c:52
  └─ ops->MtCmdTx(ad, msg)
       // MT7992: chip_op->MtCmdTx = MtCmdSendMsg  (mt7992.c:13166)
       
MtCmdSendMsg(ad, msg)                       // andes_core.c:1007
  └─ AndesSendCmdMsg(ad, msg)               // hdev_ctrl.c:147
       ├─ ERR_RECOVERY 状态检查
       ├─ 中断上下文检查
       └─ ctrl->hdev_ops->mcu_tx(ad, msg)   // 函数指针，有源码
```

### Layer 4 — 有源码

```c
ctrl->hdev_ops->mcu_tx(ad, msg)
  ├─ [不 HWIFI] hwifi_mcu_tx()              // hwifi_main.c:1744
  ├─ [HWIFI]    mtk_ge_mcu_tx()              // mac_ops.c:388
  └─ [HWIFI]    connac_if_mcu_tx()           // connac_if.c:1273
```

闭源层具体操作：
- 将 `net_pkt`（SKB）通过 DMA/PCIe 提交给 N9 MCU
- 固件解析 `EXT_CMD_ID_SYSDVT_TEST (0x99)` → 内部 feature 分发
- 固件返回响应 → 中断 → `dvt_ut_wmcu_resp()` 拷贝数据到 `apps_resp`

---

## 三、条件编译分支全表

### mucop_dvt.c — 无条件编译

**整个文件无任何 `#ifdef` / `#if` / `#ifndef` 块**，所有 368 行始终编译。

### framework_dvt.c — DVT 框架条件分支

| 宏 | 行号 | 作用 |
|----|------|------|
| `CONFIG_AP_SUPPORT` | 279, 323 | AP 模式下安全密钥写入 ASIC |
| `DOT11_HE_AX` | 326, 387 | HE (Wi-Fi 6) 虚拟站点模板 |
| `DOT11_N_SUPPORT` | 471, 495 | HT (802.11n) 能力配置 |
| `DOT11_VHT_AC` | 497, 515 | VHT (802.11ac) 能力配置 |

### andes_core.c — 命令层条件分支

| 宏 | 行号 | 作用 |
|----|------|------|
| `#ifndef HWIFI_SUPPORT` | 649, 1005 | **关键分支**: 有源码模块选择 | 
| `WIFI_UNIFIED_COMMAND` | 多处 | 统一命令头格式 |
| `WF_RESET_SUPPORT` | 多处 | Wi-Fi 固件复位恢复 |
| `CONFIG_CONNINFRA_SUPPORT` | 731-742 | MTK 连接性基础设施电源管理 |
| `DBG_STARVATION` | 多处 | 命令阻塞调试 |
| `ERR_RECOVERY` | 850, 866 | SER 超时检测 |
| `WIFI_MODULE_DVT` | 791-799 | DVT 命令过滤（mdvt_block_command） |
| `WORKQUEUE_BH` | 510, 514 | bottom-half 机制选择（tasklet vs workqueue） |

### hdev_ctrl.c — HWIF 分发层条件分支

| 宏 | 行号 | 作用 |
|----|------|------|
| `ERR_RECOVERY` | 154 | SER 期间阻止命令发送 |

---

## 四、有源码定位

| 边界函数 | 文件 | 性质 |
|-----------|------|------|
| `chip_cmd_tx()` | `hw_ctrl/cmm_chip.c:52` | 开源，调用 chip_ops 虚函数 |
| `MtCmdSendMsg()` | `chip/mcu/andes_core.c:1007` | 开源，包装 `AndesSendCmdMsg` |
| `AndesSendCmdMsg()` | `hw_ctrl/hdev_ctrl.c:147` | 开源，调用 hdev_ops 虚函数 |
| **`hdev_ops->mcu_tx()`** | `hdev_ctrl.c:175` | **有源码** — 函数指针 |
| `hwifi_mcu_tx()` | `wlan_hwifi/hw_ctrl/hwifi_main.c:1744` | 闭源预编译 |
| `mtk_ge_mcu_tx()` | `wlan_hwifi/mac_ops.c:388` | 闭源预编译 |
| `connac_if_mcu_tx()` | `wlan_hwifi/interface/connac_if.c:1273` | 闭源预编译 |

**边界证明**：
- `ANDES_SUPPORT` Makefile cross 引用: `Makefile:255` 定义 `HWIFI_SUPPORT`
- 当 `CONFIG_HWIFI_SUPPORT=y`，`#ifndef HWIFI_SUPPORT` 块（andes_core.c:649-1005）**不编译**
- 实际硬件发送路径进入 `wlan_hwifi/` 下的预编译模块

---

## 五、关键数据结构

### `struct dvt_wmcu_request`（framework_dvt.h:95-103）
```c
struct dvt_wmcu_request {
    UINT32 feature_id;        // = ENUM_SYSDVT_MURU (6)
    UINT32 type;              // DVT_TYPE_xxx * 10 + sub_type
    UINT32 len;               // payload 长度
    UINT32 resp_len;          // 响应缓冲区长度
    UCHAR *payload;           // 参数指针
    UCHAR *resp;              // 响应缓冲区指针
    void (*resp_handle)(struct cmd_msg *msg, char *data, UINT16 len);  // 回调
};
```

### `CMD_SYSDVT_CTRL_EXT_T`（mt_cmd.h:8759-8775）
```c
typedef struct _CMD_SYSDVT_CTRL_EXT_T {
    UINT8  ucCmdVer;          // 版本，固定 0
    UINT8  aucPadding0[1];    // 对齐
    UINT16 u2CmdLen;          // 命令总长
    UINT32 u4FeatureIdx;      // Feature ID = 6 (ENUM_SYSDVT_MURU)
    UINT32 u4Type;            // 测试类型
    UINT32 u4Lth;             // Buffer 长度
    UINT8  u1cBuffer[0];      // 柔性数组
} CMD_SYSDVT_CTRL_EXT_T;
```

### `struct dvt_apps_info`（mucop_dvt.c:31-42）
```c
struct dvt_apps_info {
    UINT32 p0, p1, p2, p3, p4, p5, p6, p7, p8, p9;  // 10 params, 40 bytes
};
```

### `struct dvt_feature_entry`（framework_dvt.h:88-93）
```c
struct dvt_feature_entry {
    struct _DL_LIST list;        // 链表节点
    CHAR feature_name[32];       // "mucop"
    UINT dvt_cnt;                // 表项数 = 8
    dvt_fun *dvt_table;          // 函数指针表
};
```

### `ENUM_SYSDVT_MURU`（mt_cmd.h:8730）
```c
enum {
    ENUM_SYSDVT_GREENAP = 4,
    ENUM_SYSDVT_LP = 5,
    ENUM_SYSDVT_MURU = 6,   // ← MU/MUCO DVT Feature
    ENUM_SYSDVT_NAN = 7,
    ENUM_SYSDVT_RA = 8,
    ...
    ENUM_SYSDVT_TXCMDSU = 26
};
```

---

## 六、数据流完整路径

```
iwpriv ra0 set dvt=mucop-1-0-1-2-3-4-5-6-7-8-9
  │
  │ 用户态字符串
  ▼
dvt_feature_search()          解析 "mucop-1-0-1-2-3-4-5-6-7-8-9"
  │                              → feature="mucop", test_id=1
  │                              → cur="0-1-2-3-4-5-6-7-8-9"
  │                              → wdev = get_wdev_by_ioctl_idx_and_iftype()
  ▼
mucop_dvt_table[0]            索引 0 → mucop_dvt_0_get_dlacqlen()
  │                              → sub_type=0, type=0*10+0=0
  ▼
mucop_dvt_send()              解析 10 参数 → apps.p0..p9
  │                              → dvt_wmcu_request.feature_id=6
  │                              → dvt_wmcu_request.type=0
  ▼
dvt_ut_wmcu_send()            封装 CMD_SYSDVT_CTRL_EXT_T
  │
  ├─ AndesAllocCmdMsg()       分配 net_pkt (cmd_header + payload + padding)
  ├─ AndesInitCmdMsg()        设置 cmd_msg 属性
  │   MCU_DEST = HOST2N9      → N9 MCU
  │   TYPE = EXT_CID
  │   EXT_TYPE = 0x99         SYSDVT_TEST
  │   CTRL_FLAGS = INIT_CMD_SET_AND_WAIT_RETRY_RSP
  │   RSP_WAIT = 10000ms
  │   RSP_HANDLER = dvt_ut_wmcu_resp
  │
  ├─ 填充载荷 → dvt_req
  ├─ AndesAppendCmdMsg()      追加到 net_pkt
  │
  └─ chip_cmd_tx()            → MtCmdSendMsg → AndesSendCmdMsg
       │
       ▼
       ctrl->hdev_ops->mcu_tx(ad, msg)    // 有源码
       │
       ▼
       N9 MCU Firmware:
         1. 识别 EXT_CMD_ID_SYSDVT_TEST (0x99)
         2. 解析 u4FeatureIdx=6 → MU/MUCO 模块
         3. 解析 u4Type → 具体测试类型
         4. 硬件配置执行
         5. 返回响应
       │
       ▼
       dvt_ut_wmcu_resp()    拷贝固件响应到 apps_resp
       │
       ▼
       DVT_STATUS_OK         返回
```

---

## 七、关键发现

1. **`mucop_dvt.c` 本身无条件编译** — 368 行纯开源 DVT 测试桩，所有平台差异封装在底层

2. **`mucop_dvt_get_arg()` 是占位函数** — `return 0`，在 `mucop_dvt_5_group_select_control` 中当 `sub_type==2` 时调用但返回值丢弃

3. **命令超时 10 秒** — `RSP_WAIT_MS_TIME=10000`，超时后重试 `CMD_MSG_RETRANSMIT_TIMES` 次

4. **响应长度固定 40 bytes** — `sizeof(apps_resp)`

5. **有源码在 `hdev_ops->mcu_tx`** — 函数指针，通过 `#ifndef HWIFI_SUPPORT` 控制两条路径

6. **`ENUM_SYSDVT_MURU=6`** — MU-MIMO/MU 调度器 DVT 测试功能 ID

7. **DVT 框架支持 5 个子模块**：`wrap`（RF 包装）、`apps`（应用）、`lp`（低功耗）、`txcmdsu`（TX 命令 SU）、`mucop`（MU/MUCO 调度器）

---

## 八、引用文件清单

| 文件 | 路径 | 行数 | 角色 |
|------|------|------|------|
| mucop_dvt.c | `mt_wifi/dvt/mucop_dvt.c` | 368 | 源码 — 被追溯文件 |
| mucop_dvt.h | `mt_wifi/dvt/include/mucop_dvt.h` | 18 | 空头文件，仅守卫宏 |
| framework_dvt.h | `mt_wifi/dvt/include/framework_dvt.h` | 117 | 核心数据结构定义 |
| framework_dvt.c | `mt_wifi/dvt/framework_dvt.c` | 800 | DVT 框架：注册/分发/命令发送 |
| mt_cmd.h | `mt_wifi/include/mcu/mt_cmd.h` | ~9700+ | FW 命令 ID 枚举和结构体 |
| andes_core.c | `mt_wifi/chip/mcu/andes_core.c` | 1069 | Andes MCU 命令队列/发送 |
| andes_core.h | `mt_wifi/include/mcu/andes_core.h` | 236 | Andes 函数声明 |
| hdev_ctrl.c | `mt_wifi/hw_ctrl/hdev_ctrl.c` | 2507 | HWIF 分发（有源码） |
| cmm_chip.c | `mt_wifi/hw_ctrl/cmm_chip.c` | ~ | chip_ops 虚函数分发 |
| mt7992.c | `mt_wifi/chip/mt7992/mt7992.c` | ~ | MT7992 芯片 ops 赋值 |
