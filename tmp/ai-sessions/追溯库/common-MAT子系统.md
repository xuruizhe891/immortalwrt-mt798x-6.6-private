# MAT 子系统 — 四文件联合追溯分析

> 分析范围：`cmm_mat.c`(413行) + `cmm_mat_iparp.c`(761行) + `cmm_mat_ipv6.c`(784行) + `cmm_mat_pppoe.c`(973行)
> 头文件：`mat.h` + `ipv6.h`
> 共计约 2931 行，4 张映射表，5 个协议处理器

---

## 1. 子系统概述

MAT (MAC Address Translation) 是 MediaTek Wi-Fi 驱动中的地址转换引擎，核心功能是**在无线桥接场景下，根据上层协议（IP/ARP/IPv6/PPPoE）的地址信息，自动修正以太网帧中的 MAC 地址**。它解决的核心问题：

- STA 模式下，工作站通过 AP-Client 接口连接上游 AP，发出的报文源 MAC 需要替换为自身 MAC
- Repeater 模式下，中继报文的目标 MAC 需要从映射表还原为原始客户端 MAC
- 多设备共享一个外网 IP 时，需要通过协议层地址（IP/IPv6/Session-ID）定位对应的 MAC

整个子系统由 **1 个引擎核心 + 5 个协议处理器** 组成，通过统一的 `MATProtoOps` 虚函数表注册分派。

---

## 2. 共享数据结构体系

所有数据结构在 `mat.h` 中定义，四个 `.c` 文件通过 `#include "rt_config.h"`（间接包含 `mat.h`）共享。

### 2.1 `MATProtoOps` — 协议操作虚函数表

```c
typedef struct _MATProtoOps {
    NDIS_STATUS (*init)(MAT_STRUCT *pMatCfg);   // 初始化
    PUCHAR      (*tx)(MAT_STRUCT *pMatCfg, PNDIS_PACKET pSkb, PUCHAR pLayerHdr, PUCHAR pMacAddr);   // 发送方向处理
    PUCHAR      (*rx)(MAT_STRUCT *pMatCfg, PNDIS_PACKET pSkb, PUCHAR pLayerHdr, PUCHAR pMacAddr);   // 接收方向处理
    NDIS_STATUS (*exit)(MAT_STRUCT *pMatCfg);   // 退出清理
} MATProtoOps;
```

这是 MAT 子系统的**核心抽象**。每个协议处理器定义一个该类型的全局实例，填充自己的 `{init, tx, rx, exit}` 函数指针。

### 2.2 `MATProtoTable` — 协议注册条目

```c
typedef struct _MATProtoTable {
    USHORT      protocol;   // 以太网类型 (ETH_P_IP=0x0800, ETH_P_ARP=0x0806, ETH_P_IPV6=0x86DD, ...)
    MATProtoOps *pHandle;   // 对应的操作表
} MATProtoTable;
```

每个条目将 **以太网协议号** 与 **操作表** 绑定。

### 2.3 全局协议注册表 (定义在 `cmm_mat.c`)

```c
static MATProtoTable MATProtoTb[] = {
    {ETH_P_IP,        &MATProtoIPHandle},        // IP handler       -> cmm_mat_iparp.c
    {ETH_P_ARP,       &MATProtoARPHandle},       // ARP handler      -> cmm_mat_iparp.c
    {ETH_P_PPP_DISC,  &MATProtoPPPoEDisHandle},  // PPPoE discovery  -> cmm_mat_pppoe.c
    {ETH_P_PPP_SES,   &MATProtoPPPoESesHandle},  // PPPoE session    -> cmm_mat_pppoe.c
    {ETH_P_IPV6,      &MATProtoIPv6Handle},      // IPv6 handler     -> cmm_mat_ipv6.c
};
#define MAX_MAT_SUPPORT_PROTO_NUM (sizeof(MATProtoTb)/sizeof(MATProtoTable))
```

> 一个协议号（如 `ETH_P_IP` 和 `ETH_P_ARP`）可能共享同一张底层映射表（IPMacTable）。分属同一 `.c` 文件的不同处理器。

### 2.4 `MAT_TABLE` — 四表联合体

```c
typedef struct _MAT_TABLE_ {
    VOID *IPMacTable;       // IPv4/IP 映射表 (IPMacMappingTable)  -> iparp 使用
    VOID *IPv6MacTable;     // IPv6 映射表 (IPv6MacMappingTable)  -> ipv6 使用
    VOID *SesMacTable;      // PPPoE 会话映射表 (SesMacMappingTable) -> pppoe 使用
    VOID *UidMacTable;      // PPPoE 发现映射表 (UidMacMappingTable) -> pppoe 使用
} MAT_TABLE;
```

这是 4 张映射表的**容器**，各协议处理器通过 `pMatCfg->MatTableSet.XXX` 访问自己的表。表的内存由各自 init 函数分配，exit 函数释放。

### 2.5 `MAT_STRUCT` — 引擎上下文（每个物理设备一个）

```c
typedef struct _MAT_STRUCT_ {
    MAT_ENGINE_STATUS   status;          // 引擎状态（UNKNOWN/INITED/EXITED）
    NDIS_SPIN_LOCK      MATDBLock;       // 数据库锁（当前未实际使用，被注释掉了 lock/unlock）
    MAT_TABLE           MatTableSet;     // 四张映射表
    BOOLEAN             bMACRepeaterEn;  // [MAC_REPEATER_SUPPORT] 中继器模式使能
    UINT32              nodeCount;       // 节点计数（用于 ETH_CONVERT_NODE_MAX 上限检查）
    VOID                *pPriv;          // 指向 physical_device 的逆向指针
} MAT_STRUCT;
```

`pMatCfg` 是贯穿所有函数的上下文参数。`pPriv` 指向 `physical_device`，各处理器需要时再通过它获取 `PRTMP_ADAPTER`。

### 2.6 引擎状态枚举

```c
typedef enum _MAT_ENGINE_STATUS_ {
    MAT_ENGINE_STAT_UNKNOWN = 0,
    MAT_ENGINE_STAT_INITED  = 1,
    MAT_ENGINE_STAT_EXITED  = 2,
} MAT_ENGINE_STATUS;
```

---

## 3. 协议注册与分派机制

### 3.1 发送路径 (`cmm_mat.c` `MATEngineTxHandle`)

```
MATEngineTxHandle(pAd, pPkt, ifIdx, entry_type)
  │
  ├─ 从 802.3 帧头偏移 12 字节读取 EtherType
  ├─ 处理 VLAN (0x8100): 跳过 4 字节 VLAN 标签再读 EtherType
  ├─ 遍历 MATProtoTb[] 匹配 protocol
  │     ├─ 匹配成功 → 获取 pHandle
  │     ├─ 根据 entry_type 获取 pMacAddr (源 MAC)
  │     │     ├─ ENTRY_AP       → pAd->StaCfg[ifIdx].wdev.if_addr
  │     │     └─ ENTRY_REPEATER → pAd->ApCfg.pRepeaterCliPool[ifIdx].CurrentAddress
  │     ├─ [DOT11_EHT_BE] MLO 特殊处理: 对 ARP/IPv6 使用 MLD 地址
  │     └─ pHandle->tx(pMatCfg, skb, pLayerHdr, pMacAddr) → 返回新 skb 或 NULL
  │
  └─ 未匹配 → 返回 NULL (不处理)
```

### 3.2 接收路径 (`cmm_mat.c` `MATEngineRxHandle`)

```
MATEngineRxHandle(pAd, pPkt, infIdx)
  │
  ├─ 多播/广播帧 → 直接返回 NULL (不处理)
  ├─ 读取 EtherType，处理 VLAN
  ├─ 遍历 MATProtoTb[] 匹配 protocol
  │     └─ pHandle->rx(pMatCfg, skb, pLayerHdr, NULL) → 返回目标 MAC 或 NULL
  │
  └─ 若 pMacAddr 非 NULL → NdisMoveMemory 替换帧头目标 MAC
```

### 3.3 协议匹配入口的判断逻辑

| 文件 | `MATProtoTb[i].protocol` | 名称 | extern 声明位置 |
|---|---|---|---|
| `cmm_mat_iparp.c` | `ETH_P_IP` (0x0800) | `MATProtoIPHandle` | `cmm_mat.c:38` |
| `cmm_mat_iparp.c` | `ETH_P_ARP` (0x0806) | `MATProtoARPHandle` | `cmm_mat.c:39` |
| `cmm_mat_pppoe.c` | `ETH_P_PPP_DISC` (0x8863) | `MATProtoPPPoEDisHandle` | `cmm_mat.c:40` |
| `cmm_mat_pppoe.c` | `ETH_P_PPP_SES` (0x8864) | `MATProtoPPPoESesHandle` | `cmm_mat.c:41` |
| `cmm_mat_ipv6.c` | `ETH_P_IPV6` (0x86DD) | `MATProtoIPv6Handle` | `cmm_mat.c:42` |

所有 handle 用 `extern` 在 `cmm_mat.c` 中声明，由各自的 `.c` 文件**定义**全局变量。

---

## 4. 四张映射表详解

### 4.1 `IPMacTable` — IPv4 地址 ↔ MAC 映射表

**定义位置**：`cmm_mat_iparp.c`

**数据结构**：

```c
typedef struct _IPMacMappingEntry {
    UINT                ipAddr;       // IP 地址（网络字节序）
    UCHAR               macAddr[6];   // MAC 地址
    ULONG               lastTime;     // 最后更新时间 (jiffies 或系统滴答)
    RTMP_HLIST_NODE     list;         // 哈希链表节点
} IPMacMappingEntry;

typedef struct _IPMacMappingTable {
    BOOLEAN             valid;                // 表是否有效
    RTMP_HLIST_HEAD     hash[64];             // 64 个哈希桶 (MAT_MAX_HASH_ENTRY_SUPPORT)
    UCHAR               curMcastAddr[6];      // 当前 IPv4 组播地址对应的以太网组播 MAC
} IPMacMappingTable;
```

**哈希计算**：

```c
#define MAT_IP_ADDR_HASH(Addr) \
    (((Addr>>24)&0xff) ^ ((Addr>>16)&0xff) ^ ((Addr>>8)&0xff) ^ (Addr & 0xff))
#define MAT_IP_ADDR_HASH_INDEX(Addr)  (MAT_IP_ADDR_HASH(Addr) % 64)
```

将 32 位 IP 地址的 4 个字节异或后对 64 取模。

**核心操作**：

| 函数 | 功能 |
|---|---|
| `IPMacTable_init()` | 分配并初始化哈希表，设置 `valid=TRUE` |
| `IPMacTableUpdate()` | 写入/更新映射：遍历哈希桶 → 匹配则更新时间戳 → 未匹配则老化检查 → 分配新 entry |
| `IPMacTableLookUp()` | 查询映射：组播 IP → 调用 `ConvertMulticastIP2MAC`；单播 IP → 哈希查找 → 未命中返回广播地址 |
| `IPMacTable_RemoveAll()` | 清空并释放所有 entry，释放表内存 |
| `dumpIPMacTb()` | 调试：dump 全部或指定哈希桶的条目 |
| `getIPMacTbInfo()` | 导出格式化的 IP-MAC 表格文本（供 `iwpriv` 命令使用） |

**老化机制**：每条 entry 有 `lastTime`，在 Update 的遍历过程中检查 `RTMP_TIME_AFTER(now, lastTime + MAT_TB_ENTRY_AGEOUT_TIME)`，超时则删除。`MAT_TB_ENTRY_AGEOUT_TIME` = `5 * 60 * OS_HZ` (5分钟)。

---

### 4.2 `IPv6MacTable` — IPv6 地址 ↔ MAC 映射表

**定义位置**：`cmm_mat_ipv6.c`

**数据结构**：

```c
typedef struct _IPv6MacMappingEntry {
    UCHAR               ipv6Addr[16];       // IPv6 地址 (128 位)
    UCHAR               macAddr[6];         // MAC 地址
    ULONG               lastTime;           // 最后更新时间
    RTMP_HLIST_NODE     list;               // 哈希链表节点
} IPv6MacMappingEntry;

typedef struct _IPv6MacMappingTable {
    BOOLEAN             valid;
    RTMP_HLIST_HEAD     hash[64];           // 64 个哈希桶
    UCHAR               curMcastAddr[6];    // 当前 IPv6 组播 MAC
} IPv6MacMappingTable;
```

**哈希计算**：

```c
#define MAT_IPV6_ADDR_HASH(Addr) \
    ((Addr[10]&0xff) ^ (Addr[13]&0xff) ^ (Addr[14]&0xff) ^ (Addr[15]&0xff))
#define MAT_IPV6_ADDR_HASH_INDEX(Addr)  (MAT_IPV6_ADDR_HASH(Addr) % 64)
```

选取 IPv6 地址的字节 10、13、14、15 进行异或——因为这些字节在链路本地地址（fe80::/10）中通常包含接口标识符（EUI-64），其中字节 11、12 固定为 `0xff`、`0xfe` 所以被跳过。

**核心操作**：与 IPMacTable 完全对称：

| 函数 | 功能 |
|---|---|
| `IPv6MacTable_init()` | 分配并初始化 |
| `IPv6MacTableUpdate()` | 写入/更新，带老化清理 |
| `IPv6MacTableLookUp()` | 查询：组播/单播处理 |
| `IPv6MacTable_RemoveAll()` | 清空释放 |
| `dumpIPv6MacTb()` | 调试 dump |
| `getIPv6MacTbInfo()` | 导出文本（供 `iwpriv`） |

**更新条件**（`needUpdateIPv6MacTB`）：MAC 不能是多播/全零，IPv6 地址不能是多播/未指定/回环。

---

### 4.3 `UidMacTable` — PPPoE 发现阶段 UID ↔ MAC 映射表

**定义位置**：`cmm_mat_pppoe.c`

**数据结构**：

```c
#define PPPOE_DIS_UID_LEN  6

typedef struct _UidMacMappingEntry {
    UCHAR               isServer;           // 是否为 PPPoE 服务器
    UCHAR               uIDAddByUs;         // 该 UID 是否由本驱动添加
    UCHAR               uIDStr[6];          // 唯一标识符（Host-Uniq 或 AC-Cookie 内容）
    UCHAR               macAddr[6];         // 关联的 MAC 地址
    ULONG               lastTime;
    RTMP_HLIST_NODE     list;
} UidMacMappingEntry;

typedef struct _UidMacMappingTable {
    BOOLEAN             valid;
    RTMP_HLIST_HEAD     uidHash[64];        // 64 个哈希桶
} UidMacMappingTable;
```

**哈希计算**：由 `UidMacTableUpdate` 和 `UidMacTableLookUp` 各自计算。

- **Update**：对 `pUIDStr` 的 `tagLen` 个字节逐字节异或 → `%64`
- **LookUp**：对 `pTagInfo` 的 `tagLen` 个字节从后向前异或 → `%64`

两者算法一致（异或聚合），方向不同但最终效果等价。

**核心操作**：

| 函数 | 功能 |
|---|---|
| `UidMacTableUpdate()` | 插入/更新 UID-MAC 条目：如果有 `pTagInfo` 则用 tag 内容做 UID，否则用源或目标 MAC 做 UID 并标记 `uIDAddByUs=1` |
| `UidMacTableLookUp()` | 根据 tag 查找对应的 `UidMacMappingEntry` |
| `UidMacTable_RemoveAll()` | 清空释放 |

**关键特性**：
- `uIDAddByUs` 标记表示这个 UID 字段是由本驱动**主动插入**到 PPPoE 报文中的。在 Rx 侧如果发现 `uIDAddByUs=1`，会将该 tag 从报文中移除（因为上游设备不需要看到自己添加的 tag）。
- 包含 `isServer` 标记，区分服务器和客户端角色。

---

### 4.4 `SesMacTable` — PPPoE 会话阶段 SessionID ↔ MAC 映射表

**定义位置**：`cmm_mat_pppoe.c`

**数据结构**：

```c
typedef struct _SesMacMappingEntry {
    UINT16              sessionID;          // PPPoE Session ID（网络字节序）
    UCHAR               outMacAddr[6];      // 外部 MAC（服务器侧）
    UCHAR               inMacAddr[6];       // 内部 MAC（客户端侧）
    ULONG               lastTime;
    RTMP_HLIST_NODE     list;
} SesMacMappingEntry;

typedef struct _SesMacMappingTable {
    BOOLEAN             valid;
    RTMP_HLIST_HEAD     sesHash[64];        // 64 个哈希桶
} SesMacMappingTable;
```

**哈希计算**：`hashIdx = sesID % MAT_MAX_HASH_ENTRY_SUPPORT`，即 Session ID 模 64。

**核心操作**：

| 函数 | 功能 |
|---|---|
| `SesMacTableUpdate()` | 记录 SessionID ↔ (inMac, outMac) 映射 |
| `getInMacByOutMacFromSesMacTb()` | 根据 `outMac + sesID` 查找对应的 `inMac`（即真正的目标 MAC） |
| `SesMacTable_RemoveAll()` | 清空释放 |

**老化周期**：`PPPoE_SES_ENTRY_AGEOUT_TIME` = 3000（单位取决于 `OS_HZ`，3 秒左右），比 IP 表（5分钟）短得多，因为 PPPoE 会话的生命周期通常由协议控制。

**PPPoE 双表关系**：

```
发现阶段 (0x8863):  UidMacTable 记录 Host-Uniq/AC-Cookie ↔ MAC
    │  当 PADS 到达时，通过 UidMacTable 查到客户端 MAC
    │  然后调用 SesMacTableUpdate() 创建会话映射
    ▼
会话阶段 (0x8864):  SesMacTable 记录 SessionID ↔ (inMac, outMac)
    Rx: 根据 srcMac + sesID 查 inMac 替换目标地址
    Tx: 不做处理（原始报文的目标 MAC 已经是正确的）
```

---

## 5. 各协议处理器详解

### 5.1 IP 处理器 (`cmm_mat_iparp.c:63-68`, 函数: 444-674)

```
MATProtoIPHandle = { .init = MATProto_IP_Init, .tx = MATProto_IP_Tx,
                     .rx = MATProto_IP_Rx, .exit = MATProto_IP_Exit }
```

**`MATProto_IP_Init`**：调用 `IPMacTable_init()` 初始化哈希表。

**`MATProto_IP_Exit`**：调用 `IPMacTable_RemoveAll()` 清空释放。

**`MATProto_IP_Rx`**：
- 解析 IP 头获取目标 IP
- `IPMacTableLookUp()` 查表获取目标 MAC
- `[MAC_REPEATER_SUPPORT]` 中继模式：对 IGMP 组播包特殊处理避免重复；对 DHCP 响应（port 67→68）修改 bootp 中的客户端硬件地址为原始客户端 MAC

**`MATProto_IP_Tx`**：
- 提取源 MAC 和源 IP，满足 `NEED_UPDATE_IPMAC_TB`（单播 MAC 且非零 IP）则调用 `IPMacTableUpdate()` 记录
- DHCP 处理（src=68, dst=67）：
  - 将 bootp flag 强制设为广播（0x8000）以确保 DHCP 服务器发广播响应
  - `[MAC_REPEATER_SUPPORT]` 中继模式下：修改 bootp chaddr 为中继客户端的 MAC
  - DHCP option 61 (Client Identifier) 也同步修改

### 5.2 ARP 处理器 (`cmm_mat_iparp.c:70-75`, 函数: 328-432)

```
MATProtoARPHandle = { .init = MATProto_ARP_Init, .tx = MATProto_ARP_Tx,
                      .rx = MATProto_ARP_Rx, .exit = MATProto_ARP_Exit }
```

**`MATProto_ARP_Init`**：与 IP 共享同一张 `IPMacTable`（调用 `IPMacTable_init`）。

**`MATProto_ARP_Exit`**：与 IP 共享 `IPMacTable_RemoveAll`。

**`MATProto_ARP_Rx`**：
- 解析 ARP 头的 Target MAC + Target IP
- 若 Target MAC 是单播且 Target IP 非零 → `IPMacTableLookUp()` 查表替换 Target MAC
- 返回查到的 MAC（或广播地址）

**`MATProto_ARP_Tx`**：
- 验证 ARP 头：硬件类型以太网、协议类型 IP、操作码 request/reply
- 提取 Sender MAC + Sender IP，单播且有效 → `IPMacTableUpdate()` 记录
- 对单播 Sender MAC，替换为 `pDevMacAdr`（自身 MAC），skb clone 处理

### 5.3 IPv6 处理器 (`cmm_mat_ipv6.c:61-66`, 函数: 343-709)

```
MATProtoIPv6Handle = { .init = MATProto_IPv6_Init, .tx = MATProto_IPv6_Tx,
                       .rx = MATProto_IPv6_Rx, .exit = MATProto_IPv6_Exit }
```

**`MATProto_IPv6_Init`**：调用 `IPv6MacTable_init()`。

**`MATProto_IPv6_Exit`**：调用 `IPv6MacTable_RemoveAll()`。

**`MATProto_IPv6_Rx`**：
- 解析 IPv6 头获取目标 IPv6 地址
- `IPv6MacTableLookUp()` 查表

**`MATProto_IPv6_Tx`**：
- 提取源 MAC / 源 IPv6 地址，满足条件则 `IPv6MacTableUpdate()`
- 遍历 IPv6 扩展头（逐跳、目标、路由、分片）直到找到 ICMPv6/UDP/TCP：
  - `ICMPv6` → 调用 `ICMPv6_Handle_Tx()` 处理（见下文）
  - `UDP` → 预留 `DHCPv6_Handle_Tx` 接口（当前空置）
  - `TCP/NONE` → 不处理

**`ICMPv6_Handle_Tx`**（`cmm_mat_ipv6.c:357-560`）：
- 解析 ICMPv6 消息类型，处理 5 种：
  | 类型 | 对应的 Option Type | 替换操作 |
  |---|---|---|
  | Router Solicitation (133) | `TYPE_SRC_LL_ADDR` (1) | 替换源链路层地址 |
  | Router Advertisement (134) | `TYPE_SRC_LL_ADDR` (1) | 替换源链路层地址 |
  | Neighbor Solicitation (135) | `TYPE_SRC_LL_ADDR` (1) | 替换源链路层地址 |
  | Neighbor Advertisement (136) | `TYPE_TGT_LL_ADDR` (2) | 替换目标链路层地址 |
  | Redirect (137) | `TYPE_TGT_LL_ADDR` (2) | 替换目标链路层地址 |
- 遍历 ICMPv6 Option 链表找到对应 type
- 需要修改时：clone skb → 替换 MAC → 重新计算 ICMPv6 checksum（`icmpv6_csum()`，手动构造的伪头校验和）
- 无需修改则返回 NULL

### 5.4 PPPoE 发现阶段处理器 (`cmm_mat_pppoe.c:148-153`, 函数: 541-911)

```
MATProtoPPPoEDisHandle = { .init = MATProto_PPPoEDis_Init, .tx = MATProto_PPPoEDis_Tx,
                           .rx = MATProto_PPPoEDis_Rx, .exit = MATProto_PPPoEDis_Exit }
```

**`MATProto_PPPoEDis_Init`**：分配并初始化 `UidMacTable` 和 `SesMacTable` **两张表**。

**`MATProto_PPPoEDis_Exit`**：调用 `UidMacTable_RemoveAll()` + `SesMacTable_RemoveAll()`。

**`MATProto_PPPoEDis_Rx`**（接收 PPPoE 发现报文）：
- 解析 PPPoE Code：
  | Code | 含义 | 查找的 Tag | 动作 |
  |---|---|---|---|
  | PADO (0x07) | 服务器 Offer | Host-Uniq (0x0103) | 查 UidMacTable → 换目标 MAC |
  | PADS (0x65) | 会话确认 | Host-Uniq (0x0103) | 查 UidMacTable → 换目标 MAC + `SesMacTableUpdate()` 记录会话 |
  | PADR (0x19) | 客户端请求 | AC-Cookie (0x0104) | 查 UidMacTable → 换目标 MAC |
  | PADI (0x09) | 发现 | — | 直接透传 |
  | PADT (0xa7) | 终止 | — | 查 SesMacTable 获取目标 MAC |
- tag 查找：遍历 PPPoE payload 的 TLV 链，匹配 `findTag`
- 如果查到的 entry 是 `uIDAddByUs`（本驱动添加的 tag），则在报文中移除该 tag → 收缩 skb → 修正 payload 长度

**`MATProto_PPPoEDis_Tx`**（发送 PPPoE 发现报文）：
- 解析 Code：
  | Code | 角色 | 查找/添加的 Tag |
  |---|---|---|
  | PADI (0x09) | 客户端发送 | Host-Uniq |
  | PADR (0x19) | 客户端发送 | Host-Uniq |
  | PADO (0x07) | 服务器发送 | AC-Cookie |
  | PADS (0x65) | 服务器发送 | AC-Cookie + 记录会话 |
  | PADT (0xa7) | — | 不处理 |
- 遍历 payload 查找对应的 tag：
  - 找到 → 用 tag 内容 + MAC 更新 `UidMacTable`
  - 未找到 → 更新 `UidMacTable` 但注 `uIDAddByUs=1`，同时在报文尾部**插入** tag（Host-Uniq 或 AC-Cookie），扩展 skb，修正 payload 长度
- PADS 时额外调用 `SesMacTableUpdate()` 建立会话映射

### 5.5 PPPoE 会话阶段处理器 (`cmm_mat_pppoe.c:156-161`, 函数: 921-970)

```
MATProtoPPPoESesHandle = { .init = MATProto_PPPoESes_Init, .tx = MATProto_PPPoESes_Tx,
                           .rx = MATProto_PPPoESes_Rx, .exit = MATProto_PPPoESes_Exit }
```

**`MATProto_PPPoESes_Init`**：直接返回 TRUE（表和锁由发现阶段 init 统一初始化）。

**`MATProto_PPPoESes_Exit`**：直接返回 TRUE（由发现阶段 exit 统一清理）。

**`MATProto_PPPoESes_Rx`**：
- 读取 Session ID
- `getInMacByOutMacFromSesMacTb()`: 用 `srcMac + sesID` 查 `SesMacTable`
- 返回查到的 `inMacAddr`，引擎会替换目标 MAC 为内部客户端的真实 MAC

**`MATProto_PPPoESes_Tx`**：**空操作**（发送方向不做地址转换，因为以太网头中的目标 MAC 已经是正确的）。

---

## 6. 引擎生命周期 (`cmm_mat.c`)

### `MATEngineInit`

```
MATEngineInit(device)
  │
  ├─ 遍历 MATProtoTb[] 所有 5 个协议
  │     └─ pHandle->init(&ph_dev->mat_cfg)
  │            └─ i==0: MATProto_IP_Init      → IPMacTable_init()
  │            └─ i==1: MATProto_ARP_Init     → IPMacTable_init() (共享)
  │            └─ i==2: MATProto_PPPoEDis_Init → UidMacTable + SesMacTable 分配
  │            └─ i==3: MATProto_PPPoESes_Init → TRUE (空)
  │            └─ i==4: MATProto_IPv6_Init    → IPv6MacTable_init()
  │
  ├─ OS_NdisAllocateSpinLock(&MATDBLock)
  ├─ [MAC_REPEATER_SUPPORT] bMACRepeaterEn = FALSE
  ├─ pPriv = ph_dev
  └─ status = MAT_ENGINE_STAT_INITED
```

如果某个协议 init 失败，跳转 `init_failed` 标签回滚已初始化的所有协议（调用其 exit）。

### `MATEngineExit`

```
MATEngineExit(device)
  │
  ├─ 遍历 MATProtoTb[] 所有协议
  │     └─ pHandle->exit(&ph_dev->mat_cfg)
  │
  ├─ status = MAT_ENGINE_STAT_EXITED
  └─ nodeCount = 0
```

### 发送入口判断 `MATPktRxNeedConvert`

引擎在桥接路径的入口侧判断当前报文是否需要经过 MAT 处理：
- AP 模式下 + APCLI 使能：目标 net_dev 是某个 `StaCfg[i].wdev.if_dev` 且对应的 APCLI 有效、非 A4 连接、非 WDS
- STA 模式下 + ETH_CONVERT：Dongle 模式启用

---

## 7. TX/RX 数据流全景

### 发送方向 (Tx) 数据流

```
桥接层发帧
  │
  ▼
MATPktRxNeedConvert() ──否──→ 跳过 MAT
  │是
  ▼
MATEngineTxHandle(pAd, pPkt, ifIdx, entry_type)
  │
  ├─ 读 EtherType ── VLAN ──→ 跳过 VLAN 再读
  │
  ├─ 匹配协议表:
  │     ├─ IP (0x0800)    → MATProto_IP_Tx    [iparp]
  │     │     ├─ 记录源 IP-MAC → IPMacTableUpdate
  │     │     └─ DHCP 处理 (68→67): bootp flag 广播化, chaddr 替换
  │     │
  │     ├─ ARP (0x0806)   → MATProto_ARP_Tx   [iparp]
  │     │     ├─ 记录发送者 IP-MAC → IPMacTableUpdate
  │     │     └─ 替换 Sender MAC 为自身
  │     │
  │     ├─ IPv6 (0x86DD)  → MATProto_IPv6_Tx  [ipv6]
  │     │     ├─ 记录源 IPv6-MAC → IPv6MacTableUpdate
  │     │     └─ ICMPv6: RS/RA/NS/NA/Redirect MAC 替换 + checksum 重算
  │     │
  │     ├─ PPPoE Disc (0x8863) → MATProto_PPPoEDis_Tx  [pppoe]
  │     │     ├─ Host-Uniq / AC-Cookie tag 查找或插入
  │     │     └─ PADS 时记录 SesMacTable
  │     │
  │     └─ PPPoE Ses (0x8864) → MATProto_PPPoESes_Tx  [pppoe]
  │           └─ 空操作（不处理）
  │
  └─ 返回新 skb（或 NULL 表示原 skb 不变）
```

### 接收方向 (Rx) 数据流

```
网卡接收帧
  │
  ▼
MATEngineRxHandle(pAd, pPkt, infIdx)
  │
  ├─ 多播/广播帧 → 跳过
  │
  ├─ 读 EtherType ── VLAN ──→ 跳过 VLAN
  │
  ├─ 匹配协议表:
  │     ├─ IP (0x0800)    → MATProto_IP_Rx    [iparp]
  │     │     └─ IPMacTableLookUp → 替换目标 MAC
  │     │
  │     ├─ ARP (0x0806)   → MATProto_ARP_Rx   [iparp]
  │     │     └─ IPMacTableLookUp → 替换 Target MAC
  │     │
  │     ├─ IPv6 (0x86DD)  → MATProto_IPv6_Rx  [ipv6]
  │     │     └─ IPv6MacTableLookUp → 替换目标 MAC
  │     │
  │     ├─ PPPoE Disc (0x8863) → MATProto_PPPoEDis_Rx  [pppoe]
  │     │     ├─ UidMacTableLookUp → 替换目标 MAC
  │     │     └─ PADS 时记录会话 + 自添加 tag 移除
  │     │
  │     └─ PPPoE Ses (0x8864) → MATProto_PPPoESes_Rx  [pppoe]
  │           └─ getInMacByOutMacFromSesMacTb → 替换目标 MAC
  │
  └─ 替换帧头中的目标 MAC 地址（6 字节）
```

---

## 8. 文件职责与交叉引用

| 文件 | 行数 | 职责 | 定义的全局符号 | 引用的外部符号 |
|---|---|---|---|---|
| `cmm_mat.c` | 413 | 引擎核心：Init/Exit/Tx入口/Rx入口/内存分配/Debug | `MATProtoTb[]`, `MATDBEntryAlloc`, `MATDBEntryFree`, `MATEngineInit`, `MATEngineExit`, `MATEngineTxHandle`, `MATEngineRxHandle`, `MATPktRxNeedConvert` | `MATProtoIPHandle`, `MATProtoARPHandle`, `MATProtoPPPoEDisHandle`, `MATProtoPPPoESesHandle`, `MATProtoIPv6Handle` (extern) |
| `cmm_mat_iparp.c` | 761 | IP + ARP 处理器 | `MATProtoIPHandle`, `MATProtoARPHandle` | — |
| `cmm_mat_ipv6.c` | 784 | IPv6 + ICMPv6 处理器 | `MATProtoIPv6Handle` | `IPv6ExtHdrHandle` (从 `ipv6.h` inline) |
| `cmm_mat_pppoe.c` | 973 | PPPoE 发现 + 会话处理器 | `MATProtoPPPoEDisHandle`, `MATProtoPPPoESesHandle` | — |
| `mat.h` | 203 | 共享类型定义 + 宏 | (头文件) | — |
| `ipv6.h` | 191 | IPv6 协议头结构 + 扩展头解析 | `IPv6ExtHdrHandle` (inline) | — |

**关键交叉引用**：
1. `cmm_mat.c` 的 `MATProtoTb[]` extern 引用了其他三个文件定义的 5 个 `MATProtoOps` 实例
2. `cmm_mat_iparp.c` 的 IP 和 ARP 处理器**共享**同一张 `IPMacTable`（通过 `pMatCfg->MatTableSet.IPMacTable`）
3. `cmm_mat_pppoe.c` 的发现阶段处理器初始化时同时分配 `UidMacTable` + `SesMacTable` 两张表；会话阶段处理器直接使用 SesMacTable
4. `cmm_mat_ipv6.c` 使用了 `ipv6.h` 中 `IPv6ExtHdrHandle()` 内联函数遍历扩展头
5. 所有文件通过 `pMatCfg`（`MAT_STRUCT *`）访问共享的 `MatTableSet`、`nodeCount` 和 `pPriv`

---

## 9. 设计模式总结

### 9.1 策略模式 (Strategy)

`MATProtoOps` 充当协议处理的抽象接口，`MATProtoTb[]` 注册表充当策略选择器，引擎根据 EtherType 动态分派到具体处理器。这是典型的策略模式——各协议处理算法可独立变化，引擎核心不感知细节。

### 9.2 虚函数表 (vtable)

`MATProtoOps` 的 4 个函数指针 `{init, tx, rx, exit}` 构成了协议处理器的虚函数表。引擎通过 `pHandle->xxx()` 调用，各处理器自行填充具体实现。

### 9.3 模板方法 (Template Method)

引擎核心的 `MATEngineTxHandle` / `MATEngineRxHandle` 定义处理框架（解析 EtherType、VLAN 处理、匹配分派），将具体的地址转换逻辑延迟到各协议的 `tx`/`rx` 回调中。

### 9.4 哈希表 + 老化

四张映射表均采用 `RTMP_HLIST_HEAD hash[64]` 的分离链接哈希表，配合 `lastTime` 时间戳实现老化淘汰。老化时间各表不同：
- IPMacTable / IPv6MacTable：5 分钟 (`MAT_TB_ENTRY_AGEOUT_TIME`)
- UidMacTable：5 分钟（重用 `MAT_TB_ENTRY_AGEOUT_TIME`）
- SesMacTable：3 秒 (`PPPoE_SES_ENTRY_AGEOUT_TIME`)

### 9.5 惰性插入 / 主动插入

PPPoE 发现阶段处理器实现了**双向学习**机制：
- Tx 方向：如果报文中没有 Host-Uniq / AC-Cookie tag，由驱动**主动插入**并记录映射
- Rx 方向：如果发现该 tag 是之前由本驱动插入的，处理完后**移除**该 tag，避免上游设备看到多余字段

### 9.6 写时复制 (Copy-on-Write)

所有需要修改报文内容的 Tx 处理函数都先检查 `OS_PKT_CLONED(pSkb)`，如果 skb 被共享则先 clone 再修改，避免影响其他引用者。

---

## 10. 待完善 / 遗留问题

1. **`MATDBLock` 已分配但未实际使用**：`MATEngineInit` 中分配了 spinlock，但在 `MATEngineRxHandle` 中的 `OS_SEM_LOCK(&MATDBLock)` 被注释掉了，多核并发时映射表操作缺乏保护。
2. **DHCPv6 处理器预留但未实现**：`MATProto_IPv6_Tx` 中 `case IPV6_NEXT_HEADER_UDP` 仅预留了 `DHCPv6_Handle_Tx` 注释，当前不做任何处理。
3. **PPPoE PADT 仅查表不删除**：`MATProto_PPPoEDis_Tx` 对 `PPPOE_CODE_PADT` 直接返回 NULL，不主动清除 SesMacTable 中的会话条目，依赖老化机制超时回收。`MATProto_PPPoEDis_Rx` 对 PADT 仅查表获取回程目标 MAC 后返回，也不删除会话。
4. **`nodeCount` 只增不减**：老化删除时 `pMatCfg->nodeCount` 会递减，但正常路径下的删除是否完全覆盖所有场景需验证。同时 `ETH_CONVERT_NODE_MAX` 上限检查只在内核配置 `ETH_CONVERT_SUPPORT` 时生效。
5. **`curMcastAddr` 非线程安全**：`IPMacTable` 和 `IPv6MacTable` 的 `curMcastAddr` 作为组播查询的临时缓冲区，在并发查询时可能互相覆盖。
