# 全链追溯报告: `cmm_mat.c`

## 元信息

| 项目 | 内容 |
|---|---|
| 文件 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_mat.c` |
| 总行数 | 413 |
| 编译门 | `#ifdef MAT_SUPPORT` (L33) |
| 历史 | Shiang, 2007-02-26 — Ralink NDIS 遗产 |
| 主要函数 | 7 个公开函数 + 1 个 `dumpPkt` |
| 输出路径 | `tmp/ai-sessions/追溯库/20260711v2/common-M8-1-全链追溯.md` |

---

## 一、条件编译表

所有条件开关及其影响的代码区域：

| 宏 | 行号 | 影响范围 |
|---|---|---|
| `MAT_SUPPORT` | L33, L412 | 整个文件外壳，不定义时文件为空 |
| `CONFIG_STA_SUPPORT` | L177, L181, L321, L328 | `MATEngineTxHandle` 中 `ENTRY_AP` 分支；`MATPktRxNeedConvert` 中 STA 模式下 dongle 分支 |
| `MAC_REPEATER_SUPPORT` | L182, L186, L389, L391 | `MATEngineTxHandle` 中 `ENTRY_REPEATER` 分支；`MATEngineInit` 中初始化 `bMACRepeaterEn` |
| `DOT11_EHT_BE` | L194, L202 | `MATEngineTxHandle` 中 ARP/IPv6 MLO 特殊处理 |
| `CONFIG_AP_SUPPORT` | L294, L320 | `MATPktRxNeedConvert` 外层 AP 模式判断 |
| `APCLI_SUPPORT` | L296, L318 | `MATPktRxNeedConvert` 内层 APCLI 遍历 |
| `A4_CONN` | L304, L306 | `MATPktRxNeedConvert` 中跳过 A4 APCLI |
| `APCLI_AS_WDS_STA_SUPPORT` | L307, L309 | `MATPktRxNeedConvert` 中跳过 WDS STA |
| `ETH_CONVERT_SUPPORT` | L322, L327 | `MATPktRxNeedConvert` 中 Dongle 模式判断 |

---

## 二、类型定义（本文件+引用文件）

### 2.1 本文件定义

```c
// L50-L53
typedef struct _MATNodeEntry {
    UCHAR data[MAT_NODE_ENTRY_SIZE];  // 40 bytes
    struct _MATNodeEntry *next;
} MATNodeEntry, *PMATNodeEntry;
```
→ 仅在 L47-L53 定义和使用（当前文件未引用，预留给调用方）。

### 2.2 `include/mat.h` 定义的核心类型

**`MAT_ENGINE_STATUS`** (L158-L162):
```c
typedef enum _MAT_ENGINE_STATUS_ {
    MAT_ENGINE_STAT_UNKNOWN = 0,
    MAT_ENGINE_STAT_INITED  = 1,
    MAT_ENGINE_STAT_EXITED  = 2,
} MAT_ENGINE_STATUS;
```

**`MAT_STRUCT`** (L165-L174):
```c
typedef struct _MAT_STRUCT_ {
    MAT_ENGINE_STATUS   status;
    NDIS_SPIN_LOCK      MATDBLock;
    MAT_TABLE           MatTableSet;
#ifdef MAC_REPEATER_SUPPORT
    BOOLEAN             bMACRepeaterEn;
#endif
    UINT32              nodeCount;
    VOID                *pPriv;
} MAT_STRUCT;
```

**`MATProtoOps`** (L177-L182) — **函数指针表，核心抽象**:
```c
typedef struct _MATProtoOps {
    NDIS_STATUS (*init)(MAT_STRUCT *pMatCfg);
    PUCHAR      (*tx)(MAT_STRUCT *pMatCfg, PNDIS_PACKET pSkb, PUCHAR pLayerHdr, PUCHAR pMacAddr);
    PUCHAR      (*rx)(MAT_STRUCT *pMatCfg, PNDIS_PACKET pSkb, PUCHAR pLayerHdr, PUCHAR pMacAddr);
    NDIS_STATUS (*exit)(MAT_STRUCT *pMatCfg);
} MATProtoOps, *PMATProtoOps;
```

**`MATProtoTable`** (L185-L188):
```c
typedef struct _MATProtoTable {
    USHORT      protocol;
    MATProtoOps *pHandle;
} MATProtoTable, *PMATProtoTable;
```

**`MAT_TABLE`** (L150-L155):
```c
typedef struct _MAT_TABLE_ {
    VOID *IPMacTable;    // IPv4 (IP/ARP)
    VOID *IPv6MacTable;  // IPv6
    VOID *SesMacTable;   // PPPoE Session
    VOID *UidMacTable;   // PPPoE Discovery
} MAT_TABLE;
```

---

## 三、静态数据

### `MATProtoTb[]` (L55-L61) — 协议分发表

```c
static MATProtoTable MATProtoTb[] = {
    {ETH_P_IP,        &MATProtoIPHandle},         // 0x0800
    {ETH_P_ARP,       &MATProtoARPHandle},        // 0x0806
    {ETH_P_PPP_DISC,  &MATProtoPPPoEDisHandle},   // 0x8863
    {ETH_P_PPP_SES,   &MATProtoPPPoESesHandle},   // 0x8864
    {ETH_P_IPV6,      &MATProtoIPv6Handle},        // 0x86DD
};
#define MAX_MAT_SUPPORT_PROTO_NUM (sizeof(MATProtoTb)/sizeof(MATProtoTable))  // = 5
```

### ETYPE 常量来源

| 宏 | 值 | 定义位置 |
|---|---|---|
| `ETH_P_IP` | 0x0800 | `include/mat.h:40` |
| `ETH_P_ARP` | 0x0806 | `include/mat.h:43` |
| `ETH_P_PPP_DISC` | 0x8863 | `include/mat.h:46` |
| `ETH_P_PPP_SES` | 0x8864 | `include/mat.h:49` |
| `ETH_P_VLAN` | 0x8100 | `include/mat.h:52` |
| `ETH_P_IPV6` | 0x86DD | `include/os/rt_none.h:62` |

---

## 四、函数调用链

### 链1: `MATDBEntryFree` (L67-L73)

```
入口: NDIS_STATUS MATDBEntryFree(MAT_STRUCT *pMatStruct, PUCHAR NodeEntry)
→ os_free_mem(NodeEntry)               // L71
  → rt_linux.c:3129: kfree(mem)        // GFP_ATOMIC 分配的内存的释放
  → ASSERT(mem)                         // L3145: WARNING+backtrace if NULL
  → MEM_ALLOC_INFO_SUPPORT 调试跟踪      // L3132-L3144
→ return TRUE                           // L72
```

- 无条件成功 (`return TRUE`)
- `pMatStruct` 参数在本函数内未被使用（仅接口兼容）
- 无返回值检查（返回 void 的 os_free_mem 被直接调用）

### 链2: `MATDBEntryAlloc` (L75-L86)

```
入口: PUCHAR MATDBEntryAlloc(MAT_STRUCT *pMatStruct, UINT32 size)
→ os_alloc_mem(NULL, (PUCHAR *)&pPtr, size)      // L79
  → rt_linux.c:3051: kmalloc(size, GFP_ATOMIC)    // 原子分配
  → MEM_ALLOC_INFO_SUPPORT 跟踪
  → return NDIS_STATUS_SUCCESS / NDIS_STATUS_FAILURE
→ if (pPtr == NULL) 检查失败                       // L80
  → MTWF_DBG(..., "allocate memory for pPtr failed!\n")  // L81-L82
  → return NULL                                    // L83
→ return (PUCHAR)pPtr                              // L85
```

- 异常路径: 分配失败返回 NULL，打错误日志
- `pMatStruct` 又未被使用
- `os_alloc_mem` 的返回值（INT）在 L79 被**丢弃**

### 链3: `dumpPkt` (L89-L106)

```
入口: VOID dumpPkt(PUCHAR pHeader, int len)
→ 循环打印每字节: for (i = 0; i < len; i++)       // L97
  → 每16字节换行
  → MTWF_DBG(..., "%02x ", tmp[i] & 0xff)         // L101
→ return
```

- 纯调试函数，MAT 引擎内未调用（声明在 `mat.h:191`，供外部调试用）
- 无异常路径

### 链4: `MATEngineTxHandle` (L136-L211) — TX方向MAT处理

```
入口: PUCHAR MATEngineTxHandle(
    PRTMP_ADAPTER pAd, PNDIS_PACKET pPkt,
    UINT ifIdx, UINT32 entry_type)

变量: pLayerHdr, pPktHdr, pMacAddr ← 局部/栈
      retSkb = NULL                          // L146
      bVLANPkt = FALSE                       // L147

1. PD_GET_MAT_CFG_STATUS(pAd->physical_dev) != MAT_ENGINE_STAT_INITED   // L150
   → 定义: physical_device_api.h:647-648
     → #define PD_GET_MAT_CFG_STATUS(_ph_dev) \
         (((struct physical_device *)_ph_dev)->mat_cfg.status)
   → if NOT_INITED: return NULL              // L151

2. pPktHdr = GET_OS_PKT_DATAPTR(pPkt)        // L153
   → 定义: rt_linux.h:931-932
     → #define GET_OS_PKT_DATAPTR(_pkt) \
         (RTPKT_TO_OSPKT(_pkt)->data)
   → RTPKT_TO_OSPKT: rt_linux.h:928
     → ((struct sk_buff *)(_p))
   → 本质: skb->data

3. if (!pPktHdr) return NULL                  // L155-L156

4. protoType_ori = get_unaligned((PUINT16)(pPktHdr + 12))  // L158
   → get_unaligned: none_type.h:280-281
     → __get_unaligned((ptr), sizeof(*(ptr)))
   → 读取 Ethernet Type 字段 (offset 12)

5. protoType = OS_NTOHS(protoType_ori)        // L160
   → rt_linux.h:1013: ntohs(_Val)

6. [VLAN handling] if (protoType == 0x8100)   // L163-L167
   → 跳过 4 字节 VLAN 标签，重新读取 protoType
   → bVLANPkt = TRUE

7. for (i = 0; i < MAX_MAT_SUPPORT_PROTO_NUM; i++)   // L171-L208
   → 遍历 MATProtoTb[] 匹配 protoType
   → if (protoType == MATProtoTb[i].protocol) {      // L172

     a. pHandle = MATProtoTb[i].pHandle               // L173
     
     b. pLayerHdr = bVLANPkt ? (pPktHdr + MAT_VLAN_ETH_HDR_LEN)
                              : (pPktHdr + MAT_ETHER_HDR_LEN)   // L174
        → MAT_ETHER_HDR_LEN = 14    (mat.h:107)
        → MAT_VLAN_ETH_HDR_LEN = 18 (mat.h:108)

     c. switch (entry_type) {                         // L176-L193
        #ifdef CONFIG_STA_SUPPORT
        case ENTRY_AP:
          → pMacAddr = &pAd->StaCfg[ifIdx].wdev.if_addr[0]
            → ENTRY_AP 定义: rtmp_def.h:2121 = ENTRY_CAT_AP = 0x002
        #endif
        #ifdef MAC_REPEATER_SUPPORT
        case ENTRY_REPEATER:
          → pMacAddr = &pAd->ApCfg.pRepeaterCliPool[ifIdx].CurrentAddress[0]
            → ENTRY_REPEATER 定义: rtmp_def.h:2131 = (ENTRY_CAT_STA | 0x20000)
        #endif
        default:
          → MTWF_DBG ERROR "Unexpected Entry Type"
          → pMacAddr = ZeroMac                           // L191
        }

     d. #ifdef DOT11_EHT_BE                            // L194-L201
        if (protoType == ETH_P_ARP || protoType == ETH_P_IPV6) {
          → GetAssociatedAPByWdev(pAd, wdev)
            定义: mgmt_entrytb.c:2326
            → -> GetStaCfgByWdev() → -> pStafCfg->pAssociatedAPEntry
            返回: MAC_TABLE_ENTRY*（关联AP的MAC表项）
          → if (mlo_en && mld_dev) 则 pMacAddr = wdev->mld_dev->mld_addr
        }

     e. if (pHandle->tx != NULL)                       // L203
        → retSkb = pHandle->tx(                        // L204-L205
            PD_GET_MAT_CFG_PTR(pAd->physical_dev),     // → &ph_dev->mat_cfg
            RTPKT_TO_OSPKT(pPkt),                       // → (struct sk_buff*)pPkt
            pLayerHdr, pMacAddr)
        → return retSkb                                // L206

8. return retSkb                                       // L210 (未匹配任何协议)
```

**异常路径**:
- L150-L151: MAT 引擎未初始化 → return NULL（静默失败）
- L155-L156: pPktHdr 为空 → return NULL（静默失败）
- L188-L192: entry_type 未知 → 用 ZeroMac 继续处理（不中断）
- L203: `pHandle->tx == NULL` → 跳过函数调用，retSkb 保持 NULL
- L206: 无论 tx 返回什么，直接 return（未检查 retSkb 是否有效/NULL）

**未检查返回值**:
- L204: `pHandle->tx()` 的返回值（PUCHAR）未验证直接 return——调用方 `sta_data.c:1322` 将返回值 cast 为 `PNDIS_PACKET` 后检查是否为 NULL
- L197: `GetAssociatedAPByWdev` 返回值可能为 NULL，但在 `&&` 链中被短路保护

### 链5: `MATEngineRxHandle` (L236-L287) — RX方向MAT处理

```
入口: PUCHAR MATEngineRxHandle(
    PRTMP_ADAPTER pAd, PNDIS_PACKET pPkt, UINT infIdx)

变量: pMacAddr = NULL                                   // L241

1. PD_GET_MAT_CFG_STATUS(...) != MAT_ENGINE_STAT_INITED // L247-L248
   → return NULL

2. pPktHdr = GET_OS_PKT_DATAPTR(pPkt)                   // L250
   → if (!pPktHdr) return NULL                           // L252-L253

3. if (IS_GROUP_MAC(pPktHdr))                            // L256-L257
   → 定义: mat.h:117 → #define IS_GROUP_MAC(Addr) ((Addr[0]) & 0x01)
   → 多播/广播包 → return NULL（不处理）

4. protoType = OS_NTOHS(get_unaligned((PUINT16)(pPktHdr + 12)))   // L260
   pLayerHdr = (pPktHdr + MAT_ETHER_HDR_LEN)                       // L261

5. [VLAN handling] if (protoType == ETH_P_VLAN) {        // L263-L266
   → protoType = OS_NTOHS(get_unaligned((PUINT16)(pPktHdr + 12 + 4)))
     → LENGTH_802_1Q = 4 (rtmp_comm.h:459)
   → pLayerHdr = (pPktHdr + MAT_VLAN_ETH_HDR_LEN)       // 18 bytes

6. for (i = 0; i < MAX_MAT_SUPPORT_PROTO_NUM; i++) {     // L269-L281
   → if (protoType == MATProtoTb[i].protocol) {          // L270
     a. pHandle = MATProtoTb[i].pHandle                   // L271
     b. if (pHandle->rx != NULL)                          // L274
        → pMacAddr = pHandle->rx(                        // L275-L277
            PD_GET_MAT_CFG_PTR(pAd->physical_dev),
            RTPKT_TO_OSPKT(pPkt), pLayerHdr, NULL)
     c. break                                             // L279
   }

7. if (pMacAddr)                                          // L283-L284
   → NdisMoveMemory(pPktHdr, pMacAddr, MAC_ADDR_LEN)
     → NdisMoveMemory: rt_linux.h:510 → memmove()

8. return NULL                                            // L286 (始终返回NULL)
```

**异常路径**:
- L247-L248: 引擎未初始化 → return NULL
- L252-L253: pPktHdr 空 → return NULL
- L256-L257: 多播/广播 → return NULL（主动放弃）
- L274: `pHandle->rx == NULL` → pMacAddr 保持 NULL
- L283-L284: 只在 pMacAddr 非空时复制 MAC 地址到包头

**关键设计注意**: 函数始终返回 NULL。MAC 地址替换通过 `NdisMoveMemory` 直接在 pPktHdr 上修改（行内修改 skb data），返回值仅作为 Linux 内核兼容标记。这是 Ralink NDIS 风格的典型特征。

### 链6: `MATPktRxNeedConvert` (L290-L330) — 决策函数

```
入口: BOOLEAN MATPktRxNeedConvert(PRTMP_ADAPTER pAd, PNET_DEV net_dev)

#ifdef CONFIG_AP_SUPPORT
  IF_DEV_CONFIG_OPMODE_ON_AP(pAd) {                    // L295
    → rtmp_comm.h:357: if (pAd->OpMode == OPMODE_AP)
    #ifdef APCLI_SUPPORT
      int i = 0;
      while (i < MAX_APCLI_NUM) {                      // L300
        → MAX_APCLI_NUM: rtmp_def.h:550 (0) / 554 (1) / 557 (2)
          → 取决于条件编译（有多值定义）
        if (StaCfg[i].ApcliInfStat.Valid == TRUE
            && net_dev == StaCfg[i].wdev.if_dev
        #ifdef A4_CONN
            && IS_APCLI_A4(&StaCfg[i]) == FALSE        // L305
        #endif
        #ifdef APCLI_AS_WDS_STA_SUPPORT
            && StaCfg[i].wdev.wds_enable == 0           // L308
        #endif
        )
          → return TRUE                                 // L312
        i++;
      }
    #endif
  }
#endif

#ifdef CONFIG_STA_SUPPORT
  #ifdef ETH_CONVERT_SUPPORT
  IF_DEV_CONFIG_OPMODE_ON_STA(pAd) {                    // L323
    → rtmp_comm.h:358: if (pAd->OpMode == OPMODE_STA)
    if (pAd->EthConvert.ECMode & ETH_CONVERT_MODE_DONGLE)  // L324
      → return TRUE                                     // L325
  }
  #endif
#endif

return FALSE                                            // L329 (默认不转换)
```

**异常路径**: 无。纯决策返回 TRUE/FALSE。所有条件分支均为上层条件编译保护。
**调用方**: `mt_data.c:373` → `RTMP_MATPktRxNeedConvert(pAd, RtmpOsPktNetDevGet(pRxPkt))`

### 链7: `MATEngineExit` (L333-L354)

```
入口: NDIS_STATUS MATEngineExit(void *device)

1. struct physical_device *ph_dev = (struct physical_device *)device    // L336

2. if (ph_dev->mat_cfg.status == MAT_ENGINE_STAT_EXITED)  // L340
   → return TRUE (防重入)

3. for (i = 0; i < MAX_MAT_SUPPORT_PROTO_NUM; i++) {      // L344-L349
   pHandle = MATProtoTb[i].pHandle
   if (pHandle->exit != NULL)
     → pHandle->exit(&ph_dev->mat_cfg)
   }

4. ph_dev->mat_cfg.status = MAT_ENGINE_STAT_EXITED       // L351
   ph_dev->mat_cfg.nodeCount = 0                         // L352
   return TRUE                                             // L353
```

**异常路径**:
- L340-L341: 已退出状态 → 提前返回 TRUE（幂等）
- L347-L348: 每个协议 handler 的 exit 被单独保护（!= NULL 检查）
- 返回值: 所有 protocol exit 返回值被**丢弃**

**调用方**: `physical_device.c:765`

### 链8: `MATEngineInit` (L357-L410)

```
入口: NDIS_STATUS MATEngineInit(void *device)

1. struct physical_device *ph_dev = (struct physical_device *)device    // L360

2. if (ph_dev->mat_cfg.status == MAT_ENGINE_STAT_INITED)  // L364
   → return TRUE (防重入)

3. for (i = 0; i < MAX_MAT_SUPPORT_PROTO_NUM; i++) {      // L368-L386
   pHandle = MATProtoTb[i].pHandle
   ASSERT(pHandle)                                         // L370
     → 定义: rt_linux.h:699-706
       → DBG时: if (!(x)) { printk + dump_stack }
       → !DBG时: 空
   if (pHandle != NULL && pHandle->init != NULL) {         // L372
     status = pHandle->init(&ph_dev->mat_cfg)              // L373
     if (status == FALSE) {                                // L375
       → MTWF_DBG ERROR "MATEngine Init Protocol (0x%x) failed!\n"
       → goto init_failed                                  // L379
     }
     → MTWF_DBG INFO "MATEngine Init Protocol (0x%04x) success!\n"  // L382-L384
   }
 }

4. OS_NdisAllocateSpinLock(&ph_dev->mat_cfg.MATDBLock)    // L388
   → rt_linux.h:374-375: spin_lock_init()

5. #ifdef MAC_REPEATER_SUPPORT                             // L389-L391
   ph_dev->mat_cfg.bMACRepeaterEn = FALSE
   #endif

6. ph_dev->mat_cfg.pPriv = (VOID *)ph_dev                  // L392
   ph_dev->mat_cfg.status = MAT_ENGINE_STAT_INITED          // L393
   return TRUE                                              // L394

init_failed:                                                // L395-L409
   for (i = 0; i < MAX_MAT_SUPPORT_PROTO_NUM; i++) {
     pHandle = MATProtoTb[i].pHandle
     if (pHandle != NULL) {
       if (pHandle->exit != NULL) {
         status = pHandle->exit(&ph_dev->mat_cfg)
         if (status == FALSE)                               // L404
           → goto init_failed (内层 goto，死循环!!)         // L405
       }
     }
   }
   return FALSE                                             // L409
```

**异常路径**:
- L364-L365: 已初始化 → 提前返回 TRUE（幂等）
- L370: `ASSERT(pHandle)` — 仅 DBG 模式打印警告，非 DBG 模式无操作
- L372: pHandle 为 NULL 或 init 为 NULL → 跳过（静默）
- L375-L379: init 失败 → MTWF_DBG + goto init_failed（回退已初始化的协议）
- **!!! L404-L405 严重问题 !!!**: `init_failed` 回退循环中，如果任何 `exit()` 返回 FALSE，goto `init_failed` 再次进入相同循环 → 如果 exit() 持续返回 FALSE，则产生**无限循环**（死循环）。这是代码缺陷。

**调用方**: `physical_device.c:719`

---

## 五、外部引用全表

### 5.1 外部全局变量

| 变量 | 类型 | 定义文件 | 行号 |
|---|---|---|---|
| `MATProtoIPHandle` | `MATProtoOps` | `cmm_mat_iparp.c` | L63 |
| `MATProtoARPHandle` | `MATProtoOps` | `cmm_mat_iparp.c` | L70 |
| `MATProtoPPPoEDisHandle` | `MATProtoOps` | `cmm_mat_pppoe.c` | L148 |
| `MATProtoPPPoESesHandle` | `MATProtoOps` | `cmm_mat_pppoe.c` | L156 |
| `MATProtoIPv6Handle` | `MATProtoOps` | `cmm_mat_ipv6.c` | L61 |
| `SNAP_802_1H[]` | `UCHAR[6]` | `cmm_data.c` | L40 |
| `SNAP_BRIDGE_TUNNEL[]` | `UCHAR[6]` | `cmm_data.c` | L41 |

### 5.2 外部函数调用

| 函数 | 来源文件 | 行号 | 实现摘要 |
|---|---|---|---|
| `os_free_mem` | `os/linux/rt_linux.c` | L3129 | `kfree(mem)` |
| `os_alloc_mem` | `os/linux/rt_linux.c` | L3051 | `kmalloc(size, GFP_ATOMIC)` |
| `GetAssociatedAPByWdev` | `common/mgmt/mgmt_entrytb.c` | L2326 | 从 wdev 找到关联 AP MAC 表项 |
| `NdisMoveMemory` | `include/os/rt_linux.h` | L510 | `memmove()` |
| `OS_NdisAllocateSpinLock` | `include/os/rt_linux.h` | L374 | `spin_lock_init()` |
| `MTWF_DBG` | `include/common/debug.h` | L413 | 条件调试日志（`mtwf_dbg_prt` 或 `printk`）|
| `get_unaligned` | `include/os/none_type.h` | L280 | `__get_unaligned(ptr, sizeof(*(ptr)))` |
| `OS_NTOHS` | `include/os/rt_linux.h` | L1013 | `ntohs()` |
| `ASSERT` | `include/os/rt_linux.h` | L699 | DBG时 `printk+dump_stack`; 非DBG时空 |

### 5.3 宏/内联函数引用

| 宏 | 定义位置 | 行号 | 用途 |
|---|---|---|---|
| `PD_GET_MAT_CFG_STATUS` | `include/hw_ctrl/physical_device_api.h` | L647 | 读 `mat_cfg.status` |
| `PD_GET_MAT_CFG_PTR` | 同上 | L645 | 取 `&mat_cfg` |
| `GET_OS_PKT_DATAPTR` | `include/os/rt_linux.h` | L931 | `skb->data` |
| `RTPKT_TO_OSPKT` | 同上 | L928 | `(struct sk_buff*)(_p)` |
| `IS_GROUP_MAC` | `include/mat.h` | L117 | `addr[0] & 0x01` |
| `IF_DEV_CONFIG_OPMODE_ON_AP` | `include/rtmp_comm.h` | L357 | `if (OpMode == OPMODE_AP)` |
| `IF_DEV_CONFIG_OPMODE_ON_STA` | 同上 | L358 | `if (OpMode == OPMODE_STA)` |
| `ENTRY_AP` | `include/rtmp_def.h` | L2121 | `0x002` |
| `ENTRY_REPEATER` | `include/rtmp_def.h` | L2131 | `(0x001 \| 0x20000)` |

---

## 六、函数指针表（ops 体系）

### `struct _MATProtoOps` 的四个实例

| 实例名 | init | tx | rx | exit | 定义文件 |
|---|---|---|---|---|---|
| `MATProtoIPHandle` | `MATProto_IP_Init` | `MATProto_IP_Tx` | `MATProto_IP_Rx` | `MATProto_IP_Exit` | `cmm_mat_iparp.c:63` |
| `MATProtoARPHandle` | `MATProto_ARP_Init` | `MATProto_ARP_Tx` | `MATProto_ARP_Rx` | `MATProto_ARP_Exit` | `cmm_mat_iparp.c:70` |
| `MATProtoPPPoEDisHandle` | `MATProto_PPPoEDis_Init` | `MATProto_PPPoEDis_Tx` | `MATProto_PPPoEDis_Rx` | `MATProto_PPPoEDis_Exit` | `cmm_mat_pppoe.c:148` |
| `MATProtoPPPoESesHandle` | `MATProto_PPPoESes_Init` | `MATProto_PPPoESes_Tx` | `MATProto_PPPoESes_Rx` | `MATProto_PPPoESes_Exit` | `cmm_mat_pppoe.c:156` |
| `MATProtoIPv6Handle` | `MATProto_IPv6_Init` | `MATProto_IPv6_Tx` | `MATProto_IPv6_Rx` | `MATProto_IPv6_Exit` | `cmm_mat_ipv6.c:61` |

### ops 调用点汇总

| 函数指针 | 在 cmm_mat.c 中被调用位置 | 调用时上下文 |
|---|---|---|
| `pHandle->tx()` | L204 (`MATEngineTxHandle`) | TX方向协议转换 |
| `pHandle->rx()` | L275 (`MATEngineRxHandle`) | RX方向MAC地址映射 |
| `pHandle->init()` | L373 (`MATEngineInit`) | 引擎初始化 |
| `pHandle->exit()` | L348 (`MATEngineExit`), L401 (`MATEngineInit init_failed`) | 引擎退出/回退 |

---

## 七、未检查返回值

| 位置 | 函数调用 | 返回值类型 | 问题 |
|---|---|---|---|
| L71 | `os_free_mem()` | `void` | 无（void） |
| L79 | `os_alloc_mem()` | `INT` (NDIS_STATUS) | **返回值被丢弃**。仅通过检查 pPtr 判断分配失败 |
| L204 | `pHandle->tx()` | `PUCHAR` | 调用方 `sta_data.c` 处才检查返回值是否为 NULL 并替换 skb |
| L275 | `pHandle->rx()` | `PUCHAR` | 返回值直接赋给 pMacAddr，后续 NdisMoveMemory 前检查了 NULL |
| L348 | `pHandle->exit()` | `NDIS_STATUS` | MATEngineExit 中**丢弃**，引擎退出不关心单个协议退出结果 |
| L373 | `pHandle->init()` | `NDIS_STATUS` | 检查了 (status == FALSE)，正确 |
| L401 | `pHandle->exit()` | `NDIS_STATUS` | init_failed 回退时检查了，但 goto 造成死循环 |

---

## 八、静默错误

| 位置 | 条件 | 行为 |
|---|---|---|
| L150-L151 | MAT 引擎未初始化 | 返回 NULL，无日志 |
| L155-L156 | 获取 pakcet data 指针失败 | 返回 NULL，无日志 |
| L256-L257 | 多播/广播包 | 返回 NULL，无日志（设计如此，不是错误） |
| L372 | pHandle == NULL 或 init == NULL | 跳过，无日志 |
| L347 | pHandle->exit == NULL | 跳过，无日志 |

---

## 九、关键变量

| 变量 | 类型 | 作用域 | 初始化行 | 说明 |
|---|---|---|---|---|
| `ZeroMac` | `UCHAR[MAC_ADDR_LEN]` | `MATEngineTxHandle` 局部 | L148 `= {0}` | 未知 entry_type 时的回退 MAC |
| `retSkb` | `PUCHAR` | `MATEngineTxHandle` 局部 | L146 `= NULL` | tx 处理结果，未匹配时返回 NULL |
| `bVLANPkt` | `BOOLEAN` | `MATEngineTxHandle` 局部 | L147 `= FALSE` | VLAN 标记 |
| `pHandle` | `struct _MATProtoOps *` | 各函数局部 | 循环赋值 | 指向当前匹配的协议 ops |
| `ph_dev->mat_cfg` | `MAT_STRUCT` | 全局/物理设备 | 在 `physical_device` 结构体内联 | MAT 引擎状态和配置 |

---

## 十、调用拓扑（谁调谁）

```
physical_device.c:719 MATEngineInit()
  ├── MATProtoTb[i].pHandle->init()      → cmm_mat_iparp.c / cmm_mat_ipv6.c / cmm_mat_pppoe.c
  └── OS_NdisAllocateSpinLock()          → spin_lock_init()

physical_device.c:765 MATEngineExit()
  └── MATProtoTb[i].pHandle->exit()      → 同一组文件

sta_data.c:1322/1398/1512 MATEngineTxHandle()
  ├── PD_GET_MAT_CFG_STATUS()            → read ph_dev->mat_cfg.status
  ├── GET_OS_PKT_DATAPTR()               → skb->data
  ├── get_unaligned()                    → 读 Ethernet Type
  ├── OS_NTOHS()                         → ntohs
  ├── (if DOT11_EHT_BE) GetAssociatedAPByWdev() → mgmt_entrytb.c
  └── pHandle->tx()                      → cmm_mat_iparp.c / cmm_mat_ipv6.c / cmm_mat_pppoe.c

mt_data.c:374/389 MATEngineRxHandle()     (via RTMP_MATEngineRxHandle wrapper)
  ├── PD_GET_MAT_CFG_STATUS()
  ├── GET_OS_PKT_DATAPTR()
  ├── IS_GROUP_MAC()
  ├── get_unaligned() / OS_NTOHS()
  ├── pHandle->rx()                      → 同一组文件
  └── NdisMoveMemory()                   → memmove() 修改 skb->data MAC

mt_data.c:373 MATPktRxNeedConvert()       (via RTMP_MATPktRxNeedConvert wrapper)
  └── 纯决策，不调用外部函数
```

---

## 十一、锁分析

| 锁对象 | 类型 | 初始化位置 | 使用位置 | 问题 |
|---|---|---|---|---|
| `ph_dev->mat_cfg.MATDBLock` | `NDIS_SPIN_LOCK` (spinlock_t) | `MATEngineInit` L388 | 本文件中仅初始化，不直接使用 | L273 和 L278 有被注释的 `OS_SEM_LOCK(&MATDBLock)`，当前处于锁定**未启用**状态 |

注意: L273-L278 中的 `OS_SEM_LOCK(&MATDBLock)` 和 `OS_SEM_UNLOCK(&MATDBLock)` 均被注释，即 `MATEngineRxHandle` 中对 MAT 数据库的访问目前**无锁保护**。

---

## 十二、内存管理

| 分配点 | 释放点 | 分配函数 | 大小 | 备注 |
|---|---|---|---|---|
| `MATDBEntryAlloc` L79 | `MATDBEntryFree` L71 | `kmalloc(size, GFP_ATOMIC)` | size 由调用方传入 | GFP_ATOMIC → 中断上下文安全 |

---

## 十三、汇总

### 调用链条数: 8
1. `MATDBEntryFree` → `os_free_mem` → `kfree`
2. `MATDBEntryAlloc` → `os_alloc_mem` → `kmalloc`
3. `dumpPkt` → `MTWF_DBG` (调试循环)
4. `MATEngineTxHandle` → `get_unaligned` + `GetAssociatedAPByWdev` + `pHandle->tx`
5. `MATEngineRxHandle` → `get_unaligned` + `IS_GROUP_MAC` + `pHandle->rx` + `NdisMoveMemory`
6. `MATPktRxNeedConvert` → 纯逻辑判断
7. `MATEngineExit` → `pHandle->exit`
8. `MATEngineInit` → `ASSERT` + `pHandle->init` + `OS_NdisAllocateSpinLock`

### 涉及文件（包括间接引用）
- 主文件: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_mat.c`
- 核心头: `include/mat.h`, `include/hw_ctrl/physical_device_api.h`, `include/rtmp_def.h`, `include/rtmp_comm.h`
- OS抽象: `include/os/rt_linux.h`, `include/os/rt_none.h`, `include/os/rt_drv.h`
- 调试: `include/common/debug.h`
- 协议实现: `common/cmm_mat_iparp.c`, `common/cmm_mat_ipv6.c`, `common/cmm_mat_pppoe.c`
- OS层: `os/linux/rt_linux.c`, `os/linux/mt_data.c`
- 调用者: `sta/sta_data.c`, `hw_ctrl/physical_device.c`
- 管理表: `common/mgmt/mgmt_entrytb.c` (GetAssociatedAPByWdev)

### 条件编译表: 10 个宏
`MAT_SUPPORT`, `CONFIG_STA_SUPPORT`, `MAC_REPEATER_SUPPORT`, `DOT11_EHT_BE`, `CONFIG_AP_SUPPORT`, `APCLI_SUPPORT`, `A4_CONN`, `APCLI_AS_WDS_STA_SUPPORT`, `ETH_CONVERT_SUPPORT`, `MEM_ALLOC_INFO_SUPPORT`

### 函数指针表: 5 个句柄 × 4 个函数 = 20 个函数指针
所有 ops 实例均在 `cmm_mat_iparp.c`, `cmm_mat_ipv6.c`, `cmm_mat_pppoe.c` 中定义。

### 未检查返回值: 4 处
- L79: `os_alloc_mem` 返回值丢弃
- L204: `pHandle->tx` 返回值调用方检查
- L348: `pHandle->exit` 返回值丢弃
- L401: `pHandle->exit` 返回值正确检查

### 静默错误: 4 个路径
引擎未初始化、空数据指针、多播包丢弃、NULL handler 跳过

### 其他模块发现
- **死循环风险 L395-L409**: `init_failed` 标签的回退循环中，`exit()` 返回 FALSE 会再次 `goto init_failed`，导致无限循环。
- **锁未启用 L273-L278**: `MATDBLock` 被注释，`MATEngineRxHandle` 访问 MAT 数据库无锁保护。
- **MATDBEntryAlloc/Free 未在本文件内部调用**: 两个函数声明在 `mat.h` 中，供其它模块使用（如协议实现文件），其 `pMatStruct` 参数未使用，仅接口兼容。
- **返回值设计 `MATEngineRxHandle`**: 始终返回 NULL，真实修改通过 `NdisMoveMemory` 直接修改 skb 内容（inline modification），这是 Ralink NDIS 遗产风格。
- **`SNAP_802_1H` 和 `SNAP_BRIDGE_TUNNEL`**: 在 `cmm_mat.c` 中仅 extern 声明，未使用（可能是预期用于更复杂的二层判断，或在 proto handler 内部使用）。
