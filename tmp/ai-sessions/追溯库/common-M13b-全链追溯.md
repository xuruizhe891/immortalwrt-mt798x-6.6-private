# common/M13b 全链追溯报告

> 追溯日期：2026-07-11
> 目标文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/` 下的 `token.c` (734行) 和 `txs.c` (421行)
> 结构体定义：`include/token.h` (206行)、`include/txs.h` (110行)
> 上层头文件：`include/hw_ctrl/cmm_chip.h`、`include/wlan_tr.h`、`include/hdev_ctrl.h`、`include/tr.h` 等

---

# 第一部分：token.c — Token 队列管理（TX/RX DMA 缓冲区生命周期）

## 0. 核心数据结构

### `struct token_tx_pkt_entry`（`include/token.h:68`）
```c
struct token_tx_pkt_entry {
    PNDIS_PACKET pkt_buf;            // NDIS 数据包指针（Windows 遗留类型）
    NDIS_PHYSICAL_ADDRESS pkt_phy_addr;  // DMA 物理地址
    size_t pkt_len;                  // 数据包长度
    UINT16 wcid;                     // Wireless Client ID
    UINT8 Type;                      // TOKEN_NONE/TOKEN_TX_DATA/TOKEN_TX_MGT
#if defined(CONFIG_HOTSPOT) || defined(CONFIG_PROXY_ARP)
    BOOLEAN Reprocessed;             // 条件编译
#endif
} ____cacheline_aligned;             // 64 字节对齐
```

### `struct token_tx_pkt_queue`（`include/token.h:93`）
```c
struct token_tx_pkt_queue {
    BOOLEAN token_inited;            // 初始化状态标志
    UINT8 band_idx;                  // Band 索引 (0/1)
    NDIS_SPIN_LOCK enq_lock;         // 入队自旋锁（实际为 spinlock_t）
    NDIS_SPIN_LOCK deq_lock;         // 出队自旋锁（分离锁，减少竞争）
    INT16 id_head;                   // free_id 环形缓冲头指针
    INT16 id_tail;                   // free_id 环形缓冲尾指针
    UINT32 pkt_tkid_max;             // 最大 token ID
    UINT32 pkt_tkid_invalid;         // 无效 token 标记值
    UINT32 pkt_tkid_cnt;             // token 总数
    UINT32 pkt_tkid_aray;            // free_id 数组大小 = pkt_tkid_cnt + 1
    UINT16 *free_id;                 // 空闲 token ID 环形缓冲区（动态分配）
    struct token_tx_pkt_entry *pkt_token;  // token 条目数组（动态分配）
    UINT32 low_water_mark;           // 低水位线（背压触发阈值）
    UINT32 high_water_mark;          // 高水位线
    ULONG token_state;               // bit0: TX_TOKEN_LOW/TX_TOKEN_HIGH
    UINT32 token_full_cnt;           // 满队列计数
    atomic_t free_token_cnt;         // 空闲 token 原子计数
    UINT32 total_enq_cnt;            // 总入队计数
    UINT32 total_deq_cnt;            // 总出队计数
    UINT32 total_back_cnt;           // 总退回计数
    UINT32 total_enq_cnt_per_band[2];// 每 band 入队计数
    struct tx_free_notify_deep_stat deep_stat[12];  // 深度统计
};
```

### `struct token_rx_pkt_queue`（`include/token.h:123`）
```c
struct token_rx_pkt_queue {
    struct token_rx_pkt_entry *pkt_token;  // RX token 条目数组
    atomic_t cur_free_idx;                 // 当前空闲索引（原子）
    UINT32 pkt_tkid_cnt;                   // token 总数
};
```

### `struct token_rx_pkt_entry`（`include/token.h:118`）
```c
struct token_rx_pkt_entry {
    PNDIS_PACKET pkt_buf;           // NDIS 数据包
    RTMP_DMABUF dma_buf;            // DMA 缓冲区描述符
} ____cacheline_aligned;
```

### `PKT_TOKEN_CB`（`include/token.h:163`）
```c
typedef struct _PKT_TOKEN_CB {
    UINT8 que_nums;                          // 队列数量（1 或 2）
    struct token_tx_pkt_queue que[2];         // TX 队列（固定 2 槽位）
    struct token_rx_pkt_queue rx_que;         // RX 队列
    VOID *pAd;                                // 指向 RTMP_ADAPTER
    UINT8 dbg;                                // 调试标志位
} PKT_TOKEN_CB;
```

---

## 1. 初始化路径：`token_init()` → `token_tx_init()` → `(token_tx_queue_init | token_tx_two_queues_init)`

### 调用链 1A：`token_init(VOID **ppPktTokenCb, VOID *pAd)`（L690–715）
**入口**：提供给外部模块的 token 子系统初始化入口。
```c
INT token_init(VOID **ppPktTokenCb, VOID *pAd)
{
    PKT_TOKEN_CB *cb;
    RTMP_ADAPTER *ad = (RTMP_ADAPTER *)pAd;
    
    os_alloc_mem(pAd, (UCHAR **)&cb, sizeof(PKT_TOKEN_CB));  // L696: 分配 PKT_TOKEN_CB
    if (!cb) {
        // L699-701: 分配失败 → 返回 NDIS_STATUS_RESOURCES
        return NDIS_STATUS_RESOURCES;
    }
    NdisZeroMemory(cb, sizeof(PKT_TOKEN_CB));   // L704: 清零
    cb->pAd = pAd;                               // L705: 记录 pAd
    *ppPktTokenCb = cb;                          // L707: 输出指针
    
    ret = token_tx_init(cb, ad);                 // L709: → 1B
    if (ret == NDIS_STATUS_SUCCESS)
        ret = token_rx_init(cb, ad);             // L712: → 1E
    return ret;                                  // L714
}
```

| 关键点 | 详情 |
|---|---|
| 返回值处理 | 调用者必须检查返回值；tx_init 失败则 rx_init 不执行 |
| 内存分配 | `os_alloc_mem(pAd, ...)` — pAd 传入用于 NUMA 感知分配 |
| 错误路径 | L699-701: 只打日志，无清理（因为 cb==NULL 没什么可清理） |

---

### 调用链 1B：`token_tx_init(PKT_TOKEN_CB *cb, RTMP_ADAPTER *ad)`（L416–454）
**逻辑**：根据芯片能力决定使用单队列还是双队列。
```c
static INT token_tx_init(PKT_TOKEN_CB *cb, RTMP_ADAPTER *ad)
{
    RTMP_CHIP_CAP *cap = hc_get_chip_cap(ad->hdev_ctrl);  // L418: 获取芯片能力
    BOOLEAN multi_token_ques = ...                         // L428-431: 多队列判断
    // DBDC 模式 + 不支持 WHNAT + 芯片支持多队列 → 2 队列
    // 否则 → 1 队列
    
    if (multi_token_ques) {
        cb->que_nums = 2;
        for (i = 0; i < cb->que_nums; i++) {
            que = &cb->que[i];
            ret = token_tx_two_queues_init(ad, i, que);   // → 1C
            if (ret != NDIS_STATUS_SUCCESS)
                return ret;                               // L439: 提前返回
        }
    } else {
        cb->que_nums = 1;
        que = &cb->que[0];
        ret = token_tx_queue_init(ad, que);                // → 1D
        if (ret != NDIS_STATUS_SUCCESS)
            return ret;
    }
    
    if (cap->txd_flow_ctl)                                // L449: 条件开启 TXD 流控
        MtCmdCr4Set(ad, WA_SET_OPTION_TXD_FLOW_CTRL, 1, 0);  // L450: 外部边界 — MCU 命令
    
    return ret;
}
```

| 关键点 | 详情 |
|---|---|
| 条件编译 | `#ifdef WHNAT_SUPPORT` (L422-426) — 若开启 WHNAT 则 multi_token_ques 还需满足 `!PD_GET_WHNAT_ENABLE()` |
| 错误传播 | 任一队列初始化失败 → 整体失败并以当前状态返回（已初始化的队列不做回滚） |
| **静默错误** | L438/L445: `return ret` 但不销毁已经成功的队列（内存泄漏风险） |
| 外部边界 | `hc_get_chip_cap()` — 定义在 `hw_ctrl/hdev_ctrl.c`，声明在 `include/hdev_ctrl.h:229` |
| 外部边界 | `MtCmdCr4Set()` — MCU 命令接口，有源码 |

---

### 调用链 1C：`token_tx_two_queues_init(RTMP_ADAPTER *pAd, UINT8 qidx, struct token_tx_pkt_queue *que)`（L69–168）
**用途**：DBDC 双频并发模式下，每个 band 使用独立的 token 池。

#### 步骤拆解：

| 行号 | 操作 | 备注 |
|---|---|---|
| L77-81 | NULL 指针检查 | 返回 NDIS_STATUS_FAILURE |
| L83 | `token_inited == FALSE` 判断 | 防止二次初始化 |
| L86-98 | 分配 token ID 范围 | qidx==0: `band0_token_cnt-1` 个；qidx==1: `token_tx_cnt - band0_token_cnt` 个 |
| L103-104 | `NdisAllocateSpinLock(&que->enq_lock)` + `&que->deq_lock` | 两个独立自旋锁 |
| L106-107 | `id_head=0; id_tail=pkt_tkid_cnt` | 初始状态：所有 token 都是空闲的 |
| L109-115 | `os_alloc_mem(&que->free_id, UINT16 * pkt_tkid_aray)` | **分配失败 → 标记 token_inited=TRUE 并返回 NDIS_STATUS_RESOURCES** |
| L118-124 | `os_alloc_mem(&que->pkt_token, ...)` | **分配失败 → 同样标记 token_inited=TRUE 并返回 NDIS_STATUS_RESOURCES** |
| L128-134 | 填充 free_id 环形缓冲 | qidx==0: 0~band0_token_cnt-1；qidx==1: band0_token_cnt~... |
| L135 | `free_id[pkt_tkid_cnt] = pkt_tkid_invalid` | 环形缓冲哨兵值 |
| L136 | `atomic_set(&free_token_cnt, pkt_tkid_cnt)` | 原子计数器初始化 |
| L137-140 | 清零入/出/退计数，设置 band_idx | |
| L141-142 | 设置低/高水位线 | high=low+10 |
| L143 | `clear_bit(TX_TOKEN_LOW, &token_state)` | 初始状态：非 LOW |
| L145-148 | 初始化深度统计 | 12 级边界统计 |
| L150 | `token_inited = TRUE` | 完成标记 |

| 关键点 | 详情 |
|---|---|
| **BUG 特征** | L111/L120: 分配失败时设置 `que->token_inited = TRUE` 后再 return。这意味着外部调用者的清理路径 (`token_tx_queue_destroy`) 会尝试访问未初始化的 `que->free_id` / `que->pkt_token`（它们可能为 NULL），但 destroy 中已有 `if (que->free_id)` / `if (que->pkt_token)` 保护 |
| SpinLock 泄漏 | L111 路径：free_id 分配失败 → spinlock 已创建但不走 destroy → 自旋锁泄漏 |
| L158-165 | 二次初始化检测：仅打印错误日志，不返回错误 |

---

### 调用链 1D：`token_tx_queue_init(RTMP_ADAPTER *pAd, struct token_tx_pkt_queue *que)`（L170–258）
**用途**：单队列模式（非 DBDC 或 WHNAT 开启时）。
流程与 double queue 版高度相似，区别：
- 单队列：token ID 范围是 `0 ~ token_tx_cnt-1`
- `#ifdef WHNAT_SUPPORT` (L186-191): 若硬件 WHNAT 开启，则从 `token_tx_cnt` 中减去 `hw_tx_token_cnt`，预留硬件路径的 token
- free_id 填充为 `idx = idx`（L225-226），无 band 偏移

| 关键点 | 详情 |
|---|---|
| 条件编译 | `#ifdef WHNAT_SUPPORT` + `IS_ASIC_CAP(pAd, fASIC_CAP_WHNAT)` + `PD_GET_WHNAT_ENABLE()` — 三个条件全满足才分流 |
| 与双队列相同 | 同样有 `token_inited=TRUE` 后返回错误的模式，同样有自旋锁泄漏风险 |

---

### 调用链 1E：`token_rx_init(PKT_TOKEN_CB *cb, RTMP_ADAPTER *ad)`（L576–593）
**用途**：初始化 RX token 池。
```c
static INT token_rx_init(PKT_TOKEN_CB *cb, RTMP_ADAPTER *ad)
{
    atomic_set(&que->cur_free_idx, 0);                         // L582
    que->pkt_tkid_cnt = cap->tkn_info.token_rx_cnt;           // L583
    os_alloc_mem(ad, (UCHAR **)&que->pkt_token, ...);          // L584
    if (!que->pkt_token)                                       // L585-589
        return NDIS_STATUS_RESOURCES;                          // 只返回错误，不清零任何东西
    os_zero_mem(que->pkt_token, ...);                          // L590
    return NDIS_STATUS_SUCCESS;
}
```
| 关键点 | 详情 |
|---|---|
| 错误路径 | L585-589: 分配失败直接返回，不重置 `cur_free_idx` |
| RX 无 spinlock | RX 队列不使用自旋锁，依赖 `cur_free_idx` 的原子操作 |

---

## 2. 销毁路径：`token_deinit()` → `token_tx_deinit()` → `token_tx_queue_destroy()` + `token_rx_deinit()`

### 调用链 2A：`token_deinit(PKT_TOKEN_CB **ppPktTokenCb)`（L717–734）
```c
INT token_deinit(PKT_TOKEN_CB **ppPktTokenCb)
{
    PKT_TOKEN_CB *cb = *ppPktTokenCb;
    if (cb == NULL) return NDIS_STATUS_FAILURE;  // L722-723
    
    ret = token_tx_deinit(cb);                    // L725: → 2B
    if (!ret)                                     // L727: ret==0 时才执行 rx_deinit
        ret = token_rx_deinit(cb);                // L727: → 2C
    os_free_mem((VOID *)cb);                      // L730
    *ppPktTokenCb = NULL;                         // L731
    return ret;
}
```
| 关键点 | 详情 |
|---|---|
| 返回值语义 | `ret` 的语义不统一：`NDIS_STATUS_SUCCESS=0`，但 `token_tx_queue_destroy` 返回的是 `NDIS_STATUS_SUCCESS=0`，`token_rx_deinit` 返回 `NDIS_STATUS_SUCCESS=0`。这里 `if (!ret)` 用 0 判断是对的 |
| 空指针保护 | L722: cb==NULL 检查 |

---

### 调用链 2B：`token_tx_deinit(PKT_TOKEN_CB *cb)`（L401–413）
```c
static INT token_tx_deinit(PKT_TOKEN_CB *cb)
{
    for (i = 0; i < cb->que_nums; i++) {
        que = &cb->que[i];
        ret = token_tx_queue_destroy(cb, que);    // → 2B1
    }
    return ret;   // 只保留最后一次 destroy 的结果
}
```
| 关键点 | 详情 |
|---|---|
| 仅保留最后返回值 | L412: 若 que[0] 失败、que[1] 成功，覆盖为成功 |
| 不跳出 | 即使某个队列 destroy 失败仍继续 |

---

### 调用链 2B1：`token_tx_queue_destroy(PKT_TOKEN_CB *pktTokenCb, struct token_tx_pkt_queue *que)`（L28–64）

| 行号 | 操作 | 备注 |
|---|---|---|
| L36 | `if (que->token_inited == TRUE)` | 保护未初始化的队列 |
| L39 | `OS_SEM_LOCK(&que->enq_lock)` | 入队锁 → `spin_lock_bh()` |
| L40 | `que->token_inited = FALSE` | 原子化关闭标志 |
| L41 | `OS_SEM_UNLOCK(&que->enq_lock)` | |
| L43-53 | 遍历所有 pkt_token 条目 | |
| L44-45 | `if (!que->pkt_token) break` | 空数组保护 |
| L48-52 | `entry->pkt_buf` 非空则: | |
| L49-50 | `PCI_UNMAP_SINGLE(...)` | DMA 解映射 |
| L52 | `RELEASE_NDIS_PACKET(...)` | 释放 NDIS 包（调用 skb 释放） |
| L55-56 | `if (que->free_id) os_free_mem(...)` | 释放空闲 ID 数组 |
| L57-58 | `if (que->pkt_token) os_free_mem(...)` | 释放 token 条目数组 |
| L59-60 | `NdisFreeSpinLock(&que->enq_lock)` + `&que->deq_lock` | 销毁自旋锁 |

| 关键点 | 详情 |
|---|---|
| 锁保护 | 只锁了 enq_lock 来保护 token_inited 标志；遍历和释放过程不持锁（此时该队列应已停止使用） |
| DMA 解映射 | 需确保 `pkt_phy_addr` 和 `pkt_len` 在入队时正确填入 |
| 空条目保护 | L44-45: 若 pkt_token 本身为 NULL，break 退出循环 |

---

### 调用链 2C：`token_rx_deinit(PKT_TOKEN_CB *cb)`（L595–623）
```c
for (i = 0; i < atomic_read(&que->cur_free_idx); i++) {
    entry = &que->pkt_token[i];
    if (entry) {
        PCI_UNMAP_SINGLE(ad, entry->dma_buf.AllocPa, ...);  // L609
        // 根据 skb_data_size 决定释放方式
        if (skb_data_size <= PAGE_SIZE)
            DEV_FREE_FRAG_BUF(entry->pkt_buf);              // L614
        else
            os_free_mem(entry->pkt_buf);                    // L616
    }
}
os_free_mem(que->pkt_token);  // L620
```
| 关键点 | 详情 |
|---|---|
| 计数依据 | 使用 `atomic_read(&cur_free_idx)` 而非 `pkt_tkid_cnt` — 只释放已初始化的 RX 条目 |
| 双路径释放 | PAGE_SIZE 分界线决定走 `DEV_FREE_FRAG_BUF` 还是 `os_free_mem` |

---

## 3. TX 入队路径：`token_tx_enq()`

### 调用链 3：`token_tx_enq(pAd, que, pkt, type, wcid, pkt_phy_addr, pkt_len)`（L338–399）
**用途**：将数据包及其 DMA 物理地址登记到 token 队列。

```
入口参数: pAd, que, pkt, type, wcid, pkt_phy_addr, pkt_len
返回: token ID (成功) 或 pkt_tkid_invalid (失败)
```

| 行号 | 操作 | 备注 |
|---|---|---|
| L347 | `hc_get_chip_cap(pAd->hdev_ctrl)` | 获取芯片能力 |
| L350 | `tr_entry_get(pAd, wcid)` | 获取 STA 传输记录（用于 token_cnt 跟踪） |
| L352 | `OS_SEM_LOCK(&que->enq_lock)` | 入队自旋锁 → `spin_lock_bh()` |
| L354 | `if (que->token_inited == TRUE)` | 保护未初始化队列 |
| L355-356 | `idx = id_head; token = free_id[idx]` | 获取空闲 token |
| L358 | `if (token <= pkt_tkid_max)` | 有效 token 检查 |
| L359-362 | 根据 band_idx 计算 pkt_token 数组索引 | 双队列：band 0 直接索引，band 1 需偏移 |
| L364-367 | **如果该 token 槽位已有 pkt_buf** | **先释放旧包（DMA 解映射 + 释放 NDIS 包）** |
| L369-373 | 填入新包信息 | pkt_buf, wcid, Type, phy_addr, pkt_len |
| L374 | `free_id[idx] = pkt_tkid_invalid` | 标记该槽位已占用 |
| L375 | `INC_INDEX(id_head, pkt_tkid_aray)` | 头指针前进（环形缓冲） |
| L376 | `atomic_dec(&free_token_cnt)` | 减少空闲计数 |
| L377 | `total_enq_cnt++` | 统计 |
| L379 | `tr_entry->token_cnt++` | 关联的 STA 的 token 计数递增 |
| L386-389 | token > pkt_tkid_max 的情况 | 记日志，返回 pkt_tkid_invalid |
| L391-394 | 队列未初始化 | 记日志，返回 pkt_tkid_invalid |
| L396 | `OS_SEM_UNLOCK(&que->enq_lock)` | 解锁 |
| L398 | `return token` | 返回分配的 token ID |

| 关键点 | 详情 |
|---|---|
| **覆盖旧包** | L364-367: 如果 token 槽位仍有旧 pkt_buf（正常情况不应发生——说明出队未清理），会先释放旧包再覆盖。这是防御性编程 |
| `tr_entry->token_cnt` | L379: 递增 STA 的 token 计数。该值在 `token_tx_deq()` (L317) 递减 |
| 环形缓冲溢出保护 | `INC_INDEX` 宏 `((_idx) = (_idx+1) % (_RingSize))` 自动取模 |
| 返回值 | 调用者必须检查返回的 token 是否等于 `pkt_tkid_invalid` |
| **未检查的返回值** | L379: `tr_entry_get` 的返回值未检查是否为 NULL |

---

## 4. TX 出队路径：`token_tx_deq()`

### 调用链 4：`token_tx_deq(pAd, que, token, *type)`（L261–335）
**用途**：根据 token ID 取出对应的数据包，回收 token。

```
入口参数: pAd, que, token, type(输出)
返回: PNDIS_PACKET (成功) 或 NULL (失败)
```

| 行号 | 操作 | 备注 |
|---|---|---|
| L269 | `hc_get_chip_cap(pAd->hdev_ctrl)` | 获取芯片能力 |
| L271-275 | NULL 队列检查 | 返回 NULL |
| L277 | `OS_SEM_LOCK(&que->deq_lock)` | **出队专用锁**（与入队锁分离） |
| L279 | `if (que->token_inited == TRUE)` | 保护 |
| L281 | `if (token <= pkt_tkid_max)` | token 有效性检查 |
| L284-287 | 根据 band_idx 计算 entry 指针 | 双队列索引偏移 |
| L288 | `tr_entry_get(pAd, entry->wcid)` | 获取 STA 传输记录 |
| L289-290 | 取 pkt_buf 和 type | 从 entry 中读取 |
| L292-306 | **pkt_buf == NULL 的特殊处理** | |
| L292-296 | 日志 + 解锁 → 触发 FW 日志 dump（调试手段） | `is_dump_wa` 静态变量确保只触发一次 |
| L305 | **return pkt_buf**（即 NULL） | 返回 NULL，不释放该 token |
| L308 | `entry->pkt_buf = NULL` | 清空 |
| L309 | `PCI_UNMAP_SINGLE(...)` | DMA 解映射 |
| L310-312 | 清空 Type、wcid、pkt_len | |
| L313 | `que->free_id[que->id_tail] = token` | **回收 token 到环形缓冲** |
| L314 | `INC_INDEX(que->id_tail, que->pkt_tkid_aray)` | 尾指针前进 |
| L315 | `atomic_inc(&que->free_token_cnt)` | 原子递增空闲计数 |
| L316 | `total_deq_cnt++` | 统计 |
| L317 | `tr_entry->token_cnt--` | **STA token 计数递减** |
| L318-324 | `#ifdef CONFIG_WLAN_SERVICE` ATE 模式 | 可选的测试模式 band 统计 |
| L326-328 | token > pkt_tkid_max | 错误日志 |
| L332 | `OS_SEM_UNLOCK(&que->deq_lock)` | 解锁 |
| L334 | `return pkt_buf` | 返回包指针 |

| 关键点 | 详情 |
|---|---|
| **分离锁设计** | enq_lock / deq_lock 独立，入队和出队可部分并行 |
| **pkt_buf==NULL 路径不回收 token** | L293-305: 若 token 槽位无包，不释放该 token（即该 token 永久丢失？后续再入队时会被 `if (entry->pkt_buf)` 检查发现并覆盖释放旧包） |
| **FW log dump** | L297-302: 条件编译 `WIFI_UNIFIED_COMMAND` 决定调用哪个接口 |
| **未检查的返回值** | L288: `tr_entry_get` 返回 NULL 时 L317 的 `tr_entry->token_cnt--` 会崩溃 |
| **token_cnt-- 无保护** | L317: 如果之前 enq 时因 `tr_entry_get` 返回 NULL 而导致未递增，这里的递减会使计数器下溢 |

---

## 5. 配置/查询/工具函数

### `token_tx_setting(pAd, q_idx, option, sub_option, value)`（L456–494）
sysfs/debugfs 接口，支持：
- `TOKEN_WATERMARK` — 设置低/高水位线
- `TOKEN_BOUNDARY` — 修改深度统计边界
- `TOKEN_DEBUG` — 位图调试标志

### 内联工具函数（L496–574）
| 函数 | 行号 | 功能 | 备注 |
|---|---|---|---|
| `token_tx_get_queue_by_band` | L496 | 根据 band 索引获取队列 | que_nums=1 时始终返回 que[0] |
| `token_tx_get_queue_by_token_id` | L504 | 根据 token ID 定位队列 | |
| `token_tx_get_state` | L518 | 读取 token_state bit0 | 使用 `test_bit` |
| `token_tx_set_state` | L523 | 设置/清除 TX_TOKEN_LOW | 使用底层 bitops |
| `token_tx_inc_full_cnt` | L533 | 满队列计数递增 | |
| `token_tx_get_free_cnt` | L538 | 原子读取 free_token_cnt | |
| `token_tx_set/get_lwmark/hwmark` | L543-561 | 水位线存取器 | |
| `token_tx_record_free_notify` | L563 | 记录通知深度 | 统计各级深度 |

### RX DMA 辅助函数（L625–688）
| 函数 | 行号 | 功能 | 返回值 | EXPORT_SYMBOL |
|---|---|---|---|---|
| `token_rx_dmad_init` | L625 | 初始化 RX DMA 条目 | token_id（单调递增） | **L639** |
| `token_rx_dmad_lookup` | L641 | 按 token_id 查询 | 0 (始终成功) | **L675** |
| `token_rx_dmad_lookup_pa` | L653 | 按物理地址线性查找 | -1(未找到)/0(找到) | 否 |
| `token_rx_dmad_update` | L677 | 更新 RX DMA 条目 | 0 (始终成功) | 否 |

| 关键点 | 详情 |
|---|---|
| `token_rx_dmad_lookup_pa` 的 O(n) 扫描 | L658-670: 遍历全部 pkt_tkid_cnt 条目，无提前退出（找到后继续循环） |
| EXPORT_SYMBOL | 只有 `token_rx_dmad_init` 和 `token_rx_dmad_lookup` 被导出，供其他模块调用 |

---

## 6. 条件编译汇总（token.c）

| 宏 | 位置 | 效果 | 当前配置推测 |
|---|---|---|---|
| `LINUX` | L20 | 包含 OS 特定头文件 | 编译 |
| `WHNAT_SUPPORT` | L186/L422 | WHNAT 硬件卸载：单队列模式下扣减 hw_tx_token_cnt；双队列判断中增加 WHNAT 条件 | **不确定** |
| `CONFIG_WLAN_SERVICE` | L318/L380 | ATE 测试模式下 per-band 入队统计 | **不确定** |
| `WIFI_UNIFIED_COMMAND` | L297 | 选择 FW log dump 接口 | **不确定** |
| `CONFIG_HOTSPOT` / `CONFIG_PROXY_ARP` | token.h:74 | token_tx_pkt_entry 增加 Reprocessed 字段 | **不确定** |
| `MEMORY_OPTIMIZATION` | token.h:52 | 减少默认 TX token ID 最大值 (8191→2047) | **不确定** |
| `CUT_THROUGH` | hdev_ctrl.h:282 | `hc_get_ct_cb` / `hc_set_ct_cb` 的条件编译 | **不确定** |

---

# 第二部分：txs.c — TX 状态回调管理

## 0. 核心数据结构

### `struct txs_callback_info_t`（`include/txs.h:48`）
```c
struct txs_callback_info_t {
    INT (*callback_func)(VOID *arg, struct txs_info_t *txs_info);  // 回调函数指针
    VOID *callback_arg;              // 回调参数（动态分配）
    UINT32 callback_arg_len;         // 参数长度
    INT8 timeout_cnt;                // 超时计数（-1=禁用, 0=超时, 默认10）
    struct txs_info_t *txs_info;     // TXS 结果信息（动态分配）
};
```

### `struct TXS_CB_LIST_ENTRY`（`include/txs.h:59`）
```c
struct TXS_CB_LIST_ENTRY {
    UINT8 pid;                              // 协议 ID (0x42~0x71)
    struct _RTMP_ADAPTER *pAd;              // 关联的适配器
    struct txs_callback_info_t *Callback;    // 回调信息
    ULONG enq_timestamp;                    // 入队时间戳（jiffies）
    struct list_head list;                  // Linux 内核链表节点
};
```

### `struct TXS_CB_LIST`（`include/txs.h:67`）
```c
struct TXS_CB_LIST {
    BOOLEAN isPidOccupied[MAX_TXS_CB_NUM];  // 48 个槽位的 PID 占用位图
    INT16 LastAssignedIdx;                   // 上次分配的索引（循环分配）
    UINT8 EntryCnt;                          // 当前条目数
    NDIS_SPIN_LOCK Lock;                     // 自旋锁
    struct list_head EntryHead;              // 链表头
};
```

### `struct txs_info_t`（`include/wlan_tr.h:287`）
```c
struct txs_info_t {
    u8 txs_sts;     // TXS_STS_OK(0) / TXS_STS_TO(1) / TXS_STS_NG(2)
    u8 pid;         // 协议 ID
    u32 tr_delay;   // 传输延迟（微秒）
};
```

### 关键宏（`include/txs.h:35-46`）
```c
#define TXS_TMR_DISABLED (-1)
#define TXS_TMR_DEFAULT  10       // 超时计数初始值（约 10 秒？）

#define MAX_TXS_CB_NUM (PID_TXS_MAX - PID_TXS_MIN + 1)    // = 48
#define TXS_CB_IDX_TO_PID(_idx) (_idx + PID_TXS_MIN)       // _idx + 0x42
#define PID_TO_TXS_CB_IDX(_idx) (_idx - PID_TXS_MIN)       // pid - 0x42
#define IS_TXS_CB_LIST_FULL(_l) (((_l)->EntryCnt < MAX_TXS_CB_NUM) ? FALSE : TRUE)
```

### FSM 状态/消息（`include/rtmp_def.h:1479-1486`）
```c
#define TXS_FSM_IDLE          0
#define TXS_FSM_MAX_STATE     1
#define TXS_MACHINE_BASE      0
#define TXS_FSM_WAIT_TXS_RES  0    // 唯一消息
#define TXS_FSM_MAX_MSG       1
#define TXS_FUNC_SIZE         1    // 1×1 = 1 个函数槽
```

### PID 范围（`include/chip/mac.h:210-211`）
```c
PID_TXS_MIN = 0x42,     // 66
PID_TXS_MAX = 0x71,     // 113 → MAX = 48
```

---

## 1. 状态机初始化：`TxsStateMachineInit()`

### 调用链 T1：`TxsStateMachineInit(pAd, S, Trans[])`（L31–39）
```c
VOID TxsStateMachineInit(RTMP_ADAPTER *pAd, STATE_MACHINE *S, STATE_MACHINE_FUNC Trans[])
{
    // L36: 初始化状态机：1 个状态 × 1 个消息，默认处理函数为 Drop
    StateMachineInit(S, (STATE_MACHINE_FUNC *)Trans, 
                     TXS_FSM_MAX_STATE, TXS_FSM_MAX_MSG,
                     (STATE_MACHINE_FUNC)Drop, TXS_FSM_IDLE, TXS_MACHINE_BASE);
    
    // L38: 注册动作：在 IDLE 状态下收到 WAIT_TXS_RES → 执行 mlme_wait_txs_action
    StateMachineSetAction(S, TXS_FSM_IDLE, TXS_FSM_WAIT_TXS_RES,
                         (STATE_MACHINE_FUNC)mlme_wait_txs_action);
}
```

| 关键点 | 详情 |
|---|---|
| 函数指针转换 | `(STATE_MACHINE_FUNC)Drop` — `Drop` 的函数签名是 `VOID Drop(RTMP_ADAPTER*, MLME_QUEUE_ELEM*)`，`mlme_wait_txs_action` 也是相同签名。泛型转换 |
| **外部边界** | `StateMachineInit/StateMachineSetAction` — 定义在 `include/rtmp.h:9288-9301`，实现可能在 `common/mlme.c` |
| **外部边界** | `Drop` — 默认丢弃处理器，定义在 `include/rtmp.h:9313`，实现在 `common/mlme.c` |

---

## 2. TXS 回调列表初始化/销毁

### 调用链 T2：`TxsCbListInit(physical_dev)`（L41–52）
```c
NDIS_STATUS TxsCbListInit(struct physical_device *physical_dev)
{
    NdisAllocateSpinLock(NULL, &pTxsCbList->Lock);       // L45
    NdisAcquireSpinLock(&(pTxsCbList->Lock));             // L46
    INIT_LIST_HEAD(&pTxsCbList->EntryHead);               // L47
    pTxsCbList->EntryCnt = 0;                             // L48
    pTxsCbList->LastAssignedIdx = -1;                     // L49
    NdisReleaseSpinLock(&(pTxsCbList->Lock));              // L50
    return NDIS_STATUS_SUCCESS;                            // L51
}
```
| 关键点 | 详情 |
|---|---|
| `NdisAllocateSpinLock(NULL, ...)` | 第一个参数传 NULL，与 token.c 传 pAd 不一致 |
| 持锁操作 | INIT_LIST_HEAD 在持锁状态下执行，但此时链表是新的无需保护 |

---

### 调用链 T3：`TxsCbListDestroy(physical_dev)`（L54–80）
```c
VOID TxsCbListDestroy(struct physical_device *physical_dev)
{
    NdisAcquireSpinLock(&(pTxsCbList->Lock));
    
    // L64: 如果链表未初始化（next==NULL）则提前返回
    if (pTxsCbList->EntryHead.next == NULL) {
        NdisReleaseSpinLock(&(pTxsCbList->Lock));
        return;
    }
    
    // L69-75: 遍历所有条目
    list_for_each_entry_safe(elem, temp_elem, &pTxsCbList->EntryHead, list) {
        Callback = elem->Callback;
        os_free_mem(Callback->callback_arg);    // 释放回调参数
        os_free_mem(Callback);                   // 释放回调结构体
        list_del(&elem->list);                   // 从链表移除
        os_free_mem(elem);                       // 释放链表条目
    }
    pTxsCbList->EntryCnt = 0;                    // L76
    INIT_LIST_HEAD(&pTxsCbList->EntryHead);       // L77
    NdisReleaseSpinLock(&(pTxsCbList->Lock));     // L78
    NdisFreeSpinLock(&(pTxsCbList->Lock));         // L79
}
```
| 关键点 | 详情 |
|---|---|
| 链表未初始化保护 | 如果 `EntryHead.next == NULL`，跳过销毁（防止双重销毁） |
| 所有路径持锁 | 遍历和清理全部在持有锁的状态下进行 |
| 不释放 `txs_info` | 此时 `Callback->txs_info` 应该已经是 NULL（在 TxsReceiveHandler 或超时处理中已分配并释放） |

---

## 3. 回调信息分配/释放

### 调用链 T4：`TxsInitCallbackInfo(pAd, **cb, cb_func, **cb_arg, cb_arg_size)`（L82–113）
**用途**：分配 `txs_callback_info_t` 和回调参数缓冲区。

```c
NDIS_STATUS TxsInitCallbackInfo(RTMP_ADAPTER *pAd, struct txs_callback_info_t **cb,
    INT (*cb_func)(VOID *, struct txs_info_t *), VOID **cb_arg, INT cb_arg_size)
{
    os_alloc_mem(pAd, (UCHAR **)cb, sizeof(struct txs_callback_info_t));  // L89
    if (*cb == NULL) return NDIS_STATUS_FAILURE;                          // L90-93
    
    os_alloc_mem(pAd, (UCHAR **)cb_arg, cb_arg_size);                     // L96
    if (*cb_arg == NULL) {
        os_free_mem(*cb);            // L98: 释放之前分配的 cb
        return NDIS_STATUS_FAILURE;  // L99-101
    }
    os_zero_mem(*cb, sizeof(...));   // L103
    os_zero_mem(*cb_arg, cb_arg_size);  // L104
    
    (*cb)->timeout_cnt = TXS_TMR_DEFAULT;   // L106: 默认 10
    (*cb)->callback_func = cb_func;         // L107: 注册回调函数指针
    (*cb)->callback_arg_len = cb_arg_size;  // L108
    (*cb)->callback_arg = *cb_arg;          // L109
    (*cb)->txs_info = NULL;                 // L110
    
    return NDIS_STATUS_SUCCESS;
}
```
| 关键点 | 详情 |
|---|---|
| 部分失败回滚 | 若 cb 分配成功但 cb_arg 失败，释放 cb 并返回错误（正确） |
| 函数指针存储 | L107: 将调用者提供的回调函数保存到结构中，供后续使用 |

---

### 调用链 T5：`TxsFreeCallbackInfo(cb)`（L115–122）
```c
VOID TxsFreeCallbackInfo(struct txs_callback_info_t *cb)
{
    if (cb) {
        if (cb->callback_arg)
            os_free_mem(cb->callback_arg);
        os_free_mem(cb);
    }
}
```
简单的安全释放器。

---

## 4. PID 分配/释放

### 调用链 T6：`AcquirePid(pTxsCbList, *pid)`（L124–150）
**用途**：在 PID 位图中找到第一个空闲槽位，循环分配。

```c
NDIS_STATUS AcquirePid(struct TXS_CB_LIST *pTxsCbList, UINT8 *pid)
{
    // 第一轮：从 LastAssignedIdx+1 到 MAX-1
    for (i = pTxsCbList->LastAssignedIdx + 1; i < MAX_TXS_CB_NUM; ++i) {
        if (!pTxsCbList->isPidOccupied[i]) {
            pTxsCbList->isPidOccupied[i] = TRUE;
            *pid = TXS_CB_IDX_TO_PID(i);     // i + 0x42
            pTxsCbList->LastAssignedIdx = i;
            return NDIS_STATUS_SUCCESS;
        }
    }
    // 第二轮：从 0 到 LastAssignedIdx
    for (i = 0; i <= pTxsCbList->LastAssignedIdx; ++i) {
        if (!pTxsCbList->isPidOccupied[i]) {
            ... // 同上
            return NDIS_STATUS_SUCCESS;
        }
    }
    return NDIS_STATUS_FAILURE;   // 无空闲 PID
}
```

| 关键点 | 详情 |
|---|---|
| 循环分配 | 使用 `LastAssignedIdx` 实现 round-robin，避免总是从 0 开始 |
| 两轮搜索 | 确保遍历完所有 MAX_TXS_CB_NUM=48 个槽位 |
| 空列表保护 | L128-131: pTxsCbList 为 NULL 则返回失败 |
| **调用者需持锁** | 本函数不操作锁，调用者必须已持有 `pTxsCbList->Lock` |

---

### 调用链 T7：`ReleasePid(pTxsCbList, pid)`（L152–173）
```c
NDIS_STATUS ReleasePid(struct TXS_CB_LIST *pTxsCbList, UINT8 pid)
{
    UINT8 idx = PID_TO_TXS_CB_IDX(pid);   // pid - 0x42
    
    if (idx >= MAX_TXS_CB_NUM) return NDIS_STATUS_FAILURE;  // 范围检查
    if (!pTxsCbList) return NDIS_STATUS_FAILURE;             // 空指针
    if (!pTxsCbList->isPidOccupied[idx])                     // 双重释放检测
        return NDIS_STATUS_FAILURE;                          // 静默返回错误
    
    pTxsCbList->isPidOccupied[idx] = FALSE;
    return NDIS_STATUS_SUCCESS;
}
```
| 关键点 | 详情 |
|---|---|
| 双重释放检测 | L166-169: 如果 PID 已经未被占用，返回错误 |
| 范围检查 | L156: idx ≥ 48 拒绝 |
| 返回值处理 | 调用者（如 TxsRemoveCbEntry/TxsRetrieveCbEntry）不检查 ReleasePid 的返回值 |

---

## 5. 回调条目插入/移除/检索

### 调用链 T8：`TxsInsertCbEntry(pAd, Callback, *pid)`（L176–216）
**用途**：将回调条目注册到 TXS 回调列表。

```c
NDIS_STATUS TxsInsertCbEntry(RTMP_ADAPTER *pAd, struct txs_callback_info_t *Callback, UINT8 *pid)
{
    NdisAcquireSpinLock(&(pTxsCbList->Lock));        // L182
    
    if (IS_TXS_CB_LIST_FULL(pTxsCbList)) {           // L183: 列表满
        NdisReleaseSpinLock(&(pTxsCbList->Lock));
        return NDIS_STATUS_FAILURE;
    }
    
    status = AcquirePid(pTxsCbList, pid);             // L190: → T6
    if (status == NDIS_STATUS_FAILURE) {               // L191
        NdisReleaseSpinLock(&(pTxsCbList->Lock));
        return NDIS_STATUS_FAILURE;
    }
    
    os_alloc_mem(NULL, (UCHAR **)&pElem, sizeof(struct TXS_CB_LIST_ENTRY));  // L197
    if (pElem == NULL) {                                 // L198-203
        NdisReleaseSpinLock(&(pTxsCbList->Lock));
        return NDIS_STATUS_RESOURCES;                    // **PID 已分配但被泄漏**
    }
    os_zero_mem(pElem, sizeof(...));                     // L205
    list_add_tail(&pElem->list, &pTxsCbList->EntryHead); // L206
    ++pTxsCbList->EntryCnt;                              // L208
    pElem->pid = *pid;                                   // L210
    pElem->Callback = Callback;                          // L211
    pElem->pAd = pAd;                                    // L212
    RTMP_GetCurrentSystemTick(&pElem->enq_timestamp);    // L213
    NdisReleaseSpinLock(&(pTxsCbList->Lock));            // L214
    return NDIS_STATUS_SUCCESS;
}
```

| 关键点 | 详情 |
|---|---|
| **PID 泄漏 bug** | L198-203: `os_alloc_mem` 分配条目失败时已经调用了 `AcquirePid`（占用了 PID），但只释放锁并返回，**没有释放 PID**。此 PID 永久被标记为 `isPidOccupied[pid]=TRUE` |
| 调用者不释放 | 调用者在收到 NDIS_STATUS_RESOURCES 时不知道 PID 已被占用，不会调用 ReleasePid |
| `os_alloc_mem(NULL, ...)` | 第一个参数传 NULL（可接受的用法） |
| 时间戳 | L213: 记录 jiffies，用于超时计算 |

---

### 调用链 T9：`TxsRemoveCbEntry(ph_dev, pid)`（L218–254）
**用途**：按 pid 从回调列表中移除条目（TXS 正常返回时通常不用此路径，而是用 TxsRetrieveCbEntry）。

```c
NDIS_STATUS TxsRemoveCbEntry(struct physical_device *ph_dev, UINT8 pid)
{
    if (ph_dev == NULL) return NDIS_STATUS_FAILURE;      // L224-228
    
    NdisAcquireSpinLock(&(pTxsCbList->Lock));            // L232
    if (list_empty(&pTxsCbList->EntryHead)) {             // L233-238
        NdisReleaseSpinLock(&(pTxsCbList->Lock));
        return NDIS_STATUS_FAILURE;
    }
    
    list_for_each_entry_safe(elem, temp_elem, ...) {      // L240
        if (elem->pid == pid) {
            --pTxsCbList->EntryCnt;                        // L242
            ReleasePid(pTxsCbList, pid);                   // L243: → T7
            list_del(&elem->list);                          // L244
            os_free_mem(elem);                              // L245
            NdisReleaseSpinLock(&(pTxsCbList->Lock));       // L246
            return NDIS_STATUS_SUCCESS;
        }
    }
    // L250-253: 未找到匹配 pid
    NdisReleaseSpinLock(&(pTxsCbList->Lock));
    return NDIS_STATUS_FAILURE;
}
```
| 关键点 | 详情 |
|---|---|
| **不释放 Callback** | TxsRemoveCbEntry 只释放链表条目 elem，不释放 `elem->Callback`（由调用者负责） |
| 返回值 | L243: ReleasePid 的返回值被忽略 |

---

### 调用链 T10：`TxsRetrieveCbEntry(pTxsCbList, pid, tr_delay, **Callback, **pAd)`（L257–305）
**用途**：TXS 结果到来时，按 pid 找到回调条目、校验时间戳、移除并返回回调信息。

```c
NDIS_STATUS TxsRetrieveCbEntry(...)
{
    RTMP_GetCurrentSystemTick(&cur_timestamp);             // L268
    NdisAcquireSpinLock(&(pTxsCbList->Lock));              // L269
    
    if (list_empty(&pTxsCbList->EntryHead)) {               // L270-275
        NdisReleaseSpinLock(&(pTxsCbList->Lock));
        return NDIS_STATUS_FAILURE;
    }
    
    list_for_each_entry_safe(elem, temp_elem, ...) {        // L277
        if (elem->pid == pid) {
            *Callback = elem->Callback;                      // L279
            cb_entry_dur_jiffies = cur_timestamp - elem->enq_timestamp;  // L280
            txs_tr_delay_jiffies = TR_DELAY_TO_JIFFIES(tr_delay);        // L281
            
            // L287-291: 时间戳校验 — 如果条目的存活时间 < tr_delay → 时间戳异常
            if (cb_entry_dur_jiffies < txs_tr_delay_jiffies) {
                NdisReleaseSpinLock(&(pTxsCbList->Lock));
                return NDIS_STATUS_FAILURE;
            }
            
            --pTxsCbList->EntryCnt;                          // L293
            *pAd = elem->pAd;                                 // L294
            ReleasePid(pTxsCbList, pid);                      // L295: 忽略返回值
            list_del(&elem->list);                             // L296
            os_free_mem(elem);                                 // L297
            NdisReleaseSpinLock(&(pTxsCbList->Lock));          // L298
            return NDIS_STATUS_SUCCESS;
        }
    }
    // L303-304: 未找到
    NdisReleaseSpinLock(&(pTxsCbList->Lock));
    return NDIS_STATUS_FAILURE;
}
```

| 关键点 | 详情 |
|---|---|
| **时间戳校验** | L287-291: 检查 `cb_entry_dur_jiffies < txs_tr_delay_jiffies`。tr_delay 是硬件报告的传输延迟（微秒），换算成 jiffies 后是一个极小值。正常情况条目存活时间远大于传输延迟 |
| 可能的误判 | 如果系统 jiffies 回绕（wrap around），`cur_timestamp - elem->enq_timestamp` 可能为极大的正值，不会触发此异常 |
| ReleasePid 返回值被忽略 | L295 |
| 不释放 Callback | 返回给调用者（TxsReceiveHandler），由后者负责后续释放 |

---

## 6. TXS 结果接收与回调执行

### 调用链 T11：`TxsReceiveHandler(ph_dev, txs_info)`（L307–341）
**入口**：硬件/FW 上报 TXS 结果时的主入口。

```c
VOID TxsReceiveHandler(struct physical_device *ph_dev, struct txs_info_t txs_info)
{
    // L318: 从列表中检索并移除回调条目（→ T10）
    Status = TxsRetrieveCbEntry(&ph_dev->TxsCbList, pid, txs_info.tr_delay, &Callback, &pAd);
    if (Status != NDIS_STATUS_SUCCESS) {
        // L320-322: 未找到，打印错误后返回
        return;
    }
    
    // L325: 为 txs_info 分配内存
    os_alloc_mem(NULL, (UCHAR **)&(Callback->txs_info), sizeof(struct txs_info_t));
    if (Callback->txs_info == NULL) {
        // L327-331: 分配失败 → 释放 callback_arg，直接返回
        // **没有释放 Callback 本身！**
        if (Callback->callback_arg)
            os_free_mem(Callback->callback_arg);
        return;
    }
    os_zero_mem(Callback->txs_info, sizeof(struct txs_info_t));   // L333
    os_move_mem(Callback->txs_info, &txs_info, ...);              // L334
    
    // L337-338: 入队 MLME 消息 → 通过状态机异步执行回调
    MlmeEnqueue(pAd, TXS_STATE_MACHINE, TXS_FSM_WAIT_TXS_RES,
                sizeof(struct txs_callback_info_t), (PVOID)Callback, 0);
    RTMP_MLME_HANDLER(pAd);       // L339: 触发 MLME 处理
    
    os_free_mem(Callback);        // L340: 释放 Callback 结构体（MlmeEnqueue 已复制内容）
}
```

| 关键点 | 详情 |
|---|---|
| **内存泄漏** | L327-331: `txs_info` 分配失败时，释放了 `callback_arg` 但没有释放 `Callback` 本身。此时 Callback->callback_arg 已释放，但 Callback 成为孤儿 |
| **MlmeEnqueue 语义** | L337-338: 推测 `MlmeEnqueue` 会复制 `Callback` 指向的内容到 MLME 队列的缓冲区。所以 `os_free_mem(Callback)` (L340) 是安全的——`Callback` 指向的内存内容已被复制到队列元素中 |
| **外部边界** | `MlmeEnqueue` — MLME 子系统的队列接口 |
| **外部边界** | `RTMP_MLME_HANDLER` — 触发 MLME 事件处理循环 |
| `RTMP_GetCurrentSystemTick` | 在 T10 中已经调用，此处不再调用 |

---

### 调用链 T12：`mlme_wait_txs_action(pAd, elem)`（L343–364）
**用途**：状态机动作函数——实际调用回调函数。

```c
VOID mlme_wait_txs_action(RTMP_ADAPTER *pAd, MLME_QUEUE_ELEM *elem)
{
    Callback = (struct txs_callback_info_t *)&elem->Msg;  // L350: 从 MLME 消息中取回
    ret_val = Callback->callback_func(Callback->callback_arg, Callback->txs_info);  // L351
    
    if (ret_val != 0)  // L357-360: 非零返回值只打印日志，不处理
        MTWF_DBG(... "Callback returned nonzero value, ret_val = %d", ...);
    
    if (Callback->callback_arg)
        os_free_mem(Callback->callback_arg);  // L361-362
    os_free_mem(Callback->txs_info);           // L363
}
```

| 关键点 | 详情 |
|---|---|
| **返回值被忽略** | L357-360: `callback_func` 的返回值仅用于日志，不影响任何控制流 |
| 内存清理 | 释放 `callback_arg` 和 `txs_info`，但不释放 `Callback`（因为 L340 已在 T11 中释放，或 L411 在超时路径中释放） |
| 函数指针调用 | L351: `Callback->callback_func` — 这是调用者注册的回调（如 `TxsInitCallbackInfo` 中注册的 `cb_func`） |
| **静默错误** | L357: ret_val != 0 仅打印日志，不向上传播 |

---

## 7. TXS 超时处理

### 调用链 T13：`WaitTxsTOPeriodicHandler(physical_dev)`（L366–419）
**用途**：周期性检查超时（通常每秒触发一次，由定时器驱动）。

```c
VOID WaitTxsTOPeriodicHandler(struct physical_device *physical_dev)
{
    NdisAcquireSpinLock(&(pTxsCbList->Lock));    // L375
    
    list_for_each_entry_safe(elem, next_elem, ...) {  // L376
        Callback = elem->Callback;
        
        if (Callback->timeout_cnt == TXS_TMR_DISABLED) {  // L378: 超时禁用
            continue;
        } else if (Callback->timeout_cnt == 0) {            // L380: 超时发生
        
            // L383-384: 计算延迟
            RTMP_GetCurrentSystemTick(&cur_timestamp);
            tr_delay = jiffies_to_usecs(cur_timestamp - elem->enq_timestamp);
            
            ReleasePid(pTxsCbList, elem->pid);               // L385
            --pTxsCbList->EntryCnt;                           // L386
            pAd = elem->pAd;                                  // L387
            
            // L388-398: 分配 txs_info，填入超时状态
            os_alloc_mem(pAd, (UCHAR **)&Callback->txs_info, sizeof(struct txs_info_t));
            if (Callback->txs_info == NULL) {
                // L390-397: 分配失败 → 释放 callback_arg 和 Callback，继续
                if (Callback->callback_arg)
                    os_free_mem(Callback->callback_arg);
                os_free_mem(Callback);
                list_del(&elem->list);
                os_free_mem(elem);
                continue;
            }
            os_zero_mem(Callback->txs_info, sizeof(...));     // L399
            Callback->txs_info->txs_sts = TXS_STS_TO;         // L400: 超时状态
            Callback->txs_info->pid = elem->pid;               // L401
            Callback->txs_info->tr_delay = tr_delay;           // L402
            
            // L407-411: 入队 MLME 消息（与正常返回相同的路径）
            MlmeEnqueue(pAd, TXS_STATE_MACHINE, TXS_FSM_WAIT_TXS_RES,
                       sizeof(struct txs_callback_info_t), (PVOID)Callback, 0);
            RTMP_MLME_HANDLER(pAd);
            os_free_mem(Callback);                             // L411
            list_del(&elem->list);                              // L412
            os_free_mem(elem);                                  // L413
            
        } else {
            --Callback->timeout_cnt;  // L415: 递减超时计数
        }
    }
    NdisReleaseSpinLock(&(pTxsCbList->Lock));  // L418
}
```

| 关键点 | 详情 |
|---|---|
| 超时计数器 | 默认 `TXS_TMR_DEFAULT=10`。每 tick 减 1，到 0 触发超时。典型的 tick 间隔为 1 秒 → 10 秒超时 |
| 超时内容 | 与正常 TXS 返回走相同路径（MlmeEnqueue + RTMP_MLME_HANDLER） |
| 内存泄漏风险 | L388-397: `txs_info` 分配失败时，如果 `Callback->callback_arg` 为 NULL，则 `os_free_mem(Callback->callback_arg)` 是空操作，然后释放 Callback 和 elem — 正确 |
| **持锁释放内存** | L394-397: `os_free_mem(Callback)` 和 `os_free_mem(elem)` 在持锁状态下执行 —— 可能影响实时性但不影响正确性 |
| **并发安全** | 整个超时扫描在持锁状态下完成，避免了与 TxsInsertCbEntry/TxsRetrieveCbEntry 的竞争 |
| ReleasePid 返回值忽略 | L385 |

---

## 8. 条件编译汇总（txs.c）

| 宏 | 位置 | 效果 | 当前配置推测 |
|---|---|---|---|
| 无 | — | txs.c 内部没有条件编译 | 全路径编译 |

---

# 第三部分：跨文件交叉引用汇总

## 调用链总条数

| 编号 | 调用链 | 文件 | 行号范围 | 层级深度 |
|---|---|---|---|---|
| 1A | `token_init` → | token.c | L690-715 | 入口 |
| 1B | `token_tx_init` → | token.c | L416-454 | 1 |
| 1C | `token_tx_two_queues_init` | token.c | L69-168 | 2 |
| 1D | `token_tx_queue_init` | token.c | L170-258 | 2 |
| 1E | `token_rx_init` | token.c | L576-593 | 2 |
| 2A | `token_deinit` → | token.c | L717-734 | 入口 |
| 2B | `token_tx_deinit` → | token.c | L401-413 | 1 |
| 2B1 | `token_tx_queue_destroy` | token.c | L28-64 | 2 |
| 2C | `token_rx_deinit` | token.c | L595-623 | 1 |
| 3 | `token_tx_enq` | token.c | L338-399 | 独立 |
| 4 | `token_tx_deq` | token.c | L261-335 | 独立 |
| — | `token_tx_setting` | token.c | L456-494 | 配置接口 |
| — | RX DMA 辅助函数 | token.c | L625-688 | 4 个函数 |
| T1 | `TxsStateMachineInit` | txs.c | L31-39 | FSM 初始化 |
| T2 | `TxsCbListInit` | txs.c | L41-52 | 链表初始化 |
| T3 | `TxsCbListDestroy` | txs.c | L54-80 | 链表销毁 |
| T4 | `TxsInitCallbackInfo` | txs.c | L82-113 | 回调分配 |
| T5 | `TxsFreeCallbackInfo` | txs.c | L115-122 | 回调释放 |
| T6 | `AcquirePid` | txs.c | L124-150 | PID 分配 |
| T7 | `ReleasePid` | txs.c | L152-173 | PID 释放 |
| T8 | `TxsInsertCbEntry` | txs.c | L176-216 | 条目插入 |
| T9 | `TxsRemoveCbEntry` | txs.c | L218-254 | 条目移除 |
| T10 | `TxsRetrieveCbEntry` | txs.c | L257-305 | 条目检索 |
| T11 | `TxsReceiveHandler` | txs.c | L307-341 | TXS 接收入口 |
| T12 | `mlme_wait_txs_action` | txs.c | L343-364 | 回调执行 |
| T13 | `WaitTxsTOPeriodicHandler` | txs.c | L366-419 | 超时处理 |

**总计：28 条追踪链（token.c: 15 条 + txs.c: 13 条）**

---

## 涉及文件清单

| 文件路径 | 角色 |
|---|---|
| `common/token.c` | 核心 Token 队列管理 |
| `include/token.h` | Token 结构体定义、函数声明 |
| `common/txs.c` | TXS 回调管理 |
| `include/txs.h` | TXS 结构体定义、函数声明 |
| `include/hw_ctrl/cmm_chip.h` | `_RTMP_CHIP_CAP`、`token_info` 结构体 |
| `include/hdev_ctrl.h` | `hc_get_chip_cap()`、`hc_get_ct_cb()` 声明 |
| `include/wlan_tr.h` | `txs_info_t`、`TXS_STS_*`、`_TX_BLK` |
| `include/tr.h` | `STA_TR_ENTRY`（含 token_cnt 字段） |
| `include/rtmp_def.h` | `TXS_FSM_*` 宏、`WCID_INVALID` |
| `include/rtmp.h` | `StateMachineInit/SetAction`、`Drop` 声明 |
| `include/chip/mac.h` | `PID_TXS_MIN`/`PID_TXS_MAX`（0x42/0x71） |
| `include/hif/mt_hif_pci.h` | `INC_INDEX` 宏 |
| `include/os/rt_linux.h` | `OS_SEM_LOCK/UNLOCK`（→ spin_lock/unlock_bh） |
| `include/common/mgmt/mgmt_entrytb.h` | `tr_entry_get()` 内联实现 |
| `include/mlme.h` | MLME 队列接口 | — 外部边界 |
| `hw_ctrl/hdev_ctrl.c` | `hc_get_chip_cap()` 实现 | — 外部边界 |
| `chip/mcu/mt_cmd.c` 或类似 | `MtCmdCr4Set()` | — 有源码 |
| MCU Firmware | `MtCmdFwLog2Host` / `MtUniCmdFwLog2Host` | — 有源码 |
| `common/mlme.c` | `StateMachineInit`/`StateMachineSetAction`/`Drop` | — 外部边界 |

---

## 函数指针表

| 函数指针 | 注册位置 | 赋值位置 | 调用位置 | 类型签名 |
|---|---|---|---|---|
| `Callback->callback_func` | `TxsInitCallbackInfo` (txs.c:107) | 调用者传入 | `mlme_wait_txs_action` (txs.c:351) | `INT (*)(VOID *, struct txs_info_t *)` |
| FSM Trans 表 | `TxsStateMachineInit` (txs.c:36-38) | `StateMachineSetAction` | `StateMachinePerformAction` (mlme.c) | `STATE_MACHINE_FUNC` |
| `Drop` 默认函数 | `TxsStateMachineInit` (txs.c:37) | `StateMachineInit` 参数 | 未匹配消息时由 FSM 调用 | `VOID (*)(RTMP_ADAPTER *, MLME_QUEUE_ELEM *)` |
| `mtk_hdev_ops` | `hw_ctrl/hdev_ctrl.c` | 芯片驱动注册 | 各接口通过 `hc_*` 包装间接调用 | 包含约 30 个函数指针 |

---

## 未检查返回值表

| 位置 | 函数调用 | 返回值被忽略类型 | 风险 |
|---|---|---|---|
| token.c:379 | `tr_entry_get(pAd, wcid)` → `tr_entry->token_cnt++` | **未被检查** | `tr_entry_get` 返回 NULL 时触发空指针解引用 |
| token.c:288 | `tr_entry_get(pAd, entry->wcid)` → `tr_entry->token_cnt--` | **未被检查** | 同上 |
| token.c:317 | `tr_entry->token_cnt--` | — | 同上（调用链延续） |
| txs.c:243 | `ReleasePid(pTxsCbList, pid)` in TxsRemoveCbEntry | **忽略** | 失败时 PID 仍被占用但条目已移除 |
| txs.c:295 | `ReleasePid(pTxsCbList, pid)` in TxsRetrieveCbEntry | **忽略** | 同上 |
| txs.c:385 | `ReleasePid(pTxsCbList, elem->pid)` in WaitTxsTOPeriodicHandler | **忽略** | 同上 |

---

## 静默错误表

| 位置 | 错误类型 | 表现 | 影响范围 |
|---|---|---|---|
| token.c:364-367 | enq 覆盖旧包 | 仅释放旧包不记错误日志 | 上游入队逻辑错误导致 token 泄漏 |
| token.c:158-165 | 队列重复初始化 | 仅 error 日志，不返回错误 | 初始化流程逻辑缺陷 |
| token.c:L412 | `token_tx_deinit` 只保留最后返回值 | 前一个队列失败被覆盖 | 销毁流程错误被静默 |
| token.c:L586 | `token_rx_init` 分配失败 | 只返回错误，不重置 `cur_free_idx` | 后续 deinit 可能出错 |
| txs.c:L198-203 | `TxsInsertCbEntry` PID 泄漏 | PID 被分配但未回滚 → 永久丢失一个 PID 槽位 | 最多丢失 47 个 PID |
| txs.c:L327-331 | `TxsReceiveHandler` 中 Callback 泄漏 | txs_info 分配失败时 Callback 结构体未被释放 | 内存泄漏 |
| txs.c:L357-360 | `mlme_wait_txs_action` 回调返回值被忽略 | 仅打印日志，不处理 | 回调失败不影响流程 |

---

## EXPORT_SYMBOL 列表

| 符号 | 文件 | 行号 | 调用者（推测） |
|---|---|---|---|
| `token_rx_dmad_init` | token.c | L639 | `chip/mac_mt/mt_fmac.c`、`chip/mt_cmm_mac.c` 等 |
| `token_rx_dmad_lookup` | token.c | L675 | 同上 |

txs.c 无 EXPORT_SYMBOL。

---

## 锁模型汇总

### token.c 锁模型

| 锁对象 | 类型 | 获取方式 | 保护内容 |
|---|---|---|---|
| `que->enq_lock` | `NDIS_SPIN_LOCK` → `spinlock_t` | `spin_lock_bh()` | enq: token 分配、free_id 写入、free_token_cnt、tr_entry->token_cnt |
| `que->deq_lock` | `NDIS_SPIN_LOCK` → `spinlock_t` | `spin_lock_bh()` | deq: token 回收、free_id 写入、free_token_cnt、tr_entry->token_cnt |

入队和出队使用不同的锁，允许多个核心同时操作入队和出队（但同一方向的并发仍被锁串行化）。

**潜在风险**：`token_tx_queue_destroy` 只锁了 `enq_lock`（L39），操作 `pkt_token` 数组时未持任何锁。这在销毁时队列应已停止使用的前提下是可接受的。

### txs.c 锁模型

| 锁对象 | 类型 | 保护内容 |
|---|---|---|
| `pTxsCbList->Lock` | `NDIS_SPIN_LOCK` → `spinlock_t` | 整个回调列表：isPidOccupied、EntryCnt、EntryHead 链表、LastAssignedIdx |

全部操作（插入、移除、检索、超时扫描）都使用同一把锁。在 `WaitTxsTOPeriodicHandler` 中超时扫描整个列表期间（最多 48 个条目），所有 TXS 插入/检索操作都被阻塞。

---

## 环形缓冲区算法（token_tx_pkt_queue）

使用 `free_id[]` 环形缓冲管理空闲 token ID：

```
初始状态:
  id_head = 0    ← 分配位置
  id_tail = N    ← 回收位置
  free_id = [0, 1, 2, ..., N-1, INVALID]
                 ↑                  ↑
                 id_head            id_tail

入队 (enq):
  token = free_id[id_head]
  free_id[id_head] = INVALID
  id_head = (id_head + 1) % pkt_tkid_aray
  free_token_cnt--

出队 (deq):
  free_id[id_tail] = token    // 回收 token
  id_tail = (id_tail + 1) % pkt_tkid_aray
  free_token_cnt++
```

**INVALID 哨兵**：`free_id[pkt_tkid_cnt] = pkt_tkid_invalid` 确保 `id_head == id_tail` 时队列已空。

---

# 附：关键宏定义展开

```c
// OS_SEM_LOCK → spin_lock_bh (include/os/rt_linux.h:381)
#define OS_SEM_LOCK(__lock)    spin_lock_bh((spinlock_t *)(__lock))
#define OS_SEM_UNLOCK(__lock)  spin_unlock_bh((spinlock_t *)(__lock))

// INC_INDEX (include/hif/mt_hif_pci.h:270)
#define INC_INDEX(_idx, _RingSize)  ((_idx) = ((_idx)+1) % (_RingSize))

// TXS 宏 (include/txs.h)
#define TXS_CB_IDX_TO_PID(_idx)      ((_idx) + 0x42)   // PID_TXS_MIN
#define PID_TO_TXS_CB_IDX(_pid)      ((_pid) - 0x42)
#define MAX_TXS_CB_NUM               (0x71 - 0x42 + 1)  // = 48
#define IS_TXS_CB_LIST_FULL(_l)      (((_l)->EntryCnt < 48) ? FALSE : TRUE)
#define TR_DELAY_TO_JIFFIES(_d)      ((_d) / jiffies_to_usecs(1))

// Token 类型 (include/token.h:61)
enum { TOKEN_NONE, TOKEN_TX_DATA, TOKEN_TX_MGT };

// Token 状态 (include/token.h:134)
enum { TX_TOKEN_LOW, TX_TOKEN_HIGH };
```
