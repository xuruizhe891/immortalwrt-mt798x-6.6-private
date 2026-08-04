# 全链追溯报告：`cmm_mat_pppoe.c`

> **追溯日期**：2026-07-11
> **文件路径**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_mat_pppoe.c`
> **总行数**：973
> **编译守卫**：`#ifdef MAT_SUPPORT`（31行）~ `#endif /* MAT_SUPPORT */`（972行）
> **代码性质**：MediaTek SDK，Ralink NDIS 架构，PPPoE MAT 协议处理器

---

## 一、模块概述

本文件实现 **PPPoE 协议的 MAT（MAC Address Translation）引擎子模块**，负责在无线中继/桥接场景下转换 PPPoE 报文的 MAC 地址。

分为两个子阶段：

| 阶段 | 以太网类型 | 说明 |
|------|-----------|------|
| **Discovery（发现）** | `0x8863` | 处理 PADI/PADO/PADR/PADS/PADT，维护 `Host-Uniq <-> MAC` 映射 |
| **Session（会话）** | `0x8864` | 处理 PPP 会话数据，通过 `SessionID <-> MAC` 映射修正目标 MAC |

---

## 二、数据结构（全定义）

### 2.1 MAT_TABLE（来自 `mat.h:150-155`）

```c
typedef struct _MAT_TABLE_ {
    VOID    *IPMacTable;      // IPv4 地址表
    VOID    *IPv6MacTable;    // IPv6 地址表
    VOID    *SesMacTable;     // PPPoE 会话表 ← 本文件使用
    VOID    *UidMacTable;     // PPPoE 发现表 ← 本文件使用
} MAT_TABLE;
```

### 2.2 MAT_STRUCT（来自 `mat.h:165-174`）

```c
typedef struct _MAT_STRUCT_ {
    MAT_ENGINE_STATUS   status;
    NDIS_SPIN_LOCK      MATDBLock;
    MAT_TABLE           MatTableSet;       // ← 包含两个 PPPoE 子表
    UINT32              nodeCount;          // ← 节点计数，受 ETH_CONVERT_NODE_MAX(256) 限制
    VOID                *pPriv;
} MAT_STRUCT;
```

### 2.3 MATProtoOps（来自 `mat.h:177-182`）

```c
typedef struct _MATProtoOps {
    NDIS_STATUS (*init)(MAT_STRUCT *pMatCfg);
    PUCHAR      (*tx)(MAT_STRUCT *pMatCfg, PNDIS_PACKET pSkb, PUCHAR pLayerHdr, PUCHAR pMacAddr);
    PUCHAR      (*rx)(MAT_STRUCT *pMatCfg, PNDIS_PACKET pSkb, PUCHAR pLayerHdr, PUCHAR pMacAddr);
    NDIS_STATUS (*exit)(MAT_STRUCT *pMatCfg);
} MATProtoOps;
```

### 2.4 本文件定义的数据结构

#### UidMacMappingEntry（行 117-124）— Discovery 阶段 UID <-> MAC 映射

```c
typedef struct _UidMacMappingEntry {
    UCHAR isServer;                // 是否为 PPPoE 服务器
    UCHAR uIDAddByUs;              // Host-Uniq / AC-Cookie 是否由本驱动添加
    UCHAR uIDStr[PPPOE_DIS_UID_LEN];  // UID 字符串（6 字节）
    UCHAR macAddr[MAC_ADDR_LEN];   // 关联的 MAC 地址（6 字节）
    ULONG lastTime;                // 最后更新时间（jiffies）
    RTMP_HLIST_NODE list;          // 哈希链表节点
} UidMacMappingEntry;
```

#### UidMacMappingTable（行 126-129）— Discovery 阶段哈希表

```c
typedef struct _UidMacMappingTable {
    BOOLEAN valid;
    RTMP_HLIST_HEAD uidHash[MAT_MAX_HASH_ENTRY_SUPPORT];  // 64 槽
} UidMacMappingTable;
```

#### SesMacMappingEntry（行 134-140）— Session 阶段会话 <-> MAC 映射

```c
typedef struct _SesMacMappingEntry {
    UINT16  sessionID;             // PPPoE Session ID（网络字节序）
    UCHAR   outMacAddr[MAC_ADDR_LEN]; // 出方向 MAC
    UCHAR   inMacAddr[MAC_ADDR_LEN];  // 入方向 MAC
    ULONG   lastTime;
    RTMP_HLIST_NODE list;
} SesMacMappingEntry;
```

#### SesMacMappingTable（行 142-145）— Session 阶段哈希表

```c
typedef struct _SesMacMappingTable {
    BOOLEAN valid;
    RTMP_HLIST_HEAD sesHash[MAT_MAX_HASH_ENTRY_SUPPORT];  // 64 槽
} SesMacMappingTable;
```

---

## 三、函数调用链全追溯

### 3.1 函数索引表

| # | 函数名 | 行号 | 类型 | 可见性 | 返回值 | 调用者 |
|---|--------|------|------|--------|--------|--------|
| 1 | `dumpSesMacTb` | 164 | 调试 | 全局 | `NDIS_STATUS` | 外部调试 |
| 2 | `dumpUidMacTb` | 205 | 调试 | 全局 | `NDIS_STATUS` | 外部调试 |
| 3 | `UidMacTable_RemoveAll` | 249 | 清理 | static | `NDIS_STATUS` | `MATProto_PPPoEDis_Exit` |
| 4 | `SesMacTable_RemoveAll` | 279 | 清理 | static | `NDIS_STATUS` | `MATProto_PPPoEDis_Exit` |
| 5 | `UidMacTableUpdate` | 309 | 核心 | static | `PUidMacMappingEntry` | `MATProto_PPPoEDis_Tx` |
| 6 | `UidMacTableLookUp` | 400 | 查询 | static | `PUidMacMappingEntry` | `MATProto_PPPoEDis_Rx` |
| 7 | `getInMacByOutMacFromSesMacTb` | 436 | 查询 | static | `PUCHAR` | `MATProto_PPPoESes_Rx`、`MATProto_PPPoEDis_Rx` |
| 8 | `SesMacTableUpdate` | 470 | 核心 | static | `NDIS_STATUS` | `MATProto_PPPoEDis_Rx`、`MATProto_PPPoEDis_Tx` |
| 9 | `MATProto_PPPoEDis_Rx` | 541 | ops调用 | static | `PUCHAR` | 通过 `MATProtoPPPoEDisHandle.rx` |
| 10 | `MATProto_PPPoEDis_Tx` | 690 | ops调用 | static | `PUCHAR` | 通过 `MATProtoPPPoEDisHandle.tx` |
| 11 | `MATProto_PPPoEDis_Init` | 857 | ops调用 | static | `NDIS_STATUS` | 通过 `MATProtoPPPoEDisHandle.init` |
| 12 | `MATProto_PPPoEDis_Exit` | 905 | ops调用 | static | `NDIS_STATUS` | 通过 `MATProtoPPPoEDisHandle.exit` |
| 13 | `MATProto_PPPoESes_Rx` | 921 | ops调用 | static | `PUCHAR` | 通过 `MATProtoPPPoESesHandle.rx` |
| 14 | `MATProto_PPPoESes_Tx` | 945 | ops调用 | static | `PUCHAR` | 通过 `MATProtoPPPoESesHandle.tx` |
| 15 | `MATProto_PPPoESes_Init` | 959 | ops调用 | static | `NDIS_STATUS` | 通过 `MATProtoPPPoESesHandle.init` |
| 16 | `MATProto_PPPoESes_Exit` | 966 | ops调用 | static | `NDIS_STATUS` | 通过 `MATProtoPPPoESesHandle.exit` |

---

### 3.2 详细调用链

#### 调用链 A：`MATProto_PPPoEDis_Init`（行 857-901）

```
入口: MATProto_PPPoEDis_Init(pMatCfg)
│
├─ 检查 pMatCfg->MatTableSet.UidMacTable 是否为 NULL
│   ├─ 为 NULL → os_alloc_mem_suspend(NULL, &pMatCfg->MatTableSet.UidMacTable, sizeof(UidMacMappingTable))
│   │   ├─ 成功 → NdisZeroMemory + 64 次 RtmpHashHeadInit(&pUidMacTable->uidHash[i])
│   │   └─ 失败 → MTWF_DBG(ERROR) → return FALSE
│   └─ 非 NULL → 复用已分配内存
│
├─ pUidMacTable->valid = TRUE
│
├─ 检查 pMatCfg->MatTableSet.SesMacTable 是否为 NULL
│   ├─ 为 NULL → os_alloc_mem_suspend(NULL, &pMatCfg->MatTableSet.SesMacTable, sizeof(SesMacMappingTable))
│   │   ├─ 成功 → NdisZeroMemory + 64 次 RtmpHashHeadInit
│   │   └─ 失败 → MTWF_DBG(ERROR) → return FALSE
│   └─ 非 NULL → 复用
│
├─ pSesMacTable->valid = TRUE
└─ return TRUE
```

**返回值处理**：`NDIS_STATUS`（TRUE=成功，FALSE=分配失败）
**异常路径**：任一 `os_alloc_mem_suspend` 失败都返回 FALSE，但不回滚已分配的内存（UidMacTable 可能在 SesMacTable 分配失败时已设为有效）
**[警告] 未检查返回值**：`os_alloc_mem_suspend` 的返回值未在调用处检查，仅检查指针是否为 NULL

---

#### 调用链 B：`MATProto_PPPoEDis_Exit`（行 905-911）

```
入口: MATProto_PPPoEDis_Exit(pMatCfg)
├─ UidMacTable_RemoveAll(pMatCfg)
│   ├─ 获取 pUidMacTable = pMatCfg->MatTableSet.UidMacTable
│   ├─ 判空 → 是则 return TRUE
│   ├─ pUidMacTable->valid = FALSE
│   ├─ 遍历 64 个 hash 槽:
│   │   └─ RtmpHashListForEachSafe 遍历每个条目:
│   │       ├─ RtmpHashListDel(&pEntry->list)     [行 267]
│   │       └─ MATDBEntryFree(pMatCfg, pEntry)     [行 268]
│   └─ os_free_mem(pMatCfg->MatTableSet.UidMacTable)
│   └─ pMatCfg->MatTableSet.UidMacTable = NULL
│   └─ return TRUE
│
├─ SesMacTable_RemoveAll(pMatCfg)
│   └─ 同上模式（行 279-306）
│
└─ return TRUE
```

**关键变量**：`pUidMacTable->valid` 提前置 FALSE 防止并发访问
**锁**：未在此级别加锁（锁在 MAT 引擎层 `MATDBLock`）

---

#### 调用链 C：`MATProto_PPPoEDis_Rx`（行 541-673）— 发现阶段接收处理

```
入口: MATProto_PPPoEDis_Rx(pMatCfg, pSkb, pLayerHdr, pDevMacAdr)
│
├─ [行 553-554] 计算 pData/pDataEnd
├─ [行 556-557] 边界检查: pData + 6 > pDataEnd → return NULL
├─ [行 559-560] VER/TYPE 检查: *(pData) != 0x11 → return NULL
├─ [行 563] pData++ (跳过 VER/TYPE)
│
├─ [行 565-594] switch(*pData) 按 PPPoE Code 分流:
│   ├─ PADO (0x07) → findTag = HOST_UNIQ (0x0103)
│   ├─ PADS (0x65) → findTag = HOST_UNIQ, needUpdateSesTb=1,
│   │                 获取 pCliMac=srcMac, pSrvMac=dstMac
│   ├─ PADR (0x19) → findTag = AC_COOKIE (0x0104)
│   ├─ PADI (0x09) → return NULL  // 不处理，直接转发
│   ├─ PADT (0xa7) → isPADT=1, 获取 pOutMac=dstMac
│   └─ default → return NULL
│
├─ [行 597] pData++ (跳过 Code)
├─ [行 599-600] needUpdateSesTb||isPADT → 读取 sesID = ntohs(*pData)
│
├─ [行 602-605] isPADT 分支:
│   ├─ pInMac = getInMacByOutMacFromSesMacTb(pMatCfg, pOutMac, sesID)
│   └─ return pInMac  // 返回修正后 MAC（可能为 NULL）
│
├─ [行 608-616] 跳过 SessionID(2B)，读取 payloadLen，边界检查:
│   ├─ payloadLen == 0 → return NULL
│   ├─ payloadLen > 0xFFFF → return NULL
│   └─ pDataEnd - pData < payloadLen → return NULL
│
├─ [行 619-636] 循环解析 PPPoE Tag 查找目标 Tag:
│   ├─ 每步检查 pData+4 > pDataEnd → return NULL
│   ├─ 读到 tagID == findTag && tagLen > 0 → pTagContent = pData+4; break
│   └─ 否则 pData += tagLen+4; leftLen -= tagLen+4
│
├─ [行 639-640] pTagContent + tagLen > pDataEnd → return NULL
│
├─ [行 643-670] pTagContent 非 NULL 时处理:
│   ├─ pEntry = UidMacTableLookUp(pMatCfg, pTagContent, tagLen)
│   │
│   ├─ [行 647-662] pEntry && pEntry->uIDAddByUs:
│   │   ├─ 计算 removedTagLen = 4 + tagLen
│   │   ├─ 移动后续数据覆盖被移除的 tag
│   │   ├─ OS_PKT_TAIL_ADJUST(pSkb, removedTagLen)  // skb_trim
│   │   └─ 更新 payloadLen 字段
│   │
│   ├─ [行 664-666] needUpdateSesTb:
│   │   └─ SesMacTableUpdate(pMatCfg, pEntry->macAddr, sesID, pSrvMac)
│   │
│   └─ [行 668] return pEntry->macAddr
│
└─ [行 672] return NULL
```

**返回值意义**：非 NULL = 转换后的目标 MAC 地址指针；NULL = 不做转换
**[警告] 未检查返回值**：
- `UidMacTableLookUp` 返回 NULL 时，下一行 `pEntry->uIDAddByUs` 直接使用，但实际在 `if (pEntry)` 内使用，安全
- `SesMacTableUpdate` 返回值 `pEntry->macAddr` 行 668 使用（来自 `UidMacTableLookUp`，但在 664 行调用 `SesMacTableUpdate` 后没有检查其返回值）
- `getInMacByOutMacFromSesMacTb`（行 603）返回值直接 return，无错误处理

**[警告] 静默错误**：
- 行 559 `*(pData) != 0x11` 静默 return NULL，无日志
- 行 584 PADI 静默转发
- 行 593 default 静默忽略
- 行 623 `pData+4 > pDataEnd` 静默 return NULL
- 行 640 `pTagContent+tagLen > pDataEnd` 静默 return NULL

---

#### 调用链 D：`MATProto_PPPoEDis_Tx`（行 690-853）— 发现阶段发送处理

```
入口: MATProto_PPPoEDis_Tx(pMatStruct, pSkb, pLayerHdr, pDevMacAdr)
│
├─ [行 709-713] 获取数据包指针
├─ [行 716-717] VER/TYPE != 0x11 → return NULL
├─ [行 720-722] pData++ 越界检查 → return NULL
│
├─ [行 724-753] switch(*pData):
│   ├─ PADI/PADR → findTag = HOST_UNIQ
│   ├─ PADO/PADS → isServer=1, findTag=AC_COOKIE
│   │   └─ PADS 时 needUpdateSesTb=1
│   ├─ PADT → return NULL  // TODO: 未处理，让条目自动超时
│   └─ default → return NULL
│
├─ [行 759-764] pData++ 越界检查 + 读 sesID(needUpdateSesTb)
├─ [行 767-769] 跳过 SessionID 越界检查
├─ [行 771-779] os_move_mem(&payloadLen)，payloadLen 转换 + 越界检查
├─ [行 782-783] leftLen 检查 → 0 或 >0xFFFF → return NULL
│
├─ [行 785-800] 循环解析 Tag:
│   ├─ [行 789] tagID==findTag && tagLen>0 && leftLen>=tagLen+4 → 命中
│   └─ [行 795-796] leftLen < tagLen+4 → break (残包)
│
├─ [行 803] pEntry = UidMacTableUpdate(pMatStruct, pSrcMac, pDstMac, pTagContent, tagLen, isServer)
│   │
│   ├─ [行 805-847] pEntry && pTagContent==NULL（本驱动首次见此会话):
│   │   ├─ [行 808-815] 包克隆处理（CLONED → copy; 否则复用原包）
│   │   │   └─ pModSkb == NULL → return NULL
│   │   ├─ [行 820-846] OS_PKT_TAIL_BUF_EXTEND（skb_put）追加 tag:
│   │   │   ├─ tailHead == NULL → 跳过（无日志）
│   │   │   └─ isServer → 追加 AC-Cookie(0x0104)
│   │   │           否则 → 追加 Host-Uniq(0x0103)
│   │   │   └─ 更新 payloadLen += 4 + PPPOE_DIS_UID_LEN
│   │   └─ tailHead > pPPPPoETail → 纠正 tailHead（安全修正？）
│   │
│   ├─ [行 849-850] needUpdateSesTb:
│   │   └─ SesMacTableUpdate(pMatStruct, pSrcMac, sesID, pDstMac)
│   │
│   └─ [行 852] return (PUCHAR)pModSkb  // 返回修改后的包（NULL=不修改）
```

**返回值意义**：非 NULL = 修改后的 skb 指针；NULL = 不做修改
**[警告] 未检查返回值**：
- `UidMacTableUpdate` 返回值（行 803）虽在 if 中判断但仅检查 pEntry 非 NULL，未检查具体内容
- `OS_PKT_TAIL_BUF_EXTEND` / `skb_put` 行 818 返回值未检查（行 820 if (tailHead) 处理了）
- `os_move_mem` 行 771 返回值未检查

**[警告] 静默错误**：
- PADT 行 749：TODO 标注，条目只能靠超时老化
- 行 782 `!leftLen || leftLen > 0xFFFF` 静默 return NULL
- 行 795-796 残包 break 后 pTagContent 仍为 NULL，后续分配给 pEntry 一个条目但不追加 tag（行 805 判断 `pTagContent == NULL`）

---

#### 调用链 E：`UidMacTableUpdate`（行 309-397）— UID-MAC 核心更新

```
入口: UidMacTableUpdate(pMatCfg, pInMac, pOutMac, pTagInfo, tagLen, isServer)
│
├─ [行 324-327] 表无效 → return NULL
│
├─ [行 329-342] 确定 UID 来源:
│   ├─ pTagInfo && tagLen>0 → 使用 pTagInfo（对端提供的 UID）
│   └─ 否则 → 根据 isServer 决定使用 pOutMac（服务器端）或 pInMac（客户端）
│       └─ uIDAddByUs = 1（标记为本驱动添加）
│
├─ [行 344-347] XOR 哈希计算 hashVal → hashIdx = hashVal % 64
│
├─ [行 350-369] 遍历桶中已有条目:
│   ├─ [行 354-360] UID 和 MAC 都匹配 → 更新 isServer/lastTime，return pEntry
│   └─ [行 362-368] 超时老化（RTMP_TIME_AFTER → lastTime+5min）:
│       ├─ RtmpHashListDelInit + MATDBEntryFree
│       └─ nodeCount 递减
│
├─ [行 372-377] #ifdef ETH_CONVERT_SUPPORT:
│   └─ nodeCount >= 256 → return FALSE（[警告] 类型错误：return FALSE 但返回类型为 PUidMacMappingEntry，FALSE 被隐式转为 NULL）
│
├─ [行 379-394] 分配新条目:
│   ├─ MATDBEntryAlloc 失败 → return NULL
│   ├─ 填充字段 + NdisMoveMemory + NdisGetSystemUpTime
│   ├─ RtmpHashNodeInit + RtmpHashListAddHead 插入哈希表
│   └─ nodeCount++ → return pNewEntry
│
└─ [行 396] return NULL
```

**[警告] 关键问题**：行 374-375 `return FALSE` 类型不匹配，`FALSE` (0/NDIS_STATUS_FAILURE) 被隐式转为指针 NULL，运行时等于 return NULL，没有实质危害但语义错误。

---

#### 调用链 F：`UidMacTableLookUp`（行 400-433）— UID-MAC 查询

```
入口: UidMacTableLookUp(pMatCfg, pTagInfo, tagLen)
├─ [行 413-414] 表无效 → return NULL
├─ [行 417-422] XOR 哈希 → hashIdx
├─ [行 423-429] 遍历桶:
│   └─ NdisEqualMemory 匹配 → 更新 lastTime → return pEntry
└─ [行 432] return NULL
```

---

#### 调用链 G：`SesMacTableUpdate`（行 470-534）— Session-MAC 核心更新

```
入口: SesMacTableUpdate(pMatCfg, inMacAddr, sesID, outMacAddr)
│
├─ [行 484-485] 表无效 → return FALSE
├─ [行 487] hashIdx = sesID % 64
├─ [行 489-508] 遍历桶:
│   ├─ [行 493-499] sessionID + inMac + outMac 全匹配 → 更新 lastTime → return TRUE
│   └─ [行 501-507] 超时老化（PPPoE_SES_ENTRY_AGEOUT_TIME=3000）→ 删除
│
├─ [行 510-515] #ifdef ETH_CONVERT_SUPPORT:
│   └─ nodeCount >= 256 → return FALSE
│
├─ [行 517-531] 分配新条目:
│   ├─ MATDBEntryAlloc 失败 → return FALSE
│   └─ 填充 + 插入哈希表 + nodeCount++
│
└─ [行 533] return FALSE
```

---

#### 调用链 H：`getInMacByOutMacFromSesMacTb`（行 436-464）

```
入口: getInMacByOutMacFromSesMacTb(pMatCfg, outMac, sesID)
├─ [行 447-448] 表无效 → return NULL
├─ [行 451] hashIdx = sesID % 64
├─ [行 452-460] 遍历桶:
│   └─ sessionID 匹配 && outMac 匹配 → 更新 lastTime → return inMacAddr
└─ [行 463] return NULL
```

**[警告] 未检查返回值**：调用者 `MATProto_PPPoEDis_Rx`（行 603）和 `MATProto_PPPoESes_Rx`（行 940）都直接 return 查询结果，调用方必须处理 NULL

---

#### 调用链 I：`MATProto_PPPoESes_Rx`（行 921-942）— 会话阶段接收

```
入口: MATProto_PPPoESes_Rx(pMatCfg, pSkb, pLayerHdr, pDevMacAdr)
├─ [行 931-934] 边界检查: pData+6 > pDataEnd → return NULL
├─ [行 935-936] pData += 2（跳过 VER/TYPE/Code）
├─ [行 938] sesID = ntohs(get_unaligned(pData as UINT16))
├─ [行 940] dstMac = getInMacByOutMacFromSesMacTb(pMatCfg, srcMac, sesID)
└─ [行 941] return dstMac
```

**返回值意义**：非 NULL = 修正后的目标 MAC；NULL = 不修正
**注意**：传入 `pLayerHdr` 指向 PPPoE 头部，通过 `pData+2` 获取 SessionID

---

#### 调用链 J：`MATProto_PPPoESes_Tx`（行 945-955）— 会话阶段发送

```
入口: MATProto_PPPoESes_Tx(pMatStruct, pSkb, pLayerHdr, pDevMacAdr)
└─ return NULL  // 不做处理
```

---

## 四、条件编译表

| 宏 | 作用域 | 位置 | 含义 |
|----|--------|------|------|
| `MAT_SUPPORT` | 整个文件 | 行 31-972 | MAT 引擎总开关 |
| `ETH_CONVERT_SUPPORT` | 节点计数限制 | 行 372-377, 510-515 | Ethernet Converter 模式限制最大 256 节点 |

**`ETH_CONVERT_SUPPORT` 定义来源**：
- `mk/config/config_ap.mk:229`：`WFLAGS += -DCONFIG_APSTA_MIXED_SUPPORT -DETH_CONVERT_SUPPORT`
- `mk/config/config_sta.mk:89`：`WFLAGS += -DETH_CONVERT_SUPPORT -DMAT_SUPPORT`（条件：`CONFIG_ETH_CONVERT_SUPPORT=y`）

**`ETH_CONVERT_NODE_MAX` 定义**（`include/rtmp.h:4191`）：`#define ETH_CONVERT_NODE_MAX 256`

---

## 五、函数指针表

| ops 实例 | 类型 | 行号 | init | tx | rx | exit |
|----------|------|------|------|----|----|------|
| `MATProtoPPPoEDisHandle` | `struct _MATProtoOps` | 148-153 | `MATProto_PPPoEDis_Init` | `MATProto_PPPoEDis_Tx` | `MATProto_PPPoEDis_Rx` | `MATProto_PPPoEDis_Exit` |
| `MATProtoPPPoESesHandle` | `struct _MATProtoOps` | 156-161 | `MATProto_PPPoESes_Init` | `MATProto_PPPoESes_Tx` | `MATProto_PPPoESes_Rx` | `MATProto_PPPoESes_Exit` |

**注册位置**（`cmm_mat.c:55-61`）：

```c
static MATProtoTable MATProtoTb[] = {
    {ETH_P_IP,          &MATProtoIPHandle},
    {ETH_P_ARP,         &MATProtoARPHandle},
    {ETH_P_PPP_DISC,    &MATProtoPPPoEDisHandle},  // 0x8863
    {ETH_P_PPP_SES,     &MATProtoPPPoESesHandle},  // 0x8864
    {ETH_P_IPV6,        &MATProtoIPv6Handle},
};
```

**命名空间**：`MATProtoPPPoEDisHandle`、`MATProtoPPPoESesHandle` 两个符号在外部引用（`extern MATProtoOps MATProtoPPPoEDisHandle`），是本文件的导出边界（非 EXPORT_SYMBOL，是 extern struct）。

---

## 六、宏定义表

| 宏 | 行号 | 值 | 说明 |
|----|------|-----|------|
| `PPPOE_CODE_PADI` | 105 | `0x09` | PPPoE Active Discovery Initiation |
| `PPPOE_CODE_PADO` | 106 | `0x07` | PPPoE Active Discovery Offer |
| `PPPOE_CODE_PADR` | 107 | `0x19` | PPPoE Active Discovery Request |
| `PPPOE_CODE_PADS` | 108 | `0x65` | PPPoE Active Discovery Session-confirmation |
| `PPPOE_CODE_PADT` | 109 | `0xa7` | PPPoE Active Discovery Terminate |
| `PPPOE_TAG_ID_HOST_UNIQ` | 110 | `0x0103` | Host-Uniq Tag ID |
| `PPPOE_TAG_ID_AC_COOKIE` | 111 | `0x0104` | AC-Cookie Tag ID |
| `PPPOE_DIS_UID_LEN` | 116 | `6` | UID 字符串长度 |
| `PPPoE_SES_ENTRY_AGEOUT_TIME` | 113 | `3000` | Session 条目老化时间（ms） |

**外部关键宏**（追溯到定义位置）：

| 宏/类型 | 定义位置 | 值/含义 |
|---------|---------|---------|
| `MAT_MAX_HASH_ENTRY_SUPPORT` | `include/mat.h:102` | `64` |
| `MAT_TB_ENTRY_AGEOUT_TIME` | `include/mat.h:103` | `5 * 60 * OS_HZ`（5 分钟） |
| `MAC_ADDR_LEN` | `include/os/rt_linux.h:282` | `6` |
| `NDIS_STATUS` | `include/os/rt_linux.h` | `UINT32` |
| `PUCHAR` | `include/os/none_type.h` | `unsigned char *` |
| `PNDIS_PACKET` | `include/os/rt_linux.h:928` | `struct sk_buff *` |
| `RTMP_HLIST_NODE` | `include/os/rt_linux_cmm.h:224` | `struct hlist_node` |
| `RTMP_HLIST_HEAD` | `include/os/rt_linux_cmm.h:223` | `struct hlist_head` |
| `OS_NTOHS` | `include/os/rt_linux.h:1013` | `ntohs()` |
| `OS_HTONS` | `include/os/rt_linux.h:1015` | `htons()` |
| `NdisMoveMemory` | `include/os/rt_linux.h:510` | `memmove` |
| `NdisZeroMemory` | `include/os/rt_linux.h:512` | `memset(..., 0)` |
| `NdisEqualMemory` | `include/os/rt_linux.h:515` | `!memcmp` |
| `NdisGetSystemUpTime` | `include/os/rt_linux.h:623` | `*time = jiffies` |
| `RtmpHashListForEachSafe` | `include/os/rt_linux_cmm.h:232` | `hlist_for_each_entry_safe` |
| `RtmpHashListDelInit` | `include/os/rt_linux_cmm.h:228` | `hlist_del_init` |
| `RtmpHashNodeInit` | `include/os/rt_linux_cmm.h:226` | `INIT_HLIST_NODE` |
| `RtmpHashHeadInit` | `include/os/rt_linux_cmm.h:225` | `INIT_HLIST_HEAD` |
| `RtmpHashListAddHead` | `include/os/rt_linux_cmm.h:229` | `hlist_add_head` |
| `GET_OS_PKT_DATAPTR` | `include/os/rt_linux.h:931` | `skb->data` |
| `GET_OS_PKT_DATATAIL` | `include/os/rt_linux.h:942` | `skb_tail_pointer(skb)`（>=2.6.22） |
| `GET_OS_PKT_LEN` | `include/os/rt_linux.h:936` | `skb->len` |
| `OS_PKT_TAIL_ADJUST` | `include/os/rt_linux.h:981` | `skb_trim` |
| `OS_PKT_TAIL_BUF_EXTEND` | `include/os/rt_linux.h:987` | `skb_put` |
| `OS_PKT_CLONED` | `include/os/rt_linux.h:973` | `skb_cloned` |
| `OS_PKT_COPY` | `include/os/rt_linux.h:974` | `skb_copy` |
| `IS_EQUAL_MAC` | `include/mat.h:119` | XOR 所有 6 字节 |
| `MAC2STR` | `include/common/debug.h:395` | `%pM` format |
| `MACSTR` | `include/common/debug.h:396` | `addr` as pointer |
| `get_unaligned` | `include/os/rt_linux.h:57` | `<asm/unaligned.h>` |
| `RTMP_TIME_AFTER` | `include/os/rt_linux.h:618` | `time_after(a, b)`（内核） |
| `ETH_CONVERT_NODE_MAX` | `include/rtmp.h:4191` | `256` |
| `MATDBEntryAlloc` | `common/cmm_mat.c:75` | `os_alloc_mem` |
| `MATDBEntryFree` | `common/cmm_mat.c:67` | `os_free_mem` |
| `os_alloc_mem_suspend` | `include/rt_os_util.h:58` | 声明（实现见 rt_os_util.c） |
| `os_move_mem` | `include/common/mt_os_util.h:44` | `memcpy` 封装 |
| `MTWF_DBG` | （trace 略） | 调试打印宏 |
| `MTWF_PRINT` | （trace 略） | 普通打印宏 |

---

## 七、未检查返回值表

| 调用位置（行号） | 函数/宏 | 返回值类型 | 后果 |
|-----------------|---------|-----------|------|
| 867, 885 | `os_alloc_mem_suspend` | `NDIS_STATUS` | 未检查返回值，只检查指针 NULL |
| 603 | `getInMacByOutMacFromSesMacTb` | `PUCHAR` | 直接 return，调用方需自行判 NULL |
| 644 | `UidMacTableLookUp` | `PUidMacMappingEntry` | 外层 if(pEntry) 保护，安全 |
| 666 | `SesMacTableUpdate` | `NDIS_STATUS` | 返回值被丢弃，不影响流程 |
| 771 | `os_move_mem` | `VOID` | 无返回值 |
| 803 | `UidMacTableUpdate` | `PUidMacMappingEntry` | 外层 if(pEntry) 保护，安全 |
| 818 | `OS_PKT_TAIL_BUF_EXTEND` | `PUCHAR` (skb_put) | 外层 if(tailHead) 保护，安全 |
| 850 | `SesMacTableUpdate` | `NDIS_STATUS` | 返回值被丢弃 |

---

## 八、静默错误表

| 位置（行号） | 条件 | 行为 |
|-------------|------|------|
| 559 | `*pData != 0x11` | 静默 return NULL |
| 584 | `PPPOE_CODE_PADI` (Rx) | 静默不处理 return NULL |
| 593 | `default` (Rx Discovery) | 静默 return NULL |
| 623 | `pData+4 > pDataEnd` | 静默 return NULL |
| 640 | `pTagContent+tagLen > pDataEnd` | 静默 return NULL |
| 717 | `*pData != 0x11` | 静默 return NULL |
| 722 | `pData >= pkt_end` (Tx) | 静默 return NULL |
| 749 | `PPPOE_CODE_PADT` (Tx) | 静默 return NULL，TODO 未处理 |
| 752 | `default` (Tx Discovery) | 静默 return NULL |
| 761 | `pData >= pkt_end-2` (Tx) | 静默 return NULL |
| 769 | `pData >= pkt_end-2` (Tx) | 静默 return NULL |
| 782 | `!leftLen \|\| leftLen > 0xFFFF` (Tx) | 静默 return NULL |
| 796 | `leftLen < tagLen+4` (Tx) | break 后 pTagContent 为 NULL |

---

## 九、锁分析

本文件 **不直接加锁**。所有锁集中在 MAT 引擎层：

- `MAT_STRUCT.MATDBLock`（`mat.h:167`）— `NDIS_SPIN_LOCK`
- 调用者（`cmm_mat.c`）在调用 ops 函数前后持有/释放此锁

---

## 十、内存管理

| 操作 | 函数/宏 | 频率 |
|------|---------|------|
| 分配（初始化） | `os_alloc_mem_suspend` | Init 时分配 2 个表 |
| 分配（运行时） | `MATDBEntryAlloc` → `os_alloc_mem` | 每条新会话/发现条目 |
| 释放（清除全部） | `MATDBEntryFree` → `os_free_mem` | Exit 时遍历 64 槽 |
| 释放（老化/匹配） | `RtmpHashListDelInit` + `MATDBEntryFree` | 超时或退出时 |

**[警告] nodeCount 可能溢出**：创建新条目时递增，删除时递减有条件（`if (pMatCfg->nodeCount > 0)`），理论上如果删除代码的递减执行次数不等于递增次数，会导致计数偏差。

---

## 十一、循环分析

| 函数 | 行号 | 循环类型 | 最大迭代 |
|------|------|---------|---------|
| `dumpSesMacTb` | 189-198 | for(0..63) + hlist_for_each_entry_safe | 64 桶 |
| `dumpUidMacTb` | 230-241 | for(0..63) + hlist_for_each_entry_safe | 64 桶 |
| `UidMacTable_RemoveAll` | 262-270 | for(0..63) + hlist_for_each_entry_safe | 64 桶 |
| `SesMacTable_RemoveAll` | 292-300 | for(0..63) + hlist_for_each_entry_safe | 64 桶 |
| `UidMacTableUpdate` | 350-369 | hlist_for_each_entry_safe | 桶内条目数 |
| `UidMacTableLookUp` | 423-429 | hlist_for_each_entry_safe | 桶内条目数 |
| `getInMacByOutMacFromSesMacTb` | 452-460 | hlist_for_each_entry_safe | 桶内条目数 |
| `SesMacTableUpdate` | 489-508 | hlist_for_each_entry_safe | 桶内条目数 |
| `Rx Discovery Tag 解析` | 621-636 | while(leftLen≥0) | payloadLen/8 约 |
| `Tx Discovery Tag 解析` | 785-800 | while(leftLen≥4) | payloadLen/8 约 |

---

## 十二、其他模块引用

| 文件 | 引用方式 | 说明 |
|------|---------|------|
| `common/cmm_mat.c` | `extern MATProtoOps MATProtoPPPoEDisHandle/SesHandle` | 注册 ops 到协议表 |
| `include/mat.h` | 类型定义 | `MAT_STRUCT`, `MAT_TABLE`, `MATProtoOps`, 常量 |
| `include/rtmp.h` | `ETH_CONVERT_NODE_MAX` | 256 节点限制 |
| `common/cmm_mat.c` | `MATDBEntryAlloc/Free` | 内存分配器 |
| `include/rt_os_util.h` | `os_alloc_mem_suspend` | 挂起安全分配 |
| `include/common/mt_os_util.h` | `os_move_mem` | 内存拷贝封装 |
| `include/os/rt_linux.h` | 全部 OS 抽象宏 | 包操作、Ndis、字节序 |
| `include/os/rt_linux_cmm.h` | 哈希链表宏 | `hlist_*` 封装 |
| `include/common/debug.h` | MAC 打印宏 | `MACSTR`, `MAC2STR` |

---

## 十三、边界 / 闭环 / 未完成项

### 13.1 已处理的边界
- 所有 `pData` 越界检查（`> pDataEnd` / `>= pkt_end`）
- payload len 检查
- Tag 解析边界
- 缓存 `skb_cloned` 判断

### 13.2 设计上的 TODO
- **行 744-748**：PADT 在 Tx 方向未处理，注释 `// TODO: currently we didn't handle PADT packet. We just leave the session entry and make it age-out automatically.`
- **ROBUSTNESS**：`UidMacTableUpdate` 行 374 `return FALSE`（类型应为指针）— 因 `FALSE` 在 NDIS_STATUS 中是 0，隐式转为 NULL 指针，行为正确但类型不匹配

### 13.3 Discovery vs Session 不对称性
- Discovery `MATProto_PPPoEDis_Tx` **会修改 skb**（追加 tag），返回修改后的 skb 指针
- Session `MATProto_PPPoESes_Tx` **不处理**，直接 return NULL
- `MATProto_PPPoEDis_Rx` **会删除 tag**（skb_trim），修改包内容
- `MATProto_PPPoESes_Rx` **只查询转发**，不修改包

### 13.4 没有 EXPORT_SYMBOL
本文件没有使用 `EXPORT_SYMBOL`。导出边界是通过 `extern struct` 引用在 `cmm_mat.c` 中链接的。两个 ops 结构体本身是全局符号，链接器负责解析。

---

## 十四、汇总

| 指标 | 计数 |
|------|------|
| 函数总数 | 16（2 全局 debug + 10 static 内部 + 4 static ops 入口） |
| 调用链（从 ops 入口出发） | 6（Init/Exit/Rx/Tx × 2 阶段） |
| 内部函数调用深度 | 最深 4 层 |
| 涉及外部文件 | 12 个以上（包括头文件和 .c 依赖） |
| 条件编译分支 | 2（MAT_SUPPORT, ETH_CONVERT_SUPPORT） |
| 函数指针表 | 2（Dis 和 Ses ops 结构体） |
| 未检查返回值 | 7 处（见第 7 节） |
| 静默错误路径 | 14 条（见第 8 节） |
| 显式 TODO | 1（PADT Tx 未处理） |
| 类型不匹配 | 1（FALSE 作为指针返回） |
| 锁定层 | 引擎层（文件内不加锁） |
| 超时老化 | 2 种：5min（Discovery）+ 3s（Session） |
| 哈希槽数 | 64（MAT_MAX_HASH_ENTRY_SUPPORT） |
