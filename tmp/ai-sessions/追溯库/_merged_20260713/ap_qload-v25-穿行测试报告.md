# ap_qload.c 穿行测试报告

> **测试日期**: 2026-07-13 | **文件版本**: 1055 行 | **编译条件**: `AP_QLOAD_SUPPORT` 使能  
> **执行方法**: 从入口函数出发，逐层追查每个外部调用至终点，每步记录异常

---

## 1. 文件全景

### 1.1 函数清单

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `QBSS_LoadInit` | 278 | 入口 | 初始化，硬件信道繁忙统计使能 |
| `QBSS_LoadUpdate` | 646 | 入口 | 信道利用率更新，被 `update_ap_qload_to_bcn` 调用 |
| `update_ap_qload_to_bcn` | 597 | 入口 | 周期性包装函数 |
| `MakeQBSSLoadIe` | 495 | 入口 | Beacon 帧 QBSS Load IE 构建 |
| `QBSS_LoadElementAppend` | 570 | 内部 | 填充 IE 结构 |
| `QBSS_LoadElementAppend_HSTEST` | 521 | 内部 | Hotspot R2 测试模式 |
| `QBSS_LoadBusyTimeGet` | 420 | 入口 | 获取平均忙时间 |
| `QBSS_LoadIsAlarmIssued` | 448 | 入口 | 检查告警是否已触发 |
| `QBSS_LoadIsBusyTimeAccepted` | 478 | 入口 | 检查忙时间是否超阈值 |
| `QBSS_LoadAlarm` | 114 | 内部 | 告警处理：切 20M 或信道重扫 |
| `QBSS_LoadAlarmReset` | 341 | 入口 | 告警复位 |
| `QBSS_LoadAlarmResume` | 370 | 入口 | 告警恢复 |
| `QBSS_LoadAlarmSuspend` | 395 | 内部 | 告警挂起 |
| `QBSS_LoadAlarmBusyTimeThresholdReset` | 249 | 内部 | 忙阈值重算 |
| `QBSS_LoadStatusClear` | 898 | 入口 | 状态清零 |
| `Show_QoSLoad_Proc` | 934 | iwpriv | 显示统计直方图 |
| `Set_QloadClr_Proc` | 985 | iwpriv | 清除统计 |
| `Set_QloadAlarmTimeThreshold_Proc` | 1015 | iwpriv | 设置忙时间阈值 |
| `Set_QloadAlarmNumThreshold_Proc` | 1043 | iwpriv | 设置次数阈值 |

### 1.2 外部调用全表（分类）

| 目标函数 | 所在文件 | 分类 | 声明/定义位置 |
|---------|---------|------|-------------|
| `HcGetQloadCtrl` | `hw_ctrl/hdev_ctrl.c` | B - 同模块 | `include/hdev_ctrl.h:197` |
| `HcGetQloadCtrlByRf` | `hw_ctrl/hdev_ctrl.c` | B - 同模块 | `include/hdev_ctrl.h:195` |
| `hc_get_qload_by_wdev` | `hw_ctrl/hdev_ctrl.c` | B - 同模块 | `include/hdev_ctrl.h:196` |
| `HcGetAutoChCtrl` | `hw_ctrl/hdev_ctrl.c` | B - 同模块 | `include/hdev_ctrl.h:198` |
| `AsicSetChBusyStat` | `hw_ctrl/cmm_asic.c` | B - 同模块 | `include/hw_ctrl/cmm_asic.h:183` |
| `hc_radio_query_by_wdev` | `hw_ctrl/hdev_ctrl.c` | B - 同模块 | `include/hdev_ctrl.h:212` |
| `HcIsRadioAcq` | `hw_ctrl/hdev_ctrl.c` | B - 同模块 | `include/hdev_ctrl.h` (内联) |
| `UpdateBeaconHandler` | `common/bcn.c` | C - 跨模块 | `include/bcn.h` |
| `RTEnqueueInternalCmd` | 同 `.o` | C - 跨模块 | `include/rtmp.h:12337` |
| `NdisGetSystemUpTime` | `os/rt_linux.h` | F - 内核 API | 宏 → `jiffies` |
| `NdisZeroMemory` | `os/rt_none.h` | F - 内核 API | 宏 → `memset` |
| `MakeOutgoingFrame` | `include/rtmp.h:9869` | C - 跨模块 | 可变参数帧生成 |
| `MlmeAllocateMemory` | `include/os/` | C - 跨模块 | MLME 内存分配 |
| `MiniportMMRequest` | `include/rtmp.h` | C - 跨模块 | 管理帧发送 |
| `MgtMacHeaderInit` | `include/rtmp.h` | C - 跨模块 | MAC 帧头初始化 |
| `MlmeFreeMemory` | `include/os/` | C - 跨模块 | MLME 内存释放 |
| `mac_entry_delete` | `common/` | C - 跨模块 | MAC 条目删除 |
| `RTMPSendWirelessEvent` | `common/` | C - 跨模块 | 无线事件发送 |
| `wmode_2_rfic` | `common/cmm_cfg.c` | C - 跨模块 | `include/rtmp.h:12648` |
| `wlan_operate_get_ext_cha` | `common/` | C - 跨模块 | `include/common/mgmt/be_export.h` |
| `wlan_operate_get_ht_bw` | `common/` | C - 跨模块 | 同上 |
| `wlan_operate_set_ht_bw` | `common/` | C - 跨模块 | 同上 |
| `os_str_tol` | `include/common/mt_os_util.h:102` | C - 跨模块 | 字符串转整数 |
| `hc_is_sw_sta_enable` | `hw_ctrl/hdev_ctrl.c` | B - 同模块 | `include/hdev_ctrl.h` |
| `IS_RRM_ENABLE` | `include/` | D - 宏 | 条件编译 |
| `IS_OCE_ENABLE` | `include/` | D - 宏 | 条件编译 |
| `BCN_REASON` / `BCN_UPDATE_IE_CHG` | `include/bcn.h:55` | D - 宏 | 位掩码操作 |
| `le2cpu16` | `include/` | D - 宏 | 小端转 CPU 序 |
| `HC_STATUS_OK` / `HC_STATUS_FAIL` | `include/hdev_ctrl.h:50-51` | D - 宏 | 枚举常量 |
| `VALID_UCAST_ENTRY_WCID` | `include/` | D - 宏 | 条目有效性检查 |
| `IS_ENTRY_CLIENT` | `include/` | D - 宏 | 客户端检查 |
| `wlan_config_get_ch_band` | `common/` | D - 宏/内联 | 信道频段获取 |

### 1.3 函数指针注册点

| 函数指针 | 终点确认 | 注册状态 |
|---------|---------|---------|
| `arch_ops->archSetChBusyStat` | `mt7992.c:13348-13428 mt7992_archOp_init` | **未注册（NULL）** |
| `ctrl->hdev_ops->radio_info` | `hw_ctrl_ops_v2.c` / `hw_ctrl_ops_v1.c` | **已注册**，V2 版 |
| `ctrl->hdev_ops->radio_state` | 同上 | **已注册** |
| `chip_op->read_chl_pwr` | `mt7992.c:13226` | 已注册但本文件未调用 |

---

## 2. 业务路径穿行

### 路径 A：`QBSS_LoadInit` (L278) 初始化路径

```
QBSS_LoadInit (L278)
  ├─ [A1] 循环 BssidNum 次，检查每个 BSS 的 bWmmCapable / IS_RRM_ENABLE
  ├─ [A2] HcGetQloadCtrlByRf(pAd, wmode_2_rfic(PhyMode))  →  hdev_ctrl.c:1239
  │        终点: pHwResource->PhyCtrl.QloadCtrl (字段引用)
  │        ✓ null 检查后 continue
  ├─ [A3] AsicSetChBusyStat(pAd, TRUE)                    →  cmm_asic.c:500
  │        终点: arch_ops->archSetChBusyStat(pAd, TRUE)
  │        ★ archSetChBusyStat 在 mt7992_archOp_init 中 = NULL
  │        条件判断 FALSE → 调用 AsicNotSupportFunc → return FALSE
  │        ★ 返回值未被检查
  ├─ [A4] 清零累计器 (QloadChanUtilTotal/QloadUpTimeLast/...)
  └─ [A5] QBSS_LoadAlarmReset → QBSS_LoadAlarmBusyTimeThresholdReset
           终点: 计算 QloadBusyTimeThreshold = BeaconPeriod * threshold / 100 * 1024
           ✓ 阈值=0 时 QBSS_LoadIsBusyTimeAccepted 返回 TRUE（告警禁用）
```

### 路径 B：`QBSS_LoadUpdate` (L646) 数据更新路径（核心路径）

```
update_ap_qload_to_bcn (L597)
  └─ NdisGetSystemUpTime(&UpTime)                  →  jiffies
  └─ QBSS_LoadUpdate(pAd, UpTime)
       ├─ [B1] 循环 BssidNum 次找第一个有效 wdev & wdev->pHObj
       │        ★ wdev = &MBSSID[BssIdx].wdev 取地址，wdev != NULL 永远成立
       │        真正的 NULL 检查是 pHObj != NULL
       ├─ [B2] if (!pQloadCtrl) return;             →  ✓
       ├─ [B3] if (FlgQloadEnable == 0) return;     →  如果 A3 使能失败但 FlgQloadEnable 仍被置 1
       │        ★ 隐含问题：archSetChBusyStat 返回 FALSE 但 FlgQloadEnable 已经为 TRUE
       ├─ [B4] 时间周期计算 (UpTime - Last → ms)     →  jiffies 差值 * 1000 / OS_HZ
       ├─ [B5] DOT11_N_SUPPORT 块：
       │    hc_radio_query_by_wdev(wdev, &oper)    →  hdev_ctrl.c:424
       │      ├─ HcIsRadioAcq(wdev)                 →  ctrl->hdev_ops->radio_state(wdev)
       │      └─ ctrl->hdev_ops->radio_info(wdev, &oper)
       │    ★ 如果失败 → return，主信道统计 (B6) 不执行
       │    成功→读取 OneSecMibBucket.ChannelBusyTimeCcaNavTx 作次信道值
       │    → 告警阈值检查
       └─ [B6] 主信道统计（无条件）：
              BusyTime = OneSecMibBucket.ChannelBusyTime
              BusyTimeCcaNavTx = OneSecMibBucket.ChannelBusyTimeCcaNavTx
            → 累计 QloadChanUtilTotal / QloadChanUtilTotalCcaNavTx
            → 达到 QloadChanUtilBeaconInt（默认5）后：
                 ChanUtil = Total * 255 / (BeaconInt * 1000000)
                 若 >= 255 则 = 255
            → 告警检测与触发 (QLOAD_FUNC_BUSY_TIME_ALARM)
```

### 路径 C：`QBSS_LoadAlarm` (L114) 告警处理路径

```
QBSS_LoadAlarm (L114)
  ├─ QBSS_LoadAlarmSuspend(pAd)
  ├─ [C1] DOT11_N_SUPPORT + DOT11N_DRAFT3:
  │    ★ 条件编译结构脆弱：两个宏必须同时定义才能编过
  │    ★ 在 DOT11_N_SUPPORT 使能但 DOT11N_DRAFT3 未使能时 → 编译错误（i 未声明）
  │    for (i=0; i<BssidNum && i<MAX_BEACON_NUM; i++)
  │      if (ext_cha && ht_bw != HT_BW_20 && 24G)
  │        40MHz→20MHz 切换
  │        └─ MlmeAllocateMemory → MgtMacHeaderInit → MakeOutgoingFrame
  │           → MiniportMMRequest → MlmeFreeMemory → mac_entry_delete
  │           ★ MlmeAllocateMemory 返回值检查 (L182-184) ✓
  │      else:
  │        RTEnqueueInternalCmd(CMDTHREAD_CHAN_RESCAN, &i, sizeof(UCHAR))
  │        ★ &i 是循环变量 i 的地址，rescan 完成后 i 值不可预测
  └─ 切换到 20M 后调用 QBSS_LoadAlarmResume
```

---

## 3. 异常记录

### ANOMALY-01：`archSetChBusyStat` 未注册 + 返回值未检查

| 字段 | 值 |
|------|-----|
| 位置 | `ap_qload.c:301` 调用 `AsicSetChBusyStat` → `cmm_asic.c:505-508` |
| 异常类型 | 函数指针未注册 + 返回值未检查 |
| 终点状态 | `mt7992_archOp_init` (mt7992.c:13348-13428) 未对 `archSetChBusyStat` 赋值，保持 NULL |
| 证据 | `mt7992.c` L13348-13428 全表扫描，无 `archSetChBusyStat` 赋值语句 |
| 业务影响 | `AsicSetChBusyStat` 走 `AsicNotSupportFunc` 返回 FALSE，但返回值被丢弃。`FlgQloadEnable` 仍被置 TRUE。如果硬件需要此接口来启动忙时间计数，那么 `OneSecMibBucket.ChannelBusyTime` 始终保持 0，QBSS Load IE 的 `ChanUtil` 永远为 0，信道繁忙告警永不触发。 |

### ANOMALY-02：`QBSS_LoadAlarm` 条件编译结构脆弱

| 字段 | 值 |
|------|-----|
| 位置 | `ap_qload.c:L114-L230` —— `#ifdef DOT11_N_SUPPORT` / `#ifdef DOT11N_DRAFT3` 嵌套 |
| 异常类型 | 条件编译路径未覆盖 |
| 终点状态 | 宏定义位于 `include/rtmp.h`（DOT11_N_SUPPORT 在配置中使能） |
| 业务影响 | 当 `DOT11_N_SUPPORT` 使能但 `DOT11N_DRAFT3` **未**使能时：变量 `i`（L122）和 `for` 循环（L137）被跳过，但 else 分支（L222-228）引用了 `&i`（L227），且存在孤立的 `}`（L229），导致**编译错误**。实际产品配置中两者同时使能所以不触发，但代码结构不符合防御性编程原则。 |

### ANOMALY-03：wdev NULL 检查是死检查

| 字段 | 值 |
|------|-----|
| 位置 | `ap_qload.c:L673-681` |
| 异常类型 | 逻辑错误 — 条件永远成立 |
| 终点状态 | `wdev = &pAd->ApCfg.MBSSID[BssIdx].wdev` 取结构体成员地址，不可能为 NULL |
| 业务影响 | `wdev != NULL` 检查无效，真正的检查是 `wdev->pHObj != NULL`。日志 `"wdev is NULL"` 描述不准确，实际 NULL 的是 `pHObj` 而非 `wdev`。误导排查方向。 |

### ANOMALY-04：`hc_radio_query_by_wdev` 失败导致主信道统计被跳过

| 字段 | 值 |
|------|-----|
| 位置 | `ap_qload.c:L716-717` |
| 异常类型 | 提前返回导致下游代码不可达 |
| 终点状态 | `hc_radio_query_by_wdev` → `HcIsRadioAcq(wdev)` + `ctrl->hdev_ops->radio_info()` |
| 业务影响 | 在 `DOT11_N_SUPPORT` 使能时，如果 `HcIsRadioAcq` 返回 FALSE（wdev 未准备好、radio 关闭），或 `radio_info` 函数指针为空/执行失败，函数直接 `return`，主信道统计（L767-880）**完全不执行**。这导致 `QloadChanUtilTotal` 无法累计，信道利用率为 0。 |

### ANOMALY-05：`MakeQBSSLoadIe` 中 IE 追加的条件顺序

| 字段 | 值 |
|------|-----|
| 位置 | `ap_qload.c:L508-514` |
| 异常类型 | 逻辑冗余 |
| 终点状态 | `hc_get_qload_by_wdev(wdev)` → 若 wdev 无 radio 则返回 NULL |
| 业务影响 | L508 检查 `pQloadCtrl && FlgQloadEnable` 可以防 NULL，但若 `FlgQloadEnable` 为 TRUE 而硬件统计实际未生效（见 ANOMALY-01），则 `ChanUtil=0` 的 IE 被追加到 Beacon，向 STA 汇报 0% 利用率。不构成功能性崩溃，但影响客户端漫游决策质量。 |

### ANOMALY-06：`Set_QloadAlarmTimeThreshold_Proc` 无范围校验

| 字段 | 值 |
|------|-----|
| 位置 | `ap_qload.c:L1015-1025` |
| 异常类型 | 输入验证缺失 |
| 终点状态 | `os_str_tol` 返回 `LONG`，强转为 `UCHAR` |
| 业务影响 | 用户可通过 `iwpriv` 设置任意大值（>255），被静默截断为低 8 位。例如设置 `256` 实际变成 `0`，导致告警功能被意外禁用。阈值也不能为负（UCHAR），但 os_str_tol 解析负号返回负数，强制转换后变成大正数，阈值可能意外不可达。 |

### ANOMALY-07：`QBSS_LoadUpdate` 读写 `QLOAD_CTRL` 无并发保护

| 字段 | 值 |
|------|-----|
| 位置 | `ap_qload.c:L646-L881` 全部字段读写 |
| 异常类型 | 无锁并发写共享数据 |
| 终点状态 | `QLOAD_CTRL` 通过 `HcGetQloadCtrl` 获取（全局唯一实例） |
| 业务影响 | `QLOAD_CTRL` 被以下执行路径并发访问：(1) 周期性 `update_ap_qload_to_bcn` (beacon timer)；(2) `iwpriv` 命令处理（`Set_QloadAlarmTimeThreshold_Proc` 等）。两个路径同时读写 `QloadAlarmBusyTimeThreshold`、`FlgQloadAlarm`、`QloadAlarmDuration` 等字段，造成数据竞争。典型场景：用户调阈值时刚好触发告警判定，可能读到中间态阈值导致错误触发或漏触发。 |

### ANOMALY-08：`Set_QloadAlarmNumThreshold_Proc` 修改 `QloadAlarmBusyNumThreshold` 但不重置累计计数

| 字段 | 值 |
|------|-----|
| 位置 | `ap_qload.c:L1043-1051` vs `QBSS_LoadAlarmReset` (L341-353) |
| 异常类型 | 操作不一致 |
| 终点状态 | 比较 `Set_QloadAlarmTimeThreshold_Proc`（L1021 调用 Reset）和 `Set_QloadAlarmNumThreshold_Proc`（不调用 Reset） |
| 业务影响 | 修改时间阈值时调用 `QBSS_LoadAlarmReset` 清空 `QloadAlarmBusyNum` 累计计数，但修改次数阈值时不调用。如果用户先调时间阈值再调次数阈值，累计计数不清零，可能导致告警条件在预期时机之外触发。 |

### ANOMALY-09：信道利用率计算中的截断和除数风险

| 字段 | 值 |
|------|-----|
| 位置 | `ap_qload.c:L798-L821` |
| 异常类型 | 整数运算隐患 |
| 终点状态 | `ChanUtilNu = pQloadCtrl->QloadChanUtilTotal * 255` (UINT32 × 255) |
| 业务影响 | `QloadChanUtilTotal` 是 UINT32，乘以 255 后最大约 1.09e12，在 UINT32 范围内（4.29e9）**会溢出**。但典型忙时间值（每周期 < 1ms）在 5 个周期内累计不超过 5ms，纳秒不适用——实际是微秒值，5 个 100ms 周期最多 500ms = 500000us，乘以 255 = 127,500,000，不溢出。但在 BeaconPeriod 大（如 1000ms）且 `QloadChanUtilBeaconInt` 大时存在理论溢出风险。 |

### ANOMALY-10：`QBSS_LoadInit` 多 BSS 共享 `QLOAD_CTRL` 实例，初始化顺序敏感

| 字段 | 值 |
|------|-----|
| 位置 | `ap_qload.c:L284-322`，`HcGetQloadCtrlByRf` → `hdev_ctrl.c:1244` |
| 异常类型 | 共享状态隐含依赖 |
| 终点状态 | `HcGetQloadCtrlByRf` 按 `rf_band_cap & RfIC` 条件返回同一实例 |
| 业务影响 | 所有频段共享同一个 `PhyCtrl.QloadCtrl`。`FlgQloadEnable` 在第一个满足条件的 BSS 被置 TRUE 后，后续 BSS 跳过（L293-294）。`AsicSetChBusyStat` 只在第一个 BSS 调用一次。`QloadChanUtilBeaconInt` 被第一个 BSS 的频段配置覆盖。如果后续 BSS 有不同配置预期，此共享模型会产生行为偏差。 |

---

## 4. 终点分类汇总

| 终点类型 | 数量 | 确认状态 |
|---------|------|---------|
| A - 同文件内部函数 | 5 | 全部确认 ✓ |
| B - hw_ctrl 模块 | 8 | HcGetQloadCtrl/HcGetQloadCtrlByRf/hc_get_qload_by_wdev 等均正确实现 |
| C - 跨模块调用 | ~15 | `UpdateBeaconHandler`（bcn.c:1556）✓ / `RTEnqueueInternalCmd` ✓ |
| D - 宏/条件编译 | ~12 | 需关注 DOT11_N_SUPPORT/DOT11N_DRAFT3 组合条件 |
| E - 函数指针 | 3 | `archSetChBusyStat`=NULL ★ / `radio_info`=已注册 ✓ / `radio_state`=已注册 ✓ |
| F - 内核 API | 4 | `jiffies`(NdisGetSystemUpTime) → `OS_HZ`=HZ 在 Linux ✓ |

---

## 5. 问题优先级排序

| 优先级 | 编号 | 摘要 | 修复方向 |
|--------|------|------|---------|
| **P0** | ANOMALY-01 | `archSetChBusyStat` NULL → 硬件忙时间监控可能未生效 | 检查 MT7992 是否需要此接口：若不需要则删除调用，若需要则实现注册 |
| **P1** | ANOMALY-02 | 条件编译组合产生编译错误 | 重构 `#ifdef` 嵌套结构，或增加编译时断言 |
| **P1** | ANOMALY-04 | `hc_radio_query_by_wdev` 失败导致全路径返回 | 将主信道统计移到 `DOT11_N_SUPPORT` 块之外确保可达 |
| **P2** | ANOMALY-03 | NULL 检查为死代码 | 修正为 `pHObj != NULL`，调整日志信息 |
| **P2** | ANOMALY-07 | 无锁并发访问共享数据 | 增加 spinlock 保护或使用 READ_ONCE/WRITE_ONCE |
| **P3** | ANOMALY-06/08 | 输入验证缺失 / 操作不一致 | 增加范围校验，统一 Reset 调用策略 |
| **P3** | ANOMALY-09/10 | 整数溢出风险 / 共享实例依赖 | 文档化约束，或改用每频段独立的 QLOAD_CTRL |

---

## 6. 参考文档对应

| 文档引用 | 对应位置 | 一致性 |
|---------|---------|--------|
| `docs/03-知识文档使用指南.md` §2.11 | `0511-AP模块深度.md` §2.11 | `QBSS_LoadUpdate` 从 `MIB_CNT_CCA_NAV_TX_TIME`/`MIB_CNT_P_CCA_TIME` 读取——实测代码读的是 `OneSecMibBucket`（由 MLME 1秒定时器从 MsMibBucket 累积），不直接读寄存器。文档描述的是原理层，代码有间接层。**不影响功能理解**。 |
| `0511-AP模块深度.md` §2.11 | 告警条件与响应 | 告警条件 "连续 N 次超过阈值" ✓（L847-848）；40→20 切换 ✓（L215）；20M→信道重扫 ✓（L227） |
| `0508-HwCtrl硬件控制深度.md` §1 | hw_ctrl 命令队列 | `archSetChBusyStat` 虽为函数指针但未注册，符合文档所述 "部分 arch_ops 字段可为 NULL 由 caller 自行判断" 的设计模式 |

---

## 7. 结论

本文件核心逻辑清晰，数据流为：硬件寄存器 → `MsMibBucket`（500ms 读取）→ `OneSecMibBucket`（1s 聚合）→ `QLOAD_CTRL`（Beacon 周期累计）→ `QBSS_LoadElementAppend`（IE 输出）。终点追踪确认所有外部调用均有对应实现。

**最严重问题（ANOMALY-01）**：`archSetChBusyStat` 在 MT7992 的 arch_ops 初始化中未赋值，保持 NULL。`AsicSetChBusyStat(pAd, TRUE)` 走 `AsicNotSupportFunc` 返回 FALSE，返回值被调用方忽略。如果 MT7992 硬件需要此函数来启动空闲/忙时间计数，则 `OneSecMibBucket.ChannelBusyTime` 始终为 0，导致 QBSS Load IE 的 `ChanUtil=0`，信道繁忙告警永不触发。如果硬件默认计数，则此问题不影响功能——需硬件文档或实测确认。

**次严重问题（ANOMALY-02）**：`QBSS_LoadAlarm` 的条件编译嵌套在 `DOT11_N_SUPPORT` 使能而 `DOT11N_DRAFT3` 未使能时会导致编译错误。实际产品配置两者同时使能，但在 audit/静态分析场景应被标记。

**结构性问题（ANOMALY-07）**：`QLOAD_CTRL` 无锁设计在 `iwpriv` 和 Beacon 定时器并发访问时存在数据竞争，属于驱动中常见的"假定单线程执行"模式，虽在嵌入式实时系统中通常不会触发（Beacon 定时器和 iwpriv 处理在相同上下文），但不是安全的并发模型。
