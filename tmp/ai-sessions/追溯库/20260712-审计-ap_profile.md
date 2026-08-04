# 审计报告：ap_profile.c 全函数风险审计

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/ap_profile.c`  
**总行数**: 2,510  
**函数总数**: 21  
**审计日期**: 2026-07-12  
**审计目标**: 逐函数确认解析失败时是否通知调用者

---

## 核心结论

**风险等级：高**

文件中 21 个函数中，**0 个函数能在解析失败时有效通知调用者**。具体表现：

1. **18/21 函数返回 `void`/`VOID`** — 调用者无法通过返回值感知任何失败。
2. **3/21 函数有返回值但永远返回成功**（`ReadSRMeshUlModeParameterFromFile`、`ReadMapParameterFromFile`、`ReadMboParameterFromFile`），且**调用者完全不检查返回值**。
3. 所有函数在解析失败时仅依赖 `MTWF_DBG`/`MTWF_PRINT` 打印日志，这些日志在非调试构建（`CONFIG_PROFILE_OFF` 未定义时编译但不输出）中完全不可见。
4. 大量参数未出现（key not found）时**静默跳过**，既不设默认值也不报错。

---

## 逐函数审计

### 函数1：`rtmp_read_acl_parms_from_file` (L28-132)
| 项目 | 内容 |
|---|---|
| 返回类型 | `void` |
| 外部调用点 | `cmm_profile.c:6984` — 返回值完全不检查 |
| 错误路径 | `snprintf` 失败 → `DBG_LVL_ERROR` + `return`；`RTMPGetKeyParameter` 找不到 key → **静默跳过**；MAC 长度≠17 → **`continue` 静默丢弃** |
| 通知调用者 | [错误] 无法通知 |
| 风险等级 | **中** — 部分错误有日志，但调用者无感知 |

### 函数2：`rtmp_read_ap_edca_from_file` (L152-279) [static]
| 项目 | 内容 |
|---|---|
| 返回类型 | `static void` |
| 调用者 | `rtmp_read_ap_wmm_parms_from_file` (L462, 本文件内) — 不检查 |
| 错误路径 | `snprintf` 失败 → `return`；token 数≠6 → `return`；子字段值为 NULL → `if(edcaptr)` 守卫但**无日志** |
| 通知调用者 | [错误] 无法通知 |
| 风险等级 | **中** |

### 函数3：`rtmp_read_bss_edca_from_file` (L281-410) [static]
| 项目 | 内容 |
|---|---|
| 返回类型 | `static void` |
| 调用者 | `rtmp_read_ap_wmm_parms_from_file` (L591) — 不检查 |
| 错误路径 | `pBssEdca==NULL` → `return`；token 数≠5 → `return`；AC 数量超界 → `return` |
| 通知调用者 | [错误] 无法通知 |
| 风险等级 | **中偏低** — 验证较完善，日志覆盖好，但调用者仍无感知 |

### 函数4：`rtmp_read_ap_wmm_parms_from_file` (L413-658)
| 项目 | 内容 |
|---|---|
| 返回类型 | `void` |
| 外部调用点 | `cmm_profile.c:6080` — 不检查 |
| 错误路径 | 所有 key 使用 `if (RTMPGetKeyParameter(...))` 模式，key 找不到 → **静默跳过**；`pBssEdca == NULL` → `continue` 静默；`APAckPolicy` 循环变量 `j` 泄露（L272 用 `i` 作循环条件却用 `j` 索引数组 — **潜在逻辑错误**） |
| 通知调用者 | [错误] 无法通知 |
| 风险等级 | **中高** — 大量静默跳过，且有疑似逻辑错误 |

### 函数5：`BndStrgSetProfileParam` (L661-685)
| 项目 | 内容 |
|---|---|
| 返回类型 | `void` |
| 外部调用点 | `cmm_profile.c:5640` — 不检查 |
| 错误路径 | `BandSteering` key 找不到 → **静默跳过**；无 `kstrtol` 错误检查；`BndStrgBssIdx` 找不到 → 设默认值（唯一有 fallback 的路径） |
| 通知调用者 | [错误] 无法通知 |
| 风险等级 | **中** |

### 函数6：`rtmp_read_ids_from_file` (L690-761)
| 项目 | 内容 |
|---|---|
| 返回类型 | `VOID` |
| 外部调用点 | `cmm_profile.c:6993` — 不检查 |
| 错误路径 | 所有 key 找不到 → **静默跳过**；`os_str_tol` 无错误检查 |
| 通知调用者 | [错误] 无法通知 |
| 风险等级 | **中** |

### 函数7：`rtmp_read_wds_from_file` (L766-985)
| 项目 | 内容 |
|---|---|
| 返回类型 | `VOID` |
| 外部调用点 | `cmm_profile.c:6898` — 不检查 |
| 错误路径 | `buffer==NULL` → 有日志 + `return`（唯一好的路径）；`kstrtol` 失败 → 有日志但**继续执行**（值不更新）；MAC 长度≠17 → `continue` 静默；`WdsPhyMode` 未知模式 → `MODE_UNKNOWN` 静默 |
| 通知调用者 | [错误] 无法通知 |
| 风险等级 | **中** |

### 函数8：`rtmp_read_mld_group_idx_from_file` (L990-1027) [static]
| 项目 | 内容 |
|---|---|
| 返回类型 | `static void` |
| 调用者 | `read_ap_eht_config_from_file` (L1134) — 不检查 |
| 错误路径 | BssidNum 超界 → `break` 静默；无效 mld_grp → `MTWF_PRINT` 日志但继续执行（不设值） |
| 通知调用者 | [错误] 无法通知 |
| 风险等级 | **低中** |

### 函数9：`rtmp_reset_mld_group` (L1029-1046) [static]
| 项目 | 内容 |
|---|---|
| 返回类型 | `static void` |
| 性质 | 纯 reset 填充函数，无解析逻辑 |
| 通知调用者 | 不适用（无解析失败概念） |
| 风险等级 | **无风险** |

### 函数10：`rtmp_read_mld_addr_from_file` (L1048-1095) [static]
| 项目 | 内容 |
|---|---|
| 返回类型 | `static void` |
| 调用者 | `read_ap_eht_config_from_file` (L1135) — 不检查 |
| 错误路径 | `snprintf` 失败 → `MTWF_PRINT` + `return`；MAC 长度≠17 → `MTWF_PRINT` 但**继续执行**（不设 addr）；zero MAC → 同上 |
| 通知调用者 | [错误] 无法通知 |
| 风险等级 | **中** — 有不通知的静默继续路径 |

### 函数11：`rtmp_read_tid_mapping_from_file` (L1097-1120) [static]
| 项目 | 内容 |
|---|---|
| 返回类型 | `static void` |
| 调用者 | `read_ap_eht_config_from_file` (L1140) — 不检查 |
| 错误路径 | BssidNum 超界 → `break` 静默；**无任何 `kstrtol`/`os_str_tol` 错误检查** |
| 通知调用者 | [错误] 无法通知 |
| 风险等级 | **低** — 函数体极短，但潜在地解析错误不会触发任何告警 |

### 函数12：`read_ap_eht_config_from_file` (L1122-1582)
| 项目 | 内容 |
|---|---|
| 返回类型 | `void` |
| 外部调用点 | `cmm_profile.c:7948` — 不检查 |
| 错误路径 | `MldGroup` key 找不到 → 调用 `rtmp_reset_mld_group`（静默回退，较好）；所有 `EHT_*` 参数中 `kstrtol` 失败 → `MTWF_PRINT` 错误日志但**继续循环处理下一个 BSSID**（约 18 个类似代码块）；`EHT_ApBw` `kstrtol` 失败 → `break` 退出循环 |
| 通知调用者 | [错误] 无法通知 |
| 风险等级 | **中高** — 函数体最长（~460行），18个 EHT 参数各自解析，每个参数的解析失败都只吞日志 |

### 函数13：`rtmp_read_vow_parms_from_file` (L1587-2123)
| 项目 | 内容 |
|---|---|
| 返回类型 | `void` |
| 外部调用点 | `cmm_profile.c:7923` — 不检查 |
| 错误路径 | 所有 key 用 `if (RTMPGetKeyParameter(...) && strlen>0)` 模式，找不到 → **静默跳过**；`snprintf` 失败 → `DBG_LVL_ERROR` + free + `return`（良好）；`os_alloc_mem` 失败 → 日志 + free + `return`（良好）；MAC 长度≠17 → `continue` 静默 |
| 通知调用者 | [错误] 无法通知 |
| 风险等级 | **中** — 内存分配失败有保护，但参数解析失败全静默 |

### 函数14：`rtmp_read_igmp_snoop_from_file` (L2127-2176)
| 项目 | 内容 |
|---|---|
| 返回类型 | `void` |
| 外部调用点 | `cmm_profile.c:6990` — 不检查 |
| 错误路径 | Key 找不到 → **静默跳过**；无 `kstrtol` 错误检查；BssidNum 边界由 for 条件自动停止 |
| 通知调用者 | [错误] 无法通知 |
| 风险等级 | **低中** |

### 函数15：`ReadSRMeshUlModeParameterFromFile` (L2180-2195)
| 项目 | 内容 |
|---|---|
| 返回类型 | `INT`（**声明为返回错误码**） |
| 调用者 | `ReadMapParameterFromFile` (L2228) — **不检查返回值** |
| 错误路径 | Key 找不到 → **静默跳过**；无 `kstrtol` 错误检查；**始终返回 `TRUE`** |
| 是否通知 | [错误] 形式上可返回值，但永远返回成功；调用者也忽视 |
| 风险等级 | **中** — 接口有误导性 |

### 函数16：`ReadMapParameterFromFile` (L2197-2256)
| 项目 | 内容 |
|---|---|
| 返回类型 | `INT`（**声明为返回错误码**） |
| 外部调用点 | `cmm_profile.c:6906` — **不检查返回值** |
| 错误路径 | Key 找不到 → **静默跳过**；`MapStatsDisable` 找不到 → 有 `else` 设默认值 0（良好）；**始终返回 `TRUE`** |
| 是否通知 | [错误] 形式上可返回值，但永远返回成功 |
| 风险等级 | **中** — 接口有误导性 |

### 函数17：`ReadMboParameterFromFile` (L2260-2308)
| 项目 | 内容 |
|---|---|
| 返回类型 | `MBO_ERR_CODE`（**枚举类型，声明为返回错误码**） |
| 外部调用点 | `cmm_profile.c:6903` — **不检查返回值** |
| 错误路径 | Key 找不到 → **静默跳过**；无错误验证；**始终返回 `MBO_SUCCESS`** |
| 是否通知 | [错误] 同上 — 形式上有返回值，永远返回成功 |
| 风险等级 | **中** — 接口有误导性 |

### 函数18：`rtmp_read_MWDS_from_file` (L2312-2359)
| 项目 | 内容 |
|---|---|
| 返回类型 | `VOID` |
| 外部调用点 | `cmm_profile.c:6996` — 不检查 |
| 错误路径 | Key 找不到 → **静默跳过**；边界超限 → `break` 静默 |
| 通知调用者 | [错误] 无法通知 |
| 风险等级 | **低** |

### 函数19：`read_red_parms_from_file` (L2363-2384)
| 项目 | 内容 |
|---|---|
| 返回类型 | `void` |
| 外部调用点 | `cmm_profile.c:8942` — 不检查 |
| 错误路径 | Key 找不到 → **静默跳过**；`kstrtol` 失败 → `MTWF_PRINT` 日志但继续执行；无 else 设默认值 |
| 通知调用者 | [错误] 无法通知 |
| 风险等级 | **低** |

### 函数20：`RRM_ReadParametersFromFile` (L2388-2451)
| 项目 | 内容 |
|---|---|
| 返回类型 | `void` |
| 外部调用点 | `cmm_profile.c:7815` — 不检查 |
| 错误路径 | `RRMEnable` 找不到 → `else` 分支将所有 BSS/STA 设为 FALSE（**良好 fallback**）；`RegDomain` 找不到 → **静默跳过** |
| 通知调用者 | [错误] 无法通知 |
| 风险等级 | **低中** — `RRMEnable` 有 fallback，`RegDomain` 没有 |

### 函数21：`WNM_ReadParametersFromFile` (L2455-2505)
| 项目 | 内容 |
|---|---|
| 返回类型 | `void` |
| 外部调用点 | `cmm_profile.c:5629` — 不检查 |
| 错误路径 | `WNMEnable` 找不到 → `else` 分支将所有 BSS/STA 设为 FALSE（**良好 fallback**） |
| 通知调用者 | [错误] 无法通知 |
| 风险等级 | **低** — 有 fallback |

---

## 风险汇总

| 风险等级 | 函数 |
|---|---|
| **中高** | `rtmp_read_ap_wmm_parms_from_file`, `read_ap_eht_config_from_file` |
| **中** | `rtmp_read_acl_parms_from_file`, `rtmp_read_ap_edca_from_file`, `BndStrgSetProfileParam`, `rtmp_read_ids_from_file`, `rtmp_read_wds_from_file`, `rtmp_read_mld_addr_from_file`, `rtmp_read_vow_parms_from_file`, `ReadSRMeshUlModeParameterFromFile`, `ReadMapParameterFromFile`, `ReadMboParameterFromFile` |
| **中偏低/低中** | `rtmp_read_bss_edca_from_file`, `rtmp_read_mld_group_idx_from_file`, `rtmp_read_igmp_snoop_from_file`, `RRM_ReadParametersFromFile` |
| **低** | `rtmp_read_tid_mapping_from_file`, `rtmp_read_MWDS_from_file`, `read_red_parms_from_file`, `WNM_ReadParametersFromFile` |
| **无风险** | `rtmp_reset_mld_group` |

---

## 系统性风险总结

### 风险1：调用链完全静默（最高危）

整个调用链没有任何错误传播：

```
cmm_profile.c  （调用者，不检查任何返回值）
  └→ ap_profile.c 函数全体（void 或永远返回成功）
       └→ 子静态函数（static void，静默 return）
```

配置文件解析失败 → 打印一行日志（非调试构建可能不可见）→ 结构体字段保持零值或上次残留值 → 固件以错误/默认配置运行 → 用户看到不可预期的行为。

### 风险2：`RTMPGetKeyParameter` 守卫模式

绝大多数参数使用：
```c
if (RTMPGetKeyParameter("KeyName", tmpbuf, N, buffer, TRUE)) {
    // parse tmpbuf
}
// 没有 else 分支
```
Key 在配置文件中缺失时，**既无日志也无默认值**。pAd 结构体中的目标字段保留之前的值（可能是栈残留或上次初始化的值）。

### 风险3：`kstrtol`/`os_str_tol` 错误被吞

约 30+ 处调用 `kstrtol` 或 `os_str_tol`，其中大部分仅在失败时打印 `MTWF_PRINT` 错误行（如 `"error input(=%s)\n"`），然后继续循环。唯一处理方式是 `EHT_ApBw` 的 `break`。

### 风险4：数据库存/日志链路过长

即使记录了日志，需要通过 `DBG_CAT_CFG/CATCFG_PROFILE` + `DBG_LVL_ERROR` 过滤链才能看到。在默认日志级别下，这些错误日志可能被抑制。

### 风险5：3个函数声明了返回值但永远返回成功

- `ReadSRMeshUlModeParameterFromFile` → 声明返回 `INT`，始终 `return TRUE`
- `ReadMapParameterFromFile` → 声明返回 `INT`，始终 `return TRUE`
- `ReadMboParameterFromFile` → 声明返回 `MBO_ERR_CODE`，始终 `return MBO_SUCCESS`

这些接口给调用者一种虚假的安全感。实际上 `cmm_profile.c` 中的调用点也确实全都忽略了返回值。

---

## 改进建议

1. **所有解析函数改为返回 `int`（0=成功, <0=失败）**，调用链向上传播错误。
2. **为每个 `RTMPGetKeyParameter` 补充 `else` 分支** — 至少记录 `DBG_LVL_WARN` 日志。
3. **为每个 `kstrtol`/`os_str_tol` 失败路径设默认值或跳过字段更新**，替代当前"无操作"行为。
4. **在 `cmm_profile.c` 的调用点检查返回值**，汇总失败计数，最终决定是否终止启动。
5. **对无 fallback 的参数（如 `RegDomain`），在 key 缺失时设合理默认值**。
6. **将 `ReadSRMeshUlModeParameterFromFile`、`ReadMapParameterFromFile`、`ReadMboParameterFromFile` 的实际返回行为与声明对齐**，或改为 `void`。

---

## 审计方法说明

- 逐函数阅读源代码，追踪每个函数的返回类型
- 检查函数体内所有分支路径（`return`、`break`、`continue`、无条件执行）
- 在 `cmm_profile.c` 中验证调用点是否检查返回值
- 确认错误信息是否通过返回值（而非仅日志）传播给调用者
- 文件无修改
