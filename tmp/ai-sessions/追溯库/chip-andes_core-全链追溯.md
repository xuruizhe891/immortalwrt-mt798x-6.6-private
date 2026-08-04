# andes_core.c 全链追溯报告

## 基本信息

| 项目 | 值 |
|---|---|
| **文件路径** | `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/andes_core.c` |
| **总行数** | 1069 |
| **模块** | Andes CPU MCU 核心通信层（MediaTek SDK） |
| **编译条件** | `HWIFI_SUPPORT` / `!HWIFI_SUPPORT` 双路径 |
| **边界类型** | HIF ops → 闭源 blob；ARCH ops / CHIP ops → 闭源注册 |

---

## 一、条件编译分支全集

### 1.1 `#ifdef DBG_STARVATION` — 饿死调试（L22–50, 483–485, 580–581, 590–592, 801–804）

| 位置 | 作用 |
|---|---|
| L22–50 | `andes_starv_timeout_handle` + `andes_starv_block_init` | 
| L483–485 | `starv_dbg_put` 在 tx_done 清理 |
| L580–581 | `andes_starv_block_init` 在 `AndesCtrlInit` 中注册 |
| L590–592 | `unregister_starv_block` 在 `AndesCtrlExit` 中注销 |
| L801–804 | `starv_dbg_init` / `starv_dbg_get` 在 `_AndesSendCmdMsg` 中记录 |

### 1.2 `#ifdef WIFI_UNIFIED_COMMAND` — 统一命令格式（L61–64, 131–135, 676–681）

| 位置 | 作用 |
|---|---|
| L61–64 | `AndesAllocCmdMsgGe` 中选择 uni_cmd_header_len |
| L131–135 | `AndesInitCmdMsg` 中 `total_frag`/`frag_num`/`seq` 清 0 |
| L676–681 | `AndesDequeueAndKickOutCmdMsgs` 中选 `fill_uni_cmd_header` |

### 1.3 `#ifndef HWIFI_SUPPORT` — 非 HWIFI 路径（L304–325, 649–1005）

| 位置 | 作用 |
|---|---|
| L304–325 | `AndesGetCmdMsgSeq` 使用 ackq 遍历生成 seq |
| L649–1005 | 整个 Andes MCU 命令队列引擎：`AndesDequeueAndKickOutCmdMsgs`(L650) + `AndesWaitForCompleteTimeout`(L721) + `_AndesSendCmdMsg`(L745) |

### 1.4 `#ifdef WF_RESET_SUPPORT` — WiFi 复位（L99–102, 622–647, 730–743, 810–813, 842–844, 931–955, 975–977）

| 位置 | 作用 |
|---|---|
| L99–102 | `AndesAllocCmdMsg` 中检查 WF_RESET_IN_PROGRESS |
| L622–647 | `AndesStatusCheck` — 异常检测 + heart_beat_check |
| L730–743 | `consys_drv_type` enum + `conninfra_pwr_on/off` 声明 |
| L810–813 | `_AndesSendCmdMsg` 中 bailout 检查 |
| L842–844 | timeout 计数 |
| L931–955 | `do_wifi_reset` + `conninfra_pwr_off/on` |
| L975–977 | `FwCmdTimeoutcheckCnt` 清 0 |

### 1.5 `#ifdef ERR_RECOVERY` — 错误恢复/SER（L850–866）

| 位置 | 作用 |
|---|---|
| L850–866 | timeout 期间检查是否处于 SER 窗口期，抑制误报 dump |

### 1.6 `#ifdef WIFI_MODULE_DVT` — DVT 阻断（L791–799）

| 位置 | 作用 |
|---|---|
| L791–799 | `mdvt_block_command` 可阻断特定命令的发送 |

### 1.7 `#ifdef CONFIG_AP_SUPPORT` — AP 模式（L751–754, 911–947）

| 位置 | 作用 |
|---|---|
| L751–754 | `exp_type` 声明 |
| L911–947 | FW 状态检查 + core_dump + wifi_reset |

### 1.8 `#ifdef CONFIG_CONNINFRA_SUPPORT` — 连接基础架构电源（L731–742, 933–938）

| 位置 | 作用 |
|---|---|
| L731–742 | `consys_drv_type` enum + `conninfra_pwr_on/off` 声明 |
| L933–938 | reset 时执行 `conninfra_pwr_off` + `conninfra_pwr_on` |

### 1.9 `#ifndef WORKQUEUE_BH` — 软中断调度（L510–515）

| 位置 | 作用 |
|---|---|
| L510–515 | `AndesBhSchedule` 中 tasklet 调度方式选择 |

---

## 二、函数列表（按行号排序）

| 行号 | 函数名 | 作用 | 是否跨边界 |
|---|---|---|---|
| 22–36 | `andes_starv_timeout_handle` | 饿死调试 timeout 回调 | 否 |
| 38–49 | `andes_starv_block_init` | 注册饿死调试 block | → `register_starv_block` (OSS) |
| 52–95 | `AndesAllocCmdMsgGe` | 通用命令消息分配器 | 否（内部分配） |
| 97–105 | `AndesAllocCmdMsg` | 命令消息分配 + WF_RESET 检查 | → `hif_mcu_alloc_msg` (有源码) |
| 107–136 | `AndesInitCmdMsg` | 初始化命令消息属性 | 否 |
| 138–149 | `AndesAppendCmdMsg` | 追加数据到命令 pkt tail | 否 |
| 152–158 | `AndesAppendHeadCmdMsg` | 追加数据到命令 pkt head | 否 |
| 160–192 | `AndesFreeCmdMsg` | 释放命令消息 | 否 |
| 194–227 | `AndesForceFreeCmdMsg` | 强制释放（含 net_pkt） | 否 |
| 230–234 | `IsInbandCmdProcessing` | 占位，始终返回 FALSE | 否 |
| 237–242 | `GetCmdRspNum` | 占位，始终返回 0 | 否 |
| 244–266 | `AndesIncErrorCount` | 递增错误计数器 | 否 |
| 268–297 | `AndesGetSpinLock` | 根据队列获取对应锁 | 否 |
| 300–326 | `AndesGetCmdMsgSeq` | 生成唯一命令序号 | 否 |
| 329–333 | `_AndesQueueTailCmdMsg` | 内部：队尾入队 | 否 |
| 336–350 | `AndesQueueTailCmdMsg` | 加锁队尾入队 | 否 |
| 353–357 | `_AndesQueueHeadCmdMsg` | 内部：队首入队 | 否 |
| 360–374 | `AndesQueueHeadCmdMsg` | 加锁队首入队 | 否 |
| 376–391 | `AndesQueueLen` | 获取队列长度 | 否 |
| 393–405 | `AndesQueueInit` | 加锁初始化队列 | 否 |
| 408–414 | `_AndesUnlinkCmdMsg` | 内部：从链表摘除 | 否 |
| 417–431 | `AndesUnlinkCmdMsg` | 加锁摘除消息 | 否 |
| 434–442 | `_AndesDequeueCmdMsg` | 内部：出队 | 否 |
| 444–459 | `AndesDequeueCmdMsg` | 加锁出队 | 否 |
| 461–464 | `AndesRxProcessCmdMsg` | 处理 RX 事件 | → `hif_rx_event_process` (有源码) |
| 467–498 | `AndesCmdMsgBh` | 软中断 BH handler | 否（队列清理） |
| 500–517 | `AndesBhSchedule` | 调度 BH tasklet | 否 |
| 520–542 | `AndesCleanupCmdMsg` | 清理队列中所有消息 | 否 |
| 544–583 | `AndesCtrlInit` | MCU 控制模块初始化 | → `hif_mcu_init` (有源码) |
| 585–620 | `AndesCtrlExit` | MCU 控制模块退出 | → `hif_mcu_exit` (有源码) |
| 622–647 | `AndesStatusCheck` | 【WF_RESET】状态检测 | → `arch_ops->heart_beat_check` (有源码) |
| 650–719 | `AndesDequeueAndKickOutCmdMsgs` | 非HWIFI：出队并填充 cmd header | → `arch_ops->fill_cmd_header` / `fill_uni_cmd_header` (有源码) |
| 721–728 | `AndesWaitForCompleteTimeout` | 等待命令同步完成 | 否 |
| 745–1004 | `_AndesSendCmdMsg ← 有源码：hdev_ctrl.c:147 → 12层到 writel |
| 1007–1013 | `MtCmdSendMsg` | 通用命令发送入口 | → 见下 |
| 1020–1029 | `register_fw_cmd_notifier` | 注册 FW 命令通知器 | `EXPORT_SYMBOL` |
| 1033–1041 | `unregister_fw_cmd_notifier` | 注销 FW 命令通知器 | `EXPORT_SYMBOL` |
| 1046–1069 | `call_fw_cmd_notifieriers` | 遍历调用 FW 命令通知链 | → `mt_notify_call_chain` (OSS) |

---

## 三、调用链全景

### 3.1 命令 TX 路径（核心路径）

```
┌──────────────────────────────────────────────────────────────────────┐
│                      上层调用者（FW 命令封装函数）                      │
│        例如：cmm_fw_uni_cmd.c 中的 MtCmdXXX() 系列函数                │
└─────────────────────┬────────────────────────────────────────────────┘
                      │
                      ▼
┌─────────────────────────────────────────┐
│  chip_cmd_tx(ad, msg)                   │  cmm_chip.c:52
│  → chip_op->MtCmdTx(ad, msg)             │
└─────────────────────┬───────────────────┘
                      │
                      ▼
┌─────────────────────────────────────────┐
│  MtCmdSendMsg(ad, msg)                  │  andes_core.c:1007
│  → AndesSendCmdMsg(ad, msg)             │
└──────────┬──────────────────┬───────────┘
           │                  │
           ▼                  ▼
   ┌──────────────┐   ┌──────────────┐
   │ HWIFI 模式   │   │ 非 HWIFI 模式│
   │ hdev_ops     │   │ (PCI/USB)    │
   │ →mcu_tx()    │   │              │
   │ (有源码)        │   │              │
   └──────┬───────┘   └──────┬───────┘
          │                  │
          │                  ▼
          │           ┌────────────────────────────────┐
          │           │  _AndesSendCmdMsg(ad, msg)      │  andes_core.c:745
          │           │  【非 HWIFI 核心发送引擎】       │  (仅!HWIFI编译)
          │           │                                │
          │           │  1. AndesQueueTailCmdMsg(txq)   │  L805: 入队tx_start
          │           │  2. AndesDequeueAndKickOut...()  │  L807: 出队+填充
          │           │     ├─ AndesDequeueCmdMsg(txq)   │  L659
          │           │     ├─ arch_ops->fill_cmd_header   │  L688 → 【有源码】
          │           │     │   or fill_uni_cmd_header     │  L679 → 【有源码】
          │           │     └─ [HIF kickout]             │  【有源码】
          │           │  3. 等待响应/超时/重试            │  L816-1001
          │           │     ├─ AndesWaitForCompleteTimeout │  L820
          │           │     ├─ hif_mcu_unlink_ackq(msg)   │  L893/968 →【有源码】
          │           │     └─ AndesQueueTailCmdMsg(tx_doneq)│ L999
          │           │  4. 触发 BH: AndesBhSchedule(ad)  │  L717
          │           └────────────────────────────────┘
          │
          ▼  (两模式最终都进入 HW 发送)
  ┌─────────────────┐
  │    PCIe/USB     │
  │   HIF 寄存器   │
  │   (有源码固件)    │
  └─────────────────┘
```

### 3.2 RX 路径（FW → Host）

```
  FW 事件 → HIF 中断
       │
       ▼
  tasklet: AndesCmdMsgBh(ad)                  andes_core.c:467
       │
       ├─ 处理 rx_doneq
       │    ├─ AndesDequeueCmdMsg(ctl, &ctl->rx_doneq)
       │    ├─ AndesRxProcessCmdMsg(ad, msg)    L461
       │    │    └─ hif_rx_event_process(ad, msg)  → 【有源码】hdev_ctrl.c:2315
       │    │         └─ hif_ops->rx_event_process(ad, msg)  → 【有源码】
       │    └─ AndesFreeCmdMsg(msg)
       │
       └─ 处理 tx_doneq
            ├─ AndesDequeueCmdMsg(ctl, &ctl->tx_doneq)
            ├─ state 判断: tx_done / tx_kickout_fail / tx_timeout_fail
            └─ AndesFreeCmdMsg(msg)
```

### 3.3 初始化/退出路径

```
AndesCtrlInit(ad)                           andes_core.c:544
  ├─ 队列/spinlock/tasklet 初始化
  └─ hif_mcu_init(ad->hdev_ctrl)             → hdev_ctrl.c:2293
       └─ hif_ops->mcu_init(hdev_ctrl)       → 【有源码】

AndesCtrlExit(ad)                           andes_core.c:585
  ├─ hif_mcu_exit(ad->hdev_ctrl)             → hdev_ctrl.c:2304
  │    └─ hif_ops->mcu_exit(hdev_ctrl)       → 【有源码】
  ├─ AndesBhSchedule(ad)  (flush pending)
  ├─ tasklet_kill
  └─ AndesCleanupCmdMsg ×6 队列清理
```

---

## 四、有源码接口汇总

### 4.1 `hif_ops` 结构体（`include/hif/hif.h:39`）

| 成员 | 用途 | 调用方 | 实现方 |
|---|---|---|---|
| `mcu_init` | MCU 硬件初始化 | `hif_mcu_init` (hdev_ctrl.c) | **有源码**（wlan_hwifi） |
| `mcu_exit` | MCU 硬件退出 | `hif_mcu_exit` (hdev_ctrl.c) | **有源码** |
| `mcu_fw_init` | FW 初始化 | `hif_mcu_fw_init` (hdev_ctrl.c) | **有源码** |
| `mcu_fw_exit` | FW 退出 | `hif_mcu_fw_exit` (hdev_ctrl.c) | **有源码** |
| `mcu_alloc_msg` | 分配 HIF 命令消息 | `hif_mcu_alloc_msg` (hdev_ctrl.c) | **有源码**（有开源fallback） |
| `mcu_unlink_ackq` | 从 ack 队列摘除 | `hif_mcu_unlink_ackq` (hdev_ctrl.c) | **有源码** |
| `rx_event_process` | 处理 RX 事件 | `hif_rx_event_process` (hdev_ctrl.c) | **有源码** |
| `cmd_thread` | 命令线程 | — | **有源码** |
| `poll_txrx_empty` | 轮询 TX/RX 空 | HIF TX 路径 | **有源码** |
| `get_tx_buf` | 获取 TX 缓冲区 | HIF TX 路径 | **有源码** |

### 4.2 `_RTMP_ARCH_OP` 结构体（`include/hw_ctrl/cmm_asic.h:465`）

| 成员 | 用途 | 调用方 | 实现方 |
|---|---|---|---|
| `fill_cmd_header` | 填充 FW TX descriptor（非HWIFI） | `AndesDequeueAndKickOutCmdMsgs` L688 | **有源码** |
| `fill_uni_cmd_header` | 填充统一命令格式 FW TX descriptor | `AndesDequeueAndKickOutCmdMsgs` L679 | **有源码** |
| `heart_beat_check` | FW 心跳检测 | `AndesStatusCheck` L644 / L953 | **有源码** |

### 4.3 `_RTMP_CHIP_OP` 结构体（`include/hw_ctrl/cmm_chip.h:289`）

| 成员 | 用途 | 调用方 | 实现方 |
|---|---|---|---|
| `MtCmdTx` | 命令发送总入口 | `chip_cmd_tx` (cmm_chip.c) | `MtCmdSendMsg`（本文件L1007） |
| `do_wifi_reset` | WiFi 复位 | `_AndesSendCmdMsg` L941 | **有源码** |
| `MCUCtrlInit` | MCU 控制模块初始化（宏） | — | **有源码** |
| `MCUCtrlExit` | MCU 控制模块退出（宏） | — | **有源码** |

### 4.4 `_RTMP_CHIP_DBG` 结构体

| 成员 | 用途 | 调用方 | 实现方 |
|---|---|---|---|
| `show_cmd_timeout_info` | 命令超时调试信息 | `AndesSendCmdMsg` (hdev_ctrl.c) | **有源码** |

### 4.5 `mtk_hdev_ops` 结构体（`include/hdev_ctrl.h:54`）

| 成员 | 用途 | 调用方 | 实现方 |
|---|---|---|---|
| `mcu_tx` | HWIFI 模式的 MCU TX | `AndesSendCmdMsg` (hdev_ctrl.c:175) | **有源码**（wlan_hwifi） |

### 4.6 直接由有源码调用的导出函数

| 函数 | 用途 | 说明 |
|---|---|---|
| `_AndesSendCmdMsg` | **非HWIFI核心发送引擎** | 声明在 `andes_core.h:224`，**本文件L745**，由有源码模块直接调用 |
| `register_fw_cmd_notifier` | 注册 FW 命令通知器 | `EXPORT_SYMBOL` |
| `unregister_fw_cmd_notifier` | 注销 FW 命令通知器 | `EXPORT_SYMBOL` |

---

## 五、数据流：命令消息生命周期

```
  分配                   初始化                   填充数据
AndesAllocCmdMsg ──► AndesInitCmdMsg ──► AndesAppendCmdMsg
       │                                        │
       ▼                                        ▼
AndesAllocCmdMsgGe                 AndesAppendHeadCmdMsg
  (或 hif_mcu_alloc_msg)             (prepend header data)

                   发送                   排队          出队+填充头部
               AndesQueueTailCmdMsg ──► AndesDequeue ──► fill_cmd_header
                    (tx_start)         AndKickOut        (有源码)
                        │                                    │
                        ▼                                    ▼
               [HIF kickout → 有源码]               [arch_ops 回调]
                        │
               ┌────────┴────────┐
               ▼                  ▼
        WaitForComplete    不等待 (fire-and-forget)
               │
          ┌────┴────┐
          ▼         ▼
      超时/失败    成功
          │         │
          ▼         ▼
      重试/回收   tx_done
          │         │
          ▼         ▼
    AndesQueueHead   AndesQueueTail
    (tx_retransmit)  (tx_doneq)
                         │
                         ▼
              AndesCmdMsgBh (BH)
                    │
                    ▼
              AndesFreeCmdMsg
```

---

## 六、关键发现

### 6.1 `AndesDequeueAndKickOutCmdMsgs` 缺少显式 kickout 调用

第 650–719 行的函数名为"出队并踢出"，但其中仅填充了 cmd header（`fill_cmd_header` / `fill_uni_cmd_header`），**没有可见的 HIF 寄存器/门铃操作**。实际的 HW 踢出（ring doorbell）在 `fill_cmd_header` AndesSendCmdMsg ← 有源码：hdev_ctrl.c:147 → 12层到 writel` 调用路径中。

### 6.2 双路径路由：`AndesSendCmdMsg` vs `_AndesSendCmdMsg`

- **`AndesSendCmdMsg`**（hdev_ctrl.c:147）→ 通过 `hdev_ops->mcu_tx` 用于 **HWIFI 模式**
- **`_AndesSendCmdMsg`**（andes_core.c:745，`#ifndef HWIFI_SUPPORT`）→ 用于 **非 HWIFI 模式（PCI/USB）**，由有源码模块直接调用

两者是并行的，由编译条件决定哪个生效。

### 6.3 `fill_cmd_header` 无开源注册点

`arch_ops->fill_cmd_header` 和 `arch_ops->fill_uni_cmd_header` 仅在 `_RTMP_ARCH_OP` 中声明（`cmm_asic.h:609/611`），**没有任何开源 .c 文件对其赋值**。其注册必然发生在闭源 blob 中。

### 6.4 `_AndesSendCmdMsg` 无开源调用者

该函数声明于 `andes_core.h:224`，定义于 L745，导出符号。**没有任何开源文件调用它**，证明它被有源码模块直接链接调用。

---

## 七、队列系统

| 队列 | 方向 | 锁 | 用途 |
|---|---|---|---|
| `txq` | Host→FW | `txq_lock` | 待发送命令 |
| `rxq` | FW→Host | `rxq_lock` | 待处理 RX |
| `ackq` | Host→FW | `ackq_lock` | 正在等待响应（超时重判） |
| `kickq` | Host→FW | `kickq_lock` | 待踢出（历史用途） |
| `tx_doneq` | FW→Host | `tx_doneq_lock` | TX 完成/超时/失败 待清理 |
| `rx_doneq` | FW→Host | `rx_doneq_lock` | RX 完成待处理 |

---

## 八、错误统计

| 计数器 | 递增点 | 含义 |
|---|---|---|
| `tx_kickout_fail_count` | `AndesIncErrorCount(ctl, error_tx_kickout_fail)` | HIF 踢出失败 |
| `tx_timeout_fail_count` | `AndesIncErrorCount(ctl, error_tx_timeout_fail)` | 命令超时 |
| `rx_receive_fail_count` | `AndesIncErrorCount(ctl, error_rx_receive_fail)` | RX 接收失败 |

---

*追溯日期：2026-07-11 | 源文件：andes_core.c (1069 lines) | SDK：MediaTek mt_wifi7*
