# 追溯分析：QBSS_LoadAlarm → MiniportMMRequest 调用链验证

> v19 — 2026-07-13
> 文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
> 聚焦 `MiniportMMRequest(ap_qload.c:199)` 单链追溯

---

## 目录

1. 调用点确认：QBSS_LoadAlarm 触发条件
2. MiniportMMRequest 定义与返回路径
3. 未检查返回值的后果
4. "尽力而为"踢除模式
5. wdev_search_by_address 失败路径
6. 全链流程图
7. 引用文件清单

---

## 1. 调用点确认：QBSS_LoadAlarm 中什么条件下触发 MiniportMMRequest

### 1.1 入口：QBSS_LoadUpdate → QBSS_LoadAlarm

`QBSS_LoadAlarm` 在 `QBSS_LoadUpdate`（`ap_qload.c:646`）中被调用，位置在 `ap_qload.c:873`。

`QBSS_LoadUpdate` 本身被 `update_ap_qload_to_bcn()`（`ap_qload.c:597`）驱动，在每 TBTT（Beacon Period）轮询中执行。

**触发链（全部都在 `#ifdef QLOAD_FUNC_BUSY_TIME_ALARM` 内）：**

```
update_ap_qload_to_bcn()
  └─ QBSS_LoadUpdate(pAd, UpTime)          [ap_qload.c:646]
       ├─ 前提条件1: FlgQloadEnable != 0         [687]
       ├─ 前提条件2: FlgQloadAlarmIsSuspended != TRUE [688]
       ├─ 前提条件3: QloadAlarmBusyTimeThreshold > 0   [752/785]
       │   (默认值 QBSS_LOAD_ALRAM_BUSY_TIME_THRESHOLD = 0, 即默认禁用)
       ├─ BusyTimeCcaNavTx >= QloadBusyTimeThreshold
       │   → FlgIsBusyOverThreshold = TRUE        [755-756/788-789]
       └─ FlgIsBusyOverThreshold == TRUE 持续
           超过 QloadAlarmBusyNumThreshold 次
           (默认 QBSS_LOAD_ALRAM_BUSY_NUM_THRESHOLD = 10)
           且 QloadAlarmDuration == 0 (不在冷却期内)
           → FlgIsAlarmNeeded = TRUE              [853]
            → QBSS_LoadAlarm(pAd)                  [873]
```

**冷却机制**：一次 alarm 触发后，`QloadAlarmDuration` 递增，直到达到 `QBSS_LOAD_ALARM_DURATION`（100 TBTTs）才允许下一次 alarm。

### 1.2 QBSS_LoadAlarm 内部判断

`QBSS_LoadAlarm`（`ap_qload.c:114`）在 `#ifdef DOT11_N_SUPPORT && DOT11N_DRAFT3` 内处理带宽切换逻辑：

```
QBSS_LoadAlarm(pAd)
  ├─ QBSS_LoadAlarmSuspend(pAd)            [128]
  ├─ 遍历所有 BSSID (for i = 0..BssidNum)   [137]
  │   ├─ 读取: op_ext_cha, op_ht_bw        [139-140]
  │   ├─ 条件: 2.4GHz 且 HT40+ 模式
  │   │   (op_ext_cha != 0 && op_ht_bw != HT_BW_20
  │   │    && CMD_CH_BAND_24G)             [142-144]
  │   │   └─ 遍历所有 STA (VALID_UCAST_ENTRY_WCID 循环) [152]
  │   │        ├─ IS_ENTRY_CLIENT(pEntry) == FALSE → continue  [156]
  │   │        ├─ SST != SST_ASSOC → continue       [159]
  │   │        ├─ hc_is_sw_wcid → continue          [163-165]
  │   │        ├─ BSS2040CoexistenceMgmtSupport
  │   │        │   && skip_kick == FALSE
  │   │        │   → bDisconnectSta = TRUE           [167-168]
  │   │        │
  │   │        └─ if (bDisconnectSta):
  │   │             ├─ RTMPSendWirelessEvent(...)    [172]
  │   │             ├─ MlmeAllocateMemory → NStatus  [180]
  │   │             │   └─ 失败 → continue           [182-187]
  │   │             ├─ 构造 DeAuth 帧               [190-198]
  │   │             │   Reason = REASON_DEAUTH_STA_LEAVING
  │   │             │   Addr1 = pEntry->Addr (STA)
  │   │             │   Addr2 = wdev.if_addr (AP)
  │   │             │   Addr3 = wdev.bssid (BSSID)
  │   │             ├─ ★ MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL) [199]
  │   │             │   返回值未检查
  │   │             ├─ MlmeFreeMemory(pOutBuffer)    [200]
  │   │             ├─ (if MAP_R2) wapp_handle_sta_disassoc(...)
  │   │             ├─ mac_entry_delete(pAd, pEntry, TRUE) [209]
  │   │             └─ continue                      [210]
  │   │
  │   └─ 条件不满足 → RTEnqueueInternalCmd(CMDTHREAD_CHAN_RESCAN) [227]
  │       执行切信道（20MHz 带宽已在使用时）
```

**核心结论**：`MiniportMMRequest` 被调用去踢除**不支持 2040 Coexistence 管理的 STA**。场景是：2.4GHz HT40 的 BSS 因信道繁忙触发 alarm，决定降宽到 HT20，先踢掉不兼容的 STA 再切带宽。

---

## 2. MiniportMMRequest 定义与返回路径

**定义**：`common/cmm_data.c:947`

```c
NDIS_STATUS MiniportMMRequest(RTMP_ADAPTER *pAd, UCHAR QueIdx,
    UCHAR *pData, UINT Length, struct txs_callback_info_t *Callback)
```

**返回值含义**（`include/os/rt_none.h:416-417`，三份 OS 头文件定义一致）：

| 宏 | 值 | 含义 |
|---|---|---|
| `NDIS_STATUS_SUCCESS` | 0x00 | 成功 |
| `NDIS_STATUS_FAILURE` | 0x01 | 失败 |

### 2.1 所有可能的返回路径

| 返回条件 | 返回值 | 日志标记 | 触发场景 |
|---|---|---|---|
| `WF_RESET_IN_PROGRESS == TRUE`（`cmm_data.c:961-963`） | `NDIS_STATUS_SUCCESS`（伪装成功） | 无 | 芯片复位中，静默忽略 |
| `RTMPAllocateNdisPacket` 失败（`:972-978`） | `NDIS_STATUS_FAILURE` | `"can't allocate NDIS PACKET"` | 内存不足 |
| `wdev_search_by_address` 返回 NULL（`:980-988`） | `NDIS_STATUS_FAILURE` | `"fails"` + `tx_invalid_wdev++` | wdev 未注册（竞态） |
| `TxsInsertCbEntry` 失败（`:1001-1005`） | `NDIS_STATUS_FAILURE` | `"Txs Callback List full"` | ★ 仅 Callback != NULL 时发生；QBSS_LoadAlarm 传 Callback=NULL 跳过此路径 |
| `send_mlme_pkt` 返回值非成功（`:1025-1030`） | `send_mlme_pkt` 返回的值 | `"fails"` + `TxsRemoveCbEntry` | 下层队列/DMA 失败 |
| 全部正常（`:1032`） | `send_mlme_pkt` 返回值 | 无日志 | 正常路径 |

### 2.2 send_mlme_pkt → ap_send_mlme_pkt 失败路径

`send_mlme_pkt`（`cmm_data.c:1390`）通过 `ops->send_mlme_pkt` 派发到 `ap_send_mlme_pkt`（`ap/ap_data.c:704`）。

`ap_send_mlme_pkt` 的失败路径：

| 条件 | 返回值 | 计数器 |
|---|---|---|
| `pSrcBufVA == NULL`（`:722-725`） | `NDIS_STATUS_FAILURE` | 无 |
| `pEntry == NULL` 且非 TX_ALTX 且非 broadcast mgmt（`:774-783`） | `NDIS_STATUS_FAILURE` | `tr_cnt->tx_invalid_mgmt_drop++` |
| `qm_ops->enq_mgmtq_pkt` 失败（`:814`） | `enq_mgmtq_pkt` 返回值 | 取决于 QM 层 |

### 2.3 关于 WF_RESET 伪成功路径

当 `WF_RESET_IN_PROGRESS == TRUE` 时，`MiniportMMRequest` **直接返回 `NDIS_STATUS_SUCCESS`**（`cmm_data.c:961-963`）。这实际上是"假装成功"——帧根本没发送，但调用者不会察觉异常。

在 QBSS_LoadAlarm 场景中，这意味着：
- Deauth 帧不会发送，但 `mac_entry_delete` 仍然执行
- STA 从驱动表中删除，但无线端仍处于关联状态
- 调用者不知道任何事情发生了

---

## 3. QBSS_LoadAlarm 未检查返回值的后果

**代码位置**：`ap_qload.c:199`

```c
MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL);
//       ↑ 返回值被完全丢弃
MlmeFreeMemory(pOutBuffer);
// ...
mac_entry_delete(pAd, pEntry, TRUE);
continue;
```

### 3.1 各种失败场景的后果

| MiniportMMRequest 失败原因 | 对当前 STA | 对驱动表 | 对无线对端 |
|---|---|---|---|
| 内存分配失败（NDIS pkt） | 不打印额外日志 | `mac_entry_delete` 继续执行 | STA 仍认为已关联 |
| wdev_search_by_address 失败 | 仅 `tx_invalid_wdev++` | `mac_entry_delete` 继续执行 | STA 仍认为已关联 |
| send_mlme_pkt 失败（pEntry 不存在） | `tx_invalid_mgmt_drop++` | `mac_entry_delete` 继续执行 | STA 仍认为已关联 |
| send_mlme_pkt 失败（QM enqueue 失败） | QM 层已丢弃 | `mac_entry_delete` 继续执行 | STA 仍认为已关联 |
| WF_RESET 中（伪成功） | 无日志 | `mac_entry_delete` 继续执行 | STA 仍认为已关联 |

### 3.2 关键问题：状态撕裂

无论 `MiniportMMRequest` 是否成功，`mac_entry_delete` 都会执行。这创建了一个**状态不一致**：

- **驱动侧**：STA 条目已删除，不再认该 STA 的数据/管理帧
- **STA 侧**：未收到 Deauth，认为仍在关联状态，继续发送数据帧

STA 的数据帧到达 AP 后会被丢弃（因 MAC 表查不到），直到 STA 自己发现连接异常（通常是保活超时）后主动重连。

### 3.3 内存安全

`pOutBuffer` 的释放时序是安全的：
1. `MiniportMMRequest` 失败时调用 `RELEASE_NDIS_PACKET(pAd, pkt, ...)` — 这会释放 **NDIS 报文结构体**，但**不释放 `pData`（即 pOutBuffer）所指向的数据缓冲区**
2. `MlmeFreeMemory(pOutBuffer)` 在返回后立即释放数据缓冲区
3. 没有 double-free

（验证：`RTMPAllocateNdisPacket` 将 `pData` 作为数据缓冲区附加到 NDIS pkt 中，`RELEASE_NDIS_PACKET` 只释放 pkt wrapper 不释放数据缓冲区本身，这是 NDIS 驱动的典型模式。）

---

## 4. "尽力而为"踢除模式分析

### 4.1 循环结构

```c
pMacTable = pAd->MacTab;
for (StaId = 0; VALID_UCAST_ENTRY_WCID(pAd, StaId); StaId++) {
    pEntry = entry_get(pAd, StaId);
    // ... 过滤条件 ...
    if (bDisconnectSta) {
        // ... MlmeAllocateMemory ...
        if (NStatus != NDIS_STATUS_SUCCESS) {
            // 内存分配失败 → 跳过此 STA
            continue;    // ← 注意这里跳出的是 if(bDisconnectSta) 内部，
                         //    continue 继续 for 循环的下一个 STA
        }
        // ...
        MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL);
        // ↑ 返回值丢弃，无错误处理
        MlmeFreeMemory(pOutBuffer);
        // ...
        mac_entry_delete(pAd, pEntry, TRUE);
        continue;        // ← 正常处理完一个 STA 后继续下一个
    }
}
```

### 4.2 隔离性

| 故障点 | 对当前 STA | 对后续 STA |
|---|---|---|
| `MlmeAllocateMemory` 失败 | 该 STA 不踢除 | 正常处理 |
| `MiniportMMRequest` 失败(静默) | 该 STA 仍被 `mac_entry_delete` 删除 | 正常处理 |
| `mac_entry_delete` 失败 | 依赖其内部处理 | 正常处理 |
| 遍历到数组边界 | `VALID_UCAST_ENTRY_WCID` 自动终止 | — |

**结论**：确实是"尽力而为"模式。单个 STA 的处理失败不会通过 return/goto/break 影响循环的延续。甚至 Deauth 帧发送失败也不会阻止该 STA 从驱动表删除。

### 4.3 与 pre-MiniportMMRequest 阶段的区别

注意 `MlmeAllocateMemory` 的失败是**唯一被主动检查并导致跳过该 STA 踢除**的路径（`:182-187`）：

```c
NStatus = MlmeAllocateMemory(pAd, &pOutBuffer);
if (NStatus != NDIS_STATUS_SUCCESS) {
    // 打印日志后 continue — 该 STA 免于被踢
    continue;
}
```

这意味着：内存极度紧张时，alarm 会选择性跳过部分 STA 而不踢（因为没内存构造 Deauth 帧），但 `MiniportMMRequest` 本身的失败（wdev 查找失败、QM 入队失败等）**不会阻止该 STA 被删除**。

---

## 5. wdev_search_by_address 失败路径

### 5.1 函数定义

**文件**：`common/wdev.c:632`

```c
struct wifi_dev *wdev_search_by_address(RTMP_ADAPTER *pAd, UCHAR *address)
{
    NdisAcquireSpinLock(&pAd->WdevListLock);
    for (Index = 0; Index < WDEV_NUM_MAX; Index++) {
        wdev = pAd->wdev_list[Index];
        if (wdev && MAC_ADDR_EQUAL(address, wdev->if_addr)) {
            NdisReleaseSpinLock(&pAd->WdevListLock);
            return wdev;
        }
    }
    NdisReleaseSpinLock(&pAd->WdevListLock);
#ifdef MAC_REPEATER_SUPPORT
    // fallback: 按 A3 (BSSID) 查 repeater entry
    if (pAd->ApCfg.bMACRepeaterEn) {
        rept_entry = lookup_rept_entry(pAd, address);
        if (rept_entry)
            return &rept_entry->wdev;
    }
#endif
    return NULL;
}
```

### 5.2 在 MiniportMMRequest 中的调用上下文

```c
// cmm_data.c:980
wdev = wdev_search_by_address(pAd, pHead->Addr2);
```

在 QBSS_LoadAlarm 构造的 Deauth 帧中：
- `Addr2` = AP 的 `wdev.if_addr`（即 `pAd->ApCfg.MBSSID[pEntry->func_tb_idx].wdev.if_addr`）
- 所以 `wdev_search_by_address` 搜索的是 **AP 本端接口的 wifi_dev**

### 5.3 失败条件

| 条件 | 可能性 | 说明 |
|---|---|---|
| AP 接口 wdev 尚未注册到 `wdev_list[]` | 极低 | QBSS_LoadAlarm 触发时 BSS 已启动，wdev 必须已在列表中 |
| 竞态：wdev 在 alarm 触发后、MiniportMMRequest 执行前被注销 | 低 | 例如用户在此瞬间执行了 `ifdown ra0` |
| `pAd->wdev_list[]` 全 NULL | 极低 | 驱动初始化故障 |
| `MAC_REPEATER_SUPPORT` fallback 也失败 | 低 | `lookup_rept_entry` 按 BSSID 也查不到 |

### 5.4 失败时的处理链

```
MiniportMMRequest
  └─ wdev_search_by_address 返回 NULL
       ├─ RELEASE_NDIS_PACKET(pAd, pkt, NDIS_STATUS_FAILURE)  [985]
       ├─ tr_cnt->tx_invalid_wdev++                           [986]
       ├─ MTWF_DBG("fails")                                   [987]
       └─ return NDIS_STATUS_FAILURE                           [988]

QBSS_LoadAlarm (未检查返回值)
  └─ MlmeFreeMemory(pOutBuffer)                               [200]
  └─ mac_entry_delete(pAd, pEntry, TRUE)                      [209]
  └─ continue                                                 [210]
```

注意 `tx_invalid_wdev++` 累加在 `pAd->tr_ctl.tr_cnt` 计数器上，可以通过 `iwpriv ra0 show tr_cnt` 或类似调试手段观察到。

---

## 6. 全链流程图

```
update_ap_qload_to_bcn()                    [ap_qload.c:597]
  └─ QBSS_LoadUpdate()                     [ap_qload.c:646]
       └─ FlgIsAlarmNeeded && !冷却期
            └─ QBSS_LoadAlarm()            [ap_qload.c:114]
                 ├─ 条件: 2.4GHz HT40+
                 │   └─ 遍历所有 STA
                 │        ├─ 过滤: Client && Assoc && !SW
                 │        └─ !BSS2040CoexMgmt
                 │             ├─ MlmeAllocateMemory
                 │             │    └─ 失败 → continue ★可控
                 │             ├─ 构造 Deauth
                 │             ├─ ★ MiniportMMRequest(pAd, 0, ...)
                 │             │    [cmm_data.c:947]
                 │             │    ├─ WF_RESET_IN_PROGRESS → return SUCCESS(0)
                 │             │    ├─ RTMPAllocateNdisPacket
                 │             │    │    └─ 失败 → return FAILURE(1)
                 │             │    ├─ wdev_search_by_address(Addr2=AP if_addr)
                 │             │    │    [wdev.c:632]
                 │             │    │    ├─ wdev_list 遍历匹配
                 │             │    │    ├─ 未匹配 && MAC_REPEATER → lookup_rept_entry
                 │             │    │    └─ 失败 → return FAILURE(1)
                 │             │    │         + tx_invalid_wdev++
                 │             │    │         + "fails" log
                 │             │    ├─ (Callback=NULL, 跳过 TxsInsertCbEntry)
                 │             │    ├─ send_mlme_pkt()
                 │             │    │    └─ ap_send_mlme_pkt() [ap_data.c:704]
                 │             │    │         ├─ pSrcBufVA==NULL → FAILURE
                 │             │    │         ├─ pEntry==NULL → FAILURE
                 │             │    │         │  + tx_invalid_mgmt_drop++
                 │             │    │         └─ enq_mgmtq_pkt → FAILURE
                 │             │    └─ 失败时 TxsRemoveCbEntry (NOP)
                 │             ├─ ★ 返回值未检查 ← 关键
                 │             ├─ MlmeFreeMemory
                 │             ├─ mac_entry_delete  ← 无论是否发送成功都执行
                 │             └─ continue
                 │
                 ├─ 条件不满足 → 切信道 CMDTHREAD_CHAN_RESCAN
                 └─ 事后: 设置 HT_BW_20 + FlgQloadAlarm = TRUE
```

---

## 7. 引用文件清单

| 文件 | 关键行 | 内容 |
|---|---|---|
| `ap/ap_qload.c` | 70-75 | 阈值宏定义（TIME=0, NUM=10, DURATION=100） |
| `ap/ap_qload.c` | 114-230 | QBSS_LoadAlarm 完整函数体 |
| `ap/ap_qload.c` | 180-200 | MlmeAllocateMemory 检查 + MiniportMMRequest 调用 |
| `ap/ap_qload.c` | 646-881 | QBSS_LoadUpdate（alarm 触发决策逻辑） |
| `common/cmm_data.c` | 947-1033 | MiniportMMRequest 定义 |
| `common/cmm_data.c` | 1390-1397 | send_mlme_pkt 包装函数 |
| `ap/ap_data.c` | 704-817 | ap_send_mlme_pkt 实现 |
| `common/wdev.c` | 632-669 | wdev_search_by_address |
| `include/rtmp.h` | 5426-5482 | `_QLOAD_CTRL` 结构体定义 |
| `include/rtmp.h` | 5449-5453 | `QLOAD_FUNC_BUSY_TIME_*` 条件编译宏 |
| `include/os/rt_none.h` | 416-417 | `NDIS_STATUS_SUCCESS(0x00)` / `FAILURE(0x01)` |

---

## 关键发现总结

1. **触发条件**：默认**禁用**——`QBSS_LOAD_ALRAM_BUSY_TIME_THRESHOLD = 0`。需通过 `iwpriv ra0 set qloadalarmtimethres=90` 启用。启用后在 2.4GHz HT40 BSS 上，信道持续繁忙（超过阈值且持续 10 次以上）会触发 alarm，踢除不支持 2040 Coexistence 的 STA 并降宽到 HT20。

2. **返回值未检查**：`MiniportMMRequest` 的返回值被完全丢弃。失败时 Deauth 帧未发送，但 `mac_entry_delete` 仍然执行，导致**驱动侧删除 STA，STA 侧仍认为关联中**的状态撕裂。

3. **伪成功路径**：`WF_RESET_IN_PROGRESS` 时，`MiniportMMRequest` 返回 `NDIS_STATUS_SUCCESS` 但实际未发送，调用者无法区分。

4. **尽力而为**：循环体使用 `continue` 确保单个 STA 的处理失败不影响其他 STA。唯一被主动处理的故障是 `MlmeAllocateMemory` 失败（跳过处理）。

5. **wdev_search_by_address 失败**：搜索的是 AP 自身 `if_addr`。正常情况下不应失败（BSS 已在运行），但竞态注销可能导致。失败时计数器 `tx_invalid_wdev++` 可观测，但 QBSS_LoadAlarm 中无任何感知。
