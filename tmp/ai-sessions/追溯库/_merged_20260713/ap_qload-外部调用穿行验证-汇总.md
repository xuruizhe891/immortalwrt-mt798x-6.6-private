# ap_qload.c 外部调用穿行验证汇总

> 生成：2026-07-13
> 基于：v29 报告 + MiniportMMRequest 384行追溯 + qm层补充 + RTEnqueueInternalCmd 追溯
> 范围：v29 标记的 5 个外部调用返回值检查，追到注册链终点
> 方法：v12 追溯模板——定义确认→注册点确认（函数指针搜索两种语法）→函数体→返回值检查

---

## 一、业务背景

ap_qload.c 是 AP 模式信道利用率统计与告警模块。

**两条告警路径**：
1. **40MHz→20MHz 降宽**（行145-218）：踢不支持20/40共存的STA，降带宽
2. **已在20MHz→切信道**（行222-228）：通过 `RTEnqueueInternalCmd` 发命令切信道

---

## 二、外部调用返回值检查状态

| 行号 | 调用 | 返回值类型 | 检查状态 | 已追深度 | 追查结论 |
|------|------|-----------|---------|---------|---------|
| 199 | `MiniportMMRequest` | NDIS_STATUS | [错误] 未检查 | 第6层（fp_enq_mgmtq_pkt） | 已确认全注册链，失败时不阻止 `mac_entry_delete`，状态撕裂 |
| 215 | `wlan_operate_set_ht_bw` | INT32 | [错误] 未检查 | 未追 | 带宽设置失败时告警标记（FlgQloadAlarm=TRUE）仍设置 |
| 227 | `RTEnqueueInternalCmd` | NDIS_STATUS | [错误] 未检查 | 第1层（cmm_cmd.c:135） | 失败时切信道命令丢失，告警静默停止 |
| 301 | `AsicSetChBusyStat` | INT | [错误] 未检查 | 完整（v12 示例540行） | 芯片未注册，NULL→空操作→静默成功 |
| 716 | `hc_radio_query_by_wdev` | INT | [正确] 已检查 | 未追 | 正常 |

---

## 三、已追调用链详细状态

### 3.1 MiniportMMRequest（行199）

**全链**（5层已确认 + 1层延伸）：

```
ap_qload.c:199 MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL) [[错误] 未检查]
  └─ cmm_data.c:947 MiniportMMRequest()
       ├─ WF_RESET_IN_PROGRESS → 伪成功(SUCCESS) ★ 静默丢失
       ├─ RTMPAllocateNdisPacket 失败 → FAILURE
       ├─ wdev_search_by_address 失败 → FAILURE + tx_invalid_wdev++
       ├─ (Callback=NULL 跳过 TxsInsertCbEntry)
       └─ send_mlme_pkt() [cmm_data.c:1390]
            └─ ops->send_mlme_pkt [=ap_send_mlme_pkt] [ap_data.c:704]
                 ├─ pSrcBufVA==NULL → FAILURE
                 ├─ pEntry==NULL → FAILURE + tx_invalid_mgmt_drop++
                 └─ qm_ops->enq_mgmtq_pkt [=fp_enq_mgmtq_pkt] [fp_qm.c:714] [正确] 已确认注册
                      ├─ wdev 状态非法 → FAILURE + wlan_state_non_valid_drop++
                      ├─ 管理队列满 → FAILURE + tx_sw_mgmtq_drop++
                      └─ InsertTailQueue + tm_ops->schedule_task [→延伸至下一层]
```

**已追至第9层（尚未终止）**：
```
1. ap_qload.c:199       MiniportMMRequest()
2. cmm_data.c:947       → send_mlme_pkt()
3. cmm_data.c:1390      → ops->send_mlme_pkt [=ap_send_mlme_pkt] [正确] ap_data.c:5355
4. ap_data.c:704        → qm_ops->enq_mgmtq_pkt [=fp_enq_mgmtq_pkt] [正确] fp_qm.c:1450
                           (mt7992: chip_cap->qm = FAST_PATH_QM)
5. fp_qm.c:714          → InsertTailQueue + tm_ops->schedule_task
                           [=tm_tasklet_qm_schedule_task] [正确] tm.c:162
6. tm.c:68              → RTMP_OS_TASKLET_SCHE(tasklet)
                           → tasklet_hi_schedule [or schedule_work if WORKQUEUE_BH]
7. tm.c:26              → fp_tx_pkt_deq_tasklet (tasklet 处理函数) [正确] tm.c:41
8. tm.c:31              → qm_ops->deq_tx_pkt [=fp_hwifi_tx_pkt_deq_func] [正确] fp_qm.c:1451
                           (guarded by #ifdef HWIFI_SUPPORT)
9. fp_qm.c:419          → fp_first_tx_mgmt(出队) → wdev_ops->tx_pkt_handle → ...
                           9层仍未终止——tx_pkt_handle 指向 ap_tx_pkt_handle
                           
`schedule_task` 注册链：`PD_GET_TM_QM_OPS` → `physical_device->qm.tm_qm_ops` → `&tm_tasklet_qm_ops`（因为 `chip_cap->qm_tm = TASKLET_METHOD`，`mt7992.c:11670`）→ `.schedule_task = tm_tasklet_qm_schedule_task`（`tm.c:68`→`tasklet_hi_schedule`→`fp_tx_pkt_deq_tasklet`）

**MTK RTOS 路径**（`none_cmm.h:131-132`）：
`RTMP_OS_TASKLET_SCHE` → `RtmpOsTaskletSche()`，是完全不同的实现，不受 Linux tasklet 约束。

**重要发现**：即使 Deauth 帧最终成功入队，它的发送路径也极其复杂（9+层函数指针跳转，涉及 QM 层、TM 层、tasklet、HWIFI 层、DMA 层）。每一层都可能丢包。

**状态撕裂问题**：无论 MiniportMMRequest 成功与否，调用者都执行 `mac_entry_delete`。Deauth 帧未发送时，STA 侧仍认为关联中，AP 侧已删除条目。

### 3.2 RTEnqueueInternalCmd（行227）

```
ap_qload.c:227 RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...) [[错误] 未检查]
  └─ cmm_cmd.c:135 RTEnqueueInternalCmd()
       ├─ NIC_NOT_EXIST 检查 → FAILURE
       ├─ os_alloc_mem(CmdQElmt) 失败 → RESOURCES
       ├─ os_alloc_mem(buffer) 失败 → RESOURCES（已分配cmdqelmt被释放）
       ├─ 命令队列满 → FAILURE（已分配资源被释放）
       ├─ EnqueueCmd → 入队
       └─ RTCMDUp → 唤醒命令线程
```

**健壮性**：失败时资源完全释放，无泄漏。但调用者未检查返回值，切信道命令丢失。

### 3.3 AsicSetChBusyStat（行301）

v12 模板的完整示例，540行分析。结论：mt7992 上 100% 未注册，指针保持 NULL。

---

## 四、对比分析

### 4.1 三个不检查返回值的外部调用的业务影响

| 场景 | 失败后果 | STA 侧影响 | 恢复方式 |
|------|---------|-----------|---------|
| MiniportMMRequest 失败 | Deauth 未发送 + 驱动仍删条目 | 关联状态不一致 | STA 保活超时重连 |
| RTEnqueueInternalCmd 失败 | 切信道命令丢失 | 无影响（AP 不动作） | 下一个TBTT再触发 |
| AsicSetChBusyStat 未实现 | 空操作（fallback 到软件统计） | 无影响 | 软件替代正常运行 |

### 4.2 设计模式差异

v12 模板示例（AsicSetChBusyStat）是**典型的"定义但未注册"**：struct 成员、有 NULL 保护、有 fallback、安全空操作。

MiniportMMRequest 的例子是**"完整注册但调用者不管返回值"**：所有函数指针都注册了、队列管理完整、资源释放正确、但调用者（QBSS_LoadAlarm）不管帧是否真的发出去了。

RTEnqueueInternalCmd 介于两者之间：函数完整实现、资源释放正确、但在告警路径中丢失命令会静默失效。

### 4.3 跨追查方法论收获

1. **函数指针搜索不能只搜一种语法**：必须同时搜 `->member =` 和 `.member =`。本例中 wdev_ops 用 `.send_mlme_pkt =`（C99 静态初始化），qm_ops 也是 `.enq_mgmtq_pkt =`（静态初始化）。

2. **chip_cap 决定哪个 ops 被使用**：两个候选（fp_qm_ops vs ge_qm_ops），必须先查 mt7992_init 中的 chip_cap->qm 值。

3. **计数器线索**：多个失败路径只递增计数器不打印日志（`tx_sw_mgmtq_drop++`、`wlan_state_non_valid_drop++`）。排查时需 `iwpriv` 确认计数器值。

---

## 五、v29 报告结论修订

v29 报告写了"未发现确认的bug"。基于本次追溯：

- **MiniportMMRequest 返回值未检查** → 不是 bug，但确实是**协议合规性缺陷**（Deauth 帧未发送时状态撕裂）
- **RTEnqueueInternalCmd 返回值未检查** → 切信道命令静默丢失，但下个周期会重试
- **AsicSetChBusyStat 未实现** → 空操作，无影响（v12 已证实）

**总体评定**：ap_qload.c 在 mt7992 上运行安全，无内存安全或崩溃风险。但告警路径的健壮性有提升空间——3/5 的外部调用返回值被丢弃，其中 2 个会导致功能静默降级但不崩溃。

---

## 六、引用文件清单

| 文件 | 行号 | 内容 |
|------|------|------|
| `ap/ap_qload.c` | 114-230 | QBSS_LoadAlarm 完整函数体 |
| `common/cmm_data.c` | 947-1033 | MiniportMMRequest |
| `common/cmm_data.c` | 1390-1397 | send_mlme_pkt 包装 |
| `ap/ap_data.c` | 704-817 | ap_send_mlme_pkt |
| `common/fp_qm.c` | 714-746 | fp_enq_mgmtq_pkt |
| `common/fp_qm.c` | 1450 | fp_qm_ops 注册表 |
| `common/qm.c` | 2035-2039 | QM 选择逻辑 |
| `chip/mt7992/mt7992.c` | 11665 | chip_cap->qm = FAST_PATH_QM |
| `common/cmm_cmd.c` | 135-201 | RTEnqueueInternalCmd |
| `include/qm.h` | 80 | qm_ops.enq_mgmtq_pkt 声明 |
| `include/rtmp.h` | 2268-2278 | wdev_ops 声明（含 send_mlme_pkt） |
| `os/linux/tm.c` | 68-89 | tm_tasklet_qm_schedule_task（tasklet 调度） |
| `os/linux/tm.c` | 162-170 | tm_tasklet_qm_ops 注册表 |
| `chip/mt7992/mt7992.c` | 11670 | chip_cap->qm_tm = TASKLET_METHOD |

---

## 七、缺口清单（本穿行测试未覆盖）

1. `wlan_operate_set_ht_bw` 的完整定义（行215，INT32 返回值未检查）
2. `MgtMacHeaderInit` 和 `MakeOutgoingFrame`（帧构造函数，ap_qload.c:191-198）
3. `tx_pkt_deq_tasklet` → `fp_tx_pkt_deq_func` 的出队完整路径（属于标准 Linux tasklet，可归入 WLAN 数据路径分析）

**已关闭缺口**：
- ~~`tm_ops->schedule_task` 注册链~~ → 已追至 tasklet_hi_schedule，抵达内核接口边界
