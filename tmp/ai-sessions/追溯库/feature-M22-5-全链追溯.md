# 全链追溯报告：`ps.c` — Power Save 模块

## 基本信息

| 属性 | 值 |
|---|---|
| 文件路径 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/ps/ps.c` |
| **镜像副本** | `package/mtk/drivers/mt_hwifi/src/mt_wifi/feature/ps/ps.c`（内容完全一致） |
| 总行数 | 200 |
| 包含头文件 | 仅 `#include "rt_config.h"` |
| 依赖头文件链 | `rt_config.h` → `rtmp_comm.h` / `rtmp_def.h` / `rtmp_chip.h` / `rtmp_timer.h` / `wlan_tr.h` / `mlme.h` / `rtmp.h` / `hdev_ctrl.h` / `qm.h` / `mgmt_entrytb.h` / `hw_ctrl.h` / …（~460 行，覆盖全驱动声明） |
| 模块分类 | `feature/ps` — Power Save 功能模块 |

---

## 函数 1：`RtmpCleanupPsQueue`（L33–52）

### 无条件编译

```c
VOID RtmpCleanupPsQueue(RTMP_ADAPTER *pAd, struct _QUEUE_HEADER *pQueue)
```

### 向上调用链（Callers）

**直接调用者：** 宏 `UAPSD_MR_ENTRY_RESET`  
**文件：** `include/uapsd.h:206–224`

```
UAPSD_MR_ENTRY_RESET(__pAd, __pEntry)
  └─ for (__IdAc = 0; __IdAc < WMM_NUM_OF_AC; __IdAc++)
       └─ RtmpCleanupPsQueue(__pAd, &__pSta->UAPSDQueue[__IdAc])
```

**宏的调用者**（散布在所有 STA 删除/UAPSD 重置路径中）：
- `ap/ap.c`, `ap/ap_mlme.c`, `ap/ap_cfg.c` — AP 侧因扣减关联 STA 触发
- `common/cmm_data.c` — 数据面 cleanup
- `common/mgmt/mgmt_entrytb.c` — entry table 管理
- `sta/sta_data.c`, `sta/sta.c` — STA 侧 cleanup
- `hw_ctrl/hdev_ctrl.c` — hdev 层
- 以及 `feature/ps/uapsd.c` 中 UAPSD 相关路径

### 向下调用链（Callees）

```
RtmpCleanupPsQueue
  ├─ MTWF_DBG()          → debug 宏，条件编译
  ├─ RemoveHeadQueue()    → 宏（qm.h:137 或 wlan_tr.h:49）
  │     └─ 操作 QUEUE_HEADER 链表
  ├─ QUEUE_ENTRY_TO_PACKET() → OS 宏
  │     └─ rt_linux.h:902   → (PNDIS_PACKET)(pEntry)
  │     └─ rt_drv.h:413     → (驱动层)
  │     └─ rt_none.h:1050   → (无OS)
  └─ RELEASE_NDIS_PACKET() → OS 宏
        └─ rt_linux.h:915   → RTMPFreeNdisPacket()
              └─ os/linux/rt_linux.c:473  🔓 **开源边界**
```

### 条件编译
- 无直接条件编译（始终编译）
- 但 `QUEUE_ENTRY_TO_PACKET` 和 `RELEASE_NDIS_PACKET` 依 OS 层选择不同实现
- `RTMPFreeNdisPacket` 在 `CONFIG_STA_SUPPORT` / `CONFIG_AP_SUPPORT` 下均有定义

---

## 函数 2：`RtmpHandleRxPsPoll`（L63–69）

### 无条件编译

```c
VOID RtmpHandleRxPsPoll(RTMP_ADAPTER *pAd, UCHAR *pAddr, USHORT wcid, BOOLEAN isActive)
```

### 向上调用链

**直接调用者：** `common/cmm_data.c:4218`  
**函数：** `dev_rx_ctrl_frm()` — 管理帧接收分发

```
dev_rx_ctrl_frm()  ← 数据路径入口（RX interrupt handler）
  └─ case SUBTYPE_PS_POLL:
       └─ [MT_MAC 条件块]
            └─ pEntry = entry_get(pAd, pRxBlk->wcid)
            └─ if (pEntry->Aid == Aid)
                 └─ RtmpHandleRxPsPoll(pAd, pAddr, pRxBlk->wcid, FALSE)
```

`dev_rx_ctrl_frm` 的调用者：
- `cmm_data.c` → `dev_rx_802_11_data_frm` / `dev_rx_802_11_mgmt_frm`
- OS 层 RX 中断 → `rt_main_dev.c` / `mt_data.c` / NAPI poll

### 函数体逻辑

```c
cap = hc_get_chip_cap(pAd->hdev_ctrl);
if (cap->APPSMode == APPS_MODE2)
    return;    // 由 FW 处理 PS-Poll，驱动端直接返回
```

### 向下调用链

```
RtmpHandleRxPsPoll
  └─ hc_get_chip_cap()   → hw_ctrl/hdev_ctrl.c:1636  🔓 开源
       └─ (struct hdev_ctrl 的公开 inline 函数)
            └─ 返回 &ph_dev->chip_cap
```

**关闭边界：** `physical_dev->chip_cap` 的初始化在具体芯片文件（`mt7992.c`、`mt7990.c`）中完成，这些文件是封闭的（有源码 提供）。

---

## 函数 3：`RtmpPsIndicate`（L78–104）

### 无条件编译

```c
BOOLEAN RtmpPsIndicate(RTMP_ADAPTER *pAd, UCHAR *pAddr, UINT16 wcid, UCHAR Psm)
```

### 向上调用链

**三个直接调用者：**

| 调用者 | 文件:行号 | 触发条件 |
|---|---|---|
| **AP 数据帧接收** | `ap/ap_data.c:5222` | 每个来自 client 的 Data/Null 帧解析 PwrMgmt bit |
| **STA 数据帧接收** | `sta/sta_data.c:2290` | 每个来自 AP 的帧解析 PwrMgmt bit |
| **FW 事件：单 STA PS 同步** | `chip/mcu/cmm_fw_uni_event.c:866` | FW 上报 `UNI_EVENT_PS_SYNC`（FW 接管 APPS_MODE2 时） |
| **FW 事件：多 STA PS 同步** | `chip/mcu/cmm_fw_uni_event.c:939` | FW 上报 `UNI_EVENT_MULTI_PS_EVENT` |

**AP 侧调用链示例（ap_data.c）：**

```
⚡ HW RX IRQ
  └─ dev_rx_mgmt_frm() / dev_rx_data_frm()
       └─ ap_data.c: RxIndicateFrame()
            └─ 提取 FC.PwrMgmt
                 └─ RtmpPsIndicate(pAd, pRxBlk->Addr2, pRxBlk->wcid, FC->PwrMgmt)
```

**FW 事件调用链示例（cmm_fw_uni_event.c）：**

```
FW 处理 PS-Poll/PS transition
  └─ 通过 MCU 接口发送 UNI_EVENT 给 host
       └─ UniEventPSSyncProc()          :866
       └─ UniEventMultiClientPSInfoProc() :939
            └─ RtmpPsIndicate(pAd, pEntry->Addr, pEntry->wcid, PWR_SAVE/PWR_ACTIVE)
```

MCU 事件接收 → `cmm_fw_uni_event.c` → `UniEventHandle` → 分发到各 event handler。

### 函数体逻辑

```c
if (cap->APPSMode == APPS_MODE2) {
    entry = entry_get(pAd, wcid);
    tr_entry = tr_entry_get(pAd, wcid);
    // 记录 sleep_from 时间戳
    entry->PsMode = Psm;
    tr_entry->PsMode = Psm;
}
return PWR_ACTIVE;  // 总是返回 ACTIVE
```

**注意：** 返回值恒为 `PWR_ACTIVE`，调用者通常忽略。

### 向下调用链

```
RtmpPsIndicate
  ├─ hc_get_chip_cap()           → hdev_ctrl.c:1636          🔓
  ├─ VALID_UCAST_ENTRY_WCID()    → 宏 (rtmp_def.h:725)
  │     └─ PD_GET_HW_UCAST_WTBL_MAX() → physical_dev 指针    🔐 有源码
  ├─ entry_get()                 → `mgmt_entrytb.h:1068`     🔓 inline 声明
  │     └─ 实际实现在 mgmt_entrytb.c                            🔓
  ├─ tr_entry_get()              → `mgmt_entrytb.h:1076`     🔓 inline 声明
  │     └─ 实际实现在 mgmt_entrytb.c                            🔓
  └─ NdisGetSystemUpTime()       → rt_linux.h:623 inline     🔓
        └─ *time = jiffies       → Linux 内核接口              🔓
```

---

## 函数 4：`RtmpPktPmBitCheck`（L123–126）

### 条件：`#ifdef CONFIG_STA_SUPPORT`

```c
BOOLEAN RtmpPktPmBitCheck(RTMP_ADAPTER *pAd, PSTA_ADMIN_CONFIG pStaCfg)
{
    return (pStaCfg->PwrMgmt.Psm == PWR_SAVE);
}
```

### 向上调用链（5 个调用点）

| 调用位置 | 文件:行号 | 上下文 |
|---|---|---|
| `fsm/sta_mgmt_sync.c:640` | 同步状态机—发 NullFrame 前检查 PM | `RtmpPktPmBitCheck(pAd, pStaCfg) == TRUE` |
| `sta/sta_data.c:266` | STA 发送普通数据帧设 PwrMgmt bit | `wifi_hdr->FC.PwrMgmt = (RtmpPktPmBitCheck(...)` |
| `sta/sta_data.c:357` | STA 发送 QoS Null 帧 | 同上 |
| `sta/sta_data.c:589` | 接收端检查 MoreData 结合 PM | `RtmpPktPmBitCheck(...) && MoreData == 1` |
| `sta/sta_data.c:1608` | 数据发送路径 PS 检查 | `if (RtmpPktPmBitCheck(...) == TRUE)` |
| `sta/sta_data.c:2259` | Rx 端 PM + MoreData 联合检查 | 同上模式 |

### 向下调用链
- 无向下调用—仅读取结构体字段 `pStaCfg->PwrMgmt.Psm`

**关闭边界：** 无直接有源码调用；但 `PSTA_ADMIN_CONFIG` 结构体中的 `PwrMgmt` 字段最终在 HW 寄存器级与固件交互。

---

## 函数 5：`RtmpPsModeChange`（L128–182）

### 条件：`#ifdef CONFIG_STA_SUPPORT`

```c
VOID RtmpPsModeChange(RTMP_ADAPTER *pAd, UINT32 PsMode)
```

### 向上调用链

**[警告] 没有任何调用者——这是一个未使用的函数（dead code）。**

| 出现位置 | 类型 | 说明 |
|---|---|---|
| `ps.c:128-182` | 定义 | 函数体完整 |
| `include/rtmp.h:12589` | 声明 | `#ifdef CONFIG_STA_SUPPORT` 内 |
| 其他任何 .c 文件 | — | **0 处调用** |

**推测：**
1. 该函数设计为从 cfg80211 或 ioctl 路径调用（类似 `sta_cfg.c` 中的 WindowsPowerMode 处理），但当前未接入；
2. 可能通过未出现在源码中的有源码模块间接调用（如 `mt_hwifi` 层）；
3. 可能为历史遗留的"预留接口"。

### 函数体逻辑（PSM 模式切换）

```
RtmpPsModeChange(PsMode)
  ├─ GetAssociatedAPByWdev()  → 获取关联 AP entry
  └─ switch (PsMode):
       ├─ Ndis802_11PowerModeMAX_PSP:
       │     OPSTATUS_SET_FLAG(fOP_STATUS_RECEIVE_DTIM)
       │     WindowsPowerMode = MAX_PSP
       │     DefaultListenCount = 5
       ├─ Ndis802_11PowerModeFast_PSP:
       │     WindowsPowerMode = Fast_PSP
       │     DefaultListenCount = 3
       ├─ Ndis802_11PowerModeLegacy_PSP:
       │     WindowsPowerMode = Legacy_PSP
       │     DefaultListenCount = 3
       └─ default (CAM):
             RTMP_SET_PSM_BIT(PWR_ACTIVE)   // clear PSM
             WindowsPowerMode = CAM
  └─ RTMPSendNullFrame(pEntry, ..., FALSE)   // 发送 Null 帧通告新模式
```

### 向下调用链

```
RtmpPsModeChange
  ├─ GetAssociatedAPByWdev()       → mgmt_entrytb.c:2326    🔓
  │     └─ GetStaCfgByWdev()
  │     └─ 返回 pStafCfg->pAssociatedAPEntry
  ├─ OPSTATUS_SET_FLAG()           → 宏 (rtmp.h:946)        🔓
  ├─ RTMP_SET_PSM_BIT()            → 宏 (cmm_cmd.h:193)    🔓
  │     └─ MlmeSetPsmBit()        → mlme.c:3028            🔓
  │           └─ pStaCfg->PwrMgmt.Psm = psm;
  └─ RTMPSendNullFrame()           → mlme.c:795             🔓
        └─ 构建并发送 Null Data 帧
             └─ MiniportMMRequest()  → 数据路径             🔓
```

---

## 函数 6：`EnqueuePsPoll`（L184–197）

### 条件：`#ifdef CONFIG_STA_SUPPORT`，内层 `#ifdef CONFIG_ATE`

```c
VOID EnqueuePsPoll(RTMP_ADAPTER *pAd, PSTA_ADMIN_CONFIG pStaCfg)
```

### 向上调用链

**[警告] 也没有任何调用者——同样是未使用的函数（dead code）。**

| 出现位置 | 类型 | 说明 |
|---|---|---|
| `ps.c:184-197` | 定义 | 函数体完整 |
| `include/rtmp.h:9636` | 声明 | 公共声明 |
| 其他任何 .c 文件 | — | **0 处调用** |

**推测同上：** 预留接口 or 有源码模块间接调用。

### 函数体逻辑

```c
EnqueuePsPoll(pAd, pStaCfg)
  ├─ [if CONFIG_ATE && ATE_ON] → return
  ├─ if (WindowsPowerMode == Legacy_PSP)
  │     PsPollFrame.FC.PwrMgmt = PWR_SAVE
  └─ MiniportMMRequest(pAd, 0, &pAd->PsPollFrame, sizeof(PSPOLL_FRAME), NULL)
```

### 向下调用链

```
EnqueuePsPoll
  ├─ ATE_ON()           → 宏 (ate_agent.h)         🔓/🔐 视 ATE 模块
  └─ MiniportMMRequest()  → cmm_data.c:947         🔓
        └─ 管理帧发送入口
             ├─ wdev_search_by_address()
             ├─ RTMPAllocateNdisPacket()
             ├─ ops->data_tx() / wdev->wdev_ops->...  → 🔐 闭源（chip-specific ops）
             └─ RELEASE_NDIS_PACKET() in error path
```

---

## 条件编译全景

| 条件宏 | 影响范围（ps.c 内） | 定义位置 |
|---|---|---|
| `CONFIG_STA_SUPPORT` | 包裹 `RtmpPktPmBitCheck`、`RtmpPsModeChange`、`EnqueuePsPoll` 三函数（L107-199） | OpenWrt .config |
| `CONFIG_ATE` | 内部包裹 `ATE_ON()` return 守卫（L186-191） | OpenWrt .config |
| 无条件 | `RtmpCleanupPsQueue`、`RtmpHandleRxPsPoll`、`RtmpPsIndicate` | 始终编译 |

---

## 调用链汇总图

```
用户态 / cfg80211 / ioctl
  │
  ▼
┌──────────────────────────────────────────────────────────────────┐
│                    OS Abstraction Layer (rt_linux.c)             │
│  ┌────────────────────────────────────────────────────────────┐  │
│  │          MLME / Management 层 (mlme.c, cmm_data.c)        │  │
│  │  RTMPSendNullFrame  MlmeSetPsmBit  MiniportMMRequest      │  │
│  │  RTMPFreeNdisPacket RTMPAllocateNdisPacket                │  │
│  └──────────┬────────────────────────────────────────────────┘  │
│             │                                                    │
│  ┌──────────▼────────────────────────────────────────────────┐  │
│  │          feature/ps/ps.c — Power Save 模块               │  │
│  │                                                          │  │
│  │  RtmpCleanupPsQueue  ←── UAPSD_MR_ENTRY_RESET 宏         │  │
│  │       (释放 PS 队列中所有包)                                │  │
│  │                                                          │  │
│  │  RtmpHandleRxPsPoll ←── dev_rx_ctrl_frm (Rx中断)         │  │
│  │       (APPS_MODE2 守卫, 空函数体)                           │  │
│  │                                                          │  │
│  │  RtmpPsIndicate      ←── 3 个调用点:                      │  │
│  │       ├─ ap_data.c (AP 数据帧接收)                         │  │
│  │       ├─ sta_data.c (STA 数据帧接收)                       │  │
│  │       └─ cmm_fw_uni_event.c (FW PS Sync 事件)              │  │
│  │       (更新 entry->PsMode, tr_entry->PsMode)              │  │
│  │                                                          │  │
│  │  [CONFIG_STA_SUPPORT]                                    │  │
│  │  RtmpPktPmBitCheck   ←── 6 处调用 (sta_data.c x5,        │  │
│  │  │                              sta_mgmt_sync.c x1)      │  │
│  │  │    (仅读 pStaCfg->PwrMgmt.Psm)                        │  │
│  │  │                                                        │  │
│  │  ⚠ RtmpPsModeChange  → 无调用者 (dead code?)             │  │
│  │  ⚠ EnqueuePsPoll     → 无调用者 (dead code?)             │  │
│  └──────────┬────────────────────────────────────────────────┘  │
│             │                                                    │
│  ┌──────────▼────────────────────────────────────────────────┐  │
│  │                HW Control 层 (hdev_ctrl.c)               │  │
│  │  hc_get_chip_cap → &ph_dev->chip_cap                     │  │
│  │  hif_ps_poll_enq, hif_sta_wakeup, hif_sta_sleep_auto... │  │
│  └──────────┬────────────────────────────────────────────────┘  │
│             │                                                    │
│  ┌──────────▼────────────────────────────────────────────────┐  │
│  │   Chip-specific (MT7992/MT7990) — 有源码 模块          │  │
│  │   physical_dev->chip_cap → 芯片能力初始化                │  │
│  │   wdev_ops->data_tx     → 数据面发送                     │  │
│  │   qm_ops                → 队列管理                       │  │
│  │   MCU/固件命令接口       → FW 通信                        │  │
│  └───────────────────────────────────────────────────────────┘  │
│             │                                                    │
│             ▼                                                    │
│         [ Wi-Fi 固件 (Firmware) ]                               │
│         APPS_MODE2 中 FW 独立处理 PS-Poll / PS transition      │
└──────────────────────────────────────────────────────────────────┘
```

---

## 有源码标识（🔐）

| 边界点 | 位置 | 说明 |
|---|---|---|
| `physical_dev` → `chip_cap` 初始化 | `chip/mt7992/mt7992.c` 等 | 芯片能力结构体填充 |
| `wdev_ops` → `data_tx()` | `wdev` 结构体中的 ops 表 | 具体芯片的数据发送实现 |
| `qm_ops` → `get_psq_pkt()/enq_dataq_pkt()` | `qm.h` 中声明的 ops | 队列管理的芯片级实现 |
| MCU FW 命令接口 | `chip/mcu/fw_cmd.c` | 固件通信（开放封装，但固件本身有源码） |
| `hw_ctrl/hw_ctrl_ops_v1.c/v2.c` | HW control ops | 部分芯片相关 ops |
| `mt7992.c` / `mt7990.c` | chip 目录 | 芯片主初始化文件（含 HW 寄存器操作） |

---

## 汇总表

| 函数名 | 行号 | 条件编译 | 调用者数 | 被调用函数数 | 死代码 | 有源码距离 |
|---|---|---|---|---|---|---|
| `RtmpCleanupPsQueue` | 33–52 | 无 | ≥20（通过宏） | 3（宏） | 否 | 2 层：`RELEASE_NDIS_PACKET`→`RTMPFreeNdisPacket` |
| `RtmpHandleRxPsPoll` | 63–69 | 无 | 1 | 1 | 否（fw 模式守卫） | 1 层：`hc_get_chip_cap`→`ph_dev->chip_cap` |
| `RtmpPsIndicate` | 78–104 | 无 | 4（3文件） | 5 | 否 | 1 层：同上的 chip_cap |
| `RtmpPktPmBitCheck` | 123–126 | `CONFIG_STA_SUPPORT` | 6 | 0 | 否 | 0 层（仅读内存字段） |
| `RtmpPsModeChange` | 128–182 | `CONFIG_STA_SUPPORT` | **0** | 4 | **⚠ 是** | 2 层：`RTMPSendNullFrame` 内部 |
| `EnqueuePsPoll` | 184–197 | `CONFIG_STA_SUPPORT`+`CONFIG_ATE` | **0** | 1 | **⚠ 是** | 1 层：`MiniportMMRequest`→`wdev_ops->data_tx` |

**死代码说明：** `RtmpPsModeChange` 和 `EnqueuePsPoll` 仅在 `include/rtmp.h` 中有声明，全仓搜索无任何调用点。可能为：①预留接口供有源码模块间接调用 ②历史残留 ③cfg80211 绑定未完成。需用户确认是否保留。

---

## 关键发现

1. **APPS_MODE2 架构分离：** `ps.c` 中三个核心函数（`RtmpHandleRxPsPoll`、`RtmpPsIndicate`、`RtmpCleanupPsQueue`）都依赖于 `hc_get_chip_cap()->APPSMode` 判断。当 `APPS_MODE2` 时，PS 处理由 FW 主导，驱动端只做状态同步。

2. **FW 事件驱动 PS 同步：** `cmm_fw_uni_event.c` 中的 `UniEventPSSyncProc` 和 `UniEventMultiClientPSInfoProc` 是 FW→Host 的 PS 状态上报通道，绕过 AP/STA 侧的帧解析路径直接调用 `RtmpPsIndicate`。

3. **RtmpPsIndicate 恒返回 PWR_ACTIVE：** 无论请求什么模式，返回值永远固定为 `PWR_ACTIVE`。调用者（如 `ap_data.c:5222`）未使用返回值，纯为模式匹配兼容。

4. **镜像副本：** `mt_hwifi` 目录下有完全相同的 `ps.c` 副本，说明此模块在 mt_wifi7（完整 SDK）和 mt_hwifi（轻量/硬件适配层）中分别编译。

5. **RemoveHeadQueue 宏的歧义：** `qm.h:137` 和 `wlan_tr.h:49` 的宏定义中，第一行 `(QueueHeader)->Head;` 单独求值但不赋值，后面 `do...while(0)` 执行实际 dequeue。使用时 `pQEntry = RemoveHeadQueue(pQueue)` 实际取得了 Head 指针。

---

*报告生成时间：2026-07-11*  
*基于 `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/ps/ps.c` 及全仓调用链追溯*
