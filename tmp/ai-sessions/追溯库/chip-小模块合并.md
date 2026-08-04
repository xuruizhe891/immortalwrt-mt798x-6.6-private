# 追溯：chip/ 小模块合并（MCU FDB + WiFi MD Coex + SER）

> 追溯日期：2026-07-11
> 目标分支：`main`
> 范围：`package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/` 下 4 个小模块文件（共 1962 行）

---

## 文件 1：`chip/mcu/mt_fdb.c`（720 行）

### 概览

FDB（Firmware Debug Bridge）调试接口层。通过 Host 侧 CR（Control Register）访问 MCU FW 的 debug probe 引擎，实现断点、单步、内存读写、寄存器查看、Call Trace 导出等功能。全文件受 `#ifdef MT_FDB` 保护。

### 结构体与数据

| 符号 | 行号 | 说明 |
|---|---|---|
| `di_cmds[]` | 48–85 | 外部调试命令表（DIC_xxx），29 项。含名称、参数数量、是否中断、pre/post handler |
| `intern_cmds[]` | 87–90 | 内部调试命令（IC_CALL_TRACE / IC_CALL_HELP），2 项 |
| `cr_mapping[]` | 92–111 | MCU CR 寄存器名称到索引的映射：PC、PSW、R28…R31，共 18 个 |
| `symbol_map[]` | 372–501 | Bora CL51004 符号表，129 个地址-名称对，用于 SER dump 时读取全局变量 |

### 函数清单

#### CR 基础访问（3 个）

| 函数 | 行号 | 说明 |
|---|---|---|
| `HostAccessFwCr()` | 27–37 | 通过 `RTMP_IO_READ32/WRITE32` 访问 FW CR（控制寄存器），`CR_OP_READ`/`CR_OP_WRITE`。入参 4 个。 |
| `write_cr()` | 196–198 | 封装 `HostAccessFwCr` 写操作，2 参（addr, val）。 |
| `read_cr()` | 200–202 | 封装 `HostAccessFwCr` 读操作，2 参（addr），返回 val。 |

#### 调试命令执行（5 个）

| 函数 | 行号 | 说明 |
|---|---|---|
| `debug_probe_cmd()` | 225–273 | 核心命令执行：设置 arg0/arg1 → 写 CMD 寄存器 → 中断触发（可选）→ 轮询等待 done → 读 ret0/ret1 → 调用 post handler。含 busy-wait 循环。 |
| `intern_debug_probe_cmd_call()` | 288–317 | 内部调用的包装：解析 arg0/arg1 字符串为整数 → 在 `di_cmds[]` 中查找 cmd_id → 调用 `debug_probe_cmd()`。返回值 0。 |
| `intern_cmd()` | 204–210 | 内部命令执行：调用 pre/post handler，跳过 CR 交互。 |
| `get_cmd_done_cnt()` | 212–214 | 从 `DI_STATUS_REG` 读取命令完成计数。 |
| `is_cmd_done()` | 221–223 | 检查命令是否完成：本地计数 +1 与 HW 计数比较。 |

#### MCU CR 映射（3 个）

| 函数 | 行号 | 说明 |
|---|---|---|
| `mcu_cr_mapping()` | 115–129 | 字符串 → CR 索引。匹配 `cr_mapping[]` 和 "ITYPE"。 |
| `get_cpu_reg_pre()` | 131–133 | 读寄存器前置处理：将 arg0_str 转为 CR 索引。 |
| `set_cpu_reg_pre()` | 135–137 | 写寄存器前置处理：同上。 |

#### Post-handler（3 个）

| 函数 | 行号 | 说明 |
|---|---|---|
| `get_cpu_reg_post()` | 139–141 | 读寄存器后置处理：空（注释掉的 printk）。 |
| `single_step_post()` | 143–145 | 单步后读取 PC 寄存器。 |
| `memory_read_post()` | 147–149 | 内存读后置处理：空。 |

#### Dump / Trace（3 个）

| 函数 | 行号 | 说明 |
|---|---|---|
| `dump_call_trace()` | 151–194 | 打印 MCU call trace：先打印全部上下文 CR（R0–R31, PSW, PC），再读 SP 回溯 STACK_DEPTH 层栈内容。调用 `intern_debug_probe_cmd_call()`。 |
| `n9_dump()` | 503–575 | N9 MCU 完整 dump：assert/exception 检查 → call trace → PC 采样（最多 10 次）→ SER 触发原因 → PSE/PLE/LMAC 状态 → symbol_map 全部读出。 |
| `cr4_dump()` | 611–704 | CR4 MCU dump：HeartBeat → Task/PC（读 3 次确认）→ Packet monitor → Exception → SER → PDMA1 → PDMA2 状态。 |

#### 使能 / 帮助（2 个）

| 函数 | 行号 | 说明 |
|---|---|---|
| `fdb_enable()` | 319–342 | FDB 使能序列：写两次 0x1101 + 中断 → 设断点 at 0x2860 (cos_assert)。硬编码时序。 |
| `print_help_msg()` | 275–286 | 打印 di_cmds 和 intern_cmds 帮助信息。 |

#### DEBUGFS 入口（2 个）

| 函数 | 行号 | 说明 |
|---|---|---|
| `show_fdb_n9_log()` | 706–710 | 调用 `n9_dump()`，返回 TRUE。作为 debugfs / proc 入口。 |
| `show_fdb_cr4_log()` | 713–717 | 调用 `cr4_dump()`，返回 TRUE。 |

### 辅助函数

| 函数 | 行号 | 说明 |
|---|---|---|
| `increase_cmd_done_cnt()` | 216–219 | 本地完成计数 +1，掩码截断。 |

### 编译条件

- 外层：`#ifdef MT_FDB`（行 22）— 整个文件
- `#if (LINUX_VERSION_CODE >= KERNEL_VERSION(3,10,14))`（行 295）— 分支 `kstrtoul` vs `strict_strtoul`

### 依赖

- `mcu/mt_fdb.h`（di_cmds/intern_cmds 枚举定义、宏定义：`DI_CMD_REG`、`DI_ARG0_REG`、`DI_STATUS_REG`、`DI_RET0_REG`、`DI_IRQ_REG`、`DI_STATUS_CMD_DONE_CNT_MASK`、`PREFIX_PRINTF`、`PRINT_CONTEXT_CR_T32`、`CONTEXT_NUM`、`NDS32_SR_ITYPE`、`WAIT_RET_US`、`STACK_DEPTH`、`CMD_STR_LEN`）
- `rt_config.h`（`RTMP_ADAPTER`、`RTMP_IO_READ32`/`WRITE32`、`RtmpusecDelay`、`RtmpOsMsDelay`）

### 合并建议

- **独立性高**：全文件受 `#ifdef MT_FDB` 保护，与其它文件无编译耦合（仅通过 `mt_fdb.h` 交换枚举定义）。
- **可归入** `chip/mcu/` 下的 `mt_mcu_dbg.c` 或独立保留。若合并到已有 MCU 调试文件，需注意 `symbol_map[]` 为 Bora CL51004 专用符号表，应条件编译隔离。
- **CR 地址硬编码**：`N9_SER_TRIGGER_REASON`、`N9_PSE_SPARE_DUMMY_CR1/2/3` 应在合并时集中到 CR 头文件。

---

## 文件 2：`chip/mcu/wifi_md_coex.c`（168 行）

### 概览

WiFi 与 Modem（MD，蜂窝基带）共存（Coexistence）处理模块。通过 IDC（Inter Device Coexistence）机制协调 WiFi 和 LTE/NR 频段冲突。全文件受 `#ifdef WIFI_MD_COEX_SUPPORT` 保护。

### 函数清单

| 函数 | 行号 | 可见性 | 说明 |
|---|---|---|---|
| `Coex_IDC_Info_Handle()` | 10–14 | 全局 | 处理 FW 上报的 IDC 信息事件，`NdisCopyMemory` 到 `pAd->idcInfo`。 |
| `update_idc_state()` | 17–39 | static | 更新 IDC 状态：使能时查询 LTE 安全信道；禁用时清除所有 unsafe 信息（bitmask 填 0xFF）。 |
| `Set_Idc_TxPwrBackOff()` | 41–58 | 全局 | iwpriv 入口：设置 IDC TX 功率回退阈值。调用 `MtCmdIdcSetTxPwrLimit()`。 |
| `Set_Idc_State()` | 61–82 | 全局 | iwpriv 入口：设置 IDC 使能/禁用。调用 `update_idc_state()`。 |
| `Show_Idc_Info()` | 85–153 | 全局 | iwpriv 入口：显示 IDC 状态。查询并打印 LTE/NR 频段、信道 bitmask、TDM/FDM 方案、功率标志。 |
| `init_wifi_md_coex()` | 156–159 | 全局 | COEX 初始化：调用 `MtCmdIdcStateUpdate()`。 |
| `deinit_wifi_md_coex()` | 162–165 | 全局 | COEX 反初始化：置 `idcState = FALSE`。 |

### 外部调用链

| 调用 | 被调函数 | 说明（边界） |
|---|---|---|
| `MtCmdIdcStateUpdate()` | → FW CMD 路径 | 闭源/ops 边界（`chip_ops->MtCmdIdcStateUpdate`） |
| `MtCmdIdcSetTxPwrLimit()` | → FW CMD 路径 | 闭源/ops 边界 |
| `MtCmdIdcInfoQuery()` | → FW CMD 路径 | 闭源/ops 边界 |
| `HW_QUERY_LTE_SAFE_CHANNEL()` | → HW 查询 | 宏调用，追到 `hw_ctrl.h` |

### 编译条件

- 外层：`#ifdef WIFI_MD_COEX_SUPPORT`（行 5）— 整个文件

### 依赖

- `rt_config.h`（`RTMP_ADAPTER`、`struct COEX_IDC_INFO`）
- `hw_ctrl.h`（`HW_QUERY_LTE_SAFE_CHANNEL`、`MtCmdIdc*` 系列声明）

### 合并建议

- **体积小（168 行）、职责单一**，非常适合合并到同目录下另一个 MCU 功能文件（如 `mt_mcu_cmd.c` 或新建 `mt_mcu_coex.c`）。
- 若合并到 `mt_fdb.c` **不合适**（FDB 是调试功能，coex 是运行时功能，条件编译宏不同）。
- 建议独立保留为 `mcu/mt_mcu_coex.c` 或合并到更大的 MCU 功能文件，注意保持 `#ifdef WIFI_MD_COEX_SUPPORT` 条件编译区域。

---

## 文件 3：`chip/mt7990/mt7990_ser.c`（538 行）

### 概览

MT7990 芯片的 SER（Software Error Recovery）状态机实现。支持 Level 1.0（完整 PDMA 重新初始化）、Level 10.0（Ethernet handler 恢复）、Level 0.5（WF Reset）、Level 0.0（空桩）四档 SER 级别。全文件受双重保护：`#ifdef MT7990` + `#ifdef ERR_RECOVERY`。

### 函数清单

#### SER Level 1.0 主状态机（1 个）

| 函数 | 行号 | 说明 |
|---|---|---|
| `mt7990_ser_1_0_v1()` | 27–307 | 核心 SER 状态机（~280 行）。7 个状态：`SER_LV_1_0_STATE_STOP_IDLE` → `STOP_IDLE_DONE` → `STOP_PDMA0_PRE`(FE recover) → `STOP_PDMA0` → `RESET_PDMA0` → `WAIT_N9_NORMAL` → `EVENT_REENTRY`（异常回退）。每个状态按 event 位掩码驱动跃迁。 |

**状态机跃迁详细：**

| 状态 | Event 触发 | 动作 |
|---|---|---|
| `STOP_IDLE` / `EVENT_REENTRY` | `SER_LV_1_0_EVT_STOP_PDMA` | 停止 PDMA → 退出 tasklet → 发送 STOP_DONE → IO 开关切换（100ms 延迟）→ 递归重入 |
| `STOP_IDLE_DONE` | `FE_RESET_DONE` 或自动 | 分支：`MTK_FE_RESET_RECOVER` 时等待 FE 通知 → `STOP_PDMA0_PRE` 或 `STOP_PDMA0` |
| `STOP_PDMA0` | `SER_LV_1_0_EVT_RESET_DONE` | 退出队列 → 设置 DMA TK → 重建队列和 tasklet → 恢复标志 → ack INIT_DONE |
| `RESET_PDMA0` | `SER_LV_1_0_EVT_RECOVERY_DONE` | ack RECV_DONE |
| `WAIT_N9_NORMAL` | `N9_NORMAL_STATE` 或 `STOP_PDMA`(重入) | 发送 BAR → 更新 Beacon → 释放超时定时器 → 通知 Hwifi。重入时记录时间戳并 dump log |

#### SER Level 10.0 / 0.5 / 0.0（3 个）

| 函数 | 行号 | 说明 |
|---|---|---|
| `mt7990_ser_10_0_v1()` | 309–326 | Level 10.0：调用 `UniCmdSER(SER_SET_ETH_HANDLER_RECOVER)` 恢复 Ethernet handler。 |
| `mt7990_ser_0_5_v1()` | 329–359 | Level 0.5：WF Reset。统计 WA/WM/WO 复位计数 → 调用 `wf_reset_func()`。仅 `#ifdef WF_RESET_SUPPORT` 下执行实际复位。 |
| `mt7990_ser_0_0_v1()` | 361–373 | Level 0.0：空桩，只打印日志。 |

#### SER 状态寄存器 dump（1 个）

| 函数 | 行号 | 说明 |
|---|---|---|
| `mt7990_dump_ser_stat()` | 375–474 | 读取并打印 SER 状态：PLE/PSE/LMAC/WFDMA 错误寄存器（`cr_list[]`、13 项）+ DMA CR 互通寄存器（`dma_cr_list[]`、12 项）+ WAR 信息（`war_list_e1/e2`，当前均为空）。 |

#### FE Reset（2 个，`#ifdef MTK_FE_RESET_RECOVER`）

| 函数 | 行号 | 说明 |
|---|---|---|
| `mt7990_fe_reset()` | 477–510 | FE 复位：`SER_FE_STOP` 时关流量（`SER_ACTION_SET_TRAFFIC=0`），`SER_FE_START` 时开流量（`SER_ACTION_SET_TRAFFIC=1`）。 |
| `mt7990_fe_wdma_reset()` | 512–531 | FE WDMA 复位：`SER_FE_STOP` 时触发 `UniCmdSER(SER_SET_ETH_HANDLER_RECOVER)`。 |

### 编译条件

- `#ifdef MT7990`（行 19）— 芯片选择
- `#ifdef ERR_RECOVERY`（行 26）— 错误恢复功能总开关
- `#ifdef CONFIG_ATE`（行 56）— ATE 模式下跳过
- `#ifdef MTK_FE_RESET_RECOVER`（行 137、152、175、290、476）— FE 协同复位
- `#ifdef WF_RESET_SUPPORT`（行 336）— WF Reset 路径

### 依赖

- `rt_config.h`（`RTMP_ADAPTER`、`ser_cb_t` 等 SER 基础结构）
- `mt7990_ser.h`（SER 状态/事件枚举）
- `mt7990_coda/wf_cr_sw_def.h`（SER 状态 CR 地址定义：`WF_SW_DEF_CR_SER_STATUS_ADDR` 等）
- `chip/mt7990_cr.h`（DMA CR 地址：`WF_MCU_WA_CIRQ_IRQ_MASK_ADDR` 等）
- `err_recovery.h`（`ser_ack_event`、`ser_tans_ser_state`、`ser_get_time` 等 SER 基础设施函数声明）
- `fe_reset.h`（`UniCmdSER` 等 FE 复位接口）

### 合并建议

- **芯片专用**：MT7990 和 MT7992 的 SER 逻辑结构几乎相同，差异仅在芯片名和 CR 地址定义。两者合并到一个共享文件（如 `chip/mt_ser_common.c`）可以消除大量重复。
- **可提取共性**：状态机骨架（`mt7990_ser_1_0_v1` 与 `mt7992_ser_1_0_v1` 完全相同）、dump 函数结构、FE reset 函数结构，差异仅 CR 地址和芯片宏名。可用 `#if defined(MT7990) || defined(MT7992)` 合并。
- **注意条件编译区域**：`#ifdef CONFIG_ATE`、`#ifdef MTK_FE_RESET_RECOVER`、`#ifdef WF_RESET_SUPPORT` 三个区域跨越函数边界，合并时需小心保持。

---

## 文件 4：`chip/mt7992/mt7992_ser.c`（536 行）

### 概览

MT7992 芯片的 SER 实现。与 `mt7990_ser.c` **结构完全相同**，函数签名和状态机逻辑一致，仅芯片名替换为 mt7992。

### 函数清单

| 函数 | 对应 mt7990 版本 | 行号 | 差异说明 |
|---|---|---|---|
| `mt7992_ser_1_0_v1()` | `mt7990_ser_1_0_v1()` | 27–306 | 无功能差异。递归调用改为 `mt7992_ser_1_0_v1()`。芯片 CR 偏置由 `mt7992_cr.h` 决定。 |
| `mt7992_ser_10_0_v1()` | `mt7990_ser_10_0_v1()` | 308–325 | 无差异。 |
| `mt7992_ser_0_5_v1()` | `mt7990_ser_0_5_v1()` | 328–358 | 无差异。 |
| `mt7992_ser_0_0_v1()` | `mt7990_ser_0_0_v1()` | 360–372 | 无差异。 |
| `mt7992_dump_ser_stat()` | `mt7990_dump_ser_stat()` | 374–473 | 无差异（寄存器名相同，地址由各自 coda 头文件定义）。 |
| `mt7992_fe_reset()` | `mt7990_fe_reset()` | 476–509 | 无差异。 |
| `mt7992_fe_wdma_reset()` | `mt7990_fe_wdma_reset()` | 511–530 | 无差异。 |

### 差异点

| 方面 | mt7990_ser.c | mt7992_ser.c |
|---|---|---|
| 芯片条件宏 | `#ifdef MT7990` | `#ifdef MT7992` |
| 芯片版本检查 | `MTK_REV_ET(ad, MT7990, MT7990E1)` | `MTK_REV_ET(ad, MT7992, MT7992E1)` |
| SER 头文件 | `mt7990_ser.h` | `mt7992_ser.h` |
| coda CR 头文件 | `mt7990_coda/wf_cr_sw_def.h` | `mt7992_coda/wf_cr_sw_def.h` |
| CR 地址头文件 | `chip/mt7990_cr.h` | `chip/mt7992_cr.h` |
| 总行数 | 538 | 536（差 2 行，空白行差异） |

---

## 合并后目标文件结构建议

### 方案 A：按芯片模块独立（保留现状）

```
chip/mcu/
├── mt_fdb.c              // 保留独立（MT_FDB 条件编译）
├── mt_mcu_coex.c         // 可从 wifi_md_coex.c 重命名（WIFI_MD_COEX_SUPPORT）
chip/mt7990/
└── mt7990_ser.c          // 保留独立（MT7990 + ERR_RECOVERY）
chip/mt7992/
└── mt7992_ser.c          // 保留独立（MT7992 + ERR_RECOVERY）
```

### 方案 B：MCU 小模块合并（建议）

```
chip/mcu/
├── mt_fdb.c              // 保留独立
├── mt_mcu_coex.c         // 重命名 wifi_md_coex.c，保持独立性
```

SER 部分不跨芯片合并（CR 地址差异大、条件编译链深）。

### 方案 C：SER 跨芯片去重（仅 mt7990 + mt7992）

```
chip/mt_ser.c             // 新建公共 SER 文件
                          // #if defined(MT7990) || defined(MT7992)
                          // mtxxx_ser_1_0_v1 → mt_ser_1_0_v1 等
chip/mt7990/mt7990_ser.c  // 可删除，或保留为空桩 link
chip/mt7992/mt7992_ser.c  // 同上
```

---

## 重复代码定量分析

| 重复块 | 行数 | 涉及文件 | 重复度 |
|---|---|---|---|
| `mt7990_ser_1_0_v1` / `mt7992_ser_1_0_v1` | ~280 行 | mt7990_ser.c + mt7992_ser.c | **100%（仅芯片名尾缀不同）** |
| `mt7990_ser_10_0_v1` / `mt7992_ser_10_0_v1` | ~18 行 | 同上 | 100% |
| `mt7990_ser_0_5_v1` / `mt7992_ser_0_5_v1` | ~30 行 | 同上 | 100% |
| `mt7990_ser_0_0_v1` / `mt7992_ser_0_0_v1` | ~13 行 | 同上 | 100% |
| `mt7990_dump_ser_stat` / `mt7992_dump_ser_stat` | ~100 行 | 同上 | 95%（芯片版本检查行不同） |
| `mt7990_fe_reset` / `mt7992_fe_reset` | ~36 行 | 同上 | 100% |
| `mt7990_fe_wdma_reset` / `mt7992_fe_wdma_reset` | ~22 行 | 同上 | 100% |

**累计重复：约 499 行 / 1074 行（mt7990_ser.c + mt7992_ser.c 中 534 行可共享）**

---

## 条件编译宏出现位置汇总

| 宏 | 所在文件 | 行号范围 | 作用域 |
|---|---|---|---|
| `MT_FDB` | mt_fdb.c | 22–719 | 整个文件 |
| `WIFI_MD_COEX_SUPPORT` | wifi_md_coex.c | 5–167 | 整个文件 |
| `MT7990` | mt7990_ser.c | 19 | 文件级编译开关 |
| `MT7992` | mt7992_ser.c | 19 | 文件级编译开关 |
| `ERR_RECOVERY` | mt7990_ser.c / mt7992_ser.c | 26–536 | 整个 SER 代码块 |
| `CONFIG_ATE` | mt7990_ser.c / mt7992_ser.c | 56–62 | ATE 跳过 |
| `MTK_FE_RESET_RECOVER` | mt7990_ser.c / mt7992_ser.c | 137,152,175,290,476 / 同 | FE 复位代码块 |
| `WF_RESET_SUPPORT` | mt7990_ser.c / mt7992_ser.c | 336–353 / 同 | Level 0.5 WF Reset |
| `LINUX_VERSION_CODE >= KERNEL_VERSION(3,10,14)` | mt_fdb.c | 295 | `kstrtoul` vs `strict_strtoul` |

---

## 函数指针 / ops 注册和调用位置

| 文件 | 函数 | 注册方式 | 调用者链 |
|---|---|---|---|
| mt_fdb.c | `show_fdb_n9_log` | 通过 `DEBUGFS` → `show_fdb_n9_log` | 外部 debugfs/proc 入口 |
| mt_fdb.c | `show_fdb_cr4_log` | 同上 | 外部 debugfs/proc 入口 |
| wifi_md_coex.c | `Set_Idc_TxPwrBackOff` | iwpriv handler | iwpriv → `Set_Idc_TxPwrBackOff` |
| wifi_md_coex.c | `Set_Idc_State` | iwpriv handler | iwpriv → `Set_Idc_State` |
| wifi_md_coex.c | `Show_Idc_Info` | iwpriv handler | iwpriv → `Show_Idc_Info` |
| wifi_md_coex.c | `init_wifi_md_coex` | 驱动初始化路径 | 驱动 probe → init |
| wifi_md_coex.c | `deinit_wifi_md_coex` | 驱动去初始化路径 | 驱动 remove → deinit |
| mt7990_ser.c | SER 函数组 | 通过 `ser_cb_t` ops 表注册 | SER 框架 → chip ops |
| mt7992_ser.c | SER 函数组 | 通过 `ser_cb_t` ops 表注册 | SER 框架 → chip ops |

---

## 返回值未检查的位置

| 文件 | 行号 | 调用 | 返回值 | 处理方式 |
|---|---|---|---|---|
| mt_fdb.c | 183 | `snprintf()` | ret | 检查了 `os_snprintf_error` |
| mt_fdb.c | 244 | `write_cr(pAd, DI_CMD_REG, cmd->id)` | void | 无返回值 |
| mt_fdb.c | 324–341 | `write_cr` / `read_cr` / ... | UINT32 | `fdb_enable()` 中 `read_cr` 返回值未使用 |
| mt_fdb.c | 571 | `intern_debug_probe_cmd_call()` | int (0) | 未检查（函数始终返回 0） |
| mt7990_ser.c:182 | `asic_ser_handler(main_pAd, SER_ACTION_SET_DMA_TK, 1)` | INT | 未检查 |
| mt7990_ser.c:505 | `asic_ser_handler(pAd, SER_ACTION_SET_TRAFFIC, 1)` | INT | 仅日志打印，未影响流程 |
| mt7992_ser.c 对应行 | 同上配置 | 同上 | 同上 |

---

## 错误被静默消耗的位置

| 文件 | 行号 | 场景 | 说明 |
|---|---|---|---|
| mt_fdb.c | 251–254 | busy-wait 无超时保护 | `while(!is_cmd_done(pAd))` 无限循环，FW 不响应时死锁 |
| mt_fdb.c | 526–527 | `intern_debug_probe_cmd_call` 返回值 0 | 函数固定返回 0，调用者不区分失败 |
| mt7990_ser.c:182 | `asic_ser_handler(SER_ACTION_SET_DMA_TK, 0)` 失败 | 仅 `#ifdef MTK_FE_RESET_RECOVER` 下有 `ret` 检查并 `notify_fe`，其他配置下静默忽略 |
| mt7992_ser.c | 同上对应位置 | 同上 | 同上 |

---

## 涉及的其他模块名称

| 文件 | 调用模块 | 说明 |
|---|---|---|
| mt_fdb.c | `chip/mcu/mt_fdb.h` | FDB 枚举和宏定义 |
| mt_fdb.c | `hw_ctrl` | `HostAccessFwCr` 通过 `RTMP_IO_READ32`/`WRITE32` 间接依赖 |
| wifi_md_coex.c | `hw_ctrl` | `MtCmdIdc*` 系列、`HW_QUERY_LTE_SAFE_CHANNEL` |
| mt7990_ser.c / mt7992_ser.c | `err_recovery` | SER 框架基础设施 |
| mt7990_ser.c / mt7992_ser.c | `chip_mt7990_cr.h` / `chip_mt7992_cr.h` | CR 地址定义 |
| mt7990_ser.c / mt7992_ser.c | `fe_reset` | FE 协同复位接口 (`UniCmdSER`) |

---

## 注意事项

1. **`mt_fdb.c` 的 busy-wait 无超时**：`debug_probe_cmd()` 中 `while(!is_cmd_done(pAd))` 是纯轮询，无超时机制。FW 异常时会导致 Host 侧软死锁。建议加超时退出（但不在本次追溯范围内修改）。

2. **`wifi_md_coex.c` 调用全部跨有源码**：`MtCmdIdcStateUpdate`、`MtCmdIdcSetTxPwrLimit`、`MtCmdIdcInfoQuery`、`HW_QUERY_LTE_SAFE_CHANNEL` 均在 `chip_ops` 中注册。追溯到此为止，外部路径不可见。

3. **SER 状态机递归重入**：`mt7990_ser_1_0_v1` / `mt7992_ser_1_0_v1` 在 `STOP_IDLE` 状态末尾和 `WAIT_N9_NORMAL` 重入路径中递归调用自身。栈深度受事件顺序控制，无显式递归深度保护。

4. **SER 函数双重条件编译**：`#ifdef MT7990` + `#ifdef ERR_RECOVERY` 两层嵌套，打开其中一个但关闭另一个时，文件内容为空但仍编译空文件。合并时应检查是否有 `#else` 空桩需求。

5. **mt7990 和 mt7992 的 SER 文件重复度极高（~95%）**：除芯片版本检查宏名不同外，函数体完全相同。去重后至少可消减 490 行重复代码。

6. **`symbol_map[]`（mt_fdb.c:372–501）是 Bora CL51004 专用符号表**：内含 129 个硬编码调试符号地址。合并到其他文件时需保留此符号表的芯片/固件版本隔离。
