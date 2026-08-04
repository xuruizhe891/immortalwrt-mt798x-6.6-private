# STA FT 802.11r 全链追溯报告

## 追溯范围

| 文件 | 路径 | 行数 | 条件编译门 |
|------|------|------|-----------|
| ft_action.c | `package/mtk/drivers/mt_wifi7/src/mt_wifi/sta/ft_action.c` | 486 | `#ifdef DOT11R_FT_SUPPORT` |
| ft_auth.c | `package/mtk/drivers/mt_wifi7/src/mt_wifi/sta/ft_auth.c` | 427 | `#ifdef DOT11R_FT_SUPPORT` |

---

## 文件摘要（每 100 行/300 行中间报告）

### ft_action.c（486行）

| 段 | 行范围 | 内容概要 |
|----|--------|---------|
| 1-100 | L1-L100 | 版权；`MlmeFtReqSanity()` + `PeerFtRspSanity()` 定义（F22\~F63、F65\~F136）；FT状态机注释 |
| **101-200** | L101-L200 | `PeerFtRspSanity()` 解析 IE_RSN/IE_FT_MDIE/IE_FT_FTIE；`FT_OTD_StateMachineInit()`（F158\~F183）；`FT_OTD_ReqAction()` 开始（F193\~L200） |
| 201-300 | L201-L300 | `FT_OTD_ReqAction()` 完成（发送FT Req帧/启动定时器）；`FT_OTD_PeerRspAtSeq2Action()` 开始（F257\~L300） |
| **301-400** | L301-L400 | `PeerRspAtSeq2Action` 完成PMKR1/PTK推导→BssTableSearch→关联入队；`FT_OTD_PeerAckAtSeq4Action`（F403-409） |
| 401-486 | L401-L486 | `FT_OTD_TimeoutAction`（F419-436）、`FT_OTD_InvalidStateWhenFt`（F446-459）、`FT_OTD_ActParmFill`（F461-485）；`#endif` 关闭 |

**中间报告 L300**: `FT_OTD_PeerRspAtSeq2Action` ——流程最长、调用最深的分支。完成 FT 响应收包→PMKR1/PTK 推导→查 BSS 表→发起 ReAssoc。此处跨入有源码点最多。

### ft_auth.c（427行）

| 段 | 行范围 | 内容概要 |
|----|--------|---------|
| 1-100 | L1-L100 | `PeerFtAuthRspSanity()` 定义（F29\~L122）：解析 MDIE/FTIE/RSN IE，PMKR0Name 校验 |
| **101-200** | L101-L200 | `FT_OTA_AuthStateMachineInit`（F143-158）；`FT_OTA_AuthTimeout`（F169-191） |
| 201-300 | L201-L300 | `FT_OTA_MlmeAuthReqAction`（F202-234）；`FT_OTA_PeerAuthRspAction` 开始（F244-300） |
| **301-400** | L301-L400 | `PeerAuthRspAction` 完成（PMKR1/PTK推导→AuthConfirm发送→状态跳转 `FT_OTA_AUTH_WAIT_ACK`）；`FT_OTA_PeerAuthAckAction`（F356-387） |
| 401-427 | L401-L427 | `FT_OTA_InvalidStateWhenAuth`（F397-404）；`FT_OTA_AuthParmFill`（F406-425）；`#endif` |

**中间报告 L300**: `FT_OTA_PeerAuthRspAction` ——OTA认证响应的核心处理。PMKR1/PTK推导与 `PeerFtAuthRspSanity` 校验在此串联。

---

## 完整调用链展开

### 1. ft_action.c 调用链

```
FT_OTD_StateMachineInit()                    [sta/ft_action.c:158]
  └── StateMachineInit()                     [common/mlme.c:6224]          ← 开源
  └── StateMachineSetAction()                [common/mlme.c:6262]          ← 开源
  └── RTMPInitTimer()                        [macro → hw_ctrl/]           ← 闭源(硬件层)

FT_OTD_ReqAction()                           [sta/ft_action.c:193]
  ├── MlmeFtReqSanity()                      [sta/ft_action.c:34]         ← 本文件(开源)
  │     ├── COPY_MAC_ADDR()                  [macro → memcpy]             ← 标准库
  │     ├── RTMPMoveMemory()                 [decl rtmp.h:8621]           ← 闭源
  │     └── RTMPMoveMemory() (×6)            [decl rtmp.h:8621]           ← 闭源
  ├── MlmeAllocateMemory()                   [macro → os_alloc_mem()]     ← 闭源
  ├── ActHeaderInit()                        [common/action.c:1669]       ← 开源
  ├── MakeOutgoingFrame()                    [common/mlme.c:5000]         ← 开源
  ├── FT_InsertMdIE()                        [feature/ft/ft_tlv.c:59]     ← 开源
  │     └── MakeOutgoingFrame()              [common/mlme.c:5000]         ← 开源
  ├── FT_ConstructAuthReqInRsn()             [feature/ft/ft.c:2848]       ← 开源
  ├── MiniportMMRequest()                    [common/cmm_data.c:947]      ← 开源(硬件接口层)
  ├── MlmeFreeMemory()                       [macro → os_free_mem()]      ← 闭源
  ├── RTMPSetTimer()                         [common/rtmp_init.c:1765]    ← 开源
  └── MlmeEnqueue()                          [decl rtmp.h:9220]           ← 闭源

FT_OTD_PeerRspAtSeq2Action()                 [sta/ft_action.c:257]
  ├── PeerFtRspSanity()                      [sta/ft_action.c:65]         ← 本文件(开源)
  │     ├── COPY_MAC_ADDR()                  [macro]                      ← 标准库
  │     ├── parse_md_ie()                    [common/cmm_info_element.c:1705] ← 开源
  │     ├── NdisMoveMemory()                 [macro → memmove]            ← 标准库
  │     ├── parse_ft_ie()                    [common/cmm_info_element.c:1700] ← 开源
  │     └── NdisMoveMemory() / NdisMoveMemory()
  ├── MAC_ADDR_EQUAL()                       [macro → RTMPEqualMemory]    ← 闭源
  ├── RTMPCancelTimer()                      [decl rtmp.h:8628]           ← 闭源
  ├── entry_get()                            [mgmt_entrytb.h:1068]        ← 开源(INLINE)
  ├── NdisMoveMemory() (×2)                  [macro]                      ← 标准库
  ├── hex_dump() (×2)                        [debug.h 声明]               ← 闭源
  ├── FT_DerivePMKR1()                       [feature/ft/ft.c:3075]       ← 开源
  │     ├── NdisZeroMemory()                 [macro → memset]             ← 标准库
  │     ├── NdisMoveMemory() (×2)            [macro]                      ← 标准库
  │     ├── KDF_256()                        [common/security/cmm_wpa.c:1079] ← 开源
  │     │     ├── get_mic_len_by_alg()       [cmm_wpa.c:967]              ← 开源
  │     │     ├── os_alloc_mem()             [→ kmalloc ]                 ← 闭源
  │     │     ├── RT_HMAC_SHA256()           [crypt_hmac.c:160]           ← 开源
  │     │     │     ├── os_alloc_mem() (×4)  [→ kmalloc ]                 ← 闭源
  │     │     │     ├── RT_SHA256_Init()     [crypt_sha2.c]               ← 开源
  │     │     │     ├── RT_SHA256_Append()   [crypt_sha2.c]               ← 开源
  │     │     │     └── RT_SHA256_End()      [crypt_sha2.c]               ← 开源
  │     │     └── os_free_mem()              [→ kfree ]                   ← 闭源
  │     └── FT_DerivePMKR1Name()            [feature/ft/ft.c:3020]       ← 开源
  │           ├── NdisZeroMemory()/NdisMoveMemory()
  │           └── RT_SHA256()                [crypt_sha2.c:601]           ← 开源
  ├── FT_DerivePTK()                         [feature/ft/ft.c:3146]       ← 开源
  │     └── (同 FT_DerivePMKR1 结构: KDF_256 → RT_HMAC_SHA256 → SHA256 原语)
  ├── wlan_operate_set_ht_bw()               [be_ht.c:281]                ← 开源
  ├── wlan_operate_set_prim_ch()             [be_phy.c:759]               ← 开源
  ├── RTMPUpdateMlmeRate()                   [common/mlme.c:6457]         ← 开源
  ├── AssocParmFill()                        [common/mlme.c:4911]         ← 开源
  ├── MlmeEnqueue()                          [decl rtmp.h:9220]           ← 闭源
  └── BssTableSearch()                       [bss_ops.c:539]              ← 开源

FT_OTD_PeerAckAtSeq4Action()                 [sta/ft_action.c:403]
  └── (仅状态操作，无外部调用)

FT_OTD_TimeoutAction()                       [sta/ft_action.c:419]
  └── (仅状态操作+MlmeEnqueue，无深层调用)

FT_OTD_InvalidStateWhenFt()                  [sta/ft_action.c:446]
  └── MlmeEnqueue()                          ← 闭源

FT_OTD_ActParmFill()                         [sta/ft_action.c:461]
  ├── RTMPZeroMemory()                       [decl rtmp.h:8619]           ← 闭源
  ├── COPY_MAC_ADDR()
  ├── FT_SET_MDID()                          [macro → NdisMoveMemory]     ← 标准库
  └── RTMPMoveMemory() (×3)                  ← 闭源
```

### 2. ft_auth.c 调用链

```
FT_OTA_AuthStateMachineInit()                [sta/ft_auth.c:143]
  ├── StateMachineInit()                     [common/mlme.c:6224]         ← 开源
  ├── StateMachineSetAction() (×5)           [common/mlme.c:6262]         ← 开源
  └── RTMPInitTimer()                        [macro → hw_ctrl]            ← 闭源

FT_OTA_AuthTimeout()                         [sta/ft_auth.c:169]
  ├── RTMP_TEST_FLAG()                       [macro rtmp.h:937]           ← 开源
  ├── MlmeEnqueue()                          ← 闭源
  └── RTMP_MLME_HANDLER()                    [macro → RtmpMLMEUp]         ← 闭源

FT_OTA_MlmeAuthReqAction()                   [sta/ft_auth.c:202]
  ├── MlmeAllocateMemory()                   [macro]                      ← 闭源
  ├── FT_InsertMdIE()                        [feature/ft/ft_tlv.c:59]     ← 开源
  ├── FT_ConstructAuthReqInRsn()             [feature/ft/ft.c:2848]       ← 开源
  ├── AUTH_ReqSend()                         [decl rtmp.h:12302]          ← **有源码**
  └── MlmeFreeMemory()                       [macro]                      ← 闭源

FT_OTA_PeerAuthRspAction()                   [sta/ft_auth.c:244]
  ├── PeerAuthSanity()                       [common/cmm_sanity.c:1983]   ← 开源
  ├── MAC_ADDR_EQUAL()
  ├── RTMPCancelTimer()                      ← 闭源
  ├── PeerFtAuthRspSanity()                  [sta/ft_auth.c:29]           ← 本文件(开源)
  │     ├── parse_md_ie()                    [cmm_info_element.c:1705]    ← 开源
  │     ├── NdisZeroMemory()/NdisMoveMemory()
  │     ├── FT_SET_MDID()                    [macro → NdisMoveMemory]
  │     ├── parse_ft_ie()                    [cmm_info_element.c:1700]    ← 开源
  │     ├── FT_FTIeParse()                   [feature/ft/ft.c:2626]      ← 开源
  │     └── parse_rsn_ie()                   [cmm_info_element.c:1715]    ← 开源
  │     └── NdisEqualMemory()                [macro → memcmp]             ← 标准库
  ├── entry_get()                            [mgmt_entrytb.h:1068]        ← 开源
  ├── NdisMoveMemory() (×2)
  ├── FT_DerivePMKR1()                       [feature/ft/ft.c:3075]       ← 开源(同上)
  ├── FT_DerivePTK()                         [feature/ft/ft.c:3146]       ← 开源(同上)
  ├── MlmeAllocateMemory()                   ← 闭源
  ├── FT_ConstructAuthReqInRsn()             ← 开源
  ├── FT_InsertMdIE()                        ← 开源
  ├── AUTH_ReqSend()                         ← **有源码**
  ├── MlmeFreeMemory()                       ← 闭源
  └── MlmeEnqueue()                          ← 闭源

FT_OTA_PeerAuthAckAction()                   [sta/ft_auth.c:356]
  ├── PeerAuthSanity()                       ← 开源
  ├── MAC_ADDR_EQUAL()
  ├── RTMPCancelTimer()                      ← 闭源
  └── MlmeEnqueue()                          ← 闭源

FT_OTA_InvalidStateWhenAuth()                [sta/ft_auth.c:397]
  └── (仅 debug 打印，无外部调用)

FT_OTA_AuthParmFill()                        [sta/ft_auth.c:406]
  ├── COPY_MAC_ADDR()
  ├── FT_SET_MDID()
  └── (状态字段填充，无深层调用)
```

---

## 有源码分析

### 有源码函数/宏完整列表

| 符号 | 类型 | 调用位置 | 中间层 |
|------|------|---------|-------|
| `RTMPMoveMemory()` | 函数(`rtmp.h`声明) | ft_action.c ×多处 | 二进制库 |
| `RTMPZeroMemory()` | 函数(`rtmp.h`声明) | ft_action.c, ft.c | 二进制库 |
| `RTMPEqualMemory()` → `MAC_ADDR_EQUAL` | 宏扩展开销 | ft_action.c, ft_auth.c | 二进制库 |
| `os_alloc_mem()` | 函数 | MlmeAllocateMemory宏→展开 | 二进制库(`kmalloc`封装) |
| `os_free_mem()` | 函数 | MlmeFreeMemory宏→展开 | 二进制库(`kfree`封装) |
| `MlmeEnqueue()` | 函数(`rtmp.h:9220`声明) | ft_action.c, ft_auth.c ×多处 | 二进制库 |
| `MlmeAllocateMemory()` | 宏→`os_alloc_mem()` | ft_action.c, ft_auth.c | 二进制库 |
| `MlmeFreeMemory()` | 宏→`os_free_mem()` | ft_action.c, ft_auth.c | 二进制库 |
| `RTMPInitTimer()` | 宏→`physical_device_init_timer()` | ft_action.c, ft_auth.c | 二进制库(硬件) |
| `RTMPCancelTimer()` | 函数(`rtmp.h`声明) | ft_action.c, ft_auth.c | 二进制库 |
| `AUTH_ReqSend()` | 函数(`rtmp.h:12302`声明) | ft_auth.c ×2 | **定义缺失 → 二进制库** |
| `hex_dump()` | 函数(`debug.h`声明) | ft_action.c | 二进制库 |
| `hex_dump_with_cat_and_lvl()` | 函数(`debug.h:445`声明) | ft.c | 二进制库 |

### 开源区间（完全可见）

| 符号 | 定义位置 |
|------|---------|
| `StateMachineInit()` | `common/mlme.c:6224` |
| `StateMachineSetAction()` | `common/mlme.c:6262` |
| `MakeOutgoingFrame()` | `common/mlme.c:5000` |
| `ActHeaderInit()` | `common/action.c:1669` |
| `FT_InsertMdIE()` | `feature/ft/ft_tlv.c:59` |
| `FT_ConstructAuthReqInRsn()` | `feature/ft/ft.c:2848` |
| `FT_FTIeParse()` | `feature/ft/ft.c:2626` |
| `FT_DerivePMKR1()` | `feature/ft/ft.c:3075` |
| `FT_DerivePMKR1Name()` | `feature/ft/ft.c:3020` |
| `FT_DerivePTK()` | `feature/ft/ft.c:3146` |
| `KDF_256()` | `common/security/cmm_wpa.c:1079` |
| `kdf_cmm()` | `common/security/cmm_wpa.c:982` |
| `get_mic_len_by_alg()` | `common/security/cmm_wpa.c:967` |
| `RT_HMAC_SHA256()` | `common/security/crypt_hmac.c:160` |
| `RT_SHA256()` | `common/security/crypt_sha2.c:601` |
| `RT_SHA256_Init/Append/End()` | `common/security/crypt_sha2.c` |
| `parse_md_ie()` | `common/cmm_info_element.c:1705` |
| `parse_ft_ie()` | `common/cmm_info_element.c:1700` |
| `parse_rsn_ie()` | `common/cmm_info_element.c:1715` |
| `PeerAuthSanity()` | `common/cmm_sanity.c:1983` |
| `PeerFtAuthRspSanity()` | `sta/ft_auth.c:29` (本文件) |
| `MiniportMMRequest()` | `common/cmm_data.c:947` |
| `AssocParmFill()` | `common/mlme.c:4911` |
| `BssTableSearch()` | `protocol/ax/bss_ops.c:539` |
| `entry_get()` | `include/common/mgmt/mgmt_entrytb.h:1068` (INLINE) |
| `wlan_operate_set_ht_bw()` | `protocol/leagcy/be_ht.c:281` |
| `wlan_operate_set_prim_ch()` | `common/mgmt/be_phy.c:759` |
| `RTMPUpdateMlmeRate()` | `common/mlme.c:6457` |
| `RTMPSetTimer()` | `common/rtmp_init.c:1765` |
| `FT_OTD_ActParmFill()` | `sta/ft_action.c:461` (本文件) |
| `FT_OTA_AuthParmFill()` | `sta/ft_auth.c:406` (本文件) |

### 条件编译分支（全读了）

| 分支 | 文件 | 作用 |
|------|------|------|
| `#ifdef DOT11R_FT_SUPPORT` | 两者 | 整个文件的门控，FT 功能总开关 |
| `#ifdef CONFIG_STA_SUPPORT` | ft_cmm.h:48 | STA 端 OTD/OTA 状态机常量和结构体 |
| `#ifdef CONFIG_AP_SUPPORT` | ft.h:58 | AP 侧 KDP、R1KH 表等 |
| `#ifdef RT_CFG80211_SUPPORT` | ft.c:3111,3186,3050 | CFG80211 模式下跳过内核 KDF/SHA |
| `#ifdef HOSTAPD_11R_SUPPORT` | ft_cmm.h:241 | hostapd 集成模式的 R1KH-ID |
| `#ifdef IAPP_SUPPORT` | ft.h:101 | IAPP 信号定义 |
| `#ifdef R1KH_HARD_RETRY` | ft.h:112 | R1KH 硬重试阈值 |
| `#ifdef FT_KDP_FUNC_INFO_BROADCAST` | ft.h:528 | KDP AP 信息广播 |
| `#ifdef FT_R1KH_KEEP` | ft_cmm.h:278 | Radio Off 时保留 R1KH 表 |
| `#ifdef SHA256_SUPPORT` / SHA384_SUPPORT | crypt_hmac.h:56 | HMAC 算法编译开关 |

### 条件编译对调用链的影响

**`#ifndef RT_CFG80211_SUPPORT`** 是最关键的运行时路径分支：

- **未定义**（传统 NDIS 模式）：`KDF_256()` 实际调用 `kdf_cmm()` → `RT_HMAC_SHA256()` → SHA256 硬件/软件原语
- **已定义**（CFG80211/Linux 内核模式）：KDF/SHA 部分被 `#ifndef` 跳过——密钥推导由内核的 cfg80211 层完成，驱动侧留空

这意味着在 CFG80211 模式下，`FT_DerivePMKR1()` 和 `FT_DerivePTK()` 中的 KDF 调用是**空操作**，真正的密钥推导在闭源的 cfg80211 回调中发生。

---

## 汇总表

### 表A：逐函数调用链汇总

| 序号 | 函数 | 文件:行 | 角色 | 开源层函数数 | 有源码调用数 | 最深层级 |
|------|------|---------|------|------------|-------------|---------|
| 1 | `MlmeFtReqSanity` | ft_action.c:34 | 校验 FT Request 参数 | 0 | 7×RTMPMoveMemory | 1 |
| 2 | `PeerFtRspSanity` | ft_action.c:65 | 解析 FT Over-DS 响应帧 IE | 2(parse_md/parse_ft) | 4×NdisMoveMemory | 2 |
| 3 | `FT_OTD_StateMachineInit` | ft_action.c:158 | OTD 状态机初始化 | 2(StateMachineInit/SetAction) | 1×RTMPInitTimer | 1 |
| 4 | `FT_OTD_ReqAction` | ft_action.c:193 | OTD 请求处理（发送 FT Req） | 4(MakeOutgoing/InsertMdIE/ConstructAuthReqInRsn/MiniportMM) | 5× | 3 |
| 5 | `FT_OTD_PeerRspAtSeq2Action` | ft_action.c:257 | OTD 响应处理+PMK推导+ReAssoc | 15(含加密原语链路) | 6× | **7** |
| 6 | `FT_OTD_PeerAckAtSeq4Action` | ft_action.c:403 | 收到 Seq4 ACK | 0 | 0 | 1 |
| 7 | `FT_OTD_TimeoutAction` | ft_action.c:419 | 超时处理 | 0 | 1×MlmeEnqueue | 1 |
| 8 | `FT_OTD_InvalidStateWhenFt` | ft_action.c:446 | 非法状态恢复 | 0 | 1×MlmeEnqueue | 1 |
| 9 | `FT_OTD_ActParmFill` | ft_action.c:461 | OTD 请求参数填充 | 0 | 3×RTMPMoveMemory, RTMPZeroMemory | 1 |
| 10 | `PeerFtAuthRspSanity` | ft_auth.c:29 | OTA 响应 IE 解析+PMKR0Name校验 | 5(parse_md/ft/rsn, FT_FTIeParse) | 1×NdisEqualMemory | 4 |
| 11 | `FT_OTA_AuthStateMachineInit` | ft_auth.c:143 | OTA 状态机初始化 | 2 | 1×RTMPInitTimer | 1 |
| 12 | `FT_OTA_AuthTimeout` | ft_auth.c:169 | OTA 超时 | 0 | 2×MlmeEnqueue+RTMP_MLME_HANDLER | 1 |
| 13 | `FT_OTA_MlmeAuthReqAction` | ft_auth.c:202 | OTA Auth 请求发送 | 3(InsertMdIE/ConstructAuthReqInRsn) | 3×(AUTH_ReqSend+MlmeAlloc/Free) | 2 |
| 14 | `FT_OTA_PeerAuthRspAction` | ft_auth.c:244 | OTA Auth 响应+PMK推导 | 12 | 5× | **6** |
| 15 | `FT_OTA_PeerAuthAckAction` | ft_auth.c:356 | OTA Auth ACK 处理 | 1(PeerAuthSanity) | 2× | 2 |
| 16 | `FT_OTA_InvalidStateWhenAuth` | ft_auth.c:397 | OTA 非法状态 | 0 | 0 | 0 |
| 17 | `FT_OTA_AuthParmFill` | ft_auth.c:406 | OTA 参数填充 | 0 | 0 | 0 |

### 表B：条件编译分支汇总

见上文 "条件编译分支" 表格。

### 表C：有源码分组

| 边界组 | 符号数 | 说明 |
|--------|--------|------|
| **内存管理** | os_alloc_mem, os_free_mem, MlmeAllocateMemory, MlmeFreeMemory | Linux kmalloc/kfree 封装，实现不在源树 |
| **内存操作** | RTMPMoveMemory, RTMPZeroMemory, RTMPEqualMemory | 基础 memcpy/memset/memcmp 封装，实现在二进制库 |
| **消息队列** | MlmeEnqueue | MLME 消息入队，核心调度机制 |
| **定时器** | RTMPInitTimer, RTMPCancelTimer | 硬件定时器初始化/取消，下沉到 hw_ctrl |
| **帧发送** | AUTH_ReqSend | **认证帧发送最关键缺口**，定义缺失 |
| **调试** | hex_dump, hex_dump_with_cat_and_lvl | 调试输出，实现在二进制库 |
| **MLME调度** | RTMP_MLME_HANDLER(RtmpMLMEUp) | MLME 任务调度器 |

---

## 关键发现

### 1. 调用最深路径 (OTD Response → PMK推导)

```
FT_OTD_PeerRspAtSeq2Action (ft_action.c:257)
  → PeerFtRspSanity (ft_action.c:65)
  → FT_DerivePMKR1 (ft/ft.c:3075)
    → KDF_256 (cmm_wpa.c:1079)
      → kdf_cmm (cmm_wpa.c:982)
        → [BOUNDARY: os_alloc_mem]
        → RT_HMAC_SHA256 (crypt_hmac.c:160)  ← 开源
        → [BOUNDARY: os_free_mem]
    → FT_DerivePMKR1Name (ft/ft.c:3020)
      → RT_SHA256 (crypt_sha2.c:601)  ← 开源
```

深度 **7 层**。加密原语 `RT_HMAC_SHA256`/`RT_SHA256` 完全开源，但其内存分配 `os_alloc_mem`/`os_free_mem` 落入闭源。

### 2. `AUTH_ReqSend` — 最大的闭源缺口

`ft_auth.c` 在 `FT_OTA_MlmeAuthReqAction` (L230) 和 `FT_OTA_PeerAuthRspAction` (L332) 中两次调用 `AUTH_ReqSend()`。该函数只在 `rtmp.h:12302` 有声明，源码树中无定义。它是认证帧发送路径上唯一完全缺失的函数。

### 3. CFG80211 分支隐藏整个 KDF 路径

当 `RT_CFG80211_SUPPORT` 定义时：
```c
#ifndef RT_CFG80211_SUPPORT
KDF_256(...);  // 整段被跳过
#endif
```
这意味着在 CFG80211 编译模式下，密钥推导是空的——由 Linux 内核的 cfg80211 栈在闭源侧处理。FT 功能在 NDIS 模式和 CFG80211 模式下有完全不同的代码路径。

### 4. 开源率估算

- **ft_action.c**: 本地定义 9 个函数，调用约 25 个不同外部符号
  - 开源可见: 约 16 个（含加密原语链）
  - 有源码: 约 9 个（内存/定时器/消息队列）
  - **开源占比: ~64%**

- **ft_auth.c**: 本地定义 8 个函数，调用约 20 个不同外部符号
  - 开源可见: 约 13 个
  - 有源码: 约 7 个（含 `AUTH_ReqSend` 完全缺失）
  - **开源占比: ~65%**

---

*追溯完成时间: 2026-07-11 | 工具: Kimi Code CLI 逐行读取+交叉搜索*
