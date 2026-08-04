# 检查报告：test-v1-cmm_sanity.md

> 检查对象：`tmp/ai-sessions/追溯库/test-v1-cmm_sanity.md`  
> 源代码：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_sanity.c`（2718行）  
> 检查方法：逐维度对比源代码与报告，对关键边界点追入实现验证  
> 文档中"报告"指 `test-v1-cmm_sanity.md`，"源码"指上述源文件

---

## 检查结论

**判定：需补充**

核心维度（调用链深度、有源码标注）有多个缺口，函数覆盖缺少2个函数，返回值标注有3处将void函数误列为"返回值可能被忽略"。报告整体质量较高，同类异常处理一致性分析出色，但上述缺口需补充后才能作为WiFi排查的可靠依据。

---

## 逐维度检查结果

### 一、函数覆盖度 — [警告] 需补充

**源代码定义了27个函数，报告覆盖了25个。** 缺少的2个函数：

| 序号 | 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|------|
| 1 | `copy_to_vie` | L660 | `static inline void` |本地函数，在`PeerBeaconAndProbeRspSanity`中被调用10次（L924, L950, L1109, L1171, L1176, L1347, L1360, L1367, L1379, L1392） |
| 2 | `PeerBeaconWscSelReg` | L672 | `void`（非static） | 非local函数，在`PeerBeaconAndProbeRspSanity`的L1622被调用 |

报告在汇总中说"25条函数定义路径（含static/hidden函数）"，但实际源码中有27条路径。`copy_to_vie`是static inline，`PeerBeaconWscSelReg`是非static。 **缺少的"非local函数"为1个（<3）**，按标准未达到不合格线。但排查WPS/Beacon问题时，`PeerBeaconWscSelReg`是WSC Select Registrar解析的入口，没有它会在WPS问题上走弯路。

**此外，报告声称"包含static/hidden函数"却漏了`copy_to_vie`**，这是一个内部矛盾。

---

### 二、调用链深度 — [警告] 需补充

取报告的"有源码"标注中随机3个调用，追入实现验证：

#### 1. `parse_addba_option_element`（cmm_sanity.c:267）

- **报告标注**："路径待确认"，"返回值未检查（可能是 void，需确认原型）"
- **实际定义**：`common/ba_action.c:2712` — **`void`** 函数，属于同一个ba_action模块
- **是否为有源码**：否——定义在开放源码中，且为void函数
- **判断**：[错误] **追浅了**。函数定义在`ba_action.c`（跟调用者`PeerAddBARspActionSanity`/`PeerAddBAReqActionSanity`在同一个目录），报告未追到

#### 2. `check_vendor_ie`（cmm_sanity.c:1134）

- **报告标注**：在"返回值没被检查的地方"列为"需确认"，在"有条件声明无定义的函数名"表中列为"需确认"
- **实际定义**：`common/vendor.c:928` — **`VOID`** 函数
- **判断**：[错误] **追浅了**。报告没有找到定义位置和返回类型

#### 3. `txbf_clear_oui` / `txbf_set_oui`（cmm_sanity.c:837, L1126）

- **报告标注**："可能定义在 feature/txbf/"，"返回值可能被忽略"
- **实际定义**：`feature/txbf/cmm_txbf_mt.c:70-78` — **均为`VOID`** 函数
  - 声明在 `include/feature/txbf/mt_txbf.h:1609-1613`
- **判断**：[错误] **追浅了**。报告未确认定义位置和返回类型

**总计**：3个中3个都有不同程度的"追浅"（未追到具体实现），3个中有2个还误判了返回值类型。按标准判定为不合格。**但报告的诚实在线——它明确标注了"路径待确认"和"需确认"**，没有假装追到底。所以实际缺陷是"追到了但未完成"而非"误认为追到了"。

---

### 三、有源码标注 — [警告] 需补充

**好的方面：**
- 模块级边界识别正确：`hw_ctrl/hdev_ctrl.c`、`feature/txbf/`、`feature/wps/`、`feature/mbo/` 等
- "有条件声明无定义的函数名"表列出了大部分外部调用
- 函数指针发现正确：`ops->mac_entry_lookup`、`fsm_ops->tx_probe_response_xmit`

**缺口：**

**1. `hdev_ctrl.c`内部的EXPORT_SYMBOL和函数指针未发现**

我追查了`hw_ctrl/hdev_ctrl.c`，发现：

| 函数 | 行号 | 类型 | 说明 |
|------|------|------|------|
| `hc_get_chip_ops()` | L1649 | EXPORT_SYMBOL(L1655) | 返回`&ctrl->chip_ops`（函数指针结构体） |
| `hc_register_chip_ops()` | L1660 | 公开接口 | 注册chip_ops函数指针 |
| `hc_get_arch_ops()` | L2245 | inline | 返回`&ctrl->arch_ops`（函数指针结构体） |

报告说"hc_get_channel_ctrl()内部可能藏有arch_ops或chip_ops函数指针"——这个判断错了方向。`hc_get_channel_ctrl`本身只是一个简单getter（返回`ctrl->ch_ctrl`），没有函数指针。但`hdev_ctrl.c`**确实包含**`chip_ops`和`arch_ops`函数指针注册表，只是通过不同的接口暴露（`hc_get_chip_ops`/`hc_get_arch_ops`）。

**2. 模块归属标注不统一**

有些调用点标注了模块归属，有些没有：
- `hc_get_channel_ctrl` — "声明在`include/hdev_ctrl.h`" ➜ 暗示hw_ctrl模块 [正确]
- `hc_radio_query` — 只写了声明位置，未写模块名
- `txbf_clear_oui` — "可能定义在 feature/txbf/" ➜ 写了但不确定
- `check_vendor_ie` — 只写了"需确认"，未写模块

建议统一格式：`hw_ctrl/hdev_ctrl.c`、`txbf/cmm_txbf_mt.c`、`cmm/vendor.c`

---

### 四、返回值区分 — [警告] 需补充（有错误）

**正确部分：**
- `parse_rnr_subelement` 标注为"void — 无返回值" [正确]
- `NdisMoveMemory`/`NdisCopyMemory` 标注为"宏，无返回值" [正确]
- `hc_radio_query` 标注为"返回值被检查" [正确]
- `PeerBeaconAndProbeRspSanity2` 在fsm_sync.c的返回值标注为"未被检查" [正确]

**错误部分：**

报告"所有返回值没被检查的地方"表中列出以下函数为"需确认"：

| 函数 | 行号 | 报告标注 | 实际类型 | 正确标注 |
|------|------|---------|---------|---------|
| `txbf_clear_oui()` | L842 | "需确认" | **VOID** | "void，无返回值" |
| `txbf_set_oui()` | L1125-1127 | "需确认" | **VOID** | "void，无返回值" |
| `check_vendor_ie()` | L1134 | "需确认" | **VOID** | "void，无返回值" |

这3个函数的实际定义已在本检查中追到：均为`VOID`函数（定义在`cmm_txbf_mt.c:70-78`和`vendor.c:928`），返回值问题不成立。报告在"返回值没被检查的地方"表中列入它们，会误导排查者认为这里有风险。

`parse_addba_option_element`（L267-271）报告标注为"返回值未检查（可能是 void，需确认原型）"——已确认确实为`void`（`ba_action.c:2712`），建议更新为"void，无返回值"。

**漏标检查：**
- `WscCheckPeerDPID()`（L2404）— 被调用时未检查返回值，声明在`feature/wps/`中，返回类型待确认
- `OceParseStaOceIE()`（L2435）— 被调用时未检查返回值，返回类型待确认
- `WscSendUPnPMessage()`（L2660-2662）— 被调用时未检查返回值，返回类型待确认

这些在PeerProbeReqSanity中的调用报告未标注为"返回值未检查"。如果这些函数非void且返回值有意义，则属于遗漏。建议补充每个外部函数调用是否检查返回值的标注。

---

### 五、条件编译标注 — [警告] 需补充

**报告做得好的：**
- 列出了30+个宏的出现位置（文件:行号）[正确]
- 对每个函数标注了包裹它的条件宏 [正确]
- 对嵌套条件编译有说明（如PeerBeaconAndProbeRspSanity的"大量嵌套条件编译组合"）[正确]

**缺失的：**
- **没有定义任何一个宏在当前配置下的状态（已定义/未定义）** [错误]

当前项目默认配置在`.config`中定义。例如：
- `#ifdef CONFIG_STA_SUPPORT` — 报告中出现13次，但未标注当前项目中是否定义了`CONFIG_STA_SUPPORT`
- `#ifdef DOT11_EHT_BE` — 大量MLO相关代码受此控制，但未标注状态

**影响**：排查者不知道哪些代码分支实际生效。例如：
- 如果`DOT11_EHT_BE`未定义，则整个MLO代码路径不编译——排查者不需要追踪
- 如果`CONFIG_STA_SUPPORT`未定义，STA相关的异常路径不编译

按标准"如果不标注配置状态 → 指出但不算是致命问题"。

---

### 六、调用者上下文 — [警告] 需补充

**覆盖了调用者的函数（16个）：** [正确] 大部分主函数都有调用者信息

**缺少调用者信息的函数（6个）：**

| 函数 | 报告状态 | 实际缺失程度 |
|------|---------|------------|
| `PSC_Ch_Check` | "被调用者 — 需搜索" | 完全未追调用者 |
| `SwitchChSanityCheck` | "被调用者 — 需搜索" | 完全未追调用者 |
| `SwitchChSanityCheckByWdev` | 未标注调用者 | 完全未追调用者 |
| `ChannelSanity` | 未标注调用者 | 完全未追调用者 |
| `ChannelValidForFreqList` | 未标注调用者 | 完全未追调用者 |
| `NetworkTypeInUseSanity` | 未标注调用者 | 完全未追调用者 |

这些函数虽然规模小，但如果有多个调用者并发出错时，也需追踪。例如`ChannelSanity`可能被扫描路径和配置路径同时调用。

**并发分析：**
- 报告有专门的"调用者并发分析"表（全部函数中的16个）[正确]
- 正确识别了4个并发风险点：RRM、cfg80211 RX、ba_action softirq、scan_util [正确]
- 但缺失的6个函数未做并发分析 [错误]

**建议**：补齐这6个函数的基本调用者信息，即使只标记"本文件中未找到调用者，需全仓搜索"。

---

### 七、同类异常处理一致性 — [正确] 合格（优秀）

报告系统标注了6个一致性差异模式。逐条验证均与源代码一致：

| 报告标注 | 位置 | 验证结果 |
|---------|------|---------|
| `MlmeDelBAReqSanity` L121无日志 vs L124-L146有日志 | L121确认：`return FALSE`前无日志 | [正确] 正确 |
| `PeerDelBAActionSanity`全部静默 | L339, L342确认均无日志 | [正确] 正确 |
| `PeerBeaconAndProbeRspSanity`6个IE静默 vs 其他有日志 | L1086-1093, L1413-1433等验证：else分支无log直接return | [正确] 正确 |
| VIE空间不足break vs 其他IE return FALSE | L844-849确认：仅break | [正确] 正确 |
| `PeerProbeReqSanity`4个静默场景 | L2275, L2541, L2554, L2596验证：确认无日志 | [正确] 正确 |
| `parse_mbssid_subelement` goto PARSE_END vs goto out | L458-464确认：goto PARSE_END（跳过）vs goto out（返回FALSE） | [正确] 正确 |

这一维度是报告最出色的部分。排查者可以信任这些标注。

---

### 八、同名文件副本确认 — [正确] 合格

报告第7行声明：

> 相同副本：`package/mtk/drivers/mt_hwifi/src/mt_wifi/common/cmm_sanity.c` — 内容完全一致（diff 无输出）

经验证：`diff`命令确认两文件**完全相同**（diff无输出）。[正确]

**注意**：报告只检查了`mt_hwifi/`下的一个副本。经全局搜索未发现其他同名文件。

---

## 汇总缺陷清单

### 必补项（影响排查准确性）

1. **函数覆盖缺少2个**：`copy_to_vie`（static inline，L660）和 `PeerBeaconWscSelReg`（L672）
2. **3个void函数错误标注为"返回值可能被忽略"**：`txbf_set_oui`、`txbf_clear_oui`、`check_vendor_ie` — 均已确认是VOID
3. **`parse_addba_option_element`定义未找到**：实际在`ba_action.c:2712`，是void函数
4. **`hdev_ctrl.c`的EXPORT_SYMBOL和函数指针未发现**：`hc_get_chip_ops`（L1649, EXPORT_SYMBOL L1655）、`hc_get_arch_ops`（L2245）

### 建议补项

5. 6个函数缺少调用者信息：`PSC_Ch_Check`、`SwitchChSanityCheck`、`SwitchChSanityCheckByWdev`、`ChannelSanity`、`ChannelValidForFreqList`、`NetworkTypeInUseSanity`
6. 条件编译标注缺少当前配置状态（30+个宏均未标注已定义/未定义）
7. 有源码单个调用点的模块归属标注不统一（部分标注、部分未标注）

### 一致性分析复查（无需补，已验证正确）

8条一致性差异标注全部通过源代码验证。

---

## 附：追查发现的关键边界信息

在检查过程中发现了报告未覆盖的以下边界信息，列为参考：

| 发现 | 文件:行号 | 类型 |
|------|----------|------|
| `hc_get_channel_ctrl()` 是简单getter，无函数指针 | `hdev_ctrl.c:1693-1696` | 修正报告推测 |
| `hc_get_chip_ops()` 返回`&ctrl->chip_ops`，EXPORT_SYMBOL | `hdev_ctrl.c:1649-1655` | 新发现 |
| `hc_register_chip_ops()` 注册chip_ops | `hdev_ctrl.c:1660-1664` | 新发现 |
| `hc_get_arch_ops()` 返回`&ctrl->arch_ops` | `hdev_ctrl.c:2245-2249` | 新发现 |
| `check_vendor_ie` 在`vendor.c:928`定义，VOID | `vendor.c:928-930` | 纠正报告 |
| `txbf_set_oui`/`txbf_clear_oui` 在`cmm_txbf_mt.c:70-78`定义，VOID | `cmm_txbf_mt.c:70-78` | 纠正报告 |
| `parse_addba_option_element` 在`ba_action.c:2712`定义，void | `ba_action.c:2712` | 补充报告 |
