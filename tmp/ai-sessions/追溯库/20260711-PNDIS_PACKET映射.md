# PNDIS_PACKET 与 `struct sk_buff *` 映射关系分析

> 分析日期：2026-07-11
> 驱动路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/`

---

## 1. `PNDIS_PACKET` 类型定义

`PNDIS_PACKET` 是一个**不透明指针类型**，在所有 OS 抽象层 header 中统一定义为 `typedef void *`：

| 文件 | 行号 | 定义 |
|---|---|---|
| `include/os/rt_linux.h` | 195 | `typedef void *PNDIS_PACKET;` |
| `include/os/rt_none.h` | 350 | `typedef void *PNDIS_PACKET;` |
| `include/os/rt_drv.h` | 64 | `typedef void *PNDIS_PACKET;` |

还有配套的二级指针类型 `PPNDIS_PACKET` 和 `NDIS_PACKET`（char）：

```c
typedef PNDIS_PACKET * PPNDIS_PACKET;   // rt_linux.h:197
typedef char NDIS_PACKET;               // rt_linux.h:196
```

**本质**：`PNDIS_PACKET` 是驱动内部使用的 OS 无关包句柄，在运行时实际指向 OS 原生的包结构。

---

## 2. 核心转换宏（双向映射）

两个宏是所有转换函数的基石。**它们在不同 OS 编译路径下映射到不同结构**：

### Linux 路径（`rt_linux.h:928-929`）

```c
#define RTPKT_TO_OSPKT(_p)  ((struct sk_buff *)(_p))   // PNDIS_PACKET → struct sk_buff *
#define OSPKT_TO_RTPKT(_p)  ((PNDIS_PACKET)(_p))       // struct sk_buff * → PNDIS_PACKET
```

- **映射关系：`PNDIS_PACKET` ≡ `struct sk_buff *`**（纯身份转换，无数据拷贝）
- `RTPKT_TO_OSPKT` 读作 **RTPKT → OS PKT**
- `OSPKT_TO_RTPKT` 读作 **OS PKT → RTPKT**

### None-OS（独立/RTOS）路径（`rt_none.h:1072-1073`）

```c
#define RTPKT_TO_OSPKT(_p)  ((WF_PKT_T *)(_p))         // PNDIS_PACKET → WF_PKT_T *
#define OSPKT_TO_RTPKT(_p)  ((PNDIS_PACKET)(_p))       // WF_PKT_T * → PNDIS_PACKET
```

- **映射关系：`PNDIS_PACKET` ≡ `WF_PKT_T *`**
- `WF_PKT_T` 定义在 `include/os/none_wfpkt.h:98-114`，是一个自定义包结构，布局仿 `sk_buff`（`dev`、`data`、`head`、`len`、`cb[64]` 等成员）
- 第 115 行甚至有 `#define sk_buff net_pkt_blk`，使得上层代码可以不修改就编译

---

## 3. `os/linux/rt_linux.c` 中的转换函数

以下按功能分组列出所有涉及 `PNDIS_PACKET` 的操作函数。

### 3.1 分配函数（`void *` / `sk_buff *` → `PNDIS_PACKET`）

新建 `sk_buff` 后以 `PNDIS_PACKET` 返回：

| 函数 | 行号 | 签名 | 内部操作 |
|---|---|---|---|
| `RtmpOSNetPktAlloc` | 407 | `PNDIS_PACKET RtmpOSNetPktAlloc(VOID *dummy, int size)` | `DEV_ALLOC_SKB(skb, size+2)` → `return (PNDIS_PACKET)skb` |
| `RTMP_AllocateFragPacketBuffer` | 415 | `PNDIS_PACKET RTMP_AllocateFragPacketBuffer(VOID *dummy, ULONG len)` | `DEV_ALLOC_SKB(pkt, len)` → `return (PNDIS_PACKET)pkt` |
| `RTMPAllocateNdisPacket` | 432 | `NDIS_STATUS RTMPAllocateNdisPacket(..., OUT PNDIS_PACKET *ppPacket, ...)` | `DEV_ALLOC_SKB(pPacket, ...)` → `*ppPacket = (PNDIS_PACKET)pPacket` |

### 3.2 克隆/复制/展开（`PNDIS_PACKET` → `PNDIS_PACKET`）

| 函数 | 行号 | 内部操作 |
|---|---|---|
| `ClonePacket` | 494 | `RTPKT_TO_OSPKT(pkt)` → `skb_clone()` → 返回 `pClonedPkt`（注意：返回值是裸指针，**没有** `OSPKT_TO_RTPKT` 包装） |
| `DuplicatePacket` | 526 | `skb_clone(RTPKT_TO_OSPKT(pPacket))` → `OSPKT_TO_RTPKT(skb)` |
| `CopyPacket` | 547 | `skb_copy(RTPKT_TO_OSPKT(pkt))` → `OSPKT_TO_RTPKT(skb)` |
| `duplicate_pkt_vlan` | 567 | `__dev_alloc_skb()` → `OSPKT_TO_RTPKT(skb)` |
| `duplicate_pkt_with_TKIP_MIC` | 612 | `RTPKT_TO_OSPKT(pPacket)` → 可能 `skb_copy_expand()` → `OSPKT_TO_RTPKT(skb)` |
| `ExpandPacket` | 694 | `RTPKT_TO_OSPKT(pPacket)` → 可能 `skb_copy_expand()` → `OSPKT_TO_RTPKT(skb)` |

### 3.3 释放函数（`PNDIS_PACKET` → 释放 `sk_buff`）

| 函数 | 行号 | 内部操作 |
|---|---|---|
| `RTMPFreeNdisPacket` | 473 | `RTPKT_TO_OSPKT(pPacket)` → `dev_kfree_skb_any()` |
| `RTMPFreeNdisPacketIRQ` | 484 | `RTPKT_TO_OSPKT(pPacket)` → `dev_kfree_skb_irq()` |

### 3.4 数据操作函数（接收 `PNDIS_PACKET`，操作内部 `sk_buff`）

| 函数 | 行号 | 内部操作 |
|---|---|---|
| `RtmpOsPktInit` | 730 | `RTPKT_TO_OSPKT(pNetPkt)` → 设置 `dev`/`data`/`len`/`tail` |
| `wlan_802_11_to_802_3_packet` | 746 | `RTPKT_TO_OSPKT(pRxPacket)` → 802.11 转 802.3 |
| `RtmpOsVLANInsertTag` | 2129 | `RTPKT_TO_OSPKT(pPacket)` → `vlan_insert_tag()` |
| `RtmpOsPktProtocolAssign` | 2471 | `RTPKT_TO_OSPKT(pNetPkt)` → `eth_type_trans()` |
| `is_udp` | 2506 | `GET_OS_PKT_DATAPTR(pPacket)` → 检查 IP 头部协议 |
| `RtmpOsPktRcvHandle` | 2533 | `RTPKT_TO_OSPKT(pNetPkt)` → `napi_gro_receive()` / `netif_receive_skb()` |
| `RtmpOsPktIappMakeUp` | 2676 | 调用 `RtmpOSNetPktAlloc()` 新建，`skb_reserve` / `skb_put` 填充 |
| `RtmpOsPktNatMagicTag` | 2714 | `RTPKT_TO_OSPKT(pNetPkt)` → `FOE_MAGIC_TAG()` |
| `RtmpOsPktNatMagicTagInvalid` | 2723 | `RTPKT_TO_OSPKT(pNetPkt)` → `FOE_TAG_PROTECT()` |

---

## 4. 辅助宏封装的 sk_buff 字段访问

所有宏都定义在 `rt_linux.h`，通过 `RTPKT_TO_OSPKT` 桥接：

```c
// 基础访问 (rt_linux.h:931-943)
#define GET_OS_PKT_DATAPTR(_pkt)   (RTPKT_TO_OSPKT(_pkt)->data)
#define SET_OS_PKT_DATAPTR(_pkt, _dataPtr)  ((RTPKT_TO_OSPKT(_pkt)->data) = (_dataPtr))
#define GET_OS_PKT_LEN(_pkt)       (RTPKT_TO_OSPKT(_pkt)->len)
#define SET_OS_PKT_LEN(_pkt, _len) ((RTPKT_TO_OSPKT(_pkt)->len) = (_len))
#define GET_OS_PKT_DATATAIL(_pkt)  skb_tail_pointer(RTPKT_TO_OSPKT(_pkt))
#define SET_OS_PKT_DATATAIL(_pkt, _len) ...

// 设备/类型/链表 (rt_linux.h:958-971)
#define GET_OS_PKT_NETDEV(_pkt)    (RTPKT_TO_OSPKT(_pkt)->dev)
#define SET_OS_PKT_NETDEV(_pkt, _pNetDev) ((RTPKT_TO_OSPKT(_pkt)->dev) = (_pNetDev))
#define GET_OS_PKT_TYPE(_pkt)      (RTPKT_TO_OSPKT(_pkt))  // 直接返回 sk_buff* 自身
#define GET_OS_PKT_NEXT(_pkt)      (RTPKT_TO_OSPKT(_pkt)->next)
#define GET_PKT_TYPE(_pkt)         (RTPKT_TO_OSPKT(_pkt)->pkt_type)

// 控制块 (rt_linux.h:1024)
#define GET_OS_PKT_CB(_p)          (RTPKT_TO_OSPKT(_p)->cb)

// 队列入口转换 (rt_linux.h:902-906)
#define QUEUE_ENTRY_TO_PACKET(pEntry)   ((PNDIS_PACKET)(pEntry))
#define PACKET_TO_QUEUE_ENTRY(pPacket)  ((struct _QUEUE_ENTRY *)(pPacket))
```

---

## 5. 映射关系总结图

```
Linux 路径:
              ┌──────────────────┐
              │  PNDIS_PACKET    │  ← 驱动内部接口类型 (void*)
              │  (opaque 句柄)   │
              └────────┬─────────┘
                       │ RTPKT_TO_OSPKT / OSPKT_TO_RTPKT (恒等转换)
                       ▼
              ┌──────────────────┐
              │ struct sk_buff * │  ←  Linux 内核网络栈原生包
              └──────────────────┘

None-OS 路径:
              ┌──────────────────┐
              │  PNDIS_PACKET    │  ← 驱动内部接口类型 (void*)
              └────────┬─────────┘
                       │ RTPKT_TO_OSPKT / OSPKT_TO_RTPKT (恒等转换)
                       ▼
              ┌──────────────────┐
              │  WF_PKT_T *      │  ← 自定义包结构 (仿 sk_buff 布局)
              │  (none_wfpkt.h)  │
              └──────────────────┘
```

**核心结论**：
1. `PNDIS_PACKET` 是一个 OS 无关的**类型擦除句柄**，实际指向的对象由编译时选择的 OS 抽象层决定
2. 在 Linux 上，`PNDIS_PACKET` **就是** `struct sk_buff *`，所有转换都是身份转换（零开销）
3. `RTPKT_TO_OSPKT` 和 `OSPKT_TO_RTPKT` 是实现双向映射的唯一网关宏
4. 所有分配函数（`RtmpOSNetPktAlloc` 等）内部一定经历 `sk_buff * → (PNDIS_PACKET)` 的转换；所有释放函数一定经历 `PNDIS_PACKET → dev_kfree_skb_*()`
5. 不透明设计使得驱动核心代码（AP/管理帧/BA/SNIFFER 等）可以在 Linux 和嵌入式 RTOS 之间共享，无需修改
