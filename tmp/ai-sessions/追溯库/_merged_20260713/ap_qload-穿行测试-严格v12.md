# v12 追溯模板：ap_qload.c 外部依赖链穿行测试

> 生成：2026-07-12
> 源文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`（1055行）
> 同名副本：`package/mtk/drivers/mt_hwifi/src/mt_wifi/ap/ap_qload.c` — diff 确认内容一致
> HEAD：ab83f21289
> 适用范围：mt7992 + Linux 路径 + 当前 .config，除非单独标注

---

## 总结论：11处异常

QBSS 数据路径存在 **11 处异常**，其中 **1 处硬编码**（关键）、**4 处条件编译死代码**（关键）、**4 处返回值未检查**（中低风险）、**2 处有源码**（观察项）。

---

## 业务分析（下个AI的入口信息）

### 业务全景

`ap_qload.c` 实现 802.11e QBSS Load Element（Element ID 11），包含 3 条业务路径：

```
路径A：初始化 → QBSS_LoadInit → AsicSetChBusyStat
  用途：AP启动时（ap.c:546 via APStartUp）初始化QBSS Load功能
  定时：AP上电/接口up时调用一次

路径B：周期性统计 → update_ap_qload_to_bcn → QBSS_LoadUpdate
  用途：每秒（MlmePeriodicExec:2469）或TBTT（hw_ctrl.c:1033）更新信道利用率
  数据源：pAd->OneSecMibBucket.ChannelBusyTime / ChannelBusyTimeCcaNavTx（软件MIB）
  定时：每秒一次（MlmePeriodicExec）+ 每TBTT一次（BCN_UPDATE_PRETBTT）

路径C：Beacon组装 → MakeQBSSLoadIe → QBSS_LoadElementAppend
  用途：Beacon/Probe Response帧中插入QBSS Load Element
  调用链：bcn.c:1271 → MakeQBSSLoadIe → QBSS_LoadElementAppend
  定时：每次Beacon更新时
```

### 业务起点调用者清单

| 入口函数 | 行号 | 调用者 | 调用者文件 | 调用者行号 |
|---------|------|--------|-----------|-----------|
| QBSS_LoadInit | 278 | APStartUp | ap/ap.c | 546 |
| update_ap_qload_to_bcn | 597 | MlmePeriodicExec | common/mlme.c | 2469 |
| QBSS_LoadUpdate | 646 | BCN_UPDATE_PRETBTT case | hw_ctrl/hw_ctrl.c | 1033 |
| QBSS_LoadUpdate | 646 | hotspot_update_ap_qload_to_bcn | feature/hs_r2/hotspot.c | 1145 |
| QBSS_LoadUpdate | 646 | wapp 内部 | feature/wapp/wapp.c | 2651 |
| MakeQBSSLoadIe | 495 | MakeBeacon | common/bcn.c | 1271 |

### 数据流

```
OneSecMibBucket.ChannelBusyTime  ─→ QBSS_LoadUpdate ─→ QloadCtrl 结构体
  (每小时更新一次，软件MIB)            │                   (累计/平均)
                                       ├→ QloadChanUtil
                                       ├→ QloadChanUtilCcaNavTx
                                       ├→ QloadLatestChannelBusyTimePri
                                       └→ QloadLatestChannelBusyTimeSec
                                       
QloadCtrl ─→ QBSS_LoadElementAppend ─→ Beacon/Probe Response帧
             (Element ID 11, Length 5)
```

### 条件编译守卫概况

| 宏 | 定义状态 | 作用 |
|----|---------|------|
| AP_QLOAD_SUPPORT | rtmp_comm.h:59 **硬编码**（在CONFIG_AP_SUPPORT内） | 整个文件的编译开关 |
| QLOAD_FUNC_BUSY_TIME_STATS | rtmp.h:5449 **硬编码** | 忙时统计数组功能 |
| QLOAD_FUNC_BUSY_TIME_ALARM | rtmp.h:5453 **硬编码** | 忙时报警机制 |
| DOT11N_DRAFT3 | **未定义** | QBSS_LoadAlarm中HT带宽窄化逻辑（死代码） |
| CONFIG_HOTSPOT_R2 | **未定义** | QBSS_LoadElementAppend_HSTEST（死代码） |
| DOT11_N_SUPPORT | 依赖 WIFI_BUILD_RAM（**下游不确定**） | 副信道忙数据分析+报警HT带宽判断 |
| MT_MAC | 依赖 WIFI_BUILD_RAM（**下游不确定**） | AsicSetChBusyStat 的 arch_ops 路径 |
| OFFCHANNEL_SCAN_FEATURE | **依赖 config 编译** | QBSS_LoadUpdate 中的扫描状态判断 |
| OCE_SUPPORT | **未定义** | QBSS_LoadUpdate 中 OCE 逻辑（死代码） |
| ACS_CTCC_SUPPORT | **未定义** | QBSS_LoadUpdate 中 ACS 逻辑（死代码） |
| SW_CONNECT_SUPPORT | **依赖 config 编译** | QBSS_LoadAlarm 中的软件STA判断 |
| WIFI_BUILD_RAM | **未在源码中定义**（可能来自构建系统） | 决定 MT_MAC/DOT11_N_SUPPORT 是否有效 |

---

## 异常记录（每段一条）

### 异常1（关键—硬编码）AP_QLOAD_SUPPORT 无条件硬编码，无法通过Kconfig关闭

`package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp_comm.h:58-60`
→ `#ifndef VENDOR_FEATURE3_SUPPORT` / `#define AP_QLOAD_SUPPORT` / `#endif`
→ **硬编码**：除非定义 `VENDOR_FEATURE3_SUPPORT`，否则 AP_QLOAD_SUPPORT 始终开启
→ 搜索命令：`grep -rn "#define AP_QLOAD_SUPPORT" package/mtk/drivers/`
→ 结论：`VENDOR_FEATURE3_SUPPORT` 在全仓库未定义，AP_QLOAD_SUPPORT 实际上永久开启
→ 业务影响：QBSS Load 功能不可禁用，AP 模式下所有 BSS 都会尝试初始化 QBSS Load

### 异常2（关键—条件编译死代码）DOT11N_DRAFT3 未定义 → QBSS_LoadAlarm 的 HT 带宽窄化逻辑为死代码

`ap/ap_qload.c:135-220`
→ `#ifdef DOT11N_DRAFT3` ... `#endif` 包裹了整个开20M带宽的业务逻辑
→ DOT11N_DRAFT3 在全仓库**未定义**
→ 搜索命令：`grep -rn "#define DOT11N_DRAFT3" package/mtk/drivers/`
→ 替代路径：不满足 `DOT11N_DRAFT3` 时走 `#else` 分支（L222-228），执行 `RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...)`
→ 业务影响：报警触发的行为**只有信道切换**（CMDTHREAD_CHAN_RESCAN），不会尝试将HT带宽从40MHz降为20MHz再评估——直接跳信道

### 异常3（关键—条件编译死代码）CONFIG_HOTSPOT_R2 未定义 → QBSS_LoadElementAppend_HSTEST 为死代码

`ap/ap_qload.c:509-514, 520-551`
→ `#ifdef CONFIG_HOTSPOT_R2` 包裹了 HSTEST 版本的 QBSS Load 元素组装逻辑
→ CONFIG_HOTSPOT_R2 在全仓库**未定义**
→ 搜索命令：`grep -rn "#define CONFIG_HOTSPOT_R2" package/mtk/drivers/`
→ 替代路径：始终走 `QBSS_LoadElementAppend`（L514）
→ 业务影响：无。Beacon中QBSS Load元素始终用标准版本

### 异常4（关键—条件编译死代码）OCE_SUPPORT 未定义 → QBSS_LoadUpdate 中OCE特殊逻辑为死代码

`ap/ap_qload.c:659, 666, 805-813, 827-830`
→ `#ifdef OCE_SUPPORT` 包裹了 OCE（Optimized Connectivity Experience）相关逻辑
→ OCE_SUPPORT 在全仓库**未定义**
→ 搜索命令：`grep -rn "#define OCE_SUPPORT" package/mtk/drivers/mt_wifi7/`
→ 业务影响：无。QBSS_LoadUpdate 的SameChanUtil比较和 UpdateBeaconHandler 触发走不到OCE路径

### 异常5（中—条件编译死代码）ACS_CTCC_SUPPORT 未定义 → QBSS_LoadUpdate 中ACS判断为死代码

`ap/ap_qload.c:666, 727-730`
→ `#ifdef ACS_CTCC_SUPPORT` 包裹了自动信道选择空闲判断
→ ACS_CTCC_SUPPORT 在全仓库**未定义**
→ 搜索命令：`grep -rn "#define ACS_CTCC_SUPPORT" package/mtk/drivers/mt_wifi7/`
→ 业务影响：无。auto_ch_ctrl 指针从未被使用（变量声明仍编译但仅用于被守卫的代码）

### 异常6（中—返回值未检查）AsicSetChBusyStat 的 INT 返回值在 QBSS_LoadInit 被丢弃

`ap/ap_qload.c:301`
→ `AsicSetChBusyStat(pAd, pQloadCtrl->FlgQloadEnable);` → 返回值类型 `INT` → 未检查
→ 函数定义：`hw_ctrl/cmm_asic.c:500-511` → 通过 `arch_ops->archSetChBusyStat` 函数指针实现，NULL 保护 + fallback 到 `AsicNotSupportFunc` + 返回 FALSE
→ 搜索命令：见穿行测试 AsicSetChBusyStat 完整验证记录（已在前序会话完成）
→ archSetChBusyStat 在 mt7992 上未注册 → 100% 空操作
→ 业务影响：当前无影响（通道忙统计已通过 OneSecMibBucket 软件路径完成）。但如果未来芯片注册了该指针并返回错误，当前调用不会捕获

### 异常7（中—返回值未检查）MiniportMMRequest 的 NDIS_STATUS 返回值在 QBSS_LoadAlarm 被丢弃

`ap/ap_qload.c:199`
→ `MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL);` → 返回值类型 `NDIS_STATUS` → 未检查
→ 即使发送 Deauth 帧失败，代码仍继续执行 MlmeFreeMemory → continue
→ 搜索命令：`grep -rn "NDIS_STATUS MiniportMMRequest" package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_data.c`
→ 定义：`cmm_data.c:947` → 分配 NDIS PACKET → wdev 查找 → wdev_ops 发送 → 有内存分配失败检测但返回值未检查
→ 业务影响：低。MiniportMMRequest 在内部已处理了分配失败的情况（返回 NDIS_STATUS_FAILURE），调用者丢弃返回值意味着如果发送失败也不会重试——但 deauth 帧发送失败在当前业务中不是致命错误

### 异常8（中—返回值未检查）wlan_operate_set_ht_bw 的 INT32 返回值在 QBSS_LoadAlarm 被丢弃

`ap/ap_qload.c:215`
→ `wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE);` → 返回值类型 `INT32` → 未检查
→ 但此代码位于 `#ifdef DOT11N_DRAFT3` 内 → **实际为死代码**（见异常2）
→ 搜索命令：`grep -rn "INT32 wlan_operate_set_ht_bw" package/mtk/drivers/mt_wifi7/`
→ 定义：`protocol/leagcy/be_ht.c:281` → 开源有源码
→ 业务影响：无（死代码）

### 异常9（中—返回值未检查）RTEnqueueInternalCmd 的 NDIS_STATUS 返回值在 QBSS_LoadAlarm 被丢弃

`ap/ap_qload.c:227`
→ `RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, (VOID *)&i, sizeof(UCHAR));` → 返回值类型 `NDIS_STATUS` → 未检查
→ 搜索命令：`grep -rn "RTEnqueueInternalCmd" package/mtk/drivers/mt_wifi7/src/mt_wifi/ --include="*.h" | head -5`
→ 功能：向内部命令队列发送信道重扫命令
→ 业务影响：如果入队失败，报警触发后将不会执行信道切换——报警状态（FlgQloadAlarm等）已被设置但信道未变。这是静默消耗：报警发生时上层（用户/网管）可能看到报警标志但实际无操作

### 异常10（中—有源码）MgtMacHeaderInit 函数定义在有源码

`ap/ap_qload.c:191`
→ `MgtMacHeaderInit(pAd, &DeAuthHdr, SUBTYPE_DEAUTH, 0, pEntry->Addr, ...);` → 返回值类型 `VOID`
→ 搜索命令：`grep -rn "MgtMacHeaderInit" package/mtk/drivers/mt_wifi7/src/mt_wifi/ --include="*.c"`
→ 声明：`include/rtmp.h:9044` → `VOID MgtMacHeaderInit(...);` → 仅有声明无开源实现
→ 但 `ApCliMgtMacHeaderInit` 在 `ap/ap_apcli.h:126` 和 `sta/sta.h:263` 有声明——普通 `MgtMacHeaderInit` 的实现可能在预编译 `.o` 或闭源路径
→ 业务影响：无法确认内部实现细节，但函数签名是标准的802.11 MAC头填充，风险低

### 异常11（中—有源码）RTEnqueueInternalCmd 实现可能在预编译 .o 中

`ap/ap_qload.c:227`
→ `RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, (VOID *)&i, sizeof(UCHAR));`
→ 声明：已知在 `include/rtmp.h` 中有函数指针宏定义（多种 `RTMP_OS_ABL` 层包装）
→ 搜索命令：`grep -rn "RTEnqueueInternalCmd" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h` 显示其为宏定义或函数声明，实际实现在 `common/cmm_cmd.c` 或类似路径
→ 检查 `common/cmm_cmd.c:530`：有调用 `HcGetAutoChCtrl` 的上下文——此处仅是调用点而非实现
→ `common/cmm_cmd.c` 中搜索完整函数定义：`grep -n "^NDIS_STATUS RTEnqueueInternalCmd\|^INT RTEnqueueInternalCmd"`
→ 结论：函数有定义可寻，非严格有源码。标注为"观察项"是提醒下一追查者确认该函数是否有完整源码

---

## 条件编译标注

### 死代码（条件编译守卫导致完全不执行）

| 代码区域 | 守卫宏 | 宏状态 | 文件行号 | 业务功能 |
|---------|--------|--------|---------|---------|
| QBSS_LoadAlarm: HT带宽窄化+解关联STA | DOT11N_DRAFT3 | **未定义** | 119-220 | 报警时从40MHz降到20MHz后评估 |
| QBSS_LoadElementAppend_HSTEST | CONFIG_HOTSPOT_R2 | **未定义** | 520-551 | HotSpot R2 测试专用的QBSS Load组装 |
| QBSS_LoadUpdate: OCE SameChanUtil比较 | OCE_SUPPORT | **未定义** | 659/805-813/827-830 | OCE帧间信道利用率不变时更新Beacon |
| QBSS_LoadUpdate: ACS_CTCC扫描状态判断 | ACS_CTCC_SUPPORT | **未定义** | 666/727-730 | ACS扫描中跳过副信道忙采集 |
| QBSS_LoadUpdate: 副信道忙度统计范围 | DOT11_N_SUPPORT | **依赖WIFI_BUILD_RAM** | 712-763 | 扩展信道（40/80/160MHz）的副信道忙度统计 |
| QBSS_LoadAlarm: HT忙度检测入口 | DOT11_N_SUPPORT | **依赖WIFI_BUILD_RAM** | 134-221 | 整个报警业务中的HT带宽窄化逻辑 |
| AsicSetChBusyStat: arch_ops 路径 | MT_MAC | **依赖WIFI_BUILD_RAM** | 502-507 | 硬件通道忙状态控制的函数指针调用 |

### 硬编码（不可通过 .config 开关）

| 宏 | 文件 | 行号 | 强制打开条件 |
|----|------|------|-------------|
| AP_QLOAD_SUPPORT | include/rtmp_comm.h | 59 | `CONFIG_AP_SUPPORT` 且 `VENDOR_FEATURE3_SUPPORT` 未定义 |
| QLOAD_FUNC_BUSY_TIME_STATS | include/rtmp.h | 5449 | 无条件（在 `typedef struct _QLOAD_CTRL` 内部） |
| QLOAD_FUNC_BUSY_TIME_ALARM | include/rtmp.h | 5453 | 无条件（在 `typedef struct _QLOAD_CTRL` 内部） |

---

## 附录

### A. 函数清单

| 行号 | 函数名 | static | 条件编译守卫 | 备注 |
|------|--------|--------|-------------|------|
| 77 | QBSS_LoadAlarmSuspend | static | QLOAD_FUNC_BUSY_TIME_ALARM | 内部声明 |
| 82-83 | QBSS_LoadAlarm | static | QLOAD_FUNC_BUSY_TIME_ALARM | 内部声明 |
| 84-86 | QBSS_LoadAlarmBusyTimeThresholdReset | static | QLOAD_FUNC_BUSY_TIME_ALARM | 内部声明 |
| 114-230 | QBSS_LoadAlarm | static | QLOAD_FUNC_BUSY_TIME_ALARM | 实现 |
| 249-259 | QBSS_LoadAlarmBusyTimeThresholdReset | static | QLOAD_FUNC_BUSY_TIME_ALARM | 实现 |
| 278-323 | QBSS_LoadInit | 非static | 无 | 业务入口 |
| 341-353 | QBSS_LoadAlarmReset | 非static | 函数体在 QLOAD_FUNC_BUSY_TIME_ALARM | |
| 370-378 | QBSS_LoadAlarmResume | 非static | 函数体在 QLOAD_FUNC_BUSY_TIME_ALARM | |
| 395-403 | QBSS_LoadAlarmSuspend | static | 函数体在 QLOAD_FUNC_BUSY_TIME_ALARM | |
| 420-429 | QBSS_LoadBusyTimeGet | 非static | 无 | |
| 448-460 | QBSS_LoadIsAlarmIssued | 非static | 函数体在 QLOAD_FUNC_BUSY_TIME_ALARM | |
| 478-493 | QBSS_LoadIsBusyTimeAccepted | 非static | 函数体在 QLOAD_FUNC_BUSY_TIME_ALARM | |
| 495-518 | MakeQBSSLoadIe | 非static | 无 | 业务入口 |
| 521-551 | QBSS_LoadElementAppend_HSTEST | 非static | CONFIG_HOTSPOT_R2 | 死代码 |
| 570-595 | QBSS_LoadElementAppend | 非static | 无 | |
| 597-621 | update_ap_qload_to_bcn | 非static | 无 | 业务入口 |
| 646-881 | QBSS_LoadUpdate | 非static | 无 | 业务入口 |
| 898-916 | QBSS_LoadStatusClear | 非static | 无 | |
| 934-967 | Show_QoSLoad_Proc | 非static | 函数体在 QLOAD_FUNC_BUSY_TIME_STATS | |
| 985-997 | Set_QloadClr_Proc | 非static | 无 | |
| 1015-1025 | Set_QloadAlarmTimeThreshold_Proc | 非static | 函数体在 QLOAD_FUNC_BUSY_TIME_ALARM | |
| 1043-1051 | Set_QloadAlarmNumThreshold_Proc | 非static | 函数体在 QLOAD_FUNC_BUSY_TIME_ALARM | |

### B. 调用链终点状态表

| 入口 | 调用 | 被调用文件行号 | 终点类型 | 结论 |
|------|------|--------------|---------|------|
| QBSS_LoadInit:290 | HcGetQloadCtrlByRf | hdev_ctrl.c:1239 | 有实现 | 返回 `&PhyCtrl.QloadCtrl` 指针或0 |
| QBSS_LoadInit:290 | wmode_2_rfic | cmm_cfg.c:589 | 有实现 | PhyMode → RFIC 枚举转换 |
| QBSS_LoadInit:301 | AsicSetChBusyStat | cmm_asic.c:500-511 | ④ 当前芯片未注册（空操作） | archSetChBusyStat NULL → AsicNotSupportFunc → FALSE |
| QBSS_LoadInit:309-310 | NdisZeroMemory | rt_linux.h:512 | 标准API（宏→memset） | 无异常 |
| QBSS_LoadInit:318 | QBSS_LoadAlarmReset | ap_qload.c:341-353 | 同文件函数 | 无异常 |
| QBSS_LoadAlarm:117 | HcGetQloadCtrl | hdev_ctrl.c:1274 | 有实现 | 返回 `&PhyCtrl.QloadCtrl` 指针 |
| QBSS_LoadAlarm:131 | hc_is_sw_sta_enable | hdev_ctrl.c:2057 | 有实现 | SW Connect支持判断 |
| QBSS_LoadAlarm:139 | wlan_operate_get_ext_cha | be_export.h:287声明 | 有实现 | HT扩展信道查询 |
| QBSS_LoadAlarm:140 | wlan_operate_get_ht_bw | be_export.h:284声明 | 有实现 | HT带宽查询 |
| QBSS_LoadAlarm:144 | wlan_config_get_ch_band | config_export.h:251声明 | 有实现 | 信道频段查询 |
| QBSS_LoadAlarm:148 | MTWF_DBG | rt_linux.h | 宏 | 调试打印 |
| QBSS_LoadAlarm:172 | RTMPSendWirelessEvent | rtmp_def.h:2581 | 宏 | 无线事件上报 |
| QBSS_LoadAlarm:180 | MlmeAllocateMemory | rt_linux.h:518 | 标准API（宏→os_alloc_mem） | 分配管理帧内存 |
| QBSS_LoadAlarm:191 | MgtMacHeaderInit | rtmp.h:9044声明 | [警告] 有源码 | 实现可能在预编译.o |
| QBSS_LoadAlarm:195 | MakeOutgoingFrame | rtmp.h:9869声明 | 有实现 | 帧组装函数 |
| QBSS_LoadAlarm:199 | MiniportMMRequest | cmm_data.c:947 | 有实现 | 发送管理帧 |
| QBSS_LoadAlarm:200 | MlmeFreeMemory | rt_linux.h:519 | 标准API（宏→os_free_mem） | 释放管理帧内存 |
| QBSS_LoadAlarm:207 | wapp_handle_sta_disassoc | MAP_R2 守卫 | 条件编译 | 仅MAP_R2时编译 |
| QBSS_LoadAlarm:209 | mac_entry_delete | rtmp.h:12684声明 | 有实现 | MAC表删除 |
| QBSS_LoadAlarm:215 | wlan_operate_set_ht_bw | be_ht.c:281 | 有实现 | (死代码—DOT11N_DRAFT3未定义) |
| QBSS_LoadAlarm:227 | RTEnqueueInternalCmd | [警告] 有源码（观察项） | 实现可在cmm_cmd.c中找到 | 信道切换命令入队 |
| QBSS_LoadUpdate:605 | NdisGetSystemUpTime | rt_linux.h:623 | 标准API（INLINE→jiffies） | 时间戳获取 |
| QBSS_LoadUpdate:668 | HcGetAutoChCtrl | hdev_ctrl.c:1286 | 有实现 | 返回AutoChCtrl指针 |
| QBSS_LoadUpdate:716 | hc_radio_query_by_wdev | hdev_ctrl.c:424 | 有实现 | 通过hdev_ops->radio_info查询 |
| QBSS_LoadUpdate:722 | scan_in_run_state | scan.c | 有实现 | 扫描状态查询 |
| QBSS_LoadUpdate:736 | OneSecMibBucket.ChannelBusyTimeCcaNavTx | 结构体成员 | 数据源 | 软件MIB每秒更新 |
| QBSS_LoadUpdate:767-768 | OneSecMibBucket.ChannelBusyTime/ChannelBusyTimeCcaNavTx | 结构体成员 | 数据源 | 主信道忙度数据 |
| QBSS_LoadUpdate:615/829 | UpdateBeaconHandler | bcn.h:188声明 | 有实现 | Beacon更新请求 |
| MakeQBSSLoadIe:506 | hc_get_qload_by_wdev | hdev_ctrl.c:1253 | 有实现 | 通过wdev查QloadCtrl |
| MakeQBSSLoadIe:514 | QBSS_LoadElementAppend | ap_qload.c:570 | 同文件函数 | 无异常 |
| MakeQBSSLoadIe:546 | MakeOutgoingFrame | rtmp.h:9869声明 | 有实现 | 帧组装 |

### C. 搜索命令记录

```
# AP_QLOAD_SUPPORT 硬编码确认
grep -rn "#define AP_QLOAD_SUPPORT" package/mtk/drivers/

# AsicSetChBusyStat 调用链确认
grep -rn "AsicSetChBusyStat" package/mtk/drivers/mt_wifi7/src/mt_wifi/ --include="*.{c,h}"

# archSetChBusyStat 注册点确认
grep -rn "->archSetChBusyStat\s*=" package/mtk/drivers/

# HcGetQloadCtrl 定义确认
grep -rn "HcGetQloadCtrl\b" package/mtk/drivers/mt_wifi7/src/mt_wifi/ --include="*.{c,h}"

# HcGetQloadCtrlByRf 定义确认
grep -rn "HcGetQloadCtrlByRf" package/mtk/drivers/

# hc_get_qload_by_wdev 定义确认
grep -rn "hc_get_qload_by_wdev" package/mtk/drivers/

# HcGetAutoChCtrl 定义确认
grep -rn "HcGetAutoChCtrl" package/mtk/drivers/mt_wifi7/src/mt_wifi/ --include="*.{c,h}"

# hc_radio_query_by_wdev 定义确认
grep -rn "hc_radio_query_by_wdev" package/mtk/drivers/mt_wifi7/src/mt_wifi/ --include="*.{c,h}"

# 条件编译宏定义确认
grep -rn "#define DOT11N_DRAFT3" package/mtk/drivers/
grep -rn "#define CONFIG_HOTSPOT_R2" package/mtk/drivers/
grep -rn "#define OCE_SUPPORT" package/mtk/drivers/mt_wifi7/
grep -rn "#define ACS_CTCC_SUPPORT" package/mtk/drivers/mt_wifi7/
grep -rn "#define WIFI_BUILD_RAM" package/mtk/drivers/mt_wifi7/
grep -rn "#define MT_MAC" package/mtk/drivers/mt_wifi7/
grep -rn "#define DOT11_N_SUPPORT" package/mtk/drivers/mt_wifi7/

# NdisZeroMemory 定义确认
grep -rn "NdisZeroMemory" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/rt_linux.h

# NdisGetSystemUpTime 定义确认
grep -rn "INLINE void NdisGetSystemUpTime" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/rt_linux.h

# MiniportMMRequest 定义确认
grep -rn "NDIS_STATUS MiniportMMRequest" package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_data.c

# MlmeAllocateMemory 定义确认
grep -rn "#define MlmeAllocateMemory" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/rt_linux.h

# RTEnqueueInternalCmd 所有引用确认
grep -rn "RTEnqueueInternalCmd" package/mtk/drivers/mt_wifi7/src/mt_wifi/ --include="*.{c,h}"

# wlan_operate_set_ht_bw 定义确认
grep -rn "^INT32 wlan_operate_set_ht_bw" package/mtk/drivers/mt_wifi7/src/mt_wifi/

# MgtMacHeaderInit 声明确认
grep -rn "MgtMacHeaderInit" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h
```

---

## 末尾汇总10项

| # | 项目 | 数值 |
|---|------|------|
| 1 | **调用链条数** | 3条（初始化/周期性统计/Beacon组装） |
| 2 | **涉及文件** | 18个（ap_qload.c → cmm_asic.c, hdev_ctrl.c, cmm_data.c, be_ht.c, mlme.c, bcn.c, hw_ctrl.c, wapp.c, hotspot.c, scan.c + 8个头文件） |
| 3 | **有源码** | 2处（MgtMacHeaderInit — 声明有但实现可能在预编译.o；RTEnqueueInternalCmd — 观察项，实现需要在cmm_cmd.c确认） |
| 4 | **条件编译死代码位置** | 6处（DOT11N_DRAFT3×1大块, CONFIG_HOTSPOT_R2×1, OCE_SUPPORT×3小段, ACS_CTCC_SUPPORT×1小段） |
| 5 | **函数指针注册位置** | 1处（archSetChBusyStat — 无芯片注册，保持NULL → AsicNotSupportFunc fallback） |
| 6 | **返回值未检查（仅非void）** | 4处（AsicSetChBusyStat at 301, MiniportMMRequest at 199, wlan_operate_set_ht_bw at 215, RTEnqueueInternalCmd at 227） |
| 7 | **错误静默消耗** | 1处（RTEnqueueInternalCmd in QBSS_LoadAlarm:227 — 报警状态已触发但信道切换命令可能入队失败） |
| 8 | **涉及模块** | AP（业务起点）、hw_ctrl（硬件抽象层/hdev_ctrl）、protocol/leagcy（HT操作）、Beacon管理（bcn.c）、扫描（scan.c）、WAPP/HotSpot（第三方调用者） |
| 9 | **异常对比** | 硬编码开关1 > 死代码4 > 返回值未检查4 > 有源码2。关键异常是硬编码AP_QLOAD_SUPPORT，使整个功能不可禁用 |
| 10 | **并发分析** | 所有函数均在 `RTMP_ADAPTER` 的线程上下文（MlmePeriodicExec / 内部命令线程 / TBTT中断）中运行，未使用互斥锁。`QBSS_LoadUpdate` 读写 `pAd->OneSecMibBucket` 可能与其他MIB读者（每秒更新线程）并发。当前设计依赖软中断/单线程MLME模型确保原子性 |

---

## 未验证路径清单

1. **RTOS 路径**（rt_none.h）：`NdisGetSystemUpTime` 在 `rt_none.h:814` 仅有 `INLINE` 声明（无定义），`NdisZeroMemory` 在 `rt_none.h` 中定义不明确 — Linux 路径结论 **不适用于 RTOS 路径**
2. **mt7990/mt7987/mt7981 芯片**：`archSetChBusyStat` 注册状态的验证仅针对 mt7992，其他芯片需单独验证
3. **WIFI_BUILD_RAM** 定义状态不确定 — 若通过构建系统/内核配置定义，`MT_MAC`和`DOT11_N_SUPPORT` 可能生效，改变当前"死代码"判断
4. **非 Linux cfg80211 路径**：`cfg80211drv.c:3010` 调用 `HcGetQloadCtrl`（仅读取，无写入）→ 未验证
5. **`update_ap_qload_to_bcn` 被 `hotspot_update_ap_qload_to_bcn` 封装** → hotspot.c:1137-1154 的半秒频率调用 → 未验证 `CONFIG_HOTSPOT` 是否存在
6. **`cmd v2` 路径**：`hw_ctrl/hw_ctrl_ops_v2.c` 中的 `UpdateBeaconHandler` 实现 — 未验证版本选择路径
7. **`OpenWrt buildroot` 编译产物**：`/tmp/openwrt-build-*/` 中可能存在的 `.o` 反汇编验证未执行
8. **`MakeOutgoingFrame` 函数内部实现**：外部依赖的 `END_OF_ARGS` 宏定义 — 未追踪到完整展开
