# 追溯：ap/ 小文件合并

> 追溯日期：2026-07-11
> 范围：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/` 下四个小文件

---

## 文件 1：`ap_wds_inf.c`（112 行）

### 概览

WDS（Wireless Distribution System）接口层，注册/打开/关闭/移除 WDS 虚拟网卡。全文件受 `#ifdef WDS_SUPPORT` 保护。原始模块名 `ap_wds.c`，作者 Fonchi（2007-02-13创建）。

### 函数清单

| 函数 | 行号 | 说明 |
|---|---|---|
| `RT28xx_WDS_Init()` | 42–59 | 注册 WDS 接口。构造 `RTMP_OS_NETDEV_OP_HOOK` 填充 `open/stop/xmit/ioctl/get_stats` 回调，通过 `CMD_RTPRIV_IOCTL_WDS_INIT` 下发给核心层 |
| `wds_virtual_if_open()` | 62–82 | 打开 WDS 虚拟网卡。调用 `VIRTUAL_IF_INIT/UP` 后执行 `RT_MOD_INC_USE_COUNT`、`RT_MOD_HNAT_REG`、`netif_start_queue` |
| `wds_virtual_if_close()` | 85–104 | 关闭 WDS 虚拟网卡。停止队列 → `VIRTUAL_IF_DOWN/DEINIT` → `RT_MOD_HNAT_DEREG` → `RT_MOD_DEC_USE_COUNT` |
| `RT28xx_WDS_Remove()` | 107–110 | 移除 WDS 接口，通过 `CMD_RTPRIV_IOCTL_WDS_REMOVE` 下发 |

### 编译条件

- 外层：`#ifdef WDS_SUPPORT` — 整个文件

### 依赖

- `rtmp_comm.h`、`rt_os_util.h`、`rt_os_net.h`（MTK 驱动公共头文件）
- 调用 `RTMP_AP_IoctlHandle()`、`VIRTUAL_IF_INIT/UP/DOWN/DEINIT`、`RT_MOD_INC_USE_COUNT/DEC_USE_COUNT`、`RT_MOD_HNAT_REG/DEREG`

### 合并建议

可被 `ap_wds.c`（核心实现文件）吸收。四个函数均是标准接口转发/虚拟网卡钩子，合并后不会增加核心文件的语义负担。注意 `#ifdef WDS_SUPPORT` 保护范围需一致。

---

## 文件 2：`ap_wpa.c`（222 行）

### 概览

WPA 安全协议相关的辅助函数：PTK 状态查询、MIC 错误事件处理、CounterMeasure（反制措施）定时器、PTK Rekey 触发。原始模块名 `wpa.c`，作者 Jan Lee（03-07-22创建），Rory Chen（04-11-29 添加 WPA2PSK）。

### 函数清单

| 函数 | 行号 | 说明 |
|---|---|---|
| `PACInquiry()` | 40–48 | 端口访问控制查询。通过 WCID 获取 `MAC_TABLE_ENTRY`，返回 `pEntry`（含 Privacy 和 WpaState 信息） |
| `ap_handle_mic_error_event()` | 50–55 | MIC 错误事件处理入口。直接调用 `RTMP_HANDLE_COUNTER_MEASURE` 后返回 |
| `HandleCounterMeasure()` | 64–143 | 核心：反制措施逻辑。检查 entry 状态（跳过 PeerAP/Repeater，要求 PTK/GTK 就绪），递增 `MICFailureCounter`，通过 cfg80211 上报 `michael_mic_failure` 事件。若 60 秒内第二次触发则解除所有关联 STA（`MlmeDeAuthAction`），设置 `BANClass3Data=TRUE`，启动 60 秒定时器 |
| `CMTimerExec()` | 153–181 | 反制措施定时器到期回调。清除 `BANClass3Data`，重置所有 entry 的 `CMTimerRunning` 标志 |
| `Set_PtkRekey_Proc()` | 185–221 | PTK Rekey 触发。针对 PSK/WPA2/WPA3-192/OWE 模式的 entry，将 `WpaState` 重置为 `AS_PTKSTART`，清除重试计数器，设置 `PrivacyFilter`（非 cfg80211 路径下还会调用 `WPABuildPairMsg1`） |

### 编译条件

- `#ifndef RT_CFG80211_SUPPORT` — 部分代码块（关联 STA 循环、`WPABuildPairMsg1` 等）
- `#ifdef RT_CFG80211_SUPPORT` — `cfg80211_michael_mic_failure` 调用
- `#ifdef TXRX_STAT_SUPPORT` — `TKIPCounterMeasuresInvokedCnt` 统计
- `#ifdef MAP_R2` — `wapp_handle_sta_disassoc` 调用

### 依赖

- `rt_config.h`（驱动核心头文件）
- `entry_get()`、`tr_entry_get()`、`VALID_UCAST_ENTRY_WCID()`
- `RTMPCancelTimer()`、`RTMPSetTimer()`
- `RTMPSendWirelessEvent()`、`ApLogEvent()`
- `cfg80211_michael_mic_failure()`（cfg80211 路径）
- `MlmeDeAuthAction()`（MLME 动作）

### 合并建议

建议合并到 `ap_cfg.c` 或 `ap_security.c`（如果存在）。理由：
- `PACInquiry` 是通用查询函数，与安全配置查询逻辑相邻
- `HandleCounterMeasure` / `CMTimerExec` 是安全定时器管理，与 `ap_cfg` 中的 AP 配置定时器（如 `ApCfg.CounterMeasureTimer`）使用同一批字段
- `Set_PtkRekey_Proc` 是安全配置操作，语义上属于安全配置管理

注意保留所有 `#ifdef` 编译条件，避免因合并导致符号暴露。

---

## 文件 3：`apcli_link_cover.c`（135 行）

### 概览

AP-Client 链路覆盖（Link Cover）机制：创建/管理/销毁一个内核线程，用于监控 2G/5G 双频 AP-Client 的链路状态。双频协同场景下，其中一个频段作为链路监控线程等待另一频段的链路更新。原始模块名 `apcli_ctrl.c`，作者 Fonchi（2006-06-23 为 rt61-APClient 修改）。

### 函数清单

| 函数 | 行号 | 说明 |
|---|---|---|
| `ApcliLinkMonitorThread()` | 34–99 | APCLI 链路监控线程主循环。判断本接口是 5G 还是 2G，等待另一频段的链路更新信号。通过 `RtmpOSTaskWait` 进入等待，收到 `KILLED` 或 `HALT_IN_PROGRESS` 时退出 |
| `RtmpApcliLinkTaskInit()` | 101–118 | 初始化链路监控任务。构造 `RTMP_OS_TASK`，调用 `RtmpOSTaskAttach(ApcliLinkMonitorThread)` 创建线程 |
| `RtmpApcliLinkTaskExit()` | 120–132 | 销毁链路监控任务。调用 `RtmpOSTaskKill` 终止线程，失败时打印错误日志 |

### 编译条件

- 外层：`#ifdef APCLI_SUPPORT`
- 内层：`#ifdef APCLI_LINK_COVER_SUPPORT` — 整个文件

### 依赖

- `rt_config.h`（驱动核心头文件）
- `p5G_pAd` / `p2G_pAd` — 外部全局指针，声明在同目录下的某个 `.c` 或头文件中
- `RTMP_OS_TASK` 系列 API：`RtmpOSTaskCustomize`、`RtmpOSTaskWait`、`RtmpOSTaskAttach`、`RtmpOSTaskKill`、`RTMP_OS_TASK_LEGALITY` 等
- `RTMP_SET_FLAG()`（`fRTMP_ADAPTER_HALT_IN_PROGRESS`）

### 合并建议

建议合并到 `apcli.c` 或 `apcli_ctrl.c`（核心文件）。理由：
- 三个函数构成一个完整的功能单元（线程创建→运行→销毁），功能边界清晰
- 依赖关系简单，仅依赖 `RTMP_OS_TASK` 基础设施和 `p5G_pAd`/`p2G_pAd` 全局变量
- 合并后可消除一个独立文件的编译开销

注意合并时需同时携带 `#ifdef APCLI_SUPPORT` 和 `#ifdef APCLI_LINK_COVER_SUPPORT` 保护。

---

## 文件 4：`ap_sanity.c`（30 行）

### 概览

目前**仅有文件头注释 + `#include "rt_config.h"`**，没有实际函数体。原始模块描述为"处理关联相关请求（来自 WSTA 或本地 MLME）"，作者 John Chang（2003-08-14 为 11g soft-AP 创建，2004-12-30 合并 STA 驱动）。

### 内容清单

| 内容 | 行号 | 说明 |
|---|---|---|
| 版权头（MediaTek 2020） | 1–12 | 标准 MediaTek 闭源许可证 |
| 模块注释 | 13–27 | 原始说明：`ap_sanity.c`，Handle association related requests, 作者 John Chang |
| `#include "rt_config.h"` | 29 | 仅有的一行有效代码 |
| 尾部空行 | 30 | 文件结束 |

### 编译条件

无。不受任何 `#ifdef` 保护。

### 依赖

- `rt_config.h`

### 合并建议

**建议直接删除或留作占位**。理由：
- 30 行中 28 行是注释/许可证，仅有 1 行 include，无任何函数定义
- 可能是早期从上游同步时遗留的空壳文件，实际关联处理逻辑可能在 `ap_assm.c`、`ap_autochnl.c` 或其他文件中
- 如果确定为废弃空壳，可以从 Makefile/Kbuild 中移除编译项；如果未来需要填充，保留占位也行

---

## 汇总对照

| 文件 | 行数 | 有效代码行（估） | 函数数 | 编译保护 | 合并优先级 |
|---|---|---|---|---|---|
| `ap_wds_inf.c` | 112 | ~70 | 4 | `#ifdef WDS_SUPPORT` | 中 — 可并入 `ap_wds.c` |
| `ap_wpa.c` | 222 | ~170 | 5 | 多处 `#ifdef` 嵌套 | 高 — 可并入 `ap_cfg.c` 或 `ap_security.c` |
| `apcli_link_cover.c` | 135 | ~95 | 3 | `APCLI_SUPPORT` + `APCLI_LINK_COVER_SUPPORT` | 中 — 可并入 `apcli.c` |
| `ap_sanity.c` | 30 | 1 | 0 | 无 | 低 — 空壳文件，可删除或留作占位 |

