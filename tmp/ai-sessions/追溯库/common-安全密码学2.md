# 安全密码学（第二组）

> 本文件由 4 个源文件合并生成，用于追溯与分析。
> 生成时间：2026-07-11

---

## 目录

1. [crypt_hmac.c — HMAC 算法族（SHA1/SHA256/SHA384/SHA512/MD5）](#1-crypt_hmacc)
2. [crypt_md5.c — MD5 消息摘要算法](#2-crypt_md5c)
3. [mlo_sec.c — MLO 安全（Multi-Link Operation）](#3-mlo_secc)
4. [owe.c — OWE（Opportunistic Wireless Encryption）](#4-owec)

---

## 1. crypt_hmac.c

**路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/security/crypt_hmac.c`
**行数**: 829 行

### 概述

基于 FIPS 198（The Keyed-Hash Message Authentication Code）实现 HMAC 算法，覆盖 SHA1、SHA256、SHA384、SHA512、MD5 五种哈希基元。每个基元提供 **标准 HMAC** 和 **Vector（多段消息）** 两个变体。

### 核心函数

| 函数 | 行号 | 说明 |
|---|---|---|
| `RT_HMAC_SHA1` | 54–136 | HMAC-SHA1 |
| `RT_HMAC_SHA256` | 160–240 | HMAC-SHA256 |
| `RT_HMAC_SHA256_VECTOR` | 242–330 | HMAC-SHA256，多段消息 |
| `RT_HMAC_SHA384` | 354–434 | HMAC-SHA384 |
| `RT_HMAC_SHA384_VECTOR` | 436–524 | HMAC-SHA384，多段消息 |
| `RT_HMAC_SHA512` | 548–628 | HMAC-SHA512 |
| `RT_HMAC_SHA512_VECTOR` | 631–719 | HMAC-SHA512，多段消息 |
| `RT_HMAC_MD5` | 743–823 | HMAC-MD5 |

### 算法公用流程

所有 HMAC 函数遵循相同结构：

1. **K0 构造**（Key padding）：若 `KeyLen <= BlockSize` 直接复制，否则先哈希 Key 再补零。
2. **ipad 处理**：`K0 ^= 0x36`（Inner pad）。
3. **内层哈希**：`H((K0 ^ ipad) || message)`。
4. **opad 处理**：`K0 ^= 0x36 ^ 0x5c`（还原 K0 后 XOR opad: 0x5c）。
5. **外层哈希**：`H((K0 ^ opad) || inner_digest)`。
6. **MAC 截断**：按 `MACLen` 输出，不超过摘要长度。

### Vector 变体差异

Vector 函数将消息拆分为多个 `(addr, len)` 段，使用 `rt_sha*_vector()` 一次性哈希，而非逐段 `Append`。

### 宏控制

- `#ifdef SHA1_SUPPORT` — RT_HMAC_SHA1
- `#ifdef SHA256_SUPPORT` — RT_HMAC_SHA256 系列
- `#ifdef SHA384_SUPPORT` — RT_HMAC_SHA384 系列
- `#ifdef SHA512_SUPPORT` — RT_HMAC_SHA512 系列
- `#ifdef MD5_SUPPORT` — RT_HMAC_MD5

### 关键常量

| 算法 | Block Size | Digest Size |
|---|---|---|
| SHA1 | 64 (SHA1_BLOCK_SIZE) | 20 (SHA1_DIGEST_SIZE) |
| SHA256 | 64 (SHA256_BLOCK_SIZE) | 32 (SHA256_DIGEST_SIZE) |
| SHA384 | 128 (SHA384_BLOCK_SIZE) | 48 (SHA384_DIGEST_SIZE) |
| SHA512 | 128 (SHA512_BLOCK_SIZE) | 64 (SHA512_DIGEST_SIZE) |
| MD5 | 64 (MD5_BLOCK_SIZE) | 16 (MD5_DIGEST_SIZE) |

### 依赖

- `security/crypt_hmac.h` — 函数声明
- `rt_config.h` — 基本类型与宏（`UINT8`, `VOID`, `os_alloc_mem` 等）

### 源文件完整内容

```c
/*
 * Copyright (c) [2020], MediaTek Inc. All rights reserved.
 *
 * This software/firmware and related documentation ("MediaTek Software") are
 * protected under relevant copyright laws.
 * The information contained herein is confidential and proprietary to
 * MediaTek Inc. and/or its licensors.
 * Except as otherwise provided in the applicable licensing terms with
 * MediaTek Inc. and/or its licensors, any reproduction, modification, use or
 * disclosure of MediaTek Software, and information contained herein, in whole
 * or in part, shall be strictly prohibited.
*/
/****************************************************************************
 ***************************************************************************/
#ifndef RT_CFG80211_SUPPORT

/****************************************************************************
    Module Name:
    HMAC

    Abstract:
    FIPS 198: The Keyed-Hash Message Authentication Code (HMAC)

    Revision History:
    Who         When            What
    --------    ----------      ------------------------------------------
    Eddy        2008/11/24      Create HMAC-SHA1, HMAC-SHA256
***************************************************************************/

#include "security/crypt_hmac.h"
#include "rt_config.h"


#ifdef SHA1_SUPPORT
/*
========================================================================
Routine Description:
    HMAC using SHA1 hash function

Arguments:
    key             Secret key
    key_len         The length of the key in bytes
    message         Message context
    message_len     The length of message in bytes
    macLen          Request the length of message authentication code

Return Value:
    mac             Message authentication code

Note:
    None
========================================================================
*/
VOID RT_HMAC_SHA1(
    IN  const UINT8 Key[],
    IN  UINT KeyLen,
    IN  const UINT8 Message[],
    IN  UINT MessageLen,
    OUT UINT8 MAC[],
    IN  UINT MACLen)
{
    SHA1_CTX_STRUC *sha_ctx1;
    SHA1_CTX_STRUC *sha_ctx2;
    UINT8 *K0;
    UINT8 *Digest;
    UINT index;

    os_alloc_mem(NULL, (UCHAR **)&sha_ctx1, sizeof(SHA1_CTX_STRUC));
    os_alloc_mem(NULL, (UCHAR **)&sha_ctx2, sizeof(SHA1_CTX_STRUC));
    os_alloc_mem(NULL, (UCHAR **)&K0, SHA1_BLOCK_SIZE);
    os_alloc_mem(NULL, (UCHAR **)&Digest, SHA1_DIGEST_SIZE);

    if (!sha_ctx1 || !sha_ctx2 || !K0 || !Digest) {
        MTWF_DBG(NULL, DBG_CAT_SEC, CATSEC_ALG, DBG_LVL_ERROR, "Allocate memory failed!");
        goto end;
    }

    NdisZeroMemory(sha_ctx1, sizeof(SHA1_CTX_STRUC));
    NdisZeroMemory(sha_ctx2, sizeof(SHA1_CTX_STRUC));
    /*
     * If the length of K = B(Block size): K0 = K.
     * If the length of K > B: hash K to obtain an L byte string,
     * then append (B-L) zeros to create a B-byte string K0 (i.e., K0 = H(K) || 00...00).
     * If the length of K < B: append zeros to the end of K to create a B-byte string K0
     */
    NdisZeroMemory(K0, SHA1_BLOCK_SIZE);
    NdisZeroMemory(Digest, SHA1_DIGEST_SIZE);

    if (KeyLen <= SHA1_BLOCK_SIZE)
        NdisMoveMemory(K0, Key, KeyLen);
    else
        RT_SHA1(Key, KeyLen, K0);

    /* End of if */

    /* Exclusive-Or K0 with ipad */
    /* ipad: Inner pad; the byte x 36 repeated B times. */
    for (index = 0; index < SHA1_BLOCK_SIZE; index++)
        K0[index] ^= 0x36;

    /* End of for */
    RT_SHA1_Init(sha_ctx1);
    /* H(K0^ipad) */
    RT_SHA1_Append(sha_ctx1, K0, SHA1_BLOCK_SIZE);
    /* H((K0^ipad)||text) */
    RT_SHA1_Append(sha_ctx1, Message, MessageLen);
    RT_SHA1_End(sha_ctx1, Digest);

    /* Exclusive-Or K0 with opad and remove ipad */
    /* opad: Outer pad; the byte x 5c repeated B times. */
    for (index = 0; index < SHA1_BLOCK_SIZE; index++)
        K0[index] ^= 0x36^0x5c;

    /* End of for */
    RT_SHA1_Init(sha_ctx2);
    /* H(K0^opad) */
    RT_SHA1_Append(sha_ctx2, K0, SHA1_BLOCK_SIZE);
    /* H( (K0^opad) || H((K0^ipad)||text) ) */
    RT_SHA1_Append(sha_ctx2, Digest, SHA1_DIGEST_SIZE);
    RT_SHA1_End(sha_ctx2, Digest);

    if (MACLen > SHA1_DIGEST_SIZE)
        NdisMoveMemory(MAC, Digest, SHA1_DIGEST_SIZE);
    else
        NdisMoveMemory(MAC, Digest, MACLen);

end:
    if (sha_ctx1)
        os_free_mem(sha_ctx1);
    if (sha_ctx2)
        os_free_mem(sha_ctx2);
    if (K0)
        os_free_mem(K0);
    if (Digest)
        os_free_mem(Digest);
} /* End of RT_HMAC_SHA1 */
#endif /* SHA1_SUPPORT */


#ifdef SHA256_SUPPORT
/*
========================================================================
Routine Description:
    HMAC using SHA256 hash function

Arguments:
    key             Secret key
    key_len         The length of the key in bytes
    message         Message context
    message_len     The length of message in bytes
    macLen          Request the length of message authentication code

Return Value:
    mac             Message authentication code

Note:
    None
========================================================================
*/
VOID RT_HMAC_SHA256(
    IN  const UINT8 Key[],
    IN  UINT KeyLen,
    IN  const UINT8 Message[],
    IN  UINT MessageLen,
    OUT UINT8 MAC[],
    IN  UINT MACLen)
{
    SHA256_CTX_STRUC *sha_ctx1;
    SHA256_CTX_STRUC *sha_ctx2;
    UINT8 *K0;
    UINT8 *Digest;
    UINT index;

    os_alloc_mem(NULL, (UCHAR **)&sha_ctx1, sizeof(SHA256_CTX_STRUC));
    os_alloc_mem(NULL, (UCHAR **)&sha_ctx2, sizeof(SHA256_CTX_STRUC));
    os_alloc_mem(NULL, (UCHAR **)&K0, SHA256_BLOCK_SIZE);
    os_alloc_mem(NULL, (UCHAR **)&Digest, SHA256_DIGEST_SIZE);

    if (!sha_ctx1 || !sha_ctx2 || !K0 || !Digest) {
        MTWF_DBG(NULL, DBG_CAT_SEC, CATSEC_ALG, DBG_LVL_ERROR, "Allocate memory failed!");
        goto end;
    }

    NdisZeroMemory(sha_ctx1, sizeof(SHA256_CTX_STRUC));
    NdisZeroMemory(sha_ctx2, sizeof(SHA256_CTX_STRUC));
    /*
     * If the length of K = B(Block size): K0 = K.
     * If the length of K > B: hash K to obtain an L byte string,
     * then append (B-L) zeros to create a B-byte string K0 (i.e., K0 = H(K) || 00...00).
     * If the length of K < B: append zeros to the end of K to create a B-byte string K0
     */
    NdisZeroMemory(K0, SHA256_BLOCK_SIZE);
    NdisZeroMemory(Digest, SHA256_DIGEST_SIZE);

    if (KeyLen <= SHA256_BLOCK_SIZE)
        NdisMoveMemory(K0, Key, KeyLen);
    else
        RT_SHA256(Key, KeyLen, K0);

    /* Exclusive-Or K0 with ipad */
    /* ipad: Inner pad; the byte x 36 repeated B times. */
    for (index = 0; index < SHA256_BLOCK_SIZE; index++)
        K0[index] ^= 0x36;

    /* End of for */
    RT_SHA256_Init(sha_ctx1);
    /* H(K0^ipad) */
    RT_SHA256_Append(sha_ctx1, K0, SHA256_BLOCK_SIZE);
    /* H((K0^ipad)||text) */
    RT_SHA256_Append(sha_ctx1, Message, MessageLen);
    RT_SHA256_End(sha_ctx1, Digest);

    /* Exclusive-Or K0 with opad and remove ipad */
    /* opad: Outer pad; the byte x 5c repeated B times. */
    for (index = 0; index < SHA256_BLOCK_SIZE; index++)
        K0[index] ^= 0x36^0x5c;

    /* End of for */
    RT_SHA256_Init(sha_ctx2);
    /* H(K0^opad) */
    RT_SHA256_Append(sha_ctx2, K0, SHA256_BLOCK_SIZE);
    /* H( (K0^opad) || H((K0^ipad)||text) ) */
    RT_SHA256_Append(sha_ctx2, Digest, SHA256_DIGEST_SIZE);
    RT_SHA256_End(sha_ctx2, Digest);

    if (MACLen > SHA256_DIGEST_SIZE)
        NdisMoveMemory(MAC, Digest, SHA256_DIGEST_SIZE);
    else
        NdisMoveMemory(MAC, Digest, MACLen);

end:
    if (sha_ctx1)
        os_free_mem(sha_ctx1);
    if (sha_ctx2)
        os_free_mem(sha_ctx2);
    if (K0)
        os_free_mem(K0);
    if (Digest)
        os_free_mem(Digest);
} /* End of RT_HMAC_SHA256 */

VOID RT_HMAC_SHA256_VECTOR(
    const UINT8 key[],
    IN UINT key_len,
    IN UCHAR element_num,
    IN const UINT8 *message[],
    IN UINT *message_len,
    OUT UINT8 mac[],
    IN UINT mac_len)
{
    SHA256_CTX_STRUC *sha_ctx1;
    SHA256_CTX_STRUC *sha_ctx2;
    UINT8 *K0;
    UINT8 *Digest;
    UINT index;
    const UCHAR *_addr[6];
    INT _len[6], i;

    os_alloc_mem(NULL, (UCHAR **)&sha_ctx1, sizeof(SHA256_CTX_STRUC));
    os_alloc_mem(NULL, (UCHAR **)&sha_ctx2, sizeof(SHA256_CTX_STRUC));
    os_alloc_mem(NULL, (UCHAR **)&K0, SHA256_BLOCK_SIZE);
    os_alloc_mem(NULL, (UCHAR **)&Digest, SHA256_DIGEST_SIZE);

    if (!sha_ctx1 || !sha_ctx2 || !K0 || !Digest) {
        MTWF_DBG(NULL, DBG_CAT_SEC, CATSEC_ALG, DBG_LVL_ERROR, "Allocate memory failed!");
        goto end;
    }

    NdisZeroMemory(sha_ctx1, sizeof(SHA256_CTX_STRUC));
    NdisZeroMemory(sha_ctx2, sizeof(SHA256_CTX_STRUC));
    /*
     * If the length of K = B(Block size): K0 = K.
     * If the length of K > B: hash K to obtain an L byte string,
     * then append (B-L) zeros to create a B-byte string K0 (i.e., K0 = H(K) || 00...00).
     * If the length of K < B: append zeros to the end of K to create a B-byte string K0
     */
    NdisZeroMemory(K0, SHA256_BLOCK_SIZE);
    NdisZeroMemory(Digest, SHA256_DIGEST_SIZE);

    if (key_len <= SHA256_BLOCK_SIZE)
        NdisMoveMemory(K0, key, key_len);
    else
        RT_SHA256(key, key_len, K0);

    /* Exclusive-Or K0 with ipad */
    /* ipad: Inner pad; the byte x??36?? repeated B times. */
    for (index = 0; index < SHA256_BLOCK_SIZE; index++)
        K0[index] ^= 0x36;

    /* End of for */
    RT_SHA256_Init(sha_ctx1);
    /* H(K0^ipad) */

    _addr[0] = K0;
    _len[0] = SHA256_BLOCK_SIZE;

    for (i = 0; i < element_num; i++) {
        _addr[i + 1] = message[i];
        _len[i + 1] = message_len[i];
    }

    rt_sha256_vector(element_num + 1, _addr, _len, Digest);
    /* Exclusive-Or K0 with opad and remove ipad */
    /* opad: Outer pad; the byte x??5c?? repeated B times. */
    for (index = 0; index < SHA256_BLOCK_SIZE; index++)
        K0[index] ^= 0x36^0x5c;

    /* End of for */
    RT_SHA256_Init(sha_ctx2);
    /* H(K0^opad) */
    RT_SHA256_Append(sha_ctx2, K0, SHA256_BLOCK_SIZE);
    /* H( (K0^opad) || H((K0^ipad)||text) ) */
    RT_SHA256_Append(sha_ctx2, Digest, SHA256_DIGEST_SIZE);
    RT_SHA256_End(sha_ctx2, Digest);

    if (mac_len > SHA256_DIGEST_SIZE)
        NdisMoveMemory(mac, Digest, SHA256_DIGEST_SIZE);
    else
        NdisMoveMemory(mac, Digest, mac_len);

end:
    if (sha_ctx1)
        os_free_mem(sha_ctx1);
    if (sha_ctx2)
        os_free_mem(sha_ctx2);
    if (K0)
        os_free_mem(K0);
    if (Digest)
        os_free_mem(Digest);
}

#endif /* SHA256_SUPPORT */

#ifdef SHA384_SUPPORT
/*
========================================================================
Routine Description:
    HMAC using SHA256 hash function

Arguments:
    key             Secret key
    key_len         The length of the key in bytes
    message         Message context
    message_len     The length of message in bytes
    macLen          Request the length of message authentication code

Return Value:
    mac             Message authentication code

Note:
    None
========================================================================
*/
VOID RT_HMAC_SHA384(
    IN  const UINT8 Key[],
    IN  UINT KeyLen,
    IN  const UINT8 Message[],
    IN  UINT MessageLen,
    OUT UINT8 MAC[],
    IN  UINT MACLen)
{
    SHA384_CTX_STRUC *sha_ctx1;
    SHA384_CTX_STRUC *sha_ctx2;
    UINT8 *K0;
    UINT8 *Digest;
    UINT index;

    os_alloc_mem(NULL, (UCHAR **)&sha_ctx1, sizeof(SHA384_CTX_STRUC));
    os_alloc_mem(NULL, (UCHAR **)&sha_ctx2, sizeof(SHA384_CTX_STRUC));
    os_alloc_mem(NULL, (UCHAR **)&K0, SHA384_BLOCK_SIZE);
    os_alloc_mem(NULL, (UCHAR **)&Digest, SHA384_DIGEST_SIZE);

    if (!sha_ctx1 || !sha_ctx2 || !K0 || !Digest) {
        MTWF_DBG(NULL, DBG_CAT_SEC, CATSEC_ALG, DBG_LVL_ERROR, "Allocate memory failed!");
        goto end;
    }

    NdisZeroMemory(sha_ctx1, sizeof(SHA384_CTX_STRUC));
    NdisZeroMemory(sha_ctx2, sizeof(SHA384_CTX_STRUC));
    /*
     * If the length of K = B(Block size): K0 = K.
     * If the length of K > B: hash K to obtain an L byte string,
     * then append (B-L) zeros to create a B-byte string K0 (i.e., K0 = H(K) || 00...00).
     * If the length of K < B: append zeros to the end of K to create a B-byte string K0
     */
    NdisZeroMemory(K0, SHA384_BLOCK_SIZE);
    NdisZeroMemory(Digest, SHA384_DIGEST_SIZE);

    if (KeyLen <= SHA384_BLOCK_SIZE)
        NdisMoveMemory(K0, Key, KeyLen);
    else
        RT_SHA384(Key, KeyLen, K0);

    /* Exclusive-Or K0 with ipad */
    /* ipad: Inner pad; the byte x 36 repeated B times. */
    for (index = 0; index < SHA384_BLOCK_SIZE; index++)
        K0[index] ^= 0x36;

    /* End of for */
    RT_SHA384_Init(sha_ctx1);
    /* H(K0^ipad) */
    RT_SHA384_Append(sha_ctx1, K0, SHA384_BLOCK_SIZE);
    /* H((K0^ipad)||text) */
    RT_SHA384_Append(sha_ctx1, Message, MessageLen);
    RT_SHA384_End(sha_ctx1, Digest);

    /* Exclusive-Or K0 with opad and remove ipad */
    /* opad: Outer pad; the byte x 5c repeated B times. */
    for (index = 0; index < SHA384_BLOCK_SIZE; index++)
        K0[index] ^= 0x36^0x5c;

    /* End of for */
    RT_SHA384_Init(sha_ctx2);
    /* H(K0^opad) */
    RT_SHA384_Append(sha_ctx2, K0, SHA384_BLOCK_SIZE);
    /* H( (K0^opad) || H((K0^ipad)||text) ) */
    RT_SHA384_Append(sha_ctx2, Digest, SHA384_DIGEST_SIZE);
    RT_SHA384_End(sha_ctx2, Digest);

    if (MACLen > SHA384_DIGEST_SIZE)
        NdisMoveMemory(MAC, Digest, SHA384_DIGEST_SIZE);
    else
        NdisMoveMemory(MAC, Digest, MACLen);

end:
    if (sha_ctx1)
        os_free_mem(sha_ctx1);
    if (sha_ctx2)
        os_free_mem(sha_ctx2);
    if (K0)
        os_free_mem(K0);
    if (Digest)
        os_free_mem(Digest);
} /* End of RT_HMAC_SHA384 */

VOID RT_HMAC_SHA384_VECTOR(
    const UINT8 key[],
    IN UINT key_len,
    IN UCHAR element_num,
    IN const UINT8 *message[],
    IN UINT *message_len,
    OUT UINT8 mac[],
    IN UINT mac_len)
{
    SHA384_CTX_STRUC *sha_ctx1;
    SHA384_CTX_STRUC *sha_ctx2;
    UINT8 *K0;
    UINT8 *Digest;
    UINT index;
    const UCHAR *_addr[6];
    INT _len[6], i;

    os_alloc_mem(NULL, (UCHAR **)&sha_ctx1, sizeof(SHA384_CTX_STRUC));
    os_alloc_mem(NULL, (UCHAR **)&sha_ctx2, sizeof(SHA384_CTX_STRUC));
    os_alloc_mem(NULL, (UCHAR **)&K0, SHA384_BLOCK_SIZE);
    os_alloc_mem(NULL, (UCHAR **)&Digest, SHA384_DIGEST_SIZE);

    if (!sha_ctx1 || !sha_ctx2 || !K0 || !Digest) {
        MTWF_DBG(NULL, DBG_CAT_SEC, CATSEC_ALG, DBG_LVL_ERROR, "Allocate memory failed!");
        goto end;
    }

    NdisZeroMemory(sha_ctx1, sizeof(SHA384_CTX_STRUC));
    NdisZeroMemory(sha_ctx2, sizeof(SHA384_CTX_STRUC));
    /*
     * If the length of K = B(Block size): K0 = K.
     * If the length of K > B: hash K to obtain an L byte string,
     * then append (B-L) zeros to create a B-byte string K0 (i.e., K0 = H(K) || 00...00).
     * If the length of K < B: append zeros to the end of K to create a B-byte string K0
     */
    NdisZeroMemory(K0, SHA384_BLOCK_SIZE);
    NdisZeroMemory(Digest, SHA384_DIGEST_SIZE);

    if (key_len <= SHA384_BLOCK_SIZE)
        NdisMoveMemory(K0, key, key_len);
    else
        RT_SHA384(key, key_len, K0);

    /* Exclusive-Or K0 with ipad */
    /* ipad: Inner pad; the byte x??36?? repeated B times. */
    for (index = 0; index < SHA384_BLOCK_SIZE; index++)
        K0[index] ^= 0x36;

    /* End of for */
    RT_SHA384_Init(sha_ctx1);
    /* H(K0^ipad) */

    _addr[0] = K0;
    _len[0] = SHA384_BLOCK_SIZE;

    for (i = 0; i < element_num; i++) {
        _addr[i + 1] = message[i];
        _len[i + 1] = message_len[i];
    }

    rt_sha384_vector(element_num + 1, _addr, _len, Digest);
    /* Exclusive-Or K0 with opad and remove ipad */
    /* opad: Outer pad; the byte x??5c?? repeated B times. */
    for (index = 0; index < SHA384_BLOCK_SIZE; index++)
        K0[index] ^= 0x36^0x5c;

    /* End of for */
    RT_SHA384_Init(sha_ctx2);
    /* H(K0^opad) */
    RT_SHA384_Append(sha_ctx2, K0, SHA384_BLOCK_SIZE);
    /* H( (K0^opad) || H((K0^ipad)||text) ) */
    RT_SHA384_Append(sha_ctx2, Digest, SHA384_DIGEST_SIZE);
    RT_SHA384_End(sha_ctx2, Digest);

    if (mac_len > SHA384_DIGEST_SIZE)
        NdisMoveMemory(mac, Digest, SHA384_DIGEST_SIZE);
    else
        NdisMoveMemory(mac, Digest, mac_len);

end:
    if (sha_ctx1)
        os_free_mem(sha_ctx1);
    if (sha_ctx2)
        os_free_mem(sha_ctx2);
    if (K0)
        os_free_mem(K0);
    if (Digest)
        os_free_mem(Digest);
}

#endif /* SHA384_SUPPORT */

#ifdef SHA512_SUPPORT
/*
========================================================================
Routine Description:
    HMAC using SHA256 hash function

Arguments:
    key             Secret key
    key_len         The length of the key in bytes
    message         Message context
    message_len     The length of message in bytes
    macLen          Request the length of message authentication code

Return Value:
    mac             Message authentication code

Note:
    None
========================================================================
*/
VOID RT_HMAC_SHA512(
    IN  const UINT8 Key[],
    IN  UINT KeyLen,
    IN  const UINT8 Message[],
    IN  UINT MessageLen,
    OUT UINT8 MAC[],
    IN  UINT MACLen)
{
    SHA512_CTX_STRUC *sha_ctx1;
    SHA512_CTX_STRUC *sha_ctx2;
    UINT8 *K0;
    UINT8 *Digest;
    UINT index;

    os_alloc_mem(NULL, (UCHAR **)&sha_ctx1, sizeof(SHA512_CTX_STRUC));
    os_alloc_mem(NULL, (UCHAR **)&sha_ctx2, sizeof(SHA512_CTX_STRUC));
    os_alloc_mem(NULL, (UCHAR **)&K0, SHA512_BLOCK_SIZE);
    os_alloc_mem(NULL, (UCHAR **)&Digest, SHA512_DIGEST_SIZE);

    if (!sha_ctx1 || !sha_ctx2 || !K0 || !Digest) {
        MTWF_DBG(NULL, DBG_CAT_SEC, CATSEC_ALG, DBG_LVL_ERROR, "Allocate memory failed!");
        goto end;
    }

    NdisZeroMemory(sha_ctx1, sizeof(SHA512_CTX_STRUC));
    NdisZeroMemory(sha_ctx2, sizeof(SHA512_CTX_STRUC));
    /*
     * If the length of K = B(Block size): K0 = K.
     * If the length of K > B: hash K to obtain an L byte string,
     * then append (B-L) zeros to create a B-byte string K0 (i.e., K0 = H(K) || 00...00).
     * If the length of K < B: append zeros to the end of K to create a B-byte string K0
     */
    NdisZeroMemory(K0, SHA512_BLOCK_SIZE);
    NdisZeroMemory(Digest, SHA512_DIGEST_SIZE);

    if (KeyLen <= SHA512_BLOCK_SIZE)
        NdisMoveMemory(K0, Key, KeyLen);
    else
        RT_SHA512(Key, KeyLen, K0);

    /* Exclusive-Or K0 with ipad */
    /* ipad: Inner pad; the byte x 36 repeated B times. */
    for (index = 0; index < SHA512_BLOCK_SIZE; index++)
        K0[index] ^= 0x36;

    /* End of for */
    RT_SHA512_Init(sha_ctx1);
    /* H(K0^ipad) */
    RT_SHA512_Append(sha_ctx1, K0, SHA512_BLOCK_SIZE);
    /* H((K0^ipad)||text) */
    RT_SHA512_Append(sha_ctx1, Message, MessageLen);
    RT_SHA512_End(sha_ctx1, Digest);

    /* Exclusive-Or K0 with opad and remove ipad */
    /* opad: Outer pad; the byte x 5c repeated B times. */
    for (index = 0; index < SHA512_BLOCK_SIZE; index++)
        K0[index] ^= 0x36^0x5c;

    /* End of for */
    RT_SHA512_Init(sha_ctx2);
    /* H(K0^opad) */
    RT_SHA512_Append(sha_ctx2, K0, SHA512_BLOCK_SIZE);
    /* H( (K0^opad) || H((K0^ipad)||text) ) */
    RT_SHA512_Append(sha_ctx2, Digest, SHA512_DIGEST_SIZE);
    RT_SHA512_End(sha_ctx2, Digest);

    if (MACLen > SHA512_DIGEST_SIZE)
        NdisMoveMemory(MAC, Digest, SHA512_DIGEST_SIZE);
    else
        NdisMoveMemory(MAC, Digest, MACLen);

end:
    if (sha_ctx1)
        os_free_mem(sha_ctx1);
    if (sha_ctx2)
        os_free_mem(sha_ctx2);
    if (K0)
        os_free_mem(K0);
    if (Digest)
        os_free_mem(Digest);

} /* End of RT_HMAC_SHA512 */

VOID RT_HMAC_SHA512_VECTOR(
    const UINT8 key[],
    IN UINT key_len,
    IN UCHAR element_num,
    IN const UINT8 *message[],
    IN UINT *message_len,
    OUT UINT8 mac[],
    IN UINT mac_len)
{
    SHA512_CTX_STRUC *sha_ctx1;
    SHA512_CTX_STRUC *sha_ctx2;
    UINT8 *K0;
    UINT8 *Digest;
    UINT index;
    const UCHAR *_addr[6];
    INT _len[6], i;

    os_alloc_mem(NULL, (UCHAR **)&sha_ctx1, sizeof(SHA512_CTX_STRUC));
    os_alloc_mem(NULL, (UCHAR **)&sha_ctx2, sizeof(SHA512_CTX_STRUC));
    os_alloc_mem(NULL, (UCHAR **)&K0, SHA512_BLOCK_SIZE);
    os_alloc_mem(NULL, (UCHAR **)&Digest, SHA512_DIGEST_SIZE);

    if (!sha_ctx1 || !sha_ctx2 || !K0 || !Digest) {
        MTWF_DBG(NULL, DBG_CAT_SEC, CATSEC_ALG, DBG_LVL_ERROR, "Allocate memory failed!");
        goto end;
    }

    NdisZeroMemory(sha_ctx1, sizeof(SHA512_CTX_STRUC));
    NdisZeroMemory(sha_ctx2, sizeof(SHA512_CTX_STRUC));
    /*
     * If the length of K = B(Block size): K0 = K.
     * If the length of K > B: hash K to obtain an L byte string,
     * then append (B-L) zeros to create a B-byte string K0 (i.e., K0 = H(K) || 00...00).
     * If the length of K < B: append zeros to the end of K to create a B-byte string K0
     */
    NdisZeroMemory(K0, SHA512_BLOCK_SIZE);
    NdisZeroMemory(Digest, SHA512_DIGEST_SIZE);

    if (key_len <= SHA512_BLOCK_SIZE)
        NdisMoveMemory(K0, key, key_len);
    else
        RT_SHA512(key, key_len, K0);

    /* Exclusive-Or K0 with ipad */
    /* ipad: Inner pad; the byte x??36?? repeated B times. */
    for (index = 0; index < SHA512_BLOCK_SIZE; index++)
        K0[index] ^= 0x36;

    /* End of for */
    RT_SHA512_Init(sha_ctx1);
    /* H(K0^ipad) */

    _addr[0] = K0;
    _len[0] = SHA512_BLOCK_SIZE;

    for (i = 0; i < element_num; i++) {
        _addr[i + 1] = message[i];
        _len[i + 1] = message_len[i];
    }

    rt_sha512_vector(element_num + 1, _addr, _len, Digest);
    /* Exclusive-Or K0 with opad and remove ipad */
    /* opad: Outer pad; the byte x??5c?? repeated B times. */
    for (index = 0; index < SHA512_BLOCK_SIZE; index++)
        K0[index] ^= 0x36^0x5c;

    /* End of for */
    RT_SHA512_Init(sha_ctx2);
    /* H(K0^opad) */
    RT_SHA512_Append(sha_ctx2, K0, SHA512_BLOCK_SIZE);
    /* H( (K0^opad) || H((K0^ipad)||text) ) */
    RT_SHA512_Append(sha_ctx2, Digest, SHA512_DIGEST_SIZE);
    RT_SHA512_End(sha_ctx2, Digest);

    if (mac_len > SHA512_DIGEST_SIZE)
        NdisMoveMemory(mac, Digest, SHA512_DIGEST_SIZE);
    else
        NdisMoveMemory(mac, Digest, mac_len);

end:
    if (sha_ctx1)
        os_free_mem(sha_ctx1);
    if (sha_ctx2)
        os_free_mem(sha_ctx2);
    if (K0)
        os_free_mem(K0);
    if (Digest)
        os_free_mem(Digest);
}

#endif /* SHA512_SUPPORT */

#ifdef MD5_SUPPORT
/*
========================================================================
Routine Description:
    HMAC using MD5 hash function

Arguments:
    key             Secret key
    key_len         The length of the key in bytes
    message         Message context
    message_len     The length of message in bytes
    macLen          Request the length of message authentication code

Return Value:
    mac             Message authentication code

Note:
    None
========================================================================
*/
VOID RT_HMAC_MD5(
    IN  const UINT8 Key[],
    IN  UINT KeyLen,
    IN  const UINT8 Message[],
    IN  UINT MessageLen,
    OUT UINT8 MAC[],
    IN  UINT MACLen)
{
    MD5_CTX_STRUC *md5_ctx1;
    MD5_CTX_STRUC *md5_ctx2;
    UINT8 *K0;
    UINT8 *Digest;
    UINT index;

    os_alloc_mem(NULL, (UCHAR **)&md5_ctx1, sizeof(MD5_CTX_STRUC));
    os_alloc_mem(NULL, (UCHAR **)&md5_ctx2, sizeof(MD5_CTX_STRUC));
    os_alloc_mem(NULL, (UCHAR **)&K0, MD5_BLOCK_SIZE);
    os_alloc_mem(NULL, (UCHAR **)&Digest, MD5_DIGEST_SIZE);

    if (!md5_ctx1 || !md5_ctx2 || !K0 || !Digest) {
        MTWF_DBG(NULL, DBG_CAT_SEC, CATSEC_ALG, DBG_LVL_ERROR, "Allocate memory failed!");
        goto end;
    }

    NdisZeroMemory(md5_ctx1, sizeof(MD5_CTX_STRUC));
    NdisZeroMemory(md5_ctx2, sizeof(MD5_CTX_STRUC));
    /*
     * If the length of K = B(Block size): K0 = K.
     * If the length of K > B: hash K to obtain an L byte string,
     * then append (B-L) zeros to create a B-byte string K0 (i.e., K0 = H(K) || 00...00).
     * If the length of K < B: append zeros to the end of K to create a B-byte string K0
     */
    NdisZeroMemory(K0, MD5_BLOCK_SIZE);
    NdisZeroMemory(Digest, MD5_DIGEST_SIZE);

    if (KeyLen <= MD5_BLOCK_SIZE)
        NdisMoveMemory(K0, Key, KeyLen);
    else
        RT_MD5(Key, KeyLen, K0);

    /* Exclusive-Or K0 with ipad */
    /* ipad: Inner pad; the byte x 36 repeated B times. */
    for (index = 0; index < MD5_BLOCK_SIZE; index++)
        K0[index] ^= 0x36;

    /* End of for */
    RT_MD5_Init(md5_ctx1);
    /* H(K0^ipad) */
    RT_MD5_Append(md5_ctx1, K0, MD5_BLOCK_SIZE);
    /* H((K0^ipad)||text) */
    RT_MD5_Append(md5_ctx1, Message, MessageLen);
    RT_MD5_End(md5_ctx1, Digest);

    /* Exclusive-Or K0 with opad and remove ipad */
    /* opad: Outer pad; the byte x 5c repeated B times. */
    for (index = 0; index < MD5_BLOCK_SIZE; index++)
        K0[index] ^= 0x36^0x5c;

    /* End of for */
    RT_MD5_Init(md5_ctx2);
    /* H(K0^opad) */
    RT_MD5_Append(md5_ctx2, K0, MD5_BLOCK_SIZE);
    /* H( (K0^opad) || H((K0^ipad)||text) ) */
    RT_MD5_Append(md5_ctx2, Digest, MD5_DIGEST_SIZE);
    RT_MD5_End(md5_ctx2, Digest);

    if (MACLen > MD5_DIGEST_SIZE)
        NdisMoveMemory(MAC, Digest, MD5_DIGEST_SIZE);
    else
        NdisMoveMemory(MAC, Digest, MACLen);

end:
    if (md5_ctx1)
        os_free_mem(md5_ctx1);
    if (md5_ctx2)
        os_free_mem(md5_ctx2);
    if (K0)
        os_free_mem(K0);
    if (Digest)
        os_free_mem(Digest);
} /* End of RT_HMAC_SHA256 */
#endif /* MD5_SUPPORT */


#endif /*#ifndef RT_CFG80211_SUPPORT*/
/* End of crypt_hmac.c */
```


---

## 2. crypt_md5.c

**路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/security/crypt_md5.c`
**行数**: 348 行

### 概述

基于 RFC 1321 实现 MD5 消息摘要算法。采用标准四大轮（ROUND1~ROUND4），每轮 16 个步骤，共 64 步。

### 宏与常量

- `F(x, y, z)` — 轮 1 函数 `(x & y) | (~x & z)`
- `G(x, y, z)` — 轮 2 函数 `(x & z) | (y & ~z)`
- `H(x, y, z)` — 轮 3 函数 `x ^ y ^ z`
- `I(x, y, z)` — 轮 4 函数 `y ^ (x | ~z)`
- `ROTL32(x, n)` — 32 位循环左移
- 默认初始向量 `MD5_DefaultHashValue[4]`：
  - `0x67452301`, `0xefcdab89`, `0x98badcfe`, `0x10325476`

### 核心函数

| 函数 | 行号 | 说明 |
|---|---|---|
| `RT_MD5_Init` | 86–93 | 初始化上下文：设置 IV、清零 Block、重置长度 |
| `RT_MD5_Hash` | 111–221 | 单块（512 位）压缩，含 4 轮 64 步 |
| `RT_MD5_Append` | 242–268 | 按 64 字节分块追加消息 |
| `RT_MD5_End` | 288–313 | 填充（bit 1 + 长度编码为 64 位），输出摘要 |
| `RT_MD5` | 332–343 | 一次性 MD5 封装：Init → Append → End |

### 填充规则

1. 追加 0x80 位（1 bit 后补 0）
2. 若 BlockLen > 55（即不足 8 字节放长度），先哈希当前块
3. 在偏移 56 处写入 8 字节消息位长（小端）
4. 最后一块哈希

### 字节序

所有 `UINT32` 运算后使用 `cpu2le32()` 转换为小端输出；消息位长使用 `cpu2le64()`。

### 源文件完整内容

```c
/*
 * Copyright (c) [2020], MediaTek Inc. All rights reserved.
 *
 * This software/firmware and related documentation ("MediaTek Software") are
 * protected under relevant copyright laws.
 * The information contained herein is confidential and proprietary to
 * MediaTek Inc. and/or its licensors.
 * Except as otherwise provided in the applicable licensing terms with
 * MediaTek Inc. and/or its licensors, any reproduction, modification, use or
 * disclosure of MediaTek Software, and information contained herein, in whole
 * or in part, shall be strictly prohibited.
*/
/****************************************************************************
 ***************************************************************************/
#ifndef RT_CFG80211_SUPPORT
/****************************************************************************
    Module Name:
    MD5

    Abstract:
    RFC1321: The MD5 Message-Digest Algorithm

    Revision History:
    Who         When            What
    --------    ----------      ------------------------------------------
    Eddy        2008/11/24      Create md5
***************************************************************************/

#include "rt_config.h"


#ifdef MD5_SUPPORT
/*
 * F, G, H and I are basic MD5 functions.
 */
#define F(x, y, z) (((x) & (y)) | ((~x) & (z)))
#define G(x, y, z) (((x) & (z)) | ((y) & (~z)))
#define H(x, y, z) ((x) ^ (y) ^ (z))
#define I(x, y, z) ((y) ^ ((x) | (~z)))

#define ROTL(x, n, w) ((x << n) | (x >> (w - n)))
#define ROTL32(x, n) ROTL(x, n, 32) /* 32 bits word */

#define ROUND1(a, b, c, d, x, s, ac) {
            (a) += F((b), (c), (d)) + (x) + (UINT32)(ac);
            (a)  = ROTL32((a), (s));
            (a) += (b);
        }
#define ROUND2(a, b, c, d, x, s, ac) {
            (a) += G((b), (c), (d)) + (x) + (UINT32)(ac);
            (a)  = ROTL32((a), (s));
            (a) += (b);
        }
#define ROUND3(a, b, c, d, x, s, ac) {
            (a) += H((b), (c), (d)) + (x) + (UINT32)(ac);
            (a)  = ROTL32((a), (s));
            (a) += (b);
        }
#define ROUND4(a, b, c, d, x, s, ac) {
            (a) += I((b), (c), (d)) + (x) + (UINT32)(ac);
            (a)  = ROTL32((a), (s));
            (a) += (b);
        }
static const UINT32 MD5_DefaultHashValue[4] = {
    0x67452301UL, 0xefcdab89UL, 0x98badcfeUL, 0x10325476UL
};
#endif /* MD5_SUPPORT */


#ifdef MD5_SUPPORT
/*
========================================================================
Routine Description:
    Initial Md5_CTX_STRUC

Arguments:
    pMD5_CTX        Pointer to Md5_CTX_STRUC

Return Value:
    None

Note:
    None
========================================================================
*/
VOID RT_MD5_Init(
    IN  MD5_CTX_STRUC * pMD5_CTX)
{
    NdisMoveMemory(pMD5_CTX->HashValue, MD5_DefaultHashValue, sizeof(MD5_DefaultHashValue));
    NdisZeroMemory(pMD5_CTX->Block, MD5_BLOCK_SIZE);
    pMD5_CTX->BlockLen   = 0;
    pMD5_CTX->MessageLen = 0;
} /* End of RT_MD5_Init */


/*
========================================================================
Routine Description:
    MD5 computation for one block (512 bits)

Arguments:
    pMD5_CTX        Pointer to Md5_CTX_STRUC

Return Value:
    None

Note:
    T[i] := floor(abs(sin(i + 1)) * (2 pow 32)), i is number of round
========================================================================
*/
VOID RT_MD5_Hash(
    IN  MD5_CTX_STRUC * pMD5_CTX)
{
    UINT32 X_i;
    UINT32 X[16];
    UINT32 a, b, c, d;
    /* Prepare the message schedule, {X_i} */
    NdisMoveMemory(X, pMD5_CTX->Block, MD5_BLOCK_SIZE);

    for (X_i = 0; X_i < 16; X_i++)
        X[X_i] = cpu2le32(X[X_i]); /* Endian Swap */

    /* End of for */
    /* MD5 hash computation */
    /* Initialize the working variables */
    a = pMD5_CTX->HashValue[0];
    b = pMD5_CTX->HashValue[1];
    c = pMD5_CTX->HashValue[2];
    d = pMD5_CTX->HashValue[3];
    /*
     *  Round 1
     *  Let [abcd k s i] denote the operation
     *  a = b + ((a + F(b,c,d) + X[k] + T[i]) <<< s)
     */
    ROUND1(a, b, c, d, X[0],  7, 0xd76aa478); /* 1 */
    ROUND1(d, a, b, c, X[1], 12, 0xe8c7b756); /* 2 */
    ROUND1(c, d, a, b, X[2], 17, 0x242070db); /* 3 */
    ROUND1(b, c, d, a, X[3], 22, 0xc1bdceee); /* 4 */
    ROUND1(a, b, c, d, X[4],  7, 0xf57c0faf); /* 5 */
    ROUND1(d, a, b, c, X[5], 12, 0x4787c62a); /* 6 */
    ROUND1(c, d, a, b, X[6], 17, 0xa8304613); /* 7 */
    ROUND1(b, c, d, a, X[7], 22, 0xfd469501); /* 8 */
    ROUND1(a, b, c, d, X[8],  7, 0x698098d8); /* 9 */
    ROUND1(d, a, b, c, X[9], 12, 0x8b44f7af); /* 10 */
    ROUND1(c, d, a, b, X[10], 17, 0xffff5bb1); /* 11 */
    ROUND1(b, c, d, a, X[11], 22, 0x895cd7be); /* 12 */
    ROUND1(a, b, c, d, X[12],  7, 0x6b901122); /* 13 */
    ROUND1(d, a, b, c, X[13], 12, 0xfd987193); /* 14 */
    ROUND1(c, d, a, b, X[14], 17, 0xa679438e); /* 15 */
    ROUND1(b, c, d, a, X[15], 22, 0x49b40821); /* 16 */
    /*
     *  Round 2
     *  Let [abcd k s i] denote the operation
     *  a = b + ((a + G(b,c,d) + X[k] + T[i]) <<< s)
     */
    ROUND2(a, b, c, d, X[1],  5, 0xf61e2562); /* 17 */
    ROUND2(d, a, b, c, X[6],  9, 0xc040b340); /* 18 */
    ROUND2(c, d, a, b, X[11], 14, 0x265e5a51); /* 19 */
    ROUND2(b, c, d, a, X[0], 20, 0xe9b6c7aa); /* 20 */
    ROUND2(a, b, c, d, X[5],  5, 0xd62f105d); /* 21 */
    ROUND2(d, a, b, c, X[10],  9,  0x2441453); /* 22 */
    ROUND2(c, d, a, b, X[15], 14, 0xd8a1e681); /* 23 */
    ROUND2(b, c, d, a, X[4], 20, 0xe7d3fbc8); /* 24 */
    ROUND2(a, b, c, d, X[9],  5, 0x21e1cde6); /* 25 */
    ROUND2(d, a, b, c, X[14],  9, 0xc33707d6); /* 26 */
    ROUND2(c, d, a, b, X[3], 14, 0xf4d50d87); /* 27 */
    ROUND2(b, c, d, a, X[8], 20, 0x455a14ed); /* 28 */
    ROUND2(a, b, c, d, X[13],  5, 0xa9e3e905); /* 29 */
    ROUND2(d, a, b, c, X[2],  9, 0xfcefa3f8); /* 30 */
    ROUND2(c, d, a, b, X[7], 14, 0x676f02d9); /* 31 */
    ROUND2(b, c, d, a, X[12], 20, 0x8d2a4c8a); /* 32 */
    /*
     *  Round 3
     *  Let [abcd k s t] denote the operation
     *  a = b + ((a + H(b,c,d) + X[k] + T[i]) <<< s)
     */
    ROUND3(a, b, c, d, X[5],  4, 0xfffa3942); /* 33 */
    ROUND3(d, a, b, c, X[8], 11, 0x8771f681); /* 34 */
    ROUND3(c, d, a, b, X[11], 16, 0x6d9d6122); /* 35 */
    ROUND3(b, c, d, a, X[14], 23, 0xfde5380c); /* 36 */
    ROUND3(a, b, c, d, X[1],  4, 0xa4beea44); /* 37 */
    ROUND3(d, a, b, c, X[4], 11, 0x4bdecfa9); /* 38 */
    ROUND3(c, d, a, b, X[7], 16, 0xf6bb4b60); /* 39 */
    ROUND3(b, c, d, a, X[10], 23, 0xbebfbc70); /* 40 */
    ROUND3(a, b, c, d, X[13],  4, 0x289b7ec6); /* 41 */
    ROUND3(d, a, b, c, X[0], 11, 0xeaa127fa); /* 42 */
    ROUND3(c, d, a, b, X[3], 16, 0xd4ef3085); /* 43 */
    ROUND3(b, c, d, a, X[6], 23,  0x4881d05); /* 44 */
    ROUND3(a, b, c, d, X[9],  4, 0xd9d4d039); /* 45 */
    ROUND3(d, a, b, c, X[12], 11, 0xe6db99e5); /* 46 */
    ROUND3(c, d, a, b, X[15], 16, 0x1fa27cf8); /* 47 */
    ROUND3(b, c, d, a, X[2], 23, 0xc4ac5665); /* 48 */
    /*
     *  Round 4
     *  Let [abcd k s t] denote the operation
     *  a = b + ((a + I(b,c,d) + X[k] + T[i]) <<< s)
     */
    ROUND4(a, b, c, d, X[0],  6, 0xf4292244); /* 49 */
    ROUND4(d, a, b, c, X[7], 10, 0x432aff97); /* 50 */
    ROUND4(c, d, a, b, X[14], 15, 0xab9423a7); /* 51 */
    ROUND4(b, c, d, a, X[5], 21, 0xfc93a039); /* 52 */
    ROUND4(a, b, c, d, X[12],  6, 0x655b59c3); /* 53 */
    ROUND4(d, a, b, c, X[3], 10, 0x8f0ccc92); /* 54 */
    ROUND4(c, d, a, b, X[10], 15, 0xffeff47d); /* 55 */
    ROUND4(b, c, d, a, X[1], 21, 0x85845dd1); /* 56 */
    ROUND4(a, b, c, d, X[8],  6, 0x6fa87e4f); /* 57 */
    ROUND4(d, a, b, c, X[15], 10, 0xfe2ce6e0); /* 58 */
    ROUND4(c, d, a, b, X[6], 15, 0xa3014314); /* 59 */
    ROUND4(b, c, d, a, X[13], 21, 0x4e0811a1); /* 60 */
    ROUND4(a, b, c, d, X[4],  6, 0xf7537e82); /* 61 */
    ROUND4(d, a, b, c, X[11], 10, 0xbd3af235); /* 62 */
    ROUND4(c, d, a, b, X[2], 15, 0x2ad7d2bb); /* 63 */
    ROUND4(b, c, d, a, X[9], 21, 0xeb86d391); /* 64 */
    /* Compute the i^th intermediate hash value H^(i) */
    pMD5_CTX->HashValue[0] += a;
    pMD5_CTX->HashValue[1] += b;
    pMD5_CTX->HashValue[2] += c;
    pMD5_CTX->HashValue[3] += d;
    NdisZeroMemory(pMD5_CTX->Block, MD5_BLOCK_SIZE);
    pMD5_CTX->BlockLen = 0;
} /* End of RT_MD5_Hash */


/*
========================================================================
Routine Description:
    The message is appended to block. If block size > 64 bytes, the MD5_Hash
will be called.

Arguments:
    pMD5_CTX        Pointer to MD5_CTX_STRUC
    message         Message context
    messageLen      The length of message in bytes

Return Value:
    None

Note:
    None
========================================================================
*/
VOID RT_MD5_Append(
    IN  MD5_CTX_STRUC * pMD5_CTX,
    IN  const UINT8 Message[],
    IN  UINT MessageLen)
{
    UINT appendLen = 0;
    UINT diffLen = 0;

    while (appendLen != MessageLen) {
        diffLen = MessageLen - appendLen;

        if ((pMD5_CTX->BlockLen + diffLen) < MD5_BLOCK_SIZE) {
            NdisMoveMemory(pMD5_CTX->Block + pMD5_CTX->BlockLen,
                           Message + appendLen, diffLen);
            pMD5_CTX->BlockLen += diffLen;
            appendLen += diffLen;
        } else {
            NdisMoveMemory(pMD5_CTX->Block + pMD5_CTX->BlockLen,
                           Message + appendLen, MD5_BLOCK_SIZE - pMD5_CTX->BlockLen);
            appendLen += (MD5_BLOCK_SIZE - pMD5_CTX->BlockLen);
            pMD5_CTX->BlockLen = MD5_BLOCK_SIZE;
            RT_MD5_Hash(pMD5_CTX);
        } /* End of if */
    } /* End of while */

    pMD5_CTX->MessageLen += MessageLen;
} /* End of RT_MD5_Append */


/*
========================================================================
Routine Description:
    1. Append bit 1 to end of the message
    2. Append the length of message in rightmost 64 bits
    3. Transform the Hash Value to digest message

Arguments:
    pMD5_CTX        Pointer to MD5_CTX_STRUC

Return Value:
    digestMessage   Digest message

Note:
    None
========================================================================
*/
VOID RT_MD5_End(
    IN  MD5_CTX_STRUC * pMD5_CTX,
    OUT UINT8 DigestMessage[])
{
    UINT index;
    UINT64 message_length_bits;
    /* append 1 bits to end of the message */
    NdisFillMemory(pMD5_CTX->Block + pMD5_CTX->BlockLen, 1, 0x80);

    /* 55 = 64 - 8 - 1: append 1 bit(1 byte) and message length (8 bytes) */
    if (pMD5_CTX->BlockLen > 55)
        RT_MD5_Hash(pMD5_CTX);

    /* End of if */
    /* Append the length of message in rightmost 64 bits */
    message_length_bits = pMD5_CTX->MessageLen*8;
    message_length_bits = cpu2le64(message_length_bits);
    NdisMoveMemory(&pMD5_CTX->Block[56], &message_length_bits, 8);
    RT_MD5_Hash(pMD5_CTX);

    /* Return message digest, transform the UINT32 hash value to bytes */
    for (index = 0; index < 4; index++)
        pMD5_CTX->HashValue[index] = cpu2le32(pMD5_CTX->HashValue[index]);

    NdisMoveMemory(DigestMessage, pMD5_CTX->HashValue, MD5_DIGEST_SIZE);
} /* End of RT_MD5_End */


/*
========================================================================
Routine Description:
    MD5 algorithm

Arguments:
    message         Message context
    messageLen      The length of message in bytes

Return Value:
    digestMessage   Digest message

Note:
    None
========================================================================
*/
VOID RT_MD5(
    IN  const UINT8 Message[],
    IN  UINT MessageLen,
    OUT UINT8 DigestMessage[])
{
    MD5_CTX_STRUC md5_ctx;

    NdisZeroMemory(&md5_ctx, sizeof(MD5_CTX_STRUC));
    RT_MD5_Init(&md5_ctx);
    RT_MD5_Append(&md5_ctx, Message, MessageLen);
    RT_MD5_End(&md5_ctx, DigestMessage);
} /* End of RT_MD5 */
#endif /* MD5_SUPPORT */


/* End of crypt_md5.c */
#endif /* RT_CFG80211_SUPPORT */
```


---

## 3. mlo_sec.c

**路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/security/mlo_sec.c`
**行数**: 226 行

### 概述

MLO（Multi-Link Operation）安全相关函数，在 `#ifdef DOT11_EHT_BE` 下编译。负责构建和解析 MLO Link KDE、GTK KDE、IGTK KDE、BIGTK KDE 帧结构。

### 核心函数

| 函数 | 行号 | 说明 |
|---|---|---|
| `build_mlo_link_kde` | 23–62 | 构建 MLO Link KDE（含 RSNE + RSNXE） |
| `parse_mlo_link_kde` | 64–109 | 解析 MLO Link KDE，提取 link_id、link_mac、rsne、rsnxe |
| `build_mlo_gtk_kde` | 111–146 | 构建 MLO GTK KDE（含 TSC + GTK Key） |
| `build_mlo_igtk_kde` | 149–182 | 构建 MLO IGTK KDE（PMF 管理帧保护），`#ifdef DOT11W_PMF_SUPPORT` |
| `build_mlo_bigtk_kde` | 186–223 | 构建 MLO BIGTK KDE（信标保护），`#ifdef BCN_PROTECTION_SUPPORT` |

### KDE 帧布局

- **MLO Link KDE** (`KDE_MLO_LINK`): Header 6 字节 + link_info(1) + link_mac(6) + [RSNE] + [RSNXE]
- **MLO GTK KDE** (`KDE_MLO_GTK`): Header 6 字节 + KeyId\|LinkId(1) + TSC(6) + GTK(n)
- **MLO IGTK KDE** (`KDE_MLO_IGTK`): Header 6 字节 + KeyIdx(1) + pad(1) + IPN(6) + LinkId\|pad(1) + IGTK(n)
- **MLO BIGTK KDE** (`KDE_MLO_BIGTK`): Header 6 字节 + KeyIdx(1) + pad(1) + TSC(6) + LinkId\|pad(1) + BIGTK(n)

### 关键依赖

- `WPA_ConstructKdeHdr()` — 构造 KDE IEEE 802.11 头部
- `AsicGetTxTsc()` — 从硬件获取 TSC（TKIP Sequence Counter）
- `build_rsnxe_ie()` — 构建 RSNXE 信息元素
- `struct _SECURITY_CONFIG` / `PMF_CFG` / `bcn_protection_cfg` 等安全配置结构

### 编译控制

- `#ifdef DOT11_EHT_BE` — 整个文件的作用域
- `#ifdef DOT11W_PMF_SUPPORT` — IGTK 构建
- `#ifdef BCN_PROTECTION_SUPPORT` — BIGTK 构建

### 源文件完整内容

```c
/*
 ***************************************************************************
 * MediaTek Inc.
 * 4F, No. 2 Technology 5th Rd.
 * Science-based Industrial Park
 * Hsin-chu, Taiwan, R.O.C.
 *
 * (c) Copyright 1997-2019, MediaTek, Inc.
 *
 * All rights reserved. MediaTek source code is an unpublished work and the
 * use of a copyright notice does not imply otherwise. This source code
 * contains confidential trade secret material of MediaTek. Any attempt
 * or participation in deciphering, decoding, reverse engineering or in any
 * way altering the source code is stricitly prohibited, unless the prior
 * written consent of MediaTek Technology, Inc. is obtained.
 ***************************************************************************

*/
#ifndef RT_CFG80211_SUPPORT
#include "rt_config.h"

#ifdef DOT11_EHT_BE
u8 *build_mlo_link_kde(
    IN struct _MAC_TABLE_ENTRY *entry,
    IN u8 link_id,
    IN u8 *buf,
    OUT ULONG * offset)
{
    uint8_t len = 13;
    uint8_t rsnxe_len = 0;
    struct _SECURITY_CONFIG *sae_group;

    sae_group = &entry->wdev->SecConfig;

    buf[len] = sae_group->RSNE_EID[1][0];
    len += 1;
    buf[len] = sae_group->BCN_RSNE_Len[1];
    len += 1;

    NdisMoveMemory(buf + len, &sae_group->BCN_RSNE_Content[1][0], sae_group->BCN_RSNE_Len[1]);
    len += sae_group->BCN_RSNE_Len[1];

    rsnxe_len = build_rsnxe_ie(entry->wdev, sae_group, buf + len);
    len += rsnxe_len;

    WPA_ConstructKdeHdr(KDE_MLO_LINK, len - 6, buf);

    /* Link information */
    *(buf + 6) = link_id;

    if (sae_group->BCN_RSNE_Len[1])
        *(buf + 6) |= (1 << 4);

    if (rsnxe_len)
        *(buf + 6) |= (1 << 5);

    NdisMoveMemory(buf + 7, entry->wdev->if_addr, MAC_ADDR_LEN);

    *offset += len;

    return buf + len;
}

int parse_mlo_link_kde(
    IN u8 *buf,
    IN u32 buf_len,
    OUT u8 *link_id,
    OUT u8 **link_mac,
    OUT u8 **rsne,
    OUT u8 **rsnxe)
{
    EID_STRUCT *eid;
    u8 is_rsne_existed;
    u8 is_rsnxe_existed;

    if (buf_len < 7) {
        MTWF_DBG(NULL, DBG_CAT_SEC, CATSEC_MLO, DBG_LVL_DEBUG,
            "wrong kde len %d\n", buf_len);
        return -1;
    }

    is_rsne_existed = (buf[0] & 0x10) ? TRUE : FALSE;
    is_rsnxe_existed = (buf[0] & 0x20) ? TRUE : FALSE;

    if (link_id)
        *link_id = buf[0] & 0xf;

    if (link_mac)
        *link_mac = buf + 1;

    if (rsne) {
        if (!is_rsne_existed)
            *rsne = NULL;
        else
            *rsne = buf + 1 + MAC_ADDR_LEN;
    }

    if (rsnxe) {
        if (!is_rsnxe_existed)
            *rsnxe = NULL;
        else if (is_rsne_existed) {
            eid = (EID_STRUCT *)buf + 1 + MAC_ADDR_LEN;
            *rsnxe = buf + 1 + MAC_ADDR_LEN + eid->Len + 2;
        } else
            *rsnxe = buf + 1 + MAC_ADDR_LEN;
    }

    return 0;
}

u8 *build_mlo_gtk_kde(
    IN struct _MAC_TABLE_ENTRY *entry,
    IN u8 link_id,
    IN u8 *buf,
    OUT ULONG * offset)
{
    UINT32 pn_type_mask = TSC_TYPE_GTK_PN_MASK;
    u8 tx_tsc[LEN_WPA_TSC] = {0};
    uint8_t gtk_len = 0;
    struct _SECURITY_CONFIG *sae_group;

    sae_group = &entry->wdev->SecConfig;

    /* Decide the GTK length */
    if (IS_CIPHER_CCMP128(sae_group->GroupCipher))
        gtk_len = LEN_CCMP128_TK;
    else if (IS_CIPHER_CCMP256(sae_group->GroupCipher))
        gtk_len = LEN_CCMP256_TK;
    else if (IS_CIPHER_GCMP128(sae_group->GroupCipher))
        gtk_len = LEN_GCMP128_TK;
    else if (IS_CIPHER_GCMP256(sae_group->GroupCipher))
        gtk_len = LEN_GCMP256_TK;

    WPA_ConstructKdeHdr(KDE_MLO_GTK, gtk_len + 7, buf);

    *(buf + 6) = (sae_group->GroupKeyId & 0x03) | (link_id << 4);

    /* Get Group TxTsc form Asic*/
    AsicGetTxTsc((struct _RTMP_ADAPTER *)entry->pAd, entry->wdev, pn_type_mask, tx_tsc);

    NdisMoveMemory(buf + 7, tx_tsc, LEN_WPA_TSC);
    NdisMoveMemory(buf + 13, sae_group->GTK, gtk_len);
    *offset += 13 + gtk_len;

    return buf + 13 + gtk_len;
}

#ifdef DOT11W_PMF_SUPPORT
u8 *build_mlo_igtk_kde(
    IN struct _MAC_TABLE_ENTRY *entry,
    IN u8 link_id,
    IN u8 *buf,
    OUT ULONG * offset)
{
    uint8_t igtk_len = LEN_BIP128_IGTK;
    struct _SECURITY_CONFIG *sae_group;
    struct _PMF_CFG *pmf_cfg;
    uint8_t idx = 0;

    sae_group = &entry->wdev->SecConfig;
    pmf_cfg = &sae_group->PmfCfg;
    idx = (pmf_cfg->IGTK_KeyIdx == 4) ? 0 : 1;

    /* Decide the IGTK length */
    if (IS_CIPHER_BIP_CMAC128(pmf_cfg->igtk_cipher)
        || IS_CIPHER_BIP_GMAC128(pmf_cfg->igtk_cipher))
        igtk_len = LEN_BIP128_IGTK;
    else if (IS_CIPHER_BIP_CMAC256(pmf_cfg->igtk_cipher)
        || IS_CIPHER_BIP_GMAC256(pmf_cfg->igtk_cipher))
        igtk_len = LEN_BIP256_IGTK;

    WPA_ConstructKdeHdr(KDE_MLO_IGTK, igtk_len + 9, buf);

    *(buf + 6) = pmf_cfg->IGTK_KeyIdx;
    NdisMoveMemory(buf + 8, &pmf_cfg->IPN[idx][0], LEN_WPA_TSC);
    *(buf + 14) = (link_id << 4);

    NdisMoveMemory(buf + 15, pmf_cfg->IGTK, igtk_len);
    *offset += 15 + igtk_len;

    return buf + 15 + igtk_len;
}
#endif

#ifdef BCN_PROTECTION_SUPPORT
u8 *build_mlo_bigtk_kde(
    IN struct _MAC_TABLE_ENTRY *entry,
    IN u8 link_id,
    IN u8 *buf,
    OUT ULONG * offset)
{
    uint8_t bigtk_len = LEN_BIP128_IGTK;
    struct _SECURITY_CONFIG *sae_group;
    struct bcn_protection_cfg *bcn_prot_cfg = NULL;
    uint8_t idx = 0;
    UINT32 pn_type_mask = TSC_TYPE_BIGTK_PN_MASK;
    u8 tx_tsc[LEN_WPA_TSC] = {0};

    sae_group = &entry->wdev->SecConfig;
    bcn_prot_cfg = &sae_group->bcn_prot_cfg;
    idx = (bcn_prot_cfg->bigtk_key_idx == 6) ? 0 : 1;

    /* Decide the IGTK length */
    if (IS_CIPHER_BIP_CMAC128(bcn_prot_cfg->bigtk_cipher)
        || IS_CIPHER_BIP_GMAC128(bcn_prot_cfg->bigtk_cipher))
        bigtk_len = LEN_BIP128_IGTK;
    else if (IS_CIPHER_BIP_CMAC256(bcn_prot_cfg->bigtk_cipher)
        || IS_CIPHER_BIP_GMAC256(bcn_prot_cfg->bigtk_cipher))
        bigtk_len = LEN_BIP256_IGTK;

    WPA_ConstructKdeHdr(KDE_MLO_BIGTK, bigtk_len + 9, buf);

    *(buf + 6) = bcn_prot_cfg->bigtk_key_idx;
    /* Get Group TxTsc form Asic*/
    AsicGetTxTsc((struct _RTMP_ADAPTER *)entry->pAd, entry->wdev, pn_type_mask, tx_tsc);
    NdisMoveMemory(buf + 8, tx_tsc, LEN_WPA_TSC);
    *(buf + 14) = (link_id << 4);

    NdisMoveMemory(buf + 15, bcn_prot_cfg->bigtk, bigtk_len);
    *offset += 15 + bigtk_len;

    return (buf + 15 + bigtk_len);
}
#endif
#endif /* RT_CFG80211_SUPPORT */
#endif
```


---

## 4. owe.c

**路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/security/wpa3/owe.c`
**行数**: 576 行

### 概述

OWE（Opportunistic Wireless Encryption，RFC 8110）实现，使用 ECDH（椭圆曲线 Diffie-Hellman）密钥交换协议，支持 P-256、P-384、P-521 三条曲线。分 STA 和 AP 两套逻辑。

### 核心函数

| 函数 | 行号 | 说明 |
|---|---|---|
| `owe_process_peer_pubkey` | 16–50 | 验证对端公钥是否在曲线上，转换并存储 |
| `owe_calculate_secret` | 52–76 | 执行 ECDH 点乘，计算共享密钥（secret 的 x 坐标） |
| `get_owe_pub_key` | 78–81 | 获取自身公钥 |
| `owe_calculate_pmkid` | 83–147 | 基于 C\|A 哈希计算 OWE PMKID（SHA256/SHA384） |
| `process_ecdh_element` | 149–316 | **核心函数**：处理 OWE ECDH 信息元素（IE），完成密钥派生（HMAC + HKDF-expand） |
| `init_owe_group` | 318–349 | 初始化椭圆曲线组，生成 ECC 密钥对 |
| `build_owe_dh_ie` | 351–404 | 构造 OWE Diffie-Hellman IE（Extension IE） |
| `deinit_owe_group` | 406–434 | 释放 OWE 椭圆曲线组资源 |
| `owe_pmkid_ecdh_process` | 437–495 | AP 侧 PMKID 缓存查找与 ECDH 处理入口，`#ifdef CONFIG_AP_SUPPORT` |
| `extract_pair_owe_bss_info` | 499–534 | 解析 OWE 过渡模式 BSSID/SSID/信道信息 |
| `wext_send_owe_trans_chan_event` | 537–573 | STA 侧 OWE 过渡信道事件上报，`#ifdef CONFIG_STA_SUPPORT` |

### 密钥派生流程（`process_ecdh_element`）

1. 解析对端 IE 获取 group 和公钥
2. `init_owe_group()` — 初始化曲线并生成 ECC 密钥对（`ecc_gen_key`）
3. `owe_process_peer_pubkey()` — 验证公钥合法性
4. `owe_calculate_secret()` — `ECC_POINT_MUL` 点乘 → 共享秘密
5. `owe_calculate_pmkid()` — `rt_sha256_vector` / `rt_sha384_vector` 计算 PMKID
6. 构造 `hkey = (C|A|group)` 或 `(A|C|group)` 取决于 MSG 类型
7. `RT_HMAC_SHA256` / `RT_HMAC_SHA384` → PRK
8. `HKDF_expand_sha256` / `HKDF_expand_sha384` 以标签 `"OWE Key Generation"` 导出 PMK

### 支持的椭圆曲线组

| 宏 | 值 | 哈希算法 | PMK 长度 |
|---|---|---|---|
| `ECDH_GROUP_256` | 0x0017 (P-256) | SHA256 | `LEN_PMK` (32) |
| `ECDH_GROUP_384` | 0x0018 (P-384) | SHA384 | `LEN_PMK_SHA384` (48) |
| `ECDH_GROUP_521` | 0x0019 (P-521) | SHA512 | 当前返回 `MLME_FINITE_CYCLIC_GROUP_NOT_SUPPORTED` |

### 密钥派生常量

- PRK 长度 = 对应哈希的 Digest Size
- HKDF label = `"OWE Key Generation"`（18 字节，不含 null 终止符）

### OWE 过渡模式

`extract_pair_owe_bss_info` 解析 OWE 过渡 IE 中的配对 BSSID、SSID 和可选的 Operating Class / Channel 信息。`wext_send_owe_trans_chan_event` 通过 `RT_WLAN_EVENT_CUSTOM` 向上层发送过渡信道变更事件。

### 编译控制

- `#ifdef CONFIG_OWE_SUPPORT` — 最外层
- `#ifdef CONFIG_AP_SUPPORT` — AP 侧 `owe_pmkid_ecdh_process`
- `#ifdef CONFIG_STA_SUPPORT` — STA 侧 `wext_send_owe_trans_chan_event`

### 源文件完整内容

```c
#ifdef CONFIG_OWE_SUPPORT
#ifndef RT_CFG80211_SUPPORT
#include "rt_config.h"
#include "security/ecc.h"
#include "security/crypt_sha2.h"
#endif

unsigned char OWE_TRANS_OUI[] = {0x50, 0x6f, 0x9a, 0x1c};

#ifndef RT_CFG80211_SUPPORT
static inline UINT16 GET_LE16(const UCHAR *a)
{
    return (a[1] << 8) | a[0];
}

static UINT owe_process_peer_pubkey(OWE_INFO *owe, UCHAR *peer_pub_key, UCHAR pubkey_len)
{
    SAE_BN *peer_pubkey_bn = NULL;
    BIG_INTEGER_EC_POINT *peer_pub_point = NULL;
    EC_GROUP_INFO_BI *ec_group_bi = (EC_GROUP_INFO_BI *)owe->group_info_bi;
    UINT ret = 0;

    if (owe->peer_pub_key != NULL)
        ecc_point_free((BIG_INTEGER_EC_POINT **)&owe->peer_pub_key);

    ecc_point_init(&peer_pub_point);
    SAE_BN_BIN2BI((UINT8 *)peer_pub_key,
                pubkey_len,
                &peer_pubkey_bn);

    SAE_BN_COPY(peer_pubkey_bn, &peer_pub_point->x);

    while (peer_pub_point->y == NULL)
        ecc_point_find_by_x(ec_group_bi, peer_pub_point->x, &peer_pub_point->y, TRUE);

    if (ecc_point_is_on_curve(ec_group_bi, peer_pub_point) == FALSE) {
        MTWF_DBG(NULL, DBG_CAT_SEC, CATSEC_OWE, DBG_LVL_ERROR, "point is not on curve\n");
        goto err;
    }
    SAE_ECC_SET_Z_TO_1(peer_pub_point);
    owe->peer_pub_key = (VOID *)peer_pub_point;

    ret = 1;

err:
    if (peer_pubkey_bn)
        SAE_BN_FREE(&peer_pubkey_bn);

    return ret;
}

INT owe_calculate_secret(OWE_INFO *owe, SAE_BN **secret)
{
    BIG_INTEGER_EC_POINT *peer_pub = (BIG_INTEGER_EC_POINT *)owe->peer_pub_key;
    SAE_BN *priv_key = owe->priv_key;
    BIG_INTEGER_EC_POINT *secret_point = NULL;
    EC_GROUP_INFO_BI *ec_group_bi = (EC_GROUP_INFO_BI *)owe->group_info_bi;
    INT ret = 0;

    ECC_POINT_MUL(peer_pub, priv_key, ec_group_bi, &secret_point);
    SAE_ECC_3D_to_2D(ec_group_bi, secret_point);

    if (secret_point == NULL) {
        MTWF_DBG(NULL, DBG_CAT_SEC, CATSEC_OWE, DBG_LVL_ERROR,
             "can't output the common secret point\n");
        return ret;
    }

    SAE_BN_COPY(secret_point->x, secret);

    if (secret_point)
        ecc_point_free(&secret_point);
    ret = 1;

    return ret;
}

static BIG_INTEGER_EC_POINT *get_owe_pub_key(OWE_INFO *owe)
{
    return (BIG_INTEGER_EC_POINT *)owe->pub_key;
}

static VOID owe_calculate_pmkid(OWE_INFO *owe,
                SAE_BN * my_pubkey,
                UCHAR *peer_pub,
                UCHAR type,
                UCHAR peer_pub_length,
                UINT16 group,
                UCHAR *pmkid)
{
    EC_GROUP_INFO *ec_group = NULL;
    UCHAR *material = NULL;
    UINT material_length = 0;
    const UCHAR *_addr[2];
    INT _len[2];

    ec_group = (EC_GROUP_INFO *)owe->group_info;

    if (os_alloc_mem(NULL, (UCHAR **)&material, ec_group->prime_len) == NDIS_STATUS_FAILURE) {
        MTWF_DBG(NULL, DBG_CAT_SEC, CATSEC_OWE, DBG_LVL_ERROR,
                 "alloc buf for material failed...\n");
        goto err;
    }

    /* Truncate-128(hash(C | A)) */
    if (type == SUBTYPE_ASSOC_REQ) {
        /*we are processing ecdh from (re)assoc req*/
        _addr[0] = peer_pub;
        _len[0] = peer_pub_length;
        SAE_BN_BI2BIN_WITH_PAD(my_pubkey, material, &material_length, ec_group->prime_len);
        _addr[1] = material;
        _len[1] = material_length;
    } else {
        SAE_BN_BI2BIN_WITH_PAD(my_pubkey, material, &material_length, ec_group->prime_len);
        _addr[0] = material;
        _len[0] = material_length;
        _addr[1] = peer_pub;
        _len[1] = peer_pub_length;
    }

    switch (group) {
    case ECDH_GROUP_521:
        break;
    case ECDH_GROUP_384:
        rt_sha384_vector(2, _addr, _len, pmkid);
        break;
    case ECDH_GROUP_256:
    default:
        rt_sha256_vector(2, _addr, _len, pmkid);
    }

    hex_dump("OWE PMKID:", pmkid, LEN_PMKID);

    if (owe->pmkid)
        os_free_mem(owe->pmkid);

    if (os_alloc_mem(NULL, (UCHAR **)&owe->pmkid, LEN_PMKID) == NDIS_STATUS_FAILURE) {
        MTWF_DBG(NULL, DBG_CAT_SEC, CATSEC_OWE, DBG_LVL_ERROR,
                 "alloc pmkid failed...\n");
        goto err;
    }
    NdisMoveMemory(owe->pmkid, pmkid, LEN_PMKID);

err:
    if (material)
        os_free_mem(material);
}

INT process_ecdh_element(
    struct _RTMP_ADAPTER *ad,
    struct _MAC_TABLE_ENTRY *entry,
    EXT_ECDH_PARAMETER_IE *ext_ie_ptr,
    UCHAR ie_len,
    UCHAR type)
{
    OWE_INFO *owe = &entry->SecConfig.owe;
    UINT16 peer_group = 0;
    UCHAR remain_len = 0;
    UCHAR *pos = NULL;
    UCHAR *peer_pub = NULL;
    SAE_BN *secret = NULL;
    UCHAR *hkey = NULL;
    BIG_INTEGER_EC_POINT *my_pubkey = NULL;
    EC_GROUP_INFO *ec_group = NULL;
    UINT hkey_length = 0;
    UCHAR *sec_buf = NULL;
    UINT sec_length = 0;
    UCHAR prk[SHA512_DIGEST_SIZE], pmkid[SHA512_DIGEST_SIZE];
    UCHAR hash_len = 0;
    struct _SECURITY_CONFIG *sec_config = &entry->SecConfig;
    BOOLEAN ret = MLME_SUCCESS;

    if ((ext_ie_ptr->ext_ie_id == 0) && (ext_ie_ptr->length == 0))
        return MLME_SUCCESS;

    remain_len = ie_len - 1;/*the length which starts from group field directly.*/
    pos = (UCHAR *)&ext_ie_ptr->group;/*start from group field directly.*/

    peer_group = GET_LE16((UCHAR *)&ext_ie_ptr->group);
    if ((peer_group != ECDH_GROUP_256) && (peer_group != ECDH_GROUP_384) && (peer_group != ECDH_GROUP_521))
        owe->last_try_group = 0;
    else {
        owe->last_try_group = peer_group;

        switch (peer_group) {
        case ECDH_GROUP_521:
            sec_config->key_deri_alg = SEC_KEY_DERI_SHA512;
            return MLME_FINITE_CYCLIC_GROUP_NOT_SUPPORTED;
        case ECDH_GROUP_384:
            sec_config->key_deri_alg = SEC_KEY_DERI_SHA384;
            break;
        case ECDH_GROUP_256:
        default:
            sec_config->key_deri_alg = SEC_KEY_DERI_SHA256;
        }
    }

    MTWF_DBG(NULL, DBG_CAT_SEC, CATSEC_OWE, DBG_LVL_INFO,
        "peer_group:%d\n", peer_group);

    /*if we cannot support the group, skip the further steps.*/
    if (owe->last_try_group == 0)
        return MLME_FINITE_CYCLIC_GROUP_NOT_SUPPORTED;

    pos =  pos + sizeof(peer_group);
    remain_len = remain_len - sizeof(peer_group);

    if (init_owe_group(owe, peer_group) == 0) {
        MTWF_DBG(ad, DBG_CAT_SEC, CATSEC_OWE, DBG_LVL_ERROR,
             "init_owe_group failed. shall not happen!\n");
        return MLME_UNSPECIFY_FAIL;
    }

    if (os_alloc_mem(NULL, (UCHAR **)&peer_pub, remain_len) == NDIS_STATUS_FAILURE) {
        MTWF_DBG(ad, DBG_CAT_SEC, CATSEC_OWE, DBG_LVL_ERROR,
                 "alloc buf for peer_pub failed...\n");
        return MLME_UNSPECIFY_FAIL;
    }
    NdisMoveMemory(peer_pub, pos, remain_len);
    if (owe_process_peer_pubkey(owe, peer_pub, remain_len) == 0) {
        MTWF_DBG(ad, DBG_CAT_SEC, CATSEC_OWE, DBG_LVL_ERROR,
                 "owe_process_peer_pubkey failed...\n");
        ret = MLME_UNSPECIFY_FAIL;
        goto LabelErr;
    }

    SAE_BN_INIT(&secret);
    if (owe_calculate_secret(owe, &secret) == 0) {
        MTWF_DBG(ad, DBG_CAT_SEC, CATSEC_OWE, DBG_LVL_ERROR,
                 "owe_calculate_secret failed...\n");
        ret = MLME_UNSPECIFY_FAIL;
        goto LabelErr;
    }

    ec_group = (EC_GROUP_INFO *)owe->group_info;
    if (os_alloc_mem(NULL, (UCHAR **)&sec_buf, ec_group->prime_len) == NDIS_STATUS_FAILURE) {
        MTWF_DBG(ad, DBG_CAT_SEC, CATSEC_OWE, DBG_LVL_ERROR,
                 "alloc buf for hkey failed...\n");
        ret = MLME_UNSPECIFY_FAIL;
        goto LabelErr;
    }
    SAE_BN_BI2BIN_WITH_PAD(secret, sec_buf, &sec_length, ec_group->prime_len);

    if (os_alloc_mem(NULL, (UCHAR **)&hkey, ec_group->prime_len + remain_len + 2) == NDIS_STATUS_FAILURE) {
        MTWF_DBG(ad, DBG_CAT_SEC, CATSEC_OWE, DBG_LVL_ERROR,
                 "alloc buf for hkey failed...\n");
        ret = MLME_UNSPECIFY_FAIL;
        goto LabelErr;
    }

    my_pubkey = get_owe_pub_key(owe);
    if (my_pubkey == NULL) {
        MTWF_DBG(ad, DBG_CAT_SEC, CATSEC_OWE, DBG_LVL_ERROR,
                 "get own pub failed, shall not happen...\n");
        ret = MLME_UNSPECIFY_FAIL;
        goto LabelErr;
    }

    owe_calculate_pmkid(owe, my_pubkey->x, peer_pub, type, remain_len, peer_group, pmkid);

    /* C | A | group */
    if (type == SUBTYPE_ASSOC_REQ) {
        /*we are processing ecdh from (re)assoc req*/
        NdisMoveMemory(hkey, peer_pub, remain_len);
        SAE_BN_BI2BIN_WITH_PAD(my_pubkey->x, hkey + remain_len, &hkey_length, ec_group->prime_len);
        hkey_length += remain_len;
        NdisMoveMemory(hkey+hkey_length, &peer_group, sizeof(peer_group));
        hkey_length += sizeof(peer_group);
    } else if (type == SUBTYPE_ASSOC_RSP) {
        SAE_BN_BI2BIN_WITH_PAD(my_pubkey->x, hkey + hkey_length, &hkey_length, ec_group->prime_len);
        NdisMoveMemory(hkey + hkey_length, peer_pub, remain_len);
        hkey_length += remain_len;
        NdisMoveMemory(hkey + hkey_length, &peer_group, sizeof(peer_group));
        hkey_length += sizeof(peer_group);
    } else {
        MTWF_DBG(ad, DBG_CAT_SEC, CATSEC_OWE, DBG_LVL_ERROR,
                 "parsing wrong type, shall not happen\n");
        ret = MLME_UNSPECIFY_FAIL;
        goto LabelErr;
    }
    if (peer_group == ECDH_GROUP_256) {
        hash_len = SHA256_DIGEST_SIZE;
        RT_HMAC_SHA256(hkey, hkey_length, sec_buf, sec_length, prk, hash_len);
        /*FIXME: is the length of PMK that to use LEN_PMK here is correct?*/
        HKDF_expand_sha256(prk,
                   hash_len,
                   "OWE Key Generation",
                   18,
                   sec_config->PMK,
                   LEN_PMK);
    } else if (peer_group == ECDH_GROUP_384) {
        hash_len = SHA384_DIGEST_SIZE;
        RT_HMAC_SHA384(hkey, hkey_length, sec_buf, sec_length, prk, hash_len);
        HKDF_expand_sha384(prk,
                   hash_len,
                   "OWE Key Generation",
                   18,
                   sec_config->PMK,
                   LEN_PMK_SHA384);
    }
    hex_dump("OWE PRK:", prk, hash_len);
    hex_dump("OWE PMK:", sec_config->PMK, hash_len);

LabelErr:
    if (sec_buf)
        os_free_mem(sec_buf);
    if (hkey)
        os_free_mem(hkey);

    if (secret)
        SAE_BN_FREE(&secret);
    if (peer_pub)
        os_free_mem(peer_pub);

    return ret;
}

INT init_owe_group(OWE_INFO *owe, UCHAR group)
{
    EC_GROUP_INFO *ec_group = get_ecc_group_info(group);
    EC_GROUP_INFO_BI *ec_group_bi = get_ecc_group_info_bi(group);
    INT ret = 0;

    if (owe->inited == TRUE)
        return 1;

    if (ec_group == NULL || ec_group_bi == NULL) {
        MTWF_DBG(NULL, DBG_CAT_SEC, CATSEC_OWE, DBG_LVL_ERROR,
             "get ec_group failed. shall not happen!\n");
        goto err;
    }

    if (owe->group_info == NULL)
        owe->group_info = (VOID *)ec_group;
    if (owe->group_info_bi == NULL)
        owe->group_info_bi = (VOID *)ec_group_bi;

    if (ecc_gen_key(ec_group_bi, &owe->priv_key, &owe->pub_key) == 0) {
        MTWF_DBG(NULL, DBG_CAT_SEC, CATSEC_OWE, DBG_LVL_ERROR,
             "ecc_gen_key failed...\n");
        goto err;
    }

    owe->inited = TRUE;

    ret = 1;
err:
    return ret;
}

INT build_owe_dh_ie(struct _RTMP_ADAPTER *ad,
          struct _MAC_TABLE_ENTRY *pentry,
          UCHAR *buf,
          UCHAR group)
{
    OWE_INFO *owe = &pentry->SecConfig.owe;

    EC_GROUP_INFO *ec_group = NULL;
    EC_GROUP_INFO_BI *ec_group_bi = NULL;
    BIG_INTEGER_EC_POINT *my_pub_key = NULL;
    UCHAR *pub_buf = NULL;
    INT extend_length = 0;
    UCHAR ie = IE_WLAN_EXTENSION;
    UCHAR ie_len = 0;
    UCHAR ext_ie = IE_EXTENSION_ID_ECDH;
    UINT16 g = group;
    UINT pub_buf_length = 0;

    ec_group = (EC_GROUP_INFO *)owe->group_info;
    ec_group_bi = (EC_GROUP_INFO_BI *)owe->group_info_bi;

    my_pub_key = (BIG_INTEGER_EC_POINT *)owe->pub_key;

    if (os_alloc_mem(NULL, (UCHAR **)&pub_buf, ec_group->prime_len) == NDIS_STATUS_FAILURE) {
        MTWF_DBG(ad, DBG_CAT_SEC, CATSEC_OWE, DBG_LVL_ERROR,
                 "alloc mem failed...\n");
        goto err;
    }
    SAE_BN_BI2BIN_WITH_PAD(my_pub_key->x, pub_buf, &pub_buf_length, ec_group->prime_len);

    NdisMoveMemory(buf + extend_length, &ie, sizeof(ie));
    extend_length += 1;

    ie_len = 1 + 2 + ec_group->prime_len;
    NdisMoveMemory(buf + extend_length, &ie_len, sizeof(ie_len));
    extend_length += 1;

    NdisMoveMemory(buf + extend_length, &ext_ie, sizeof(ext_ie));
    extend_length += 1;

    NdisMoveMemory(buf + extend_length, &g, sizeof(g));
    extend_length += 2;

    NdisMoveMemory(buf + extend_length, pub_buf, ec_group->prime_len);
    extend_length += ec_group->prime_len;

    hex_dump("ECDH parameter:", (UCHAR *)buf, extend_length);

err:
    if (pub_buf)
        os_free_mem(pub_buf);

    return extend_length;
}

INT deinit_owe_group(OWE_INFO *owe)
{
    if (owe->peer_pub_key != NULL) {
        ecc_point_free((BIG_INTEGER_EC_POINT **)&owe->peer_pub_key);
        owe->peer_pub_key = NULL;
    }
    if (owe->pub_key != NULL) {
        ecc_point_free((BIG_INTEGER_EC_POINT **)&owe->pub_key);
        owe->pub_key = NULL;
    }
    if (owe->priv_key != NULL) {
        SAE_BN_FREE(&owe->priv_key);
        owe->priv_key = NULL;
    }

    if (owe->pmkid != NULL) {
        os_free_mem(owe->pmkid);
        owe->pmkid = NULL;
    }

    /*TODO: deinit group_info  itself. need to discuss with E*/
    owe->group_info = NULL;
    owe->group_info_bi = NULL;

    owe->last_try_group = 0;
    owe->inited = FALSE;

    return 0;
}

#ifdef CONFIG_AP_SUPPORT
USHORT owe_pmkid_ecdh_process(RTMP_ADAPTER *pAd,
                  MAC_TABLE_ENTRY *pEntry,
                  UCHAR *rsn_ie,
                  UCHAR rsn_ie_len,
                  EXT_ECDH_PARAMETER_IE *ecdh_ie,
                  UCHAR ecdh_ie_length,
                  PUINT8 pPmkid,
                  UINT8 *pmkid_count,
                  UCHAR type)
{
    BOOLEAN need_process_ecdh_ie = FALSE;
    UINT32 CacheIdx = 0;/* Key cache */
    INT cache_check = 0;
    USHORT ret = MLME_SUCCESS;
    UCHAR *peer_mac = pEntry->Addr;
    UCHAR is_mlo_connect = FALSE;
    UCHAR *own_mac = pEntry->wdev->bssid;

    pPmkid = WPA_ExtractSuiteFromRSNIE(rsn_ie,
                       rsn_ie_len,
                       PMKID_LIST,
                       pmkid_count);
    if (pPmkid != NULL) {
    #ifdef DOT11_EHT_BE
        if (pEntry->mlo.mlo_en) {
            is_mlo_connect = TRUE;
            own_mac = pEntry->wdev->bss_info_argument.mld_info.mld_addr;
            peer_mac = pEntry->mlo.mld_addr;
        }
    #endif
        cache_check = RTMPSearchPMKIDCache(PD_GET_PMKID_PTR(pAd->physical_dev),
                        own_mac,
                        peer_mac,
                        FALSE,
                        is_mlo_connect);
        if (cache_check >= 0)
            CacheIdx = cache_check;

        if ((cache_check == -1) ||
           ((RTMPEqualMemory(pPmkid,
                &PD_GET_PMKID_PTR(pAd->physical_dev)->BSSIDInfo[CacheIdx].PMKID,
                LEN_PMKID)) == 0)) {
            MTWF_DBG(pAd, DBG_CAT_SEC, CATSEC_OWE, DBG_LVL_ERROR,
                "no OWE PMKID, do normal ECDH procedure\n");
            need_process_ecdh_ie = TRUE;
        } else
            store_pmkid_cache_in_sec_config(pAd, pEntry, CacheIdx);
    } else
        need_process_ecdh_ie = TRUE;

    if (need_process_ecdh_ie == TRUE) {
        ret = process_ecdh_element(pAd,
                        pEntry,
                        ecdh_ie,
                        ecdh_ie_length,
                        type);
    }
    return ret;
}
#endif

/*parse from bssid field directly*/
BOOLEAN extract_pair_owe_bss_info(UCHAR *owe_vendor_ie,
                  UCHAR owe_vendor_ie_len,
                  UCHAR *pair_bssid,
                  UCHAR *pair_ssid,
                  UCHAR *pair_ssid_len,
                  UCHAR *pair_ch)
{
    BOOLEAN ret = TRUE;
    BOOLEAN has_band_ch_info = FALSE;
    UCHAR local_ssid_len = *(owe_vendor_ie + MAC_ADDR_LEN);
    UCHAR ssid_field_len = sizeof(UCHAR);
    UCHAR at_least_length = local_ssid_len + MAC_ADDR_LEN + ssid_field_len;
    UCHAR *pos = owe_vendor_ie;

    /*Sanity check length information*/
    if (owe_vendor_ie_len < (local_ssid_len + MAC_ADDR_LEN)) {
        ret = FALSE;
        goto end;
    } else if (owe_vendor_ie_len > at_least_length)
        has_band_ch_info = TRUE;/*remain length */

    NdisMoveMemory(pair_bssid, pos, MAC_ADDR_LEN);
    pos = pos + MAC_ADDR_LEN + ssid_field_len;
    NdisMoveMemory(pair_ssid, pos, local_ssid_len);

    *pair_ssid_len = local_ssid_len;

    if (has_band_ch_info == TRUE) {
        pos = pos + local_ssid_len + sizeof(UCHAR);/*parse ch info field*/
        /*TODO: sanity check of Operating Class and CH???? */
        *pair_ch = *pos;
    }

end:
    return ret;
}

#ifdef CONFIG_STA_SUPPORT
void wext_send_owe_trans_chan_event(PNET_DEV net_dev,
                UCHAR event_id,
                UCHAR *pair_bssid,
                UCHAR *pair_ssid,
                UCHAR *pair_ssid_len,
                UCHAR *pair_band,
                UCHAR *pair_ch)
{
    struct owe_trans_channel_change_info *owe_tran_ch_data = NULL;
    struct owe_event *event_data = NULL;
    UINT16 buflen = 0;
    char *buf = NULL;
    buflen = sizeof(struct owe_event) + sizeof(struct owe_trans_channel_change_info);
    os_alloc_mem(NULL, (UCHAR **)&buf, buflen);
    if (buf == NULL)
        return;
    NdisZeroMemory(buf, buflen);
    event_data = (struct owe_event *)buf;
    event_data->event_id = event_id;
    event_data->event_len = sizeof(*owe_tran_ch_data);
    owe_tran_ch_data = (struct owe_trans_channel_change_info *)event_data->event_body;
    NdisCopyMemory(owe_tran_ch_data->ifname, RtmpOsGetNetDevName(net_dev), IFNAMSIZ);
    NdisCopyMemory(owe_tran_ch_data->ifname, RtmpOsGetNetDevName(net_dev), IFNAMSIZ);
    if (pair_bssid)
        memcpy(owe_tran_ch_data->pair_bssid, pair_bssid, 6);
    if (pair_ssid)
        memcpy(owe_tran_ch_data->pair_ssid, pair_ssid, *pair_ssid_len);
    if (pair_ssid_len)
        owe_tran_ch_data->pair_ssid_len = *pair_ssid_len;
    if (pair_band && (*pair_band != 0))
        owe_tran_ch_data->pair_band = *pair_band;
    if (pair_ch && (*pair_ch != 0))
        owe_tran_ch_data->pair_ch = *pair_ch;
    RtmpOSWrielessEventSend(net_dev, RT_WLAN_EVENT_CUSTOM,
                OID_802_11_OWE_TRANS_EVENT, NULL, (PUCHAR)buf, buflen);
    os_free_mem(buf);
}
#endif  /* CONFIG_STA_SUPPORT */
#endif /* RT_CFG80211_SUPPORT */
#endif/*CONFIG_OWE_SUPPORT*/
```
