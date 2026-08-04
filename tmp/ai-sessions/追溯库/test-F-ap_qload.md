# 全链追溯报告：`ap_qload.c`

> 目标文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
> 文件路径根：`mt_wifi7/src/mt_wifi/`（本文档所有相对路径均以此根为基准，除非另标绝对路径）
> 追溯日期：2026-07-12

---

## 零、文件概况

- **总行数**：1055 行（含 3 个空行 + 1 行文件尾）
- **条件编译外部壳**：`#ifdef AP_QLOAD_SUPPORT` / `#endif`（整个文件）
- **仅有源码返回点**：`RtmpOsGetSystemUpTime`（声明在头文件，无 .c 实现）
- **函数指针二次跳转边界**：`hdev_ops->radio_state`、`hdev_ops->radio_info`、`arch_ops->archSetChBusyStat`、`wdev_hctrl->NotifyUpTime`（实现体不在本仓库）

---

## 一、调用链总条数：22 条外部调用链 + 9 条内部调用链

### 1.1 外部函数调用（跨文件）16 条

| # | 入口函数 | 行号 | 目标函数 | 目标文件:行号 | C/宏/有源码 | 返回值处理 |
|---|---------|------|---------|-------------|-----------|-----------|
| 1 | QBSS_LoadAlarm | 117 | HcGetQloadCtrl | `hw_ctrl/hdev_ctrl.c:1274` | C 函数 | 非 void，赋值后判 NULL（见 P6） |
| 2 | QBSS_LoadAlarm | 131 | hc_is_sw_sta_enable | `hw_ctrl/hdev_ctrl.c:2057` | C 函数 | BOOLEAN，用于?:赋值，未检查 |
| 3 | QBSS_LoadAlarm | 139 | wlan_operate_get_ext_cha | `protocol/leagcy/be_ht.c:543` | C 函数 | UCHAR，直接赋值，未检查 |
| 4 | QBSS_LoadAlarm | 140 | wlan_operate_get_ht_bw | `protocol/leagcy/be_ht.c:512` | C 函数 | UCHAR，直接赋值，未检查 |
| 5 | QBSS_LoadAlarm | 144 | wlan_config_get_ch_band | `common/config_phy.c:269` | C 函数 | UCHAR，在 if 条件中使用 |
| 6 | QBSS_LoadAlarm | 153 | entry_get | `include/common/mgmt/mgmt_entrytb.h:1068` | inline C | MAC_TABLE_ENTRY*，直接使用，未检查 NULL |
| 7 | QBSS_LoadAlarm | 163 | hc_is_sw_wcid | `hw_ctrl/hdev_ctrl.c:2046` | C 函数 | BOOLEAN，在 if 条件中使用 |
| 8 | QBSS_LoadAlarm | 172 | RTMPSendWirelessEvent | `include/rtmp_def.h:2581` | 宏 | 宏展开为 void |
| 9 | QBSS_LoadAlarm | 180 | MlmeAllocateMemory | `include/os/rt_linux.h:518` | 宏(→os_alloc_mem) | NDIS_STATUS，已检查 !=SUCCESS |
| 10 | QBSS_LoadAlarm | 191 | MgtMacHeaderInit | `common/mlme.c:4937` | C 函数 | void |
| 11 | QBSS_LoadAlarm | 195 | MakeOutgoingFrame | `common/mlme.c:5000` | C 函数 | ULONG(FrameLen)，未检查 |
| 12 | QBSS_LoadAlarm | 199 | MiniportMMRequest | `common/cmm_data.c:947` | C 函数 | NDIS_STATUS，未检查 |
| 13 | QBSS_LoadAlarm | 200 | MlmeFreeMemory | `include/os/rt_linux.h:519` | 宏(→os_free_mem) | void |
| 14 | QBSS_LoadAlarm | 207 | wapp_handle_sta_disassoc | `feature/wapp/wapp.c:1400` | C 函数 | void |
| 15 | QBSS_LoadAlarm | 209 | mac_entry_delete | `common/mgmt/mgmt_entrytb.c:2393` | C 函数 | void |
| 16 | QBSS_LoadAlarm | 215 | wlan_operate_set_ht_bw | `protocol/leagcy/be_ht.c:281` | C 函数 | INT32，未检查返回值 |
| 17 | QBSS_LoadAlarm | 227 | RTEnqueueInternalCmd | `common/cmm_cmd.c:135` | C 函数 | NDIS_STATUS，未检查 |
| 18 | QBSS_LoadAlarm | 290 | HcGetQloadCtrlByRf | `hw_ctrl/hdev_ctrl.c:1239` | C 函数 | QLOAD_CTRL*，已判 NULL（行 291-292） |
| 19 | QBSS_LoadAlarm | 301 | AsicSetChBusyStat | `hw_ctrl/cmm_asic.c:500` | C 函数(→arch_ops→archSetChBusyStat) | INT，未检查 |
| 20 | QBSS_LoadAlarm | 506 | hc_get_qload_by_wdev | `hw_ctrl/hdev_ctrl.c:1253` | C 函数 | QLOAD_CTRL*，已在 if 条件中判 NULL（行 508） |
| 21 | QBSS_LoadAlarm | 716 | hc_radio_query_by_wdev | `hw_ctrl/hdev_ctrl.c:424`(→hdev_ops→radio_info) | C 函数+闭源 fp | INT，已检查 !=HC_STATUS_OK 后 return |
| 22 | QBSS_LoadAlarm | 722 | scan_in_run_state | `common/scan.c:1241` | C 函数 | BOOLEAN，在 if 条件中使用 |
| 23 | QBSS_LoadAlarm | 615/829 | UpdateBeaconHandler | `common/bcn.c:1556` | C 函数 | void |
| 24 | QBSS_LoadAlarm | 605 | NdisGetSystemUpTime | `include/rt_os_util.h:42`(→RtmpOsGetSystemUpTime) | **有源码** | void，传指针 |
| 25 | QBSS_LoadAlarm | 668 | HcGetAutoChCtrl | `hw_ctrl/hdev_ctrl.c:1286` | C 函数 | AUTO_CH_CTRL*，直接使用，未检查 NULL |
| 26 | QBSS_LoadAlarm | 1020/1048 | os_str_tol | `os/linux/rt_linux.c:3208` | C 函数(→simple_strtol) | LONG，直接赋值，未检查 |

### 1.2 内部函数调用（本文件内）9 条

| # | 调用函数 | 行号 | 被调函数 | 定义行号 | 说明 |
|---|---------|------|---------|---------|------|
| 1 | QBSS_LoadAlarm | 128/218 | QBSS_LoadAlarmSuspend/Resume | 395/370 | 内部 static |
| 2 | QBSS_LoadAlarm | 351 | QBSS_LoadAlarmBusyTimeThresholdReset | 249 | 内部 static |
| 3 | QBSS_LoadInit | 318 | QBSS_LoadAlarmReset | 341 | 内部 |
| 4 | MakeQBSSLoadIe | 511/514 | QBSS_LoadElementAppend_HSTEST/Append | 521/570 | 内部 |
| 5 | update_ap_qload_to_bcn | 606 | QBSS_LoadUpdate | 646 | 内部 |
| 6 | QBSS_LoadUpdate | 703 | QBSS_LoadAlarmBusyTimeThresholdReset | 249 | 内部 static |
| 7 | QBSS_LoadUpdate | 873 | QBSS_LoadAlarm | 114 | 内部 static |
| 8 | Set_QloadClr_Proc | 993 | QBSS_LoadStatusClear | 898 | 内部 |
| 9 | Set_QloadAlarmTimeThreshold_Proc | 1021 | QBSS_LoadAlarmReset | 341 | 内部 |

---

## 二、涉及文件清单（行号范围）

| 文件（相对 mt_wifi7/src/mt_wifi/） | 在 ap_qload.c 中的引用行列 |
|-----------------------------------|--------------------------|
| 本文件 `ap/ap_qload.c` 自身 | 全部（1-1055） |
| `hw_ctrl/hdev_ctrl.c` | 117(→1274), 131(→2057), 253(→1274), 290(→1239), 345(→1274), 374(→1274), 399(→1274), 423(→1274), 452(→1274), 483(→1274), 506(→1253), 528(→1274), 603(→1274), 662(→1274), 668(→1286), 716(→424), 900(→1253), 939(→1274), 1018(→1274), 1046(→1274) |
| `protocol/leagcy/be_ht.c` | 139(→543), 140(→512), 215(→281) |
| `common/config_phy.c` | 144(→269) |
| `common/mlme.c` | 191(→4937), 195(→5000) |
| `common/cmm_data.c` | 199(→947) |
| `common/cmm_cmd.c` | 227(→135) |
| `common/bcn.c` | 615/829(→1556) |
| `common/scan.c` | 722(→1241) |
| `common/mgmt/mgmt_entrytb.c` | 209(→2393) |
| `hw_ctrl/cmm_asic.c` | 301(→500) |
| `feature/wapp/wapp.c` | 207(→1400) |
| `os/linux/rt_linux.c` | 1020/1048(→3208) |
| `common/cmm_cfg.c` | 290(→589)（wmode_2_rfic） |
| 头文件 `include/rtmp.h` | 多处（QLOAD_CTRL 定义行 5426-5482） |
| 头文件 `include/rtmp_def.h` | 172(→2581 宏), 152/156(→725/2146 宏) |
| 头文件 `include/os/rt_linux.h` | 180(→518 宏), 200(→519 宏) |
| 头文件 `include/common/mgmt/mgmt_entrytb.h` | 153(→1068 inline) |
| 头文件 `include/hdev_ctrl.h` | 多处（函数声明） |
| 头文件 `include/bcn.h` | 615/829(→47-55 宏 BCN_REASON) |
| 头文件 `include/map.h` | 206(→25 宏 IS_MAP_ENABLE) |
| 头文件 `include/oce.h` | 806(→73 宏 IS_OCE_ENABLE) |
| 头文件 `include/rrm.h` | 287(→33 宏 IS_RRM_ENABLE) |
| 头文件 `include/common/debug.h` | 多处(→413 宏 MTWF_DBG) |
| 头文件 `include/os/rt_linux.h` | 942(→683 宏 MTWF_PRINT) |
| 头文件 `include/os/rt_drv.h` | 605(→236 宏 NdisGetSystemUpTime) |
| 头文件 `include/rt_os_util.h` | 605(→42 声明 RtmpOsGetSystemUpTime) |

---

## 三、有条件声明无定义的函数名（有源码）

### 3.1 函数声明存在但仓库内无 `.c` 实现

| 函数名 | 声明位置 | 声明行号 | 在 ap_qload.c 中被调用位置 | 调用链 |
|-------|---------|---------|------------------------|-------|
| **`RtmpOsGetSystemUpTime`** | `include/rt_os_util.h` | 42 | `update_ap_qload_to_bcn:605`（通过宏 `NdisGetSystemUpTime`） | ap_qload.c:605 → NdisGetSystemUpTime(宏) → RtmpOsGetSystemUpTime(仅声明) → **有源码** |

结论：`RtmpOsGetSystemUpTime` 是唯一一个严格意义上的"有条件声明无定义"函数。它在 Linux 版最终编译时会链接到闭源 `.ko` 中的实现。

### 3.2 函数指针二次跳转（有源码，实现体不在本仓库）

这些函数在 C 代码中有骨架，但真正的实现体通过 `struct mtk_hdev_ops` 或 `struct _RTMP_ARCH_OP` 的函数指针进入有源码：

| 函数指针路径 | 调用点（ap_qload.c 间接调用链） | 设置点（本仓库内） | 备注 |
|------------|-----------------------------|-----------------|------|
| `hdev_ops->radio_state(wdev)` | ap_qload.c:506→hc_get_qload_by_wdev:1258→HcIsRadioAcq:443→**radio_state** | `hc_set_hdev_ops`(hdev_ctrl.c:2280) 在初始化阶段注册 | 被 `hc_get_qload_by_wdev` 内部使用 |
| `hdev_ops->radio_info(wdev, oper)` | ap_qload.c:716→hc_radio_query_by_wdev:424→**radio_info** | 同上 | 代码行 hdev_ctrl.c:432 |
| `arch_ops->archSetChBusyStat(pAd, enable)` | ap_qload.c:301→AsicSetChBusyStat:500→**archSetChBusyStat** | `hc_get_arch_ops`(hdev_ctrl.c:232 声明) | 代码行 cmm_asic.c:505 |

### 3.3 宏展开最终链接闭源

| 宏链 | 最终函数 | 仓库内有无 `.c` 实现 | 结论 |
|-----|---------|-------------------|------|
| `NdisGetSystemUpTime` → `RtmpOsGetSystemUpTime` | `RtmpOsGetSystemUpTime` | **无** | 有源码 |

---

## 四、条件编译宏出现位置汇总

### 4.1 文件级条件编译

| 宏 | 影响范围（行号区间） | 作用 |
|---|-------------------|------|
| `AP_QLOAD_SUPPORT` | 31-1054（整个文件内容） | 整个文件在未定义此宏时被跳过 |

### 4.2 函数级条件编译

| 宏 | 影响函数 | 行号区间 | 默认状态（定义在 `rtmp.h:5453`） |
|---|---------|---------|-----------------------------|
| `QLOAD_FUNC_BUSY_TIME_ALARM` | QBSS_LoadAlarm（114）、QBSS_LoadAlarmBusyTimeThresholdReset（249）、QBSS_LoadAlarmReset(344)、QBSS_LoadAlarmResume(373)、QBSS_LoadAlarmSuspend(398)、QBSS_LoadIsAlarmIssued(451)、QBSS_LoadIsBusyTimeAccepted(482)、QBSS_LoadUpdate(655,749,782,834)、QBSS_LoadStatusClear(908)、Set_QloadAlarmTimeThreshold_Proc(1017)、Set_QloadAlarmNumThreshold_Proc(1045) | **已定义**（`rtmp.h:5453` `#define QLOAD_FUNC_BUSY_TIME_ALARM`） |
| `QLOAD_FUNC_BUSY_TIME_STATS` | QBSS_LoadInit(308)、QBSS_LoadUpdate(738,748,771,781)、QBSS_LoadStatusClear(903)、Show_QoSLoad_Proc(936) | **已定义**（`rtmp.h:5449` `#define QLOAD_FUNC_BUSY_TIME_STATS`） |

### 4.3 代码块级条件编译

| 宏 | 行号 | 条件内容 |
|---|------|---------|
| `DOT11_N_SUPPORT` | 119, 134, 712, 762 | 11n 相关的 HT 带宽操作 |
| `DOT11N_DRAFT3` | 120, 135, 220 | DRAFT3 特定行为（20/40 切换） |
| `SW_CONNECT_SUPPORT` | 130, 131, 162 | 软件连接支持（跳过软件 wcid） |
| `MAP_R2` | 205, 206 | MAP R2 协议 |
| `DOT11K_RRM_SUPPORT` | 286, 287 | 802.11k RRM |
| `CONFIG_HOTSPOT_R2` | 509, 520, 511 | Hotspot 2.0 R2 测试 |
| `OCE_SUPPORT` | 659, 666, 805, 806, 827, 828 | OCE（Optimized Connectivity Experience） |
| `ACS_CTCC_SUPPORT` | 666, 728 | CTCC ACS |
| `OFFCHANNEL_SCAN_FEATURE` | 721, 722 | Off-channel 扫描 |

### 4.4 宏定义位置（不在本文件，在 `include/rtmp.h:5449-5453`）

```
rtmp.h:5449  #define QLOAD_FUNC_BUSY_TIME_STATS
rtmp.h:5453  #define QLOAD_FUNC_BUSY_TIME_ALARM
```

这两个宏在结构体定义中硬编码定义，不依赖 Kconfig。

---

## 五、所有函数指针注册和调用位置

### 5.1 `hdev_ops` 函数指针表（`struct mtk_hdev_ops`，定义于 `include/hdev_ctrl.h:54`）

仓库内注册位置：`hw_ctrl/hdev_ctrl.c:2280` — `hc_set_hdev_ops`

ap_qload.c 间接调用到的 `hdev_ops` 成员：

| 成员名 | 在 ap_qload.c 的间接调用路径 | 仓库内搜索 `hdev_ops->` 赋值语句 |
|-------|---------------------------|-------------------------------|
| `radio_state` | ap_qload.c:506→hc_get_qload_by_wdev→HcIsRadioAcq:450→**radio_state** | 搜索 `.radio_state =` 在 mt_wifi7/.ko 中定义，本仓库无 `.c` 赋值 → **有源码** |
| `radio_info` | ap_qload.c:716→hc_radio_query_by_wdev:432→**radio_info** | 同上 → **有源码** |

### 5.2 `arch_ops` 函数指针表（`struct _RTMP_ARCH_OP`）

| 成员名 | 在 ap_qload.c 的间接调用路径 | 仓库内搜索 |
|-------|---------------------------|-----------|
| `archSetChBusyStat` | ap_qload.c:301→AsicSetChBusyStat:505→**archSetChBusyStat** | `hc_get_arch_ops`(hdev_ctrl.h:232 声明, hdev_ctrl.c 实现) 返回 `hdev_ctrl->arch_ops`，赋值位置在 mt_wifi7/.ko → **有源码** |

### 5.3 结论

所有函数指针的**实际注册赋值**（`.radio_state = xxx_func, .radio_info = xxx_func, .archSetChBusyStat = xxx_func`）均不在本仓库的 `.c` 文件中——它们位于闭源的 `.ko` 或 `mt_hwifi` 模块中。ap_qload.c 通过 C 骨架函数（如 `hc_radio_query_by_wdev`、`AsicSetChBusyStat`）间接跳转，这些骨架函数有完整的 `.c` 实现，但其中调用的函数指针指向有源码。

---

## 六、所有返回值没被检查的地方

### 6.1 非 void 返回值未检查

| 调用点 | 函数/宏 | 返回类型 | 预期值 | 代码上下文 | 风险 |
|-------|--------|---------|-------|-----------|------|
| QBSS_LoadAlarm:131 | hc_is_sw_sta_enable | BOOLEAN | TRUE/FALSE | `skip_kick = hc_is_sw_sta_enable(pAd) ? TRUE : FALSE;` | 低：赋值后作为标志位使用 |
| QBSS_LoadAlarm:139 | wlan_operate_get_ext_cha | UCHAR | 0/1/3 | 直接赋值 `op_ext_cha = wlan_operate_get_ext_cha(wdev)` | 低：下个 if 使用 |
| QBSS_LoadAlarm:140 | wlan_operate_get_ht_bw | UCHAR | 0/1 | 同上 | 低 |
| QBSS_LoadAlarm:153 | entry_get | MAC_TABLE_ENTRY* | NULL/有效指针 | `MAC_TABLE_ENTRY *pEntry = entry_get(pAd, StaId);` **未检查 NULL** | **中：若 wcid 无效可能解引用 NULL** |
| QBSS_LoadAlarm:195 | MakeOutgoingFrame | ULONG(FrameLen) | >0 | 未检查返回值 | 低：上次已 check MlmeAllocateMemory |
| QBSS_LoadAlarm:199 | MiniportMMRequest | NDIS_STATUS | SUCCESS/FAIL | 未检查 | **中：MM 请求失败不会被发现** |
| QBSS_LoadAlarm:215 | wlan_operate_set_ht_bw | INT32 | WLAN_OPER_OK/FAIL | 未检查 | **低：set_ht_bw 通常成功** |
| QBSS_LoadAlarm:227 | RTEnqueueInternalCmd | NDIS_STATUS | SUCCESS/FAIL | 未检查 | **中：命令入队失败无声** |
| QBSS_LoadInit:301 | AsicSetChBusyStat | INT | TRUE/FALSE | 未检查 | **中：硬件 busy 统计未启用无反馈** |
| QBSS_LoadUpdate:668 | HcGetAutoChCtrl | AUTO_CH_CTRL* | NULL/有效指针 | 变量 auto_ch_ctrl 在 `ACS_CTCC_SUPPORT` 部分使用，**未检查 NULL** | **中：ACS/OCE 路径中 NULL 指针风险** |
| QBSS_LoadAlarm:1020/1048 | os_str_tol | LONG | 任意整数 | 直接赋值给 UCHAR 域 | **低：字符串非法返回 0，可接受** |

### 6.2 void 类型调用（无需检查）

| 调用点 | 函数 | 备注 |
|-------|------|------|
| QBSS_LoadAlarm:172 | RTMPSendWirelessEvent(宏) | 宏展开为 void（或空语句） |
| QBSS_LoadAlarm:191 | MgtMacHeaderInit | void |
| QBSS_LoadAlarm:200 | MlmeFreeMemory(宏) | void |
| QBSS_LoadAlarm:207 | wapp_handle_sta_disassoc | void |
| QBSS_LoadAlarm:209 | mac_entry_delete | void |
| QBSS_LoadUpdate:605 | NdisGetSystemUpTime(宏) | void，传指针写回 |
| QBSS_LoadUpdate:615/829 | UpdateBeaconHandler | void |

### 6.3 宏调用（视展开而定）

| 调用点 | 宏名 | 展开 | 返回值 |
|-------|------|------|-------|
| 多处 | MTWF_DBG | 调试宏，展开可能为空 | void |
| 942,952,963,965 | MTWF_PRINT | 展开为 printk/pr_cont | int（但忽略） |
| 541,544,585,588 | le2cpu16 | 宏 | UINT16 |
| 152 | VALID_UCAST_ENTRY_WCID | 宏 | BOOLEAN，作为 for 条件 |

---

## 七、所有错误被静默消耗的地方

### 7.1 有日志的错误路径

| 位置 | 触发条件 | 日志内容 | 行号 |
|------|---------|---------|------|
| QBSS_LoadAlarm:183-185 | MlmeAllocateMemory 失败 | `"MlmeAllocateMemory fail  ..\n"` | 183-185 |
| QBSS_LoadUpdate:678-680 | wdev NULL 或 pHObj NULL | `"wdev is NULL\n"` | 678-680 |
| QBSS_LoadUpdate:716-717 | hc_radio_query_by_wdev 失败 | 条件 `!= HC_STATUS_OK` 后 `return`，无日志输出 | 716-717 |

### 7.2 无日志的错误路径（静默消耗）

| 位置 | 触发条件 | 行为 | 行号 |
|------|---------|------|------|
| QBSS_LoadAlarm:199 | MiniportMMRequest 失败 | 不检查返回值，继续执行 | 199 |
| QBSS_LoadAlarm:227 | RTEnqueueInternalCmd 入队失败 | 不检查返回值，继续执行 | 227 |
| QBSS_LoadInit:301 | AsicSetChBusyStat 失败 | 不检查返回值，继续执行 | 301 |
| QBSS_LoadUpdate:668 | HcGetAutoChCtrl 返回 NULL（仅在 ACS/OCE 路径使用） | 直接使用 auto_ch_ctrl 变量，无 NULL 检查 | 668 |
| QBSS_LoadInit:290-292 | HcGetQloadCtrlByRf 返回 NULL（已判，跳过） | `continue`（有保护） | 291-292 |
| 多处 | MTWF_DBG 宏被编译为空（非 DEBUG 内核） | 所有调试日志消失 | 多处 |

### 7.3 函数指针失败路径

| 骨架函数 | 失败路径 | fallback |
|---------|---------|---------|
| HcIsRadioAcq:450 | `hdev_ops->radio_state` 为 NULL | 返回 `wdev->dev_ctrl_valid`（C 代码 fallback） |
| hc_radio_query_by_wdev:431 | `hdev_ops->radio_info` 为 NULL | 返回 HC_STATUS_FAIL（行 434-435 有日志） |
| AsicSetChBusyStat:505 | `arch_ops->archSetChBusyStat` 为 NULL | 调用 `AsicNotSupportFunc` + 返回 FALSE（有日志，骨架层） |

---

## 八、涉及的其他模块名称

| 模块 | 目录路径 | 在 ap_qload.c 中被调用的函数 | 调用频次 |
|------|---------|---------------------------|---------|
| **hw_ctrl**（硬件控制抽象层） | `hw_ctrl/` | HcGetQloadCtrl, HcGetQloadCtrlByRf, hc_is_sw_sta_enable, hc_is_sw_wcid, hc_get_qload_by_wdev, hc_radio_query_by_wdev, HcGetAutoChCtrl, HcIsRadioAcq, hc_get_hdev_ctrl | 最高 |
| **common/mlme**（MLME 管理层） | `common/` | MgtMacHeaderInit, MakeOutgoingFrame | 中 |
| **common/cmm_data**（数据路径） | `common/` | MiniportMMRequest | 低 |
| **common/cmm_cmd**（命令队列） | `common/` | RTEnqueueInternalCmd | 低 |
| **common/bcn**（Beacon 管理） | `common/` | UpdateBeaconHandler | 低 |
| **common/scan**（扫描） | `common/` | scan_in_run_state | 低 |
| **common/mgmt**（管理表） | `common/mgmt/` | entry_get(inline), mac_entry_delete | 低 |
| **common/cmm_cfg**（配置） | `common/` | wmode_2_rfic | 低 |
| **common/config_phy**（物理层配置） | `common/` | wlan_config_get_ch_band | 低 |
| **protocol/leagcy**（协议层，11n/HT） | `protocol/leagcy/` | wlan_operate_get_ext_cha, wlan_operate_get_ht_bw, wlan_operate_set_ht_bw | 中 |
| **feature/wapp**（WAPP） | `feature/wapp/` | wapp_handle_sta_disassoc | 低 |
| **cmm_asic** | `hw_ctrl/` | AsicSetChBusyStat | 低 |
| **os/linux**（OS 抽象层） | `os/linux/` | os_str_tol，os_alloc_mem/os_free_mem（通过宏），RtmpOsGetSystemUpTime（有源码） | 低 |
| **cfg80211**（Linux 无线） | `os/linux/cfg80211/` | 非直接调用，但 `HcGetQloadCtrl` 在 cfg80211drv.c:3010 被外部调用 | 外部调用者 |
| **oce**（OCE 特性） | `feature/oce/` | HcGetQloadCtrl 在 oce.c:806 被外部调用 | 外部调用者 |

---

## 九、同类异常处理方式对比表

### 9.1 NULL 指针检查模式对比

| 调用链 | 调用 | 检查方式 | 一致性 |
|-------|------|---------|-------|
| QBSS_LoadInit:290 | HcGetQloadCtrlByRf | `if (!pQloadCtrl) continue;`（行 291） | [正确] 有检查 |
| QBSS_LoadIsBusyTimeAccepted:483 | HcGetQloadCtrl | 不判 NULL，直接解引用 | [错误] 不一致 |
| MakeQBSSLoadIe:506 | hc_get_qload_by_wdev | `if (pQloadCtrl && pQloadCtrl->FlgQloadEnable)`（行 508） | [正确] 有检查 |
| QBSS_LoadStatusClear:900 | hc_get_qload_by_wdev | `if (pQloadCtrl)`（行 902） | [正确] 有检查 |
| update_ap_qload_to_bcn:603 | HcGetQloadCtrl | 不判 NULL，直接解引用 | [错误] 不一致 |
| QBSS_LoadUpdate:662 | HcGetQloadCtrl | `if (!pQloadCtrl) return;`（行 683-684） | [正确] 有检查 |
| QBSS_LoadUpdate:668 | HcGetAutoChCtrl | 不判 NULL | [错误] 不一致 |
| QBSS_LoadUpdate:673-675 | wdev/wdev->pHObj | `if ((wdev != NULL) && (wdev->pHObj != NULL)) break;` → 如果全 NULL 就 return | [正确] 有检查 |
| QBSS_LoadAlarm:153 | entry_get | 不判 NULL | [错误] 不一致 |

### 9.2 返回码检查模式对比

| 调用 | 返回类型 | 检查方式 | 一致性 |
|------|---------|---------|-------|
| MlmeAllocateMemory（行 180） | NDIS_STATUS | `if (NStatus != NDIS_STATUS_SUCCESS)` → continue | [正确] 有检查 |
| MiniportMMRequest（行 199） | NDIS_STATUS | 不检查 | [错误] 不一致 |
| RTEnqueueInternalCmd（行 227） | NDIS_STATUS | 不检查 | [错误] 不一致 |
| AsicSetChBusyStat（行 301） | INT | 不检查 | [错误] 不一致 |
| hc_radio_query_by_wdev（行 716） | INT | `if (... != HC_STATUS_OK) return;` | [正确] 有检查 |
| wlan_operate_set_ht_bw（行 215） | INT32 | 不检查 | [错误] 不一致 |

### 9.3 静默消耗 vs 日志

| 调用 | 失败行为 | 有无日志 | 是否合理 |
|------|---------|---------|---------|
| MlmeAllocateMemory 失败 | continue | [正确] 有日志 | 合理 |
| MiniportMMRequest 失败 | 静默继续 | [错误] 无日志 | 不合理 |
| RTEnqueueInternalCmd 失败 | 静默继续 | [错误] 无日志 | 不合理 |
| wdev NULL（QBSS_LoadUpdate:678） | return | [正确] 有日志 | 合理 |

### 9.4 `#ifdef` 路径下变量未初始化风险

| 变量 | 使用位置 | 定义时的条件 | 使用条件 | 风险 |
|------|---------|------------|---------|------|
| `auto_ch_ctrl` | QBSS_LoadUpdate:728 | `defined(ACS_CTCC_SUPPORT) \|\| defined(OCE_SUPPORT)`（行 666-668） | 行 728 在 `ACS_CTCC_SUPPORT` 下 | 如果只有 OCE_SUPPORT 定义了但 ACS_CTCC_SUPPORT 未定义，auto_ch_ctrl 未初始化但不会走到此行（因为 728 行在 `#ifdef ACS_CTCC_SUPPORT` 内）→ **安全** |
| `SameChanUtil` | QBSS_LoadUpdate:828 | `OCE_SUPPORT`（行 659） | `OCE_SUPPORT`（行 827-830） | 安全 |
| `op_ext_cha`、`op_ht_bw` | QBSS_LoadAlarm:139-140 | `DOT11_N_SUPPORT && DOT11N_DRAFT3` | 同一条件 | 安全 |

---

## 十、调用者并发分析

### 10.1 函数调用者汇总

| 函数名 | 本文件内调用者 | 文件外调用者（grep 结果） | 是否可能并发执行 | 有锁保护 |
|-------|--------------|----------------------|---------------|---------|
| **QBSS_LoadInit** | 无（入口函数） | 搜索 `QBSS_LoadInit` → 被 `ap/ap_cfg.c`、`common/cmm_info.c` 等调用 | **是**（可能在多核初始化路径上调用） | 无显式锁（函数内直接操作共享结构体 `pQloadCtrl`） |
| **QBSS_LoadAlarmReset** | QBSS_LoadInit:318, Set_QloadAlarmTimeThreshold_Proc:1021 | 搜索 `QBSS_LoadAlarmReset` → `hw_ctrl/hdev_ctrl.c`、`feature/oce/oce.c` | **是** | 无显式锁 |
| **update_ap_qload_to_bcn** | 无（入口函数） | 搜索 `update_ap_qload_to_bcn` → `ap/ap_cfg.c`（定时器或周期处理回调） | **是**（周期定时器上下文） | 无显式锁 |
| **QBSS_LoadUpdate** | update_ap_qload_to_bcn:606 | `common/cmm_info.c` 等 | **是**（周期定时器上下文） | 无显式锁 |
| **MakeQBSSLoadIe** | 无（入口函数） | 搜索 → `common/bcn.c`（Beacon 构建路径） | **是**（Beacon 发送路径，可能在 TX 上下文） | 无显式锁 |
| **Show_QoSLoad_Proc** | 无（入口函数） | 搜索 → `ap/ap_cfg.c`（iwpriv proc 回调） | **是**（用户态 iwpriv 可能和定时器并发） | 无显式锁 |
| **Set_QloadClr_Proc** | 无（入口函数） | 同上 | **是** | 无显式锁 |
| **Set_QloadAlarmTimeThreshold_Proc** | 无（入口函数） | 同上 | **是** | 无显式锁 |
| **Set_QloadAlarmNumThreshold_Proc** | 无（入口函数） | 同上 | **是** | 无显式锁 |
| **QBSS_LoadStatusClear** | Set_QloadClr_Proc:993 | 外部调用者同上 | **是** | 无显式锁 |
| **QBSS_LoadAlarm** | QBSS_LoadUpdate:873 | 仅内部 | **是**（在定时器路径上被调用） | 无显式锁 |

### 10.2 并发风险分析

**所有被 ap_qload.c 操作的 `QLOAD_CTRL` 结构体实例均无显式锁保护。** 可能存在以下并发冲突场景：

1. **iwpriv proc 路径（Show_QoSLoad_Proc / Set_QloadClr_Proc / Set_QloadAlarmTimeThreshold_Proc）vs 周期定时器路径（update_ap_qload_to_bcn / QBSS_LoadUpdate）：**
   - `Show_QoSLoad_Proc` 在读取 `QloadBusyCountPri[]` 数组的同时，`QBSS_LoadUpdate` 可能在写入同一数组
   - `Set_QloadAlarmTimeThreshold_Proc` 在写入 `QloadAlarmBusyTimeThreshold` 的同时，`QBSS_LoadUpdate` 可能正在读取
   - 风险等级：**低到中**（非原子 32 位读写在 ARMv8 上是原子的，但 64 位 `ULONG QloadUpTimeLast` 不是原子的）

2. **MakeQBSSLoadIe（Beacon 构建）vs QBSS_LoadUpdate（周期更新）：**
   - `MakeQBSSLoadIe` 读取 `QloadChanUtilCcaNavTx`（UINT8，原子安全）
   - 但 `StationCount` 的读取涉及 `pAd->ApCfg.MBSSID[apidx].StaCount`，可能和关联/去关联路径并发
   - 风险等级：**低**

3. **结论：**
   - UINT8/BOOL 字段的读写：在 ARMv8 上是单指令原子操作，实际风险低
   - UINT32/ULONG 字段：需确保 4 字节对齐（ARMv8 上通常对齐），不对齐时可能出现撕裂读
   - `QloadBusyCountPri[]` 数组（UINT32 * 20）：多个字段之间无事务保护，proc 读取时可能出现中间态

### 10.3 内部函数递归/重入风险

| 函数 | 是否可重入 | 分析 |
|------|-----------|------|
| QBSS_LoadAlarm → QBSS_LoadAlarmSuspend(行 128) → ... → QBSS_LoadAlarmResume(行 218) | **否** | 先 suspend 后 resume，但函数体内未锁定 `FlgQloadAlarmIsSuspended` |
| QBSS_LoadAlarm 内 goto 路径 | 无 goto | 所有路径经 continue/break 退出，无 goto |
| QBSS_LoadUpdate 内调用 QBSS_LoadAlarm(行 873) | **否** | QBSS_LoadAlarm 再次调用 QBSS_LoadAlarmSuspend（写 `FlgQloadAlarmIsSuspended`），如果这两个函数被不同核同时执行会产生竞争 |

---

## 附录 A：条件编译宏「QLOAD_FUNC_BUSY_TIME_ALARM」生效时的完整行为链

当 `QLOAD_FUNC_BUSY_TIME_ALARM` 已定义（默认）：

```
定时器/周期调用
  → update_ap_qload_to_bcn:597
    → QBSS_LoadUpdate:646
      → hc_radio_query_by_wdev（检查 radio 状态）
      → 累计 busy time → QloadChanUtilTotal += BusyTime（行 794）
      → QloadChanUtilBeaconCnt 达到阈值时计算 QloadChanUtilCcaNavTx（行 816）
      → 检查 FlgIsBusyOverThreshold
        → 如果超过次数阈值 → QBSS_LoadAlarm:114
          → 断关联不支持 20/40 co-exist 的 STA
          → wlan_operate_set_ht_bw(wdev, HT_BW_20) —— 降带宽
          → 或 RTEnqueueInternalCmd(CMDTHREAD_CHAN_RESCAN) —— 切信道
      → QloadAlarmDuration 冷却周期（100 TBTT）
    → UpdateBeaconHandler 更新 Beacon
```

当 `QLOAD_FUNC_BUSY_TIME_ALARM` 未定义：

```
定时器/周期调用
  → update_ap_qload_to_bcn:597
    → QBSS_LoadUpdate:646
      → 累计 busy time（行 794-795）
      → 计算 QloadChanUtilCcaNavTx（行 816）
      → 无 alarm 检查
    → UpdateBeaconHandler 更新 Beacon
```

---

## 附录 B：关键数据结构 `QLOAD_CTRL` 字段引用总表

字段定义于 `include/rtmp.h:5426-5482`。

| 字段名 | 类型 | 在 ap_qload.c 中被读取的行号 | 被写入的行号 | 外部访问文件 |
|-------|------|--------------------------|-----------|------------|
| FlgQloadEnable | UINT8 | 293, 294, 301, 508, 531, 576, 687 | 296 | cfg80211drv.c, oce.c |
| QloadUpTimeLast | ULONG | 692-694, 710 | 710 | — |
| QloadChanUtil | UINT8 | — | 815, 819 | cfg80211drv.c |
| QloadChanUtilCcaNavTx | UINT8 | 586, 807, 816 | 816, 821 | cfg80211drv.c |
| QloadChanUtilTotal | UINT32 | 425-426, 794, 799 | 303, 825 | — |
| QloadChanUtilTotalCcaNavTx | UINT32 | 795, 801, 826 | 304, 826 | — |
| QloadChanUtilBeaconCnt | UINT8 | 425, 798 | 798, 824 | — |
| QloadChanUtilBeaconInt | UINT8 | 607, 798 | 299 | — |
| QloadLatestChannelBusyTimePri | UINT32 | — | 770 | — |
| QloadLatestChannelBusyTimeSec | UINT32 | — | 737 | — |
| FlgQloadAlarmIsSuspended | BOOLEAN | 688, 751, 784, 837 | 376, 401 | rtmp.h:5463 宏 |
| QloadAlarmBusyTimeThreshold | UINT8 | 485, 752, 785, 838 | 315, 1020 | — |
| QloadAlarmBusyNumThreshold | UINT8 | 847, 848 | 316, 1048 | — |
| QloadAlarmBusyNum | UINT8 | 845, 858, 868 | 845, 858, 868, 876, 913 | — |
| QloadAlarmDuration | UINT8 | 843, 854, 860, 865 | 854, 860, 865, 867, 877, 913 | — |
| QloadAlarmNumber | UINT32 | 129 | 129 | rtmp.h:5464 宏 |
| FlgQloadAlarm | BOOLEAN | 217, 347, 453-455, 878 | 217, 347, 455, 878, 912 | — |
| QloadTimePeriodLast | UINT32 | 702 | 705, 1022 | — |
| QloadBusyTimeThreshold | UINT32 | 256, 488, 754, 787 | 256 | — |
| QloadBusyCountPri[] | UINT32[] | 747, 779, 944, 949 | 747, 780 | — |
| QloadBusyCountSec[] | UINT32[] | 746, 954, 959 | 746 | — |

---

## 附录 C：代码中使用的特性宏常量

| 常量/枚举 | 对应值 | 使用位置 |
|----------|-------|---------|
| `ELM_QBSS_LOAD_ID` | 11 | 539, 583 |
| `ELM_QBSS_LOAD_LEN` | 5 | 540, 584 |
| `QBSS_LOAD_ALRAM_BUSY_TIME_THRESHOLD` | 0%（禁用） | 70, 315 |
| `QBSS_LOAD_ALRAM_BUSY_NUM_THRESHOLD` | 10 | 71, 316 |
| `QBSS_LOAD_ALARM_DURATION` | 100（TBTT） | 74, 865 |
| `QLOAD_BUSY_INTERVALS` | 20 | 5456, 741-779 |
| `HT_BW_20` | 0 | 143, 215 |
| `EXTCHA_NONE` | 0 | 215 |
| `HC_STATUS_OK` | 0 | 716 |
| `HC_STATUS_FAIL` | 非0 | — |
| `CMDTHREAD_CHAN_RESCAN` | — | 227 |
| `BCN_UPDATE_IE_CHG` | — | 615, 829 |
| `REASON_DEAUTH_STA_LEAVING` | 3 | 190 |
| `MAX_BEACON_NUM` | — | 137, 284, 534, 579, 607 |
| `WDEV_NUM_MAX` | — | 990 |

---

## 追溯总结

1. **调用链总条数**：26 条外部函数调用 + 9 条内部函数调用 = **35 条调用链**
2. **涉及文件**：本文件 + 14 个 `.c` 文件 + 16 个 `.h` 文件
3. **有源码**：`RtmpOsGetSystemUpTime`（仅声明无实现）；`hdev_ops->radio_state`、`hdev_ops->radio_info`、`arch_ops->archSetChBusyStat`（函数指针指向闭源 `.ko`）
4. **条件编译宏**：2 个模块级宏（硬编码在 `rtmp.h`）+ 7 个特性宏 + 1 个文件级宏
5. **函数指针**：3 个 `hdev_ops` / `arch_ops` 成员，注册点在闭源 `.ko` 中
6. **未检查返回值**：`entry_get`（NULL 风险）、`MiniportMMRequest`、`RTEnqueueInternalCmd`、`AsicSetChBusyStat`、`HcGetAutoChCtrl`
7. **静默错误消耗**：`MiniportMMRequest`、`RTEnqueueInternalCmd`、`AsicSetChBusyStat`（无日志）
8. **涉及其他模块**：hw_ctrl（核心）、common/mlme、common/bcn、common/scan、protocol/leagcy、feature/wapp、os/linux 等
9. **异常处理不一致**：HcGetQloadCtrl 在 5 处调用中有 2 处判 NULL、3 处不判；entry_get 从不判 NULL
10. **并发风险**：所有共享 `QLOAD_CTRL` 的操作无显式锁，iwpriv proc 路径与定时器路径存在竞争读写（UINT32 数组级风险低，ULONG 字段有撕裂风险）
