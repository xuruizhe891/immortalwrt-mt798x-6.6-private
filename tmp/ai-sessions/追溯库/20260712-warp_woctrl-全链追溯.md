# warp_woctrl.c — 全链追溯报告

> **文件**：`package/mtk/drivers/mt_wifi7/src/warp_driver/warp/mcu/warp_woctrl.c`
> **行数**：492 行  
> **模块**：wifi_offload — WOCPU（WiFi Offload CPU）状态机控制  
> **日期**：2026-07-12  
> **类型**：只读追溯

---

## 一、文件概览

本文件实现了 **WOCPU（Warp Offload CPU）的状态机**，负责管理 WOCPU 的生命周期状态及其迁移路径。核心职责包括：

- 定义 5+1 个状态（DISABLE / ENABLE / GATING / HALT / SER_RESET + UNDEFINED）
- 在状态迁移时通过 **3 种通信机制** 与 WOCPU 交互
- 提供 **公共 API**（`warp_woctrl_enter_state` / `warp_woctrl_exit_state` / `warp_woctrl_init_state`）供上层调用

---

## 二、代码结构总览

| 函数 / 段落 | 行号 | 角色 |
|---|---|---|
| `warp_woctrl_state_to_string` | 25–50 | 状态枚举 → 字符串 |
| `warp_woctrl_get_trigger_cr_value` | 52–71 | 状态 → Trigger CR 值 |
| `warp_woctrl_get_done_cr_value` | 73–95 | 状态 → Done CR 值 |
| `warp_woctrl_send_msg_and_wait_cr` | 98–152 | **通信机制 A**：发消息 + 轮询 CR |
| `warp_woctrl_kickout` | 154–194 | **通信机制 B**：设 CR + 踢出 + 轮询 CR |
| `warp_woctrl_send_msg_and_wait_rsp` | 196–215 | **通信机制 C**：发消息 + 等响应 |
| `warp_woctrl_wakeup_wo` | 217–224 | **调度器**：根据 HWRRO 模式选 B 或 C |
| `warp_woctrl_reset_wocpu` | 226–275 | **复位 WOCPU**（含 DT 回退问题） |
| `warp_woctrl_enter_disable_state` | 277–302 | 进入 DISABLE 状态 |
| `warp_woctrl_enter_enable_state` | 304–325 | 进入 ENABLE 状态 |
| `warp_woctrl_enter_halt_state` | 327–353 | 进入 HALT 状态（含复位） |
| `warp_woctrl_enter_gating_state` | 355–370 | 进入 GATING 状态 |
| `warp_woctrl_enter_ser_reset_state` | 372–385 | 进入 SER_RESET 状态 |
| `warp_woctrl_sanity_check` | 387–406 | 迁移前合法性检查 |
| `warp_woctrl_enter_state` | 408–454 | **公共入口**：按目标状态 dispatch |
| `warp_woctrl_init_state` | 456–464 | 初始化状态机为 ENABLE |
| `warp_woctrl_exit_state` | 466–491 | 退出当前状态（HALT 特殊处理） |

---

## 三、状态机定义

### 3.1 状态枚举

| 枚举值 | 字符串（log 显示） | 含义 |
|---|---|---|
| `WO_STATE_DISABLE` (0) | `"DISABLE"` | WOCPU 已关闭 |
| `WO_STATE_ENABLE` (1) | `"ENABLE"` | WOCPU 正常运行 |
| `WO_STATE_GATING` (2) | `"GATING"` | 时钟门控（低功耗暂态） |
| `WO_STATE_HALT` (3) | `"HALT"` | 已暂停，待复位 |
| `WO_STATE_SER_RESET` (4) | `**"PAUSE"**` | **注意**：字符串返回 "PAUSE"，非 "SER_RESET" |
| `WO_STATE_UNDEFINED` (5) | `"UNDEFINED"` | 未定义/初始值 |

### 3.2 状态机数据结构（`warp_wo_ctrl`）

```c
struct warp_wo_ctrl {
    u8 cur_state;   // 当前状态
    u8 prev_state;  // 前一状态（用于恢复）
};
```

---

## 四、全链调用追溯

### 4.1 公共 API（外部调用入口）

```
warp_woctrl_init_state(warp)
  └─ cur_state = WO_STATE_ENABLE
  └─ prev_state = WO_STATE_UNDEFINED

warp_woctrl_enter_state(warp, state)
  ├─ sanity_check → 重复状态 / 非 WOCPU 模式申请 GATING 则直接 return
  ├─ switch(state) → 派发到对应 enter_X_state
  └─ 成功时更新 prev_state / cur_state

warp_woctrl_exit_state(warp, state)
  ├─ 校验 cur_state == state
  ├─ state == HALT → warp_fwdl() + init_state(ENABLE)
  └─ 否则 → warp_woctrl_enter_state(prev_state) 恢复到前一状态
```

### 4.2 状态迁移路径

```
DISABLE ────(wakeup)────→ ENABLE
ENABLE ────(msg+CR)────→ DISABLE
DISABLE ────(wakeup)────→ GATING
ENABLE ────(msg+CR)────→ GATING
GATING ──prev=DISABLE──→ DISABLE  (wakeup)
GATING ──prev=ENABLE───→ ENABLE   (msg+rsp)  [leave-gating]
GATING ──prev=ENABLE───→ DISABLE  (msg+rsp→ENABLE → msg+CR→DISABLE)
GATING ──prev=ENABLE───→ HALT     (msg+rsp→ENABLE → msg+CR→HALT)
DISABLE ────(wakeup)────→ HALT
ENABLE ────(msg+CR)────→ HALT
ENABLE ────(msg+rsp)───→ SER_RESET
HALT ────exit→ fwdl + init_state(ENABLE)
其他状态 exit → restore(prev_state)
```

### 4.3 3 种通信机制详解

| 机制 | 函数 | 触发方式 | 等待方式 | 超时 |
|---|---|---|---|---|
| **A: msg+CR** | `warp_woctrl_send_msg_and_wait_cr` | 发 `WO_CMD_CHANGE_STATE` 消息（`WARP_MSG_WAIT_TYPE_NONE`） | 轮询 `WED_DUMMY_CR_WO_STATUS` 直到 == done_value | `WOCPU_TIMEOUT`（jiffies） |
| **B: kickout** | `warp_woctrl_kickout` | 设 Trigger CR → `bus->kickout()` 中断 WOCPU | 轮询 `WED_DUMMY_CR_WO_STATUS` 直到 == done_value | `WOCPU_TIMEOUT`（jiffies） |
| **C: msg+rsp** | `warp_woctrl_send_msg_and_wait_rsp` | 发 `WO_CMD_CHANGE_STATE` 消息（`WARP_MSG_WAIT_TYPE_RSP_STATUS`） | 等待消息响应（消息层处理） | 3000 ms |
| **调度** | `warp_woctrl_wakeup_wo` | `WED_HWRRO_MODE_WOCPU` → **kernel B**；否则 → **kernel C** | — | — |

**CR 值映射**（Trigger / Done）：

| 状态 | Trigger CR | Done CR |
|---|---|---|
| ENABLE | `WOIF_TRIGGER_ENABLE` | `WOIF_ENABLE_DONE` |
| DISABLE | —（无 trigger） | `WOIF_DISABLE_DONE` |
| GATING | `WOIF_TRIGGER_GATING` | `WOIF_GATING_DONE` |
| HALT | `WOIF_TRIGGER_HALT` | `WOIF_HALT_DONE` |

### 4.4 复位流程（`warp_woctrl_reset_wocpu`）

```
warp_woctrl_reset_wocpu(warp)
├─ of_find_compatible_node(NULL, NULL, "mediatek,wocpu_dlm")
├─ of_reset_control_get(node, "wocpu_rst")
│   └─ 失败（IS_ERR）→ 打印 fallback 警告，返回 FAIL
├─ reset_control_assert(rst_warp)        → 拉低复位
├─ poll reset_control_status() ≤ 0       → 等待复位完成
├─ reset_control_deassert(rst_warp)      → 释放复位
└─ warp_fwdl_clear(warp)                 → 清除固件下载参数
```

**关键问题**（见 L233–243 注释块）：
- `wocpu_dlm` DT 节点在当前 TL-7DR7230 v2 的 DTS 中不存在（被替换为 `wo_dlm0`，且不含 `resets` 属性），因此 `of_reset_control_get` 永久失败。
- 回退路径仅执行寄存器级复位，不清除 WDMA/QDMA/PPE 状态——这意味着如果 QDMA 已经挂死，此复位不足以恢复。

---

## 五、状态迁移细节

### 5.1 `warp_woctrl_enter_disable_state`（L277–302）

```
cur_state = ENABLE 或 WF_RESET?  → msg+CR(DISABLE)
cur_state = GATING? 
  ├─ prev = DISABLE  → wakeup_wo(DISABLE)    [Kickout / Msg+Rsp]
  └─ prev = ENABLE   → msg+rsp(ENABLE) → msg+CR(DISABLE)  [离开 GATING]
其他 → FAIL
```

**设计意图**：从 GATING 离开时需要根据 prev_state 决定路径：
- 如果之前是 DISABLE，则 GATING 是由 DISABLE→GATING 进入的，现在可以直接回到 DISABLE
- 如果之前是 ENABLE，则 GATING 是由 ENABLE→GATING 进入的，必须先唤醒到 ENABLE，再走到 DISABLE

### 5.2 `warp_woctrl_enter_enable_state`（L304–325）

```
cur_state = DISABLE     → wakeup_wo(ENABLE)
cur_state = GATING?
  ├─ prev = ENABLE      → msg+rsp(ENABLE)     [已唤醒，只需等响应]
  └─ 其他               → wakeup_wo(ENABLE)   [需要 Kickout]
cur_state = SER_RESET   → msg+rsp(ENABLE)
其他 → FAIL
```

### 5.3 `warp_woctrl_enter_halt_state`（L327–353）*+ 复位*

```
cur_state = DISABLE     → wakeup_wo(HALT)
cur_state = ENABLE      → msg+CR(HALT)
cur_state = GATING?
  ├─ prev = ENABLE      → msg+rsp(ENABLE) → msg+CR(HALT)
  └─ 其他               → wakeup_wo(HALT)
其他 → FAIL
之后始终 → warp_woctrl_reset_wocpu()
```

**注意**：HALT 进入后始终执行 WOCPU 复位。这意味着 HALT 是"停止 + 复位"的复合操作。

### 5.4 `warp_woctrl_enter_gating_state`（L355–370）

```
cur_state = ENABLE     → msg+CR(GATING)      [正常工作进入门控]
cur_state = DISABLE    → wakeup_wo(GATING)    [关闭状态唤醒后门控]
其他 → FAIL
```

### 5.5 `warp_woctrl_enter_ser_reset_state`（L372–385）

```
仅 cur_state = ENABLE → msg+rsp(SER_RESET)
其他 → FAIL
```

SER_RESET 是"软复位"（Series Reset），在当前设计中只能从 ENABLE 进入，通过消息等待响应来完成。

---

## 六、Sanity Check 规则

在 `warp_woctrl_enter_state` 开始时调用：

1. **重复状态**：如果 `state == cur_state`，直接返回 false，跳过迁移。
2. **非 WOCPU 模式禁止 GATING**：当 `WED_HWRRO_MODE != WED_HWRRO_MODE_WOCPU` 时，拒绝 `WO_STATE_GATING` 的申请。这是因为 GATING 功能需要 WOCPU 协处理器的支持。

---

## 七、死代码 / 条件编译

### L138–151（`#if 0` 段）

```c
#if 0
        if (state == WO_STATE_HALTED) {
            /* 轮询地址直到为 0，然后 TODO: reset_ctrl */
        }
#endif
```

遗留代码，引用了一个不存在的 `WO_STATE_HALTED`（而非 `WO_STATE_HALT`），应该是早期 HAL 阶段的占位实现。

### L219–224（`WED_HWRRO_MODE` 条件编译）

```c
#if (WED_HWRRO_MODE == WED_HWRRO_MODE_WOCPU)
        warp_woctrl_kickout(warp, state);
#else
        warp_woctrl_send_msg_and_wait_rsp(warp, state);
#endif
```

两种模式二选一，当前配置决定了 WOCPU 通信使用 Kickout（硬件中断）还是消息响应（软件协议）路径。

### L398–403（GATING 模式检查的条件编译）

非 WOCPU 模式下禁止 GATING 状态。

---

## 八、关键依赖与交叉引用

| 外部符号 | 所在文件（推测） | 用途 |
|---|---|---|
| `warp_dummy_cr_get/set` | `warp_hw.h` | 读写 WED Dummy CR 寄存器 |
| `warp_msg_send_cmd` | `warp_msg` 模块 | 发送消息给 WOCPU |
| `WO_CMD_CHANGE_STATE` | `warp_woif.h` 或 `warp.h` | 状态变更命令 ID |
| `MODULE_ID_WO` | `warp_msg` 模块 | WO 模块 ID |
| `WOIF_TRIGGER_* / WOIF_*_DONE` | `warp_woif.h` | Trigger/Done CR 枚举值 |
| `WOIF_UNDEFINED` | `warp_woif.h` | 未定义行为标记 |
| `WARP_MSG_WAIT_TYPE_NONE/RSP_STATUS` | `warp_msg` 模块 | 消息等待类型 |
| `warp_fwdl` / `warp_fwdl_clear` | `warp_fwdl` 模块 | WOCPU 固件下载与清除 |
| `WOCPU_TIMEOUT` | `warp.h` 或 `warp_woif.h` | 轮询超时时间 |
| `WED_DUMMY_CR_WO_STATUS` | `warp_hw.h` | WED Dummy CR 中 WO 状态寄存器 |
| `bus->kickout` | `warp_woif.h` → `woif_bus` | 中断唤醒 WOCPU 的总线操作 |
| `reset_control_*` | Linux 内核 `linux/reset.h` | 复位控制器框架 API |
| `of_find_compatible_node` | Linux 内核 `linux/of.h` | DT 节点查找 |

---

## 九、潜在问题 / 注意事项

1. **SER_RESET 字符串显示为 "PAUSE"**（L41）—— 调试时可能造成混淆。

2. **wocpu_dlm 复位路径在 TL-7DR7230 v2 上永久失败**（L233–243）—— 这是已知问题，注释块记录了历史和影响范围：DTS 中 `mediatek,wocpu_dlm` 节点被替换，无 `resets` 属性，导致复位回退到纯寄存器操作，不足以恢复 QDMA 挂死。

3. **死代码段 `#if 0` 引用 `WO_STATE_HALTED`**—— 该枚举值不存在于当前代码中，即使 `#if 0` 取消也不会编译通过。

4. **轮询 CR 路径没有上报超时错误** —— `send_msg_and_wait_cr` 和 `kickout` 的超时检查只是跳出循环，没有返回值或错误处理机制指示超时发生。

5. **`exit_state` 对 HALT 的处理路径特殊** —— 先 `warp_fwdl()` 再 `init_state`，硬编码回到 ENABLE，而其他 exit 则恢复到 prev_state。这个不对称容易让人困惑。

6. **`enter_halt_state` 中 prev_state 不为 ENABLE 时 wakeup_wo(HALT) 路径** —— 经 GATING→其他→HALT 路径中，wakeup_wo 用的是 state=HALT 而非先恢复到 prev_state，与 disable/enable 中处理 GATING 的逻辑不一致。

---

## 十、调用流程图（简化）

```
外部模块
   │
   ├─ warp_woctrl_init_state(warp)
   │   └─ cur_state = ENABLE, prev_state = UNDEFINED
   │
   ├─ warp_woctrl_enter_state(warp, state)
   │   ├─ warp_woctrl_sanity_check(warp, state)     ← 过滤非法迁移
   │   ├─ switch(state) {
   │   │   DISABLE  → enter_disable_state()          ← 含 GATING 特殊处理
   │   │   ENABLE   → enter_enable_state()           ← 含 GATING/SER_RESET 特殊处理
   │   │   GATING   → enter_gating_state()           ← ENABLE or DISABLE
   │   │   HALT     → enter_halt_state() + reset     ← 始终复位 WOCPU
   │   │   SER_RESET→ enter_ser_reset_state()        ← 仅 ENABLE
   │   │ }
   │   └─ ret == OK → 更新 prev/cur_state
   │
   └─ warp_woctrl_exit_state(warp, state)
       ├─ state == HALT → warp_fwdl() + init_state()
       └─ state != HALT → enter_state(prev_state)   ← 恢复到前一状态
```

### 通信链路聚合

```
发送消息路径（A/C）：
  enter_state → enter_X_state
    ├─ send_msg_and_wait_cr(warp, state)
    │   └─ warp_msg_send_cmd() → 轮询 warp_dummy_cr_get() WED_DUMMY_CR_WO_STATUS
    └─ send_msg_and_wait_rsp(warp, state)
        └─ warp_msg_send_cmd(wait_type=RSP_STATUS, timeout=3000)

Kickout 路径（B）：
  enter_state → enter_X_state → wakeup_wo(warp, state)
    └─ (WOCPU mode) → warp_woctrl_kickout(warp, state)
        ├─ warp_dummy_cr_set(WED_DUMMY_CR_WO_STATUS, trigger_value)
        ├─ bus->kickout(bus)
        └─ 轮询 warp_dummy_cr_get(WED_DUMMY_CR_WO_STATUS, done_value)
    └─ (non-WOCPU) → send_msg_and_wait_rsp(warp, state)
```

---

## 十一、总结

`warp_woctrl.c` 是 WOCPU 状态机的核心实现，围绕 5 个状态、3 种通信机制、1 个复位流程组织代码。其架构清晰：公共入口 `enter_state` / `exit_state` 进行合法性检查和状态记录，各 `enter_X_state` 函数专注于特定迁移路径的逻辑。主要设计模式为**状态模式**的简化版本，每个状态进入函数根据当前状态和前驱状态选择不同的通信路径。

核心已知风险是 wocpu_dlm 复位回退路径，已通过注释记录并在生产环境（TL-7DR7230 v2）中有效，但不完美。
