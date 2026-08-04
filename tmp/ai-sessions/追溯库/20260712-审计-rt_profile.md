# 审计报告：`os/linux/rt_profile.c`

**文件路径**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/rt_profile.c`
**副本检查**：`mt_hwifi/src/mt_wifi/os/linux/rt_profile.c` 内容完全一致
**总行数**：869 行
**审计日期**：2026-07-12

> **我已完整阅读以上规则文件**（`.kimi-code/skills/` 下全部 8 个 skill 文件、`docs/01-rules.md`、`docs/02-engineering.md`、`docs/03-知识文档使用指南.md`）

---

## 函数级别审计

---

### 1. `l1set_profile_path`（第 201–230 行）

**声明**: `static NDIS_STATUS l1set_profile_path(struct physical_device *ph_dev, INT dev_idx, UINT_32 extra, RTMP_STRING *value)`

**风险等级**: MEDIUM

| 位置 | 问题 | 影响 |
|---|---|---|
| L217 | `str_len < L2PROFILE_PATH_LEN` 条件不满足时静默拒绝更新，返回 `NDIS_STATUS_SUCCESS` 而非错误码 | 调用者认为配置已更新，实际未生效。静默失败 |
| L221–L224 | `snprintf` 返回值检测到错误后仅打日志，不报错、不回滚 | 目标缓冲区内容可能被截断，截断后的字符串可能造成后续路径查找失败 |

**结论**: 边界条件静默失败。`str_len >= L2PROFILE_PATH_LEN` 时更新被静默跳过，截断时也不通知调用者。

---

### 2. `l1set_eeprom_bin`（第 233–263 行）

**声明**: `static NDIS_STATUS l1set_eeprom_bin(struct physical_device *ph_dev, INT dev_idx, UINT_32 extra, RTMP_STRING *value)`

**风险等级**: MEDIUM

| 位置 | 问题 | 影响 |
|---|---|---|
| L249 | `str_len < L1PROFILE_ATTRNAME_LEN` 条件不满足时静默拒绝，返回 `NDIS_STATUS_SUCCESS` | 同 l1set_profile_path，静默失败 |
| L257 | `*(target+str_len) = '\0'` — snprintf 已保证 null-terminate，此行多余但无害 | 冗余操作，无实际风险 |

**结论**: 边界截断静默失败模式与 l1set_profile_path 一致。

---

### 3. `l1set_eeprom_offset`（第 265–290 行）

**声明**: `static NDIS_STATUS l1set_eeprom_offset(struct physical_device *ph_dev, INT dev_idx, UINT_32 extra, RTMP_STRING *value)`

**风险等级**: LOW

| 位置 | 问题 | 影响 |
|---|---|---|
| L279 | `os_str_tol(value, 0, 0)` 解析失败时返回 0，此时函数仍返回 `NDIS_STATUS_SUCCESS` | 非数值输入被静默转换为 0，无法与"真的想设成 0"区分 |

**结论**: 输入校验弱。非数值字符串静默转换为 0。

---

### 4. `l1set_eeprom_size`（第 292–316 行）

**声明**: `static NDIS_STATUS l1set_eeprom_size(struct physical_device *ph_dev, INT dev_idx, UINT_32 extra, RTMP_STRING *value)`

**风险等级**: LOW

| 位置 | 问题 | 影响 |
|---|---|---|
| L306 | 同 `l1set_eeprom_offset`，`os_str_tol` 静默转 0 | 非数值输入被静默转换为 0 |

**结论**: 与 l1set_eeprom_offset 相同模式，输入校验弱。

---

### 5. `l1set_eeprom_default_bin_path`（第 318–348 行）

**声明**: `static NDIS_STATUS l1set_eeprom_default_bin_path(struct physical_device *ph_dev, INT dev_idx, UINT_32 extra, RTMP_STRING *value)`

**风险等级**: LOW

| 位置 | 问题 | 影响 |
|---|---|---|
| L334 | `str_len < L2PROFILE_PATH_LEN` 静默拒绝 | 同 l1set_profile_path 模式 |

**结论**: 与 l1set_profile_path 一致的静默拒绝模式。

---

### 6. `l1set_ifname`（第 350–390 行）

**声明**: `static NDIS_STATUS l1set_ifname(struct physical_device *ph_dev, INT dev_idx, UINT_32 extra, RTMP_STRING *value)`

**风险等级**: MEDIUM

| 位置 | 问题 | 影响 |
|---|---|---|
| L375 | `snprintf(target, IFNAMSIZ, "%s", macptr)` 返回值错误仅打日志 | 接口名被截断时静默继续，系统可能使用错误的接口名 |
| L371 | `if (i >= CFG_WIFI_RAM_BAND_NUM) break;` — 超出的 token 被丢弃，无通报 | 配置了超过硬件支持的 band 数的接口名，超出的被静默丢弃 |

**结论**: 截断和丢弃无通知，可能导致接口名与实际配置不符。

---

### 7. `l1set_single_sku_path`（第 392–413 行）

**声明**: `static NDIS_STATUS l1set_single_sku_path(struct physical_device *ph_dev, INT dev_idx, UINT_32 extra, RTMP_STRING *value)`

**风险等级**: HIGH

| 位置 | 问题 | 影响 |
|---|---|---|
| L408 | `strncpy(target, value, L2PROFILE_PATH_LEN - 1)` — 当 `strlen(value) >= L2PROFILE_PATH_LEN - 1` 时不写 null-terminator | 后续 `strcmp(target, ...)` 将读取越界（buffer overread），导致未定义行为 |
| L405 | 前置 `strcmp(target, value)` — 如果 buffer 因上次更新而未 null-terminated，首次比较即越界 | 同样的越界读，可能读取垃圾数据 |

**结论**: **经典 `strncpy` 非 null-terminate 陷阱**。如果配置了过长的路径，`target` 缓冲区不再以 null 结尾，后续所有访问此缓冲区的代码都触发 UB。

---

### 8. `l1set_bf_sku_path`（第 415–436 行）

**声明**: `static NDIS_STATUS l1set_bf_sku_path(struct physical_device *ph_dev, INT dev_idx, UINT_32 extra, RTMP_STRING *value)`

**风险等级**: HIGH

| 位置 | 问题 | 影响 |
|---|---|---|
| L431 | `strncpy(target, value, L2PROFILE_PATH_LEN - 1)` — 同 `l1set_single_sku_path`，不保证 null-terminate | 同第 7 项，buffer overread → UB |

**结论**: 与 `l1set_single_sku_path` 完全相同的 `strncpy` 陷阱。

---

### 9. `get_single_sku_path`（第 467–479 行）

**声明**: `UCHAR *get_single_sku_path(RTMP_ADAPTER *pAd)`

**风险等级**: LOW

| 位置 | 问题 | 影响 |
|---|---|---|
| L471–L474 | 有 `pAd->physical_dev` NULL 检查，返回 NULL | 安全 |
| L477 | 返回内部数组指针，无所有权语义声明 | 调用者误 `free` 会导致 UB，但属编码规范问题 |

**结论**: 正确做了 NULL 检查，风险低。

---

### 10. `get_bf_sku_path`（第 481–493 行）

**声明**: `UCHAR *get_bf_sku_path(RTMP_ADAPTER *pAd)`

**风险等级**: LOW

| 位置 | 问题 | 影响 |
|---|---|---|
| L485–L488 | 有 NULL 检查 | 安全 |

**结论**: 同 `get_single_sku_path`，安全。

---

### 11. `get_dev_config_idx`（第 495–498 行）

**声明**: `INT get_dev_config_idx(RTMP_ADAPTER *pAd)`

**风险等级**: LOW

| 位置 | 问题 | 影响 |
|---|---|---|
| L497 | 直接返回 `pAd->dev_idx`，无 NULL 检查 | 调用者必须保证 `pAd` 非 NULL，否则崩溃。但此函数为内联级别简单 accessor，约定由调用者负责 |

**结论**: 无 NULL 检查，但符合该代码库的 accessor 惯例。

---

### 12. `get_dev_eeprom_default_bin_path`（第 500–509 行）

**声明**: `UCHAR *get_dev_eeprom_default_bin_path(RTMP_ADAPTER *pAd)`

**风险等级**: LOW

| 位置 | 问题 | 影响 |
|---|---|---|
| L502–L505 | 有 `physical_dev` NULL 检查 | 安全 |

**结论**: 安全。

---

### 13. `get_dev_eeprom_binary`（第 511–522 行）

**声明**: `RTMP_STRING *get_dev_eeprom_binary(VOID *pvAd)`

**风险等级**: LOW

| 位置 | 问题 | 影响 |
|---|---|---|
| L513 | `(RTMP_ADAPTER *)pvAd` 强制转换 — 调用者传入错误类型时 UB | 调用者责任 |
| L515–L518 | `physical_dev` NULL 检查 | 安全 |

**结论**: 安全，`void *` 转换属约定用法。

---

### 14. `get_dev_eeprom_offset`（第 525–536 行）

**声明**: `UINT32 get_dev_eeprom_offset(VOID *pvAd)`

**风险等级**: LOW

| 位置 | 问题 | 影响 |
|---|---|---|
| L529–L532 | 有 `physical_dev` NULL 检查，返回 0 | 安全 |

**结论**: 安全。

---

### 15. `get_dev_eeprom_size`（第 539–550 行）

**声明**: `UINT32 get_dev_eeprom_size(VOID *pvAd)`

**风险等级**: LOW

| 位置 | 问题 | 影响 |
|---|---|---|
| L543–L546 | 有 `physical_dev` NULL 检查，返回 0 | 安全 |

**结论**: 安全。

---

### 16. `get_dev_name_prefix`（第 553–596 行）

**声明**: `UCHAR *get_dev_name_prefix(RTMP_ADAPTER *pAd, INT dev_type)`

**风险等级**: CRITICAL

| 位置 | 问题 | 影响 |
|---|---|---|
| L557 | `hc_get_hw_band_idx(pAd)` 在 `pAd` 可能为 NULL 时被调用 — 此调用位于 L560 的 `physical_dev` NULL 检查之前 | 若 `pAd` 为 NULL，L557 已经解引用 NULL 指针，触发段错误 |
| L589 | `map->prefix[mac_ad_idx]` — `mac_ad_idx` 来自 `get_dev_config_idx(pAd)` 即 `pAd->dev_idx`，若该值 >= `CFG_WIFI_RAM_BAND_NUM` 则数组越界 | 带偏移量的越界读，返回值是指向未知内存的指针 |
| L567 | `dev_idx >= MAX_NUM_OF_INF` 检查使用 `MAX_NUM_OF_INF`，但 L583 用 `l1profile[dev_idx]` 索引（该数组大小为 `MAX_MULTI_CARD_NUM`）。若两常量不相等则越界 | 索引常量不一致导致潜在的数组越界访问 |

**结论**: **本文件最严重的风险点**。L557 在 NULL 检查之前调用了需要有效 `pAd` 的函数，路径上 NULL 直接导致内核崩溃。此外两处索引边界常量不匹配的风险 —— 若 `MAX_NUM_OF_INF > MAX_MULTI_CARD_NUM` 则 L583 数组越界。

---

### 17. `get_dev_l2profile`（第 598–636 行）

**声明**: `UCHAR *get_dev_l2profile(RTMP_ADAPTER *pAd)`

**风险等级**: CRITICAL

| 位置 | 问题 | 影响 |
|---|---|---|
| L602 | `PD_GET_CHIP_CAP_PTR(pAd->physical_dev)` — 无 `pAd->physical_dev` NULL 检查 | 若 `pAd` 或 `pAd->physical_dev` 为 NULL，直接崩溃 |
| L612 | `get_dev_config_idx(pAd)` — 无 `pAd` NULL 检查 | 同上，NULL 解引用 |
| L633 | `MTWF_PRINT("%s: Band%d: profile path=%s\n", __func__, band_idx, src)` — 若 `src` 为 NULL，`%s` 传 NULL 是 UB（C 标准） | 虽然部分实现打印 "(null)"，但不保证。可能导致内核 oops 或不稳定 |

**结论**: **没有任何 NULL 检查**。`physical_dev` 未被校验就被宏解引用。`%s` 传 NULL 不符合 C 标准。

---

### 18. `get_dev_profile_path`（第 638–650 行）

**声明**: `UCHAR *get_dev_profile_path(void *ph_dev_obj)`

**风险等级**: MEDIUM

| 位置 | 问题 | 影响 |
|---|---|---|
| L642 | `PD_GET_DEVICE_IDX(ph_dev_obj)` — 无 NULL 检查 | 若 `ph_dev_obj` 为 NULL，宏解引用 NULL 指针，内核崩溃 |
| L643 | `dev_idx >= MAX_MULTI_CARD_NUM` 检查在宏解引用之后 | 先解引用后检查，已来不及 |

**结论**: NULL 指针在边界检查之前已被宏解引用。应先做 NULL 检查再调用宏。

---

### 19. `ResetL1profile`（第 652–660 行）

**声明**: `INT ResetL1profile(INT idx)`

**风险等级**: LOW

| 位置 | 问题 | 影响 |
|---|---|---|
| L654 | 正确做了边界检查 | 安全 |

**结论**: 正确实现了边界检查。

---

### 20. `ShowL1profile`（第 662–684 行）

**声明**: `int ShowL1profile(RTMP_ADAPTER *pAd, RTMP_STRING *arg)`

**风险等级**: LOW

| 位置 | 问题 | 影响 |
|---|---|---|
| L672–L680 | 硬编码 `l1profile_attributes[0]`、`[2]`、`[3]`、`[4]`、`[5]` 索引 | 若 `l1profile_attributes` 表顺序被修改，输出字段将错位，但此表在同一文件中管理，脆而不危 |

**结论**: 结构脆弱但实际风险低。硬编码索引依赖静态数组布局。

---

### 21. `get_chipname`（第 695–704 行）

**声明**: `static RTMP_STRING *get_chipname(UINT32 chip_id)`

**风险等级**: LOW

| 位置 | 问题 | 影响 |
|---|---|---|
| L699 | `ARRAY_SIZE(chipname_table)` 正确，循环安全 | 安全 |

**结论**: 简单安全。

---

### 22. `llget_profile_setting`（第 706–825 行）— 核心函数

**声明**: `static NDIS_STATUS llget_profile_setting(struct physical_device *ph_dev, RTMP_STRING *buffer)`

**风险等级**: MEDIUM

| 位置 | 问题 | 影响 |
|---|---|---|
| L743 | `os_alloc_mem(NULL, (UCHAR **)&tmpbuf, MAX_PARAM_BUFFER_SIZE)` — 大块堆分配，低内存时可能失败 | 有 NULL 检查 (L744)，失败时正确返回，不影响状态 |
| L778–L779 | `snprintf(key, sizeof(key), "INDEX%d_%s", dev_idx, l1attr->name)` — key 仅 30 字节，若 `l1attr->name` 很长可能截断 | 当前 name 最长约 20 字符，加上 "INDEX0_" 前缀 ≈ 28，截断风险极低但存在 |
| L814 | `l1profile[dev_idx].valid = TRUE;` 设置在属性循环之后，但循环中有 `continue` 跳过的属性 | 部分属性未设置成功时仍标记 valid=TRUE，可能被视为完全配置 |
| L786–L791 | `RTMPGetKeyParameter` 找不到 key 时 `continue`，跳过该属性但不报错给上层 | 调用者认为配置加载成功，但部分属性未配置 |

**结论**: 本文件中错误处理最完善的函数（NULL 检查、范围检查、资源释放路径完整）。主要风险在于**部分配置被标记为完全有效**（L814），以及 key 缓冲区大小固定 30 字节的截断可能性。错误处理逻辑正确 —— err1/err2 标签路径均正确释放资源。

---

### 23. `reset_dev_l1profile`（第 827–835 行）

**声明**: `void reset_dev_l1profile(void *ph_dev_obj)`

**风险等级**: LOW

| 位置 | 问题 | 影响 |
|---|---|---|
| L831 | 有 NULL 检查 | 安全 |

**结论**: 安全。

---

### 24. `load_dev_l1profile`（第 837–857 行）

**声明**: `NDIS_STATUS load_dev_l1profile(void *ph_dev_obj)`

**风险等级**: LOW

| 位置 | 问题 | 影响 |
|---|---|---|
| L844 | `os_load_code_from_bin` — 文件可能不存在或读取失败 | 有 NULL 回退处理 (L845–L849)，fallback 到 `l1profile_default` |
| L853 | 释放检查：`buffer != ((RTMP_STRING *)l1profile_default)` 指针比较正确 | 安全释放 |
| L842 | `ph_dev_obj` 未做 NULL 检查即强制转型 | `llget_profile_setting` 内部会做 NULL 检查，所以即使 NULL 也不会崩溃 |

**结论**: 安全。文件加载失败有 fallback，释放检查正确。

---

### 25. `rt_profile_init`（第 859–864 行）

**声明**: `INT rt_profile_init(void)`

**风险等级**: LOW

| 位置 | 问题 | 影响 |
|---|---|---|
| L861 | `memcpy(l1profile, l1profile_template, sizeof(l1profile))` — 编译期确定大小 | 安全 |

**结论**: 简单安全。

---

### 26. `rt_profile_deinit`（第 866–868 行）

**声明**: `void rt_profile_deinit(void)`

**风险等级**: LOW

| 位置 | 问题 | 影响 |
|---|---|---|
| — | 空函数，无操作 | 如果将来需要释放资源却忘记实现，会导致泄漏。但当前文件没有动态分配的资源需要释放 |

**结论**: 空函数，当前安全。

---

## 关键风险模式汇总

### 模式 1：`strncpy` 不保证 null-terminate（CRITICAL）

**涉及函数**：
- `l1set_single_sku_path` (L408)
- `l1set_bf_sku_path` (L431)

**问题描述**：`strncpy(target, value, L2PROFILE_PATH_LEN - 1)` 在 `strlen(value) >= L2PROFILE_PATH_LEN - 1` 时不写 null-terminator。后续所有依赖字符串语义的操作（`strcmp` 等）都将读取越界。

**影响**：缓冲区 overread → 未定义行为，可能读取敏感内存数据或导致内核崩溃。

**修复建议**：在 `strncpy` 后显式写入 `target[L2PROFILE_PATH_LEN - 1] = '\0'`。

---

### 模式 2：NULL 解引用 — 检查顺序颠倒（CRITICAL）

**涉及函数**：
- `get_dev_name_prefix` (L557 vs L560)
- `get_dev_l2profile` (L602 — 无检查)
- `get_dev_profile_path` (L642 — 无检查)

**问题描述**：这三个函数在使用指针之前未充分验证其非 NULL 状态。最危险的是 `get_dev_name_prefix` —— 它在 NULL 检查 `pAd->physical_dev` 之前先调用了 `hc_get_hw_band_idx(pAd)`，若 `pAd` 为 NULL 则已崩溃。

**影响**：NULL 指针解引用 → 内核 oops / 系统崩溃。

---

### 模式 3：静默失败 / 部分成功（MEDIUM）

**涉及函数**：
- `l1set_profile_path` (L217)
- `l1set_eeprom_bin` (L249)
- `l1set_eeprom_default_bin_path` (L334)
- `llget_profile_setting` (L814)

**问题描述**：多个 setter 在收到超长输入时静默拒绝更新但仍返回 `NDIS_STATUS_SUCCESS`。`llget_profile_setting` 在部分属性未找到 key（`continue` 跳过）时仍将 `l1profile[dev_idx].valid` 设为 TRUE。

**影响**：调用者认为配置已成功应用，实际部分或全部未生效。后续行为基于错误的前提。

---

### 模式 4：索引常量不匹配（MEDIUM）

**涉及函数**：`get_dev_name_prefix` (L567 vs L583)

**问题描述**：`dev_idx` 边界检查使用 `MAX_NUM_OF_INF`，数组访问使用 `l1profile[dev_idx]`（大小 `MAX_MULTI_CARD_NUM`）。若两常量值不同，通过边界检查的 `dev_idx` 仍可越界访问数组。

**影响**：数组越界读 → 返回指向任意内存的指针 → 后续使用导致数据损坏或崩溃。

---

### 模式 5：`%s` 打印 NULL 指针（MEDIUM）

**涉及函数**：`get_dev_l2profile` (L633)

**问题描述**：在 `src == NULL` 分支的 fallback 路径中，`src` 被赋值为一个有效默认路径，不会进入 `%s` 传 NULL。但 L618-L631 的 fallback 逻辑依赖于 `switch(band_idx)` 的 `default` 分支。如果 `band_idx` 不是 BAND0/BAND1/BAND2 且在 default 之外没有覆盖，则 L604 的 error 分支不会设置 src。实际上 L604 error 分支只打印，不返回，所以如果 `band_idx >= chip_cap->hw_band_num` 且 `band_idx` 不在 BAND0/1/2 集合中，`src` 保持 NULL 并最终传给 `%s`。

**影响**：`%s` 传 NULL 在 C 标准中是未定义行为，内核环境可能触发故障。

---

### 模式 6：死代码与无用声明（LOW）

| 位置 | 内容 | 说明 |
|---|---|---|
| L42 | `#define BSSID_WCID_TO_REMOVE 1` | 本文件内无引用 |
| L462–L465 | `id_name_list[]` 静态数组 | 本文件内无引用 |
| L686–L693 | `chipname_table[]` 仅被 `get_chipname` 使用 | 但 `get_chipname` 是 static 且只在 `llget_profile_setting` 中被调用，非死代码 |

---

## 附录：函数清单速查

| # | 函数名 | 行号 | 返回类型 | 风险等级 | 主要问题 |
|---|---|---|---|---|---|
| 1 | `l1set_profile_path` | 201–230 | NDIS_STATUS | MEDIUM | 超长输入静默失败，截断无通报 |
| 2 | `l1set_eeprom_bin` | 233–263 | NDIS_STATUS | MEDIUM | 超长输入静默失败 |
| 3 | `l1set_eeprom_offset` | 265–290 | NDIS_STATUS | LOW | `os_str_tol` 解析失败静默转 0 |
| 4 | `l1set_eeprom_size` | 292–316 | NDIS_STATUS | LOW | `os_str_tol` 解析失败静默转 0 |
| 5 | `l1set_eeprom_default_bin_path` | 318–348 | NDIS_STATUS | LOW | 超长输入静默失败 |
| 6 | `l1set_ifname` | 350–390 | NDIS_STATUS | MEDIUM | 接口名截断无通报，多余 token 静默丢弃 |
| 7 | `l1set_single_sku_path` | 392–413 | NDIS_STATUS | **HIGH** | `strncpy` 不保证 null-terminate，buffer overread |
| 8 | `l1set_bf_sku_path` | 415–436 | NDIS_STATUS | **HIGH** | `strncpy` 不保证 null-terminate，buffer overread |
| 9 | `get_single_sku_path` | 467–479 | UCHAR * | LOW | 有 NULL 检查，安全 |
| 10 | `get_bf_sku_path` | 481–493 | UCHAR * | LOW | 有 NULL 检查，安全 |
| 11 | `get_dev_config_idx` | 495–498 | INT | LOW | 无 NULL 检查，但符合 accessor 惯例 |
| 12 | `get_dev_eeprom_default_bin_path` | 500–509 | UCHAR * | LOW | 有 NULL 检查，安全 |
| 13 | `get_dev_eeprom_binary` | 511–522 | RTMP_STRING * | LOW | 有 NULL 检查，安全 |
| 14 | `get_dev_eeprom_offset` | 525–536 | UINT32 | LOW | 有 NULL 检查，安全 |
| 15 | `get_dev_eeprom_size` | 539–550 | UINT32 | LOW | 有 NULL 检查，安全 |
| 16 | `get_dev_name_prefix` | 553–596 | UCHAR * | **CRITICAL** | NULL 解引用（L557 先于 L560），数组索引常量不匹配 |
| 17 | `get_dev_l2profile` | 598–636 | UCHAR * | **CRITICAL** | 无任何 NULL 检查，宏直接解引用，`%s` 传 NULL |
| 18 | `get_dev_profile_path` | 638–650 | UCHAR * | MEDIUM | 宏解引用在 NULL 检查之后执行，实际先解引用 |
| 19 | `ResetL1profile` | 652–660 | INT | LOW | 边界检查正确 |
| 20 | `ShowL1profile` | 662–684 | int | LOW | 硬编码 attributes 索引，脆弱但不危险 |
| 21 | `get_chipname` | 695–704 | RTMP_STRING * | LOW | 简单安全 |
| 22 | `llget_profile_setting` | 706–825 | NDIS_STATUS | MEDIUM | 部分属性未配置时仍标记 valid=TRUE，key 缓冲区 30 字节 |
| 23 | `reset_dev_l1profile` | 827–835 | void | LOW | 有 NULL 检查，安全 |
| 24 | `load_dev_l1profile` | 837–857 | NDIS_STATUS | LOW | 文件加载有 fallback，释放正确 |
| 25 | `rt_profile_init` | 859–864 | INT | LOW | 安全 |
| 26 | `rt_profile_deinit` | 866–868 | void | LOW | 空函数，安全 |

---

## 总结

本文件共审计 **26 个函数**（含 2 个仅声明无实现的空函数）。

**2 个 CRITICAL 风险**：

- `get_dev_name_prefix`（L553）：`hc_get_hw_band_idx(pAd)` 在 NULL 检查之前被调用，且索引边界常量 `MAX_NUM_OF_INF` 与数组实际大小 `MAX_MULTI_CARD_NUM` 可能不一致
- `get_dev_l2profile`（L598）：没有任何 NULL 检查，`PD_GET_CHIP_CAP_PTR` 直接解引用，`%s` 传 NULL 为 UB

**2 个 HIGH 风险**：

- `l1set_single_sku_path` 和 `l1set_bf_sku_path`：`strncpy` 不保证 null-terminate，后续 `strcmp` 触发 buffer overread

**5 个 MEDIUM 风险**：集中在静默失败模式（超长输入）、部分配置有效标记、索引常量不匹配。

当前风险评估建立在"驱动加载正常、所有设备初始化完成"的假设上。最危险的场景是在异常恢复路径或 probe 早期——此时指针可能为 NULL，配置未完全加载，CRITICAL 级别的函数若被调用将直接崩溃系统。
