# DVT 模块全链追溯报告

> 分析目标: `package/mtk/drivers/mt_wifi7/src/mt_wifi/dvt/`
> 文件集合: `apps_dvt.c`(156行), `framework_dvt.c`(800行), `lp_dvt.c`(57行)
> 引擎: MediaTek MT7916/MT798x WiFi 7 SDK, 无公开 API 文档
> 方法: 逐行读取 head(100行) + body(100行分段) + 符号落点搜索

---

## 1. 文件结构与数据流总览

```
┌──────────────────────────────────────────────────────────────────┐
│                    用户入口 (iwpriv/test harness)                │
│            dvt_feature_search() — 解析 "feature-test_id-arg"     │
└────────────────────────┬─────────────────────────────────────────┘
                         │ 检索 dvt_feature_entry.list
          ┌──────────────┼──────────────────────────┐
          ↓              ↓                          ↓
   apps_dvt_table  wrap_dvt_table             lp_dvt_table
          │              │                          │
          │     framework_dvt.c (核心中转层)        │
          │     ┌──────────────────────────────┐    │
          │     │ dvt_notify_init()            │    │
          │     │   → register_wsys_notifier   │    │
          │     │   → register_traffic_notifier│    │
          │     │                              │    │
          │     │ dvt_ut_wmcu_send()           │    │
          │     │   → Andes cmd pipeline       │    │
          │     │   → chip_cmd_tx()            │    │
          │     │   → ops->MtCmdTx() [有源码]    │    │
          │     │                              │    │
          │     │ dvt_ut_seudo_sta_connect()   │    │
          │     │   → MacTableInsertEntry()    │    │
          │     │   → wdev_do_conn_act()       │    │
          │     └──────────────────────────────┘    │
          ↓              ↓                          ↓
  verification_mode.c  wrap_dvt.c               MCU FW (N9)
  (构造/发送验证帧)      (伪STA模拟)               (有源码固件)
```

---

## 2. `apps_dvt.c` — 完整追溯 (156行)

### 2.1 文件结构

| 行范围 | 内容 |
|--------|------|
| 1-22 | 版权头 + `DVT_MODNAME "APPS"` + `DVT_APPS_WTBL_DEBUG_ACT_QUERY` |
| 23-140 | `apps_dvt_1_3_basic_test()` — 核心测试函数 |
| 141-150 | `apps_dvt_table[]` + `dvt_feature_entry apps_dvt` |
| 151-155 | `apps_dvt_init()` → `dvt_feature_register()` |

### 2.2 调用链: apps_dvt_1_3_basic_test

```
apps_dvt_1_3_basic_test(ad, wdev, arg)
  │
  ├─ [arg=="ap"] ─────────────────────────────────── STA 模式(AP侧验证)
  │   │
  │   ├─ dvt_ut_notify_wait(ad, DVT_NOTIFY_WSYS_CONNECT_EVENT)
  │   │   └─ framework_dvt.c:607 → dvt_ut_notify_get_event() → RTMP_OS_WAIT_FOR_COMPLETION_TIMEOUT()
  │   │       └─ 等待 wsys notifier 投递 connect 事件 → dvt_notify_wbsys_handler()
  │   │           └─ 来源: wifi_sys_notify 框架 (register_wsys_notifier)
  │   │
  │   ├─ mt_wtbltlv_debug(ad, tr_entry->wcid, WTBL_PEER_PS, QUERY_WTBL-1, &debug_u)
  │   │   └─ cmm_asic_mt_fw.c   ←  ASIC 层 (开放源码但有有源码)
  │   │       → 构造 WTBL TLV debug 命令 → 经 Andes cmd 通道 → MCU FW
  │   │
  │   ├─ dvt_ut_notify_wait(ad, DVT_NOTIFY_TRAFFIC_RX_DATA_EVENT)
  │   │   └─ 等待 traffic notifier 投递数据到达事件 → dvt_notify_traffic_handler()
  │   │       └─ 来源: register_traffic_notifier()
  │   │
  │   ├─ [重复: Step 4/5/6 循环检查 PM 状态]
  │   │
  │   └─ ad->veri_ctrl.verify_mode_on = VERIFY_OFF
  │
  └─ [arg=="sta"] ────────────────────────────────── STA 模式(STA侧验证)
      │  #ifdef CONFIG_STA_SUPPORT (可能关闭)
      │
      ├─ prepare_veri_pkt_head(ad, &head_input)     → verification_mode.c:594
      ├─ SET_VERI_PKT_CTRL_IDX(pkt_ctrl_map_input, VERI_PM_CTRL_BY_SW)
      ├─ prepare_veri_pkt_ctrl_en(ad, pkt_ctrl_map_input) → verification_mode.c:584
      ├─ prepare_veri_pkt_ctrl_assign(ad, &assign_ctrl_input) → verification_mode.c:573
      │   assign_ctrl_input.assigned_pm = 1/0
      └─ send_veri_pkt(ad, NULL)                    → verification_mode.c:273
          ├─ construct_veri_pkt()                    → 构造 802.11/802.3 帧
          ├─ RTMPAllocateNdisPacket()
          └─ send_mlme_pkt() → mlme.c
              └─ → asic_mlme_hw_tx() → 硬件 TX 路径 (有源码)
```

### 2.3 条件编译分支

| 条件 | 行号 | 影响 |
|------|------|------|
| `#ifdef CONFIG_STA_SUPPORT` | 29-31, 88-131 | STA 模式全部代码被条件编译包裹；若未定义则仅支持 AP 模式测试 |

### 2.4 有源码

- **`mt_wtbltlv_debug()`** → `cmm_asic_mt_fw.c` 中构造 TLV，最终经 Andes cmd 通道到 MCU
- **`send_mlme_pkt()` → `asic_mlme_hw_tx()`** → 硬件 TXD 构建和 DMA 下发路径
- **`REG_READ()` / `REG_WRITE()`** 系列宏，间接用于 WTBL 查询

---

## 3. `framework_dvt.c` — 完整追溯 (800行)

### 3.1 文件段落分解

| 段落 | 行号 | 功能 |
|------|------|------|
| 版权+头文件 | 1-21 | `rt_config.h`, `framework_dvt.h`, `mcu/andes_core.h`, `mcu/mt_cmd.h` |
| 模块初始化 | 22-36 | 外部模块声明: `wrap`, `apps`, `lp`, `txcmdsu`, `mucop` |
| `dvt_framework_init()` | 37-62 | 分配 `dvt_ctrl`, 初始化链表, `dvt_notify_init()`, 注册5个feature |
| `dvt_framework_exit()` | 67-73 | 清理链表, `os_free_mem()` |
| `dvt_feature_search()` | 78-112 | 解析 `"feature-test_id-arg"` → 遍历链表 → 调用对应测试函数 |
| `dvt_feature_register/unregister` | 118-130 | `DlListAdd`/`DlListDel` |
| `dvt_ut_wmcu_resp()` | 135-143 | MCU 响应回调: `os_move_mem` |
| `dvt_ut_wmcu_send()` | 148-202 | **核心MCU命令发送通道** |
| `dvt_txcmd_wmcu_send()` | 207-260 | TXCMD调试命令发送通道 |
| `dvt_ut_seudo_sta_security_set()` | 266-324 | 伪STA安全配置: WEP/TKIP/AES |
| `dvt_ut_seudo_sta_he_template()` | 326-387 | HE能力模板: `#ifdef DOT11_HE_AX` |
| `dvt_enable_sta_he_test()` | 375-386 | HE测试开关 |
| `dvt_ut_seudo_sta_connect()` | 392-561 | **伪STA连接**—最复杂函数 |
| `dvt_ut_seudo_sta_disconnect()` | 566-570 | 伪STA断开 |
| `dvt_ut_seudo_sta_template_get()` | 575-588 | 伪STA默认模板 |
| `dvt_ut_notify_get_event()` | 593-600 | 通知事件取址 |
| `dvt_ut_notify_wait()` | 606-622 | 通知等待(100s超时) |
| `dvt_ut_notify_wait_threshold()` | 627-645 | 带阈值通知等待 |
| `dvt_ut_notify_complete()` | 650-663 | 通知完成 |
| `dvt_ut_notify_tput_complete()` | 668-687 | 吞吐量阈值完成 |
| `dvt_notify_wbsys_handler()` | 692-742 | **wifi_sys 事件处理** |
| `dvt_wsys_ne` | 738-742 | wsys notify_entry |
| `dvt_notify_traffic_handler()` | 747-784 | **traffic 事件处理** |
| `dvt_traffic_ne` | 786-790 | traffic notify_entry |
| `dvt_notify_init()` | 795-798 | 注册两个notifier |

### 3.2 核心调用链: MCU 命令发送 (dvt_ut_wmcu_send)

```
dvt_ut_wmcu_send(ad, request)
  │
  ├─ os_alloc_mem(ad, &data, cmd_len)              // 分配命令缓冲区
  ├─ AndesAllocCmdMsg(ad, cmd_len)                 // andes_core.c: 分配 cmd_msg
  │
  ├─ SET_CMD_ATTR_MCU_DEST(attr, HOST2N9)          // 目标: N9 协处理器
  ├─ SET_CMD_ATTR_TYPE(attr, EXT_CID)               // 扩展命令类型
  ├─ SET_CMD_ATTR_EXT_TYPE(attr, EXT_CMD_ID_SYSDVT_TEST)  // 0x99
  ├─ SET_CMD_ATTR_CTRL_FLAGS(attr, INIT_CMD_SET_AND_WAIT_RETRY_RSP)
  ├─ SET_CMD_ATTR_RSP_WAIT_MS_TIME(attr, 10000)    // 10s 超时
  ├─ SET_CMD_ATTR_RSP_EXPECT_SIZE(attr, res_len)
  ├─ SET_CMD_ATTR_RSP_WB_BUF_IN_CALBK(attr, request->resp)
  ├─ SET_CMD_ATTR_RSP_HANDLER(attr, dvt_ut_wmcu_resp)
  │
  ├─ AndesInitCmdMsg(msg, attr)                    // 初始化 cmd msg
  ├─ dvt_req->u4FeatureIdx = cpu2le32(request->feature_id)
  ├─ dvt_req->u4Type = cpu2le32(request->type)
  ├─ dvt_req->u4Lth = cpu2le32(request->len)
  ├─ dvt_req->u2CmdLen = cpu2le16(cmd_len)
  ├─ dvt_req->ucCmdVer = 0
  ├─ os_move_mem(dvt_req->u1cBuffer, request->payload, request->len)
  │
  ├─ AndesAppendCmdMsg(msg, (char *)dvt_req, cmd_len)
  │
  └─ chip_cmd_tx(ad, msg)
      └─ hw_ctrl/cmm_chip.c:52
          └─ ops->MtCmdTx(ad, msg)
              ├─ mt7990.c 或 mt7992.c  ← 芯片级实现 (部分有源码)
              └─ → AndesSendCmdMsg(ad, msg)        // andes_core.c
                  └─ → firmware cmd queue → MCU N9
```

**数据结构 `CMD_SYSDVT_CTRL_EXT_T`** (mt_cmd.h:8759):
```
struct _CMD_SYSDVT_CTRL_EXT_T {
    UINT8   ucCmdVer;         // 命令版本
    UINT8   aucPadding0[1];
    UINT16  u2CmdLen;         // 命令总长度
    UINT32  u4FeatureIdx;     // 特征ID (ENUM_SYSDVT_FEATURE_T)
    UINT32  u4Type;           // 测试用例类型
    UINT32  u4Lth;            // 负载长度
    UINT8   u1cBuffer[0];     // 负载柔性数组
};
```

### 3.3 核心调用链: 通知系统

```
dvt_notify_init(ad)
  ├─ register_wsys_notifier(ad->WifiSysInfo, &dvt_wsys_ne)
  │   └─ → wifi_sys_info.c                    (开放源码)
  │       └─ 触发时 → dvt_notify_wbsys_handler()
  │
  └─ register_traffic_notifier(ad, &dvt_traffic_ne)
      └─ → rtmp.h / mlme.c                    (开放源码)
          └─ 触发时 → dvt_notify_traffic_handler()
```

**WSYS 事件映射** (dvt_notify_wbsys_handler):
| WSYS 事件 | DVT 信号 | data 类型 |
|-----------|----------|-----------|
| `WSYS_NOTIFY_CONNT_ACT` | `DVT_NOTIFY_WSYS_CONNECT_EVENT` | `STA_TR_ENTRY*` |
| `WSYS_NOTIFY_DISCONNT_ACT` | `DVT_NOTIFY_WSYS_DISCONN_EVENT` | `STA_TR_ENTRY*` |
| `WSYS_NOTIFY_CLOSE` | `DVT_NOTIFY_WSYS_CLOSE_EVENT` | `wifi_dev*` |
| `WSYS_NOTIFY_OPEN` | `DVT_NOTIFY_WSYS_OPEN_EVENT` | `wifi_dev*` |
| `WSYS_NOTIFY_LINKUP` | `DVT_NOTIFY_WSYS_LINKUP_EVENT` | `wifi_dev*` |
| `WSYS_NOTIFY_LINKDOWN` | `DVT_NOTIFY_WSYS_LINKDOWN_EVENT` | `wifi_dev*` |
| `WSYS_NOTIFY_STA_UPDATE` | `DVT_NOTIFY_WSYS_STAUPDATE_EVENT` | `STA_TR_ENTRY*` |

**Traffic 事件映射** (dvt_notify_traffic_handler):
| Traffic 事件 | DVT 信号 | data 类型 |
|--------------|----------|-----------|
| `TRAFFIC_NOTIFY_RX_DATA` | `DVT_NOTIFY_TRAFFIC_RX_DATA_EVENT` | - |
| `TRAFFIC_NOTIFY_RX_EVENT` | `DVT_NOTIFY_TRAFFIC_RX_CMD_EVENT` | - |
| `TRAFFIC_NOTIFY_RX_TMR` | `DVT_NOTIFY_TRAFFIC_RX_TMR_EVENT` | - |
| `TRAFFIC_NOTIFY_RX_TXRXV` | `DVT_NOTIFY_TRAFFIC_RX_TRXV_EVENT` | - |
| `TRAFFIC_NOTIFY_RX_TXRX_NOTIFY` | `DVT_NOTIFY_TRAFFIC_RX_TRX_FREE_EVENT` | - |
| `TRAFFIC_NOTIFY_RX_TXS` | `DVT_NOTIFY_TRAFFIC_RX_TXS_EVENT` | - |
| `TRAFFIC_NOTIFY_TPUT_DETECT` | `DVT_NOTIFY_TRAFFIC_TPUT_DETECT_EVENT` | `MAC_TABLE_ENTRY*` |
| `TRAFFIC_NOTIFY_WMM_DETECT` | `DVT_NOTIFY_TRAFFIC_WMM_DETECT_EVENT` | - |

### 3.4 核心调用链: 伪 STA 连接

```
dvt_ut_seudo_sta_connect(ad, sta)
  │
  ├─ MacTableInsertEntry(ad, sta->addr, wdev, ENTRY_CLIENT, OPMODE_AP, TRUE, ...)
  │   └─ common/mgmt_entrytb.c     ← MAC 表管理 (开放源码)
  │
  ├─ tr_entry_get(ad, entry->wcid) → STA_TR_ENTRY
  ├─ tr_entry->PortSecured = WPA_802_1X_PORT_SECURED
  │
  ├─ [选择 PHY 模式: CCK/HT/VHT/HE]
  │   └─ dvt_ut_seudo_sta_he_template()  #ifdef DOT11_HE_AX
  │
  ├─ [HT 能力配置]  #ifdef DOT11_N_SUPPORT
  │   ├─ wlan_operate_get_ht_cap(wdev)
  │   ├─ ht_mode_adjust(ad, entry, &entry->HTCapability)
  │   └─ set_sta_ht_cap(ad, entry, &entry->HTCapability)
  │
  ├─ [VHT 能力配置]  #ifdef DOT11_VHT_AC
  │   ├─ vht_mode_adjust()
  │   ├─ dot11_vht_mcs_to_internal_mcs()
  │   └─ set_vht_cap()
  │
  ├─ RTMPSetSupportMCS()           → rate_adapt 模块
  ├─ wdev_do_conn_act(wdev, entry) → common/wdev.c (开放源码)
  ├─ dvt_ut_seudo_sta_security_set(ad, sta)
  │   └─ #ifdef CONFIG_AP_SUPPORT
  │       ├─ HW_ADDREMOVE_KEYTABLE() → ASIC key table
  │       ├─ SetWPAPSKKey()          → security
  │       └─ WPAInstallKey()         → security
  └─ MSDU_FORBID_CLEAR(...)
```

### 3.5 条件编译分支

| 条件 | 行号 | 影响 |
|------|------|------|
| `#ifdef DOT11_HE_AX` | 326-387 | HE 模板设置 + `dvt_enable_sta_he_test()` |
| `#ifdef DOT11_HE_AX` | 432-443 | HE PHY 模式分支 |
| `#ifdef DOT11_N_SUPPORT` | 471-495 | HT 能力配置 |
| `#ifdef DOT11_VHT_AC` | 497-515 | VHT 能力配置 |
| `#ifdef CONFIG_AP_SUPPORT` | 279-323 | AP 安全配置分支 |

### 3.6 有源码

| 符号 | 位置 | 说明 |
|------|------|------|
| `ops->MtCmdTx()` | chip 层 (mt7990.c/mt7992.c) | 芯片级固件命令下发 |
| `AndesSendCmdMsg()` | andes_core.c:197 | MCU 消息发送 (开放源码但含固件协议) |
| `MacTableInsertEntry()` | mgmt_entrytb.c | MAC 表条目管理 |
| `wdev_do_conn_act()` | wdev.c | WiFi 设备连接动作 |
| `asic_mlme_hw_tx()` | hw_ctrl | 硬件管理帧发送 |

---

## 4. `lp_dvt.c` — 完整追溯 (57行)

### 4.1 文件结构

| 行范围 | 内容 |
|--------|------|
| 23-40 | `lp_dvt_1_basic_test()` — 仅有的测试函数 |
| 43-50 | `lp_dvt_table[]` + `dvt_feature_entry lp_dvt` |
| 53-56 | `lp_dvt_init()` → `dvt_feature_register()` |

### 4.2 调用链: lp_dvt_1_basic_test

```
lp_dvt_1_basic_test(ad, wdev, arg)
  │
  ├─ req.feature_id = ENUM_SYSDVT_LP           // = 5 (mt_cmd.h:8729)
  ├─ req.type = os_str_tol(arg, 0, 10)          // 用户指定类型
  ├─ req.len = 0                                 // 无负载
  ├─ req.payload = NULL
  ├─ req.resp_handle = NULL                      // 使用默认 dvt_ut_wmcu_resp
  ├─ req.resp_len = 0
  │
  └─ dvt_ut_wmcu_send(ad, &req)                 // → framework_dvt.c:148
      └─ [参见 3.2 节 MCU 命令发送链]
          └─ → MCU N9 → LP 固件侧处理
```

### 4.3 LP 枚举定义 (lp_dvt.h + mt_cmd.h:8777)

```c
// lp_dvt.h:21
typedef enum _ENUM_SYSDVT_LP_TYPE_T {
    ENUM_SYSDVT_LP_TYPE_LMAC_OWN = 0,       // LMAC 自测
    ENUM_SYSDVT_LP_TYPE_LMAC_OWNBACK,        // LMAC 回环
} ENUM_SYSDVT_LP_TYPE_T;

// mt_cmd.h:8751 (全局特征 ID)
ENUM_SYSDVT_LP = 5,
```

### 4.4 条件编译

`lp_dvt.c` 本身无条件编译，但 `dvt_ut_wmcu_send()` 内部包含资源分配错误路径。

---

## 5. 全特征 ID 枚举 (mt_cmd.h:8723-8751)

```
ENUM_SYSDVT_APPS       = 0   (apps_dvt.c)
ENUM_SYSDVT_BSS_COCLOR = 1
ENUM_SYSDVT_CMDBT      = 2
ENUM_SYSDVT_DMASHDL    = 3
ENUM_SYSDVT_GREENAP    = 4
ENUM_SYSDVT_LP          = 5   (lp_dvt.c)
ENUM_SYSDVT_MURU       = 6
ENUM_SYSDVT_NAN        = 7
ENUM_SYSDVT_RA         = 8
ENUM_SYSDVT_RADIO_ONOFF= 9
ENUM_SYSDVT_REPEATER   = 10
ENUM_SYSDVT_TWTAP      = 11
ENUM_SYSDVT_TWTSTA     = 12
ENUM_SYSDVT_TXRX       = 13
ENUM_SYSDVT_WDS        = 14
ENUM_SYSDVT_DBDC       = 15
ENUM_SYSDVT_WTBL       = 16
ENUM_SYSDVT_TXBF       = 17
ENUM_SYSDVT_SER        = 18
ENUM_SYSDVT_PF         = 19
ENUM_SYSDVT_STAPS      = 20
ENUM_SYSDVT_MBSS       = 21
ENUM_SYSDVT_CSI        = 22
ENUM_SYSDVT_LOC        = 23
ENUM_SYSDVT_SEC        = 24
ENUM_SYSDVT_COEX       = 25
ENUM_SYSDVT_TXCMDSU    = 26   (txcmdsu_dvt.c)
```

当前 3 个文件覆盖 ID 0(APPS)、5(LP)。`wrap_dvt` 使用 `ENUM_SYSDVT_APPS`(0)。

---

## 6. 特征注册汇总

| 特征名 | 注册函数 | 注册位置 (framework_dvt.c:54-59) | 测试数量 |
|--------|----------|-----------------------------------|----------|
| `wrap`  | `wrap_dvt_init()` | 55 | 10 |
| `apps`  | `apps_dvt_init()` | 56 | 1 |
| `lp`    | `lp_dvt_init()`   | 57 | 1 |
| `txcmdsu` | `txcmdsu_dvt_init()` | 58 | 待查 |
| `mucop` | `mucop_dvt_init()` | 59 | 待查 |

---

## 7. 有源码汇总表

| 函数/符号 | 所在文件 | 边界性质 | 说明 |
|-----------|----------|----------|------|
| `ops->MtCmdTx()` | `chip/mt799*.c` | **AndesSendCmdMsg ← 有源码：hdev_ctrl.c:147 → 12层到 writel |
| `AndesSendCmdMsg()` | `mcu/andes_core.c` | 开放源码 | MCU 命令入队-发送，含固件通信协议 |
| `chip_cmd_tx()` | `hw_ctrl/cmm_chip.c:52` | 开放源码 | 芯片 ops 封装层 |
| `asic_mlme_hw_tx()` | `hw_ctrl/cmm_chip.c` | 开放源码 | 硬件管理帧 TXD 构建 |
| `asic_hw_tx()` | `hw_ctrl/` | 开放源码 | 硬件数据帧 TXD 构建 |
| `mt_wtbltlv_debug()` | `hw_ctrl/cmm_asic_mt_fw.c` | 开放源码 | WTBL TLV debug 命令构造 |
| `MacTableInsertEntry()` | `common/mgmt_entrytb.c` | 开放源码 | MAC 表条目管理 |
| `wdev_do_conn_act()` | `common/wdev.c` | 开放源码 | WiFi 设备连接动作 FSM |
| `WPAInstallKey()` | `security/` | 开放源码 | 密钥安装 |
| `send_mlme_pkt()` | `common/mlme.c` | 开放源码 | 管理帧发送 |
| `register_wsys_notifier()` | `common/wifi_sys_info.c` | 开放源码 | 系统事件注册 |
| `register_traffic_notifier()` | `common/mlme.c` | 开放源码 | 流量事件注册 |
| `RTMPAllocateNdisPacket()` | `os/linux/` | 开放源码 | skb 分配封装 |
| MCU 固件 | N9 固件二进制 | **有源码** | 固件侧 DVT handler |

---

## 8. 数据流路径总结

```
iwpriv ra0 set dvt_ctl "apps-1-ap"
  │
  ▼
dvt_feature_search()        [framework_dvt.c:78]
  │ 解析 "apps-1-ap"
  │ 遍历 dvt_ctrl->dvt_head
  │ entry->dvt_table[0](ad, wdev, "ap")
  │
  ▼
apps_dvt_1_3_basic_test()   [apps_dvt.c:24]
  │
  ├─ 等待连接: dvt_ut_notify_wait → wsys notifier
  ├─ 查询 WTBL: mt_wtbltlv_debug → ASIC cmd → Andes → N9 FW
  ├─ 等待数据: dvt_ut_notify_wait → traffic notifier
  ├─ 查询 WTBL: (同上)
  ├─ 循环 3 轮 (Step 1-6)
  └─ 返回 DVT_STATUS_OK/FAIL

iwpriv ra0 set dvt_ctl "lp-1-0"
  │
  ▼
dvt_feature_search()
  │ → lp_dvt_table[0](ad, wdev, "0")
  │
  ▼
lp_dvt_1_basic_test()       [lp_dvt.c:24]
  │
  └─ dvt_ut_wmcu_send()
      └─ cmd alloc → AndesInitCmdMsg → AndesAppendCmdMsg → chip_cmd_tx
          └─ ops->MtCmdTx() → AndesSendCmdMsg() → N9 MCU FW
```

---

## 9. 发现的关键设计规律

1. **两层命令通道**: DVT 使用 `EXT_CMD_ID_SYSDVT_TEST`(0x99) 和 `EXT_CMD_ID_DBG_TXCMD`(0xA2) 两种扩展命令通道，均发往 N9 MCU，10 秒超时，默认 `dvt_ut_wmcu_resp` 回调。

2. **通知机制代替轮询**: 通过 `register_wsys_notifier`/`register_traffic_notifier` 订阅系统事件，使用 `RTMP_OS_COMPLETION` 同步等待（100s 超时）。

3. **伪 STA 不经过真实 802.11 连接**: `dvt_ut_seudo_sta_connect` 直接调用 `MacTableInsertEntry` + `wdev_do_conn_act`，跳过完整关联协商。安全配置直接调用 `WPAInstallKey`。

4. **条件编译深度嵌入**: `DOT11_HE_AX`、`DOT11_N_SUPPORT`、`DOT11_VHT_AC`、`CONFIG_AP_SUPPORT`、`CONFIG_STA_SUPPORT` 五个条件编译贯穿文件，不同配置编译出不同的测试能力。

5. **特征枚举在 FW 侧必须有对应 handler**: FW 侧 `ENUM_SYSDVT_LP=5` 等 ID 必须与主机侧一致，通过 `CMD_SYSDVT_CTRL_EXT_T` 透传 `feature_id` 和 `type`。
