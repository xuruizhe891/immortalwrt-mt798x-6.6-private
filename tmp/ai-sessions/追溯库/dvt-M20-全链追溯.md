# DVT 全链追溯报告 — txcmdsu_dvt.c + wrap_dvt.c

> 追溯日期：2026-07-11
> 代码基线：package/mtk/drivers/mt_wifi7/src/mt_wifi/dvt/
> 分析方法：逐行阅读 → 符号解析 → 跨文件调用链 → 有源码标记

---

## 一、文件概览

| 文件 | 行数 | 条件编译块 | 调用出口 | 有源码 |
|---|---|---|---|---|
| `txcmdsu_dvt.c` | 410 | **0** | `dvt_ut_wmcu_send()` × 4 | `framework_dvt.c:148` → `chip_cmd_tx()` → `ops->MtCmdTx` |
| `wrap_dvt.c` | 163 | **0** | `dvt_ut_*` × 5 | 同上 + `dvt_notify_wait*` 内部 |
| `txcmdsu_dvt.h` | 248 | **0** | (仅类型/枚举定义) | N/A |
| `wrap_dvt.h` | 0 | N/A | (空文件) | N/A |
| `framework_dvt.h` | 117 | **0** | (函数声明 + 结构定义) | `struct cmd_msg` 来自 `mcu/mt_cmd.h` |
| `framework_dvt.c` | 800 | **6** (见 §四) | `chip_cmd_tx()` / `Andes*` | `ops->MtCmdTx` 不在本仓定义 |

---

## 二、调用链全图

### 2.1 txcmdsu_dvt.c 调用链

```
iwpriv ra0 set dvt=txcmdsu-<N>-...
  │
  ├─ dvt_feature_search()                        [framework_dvt.c:78]
  │    └─ entry->dvt_table[test_id-1](ad, wdev, cur)
  │         │
  │         ├─ txcmdsu_dvt_rate()                [txcmdsu_dvt.c:42]
  │         │    ├─ sscanf(arg, "%d-%d-%d-...")  ← 用户态参数解析
  │         │    ├─ dvt_ut_wmcu_send(ad, &req)   ───→ [有源码①]
  │         │    │    feature_id  = ENUM_SYSDVT_TXCMDSU  (=26)
  │         │    │    type        = ENUM_SYSDVT_TXCMDSU_RATE  (=100)
  │         │    │    payload     = &_DVT_TXCMDSU_CMD_RATE
  │         │    │    resp_handle = NULL
  │         │    └─ return DVT_STATUS_OK
  │         │
  │         ├─ txcmdsu_dvt_configure()           [txcmdsu_dvt.c:97]
  │         │    ├─ sscanf(arg, "%d-%d-%d")
  │         │    ├─ dvt_ut_wmcu_send(ad, &req)   ───→ [有源码①]
  │         │    │    feature_id  = ENUM_SYSDVT_TXCMDSU  (=26)
  │         │    │    type        = ENUM_SYSDVT_TXCMDSU_CFG  (=101)
  │         │    │    payload     = &_DVT_TXCMDSU_CMD_CFG
  │         │    └─ return DVT_STATUS_OK
  │         │
  │         ├─ txcmdsu_dvt_state_get()           [txcmdsu_dvt.c:232]
  │         │    ├─ dvt_ut_wmcu_send(ad, &req)   ───→ [有源码①]
  │         │    │    feature_id  = ENUM_SYSDVT_TXCMDSU  (=26)
  │         │    │    type        = ENUM_SYSDVT_TXCMD_STAT  (=200)
  │         │    │    resp        = &dvt_txcmdsu_statistic
  │         │    │    resp_len    = sizeof(dvt_txcmdsu_statistic)
  │         │    └─ txcmdsu_dvt_state_dump(&respon)  ← 仅打印
  │         │         ├─ txcmdsu_dvt_rate_dump()
  │         │         └─ 遍历统计数组打印
  │         │
  │         └─ txcmdsu_dvt_txctrl_get()          [txcmdsu_dvt.c:323]
  │              ├─ sscanf(arg, "%d-%x")  [type, addr]
  │              ├─ dvt_ut_wmcu_send(ad, &req)   ───→ [有源码①]
  │              │    feature_id  = ENUM_SYSDVT_TXCMDSU  (=26)
  │              │    type        = ENUM_SYSDVT_TXCMD_TXCTRL  (=201)
  │              │    payload     = &_DVT_TXCMDSU_CMD_GET_CTRL
  │              └─ switch(type) ── 根据结果类型dump:
  │                   ├─ txcmdsu_dvt_txdata_dump()
  │                   ├─ txcmdsu_dvt_trig_dump()
  │                   ├─ txcmdsu_dvt_protect_dump()
  │                   └─ txcmdsu_dvt_pfm_dump()
  │
  └─ txcmdsu_dvt_init()                          [txcmdsu_dvt.c:406]
       └─ dvt_feature_register(dvt_ctrl, &txcmdsu_dvt)
            └─ DlListAdd(&dvt_ctrl->dvt_head, &entry->list)
               │  ← framework_dvt.c:118 (纯链表操作, 开源)
```

### 2.2 wrap_dvt.c 调用链

```
iwpriv ra0 set dvt=wrap-<N>-...
  │
  └─ dvt_feature_search()                        [framework_dvt.c:78]
       └─ entry->dvt_table[test_id-1](ad, wdev, cur)
            │
            ├─ wrap_dvt_1_6_basic_test(ad, wdev, arg)      [wrap_dvt.c:25]
            │    ├─ dvt_ut_seudo_sta_template_get()        ───→ [有源码②]
            │    │     [framework_dvt.c:575]  ← 开源, 填充 MAC/OUI
            │    └─ dvt_ut_seudo_sta_connect()             ───→ [有源码②]
            │         [framework_dvt.c:392]  ← 开源包装层
            │          ├─ MacTableInsertEntry()     ───→ mac_table.c (开源)
            │          ├─ wdev_do_conn_act()        ───→ wifi_sys (开源?)
            │          ├─ dvt_ut_seudo_sta_security_set()  ───→ [framework_dvt.c:266]
            │          │    ├─ WPAInstallKey()              ───→ security (开源?)
            │          │    └─ HW_ADDREMOVE_KEYTABLE()      ───→ asic (闭源?)
            │          └─ (条件编译 CONFIG_AP_SUPPORT/DOT11_HE_AX/DOT11_N_SUPPORT/DOT11_VHT_AC)
            │
            ├─ wrap_dvt_7_10_sw_rx_test(ad, wdev, arg)    [wrap_dvt.c:36]
            │    └─ dvt_ut_seudo_sta_disconnect()         ───→ [有源码②]
            │         [framework_dvt.c:566]
            │          └─ mac_entry_delete()               ───→ mac_table.c (开源)
            │
            ├─ wrap_dvt_11_15_sw_tx_test(ad, wdev, arg)   [wrap_dvt.c:43]
            │    ├─ dvt_ut_notify_wait(ad, DVT_NOTIFY_WSYS_CONNECT_EVENT)
            │    │    [framework_dvt.c:606]     ← 开源, 等待completion
            │    │     └─ RTMP_OS_WAIT_FOR_COMPLETION_TIMEOUT()
            │    └─ dvt_ut_notify_wait_threshold(ad, DVT_NOTIFY_TRAFFIC_TPUT_DETECT_EVENT,...)
            │         [framework_dvt.c:627]     ← 开源, 带阈值等待
            │
            ├─ wrap_dvt_16_24_hw_tx_test(ad, wdev, arg)   [wrap_dvt.c:75]
            │    └─ dvt_ut_wmcu_send(ad, &request)        ───→ [有源码①]
            │         feature_id  = ENUM_SYSDVT_APPS  (=0)
            │         type        = APPS_TYPE_TEST
            │         payload     = &dvt_apps_info
            │
            ├─ wrap_dvt_25_28_dynamc_txbuf_test()         [wrap_dvt.c:104] ← stub
            ├─ wrap_dvt_29_30_cr_mirror_test()            [wrap_dvt.c:110] ← stub
            ├─ wrap_dvt_31_48_peak_tput_test()            [wrap_dvt.c:116] ← stub
            ├─ wrap_dvt_49_52_reset_flow_test()           [wrap_dvt.c:122] ← stub
            ├─ wrap_dvt_53_60_dual_card_test()            [wrap_dvt.c:128] ← stub
            └─ wrap_dvt_61_64_advance_test()              [wrap_dvt.c:134] ← stub
```

---

## 三、有源码详细分析

### 边界①：`dvt_ut_wmcu_send()` → `chip_cmd_tx()` → `ops->MtCmdTx`

```
txcmdsu_dvt.c / wrap_dvt.c
  │
  └─ dvt_ut_wmcu_send(ad, &req)           [framework_dvt.c:148]  ← 开源封装
       │
       ├─ os_alloc_mem()                   ← RTMP OS 抽象层 (开源)
       ├─ AndesAllocCmdMsg()              [andes_core.h:202]    ← 开源声明
       ├─ SET_CMD_ATTR_*() macro          [mt_cmd.h:264-287]    ← 开源宏
       ├─ AndesInitCmdMsg()               [andes_core.h:203]    ← 开源声明
       ├─ AndesAppendCmdMsg()             [andes_core.h:205]    ← 开源声明
       └─ chip_cmd_tx(ad, msg)            [cmm_chip.c:52]       ← 开源包装
            │
            └─ ops->MtCmdTx(ad, msg)      [cmm_chip.h:413]      ★★★ 有源码 ★★★
                                            (函数指针, 定义不在本仓)
```

**关键结构体 `CMD_SYSDVT_CTRL_EXT_T`**（mt_cmd.h:8759）：

```
typedef struct _CMD_SYSDVT_CTRL_EXT_T {
    UINT8  ucCmdVer;                    // 版本号
    UINT8  aucPadding0[1];              // 填充
    UINT16 u2CmdLen;                    // 命令总长度
    UINT32 u4FeatureIdx;                // DVT Feature ID (0~26)
    UINT32 u4Type;                      // 测试用例类型
    UINT32 u4Lth;                       // payload 长度
    UINT8  u1cBuffer[0];               // payload (flex array)
} CMD_SYSDVT_CTRL_EXT_T;
```

**使用的 DVT Feature 枚举**（mt_cmd.h:8723）：

| Feature ID | 名称 | 用途 |
|---|---|---|
| 0 | `ENUM_SYSDVT_APPS` | wrap_dvt_16_24_hw_tx_test |
| 26 | `ENUM_SYSDVT_TXCMDSU` | txcmdsu_dvt 全部四个测试 |

**DVT 类型枚举**（txcmdsu_dvt.h:3）：

| Type ID | 名称 | 对应函数 |
|---|---|---|
| 100 | `ENUM_SYSDVT_TXCMDSU_RATE` | txcmdsu_dvt_rate() |
| 101 | `ENUM_SYSDVT_TXCMDSU_CFG` | txcmdsu_dvt_configure() |
| 200 | `ENUM_SYSDVT_TXCMD_STAT` | txcmdsu_dvt_state_get() |
| 201 | `ENUM_SYSDVT_TXCMD_TXCTRL` | txcmdsu_dvt_txctrl_get() |

### 边界②：`dvt_ut_seudo_sta_*` 系列

| 函数 | 位置 | 备注 |
|---|---|---|
| `dvt_ut_seudo_sta_template_get()` | framework_dvt.c:575 | 全部开源，仅初始化 MAC 地址和 phy_mode |
| `dvt_ut_seudo_sta_connect()` | framework_dvt.c:392 | 开源包装，但内部调用 `wdev_do_conn_act()` 可能触及闭源（wifi_sys notify 链到 FW） |
| `dvt_ut_seudo_sta_disconnect()` | framework_dvt.c:566 | 开源，`mac_entry_delete()` 开源 |
| `dvt_ut_seudo_sta_security_set()` | framework_dvt.c:266 | 开源，但 `HW_ADDREMOVE_KEYTABLE` 是 ASIC 操作（可能有源码） |

### 边界③：**MCU 命令引擎**（和andes_core.h）

框架函数如 `AndesAllocCmdMsg`, `AndesInitCmdMsg`, `AndesAppendCmdMsg` 在 `andes_core.h` 声明的，但实现**不在** `mt_wifi7` 开源树中（可能在闭源 `.o` 或 `mt_hwifi` 变体中）。

---

## 四、条件编译分支全扫描

### 4.1 txcmdsu_dvt.c — 条件编译块：**0 个**

该文件无任何 `#ifdef`/`#if` 分支。

### 4.2 wrap_dvt.c — 条件编译块：**0 个**

该文件无任何 `#ifdef`/`#if` 分支。

### 4.3 framework_dvt.c — 条件编译块：**6 个**

| 行号 | 条件 | 作用范围 | 影响 |
|---|---|---|---|
| 279 | `#ifdef CONFIG_AP_SUPPORT` | dvt_ut_seudo_sta_security_set() 内部的 AP 安全配置 | 仅 AP 模式需要设置 PMK/WPA key |
| 326 | `#ifdef DOT11_HE_AX` | dvt_ut_seudo_sta_he_template() 函数定义 | 仅在 HE (WiFi 6/6E) 编译时启用 |
| 387 | `#endif /*DOT11_HE_AX*/` | — | — |
| 432 | `#ifdef DOT11_HE_AX` | dvt_ut_seudo_sta_connect() 中 HE 模式分支 | 决定是否设置 HE 能力模板 |
| 443 | `#endif /*DOT11_HE_AX*/` | — | — |
| 471 | `#ifdef DOT11_N_SUPPORT` | dvt_ut_seudo_sta_connect() 中 HT 能力设置 | N/A |
| 495 | `#endif /* DOT11_N_SUPPORT */` | — | — |
| 497 | `#ifdef DOT11_VHT_AC` | dvt_ut_seudo_sta_connect() 中 VHT 能力设置 | N/A |
| 515 | `#endif /* DOT11_VHT_AC */` | — | — |
| 521 | `#ifdef DOT11_VHT_AC` | RTMPSetSupportMCS 调用参数 | N/A |
| 524 | `#endif` | — | — |

---

## 五、汇总表

### 5.1 调用链汇总

| 层次 | 文件 | 行数 | 开放性 | 说明 |
|---|---|---|---|---|
| **L0. 入口** | `framework_dvt.c` — `dvt_feature_search()` | 78-112 | 全部开源 | iwpriv 解析入口，分派到 feature table |
| **L1. Feature 实现** | `txcmdsu_dvt.c` | 410 | 全部开源 | 4 个测试函数，DVT_LOG + wmcu_send |
| **L1. Feature 实现** | `wrap_dvt.c` | 163 | 全部开源 | 10 个测试函数(5 stub)，多种 dvt_ut API |
| **L2. 桥接层** | `framework_dvt.c` — `dvt_ut_wmcu_send()` | 148-202 | 全部开源 | 打包 cmd_msg, 调用 chip_cmd_tx |
| **L2. 桥接层** | `framework_dvt.c` — notify/seudo/register | 106-800 | 全部开源 | 框架注册、伪造STA、通知机制 |
| **L3. MCU 引擎** | `andes_core.h` 声明 | 236 | 仅声明 | `AndesAllocCmdMsg` 等函数 **实现有源码** |
| **L3. 协议层** | `mt_cmd.h` | 10334 | 全部开源(仅定义) | `cmd_msg` / `CMD_ATTRIBUTE` / `CMD_SYSDVT_CTRL_EXT_T` |
| **L4. 硬件分发** | `cmm_chip.c` — `chip_cmd_tx()` | 52-59 | 全部开源 | 函数指针包装 |
| **L5. 芯片实现** | `ops->MtCmdTx` | — | **闭源(二进制)** | `_RTMP_CHIP_OP.MtCmdTx` 定义不在本仓 |

### 5.2 有源码列举

| 边界编号 | 边界函数/符号 | 位置 | 类型 |
|---|---|---|---|
| B1 | `ops->MtCmdTx` | `cmm_chip.h:413` — 函数指针调用 | 最终闭源 (函数指针赋值不可见) |
| B2 | `AndesAllocCmdMsg` | `andes_core.h:202` — 仅声明 | 实现闭源 (可能在 `.o`/`mt_hwifi` 中) |
| B3 | `AndesInitCmdMsg` | `andes_core.h:203` — 仅声明 | 同上 |
| B4 | `AndesAppendCmdMsg` | `andes_core.h:205` — 仅声明 | 同上 |
| B5 | `HW_ADDREMOVE_KEYTABLE` | 在 `dvt_ut_seudo_sta_security_set` 中调用 | 硬件操作宏 (有源码) |

### 5.3 类型/结构体跨层关系

```
txcmdsu_dvt.c / wrap_dvt.c
  │ 使用
  ├─ struct _RTMP_ADAPTER         ← rt_config.h → rtmp_comm.h → rtmp_def.h (开源)
  ├─ struct wifi_dev              ← rt_config.h → rtmp_comm.h (开源)
  ├─ struct dvt_wmcu_request      ← framework_dvt.h:95-103 (开源 DVT 定义)
  │    └─ struct cmd_msg *        ← mt_cmd.h:452-487 (开源定义)
  │
  └─ struct dvt_framework         ← framework_dvt.h:75-80 (开源)
       └─ struct dvt_feature_entry ← framework_dvt.h:88-93 (开源)
```

### 5.4 数据流方向

```
用户态 iwpriv
  │ 字符串参数
  ▼
dvt_feature_search()              [开源]
  │ 解析 feature_name + test_id
  ▼
txcmdsu_dvt_rate/configure/...    [开源]
  │ 填充 dvt_wmcu_request
  │   feature_id=26, type=100~201, payload=DVT_CMD_*
  ▼
dvt_ut_wmcu_send()                [开源封装]
  │ 封装 CMD_SYSDVT_CTRL_EXT_T
  │ alloc cmd_msg, 设置 attr, 填充 payload
  ▼
chip_cmd_tx()                     [开源包装]
  ▼
ops->MtCmdTx()                    ★★★ 闭源 ★★★
  │  ── 通过 PCIe/USB 发送到 Wi-Fi 芯片 (N9/CR4 MCU)
  ▼
FW (固件) 处理                    ★★★ 闭源闭源 ★★★
  │  ── 处理完成后发 Event 回 Host
  ▼
AndesRxProcessCmdMsg()            [实现有源码]
  │  ── 回调 dvt_ut_wmcu_resp()
  ▼
dvt_ut_wmcu_resp()                [开源]
  │  ── os_move_mem 拷贝到 request->resp
  ▼
txcmdsu_dvt_state_get/ctrl_get    [开源]
  └─ dump 打印结果
```

---

## 六、关键发现

1. **txcmdsu_dvt.c 和 wrap_dvt.c 本身无任何条件编译**，条件编译仅存在于 `framework_dvt.c` 的伪STA连接逻辑中。

2. **最终的有源码是 `ops->MtCmdTx` 函数指针**，其赋值在 `_RTMP_CHIP_OP` 结构体初始化中完成，但该初始化代码**不在本仓库**（可能来自 `mt_hwifi` 变体或预编译 `.o` 文件）。

3. **Andes MCU 命令引擎**（`AndesAllocCmdMsg`/`AndesInitCmdMsg`/`AndesAppendCmdMsg`）在 `andes_core.h` 中仅有声明，实现有源码——但它们本质上是对 `cmd_msg` 结构体的内存操作和链表管理，不涉及硬件。

4. **`framework_dvt.c` 是开源/闭源的关键桥接层**：它既包含开源实现（伪STA管理、通知机制、DVT框架注册），也通过 `chip_cmd_tx` 和 Andes 函数调用跨越到有源码。

5. **wrap_dvt.c 中 10 个测试函数有 5 个是 stub**（只打印arg + 返回OK），未实现真正的测试逻辑。
