# 全链追溯报告：ecc.c (1604行)

> **文件路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/security/wpa3/ecc.c`
> **条件编译守卫**: 整个文件包裹在 `#ifndef RT_CFG80211_SUPPORT` ~ `#endif` 中（末行1604）
> **追溯日期**: 2026-07-11

---

## 一、文件结构总览

```
ecc.c (1604行)
├── 第1-18行     头文件包含 + 全局变量
├── 第8-18行     静态EC_GROUP_INFO / EC_GROUP_INFO_BI 数组
├── 第23-140行   get_ecc_group_info / get_ecc_group_info_bi (Group Info 查询/初始化)
├── 第142-174行  group_info_bi_deinit (Group Info 反初始化)
├── 第176-211行  ecc_point_add_cmm (核心加法模块，接受lambda参数)
├── 第213-229行  ecc_point_init (点初始化)
├── 第232-243行  ecc_point_free (点释放)
├── 第245-268行  ecc_point_copy (点拷贝)
├── 第272-338行  ecc_point_add (点加法——2D坐标主入口)
├── 第341-388行  ecc_point_double (点倍乘——2D坐标主入口)
├── 第390-553行  ecc_point_add_3d (Jacobian投影坐标系加法)
├── 第555-666行  ecc_point_double_3d (Jacobian投影坐标系倍乘)
├── 第669-728行  ecc_point_3d_to_2d (投影→仿射坐标转换)
├── 第730-737行  ecc_point_set_z_to_one (设置Z=1)
├── 第740-806行  ecc_point_mul_wNAF (wNAF标量乘法)
├── 第810-872行  ecc_point_mul_windowed (Windowed标量乘法——默认方法)
├── 第877-895行  ecc_point_inverse (点逆元)
├── 第898-940行  ecc_point_is_on_curve (点在曲线上检查, 2D)
├── 第943-1001行 ecc_point_is_on_curve_3d (点在曲线上检查, 3D)
├── 第1002-1003行 DOT11_SAE_OPENSSL_BN 编译守卫（空块）
├── 第1008-1044行 ecc_point_find_by_x (通过x坐标反求y)
├── 第1047-1131行 ecc_point_dump_time (时间统计打印)
├── 第1133-1183行 ecc_gen_key (ECC密钥生成)
├── 第1185-1504行 ASN.1编码/解码工具集
│   ├── asn1_get_sub_pub_key_info (封装公钥至ASN.1)
│   ├── asn1_get_pub_key_from_sub_pub_key_info (从ASN.1解出公钥)
│   ├── asn1_get_ecdsa_sig_value (封装签名至ASN.1)
│   ├── asn1_get_sig_from_ecdsa_sig_value (从ASN.1解出签名)
│   └── asn1_get_private_key (从ASN.1解出私钥)
└── 第1604行     #endif /* RT_CFG80211_SUPPORT */
```

---

## 二、条件编译分支全展开

| 宏/条件 | 影响区域 | 分支说明 |
|---|---|---|
| `#ifndef RT_CFG80211_SUPPORT` | 全部1604行 | **定义时**: 整个文件为空。**未定义时**: 全部安全/WPA3功能编译 |
| `DOT11_SAE_OPENSSL_BN` | SAE_BN 宏体系 | **定义时**: 所有 SAE_BN_xxx → Bignum_xxx (OpenSSL BIGNUM后端) |
|  |  | **未定义时**: SAE_BN_xxx → BigInteger_xxx (MediaTek自研大数库) |
| `DOT11_SAE_OPENSSL_BN` (第126-136行) | mont结构填充 | **定义时**: 跳过mont的X/R/PInverse填充 |
|  |  | **未定义时**: SAE_BN_BIN2BI加载mont的预计算值 |
| `SAE_ECC_3D` (sae_cmm.h第104行) | 3D→2D与Z=1设置 | **定义时**: `SAE_ECC_3D_to_2D`→`ecc_point_3d_to_2d`, `SAE_ECC_SET_Z_TO_1`→`ecc_point_set_z_to_one` |
|  |  | **未定义时**: 两者均为空操作 |
| `BI_POOL` (crypt_biginteger.h) | 大数对象池 | **定义时**: `GET_BI_INS_FROM_POOL` 从池获取，`SAE_BN_RELEASE_BACK_TO_POOL` 归还池 |
|  |  | **未定义时**: 这些宏为空 |
| `BI_POOL_DBG` (crypt_biginteger.h) | 池调试计数器 | **定义时**: `POOL_COUNTER_CHECK_BEGIN/END` 执行检查 |
|  |  | **未定义时**: 为空操作 |
| `#ifdef DBG_ENHANCE` (debug.h) | MTWF_DBG行为 | **定义时**: 调用mtwf_dbg_prt带函数名行号 |
|  |  | **未定义时**: 简单MTWF_PRINT |
| `#ifdef LINUX` (ecc.c第1057行起) | dump_time报告 | **定义时**: 额外打印jiffies_to_msecs转换的毫秒值 |
|  |  | **未定义时**: 仅打印jiffies值 |

---

## 三、宏定义追溯（最关键条目）

### 3.1 SAE_BN 运算宏展开（选择默认非OpenSSL分支）

```c
// sae_cmm.h D57-100 (非 OpenSSL 分支)
#define SAE_BN                          BIG_INTEGER
#define SAE_BN_INIT(_in)                BigInteger_Init(_in)
#define SAE_BN_FREE(_in)                BigInteger_Free(_in)
#define SAE_BN_COPY(_in, _out)           BigInteger_Copy(_in, _out)
#define SAE_BN_BIN2BI(_ptr, _len, _out)  BigInteger_Bin2BI(_ptr, _len, _out)
#define SAE_BN_BI2BIN_WITH_PAD(...)      BigInteger_BI2Bin_with_pad(...)
#define SAE_BN_GET_LEN(_in)              BigInteger_getlen(_in)
#define SAE_BN_UCMP(_a, _b)              BigInteger_UnsignedCompare(_a, _b)
#define SAE_BN_IS_ZERO(_in)              BigInteger_is_zero(_in)
#define SAE_BN_IS_ONE(_in)               BigInteger_is_one(_in)
#define SAE_BN_IS_ODD(_in)               BigInteger_is_odd(_in)
#define SAE_BN_RSHIFT1(_in, _out)        BigInteger_Shift_Right1(_in, _out)
#define SAE_BN_MOD_LSHIFT1(_in,_p,_out)  BigInteger_Mod_Shift_Left(_in, 1, _p, _out)
#define SAE_BN_MOD_LSHIFT(...)           BigInteger_Mod_Shift_Left(...)
#define SAE_BN_IS_QUADRATIC_RESIDE(...)  BigInteger_is_quadratic_residue(...)
#define SAE_BN_ADD(_a, _b, _r)           BigInteger_Add(_a, _b, _r)
#define SAE_BN_SUB(_a, _b, _r)           BigInteger_Sub(_a, _b, _r)
#define SAE_BN_ADD_DW(_inout, _v)        BigInteger_Add_DW(_inout, _v)
#define SAE_BN_MOD(_a, _p, _r)           BigInteger_Mod(_a, _p, _r)
#define SAE_BN_MOD_ADD(...)              BigInteger_Mod_Add(...)
#define SAE_BN_MOD_ADD_QUICK(...)        BigInteger_Mod_Add_quick(...)
#define SAE_BN_MOD_SUB(...)              BigInteger_Mod_Sub(...)
#define SAE_BN_MOD_SUB_QUICK(...)        BigInteger_Mod_Sub_quick(...)
#define SAE_BN_MOD_MUL(...)              BigInteger_Mod_Mul(...)
#define SAE_BN_MOD_DIV(...)              BigInteger_Mod_Div(...)
#define SAE_BN_MOD_SQR(...)              BigInteger_Mod_Square(...)
#define SAE_BN_MOD_SQRT(...)             BigInteger_Mod_Sqrt(...)
#define SAE_BN_MOD_MUL_INV(...)          BigInteger_Mod_Mul_Inverse(...)
#define SAE_BN_MOD_DW(...)               BigInteger_Mod_DW(...)
#define SAE_BN_MOD_EXP_MONT(...)         BigInteger_Montgomery_ExpMod(...)
#define SAE_GET_RAND_RANGE(_r, _range)   BigInteger_rand_range(_range, _r)
```

### 3.2 时间记录宏

```c
// sae_cmm.h D50-51
#define SAE_LOG_TIME_BEGIN(_timerec)    BigInteger_record_time_begin(_timerec)
#define SAE_LOG_TIME_END(_timerec)      BigInteger_record_time_end(_timerec)
```

### 3.3 ECC算法选择宏

```c
// sae_cmm.h D177
#define ECC_POINT_MUL(_point, _scalar, _ec_group_bi, _ec_point_res) \
    ecc_point_mul_windowed(_point, _scalar, _ec_group_bi, _ec_point_res)
// 默认使用 Windowed 标量乘法，而非 wNAF 方法
```

### 3.4 池操作宏

```c
// crypt_biginteger.h D58-68
// 当 BI_POOL 未定义时:
#define POOL_COUNTER_CHECK_BEGIN(_expect_cnt)  // 空
#define POOL_COUNTER_CHECK_END(_expect_cnt)    // 空
#define GET_BI_INS_FROM_POOL(_ptr)              // 空
// 当 BI_POOL_DBG 未定义时:
#define POOL_COUNTER_CHECK_BEGIN(_expect_cnt)  // 空
#define POOL_COUNTER_CHECK_END(_expect_cnt)    // 空
```

### 3.5 EC_GROUP 数据宏

```c
// sae_cmm.h D874-884
#define EC_GROUP(id, bits) \
    { id, ec_group##id##_prime, sizeof(ec_group##id##_prime), \
      ec_group##id##_order, sizeof(ec_group##id##_order), \
      ec_group##id##_a, sizeof(ec_group##id##_a), \
      ec_group##id##_b, sizeof(ec_group##id##_b), \
      ec_group##id##_z, sizeof(ec_group##id##_z), \
      ec_group##id##_X, sizeof(ec_group##id##_X), \
      ec_group##id##_R, sizeof(ec_group##id##_R), \
      ec_group##id##_PInverse, sizeof(ec_group##id##_PInverse), \
      bits }

// sae_cmm.h D889
#define EC_GROUP_BI(id) {.group_id = id, .is_init = FALSE, .mont = NULL, .is_minus_3 = FALSE}
```

### 3.6 数据常量宏

```c
#define EC_GROUP_NUM (sizeof(ec_groups)/sizeof(EC_GROUP_INFO))   // = 3
#define W_POW          16   // ecc.c D740  wNAF/windowed方法的窗口宽度
#define SAE_MAX_ECC_PRIME_LEN  66   // sae_cmm.h D152
```

---

## 四、完整调用链（从顶层到底层，逐函数追溯）

---

### 调用链 1: `get_ecc_group_info` (第23行)

```
get_ecc_group_info(group)
├── 入口参数: group ── INT32 曲线ID (19/20/21)
├── 局部变量:
│   ├── UINT32 i
│   ├── EC_GROUP_INFO *ec_group = NULL  ← 返回指针
│   └── 遍历 ec_groups[0..EC_GROUP_NUM-1]
├── 调用内部: 无子函数调用，纯数组遍历
├── 返回值: EC_GROUP_INFO* (找到的曲线信息指针 / NULL)
├── 异常路径: 无匹配则返回 NULL
└── 关键变量: ec_groups[] 静态数组（第8-12行）
```

### 调用链 2: `get_ecc_group_info_bi` (第35行)

```
get_ecc_group_info_bi(group)
├── 入口参数: group ── INT32 曲线ID
├── 局部变量:
│   ├── EC_GROUP_INFO_BI *ec_group_bi = NULL  ← 返回指针
│   ├── EC_GROUP_INFO *ec_group = NULL
│   ├── const UCHAR *gx, *gy = NULL
│   └── SAE_BN *tmp = NULL, *pthree = NULL
├── 第一次访问(ec_group_bi->is_init == FALSE)时初始化:
│   ├── SAE_BN_BIN2BI → BigInteger_Bin2BI (第63-77行) 6次调用
│   │   加载 prime, order, a, b, z 到 SAE_BN 类型
│   ├── 分支 group==19/20/21 设gx, gy指针
│   ├── SAE_BN_BIN2BI(gx/gy) (第97-98行)
│   ├── ecc_point_init(&ec_group_bi->generator) (第100行)
│   │   └── 见调用链4
│   ├── SAE_BN_COPY (第101-102行) 2次
│   ├── SAE_ECC_SET_Z_TO_1(generator) (第103行)
│   │   └── → ecc_point_set_z_to_one (第730行)
│   ├── SAE_BN_BIN2BI(three) (第108行)
│   ├── SAE_BN_INIT(&tmp) (第109行) → BigInteger_Init
│   ├── SAE_BN_ADD(a, pthree, &tmp) (第110行) → BigInteger_Add
│   ├── SAE_BN_UCMP(tmp, prime) (第111行) → BigInteger_UnsignedCompare
│   │   判断 a+3 == prime? → ec_group_bi->is_minus_3 = TRUE
│   ├── SAE_BN_FREE(&tmp); SAE_BN_FREE(&pthree) (第114-115行)
│   ├── os_alloc_mem(NULL, &mont, sizeof(MONT_STRUC)) (第118行)
│   │   内存分配，若失败 return NULL
│   └── #ifndef DOT11_SAE_OPENSSL_BN (第126-136行)
│       ├── SAE_BN_BIN2BI(X, X_len, &mont->pBI_X) (第127-129行)
│       ├── SAE_BN_BIN2BI(R, R_len, &mont->pBI_R) (第130-132行)
│       └── SAE_BN_BIN2BI(PInverse, PInverse_len, &mont->pBI_PInverse) (第133-135行)
├── ec_group_bi->is_init = TRUE (第106行)
├── 返回值: EC_GROUP_INFO_BI* (初始化后的曲线信息指针)
├── 异常路径:
│   ├── ec_group==NULL || ec_group_bi==NULL → return NULL (第52-54行)
│   └── os_alloc_mem失败(mont==NULL) → return NULL (第119-120行)
└── 关键变量: ec_group_bi 内的 prime/order/a/b/z/gx/gy 大数结构
```

### 调用链 3: `group_info_bi_deinit` (第142行)

```
group_info_bi_deinit(VOID)
├── 局部变量: UINT32 i; EC_GROUP_INFO_BI *ec_group_bi = NULL
├── 遍历 ec_groups_bi[0..EC_GROUP_NUM-1]
│   └── 若 ec_groups_bi[i].is_init == TRUE (第149行)
│       ├── SAE_BN_FREE(&prime) → BigInteger_Free (第152行)
│       ├── SAE_BN_FREE(&order) → BigInteger_Free (第153行)
│       ├── SAE_BN_FREE(&a) → BigInteger_Free (第154行)
│       ├── SAE_BN_FREE(&b) → BigInteger_Free (第155行)
│       ├── SAE_BN_FREE(&gx) → BigInteger_Free (第156行)
│       ├── SAE_BN_FREE(&gy) → BigInteger_Free (第157行)
│       ├── ecc_point_free(&generator) (第158行)
│       ├── SAE_BN_FREE(&z) → BigInteger_Free (第159行)
│       ├── ec_group_bi->cofactor = NULL (第160行)
│       ├── if (mont != NULL) (第162行):
│       │   ├── #ifndef DOT11_SAE_OPENSSL_BN
│       │   │   ├── SAE_BN_FREE(&mont->pBI_X) (第164行)
│       │   │   ├── SAE_BN_FREE(&mont->pBI_R) (第165行)
│       │   │   └── SAE_BN_FREE(&mont->pBI_PInverse) (第166行)
│       │   └── os_free_mem(mont) → 释放MONT_STRUC (第168行)
│       └── ec_group_bi->is_init = FALSE (第172行)
├── 返回值: VOID
└── 异常路径: 无（所有释放安全）
```

### 调用链 4: `ecc_point_init` (第213行)

```
ecc_point_init(ec_point_res)
├── 入口: BIG_INTEGER_EC_POINT **ec_point_res（二级指针）
├── 判断 if (*ec_point_res == NULL) (第216行)
│   ├── os_alloc_mem(NULL, ec_point_res, sizeof(BIG_INTEGER_EC_POINT)) (第217行)
│   │   分配32字节（3指针 + 1 UCHAR + 对齐）
│   ├── if (*ec_point_res == NULL) → panic("ecc_point_init alloc fail"); return (第219-222行)
│   └── 初始化各字段为 NULL
│       ├── (*ec_point_res)->x = NULL
│       ├── (*ec_point_res)->y = NULL
│       ├── (*ec_point_res)->z = NULL
│       └── (*ec_point_res)->z_is_one = 0
├── 返回值: VOID
└── 异常路径: 内存分配失败 → panic (在非OS环境为空宏)
```

### 调用链 5: `ecc_point_free` (第232行)

```
ecc_point_free(ec_point_res)
├── 入口: BIG_INTEGER_EC_POINT **ec_point_res
├── 判断 if (*ec_point_res == NULL) → return (第235-236行)
├── SAE_BN_FREE(&(*ec_point_res)->x) → BigInteger_Free (第238行)
├── SAE_BN_FREE(&(*ec_point_res)->y) → BigInteger_Free (第239行)
├── SAE_BN_FREE(&(*ec_point_res)->z) → BigInteger_Free (第240行)
├── os_free_mem(*ec_point_res) (第241行)
├── *ec_point_res = NULL (第242行)
└── 返回值: VOID
```

### 调用链 6: `ecc_point_copy` (第245行)

```
ecc_point_copy(point, ec_point_res)
├── 入口: point─源点, ec_point_res─目的点(二级指针)
├── if (point == NULL) → return (第249-250行)
├── if (*ec_point_res == NULL) → ecc_point_init(ec_point_res) (第253行)
│   └── 若失败 → panic; return (第256-258行)
├── if (point->x) → SAE_BN_COPY(point->x, &(*ec_point_res)->x) (第261-262行)
├── if (point->y) → SAE_BN_COPY(point->y, &(*ec_point_res)->y) (第263-264行)
├── if (point->z) → SAE_BN_COPY(point->z, &(*ec_point_res)->z) (第265-266行)
├── (*ec_point_res)->z_is_one = point->z_is_one (第267行)
└── 返回值: VOID
```

### 调用链 7: `ecc_point_add_cmm` (第176行) —— **核心加法模块**

```
ecc_point_add_cmm(point, point2, lamda, ec_group_bi)
├── 入口参数:
│   ├── point, point2 ── 两个ECC仿射坐标点
│   ├── lamda ── 预计算斜率 λ
│   └── ec_group_bi ── 群信息
├── 局部变量: BIG_INTEGER_EC_POINT *res; SAE_BN *tmp, *tmp2
├── 算法: (Weierstrass仿射加法公式)
│   Xr = λ² - Xp - Xq
│   Yr = λ * (Xp - Xr) - Yp
├── ecc_point_init(&res) (第188行)
├── if (res == NULL) → return NULL (第190-191行)
├── POOL_COUNTER_CHECK_BEGIN(sae_expected_cnt[7]) (第193行)
├── GET_BI_INS_FROM_POOL(tmp); GET_BI_INS_FROM_POOL(tmp2) (第194-195行)
├── SAE_BN_MOD_MUL(lamda, lamda, prime, &tmp) → BigInteger_Mod_Mul (第201行)  tmp = λ² mod p
├── SAE_BN_MOD_ADD_QUICK(point->x, point2->x, prime, &tmp2) → (第202行)  tmp2 = Xp+Xq mod p
├── SAE_BN_MOD_SUB(tmp, tmp2, prime, &res->x) → (第203行)  res->x = λ² - Xp - Xq mod p
├── SAE_BN_MOD_SUB_QUICK(point->x, res->x, prime, &tmp) → (第204行)  tmp = Xp - Xr mod p
├── SAE_BN_MOD_MUL(lamda, tmp, prime, &tmp2) → (第205行)  tmp2 = λ * (Xp - Xr) mod p
├── SAE_BN_MOD_SUB(tmp2, point->y, prime, &res->y) → (第206行)  res->y = λ*(Xp-Xr)-Yp mod p
├── SAE_BN_RELEASE_BACK_TO_POOL(&tmp) (第207行)
├── SAE_BN_RELEASE_BACK_TO_POOL(&tmp2) (第208行)
├── POOL_COUNTER_CHECK_END(sae_expected_cnt[7]) (第209行)
├── 返回值: BIG_INTEGER_EC_POINT* (res，完成加法的结果点指针)
├── 异常路径:
│   └── res==NULL → return NULL (第190行)
└── 关键变量: prime = ec_group_bi->prime, tmp, tmp2
```

### 调用链 8: `ecc_point_add` (第272行) —— **2D点加法主入口**

```
ecc_point_add(point, point2, ec_group_bi, ec_point_res)
├── SAE_LOG_TIME_BEGIN(&ec_op_ti_rec.add_op) (第284行)
├── 特殊情况处理:
│   ├── point==NULL && point2!=NULL → ecc_point_copy(point2, ec_point_res); return (第287-289行)
│   ├── point!=NULL && point2==NULL → ecc_point_copy(point, ec_point_res); return (第293-295行)
│   ├── point==NULL && point2==NULL → ecc_point_free(ec_point_res); return (第299-301行)
├── 3D分支:
│   └── if (point->z && point2->z) → ecc_point_add_3d(..., ec_point_res); return (第304-307行) ← 见链9
├── 同X判定:
│   ├── if (SAE_BN_UCMP(point->x, point2->x)==0) (第309行)
│   │   ├── 同Y → ecc_point_double(..., ec_point_res); return (第311行)  ← 见链10
│   │   └── 异Y → ecc_point_free(ec_point_res); return (第314行)  [无穷远点]
├── 正常加法路径 (第318-337行):
│   ├── POOL_COUNTER_CHECK_BEGIN(sae_expected_cnt[8])
│   ├── GET_BI_INS_FROM_POOL(tmp); GET_BI_INS_FROM_POOL(tmp2); GET_BI_INS_FROM_POOL(lamda)
│   ├── SAE_BN_INIT(&tmp); SAE_BN_INIT(&tmp2); SAE_BN_INIT(&lamda) → BigInteger_Init (第322-324行)
│   ├── SAE_BN_MOD_SUB_QUICK(point->x, point2->x, prime, &tmp) (第327行)
│   │                                  tmp = Xp - Xq mod p
│   ├── SAE_BN_MOD_SUB_QUICK(point->y, point2->y, prime, &tmp2) (第328行)
│   │                                  tmp2 = Yp - Yq mod p
│   ├── SAE_BN_MOD_DIV(tmp2, tmp, prime, &lamda) (第329行)
│   │   → BigInteger_Mod_Div  λ = (Yp-Yq)/(Xp-Xq) mod p
│   ├── res = ecc_point_add_cmm(point, point2, lamda, ec_group_bi) (第330行)  ← 见链7
│   ├── ecc_point_copy(res, ec_point_res) (第331行)
│   ├── SAE_BN_RELEASE_BACK_TO_POOL -> BigInteger_Free (第332-334行)
│   ├── ecc_point_free(&res) (第336行)
│   └── SAE_LOG_TIME_END(&ec_op_ti_rec.add_op) (第337行)
├── 返回值: VOID（结果通过 ec_point_res 输出）
└── 异常路径: 无显式异常返回值保护
```

### 调用链 9: `ecc_point_double` (第341行) —— **2D点倍乘主入口**

```
ecc_point_double(point, ec_group_bi, ec_point_res)
├── SAE_LOG_TIME_BEGIN(&ec_op_ti_rec.dbl_op) (第352行)
├── if (point == NULL) → ecc_point_free(ec_point_res); return (第354-358行)
├── 3D分支:
│   └── if (point->z) → ecc_point_double_3d(..., ec_point_res); return (第360-363行)  ← 见链11
├── 正常倍乘路径 (第365-387行):
│   ├── POOL_COUNTER_CHECK_BEGIN(sae_expected_cnt[9])
│   ├── GET_BI_INS_FROM_POOL -> 取3个大数
│   ├── SAE_BN_INIT(&tmp); SAE_BN_INIT(&tmp2); SAE_BN_INIT(&lamda) (第369-371行)
│   ├── 计算 λ = (3*Xp² + a) / (2*Yp) mod p:
│   │   ├── SAE_BN_MOD_SQR(point->x, prime, &tmp) → BigInteger_Mod_Square (第374行)
│   │   ├── SAE_BN_MOD_ADD_QUICK(tmp, tmp, prime, &tmp2) → tmp2 = X²+X² = 2X² (第375行)
│   │   ├── SAE_BN_MOD_ADD_QUICK(tmp, tmp2, prime, &tmp2) → tmp2 = 3X² (第376行)
│   │   ├── SAE_BN_MOD_ADD(tmp2, a, prime, &tmp) → tmp = 3X²+a (第377行)
│   │   ├── SAE_BN_MOD_ADD_QUICK(point->y, point->y, prime, &tmp2) → tmp2 = 2y (第378行)
│   │   └── SAE_BN_MOD_DIV(tmp, tmp2, prime, &lamda) → λ = (3X²+a)/2y (第379行)
│   ├── res = ecc_point_add_cmm(point, point, lamda, ec_group_bi) (第380行)  ← 见链7
│   ├── ecc_point_copy(res, ec_point_res) (第381行)
│   ├── SAE_BN_RELEASE_BACK_TO_POOL ×3 (第382-384行)
│   └── ecc_point_free(&res) (第386行)
├── SAE_LOG_TIME_END(&ec_op_ti_rec.dbl_op) (第387行)
└── 返回值: VOID（结果通过 ec_point_res 输出）
```

### 调用链 10: `ecc_point_add_3d` (第390行) —— **Jacobian投影坐标加法**

```
ecc_point_add_3d(point, point2, ec_group_bi, ec_point_res)
├── 局部变量: n0~n6 (SAE_BN*), res (BIG_INTEGER_EC_POINT*)
├── 特殊处理（同链8第287-302行）:
│   ├── point==NULL && point2!=NULL → ecc_point_copy(point2, ec_point_res); return
│   ├── point!=NULL && point2==NULL → ecc_point_copy(point, ec_point_res); return
│   └── both NULL → ecc_point_free(ec_point_res); return
├── SAE_BN_INIT(&n0) ~ SAE_BN_INIT(&n6) (第423-429行)
├── if (n6 == NULL) → free point; goto freeBN (第431-435行)
├── 坐标转换（第438-465行）:
│   ├── if (point2->z_is_one) → n1=Xa, n2=Ya (第439-440行)
│   │   else → n1 = Xa*Zb², n2 = Ya*Zb³ (第444-448行)
│   ├── if (point->z_is_one) → n3=Xb, n4=Yb (第454-455行)
│   │   else → n3 = Xb*Za², n4 = Yb*Za³ (第459-463行)
├── n5 = n1 - n3, n6 = n2 - n4 (第468-469行)
├── if (n5 == 0) (第473行):
│   ├── n6==0 → ecc_point_double_3d(point, ...) (第476行)
│   │   ← 见链11
│   └── n6!=0 → ecc_point_free(ec_point_res) (第479行)
├── n1 = n1+n3, n2 = n2+n4 (第484-485行) (复用了n1,n2变量)
├── ecc_point_init(&res) (第489行)
├── if (res==NULL) → error msg; goto freeBN (第491-496行)
├── SAE_BN_INIT(&res->x); SAE_BN_INIT(&res->y); SAE_BN_INIT(&res->z) (第498-500行)
├── Z_r 计算 (第503-514行):
│   ├── z_is_one 组合判断
│   └── Z_r = Z_a * Z_b * n5
├── X_r = n6² - n5² * n1 (第518-521行)
├── Y_r = (n6 * n9 - n2 * n5³) / 2 (第530-539行)
│   └── 含奇偶校正 (第534-537行)
├── ecc_point_copy(res, ec_point_res) (第542行)
├── ecc_point_free(&res) (第543行)
├── freeBN: SAE_BN_FREE(&n0~n6) (第546-552行)
└── 返回值: VOID
```

### 调用链 11: `ecc_point_double_3d` (第555行) —— **Jacobian投影坐标倍乘**

```
ecc_point_double_3d(point, ec_group_bi, ec_point_res)
├── 局部变量: n0~n3 (SAE_BN*), res (BIG_INTEGER_EC_POINT*)
├── if (point==NULL) → ecc_point_free(ec_point_res); return (第566-570行)
├── SAE_BN_INIT(&n0~n3) (第572-575行)
├── if (n3==NULL) → goto freeBN (第577-581行)
├── ecc_point_init(&res); if(!res)→return (第583-589行)
├── 3分支计算 n1 (第597-623行):
│   ├── case z_is_one:    n1 = 3*X² + a (第598-602行)
│   ├── case is_minus_3:  n1 = 3*X² - 3*Z⁴ (第603-613行)
│   └── case default:     n1 = 3*X² + a*Z⁴ (第614-623行)
├── Z_r = 2*Ya*Za (第626-632行)
├── n2 = 4*Xa*Ya² (第635-638行)
├── X_r = n1² - 2*n2 (第641-644行)
├── n3 = 8*Ya⁴ (第647-649行)
├── Y_r = n1*(n2-Xr) - n3 (第652-655行)
├── ecc_point_copy(res, ec_point_res) (第657行)
├── ecc_point_free(&res) (第659行)
├── freeBN: SAE_BN_FREE(&n0~n3) (第662-665行)
└── 返回值: VOID
```

### 调用链 12: `ecc_point_3d_to_2d` (第669行)

```
ecc_point_3d_to_2d(ec_group_bi, ec_point_res)
├── 局部变量: Z_1, Z_2, Z_3, Z, res_x, res_y, res_z (SAE_BN*)
├── if (ec_point_res==NULL) → return (第682行)
├── if (ec_point_res->z_is_one) → return (第684-685行)  [已是2D，跳过]
├── if (ec_point_res->z==NULL) → log; return (第687-690行)
├── Z = ec_point_res->z (第691行)
├── SAE_BN_INIT → 6个初始化为NULL (第693-698行)
├── SAE_BN_MOD_MUL_INV(Z, prime, &Z_1) → BigInteger_Mod_Mul_Inverse (第709行)
│                                    Z_1 = Z⁻¹ mod p (模逆)
├── SAE_BN_MOD_SQR(Z_1, prime, &Z_2) → BigInteger_Mod_Square (第710行)
│                                    Z_2 = Z⁻² mod p
├── SAE_BN_MOD_MUL(x, Z_2, prime, &res_x) → (第711行)
│                                    x' = X * Z⁻² mod p  (仿射x)
├── SAE_BN_MOD_MUL(Z_2, Z_1, prime, &Z_3) → (第712行)
│                                    Z_3 = Z⁻³ mod p
├── SAE_BN_MOD_MUL(y, Z_3, prime, &res_y) → (第713行)
│                                    y' = Y * Z⁻³ mod p  (仿射y)
├── SAE_BN_BIN2BI(one, &res_z) → (第715行)  z = 1
├── SAE_BN_COPY(res_x, &x); SAE_BN_COPY(res_y, &y); SAE_BN_COPY(res_z, &z) (第717-719行)
├── ec_point_res->z_is_one = 1 (第720行)
├── SAE_BN_FREE ×7 (第722-728行)
└── 返回值: VOID
```

### 调用链 13: `ecc_point_set_z_to_one` (第730行)

```
ecc_point_set_z_to_one(ec_point_res)
├── SAE_BN_BIN2BI(one, 1, &ec_point_res->z) → BigInteger_Bin2BI (第735行)
│   将z设置为大数1
├── ec_point_res->z_is_one = 1 (第736行)
└── 返回值: VOID
```

### 调用链 14: `ecc_point_mul_wNAF` (第744行) —— **wNAF标量乘法**

```
ecc_point_mul_wNAF(point, scalar, ec_group_bi, ec_point_res)
├── 常量: W_POW = 16
├── SAE_LOG_TIME_BEGIN(&ec_op_ti_rec.mul_op) (第757行)
├── 预计算表 p[0..7] (第760-767行):
│   ├── p[0] = point (第760行)
│   ├── p[7] = 2*point (倍乘) (第761行)
│   ├── for i in 0..2: p[i+1] = p[i] + p[7] → {3P, 5P, 7P} (第762-763行)
│   └── for i in 0..3: p[7-i] = inverse(p[i]) → {-P, -3P, -5P, -7P} (第764-767行)
├── os_alloc_mem(&d, len) (第768行)
│   └── if fail → return (第769-770行)
├── NdisZeroMemory(d) → memset (第771行)
├── SAE_BN_COPY(scalar, &scalar_copy) (第772行)
├── 编码为 wNAF 形式(第775-784行):
│   ├── while(!is_zero(scalar_copy)):
│   │   ├── if (is_odd): d[i] = scalar mod 16, if d[i]>=8 then scalar+=16 (第777-779行)
│   │   └── else: d[i] = 0 (第781行)
│   │   └── scalar >>= 1 (第782行)
├── res = point (第786行)
├── do-while (i从高位到0): (第787-795行)
│   ├── ecc_point_double(res, ...) → 每步double (第789行)
│   └── if (d[i]): ecc_point_add(res, p[d[i]], ...) → 加预计算值 (第791行)
├── ecc_point_copy(res, ec_point_res) (第797行)
├── os_free_mem(d) (第799行)
├── for(i=0;i<8;i++) ecc_point_free(&p[i]) (第801-802行)
├── ecc_point_free(&res) (第803行)
├── SAE_LOG_TIME_END(&ec_op_ti_rec.mul_op) (第804行)
└── 返回值: VOID
```

### 调用链 15: `ecc_point_mul_windowed` (第810行) —— **默认标量乘法**

```
ecc_point_mul_windowed(point, scalar, ec_group_bi, ec_point_res)
├── 被宏 ECC_POINT_MUL 默认选中（sae_cmm.h D177）
├── SAE_LOG_TIME_BEGIN(&ec_op_ti_rec.mul_op) (第822行)
├── POOL_COUNTER_CHECK_BEGIN(sae_expected_cnt[11]) (第826行)
├── GET_BI_INS_FROM_POOL(scalar_copy) (第827行)
├── 预计算表 p[0..7] (第830-834行):
│   ├── p[0] = point (第830行)
│   ├── p[7] = 2*point (第831行)
│   └── for i in 0..6: p[i+1] = p[i] + p[7] → {3P,5P,7P,9P,11P,13P,15P} (第833-834行)
├── os_alloc_mem(&d, len); if fail → return (第836-838行)
├── NdisZeroMemory(d) (第839行)
├── SAE_BN_COPY(scalar, &scalar_copy) (第840行)
├── 编码为 windowed 形式 (第842-850行):
│   ├── while(!is_zero(scalar_copy)):
│   │   ├── if (is_odd): d[i] = scalar mod 16 (第844-845行)
│   │   └── else: d[i] = 0 (第847行)
│   │   └── scalar >>= 1 (第848行)
├── do-while (i从高位到0): (第854-860行)
│   ├── ecc_point_double(res, ...) → double (第856行)
│   └── if (d[i]): ecc_point_add(res, p[(d[i]-1)/2], ...) → 加表项 (第858行)
├── ecc_point_copy(res, ec_point_res) (第862行)
├── os_free_mem(d) (第864行)
├── for(i=0;i<8;i++) ecc_point_free(&p[i]) (第866-867行)
├── ecc_point_free(&res) (第868行)
├── SAE_BN_RELEASE_BACK_TO_POOL(&scalar_copy) (第869行)
├── POOL_COUNTER_CHECK_END(sae_expected_cnt[11]) (第870行)
├── SAE_LOG_TIME_END(&ec_op_ti_rec.mul_op) (第871行)
└── 返回值: VOID
```

### 调用链 16: `ecc_point_inverse` (第877行)

```
ecc_point_inverse(point, prime, point_res)
├── if (point==NULL) → ecc_point_free(point_res); return (第886-889行)
├── ecc_point_copy(point, &res) (第891行)
├── SAE_BN_SUB(prime, point->y, &res->y) → BigInteger_Sub (第892行)
│   y' = p - y  (即取 y 的模负)
├── ecc_point_copy(res, point_res) (第893行)
├── ecc_point_free(&res) (第894行)
└── 返回值: VOID
```

### 调用链 17: `ecc_point_is_on_curve` (第898行)

```
ecc_point_is_on_curve(ec_group_bi, point)
├── y² = x³ + ax + b  验证
├── POOL_COUNTER_CHECK_BEGIN(sae_expected_cnt[12])
├── GET_BI_INS_FROM_POOL(right); GET_BI_INS_FROM_POOL(left); GET_BI_INS_FROM_POOL(left2)
├── SAE_BN_INIT(&right); SAE_BN_INIT(&left); SAE_BN_INIT(&left2)
├── SAE_LOG_TIME_BEGIN(&ec_op_ti_rec.on_curve_check_op)
├── right = x² → x²+a → x*(x²+a) → x³+ax+b (第918-921行):
│   ├── SAE_BN_MOD_SQR(point->x, prime, &right) → x² (第918行)
│   ├── SAE_BN_MOD_ADD(right, a, prime, &right) → x²+a (第919行)
│   ├── SAE_BN_MOD_MUL(point->x, right, prime, &right) → x³+ax (第920行)
│   └── SAE_BN_MOD_ADD(right, b, prime, &right) → x³+ax+b (第921行)
├── left = y² (第922行)
│   └── SAE_BN_MOD_SQR(point->y, prime, &left) → y² (第922行)
├── left2 = (p-y)² (第923-924行):
│   ├── SAE_BN_SUB(prime, point->y, &left2) → p-y (第923行)
│   └── SAE_BN_MOD_SQR(left2, prime, &left2) → (p-y)² (第924行)
├── 比较: left==right || left2==right → TRUE; else FALSE (第926-930行)
├── SAE_BN_RELEASE_BACK_TO_POOL ×3 (第932-934行)
├── SAE_LOG_TIME_END(&ec_op_ti_rec.on_curve_check_op) (第936行)
├── 返回值: UCHAR (TRUE/FALSE)
└── 关键变量: right=x³+ax+b, left=y², left2=(p-y)²
```

### 调用链 18: `ecc_point_is_on_curve_3d` (第943行)

```
ecc_point_is_on_curve_3d(ec_group_bi, point)
├── Y² = X³ + a*X*Z⁴ + b*Z⁶  验证（Jacobian投影）
├── if (point->z==NULL) → return FALSE (第956-960行)
├── GET_BI_INS_FROM_POOL → 5个大数 (第962-966行)
├── SAE_BN_INIT → right, left, left2, tmp, Z4 (第967-971行)
├── right = X² → X²+aZ⁴ → X*(X²+aZ⁴) → X³+aXZ⁴ → X³+aXZ⁴+bZ⁶ (第973-981行):
│   ├── SAE_BN_MOD_SQR(point->x, prime, &right) (第973行)
│   ├── SAE_BN_MOD_SQR(point->z, prime, &tmp); → z² (第974行)
│   ├── SAE_BN_MOD_SQR(tmp, prime, &Z4); → z⁴ (第975行)
│   ├── SAE_BN_MOD_MUL(Z4, tmp, prime, &tmp); → z⁶ (第976行)
│   ├── SAE_BN_MOD_MUL(a, Z4, prime, &Z4); → a*z⁴ (第977行)
│   ├── SAE_BN_MOD_ADD(right, Z4, prime, &right) (第978行)
│   ├── SAE_BN_MOD_MUL(point->x, right, prime, &right) (第979行)
│   ├── SAE_BN_MOD_MUL(b, tmp, prime, &tmp) → bz⁶ (第980行)
│   └── SAE_BN_MOD_ADD(right, tmp, prime, &right) (第981行)
├── left = y²; left2 = (p-y)² (第983-985行)
├── 比较: left==right || left2==right (第988-992行)
├── SAE_BN_RELEASE_BACK_TO_POOL ×5 (第994-998行)
├── 返回值: UCHAR (TRUE/FALSE)
└── 异常路径: z==NULL → 提前return FALSE
```

### 调用链 19: `ecc_point_find_by_x` (第1008行)

```
ecc_point_find_by_x(ec_group_bi, x, res_y, need_res_y)
├── y² = x³ + ax + b  → 先求值，再判二次剩余，再开方
├── SAE_LOG_TIME_BEGIN(&ec_op_ti_rec.find_y_op) (第1019行)
├── SAE_BN_MOD_SQR(x, prime, &res) → x² (第1020行)
├── SAE_BN_MOD_ADD(res, a, prime, &res) → x²+a (第1021行)
├── SAE_BN_MOD_MUL(x, res, prime, &res) → x³+ax (第1022行)
├── SAE_BN_MOD_ADD(res, b, prime, &res) → x³+ax+b = rhs (第1023行)
├── if (SAE_BN_IS_QUADRATIC_RESIDE(res, prime, mont)) (第1025行)
│                    → BigInteger_is_quadratic_residue(res, prime, mont)
│   └── has_y = TRUE  (rhs是二次剩余,即存在y)
├── else has_y = FALSE (第1027-1028行)
├── if (need_res_y && has_y) (第1030行):
│   └── SAE_BN_MOD_SQRT(res, prime, mont, &res) → BigInteger_Mod_Sqrt (第1031行)
│       ├── 成功: SAE_BN_COPY(res, res_y) (第1033行)
│       └── 失败: SAE_BN_FREE(res_y); has_y=FALSE (第1036-1037行)
├── SAE_BN_FREE(&res) (第1041行)
├── SAE_LOG_TIME_END(&ec_op_ti_rec.find_y_op) (第1042行)
├── 返回值: UCHAR (has_y, 是否存在对应y)
└── 关键变量: res = x³+ax+b (右手边值)
```

### 调用链 20: `ecc_point_dump_time` (第1047行)

```
ecc_point_dump_time(VOID)
├── 分别检查 add_op/dbl_op/mul_op/find_y_op/on_curve_check_op
├── 每个操作:
│   ├── if (exe_times != 0):
│   │   ├── MTWF_DBG → 打印平均时间jiffies
│   │   ├── #ifdef LINUX → jiffies_to_msecs() 打印毫秒
│   │   └── 清零 avg_time_interval, time_interval, exe_times
└── 返回值: VOID
```

### 调用链 21: `ecc_gen_key` (第1133行)

```
ecc_gen_key(ec_group_bi, priv_key, pub_key)
├── 入口参数:
│   ├── ec_group_bi ── ECC群信息
│   ├── priv_key ── SAE_BN** 私钥（可为NULL自动分配）
│   └── pub_key ── VOID** 公钥（可为NULL自动分配）
├── 局部变量: SAE_BN *priv; BIG_INTEGER_EC_POINT *pub
├── 私钥处理 (第1141-1158行):
│   ├── if (*priv_key==NULL): SAE_BN_INIT(&priv); if fail → return 0 (第1141-1147行)
│   │   *priv_key = priv (第1148行)
│   └── else: priv = *priv_key (第1150行)
├── do-while 生成有效私钥 (第1152-1158行):
│   ├── SAE_GET_RAND_RANGE(priv, order) → BigInteger_rand_range (第1153行)
│   │   生成 [0, order-1] 随机数
│   │   若失败 → return 0 (第1154-1157行)
│   └── while (SAE_BN_IS_ZERO(priv)) → 重生成 (第1158行)
├── 公钥处理 (第1160-1169行):
│   ├── if (*pub_key==NULL): ecc_point_init(&pub); if fail → return 0 (第1161-1165行)
│   │   *pub_key = pub (第1167行)
│   └── else: pub = *pub_key (第1169行)
├── ECC_POINT_MUL(generator, priv, ec_group_bi, &pub) (第1171行)
│   └── → ecc_point_mul_windowed(generator, priv, ..., &pub) (见链15)
├── SAE_ECC_3D_to_2D(ec_group_bi, pub) (第1172行)
│   └── → ecc_point_3d_to_2d(ec_group_bi, pub) (见链12)
├── MTWF_DBG + SAE_BN_PRINT 调试打印 (第1175-1180行)
├── 返回值: 1 (成功); 0 (失败)
├── 异常路径:
│   ├── priv分配失败 → return 0 (第1143-1146行)
│   ├── 随机数生成失败 → return 0 (第1153-1156行)
│   └── pub分配失败 → return 0 (第1162-1165行)
└── 关键变量: priv (私钥大数), pub (公钥ECC点)
```

### 调用链 22: `asn1_get_sub_pub_key_info` (第1208行)

```
asn1_get_sub_pub_key_info(ec_group_bi, pub_key, is_compressed, asn1_out, asn1_len)
├── 局部变量: len=4, asn1_secp_oid, x[SAE_MAX_ECC_PRIME_LEN], y[...]
├── if (asn1_out==NULL) → return FALSE (第1223行)
├── OID选择分支 (第1226-1236行):
│   ├── group_id==19 → asn1_secp256r1_oid (10字节)
│   ├── group_id==20 → asn1_secp384r1_oid (7字节)
│   ├── group_id==21 → asn1_secp521r1_oid (7字节)
│   └── else → return FALSE
├── ASN.1编码组装:
│   ├── asn1_out[0] = 0x30 (SEQUENCE)
│   ├── asn1_out[2] = 0x30 (内嵌SEQUENCE)
│   ├── os_move_mem() → memcpy ecPublicKey OID (第1241行)
│   ├── os_move_mem() → memcpy secp OID (第1243行)
│   ├── SAE_BN_BI2BIN_WITH_PAD(x) → 大数转二进制(补零) (第1246行)
│   ├── SAE_BN_BI2BIN_WITH_PAD(y) → 大数转二进制(补零) (第1247行)
│   ├── asn1_out[...] = 0x03 (BIT STRING) (第1248行)
│   ├── is_compressed 逻辑:
│   │   ├── 压缩+odd y → 0x03 (第1252行)
│   │   ├── 压缩+even y → 0x02 (第1254行)
│   │   └── 非压缩 → 0x04 (第1256行)
│   ├── os_move_mem(x) (第1257行)
│   └── if (!is_compressed): os_move_mem(y) (第1259-1262行)
├── asn1_out[1] = len - 2 (第1263行)
├── *asn1_len = len (第1264行)
├── hex_dump_with_cat_and_lvl() (第1267-1268行)
├── 返回值: TRUE (成功); FALSE (失败)
└── 异常路径: asn1_out==NULL 或 group_id 不在19/20/21
```

### 调用链 23: `asn1_get_pub_key_from_sub_pub_key_info` (第1273行)

```
asn1_get_pub_key_from_sub_pub_key_info(asn1, asn1_len, group_id, group_bi, pub_key)
├── 局部变量: c_idx, fail_reason, len, ec_group_bi
├── ASN.1校验序列 (第1285-1298行):
│   ├── if (asn1[0] != 0x30) → fail_reason=1; goto Fail
│   ├── if (asn1_len != asn1[1]+2) → fail_reason=2; goto Fail
│   └── if (asn1[2] != 0x30) → fail_reason=3; goto Fail
├── OID匹配 (第1300-1319行):
│   ├── RTMPEqualMemory → memcmp 匹配 ecPublicKey OID (第1300行)
│   │   不匹配 → fail_reason=4; goto Fail
│   ├── 匹配 secp256r1_oid → group_id=19 (第1307-1309行)
│   ├── 匹配 secp384r1_oid → group_id=20 (第1310-1312行)
│   ├── 匹配 secp521r1_oid → group_id=21 (第1313-1315行)
│   └── 无匹配 → fail_reason=5; goto Fail
├── ec_group_bi = get_ecc_group_info_bi(group_id) (第1324行) ← 见链2
├── *group_bi = ec_group_bi (第1325行)
├── BIT STRING 解析 (第1329-1347行):
│   ├── asn1[c_idx++] != 0x03 → fail_reason=6; goto Fail
│   ├── len = asn1[c_idx++] - 2
│   ├── asn1[c_idx] != 0x0 || asn1[c_idx+1] != 0x2/0x3 → fail_reason=7; goto Fail
│   └── if (prime_len != len) → fail_reason=8; goto Fail
├── ecc_point_init(pub_key) (第1349行) ← 见链4
├── SAE_BN_BIN2BI(x) (第1350行)
├── ecc_point_find_by_x(...) (第1352行) ← 见链19
├── 符号校正 (第1353-1355行):
│   └── 利用/02/03标记判断是否取补 y' = p - y
├── SAE_ECC_SET_Z_TO_1(*pub_key) → ecc_point_set_z_to_one (第1357行)
├── 返回值: TRUE
├── Fail标签 (第1359-1364行):
│   ├── hex_dump_with_cat_and_lvl(...)
│   ├── MTWF_DBG(..., fail_reason)
│   └── return FALSE
└── 异常路径: 8种fail_reason涵盖各层ASN.1校验失败
```

### 调用链 24: `asn1_get_ecdsa_sig_value` (第1367行)

```
asn1_get_ecdsa_sig_value(ec_group_bi, sig_r, sig_s, asn1_out, asn1_len)
├── if (asn1_out==NULL) → return FALSE (第1381-1382行)
├── asn1_out[0] = 0x30 (SEQUENCE) (第1384行)
├── SAE_BN_BI2BIN_WITH_PAD(sig_r, r, &r_len, prime_len) (第1386行)
├── SAE_BN_BI2BIN_WITH_PAD(sig_s, s, &s_len, prime_len) (第1387行)
├── sig_len = r_len + s_len (第1389行)
├── 零填充逻辑:
│   ├── if (r[0] & 0x80) → sig_len++; (高位为1时补0x00) (第1390-1391行)
│   └── if (s[0] & 0x80) → sig_len++; (第1392-1393行)
├── if (sig_len >= 0x80) → len++ (第1394-1395行)  多字节长度
├── 组装INTEGER r / INTEGER s (第1397-1414行)
├── 长度编码 (第1418-1422行):
│   ├── sig_len >= 0x80 → 0x81格式
│   └── else → 单字节长度
├── *asn1_len = len (第1424行)
├── hex_dump_with_cat_and_lvl() (第1426-1427行)
├── 返回值: TRUE
└── 异常路径: asn1_out==NULL → return FALSE
```

### 调用链 25: `asn1_get_sig_from_ecdsa_sig_value` (第1433行)

```
asn1_get_sig_from_ecdsa_sig_value(ec_group_bi, asn1, asn1_len, sig_r, sig_s)
├── 局部变量: c_idx, fail_reason, len, length_bytes, sig_len
├── ASN.1头部校验:
│   ├── asn1[0] != 0x30 → fail_reason=1; goto Fail (第1447-1450行)
│   ├── asn1[1] & 0x80: 多字节长度解析 (第1452-1467行)
│   │   ├── length_bytes = asn1[1] & 0x7f
│   │   ├── for 循环累加 sig_len
│   │   └── asn1_len != sig_len+length_bytes+2 → fail_reason=2
│   └── else: asn1_len != asn1[1]+2 → fail_reason=3
├── INTEGER r 解析 (第1469-1481行):
│   ├── asn1[2+length_bytes] != 0x02 → fail_reason=4; goto Fail
│   ├── len = asn1[3+length_bytes]
│   ├── 跳过零填充: if (asn1[c_idx]==0 && asn1[c_idx+1]&0x80)
│   └── SAE_BN_BIN2BI(asn1+c_idx, len, sig_r) (第1481行)
├── INTEGER s 解析 (第1484-1495行):
│   ├── asn1[c_idx++] != 0x02 → fail_reason=5; goto Fail
│   ├── len = asn1[c_idx++]
│   ├── 跳过零填充
│   └── SAE_BN_BIN2BI(asn1+c_idx, len, sig_s) (第1495行)
├── 返回值: TRUE
├── Fail标签: hex_dump + MTWF_DBG(fail_reason) + return FALSE
└── 异常路径: 5种fail_reason
```

### 调用链 26: `asn1_get_private_key` (第1506行)

```
asn1_get_private_key(asn1, asn1_len, private_key, group_id)
├── 局部变量: c_idx, fail_reason, len, len2, length_bytes, sig_len
├── ASN.1头部校验 (第1520-1540行):
│   ├── asn1[0] != 0x30 → fail_reason=1; goto Fail
│   ├── 多字节/单字节长度校验 → fail_reason=2/3
│   └── asn1[2+length_bytes] != 0x02 → fail_reason=4; goto Fail
├── len = asn1[3+length_bytes]; c_idx移动到OCTET STRING (第1547-1548行)
├── OCTET STRING解析 (第1550-1558行):
│   ├── asn1[c_idx] != 0x04 → fail_reason=5; goto Fail
│   ├── len = asn1[c_idx+1]; c_idx+=2
│   └── SAE_BN_BIN2BI(asn1+c_idx, len, private_key) (第1558行)
├── OID匹配确定group_id (第1565-1589行):
│   ├── NdisEqualMemory → memcmp
│   ├── secp256r1: 校验len==32, group_id=19 (第1566-1571行)
│   ├── secp384r1: 校验len==48, group_id=20 (第1572-1578行)
│   ├── secp521r1: 校验len==64, group_id=21 (第1579-1585行)
│   └── 无匹配 → fail_reason=8; goto Fail
├── 私钥长度校验: len不符 → fail_reason=7; goto Fail
├── SAE_BN_PRINT(private_key) (第1594行)
├── 返回值: TRUE
├── Fail标签: MTWF_DBG fail_reason + SAE_BN_FREE(private_key) + return FALSE
└── 异常路径: 8种fail_reason
```

---

## 五、函数间递归调用关系图

```
ecc_gen_key                              (1133)  ← 顶层
├── SAE_GET_RAND_RANGE → BigInteger_rand_range
├── ECC_POINT_MUL → ecc_point_mul_windowed  (810)  ← 宏展开
│   ├── ecc_point_copy                    (245)
│   ├── ecc_point_double                  (341)
│   │   ├── ecc_point_double_3d           (555)
│   │   │   ├── ecc_point_init            (213)
│   │   │   ├── ecc_point_copy            (245)
│   │   │   └── SAE_BN_xxx 运算组
│   │   ├── ecc_point_add_cmm             (176)
│   │   └── ecc_point_free               (232)
│   ├── ecc_point_add                     (272)
│   │   ├── ecc_point_add_3d              (390)
│   │   ├── ecc_point_double              (341) ← 递归
│   │   ├── ecc_point_add_cmm             (176)
│   │   └── ecc_point_copy               (245)
│   ├── ecc_point_inverse                (877)
│   └── ecc_point_free                   (232)
├── SAE_ECC_3D_to_2D → ecc_point_3d_to_2d (669)  ← 宏展开
│   └── SAE_BN_MOD_MUL_INV → BigInteger_Mod_Mul_Inverse
├── SAE_BN_PRINT → BigInteger_Print
└── MTWF_DBG 调试日志

get_ecc_group_info_bi                     (35)   ← 群初始化
├── SAE_BN_BIN2BI ×9  → BigInteger_Bin2BI
├── ecc_point_init                        (213)
├── SAE_ECC_SET_Z_TO_1 → ecc_point_set_z_to_one (730)
├── os_alloc_mem → kmalloc 或同类
└── SAE_BN_ADD / SAE_BN_UCMP

ecc_point_find_by_x                      (1008)
├── SAE_BN_IS_QUADRATIC_RESIDE → BigInteger_is_quadratic_residue
└── SAE_BN_MOD_SQRT → BigInteger_Mod_Sqrt

ecc_point_is_on_curve                    (898)
└── SAE_BN_MOD_SQR/MUL/ADD/SUB 运算组

ASN.1函数族:
asn1_get_sub_pub_key_info               (1208)
├── SAE_BN_BI2BIN_WITH_PAD ×2 → BigInteger_BI2Bin_with_pad
├── os_move_mem → memcpy
└── hex_dump_with_cat_and_lvl

asn1_get_pub_key_from_sub_pub_key_info  (1273)
├── get_ecc_group_info_bi                (35)
├── ecc_point_init                       (213)
├── SAE_BN_BIN2BI → BigInteger_Bin2BI
├── ecc_point_find_by_x                 (1008)
└── SAE_ECC_SET_Z_TO_1 → ecc_point_set_z_to_one (730)
```

---

## 六、锁（Spinlock）行号记录

本文件 `ecc.c` 中 **无直接加锁/解锁操作**。所有大数运算（BigInteger_xxx）内部如有锁，定义在 `crypt_biginteger.c` 中，不在本文件范围内。

| 位置 | 锁相关 | 说明 |
|---|---|---|
| `ecc.c` 全局 | 无锁 | 纯计算，无并发保护逻辑 |
| `crypt_biginteger.h:121-122` | `big_integer_lock_init/deinit` 声明 | 锁在大数库内部 |
| `sae_cmm.h D426` | `NDIS_SPIN_LOCK sae_cfg_lock` | SAE配置锁，在sae_cmm.h中定义，不在本文件使用 |

---

## 七、关键变量追踪

| 变量名 | 类型 | 定义位置 | 作用域 | 说明 |
|---|---|---|---|---|
| `ec_op_ti_rec` | `EC_POINT_OP_TIME_RECORD` | 全局(6行) | 文件级 | ECC操作时间统计 |
| `ec_groups[]` | `EC_GROUP_INFO[3]` | 静态(8行) | 文件级 | ECC群常量表(19/20/21) |
| `ec_groups_bi[]` | `EC_GROUP_INFO_BI[3]` | 静态(14行) | 文件级 | ECC群大数表(延时初始化) |
| `ECC_COST_TIME_DBG_LVL` | `UINT8` | 全局(20行) | 文件级 | 时间调试日志级别 |
| `asn1_ecpublickey_oid` | `UCHAR[]` | 全局(1190行) | 文件级 | EC公钥OID: 1.2.840.10045.2.1 |
| `asn1_secp256r1_oid` | `UCHAR[]` | 全局(1194行) | 文件级 | secp256r1曲线OID |
| `asn1_secp384r1_oid` | `UCHAR[]` | 全局(1196行) | 文件级 | secp384r1曲线OID |
| `asn1_secp521r1_oid` | `UCHAR[]` | 全局(1197行) | 文件级 | secp521r1曲线OID |
| `W_POW` | 宏常量16 | (740行) | 局部 | wNAF/windowed窗口宽度 |
| `SAE_MAX_ECC_PRIME_LEN` | 宏常量66 | sae_cmm.h | 全局 | 最大素数字节数 |

---

## 八、返回值边界与异常路径汇总

### 8.1 返回指针型

| 函数 | 正常返回 | 异常返回 | 异常条件 |
|---|---|---|---|
| `get_ecc_group_info` | `EC_GROUP_INFO*` | `NULL` | 群ID不匹配 |
| `get_ecc_group_info_bi` | `EC_GROUP_INFO_BI*` | `NULL` | 群未找到/mont分配失败 |
| `ecc_point_add_cmm` | `BIG_INTEGER_EC_POINT*` | `NULL` | res分配失败 |

### 8.2 返回UCHAR布尔型

| 函数 | 正常返回 | 异常返回 | 异常条件 |
|---|---|---|---|
| `ecc_point_is_on_curve` | `TRUE(1)`/`FALSE(0)` | - | 无异常路径 |
| `ecc_point_is_on_curve_3d` | `TRUE`/`FALSE` | `FALSE` | z==NULL |
| `ecc_point_find_by_x` | `TRUE`/`FALSE` | - | 二次剩余判定失败 |
| `asn1_get_sub_pub_key_info` | `TRUE` | `FALSE` | asn1_out==NULL或群ID错误 |
| `asn1_get_pub_key_from_...` | `TRUE` | `FALSE` | 8种fail_reason |
| `asn1_get_ecdsa_sig_value` | `TRUE` | `FALSE` | asn1_out==NULL |
| `asn1_get_sig_from_ecdsa_...` | `TRUE` | `FALSE` | 5种fail_reason |
| `asn1_get_private_key` | `TRUE` | `FALSE` | 8种fail_reason |

### 8.3 返回INT (int) 型

| 函数 | 正常返回 | 异常返回 | 异常条件 |
|---|---|---|---|
| `ecc_gen_key` | `1` | `0` | priv/pub分配失败或随机数生成失败 |

### 8.4 返回VOID型（无返回值，通过输出参数传递）

| 函数 | 输出参数 | 异常时行为 |
|---|---|---|
| `ecc_point_init` | `ec_point_res` | alloc fail→panic |
| `ecc_point_free` | `ec_point_res`置NULL | 入参NULL→直接return |
| `ecc_point_copy` | `ec_point_res` | point==NULL→return |
| `ecc_point_add` | `ec_point_res` | NULL参数→返回另一参数/无穷远 |
| `ecc_point_double` | `ec_point_res` | point==NULL→置无穷远 |
| `ecc_point_add_3d` | `ec_point_res` | 3种NULL组合→拷贝/置空; 分配失败→goto free |
| `ecc_point_double_3d` | `ec_point_res` | point==NULL→置空; n3==NULL→goto free |
| `ecc_point_3d_to_2d` | `ec_point_res`(原地修改) | NULL/z==NULL→return |
| `ecc_point_set_z_to_one` | `ec_point_res`(原地修改) | 无 |
| `ecc_point_mul_wNAF` | `ec_point_res` | d分配失败→直接return |
| `ecc_point_mul_windowed` | `ec_point_res` | d分配失败→直接return |
| `ecc_point_inverse` | `point_res` | point==NULL→释放point_res |
| `ecc_point_dump_time` | (无输出) | 无条件编译 |
| `group_info_bi_deinit` | (无输出) | 无 |

---

## 九、汇总表（8项核心指标）

| # | 条目 | 概要 |
|---|---|---|
| 1 | **文件总函数数** | 22个（含1个静态`ecc_point_add_cmm` + 5个ASN.1函数） |
| 2 | **条件编译分支数** | 6个主要宏分支: `RT_CFG80211_SUPPORT`, `DOT11_SAE_OPENSSL_BN`, `SAE_ECC_3D`, `BI_POOL`, `BI_POOL_DBG`, `LINUX` |
| 3 | **宏/函数指针展开数** | 42个SAE_BN_xxx + 4个SAE_xxx + 5个POOL/GET_xxx + 2个ECC_POINT_MUL/SAE_ECC_xxx |
| 4 | **最深层调用栈** | `ecc_gen_key` → `ecc_point_mul_windowed` → `ecc_point_add` / `ecc_point_double` → `ecc_point_add_cmm` / `ecc_point_add_3d` / `ecc_point_double_3d` → BigInteger_xxx (6层) |
| 5 | **异常路径数** | 24+ 个goto Fail / return early / NULL检查场景 |
| 6 | **锁行号** | 无（本文件无锁；外部`crypt_biginteger.c`内部和`sae_cfg_lock`在`sae_cmm.h D426`） |
| 7 | **条件编译空分支** | 第1002-1003行 `#ifdef DOT11_SAE_OPENSSL_BN #endif` 为空块 |
| 8 | **对外部BigInteger库调用总数** | 约70+次（通过SAE_BN_xxx宏间接调用） |
