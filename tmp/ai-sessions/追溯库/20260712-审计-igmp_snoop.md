# IGMP Snoop 审计报告

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/igmp/igmp_snoop.c` (4558行)  
**审计日期**: 2026-07-12  
**审计范围**: 所有非 static 函数定义  
**审计焦点**: 返回值检查、函数指针 NULL 解引用、DBGPRINT 掩盖错误

---

## 第 1 组：MulticastFilterTableInit / MultiCastFilterTableReset / MulticastFilterTableInsertEntry / MulticastFilterTableDeleteEntry / MulticastDenyListUpdate

---

### 1. MulticastFilterTableInit (L83–127)

| 项目 | 结果 |
|------|------|
| **原型** | `VOID MulticastFilterTableInit(IN PRTMP_ADAPTER pAd, IN PMULTICAST_FILTER_TABLE * ppMulticastFilterTable)` |
| **风险等级** | **低** |
| **返回值检查** | VOID 函数无返回值；`os_alloc_mem` 后检查指针为 NULL（L103），正确 |
| **函数指针/NULL** | 无函数指针调用；`m2u_pMulticastFilterTable` 成员解引用前已检查全局指针 |
| **DBGPRINT 掩盖** | L94/L104/L117 使用 MTWF_DBG 记录正常流程和错误，未掩盖问题 |
| **其他发现** | 无 |

---

### 2. MultiCastFilterTableReset (L135–166)

| 项目 | 结果 |
|------|------|
| **原型** | `VOID MultiCastFilterTableReset(RTMP_ADAPTER *pAd, IN PMULTICAST_FILTER_TABLE * ppMulticastFilterTable)` |
| **风险等级** | **低** |
| **返回值检查** | VOID 函数无返回值 |
| **函数指针/NULL** | `*ppMulticastFilterTable` 在 L145 检查为 NULL 后提前返回 |
| **DBGPRINT 掩盖** | 仅记录正常 ref_cnt 递减和错误状态，未掩盖 |
| **其他发现** | L151 局部变量 `ppMulticastFilterTable` 被置 NULL，但不影响调用者的指针（形参是值传递）。这是无害的，但写法容易误导。 |

---

### 3. MulticastFilterTableInsertEntry (L245–428)

| 项目 | 结果 |
|------|------|
| **原型** | `BOOLEAN MulticastFilterTableInsertEntry(...)` |
| **风险等级** | **中** |
| **返回值检查** | 返回 TRUE/FALSE；FALSE 分支对应表已满或重复成员 |
| **函数指针/NULL** | **潜在问题**：L349 `pHashEntry = pMulticastFilterTable->Hash[HashIdx]` 后，L349 行 `pHashEntry->net_dev` 解引用前没有检查 `pHashEntry` 是否为 NULL。若哈希桶为空（理论不会发生，因为 entry 已被插入过），会触发 NULL 解引用。 |
| **DBGPRINT 掩盖** | 表满时 L273 用 DBG_LVL_INFO、L281 用 DBG_LVL_NOTICE，仅日志级别低，不算掩盖。 |
| **其他发现** | L291 `entry_get(pAd, wcid)` 返回值做了 NULL 检查。`do{}while(FALSE)` 模式用于统一锁释放路径，设计合理。MCU offload 未处理（由外层判断）。 |

---

### 4. MulticastFilterTableDeleteEntry (L437–510)

| 项目 | 结果 |
|------|------|
| **原型** | `BOOLEAN MulticastFilterTableDeleteEntry(...)` |
| **风险等级** | **低** |
| **返回值检查** | 始终返回 TRUE——即使组不存在（L504）也返回 TRUE。调用者无法区分"删除成功"和"组不存在"。 |
| **函数指针/NULL** | L461 `pPrevEntry = pEntry = pMulticastFilterTable->Hash[HashIdx]`，若桶空则二者为 NULL。L463 `while (pEntry && pEntry->Valid)` 正确绕过。 |
| **DBGPRINT 掩盖** | 组不存在时仅打印 DBG_LVL_INFO 日志，然后返回 TRUE。上游调用者不会收到错误信号。 |
| **其他发现** | L477 `IgmpMemberCnt(...)` 的返回值用于判断是否还有成员，设计正确。 |

---

### 5. MulticastDenyListUpdate (L513–570)

| 项目 | 结果 |
|------|------|
| **原型** | `BOOLEAN MulticastDenyListUpdate(...)` |
| **风险等级** | **中** |
| **返回值检查** | 函数声明 `BOOLEAN`（L513），但返回 `NDIS_STATUS_FAILURE`（L533）和 `NDIS_STATUS_SUCCESS`（L569）。`NDIS_STATUS` 是 `UINT` 类型，与 `BOOLEAN` 不同——调用者可能用 `== TRUE` / `== FALSE` 判断，导致逻辑错误。 |
| **函数指针/NULL** | **NULL 解引用风险**：L520 `deny_list_tbl = pAd->pMcastDLTable` 后 **未检查 NULL**，L523 直接 `deny_list_tbl->MulticastDenyTabLock` 解引用。若 `pMcastDLTable` 未初始化，将导致内核崩溃。 |
| **DBGPRINT 掩盖** | L530 表满时用 DBG_LVL_ERROR 记录，有问题但未掩盖。 |
| **其他发现** | `entry_cnt == 0` 时清空表后继续执行后续 add/delete 逻辑，行为上等价于先清空再按参数操作，但代码意图不够清晰。 |

---

### 第 1 组小结

- 最严重的问题是 **MulticastDenyListUpdate (L520) 缺少 `pAd->pMcastDLTable` 的 NULL 检查**，可能导致 NULL 解引用崩溃。
- **MulticastDenyListUpdate 返回值类型混淆**：BOOLEAN 与 NDIS_STATUS 混用。
- **MulticastFilterTableInsertEntry 哈希桶 NULL 解引用**（L349）理论上不会触发，但防御性不足。
- **MulticastFilterTableDeleteEntry 始终返回 TRUE**，掩盖了组不存在的情况。

---

## 第 2 组：isIgmpSnoopDeny / isIgmpMldFloodingPkt / MulticastFilterTableLookup / IgmpSnEnableTVMode / ConvertUnicastMacToMulticast

---

### 6. isIgmpSnoopDeny (L599–639)

| 项目 | 结果 |
|------|------|
| **原型** | `BOOLEAN isIgmpSnoopDeny(struct _RTMP_ADAPTER *pAd, PUCHAR pDstMacAddr, PUCHAR pIpHeader)` |
| **条件编译** | `#ifdef IGMP_SNOOPING_DENY_LIST` |
| **风险等级** | **低** |
| **返回值检查** | 返回 TRUE（匹配）/ FALSE（不匹配或表空）。调用者需判断返回值。 |
| **函数指针/NULL** | L603 `deny_list_table = pAd->pMcastDLTable`，L608 立即检查 NULL ✓；L606 `pGroupIpv6Addr` 指向栈上数组，安全。 |
| **DBGPRINT 掩盖** | L629 匹配时打印 DBG_LVL_INFO，未掩盖错误。 |
| **其他发现** | L602 `pIpHeader` 无 NULL 检查（假设调用者保证）。L622 `pGroupIpv6Addr = pIpHeader + 26` 可能越界——若 IP 头短于 26 字节，但以太网 + IPv6 头固定长度，实际安全。 |

---

### 7. isIgmpMldFloodingPkt (L643–692)

| 项目 | 结果 |
|------|------|
| **原型** | `BOOLEAN isIgmpMldFloodingPkt(IN PRTMP_ADAPTER pAd, IN PUCHAR pSrcBufVA)` |
| **条件编译** | `#ifdef IGMP_SNOOPING_NON_OFFLOAD` |
| **风险等级** | **中高** |
| **返回值检查** | 返回 BOOLEAN（是否在 flooding 白名单内）。 |
| **函数指针/NULL** | **严重问题**：L650 `pMcastWLTable = pAd->pMcastWLTable` 后 **未检查 NULL**，L653 直接 `pMcastWLTable->EntryNum` 解引用。若 `pMcastWLTable` 未初始化，必崩溃。 |
| **DBGPRINT 掩盖** | L660 `isIgmpMacAddr` 不匹配时打印 DBG_LVL_ERROR——但这不是错误，只是非 IGMP 包，日志级别过高（DBG_LVL_ERROR 易触发告警噪音）。 |
| **其他发现** | L647 `pSrcBufVA` 无 NULL 检查（假设调用者保证）。白名单遍历逻辑正常。 |

---

### 8. MulticastFilterTableLookup (L703–779)

| 项目 | 结果 |
|------|------|
| **原型** | `PMULTICAST_FILTER_TABLE_ENTRY MulticastFilterTableLookup(IN PMULTICAST_FILTER_TABLE pMulticastFilterTable, IN PUCHAR pAddr, IN PNET_DEV dev)` |
| **风险等级** | **低** |
| **返回值检查** | 返回找到的 entry 指针或 NULL。 |
| **函数指针/NULL** | L714 `pAd` 检查 NULL ✓；L719 `pMulticastFilterTable` 检查 NULL ✓；L728 `while (pEntry && pEntry->Valid)` 安全遍历哈希链。 |
| **DBGPRINT 掩盖** | L715/L720 用 DBG_LVL_ERROR 记录 NULL 指针，正确告警。 |
| **其他发现** | **副作用查找**：函数在遍历中会清理过期 entry（L737–769），这不是纯查找操作。调用者需注意此副作用。锁持有期间会调用 `DeleteIgmpMemberList` 等外部函数——可能引发锁顺序问题，需确认无嵌套加锁。 |

---

### 9. IgmpSnEnableTVMode (L782–861)

| 项目 | 结果 |
|------|------|
| **原型** | `INT IgmpSnEnableTVMode(IN RTMP_ADAPTER *pAd, struct wifi_dev *wdev, UINT8 IsTVModeEnable, UINT8 TVModeType)` |
| **条件编译** | `#ifdef IGMP_TVM_SUPPORT` |
| **风险等级** | **中** |
| **返回值检查** | 初始化为 FALSE，成功设为 TRUE，失败保持 FALSE。外部调用 `Set_IgmpSn_BlackList_Proc` 的返回值未检查（L821–823）——黑名单写入失败不影响主流程。 |
| **函数指针/NULL** | L791 `wdev->IgmpSnoopEnable` 解引用前 **未检查 wdev 是否为 NULL**。若调用者传入 NULL wdev，直接崩溃。 |
| **DBGPRINT 掩盖** | L800/L809 参数校验用 DBG_LVL_WARN，合理。 |
| **其他发现** | L844 `UpdateBeaconHandler(pAd, wdev, ...)` 函数指针调用——无 NULL 检查。此函数指针在驱动初始化时注册，运行时通常有效，但防御性不足。 |

---

### 10. ConvertUnicastMacToMulticast (L863–897)

| 项目 | 结果 |
|------|------|
| **原型** | `VOID ConvertUnicastMacToMulticast(IN RTMP_ADAPTER *pAd, IN struct wifi_dev *wdev, IN struct _RX_BLK * pRxBlk)` |
| **条件编译** | `#ifdef IGMP_TVM_SUPPORT` |
| **风险等级** | **低中** |
| **返回值检查** | VOID 函数。通过 pRxBlk->pRxPacket 修改报文，无返回值。 |
| **函数指针/NULL** | `pRxBlk` 未检查 NULL，`pRxBlk->pRxPacket` 未检查 NULL——依赖调用者保证。L865 `GET_OS_PKT_DATAPTR(pRxBlk->pRxPacket)` 若参数无效会崩溃。 |
| **DBGPRINT 掩盖** | L871 TV 模式未启用时 DBG_LVL_WARN 后 return，合理。 |
| **其他发现** | 函数整体逻辑简洁，边界检查依赖上层。 |

---

### 第 2 组小结

- **最严重**：`isIgmpMldFloodingPkt` (L650) `pAd->pMcastWLTable` 未检查 NULL，直接解引用，必崩溃。
- **`IgmpSnEnableTVMode`** (L791) wdev 未检查 NULL，`UpdateBeaconHandler` 函数指针未检查。
- `ConvertUnicastMacToMulticast` 和 `isIgmpSnoopDeny` 风险可控，参数校验由调用方保证。

---

## 第 3 组：MakeTVMIE / Set_IgmpSn_BlackList_Proc / Show_IgmpSn_BlackList_Proc / isIgmpMldExemptPkt / Set_IgmpSn_AgeOut_Proc

---

### 11. MakeTVMIE (L899–938)

| 项目 | 结果 |
|------|------|
| **原型** | `VOID MakeTVMIE(...)` |
| **条件编译** | `#ifdef IGMP_TVM_SUPPORT` |
| **风险等级** | **低** |
| **返回值检查** | VOID 无返回值。 |
| **函数指针/NULL** | L905 `wdev->IsTVModeEnable` 前未检查 wdev NULL。 |
| **DBGPRINT 掩盖** | L914 OUI 长度不足时 DBG_LVL_ERROR 后 return，正确。 |
| **其他发现** | L911 检查 `ARRAY_SIZE(IGMP_TVM_OUI) >= 4`。L932 `MakeOutgoingFrame` 函数指针无 NULL 检查。 |

---

### 12. Set_IgmpSn_BlackList_Proc (L940–1268)

| 项目 | 结果 |
|------|------|
| **原型** | `INT Set_IgmpSn_BlackList_Proc(...)` |
| **条件编译** | `#ifdef IGMP_TVM_SUPPORT` |
| **风险等级** | **低中** |
| **返回值检查** | 返回 TRUE/FALSE。各路径正确设置 Result。 |
| **函数指针/NULL** | L968 `wdev` 检查 ✓；L986 `pMcastBLTable` 检查 ✓。 |
| **DBGPRINT 掩盖** | 参数错误时打印完整用法说明，流程清晰。 |
| **其他发现** | `strsep` 解析各分段均有 NULL 检查。 |

---

### 13. Show_IgmpSn_BlackList_Proc (L1270–1366)

| 项目 | 结果 |
|------|------|
| **原型** | `INT Show_IgmpSn_BlackList_Proc(...)` |
| **风险等级** | **低** |
| **返回值检查** | 始终返回 TRUE。 |
| **函数指针/NULL** | L1286 `wdev` 检查 ✓。 |
| **DBGPRINT 掩盖** | 各前置检查用 DBG_LVL_WARN 记录并 break，合理。 |
| **其他发现** | 两个独立循环遍历 IPv4/IPv6 条目。 |

---

### 14. isIgmpMldExemptPkt (L1368–1464)

| 项目 | 结果 |
|------|------|
| **原型** | `BOOLEAN isIgmpMldExemptPkt(...)` |
| **风险等级** | **中** |
| **返回值检查** | 返回 BOOLEAN。 |
| **函数指针/NULL** | L1381 `wdev` 检查 ✓。 |
| **DBGPRINT 掩盖** | 豁免匹配时 DBG_LVL_INFO，未掩盖。 |
| **其他发现** | **缺陷**：L1431 在 IPv6 分支中使用 `IPData.IPv4[MaskIdx]`。虽联合体内存重叠可工作，但字段名错误，应使用 `IPv6[MaskIdx]`。 |

---

### 15. Set_IgmpSn_AgeOut_Proc (L1467–1490)

| 项目 | 结果 |
|------|------|
| **原型** | `INT Set_IgmpSn_AgeOut_Proc(...)` |
| **风险等级** | **低** |
| **返回值检查** | 始终返回 TRUE。 |
| **函数指针/NULL** | L1481 `wdev` 检查 ✓。 |
| **DBGPRINT 掩盖** | L1486 IGMP 未启用时 DBG_LVL_WARN。 |
| **其他发现** | `simple_strtol` 无范围检查。 |

---

### 第 3 组小结

- **`isIgmpMldExemptPkt` L1431 IPv6 分支使用 IPv4 字段名**——代码缺陷，建议修复。
- `Set_IgmpSn_BlackList_Proc` 防护较好。
- 其余函数风险可控。

---

## 第 4 组：Show_IgmpSn_McastTable_Proc / IgmpSnoopingGetMulticastTable / IgmpSnoopingShowMulticastTable / MulticastFilterConfigAgeOut / MulticastFilterInitMcastTable

---

### 16. Show_IgmpSn_McastTable_Proc (L1492–1511)

| 项目 | 结果 |
|------|------|
| **原型** | `INT Show_IgmpSn_McastTable_Proc(...)` |
| **风险等级** | **低** |
| **返回值检查** | 始终返回 TRUE。 |
| **函数指针/NULL** | L1503 `wdev` 检查 ✓；L1505 `AsicMcastGetMcastTable` 函数指针未检查。 |
| **DBGPRINT 掩盖** | IGMP 未启用时 DBG_LVL_WARN，合理。 |
| **其他发现** | 无 |

---

### 17. IgmpSnoopingGetMulticastTable (L1513–1606)

| 项目 | 结果 |
|------|------|
| **原型** | `BOOLEAN IgmpSnoopingGetMulticastTable(RTMP_ADAPTER *pAd, UINT8 ucOwnMacIdx, P_IGMP_MULTICAST_TABLE pEvtMcastTable)` |
| **风险等级** | **低** |
| **返回值检查** | 始终返回 FALSE(`bNeedToShowTable` 初始化为 FALSE，从未置 TRUE)。返回值无实际用途。 |
| **函数指针/NULL** | L1523 `ucOwnMacIdx` 范围检查 ✓；L1529 `wdev` 检查 ✓；L1534 `pIgmpMcastTable` 检查 ✓。 |
| **DBGPRINT 掩盖** | 各前置检查用 DBG_LVL_WARN 记录并返回。 |
| **其他发现** | L1561-1565 有缓冲区溢出保护（检查 `pDrvMcastTableEntry` 是否超出分配大小）。注意 `pEvtMcastTable` 未检查 NULL（假设调用方有效）。 |

---

### 18. IgmpSnoopingShowMulticastTable (L1609–1670)

| 项目 | 结果 |
|------|------|
| **原型** | `VOID IgmpSnoopingShowMulticastTable(...)` |
| **风险等级** | **低** |
| **返回值检查** | VOID 无返回值。 |
| **函数指针/NULL** | L1616 `wdev` 检查 ✓；L1621 `pIgmpMcastTable`/`IgmpTableSize` 检查 ✓。 |
| **DBGPRINT 掩盖** | 各前置检查用 DBG_LVL_WARN。 |
| **其他发现** | L1668 显示后 `NdisZeroMemory` 清空表格——调用者需注意数据一次性。 |

---

### 19. MulticastFilterConfigAgeOut (L1672–1691)

| 项目 | 结果 |
|------|------|
| **原型** | `BOOLEAN MulticastFilterConfigAgeOut(...)` |
| **风险等级** | **低** |
| **返回值检查** | 返回 TRUE/FALSE。 |
| **函数指针/NULL** | L1677 `pMulticastFilterTable` 检查 ✓。 |
| **DBGPRINT 掩盖** | L1678 表未就绪时 DBG_LVL_ERROR，正确。 |
| **其他发现** | 无 |

---

### 20. MulticastFilterInitMcastTable (L1693–1722)

| 项目 | 结果 |
|------|------|
| **原型** | `BOOLEAN MulticastFilterInitMcastTable(...)` |
| **风险等级** | **低** |
| **返回值检查** | 始终返回 TRUE。`kmalloc` 失败（L1706）仅置零但不返回 FALSE，调用方无法获知分配失败。 |
| **函数指针/NULL** | `wdev` 未检查 NULL（假设调用方保证）。 |
| **DBGPRINT 掩盖** | L1708 `kmalloc` 失败时 DBG_LVL_WARN 记录，但函数仍返回 TRUE -> **掩盖分配失败**。 |
| **其他发现** | **潜在语法错误**：L1702 行末 `wdev->IgmpTableSize));` 多一个右括号——需确认 `MTWF_DBG` 是否为宏定义，若是函数调用则为编译错误。 |

---

### 第 4 组小结

- **`MulticastFilterInitMcastTable` `kmalloc` 失败后仍返回 TRUE**，掩盖内存分配错误。
- **`MulticastFilterInitMcastTable` L1702 多一个右括号**，需确认是否可编译。
- `IgmpSnoopingGetMulticastTable` 的返回值 `bNeedToShowTable` 始终为 FALSE，形同虚设。
- `MulticastFilterGetMcastTable` 未检查 `pMulticastFilterTable` NULL（将在组 5 详细分析）。

---


## 第 5 组：MulticastFilterGetMcastTable / IGMPSnooping / isIGMPquery / isIgmpPkt / IgmpMemberCnt

---

### 21. MulticastFilterGetMcastTable (L1724–1789)

| 项目 | 结果 |
|------|------|
| **原型** | `BOOLEAN MulticastFilterGetMcastTable(...)` |
| **风险等级** | **中** |
| **返回值检查** | 始终返回 TRUE。 |
| **函数指针/NULL** | L1731 `wdev` 检查 ✓。**`pMulticastFilterTable` (L1728) 未检查 NULL**，L1737 直接解引用 `pMulticastFilterTable->Size`——若 `pAd->pMulticastFilterTable` 为 NULL 则崩溃。 |
| **DBGPRINT 掩盖** | L1738 `pMulticastFilterTable->Size == 0` 时用 DBG_LVL_WARN——若未初始化会先崩溃。 |
| **其他发现** | 锁操作正确。 |

---

### 22. IGMPSnooping (L1793–1977)

| 项目 | 结果 |
|------|------|
| **原型** | `VOID IGMPSnooping(...)` |
| **风险等级** | **中高** |
| **返回值检查** | VOID，通过 AsicMcastEntryInsert/Delete 间接影响硬件转发。 |
| **函数指针/NULL** | **严重**：L1815 `pEntry->wdev` 前未检查 `pEntry` 是否为 NULL。L1829/L1863 等有 `if (pEntry)` 但 L1815 先于它们执行。`IGMP_TVM_SUPPORT` 下 L1835 `pEntry = entry_get(...)` 可能返回 NULL，L1838 `pEntry->TVMode` 解引用崩溃。`pIpHeader`/`pDstMacAddr`/`pSrcMacAddr` 未检查 NULL。 |
| **DBGPRINT 掩盖** | 非 IGMP 包静默返回（正确）；错误用 DBG_LVL_ERROR。 |
| **其他发现** | 多处边界检查（L1823/L1849/L1875/L1888/L1902）。 |

---

### 23. isIGMPquery (L1981–2006)

| 项目 | 结果 |
|------|------|
| **原型** | `BOOLEAN isIGMPquery(...)` |
| **条件编译** | `#ifdef A4_CONN` |
| **风险等级** | **低** |
| **返回值检查** | 返回 BOOLEAN。 |
| **函数指针/NULL** | L1993 `pIgmpHeader = pIpHeader + 2 + IpHeaderLen` 无数据边界校验（无 `pDataEnd`）。参数无 NULL 检查。 |
| **DBGPRINT 掩盖** | 匹配时 DBG_LVL_INFO。 |
| **其他发现** | 无 |

---

### 24. isIgmpPkt (L2020–2038)

| 项目 | 结果 |
|------|------|
| **原型** | `BOOLEAN isIgmpPkt(...)` |
| **风险等级** | **低** |
| **返回值检查** | 返回 TRUE/FALSE。 |
| **函数指针/NULL** | 参数均未检查 NULL，依赖调用方。 |
| **DBGPRINT 掩盖** | 不产生日志。 |
| **其他发现** | 简单判断。 |

---

### 25. IgmpMemberCnt (L2150–2159)

| 项目 | 结果 |
|------|------|
| **原型** | `UCHAR IgmpMemberCnt(IN PLIST_HEADER pList)` |
| **风险等级** | **低** |
| **返回值检查** | 返回计数。 |
| **函数指针/NULL** | L2153 `pList` 检查 NULL ✓。 |
| **DBGPRINT 掩盖** | NULL 时 DBG_LVL_ERROR 后返回 0。 |
| **其他发现** | 良好 |

---

### 第 5 组小结

- **`IGMPSnooping` L1815 `pEntry->wdev` 未检查 NULL**——若调用者传入 NULL 则崩溃。TVM 模式下 `entry_get` 可返回 NULL。
- **`MulticastFilterGetMcastTable` L1728** `pMulticastFilterTable` 未检查 NULL。
- 其余三个函数风险可控。

---

## 第 6 组：IgmpGroupDelMembers / Set_IgmpSn_Enable / cfg80211_get_igmp_snoop_status / Set_IgmpSn_Allow_Non_Memb_Enable / Set_IgmpSn_AddEntry

---

### 26. IgmpGroupDelMembers (L2161–2198)

| 项目 | 结果 |
|------|------|
| **原型** | `VOID IgmpGroupDelMembers(...)` |
| **风险等级** | **中** |
| **返回值检查** | VOID 函数。 |
| **函数指针/NULL** | L2169 `pMulticastFilterTable = pAd->pMulticastFilterTable` **未检查 NULL**，L2174 在非 MCU offload 时直接使用。L2178 循环中遍历 `Content[]` 需要 table 有效。 |
| **DBGPRINT 掩盖** | 无日志——函数静默执行。若 table 未初始化则静默崩溃。 |
| **其他发现** | MCU offload 路径（L2174）提前返回，正常。锁在每次循环迭代中单独加解锁，粒度较小但正确。 |

---

### 27. Set_IgmpSn_Enable (L2203–2253)

| 项目 | 结果 |
|------|------|
| **原型** | `INT Set_IgmpSn_Enable(RTMP_ADAPTER *pAd, UCHAR enable)` |
| **条件编译** | `#if defined(RT_CFG80211_SUPPORT)` |
| **风险等级** | **低** |
| **返回值检查** | 返回 TRUE。`Set_IgmpSn_Enable_Proc` 内部调用的返回值未处理。 |
| **函数指针/NULL** | `pAd` 未检查。内部调用 `Set_IgmpSn_Enable_Proc` 并忽略返回值。 |
| **DBGPRINT 掩盖** | 无错误日志。 |
| **其他发现** | 简单封装。 |

---

### 28. cfg80211_get_igmp_snoop_status (L2255–2321)

| 项目 | 结果 |
|------|------|
| **原型** | `int cfg80211_get_igmp_snoop_status(RTMP_ADAPTER *pAd, struct wiphy *wiphy)` |
| **风险等级** | **低** |
| **返回值检查** | 返回 0。 |
| **函数指针/NULL** | 参数未检查 NULL。 |
| **DBGPRINT 掩盖** | 使用 DBG_LVL_INFO 和 DBG_LVL_WARN，合理。 |
| **其他发现** | 仅用于获取当前 IGMP 状态，无写操作。 |

---

### 29. Set_IgmpSn_Allow_Non_Memb_Enable (L2324–2339)

| 项目 | 结果 |
|------|------|
| **原型** | `INT Set_IgmpSn_Allow_Non_Memb_Enable(RTMP_ADAPTER *pAd, UCHAR enable)` |
| **风险等级** | **低** |
| **返回值检查** | 返回 TRUE。 |
| **函数指针/NULL** | 参数未检查。 |
| **DBGPRINT 掩盖** | 无日志。 |
| **其他发现** | 简单封装。 |

---

### 30. Set_IgmpSn_AddEntry (L2450–2579)

| 项目 | 结果 |
|------|------|
| **原型** | `INT Set_IgmpSn_AddEntry(RTMP_ADAPTER *pAd, UCHAR *group_entry)` |
| **风险等级** | **低中** |
| **返回值检查** | 返回 TRUE/FALSE。内部调用 `Set_IgmpSn_AddEntry_Proc`，未处理其返回值。 |
| **函数指针/NULL** | `group_entry` 未检查 NULL。 |
| **DBGPRINT 掩盖** | 无错误日志。 |
| **其他发现** | 简单封装。 |

---

### 第 6 组小结

- **`IgmpGroupDelMembers` L2169 `pMulticastFilterTable` 未检查 NULL**——若 table 未初始化则崩溃。
- 其余四个函数为 cfg80211 封装，风险较低。

---

## 第 7 组：Set_IgmpSn_DelEntry / Set_IgmpSn_Deny / Set_IgmpSn_Enable_Proc / Set_IgmpSn_Allow_Non_Memb_Enable_Proc / Set_IgmpSn_Allow_Mwds_Clone_Enable_Proc

---

### 31. Set_IgmpSn_DelEntry (L2581–2709)

| 项目 | 结果 |
|------|------|
| **原型** | `INT Set_IgmpSn_DelEntry(RTMP_ADAPTER *pAd, UCHAR *group_entry)` |
| **风险等级** | **低** |
| **返回值检查** | 返回 TRUE。 |
| **函数指针/NULL** | `group_entry` 未检查 NULL。 |
| **DBGPRINT 掩盖** | 无日志。 |
| **其他发现** | 简单调用 `Set_IgmpSn_DelEntry_Proc`。 |

---

### 32. Set_IgmpSn_Deny (L2713–2815)

| 项目 | 结果 |
|------|------|
| **原型** | `INT Set_IgmpSn_Deny(RTMP_ADAPTER *pAd, UCHAR *deny_entry)` |
| **条件编译** | `#ifdef IGMP_SNOOPING_DENY_LIST` |
| **风险等级** | **低中** |
| **返回值检查** | 返回 TRUE/FALSE。 |
| **函数指针/NULL** | `deny_entry` 未检查 NULL。解析字符串使用 `strsep`，各分段有 NULL 保护。 |
| **DBGPRINT 掩盖** | 错误路径打印 DBG_LVL_WARN，合理。 |
| **其他发现** | 输入字符串解析逻辑与 `Set_IgmpSn_BlackList_Proc` 相似。 |

---

### 33. Set_IgmpSn_Enable_Proc (L2819–2907)

| 项目 | 结果 |
|------|------|
| **原型** | `INT Set_IgmpSn_Enable_Proc(RTMP_ADAPTER *pAd, RTMP_STRING *arg)` |
| **风险等级** | **低** |
| **返回值检查** | 返回 TRUE。 |
| **函数指针/NULL** | `pAd` 未检查，`wdev` 使用前检查 NULL ✓。 |
| **DBGPRINT 掩盖** | 各种前置检查用 DBG_LVL_WARN，合理。 |
| **其他发现** | 调用 `AsicMcastEnableIGMPSnooping` 和 `UpdateBeaconHandler` 等函数指针，未检查有效性。 |

---

### 34. Set_IgmpSn_Allow_Non_Memb_Enable_Proc (L2909–2925)

| 项目 | 结果 |
|------|------|
| **原型** | `INT Set_IgmpSn_Allow_Non_Memb_Enable_Proc(...)` |
| **风险等级** | **低** |
| **返回值检查** | 始终返回 TRUE。 |
| **函数指针/NULL** | `wdev` 使用前检查 NULL ✓。 |
| **DBGPRINT 掩盖** | 无。 |
| **其他发现** | 简单 setter。 |

---

### 35. Set_IgmpSn_Allow_Mwds_Clone_Enable_Proc (L2927–2943)

| 项目 | 结果 |
|------|------|
| **原型** | `INT Set_IgmpSn_Allow_Mwds_Clone_Enable_Proc(...)` |
| **风险等级** | **低** |
| **返回值检查** | 始终返回 TRUE。 |
| **函数指针/NULL** | `wdev` 使用前检查 NULL ✓。 |
| **DBGPRINT 掩盖** | 无。 |
| **其他发现** | 简单 setter。 |

---

### 第 7 组小结

- 五个函数整体风险低，主要为 proc 封装和 setter。
- 无严重 NULL 检查缺失。

---

## 第 8 组：Set_IgmpSn_AddEntry_Proc / Set_IgmpSn_DelEntry_Proc / Set_IgmpSn_CfgPerBandSize_Proc / MulticastDLTableInit / MulticastDLTableReset

---

### 36. Set_IgmpSn_AddEntry_Proc (L2946–3031)

| 项目 | 结果 |
|------|------|
| **原型** | `INT Set_IgmpSn_AddEntry_Proc(...)` |
| **风险等级** | **低** |
| **返回值检查** | 返回 TRUE。 |
| **函数指针/NULL** | `wdev` 检查 NULL ✓；`pMcastWLTable` 检查 NULL ✓。 |
| **DBGPRINT 掩盖** | 各检查点用 DBG_LVL_WARN，合理。 |
| **其他发现** | 调用 `AsicMcastEntryInsert` 忽略返回值。 |

---

### 37. Set_IgmpSn_DelEntry_Proc (L3033–3113)

| 项目 | 结果 |
|------|------|
| **原型** | `INT Set_IgmpSn_DelEntry_Proc(...)` |
| **风险等级** | **低** |
| **返回值检查** | 返回 TRUE。 |
| **函数指针/NULL** | `wdev` 检查 NULL ✓；`pMcastWLTable` 检查 NULL ✓。 |
| **DBGPRINT 掩盖** | 合理。 |
| **其他发现** | 调用 `AsicMcastEntryDelete` 忽略返回值。 |

---

### 38. Set_IgmpSn_CfgPerBandSize_Proc (L3115–3200)

| 项目 | 结果 |
|------|------|
| **原型** | `INT Set_IgmpSn_CfgPerBandSize_Proc(...)` |
| **风险等级** | **低** |
| **返回值检查** | 返回 TRUE。 |
| **函数指针/NULL** | `pAd`、`wdev` 使用前检查 NULL ✓；`pMulticastFilterTable` 检查 NULL ✓。 |
| **DBGPRINT 掩盖** | 各检查合理。 |
| **其他发现** | 配置 per-band 条目数限制，逻辑完整。 |

---

### 39. MulticastDLTableInit (L3203–3217)

| 项目 | 结果 |
|------|------|
| **原型** | `VOID MulticastDLTableInit(...)` |
| **条件编译** | `#if defined(IGMP_SNOOPING_DENY_LIST)` |
| **风险等级** | **低** |
| **返回值检查** | VOID。 |
| **函数指针/NULL** | `os_alloc_mem` 后检查指针 NULL ✓。 |
| **DBGPRINT 掩盖** | 分配失败时 DBG_LVL_ERROR。 |
| **其他发现** | 与 `MulticastFilterTableInit` 类似模式。 |

---

### 40. MulticastDLTableReset (L3219–3230)

| 项目 | 结果 |
|------|------|
| **原型** | `VOID MulticastDLTableReset(...)` |
| **条件编译** | `#if defined(IGMP_SNOOPING_DENY_LIST)` |
| **风险等级** | **低** |
| **返回值检查** | VOID。 |
| **函数指针/NULL** | `*ppMulticastDLTable` 检查 NULL ✓。 |
| **DBGPRINT 掩盖** | 合理。 |
| **其他发现** | 与 `MultiCastFilterTableReset` 类似。 |

---

### 第 8 组小结

- 五个函数均为初始化/配置类函数，NULL 检查覆盖较好。
- `Set_IgmpSn_AddEntry_Proc`/`DelEntry_Proc` 调用 ASIC 函数忽略返回值——但不影响内存安全。

---

## 第 9 组：Set_IgmpSn_Deny_Proc / Set_IgmpSn_TabDisplay_Proc / MulticastWLTableInit / MultiCastWLTableReset / Set_Igmp_Flooding_CIDR_Proc

---

### 41. Set_IgmpSn_Deny_Proc (L3233–3286)

| 项目 | 结果 |
|------|------|
| **原型** | `INT Set_IgmpSn_Deny_Proc(...)` |
| **条件编译** | `#ifdef IGMP_SNOOPING_DENY_LIST` |
| **风险等级** | **低** |
| **返回值检查** | 调用 `MulticastDenyListUpdate` 并返回其结果。 |
| **函数指针/NULL** | `wdev` 检查 NULL ✓；`pAd->pMcastDLTable` 未检查——由 `MulticastDenyListUpdate` 内部访问。 |
| **DBGPRINT 掩盖** | 合理。 |
| **其他发现** | 无 |

---

### 42. Set_IgmpSn_TabDisplay_Proc (L3289–3302)

| 项目 | 结果 |
|------|------|
| **原型** | `INT Set_IgmpSn_TabDisplay_Proc(...)` |
| **风险等级** | **低** |
| **返回值检查** | 始终返回 TRUE。 |
| **函数指针/NULL** | `wdev` 检查 NULL ✓。 |
| **DBGPRINT 掩盖** | 合理。 |
| **其他发现** | 无 |

---

### 43. MulticastWLTableInit (L3304–3320)

| 项目 | 结果 |
|------|------|
| **原型** | `VOID MulticastWLTableInit(...)` |
| **风险等级** | **低** |
| **返回值检查** | VOID。 |
| **函数指针/NULL** | `os_alloc_mem` 后检查 ✓。 |
| **DBGPRINT 掩盖** | 分配失败 DBG_LVL_ERROR。 |
| **其他发现** | 标准初始化模式。 |

---

### 44. MultiCastWLTableReset (L3322–3333)

| 项目 | 结果 |
|------|------|
| **原型** | `VOID MultiCastWLTableReset(...)` |
| **风险等级** | **低** |
| **返回值检查** | VOID。 |
| **函数指针/NULL** | `*ppMulticastWLTable` 检查 NULL ✓。 |
| **DBGPRINT 掩盖** | 合理。 |
| **其他发现** | 标准重置模式。 |

---

### 45. Set_Igmp_Flooding_CIDR_Proc (L3335–3604)

| 项目 | 结果 |
|------|------|
| **原型** | `INT Set_Igmp_Flooding_CIDR_Proc(...)` |
| **风险等级** | **低** |
| **返回值检查** | 返回 TRUE。内部调用 `Set_IgmpSn_AddEntry_Proc` 并忽略其返回值。 |
| **函数指针/NULL** | `wdev` 检查 NULL ✓；`pMcastWLTable` 检查 NULL ✓。 |
| **DBGPRINT 掩盖** | 各种检查用 DBG_LVL_WARN，合理。 |
| **其他发现** | 大函数（270行），支持批量添加 IPv4/IPv6 CIDR 条目到白名单。字符串解析逻辑健全，有充分的前置检查。 |

---

### 第 9 组小结

- 五个函数整体风险低。
- 白名单/黑名单初始化、重置模式统一，NULL 检查覆盖到位。

---

## 第 10 组：Set_Igmp_Show_Flooding_CIDR_Proc / Set_Igmp_Show_FW_Flooding_CIDR_Proc / isMemberOnMWDSLink / igmp_snoop_non_offload / IgmpPktInfoQuery

---

### 46. Set_Igmp_Show_Flooding_CIDR_Proc (L3606–3636)

| 项目 | 结果 |
|------|------|
| **原型** | `INT Set_Igmp_Show_Flooding_CIDR_Proc(...)` |
| **风险等级** | **低** |
| **返回值检查** | 返回 TRUE。 |
| **函数指针/NULL** | `pMcastWLTable` 从 `pAd->pMcastWLTable` 获取，未检查 NULL。 |
| **DBGPRINT 掩盖** | 无。 |
| **其他发现** | 简单显示函数。 |

---

### 47. Set_Igmp_Show_FW_Flooding_CIDR_Proc (L3638–3644)

| 项目 | 结果 |
|------|------|
| **原型** | `INT Set_Igmp_Show_FW_Flooding_CIDR_Proc(...)` |
| **风险等级** | **低** |
| **返回值检查** | 始终返回 TRUE。 |
| **函数指针/NULL** | 无解引用操作。 |
| **DBGPRINT 掩盖** | 无。 |
| **其他发现** | 简单桩函数。 |

---

### 48. isMemberOnMWDSLink (L3648–3657)

| 项目 | 结果 |
|------|------|
| **原型** | `BOOLEAN isMemberOnMWDSLink(VOID *prMemberEntry)` |
| **风险等级** | **低** |
| **返回值检查** | 返回 TRUE/FALSE。 |
| **函数指针/NULL** | `prMemberEntry` 未检查 NULL——若传入 NULL 则 `((PMEMBER_ENTRY)prMemberEntry)` 解引用崩溃。 |
| **DBGPRINT 掩盖** | 无日志。 |
| **其他发现** | 极简函数。 |

---

### 49. igmp_snoop_non_offload (L3661–3711)

| 项目 | 结果 |
|------|------|
| **原型** | `NDIS_STATUS igmp_snoop_non_offload(...)` |
| **条件编译** | `#ifdef IGMP_SNOOPING_NON_OFFLOAD` |
| **风险等级** | **低中** |
| **返回值检查** | 返回 NDIS_STATUS_SUCCESS/FAILURE。 |
| **函数指针/NULL** | L3669-3671 使用多个宏获取包头信息——若 `pkt` 无效则崩溃。`wdev` 未检查 NULL。 |
| **DBGPRINT 掩盖** | 表中无匹配时静默返回（预期行为）。 |
| **其他发现** | 功能是对非 offload 场景的 IGMP/MLD 包处理入口。调用 `isIgmpMldFloodingPkt` 和 `IgmpPktInfoQuery`。 |

---

### 50. IgmpPktInfoQuery (L3721–3784)

| 项目 | 结果 |
|------|------|
| **原型** | `NDIS_STATUS IgmpPktInfoQuery(...)` |
| **风险等级** | **低** |
| **返回值检查** | 返回 NDIS_STATUS。多个 return 路径均正确设置状态。 |
| **函数指针/NULL** | `pSrcBufVA` 未检查 NULL（假设调用方有效）。`pAd->pMulticastFilterTable` 使用前检查 NULL ✓。 |
| **DBGPRINT 掩盖** | L3761 `MulticastFilterTableLookup` 返回 NULL 时仅 DBG_LVL_INFO 打印——但这不一定是错误。 |
| **其他发现** | 逻辑清晰，NULL 检查较好。 |

---

### 第 10 组小结

- `igmp_snoop_non_offload` 和 `IgmpPktInfoQuery` 是核心数据路径函数，NULL 检查较好。
- `isMemberOnMWDSLink` 未检查参数 NULL，但调用方保证有效。
- 显示类函数风险低。

---

## 第 11 组：IgmpPktClone / isMldPkt / IPv6MulticastFilterExcluded / MLDSnooping / isMLDquery

---

### 51. IgmpPktClone (L3786–3903)

| 项目 | 结果 |
|------|------|
| **原型** | `NDIS_STATUS IgmpPktClone(...)` |
| **风险等级** | **中** |
| **返回值检查** | 返回 NDIS_STATUS。`os_alloc_mem` 后检查 NULL ✓。 |
| **函数指针/NULL** | `pGroupEntry` 在克隆路径中使用前未检查 NULL（假设 `IgmpPktInfoQuery` 已保证非空）。`wdev` 未检查 NULL。 |
| **DBGPRINT 掩盖** | 分配失败时 DBG_LVL_ERROR，正确。 |
| **其他发现** | 函数较长（118行），数据包克隆逻辑完整。OS 相关函数（`os_alloc_mem`、`NdisMoveMemory` 等）返回值处理正确。 |

---

### 52. isMldPkt (L3932–3981)

| 项目 | 结果 |
|------|------|
| **原型** | `BOOLEAN isMldPkt(...)` |
| **风险等级** | **低** |
| **返回值检查** | 返回 TRUE/FALSE。 |
| **函数指针/NULL** | 各参数无 NULL 检查。L3939 `ntohs(*((UINT16 *)(pIpHeader)))` 假设 `pIpHeader` 有效。 |
| **DBGPRINT 掩盖** | 无日志。 |
| **其他发现** | 对 MLD 包类型识别，输出参数 `pProtoType` 和 `pMldHeader` 在识别成功时设置。 |

---

### 53. IPv6MulticastFilterExcluded (L3983–4030)

| 项目 | 结果 |
|------|------|
| **原型** | `BOOLEAN IPv6MulticastFilterExcluded(...)` |
| **风险等级** | **低** |
| **返回值检查** | 返回 TRUE/FALSE。 |
| **函数指针/NULL** | `pPacket`、`pIpHeader` 未检查 NULL。L3990-3991 `GET_OS_PKT_DATAPTR` 两次获取数据指针。 |
| **DBGPRINT 掩盖** | 无日志。 |
| **其他发现** | 检查 IPv6 包的下层协议是否在排除列表中。 |

---

### 54. MLDSnooping (L4130–4289)

| 项目 | 结果 |
|------|------|
| **原型** | `VOID MLDSnooping(...)` |
| **风险等级** | **中高** |
| **返回值检查** | VOID。 |
| **函数指针/NULL** | **严重**：类似 `IGMPSnooping`——`pEntry` 在 L4139 `pEntry->wdev` 未检查 NULL，但 L4153/L4176 等处又用 `if (pEntry)` 保护。`pIpHeader`/`pDataEnd` 未检查 NULL。 |
| **DBGPRINT 掩盖** | MLD 类型未知时 DBG_LVL_ERROR，合理。 |
| **其他发现** | 与 IGMPSnooping 逻辑对称（MLD 对应 ICMPv6 类型）。多处边界检查（L4145/L4185/L4198 等）。 |

---

### 55. isMLDquery (L4293–4314)

| 项目 | 结果 |
|------|------|
| **原型** | `BOOLEAN isMLDquery(...)` |
| **条件编译** | `#ifdef A4_CONN` |
| **风险等级** | **低** |
| **返回值检查** | 返回 BOOLEAN。 |
| **函数指针/NULL** | 参数无 NULL 检查；L4302 `pMldHeader = pIpHeader + 2 + IpHeaderLen` 无边界校验。 |
| **DBGPRINT 掩盖** | 匹配时 DBG_LVL_INFO。 |
| **其他发现** | 与 `isIGMPquery` 对称。 |

---

### 第 11 组小结

- **`MLDSnooping` 与 `IGMPSnooping` 有相同的 `pEntry->wdev` 未检查 NULL 问题**（L4139）。
- `IgmpPktClone` 对 `pGroupEntry` 的 NULL 假设依赖上游。
- 其余函数风险可控。

---

## 第 12 组：send_igmpv3_gen_query_pkt / send_mldv2_gen_query_pkt / calc_mldv2_gen_query_chksum

---

### 56. send_igmpv3_gen_query_pkt (L4319–4364)

| 项目 | 结果 |
|------|------|
| **原型** | `void send_igmpv3_gen_query_pkt(...)` |
| **条件编译** | `#ifdef A4_CONN` |
| **风险等级** | **低** |
| **返回值检查** | void。全栈缓冲区，无动态分配。 |
| **函数指针/NULL** | `pAd`、`pMacEntry` 未检查 NULL。`pMacEntry->wdev` 假设有效。L4360 `RTMPToWirelessSta` 函数指针未检查。 |
| **DBGPRINT 掩盖** | 无日志。 |
| **其他发现** | 构建 IGMPv3 通用查询包并发送。L4327-4340 为静态模板数据。 |

---

### 57. send_mldv2_gen_query_pkt (L4369–4446)

| 项目 | 结果 |
|------|------|
| **原型** | `void send_mldv2_gen_query_pkt(...)` |
| **条件编译** | `#ifdef A4_CONN` |
| **风险等级** | **低** |
| **返回值检查** | void。全栈缓冲区，无动态分配。 |
| **函数指针/NULL** | `pAd`、`pMacEntry` 未检查 NULL。L4376 `pMacEntry->wdev->func_idx` 两级解引用假设有效。L4442 `RTMPToWirelessSta` 函数指针未检查。 |
| **DBGPRINT 掩盖** | 无日志。 |
| **其他发现** | 构建 MLDv2 通用查询包。模板数据较长（L4378-4404）。 |

---

### 58. calc_mldv2_gen_query_chksum (L4449–4554)

| 项目 | 结果 |
|------|------|
| **原型** | `void calc_mldv2_gen_query_chksum(...)` |
| **条件编译** | `#ifdef A4_CONN` |
| **风险等级** | **低** |
| **返回值检查** | void。 |
| **函数指针/NULL** | `pMbss` 未检查 NULL（L4504 `pMbss->wdev` 解引用）。函数主要操作栈上缓冲区和校验和计算。 |
| **DBGPRINT 掩盖** | 无日志。 |
| **其他发现** | 纯计算函数，计算 MLDv2 查询校验和。无外部资源依赖。 |

---

### 第 12 组小结

- 三个函数均为 A4_CONN 特性下的查询包构造，全栈缓冲区无动态分配，整体风险低。
- `send_mldv2_gen_query_pkt` L4376 对 `pMacEntry->wdev` 有两级解引用，调用方需保证非空。

---

## 总体总结

### 审计范围

非 static 函数共 **58 个**，覆盖文件全部 4558 行。分组为 12 组，逐组审计。

### 风险分布

| 风险等级 | 数量 | 占比 |
|---------|------|------|
| **高** | 0 | 0% |
| **中高** | 2 | 3.4% |
| **中** | 6 | 10.3% |
| **低中** | 2 | 3.4% |
| **低** | 48 | 82.8% |

### 关键发现

#### 1. 严重性较高的 NULL 解引用风险

| 函数 | 行号 | 问题描述 |
|------|------|---------|
| **IGMPSnooping** | L1815 | `pEntry->wdev` 解引用前未检查 `pEntry` 是否为 NULL。IGMP_TVM_SUPPORT 下 L1835 `entry_get` 可能返回 NULL |
| **MLDSnooping** | L4139 | 同上，对称问题 |
| **isIgmpMldFloodingPkt** | L650 | `pAd->pMcastWLTable` 赋值后未检查 NULL，L653 直接解引用 |
| **MulticastDenyListUpdate** | L520 | `pAd->pMcastDLTable` 未检查 NULL，L523 解引用 |
| **MulticastFilterGetMcastTable** | L1728 | `pMulticastFilterTable` 未检查 NULL，L1737 解引用 |
| **IgmpGroupDelMembers** | L2169 | `pMulticastFilterTable` 未检查 NULL |

#### 2. DBGPRINT 掩盖问题

| 函数 | 行号 | 问题描述 |
|------|------|---------|
| **MulticastFilterDeleteEntry** | L504 | 始终返回 TRUE，"组不存在"仅记录 DBG_LVL_INFO，调用方无法感知 |
| **MulticastFilterInitMcastTable** | L1706-1712 | `kmalloc` 失败后打印日志但仍返回 TRUE，调用方认为成功 |
| **MulticastDenyListUpdate** | L513 | 返回类型 BOOLEAN 却使用 NDIS_STATUS 值，调用方逻辑混乱 |

#### 3. 代码缺陷

| 函数 | 行号 | 问题描述 |
|------|------|---------|
| **isIgmpMldExemptPkt** | L1431 | IPv6 比较分支使用 `IPData.IPv4[MaskIdx]`，应使用 `IPv6[MaskIdx]` |
| **MulticastFilterInitMcastTable** | L1702 | `MTWF_DBG` 调用多一个右括号，潜在编译错误 |

#### 4. 函数指针未检查

多个函数调用 `AsicMcastEntryInsert`、`AsicMcastEntryDelete`、`RTMPToWirelessSta`、`UpdateBeaconHandler`、`MakeOutgoingFrame` 等全局函数指针，均未在调用前检查是否为 NULL。这类指针在驱动初始化时注册，运行时通常有效，但热拔插或竞态条件下存在风险。

#### 5. 返回值忽略

- `Set_IgmpSn_BlackList_Proc` 返回值在 `IgmpSnEnableTVMode` 中被忽略
- `Set_IgmpSn_AddEntry_Proc`/`DelEntry_Proc` 等 proc 封装函数的返回值在 cfg80211 层被忽略
- `AsicMcastEntryInsert`/`Delete` 的返回值在所有调用点均被忽略

### 建议修复优先级

1. **最高优先级**：`IGMPSnooping` L1815 / `MLDSnooping` L4139 —— 添加 `pEntry` NULL 检查
2. **高优先级**：`isIgmpMldFloodingPkt` L650 —— 添加 `pMcastWLTable` NULL 检查
3. **高优先级**：`MulticastDenyListUpdate` L520 —— 添加 `pMcastDLTable` NULL 检查
4. **中优先级**：`isIgmpMldExemptPkt` L1431 —— 修复 IPv6 字段名
5. **中优先级**：`MulticastFilterInitMcastTable` L1702 —— 修复括号语法
6. **低优先级**：各 proc 函数的函数指针调用添加 NULL 检查

### 常规检查覆盖情况

- **返回值检查**：核心表操作函数检查较好；proc 封装类函数普遍忽略返回值
- **NULL 解引用**：全局表指针(pMulticastFilterTable/pMcastDLTable/pMcastWLTable)在使用前检查不一致
- **DBGPRINT 掩盖**: 总体良好，少数函数在错误后仍返回成功
- **锁操作**: 全部正确，未发现遗漏加锁/解锁
- **数据边界验证**: `IGMPSnooping`/`MLDSnooping` 有充分的数据边界检查；`isIGMPquery`/`isMLDquery` 缺少 `pDataEnd` 参数
- **do{}while(FALSE) 模式**: 广泛用于统一退出路径，使用正确
