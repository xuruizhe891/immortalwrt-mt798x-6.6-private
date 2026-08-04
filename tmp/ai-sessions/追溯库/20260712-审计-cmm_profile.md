# cmm_profile.c 全函数风险审计报告

- **文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/cmm_profile.c`
- **总行数**: 9,305
- **审计日期**: 2026-07-12
- **审计范围**: 全部非 static 函数 + 关键被调 static 函数
- **审计维度**: 返回值是否被检查 / 错误路径是否真实传播 / 解析失败是否通知调用者

---

## 1. 函数审计表

### 非 static（导出）函数

| 函数名 | 行号 | 行数 | 返回类型 | 风险等级 | 风险类型 | 证据 |
|---|---|---|---|---|---|---|
| `RTMPFindSection` | 42 | 13 | `RTMP_STRING*` | 低 | — | 返回 NULL 表示失败；所有调用者均检查返回值。 |
| `RTMPGetKeyParameter` | 79 | 77 | `INT` | 低 | — | 返回 FALSE 表示失败；所有调用者均检查返回值。内存释放完备。 |
| `edcca_mode_set_cfg` | 417 | 14 | `VOID` | 中 | 吞返回值 | VOID 函数。`rstrtok` 循环，`simple_strtol` 无错误检查。解析失败调用者无从知晓。 |
| `RTMPAddKeyParameter` | 454 | 14 | `INT` | 低 | — | `snprintf` 错误返回 FALSE。仅被同一文件内部调用且检查返回值。 |
| `RTMPSetKeyParameter` | 491 | 63 | `INT` | 低 | — | 多个错误路径均返回 FALSE，调用者可见。 |
| `RTMPGetKeyParameterWithOffset` | 576 | 93 | `INT` | 低 | — | 内存分配失败 / 解析失败均返回 FALSE；内存释放完备。 |
| `rtmp_band_index_get_by_order` | 1121 | 11 | `INT` | 低 | — | 纯逻辑函数，无错误可能。 |
| `RTMPSetSTASSID` | 4147 | 16 | `void` | 低 | — | 仅内存复制，无解析/分配，无失败路径。 |
| `RTMPSetSTAPassPhrase` | 4166 | 42 | `void` | 中 | 吞返回值 | `SetWPAPSKKey` 失败（ret=FALSE）后仅跳过密码存储。OWE 时将 ret 强制改为 TRUE。调用者无法知道密码是否有效。 |
| `RTMPSetCountryCode` | 4222 | 21 | `void` | 中 | 吞返回值 | 无效 country code（len!=2）仅设 `bCountryFlag=FALSE` 并日志。调用者无法区分有效/无效。 |
| `rtmp_set_pp_black_list` | 4246 | 16 | `void` | 中 | 吞返回值 | 越界 index 直接 return；无效 country code 仅日志。无错误传播。 |
| `RTMPSetPreProfileParameters` | 4512 | 19 | `NDIS_STATUS` | 中 | 假传播 | 内存分配失败返回 FAILURE。但 `MultiIntr` 解析失败时仅跳过配置，固定返回 SUCCESS。 |
| `rtmp_read_mgmt_pwr_parms_from_file` | 4534 | 27 | `void` | 中 | 吞返回值 | Key 不存在时 BssidNum 循环完全跳过，调用者无感知。 |
| `rtmp_read_ant_ctrl_parms_from_file` | 4564 | 89 | `void` | 中 | 吞返回值 | 输入格式错误仅日志 + `goto set_default` 或 `continue`。无错误传播。 |
| `rtmp_read_andlink_parms_from_file` | 4656 | 53 | `void` | 中 | 吞返回值 | Key 不存在时保持预设默认值(FALSE)。调用者无法区分配置缺失和故意关闭。 |
| `rtmp_read_ackcts_timeout_parms_from_file` | 4713 | 82 | `void` | 中 | 吞返回值 | 5 个 Key 各自独立；任一缺失时保持预设默认值。无错误传播。 |
| `rtmp_read_mlme_multiqueue_parms_from_file` | 4800 | 43 | `void` | 中 | 吞返回值 | Key 不存在时保持预设默认值。无错误传播。 |
| `rtmp_read_quick_channel_switch_parms_from_file` | 4846 | 51 | `void` | 中 | 吞返回值 | Key 不存在时走 else 分支启用默认值。调用者无法知道配置是否实际存在。 |
| **`RTMPSetProfileParameters`** | **5039** | **~3111** | **`NDIS_STATUS`** | **高** | **固定成功** | **核心风险函数。** 内存分配失败（L5068）返回 FAILURE。但 do-while(0) 块内**所有** `RTMPGetKeyParameter` 解析失败均只跳过对应配置块，块结束后**固定返回 `NDIS_STATUS_SUCCESS`**（L8149）。约 100+ 个解析项，任何一项失败不会影响最终返回值。调用者收到 SUCCESS 但配置可能是残缺的。 |
| `rtmp_read_wsc_user_parms` | 8153 | 101 | `void` | 中 | 吞返回值 | 4 个 WSC 参数解析各自独立；长度校验失败时 return，已设置的 flag 可能不被赋值。 |
| `rtmp_read_wsc_user_parms_from_file` | 8256 | 21 | `void` | 低 | — | 纯 wrapper，调用 `rtmp_read_wsc_user_parms`。 |
| `rtmp_read_cp_parms_from_file` | 8280 | 12 | `void` | 中 | 吞返回值 | Key 不存在时 `cp_support` 保持默认值。 |
| `rtmp_read_multi_cli_nums_eap_th_parms_from_file` | 8294 | 11 | `void` | 中 | 吞返回值 | Key 不存在时保持默认值。 |
| `rtmp_read_retry_parms_from_file` | 8307 | 67 | `void` | 中 | 吞返回值 | 格式错误时 return 但调用者无感知。Key 不存在时保持默认值。 |
| `rtmp_read_afc_device_type_param` | 8377 | 19 | `VOID` | 中 | 吞返回值 | `kstrtol` 失败或越界仅日志，字段不变。 |
| `rtmp_read_afc_dup_en_param` | 8399 | 13 | `VOID` | 中 | 吞返回值 | `kstrtol` 失败仅日志。 |
| `rtmp_read_afc_spectrum_type_param` | 8414 | 14 | `VOID` | 中 | 吞返回值 | 同前。 |
| `rtmp_read_afc_freq_range_param` | 8430 | 30 | `VOID` | 中 | 吞返回值 | `kstrtol` 失败时 return，但可能已有部分频率更新。部分更新+无错误传播。 |
| `rtmp_read_acs_after_afc_param` | 8462 | 15 | `VOID` | 中 | 吞返回值 | 同前。 |
| `rtmp_read_afc_opclass_131_param` | 8479 | 29 | `VOID` | 中 | 部分更新+吞返回值 | `kstrtol` 失败时 return，但在此之前可能已有部分 channel 更新成功。调用者收到不完整配置但无感知。 |
| `rtmp_read_afc_opclass_132_param` | 8510 | 30 | `VOID` | 中 | 同前 | 同 131。 |
| `rtmp_read_afc_opclass_133_param` | 8542 | 30 | `VOID` | 中 | 同前 | 同 131。 |
| `rtmp_read_afc_opclass_134_param` | 8574 | 29 | `VOID` | 中 | 同前 | 同 131。 |
| `rtmp_read_afc_opclass_135_param` | 8605 | 29 | `VOID` | 中 | 同前 | 同 131。 |
| `rtmp_read_afc_opclass_136_param` | 8636 | 29 | `VOID` | 中 | 同前 | 同 131。 |
| `rtmp_read_afc_opclass_137_param` | 8667 | 29 | `VOID` | 中 | 同前 | 同 131。 |
| `rtmp_read_afc_DGgain_offset_param` | 8698 | 14 | `VOID` | 中 | 吞返回值 | `kstrtol` 失败仅日志。 |
| `read_peak_adjust_cfg_from_file` | 8717 | 45 | `void` | 中 | 吞返回值 | 3 个 Key 解析各自独立；任一失败仅日志，字段不变。 |
| **`rtmp_read_physical_device_parms`** | **8764** | **380** | **`NDIS_STATUS`** | **高** | **假传播+栈残留** | 内存分配失败（L8778）返回 FAILURE。但：①所有后续解析项失败时仅 MTWF_PRINT，固定返回 SUCCESS（L9143）；②MacAddress 解析（L8823-8838）：invalid length/mac 时 `else` 分支跳过但 `Address` 数组未初始化→`PD_SET_ADMIN_ADDRESS` 可能写入栈上残留数据。 |
| `rtmp_read_fw_log_dump_parms_from_file` | 9147 | 44 | `void` | 中 | 吞返回值 | Key 不存在跳过。Mac 长度校验失败 return 但调用者无感知。 |
| `RTMPReadParametersHook` | 9195 | 28 | `NDIS_STATUS` | 低 | — | 正确传播 `RTMPSetProfileParameters` 的返回值。 |
| `RTMPPreReadProfile` | 9226 | 27 | `NDIS_STATUS` | 低 | — | 正确传播 `RTMPSetPreProfileParameters` 的返回值。 |
| `AP_WDS_KeyNameMakeUp` | 9256 | 11 | `VOID` | 低 | — | `snprintf` 错误仅日志，但缓冲区可能内容不完整。 |
| **`load_physical_device_profile`** | **9271** | **31** | **`NDIS_STATUS`** | **高** | **返回值丢弃** | **关键发现：** L9296 调用 `rtmp_read_physical_device_parms(ph_dev_obj, buffer)` 但**丢弃了返回值**。随后 L9297 无条件置 `retval = NDIS_STATUS_SUCCESS`。即使被调函数因内存分配失败返回 FAILURE，本函数依然返回 SUCCESS。 |

### 内部关键 static 函数（从导出函数调用，影响风险链路）

| 函数名 | 行号 | 风险等级 | 风险类型 | 说明 |
|---|---|---|---|---|
| `rtmp_read_ap_client_from_file` | 674 | 中 | 吞返回值 | static，APCLI 配置；Key 不存在时跳过 |
| `get_curr_wdev` | 1149 | 低 | — | 返回 NULL 表示未找到，调用者需检查（context 不明） |
| `read_he_param_from_file` | 1895 | 中 | 吞返回值 | static，被 `RTMPSetProfileParameters` 调用 |
| `read_vht_param_from_file` | 1538 | 中 | 吞返回值 | 同前 |
| `read_ht_param_from_file` | 2394 | 中 | 吞返回值 | 同前，约 470 行 |
| `read_txbf_param_from_file` | 3136 | 中 | 吞返回值 | 同前 |
| `read_mu_param_from_file` | 3622 | 中 | 吞返回值 | 同前 |
| `rtmp_read_dot11v_mbssid_cfg_from_file` | 4267 | 中 | 吞返回值 | VOID，解析失败仅跳过 |
| `rtmp_read_dot11v_mbssid_cfg_from_file_ext` | 4315 | 中 | 吞返回值 | VOID |
| `rtmp_read_6g_discov_cfg_from_file` | 4386 | 中 | 吞返回值 | VOID |

---

## 2. NDIS_STATUS_FAILURE 出现位置汇总

| 行号 | 函数 | 触发条件 | 是否真实传播 |
|---|---|---|---|
| 4521 | `RTMPSetPreProfileParameters` | tmpbuf 内存分配失败 | [正确] 是（调用者 `RTMPPreReadProfile` 检查） |
| 5068 | `RTMPSetProfileParameters` | tmpbuf 内存分配失败 | [正确] 是（调用者 `RTMPReadParametersHook` 检查） |
| 8778 | `rtmp_read_physical_device_parms` | tmpbuf 内存分配失败 | [错误] 否（调用者 `load_physical_device_profile` 丢弃返回值） |
| 9198 | `RTMPReadParametersHook` | retval 初始化值 | — 仅初始化 |
| 9229 | `RTMPPreReadProfile` | retval 初始化值 | — 仅初始化 |
| 9274 | `load_physical_device_profile` | retval 初始化值 | — 仅初始化 |
| 9286 | `load_physical_device_profile` | profile_path 未声明 | [正确] 是（在本函数内返回） |
| 9293 | `load_physical_device_profile` | 文件读取失败 | [正确] 是（在本函数内返回） |

---

## 3. 风险模式总结

### 模式 A：固定返回 SUCCESS（假传播）
`RTMPSetProfileParameters` 是最典型的例子——约 100+ 个配置项各自独立解析，但函数最终**无条件**返回 `NDIS_STATUS_SUCCESS`。任何一个配置项解析失败（Key 不存在、格式错误、值越界），调用者会收到 SUCCESS 但设备可能处于非预期配置状态。

### 模式 B：返回值被丢弃
`load_physical_device_profile` 在 L9296 调用 `rtmp_read_physical_device_parms(ph_dev_obj, buffer)` 后不使用返回值。后者的唯一错误出口（内存分配失败 L8778）被完全隐藏。

### 模式 C：VOID 函数的静默失败
32/44 个非 static 函数返回 `void`/`VOID`。其中绝大多数是配置解析函数。解析失败时仅有 DBGPRINT 输出，调用链路中没有任何机制可以感知。典型场景：
- Key 不存在 → 保持默认值，无任何提示
- 格式错误 → 仅日志，设备以后台假想值运行
- 部分更新 → 如 AFC opclass 解析中，第 N 个 channel 格式错误后 return，但前 N-1 个已写入

### 模式 D：校验仅在日志层
MacAddress 解析（L8823-8838、L8841-8857、L8859-8875）：长度/零地址校验失败时仅 `MTWF_PRINT`，然后跳过参数设置。但此时 `Address` 数组未初始化，存在**栈残留数据写回配置**的风险。

---

## 4. 审计汇总

| 指标 | 数值 |
|---|---|
| 审计非 static 函数总数 | **44** |
| 审计 static 函数（关键链路） | **10** |
| 高风险函数数 | **3** (`RTMPSetProfileParameters`, `rtmp_read_physical_device_parms`, `load_physical_device_profile`) |
| 中风险函数数 | **31** |
| 低风险函数数 | **10**（含纯 wrapper/无错误路径） |
| NDIS_STATUS_FAILURE 出现点 | 8 处（5 处真实返回，2 处仅初始化，1 处被丢弃） |
| VOID 返回函数占比 | 32/44 = **73%** |

---

## 5. 建议优先深追清单

| 优先级 | 函数 | 理由 |
|---|---|---|
| **P0** | `load_physical_device_profile` (9271) | 丢弃 `rtmp_read_physical_device_parms` 返回值，导致其唯一错误路径被隐藏。修正方案：检查并传播被调函数返回值。 |
| **P0** | `RTMPSetProfileParameters` (5039) | 核心函数，~3100行，无条件返回 SUCCESS。建议改为：跟踪是否有任何 `RTMPGetKeyParameter` 返回 FALSE 且对应 Key 是必须的，累积错误状态后返回 FAILURE。 |
| **P1** | `rtmp_read_physical_device_parms` (8764) | MacAddress 解析中 `Address` 未初始化问题；所有配置解析失败应至少有一个累计错误状态而非仅日志。 |
| **P1** | AFC opclass 系列函数 (131~137) | 8 个高度重复函数，部分更新风险一致。建议抽取公共 parser 函数并统一错误处理。 |
| **P2** | 全部 VOID 配置读取函数 | 考虑将关键配置读取函数改为返回 `NDIS_STATUS`，使调用者能感知解析失败。对于非关键配置，至少应在系统启动时输出汇总日志。 |
| **P2** | `AP_WDS_KeyNameMakeUp` (9256) | `snprintf` 失败后 buffer 内容不确定，可能在后续密钥操作中造成问题。 |
