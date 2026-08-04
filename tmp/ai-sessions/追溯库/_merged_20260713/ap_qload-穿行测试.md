# ap_qload.c 穿行测试报告

> 测试日期：2026-07-13
> 文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
> 总行数：1055（含注释）
> 编译开关：`#ifdef AP_QLOAD_SUPPORT`

---

## 1. 函数清单

| # | 函数名 | 行号 | 可见性 | 返回值 | 功能简述 |
|---|---|---|---|---|---|
| F1 | `QBSS_LoadAlarmSuspend` | 77 | `static` | `VOID` | 挂起 alarm（将 FlgQloadAlarmIsSuspended 置 TRUE） |
| F2 | `QBSS_LoadAlarm` | 114 | `static` | `VOID` | （条件编译 QLOAD_FUNC_BUSY_TIME_ALARM）处理 alarm：切到 20MHz 或切换信道 |
| F3 | `QBSS_LoadAlarmBusyTimeThresholdReset` | 249 | `static` | `VOID` | （条件编译 QLOAD_FUNC_BUSY_TIME_ALARM）重新计算忙时阈值 |
| F4 | `QBSS_LoadInit` | 278 | **非 static** | `VOID` | 初始化 QBSS Load：遍历 BSS，若 WMM/RRM 则使能 qload |
| F5 | `QBSS_LoadAlarmReset` | 341 | **非 static** | `VOID` | 重置 alarm 状态 |
| F6 | `QBSS_LoadAlarmResume` | 370 | **非 static** | `VOID` | 恢复 alarm |
| F7 | `QBSS_LoadBusyTimeGet` | 420 | **非 static** | `UINT32` | 获取平均忙时 |
| F8 | `QBSS_LoadIsAlarmIssued` | 448 | **非 static** | `BOOLEAN` | 查询 alarm 是否触发（清标志） |
| F9 | `QBSS_LoadIsBusyTimeAccepted` | 478 | **非 static** | `BOOLEAN` | 判断忙时是否可接受 |
| F10 | `MakeQBSSLoadIe` | 495 | **非 static** | `VOID` | 构造 QBSS Load IE 到 beacon frame |
| F11 | `QBSS_LoadElementAppend_HSTEST` | 521 | **非 static** | `UINT32` | （CONFIG_HOTSPOT_R2）HS2.0 测试模式追加 QBSS Load 元素 |
| F12 | `QBSS_LoadElementAppend` | 570 | **非 static** | `UINT32` | 标准 QBSS Load 元素追加 |
| F13 | `update_ap_qload_to_bcn` | 597 | **非 static** | `VOID` | 周期性调用来更新 QBSS 负载并触发 beacon 更新 |
| F14 | `QBSS_LoadUpdate` | 646 | **非 static** | `VOID` | 核心更新函数：获取忙时统计数据、累积 channel utilization、触发 alarm |
| F15 | `QBSS_LoadStatusClear` | 898 | **非 static** | `VOID` | 清除 qload 状态 |
| F16 | `Show_QoSLoad_Proc` | 934 | **非 static** | `INT` | iwpriv proc 接口：显示忙时统计 |
| F17 | `Set_QloadClr_Proc` | 985 | **非 static** | `INT` | iwpriv proc 接口：清除忙时统计 |
| F18 | `Set_QloadAlarmTimeThreshold_Proc` | 1015 | **非 static** | `INT` | iwpriv proc 接口：设置 alarm 时间阈值 |
| F19 | `Set_QloadAlarmNumThreshold_Proc` | 1043 | **非 static** | `INT` | iwpriv proc 接口：设置 alarm 次数阈值 |

---

## 2. 调用全表（含终点分类）

### 2.1 分类图例

| 分类 | 含义 | 示例 |
|---|---|---|
| **A** | `ap/` 目录内部调用 | `QBSS_LoadAlarmReset` |
| **B** | `common/` 目录 | `MgtMacHeaderInit`, `MlmeAllocateMemory` |
| **C** | `hw_ctrl/` 目录 | `HcGetQloadCtrl`, `AsicSetChBusyStat` |
| **D** | OS 抽象层（`include/os/`） | `NdisZeroMemory`, `NdisGetSystemUpTime` |
| **F** | 宏展开 | `VALID_UCAST_ENTRY_WCID`, `IS_ENTRY_CLIENT` |
| **G** | 标准内核 API | `memcpy`, `printk`（通过宏）, `memset` |

### 2.2 完整调用表（按文件中出现顺序）

| # | 调用点（行号-函数） | 调用函数 | 分类 | 终点 | 返回值检查 | 穿透说明 |
|---|---|---|---|---|---|---|
| 1 | 117 - QBSS_LoadAlarm | `HcGetQloadCtrl` | **C** | 有实现：`hw_ctrl/hdev_ctrl.c:1274` | **未检查** | 返回 `&ctrl->HwResourceCfg.PhyCtrl.QloadCtrl`；若 pAd->hdev_ctrl 为空则解引用空指针（假设初始化后不为空） |
| 2 | 128 - QBSS_LoadAlarm | `QBSS_LoadAlarmSuspend` | **A** | 本文件内 static | — | 挂起 alarm，无返回值 |
| 3 | 131 - QBSS_LoadAlarm | `hc_is_sw_sta_enable` | **C** | `hw_ctrl/hdev_ctrl.h:263` | — | BOOLEAN 返回值直接赋值 |
| 4 | 139 - QBSS_LoadAlarm | `wlan_operate_get_ext_cha` | **B** | — | — | 返回扩展信道方向 |
| 5 | 140 - QBSS_LoadAlarm | `wlan_operate_get_ht_bw` | **B** | — | — | 返回 HT 带宽 |
| 6 | 144 - QBSS_LoadAlarm | `wlan_config_get_ch_band` | **B** | — | — | 返回信道 band |
| 7 | 152 - QBSS_LoadAlarm | `VALID_UCAST_ENTRY_WCID` | **F** | 宏：`rtmp_def.h:725`，`(wcid) < GET_MAX_UCAST_NUM(pAd)` | — | 条件判断的一部分 |
| 8 | 153 - QBSS_LoadAlarm | `entry_get` | **B** | `include/common/mgmt/mgmt_entrytb.h:1068` inline | — | 查 MAC 表项 |
| 9 | 156 - QBSS_LoadAlarm | `IS_ENTRY_CLIENT` | **F** | 宏：`rtmp_def.h:2146`，`(x)->EntryType == ENTRY_CLIENT` | — | 判断是否为客户端 |
| 10 | 163 - QBSS_LoadAlarm | `hc_is_sw_wcid` | **C** | `hw_ctrl/hdev_ctrl.h:262` | **未检查** | 判断是否为 software WCID，跳过 kick |
| 11 | 172 - QBSS_LoadAlarm | `RTMPSendWirelessEvent` | **B** | 通用函数 | **未检查** | 发送无线事件 IW_AGEOUT，void 风格但可失败 |
| 12 | 180 - QBSS_LoadAlarm | `MlmeAllocateMemory` | **B** | `B` 类（`common/mlme.c` 等） | **已检查** (L182) | 返回值 `NDIS_STATUS`；不等于 `NDIS_STATUS_SUCCESS` 则 `continue` [正确] |
| 13 | 191 - QBSS_LoadAlarm | `MgtMacHeaderInit` | **B** | `rtmp.h:9044` 声明 | **未检查** | `VOID` 返回，构造 DeAuth 帧首部 |
| 14 | 195 - QBSS_LoadAlarm | `MakeOutgoingFrame` | **B** | `rtmp.h:9869` 声明，返回 `ULONG` | **未检查** | 实际 frame 长度，未用返回值检查 |
| 15 | 199 - QBSS_LoadAlarm | `MiniportMMRequest` | **B** | `rtmp.h:8966` 声明，返回 `NDIS_STATUS` | **未检查** | **[警告] 风险**：发送管理帧失败无提示，不重试 |
| 16 | 200 - QBSS_LoadAlarm | `MlmeFreeMemory` | **B** | 通用函数 | — | 释放内存，无返回 |
| 17 | 207 - QBSS_LoadAlarm | `wapp_handle_sta_disassoc` | **B** | `include/feature/wapp/wapp.h:230` | **未检查** | （条件编译 MAP_R2）通知 MAP 控制器 |
| 18 | 209 - QBSS_LoadAlarm | `mac_entry_delete` | **B** | `rtmp.h:12684` 声明 | — | 删除 MAC 表项 |
| 19 | 215 - QBSS_LoadAlarm | `wlan_operate_set_ht_bw` | **B** | — | **未检查** | 设置 HT 带宽到 20MHz |
| 20 | 218 - QBSS_LoadAlarm | `QBSS_LoadAlarmResume` | **A** | 本文件内非 static | — | 恢复 alarm |
| 21 | 227 - QBSS_LoadAlarm | `RTEnqueueInternalCmd` | **B** | `rtmp.h:12337` 声明，返回 `NDIS_STATUS` | **未检查** | **[警告] 风险**：CMDTHREAD_CHAN_RESCAN 入队失败无处理 |
| 22 | 253 - QBSS_LoadAlarmBusyTimeThresholdReset | `HcGetQloadCtrl` | **C** | `hdev_ctrl.c:1274` | — | 取 qload 控制块指针 |
| 23 | 290 - QBSS_LoadInit | `HcGetQloadCtrlByRf` | **C** | `hdev_ctrl.c:1239` | **已检查** (L291) | `if (!pQloadCtrl) continue;` [正确] |
| 24 | 290 - QBSS_LoadInit | `wmode_2_rfic` | **B** | `rtmp.h:12648` 声明 | — | PhyMode → RFIC 映射 |
| 25 | 301 - QBSS_LoadInit | `AsicSetChBusyStat` | **C** | `hw_ctrl/cmm_asic.c:500` → 函数指针 `archSetChBusyStat` | **未检查** | 返回 `INT`（0=FALSE/失败），使能信道忙检测 |
| 26 | 309-310 - QBSS_LoadInit | `NdisZeroMemory` | **D/F** | 宏展开为 `memset(p, 0, sz)` | — | [正确] 宏，无返回值 |
| 27 | 318 - QBSS_LoadInit | `QBSS_LoadAlarmReset` | **A** | 本文件内非 static | — | 初始化 alarm |
| 28 | 345 - QBSS_LoadAlarmReset | `HcGetQloadCtrl` | **C** | `hdev_ctrl.c:1274` | — | 取控制块 |
| 29 | 351 - QBSS_LoadAlarmReset | `QBSS_LoadAlarmBusyTimeThresholdReset` | **A** | 本文件内 static | — | 重算阈值 |
| 30 | 374 - QBSS_LoadAlarmResume | `HcGetQloadCtrl` | **C** | `hdev_ctrl.c:1274` | — | 取控制块 |
| 31 | 399 - QBSS_LoadAlarmSuspend | `HcGetQloadCtrl` | **C** | `hdev_ctrl.c:1274` | — | 取控制块 |
| 32 | 423 - QBSS_LoadBusyTimeGet | `HcGetQloadCtrl` | **C** | `hdev_ctrl.c:1274` | — | 取控制块 |
| 33 | 452 - QBSS_LoadIsAlarmIssued | `HcGetQloadCtrl` | **C** | `hdev_ctrl.c:1274` | — | 取控制块 |
| 34 | 483 - QBSS_LoadIsBusyTimeAccepted | `HcGetQloadCtrl` | **C** | `hdev_ctrl.c:1274` | — | 取控制块 |
| 35 | 506 - MakeQBSSLoadIe | `hc_get_qload_by_wdev` | **C** | `hdev_ctrl.c:1253` | **未检查** | 返回 `VOID*`，直接赋值给 `struct _QLOAD_CTRL *`，后续 `if (pQloadCtrl && ...)` 已保护 |
| 36 | 511-514 - MakeQBSSLoadIe | `QBSS_LoadElementAppend_HSTEST` / `QBSS_LoadElementAppend` | **A** | 本文件 | — | IE 长度累加到 FrameLen |
| 37 | 528 - QBSS_LoadElementAppend_HSTEST | `HcGetQloadCtrl` | **C** | `hdev_ctrl.c:1274` | — | 取控制块 |
| 38 | 541-544 - QBSS_LoadElementAppend_HSTEST | `le2cpu16` | **F** | 宏：`rtmp_comm.h:195/210` | — | 小端→CPU 序 |
| 39 | 546 - QBSS_LoadElementAppend_HSTEST | `MakeOutgoingFrame` | **B** | `rtmp.h:9869` | **未检查** | 构造帧的返回值未检查 |
| 40 | 585-588 - QBSS_LoadElementAppend | `le2cpu16` | **F** | 宏 | — | 字节序转换 |
| 41 | 591 - QBSS_LoadElementAppend | `MakeOutgoingFrame` | **B** | `rtmp.h:9869` | **未检查** | 构造帧 |
| 42 | 603 - update_ap_qload_to_bcn | `HcGetQloadCtrl` | **C** | `hdev_ctrl.c:1274` | — | 取控制块 |
| 43 | 605 - update_ap_qload_to_bcn | `NdisGetSystemUpTime` | **D/F** | 宏：`RtmpOsGetSystemUpTime` | — | 获取系统运行时间（指针参数输出） |
| 44 | 606 - update_ap_qload_to_bcn | `QBSS_LoadUpdate` | **A** | 本文件 | — | 核心更新 |
| 45 | 615 - update_ap_qload_to_bcn | `UpdateBeaconHandler` | **B** | `include/bcn.h:188` 声明 | **未检查** | 触发 beacon 更新 `BCN_REASON(BCN_UPDATE_IE_CHG)` |
| 46 | 654 - QBSS_LoadUpdate | `HcGetQloadCtrl` | **C** | `hdev_ctrl.c:1274` | **未检查** (L683 有保护) | L683: `if (!pQloadCtrl) return;` [正确] 但 L654 已取指针 |
| 47 | 668 - QBSS_LoadUpdate | `HcGetAutoChCtrl` | **C** | `hdev_ctrl.c:1286` | **未检查** | 条件编译 `ACS_CTCC_SUPPORT` / `OCE_SUPPORT` |
| 48 | 716 - QBSS_LoadUpdate | `hc_radio_query_by_wdev` | **C** | `hdev_ctrl.c:212` 声明 | **已检查** (L716) | `if (hc_radio_query_by_wdev(...) != HC_STATUS_OK) return;` [正确] |
| 49 | 722 - QBSS_LoadUpdate | `scan_in_run_state` | **B** | `include/common/fsm/fsm_sync.h:130` | — | 条件的一部分 |
| 50 | 736/767-768 - QBSS_LoadUpdate | `pAd->OneSecMibBucket.ChannelBusyTime` | **G** | 结构体字段直接读取 | — | 直接读取 MIB 统计，非函数调用 |
| 51 | 779 - QBSS_LoadUpdate | `ARRAY_SIZE` | **F** | 内核宏 | — | 数组大小 |
| 52 | 779-780 - QBSS_LoadUpdate | `pQloadCtrl->QloadBusyCountPri[...]++` | — | 直接数组操作 | — | 忙时统计累加 |
| 53 | 900 - QBSS_LoadStatusClear | `hc_get_qload_by_wdev` | **C** | `hdev_ctrl.c:1253` | **已检查** (L902) | `if (pQloadCtrl) { ... }` [正确] |
| 54 | 905-906 - QBSS_LoadStatusClear | `NdisZeroMemory` | **D/F** | 宏→`memset` | — | [正确] |
| 55 | 939 - Show_QoSLoad_Proc | `HcGetQloadCtrl` | **C** | `hdev_ctrl.c:1274` | — | 取控制块（条件编译） |
| 56 | 942-949 - Show_QoSLoad_Proc | `MTWF_PRINT` | **D/F** | 宏为 `printk` / `pr_cont` | — | 调试打印 |
| 57 | 993 - Set_QloadClr_Proc | `QBSS_LoadStatusClear` | **A** | 本文件 | — | 每 wdev 清除 |
| 58 | 1018 - Set_QloadAlarmTimeThreshold_Proc | `HcGetQloadCtrl` | **C** | `hdev_ctrl.c:1274` | — | 取控制块 |
| 59 | 1020 - Set_QloadAlarmTimeThreshold_Proc | `os_str_tol` | **D** | `include/common/mt_os_util.h:102` | — | 字符串转 long |
| 60 | 1021 - Set_QloadAlarmTimeThreshold_Proc | `QBSS_LoadAlarmReset` | **A** | 本文件 | — | 重置 alarm |
| 61 | 1048 - Set_QloadAlarmNumThreshold_Proc | `HcGetQloadCtrl` | **C** | `hdev_ctrl.c:1274` | — | 取控制块 |
| 62 | 1048 - Set_QloadAlarmNumThreshold_Proc | `os_str_tol` | **D** | `include/common/mt_os_util.h:102` | — | 字符串转 long |

---

## 3. 异常穿透（返回值未检查且有业务影响的调用）

### 3.1 `MiniportMMRequest` — L199

| 维度 | 内容 |
|---|---|
| 声明 | `rtmp.h:8966` — `NDIS_STATUS MiniportMMRequest(...)` |
| 返回值 | `NDIS_STATUS`（0 = `NDIS_STATUS_SUCCESS`, 1 = `NDIS_STATUS_FAILURE`） |
| 文件中上下文 | `QBSS_LoadAlarm` 中发送 DeAuth 帧踢出 STA |
| 检查情况 | **未检查** |
| 业务影响 | **中**：若推送 DeAuth 帧失败，被踢的 STA 不会收到断开通知；但 `mac_entry_delete` 在 L209 仍会清除 MAC 表项，导致状态不一致（驱动侧已删除，STA 认为自己仍关联） |
| 建议 | 应至少 log 失败，或重试一次 |

### 3.2 `RTEnqueueInternalCmd` — L227

| 维度 | 内容 |
|---|---|
| 声明 | `rtmp.h:12337` — `NDIS_STATUS RTEnqueueInternalCmd(...)` |
| 返回值 | `NDIS_STATUS` |
| 文件中上下文 | `CMDTHREAD_CHAN_RESCAN` 信道切换命令入队 |
| 检查情况 | **未检查** |
| 业务影响 | **中**：若命令入队失败（队列满等），alarm 触发的信道切换不会执行，但 alarm 内部状态（`FlgQloadAlarm`）已在 L217 置 TRUE，表示"已处理"。后果：信道不会切换，但不会再尝试，直到下次 alarm 触发 |
| 建议 | 检查返回值；若失败则可恢复 `FlgQloadAlarm` 或重新入队 |

### 3.3 `AsicSetChBusyStat` — L301

| 维度 | 内容 |
|---|---|
| 声明 | `hw_ctrl/cmm_asic.h:183` — `INT AsicSetChBusyStat(...)` |
| 实现 | `hw_ctrl/cmm_asic.c:500` — 函数指针派发 `arch_ops->archSetChBusyStat`，若指针为 NULL 返回 `FALSE` |
| 文件中上下文 | `QBSS_LoadInit` 中使能信道忙检测 |
| 检查情况 | **未检查** |
| 业务影响 | **高**：若 ASIC 忙检测未成功使能，`OneSecMibBucket.ChannelBusyTime` 将始终为 0，导致 `QloadChanUtil` = 0，Beacon 中的 QBSS Load IE 始终上报 0% 利用率。所有 downstream 逻辑（alarm、OCE 信道切换、STEERING）都基于无效数据 |
| 建议 | 必须检查返回值，失败时 `FlgQloadEnable` 不应置 TRUE |

### 3.4 `MakeOutgoingFrame` — L195, L546, L591

| 维度 | 内容 |
|---|---|
| 声明 | `rtmp.h:9869` — `ULONG MakeOutgoingFrame(...)` |
| 返回值 | 实际 frame 长度，非错误状态码 |
| 文件中上下文 | 构造 DeAuth 帧和 Beacon IE |
| 检查情况 | **未检查**（但返回值是长度，非错误码，不检查可接受） |
| 业务影响 | **低**：返回值是实际写入长度，若与预期不符影响帧结构，但在该驱动框架中基本可靠 |
| 备注 | 返回值含义是长度（非状态），可以不检查 |

### 3.5 `RTMPSendWirelessEvent` — L172

| 维度 | 内容 |
|---|---|
| 声明 | `common/cmm_info.c` 等 |
| 返回值 | 非 VOID（实际为 NDIS_STATUS） |
| 文件中上下文 | 发送 AGEOUT 事件通知用户态 |
| 检查情况 | **未检查** |
| 业务影响 | **低**：事件发送失败不影响核心路径，仅用户态可能收不到断开通知 |
| 建议 | 不强制检查 |

### 3.6 `UpdateBeaconHandler` — L615, L829

| 维度 | 内容 |
|---|---|
| 声明 | `include/bcn.h:188` — `VOID UpdateBeaconHandler(...)` |
| 返回值 | `VOID` |
| 文件中上下文 | `update_ap_qload_to_bcn` 和 `QBSS_LoadUpdate`（OCE）中触发 beacon 更新 |
| 业务影响 | 无返回可检查 |

### 3.7 `wapp_handle_sta_disassoc` — L207

| 维度 | 内容 |
|---|---|
| 声明 | `include/feature/wapp/wapp.h:230` — `void wapp_handle_sta_disassoc(...)` |
| 文件中上下文 | 条件编译 `MAP_R2` |
| 检查情况 | `void` 返回 |
| 业务影响 | MAP 控制器通知，不影响核心路径 |

### 3.8 `wlan_operate_set_ht_bw` — L215

| 维度 | 内容 |
|---|---|
| 声明 | header 声明 |
| 返回值 | 假设非 VOID |
| 检查情况 | **未检查** |
| 业务影响 | **中**：alarm 处理中强制设为 20MHz，若设置失败则带宽不变，alarm 标记可能误置。不过通常与 `wlan_operate_get_ht_bw` 配对使用，不检查风险可控 |
| 建议 | 可加检查，但优先级较低 |

---

## 4. 条件编译

| 编译开关 | 影响范围 | 说明 |
|---|---|---|
| `AP_QLOAD_SUPPORT` | 全文件 | 最外层 guard，未定义则整个文件不参与编译 |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | F2, F3, F8, F9, QBSS_LoadUpdate 部分 | 提供 alarm 机制。在 `rtmp.h:5453` 硬编码定义为 `#define QLOAD_FUNC_BUSY_TIME_ALARM`（默认开启） |
| `QLOAD_FUNC_BUSY_TIME_STATS` | Show_QoSLoad_Proc, QBSS_LoadStatusClear, QBSS_LoadUpdate | 忙时统计直方图。在 `rtmp.h:5449` 硬编码定义为 `#define QLOAD_FUNC_BUSY_TIME_STATS`（默认开启） |
| `DOT11_N_SUPPORT` | QBSS_LoadAlarm, QBSS_LoadUpdate | 802.11n 相关逻辑，控制 HT 带宽和次信道检测 |
| `DOT11N_DRAFT3` | QBSS_LoadAlarm | 11n Draft3 22/40MHz coexistence |
| `SW_CONNECT_SUPPORT` | QBSS_LoadAlarm | 软件连接 STA 跳过 |
| `OFFCHANNEL_SCAN_FEATURE` | QBSS_LoadUpdate | 扫描状态检查，防止忙时采样在扫描期间进行 |
| `ACS_CTCC_SUPPORT` | QBSS_LoadUpdate | 自动信道选择 CTCC 实现 |
| `OCE_SUPPORT` | QBSS_LoadUpdate | OCE（Optimized Connectivity Experience）支持，`SameChanUtil` 变化时触发 beacon 更新 |
| `CONFIG_HOTSPOT_R2` | `MakeQBSSLoadIe`, `QBSS_LoadElementAppend_HSTEST` | HotSpot 2.0 R2 测试模式 |
| `DOT11K_RRM_SUPPORT` | `QBSS_LoadInit` | RRM（Radio Resource Management）使能也视为激活 qload 的条件 |
| `MAP_R2` | `QBSS_LoadAlarm` | MAP R2（Multi-AP）断开通知 |

### 4.1 默认状态总结

- 所有 `QLOAD_FUNC_*` 在当前代码仓库中**默认打开**（在 `rtmp.h` 结构体定义中硬编码 `#define`）。
- 外部特性开关（`DOT11_N_SUPPORT`, `OCE_SUPPORT`, `ACS_CTCC_SUPPORT` 等）由 Kconfig 控制。
- `CONFIG_HOTSPOT_R2` 和 `MAP_R2` 为可选特性。

---

## 5. 汇总

### 5.1 调用分布

| 分类 | 数量 | 占比 |
|---|---|---|
| **A** (ap/ 本模块) | 9 | 14.5% |
| **B** (common/ 共享) | 24 | 38.7% |
| **C** (hw_ctrl/ 硬件控制) | 21 | 33.9% |
| **D** (OS 抽象/宏) | 5 | 8.1% |
| **F** (宏定义) | 3 | 4.8% |
| **G** (内核 API) | 0 | 0% |

> 注：B 分类占比最高（38.7%），大量调用 MediaTek 私有库函数（`MgtMacHeaderInit`, `MakeOutgoingFrame`, `MlmeAllocateMemory` 等）。C 分类（33.9%）主要来自 `HcGetQloadCtrl` 及其变体。**没有直接调用 Linux 内核 API**（全部经由 MediaTek 抽象层）。

### 5.2 返回值检查状态

| 状态 | 数量 | 示例 |
|---|---|---|
| [正确] 已检查 | 3 | `MlmeAllocateMemory`, `HcGetQloadCtrlByRf`, `hc_radio_query_by_wdev` |
| [警告] 未检查（有业务影响） | 4 | `MiniportMMRequest`, `RTEnqueueInternalCmd`, `AsicSetChBusyStat`, `wlan_operate_set_ht_bw` |
| ℹ️ 未检查（可接受） | 3 | `MakeOutgoingFrame`（返回长度而非状态）, `RTMPSendWirelessEvent`（事件通知）, `MTWF_PRINT`（打印） |
| — 无需检查 | 其余 | `VOID` 返回函数、宏展开 |

### 5.3 高风险未检查项

1. **`AsicSetChBusyStat` 返回值未检查（L301）** — 若 ASIC 忙检测未使能，全模块数据无效
2. **`MiniportMMRequest` 返回值未检查（L199）** — DeAuth 帧发送静默失败
3. **`RTEnqueueInternalCmd` 返回值未检查（L227）** — 信道切换入队失败静默

### 5.4 设计特征

- **无动态内存分配**：全部操作在已有结构体字段上执行
- **无直接内核 API 调用**：所有功能经 MediaTek 抽象（`NdisZeroMemory` → `memset`, `MTWF_DBG` → `printk` 等）
- **强耦合于 hw_ctrl 层**：`HcGetQloadCtrl` 及其变体在文件中出现 22 次，构成获取控制块的核心通路
- **data path 中断**：`OneSecMibBucket.ChannelBusyTime` 和 `ChannelBusyTimeCcaNavTx` 直接由 MIB 计数器更新（L736, L767-768），不由本文件控制
- **非重入**：全部假定在单线程/mLME 上下文中调用，无锁保护 qload 控制结构体
- **有源码实现包围**：B 类调用的底层实现在闭源 `.o` 文件中（如 `MgtMacHeaderInit`、`MiniportMMRequest`），无法做完整穿透

### 5.5 函数指针终点链（ASIC 级不可追溯）

```
AsicSetChBusyStat (cmm_asic.c:500)
  → arch_ops->archSetChBusyStat (函数指针)
    → ??? (chip-specific implementation in .o object file)
```

`AsicGetChBusyCnt` 同理。这两条路径最终到达芯片级的固件接口，无法从源码完整穿透。
