# 质量检查报告：cmm_fw_uni_event.c 段1↔段2 跨段衔接补充

- **检查日期**: 2026-07-11
- **目标文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/cmm_fw_uni_event.c`（9235行）
- **段1报告**: `chip-cmm_fw_uni_event-段1-全链追溯.md`（L1-L5000）
- **段2报告**: `chip-cmm_fw_uni_event-段2-全链追溯.md`（L5001-L9235）
- **结论**: **可用，但有 3 处函数遗漏 + 5 处跨段缝隙需标注，无需重做**

---

## 1. 函数覆盖评估

### 1.1 段1（L1-L5000）函数覆盖

从源码中提取的函数定义共 **~120 个**。段1报告覆盖情况如下：

| 覆盖等级 | 数量 | 说明 |
|---------|------|------|
| 完整追溯（有调用链+有源码） | ~75 | 主 handler + proc 函数 |
| 架构图列出但无专门分析段 | ~3 | 如 `UniEventIDCHandler` 仅在架构示意图中出现 |
| **完全遗漏** | **3** | 见下方详细列表 |
| 辅助/宏函数 | ~8 | `getTxNss`, `getTxMode` 等——调用链中提及但未单独追溯 |

**遗漏函数明细：**

| 函数 | 行号 | 类型 | 影响 |
|------|------|------|------|
| `UniEventEepromAccessWrite` | L1847 | static 写响应 | EEPROM 写入响应回调，由 `UniEventEepromHandleEvent` 分发调用 |
| `UniEventEfuseAccessWrite` | L2005 | static 写响应 | EFUSE 写入响应回调，由 `UniEventEfuseHandleEventV2` 分发调用 |
| `UniEventIDCRsp` | L1249 | Solicited 响应 | IDC 命令的 Solicited 响应回调，调 `EventLteSafeChnHandler` / `ExtEventIdcEventHandler`（有源码） |

`UniEventEepromAccessWrite` 和 `UniEventEfuseAccessWrite` 均为只打印的轻量函数，不调用闭源，遗漏影响低。`UniEventIDCRsp` 调用了两个有源码函数（`EventLteSafeChnHandler`、`ExtEventIdcEventHandler`），**建议补充**。

### 1.2 段2（L5001-L9235）函数覆盖

段2报告覆盖了全部 **~80 个函数**，未发现遗漏。`UniEventSRHandler` 在 `arEventTable[]` 中引用（L8073）但未在本文件定义，属于外部文件，不构成遗漏。

### 1.3 调用链深度

两段报告均将调用链追到了边界：
- **开源边界**：OS 抽象层（`os_alloc_mem`、`os_move_mem`）、HC 层（`hc_*`）、物理设备层（`physical_device_*`）、wdev 层
- **有源码**：`ops->xxx` 函数指针、`hc_*` 有源码接口、`Event*` 闭源事件函数、`muru_*`、`twt_*`、WAPP 模块
- **条件编译分支**：段1报告标注了 `#ifdef` 位置的「当前配置假设」—— 建议在每个宏前标注当前配置是否启用

调用链深度达标。

---

## 2. 条件编译分支覆盖率

两段报告各自列出了条件编译表：

| 属性 | 段1报告 | 段2报告 |
|------|---------|---------|
| 条件编译符号数 | 28 | 22 |
| 去重后文件总符号数 | — | ~40+ |
| 每个 #ifdef 标注位置 | ✓ 表中有行号 | ✓ 表中有行号 |
| 两个分支的状态标注 | ✗ **缺失** | ✗ **缺失** |

**关键问题**：两份报告均只标注了 `#ifdef` 位置和保护内容，**没有标注当前构建配置中该宏是打开还是关闭**。排查时你只知道这里有分支，不知道实际走哪条路。

例如段1报告 `SW_CONNECT_SUPPORT` 表项写 "SW/HW WCID 映射、PS 同步、MEC"，但 TL-7DR7230 v2 的 `.config` 中 `SW_CONNECT_SUPPORT` 是否打开？排查人员不知道。

### 跨段一致性检查

同时出现在两段的宏：

| 宏 | 段1出现位置 | 段2出现位置 | 一致性 |
|---|-----------|-----------|--------|
| `CFG_SUPPORT_CSI` | L4809 | L5182 | ✓ 一致 |
| `DOT11_EHT_BE` | L2581, L2668, L2701, L4693, L4723 | L5183, L5320, L6104, L7238 等 | ✓ 一致 |
| `ZERO_PKT_LOSS_SUPPORT` | L522, L4610 | L5268, L5299, L8115, L9218 | ✓ 一致 |
| `CONFIG_AP_SUPPORT` | L539, L741, L792 | L7511, L7521 等 | ✓ 一致 |
| `WIFI_TWT_SUPPORT` | L4659 | L8091 | ✓ 一致 |

未发现跨段条件编译状态不一致的情况。

---

## 3. 汇总表完整度

用户要求的 8 项汇总中，**5 项完整，3 项缺失或部分实现**：

| 汇总项 | 段1报告 | 段2报告 | 状态 |
|--------|---------|---------|------|
| 调用链条数 | 未显式计数（~75+ 条） | 未显式计数（~80+ 条） | [警告] 部分实现 |
| 涉及文件 | 1 个目标文件 | 1 个目标文件 | ✓ |
| 条件编译表 | 28 项 | 22 项 | ✓ |
| 函数指针表 | 5 个 `ops->` 条目 | 未单独列出 | [警告] 部分 |
| 未检查返回值表 | **缺失** | **缺失** | ✗ 缺失 |
| 静默错误表 | **缺失** | **缺失** | ✗ 缺失 |
| 其他模块（有源码） | 8 个子类别 × 60+ 符号 | WAPP 模块分析 | ✓ |
| Solicited/Unsolicited 分区 | 未明确分区 | 5.1/5.2 表明确分区 | ✓ 段2替代 |

**说明**：`未检查返回值表` 和 `静默错误表` 是高级审计项，依赖对 API 契约的理解。当前报告以追溯为主，这两项缺失可以理解，但如果排查人员的目的是找 bug，则需要补充。

---

## 4. 跨段衔接缝隙标注

### 4.1 跨段函数引用关系（段1→段2）

段1定义的函数被段2引用的有：

| 函数 | 定义位置 | 段2引用位置 | 段1报告是否标注 | 段2报告是否标注 |
|------|---------|------------|---------------|---------------|
| `UniEventBcnTxStatus` | L4611 | L5273（`UniEventSCSAHandler` → `UniEventBcnTxStatus`） | ✗ 未标注 | ✓ 已标注 |
| `UniEventFwLog2HostHandler` | L265 | L8061（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventStaRecUnsolicitHandler` | L334 | L8062（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventIECountDownHandler` | L610 | L8063（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventAssertDumpHandler` | L705 | L8064（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventBeaconTimeoutHandler` | L809 | L8065（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventPSSyncHandler` | L973 | L8066（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventECCCalHandler` | L1018 | L8067（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventRDDReportHandler` | L1081 | L8068（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventIDCHandler` | L1209 | L8070（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventTxPowerUnsolicitHandler` | L2139 | L8075（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventBaOffload` | L2478 | L8076（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventRAHandler` | L4055 | L8077（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventSpectrumGetData` | L2948 | L8078（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventMuruUnsolicitHandler` | L3097 | L8080（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventBFHandleEvent` | L3619 | L8083（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventThermalUnsolicitHandler` | L4166 | L8085（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventNoiseFloorHandler` | L4336 | L8086（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventTpcUnsolicitHandler` | L4428 | L8087（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventMecUnsolicitHandler` | L4532 | L8088（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventTestModeUnsolicitHandler` | L4565 | L8089（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventTWTSyncHandler` | L4759 | L8092（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventRxFeCompHandler` | L2799 | L8098（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventBssErHandler` | L2857 | L8100（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |
| `UniEventRROHandler` | L2740 | L8102（`arEventTable[]` 注册） | ✗ 未标注 | ✓ 已标注 |

**关键结论**：段1报告完全没有标注任何函数会被段2的 `arEventTable[]` 或段2 handler 调用。排查人员只读段1报告，不知道段1定义的 handler 最终在 `UniEventUnsolicitMainHandler`（L8123）中被调用。

### 4.2 跨段有源码一致性

段1报告有源码（4.1-4.8）包含 60+ 个闭源符号。段2报告有源码（4.1-4.5）认为段2中**没有直接调用预编译闭源目标文件**，唯一可能的有源码是 WAPP 模块。

一致性检查：

| 属性 | 段1报告 | 段2报告 | 一致性 |
|------|---------|---------|--------|
| 段内直接有源码函数 | 60+（`ser_get_*`, `hc_*`, `Event*`, `muru_*` 等） | 1 个（`wapp_send_wapp_qry_rsp`）| ✓ 段2确实几乎无有源码调用 |
| 操作系统抽象层 | `os_alloc_mem`, `os_move_mem` 等 | 同上 | ✓ |
| 物理设备层 | `physical_device_get_*`, `PD_*` | 同上 | ✓ |
| `WIFI_MD_COEX_SUPPORT` 有源码 | `EventLteSafeChnHandler`, `ExtEventIdcEventHandler` | 段2未涉及 | ✓ 不冲突 |
| 条件宏闭源入口 | `ops->` 函数指针 x5 | 段2未涉及 | ✓ 不冲突 |

### 4.3 CSI 函数跨段连续性

`UniEventCSIDataProc`（L4810）的 switch-case 跨 L5000 截断点：

| 侧 | 覆盖的 CSI tag | 缺失标注 |
|----|---------------|---------|
| 段1报告（L4810-L5000） | CSI_EVENT_FW_VER ~ CSI_EVENT_RSVD2（15 个 tag） | 未标注「段2继续」到具体行号 |
| 段2报告（L5001-L5182） | CSI_EVENT_RSVD3 ~ CSI_EVENT_TR_STREAM | 明确标注"定义于段1，本段为剩余 switch-case" |

段2报告的标注（"定义于段1，本段为剩余 switch-case"）是清晰的。但段1报告末尾只写"段1末尾进行中"，没有说"继续到段2 L5001-L5182"。

### 4.4 条件编译宏状态假设

段1报告中 `ANTENNA_CONTROL_SUPPORT`、`NF_SUPPORT_V2`、`OFFCHANNEL_SCAN_FEATURE` 仅在段1出现，不影响跨段一致性。

段1报告的 `CFG_SUPPORT_CSI` 在 L4809 打开，段2报告的 `CFG_SUPPORT_CSI` 在 L5182 关闭，这是同一对 `#ifdef`/`#endif`，状态一致。✓

---

## 5. 具体需补充的跨段标注项（建议补充到段1报告）

以下标注建议追加到段1报告末尾（第六节之前）：

```markdown
### 跨段引用（段1函数被段2注册/调用）

以下段1定义的 handler 全部注册在段2的 `arEventTable[]`（L8059-L8121），
由段2的 `UniEventUnsolicitMainHandler`（L8123）统一调度：

| Handler | 段1定义行 | arEventTable[] 索引（段2） |
|---------|----------|--------------------------|
| UniEventFwLog2HostHandler | L265 | 0x04 (UNI_EVENT_ID_FW_LOG_2_HOST) |
| UniEventStaRecUnsolicitHandler | L334 | 0x0F (UNI_EVENT_ID_STAREC) |
| ...（共 25 个 handler，见段2报告 2.14 节完整表）... |

段1定义的 `UniEventBcnTxStatus`（L4611）被段2的 `UniEventSCSAHandler`（L5269）调用。

`UniEventCSIDataProc`（L4810）跨越段边界，段1覆盖 CSI_EVENT_FW_VER ~ CSI_EVENT_RSVD2，
段2覆盖 CSI_EVENT_RSVD3 ~ CSI_EVENT_TR_STREAM（L5001-L5182）。
```

---

## 6. 质量评分

| 维度 | 评分（1-5） | 说明 |
|------|-----------|------|
| 函数覆盖 | **4** | 段1遗漏 3 个函数（含 1 个有源码调用函数），段2全覆盖 |
| 调用链深度 | **5** | 每条链都标注了有源码，段1段2各自完整 |
| 条件编译分支 | **3** | 表结构完整但缺少「当前配置是否启用」的状态标注 |
| 汇总表完整度 | **3** | 缺少未检查返回值表和静默错误表 |
| 跨段衔接标注 | **2** | 段1报告完全没有标注与段2的引用关系 |
| 有源码标注 | **5** | 段1 8 个子类覆盖 60+ 符号，段2 WAPP 边界清晰 |

**总体**：两份报告各自内部质量良好，但跨段信息断裂——段1报告完全不知道自己定义的函数在段2哪里被注册和调用。建议补充段1报告中缺失的 3 个函数，并追加「跨段引用」标注段。
