# DVT 剩余小文件分析

---

## 1. `txcmdsu_dvt.c`（410行）

**Feature**: `txcmdsu` — Single User Tx Command SU 路径 DVT 测试

**注册**：`txcmdsu_dvt_init()` → `dvt_feature_register(dvt_ctrl, &txcmdsu_dvt)`

**命令表**（4个 handler）：

| 索引 | 函数 | iwpriv 用法 | 功能 |
|------|------|-------------|------|
| 0 | `txcmdsu_dvt_rate` | `dvt=txcmdsu-1-[Type]-[TxMode]-[BW]-[RATE]-[Nss]-[GI]-[HeLTF]-[ECC]-[STBC]` | 配置 SU 发送速率参数，通过 wmcu 下发 `ENUM_SYSDVT_TXCMDSU_RATE` |
| 1 | `txcmdsu_dvt_configure` | `dvt=txcmdsu-2-[Type][ValType][Val]` | 配置 SU 行为参数（protect / rate_type / duration / LSIG / trigger 参数 / SPL / BW / MCS / GI / LTF / COD 等），通过 wmcu 下发 `ENUM_SYSDVT_TXCMDSU_CFG` |
| 2 | `txcmdsu_dvt_state_get` | `dvt=txcmdsu-3` | 查询并 dump 完整统计信息（TX 模式、队列长度、MU/SU/NonHE/Sounding 发送计数和错误计数、RX 各类报告计数、SPL 统计、OMI 信息） |
| 3 | `txcmdsu_dvt_txctrl_get` | `dvt=txcmdsu-4-[Type]` | 查询硬件 TX 控制寄存器的当前配置，按 type 分别返回并 dump TXDATA / Protect / Trigger / Global(PFM) 的当前值 |

**主要数据结构关联**：
- `_DVT_TXCMDSU_CMD_RATE` — 速率参数结构
- `_DVT_TXCMDSU_CMD_CFG` — 配置参数结构（type + val_type + val）
- `dvt_txcmdsu_statistic` — 完整统计结构（含 SWQ/TxQ/TxDoneQ/ACQ 队列长度、tx_cnt / tx_err_cnt / rx_cnt / spl_cnt 统计数组、OMI 字段）
- `_TXM_TXCMD_SU_TXDATA_REC` — TXDATA 记录 dump
- `_TXM_TXCMD_SU_TRIG_REC` — Trigger 记录 dump
- `_TXM_TXCMD_SU_PROTECT_REC` — Protect 记录 dump
- `_PFM_CTRL / _PFM_REC` — Performance Monitor 记录 dump

**依赖的接口**：
- `dvt_ut_wmcu_send()` — 发 wmcu 命令并等待固件响应
- 枚举 `ENUM_SYSDVT_TXCMDSU` + 子类型 `ENUM_SYSDVT_TXCMDSU_RATE / _CFG / ENUM_SYSDVT_TXCMD_STAT / ENUM_SYSDVT_TXCMD_TXCTRL`

**特征**：功能完整，4 个 handler 均有完整实现，无 stub。属于底层 TX 路径的精确控制与排查工具。

---

## 2. `wrap_dvt.c`（163行）

**Feature**: `wrap` — 高层集成/场景测试的包装层

**注册**：`wrap_dvt_init()` → `dvt_feature_register(dvt_ctrl, &wrap_dvt)`

**命令表**（10 个 handler，按测试用例编号范围命名）：

| 索引 | 函数 | 覆盖用例 | 实现状态 | 功能 |
|------|------|----------|----------|------|
| 0 | `wrap_dvt_1_6_basic_test` | 1~6 | **实现** | 创建 pseudo STA 模板并连接 |
| 1 | `wrap_dvt_7_10_sw_rx_test` | 7~10 | **实现** | pseudo STA 断开 |
| 2 | `wrap_dvt_11_15_sw_tx_test` | 11~15 | **实现** | 等待 WSYS connect event + 流量吞吐量检测（`DVT_NOTIFY_WSYS_CONNECT_EVENT` + `DVT_NOTIFY_TRAFFIC_TPUT_DETECT_EVENT`） |
| 3 | `wrap_dvt_16_24_hw_tx_test` | 16~24 | **实现** | 通过 wmcu 下发 `ENUM_SYSDVT_APPS` 类型 `APPS_TYPE_TEST` 命令，验证 HW TX 路径 |
| 4 | `wrap_dvt_25_28_dynamc_txbuf_test` | 25~28 | **stub** | 仅 LOG |
| 5 | `wrap_dvt_29_30_cr_mirror_test` | 29~30 | **stub** | 仅 LOG |
| 6 | `wrap_dvt_31_48_peak_tput_test` | 31~48 | **stub** | 仅 LOG |
| 7 | `wrap_dvt_49_52_reset_flow_test` | 49~52 | **stub** | 仅 LOG |
| 8 | `wrap_dvt_53_60_dual_card_test` | 53~60 | **stub** | 仅 LOG |
| 9 | `wrap_dvt_61_64_advance_test` | 61~64 | **stub** | 仅 LOG |

**关键代码分析**：
- 全局静态变量 `struct dvt_seudo_sta sta` — 在 basic test 中创建、在 SW_RX test 中销毁
- `wrap_dvt_11_15_sw_tx_test` 接收 WCID 参数，使用 `dvt_ut_notify_wait()` 阻塞等待 WSYS 连接事件，再用 `dvt_ut_notify_wait_threshold()` 等待吞吐量超过阈值（1 pkt/s），是典型的异步事件等待模式
- `wrap_dvt_16_24_hw_tx_test` 使用 `dvt_wmcu_request` + `ENUM_SYSDVT_APPS` 验证固件侧 APPS 模块的响应，收到响应后 dump test1~test4

**依赖的接口**：
- `dvt_ut_seudo_sta_template_get()` / `dvt_ut_seudo_sta_connect()` / `dvt_ut_seudo_sta_disconnect()`
- `dvt_ut_notify_wait()` — 同步等待 DVT 通知事件
- `dvt_ut_notify_wait_threshold()` — 带吞吐量阈值的等待
- `dvt_ut_wmcu_send()` — wmcu 命令通道（APPS 类型）
- 枚举 `DVT_NOTIFY_WSYS_CONNECT_EVENT` / `DVT_NOTIFY_TRAFFIC_TPUT_DETECT_EVENT`

**特征**：10 个 handler 中仅前 4 个（基本/断开/软件 TX/硬件 TX）有实现，后 6 个为 stub。该文件覆盖场景范围广（1~64 号用例），但实质内容少，多数 stub 只有日志打印。

---

## 3. 两个文件的对比

| 维度 | `txcmdsu_dvt.c` | `wrap_dvt.c` |
|------|------------------|--------------|
| 行数 | 410 | 163 |
| Handler 数 | 4 | 10 |
| 完善度 | 100% 实现 | 40% 实现，60% stub |
| 测试层级 | 底层 TX 参数精确控制 | 高层场景集成测试 |
| 核心机制 | `dvt_ut_wmcu_send()` + 固件交互 | `dvt_ut_notify_wait()` 事件等待 + pseudo STA |
| 数据结构 | 多个详细统计/配置结构 | 简单 apps_info |
| 调试价值 | 高——可精确控制/读取 TC 路径各参数 | 中——场景级验证，stub 居多 |

两个文件的共同依赖：`framework_dvt.h`、`dvt_ut_wmcu_send()`、`dvt_feature_register()`。
