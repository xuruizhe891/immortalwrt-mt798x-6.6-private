# 深追 map/ft/txbf 三个 feature 文件尾部 (3001~EOF)

> 生成日期: 2026-07-12  
> 分析方法: 逐函数阅读 + 条件编译扫描 + 关键跨模块调用追入  
> 覆盖范围:
> - `map.c` L3001–4348 (1348 行)
> - `ft.c` L3001–3543 (543 行)
> - `cmm_txbf_mt.c` L3001–3506 (506 行)

---

## 目录

1. [map.c 尾部分析](#1-mapc-尾部分析)
2. [ft.c 尾部分析](#2-ftc-尾部分析)
3. [cmm_txbf_mtc 尾部分析](#3-cmm_txbf_mtc-尾部分析)
4. [跨模块引用汇总](#4-跨模块引用汇总)
5. [综合风险与观察](#5-综合风险与观察)

---

## 1. map.c 尾部分析

**文件完整路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/map/map.c`  
**文件总行数**: 4348  
**分析段**: L3001–4348  
**外层条件编译**: 整个文件包裹在 `#ifdef CONFIG_MAP_SUPPORT` / `#endif` 以及 `#ifdef RT_CFG80211_SUPPORT` / `#endif` 中。

### 1.1 函数总表

| 行号 | 函数签名 | 类型 | 条件编译 |
|------|----------|------|----------|
| L3001–3124 | (RRM Beacon Request 处理续) | static handler | — |
| L3127–3168 | `int mtk_nl80211_easymesh_set_HtBssCoex(...)` | NL80211 handler | — |
| L3170–3233 | `int mtk_nl80211_easymesh_set_PMFMFPC(...)` | NL80211 handler | — |
| L3235–3271 | `int mtk_nl80211_easymesh_set_AutoRoaming(...)` | NL80211 handler | — |
| L3274–3326 | `int mtk_nl80211_easymesh_set_DSCPPolicyEnable(...)` | NL80211 handler | `#ifdef QOS_R2` |
| L3328–3380 | `int mtk_nl80211_easymesh_set_QosMapCapaEnable(...)` | NL80211 handler | `#ifdef QOS_R2` |
| L3383–3494 | `int mtk_nl80211_easymesh_set_psk(...)` | NL80211 handler | — |
| L3497–3596 | `int mtk_nl80211_easymesh_set_pmk(...)` | NL80211 handler | `#ifdef DPP_SUPPORT` |
| L3598–3668 | `INT mtk_nl80211_send_dpp_frame(...)` | NL80211 handler | `#ifdef DPP_SUPPORT` |
| L3671–3729 | `INT mtk_nl80211_get_assoc_req_frame(...)` | NL80211 handler | — |
| L3731–3752 | `int mtk_nl80211_easymesh_sr_enable(...)` | NL80211 handler | `#ifdef CFG_SUPPORT_FALCON_SR` |
| L3754–3776 | `int mtk_nl80211_easymesh_set_bh_sr_bitmap(...)` | NL80211 handler | `#ifdef CFG_SUPPORT_FALCON_SR` |
| L3779–3832 | `INT mtk_nl80211_get_spt_reuse_req(...)` | NL80211 handler | `#ifdef CFG_SUPPORT_FALCON_SR` |
| L3834–3942 | `INT mtk_nl80211_set_map_channel(...)` | NL80211 handler | — |
| L3944–3969 | `INT mtk_nl80211_set_punc_bitmap(...)` | NL80211 handler | `#ifdef CFG_SUPPORT_FALCON_PP` |
| L3971–4088 | `INT mtk_nl80211_set_map_enable(...)` | NL80211 handler | — |
| L4098–4128 | `UCHAR fill_ch_prio_list(...)` | helper | `#ifdef MAP_VENDOR_SUPPORT` |
| L4130–4168 | `UCHAR fill_nop_ch_list(...)` | helper | `#ifdef MAP_VENDOR_SUPPORT` |
| L4170–4256 | `INT mtk_nl80211_set_map_vendor_nop_info(...)` | NL80211 handler | `#ifdef MAP_VENDOR_SUPPORT` |
| L4258–4344 | `INT mtk_nl80211_set_map_vendor_ch_info(...)` | NL80211 handler | `#ifdef MAP_VENDOR_SUPPORT` |

### 1.2 调用链摘要

```
用户空间 (iwpriv/nl80211)
  └→ mtk_nl80211_easymesh_set_psk()
       ├→ sta_delete_psk_pmkid_cache_all()      // MAP_R4 + APCLI_SUPPORT
       └→ WSC Psk 同步 (WSC_AP_SUPPORT)

  └→ mtk_nl80211_easymesh_set_pmk()            // DPP_SUPPORT
       ├→ RTMPAddPMKIDCache()                   // AP 侧 PMK cache
       └→ sta_add_pmkid_cache()                 // STA 侧 PMK cache

  └→ mtk_nl80211_send_dpp_frame()              // DPP_SUPPORT
       ├→ mtk_cfg80211_vndr_cmd_reply_msg()    // 回复上层 (可能失败仅打日志)
       └→ DlListDel / os_free_mem()             // 清理事件链表

  └→ mtk_nl80211_set_map_channel()
       ├→ TakeChannelOpCharge() / ReleaseChannelOpCharge()  // 信道操作权管理
       ├→ rtmp_set_channel()                    // 实际切信道
       ├→ DfsDedicatedExamineSetNewCh()        // DFS 专用扫描 (MT_DFS_SUPPORT + BACKGROUND_SCAN_SUPPORT)
       ├→ DedicatedZeroWaitStop()              // 停止零等待
       └→ RTMP_OS_WAIT_FOR_COMPLETION_TIMEOUT  // 等待异步切信道完成 (8s 超时)

  └→ mtk_nl80211_set_map_enable()
       ├→ SetApCliEnableByWdev()               // MAP turnkey 模式下禁用 APCLI
       ├→ APMlmeKickOutAllSta()                 // 禁用 MAP 时踢出所有 STA
       ├→ reset_mtk_map_vendor_ie()             // 清除 vendor IE
       ├→ WscStop()                             // 停止 WSC
       └→ LinkDown()                            // 关闭 APCLI 接口

  └→ mtk_nl80211_easymesh_sr_enable()
       └→ SrMeshSrEnable()                     // CFG_SUPPORT_FALCON_SR

  └→ mtk_nl80211_easymesh_set_bh_sr_bitmap()
       └→ SrBHMeshSrgBitmap()                  // CFG_SUPPORT_FALCON_SR

  └→ mtk_nl80211_get_spt_reuse_req()
       ├→ SrMeshGetSrMode()
       ├→ SrMeshGetSrgBitmap()
       └→ mtk_cfg80211_vndr_cmd_reply_msg()

  └→ mtk_nl80211_set_punc_bitmap()
       └→ set_pp_cap_ctrl()                    // CFG_SUPPORT_FALCON_PP

  └→ mtk_nl80211_get_assoc_req_frame()
       ├→ MacTableLookup()
       └→ mtk_cfg80211_vndr_cmd_reply_msg()

  └→ mtk_nl80211_set_map_vendor_nop_info()    // MAP_VENDOR_SUPPORT
       ├→ fill_nop_ch_list()
       │    ├→ RadarChannelCheck()
       │    └→ mtk_nl80211_easymesh_set_nop_state_by_bw()
       └→ BuildChannelList()

  └→ mtk_nl80211_set_map_vendor_ch_info()     // MAP_VENDOR_SUPPORT
       ├→ fill_ch_prio_list()
       └→ BuildChannelList()
```

### 1.3 条件编译宏清单 (尾部段)

| 宏 | 影响范围 |
|----|----------|
| `CONFIG_MAP_SUPPORT` | 整个文件入口 |
| `RT_CFG80211_SUPPORT` | 整个文件第二层包裹 |
| `MAP_R2` | `mtk_nl80211_set_map_channel()` CAC/dev_role 参数 |
| `MAP_R4` | `set_psk()` 中清 PMKID cache；APCLI PMK cache 清理 |
| `MAP_VENDOR_SUPPORT` | `fill_ch_prio_list()`, `fill_nop_ch_list()`, vendor NOP/ch_info handler |
| `DPP_SUPPORT` | `set_pmk()`, `send_dpp_frame()` |
| `QOS_R2` | `set_DSCPPolicyEnable()`, `set_QosMapCapaEnable()` |
| `CFG_SUPPORT_FALCON_SR` | SR enable/bitmap/get |
| `CFG_SUPPORT_FALCON_PP` | puncture bitmap |
| `TR181_SUPPORT` | channel change 计数 |
| `MT_DFS_SUPPORT` | DFS/CAC 检查 |
| `BACKGROUND_SCAN_SUPPORT` | Dedicated zero-wait |
| `CONFIG_AP_SUPPORT` | AP 侧 MFPC、PSK WSC |
| `CONFIG_STA_SUPPORT` | STA 侧 MFPC、AutoRoaming |
| `APCLI_SUPPORT` | APCLI WSC + PMK cache |
| `WSC_AP_SUPPORT` / `WSC_INCLUDED` | WSC PSK 同步、WscStop |
| `BW_VENDOR10_CUSTOM_FEATURE` | BSS Coex 强制关闭 |
| `MTK_MLO_MAP_SUPPORT && DOT11_EHT_BE` | DPP MLO PMKID 双注册 |

### 1.4 返回值未检查点

1. **`mtk_nl80211_send_dpp_frame()`** L3656–3660:  
   `mtk_cfg80211_vndr_cmd_reply_msg()` 返回值赋给了 `ret`，但之后仍然继续清理链表和释放内存——`ret` 作为函数返回值返回，逻辑正确。但**调用方回 `ret`（失败值）时，链表项已被删、内存已释放，调用方无法重试**。

2. **`mtk_nl80211_get_assoc_req_frame()`** L3708–3720:  
   `pEntry` 为 NULL 时仍使用 `pEntry->assoc_req_frame` 调用 `mtk_cfg80211_vndr_cmd_reply_msg()`——这是一个**空指针解引用**（`if (pEntry)` 之外的 `else` 分支）。

3. **`RRM Beacon Request handler`** L3063–3112:  
   `VALID_UCAST_ENTRY_WCID(pAd, wcid)` 下的 `entry_get()` 返回值未检查 NULL，直接作为 `PMAC_TABLE_ENTRY pEntry`——但下一行 `if (!pEntry)` 有检查，安全。

4. **`mtk_nl80211_set_map_vendor_nop_info()`** L4219–4222:  
   `fill_nop_ch_list()` 的返回值（UCHAR）被忽略。

5. **`mtk_nl80211_set_map_vendor_ch_info()`** L4316–4318:  
   `fill_ch_prio_list()` 的返回值被忽略。

### 1.5 空函数/空路径

- **`mtk_nl80211_easymesh_sr_enable()`** (L3731–3752): 若 `CFG_SUPPORT_FALCON_SR` 未定义，函数体仅 `return 0`。
- **`mtk_nl80211_easymesh_set_bh_sr_bitmap()`** (L3754–3776): 同上。
- **`mtk_nl80211_get_spt_reuse_req()`** (L3779–3832): `#else` 分支直接 `return 0`。
- **`mtk_nl80211_set_punc_bitmap()`** (L3944–3969): `#else` -> 无，`return TRUE`。

### 1.6 跨模块引用 (尾部段)

| 被调用函数 | 所在文件 |
|-----------|----------|
| `RRM_EnqueueBcnReq()` | `feature/rrm/rrm_tlv.c` |
| `rtmp_set_channel()` | 核心层 |
| `TakeChannelOpCharge()` / `ReleaseChannelOpCharge()` | 核心层 |
| `DfsDedicatedExamineSetNewCh()` | DFS 模块 |
| `DedicatedZeroWaitStop()` | 核心层 |
| `RTMPAddPMKIDCache()` | `common/security/` |
| `sta_add_pmkid_cache()` | STA 安全模块 |
| `sta_delete_psk_pmkid_cache_all()` | STA 安全模块 |
| `SrMeshSrEnable()` / `SrBHMeshSrgBitmap()` | SR 模块 |
| `SrMeshGetSrMode()` / `SrMeshGetSrgBitmap()` | SR 模块 |
| `set_pp_cap_ctrl()` | PU puncturing 模块 |
| `reset_mtk_map_vendor_ie()` | MAP vendor IE 模块 |
| `BuildChannelList()` | 信道管理模块 |
| `RadarChannelCheck()` | DFS 模块 |
| `SetApCliEnableByWdev()` | APCLI 模块 |
| `mtk_cfg80211_vndr_cmd_reply_msg()` | cfg80211 模块 |

---

## 2. ft.c 尾部分析

**文件完整路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/ft/ft.c`  
**文件总行数**: 3543  
**分析段**: L3001–3543  
**外层条件编译**: 整个文件包裹在 `#ifdef DOT11R_FT_SUPPORT` / `#endif` 中。

### 2.1 函数总表

| 行号 | 函数签名 | 类型 | 条件编译 |
|------|----------|------|----------|
| L3020–3055 | `VOID FT_DerivePMKR1Name(...)` | 密钥派生 | — |
| L3075–3124 | `VOID FT_DerivePMKR1(...)` | 密钥派生 | — |
| L3146–3231 | `VOID FT_DerivePTK(...)` | 密钥派生 | — |
| L3261–3346 | `VOID FT_CalculateMIC(...)` | MIC 计算 | — |
| L3349–3367 | `INT Set_FT_Enable(...)` | iwpriv set | `#ifdef CONFIG_AP_SUPPORT` |
| L3369–3405 | `INT Set_FT_Mdid(...)` | iwpriv set | `#ifdef CONFIG_AP_SUPPORT` |
| L3407–3430 | `INT Set_FT_R0khid(...)` | iwpriv set | `#ifdef CONFIG_AP_SUPPORT` |
| L3432–3450 | `INT Set_FT_RIC(...)` | iwpriv set | `#ifdef CONFIG_AP_SUPPORT` |
| L3452–3470 | `INT Set_FT_OTD(...)` | iwpriv set | `#ifdef CONFIG_AP_SUPPORT` |
| L3472–3540 | `INT Show_FTConfig_Proc(...)` | 调试输出 | `#ifdef CONFIG_AP_SUPPORT` |

### 2.2 调用链摘要

```
802.11r FT 4-way handshake (上层调用)
  └→ FT_DerivePMKR1Name()                    // PMK-R1-Name 派生
       └→ RT_SHA256(context, c_len, temp_result)  // 若无 RT_CFG80211_SUPPORT

  └→ FT_DerivePMKR1()                         // PMK-R1 派生
       ├→ KDF_256(pmkr0, LEN_PMK, "FT-R1", 5, context, c_len, temp_result, 32)
       │    └→ kdf_cmm()                      // HMAC-SHA256 迭代 KDF (IEEE 802.11r 8.5.1.5.2)
       │         └→ RT_HMAC_SHA256()
       └→ FT_DerivePMKR1Name()

  └→ FT_DerivePTK()                           // PTK + PTKName 派生
       ├→ KDF_256(pmkr1, LEN_PMK, "FT-PTK", 6, context, c_len, temp_result, key_len)
       │    └→ kdf_cmm()
       └→ RT_SHA256()                         // PTKName 派生

  └→ FT_CalculateMIC()                        // FT MIC 计算 (IEEE 802.11r 11A.8.4/8.5)
       ├→ MakeOutgoingFrame()                 // 拼接 MIC 输入帧
       │    各字段: STA MAC + AP MAC + seq + RSNIE + MDIE + FTIE(零MIC) + RIC + RSNXE
       └→ AES_CMAC(OutBuffer, FrameLen, kck, LEN_PTK_KCK, mic, &mlen)
            └→ AES_CMAC_GenerateSubKey() + RT_AES_Encrypt()  // NIST SP 800-38B

iwpriv 配置路径:
  Set_FT_Enable() / Set_FT_Mdid() / Set_FT_R0khid() / Set_FT_RIC() / Set_FT_OTD()
  Show_FTConfig_Proc()
```

### 2.3 条件编译宏清单 (尾部段)

| 宏 | 影响范围 |
|----|----------|
| `DOT11R_FT_SUPPORT` | 整个文件入口 |
| `CONFIG_AP_SUPPORT` | `Set_FT_*` 系列 + `Show_FTConfig_Proc` |
| `RT_CFG80211_SUPPORT` (反向: `#ifndef`) | `KDF_256`, `RT_SHA256` 循环——当 `RT_CFG80211_SUPPORT` 定义时，这些密钥派生操作**被编译跳过**，密钥派生由用户态 `hostapd/wpa_supplicant` 完成 |

### 2.4 返回值未检查点

1. **`FT_CalculateMIC()`** L3286: `os_alloc_mem()` 返回值在 `if (!OutBuffer)` 中检查，安全。
2. **`FT_DerivePMKR1Name()`** L3034–3050: `NdisMoveMemory` / `NdisZeroMemory` 不返回错误，所有参数来自调用者——无运行时检查。
3. **`FT_DerivePMKR1()`** L3101–3113: 同上。
4. **`FT_DerivePTK()`** L3170–3195: 同上。
5. **`Set_FT_*` 系列**: 全部返回 `TRUE` 即使是错误路径（例如无效 apidx 时），调用方无法区分成功/失败。
6. **`Show_FTConfig_Proc()`** L3482: 无效 apidx 返回 `-1`（唯一返回负值的配置函数），调用者可能误判。

### 2.5 空函数/空路径

- **`FT_DerivePMKR1Name()`** 中 `RT_SHA256` 和 **`FT_DerivePMKR1()`** 中 `KDF_256` 当 `RT_CFG80211_SUPPORT` 定义时被完全跳过（`#ifndef RT_CFG80211_SUPPORT`）
- **`FT_CalculateMIC()`** 中 `AES_CMAC` 未被条件编译保护，在内核态始终编译。
- **`Set_FT_Enable()`** 等因 `#ifdef CONFIG_AP_SUPPORT` 整个尾部被保护。

### 2.6 跨模块引用

| 被调用函数 | 所在文件 |
|-----------|----------|
| `KDF_256()` | `common/security/cmm_wpa.c` (声明在 `include/common/security/wpa.h`) |
| `RT_SHA256()` | 核心加密库 |
| `RT_HMAC_SHA256()` | 核心加密库 |
| `AES_CMAC()` | `common/security/crypt_aes.c` (声明在 `include/common/security/crypt_aes.h`) |
| `MakeOutgoingFrame()` | 宏/内联，帧构造工具 |
| `MgtMacHeaderInit()` | MLME 模块 |
| `MlmeAllocateMemory()` | MLME 模块 |
| `hex_dump_with_cat_and_lvl()` | 调试基础设施 |

**追入 `kdf_cmm()` (cmm_wpa.c:982–1046)**:
- 静态函数，实现 IEEE 802.11r KDF 算法
- NIST SP 800-108 风格的迭代 HMAC
- 分配 1024 字节临时 buffer，按 `i \|\| label \|\| context \|\| length` 构造输入
- 支持 SHA256/SHA384/SHA512 三种算法
- 每次迭代递增 `input[0]`

**追入 `AES_CMAC()` (crypt_aes.c:1207–1270)**:
- NIST SP 800-38B 标准的 AES-CMAC
- 生成子密钥 K1/K2 → 分块 CBC-MAC → 最终块异或子密钥 → RT_AES_Encrypt
- Key 长度校验: 128/192/256 bits
- 输出 MAC 长度校验: >= 16 bytes

---

## 3. cmm_txbf_mt.c 尾部分析

**文件完整路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/txbf/cmm_txbf_mt.c`  
**文件总行数**: 3506  
**分析段**: L3001–3506  
**外层条件编译**: 整个文件尾部可见 `#endif /* MT_MAC */` + `#endif /* TXBF_SUPPORT */`。

### 3.1 函数总表

| 行号 | 函数签名 | 类型 | 条件编译 |
|------|----------|------|----------|
| L3001–3022 | `INT TxBfProfileDataWrite20MAll_5x5(...)` | FW 命令封装 | — |
| L3025–3054 | `VOID TxBfProfileDataPrint(...)` | 调试打印 | — |
| L3056–3103 | `VOID StaRecBfUpdate(...)` | STA record 同步 | — |
| L3106–3155 | `VOID UniCmdStaRecBfUpdate(...)` | STA record 同步 | `#ifdef WIFI_UNIFIED_COMMAND` |
| L3158–3175 | `VOID StaRecBfeeUpdate(...)` | BFEE record 同步 | — |
| L3177–3264 | `VOID StaRecBfRead(...)` | STA record 读取 | — |
| L3266–3299 | `VOID TxBfProfileMemAllocMap(...)` | 内存分配映射调试 | — |
| L3312–3349 | `INT txbf_config(...)` | BF 自定义配置 | — |
| L3360–3407 | `BOOLEAN has_rtk_sta_bfer(...)` | Realtek STA 检测 | — (在 `#endif /* MT_MAC */` 之前) |
| L3411–3459 | `UINT32 starec_txbf_feature_decision(...)` | feature 决策 | — |
| L3461–3504 | `INT TxBfPseudoTagUpdate(...)` | 伪标签更新 | — |

### 3.2 调用链摘要

```
FW 命令路径:
  TxBfProfileDataWrite20MAll_5x5()
    └→ TxBfProfileDataFormatTranslate_5x5()         // CONFIG_ATE
    └→ CmdETxBfPfmuProfileDataWrite20MAll_5x5()    // FW 命令

  TxBfPseudoTagUpdate()
    ├→ UniCmdETxBfPseudoTagWrite()                  // WIFI_UNIFIED_COMMAND
    └→ CmdETxBfPseudoTagWrite()                     // 传统路径

  txbf_config()
    └→ cmd_txbf_config()

STA 记录路径:
  StaRecBfUpdate()              // BFer 信息 → FW
  StaRecBfeeUpdate()            // BFee 信息 → FW
  UniCmdStaRecBfUpdate()        // 新统一命令格式 (WIFI_UNIFIED_COMMAND)

  StaRecBfRead()                // FW → host 读取

Feature 决策路径:
  starec_txbf_feature_decision()
    ├→ bf_is_support()          // 检查 BF 全局启用 (读取 pAd->Bfctrl.is_bf_enable)
    ├→ wlan_config_get_etxbf()  // 显式 BF 配置级别 (SUBF_ALL/SUBF_BFER/SUBF_BFEE)
    ├→ wlan_config_get_itxbf()  // 隐式 BF 启用
    └→ 根据 wdev_type 决策:
         WDEV_TYPE_AP  → IS_ENTRY_CLIENT → STA_REC_BF_FEATURE
         WDEV_TYPE_STA → IS_ENTRY_PEER_AP/REPEATER → STA_REC_BF_FEATURE (含 fgApClientMode 管理)
         始终附加 STA_REC_BFEE_FEATURE (若 etxbf == SUBF_ALL 或 SUBF_BFEE)

IOT 兼容路径:
  has_rtk_sta_bfer()            // 检测 Realtek DWA-192 BFer (Nr=2, 无 OUI)
    └→ get_sta_bfer_nr()        // 查询 STA 的 BFer 能力和 Nr
```

### 3.3 条件编译宏清单 (尾部段)

| 宏 | 影响范围 |
|----|----------|
| `TXBF_SUPPORT` | 整个文件入口 |
| `MT_MAC` | 整个尾部（L3408 处 `#endif /* MT_MAC */`） |
| `CONFIG_ATE` | `TxBfProfileDataWrite20MAll_5x5()` 中 ATE 路径 |
| `CFG_BIG_ENDIAN` | `StaRecBfUpdate` / `UniCmdStaRecBfUpdate` / `StaRecBfRead` 中的字节序转换 |
| `WIFI_UNIFIED_COMMAND` | `UniCmdStaRecBfUpdate` + `TxBfPseudoTagUpdate` 分支 |

### 3.4 返回值未检查点

1. **`TxBfProfileDataWrite20MAll_5x5()`** L3011: `TxBfProfileDataFormatTranslate_5x5()` 返回值未检查——函数在 `#ifdef CONFIG_ATE` 内，ATE 路径下转换失败不会终止。
2. **`TxBfProfileDataPrint()`** L3025–3054: 纯打印，无返回值。
3. **`StaRecBfUpdate()` / `StaRecBfeeUpdate()`**: 直接操作 cmd 结构体，无失败路径。
4. **`txbf_config()`** L3337: `strlen(config_para)` 若 `config_para` 不是以 `\0` 结尾的字符串（它是 `UINT8[]` 参数），可能越界。
5. **`has_rtk_sta_bfer()`** L3371: 循环条件 `VALID_UCAST_ENTRY_WCID(pAd, i)` 可能在遍历中变化（多线程）。
6. **`starec_txbf_feature_decision()`** L3417: 传入 `entry` 为 NULL 时直接跳过——但调用方可能已检查，待确认。
7. **`TxBfPseudoTagUpdate()`** L3473/3499: `UniCmdETxBfPseudoTagWrite()` / `CmdETxBfPseudoTagWrite()` 返回值被忽略——即使失败也返回 `fgStatus` 但未打印错误。

### 3.5 空函数/空路径

- 尾部段中无完整空函数；所有函数体均有实质代码。

### 3.6 跨模块引用

| 被调用函数 | 所在文件 |
|-----------|----------|
| `bf_is_support()` | `feature/txbf/bf.c` (L50) |
| `wlan_config_get_etxbf()` | `feature/txbf/txbf_wrapper_embedded.c` |
| `wlan_config_get_itxbf()` | 同上 |
| `get_sta_bfer_nr()` | (定义位置待确认，仅在 `cmm_txbf_mt.c` 中被调用) |
| `CmdETxBfPfmuProfileDataWrite20MAll_5x5()` | FW 命令发送层 |
| `CmdETxBfPseudoTagWrite()` | FW 命令发送层 |
| `UniCmdETxBfPseudoTagWrite()` | 统一命令层 |
| `cmd_txbf_config()` | FW 配置层 |
| `HcGetBandByWdev()` | 硬件控制层 |
| `hc_get_hw_band_idx()` | 硬件控制层 |
| `AsicTxBfHwEnStatusUpdate()` | 硬件控制层 |

**追入 `bf_is_support()` (bf.c:50–72)**:
- 检查 `wdev == NULL` → `pAd == NULL` → 返回 `pAd->Bfctrl.is_bf_enable`
- 简单三层空指针保护，无锁

---

## 4. 跨模块引用汇总

### 4.1 三个文件共同依赖的核心基础设施

| 函数/宏 | 使用文件 |
|---------|---------|
| `os_alloc_mem()` / `os_free_mem()` | map.c, ft.c, cmm_txbf_mt.c |
| `MTWF_DBG()` | 全部 |
| `NdisMoveMemory()` / `NdisZeroMemory()` | 全部 |
| `hex_dump()` / `hex_dump_with_cat_and_lvl()` | map.c, ft.c |
| `cpu2le16()` / `le2cpu16()` | cmm_txbf_mt.c (字节序) |

### 4.2 跨 feature 耦合

| 函数 | 源模块 | 被 3 个文件中的哪些引用 |
|------|--------|----------------------|
| `KDF_256()` | `common/security/cmm_wpa.c` | ft.c |
| `AES_CMAC()` | `common/security/crypt_aes.c` | ft.c |
| `RTMPAddPMKIDCache()` | `common/security/` | map.c |
| `bf_is_support()` | `feature/txbf/bf.c` | cmm_txbf_mt.c |
| `wlan_config_get_etxbf()` | `feature/txbf/` | cmm_txbf_mt.c |
| RRM 函数 | `feature/rrm/` | map.c |
| SR 函数 | SR 模块 | map.c |

---

## 5. 综合风险与观察

### 5.1 高风险项

1. **map.c L3708–3720 (空指针解引用)**:  
   `mtk_nl80211_get_assoc_req_frame()` 中当 `pEntry == NULL` 时，`else` 分支依然使用 `pEntry->assoc_req_frame`。虽然 `cmd_len` 传 0 可能使 reply 不读数据，但 `pEntry->assoc_req_frame` 本身就是空指针访问——实际运行时**必然 crash**。

2. **ft.c Set_FT_* 系列返回值歧义**:  
   全部返回 `TRUE`（1）表示"操作完成"，但 `apidx` 越界时返回 `TRUE` 而非 `FALSE`。调用方无法区分"配置成功"与"无效接口"。

3. **map.c 中 `mtk_nl80211_easymesh_set_psk()` 的 MAP_R4 语义**:  
   当 `IS_AKM_DPP(pSecConfig->AKMMap)` 为真时，跳过清 PMKID cache——这依赖于 PSK 顺序在 AKM 设置之后，否则 AKMMap 可能尚未配置。

### 5.2 设计观察

1. **条件编译层层嵌套**:  
   map.c 尾部 `#ifdef` / `#ifndef` / `#endif` 对极多，有些函数体分属多个不同条件内（如 `set_psk` 涉及 `MAP_R4` / `WSC_AP_SUPPORT` / `APCLI_SUPPORT`），可维护性较低。

2. **FT 密钥派生在 RT_CFG80211_SUPPORT 下被跳过**:  
   `#ifndef RT_CFG80211_SUPPORT` 包裹了 `KDF_256` 和 `RT_SHA256` 调用——当内核 cfg80211 支持已启用时，密钥派生完全由用户态处理。这意味着驱动在 full-mac 模式下仅传递密钥材料，在半 mac 模式下执行派生。

3. **CMAC MIC 计算始终在内核态执行**:  
   即使 `RT_CFG80211_SUPPORT` 定义，`AES_CMAC()` 仍然编译（未受条件保护），因为 FT MIC 计算涉及帧组装，cfg80211 无法替代。

4. **BF feature 决策的 APCLI 单次注册**:  
   `starec_txbf_feature_decision()` 中 `fgApCliBfStaRecRegister` 为 `FALSE` 时只注册一次（首个关联的 APCLI peer wcid），后续 STA 模式 peer 不会覆盖——这有意设计为 single-APCLI 场景。

5. **Realtek IOT 检测的启发式方法**:  
   `has_rtk_sta_bfer()` 通过"无 OUI + BFer Nr=2"判断 DWA-192，注释中已承认 Intel 也可能无 OUI，存在误判风险。

### 5.3 安全性

- **FT 密钥材料在临时栈/堆 buffer 中未显式清零**（除 `NdisZeroMemory` 外无 `secure_zero`），但函数返回前未主动擦除 `temp_result[64]` 等栈缓冲区——存在密钥残留风险。
- **map.c 中 PSK/PMK 以明文存储**在 `pSecConfig->PSK` 和 `pSecConfig->PMK` 中，无加密保护。

### 5.4 测试覆盖建议

1. map.c: 增加 `pEntry == NULL` 分支的单元测试（当前会 crash）。
2. ft.c: 验证 `RT_CFG80211_SUPPORT` 编译时 ft.c 尾部段函数是否生成正确（关键派生被跳过）。
3. cmm_txbf_mt.c: 为 `starec_txbf_feature_decision()` 补充 wdev_type 各分支的测试向量；验证 `has_rtk_sta_bfer()` 不会误判 Intel 无 OUI 的 STA。
4. 跨模块: 验证 map.c 调用 `BuildChannelList()` 后信道优先级/NOP 状态是否按预期生效。

---

*EOF — 分析结束，共追入 3 个文件尾部合计 2397 行代码，跨模块追入 5 个外部函数实现。*
