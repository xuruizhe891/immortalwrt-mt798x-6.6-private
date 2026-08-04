# ap_qload.c — 条件编译路径分析

> 来源：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`（1055 行）
> 分析日期：2026-07-13

---

## 1. 条件编译符号总表

| # | 符号 | 出现位置（行号） | 定义位置 | 定义条件 | 当前状态 |
|---|------|-----------------|---------|---------|---------|
| 1 | `AP_QLOAD_SUPPORT` | L31（`#ifdef` 开）, L1054（`#endif` 关） | `rtmp_comm.h:59` | `#ifdef CONFIG_AP_SUPPORT` 内, `#ifndef VENDOR_FEATURE3_SUPPORT` | **已定义**（整个文件编译） |
| 2 | `QLOAD_FUNC_BUSY_TIME_ALARM` | L80,87,94,260,313,318,344,352,373,377,398,402,451,459,482,491,655,657,699,706,749,758,782,792,834,880,908,914,1017,1023,1045,1049 | `rtmp.h:5453` | 在 `typedef struct _QLOAD_CTRL {}` 内部无条件 `#define` | **已定义**（无条件） |
| 3 | `QLOAD_FUNC_BUSY_TIME_STATS` | L307,311,738,748,771,781,903,907,936,964 | `rtmp.h:5449` | 同上，结构体内部无条件 `#define` | **已定义**（无条件） |
| 4 | `CONFIG_HOTSPOT_R2` | L509-513（`MakeQBSSLoadIe` 内分支）, L520-551（`QBSS_LoadElementAppend_HSTEST` 函数定义） | `config_ap.mk:361`（WFLAGS） | `#ifdef CONFIG_HOTSPOT` + `ifeq ($(CONFIG_HOTSPOT_SUPPORT),y)` | **未定义** |
| 5 | `CONFIG_AP_SUPPORT` | 间接（`rtmp_comm.h` L56） | `config_ap.mk:181`（WFLAGS） | 无条件加入 AP 编译路径 | **已定义** |
| 6 | `VENDOR_FEATURE3_SUPPORT` | `rtmp_comm.h` L23-38 （引用 `#ifdef`）, L58-60（`#ifndef` 条件） | 无定义位置 | — | **未定义** |

---

## 2. 各符号定义状态确认

### 2.1 `AP_QLOAD_SUPPORT` — 顶层守卫

**定义链路**：

```
config_ap.mk:181   WFLAGS += -DCONFIG_AP_SUPPORT       ← 无条件加入
       ↓
rtmp_comm.h:56-62  #ifdef CONFIG_AP_SUPPORT
                       #ifndef VENDOR_FEATURE3_SUPPORT
                       #define AP_QLOAD_SUPPORT          ← L59
                       #endif
                    #endif
```

- `CONFIG_AP_SUPPORT`：通过 `mt_wifi_ap/Makefile` → `config.mk` → `config_ap.mk` 链路，无条件加入 WFLAGS（行181: `-DCONFIG_AP_SUPPORT`），**已定义**。
- `VENDOR_FEATURE3_SUPPORT`：全仓库 `mt_wifi7` 代码中仅被 `#ifdef` / `#ifndef` 引用，无 `#define`，**未定义**。
- **结论**：`AP_QLOAD_SUPPORT` 在 AP 编译路径下 **实质上永久开启**，不受 `.config` / Kconfig 控制。

### 2.2 `QLOAD_FUNC_BUSY_TIME_ALARM` — 告警路径守卫

**定义位置**（`rtmp.h:5453`）：
```c
typedef struct _QLOAD_CTRL {
    // ... 字段 ...
#define QLOAD_FUNC_BUSY_TIME_STATS    // L5449
#define QLOAD_FUNC_BUSY_TIME_ALARM    // L5453
    // ...
} QLOAD_CTRL;
```

两个 `#define` 位于结构体定义体内部，**无任何条件包裹**。任何包含 `rtmp.h` 且 `AP_QLOAD_SUPPORT` 已定义的翻译单元都会无条件编译这两个宏下的所有代码。

- **结论**：`QLOAD_FUNC_BUSY_TIME_ALARM` **无条件已定义**。不是 Kconfig 选项，不能被 `.config` 关闭。

### 2.3 `QLOAD_FUNC_BUSY_TIME_STATS` — 统计路径守卫

同上，`rtmp.h:5449` 无条件 `#define`。

- **结论**：**无条件已定义**。

### 2.4 `CONFIG_HOTSPOT_R2` — HSTEST 元素守卫

**定义链路**（`config_ap.mk:359-363`）：
```makefile
#ifdef CONFIG_HOTSPOT
ifeq ($(CONFIG_HOTSPOT_SUPPORT),y)
WFLAGS += -DCONFIG_HOTSPOT_R2
endif
#endif
```

- `CONFIG_HOTSPOT`：make 变量，不在 `PKG_KCONFIG` 列表中，未传入编译环境 → `#ifdef` 条件假。
- `CONFIG_HOTSPOT_SUPPORT`：不在 `.config` 中，不在 `PKG_KCONFIG` 中 → `ifeq` 条件假。
- **结论**：`CONFIG_HOTSPOT_R2` **未定义**。

---

## 3. 当前配置下各路径编译状态

| 代码路径 | 位置 | 依赖宏 | 当前状态 | 效果 |
|---------|------|-------|---------|------|
| 整个文件 | L31-L1054 | `AP_QLOAD_SUPPORT` | **编译** | 全部 1055 行进入编译 |
| 告警前向声明 | L80-87 | `QLOAD_FUNC_BUSY_TIME_ALARM` | **编译** | 无影响 |
| `QBSS_LoadAlarm`（static） | L94-260 | `QLOAD_FUNC_BUSY_TIME_ALARM` | **编译** | 告警处理核心（含 `MiniportMMRequest` 和 `RTEnqueueInternalCmd`） |
| 告警阈值初始化 | L313-319 | `QLOAD_FUNC_BUSY_TIME_ALARM` | **编译** | `QBSS_LoadInit` 内阈值初始化 |
| `QBSS_LoadAlarmReset` 函数体 | L344-352 | `QLOAD_FUNC_BUSY_TIME_ALARM` | **编译** | 外部可调用 |
| `QBSS_LoadAlarmResume` 函数体 | L373-377 | `QLOAD_FUNC_BUSY_TIME_ALARM` | **编译** | 外部可调用 |
| `QBSS_LoadAlarmSuspend` 函数体 | L398-402 | `QLOAD_FUNC_BUSY_TIME_ALARM` | **编译** | static 内部使用 |
| `QBSS_LoadIsAlarmIssued` 双分支 | L451-459 | `QLOAD_FUNC_BUSY_TIME_ALARM` | **编译**（走真分支） | 检查并清除告警标志 |
| `QBSS_LoadIsBusyTimeAccepted` 阈值 | L482-491 | `QLOAD_FUNC_BUSY_TIME_ALARM` | **编译**（走真分支） | 检查忙时是否超标 |
| `QBSS_LoadUpdate` 告警变量声明 | L655-657 | `QLOAD_FUNC_BUSY_TIME_ALARM` | **编译** | `FlgIsBusyOverThreshold`, `FlgIsAlarmNeeded` |
| `QBSS_LoadUpdate` 时间周期重算 | L699-706 | `QLOAD_FUNC_BUSY_TIME_ALARM` | **编译** | `QBSS_LoadAlarmBusyTimeThresholdReset` 调用 |
| `QBSS_LoadUpdate` 辅信道阈值检查 | L749-758 | `QLOAD_FUNC_BUSY_TIME_ALARM` | **编译** | 辅信道告警触发条件 |
| `QBSS_LoadUpdate` 主信道阈值检查 | L782-792 | `QLOAD_FUNC_BUSY_TIME_ALARM` | **编译** | 主信道告警触发条件 |
| `QBSS_LoadUpdate` 告警状态机 | L834-880 | `QLOAD_FUNC_BUSY_TIME_ALARM` | **编译** | 告警计数累积 + `QBSS_LoadAlarm` 调用 |
| 统计初始化清零 | L307-311 | `QLOAD_FUNC_BUSY_TIME_STATS` | **编译** | `NdisZeroMemory` 清零统计数组 |
| 统计辅信道分桶 | L738-748 | `QLOAD_FUNC_BUSY_TIME_STATS` | **编译** | 辅信道忙时直方图 |
| 统计主信道分桶 | L771-781 | `QLOAD_FUNC_BUSY_TIME_STATS` | **编译** | 主信道忙时直方图 |
| 统计清除 | L903-907 | `QLOAD_FUNC_BUSY_TIME_STATS` | **编译** | `QBSS_LoadStatusClear` 内 |
| `Show_QoSLoad_Proc` 统计展示 | L936-964 | `QLOAD_FUNC_BUSY_TIME_STATS` | **编译**（走真分支） | `iwpriv` 显示忙时分布 |
| `QBSS_LoadStatusClear` 告警字段 | L908-914 | `QLOAD_FUNC_BUSY_TIME_ALARM` | **编译** | 告警变量清零 |
| `Set_QloadAlarmTimeThreshold_Proc` | L1017-1023 | `QLOAD_FUNC_BUSY_TIME_ALARM` | **编译** | `iwpriv` 设置时间阈值 |
| `Set_QloadAlarmNumThreshold_Proc` | L1045-1049 | `QLOAD_FUNC_BUSY_TIME_ALARM` | **编译** | `iwpriv` 设置次数阈值 |
| `MakeQBSSLoadIe` HSTEST 分支 | L509-513 | `CONFIG_HOTSPOT_R2` | **跳过**（走 `else`） | 直接调用标准 `QBSS_LoadElementAppend` |
| `QBSS_LoadElementAppend_HSTEST` | L520-551 | `CONFIG_HOTSPOT_R2` | **跳过**（死代码） | 函数定义不编译 |

---

## 4. 四个重点符号深度分析

### 4.1 `AP_QLOAD_SUPPORT` — 顶层守卫

- 控制范围：整个文件 L31-L1054
- 当前状态：**已定义**（因 `CONFIG_AP_SUPPORT` 已定义且 `VENDOR_FEATURE3_SUPPORT` 未定义）
- 性质：**硬编码**（不受 `.config` Kconfig 控制）
- 若未定义：整个文件为空，所有函数、调用点、结构体引用全部消失。外部 10+ 文件的 `#ifdef AP_QLOAD_SUPPORT` 调用处同步失效。

### 4.2 `QLOAD_FUNC_BUSY_TIME_ALARM` — 告警路径

- 控制范围：~16 个独立 `#ifdef` 块，覆盖告警全链路
- 当前状态：**已定义**（`rtmp.h:5453` 无条件 `#define`）
- 性质：**硬编码**（结构体内部 `#define`，不受 Kconfig 控制）
- **重要区分**：编译时**始终启用**，但运行时**默认禁用**——`QBSS_LOAD_ALRAM_BUSY_TIME_THRESHOLD` 默认值为 0（L70），使 `QBSS_LoadIsBusyTimeAccepted` 始终返回 TRUE（"忙时可接受"），且 `QBSS_LoadUpdate` 中 `QloadAlarmBusyTimeThreshold > 0` 条件为假，不会触发告警。用户需通过 `iwpriv ra0 set qloadalarmtimethres=90` 显式启用。

### 4.3 `QLOAD_FUNC_BUSY_TIME_STATS` — 统计路径

- 控制范围：5 个 `#ifdef` 块（清零、辅信道/主信道分桶、清除、显示）
- 当前状态：**已定义**（`rtmp.h:5449` 无条件 `#define`）
- 性质：**硬编码**
- 与告警路径统计复用：`QloadBusyCountPri[]` / `QloadBusyCountSec[]` 仅被 STATS 宏保护，但 `QBSS_LoadUpdate` 中告警阈值检测（ALARM 宏）和统计分桶（STATS 宏）在计算 `BusyTimeCcaNavTx` 上共享相同的输入值。

### 4.4 `CONFIG_HOTSPOT_R2` — HSTEST 元素

- 控制范围：`MakeQBSSLoadIe` 中分支（L509-513）+ `QBSS_LoadElementAppend_HSTEST` 函数定义（L520-551）
- 当前状态：**未定义**
- 性质：**Kconfig 控制**（通过 `config_ap.mk` WFLAGS 条件加入）
- 若未定义时：`MakeQBSSLoadIe` 走 `#else` 分支直接调用 `QBSS_LoadElementAppend`（标准 QBSS Load IE）
- 影响范围：HSTEST 版本的 IE 构建不会编译。标准 QBSS Load IE 不受影响。

---

## 5. 告警路径被排除的后果分析（假设场景）

问：**如果 `QLOAD_FUNC_BUSY_TIME_ALARM` 未被定义**（当前实际已定义，此为假设分析），哪些调用不会执行？

### 5.1 不编译的函数/代码块

| 函数/代码块 | 行号 | 涉及的关键调用 |
|------------|------|--------------|
| `QBSS_LoadAlarm()` 定义 | L114-230 | **`MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL)`**（L199）, **`RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...)`**（L227） |
| `QBSS_LoadAlarmBusyTimeThresholdReset()` | L249-259 | 纯数学计算，无非函数调用 |
| `QBSS_LoadInit` 告警初始化块 | L313-319 | `QBSS_LoadAlarmReset(pAd)` |
| `QBSS_LoadAlarmReset()` 函数体 | L344-352 | `HcGetQloadCtrl`, `QBSS_LoadAlarmBusyTimeThresholdReset` |
| `QBSS_LoadAlarmResume()` 函数体 | L373-377 | 置 `FlgQloadAlarmIsSuspended = FALSE` |
| `QBSS_LoadAlarmSuspend()` 函数体 | L398-402 | 置 `FlgQloadAlarmIsSuspended = TRUE` |
| `QBSS_LoadIsAlarmIssued()` 真分支 | L451-456 | 读并清除 `FlgQloadAlarm` |
| `QBSS_LoadIsBusyTimeAccepted()` 阈值检查 | L482-491 | 比较 `BusyTime >= QloadBusyTimeThreshold` |
| `QBSS_LoadUpdate` 变量声明 | L655-657 | `FlgIsBusyOverThreshold`, `FlgIsAlarmNeeded` |
| `QBSS_LoadUpdate` 时间重算 | L699-706 | `QBSS_LoadAlarmBusyTimeThresholdReset` |
| `QBSS_LoadUpdate` 辅信道阈值 | L749-758 | 忙时超阈值判断 |
| `QBSS_LoadUpdate` 主信道阈值 | L782-792 | 同上 |
| `QBSS_LoadUpdate` 告警状态机 | L834-880 | `QBSS_LoadAlarm(pAd)` 调用 |
| `QBSS_LoadStatusClear` 告警字段 | L908-914 | `FlgQloadAlarm` 等清零 |
| `Set_QloadAlarmTimeThreshold_Proc` 函数体 | L1017-1023 | `os_str_tol`, `QBSS_LoadAlarmReset` |
| `Set_QloadAlarmNumThreshold_Proc` 函数体 | L1045-1049 | `os_str_tol` |

### 5.2 关键外部调用链中断

**`MiniportMMRequest`**（L199）：
```
QBSS_LoadAlarm (L114-230, static, QLOAD_FUNC_BUSY_TIME_ALARM)
  └─ MiniportMMRequest(pAd, 0, pOutBuffer, FrameLen, NULL)  ← L199
      → HAL 层发送 Deauth 帧（停用 40MHz 带宽前踢掉不兼容 STA）
```
如果告警路径排除，40MHz → 20MHz 降宽时不会发送 Deauth 帧，不兼容 STA 不会被踢出。

**`RTEnqueueInternalCmd`**（L227）：
```
QBSS_LoadAlarm (L114-230)
  └─ RTEnqueueInternalCmd(pAd, CMDTHREAD_CHAN_RESCAN, ...)  ← L227
      → 内部命令队列 → 信道切换（频谱负载均衡）
```
如果告警路径排除，信道切换不会触发。

### 5.3 无告警时的替代行为

| 函数 | 当前（已定义） | 假设未定义时 |
|------|--------------|------------|
| `QBSS_LoadIsAlarmIssued` | 读完 `FlgQloadAlarm` 并清零后返回布尔值 | 直接返回 `FALSE`（L458 的 `#else`） |
| `QBSS_LoadIsBusyTimeAccepted` | 检查阈值是否超限，超限返回 FALSE | 直接返回 `TRUE`（L492，始终接受） |
| `Set_QloadAlarmTimeThreshold_Proc` | 更新 `QloadAlarmBusyTimeThreshold`，重置告警 | 空函数，返回 TRUE |
| `Set_QloadAlarmNumThreshold_Proc` | 更新 `QloadAlarmBusyNumThreshold` | 空函数，返回 TRUE |

外部调用这些函数的代码（如 `ap_autoChSel.c` 调用 `QBSS_LoadIsAlarmIssued`、`QBSS_LoadIsBusyTimeAccepted`）不会出现链接错误，因为函数签名仍在，但告警相关逻辑彻底旁路。

---

## 6. 补充说明

### 6.1 嵌套条件编译关系

```
AP_QLOAD_SUPPORT (L31)
  └─ QLOAD_FUNC_BUSY_TIME_ALARM   → 告警路径 (~16个块)
  └─ QLOAD_FUNC_BUSY_TIME_STATS   → 统计路径 (~5个块)
  └─ DOT11_N_SUPPORT              → 40MHz (L134-229, L712-763)
     └─ DOT11N_DRAFT3             → 降宽操作 (L135-221)
  └─ CONFIG_HOTSPOT_R2            → HSTEST (L509-513, L520-551)
  └─ MAP_R2                       → MAP R2 deauth (L205-208)
  └─ DOT11K_RRM_SUPPORT           → RRM 启用 (L287-288)
  └─ OCE_SUPPORT                  → OCE 更新 (L660-661, L806-813, L828-830)
  └─ ACS_CTCC_SUPPORT             → ACS (L667-669, L728-730)
  └─ OFFCHANNEL_SCAN_FEATURE      → 扫描 (L722-724)
  └─ SW_CONNECT_SUPPORT           → 软 STA (L130-132, L162-165)
```

### 6.2 关键设计观察

1. **三个核心开关均为硬编码**：`AP_QLOAD_SUPPORT`、`QLOAD_FUNC_BUSY_TIME_STATS`、`QLOAD_FUNC_BUSY_TIME_ALARM` 均不能在 `.config` 中关闭。这是 MediaTek SDK 的设计——代码体积和功能的取舍不是给用户的选项。

2. **告警编译 vs 运行时控制分离**：代码编译时包含全部告警逻辑，但运行时通过 `QBSS_LOAD_ALRAM_BUSY_TIME_THRESHOLD=0` 默认禁用告警。这是个合理的设计——用户可通过 `iwpriv` 按需启用，无需重新编译内核模块。

3. **`CONFIG_HOTSPOT_R2` 是唯一正常 Kconfig 控制的符号**，且当前配置下未定义。涉及代码 `QBSS_LoadElementAppend_HSTEST` 为编译期死代码——函数体完全不会进入二进制。
