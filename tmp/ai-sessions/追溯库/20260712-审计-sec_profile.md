# sec_profile.c 全函数风险审计报告

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/sec_profile.c`
**总行数**: 2,436
**函数总数**: 14
**审计日期**: 2026-07-12
**审计方法**: 逐函数 Read + 静态分析
**审计焦点**: `(void)` 强制丢弃返回值、DBGPRINT/MTWF_DBG 掩盖错误

---

## 一、`(void)` 强制丢弃返回值 — 合计 4 处

### 1. `FT_rtmp_read_parameters_from_file` — 第 2128 行
```c
(void)snprintf(tok_str, sizeof(tok_str), "FtMdId%d", Loop + 1);
```
**风险**: `snprintf` 返回值未检查。若 `Loop + 1` 的十进制表示超过 `tok_str` (16 字节)容量，字符串被截断，后续 `RTMPGetKeyParameter` 用截断后的 key 名去匹配配置，导致读不到预期的 `FtMdIdX` 字段，FT Mobility Domain ID 配置静默丢失。

### 2. `FT_rtmp_read_parameters_from_file` — 第 2170 行
```c
(void)snprintf(tok_str, sizeof(tok_str), "FtR0khId%d", Loop + 1);
```
**风险**: 同上，key 名截断导致 R0 Key Holder ID 配置静默丢失。

### 3. `Oce_read_parameters_from_file` — 第 2405 行
```c
(void)snprintf(tok_str, sizeof(tok_str), "OCE_ASSOC_RssiThres%d", Loop + 1);
```
**风险**: 同上，OCE RSSI 门限 key 名截断。

### 4. `Oce_read_parameters_from_file` — 第 2420 行
```c
(void)snprintf(tok_str, sizeof(tok_str), "OCE_ASSOC_RetryDelay%d", Loop + 1);
```
**风险**: 同上，OCE 重试延迟 key 名截断。

> **总结**: 4 处 `(void)snprintf` 均位于循环体内 (`Loop` 递增)，`Loop+1` 在多 BSS 场景 (如 8+ BSS) 下可能超过 `tok_str` 容量导致截断。正确的做法应是检查返回值并在截断时 `break` 或 `continue`。

---

## 二、MTWF_DBG 掩盖错误 — 合计 7 处

### 1. `read_sae_parma_from_file` — 第 314~319 行 (PweMethod 校验)
```c
if (pwe_method > MAX_PWE_METHOD) {
    MTWF_DBG(pAd, DBG_CAT_SEC, CATSEC_SAE, DBG_LVL_ERROR,
        "pwe method should not be %d", pwe_method);
}
sec_cfg->sae_cap.gen_pwe_method = pwe_method;
```
**问题**: 日志级别为 ERROR，但执行流**继续向下**，无效值仍被写入配置结构体。

### 2. `read_sae_parma_from_file` — 第 442~447 行 (SAEPK 有效性校验，AP 路径)
```c
if (sae_pk_en >= MAX_SAE_PK_EN) {
    MTWF_DBG(pAd, DBG_CAT_SEC, CATSEC_SAE, DBG_LVL_ERROR,
        "sae_pk_en should not be %d", sae_pk_en);
}
sec_cfg->sae_cap.sae_pk_en = sae_pk_en;
```
**问题**: 同上，无效值仍写入。

### 3. `read_sae_parma_from_file` — 第 459~464 行 (SAEPK 校验，STA 路径) — **BUG**
```c
UCHAR sae_pk_en = 0;       // 初始化为 0
// ← 遗漏了从 macptr 解析值的语句！
if (sae_pk_en >= MAX_SAE_PK_EN) { ... }  // 永远检查 0
sec_cfg->sae_cap.sae_pk_en = sae_pk_en;  // 永远写 0
```
**问题**: 与 AP 路径 (第 439~440 行) 不同，STA 路径缺少 `sae_pk_en = os_str_tol(macptr, 0, 10);`，导致 SAE-PK 配置在 STA 模式下**静默忽略**，始终为 0 (SAE_PK_DISABLE)。这是明显的 copy-paste 遗漏。

### 4. `read_sae_parma_from_file` — 第 497~502 行 (SAEPKInputMode 校验)
```c
if (key_input_mode >= MAX_SAE_PK_KEY_INPUT_MODE) {
    MTWF_DBG(pAd, DBG_CAT_SEC, CATSEC_SAE, DBG_LVL_ERROR,
        "key_input_mode should not be %d", key_input_mode);
}
sec_cfg->sae_cap.key_input_mode = key_input_mode;
```
**问题**: 同上，无效值写入。

### 5. `read_sae_parma_from_file` — 第 552~555 行 (文件打开失败)
```c
os_file_open(tmpbuf, (RTMP_OS_FD_EXT *)&srcf, O_RDONLY, 0);
if (srcf.Status)
    MTWF_DBG(pAd, DBG_CAT_SEC, CATSEC_SAE, DBG_LVL_ERROR,
        "Open file \"%s\" failed!\n", tmpbuf);
```
**问题**: 日志打印后**未 return/continue**，执行流进入 `else` 分支的 `os_file_read`，可能对无效 fd 进行读操作。正确的做法应是失败后跳过本次循环。

### 6. `FT_rtmp_read_parameters_from_file` — 第 2147~2149 行 (日志级别滥用)
```c
// 在 "mode == H" (十六进制成功路径) 下:
MTWF_DBG(pAd, DBG_CAT_PROTO, CATPROTO_FT, DBG_LVL_ERROR,
    "Invalid interface number (%s)(%04x).\n", value, hex_value);
```
**问题**: `DBG_LVL_ERROR` 用在**正常处理路径**上，混淆日志过滤。此处成功解析了十六进制值，日志信息却标为 ERROR，会在生产环境中触发错误告警误报。

### 7. `Oce_read_parameters_from_file` — 第 2340~2343 行 (FILS realms hash 校验失败)
```c
MTWF_DBG(NULL, DBG_CAT_PROTO, CATPROTO_OCE, DBG_LVL_ERROR,
    "Length of FilsRealmsHash or result is invalid !\n");
return;
```
**问题**: 校验失败时**直接 return** 退出整个函数，导致后续所有 OCE 参数 (`OCE_FILS_CACHE`, `OCE_RNR_SUPPORT`, `OCE_ASSOC_RssiThres`, `OCE_ASSOC_RetryDelay`) 均无法读取。局部校验失败不应导致全局配置中断，应改为 `continue`。

---

## 三、其他关键风险

### 3.1 `ReadWPAParameterFromFile` — STA 路径中 `tmpbuf` vs `macptr` 混用 (第 227~228 行)
```c
os_move_mem(pSecConfig->PSK, tmpbuf, strlen(tmpbuf));
pSecConfig->PSK[strlen(tmpbuf)] = '\0';
```
**分析**: 应使用 `macptr` (当前 token)，而非 `tmpbuf` (原始缓冲区)。由于 `rstrtok` 在第一次调用时将 `tmpbuf` 中的 `;` 替换为 `\0`，`strlen(tmpbuf)` 意外地返回第一个 token 长度。**功能上当前正确，但代码脆弱** — 若 `rstrtok` 实现变更或缓冲区管理方式变化，此处会成为引爆炸弹。在 AP 路径 (第 172~213 行) 中相同模式的代码使用了正确的 `macptr`，说明 STA 路径是 copy-paste 疏忽。

### 3.2 `ReadRadiusParameterFromFile` — 第 1197 行 `snprintf` 返回值未检查
```c
snprintf(tok_str, sizeof(tok_str), "RADIUS_Acct_Key%d", i + 1);
```
**风险**: 与其他 `snprintf` 调用不同 (如第 1090 行检查返回值)，此处直接丢弃返回值。构造的 key 名可能被截断。

### 3.3 `ReadRadiusParameterFromFile` — RADIUS 记账服务器索引硬编码 (第 1165、1184、1204 行)
```c
pSecConfig->radius_acct_srv_info[0].radius_port = ...;  /* TODO: idx */
// 以及
RADIUS_SRV_INFO *p_radius_srv_info = &pSecConfig->radius_acct_srv_info[0];  /* TODO: idx */
```
**分析**: 代码中有开发者留下的 `TODO: idx` 标记。RADIUS 记账服务器端口和密钥始终写入索引 0，多服务器场景下配置会互相覆盖。此问题同样存在于 `RADIUS_Acct_Port` 和 `RADIUS_Acct_Key` 的解析循环中。

### 3.4 `ReadSecurityParameterFromFile` — STA 路径 `Key%dStr%d` 使用了错误的索引变量 (第 1933~1935 行)
```c
for (staidx = 0; staidx < MAX_MULTI_STA; staidx++) {
    ret = snprintf(tok_str, sizeof(tok_str),
        "Key%dStr%d", idx + 1, i + 1);  // ← i，应为 staidx + 1
```
**分析**: 变量 `i` 在此处是上一段 AP 路径中的循环变量残留值 (来自第 1879 行 `for (i = 0, macptr = ...)`)。这导致 `Key%dStr%d` 的第二个 `%d` 始终使用同一个固定值，而非当前的 `staidx`。**对于多 STA 场景，只有第一个 STA 能正确读取到 WEP 密钥串，后续 STA 的 key 名错误，读取失败，密钥配置为空。**

### 3.5 `rtmp_read_pmf_parameters_from_file` — STA 初始化路径使用未填充的 `tmpbuf` (第 1608 行)
```c
for (staidx = 0, macptr = rstrtok(tmpbuf, ";"); ...)
```
**分析**: STA 路径的 PMF 初始化循环直接对 `tmpbuf` 调用 `rstrtok`，但此前没有 `RTMPGetKeyParameter` 调用填充 `tmpbuf`。若处于纯 STA 模式 (AP 路径未执行)，`tmpbuf` 内容来自上一个调用者残留数据，`rstrtok` 行为不可预测。

### 3.6 `insert_pwd_id` — 缺乏输入长度校验 (第 262~273 行)
```c
os_alloc_mem(NULL, (UCHAR **)&pwd_id_ins, sizeof(struct pwd_id_list));
...
len = strlen(pwd);
os_move_mem(pwd_id_ins->pwd, pwd, len);
pwd_id_ins->pwd[len] = '\0';
```
**分析**: 未检查 `pwd`/`pwd_id` 长度是否超过 `pwd_id_list` 结构体中对应字段的缓冲区大小。若配置文件中 PWDID 字段超长，导致栈/堆缓冲区溢出。`os_move_mem` 是无界拷贝，依赖源字符串的 `strlen` 决定拷贝量而非目标缓冲区容量。

### 3.7 `insert_pwd_id` — 指针类型转换 (第 262 行)
```c
os_alloc_mem(NULL, (UCHAR **)&pwd_id_ins, sizeof(struct pwd_id_list));
```
**分析**: 将 `RTMP_STRING **` (即 `char **`) 强制转换为 `UCHAR **`，违反 strict-aliasing 规则。在 `-fstrict-aliasing` 优化下可能会产生未定义行为。

---

## 四、各函数风险矩阵

| # | 函数名 | 行范围 | `(void)`丢弃 | MTWF_DBG掩盖 | 其他风险 | 综合等级 |
|---|--------|--------|:-----------:|:----------:|:--------:|:-------:|
| 1 | `ReadWPAParameterFromFile` | 27–233 | 0 | 0 | 1 (macptr/tmpbuf混淆) | **MEDIUM** |
| 2 | `insert_pwd_id` | 237–277 | 0 | 0 | 2 (无界拷贝、别名违规) | **MEDIUM** |
| 3 | `rm_new_line` | 279–291 | 0 | 0 | 0 | **NONE** |
| 4 | `read_sae_parma_from_file` | 293–745 | 0 | 5 | 1 (STA SAE-PK遗漏解析) | **HIGH** |
| 5 | `ReadRadiusParameterFromFile` | 749–1217 | 0 (1次无显式cast) | 0 | 3 (snprintf未检、TODO索引) | **MEDIUM** |
| 6 | `ReadApcliSecParameterFromFile` | 1221–1442 | 0 | 0 | 1 (死变量) | **LOW** |
| 7 | `ReadWDSSecParameterFromFile` | 1446–1537 | 0 | 0 | 0 | **LOW** |
| 8 | `rtmp_read_pmf_parameters_from_file` | 1557–1638 | 0 | 0 | 1 (STA残留tmpbuf) | **MEDIUM** |
| 9 | `read_bcn_prot_parma_from_file` | 1642–1676 | 0 | 0 | 0 | **NONE** |
| 10 | `read_ocv_parma_from_file` | 1680–1716 | 0 | 0 | 0 | **NONE** |
| 11 | `read_td_parma_from_file` | 1718–1752 | 0 | 0 | 0 | **NONE** |
| 12 | `ReadSecurityParameterFromFile` | 1754–1999 | 0 | 0 | 1 (STA Key%dStr%d索引错) | **MEDIUM** |
| 13 | `FT_rtmp_read_parameters_from_file` | 2014–2187 | **2** | 1 (日志级别误用) | 0 | **MEDIUM** |
| 14 | `Oce_read_parameters_from_file` | 2192–2431 | **2** | 1 (过早return) | 0 | **MEDIUM** |

---

## 五、优先级排序（按修复紧迫性）

| 优先级 | 函数 | 问题 | 影响 |
|--------|------|------|------|
| **P0** | `read_sae_parma_from_file` | STA 路径 SAE-PK 配置静默丢失 (第 459 行缺失赋值) | STA 模式下 SAE-PK 功能完全不可用 |
| **P1** | `ReadSecurityParameterFromFile` | STA 路径 WEP Key 索引用 `i` 而非 `staidx` (第 1935 行) | 多 STA 场景 WEP 密钥配置异常 |
| **P1** | `ReadRadiusParameterFromFile` | RADIUS 记账多服务器索引始终写 [0] (3 处 TODO) | 记账多服务器配置不生效 |
| **P2** | `read_sae_parma_from_file` | 多处校验失败后仍写入无效配置 (第 314, 442, 497 行) | 配置静默接受非法值 |
| **P2** | `read_sae_parma_from_file` | 文件打开失败后继续读取 (第 552~555 行) | 可能对无效 fd 操作导致 crash |
| **P2** | `FT_rtmp_read_parameters_from_file` + `Oce_read_parameters_from_file` | 4 处 `(void)snprintf` (第 2128, 2170, 2405, 2420 行) | 多 BSS 场景下 key 名截断导致配置丢失 |
| **P2** | `insert_pwd_id` | 无界 `os_move_mem` (第 268, 272 行) | 超长 PWDID 导致堆缓冲区溢出 |
| **P3** | `rtmp_read_pmf_parameters_from_file` | STA 路径使用未填充的 `tmpbuf` (第 1608 行) | 纯 STA 模式下 PMF 初始化循环行为未定义 |
| **P3** | `ReadWPAParameterFromFile` | STA 路径 `tmpbuf` vs `macptr` 混用 (第 227 行) | 代码脆弱，依赖 rstrtok 内部行为 |
| **P3** | `Oce_read_parameters_from_file` | FILS realms hash 校验失败直接 return (第 2342 行) | 局部失败中断全局 OCE 配置 |
| **P4** | `FT_rtmp_read_parameters_from_file` | 十六进制解析成功路径误用 DBG_LVL_ERROR (第 2147 行) | 日志告警误报 |
| **P4** | `ReadApcliSecParameterFromFile` | 2 处未使用的 `orig_tmpbuf` 赋值 (第 1237, 1249 行) | 死变量，无功能影响 |

---

## 六、总结

- **`(void)` 丢弃**: 4 处，均位于最后两个函数 (`FT_rtmp_read_parameters_from_file`、`Oce_read_parameters_from_file`)，全部是 `snprintf` 返回值被强制丢弃。
- **MTWF_DBG 掩盖错误**: 7 处，集中在 `read_sae_parma_from_file` (5 处)，模式为 "打印 ERROR 日志后继续执行不归路/写入无效值"。
- **P0 级缺陷**: 1 个 — `read_sae_parma_from_file` STA 路径 SAE-PK 解析遗漏，导致 STA 模式 SAE-PK 功能完全静默失效。
- **P1 级缺陷**: 2 个 — WEP 多 STA 索引错误、RADIUS 记账多服务器索引问题。
- **代码习惯**: 全文件 `(void)` 与 `snprintf` 返回值检查未统一，部分路径检查、部分路径丢弃，反映出缺乏一致的代码规范。

---

*审计结束。本报告基于静态分析，建议修复后对 P0/P1 做功能回归测试。*
