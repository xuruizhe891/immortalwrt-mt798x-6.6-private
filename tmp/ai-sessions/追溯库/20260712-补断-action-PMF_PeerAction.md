# 追溯报告：PMF_PeerAction 调用链完整追溯

**日期**：2026-07-12  
**入口**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/security/pmf/pmf.c:42`  
**文件长度**：2746 行（整体包裹于 `#ifdef DOT11W_PMF_SUPPORT`）

---

## 一、调用链总览

共 **6 条独立调用链**（A-F），覆盖入向动作帧处理、SA Query 主动发起、超时重传、TX/RX 帧分类处理、及配置文件 proc 接口。

---

## 二、调用链逐条展开

### 链 A（入站动作帧 → 状态机调度）— **主动能路径**

```
硬件收帧 → RX 中断处理
  → [ap/ap_data.c:5328] / [sta/sta_data.c:2309] / [common/cmm_data.c:3698]
    → 宏 REPORT_MGMT_FRAME_TO_MLME (include/rtmp.h:1216)
      → MlmeEnqueueForRecv (common/mlme.c:5296)
        → 帧类型判定 (mlme.c:6181-6196)
          SUBTYPE_ACTION → MsgType = (pFrame->Octet[0] & 0x7F)
          CATEGORY_SA (=8) → MsgType = MT2_PEER_PMF_CATE (=8)
        → StateMachinePerformAction (mlme.c:1432, ACTION_STATE_MACHINE)
          → 查表 ActMachine.TransFunc[CurrState * NrMsg + 8 - Base]
            → ActionStateMachineInit (action.c:93) 注册：
              PMF_PeerAction (pmf.c:42)

入栈点：PMF_PeerAction
  ├── [ACTION_SAQ_REQUEST]
  │   └── PMF_PeerSAQueryReqAction (pmf.c:159)
  │       ├── sanity 检查：pEntry 空？UsePMFConnect==FALSE？长度？Wep==0？OCI？
  │       │   └── 任一失败 → return（静默丢弃，仅打日志）
  │       ├── os_alloc_mem → pOutBuffer 空 → return
  │       ├── MakeOutgoingFrame(pOutBuffer, ...) 构造响应帧
  │       └── MiniportMMRequest(pAd, QID_MGMT, pOutBuffer, FrameLen, NULL)
  │           └── [返回值未检查] ← 注意：282行 MiniportMMRequest 返回值被丢弃
  │
  └── [ACTION_SAQ_RESPONSE]
      └── PMF_PeerSAQueryRspAction (pmf.c:289)
          ├── sanity 检查：pEntry？UsePMFConnect？长度？OCI？
          ├── NdisMoveMemory(&TransactionID, ...)
          └── if (TransactionID == pPmfCfg->TransactionID)
              ├── RTMPCancelTimer(&SAQueryTimer, &Cancelled)
              └── RTMPCancelTimer(&SAQueryConfirmTimer, &Cancelled)
```

---

### 链 B（主动发起 SA Query 请求）

```
PMF_MlmeSAQueryReq (pmf.c:62)
  └── 被调用位置：
      ├── PMF_SAQueryConfirmTimeOut (pmf.c:413) — 重试超时
      │   └── 定时器 RTMPInitTimer (common/a4_conn.c:942)
      │       → BUILD_TIMER_FUNCTION (common/rtmp_timer.c:40)
      │       → DECLARE_TIMER_FUNCTION (include/rtmp_timer.h:227)
      │
      ├── PMF_PerformRxFrameAction (pmf.c:1880, 1964) — 收到未保护的单播管理帧时
      │   └── 被调用：common/cmm_data.c:3966
      │       ★ 返回值未检查 ← 注意
      │
      └── Set_PMFSA_Q_Proc (pmf.c:2448) — proc 接口触发
```

`PMF_MlmeSAQueryReq` 内部：
1. 检查 pEntry / UsePMFConnect / SAQueryStatus
2. `os_alloc_mem(NULL, ..., MAX_LEN_OF_MLME_BUFFER)` — 失败则 return（静默）
3. 条件编译：
   - `CONFIG_AP_SUPPORT` + `APCLI_SUPPORT` → `ApCliMgtMacHeaderInit` / `MgtMacHeaderInit`
   - `CONFIG_STA_SUPPORT` → `MgtMacHeaderInit`
4. `MakeOutgoingFrame` 构造帧
5. `RTMPSetTimer` 设 SAQueryTimer（1000ms）/ SAQueryConfirmTimer（200ms）
6. `MiniportMMRequest(pAd, QID_MGMT, pOutBuffer, FrameLen, NULL)`
   - **返回值 Status 仅在 152 行判断，但若失败仍继续释放 pOutBuffer — 无错误传播**

---

### 链 C（TX 帧 PMF 处理）

```
PMF_PerformTxFrameAction (pmf.c:1683)
  └── 被调用位置：
      ├── ap/ap_data.c:1936, 2553
      └── sta/sta_data.c:1671, 2026

内部逻辑：
  1. MacTableLookup/Lookup2 找 pEntry
  2. 若 PortSecured 未完成且非 wait_csa → return TRUE（放行）
  3. PMF_RobustFrameClassify(pAd, pHeader, ..., FALSE)
     └── 分类结果：
         ├── UNICAST_ROBUST_FRAME → *prot=1, Wep=1
         └── GROUP_ROBUST_FRAME → 调用 PMF_EncapBIPAction 或 PMF_FillMMIE
  ★ 始终返回 TRUE — 错误从不向上传播
```

---

### 链 D（RX 帧 PMF 处理）

```
PMF_PerformRxFrameAction (pmf.c:1798)
  └── 被调用：common/cmm_data.c:3966
      ★ 返回值 FALSE → goto done（丢弃帧），TRUE → 继续处理

内部逻辑：
  1. PMF_RobustFrameClassify(pAd, ..., TRUE) 分类
  2. CONFIG_AP_SUPPORT 分支（pmf.c:1847-1952）：
     - NORMAL_FRAME → break
     - NOT_ROBUST_GROUP_FRAME → APCLI 判断
     - NOT_ROBUST_UNICAST_FRAME → SA Query 触发 / return FALSE
     - UNICAST_ROBUST_FRAME → SOFT_ENCRYPT 解密
     - GROUP_ROBUST_FRAME → SOFT_ENCRYPT/SOFT_BIP_GMAC 校验
  3. CONFIG_STA_SUPPORT 分支（pmf.c:1955-2036）：
     - NOT_ROBUST_UNICAST_FRAME → SA Query 触发 / return FALSE
     - NOT_ROBUST_GROUP_FRAME → return FALSE 或 break
     - UNICAST_ROBUST_FRAME → SOFT_ENCRYPT 解密
     - GROUP_ROBUST_FRAME → SOFT_ENCRYPT/SOFT_BIP_GMAC 校验
```

---

### 链 E（SA Query 超时处理）

```
RTMPSetTimer(&SAQueryTimer, 1000ms)
  → PMF_SAQueryTimeOut (pmf.c:358)
    ├── CONFIG_STA_SUPPORT + IS_ENTRY_PEER_AP → cntl_disconnect_request
    └── CONFIG_AP_SUPPORT
        ├── MAC_REPEATER_SUPPORT + IS_ENTRY_REPEATER → RepeaterDisconnectRootAP
        └── mac_entry_delete(pAd, pEntry, TRUE)

RTMPSetTimer(&SAQueryConfirmTimer, 200ms)
  → PMF_SAQueryConfirmTimeOut (pmf.c:399)
    └── SAQueryConfirmTimes++ → SAQueryStatus = SAQ_RETRY
        → PMF_MlmeSAQueryReq(pAd, pEntry) — 重发 SA Query
```

---

### 链 F（Proc 配置接口 — 非帧路径）

```
Set_PMFMFPC_Proc / Set_PMFMFPR_Proc / Set_PMFSHA256_Proc / Set_PMF_Config /
mtk_cfg80211_set_pmf_sha256 / Set_ApCliPMFMFPC_Proc / Set_ApCliPMFMFPR_Proc /
Set_ApCliPMFSHA256_Proc / Set_ApCli_BIP / Set_PMFSA_Q_Proc / SetWdevBIP
  → 修改 pAd->ApCfg.MBSSID[].wdev.SecConfig.PmfCfg 或
     pAd->StaCfg[].wdev.SecConfig.PmfCfg
```

---

## 三、涉及文件清单（共 15 个）

| # | 文件路径 | 角色 |
|---|---------|------|
| 1 | `.../security/pmf/pmf.c` | 核心实现 (2746行) |
| 2 | `.../include/common/security/pmf.h` | 头文件声明 (188行) |
| 3 | `.../common/action.c` | 状态机注册 `PMF_PeerAction` (行93) |
| 4 | `.../include/action.h` | 动作处理函数声明 |
| 5 | `.../common/mlme.c` | `StateMachinePerformAction` 调度 + `MlmeEnqueueForRecv` + `MsgType` 映射 |
| 6 | `.../common/cmm_data.c` | RX 路径调用 `PMF_PerformRxFrameAction` (行3966) |
| 7 | `.../ap/ap_data.c` | AP TX 路径调用 `PMF_PerformTxFrameAction` (行1936, 2553) |
| 8 | `.../sta/sta_data.c` | STA TX 路径调用 `PMF_PerformTxFrameAction` (行1671, 2026) |
| 9 | `.../common/a4_conn.c` | 初始化 SAQueryTimer/SAQueryConfirmTimer (行941-942) |
| 10 | `.../common/rtmp_timer.c` | `BUILD_TIMER_FUNCTION` 注册超时回调 (行39-40) |
| 11 | `.../include/rtmp_timer.h` | `DECLARE_TIMER_FUNCTION` 声明超时回调 (行226-227) |
| 12 | `.../include/rtmp.h` | `REPORT_MGMT_FRAME_TO_MLME` 宏 + `MlmeEnqueueForRecv` 声明 |
| 13 | `.../include/rtmp_def.h` | `MT2_PEER_PMF_CATE`(8) + `CATEGORY_SA`(8) 定义 |
| 14 | `.../common/security/cmm_sec.c` | `build_oci_ie` / `parse_oci_ie` 实现 |
| 15 | `.../include/common/security/sec.h` | `build_oci_ie` / `parse_oci_ie` 声明 |

---

## 四、有条件声明但无定义的函数名（本文件中）

在 pmf.c 中调用但不在 pmf.c 中定义的函数（外部依赖）：

| 函数 | 声明位置 | 定义位置（已验证） |
|------|---------|------------------|
| `os_alloc_mem` | 内核/OS 抽象层 | 外部模块 |
| `os_free_mem` | 内核/OS 抽象层 | 外部模块 |
| `NdisMoveMemory` | 内核/OS 抽象层 | 外部模块 |
| `NdisZeroMemory` | 内核/OS 抽象层 | 外部模块 |
| `NdisEqualMemory` | 内核/OS 抽象层 | 外部模块 |
| `MiniportMMRequest` | MLME 层 | 外部模块 |
| `MgtMacHeaderInit` | MLME 层 | 外部模块 |
| `ApCliMgtMacHeaderInit` | MLME 层 (`#ifdef APCLI_SUPPORT`) | 外部模块 |
| `MacTableLookup` | MLME 层 | 外部模块 |
| `MacTableLookup2` | MLME 层 | 外部模块 |
| `MacTableDeleteEntry` | MLME 层 | 外部模块 |
| `MakeOutgoingFrame` | MLME 层 | 外部模块 |
| `build_oci_ie` | `sec.h:238` | `cmm_sec.c:2035` [正确] |
| `parse_oci_ie` | `sec.h:251` | `cmm_sec.c:2120` [正确] |
| `RTMPSetTimer` | 定时器层 | 外部模块 |
| `RTMPCancelTimer` | 定时器层 | 外部模块 |
| `RTMPInitTimer` | 定时器层 | 外部模块 |
| `RandomByte` | `mlme.c:6322` | 本模块内 [正确] |
| `AES_CMAC` | 加密层 (条件: `SOFT_ENCRYPT`) | 外部模块 |
| `AES_GMAC` | 加密层 (条件: `SOFT_BIP_GMAC`) | 外部模块 |
| `RTMPSoftEncryptCCMP` | 加密层 (`SOFT_ENCRYPT`) | 外部模块 |
| `RTMPSoftDecryptCCMP` | 加密层 (`SOFT_ENCRYPT`) | 外部模块 |
| `RTMPConstructCCMPHdr` | 加密层 (`SOFT_ENCRYPT`) | 外部模块 |
| `wdev_search_by_address` | wifi_dev 层 | 外部模块 |
| `tr_entry_get` | STA TR 层 | 外部模块 |
| `entry_get` | MAC table 层 | 外部模块 |
| `cntl_disconnect_request` | 控制层 (`CONFIG_STA_SUPPORT`) | 外部模块 |
| `mac_entry_delete` | MAC 层 (`CONFIG_AP_SUPPORT`) | 外部模块 |
| `RepeaterDisconnectRootAP` | 中继层 (`MAC_REPEATER_SUPPORT`) | 外部模块 |
| `MlmeAllocateMemory` | MLME 层 (`SOFT_ENCRYPT`) | 外部模块 |
| `MlmeFreeMemory` | MLME 层 (`SOFT_ENCRYPT`) | 外部模块 |
| `WPA_ExtractSuiteFromRSNIE` | WPA 层 | 外部模块 |
| `WPA_ConstructKdeHdr` | WPA 层 | 外部模块 |
| `GetStaCfgByWdev` | STA 配置层 (`CONFIG_STA_SUPPORT`) | 外部模块 |
| `get_wdev_by_ioctl_idx_and_iftype` | cfg80211 层 | 外部模块 |
| `RTMPEqualMemory` | 工具层 | 外部模块 |
| `INC_TX_TSC` | 宏 | `cmm_wpa.c` |
| `hex_dump` / `hex_dump_with_lvl` | 调试层 | 外部模块 |
| `AsicBssInfoUpdate` | 芯片层 (`BCN_PROTECTION_SUPPORT`) | 外部模块 |
| `StateMachineInit/SetAction/PerformAction` | 状态机框架 | `mlme.c` [正确] |
| `IS_ENTRY_PEER_AP` / `IS_ENTRY_REPEATER` / `IS_REPT_LINK_UP` / `IS_ENTRY_NONE` / `IS_SW_STA` 等 | 宏 | `rtmp_def.h` 或相关头文件 |
| `IS_CIPHER_BIP_CMAC128/256/...` / `SET_CIPHER_BIP_...` / `CLEAR_CIPHER` | 宏 | 加密定义头文件 |
| `IS_AKM_*` 系列 | 宏 | AKM 定义头文件 |
| `VALID_UCAST_ENTRY_WCID` | 宏 | `rtmp_def.h` |

**没有发现声明了但找不到定义的外部符号** — 所有调用均有对应实现。

---

## 五、条件编译宏出现位置汇总

| 宏 | 文件 | 行号范围（pmf.c 内） |
|----|------|-------------------|
| `DOT11W_PMF_SUPPORT` | pmf.c | 23（文件入口 guard）到 2745（文件末尾 `#endif`） |
| `CONFIG_AP_SUPPORT` | pmf.c | 97, 116, 180, 242, 260, 305, 382, 392, 633, 645, 1090, 1107, 1293, 1302, 1460, 1470, 1695, 1751, 1821, 1823, 1847, 1953, 2062, 2102, 2159, 2180, 2229, 2250, 2286, 2307, 2343, 2361, 2390, 2451 |
| `APCLI_SUPPORT` | pmf.c | 99, 108, 244, 253, 1092, 1096, 1463, 1466, 1853, 1915, 2482, 2675 |
| `CONFIG_STA_SUPPORT` | pmf.c | 117, 123, 184, 187, 261, 267, 309, 312, 371, 380, 1086, 1087, 1109, 1115, 1437, 1438, 1450, 1451, 1472, 1476, 1699, 1827, 1829, 1954, 1955, 2036, 2103, 2145, 2182, 2203, 2252, 2273, 2308, 2330, 2363, 2381 |
| `SOFT_ENCRYPT` | pmf.c | 1160, 1269, 1370, 1396, 1397, 1522, 1528, 1731, 1735, 1891, 1899, 1979, 1988, 1995, 2031 |
| `SOFT_BIP_GMAC` | pmf.c | 1271, 1563, 1731, 1747, 1777, 1909, 1914, 1995, 2031 |
| `CFG_BIG_ENDIAN` | pmf.c | 1253, 1258, 1287, 1290, 1357, 1367, 1406, 1415 |
| `RT_CFG80211_SUPPORT` | pmf.c | 804, 805, 2054, 2149, 2334, 2384 |
| `CONFIG_HOTSPOT_R3` | pmf.c | 808, 814 |
| `BCN_PROTECTION_SUPPORT` | pmf.c | 618, 619, 629, 642, 643, 657, 665, 2677, 2744 |
| `MAC_REPEATER_SUPPORT` | pmf.c | 384, 390 |
| `APCLI_CFG80211_SUPPORT` | pmf.c | 间接（通过 mlme.c） |
| `MBSS_SUPPORT` | pmf.c | 间接（通过 mlme.c） |
| `SW_CONNECT_SUPPORT` | pmf.c | 2429, 2436 |
| `DPP_SUPPORT` | pmf.c | 2528, 2530 |
| `CFG80211_BYPASS` | pmf.c | 间接（通过 cmm_data.c） |

---

## 六、函数指针注册位置和调用位置

### 1. 状态机函数指针

| 函数指针 | 注册位置 | 注册方式 | 调用位置 |
|---------|---------|---------|---------|
| `PMF_PeerAction` | `action.c:93` | `StateMachineSetAction(S, ACT_IDLE, MT2_PEER_PMF_CATE, PMF_PeerAction)` | `mlme.c:6299` — `StateMachinePerformAction` 通过 `TransFunc[]` 查表调用 |
| `PeerSpectrumAction` | `action.c:68` | StateMachineSetAction | 同上 |
| `PeerQOSAction` | `action.c:69` | StateMachineSetAction | 同上 |
| `PeerBAAction` | `action.c:72` | StateMachineSetAction | 同上 |
| `PeerHTAction` | `action.c:73` | StateMachineSetAction | 同上 |
| `PeerVHTAction` | `action.c:75` | StateMachineSetAction | 同上 |
| `PeerPublicAction` | `action.c:81,82` | StateMachineSetAction | 同上 |
| `PeerRMAction` | `action.c:83` | StateMachineSetAction | 同上 |
| `peer_twt_action` | `action.c:100` | StateMachineSetAction | 同上 |
| `MlmeInvalidAction` | `action.c:86` | StateMachineSetAction | 同上 |

### 2. 定时器回调函数指针

| 函数指针 | 注册位置 | 注册方式 | 调用位置 |
|---------|---------|---------|---------|
| `PMF_SAQueryTimeOut` | `a4_conn.c:941` + `rtmp_timer.c:39` | `RTMPInitTimer(pAd, &SAQueryTimer, GET_TIMER_FUNCTION(PMF_SAQueryTimeOut), ...)` + `BUILD_TIMER_FUNCTION` | 超时触发 → `pmf.c:358` |
| `PMF_SAQueryConfirmTimeOut` | `a4_conn.c:942` + `rtmp_timer.c:40` | `RTMPInitTimer(pAd, &SAQueryConfirmTimer, GET_TIMER_FUNCTION(PMF_SAQueryConfirmTimeOut), ...)` + `BUILD_TIMER_FUNCTION` | 超时触发 → `pmf.c:399` |

### 3. EXPORT_SYMBOL

本模块（pmf.c）中的所有函数均为 `VOID` 或 `BOOLEAN`/`INT` 返回值类型，**未使用任何 `EXPORT_SYMBOL`** 标注。所有函数均通过头文件 `pmf.h` 跨文件访问。

---

## 七、返回值未检查的位置

| 位置 | 函数调用 | 返回值类型 | 说明 |
|------|---------|-----------|------|
| **pmf.c:282** | `MiniportMMRequest(pAd, QID_MGMT, pOutBuffer, FrameLen, NULL)` | `NDIS_STATUS` | **未检查** — 在 `PMF_PeerSAQueryReqAction` 中，发出 SA Query Response 后直接 `os_free_mem`，不确认是否发送成功 |
| **pmf.c:150** | `MiniportMMRequest(pAd, QID_MGMT, pOutBuffer, FrameLen, NULL)` | `NDIS_STATUS` | **仅在 152 行判断 `== NDIS_STATUS_SUCCESS` 后打日志，未做失败处理** — 在 `PMF_MlmeSAQueryReq` 中 |
| **pmf.c:1372** | `PMF_CalculateBIPCMAC(...)` | `BOOLEAN` | **在 `PMF_EncapBIPAction` 中未检查返回值** — 假定 BIP CMAC 计算总是成功 |
| **pmf.c:1383, 1388** | `PMF_CalculateBIPGMAC(...)` | `BOOLEAN` | **同上** — GMAC 计算返回值未检查 |
| **pmf.c:1524** | `PMF_CalculateBIPCMAC(...)` | `BOOLEAN` | **在 `PMF_ExtractBIPAction` 的 `SOFT_ENCRYPT` 分支中未检查** |
| **pmf.c:1538, 1544** | `PMF_CalculateBIPGMAC(...)` | `BOOLEAN` | **在 `PMF_ExtractBIPAction` 中未检查** |
| **pmf.c:243-282** | `os_alloc_mem` | 隐式 | 已检查 `pOutBuffer == NULL` 后 return，**但 `PMF_PeerSAQueryReqAction` 中若 BIP CMAC 计算失败，静默返回 PMF_ENCAP_BIP_FAILURE 但不向上传播** |
| **`common/cmm_data.c:3966`** | `PMF_PerformRxFrameAction(pAd, pRxBlk)` | `BOOLEAN` | **返回值被检查** (`== FALSE ? goto done`) — 此处正确处理 |
| **`PMF_PerformTxFrameAction`** | 整体 | `BOOLEAN` | **始终返回 TRUE** — 即使内部调用 `PMF_EncapBIPAction` 失败，也仅打日志或设置 prot=2，不向调用者报告错误 |

---

## 八、错误被静默消耗的位置

| 位置 | 错误场景 | 处理方式 |
|------|---------|---------|
| pmf.c:76-78 | `!pEntry` | 打 ERROR 日志 + `return`（静默） |
| pmf.c:84-86 | `UsePMFConnect == FALSE` | 打 ERROR 日志 + `return`（静默） |
| pmf.c:88-89 | `SAQueryStatus == SAQ_SENDING` | 不打印日志 + `return`（完全静默） |
| pmf.c:94-95 | `pOutBuffer == NULL` | 不打印日志 + `return`（完全静默） |
| pmf.c:189-194 | `!pEntry` in `PMF_PeerSAQueryReqAction` | 打 ERROR 日志 + `return`（静默） |
| pmf.c:198-203 | `UsePMFConnect == FALSE` in req | 打 ERROR 日志 + `return`（静默） |
| pmf.c:209 | MsgLen 不足 | 打 ERROR 日志 + `return`（静默） |
| pmf.c:217 | un-Protected SA Query Req | 打 ERROR 日志 + `return`（静默） |
| pmf.c:225 | OCI check fail | 打 ERROR 日志 + `return`（静默） |
| pmf.c:239-240 | `pOutBuffer == NULL` in req rsp | 不打印日志 + `return`（完全静默） |
| pmf.c:314-319 | `!pEntry` in rsp | 打 ERROR 日志 + `return`（静默） |
| pmf.c:323-328 | `UsePMFConnect == FALSE` in rsp | 打 ERROR 日志 + `return`（静默） |
| pmf.c:333-335 | MsgLen 不足 in rsp | 打 ERROR 日志 + `return`（静默） |
| pmf.c:342 | OCI check fail in rsp | 打 ERROR 日志 + `return`（静默） |
| pmf.c:506-509 | `m_buf == NULL` in `PMF_CalculateBIPCMAC` | 打 ERROR 日志 + `return FALSE`（调用者未检查） |
| pmf.c:546-549 | `m_buf == NULL` in `PMF_CalculateBIPGMAC` | 打 ERROR 日志 + `return FALSE`（调用者未检查） |
| pmf.c:1739-1740 | `PMF_EncapBIPAction` 返回非 SUCCESS | 仅打 ERROR 日志，继续执行 |
| pmf.c:439-442 | `pPmfCfg == NULL` in `PMF_AddBIPMIC` | 打 ERROR 日志 + `return FALSE`（调用者未显示检查） |
| pmf.c:452-455 | invalid IGTK cipher in `PMF_AddBIPMIC` | 打 ERROR 日志 + `return FALSE` |
| pmf.c:675-678 | unknown cipher in `insert_igtk_kde` | 打 ERROR 日志 + `return`（静默） |
| `PMF_EncapBIPAction` 中多个失败路径 (1308, 1313, 1325, 1333, 1378, 1392) | 各种 BIP 封装失败 | 打 ERROR 日志 + `return PMF_ENCAP_BIP_FAILURE`，调用者 `PMF_PerformTxFrameAction` 仅做日志 |
| `PMF_ExtractBIPAction` 中多个失败路径 (1446, 1456, 1479, 1492, 1499, 1549, 1558) | 各种 BIP 提取失败 | 打 ERROR 日志 + `return PMF_EXTRACT_BIP_FAILURE` |

**总体模式**：整个 PMF 模块使用"打印日志 + 返回/`return`"模式处理错误。几乎没有错误向上传播的机制。唯一例外是 `PMF_PerformRxFrameAction` 的返回值被 `cmm_data.c` 检查并丢弃帧，而 `PMF_PerformTxFrameAction` 始终返回 TRUE 从不报告失败。

---

## 九、涉及的其他模块名称

| 模块名称 | 关联说明 |
|---------|---------|
| **MLME 状态机框架**（`common/mlme.c`） | 动作帧调度核心 |
| **动作处理**（`common/action.c`） | 注册 PMF_PeerAction |
| **AP 数据路径**（`ap/ap_data.c`） | TX 帧 PMF 处理 |
| **STA 数据路径**（`sta/sta_data.c`） | TX 帧 PMF 处理 |
| **通用数据路径**（`common/cmm_data.c`） | RX 帧 PMF 处理入口 |
| **A4 连接管理**（`common/a4_conn.c`） | SA Query 定时器初始化 |
| **定时器框架**（`common/rtmp_timer.c`, `include/rtmp_timer.h`） | BUILD/DECLARE_TIMER_FUNCTION |
| **安全核心**（`common/security/cmm_sec.c`） | OCI IE 构建/解析 |
| **WPA 框架**（`common/security/cmm_wpa.c`） | KDE 构建、RSN IE 提取 |
| **加密原语**（`AES_CMAC/GMAC/CCMP`） | BIP/CCMP 加解密（条件编译） |
| **MAC 表管理**（`MacTableLookup/Lookup2/entry_get/delete`） | 设备查找和管理 |
| **芯片 HIF 抽象层**（`IS_HIF_TYPE`, `AsicBssInfoUpdate`） | 硬件交互 |
| **cfg80211 接口层**（`RT_CFG80211_SUPPORT` 代码块） | 配置接口 |
| **中继器模块**（`MAC_REPEATER_SUPPORT` 代码块） | 中继模式支持 |
| **信标保护模块**（`BCN_PROTECTION_SUPPORT` 代码块） | BIGTK 和 MME |

---

## 十、关键发现总结

1. **帧丢失风险**：`MiniportMMRequest` 在行 282 的返回值被完全忽略 — 即使发送失败，SA Query Response 也不重试或上报。
2. **静默丢弃**：内存分配失败（`os_alloc_mem` 返回 NULL）在 `PMF_PeerSAQueryReqAction:239` 和 `PMF_MlmeSAQueryReq:94` 处直接 `return`，除 `PMF_MlmeSAQueryReq` 外均不打印日志。
3. **TX 路径无错误传播**：`PMF_PerformTxFrameAction` 始终返回 TRUE，内部 BIP 封装失败仅打日志并设 `prot=2`（HW 处理），不通知调用者。
4. **BIP MIC 计算返回值未检查**：`PMF_CalculateBIPCMAC`/`PMF_CalculateBIPGMAC` 的 BOOLEAN 返回值在 `PMF_EncapBIPAction` 和 `PMF_ExtractBIPAction` 的所有分支中均未被检查。
5. **Timer 初始化仅一处**：SAQueryTimer 和 SAQueryConfirmTimer 仅在 `a4_conn.c:941-942` 初始化，未在其他 entry 初始化路径（如 `MacTableInsertEntry`）中看到 — 可能存在遗漏。
6. **CONFIG_STA_SUPPORT + NOT_ROBUST_GROUP_FRAME**（行 1972-1976）：若 entry 有 PMF 且收到未保护的组帧，则 `return FALSE`（丢弃帧）— 硬丢弃，不触发 SA Query。
