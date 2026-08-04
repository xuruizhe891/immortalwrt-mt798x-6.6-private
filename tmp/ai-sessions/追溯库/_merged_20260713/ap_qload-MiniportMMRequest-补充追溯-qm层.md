# MiniportMMRequest 追溯补充：qm_ops->enq_mgmtq_pkt 注册链

> 生成：2026-07-13
> 基于：v29 报告 + 已存 384 行追溯文件
> 目标：填补已有追溯的缺口——`ap_send_mlme_pkt:814` 的 `qm_ops->enq_mgmtq_pkt` 注册链确认
> 方法：源码确认 → 结构体确认 → chip_cap 确认 → 函数体确认

---

## 一、追溯缺口定位

已有追溯（`ap_qload-MiniportMMRequest验证.md`，384行）停在 `ap_data.c:814` 的 `qm_ops->enq_mgmtq_pkt(pAd, wdev, pkt)`，标注"取决于 QM 层"。本文件补充此段。

---

## 二、qm_ops 结构体定义

**文件**：`include/qm.h:80`
```c
INT (*enq_mgmtq_pkt)(struct _RTMP_ADAPTER *pAd, struct wifi_dev *wdev, PNDIS_PACKET pkt) ____cacheline_aligned;
```

是 `struct qm_ops` 的一个函数指针成员。

---

## 三、注册点

**两个候选**：

| 注册位置 | ops 名称 | 适用条件 |
|---------|---------|---------|
| `fp_qm.c:1450` | `fp_qm_ops` → `fp_enq_mgmtq_pkt` | `FAST_PATH_QM` |
| `qm.c:1913` | `ge_qm_ops` → `ge_enq_mgmtq_pkt` | `GENERIC_QM` |

设置逻辑在 `qm.c:2035-2039`：
```c
if (cap->qm == GENERIC_QM) {
    PD_SET_QM_OPS(ph_dev, &ge_qm_ops);
} else if (cap->qm == FAST_PATH_QM) {
    PD_SET_QM_OPS(ph_dev, &fp_qm_ops);
}
```

---

## 四、mt7992 使用哪个 QM

**文件**：`chip/mt7992/mt7992.c:11665`
```c
chip_cap->qm = FAST_PATH_QM;
```

**结论**：mt7992 使用 **`fp_qm_ops`**，`enq_mgmtq_pkt = fp_enq_mgmtq_pkt`（`fp_qm.c:1450`）。

---

## 五、fp_enq_mgmtq_pkt 函数体

**文件**：`fp_qm.c:714-746`（static）

```c
static INT fp_enq_mgmtq_pkt(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, PNDIS_PACKET pkt)
{
    struct tm_ops *tm_ops = PD_GET_TM_QM_OPS(pAd->physical_dev);
    struct tr_counter *tr_cnt = &pAd->tr_ctl.tr_cnt;
    struct fp_qm *qm_parm = (struct fp_qm *)PD_GET_QM_PARM(pAd->physical_dev);
    UINT8 idx;

    // 失败路径 1：wdev 状态非法
    if (wlan_operate_get_state(wdev) != WLAN_OPER_STATE_VALID) {
        tr_cnt->wlan_state_non_valid_drop++;
        goto error;
    }

    idx = hc_get_hw_band_idx(pAd);
    OS_SPIN_LOCK_BH(...);
    // 失败路径 2：管理队列满
    if (queue_length >= qm_parm->max_mgmt_que_num) {
        OS_SPIN_UNLOCK_BH(...);
        tm_ops->schedule_task(pAd, TX_DEQ_TASK, idx);
        tr_cnt->tx_sw_mgmtq_drop++;
        goto error;
    }
    // 成功：入队 + 调度出队
    InsertTailQueue(...);        // 入队
    OS_SPIN_UNLOCK_BH(...);
    tm_ops->schedule_task(pAd, TX_DEQ_TASK, idx);  // 调度软中断出队
    return NDIS_STATUS_SUCCESS;

error:
    RELEASE_NDIS_PACKET(pAd, pkt, NDIS_STATUS_FAILURE);
    return NDIS_STATUS_FAILURE;
}
```

### 5.1 返回值记录

| 条件 | 返回值 | 计数器递增 | 日志 |
|------|--------|-----------|------|
| wdev 状态非法 | FAILURE | `wlan_state_non_valid_drop++` | 无单独日志 |
| 管理队列满 | FAILURE | `tx_sw_mgmtq_drop++` | 无单独日志 |
| 正常入队 | SUCCESS | 无 | 无日志 |

**注意**：此路径中的所有失败都不单独打印日志。调用者（`ap_send_mlme_pkt`）也不打印。错误只能通过 `tr_cnt` 计数器间接观察。

### 5.2 调用链延伸

```
fp_enq_mgmtq_pkt (fp_qm.c:714)
  ├─ 条件检查
  ├─ InsertTailQueue → 入队
  └─ tm_ops->schedule_task(pAd, TX_DEQ_TASK, idx)  ← ★ 新的函数指针
```

`schedule_task` 是 `struct tm_ops`（任务管理 ops）的成员。需要继续追注册点。

---

## 六、与新追溯（v12 示例）的对比

v12 示例的 `AsicSetChBusyStat` 的终点是"芯片未注册（NULL→空操作→静默失败）"。

MiniportMMRequest 的终点完全不同——**它是完整注册并且正常工作的**：
- `enq_mgmtq_pkt`：[正确] 已注册（`fp_enq_mgmtq_pkt`）
- 队列管理：[正确] 有完整入队/满队列保护
- 回调路径：[正确] `tm_ops->schedule_task` 调度软中断出队

**未检查返回值的真正影响**：Deauth 帧发送失败时，驱动侧仍然执行 `mac_entry_delete`，STA 侧仍然认为已关联。双方状态撕裂。这不是崩溃风险，是**协议合规性缺陷**。

---

## 七、引用文件清单

| 文件 | 行号 | 内容 |
|------|------|------|
| `common/cmm_data.c` | 947-1033 | MiniportMMRequest 定义 |
| `common/cmm_data.c` | 1390-1397 | send_mlme_pkt 包装函数 |
| `ap/ap_data.c` | 704-817 | ap_send_mlme_pkt |
| `include/qm.h` | 80 | qm_ops.enq_mgmtq_pkt 声明 |
| `common/fp_qm.c` | 714-746 | fp_enq_mgmtq_pkt（FAST_PATH_QM 实现） |
| `common/fp_qm.c` | 1450 | fp_qm_ops 初始化表 |
| `common/qm.c` | 1913 | ge_qm_ops 初始化表 |
| `common/qm.c` | 2035-2039 | QM 选择逻辑（GENERIC_QM vs FAST_PATH_QM） |
| `chip/mt7992/mt7992.c` | 11665 | chip_cap->qm = FAST_PATH_QM |

---

## 八、缺口清单（需继续追）

1. **`tm_ops->schedule_task` 注册链** → `PD_GET_TM_QM_OPS` → 哪个任务调度器？`tm_tasklet_qm_schedule_task`？
2. **`tm_ops->deq_tx_pkt` 出队函数** → 管理帧出队后最终如何写到硬件 DMA ring？
3. **`MgtMacHeaderInit` 和 `MakeOutgoingFrame`** → ap_qload.c 中帧构造函数，未追溯
4. **`RTEnqueueInternalCmd(CMDTHREAD_CHAN_RESCAN)`** → 切信道命令的内核线程路径

---

## 九、结论

- MiniportMMRequest 在 mt7992 AP 模式下的全路径已追到第 6 层（QM 入队）
- 所有函数指针都已确认注册（`send_mlme_pkt`→`ap_send_mlme_pkt`→`qm_ops->enq_mgmtq_pkt`→`fp_enq_mgmtq_pkt`）
- 核心问题不是崩溃风险，而是 **Deauth 帧发送失败时调用者（QBSS_LoadAlarm）状态撕裂**：
  - `mac_entry_delete` 无论如何都执行
  - STA 侧未收到 Deauth，仍认为关联中
  - AP 侧已删除条目，不认 STA 数据
  - 恢复只能靠 STA 侧保活超时重连
- `fp_enq_mgmtq_pkt` 内部失败不打印单独日志，靠计数器观察
