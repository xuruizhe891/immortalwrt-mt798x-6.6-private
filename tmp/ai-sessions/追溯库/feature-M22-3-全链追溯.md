# MWDS 全链追溯报告

> **文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/mwds/mwds.c`（479 行）
> **文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/mwds.h`（95 行）
> **文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/a4_conn.c`（1094 行）
> **文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/a4_conn.h`（179 行）

---

## 1. 文件阅读进度

| 段 | 行范围 | 状态 |
|---|---|---|
| mwds.c §§1–150 (1-150) | 1–150 | [正确] 已读 |
| mwds.c §§2–150 (151–300) | 151–300 | [正确] 已读 |
| mwds.c §§3–179 (301–479) | 301–479 | [正确] 已读（全部 479 行） |
| mwds.h (全部) | 1–95 | [正确] 已读 |
| a4_conn.h (全部) | 1–179 | [正确] 已读 |
| a4_conn.c §§1–500 (1–500) | 1–500 | [正确] 已读 |
| a4_conn.c §§501–1000 (501–1000) | 501–1000 | [正确] 已读 |
| a4_conn.c §§1001–1094 (1001–end) | 1001–1094 | [正确] 已读（全部 1094 行） |
| routing_tab.h (全部) | 1–159 | [正确] 已读 |
| rules.mk | 1–4 | [正确] 已读 |

---

## 2. 条件编译分支全读（mwds.c）

| 宏 | 行范围 | 影响内容 | 分支结论 |
|---|---|---|---|
| `MWDS` | 28 | 整体文件保护 | 必须定义 |
| `DOT11_EHT_BE` | 32, 104, 126, 202, 227, 243, 267, 287, 300 | MLO 多链路场景——MLD MWDS 同步、MLD 链路遍历 | [正确] MLO + EHT 时启用 |
| `(else) /* no DOT11_EHT_BE */` | 152, 228, 268 | Legacy 单链路场景——直接调用 `a4_ap_peer_enable/disable` | [正确] 非 MLO 时的 fallback |
| `APCLI_SUPPORT` | 174, 271, 367, 379, 407, 419, 440, 449 | APClient 侧 MWDS——peer enable/disable、接口 init/deinit | APCLI 模式下启用 |
| `CONFIG_MAP_SUPPORT` | 114, 190 | MAP 共存优先级——MAP 连接时禁用 MWDS | MAP 场景启用 |
| `RT_CFG80211_SUPPORT` | 273, 343 | cfg80211 内核接口——`mtk_cfg80211_set_mwds_cap` | cfg80211 模式启用 |
| `WSC_AP_SUPPORT` | 630 (a4_conn.c) | WSC 进行中时拒绝 A4 使能 | AP WSC/WPS 场景 |

> **注**: `#ifdef` / `#ifndef` / `#else` / `#endif` 所有分支均已读取，没有遗漏。

---

## 3. 调用链追溯（完整链路，入口→有源码）

### 3.1 入口层（Kernel / Userspace / cfg80211）

```
[Kernel cfg80211] mtk_cfg80211_set_mwds_cap()         ← mwds.c:274
    cfg80211_ap.c / cfg80211_apcli.c                    ← 调用方
```

### 3.2 控制层（MWDS Enable/Disable）

```
mtk_cfg80211_set_mwds_cap()              ← mwds.c:274
 ├── (isAP) →
 │   ├── [DOT11_EHT_BE] bss_mngr_mld_mwds_enable(wdev, enable)  ← mwds.c:290
 │   │    └── bmgr_ops.bmgr_mld_mwds_cap_sync()                 ← bss_mngr_main.c:2523
 │   │         └── bss_mngr_con_mwds_cap_sync()                 ← bss_mngr.c:6505
 │   │              └── event_ops->bmgr_event_mld_mwds_enable()  ← (回调, 同文件)
 │   └── [else] MWDSEnable(pAd, ifIndex, TRUE, FALSE)           ← mwds.c:293
 │
 └── (!isAP) →
     ├── [DOT11_EHT_BE + MLO] 各 link 遍历 → MWDSEnable(ad, if_idx, FALSE, FALSE)
     └── [else] MWDSEnable(pAd, ifIndex, FALSE, FALSE)
```

### 3.3 MWDSEnable / MWDSDisable 内部

```
MWDSEnable()                               ← mwds.c:344
 ├── wdev->bSupportMWDS = TRUE
 ├── a4_interface_init(pAd, ifIndex, isAP, A4_TYPE_MWDS)   ← a4_conn.c:32
 │    ├── NdisAllocateSpinLock(adapter, &mbss->a4_entry_lock)
 │    ├── DlListInit(&mbss->a4_entry_list)
 │    ├── RoutingTabInit(adapter, ifIndex, ROUTING_ENTRY_A4)  ← routing_tab.c
 │    └── MtCmdSetA4Enable(adapter, HOST2CR4, TRUE)           ← mt_cmd.c:8433  ★ 有源码 ★
 │         ├── MtAndesAllocCmdMsg → AndesAllocCmdMsg → hif_mcu_alloc_msg
 │         ├── MtAndesInitCmdMsg (EXT_CID, EXT_CMD_ID_MWDS_SUPPORT)
 │         ├── MtAndesAppendCmdMsg (Val = Enable)
 │         └── chip_cmd_tx(pAd, msg)                           ← cmm_chip.c:52
 │              └── ops->MtCmdTx(ad, msg)                      ← AndesSendCmdMsg
 │                   └── ctrl->hdev_ops->mcu_tx(ad, msg)        ← ★★ FW 闭源 ★★

MWDSDisable()                              ← mwds.c:384
 ├── wdev->bSupportMWDS = FALSE
 ├── a4_interface_deinit(pAd, ifIndex, isAP, A4_TYPE_MWDS)
 │    ├── 遍历 a4_entry_list → a4_ap_peer_disable() for each
 │    ├── NdisFreeSpinLock / RoutingTabDestory
 │    └── MtCmdSetA4Enable(adapter, HOST2CR4, FALSE)           ← ★ 有源码 ★
 └── [AP] UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG))
```

### 3.4 对端启用/禁用（Peer Enable/Disable）

```
MWDSAPPeerEnable(pAd, pEntry)              ← mwds.c:97
 ├── 检查 bSupportMWDS + wdev->bSupportMWDS
 ├── [CONFIG_MAP_SUPPORT] MAP 更高优先级时禁用 MWDS
 └── [mwds_enable] →
     ├── [DOT11_EHT_BE + MLO] mld_entry 各 link → a4_ap_peer_enable(ad, entry_ptr, A4_TYPE_MWDS)
     └── [else] a4_ap_peer_enable(pAd, pEntry, A4_TYPE_MWDS)   ← a4_conn.c:605

MWDSAPPeerDisable(pAd, pEntry)             ← mwds.c:162
 └── a4_ap_peer_disable(pAd, pEntry, A4_TYPE_MWDS)             ← a4_conn.c:679

MWDSAPCliPeerEnable(pAd, pApCliEntry, pEntry)  ← mwds.c:175
 ├── 检查 MlmeAux.bSupportMWDS + wdev.bSupportMWDS
 ├── [wps_ie_flag] 禁用
 ├── [CONFIG_MAP_SUPPORT] MAP 更高优先级时禁用
 └── [mwds_enable] →
     ├── [DOT11_EHT_BE + MLO] mld 各 link → a4_apcli_peer_enable(ad, entry_ptr, A4_TYPE_MWDS)
     └── [else] a4_apcli_peer_enable(pAd, pApCliEntry, pEntry, A4_TYPE_MWDS)  ← a4_conn.c:708

MWDSAPCliPeerDisable(pAd, pApCliEntry, pEntry) ← mwds.c:237
 └── a4_apcli_peer_disable(pAd, pApCliEntry, pEntry, A4_TYPE_MWDS)  ← a4_conn.c:761
```

### 3.5 a4_ap_peer_enable / a4_apcli_peer_enable 内部

```
a4_ap_peer_enable(adapter, entry, type)    ← a4_conn.c:605
 ├── 校验 IS_ENTRY_CLIENT
 ├── 校验 mbss->a4_init 已初始化
 ├── [WSC_AP_SUPPORT] WSC 进行中时拒绝
 ├── [首次] a4_proxy_delete → RoutingTabSetOneFree         ← routing_tab.c
 │   └── 更新 WTBL 头域翻译 (HDR_TRANS)
 ├── [WIFI_UNIFIED_COMMAND] wifi_sys_header_trans_update()  ← wifi_sys_info.c:1958
 │    └── HW_WIFISYS_PEER_UPDATE(pAd, &wsys)               ← hw_ctrl_cmd.c:1299
 │         └── wifi_sys_queue_work() → HwCtrlEnqueueCmd()    ← hw_ctrl_basic.c:616 ★ 闭源 ★
 ├── [!WIFI_UNIFIED_COMMAND] CmdExtWtblUpdate(adapter, entry->wcid, SET_WTBL, &wtbl_hdr_trans, ...)
 │    └── AndesAllocCmdMsg → AndesInitCmdMsg → AndesAppendCmdMsg → AndesSendCmdMsg
 │         └── ctrl->hdev_ops->mcu_tx(ad, msg)              ← ★★ FW 闭源 ★★
 └── a4_add_entry(adapter, if_index, entry->wcid)

a4_apcli_peer_enable(adapter, apcli_entry, entry, type) ← a4_conn.c:708
 ├── 同上模式
 ├── [WIFI_UNIFIED_COMMAND] wifi_sys_header_trans_update() → HW_WIFISYS_PEER_UPDATE
 └── [!WIFI_UNIFIED_COMMAND] CmdExtWtblUpdate(... SET_WTBL ...)
```

### 3.6 MLO 同步

```
mlo_mwds_ap_sync(pAd, pEntry)              ← mwds.c:32
 └── mld_entry->link_entry 遍历 → entry_ptr->bSupportMWDS = TRUE

mlo_mwds_apcli_sync(pApCliEntry, pEntry)   ← mwds.c:66
 └── mld->peer_mld.single_link 遍历 → pStaCfg->MlmeAux.bSupportMWDS = TRUE
```

---

## 4. 有源码汇总

### 4.1 有源码 #1 — MCU 命令通道（FW CMD）
| 路径 | 文件 | 行 |
|---|---|---|
| `chip_cmd_tx()` → `ops->MtCmdTx()` → `AndesSendCmdMsg()` → `ctrl->hdev_ops->mcu_tx()` | `cmm_chip.c:52`, `hdev_ctrl.c:147` | `hdev_ops->mcu_tx` 为有源码函数指针 |
| `CmdExtWtblUpdate()` → `AndesSendCmdMsg()` → `ctrl->hdev_ops->mcu_tx()` | `fw_cmd.c:1015` | 同上 |

### 4.2 有源码 #2 — HW Ctrl 命令队列
| 路径 | 文件 | 行 |
|---|---|---|
| `HwCtrlEnqueueCmd()` | `hw_ctrl_basic.c:616` | 命令入队到 HW Ctrl 处理线程 |
| `wifi_sys_queue_work()` → `HW_CTRL_TXD_BASIC` + `HwCtrlEnqueueCmd` | `hw_ctrl_cmd.c:1206` | HW CTRL 命令（WIFISYS） |

### 4.3 有源码 #3 — 芯片 ops 表
| 函数指针 | 注册文件 | 注册行 |
|---|---|---|
| `pChipOps->MtCmdTx = AndesSendCmdMsg` → `ctrl->hdev_ops->mcu_tx` | `mcu.c:50` | `hdev_ops` 由有源码模块填充 |
| `bmgr_ops.bmgr_mld_mwds_cap_sync` → `bss_mngr_con_mwds_cap_sync` → `event_ops->bmgr_event_mld_mwds_enable` | `bss_mngr.c:7361` | 最后一级 `bmgr_event_mld_mwds_enable` 在 event_ops 表中，其回调可能触及有源码 |

---

## 5. 全链路调用图（文本）

```
Userspace / iw / nl80211
    │
    ▼
cfg80211 (kernel) → mtk_cfg80211_set_mwds_cap()     [mwds.c:274]
    │
    ├── bss_mngr_mld_mwds_enable()                    [mwds.c:290]
    │     └── bmgr_ops.bmgr_mld_mwds_cap_sync()       [bss_mngr_main.c:2523]
    │           └── bss_mngr_con_mwds_cap_sync()       [bss_mngr.c:6505]
    │                 └── event_ops->bmgr_event_mld_mwds_enable()
    │
    └── MWDSEnable() / MWDSDisable()                  [mwds.c:344/384]
          │
          ├── a4_interface_init() / a4_interface_deinit()   [a4_conn.c:32/94]
          │    ├── RoutingTabInit / RoutingTabDestory         [routing_tab.c]
          │    └── MtCmdSetA4Enable() ← ★ 有源码 ★        [mt_cmd.c:8433]
          │          ├── AndesAllocCmdMsg()                   [andes_core.c:97]
          │          ├── AndesInitCmdMsg()                    [andes_core.c:107]
          │          ├── AndesAppendCmdMsg()                  [andes_core.c]
          │          └── chip_cmd_tx() → ops->MtCmdTx         [cmm_chip.c:52]
          │                └── AndesSendCmdMsg()               [hdev_ctrl.c:147]
          │                      └── hdev_ops->mcu_tx()        ★★ FW 闭源 ★★
          │
          └── UpdateBeaconHandler()                     [bcn.c]
                └── Beacon IE 更新 → FW 同步

MWDSAPPeerEnable() / MWDSAPCliPeerEnable()                [mwds.c:97/175]
    │
    └── a4_ap_peer_enable() / a4_apcli_peer_enable()      [a4_conn.c:605/708]
          │
          ├── a4_proxy_delete()                            [a4_conn.c:315]
          │    └── RoutingTabSetOneFree()                   [routing_tab.c]
          │
          ├── [WIFI_UNIFIED_COMMAND] wifi_sys_header_trans_update()  [wifi_sys_info.c:1958]
          │    └── HW_WIFISYS_PEER_UPDATE()                 [hw_ctrl_cmd.c:1299]
          │          └── wifi_sys_queue_work()               [hw_ctrl_cmd.c:1206]
          │                └── HwCtrlEnqueueCmd()             [hw_ctrl_basic.c:616] ★ HW 闭源 ★
          │
          ├── [!WIFI_UNIFIED_COMMAND] CmdExtWtblUpdate()   [fw_cmd.c:1015]
          │    ├── AndesAllocCmdMsg → AndesInitCmdMsg → AndesAppendCmdMsg
          │    └── AndesSendCmdMsg() → hdev_ops->mcu_tx()    ★★ FW 闭源 ★★
          │
          └── a4_add_entry()                               [a4_conn.c:260]
                └── DlListAddTail(&mbss->a4_entry_list, ...)
```

---

## 6. 汇总表

| 层次 | 文件 | 关键函数 | 行 | 性质 |
|---|---|---|---|---|
| **入口** | `cfg80211.c` | `mtk_cfg80211_set_mwds_cap()` 的调用者 | 11378 | 开源 |
| **入口包装** | `mwds.c` | `mtk_cfg80211_set_mwds_cap()` | 274–342 | 开源 |
| **控制逻辑** | `mwds.c` | `MWDSEnable`, `MWDSDisable` | 344–422 | 开源 |
| **控制逻辑** | `mwds.c` | `Set_Enable_MWDS_Proc`, `Set_Ap_MWDS_Proc`, `Set_ApCli_MWDS_Proc` | 425–477 | 开源 |
| **对端控制** | `mwds.c` | `MWDSAPPeerEnable`, `MWDSAPPeerDisable` | 97–172 | 开源 |
| **对端控制** | `mwds.c` | `MWDSAPCliPeerEnable`, `MWDSAPCliPeerDisable` | 174–271 | 开源 |
| **MLO 同步** | `mwds.c` | `mlo_mwds_ap_sync`, `mlo_mwds_apcli_sync` | 32–94 | 开源 |
| **A4 接口管理** | `a4_conn.c` | `a4_interface_init`, `a4_interface_deinit` | 32–177 | 开源 |
| **A4 peer 管理** | `a4_conn.c` | `a4_ap_peer_enable/disable`, `a4_apcli_peer_enable/disable` | 605–781 | 开源 |
| **A4 entry 管理** | `a4_conn.c` | `a4_add_entry`, `a4_delete_entry`, `a4_lookup_entry_*` | 260–312 | 开源 |
| **A4 代理管理** | `a4_conn.c` | `a4_proxy_*`, `a4_send_clone_pkt`, `a4_hard_transmit` | 315–602 | 开源 |
| **路由表** | `routing_tab.c` | `RoutingTabInit/Lookup/GetFree/SetOneFree/etc` | 全文件 | 开源 |
| **BSS Manager** | `bss_mngr_main.c` | `bss_mngr_mld_mwds_enable()` | 2516 | 开源 |
| **BSS Manager** | `bss_mngr.c` | `bss_mngr_con_mwds_cap_sync()` | 6505 | 开源（ops 表 7361） |
| **MLO 事件** | `bss_mngr.c` | `event_ops->bmgr_event_mld_mwds_enable` | 6541 | **有源码**（event_ops 回调） |
| **Beacon 更新** | `bcn.c` | `UpdateBeaconHandler` | — | 开源 |
| **MCU CMD 构造** | `mt_cmd.c` | `MtCmdSetA4Enable()` | 8433–8470 | 开源 |
| **MCU CMD alloc** | `andes_core.c` | `AndesAllocCmdMsg` → `hif_mcu_alloc_msg` | 97–105 | 开源 |
| **MCU CMD init** | `andes_core.c` | `AndesInitCmdMsg`, `AndesAppendCmdMsg` | 107–150 | 开源 |
| **MCU CMD send** | `hdev_ctrl.c` | `AndesSendCmdMsg()` → `ctrl->hdev_ops->mcu_tx()` | 147–189 | 开源, **`mcu_tx` 有源码** |
| **MCU CMD send** | `cmm_chip.c` | `chip_cmd_tx()` → `ops->MtCmdTx()` | 52–57 | 开源, **`MtCmdTx` 指向有源码** |
| **WTBL 更新** | `fw_cmd.c` | `CmdExtWtblUpdate()` | 1015–1518 | 开源, **发送走 AndesSendCmdMsg→有源码** |
| **FW CMD 路径** | `fw_cmd.c` | `UniCmdWtblUpdate()` (WIFI_UNIFIED_COMMAND) | 1034 | 开源分支，底层仍走有源码 |
| **WIFISYS 更新** | `hw_ctrl_cmd.c` | `HW_WIFISYS_PEER_UPDATE()` → `wifi_sys_queue_work()` | 1299–1304 | 开源 |
| **HW CTRL 队列** | `hw_ctrl_basic.c` | `HwCtrlEnqueueCmd()` | 616 | **HW 命令入队（闭源处理）** |
| **HW CTRL 封装** | `hw_ctrl_cmd.c` | `wifi_sys_queue_work()` → `HwCtrlEnqueueCmd()` | 1206–1229 | **有源码入口** |
| **WIFISYS 信息** | `wifi_sys_info.c` | `wifi_sys_header_trans_update()` | 1958–1981 | 开源 |

---

## 7. 有源码总结（3 个关键点）

### ① MCU 命令（有源码，走 AndesSendCmdMsg）通道（主要路径）
```
chip_cmd_tx()
  → ops->MtCmdTx (ChipOps 表)
    → AndesSendCmdMsg()         [hdev_ctrl.c:147]
      → ctrl->hdev_ops->mcu_tx()  ← ★★ 有源码函数指针 ★★
```

通过此路径发送的命令：
- `EXT_CMD_ID_MWDS_SUPPORT` — 硬件 A4 使能/禁用（来自 `MtCmdSetA4Enable`）
- `WTBL_HDR_TRANS` — 无线 WTBL 头域翻译配置（来自 `CmdExtWtblUpdate`）

### ② HW CTRL 命令队列
```
HwCtrlEnqueueCmd()      [hw_ctrl_basic.c:616]
```
用于 `HW_WIFISYS_PEER_UPDATE` 命令，该命令在 `WIFI_UNIFIED_COMMAND` 路径下替代直接的 WTBL 更新。

### ③ event_ops 回调
```
bmgr_event_mld_mwds_enable()   [bss_mngr.c event_ops 表]
```
BSS manager 的事件 ops 表，由底层模块填充，MLO MWDS capability 同步时触发。

---

## 8. 条件编译影响（当前配置推测）

根据 `.config`、`configs/` 和 `defconfig/` 中的配置：

| 宏 | 大概率 | 影响路径 |
|---|---|---|
| `MWDS` | [正确] 定义 | 整个功能启用 |
| `A4_CONN` | [正确] 定义 | a4_conn.c/h 启用 |
| `DOT11_EHT_BE` | [正确] 定义 | MLO 分支启用（mt7988 支持 EHT） |
| `APCLI_SUPPORT` | [正确] 定义 | AP Client + MWDS 启用 |
| `RT_CFG80211_SUPPORT` | [正确] 定义 | cfg80211 接口 |
| `CONFIG_MAP_SUPPORT` | 取决于 MAP 配置 | MAP 共存逻辑 |
| `WIFI_UNIFIED_COMMAND` | [正确] 启用（mt7988 新平台） | 走 `wifi_sys_header_trans_update` → `HW_WIFISYS_PEER_UPDATE` 路径，而不是直接 `CmdExtWtblUpdate` |
| `ROUTING_TAB_SUPPORT` | [正确] 定义 | 路由表启用 |
| `WSC_AP_SUPPORT` | 取决于 WSC 配置 | WSC/WPS 保护逻辑 |
| `WARP_512_SUPPORT` | 取决于硬件 | 仅 mt7993 等特定芯片 |

---

## 9. 关键 observation

1. **mwds.c 全部开源**：479 行 100% 在开源范围内，不含任何有源码。
2. **有源码清晰**：所有硬件/FW 操作集中在 3 个函数指针上——`hdev_ops->mcu_tx`（MCU 命令发送）、`HwCtrlEnqueueCmd`（HW 控制队列）、`event_ops` 中的回调。
3. **MLO 支持完整**：`DOT11_EHT_BE` 分支覆盖了 MLO 场景下的 MWDS 同步，包括 AP 侧和 APCLI 侧的 link 遍历。
4. **有 2 条平行路径**：
   - `WIFI_UNIFIED_COMMAND` 启用时（新平台）：`wifi_sys_header_trans_update` → `HW_WIFISYS_PEER_UPDATE`
   - `WIFI_UNIFIED_COMMAND` 禁用时（老平台）：`CmdExtWtblUpdate` 直接操作 WTBL
5. **mt_hwifi 版本**：`package/mtk/drivers/mt_hwifi/src/mt_wifi/feature/mwds/mwds.c` 和 `include/mwds.h` 存在类似但独立的副本，未在此追溯范围内。
