---
description: MTK/Ralink cmm_sanity.c 全链追溯。覆盖全部 27 个函数定义，标注每个函数的入口、返回值处理、条件编译分支、内部调用关系。
type: inline
whenToUse: 需要理解 cmm_sanity.c 中各 sanity 检查函数的调用链、返回值处理和条件编译路径时。
---

# cmm_sanity.c 全链追溯

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_sanity.c`  
**总行数**: 2718  
**函数总数**: 27  
**Read 跨度**: 第 1–2718 行（28 次 Read, 每 100 行）

---

## 调用链 1 — MlmeAddBAReqSanity

**入口**: `cmm_sanity.c:65` → `cmm_sanity.c:98`  
**签名**: `BOOLEAN MlmeAddBAReqSanity(PRTMP_ADAPTER pAd, VOID *Msg, ULONG MsgLen)`  
**作用**: MLME ADDBA Request 消息参数合法性检查  
**内部调用**:
- `VALID_UCAST_ENTRY_WCID(pAd, pInfo->Wcid)` — 检查 WCID 对应的对端是否已关联
- `MTWF_DBG(...)` — 调试日志

**返回值处理**:
- `FALSE`（行 77）：消息长度 != `sizeof(MLME_ADDBA_REQ_STRUCT)`
- `FALSE`（行 83）：对端 MAC 未关联
- `FALSE`（行 94）：组播地址不支持 BA
- `TRUE`（行 97）：检查通过

**关键变量**:
- `pInfo = (PMLME_ADDBA_REQ_STRUCT)Msg`（行 72）
- `pInfo->Wcid`（行 80）
- `pInfo->pAddr[0] & 0x01`（行 91）— 检查组播位

---

## 调用链 2 — MlmeDelBAReqSanity

**入口**: `cmm_sanity.c:111` → `cmm_sanity.c:150`  
**签名**: `BOOLEAN MlmeDelBAReqSanity(PRTMP_ADAPTER pAd, VOID *Msg, ULONG MsgLen)`  
**作用**: MLME DELBA Request 消息参数合法性检查  
**内部调用**:
- `IS_WCID_VALID(pAd, pInfo->Wcid)`（行 121）
- `VALID_UCAST_ENTRY_WCID(pAd, pInfo->Wcid)`（行 130）
- `entry_get(pAd, pInfo->Wcid)`（行 142）
- `NdisEqualMemory(entry->Addr, pInfo->Addr, MAC_ADDR_LEN)`（行 143）

**返回值处理**:
- `FALSE`（行 122）：无效 WCID
- `FALSE`（行 127）：消息长度错误
- `FALSE`（行 133）：对端未关联
- `FALSE`（行 139）：TID >= `NUM_OF_TID`
- `FALSE`（行 146）：地址不匹配
- `TRUE`（行 149）：通过

**条件编译**: 无

---

## 调用链 3 — mlme_addba_resp_sanity

**入口**: `cmm_sanity.c:152` → `cmm_sanity.c:180`  
**签名**: `BOOLEAN mlme_addba_resp_sanity(PRTMP_ADAPTER pAd, VOID *Msg, ULONG MsgLen)`  
**作用**: MLME ADDBA Response 消息参数检查  
**内部调用**:
- `VALID_UCAST_ENTRY_WCID(pAd, pInfo->wcid)`（行 167）

**返回值处理**:
- `FALSE`（行 164）：消息长度不对
- `FALSE`（行 171）：对端未关联
- `FALSE`（行 176）：TID 越界
- `TRUE`（行 179）

---

## 调用链 4 — PeerAddBAReqActionSanity

**入口**: `cmm_sanity.c:183` → `cmm_sanity.c:232`  
**签名**: `BOOLEAN PeerAddBAReqActionSanity(PRTMP_ADAPTER pAd, VOID *pMsg, ULONG MsgLen)`  
**作用**: 对端 ADDBA Request Action 帧的 sanity 检查  
**内部调用**:
- `cpu2le16()` — 多字节大小端转换（行 204/208/210/211）
- `NdisMoveMemory()` — 非对齐访问保护（`#ifdef UNALIGNMENT_SUPPORT`, 行 200–206）

**条件编译**:
- `UNALIGNMENT_SUPPORT`（行 199/207）：非对齐访问兼容处理

**返回值处理**:
- `FALSE`（行 196）：帧长不足
- `FALSE`（行 213）：BA Policy 非 `IMMED_BA`
- `FALSE`（行 223）：TID 越界
- `TRUE`（行 231）

---

## 调用链 5 — PeerAddBARspActionSanity

**入口**: `cmm_sanity.c:234` → `cmm_sanity.c:329`  
**签名**: `BOOLEAN PeerAddBARspActionSanity(PRTMP_ADAPTER pAd, VOID *pMsg, ULONG MsgLen, UINT16 Wcid, VOID *addba_option_info)`  
**作用**: 对端 ADDBA Response Action 帧的 sanity 检查  
**内部调用**:
- `entry_get(pAd, Wcid)`（行 249）
- `RTMPZeroMemory()`（行 258）
- `parse_addba_option_element()`（行 267）— 解析 ADDBA 可选 IE
- `cpu2le16()`（行 279/283/285/286）
- `mt_rcu_read_lock() / mt_rcu_read_unlock()`（行 298/314）— `#ifdef DOT11_EHT_BE`
- `rcu_dereference(pEntry->mld_entry)`（行 303）
- `IS_ENTRY_MLO(pEntry)`（行 300）

**条件编译**:
- `UNALIGNMENT_SUPPORT`（行 274/282）
- `DOT11_EHT_BE`（行 297/310/313）— MLO 多链路操作

**返回值处理**:
- `FALSE`（行 255）：帧长不足
- `FALSE`（行 291）：TID 越界
- `FALSE`（行 306）：MLO 时 mld_entry 为空
- `FALSE`（行 316/325）：BA Policy 不支持 / BufSize 为 0
- `TRUE`（行 328）

**关键逻辑**:
- 行 312：记录不支持该 TID 的 BA Policy → `ba_info->PolicyNotSupBitmap`
- 行 320–326：SPEC 规定 addba resp 的 BufSize 至少为 1

---

## 调用链 6 — PeerDelBAActionSanity

**入口**: `cmm_sanity.c:331` → `cmm_sanity.c:349`  
**签名**: `BOOLEAN PeerDelBAActionSanity(PRTMP_ADAPTER pAd, UINT16 Wcid, VOID *pMsg, ULONG MsgLen)`  
**作用**: 对端 DELBA Action 帧的 sanity 检查  
**内部调用**: `VALID_UCAST_ENTRY_WCID()`（行 342）, `cpu2le16()`（行 346/347）

**返回值处理**:
- `FALSE`（行 339）：MsgLen 不匹配
- `FALSE`（行 343）：对端未关联
- `TRUE`（行 348）— 无附加检查，直接返回

---

## 调用链 7 — parse_mbssid_subelement

**入口**: `cmm_sanity.c:353` → `cmm_sanity.c:532`  
**作用**: 解析 Multiple BSSID 子元素  
**条件编译**: `DOT11V_MBSSID_SUPPORT`（行 352）

**内部调用**:
- `get_scan_tab_by_wdev(pAd, wdev)`（行 368）
- `os_alloc_mem(NULL, &ml_info, ...)`（行 388）— `#ifdef DOT11_EHT_BE`
- `os_free_mem(ml_info)`（行 528）
- `NdisZeroMemory()`（行 397）
- `parse_multi_link_ie(ml_ie, NULL, ml_info)`（行 476）— `#ifdef DOT11_EHT_BE`
- `BssTableSearch(ScanTab, bssid, bcn_ie->Channel)`（行 498）

**返回值处理**:
- `ret = FALSE`（行 383）：无效 MBSSID indicator
- `ret = FALSE`（行 394）：`ml_info` 分配失败（`DOT11_EHT_BE`）
- `ret = FALSE`（行 403）：IE 长度为 0
- `ret = FALSE`（行 427）：profile 长度异常
- `ret = FALSE`（行 479）：ML IE 解析失败
- `ret = TRUE`（行 531）：通过

**关键变量**:
- `mbssid_ie->Octet[0]` — Multiple BSSID indicator（取值范围 1–8，行 376）
- `sub_ie` / `sub_len` — 子元素迭代（行 407–523）
- `mbssid_idx_ie` / `non_tx_ssid_ie` — BSSID 索引和 SSID（行 432/438）
- `bcn_ie->mbss_info.nontx_bss_num` — 非 TX BSS 计数（行 495）

**异常路径**:
- 行 422 `goto PARSE_END` — profile_ie 为空时跳过
- 行 452 `goto PARSE_END` — profile offset 越界
- 行 460/464 `goto PARSE_END` — 缺少 BSSID 索引或 SSID
- 行 393/479/528 — 内存分配 / 解析失败时 goto `out` 统一释放 `ml_info`

---

## 调用链 8 — parse_rnr_subelement

**入口**: `cmm_sanity.c:536` → `cmm_sanity.c:658`  
**作用**: 解析 Reduced Neighbor Report 子元素（6GHz 频段）  
**条件编译**: `defined(MAP_6E_SUPPORT) || defined(CONFIG_6G_SUPPORT) || defined(DOT11_EHT_BE)`（行 534）

**内部调用**:
- `search_rnr_ml_param_entry()`（行 640）
- `get_unused_rnr_ml_param_entry()`（行 646）
- `os_zero_mem()`, `os_move_mem()`（行 634/635/652）

**返回值**: `void` — 无返回值，所有错误通过日志报告

**异常路径**:
- 行 589/598/627/648：OOB 检查失败或参数异常时 `return` 或 `continue`
- 行 619/624：无法判断 MLD 参数时跳过

**关键逻辑**:
- 行 560：只处理 op_class 130–137（6GHz 频段）
- 行 611–617：根据 `tbtt_inf_len` 确定 MLD 参数偏移
- 行 640：避免重复插入同一 MLD entry
- 行 655：`do...while` 循环遍历全部 neighbor AP 信息

---

## 调用链 9 — copy_to_vie

**入口**: `cmm_sanity.c:660` → `cmm_sanity.c:664`  
**作用**: `static inline` 辅助函数，将 EID 复制到 VIE 缓冲区并累加长度

**内部调用**: `NdisMoveMemory()`

---

## 调用链 10 — PeerBeaconWscSelReg

**入口**: `cmm_sanity.c:672` → `cmm_sanity.c:713`  
**作用**: 从 Beacon/Probe Response 的 WSC IE 中提取 Select Registrar 信息

**内部调用**: `NdisMoveMemory()`, `be2cpu16()`

**返回值**: `void` — 无返回值  
**异常路径**: `return`（行 683/694/697）— IE 长度异常时静默退出

**关键变量**:
- `ie_list->selReg`（行 701）— 写入 WSC Sel Registrar 值

---

## 调用链 11 — PeerBeaconAndProbeRspSanity（核心函数）

**入口**: `cmm_sanity.c:726` → `cmm_sanity.c:1674`（949 行）  
**作用**: Beacon/Probe Response 帧的完整 IE 解析和 sanity 检查。这是整个文件最核心、最长的函数。

### 参数
- `PRTMP_ADAPTER pAd`, `struct wifi_dev *wdev`, `VOID *Msg`, `ULONG MsgLen`
- `UCHAR MsgChannel`, `BCN_IE_LIST *ie_list`
- `USHORT *LengthVIE`, `PNDIS_802_11_VARIABLE_IEs pVIE`
- `BOOLEAN bGetDtim`, `BOOLEAN bFromBeaconReport`

### 局部变量（筛选关键）
- `pPeerWscIe`（行 747）— WSC IE 缓冲区（512 字节，行 782）
- `Sanity`（行 745/788）— 位掩码标记是否找到 SSID(0x1)/Rates(0x2)/DS(0x4)
- `frag_info`（行 754）— IE 分片重组信息
- `cmm_ies`（行 752）— 公共 IE 集合

### 内部调用汇总（按出现顺序）

| 行号 | 调用 | 说明 |
|------|------|------|
| 782 | `os_alloc_mem(NULL, &pPeerWscIe, 512)` | 分配 WSC IE 缓冲区 |
| 813 | `NdisMoveMemory()` | 取时间戳 |
| 819 | `NdisMoveMemory()` | 取 Beacon 间隔 |
| 823 | `NdisMoveMemory()` | 取 Capability |
| 837 | `txbf_clear_oui()` | `#ifdef TXBF_SUPPORT` |
| 860 | `parse_ssid_ie()` | `case IE_SSID` |
| 876 | `parse_support_rate_ie()` | `case IE_SUPP_RATES` |
| 896 | `parse_ht_cap_ie()` | `case IE_HT_CAP` |
| 924 | `copy_to_vie()` | `#ifdef CONFIG_STA_SUPPORT` |
| 939 | `parse_ht_info_ie()` | `case IE_ADD_HT` |
| 964 | `parse_sec_ch_offset_ie()` | `case IE_SECONDARY_CH_OFFSET` |
| 984 | `parse_ds_parm_ie()` | `case IE_DS_PARM` |
| 1008 | `parse_cf_parm_ie()` | `case IE_CF_PARM` |
| 1027 | `parse_ibss_parm_ie()` | `case IE_IBSS_PARM` |
| 1046 | `GetTimBit()` | `case IE_TIM`，`#ifdef CONFIG_STA_SUPPORT` |
| 1056 | `parse_ch_switch_announcement_ie()` | `case IE_CHANNEL_SWITCH_ANNOUNCEMENT` |
| 1072 | `parse_ext_ch_switch_announcement_ie()` | `#ifdef CONFIG_RCSA_SUPPORT` |
| 1109 | `copy_to_vie()` | `#ifdef CFG_RSNO_SUPPORT` |
| 1115 | `customer_check_vendor_ie()` | `#ifdef CUSTOMER_VENDOR_IE_SUPPORT` |
| 1126 | `txbf_set_oui()` | `#ifdef TXBF_SUPPORT` |
| 1134 | `check_vendor_ie()` | 通用 vendor IE 检查 |
| 1269 | `MboParseApMboIE()` | `#ifdef MBO_SUPPORT && CONFIG_STA_SUPPORT` |
| 1283 | `OceCheckOceCap()` | `#ifdef OCE_SUPPORT && CONFIG_AP_SUPPORT` |
| 1292 | `parse_support_ext_rate_ie()` | `case IE_EXT_SUPP_RATES` |
| 1302 | `parse_erp_ie()` | `case IE_ERP` |
| 1344 | `parse_rsn_ie()` | `case IE_RSN`（WPA2/802.11i） |
| 1373 | `parse_qbss_load_ie()` | `case IE_QBSS_LOAD` |
| 1413 | parse VHT CAP/OP | `#ifdef DOT11_VHT_AC` |
| 1463 | `ops->mac_entry_lookup()` | `case IE_OPERATING_MODE_NOTIFY`，函数指针 |
| 1514 | `parse_he_beacon_probe_rsp_ies()` | `#ifdef DOT11_HE_AX` |
| 1517 | `eht_get_ies()` | `#ifdef DOT11_EHT_BE` |
| 1525 | `parse_multi_link_ie()` | `#ifdef DOT11_EHT_BE`，reconfig ML IE |
| 1538 | `parse_mbssid_subelement()` | `#ifdef DOT11V_MBSSID_SUPPORT` |
| 1550 | `parse_rnr_subelement()` | `#if defined(MAP_6E_SUPPORT) || defined(CONFIG_6G_SUPPORT) || defined(DOT11_EHT_BE)` |
| 1585 | `hc_radio_query(pAd, &oper)` | 查询当前信道带宽 |
| 1622 | `PeerBeaconWscSelReg()` | 在 WSC 数据写入后调用 |

### 返回值检查路径

**注意**: 以下每个 `FALSE` 返回前，已检查 `pPeerWscIe` 是否非空并 `os_free_mem()`（行 867/888/931/957/972/1000/1018/1033/1064/1079/1089/1295/1307/1352/1383/1430/1450/1476/1519/1528/1541）

- `FALSE`（行 786）：WSC IE 内存分配失败
- `FALSE`（行 869）：SSID IE 格式错误
- `FALSE`（行 893）：Suport Rate IE 格式错误
- `FALSE`（行 933）：HT Cap IE 格式错误
- `FALSE`（行 959）：HT Info IE 格式错误
- `FALSE`（行 975）：Secondary CH Offset IE 格式错误
- `FALSE`（行 1002）：DS Parm IE 格式错误
- `FALSE`（行 1021）：CF Parm IE 格式错误
- `FALSE`（行 1036）：IBSS Parm IE 格式错误
- `FALSE`（行 1066）：CSA IE 格式错误
- `FALSE`（行 1081）：Ext CSA IE 格式错误
- `FALSE`（行 1091）：Wide BW CH Switch IE 格式错误
- `FALSE`（行 1297）：Ext Sup Rates IE 格式错误
- `FALSE`（行 1309）：ERP IE 格式错误
- `FALSE`（行 1355）：RSN IE 格式错误
- `FALSE`（行 1385）：QBSS Load IE 格式错误
- `FALSE`（行 1432）：VHT CAP IE 格式错误
- `FALSE`（行 1452）：VHT OP IE 格式错误
- `FALSE`（行 1478）：Operating Mode Notify IE 异常
- `FALSE`（行 1520）：EHT IE 解析失败
- `FALSE`（行 1530）：ML Reconfig IE 解析失败
- `FALSE`（行 1543）：MBSSID IE 解析失败
- `FALSE`（行 1636）：必备 IE 缺失（SSID/Rates/DS Channel）
- `FALSE`（行 1650）：MBO AP 拒绝关联

### 条件编译路径汇总

| 宏 | 行范围 | 影响 |
|----|--------|------|
| `CONFIG_STA_SUPPORT` | 739, 762, 921, 948, 986, 1042, 1144, 1166, 1262, 1363, 1596, 1639 | STA 模式下的 IE 处理和 check |
| `TXBF_SUPPORT` | 834, 1119 | TXBF OUI 记录 |
| `CFG_RSNO_SUPPORT` | 1102 | WFA OUI IE 处理 |
| `CUSTOMER_VENDOR_IE_SUPPORT` | 1113 | 客户 vendor IE |
| `MWDS` | 1136 | MWDS 模式标记 |
| `CONFIG_OWE_SUPPORT` | 1168 | OWE 过渡 IE |
| `MBO_SUPPORT` | 756, 1261, 1639 | MBO IE 解析 |
| `OCE_SUPPORT` | 772, 1275, 1655 | OCE IE 处理 |
| `DOT11R_FT_SUPPORT` | 1389 | FT MDIE |
| `CFG_BIG_ENDIAN` | 916, 1402, 1420, 1438, 1444 | 大小端转换 |
| `DOT11_VHT_AC` | 1410, 1511 | VHT IE 处理 |
| `DOT11_HE_AX` | 1513 | HE IE 处理 |
| `DOT11_EHT_BE` | 1516, 1533, 1547 | EHT (WiFi 7) IE 处理 |
| `DOT11V_MBSSID_SUPPORT` | 1535 | 多 BSSID |
| `MAP_6E_SUPPORT / CONFIG_6G_SUPPORT` | 1548 | 6GHz RNR |
| `RCSA_SUPPORT` | 966, 1058, 1070 | 信道切换通知 |

### 锁/内存/循环

- 行 782：`os_alloc_mem()` — WSC IE 缓冲区分配
- 行 792：`ie_list.AironetCellPowerLimit = 0xFF`
- 行 842：主 IE 遍历循环 `while ((Length + 2 + pEid->Len) <= MsgLen)`
- 行 844：`*LengthVIE + pEid->Len + 2 >= MAX_VIE_LEN` — VIE 溢出保护
- 行 1564–1574：IE 分片 (`frag_info.is_frag`) 处理分支
- 行 1627：`os_free_mem(pPeerWscIe)` — 统一释放

---

## 调用链 12 — PeerBeaconAndProbeRspSanity2

**入口**: `cmm_sanity.c:1688` → `cmm_sanity.c:1781`  
**条件编译**: `#ifdef DOT11N_DRAFT3`（行 1676）

**作用**: 802.11n D3.03 的补充 IE sanity 检查  
**内部调用**: `parse_overlapbss_scan_parm_ie()`, `parse_ext_ch_switch_announcement_ie()`

**返回值处理**:
- `FALSE`（行 1704）：消息长度不足
- `FALSE`（行 1724）：剩余长度 < 2
- `FALSE`（行 1735/1747/1759）：IE 格式错误
- `FALSE`（行 1775）：IE 遍历时剩余长度 < 2
- `brc`（行 1780）：找到 `IE_SUPP_REG_CLASS` 或 `IE_OVERLAPBSS_SCAN_PARM` 时为 `TRUE`

---

## 调用链 13 — MlmeScanReqSanity

**入口**: `cmm_sanity.c:1793` → `cmm_sanity.c:1819`  
**条件编译**: `defined(AP_SCAN_SUPPORT) || defined(CONFIG_STA_SUPPORT)`（行 1784）

**作用**: Scan Request 消息参数检查  
**内部调用**: `NdisMoveMemory()`（行 1807）

**返回值处理**:
- `TRUE`（行 1813）：BssType/BSS_INFRA/BSS_ADHOC/BSS_ANY 且 ScanType 有效
- `FALSE`（行 1817）：参数无效

---

## 调用链 14 — PSC_Ch_Check

**入口**: `cmm_sanity.c:1822` → `cmm_sanity.c:1840`  
**作用**: 检查信道是否为 6GHz PSC（Preferred Scanning Channel）

**关键数据**:
- `PSCList[15]`（行 1826）：6GHz 频段 15 个 PSC 信道
- `CHANNEL_6G_PSC_NUM` — PSC 总数（15）

**返回值**: `UCHAR` — `TRUE` / `FALSE`

---

## 调用链 15 — SwitchChSanityCheck

**入口**: `cmm_sanity.c:1858` → `cmm_sanity.c:1872`  
**作用**: 切换信道合法性检查（通过原始信道确定频段索引）  
**内部调用**: `hc_get_channel_ctrl(pAd->hdev_ctrl)`（行 1864）

**返回值**:
- `1`（行 1868）：新信道在信道列表中
- `0`（行 1871）：新信道不在信道列表中

---

## 调用链 16 — SwitchChSanityCheckByWdev

**入口**: `cmm_sanity.c:1874` → `cmm_sanity.c:1888`  
**作用**: 同上，但以 `wdev` 替代 `oriCh` 参数  
**内部调用**: `hc_get_channel_ctrl()`（行 1880）

**返回值**:
- `1` / `0`

---

## 调用链 17 — ChannelSanity

**入口**: `cmm_sanity.c:1890` → `cmm_sanity.c:1903`  
**作用**: 信道合法性检查  
**内部调用**: `hc_get_channel_ctrl()`（行 1895）

**返回值**: `1`（有效）/ `0`（无效）

---

## 调用链 18 — FreqToChannel

**入口**: `cmm_sanity.c:1905` → `cmm_sanity.c:1923`  
**作用**: 频率（MHz）到 802.11 信道号的转换

**转换规则**:
- 2484 MHz → ch 14
- < 2484 MHz → (freq - 2407) / 5（2.4GHz）
- 4910–4980 MHz → (freq - 4000) / 5
- < 5925 MHz → (freq - 5000) / 5（5GHz）
- 5935 MHz → ch 2
- ≤ 45000 MHz → (freq - 5950) / 5（6GHz, 802.11ax D6.1）
- 其他 → 0（无效）

**返回值**: `int` — 信道号（0 = 无效）

---

## 调用链 19 — ChannelValidForFreqList

**入口**: `cmm_sanity.c:1925` → `cmm_sanity.c:1941`  
**作用**: 检查信道是否在频率列表中有效  
**内部调用**: `hc_get_channel_ctrl()`, `FreqToChannel()`

**返回值处理**:
- `TRUE`（行 1933/1937）：`FreqListNum == 0` 或信道在列表中
- `FALSE`（行 1940）：信道不在列表中

---

## 调用链 20 — PeerDeauthSanity

**入口**: `cmm_sanity.c:1954` → `cmm_sanity.c:1970`  
**作用**: 对端 Deauth 帧的解包和合法性检查  
**内部调用**: `COPY_MAC_ADDR()`（三次）, `NdisMoveMemory()`

**返回值**: 始终 `TRUE` — 无实质检查

---

## 调用链 21 — PeerAuthSanity

**入口**: `cmm_sanity.c:1983` → `cmm_sanity.c:2031`  
**作用**: 对端 Auth 帧的解包和 sequence number 合法性检查

**返回值处理**:
- `TRUE`（行 2002/2009/2012/2023）：Open Auth seq 1/2, Shared Key seq 1/4/2/3, FT Auth
- `FALSE`（行 2006/2017/2029）：非法的 Seq# 或算法

**关键逻辑**:
- 行 2008 `AUTH_MODE_KEY`：seq 2/3 时从帧提取 `ChlgText`

---

## 调用链 22 — MlmeAuthReqSanity

**入口**: `cmm_sanity.c:2041` → `cmm_sanity.c:2082`  
**作用**: MLME Auth Request 消息参数检查

**条件编译**:
- `CONFIG_STA_SUPPORT`（行 2043, 2053, 2067, 2074）
- `DOT11R_FT_SUPPORT`（行 2021, 2062）
- `WSC_INCLUDED`（行 2068）

**内部调用**:
- `GetStaCfgByWdev(pAd, wdev)`（行 2054）— `#ifdef CONFIG_STA_SUPPORT`
- `COPY_MAC_ADDR()`（行 2057）

**返回值处理**:
- `TRUE`（行 2076）：算法合法（Open/Shared/FT）
- `FALSE`（行 2080）：算法非法

---

## 调用链 23 — MlmeAssocReqSanity

**入口**: `cmm_sanity.c:2095` → `cmm_sanity.c:2112`  
**作用**: MLME Assoc Request 消息参数解包  
**内部调用**: `COPY_MAC_ADDR()`

**返回值**: 始终 `TRUE` — 仅做字段提取，无实质合法性检查

---

## 调用链 24 — PeerDisassocSanity

**入口**: `cmm_sanity.c:2125` → `cmm_sanity.c:2137`  
**作用**: 对端 Disassoc 帧解包  
**内部调用**: `COPY_MAC_ADDR()`, `NdisMoveMemory()`

**返回值**: 始终 `TRUE`

---

## 调用链 25 — NetworkTypeInUseSanity

**入口**: `cmm_sanity.c:2156` → `cmm_sanity.c:2220`  
**作用**: 根据 BSS 的通道号和 IE 确定网络类型

**返回值**: `NDIS_802_11_NETWORK_TYPE` — 从 `Ndis802_11DS` 到 `Ndis802_11OFDM24_EHT` / `Ndis802_11OFDM5_EHT`

**判断链**:
1. 通道 ≤ 14 → 2.4GHz，否则 → 5GHz（行 2163/2192）
2. 检查 `SupRate` / `ExtRate` 判断 11b/11g（行 2165–2191）
3. HT CAP → OFDM5_N / OFDM24_N（行 2194–2203）
4. HE CAP → OFDM5_HE / OFDM24_HE（行 2206–2211）
5. EHT CAP → OFDM5_EHT / OFDM24_EHT（行 2213–2218）

---

## 调用链 26 — PeerProbeReqSanity

**入口**: `cmm_sanity.c:2231` → `cmm_sanity.c:2676`（446 行）  
**作用**: 对端 Probe Request 帧的完整 IE 解析和 sanity 检查

### 条件编译（关键）

| 宏 | 范围 | 影响 |
|----|------|------|
| `CONFIG_AP_SUPPORT` | 2240, 2281, 2341, 2398, 2405, 2423, 2437, 2618, 2674 | AP 模式下的 WSC/ACL 处理 |
| `WSC_INCLUDED` | 2245, 2263, 2400, 2619, 2673 | WSC IE 解析 |
| `WSC_AP_SUPPORT` | 2343, 2499, 2530, 2542, 2555, 2578, 2597 | WSC AP 模式下的内存释放 |
| `OCE_SUPPORT` | 2255, 2427, 2548 | OCE 能力探测 |
| `MBO_SUPPORT` | 2426 | MBO IE |
| `DOT11_EHT_BE` | 2268, 2440, 2592 | EHT IE 解析 |
| `EM_PLUS_SUPPORT` | 2271, 2290 | 多 BSSID ACL 检查 |
| `RSSI_FEEDBACK` | 2365 | RSSI 反馈 |
| `WH_EVENT_NOTIFIER` | 2252, 2376, 2490, 2519 | 事件通知 |
| `CUSTOMER_VENDOR_IE_SUPPORT` | 2387 | 客户 vendor IE |
| `CONFIG_HOTSPOT` | 2447, 2465 | Hotspot 2.0 |
| `CCN67_BS_SUPPORT / BAND_STEERING` | 2474, 2509 | 频段引导 |
| `TXBF_SUPPORT && VHT_TXBF_SUPPORT` | 2523 | TXBF 能力获取 |
| `DOT11_HE_AX` | 2571 | HE IE（Short SSID List） |

### 内部调用

| 行 | 调用 | 条件 |
|----|------|------|
| 2306 | `ApCheckAccessControlList()` | `EM_PLUS_SUPPORT` |
| 2315 | `get_apidx_by_addr()` | `EM_PLUS_SUPPORT` |
| 2344 | `os_alloc_mem(NULL, &pPeerWscIe, 512)` | `WSC_AP_SUPPORT` |
| 2404 | `WscCheckPeerDPID()` | `WSC_INCLUDED` |
| 2435 | `OceParseStaOceIE()` | `MBO_SUPPORT && OCE_SUPPORT && CONFIG_AP_SUPPORT` |
| 2443 | `parse_mtk_tlv1_vendor_ie()` | `DOT11_EHT_BE` |
| 2477 | `parse_ht_cap_ie()` | `CCN67_BS_SUPPORT / BAND_STEERING / WH_EVENT_NOTIFIER` |
| 2520 | `NdisMoveMemory` VHT CAP | `WH_EVENT_NOTIFIER` |
| 2596 | `eht_get_ies()` | `DOT11_EHT_BE` |
| 2660 | `WscSendUPnPMessage()` | `WSC_INCLUDED && CONFIG_AP_SUPPORT` |

### 返回值处理

- `FALSE`（行 2276）：帧长 < `LENGTH_802_11 + 2`
- `FALSE`（行 2288）：SSID IE 格式错误
- `FALSE`（行 2311/2323）：ACL 检查拒绝（`EM_PLUS_SUPPORT`）
- `FALSE`（行 2348）：WSC IE 内存分配失败
- `FALSE`（行 2503/2534/2546/2559/2584/2601）：IE 格式错误
- `TRUE`（行 2675）：通过

### 锁/内存/循环

- 行 2344/2670：`pPeerWscIe` 的分配和释放（`WSC_AP_SUPPORT`）
- 行 2359：主 IE 遍历循环 `while ((eid_data + eid_len) <= ...)`
- 行 2610：循环终止条件 `MsgLen - LENGTH_802_11 - total_ie_len < 2`
- 行 2647/2665：`WSC_IE_PROBREQ_DATA` 缓冲区的分配和释放

---

## 调用链 27 — IsPublicActionFrame

**入口**: `cmm_sanity.c:2693` → `cmm_sanity.c:2718`  
**作用**: 检查报文是否为 Public Action 帧

**内部调用**: 无函数调用，直接访问帧头字段

**返回值**:
- `FALSE`（行 2703/2706/2717）：非 Management 帧 / 非 Action 帧 / 非 Public 类别
- `TRUE`（行 2715）：是 Public Action 帧（或 Protected Dual of Public Action, `#ifdef DOT11W_PMF_SUPPORT`）

**条件编译**:
- `DOT11W_PMF_SUPPORT`（行 2711/2713）：PMF 保护的双公共 Action 帧

---

## 汇总

### 1. 调用链总条数

27 条（对应 27 个函数定义）

### 2. 涉及文件清单（同一文件内）

全部位于 `cmm_sanity.c`（0–2718 行）

### 3. 外部符号依赖（EXPORT_SYMBOL 或 extern 声明）

| 外部符号 | 声明位置 | 用途 |
|----------|----------|------|
| `CISCO_OUI[]` | `extern` 行 34 | vendor IE 比对 |
| `WPA_OUI[]` | `extern` 行 36 | WPA IE 比对 |
| `RSN_OUI[]` | `extern` 行 37 | RSN IE 比对 |
| `WME_INFO_ELEM[]` | `extern` 行 38 | WME Info IE 比对 |
| `WME_PARM_ELEM[]` | `extern` 行 39 | WME Parm IE 比对 |
| `RALINK_OUI[]` | `extern` 行 40 | Ralink OUI 比对 |
| `MTK_OUI[]` | `extern` 行 42 | `#ifdef MWDS` |
| `BROADCOM_OUI[]` | `extern` 行 44 | Broadcom OUI 比对 |
| `MARVELL_OUI[]` | `extern` 行 45 | Marvell OUI 比对 |
| `METALINK_OUI[]` | `extern` 行 46 | Metalink OUI 比对 |

### 4. 有条件声明但不在本文件定义的函数

以下函数在本文件中被调用但不在本文件定义（需跨文件追溯）：

| 外部函数 | 被调用位置 | 所在文件推测 |
|----------|-----------|-------------|
| `VALID_UCAST_ENTRY_WCID` | 行 80, 130, 167, 342 | 宏定义在 `rt_config.h` 链 |
| `IS_WCID_VALID` | 行 121 | 同上 |
| `entry_get` | 行 142, 249 | `cmm_info.c` 或类似 |
| `parse_addba_option_element` | 行 267 | `action.c` 或类似 |
| `get_scan_tab_by_wdev` | 行 368 | 扫描模块 |
| `os_alloc_mem` / `os_free_mem` | 多处 | OS 抽象层 |
| `parse_multi_link_ie` | 行 476, 1525 | EHT ML IE 解析模块 |
| `BssTableSearch` | 行 498 | 扫描表模块 |
| `parse_ssid_ie` | 行 860 | IE 解析模块 |
| `parse_support_rate_ie` | 行 876 | IE 解析模块 |
| `parse_ht_cap_ie` | 行 896 | IE 解析模块 |
| `parse_ht_info_ie` | 行 939 | IE 解析模块 |
| `parse_ds_parm_ie` | 行 984 | IE 解析模块 |
| `parse_rsn_ie` | 行 1344 | IE 解析模块 |
| `hc_radio_query` | 行 1585 | 硬件控制层 |
| `hc_get_channel_ctrl` | 行 1864, 1880, 1895, 1930 | 硬件控制层 |
| `eht_get_ies` | 行 1517, 2596 | EHT IE 解析模块 |
| `parse_he_beacon_probe_rsp_ies` | 行 1514 | HE IE 解析模块 |
| `parse_mbssid_subelement` | 行 1538 | 本文件定义（行 353） |
| `parse_rnr_subelement` | 行 1550 | 本文件定义（行 536） |
| `check_vendor_ie` | 行 1134 | Vendor IE 检查模块 |
| `txbf_clear_oui` / `txbf_set_oui` | 行 837, 1126 | TXBF 模块 |
| `MboParseApMboIE` | 行 1269 | MBO 模块 |
| `OceCheckOceCap` | 行 1283 | OCE 模块 |
| `WscCheckPeerDPID` | 行 2404 | WSC 模块 |
| `WscSendUPnPMessage` | 行 2660 | WSC UPnP 模块 |

### 5. 条件编译宏出现位置汇总（完整列表）

| 宏 | 所在行 | 函数 |
|----|--------|------|
| `DOT11R_FT_SUPPORT` | 29, 1389, 2021, 2062 | 头文件包含 + 多个函数 |
| `MWDS` | 41, 1136 | extern + vendor IE |
| `DOT11V_MBSSID_SUPPORT` | 352, 1535 | parse_mbssid + PeerBeacon |
| `UNALIGNMENT_SUPPORT` | 199, 274, 901 | 非对齐访问保护 |
| `DOT11_EHT_BE` | 297, 310, 313, 371, 387, 441, 473, 508, 526, 1516, 1533, 1547, 2268, 2440, 2592 | 多处 EHT/WiFi7 扩展 |
| `MAP_6E_SUPPORT` | 534, 561, 564, 1548 | RNR 6G 相关 |
| `CONFIG_6G_SUPPORT` | 534, 567, 1548 | 同上 |
| `TXBF_SUPPORT` | 834, 1119, 2523 | TXBF OUI 处理 |
| `CFG_BIG_ENDIAN` | 916, 1402, 1420, 1438, 1444 | 大小端转换 |
| `CONFIG_STA_SUPPORT` | 739, 762, 921, 948, 983, 1040, 1144, 1166, 1262, 1363, 1596, 1639, 1784, 1820, 2043, 2053, 2067, 2074 | STA 模式 |
| `WSC_INCLUDED` | 666, 2068, 2245, 2400, 2619, 2673 | WSC 支持 |
| `WSC_AP_SUPPORT` | 2343, 2499, 2530, 2542, 2555, 2578, 2597 | WSC AP 模式 |
| `OCE_SUPPORT` | 772, 1275, 1655, 2255, 2427, 2548 | OCE 支持 |
| `MBO_SUPPORT` | 756, 1261, 1639, 2426 | MBO 支持 |
| `CFG_RSNO_SUPPORT` | 1102 | RSN OUI 处理 |
| `CUSTOMER_VENDOR_IE_SUPPORT` | 1113, 2387 | 客户 vendor IE |
| `DOT11N_DRAFT3` | 1676 | 11n D3 补充 |
| `AP_SCAN_SUPPORT` | 1784 | AP 扫描 |
| `DOT11W_PMF_SUPPORT` | 2711 | PMF 保护 |
| `DOT11_VHT_AC` | 1410, 1511, 1592, 2506 | VHT (11ac) 支持 |
| `DOT11_HE_AX` | 1513, 2571 | HE (11ax) 支持 |
| `CONFIG_RCSA_SUPPORT` | 966, 1058, 1070 | RCSA 信道切换 |
| `CONFIG_OWE_SUPPORT` | 1168 | OWE 过渡 |
| `EM_PLUS_SUPPORT` | 2271, 2290 | 增强多 BSSID |
| `RSSI_FEEDBACK` | 2365 | RSSI 反馈 |
| `WH_EVENT_NOTIFIER` | 2252, 2376, 2490, 2519 | 事件通知 |
| `CONFIG_HOTSPOT` | 2447, 2465 | Hotspot 2.0 |
| `CCN67_BS_SUPPORT` | 2474, 2509 | 频段引导 |
| `BAND_STEERING` | 2474, 2509, 2623 | 频段引导 |
| `DOT11_N_SUPPORT` | 1145 | 11n 预标准支持 |
| `EXT_BUILD_CHANNEL_LIST` | 1364 | 扩展信道列表 |
| `RT_CFG80211_SUPPORT` | 779, 1142, 1364 | cfg80211 支持 |
| `EASY_CONFIG_SETUP` | 2241 | 简易配置 |

### 6. 函数指针注册和调用位置

本文件中只有一处函数指针调用：

- 行 1463：`ops->mac_entry_lookup(pAd, pFrame->Hdr.Addr2, wdev, &pEntry)` — 在 `case IE_OPERATING_MODE_NOTIFY` 中通过 `wdev->wdev_ops` 查找 MAC entry

**注册点**: 不在本文件内，需在 `wdev_ops` 结构体初始化处查找（如 `ap_ops` / `sta_ops` 等）

### 7. 返回值未被检查的地方

以下函数调用返回值被忽略：

| 行号 | 调用 | 调用者 |
|------|------|--------|
| 204/208 | `NdisMoveMemory` / `cpu2le16`（若干） | PeerAddBAReqActionSanity |
| 258 | `RTMPZeroMemory()` | PeerAddBARspActionSanity |
| 278–280 | `NdisMoveMemory` / `cpu2le16` | PeerAddBARspActionSanity |
| 368 | `get_scan_tab_by_wdev()` | parse_mbssid_subelement |
| 388 | `os_alloc_mem() ml_info` — **已检查**（行 390） | parse_mbssid_subelement |
| 467 | `NdisMoveMemory()` | parse_mbssid_subelement |
| 485/489 | `NdisMoveMemory()` (nontx_bss) | parse_mbssid_subelement |
| 634/635/652 | `os_zero_mem` / `os_move_mem` | parse_rnr_subelement |
| 662 | `NdisMoveMemory()` | copy_to_vie（static inline） |
| 782 | `os_alloc_mem()` — **已检查**（行 783） | PeerBeaconAndProbeRspSanity |
| 801–802 | `COPY_MAC_ADDR` 宏 | PeerBeaconAndProbeRspSanity |
| 813–823 | 多个 `NdisMoveMemory` | PeerBeaconAndProbeRspSanity |
| 1585 | `hc_radio_query()` — **返回值与 HC_STATUS_OK 比较** | PeerBeaconAndProbeRspSanity |
| 1627 | `os_free_mem()` | PeerBeaconAndProbeRspSanity |
| 2344 | `os_alloc_mem()` — **已检查**（行 2345） | PeerProbeReqSanity |
| 2647 | `os_alloc_mem()` — **已检查**（行 2649） | PeerProbeReqSanity |
| 2660/2665 | `WscSendUPnPMessage()` / `os_free_mem()` | PeerProbeReqSanity |

### 8. 错误被静默消耗的地方

以下位置错误仅通过日志记录，不改变调用者行为或返回状态：

| 行号 | 错误类型 | 处理方式 |
|------|----------|----------|
| 589/598/627/648 | OOB / 参数异常 | `return` / `continue`（void 函数，无错误反馈） |
| 683/694/697 | IE 长度异常 | `return`（void 函数，无错误反馈） |
| 978 | `IE_FH_PARM` | 仅调试日志，无处理 |
| 1320/1331 | Aironet IE / AP TX Power IE 长度不匹配 | `break` 跳过 |
| 1367 | IE_COUNTRY | 无条件 `copy_to_vie` |
| 1392 | IE_FT_MDIE | 无条件 `copy_to_vie` |
| 1482–1510 | IE_CH_SWITCH_WRAPPER | 只有日志 |
| 1560–1561 | `default:` | `break` — 未识别的 IE 全部静默跳过 |

### 9. 涉及的其他模块名称

| 模块 | 功能 |
|------|------|
| `rt_config.h` | 核心配置头文件 |
| `action.h` | Action 帧处理 |
| `ft/ft.h`, `ft/ft_cmm.h` | 802.11r FT（`DOT11R_FT_SUPPORT`） |
| OS 抽象层（`os_alloc_mem`, `os_free_mem`, `os_zero_mem`, `os_move_mem`） | 内存管理 |
| NDIS 兼容层（`NdisMoveMemory`, `NdisEqualMemory`, `NdisZeroMemory`, `NdisCopyMemory`） | 内存操作 |
| 硬件控制层（`hc_radio_query`, `hc_get_channel_ctrl`, `hdev_ctrl`） | 射频/信道查询 |
| 扫描模块（`ScanTab`, `BssTableSearch`, `BSS_TABLE`） | BSS 表管理 |
| IE 解析模块（`parse_ssid_ie`, `parse_rsn_ie` 等） | IE 元素解析 |
| EHT/HE 模块（`eht_get_ies`, `parse_he_beacon_probe_rsp_ies`） | WiFi 6/7 IE 解析 |
| MLO 模块（`parse_multi_link_ie`, `mld_entry_t`） | 多链路操作（`DOT11_EHT_BE`） |
| WSC 模块（`WscCheckPeerDPID`, `WscSendUPnPMessage`） | WSC/WPS |
| MBO/OCE 模块 | MBO/OCE 能力协商 |
| TXBF 模块 | TXBF OUI 记录 |
| ACL 模块（`ApCheckAccessControlList`） | 接入控制列表 |
| Vendor IE 模块（`check_vendor_ie`, `customer_check_vendor_ie`） | Vendor 特定 IE |
| Hotspot 2.0 模块 | 热点 2.0 支持 |
| RCSA 模块 | 信道切换通知 |
| 频段引导（Band Steering） | 频段引导支持 |
| 事件通知（`WH_EVENT_NOTIFIER`） | 事件通知机制 |

---

## 关于该文件的架构说明

`cmm_sanity.c` 是 MTK 驱动的 **消息/帧合法性检查入口层**。它的角色是：

1. **MLME 消息检查**（MlmeAddBAReqSanity, MlmeDelBAReqSanity, MlmeAuthReqSanity, MlmeAssocReqSanity, MlmeScanReqSanity）— 对内核 MLME 子系统发来的消息做参数校验
2. **对端 Action 帧检查**（PeerAddBAReqActionSanity, PeerAddBARspActionSanity, PeerDelBAActionSanity）— 对接收到的对端 BA Action 帧做解析和校验
3. **管理帧解析**（PeerBeaconAndProbeRspSanity, PeerProbeReqSanity, PeerDeauthSanity, PeerAuthSanity, PeerDisassocSanity）— 扫描/连接过程中收到的 802.11 管理帧的 IE 全解析
4. **物理层辅助**（SwitchChSanityCheck, ChannelSanity, FreqToChannel, PSC_Ch_Check）— 信道/频率转换和合法性检查
5. **网络类型判定**（NetworkTypeInUseSanity）— 从 IE 组合推导 BSS 网络类型

**设计要点**:
- 所有函数都是同步的，无锁等待
- 返回 `BOOLEAN` 的函数在失败时已经被调用者处理（拒绝帧或消息）
- `void` 函数（parse_rnr, PeerBeaconWscSelReg）内部错误仅通过日志报告，调用者无法感知
- 大量条件编译宏控制 IE 解析路径，不同配置集下可达的代码路径差异极大
- WSC IE 的分配/释放模式在三个函数中重复（PeerBeaconAndProbeRspSanity, PeerProbeReqSanity），模式相同但未提取为公共函数
