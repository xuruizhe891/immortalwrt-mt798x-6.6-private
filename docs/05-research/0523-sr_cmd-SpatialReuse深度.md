# sr_cmd.c 空间复用深度解析

> **版本**: v9.2 | **日期**: 2026-07-03 | **设备**: MT7992 / MT7990 / MT7993 / MT7986 / MT7915 (SR_V2/SR_V1)
> **阅读范围**: sr_cmd.c (13376行) + sr_cmd.h (1907行)
> **源路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/sr_cmd.c`
> **编译宏**: `CFG_SUPPORT_FALCON_SR`
> **功能**: 802.11ax Spatial Reuse 的完整固件命令协议——能力协商、参数配置、PHY 调优、查询监控、Mesh 拓扑感知 SR 控制。

---

## 一、SR 概念概述

**Spatial Reuse（空间复用）** 是 802.11ax（Wi-Fi 6）引入的核心机制，允许 AP 在同频道的 OBSS（Overlapping BSS）干扰环境下，通过动态调整 CCA 阈值来并发传输数据，从而提升频谱效率。

- **OBSS_PD（OBSS Packet Detection）阈值**：当收到的 OBSS 帧 RSSI 低于此阈值时，STA/AP 可以忽略该帧并启动并发传输。802.11ax 标准定义 OBSS_PD 最小值为 -82 dBm，可调范围为 -62 ~ -82 dBm。
- **SRG（Spatial Reuse Group）**：同一 SRG 内的设备共享 BSS Color 或 Partial BSSID，彼此之间不视为 OBSS 干扰。SRG 成员间不需要应用 OBSS_PD 限制即可并发传输。
- **Non-SRG**：不属于任何 SRG 的普通 OBSS 场景，完全依赖 OBSS_PD 阈值判断是否可以空间复用。

本模块负责将 Host 端的 SR 配置封装为固件命令，通过 Andes MCU 通信框架发送到 WiFi 协处理器（N9 核），由固件在硬件层面执行空间复用策略。

---

## 二、函数全景分类

函数按功能分为 **7 大类**，共约 200+ 个接口函数（含 Set/Show/Print/Uni 四组协议变体）：

### 2.1 SR enable/disable 类（开关控制）

| 函数 | 行号 | 说明 |
|------|------|------|
| `SetSrCfgSrEnable` | 3817–3834 | 启用/禁用全局 SR 功能（iwpriv `srcfgsren`） |
| `SetSrCfgESrEnable` | 3837–3852 | 启用/禁用 Enhanced SR（增强空间复用，SR_V2） |
| `SetSrCfgSrSdEnable` | 3855–3874 | 启用/禁用 SR Scene Detection 场景检测 |
| `SetSrCfgSrBf` | 3877–3897 | 启用/禁用 SR 模式下的 Beamforming |
| `SetSrCfgSrAtf` | 3899–3919 | 启用/禁用 SR Air Time Fairness |
| `SetSrCfgFnqEnable` | 4170–4192 | 启用/禁用 Freeze Normal Queue（SR 窗口内冻结普通队列） |
| `SetSrCfgDPDEnable` | 4194–4212 | 启用/禁用 SR Digital Pre-Distortion |
| `SetSrCfgSrTxEnable` | 4214–4232 | 启用/禁用 SR TX 路径 |
| `SetSrCfgSrTxAlignEnable` | 4254–4272 | 启用/禁用 SR TX 对齐 |
| `SetSrCfgObssMonitorEnable` | 4234–4252 | 启用/禁用 OBSS 监听 |
| `SetSrCfgDISRTEnable` | 3941–3959 | 启用/禁用 DISRT（Distance-based SR） |
| `SetSrCfgSrMode` | 3921–3939 | 设置 SR 模式（V1/V2） |

### 2.2 SR parameter 配置类（OBSS_PD / SRG 参数）

| 函数 | 行号 | 说明 |
|------|------|------|
| `SetSrCapAll` | 1127–1451 | 配置全部 SR 能力标志位（SR_V1: 12 参数，SR_V2: 20 参数） |
| `SetSrParaAll` | 1453–1624 | 配置 OBSS_PD 阈值、发射功率限制等 9 个核心 SR 参数 |
| `SetSrCondAll` | 2000–2267 | 配置 SR 触发条件（RCPI 速率掩码、周期限制等） |
| `SetSrSrgBitmap` | 4342–4474 | 设置 SRG BSS Color / Partial BSSID Bitmap |
| `SetSrSelfSrgInfo` | 4889–4994 | 设置本机 SRG 信息（BSS Color、Partial BSSID） |

### 2.3 SR PHY parameter 类（物理层参数）

| 函数 | 行号 | 说明 |
|------|------|------|
| `SetSrRcpiTblAll` | 2269–2383 | 配置 RCPI → MCS 映射表（14 个 MCS 条目） |
| `SetSrRcpiTblOfstAll` | 2385–2654 | 配置 RCPI Offset（带宽/STBC/LDPC/DCM 等修正因子） |
| `SetSrQCtrlAll` | 2656–2870 | 配置 SR 队列控制（Backoff 掩码、CW、Suspend） |
| `SetSrIBPDAll` | 2872–2996 | 配置 Inter-BSS PPDU 判定规则（BSS Color/MU/PAID/MAC 比对） |
| `SetSrNRTAll` | 2998–3188 | 配置 Neighbor RSSI Table（邻居 RSSI 表） |
| `SetSrNRTCtrlAll` | 3211–3449 | 配置 Neighbor RSSI Table 控制参数 |
| `SetSrFNQCtrlAll` | 3451–3584 | 配置 Freeze Normal Queue 控制 |
| `SetSrFrmFiltAll` | 3586–3679 | 配置 SR 帧过滤 |
| `SetSrInterPsCtrlAll` | 3681–3815 | 配置 Inter-PS（跨 BSS 省电）控制 |
| `SetSrCfgDabsMode` | 4294–4312 | 设置 DABS 模式 |
| `SetSrCfgSrRateOffset` | 4314–4340 | 设置 SR Rate Offset |

### 2.4 SR query/status 类（查询）

| 函数 | 行号 | 说明 |
|------|------|------|
| `ShowSrCap` | 6442–6461 | 查询当前 SR 能力配置 |
| `ShowSrPara` | 6588–6607 | 查询当前 SR 参数 |
| `ShowSrInd` | 6609–6626 | 查询 SR 指标（Valid Count、PPDU Count） |
| `ShowSrInfo` | 6628–6733 | 查询 DropTA 和 STA 信息 |
| `ShowSrCond` | 6735–6753 | 查询 SR 条件配置 |
| `ShowSrRcpiTbl` | 6755–6773 | 查询 RCPI 表 |
| `ShowSrQCtrl` | 6795–6813 | 查询队列控制 |
| `ShowSrCnt` | 7428–7446 | 查询 SR 计数器（Entry 统计） |
| `ShowSrSd` | 7448–7466 | 查询 Scene Detection 场景检测数据 |
| `ShowSrSrgBitmap` | 7468–7486 | 查询 SRG Bitmap |
| `ShowSrSiga` | 7507–7524 | 查询 SIGA 标志 |
| `ShowSrTxCount` | 6511–6586 | 查询 SR TX 计数 |

### 2.5 SR capability 类（能力协商）

| 函数 | 行号 | 说明 |
|------|------|------|
| `SetSrCapAll` | 1127–1451 | 核心能力协商函数（同时属于 parameter 类） |
| `ShowSrCapEsrEn` | 6463–6477 | 查询 Enhanced SR 能力状态 |
| `ShowSrCapNonSrgEn` | 6479–6493 | 查询 Non-SRG 能力状态 |
| `ShowSrCfgSrSupportMode` | 7930–7949 | 查询 SR 支持模式 |

### 2.6 SR Mesh 拓扑类（Mesh 多跳网络 SR）

| 函数 | 行号 | 说明 |
|------|------|------|
| `SetSrMeshSrgBitmap` | 4476–4599 | 设置 Mesh SRG Bitmap（BH/FH 回传链路） |
| `SetSrMeshTopo` | 5834–5952 | 设置 Mesh 拓扑信息（设备数、角色、SR 支持模式） |
| `SetSrMeshRemoteFhRssi` | 5057–5225 | 设置远端 FH 节点 RSSI |
| `SetSrMeshRemoteBhInfo` | 5680–5793 | 设置远端 BH 节点信息 |
| `SetSrMeshUlMode` | 6015–6217 | 设置 Mesh 上行模式 |
| `SetSrMeshTopoLock` | 4996–5055 | 锁定 Mesh 拓扑状态 |
| `SetSrMeshStaThreshold` | 5227–5315 | 设置 Mesh STA 下行阈值 |
| `SetSrMeshBHSrgBitmap` | 5458–5599 | 设置 BH 链路 SRG Bitmap |
| `SetSrMeshFHSrgBitmap` | 5317–5456 | 设置 FH 链路 SRG Bitmap |
| `SetSrMeshBHDownThreshold` | 5601–5620 | 设置 BH 下行阈值 |
| `SetSrMeshBHDownLinkForbidSR` | 5641–5659 | 禁止 BH 下行链路 SR |
| `SetSrMeshUplinkEvent` | 5954–6013 | 发送 Mesh 上行流量事件 |
| `SetSrMeshMapBalance` | 5795–5832 | 设置 Mesh MAP 负载均衡 |
| `SetSrMeshStaModeRptLock` | 6298–6362 | 锁定 Mesh STA 模式上报 |
| `SetSrMeshRemoteStaHe` | 6364–6440 | 设置远端 STA HE 能力 |
| `SrMeshTopologyUpdatePeriodic` | 791–797 | Mesh 拓扑周期性更新定时器 |
| `SrMeshTopologyUpdatePerBand` | 829–1124 | 按 Band 执行 Mesh 拓扑更新 |
| `SetSrSiga` | 4601–4790 | 设置 SIGA 字段标志（用于 Mesh SR 信令） |
| `SetSrSigaAuto` | 4792–4887 | 自动 SIGA 标志设置 |

### 2.7 CSR（Coordinated Spatial Reuse）类

| 函数 | 行号 | 说明 |
|------|------|------|
| `SetCsrEnable` | 10780–10791 | 启用 Coordinated SR |
| `SetCsrCoordAPInfo` | 10904–10964 | 设置协调 AP 信息 |
| `SetCsrStaInfo` | 10966–11001 | 设置 CSR STA 信息 |
| `SetCsrFixRate` | 10861–10885 | 设置 CSR 固定速率 |
| `SetCsrFixNofiyPwr` | 10835–10859 | 设置 CSR 固定通知功率 |
| `SetCsrCoordAPUpdateMode` | 10818–10833 | 设置协调 AP 更新模式 |
| `SetCsrStaUpdateMode` | 10887–10902 | 设置 STA 更新模式 |

### 2.8 MCU 命令发送 & 事件处理（底层协议）

| 函数 | 行号 | 说明 |
|------|------|------|
| `SrCmd` | 8821–8860 | 基础 SR 命令发送（EXT_CMD_ID_SR_CTRL → HOST2N9） |
| `SrCmdShow` | 8750–8817 | 查询类命令包装器 |
| `SrCmdSRUpdateCap` | 7952–8009 | 发送 SR 能力更新命令（SR_V1/V2 自适应） |
| `SrCmdSRUpdatePara` | 8011–8049 | 发送 SR 参数更新命令 |
| `UniCmdSRUpdateCap` | 9414–9470 | 统一命令接口：SR 能力更新 |
| `UniCmdSRUpdatePara` | 9472–9530 | 统一命令接口：SR 参数更新 |
| `UniSrCmdShow` | 8862–9001 | 统一命令接口：查询封装 |
| `EventSrHandler` | 11182–11304 | SR 事件分发处理器 |
| `SRRcpiConv` | 160, 12675–12695 | RCPI → dBm 转换 |
| `SRDbmConv` | 161, 12697–12704 | dBm → RCPI 转换 |

---

## 三、关键函数精读

### 3.1 SetSrCapAll（行 1127–1451）

**功能**：配置 SR 的全部硬件能力标志位，是空间复用功能的主开关和特性交换机。支持 SR_V1（MT7915，12 个参数）和 SR_V2（MT7986/MT799x，20 个参数）两套协议。

**关键参数（输入）**：

| 参数序号 | SR_V1 含义 | SR_V2 含义 | 结构体字段 |
|----------|-----------|-----------|-----------|
| 0 | SrEn（SR 总开关） | 同 | `WH_SR_CAP_T_SR_V2.fgSrEn` |
| 1 | SrgEn（SRG 启用） | 同 | `fgSrgEn` |
| 2 | NonSrgEn（Non-SRG 启用） | 同 | `fgNonSrgEn` |
| 3 | SingleMdpuRtsctsEn | 同 | `fgSingleMdpuRtsctsEn` |
| 4 | HdrDurEn | 同 | `fgHdrDurEn` |
| 5 | TxopDurEn | 同 | `fgTxopDurEn` |
| 6 | NonSrgInterPpduPresv | 同 | `fgNonSrgInterPpduPresv` |
| 7 | SrgInterPpduPresv | 同 | `fgSrgInterPpduPresv` |
| 8 | SrRemTimeEn | **SMpduNoTrigEn**（单 MPDU 无触发） | `fgSMpduNoTrigEn` |
| 9 | ProtInSrWinDis | **SrgBssidOrder**（SRG BSSID 排序） | `fgSrgBssidOrder` |
| 10 | TxCmdDlRateSelEn | **CtsAfterRts** | `fgCtsAfterRts` |
| 11 | AmpduTxCntEn | **SrpOldRxvEn**（旧 RXV SRP） | `fgSrpOldRxvEn` |
| 12–19 | —（SR_V1 结束） | SrpNewRxvEn, SrpDataOnlyEn, FixedRateSrREn, WtblSrREn, SrRemTimeEn, ProtInSrWinDis, TxCmdDlRateSelEn, AmpduTxCntEn | 见 `WH_SR_CAP_T_SR_V2` |

**结构体类型**：
- SR_V1：`struct SR_CMD_SR_CAP_T_SR_V1`（定义于 `sr_cmd.h:1182`），包含 `SR_CMD_T rSrCmd` + `WH_SR_CAP_T_SR_V1 rSrCap`
- SR_V2：`struct SR_CMD_SR_CAP_T_SR_V2`（定义于 `sr_cmd.h:1189`），包含 `SR_CMD_T rSrCmd` + `WH_SR_CAP_T_SR_V2 rSrCap`
- Unified Command：`struct UNI_CMD_SR_HW_CAP_T`（使用 `UNI_CMD_SR_HW_CAP` tag）

**固件命令发送流程**：
1. SR_V1/非Unified：`SrCmdSRUpdateCap()` → 构建 `SR_CMD_SR_CAP_T_SR_V1/V2` → `AndesAllocCmdMsg` → `AndesInitCmdMsg(attr)` → `AndesAppendCmdMsg` → `AndesSendCmdMsg`
2. SR_V2 Unified：`UniCmdSRUpdateCap()` → 构建 `UNI_CMD_SR_HW_CAP_T` → `AndesAllocUniCmdMsg` → `chip_cmd_tx`

**参数校验**：每个参数通过 `IsFlag()` 校验必须为 0 或 1。失败时打印完整参数格式帮助信息。

### 3.2 SetSrParaAll（行 1453–1624）

**功能**：配置 SR 的物理层核心参数，包括 OBSS_PD 阈值、发射功率限制、RCPI 源选择等 9 个参数。这些参数直接影响空间复用引擎的灵敏度/激进程度。

**关键参数（输入）**：

| 序号 | 参数名 | 类型 | 范围 | 默认值 | 说明 |
|------|--------|------|------|--------|------|
| 0 | NonSrgPdThr | `INT32` → `UINT8` | -110 ~ -62 dBm | -62 dBm | Non-SRG OBSS_PD 阈值（输入为正，内部取反） |
| 1 | SrgPdThr | `INT32` → `UINT8` | -110 ~ -62 dBm | -62 dBm | SRG OBSS_PD 阈值 |
| 2 | PeriodOfst | `UINT32` → `UINT8` | 0 ~ 63 | 0 | SR 周期偏移（hex 解析） |
| 3 | RcpiSourceSel | `UINT32` → `UINT8` | 0 ~ 3 | — | RCPI 天线源选择（ANT_0 ~ ANT_3） |
| 4 | ObssPdMin | `INT32` → `UINT16` | -127 ~ 0 dBm | -82 dBm | OBSS_PD 最小偏移 |
| 5 | ObssPdMinSrg | `INT32` → `UINT16` | -127 ~ 0 dBm | -82 dBm | SRG OBSS_PD 最小偏移 |
| 6 | RespTxPwrMode | `UINT32` → `enum` | 0/1 | — | 响应发射功率模式（`WH_ENUM_SR_RESP_TXPWR_NO_RESTRIC` / `RESTRIC`） |
| 7 | TxPwrRestricMode | `UINT32` → `enum` | 0/1/2 | — | 发射功率限制模式（NO_RESTRIC / FOLLOW_SPEC / FOLLOW_MTK） |
| 8 | ObssTxPwrRef | `UINT32` → `UINT8` | 0 ~ 30 | 21 | OBSS 发射功率参考值 |

**结构体**：`struct WH_SR_PARA_T`（定义于 `sr_cmd.h:453`），字段与参数一一对应。

**固件命令**：非 Unified 路径调用 `SrCmdSRUpdatePara()`（行 8011），Unified 路径调用 `UniCmdSRUpdatePara()`（行 9472），均发送到 HOST2N9。

**关键常量（sr_cmd.c:53–64）**：
```c
#define SR_PARA_PD_THR_MAX      -62   // OBSS_PD 阈值上限
#define SR_PARA_PD_THR_MIN      -110  // OBSS_PD 阈值下限
#define SR_PARA_PD_MIN_DEFAULT  -82   // 802.11ax 规范默认值
#define SR_PARA_OBSS_TXPWR_REF_DEFAULT  21
```

### 3.3 SetSrCondAll（行 2000–2267）

**功能**：配置空间复用的触发条件——SR 引擎根据收到的 OBSS 帧的 RCPI（Received Channel Power Indicator）和速率类型判断是否可以启动并发传输。

**关键参数**：

| 参数 | SR_V1 | SR_V2 | 说明 |
|------|-------|-------|------|
| fgSrRcpiSel | — | 是 | RCPI 选择策略（V2 新增） |
| fgSrRcpiCckRateEn | 是 | 是 | CCK 速率时启用 RCPI 判断 |
| fgSrMacRcpiRateEn | 是 | 是 | MAC 层 RCPI 速率判断 |
| fgSrRxvRcpiRateEn | 是 | 是 | RXV 模块 RCPI 速率判断 |
| fgSrRcpiHeRateEn | 是 | 是 | HE 速率 RCPI 判断 |
| fgSrRcpiVhtRateEn | 是 | 是 | VHT 速率 RCPI 判断 |
| fgSrRcpiHtRateEn | 是 | 是 | HT 速率 RCPI 判断 |
| fgSrRcpiLgRateEn | 是 | 是 | Legacy 速率 RCPI 判断 |
| fgSrRcpiEhtRateEn | — | 是 | EHT（WiFi 7）速率 RCPI 判断（V2） |
| fgSrRxvEntry | 是 | 是 | 是否使用 RXV entry 方式 |
| fgSrPeriodLimitEn | 是 | 是 | 周期限制使能 |
| u1SrPeriodLimit | 是 | 是 | 周期限制值（0–255） |

**结构体**：SR_V1 使用 `SR_COND_T_SR_V1`（`sr_cmd.h:493`），SR_V2 使用 `WH_SR_COND_T_SR_V2`（`sr_cmd.h:508`）。

### 3.4 SetSrRcpiTblAll（行 2269–2383）

**功能**：配置 RCPI → MCS 速率映射表。这是一个 14 条目的查找表，将接收信号强度（RCPI）映射到允许使用的最高 MCS 速率。是 SR 物理层调优的关键表。

**参数**：14 个 `UINT8` 值，对应 `WH_SR_RCPITBL_T.u1RcpiTblMcs[WH_SR_RCPITBL_MCS_NUM]`（`sr_cmd.h:556`），其中 `WH_SR_RCPITBL_MCS_NUM = 14`。

**RCPI Offset 修正**（`SetSrRcpiTblOfstAll`，行 2385）：提供带宽（20/40/80/160MHz）、STBC、天线数、LDPC、DCM、MAC 层、SIG 字段、BF 等维度的 RCPI 修正偏移量。

### 3.5 SetSrSrgBitmap（行 4342–4474）

**功能**：设置 SRG Bitmap——包含 BSS Color（32+32 bit）和 Partial BSSID（32+32 bit）两组 64-bit 位图。固件根据收到的帧的 BSS Color 或 Partial BSSID 是否在此位图中命中，来判断该帧是否来自同 SRG 成员。

**参数**：4 个 `UINT32` 值：
- `u4Color_31_0` / `u4Color_63_32`：BSS Color 位图（低 32 位/高 32 位）
- `u4pBssid_31_0` / `u4pBssid_63_32`：Partial BSSID 位图

**结构体**：`struct SR_SRG_BITMAP_T`（`sr_cmd.h:804`）× `RAM_BAND_NUM`（2 个 band）。

### 3.6 SetSrIBPDAll（行 2872–2996）

**功能**：配置 Inter-BSS PPDU 判定规则。固件如何判断收到的 PPDU 是来自本 BSS 还是 OBSS。5 个判定维度：

| 参数 | 字段 | 说明 |
|------|------|------|
| 0 | `u1InterBssByHdrBssid` | 通过报头 BSSID 判断 |
| 1 | `u1InterBssByMu` | 通过 MU 标志判断 |
| 2 | `u1InterBssByPbssColor` | 通过 Partial BSS Color 判断 |
| 3 | `u1InterBssByPaid` | 通过 Partial AID 判断 |
| 4 | `u1InterBssByBssColor` | 通过完整 BSS Color 判断 |

**结构体**：`WH_SR_IBPD_T`（`sr_cmd.h:594`）。

### 3.7 SrCmdSRUpdateCap（行 7952–8009）

**功能**：SR 能力更新命令的底层发送函数。是所有 SetSrCap 类函数的最终调用目标。

**MCU 命令协议**：
- **目标**：`HOST2N9`（N9 WiFi 协处理器核）
- **命令类型**：`EXT_CID`，扩展类型 `EXT_CMD_ID_SR_CTRL`
- **控制标志**：`INIT_CMD_SET`（初始化命令集）
- **响应**：`RSP_WAIT_MS_TIME = 0`（不等待响应），`RSP_HANDLER = NULL`
- **消息构建**：`AndesAllocCmdMsg → AndesInitCmdMsg(attr) → AndesAppendCmdMsg(data) → AndesSendCmdMsg`

**SR_V1 vs SR_V2**：通过 `IS_SR_V1(pAd)` / `IS_SR_V2(pAd)` 宏区分，自动选择不同的结构体大小（`sizeof(SR_CMD_SR_CAP_T_SR_V1)` vs `sizeof(SR_CMD_SR_CAP_T_SR_V2)`）。

### 3.8 SrCmdShow（行 8750–8817）

**功能**：通用 SR 查询命令包装器。构造 `SR_CMD_T` 通用命令头（`u1CmdSubId`、`u1ArgNum`、`u1DbdcIdx`、`u4Value`），调用 `SrCmd()` 发送查询命令。

**参数解析**：仅解析 1 个参数（`u4Value`），支持 Big Endian 字节序转换（`cpu2le32`）。

**典型调用链**：`ShowSrCap()` → `SrCmdShow(pAd, arg, SR_CMD_GET_SR_CAP_ALL_INFO, SR_CMD_GET_DEFAULT_ARG_NUM)` → `SrCmd()` → MCU。

---

## 四、SR 参数结构体

所有结构体定义于 `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/sr_cmd.h`。

### 4.1 命令头：`SR_CMD_T`（行 1171）

```c
struct SR_CMD_T {
    UINT_8  u1CmdSubId;    // 命令子 ID（对应 enum ENUM_SR_CMD_SUBID，如 0xC0=SET_SR_CAP）
    UINT_8  u1ArgNum;      // 参数个数
    UINT_8  u1DbdcIdx;     // Band 索引（BAND0/BAND1，双频并发用）
    UINT_8  u1Status;      // 状态
    UINT_8  u1DropTaIdx;   // DropTA 索引（最多 16 个）
    UINT_8  u1StaIdx;      // STA 索引（最多 32 个）
    UINT_8  u1Rsv[2];      // 保留
    UINT_32 u4Value;       // 通用值字段
};
```

### 4.2 事件头：`SR_EVENT_T`（行 1590）

```c
struct SR_EVENT_T {
    UINT_8  u1EventSubId;  // 事件子 ID（对应 enum ENUM_SR_EVENT_SUBID）
    UINT_8  u1ArgNum;
    UINT_8  u1DbdcIdx;
    UINT_8  u1Status;
    UINT_8  u1DropTaIdx;
    UINT_8  u1StaIdx;
    UINT_8  u1Rsv[2];
    UINT_32 u4Value;
};
```

### 4.3 SR 能力：`WH_SR_CAP_T_SR_V1` / `V2`（行 404 / 422）

**SR_V1（行 404）**——共 12 个 Boolean 字段：
- **RMAC 组**：`fgSrEn`, `fgSrgEn`, `fgNonSrgEn`, `fgSingleMdpuRtsctsEn`, `fgHdrDurEn`, `fgTxopDurEn`, `fgNonSrgInterPpduPresv`, `fgSrgInterPpduPresv`
- **AGG 组**：`fgSrRemTimeEn`, `fgProtInSrWinDis`, `fgTxCmdDlRateSelEn`
- **MIB 组**：`fgAmpduTxCntEn`

**SR_V2（行 422）**——共 20 个 Boolean 字段，新增：
- **DW_3**：`fgSMpduNoTrigEn`, `fgSrgBssidOrder`, `fgCtsAfterRts`, `fgSrpOldRxvEn`
- **DW_4**：`fgSrpNewRxvEn`, `fgSrpDataOnlyEn`
- **AGG**：`fgFixedRateSrREn`, `fgWtblSrREn`

### 4.4 SR 参数：`WH_SR_PARA_T`（行 453）

```c
struct WH_SR_PARA_T {
    /* DW_1 - RMAC */
    UINT_8  u1NonSrgPdThr;          // Non-SRG OBSS_PD 阈值
    UINT_8  u1SrgPdThr;             // SRG OBSS_PD 阈值
    UINT_8  u1PeriodOfst;           // 周期偏移
    UINT_8  u1RcpiSourceSel;        // RCPI 天线源选择
    /* DW_2 - TMAC */
    UINT_16 u2ObssPdMin;            // OBSS_PD 最小偏移
    UINT_16 u2ObssPdMinSrg;         // SRG OBSS_PD 最小偏移
    /* DW_3 */
    enum ENUM_WH_SR_RESP_TXPWR_MODE eRespTxPwrMode;   // 响应发射功率模式
    /* DW_4 */
    enum ENUM_WH_SR_TXPWR_RESTRIC_MODE eTxPwrRestricMode; // 功率限制模式
    /* DW_5 */
    UINT_8  u1ObssTxPwrRef;         // OBSS 发射功率参考值
    UINT_8  RSV[3];
};
```

### 4.5 SR 指标：`WH_SR_IND_T`（行 474）

```c
struct WH_SR_IND_T {
    UINT_16 u2NonSrgVldCnt;         // Non-SRG 有效计数
    UINT_16 u2SrgVldCnt;            // SRG 有效计数
    UINT_16 u2IntraBssPpduCnt;      // BSS 内部 PPDU 计数
    UINT_16 u2InterBssPpduCnt;      // BSS 间 PPDU 计数
    UINT_16 u2NonSrgPpduVldCnt;     // Non-SRG PPDU 有效计数
    UINT_16 u2SrgPpduVldCnt;        // SRG PPDU 有效计数
    UINT_32 u4SrAmpduMpduCnt;       // SR A-MPDU MPDU 总数
    UINT_32 u4SrAmpduMpduAckedCnt;  // SR A-MPDU 已确认数
};
```

### 4.6 SRG Bitmap：`SR_SRG_BITMAP_T`（行 804）

```c
struct SR_SRG_BITMAP_T {
    UINT_32 u4Color_31_0;    // BSS Color 位图 低32位
    UINT_32 u4Color_63_32;   // BSS Color 位图 高32位
    UINT_32 u4pBssid_31_0;   // Partial BSSID 位图 低32位
    UINT_32 u4pBssid_63_32;  // Partial BSSID 位图 高32位
};
```

### 4.7 队列控制：`WH_SR_QUEUE_CTRL_T_SR_V2`（行 541）

```c
struct WH_SR_QUEUE_CTRL_T_SR_V2 {
    /* DW_1 - RMAC */
    BOOLEAN fgSrRxRptEn;         // SR 接收报告使能
    BOOLEAN fgSrCw;              // SR Contention Window 控制
    BOOLEAN fgSrSuspend;         // SR 暂停
    BOOLEAN fgSrDisSwAifsDis;   // 禁止软件 AIFS 禁用
    /* DW_2 */
    UINT_32 u4SrBackOffMask;     // Backoff 掩码
    /* DW_3 */
    UINT_32 u4SrBackOffEnable;   // Backoff 使能位
};
```

### 4.8 场景检测：`SR_SD_T`（行 771）

```c
struct SR_SD_T {
    UINT_16 u2RxrptRxvCnt;
    UINT_16 u2RxrptMacCnt;
    UINT_32 u4DeltaTime;
    UINT_32 u4HWSrPeriodRatio;       // 硬件 SR 周期比率（千分比）
    UINT_32 u4SWSrPeriodRatio;       // 软件 SR 周期比率
    UINT_32 u4SrTxAirtime;           // SR TX 空口时间
    UINT_32 u4OBSSAirtime;           // OBSS 空口时间
    UINT_32 u4MyTxAirtime;           // 本机 TX 空口时间
    UINT_32 u4MyRxAirtime;           // 本机 RX 空口时间
    UINT_32 u4ChannelBusyTime;       // 信道忙时间
    UINT_32 u4TtlAirTime;            // 总空口时间
    UINT_32 u4TtlAirTimeRatio;       // 总空口时间比率
    UINT_32 u4OBSSAirTimeRatio;      // OBSS 空口时间比率
    UINT_8  u1Rule;                  // 决策规则
    /* OBSS Monitor 子结构 */
    UINT_8  u1ModeMcsIdx;
    UINT_8  u1SrTxState;
    UINT_8  u1LowTrafficCnt;
    UINT_16 u2ObssLongPkt[3];
    UINT_16 u2RxrptMcs[SR_RCPITBL_MCS_NUM]; // 14个
    UINT_32 u4TxByteSum;
    UINT_32 u4SrTxCnt;
    UINT_32 u4TxCnt;
};
```

### 4.9 命令 SubId 枚举（关键子集，行 912）

| 枚举值 | 编号 | 方向 |
|--------|------|------|
| `SR_CMD_SET_SR_CAP_ALL_CTRL` | 0xC0 | Set |
| `SR_CMD_GET_SR_CAP_ALL_INFO` | 0xC1 | Get/Event |
| `SR_CMD_SET_SR_PARA_ALL_CTRL` | 0xC2 | Set |
| `SR_CMD_GET_SR_PARA_ALL_INFO` | 0xC3 | Get/Event |
| `SR_CMD_SET_SR_COND_ALL_CTRL` | 0xC4 | Set |
| `SR_CMD_SET_SR_RCPI_TBL_ALL_CTRL` | 0xC6 | Set |
| `SR_CMD_SET_SR_IBPD_ALL_CTRL` | 0xCC | Set |
| `SR_CMD_SET_SR_NRT_ALL_CTRL` | 0xCE | Set |
| `SR_CMD_SET_SR_SRG_BITMAP` | 0x80 | Set |
| `SR_CMD_SET_SR_CAP_SREN_CTRL` | 0xD3 | Set（仅 SR enable） |
| `SR_CMD_SET_SR_SIGA_FLAG_CTRL` | 0xDC | Set |

---

## 五、与 MCU 固件的交互协议

### 5.1 命令发送流程（传统路径）

```
用户 iwpriv 命令
  → SetSrCapAll()                    [sr_cmd.c:1127] 参数解析、校验
    → SrCmdSRUpdateCap()             [sr_cmd.c:7952] 构造命令包
      → AndesAllocCmdMsg()           分配消息缓冲区
      → AndesInitCmdMsg(attr)        初始化命令属性
        SET_CMD_ATTR_MCU_DEST → HOST2N9  (N9 WiFi 协处理器核)
        SET_CMD_ATTR_TYPE     → EXT_CID
        SET_CMD_ATTR_EXT_TYPE → EXT_CMD_ID_SR_CTRL
        SET_CMD_ATTR_CTRL_FLAGS → INIT_CMD_SET
        RSP_WAIT_MS_TIME → 0          (fire-and-forget，不等待响应)
        RSP_HANDLER → NULL
      → AndesAppendCmdMsg()          附加数据（SR_CMD_SR_CAP_T 结构体）
      → AndesSendCmdMsg()            写入 MCU 共享内存队列
```

### 5.2 命令发送流程（Unified 路径，SR_V2 / WIFI_UNIFIED_COMMAND）

```
SetSrCapAll() [sr_cmd.c:1266]
  → UniCmdSRUpdateCap()             [sr_cmd.c:9414]
    → UniCmdCheckInitReady()        检查系统就绪
    → 构建 UNI_CMD_SR_T（u1BandIdx）+ UNI_CMD_SR_HW_CAP_T（tag=UNI_CMD_SR_HW_CAP）
    → AndesAllocUniCmdMsg()         分配变长统一命令缓冲区
    → 初始化 attr：
        MCU_DEST → HOST2N9
        TYPE     → UNI_CMD_ID_SR
        CTRL_FLAGS → INIT_LEN_VAR_UNI_CMD_SET_AND_RETRY
    → AndesInitCmdMsg(attr)
    → AndesAppendCmdMsg(UniCmdSR)    追加公共头
    → AndesAppendCmdMsg(prSrCmdSrCap) 追加 TLV payload
    → chip_cmd_tx(pAd, msg)          直接发送
```

### 5.3 查询命令流程

```
ShowSrCap() [sr_cmd.c:6442]
  → SrCmdShow(arg, SR_CMD_GET_SR_CAP_ALL_INFO, 1)
    → 构造 SR_CMD_T {u1CmdSubId, u1ArgNum, u1DbdcIdx, u4Value}
    → SrCmd() [sr_cmd.c:8821]
      → AndesAllocCmdMsg(sizeof(SR_CMD_T))
      → AndesInitCmdMsg(EXT_CMD_ID_SR_CTRL → HOST2N9)
      → AndesSendCmdMsg()
```

### 5.4 事件接收流程

固件通过事件（Event）异步上报查询结果：

```
EventSrHandler()                     [sr_cmd.c:11182]
  ├── u1EventSubId = *Data           // 提取事件子ID
  ├── switch(u1EventSubId):
  │   ├── SR_EVENT_GET_SR_CAP_ALL_INFO → PrintSrEventSrCap()
  │   ├── SR_EVENT_GET_SR_PARA_ALL_INFO → PrintSrEventSrPara()
  │   ├── SR_EVENT_GET_SR_CNT_ALL → PrintSrEventSrCnt()
  │   ├── SR_EVENT_SEND_MESH_UPLINK_TRAFFIC → ExtEventMeshUplinkTraffic() [行12591]
  │   └── ... (共约 50 个事件类型)
```

**事件状态枚举**（`sr_cmd.h:1601`）：
```c
enum ENUM_SR_EVENT_STATUS_T {
    SR_STATUS_SUCCESS = 0x0,
    SR_STATUS_SANITY_FAIL,          // 参数合法性检查失败
    SR_STATUS_CALL_MIDDLE_FAIL,     // 中间层调用失败
    SR_STATUS_SW_HW_VAL_NOT_SYNC,   // 软件/硬件值不同步
    SR_STATUS_UNKNOWN,
};
```

### 5.5 MCU 目标与命令 ID

| 属性 | 值 | 说明 |
|------|-----|------|
| MCU 目标核 | `HOST2N9` | N9 协处理器（WiFi MAC 核） |
| 扩展命令类型 | `EXT_CMD_ID_SR_CTRL` | 传统路径专用 |
| 统一命令 ID | `UNI_CMD_ID_SR` | Unified 路径专用 |
| 命令标志 | `INIT_CMD_SET` / `INIT_LEN_VAR_UNI_CMD_SET_AND_RETRY` | 带重试的初始化命令 |
| 响应方式 | Fire-and-forget（无等待） | 异步事件回报 |

### 5.6 SR 场景检测定时器

```c
#define SR_SCENE_DETECTION_TIMER_PERIOD_MS  500  // 每 500ms 运行一次
#define SR_SCENE_DETECTION_OBSS_RSP_TIME_US 100  // OBSS 响应时间窗口
#define SR_SCENE_DETECTION_OBSS_AIRTIME_THR 500  // OBSS 空口占比阈值 50.0%
#define SR_SCENE_DETECTION_CONGESTION_THR   800  // 拥塞阈值 80.0%
```

---

## 六、相关文档

| 文档 | 关联内容 |
|------|---------|
| `0508-HwCtrl硬件控制深度` | sr_cmd.c 在 HwCtrl 子系统中的位置、调用入口和初始化流程 |
| `0501-MT7992芯片驱动深度` | Andes MCU 命令发送接口（`AndesAllocCmdMsg`、`AndesSendCmdMsg`、`chip_cmd_tx`） |
| `0511-AP模块深度` | SR 在 AP 模式下的使能条件（`SrMbssInit`、`SrProfileSREnable`） |
| `0512-STA模块深度` | SR Mesh 拓扑感知（`SrMeshTopologyUpdate`、`SetSrMeshTopo`） |
| `sr_cmd.h`（行 1–1907） | 完整结构体定义、枚举、函数原型 |

---

## 附录：函数完整列表（按行号排序）

### 工具函数

| 行号 | 函数 |
|------|------|
| 160 | `UINT_8 SRRcpiConv(IN INT_8 i1Dbm)` |
| 161 | `INT_8 SRDbmConv(IN UINT_8 u1Rcpi)` |
| 12675 | `UINT_8 SRRcpiConv(IN INT_8 i1Dbm)`（重复定义） |
| 12697 | `INT_8 SRDbmConv(IN UINT_8 u1Rcpi)`（重复定义） |

### 校验函数

| 行号 | 函数 |
|------|------|
| 11307 | `NDIS_STATUS IsFlag(IN INT32 u4ArgVal, IN UINT_8 u1ArgNum)` — 校验 0/1 布尔值 |
| 11318 | `NDIS_STATUS IsInRange(IN INT32 u4ArgVal, IN UINT_8 u1ArgNum, IN INT32 u4Valfrom, IN INT32 u4Valto)` — 范围校验 |

### 打印函数（PrintSr* 系列）

共约 80 个 `PrintSr*` 函数，分布在 11329–12432 行，覆盖 SR_CMD / SR_EVENT / 内嵌结构体三种格式的打印输出。使用 `MTWF_DBG(pAd, DBG_CAT_FW, CATCFG_SR, DBG_LVL_ERROR, ...)` 宏输出到内核日志。

---

## 修改记录

> （本文档创建以来暂无修改）
