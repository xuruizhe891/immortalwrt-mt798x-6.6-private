# wlan-hwifi PCIe DMA 全追溯

> 分析日期：2026-07-12
> 目标文件：`package/mtk/drivers/mt_hwifi/src/wlan_hwifi/bus/mtk_pci_dma.c` (2813 行)
> 配套头文件：`package/mtk/drivers/mt_hwifi/src/wlan_hwifi/bus/mtk_pci_dma.h` (714 行)
> 入口函数：`pci_dma_rx_poll` (1740 行) — PCIe DMA 的 RX NAPI 轮询入口
> 阅读规则：逐行读、条件编译全分支、宏/ops/函数指针展开、EXPORT_SYMBOL 标注符号边界、return/错误路径追踪到边界、锁/内存/循环边界记下行号

---

## 0. 前置：我已完整阅读所有规则文件

已逐行读完：`.kimi-code/skills/` 下 8 个 skill 文件、`docs/01-rules.md`、`docs/02-engineering.md`、`docs/03-知识文档使用指南.md`。

---

## 1. 文件总览

`mtk_pci_dma.c` 是 MTK wlan-hwifi 框架的 PCIe DMA 驱动层，负责 MT7992（Kite）WiFi 芯片通过 PCIe 总线进行 DMA 数据传输的全部逻辑。

### 1.1 行号区间划分

| 区间 | 内容 | 行数 |
|------|------|------|
| 1-29 | BSD 版权声明 | 29 |
| 31-36 | 头文件包含 | 6 |
| 39-64 | MMIO 读写包装（pci_io_read/write/write_range/read_range） | 26 |
| 66-87 | fill_rxd——填充 RX 描述符（inline） | 22 |
| 89-148 | 中断掩码控制（set_irq_mask / irq_ena_set/clr / irq_enable/disable） | 60 |
| 150-161 | pci_dma_get_txq_by_attr——按属性查找 TX 队列 | 12 |
| 163-220 | 队列配置与分配（queue_common / set_tx_queue_desc / tx/rx_alloc_cb） | 57 |
| 222-478 | TX/RX 队列分配/释放（alloc/free tx/rx_queue） | 256 |
| 282-366 | 队列 ops 设置（pci_dma_set_rx_queue_ops / set_queue_ops）— **条件编译重点** | 84 |
| 385-507 | 资源分配（alloc_resource / free_resource） | 122 |
| 509-583 | 初始化 TX/RX 数据/事件队列 | 74 |
| 585-715 | 队列初始化函数（init_tx_data_queue / rx_pkt_total_size / pci_dma_rx_pkt_alloc） | 130 |
| 721-767 | **CONFIG_HWIFI_RX_PROCESS_WORKQUEUE** 条件分支——RX 工作队列处理 | 46 |
| 769-828 | pci_dma_init_rx_data_queue 完整实现 | 59 |
| 830-922 | RX 队列出口函数（exit_rx_event/data_queue） | 92 |
| 924-1072 | 硬件队列初始化/退出（hw_init_tx/rx_queue / hw_init_queue_cmm / hw_exit_queues） | 148 |
| 1075-1113 | 中断处理程序（pci_irq_handler） | 38 |
| 1115-1180 | kick_queue / tx_tail_sync / tx_done_poll | 65 |
| 1182-1266 | SWI 中断处理（swi_ser / wdt_ser / swi_handler） | 84 |
| 1268-1399 | Debug 接口（queues_read / tx/rx_queue_read / pci_dma_rxdmad_parser） | 131 |
| 1401-1603 | RX 数据获取（get_event_buf / get_data_buf / get_data_buf_by_copy / get_buf / dequeue） | 202 |
| 1605-1738 | **pci_dma_rx_process**——RX 数据处理核心 | 133 |
| **1740-1779** | **pci_dma_rx_poll**——NAPI 轮询入口 | **40** |
| 1781-1832 | NAPI 初始化/退出函数（queue_napi_init/exit） | 51 |
| 1834-1991 | TX/RX 队列软件初始化/退出（sw_init/exit_tx/rx_queue） | 157 |
| 1992-2084 | 中断初始化/退出（preinit_irq / sw_init_host_int / sw_init/exit_irq） | 92 |
| 2086-2221 | 设备初始化/退出（preinit/sw_init/hw_init_device / init_device / init_after_fwdl） | 135 |
| 2234-2275 | start/stop / hw_exit_device / sw_exit_device / exit_device | 41 |
| 2277-2517 | TX 数据路径（add_buf / tx_queue_skb_raw / tx_mcu_queue / tx_data_queue / tx_kick） | 240 |
| 2524-2582 | TX 队列映射/辅助函数（tid_to_acq / get_txq / int_to_mcu / rx_queue_from_bus） | 58 |
| 2585-2702 | switch_node——主从节点切换 | 117 |
| 2704-2750 | 辅助函数（get_rro_mode / init_rro_addr / set_pao_sta / get_device / get_tx_token_num） | 46 |
| **2751-2813** | **ops 结构体定义**——pci_mmio_ops / pci_dma_ops / data_rxq_ops / data_cp_rxq_ops / evt_rxq_ops | **62** |

---

## 2. pci_dma_rx_poll — NAPI 轮询入口（1740-1779）

### 2.1 函数签名

```c
static int
pci_dma_rx_poll(struct napi_struct *napi, int budget)
```

- **类型**：`static`（文件内私有，不导出符号）。
- **参数**：标准 NAPI poll 回调签名——`napi` 指针和 `budget`（预算，本次轮询最多处理多少个包）。
- **返回值**：`int`，`done`——本次实际处理的包数。

### 2.2 完整逐行分析

```c
1741  static int
1742  pci_dma_rx_poll(struct napi_struct *napi, int budget)
1743  {
1744      struct pci_queue *q;
1745      struct pci_trans *trans;
1746      struct pci_irq_vector_data *vec_data;
1747      int done = 0, cur;
1748      struct pci_rx_queue *rq;
```

**第 1744-1748 行：局部变量声明**

| 变量 | 类型 | 用途 |
|------|------|------|
| `q` | `struct pci_queue *` | 通过 container_of 从 napi 获取的队列指针 |
| `trans` | `struct pci_trans *` | 通过 container_of 从 napi->dev 获取的传输层指针 |
| `vec_data` | `struct pci_irq_vector_data *` | 中断向量数据，用于完成后重新使能中断 |
| `done` | `int` | 累计已处理包数，初始 0 |
| `cur` | `int` | 单次 process 调用返回的处理数 |
| `rq` | `struct pci_rx_queue *` | RX 队列（是 pci_queue 的超集） |

---

```c
1749      trans = container_of(napi->dev, struct pci_trans, napi_dev);
1750      q = container_of(napi, struct pci_queue, napi);
1751      vec_data = &trans->vec_data[q->vec_id];
1752      rq = (struct pci_rx_queue *)q;
```

**第 1749-1752 行：从 NAPI 结构获取上下文**

- **1749 行**：`napi->dev` 指向 `trans->napi_dev`（`struct net_device`，第 511 行 `struct pci_trans` 成员，通过 `mt_init_dummy_netdev` 在 2137 行初始化）。container_of 偏移量 = 0（napi_dev 是 pci_trans 的第一个普通成员，前一个成员是 `struct mtk_bus_trans parent`）。
- **1750 行**：`napi` 嵌入在 `q->napi`（`struct pci_queue` 第 357 行成员）。container_of 取偏移得到所属的 `struct pci_queue *`。
- **1751 行**：`q->vec_id`（第 353 行，u8 类型）在 `pci_dma_queue_napi_init`（1800 行）时由 `pci_dma_get_vec_id_by_int_mask` 赋值。
- **1752 行**：将 `struct pci_queue *` 强制转为 `struct pci_rx_queue *`（队列的第一个成员是 `struct pci_queue q`，继承关系）。

---

```c
1754      q->tail = bus_get_field(to_bus_trans(trans),
1755              q->hw_didx_addr, q->hw_didx_mask);
```

**第 1754-1755 行：同步硬件 DIDX 索引**

- 读取硬件寄存器 `q->hw_didx_addr` 处的 DMA 完成索引（DMA done index），按 `q->hw_didx_mask` 取字段，存入 `q->tail`。
- `q->tail` 在软件侧表示硬件已经处理到哪个位置（驱动程序已经读取到哪里）。
- `bus_get_field` 是总线抽象层宏，展开为 `mtk_bus_read_field` → 最终调用 `pci_io_read`（39 行）。
- **锁边界**：这里没有加锁。NAPI 保证同一时刻只有一个 CPU 在执行 poll，`q->tail` 的读写不需要锁保护。
- **内存边界**：tail 是软件维护的已消费指针，head 是填充指针。队列判空条件：`(head + 1) % q_size == tail`。

---

```c
1757      mt_rcu_read_lock();
```

**第 1757 行：RCU 读锁**

- `mt_rcu_read_lock()` 是 MTK 对 `rcu_read_lock()` 的包装。
- **保护对象**：在 process 回调中可能读取的共享数据（如 `trans->` 内部的 RCU 保护结构）。

---

```c
1759      do {
1760          cur = rq->q_ops->process(trans, q, budget - done);
1761          done += cur;
1762      } while (cur && done < budget);
```

**第 1759-1762 行：核心轮询循环**

- **1760 行**：调用 `rq->q_ops->process` 函数指针，这是关键的多态调度点。
  - `rq->q_ops` 在 `pci_dma_set_rx_queue_ops`（305 行）中根据 `q->q_attr` 赋值：
    - `Q_RX_DATA_MSDU_PG` → `data_rxq_ops`（2794 行）→ `.process = pci_dma_rx_process`
    - `Q_RX_DATA` / `Q_RX_DATA_WED` → 根据 `RQ_FLAG_RX_DATA_COPY` 标志位，选 `data_cp_rxq_ops`（2801 行）或 `data_rxq_ops`（2794 行）→ `.process = pci_dma_rx_process`
    - `Q_RX_DATA_RRO` → `rro_rxq_ops`（定义在 `mtk_rro.c`，不在此文件）
    - `Q_RX_IND` → `ind_cmd_rxq_ops`（定义在 `mtk_rro.c`）
    - `Q_RX_RXDMAD_C` → `rxdmad_c_rxq_ops`（定义在 `mtk_rro.c`）
    - `Q_RX_EVENT_WM` / `Q_RX_EVENT_WA` / `Q_RX_EVENT_TX_FREE_DONE` / `Q_RX_EVENT_SDO` → `evt_rxq_ops`（2808 行）→ `.process = pci_dma_rx_process`
  - 参数 `budget - done`：剩余预算，防止一次 poll 超时。
  - **返回值**：`cur` 为本次 `process` 调用处理的包数。
  - **错误路径**：如果 process 内部出错（如 `pci_dma_dequeue` 返回 -EINVAL，表示队列为空），process 内部 break 退出循环，返回已处理的 done 数。
- **1761 行**：累加已处理包数。
- **1762 行**：继续条件——`cur` 非零（本轮有数据）且 `done < budget`（未超过预算）。当 `cur == 0` 或 `done >= budget` 时退出循环。

---

```c
1764      mt_rcu_read_unlock();
```

**第 1764 行：RCU 读锁释放**

---

```c
1766      if (done < budget) {
```

**第 1766 行：判断是否已完成全部可用数据**

- 如果 `done < budget`，说明队列已空或已处理完所有可用数据。
- 如果 `done == budget`，说明预算耗尽而队列可能仍有数据，NAPI 会再次调度。

---

```c
1767          /*sync sw idx*/
1768          q->tail = bus_get_field(to_bus_trans(trans),
1769                  q->hw_didx_addr, q->hw_didx_mask);
```

**第 1767-1769 行：再次同步 DIDX**

- 重新读取硬件 DIDX，确保在处理过程中 DMA 引擎没有提交新的数据。
- 注释说 "sync sw idx"——将软件 tail 与硬件完成索引对齐。

---

```c
1771          /* reschedule if ring is not empty */
1772          if (((q->head + 1) % q->q_size) != q->tail)
1773              return budget;
```

**第 1771-1773 行：重新调度检查**

- 检查队列是否非空：`(head + 1) % q_size != tail`。
  - 如果非空，说明在处理过程中又有新数据到达，直接返回 `budget`（通知 NAPI 子系统还需要再调度）。
  - **注意**：返回 `budget` 意味着 poll 函数"谎报"已用完预算，这会触发 NAPI 再次调用 poll，从而继续处理。

---

```c
1775          napi_complete(napi);
1776          pci_dma_irq_enable(vec_data, q->hw_int_mask);
```

**第 1775-1776 行：完成 NAPI 并重新使能中断**

- **1775 行**：`napi_complete(napi)` — 通知内核 NAPI 处理完成，将该 NAPI 从 poll list 中移除。
  - 前提是 `done < budget`。如果 `done == budget`，NAPI 不会被 complete（内核会保持其调度状态）。
- **1776 行**：`pci_dma_irq_enable(vec_data, q->hw_int_mask)` — 重新使能该队列对应的硬件中断。
  - 在 `pci_irq_handler`（1075 行）中，中断处理程序会先 disable 对应中断（1097 行：`pci_dma_irq_disable(vec_data, 1 << cur)`），然后 `napi_schedule` 触发软中断。
  - 所以在 poll 完成后必须重新 enable 中断。

---

```c
1777      }
1778      return done;
1779  }
```

**第 1777-1779 行：返回处理结果**

- 如果 `done >= budget`，跳过 NAPI complete 和中断使能（NAPI 保持运行态，后续会被再次调度）。
- 返回 `done`，NAPI 子系统用这个值判断是否需要继续调度。

---

### 2.3 函数流程图

```
pci_irq_handler (1075)
  │  读取中断状态寄存器
  │  disable 对应中断位 (1097)
  │  napi_schedule(isr_map[...]) (1106)
  ▼
pci_dma_rx_poll (1740)
  │  获取 trans/q/vec_data/rq
  │  同步 q->tail = 硬件 DIDX (1754)
  │  mt_rcu_read_lock() (1757)
  │
  │  do {
  │    cur = rq->q_ops->process(trans, q, budget - done)  ← 多态分发
  │    done += cur
  │  } while (cur && done < budget)
  │
  │  mt_rcu_read_unlock() (1764)
  │
  │  if (done < budget) {
  │    重新同步 DIDX (1768)
  │    if (队列非空) return budget;   ← 避免 race condition
  │    napi_complete(napi) (1775)
  │    pci_dma_irq_enable(...) (1776)  ← 重新使能中断
  │  }
  │  return done
  ▼
NAPI 子系统 / 中断再次触发
```

### 2.4 关键数据流

```
硬件 DMA 完成 RX → 硬件中断信号
                  → PCIe MSI/MSI-X
                  → pci_irq_handler (1075)
                  → disable 该中断位 + napi_schedule
                  → pci_dma_rx_poll (1740)
                  → rq->q_ops->process() = pci_dma_rx_process (1624)
                  → pci_dma_dequeue (1581)
                  → pci_dma_get_buf (1553)
                  → pci_dma_get_data_buf (1437) 或对应 ops
                  → pci_dma_rxdmad_parser (1340) 解析硬件描述符
                  → build_skb 构建 SKB
                  → mtk_bus_rx_process 或 workqueue 递交给上层
```

---

## 3. 函数指针展开（ops 多态链）

### 3.1 pci_rxq_ops 定义（头文件 556-563 行）

```c
struct pci_rxq_ops {
    int (*get_data)(struct pci_trans *trans, struct pci_queue *q,
                    u32 idx, struct mtk_bus_rx_info *rx_info);
    int (*process)(struct pci_trans *trans, struct pci_queue *q, int budget);
    void (*init)(struct pci_trans *trans, struct pci_rx_queue *rq);
    void (*exit)(struct pci_trans *trans, struct pci_rx_queue *rq);
};
```

4 个成员：`get_data`（获取数据）、`process`（处理轮询）、`init`（初始化队列）、`exit`（退出队列）。

### 3.2 本文件定义的 ops 实例

**data_rxq_ops**（2794-2799 行）：
- `.get_data = pci_dma_get_data_buf`（1437 行）
- `.process = pci_dma_rx_process`（1624 行）
- `.init = pci_dma_init_rx_data_queue`（770 行）
- `.exit = pci_dma_exit_rx_data_queue`（886 行）
- 用于 `Q_RX_DATA_MSDU_PG`、`Q_RX_DATA`、`Q_RX_DATA_WED`（当 `RQ_FLAG_RX_DATA_COPY` 为 0 时）

**data_cp_rxq_ops**（2801-2806 行）：
- `.get_data = pci_dma_get_data_buf_by_copy`（1485 行）
- `.process = pci_dma_rx_process`（1624 行）
- `.init = pci_dma_init_rx_data_queue`（770 行）
- `.exit = pci_dma_exit_rx_data_queue`（886 行）
- 用于 `Q_RX_DATA` / `Q_RX_DATA_WED` 当 `RQ_FLAG_RX_DATA_COPY` 置位时

**evt_rxq_ops**（2808-2813 行）：
- `.get_data = pci_dma_get_event_buf`（1402 行）
- `.process = pci_dma_rx_process`（1624 行）
- `.init = pci_dma_init_rx_event_queue`（682 行）
- `.exit = pci_dma_exit_rx_event_queue`（862 行）
- 用于事件队列（`Q_RX_EVENT_WM` / `Q_RX_EVENT_WA` / `Q_RX_EVENT_TX_FREE_DONE` / `Q_RX_EVENT_SDO`）

### 3.3 其他文件中定义的 ops 实例（声明在 mtk_rro.h 第 299-301 行）

- **rro_rxq_ops**：用于 `Q_RX_DATA_RRO`，定义在 `mtk_rro.c`
- **ind_cmd_rxq_ops**：用于 `Q_RX_IND`，定义在 `mtk_rro.c`
- **rxdmad_c_rxq_ops**：用于 `Q_RX_RXDMAD_C`，定义在 `mtk_rro.c`

### 3.4 process 函数指针的统一性

**所有 5 个 ops 实例的 `.process` 都指向 `pci_dma_rx_process`**（1624 行）。

差异仅在 `.get_data` 方法上：
- `data_rxq_ops` → `pci_dma_get_data_buf`：标准数据路径，dma_unmap + refill
- `data_cp_rxq_ops` → `pci_dma_get_data_buf_by_copy`：数据复制路径（`RQ_FLAG_RX_DATA_COPY`），额外使用 token 管理器 + memcpy
- `evt_rxq_ops` → `pci_dma_get_event_buf`：事件路径，refill 后通过 cb 传递
- `rro_rxq_ops` → 实现未在此文件
- `ind_cmd_rxq_ops` → 实现未在此文件
- `rxdmad_c_rxq_ops` → 实现未在此文件

### 3.5 pci_dma_ops 结构体（2760-2792 行）

`struct mtk_bus_dma_ops pci_dma_ops` 是本文件注册给上层的总线 DMA 操作表，共 27 个成员，涵盖资源管理、初始化和 TX/RX 数据路径。

**pci_dma_ops 成员分类**：

| 类别 | 函数指针 | 对应实现 | 功能 |
|------|---------|---------|------|
| 资源管理 | `.alloc_resource` | `pci_dma_alloc_resource` (510) | 分配 DMA 资源 |
| | `.free_resource` | `pci_dma_free_resource` (577) | 释放 DMA 资源 |
| 设备生命周期 | `.preinit_device` | `pci_dma_preinit_device` (2114) | 设备预初始化 |
| | `.init_device` | `pci_dma_init_device` (2204) | 设备初始化 |
| | `.exit_device` | `pci_dma_exit_device` (2269) | 设备退出 |
| | `.init_after_fwdl` | `pci_dma_init_after_fwdl` (2224) | 固件下载后初始化 |
| | `.start` | `pci_dma_start` (2235) | 启动 DMA |
| | `.stop` | `pci_dma_stop` (2243) | 停止 DMA |
| TX 路径 | `.tx_mcu_queue` | `pci_dma_tx_mcu_queue` (2418) | MCU TX 队列 |
| | `.request_tx` | `pci_dma_request_tx` (2432) | 请求 TX 资源 |
| | `.tx_data_queue` | `pci_dma_tx_data_queue` (2453) | TX 数据入队 |
| | `.tx_kick` | `pci_dma_tx_kick` (2497) | 触发 TX 发送 |
| | `.tx_free` | `pci_dma_tx_free` (2520) | TX 释放（空实现） |
| | `.get_txq` | `pci_dma_get_txq` (2532) | 获取 TX 队列 |
| | `.get_tx_token_num` | `pci_dma_get_tx_token_num` (2744) | 获取 TX token 数量 |
| IRQ | `.irq_handler` | `pci_irq_handler` (1076) | 中断处理（共享模式） |
| | `.int_to_mcu` | `pci_dma_int_to_mcu` (2561) | 向 MCU 发送中断 |
| 队列管理 | `.queues_read` | `pci_queues_read` (1318) | 读取队列状态（debugfs） |
| | `.set_queue_ops` | `pci_dma_set_queue_ops` (369) | 设置队列 ops |
| | `.set_free_notify_version` | `pci_dma_set_free_notify_ver` (386) | 设置释放通知版本 |
| | `.pause_trxq` | `pci_dma_pause_trxq` (1571) | 暂停 TX/RX 队列 |
| | `.init_sw_rxq` | `pci_dma_sw_init_rx_queue_from_bus` (2570) | 软件 RX 队列初始化 |
| | `.exit_sw_rxq` | `pci_dma_sw_exit_rx_queue_from_bus` (2578) | 软件 RX 队列退出 |
| 主从模式 | `.match` | `pci_dma_match` (2369) | 匹配主从设备 |
| | `.chip_attached` | `pci_dma_chip_attached` (2352) | 芯片挂载回调 |
| | `.switch_node` | `pci_dma_switch_node` (2586) | 主从节点切换 |
| RRO | `.get_rro_mode` | `pci_get_rro_mode` (2705) | 获取 RRO 模式 |
| | `.init_rro_addr_elem_by_seid` | `pci_init_rro_addr_elem_by_seid` (2713) | 初始化 RRO 地址元素 |
| STA | `.set_pao_sta_info` | `pci_set_pao_sta_info` (2722) | 设置 PAO STA 信息（空实现） |
| | `.set_pn_check` | `pci_set_pn_check` (2729) | 设置 PN 检查（空实现） |
| | `.get_device` | `pci_dma_get_device` (2735) | 获取 PCI 设备指针 |

---

## 4. 条件编译全分支覆盖

### 4.1 CONFIG_HWIFI_RX_PROCESS_WORKQUEUE

**这个宏控制 RX 数据是否通过工作队列异步处理**。

**启用时（`#ifdef` 分支）**：
- `pci_rx_queue` 增加了 5 个成员：
  - `struct rx_offload_desc rx_offload`（配置：kfifo_size / kfifo_enable）
  - `struct workqueue_struct *bus_rx_process_wq`（工作队列）
  - `struct delayed_work bus_rx_process_work`（延迟工作）
  - `DECLARE_KFIFO_PTR(bus_rx_process_fifo, struct mtk_rx_process)`（kfifo 缓冲）
  - `int work_on_cpu`（绑定 CPU）
- `pci_dma_set_rx_queue_desc`（282 行）额外初始化 `rq->rx_offload`（296-299 行）
- 新增函数（721-767 行）：`pci_dma_rx_process_work` / `pci_dma_init_rx_process_work` / `pci_dma_exit_rx_process_work`
- `pci_dma_rx_process`（1624 行）中，第 1641-1647 行检查 kfifo 是否满（满则 mdelay 5ms），第 1708-1720 行将 SKB 放入 kfifo 或直接调用 `mtk_bus_rx_process`，第 1730-1732 行触发工作队列

**禁用时（`#else` 分支）**：
- `pci_dma_rx_process` 第 1734 行直接调用 `mtk_bus_rx_poll`（而不是通过 workqueue）
- 无 kfifo 分配和 workqueue 初始化

### 4.2 CONFIG_HWIFI_64BIT_SUPPORT

启用时在以下位置添加高位地址处理：
- `fill_rxd`（75-78 行）：`RXDMAD_SDP0_H` 字段设置
- `pci_dma_hw_init_queue_cmm`（955-957 行）：`BASE_PTR_EXT` 字段设置
- `pci_dma_rxdmad_parser`（1349-1350 行）：高 4 位地址拼接
- `pci_dma_add_buf`（2291-2303 行）：TX 两个段的 SDP0_H / SDP1_H 字段

### 4.3 CONFIG_HWIFI_DBG_ISR

- `pci_irq_handler`（1085-1086 行）：统计 ISR 触发次数
- `pci_irq_handler`（1100-1104 行）：按 map_idx 分别统计 legacy_ring 和 rss_ring 的中断计数

### 4.4 内核版本条件

- `pci_dma_rx_pkt_alloc`（635-643 行）：`KERNEL_VERSION(4, 10, 0)` 决定使用 `page_frag_alloc` 还是 `__alloc_page_frag`
- `pci_rx_queue_page_drain`（850-856 行）：`LINUX_VERSION_CODE 4.10 / 4.3` 决定使用哪种 page 释放 API

---

## 5. NAPI 注册链

### 5.1 注册时序

```
pci_dma_init_device (2204)
  └─ pci_dma_sw_init_device (2133)
       ├─ mt_init_dummy_netdev(&trans->napi_dev)  (2137)
       ├─ pci_dma_sw_init_tx_queue (1859)
       │    └─ for each TXQ:
       │         pci_dma_queue_napi_init(trans, q, i, pci_dma_tx_done_poll) (1873)
       │              └─ netif_napi_add_weight(&trans->napi_dev, &q->napi,
       │                     pci_dma_tx_done_poll, NAPI_POLL_WEIGHT) (1812)
       │              └─ napi_enable(&q->napi) (1813)
       ├─ pci_dma_sw_init_rx_queue (1943)
       │    └─ for each RXQ:
       │         pci_dma_queue_napi_init(trans, q, i, pci_dma_rx_poll) (1958)
       │              └─ netif_napi_add_weight(&trans->napi_dev, &q->napi,
       │                     pci_dma_rx_poll, NAPI_POLL_WEIGHT) (1812)
       │              └─ napi_enable(&q->napi) (1813)
       ├─ pci_dma_sw_init_mcu2host_swi (1902)
       │    └─ netif_napi_add_weight(..., pci_dma_swi_handler) (1915)
       │    └─ napi_enable(&trans->swi_napi) (1916)
       └─ pci_dma_sw_init_irq (2027)
            └─ request_irq(irq, mtk_bus_dma_irq_handler, ...) (2057)
```

### 5.2 NAPI 与中断的映射关系

- 每个 TX/RX 队列有自己的 `struct napi_struct`（嵌入在 `struct pci_queue` 中，第 357 行）。
- 中断处理程序 `pci_irq_handler`（1076 行）通过 `trans->isr_map[map_idx][cur]`（第 1106 行）找到对应 NAPI 并调用 `napi_schedule`。
- `isr_map` 是一个二维数组（`struct napi_struct *isr_map[MAX_MAP_IDX][MAX_ISR_NUM]`，第 537 行），在 `pci_dma_queue_napi_init`（1811 行）中赋值。
- 中断位图与 NAPI 的对应关系在 `pci_dma_get_vec_id_by_int_mask`（1782 行）中通过 `hw_int_mask` 的 bit 位置确定。

---

## 6. 锁与内存边界

### 6.1 锁使用汇总

| 锁对象 | 类型 | 初始化位置 | 保护范围 |
|--------|------|-----------|---------|
| `q->lock` | spinlock_t | `pci_dma_alloc_tx_queue` (258) / `pci_dma_alloc_rx_queue` (457) | 队列 head/tail 操作、add_buf |
| `tq->done_lock` | spinlock_t | `pci_dma_alloc_tx_queue` (259) | TX done 状态（仅 TX 队列） |
| `trans->irq_lock` | spinlock_t | `pci_dma_alloc_resource` (547) | 中断掩码寄存器访问（`pci_dma_set_irq_mask` 96 行） |

**重点**：`pci_dma_rx_poll` 本身不使用自旋锁，因为：
1. NAPI 保证同一 CPU 上同一 NAPI 不会并发执行
2. 不同 RX 队列的 NAPI 可能在不同 CPU 上并行，但操作的是不同的 `q`，不存在竞争
3. `q->tail` 仅在本 NAPI 上下文中修改，`q->head` 在 `pci_dma_get_buf`（1565 行）中修改

### 6.2 内存屏障

- `pci_dma_add_buf`（2328 行）：`smp_wmb()` 在写入 desc 字段后、更新 q->head 前，确保 DMA 描述符对硬件可见后才更新生产者指针。
- `fill_rxd`（71-86 行）和 `pci_dma_rxdmad_parser`（1340 行）使用 `READ_ONCE`/`WRITE_ONCE` 避免编译器优化导致的撕裂读/写。

### 6.3 环形缓冲区边界

```
队列大小: q_size (u16, 头文件第 346 行)
head: 生产者指针，驱动填充数据后递增
tail: 消费者指针（对于 RX），同步自硬件 DIDX 寄存器

队列满: (head + 1) % q_size == tail    ← 留一个空位区分满/空
队列空检测（dequeue 1592 行）：if (idx == q->tail) return -EINVAL;
```

---

## 7. 关键数据结构一览

### 7.1 struct pci_trans（头文件 509-554 行）

PCI 传输层的核心结构体，包含：
- `struct mtk_bus_trans parent`（父类，必须第一个成员）
- `struct net_device napi_dev`（虚拟 net_device，用于 NAPI 注册）
- `struct pci_dev *pdev`（内核 PCI 设备）
- `struct pci_rx_queue *rxq`（RX 队列数组）
- `struct pci_tx_queue *txq`（TX 队列数组）
- `struct napi_struct *isr_map[MAX_MAP_IDX][MAX_ISR_NUM]`（中断位 → NAPI 映射表）
- `struct pci_chip_ops *chip_ops`（芯片特定操作）
- 各种寄存器地址和配置参数

### 7.2 struct pci_rx_queue（头文件 386-415 行）

继承 `struct pci_queue`（第一个成员 `q`），增加：
- `struct page_frag_cache rx_page`（页面分配缓存）
- `unsigned long rq_flags`（`RQ_FLAG_*` 标志位）
- `struct pci_rxq_ops *q_ops`（多态操作表）
- `struct sk_buff *rx_frag_head`（分片聚合）
- `u8 magic_cnt`（magic 计数，防重放）
- 条件编译增加的 workqueue 和 kfifo 相关成员

### 7.3 struct pci_queue（头文件 330-359 行）

通用队列结构：
- `q_attr`：队列属性（`Q_RX_DATA`、`Q_RX_EVENT_*` 等枚举）
- `head/tail`：生产者/消费者索引
- `hw_desc_base/hw_cidx_addr/hw_didx_addr`：硬件寄存器地址
- `struct pci_dma_cb *cb`：DMA 控制块数组
- `struct pci_dma_buf desc_ring`：描述符环的 DMA buffer
- `struct napi_struct napi`：嵌入的 NAPI 结构

---

## 8. EXPORT_SYMBOL / 外部符号边界

### 8.1 本文件未使用 EXPORT_SYMBOL

全文搜索后确认，`mtk_pci_dma.c` 没有任何 `EXPORT_SYMBOL` 调用。所有函数都是 `static`（文件内私有）或非 static（供同目录下其他文件引用）。

### 8.2 非 static 符号（供外部引用）

| 符号 | 行号 | 声明位置（头文件） |
|------|------|-------------------|
| `fill_rxd` | 66 | `mtk_pci_dma.h:699`（extern inline） |
| `rx_pkt_total_size` | 617 | `mtk_pci_dma.h:712`（extern inline） |
| `pci_dma_rx_pkt_alloc` | 628 | `mtk_pci_dma.h:696`（extern） |
| `pci_dma_kick_queue` | 1115 | `mtk_pci_dma.h:701`（extern inline） |
| `pci_dma_rx_process` | 1624 | `mtk_pci_dma.h:703`（extern） |
| `pci_dma_gather_frag` | 1605 | `mtk_pci_dma.h:709`（extern） |
| `pci_dma_init_rx_data_queue` | 769 | `mtk_pci_dma.h:705`（extern） |
| `pci_dma_exit_rx_data_queue` | 885 | `mtk_pci_dma.h:707`（extern） |
| `data_rxq_ops` | 2794 | `mtk_pci_dma.h:689`（extern） |
| `data_cp_rxq_ops` | 2801 | `mtk_pci_dma.h:690`（extern） |
| `evt_rxq_ops` | 2808 | `mtk_pci_dma.h:691`（extern） |
| `pci_dma_ops` | 2760 | `mtk_pci_dma.h:693`（extern） |
| `pci_mmio_ops` | 2751 | `mtk_pci_dma.h:694`（extern） |

### 8.3 return/错误路径汇总

| 函数 | 错误条件 | 返回值 | 错误处理 |
|------|---------|--------|---------|
| `pci_dma_alloc_tx_queue` (243) | kzalloc 失败 | -ENOMEM | goto err |
| `pci_dma_alloc_rx_queue` (442) | kzalloc 失败 | -ENOMEM | goto err |
| `pci_dma_tx_alloc_cb` (194) | dma_alloc_coherent 失败 | -ENOMEM | goto err |
| `pci_dma_rx_alloc_cb` (394) | dma_alloc_coherent 失败 | -ENOMEM | goto err |
| `pci_dma_set_rx_queue_ops` (305) | 无法识别的 q_attr | -EINVAL | 无 cleanup |
| `pci_dma_get_data_buf_by_copy` (1485) | tk_entry_find 失败 | ret | goto err（put_page new_pkt）|
| `pci_dma_get_data_buf` (1437) | pkt_alloc 失败 | -ENOMEM | 无 cleanup（函数内 return）|
| `pci_dma_get_event_buf` (1402) | pkt_alloc 失败 | -ENOMEM | 无 cleanup |
| `pci_dma_chip_ops_sanity` (2341) | ops 缺少必要函数 | -EINVAL | 无 cleanup |
| `pci_dma_sw_init_irq` (2027) | 中断分配失败 | nvec（负数）或 ret | goto err 释放已注册 IRQ |

### 8.4 外部引用的函数/结构体

| 符号 | 定义位置 | 用途 |
|------|---------|------|
| `rro_rxq_ops` | `mtk_rro.c` | RRO RX 队列 ops |
| `ind_cmd_rxq_ops` | `mtk_rro.c` | Indication 命令队列 ops |
| `rxdmad_c_rxq_ops` | `mtk_rro.c` | RXDMAD_C 队列 ops |
| `mtk_bus_rx_process` | `bus.c`/`bus.h` | RX 数据上报（非 workqueue 路径） |
| `mtk_bus_rx_poll` | `bus.c`/`bus.h` | RX 轮询后处理（非 workqueue 路径的 else 分支） |
| `mtk_bus_dma_irq_handler` | `bus.c`/`bus.h` | 共享 DMA 中断处理程序包装 |
| `mtk_rx_tk_request_entry` | RX token manager | 分配 RX token |
| `mtk_rx_tk_entry_find` | RX token manager | 查找 RX token |

---

## 9. NAPI 轮询与中断频率控制

### 9.1 中断 → NAPI → 中断 re-enable 的闭环

```
(1) 硬件中断到达
    └─ irq_handler: 读 int_sts, disable 该 bit, napi_schedule
(2) ksoftirqd 调用 napi->poll = pci_dma_rx_poll
    └─ 处理数据
    └─ 空闲时 napi_complete + pci_dma_irq_enable
(3) 中断重新使能，等待下一批数据
```

### 9.2 中断频率控制机制

- **中断 coalescing**：通过 `int_mask_map[].int_ena_mask` 控制哪些中断位被使能。
- **NAPI 预算**：`NAPI_POLL_WEIGHT`（标准值 64），决定一次 poll 最多处理多少包。
- **IRQ disable 在 handler 中**：`pci_dma_irq_disable(vec_data, 1 << cur)`（1097 行）在中断触发后立即 disable，在 NAPI complete 时才 re-enable，实现了中断节流。

---

## 10. 与上方驱动的接口

### 10.1 数据流

```
mtk_hwifi (硬件抽象层)
  │ 调用 pci_dma_ops->tx_data_queue (TX)
  │ 调用 pci_dma_ops->tx_kick (TX 触发)
  │ 通过 mtk_bus_rx_process 接收 RX
  ▼
pci_dma_ops (mtk_pci_dma.c)
  │ pci_dma_tx_data_queue (2453) — TX 数据入队
  │ pci_dma_rx_process (1624) — RX 数据处理
  │ pci_irq_handler (1076) — 中断处理
  ▼
PCIe 硬件 → MT7992 芯片
```

### 10.2 加载关系

本文件属于 `mtk_hwifi.ko` 驱动模块的一部分（与 `mtk_pci.ko` 的 `pci_main_dev.c` 配合使用），在 PCIe probe 过程中初始化设备、注册中断、建立 NAPI。不单独编译为模块。

---

## 11. 风险点与注意事项

1. **内存泄露风险**：`pci_dma_tx_alloc_cb`（194 行）在 dma_alloc_coherent 失败后 goto err，但之前 `kcalloc` 分配的 `q->cb` 没有被释放（虽然 err 最终返回 -ENOMEM，上层可能也做 cleanup）。`pci_dma_rx_alloc_cb`（394 行）同样问题。

2. **get_data 错误处理差异**：`pci_dma_get_data_buf`（1437 行）和 `pci_dma_get_event_buf`（1402 行）在 `pci_dma_rx_pkt_alloc` 失败时直接 return -ENOMEM，不做 dma_unmap 和 refill。这会导致该 descriptor 卡住，直到队列被重建。

3. **中断丢失风险**：`pci_dma_rx_poll` 第 1772 行的 race check 如果漏判，可能在 napi_complete 后到 irq_enable 之前的窗口期丢失中断。第 1772 行的二次 DIDX 同步就是为了缩小这个窗口。

4. **条件编译两套路径的行为差异**：`CONFIG_HWIFI_RX_PROCESS_WORKQUEUE` 启用时，RX 数据走 kfifo + workqueue 路径（增加一次拷贝和延迟）；禁用时在 NAPI 上下文中直接调用 `mtk_bus_rx_process`，可能会增加 NAPI 处理时间。两套路径的切换需要验证实际效果。

5. **page_frag_alloc 的 CPU 亲和性**：`pci_dma_rx_pkt_alloc`（636 行）使用 `page_frag_alloc` 分配 RX buffer，这是 per-CPU 的页面缓存。NAPI poll 函数所在 CPU 决定了从哪个 CPU 的缓存分配，可能影响 cache locality。

6. **RCU 读锁内的 process 调用**（1757-1764 行）：`pci_dma_rx_process` 内部可能调用 `build_skb`、内存分配等操作。RCU 读锁内通常不允许调度（sleep），但 `build_skb` 在原子上下文中一般可工作。这是一个潜在的隐患，需要确认 `mt_rcu_read_lock` 是否等同于标准 `rcu_read_lock`。

7. **didx_mask 字段**：第 1755 行和第 1769 行使用 `q->hw_didx_mask` 从硬件 DIDX 寄存器中提取 tail 值。如果 mask 配置不正确（比如队列大小变化时 mask 未同步更新），可能导致 tail 值错误。`hw_didx_mask` 的值在 `pci_dma_set_queue_common`（164 行）中从 `cmm->hw_didx_mask` 复制。

---

## 12. 阅读日志

| 时间 | 操作 |
|------|------|
| 2026-07-12 | `Read` mtk_pci_dma.c 全部 2813 行，分 10 次递进阅读 |
| 2026-07-12 | `Read` mtk_pci_dma.h 全部 714 行 |
| 2026-07-12 | `Read` mtk_rro.h 全部 321 行 |
| 2026-07-12 | 完成全追溯分析并写入本文件 |
