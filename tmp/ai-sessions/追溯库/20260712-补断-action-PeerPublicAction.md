# 追溯报告：PeerPublicAction handler 补断分析

## 入口信息

- **文件**: `common/action.c:1229`
- **原型**: `VOID PeerPublicAction(RTMP_ADAPTER *pAd, MLME_QUEUE_ELEM *Elem)`
- **注册位置**: 
  - `action.c:81` → `StateMachineSetAction(S, ACT_IDLE, MT2_PEER_PUBLIC_CATE, (STATE_MACHINE_FUNC)PeerPublicAction)`
  - `action.c:82` → `StateMachineSetAction(S, ACT_IDLE, MT2_PEER_PD_CATE, (STATE_MACHINE_FUNC)PeerPublicAction)`
  - `action.c:111` → `StateMachineSetAction(S, ACT_IDLE, CATEGORY_PD, (STATE_MACHINE_FUNC)PeerPublicAction)`
- **消息类型映射**: `MT2_PEER_PUBLIC_CATE=4` (Public Action), `MT2_PEER_PD_CATE=9` / `CATEGORY_PD=9` (Protected Dual of Action, 802.11w)

---

## 调用链编号-001: GasEnable

| 项目 | 值 |
|---|---|
| **入口** | `common/action.c:1229` → `feature/hs_r2/gas.c:1366` |
| **签名** | `BOOLEAN GasEnable(IN PRTMP_ADAPTER pAd, IN MLME_QUEUE_ELEM * Elem)` |
| **条件宏** | `#if defined(WAPP_SUPPORT) && defined(CONFIG_AP_SUPPORT) && defined(CONFIG_DOT11U_INTERWORKING)`（整个函数体被包裹，除`#endif`外无else分支） |
| **调用者代码摘要** | 遍历 `MBSSID[APIndex]`，用 `GASFrame->Hdr.Addr1`（DA）匹配 `wdev.bssid` |
| **返回值处理** | 返回 `pGASCtrl->b11U_enable`。调用处作为 `if (!GasEnable(...))` 条件，正常检查 |
| **异常路径** | 无匹配 MBSSID 时 pGASCtrl 为 NULL，返回 FALSE |
| **关键变量** | `pGASCtrl` 指向 `pAd->ApCfg.MBSSID[APIndex].GASCtrl`；无锁保护 |
| **有条件声明无定义** | 当 `WAPP_SUPPORT+CONFIG_AP_SUPPORT+CONFIG_DOT11U_INTERWORKING` 未全定义时，函数体为空（`#ifdef CONFIG_AP_SUPPORT` 块内），无法返回 BOOLEAN——编译器错误 |
| **附加说明** | GasEnable 的调用受外层 `if (!pAd->bDppEnable)` 保护（当 `DPP_SUPPORT` 定义时）。即 DPP 开启时跳过 GasEnable 检查。 |

---

## 调用链编号-002: ReceiveGASInitReq

| 项目 | 值 |
|---|---|
| **入口** | `common/action.c:1229` → `feature/hs_r2/gas.c:483` |
| **签名** | `VOID ReceiveGASInitReq(IN PRTMP_ADAPTER pAd, IN MLME_QUEUE_ELEM * Elem)` |
| **条件宏** | `#ifdef CONFIG_AP_SUPPORT`（在 `#if defined(WAPP_SUPPORT) && defined(CONFIG_AP_SUPPORT) && defined(CONFIG_DOT11U_INTERWORKING)` case 内） |
| **调用者代码摘要**(action.c:1265-1271) | 若 `GasEnable || bDppEnable` 则调用 |
| **返回值处理** | VOID，调用处不检查 |
| **逻辑路径** | ① DPP_SUPPORT 路径（line 501-518）：检查 OUI+子类型，若 bDppEnable 则调用 `wext_send_dpp_action_frame` 后 return → ② 主路径（line 521-658）：遍历 MBSSID 查找匹配 → 锁 GASPeerList → 分配/查找 GASPeerEntry → 分配 Event → 调用 `SendAnqpReqEvent` → 调用 `SendGASIndication` → `os_free_mem(Buf)` |
| **异常路径** | line 533: pGASCtrl NULL → return ∥ line 570: 分配 GASPeerEntry 失败 → return ∥ line 592/606: timer init 后 entry NULL → return ∥ line 620: 分配 Event Buf 失败 → **goto error**（释放GASPeerEntry） |
| **锁** | `GASPeerListLock`：line 539 lock / 547 unlock；line 557 lock / 563 unlock；line 613 lock / 615 unlock |
| **内存** | line 568 `os_alloc_mem` GASPeerEntry（未释放走 error 时在 660-661 释放）；line 618 `os_alloc_mem` Event（error 时不释放 Buf——在 1042 由 ReceiveGASCBReq 的 error 标号释放？不，这是在不同函数内。line 657 正常路径 `os_free_mem(Buf)`，但 error 标号 659-661 只释放 GASPeerEntry，不释放 Buf——因为 Buf 此时还没分配） |

---

## 调用链编号-003: ReceiveGASCBReq

| 项目 | 值 |
|---|---|
| **入口** | `common/action.c:1229` → `feature/hs_r2/gas.c:915` |
| **签名** | `VOID ReceiveGASCBReq(IN PRTMP_ADAPTER pAd, IN MLME_QUEUE_ELEM * Elem)` |
| **条件宏** | 同 GAS 链 |
| **调用者代码摘要**(action.c:1284-1296) | DPP_SUPPORT 时先调 `DPP_ReceiveGASCBReq`（无返回值），然后若 `GasEnable` 则调此函数 |
| **返回值处理** | VOID，调用处不检查 |
| **逻辑路径** | ① DPP_SUPPORT 路径（line 932-942）：bDppEnable && bDppGasInitReqRecived → 直接 return → ② 主路径：遍历 MBSSID 匹配 → 锁 GASPeerList 查找 GASPeerEntry → 根据 `IsGASCBReqMore` 分三路调 `SendGASCBRsp` → 若未找到则创建新 GASPeerEntry 再调 `SendGASCBRsp` |
| **异常路径** | line 951: pGASCtrl NULL → return ∥ line 959: 分配 Buf 失败 → return ∥ line 999: 分配 GASPeerEntry 失败 → **goto error**（释放 Buf） |
| **锁** | `GASPeerListLock`：line 970 lock / 981 unlock；line 1012 lock / 1014 unlock |
| **内存** | line 957 `os_alloc_mem` Buf（error 时 line 1042 释放）；line 997 `os_alloc_mem` GASPeerEntry（正常路径不释放——加入链表） |

---

## 调用链编号-004: DPP_ReceiveGASInitRsp / DPP_ReceiveGASCBResp / DPP_ReceiveGASCBReq

| 项目 | 值 |
|---|---|
| **入口** | `common/action.c:1229` → `feature/hs_r2/gas.c:421/461/442` |
| **签名** | 全部 `VOID (... MLME_QUEUE_ELEM * Elem)` |
| **条件宏** | 全部 `#ifdef DPP_SUPPORT`，且在 `#ifdef CONFIG_AP_SUPPORT && WAPP_SUPPORT && CONFIG_DOT11U_INTERWORKING` 的 case 块内 |
| **调用者代码摘要** | 三个函数分别匹配 `ACTION_GAS_INIT_RSP`(line 1276)、`ACTION_GAS_CB_RSP`(line 1279)、`ACTION_GAS_CB_REQ`(line 1285) |
| **返回值处理** | 全部 VOID，调用处不检查 |
| **共同逻辑** | 检查帧内容的 OUI 和子类型匹配；若 `pAd->bDppEnable` 则调 `wext_send_dpp_action_frame` 后 return；否则仅日志后 return |
| **异常路径** | DPP 未启用时静默丢弃（仅日志） |

---

## 调用链编号-005: ReceiveFTMReq

| 项目 | 值 |
|---|---|
| **入口** | `common/action.c:1229` → `feature/ftm/ftm.c:2655` |
| **签名** | `VOID ReceiveFTMReq(IN PRTMP_ADAPTER pAd, IN MLME_QUEUE_ELEM * Elem)` |
| **条件宏** | `#ifdef FTM_SUPPORT` |
| **调用者代码摘要**(action.c:1322-1330) | 检查 `Elem->wdev->FtmCtrl.FTMResp == true` 后调用 |
| **返回值处理** | VOID，调用处不检查 |
| **错误路径** | line 2668: Elem NULL → return ∥ line 2671: 帧太短 → return ∥ line 2678: wdev NULL → return ∥ line 2689: FtmEntryGet 无条目 → return ∥ line 2702-2704: FtmRequestHandler 返回 FALSE → return |
| **关键内部调用** | `FtmEntryGet`、`ftm_get_mac_entry_by_wcid`、`FtmRequestHandler`（返回值已检查）|
| **EXPORT_SYMBOL** | 无 |

---

## 调用链编号-006: wext_send_dpp_action_frame

| 项目 | 值 |
|---|---|
| **入口** | `common/action.c:1229/feature/hs_r2/gas.c` → `feature/wapp/wapp.c:1969` |
| **签名** | `void wext_send_dpp_action_frame(PRTMP_ADAPTER pAd, struct wifi_dev *wdev, const char *peer_mac_addr, UINT channel, const char *frm, UINT16 frm_len, BOOL is_gas)` |
| **条件宏** | `#ifdef DPP_SUPPORT` |
| **返回值处理** | VOID。内部调用 `cache_dpp_frame_rx_event`(void) 和 `wext_send_dpp_frame_rx_event`(void) 的返回值均未检查（也无需检查，二者皆 void） |
| **副作用** | 递增 `pAd->dpp_rx_frm_counter` |

---

## 调用链编号-007: hc_get_chip_cap

| 项目 | 值 |
|---|---|
| **入口** | `common/action.c:1229` → `hw_ctrl/hdev_ctrl.c:1636` |
| **签名** | `inline struct _RTMP_CHIP_CAP *hc_get_chip_cap(void *hdev_ctrl)` |
| **条件宏** | `#ifdef RACTRL_FW_OFFLOAD_SUPPORT`（在 `#ifdef CONFIG_AP_SUPPORT` 内） |
| **逻辑** | `hdev_ctrl → priv (pAd) → physical_dev → chip_cap` |
| **EXPORT_SYMBOL** | 第1644行：`EXPORT_SYMBOL(hc_get_chip_cap)` |
| **返回值处理** | 赋值给局部变量 `cap`，仅传入 `PeerBss2040CoexistAction` |

---

## 调用链编号-008: GetStaCfgByWdev

| 项目 | 值 |
|---|---|
| **入口** | `common/action.c:1229` → `common/mgmt/mgmt_entrytb.c:2308` |
| **签名** | `inline PSTA_ADMIN_CONFIG GetStaCfgByWdev(RTMP_ADAPTER *pAd, struct wifi_dev *pwdev)` |
| **条件宏** | `#ifdef CONFIG_STA_SUPPORT` |
| **逻辑** | 若 `wdev_type == WDEV_TYPE_STA` → 返回 `pwdev->func_dev`；若 `MAC_REPEATER_SUPPORT && WDEV_TYPE_REPEATER` → 返回主wdev的func_dev；否则返回 NULL |
| **返回值处理** | 赋值给 `pStaCfg`，仅传入 `PeerBss2040CoexistAction`（该函数内部**不检查 pStaCfg 是否为 NULL**——但 `PeerBss2040CoexistAction` 只在使用 CONFIG_STA_SUPPORT 路径的 HT 部分用到它） |
| **EXPORT_SYMBOL** | 无（inline） |

---

## 调用链编号-009: PeerBss2040CoexistAction (static)

| 项目 | 值 |
|---|---|
| **入口** | `common/action.c:1229` → `common/action.c:985` |
| **签名** | `static VOID PeerBss2040CoexistAction(RTMP_ADAPTER *pAd, MLME_QUEUE_ELEM *Elem, struct _RTMP_CHIP_CAP *cap, PSTA_ADMIN_CONFIG pStaCfg)` |
| **条件宏** | `#ifdef DOT11_N_SUPPORT && DOT11N_DRAFT3` |
| **调用者代码摘要**(action.c:1256-1258) | 直接调用，传入 cap 和 pStaCfg |
| **返回值处理** | VOID，调用处不检查 |
| **异常路径** | ① line 1003: VALID_UCAST_ENTRY_WCID 无效 → return ∥ ② line 1012: wdev NULL → return ∥ ③ line 1017: 非2.4G频段 → return ∥ ④ line 1024: 帧太短 → return ∥ ⑤ line 1032: 非APCLI → return ∥ ⑥ line 1044: bBssCoexEnable=0 或 bForty_Mhz_Intolerant=TRUE → return ∥ ⑦ line 1058: OpMode非AP → return |
| **潜在编译问题** | `cap` 和 `pStaCfg` 的声明分别受 `RACTRL_FW_OFFLOAD_SUPPORT` 和 `CONFIG_STA_SUPPORT` 保护，但 `PeerBss2040CoexistAction` 的调用仅受 `DOT11N_DRAFT3` 保护。若 `DOT11N_DRAFT3` 开启而 `CONFIG_AP_SUPPORT+RACTRL_FW_OFFLOAD_SUPPORT` 或 `CONFIG_STA_SUPPORT` 未开，会产生编译错误 |

---

## 调用链编号-010: ACTION_WIFI_DIRECT 处理 (action.c:1301-1319)

| 项目 | 值 |
|---|---|
| **DPP_SUPPORT 路径** | line 1302-1315：检查 NdisEqualMemory (OUI) + 子类型 → 若 bDppEnable 则调 `wext_send_dpp_action_frame` 后 break；否则仅日志后 break |
| **RT_CFG80211_SUPPORT 路径** | line 1316-1317：该 `#ifdef` 块内为**空**（仅有#endif），即 RT_CFG80211_SUPPORT 时无额外动作 |
| **非 DPP 帧行为** | 若 DPP_SUPPORT 定义但非 DPP 帧 → 落入空的 RT_CFG80211 块 → break |
| **无 DPP_SUPPORT 行为** | 直接落入空的 RT_CFG80211 块 → break；即 ACTION_WIFI_DIRECT 完全无操作 |

---

## 调用链编号-011: PeerPublicAction 入口前过滤逻辑 (action.c:1240-1251)

| 项目 | 值 |
|---|---|
| **条件表达式展开** | 当 WAPP+AP+DOT11U 全部定义时：`if (!pAd->bDppEnable) { if (!GasEnable) { if (!VALID_UCAST_ENTRY && (非FTM_REQ)) return; } }` |
| **WAPP+AP+DOT11U 不全定义时** | 仅执行 `if (!VALID_UCAST_ENTRY_WCID(pAd, Elem->Wcid)` → 对无效 WCID 且非 FTM 帧时 return |
| **FTM_SUPPORT 例外** | 当 FTM_SUPPORT 定义时，`ACTION_FTM_REQUEST` 绕过 `VALID_UCAST_ENTRY_WCID` 检查，允许来自未知 WCID 的 FTM 帧到达 handler |
| **return 的静默丢弃** | 所有 return 路径仅默默返回，无日志输出（此过滤路径无 MTWF_DBG 调用） |

---

## 宏定义展开

| 宏名 | 文件:行号 | 展开 |
|---|---|---|
| `VALID_UCAST_ENTRY_WCID(_pAd, _wcid)` | `rtmp_def.h:725` | `((_wcid) < GET_MAX_UCAST_NUM(_pAd))` |
| `GET_MAX_UCAST_NUM(_pAd)` | `rtmp_def.h:724` | `PD_GET_HW_UCAST_WTBL_MAX(_pAd->physical_dev)` |
| `NdisEqualMemory(S1, S2, L)` | `rt_linux.h:515` | `(!memcmp(Source1, Source2, Length))` |
| `IS_MAP_ENABLE(pAd)` | `map.h:25` | `((pAd->MAPMode != MAP_DISABLED) && (pAd->MAPMode != MAP_BS_2_0))` |
| `IS_MAP_CERT_ENABLE(pAd)` | `map.h:37` | `((pAd->MAPMode == MAP_CERT_MODE))` |
| `MTWF_DBG(...)` | `debug.h:437` | 空宏（release 编译时无效果） |
| `STATE_MACHINE_FUNC` | `mlme.h:1702` | `typedef VOID(*)(VOID * pAd, MLME_QUEUE_ELEM * Elem)`——函数指针，入参为 `VOID*` |
| `EXPORT_SYMBOL(hc_get_chip_cap)` | `hdev_ctrl.c:1644` | 导出内核符号 |

---

## 条件编译宏出现位置汇总（在 PeerPublicAction 内）

| 宏 | 行号 | 影响 |
|---|---|---|
| `CONFIG_STA_SUPPORT` | 1232-1234 | 定义 `pStaCfg`（仅用于 PeerBss2040CoexistAction） |
| `CONFIG_AP_SUPPORT` | 1235-1239 | 定义 `cap`（仅用于 PeerBss2040CoexistAction） |
| `RACTRL_FW_OFFLOAD_SUPPORT` | 1236-1238 | 定义 `cap` |
| `WAPP_SUPPORT && CONFIG_AP_SUPPORT && CONFIG_DOT11U_INTERWORKING` | 1240-1245 | 包裹 GasEnable 检查和 GAS 相关 case |
| `DPP_SUPPORT` | 1242-1243, 1268-1269, 1275-1282, 1285-1287, 1302-1315 | DPP 帧处理 |
| `FTM_SUPPORT` | 1248-1249, 1321-1331 | FTM 请求例外和 handler |
| `DOT11_N_SUPPORT && DOT11N_DRAFT3` | 1254-1260 | 20/40 BSS Coexistence 处理 |
| `RT_CFG80211_SUPPORT` | 1316-1317 | 空块（placeholder） |
| `MAP_R3` | 1289-1292 | MAP R3 模式检查（在 GasEnable 条件内） |

---

## 有条件声明无定义的函数名

| 函数名 | 条件 | 风险 |
|---|---|---|
| `hc_get_chip_cap` | 需 `RACTRL_FW_OFFLOAD_SUPPORT` 保护 | 若 `DOT11N_DRAFT3` 开启而无此宏，`cap` 未定义导致编译失败 |
| `GetStaCfgByWdev` | 需 `CONFIG_STA_SUPPORT` 保护 | 同上，`pStaCfg` 未定义 |
| `GasEnable` | 函数体在 `#ifdef CONFIG_AP_SUPPORT` 内 | 当 `CONFIG_AP_SUPPORT` 未定义时函数体不存在，编译错误 |

所有被调函数均有声明有定义，未发现声明无定义的情况。

---

## 返回值没被检查的地方

| 位置 | 函数调用 | 返回值类型 | 说明 |
|---|---|---|---|
| `action.c:1257` | `PeerBss2040CoexistAction` | `VOID` | 无返回值 |
| `action.c:1271` | `ReceiveGASInitReq` | `VOID` | 无返回值 |
| `action.c:1277` | `DPP_ReceiveGASInitRsp` | `VOID` | 无返回值 |
| `action.c:1280` | `DPP_ReceiveGASCBResp` | `VOID` | 无返回值 |
| `action.c:1286` | `DPP_ReceiveGASCBReq` | `VOID` | 无返回值 |
| `action.c:1294` | `ReceiveGASCBReq` | `VOID` | 无返回值 |
| `action.c:1306` | `wext_send_dpp_action_frame` | `VOID` | 无返回值 |
| `action.c:1325` | `ReceiveFTMReq` | `VOID` | 无返回值 |

以上均为 VOID 函数，返回值无需检查。

**有返回值的调用：**
- `GasEnable(pAd, Elem)` (line 1244/1266/1288)：返回 BOOLEAN，作为 if 条件检查 ✓
- `VALID_UCAST_ENTRY_WCID` (line 1246)：宏，作为 if 条件检查 ✓
- `NdisEqualMemory` (line 1303)：宏，作为 if 条件检查 ✓
- `IS_MAP_ENABLE` / `IS_MAP_CERT_ENABLE` (line 1290)：宏，作为 if 条件检查 ✓

---

## 错误被静默消耗的地方

| 位置 | 场景 | 处理方式 |
|---|---|---|
| `action.c:1251` | 无效 WCID（非FTM帧） | 无日志，直接 return |
| `action.c:1266-1271` | GasEnable 返回 FALSE 且 DPP 未开 | 不进入 `ReceiveGASInitReq`，无日志，直接 break |
| `action.c:1288-1294` | GasEnable 返回 FALSE | 不进入 `ReceiveGASCBReq`，无日志，直接 break |
| `action.c:1333-1335` | `default: break` | 未知 Action 码，无日志，静默丢弃 |
| `action.c:1301-1319` | ACTION_WIFI_DIRECT 非 DPP 帧且无 RT_CFG80211 | break，无日志，静默丢弃 |
| `gas.c:436, 455, 476` | DPP 禁用时收到 DPP 帧 | 仅 `MTWF_DBG` 日志（release 编译时被消除），静默丢弃 |

---

## 函数指针注册位置和调用位置

| 函数名 | 注册位置 | 注册类型 | 实际调用位置 |
|---|---|---|---|
| `PeerPublicAction` | `action.c:81` | MT2_PEER_PUBLIC_CATE → StateMachine | 通过 `StateMachinePerformAction` 由 MLME 框架调度 |
| `PeerPublicAction` | `action.c:82` | MT2_PEER_PD_CATE → StateMachine | 同上 |
| `PeerPublicAction` | `action.c:111` | CATEGORY_PD → StateMachine | 同上 |

函数指针类型 `STATE_MACHINE_FUNC` 定义为 `VOID(*)(VOID * pAd, MLME_QUEUE_ELEM * Elem)`。`PeerPublicAction` 被强制转换为该类型（参数 RTMP_ADAPTER* → VOID* 的 cast 在 ABIs 一致时安全，但编译器无法检查类型匹配）。

---

## 涉及的其他模块名称

| 模块 | 文件路径 |
|---|---|
| GAS (Generic Advertisement Service) | `feature/hs_r2/gas.c` |
| WAPP (Wireless Application Protocol Proxy) | `feature/wapp/wapp.c` |
| FTM (Fine Timing Measurement) | `feature/ftm/ftm.c` |
| MAP (Multi-AP) | `include/map.h` |
| DPP (Device Provisioning Protocol) | 分散在 `gas.c` / `wapp.c` |
| HDEV_CTRL (Hardware Device Control) | `hw_ctrl/hdev_ctrl.c` |
| MGMT Entry Table | `common/mgmt/mgmt_entrytb.c` |
| 802.11u Interworking | `feature/hs_r2/gas.c` |
| 802.11w Protected Management Frames | 通过 CATEGORY_PD 路由 |
| cfg80211 (Kernel无线配置) | 空的 `#ifdef RT_CFG80211_SUPPORT` 块 |

---

## 最后汇总

### 1. 调用链总条数：11 条
001 - GasEnable (feature/hs_r2/gas.c:1366)
002 - ReceiveGASInitReq (feature/hs_r2/gas.c:483)
003 - ReceiveGASCBReq (feature/hs_r2/gas.c:915)
004 - DPP_ReceiveGASInitRsp/CBReq/CBResp (feature/hs_r2/gas.c:421/442/461)
005 - ReceiveFTMReq (feature/ftm/ftm.c:2655)
006 - wext_send_dpp_action_frame (feature/wapp/wapp.c:1969)
007 - hc_get_chip_cap (hw_ctrl/hdev_ctrl.c:1636)
008 - GetStaCfgByWdev (common/mgmt/mgmt_entrytb.c:2308)
009 - PeerBss2040CoexistAction (common/action.c:985, static)
010 - ACTION_WIFI_DIRECT 处理 (common/action.c:1301)
011 - 入口前过滤逻辑 (common/action.c:1240)

### 2. 涉及文件清单（共 16 个）
```
common/action.c
common/action.h (声明)
common/mgmt/mgmt_entrytb.c
feature/hs_r2/gas.c
feature/ftm/ftm.c
feature/wapp/wapp.c
hw_ctrl/hdev_ctrl.c
include/action.h
include/gas.h
include/hdev_ctrl.h
include/map.h
include/mlme.h (STATE_MACHINE_FUNC typedef)
include/rt_config.h
include/rtmp.h
include/rtmp_def.h
include/os/rt_linux.h (NdisEqualMemory)
include/common/debug.h (MTWF_DBG, hex_dump)
```

### 3. 有条件声明无定义的函数名：无
所有调用函数均有声明有定义。

### 4. 条件编译宏出现位置汇总：共 11 处（见上方表格）

### 5. 所有函数指针注册位置和调用位置
`PeerPublicAction` 通过 `StateMachineSetAction` 注册在 3 个消息分类上，由 MLME 框架的 `StateMachinePerformAction` 统一调度。

### 6. 所有返回值没被检查的地方
所有非 VOID 返回值的调用均已检查（`GasEnable`, `VALID_UCAST_ENTRY_WCID`, `NdisEqualMemory`, `IS_MAP_ENABLE/CERT_ENABLE`）。所有 VOID 函数无需检查返回值。

### 7. 所有错误被静默消耗的地方
共 6 个静默丢弃点（见上文表格），其中多数在最外层过滤路径（无效WCID、未知Action码），产生的错误日志在 release 编译下不输出。

### 8. 涉及的其他模块名称
GAS、WAPP、FTM、MAP、DPP、HDEV_CTRL、MGMT、802.11u、802.11w、cfg80211（预留空块）
