# 补断 — 关联请求 FT + 状态迁移子函数追溯报告

**日期**: 2026-07-12  
**目标范围**: 
1. `FT_AssocReqHandler` — 802.11r FT 快速切换关联请求处理
2. `wdev_do_conn_act` — 关联后状态迁移（PortSecured、BA 会话、事件通知）

---

## 目标 1: FT_AssocReqHandler

### 定义位置
**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/ft/ft.c`  
**行号**: 741–851（110 行）  

### 函数原型
```c
USHORT FT_AssocReqHandler(
    IN PRTMP_ADAPTER pAd,
    IN BOOLEAN isReassoc,
    IN PFT_CFG pFtCfg,
    IN PMAC_TABLE_ENTRY pEntry,
    IN PFT_INFO pPeer_FtInfo,
    IN UCHAR *rsnxe,
    IN UCHAR rsnxe_len,
    OUT PFT_INFO pFtInfoBuf);
```

### 调用点
`ap_mgmt_assoc.c:2519`（在 `DOT11R_FT_SUPPORT` 条件编译块内）

```c
StatusCode = FT_AssocReqHandler(pAd, isReassoc, pFtCfg, pEntry,
                                &ie_list->FtInfo,
                                ie_list->rsnxe_ie,
                                ie_list->rsnxe_ie_len,
                                FtInfoBuf);
```

前提条件（行 2510–2514）：
- `pEntry->func_tb_idx < pAd->ApCfg.BssidNum`
- MLO 情况下非 reassoc
- `pFtCfg->FtCapFlag.Dot11rFtEnable` 已使能
- `StatusCode == MLME_SUCCESS`

### 执行流程

```
FT_AssocReqHandler(ft.c:741)
│
├─ 初始化 statusCode = MLME_SUCCESS, 清空 pFtInfoBuf
│
├─ if (pFtCfg->FtCapFlag.Dot11rFtEnable && pPeer_FtInfo->MdIeInfo.Len != 0) {
│     │  // 是 FT 客户端
│     │
│     ├─ if (MDID 不匹配) → statusCode = FT_STATUS_CODE_INVALID_MDIE (54)
│     │
│     └─ else {
│           ├─ if (!IS_FT_STA(pEntry))
│           │     → 复制 MDIE 到 pEntry（首次关联）
│           │
│           └─ if (pPeer_FtInfo->RSNIE_Len != 0) {
│                 │  // RSN 下的 FT 过程
│                 │
│                 ├─ if (pPeer_FtInfo->FtIeInfo.Len > 0) {
│                 │     // reassoc：有 FTIE
│                 │     FT_AssocReqRsnValidation(pAd, pEntry, pPeer_FtInfo,
│                 │                               rsnxe, rsnxe_len, pFtInfoBuf)
│                 │     → 失败则直接 return
│                 │     → 更新 GTK/IGTK/OCI/BIGTK 长度
│                 │   }
│                 │
│                 ├─ R0KHID:
│                 │   isReassoc? → 从 Peer FtIeInfo 复制
│                 │             : → 从 pFtCfg 获取
│                 │
│                 ├─ R1KHID:
│                 │   HOSTAPD_11R_SUPPORT? → pFtCfg->FtR1khId
│                 │                      : → wdev->bssid
│                 │
│                 │   长度累加到 ft_len
│                 └─ pFtInfoBuf->FtIeInfo.Len = ft_len
│             }
│
│         // 准备 MDIE 用于关联响应
│         pFtInfoBuf->MdIeInfo.MdId = pFtCfg->FtMdId
│         pFtInfoBuf->MdIeInfo.FtCapPlc = Peer & Local
│         pFtInfoBuf->MdIeInfo.Len = 3
│       }
│   }
│
└─ return statusCode
```

### 关键子函数：FT_AssocReqRsnValidation

**声明**: `ft.c:68-74`  
在 RSN 下验证 FT 关联请求的 RSN IE 合法性。若返回非 `MLME_SUCCESS`，`FT_AssocReqHandler` 直接返回错误。

### 错误路径
| 条件 | 返回值 |
|---|---|
| `MDID` 不匹配 | `FT_STATUS_CODE_INVALID_MDIE` (54) |
| `FT_AssocReqRsnValidation` 失败 | 传递其错误码 |
| 成功 | `MLME_SUCCESS` (0) |

### 条件编译
整个函数包围在：
- `#ifdef DOT11R_FT_SUPPORT`（文件级，行 26）
- `#ifdef CONFIG_AP_SUPPORT`（文件级，行 31）
- `HOSTAPD_11R_SUPPORT` 影响 R1KHID 取值路径

### 调用后的处理（ap_mgmt_assoc.c:2525-2532）
```c
if (StatusCode != MLME_SUCCESS)
    wapp_assoc_fail = FT_ERROR;
if (StatusCode == 0xFFFF)  // 静默丢弃
    goto LabelOK;
```

---

## 目标 2: wdev_do_conn_act

### 定义位置
**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/wdev.c`  
**行号**: 1148–1183（36 行）  

### 函数原型
```c
INT wdev_do_conn_act(struct wifi_dev *wdev, struct _MAC_TABLE_ENTRY *entry);
```

### 调用点（6 处）
| 位置 | 场景 |
|---|---|
| `ap_mgmt_assoc.c:3490` | AP 侧关联成功后 → 主要 AP 路径 |
| `fsm_assoc.c:2645` | AP hostapd 模式关联成功 |
| `sta_mgmt_sync.c:336` | STA 侧 IBSS 合并 |
| `sta_mgmt_cntl.c:2468` | STA 侧关联确认 → **主要 STA 路径** |
| `ap_wds.c:537` | WDS 连接 |
| `cmm_asic_mt_fmac.c:1118` | FMAC 固件路径 |

### 执行流程

```
wdev_do_conn_act(wdev.c:1148)
│
├─ if (DOT11_EHT_BE && entry->mlo.mlo_en) {
│     │  // MLO 路径
│     ├─ wdev_type == WDEV_TYPE_AP:
│     │   if (!entry->mlo.is_setup_link_entry) → return TRUE (跳过非 setup link)
│     │   获取 mld_sta_idx
│     │   → bss_mngr_mld_conn_act(wdev, mld_sta_idx)
│     │
│     └─ wdev_type == WDEV_TYPE_STA:
│         → sta_mld_connect_act(wdev, entry)
│   }
│
└─ else {
      // 非 MLO 路径
      → wdev->wdev_ops->conn_act(wdev, entry)
    }
```

---

### 子路径 2a: AP 非 MLO → wdev_ops->conn_act

注册于 `ap/ap_data.c:5386`  
实际函数: **`ap_conn_act`**（`ap/ap.c:9332`）

```
ap_conn_act(ap.c:9332)
│
├─ wifi_sys_conn_act(wdev, entry)    ← 核心操作
│
├─ entry->EntryState == ENTRY_STATE_SYNC:
│   → entry->WtblSetFlag = TRUE
│   → RTMP_OS_COMPLETE(&entry->WtblSetDone)  ← 通知等待方
│
├─ tr_entry 有效:
│   → chip_ra_init(ad, entry)           ← Rate Adaptation 初始化
│   → ap_set_wireless_sta_configs()      ← WiFi 认证 per-peer 配置
│   → ap_set_wireless_bss_configs()      ← WiFi 认证 per-BSS 配置
│
└─ return TRUE
```

---

### 子路径 2b: STA 非 MLO → wdev_ops->conn_act

注册于 `sta/sta.c:3001`, `sta/sta_data.c:2383`  
实际函数: **`wifi_sys_conn_act`**（`common/wifi_sys_info.c:1332`）

STA 侧关联后完整序列（`sta_mgmt_cntl.c:2464-2516`）:

```
... 关联响应处理完成 ...

1. wdev_do_linkup(wdev, pEntry)           ← 链路建立
2. wdev_do_conn_act(&pStaCfg->wdev, pEntry)
   │
   └─ wifi_sys_conn_act(wdev.c:1332)
        │
        ├─ entry->EntryState = ENTRY_STATE_SYNC
        ├─ starec_feature_decision()         ← STA 功能决策
        ├─ starec_security_decision()        ← ★ PortSecured 状态决策
        ├─ fill_starec()                     ← 填充 STA 记录
        ├─ sta_rec->ConnectionState = state  ← 即为 security_decision 的结果
        │
        ├─ WDEV_TYPE_AP: 分配 PEER_LINKUP_HWCTRL
        │
        └─ HW_WIFISYS_PEER_LINKUP(ad, wsys)  ← HW 层面链路建立
             │
             └─ 内部触发 starec upload & security 配置到固件

3. WH_EVENT_NOTIFIER(行2508-2516):
   if (PortSecured == SECURED)
     → GetEventNotiferHook(WHC_DRVEVNT_EXT_UPLINK_STAT)
     → 发送 WHC_UPLINK_STAT_CONNECTED 事件

4. TRxxx / BA 会话: 后续由 HW 链路建立回调触发
```

---

### PortSecured 状态决策

**函数**: `starec_security_decision`（`wifi_sys_info.c:871-941`）

| wdev_type | PortSecured 状态 | 输出 state |
|---|---|---|
| **AP** | `NOT_SECURED` + (WPA \|\| 802.1X \|\| CFG1x \|\| WSC) | `STATE_CONNECTED`（未安全） |
| **AP** | `SECURED` \|\| `NOT_SECURED`(open) | `STATE_PORT_SECURE`（已安全） |
| **AP** + `FAST_EAPOL_WAR` + open | - | 先 `STATE_CONNECTED` → 后 `STATE_PORT_SECURE` |
| **STA** | `NOT_SECURED` + WPA | `STATE_CONNECTED` |
| **STA** | `SECURED` | `STATE_PORT_SECURE` |
| **其他** | — | `STATE_PORT_SECURE` |

**关键**: AP 侧 open 安全模式下，`STATE_PORT_SECURE` 的同时会调用 `CheckBMCPortSecured()` 更新组播端口。

---

### 子路径 2c: AP MLO → bss_mngr_mld_conn_act

```
wdev_do_conn_act(wdev)
  → bss_mngr_mld_conn_act(wdev, mld_sta_idx)
       (bss_mngr_main.c:2105)
    → bmgr_ops.bmgr_mld_conn_act(wdev->if_dev, mld_sta_idx)
         [bmgr_mld_conn_act = bss_mngr_con_mld_conn_act]
         (bss_mngr.c:4973)
       │
       ├─ 遍历所有 link (0..BAND_MAX)
       │   for each active link:
       │     → event_ops->bmgr_event_mld_conn_act()
       │         [bmgr_event_mld_conn_act = bss_mngr_event_conn_act]
       │         (bss_mngr_main.c:449)
       │       │
       │       └─ wdev->wdev_ops->conn_act(wdev, pEntry)
       │           = ap_conn_act (ap.c:9332)
       │           → 同上非 MLO 路径
       └─ return ret
```

### 子路径 2d: STA MLO → sta_mld_connect_act

```
wdev_do_conn_act(wdev, entry)
  → sta_mld_connect_act(wdev, entry)
       (mld_link_mgr.c:2071)
     │
     ├─ 找到匹配的 link entry
     ├─ 遍历所有 active link:
     │   for each active link:
     │     → pCurwdev->wdev_ops->conn_act(pCurwdev, pCurEntry)
     │         = wifi_sys_conn_act → 同上
     └─ return 0
```

---

## BA 会话启动

BA（Block ACK）会话不是由 `wdev_do_conn_act` 直接触发。它在链路建立（`wdev_do_linkup`）后的后续流程中启动：

1. **硬件路径**: `HW_WIFISYS_PEER_LINKUP` 成功后，固件/HMAC 发起 ADDBA 协商
2. **软件路径**: `ba_action.c` 中的 ADDBA 请求/响应处理
3. **MLO BA**: 通过 `bmgr_ops` 中的 BA 管理函数集：
   - `bmgr_mld_ba_ori_setup` = `bss_mngr_con_mld_ba_ori_setup`
   - `bmgr_mld_ba_resrc_ori_add`
   - `bmgr_mld_ba_resrc_rec_add`
   - `bmgr_mld_ba_add_to_asic`

---

## 事件通知

STA 侧关联成功后的事件通知链（`sta_mgmt_cntl.c:2508-2516`）：

```c
#ifdef WH_EVENT_NOTIFIER
if ((result == TRUE) && pEntry && tr_entry
    && (tr_entry->PortSecured == WPA_802_1X_PORT_SECURED)) {
    pEventHdlrHook = GetEventNotiferHook(WHC_DRVEVNT_EXT_UPLINK_STAT);
    if (pEventHdlrHook && pEntry->wdev)
        pEventHdlrHook(pAd, pEntry, WHC_UPLINK_STAT_CONNECTED);
}
#endif
```

同时 AP 侧通过 `CFG80211_ApStaDelSendEvent` 发送 cfg80211 事件给用户态。

---

## FT + conn_act 交互全景图

```
AP 收到 (Re)Association Request
  │
  ├─ parse IEs, sanity check
  │
  ├─ [DOT11R_FT_SUPPORT] pFtCfg->Dot11rFtEnable
  │   → FT_AssocReqHandler(ft.c:741)
  │     ├─ MDIE 验证
  │     ├─ RSN 验证 → FT_AssocReqRsnValidation
  │     ├─ R0KH/R1KH 信息填充
  │     └─ 返回状态码
  │
  ├─ 构建并发送 Association Response
  │
  └─ if (StatusCode == MLME_SUCCESS && SST_ASSOC)
       │
       ├─ wdev_do_conn_act(wdev, pEntry)  ← ★ 连接行为
       │   │
       │   ├─ wifi_sys_conn_act()
       │   │   ├─ starec_security_decision()  ← PortSecured 设置
       │   │   ├─ fill_starec()               ← STA 记录填充
       │   │   └─ HW_WIFISYS_PEER_LINKUP()    ← HW 链路建立
       │   │
       │   └─ [MLO] 多 link 遍历 + conn_act per link
       │
       ├─ [DOT11R_FT] FT 授权 (MIC 验证通过后)
       │   ├─ PortSecured = WPA_802_1X_PORT_SECURED
       │   ├─ 安装 PTK 密钥
       │   └─ GTK/IGTK 处理
       │
       └─ [后续] BA 会话启动（HW 回调触发）
```

---

## 关键行号汇总

| 函数 | 文件 | 行号 |
|---|---|---|
| `FT_AssocReqHandler` | `feature/ft/ft.c` | 741–851 |
| `FT_AssocReqRsnValidation` | `feature/ft/ft.c` | 68（声明） |
| `FT_AssocReqHandler` 调用点 | `common/fsm/ap_mgmt_assoc.c` | 2519 |
| FT 后续密钥安装 | `common/fsm/ap_mgmt_assoc.c` | 3496–3550+ |
| `wdev_do_conn_act` | `common/wdev.c` | 1148–1183 |
| `ap_conn_act` | `ap/ap.c` | 9332–9386 |
| `wifi_sys_conn_act` | `common/wifi_sys_info.c` | 1332–1446 |
| `starec_security_decision` | `common/wifi_sys_info.c` | 871–941 |
| `bss_mngr_mld_conn_act` | `common/bss_mngr/bss_mngr_main.c` | 2105–2119 |
| `bss_mngr_con_mld_conn_act` | `common/bss_mngr/bss_mngr.c` | 4973–5040 |
| `bss_mngr_event_conn_act` | `common/bss_mngr/bss_mngr_main.c` | 449–469 |
| `sta_mld_connect_act` | `common/mld_link_mgr.c` | 2071–2106 |
| STA 关联确认 + conn_act 调用 | `common/fsm/sta_mgmt_cntl.c` | 2464–2516 |

---

## 备注

- 非 MLO 路径中，AP 和 STA 的 `conn_act` 最终都委托给 `wifi_sys_conn_act`
- `FT_AssocReqHandler` 只负责 FT 认证/密钥派生，不涉及 `wdev_do_conn_act`
- PortSecured 的真正设置在 `starec_security_decision()`，之后通过 `HW_WIFISYS_PEER_LINKUP` 写到固件
- BA 会话启动在更底层的 HW 链路建立回调中，非本追溯链的直接范围
- 条件编译标记：`DOT11R_FT_SUPPORT`、`DOT11_EHT_BE`、`FAST_EAPOL_WAR`、`WH_EVENT_NOTIFIER`、`HOSTAPD_11R_SUPPORT`、`SW_CONNECT_SUPPORT`
