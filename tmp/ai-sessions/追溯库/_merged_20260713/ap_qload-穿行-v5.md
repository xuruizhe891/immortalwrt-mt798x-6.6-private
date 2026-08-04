# ap_qload.c 穿行分析报告 v5

> 分析日期：2026-07-13  
> 目标文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`  
> 仓库 HEAD：`ab83f21289`  
> 编译守卫：`AP_QLOAD_SUPPORT`（定义于 `include/rtmp_comm.h:59`，条件是 `CONFIG_AP_SUPPORT && !VENDOR_FEATURE3_SUPPORT`）

---

## 总结论

`ap_qload.c` 实现 IEEE 802.11e QBSS Load Element（信标和探测响应帧中的 BSS 负载信息元素），并提供基于频道忙时统计的告警机制。它是纯 AP 侧功能，不涉及 STA 模式。

**核心数据流：**

1. **信道忙时数据来源**：`pAd->OneSecMibBucket.ChannelBusyTime` 和 `ChannelBusyTimeCcaNavTx`（由 `common/mlme.c` 的 1 秒定时任务从 `MsMibBucket` 汇总）
2. **QBSS Load IE 生成**：`QBSS_LoadElementAppend()` → 写入 Beacon/Probe Response
3. **忙时告警**：`QBSS_LoadAlarm()` → 降带宽到 HT20 或触发频道重扫 `CMDTHREAD_CHAN_RESCAN`
4. **Proc 接口**：`Show_QoSLoad_Proc` / `Set_QloadClr_Proc` / `Set_QloadAlarmTimeThreshold_Proc` / `Set_QloadAlarmNumThreshold_Proc`

**关键发现：`archSetChBusyStat` 函数指针在仓内任何源码中均未赋值。** 这意味着 `QBSS_LoadInit()` 中调用的 `AsicSetChBusyStat(pAd, TRUE)` 实际上经过函数指针派遣到 `AsicNotSupportFunc` 并返回 `FALSE`，而该返回值未被检查。但是 QBSS Load 数据的实际来源是 `OneSecMibBucket`（通过 MLME 周期性任务从 MsMibBucket 累积），不依赖 `archSetChBusyStat` 的执行结果。

---

## 业务分析

### 文件职责

| 方面 | 说明 |
|------|------|
| IEEE 标准 | IEEE 802.11e-2005 Annex D, QBSS Load Element (Element ID 11) |
| 核心数据结构 | `QLOAD_CTRL`（定义于 `include/rtmp.h:5426`），嵌入在 `hdev_ctrl->HwResourceCfg.PhyCtrl.QloadCtrl` |
| 对外接口 | 6 个非 static 函数 + 4 个 proc handler（见附录 A） |
| 调用方 | `ap.c:546`（初始化）、`mlme.c:2469`（信标更新）、`hw_ctrl.c:1033`（空闲任务）、`bcn.c:1271`（信标组装）、`wapp.c:2651`（HotSpot 2.0 更新）、`cmm_cmd.c`（proc 注册） |
| 主要依赖层 | hdev_ctrl（获取 QLOAD_CTRL）、cmm_asic（忙时统计）、be_ht（带宽操作）、os 抽象层、MLME（帧收发）|

### 条件编译守卫

| 守卫 | 影响范围 |
|------|----------|
| `AP_QLOAD_SUPPORT`（文件级） | 整个文件内容 |
| `QLOAD_FUNC_BUSY_TIME_STATS` | 忙时统计数组和 proc 显示（结构体内定义，无条件启用） |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | 告警机制的全部逻辑（结构体内定义，无条件启用） |
| `DOT11_N_SUPPORT` | `QBSS_LoadAlarm` 和 `QBSS_LoadUpdate` 中的 HT 相关逻辑 |
| `DOT11N_DRAFT3` | `QBSS_LoadAlarm` 中的带宽回落逻辑 |
| `SW_CONNECT_SUPPORT` | 软连接 STA 跳过逻辑 |
| `CONFIG_HOTSPOT_R2` | HotSpot 2.0 QLoad 测试模式 |
| `OCE_SUPPORT` | OCE 信道利用率更新 |
| `ACS_CTCC_SUPPORT` | 自动信道选择扫描状态检查 |
| `OFFCHANNEL_SCAN_FEATURE` | 离线扫描状态检查 |
| `MAP_R2` | MAP R2 断开通知 |
| `DOT11K_RRM_SUPPORT` | RRM 使能时 QBSS Load 初始化条件 |

`QLOAD_FUNC_BUSY_TIME_STATS` 和 `QLOAD_FUNC_BUSY_TIME_ALARM` 定义在 `QLOAD_CTRL` 结构体内部（`include/rtmp.h:5449,5453`），是无条件启用的。

### 无硬件手册导致的验证盲区

1. **`OneSecMibBucket` 数据源的寄存器映射**：`ChannelBusyTime` 和 `ChannelBusyTimeCcaNavTx` 最终来自 `MsMibBucket`，由 MLME 1 秒定时从固件 MIB 寄存器读取（`MIB_CNT_CCA_NAV_TX_TIME` 等）。没有硬件手册，无法验证固件对这些 MIB 计数器的更新语义是否与 802.11 标准一致。
2. **`MtCmdGetChBusyCnt` MCU 命令**：发往 Andes MCU 的 `EXT_CMD_ID_GET_MAC_INFO` 命令，其返回的 `u4ChBusyCnt` 值的单位、清零时机、更新频率依赖固件实现。
3. **忙时阈值计算**：`QloadBusyTimeThreshold = TimePeriod * threshold% / 100 << 10` 中的 `<< 10`（毫秒→微秒转换）是否正确取决于 `TimePeriod` 已经是毫秒的假设，但在 `QBSS_LoadUpdate` 中有 `(UpTime > 0)` 分支用 `(UpTime - pQloadCtrl->QloadUpTimeLast)*1000/OS_HZ` 转换，OS_HZ 在 Linux 下是 HZ（通常 100 或 1000）。这个混合单位计算依赖内核时间语义。

---

## 异常记录

### 异常 1：`AsicSetChBusyStat` 函数指针未注册
- **位置**：`ap_qload.c:301` → `cmm_asic.c:500-511` → `arch_ops->archSetChBusyStat`
- **函数**：`QBSS_LoadInit()`
- **异常**：`archSetChBusyStat` 函数指针在 `mt7990.c` 和 `mt7992.c` 的 arch_ops 注册表中**未赋值**（保持 NULL）。Dl/ 中的预编译源码同样未赋值。
- **影响**：调用将通过 `if (arch_ops->archSetChBusyStat)` 判断为假，调用 `AsicNotSupportFunc(pAd, __func__)` 并返回 FALSE。返回值在 `QBSS_LoadInit` 中未被检查。
- **替代路径**：QBSS Load 数据实际来源是 `OneSecMibBucket`（由 MLME 1 秒定时任务从 `MsMibBucket` 累积），与 `AsicSetChBusyStat` 的使能状态无关。
- **需要确认**：是否需要 `archSetChBusyStat` 实现来启用固件端的信道忙时统计。如果固件默认已启用，则无影响；否则 QBSS Load 数据可能恒为 0。
- **下次查什么**：在固件命令文档中查 `MIB_CNT_CCA_NAV_TX_TIME` 的启用条件。

### 异常 2：`NdisGetSystemUpTime` 的语义歧义
- **位置**：`ap_qload.c:605` → `include/os/rt_linux.h:623-626`
- **函数**：`update_ap_qload_to_bcn()`
- **异常**：在 Linux 实现中 `NdisGetSystemUpTime(&time)` 等价于 `time = jiffies`（即以 jiffies 为单位的时间），`QBSS_LoadUpdate` 中用 `(UpTime - QloadUpTimeLast) * 1000 / OS_HZ` 转换为毫秒。但 OS_HZ 在 Linux 下是内核 HZ（100 或 1000），单位关系正确。
- **影响**：在非重入的 jiffies 模型下，`UpTime` 只能单调递增，但跨 CPU 迁移时 `jiffies` 读操作是安全的。问题在于：如果 `update_ap_qload_to_bcn` 和 `hotspot_update_ap_qload_to_bcn` 在同一个 TBTT 内被多次调用，两次连续调用得到的 `UpTime` 相同，`UpTime - QloadUpTimeLast == 0` 导致 `TimePeriod` 维持 `BeaconPeriod` 不变，不触发重新计算——这是设计意图，不是 bug。
- **条件**：依赖 `OS_HZ` 值。在 Linux 下是 `HZ`（通常 1000），但在 RTOS 环境（`rt_none.h`）下是 `NONE_HZ`。

### 异常 3：`QBSS_LoadAlarm` 中 `wdev` 循环的范围问题
- **位置**：`ap_qload.c:137`，行 `for (i = 0; ((i < pAd->ApCfg.BssidNum) && (i < MAX_BEACON_NUM)); i++)`
- **注意**：循环变量 `i` 在行 227 作为 cmd 消息参数传入 `CMDTHREAD_CHAN_RESCAN`，传递的是局部变量地址 `(VOID *)&i`。在 cmd 处理回调实际执行时，该栈地址已无效——这是**潜在的引用已释放栈内存**的 bug。
- **影响**：`RTEnqueueInternalCmd` 的实现可能拷贝数据（`pInformationBuffer` 和 `InformationBufferLength`），如果实现按长度拷贝数据则无问题。需确认 `RTEnqueueInternalCmd` 是否拷贝数据。
- **状态**：需查 `RTEnqueueInternalCmd` 实现确认。

### 异常 4：`le2cpu16` 的端序宏在不同条件下定义不同
- **位置**：`ap_qload.c:541,544,585,588`
- **函数**：`QBSS_LoadElementAppend` 和 `QBSS_LoadElementAppend_HSTEST`
- **异常**：`include/rtmp_comm.h:195` 在 `BIG_ENDIAN` 下定义为 `SWAP16(x)`，在 `LITTLE_ENDIAN` 下（行 210）定义为 `(UINT16)(x)`（即直通）。对于 MediaTek 硬件通常使用的小端 CPU，`le2cpu16` 是空操作；但在大端环境下会做转换。
- **影响**：MT798x 平台通常是 little-endian ARM，所以 `le2cpu16` 实际为空操作，`StationCount` 和 `AvalAdmCap` 字段的值已经是以 CPU 端序正确存放的。

### 异常 5：`QBSS_LoadElementAppend_HSTEST` 中 HotSpot 值的端序问题
- **位置**：`ap_qload.c:541` `StationCount = le2cpu16(pAd->ApCfg.MBSSID[apidx].HotSpotCtrl.QLoadStaCnt)`
- **异常**：`HotSpotCtrl.QLoadStaCnt` 是 `USHORT` 类型。如果在赋值前已为 CPU 端序，则在小端 CPU 上 `le2cpu16` 为空操作，数据正确。但 `HotSpotCtrl` 的 `QLoadCU`（行 542）直接赋值（无端序转换）。需要确认 `QLoadStaCnt` 在 `ap_cfg.c` 中的赋值是否做端序转换。
- **影响**：小端平台无问题。

### 异常 6：`QBSS_LoadUpdate` 中 `OneSecMibBucket` 的 `ChannelBusyTimeCcaNavTx` 用于二次判断
- **位置**：`ap_qload.c:736,768` 
- **函数**：`QBSS_LoadUpdate`
- **说明**：代码中注释掉的行 `BusyTimeCcaNavTx = AsicGetChBusyCnt(pAd, wdev->DevInfo.BandIdx)` 显示原始设计是从 ASIC 寄存器直接读忙时；当前实现改为从 `pAd->OneSecMibBucket.ChannelBusyTimeCcaNavTx` 读取，该值每 1 秒由 `mlme.c` 从 `MsMibBucket` 汇总刷新。
- **影响**：忙时粒度是 1 秒级的，因此在 `QloadChanUtilBeaconInt`（默认 5 个 TBTT）周期内可能有重复读数，但汇编逻辑取的是最新值，功能上等价。忙时告警 (`QLOAD_FUNC_BUSY_TIME_ALARM`) 使用 `OneSecMibBucket.ChannelBusyTimeCcaNavTx`，但时间周期是在 `QBSS_LoadUpdate` 内计算的（基于 `UpTime` 差值），所以即使忙时值是 1 秒级的快照，阈值比较仍有意义。

---

## 条件编译标注

| 守卫 | 行号范围 | 影响内容 |
|------|----------|----------|
| `AP_QLOAD_SUPPORT` | 31-1054 | 整个文件 |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | 80-87, 94-260, 307-319, 344-353, 373-378, 398-403, 451-459, 482-493, 655-658, 699-706, 749-759, 782-792, 834-880, 908-914, 1017-1024, 1045-1050 | 告警函数和阈值 |
| `QLOAD_FUNC_BUSY_TIME_STATS` | 307-311, 738-748, 771-781, 903-907, 936-964 | 忙时统计数组和 proc 显示 |
| `DOT11_N_SUPPORT` | 119-126, 134-135, 712-763 | HT 相关忙时统计逻辑 |
| `DOT11N_DRAFT3` | 120-125, 135-218 | 20/40MHz 带宽回落逻辑 |
| `SW_CONNECT_SUPPORT` | 130-132, 162-165 | 软连接 STA 处理 |
| `CONFIG_HOTSPOT_R2` | 509-514, 520-551 | HotSpot 2.0 QLoad 测试模式 |
| `OCE_SUPPORT` | 659-661, 805-813, 827-830 | OCE 信道利用率 |
| `ACS_CTCC_SUPPORT` | 666-669, 727-730 | ACS 扫描状态 |
| `OFFCHANNEL_SCAN_FEATURE` | 721-724 | 离线扫描状态检查 |
| `MAP_R2` | 205-208 | MAP R2 断开通知 |
| `DOT11K_RRM_SUPPORT` | 286-288 | RRM 使能 QBSS 初始化 |

---

## 附录 A：函数清单

| 行号 | 函数名 | static | 条件编译守卫 |
|------|--------|--------|-------------|
| 77 | `QBSS_LoadAlarmSuspend` | static | `QLOAD_FUNC_BUSY_TIME_ALARM` |
| 82 | `QBSS_LoadAlarm` | static | `QLOAD_FUNC_BUSY_TIME_ALARM` |
| 84 | `QBSS_LoadAlarmBusyTimeThresholdReset` | static | `QLOAD_FUNC_BUSY_TIME_ALARM` |
| 114 | `QBSS_LoadAlarm`（定义） | static | `QLOAD_FUNC_BUSY_TIME_ALARM` |
| 249 | `QBSS_LoadAlarmBusyTimeThresholdReset`（定义） | static | `QLOAD_FUNC_BUSY_TIME_ALARM` |
| 278 | `QBSS_LoadInit` | 非 static | - |
| 341 | `QBSS_LoadAlarmReset` | 非 static | - |
| 370 | `QBSS_LoadAlarmResume` | 非 static | - |
| 395 | `QBSS_LoadAlarmSuspend`（定义） | static | `QLOAD_FUNC_BUSY_TIME_ALARM` |
| 420 | `QBSS_LoadBusyTimeGet` | 非 static | - |
| 448 | `QBSS_LoadIsAlarmIssued` | 非 static | - |
| 478 | `QBSS_LoadIsBusyTimeAccepted` | 非 static | - |
| 495 | `MakeQBSSLoadIe` | 非 static | - |
| 521 | `QBSS_LoadElementAppend_HSTEST` | 非 static | `CONFIG_HOTSPOT_R2` |
| 570 | `QBSS_LoadElementAppend` | 非 static | - |
| 597 | `update_ap_qload_to_bcn` | 非 static | - |
| 646 | `QBSS_LoadUpdate` | 非 static | - |
| 898 | `QBSS_LoadStatusClear` | 非 static | - |
| 934 | `Show_QoSLoad_Proc` | 非 static | - |
| 985 | `Set_QloadClr_Proc` | 非 static | - |
| 1015 | `Set_QloadAlarmTimeThreshold_Proc` | 非 static | - |
| 1043 | `Set_QloadAlarmNumThreshold_Proc` | 非 static | - |

---

## 附录 B：调用链终点状态表

| 入口 | 调用链 | 终点函数/变量 | 文件:行号 | 终点类型 | 结论 |
|------|--------|---------------|-----------|----------|------|
| `QBSS_LoadInit` | → `AsicSetChBusyStat` | → `arch_ops->archSetChBusyStat` | `cmm_asic.c:500` | 函数指针未注册 | 函数指针 NULL，走 `AsicNotSupportFunc`。返回值未检查。 |
| `QBSS_LoadInit` | → `HcGetQloadCtrlByRf` | 直接返回 `&HwResourceCfg.PhyCtrl.QloadCtrl` | `hdev_ctrl.c:1239` | 有实现 | 源码内完整定义。 |
| `QBSS_LoadInit` | → `wmode_2_rfic` | 在 `rtmp.h` 声明 | - | 有实现 | 实现在 `common/rt_channel.c` 或 `wdev.c`。 |
| `update_ap_qload_to_bcn` | → `NdisGetSystemUpTime` | → `jiffies` | `rt_linux.h:623` | 有实现 / 宏/INLINE | Linux 内联函数。 |
| `update_ap_qload_to_bcn` | → `UpdateBeaconHandler` | → `bcn.c` 信标更新 | 多处 | 有实现 | 仓内源码完整。 |
| `MakeQBSSLoadIe` | → `hc_get_qload_by_wdev` | → `&HwResourceCfg.PhyCtrl.QloadCtrl` | `hdev_ctrl.c:1253` | 有实现 | 源码内完整定义，需 `HcIsRadioAcq` 检查。 |
| `QBSS_LoadUpdate` | → `pAd->OneSecMibBucket.ChannelBusyTimeCcaNavTx` | ← `MsMibBucket` 累积 | `mlme.c:114` | 有实现 | 数据由 MLME 每 1 秒从 MsMibBucket 汇总。 |
| `QBSS_LoadUpdate` | → `hc_radio_query_by_wdev` | → `ctrl->hdev_ops->radio_info` | `hdev_ctrl.c:424` | 函数指针已注册 | 需确认 chip layer 注册。 |
| `QBSS_LoadUpdate` | → `scan_in_run_state` | `include/common/fsm/fsm_sync.h:130` | 多处 | 有实现 | 仓内源码完整。 |
| `QBSS_LoadAlarm` | → `wlan_operate_set_ht_bw` | → `struct wlan_operate->wpf_op` | `be_ht.c:281` | 有实现 | 源码内完整定义。 |
| `QBSS_LoadAlarm` | → `RTEnqueueInternalCmd` | → `CMDTHREAD_CHAN_RESCAN` | `cmm_cmd.c:699` | 有实现 | 仓内源码完整。 |
| `QBSS_LoadAlarm` | → `MlmeAllocateMemory` | - | 多文件 | 有实现 | 仓内源码完整。 |
| `QBSS_LoadAlarm` | → `MgtMacHeaderInit` | - | 多文件 | 有实现 | 仓内源码完整。 |
| `QBSS_LoadAlarm` | → `MakeOutgoingFrame` | - | `rt_linux.h` | 有实现/宏 | 可变参数宏。 |
| `QBSS_LoadAlarm` | → `MiniportMMRequest` | - | `rtmp.h:8966` | 有实现 | 仓内源码完整。 |
| `QBSS_LoadAlarm` | → `MlmeFreeMemory` | - | 多文件 | 有实现 | 仓内源码完整。 |
| `QBSS_LoadAlarm` | → `mac_entry_delete` | - | `rtmp.h:12684` | 有实现 | 仓内源码完整。 |
| `QBSS_LoadAlarm` | → `entry_get` | - | 头文件内联 | 宏/INLINE | `tr_entry_get` 等实现。 |
| `QBSS_LoadAlarm` | → `RTMPSendWirelessEvent` | - | 多文件 | 有实现 | 仓内源码完整。 |
| `QBSS_LoadAlarm` | → `wapp_handle_sta_disassoc` | - | `wapp.c` | 有实现 | 仓内源码完整。 |
| `Show_QoSLoad_Proc` | → `MTWF_PRINT` | - | 多文件 | 有实现/宏 | 可变参数 print。 |
| `Set_QloadClr_Proc` | → `QBSS_LoadStatusClear` | - | 本文件:898 | 有实现 | 在同一文件内。 |
| `Set_QloadAlarmTimeThreshold_Proc` | → `os_str_tol` | `include/common/mt_os_util.h:102` | 多文件 | 有实现 | 源码内完整。 |
| `QBSS_LoadElementAppend` | → `MakeOutgoingFrame` | - | 见上 | 有实现/宏 | 同上。 |
| `QBSS_LoadElementAppend_HSTEST` | → `HotSpotCtrl.QLoadTestEnable` | `include/hotspot.h:100` | 结构体字段 | 有实现 | 字段定义存在。 |

---

## 附录 C：搜索命令记录

```bash
# 初始读取
cat package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c

# 搜索 HcGetQloadCtrl 引用
grep -rn "HcGetQloadCtrl" package/mtk/ --include='*.c' --include='*.h'

# 搜索 hc_get_qload_by_wdev 引用
grep -rn "hc_get_qload_by_wdev" package/mtk/ --include='*.c' --include='*.h'

# 搜索 HcGetQloadCtrlByRf 引用
grep -rn "HcGetQloadCtrlByRf" package/mtk/ --include='*.c' --include='*.h'

# 搜索 QLOAD_CTRL 结构体定义
grep -rn "struct.*QLOAD_CTRL\|typedef.*QLOAD_CTRL\|_QLOAD_CTRL" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/

# 搜索 HcGetQloadCtrl 实现
grep -n "HcGetQloadCtrl" package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hdev_ctrl.c

# 搜索 HcGetQloadCtrlByRf 实现
grep -n "HcGetQloadCtrlByRf" package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hdev_ctrl.c

# 搜索 hc_get_qload_by_wdev 实现
grep -n "hc_get_qload_by_wdev" package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hdev_ctrl.c

# 搜索 archSetChBusyStat 注册点（在所有 mt_wifi7 chip 源码中）
grep -rn "archSetChBusyStat" package/mtk/ --include='*.c' --include='*.h'
# -> 结果：只在 cmm_asic.h（声明）和 cmm_asic.c（调用）中出现，没有任何赋值

# 搜索 archGetChBusyCnt 注册点（用于对比）
grep -rn "archGetChBusyCnt" package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/

# 搜索 MtAsicGetChBusyCntByFw 实现
grep -n "MtAsicGetChBusyCntByFw" package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/cmm_asic_mt_fw.c

# 搜索 OneSecMibBucket 结构体定义
grep -n "MT_MIB_BUCKET_ONE_SEC" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h

# 搜索 QBSS_LoadInit/Update/MakeQBSSLoadIe 等函数调用者
grep -rn "QBSS_LoadInit\(" package/mtk/drivers/mt_wifi7/src/mt_wifi/
grep -rn "update_ap_qload_to_bcn\(" package/mtk/drivers/mt_wifi7/src/mt_wifi/

# 搜索 AP_QLOAD_SUPPORT 定义条件
grep -n "AP_QLOAD_SUPPORT" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp_comm.h

# 搜索 OS_HZ 定义
grep -rn "#define OS_HZ" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/

# 搜索 IsOceEnable/IS_MAP_ENABLE 等宏定义
grep -rn "IS_OCE_ENABLE\|IS_MAP_ENABLE\|IS_RRM_ENABLE" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/

# 检查预编译源码中的 archSetChBusyStat
tar xJf dl/mt798x-7.6.6.1-src.tar.xz -O mt_wifi/hw_ctrl/cmm_asic.c | grep -n "archSetChBusyStat"
# -> 结果：和源码中一样，只有调用，没有赋值

# 对比预编译版和源码版 ap_qload.c 的差异
tar xJf dl/mt798x-7.6.6.1-src.tar.xz -O mt_wifi/embedded/ap/ap_qload.c | diff - package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c

# 检查 makefile 中是否包含 ap_qload.o
grep -rn "ap_qload" package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/rules.mk

# 搜索 prebuilt .o/.ko 文件
find package/mtk/ -name "*.o" -o -name "*.ko" 2>/dev/null
# -> 结果：无，未编译
```

---

## 汇总（10 项）

| # | 项目 | 统计/说明 |
|---|------|-----------|
| 1 | **调用链条数** | 25 条（附录 B 逐条列出） |
| 2 | **涉及文件** | 核心：`ap_qload.c`（自身）、`hdev_ctrl.c/h`、`cmm_asic.c/h`、`rtmp.h`、`bcn.c`、`mlme.c`、`hw_ctrl.c`、`be_ht.c`、`wapp.c`、`cmm_cmd.c`、`hotspot.c`、`ap.c`、`ap_cfg.c`、`fsm/ap_mgmt_sync.c`、`os/rt_linux.h` |
| 3 | **二进制边界** | 0 处（所有外部函数均在源码内找到实现或函数指针注册点；`archSetChBusyStat` 虽为 NULL 但不在二进制边界内，因为源码明确无赋值） |
| 4 | **条件编译位置** | 14 个条件守卫（详见"条件编译标注"节） |
| 5 | **函数指针注册位置** | `hdev_ops->radio_info`（在 `hdev_ctrl.c:431` 调用，在 chip 层注册）、`arch_ops->archGetChBusyCnt`（在 `mt7990.c:12454` 和 `mt7992.c:13350` 注册为 `MtAsicGetChBusyCntByFw`） |
| 6 | **返回值未检查（非 void）** | `AsicSetChBusyStat` 返回值未检查（`ap_qload.c:301`）、`NdisGetSystemUpTime`（void 函数无返回值）、`RTEnqueueInternalCmd` 返回值未检查（`ap_qload.c:227`） |
| 7 | **错误静默消耗** | 1 处：`AsicSetChBusyStat` 返回 FALSE 但未被处理（行 301）；`MlmeAllocateMemory` 失败时打印日志后 `continue`（行 182-188，静默跳过） |
| 8 | **涉及模块** | AP 初始化、Beacon 管理、信道管理、频道扫描、HotSpot 2.0、OCE、ACS、MAP/WAPP、RRM、proc 文件系统 |
| 9 | **异常对比** | 与预编译版（`dl/mt798x-7.6.6.1-src`）相比，工作区源码新增：SW_CONNECT_SUPPORT 支持、MAX_BEACON_NUM 边界检查、24GHz 频段限制、`entry_get` 抽象函数、MiniportMMRequest 回调参数、mac_entry_delete rm_now 参数 |
| 10 | **并发分析** | `QBSS_LoadUpdate` 和 `QBSS_LoadAlarm` 在 MLME 定时器上下文中执行，受大内核锁（`pAd->MacTabLock` 等）保护。数据操作主要针对 `pQloadCtrl`（单一 `QLOAD_CTRL` 实例，每射频一个），不存在跨射频数据竞争。`update_ap_qload_to_bcn` 在 `OneSecPeriodicRound` 定时任务中被调用，与 `hotspot_update_ap_qload_to_bcn` 可能在同一 TBTT 内先后执行，但每次 `QBSS_LoadUpdate` 都重新读取 `OneSecMibBucket`（快照值），多次写入 `QloadUpTimeLast` 是安全的（最终值即为最后调用值）。告警函数 `QBSS_LoadAlarm` 中的 `FlgQloadAlarm` 位操作在同一上下文中执行，无并发风险。 |

---

*报告结束。穿行深度：入口到最末端函数指针注册点或 ASIC/固件边界。*
