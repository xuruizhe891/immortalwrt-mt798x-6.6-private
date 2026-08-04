# 追溯报告：PeerHTAction

## 基本信息

| 项目 | 值 |
|---|---|
| 函数名 | `PeerHTAction` |
| 文件名 | `common/action.c` |
| 行号 | 1437–1543（函数体 106 行） |
| 声明 | `include/action.h:79-81` (`VOID PeerHTAction(IN PRTMP_ADAPTER pAd, IN MLME_QUEUE_ELEM *Elem)`) |
| 注册点 | `common/action.c:73`（`#ifdef DOT11_N_SUPPORT` 内） |
| EXPORT_SYMBOL | 无 |
| 返回值类型 | `VOID` — 永不返回错误码 |

---

## 1. 调用链总条数（共 15 条）

### 1.1 入口→调度链（1条）

```
RX路径（接收802.11 Action帧）
→ MlmeEnqueue() [common/mlme.c:5311]
  → APMsgTypeSubst() [ap/ap_mlme.c:498]
    → case SUBTYPE_ACTION: 读取 Octet[0]（=7 即 HT category）
    → *MsgType = (pFrame->Octet[0]&0x7F)  → 得到 7 (= MT2_PEER_HT_CATE)
    → *Machine = ACTION_STATE_MACHINE
  → elem->MsgType = 7 [mlme.c:5659]
  → MlmeQueueInsert()
→ MlmeQueueThread / MlmePeriodicExecTimer
  → StateMachinePerformAction(pAd, &pAd->Mlme.ActMachine, Elem, CurrState) [mlme.c:6289-6301]
    → TransFunc[ACT_IDLE * NrMsg + (7 - ACT_MACHINE_BASE=0)] = PeerHTAction
    → PeerHTAction(pAd, Elem)
```

### 1.2 注册初始化链（1条）

```
MlmeInit() [common/mlme.c:1846]
→ ActionStateMachineInit(pAd, &pAd->Mlme.ActMachine, pAd->Mlme.ActFunc) [action.c:62-125]
  → StateMachineInit(S, Trans, MAX_ACT_STATE=1, MAX_ACT_MSG, Drop, ACT_IDLE, ACT_MACHINE_BASE=0) [mlme.c:6224-6248]
    → S->TransFunc = Trans
    → 全部初始化为 Drop
  → StateMachineSetAction(S, ACT_IDLE, MT2_PEER_HT_CATE=7, PeerHTAction) [mlme.c:6262-6276]
    → TransFunc[0 * NrMsg + 7 - 0] = PeerHTAction  ← 注册函数指针
```

### 1.3 PeerHTAction 内部一级调用链（12条）

| 编号 | 调用 | 行号 | 说明 |
|------|------|------|------|
| **1** | `hc_get_chip_cap(pAd->hdev_ctrl)` | 1442 | 获取芯片能力指针 |
| **2** | `VALID_UCAST_ENTRY_WCID(pAd, Elem->Wcid)` | 1444 | 宏，校验 WCID 是否在单播范围内 |
| **3** | `entry_get(pAd, Elem->Wcid)` | 1447 | 获取 MAC_TABLE_ENTRY 指针 |
| **4** | `MTWF_DBG(...)` | 1449 | 调试日志（多级） |
| **5** | `GetStaCfgByWdev(pAd, pEntry->wdev)` | 1460 | CONFIG_STA_SUPPORT 下，获取 STA 配置 |
| **6** | `wlan_config_get_ht_bw(pEntry->wdev)` | 1478 | 获取配置的 HT 带宽 |
| **7** | `AsicSetSMPS(pAd, pEntry->wcid, 1/0)` | 1499/1503 | MT_MAC 下设置 SMPS |
| **8** | `NdisZeroMemory(&rRaParam, sizeof(...))` | 1513 | 清零结构体 → memset |
| **9** | `RAParamUpdate(pAd, pEntry, &rRaParam)` | 1515 | RACTRL_FW_OFFLOAD_SUPPORT 下更新 RA 参数 |
| **10** | `APMlmeDynamicTxRateSwitching(pAd)` | 1520 | 非 FW offload 时遍历 MAC 表调整速率 |
| **11** | `IF_DEV_CONFIG_OPMODE_ON_STA(pAd)` | 1459 | 宏，展开为 `if (pAd->OpMode == OPMODE_STA)` |
| **12** | `IF_DEV_CONFIG_OPMODE_ON_AP(pAd)` | 1519 | 宏，展开为 `if (pAd->OpMode == OPMODE_AP)` |

### 1.4 二级调用链（8条，从一级展开）

| 编号 | 调用 | 位置 | 说明 |
|------|------|------|------|
| **13** | `hc_get_chip_cap → hc_get_hdev_privdata → ph_dev->chip_cap` | `hdev_ctrl.c:1636-1643` | EXPORT_SYMBOL，返回 chip_cap 地址 |
| **14** | `RAParamUpdate → raWrapperEntrySet(pAd, pEntry, pRaEntry)` | `ra_ctrl_mt_drv.c:193` | 填充 RA 条目信息 |
| **15** | `RAParamUpdate → WifiSysUpdateRa(pAd, pEntry, prParam)` | `ra_ctrl_mt_drv.c:201` | FW offload 路径，发送 RA 更新到固件 |
| **16** | `AsicSetSMPS → arch_ops->archSetSMPS(pAd, Wcid, smps)` | `cmm_asic.c:929-932` | 函数指针调用 → `MtAsicSetSMPSByFw` |
| **17** | `MtAsicSetSMPSByFw → CmdExtWtblUpdate(pAd, Wcid, SET_WTBL, ...)` | `cmm_asic_mt_fw.c:839` | 通过命令更新 WTBL |
| **18** | `APMlmeDynamicTxRateSwitching → DynamicTxRateSwitchingAdaptMT(pAd, idx)` | `ra_wrapper_embedded.c:790` | RATE_ADAPT_AGBS_SUPPORT 下逐条目调速率 |
| **19** | `WifiSysUpdateRa → HW_WIFISYS_RA_UPDATE(pAd, &wsys)` | `wifi_sys_info.c:1929` | 宏/函数，发送 RA 到 HW |
| **20** | `DynamicTxRateSwitchingAdaptMT → raWrapperEntrySet + raWrapperConfigSet + raSelectTxRateTable` | `ra_wrapper_embedded.c:698-701` | 内部逐条目速率调整 |

### 1.5 函数指针注册链（2条）

| 编号 | 指针/变量 | 注册位置 | 注册值 | 调用位置 |
|------|-----------|----------|--------|----------|
| **21** | `arch_ops->archSetSMPS` | `chip/mt7992/mt7992.c:13426` | `MtAsicSetSMPSByFw` | `cmm_asic.c:930` |
| **22** | `arch_ops->archSetSMPS` | `chip/mt7990/mt7990.c:12525` | `MtAsicSetSMPSByFw` | `cmm_asic.c:930` |

---

## 2. 涉及文件清单（共 25 个文件）

| 序号 | 文件路径（相对 src/mt_wifi） | 说明 |
|------|------------------------------|------|
| 1 | `common/action.c` | PeerHTAction 函数体 + ActionStateMachineInit |
| 2 | `include/action.h` | PeerHTAction 声明 + 其他 action 函数声明 |
| 3 | `include/rtmp_def.h` | MT2_PEER_HT_CATE(=7), VALID_UCAST_ENTRY_WCID, MMPS_xxx, NOTIFY_BW_ACTION, SMPS_ACTION 等 |
| 4 | `include/rtmp_comm.h` | IF_DEV_CONFIG_OPMODE_ON_STA/ON_AP 宏定义 |
| 5 | `include/rtmp.h` | StateMachineInit/SetAction/PerformAction 声明, GetStaCfgByWdev 声明, ActionStateMachineInit 声明 |
| 6 | `include/common/debug.h` | MTWF_DBG 宏定义（DBG_ENHANCE 和非增强两套） |
| 7 | `include/common/config_export.h` | wlan_config_get_ht_bw 声明 |
| 8 | `include/common/mgmt/mgmt_entrytb.h` | entry_get 声明（INLINE） |
| 9 | `include/hdev_ctrl.h` | hc_get_chip_cap 声明, HcGetBw 声明 |
| 10 | `include/os/rt_linux.h` | NdisZeroMemory 宏 → memset |
| 11 | `include/hw_ctrl/rate_ctrl/ra_ctrl.h` | APMlmeDynamicTxRateSwitching 声明, eaprawrapperentryset 声明 |
| 12 | `include/hw_ctrl.h` | HW_WIFISYS_RA_UPDATE 声明 |
| 13 | `include/common/wifi_sys_info.h` | WifiSysUpdateRa 声明 |
| 14 | `include/sta/sta.h` | GetStaCfgByWdev 在内联宏中使用 |
| 15 | `common/mlme.c` | StateMachineInit/SetAction/PerformAction 实现, MlmeInit/Enqueue, RTMPCheckEntryEnableAutoRateSwitch |
| 16 | `common/mgmt/mgmt_entrytb.c` | entry_get 实现, GetStaCfgByWdev 实现 |
| 17 | `hw_ctrl/hdev_ctrl.c` | hc_get_chip_cap 实现(EXPORT_SYMBOL), HcGetBw 实现 |
| 18 | `hw_ctrl/cmm_asic.c` | AsicSetSMPS 实现（函数指针跳板） |
| 19 | `hw_ctrl/cmm_asic_mt_fw.c` | MtAsicSetSMPSByFw 实现（→ CmdExtWtblUpdate） |
| 20 | `hw_ctrl/phy/rate_ctrl/ra_ctrl_mt_drv.c` | RAParamUpdate 实现 |
| 21 | `hw_ctrl/phy/rate_ctrl/ra_wrapper_embedded.c` | raWrapperEntrySet 实现, APMlmeDynamicTxRateSwitching 实现, DynamicTxRateSwitchingAdaptMT 实现 |
| 22 | `protocol/leagcy/config_ht.c` | wlan_config_get_ht_bw 实现 |
| 23 | `common/wifi_sys_info.c` | WifiSysUpdateRa 实现 |
| 24 | `ap/ap_mlme.c` | APMsgTypeSubst（Action帧→MsgType 映射） |
| 25 | `chip/mt7992/mt7992.c` / `chip/mt7990/mt7990.c` | archSetSMPS 函数指针注册 → MtAsicSetSMPSByFw |

---

## 3. 有条件声明无定义的函数名（有声明但未在追溯范围内找到定义）

| 函数名 | 声明位置 | 说明 |
|--------|----------|------|
| `eaprawrapperentryset` | `include/hw_ctrl/rate_ctrl/ra_ctrl.h:1262-1266` | `#ifdef CONFIG_RA_PHY_RATE_SUPPORT` 下，未继续追实现 |
| `raWrapperConfigSet` | （隐式调用）`ra_wrapper_embedded.c:699` | 在 DynamicTxRateSwitchingAdaptMT 中调用 |
| `raSelectTxRateTable` | （隐式调用）`ra_wrapper_embedded.c:701` | 同上 |
| `raWrapperEntryRestore` | （隐式调用）`ra_wrapper_embedded.c:708` | 同上 |
| `CmdExtWtblUpdate` | `cmm_asic_mt_fw.c:839` | MtAsicSetSMPSByFw 调用 |
| `HW_WIFISYS_RA_UPDATE` | `include/hw_ctrl.h:953` | WifiSysUpdateRa 调用，声明为 VOID 函数 |
| `hc_radio_query_by_wdev` | `hdev_ctrl.c:1303` | HcGetBw 调用 |
| `DynamicTxRateSwitchingAGBSMtCore` | `ra_wrapper_embedded.c:705` | `#if defined(RATE_ADAPT_AGBS_SUPPORT)` 下 |

---

## 4. 条件编译宏出现位置汇总

| 宏名 | 文件:行号 | 作用 |
|------|-----------|------|
| `DOT11_N_SUPPORT` | `action.c:71` | 包裹 PeerHTAction 注册 |
| `CONFIG_STA_SUPPORT` | `action.c:1458`, `action.c:1507` | STA 模式条件判断 |
| `MT_MAC` | `action.c:1498,1502` | 包裹 AsicSetSMPS 调用 |
| `CONFIG_AP_SUPPORT` | `action.c:1507` | AP 端 RA 更新路径 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | `action.c:1508` | FW offload RA 分支 vs 软件 RA 分支 |
| `DBG_ENHANCE` | `include/common/debug.h:412` | MTWF_DBG 两种实现 |
| `CONFIG_RA_PHY_RATE_SUPPORT` | `ra_ctrl_mt_drv.c:194` | eaprawrapperentryset 调用 |
| `RATE_ADAPT_AGBS_SUPPORT` | `ra_wrapper_embedded.c:787` | DynamicTxRateSwitchingAdaptMT 分支 |
| `MAC_REPEATER_SUPPORT` | `mgmt_entrytb.c:2314` | GetStaCfgByWdev 中 repeater 分支 |
| `SW_CONNECT_SUPPORT` | `wifi_sys_info.c:1919` | WifiSysUpdateRa 中 SW STA 处理 |
| `DOT11_VHT_AC` | `ra_wrapper_embedded.c:213` | VHT MCS 处理 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | `ra_wrapper_embedded.c:702` | DynamicTxRateSwitching 内部 |

---

## 5. 所有函数指针注册位置和调用位置

| 函数指针 | 注册位置 | 注册值 | 调用位置 | 说明 |
|-----------|----------|--------|----------|------|
| `arch_ops->archSetSMPS` | `chip/mt7992/mt7992.c:13426` | `MtAsicSetSMPSByFw` | `cmm_asic.c:930` | MT7992 芯片 |
| `arch_ops->archSetSMPS` | `chip/mt7990/mt7990.c:12525` | `MtAsicSetSMPSByFw` | `cmm_asic.c:930` | MT7990 芯片 |
| `TransFunc[ACT_IDLE * NrMsg + 7 - 0]` | `action.c:73` | `PeerHTAction` | `mlme.c:6299-6300` | 状态机调度 |
| `TransFunc[ACT_IDLE * NrMsg + 0 - 0]` | `action.c:68` | `PeerSpectrumAction` | `mlme.c:6299-6300` | 同一状态机 |
| `TransFunc[ACT_IDLE * NrMsg + 1 - 0]` | `action.c:69` | `PeerQOSAction` | `mlme.c:6299-6300` | 同上 |
| `...` | `action.c:70-124` | 各种 Action 函数 | `mlme.c:6299-6300` | 同一状态机 |

注意：`TransFunc` 整个数组通过 `StateMachineInit` 初始化为 `Drop`(action.c:67)，然后各 `StateMachineSetAction` 覆盖具体条目。

---

## 6. 所有返回值没被检查的地方

| 行号 | 调用 | 返回值类型 | 未检查说明 |
|------|------|-----------|-----------|
| 1442 | `hc_get_chip_cap(pAd->hdev_ctrl)` | `struct _RTMP_CHIP_CAP *` | 返回指针未检查 NULL，假设 hdev_ctrl/phy_dev 有效 |
| 1447 | `entry_get(pAd, Elem->Wcid)` | `MAC_TABLE_ENTRY *` | 函数直接数组索引，但调用方检查了 pEntry 是否为 NULL |
| 1460 | `GetStaCfgByWdev(pAd, pEntry->wdev)` | `PSTA_ADMIN_CONFIG` | 调用方检查 `!pStaCfg` 后 break |
| 1477-1478 | `wlan_config_get_ht_bw(pEntry->wdev)` | `UCHAR` | 返回值直接赋给 BW，未验证 |
| 1499/1503 | `AsicSetSMPS(pAd, wcid, 1/0)` | `VOID` | 无返回值可检查 |
| 1515 | `RAParamUpdate(pAd, pEntry, &rRaParam)` | `VOID` | 返回 VOID，内部错误无声消耗 |
| 1520 | `APMlmeDynamicTxRateSwitching(pAd)` | `VOID` | 返回 VOID |
| 1929 | `HW_WIFISYS_RA_UPDATE(pAd, &wsys)` | `VOID` | 返回 VOID |

`entry_get` 的函数签名 `INLINE struct _MAC_TABLE_ENTRY *entry_get(...)` — Content 是数组名（`Content[wcid]`），根据 C 语言语义不会返回 NULL。但若 `MacTab` 为 NULL 则访问非法。调用前没有检查 `MacTab`。

---

## 7. 所有错误被静默消耗的地方

| 位置 | 代码片段 | 说明 |
|------|----------|------|
| `action.c:1444-1445` | `if (!VALID_UCAST_ENTRY_WCID) return;` | 无效 WCID 直接 return，无日志 |
| `action.c:1448-1452` | `if (!pEntry) { MTWF_DBG(ERROR) return; }` | 有日志，但 dbg 级别可能在运行时关闭，无声 |
| `action.c:1462-1470` | `if (!pStaCfg || !bHtEnable) { MTWF_DBG(INFO) break; }` | STA 模式下静默忽略 legacy BW 通知，INFO 级别日志 |
| `action.c:1532-1536` | `case SETPCO_ACTION: break; case MIMO_CHA_MEASURE_ACTION: break;` | 两个 Action 编号无任何处理，无声跳过 |
| `action.c:1538-1541` | `default: MTWF_DBG(WARN) break;` | 未知 Action 只打 WARN，不视为错误 |
| `ra_ctrl_mt_drv.c:189-190` | `if (pRaEntry->fgRaValid != TRUE) return;` | RAParamUpdate 内无声返回，不通知调用方 |
| `cmm_asic.c:930-932` | `if (arch_ops->archSetSMPS) ... else AsicNotSupportFunc(...);` | archSetSMPS 为 NULL 时走 AsicNotSupportFunc（仅日志） |
| `ra_wrapper_embedded.c:748-784` | `if (IS_ENTRY_NONE) continue;` 等跳过条件 | APMlmeDynamicTxRateSwitching 循环中所有跳过都是无声的 |
| `wifi_sys_info.c:1910-1913` | `if (!ra_parm) { MTWF_DBG(ERROR) return; }` | malloc 失败有日志但无声返回 |
| `mgmt_entrytb.c:2321` | `return NULL;` | GetStaCfgByWdev 找不到时返回 NULL |
| `mlme.c:6294-6296` | `if (MsgChecker && MsgChecker() == TRUE) return;` | MsgChecker 过滤掉的消息被静默丢弃 |

**特别危险路径**：
- `action.c:1477`：`pEntry->MaxHTPhyMode.field.BW` 对 `pEntry->wdev` 做了三元判断，但未检查 `pEntry->wdev` 在 NULL 时的其他字段访问。
- `entry_get`（mgmt_entrytb.c:4193）：直接 `&mac_ad->MacTab->Content[wcid]` — 如果 `MacTab` 为 NULL，将导致空指针解引用。调用方依赖 `VALID_UCAST_ENTRY_WCID` 先验证 wcid，但没有验证 MacTab。

---

## 8. 涉及的其他模块名称

| 模块名 | 说明 |
|--------|------|
| **MLME**（状态机框架） | `common/mlme.c` — 状态机注册、调度、消息入队 |
| **速率自适应（RA）** | `hw_ctrl/phy/rate_ctrl/` — RAParamUpdate, raWrapperEntrySet, APMlmeDynamicTxRateSwitching |
| **ASIC/HW 控制** | `hw_ctrl/cmm_asic*.c` — SMPS 设置（AsicSetSMPS → MtAsicSetSMPSByFw → CmdExtWtblUpdate） |
| **硬件设备控制（hdev_ctrl）** | `hw_ctrl/hdev_ctrl.c` — chip_cap 获取, HcGetBw |
| **WiFi 系统信息路径** | `common/wifi_sys_info.c` — WifiSysUpdateRa（FW offload RA 更新） |
| **管理帧处理（AP）** | `ap/ap_mlme.c` — APMsgTypeSubst（Category→MsgType 映射） |
| **配置/Profile** | `protocol/leagcy/config_ht.c` — wlan_config_get_ht_bw |
| **MAC 表管理** | `common/mgmt/mgmt_entrytb.c` — entry_get, GetStaCfgByWdev |
| **芯片适配** | `chip/mt7992/mt7992.c`, `chip/mt7990/mt7990.c` — arch_ops 注册 |
| **STA 模块** | `sta/sta_cfg.c`, `include/sta/sta.h` — GetStaCfgByWdev 的使用 |

---

## 附录 A：PeerHTAction 函数体完整标注版

```c
 1437  VOID PeerHTAction(RTMP_ADAPTER *pAd, MLME_QUEUE_ELEM *Elem)
 1438  {
 1439      UCHAR Action = Elem->Msg[LENGTH_802_11 + 1];                 // ← 动作字段
 1440      MAC_TABLE_ENTRY *pEntry;
 1441      UCHAR oldMmpsMode;
 1442      struct _RTMP_CHIP_CAP *cap = hc_get_chip_cap(pAd->hdev_ctrl); // ← 调#1
 1443  
 1444      if (!VALID_UCAST_ENTRY_WCID(pAd, Elem->Wcid))                // ← 调#2 宏
 1445          return;            // ⚠ 错误静默消耗：无声返回
 1446  
 1447      pEntry = entry_get(pAd, Elem->Wcid);                         // ← 调#3
 1448      if (!pEntry) {
 1449          MTWF_DBG(NULL, DBG_CAT_PROTO, CATPROTO_HT, DBG_LVL_ERROR,// ← 调#4
 1450              "Abnormal: pEntry is NULL.\n");
 1451          return;            // 错误有日志，但日志可被运行时关闭
 1452      }
 1453  
 1454      switch (Action) {
 1455      case NOTIFY_BW_ACTION:                // Action=0
 1456          MTWF_DBG(...);
 1458  #ifdef CONFIG_STA_SUPPORT
 1459          IF_DEV_CONFIG_OPMODE_ON_STA(pAd) {                      // ← 调#11 宏
 1460              pStaCfg = GetStaCfgByWdev(pAd, pEntry->wdev);       // ← 调#5
 1462              if (!pStaCfg || !bHtEnable) {
 1469                  break;   // ⚠ 静默跳过
 1470              }
 1471          }
 1472  #endif
 1474          if (Elem->Msg[LENGTH_802_11 + 2] == 0)
 1475              pEntry->HTPhyMode.field.BW = HT_BW_20;
 1476          else
 1477              pEntry->HTPhyMode.field.BW = (pEntry->wdev)
 1478                  ? (pEntry->MaxHTPhyMode.field.BW & wlan_config_get_ht_bw(pEntry->wdev))  // ← 调#6
 1479                  : (pEntry->MaxHTPhyMode.field.BW);
 1481          break;
 1483      case SMPS_ACTION:                     // Action=1
 1487          oldMmpsMode = pEntry->MmpsMode;
 1489-1494     更新 pEntry->MmpsMode
 1496          if (oldMmpsMode != pEntry->MmpsMode) {
 1498  #ifdef MT_MAC
 1499              AsicSetSMPS(pAd, pEntry->wcid, 1);                   // ← 调#7
 1503              AsicSetSMPS(pAd, pEntry->wcid, 0);
 1504  #endif
 1507  #ifdef CONFIG_AP_SUPPORT
 1508  #ifdef RACTRL_FW_OFFLOAD_SUPPORT
 1510              if (cap->fgRateAdaptFWOffload == TRUE) {
 1513                  NdisZeroMemory(&rRaParam, sizeof(...));          // ← 调#8
 1515                  RAParamUpdate(pAd, pEntry, &rRaParam);           // ← 调#9
 1516              } else
 1518              {
 1519                  IF_DEV_CONFIG_OPMODE_ON_AP(pAd) {                // ← 调#12 宏
 1520                      APMlmeDynamicTxRateSwitching(pAd);          // ← 调#10
 1521                  }
 1522              }
 1524  #endif
 1525          }
 1527          MTWF_DBG(...);
 1530          break;
 1532      case SETPCO_ACTION:                   // Action=3
 1533          break;           // ⚠ 空case，无声忽略
 1534  
 1535      case MIMO_CHA_MEASURE_ACTION:         // Action=4
 1536          break;           // ⚠ 空case，无声忽略
 1537  
 1538      default:
 1539          MTWF_DBG(... "Unknown HT Action:%d\n", Action);
 1541          break;           // ⚠ 未知action只打WARN
 1542      }
 1543  }
```

---

## 附录 B：关键宏和常量

```c
#define MT2_PEER_HT_CATE              7     // rtmp_def.h:1288 — IEEE 802.11 Category 7
#define NOTIFY_BW_ACTION              0     // rtmp_def.h:1459
#define SMPS_ACTION                   1     // rtmp_def.h:1460
#define SETPCO_ACTION                 3     // rtmp_def.h:1462
#define MIMO_CHA_MEASURE_ACTION       4     // rtmp_def.h:1463
#define MMPS_STATIC                   0     // rtmp_def.h:1840
#define MMPS_DYNAMIC                  1     // rtmp_def.h:1841
#define MMPS_DISABLE                  3     // rtmp_def.h:1843
#define VALID_UCAST_ENTRY_WCID(p,w)  ((w) < GET_MAX_UCAST_NUM(p))  // rtmp_def.h:725
#define NdisZeroMemory(D,L)          memset(D, 0, L)               // os/rt_linux.h:512
#define IF_DEV_CONFIG_OPMODE_ON_STA  if (pAd->OpMode == OPMODE_STA)  // rtmp_comm.h:358
#define IF_DEV_CONFIG_OPMODE_ON_AP   if (pAd->OpMode == OPMODE_AP)   // rtmp_comm.h:357
```

---

*报告生成日期：2026-07-12*
*追溯范围：PeerHTAction 入口至所有可直达的一级/二级被调用函数*
*只读不修改，所有输出用中文*
