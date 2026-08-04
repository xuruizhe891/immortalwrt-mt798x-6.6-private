# cmm_mat_ipv6.c 全链追溯报告

**目标文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_mat_ipv6.c` (784 行)  
**编译守卫**: `#ifdef MAT_SUPPORT`  
**模块摘要**: MAT (MAC Address Translation) 引擎中 IPv6 协议处理子模块，负责 IPv6/ICMPv6 报文在 STA 模式下的地址转换（将上层协议地址翻译为 MAC 地址）  
**哈希表**: 64 桶 × hlist，IPv6→MAC 映射  
**超时淘汰**: 5 分钟 (`MAT_TB_ENTRY_AGEOUT_TIME = 5 * 60 * OS_HZ`)

---

## 一、数据结构定义

### 1.1 `IPv6MacMappingEntry` (46-51)
```c
typedef struct _IPv6MacMappingEntry {
    UCHAR ipv6Addr[16];                    /* IPv6 地址, 网络字节序 */
    UCHAR macAddr[MAC_ADDR_LEN];           /* MAC 地址, 6 字节 */
    ULONG lastTime;                        /* 最后更新时间戳 (jiffies) */
    RTMP_HLIST_NODE list;                  /* 内核 hlist 节点 */
} IPv6MacMappingEntry, *PIPv6MacMappingEntry;
```

### 1.2 `IPv6MacMappingTable` (54-58)
```c
typedef struct _IPv6MacMappingTable {
    BOOLEAN valid;                                                 /* 表是否已初始化 */
    RTMP_HLIST_HEAD hash[MAT_MAX_HASH_ENTRY_SUPPORT];             /* 64 个哈希桶 */
    UCHAR curMcastAddr[MAC_ADDR_LEN];                              /* 当前组播 MAC 缓存 */
} IPv6MacMappingTable;
```

### 1.3 `MATProtoIPv6Handle` — 函数指针表全局实例 (61-66)
```c
struct _MATProtoOps MATProtoIPv6Handle = {
    .init = MATProto_IPv6_Init,
    .tx   = MATProto_IPv6_Tx,
    .rx   = MATProto_IPv6_Rx,
    .exit = MATProto_IPv6_Exit,
};
```
**注册点**: `cmm_mat.c:60` — 挂入 `MATProtoTb[]` 分发表:
```c
static MATProtoTable MATProtoTb[] = {
    ...,
    {ETH_P_IPV6, &MATProtoIPv6Handle},  /* IPv6 handler */
};
```
**调用链**: `MATEngineTxHandle()` (cmm_mat.c:203-205) 和 `MATEngineRxHandle()` (cmm_mat.c:274-277) 通过 `pHandle->tx/rx` 函数指针分发。

### 1.4 `IPV6_LOOPBACKADDR` (37)
```c
const UCHAR IPV6_LOOPBACKADDR[] = {0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,1};
```

---

## 二、完整调用链追溯 (11 条)

### 链 1: `MATProto_IPv6_Init` — MAT 引擎 IPv6 模块初始化
```
入口: MATProto_IPv6_Init(pMatCfg)                          [702-709]
调用方: cmm_mat.c 分发表 (MATProtoTb[].pHandle->init)
返回值: NDIS_STATUS (实际是 BOOLEAN)
  └─→ IPv6MacTable_init(pMatCfg)                          [663-689]
        ├─ [668-669] 若 pMatCfg->MatTableSet.IPv6MacTable != NULL:
        │     复用已有表, 直接 return TRUE (不重新初始化)
        │
        └─ [670-685] 首次分配:
              ├─ os_alloc_mem_suspend(NULL, &pMatCfg->MatTableSet.IPv6MacTable,
              │                       sizeof(IPv6MacMappingTable))
              │   └─→ rt_linux.c:388-405
              │        └─ kmalloc(size, GFP_KERNEL)         /* 可睡眠分配 */
              │        └─ 返回 NDIS_STATUS_SUCCESS / NDIS_STATUS_FAILURE
              │
              ├─ [673] 若分配失败:
              │   └─ MTWF_DBG("Allocate memory failed!")   /* ERROR 级别 */
              │   └─ return FALSE                           /* 初始化失败 */
              │
              ├─ [677] NdisZeroMemory(pIPv6MacTable, sizeof(IPv6MacMappingTable))
              │   └─→ memset(dst, 0, len)                  [rt_linux.h:512]
              │
              ├─ [678-679] for i=0..63:
              │   └─ RtmpHashHeadInit(&pIPv6MacTable->hash[i])
              │       └─→ INIT_HLIST_HEAD(h)               [内核宏]
              │
              ├─ [680] pIPv6MacTable->valid = TRUE
              └─ return TRUE
```

**异常路径**: kmalloc 失败 → 日志 + return FALSE  
**锁**: 无锁操作 (caller 应保证串行)

---

### 链 2: `MATProto_IPv6_Exit` — MAT 引擎 IPv6 模块退出
```
入口: MATProto_IPv6_Exit(pMatCfg)                          [692-699]
调用方: cmm_mat.c 分发表 (MATProtoTb[].pHandle->exit)
返回值: NDIS_STATUS
  └─→ IPv6MacTable_RemoveAll(pMatCfg)                      [631-660]
        ├─ [638-639] 若 pIPv6MacTable == NULL: return TRUE  /* 静默成功 */
        │
        ├─ [641-654] 若 valid:
        │   ├─ [644] pIPv6MacTable->valid = FALSE (标记失效)
        │   │
        │   └─ [646-653] for i=0..63:
        │       └─ RtmpHashListForEachSafe(pEntry, pTmp, &hash[i], list):
        │           ├─ [651] RtmpHashListDelInit(&(pEntry->list))
        │           │   └─→ hlist_del_init(n)              [内核 API]
        │           │
        │           └─ [652] MATDBEntryFree(pMatCfg, (PUCHAR)pEntry)
        │               └─→ cmm_mat.c:67-73
        │                    └─ os_free_mem(NodeEntry)
        │                        └─→ rt_linux.c:3129-3151
        │                             └─ kfree(mem)        /* 释放节点内存 */
        │
        ├─ [657] os_free_mem(pIPv6MacTable)
        │   └─→ kfree(pIPv6MacTable)                       /* 释放表自身 */
        │
        ├─ [658] pMatCfg->MatTableSet.IPv6MacTable = NULL
        └─ return TRUE
```

**异常路径**: 无异常路径。空表/空指针都返回 TRUE。  
**注意**: 释放操作无锁保护。

---

### 链 3: `MATProto_IPv6_Tx` — IPv6 发送路径处理 (主入口)
```
入口: MATProto_IPv6_Tx(pMatCfg, pSkb, pLayerHdr, pDevMacAdr)  [563-627]
调用方: cmm_mat.c MATEngineTxHandle()  通过分发表函数指针
返回值: PUCHAR (newSkb, 可为 NULL)
局部变量: pSrcMac, pSrcIP, needUpdate, nextProtocol, offset, pEthHdr, pIPv6Hdr, newSkb

  ├─ [580] pIPv6Hdr = (RT_IPV6_HDR *)pLayerHdr
  │
  ├─ [581] pEthHdr = (HEADER_802_3 *)(GET_OS_PKT_DATAPTR(pSkb))
  │   └─→ skb->data                                        [rt_linux.h:931-932]
  │
  ├─ [582] pSrcMac = &pEthHdr->SAAddr2                     /* 源 MAC */
  │            HEADER_802_3 定义: DAAddr1[6] + SAAddr2[6] + Octet[2] [mlme.h:693-697]
  │
  ├─ [583] pSrcIP = &pIPv6Hdr->srcAddr
  │
  ├─ [584] needUpdate = needUpdateIPv6MacTB(pSrcMac, &pIPv6Hdr->srcAddr)
  │   └─→ (见链 9)
  │
  ├─ [586-587] if needUpdate:
  │   └─→ IPv6MacTableUpdate(pMatCfg, pSrcMac, &pIPv6Hdr->srcAddr)
  │        └─→ (见链 4)
  │        ※ 返回值未检查 — 更新失败静默忽略
  │
  ├─ [590] nextProtocol = pIPv6Hdr->nextHdr                /* IPv6 Next Header */
  ├─ [591] offset = IPV6_HDR_LEN (40)                      /* 跳过 IPv6 基本头 */
  │
  ├─ [592-595] addr_offset = (pLayerHdr+offset) - pkt_addr
  │   └─ if (addr_offset >= pkt_len || addr_offset <= 0):
  │       └─ return NULL  (无日志, 静默丢包)
  │
  ├─ [597-609] while (nextProtocol 不是 ICMPv6/UDP/TCP/NONE):
  │   └─ [601] IPv6ExtHdrHandle(pExtHdr, &nextProtocol, &offset)
  │       └─→ ipv6.h:134-188 (见链 3a)
  │       └─ 若返回 FALSE → MTWF_DBG("IPv6ExtHdrHandle failed!") + break
  │
  │   └─ [606-608] addr_offset 再次边界检查:
  │       └─ if OOB → return NULL
  │
  ├─ [611-624] switch(nextProtocol):
  │   ├─ case IPV6_NEXT_HEADER_ICMPV6 (0x3a):
  │   │   └─ [613] newSkb = ICMPv6_Handle_Tx(...)
  │   │       └─→ (见链 5)
  │   │
  │   ├─ case IPV6_NEXT_HEADER_UDP (0x11):
  │   │   └─ [617] /* DHCPv6_Handle_Tx — 已注释, 未实现 */
  │   │
  │   ├─ case IPV6_NEXT_HEADER_TCP (0x06):          /* 留空 */
  │   ├─ case IPV6_NEXT_HEADER_NONE (0x3b):          /* 留空 */
  │   └─ default:                                    /* 留空 */
  │
  └─ [626] return (PUCHAR)newSkb
```

#### 链 3a: `IPv6ExtHdrHandle` — IPv6 扩展头解析 (ipv6.h:134-188)
```
入口: IPv6ExtHdrHandle(pExtHdr, &pProto, &pOffset)
返回值: BOOLEAN (TRUE=处理成功, FALSE=不支持/错误)

  ├─ switch(*pProto):
  │   ├─ IPV6_NEXT_HEADER_HOP_BY_HOP (0):
  │   │   nextProto = pExtHdr->nextProto
  │   │   extLen = (pExtHdr->extHdrLen + 1) * 8
  │   │
  │   ├─ IPV6_NEXT_HEADER_DESTINATION (60):
  │   │   nextProto = pExtHdr->nextProto
  │   │   extLen = (pExtHdr->extHdrLen + 1) * 8
  │   │
  │   ├─ IPV6_NEXT_HEADER_ROUTING (43):
  │   │   nextProto = pExtHdr->nextProto
  │   │   extLen = (pExtHdr->extHdrLen + 1) * 8
  │   │
  │   ├─ IPV6_NEXT_HEADER_FRAGMENT (44):
  │   │   nextProto = pExtHdr->nextProto
  │   │   extLen = 8 (固定长度)
  │   │
  │   ├─ IPV6_NEXT_HEADER_AUTHENTICATION (51):
  │   │   status = FALSE; nextProto = 0xFF  /* 不支持加密头 */
  │   │
  │   └─ default:
  │       status = FALSE; nextProto = 0xFF  /* 未知扩展头 */
  │
  └─ *pProto = nextProto; *pOffset += extLen
```

**注意**: Authentication Header 和 Encapsulation 扩展头被标记为不支持 (`status=FALSE`)，但循环中 break 不会导致丢包，只跳过剩余处理。

---

### 链 4: `IPv6MacTableUpdate` — IPv6→MAC 表更新/插入
```
入口: IPv6MacTableUpdate(pMatCfg, pMacAddr, pIPv6Addr)     [186-247]
调用方: MATProto_IPv6_Tx [587]
返回值: NDIS_STATUS (实际为 BOOLEAN: TRUE=成功, FALSE=失败)

  ├─ [199-200] Guard: if (!pIPv6MacTable || !pIPv6MacTable->valid)
  │   └─ return FALSE  (无日志, 静默失败)
  │
  ├─ [202] hashIdx = MAT_IPV6_ADDR_HASH_INDEX(pIPv6Addr)
  │       = (Addr[10] ^ Addr[13] ^ Addr[14] ^ Addr[15]) % 64  [mat.h:138-139]
  │
  ├─ [204-222] RtmpHashListForEachSafe(pEntry, pTmp, &hash[hashIdx], list):
  │   └─→ hlist_for_each_entry_safe(p, n, h, m)          [内核宏]
  │
  │   ├─ [205] NdisGetSystemUpTime(&now) → *now = jiffies [rt_linux.h:623-625]
  │   │
  │   ├─ [208] if NdisEqualMemory(pIPv6Addr, pEntry->ipv6Addr, 16):
  │   │   └─→ !memcmp(pIPv6Addr, pEntry->ipv6Addr, 16)  [rt_linux.h:515]
  │   │   ├─ [210] NdisMoveMemory(pEntry->macAddr, pMacAddr, 6) → memmove
  │   │   ├─ [211] NdisGetSystemUpTime(&pEntry->lastTime) → jiffies
  │   │   └─ [212] return TRUE  (找到已有条目, 更新 MAC 和时间戳)
  │   │
  │   └─ [215] if RTMP_TIME_AFTER(now, pEntry->lastTime + MAT_TB_ENTRY_AGEOUT_TIME):
  │       │    超时条件 = (now - (lastTime + 300*HZ)) > 0  [约 5 分钟]
  │       │    └─→ time_after(now, lastTime + MAT_TB_ENTRY_AGEOUT_TIME)  [Linux]
  │       │
  │       ├─ [217] RtmpHashListDelInit(&(pEntry->list)) → hlist_del_init
  │       ├─ [218] MATDBEntryFree(pMatCfg, (PUCHAR)pEntry)
  │       │   └─→ os_free_mem → kfree
  │       └─ [219-220] if pMatCfg->nodeCount > 0 → nodeCount--
  │
  ├─ [224-229] #ifdef ETH_CONVERT_SUPPORT:
  │   └─ [226] if nodeCount >= ETH_CONVERT_NODE_MAX (256):
  │       └─ return FALSE  (节点数超限, 不插入)
  │
  ├─ [231] pNewEntry = (IPv6MacMappingEntry *)MATDBEntryAlloc(pMatCfg,
  │                                              sizeof(IPv6MacMappingEntry))
  │   └─→ cmm_mat.c:75-86
  │       └─ os_alloc_mem(NULL, &pPtr, size)
  │           └─→ rt_linux.c:3051-3068
  │               └─ kmalloc(size, GFP_ATOMIC)           /* 原子分配, 不可睡眠 */
  │       └─ 若失败 → MTWF_DBG("allocate memory failed!") + return NULL
  │
  ├─ [233-242] if pNewEntry != NULL:
  │   ├─ [234] NdisMoveMemory(pNewEntry->ipv6Addr, pIPv6Addr, IPV6_ADDR_LEN) → memmove
  │   ├─ [235] NdisMoveMemory(pNewEntry->macAddr, pMacAddr, 6) → memmove
  │   ├─ [236] NdisGetSystemUpTime(&pNewEntry->lastTime) → jiffies
  │   ├─ [237] RtmpHashNodeInit(&(pNewEntry->list)) → INIT_HLIST_NODE
  │   ├─ [238] RtmpHashListAddHead(&(pNewEntry->list), &hash[hashIdx])
  │   │       → hlist_add_head(n, h)
  │   ├─ [241] pMatCfg->nodeCount++
  │   └─ [242] return TRUE
  │
  └─ [245-246] MTWF_DBG("Insertion failed!") + return FALSE
```

**异常路径**:
- 表未初始化/无效 → return FALSE (无日志)
- ETH_CONVERT 模式下 nodeCount 超限 → return FALSE (无日志)
- kmalloc 失败 → 日志 + return FALSE  
**锁**: 无锁保护 (链表操作非线程安全)  
**关键变量**: `hashIdx`, `now`, `nodeCount`

---

### 链 5: `ICMPv6_Handle_Tx` — ICMPv6 发送处理 (含 LLA 替换 + 校验和)
```
入口: ICMPv6_Handle_Tx(pMatStrcut, pSkb, pLayerHdr, pDevMacAdr, offset)  [357-560]
调用方: MATProto_IPv6_Tx [613]
返回值: PNDIS_PACKET (newSkb, 可为 NULL)
说明: 处理 RS/RA/NS/NA/Redirect 五种 ICMPv6 消息, 替换链路层地址

  ├─ [377] pIPv6Hdr = (RT_IPV6_HDR *)pLayerHdr
  ├─ [378] payloadLen = OS_NTOHS(pIPv6Hdr->payload_len)   // IPv6 payload 长度
  │
  ├─ [379-386] addr_offset = (pLayerHdr + offset + payloadLen) - pkt_addr
  │   └─ if (addr_offset > pkt_len || addr_offset <= 0):
  │       └─ MTWF_DBG("Invalid packet1, drop") + return NULL
  │
  ├─ [388] pICMPv6Hdr = (RT_ICMPV6_HDR *)(pLayerHdr + offset)
  ├─ [390-391] ICMPOffset = min(offset, IPV6_HDR_LEN)
  ├─ [392] ICMPMsgLen = payloadLen + IPV6_HDR_LEN - ICMPOffset
  ├─ [393] leftLen = ICMPMsgLen
  ├─ [394-398] if (leftLen < 0 || leftLen >= U16_MAX):
  │   └─ MTWF_DBG("Invalid left len") + return NULL
  │
  ├─ [400-535] switch(pICMPv6Hdr->type):
  │   │
  │   ├─ case ICMPV6_MSG_TYPE_ROUTER_SOLICITATION (133/0x85):
  │   │   [401-424] offset += 8  (固定部分长度)
  │   │   leftLen -= 8
  │   │   if 源地址非未指定 && ICMPMsgLen > 8:
  │   │       遍历选项, 查找 TYPE_SRC_LL_ADDR(1) → 修改
  │   │
  │   ├─ case ICMPV6_MSG_TYPE_ROUTER_ADVERTISEMENT (134/0x86):
  │   │   [427-449] offset += 16
  │   │   leftLen -= 16
  │   │   查找 TYPE_SRC_LL_ADDR → 修改
  │   │
  │   ├─ case ICMPV6_MSG_TYPE_NEIGHBOR_SOLICITATION (135/0x87):
  │   │   [453-476] offset += 24
  │   │   leftLen -= 24
  │   │   查找 TYPE_SRC_LL_ADDR → 修改
  │   │
  │   ├─ case ICMPV6_MSG_TYPE_NEIGHBOR_ADVERTISEMENT (136/0x88):
  │   │   [479-503] offset += 24
  │   │   leftLen -= 24
  │   │   查找 TYPE_TGT_LL_ADDR(2) → 修改
  │   │
  │   ├─ case ICMPV6_MSG_TYPE_REDIRECT (137/0x89):
  │   │   [505-530] offset += 40
  │   │   leftLen -= 40
  │   │   查找 TYPE_TGT_LL_ADDR → 修改
  │   │
  │   └─ default:
  │       [533-534] MTWF_DBG("Un-supported ICMPv6 msg type") + break
  │
  │   选项遍历共性模式:
  │     while (leftLen > sizeof(RT_ICMPV6_OPTION_HDR)) {
  │         pOptHdr = (RT_ICMPV6_OPTION_HDR *)(pLayerHdr + offset);
  │         if (pOptHdr->len == 0) break;              /* 无效选项, 跳过 */
  │         if (pOptHdr->type == TYPE_SRC_LL_ADDR(1) / TYPE_TGT_LL_ADDR(2)) {
  │             needModify = TRUE;
  │             offset += 2;                            /* 跳过 type+len 到达 MAC */
  │             break;
  │         } else {
  │             offset += (pOptHdr->len * 8);           /* 选项长度单位 8 字节 */
  │             leftLen -= (pOptHdr->len * 8);
  │         }
  │     }
  │
  ├─ [537-557] if needModify:                           /* 需要修改 LLA */
  │   │
  │   ├─ [539-548] if OS_PKT_CLONED(pSkb):
  │   │   └─→ skb_cloned(skb) 返回 true               [rt_linux.h:973]
  │   │   └─ OS_PKT_COPY → skb_copy(skb, GFP_ATOMIC)  [rt_linux.h:974-979]
  │   │      └─ 若 newSkb != NULL:
  │   │           ├─ [543] if IS_VLAN_PACKET(data):
  │   │           │     判断: ((data[12]<<8)|data[13]) == 0x8100  [mat.h:121]
  │   │           │     pIPv6Hdr = data + MAT_VLAN_ETH_HDR_LEN (18)
  │   │           └─ [546] else:
  │   │                 pIPv6Hdr = data + MAT_ETHER_HDR_LEN (14)
  │   │
  │   ├─ [550] pICMPv6Hdr = (RT_ICMPV6_HDR *)((PUCHAR)pIPv6Hdr + ICMPOffset)
  │   ├─ [551] pSrcMac = (PUCHAR)((PUCHAR)pIPv6Hdr + offset)
  │   ├─ [552] NdisMoveMemory(pSrcMac, pDevMacAdr, MAC_ADDR_LEN)  /* 替换 LLA */
  │   ├─ [554] pICMPv6Hdr->chksum = 0                            /* 重置校验和 */
  │   └─ [555-556] icmpv6_csum(&pIPv6Hdr->srcAddr,
  │                   &pIPv6Hdr->dstAddr, ICMPMsgLen,
  │                   IPV6_NEXT_HEADER_ICMPV6, (PUCHAR)pICMPv6Hdr)
  │            └─→ (见链 6)
  │
  └─ [559] return newSkb
```

**异常路径**:
- addr_offset OOB → DBG + return NULL (链 5)
- leftLen 无效 → DBG + return NULL (链 5)
- 未知 ICMPv6 类型 → DBG + break, needModify 保持 FALSE  
**关键变量**: `needModify`, `ICMPMsgLen`, `ICMPOffset`, `leftLen`  
**skb 克隆**: 仅当 `skb_cloned()` 返回 true 时才拷贝, 否则原地修改  
**VLAN 处理**: 自动检测 VLAN 标签并调整偏移

---

### 链 6: `icmpv6_csum` — ICMPv6 校验和计算 (含伪首部)
```
入口: icmpv6_csum(saddr, daddr, len, proto, pICMPMsg)      [290-339]
调用方: ICMPv6_Handle_Tx [555-556]
返回值: unsigned short int (16 位校验和)

  ├─ [304-305] if (len % 4 != 0):
  │   └─ return 0  (长度非 4 字节对齐, 返回无效校验和, 无日志)
  │
  ├─ [307-311] for i=0..3:
  │   csum += saddr->ipv6_addr32[i]; carry = (csum < saddr...); csum += carry;
  │   /* 累加源地址 128 位, 带进位传播 */
  │
  ├─ [313-317] for i=0..3:
  │   csum += daddr->ipv6_addr32[i]; carry = (csum < daddr...); csum += carry;
  │   /* 累加目的地址 128 位 */
  │
  ├─ [319-322] ulen = OS_HTONL(len); csum += ulen; carry = (csum < ulen); csum += carry;
  │   /* 伪首部: payload 长度 (32 位网络序) */
  │
  ├─ [323-326] uproto = OS_HTONL(proto); csum += uproto; carry = (csum < uproto); csum += carry;
  │   /* 伪首部: 下一头部协议号 (32 位网络序) */
  │
  ├─ [328-332] for i=0; i<len; i+=4:
  │   csum += get_unaligned32(((UINT32 *)&pICMPMsg[i]));
  │   └─→ get_unaligned(x)        [none_type.h:285]
  │        /* 非对齐 32 位读取, 逐 4 字节累加 ICMPv6 报文体 */
  │   carry = (csum < value); csum += carry;
  │
  ├─ [334-335] while (csum >> 16):
  │   csum = (csum & 0xffff) + (csum >> 16);
  │   /* 16 位累加折叠 */
  │
  ├─ [337] chksum = ~csum
  └─ return chksum
```

**算法**: 标准 RFC 2460 IPv6 伪首部校验和 (携带式累加, 非对齐访问)  
**异常路径**: len 非 4 对齐 → return 0 (校验和无效, 可能导致对端丢弃)

---

### 链 7: `MATProto_IPv6_Rx` — IPv6 接收路径处理
```
入口: MATProto_IPv6_Rx(pMatCfg, pSkb, pLayerHdr, pDevMacAdr)  [343-355]
调用方: cmm_mat.c MATEngineRxHandle()  通过分发表函数指针
返回值: PUCHAR (目的 MAC 地址或广播地址)

  ├─ [352] pDstIPv6Addr = &((RT_IPV6_HDR *)pLayerHdr)->dstAddr
  ├─ [353] pMacAddr = IPv6MacTableLookUp(pMatCfg, pDstIPv6Addr)
  │   └─→ (见链 8)
  └─ [354] return pMacAddr
```

**设计极简**: 仅做查表转发, 不做任何修改或克隆。

---

### 链 8: `IPv6MacTableLookUp` — IPv6→MAC 查表
```
入口: IPv6MacTableLookUp(pMatCfg, pIPv6Addr)                [250-288]
调用方: MATProto_IPv6_Rx [353]
返回值: PUCHAR (MAC 地址指针, 或 NULL, 或 &BROADCAST_ADDR[0])

  ├─ [262-263] Guard: if (!pIPv6MacTable || !pIPv6MacTable->valid):
  │   └─ return NULL (无日志, 静默失败)
  │
  ├─ [266-269] if IS_MULTICAST_IPV6_ADDR(*pIPv6Addr):
  │   │  条件: (addr.ipv6_addr[0] & 0xff) == 0xff       [mat.h:146-147]
  │   │
  │   ├─ [267] pGroupMacAddr = &pIPv6MacTable->curMcastAddr
  │   ├─ [268] ConvertMulticastIP2MAC(pIPv6Addr, &pGroupMacAddr, ETH_P_IPV6)
  │   │   └─→ rtmp.h:8467-8498 (静态内联):
  │   │        *ppMacAddr[0] = 0x33
  │   │        *ppMacAddr[1] = 0x33
  │   │        *ppMacAddr[2] = pIpAddr[12]
  │   │        *ppMacAddr[3] = pIpAddr[13]
  │   │        *ppMacAddr[4] = pIpAddr[14]
  │   │        *ppMacAddr[5] = pIpAddr[15]
  │   │        /* 结果: 33:33:xx:xx:xx:xx 格式组播 MAC */
  │   └─ [269] return pIPv6MacTable->curMcastAddr
  │
  ├─ [273] hashIdx = MAT_IPV6_ADDR_HASH_INDEX(pIPv6Addr)
  │       = (Addr[10] ^ Addr[13] ^ Addr[14] ^ Addr[15]) % 64
  │
  ├─ [275-281] RtmpHashListForEachSafe(pEntry, pTmp, &hash[hashIdx], list):
  │   └─ [276] if NdisEqualMemory(pEntry->ipv6Addr, pIPv6Addr, 16):
  │       ├─ [278] NdisGetSystemUpTime(&pEntry->lastTime)   /* 更新时间戳防止老化 */
  │       └─ [279] return pEntry->macAddr
  │
  └─ [287] return &BROADCAST_ADDR[0]  /* 未找到, 广播处理 */
       BROADCAST_ADDR 定义: rtmp.h:601 extern UCHAR BROADCAST_ADDR[MAC_ADDR_LEN];
```

**异常路径**:
- 表无效 → return NULL (无日志)
- 未命中 → return 广播地址 (不记录日志)  
**锁**: 无(注: 有一行注释掉的 `spin_lock_irqsave` 在 274 行)  
**关键变量**: `hashIdx`, `curMcastAddr` (组播 MAC 缓存, 每次组播查表都覆盖写)

---

### 链 9: `needUpdateIPv6MacTB` — 判断是否需要更新 IPv6-MAC 表
```
入口: needUpdateIPv6MacTB(pMac, pIPv6Addr)                   [68-92]
调用方: MATProto_IPv6_Tx [584]
返回值: BOOLEAN (TRUE=需要更新, FALSE=不需要)

  ├─ [72] ASSERT(pIPv6Addr)
  │      (仅 debug 模式下生效, release 下为空宏)
  │
  ├─ [73-74] if pIPv6Addr == NULL → return FALSE
  │
  ├─ [76-77] if isMcastEtherAddr(pMac) || isZeroEtherAddr(pMac):
  │   └─ isMcastEtherAddr: addr[0] & 0x1                 [mat.h:113]
  │   └─ isZeroEtherAddr: !(addr[0]|addr[1]|...|addr[5]) [mat.h:115]
  │   └─ return FALSE                                     /* 组播/零 MAC 不更新 */
  │
  ├─ [80-81] if IS_MULTICAST_IPV6_ADDR(*pIPv6Addr):
  │   └─ (addr.ipv6_addr[0] & 0xff) == 0xff              [mat.h:146-147]
  │   └─ return FALSE                                     /* 组播 IPv6 地址 */
  │
  ├─ [84-85] if IS_UNSPECIFIED_IPV6_ADDR(*pIPv6Addr):
  │   └─ !(ipv6_addr32[0] | [1] | [2] | [3])             [mat.h:141-142]
  │   └─ return FALSE                                     /* :: 地址 */
  │
  ├─ [88-89] if IS_LOOPBACK_IPV6_ADDR(*pIPv6Addr):
  │   └─ !memcmp(addr, IPV6_LOOPBACKADDR, 16)           [mat.h:144-145]
  │   └─ return FALSE                                     /* ::1 地址 */
  │
  └─ [91] return TRUE
```

**过滤条件**: 单播 IPv6 + 单播以太网 MAC → 才需要更新表

---

### 链 10: `dumpIPv6MacTb` — 调试打印 IPv6-MAC 表
```
入口: dumpIPv6MacTb(pMatCfg, index)                        [135-182]
调用方: 无 (仅调试, 被注释掉的调用在 240 行)
返回值: NDIS_STATUS (TRUE/FALSE)

  ├─ [144-147] Guard: if (!pIPv6MacTable || !pIPv6MacTable->valid):
  │   └─ MTWF_DBG(ERROR) + return FALSE
  │
  ├─ [149-155] if index < 0 → 遍历全部 64 桶
  │            else → 只遍历指定桶
  │
  ├─ [160-178] for (; startIdx < endIdx; startIdx++):
  │   └─ RtmpHashListForEachSafe:
  │       └─ MTWF_PRINT("IPv6Mac[%d]: IPv6=xxxx:xxxx:... Mac=xx:xx:xx:xx:xx:xx")
  │
  └─ [181] return TRUE
```

**输出流向**: `MTWF_PRINT` → Linux `printk` 级别输出

---

### 链 11: `getIPv6MacTbInfo` — 获取 IPv6-MAC 表信息 (ioctl/proc 接口)
```
入口: getIPv6MacTbInfo(pMatCfg, pOutBuf, BufLen)           [713-781]
调用方: 外部 ioctl 处理路径 (通过 cmm_info.c/proc 接口)
返回值: VOID

  ├─ [726-729] Guard: if (!pIPv6MacTable || !pIPv6MacTable->valid):
  │   └─ MTWF_DBG(INFO) + return
  │
  ├─ [735-745] snprintf 表头 ("\n", "IP", "MAC"), 每次检查 os_snprintf_error
  │   └─ os_snprintf_error: if (res < 0 || (unsigned)res >= size) → TRUE
  │
  ├─ [747-779] for startIdx=0..63:
  │   └─ RtmpHashListForEachSafe:
  │       ├─ [753] RtmpOsCmdDisplayLenCheck(strlen, 30)
  │       │   └─ rt_os_util.c:168-176
  │       │       └─ if LenSrc > IW_PRIV_SIZE_MASK(0x07FF) - Offset → FALSE
  │       │
  │       ├─ [757-768] snprintf IPv6 字符串 (%04x:%04x:... 格式)
  │       │
  │       └─ [771-778] snprintf MAC 字符串 (%02x:%02x:... 格式)
  │
  └─ return
```

**注意**: 每次 snprintf 后都检查 `os_snprintf_error`, 出错即 return 放弃剩余输出

---

## 三、条件编译表

| 守卫 | 行号 | 影响 |
|------|------|------|
| `#ifdef MAT_SUPPORT` | 29, 783 | 全文件编译守卫 |
| `#ifdef ETH_CONVERT_SUPPORT` | 224-229 | `nodeCount >= ETH_CONVERT_NODE_MAX(256)` 检查 |

**ETH_CONVERT_SUPPORT 生效条件**:
- AP 模式: `config_ap.mk:229` — 总是定义 (`WFLAGS += -DETH_CONVERT_SUPPORT`)
- STA 模式: `config_sta.mk:89` — 仅当 `CONFIG_ETH_CONVERT_SUPPORT=y`

**注释/死代码**:
- `asm/checksum.h` 和 `net/ip6_checksum.h` 被注释 (34-35 行)
- `dumpIPv6MacTb()` 调用被注释 (240 行)
- `DHCPv6_Handle_Tx()` 被注释 (617 行)
- `spin_lock_irqsave` 被注释 (274 行)

---

## 四、函数指针表

| 全局实例 | 类型 | 定义文件:行 | ops 成员 |
|----------|------|------------|----------|
| `MATProtoIPv6Handle` | `struct _MATProtoOps` | `cmm_mat_ipv6.c:61` | `.init=MATProto_IPv6_Init` |
| | | | `.tx=MATProto_IPv6_Tx` |
| | | | `.rx=MATProto_IPv6_Rx` |
| | | | `.exit=MATProto_IPv6_Exit` |

**MATProtoOps 类型声明** (mat.h:177-182):
```c
typedef struct _MATProtoOps {
    NDIS_STATUS(*init)(MAT_STRUCT * pMatCfg);
    PUCHAR      (*tx)(MAT_STRUCT * pMatCfg, PNDIS_PACKET pSkb, PUCHAR pLayerHdr, PUCHAR pMacAddr);
    PUCHAR      (*rx)(MAT_STRUCT * pMatCfg, PNDIS_PACKET pSkb, PUCHAR pLayerHdr, PUCHAR pMacAddr);
    NDIS_STATUS(*exit)(MAT_STRUCT * pMatCfg);
} MATProtoOps, *PMATProtoOps;
```

**MATProtoIPv6Handle 被引用位置**:
- `cmm_mat.c:42` — `extern MATProtoOps MATProtoIPv6Handle;`
- `cmm_mat.c:60` — `{ETH_P_IPV6, &MATProtoIPv6Handle}` 注册到分发表

---

## 五、跨文件依赖表

| 符号 | 定义位置 | 实现位置 | 本文件使用 |
|------|----------|----------|----------|
| `MAT_STRUCT` | `include/mat.h:165` | — | 所有函数参数 |
| `_MATProtoOps` | `include/mat.h:177` | — | 61 行实例化 |
| `MATProtoTable` | `include/mat.h:185` | `cmm_mat.c:55` | 注册点 |
| `MATDBEntryAlloc` | `include/mat.h:193` | `cmm_mat.c:75-86` | 231 行 |
| `MATDBEntryFree` | `include/mat.h:197` | `cmm_mat.c:67-73` | 218, 652 行 |
| `RT_IPV6_HDR` | `include/ipv6.h:90-99` | — | 多处 |
| `RT_ICMPV6_HDR` | `include/ipv6.h:110-115` | — | 388, 550 行 |
| `RT_ICMPV6_OPTION_HDR` | `include/ipv6.h:118-122` | — | 407, 433, 459 等 |
| `IPv6ExtHdrHandle` | `include/ipv6.h:134-188` | inline | 601 行 |
| `ConvertMulticastIP2MAC` | `include/rtmp.h:8467-8498` | inline | 268 行 |
| `BROADCAST_ADDR` | `include/rtmp.h:601` | extern | 287 行 |
| `HEADER_802_3` | `include/mlme.h:693-697` | — | 581 行 |
| `IPV6_LOOPBACKADDR` | `cmm_mat_ipv6.c:37` | — | 本文件定义, mat.h 引用 |
| `os_alloc_mem` | `include/common/mt_os_util.h:22` | `os/linux/rt_linux.c:3051` | 通过 MATDBEntryAlloc |
| `os_alloc_mem_suspend` | — | `os/linux/rt_linux.c:388` | 671 行 |
| `os_free_mem` | — | `os/linux/rt_linux.c:3129` | 657, 通过 MATDBEntryFree |
| `RtmpOsCmdDisplayLenCheck` | `include/rt_os_util.h:577` | `common/rt_os_util.c:168` | 753 行 |

---

## 六、未检查的返回值

| 位置 | 函数调用 | 返回值是否检查 | 风险等级 |
|------|----------|---------------|----------|
| `587` | `IPv6MacTableUpdate()` | [错误] **未检查** | **中** — 更新失败时静默, 后续查找可能 miss, 报文发往广播 |
| `353` | `IPv6MacTableLookUp()` | [正确] 直接返回调用方 | — |
| `601` | `IPv6ExtHdrHandle()` | [正确] 检查 `== FALSE` | — |
| `613` | `ICMPv6_Handle_Tx()` | [正确] `newSkb` 接收返回值 | — |
| `697` | `IPv6MacTable_RemoveAll()` | [正确] 返回给 caller | — |
| `707` | `IPv6MacTable_init()` | [正确] 返回给 caller | — |

---

## 七、静默错误/无日志返回路径

| 位置 | 条件 | 行为 | 影响 |
|------|------|------|------|
| `73` | `pIPv6Addr == NULL` | return FALSE | 内联 helper, 调用方已前置检查 |
| `199-200` | 表 NULL/!valid | return FALSE | 无日志, AT 路径可能丢更新 |
| `262-263` | 表 NULL/!valid | return NULL | 无日志, Rx 会返回 NULL MAC |
| `304-305` | len 非 4 对齐 | return 0 (校验和=0) | 对端可能丢弃 |
| `593-595` | offset OOB | return NULL | Tx 路径静默丢包 |
| `606-608` | offset OOB | return NULL | Tx 路径静默丢包 |
| `638-639` | table NULL | return TRUE | Exit 静默成功 |
| `226-227` | nodeCount >= 256 (条件编译) | return FALSE | 无日志 |

---

## 八、锁与并发安全

本文件所有哈希表操作**均无锁保护**。第 274 行有一行被注释的 `spin_lock_irqsave` 调用。这意味着:

- **IPv6MacTableUpdate**: 遍历/删除/插入链表 — 多个 TX 线程同时操作可能导致链表损坏
- **IPv6MacTableLookUp**: 遍历链表同时可能有其他线程在更新/删除 — 读-改-写竞争
- **IPv6MacTable_RemoveAll**: 释放所有节点, 与并发查找/更新冲突

**影响**: MAT 模块的调用者 (`MATEngineTxHandle`, `MATEngineRxHandle`) 之间可能存在竞争。对于单 STA 客户端场景通常不会出现并发, 但在多队列/多核环境下需要外部同步。

---

## 九、内存管理

| 操作 | 分配函数 | GFP 标志 | 释放函数 |
|------|----------|----------|----------|
| 表分配 | `os_alloc_mem_suspend` → `kmalloc(GFP_KERNEL)` | 可睡眠 | `os_free_mem` → `kfree` |
| 条目分配 | `os_alloc_mem` → `kmalloc(GFP_ATOMIC)` | 原子 | `os_free_mem` → `kfree` |
| skb 克隆 | `skb_copy(GFP_ATOMIC)` | 原子 | 由调用方释放 |

**潜在内存泄漏**: 无。每个分配路径都有对应的释放路径。
**溢出风险**: `nodeCount` 在 ETH_CONVERT_SUPPORT 下有上限 256, 否则可无限增长(受可用内存限制)。

---

## 十、边界汇总

| 条目 | 数量 |
|------|------|
| 文件总行数 | 784 |
| 函数总数 | 11 (9 个 static, 2 个非 static: `dumpIPv6MacTb`, `MATProtoIPv6Handle`) |
| 完整调用链 | 11 条 |
| 直接涉及文件 | `cmm_mat_ipv6.c` + `mat.h` + `ipv6.h` + `rtmp.h` + `mlme.h` |
| 间接涉及文件 | `cmm_mat.c` + `rt_linux.c` + `rt_os_util.c` + 内核头文件 (≥10 个) |
| 条件编译守卫 | 2 个 (MAT_SUPPORT, ETH_CONVERT_SUPPORT) |
| 函数指针实例 | 1 个 (`MATProtoIPv6Handle`), 4 个 ops |
| 哈希桶数 | 64 |
| 节点上限 | 256 (ETH_CONVERT_SUPPORT) 或无上限 |
| 超时时间 | 5 分钟 |
| 未检查返回值 | 1 处 (`IPv6MacTableUpdate` at line 587) |
| 静默错误路径 | 8 条 (见第七章) |
| 注释掉的代码 | 4 处 (校验和 include, dump 调用, DHCPv6 handler, spinlock) |
| 不受支持扩展头 | 2 种 (Authentication, Encapsulation) |
| 未实现协议 | 1 种 (DHCPv6 — 占位被注释) |
