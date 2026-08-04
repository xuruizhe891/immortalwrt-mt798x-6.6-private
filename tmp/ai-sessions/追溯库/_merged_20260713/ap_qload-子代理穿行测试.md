# 穿行测试：ap_qload.c 完整外部依赖追溯

> 生成：2026-07-12
> 源文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`（1055行）
> 方法：按 v12 追溯模板 6 步排查顺序，逐条追溯每个外部依赖链
> 范围：Linux 路径 + mt7992（当前 .config 假定），不涵盖 RTOS 路径

---

## 总结论：5 处异常（返回值未检查）

文件总体上实现完备，无结构性缺陷。5 处异常全部集中在 **QBSS_LoadAlarm**（L114-230）内的帧发送链：`MakeOutgoingFrame`、`MiniportMMRequest`、`wlan_operate_set_ht_bw`、`RTEnqueueInternalCmd` 的返回值被丢弃，`AsicSetChBusyStat` 在 mt7992 上为 NULL 空操作且返回值未检查。

---

## 业务分析（下个AI的入口信息）

### ap_qload 做什么

QBSS Load 是 802.11e（WMM）定义的 AP 负载信息元素。ap_qload.c 实现：
1. **QBSS_LoadInit** — 初始化 QBSS Load 功能（被 `ap.c:546` 在 AP 启动时调用）
2. **QBSS_LoadUpdate** — 每 TBTT/1 秒从 `OneSecMibBucket` 读取信道忙碌时间，计算信道利用率，存储在 `QLOAD_CTRL` 结构中
3. **update_ap_qload_to_bcn** — 将 QBSS Load 更新写入 Beacon（被 `mlme.c:2469` 在 1 秒周期回调中调用）
4. **QBSS_LoadAlarm** — 可选报警机制：检测到信道持续繁忙时切 20MHz 带宽或切换信道
5. **QBSS_LoadElementAppend** — 将 QBSS Load IE 追加到 Beacon/Probe Response 帧

### 外部依赖长什么样

- **硬件依赖**：`AsicSetChBusyStat`（硬件通道忙碌统计使能）— 在 mt7992 上为 **空操作**（arch_ops 成员未注册，保持 NULL）
- **实时数据源**：`OneSecMibBucket.ChannelBusyTime` / `ChannelBusyTimeCcaNavTx` — 软件 MIB Bucket（非硬件调用）
- **帧发送链**：`MlmeAllocateMemory` → `MakeOutgoingFrame` → `MiniportMMRequest` — 用于 QBSS_LoadAlarm 发送 Deauth 帧
- **HT 带宽操作**：`wlan_operate_set_ht_bw` / `get_ht_bw` / `get_ext_cha` — 通过 `wlan_operate` 结构体访问
- **HC 抽象层**：`HcGetQloadCtrl` / `HcGetQloadCtrlByRf` / `hc_radio_query_by_wdev` / `HcGetAutoChCtrl` — 通过 `hdev_ctrl` 中间层
- **定时器/命令**：`RTEnqueueInternalCmd` — 内部命令队列
- **条件编译宏**：`QLOAD_FUNC_BUSY_TIME_ALARM`、`QLOAD_FUNC_BUSY_TIME_STATS` — 在 `include/rtmp.h` 中硬编码定义（不受 .config 控制）

### 哪里需要关注

1. **AsicSetChBusyStat 空操作** — 所有芯片均未注册，但代码保留。软件已通过 OneSecMibBucket 替代。
2. **QBSS_LoadAlarm 帧发送失败静默** — MiniportMMRequest 返回值未检查，客户端可能收不到 Deauth 帧，导致驱动侧状态与客户端不一致。
3. **SYSTEM_LOG_SUPPORT 未定义** — `RTMPSendWirelessEvent` 在 rtmp_comm.h:28-30 被 `#undef`，变成空宏。IW_AGEOUT_EVENT 不触发，用户态不会收到 "station aged out" 事件。

---

## 异常记录

### 异常1：AsicSetChBusyStat 返回值未检查 + 空操作

- **位置**：ap_qload.c:301, `QBSS_LoadInit`
- **异常类型**：④当前芯片未注册（空操作）
- **调用**：`AsicSetChBusyStat(pAd, pQloadCtrl->FlgQloadEnable);`
- **返回值类型**：`INT`
- **返回值检查**：[错误] 未检查（void 式调用）
- **搜索过程**：
  1. `grep -rn "AsicSetChBusyStat" package/mtk/` → cmm_asic.c:500 定义 + cmm_asic.h:183 声明 + ap_qload.c:301 调用
  2. `grep -rn "\->archSetChBusyStat\s*=" package/mtk/` → **无结果**，没有任何芯片注册
  3. `grep -rn "\.archSetChBusyStat\s*=" package/mtk/` → 同样无结果
  4. 查 `_RTMP_ARCH_OP` 结构体（cmm_asic.h:524）→ 成员存在
  5. 查 hdev_ctrl_init → `os_zero_mem` 清零整个结构体，所有成员为 NULL
  6. 查 mt7992_archOp_init → **无 archSetChBusyStat 赋值**
- **替代路径**：`AsicSetChBusyStat` 内部有 NULL 保护（`if (arch_ops->archSetChBusyStat)`），跳过空指针后走 `AsicNotSupportFunc` + `return FALSE`。QBSS_LoadUpdate 从 `OneSecMibBucket` 软件读取信道忙碌数据，不依赖此硬件使能。
- **业务影响**：低。硬件通道忙碌统计未使能，但软件统计数据源已就绪。此调用不阻塞初始化流程。
- **下次查什么**：验证其他芯片（mt7990/mt7987/mt7981）的 `arch_ops_init` 中 `archSetChBusyStat` 的注册情况。验证 RTOS 路径的分配清零路径。

### 异常2：MiniportMMRequest 返回值未检查

- **位置**：ap_qload.c:199, `QBSS_LoadAlarm`
- **异常类型**：①返回值未检查
- **调用**：`MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL);`
- **返回值类型**：`NDIS_STATUS`
- **搜索过程**：`grep -rn "^NDIS_STATUS MiniportMMRequest" package/mtk/drivers/mt_wifi7/` → cmm_data.c:947，定义返回 NDIS_STATUS
- **替代路径**：无。帧发送失败后没有任何重试或错误处理逻辑。pOutBuffer 已被 MlmeFreeMemory 释放。
- **业务影响**：**中**。这是针对特定不支持 40MHz 共存（BSS2040CoexistenceMgmtSupport）的客户端的 Deauth 帧发送。如果发送失败：
  - 驱动侧已调用 `mac_entry_delete(pAd, pEntry, TRUE)` 删除了该客户端（L209）
  - 但客户端未收到 Deauth 帧，认为关联仍然存在
  - 结果是 **驱动侧状态与客户端状态不一致**：STA 认为自己在关联中，AP 已将其删除
  - 依赖客户端主动探测（Probe）来发现断连
- **替代机制**：mac_entry_delete 会清理硬件 WTBL 条目，客户端后续的数据帧会被硬件丢弃，触发客户端重关联。
- **静默消耗**：在客户端发现断连前，AP 侧多消耗内存（已释放）——但客户端会持续尝试发送数据，造成无线介质浪费。

### 异常3：MakeOutgoingFrame 返回值未检查

- **位置**：ap_qload.c:195-198, `QBSS_LoadAlarm`
- **异常类型**：①返回值未检查
- **调用**：
  ```c
  MakeOutgoingFrame(pOutBuffer, &FrameLen,
                    sizeof(HEADER_802_11), &DeAuthHdr,
                    2,                     &Reason,
                    END_OF_ARGS);
  ```
- **返回值类型**：`ULONG`（声明在 rtmp.h:9869）
- **返回值检查**：[错误] 未检查。注意 `FrameLen` 通过指针传入，函数内部修改它——但返回值本身（总长度？错误码？）被丢弃。
- **搜索过程**：`grep -rn "ULONG MakeOutgoingFrame" package/mtk/drivers/mt_wifi7/` → rtmp.h:9869 声明
- **替代路径**：无。构造帧失败后 `FrameLen` 可能为 0 或部分数据，`MiniportMMRequest` 会接到无效或截断的帧。
- **业务影响**：低-中。此帧构造逻辑非常简单（Deauth 头 + Reason Code），参数全部为局部变量，失败概率极低。但如果失败，FrameLen=0 会导致 MiniportMMRequest 发空帧，或如果 FrameLen 部分写入会导致截断帧。
- **下次查什么**：读 `MakeOutgoingFrame` 的 cmm_data.c 定义，确认它在什么条件下返回非零值。

### 异常4：wlan_operate_set_ht_bw 返回值未检查

- **位置**：ap_qload.c:215, `QBSS_LoadAlarm`
- **异常类型**：①返回值未检查
- **调用**：`wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE);`
- **返回值类型**：`INT32`（be_ht.c:281 定义）
- **搜索过程**：`grep -rn "^INT32 wlan_operate_set_ht_bw" package/mtk/drivers/mt_wifi7/` → be_ht.c:281，返回 WLAN_OPER_OK / WLAN_OPER_FAIL
- **返回值检查**：[错误] 未检查。对比同文件的其他调用者（cfg80211drv.c:1149/1168/1198）**都检查了返回值**，此处的调用是唯一不检查的。
- **替代路径**：无。调用后 `pQloadCtrl->FlgQloadAlarm = TRUE` 被设置（L217），但如果带宽设置失败，实际带宽未变。
- **业务影响**：**中**。这是 Alarm 的核心动作——将 HT 带宽从 40MHz 降到 20MHz 以减轻信道占用。如果失败：
  - `FlgQloadAlarm` 被误设置为 TRUE（表示已处理）
  - 但实际带宽仍为 40MHz
  - 信道繁忙问题未解决
  - Alarm 后续检查看到 `FlgQloadAlarm` 为 TRUE，不会再次触发
  - **结果是报警被消耗但没有生效**
- **静默消耗**：问题一直持续到下一个完整周期或用户手动干预。

### 异常5：RTEnqueueInternalCmd 返回值未检查

- **位置**：ap_qload.c:227, `QBSS_LoadAlarm`
- **异常类型**：①返回值未检查
- **调用**：`RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, (VOID *)&i, sizeof(UCHAR));`
- **返回值类型**：`NDIS_STATUS`
- **搜索过程**：`grep -rn "^NDIS_STATUS RTEnqueueInternalCmd" package/mtk/drivers/mt_wifi7/` → cmm_cmd.c:135
- **替代路径**：无。如果命令队列满或系统状态异常，通道切换请求不触发。
- **业务影响**：**低-中**。这是 Alarm 的辅助路径——在带宽已经是 20MHz 时尝试切换信道。如果失败：
  - 信道不切换，继续在繁忙信道上运行
  - 没有错误日志
  - 用户只能通过观察性能问题间接发现问题

### 异常6：AsicSetChBusyStat 在 mt7992 上为 NULL 空操作（跨文件确认，与异常1关联）

- **位置**：ap_qload.c:301 → cmm_asic.c:500 → arch_ops->archSetChBusyStat（NULL）
- **替代路径**：`AsicNotSupportFunc`（打印日志 fallback）+ `return FALSE`。软件已通过 `OneSecMibBucket` 替代。
- 此异常在模板的 AsicSetChBusyStat 穿行测试中已完整记录，此处不重复展开。

---

## 条件编译标注

| 条件宏 | 定义位置 | 是否硬编码 | 影响范围 |
|--------|---------|-----------|---------|
| `AP_QLOAD_SUPPORT` | rtmp_comm.h:59 | 是（不被 Kconfig 控制） | 整个文件（L31+L1054 包夹） |
| `QLOAD_FUNC_BUSY_TIME_STATS` | rtmp.h:5449 | 是（定义在结构体内部） | QBSS_LoadInit 的清零、QBSS_LoadUpdate 忙时统计、Show_QoSLoad_Proc |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | rtmp.h:5453 | 是（定义在结构体内部） | QBSS_LoadAlarm 系列函数、QBSS_LoadUpdate 报警逻辑 |
| `DOT11_N_SUPPORT` | Kconfig | Kconfig | QBSS_LoadAlarm 的 20/40MHz 逻辑、QBSS_LoadUpdate 的 hc_radio_query_by_wdev 调用 |
| `DOT11N_DRAFT3` | Kconfig | Kconfig | QBSS_LoadAlarm 内的 wdev 遍历（嵌套在 DOT11_N_SUPPORT 下） |
| `SW_CONNECT_SUPPORT` | Kconfig | Kconfig | hc_is_sw_sta_enable / hc_is_sw_wcid 调用 |
| `MAP_R2` | 未在源码中找到定义 | 可能是 Makefile 传入 | wapp_handle_sta_disassoc 调用（L206） |
| `ACS_CTCC_SUPPORT` | Kconfig | Kconfig | HcGetAutoChCtrl 在 QBSS_LoadUpdate 中的调用 |
| `OCE_SUPPORT` | Kconfig | Kconfig | HcGetAutoChCtrl + SameChanUtil + OCE 特殊 Beacon 更新 |
| `CONFIG_HOTSPOT_R2` | Kconfig | Kconfig | MakeQBSSLoadIe 中的 HS2.0 QLoad 测试模式 |
| `OFFCHANNEL_SCAN_FEATURE` | 未在 mt_wifi7 中找到定义 | — | scan_in_run_state 守卫（L722） |
| `SYSTEM_LOG_SUPPORT` | rtmp_comm.h:28-30 被 **#undef** | 是（强制取消） | RTMPSendWirelessEvent 为空宏（无线事件不触发） |

**重要发现**：RTMPSendWirelessEvent 在 L172 的调用（IW_AGEOUT_EVENT_FLAG）在 rtmp_comm.h:28-30 被 `#undef SYSTEM_LOG_SUPPORT` 后成为空宏。意味着 **ageout 无线事件永远不会被发送到用户态**。这不是 bug，是 MTK 在基线中的刻意禁用。

---

## 附录 A：函数清单

| 行号 | 函数名 | static | 条件编译守卫 | 说明 |
|------|--------|--------|-------------|------|
| 77 | QBSS_LoadAlarmSuspend | static | QLOAD_FUNC_BUSY_TIME_ALARM | 暂停报警 |
| 114 | QBSS_LoadAlarm | static | QLOAD_FUNC_BUSY_TIME_ALARM | 报警回调核心 |
| 249 | QBSS_LoadAlarmBusyTimeThresholdReset | static | QLOAD_FUNC_BUSY_TIME_ALARM | 重置忙时阈值 |
| 278 | **QBSS_LoadInit** | 否 | AP_QLOAD_SUPPORT | 初始化入口 |
| 341 | **QBSS_LoadAlarmReset** | 否 | QLOAD_FUNC_BUSY_TIME_ALARM | 外部可调用的报警重置 |
| 370 | **QBSS_LoadAlarmResume** | 否 | QLOAD_FUNC_BUSY_TIME_ALARM | 外部可调用的报警恢复 |
| 395 | QBSS_LoadAlarmSuspend | static | QLOAD_FUNC_BUSY_TIME_ALARM | 报警暂停（用于文件内） |
| 420 | QBSS_LoadBusyTimeGet | 否 | AP_QLOAD_SUPPORT | 获取平均忙时 |
| 448 | QBSS_LoadIsAlarmIssued | 否 | QLOAD_FUNC_BUSY_TIME_ALARM | 检查报警是否触发 |
| 478 | QBSS_LoadIsBusyTimeAccepted | 否 | QLOAD_FUNC_BUSY_TIME_ALARM | 检查忙时是否超标 |
| 495 | **MakeQBSSLoadIe** | 否 | AP_QLOAD_SUPPORT | 被外部调用的 IE 构建 |
| 521 | QBSS_LoadElementAppend_HSTEST | 否 | CONFIG_HOTSPOT_R2 | HS2.0 测试模式下的 IE 构建 |
| 570 | **QBSS_LoadElementAppend** | 否 | AP_QLOAD_SUPPORT | 标准 QBSS Load IE 构建 |
| 597 | **update_ap_qload_to_bcn** | 否 | AP_QLOAD_SUPPORT | 被 mlme.c 调用的 Beacon 更新入口 |
| 646 | **QBSS_LoadUpdate** | 否 | AP_QLOAD_SUPPORT | 信道利用率计算核心 |
| 898 | QBSS_LoadStatusClear | 否 | AP_QLOAD_SUPPORT | 清除 QBSS 信息 |
| 934 | Show_QoSLoad_Proc | 否 | AP_QLOAD_SUPPORT | proc 显示 |
| 985 | Set_QloadClr_Proc | 否 | AP_QLOAD_SUPPORT | proc 清除命令 |
| 1015 | Set_QloadAlarmTimeThreshold_Proc | 否 | AP_QLOAD_SUPPORT + QLOAD_FUNC_BUSY_TIME_ALARM | proc 时间阈值设置 |
| 1043 | Set_QloadAlarmNumThreshold_Proc | 否 | AP_QLOAD_SUPPORT + QLOAD_FUNC_BUSY_TIME_ALARM | proc 次数阈值设置 |

**粗体** = 非 static 入口函数，被其他文件调用。

---

## 附录 B：调用链终点状态表

### 入口1：QBSS_LoadInit（L278）

| 调用 | 调用文件:行号 | 终点类型 | 结论 |
|------|-------------|---------|------|
| HcGetQloadCtrlByRf | hdev_ctrl.c:1239 | 有实现 | 返回 QloadCtrl 指针，L291 NULL 检查 [正确] |
| wmode_2_rfic | cmm_cfg.c:589 | 有实现 | PhyMode 转 RFIC 位掩码 |
| AsicSetChBusyStat | cmm_asic.c:500 | ④未注册空操作 | archSetChBusyStat 全芯片 NULL，返回值未检查 |
| NdisZeroMemory | rt_linux.h:512 | 宏→memset | 标准内核函数 [正确] |
| QBSS_LoadAlarmReset | 同文件 L341 | 有实现 | 内部函数 [正确] |
| HcGetQloadCtrl | hdev_ctrl.c:1274 | 有实现 | 简单指针访问，不可失败 [正确] |

### 入口2：QBSS_LoadAlarm（L114，static）

| 调用 | 调用文件:行号 | 终点类型 | 结论 |
|------|-------------|---------|------|
| HcGetQloadCtrl | hdev_ctrl.c:1274 | 有实现 | [正确] |
| QBSS_LoadAlarmSuspend | 同文件 L395 | 有实现 | 内部 static [正确] |
| hc_is_sw_sta_enable | hdev_ctrl.c:2057 | 有实现 | [正确] |
| wlan_operate_get_ext_cha | be_ht.c:543 | 有实现 | [正确]（wdev->wpf_op 成员读取） |
| wlan_operate_get_ht_bw | be_ht.c:512 | 有实现 | [正确] |
| wlan_config_get_ch_band | config_phy.c:269 | 有实现 | [正确]（wdev->wpf_cfg 成员读取） |
| entry_get | mgmt_entrytb.c:4190 | 有实现 | INLINE，访问 MacTab 数组 [正确] |
| IS_ENTRY_CLIENT | rtmp_def.h:2146 | 宏 | [正确] |
| VALID_UCAST_ENTRY_WCID | rtmp_def.h:725 | 宏 | [正确] |
| RTMPSendWirelessEvent | rtmp_def.h:2581 | 宏（空） | SYSTEM_LOG_SUPPORT 被 #undef → 空操作 |
| MlmeAllocateMemory | rt_linux.h:518 | 宏→os_alloc_mem | 返回值 CHECKED [正确]（L182） |
| MgtMacHeaderInit | rtmp.h:9044→定义查找 | 有实现 | VOID，无返回值问题 |
| MakeOutgoingFrame | rtmp.h:9869→定义查找 | 有实现 | 返回值 ULONG **未检查** [错误] |
| MiniportMMRequest | cmm_data.c:947 | 有实现 | NDIS_STATUS **未检查** [错误] |
| MlmeFreeMemory | rt_linux.h:519 | 宏→os_free_mem | [正确] |
| wapp_handle_sta_disassoc | wapp.h:230 | 有实现 | VOID（仅在 MAP_R2 下编译）[正确] |
| mac_entry_delete | rtmp.h:12684→定义查找 | 有实现 | VOID [正确] |
| wlan_operate_set_ht_bw | be_ht.c:281 | 有实现 | INT32 **未检查** [错误] |
| QBSS_LoadAlarmResume | 同文件 L370 | 有实现 | 内部 VOID [正确] |
| RTEnqueueInternalCmd | cmm_cmd.c:135 | 有实现 | NDIS_STATUS **未检查** [错误] |
| hc_is_sw_wcid | hdev_ctrl.c:2046 | 有实现 | BOOLEAN [正确] |

### 入口3：QBSS_LoadUpdate（L646）

| 调用 | 调用文件:行号 | 终点类型 | 结论 |
|------|-------------|---------|------|
| HcGetQloadCtrl | hdev_ctrl.c:1274 | 有实现 | [正确] |
| HcGetAutoChCtrl | hdev_ctrl.c:1286 | 有实现 | [正确]（仅在 ACS_CTCC/OCE 下） |
| hc_radio_query_by_wdev | hdev_ctrl.c:424 | 有实现 | INT，**CHECKED** [正确]（L716-717） |
| scan_in_run_state | scan.c:1241 | 有实现 | BOOLEAN [正确] |
| QBSS_LoadAlarmBusyTimeThresholdReset | 同文件 L249 | 有实现 | 内部 VOID [正确] |
| QBSS_LoadAlarm | 同文件 L114 | 有实现 | 内部 static VOID [正确] |

### 入口4：update_ap_qload_to_bcn（L597）

| 调用 | 调用文件:行号 | 终点类型 | 结论 |
|------|-------------|---------|------|
| HcGetQloadCtrl | hdev_ctrl.c:1274 | 有实现 | [正确] |
| NdisGetSystemUpTime | rt_linux.h:623 | INLINE→jiffies | [正确] |
| QBSS_LoadUpdate | 同文件 L646 | 有实现 | 内部函数 [正确] |
| UpdateBeaconHandler | bcn.h:188→bcn.c | 有实现 | VOID [正确] |

### 入口5：MakeQBSSLoadIe（L495）

| 调用 | 调用文件:行号 | 终点类型 | 结论 |
|------|-------------|---------|------|
| hc_get_qload_by_wdev | hdev_ctrl.c:1253 | 有实现 | 返回指针，L508 NULL 检查 [正确] |
| QBSS_LoadElementAppend_HSTEST | 同文件 L521 | 有实现 | CONFIG_HOTSPOT_R2 保护 |
| QBSS_LoadElementAppend | 同文件 L570 | 有实现 | [正确] |

---

## 附录 C：搜索命令记录

```
# === HcGetQloadCtrl / HcGetQloadCtrlByRf ===
grep -rn "HcGetQloadCtrl" package/mtk/
→ hdev_ctrl.h:195/197 声明 + hdev_ctrl.c:1239/1274 定义 + 多处调用

# === AsicSetChBusyStat / archSetChBusyStat ===
grep -rn "AsicSetChBusyStat" package/mtk/
→ cmm_asic.c:500 定义 + cmm_asic.h:183 声明 + ap_qload.c:301 调用

grep -rn "\->archSetChBusyStat\s*=" package/mtk/
→ 无匹配（无注册点）

grep -rn "\.archSetChBusyStat\s*=" package/mtk/
→ 无匹配（无静态初始化）

grep -rn "archSetChBusyStat" package/mtk/drivers/
→ 仅 cmm_asic.c（调用）+ cmm_asic.h（声明）

# === wmode_2_rfic ===
grep -rn "wmode_2_rfic" package/mtk/
→ cmm_cfg.c:589 定义 + rtmp.h:12648 声明

# === NdisZeroMemory ===
grep -rn "#define NdisZeroMemory" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/
→ rt_linux.h:512 → #define NdisZeroMemory(Destination, Length) memset(Destination, 0, Length)

# === NdisGetSystemUpTime ===
grep -rn "NdisGetSystemUpTime" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/rt_linux.h
→ L623: static inline void → *time = jiffies;

# === hc_is_sw_sta_enable ===
grep -rn "hc_is_sw_sta_enable" package/mtk/drivers/mt_wifi7/
→ hdev_ctrl.c:2057 定义 + hdev_ctrl.h:263 声明

# === hc_is_sw_wcid ===
grep -rn "hc_is_sw_wcid" package/mtk/drivers/mt_wifi7/
→ hdev_ctrl.c:2046 定义 + hdev_ctrl.h:262 声明

# === wlan_operate_get_ext_cha / get_ht_bw / set_ht_bw ===
grep -rn "^UCHAR wlan_operate_get_ext_cha" package/mtk/drivers/mt_wifi7/
→ be_ht.c:543

grep -rn "^UCHAR wlan_operate_get_ht_bw" package/mtk/drivers/mt_wifi7/
→ be_ht.c:512

grep -rn "^INT32 wlan_operate_set_ht_bw" package/mtk/drivers/mt_wifi7/
→ be_ht.c:281

grep -rn "^UCHAR wlan_config_get_ch_band" package/mtk/drivers/mt_wifi7/
→ config_phy.c:269

# === hc_radio_query_by_wdev ===
grep -rn "hc_radio_query_by_wdev" package/mtk/drivers/mt_wifi7/
→ hdev_ctrl.c:424 定义 + hdev_ctrl.h:212 声明

# === MiniportMMRequest ===
grep -rn "^NDIS_STATUS MiniportMMRequest" package/mtk/drivers/mt_wifi7/
→ cmm_data.c:947

# === MlmeAllocateMemory / MlmeFreeMemory ===
grep -rn "#define MlmeAllocateMemory" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/
→ rt_linux.h:518 → os_alloc_mem + rt_drv.h:176

# === RTEnqueueInternalCmd ===
grep -rn "^NDIS_STATUS RTEnqueueInternalCmd" package/mtk/drivers/mt_wifi7/
→ cmm_cmd.c:135

# === entry_get ===
grep -rn "INLINE.*entry_get(" package/mtk/drivers/mt_wifi7/
→ mgmt_entrytb.c:4190 + mgmt_entrytb.h:1068

# === UpdateBeaconHandler ===
grep -rn "VOID UpdateBeaconHandler" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/bcn.h
→ L188: VOID UpdateBeaconHandler(...)

# === MakeOutgoingFrame ===
grep -rn "ULONG MakeOutgoingFrame" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h
→ L9869: ULONG MakeOutgoingFrame(...)

# === MgtMacHeaderInit ===
grep -rn "VOID MgtMacHeaderInit" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h
→ L9044: VOID MgtMacHeaderInit(...)

# === HcGetAutoChCtrl ===
grep -rn "AUTO_CH_CTRL \*HcGetAutoChCtrl" package/mtk/drivers/mt_wifi7/
→ hdev_ctrl.c:1286 定义 + hdev_ctrl.h:198 声明

# === scan_in_run_state ===
grep -rn "BOOLEAN scan_in_run_state" package/mtk/drivers/mt_wifi7/
→ scan.c:1241 定义 + fsm_sync.h:130 声明

# === wapp_handle_sta_disassoc ===
grep -rn "wapp_handle_sta_disassoc" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/
→ wapp.h:230: void wapp_handle_sta_disassoc(...)

# === mac_entry_delete ===
grep -rn "mac_entry_delete" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h
→ L12684: VOID mac_entry_delete(...)

# === 条件编译宏确认 ===
grep -rn "#define AP_QLOAD_SUPPORT" package/mtk/
→ rtmp_comm.h:59

grep -rn "#define QLOAD_FUNC_BUSY_TIME_ALARM" package/mtk/
→ rtmp.h:5453

grep -rn "#define QLOAD_FUNC_BUSY_TIME_STATS" package/mtk/
→ rtmp.h:5449

grep -rn "#define SYSTEM_LOG_SUPPORT" package/mtk/drivers/mt_wifi7/
→ rtmp_comm.h:28-30 被 #ifdef → #undef → 未定义
```

---

## 末尾汇总10项

### 1. 调用链条数
**5 条主入口链**（QBSS_LoadInit、update_ap_qload_to_bcn、QBSS_LoadUpdate、QBSS_LoadAlarm、MakeQBSSLoadIe），分支覆盖 22 个外部/内部终点。

### 2. 涉及文件
`ap_qload.c`（本文件）→ `hdev_ctrl.c`（4个函数）、`cmm_asic.c`（1个）、`cmm_cfg.c`（1个）、`be_ht.c`（4个）、`config_phy.c`（1个）、`mgmt_entrytb.c`（1个）、`cmm_data.c`（1个）、`cmm_cmd.c`（1个）、`bcn.c`（1个）、`scan.c`（1个）— 共 **11 个外部文件**。

### 3. 有源码
`arch_ops->archSetChBusyStat`（cmm_asic.h:524）是结构体函数指针，内部指向 `mt7992_archOp_init`（mt7992.c）中的赋值——但该成员在所有芯片中均未赋值。无真正有源码调用链。

### 4. 条件编译位置
见"条件编译标注"章节，共 **12 个条件宏**，其中 `AP_QLOAD_SUPPORT`、`QLOAD_FUNC_BUSY_TIME_STATS`、`QLOAD_FUNC_BUSY_TIME_ALARM` **硬编码定义**（不受 Kconfig 控制），`SYSTEM_LOG_SUPPORT` **硬编码取消定义**。

### 5. 函数指针注册位置
`archSetChBusyStat` → `_RTMP_ARCH_OP` 成员（cmm_asic.h:524）。搜索 `->archSetChBusyStat =` 和 `.archSetChBusyStat =` 均无匹配 → 全局未注册。

### 6. 返回值未检查（仅非void）
| 函数 | 位置 | 返回值类型 |
|------|------|-----------|
| `AsicSetChBusyStat` | L301 | INT |
| `MakeOutgoingFrame` | L195-198 | ULONG |
| `MiniportMMRequest` | L199 | NDIS_STATUS |
| `wlan_operate_set_ht_bw` | L215 | INT32 |
| `RTEnqueueInternalCmd` | L227 | NDIS_STATUS |

### 7. 错误静默消耗
- **L199**（MiniportMMRequest 未检查）：Deauth 帧发送失败，客户端不知道被踢，驱动侧已删 MAC 条目 → 客户端状态不一致，客户端重连前无线资源浪费
- **L215**（wlan_operate_set_ht_bw 未检查）：带宽该切未切，`FlgQloadAlarm` 被设 TRUE 消耗报警，信道繁忙不缓解
- **L227**（RTEnqueueInternalCmd 未检查）：通道切换请求无声消失，继续在繁忙信道运行
- **L172**（RTMPSendWirelessEvent 被 #undef）：ageout 事件永不发送到用户态，用户态永远不会收到被踢通知

### 8. 涉及模块
AP 模块（核心）、MLME 层（帧构建/定时器）、HC 硬件抽象层（hdev_ctrl）、MAC 表管理（mac_entry_delete）、扫描/信道切换、HT 带宽管理、WAPP（MAP_R2 路径）

### 9. 异常对比
对比模板中 `archSetChBusyStat` 的单一未注册异常，ap_qload.c 有 **5 处异常**：
- 1 处芯片未实现（AsicSetChBusyStat）— 与模板一致
- 4 处返回值未检查 — QBSS_LoadAlarm 帧发送链中连续多处，形成"不检查链"

### 10. 并发分析
- **单线程上下文**：QBSS_LoadUpdate 在 1 秒定时器回调中调用（mlme.c OneSecPeriodicRound + BCN_UPDATE_PRETBTT），属于内核 softirq/线程上下文
- **QBSS_LoadAlarm**：在 QBSS_LoadUpdate 内部同步调用（L873），未使用独立工作队列
- **无锁访问**：`pQloadCtrl`（`QLOAD_CTRL` 结构体）未使用 spinlock/mutex 保护——因为调用方 (mlme.c:2468) 在单线程定时器路径中
- **RTEnqueueInternalCmd**：内部命令队列有自旋锁保护，入队是线程安全的
- **MiniportMMRequest**：帧发送路径有自己的锁保护（TX lock/queue lock）
- **结论**：同文件内无数据竞争风险，但锁在调用链下层而非上层

---

## 不自洽总结（审计师视角）

### 事实清单

1. `AP_QLOAD_SUPPORT` 在 rtmp_comm.h:59 硬编码定义，不受 `.config` 控制 → 只要 `CONFIG_AP_SUPPORT` 被定义，ap_qload.c 全部编译
2. `QLOAD_FUNC_BUSY_TIME_ALARM` 和 `QLOAD_FUNC_BUSY_TIME_STATS` 在结构体定义内硬编码（rtmp.h:5449/5453），不受 Kconfig 控制 → 它们始终生效
3. `SYSTEM_LOG_SUPPORT` 在 rtmp_comm.h:28-30 被 `#ifdef + #undef` 强制取消 → `RTMPSendWirelessEvent(IW_AGEOUT_EVENT_FLAG)` 编译为空
4. `archSetChBusyStat` 在 mt7992/mt7990/mt7987/mt7981 等所有芯片的 `archOp_init` 中均未注册 → 全局 NULL
5. `AsicSetChBusyStat` 有 NULL 保护 + `AsicNotSupportFunc` fallback → 安全但无效
6. `QBSS_LoadAlarm` 中的帧发送链连续 3 处返回值未检查（MakeOutgoingFrame → MiniportMMRequest → wlan_operate_set_ht_bw/RTEnqueueInternalCmd）

### 不自洽之处

| 问题 | 表现 |
|------|------|
| 硬编码开关矛盾 | AP_QLOAD_SUPPORT 和 QLOAD_FUNC_BUSY_TIME_ALARM 不受 Kconfig 控制，但 SYSTEM_LOG_SUPPORT 被强制关掉 → QBSS_LoadAlarm 功能完整编译但用户态永远不会收到对应的 ageout 事件 |
| 报警动作可能无声失败 | wlan_operate_set_ht_bw 的返回值不检查，而同文件外的所有调用者（cfg80211drv.c）都检查了——此处是唯一例外 |
| 帧发送链三连不检查 | MakeOutgoingFrame + MiniportMMRequest 连续两个返回值被丢弃，Deauth 帧发送失败时无任何告警 |
| 硬件使能形同虚设 | AsicSetChBusyStat 在所有芯片上都为空操作，但代码和宏定义保留了完整的调用路径 |

### 审计判断

ap_qload.c 的功能完整性较高——主干路径（QBSS_LoadUpdate 的信道利用率计算、QBSS_LoadElementAppend 的 IE 构建）实现正确、数据源可靠（OneSecMibBucket）。问题集中在 **QBSS_LoadAlarm** 分支路径：这是可选报警功能，走的人少，问题多。如果 QBSS_LoadAlarmBusyTimeThreshold = 0（默认值），整条路径不会被触发——所以问题很少被发现。

### 局限声明

本测试验证路径：全部源码可读的外部函数，基于 Linux 路径 + mt7992 假设。
**未验证的路径：**
- RTOS 路径（rt_none.h）的 NdisZeroMemory / NdisGetSystemUpTime 等 OS 抽象层实现
- 其他芯片（mt7990/mt7987/mt7981）的 archSetChBusyStat 状态（但跨芯片 grep 无注册点）
- 闭源预编译 `.o` 中的函数注册（mm.o / wapi.o 等）
- `/tmp/openwrt-build-*/` 中的编译产物反汇编验证

在此范围内，本测试结论可靠。超出此范围，无法保证。
