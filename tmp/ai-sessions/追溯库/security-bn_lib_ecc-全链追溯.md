# 全链追溯报告：bn_lib.c + ecc.c → SAE/WPA3 安全栈

> **追溯日期**: 2026-07-11  
> **文件范围**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/security/wpa3/`  
> **分支**: `tmp/v9.2-work`

---

## 1. 编译配置总览

```
config_ap.mk:216:  WFLAGS += -DDOT11_SAE_OPENSSL_BN
```

**确认使用的编译路径**: `DOT11_SAE_OPENSSL_BN` 已定义 → 使用 OpenSSL BIGNUM 路径。  
**引用规则文件**: `security/wpa3/rules.mk:6-7` 编译 `bn_lib.o` + `ecc.o`，`security/rules.mk:26` 编译 `crypt_bignum.o`。

---

## 2. 条件编译分支全景

### 2.1 外层守卫：`#ifndef RT_CFG80211_SUPPORT`

所有涉及文件（bn_lib.c, ecc.c, sae_cmm.h, bn.h, ecc.h, crypt_bignum.c, crypt_biginteger.c）全部以此守卫包裹。  
`RT_CFG80211_SUPPORT` 定义时 → entire SAE/crypto 栈被跳过（使用 cfg80211 内核态实现）。

### 2.2 内层分支：`DOT11_SAE_OPENSSL_BN`

定义于 `sae_cmm.h` 的 `SAE_BN_*` 宏层，控制两条完全独立的 Big Number 实现路径：

| 分支 | SAE_BN 类型 | 实现源文件 | 行数 | 许可证 | 归类 |
|------|-----------|-----------|------|--------|------|
| `DOT11_SAE_OPENSSL_BN` 已定义 | `BIGNUM` (OpenSSL 结构体) | `bn_lib.c` + `crypt_bignum.c` | 6978 + 645 | OpenSSL BSD + MTK 薄封装 | **开源** |
| `DOT11_SAE_OPENSSL_BN` 未定义 | `BIG_INTEGER` (MTK 自定义) | `crypt_biginteger.c` | 3440 | MTK 专有/保密 | **有源码** |

本项目使用 **Path A（OpenSSL BN）**。

---

## 3. 文件逐层分析

### 3.1 `bn_lib.c` — 6978 行

**文件结构**:

```
L1-L109   OpenSSL 版权声明（BSD license）
L110      #ifndef RT_CFG80211_SUPPORT     ← 外层守卫
L111      (文件末尾 L6977 #endif 闭合)
L112      #ifdef DOT11_SAE_OPENSSL_BN     ← 内层守卫
L113      (文件末尾 L6976 #endif 闭合)
L114      #include "security/bn.h"        ← 唯一包含
```

**导出的全部函数（57 个公开函数 + 13 个 static 辅助）**：

| 函数 | 行号 | 说明 | 同源函数 |
|------|------|------|---------|
| `OPENSSL_cleanse` | 121 | 安全清零 | OpenSSL crypto/mem_clr.c |
| `BN_value_one` | 126 | 常量 1 | OpenSSL bn_lib.c |
| `BN_num_bits_word` | 133 | 计算 word 位数 | OpenSSL bn_lib.c |
| `BN_num_bits` | 168 | 计算 BIGNUM 位数 | OpenSSL bn_lib.c |
| `BN_clear_free` | 186 | 清除并释放 | OpenSSL bn_lib.c |
| `BN_free` | 209 | 释放 | OpenSSL bn_lib.c |
| `bn_init` | 226 | 静态初始化 | OpenSSL bn_lib.c |
| `BN_new` | 233 | 分配新 BIGNUM | OpenSSL bn_lib.c |
| `BN_secure_new` | 251 | 安全分配 | OpenSSL bn_lib.c |
| `BN_expand2` | 345 | 扩容 | OpenSSL bn_lib.c |
| `BN_dup` | 380 | 复制 | OpenSSL bn_lib.c |
| `BN_copy` | 402 | 拷贝 | OpenSSL bn_lib.c |
| `BN_swap` | 458 | 交换 | OpenSSL bn_lib.c |
| `BN_clear` | 487 | 清零 | OpenSSL bn_lib.c |
| `BN_get_word` | 498 | 取 word | OpenSSL bn_lib.c |
| `BN_set_word` | 509 | 设 word | OpenSSL bn_lib.c |
| `BN_bin2bn` | 523 | 二进制→BIGNUM | OpenSSL bn_lib.c |
| `BN_bn2binpad` | 606 | BIGNUM→二进制(定长) | OpenSSL bn_lib.c |
| `BN_bn2bin` | 614 | BIGNUM→二进制 | OpenSSL bn_lib.c |
| `BN_lebin2bn` | 619 | 小端→BIGNUM | OpenSSL bn_lib.c |
| `BN_bn2lebinpad` | 677 | BIGNUM→小端(定长) | OpenSSL bn_lib.c |
| `BN_ucmp` | 702 | 无符号比较 | OpenSSL bn_lib.c |
| `BN_cmp` | 727 | 有符号比较 | OpenSSL bn_lib.c |
| `BN_set_bit` | 780 | 置位 | OpenSSL bn_lib.c |
| `BN_clear_bit` | 805 | 清位 | OpenSSL bn_lib.c |
| `BN_is_bit_set` | 824 | 测试位 | OpenSSL bn_lib.c |
| `BN_mask_bits` | 841 | 掩码 | OpenSSL bn_lib.c |
| `BN_set_negative` | 866 | 设符号 | OpenSSL bn_lib.c |
| `BN_consttime_swap` | 933 | 常数时间交换 | OpenSSL bn_lib.c |
| `BN_security_bits` | 995 | 安全强度 | OpenSSL bn_lib.c |
| `BN_zero_ex` | 1023 | 设零 | OpenSSL bn_lib.c |
| `BN_abs_is_word` | 1029 | 判断是否等于 word | OpenSSL bn_lib.c |
| `BN_is_zero` | 1034 | 判断零 | OpenSSL bn_lib.c |
| `BN_is_one` | 1039 | 判断 1 | OpenSSL bn_lib.c |
| `BN_is_word` | 1044 | 判断 word | OpenSSL bn_lib.c |
| `BN_is_odd` | 1049 | 判断奇数 | OpenSSL bn_lib.c |
| `BN_is_negative` | 1054 | 判断负数 | OpenSSL bn_lib.c |
| `BN_to_montgomery` | 1059 | 转 Montgomery 域 | OpenSSL bn_lib.c |
| `BN_with_flags` | 1065 | 带标志的别名 | OpenSSL bn_lib.c |
| `BN_GENCB_new/free/set/set_old/get_arg` | 1076-1128 | 回调管理 | OpenSSL bn_lib.c |
| `bn_wexpand` | 1130 | 扩容(内联) | OpenSSL bn_lib.c |
| `bn_correct_top` | 1135 | 修正 top | OpenSSL bn_lib.c |
| `BN_mod_mul_montgomery` | 1863 | Montgomery 模乘 | OpenSSL bn_mont.c |
| `BN_from_montgomery` | 2011 | Montgomery 域转出 | OpenSSL bn_mont.c |
| `BN_MONT_CTX_init/free/set` | 2078-2101 | Montgomery 上下文管理 | OpenSSL bn_mont.c |
| `BN_CTX_new/free/start/end/get` | 2441-2482 | BN_CTX 管理 | OpenSSL bn_ctx.c |
| `BN_RECP_CTX_*` | 2506-2690 | 倒数除法上下文 | OpenSSL bn_recp.c |
| `BN_sqr` | 2713 | 平方 | OpenSSL bn_sqr.c |
| `BN_mod_inverse` (变体) | 2943-3451 | 模逆（含 no_branch） | OpenSSL bn_gcd.c |
| `BN_lshift1/rshift1/lshift/rshift` | 3464-3589 | 移位 | OpenSSL bn_shift.c |
| `BN_nnmod/mod_add/mod_sub/...` | 3651-3813 | 模运算系列 | OpenSSL bn_mod.c |
| `BN_add/BN_uadd/BN_usub/BN_sub` | 3859-3990 | 加减法 | OpenSSL bn_add.c |
| `BN_mod_word/div_word/add_word/...` | 4050-4239 | word 级运算 | OpenSSL bn_word.c |
| `BN_div` | 4272 | 除法 | OpenSSL bn_div.c |
| `BN_exp/mod_exp/mod_exp_mont/...` | 4605-5913 | 指数运算系列 | OpenSSL bn_exp.c |
| `BN_mul` | 6096 | 乘法 | OpenSSL bn_mul.c |
| `BN_kronecker` | 6232 | Kronecker 符号 | OpenSSL bn_kron.c |
| `BN_rand/BN_pseudo_rand/BN_rand_range` | 6533-6548 | 随机数 | OpenSSL bn_rand.c |
| `BN_mod_sqrt` | 6553 | 模平方根 Tonelli-Shanks | OpenSSL bn_sqrt.c |
| `BN_bn2hex` | 6944 | BIGNUM→十六进制串 | OpenSSL bn_print.c |

**实现特点**：  
- 完整的 32-bit BN_ULONG 实现（`#define BN_BYTES 4`）  
- 含 Comba 乘法优化（`BN_MUL_COMBA` / `BN_SQR_COMBA`）  
- 含 Montgomery 域运算、BN_CTX 临时变量池  
- 常数时间实现（`BN_mod_exp_mont_consttime`）  
- **全部代码都是 OpenSSL 对应源文件的直译移植**，非 MTK 原创

---

### 3.2 `ecc.c` — 1604 行

**文件结构**:

```
L1    #ifndef RT_CFG80211_SUPPORT
L2-L4 #include "rt_config.h", "security/sae_cmm.h", "security/ecc.h"
L5-L6 EC_POINT_OP_TIME_RECORD ec_op_ti_rec;   ← 性能统计全局变量
L8-L12 ec_groups[] (EC_GROUP 宏展开，3 组: 19/20/21)
L14-L18 ec_groups_bi[] (EC_GROUP_BI 宏展开)
L1604 #endif /* RT_CFG80211_SUPPORT */
```

**导出的全部函数**：

| 函数 | 行号 | 说明 | 边界层级 |
|------|------|------|---------|
| `get_ecc_group_info` | 23 | 获取 EC 组常量信息 | 开 |
| `get_ecc_group_info_bi` | 35 | 获取 EC 组 BI 实例（含 Montgomery init） | 开 |
| `group_info_bi_deinit` | 142 | 释放 EC 组 BI 实例 | 开 |
| `ecc_point_add_cmm` | 176 | 点加公共辅助 | 开 |
| `ecc_point_init` | 213 | EC 点初始化 | 开 |
| `ecc_point_free` | 232 | EC 点释放 | 开 |
| `ecc_point_copy` | 245 | EC 点拷贝 | 开 |
| `ecc_point_add` | 272 | EC 点加（2D） | 开 |
| `ecc_point_double` | 341 | EC 点倍（2D） | 开 |
| `ecc_point_add_3d` | 390 | EC 点加（3D Jacobian） | 开 |
| `ecc_point_double_3d` | 555 | EC 点倍（3D Jacobian） | 开 |
| `ecc_point_3d_to_2d` | 669 | 3D→2D 坐标转换 | 开 |
| `ecc_point_set_z_to_one` | 730 | 设 Z=1 | 开 |
| `ecc_point_mul_wNAF` | 744 | 点乘（wNAF 法） | 开 |
| `ecc_point_mul_windowed` | 810 | 点乘（Windowed 法） | 开 |
| `ecc_point_inverse` | 877 | 点逆（y→p-y） | 开 |
| `ecc_point_is_on_curve` | 898 | 2D 点在曲线判定 | 开 |
| `ecc_point_is_on_curve_3d` | 943 | 3D 点在曲线判定 | 开 |
| `ecc_point_find_by_x` | 1008 | y²=x³+ax+b 由 x 求 y | 开 |
| `ecc_point_dump_time` | 1047 | 打印性能统计 | 开 |
| `ecc_gen_key` | 1133 | EC 密钥对生成 | 开 |
| `asn1_get_sub_pub_key_info` | 1208 | ASN.1 编码 SubjectPublicKeyInfo | 开 |
| `asn1_get_pub_key_from_sub_pub_key_info` | 1273 | ASN.1 解码公钥 | 开 |
| `asn1_get_ecdsa_sig_value` | 1367 | ASN.1 编码 ECDSA 签名 | 开 |
| `asn1_get_sig_from_ecdsa_sig_value` | 1433 | ASN.1 解码 ECDSA 签名 | 开 |
| `asn1_get_private_key` | 1506 | ASN.1 解码 EC 私钥 | 开 |

**实现要点**：  
- EC 组仅支持 19 (P-256/prime256v1)、20 (P-384/secp384r1)、21 (P-521/secp521r1)  
- 3D Jacobian 投影坐标运算  
- 点乘算法：wNAF + Windowed（根据宏 `ECC_POINT_MUL` 选择，默认 `ecc_point_mul_windowed`）  
- **所有运算均通过 `SAE_BN_*` 宏调用底层大数库**，ecc.c 本身无闭源依赖

---

### 3.3 `crypt_bignum.c` — 645 行（MTK 薄封装层）

**作用**：将 `SAE_BN_*` 宏调用转换为 `bn_lib.c` 的 `BN_*` 函数调用  
**许可证**: 顶部 MTK 版权声明 + OpenSSL 声明（BSD 兼容）  
**所有函数均为对 bn_lib.c 的一对一转发**，如：

```
Bignum_Init        → BN_new()
Bignum_Free        → BN_free()
Bignum_Bin2BI      → BN_bin2bn()
Bignum_Copy        → BN_dup()
Bignum_Mod_Mul     → BN_mod_mul() [内部调用 BN_mul + BN_mod]
Bignum_Mod_Div     → BN_mod_inverse() + Bignum_Mod_Mul()
Bignum_Mod_Sqrt    → BN_mod_sqrt()
Bignum_Montgomery_ExpMod → BN_mod_exp_mont()
```

**有源码分析**：该文件所有函数逻辑均为对 `bn_lib.c` 函数的简单封装，不包含独立的大数算法逻辑。

---

### 3.4 `crypt_biginteger.c` — 3440 行（MTK 专有实现）

> 本项目**未编译此文件**（因 `DOT11_SAE_OPENSSL_BN` 已定义）。

但该文件是**实际的有源码**。特点：
- MTK 专有的 `BIG_INTEGER` 结构体（`UINT32 *pIntegerArray` 数组表示）
- 自行实现全部大数运算：加、减、乘、除、模、Montgomery、平方根
- 许可证：`MediaTek Inc. All rights reserved. Confidential and proprietary`
- **如果 `DOT11_SAE_OPENSSL_BN` 未定义，则该文件成为闭源依赖**

---

## 4. 调用链全景图

### 4.1 上行调用链（caller → callee）

```
cfg80211 (Linux kernel)  /  AP MLME (ap_mlme.c)
    │
    ▼
sae.c  (SAE 协议状态机, 5084 行)
    │  ├── DOT11_SAE_SUPPORT / SUPP_SAE_SUPPORT 守卫
    │  ├── #include "security/ecc.h"
    │  └── SAE_GROUP_OP 虚函数表 (L8-L28):
    │
    ├── sae_group_init_ecc() ─────────┐
    ├── sae_group_deinit_ecc() ───────┤
    ├── sae_cn_confirm_ecc() ─────────┤
    ├── sae_parse_commit_element_ecc()┤
    ├── sae_derive_commit_element_ecc()┤
    ├── sae_derive_pwe_ecc() ─────────┤
    ├── sae_derive_pwe_pt_ecc()───────┤
    ├── sae_derive_k_ecc() ───────────┤
    └── sae_reflection_check_ecc() ───┘
                                       │
                                       ▼
                                  ecc.c  (ECC 点运算)
                                       │
                            ┌──────────┼──────────┐
                            ▼          ▼          ▼
                ecc_point_mul_*()  ecc_point_find_by_x()  ecc_gen_key()
                            │          │
                            ▼          ▼
                    ecc_point_add/double()  (3D/2D)
                            │
                            ▼
                   SAE_BN_* 宏调用层  (sae_cmm.h)
                            │
                    ┌───────┴───────┐
                    ▼               ▼
           [DOT11_SAE_OPENSSL_BN]  [!DOT11_SAE_OPENSSL_BN]
                    │               │
                    ▼               ▼
          crypt_bignum.c     crypt_biginteger.c  ← 有源码
                    │               (MTK 专有)
                    ▼
              bn_lib.c  (OpenSSL BN 移植)
                    │
                    ▼
         openssl_cleanse() → memset()
         os_alloc_mem / os_free_mem
```

### 4.2 下行调用链（bn_lib.c 内部调用关系）

```
BN_mod_exp_mont()
  → BN_mod_exp_mont_consttime()  (常数时间)
     → BN_mod_mul_montgomery()
        → BN_from_montgomery_word()
        → BN_mul() → bn_mul_words() / bn_mul_comba*()
        → bn_sqr() → bn_sqr_words() / bn_sqr_comba*()
  → BN_div()  (当需模约减时)
     → bn_div_words()
     → bn_add_words() / bn_sub_words()

BN_mod_inverse()
  → BN_mod_inverse_no_branch()  (常数时间)
     → BN_div() / BN_add() / BN_sub()
     → bn_cmp_words()

BN_mod_sqrt()  → Tonelli-Shanks 算法
  → BN_mod_exp_mont() / BN_mod_mul()
```

---

## 5. 有源码汇总表

| 边界文件 | 行数 | 许可证 | 在本项目中是否启用 | 说明 |
|---------|------|--------|-------------------|------|
| `bn_lib.c` | 6978 | OpenSSL BSD | **已编译** | 开源 OpenSSL 移植 |
| `crypt_bignum.c` | 645 | MTK (薄封装) | **已编译** | 开源兼容（仅转发调用） |
| `crypt_biginteger.c` | 3440 | MTK 专有保密 | **未编译** | 实际有源码实现，本项目未使用 |
| `crypt_biginteger.h` | 423 | MTK 专有保密 | **未编译** | 闭源头文件，本项目未使用 |
| `ecc.c` | 1604 | OpenSSL (ec 算法衍生) | **已编译** | 开源，仅调用 SAE_BN_* 宏 |
| `sae.c` | 5084 | MTK (SAE 协议) | **已编译** | 含 MTK 协议逻辑，通过 SAE_BN_* 调用底层 |

### 开放 vs 有源码量

| 类别 | 文件 | 代码行（约） |
|------|------|-------------|
| 开源 (OpenSSL BSD) | `bn_lib.c` | 6978 |
| 开源 (OpenBSD/MIT 衍生) | `ecc.c` | 1604 |
| 开源 (薄封装) | `crypt_bignum.c` | 645 |
| 闭源 (本项目不启用) | `crypt_biginteger.c` | 3440 |
| 协议逻辑 (SAE) | `sae.c` | 5084 |

---

## 6. 关键发现

1. **本项目实际使用开源路径**：编译标志 `-DDOT11_SAE_OPENSSL_BN` 确保使用 `bn_lib.c`（OpenSSL 移植）而非 `crypt_biginteger.c`（MTK 专有）。

2. **有源码位于 `crypt_biginteger.c`**：如果切换到非 OpenSSL 路径，则该文件成为闭源依赖。当前配置下该文件**未参与编译**。

3. **ecc.c 自身无闭源依赖**：所有大数运算通过 `SAE_BN_*` 宏抽象，只要底层大数实现是开放的，整个 ECC 栈就是开放的。

4. **bn_lib.c 是完整的 OpenSSL BN 移植**：从 `BN_new/free` 到 `BN_mod_exp_mont_consttime` 共 57 个公开函数，均为 OpenSSL 对应源文件的直译。

5. **`SAE_BN_*` 宏层是关键切换点**：定义于 `sae_cmm.h` L11-L52（OpenSSL 路径）和 L56-L100（BigInteger 路径），将所有大数运算抽象为统一接口。
