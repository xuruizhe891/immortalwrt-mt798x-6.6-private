# 全链追溯报告：security/M15-2 模块

**追溯时间**: 2026-07-11  
**目标文件**:  
- `crypt_bignum.c` — 645 行（OpenSSL BN 封装层）  
- `crypt_dh.c` — 241 行（Diffie-Hellman 密钥交换 RFC 2631）  
**追入文件**: `crypt_biginteger.c` 3440 行 | `bn.h` 647 行 | `crypt_bignum.h` | `crypt_dh.h` | `crypt_biginteger.h`  
**代码性质**: MediaTek SDK，Ralink NDIS 架构，OpenSSL 衍生 BN 层 + 自研 BigInteger

---

## 一、条件编译全景

两个文件共享两层条件守卫：

```
┌─ RT_CFG80211_SUPPORT ──────────────────┐
│  #ifndef RT_CFG80211_SUPPORT            │ ← 最外层，cfgb80211 启用时整模块排除
│    ┌─ DOT11_SAE_OPENSSL_BN ──────────┐  │
│    │  crypt_bignum.c 编译            │  │ ← OpenSSL BN 包装路径
│    │  依赖 bn.h → struct bignum_st   │  │
│    │  调用 BN_new/BN_free/BN_mod_*   │  │
│    └─────────────────────────────────┘  │
│    ┌─ !DOT11_SAE_OPENSSL_BN ────────┐  │
│    │  crypt_bignum.c 被排除         │  │ ← 自研 BigInteger 路径
│    │  crypt_biginteger.c 提供实现   │  │
│    │  struct _BIG_INTEGER_STRUC     │  │
│    └─────────────────────────────────┘  │
│  crypt_dh.c 无条件编译                  │ ← 仅依赖 BigInteger，不受 DOT11_SAE_OPENSSL_BN 影响
│  #endif                                 │
└──────────────────────────────────────────┘
```

### 条件分支说明

| 开关组合 | crypt_bignum.c | crypt_biginteger.c | 底层 |
|---|---|---|---|
| `RT_CFG80211_SUPPORT` 定义 | 全部排除 | 全部排除 | — |
| `!RT_CFG80211_SUPPORT` + `DOT11_SAE_OPENSSL_BN` | 编译（645行） | 排除（crypt_biginteger.h 中 `#ifndef DOT11_SAE_OPENSSL_BN` 块被跳过） | OpenSSL BN |
| `!RT_CFG80211_SUPPORT` + `!DOT11_SAE_OPENSSL_BN` | 排除 | 编译（3440行全量） | 自研 BigInteger |

---

## 二、crypt_bignum.c — 全链追溯

**文件路径**: `mt_wifi7/src/mt_wifi/common/security/crypt_bignum.c`  
**总行数**: 645  
**编译触发**: `#ifndef RT_CFG80211_SUPPORT` + `#ifdef DOT11_SAE_OPENSSL_BN`  
**本质**: OpenSSL `BIGNUM` 结构体的薄封装层，所有计算委托给 `bn.h` 声明的 `BN_*` 函数

### 2.1 数据结构（bn.h 定义）

```c
struct bignum_st {          // bn.h:131-138
    BN_ULONG *d;            // 大数数据指针（每元素 32bit）
    int top;                // 最后使用 d 的索引 +1
    int dmax;               // d 数组分配大小
    int neg;                // 符号位：1=负，0=正
    int flags;
};
```

### 2.2 函数调用链

#### (1) `Bignum_Print` — L154-L170
```
入口: Bignum_Print(pBI)
  ├─ DEBUGPRINT → MTWF_PRINT / printf  (#ifdef __KERNEL__ 分支，L149-152)
  ├─ 循环 L161: for(i = dmax-1; j < dmax; i--, j++)   ← 逆向打印
  └─ return L169
返回值: VOID，无错误路径
```

#### (2) `Bignum_Print_with_cat_and_lvl` — L172-L182
```
入口: Bignum_Print_with_cat_and_lvl(pBI, dbgcat, dbg_sub_cat, dbglvl)
  ├─ 守卫检查 L178: if (!(dbg_sub_cat & DebugSubCategory[dbglvl][dbgcat])) return
  └─ 调用 Bignum_Print(pBI) L181
返回值: VOID，调试级别不够时提前 return
```

#### (3) `Bignum_Init` — L185-L191
```
入口: Bignum_Init(pBI)
  ├─ L188: if (*pBI == NULL)
  │   └─ *pBI = BN_new()           → bn.h:396 声明，openssl 实现
  └─ 无返回值检查
异常路径: BN_new() 失败返回 NULL，调用方未检查
```

#### (4) `Bignum_Free` — L193-L199
```
入口: Bignum_Free(pBI)
  ├─ L196: if (*pBI != NULL) BN_free(*pBI)   → bn.h:543
  └─ L198: *pBI = NULL
```

#### (5) `Bignum_getlen` — L201-L205
```
入口: Bignum_getlen(pBI)
  └─ return pBI->top * 4           ← 直接访问 BIGNUM 内部字段
```

#### (6) `Bignum_Get_rand_range` — L207-L210
```
入口: Bignum_Get_rand_range(range, r)
  └─ return BN_rand_range(r, (const BIGNUM *)range)   → bn.h:548
返回值: INT，转发 BN_rand_range 返回值（0=失败，1=成功）
```

#### (7) `Bignum_BI2Bin` — L212-L219
```
入口: Bignum_BI2Bin(pBI, pValue, Length)
  ├─ *Length = BN_num_bytes(pBI)   → bn.h:294 宏 (BN_num_bits+7)/8
  └─ BN_bn2bin(pBI, pValue)        → bn.h:403
返回值: VOID，无 NULL 检查
```

#### (8) `Bignum_BI2Bin_with_pad` — L222-L240
```
入口: Bignum_BI2Bin_with_pad(pBI, pValue, Length, PadLen)
  ├─ L230: num_bytes = BN_num_bytes(pBI)
  ├─ L232: if (PadLen > num_bytes) offset = PadLen - num_bytes
  │         else offset = 0
  ├─ L237: NdisZeroMemory(pValue, offset)
  └─ L238: Bignum_BI2Bin(pBI, pValue + offset, Length)
     L239: *Length += offset
```

#### (9) `Bignum_Bin2BI` — L243-L251
```
入口: Bignum_Bin2BI(pValue, Length, pBI)
  ├─ L248: if (*pBI) BN_free(*pBI)     ← 先释放旧对象
  └─ L250: *pBI = BN_bin2bn(pValue, Length, NULL)  → bn.h:402
异常路径: BN_bin2bn 失败返回 NULL，调用方未检查
```

#### (10) `Bignum_Copy` — L254-L261
```
入口: Bignum_Copy(pBI_Copied, pBI_Result)
  ├─ L258: if (*pBI_Result) BN_free(*pBI_Result)
  └─ L260: *pBI_Result = BN_dup(pBI_Copied)    → bn.h:399
异常路径: BN_dup 失败返回 NULL，调用方未检查
```

#### (11) `Bignum_UnsignedCompare` — L264-L269
```
入口: Bignum_UnsignedCompare(pFirstOperand, pSecondOperand)
  └─ return BN_ucmp(pFirstOperand, pSecondOperand)  → bn.h:544
返回值: INT (-1/0/1)
```

#### (12) `Bignum_Add` — L272-L280
```
入口: Bignum_Add(pFirstOperand, pSecondOperand, pBI_Result)
  ├─ L277: if (*pBI_Result == NULL) *pBI_Result = BN_new()
  └─ L279: BN_add(*pBI_Result, pFirstOperand, pSecondOperand)  → bn.h:485
异常路径: BN_new() 失败（未检查），BN_add 返回值忽略
```

#### (13) `Bignum_Sub` — L283-L293
```
入口: Bignum_Sub(pFirstOperand, pSecondOperand, pBI_Result)
  ├─ L288: if (*pBI_Result == NULL) *pBI_Result = BN_new()
  ├─ L290: if (!BN_sub(...)) 打印错误   → bn.h:490
  └─ 仅日志，不中止
```

#### (14) `Bignum_Mod` — L295-L317
```
入口: Bignum_Mod(pFirstOperand, pSecondOperand, pBI_Remainder)
  ├─ L300: bnctx = BN_CTX_new()          → bn.h:418
  ├─ L303-307: if (!bnctx) { 打印错误; return; }   ← 第一条检查路径
  ├─ L309: if (*pBI_Remainder == NULL) *pBI_Remainder = BN_new()
  ├─ L312: BN_mod(...)                    → bn.h:498 宏（展开为 BN_div）
  └─ L316: BN_CTX_free(bnctx)            → bn.h:420
关键资源: BN_CTX（bnctx），分配失败即返回；BN_mod 返回值仅日志
```

#### (15) `Bignum_Mod_Mul` — L319-L342
```
入口: Bignum_Mod_Mul(pFirstOperand, pSecondOperand, pBI_P, pBI_Result)
  ├─ L325: bnctx = BN_CTX_new()
  ├─ L328-332: if (!bnctx) { 打印; return; }
  ├─ L334: if (*pBI_Result == NULL) *pBI_Result = BN_new()
  ├─ L337: BN_mod_mul(...)                → bn.h:468
  └─ L341: BN_CTX_free(bnctx)
```

#### (16-18) `Bignum_is_zero` / `Bignum_is_one` / `Bignum_is_odd` — L345-L361
```
  return (UCHAR)BN_is_zero(pBI);   → bn.h:385
  return (UCHAR)BN_is_one(pBI);    → bn.h:386
  return (UCHAR)BN_is_odd(pBI);    → bn.h:388
```

#### (19) `Bignum_Mod_Square` — L364-L385
```
入口: Bignum_Mod_Square(pFirstOperand, pBI_P, pBI_Result)
  └─ 结构同 Bignum_Mod_Mul，调用 BN_mod_sqr() → bn.h:470
```

#### (20) `Bignum_Mod_Add` — L387-L414
```
入口: Bignum_Mod_Add(pFirstOperand, pSecondOperand, pBI_P, pBI_Result)
  ├─ L395: bnctx = BN_CTX_new()
  ├─ L399: if (!bnctx) return
  ├─ L402-409: 分配 *pBI_Result（含 NULL 检查 + BN_CTX_free 回退） ← 唯一在路径中主动释放 bnctx 的分支
  └─ L412: BN_mod_add(...)               → bn.h:451
```

#### (21-22) `Bignum_Mod_Sub` / `Bignum_Mod_Add_quick` / `Bignum_Mod_Sub_quick` — L417-L462
```
Bignum_Mod_Sub:     BN_mod_sub()          → bn.h:459
Bignum_Mod_Add_quick: BN_mod_add_quick()  → bn.h:457
Bignum_Mod_Sub_quick: BN_mod_sub_quick()  → bn.h:465
```

#### (23) `Bignum_Mod_Div` — L465-L491 — **模除法（乘逆元）**
```
入口: Bignum_Mod_Div(pFirstOperand, pSecondOperand, pBI_P, pBI_Result)
  ├─ L474: bnctx = BN_CTX_new()
  ├─ L478: if (!bnctx) return
  ├─ L481: tmp = BN_CTX_get(bnctx)       → bn.h:422（从池中取 BIGNUM*）
  ├─ L483-489: if (tmp) {
  │   ├─ BN_mod_inverse(tmp, pSecondOperand, pBI_P, bnctx)  → bn.h:442
  │   └─ Bignum_Mod_Mul(pFirstOperand, tmp, pBI_P, pBI_Result)  → 调用链(15)
  │   } else { 打印错误 }
  └─ L490: BN_CTX_free(bnctx)
返回值: VOID，BN_CTX_get 返回 NULL 时不执行运算
```

#### (24) `Bignum_Mod_Sqrt` — L498-L517 — **Tonelli-Shanks**
```
入口: Bignum_Mod_Sqrt(pFirstOperand, pBI_P, pBI_Result)
  ├─ L505: bnctx = BN_CTX_new()
  ├─ L509: if (!bnctx) return
  ├─ L512: if (*pBI_Result == NULL) *pBI_Result = BN_new()
  ├─ L515: BN_mod_sqrt(...)              → bn.h:551
  └─ L516: BN_CTX_free(bnctx)
```

#### (25-27) 移位操作 — L519-L542
```
Bignum_Shift_Right1:  BN_copy + BN_div_word(pBI_Result, 2)
Bignum_Mod_Shift_Left1: BN_mod_lshift1_quick()  → bn.h:476
Bignum_Mod_Shift_Left:  BN_mod_lshift_quick()   → bn.h:483
```

#### (28) `Bignum_is_quadratic_residue` — L546-L577
```
入口: Bignum_is_quadratic_residue(q, prime)
  ├─ L555: bnctx = BN_CTX_new()
  ├─ L559: if (!bnctx) return ret (0)
  ├─ L562: res = BN_CTX_get(bnctx)    ← 从 ctx 池取
  ├─ L564: Bignum_Copy(prime, &p)          → 调用链(10)
  ├─ L565: BN_sub_word(p, 1)
  ├─ L566: Bignum_Shift_Right1(p, &p)     → 调用链(25)
  ├─ L567-569: if (res)
  │   ├─ BN_mod_exp_mont(res, q, p, prime, bnctx, NULL)  → bn.h:507
  │   └─ ret = Bignum_is_one(res)
  ├─ L574: BN_CTX_free(bnctx)
  ├─ L575: BN_free(p)
  └─ return ret
算法: 欧拉准则 — q^((prime-1)/2) ≡ 1 (mod prime)
关键资源: BN_CTX 管理生命周期
```

#### (29) `Bignum_Add_DW` — L579-L584 — **空函数**
```
  return;   ← 无实现
```

#### (30) `Bignum_Mod_DW` — L586-L593
```
入口: Bignum_Mod_DW(pBI, value, rem)
  ├─ *rem = pBI->d[0] & (value - 1)       ← 直接位运算取模
  └─ pBI->d[0] &= ~(value - 1)            ← 清低位
```

#### (31) `Bignum_Montgomery_ExpMod` — L595-L616 — **关键函数（SAE 核心）**
```
入口: Bignum_Montgomery_ExpMod(pBI_G, pBI_E, pBI_P, pBI_Result)
  ├─ L603: bnctx = BN_CTX_new()
  ├─ L607: if (!bnctx) return
  ├─ L610: if (*pBI_Result == NULL) *pBI_Result = BN_new()
  ├─ L613: BN_mod_exp_mont(*pBI_Result, pBI_G, pBI_E, pBI_P, bnctx, NULL)  → bn.h:507
  └─ L615: BN_CTX_free(bnctx)
算法: Montgomery 模幂，指数滑动窗口法
```

#### (32) `Bignum_Mod_Mul_Inverse` — L618-L638
```
入口: Bignum_Mod_Mul_Inverse(pBI, pBI_P, pBI_Result)
  ├─ L625: bnctx = BN_CTX_new()
  ├─ L629: if (!bnctx) return
  ├─ L632: if (*pBI_Result == NULL) *pBI_Result = BN_new()
  ├─ L635: BN_mod_inverse(...)            → bn.h:442
  └─ L637: BN_CTX_free(bnctx)
```

---

## 三、crypt_dh.c — 全链追溯

**文件路径**: `mt_wifi7/src/mt_wifi/common/security/crypt_dh.c`  
**总行数**: 241  
**外层守卫**: `#ifndef RT_CFG80211_SUPPORT`  
**接口**: 两个公开函数 + 两个宏封装  
**依赖**: `crypt_biginteger.h`（自研 BigInteger 类型），`crypt_dh.h`

### 3.1 数据结构

依赖 `BIG_INTEGER`（`crypt_biginteger.h:72-80`）：
```c
struct _BIG_INTEGER_STRUC {
    RTMP_STRING Name[10];
    UINT32 *pIntegerArray;    // 32bit limb 数组
    UINT AllocSize;
    UINT ArrayLength;          // 分配 limb 数
    UINT IntegerLength;        // 实际字节数
    INT  Signed;               // 符号
    UCHAR invalid;             // pool 有效标记
};
```

### 3.2 `DH_PublicKey_Generate` — L57-L136

```
入口: DH_PublicKey_Generate(GValue, GValueLength, PValue, PValueLength,
                             PrivateKey, PrivateKeyLength, PublicKey, PublicKeyLength)
```

#### 参数验证路径（L81-L110）

| 行号 | 条件 | 日志 | 行为 |
|---|---|---|---|
| L81-85 | `GValueLength == 0` | "G length is (%d)" | **return** |
| L87-91 | `PValueLength == 0` | "P length is (%d)" | **return** |
| L93-97 | `PrivateKeyLength == 0` | "private key length is (%d)" | **return** |
| L99-104 | `*PublicKeyLength < PValueLength` | "public key length(%d) must be >= P length(%d)" | **return** |
| L106-110 | `!(PValue[PValueLength-1] & 0x1)` | "P value must be odd" | **return** |

所有验证失败路径均无资源分配，直接 return。

#### 正常路径（L112-L136）

```
├─ L115-118: 初始化四个 BigInteger 指针
│   BigInteger_Init(&pBI_G)              → 追入 3.4.1
│   BigInteger_Init(&pBI_P)
│   BigInteger_Init(&pBI_PrivateKey)
│   BigInteger_Init(&pBI_PublicKey)
│
├─ L119-121: 二进制数组 → BigInteger
│   BigInteger_Bin2BI(GValue, GValueLength, &pBI_G)      → 追入 3.4.3
│   BigInteger_Bin2BI(PValue, PValueLength, &pBI_P)
│   BigInteger_Bin2BI(PrivateKey, PrivateKeyLength, &pBI_PrivateKey)
│
├─ L127: 核心计算
│   BigInteger_Montgomery_ExpMod(pBI_G, pBI_PrivateKey, pBI_P, &pBI_PublicKey)
│   → 追入 3.4.7（Montgomery 模幂，最复杂路径）
│
├─ L131: BigInteger → 二进制数组
│   BigInteger_BI2Bin(pBI_PublicKey, PublicKey, PublicKeyLength)  → 追入 3.4.4
│
└─ L132-135: 释放四个 BigInteger
    BigInteger_Free(&pBI_G)               → 追入 3.4.2
    BigInteger_Free(&pBI_P)
    BigInteger_Free(&pBI_PrivateKey)
    BigInteger_Free(&pBI_PublicKey)
```

**关键变量**: 
- `pBI_G` — 生成元 G 的大整数表示
- `pBI_P` — 素数模 P 的大整数表示  
- `pBI_PrivateKey` — 私钥的大整数表示
- `pBI_PublicKey` — 结果（公钥）

### 3.3 `DH_SecretKey_Generate` — L161-L239

```
入口: DH_SecretKey_Generate(PublicKey, PublicKeyLength, PValue, PValueLength,
                             PrivateKey, PrivateKeyLength, SecretKey, SecretKeyLength)
```

#### 参数验证（L184-L213）
完全对称于公钥生成，验证 `PublicKeyLength` / `PValueLength` / `PrivateKeyLength` / `*SecretKeyLength >= PValueLength` / P 为奇数。

#### 正常路径（L215-L239）
```
├─ L218-221: BigInteger_Init × 4 (pBI_P, pBI_PrivateKey, pBI_PublicKey, pBI_SecretKey)
├─ L222-224: BigInteger_Bin2BI × 3
├─ L230: BigInteger_Montgomery_ExpMod(pBI_PublicKey, pBI_PrivateKey, pBI_P, &pBI_SecretKey)
├─ L234: BigInteger_BI2Bin(pBI_SecretKey, SecretKey, SecretKeyLength)
└─ L235-238: BigInteger_Free × 4
```

**差异点**: 私钥指数作用于公钥而非生成元，输出为共享密钥（SecretKey）

### 3.4 crypt_dh 调用的 BigInteger 函数追溯（crypt_biginteger.c）

以下追溯 `DH_PublicKey_Generate` 调用链进入 `crypt_biginteger.c` 的全部路径。

#### 3.4.1 `BigInteger_Init` — L387-L426

```
入口: BigInteger_Init(pBI)
  ├─ L390-394: if (*pBI != NULL)
  │   └─ if ((*pBI)->invalid == FALSE) BigInteger_Free_AllocSize(*pBI)
  │   └─ return TRUE             ← 复用旧对象
  ├─ L396-413: 统计分配计数（if is_time_rec / is_*_alloc_rec）
  ├─ L414: os_alloc_mem(NULL, (UCHAR**)pBI, sizeof(BIG_INTEGER))
  ├─ L417-419: if (*pBI == NULL) { 打印; return FALSE; }    ← 分配失败
  ├─ L422: NdisZeroMemory(*pBI, sizeof(BIG_INTEGER))
  ├─ L423: (*pBI)->pIntegerArray = NULL
  ├─ L424: (*pBI)->Signed = 1
  └─ return TRUE
返回值: BOOLEAN（TRUE/FALSE）
异常路径: os_alloc_mem 失败 → return FALSE，调用方 DH_PublicKey_Generate 未检查该返回值
```

#### 3.4.2 `BigInteger_Free` — L454-L463

```
入口: BigInteger_Free(pBI)
  ├─ L457-460: if (*pBI != NULL)
  │   ├─ BigInteger_Free_AllocSize(pBI)      → 释放 pIntegerArray
  │   └─ os_free_mem(*pBI)                   → 释放 BIG_INTEGER 结构体
  └─ L462: *pBI = NULL
```

#### 3.4.3 `BigInteger_Bin2BI` — L644-L676

```
入口: BigInteger_Bin2BI(pValue, Length, pBI)
  ├─ L651: BigInteger_AllocSize(pBI, Length)  → 追入 3.4.8
  ├─ L653-673: if (*pBI && (*pBI)->pIntegerArray != NULL)
  │   ├─ 循环逐字节填充 pIntegerArray（大端序转 limb 数组，4字节对齐）
  │   └─ 移位/掩码操作
  └─ L675: BigInteger_ClearHighBits(*pBI)     → 追入 3.4.9
返回值: VOID
```

#### 3.4.4 `BigInteger_BI2Bin` — L566-L622

```
入口: BigInteger_BI2Bin(pBI, pValue, Length)
  ├─ L574-578: if (pBI == NULL) { *Length=0; return; }
  ├─ L594-597: if (pBI->pIntegerArray == NULL) { *Length=0; return; }
  ├─ L599: BigInteger_ClearHighBits(pBI)
  ├─ L600-619: 逐字节输出每个 limb（大端），计算有效长度
  └─ L621: *Length = pBI->IntegerLength
```

#### 3.4.5 `BigInteger_Montgomery_MulMod` — L1836-L1871

这是 Montgomery 模乘核心（`Montgomery_ExpMod` 内部循环调用）：

```
入口: BigInteger_Montgomery_MulMod(pBI_A, pBI_B, pBI_P, pBI_PInverse, Bits_Of_R, pBI_Result)
  ├─ L1848: if (*pBI_Result == NULL) BigInteger_Init(pBI_Result)
  ├─ L1852-1854: GET_BI_INS_FROM_POOL × 3   → 从 pool 获取临时 BI（追入 3.4.10）
  ├─ L1855: BigInteger_Mul(pBI_A, pBI_B, &pBI_MulMod_1)           → 追入 3.4.11
  ├─ L1856: BigInteger_Mul(pBI_MulMod_1, pBI_PInverse, &pBI_MulMod_2)
  ├─ L1857: BigInteger_Div2Exponent(pBI_MulMod_2, Bits_Of_R, &pBI_Result, &pBI_MulMod_3)
  │           → 追入 3.4.12（除以 2^Bits_Of_R，即右移 R 位）
  ├─ L1858: BigInteger_Mul(pBI_MulMod_3, pBI_P, pBI_Result)
  ├─ L1859: BigInteger_Add(pBI_MulMod_1, *pBI_Result, &pBI_MulMod_3)  → 追入 3.4.13
  ├─ L1860: BigInteger_Div2Exponent(pBI_MulMod_3, Bits_Of_R, &pBI_MulMod_2, pBI_Result)
  ├─ L1862-1865: if (pBI_MulMod_2 >= pBI_P)    ← 最终约化
  │   ├─ BigInteger_Sub(pBI_MulMod_2, pBI_P, pBI_Result)
  │   └─ else BigInteger_Copy(pBI_MulMod_2, pBI_Result)
  └─ L1867-1870: release_temporal_usage_big_interger × 3 + POOL 检查
算法: Montgomery REDC 约化 — T = A*B; m = T * P' mod R; t = (T + m*P) / R
```

#### 3.4.6 `BigInteger_Montgomery_ExpMod` — L1874-L1987

**这是 crypt_dh 的核心算法**（RFC 2631 要求的 DH 模幂）：

```
入口: BigInteger_Montgomery_ExpMod(pBI_G, pBI_E, pBI_P, pBI_Result)
  ├─ L1889: BigInteger_record_time_begin(&exp_mod_op)
  ├─ L1891-1895: GET_BI_INS_FROM_POOL × 2 + AllocSize 50 字节垫
  │
  ├─ 特殊路径（快速退出）:
  │   L1898-1901: G == 0 → Result = 0, goto memory_free
  │   L1903-1906: G == 1 → G mod P, goto memory_free
  │   L1908-1911: E == 1 → G mod P, goto memory_free
  │   L1913-1917: E == 2 → Square2(G) mod P, goto memory_free
  │
  ├─ L1919-1923: GET_BI_INS_FROM_POOL × 5 (pBI_A, pBI_X, pBI_R, pBI_PInverse, pBI_1)
  │
  ├─ L1925-1930: Init + Bin2BI(1) + AllocSize
  │
  ├─ 分支: WSC_INCLUDED 快速路径（L1931-1938）
  │   └─ 若 P == WPS_DH_P_VALUE，直接加载预计算 X/R/PInverse
  │
  ├─ 通用路径（L1940-1958）:
  │   ├─ BitsOfBI(P, &Bits_Of_P)          → 3.4.15
  │   ├─ 分配 R = 2^(Bits_Of_P)（仅最高位置位）
  │   ├─ BigInteger_Inverse(R, P, &PInverse) → 3.4.16（扩展欧几里得）
  │   └─ BigInteger_Div(R, P, &X)          → 3.4.17（X = 1*R mod P）
  │
  ├─ L1961-1962: A = G * R mod P
  │
  ├─ 主循环（L1967-1974）: ← 关键计算
  │   for (Index = Bits_Of_E; Index > 0; Index--) {
  │       Temp1 = X * X (Montgomery)
  │       if (E[Index]) X = A * Temp1 (Montgomery)
  │       else          X = Temp1
  │   }
  │
  ├─ L1976: Result = X * 1 (Montgomery)    ← 从 Montgomery 域转换回普通域
  │
  ├─ L1977-1981: release_temporal_usage × 5
  ├─ L1982-1984 [memory_free]: release × 2
  └─ L1985-1986: POOL 检查 + record_time_end
算法: 从左到右二进制指数扫描（指数按位），搭配 Montgomery 乘法
```

#### 3.4.7 `release_temporal_usage_big_interger` — L225-L238

```
入口: release_temporal_usage_big_interger(pBI)
  ├─ L228-234: if (*pBI && (*pBI)->invalid == TRUE)
  │   └─ 标记 invalid = FALSE（归还到 pool）
  └─ L235-237: else BigInteger_Free(pBI)    ← 非 pool 对象正常释放
关键: pool 对象不释放内存，仅标记，避免频繁 alloc/free
```

#### 3.4.8 `BigInteger_AllocSize` — L466-L521

```
入口: BigInteger_AllocSize(pBI, Length)
  ├─ L472-473: if (Length <= 0) return
  ├─ L475-478: if (*pBI == NULL) BigInteger_Init(pBI)
  ├─ L481-484: 计算 ArrayLength（Length / 4 向上取整）
  ├─ L486-487: 若现有空间不够则 Free_AllocSize
  ├─ L489-515: 若 pIntegerArray == NULL，重新 os_alloc_mem
  │           分配失败则打印并 return（pBI 为已 Init 但无数据的状态）
  └─ L518-520: NdisZeroMemory + 设置 ArrayLength/IntegerLength
异常路径: L510-512 分配失败 → return，函数进入"已 init 但无数据"的中间状态
```

#### 3.4.9 `BigInteger_ClearHighBits` — L524-L556

```
入口: BigInteger_ClearHighBits(pBI)
  ├─ L530: if (pBI==NULL || pIntegerArray==NULL) return
  ├─ L535-536: 从高到低扫描，跳过 0 limb
  ├─ L538-545: 找到非零 limb 后，计算实际字节数
  ├─ L548-555: 更新 IntegerLength / ArrayLength / Signed
```

#### 3.4.10 `GET_BI_INS_FROM_POOL` 宏 — L66-L69

```c
#ifdef BI_POOL
#define GET_BI_INS_FROM_POOL(_ptr) {_ptr = get_temporal_usage_big_interger(); }
#else
#define GET_BI_INS_FROM_POOL(_ptr)    // 空操作
#endif
```
当 `BI_POOL` 未定义时，此宏为空，pool 指针保持 NULL → `release_temporal_usage_big_interger` 走 `BigInteger_Free` 分支。

#### 3.4.11 `BigInteger_Mul` — L1025-L1113

```
入口: BigInteger_Mul(pFirstOperand, pSecondOperand, pBI_Result)
  ├─ L1037-1041: NULL 检查
  ├─ L1051-1055: 乘数含 0 → AllocSize(1) → goto output
  ├─ L1058-1061: 乘数为 1 → Copy 另一操作数
  ├─ L1063-1066: 同上
  ├─ L1068: AllocSize(len_A + len_B)
  ├─ L1070-1092: 嵌套循环（教科书乘法 O(n*m)）
  │   for each limb A:
  │       Carry=0; FirstValue = A[i]
  │       if FirstValue==0 continue
  │       for each limb B:
  │           SecondValue = B[j] * FirstValue
  │           Sum = Result[i+j] + SecondValue + Carry
  │           Result[i+j] = Sum & 0xffffffff
  │           Carry = Sum >> 32
  └─ L1095: Signed = Signed_A * Signed_B
```

#### 3.4.12 `BigInteger_Div2Exponent` — L1563-L1705

```
入口: BigInteger_Div2Exponent(pBI, Exponent, pBI_Result, pBI_Remainder)
  ├─ L1576-1581: pBI == NULL → *Result = *Remainder = NULL; return
  ├─ L1583: BitsOfBI(pBI, &Bites_Of_BI)
  ├─ L1585-1589: if Bites_Of_BI < Exponent → Result=0, Remainder=Copy(pBI); return
  ├─ L1591-1615: 计算 Result/Remainder 的字节长度
  ├─ L1618-1656: 位操作循环将高位移入 Result
  └─ L1664-1699: 位操作循环将低位移入 Remainder
实现: 按位段复制，支持任意位宽右移
```

#### 3.4.13 `BigInteger_Add` — L779-L888

```
入口: BigInteger_Add(pFirstOperand, pSecondOperand, pBI_Result)
  ├─ L793-797: NULL 检查
  ├─ L808-811: *pBI_Result == NULL → Init
  ├─ L813: UnsignedCompare
  ├─ L815-818: 异号等值 → AllocSize(1); return（结果为 0）
  ├─ L832-868: 同号 → 逐 limb 加 + Carry（O(n)）
  └─ L856-868: 异号 → 转为 Sub 运算
```

#### 3.4.14 `BigInteger_Sub` — L891-L1022

```
入口: BigInteger_Sub(pFirstOperand, pSecondOperand, pBI_Result)
  ├─ L904-908: NULL 检查
  ├─ L919-922: *pBI_Result == NULL → Init
  ├─ L926-929: 同号等值 → AllocSize(1); return（结果为 0）
  ├─ L940-983: 同号 → 逐 limb 借位减法
  └─ L984-1003: 异号 → 转为 Add 运算
```

#### 3.4.15 `BigInteger_BitsOfBI` — L680-L694

```
入口: BigInteger_BitsOfBI(pBI, Bits_Of_P)
  └─ 循环找最高位 1 的位置 → Bits_Of_P = ArrayLength*32 - Shift
```

#### 3.4.16 `BigInteger_Inverse` — L1473-L1558

```
入口: BigInteger_Inverse(pFirstOperand, pSecondOperand, pFirstInverse, pSecondInverse)
  扩展欧几里得算法求模逆:
  ├─ 初始化 X2=1, Y1=1, 复制 A=pFirst, B=pSecond
  ├─ L1520-1532: while (B > 0)
  │   ├─ Div(A, B, &Q, &R)
  │   ├─ X = X2 - Q * X1
  │   ├─ Y = Y2 - Q * Y1
  │   └─ A=B; B=R; 轮换变量
  ├─ L1534-1539: X2 负数修正 (+SecondOperand)
  └─ L1541-1542: Y2 负数修正（取正）
调用点: Montgomery ExpMod 中计算 PInverse = R^(-1) mod P
```

#### 3.4.17 `BigInteger_Div` — L1264-L1348+

```
入口: BigInteger_Div(pFirstOperand, pSecondOperand, pBI_Result, pBI_Remainder)
  ├─ L1291-1295: NULL 检查
  ├─ L1298-1301: 除数为 0 → 打印，return
  ├─ L1319-1323: 除数为 1 → Copy(被除数); Remainder=0; goto output
  ├─ L1327-1335: CompareResult == 0 → Result=1, Remainder=0
  │               CompareResult == -1 → Result=0, Remainder=Copy(被除数)
  └─ L1337+: 长除法（教科书算法）...
```

---

## 四、关键行号索引

### crypt_bignum.c

| 行号 | 标识 | 说明 |
|---|---|---|
| L139 | `#ifndef RT_CFG80211_SUPPORT` | 最外层守卫 |
| L140 | `#ifdef DOT11_SAE_OPENSSL_BN` | OpenSSL BN 分支选择 |
| L148-152 | `#ifdef __KERNEL__` | DEBUGPRINT 内核/用户态分支 |
| L154 | `Bignum_Print` | 调试打印入口 |
| L172 | `Bignum_Print_with_cat_and_lvl` | 带类别/级别过滤的打印 |
| L185 | `Bignum_Init` | BN_new 封装 |
| L193 | `Bignum_Free` | BN_free 封装 |
| L201 | `Bignum_getlen` | 读取 top*4 |
| L207 | `Bignum_Get_rand_range` | BN_rand_range 封装 |
| L212 | `Bignum_BI2Bin` | BN_bn2bin 封装 |
| L222 | `Bignum_BI2Bin_with_pad` | 带填充的二进制转换 |
| L243 | `Bignum_Bin2BI` | BN_bin2bn 封装 |
| L254 | `Bignum_Copy` | BN_dup 封装 |
| L264 | `Bignum_UnsignedCompare` | BN_ucmp 封装 |
| L295 | `Bignum_Mod` | BM_CTX_new/BN_mod/BN_CTX_free |
| L319 | `Bignum_Mod_Mul` | BN_mod_mul 封装 |
| L364 | `Bignum_Mod_Square` | BN_mod_sqr 封装 |
| L387 | `Bignum_Mod_Add` | BN_mod_add + **双重 BN_CTX 资源防护**（L399-409） |
| L417 | `Bignum_Mod_Sub` | BN_mod_sub 封装 |
| L439 | `Bignum_Mod_Add_quick` | BN_mod_add_quick |
| L452 | `Bignum_Mod_Sub_quick` | BN_mod_sub_quick |
| L465 | `Bignum_Mod_Div` | 模除法（BN_mod_inverse + Bignum_Mod_Mul） |
| L498 | `Bignum_Mod_Sqrt` | Tonelli-Shanks（BN_mod_sqrt） |
| L519 | `Bignum_Shift_Right1` | BN_div_word 实现右移1 |
| L546 | `Bignum_is_quadratic_residue` | 欧拉准则判定 |
| L579 | `Bignum_Add_DW` | **空函数，无实现** |
| L586 | `Bignum_Mod_DW` | 位运算模 2^n |
| L595 | `Bignum_Montgomery_ExpMod` | **核心：Montgomery 模幂** |
| L618 | `Bignum_Mod_Mul_Inverse` | BN_mod_inverse 封装 |
| L644 | `#endif /* DOT11_SAE_OPENSSL_BN */` | 条件编译结束 |
| L645 | `#endif /* RT_CFG80211_SUPPORT */` | 外层条件编译结束 |

### crypt_dh.c

| 行号 | 标识 | 说明 |
|---|---|---|
| L29 | `#ifndef RT_CFG80211_SUPPORT` | 外层守卫 |
| L57 | `DH_PublicKey_Generate` | **入口 1：DH 公钥生成** |
| L81-110 | 参数验证段 | 5 条验证 → return（无资源时） |
| L115-118 | `BigInteger_Init × 4` | 分配 4 个 BIG_INTEGER |
| L119-121 | `BigInteger_Bin2BI × 3` | 二进制转大数 |
| L127 | `BigInteger_Montgomery_ExpMod` | **核心计算：G^PrivKey mod P** |
| L131 | `BigInteger_BI2Bin` | 结果转二进制 |
| L132-135 | `BigInteger_Free × 4` | 释放 |
| L161 | `DH_SecretKey_Generate` | **入口 2：DH 共享密钥生成** |
| L184-213 | 参数验证段 | 5 条验证 → return |
| L218-221 | `BigInteger_Init × 4` | 分配 |
| L230 | `BigInteger_Montgomery_ExpMod` | **核心计算：PubKey^PrivKey mod P** |
| L234-238 | 输出 + 释放 | |

### crypt_biginteger.c（被调关键函数）

| 行号 | 标识 | 说明 |
|---|---|---|
| L387 | `BigInteger_Init` | 分配/初始化 BIG_INTEGER |
| L454 | `BigInteger_Free` | 释放 BIG_INTEGER |
| L466 | `BigInteger_AllocSize` | 分配 limb 数组 |
| L524 | `BigInteger_ClearHighBits` | 清高位、修正长度 |
| L566 | `BigInteger_BI2Bin` | BigInteger → 二进制 |
| L644 | `BigInteger_Bin2BI` | 二进制 → BigInteger |
| L680 | `BigInteger_BitsOfBI` | 计算比特位宽 |
| L735 | `BigInteger_Copy` | 复制 BigInteger |
| L752 | `BigInteger_UnsignedCompare` | 无符号比较 |
| L779 | `BigInteger_Add` | 加法（O(n)） |
| L891 | `BigInteger_Sub` | 减法 |
| L1025 | `BigInteger_Mul` | 乘法（O(n*m)） |
| L1264 | `BigInteger_Div` | 除法 + 取模 |
| L1473 | `BigInteger_Inverse` | 扩展欧几里得求逆 |
| L1563 | `BigInteger_Div2Exponent` | 除以 2^n |
| L1836 | `BigInteger_Montgomery_MulMod` | Montgomery 模乘（REDC） |
| L1874 | `BigInteger_Montgomery_ExpMod` | **Montgomery 模幂（核心算法）** |
| L225 | `release_temporal_usage_big_interger` | Pool 归还/释放 |

---

## 五、异常路径与资源管理汇总

### 5.1 内存分配失败路径

| 位置 | 分配函数 | 失败行为 | 后续影响 |
|---|---|---|---|
| crypt_bignum.c:300 | `BN_CTX_new()` | **LOG + return**（函数中止） | 函数不执行计算 |
| crypt_bignum.c:402 | `BN_new()` | LOG + BN_CTX_free + return | 函数中止，ctx 已释放 |
| crypt_biginteger.c:414 | `os_alloc_mem` (BIG_INTEGER) | LOG + return FALSE | **DH 调用方未检查返回值** |
| crypt_biginteger.c:508 | `os_alloc_mem` (limb数组) | LOG + return | **BigInteger 进入"无数据"中间态**，后续访问 pIntegerArray==NULL 可能导致未定义行为 |
| crypt_biginteger.c:1949 | `os_alloc_mem` (R值) | **goto memory_free** | 跳过后续运算，正常释放 pool 资源 |

### 5.2 空指针/无效数据路径

| 位置 | 条件 | 行为 |
|---|---|---|
| BigInteger_BI2Bin:574 | pBI == NULL | *Length=0, return |
| BigInteger_BI2Bin:594 | pIntegerArray == NULL | *Length=0, return |
| BigInteger_Sub:904 | operand NULL | LOG, return（不设结果） |
| BigInteger_Mul:1037 | operand NULL | LOG, return |
| BigInteger_Add:793 | operand NULL | LOG, return |
| BigInteger_Print:306 | pBI/pIntegerArray NULL | return |

### 5.3 资源泄漏风险点

| 函数 | 资源 | 有条件释放？ | 分析 |
|---|---|---|---|
| `Bignum_Mod` | bnctx (BN_CTX*) | 是 | L303 失败直接 return **不释放**→但此时 bnctx 为 NULL，实际无泄漏 |
| `Bignum_Mod_Add` | bnctx (BN_CTX*) | 是 | L399 失败 return 同前；L407 失败时主动 BN_CTX_free |
| `BigInteger_Montgomery_ExpMod` | pRValue | 是 | L1951 goto memory_free 释放 |
| `BigInteger_Montgomery_ExpMod` | pool BI ×7 | 是 | memory_free 标签释放 Temp1/Temp2 |
| 所有 BN_* 函数 | BIGNUM via BN_CTX | 是 | BN_CTX_free 一次性释放所有临时 BIGNUM |

### 5.4 条件编译未覆盖分支

| 开关 | crypt_bignum.c | crypt_biginteger.c |
|---|---|---|
| `RT_CFG80211_SUPPORT` 定义 | 整个文件空 | 整个文件空 |
| `!RT_CFG80211_SUPPORT` + `DOT11_SAE_OPENSSL_BN` | 编译（OpenSSL 封装） | **排除**（且 `BIG_INTEGER` 类型未定义，引用编译错误） |
| `!RT_CFG80211_SUPPORT` + `!DOT11_SAE_OPENSSL_BN` | **排除**（且 `BIGNUM` 类型未定义，引用编译错误） | 编译（自研 BigInteger） |

**结论**: crypt_dh.c 依赖 `struct _BIG_INTEGER_STRUC`（`crypt_biginteger.h`），该结构在 `DOT11_SAE_OPENSSL_BN` 定义时被 `#ifndef DOT11_SAE_OPENSSL_BN` 排除（L51），因此 crypt_bignum.c 与 crypt_dh.c **不能同时编译**。两者为 SAE 实现的两种互斥后端。

---

## 六、循环与关键算法复杂度

| 位置 | 循环类型 | 迭代次数 | 复杂度 |
|---|---|---|---|
| crypt_bignum.c:161 | `for(i = dmax-1; i >= 0; i--)` | dmax (≈top) | O(n) 打印 |
| crypt_biginteger.c:535 | `while (BIArrayIndex >= 0 && ...==0)` | ArrayLength | O(n) 扫高位 |
| crypt_biginteger.c:609 | `while (ValueIndex < IntegerLength)` | IntegerLength 字节 | O(n) 转二进制 |
| crypt_biginteger.c:663 | `while (ValueIndex < Length)` | Length 字节 | O(n) 二进制转大数 |
| crypt_biginteger.c:840 | `for (BIArrayIndex < ArrayLength)` | ArrayLength | O(n) 加法 |
| crypt_biginteger.c:956 | `for (BIArrayIndex < ArrayLength)` | ArrayLength | O(n) 减法 |
| crypt_biginteger.c:1070+1077 | 双重 `for` | Array_A × Array_B | **O(n×m)** 乘法 |
| crypt_biginteger.c:1520 | `while (B > 0)` | 平均 O(log min(A,B)) | 扩展欧几里得 |
| crypt_biginteger.c:1625 | `while (Bits_Of_Result > 0)` | Bites_Of_BI 约 n×32 | O(n) 位操作 |
| crypt_biginteger.c:1664 | `while (Bits_Of_Remainder > 0)` | 同上 | O(n) 位操作 |
| crypt_biginteger.c:1967 | `for (Index = Bits_Of_E; Index > 0; Index--)` | Bits_Of_E | **O(bits_of_E)** 循环，每次内部调用 Montgomery_MulMod（含 O(n²) 乘法）× 1~2 次 |

**Montgomery_ExpMod 总复杂度**: O(bits_of_E × n²) ，其中 n 为 P 的 limb 数

---

## 七、汇总表

### 模块架构

```
┌─────────────────────────────────────────────────────────────┐
│  SAE / OWE / ECC 上层                                      │
│  (saecmm.c, ecc.c, owe_cmm.c)                              │
├─────────────────────────────────────────────────────────────┤
│  crypt_dh.c (DH 密钥交换 RFC 2631)                         │
│    DH_PublicKey_Generate ─────────────────────────────────┐ │
│    DH_SecretKey_Generate  ───────────────────────────────┐│ │
├─────────────────────────────────────────────────────────┐├┤ │
│  DOT11_SAE_OPENSSL_BN?  ──YES──→  crypt_bignum.c       │││ │
│  │                          │    (BN_* 薄封装 24函数)   │││ │
│  │                          │    BN_new/BN_free/BN_mod_*│││ │
│  NO                        │                          │││ │
│  │                         │   bn.h (BIGNUM 结构体)   │││ │
│  ▼                         │                          │││ │
│  crypt_biginteger.c        │                          │││ │
│  (自研 BigInteger 全实现)  │                          │││ │
│  19 个公开 + 3 个 static   │                          │││ │
│  BigInteger_Init/Free/     │                          │││ │
│    *Montgomery_ExpMod      │                          │││ │
│  ndis_spin_lock 保护 pool  │                          │││ │
│  BI_POOL / BI_TIME_REC    │                          │││ │
└────────────────────────────┘                          │││ │
  ▲                          ▲                         │││ │
  │                          │                         │││ │
  └──────────────────────────┴─── 调用 BigInteger_* ───┘││ │
                                                       ││ │
                    crypt_dh 调用的 BigInteger 函数:     ││ │
                    BigInteger_Init / Free              ││ │
                    BigInteger_Bin2BI / BI2Bin           ││ │
                    BigInteger_Montgomery_ExpMod ←───────┘│ │
                                                          │ │
                    外部宏: RT_DH_PublicKey_Generate ──────┘ │
                            RT_DH_SecretKey_Generate ────────┘
```

### 函数统计

| 指标 | crypt_bignum.c | crypt_dh.c | crypt_biginteger.c (追入) |
|---|---|---|---|
| 总行数 | 645 | 241 | 3440 |
| 有效函数 | 24 | 2 | ~22 |
| static 函数 | 0 | 0 | 3 |
| 空函数（stub） | 1 (`Add_DW`) | 0 | 0 |
| 调用的外部符号 | ~18 个 BN_* | 4 个 BigInteger_* | ~6 个 NDIS API |
| EXPORT_SYMBOL | 无 | 无 | 无 |
| 锁 | 无 | 无 | `NDIS_SPIN_LOCK` bi_pool_lock |
| 内部循环 | O(dmax) 打印 | n/a | O(n)~O(n²) |
| 资源 ctx | BN_CTX 按函数分配释放 | n/a | BI_POOL + spin lock |

---

*追溯完成。所有读取基于文件原文，函数链已追踪至末尾 static 函数和 OpenSSL API 声明层。*
