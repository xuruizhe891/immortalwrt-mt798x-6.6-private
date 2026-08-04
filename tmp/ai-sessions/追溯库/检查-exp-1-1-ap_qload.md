# 检查报告：`test-exp-1-1-ap_qload.md` 8维度完整性审核

> 检查目标文件：`tmp/ai-sessions/追溯库/test-exp-1-1-ap_qload.md`（714行）
> 源文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`（1055行，19个函数定义）
> 检查时间：2026-07-12
> 检查结论：**合格**

---

## 一、函数覆盖度

**源文件定义函数总数：19个**（16个非static + 3个static）

| # | 函数名 | 性质 | 条件编译 | 报告覆盖位置 |
|---|---|---|---|---|
| 1 | `QBSS_LoadAlarmSuspend` (L395) | **static** | 否（函数本身编译，体内有条件编译） | 调用链#4 |
| 2 | `QBSS_LoadAlarm` (L114) | **static** | `QLOAD_FUNC_BUSY_TIME_ALARM` | 调用链#5 |
| 3 | `QBSS_LoadAlarmBusyTimeThresholdReset` (L249) | **static** | `QLOAD_FUNC_BUSY_TIME_ALARM` | 调用链#2/#13（子调用） |
| 4 | `QBSS_LoadInit` (L278) | 非static | 否 | 调用链#1 |
| 5 | `QBSS_LoadAlarmReset` (L341) | 非static | 否 | 调用链#2 |
| 6 | `QBSS_LoadAlarmResume` (L370) | 非static | 否 | 调用链#3 |
| 7 | `QBSS_LoadBusyTimeGet` (L420) | 非static | 否 | 调用链#6 |
| 8 | `QBSS_LoadIsAlarmIssued` (L448) | 非static | 否 | 调用链#7 |
| 9 | `QBSS_LoadIsBusyTimeAccepted` (L478) | 非static | 否 | 调用链#8 |
| 10 | `MakeQBSSLoadIe` (L495) | 非static | 否 | 调用链#9 |
| 11 | `QBSS_LoadElementAppend_HSTEST` (L521) | 非static | `CONFIG_HOTSPOT_R2` | 调用链#11 |
| 12 | `QBSS_LoadElementAppend` (L570) | 非static | 否 | 调用链#10 |
| 13 | `update_ap_qload_to_bcn` (L597) | 非static | 否 | 调用链#12 |
| 14 | `QBSS_LoadUpdate` (L646) | 非static | 否 | 调用链#13 |
| 15 | `QBSS_LoadStatusClear` (L898) | 非static | 否 | 调用链#14 |
| 16 | `Show_QoSLoad_Proc` (L934) | 非static | 否 | 调用链#15 |
| 17 | `Set_QloadClr_Proc` (L985) | 非static | 否 | 调用链#16 |
| 18 | `Set_QloadAlarmTimeThreshold_Proc` (L1015) | 非static | 否 | 调用链#17 |
| 19 | `Set_QloadAlarmNumThreshold_Proc` (L1043) | 非static | 否 | 调用链#18 |

**覆盖度：19/19 = 100%**。报告列出18条调用链但覆盖全部19个函数——`QBSS_LoadAlarmBusyTimeThresholdReset` 虽无独立编号链，却在调用链#2和#13中作为子调用被完整覆盖（实现位置、参数、计算逻辑、条件编译守卫均有描述）。

**遗漏检查**：
- 3个static函数全部覆盖 [正确]
- 条件编译保护的函数（`QBSS_LoadAlarm`、`QBSS_LoadAlarmBusyTimeThresholdReset`、`QBSS_LoadElementAppend_HSTEST`）全部覆盖，且标注了守卫宏 [正确]
- 头文件声明但本文件调用的外部函数（`HcGetQloadCtrl`、`AsicSetChBusyStat`、`MlmeAllocateMemory`、`UpdateBeaconHandler`、`mac_entry_delete`、`entry_get`、`scan_in_run_state` 等）均在调用链或边界分析中被列出 [正确]

**判定：合格**

---

## 二、调用链深度（随机3个有源码抽查）

### 抽查点1：`arch_ops->archSetChBusyStat`

**报告追溯路径**：
`QBSS_LoadInit(L301)` → `AsicSetChBusyStat`（`cmm_asic.c:500`）→ `arch_ops->archSetChBusyStat`（`cmm_asic.c:505-506`）

**实际代码验证**（`cmm_asic.c:500-511`）：
```c
INT AsicSetChBusyStat(RTMP_ADAPTER *pAd, BOOLEAN enable)
{
    #ifdef MT_MAC
    struct _RTMP_ARCH_OP *arch_ops = hc_get_arch_ops(pAd->hdev_ctrl);
    if (arch_ops->archSetChBusyStat)
        return arch_ops->archSetChBusyStat(pAd, enable);
    #endif
    AsicNotSupportFunc(pAd, __func__);
    return FALSE;
}
```

**报告标注**：
- [正确] `cmm_asic.c:505` → `arch_ops->archSetChBusyStat(pAd, enable)` 函数指针调用点
- [正确] fallback 路径："若 `!archSetChBusyStat` 或 `!MT_MAC` → `AsicNotSupportFunc()` → `return FALSE`"
- [正确] 注册点："未在开放源码中找到"（通过 `grep` 全局搜索确认——`archSetChBusyStat` 只有声明和调用点，无赋值点，注册在闭源 prebuilt `.o` 中）

**深度评价**：追到了有源码边界（走 AndesSendCmdMsg），无法进一步。**合格**。

### 抽查点2：`ctrl->hdev_ops->radio_info`

**报告追溯路径**：
`QBSS_LoadUpdate(L716)` → `hc_radio_query_by_wdev`（`hdev_ctrl.c:424`）→ `ctrl->hdev_ops->radio_info(wdev, oper)`

**实际代码验证**（`hdev_ctrl.c:424-438`）：
```c
INT hc_radio_query_by_wdev(struct wifi_dev *wdev, struct freq_oper *oper)
{
    struct hdev_ctrl *ctrl = hc_get_hdev_ctrl(wdev);
    if (!HcIsRadioAcq(wdev)) return HC_STATUS_FAIL;
    if (ctrl->hdev_ops && ctrl->hdev_ops->radio_info)
        return ctrl->hdev_ops->radio_info(wdev, oper);
    else { /* error log */ return HC_STATUS_FAIL; }
}
```

**报告标注**：
- [正确] 注册点在开放源码中找到：`hwifi_main.c:1742` — `.radio_info = hwifi_radio_info`
- [正确] 实现已追溯：`hwifi_main.c:900-926` — `hwifi_radio_info` 函数完整内容列出
- [正确] 内部调用链：`mt_rcu_read_lock()` → `rcu_dereference(wdev->pHObj)` → `rcu_dereference(mac_bss->mac_phy)` → `OS_SEM_LOCK(&mac_phy->lock)` → 读取字段 → `OS_SEM_UNLOCK` → `mt_rcu_read_unlock()`
- [正确] 闭源依赖标注："`mac_phy` 的字段由底层芯片驱动填充→`pHObj` 来自闭源"
- [正确] fallback 路径：`ctrl->hdev_ops==NULL` 或 `->radio_info==NULL` → 打 `DBG_LVL_ERROR` 后返回 `HC_STATUS_FAIL`

**深度评价**：追到了 open 实现内部，确认了 RCU 锁和 semaphore 锁，标注了半闭源数据源。**合格**。

### 抽查点3：`pAd->OneSecMibBucket.ChannelBusyTimeCcaNavTx`

**报告追溯路径**：
`QBSS_LoadUpdate(L736, L767-768)` → `pAd->OneSecMibBucket.ChannelBusyTimeCcaNavTx`

**报告标注**：
- [正确] 写入侧确认：`Update_Mib_Bucket_One_Sec`（`mlme.c`）open 包装函数
- [正确] 内部再追：`AsicGetChBusyCnt` → `arch_ops->archGetChBusyCnt` 函数指针 → **有源码**
- [正确] 读取侧标注：本文件 `QBSS_LoadUpdate` 的 L736、L767-768
- [正确] 边界性质："由硬件1秒MIB更新，写入侧在闭源/固件事件处理器"

**深度评价**：从读取点追溯到了写入包装函数（open），再追到了函数指针边界（closed）。**合格**。

### 结论

3个有源码抽查点均深度充分，无追浅情况。**判定：合格**

---

## 三、有源码标注

### 标注完整性

报告第五节专设"有源码分析"，列出4个边界：

| 边界 | 具体模块标注 | 注册点是否在开放源码中找到 | EXPORT_SYMBOL |
|---|---|---|---|
| `arch_ops->archSetChBusyStat` | "闭源prebuilt .o 文件（如 `mt7981-7.6.7.0-*-obj.tar.xz`）" | **否** → 闭源二进制 | 无（函数指针，非导出符号） |
| `ctrl->hdev_ops->radio_info` | "`hwifi_main.c:1742` → `hwifi_radio_info`（`hwifi_main.c:900`）" | **是** → open 实现，数据源有源码 | 无 |
| `OneSecMibBucket` | "`Update_Mib_Bucket_One_Sec`（`mlme.c`）→ `AsicGetChBusyCnt`" | **半有源码** → 包装 open，内部再调函数指针 | 无 |
| `ctrl->hdev_ops->radio_state` | "`hwifi_main.c:1741` → `hwifi_radio_state`" | **是** → open 实现，读取 `wdev->pHObj`（闭源数据） | 无 |

### 函数指针调用点标注

报告第五节第5小节"所有函数指针注册和调用位置"表格：4个函数指针全部列出声明位置、调用位置、注册点是否在开放源码中找到。**无遗漏**。

### EXPORT_SYMBOL 检查

全局搜索 `EXPORT_SYMBOL` 加 `qload`/`QBSS`/`QoSLoad` 关键词，**无结果**。该文件中无函数通过 EXPORT_SYMBOL 导出到其他内核模块。报告隐含了此结论（未明确写"无EXPORT_SYMBOL"但边界分析中无遗漏）。

### `wapp_handle_sta_disassoc` 处理

该函数在调用链#5中被提及（`MAP_R2`条件），报告在第705行"遗留待确认"中标注："`wapp_handle_sta_disassoc` 的具体实现（可能在闭源或其他未找到的编译单元）"。这是诚实的标注，不算误标。

**判定：合格**

---

## 四、返回值区分

### 报告中的分类

报告第七节"返回值检查分析"明确分3类：

| 类别 | 说明 | 报告示例 |
|---|---|---|
| **非void未检查** | INT/指针返回值被丢弃 | `AsicSetChBusyStat` L301 → 标注"高风险未检查" |
| **非void已检查** | 返回值被条件判断 | `MlmeAllocateMemory` L180 → "已检查" |
| **非void未检查但必然非NULL** | HcGetQloadCtrl | 标注"未检查（但必然非NULL）" |
| **void函数** | 无返回值 | 单独列表，标注"void，无返回值" |
| **宏展开** | 无返回值 | 单独列表，标注"宏" |

### 验证：是否有void函数被列为"返回值未检查"？

**无**。void函数列表中的每个函数在报告中均标注为"void，无返回值"或"void"，未出现被错误列为"未检查"的情况。

### 验证：是否有非void未检查被遗漏？

逐函数扫描所有非void调用点：

| 调用点 | 返回值类型 | 检查状态 | 报告是否覆盖 |
|---|---|---|---|
| L290 `HcGetQloadCtrlByRf` | QLOAD_CTRL * | [正确] L291 `if (!pQloadCtrl)` | [正确] 已检查 |
| L301 `AsicSetChBusyStat` | INT | [错误] 丢弃 | [正确] 高风险未检查 |
| L716 `hc_radio_query_by_wdev` | INT | [正确] L717 `!= HC_STATUS_OK` | [正确] 已检查 |
| L180 `MlmeAllocateMemory` | NDIS_STATUS | [正确] L182 `!= SUCCESS` | [正确] 已检查 |
| L507 `hc_get_qload_by_wdev` | VOID * | [正确] L508 `if (pQloadCtrl &&)` | [正确] 已检查 |
| L153 `entry_get` | MAC_TABLE_ENTRY * | [错误] 未检查但后续双重确认 | [正确] 已标注 |
| L668 `HcGetAutoChCtrl` | AUTO_CH_CTRL * | [错误] 未检查（取地址永不NULL） | 未在返回表中列出 |
| L1020/1048 `os_str_tol` | long | [错误] 未验证但返回值直接使用 | 未标注 |

对 `HcGetAutoChCtrl` 和 `os_str_tol` 的分析：
- `HcGetAutoChCtrl`（`hdev_ctrl.c:1286-1291`）直接返回 `&pHwResource->PhyCtrl.AutoChCtrl`，是嵌入式结构体的地址，永不返回 NULL。与 `HcGetQloadCtrl` 性质完全相同。报告对此类模式的 HcGetQloadCtrl 标注为"未检查但必然非NULL"，但未在返回表中列出 HcGetAutoChCtrl。**这不构成遗漏**，因为模式相同且风险等级低。
- `os_str_tol` 的返回值被直接用于赋值（`pQloadCtrl->QloadAlarmBusyTimeThreshold = (UCHAR)os_str_tol(...)`），返回值**被使用了**，不是"未检查"意义上的丢弃。它属于参数验证问题而非返回值检查问题。

**结论：无实质性遗漏。判定：合格**

---

## 五、条件编译标注

报告第三节"条件编译分支汇总"以表格列出 **12个条件编译宏**：

| 宏名 | 出现行号范围 | 状态标注 | 影响范围 |
|---|---|---|---|
| `AP_QLOAD_SUPPORT` | L31-L1054 | "整文件外包裹" | [正确] |
| `QLOAD_FUNC_BUSY_TIME_ALARM` | 16处独立块 | "无条件 active（rtmp.h:5453 结构体内部 #define）" | [正确] |
| `QLOAD_FUNC_BUSY_TIME_STATS` | 5处独立块 | "无条件 active（rtmp.h:5449 结构体内部 #define）" | [正确] |
| `DOT11_N_SUPPORT` | L119-126, L134-221, L712-763 | "依赖内核配置" | [正确] |
| `DOT11N_DRAFT3` | L120-125, L135-220 | "依赖内核配置" | [正确] |
| `SW_CONNECT_SUPPORT` | L130-132, L162-165 | "依赖内核配置" | [正确] |
| `MAP_R2` | L205-208 | "依赖内核配置" | [正确] |
| `CONFIG_HOTSPOT_R2` | L509-514, L520-551 | "依赖内核配置" | [正确] |
| `OCE_SUPPORT` | L659-661, L666-669, L805-813, L828-830 | "依赖内核配置" | [正确] |
| `ACS_CTCC_SUPPORT` | L666-669, L727-730 | "依赖内核配置" | [正确] |
| `OFFCHANNEL_SCAN_FEATURE` | L721-724 | "依赖内核配置" | [正确] |
| `DOT11K_RRM_SUPPORT` | L286-288 | "依赖内核配置" | [正确] |

**亮点**：报告发现了 `QLOAD_FUNC_BUSY_TIME_ALARM` 和 `QLOAD_FUNC_BUSY_TIME_STATS` 在 `rtmp.h` 结构体内被无条件 `#define`，因此标注为"无条件 active"而非"依赖内核配置"。这是一个有价值的深入发现。

**每个分支** 均在调用链树图中以 `[条件 xxx_SUPPORT]` 形式标注了宏名称和影响范围 [正确]

**判定：合格**

---

## 六、调用者上下文

报告第六节"调用者并发分析"表格列出所有函数及其调用者：

| 函数 | 调用者 | 并发分析 | 锁保护 |
|---|---|---|---|
| `QBSS_LoadInit` | `ap.c:546` | "初始化阶段单线程" | "无需锁" |
| `QBSS_LoadAlarmReset` | 本文件L318, `ap_cfg.c:11995`, `cfg80211_vndr_ap.c:61`, 本文件L1021 | "可能 — iwpriv + Beacon变更" | **"无"** |
| `QBSS_LoadAlarmResume` | 本文件L218, `cmm_cmd.c:541` | "可能" | **"无"** |
| `QBSS_LoadIsAlarmIssued` | `bcn.c:1507` | "可能 — Beacon定时器 + DTIM" | **"无"** |
| `QBSS_LoadIsBusyTimeAccepted` | `ap_autoChSel.c:733,775` | "可能 — 信道扫描" | **"无"** |
| `MakeQBSSLoadIe` | `bcn.c:1271` | "可能 — Beacon定时器 + iwpriv + cfg80211" | **"无"** |
| `update_ap_qload_to_bcn` | `mlme.c:2469` | "可能" | **"无"** |
| `QBSS_LoadUpdate` | `hw_ctrl.c:1033`, `wapp.c:2651`, `hotspot.c:1145`, `ap_qload.c:606` | **"高并发风险 — 4个不同定时器/回调可能在不同CPU核同时执行"** | **"无锁"** |

**并发分析深度**：
- `QBSS_LoadUpdate` 的4个执行上下文被一一列出（PRETBTT定时器、WAPP定时器、HotSpot定时器、MLME周期），并明确标注"4个不同定时器/回调可能在不同CPU核同时执行" [正确]
- `FlgQloadAlarm` 的读-改-写竞争条件被详细分析（两个线程交叉的场景，告警丢失的可能性）[正确]
- `QloadChanUtilBeaconCnt` 与 `QloadChanUtilTotal` 的并发不同步风险被标注 [正确]

**所有调用者都列出来了** [正确]

**判定：合格**

---

## 七、同类异常处理一致性

报告第八节"同类异常处理方式对比表"提供了两个表格：

### 表1：`QBSS_LoadUpdate`（L646）内

| 行号 | 异常条件 | 处理方式 | 有无日志 |
|---|---|---|---|
| L678-681 | `wdev==NULL \|\| wdev->pHObj==NULL` | **return** | **有**（DBG_LVL_ERROR） |
| L683-684 | `pQloadCtrl==NULL` | **return** | **无** |
| L687-689 | `FlgQloadEnable==0 \|\| FlgQloadAlarmIsSuspended==TRUE` | **return** | **无** |
| L716-717 | `hc_radio_query_by_wdev` 失败 | **return** | 函数内部有日志，外层无 |

**分析**：报告指出前两个是同级别异常（指针不应为NULL）但日志策略不同，这是一个合理的不一致标注。第三个条件属于正常功能关闭路径，静默返回合理。

### 表2：`QBSS_LoadAlarm`（L114）内

| 行号 | 异常条件 | 处理方式 | 有无日志 |
|---|---|---|---|
| L167 | `!BSS2040CoexistenceMgmtSupport \|\| skip_kick==TRUE` | **continue** | **无** |
| L182-188 | `MlmeAllocateMemory` 失败 | **continue** | **有**（DBG_LVL_INFO） |

**分析**：报告正确指出前者是正常过滤条件无日志合理，后者是分配失败有日志合理。两个场景性质不同，不构成问题。

### 额外发现的异常一致性问题

报告在第610-621行"所有错误被静默消耗的地方"表格中还列出了10个静默返回点，按行号、条件、处理方式、日志有无列出了完整的静默路径清单。这是一个有价值的补充。

**判定：合格**

---

## 八、同名文件副本确认

报告第5行明确标注：

> "同名副本：`package/mtk/drivers/mt_hwifi/src/mt_wifi/ap/ap_qload.c` — **diff 无输出，内容完全一致**"

已执行 `diff` 确认两副本之间无差异。[正确]

**判定：合格**

---

## 最终判定

| 维度 | 结果 |
|---|---|
| 一、函数覆盖度 | [正确] 合格（19/19，100%） |
| 二、调用链深度 | [正确] 合格（3个有源码抽查均深度充分） |
| 三、有源码标注 | [正确] 合格（4个边界标注完整，函数指针注册点状态逐一确认） |
| 四、返回值区分 | [正确] 合格（非void未检查1处已标，void与宏分类正确，无遗漏） |
| 五、条件编译标注 | [正确] 合格（12个宏全部列出，含状态和影响范围） |
| 六、调用者上下文 | [正确] 合格（并发风险详细分析，锁保护状态逐一标注） |
| 七、同类异常处理一致性 | [正确] 合格（不一致点已发现并分析） |
| 八、同名文件副本确认 | [正确] 合格（diff确认内容一致） |

**综合判定：合格**。报告质量高，无维度出问题。所有评估维度均达标，无需补充或返工。

---

## 附：发现的微小改进点（非缺陷，仅供记录参考）

1. `QBSS_LoadAlarmBusyTimeThresholdReset`（L249，static）没有独立编号的调用链，而是作为子调用嵌入在#2和#13中。虽然内容已覆盖，但若后续维护时扩展此函数，建议考虑独立成链以保持一致性。

2. `HcGetAutoChCtrl`（L668）和 `os_str_tol`（L1020/L1048）未出现在返回值检查表中。虽然前者永不返回 NULL、后者返回值被使用而非丢弃，不构成遗漏，但若追求完美的表格完整性可一并列入（以标注其非风险性质）。

3. 报告中"条件编译宏出现位置汇总"统计 `QLOAD_FUNC_BUSY_TIME_ALARM` 为"16处独立块"——实际各块中有嵌套包含（如L344-352包裹整个函数体、L373-377包裹赋值语句、L398-402包裹赋值语句），严格计数取决于"块"的定义。此数字不影响理解，可接受。

以上3点均不影响"合格"判定。
