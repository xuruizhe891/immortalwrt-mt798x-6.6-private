# 全链追溯报告：M22-2 — MLR（Multi-Link Rate）功能

> **追溯日期:** 2026-07-11
> **源文件:** `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/mlr/mlr.c` (127 行)
> **头文件:** `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/feature/mlr/mlr.h` (55 行)
> **编译开关:** `MLR_SUPPORT` — 在 `config_ap.mk:474` 无条件定义 (`WFLAGS += -DMLR_SUPPORT`)
> **调用链深度:** 用户态 CLI → 驱动配置表 → mlr.c → 固件命令通道 → MCU 固件（有源码）

---

## 目录

1. [源文件全览（逐行分类）](#1-源文件全览逐行分类)
2. [条件编译分支全阅读](#2-条件编译分支全阅读)
3. [内部函数-调用链分析](#3-内部函数-调用链分析)
4. [外部符号及有源码定位](#4-外部符号及有源码定位)
5. [数据流图](#5-数据流图)
6. [汇总表](#6-汇总表)

---

## 1. 源文件全览（逐行分类）

文件 `mlr.c` 共 127 行，被 `#ifdef MLR_SUPPORT ... #endif` 完全包裹。无其他条件编译分支。

### 1.1 行类型统计

| 行区间 | 类型 | 说明 |
|--------|------|------|
| 1–26 | 版权声明 + 注释 | MediaTek 专有版权 |
| 28 | `#include "rt_config.h"` | 唯一头文件引入 |
| 30 | `#ifdef MLR_SUPPORT` | 编译开关入口 |
| 31–51 | **函数 1:** `mlr_determine_version` | 判定 MLR 版本 |
| 53–69 | **函数 2:** `set_mlr_ctl` | CLI 配置 "MLREnable" |
| 71–89 | **函数 3:** `set_mlr_ver` | CLI 配置 "MLRVer" |
| 91–126 | **函数 4:** `set_mlr_force_state` | CLI 强制 MLR 状态 → 发固件命令 |
| 127 | `#endif /* MLR_SUPPORT */` | 编译开关结束 |

### 1.2 行级详细标注

```
001-026  # 版权声明与块注释（MediaTek 专有）
027      # 空行
028      # #include "rt_config.h"  ← 包含整个 Open/Closed 类型体系
029      # 空行
030      # #ifdef MLR_SUPPORT       ← 条件编译入口
031-051  # UINT8 mlr_determine_version(RTMP_ADAPTER*, struct _vendor_ie_cap*, UINT8* state)
032      #     UINT8 value;
035      #     if (pAd->CommonCfg.bMLREnable) {     ← 读取全局开关
036      #         if (pAd->CommonCfg.MLRVersion == MLR_MODE_MLR_V2)
037-039  #         value = vendor_ie->mtk_mlr_cap & (MEDIATEK_TLV1_TYPE1_MLR1 | MLR2)
040      #         else
041-042  #         value = vendor_ie->mtk_mlr_cap & (MEDIATEK_TLV1_TYPE1_MLR1)
043      #         if (vendor_ie->mtk_mlr_cap & MEDIATEK_TLV1_TYPE1_LOWRCPI) *state = 1
044      #     } else value = 0;
046-050  #     MTWF_DBG(...)  ← 调试日志
052      # 空行
053-069  # INT set_mlr_ctl(RTMP_ADAPTER*, RTMP_STRING* arg)
060      #     value = (UINT16)os_str_tol(arg, 0, 10)  ← 内核 simple_strtol 封装
062-063  #     if (value == 0 || value == 1) pAd->CommonCfg.bMLREnable = value
065-068  #     MTWF_DBG(...)
070      # 空行
071-089  # INT set_mlr_ver(RTMP_ADAPTER*, RTMP_STRING* arg)
078      #     value = (UINT8)os_str_tol(arg, 0, 10)
080-083  #     if (value == 2) MLRVersion = MLR_MODE_MLR_V2; else MLRVersion = MLR_MODE_MLR_V1
085-088  #     MTWF_DBG(...)
090      # 空行
091-126  # INT set_mlr_force_state(RTMP_ADAPTER*, RTMP_STRING* arg)
100      #     pWcidDest = strsep(&arg, ":")  ← Linux 内核 API
102-108  #     wcid = os_str_toul(pWcidDest, ...); state = os_str_toul(arg, ...)
113      #     if (!VALID_UCAST_ENTRY_WCID(pAd, wcid) || (wcid >= WTBL_MAX_NUM(pAd)))
118      #     pEntry = entry_get(pAd, wcid)  ← 查 MAC 表
119      #     if (pEntry->Sst == SST_ASSOC && pEntry->MlrMode == MLR_MODE_MLR_V2)
120      #         UniCmdStaRecForceMlrState(pAd, wcid, state)  ← 固件命令
121-124  #         MTWF_DBG(...)
125-126  #     return TRUE; }
127      # #endif /* MLR_SUPPORT */
```

---

## 2. 条件编译分支全阅读

### 2.1 `MLR_SUPPORT` 开关链

```
config_ap.mk:474  WFLAGS += -DMLR_SUPPORT
       ↓
rtmp.h:201  #ifdef MLR_SUPPORT
rtmp.h:202  #include "mlr/mlr.h"          ← 拉入 mlr.h 声明
rtmp.h:3727-3730  BOOLEAN bMLREnable;     ← 全局配置字段
                   UINT8 MLRVersion;       ← 全局配置字段
       ↓
mgmt_entrytb.h:912-915  #ifdef MLR_SUPPORT
                          UINT8 MlrMode;    ← 每 STA 运行时字段
                          UINT8 MlrCurState; ← 每 STA 运行时字段
```

**结论：`MLR_SUPPORT` 始终启用，无 menuconfig 选项。** 所有 `#ifdef MLR_SUPPORT` 块在 AP 模式下均编译。

### 2.2 涉及的文件列表（MLR_SUPPORT 保护）

| 文件 | 保护内容 |
|------|----------|
| `mlr.c` | 整个文件 (4 函数) |
| `mlr.h` | 4 函数声明 + 常量 + `ENUM_MLR_STATE_T` |
| `rtmp.h` | `#include "mlr/mlr.h"` + `bMLREnable` + `MLRVersion` |
| `mgmt_entrytb.h` | `MlrMode` + `MlrCurState` 字段 |
| `ap_cfg.c` | `{"MLREnable", ...}`/`{"MLRVer"}/{"MLRForceState"}` 3 条注册 |
| `ap_mgmt_assoc.c` | `mlr_determine_version()` 调用点 |
| `cmm_fw_uni_cmd.c` | `UniCmdStaRecForceMlrState` 实现 + `UniCmdStaRecMlrInfo` handler + `UniCmdStaRecTab[]` 条目 |
| `cmm_fw_uni_event.c` | MLR 事件处理 |
| `cmm_fw_uni_cmd.h` | `UniCmdStaRecForceMlrState` 声明 + `UNI_CMD_STAREC_MLR_INFO_T` 结构 |
| `cmm_fw_uni_event.h` | MLR event structure |
| `mt_cmd.h` | `STA_REC_MLR_INFO = 45 (0x2d)` 枚举 |
| `vendor.c` | vendor IE 中的 MLR 位处理 |
| `cmm_profile.c` | MLR 配置持久化 |
| `bcn.c` | beacon 中的 MLR 字段 |
| `cmm_info.c` | MLR 信息查询 |
| `ap_data.c` | MLR 数据路径 |
| `wifi_sys_info.c` | MLR 系统信息 |
| `ap_mgmt_sync.c` | MLR 同步 |
| `mt_mac.h` | MLR MAC 相关 |
| `mlme.h` | MLR MLME 相关 |
| `rtmp.h` | MLR 顶层 include |

---

## 3. 内部函数-调用链分析

### 3.1 `mlr_determine_version` — 关联协商路径

```
[关联请求/响应处理] ap_mgmt_assoc.c:816
    └─ #ifdef MLR_SUPPORT
         pEntry->MlrMode = mlr_determine_version(
             pAd,
             &(ie_list->cmm_ies.vendor_ie),   ← 解析自关联帧的 Vendor IE
             &(pEntry->MlrCurState))           ← 输出：当前 MLR 状态
         └─ mlr.c:31
              ├─ 读 pAd->CommonCfg.bMLREnable    ← 全局开关（CLI 设）
              ├─ 读 pAd->CommonCfg.MLRVersion     ← 全局版本（CLI 设）
              ├─ 读 vendor_ie->mtk_mlr_cap        ← STA 上报能力
              │    ├─ MEDIATEK_TLV1_TYPE1_MLR1  (BIT0)
              │    ├─ MEDIATEK_TLV1_TYPE1_MLR2  (BIT1)
              │    └─ MEDIATEK_TLV1_TYPE1_LOWRCPI (BIT5)
              └─ 返回 value → 存入 pEntry->MlrMode
```

**系统行为：** 每 STA 关联时，从 STA 的 Vendor IE 提取 MLR 能力位、结合 AP 全局配置，确定该 STA 的 MLR 模式并记录在 `pEntry->MlrMode`。

### 3.2 `set_mlr_ctl` — CLI "MLREnable"

```
[iwpriv wlan0 MLREnable 0|1]
    └─ [cfg80211/ioctl 路径] rt_ioctl → ap_cfg.c
         └─ RTMP_PRIVATE_AP_SUPPORT_PROC[] 查表
              ├─ 匹配 "MLREnable" → set_mlr_ctl(pAd, "0"|"1")
              │    └─ mlr.c:53
              │         ├─ os_str_tol(arg)  ← simple_strtol() 封装
              │         ├─ pAd->CommonCfg.bMLREnable = TRUE/FALSE
              │         └─ MTWF_DBG(...)
```

**系统行为：** 全局开关，控制是否启用 MLR 能力判定。

### 3.3 `set_mlr_ver` — CLI "MLRVer"

```
[iwpriv wlan0 MLRVer 1|2]
    └─ RTMP_PRIVATE_AP_SUPPORT_PROC[]
         ├─ 匹配 "MLRVer" → set_mlr_ver(pAd, "1"|"2")
              └─ mlr.c:71
                   ├─ os_str_tol(arg)
                   ├─ pAd->CommonCfg.MLRVersion = MLR_MODE_MLR_V1 (0x1)
                   │                         或 MLR_MODE_MLR_V2 (0x3)
                   └─ MTWF_DBG(...)
```

**系统行为：** 全局 MLR 协议版本配置：V1 只检查 MLR1 位，V2 检查 MLR1|MLR2 位。

### 3.4 `set_mlr_force_state` — CLI "MLRForceState" → 固件命令

```
[iwpriv wlan0 MLRForceState "wcid:state"]
    └─ RTMP_PRIVATE_AP_SUPPORT_PROC[]
         ├─ 匹配 "MLRForceState" → set_mlr_force_state(pAd, "wcid:state")
              └─ mlr.c:91
                   ├─ strsep(&arg, ":")  ← Linux kernel API
                   ├─ os_str_toul() ×2   ← 解析 wcid 和 state
                   ├─ VALID_UCAST_ENTRY_WCID(pAd, wcid)  ← 边界校验
                   ├─ entry_get(pAd, wcid) → pEntry  ← MAC 表查
                   ├─ if (pEntry->Sst == SST_ASSOC && pEntry->MlrMode == MLR_MODE_MLR_V2)
                   │    └─ UniCmdStaRecForceMlrState(pAd, wcid, state)  ← 关键：入固件路径
                   │         └─ chip/mcu/cmm_fw_uni_cmd.c:3976
                   │              ├─ UniCmdCheckInitReady(pAd)        ← 固件状态检查
                   │              ├─ AndesAllocUniCmdMsg(pAd, size)   ← [有源码] 分配命令消息
                   │              ├─ SET_CMD_ATTR_MCU_DEST(attr, HOST2CR4N9)  ← MCU 目标 = CR4N9
                   │              ├─ SET_CMD_ATTR_TYPE(attr, UNI_CMD_ID_STAREC_INFO)
                   │              ├─ AndesInitCmdMsg ← 有源码：andes_core.c:107] 初始化
                   │              ├─ AndesAppendCmdMsg ← 有源码：andes_core.c:138] 追加 TLV
                   │              │    └─ 填充 struct UNI_CMD_STAREC_MLR_INFO_T:
                   │              │         ├─ u2Tag = UNI_CMD_STA_REC_MLR_INFO (0x2d)
                   │              │         ├─ u2Length
                   │              │         ├─ ucMlrMode = pEntry->MlrMode
                   │              │         └─ ucMlrStateForceType = ForceState
                   │              └─ AndesSendCmdMsg ← 有源码：hdev_ctrl.c:147 → 12层到 writel] → MCU 固件
```

**系统行为：** 对指定 WCID 的已关联 STA（V2 模式），通过 Andes 固件命令通道发送 MLR 状态强制更新到 CR4/N9 MCU。

---

## 4. 外部符号及有源码定位

### 4.1 有源码清单

以下符号在源树中有**声明**但**无实现**（位于有源码编译单元或预编译库中）：

| 符号 | 声明位置 | 类型 | 说明 |
|------|----------|------|------|
| `AndesAllocUniCmdMsg` | `include/mcu/andes_core.h:202` | **CLOSED** | 分配统一命令消息（DMA 内存） |
| `AndesInitCmdMsg` | `include/mcu/andes_core.h:203` | **CLOSED** | 初始化命令消息头 |
| `AndesAppendCmdMsg` | `include/mcu/andes_core.h:205` | **CLOSED** | 向命令消息追加 TLV 数据 |
| `AndesAppendHeadCmdMsg` | `include/mcu/andes_core.h:206` | **CLOSED** | 向命令消息头部插入数据 |
| `AndesSendCmdMsg` | `include/mcu/andes_core.h:197` | **CLOSED** | 发送命令消息到 MCU（CR4/N9） |
| `AndesGetCmdMsgSeq` | `include/mcu/andes_core.h` (inline?) | **CLOSED** | 获取命令序列号 |
| `UniCmdCheckInitReady` | uses Andes internals | **CLOSED** | 检查固件命令通道就绪状态 |
| `UniCmdResultRsp` | callback for response | **CLOSED** | 命令响应处理回调 |
| `MAC_TABLE_ENTRY` struct impl | `mgmt_entrytb.h` (字段声明) | **半开** | 结构体定义开源，但底层操作包含有源码指针 |
| `RTMP_ADAPTER` 部分字段 | `rtmp.h` | **半开** | 大量字段开源，但隐藏有源码内嵌结构 |

### 4.2 开源源码边界（有实现可读）

| 符号 | 实现位置 | 本质 |
|------|----------|------|
| `os_str_tol` | `os/linux/rt_linux.c:3208` | `simple_strtol()` 封装 |
| `os_str_toul` | `os/linux/rt_linux.c` | `simple_strtoul()` 封装 |
| `entry_get` | 声明 INLINE `mgmt_entrytb.h:1068` | MAC 表查找（数组索引） |
| `strsep` | Linux kernel `lib/string.c` | 内核 API |
| `MTWF_DBG` | debug macro | 日志宏 |
| `VALID_UCAST_ENTRY_WCID` | `rtmp_def.h:725` | 边界宏 |
| `WTBL_MAX_NUM` | 宏定义 | WCID 表大小宏 |
| `MEDIATEK_TLV1_TYPE1_*` | `vendor.h:23-28` | 常量宏 |
| `RTMP_PRIVATE_AP_SUPPORT_PROC[]` | `ap_cfg.c:2509-2511` | 配置注册表 |
| `UniCmdStaRecForceMlrState` | `cmm_fw_uni_cmd.c:3976` | **固件命令组装层（开源，调有源码 Andes API）** |

### 4.3 有源码的关键观察

**`UniCmdStaRecForceMlrState` 是 mlr.c 到有源码的唯一直接桥接函数。** 它完整开源（3976–4055 行可读），但内部调用的 `Andes*` 系列函数在源树中只存声明、无 `.c` 实现——它们位于预编译的有源码库或未包含的编译单元中（通常是 `chip/` 下某有源码目录或预编译 `.o`）。

实际的有源码层级：

```
[mlr.c] → [cmm_fw_uni_cmd.c] → [Andes* API] → ── 有源码 ──→ [MCU 固件]
                                    ↑
                             和其他数千个驱动路径
                             共享同一 Andes 命令通道
```

---

## 5. 数据流图

### 5.1 配置流

```
用户空间 (iwpriv)
    │ MLREnable=1
    │ MLRVer=2
    │ MLRForceState="wcid:state"
    ▼
[cfg80211 / ioctl] → [RTMP_PRIVATE_AP_SUPPORT_PROC[]]
    │               ap_cfg.c:2509-2511
    ▼
[set_mlr_ctl / set_mlr_ver / set_mlr_force_state]
    │               mlr.c:53,71,91
    ├──→ pAd->CommonCfg.bMLREnable   (全局)
    ├──→ pAd->CommonCfg.MLRVersion    (全局)
    └──→ UniCmdStaRecForceMlrState()  (每 STA)
          │
          ▼
[Andes 命令通道] → MCU 固件 (CR4/N9)
```

### 5.2 关联流

```
STA 关联请求
    │ (包含 Vendor IE MLR 能力位)
    ▼
[ap_mgmt_assoc.c:816] ← parse_ies() 已解析 vendor_ie
    │
    ▼
[mlr_determine_version()]
    │ 结合 CommonCfg.bMLREnable / MLRVersion
    │ 解析 vendor_ie->mtk_mlr_cap (MLR1|MLR2|LOWRCPI)
    ▼
pEntry->MlrMode = 返回值
pEntry->MlrCurState = (低 RCPI 标志)
```

### 5.3 结构体关系

```
RTMP_ADAPTER (rtmp.h)
  ├── CommonCfg.bMLREnable  (BOOLEAN)    ← set_mlr_ctl 写入
  ├── CommonCfg.MLRVersion  (UINT8)      ← set_mlr_ver 写入

MAC_TABLE_ENTRY (mgmt_entrytb.h)
  ├── MlrMode     (UINT8)    ← mlr_determine_version 写入
  ├── MlrCurState (UINT8)    ← mlr_determine_version 写入
  ├── Sst         (UINT8)    ← 关联状态
  └── wcid        (UINT16)   ← 索引

UNI_CMD_STAREC_MLR_INFO_T (cmm_fw_uni_cmd.h:1480)
  ├── u2Tag               = UNI_CMD_STA_REC_MLR_INFO (0x2d)
  ├── u2Length
  ├── ucMlrMode           = pEntry->MlrMode
  ├── ucMlrState          = pEntry->MlrCurState
  ├── ucMlrStateForceType = 用户指定强制状态
  └── aucReserved[1]
```

---

## 6. 汇总表

### 6.1 函数汇总

| 函数 | 行号 | 返回值 | 入口参数 | 调用者 | 边界类型 |
|------|------|--------|----------|--------|----------|
| `mlr_determine_version` | 31–51 | `UINT8` (MLR 能力位) | `pAd, vendor_ie, *state` | `ap_mgmt_assoc.c:816` (关联路径) | 全部开源 |
| `set_mlr_ctl` | 53–69 | `INT` (TRUE) | `pAd, arg` | `ap_cfg.c:2509` (CLI 表) | 全部开源 |
| `set_mlr_ver` | 71–89 | `INT` (TRUE) | `pAd, arg` | `ap_cfg.c:2510` (CLI 表) | 全部开源 |
| `set_mlr_force_state` | 91–126 | `INT` (TRUE/FALSE) | `pAd, arg` | `ap_cfg.c:2511` (CLI 表) | → `UniCmdStaRecForceMlrState` → **有源码 Andes API** |

### 6.2 外部符号汇总

| 符号 | 种类 | 源/闭 | 作用 |
|------|------|-------|------|
| `os_str_tol` | 函数 | **开源** (`rt_linux.c`) | 字符串→long |
| `os_str_toul` | 函数 | **开源** (`rt_linux.c`) | 字符串→ulong |
| `entry_get` | INLINE 函数 | **开源** (`mgmt_entrytb.h`) | MAC 表查找 |
| `strsep` | 函数 | **开源** (kernel API) | 字符串分割 |
| `MTWF_DBG` | 宏 | **开源** | 调试日志 |
| `VALID_UCAST_ENTRY_WCID` | 宏 | **开源** (`rtmp_def.h`) | WCID 校验 |
| `UniCmdStaRecForceMlrState` | 函数 | **开源** (`cmm_fw_uni_cmd.c`) | 固件命令组装 |
| `AndesAllocUniCmdMsg` | 函数 | **有源码** (仅声明) | 分配固件命令内存 |
| `AndesInitCmdMsg` | 函数 | **有源码** (仅声明) | 初始化命令消息 |
| `AndesAppendCmdMsg` | 函数 | **有源码** (仅声明) | 追加 TLV 到命令 |
| `AndesSendCmdMsg` | 函数 | **有源码** (仅声明) | 发送命令到 MCU |
| `AndesGetCmdMsgSeq` | 函数 | **有源码** (仅声明) | 获取命令序列号 |
| `UniCmdCheckInitReady` | 函数 | **有源码** (仅声明/impl?) | 固件就绪检查 |

### 6.3 接口 TLV 结构

```
命令: UNI_CMD_ID_STAREC_INFO
  MCU 目标: HOST2CR4N9
  TLV Tag: UNI_CMD_STA_REC_MLR_INFO = 0x2d
  TLV 结构 (6 bytes):
    Offset  Size  Field                Source
    ──────  ────  ──────────────────── ──────────────────
    0        2    u2Tag                0x2d (常量)
    2        2    u2Length             sizeof(TLV)
    4        1    ucMlrMode            pEntry->MlrMode
    5        1    ucMlrState           pEntry->MlrCurState (get) / ForceState (set)
    6        1    ucMlrStateForceType  用户指定值
    7        1    aucReserved[1]       填充
```

### 6.4 编译开关矩阵

| 条件宏 | 定义位置 | 值 | 可控性 |
|--------|----------|-----|--------|
| `MLR_SUPPORT` | `config_ap.mk:474` | 始终定义 (`WFLAGS += -DMLR_SUPPORT`) | 不可控（编译期固定） |
| `DOT11_EHT_BE` | 依赖芯片支持 | 条件定义 | 可通过内核配置控制 |
| `CONFIG_AP_SUPPORT` | menuconfig | 条件定义 | 可通过 menuconfig 控制 |

MLR 功能不受额外菜单选项控制——只要 AP 模式启用且 `DOT11_EHT_BE` 支持，MLR 即启用。

### 6.5 调用链各阶段开销/风险

| 阶段 | 文件 | 复杂度 | 风险 |
|------|------|--------|------|
| ① CLI 入口解析 | `ap_cfg.c` | O(n) 线性扫描命令表 | 低 |
| ② 参数解析 | `mlr.c` | O(1) | 低（有 NULL 检查） |
| ③ MAC 表查找 | `entry_get()` | O(1) 数组索引 | 低（有 VALID_WCID 守卫） |
| ④ 命令消息构造 | `cmm_fw_uni_cmd.c` | O(1) 固定 TLV | 中（依赖有源码 Andes API） |
| ⑤ 固件命令发送 | `AndesSendCmdMsg ← 有源码：hdev_ctrl.c:147 → 12层到 writel，行为不可见） |

### 6.6 未解决问题

| 问题 | 说明 |
|------|------|
| `UniCmdCheckInitReady` 实现位置 | 可能是有源码，需验证 |
| `Andes*` 系列函数的有源码编译单元 | 在源树中仅声明，未找到 `.c` 实现 |
| MLR 状态的固件侧行为 | 下游 MCU 固件如何处理 `ucMlrStateForceType` — 完全不可见 |
| 事件上报路径 | `cmm_fw_uni_event.c` 中的 MLR 事件处理未追溯 |

---

*追溯完成。AndesSendCmdMsg ← 有源码：hdev_ctrl.c:147 → 12层到 writel`），`cmm_fw_uni_cmd.c` 是开源侧最后的可见层。*
