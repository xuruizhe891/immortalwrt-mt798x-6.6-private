# 穿行测试：ap_qload.c 完整追溯报告

> 生成：2026-07-12
> 源文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`（1055行）
> 目标：从所有业务入口函数出发，逐条追溯外部依赖链
> 方法：源码确认 → 搜索命令 → 注册点确认 → 结构体/分配确认 → 结论标注
> 适用范围：mt7992 + Linux 路径 + 当前 .config，除非单独标注

---

## 总结论

**异常数量：7处**（其中2处为系统性设计模式问题，5处为返回值未检查）

`ap_qload.c` 实现了 IEEE 802.11e QBSS Load 元素机制，包含初始化、通道利用率计算、报警阈值、Beacon IE 构建等功能。代码被 `AP_QLOAD_SUPPORT` 保护（硬编码定义在 `rtmp_comm.h:59`），而内部子功能 `QLOAD_FUNC_BUSY_TIME_STATS` 和 `QLOAD_FUNC_BUSY_TIME_ALARM` 也在 `rtmp.h:5449/5453` 中硬编码定义——**这三个开关均不受 Kconfig/`.config` 控制**。

核心外部依赖链 `AsicSetChBusyStat` → `arch_ops->archSetChBusyStat` 在所有芯片上均未注册（保持 NULL），但调用者未检查 INT 返回值，当前为空操作（通过 `AsicNotSupportFunc` 降级）。

---

## 业务分析（下个AI的入口信息）

### 文件定位

```
仓库根/home/rz/Openwrt Developer/0621V2-mt798x-6.6-mtwifi/
package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c  (1055行)
```

### 业务功能

该文件实现 **QBSS（QoS Basic Service Set）Load** 元素（IEEE 802.11e Annex D）：

1. **通道利用率计算**：每 TBTT（Beacon Interval）统计信道忙碌时间，计算 `ChanUtil = (ChannelBusyTime / (beacon_intervals * beacon_period * 1024)) * 255`
2. **Beacon IE 注入**：将 StationCount、ChanUtil、AvalAdmCap 写入 Beacon/Probe Response
3. **忙时报警**：当信道忙碌时间超过阈值持续 N 个周期，触发报警（降带宽 40→20MHz 或切换信道）
4. **Proc 接口**：`iwpriv ra0 qload show/clear/alarmtimethres/alarmnumthres`

### 调用链总览

```
┌─ AP启动路径 ─────────────────────────────────────────────────────────┐
│ ap.c:546 → QBSS_LoadInit() → HcGetQloadCtrlByRf() → get QLOAD_CTRL  │
│                               → AsicSetChBusyStat()  [空操作]        │
│                               → QBSS_LoadAlarmReset()               │
└──────────────────────────────────────────────────────────────────────┘

┌─ 周期1秒更新路径 ────────────────────────────────────────────────────┐
│ MlmePeriodicExec:2469 → update_ap_qload_to_bcn()                    │
│   → NdisGetSystemUpTime()                                           │
│   → QBSS_LoadUpdate()                                               │
│     → hc_radio_query_by_wdev() [返回值已检查]                         │
│     → 读 OneSecMibBucket.ChannelBusyTime (直读结构体)                │
│     → [条件] UpdateBeaconHandler()                                  │
│     → [条件] QBSS_LoadAlarm() (报警检测+处理)                        │
│                                                                     │
│ HwCtrlOneSecHook:1033 → QBSS_LoadUpdate()  (同上)                   │
│ WAPP:2651 → QBSS_LoadUpdate()  (同上)                               │
└──────────────────────────────────────────────────────────────────────┘

┌─ Beacon构建路径 ─────────────────────────────────────────────────────┐
│ bcn.c:1271 → MakeQBSSLoadIe()                                      │
│   → hc_get_qload_by_wdev()                                         │
│   → QBSS_LoadElementAppend() (或 _HSTEST 变体)                      │
│     → MakeOutgoingFrame() (变参组帧)                                │
└──────────────────────────────────────────────────────────────────────┘

┌─ 自动信道选择路径 ───────────────────────────────────────────────────┐
│ ap_autoChSel.c:733/775 → QBSS_LoadIsBusyTimeAccepted()             │
│   → 检查 QloadBusyTimeThreshold                                    │
└──────────────────────────────────────────────────────────────────────┘

┌─ 报警路径（静态函数） ───────────────────────────────────────────────┐
│ QBSS_LoadAlarm() [static, #ifdef QLOAD_FUNC_BUSY_TIME_ALARM]       │
│   → wlan_operate_get_ext_cha() / get_ht_bw() / get_ch_band()       │
│   → 对每个 STA: MlmeAllocateMemory() → MgtMacHeaderInit()          │
│     → MakeOutgoingFrame() → MiniportMMRequest() → MlmeFreeMemory() │
│     → mac_entry_delete()                                            │
│   → wlan_operate_set_ht_bw() (降20MHz) 或 RTEnqueueInternalCmd()   │
└──────────────────────────────────────────────────────────────────────┘

┌─ Proc/命令路径 ─────────────────────────────────────────────────────┐
│ Show_QoSLoad_Proc → MTWF_PRINT 统计输出                             │
│ Set_QloadClr_Proc → QBSS_LoadStatusClear()                          │
│ Set_QloadAlarmTimeThreshold_Proc → os_str_tol() → QBSS_LoadAlarmReset│
│ Set_QloadAlarmNumThreshold_Proc → os_str_tol()                      │
└──────────────────────────────────────────────────────────────────────┘
```

### 关键数据结构

- `QLOAD_CTRL`（`rtmp.h:5426-5482`）：每个射频通道一个的控制块，嵌入在 `PhyCtrl.QloadCtrl` → `hdev_ctrl.HwResourceCfg.PhyCtrl.QloadCtrl`
- `_ELM_QBSS_LOAD`（`ap_qload.c:33-56`）：Beacon IE 结构体（ElementId=11, Length=5）
- `MT_MIB_BUCKET_ONE_SEC`（`rtmp.h:1051-1056`）：每秒 MIB 桶，含 `ChannelBusyTime` / `ChannelBusyTimeCcaNavTx`

---

## 异常记录

### 异常1：AsicSetChBusyStat → archSetChBusyStat 未注册（空操作）

**来源**：`ap_qload.c:301` → `AsicSetChBusyStat(pAd, pQloadCtrl->FlgQloadEnable)`

**异常类型**：`④ 当前芯片未注册（空操作）`

**技术细节**：
- `AsicSetChBusyStat` 定义在 `cmm_asic.c:500-511`，通过函数指针 `arch_ops->archSetChBusyStat` 委派
- 全仓库搜索 `archSetChBusyStat` 注册点：
  - 命令：`grep -rn "archSetChBusyStat" package/mtk/drivers/`
  - 仅出现在 `cmm_asic.c`（调用）+ `cmm_asic.h:524`（结构体成员声明）
  - 搜赋值语法：`grep -rn "\->archSetChBusyStat\s*="` → 无结果
  - 搜 `.archSetChBusyStat\s*=` → 无结果
- `archSetChBusyStat` 在 `_RTMP_ARCH_OP` 中位于 `cmm_asic.h:524`，相邻成员 `archSetGPTimer`（`:523`）和 `archGetTsfTime`（`:525`）在 mt7992 上均有注册
- `hdev_ctrl_init`（`hdev_ctrl.c:24-43`）中 `os_zero_mem` 清零 → 指针保持 NULL
- `AsicSetChBusyStat` 有 NULL 保护 + `AsicNotSupportFunc` 降级 → 空操作安全但无效

**业务影响**：
- `QBSS_LoadInit` 初始化路径中调用 `AsicSetChBusyStat` 期望启用硬件通道忙碌统计
- 由于未注册，硬件统计未启用，但软件通过 `OneSecMibBucket.ChannelBusyTime` 直读替代（`ap_qload.c:767-768`）
- **无实际功能影响**——软件路径完全覆盖了该调用的预期功能

**下次查什么**：
- 如果未来芯片新增 `archSetChBusyStat` 注册，需同时修复 `ap_qload.c:301` 未检查返回值的问题
- 其他 ops 结构体（`chip_ops`、`wdev_ops`、`qm_ops`、`tm_ops`、`hdev_ops`）中相似的模式

**搜索命令**：
```bash
grep -rn "archSetChBusyStat" package/mtk/drivers/
grep -rn "\->archSetChBusyStat\s*=" package/mtk/drivers/
grep -rn "\.archSetChBusyStat\s*=" package/mtk/drivers/
```

**结论**：`ap_qload.c:301` → `AsicSetChBusyStat` → `archSetChBusyStat` → NULL → 空操作。`INT` 返回值未检查。

---

### 异常2：MiniportMMRequest 返回值未检查

**来源**：`ap_qload.c:199` → `MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL)`

**异常类型**：`返回值未检查`

**技术细节**：
- `MiniportMMRequest` 返回 `NDIS_STATUS`（定义在 `cmm_data.c:947`）
- 调用点在 `QBSS_LoadAlarm` 报警处理中发送 Deauth 帧
- 上层代码通过 `NStatus != NDIS_STATUS_SUCCESS` 检查了 `MlmeAllocateMemory`（`:180-188`），但同一上下文的 `MiniportMMRequest` 返回值被丢弃

**业务影响**：
- 如果管理帧发送失败（因队列满、硬件错误等），Deauth 帧静默丢失
- 关联的 STA 继续处于关联状态，但 AP 逻辑上已通过 `mac_entry_delete` 删除了该条目 → **状态不一致**（AP 侧已删除，STA 侧仍以为关联）
- 在后续的 `mac_entry_delete(pAd, pEntry, TRUE)` （`:209`）执行后，AP 不再响应此 STA，可能导致 STA 侧的连接超时被动断开

**建议修复**：
- 即使不处理失败，至少添加 `(void)MiniportMMRequest(...)` 或日志输出

**结论**：`QBSS_LoadAlarm` 中的 Deauth 发送失败时不通知上层，导致 STA 侧和 AP 侧状态不一致。

---

### 异常3：RTEnqueueInternalCmd 返回值未检查

**来源**：`ap_qload.c:227` → `RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, (VOID *)&i, sizeof(UCHAR))`

**异常类型**：`返回值未检查`

**技术细节**：
- `RTEnqueueInternalCmd` 返回 `NDIS_STATUS`（定义在 `cmm_cmd.c:135`）
- 调用点在 `QBSS_LoadAlarm` 中需要切信道时
- 返回值被完全丢弃——如果命令队列满或适配器已移除，切信道命令静默丢失

**业务影响**：
- 信道切换失败时，AP 继续在当前繁忙信道上运行，报警条件持续触发
- 每次周期性更新都会重新触发 `QBSS_LoadAlarm`（`:872-873`），但命令始终入队失败
- 可能导致 CPU 空转（反复尝试入队-失败循环），虽不致命但浪费资源

**结论**：信道切换命令失败静默，报警持续触发无效果。

---

### 异常4：wlan_operate_set_ht_bw 返回值未检查

**来源**：`ap_qload.c:215` → `wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE)`

**异常类型**：`返回值未检查`

**技术细节**：
- `wlan_operate_set_ht_bw` 返回 `INT32`（定义在 `be_ht.c:281`），可能返回 `WLAN_OPER_OK` 或错误码
- 调用点在 `QBSS_LoadAlarm` 中降带宽从 40MHz 到 20MHz 时
- 如果降带宽失败，报警标记已设置（`:217` `pQloadCtrl->FlgQloadAlarm = TRUE`），但带宽未实际降低

**业务影响**：
- 带宽降级失败时，报警已标记但措施未生效 → 下次 `QBSS_LoadUpdate` 检测到同样忙碌，再次触发 `QBSS_LoadAlarm`
- 由于 `pQloadCtrl->QloadAlarmBusyNum` 累加机制（`:847-848`），短期重复触发可能超出阈值 → 进入死循环：报警→降级失败→再报警→再次尝试
- 实际风险极低（`wlan_operate_set_ht_bw` 通常只在参数非法时失败）

**结论**：带宽降级失败时报警标记与物理状态不一致。

---

### 异常5：QLOAD_FUNC_BUSY_TIME_ALARM 和 QLOAD_FUNC_BUSY_TIME_STATS 硬编码定义

**来源**：`rtmp.h:5449` 和 `rtmp.h:5453`

**异常类型**：`条件编译未采用Kconfig`（系统性设计问题）

**技术细节**：
- 两个宏在 `QLOAD_CTRL` 结构体定义内部用 `#define` 声明
- 不经过任何 `#ifdef` / Kconfig 控制，始终启用
- 结构体因此始终包含 `QloadBusyCountPri[20]`、`QloadBusyCountSec[20]` 和完整的报警字段

**业务影响**：
- 内存占用：每个 `QLOAD_CTRL` 约 180 字节（含两个 `UINT32[20]` 数组），嵌入在 `PhyCtrl` 中，每个射频一个
- 无法通过 Kconfig 关闭——即使产品不需要 QBSS 报警功能，报警逻辑依然编译和执行
- `QBSS_LoadAlarm` 的路由复杂度（`DOT11_N_SUPPORT` / `DOT11N_DRAFT3` 嵌套）始终编译

**结论**：功能开关不可配置，存在无意义的 CPU 开销（报警检测循环）。

---

### 异常6：AP_QLOAD_SUPPORT 硬编码定义，不受 Kconfig 控制

**来源**：`rtmp_comm.h:59`

**异常类型**：`条件编译未采用Kconfig`（系统性设计问题）

**技术细节**：
```c
// rtmp_comm.h:56-62
#ifdef CONFIG_AP_SUPPORT
#ifndef VENDOR_FEATURE3_SUPPORT
#define AP_QLOAD_SUPPORT
#endif /* VENDOR_FEATURE3_SUPPORT */
#endif /* CONFIG_AP_SUPPORT */
```
- 在 `CONFIG_AP_SUPPORT` 且未定义 `VENDOR_FEATURE3_SUPPORT` 时强制启用
- `VENDOR_FEATURE3_SUPPORT` 在标准 OpenWrt 配置中未定义

**业务影响**：
- 任何 AP 模式编译都包含 qload 功能（约 1055 行代码量）
- 如果用户不需要 QBSS Load IE，无法关闭（不上报 QoS 负载可减少 Beacon 大小）
- 嵌入式场景下，无法减小内核模块体积

**结论**：与 `QLOAD_FUNC_BUSY_TIME_*` 相同问题，但影响范围更广。

---

### 异常7：QBSS_LoadAlarm 的 for 循环后的 i 值传递

**来源**：`ap_qload.c:227`

**异常类型**：`代码可读性问题`（非功能性异常）

**技术细节**：
- `UCHAR i` 声明在函数顶部（`:122`），`for (i = 0; ...)` 在 `#ifdef DOT11N_DRAFT3` 内部（`:137`）
- `else` 分支（`:222-228`）也在 `DOT11N_DRAFT3` 内部，使用 `&i` 作为 `CMDTHREAD_CHAN_RESCAN` 参数
- 但 `#endif` 的嵌套（`:220-221`）使 `else` 的 `{}` 体落在 `#ifdef` 之外——C 语法允许预处理指令夹在 `else` 和 `{}` 之间，但影响了代码可读性

**业务影响**：无功能问题（`i` 的值被 `RTEnqueueInternalCmd` 在入队时复制）。但代码结构对维护者不友好。

---

## 条件编译标注

| 开关名 | 定义位置 | 控制方式 | 当前状态 | 覆盖范围 |
|--------|---------|---------|---------|---------|
| `AP_QLOAD_SUPPORT` | `rtmp_comm.h:59` | 硬编码 `#define` | [正确] 启用 | 整个文件（`#ifdef AP_QLOAD_SUPPORT` 包裹全部 1055 行） |
| `QLOAD_FUNC_BUSY_TIME_STATS` | `rtmp.h:5449` | 硬编码 `#define` | [正确] 启用 | QBSS_LoadInit 中 NdisZeroMemory 调用 |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | `rtmp.h:5453` | 硬编码 `#define` | [正确] 启用 | QBSS_LoadAlarm、QBSS_LoadAlarmBusyTimeThresholdReset、QBSS_LoadAlarmSuspend、QBSS_LoadAlarmResume、QBSS_LoadIsAlarmIssued、QBSS_LoadIsBusyTimeAccepted、QBSS_LoadUpdate 中的报警逻辑 |
| `DOT11_N_SUPPORT` | Kconfig | `.config` | [正确] 启用 | QBSS_LoadAlarm 中的 HT 带宽检测和切信道逻辑 |
| `DOT11N_DRAFT3` | Kconfig | `.config` | [正确] 启用 | QBSS_LoadAlarm 完整逻辑（含自动带宽降级） |
| `DOT11K_RRM_SUPPORT` | Kconfig | `.config` | 取决于配置 | QBSS_LoadInit 中 `IS_RRM_ENABLE` 条件 |
| `SW_CONNECT_SUPPORT` | Kconfig | `.config` | 取决于配置 | QBSS_LoadAlarm 中跳过 SW STA 判断 |
| `MAP_R2` | Kconfig | `.config` | 取决于配置 | wapp_handle_sta_disassoc 调用 |
| `CONFIG_HOTSPOT_R2` | Kconfig | `.config` | 取决于配置 | QBSS_LoadElementAppend_HSTEST 函数 |
| `OCE_SUPPORT` | Kconfig | `.config` | 取决于配置 | QBSS_LoadUpdate 中 OCE 相关逻辑 |
| `ACS_CTCC_SUPPORT` | Kconfig | `.config` | 取决于配置 | QBSS_LoadUpdate 中 AutoChSel 状态检测 |
| `OFFCHANNEL_SCAN_FEATURE` | Kconfig | `.config` | 取决于配置 | 扫描状态检测 |

---

## 附录 A：函数清单

| 行号 | 函数名 | static | 条件编译守卫 | 业务角色 |
|------|--------|--------|------------|---------|
| 114 | `QBSS_LoadAlarm` | [正确] | `QLOAD_FUNC_BUSY_TIME_ALARM` + `DOT11_N_SUPPORT` + `DOT11N_DRAFT3` | 报警处理（降带宽或切信道） |
| 249 | `QBSS_LoadAlarmBusyTimeThresholdReset` | [正确] | `QLOAD_FUNC_BUSY_TIME_ALARM` | 重新计算忙时阈值 |
| 278 | `QBSS_LoadInit` | [错误] | 无（`AP_QLOAD_SUPPORT` 包裹文件） | 初始化 QBSS Load 功能 |
| 341 | `QBSS_LoadAlarmReset` | [错误] | `QLOAD_FUNC_BUSY_TIME_ALARM` | 重置报警 |
| 370 | `QBSS_LoadAlarmResume` | [错误] | `QLOAD_FUNC_BUSY_TIME_ALARM` | 恢复报警 |
| 395 | `QBSS_LoadAlarmSuspend` | [正确] | `QLOAD_FUNC_BUSY_TIME_ALARM` | 暂停报警 |
| 420 | `QBSS_LoadBusyTimeGet` | [错误] | 无 | 获取平均忙时 |
| 448 | `QBSS_LoadIsAlarmIssued` | [错误] | `QLOAD_FUNC_BUSY_TIME_ALARM` | 检查并清除报警标记 |
| 478 | `QBSS_LoadIsBusyTimeAccepted` | [错误] | `QLOAD_FUNC_BUSY_TIME_ALARM` | 检查忙时是否可接受 |
| 495 | `MakeQBSSLoadIe` | [错误] | 无 | 注入 QBSS Load IE 到 Beacon |
| 521 | `QBSS_LoadElementAppend_HSTEST` | [错误] | `CONFIG_HOTSPOT_R2` | Hotspot 2.0 测试用 IE 构建 |
| 570 | `QBSS_LoadElementAppend` | [错误] | 无 | QBSS Load IE 构建 |
| 597 | `update_ap_qload_to_bcn` | [错误] | 无 | 周期更新 + Beacon 刷新 |
| 646 | `QBSS_LoadUpdate` | [错误] | 无 | 核心通道利用率更新 |
| 898 | `QBSS_LoadStatusClear` | [错误] | 无 | 清除 QBSS 状态 |
| 934 | `Show_QoSLoad_Proc` | [错误] | 无 | Proc 读接口 |
| 985 | `Set_QloadClr_Proc` | [错误] | 无 | Proc 清除接口 |
| 1015 | `Set_QloadAlarmTimeThreshold_Proc` | [错误] | `QLOAD_FUNC_BUSY_TIME_ALARM` | Proc 设时间阈值 |
| 1043 | `Set_QloadAlarmNumThreshold_Proc` | [错误] | `QLOAD_FUNC_BUSY_TIME_ALARM` | Proc 设次数阈值 |

---

## 附录 B：调用链终点状态表

| 入口函数 | 行号 | 调用 | 目标文件:行 | 终点类型 | 结论 |
|---------|------|------|-----------|---------|------|
| QBSS_LoadInit | 290 | `HcGetQloadCtrlByRf` | hdev_ctrl.c:1239 | 开源有实现 [正确] | 返回 `&PhyCtrl.QloadCtrl`，`rf_band_cap` 不匹配时返回 0 |
| QBSS_LoadInit | 290 | `wmode_2_rfic` | cmm_cfg.c:589 | 开源有实现 [正确] | PhyMode → RFIC 位掩码映射 |
| QBSS_LoadInit | 301 | `AsicSetChBusyStat` | cmm_asic.c:500 | 函数指针 → NULL [旗] | 未注册，空操作 |
| QBSS_LoadInit | 309-310 | `NdisZeroMemory` | rt_linux.h:512 / rt_none.h:711 | 宏 → `memset` [正确] | 标准 Linux 路径 |
| QBSS_LoadInit | 318 | `QBSS_LoadAlarmReset` | 同文件:341 | 同文件 [正确] | 内部函数 |
| QBSS_LoadAlarm | 117 | `HcGetQloadCtrl` | hdev_ctrl.c:1274 | 开源有实现 [正确] | 返回 `&PhyCtrl.QloadCtrl` |
| QBSS_LoadAlarm | 131 | `hc_is_sw_sta_enable` | hw_ctrl.c | 开源有实现 [正确] | SW 连接检查 |
| QBSS_LoadAlarm | 139 | `wlan_operate_get_ext_cha` | be_ht.c:543 | 开源有实现 [正确] | 读操作结构体 |
| QBSS_LoadAlarm | 140 | `wlan_operate_get_ht_bw` | be_ht.c:512 | 开源有实现 [正确] | 读操作结构体 |
| QBSS_LoadAlarm | 144 | `wlan_config_get_ch_band` | config_phy.c:269 | 开源有实现 [正确] | 读配置结构体 |
| QBSS_LoadAlarm | 153 | `entry_get` | mgmt_entrytb.h:1068 | INLINE [正确] | 查 MacTable |
| QBSS_LoadAlarm | 172 | `RTMPSendWirelessEvent` | rtmp_def.h:2581 | 宏 → 有源码 [警告] | `SYSTEM_LOG_SUPPORT` 下调用 `RtmpOsSendWirelessEvent` |
| QBSS_LoadAlarm | 180 | `MlmeAllocateMemory` | rt_linux.h/rt_drv.h:176 | 宏 → `os_alloc_mem` [正确] | Linux 标准包装 |
| QBSS_LoadAlarm | 191 | `MgtMacHeaderInit` | mlme.c:4937 | 开源有实现 [正确] | 初始化 802.11 头 |
| QBSS_LoadAlarm | 195 | `MakeOutgoingFrame` | mlme.c:5000 | 开源有实现 [正确] | 变参组帧 |
| QBSS_LoadAlarm | 199 | `MiniportMMRequest` | cmm_data.c:947 | 开源有实现 [正确] | 发送管理帧，`NDIS_STATUS` 未检查 [旗] |
| QBSS_LoadAlarm | 200 | `MlmeFreeMemory` | rt_linux.h/rt_drv.h:177 | 宏 → `os_free_mem` [正确] | Linux 标准包装 |
| QBSS_LoadAlarm | 207 | `wapp_handle_sta_disassoc` | wapp.c | 开源有实现 [正确] | MAP R2 通知 |
| QBSS_LoadAlarm | 209 | `mac_entry_delete` | mgmt_entrytb.c:2393 | 开源有实现 [正确] | 删除 MAC 条目 |
| QBSS_LoadAlarm | 215 | `wlan_operate_set_ht_bw` | be_ht.c:281 | 开源有实现 [正确] | `INT32` 未检查 [旗] |
| QBSS_LoadAlarm | 227 | `RTEnqueueInternalCmd` | cmm_cmd.c:135 | 开源有实现 [正确] | `NDIS_STATUS` 未检查 [旗] |
| update_ap_qload_to_bcn | 603 | `HcGetQloadCtrl` | hdev_ctrl.c:1274 | 开源有实现 [正确] | |
| update_ap_qload_to_bcn | 605 | `NdisGetSystemUpTime` | rt_linux.h:623 | INLINE [正确] | `jiffies` 包装 |
| update_ap_qload_to_bcn | 615 | `UpdateBeaconHandler` | bcn.c:1556 | 开源有实现 [正确] | `VOID` |
| QBSS_LoadUpdate | 662 | `HcGetQloadCtrl` | hdev_ctrl.c:1274 | 开源有实现 [正确] | |
| QBSS_LoadUpdate | 716 | `hc_radio_query_by_wdev` | hdev_ctrl.c:424 | 开源有实现 [正确] | [正确] 返回值已检查 |
| QBSS_LoadUpdate | 767-768 | `OneSecMibBucket.ChannelBusyTime` | rtmp.h:1053-1054 | 直读结构体 [正确] | 软件替代路径 |
| MakeQBSSLoadIe | 506 | `hc_get_qload_by_wdev` | hdev_ctrl.c:1253 | 开源有实现 [正确] | 含 NULL 检查 |
| MakeQBSSLoadIe | 511/514 | `QBSS_LoadElementAppend` / `_HSTEST` | 同文件 | 同文件 [正确] | 内部函数 |
| Show_QoSLoad_Proc | 939 | `HcGetQloadCtrl` | hdev_ctrl.c:1274 | 开源有实现 [正确] | 指针无 NULL 检查（但死前打印） |
| Set_QloadAlarmTimeThreshold_Proc | 1020 | `os_str_tol` | mt_os_util.h:102 | 开源有实现 [正确] | 返回 `LONG`，转 `UCHAR` |
| QBSS_LoadElementAppend | 591 | `MakeOutgoingFrame` | mlme.c:5000 | 开源有实现 [正确] | ULONG 返回值未使用（VOID 函数上下文） |

---

## 附录 C：搜索命令记录

```bash
# 1. AP_QLOAD_SUPPORT 搜索
grep -rn "AP_QLOAD_SUPPORT" package/mtk/drivers/mt_wifi7/src/mt_wifi/ | head -30

# 2. QLOAD_CTRL 结构体定义
grep -n "QLOAD_CTRL" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h

# 3. AsicSetChBusyStat 定义+注册
grep -rn "^INT AsicSetChBusyStat" package/mtk/drivers/
grep -rn "archSetChBusyStat" package/mtk/drivers/
grep -rn "\->archSetChBusyStat\s*=" package/mtk/drivers/
grep -rn "\.archSetChBusyStat\s*=" package/mtk/drivers/

# 4. HcGetQloadCtrl / HcGetQloadCtrlByRf 实现
grep -n "QLOAD_CTRL \*HcGetQloadCtrl" package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hdev_ctrl.c
grep -n "QLOAD_CTRL \*HcGetQloadCtrlByRf" package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hdev_ctrl.c

# 5. hc_get_qload_by_wdev 实现
grep -n "VOID \*hc_get_qload_by_wdev" package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hdev_ctrl.c

# 6. MiniportMMRequest 定义
grep -n "^NDIS_STATUS MiniportMMRequest" package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_data.c

# 7. MakeOutgoingFrame 定义
grep -n "^ULONG MakeOutgoingFrame" package/mtk/drivers/mt_wifi7/src/mt_wifi/common/mlme.c

# 8. MgtMacHeaderInit 定义
grep -n "^VOID MgtMacHeaderInit" package/mtk/drivers/mt_wifi7/src/mt_wifi/common/mlme.c

# 9. RTEnqueueInternalCmd 定义
grep -n "^NDIS_STATUS RTEnqueueInternalCmd" package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_cmd.c

# 10. hc_radio_query_by_wdev 定义
grep -n "^INT$" -A2 "hc_radio_query_by_wdev" package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hdev_ctrl.c
# 实际用: grep -n "hc_radio_query_by_wdev" -C3

# 11. wlan_operate_set_ht_bw / get_ht_bw / get_ext_cha 定义
grep -n "^INT32 wlan_operate_set_ht_bw" package/mtk/drivers/mt_wifi7/src/mt_wifi/protocol/leagcy/be_ht.c
grep -n "^UCHAR wlan_operate_get_ht_bw" package/mtk/drivers/mt_wifi7/src/mt_wifi/protocol/leagcy/be_ht.c
grep -n "^UCHAR wlan_operate_get_ext_cha" package/mtk/drivers/mt_wifi7/src/mt_wifi/protocol/leagcy/be_ht.c

# 12. wlan_config_get_ch_band 定义
grep -n "^UCHAR wlan_config_get_ch_band" package/mtk/drivers/mt_wifi7/src/mt_wifi/common/config_phy.c

# 13. wmode_2_rfic 定义
grep -n "^UCHAR wmode_2_rfic" package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_cfg.c

# 14. NdisZeroMemory / NdisGetSystemUpTime 宏定义
grep -n "#define NdisZeroMemory" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/rt_linux.h
grep -n "NdisGetSystemUpTime" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/rt_linux.h

# 15. MlmeAllocateMemory / MlmeFreeMemory 宏
grep -n "#define MlmeAllocateMemory\|#define MlmeFreeMemory" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/rt_linux.h

# 16. QBSS_LoadInit 调用者
grep -n "QBSS_LoadInit(" package/mtk/drivers/ --include="*.c"

# 17. update_ap_qload_to_bcn 调用者
grep -n "update_ap_qload_to_bcn(" package/mtk/drivers/ --include="*.c"

# 18. QBSS_LoadUpdate 调用者
grep -n "QBSS_LoadUpdate(" package/mtk/drivers/ --include="*.c"

# 19. MakeQBSSLoadIe 调用者
grep -n "MakeQBSSLoadIe(" package/mtk/drivers/ --include="*.c"

# 20. archSetChBusyStat 结构体定义
grep -n "archSetChBusyStat" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/hw_ctrl/cmm_asic.h

# 21. MT_MIB_BUCKET_ONE_SEC 定义
grep -n "ChannelBusyTime" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h | head -10

# 22. IS_ENTRY_CLIENT 宏
grep -n "#define IS_ENTRY_CLIENT" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp_def.h

# 23. QLOAD_BUSY_INTERVALS 宏
grep -n "#define QLOAD_BUSY_INTERVALS" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h

# 24. RTMPSendWirelessEvent 宏
grep -n "RTMPSendWirelessEvent" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp_def.h
```

---

## 末尾汇总 10 项

### 1. 调用链条数

**7 条独立业务链**：

| 编号 | 入口函数 | 链路长度 | 末端类型 |
|------|---------|---------|---------|
| ① | `QBSS_LoadInit` | 5 跳（→HcGetQloadCtrlByRf→wmode_2_rfic→AsicSetChBusyStat→NdisZeroMemory→QBSS_LoadAlarmReset） | 混合（芯片未注册 + 宏 + 内部函数） |
| ② | `update_ap_qload_to_bcn` | 4 跳（→HcGetQloadCtrl→NdisGetSystemUpTime→QBSS_LoadUpdate→UpdateBeaconHandler） | 开源函数 [正确] |
| ③ | `QBSS_LoadUpdate` | 4 跳（→HcGetQloadCtrl→hc_radio_query_by_wdev→读MibBucket→[条件]QBSS_LoadAlarm→UpdateBeaconHandler） | 开源函数 [正确] |
| ④ | `MakeQBSSLoadIe` | 3 跳（→hc_get_qload_by_wdev→QBSS_LoadElementAppend→MakeOutgoingFrame） | 开源函数 [正确] |
| ⑤ | `QBSS_LoadIsBusyTimeAccepted` | 1 跳（直读结构体成员） | 纯计算 [正确] |
| ⑥ | `QBSS_LoadIsAlarmIssued` | 1 跳（直读+清零成员） | 纯计算 [正确] |
| ⑦ | `QBSS_LoadAlarm`（static） | 10+ 跳（最复杂链路） | 混合（含 3 处返回值未检查） |

### 2. 涉及文件

| 模块 | 文件 |
|------|------|
| 业务入口（ap） | `ap/ap_qload.c`、`ap/ap.c`、`ap/ap_autoChSel.c` |
| 硬件抽象层 | `hw_ctrl/cmm_asic.c`、`hw_ctrl/hdev_ctrl.c`、`hw_ctrl/hw_ctrl.c` |
| 通用 MLME | `common/mlme.c`、`common/cmm_data.c`、`common/cmm_cmd.c`、`common/bcn.c` |
| 协议/配置 | `protocol/leagcy/be_ht.c`、`common/config_phy.c`、`common/cmm_cfg.c` |
| 头文件 | `include/rtmp.h`、`include/rtmp_comm.h`、`include/rtmp_def.h`、`include/hw_ctrl/cmm_asic.h`、`include/hw_ctrl/hdev_ctrl.h`、`include/bcn.h`、`include/common/mgmt/be_export.h`、`include/common/config_export.h`、`include/os/rt_linux.h`、`include/os/rt_drv.h`、`include/os/rt_none.h`、`include/common/mgmt/mgmt_entrytb.h` |
| 依赖模块 | `feature/wapp/wapp.c`、`common/mgmt/mgmt_entrytb.c` |

### 3. 有源码

**2 处闭源/半有源码**：

| 函数 | 文件:行 | 闭源程度 | 说明 |
|------|--------|---------|------|
| `RTMPSendWirelessEvent` → `RtmpOsSendWirelessEvent` → `RtmpDrvSendWirelessEvent` | `rtmp_def.h:2581-2583` | **半有源码** | MTK 的 OS 抽象层，最终调用 `RtmpDrvSendWirelessEvent`（可能在预编译 `.o` 中） |
| `archSetChBusyStat` 注册点 | 各芯片 `mtXXXX_archOp_init` | **芯片未实现**（非有源码） | 结构体成员在 mt7992/mt7990/mt7987 中均未赋值，保持 NULL |

**明确的开源证明**（可确认有源码、非有源码）：
- `HcGetQloadCtrl` / `HcGetQloadCtrlByRf` → `hdev_ctrl.c:1239/1274`（开源）
- `MiniportMMRequest` → `cmm_data.c:947`（开源，~150 行有源码）
- `MakeOutgoingFrame` → `mlme.c:5000`（开源）
- `MgtMacHeaderInit` → `mlme.c:4937`（开源）
- `RTEnqueueInternalCmd` → `cmm_cmd.c:135`（开源）
- `hc_radio_query_by_wdev` → `hdev_ctrl.c:424`（开源）
- `wlan_operate_*` / `wlan_config_*` → `be_ht.c` / `config_phy.c`（开源）
- `mac_entry_delete` → `mgmt_entrytb.c:2393`（开源）
- `wmode_2_rfic` → `cmm_cfg.c:589`（开源）

### 4. 条件编译位置

共 **10 个条件编译开关**（详见上方条件编译标注表），其中 **3 个硬编码**（`AP_QLOAD_SUPPORT`、`QLOAD_FUNC_BUSY_TIME_STATS`、`QLOAD_FUNC_BUSY_TIME_ALARM`），**7 个通过 Kconfig/`.config` 控制**。

### 5. 函数指针注册位置

**1 处函数指针引用 + 0 处注册**：

| 结构体 | 成员 | 文件:行 | 注册状态 |
|--------|------|--------|---------|
| `_RTMP_ARCH_OP` | `archSetChBusyStat` | `cmm_asic.h:524` | [错误] 无任何芯片注册 |
| `hdev_ops` | `radio_info` | `hdev_ctrl.h` | [正确] mt7992 注册 |

`hc_radio_query_by_wdev`（`ap_qload.c:716`）通过 `ctrl->hdev_ops->radio_info` 委派，但 `hdev_ops` 的分配/清零机制独立于 `arch_ops`。

### 6. 返回值未检查（仅非 void）

| 行号 | 调用 | 返回值类型 | 检查状态 |
|------|------|-----------|---------|
| 199 | `MiniportMMRequest` | `NDIS_STATUS` | [错误] 未检查 |
| 215 | `wlan_operate_set_ht_bw` | `INT32` | [错误] 未检查 |
| 227 | `RTEnqueueInternalCmd` | `NDIS_STATUS` | [错误] 未检查 |
| 301 | `AsicSetChBusyStat` | `INT` | [错误] 未检查 |
| 716 | `hc_radio_query_by_wdev` | `INT` | [正确] 已检查（`!= HC_STATUS_OK`） |
| 1020 | `os_str_tol` | `LONG` | [错误] 未检查（`UCHAR` 强制转换，安全） |
| 1048 | `os_str_tol` | `LONG` | [错误] 未检查（同 1020） |

### 7. 错误静默消耗

| 场景 | 失败后果 | 恢复路径 |
|------|---------|---------|
| `MiniportMMRequest` 失败（:199） | Deauth 帧丢失，STA 侧状态不一致 | STA 超时断开 → 无恢复路径 |
| `wlan_operate_set_ht_bw` 失败（:215） | 带宽降级无效，报警反复触发 | 下次 TBTT 循环再次尝试 |
| `RTEnqueueInternalCmd` 失败（:227） | 信道切换命令丢失 | 下次 `QBSS_LoadUpdate` 再次触发报警 |
| `AsicSetChBusyStat` 失败/空操作（:301） | 硬件忙碌统计未启用 | 软件 `OneSecMibBucket` 替代 [正确] |

### 8. 涉及模块

`AP_QLOAD_SUPPORT` → `AP`（接入点） / `BCN`（Beacon 管理） / `MLME`（MAC 管理） / `HDEV_CTRL`（硬件设备控制） / `CMM_CMD`（内部命令队列） / `WAPP`（Wi-Fi APP 辅助） / `AUTO_CH_SEL`（自动信道选择）

### 9. 异常对比

| 异常 | 严重程度 | 触发条件 | 修复优先级 |
|------|---------|---------|-----------|
| `archSetChBusyStat` 未注册 | 低（软件替代） | 始终 | 建议标注（不会产生故障） |
| `MiniportMMRequest` 返回值未检查 | 中 | DC 阻塞/硬件故障 | 中（状态不一致） |
| `RTEnqueueInternalCmd` 返回值未检查 | 中 | 命令队列满 | 中（报警死循环） |
| `wlan_operate_set_ht_bw` 返回值未检查 | 低 | 参数非法 | 低 |
| `QLOAD_FUNC_BUSY_TIME_*` 硬编码 | 低 | 始终（浪费内存/CPU） | 低（非功能性） |
| `AP_QLOAD_SUPPORT` 硬编码 | 低 | 始终（代码体积） | 低 |
| for 循环后的 `&i` 传递 | 极低（功能正确） | 仅可读性 | 忽略 |

### 10. 并发分析

`ap_qload.c` 中的函数在以下上下文中调用：

| 上下文 | 描述 | 同步机制 |
|--------|------|---------|
| AP 初始化（`ap.c:546`） | 单线程初始化 | 隐含序列化（单线程） |
| 周期 1 秒定时器（`MlmePeriodicExec` / `HwCtrlOneSecHook`） | 定时器回调 | 单个定时器上下文，软中断 |
| Beacon 构建（`bcn.c:1271`） | Beacon 更新路径 | Beacon 更新序列化 |
| iwpriv proc 处理 | 用户空间 ioctl | 用户上下文，通过锁保护 |

**并发分析结论**：
- `QBSS_LoadUpdate` 可能在三个路径（MlmePeriodicExec、HwCtrlOneSecHook、WAPP）中被调用，但由同一个 1 秒定时器序列化
- `QLOAD_CTRL` 嵌入在 `PhyCtrl` 中，各射频通道独立
- 读写 `QloadCtrl` 的多个字段（`QloadChanUtilTotal`，`QloadChanUtilBeaconCnt` 等）在同一定时器上下文中无竞争
- **无并发风险**——所有路径最终由 `MlmePeriodicExec` 定时器序列化

---

## 可复现验证流程

下个 AI 或人员按以下步骤独立验证本报告结论：

### 1. 验证核心链路：AsicSetChBusyStat 未注册

```bash
# 步骤1：确认函数定义
grep -n "^INT AsicSetChBusyStat" package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/cmm_asic.c

# 步骤2：确认结构体成员
grep -n "archSetChBusyStat" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/hw_ctrl/cmm_asic.h

# 步骤3：搜索两种赋值语法
grep -rn "\->archSetChBusyStat\s*=" package/mtk/drivers/
grep -rn "\.archSetChBusyStat\s*=" package/mtk/drivers/

# 步骤4：检查 mt7992 初始化函数
grep -n "archSetGPTimer\|archSetChBusyStat\|archGetTsfTime" package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c | head -10
```

### 2. 验证软件替代路径

```bash
# 确认 OneSecMibBucket 直读路径
grep -n "OneSecMibBucket.ChannelBusyTime" package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c
```

### 3. 验证硬编码开关

```bash
# AP_QLOAD_SUPPORT 定义位置
grep -n "AP_QLOAD_SUPPORT" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp_comm.h

# QLOAD_FUNC_BUSY_TIME_STATS 和 QLOAD_FUNC_BUSY_TIME_ALARM
grep -n "#define QLOAD_FUNC_BUSY_TIME_STATS\|#define QLOAD_FUNC_BUSY_TIME_ALARM" \
  package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h
```

### 4. 确认返回值未检查点

直接在 `ap_qload.c` 中搜索：
```bash
grep -n "MiniportMMRequest\|RTEnqueueInternalCmd\|wlan_operate_set_ht_bw\|AsicSetChBusyStat" \
  package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c
```

对照返回值类型确认是否在调用后被检查。

---

## 穿行测试局限声明

本测试验证了 `ap_qload.c` 中所有业务入口函数的全部外部依赖链。

**已验证的路径**：
- `QBSS_LoadInit` → 所有外部调用（含 `AsicSetChBusyStat` 完整链路）
- `QBSS_LoadUpdate` → 所有外部调用（含 `hc_radio_query_by_wdev` 注册点确认）
- `MakeQBSSLoadIe` / `QBSS_LoadElementAppend` → 完整 IE 构建链路
- `QBSS_LoadAlarm`（static） → 全部 10+ 外部调用
- `update_ap_qload_to_bcn` → 完整 4 跳链路
- 全部 4 个 Proc 函数 → 外部调用链

**未验证的路径**：
- `RtmpDrvSendWirelessEvent` 有源码实现（`SYSTEM_LOG_SUPPORT` 路径下）
- 反汇编验证（未检查 `/tmp/openwrt-build-*/` 中编译产物）
- RTOS 路径（`rt_none.h` 替代路径）
- mt7990/mt7987/mt7981 各芯片的 `arch_ops_init` 差异
- `dl/` 中旧版 SDK tar 包的比较验证

在此范围内，本测试结论可靠。超出此范围，无法保证。
