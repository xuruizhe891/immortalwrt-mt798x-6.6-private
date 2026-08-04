# ap_qload.c 全面依赖穿行分析

> **文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c` (1055行)
> **编译门**: `#ifdef AP_QLOAD_SUPPORT` → `#endif /* AP_QLOAD_SUPPORT */`
> **HEAD**: ab83f21289
> **日期**: 2026-07-12

---

## 总结论

`ap_qload.c` 实现 802.11e QBSS Load 元素（Beacon/Probe Response 中的信道利用率通告），以及基于信道忙时阈值的告警/回退机制（缩带宽、切信道）。核心数据流：

```
硬件寄存器 → [AsicGetChBusyCnt / MIB Bucket] → OneSecMibBucket
  → QBSS_LoadUpdate() 计算利用率 → QLOAD_CTRL 结构体
  → MakeQBSSLoadIe() / QBSS_LoadElementAppend() 写入 Beacon
```

**关键结论**: 该文件实现的是 IEEE 802.11e-2005 Annex D 规定的 QBSS Load 元素填充。所有硬件交互通过 `_RTMP_ARCH_OP` 函数指针表完成——该表在源码中**从未赋值**，由预编译目标文件（`dl/mt798*-obj.tar.xz`）在链接时填充。没有硬件手册的情况下，`archSetChBusyStat`、`update_raw_counters`、`archGetChBusyCnt` 等指针指向的具体寄存器操作不可验证。

---

## 业务分析

### 文件做什么

1. **初始化** (`QBSS_LoadInit`, 行278): 遍历所有 BSS，检查 WMM 或 802.11k RRM 是否启用。找到第一个启用的 BSS 后，通过 `HcGetQloadCtrlByRf()` 获取 `QLOAD_CTRL`，使能信道忙统计，设置 Beacon Interval 系数（硬编码为 5，而非 IEEE 推荐的 50），清零累积值。

2. **信道利用率计算** (`QBSS_LoadUpdate`, 行646): 每秒（或每个 TBTT/BeaconInterval）被调用一次：
   - 从 `pAd->OneSecMibBucket.ChannelBusyTimeCcaNavTx` 读取硬件累积的忙时（μs）
   - 累积到 `QloadChanUtilTotalCcaNavTx`
   - 每 `QloadChanUtilBeaconInt` 次计算一次利用率：`(total * 255) / (beaconInt * 1000000)`，结果范围 0~255
   
3. **Beacon 填充** (`MakeQBSSLoadIe`, 行495; `QBSS_LoadElementAppend`, 行570): 在 Beacon/Probe Response 帧中追加 `Element ID=11, Length=5` 的 QBSS Load 元素，包含 StationCount、ChanUtil、AvalAdmCap。

4. **告警机制** (`QLOAD_FUNC_BUSY_TIME_ALARM` 条件编译):
   - `QBSS_LoadAlarm` (行114): 忙时连续超限 → 缩带宽到 20MHz 或切信道
   - `QBSS_LoadAlarmBusyTimeThresholdReset` (行249): 重新计算阈值
   - 阈值通过 `iwpriv ra0 set qloadalarmtimethres=90` 设置

5. **调试接口** (`Show_QoSLoad_Proc`, `Set_QloadClr_Proc`, `Set_QloadAlarmTimeThreshold_Proc`, `Set_QloadAlarmNumThreshold_Proc`): 通过 `/proc` 或 `iwpriv` 命令查询/清除忙时统计、设置告警参数。

### 运行时调用链

```
AP启动 → ap.c:546 QBSS_LoadInit(pAd)
         → AsicSetChBusyStat()          [通过 archSetChBusyStat 函数指针→二进制有源码]
         → 设置 QloadChanUtilBeaconInt=5

每秒 MlmePeriodicExec:
  → mlme.c:2469 update_ap_qload_to_bcn(pAd)
      → NdisGetSystemUpTime()          [Linux: jiffies]
      → QBSS_LoadUpdate(pAd, UpTime)
          → hc_radio_query_by_wdev()   [→ hwifi_radio_info → mac_phy 结构体]
          → 读 OneSecMibBucket.ChannelBusyTimeCcaNavTx [由 update_raw_counters 填充→二进制有源码]
          → 计算忙时利用率
          → 条件触发 QBSS_LoadAlarm()
              → wlan_operate_set_ht_bw()  [缩带宽]
              → RTEnqueueInternalCmd(CMDTHREAD_CHAN_RESCAN)  [切信道]

Beacon 构建:
  → MakeQBSSLoadIe()
      → hc_get_qload_by_wdev()  → QLOAD_CTRL
      → QBSS_LoadElementAppend()
          → le2cpu16 SWAP16
          → MakeOutgoingFrame() → 序列化
```

### 依赖关系拓扑

```
ap_qload.c 依赖:
  ├── 硬件抽象层 (闭源二进制)
  │   ├── _RTMP_ARCH_OP.archSetChBusyStat   → dl/obj 中闭源
  │   ├── _RTMP_ARCH_OP.update_raw_counters  → dl/obj 中闭源 (填充 OneSecMibBucket)
  │   ├── _RTMP_ARCH_OP.archGetChBusyCnt     → dl/obj 中闭源
  │   └── hdev_ops->radio_info (hwifi_radio_info, 有源码)
  │
  ├── hdev_ctrl.c (有源码)
  │   ├── HcGetQloadCtrl()       → &HwResourceCfg.PhyCtrl.QloadCtrl
  │   ├── HcGetQloadCtrlByRf()   → 同, 但校验 rf_band_cap
  │   ├── hc_get_qload_by_wdev() → 同 (但校验 HcIsRadioAcq)
  │   ├── hc_radio_query_by_wdev()→ hdev_ops->radio_info (有源码)
  │   └── HcGetAutoChCtrl()      → &PhyCtrl.AutoChCtrl
  │
  ├── OS 抽象层
  │   ├── NdisGetSystemUpTime    → jiffies (Linux) / RtmpOsGetSystemUpTime
  │   ├── NdisZeroMemory         → memset
  │   ├── MlmeAllocateMemory     → os_alloc_mem
  │   ├── MlmeFreeMemory         → os_free_mem
  │   └── os_str_tol             → strtol 包装
  │
  ├── 管理帧处理 (有源码)
  │   ├── MgtMacHeaderInit       → 填充 802.11 管理帧头
  │   ├── MakeOutgoingFrame      → 序列化多个数据块到帧缓冲
  │   ├── MiniportMMRequest      → 发送管理帧
  │   ├── RTMPSendWirelessEvent  → iwevent 上报
  │   └── mac_entry_delete       → 删除 MAC 表项
  │
  ├── WLAN 配置 API (有源码)
  │   ├── wlan_operate_set_ht_bw, wlan_operate_get_ext_cha/ht_bw
  │   ├── wlan_config_get_ch_band
  │   ├── wmode_2_rfic           → PhyMode → RFIC 位掩码
  │   └── UpdateBeaconHandler    → 触发 Beacon 更新
  │
  └── 功能特性 (按条件编译)
      ├── SW_CONNECT_SUPPORT:     hc_is_sw_sta_enable, hc_is_sw_wcid
      ├── MAP_R2:                 wapp_handle_sta_disassoc
      ├── OCE_SUPPORT:           IS_OCE_ENABLE
      ├── ACS_CTCC_SUPPORT:      AUTO_CH_CTRL
      ├── DOT11K_RRM_SUPPORT:    IS_RRM_ENABLE
      └── CONFIG_HOTSPOT_R2:     QBSS_LoadElementAppend_HSTEST
```

---

## 异常记录

### E1. `archSetChBusyStat` 从未在源码中赋值 — 行301

| 属性 | 值 |
|---|---|
| 位置 | `ap_qload.c:301` → `cmm_asic.c:500-510` |
| 函数 | `AsicSetChBusyStat(pAd, TRUE)` |
| 异常 | `_RTMP_ARCH_OP` 结构体的 `archSetChBusyStat` 函数指针在全部源码中**没有任何赋值语句**。该结构体定义在 `cmm_asic.h:465`，成员在 `cmm_asic.h:524`。搜索整个 `mt_wifi7` 和 `mt_hwifi` 源码树无匹配项。 |
| 替代路径 | 函数指针为 NULL（结构体零初始化）→ `if (arch_ops->archSetChBusyStat)` 为假 → 调用 `AsicNotSupportFunc(pAd, __func__)` → 打印一条"not support"日志后返回 FALSE |
| 业务影响 | **大**。`QBSS_LoadInit` 调用此函数意图使能硬件信道忙统计。如果函数指针为 NULL，硬件统计未使能，`OneSecMibBucket.ChannelBusyTime*` 始终为 0，QBSS Load 元素的 ChanUtil 字段始终为 0。但对 Beacon 填充无崩溃风险（0 是一个合法值）。告警机制由于忙时为 0 永远不会触发。 |
| 下次需要查 | 提取 `dl/mt798*-obj.tar.xz` 中的目标文件，反汇编确认 `archSetChBusyStat` 是否在二进制中赋值。或者运行时通过 `/proc/kallsyms` 确认符号地址。 |

### E2. `update_raw_counters` 从未在源码中赋值 — 间接 (hw_ctrl.c:351 → cmm_asic.c:1363)

| 属性 | 值 |
|---|---|
| 位置 | `hw_ctrl.c:351` → `cmm_asic.c:1363-1371` |
| 函数 | `asic_update_raw_counters()` → `arch_ops->update_raw_counters` |
| 异常 | 同 E1，`_RTMP_ARCH_OP.update_raw_counters` 在整个源码树中没有任何赋值点。 |
| 替代路径 | NULL → `AsicNotSupportFunc` |
| 业务影响 | **致命**。`OneSecMibBucket.ChannelBusyTimeCcaNavTx` 由这个函数填充。如果它是空操作，忙时累积值永远是 0。整个 QBSS Load 的信道利用率计算失效。 |
| 下次需要查 | 同 E1，检查二进制目标文件。 |

### E3. `OneSecMibBucket.ChannelBusyTime*` 的来源不可追溯 — 行767-768

| 属性 | 值 |
|---|---|
| 位置 | `ap_qload.c:767-768` |
| 代码 | `BusyTime = pAd->OneSecMibBucket.ChannelBusyTime;` |
| 异常 | 该结构体字段仅在 `mlme.c:97-98` 和 `wapp.c:2235-2236` 被清零，在整个源码中**没有任何地方对它赋值**。更新必须通过 `asic_update_raw_counters` → `arch_ops->update_raw_counters`（二进制有源码）完成。 |
| 替代路径 | 无。字段值完全来自二进制闭源的在每个 1 秒周期内的硬件寄存器读取。 |
| 业务影响 | **致命**。若二进制闭源的实现正确则正常，否则整个模块输出的数据无意义。 |
| 下次需要查 | 同 E1。通过 JTAG 或硬件计数器寄存器直接读。 |

### E4. `archGetChBusyCnt` 从未在源码中赋值 — 行736注释

| 属性 | 值 |
|---|---|
| 位置 | `ap_qload.c:736`（注释掉的代码 `AsicGetChBusyCnt`） |
| 函数 | `AsicGetChBusyCnt(pAd, 0)` — 被注释，改用 `OneSecMibBucket` |
| 异常 | 该函数指针同样未在源码赋值。但代码已将其注释，改用 MIB Bucket。 |
| 替代路径 | 已替换为 `OneSecMibBucket` 路径。 |
| 业务影响 | 无（已不调用）。 |
| 下次需要查 | 无。 |

### E5. `hc_radio_query_by_wdev` 的 `wdev->pHObj` 可能为 NULL — 行673

| 属性 | 值 |
|---|---|
| 位置 | `ap_qload.c:671-676` |
| 代码 | 遍历 BSS 找 `wdev->pHObj != NULL` 的 wdev |
| 异常 | 如果所有 BSS 的 `pHObj` 都为 NULL（例如尚未完成接口初始化），`wdev` 保持 NULL，函数在第 678 行提前 return。 |
| 替代路径 | 提前 return → 本次调用不更新忙时统计。在 `update_ap_qload_to_bcn` 中，这导致 beacon 也不更新。 |
| 业务影响 | **中等**。启动初期或接口 down 后，忙时统计暂停。重启后会恢复。不导致崩溃。 |
| 下次需要查 | 确认 `pHObj` 在 `ApStartUp` 完成时被设置。 |

### E6. `pQloadCtrl` 在 `update_ap_qload_to_bcn` 中未做 NULL 检查 — 行603-606

| 属性 | 值 |
|---|---|
| 位置 | `ap_qload.c:603-606` |
| 代码 | `pQloadCtrl = HcGetQloadCtrl(pAd);` → 直接使用 |
| 异常 | `HcGetQloadCtrl` 返回的是 `&pHwResource->PhyCtrl.QloadCtrl` 的地址（非堆分配），理论上不会为 NULL。但如果 `pAd->hdev_ctrl` 为 NULL，访问 `ctrl->HwResourceCfg` 是解引用 NULL 指针。 |
| 替代路径 | 不检查。在 `QBSS_LoadUpdate` 中有 `if (!pQloadCtrl) return;` 的检查。 |
| 业务影响 | **极低**。`hdev_ctrl` 在适配器初始化时分配，正常运行时不会为 NULL。 |
| 下次需要查 | 无。 |

### E7. `MlmeAllocateMemory` 失败后的静默 `continue` — 行182-188

| 属性 | 值 |
|---|---|
| 位置 | `ap_qload.c:180-188` (在 `QBSS_LoadAlarm` 中) |
| 代码 | `NStatus = MlmeAllocateMemory(pAd, &pOutBuffer); if (NStatus != NDIS_STATUS_SUCCESS) { ... continue; }` |
| 异常 | 内存分配失败时只是打印一条调试日志并 `continue`，跳过该 STA 的去关联。没有 `NdisReleaseSpinLock`（已注释）。 |
| 替代路径 | 跳过当前 STA 继续处理下一个。 |
| 业务影响 | **低**。告警场景下，个别 STA 未被去关联可能导致其继续使用 40MHz 带宽，但告警本身已尝试缩带宽。 |
| 下次需要查 | 检查 `MlmeAllocateMemory` 在内存压力下的行为。 |

### E8. `hwifi_radio_info` 返回值未检查 — 行716-717

| 属性 | 值 |
|---|---|
| 位置 | `ap_qload.c:716` |
| 代码 | `if (hc_radio_query_by_wdev(wdev, &oper) != HC_STATUS_OK) return;` |
| 异常 | 此处 `return` 是正确的检查。但 `hwifi_radio_info` 内部使用了 RCU（`mt_rcu_read_lock` / `rcu_dereference`），如果在 RCU 关键区中 `mac_bss` 或 `mac_phy` 被并发释放，行为未定义。 |
| 替代路径 | RCU 保护，但对 `mac_phy` 字段的读取没有 `READ_ONCE`。 |
| 业务影响 | **低**（竞态条件概率低）。 |
| 下次需要查 | 确认 `mac_phy` 生命周期管理。 |

### E9. `pAd->ScanCtrl.state` 的并发竞争 — 行723

| 属性 | 值 |
|---|---|
| 位置 | `ap_qload.c:723` |
| 代码 | `&& (pAd->ScanCtrl.state == OFFCHANNEL_SCAN_INVALID)` |
| 异常 | 该读取没有加锁保护，如果另一个线程（扫描线程）同时修改 `ScanCtrl.state`，读到不一致的值。 |
| 替代路径 | 仅在 `OFFCHANNEL_SCAN_FEATURE` 编译时存在此检查。扫描状态判断只是一个优化（跳过二次信道忙检测），不影响正确性。 |
| 业务影响 | **极低**。仅影响二次信道采样时机。 |
| 下次需要查 | 无。 |

### E10. `QBSS_LoadElementAppend_HSTEST` 的条件编译逻辑 — 行509-514

| 属性 | 值 |
|---|---|
| 位置 | `ap_qload.c:509-514` |
| 代码 | `if (pMbss->HotSpotCtrl.QLoadTestEnable == 1) ... else if (pMbss->HotSpotCtrl.QLoadTestEnable == 0) ...` |
| 异常 | 如果 `QLoadTestEnable` 既不是 1 也不是 0（例如未初始化），两个分支都不执行，QBSS Load 元素不追加到 Beacon。但实际枚举只有 0/1 两种值。 |
| 替代路径 | `else` 被省略，未覆盖的默认值导致元素不追加。 |
| 业务影响 | **低**。正常初始化应为 0。 |
| 下次需要查 | 确认 `QLoadTestEnable` 的初始化值。 |

### E11. `QloadChanUtilBeaconInt=5` 偏离 IEEE 建议值 — 行299

| 属性 | 值 |
|---|---|
| 位置 | `ap_qload.c:299` |
| 代码 | `pQloadCtrl->QloadChanUtilBeaconInt = 5;` (注释掉的默认值为 50) |
| 异常 | IEEE 802.11e-2005 Annex D 建议的 `dot11ChannelUtilizationBeaconIntervals` 默认值为 50（即每 50 个 Beacon Interval 计算一次利用率）。MediaTek 硬编码为 5，意味着每 5 个 Beacon Interval（约 0.5 秒 @100ms TBTT）就计算一次，计算更频繁但统计窗口更小。 |
| 替代路径 | 硬编码，不提供运行时修改接口。 |
| 业务影响 | **低**。只是统计窗口长度差异，不影响正确性。但频度更高可能使 ChanUtil 值波动更大。 |
| 下次需要查 | 无。 |

### E12. `QBSS_LoadAlarm` 中 `i` 作为参数传递有类型不匹配 — 行227

| 属性 | 值 |
|---|---|
| 位置 | `ap_qload.c:227` |
| 代码 | `RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, (VOID *)&i, sizeof(UCHAR));` |
| 异常 | `i` 声明为 `UCHAR`（行122），但 `sizeof(UCHAR)` 是 1 字节。变量 `i` 在 `for` 循环中控制 BSS 索引，值范围为 `0 ~ MAX_BEACON_NUM-1`（通常 8 或 16）。传递 BSS 索引去切信道——但切信道命令不需要 BSS 索引（应该用 `band_idx`），此处传递的值可能被接收方忽略或误解。 |
| 替代路径 | `CMDTHREAD_CHAN_RESCAN` 的 handler 可能忽略这个 buffer。需要查 handler 实现确认。 |
| 业务影响 | **中等**。如果 handler 用传递的 buffer 作为 band_idx 而非 BSS 索引，会切到错误的频段。 |
| 下次需要查 | 追踪 `CMDTHREAD_CHAN_RESCAN` 的处理函数。 |

---

## 条件编译标注

| 宏 | 定义位置 | 在 ap_qload.c 中的作用 | 默认状态 |
|---|---|---|---|
| `AP_QLOAD_SUPPORT` | Kconfig / Makefile | 编译整个文件的门控 | 随 AP 配置启用 |
| `QLOAD_FUNC_BUSY_TIME_STATS` | `rtmp.h:5449` | 忙时统计数组 `QloadBusyCountPri/Sec` | 总是定义（位于 struct 内） |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | `rtmp.h:5453` | 告警机制（缩带宽/切信道） | 总是定义（位于 struct 内） |
| `DOT11_N_SUPPORT` | Kconfig | HT 相关操作（ext_cha, ht_bw） | 通常启用 |
| `DOT11N_DRAFT3` | Kconfig | 包围告警中操作带宽的代码 | 取决于配置 |
| `SW_CONNECT_SUPPORT` | Kconfig | 软件 STA/软件 WCID 检查 | 取决于配置 |
| `CONFIG_HOTSPOT_R2` | Kconfig | Hotspot 2.0 R2 测试模式 | 取决于配置 |
| `DOT11K_RRM_SUPPORT` | Kconfig | 802.11k RRM 作为 QBSS 初始化条件之一 | 取决于配置 |
| `MAP_R2` | Kconfig | WAPP STA 去关联通知 | 取决于配置 |
| `OCE_SUPPORT` | Kconfig | OCE（Optimized Connectivity Experience） | 取决于配置 |
| `OFFCHANNEL_SCAN_FEATURE` | Kconfig | 扫描状态检查 | 取决于配置 |
| `ACS_CTCC_SUPPORT` | Kconfig | 自动信道选择 | 取决于配置 |
| `MT_MAC` | Kconfig | arch_ops 函数指针使用的保护宏 | 通常启用 |

---

## 附录 A: 函数清单

### 文件内部函数

| 函数 | 行号 | 可见性 | 说明 |
|---|---|---|---|
| `QBSS_LoadAlarmSuspend` | 77 (声明) / 395 | static | 挂起告警 |
| `QBSS_LoadAlarm` | 82 (声明) / 114 | static, `QLOAD_FUNC_BUSY_TIME_ALARM` | 处理告警：缩带宽/切信道 |
| `QBSS_LoadAlarmBusyTimeThresholdReset` | 84 (声明) / 249 | static, `QLOAD_FUNC_BUSY_TIME_ALARM` | 重新计算忙时阈值 |
| `QBSS_LoadInit` | 278 | 全局 | 初始化 QBSS Load 统计 |
| `QBSS_LoadAlarmReset` | 341 | 全局 | 重置告警状态 |
| `QBSS_LoadAlarmResume` | 370 | 全局 | 恢复告警 |
| `QBSS_LoadBusyTimeGet` | 420 | 全局 | 获取平均忙时 |
| `QBSS_LoadIsAlarmIssued` | 448 | 全局 | 检查并清除告警标志 |
| `QBSS_LoadIsBusyTimeAccepted` | 478 | 全局 | 检查忙时是否可接受 |
| `MakeQBSSLoadIe` | 495 | 全局 | 在 Beacon 中追加 QBSS Load IE |
| `QBSS_LoadElementAppend_HSTEST` | 521 | 全局, `CONFIG_HOTSPOT_R2` | Hotspot 测试模式 IE 追加 |
| `QBSS_LoadElementAppend` | 570 | 全局 | QBSS Load IE 追加 |
| `update_ap_qload_to_bcn` | 597 | 全局 | 更新 QBSS Load 并触发 Beacon 更新 |
| `QBSS_LoadUpdate` | 646 | 全局 | 核心：更新信道利用率 |
| `QBSS_LoadStatusClear` | 898 | 全局 | 清零 QLoad 状态 |
| `Show_QoSLoad_Proc` | 934 | 全局 | 显示忙时统计 |
| `Set_QloadClr_Proc` | 985 | 全局 | 清零忙时统计 |
| `Set_QloadAlarmTimeThreshold_Proc` | 1015 | 全局 | 设置告警时间阈值 |
| `Set_QloadAlarmNumThreshold_Proc` | 1043 | 全局 | 设置告警次数阈值 |

### 外部函数（按依赖类别）

外部函数已在上文"依赖关系拓扑"中按类别列出，此处不重复节。

---

## 附录 B: 调用链终点状态表

| 入口函数 | 调用 | 文件:行号 | 终点类型 | 结论 |
|---|---|---|---|---|
| `QBSS_LoadInit` | `HcGetQloadCtrlByRf` | `hdev_ctrl.c:1239` | [正确] 源码可追 | 返回 `&PhyCtrl.QloadCtrl` |
| `QBSS_LoadInit` | `AsicSetChBusyStat` | `cmm_asic.c:500` | [红] 二进制有源码 | `archSetChBusyStat` 函数指针未在源码赋值 |
| `QBSS_LoadInit` | `wmode_2_rfic` | `cmm_cfg.c:589` | [正确] 源码可追 | PhyMode → RFIC 位掩码 |
| `QBSS_LoadUpdate` | `HcGetQloadCtrl` | `hdev_ctrl.c:1274` | [正确] 源码可追 | 返回 `&PhyCtrl.QloadCtrl` |
| `QBSS_LoadUpdate` | `HcGetAutoChCtrl` | `hdev_ctrl.c:1286` | [正确] 源码可追 | 返回 `&PhyCtrl.AutoChCtrl` |
| `QBSS_LoadUpdate` | `hc_radio_query_by_wdev` | `hdev_ctrl.c:424` | [正确] 源码可追 | → `hwifi_radio_info` (`hwifi_main.c:900`) |
| `QBSS_LoadUpdate` | `NdisGetSystemUpTime` | `rt_linux.h:623` | [正确] 源码可追 | → `jiffies` |
| `QBSS_LoadUpdate` | `OneSecMibBucket.ChannelBusyTime` | 字段定义 `rtmp.h:1053` | [红] 二进制有源码 | 被 `update_raw_counters` 填充，该函数指针未在源码赋值 |
| `QBSS_LoadUpdate` | `scan_in_run_state` | `fsm_sync.c` | [正确] 源码可追 | 扫描状态机查询 |
| `QBSS_LoadUpdate` | `UpdateBeaconHandler` | `bcn.c` | [正确] 源码可追 | Beacon 更新 |
| `QBSS_LoadAlarm` | `HcGetQloadCtrl` | `hdev_ctrl.c:1274` | [正确] 源码可追 | 同上 |
| `QBSS_LoadAlarm` | `wlan_operate_get_ext_cha` | `be_export.h:325` | [正确] 源码可追 | HT 扩展信道查询 |
| `QBSS_LoadAlarm` | `wlan_operate_get_ht_bw` | `be_export.h:325` | [正确] 源码可追 | HT 带宽查询 |
| `QBSS_LoadAlarm` | `wlan_config_get_ch_band` | `config_export.h:251` | [正确] 源码可追 | 频段查询 |
| `QBSS_LoadAlarm` | `entry_get` | `mgmt_entrytb.h:1068` | [正确] 源码可追 | MAC 表项内联函数 |
| `QBSS_LoadAlarm` | `RTMPSendWirelessEvent` | `rtmp_def.h:2581` | [正确] 源码可追 | → `RtmpOsSendWirelessEvent` |
| `QBSS_LoadAlarm` | `MlmeAllocateMemory` | `rt_linux.h:518` | [正确] 源码可追 | → `os_alloc_mem` |
| `QBSS_LoadAlarm` | `MgtMacHeaderInit` | `rtmp.h:9044` | [正确] 源码可追 | 802.11 管理帧头填充 |
| `QBSS_LoadAlarm` | `MakeOutgoingFrame` | `rtmp.h:9869` | [正确] 源码可追 | 帧序列化 |
| `QBSS_LoadAlarm` | `MiniportMMRequest` | `rtmp.h:8966` | [红] 追不动 | 硬件管理帧发送，内部调用 HIF |
| `QBSS_LoadAlarm` | `mac_entry_delete` | `rtmp.h:12684` | [正确] 源码可追 | MAC 表项删除 |
| `QBSS_LoadAlarm` | `wlan_operate_set_ht_bw` | `be_export.h:325` | [正确] 源码可追 | HT 带宽设置 |
| `QBSS_LoadAlarm` | `RTEnqueueInternalCmd` | `rtmp.h:12337` | [正确] 源码可追 | 内部命令队列 |
| `QBSS_LoadAlarm` | `wapp_handle_sta_disassoc` | `wapp.h:230` | [正确] 源码可追 | WAPP STA 去关联通知 |
| `MakeQBSSLoadIe` | `hc_get_qload_by_wdev` | `hdev_ctrl.c:1253` | [正确] 源码可追 | → `&PhyCtrl.QloadCtrl` |
| `MakeQBSSLoadIe` | `QBSS_LoadElementAppend` | 同文件:570 | [正确] 同文件 | IE 填充 |
| `MakeQBSSLoadIe` | `MakeOutgoingFrame` | `rtmp.h:9869` | [正确] 源码可追 | 帧序列化 |
| `update_ap_qload_to_bcn` | `NdisGetSystemUpTime` | `rt_linux.h:623` | [正确] 源码可追 | → `jiffies` |
| `update_ap_qload_to_bcn` | `UpdateBeaconHandler` | `bcn.h:188` | [正确] 源码可追 | Beacon 更新触发 |
| `Set_QloadAlarmTimeThreshold_Proc` | `os_str_tol` | `mt_os_util.h:102` | [正确] 源码可追 | → `strtol` |
| `Set_QloadAlarmNumThreshold_Proc` | `os_str_tol` | `mt_os_util.h:102` | [正确] 源码可追 | → `strtol` |

---

## 附录 C: 搜索命令记录

以下命令均在项目根目录下执行。

```bash
# 1. 搜索 HcGetQloadCtrl 的引用文件和定义
grep -rn "HcGetQloadCtrl\b" package/mtk/drivers/mt_wifi7/src/mt_wifi/ --include="*.c" --include="*.h"
grep -rn "HcGetQloadCtrl\b" package/mtk/drivers/mt_hwifi/src/mt_wifi/ --include="*.c" --include="*.h"

# 2. 搜索 HcGetQloadCtrlByRf
grep -rn "HcGetQloadCtrlByRf\b" package/mtk/drivers/ --include="*.c" --include="*.h"

# 3. 搜索 hc_get_qload_by_wdev
grep -rn "hc_get_qload_by_wdev\b" package/mtk/drivers/ --include="*.c" --include="*.h"

# 4. 搜索 hc_radio_query_by_wdev 实现和声明
grep -rn "hc_radio_query_by_wdev\b" package/mtk/drivers/ --include="*.c" --include="*.h"

# 5. 搜索 AsicSetChBusyStat 实现
grep -rn "AsicSetChBusyStat\b" package/mtk/drivers/ --include="*.c" --include="*.h"

# 6. 搜索 NdisGetSystemUpTime 实现
grep -rn "NdisGetSystemUpTime\b" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/ --include="*.h"

# 7. 搜索 archSetChBusyStat 赋值
grep -rn "archSetChBusyStat" package/mtk/drivers/ --include="*.c" --include="*.h"

# 8. 搜索 QLOAD_CTRL 结构体定义
grep -rn "typedef struct _QLOAD_CTRL" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h

# 9. 搜索 ChannelBusyTime 赋值
grep -rn "ChannelBusyTime\s*=" package/mtk/drivers/mt_wifi7/src/mt_wifi/ --include="*.c"

# 10. 搜索 update_raw_counters 函数指针赋值
grep -rn "\.update_raw_counters\s*=" package/mtk/drivers/mt_wifi7/ --include="*.c"

# 11. 搜索 HwCtrlUpdateRawCounters handler
grep -rn "HwCtrlUpdateRawCounters\b" package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/

# 12. 搜索 asic_update_raw_counters
grep -rn "asic_update_raw_counters\b" package/mtk/drivers/mt_wifi7/src/mt_wifi/ --include="*.c" --include="*.h"

# 13. 搜索 hdev_ops 中 radio_info 的注册
grep -rn "\.radio_info\s*=" package/mtk/drivers/mt_wifi7/ --include="*.c"

# 14. 搜索 update_ap_qload_to_bcn 的调用者
grep -rn "update_ap_qload_to_bcn\b" package/mtk/drivers/mt_wifi7/src/mt_wifi/ --include="*.c"

# 15. 搜索 QBSS_LoadUpdate 的调用者
grep -rn "QBSS_LoadUpdate\b" package/mtk/drivers/mt_wifi7/src/mt_wifi/ --include="*.c"

# 16. 搜索 QBSS_LoadInit 的调用者
grep -rn "QBSS_LoadInit\b" package/mtk/drivers/mt_wifi7/src/mt_wifi/ --include="*.c"

# 17. 搜索 CMDTHREAD_CHAN_RESCAN
grep -rn "CMDTHREAD_CHAN_RESCAN\b" package/mtk/drivers/mt_wifi7/src/mt_wifi/include/ --include="*.h"

# 18. 预编译目标文件列表
ls -la dl/*obj*.tar.xz
```

---

## 末尾汇总 10 项

### 1. 调用链条数

14 条独立外部调用链，其中：
- **源码可追尽**: 10 条（`HcGetQloadCtrl`, `HcGetQloadCtrlByRf`, `hc_get_qload_by_wdev`, `hc_radio_query_by_wdev`, `HcGetAutoChCtrl`, `NdisGetSystemUpTime`, `entry_get`, `MgtMacHeaderInit`, `MakeOutgoingFrame`, `wmode_2_rfic` 等）
- **二进制/有源码**: 3 条（`AsicSetChBusyStat`→`archSetChBusyStat`, `asic_update_raw_counters`→`update_raw_counters`, `AsicGetChBusyCnt`→`archGetChBusyCnt`）
- **HIF 硬件边界**: 1 条（`MiniportMMRequest`——管理帧最终发送到硬件）

### 2. 涉及文件

| 文件 | 角色 |
|---|---|
| `ap/ap_qload.c` | 主分析文件 |
| `include/rtmp.h` | `QLOAD_CTRL` 结构体定义、函数声明 |
| `include/hdev_ctrl.h` | HC (Host Controller) API 声明 |
| `hw_ctrl/hdev_ctrl.c` | `HcGetQloadCtrl`, `hc_radio_query_by_wdev`, `HcGetAutoChCtrl` 等实现 |
| `hw_ctrl/cmm_asic.c` | `AsicSetChBusyStat`, `asic_update_raw_counters`（HAL 层包装） |
| `include/hw_ctrl/cmm_asic.h` | `_RTMP_ARCH_OP` 结构体定义（函数指针表） |
| `hw_ctrl/hwifi_main.c` | `hwifi_radio_info` 实现（`mac_phy` 频域信息读取） |
| `hw_ctrl/hw_ctrl.c` | `HwCtrlUpdateRawCounters` handler |
| `hw_ctrl/hw_ctrl_cmd.c` | `RTMP_UPDATE_RAW_COUNTER`（命令入队） |
| `common/mlme.c` | `MlmePeriodicExec` 中调用 `update_ap_qload_to_bcn` |
| `common/cmm_cfg.c` | `wmode_2_rfic` 实现 |
| `include/common/mgmt/mgmt_entrytb.h` | `entry_get` 内联函数 |
| `include/os/rt_linux.h` | `NdisGetSystemUpTime`（→ `jiffies`） |
| `include/bcn.h` | `UpdateBeaconHandler`, `BCN_REASON` 宏 |
| `include/common/mgmt/be_export.h` | `wlan_operate_set_ht_bw` 等声明 |
| `include/common/config_export.h` | `wlan_config_get_ch_band` 声明 |

### 3. 没有手册的边界

| 边界 | 原因 | 影响 |
|---|---|---|
| `_RTMP_ARCH_OP` 函数指针表 | 30+ 个函数指针，全部在预编译 `.o` 文件中初始化 | `archSetChBusyStat`, `update_raw_counters`, `archGetChBusyCnt` 等关键寄存器操作不可验证 |
| `OneSecMibBucket` 数据填充 | 数据来源是 `asic_update_raw_counters` 内部调用 `arch_ops->update_raw_counters` | 信道忙时值的原始寄存器地址、计算公式、单位都不确定 |
| `MiniportMMRequest` | 管理帧最终通过 HIF（Host Interface）写入硬件 DMA 描述符 | 发送路径上的硬件寄存器不可见 |
| `RTMP_IO_WRITE32` / `RTMP_IO_READ32` | Hardware IO 操作，寄存器地址和偏移依赖芯片手册 | 无法验证 `AsicSetChBusyStat` 写的是哪个寄存器 |

### 4. 条件编译位置

共 **18 处** 条件编译（含嵌套），见上表"条件编译标注"。关键点：
- `QLOAD_FUNC_BUSY_TIME_STATS` 和 `QLOAD_FUNC_BUSY_TIME_ALARM` 在 `_QLOAD_CTRL` 结构体内部定义（`rtmp.h:5449/5453`），不在 Kconfig 中——它们总是启用。
- `OFFCHANNEL_SCAN_FEATURE` 包围了扫描状态检查（`ap_qload.c:721-724`），如果禁用则始终检查二次信道忙时。
- `ACS_CTCC_SUPPORT` 包围了自动信道扫描状态机检查（行728-730）。

### 5. 函数指针注册位置

| 函数指针 | 注册方式 | 结论 |
|---|---|---|
| `hdev_ops->radio_info` | 源码注册 `hwifi_main.c:1742` | [正确] 可追 |
| `arch_ops->archSetChBusyStat` | **未在源码中注册** | [红] 预编译 `.o` 文件 |
| `arch_ops->update_raw_counters` | **未在源码中注册** | [红] 预编译 `.o` 文件 |
| `arch_ops->archGetChBusyCnt` | **未在源码中注册** | [红] 预编译 `.o` 文件 |
| `chip_ops->update_mib_bucket` | 未深入追踪 | 可能也在预编译文件中 |

`arch_ops` 是 `struct hdev_ctrl` 的成员（`hdev_basic.h:169`），结构体零初始化后，注册过程发生在芯片初始化流程中——MT7990/MT7992 的初始化函数（`mt7990.c`, `mt7992.c`）里有代码片段使用 `hc_get_arch_ops(ctrl)` 获取指针并赋值，但 `archSetChBusyStat` 的赋值未能搜到。

### 6. 返回值未检查

| 函数调用 | 位置 | 未检查的返回值 | 影响 |
|---|---|---|---|
| `AsicSetChBusyStat` | `ap_qload.c:301` | `INT` 返回值 | 如果硬件操作失败，调用者不知道。但 `FlgQloadEnable` 仍被设为 TRUE。 |
| `QBSS_LoadAlarmBusyTimeThresholdReset` | `ap_qload.c:351` | void 函数 | 无返回值 |
| `NdisGetSystemUpTime` | `ap_qload.c:605` | 无返回值（填充参数） | 正常 |
| `RTEnqueueInternalCmd` | `ap_qload.c:227` | `NDIS_STATUS` | 如果命令队列满导致入队失败，切信道请求丢失 |
| `MlmeFreeMemory` | `ap_qload.c:200` | void | 正常 |
| `MiniportMMRequest` | `ap_qload.c:199` | `NDIS_STATUS` | 如果去关联帧发送失败，STA 不会被踢 |
| `RTMPSendWirelessEvent` | `ap_qload.c:172` | void (宏) | 正常 |
| `mac_entry_delete` | `ap_qload.c:209` | void | 正常 |

### 7. 错误静默消耗

| 场景 | 错误处理 | 静默程度 |
|---|---|---|
| `MlmeAllocateMemory` 失败 | 打印一次调试日志 + `continue` | [警告] 仅 DBG_LVL_INFO 级别，生产环境可能不输出 |
| `AsicNotSupportFunc` (arch ops NULL) | 打印"not support" | [警告] 一次性警告，后续不再重复 |
| `hc_radio_query_by_wdev` 返回 FAIL | `return` 退出本次更新 | 🙊 完全静默（无日志） |
| `pQloadCtrl->FlgQloadEnable == 0` | `return` 不更新 | 🙊 完全静默 |
| `wdev == NULL` | 打印 DBG_LVL_ERROR 日志 | [警告] 有日志 |
| QBSS Load 计算结果为 0 | 直接写入 Beacon | 🙊 0 是合法值，不视为错误 |

### 8. 涉及模块

| 模块 | 交互方式 | 说明 |
|---|---|---|
| **MT798x HAL** (`_RTMP_ARCH_OP`) | 函数指针 | 硬件寄存器读写（信道忙统计、抓换信道等） |
| **MAC 层** (`mt7990.c`, `mt7992.c`) | 芯片初始化 | 仅在芯片初始化时获取 arch_ops |
| **Host Controller** (`hdev_ctrl.c`) | 直接函数调用 | 提供 QloadCtrl、AutoChCtrl、radio_info 等访问 |
| **Beacon 管理** (`bcn.c/bcn.h`) | `UpdateBeaconHandler` | 通知 Beacon 内容变更 |
| **MLME** (`mlme.c`) | 定时器回调 | 每秒触发 `update_ap_qload_to_bcn` |
| **扫描** (`scan.c`, `fsm_sync.c`) | `scan_in_run_state` | 判断是否在扫描中 |
| **自动信道选择** (`ap_autoChSel.c`) | `AUTO_CH_CTRL` | 通过 HcGetAutoChCtrl 访问 |
| **WAPP** (`wapp.c`) | `wapp_handle_sta_disassoc` | MAP R2 场景下的 STA 去关联通知 |
| **Hotspot** (`hotspot.c`) | `hotspot_update_ap_qload_to_bcn` | Hotspot 场景下独立调用 QBSS_LoadUpdate |
| **802.11k RRM** (`rrm.h`) | `IS_RRM_ENABLE` | 作为 QBSS 初始化条件之一 |
| **OCE** (`oce.c`) | `IS_OCE_ENABLE` | OCE 模式下利用率变化触发 Beacon 更新 |
| **cfg80211** (`cfg80211_ap.c`, `cfg80211drv.c`) | 间接 | 通过外部 IOCTL 访问 QBSS_LoadBusyTimeGet 等 |

### 9. 异常对比

| 异常编号 | 严重程度 | 可恢复性 | 触发条件 | 日志 |
|---|---|---|---|---|
| E1 `archSetChBusyStat=0` | 高 | 可恢复（数据为 0 不崩溃） | 始终（所有芯片） | `AsicNotSupportFunc` |
| E2 `update_raw_counters=0` | 致命 | 可恢复（数据为 0 不崩溃） | 始终 | `AsicNotSupportFunc` |
| E3 `OneSecMibBucket=0` | 致命 | 不可（无替代数据源） | 始终 | 无日志 |
| E5 `pHObj=NULL` | 中等 | 自动恢复（下一周期） | 启动时/接口 down | 无日志（仅 `wdev is NULL`） |
| E7 `MlmeAllocateMemory` 失败 | 低 | 跳过单个 STA | 内存压力 | DBG_LVL_INFO |
| E12 类型不匹配 | 中等 | 不确定 | 告警触发时 | 无日志 |

### 10. 并发分析

| 共享数据 | 保护机制 | 风险等级 |
|---|---|---|
| `pAd->OneSecMibBucket` | 无显式锁（定时器上下文独占） | 低——在 `MlmePeriodicExec` 定时器上下文和 `BCN_UPDATE_PRETBTT` 处理中访问，两者都可能涉及，可能有重入风险 |
| `pAd->ScanCtrl.state` | 无锁读取（行723） | 低——仅用于判断，不影响数据结构一致性 |
| `pAd->ApCfg.MBSSID[*].wdev` | RCU（在 `hwifi_radio_info` 中） | 中等——RCU 保护 BSS 对象，但 `mac_phy` 字段无 `READ_ONCE` |
| `pQloadCtrl` 各字段 | 无锁 | **中等**——`QBSS_LoadUpdate` 可能被 `update_ap_qload_to_bcn`（定时器）和 `hotspot_update_ap_qload_to_bcn`（不同上下文）同时调用。非原子累加 `QloadChanUtilTotal += BusyTime` 可能导致丢更新。累加后除以 `QloadChanUtilBeaconInt` 的除法在非保护的情况下可能读到不一致的中间值。 |
| `pQloadCtrl->FlgQloadAlarm` | 无锁 | 低——布尔值，读写原子性在大多数架构上安全 |

**关键并发隐患**: `QBSS_LoadUpdate` 同时被三个路径调用：
1. `update_ap_qload_to_bcn`（`MlmePeriodicExec` 定时器，每秒）
2. `hotspot_update_ap_qload_to_bcn`（`MlmePeriodicExec`，每 2 秒）
3. `BCN_UPDATE_PRETBTT` handler（`hw_ctrl.c:1033`，每个 TBTT，通常 100ms）

路径 1 和 3 都可能并发访问 `pQloadCtrl` 的累加计数器。特别是 `BCN_UPDATE_PRETBTT` 发生在每个 Beacon 间隔（100ms），而定时器周期也是 100ms 级别——这两个可能在不同 CPU 核心上同时执行。
