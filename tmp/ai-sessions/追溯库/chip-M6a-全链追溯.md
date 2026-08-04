# 全链追溯报告：chip-M6a

> 对象：`mt_fdb.c`（720行）+ `wifi_md_coex.c`（168行）
> 源路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/`
> 副本验证：`mt_hwifi` 副本内容完全一致（逐行对比确认）
> 追溯日期：2026-07-11
> 编译门：`#ifdef MT_FDB` / `#ifdef WIFI_MD_COEX_SUPPORT`

---

## 文件一：`mt_fdb.c` — FDB 字段解析 / MCU 调试探针

### 整体架构

该文件实现了一个**MCU（N9/CR4）远程调试接口**，通过 host 侧 MMIO（CR 寄存器访问）与 NDS32 MCU 的调试探针（Debug Probe）通信。主要功能：

1. **FW CR 访问**（Host-side 读写 MCU 控制寄存器）
2. **调试命令框架**（命令表驱动，支持 Read/Write/HW Breakpoint/Single Step 等）
3. **N9 dump**（调用追踪、SER 状态读取、符号表转储）
4. **CR4 dump**（CR4 协处理器心跳、任务、SER、PDMA 状态）

### 1.1 调用链：`HostAccessFwCr()`（第27-37行）

```
HostAccessFwCr(pAd, fw_cr_addr, cr_op, wrt_val)
  │
  ├── cr_op == CR_OP_READ (0):
  │     RTMP_IO_READ32(pAd->hdev_ctrl, fw_cr_addr, &remapped_cr_val)
  │       → mac_io_read32() [mt_io.h:43 → mt_io.c:166]
  │         → hc_get_io_ops(hdev_ctrl)→ops->mac_io_read32()  [函数指针 → 边界]
  │
  └── cr_op == CR_OP_WRITE (1):
        RTMP_IO_WRITE32(pAd->hdev_ctrl, fw_cr_addr, wrt_val)
          → mac_io_write32() [mt_io.h:44 → mt_io.c:174]
            → hc_get_io_ops(hdev_ctrl)→ops->mac_io_write32()  [函数指针 → 边界]
```

**关键变量**：
- `remapped_cr_val` — 局部变量，初值0，读成功时承载值，写操作时废弃
- `pAd->hdev_ctrl` — host device control 句柄，类型 `void *`

**异常路径**：
- `return remapped_cr_val` — 无论读成功与否都返回（读失败时返回 0）
- 写操作：不检查返回值，不返回状态

**边界**：
- `mac_io_read32/mac_io_write32` 内部走 ops 函数指针（`struct mt_io_ops`），真正实现由 HIF 层注册
- `hc_get_io_ops` 定义在 `include/hw_ctrl/cmm_chip.h`（约1706行）— 仓库内仅声明，ops 赋值在 HIF 初始化

---

### 1.2 调用链：`debug_probe_cmd()`（第225-273行）— 调试命令引擎

```
debug_probe_cmd(pAd, cmd)
  │  cmd 类型: struct di_cmd{id, name, arg_num, res_num, interrupt, pre_handle, post_handle, help_msg}
  │
  ├── 1. if cmd->pre_handle: cmd->pre_handle(pAd)          [函数指针]
  ├── 2. if arg_num>0: write_cr(pAd, DI_ARG0_REG, arg0)    [写参数0]
  ├── 3. if arg_num>1: write_cr(pAd, DI_ARG1_REG, arg1)    [写参数1]
  ├── 4. write_cr(pAd, DI_CMD_REG, cmd->id)                [写命令ID]
  ├── 5. if cmd->interrupt: write_cr(pAd, DI_IRQ_REG, 1)   [触发MCU中断]
  ├── 6. while(!is_cmd_done(pAd)) { RtmpusecDelay(10000); } [忙等]
  ├── 7. increase_cmd_done_cnt()                            [增加本地计数]
  ├── 8. status = read_cr(pAd, DI_STATUS_REG)               [读状态→全局status]
  ├── 9. if res_num>0: ret0 = read_cr(pAd, DI_RET0_REG)     [读返回0→全局ret0]
  ├──10. if res_num>1: ret1 = read_cr(pAd, DI_RET1_REG)     [读返回1→全局ret1]
  └──11. if cmd->post_handle: cmd->post_handle(pAd)         [函数指针]
```

**全局变量**（文件作用域，第41-44行）：
```c
uint32_t arg0, arg1, ret0, ret1, status, di_cmd_num, cmd_done_cnt;
char *exe_name, *arg0_str, *arg1_str;
```
- `arg0/arg1` — 命令参数，通过 `write_cr()` 写入 MCU
- `ret0/ret1` — 返回值，每次命令执行后更新
- `status` — 状态寄存器值
- `cmd_done_cnt` — 本地完成计数，用于 `is_cmd_done()` 同步

**关键宏**（mt_fdb.h）：
- `DI_CMD_REG` = `0x8206c068`
- `DI_ARG0_REG` = `0x8206c06c`
- `DI_ARG1_REG` = `0x8206c070`
- `DI_RET0_REG` = `DI_ARG0_REG`（0x8206c06c）
- `DI_RET1_REG` = `DI_ARG1_REG`（0x8206c070）
- `DI_STATUS_REG` = `0x8206c064`
- `DI_IRQ_REG` = `0x81040118`（FW_EINT_SW_TRIGGER_CR）
- `WAIT_RET_US` = 10000（忙等间隔）

**错误路径**：
- **无限循环风险**：第251行 `while(!is_cmd_done(pAd))` — 如果 MCU 无响应，循环永不退出
- `is_cmd_done()`（第221-223行）：
  ```
  ((cmd_done_cnt + 1) & DI_STATUS_CMD_DONE_CNT_MASK) == get_cmd_done_cnt(pAd)
  ```
  - `get_cmd_done_cnt`（第212-213行）：`read_cr(pAd, DI_STATUS_REG) & 0xF`
  - `increase_cmd_done_cnt`（第216-219行）：`cmd_done_cnt++` 保持低4位
- 无超时保护，无错误路径

---

### 1.3 调用链：`n9_dump()`（第503-575行）— N9 错误转储

```
n9_dump(pAd)
  │
  ├── 1. cmd_done_cnt = get_cmd_done_cnt(pAd)
  ├── 2. di_cmd_num = sizeof(di_cmds) / sizeof(struct di_cmd)
  ├── 3. HostAccessFwCr(DI_STATUS_REG, READ) → value
  │     assert = (value >> 10) & 1
  │     exception = (value >> 8) & 1
  │
  ├── 4. intern_debug_probe_cmd_call(pAd, DIC_FDB_STOP, NULL, NULL)
  │
  ├── 5. if (assert):
  │     intern_debug_probe_cmd_call(pAd, DIC_READ1, "0x02090667", NULL)
  │     printk("exp_assert_state = 0x%x\n", ret0)
  │
  ├── 6. if (exception):
  │     intern_debug_probe_cmd_call(pAd, DIC_READ4, "0x0209a460", NULL)
  │     printk("exception_entry = 0x%x\n", ret0)
  │
  ├── 7. dump_call_trace(pAd)    [打印MCU寄存器+堆栈]
  │
  ├── 8. loop 10 times:
  │     intern_debug_probe_cmd_call(pAd, DIC_FDB_GET_CPU_REG, "PC", NULL)
  │     if ret0 == 0xa1c: break [cos_assert 地址]
  │     intern_debug_probe_cmd_call(pAd, DIC_FDB_CONTINUE, NULL, NULL)
  │     5× RtmpusecDelay(10000)
  │     intern_debug_probe_cmd_call(pAd, DIC_FDB_STOP, NULL, NULL)
  │     RtmpusecDelay(10000)
  │
  └── 9. SER dump (symbol_map table, 110个符号)
        for each symbol_map entry:
          intern_debug_probe_cmd_call(pAd, DIC_READ4, addr, NULL)
          printk("%s(%s) = 0x%x\n", name, addr, ret0)
```

**关键地址**：
- `0x02090667` — assert state 寄存器地址
- `0x0209a460` — exception entry 寄存器地址
- `0xa1c` — cos_assert 函数地址
- `N9_SER_TRIGGER_REASON` = `0x80000204`
- `N9_PSE_SPARE_DUMMY_CR1/2/3` = `0x820681e4`, `0x820681e8`, `0x820682e8`
- `MT7663_*` 系列地址针对 MT7663 芯片

**符号表**（symbol_map，第372-501行）：110个 N9 固件符号，地址为有源码

**异常路径**：
- 第543行：`ret0 == 0xa1c` 时 break 避免循环10次全跑完
- 无其他超时/错误保护
- 每个 `intern_debug_probe_cmd_call` 内部都可能触发 `debug_probe_cmd` 的无限 while 循环

---

### 1.4 调用链：`cr4_dump()`（第611-704行）— CR4 调试转储

```
cr4_dump(pAd)
  │
  ├── 1. CR4 HeartBeat (0x82000200)
  ├── 2. CR4_CMD 两次 0xffffffff (self-test)
  ├── 3. Task/PC: 3轮循环读 8个cmd
  │     0x200, 0x201, 0x100, 0x101, 0x102, 0x103, 0x104, 0x226
  ├── 4. Packet monitor: 0x1, 0x4, 0x5
  ├── 5. Exception: 0x228, 0x229, 0x230
  ├── 6. SER: 0x210, 0x211, 0x212, 0x213, 0x215
  ├── 7. PDMA1: 12个固定地址 0x820b0xxx
  └── 8. PDMA2: 12个固定地址 0x820c0xxx
```

**辅助函数**：
- `cr4_cmd(pAd, cmd)`（第587-608行）：
  ```
  HostAccessFwCr(CR4_CMD_CR=0x82000208, WRITE, cmd)
  HostAccessFwCr(CR4_TRIGGER_CR=0x820400C0, WRITE, 0x10)
  RtmpusecDelay(10000) × 5  [50000us = 50ms]
  val = HostAccessFwCr(CR4_RET0_CR=0x8200020c, READ, 0)
  HostAccessFwCr(CR4_RET0_CR, WRITE, 0)  [clear]
  return val
  ```
- `CR4_PRINT_CR(pAd, addr)` 宏（第581-582行）：
  ```
  printk("0x%x = 0x%x\n", addr, HostAccessFwCr(pAd, addr, CR_OP_READ, 0))
  ```
- `CR4_CMD(pAd, cmd)` 宏（第584-585行）：
  ```
  printk("cmd = 0x%x, return = 0x%x\n", cmd, cr4_cmd(pAd, cmd))
  ```

**异常路径**：无错误检查。所有 HostAccessFwCr 的返回值被丢弃（宏调用中）

---

### 1.5 调用链：`intern_debug_probe_cmd_call()`（第288-317行）— 字符串入口

```
intern_debug_probe_cmd_call(pAd, cmd_id, _arg0_str, _arg1_str)
  │
  ├── arg0_str = _arg0_str;  arg1_str = _arg1_str
  ├── if LINUX_VERSION >= 3.10.14:
  │     kstrtoul(arg0_str, 16, &arg0)  [如果arg0_str非NULL]
  │     kstrtoul(arg1_str, 16, &arg1)  [如果arg1_str非NULL]
  ├── else:
  │     strict_strtoul(...)
  │
  ├── for i in 0..di_cmd_num-1:
  │     if cmd_id == di_cmds[i].id:
  │         debug_probe_cmd(pAd, &di_cmds[i])
  │         break
  └── return 0
```

**异常路径**：
- `kstrtoul` 返回值未检查（可能转换失败）
- 未找到命令时静默忽略（`for` 循环自然结束，不 break）
- 永远 return 0

---

### 1.6 命令表 `di_cmds[]`（第48-85行）和 `intern_cmds[]`（第87-90行）

**di_cmds 条目**（类型 `struct di_cmd`）：

| ID | 名称 | arg | res | 中断 | pre_handle | post_handle |
|---|---|---|---|---|---|---|
| 0x1001 | `rb` | 1 | 1 | N | NULL | `memory_read_post` |
| 0x1002 | `rh` | 1 | 1 | N | NULL | `memory_read_post` |
| 0x1003 | `rw` | 1 | 1 | N | NULL | `memory_read_post` |
| 0x1004 | `wb` | 2 | 0 | N | NULL | NULL |
| 0x1005 | `wh` | 2 | 0 | N | NULL | NULL |
| 0x1006 | `ww` | 2 | 0 | N | NULL | NULL |
| 0x1007 | `` | 0 | 0 | N | NULL | NULL |
| 0x1101 | `enable` | 0 | 0 | **Y** | NULL | NULL |
| 0x1102 | `` | 0 | 0 | N | NULL | NULL |
| 0x1103 | `hb` | 2 | 0 | **Y** | NULL | NULL |
| 0x1104 | `d` | 1 | 0 | N | NULL | NULL |
| 0x1105 | `en` | 1 | 0 | N | NULL | NULL |
| 0x1106 | `dis` | 1 | 0 | N | NULL | NULL |
| 0x1107 | `c` | 0 | 0 | N | NULL | NULL |
| 0x1108 | `si` | 0 | 0 | N | NULL | `single_step_post` |
| 0x1109 | `stop` | 0 | 0 | **Y** | NULL | NULL |
| 0x110A | `get` | 1 | 1 | N | `get_cpu_reg_pre` | `get_cpu_reg_post` |
| 0x110B | `set` | 2 | 0 | N | `set_cpu_reg_pre` | NULL |
| 0x110C | `dump` | 0 | 0 | N | NULL | NULL |
| ... | (watch系列) | 0 | 0 | N | NULL | NULL |
| 0x1119 | `call` | 2 | 1 | N | NULL | NULL |
| 0x1201 | `` | 0 | 0 | N | NULL | NULL |
| 0x1202 | `` | 0 | 0 | N | NULL | NULL |
| 0x1F01 | `test` | 0 | 0 | **Y** | NULL | NULL |
| 0x1F02 | `info` | 0 | 0 | N | NULL | NULL |

**intern_cmds 条目**：

| ID | 名称 | arg | res | pre_handle | post_handle |
|---|---|---|---|---|---|
| 0 | `bt` | 0 | 0 | `dump_call_trace` | NULL |
| 1 | `help` | 0 | 0 | `print_help_msg` | NULL |

---

### 1.7 辅助函数

**`mcu_cr_mapping()`**（第115-129行）— 字符串→MCU CR 索引
```
匹配 cr_mapping[] 数组（11个寄存器名：PC/PSW/R28...R31）
特殊处理 "ITYPE" → NDS32_SR_ITYPE + CONTEXT_NUM
未匹配 → return 0
```

**`cr_mapping[]`**（第92-111行）— MCU CR 名称表
```
"PC", "PSW", "R28","R29","R30","R15","R3","R4","R5","R6","R7",
"R8","R9","R10","R0","R1","R2","R31"
```
对应 `enum nds32_v2_context`（mt_fdb.h 第176-196行）：
```
PCX=0, PSW=1, R28=2, ..., R31=18, CONTEXT_NUM=19
```

**`get_cpu_reg_pre/set_cpu_reg_pre`**（第131-136行）：
- 都调用 `mcu_cr_mapping(arg0_str)` → 设置全局 `arg0`

**`get_cpu_reg_post`**（第139-141行）：注释掉了 printk，空操作

**`single_step_post`**（第143-144行）：
- step 后自动调用 `DIC_FDB_GET_CPU_REG("PC")`

**`memory_read_post`**（第147-149行）：注释掉了 printk，空操作

**`dump_call_trace`**（第151-194行）：
```
打印 R28-R0, R31, PSW, PC（使用 PRINT_CONTEXT_CR_T32 宏）
读取 R31(=SP) 值
循环 STACK_DEPTH(100) 次：
  snprintf 生成地址字符串
  DIC_READ4 读堆栈内容
  打印 "D.S D:0x%x %%LE %%LONG 0x%x\n"
snprintf 错误时提前 return（第184-188行）
```

**`fdb_enable()`**（第319-342行）：
```
写 DI_CMD_REG=0x1101, DI_IRQ_REG=1, 延时100ms, 读 DI_STATUS_REG
（重复两次）
设置 breakpoint at cos_assert(0x2860):
  DI_ARG0_REG=0, DI_ARG1_REG=0x2860, DI_CMD_REG=0x1103, DI_IRQ_REG=1
  延时100ms, 读 DI_STATUS_REG
```

**`print_help_msg()`**（第275-286行）：
```
打印所有非空名的 di_cmds 和 intern_cmds 的帮助信息
```

---

### 1.8 入口：`show_fdb_n9_log()` 和 `show_fdb_cr4_log()`（第706-717行）

```c
INT show_fdb_n9_log(RTMP_ADAPTER *pAd, RTMP_STRING *arg)
{   n9_dump(pAd);  return TRUE;   }

INT show_fdb_cr4_log(RTMP_ADAPTER *pAd, RTMP_STRING *arg)
{   cr4_dump(pAd);  return TRUE;   }
```

**注册点**（`ap/ap_cfg.c` 第2662-2663行）：
```
{"fdbn9log",  show_fdb_n9_log},
{"fdbcr4log", show_fdb_cr4_log},
```
→ 通过 iwpriv `fdbn9log` / `fdbcr4log` 命令触发

---

### 1.9 编译条件表：`mt_fdb.c`

| #ifdef | 范围 | 含义 |
|---|---|---|
| `MTK_LICENSE` | 第13-21行 | 仅许可证文本，不影响代码 |
| `MT_FDB` | 第22-718行 | **整个功能开关** |
| `LINUX_VERSION_CODE >= KERNEL_VERSION(3,10,14)` | 第295-307行 | `kstrtoul` vs `strict_strtoul` 选择 |

---

## 文件二：`wifi_md_coex.c` — WiFi MD 共存

### 整体架构

处理 WiFi 与 Modem（移动通信基带）共存的 IDC（Interference Detection and Coexistence）功能。Host 通过 Andes MCU 命令通道与 FW 通信，管理 LTE/NR 信道安全性、功率回退、TDM/FDM 方案。

编译门：`#ifdef WIFI_MD_COEX_SUPPORT`

---

### 2.1 调用链：`Coex_IDC_Info_Handle()`（第10-14行）

```
Coex_IDC_Info_Handle(pAd, pEventIdcInfo)
  │  被调处: andes_mt.c:4851 → ExtEventIdcEventHandler()
  │     → if Data && Length >= sizeof(struct COEX_IDC_INFO)
  │     → pEventIdcInfo = (struct COEX_IDC_INFO *)Data
  │     → Coex_IDC_Info_Handle(pAd, pEventIdcInfo)
  │
  └── NdisCopyMemory(&pAd->idcInfo, pEventIdcInfo, sizeof(pAd->idcInfo))
        → memcpy() [rt_none.h:709-710 / rt_drv.h:169]
```

**关键变量**：
- `pAd->idcInfo`（`struct COEX_IDC_INFO`）— 全局 IDC 信息缓存
- `pEventIdcInfo` — FW 事件上报的 IDC 信息指针

**异常路径**：
- 调用方 `ExtEventIdcEventHandler`（andes_mt.c:4848）检查了 `Data == NULL || Length < sizeof(struct COEX_IDC_INFO)` 并打印错误日志
- 本函数内无 NULL 检查

**数据结构** `struct COEX_IDC_INFO`（wifi_md_coex.h 第11-48行）：
```
u2Tag, u2Length
idcEnable                    BOOLEAN
lte_oper_band[3]             UINT8
lte_dl_freq[3]               UINT16
lte_ul_freq[3]               UINT16
nr_oper_band[3]              UINT8
nr_dl_freq[3]                UINT32
nr_ul_freq[3]                UINT32
u4SafeChannelBitmask[4]      UINT32
u4TdmChannelBitmask[4]       UINT32
u4PwrChannelBitmask[4]       UINT32
u4FdmChannelBitmask[4]       UINT32
u4WiFiFinalSoluation[3]      UINT8
u4MDFinalSoluation[3]        UINT8
lteTxExist, nrTxExist        UINT8
u2LtePwrBackBmp, u2NrPwrBackBmp  UINT16
tdm_lte_window, tdm_lte_conn_window  UINT16
tdm_nr_window, tdm_conn_window      UINT16
```

---

### 2.2 调用链：`update_idc_state()`（第17-38行）— 内部函数

```
update_idc_state(pAd)  [static]
  │
  ├── MtCmdIdcStateUpdate(pAd)
  │     → mt_cmd.c:18026 → 分支：
  │        #ifdef WIFI_UNIFIED_COMMAND:
  │          UniCmdUpdateIdcState(pAd)        [边界]
  │        #else:
  │          MtAndesAllocCmdMsg(pAd, sizeof(UINT32))
  │          if !msg: ret = NDIS_STATUS_RESOURCES; goto error
  │          SET_CMD_ATTR_MCU_DEST(attr, HOST2N9)
  │          SET_CMD_ATTR_TYPE(attr, EXT_CID)
  │          SET_CMD_ATTR_EXT_TYPE(attr, EXT_CMD_ID_SET_IDC_STATE)
  │          MtAndesInitCmdMsg(msg, attr)
  │          Val = cpu2le32(pAd->idcState)
  │          MtAndesAppendCmdMsg(msg, &Val, sizeof(Val))
  │          ret = chip_cmd_tx(pAd, msg)
  │        error: (空，无清理) 返回 ret
  │
  ├── if pAd->idcState == 1:  [启用]
  │     if pAd->LteSafeChCtrl.bEnabled && !pAd->LteSafeChCtrl.bQueryLteDone:
  │       HW_QUERY_LTE_SAFE_CHANNEL(pAd)
  │         → hw_ctrl_cmd.c:1353
  │           HW_CTRL_BASIC_ENQ(pAd, HWCMD_TYPE_RADIO, HWCMD_ID_QUERY_LTE_SAFE_CHANNEL, 0, NULL)
  │           [返回值未检查]
  │       pAd->LteSafeChCtrl.bQueryLteDone = TRUE
  │
  └── else: [禁用]
        pAd->LteSafeChCtrl.bQueryLteDone = FALSE
        NdisFillMemory(SafeChn6GBitmask, 4, 0xFF)   → memset
        NdisFillMemory(PwrChn6GBitmask, 4, 0xFF)    → memset
        NdisFillMemory(SafeChnBitmask, 16, 0xFF)    → memset
        NdisFillMemory(PwrChnBitmask, 16, 0xFF)     → memset
```

**关键结构** `LTE_SAFE_CH_CTRL`（safe_chn.h 第62-88行）：
```
bEnabled             BOOLEAN  查询启用标记
bQueryLteDone        BOOLEAN  查询完成标记
SafeChn6GBitmask     UINT32   6G 安全信道掩码
PwrChn6GBitmask      UINT32   6G 功率回退信道掩码
SafeChnBitmask[2]    UINT64   安全信道掩码
PwrChnBitmask[2]     UINT64   功率回退信道掩码
+ 统计字段（RcvLteEventCnt, SafeChnChgCnt, PwrChnChgCnt 等）
```

**异常路径**：
- `MtCmdIdcStateUpdate` 的返回值**未被检查**
- `HW_QUERY_LTE_SAFE_CHANNEL` 的调用结果**未被检查**

---

### 2.3 调用链：`Set_Idc_TxPwrBackOff()`（第41-58行）

```
Set_Idc_TxPwrBackOff(pAd, arg)
  │  注册: ap_cfg.c:886 → {"TxPwrBackoff", Set_Idc_TxPwrBackOff}
  │
  ├── if arg == NULL || strlen(arg) == 0: return FALSE
  ├── maxTxPwrLimit = os_str_tol(arg, 0, 10)   [十进制字符串→UINT16]
  ├── if maxTxPwrLimit == 0: print "Wrong param"; return FALSE
  ├── MtCmdIdcSetTxPwrLimit(pAd, maxTxPwrLimit)
  │     → mt_cmd.c:18063 → 分支：
  │        #ifdef WIFI_UNIFIED_COMMAND:
  │          UniCmdSetIdcPwrBackoff(pAd, maxTxPwrLimit)   [边界]
  │        #else:
  │          CmdExtCmdCfgUpdate(pAd, pwdev, CFGINFO_POWER_BACKOFF_FEATURE, &maxTxPwrLimit)
  │  [返回值未检查]
  └── print "Set maxTxPwrLimit to %d" + return TRUE
```

**异常路径**：
- `os_str_tol` 参数的合法性：无符号范围检查
- `MtCmdIdcSetTxPwrLimit` 返回值未检查

---

### 2.4 调用链：`Set_Idc_State()`（第61-82行）

```
Set_Idc_State(pAd, arg)
  │  注册: ap_cfg.c:885 → {"IdcState", Set_Idc_State}
  │
  ├── if arg == NULL || strlen(arg) == 0: return FALSE
  ├── bEnable = os_str_tol(arg, 0, 10)
  ├── if bEnable != 0 && bEnable != 1: print "Wrong param"; return FALSE
  ├── if pAd->idcState != bEnable:
  │     pAd->idcState = bEnable
  │     update_idc_state(pAd)    [→ MtCmdIdcStateUpdate + 信道查询/清除]
  │     print "IDC state change to %s"
  └── return TRUE
```

**异常路径**：
- `update_idc_state()` 内部的 `MtCmdIdcStateUpdate` 返回值未检查

---

### 2.5 调用链：`Show_Idc_Info()`（第85-153行）

```
Show_Idc_Info(pAd, arg)
  │  注册: ap_cfg.c:2781 → {"idcinfo", Show_Idc_Info}
  │
  ├── MTWF_DBG (调试日志)
  ├── MtCmdIdcInfoQuery(pAd)
  │     → mt_cmd.c:17994 → 分支：
  │        #ifdef WIFI_UNIFIED_COMMAND:
  │          UniCmdQueryIdcInfo(pAd)   [边界]
  │        #else:
  │          MtAndesAllocCmdMsg(pAd, 0)
  │          if !msg: ret = NDIS_STATUS_RESOURCES; goto error
  │          SET_CMD_ATTR(..., EXT_CMD_ID_GET_IDC_INFO)
  │          SET_CMD_ATTR_RSP_EXPECT_SIZE(..., sizeof(struct COEX_IDC_INFO))
  │          SET_CMD_ATTR_RSP_HANDLER(..., mt_cmd_get_idc_info_rsp)
  │          ret = chip_cmd_tx(pAd, msg)
  │
  ├── if !pEventIdcInfo->idcEnable: return TRUE
  │
  ├── 打印 LTE 频段信息（3组：band, dl_freq, ul_freq）
  ├── 打印 NR 频段信息（3组）
  ├── 打印 4 种 channel bitmask（各4个索引）
  │     SafeChannel, TdmChannel, PwrChannel, FdmChannel
  ├── 打印 WiFi/MD 最终方案（3个 band）
  │     Free run(0)/Power backoff(1)/TDM(2)/FDM(3)
  ├── 打印 MD LTE/NR Tx Exist
  ├── 打印 MD Pwr 标志
  └── 打印 TDM 时间窗口
```

**异常路径**：
- `MtCmdIdcInfoQuery` 返回值未检查（通过 `pAd->idcInfo` 间接获取结果）

---

### 2.6 调用链：`init_wifi_md_coex()` 和 `deinit_wifi_md_coex()`（第156-165行）

```c
VOID init_wifi_md_coex(pAd)
{   MtCmdIdcStateUpdate(pAd);   }   // 返回值未检查

VOID deinit_wifi_md_coex(pAd)
{   pAd->idcState = FALSE;   }      // 不通知FW，仅清host状态
```

**注册点**（根据文档 `docs/05-research/0514-OS集成与协议深度.md`）：
- `init_wifi_md_coex`：驱动初始化路径中调用
- `deinit_wifi_md_coex`：`mt_service_close()` 中调用

---

### 2.7 编译条件表：`wifi_md_coex.c`

| #ifdef | 范围 | 含义 |
|---|---|---|
| `WIFI_MD_COEX_SUPPORT` | 第5-167行 | **整个文件编译开关** |

调用的外部函数的条件编译分支：

| 函数 | 条件 | 分支含义 |
|---|---|---|
| `MtCmdIdcStateUpdate` | `WIFI_UNIFIED_COMMAND` | `UniCmdUpdateIdcState` vs Andes 命令通道 |
| `MtCmdIdcSetTxPwrLimit` | `WIFI_UNIFIED_COMMAND` | `UniCmdSetIdcPwrBackoff` vs `CmdExtCmdCfgUpdate` |
| `MtCmdIdcInfoQuery` | `WIFI_UNIFIED_COMMAND` | `UniCmdQueryIdcInfo` vs Andes 命令通道 |

---

## 汇总统计

### 调用链条数

| 文件 | 独立入口函数 | 内部函数 |
|---|---|---|
| `mt_fdb.c` | 2（`show_fdb_n9_log`, `show_fdb_cr4_log`）| 15（`HostAccessFwCr`, `debug_probe_cmd`, `n9_dump`, `cr4_dump`, `cr4_cmd`, `intern_debug_probe_cmd_call`, `dump_call_trace`, `mcu_cr_mapping`, `get_cpu_reg_pre`, `set_cpu_reg_pre`, `get_cpu_reg_post`, `single_step_post`, `memory_read_post`, `print_help_msg`, `fdb_enable`）|
| `wifi_md_coex.c` | 5（`Coex_IDC_Info_Handle`, `Set_Idc_TxPwrBackOff`, `Set_Idc_State`, `Show_Idc_Info`, `init_wifi_md_coex`, `deinit_wifi_md_coex`）| 1（`update_idc_state`）|

### 涉及文件

| 文件路径 | 关系 |
|---|---|
| `chip/mcu/mt_fdb.c` | 本文件 |
| `include/mcu/mt_fdb.h` | 头文件：宏、枚举、struct、函数声明 |
| `include/mt_io.h` | RTMP_IO_READ32/WRITE32 宏定义 |
| `hif/mt_io.c` | mac_io_read32/write32 实现（→ ops 函数指针） |
| `ap/ap_cfg.c` | SHOW 表和 iwpriv 注册 |
| `include/rtmp.h` | show_fdb_n9_log/cr4_log 声明 |
| `chip/mcu/wifi_md_coex.c` | 本文件 |
| `include/mcu/wifi_md_coex.h` | 头文件：COEX_IDC_INFO struct、函数声明 |
| `include/safe_chn.h` | LTE_SAFE_CH_CTRL struct |
| `include/hw_ctrl.h` | HW_QUERY_LTE_SAFE_CHANNEL 声明 |
| `hw_ctrl/hw_ctrl_cmd.c` | HW_QUERY_LTE_SAFE_CHANNEL 实现 |
| `chip/mcu/mt_cmd.c` | MtCmdIdcStateUpdate/SetTxPwrLimit/InfoQuery 实现 |
| `include/mcu/mt_cmd.h` | 上述函数的声明 |
| `chip/mcu/andes_mt.c` | ExtEventIdcEventHandler → 调用 Coex_IDC_Info_Handle |
| `include/os/rt_none.h` / `include/os/rt_drv.h` | NdisCopyMemory/NdisFillMemory 定义 |

### 函数指针表

| 所在文件 | 指针 | 定义位置 | 赋值点（注册） |
|---|---|---|---|
| mt_fdb.h | `struct di_cmd.pre_handle` | mt_fdb.h:344 | 静态初始化 `di_cmds[]` / `intern_cmds[]`（mt_fdb.c:48-90） |
| mt_fdb.h | `struct di_cmd.post_handle` | mt_fdb.h:345 | 同上 |
| mt_io.h→mt_io.c | `struct mt_io_ops.mac_io_read32` | cmm_chip.h ~1706行 | HIF 层 ops 注册 → **边界** |
| mt_io.h→mt_io.c | `struct mt_io_ops.mac_io_write32` | cmm_chip.h ~1706行 | HIF 层 ops 注册 → **边界** |

### 未检查返回值表

| 函数 | 文件:行 | 返回值类型 | 未检查位置 |
|---|---|---|---|
| `kstrtoul()` | mt_fdb.c:297 | `int` | 未检查，`arg0/arg1` 可能未更新 |
| `kstrtoul()` | mt_fdb.c:300 | `int` | 同上 |
| `snprintf()` | mt_fdb.c:183 | `int` | 有检查（185行 `os_snprintf_error`），唯一有检查的位置 |
| `HostAccessFwCr(READ)` | mt_fdb.c:561-573 | `UINT32` | SER dump 中多个读取（仅打印值） |
| `cr4_cmd()` | mt_fdb.c:627-662 | `uint32_t` | 所有 CR4_CMD 宏调用 |
| `intern_debug_probe_cmd_call()` | mt_fdb.c各处 | `int` | 所有调用点（始终返回0） |
| `MtCmdIdcStateUpdate()` | wifi_md_coex.c:19,158 | `INT32` | `update_idc_state` 和 `init_wifi_md_coex` 中 |
| `MtCmdIdcSetTxPwrLimit()` | wifi_md_coex.c:55 | `INT32` | `Set_Idc_TxPwrBackOff` 中 |
| `MtCmdIdcInfoQuery()` | wifi_md_coex.c:92 | `VOID` | `Show_Idc_Info` 中 |
| `HW_QUERY_LTE_SAFE_CHANNEL()` | wifi_md_coex.c:24 | `VOID` | `update_idc_state` 中 |
| `HW_CTRL_BASIC_ENQ()` | hw_ctrl_cmd.c:1356 | `INT32` | `HW_QUERY_LTE_SAFE_CHANNEL` 实现内部 |

### 静默错误表

| 场景 | 文件:行 | 问题 | 影响 |
|---|---|---|---|
| `debug_probe_cmd` 无限忙等 | mt_fdb.c:251 | MCU 无响应时死循环 | 系统 hang |
| `intern_debug_probe_cmd_call` 未找到命令 | mt_fdb.c:309-314 | 静默忽略 | 无错误提示 |
| `kstrtoul` 解析失败 | mt_fdb.c:297-300 | arg0/arg1 保持上次值 | 使用陈旧参数执行命令 |
| `HostAccessFwCr` 读失败 | mt_fdb.c:32 | 返回0（remapped_cr_val 初值） | 误认为 FW 值为0 |
| `cr4_dump` 所有读写 | mt_fdb.c:624-702 | 宏中返回值被丢弃 | 完全无错误可见性 |
| `MtCmdIdcStateUpdate` 返回值丢弃 | wifi_md_coex.c:19,158 | Andes 命令发送失败被忽略 | IDC 状态未同步到 FW |
| `deinit_wifi_md_coex` 仅清 host | wifi_md_coex.c:164 | 不通知 FW | FW 仍处于 IDC 启用状态 |

### 其他模块引用

| 模块 | 引用方式 | 说明 |
|---|---|---|
| MCU CR 地址 0x02090667, 0x0209a460 | 硬编码 | N9 固件内部符号地址，有源码 |
| symbol_map（110个固件符号） | 硬编码地址表 | Bora CL51004 SER 调试符号，有源码 |
| CR4 命令值 0x200-0x230 系列 | 硬编码 | CR4 固件内部调试命令 ID，有源码 |
| MT7663 调试地址 | 硬编码 | 兼容旧芯片 |
| `cos_assert` @ 0x2860 | 硬编码 | fdb_enable 中设置的断点地址 |

### 锁分析

| 位置 | 锁 | 问题 |
|---|---|---|
| `debug_probe_cmd` 整个函数 | 无 | 全局变量 arg0/arg1/ret0/ret1/status/cmd_done_cnt **无锁保护** |
| `increase_cmd_done_cnt` | 无 | 多线程竞争时 cmd_done_cnt 可能错乱 |
| `update_idc_state` | 无 | 但 `LteSafeChCtrl` 有 `SafeChDbLock`（NDIS_SPIN_LOCK），本函数未使用 |

### 内存分析

| 位置 | 类型 | 说明 |
|---|---|---|
| `screen_buf[256]`（mt_fdb.c:46） | 全局未使用 | 声明的缓冲区，当前无引用 |
| `cmd_str[CMD_STR_LEN]`（mt_fdb.c:113） | 全局未使用 | 声明的缓冲区，当前无引用 |
| `di_cmds[]` / `intern_cmds[]` | 静态初始化 | ROM 数据，命令表驱动 |
| `symbol_map[]` | 静态初始化 | 约 110 个条目，~3.5KB |

### 循环分析

| 位置 | 循环 | 退出条件 |
|---|---|---|
| mt_fdb.c:118-122 | `for i < CONTEXT_NUM` (19) | 匹配或遍历结束 |
| mt_fdb.c:251-254 | `while(!is_cmd_done)` | 无超时设施 ← **风险** |
| mt_fdb.c:278-281 | `for i < di_cmd_num` | 遍历所有命令 |
| mt_fdb.c:283-285 | `for i < IC_NUM` (2) | 遍历所有内部命令 |
| mt_fdb.c:309-314 | `for i < di_cmd_num` | 匹配命令或遍历结束 |
| mt_fdb.c:539-555 | `for i < 10` | 10次或 `ret0==0xa1c` break |
| mt_fdb.c:570-573 | `for symbol_map_p` | NULL 终止 |
| mt_fdb.c:633-641 | `for i < 3` | 3次 |
| wifi_md_coex.c:100-103 | `for idx < MAX_TG_NUM_LTE` (3) | 索引 0-2 |
| wifi_md_coex.c:107-110 | `for idx < MAX_TG_NUM_NR` (3) | 索引 0-2 |
| wifi_md_coex.c:115-128 | 多个 `for idx < WIFI_CH_MASK_IDX_NUM` (4) | 索引 0-3 |
| wifi_md_coex.c:133-138 | `for idx < WIFI_RAM_BAND_NUM` (3) | 索引 0-2 |

---

## 关键发现摘要

1. **`debug_probe_cmd` 的死循环风险**（mt_fdb.c:251）：MCU 无响应时，host 侧陷入无限 `while(!is_cmd_done())`，无超时退出机制。这是最严重的问题。

2. **全局变量无并发保护**（mt_fdb.c:41-46）：`arg0/arg1/ret0/ret1/status/cmd_done_cnt` 被多个函数操作，无锁保护。如果多个 iwpriv 命令同时触发，数据交叉污染。

3. **`LteSafeChCtrl` 锁未使用**（wifi_md_coex.c:21-37）：`LTE_SAFE_CH_CTRL` 结构包含 `SafeChDbLock`（NDIS_SPIN_LOCK），但在 `update_idc_state` 中访问 `LteSafeChCtrl` 字段时未加锁。

4. **deinit 不通知 FW**（wifi_md_coex.c:164）：仅清除 host 侧状态，FW 仍保持 IDC 启用状态，可能导致状态不一致。

5. **函数指针全链路已追溯至边界**：
   - `di_cmd.pre_handle/post_handle` → 静态表内
   - `struct mt_io_ops.mac_io_read32/write32` → HIF 层注册（边界）
   - `UniCmdUpdateIdcState` → WIFI_UNIFIED_COMMAND 分支（边界）

6. **条件编译分支已全覆盖**：所有 `#ifdef` 点均已标注，两个分支路径均已读。
