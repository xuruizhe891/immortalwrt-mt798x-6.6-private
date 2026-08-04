# 密码学基础层 — 安全算法实现追溯

> 文件范围：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/security/` 下以 `crypt_` 前缀共享的 5 个核心密码学源文件。
> 生成日期：2026-07-11

---

## 文件清单与规模

| # | 文件名 | 行数 | 定位 |
|---|--------|------|------|
| 1 | `cmm_tkip.c` | 899 | TKIP 协议完整实现 |
| 2 | `cmm_wep.c`  | 355 | WEP 协议加密/解密实现 |
| 3 | `crypt_arc4.c` | 131 | ARC4 (RC4) 流密码实现 |
| 4 | `crypt_bignum.c` | 645 | 大数运算 (BIGNUM) — OpenSSL 封装层 |
| 5 | `crypt_dh.c` | 241 | Diffie-Hellman 密钥协商 |

**依赖关系**：`cmm_tkip.c` 和 `cmm_wep.c` 直接调用 `crypt_arc4.c` 的 ARC4 接口；`crypt_dh.c` 依赖 BigInteger 基本运算（底层调用 crypt_bignum 或 crypt_biginteger）。

---

## 1. `crypt_arc4.c` — ARC4 流密码（131 行）

### 来源
独立实现的 ARC4（Alleged RC4）流密码算法，纯软件实现，不依赖外部密码库。

### 核心接口

| 函数 | 作用 |
|------|------|
| `ARC4_INIT(pARC4_CTX, pKey, KeyLength)` | **KSA (Key Scheduling Algorithm)**：初始化 256 字节 S-box，用密钥打乱置换表。密钥长度灵活（通常 16/24/32 字节）。 |
| `ARC4_Compute(pARC4_CTX, InputBlock, InputBlockSize, OutputBlock)` | **PRGA (Pseudo-Random Generation Algorithm)**：生成密钥流并与输入异或——加/解密同一函数。 |
| `ARC4_Discard_KeyLength(pARC4_CTX, Length)` | 丢弃密钥流前 N 字节。用于 TKIP GTK 密钥包装（丢弃前 256 字节）。 |

### 数据结构
- `ARC4_CTX_STRUC`：包含 `BlockIndex1` (i)、`BlockIndex2` (j)、`KeyBlock[256]` (S-box)。
- `ARC4_KEY_BLOCK_SIZE` = 256。

### 算法要点
- S-box 初始化后，i 和 j 均置 0。
- 每输出 1 字节：i = (i+1) & 0xff; j = (j + S[i]) & 0xff; 交换 S[i] 和 S[j]; t = (S[i] + S[j]) & 0xff; 输出 = S[t]。
- 加密与解密是对称的（异或密钥流）。

---

## 2. `cmm_wep.c` — WEP 协议（355 行）

### 核心流程
WEP = 明文数据 + ICV (CRC32) → 用 ARC4(IV || Key) 加密。

### 关键函数

| 函数 | 说明 |
|------|------|
| `RTMP_CALC_FCS32(Fcs, Cp, Len)` | 查表法 CRC32 计算，使用 `FCSTAB_32[256]` 预计算表。初始值 `PPPINITFCS32 = 0xffffffff`，结果与 `0xffffffff` 异或后输出。 |
| `FCSTAB_32[256]` | 标准 IEEE 802 CRC-32 查表数组。 |
| `RTMPInitWepEngine(pIv, pKey, KeyLen, pARC4_CTX)` | 构造 WEP seed = 3 字节 IV + Key，调用 `ARC4_INIT`。 |
| `RTMPConstructWEPIVHdr(key_idx, pn, iv_hdr)` | 构造 4 字节 WEP IV 头：PN（TSC）3 字节 + KeyID<<6 1 字节。 |
| `RTMPSoftEncryptWEP(pIvHdr, pKey, pData, DataByteCnt)` | WEP 加密步骤：计算 4 字节 ICV 追加在尾部 → ARC4 加密（plaintext + ICV）。 |
| `RTMPSoftDecryptWEP(pKey, pData, DataByteCnt)` | WEP 解密步骤：跳过 IV 头 → ARC4 解密 → 校验 ICV。 |

### 数据结构
- `PSEC_KEY_INFO`：包含 `Key`（密钥字节数组）、`KeyLen`。
- 常量：`LEN_WEP_IV_HDR` = 4, `LEN_ICV` = 4。

---

## 3. `cmm_tkip.c` — TKIP 协议（899 行）

### 总体架构
TKIP 基于 WEP 硬件，增加：密钥混合（Phase 1 + Phase 2）、Michael MIC、IV 序列计数器。

### 子模块划分

#### 3.1 S-box 表
- `Tkip_Sbox_Lower[256]`、`Tkip_Sbox_Upper[256]` — 两种 256 字节的 S-box，由 `tkip_sbox(index)` 组合成 16 位输出用于混合密钥。

#### 3.2 IV 控制结构
- `_IV_CONTROL_` — TKIP IV/EIV 的位域结构：`rc0/rc1/rc2` (3 字节 TSC 低)、`KeyID:2`、`ExtIV:1`、`Rsvd:5`，以及 `IV32` (EIV 高 32 位)。

#### 3.3 Michael MIC 算法（8 字节消息完整性校验）

| 函数 | 说明 |
|------|------|
| `RTMPTkipGetUInt32(pMICKey)` | 小端序将 4 字节转为 UINT32。 |
| `RTMPTkipPutUInt32(pDst, val)` | 小端序将 UINT32 写回 4 字节。 |
| `RTMPTkipSetMICKey(pTkip, pMICKey)` | 设置 MIC Key (K0, K1)，重置 L/R/M 状态。 |
| `RTMPTkipAppendByte(pTkip, uChar)` | 逐字节处理：4 字节满时做一轮 Feistel-like 轮函数（L/R 异或 + 循环移位 + 字节置换），然后清空 M。 |
| `RTMPTkipAppend(pTkip, pSrc, nBytes)` | 批量追加数据。 |
| `RTMPTkipGetMIC(pTkip)` | 收尾填充（0x5a + 3 字节 0 + 对齐补 0），输出 8 字节 MIC (L || R)。 |
| `RTMPInitMICEngine(pAd, pKey, pDA, pSA, UserPriority, pMICKey)` | 初始化 MIC 引擎，包含 DA + SA + Priority。 |
| `RTMPTkipCompareMICValue(pAd, pSrc, pDA, pSA, pMICKey, UserPriority, Len)` | 比较接收帧的 MIC 与计算值。 |
| `RTMPCalculateMICValue(pAd, pPacket, pEncap, pKey, pMIC, apidx)` | 封装场景下的完整 MIC 计算入口，含 VLAN/AP/STA 分支。 |

**Michael 轮函数**（每 4 字节执行一次）：
1. `L ^= M`
2. `R ^= ROL32(L, 17)`
3. `L += R`
4. `R ^= ((L & 0xff00ff00) >> 8) | ((L & 0x00ff00ff) << 8)`  // 字节交换
5. `L += R`
6. `R ^= ROL32(L, 3)`
7. `L += R`
8. `R ^= ROR32(L, 2)`
9. `L += R`

#### 3.4 TKIP 密钥混合

| 函数 | 说明 |
|------|------|
| `tkip_sbox(index)` | 从 Lower/Upper 表组合 16 位 S-box 输出。 |
| `rotr1(a)` | 16 位右循环 1 位。 |
| `RTMPTkipMixKey(key, ta, pnl, pnh, rc4key, p1k)` | 完整的 Two-Phase 密钥混合，输出 16 字节 RC4Key。 |

**Phase 1**（每 1 个 TSC 高 32 位变化时执行一次）：
- 输入：TA（发送方 MAC）、TSC (pnl, pnh)
- 输出：p1k[5] 数组
- 8 轮：每轮用 4 组 key 字节与 p1k 异或后过 S-box 累加。

**Phase 2**（每包执行）：
- 输入：p1k[5]、TSC 低 16 位、TK
- 输出：16 字节 RC4Key（含 IV/EIV 头 + PPK 派生）
- 6 轮 S-box + 6 轮 rotr1 混合。

#### 3.5 TKIP 解密

| 函数 | 说明 |
|------|------|
| `RTMPSoftDecryptTKIP(pAd, pHdr, UserPriority, pKey, pData, DataByteCnt)` | 完整 TKIP 软件解密：提取 TA/DA/SA → 构造 TSC → MixKey → ARC4 解密 → 校验 ICV (CRC32) → 校验 MIC。失败时调用 `RTMPReportMicError`。 |

#### 3.6 GTK 密钥包装 (EAPoL-Key)

| 函数 | 说明 |
|------|------|
| `TKIP_GTK_KEY_WRAP(key, iv, input_text, input_len, output_text)` | RFC 802.11i 定义的 GTK 加密：KEK + IV 作为 RC4 种子 → 丢弃前 256 字节密钥流 → 加密数据。 |
| `TKIP_GTK_KEY_UNWRAP(key, iv, input_text, input_len, output_text)` | 直接委托给 `TKIP_GTK_KEY_WRAP`（RC4 对称性）。 |

---

## 4. `crypt_bignum.c` — BIGNUM 大数运算 OpenSSL 封装（645 行）

### 条件编译
- `#ifndef RT_CFG80211_SUPPORT` + `#ifdef DOT11_SAE_OPENSSL_BN` — 仅在不使用 cfg80211 且启用了 OpenSSL BN 的场景编译。
- 直接调用内核态 OpenSSL BIGNUM API。

### 核心操作

#### 生命周期管理
| 函数 | 封装 |
|------|------|
| `Bignum_Init(pBI)` | `BN_new()` |
| `Bignum_Free(pBI)` | `BN_free()` |

#### 序列化转换
| 函数 | 封装 |
|------|------|
| `Bignum_BI2Bin(pBI, pValue, Length)` | `BN_num_bytes()` + `BN_bn2bin()` |
| `Bignum_BI2Bin_with_pad(pBI, pValue, Length, PadLen)` | 左侧补零到 PadLen |
| `Bignum_Bin2BI(pValue, Length, pBI)` | `BN_bin2bn()` |
| `Bignum_Copy(pBI_Copied, pBI_Result)` | `BN_dup()` |

#### 比较与查询
| 函数 | 封装 |
|------|------|
| `Bignum_UnsignedCompare` | `BN_ucmp()` |
| `Bignum_is_zero` / `Bignum_is_one` / `Bignum_is_odd` | `BN_is_zero()` / `BN_is_one()` / `BN_is_odd()` |
| `Bignum_getlen` | 直接读 `pBI->top * 4`（字节数） |

#### 算术运算
| 函数 | 封装 |
|------|------|
| `Bignum_Add` | `BN_add()` |
| `Bignum_Sub` | `BN_sub()` |
| `Bignum_Mod` | `BN_mod()` |
| `Bignum_Mod_Mul` | `BN_mod_mul()` |
| `Bignum_Mod_Square` | `BN_mod_sqr()` |
| `Bignum_Mod_Add` / `Bignum_Mod_Sub` | `BN_mod_add()` / `BN_mod_sub()` |
| `Bignum_Mod_Add_quick` / `Bignum_Mod_Sub_quick` | `BN_mod_add_quick()` / `BN_mod_sub_quick()` |
| `Bignum_Mod_Div` | `BN_mod_inverse()` + `BN_mod_mul()` |

#### 高级运算
| 函数 | 说明 |
|------|------|
| `Bignum_Mod_Sqrt` | **Tonelli-Shanks 算法**（模平方根），调用 `BN_mod_sqrt()`。 |
| `Bignum_Montgomery_ExpMod` | **Montgomery 模幂** `G^E mod P`，调用 `BN_mod_exp_mont()`。用于 DH 密钥交换。 |
| `Bignum_Mod_Mul_Inverse` | 模逆元，`BN_mod_inverse()`。 |
| `Bignum_is_quadratic_residue` | 判断 q 是否模 prime 的二次剩余。Euler 准则：`q^{(prime-1)/2} ≡ 1 (mod prime)` 则二次剩余。 |
| `Bignum_Shift_Right1` | 右移 1 位（除 2），`BN_div_word(pBI, 2)`。 |
| `Bignum_Mod_Shift_Left1` / `Bignum_Mod_Shift_Left` | 模左移 1 / n 位，`BN_mod_lshift1_quick()` / `BN_mod_lshift_quick()`。 |
| `Bignum_Get_rand_range` | 随机数 `BN_rand_range()`。 |

#### 调试辅助
- `Bignum_Print(pBI)` — 按 4 字节一组十六进制输出 dmax 数组。
- `Bignum_Print_with_cat_and_lvl` — 带调试分类/级别的条件打印。

---

## 5. `crypt_dh.c` — Diffie-Hellman 密钥协商（241 行）

### 协议规范
RFC 2631 — Diffie-Hellman Key Agreement Method。

### 条件编译
- `#ifndef RT_CFG80211_SUPPORT` — 仅在非 cfg80211 编译。

### 核心接口

#### `DH_PublicKey_Generate(GValue, GValueLength, PValue, PValueLength, PrivateKey, PrivateKeyLength, PublicKey, PublicKeyLength)`

**计算**：`PublicKey = G^PrivateKey (mod P)`

**步骤**：
1. 参数校验：G 长度 > 0、P 长度 > 0、私钥长度 > 0、PublicKey 缓冲区 >= P 长度、P 必须为奇数。
2. 将 G、P、PrivateKey 从字节数组转为大整数（`BigInteger_Bin2BI`）。
3. Montgomery 模幂运算（`BigInteger_Montgomery_ExpMod`）。
4. 结果转回字节数组（`BigInteger_BI2Bin`）。
5. 释放大整数资源。

#### `DH_SecretKey_Generate(PublicKey, PublicKeyLength, PValue, PValueLength, PrivateKey, PrivateKeyLength, SecretKey, SecretKeyLength)`

**计算**：`SecretKey = PublicKey^PrivateKey (mod P)`

**步骤**：同上。输入参数校验更严格（所有长度 > 0，SecretKey 缓冲区 >= P 长度）。

### 底层依赖
- `BigInteger_Init` / `BigInteger_Bin2BI` / `BigInteger_Montgomery_ExpMod` / `BigInteger_BI2Bin` / `BigInteger_Free` — 这些接口定义在 `crypt_biginteger.h` 中。
- 根据编译配置，BigInteger 底层可能走 `crypt_bignum.c`（OpenSSL BN）或另一套实现（`crypt_biginteger.c` 暂未追溯）。

---

## 跨文件调用关系图

```
crypt_arc4.c (ARC4)
  ↑                    ↑
  |       [ARC4_INIT, ARC4_Compute]
  |                    |
cmm_wep.c           cmm_tkip.c
(WEP 加解密)        (TKIP 密钥混合 + MIC + 解密)

crypt_bignum.c (BIGNUM — OpenSSL 封装)
  ↑
  | [BigInteger_Montgomery_ExpMod, etc.]
  |
crypt_dh.c (Diffie-Hellman RFC 2631)
```

---

## 关键算法总结

| 算法 | 文件 | 用途 |
|------|------|------|
| **ARC4** (RC4) | `crypt_arc4.c` | WEP/TKIP 的数据加密；TKIP GTK 密钥包装 |
| **CRC-32** | `cmm_wep.c` (FCSTAB_32) | WEP/TKIP 数据完整性校验 (ICV) |
| **Michael MIC** | `cmm_tkip.c` | TKIP 消息完整性校验 (8 字节) |
| **TKIP Key Mixing** (2-Phase) | `cmm_tkip.c` | 每包密钥派生 (Phase 1 + Phase 2) |
| **BIGNUM 大数运算** | `crypt_bignum.c` | SAE/WPA3 的有限域算术 |
| **Montgomery 模幂** | `crypt_bignum.c` | 高效模幂运算 (G^E mod P) |
| **Tonelli-Shanks** | `crypt_bignum.c` | 模平方根 (二次剩余求解) |
| **Diffie-Hellman** | `crypt_dh.c` | 密钥协商 (RFC 2631) |
| **Quadratic Residue 判定** | `crypt_bignum.c` | Euler 准则判二次剩余 |
| **模逆元** | `crypt_bignum.c` | 模除法的核心操作 |

---

## 编译控制

| 宏 | 影响文件 | 含义 |
|----|----------|------|
| `RT_CFG80211_SUPPORT` | `crypt_bignum.c`, `crypt_dh.c` | 启用时跳过 OpenSSL BN 和 DH（由内核 crypto API 替代） |
| `DOT11_SAE_OPENSSL_BN` | `crypt_bignum.c` | 启用 OpenSSL BIGNUM 作为 SAE 大数运算后端 |
| `CONFIG_AP_SUPPORT` | `cmm_tkip.c` | 包含 AP 模式下 MIC 计算分支 |
| `CONFIG_STA_SUPPORT` | `cmm_tkip.c` | 包含 STA 模式下 MIC 计算分支 |
| `APCLI_SUPPORT` | `cmm_tkip.c` | AP-Client 模式下特殊地址处理 |
| `IGMP_SNOOP_SUPPORT` | `cmm_tkip.c` | IGMP 场景多播地址处理 |
| `CFG_BIG_ENDIAN` | `cmm_tkip.c` | 大端平台适配 |

---

## 涉及的头文件（未追溯）

- `rt_config.h` — 全局配置/类型定义
- `security/crypt_arc4.h` — ARC4_CTX_STRUC 定义
- `security/crypt_bignum.h` — BIGNUM 封装定义
- `security/crypt_dh.h` — DH 函数声明
- `security/crypt_biginteger.h` — BigInteger 操作接口（DH 依赖）
