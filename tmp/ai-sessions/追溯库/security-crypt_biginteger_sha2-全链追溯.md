# 全链追溯报告：`crypt_biginteger.c` + `crypt_sha2.c`

> 追溯日期：2026-07-11  
> SDK 版本：MediaTek MT7916/MT798x WiFi7 SDK  
> 文件路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/security/`  
> 总行数：`crypt_biginteger.c` — 3440 行，`crypt_sha2.c` — 1130 行

---

## 目录

1. [条件编译总览](#1-条件编译总览)
2. [crypt_biginteger.c 逐行数据](#2-crypt_bigintegerc-逐行数据)
3. [crypt_sha2.c 逐行数据](#3-crypt_sha2c-逐行数据)
4. [调用链（上行→下行）](#4-调用链上行下行)
5. [有源码识别](#5-有源码识别)
6. [汇总表](#6-汇总表)

---

## 1. 条件编译总览

### 1.1 `crypt_biginteger.c` 条件分支

| 宏 | 位置 | 作用 |
|---|---|---|
| `RT_CFG80211_SUPPORT` | L15, L3440 | 顶层门控：当此宏定义时，整个文件被跳过（`#ifndef`） |
| `LINUX` | L19, L3370~ | 仅在 Linux 内核态引入 `<linux/time.h>` 及 `jiffies_to_msecs()` |
| `__KERNEL__` | L23~L27 | 选择 DEBUGPRINT：内核态用 `MTWF_PRINT`，用户态用 `printf` |
| `WSC_INCLUDED` | L34, L88, L1443, L1470, L1931, L2099, L2105 | WPS/WSC 相关的 DH 参数数据（R、X、PInverse 值表），及 ExpMod 中的 WPS 快速路径 |
| `BI_POOL` | L111, L136 | BIG_INTEGER 对象池管理（预分配 500 个临时对象） |
| `BI_POOL_DBG` | L107, L109 | 对象池调试计数器 `expected_cnt[25]` |
| `BI_TIME_REC` | L788~, L799~, L872~, L910~, L1006~, L1033~, L1043~, L1097~, L1124~, L1134~, L1246~, L1276~, L1282~, L1424~, L2171~, L2300~ | 各运算操作的时间记录（`do_gettimeofday`） |
| `CRYPT_GPL_ALGORITHM` | L3440 | 文件末尾 `#endif` 注释（但开头是 `#ifndef RT_CFG80211_SUPPORT`，注释疑似过时） |

### 1.2 `crypt_sha2.c` 条件分支

| 宏 | 位置 | 作用 |
|---|---|---|
| `RT_CFG80211_SUPPORT` | L15, L1129 | 顶层门控 |
| `SHA1_SUPPORT` | L47, L56, L135, L382 | SHA-1 全套实现（Init / Hash / Append / End / 一键 RT_SHA1） |
| `SHA256_SUPPORT` | L59, L88, L385, L630 | SHA-256 全套 + `rt_sha256_vector()` |
| `SHA384_SUPPORT` | L91, L124, L633, L877 | SHA-384 全套 + `rt_sha384_vector()` |
| `SHA512_SUPPORT` | L126, L131, L879, L1123 | SHA-512 全套 + `rt_sha512_vector()` |

**注意**：SHA-1、SHA-256、SHA-384、SHA-512 在 `crypt_sha2.h` L47~L50 中被**无条件定义**（`#define SHA1_SUPPORT` 等），因此在实际编译时**四个算法分支全部生效**。

---

## 2. crypt_biginteger.c 逐行数据

### 2.1 行段总览

| 行区间 | 主要内容 |
|---|---|
| L1~L14 | 版权声明 |
| L15~L27 | 顶层 `#ifndef RT_CFG80211_SUPPORT`、头文件引用、DEBUGPRINT 宏定义 |
| L29~L33 | 位操作宏（UINT32_HBITS、UINT32_LBITS、UINT32_GETBYTE、UINT64_HBITS、UINT64_LBITS） |
| L34~L88 | `#ifdef WSC_INCLUDED`：WPS DH R 值（193 字节）和 X 值（184 字节）静态常量表 |
| L90~L118 | 全局变量：`Value_0`/`Value_1`、`pBI_S`/`pBI_O`、时间记录结构体、分配计数器、`#ifdef BI_POOL` 对象池、`#ifdef BI_POOL_DBG` 调试阵列、锁状态 |
| L120~L134 | `big_integer_lock_init()` / `big_integer_lock_deinit()` — 自旋锁的分配/释放 |
| L136~L223 | `#ifdef BI_POOL`：`big_integer_pool_init()`、`big_integer_pool_deinit()`、`get_temporal_usage_big_interger()`、`sae_dump_pool_info_check()` — 对象池管理四件套 |
| L225~L238 | `release_temporal_usage_big_interger()` — 优先归还池、失败才 `BigInteger_Free` |
| L241~L256 | `show_float()` — 调试用的浮点数展示辅助 |
| L258~L297 | 时间记录辅助函数：`BigInteger_record_time()`、`_begin()`、`_end()`、`_ns()` |
| L301~L344 | `BigInteger_Print()` — 打印大整数；`randombyte()` — 8 位 LFSR 伪随机 |
| L346~L386 | `BigInteger_rand_range()` — 基于 LFSR 的范围内随机大整数生成（最多 100 次尝试） |
| L387~L426 | `BigInteger_Init()` — 核心初始化（分配+清零+符号=1） |
| L429~L463 | `BigInteger_Free_AllocSize()` / `BigInteger_Free()` — 释放内存（含锁保护） |
| L466~L521 | `BigInteger_AllocSize()` — 按字节长度分配 UINT32 阵列 |
| L524~L556 | `BigInteger_ClearHighBits()` — 去掉高位无效零，调整实际长度 |
| L558~L562 | `BigInteger_getlen()` — 获取整数长度 |
| L566~L641 | `BigInteger_BI2Bin()` / `BigInteger_BI2Bin_with_pad()` — 大整数→字节串（含可选填充） |
| L644~L676 | `BigInteger_Bin2BI()` — 字节串→大整数 |
| L679~L694 | `BigInteger_BitsOfBI()` — 计算最高位位置 |
| L697~L732 | `BigInteger_GetBitValue()` / `BigInteger_GetByteValue()` — 按位/按字节取值 |
| L735~L749 | `BigInteger_Copy()` — 大整数复制 |
| L752~L776 | `BigInteger_UnsignedCompare()` — 无符号比较（-1/0/1） |
| L779~L888 | `BigInteger_Add()` — 带符号加法（含 `BI_TIME_REC` 计时、池管理） |
| L891~L1022 | `BigInteger_Sub()` — 带符号减法 |
| L1025~L1113 | `BigInteger_Mul()` — 大整数乘法（O(n²) 学校算法） |
| L1116~L1261 | `BigInteger_Square()` — 大整数平方（优化算法，分三步：平方项、交叉积、左移合并） |
| L1264~L1440 | `BigInteger_Div()` — 大整数除法（返回商和余数） |
| L1443~L1470 | `#ifdef WSC_INCLUDED`：`WPS_DH_PInverse_VALUE` 静态常量表（192 字节） |
| L1473~L1558 | `BigInteger_Inverse()` — 扩展欧几里得算法求逆元（static，仅内部调用） |
| L1563~L1705 | `BigInteger_Div2Exponent()` — 按 2 的指数次幂除法（位运算实现商+余数） |
| L1708~L1833 | `BigInteger_Square2()` — 平方 v2（与 Square 算法同构，使用池管理、不同命名、包含 POOL_COUNTER_CHECK） |
| L1836~L1871 | `BigInteger_Montgomery_MulMod()` — 蒙哥马利模乘（核心：Mul + Mul(PInverse) + Div2Exponent + Mul + Add + Div2Exponent + Sub） |
| L1874~L1987 | `BigInteger_Montgomery_ExpMod()` — 蒙哥马利模幂（核心：R 计算、Inverse、平方乘、Montgomery_MulMod 循环） |
| L1990~L2028 | `BigInteger_Montgomery_MulMod_with_mont()` — 带预计算 mont 结构的蒙哥马利模乘 |
| L2031~L2154 | `BigInteger_Montgomery_ExpMod_with_mont()` — 带预计算 mont 结构的蒙哥马利模幂 |
| L2157~L2316 | `BigInteger_Mod()` — 大整数模运算（类 Div 算法，只返回余数） |
| L2318~L2332 | `BigInteger_Mod_Mul()` — 模乘（Mul + Mod） |
| L2334~L2373 | `BigInteger_is_zero()` / `BigInteger_is_one()` / `BigInteger_is_odd()` — 谓词检查 |
| L2376~L2382 | `BigInteger_Mod_Square()` — 模平方（Mod_Mul(x,x)） |
| L2384~L2397 | `BigInteger_Mod_Add()` — 模加 |
| L2400~L2428 | `BigInteger_Mod_Sub()` — 模减（含负数处理） |
| L2431~L2470 | `BigInteger_Mod_Add_quick()` / `BigInteger_Mod_Sub_quick()` — 快速模加减（节省一次 Mod） |
| L2473~L2496 | `BigInteger_Mod_Div()` — 模除（Mod_Mul_Inverse → Mod_Mul） |
| L2500~L2641 | `BigInteger_Mod_Sqrt()` — Tonelli-Shanks 算法实现模平方根（依赖 Montgomery_ExpMod_with_mont） |
| L2643~L2688 | `BigInteger_Euclidean_Div()` — 扩展欧几里得除法迭代（用于求逆） |
| L2690~L2723 | 静态测试数据：`test[192]`（3072-bit 大素数？）、`test2[11]` |
| L2726~L2797 | `BigInteger_Mod_Mul_Inverse()` — 模乘逆（调用 Euclidean_Div） |
| L2799~L2809 | `BigInteger_Mod_Mul_Inverse2()` — 模乘逆 v2（调用 BigInteger_Inverse） |
| L2813~L2945 | `BigInteger_Sqrt()` — 大整数平方根（牛顿迭代法） |
| L2947~L2998 | `BigInteger_Shift_Right1()` — 大整数右移 1 位 |
| L3000~L3021 | `BigInteger_Mod_Shift_Left()` — 模左移（Mod_Mul * 2^bit） |
| L3024~L3089 | `BigInteger_Shift_Left()` — 大整数左移 N 位（**注意注释：do not use this api (unknown bug)**） |
| L3092~L3128 | `BigInteger_minus_one()` / `BigInteger_plus_one()` — 加减 1（in-place） |
| L3132~L3154 | `BigInteger_is_quadratic_residue()` — 二次剩余判断（Euler 准则：q^((p-1)/2) ≡ 1 mod p） |
| L3156~L3194 | `BigInteger_Montgomery_ExpMod32()` — 32-bit 简化模幂（用于小指数专用路径） |
| L3196~L3226 | `BigInteger_DWtoBI()` / `BigInteger_Add_DW()` — 双字→大整数 / 大整数加双字 |
| L3229~L3236 | `BigInteger_Mod_DW()` — 大整数对双字取模 |
| L3240~L3271 | `BigInteger_DtoH()` — 十进制转十六进制（大整数进制转换） |
| L3273~L3438 | `BigInteger_dump_time()` — 所有算子时间统计输出（add/sub/mul/div/mod/square/sqrt/exp_mod/div_mod/sqrt_mod/mod_mul_inv/simple_exp_mod） |
| L3439~L3440 | 文件结束标记 + `#endif /* CRYPT_GPL_ALGORITHM */` |

### 2.2 内部调用依赖图（函数级）

```
BigInteger_rand_range()
  ├── BigInteger_getlen()
  ├── randombyte()
  ├── BigInteger_Bin2BI()
  ├── BigInteger_is_zero()
  ├── BigInteger_is_one()
  ├── BigInteger_UnsignedCompare()
  ├── BigInteger_Copy()
  └── BigInteger_Free()

BigInteger_Init()
  └── os_alloc_mem()

BigInteger_Free()
  ├── BigInteger_Free_AllocSize()
  └── os_free_mem()

BigInteger_AllocSize()
  ├── BigInteger_Init()
  ├── BigInteger_Free_AllocSize()
  └── os_alloc_mem()

BigInteger_ClearHighBits()
  └── UINT32_GETBYTE() [宏]

BigInteger_BI2Bin()
  ├── BigInteger_ClearHighBits()
  └── UINT32_GETBYTE()

BigInteger_Bin2BI()
  ├── BigInteger_AllocSize()
  └── BigInteger_ClearHighBits()

BigInteger_Copy()
  ├── BigInteger_AllocSize()
  └── NdisCopyMemory()

BigInteger_Add()
  ├── BigInteger_UnsignedCompare()
  ├── BigInteger_AllocSize()
  ├── BigInteger_Init()
  ├── BigInteger_Copy()
  ├── BigInteger_Sub()
  └── BigInteger_ClearHighBits()

BigInteger_Sub()
  ├── BigInteger_UnsignedCompare()
  ├── BigInteger_AllocSize()
  ├── BigInteger_Init()
  ├── BigInteger_Copy()
  ├── BigInteger_Add()
  └── BigInteger_ClearHighBits()

BigInteger_Mul()
  ├── BigInteger_AllocSize()
  ├── BigInteger_Copy()
  └── BigInteger_ClearHighBits()

BigInteger_Square()
  ├── BigInteger_AllocSize()
  ├── BigInteger_ClearHighBits()
  ├── BigInteger_Copy()
  ├── BigInteger_Add()
  └── BigInteger_Free()

BigInteger_Div()
  ├── BigInteger_UnsignedCompare()
  ├── BigInteger_AllocSize()
  ├── BigInteger_Copy()
  ├── BigInteger_Init()
  ├── BigInteger_GetByteValue()
  ├── BigInteger_Mul()
  ├── BigInteger_Sub()
  ├── BigInteger_Add()
  ├── BigInteger_ClearHighBits()
  └── BigInteger_Bin2BI()

BigInteger_Inverse()          [static]
  ├── BigInteger_Div()
  ├── BigInteger_Mul()
  ├── BigInteger_Sub()
  ├── BigInteger_Copy()
  ├── BigInteger_Add()
  └── BigInteger_Init() / AllocSize / Free

BigInteger_Div2Exponent()     [static]
  ├── BigInteger_BitsOfBI()
  ├── BigInteger_Bin2BI()
  ├── BigInteger_Copy()
  ├── BigInteger_AllocSize()
  └── BigInteger_ClearHighBits()

BigInteger_Square2()
  ├── BigInteger_AllocSize()
  ├── BigInteger_ClearHighBits()
  ├── BigInteger_Copy()
  └── BigInteger_Add()

BigInteger_Montgomery_MulMod()
  ├── BigInteger_Mul()
  ├── BigInteger_Div2Exponent()
  ├── BigInteger_Add()
  ├── BigInteger_Sub()
  ├── BigInteger_Copy()
  └── BigInteger_UnsignedCompare()

BigInteger_Montgomery_ExpMod()
  ├── BigInteger_BitsOfBI()
  ├── BigInteger_Bin2BI()
  ├── BigInteger_AllocSize()
  ├── BigInteger_Div()
  ├── BigInteger_Square2()
  ├── BigInteger_Inverse()
  ├── BigInteger_Mul()
  ├── BigInteger_Montgomery_MulMod()
  ├── BigInteger_GetBitValue()
  ├── BigInteger_Copy()
  └── BigInteger_Init() / Free / release_temporal...

BigInteger_Mod()
  ├── BigInteger_UnsignedCompare()
  ├── BigInteger_AllocSize()
  ├── BigInteger_Copy()
  ├── BigInteger_Init()
  ├── BigInteger_GetByteValue()
  ├── BigInteger_Mul()
  ├── BigInteger_Sub()
  └── BigInteger_ClearHighBits()

BigInteger_Mod_Mul()
  ├── BigInteger_Mul()
  └── BigInteger_Mod()

BigInteger_Mod_Square() → BigInteger_Mod_Mul()

BigInteger_Mod_Add()
  ├── BigInteger_Add()
  └── BigInteger_Mod()

BigInteger_Mod_Sub()
  ├── BigInteger_Sub()
  ├── BigInteger_Mod()
  └── BigInteger_Sub(pBI_P, ...) [负数情况]

BigInteger_Mod_Add_quick()
  ├── BigInteger_Add()
  ├── BigInteger_UnsignedCompare()
  └── BigInteger_Sub()

BigInteger_Mod_Sub_quick()
  ├── BigInteger_Sub()
  └── BigInteger_Add()

BigInteger_Mod_Div()
  └── BigInteger_Mod_Mul_Inverse() → BigInteger_Mod_Mul()

BigInteger_Mod_Sqrt()              [Tonelli-Shanks]
  ├── BigInteger_is_quadratic_residue()
  ├── BigInteger_is_odd()
  ├── BigInteger_Shift_Right1()
  ├── BigInteger_plus_one()
  ├── BigInteger_minus_one()
  ├── BigInteger_Copy()
  ├── BigInteger_Montgomery_ExpMod_with_mont()
  ├── BigInteger_Mod_Mul()
  ├── BigInteger_Shift_Left()
  ├── BigInteger_DWtoBI()
  └── BigInteger_is_one()

BigInteger_Euclidean_Div()
  ├── BigInteger_Div()
  ├── BigInteger_Mul()
  ├── BigInteger_Sub()
  ├── BigInteger_Copy()
  └── BigInteger_is_one() / is_zero()

BigInteger_Mod_Mul_Inverse()
  ├── BigInteger_Mod()
  ├── BigInteger_DWtoBI()
  ├── BigInteger_Euclidean_Div()
  ├── BigInteger_is_one()
  ├── BigInteger_Add()
  ├── BigInteger_Copy()
  └── BigInteger_Init()

BigInteger_Mod_Mul_Inverse2()
  └── BigInteger_Inverse()

BigInteger_Sqrt()                  [牛顿迭代]
  ├── BigInteger_GetByteValue()
  ├── BigInteger_Bin2BI()
  ├── BigInteger_Div()
  ├── BigInteger_is_zero()
  ├── BigInteger_Add()
  ├── BigInteger_Shift_Right1()
  ├── BigInteger_UnsignedCompare()
  └── BigInteger_Copy()

BigInteger_Shift_Right1()
  ├── BigInteger_AllocSize()
  ├── BigInteger_Copy()
  └── BigInteger_ClearHighBits()

BigInteger_Shift_Left()
  ├── BigInteger_AllocSize()
  ├── BigInteger_Copy()
  └── BigInteger_ClearHighBits()

BigInteger_is_quadratic_residue()
  ├── BigInteger_minus_one()
  ├── BigInteger_Shift_Right1()
  ├── BigInteger_Montgomery_ExpMod_with_mont()
  └── BigInteger_is_one()

BigInteger_Montgomery_ExpMod32()
  ├── BigInteger_Copy()
  ├── BigInteger_Bin2BI()
  ├── BigInteger_is_zero() / is_odd()
  ├── BigInteger_Mod_Mul()
  ├── BigInteger_minus_one()
  ├── BigInteger_Shift_Right1()
  └── BigInteger_Free()
```

---

## 3. crypt_sha2.c 逐行数据

### 3.1 行段总览

| 行区间 | 主要内容 |
|---|---|
| L1~L28 | 版权、文件头注释 |
| L29~L30 | `#include "rt_config.h"` |
| L33~L45 | 基础宏：SHR、ROTR、ROTL、Ch、Maj、Parity |
| L47~L56 | `#ifdef SHA1_SUPPORT`：SHA1_MASK、SHA1_K[4]、SHA1_DefaultHashValue[5] |
| L59~L88 | `#ifdef SHA256_SUPPORT`：Σ/σ 宏、SHA256_K[64]、SHA256_DefaultHashValue[8] |
| L91~L124 | `#ifdef SHA384_SUPPORT`：Σ_512/σ_512 宏、SHA384_K[80]、SHA384_DefaultHashValue[8] |
| L126~L131 | `#ifdef SHA512_SUPPORT`：SHA512_DefaultHashValue[8]（注意 SHA512 共用 SHA384_K） |
| L135~L382 | SHA-1 完整实现：Init / Hash / Append / End / RT_SHA1 |
| L385~L630 | SHA-256 完整实现：Init / Hash / Append / End / RT_SHA256 / rt_sha256_vector |
| L633~L877 | SHA-384 完整实现：Init / Hash / Append / End / RT_SHA384 / rt_sha384_vector |
| L879~L1123 | SHA-512 完整实现：Init / Hash / Append / End / RT_SHA512 / rt_sha512_vector |
| L1128~L1130 | 文件结束 + `#endif` |

### 3.2 各算法内部结构（以 SHA-256 为例，四者同构）

```
RT_SHA256()
  ├── RT_SHA256_Init()       — 加载默认 HashValue，清零 Block
  ├── RT_SHA256_Append()     — 追加消息到 Block；满 64 字节时调用 Hash
  │   └── RT_SHA256_Hash()   — 单块压缩（64 轮，W 调度 + Σ/σ + Ch/Maj）
  └── RT_SHA256_End()        — 补 1 + 补长度 → 最后一次 Hash → 输出 Digest
       └── RT_SHA256_Hash()

rt_sha256_vector()            — 多段消息的 SHA-256
  ├── RT_SHA256_Init()
  ├── RT_SHA256_Append() × N
  └── RT_SHA256_End()
```

---

## 4. 调用链（上行→下行）

### 4.1 完整上行链路

```
[WiFi 驱动核心层]
  └── ieee80211 / MLME 状态机
       ├── SAE (WPA3) 握手处理
       │    ├── wpa3/sae.c
       │    │    ├── SAE_BN_MOD_EXP_MONT → BigInteger_Montgomery_ExpMod()
       │    │    ├── SAE_BN_MOD_MUL       → BigInteger_Mod_Mul()
       │    │    ├── SAE_BN_MOD_ADD/SUB    → BigInteger_Mod_Add/Sub()
       │    │    ├── SAE_BN_MOD_DIV        → BigInteger_Mod_Div()
       │    │    ├── SAE_BN_MOD_SQRT       → BigInteger_Mod_Sqrt()
       │    │    ├── SAE_BN_MOD_MUL_INV    → BigInteger_Mod_Mul_Inverse()
       │    │    └── SAE_BN_* 其他宏        → 对应的 BigInteger_*()
       │    └── sae_cmm.h (宏封装层)
       │         ├── DOT11_SAE_OPENSSL_BN 时 → Bignum_* (openssl 桥接)
       │         └── 否则                  → BigInteger_* (本文件)
       │
       ├── OWE (Opportunistic Wireless Encryption)
       │    └── wpa3/owe.c
       │         └── RT_SHA256() / RT_SHA384()
       │
       ├── DH (Diffie-Hellman, WPS 用)
       │    └── crypt_dh.c
       │         ├── DH_PublicKey_Generate()
       │         │    └── BigInteger_Montgomery_ExpMod()
       │         └── DH_PrivateKey_Generate()
       │              └── BigInteger_rand_range()
       │
       ├── FT (Fast Transition / 802.11r)
       │    └── feature/ft/ft.c
       │         └── RT_SHA256()
       │
       ├── HMAC
       │    └── crypt_hmac.c
       │         ├── RT_SHA1()
       │         ├── RT_SHA256()
       │         ├── RT_SHA1_Init/Append/End()
       │         └── RT_SHA256_Init/Append/End()
       │
       ├── WSC (Wi-Fi Simple Config / WPS)
       │    ├── feature/wps/wsc_tlv.c
       │    │    └── RT_SHA256()
       │    └── crypt_biginteger.c (WSC_INCLUDED 快路径)
       │
       └── sec_profile.c
            └── RT_SHA256()
```

### 4.2 核心调用链图（SAE → BigInteger 最重路径）

```
sae.c (WPA3 SAE 握手)
  │
  ├─ SAE_BN_MOD_EXP_MONT (蒙哥马利模幂)
  │    └─ BigInteger_Montgomery_ExpMod()
  │         ├─ BigInteger_BitsOfBI()
  │         ├─ BigInteger_Bin2BI()
  │         ├─ BigInteger_AllocSize()
  │         ├─ BigInteger_Div()
  │         ├─ BigInteger_Inverse() [static]
  │         │    ├─ BigInteger_Div() ───→ BigInteger_Mul() → BigInteger_Sub() → Copy
  │         │    ├─ BigInteger_Mul()
  │         │    └─ BigInteger_Sub()
  │         ├─ BigInteger_Mul()
  │         ├─ BigInteger_Montgomery_MulMod()
  │         │    ├─ BigInteger_Mul()
  │         │    ├─ BigInteger_Div2Exponent() [static]
  │         │    ├─ BigInteger_Add()
  │         │    └─ BigInteger_Sub()
  │         └─ BigInteger_GetBitValue()
  │
  ├─ SAE_BN_MOD_SQRT (Tonelli-Shanks 模平方根)
  │    └─ BigInteger_Mod_Sqrt()
  │         ├─ BigInteger_is_quadratic_residue()
  │         │    └─ BigInteger_Montgomery_ExpMod_with_mont()
  │         ├─ BigInteger_is_odd()
  │         ├─ BigInteger_Shift_Right1()
  │         ├─ BigInteger_plus_one/minus_one()
  │         ├─ BigInteger_Montgomery_ExpMod_with_mont()
  │         ├─ BigInteger_Mod_Mul()
  │         │    ├─ BigInteger_Mul()
  │         │    └─ BigInteger_Mod()
  │         └─ BigInteger_DWtoBI()
  │
  ├─ SAE_BN_MOD_MUL  (模乘)
  │    └─ BigInteger_Mod_Mul()
  │         ├─ BigInteger_Mul()
  │         └─ BigInteger_Mod()
  │
  ├─ SAE_BN_MOD_DIV  (模除)
  │    └─ BigInteger_Mod_Div()
  │         ├─ BigInteger_Mod_Mul_Inverse()
  │         │    ├─ BigInteger_Mod()
  │         │    ├─ BigInteger_Euclidean_Div()
  │         │    │    ├─ BigInteger_Div()
  │         │    │    ├─ BigInteger_Mul()
  │         │    │    └─ BigInteger_Sub()
  │         │    └─ BigInteger_Add()
  │         └─ BigInteger_Mod_Mul()
  │
  ├─ SAE_BN_MOD_MUL_INV (模乘逆)
  │    └─ BigInteger_Mod_Mul_Inverse()
  │
  └─ SAE_BN_MOD_ADD/SUB (模加减)
       └─ BigInteger_Mod_Add/Sub()
            ├─ BigInteger_Add()/Sub()
            └─ BigInteger_Mod()
```

---

## 5. 有源码识别

### 5.1 有源码点

以下 API 调用是本文件中**无法追踪到 C 源码边界**的有源码调用，它们进入 MediaTek 闭源驱动层：

| 有源码函数名 | 所在文件 | 可能的二进制对象 |
|---|---|---|
| `os_alloc_mem()` | crypt_biginteger.c（~15 处调用） | `os_alloc_mem` → 闭源 OSAL 层 |
| `os_free_mem()` | crypt_biginteger.c（~10 处调用） | `os_free_mem` → 闭源 OSAL 层 |
| `NdisZeroMemory()` | 两文件各处 | `NdisZeroMemory` → 闭源 NDIS 抽象层 |
| `NdisMoveMemory()` | 两文件各处 | `NdisMoveMemory` → 闭源 NDIS 抽象层 |
| `NdisCopyMemory()` | crypt_biginteger.c L745 | `NdisCopyMemory` → 闭源 NDIS 抽象层 |
| `NdisFillMemory()` | crypt_sha2.c | `NdisFillMemory` → 闭源 NDIS 抽象层 |
| `NdisGetSystemUpTime()` | crypt_biginteger.c L268, L275, L329 | `NdisGetSystemUpTime` → 闭源 OSAL/NDIS 层 |
| `NdisAcquireSpinLock()` / `NdisReleaseSpinLock()` / `NdisFreeSpinLock()` / `NdisAllocateSpinLock()` | crypt_biginteger.c | 闭源锁管理 |
| `MTWF_PRINT()` | crypt_biginteger.c L24, L216, L219 | 闭源打印宏 |
| `MTWF_DBG()` | 两文件各处 | 闭源调试日志宏 |
| `do_gettimeofday()` | crypt_biginteger.c（`BI_TIME_REC` 条件编译） | Linux 内核 API（L786 等处） |
| `cpu2be32()` / `cpu2be64()` | crypt_sha2.c 各处 | 字节序转换 → 可能是宏，也可能有源码 |
| `OS_TRACE` | crypt_biginteger.c L213 | 闭源追踪宏 |
| `printf()` | crypt_biginteger.c L26（非内核态时） | libc（用户态调试，非闭源但非内核代码） |
| `panic()` | crypt_biginteger.c L3127, L3225 | 内核 panic（Linux 内核 API） |
| `jiffies_to_msecs()` | crypt_biginteger.c `#ifdef LINUX` | Linux 内核 API |

### 5.2 有源码类型分类

```
闭源 NDIS 抽象层（MediaTek 私有 OSAL）
  ├── os_alloc_mem / os_free_mem     — 内存分配
  ├── NdisZeroMemory / NdisMoveMemory / NdisCopyMemory / NdisFillMemory — 内存操作
  ├── NdisGetSystemUpTime             — 时间戳
  └── NdisAcquireSpinLock / Release / Free / Allocate — 锁操作

闭源打印/调试层
  ├── MTWF_PRINT — 内核态打印
  ├── MTWF_DBG   — 分类调试日志（DBG_CAT_SEC, CATSEC_ALG, DBG_LVL_*）
  └── OS_TRACE   — 调用栈追踪

Linux 内核 API（开放，但非此文件提供）
  ├── do_gettimeofday() — `#ifdef BI_TIME_REC`
  ├── panic()           — 用于未实现路径
  └── jiffies_to_msecs() — `#ifdef LINUX`

字节序（可能是宏定义在 rt_config.h 或有源码）
  └── cpu2be32 / cpu2be64
```

### 5.3 核心结论

**`crypt_biginteger.c` 和 `crypt_sha2.c` 是纯 C 的软件开发实现（Software Implementation），并非硬件卸载或闭源 blob 调用。** 所有核心算法（大整数四则运算、蒙哥马利模幂、Tonelli-Shanks 模平方根、扩展欧几里得求逆、SHA-1/256/384/512）均在源文件中完整可见。

有源码仅存在于**平台抽象层**（内存操作、锁、时间戳、打印）——这些函数不在本文件中实现，而是由 MediaTek 的闭源 NDIS/OSAL 层提供（`os_alloc_mem`、`Ndis*` 系列、`MTWF_*` 系列）。但这些有源码调用**不涉及任何密码学逻辑**，仅提供 OS 服务。

---

## 6. 汇总表

### 6.1 文件基本信息

| 项目 | crypt_biginteger.c | crypt_sha2.c |
|---|---|---|
| 总行数 | 3440 | 1130 |
| 函数总数（含 static） | ~40 | 20（SHA1/256/384/512 各 5 个 + 各 1 个 vector 函数） |
| 条件编译分支数 | 8（RT_CFG80211_SUPPORT, LINUX, __KERNEL__, WSC_INCLUDED, BI_POOL, BI_POOL_DBG, BI_TIME_REC, CRYPT_GPL_ALGORITHM） | 5（RT_CFG80211_SUPPORT, SHA1_SUPPORT, SHA256_SUPPORT, SHA384_SUPPORT, SHA512_SUPPORT） |
| 有源码调用点 | ~40+ 处 | ~20 处 |
| 算法完全开源 | [正确] 是 | [正确] 是 |
| 可独立剥离 | [警告] 仅依赖 os_alloc/Ndis* 抽象层 | [警告] 同上 |

### 6.2 四层调用栈总览

```
Layer 4: WiFi 驱动 MLME / ieee80211 协议栈（有源码）
  │
  ├── SAE (WPA3) commit/confirm 握手
  ├── OWE (WPA3 过渡) 密钥协商
  ├── WPS 注册/发现
  ├── FT 快速过渡认证
  └── 802.1X / EAPOL 密钥派生
       │
Layer 3: 安全协议抽象层（开源）
  ├── wpa3/sae.c       — SAE 协议逻辑
  ├── wpa3/owe.c       — OWE 协议
  ├── crypt_dh.c       — Diffie-Hellman
  ├── crypt_hmac.c     — HMAC-SHA1/SHA256
  └── feature/ft/ft.c  — FT 协议
       │
Layer 2: 安全原语层（开源，本文件）
  ├── crypt_biginteger.c — 大整数 + 蒙哥马利 + Tonelli-Shanks + 扩展欧几里得
  └── crypt_sha2.c       — SHA-1/256/384/512
       │
Layer 1: 平台抽象层（有源码）
  ├── os_alloc/free_mem — 内存管理
  ├── NdisZero/Move/Copy/FillMemory — 内存操作
  ├── NdisGetSystemUpTime — 时间
  ├── Ndis*SpinLock — 锁
  └── MTWF_PRINT/DBG — 打印/调试
```

### 6.3 关键密码学算子汇总

| 算子 | 算法 | 行号 | 复杂度 | 调用者 |
|---|---|---|---|---|
| 大整数初始化 | — | L387~L426 | O(1) | 几乎全部上层函数 |
| 大整数加法 | 学校竖式 | L779~L888 | O(n) | Mod_Add、Add_quick、Montgomery |
| 大整数减法 | 学校竖式 | L891~L1022 | O(n) | Mod_Sub、Sub_quick、Montgomery |
| 大整数乘法 | 学校 O(n²) | L1025~L1113 | O(n²) | Mod_Mul、Montgomery_*、Square |
| 大整数平方 | 优化平方 | L1116~L1261 | O(n²) ≈ 0.5x | Montgomery_ExpMod 内部 |
| 大整数除法 | 试商法 | L1264~L1440 | O(n²) | Mod、Div、ExpMod 初始化 |
| 蒙哥马利模乘 | Montgomery | L1836~L1871 | O(n²) | Montgomery_ExpMod 核心 |
| 蒙哥马利模幂 | L-R 平方乘 | L1874~L1987 | O(n²·log e) | SAE、DH、OWE |
| 模平方根 | Tonelli-Shanks | L2500~L2641 | O(log² p) | SAE PWE 生成（H2E） |
| 扩展欧几里得求逆 | EEA | L2643~L2797 | O(n²) | Mod_Div、Mod_Mul_Inverse |
| SHA-256 | FIPS 180-2 | L401~L629 | O(N) | HMAC、OWE、FT、SAE KDF |
| SHA-384 | FIPS 180-2 | L649~L876 | O(N) | OWE、SAE |
| SHA-512 | FIPS 180-2 | L895~L1121 | O(N) | SAE |

---

**追溯完成。** 两个文件的所有行均已逐段读取、归类。调用链清晰：有源码在 Ndis*/os_alloc/MTWF_* 抽象层，所有密码学逻辑完全开源在 C 源码中。
