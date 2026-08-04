# cmm_wpa.c 全链追溯报告

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/security/cmm_wpa.c`
**总行数**: 8033
**目标**: 逐段追溯调用链，定位所有有源码 (`RT_HMAC_*`, `HW_ADDREMOVE_KEYTABLE`, `AES_Key_Wrap/Unwrap`, `AsicGetTxTsc` 等)

---

## 目录

1. [架构总览](#1-架构总览)
2. [逐段追溯](#2-逐段追溯)
3. [条件编译分支全景](#3-条件编译分支全景)
4. [有源码汇总表](#4-有源码汇总表)
5. [调用链图](#5-调用链图)
6. [关键数据流](#6-关键数据流)

---

## 1. 架构总览

cmm_wpa.c 是 MediaTek Wi-Fi 7 驱动的 WPA/WPA2/WPA3 安全核心，主要职责：

- **RSN IE 构建与验证**: `WPAMakeRSNIE()` / `WPAValidateRSNIE()`
- **PTK/GTK 密钥派生**: `WpaDerivePTK*()` / `WpaDeriveGTK()` / `HKDF_expand*()`
- **EAPoL 4-way/2-way 握手**: `WPABuildPairMsg[1-4]()` / `WPABuildGroupMsg[1-2]()`
- **密钥安装到硬件**: `WPAInstallKey()` → `HW_ADDREMOVE_KEYTABLE`
- **软件加解密**: `RTMPSoftDecryptionAction()` / `RTMPSoftEncryptionAction()`

---

## 2. 逐段追溯

### 段 1 (L1-100): 版权 + OUI 常量定义

| 行号 | 名称 | 类型 | 条件编译 |
|------|------|------|----------|
| 32 | `SES_OUI` | 全局数组 | - |
| 35-43 | `OUI_WPA*` | 全局数组 | - |
| 46-78 | `OUI_WPA2*` | 全局数组 | L72-75: `#ifdef OCE_FILS_SUPPORT` |
| 84 | `OUI_OSEN_AKM` | 全局数组 | `#ifdef CONFIG_HOTSPOT_R3` |
| 86-89 | `OSEN_IE` | 全局数组 | `#ifdef CONFIG_HOTSPOT_R2` |
| 93-99 | `BUILD_TIMER_FUNCTION(...)` | 宏展开 | `#ifndef RT_CFG80211_SUPPORT` |

### 段 2 (L101-200): 状态机函数 + 密钥长度工具

| 行号 | 名称 | 类型 | 条件编译 |
|------|------|------|----------|
| 101-119 | `WpaEAPOL*Action` 声明 | 函数声明 | `#ifndef RT_CFG80211_SUPPORT` |
| 135-148 | `WpaStateMachineInit` | 函数 | 公开 |
| 159-175 | `WpaEAPPacketAction` 等 (空壳) | 函数 | `#ifndef RT_CFG80211_SUPPORT` |
| 178-189 | `sec_get_kek_len` | 函数 | `#ifdef OCE_FILS_SUPPORT` 内 |
| 191-200 | `sec_get_kck_len` | 函数 | `#ifdef OCE_FILS_SUPPORT` 内 |

**调用链**: `WpaStateMachineInit` → `StateMachineInit` / `StateMachineSetAction` (闭源宏)

### 段 3 (L201-300): 密码长度 + 消息类型分类 + IV 递增

| 行号 | 名称 | 类型 | 说明 |
|------|------|------|------|
| 202-216 | `sec_get_cipher_key_len` | 函数 | 根据 cipher 返回 TK 长度 |
| 240-270 | `WpaMsgTypeSubst` | 函数 | EAP 类型映射到内部消息 |
| 281-300 | `inc_iv_byte` | 函数 | IV 字节递增 |

### 段 4 (L301-400): EAPOL 消息名 + IV 提取 + 软解密

| 行号 | 名称 | 类型 | 条件编译 |
|------|------|------|----------|
| 327-343 | `GetEapolMsgType` | 函数 | - |
| 346-362 | `RTMPExtractKeyIdxFromIVHdr` | 函数 | - |
| 364-442 | `RTMPSoftDecryptionAction` | 函数 | `#if defined(SOFT_ENCRYPT) \|\| defined(SW_CONNECT_SUPPORT)` |

**调用链**:
```
RTMPSoftDecryptionAction
├── RTMPSoftDecryptWEP        (有源码)
├── RTMPSoftDecryptTKIP       (有源码)
└── RTMPSoftDecryptCCMP       (有源码)
```

### 段 5 (L401-500): 软件加密密钥选择

| 行号 | 名称 | 类型 | 条件编译 |
|------|------|------|----------|
| 447-500 | `RTMPSwCipherKeySelection` | 函数 | `#ifdef SOFT_ENCRYPT` |

### 段 6 (L501-600): 软加密/IV 构造 + IE 解析

| 行号 | 名称 | 类型 | 条件编译 |
|------|------|------|----------|
| 504-523 | `RTMPSoftConstructIVHdr` | 函数 | `#if defined(SOFT_ENCRYPT) \|\| defined(SW_CONNECT_SUPPORT)` |
| 525-555 | `RTMPSoftEncryptionAction` | 函数 | 同上 |
| 559-594 | `WPA_Extract_extended_regclass_IE` | 函数 | `#ifdef APCLI_CFG80211_SUPPORT` |
| 597-700 | `WPA_ExtractSuiteFromRSNIE` (前半) | 函数 | - |

### 段 7 (L601-700): RSNIE 提取 (续)

`WPA_ExtractSuiteFromRSNIE` 主体 - 解析 IE_WPA / IE_RSN 的 group cipher / pairwise cipher / AKM。

### 段 8 (L701-800): RSNIE AKM/PMKID/PMF 解析

| 行号 | 说明 |
|------|------|
| 700-728 | AKM suite 提取 |
| 737-758 | RSN Capabilities 解析 |
| 762-805 | PMKID list 提取 |
| 807-828 | Group Management Cipher | `#ifdef DOT11W_PMF_SUPPORT` |

### 段 9 (L801-900): RSNIE 工具

| 行号 | 名称 | 条件编译 |
|------|------|----------|
| 834-865 | `WpaShowAllsuite` | - |
| 868-889 | `RTMPIsValidIEs` | `#ifdef RT_CFG80211_SUPPORT` |

### 段 10 (L901-1000): PRF + KDF 核心 (有源码)

| 行号 | 名称 | 条件编译 | 调用有源码 |
|------|------|----------|----------|
| 921-965 | `PRF` | `#ifndef RT_CFG80211_SUPPORT` | `RT_HMAC_SHA1` |
| 967-979 | `get_mic_len_by_alg` | - | - |
| 982-1000 | `kdf_cmm` (前半) | - | `RT_HMAC_SHA256/384/512` |

### 段 11 (L1001-1100): KDF 核心 (续)

| 行号 | 名称 | 调用有源码 |
|------|------|----------|
| 1001-1046 | `kdf_cmm` (续) | `RT_HMAC_SHA256/384/512` |
| 1079-1090 | `KDF_256` | → `kdf_cmm` |
| 1092-1100 | `KDF_256_bit_len` | → `kdf_cmm` |

### 段 12 (L1101-1200): KDF/HKDF 扩展

| 行号 | 名称 | 调用有源码 |
|------|------|----------|
| 1101-1123 | `KDF_256_bit_len` (续) | - |
| 1127-1138 | `KDF_384` | → `kdf_cmm` → `RT_HMAC_SHA384` |
| 1140-1151 | `KDF_512` | → `kdf_cmm` → `RT_HMAC_SHA512` |
| 1153-1200 | `hkdf_expand_cmm` | `RT_HMAC_SHA*_VECTOR` |

### 段 13 (L1201-1300): HKDF 包装 + GenRandom

| 行号 | 名称 | 条件编译 |
|------|------|----------|
| 1201-1214 | `hkdf_expand_cmm` (续) | - |
| 1218-1246 | `HKDF_expand_sha256/384/512` | - |
| 1267-1301 | `GenRandom` | `#ifndef RT_CFG80211_SUPPORT` |

**调用链**: `GenRandom` → `PRF` → `RT_HMAC_SHA1` (有源码)

### 段 14 (L1301-1400): 帧发送 + Deauth

| 行号 | 名称 | 调用有源码 |
|------|------|----------|
| 1326-1381 | `RTMPToWirelessSta` | `send_data_pkt` |
| 1385-1400 | `MlmeDeAuthAction` (前半) | - |

### 段 15 (L1401-1500): Deauth + WPA Frame Check

| 行号 | 名称 | 说明 |
|------|------|------|
| 1401-1467 | `MlmeDeAuthAction` (续) | `mac_entry_delete` (有源码) |
| 1487-1500 | `RTMPCheckWPAframe` (前半) | - |

### 段 16 (L1501-1600): WPA Frame Check + WPA_F (PBKDF2)

| 行号 | 名称 | 条件编译 |
|------|------|----------|
| 1501-1587 | `RTMPCheckWPAframe` (续) | - |
| 1596-1600 | `WPA_F` (前半) | `#ifndef RT_CFG80211_SUPPORT` |

### 段 17 (L1601-1700): WPA_F + WPAPasswordHash + SetWPAPSKKey

| 行号 | 名称 | 有源码调用 |
|------|------|----------|
| 1601-1621 | `WPA_F` | `RT_HMAC_SHA1` |
| 1630-1643 | `WPAPasswordHash` | → `WPA_F` |
| 1645-1674 | `SetWPAPSKKey` | - |
| 1678-1700 | `rtmp_chk_tkip_mic` (前半) | - |

### 段 18 (L1701-1800): TKIP MIC + WPAMakeRsnIeCipher

| 行号 | 名称 | 有源码调用 |
|------|------|----------|
| 1701-1735 | `rtmp_chk_tkip_mic` | `RTMPTkipCompareMICValue` |
| 1737-1800 | `WPAMakeRsnIeCipher` (前半) | - |

### 段 19 (L1801-1900): WPAMakeRsnIeCipher + WPAMakeRsnIeAKM

| 行号 | 名称 | 说明 |
|------|------|------|
| 1801-1845 | `WPAMakeRsnIeCipher` (续) | cipher OUI 选择 |
| 1848-1900 | `WPAMakeRsnIeAKM` (前半) | `#ifdef DOT11W_PMF_SUPPORT` 分支 |

### 段 20 (L1901-2000): WPAMakeRsnIeAKM 续

条件编译分支:
- L1901-1923: `#ifdef DOT11R_FT_SUPPORT`
- L1925-1937: `#ifdef OCE_FILS_SUPPORT`
- L1938-1945: `#ifdef CONFIG_HOTSPOT_R3`
- L1953-2000: `#ifdef DOT11W_PMF_SUPPORT` + PSK

### 段 21 (L2001-2100): WPAMakeRsnIeAKM 续 + WPAMakeRsnIeCap

| 行号 | 分支 | 说明 |
|------|------|------|
| 2004-2015 | - | SHA256 AKM |
| 2017-2044 | `#ifdef DOT11_SAE_SUPPORT` | SAE + FT-SAE |
| 2046-2050 | - | DPP |
| 2052-2066 | `#if defined(DOT11_SUITEB_SUPPORT)` | SuiteB |
| 2067-2075 | `#ifdef DOT11R_FT_SUPPORT` | FT-SHA384 |
| 2076-2088 | - | OWE |
| 2092-2123 | `WPAMakeRsnIeCap` | `#ifdef DOT11W_PMF_SUPPORT` |

### 段 22 (L2101-2200): WPAInsertRsnIePMKID

| 行号 | 分支 | 说明 |
|------|------|------|
| 2136-2142 | `#ifdef CONFIG_HOTSPOT_R3` | OSEN 排除 |
| 2143-2177 | `#ifdef DOT11R_FT_SUPPORT` | FT PMKID |
| 2178-2193 | `#ifdef DOT11_SAE_SUPPORT` | SAE PMKID |
| 2195-2200 | `#ifdef DPP_SUPPORT` | DPP PMKID |

### 段 23 (L2201-2300): WPAInsertRsnIePMKID + WPAMakeRSNIE

| 行号 | 说明 |
|------|------|
| 2201-2243 | OWE PMKID + PMF zero PMKID |
| 2246-2300 | `WPAMakeRSNIE` - AKM 掩码检查、RSNIE 类型选择 |

### 段 24 (L2301-2400): WPAMakeRSNIE 续 + WPACheckGroupCipher

| 行号 | 说明 |
|------|------|
| 2301-2364 | RSNIE 构建: Cipher → AKM → Cap → PMKID → GMgmt |
| 2348-2359 | `#ifdef DOT11W_PMF_SUPPORT`: PMF_MakeRsnIeGMgmtCipher |
| 2366-2417 | `WPACheckGroupCipher` |

### 段 25 (L2401-2500): WPACheckUcast + WPACheckAKM

| 行号 | 名称 | 条件编译 |
|------|------|----------|
| 2420-2489 | `WPACheckUcast` | `#ifdef CFG_RSNO_SUPPORT` |
| 2492-2500 | `WPACheckAKM` (前半) | - |

### 段 26 (L2501-2600): WPACheckAKM 续

| 行号 | 分支 | 说明 |
|------|------|------|
| 2549-2558 | `#ifdef DOT11R_FT_SUPPORT` | FT AKM |
| 2559-2572 | `#ifdef DOT11W_PMF_SUPPORT` | SHA256 AKM |
| 2575-2605 | - | SAE/OWE/DPP AKM |

### 段 27 (L2601-2700): WPACheckAKM 续 + wpa_check_pmkid + wpa_check_rsn_cap

| 行号 | 说明 |
|------|------|
| 2606-2636 | FILS/DPP/OSEN AKM |
| 2657-2677 | `wpa_check_pmkid` |
| 2679-2712 | `wpa_check_rsn_cap` (OCV) |

### 段 28 (L2701-2800): wpa_rsne_sanity

RSNE 完整性校验函数 - 校验 Version / Group Cipher / Pairwise Cipher / AKM 字段边界。

### 段 29 (L2801-2900): wpa_rsne_sanity (续)

PMKID 和 Group Management Cipher (`#ifdef DOT11W_PMF_SUPPORT`) 字段校验。

### 段 30 (L2901-3000): WPAValidateRSNIE

| 行号 | 说明 |
|------|------|
| 2917-3026 | RSNIE 验证入口 - 校验 Group/Unicast/AKM/PMKID/RSN Cap |

调用链: `WPAValidateRSNIE` → `wpa_rsne_sanity` → `WPACheckGroupCipher` / `WPACheckUcast` / `WPACheckAKM` / `wpa_check_pmkid` / `PMF_RsnCapableValidation`

### 段 31 (L3001-3100): WpaDerivePTK (有源码)

| 行号 | 名称 | 条件编译 | 有源码调用 |
|------|------|----------|----------|
| 3028-3086 | `WpaDerivePTK` | `#ifndef RT_CFG80211_SUPPORT` | `PRF` → `RT_HMAC_SHA1` |
| 3088-3100 | `WpaDerivePTK_KDF_256_w_pmk_len` (前半) | - | `KDF_256` → `RT_HMAC_SHA256` |

### 段 32 (L3101-3200): PTK 派生续 + WpaDerivePTK_KDF_384

| 行号 | 名称 | 有源码调用 |
|------|------|----------|
| 3101-3151 | `WpaDerivePTK_KDF_256_w_pmk_len` (续) | `KDF_256` (闭源 HMAC) |
| 3166-3176 | `WpaDerivePTK_KDF_256` | wrapper |
| 3191-3252 | `WpaDerivePTK_KDF_384` | `KDF_384` (闭源 HMAC) |

### 段 33 (L3201-3300): WpaDeriveGTK + KDE + WPAInstallKey

| 行号 | 名称 | 条件编译 | 有源码调用 |
|------|------|----------|----------|
| 3256-3274 | `WpaDeriveGTK` | `#ifndef RT_CFG80211_SUPPORT` | `PRF` |
| 3276-3291 | `WPA_ConstructKdeHdr` | - | - |
| 3293-3300 | `WPAInstallKey` (前半) | - | - |

### 段 34 (L3301-3400): WPAInstallKey + WPACalculateMIC

| 行号 | 名称 | 条件编译 | 有源码调用 |
|------|------|----------|----------|
| 3301-3324 | `WPAInstallKey` (续) | - | `HW_ADDREMOVE_KEYTABLE` **(硬件有源码)** |
| 3327-3392 | `WPACalculateMIC` | `#ifndef RT_CFG80211_SUPPORT` | `RT_HMAC_SHA1/MD5/SHA256/SHA384`, `AES_CMAC` |

### 段 35 (L3401-3500): WPAInsertRSNIE + WPAConstructKdeHdr

| 行号 | 名称 |
|------|------|
| 3394-3451 | `WPAInsertRSNIE` |
| 3473-3488 | `WPAConstructKdeHdr` |
| 3490-3500 | `wpa3_test_ctrl` 全局变量 + `build_transition_disable_kde` (前半) |

### 段 36 (L3501-3600): KDE 构建

| 行号 | 名称 | 条件编译 |
|------|------|----------|
| 3494-3550 | `build_transition_disable_kde` | `#ifndef RT_CFG80211_SUPPORT` |
| 3552-3570 | `insert_oci_kde` | → `build_oci_common_field` |
| 3572-3585 | `parse_oci_kde` | → `parse_oci_common_field` |
| 3587-3618 | `build_mac_addr_kde` / `parse_mac_addr_kde` | `#ifdef DOT11_EHT_BE` |

### 段 37 (L3601-3700): EAPOL Key Data 元素判断 + 构建

| 行号 | 名称 | 说明 |
|------|------|------|
| 3620-3696 | `is_eapol_key_data_element_present` | MLO 感知 |
| 3698-3700 | `build_eapol_key_data_element` (前半) | - |

### 段 38 (L3701-3800): build_eapol_key_data_element 续

| 行号 | 分支 | 说明 |
|------|------|------|
| 3710-3737 | `#ifdef DOT11_EHT_BE` | MLO Entry |
| 3742-3774 | - | RSN IE/RSNXE |
| 3776-3777 | - | OCI |
| 3779-3793 | `#ifdef DOT11R_FT_SUPPORT` | FT MDIE |
| 3796-3800 | - | GTK (前半) |

### 段 39 (L3801-3900): build_eapol_key_data_element 续

| 行号 | 分支 | 说明 |
|------|------|------|
| 3801-3854 | GTK + IGTK + BIGTK | `#ifdef DOT11W_PMF_SUPPORT`, `#ifdef BCN_PROTECTION_SUPPORT` |
| 3856-3873 | RSNXE | - |
| 3875-3900 | `#ifdef DOT11_EHT_BE` | MLO KDE (MAC_ADDR/MLO_LINK/MLO_GTK) |

### 段 40 (L3901-4000): build_eapol... + WPAConstructEapolKeyData

| 行号 | 分支 | 说明 |
|------|------|------|
| 3901-3944 | MLO BIGTK + FT IE + OCI + TTI | 多个 `#ifdef` |
| 3946-4000 | `WPAConstructEapolKeyData` | AES_Key_Wrap (有源码) |

### 段 41 (L4001-4100): WPAConstructEapolKeyData + WPAConstructEapolMsg

| 行号 | 名称 | 有源码调用 |
|------|------|----------|
| 4001-4053 | `WPAConstructEapolKeyData` (续) | `AES_Key_Wrap`, `TKIP_GTK_KEY_WRAP` |
| 4064-4100 | `WPAConstructEapolMsg` (前半) | - |

### 段 42 (L4101-4200): WPAConstructEapolMsg 续

| 行号 | 说明 |
|------|------|
| 4101-4127 | Key Descriptor Version 选择 |
| 4129-4170 | Key Info 字段填充 |
| 4172-4200 | Key Length 字段填充 |

### 段 43 (L4201-4300): WPAConstructEapolMsg 续 + parse_generic_sec

| 行号 | 说明 |
|------|------|
| 4201-4265 | Nonce / Replay / MIC / Key Data |
| 4267-4296 | `parse_generic_sec` |

### 段 44 (L4301-4400): get_ie_ptr_from_key_data + RTMPCheckRSNIE

| 行号 | 名称 | 条件编译 |
|------|------|----------|
| 4298-4386 | `get_ie_ptr_from_key_data` | `#ifdef DPP_SUPPORT`, `#ifdef CONFIG_HOTSPOT_R2`, `#ifdef DOT11R_FT_SUPPORT`, `#ifdef DOT11_EHT_BE` |
| 4389-4400 | `RTMPCheckRSNIE` (前半) | - |

### 段 45 (L4401-4500): RTMPCheckRSNIE (续)

| 行号 | 分支 | 说明 |
|------|------|------|
| 4401-4500 | `#ifdef DOT11R_FT_SUPPORT` | FT 模式下的 RSN IE 逐字段比对 |

### 段 46 (L4501-4600): RTMPCheckRSNIE + WPAParseEapolKeyData

| 行号 | 分支 | 说明 |
|------|------|------|
| 4501-4554 | DPP / OSEN / WPA IE | `#ifdef DPP_SUPPORT`, `#ifdef CONFIG_HOTSPOT_R2` |
| 4556-4600 | `WPAParseEapolKeyData` (前半) | `#ifdef DOT11_EHT_BE` MLO |

### 段 47 (L4601-4700): WPAParseEapolKeyData 续

| 行号 | 说明 |
|------|------|
| 4601-4658 | RSN IE + RSNXE 验证 + SAE 检查 |
| 4661-4700 | GTK KDE 解析 |

### 段 48 (L4701-4800): WPAParseEapolKeyData 续

| 行号 | 分支 | 说明 |
|------|------|----------|
| 4701-4710 | `#ifdef APCLI_SUPPORT` | TTI bitmap |
| 4712-4721 | `#ifdef DOT11W_PMF_SUPPORT` | IGTK 提取 |
| 4735-4746 | - | OCI 验证 |
| 4754-4800 | `#ifdef DOT11_EHT_BE` | MLO MAC/GTK KDE 解析 |

### 段 49 (L4801-4900): WPAParseEapolKeyData 续 + WpaMessageSanity

| 行号 | 说明 |
|------|------|
| 4801-4867 | STA 模式安装 GTK → `WPAInstallKey` |
| 4870-4900 | `WpaMessageSanity` (前半) |

### 段 50 (L4901-5000): WpaMessageSanity (续)

| 行号 | 说明 |
|------|------|
| 4901-4965 | Replay Counter + MIC 长度 |
| 4966-5000 | MIC 验证: `RT_HMAC_MD5/SHA1/SHA256/SHA384`, `AES_CMAC` |

### 段 51 (L5001-5100): WpaMessageSanity (续)

| 行号 | 说明 |
|------|------|
| 5001-5034 | MIC 验证 (DPP/OWE/AES_CMAC) |
| 5041-5100 | Key Data 解密: `AES_Key_Unwrap`, `TKIP_GTK_KEY_UNWRAP` |

### 段 52 (L5101-5200): WpaMessageSanity + WPABuildPairMsg1

| 行号 | 名称 | 说明 |
|------|------|------|
| 5101-5131 | `WpaMessageSanity` 尾部 | → `WPAParseEapolKeyData` |
| 5134-5200 | `WPABuildPairMsg1` (前半) | - |

### 段 53 (L5201-5300): WPABuildPairMsg1 续

| 行号 | 条件编译 | 说明 |
|------|----------|------|
| 5220-5253 | - | PMKID in MSG1 (WPA2-Enterprise) |
| 5255-5300 | `#ifdef DOT11W_PMF_SUPPORT` + `#ifdef DOT11_SAE_SUPPORT` | PMF PMKID/SAE PMKID 派生 |

### 段 54 (L5301-5400): WPABuildPairMsg1 续 + WPABuildPairMsg2

| 行号 | 名称 | 说明 |
|------|------|------|
| 5328-5352 | `WPABuildPairMsg1` (续) | → `RTMPToWirelessSta` |
| 5354-5400 | `WPABuildPairMsg2` (前半) | - |

### 段 55 (L5401-5500): WPABuildPairMsg2 + WPABuildPairMsg3

| 行号 | 名称 | 说明 |
|------|------|------|
| 5401-5409 | `WPABuildPairMsg2` (续) | → `RTMPToWirelessSta` |
| 5412-5500 | `WPABuildPairMsg3` (前半) | `AsicGetTxTsc` (有源码) |

### 段 56 (L5501-5600): WPABuildPairMsg3 续

| 行号 | 说明 |
|------|------|
| 5501-5541 | PTK 安装 → `WPAInstallKey` / `mlo_install_key` |
| 5542-5600 | EAPoL MSG3 + FILS pending encrypt |

### 段 57 (L5601-5700): WPABuildPairMsg3 续 + WPABuildPairMsg4

| 行号 | 名称 | 说明 |
|------|------|------|
| 5601-5609 | `WPABuildPairMsg3` (续) | → `RTMPToWirelessSta` |
| 5612-5700 | `WPABuildPairMsg4` (前半) | `WPAInstallKey`, `WifiSysUpdatePortSecur` |

### 段 58 (L5701-5800): WPABuildPairMsg4 续

| 行号 | 条件编译 | 说明 |
|------|----------|------|
| 5725-5788 | `#ifdef CONFIG_AP_SUPPORT` | MAP/WAPP/MWDS 回调 |
| 5789-5800 | - | STA 端口安全 |

### 段 59 (L5801-5900): WPABuildPairMsg4 续 + WPABuildGroupMsg1

| 行号 | 条件编译 | 说明 |
|------|----------|------|
| 5805-5842 | OWE/SAE PMKID 缓存 | `#ifdef CONFIG_OWE_SUPPORT`, `#ifdef DOT11_SAE_SUPPORT` |
| 5845-5900 | `WPABuildGroupMsg1` (前半) | `AsicGetTxTsc` |

### 段 60 (L5901-6000): WPABuildGroupMsg1 + WPABuildGroupMsg2

| 行号 | 名称 | 说明 |
|------|------|------|
| 5901-5938 | `WPABuildGroupMsg1` (续) | → `RTMPToWirelessSta` |
| 5941-6000 | `WPABuildGroupMsg2` (前半) | → `RTMPToWirelessSta` |

### 段 61 (L6001-6100): WPABuildGroupMsg2 续 + PeerPairMsg1Action

| 行号 | 说明 |
|------|------|
| 6001-6050 | MAP/MWDS/WAPP/WH 事件 |
| 6052-6100 | `PeerPairMsg1Action` (前半) |

### 段 62 (L6101-6200): PeerPairMsg1Action 续

| 行号 | 说明 |
|------|------|
| 6101-6148 | PTK 派生 (SHA384/OWE/SAE/PMF) |
| 6149-6200 | `WpaDerivePTK_KDF_*` / `WpaDerivePTK` → `WPABuildPairMsg2` |

### 段 63 (L6201-6300): PeerPairMsg1Action + PeerPairMsg2Action

| 行号 | 名称 | 说明 |
|------|------|------|
| 6201-6221 | `PeerPairMsg1Action` (续) | → `WPABuildPairMsg2` |
| 6224-6300 | `PeerPairMsg2Action` (前半) | FILS pending decrypt |

### 段 64 (L6301-6400): PeerPairMsg2Action 续

| 行号 | 条件编译 | 说明 |
|------|----------|------|
| 6301-6337 | `#ifdef OCE_FILS_SUPPORT` | FILS PTK |
| 6338-6391 | `#ifdef DOT11R_FT_SUPPORT` | FT PMK-R0/R1 + PTK |
| 6392-6400 | - | SHA384/OWE PTK |

### 段 65 (L6401-6500): PeerPairMsg2Action 续

| 行号 | 条件编译 | 说明 |
|------|----------|------|
| 6401-6467 | SAE/PMF256/Hotspot2/Default PTK 派生 | `#ifdef DOT11W_PMF_SUPPORT`, `#ifdef CONFIG_HOTSPOT_R2` |
| 6469-6500 | `#ifdef OCE_FILS_SUPPORT` | FILS skip PTK |

### 段 66 (L6501-6600): PeerPairMsg2Action 续 + PeerPairMsg3Action

| 行号 | 名称 | 说明 |
|------|------|------|
| 6501-6580 | `PeerPairMsg2Action` (续) | → `WPABuildPairMsg3` |
| 6583-6600 | `PeerPairMsg3Action` (前半) | - |

### 段 67 (L6601-6700): PeerPairMsg3Action + PeerPairMsg4Action

| 行号 | 名称 | 说明 |
|------|------|------|
| 6601-6680 | `PeerPairMsg3Action` (续) | → `WPABuildPairMsg4` |
| 6684-6700 | `PeerPairMsg4Action` (前半) | - |

### 段 68 (L6701-6800): PeerPairMsg4Action 续

| 行号 | 说明 |
|------|------|
| 6701-6765 | MIC 验证 + 状态迁移 |
| 6767-6789 | `WifiSysUpdatePortSecur` + MLO |
| 6791-6800 | WSC + PMKID 缓存 |

### 段 69 (L6801-6900): PeerPairMsg4Action 续

| 行号 | 条件编译 | 说明 |
|------|----------|------|
| 6801-6877 | `#ifdef DOT11R_FT_SUPPORT` | FT R1KH 维护 |
| 6878-6927 | `#ifdef DOT1X_SUPPORT` | PMKID 缓存 + `RTMPAddPMKIDCache` |

### 段 70 (L6901-7000): PeerPairMsg4Action 续

| 行号 | 条件编译 | 说明 |
|------|----------|------|
| 6928-6974 | SAE/OWE PMKID 缓存 | `#ifdef DOT11_SAE_SUPPORT`, `#ifdef CONFIG_OWE_SUPPORT` |
| 6975-7000 | MWDS/MAP/WAPP 回调 | `#ifdef MWDS`, `#ifdef CONFIG_MAP_SUPPORT` |

### 段 71 (L7001-7100): PeerPairMsg4Action 续

| 行号 | 条件编译 | 说明 |
|------|----------|------|
| 7001-7024 | MSCS/TWT/WH 回调 | `#ifdef MSCS_PROPRIETARY`, `#ifdef WIFI_TWT_SUPPORT` |
| 7026-7100 | WNM/BTM/MBO 事件 + PTK 日志 | `#ifdef CONFIG_HOTSPOT_R2`, `#ifdef MBO_SUPPORT` |

### 段 72 (L7101-7200): PeerPairMsg4Action + PeerGroupMsg1Action

| 行号 | 名称 | 说明 |
|------|------|------|
| 7101-7151 | `PeerPairMsg4Action` (续) | PTK 日志 + 2-way timer |
| 7153-7200 | `PeerGroupMsg1Action` (前半) | `WpaMessageSanity` |

### 段 73 (L7201-7300): PeerGroupMsg1Action + PeerGroupMsg2Action

| 行号 | 名称 | 说明 |
|------|------|------|
| 7201-7229 | `PeerGroupMsg1Action` (续) | → `WPABuildGroupMsg2` |
| 7231-7300 | `PeerGroupMsg2Action` (前半) | `WpaMessageSanity` |

### 段 74 (L7301-7400): PeerGroupMsg2Action + WpaEAPOLStartAction

| 行号 | 名称 | 说明 |
|------|------|------|
| 7301-7346 | `PeerGroupMsg2Action` (续) | MAP/MWDS/WH 事件 |
| 7349-7400 | `WpaEAPOLStartAction` (前半) | WSC 过滤 |

### 段 75 (L7401-7500): WpaEAPOLStartAction + WpaEAPOLKeyAction

| 行号 | 名称 | 说明 |
|------|------|------|
| 7401-7427 | `WpaEAPOLStartAction` (续) | → `WPABuildPairMsg1` |
| 7443-7500 | `WpaEAPOLKeyAction` (前半) | EAPOL-Key 分发入口 |

### 段 76 (L7501-7600): WpaEAPOLKeyAction 续

| 行号 | 说明 |
|------|------|
| 7501-7556 | MAC Entry 查找 + Key Descriptor 版本检查 |
| 7558-7600 | Authenticator 侧分发: PeerPairMsg1Action/PeerPairMsg3Action |

### 段 77 (L7601-7700): WpaEAPOLKeyAction + WPAStartFor4WayExec

| 行号 | 说明 |
|------|------|
| 7601-7662 | Supplicant 侧分发: PeerPairMsg2/4Action, PeerGroupMsg2Action |
| 7665-7700 | `WPAStartFor4WayExec` → `mlme_enqueue` |

### 段 78 (L7701-7800): WPAStartFor... + wpa_2way_action + WpaEAPOLRetryAction

| 行号 | 名称 | 条件编译 |
|------|------|----------|
| 7701-7708 | `WPAStartFor4WayExec` (续) | `#ifdef DOT1X_SUPPORT` |
| 7711-7748 | `wpa_2way_action` | - |
| 7751-7763 | `WPAStartFor2WayExec` | - |
| 7767-7800 | `WpaEAPOLRetryAction` (前半) | - |

### 段 79 (L7801-7900): WpaEAPOLRetryAction + WPAHandshakeMsgRetryExec

| 行号 | 说明 |
|------|------|
| 7801-7864 | 4-way/2-way 重试逻辑 |
| 7867-7879 | `WPAHandshakeMsgRetryExec` |
| 7882-7900 | `group_key_install` (前半) | `#ifdef DOT11W_PMF_SUPPORT` |

### 段 80 (L7901-8033): group_key_install + set_wpa3_test + set_transition_disable

| 行号 | 名称 | 有源码调用 |
|------|------|----------|
| 7901-7937 | `group_key_install` (续) | `WPAInstallKey` → `HW_ADDREMOVE_KEYTABLE` |
| 7954-7996 | `set_wpa3_test` | 调试接口 |
| 7998-8033 | `set_transition_disable` | 调试接口 |

---

## 3. 条件编译分支全景

| 条件宏 | 出现位置（行号） | 功能 |
|--------|----------------|------|
| `#ifndef RT_CFG80211_SUPPORT` | 91-176, 920-1324, 1589-1643, 3028-3275, 3327-3392, 3493-3550, 7665-7880, 7421-7422, 7829-7831 | 闭源 WPA 状态机、PRF、PTK/GTK 派生、MIC 计算、重试定时器 |
| `#ifdef RT_CFG80211_SUPPORT` | 867-889 | cfg80211 IEs 校验 |
| `#ifdef SOFT_ENCRYPT` | 364-443, 446-501, 503-556 | 软件加解密 |
| `#ifdef SW_CONNECT_SUPPORT` | 364-443, 503-556 | 软件连接支持 |
| `#ifdef APCLI_CFG80211_SUPPORT` | 558-594 | APCLI IE 解析 |
| `#ifdef OCE_FILS_SUPPORT` | 72-75, 180-199, 1925-1937, 2606-2616, 3974-3977, 4083-4086, 4950-4954, 5511-5521, 5552-5588, 6293-6306, 6317-6337, 6469-6525, 6902-6907 | FILS AKM / KEK/ KCK 长度 / AEAD 加解密 |
| `#ifdef DOT11W_PMF_SUPPORT` | 807-828, 1877-1909, 1953-1982, 2110-2115, 2225-2237, 2348-2359, 2559-2572, 2893-2907, 3008-3017, 3837-3847, 3894-3899, 4114-4116, 4712-4721, 4823-4844, 5255-5326, 6178-6192, 6430-6440, 7538-7544, 7903-7920 | PMF / IGTK / BIGTK |
| `#ifdef DOT11R_FT_SUPPORT` | 1899-1907, 1914-1923, 1972-1980, 1987-1996, 2031-2043, 2067-2075, 2144-2177, 2293-2296, 2549-2558, 2666-2669, 3748-3754, 3779-3793, 3911-3928, 4331-4336, 4420-4500, 6238-6246, 6338-6391, 6559-6570, 6804-6877 | 802.11r FT |
| `#ifdef DOT11_SAE_SUPPORT` | 2017-2044, 2178-2193, 5287-5305, 5832-5839, 6166-6176, 6418-6428, 6928-6935 | SAE |
| `#ifdef DPP_SUPPORT` | 2046-2050, 2195-2210, 3368-3374, 4099-4101, 4320-4323, 4506-4514, 4998-5003, 5257-5259, 6799-6803 | DPP |
| `#ifdef CONFIG_OWE_SUPPORT` | 5306-5313, 5806-5829, 6936-6974 | OWE |
| `#if defined(DOT11_SUITEB_SUPPORT)` | 2052-2066 | SuiteB |
| `#ifdef HOSTAPD_SUITEB_SUPPORT` | 2052 | SuiteB (hostapd) |
| `#ifdef DOT11_EHT_BE` | 3587-3618, 3710-3737, 3875-3909, 4230-4234, 4349-4362, 4580-4598, 4754-4804, 4846-4850, 5360-5362, 5536-5541, 5684-5689, 5880-5883, 6111-6114, 6776-6780, 6911-6914, 6946-6949, 6985-6997, 7299-7304, 7310-7312, 7681-7684 | Wi-Fi 7 MLO / EHT |
| `#ifdef CONFIG_HOTSPOT_R2` | 86-89, 4324-4327, 4515-4532 | Hotspot 2.0 R2 |
| `#ifdef CONFIG_HOTSPOT_R3` | 83-85, 1938-1945, 2136-2142, 2625-2632, 4122-4125 | Hotspot 2.0 R3 (OSEN) |
| `#if defined(CONFIG_HOTSPOT)` | 3823-3831, 5485-5500 | Hotspot 唯一 GTK |
| `#ifdef CONFIG_STA_SUPPORT` | 387-389, 456-460, 469-476, 1397-1415, 2271-2279, 4806-4865, 5625-5627, 5740-5785, 5789-5797, 5805-5829, 7507-7510 | STA 模式 |
| `#ifdef CONFIG_AP_SUPPORT` | 1416-1422, 1538-1547, 1724-1729, 2262-2269, 5161-5172, 5185-5197, 5220-5327, 5701-5788, 5992-6047, 6239-6245, 6339-6389, 6559-6570, 6791-6927, 7046-7062, 7501-7506, 7608-7619, 7974-7991, 8002-8030 | AP 模式 |
| `#ifdef CONFIG_AP_SUPPORT` + `IF_DEV_CONFIG_OPMODE_ON_AP` | 多处 | AP 模式运行时 |
| `#ifdef BCN_PROTECTION_SUPPORT` | 3848-3853, 3901-3907, 5466-5482, 5886-5902, 7921-7934, 7975-7991 | Beacon 保护 |
| `#ifdef MAP_R2` | 1446-1449, 7820-7827 | MAP R2 |
| `#ifdef MAP_R3` | 3714-3716, 3856-3861, 4633-4657, 5114-5126, 6072-6081, 6120-6129, 6205-6214, 6547-6556, 6662-6677, 7136-7149 | MAP R3 |
| `#ifdef CONFIG_MAP_SUPPORT` | 5114-5126, 5743-5769, 6004-6026, 6072-6081, 6120-6129 | MAP 通用 |
| `#ifdef WAPP_SUPPORT` | 5743, 5769-5772, 5996-6012, 6094-6100, 6994-6999, 7309-7314 | WAPP 事件 |
| `#ifdef MWDS` | 5751-5753, 6013-6015, 6978, 7294-7295 | MWDS |
| `#ifdef A4_CONN` | 5757-5766, 5996-6027, 6982-6991, 7296-7306 | A4 连接 |
| `#ifdef WH_EVENT_NOTIFIER` | 5776-5784, 6029-6044, 7013-7020, 7319-7330 | WH 事件 |
| `#ifdef WIFI_DIAG` | 1434-1437, 6529-6533, 6739-6743, 7184-7188, 7266-7270 | 诊断 |
| `#ifdef CONN_FAIL_EVENT` | 1438-1445, 6534-6541, 6744-6751, 7189-7196, 7271-7278 | 连接失败事件 |
| `#ifdef WSC_AP_SUPPORT` | 5185-5197, 6791-6796, 7376-7392 | WSC |
| `#ifdef IDS_SUPPORT` | 1540-1545 | IDS 入侵检测 |
| `#ifdef MASK_PARTIAL_MACADDR` | 7080-7084 | 敏感日志掩码 |
| `#ifdef CFG_RSNO_SUPPORT` | 2428-2430, 2481-2485, 2500-2502, 2639-2641, 2648-2651, 2689-2691, 2702-2704 | RSN 覆盖 |
| `#ifdef MSCS_PROPRIETARY` | 7001-7008 | MSCS |
| `#ifdef WIFI_TWT_SUPPORT` | 7021-7023 | TWT |
| `#ifdef MBO_SUPPORT` | 7064-7067 | MBO |
| `#ifdef IAPP_SUPPORT` | 6848-6863 | IAPP |
| `#ifdef RADIUS_ACCOUNTING_SUPPORT` | 6767-6775 | RADIUS 记账 |
| `#ifdef APCLI_SUPPORT` | 4681-4710, 5995-6047 | APCLI |
| `#ifdef APCLI_AUTO_CONNECT_SUPPORT` | 5729-5738 | APCLI 自动连接 |
| `#ifdef FAST_EAPOL_WAR` | 7571-7573 | EAPOL 快速路径 WAR |
| `#ifdef MAC_REPEATER_SUPPORT` | 1341-1343, 6639-6650, 7212-7223, 7484-7496 | MAC 中继器 |
| `#ifdef HDR_TRANS_RX_SUPPORT` | 1705-1712 | 头部转换 RX |

---

## 4. 有源码汇总表

所有标"闭源"的函数均位于 SDK 闭源 `.o` / 硬件寄存器操作中，此文件无法看到实现。

| 函数名 | 调用位置 (cmm_wpa.c) | 所属子系统 | 走向 |
|--------|---------------------|-----------|------|
| `RT_HMAC_SHA1` | L958, L1608, L1614, L3356, L4984, L6909 | HMAC/SHA1 库 | 有源码 `.o` |
| `RT_HMAC_MD5` | L3359, L4980 | HMAC/MD5 库 | 有源码 `.o` |
| `RT_HMAC_SHA256` | L1036, L3366, L4997, L5002, L6905 | HMAC/SHA256 库 | 有源码 `.o` |
| `RT_HMAC_SHA384` | L1037, L3361, L3379, L4989, L5007 | HMAC/SHA384 库 | 有源码 `.o` |
| `RT_HMAC_SHA512` | L1039 | HMAC/SHA512 库 | 有源码 `.o` |
| `RT_HMAC_SHA256_VECTOR` | L1181, L1206 | HMAC 向量模式 | 有源码 `.o` |
| `RT_HMAC_SHA384_VECTOR` | L1183, L1208 | HMAC 向量模式 | 有源码 `.o` |
| `RT_HMAC_SHA512_VECTOR` | L1185, L1210 | HMAC 向量模式 | 有源码 `.o` |
| `AES_CMAC` | L3385, L4992, L5016 | AES CMAC | 有源码 `.o` |
| `AES_Key_Wrap` | L4040 | AES Key Wrap (RFC3394) | 有源码 `.o` |
| `AES_Key_Unwrap` | L5072 | AES Key Unwrap | 有源码 `.o` |
| `HW_ADDREMOVE_KEYTABLE` | L3323 | 硬件密钥表 | 闭源 `HW_*` (驱动->固件) |
| `AsicGetTxTsc` | L5472, L5892 | 硬件 TSC 读取 | 闭源 HW |
| `send_data_pkt` | L1380 | 数据包发送 | 有源码 |
| `mac_entry_delete` | L1461 | MAC 表项删除 | 有源码 |
| `RTMPSoftDecryptWEP` | L398 | WEP 软解密 | 有源码 `.o` |
| `RTMPSoftDecryptTKIP` | L410 | TKIP 软解密 | 有源码 `.o` |
| `RTMPSoftDecryptCCMP` | L426 | CCMP 软解密 | 有源码 `.o` |
| `RTMPSoftEncryptWEP` | L538 | WEP 软加密 | 有源码 `.o` |
| `RTMPSoftEncryptCCMP` | L547 | CCMP 软加密 | 有源码 `.o` |
| `RTMPTkipCompareMICValue` | L1716 | TKIP MIC 比较 | 有源码 `.o` |
| `StateMachineInit` | L140 | 状态机初始化 | 闭源宏/函数 |
| `StateMachineSetAction` | L141-147 | 状态机动作注册 | 闭源宏/函数 |
| `build_oci_common_field` | L3563 | OCI 字段构建 | 有源码 `.o` |
| `parse_oci_common_field` | L3584 | OCI 字段解析 | 有源码 `.o` |
| `PMF_MakeRsnIeGMgmtCipher` | L2351 | PMF 管理密码 | 闭源 (同文件 extern?) |
| `PMF_RsnCapableValidation` | L3010 | PMF RSN Cap | 有源码 |
| `PMF_InsertIGTKKDE` | L3844 | IGTK KDE 插入 | 有源码 |
| `PMF_ExtractIGTKKDE` | L4716 | IGTK KDE 提取 | 有源码 |
| `FT_*` 系列 | L3788, L3922-3926, L6356-6386 | 802.11r FT | 有源码 `.o` |
| `WifiSysUpdatePortSecur` | L5695, L6782 | 端口安全更新 | 闭源 (HW/FW) |
| `RTMPAddPMKIDCache` | L6814, L6916 | PMKID 缓存 | 有源码 |
| `MlmeEnqueueWithWdev` | L7586, L7694, L7760, L7876 | MLME 队列入队 | 有源码 |
| `MlmeAllocateMemory` | L1401 | MLME 内存分配 | 有源码 |
| `MiniportMMRequest` | L1429-1431 | MM 请求发送 | 有源码 |
| `AsicGetTxTsc` | L5472, L5892 | TX TSC 读取 | 闭源 HW |
| `build_rsnxe_ie` | L3866 | RSNXE IE | 有源码 |
| `parse_rsnxe_ie` | L4641 | RSNXE 解析 | 有源码 |
| `mlo_*` 系列 | L4848, L5538, L5686, L6777, L6985 | MLO 安装 | 有源码 `.o` |
| `map_a4_*` 系列 | L5760-5764, L6020-6023, L6985-6989 | MAP A4 连接 | 有源码 `.o` |
| `wapp_send_*` 系列 | L5745, L5771, L6009, L6998 | WAPP 消息 | 有源码 `.o` |
| `sae_*` 系列 | L5299, L5836, L6932 | SAE 内部 | 有源码 `.o` |
| `DOT1X_InternalCmdAction` | L5583, L6501, L6773 | 802.1x 内部命令 | 有源码 |
| `TKIP_GTK_KEY_WRAP` | L4044 | TKIP GTK 包装 | 有源码 |
| `TKIP_GTK_KEY_UNWRAP` | L5078 | TKIP GTK 解包 | 有源码 |

---

## 5. 调用链图

### 5.1 4-way Handshake (AP 侧)

```
WpaEAPOLKeyAction                         [L7443]  ← 入口分发
├── (Authenticator 判断)
│   ├── KeyAck=1, KeyMic=0 → PeerPairMsg1Action   [L7590]
│   │   └── WpaMessageSanity                       [L6106]
│   │   ├── GenRandom → PRF → RT_HMAC_SHA1          [L6114]
│   │   ├── PTK Derive
│   │   │   ├── WpaDerivePTK_KDF_384               [L6142] → KDF_384 → kdf_cmm → RT_HMAC_SHA384
│   │   │   ├── WpaDerivePTK_KDF_256_w_pmk_len     [L6156] → KDF_256 → kdf_cmm → RT_HMAC_SHA256
│   │   │   ├── WpaDerivePTK_KDF_256               [L6169] → KDF_256
│   │   │   └── WpaDerivePTK (PRF)                  [L6195] → PRF → RT_HMAC_SHA1
│   │   └── WPABuildPairMsg2                       [L6219]
│   │       └── WPAConstructEapolMsg               [L5381]
│   │           └── WPAConstructEapolKeyData        [L4248]
│   │               └── build_eapol_key_data_element [L3990]
│   │                   └── WPAInsertRSNIE / insert_oci_kde / ...
│   │       └── RTMPToWirelessSta → send_data_pkt   [L5403]
│   │
│   ├── KeyAck=1, KeyMic=1, Secure=0, PAIRWISE
│   │   → PeerPairMsg3Action                        [L7592]
│   │   └── WpaMessageSanity                        [L6625]
│   │   └── WPABuildPairMsg4                        [L6661]
│   │       └── WPAInstallKey → HW_ADDREMOVE_KEYTABLE [L5694]
│   │       └── WifiSysUpdatePortSecur               [L5695]
│   │
│   └── KeyAck=1, Secure=1, PAIRWISE
│       → PeerPairMsg3Action                        [L7602]
│
├── (Supplicant 判断)
│   ├── KeyMic=1, Secure=0, PAIRWISE, key_data>0
│   │   → PeerPairMsg2Action                        [L7648]
│   │   └── WpaMessageSanity                         [L6528]
│   │   └── WPABuildPairMsg3                         [L6578]
│   │       └── AsicGetTxTsc                         [L5472]  ← **闭源 HW**
│   │       └── WPAInstallKey                       [L5541] → HW_ADDREMOVE_KEYTABLE
│   │       └── WPAConstructEapolMsg → ...           [L5545]
│   │       └── RTMPToWirelessSta                   [L5602]
│   │
│   └── KeyMic=1, Secure=0, PAIRWISE, key_data=0
│       → PeerPairMsg4Action                        [L7646]
│       └── WpaMessageSanity                         [L6737]
│       └── WPAInstallKey                           [L5694]
│       └── WifiSysUpdatePortSecur                   [L6782]
│
└── (Group Key)
    └── Secure=1, GROUP → PeerGroupMsg1Action       [L7604]
    └── Secure=1, GROUP + MIC → PeerGroupMsg2Action  [L7656]
```

### 5.2 RSN IE 构建链

```
WPAMakeRSNIE                                    [L2246]
├── WPAMakeRsnIeCipher (Cipher OUI)             [L2313]
│   └── OUI_WPA_* / OUI_WPA2_*_CIPHER_*          (本地常量)
├── WPAMakeRsnIeAKM (AKM OUI)                   [L2322]
│   └── OUI_WPA2_AKM_* / DPP_OUI / OUI_OSEN_AKM  (本地常量)
│   └── 涉及 #ifdef: DOT11W_PMF / DOT11R_FT / OCE_FILS / CONFIG_HOTSPOT_R3
│       / DOT11_SAE_SUPPORT / DPP_SUPPORT / DOT11_SUITEB_SUPPORT
├── WPAMakeRsnIeCap (Capabilities)               [L2331]
│   └── 涉及 #ifdef: DOT11W_PMF_PMF、DISABLE_HOSTAPD_BEACON
├── WPAInsertRsnIePMKID                          [L2340]
│   └── 涉及 #ifdef: CONFIG_HOTSPOT_R3 / DOT11R_FT / DOT11_SAE / DPP / DOT11W_PMF
└── PMF_MakeRsnIeGMgmtCipher                     [L2351]  ← **有源码**
```

### 5.3 Key Derivation 核心链

```
PRF (SHA1-based)                                [L921]
  → RT_HMAC_SHA1                                 ← **有源码**

kdf_cmm (KDF-SHA256/384/512)                     [L982]
  → get_mic_len_by_alg                           [L967]
  → RT_HMAC_SHA256 / RT_HMAC_SHA384 / RT_HMAC_SHA512  ← **有源码**

KDF_256 / KDF_384 / KDF_512                      [L1079-1151]
  → kdf_cmm

hkdf_expand_cmm                                  [L1153]
  → get_mic_len_by_alg
  → RT_HMAC_SHA*_VECTOR                           ← **有源码**

HKDF_expand_sha256/384/512                       [L1218-1246]
  → hkdf_expand_cmm

WPACalculateMIC                                  [L3327]
  → RT_HMAC_SHA1 / RT_HMAC_MD5 / RT_HMAC_SHA256
    / RT_HMAC_SHA384 / AES_CMAC                   ← **有源码**
```

### 5.4 EAPOL Key Data 加解密

```
WPAConstructEapolKeyData                         [L3946]
  └── AES_Key_Wrap / TKIP_GTK_KEY_WRAP           ← **有源码**

WpaMessageSanity (解密侧)                         [L4870]
  └── AES_Key_Unwrap / TKIP_GTK_KEY_UNWRAP       ← **有源码**
  └── WPAParseEapolKeyData                        [L5102]
      ├── get_ie_ptr_from_key_data               [L4608]
      ├── RTMPCheckRSNIE                         [L4613]
      ├── parse_oci_kde → parse_oci_common_field ← **有源码**
      ├── PMF_ExtractIGTKKDE                     ← **有源码**
      ├── mlo_parse_*                            ← **有源码**
      └── WPAInstallKey → HW_ADDREMOVE_KEYTABLE   ← **有源码**
```

---

## 6. 关键数据流

### 6.1 PSK 认证数据流

```
SetWPAPSKKey → PMK
    ↓
WPABuildPairMsg1 → ANonce (GenRandom → PRF)
    ↓                                   (Supplicant 生成 SNonce)
PeerPairMsg1Action → PTK Derive
    ↓
WPABuildPairMsg2 → SNonce + MIC
    ↓
PeerPairMsg2Action → PTK Derive → MIC Verify → WPABuildPairMsg3
    ↓
PeerPairMsg3Action → GTK Install → WPABuildPairMsg4
    ↓
PeerPairMsg4Action → Port Secured
```

### 6.2 有源码统计

| 边界类别 | 调次数 | 代表性函数 |
|---------|--------|-----------|
| HMAC/SHA 系列 | ~30 次 | `RT_HMAC_SHA1/256/384/512` |
| AES 系列 | ~8 次 | `AES_CMAC`, `AES_Key_Wrap/Unwrap` |
| 硬件密钥操作 | ~6 次 | `HW_ADDREMOVE_KEYTABLE` |
| 硬件 TSC | ~2 次 | `AsicGetTxTsc` |
| 数据路径 | ~8 次 | `send_data_pkt`, `MiniportMMRequest` |
| FT/SAE/PMF 辅助 | ~15 次 | `FT_*`, `PMF_*`, `sae_*` |
| MLO/MAP/WAPP | ~12 次 | `mlo_install_key`, `map_a4_*`, `wapp_send_*` |

---

*追溯完成时间: 2026-07-11*
*读取分段: 80 段 × ~100 行/段 + 1 段 33 行*
*中间报告: 27 次 (每 ~300 行)*
