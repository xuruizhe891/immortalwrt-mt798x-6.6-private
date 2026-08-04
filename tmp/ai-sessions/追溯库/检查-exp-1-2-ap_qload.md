# 检查报告：test-exp-1-2-ap_qload.md

> 检查对象：`tmp/ai-sessions/追溯库/test-exp-1-2-ap_qload.md`（1062 行）
> 源文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`（1055 行）
> 检查日期：2026-07-12
> 判定：**需返工**

---

## 一、函数覆盖度：[正确] 合格

源文件 `ap_qload.c` 总共定义了 **19 个函数**（含 static），报告通过 18 条调用链覆盖了全部：

| # | 函数名 | 类型 | 报告链 | 覆盖？ |
|---|---|---|---|---|
| 1 | `QBSS_LoadAlarm` | static VOID | #13 | [正确] |
| 2 | `QBSS_LoadAlarmBusyTimeThresholdReset` | static VOID | #3 | [正确] |
| 3 | `QBSS_LoadInit` | VOID | #1 | [正确] |
| 4 | `QBSS_LoadAlarmReset` | VOID | #2 | [正确] |
| 5 | `QBSS_LoadAlarmResume` | VOID | #4 | [正确] |
| 6 | `QBSS_LoadAlarmSuspend` | static VOID | #4（合并） | [正确] |
| 7 | `QBSS_LoadBusyTimeGet` | UINT32 | #5 | [正确] |
| 8 | `QBSS_LoadIsAlarmIssued` | BOOLEAN | #6 | [正确] |
| 9 | `QBSS_LoadIsBusyTimeAccepted` | BOOLEAN | #7 | [正确] |
| 10 | `MakeQBSSLoadIe` | VOID | #8 | [正确] |
| 11 | `QBSS_LoadElementAppend_HSTEST` | UINT32 | #10 | [正确] |
| 12 | `QBSS_LoadElementAppend` | UINT32 | #9 | [正确] |
| 13 | `update_ap_qload_to_bcn` | VOID | #11 | [正确] |
| 14 | `QBSS_LoadUpdate` | VOID | #12 | [正确] |
| 15 | `QBSS_LoadStatusClear` | VOID | #14 | [正确] |
| 16 | `Show_QoSLoad_Proc` | INT | #15 | [正确] |
| 17 | `Set_QloadClr_Proc` | INT | #16 | [正确] |
| 18 | `Set_QloadAlarmTimeThreshold_Proc` | INT | #17 | [正确] |
| 19 | `Set_QloadAlarmNumThreshold_Proc` | INT | #18 | [正确] |

- 3 个 static 函数全部覆盖，无遗漏
- 条件编译保护的函数（`QBSS_LoadAlarm`、`QBSS_LoadElementAppend_HSTEST` 等）均有覆盖和标注
- 外部函数调用（`HcGetQloadCtrl`、`AsicSetChBusyStat`、`hc_radio_query_by_wdev` 等）全部在调用链中列出
- 未发现遗漏的函数

**结论：19/19，100% 覆盖，合格。**

---

## 二、调用链深度：[正确] 合格

报告标注的"有源码"共有 2 处函数指针调用点：

### 边界 1：`arch_ops->archSetChBusyStat`

- 调用位置：`cmm_asic.c:505`（`AsicSetChBusyStat` 内部）
- 报告追溯：已追到开源 shim 层 `cmm_asic.c:500`，确认内部走函数指针 `arch_ops->archSetChBusyStat`
- 本检查验证：`archSetChBusyStat` 在整个开源代码中**仅被调用**（cmm_asic.c:506），从未被赋值。`hc_get_arch_ops()` 返回 `&ctrl->arch_ops`，而 `ctrl->arch_ops` 是嵌入结构体字段。函数指针的注册确实在有源码 prebuilt 对象中。
- **判定：[正确] 标注正确，深度足够**

### 边界 2：`hdev_ops->radio_info`

- 调用位置：`hdev_ctrl.c:432`（`hc_radio_query_by_wdev` 内部）
- 报告追溯：已追到 `hdev_ctrl.c:424`（开源 shim），确认内部调用 `ctrl->hdev_ops->radio_info` 函数指针
- 本检查验证：`hc_set_hdev_ops()` 在 `hdev_ctrl.c:2284` 赋值 `ctrl->hdev_ops = ops`，该函数被 `hwifi_main.c:2077` 的 `hwifi_core_ops_register` 调用，传入 `static struct mtk_hdev_ops hwifi_ops`（定义于 `hwifi_main.c:1728`，其中 `.radio_info = hwifi_radio_info`，定义于 `hwifi_main.c:900`）。函数指针注册在**开源代码**中完成。
- **注意**：`hwifi_radio_info` 读取 `mac_phy` 结构体字段（`mac_phy->bw`、`mac_phy->cen_chan` 等），这些字段的数据来源是 MCU 命令/芯片初始化（有源码）（有源码）。所以数据边界确实在有源码，但函数指针注册点在开源。
- **判定：[正确] 深度足够（追到了 shim 层实现和函数指针调用点），但边界标注有误（见维度三）**

**结论：仅有的 2 个函数指针边界均已追溯到底层 shim 实现，内部再无未发现的函数指针链或 EXPORT_SYMBOL 调用。深度合格。**

---

## 三、有源码标注：[错误] 有问题（误标）

### 3.1 具体的模块标注

报告在有源码汇总图中标注了三个有源码模块：
- `mt7992 芯片驱动（寄存器操作）`
- `MCU 固件接口`
- `arch_ops / hdev_ops 函数指针表注册`

这些模块标注是合理的。

### 3.2 函数指针注册点标注 —— 存在误标

在调用链 #12b 中，报告称：
> **`hc_radio_query_by_wdev`** 内部调用 `ctrl->hdev_ops->radio_info` 函数指针。**此函数指针注册点在有源码芯片驱动中**。

**本检查验证结果：注册点在开源代码中。**

追溯链：
```
hdev_ctrl.c:432  ctrl->hdev_ops->radio_info(wdev, oper)
    ↑ ctrl->hdev_ops 赋值点：
hdev_ctrl.c:2284  ctrl->hdev_ops = ops  (hc_set_hdev_ops)
    ↑ 调用者：
hwifi_main.c:2077 hc_set_hdev_ops(ctrl, &hwifi_ops)
    ↑ hwifi_ops 定义：
hwifi_main.c:1728 static struct mtk_hdev_ops hwifi_ops = {
                    ...
hwifi_main.c:1742     .radio_info = hwifi_radio_info,
                    };
    ↑ hwifi_radio_info 实现：
hwifi_main.c:900  static int hwifi_radio_info(struct wifi_dev *wdev,
                                              struct freq_oper *oper)
```

`hwifi_radio_info` 读取 `mac_phy` 字段（`bw`、`cen_chan`、`chan2`、`ext_cha`、`chan`），这些字段由硬件初始化代码填充（部分可能在有源码中）。**函数指针注册是开源的，数据来源是有源码的**。报告将注册点标注为有源码，属于误标。

与之对比，`arch_ops->archSetChBusyStat` 的标注是正确的——该函数指针在整个开源代码中从未被赋值。

### 3.3 EXPORT_SYMBOL 检查

报告未提及 EXPORT_SYMBOL。本检查验证：`ap_qload.c` 中调用的所有函数（`HcGetQloadCtrl`、`hc_get_qload_by_wdev`、`HcGetQloadCtrlByRf`、`hc_radio_query_by_wdev`、`AsicSetChBusyStat` 等）均非 EXPORT_SYMBOL——它们属于同一内核模块的内部函数。但报告未明确说明这一检查结果。**应补充但不算严重遗漏。**

### 3.4 函数指针调用点的注册点检查

报告在 "所有函数指针注册和调用位置" 表中正确列出了 2 个函数指针，但其中 1 个的注册点判定有误。

**结论：存在 1 处误标。有源码标注维度不合格。**

---

## 四、返回值区分：[正确] 合格

检查项：
- 非 void 返回值未检查的标注为"未检查" [正确]
- void 函数标注"void，无返回值" [正确]
- 宏展开标注"宏" [正确]
- 未把 void 函数列为"返回值未检查" [正确]

报告维护了"所有返回值没被检查的地方"表（30 行），涵盖：
- `MiniportMMRequest`（L199）— NDIS_STATUS，未检查 [正确]
- `mac_entry_delete`（L209）— 标注"需确认" [正确]
- `wlan_operate_set_ht_bw`（L215）— 标注"需确认" [正确]
- `RTEnqueueInternalCmd`（L227）— 标注"需确认" [正确]
- `AsicSetChBusyStat`（L301）— INT，未检查 [警告] 硬件操作
- 多处 `HcGetQloadCtrl` — 标注"返回值解引用（永不返回 NULL，安全）" [正确]

未发现漏标的非 void 未检查返回值。`HcGetQloadCtrl` 在 L345/374/399/423/452/483/528/603/939/1018/1046 的未检查调用均被列在表中并附注解。

**结论：合格。**

---

## 五、条件编译标注：[错误] 有问题（不完整）

报告维护了"条件编译宏出现位置汇总"表，列出 12 个宏：
- 3 个标注为"恒真"：`AP_QLOAD_SUPPORT`、`QLOAD_FUNC_BUSY_TIME_ALARM`、`QLOAD_FUNC_BUSY_TIME_STATS` [正确]
- 9 个标注为"需确认"：`DOT11_N_SUPPORT`、`DOT11N_DRAFT3`、`SW_CONNECT_SUPPORT`、`CONFIG_HOTSPOT_R2`、`MAP_R2`、`OCE_SUPPORT`、`ACS_CTCC_SUPPORT`、`OFFCHANNEL_SCAN_FEATURE`、`DOT11K_RRM_SUPPORT` [错误]

**问题**：报告未实际检查这 9 个宏在当前构建配置中的定义状态。排查者拿到报告后仍需要自己逐一确认这些宏是否已定义。

按照维度要求"每个分支是否标注了宏名称、当前配置下的状态（已定义/未定义）、影响范围"：
- [正确] 宏名称 — 全部列出
- [错误] 当前配置下的状态 — 仅 3/12 完成，9/12 标记为"需确认"（未实际检查）
- [正确] 影响范围 — 每个分支都描述了影响

**结论：不完整。影响范围描述充分，但实际配置状态检查缺失。**

---

## 六、调用者上下文：[正确] 合格

- 每个函数都列出了所有调用者及其文件位置和行号 [正确]
- 并发分析详细：用表格列出每个调用者的调度上下文（定时器/进程上下文/回调）[正确]
- `QLOAD_CTRL` 无显式锁保护已标注 [正确]
- 4 个调用者可能并发的风险已分析（mlme 定时器、hw_ctrl、wapp、hotspot）[正确]
- proc 函数与定时器上下文并发的风险已分析 [正确]
- `QBSS_LoadIsAlarmIssued` 副作用的特殊语义已标注（读后清零）[正确]

核查：`QBSS_LoadUpdate` 的 4 个调用者均已列出，`QBSS_LoadAlarmReset` 的 4 个调用者也已列出。未发现遗漏。

**结论：合格。**

---

## 七、同类异常处理一致性：[正确] 合格

报告维护了"同类异常处理方式对比表"（10 行），并附有详细分析：

| 函数 | 不一致场景 | 报告标注 | 正确？ |
|---|---|---|---|
| `QBSS_LoadUpdate` | wdev==NULL 有日志 vs pQloadCtrl==NULL 无日志 | [正确] 标注为"高优先级" | [正确] |
| `QBSS_LoadAlarm` | MlmeAllocateMemory 失败有日志 vs MiniportMMRequest 失败无日志 | [正确] 标注 | [正确] |
| `QBSS_LoadAlarm` | RTEnqueueInternalCmd 失败无日志 | [正确] 标注 | [正确] |
| `QBSS_LoadInit` | AsicSetChBusyStat 失败无日志 | [正确] 标注 | [正确] |

报告还特别指出"若排查中看到'wdev is NULL'日志但未看到 pQloadCtrl 相关的日志，可能误以为 pQloadCtrl 从未出现 NULL，实际上两者都可能 NULL，只是后者无日志"——这个场景分析非常到位。

**结论：合格。同类不一致场景完整记录，有优先级排序。**

---

## 八、同名文件副本确认：[正确] 合格

报告首页明确标注：
> **同名副本确认**：`package/mtk/drivers/mt_hwifi/src/mt_wifi/ap/ap_qload.c` — 与当前副本内容完全一致（diff 无输出）

**结论：合格。**

---

## 综合判定：需返工

### 各维度评分

| 维度 | 结果 | 得分 |
|---|---|---|
| 一、函数覆盖度 | [正确] 合格 | 19/19（100%） |
| 二、调用链深度 | [正确] 合格 | 已追溯到底层 shim |
| **三、有源码标注** | **[错误] 问题** | **1 处误标** |
| 四、返回值区分 | [正确] 合格 | 完整 |
| **五、条件编译标注** | **[错误] 问题** | **9/12 未检查实际配置状态** |
| 六、调用者上下文 | [正确] 合格 | 完整 |
| 七、同类异常处理一致性 | [正确] 合格 | 完整 |
| 八、同名文件副本确认 | [正确] 合格 | 已确认 |

### 判定依据

根据判定标准：

> **需返工**：函数覆盖度不合格，或者调用链深度检查发现追浅了，或者有源码有误标

**触发条件：有源码有误标。**

具体触发点：调用链 #12b 中，报告称 `hdev_ops->radio_info` 的注册点在"有源码芯片驱动中"，但实际追溯证明注册点在开源 `hwifi_main.c:2077`（`hwifi_core_ops_register` 调用 `hc_set_hdev_ops(ctrl, &hwifi_ops)`，其中 `hwifi_ops.radio_info = hwifi_radio_info` 定义于 `hwifi_main.c:1742`）。这是确切的边界误标。

### 补充说明

虽然判定为"需返工"，但需要指出这份报告的整体质量很高：

1. **误标范围非常局限**：仅涉及 1 个函数指针（`hdev_ops->radio_info`）的注册点描述，且同一边界的汇总图（有源码汇总 section）画得准确。数据边界确实在有源码（固件→`mac_phy` 字段），只是函数指针注册点的具体描述有误。

2. **修复成本很低**：只需将 #12b 的边界标注修改为：
   > `hc_radio_query_by_wdev` 内部调用 `ctrl->hdev_ops->radio_info` 函数指针。**该函数指针在 `hwifi_main.c:1742` 注册为 `hwifi_radio_info`（开源），但 `hwifi_radio_info` 读取的 `mac_phy` 字段值来源于有源码 MCU（走 AndesSendCmdMsg 路径） 固件/芯片初始化。**

3. **其他 7 个维度均表现优秀**：函数覆盖度 100%、调用链深度充分、返回值分类清晰、调用者上下文完整（含并发分析）、异常处理一致性分析到位、同名副本已确认。

4. 条件编译标注的"需确认"问题（维度五）属于"需补充"级别的问题，单独来看不难修复——只需逐一检查 `.config` 或 `rtmp_def.h`/`rtmp_comm.h` 中这些宏的定义状态即可。

### 建议修复清单（优先级排序）

1. **[高] #12b 边界标注修正**：将 `hdev_ops->radio_info` 注册点纠正为开源，但补充说明数据来源为有源码
2. **[高] EXPORT_SYMBOL 补充**：在报告中增加"所有调用的外部函数中，本文件相关函数均非 EXPORT_SYMBOL（同模块内部调用）"的说明
3. **[中] 条件编译宏状态补充**：检查 `.config` 或头文件中的定义状态，将"需确认"替换为"已定义"或"未定义"

### 返工后复查建议

修复上述问题后，该报告即可达到"合格"标准（8/8 维度达标）。
