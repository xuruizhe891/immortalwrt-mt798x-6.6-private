# 全链追溯报告：mdvt.c (DVT Module)

- **文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/dvt/mdvt.c` (442行)
- **编译开关**: `WIFI_MODULE_DVT`（全局使能，见 `config.mk:52` → `-DWIFI_MODULE_DVT`）
- **功能**: Design Verification Test (DVT) 模块——提供固件模块级测试框架，支持通过 `iwpriv` 发送测试命令到固件指定模块
- **追溯日期**: 2026-07-11

---

## 一、文件结构总览（每 100 行分段）

| 行区间 | 长度 | 内容 | 条件编译 |
|--------|------|------|----------|
| 001–032 | 32 | MediaTek 版权头、模块描述 | — |
| 032 | 1 | `#ifdef WIFI_MODULE_DVT` | **文件总闸** |
| 033–055 | 23 | `#include "rt_config.h"` + 状态宏（SET/GET MDVT_INIT/ENABLE） | — |
| 057–074 | 18 | 数据结构定义：`MDVT_BYPASS_CMD_T`、`MDVT_MODULE_UPDATE_T`、`MDVT_CTRL_T` | — |
| 076–084 | 9 | Public/Private Data 节声明（空） | — |
| 086–103 | 18 | 旁路命令表 `arMdvtBypassCmdTable[]`（9 条固件命令） | — |
| 104–105 | 2 | `u4MdvtBypassCmdTableSize` | — |
| 106–187 | 82 | 模块更新表 `arMdvtModuleUpdateTable[]`（~78 个可测模块） | — |
| 188 | 1 | `u4MdvtModuleUpdateTableSize` | — |
| 189–191 | 3 | Functions 节标题 | — |
| 193–220 | 28 | `mdvt_stop_tx_packet()` [static] | 内部 `#ifdef CONFIG_AP_SUPPORT` |
| 222–247 | 26 | `mdvt_start_tx_packet()` [static] | 内部 `#ifdef CONFIG_AP_SUPPORT` |
| 249–256 | 8 | `mdvt_get_ctrl()` [static inline] | — |
| 257–277 | 21 | `mdvt_block_command()` — 命令拦截过滤 | — |
| 278–288 | 11 | `mdvt_enable()` — 开启 DVT 模式 | — |
| 290–300 | 11 | `mdvt_disable()` — 关闭 DVT 模式 | — |
| 302–312 | 11 | `mdvt_exit()` — 反初始化 | — |
| 314–331 | 18 | `mdvt_init()` — 初始化 | — |
| 333–440 | 108 | `SetMdvtModuleParameterProc()` — iwpriv 入口 | 内部 `#ifdef WIFI_UNIFIED_COMMAND`（双分支） |
| 441 | 1 | `#endif /* WIFI_MODULE_DVT */` | — |

---

## 二、条件编译全分支阅读

### 分支 A：`WIFI_MODULE_DVT`（文件级总闸）

```
使能: config.mk:52 → -DWIFI_MODULE_DVT
作用域: 全文件 32–441 行
```

所有依赖此符号的文件：
| 文件 | 行号 | 作用 |
|------|------|------|
| `dvt/mdvt.c` | 32/441 | 全文件编译闸 |
| `include/mdvt.h` | 23/31 | 函数声明闸 |
| `include/rt_config.h` | 418–420 | `#include "mdvt.h"` |
| `include/rtmp.h` | 7402–7404 | `VOID *mdvt` 成员 |
| `include/mcu/mt_cmd.h` | 786–788 | `EXT_CMD_ID_MDVT = 0xAF` |
| `include/mcu/mt_cmd.h` | 2870–2968 | `ENUM_MDVT_MODULE_T` + `CMD_MDVT_TEST_T` |
| `include/hw_ctrl/cmm_fw_uni_cmd.h` | 8947–8949 | `UniCmdMDVT()` 声明 |
| `common/rtmp_init_inf.c` | 513–515 | `mdvt_init(pAd)` 调用 |
| `common/rtmp_init_inf.c` | 1031–1033 | `mdvt_exit(pAd)` 调用 |
| `chip/mcu/andes_core.c` | 791–798 | `mdvt_block_command()` 调用 |
| `ap/ap_cfg.c` | 2376–2378 | `{"mdvt", SetMdvtModuleParameterProc}` 注册 |
| `chip/mcu/cmm_fw_uni_cmd.c` | 12520–12585 | `UniCmdMDVT()` 实现 |

### 分支 B：`CONFIG_AP_SUPPORT`（mdvt_stop/start_tx_packet 内部）

```
路径 1: mdvt_stop_tx_packet() L195–216
路径 2: mdvt_start_tx_packet() L224–246
影响: AP 多 BSSID 接口的 stop/start 队列及 APStop/APStartUp 调用
```

### 分支 C：`WIFI_UNIFIED_COMMAND`（SetMdvtModuleParameterProc 内部）

```
路径: L344–347 (变量声明), L373–387 (执行分支), L1296–1304 (hwifi_mcu_tx 内)
```

**三个影响点：**

1. **L344–347**: 声明 `RTMP_CHIP_CAP *cap` 和 `CHAR *cap_str`——仅在 Unified Command 模式下使用 `hc_get_chip_cap()` 获取芯片能力，并多解析一个 `capId` 参数

2. **L373–387**: **核心双分支路由**
   - **统一命令路径**（`cap->uni_cmd_support` 为真）：
     - `UniCmdMDVT(pAd, moduleId, testCaseIdx, capId)` → 构建 TLV 格式的 `UNI_CMD_ID_DVT` 命令
   - **Legacy 命令路径**（缺省）：
     - `AndesAllocCmdMsg()` → `AndesInitCmdMsg()` → `AndesAppendCmdMsg()` → `AndesSendCmdMsg()`
     - 命令类型: `EXT_CID` + `EXT_CMD_ID_MDVT`
     - 命令结构: `CMD_MDVT_TEST_T`（ucTestMode=MDVT_FW_TEST, u2TestModule, u2TestCaseIdx）

3. **L1296–1304**: `hwifi_mcu_tx()` 中填充 `mcu_msg.uni_cmd` 和 `frag_num` 字段——影响最终硬件发送路径

### 分支 D：`CFG_BIG_ENDIAN`（仅 UniCmdMDVT 内部，cmm_fw_uni_cmd.c:12569–12572）

```
ifdef CFG_BIG_ENDIAN:
  UniCmdMDVTSetPara.u2Tag/u2Length = cpu2le16(...)
```

---

## 三、函数调用链（入口 → 有源码）

### 3.1 调用链总图

```
┌─────────────────────────────────────────────────────────────────────┐
│                        ENTRY POINTS                                 │
└─────────────────────────────────────────────────────────────────────┘
         │                                    │
         ▼                                    ▼
   [A] Driver Init/Deinit              [B] iwpriv Command
   rtmp_init_inf.c                     ap_cfg.c → priv_cmd_tab[]
   │                                   {"mdvt", SetMdvtModuleParameterProc}
   ├── init(513): mdvt_init()          │
   │   → os_alloc_mem()                ├── mdvt_disable()
   │   → os_zero_mem()                 │   → mdvt_start_tx_packet()
   │   → SET_MDVT_INIT()               │
   └── deinit(1031): mdvt_exit()       ├── mdvt_enable()
       → mdvt_get_ctrl()               │   → mdvt_stop_tx_packet()
       → SET_MDVT_DEINIT()             │
       → os_free_mem()                 ├── Branch 1: WIFI_UNIFIED_COMMAND
                                       │   → UniCmdMDVT()
                                       │     → UniCmdCheckInitReady()
                                       │     → AndesAllocUniCmdMsg()
                                       │     → AndesInitCmdMsg()
                                       │     → AndesAppendCmdMsg() [TLV]
                                       │     → chip_cmd_tx()
                                       │
                                       └── Branch 2: Legacy
                                           → AndesAllocCmdMsg()
                                           → AndesInitCmdMsg()
                                           → AndesAppendCmdMsg()
                                           → AndesSendCmdMsg()

         ┌────────────────────────────────────────────┐
         │           [C] Command Filter               │
         │   andes_core.c:_AndesSendCmdMsg()          │
         │   → L791: mdvt_block_command()             │
         │     → bypass table lookup                  │
         └────────────────────────────────────────────┘
                                       │
                                       ▼
                         ┌─────────────────────────┐
                         │    AndesSendCmdMsg()     │
                         │   hdev_ctrl.c:147        │
                         │   → hdev_ops→mcu_tx()   │
                         └──────────┬──────────────┘
                                    │
                                    ▼
                         ┌─────────────────────────┐
                         │    hwifi_mcu_tx()        │
                         │   hwifi_main.c:1269      │
                         │                          │
                         │   构造 mtk_mac_mcu_msg    │
                         │   {cmd, ext_cmd, data,   │
                         │    len, is_wait, action, │
                         │    ack, uni_cmd, ...}    │
                         │                          │
                         │ → WLAN_HOOK_CALL()       │
                         │                          │
                         │ → mac_dev→ops→mcu_tx()   │
                         └──────────┬──────────────┘
                                    │
                                    ▼
                    ╔═══════════════════════════════╗
                    ║    CLOSED-SOURCE BOUNDARY     ║
                    ║   mac_dev→ops→mcu_tx()        ║
                    ║   (Linux kernel MTK WiFi MAC   ║
                    ║    layer ops → firmware IPC)   ║
                    ╚═══════════════════════════════╝
```

### 3.2 详细垂直追溯

#### A 入口：驱动生命周期

```
文件: common/rtmp_init_inf.c
函数: rt_ioctl() / RTMPFreeAdapter() 内部
  ↓
L513-515:  |  mdvt_init(pAd)     ← 在 AsicSetMacTxRx 之后, rtmp_ap_init 之前
L1031-1033: |  mdvt_exit(pAd)    ← 在 HwCtrlExit 之后
```

`mdvt_init()` 内部链：
```
mdvt_init(ad)
  → os_alloc_mem(ad, &ad->mdvt, sizeof(MDVT_CTRL_T))    ← OS mem
  → os_zero_mem(pmdvt, sizeof(MDVT_CTRL_T))              ← OS mem
  → SET_MDVT_INIT(pmdvt)                                  → pmdvt->init = TRUE
  → return 0
```

`mdvt_exit()` 内部链：
```
mdvt_exit(ad)
  → mdvt_get_ctrl(ad)                                    ← ad->mdvt
  → SET_MDVT_DEINIT(pmdvt)                                → pmdvt->init = FALSE
  → os_free_mem(pmdvt)                                    ← OS mem
  → ad->mdvt = NULL
```

#### B 入口：iwpriv 控制路径

```
文件: ap/ap_cfg.c L2377
注册: {"mdvt", SetMdvtModuleParameterProc}
调用: iwpriv ra0 set mdvt=<module>-<value>[-<capId>]
```

`SetMdvtModuleParameterProc()` 内部链：

```
SetMdvtModuleParameterProc(pAd, arg)
  │
  ├─ [arg == "show"] → 打印所有模块名称, return
  │
  ├─ [arg == "disable"] → mdvt_disable(pAd), return
  │   └→ mdvt_get_ctrl() → SET_MDVT_DISABLE() → mdvt_start_tx_packet()
  │
  ├─ [arg matches module name in table] →
  │   if not enabled → mdvt_enable(pAd)
  │   │   └→ mdvt_get_ctrl() → mdvt_stop_tx_packet() → SET_MDVT_ENABLE()
  │   │
  │   ├── IF (WIFI_UNIFIED_COMMAND && cap->uni_cmd_support)
  │   │   └→ UniCmdMDVT(pAd, eModuleId, testCaseIdx, capId)
  │   │       ├→ UniCmdCheckInitReady(pAd)          ← 检查固件就绪
  │   │       ├→ AndesAllocUniCmdMsg(pAd, size)     ← 分配统一命令消息
  │   │       ├→ AndesInitCmdMsg(msg, attr)         ← 初始化属性
  │   │       │   type=UNI_CMD_ID_DVT(0x29),
  │   │       │   dest=HOST2N9,
  │   │       │   flags=INIT_LEN_VAR_UNI_CMD_SET_AND_WAIT_RETRY_RSP,
  │   │       │   rsp_handler=UniCmdResultRsp
  │   │       ├→ AndesAppendCmdMsg(msg, &UniCmdDVT, sizeof)    ← 通用头部
  │   │       │   UniCmdDVT.ucTestType = UNI_CMD_MODULE_DVT(0)
  │   │       ├→ AndesAppendCmdMsg(msg, &UniCmdMDVTSetPara, sz) ← TLV 参数
  │   │       │   Tag=UNI_CMD_MDVT_SET_PARA(0)
  │   │       │   u2ModuleId, u2CaseId, u1CapId
  │   │       └→ chip_cmd_tx(pAd, msg)
  │   │           └── [见下方 X. 统一发送路径]
  │   │
  │   └── ELSE (Legacy)
  │       ├→ AndesAllocCmdMsg(pAd, sizeof(CMD_MDVT_TEST_T))
  │       ├→ AndesInitCmdMsg(msg, attr)
  │       │   type=EXT_CID,
  │       │   ext_type=EXT_CMD_ID_MDVT(0xAF),
  │       │   dest=HOST2N9,
  │       │   flags=INIT_CMD_SET_AND_RETRY
  │       ├→ CmdMdvtModuleUpdate.ucTestMode = MDVT_FW_TEST(1)
  │       ├→ CmdMdvtModuleUpdate.u2TestModule = eModuleId
  │       ├→ CmdMdvtModuleUpdate.u2TestCaseIdx = parsed_value
  │       ├→ AndesAppendCmdMsg(msg, &CmdMdvtModuleUpdate, sizeof)
  │       └→ AndesSendCmdMsg(pAd, msg)
  │           └── [见下方 X. 统一发送路径]
  │
  └─ [no match] → goto show → 打印帮助
```

#### C 入口：命令拦截过滤器

```
文件: chip/mcu/andes_core.c L745  _AndesSendCmdMsg()
↓ 在发送任意 in-band 命令之前
L791-798:
  if (mdvt_block_command(ad, msg) == TRUE)
    → 打印 MDVT Block 日志
    → AndesForceFreeCmdMsg(msg)
    → return NDIS_STATUS_FAILURE
```

`mdvt_block_command()` 内部链：
```
mdvt_block_command(ad, msg)
  → mdvt_get_ctrl(ad)
  → if (enable == FALSE) → return FALSE (不拦截)
  → for 遍历 arMdvtBypassCmdTable[]
    → 匹配 msg->attr.type + ext_type
    → 匹配到则 return FALSE (放行)
  → return TRUE (拦截)
```

**旁路命令表**（9 条，确保 DVT 测试期间必要命令仍可通行）：
| 类型 (type) | 扩展类型 (ext_type) | 用途 |
|-------------|---------------------|------|
| `EXT_CID` | `EXT_CMD_ID_MDVT` (0xAF) | DVT 测试命令本身 |
| `MT_TARGET_ADDRESS_LEN_REQ` | 0 | 固件目标地址长度请求 |
| `MT_FW_START_REQ` | 0 | 固件启动 |
| `CMD_ID_NIC_POWER_CTRL` | 0 | NIC 电源控制 |
| `MT_PATCH_START_REQ` | 0 | Patch 下载开始 |
| `MT_PATCH_FINISH_REQ` | 0 | Patch 下载完成 |
| `MT_PATCH_SEM_CONTROL` | 0 | Patch 信号量控制 |
| `INIT_CMD_ID_CR4` | 0 | CR4 协处理器初始化 |
| `MT_FW_SCATTER` | 0 | 固件分散加载 |

#### X. 统一发送路径（两分支汇聚点）

```
chip_cmd_tx(ad, msg)                        ← hw_ctrl/cmm_chip.c:52
  → ops = hc_get_chip_ops(ad->hdev_ctrl)
  → ops->MtCmdTx(ad, msg)                  ← 函数指针调用

MtCmdTx 注册点（3处）:
  ├─ chip/mt7992/mt7992.c:13166 → MtCmdSendMsg
  ├─ chip/mt7990/mt7990.c:12267 → MtCmdSendMsg
  └─ chip/mcu/mcu.c:50          → AndesSendCmdMsg (generic fallback)

MtCmdSendMsg(ad, msg)                       ← andes_core.c:1007
  → return AndesSendCmdMsg(ad, msg)         ← 委托到 hdev_ctrl.c

AndesSendCmdMsg(ad, msg)                    ← hw_ctrl/hdev_ctrl.c:147
  ├─ [ERR_RECOVERY] IsStopingPdma() check
  ├─ in_interrupt() check
  ├─ RTMP_TEST_FLAG(ad, fRTMP_ADAPTER_...) check
  └─ ctrl->hdev_ops->mcu_tx(ad, msg)
     └─ hwifi_mcu_tx(ad, msg)              ← hw_ctrl/hwifi_main.c:1269

hwifi_mcu_tx(ad, msg)                       ← hw_ctrl/hwifi_main.c:1269
  ├─ 填充 mtk_mac_mcu_msg:
  │   cmd = attr->type
  │   ext_cmd = attr->ext_type
  │   data = skb->data
  │   len = skb->len
  │   is_wait = IS_CMD_MSG_NEED_SYNC_WITH_FW_FLAG_SET(msg)
  │   action = IS_CMD_ATTR_SET_QUERY_FLAG_SET(msg) ? MAC_MCU_ACT_SET : MAC_MCU_ACT_QUERY
  │   ack = (need_rsp && !no_ack) ? TRUE : FALSE
  │   [WIFI_UNIFIED_COMMAND] uni_cmd = IS_CMD_MSG_UNI_CMD_FLAG_SET(msg)
  │   timeout = MCU_CMD_TIMEOUT (或特殊)
  │   dest = mcu_dest_trans(attr->mcu_dest)
  ├─ WLAN_HOOK_CALL(WLAN_HOOK_TX_CMD_TO_HWIFI, ad, &mcu_msg)  ← hook 点
  └─ ★ mac_dev->ops->mcu_tx(&mac_dev->hw, &mcu_msg)           ← 有源码 ★
```

---

## 四、有源码分析

### 4.1 外部符号依赖清单

| 分类 | 符号名 | 定义位置 | 性质 |
|------|--------|----------|------|
| **类型** | `UINT_8`, `UINT8`, `UINT16`, `INT`, `VOID`, `BOOLEAN`, `UCHAR`, `ULONG` | `rt_config.h`→OS 抽象层 | OSS |
| **类型** | `struct _RTMP_ADAPTER`, `PRTMP_ADAPTER`, `RTMP_STRING` | `rt_config.h`→`rtmp.h` | OSS |
| **类型** | `struct cmd_msg`, `struct _CMD_ATTRIBUTE` | `rt_config.h`→`mcu.h` | OSS |
| **类型** | `ENUM_MDVT_MODULE_T`, `CMD_MDVT_TEST_T` | `include/mcu/mt_cmd.h:2871–2967` | OSS |
| **类型** | `UNI_CMD_DVT_CONFIG_T`, `UNI_CMD_MDVT_SET_PARA_T` | `include/hw_ctrl/cmm_fw_uni_cmd.h:4378–4412` | OSS |
| **类型** | `BSS_STRUCT` | `rt_config.h`→AP 头 | OSS |
| **类型** | `RTMP_CHIP_CAP` | `hw_ctrl` 层 | OSS |
| **结构成员** | `ad->mdvt` (VOID*) | `include/rtmp.h:7403` | OSS |
| **常量** | `EXT_CID`, `EXT_CMD_ID_MDVT` (0xAF) | `include/mcu/mt_cmd.h:787` | OSS |
| **常量** | `UNI_CMD_ID_DVT` (0x29) | `include/hw_ctrl/cmm_fw_uni_cmd.h:154` | OSS |
| **常量** | `UNI_CMD_MODULE_DVT` (0) | `include/hw_ctrl/cmm_fw_uni_cmd.h:4394` | OSS |
| **常量** | `HOST2N9`, `INIT_CMD_SET_AND_RETRY` | MCU 定义 | OSS |
| **常量** | 固件命令 ID（FW_START, NIC_POWER_CTRL 等） | MCU 定义 | OSS |
| **常量** | `TRUE`, `FALSE`, `MAIN_MBSSID`, `FIRST_MBSSID` | 标准/AP 宏 | OSS |
| **OS 抽象** | `os_alloc_mem()`, `os_free_mem()`, `os_zero_mem()` | OS 抽象层 | OSS |
| **OS 抽象** | `os_str_tol()`, `strsep()`, `strcmp()` | 标准 C + MTK 封装 | OSS |
| **OS 抽象** | `MTWF_DBG()`, `MTWF_PRINT()` | Debug 抽象 | OSS |
| **OS 抽象** | `RTMP_SET_FLAG()`, `RTMP_CLEAR_FLAG()`, `RTMP_TEST_FLAG()` | Flag 操作 | OSS |
| **OS 抽象** | `RTMPCancelTimer()`, `RTMPSetTimer()` | Timer 抽象 | OSS |
| **OS 抽象** | `RTMP_OS_NETDEV_STOP_QUEUE()`, `RTMP_OS_NETDEV_START_QUEUE()` | 网络队列 | OSS |
| **AP** | `APStop()`, `APStartUp()` | AP 模块 | OSS |
| **MCU 消息** | `AndesAllocCmdMsg()`, `AndesAllocUniCmdMsg()` | `andes_core.c` / `mcu.c` | OSS |
| **MCU 消息** | `AndesInitCmdMsg()`, `AndesAppendCmdMsg()`, `AndesSendCmdMsg()` | `andes_core.c` / `hdev_ctrl.c` | OSS |
| **MCU 消息** | `AndesForceFreeCmdMsg()`, `AndesFreeCmdMsg()` | `andes_core.c` | OSS |
| **统一命令** | `UniCmdMDVT()`, `UniCmdCheckInitReady()` | `cmm_fw_uni_cmd.c` | OSS |
| **统一命令** | `hc_get_chip_cap()`, `chip_cmd_tx()` | `hw_ctrl/cmm_chip.c` | OSS |
| **统一命令** | `UniCmdResultRsp()` | `cmm_fw_uni_cmd.c` | OSS |
| **硬件层** | `mcu_dest_trans()` | `andes_core.c` | OSS |
| **硬件层** | `WLAN_HOOK_CALL(WLAN_HOOK_TX_CMD_TO_HWIFI, ...)` | Hook 框架 | OSS |
| **═══ 边界 ═══** | `mac_dev->ops->mcu_tx()` | **Linux kernel MTK WiFi MAC ops** | **有源码** |

### 4.2 有源码界定

```
开放源代码层 (Open Source)                         闭源层 (Proprietary)
─────────────────────────────                     ───────────────
mdvt.c (DVT 测试框架)                                │
  ↓                                                  │
AndesCmdMsg / AndesSendCmdMsg                        │
  ↓                                                  │
hw_ctrl/hdev_ctrl.c (状态检查)                       │
  ↓                                                  │
hw_ctrl/hwifi_main.c (填充 mtk_mac_mcu_msg)          │
  ↓                                                  │
mac_dev->ops->mcu_tx(&mac_dev->hw, &mcu_msg) ───────→ [MTK WiFi MAC 层内核驱]
                                                       ↓
                                                     firmware IPC (D2/D3 共享内存)
                                                       ↓
                                                     Wifi 固件 (N9/CR4)
```

**有源码点**：`mac_dev->ops->mcu_tx()` 是 `struct mtk_mac_ops` 中的函数指针，由 MTK 闭源内核模块（`mt7988_wmac.ko` 或等效）注册。该函数负责将 `mtk_mac_mcu_msg` 通过硬件 IPC 机制（D2 或 D3 引擎、共享内存、中断）发送到 Wifi 固件。

---

## 五、全表汇总

### 5.1 函数清单

| 函数名 | 行号 | 可见性 | 参数 | 返回值 | 功能简述 |
|--------|------|--------|------|--------|----------|
| `mdvt_stop_tx_packet` | 193 | static void | `struct _RTMP_ADAPTER *ad` | — | 停止 TX 队列、停止 AP、取消周期定时器、设置停止发包标志 |
| `mdvt_start_tx_packet` | 222 | static void | `struct _RTMP_ADAPTER *ad` | — | 清除停止标志、启动 AP、恢复定时器、启动 TX 队列 |
| `mdvt_get_ctrl` | 249 | static inline | `struct _RTMP_ADAPTER *ad` | `P_MDVT_CTRL_T` | 获取 `ad->mdvt` 指针（NULL 安全） |
| `mdvt_block_command` | 257 | BOOLEAN | `ad, struct cmd_msg *msg` | TRUE/FALSE | DVT 模式下检查命令是否应拦截（查旁路表） |
| `mdvt_enable` | 278 | void | `struct _RTMP_ADAPTER *ad` | — | 启用 DVT 模式（必须有 init 且未 enable），停止 TX |
| `mdvt_disable` | 290 | void | `struct _RTMP_ADAPTER *ad` | — | 禁用 DVT 模式（必须有 init 且已 enable），恢复 TX |
| `mdvt_exit` | 302 | VOID | `struct _RTMP_ADAPTER *ad` | — | 反初始化：置 deinit 标志、释放内存、指针置空 |
| `mdvt_init` | 314 | INT | `struct _RTMP_ADAPTER *ad` | 0/FALSE | 初始化：分配/清零 `MDVT_CTRL_T`、置 init 标志 |
| `SetMdvtModuleParameterProc` | 333 | INT | `PRTMP_ADAPTER pAd, RTMP_STRING *arg` | TRUE | iwpriv 入口：解析 "module-value-capId"，路由到 UniCmdMDVT 或 Legacy Andes 命令 |

### 5.2 外部数据结构清单

| 类型 | 定义位置 | 用途 |
|------|----------|------|
| `MDVT_BYPASS_CMD_T` | mdvt.c:61 | 旁路命令表条目 `{ucCmdID, ucExtCmdID}` |
| `MDVT_MODULE_UPDATE_T` | mdvt.c:66 | 模块更新表条目 `{eModuleId, pucParserStr}` |
| `MDVT_CTRL_T` | mdvt.c:71 | DVT 控制结构 `{init, enable}` |
| `ENUM_MDVT_MODULE_T` | mt_cmd.h:2871 | ~80 个可测模块枚举（WFARB~UMAC_CFG, MAX） |
| `CMD_MDVT_TEST_T` | mt_cmd.h:2962 | Legacy 测试命令 `{ucTestMode, u2TestModule, u2TestCaseIdx}` |
| `UNI_CMD_DVT_CONFIG_T` | cmm_fw_uni_cmd.h:4378 | 统一 DVT 命令 `{ucTestType, aucTlvBuffer[]}` |
| `UNI_CMD_MDVT_SET_PARA_T` | cmm_fw_uni_cmd.h:4405 | MDVT 参数 TLV `{u2Tag, u2Length, u2ModuleId, u2CaseId, u1CapId}` |

### 5.3 条件编译交叉表

| 条件符号 | mdvt.c 内影响行 | 外部文件影响 | 默认状态 |
|----------|----------------|-------------|----------|
| `WIFI_MODULE_DVT` | 32–441（全文件） | 7 个文件，~15 处 | **ON**（config.mk:52） |
| `CONFIG_AP_SUPPORT` | L195, L203, L224, L233 | 内核配置 | 通常 ON |
| `WIFI_UNIFIED_COMMAND` | L344, L373, L387 | 多文件 | **ON**（config.mk:54 附近） |
| `CFG_BIG_ENDIAN` | —（在 cmm_fw_uni_cmd.c 内） | — | OFF（ARM LE） |

### 5.4 DVT 模块状态机

```
                     ┌──────────────┐
                     │  NOT INIT    │
                     │  init=FALSE  │
                     │  enable=FALSE│
                     └──────┬───────┘
                            │ mdvt_init()
                            ▼
                     ┌──────────────┐
                     │  INIT'D      │
                     │  init=TRUE   │
                     │  enable=FALSE│
                     └──────┬───────┘
                            │ SetMdvtModuleParameterProc()
                            │ 遇到有效模块参数
                            ▼
                     ┌──────────────┐
                     │  ENABLED     │◄──── mdvt_enable()
                     │  init=TRUE   │       → stop TX
                     │  enable=TRUE │       → SET_MDVT_ENABLE
                     └──────┬───────┘
                            │ mdvt_disable()
                            ▼
                     ┌──────────────┐
                     │  INIT'D      │
                     │  init=TRUE   │
                     │  enable=FALSE│
                     └──────┬───────┘
                            │ mdvt_exit()
                            ▼
                     ┌──────────────┐
                     │  DEINIT'D    │
                     │  memory freed│
                     └──────────────┘
```

### 5.5 关键数据流

```
iwpriv ra0 set mdvt=agg-5-0
  │
  ├─ set_str="agg", set_val="5", cap_str="0"
  ├─ arMdvtModuleUpdateTable[i] → MDVT_MODULE_AGG (ID=1)
  │
  ├─ [WIFI_UNIFIED_COMMAND path]:
  │   UniCmdMDVT(pAd, MDVT_MODULE_AGG, 5, 0)
  │   → 构建 UNI_CMD_ID_DVT(0x29) 命令
  │   → TLV: UNI_CMD_MDVT_SET_PARA {tag=0, len=12, mod=1, case=5, cap=0}
  │   → chip_cmd_tx() → ... → mac_dev->ops->mcu_tx() → FW
  │
  └─ [Legacy path]:
      AndesAllocCmdMsg(pAd, sizeof(CMD_MDVT_TEST_T))
      → CMD_MDVT_TEST_T {ucTestMode=1(MT_FW_TEST),
                          u2TestModule=1(MDVT_MODULE_AGG),
                          u2TestCaseIdx=5}
      → EXT_CID(0x9C) + EXT_CMD_ID_MDVT(0xAF)
      → AndesSendCmdMsg() → ... → mac_dev->ops->mcu_tx() → FW
```

---

## 六、关键结论

1. **文件整体**：`mdvt.c` 是 MediaTek WiFi 驱动的 DVT（Design Verification Test）模块，提供 `iwpriv` 用户接口，发送测试命令到固件指定模块（AGG、DMA、TXBF、SEC 等~80 个模块）。全文件受 `WIFI_MODULE_DVT` 控制。

2. **架构模式**：双路径设计——
   - **Unified Command 路径**（`WIFI_UNIFIED_COMMAND` + `cap->uni_cmd_support`）：使用 `UNI_CMD_ID_DVT`（0x29）协议，TLV 格式 `UNI_CMD_MDVT_SET_PARA_T`，支持 capId 参数，有超时/重试/响应处理
   - **Legacy 路径**：使用 `EXT_CID` + `EXT_CMD_ID_MDVT`（0xAF），简单结构 `CMD_MDVT_TEST_T`，无响应处理

3. **命令过滤机制**：`_AndesSendCmdMsg()` 入口处的 `mdvt_block_command()` 是全局 in-band 命令过滤器——DVT 启用时，所有非旁路表中的命令被拦截（仅放行固件下载/启动等 9 条关键命令）。这是 DVT 隔离测试环境的实现基础。

4. **有源码**：`mac_dev->ops->mcu_tx(&mac_dev->hw, &mcu_msg)`。在此之上的所有代码（~6 层函数调用栈深、十几个源文件）均属于 OpenWrt 开源仓库。边界以下是 MTK 闭源 WiFi MAC 层内核驱动，负责通过硬件 IPC 将命令投递到固件。

5. **bypass 表的作用**：确保 DVT 测试开启后，固件下载（patch/fw scatter）、电源管理和 DVT 自身的命令仍然可以通行——否则固件将无法接收测试指令。
