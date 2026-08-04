# 全链追溯报告：`cmm_mat_iparp.c`

## 基本信息

| 项目 | 值 |
|------|-----|
| **目标文件** | `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_mat_iparp.c` |
| **总行数** | 761 |
| **条件编译守卫** | `#ifdef MAT_SUPPORT` (L29) — 对应 `.config` 或 Kconfig `CONFIG_MAT_SUPPORT` |
| **NDIS 架构** | Ralink NDIS (2002年起源)，OS 抽象层分 `rt_linux.h` / `rt_none.h` / `rt_drv.h` 三套 |
| **边界标记** | 本文件无 `EXPORT_SYMBOL`，通过全局 `struct _MATProtoOps` 变量注册 |
| **有源码** | `kmalloc` (内核 API)、`skb_cloned`/`skb_copy` (内核 API)、`hlist_*` (内核链表)、`time_after` (内核时间) |

---

## 调用链汇总（10 条）

---

### 链 1：MAT 引擎注册入口 (跨文件)

**调用者文件**：`common/cmm_mat.c`

```
MATEngineInit() [cmm_mat.c:357]
  → for i in 0..MAX_MAT_SUPPORT_PROTO_NUM-1:
    → MATProtoTb[i].pHandle->init(&ph_dev->mat_cfg)
        → MATProto_IP_Init    [本文件 L668]    (ETH_P_IP)
        → MATProto_ARP_Init   [本文件 L426]    (ETH_P_ARP)
        → MATProtoPPPoEDisHandle.init          (ETH_P_PPP_DISC)
        → MATProtoPPPoESesHandle.init          (ETH_P_PPP_SES)
        → MATProtoIPv6Handle.init              (ETH_P_IPV6)
  → OS_NdisAllocateSpinLock(&ph_dev->mat_cfg.MATDBLock) [L388]
  → ph_dev->mat_cfg.status = MAT_ENGINE_STAT_INITED    [L393]
```

**注册表**（`cmm_mat.c:55-61`，静态数组，无动态注册机制）：
```c
static MATProtoTable MATProtoTb[] = {
    {ETH_P_IP,         &MATProtoIPHandle},     // → 本文件 L63
    {ETH_P_ARP,        &MATProtoARPHandle},    // → 本文件 L70
    {ETH_P_PPP_DISC,   &MATProtoPPPoEDisHandle},
    {ETH_P_PPP_SES,    &MATProtoPPPoESesHandle},
    {ETH_P_IPV6,       &MATProtoIPv6Handle},
};
```

**Engine Tx 分发入口**：`MATEngineTxHandle()` [cmm_mat.c:136]
- 根据 `entry_type`（ENTRY_AP / ENTRY_REPEATER）选择 `pMacAddr`
- `DOT11_EHT_BE` 条件（L195-201）：ARP/IPv6 走 MLD 地址
- 调用 `pHandle->tx()` → 本文件 `MATProto_IP_Tx` / `MATProto_ARP_Tx`

**Engine Rx 分发入口**：`MATEngineRxHandle()` [cmm_mat.c:236]
- 组播/广播直接返回 NULL（L256）
- 调用 `pHandle->rx()` → 本文件 `MATProto_IP_Rx` / `MATProto_ARP_Rx`
- 返回值非 NULL 则 `NdisMoveMemory(pPktHdr, pMacAddr, MAC_ADDR_LEN)` 替换目标 MAC（L284）

**确认所需 MAT 转换的条件**：`MATPktRxNeedConvert()` [cmm_mat.c:290]
- APCLI 有效且 net_dev 匹配 → TRUE
- STA 模式且 `ETH_CONVERT_MODE_DONGLE` → TRUE

**Engine Exit**：`MATEngineExit()` [cmm_mat.c:333] 遍历所有协议调用 `.exit()`

---

### 链 2：MATProto_IP_Init → IPMacTable_init

```
MATProto_IP_Init [L668-674]
  → IPMacTable_init [L292-317]
      ├─ pMatCfg->MatTableSet.IPMacTable == NULL ?
      │    ├─ YES: os_alloc_mem_suspend(NULL, &IPMacTable, sizeof(IPMacMappingTable))
      │    │       → [rt_linux.c:388] kmalloc(size, GFP_KERNEL)
      │    │       → 失败则 MTWF_DBG(ERROR) + return FALSE (L311-312)
      │    ├─ YES: NdisZeroMemory(pIPMacTable, sizeof(IPMacMappingTable))
      │    │       → memset(0) [rt_linux.h:512]
      │    └─ YES: for i=0..63: RtmpHashHeadInit(&pIPMacTable->hash[i])
      │            → INIT_HLIST_HEAD [rt_linux_cmm.h:225]
      ├─ NO (已分配): 复用
      └─ return TRUE
```

**变量**：`pIPMacTable` (IPMacMappingTable*) — 来自 `pMatCfg->MatTableSet.IPMacTable`
**锁**：无。MATDBLock 在 MATEngineInit 中初始化 (L388) 但本函数未加锁
**内存**：`sizeof(IPMacMappingTable)` = 64 个 `hlist_head` + `BOOLEAN` + 6字节 MAC + padding

---

### 链 3：MATProto_IP_Tx (入口 → 出口)

```
MATProto_IP_Tx [L529-665]
  ├─ pPktHdr = GET_OS_PKT_DATAPTR(pSkb) → skb->data [rt_linux.h:931]
  ├─ pSrcMac = pPktHdr + 6
  ├─ pSrcIP  = pLayerHdr + 12
  ├─ needUpdate = NEED_UPDATE_IPMAC_TB(pSrcMac, get_unaligned32(pSrcIP))
  │    → IS_UCAST_MAC(pSrcMac) [mat.h:118]
  │       = !(isMcastEtherAddr(addr) || isZeroEtherAddr(addr))
  │         isMcastEtherAddr: addr[0] & 0x1
  │         isZeroEtherAddr: !(addr[0]|addr[1]|...|addr[5])
  │    → IS_GOOD_IP(IP) [mat.h:130] = (IP != 0)
  ├─ if needUpdate → IPMacTableUpdate(pMatCfg, pSrcMac, srcIP)  [L549-550]
  │                  [进入链 4b]
  ├─ if protocol == 0x11 (UDP) [L553]:
  │   ├─ udpHdr = pLayerHdr + 20
  │   ├─ srcPort=67 && dstPort=68 → DHCP 处理 [L561-653]:
  │   │   ├─ if OS_PKT_CLONED(pSkb):
  │   │   │    → skb_cloned(skb) [rt_linux.h:973]
  │   │   │    → OS_PKT_COPY → skb_copy(skb, GFP_ATOMIC) [rt_linux.h:974]
  │   │   │    → 复制后重新定位 pPktHdr / pLayerHdr / udpHdr (VLAN 分支 L571-579)
  │   │   ├─ bootpFlag = ntohs(bootpHdr[10])
  │   │   ├─ DHCP_UC_SUPPORT + MAC_REPEATER_SUPPORT 条件 [L587-598]:
  │   │   │   → RTMPLookupRepeaterCliEntry(pMatCfg->pPriv, FALSE, pDevMacAdr, TRUE)
  │   │   │      [ap_repeater.h:101]
  │   │   │   → 找到则 use_dhcpbroadcast = FALSE
  │   │   ├─ if (bootpFlag != 0x8000) [L604]:
  │   │   │   → NdisEqualMemory(dhcpHdr, DHCP_MAGIC, 4) [L610]
  │   │   │      → !memcmp [rt_linux.h:515]
  │   │   │   → 匹配则: NdisMoveMemory 改写 bootpFlag=0x8000 → bHdrChanged=TRUE [L612-614]
  │   │   └─ MAC_REPEATER_SUPPORT 块 [L618-652]:
  │   │       → RTMPLookupRepeaterCliEntry 再次查找
  │   │       → NdisMoveMemory(bootpHdr+28, pDevMacAdr, 6) (CHADDR 字段)
  │   │       → DHCP 选项 61 (Client Identifier) 替换 [L636-642]
  │   │       → bHdrChanged = TRUE [L649]
  │   ├─ if bHdrChanged [L656]:
  │   │   ├─ NdisZeroMemory(udpHdr+6, 2) → UDP checksum 置零 [L657]
  │   │   └─ DHCP_UC_SUPPORT: *(udpHdr+6) = RTMP_UDP_Checksum(skb) [L659]
  │                → [rtmp.h:12797] 函数声明，具体实现在其他 .c 文件
  └─ return (PUCHAR)newSkb
      → NULL: 未发生 skb 复制，原包直接发
      → non-NULL: 原始 skb 已克隆，应释放原包，用 newSkb
```

**返回值处理**：
- 返回 `(PUCHAR)newSkb` — 注意这个 cast: `PNDIS_PACKET` 转为 `PUCHAR`，调用方 `MATEngineTxHandle` 直接返回它作为 `PUCHAR`（实际是 skb 指针）。这不是 MAC 地址，而是一个 skb 指针，调用方目前直接 `return retSkb` — 调用者用这个值替换数据包？需要看调用方怎么使用。

实际上 `MATEngineTxHandle()` 中返回的是 `retSkb`（PUCHAR），而该函数的返回值类型也是 `PUCHAR`。调用者进一步处理时将其作为 `PNDIS_PACKET` 使用。

**注意**：`IPMacTableUpdate` 的返回值（L550）**未检查**。更新失败（nodeCount 超限或内存不足）不影响 DHCP 处理。

---

### 链 3b：IPMacTableUpdate (被 Tx 调用)

```
IPMacTableUpdate [L142-208]
  ├─ pIPMacTable = (IPMacMappingTable*)pMatCfg->MatTableSet.IPMacTable
  ├─ if !pIPMacTable → return FALSE [L155-156]
  ├─ if !pIPMacTable->valid → return FALSE [L158-159]
  ├─ hashIdx = MAT_IP_ADDR_HASH_INDEX(ipAddr) [L161]
  │    → ((ip>>24)^(ip>>16)^(ip>>8)^ip) % 64 [mat.h:127-128]
  ├─ RtmpHashListForEachSafe(pEntry, pTmp, &hash[hashIdx], list) [L162]:
  │   ├─ NdisGetSystemUpTime(&now) → RtmpOsGetSystemUpTime [L163]
  │   ├─ if ipAddr == pEntry->ipAddr (匹配) [L166]:
  │   │   ├─ NdisMoveMemory(pEntry->macAddr, pMacAddr, 6) → 更新 MAC [L171]
  │   │   ├─ pEntry->lastTime = now [L172]
  │   │   └─ return TRUE [L173]
  │   └─ if RTMP_TIME_AFTER(now, pEntry->lastTime + 5*60*HZ) [L177]:
  │       → time_after() [rt_linux.h:618]
  │       → RtmpHashListDelInit → hlist_del_init [L178]
  │       → MATDBEntryFree → os_free_mem(pEntry) [L179]
  │       → if pMatCfg->nodeCount > 0 → nodeCount-- [L180-181]
  ├─ if ETH_CONVERT_SUPPORT && nodeCount >= ETH_CONVERT_NODE_MAX (256)
  │   → return FALSE [L187-188]
  ├─ pNewEntry = MATDBEntryAlloc(pMatCfg, sizeof(IPMacMappingEntry)) [L192]
  │    → [cmm_mat.c:75] os_alloc_mem(NULL, &pPtr, size) → kmalloc
  ├─ if pNewEntry != NULL [L194]:
  │   ├─ pNewEntry->ipAddr = ipAddr [L195]
  │   ├─ NdisMoveMemory(pNewEntry->macAddr, pMacAddr, 6) [L196]
  │   ├─ NdisGetSystemUpTime(&pNewEntry->lastTime) [L197]
  │   ├─ RtmpHashNodeInit → INIT_HLIST_NODE [L199]
  │   ├─ RtmpHashListAddHead → hlist_add_head [L200]
  │   ├─ pMatCfg->nodeCount++ [L203]
  │   └─ return TRUE [L204]
  └─ return FALSE [L207]  (分配失败)
```

**关键变量**：
- `pIPMacTable`: IPMacMappingTable* (L153)
- `hashIdx`: hash bucket 0~63
- `pEntry`: 遍历指针 (L149)
- `pNewEntry`: 新分配条目 (L149)
- `now`: ULONG 系统时间 (L151)

**异常路径**：
- `pIPMacTable == NULL` → FALSE (L156)
- `pIPMacTable->valid == FALSE` → FALSE (L159)
- `ETH_CONVERT_SUPPORT && nodeCount >= 256` → FALSE (L187-188)
- `MATDBEntryAlloc` 失败 (NULL) → FALSE (L207)

**未检查返回值**：
- `NdisGetSystemUpTime` 无返回值（void）
- `RtmpHashListDelInit` 无返回值

---

### 链 4：MATProto_IP_Rx (入口 → 出口)

```
MATProto_IP_Rx [L444-526]
  ├─ getDstIPFromIpPkt(pLayerHdr, &dstIP) [L459]
  │    → [L118-128] if !pIpHdr → return FALSE
  │    → NdisMoveMemory(dstIP, pIpHdr+16, 4) → memmove [rt_linux.h:510]
  │    → return TRUE
  ├─ pMacAddr = IPMacTableLookUp(pMatCfg, dstIP) [L460]
  │    [进入链 4b]
  ├─ #ifdef MAC_REPEATER_SUPPORT [L461-524]:
  │   ├─ pAd = (PRTMP_ADAPTER)pMatCfg->pPriv [L451]
  │   ├─ if pAd == NULL → return pMacAddr [L463-465]
  │   ├─ wcid = RTMP_GET_PACKET_WCID(pSkb) [L468]
  │   │    → *(UINT16*)&PACKET_CB(_p, 24) [pkt_meta.h:316]
  │   ├─ pEntry = entry_get(pAd, wcid) [L469]
  │   │    → mgmt_entrytb.h:1068 内联函数，查 MAC_TABLE_ENTRY
  │   ├─ pReptEntry = pEntry->pReptCli [L470]
  │   ├─ if bMACRepeaterEn [L472]:
  │   │   ├─ if IS_REPT_LINK_UP(pReptEntry) [L473]:
  │   │   │    → (pReptEntry)->CliConnectState == REPT_ENTRY_CONNTED [ap_repeater.h:49]
  │   │   │   ├─ if IS_MULTICAST_IP(ip) [L481]:
  │   │   │   │    → return pReptEntry->OriginalAddress
  │   │   │   └─ MACRepeaterOuiMode != CASUALLY_DEFINE_MAC_ADDR [L485]:
  │   │   │       ├─ if protocol==0x11 (UDP) [L488]:
  │   │   │       │   ├─ udpHdr = pLayerHdr + 20
  │   │   │       │   ├─ srcPort=67 && dstPort=68 → DHCP [L498]:
  │   │   │       │   │   ├─ bootpHdr=udpHdr+8, dhcpHdr=bootpHdr+236
  │   │   │       │   │   ├─ pCliHwAddr = bootpHdr+28
  │   │   │       │   │   ├─ if pReptEntry → NdisMoveMemory [L504-505]
  │   │   │       │   │   └─ bHdrChanged = TRUE [L510]
  │   │   │       │   └─ if bHdrChanged [L513]:
  │   │   │       │       └─ NdisZeroMemory(udpHdr+6, 2) → UDP cksum=0 [L514]
  │   │   │       │       └─ DHCP_UC_SUPPORT → RTMP_UDP_Checksum [L516]
  └─ return pMacAddr [L525]
```

**返回值**：
- DHCP Repeater 组播情况：返回 `pReptEntry->OriginalAddress`
- 其他情况：返回 `IPMacTableLookUp` 的结果（MAC 地址或 BROADCAST_ADDR）
- 调用方 `MATEngineRxHandle` 将返回值写入 `pPktHdr` 的 MAC [cmm_mat.c:284]

**未检查**：
- `getDstIPFromIpPkt` 返回值未检查（L459）
- `IPMacTableLookUp` 返回值未检查是否为 NULL（但函数内部从不返回 NULL，失败时返回 `&BROADCAST_ADDR[0]`）
- `entry_get` 返回值未检查（可能会导致 NULL 解引用）

---

### 链 4b：IPMacTableLookUp (被 IP_Rx 和 ARP_Rx 调用)

```
IPMacTableLookUp [L211-259]
  ├─ pIPMacTable = (IPMacMappingTable*)pMatCfg->MatTableSet.IPMacTable
  ├─ if !pIPMacTable → return NULL [L223-224]
  ├─ if !pIPMacTable->valid → return NULL [L226-227]
  ├─ ip = ntohl(ipAddr) [L230]
  ├─ if IS_MULTICAST_IP(ip) [L232]:
  │    → ((ip) & 0xf0000000) == 0xe0000000 [mat.h:131]
  │   ├─ pGroupMacAddr = &pIPMacTable->curMcastAddr [L233]
  │   ├─ ConvertMulticastIP2MAC(&ipAddr, &pGroupMacAddr, ETH_P_IP) [L234]
  │   │   → [rtmp.h:8467] inline:
  │   │      *ppMacAddr[0]=0x01, [1]=0x00, [2]=0x5e,
  │   │      [3]=pIpAddr[1]&0x7f, [4]=pIpAddr[2], [5]=pIpAddr[3]
  │   │   → **注意 L234 的问题**: `(UCHAR**)(&pGroupMacAddr)`
  │   │      pGroupMacAddr 是指向数组的指针，取 & 变成 char(*)[6]
  │   │      cast 为 UCHAR**，ConvertMulticastIP2MAC 写 *ppMacAddr
  │   │      → 实际上覆盖了 pGroupMacAddr 指针本身而非 curMcastAddr？
  │   │      实际上 pGroupMacAddr = &pIPMacTable->curMcastAddr（取数组地址）
  │   │      &pGroupMacAddr 取的是栈上变量的地址，ConvertMulticastIP2MAC 写 *ppMacAddr
  │   │      这个写法疑似 bug 但工作因为 curMcastAddr 地址被直接传入?
  │   │      具体分析: pGroupMacAddr = (PUCHAR)(&pIPMacTable->curMcastAddr) 是数组首地址
  │   │      ConvertMulticastIP2MAC(pIpAddr, &pGroupMacAddr, ETH_P_IP)
  │   │      第二个参数是 PUCHAR*，指向栈上变量 pGroupMacAddr
  │   │      函数内 *ppMacAddr 操作 pGroupMacAddr 指向的位置 → curMcastAddr
  │   │      所以最终 curMcastAddr 内容被正确填充
  │   └─ return pIPMacTable->curMcastAddr [L235]
  ├─ hashIdx = MAT_IP_ADDR_HASH_INDEX(ipAddr) [L239]
  ├─ RtmpHashListForEachSafe(pEntry, pTmp, &hash[hashIdx], list) [L242]:
  │   └─ if pEntry->ipAddr == ipAddr [L243]:
  │       ├─ NdisGetSystemUpTime(&pEntry->lastTime) [L249]
  │       └─ return pEntry->macAddr [L250]
  └─ return &BROADCAST_ADDR[0] [L258]
      → BROADCAST_ADDR 定义于 [rtmp.h:601] extern UCHAR BROADCAST_ADDR[6]
```

**关键变量**：
- `pIPMacTable`: IPMacMappingTable* (L215)
- `hashIdx`: 0~63 (L216)
- `ip`: 主机字节序 IP (L216)
- `pGroupMacAddr`: 组播缓冲区指针 (L219)
- `pEntry`: 遍历指针 (L217)

**异常路径**：
- `pIPMacTable == NULL` → NULL (L224)
- `!valid` → NULL (L227)
- 未匹配 → `&BROADCAST_ADDR[0]` (L258) — 永不返回 NULL

---

### 链 5：MATProto_ARP_Init

```
MATProto_ARP_Init [L426-432]
  → IPMacTable_init [L292-317]   (见链 2)
  → return status
```

完全相同于链 2。

---

### 链 6：MATProto_ARP_Exit / MATProto_IP_Exit

```
MATProto_ARP_Exit [L320-326]
MATProto_IP_Exit  [L435-441]
  → IPMacTable_RemoveAll [L262-289]
      ├─ pIPMacTable = (IPMacMappingTable*)pMatCfg->MatTableSet.IPMacTable
      ├─ if !pIPMacTable → return TRUE [L269-270]
      ├─ if pIPMacTable->valid [L272]:
      │   ├─ pIPMacTable->valid = FALSE [L273]
      │   └─ for i=0..63 [L275]:
      │       → RtmpHashListForEachSafe 遍历每个 bucket [L279]
      │       → RtmpHashListDel → hlist_del [L280]
      │       → MATDBEntryFree → os_free_mem(pEntry) [L281]
      ├─ os_free_mem(pIPMacTable) [L286]
      │   → kfree [mt_os_util.h:28]
      ├─ pMatCfg->MatTableSet.IPMacTable = NULL [L287]
      └─ return TRUE [L288]
```

**释放时序**：先将 `valid` 置 FALSE，然后释放所有条目，最后释放表本身。

---

### 链 7：MATProto_ARP_Tx

```
MATProto_ARP_Tx [L364-423]
  ├─ pPktHdr = GET_OS_PKT_DATAPTR(pSkb) → skb->data [L375]
  ├─ arpHdr = (NET_PRO_ARP_HDR*)pLayerHdr [L376]
  │        → [mat.h:68] 4字段: ar_hrd(2)+ar_pro(2)+ar_hln(1)+ar_pln(1)+ar_op(2)=8字节
  ├─ 头部校验 [L383-385]:
  │   if ar_hrd != htons(ARPHRD_ETHER=1) → return NULL
  │   if ar_pro != htons(ETH_P_IP=0x0800) → return NULL
  │   if ar_op != htons(ARPOP_REPLY=2) && ar_op != htons(ARPOP_REQUEST=1) → return NULL
  ├─ pSMac = pLayerHdr + 8   (sender hardware addr) [L388]
  ├─ pSIP  = pSMac + 6       (sender protocol addr) [L389]
  ├─ isUcastMac = IS_UCAST_MAC(pSMac) [L390]
  │    → !(isMcastEtherAddr || isZeroEtherAddr)
  ├─ isGoodIP = IS_GOOD_IP(get_unaligned32(pSIP)) [L391]
  ├─ if isUcastMac && isGoodIP → IPMacTableUpdate(pMatCfg, pSMac, srcIP) [L397-398]
  │    [进入链 3b]
  ├─ if isUcastMac [L404]:
  │   ├─ if OS_PKT_CLONED(pSkb) [L405]:
  │   │   → OS_PKT_COPY → skb_copy [L406]
  │   │   → if newSkb [L408]:
  │   │       → VLAN 分支: pSMac = data + MAT_VLAN_ETH_HDR_LEN + 8 [L410]
  │   │       → 非 VLAN: pSMac = data + MAT_ETHER_HDR_LEN + 8 [L412]
  │   ├─ ASSERT(pMacAddr) [L416]
  │   ├─ if pMacAddr == NULL → return NULL [L417-418]
  │   └─ NdisMoveMemory(pSMac, pMacAddr, 6) [L419]
  └─ return (PUCHAR)newSkb [L422]
```

**返回值**：
- `NULL`：头部校验失败 或 `pMacAddr == NULL` (可能因 ASSERT 不触发)
- `(PUCHAR)newSkb`：克隆后的 skb，原 skb 应释放；NULL 表示未克隆

**异常路径**：
- ARP 头部格式不对 → NULL (L385)
- `pMacAddr == NULL` → NULL (L418) — 但 ASSERT 在前

**未检查返回值**：
- `IPMacTableUpdate` 返回值（L398）未检查

---

### 链 8：MATProto_ARP_Rx

```
MATProto_ARP_Rx [L328-362]
  ├─ pArpHdr = pLayerHdr [L337]
  ├─ tgtMac = pArpHdr + 18   (target hardware addr) [L340]
  │    18 = ar_hrd(2)+ar_pro(2)+ar_hln(1)+ar_pln(1)+ar_op(2)
  │         + sha(6)+spa(4) = 18
  ├─ tgtIP  = tgtMac + 6     (target protocol addr) [L341]
  ├─ isUcastMac = 所有 6 字节非全零 && bit0=0 [L343-344]
  │   注意 L343: (tgtMac[0]|...|tgtMac[5]) != 0 → 非零 MAC
  │   L344: (tgtMac[0] & 0x1) == 0 → unicast
  ├─ isGoodIP = *(UINT*)tgtIP != 0 [L346]
  ├─ if isUcastMac && isGoodIP [L348]:
  │   → pRealMac = IPMacTableLookUp(pMatCfg, *(UINT*)tgtIP) [L349]
  │     [进入链 4b]
  ├─ if isUcastMac && pRealMac [L355]:
  │   → NdisMoveMemory(tgtMac, pRealMac, 6) [L356]
  ├─ if pRealMac == NULL → pRealMac = &BROADCAST_ADDR[0] [L358-359]
  └─ return pRealMac [L361]
```

**返回值**：
- `&BROADCAST_ADDR[0]`：未找到映射
- `pRealMac`：IPMacTableLookUp 返回的 MAC 地址指针

**注意**：`tgtMac`（ARP 包内部的目标 MAC 地址）被原地修改为查找结果（L356）。这意味着 ARP 响应包的目标 MAC 被替换为真实接收者的 MAC 地址。

---

### 链 9：dumpIPMacTb (调试/诊断)

**调用者**：`ap/ap_cfg.c:17143` (通过 iwpriv 命令触发)

```
dumpIPMacTb [L78-115]
  ├─ pIPMacTable = (IPMacMappingTable*)pMatCfg->MatTableSet.IPMacTable
  ├─ if !pIPMacTable → return [L86-87]
  ├─ if !pIPMacTable->valid → MTWF_DBG + return [L89-91]
  ├─ index < 0 → startIdx=0, endIdx=64
  ├─ else → startIdx=endIdx=index
  └─ for startIdx < endIdx [L103]:
      → RtmpHashListForEachSafe [L107]
      → MTWF_DBG 打印每条 IP=0x%x Mac=MACSTR lastTime=0x%lx
```

---

### 链 10：getIPMacTbInfo (procfs/ioctl 输出)

**调用者**：`sta/sta_cfg.c:5428` (通过 iwpriv 或 procfs)

```
getIPMacTbInfo [L708-758]
  ├─ pIPMacTable = (IPMacMappingTable*)pMatCfg->MatTableSet.IPMacTable
  ├─ if !pIPMacTable || !pIPMacTable->valid → return [L719-721]
  ├─ snprintf header lines [L727-735]
  ├─ for startIdx=0..63 [L738]:
  │   → RtmpHashListForEachSafe [L742]
  │   → if RtmpOsCmdDisplayLenCheck(strlen, 30) == FALSE → break [L743-744]
  │       → [rt_os_util.h:577] 函数声明，实现在其他 .c
  │   → NdisZeroMemory(Ipstr, 20)
  │   → IPintToIPstr(entry->ipAddr, Ipstr, sizeof) [L747]
  │     [L677-705] 逐字节 snprintf
  │     → if os_snprintf_error → MTWF_PRINT + return [L683-684]
  │         → [rtmp.h:13461] (res<0 || (unsigned)res>=size)
  │   → snprintf Mac 地址 [L748-751]
  │   → if os_snprintf_error → MTWF_PRINT + return [L752-754]
```

---

## 条件编译表

| 宏 | 生效行 | 来源 | 作用 |
|----|--------|------|------|
| `MAT_SUPPORT` | L29, L760 | Kconfig | 全文件守卫 |
| `ETH_CONVERT_SUPPORT` | L185-190 | Kconfig | nodeCount上限检查，超过 `ETH_CONVERT_NODE_MAX(256)` 则拒绝新条目 |
| `MAC_REPEATER_SUPPORT` | L450-455, L461-524, L618-653 | Kconfig | MAC Repeater 模式下的 DHCP 选项改写 |
| `DHCP_UC_SUPPORT` | L515-517, L535-538, L587-598, L600-602, L658-660 | Kconfig | DHCP Unicast 支持，重算 UDP checksum |
| `DOT11_EHT_BE` | (cmm_mat.c:194) | Kconfig | MLD/MLO 地址处理 |
| `CONFIG_STA_SUPPORT` | (cmm_mat.c:177) | Kconfig | STA 模式的 entry_type |
| `CONFIG_AP_SUPPORT` | (cmm_mat.c:294) | Kconfig | AP 模式的 MAT 判断 |

---

## 数据结构

### IPMacMappingTable (本文件 L56-60)
```c
typedef struct _IPMacMappingTable {
    BOOLEAN         valid;              // 是否已初始化
    RTMP_HLIST_HEAD hash[64];           // 64 个 hash bucket
    UCHAR           curMcastAddr[6];    // 当前 IPv4 组播 MAC 缓存
}
```
- 初始化：链 2 (IPMacTable_init)
- 销毁：链 6 (IPMacTable_RemoveAll)
- 访问：链 3b, 4b 均通过 `pMatCfg->MatTableSet.IPMacTable` 指针，无引用计数

### IPMacMappingEntry (本文件 L48-53)
```c
typedef struct _IPMacMappingEntry {
    UINT    ipAddr;             // 网络字节序 IP
    UCHAR   macAddr[6];         // 对应的 MAC
    ULONG   lastTime;           // 最后更新时间 (系统 ticks)
    RTMP_HLIST_NODE list;       // hash 链表节点
}
```
- 分配：`MATDBEntryAlloc` → kmalloc
- 释放：`MATDBEntryFree` → kfree
- 老化：遍历时判断 `time_after(now, lastTime + 5*60*HZ)`

### MAT_STRUCT (mat.h L165-174)
```c
typedef struct _MAT_STRUCT_ {
    MAT_ENGINE_STATUS   status;          // UNKNOWN/INITED/EXITED
    NDIS_SPIN_LOCK      MATDBLock;       // 仅在 MATEngineInit 分配，本文件未使用
    MAT_TABLE           MatTableSet;     // 含 IPMacTable/IPv6MacTable/SesMacTable/UidMacTable
    BOOLEAN             bMACRepeaterEn;  // (MAC_REPEATER_SUPPORT)
    UINT32              nodeCount;       // 条目计数
    VOID                *pPriv;          // → physical_device*
}
```
- 位于 `struct physical_device` 内
- 通过 `PD_GET_MAT_CFG_PTR` 访问

### MATProtoOps (mat.h L177-182)
```c
typedef struct _MATProtoOps {
    NDIS_STATUS (*init)(MAT_STRUCT*);
    PUCHAR      (*tx)(MAT_STRUCT*, PNDIS_PACKET, PUCHAR, PUCHAR);
    PUCHAR      (*rx)(MAT_STRUCT*, PNDIS_PACKET, PUCHAR, PUCHAR);
    NDIS_STATUS (*exit)(MAT_STRUCT*);
}
```
- 本文件定义两个实例：`MATProtoIPHandle` (L63-68), `MATProtoARPHandle` (L70-75)
- 在 `cmm_mat.c` 中作为全局 `extern` 引用

---

## 函数指针表

| 函数指针 | 定义点 | 赋值 | 调用点 |
|----------|--------|------|--------|
| `MATProtoIPHandle.init` | L63 | `MATProto_IP_Init` (L668) | cmm_mat.c:373 |
| `MATProtoIPHandle.tx` | L64 | `MATProto_IP_Tx` (L529) | cmm_mat.c:203-205 |
| `MATProtoIPHandle.rx` | L65 | `MATProto_IP_Rx` (L444) | cmm_mat.c:274-277 |
| `MATProtoIPHandle.exit` | L66 | `MATProto_IP_Exit` (L435) | cmm_mat.c:347-348 |
| `MATProtoARPHandle.init` | L71 | `MATProto_ARP_Init` (L426) | cmm_mat.c:373 |
| `MATProtoARPHandle.tx` | L72 | `MATProto_ARP_Tx` (L364) | cmm_mat.c:203-205 |
| `MATProtoARPHandle.rx` | L73 | `MATProto_ARP_Rx` (L328) | cmm_mat.c:274-277 |
| `MATProtoARPHandle.exit` | L74 | `MATProto_ARP_Exit` (L320) | cmm_mat.c:347-348 |

---

## 未检查返回值汇总

| 函数调用 | 所在行 | 风险 |
|----------|--------|------|
| `getDstIPFromIpPkt` (→ `NdisMoveMemory`) | L459 | 返回值丢弃，若 NULL 则错写 4 字节到 dstIP |
| `IPMacTableUpdate` | L398, L550 | 更新失败（超限/内存不足）不报错，静默忽略 |
| `get_unaligned32` / `get_unaligned` | 多处 | 宏定义，无失败路径 |
| `entry_get` | L469 | 可能返回 NULL，之后 L470 `pEntry->pReptCli` 解引用可能崩溃 |
| `OS_PKT_COPY` | L406, L567 | 克隆失败时 newSkb 保持 NULL，后续操作会跳过（因 NULL 检查） |

---

## 静默错误 (操作失败但不报错)

| 位置 | 场景 | 后果 |
|------|------|------|
| L155-156 | `pIPMacTable == NULL` | 返回 FALSE，调用方不检查 |
| L158-159 | `!pIPMacTable->valid` | 返回 FALSE，调用方不检查 |
| L187-188 | `nodeCount >= 256` (ETH_CONVERT_SUPPORT) | 返回 FALSE |
| L207 | `MATDBEntryAlloc` 分配失败 | 返回 FALSE |
| L223-224 | `pIPMacTable == NULL` in LookUp | 返回 NULL → ARP_Rx 用 BROADCAST_ADDR 兜底 |
| L226-227 | `!valid` in LookUp | 同上 |
| L267-269 | `pIPMacTable == NULL` in RemoveAll | 直接 return TRUE（无害） |
| L301-313 | `os_alloc_mem_suspend` 失败 in IPMacTable_init | MTWF_DBG(ERROR) 但调用方在 Init 路径会看到 FALSE |

---

## 锁分析

- `pMatCfg->MATDBLock` 在 `MATEngineInit` (cmm_mat.c:388) 分配
- 但 **本文件没有任何函数使用此锁**
- 哈希表操作 (`hlist_add_head`, `hlist_del`, `hlist_for_each_entry_safe`) 没有任何锁定
- 这意味着 MAT IP-MAC 表不是线程安全的。如果在不同 CPU 上同时 Tx 和 Rx 路径访问，可能产生数据竞争

---

## 内存管理

| 分配点 | 释放点 | 分配器 |
|--------|--------|--------|
| `os_alloc_mem_suspend` → `kmalloc(GFP_KERNEL)` (L300) | `os_free_mem` → `kfree` (L286) | `IPMacMappingTable` |
| `MATDBEntryAlloc` → `os_alloc_mem` → `kmalloc` (L192) | `MATDBEntryFree` → `os_free_mem` (L179, L281) | `IPMacMappingEntry` |

`MATEngineExit` (cmm_mat.c:333) 调用各协议 `exit()` 释放所有内存；`MATEngineInit` 失败路径 (L395-408) 同样回滚。

---

## 其他模块关系

| 模块 | 文件 | 关系 |
|------|------|------|
| MAT 引擎 (Engine) | `common/cmm_mat.c` | 注册、分发 Tx/Rx、Init/Exit |
| PPPoE MAT | `common/cmm_mat_pppoe.c` | 同一 ops 体系，列在 MATProtoTb[] |
| IPv6 MAT | `common/cmm_mat_ipv6.c` | 同上 |
| IGMP Snoop | `feature/igmp/igmp_snoop.c` | 调用 `ConvertMulticastIP2MAC` (来自 rtmp.h) |
| AP 配置 | `ap/ap_cfg.c` | 调用 `dumpIPMacTb` (L17143) 用于调试 |
| STA 配置 | `sta/sta_cfg.c` | 调用 `getIPMacTbInfo` (L5428) 用于状态查询 |
| AP Repeater | `include/ap/ap_repeater.h` | 定义 `IS_REPT_LINK_UP`、`RTMPLookupRepeaterCliEntry` |
| 物理设备层 | `include/hw_ctrl/physical_device_api.h` | `PD_GET_MAT_CFG_PTR` / `PD_GET_MAT_CFG_STATUS` |
| OS 抽象层 | `include/os/rt_linux.h` | NDIS 宏映射到 Linux 内核 API |

---

## 自然边界结论

本文件的调用链追溯到以下边界即自然停止：

1. **Linux 内核 API**：`kmalloc/kfree`、`skb_cloned/skb_copy`、`hlist_*`、`memmove/memset/memcmp`、`snprintf`、`time_after`、`ntohl` — 无有源码 封装
2. **函数声明无定义（在 mt_wifi 源码外）**：
   - `RtmpOsGetSystemUpTime` → 声明于 `rt_os_util.h:42`，实现在 `os/linux/` 下（内部调用 `jiffies`）
   - `RTMP_UDP_Checksum` → 声明于 `rtmp.h:12797`，实现在其他 `cmm_*.c` 文件
   - `RtmpOsCmdDisplayLenCheck` → 声明于 `rt_os_util.h:577`
   - `RTMPLookupRepeaterCliEntry` → 声明于 `ap_repeater.h:101`
3. **Kconfig 条件宏**：`ETH_CONVERT_SUPPORT`、`MAC_REPEATER_SUPPORT`、`DHCP_UC_SUPPORT` — 在 `.config` 层控制
4. **外部 EXTERN 符号**：`BROADCAST_ADDR[6]` — 定义于 `rtmp.h:601`，初始化在基文件

追溯完毕。共读 9 个源文件/头文件，追踪到 10 条完整调用链，无遗漏条件分支。
