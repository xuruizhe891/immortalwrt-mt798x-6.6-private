# 安全模块全链追溯报告

**追溯时间**: 2026-07-11
**源路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/security/`
**目标文件**: cmm_sec.c (2181行) / cmm_aes.c (1230行) / crypt_aes.c (2157行)
**输出**: `tmp/ai-sessions/追溯库/20260711v2/security-cmm_sec-全链追溯.md`

---

## 1. 逐行阅读进度报告

### 1.1 cmm_sec.c (2181行)

| 区间 | 行范围 | 核心内容 | 已完成 |
|------|--------|----------|--------|
| 1-100 | 1-100 | 版权、`auth_map[]`、`encryptype_map[]`、`Set_SecDefaultKeyID` 开头 | ✓ |
| 100-200 | 101-200 | `Set_SecDefaultKeyID` 完成、`Set_SecWEPKey`、`Set_SecWPAPSK`（PMKID清理） | ✓ |
| 200-300 | 201-300 | `Set_SecWPAPSK`（APCLI/WSC）、`SetWdevAuthMode`(OPEN~WPA3PSK) | ✓ |
| 300-400 | 301-400 | `SetWdevAuthMode`(SAE/DPP/MAP_R6/HOTSPOT_R3 条件编译分支) | ✓ |
| 400-500 | 401-500 | `SetWdevEncrypMode`、NL80211封装、`Set_SecAuthMode/EncrypType_Proc` | ✓ |
| 500-600 | 501-600 | `Set_SecWPAPSK_Proc`、`Set_SecWEPKey_Proc` | ✓ |
| 600-700 | 601-700 | `Set_SecKey1-4_Proc`、`GetAuthModeStr` | ✓ |
| 700-800 | 701-800 | `GetAuthModeStr`(WPA3-192/OWE/SAE/DPP)、`GetEncryModeStr`、`SecAuthModeOldToNew` | ✓ |
| 800-900 | 801-900 | `SecAuthModeOldToNew` 完成、`SecEncryModeOldToNew`、`SecAuthModeNewToOld` | ✓ |
| 900-1000 | 901-1000 | `SecEncryModeNewToOld`、`SecHWCipherSuitMapping`、`ParseWebKey` | ✓ |
| 1000-1100 | 1001-1100 | `Dot1xIoctlQueryRadiusConf`（RADIUS配置查询） | ✓ |
| 1100-1200 | 1101-1200 | Dot1x 配置完成、`Dot1xIoctlRadiusData` | ✓ |
| 1200-1300 | 1201-1300 | `Dot1xIoctlAddWPAKey`（PMK/WEP key写入、ASIC下发） | ✓ |
| 1300-1400 | 1301-1400 | `Dot1xIoctlAddWPAKey` 完成、`Dot1xIoctlStaticWepCopy` | ✓ |
| 1400-1500 | 1401-1500 | StaticWepCopy 完成、`Set_ApCli_Trans_Disable_Proc`、`str_to_bin`、`sae_pwd_id_deinit` | ✓ |
| 1500-1600 | 1501-1600 | `fill_wtbl_key_info_struc`、`fill_uni_cmd_wtbl_key_info_struc_v2`(BIGTK) | ✓ |
| 1600-1700 | 1601-1700 | BIGTK/IGTK/PTK/GTK 硬件命令填充(wtbl) | ✓ |
| 1700-1800 | 1701-1800 | `fill_wtbl_key_info_struc_v2`(WEP/TKIP/CCMP/GCMP) | ✓ |
| 1800-1900 | 1801-1900 | `process_pmkid`、`store_pmkid_cache_in_sec_config` | ✓ |
| 1900-2000 | 1901-2000 | `is_pmkid_cache_in_sec_config`、`build_rsnxe_ie`、`parse_rsnxe_ie`(SAE H2E/PK) | ✓ |
| 2000-2100 | 2001-2100 | `build_oci_common_field`、`build_oci_ie`、`parse_oci_common_field`(OCV校验) | ✓ |
| 2100-2181 | 2101-2181 | `parse_oci_ie`、`sec_update_entry_rsn_ie`(RSNO覆盖) | ✓ |

### 1.2 cmm_aes.c (1230行)

| 区间 | 行范围 | 核心内容 | 已完成 |
|------|--------|----------|--------|
| 1-100 | 1-100 | 版权、`#if SOFT_ENCRYPT || SW_CONNECT_SUPPORT`、SboxTable[256]、`xor_32`/`xor_128`/`RTMPCkipSbox`/`next_key` 开头 | ✓ |
| 100-200 | 101-200 | `next_key` 完成、`byte_sub`、`bitwise_xor`、`shift_row`、`mix_column` 开头 | ✓ |
| 200-300 | 201-300 | `mix_column` 完成、`construct_mic_header1`、`construct_mic_header2`、`construct_mic_iv` 开头 | ✓ |
| 300-400 | 301-400 | `construct_mic_iv`(CONSISTENT_PN_ORDER分支)、`aes128k128d`(11轮AES)、`construct_ctr_preload` | ✓ |
| 400-500 | 401-500 | `RTMPSoftDecryptAES`（CCMP解密：CTR模式） | ✓ |
| 500-600 | 501-600 | `RTMPSoftDecryptAES` 完成（MIC验证） | ✓ |
| 600-700 | 601-700 | `RTMPConstructCCMPAAD`、`RTMPConstructCCMPNonce` | ✓ |
| 700-800 | 701-800 | CCMP Nonce 完成(含 DOT11W_PMF_SUPPORT)、`RTMPConstructCCMPHdr`、`RTMPSoftEncryptCCMP` 开头 | ✓ |
| 800-900 | 801-900 | `RTMPSoftEncryptCCMP` 完成、`RTMPSoftDecryptCCMP` 开头 | ✓ |
| 900-1000 | 901-1000 | `RTMPSoftDecryptCCMP` 完成、`ccmp_pn2hdr`/`ccmp_hdr2pn`/`ccmp_init_iv_and_aad`(CONFIG_LINUX_CRYPTO分支) | ✓ |
| 1000-1100 | 1001-1100 | `ccmp_encrypt`/`ccmp_decrypt`(Linux crypto API封装) | ✓ |
| 1100-1200 | 1101-1200 | `CCMP_test_vector`(AAD/NONCE/CCMP_HDR/CCM_Encrypt验证) | ✓ |
| 1200-1230 | 1201-1230 | CCMP test vector 完成、`#endif SOFT_ENCRYPT || SW_CONNECT_SUPPORT` | ✓ |

### 1.3 crypt_aes.c (2157行)

| 区间 | 行范围 | 核心内容 | 已完成 |
|------|--------|----------|--------|
| 1-100 | 1-100 | 版权(FIPS 197/RFC 3394/3601/4493)、`aes_rcon[]`、`aes_sbox_enc[]`/`aes_sbox_dec[]`、`aes_mul_2[]` | ✓ |
| 100-200 | 101-200 | `aes_mul_2`完成、`aes_mul_{3,9,b}` | ✓ |
| 200-300 | 201-300 | `aes_mul_{d,e}`、Const_Zero/Rb(CMAC用)、`RT_AES_KeyExpansion` 开头 | ✓ |
| 300-400 | 301-400 | `RT_AES_KeyExpansion` 完成、`RT_AES_Encrypt`(参数检查、内存分配) | ✓ |
| 400-500 | 401-500 | `RT_AES_Encrypt` 完成(SubBytes/ShiftRows/MixColumns/AddRoundKey) | ✓ |
| 500-600 | 501-600 | `RT_AES_Decrypt`（逆变换：InvShiftRows/InvSubBytes/InvMixColumns/AddRoundKey） | ✓ |
| 600-700 | 601-700 | `RT_AES_Decrypt` 完成 | ✓ |
| 700-800 | 701-800 | `AES_CCM_MAC`(AAD格式化、CBC-MAC计算) | ✓ |
| 800-900 | 801-900 | `AES_CCM_MAC` 完成、`AES_CCM_Encrypt`(参数检查) | ✓ |
| 900-1000 | 901-1000 | `AES_CCM_Encrypt` 完成(CTR加密+CBC-MAC)、`AES_CCM_Decrypt` 开头 | ✓ |
| 1000-1100 | 1001-1100 | `AES_CCM_Decrypt` 完成(MIC比对验证) | ✓ |
| 1100-1200 | 1101-1200 | `AES_CMAC_GenerateSubKey`(RFC 4493) | ✓ |
| 1200-1300 | 1201-1300 | `AES_CMAC` 完成、`xor_block`/`len32_str_to_val`/`val_to_len32_str`/`shift_right_block` | ✓ |
| 1300-1400 | 1301-1400 | `gf_mult`(GF(2^128)乘法)、`ghash`(GCM认证) | ✓ |
| 1400-1500 | 1401-1500 | `aes_gctr`(GCM CTR模式)、`AES_GMAC` | ✓ |
| 1500-1600 | 1501-1600 | GMAC完成、`AES_CBC_Encrypt`(RFC 3602/NIST 800-38A) | ✓ |
| 1600-1700 | 1601-1700 | `AES_CBC_Encrypt` 完成、`AES_CBC_Decrypt` | ✓ |
| 1700-1800 | 1701-1800 | `AES_CBC_Decrypt` 完成、`AES_Key_Wrap`(RFC 3394) | ✓ |
| 1800-1900 | 1801-1900 | `AES_Key_Wrap` 完成、`AES_Key_Unwrap` | ✓ |
| 1900-2000 | 1901-2000 | `AES_Key_Unwrap` 完成、`dbl`/`xor`/`xorend`/`pad_block`、`aes_ctr_encrypt` | ✓ |
| 2000-2100 | 2001-2100 | `aes_s2v`(SIV模式)、`aes_siv_encrypt` | ✓ |
| 2100-2157 | 2101-2157 | `aes_siv_decrypt` | ✓ |

---

## 2. 条件编译全分支分析

### 2.1 cmm_sec.c 条件编译分支汇总

| 条件宏 | 行号 | 功能 |
|--------|------|------|
| `RT_CFG80211_SUPPORT` | 28~254 | 802.11 nl80211 vendor attribute 支持（auth_map, encryptype_map, SetWdevAuthModeByNlAttr 等） |
| `CONFIG_STA_SUPPORT` + `APCLI_SUPPORT` | 185~214 | AP Client 模式的 PSK 变更时清理 PMKID 缓存 |
| `DOT11_SAE_SUPPORT` \|\| `CONFIG_OWE_SUPPORT` | 208~211 | SAE/OWE 的 PMKID 缓存删除 |
| `CONFIG_AP_SUPPORT` + `WSC_AP_SUPPORT` | 223~251 | WSC(Wi-Fi Simple Config)的 WPA PSK 同步 |
| `DOT11_SUITEB_SUPPORT` | 293~296 | Suite B 192-bit 模式 |
| `DOT11_SAE_SUPPORT` \|\| `SUPP_SAE_SUPPORT` | 297~310 | SAE(SIMultaneous Authentication of Equals) 分支，含 WPA3PSK/MIX/EXT |
| `MAP_R6` | 350~376 | Multi-AP R6 扩展（SAE-EXT + DPP 组合认证） |
| `CONFIG_HOTSPOT_R3` | 264~266, 379~385 | Hotspot 2.0 R3（OSEN） |
| `OCE_FILS_SUPPORT` | 329~337 | FILS(Fast Initial Link Setup) SHA256/SHA384 |
| `#if defined(DOT1X_SUPPORT) && !defined(RT_CFG80211_SUPPORT)` | 995~1420 | 802.1X 后台进程接口（RADIUS 配置、WPA key 写入、静态 WEP 复制） |
| `RADIUS_ACCOUNTING_SUPPORT` | 1063~1107 | RADIUS 计费信息 |
| `RADIUS_MAC_ACL_SUPPORT` | 1147~1152 | RADIUS MAC ACL |
| `DOT11R_FT_SUPPORT` | 1239~1244 | 802.11r Fast Transition PMK 偏移 |
| `OCE_FILS_SUPPORT` + `IS_AKM_FILS` | 1250~1253, 1385~1391 | FILS PMK SHA384 |
| `APCLI_SUPPORT` | 1423~1457 | AP Client Transition Disable |
| `(DOT11_SAE_SUPPORT \|\| SUPP_SAE_SUPPORT) && !RT_CFG80211_SUPPORT` | 1459~1514 | SAE password identifier 管理 |
| `WIFI_UNIFIED_COMMAND` | 1585~1732 | 统一命令接口(wtbl key info v2) |
| `SOFT_BIP_GMAC` | 1605~1608, 1644~1650 | 软件 BIP-GMAC 回退 |
| `CONFIG_AP_SUPPORT` | 1010~1419 | AP 模式 Dot1x 封装 |
| `CFG_RSNO_SUPPORT` | 2154~2160 | RSNE override(RSNO) |
| `RT_CFG80211_SUPPORT` (for GetAuthModeStr) | 451~475 | NL80211 枚举到字符串转换 |

### 2.2 cmm_aes.c 条件编译分支汇总

| 条件宏 | 行号 | 功能 |
|--------|------|------|
| `SOFT_ENCRYPT \|\| SW_CONNECT_SUPPORT` | 27~1229 | 整个文件的编译保护（软件AES加密） |
| `CONSISTENT_PN_ORDER` | 327, 404 | PN 字节序选择 |
| `CFG_BIG_ENDIAN` | 450~452, 588~590, 788~790, 838~839, 873~874, 946~948 | 大端帧格式转换 |
| `DOT11W_PMF_SUPPORT` | 708~717 | 管理帧保护(PMF)的 Nonce Flags 设置 |
| `SW_CONNECT_SUPPORT` + `CONFIG_LINUX_CRYPTO` | 952~1091 | Linux Crypto API 封装（ccmp_encrypt/ccmp_decrypt） |

### 2.3 crypt_aes.c 条件编译分支汇总

| 条件宏 | 行号 | 功能 |
|--------|------|------|
| 无条件编译分支 | 全部 | 纯软件 AES 算法实现，所有代码在所有配置下编译 |

> `crypt_aes.c` 不包含任何 `#ifdef` 条件编译。它作为 AES 算法的完整软件实现，全部代码在所有配置中均被编译。

---

## 3. 调用链分析

### 3.1 上层入口 → 安全配置管理 (cmm_sec.c)

```
用户空间 ioctl/procfs
    ↓
Set_SecAuthMode_Proc()          [477]   → SetWdevAuthMode()          [257]
Set_SecEncrypType_Proc()         [494]   → SetWdevEncrypMode()        [401]
Set_SecWPAPSK_Proc()             [539]   → os_move_mem(PSK) + WSC sync
Set_SecWEPKey_Proc()             [642]   → ParseWebKey()              [946]
Set_SecDefaultKeyID_Proc()       [511]   → Set_SecDefaultKeyID()      [96]
Dot1xIoctlAddWPAKey()            [1203]  → HW_ADDREMOVE_KEYTABLE + WifiSysUpdatePortSecur
Dot1xIoctlQueryRadiusConf()      [1011]  → copy_to_user(DOT1X_CMM_CONF)
Dot1xIoctlRadiusData()           [1163]  → WpaSend()
Dot1xIoctlStaticWepCopy()        [1354]  → WifiSysUpdatePortSecur()
```

### 3.2 安全配置 → 硬件卸载 (cmm_sec.c → 有源码)

```
struct _SECURITY_CONFIG (pSecConfig)
    ↓
fill_wtbl_key_info_struc()              [1516]  → CMD_WTBL_SECURITY_KEY_T
fill_wtbl_key_info_struc_v2()           [1734]  → CMD_WTBL_SECURITY_KEY_V2_T
fill_uni_cmd_wtbl_security_key_struc_v2()[1585]  → P_CMD_WTBL_SECURITY_KEY_V2_T
    ↓
HW_ADDREMOVE_KEYTABLE(pAd, &Info)       ———→ 【有源码：ASIC 驱动层】
WifiSysUpdatePortSecur(pAd, pEntry, &Info) ———→ 【有源码：WiFi 子系统】
```

**关键数据结构（硬件接口边界）：**
- `ASIC_SEC_INFO` → `CMD_WTBL_SECURITY_KEY_T` / `CMD_WTBL_SECURITY_KEY_V2_T` / `UNI_CMD_WTBL_SEC_CIPHER_GENERAL_T`
- 密码套件映射: `CIPHER_SUIT_*` → `SEC_CIPHER_ID_*`
- 操作类型: `SEC_ASIC_ADD_GROUP_KEY` / `SEC_ASIC_ADD_PAIRWISE_KEY` / `SEC_ASIC_KEY_REMOVE`

### 3.3 软件 AES 加密路径 (cmm_aes.c → crypt_aes.c)

```
RTMPSoftDecryptAES()  [419]  ← 旧版 CCMP 软件解密
    → construct_ctr_preload()  [379]
    → aes128k128d()            [347]  ← cmm_aes.c 内联 AES 实现
    → construct_mic_iv()       [303]
    → construct_mic_header1()  [228]
    → construct_mic_header2()  [257]
    → bitwise_xor() / xor_128()
    
RTMPSoftEncryptCCMP()  [772]  → AES_CCM_Encrypt() [crypt_aes.c:862]
    → RTMPConstructCCMPAAD()  [611]
    → RTMPConstructCCMPNonce()[684]
    → AES_CCM_Encrypt()
        → AES_CCM_MAC()        [716]
            → RT_AES_Encrypt() [351]
        → RT_AES_Encrypt() (CTR mode)
        
RTMPSoftDecryptCCMP()  [855]  → AES_CCM_Decrypt() [crypt_aes.c:992]
    → RTMPConstructCCMPAAD()
    → RTMPConstructCCMPNonce()
    → AES_CCM_Decrypt()
        → RT_AES_Encrypt() (CTR decryption)
        → AES_CCM_MAC() (MIC verification)
        → NdisCmpMemory() (MIC compare)
```

### 3.4 Linux Crypto API 路径 (cmm_aes.c:952-1091)

```
ccmp_encrypt()   [1048]  → mt_aead_encrypt()   ———→ 【有源码：Linux Crypto + MTK 封装】
    → ccmp_pn2hdr()
    → ccmp_init_iv_and_aad()
    
ccmp_decrypt()   [1072]  → mt_aead_decrypt()   ———→ 【有源码：Linux Crypto + MTK 封装】
    → ccmp_hdr2pn()
    → ccmp_init_iv_and_aad()
```

### 3.5 crypt_aes.c 算法内部调用链

```
RT_AES_KeyExpansion() [258]
    → aes_sbox_enc[] / aes_rcon[]

RT_AES_Encrypt() [351]
    → RT_AES_KeyExpansion()
    → aes_sbox_enc[] (SubBytes)
    → aes_mul_2[] / aes_mul_3[] (MixColumns)

RT_AES_Decrypt() [542]
    → RT_AES_KeyExpansion()
    → aes_sbox_dec[] (InvSubBytes)
    → aes_mul_{e,b,d,9}[] (InvMixColumns)

AES_CCM_Encrypt() [862]  ← IEEE 802.11 CCMP
    → AES_CCM_MAC() [716]
        → RT_AES_Encrypt()
    → RT_AES_Encrypt() (CTR)

AES_CCM_Decrypt() [992]
    → RT_AES_Encrypt() (CTR)
    → AES_CCM_MAC()
    → NdisCmpMemory() (MIC check)

AES_CMAC() [1207]  ← RFC 4493
    → AES_CMAC_GenerateSubKey() [1125]
        → RT_AES_Encrypt()
    → RT_AES_Encrypt() (CBC-MAC)

AES_GMAC() [1468]  ← IEEE 802.11 BIP-GMAC
    → RT_AES_Encrypt() (H = AES_K(0^128))
    → ghash() [1354]
        → gf_mult() [1324]
    → aes_gctr() [1428]
        → RT_AES_Encrypt()

AES_CBC_Encrypt() [1539]  ← RFC 3602 / NIST 800-38A
    → RT_AES_Encrypt()

AES_CBC_Decrypt() [1650]
    → RT_AES_Decrypt()

AES_Key_Wrap() [1749]  ← RFC 3394
    → RT_AES_Encrypt()

AES_Key_Unwrap() [1836]
    → RT_AES_Decrypt()
    → Default_IV[] verify

aes_siv_encrypt() [2055]  ← RFC 5297
    → aes_s2v() [2000]
        → AES_CMAC() / dbl() / xorend()
    → aes_ctr_encrypt() [1960]
        → RT_AES_Encrypt()

aes_siv_decrypt() [2107]
    → aes_ctr_encrypt()
    → aes_s2v()
    → NdisCmpMemory() (SIV tag verify)
```

---

## 4. 有源码识别

### 边界 1：硬件密钥表操作 (HW_ADDREMOVE_KEYTABLE)

```
位置: cmm_sec.c:1302, 1331
接口: HW_ADDREMOVE_KEYTABLE(pAd, &Info)
参数: ASIC_SEC_INFO (包含 Operation/Wcid/BssIndex/Cipher/Key/PeerAddr)
方向: 开源 → 闭源驱动核心
证据: 宏定义不在本文件，展开后在 mtk 闭源 HAL 层
```

### 边界 2：WiFi 系统端口安全更新 (WifiSysUpdatePortSecur)

```
位置: cmm_sec.c:1336, 1413
接口: WifiSysUpdatePortSecur(pAd, pEntry, &Info)
参数: MAC_TABLE_ENTRY + ASIC_SEC_INFO
方向: 开源 → 闭源 WiFi 子系统
```

### 边界 3：Linux Crypto API (mt_aead_encrypt / mt_aead_decrypt)

```
位置: cmm_aes.c:1061, 1085
接口: mt_aead_encrypt(tfm, iv, aad, aad_len, src, src_len, dst)
      mt_aead_decrypt(tfm, iv, aad, aad_len, src, src_len, mic)
依赖: CONFIG_LINUX_CRYPTO (SW_CONNECT_SUPPORT 子集)
方向: 开源 → MTK Linux Crypto 封装层（可能再桥接到硬件 crypto engine）
```

### 边界 4：ASIC 安全命令结构体 (CMD_WTBL_SECURITY_KEY_T / V2 / UNI)

```
位置: cmm_sec.c:fill_wtbl_key_info_struc, fill_uni_cmd_wtbl_key_info_struc_v2
接口定义: 在闭源头文件中
          仅数据结构填充在此文件中完成，实际下发在有源码中
方向: 开源填充 → 闭源命令发送
```

### 边界 5：PCIe/MMIO 寄存器操作

```
所有实际的硬件寄存器读写都在有源码模块中：
- mt_wifi7 驱动核心（hal/ 目录）
- 固件接口层（firmware/ 目录）
本目录三个文件均为纯软件逻辑，不含任何寄存器访问
```

### 有源码汇总

| 边界编号 | 函数/宏 | 文件:行号 | 有源码模块 | 数据方向 |
|----------|---------|-----------|----------|----------|
| B1 | `HW_ADDREMOVE_KEYTABLE` | cmm_sec.c:1302 | mtk hal 层 | 密钥材料 → ASIC |
| B2 | `WifiSysUpdatePortSecur` | cmm_sec.c:1336 | mtk wifi sys | 端口状态 → 数据路径 |
| B3 | `mt_aead_encrypt/decrypt` | cmm_aes.c:1061,1085 | mtk crypto 封装 | 加密数据 → HW engine |
| B4 | `CMD_WTBL_SECURITY_KEY_*` | cmm_sec.c:1516+ | mtk cmd 通道 | 密钥配置 → 固件 |
| B5 | `RTMPFrameEndianChange` | cmm_aes.c:多个 | mtk 字节序处理 | 帧格式转换 |

---

## 5. 软件/硬件安全路径决策树

```
WiFi 帧到达
    │
    ├── SW_CONNECT_SUPPORT + CONFIG_LINUX_CRYPTO 启用?
    │   └── YES → ccmp_decrypt() [cmm_aes.c:1072]
    │               → mt_aead_decrypt()  → 【闭源 B3】
    │
    └── SOFT_ENCRYPT 启用?
        └── YES → RTMPSoftDecryptAES() [cmm_aes.c:419]  (旧版)
               或 RTMPSoftDecryptCCMP() [cmm_aes.c:855]  (新版)
                    → AES_CCM_Decrypt() [crypt_aes.c:992]
                        → RT_AES_Encrypt/Decrypt()  [纯软件]
    
密钥安装流程
    │
    ├── 802.1X / WPA 握手
    │   → Dot1xIoctlAddWPAKey() [cmm_sec.c:1203]
    │       → fill_wtbl_*() [cmm_sec.c:1516+]
    │           → CMD_WTBL_SECURITY_KEY_* → 【闭源 B4】
    │       → WifiSysUpdatePortSecur() → 【闭源 B2】
    │
    └── WSC / PSK 配置
        → Set_SecWPAPSK_Proc() [cmm_sec.c:539]
            → HW_ADDREMOVE_KEYTABLE → 【闭源 B1】
```

---

## 6. 汇总表

### 6.1 文件概览

| 指标 | cmm_sec.c | cmm_aes.c | crypt_aes.c |
|------|-----------|-----------|-------------|
| 总行数 | 2181 | 1230 | 2157 |
| 函数数量 | ~35 | ~18 | ~25 |
| 条件编译分支 | 22 | 5 | 0 |
| 有源码接口 | 4 (B1/B2/B4) | 1 (B3) | 0 |
| 核心功能 | 安全配置管理、密钥安装 | CCMP软件加密/解密、Linux Crypto桥接 | 完整AES算法套件(FIPS/NIST/RFC) |

### 6.2 条件编译总览

| 条件宏 | 出现文件 | 覆盖范围 |
|--------|----------|----------|
| `SOFT_ENCRYPT` / `SW_CONNECT_SUPPORT` | cmm_aes.c | 整个文件（1230行） |
| `CONFIG_LINUX_CRYPTO` | cmm_aes.c | ccmp_encrypt/decrypt（140行） |
| `RT_CFG80211_SUPPORT` | cmm_sec.c | auth/encrypt type nlattr查询（~430行） |
| `DOT11_SAE_SUPPORT` / `SUPP_SAE_SUPPORT` | cmm_sec.c | SAE认证、PMKID、pwd_id（~120行） |
| `CONFIG_AP_SUPPORT` | cmm_sec.c | 802.1X、WSC（~420行） |
| `WIFI_UNIFIED_COMMAND` | cmm_sec.c | 统一命令wtbl填充（~150行） |
| `MAP_R6` | cmm_sec.c | MAP R6 SAE-EXT组合认证（~30行） |
| `OCE_FILS_SUPPORT` | cmm_sec.c | FILS SHA256/384（~20行） |
| `CONFIG_HOTSPOT_R3` | cmm_sec.c | Hotspot 2.0 OSEN（~10行） |
| `DOT11W_PMF_SUPPORT` | cmm_aes.c | CCMP Nonce管理帧标志（~10行） |
| `CONSISTENT_PN_ORDER` | cmm_aes.c | PN字节序选择（~15行） |
| `CFG_BIG_ENDIAN` | cmm_aes.c | 大端帧转换（~15行） |

### 6.3 安全算法覆盖矩阵

| 算法/标准 | RFC/标准 | 函数名 | 文件 | 行号 | 软件/硬件 |
|-----------|----------|--------|------|------|-----------|
| AES-128/192/256 加密 | FIPS PUB 197 | `RT_AES_Encrypt` | crypt_aes.c | 351 | 纯软件 |
| AES-128/192/256 解密 | FIPS PUB 197 | `RT_AES_Decrypt` | crypt_aes.c | 542 | 纯软件 |
| AES-CCM 加密 | RFC 3601, NIST 800-38C | `AES_CCM_Encrypt` | crypt_aes.c | 862 | 纯软件 |
| AES-CCM 解密 | RFC 3601, NIST 800-38C | `AES_CCM_Decrypt` | crypt_aes.c | 992 | 纯软件 |
| AES-CMAC | RFC 4493 | `AES_CMAC` | crypt_aes.c | 1207 | 纯软件 |
| AES-GMAC | NIST 800-38D | `AES_GMAC` | crypt_aes.c | 1468 | 纯软件 |
| AES-CBC 加密 | RFC 3602, NIST 800-38A | `AES_CBC_Encrypt` | crypt_aes.c | 1539 | 纯软件 |
| AES-CBC 解密 | RFC 3602, NIST 800-38A | `AES_CBC_Decrypt` | crypt_aes.c | 1650 | 纯软件 |
| AES Key Wrap | RFC 3394 | `AES_Key_Wrap` / `AES_Key_Unwrap` | crypt_aes.c | 1749/1836 | 纯软件 |
| AES-SIV | RFC 5297 | `aes_siv_encrypt` / `aes_siv_decrypt` | crypt_aes.c | 2055/2107 | 纯软件 |
| CCMP 软件解密 (旧) | IEEE 802.11 | `RTMPSoftDecryptAES` | cmm_aes.c | 419 | 纯软件(cmm_aes内联AES) |
| CCMP 软件加密 (新) | IEEE 802.11 | `RTMPSoftEncryptCCMP` | cmm_aes.c | 772 | crypt_aes.c CCM |
| CCMP 软件解密 (新) | IEEE 802.11 | `RTMPSoftDecryptCCMP` | cmm_aes.c | 855 | crypt_aes.c CCM |
| CCMP 硬件加速 | IEEE 802.11 | `ccmp_encrypt` / `ccmp_decrypt` | cmm_aes.c | 1048/1072 | 硬件(crypto API) |
| BIP-CMAC | IEEE 802.11w | (IGTK/BIGTK BIP) | cmm_sec.c | 1600+ | 硬件(wtbl命令) |
| BIP-GMAC | IEEE 802.11ac | (BIP-GMAC128/256) | cmm_sec.c | 1605+ | 软件回退(SOFT_BIP_GMAC) |

### 6.4 有源码接口依赖清单

| 依赖符号 | 类型 | 使用方 |
|----------|------|--------|
| `PRTMP_ADAPTER` | 结构体指针 | 所有函数 |
| `POS_COOKIE` | 结构体指针 | cmm_sec.c |
| `struct _SECURITY_CONFIG` | 结构体 | cmm_sec.c (包含 AKMMap/Cipher/Key 等) |
| `ASIC_SEC_INFO` | 结构体 | cmm_sec.c |
| `HW_ADDREMOVE_KEYTABLE` | 宏/函数 | cmm_sec.c |
| `WifiSysUpdatePortSecur` | 函数 | cmm_sec.c |
| `CMD_WTBL_SECURITY_KEY_T` | 结构体 | cmm_sec.c |
| `UNI_CMD_WTBL_SEC_CIPHER_GENERAL_T` | 结构体 | cmm_sec.c |
| `mt_aead_encrypt` / `mt_aead_decrypt` | 函数 | cmm_aes.c |
| `struct crypto_aead` | 结构体 | cmm_aes.c |
| `NdisMoveMemory` / `NdisZeroMemory` / `NdisEqualMemory` | 函数/宏 | 所有文件 |
| `os_alloc_mem` / `os_free_mem` | 函数 | 所有文件 |
| `RTMPEqualMemory` / `RTMPEqualMemory` | 宏/函数 | cmm_sec.c |
| `MTWF_DBG` / `MTWF_PRINT` | 宏 | 所有文件 |
| `hex_dump` / `hex_dump_with_cat_and_lvl` | 函数 | cmm_aes.c, cmm_sec.c |
| `PD_GET_PMKID_PTR` | 宏 | cmm_sec.c |

---

## 7. 关键发现

1. **双层 AES 实现**：`cmm_aes.c` 内含一套简化的 AES-128 软件实现（`aes128k128d`，仅用于旧版 `RTMPSoftDecryptAES`），而 `crypt_aes.c` 提供完整的 AES-128/192/256 算法套件。两套 AES 实现独立存在。

2. **新旧两套 CCMP 路径**：`RTMPSoftDecryptAES`（旧，使用 cmm_aes.c 内联 AES）vs `RTMPSoftEncryptCCMP/RTMPSoftDecryptCCMP`（新，使用 crypt_aes.c 的 AES_CCM_Encrypt/Decrypt）。

3. **三路加密选择**：硬件加密（经由 Linux Crypto API + MTK 封装 → HW engine）、软件加密完整套件（crypt_aes.c）、软件加密简化版（cmm_aes.c 内联 AES）。

4. **安全配置存储**：所有安全配置（AKMMap、密码套件、密钥材料）通过 `struct _SECURITY_CONFIG` 管理，最终通过 `fill_wtbl_*()` 系列函数写入 WTBL（Wireless Table）硬件表。

5. **SAE/DPP 组合认证**：cmm_sec.c 的 `SetWdevAuthMode` 支持多种认证组合（WPA2PSK+SAE+DPP+SAE-EXT），体现了 MediaTek SDK 对最新 WiFi 认证标准的支持。

6. **SIV 模式**：`aes_siv_encrypt/decrypt`（RFC 5297）的存在表明该 SDK 支持安全上下文中需要确定性加密的场景（可能用于 PMKSA 缓存等）。

7. **零条件编译的 crypt_aes.c**：作为纯数学算法库，crypt_aes.c 没有条件编译，这确保了 AES 算法在任何配置下均可运行——这是软件回退路径能正常工作的基础。
