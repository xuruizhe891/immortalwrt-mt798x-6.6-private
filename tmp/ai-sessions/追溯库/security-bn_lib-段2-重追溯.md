# 全链追溯报告：bn_lib.c 段2（第3463-6978行）

> 文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/security/wpa3/bn_lib.c`
> 条件编译门：`#ifndef RT_CFG80211_SUPPORT` → `#ifdef DOT11_SAE_OPENSSL_BN`（行111-112, 6977-6978）
> 本段仅当 `RT_CFG80211_SUPPORT` 未定义且 `DOT11_SAE_OPENSSL_BN` 定义时编译
> 追溯日期：2026-07-11

---

## 条件编译总览（段2范围）

| 编译符号 | 作用范围 | 影响 |
|---|---|---|
| `BN_LLONG` | 4052-4056, 4084-4095, 4450-4517 | 64位除法路径 |
| `BN_DIV3W` + `!OPENSSL_NO_ASM` | 4439-4520 | 三字除法快速路径 |
| `BN_DIV2W` + `bn_div_words` 未定义 | 4452-4456 | 两字除法内联路径 |
| `REMAINDER_IS_ALREADY_CALCULATED` | 4457-4463, 4482-4484 | 跳过余数计算 |
| `BN_UMULT_LOHI` | 4485-4487 | 乘法低高位联合指令 |
| `BN_UMULT_HIGH` | 4487-4489 | 仅高位乘法指令 |
| `MONT_MUL_MOD` | 4699, 4702-4723 | 优先选Montgomery幂模 |
| `MONT_EXP_WORD` | 4700, 4711-4720 | 单字Montgomery快速路径 |
| `RECP_MUL_MOD` | 4701, 4724-4733 | 倒数幂模备选/回退 |
| `BN_MUL_COMBA` | 1539, 6132-6158 | 8字Comba乘法 |
| `BN_RECURSION` | 6104-6205 | Karatsuba递归乘法 |
| `SPARC_T4_MONT` | 5064-5078, 5093-5114, 5226-5228, 5303-5311, 5380-5515, 5716-5727 | SPARC T4硬件加速 |
| `RSAZ_ENABLED` | 5269-5300 | RSAZ 1024/512位加速 |
| `OPENSSL_BN_ASM_MONT5` | 5312-5319, 5516-5645 | x86_64 mont5窗口化 |
| `alloca` | 5329-5348 | 小缓冲区栈分配 |
| `MONT_WORD` | 1856, 1858-2009, 2015-2061, 2121-2243 | 基于字的Montgomery |

---

## 函数调用链追溯（逐函数）

---

### 1. `BN_lshift1`（行3464-3500）

**入口签名：** `int BN_lshift1(BIGNUM *r, const BIGNUM *a)` — 左移1位

**调用链：**

| 被调函数 | 定义点 | 参数 | 返回值处理 |
|---|---|---|---|
| `bn_check_top(r)` | 宏, `bn.h:226` → 为空 | `r` | 空操作 (debug仅) |
| `bn_check_top(a)` | 宏, `bn.h:226` → 为空 | `a` | 空操作 |
| `bn_wexpand(r, a->top+1)` | `bn_lib.c:1130` | `r`, `a->top+1` | 返回NULL → return 0（行3474/3479） |
| `bn_check_top(r)` | 宏 | `r` | 空操作 |

**关键变量：**
- `ap`/`rp`: 源/目标d指针（行3483-3484）
- `c`: 进位标志，0初始化（行3485）
- `t`: 每轮中间值（行3488）
- **循环：** `for (i = 0; i < a->top; i++)`（行3487-3491）

**异常路径：**
- `bn_wexpand`失败 → return 0（行3474-3475, 3479-3480）

**返回值：** 1（成功），0（内存分配失败）

---

### 2. `BN_rshift1`（行3502-3545）

**入口签名：** `int BN_rshift1(BIGNUM *r, const BIGNUM *a)` — 右移1位

**调用链：**

| 被调函数 | 定义点 | 参数 | 返回值处理 |
|---|---|---|---|
| `BN_is_zero(a)` | `bn_lib.c:1034` | `a` | 真→`BN_zero(r)`, return 1（行3509-3512） |
| `BN_zero(r)` | 宏, `bn.h:298` → `BN_zero_ex(r)` 定义 `bn_lib.c:1023` | `r` | 置r为0 |
| `bn_wexpand(r, j)` | `bn_lib.c:1130` | `r`, `j = a->top - (ap[a->top-1]==1)` | NULL → return 0（行3519-3520） |

**关键变量：**
- `i = a->top`, `j = i - (ap[i-1]==1)`（行3514-3516）
- `c`: 借位bit, 初始化 `(t&1) ? BN_TBIT : 0`（行3527）
- **循环1：** 单次 `t = ap[--i]`（行3529-3530）
- **循环2：** `while (i > 0)`（行3532-3536）

**异常路径：**
- `BN_is_zero(a)` → `BN_zero(r)`, return 1（行3509-3512）
- `bn_wexpand`失败 → return 0（行3519-3520）
- `r->top == 0` → `r->neg = 0`（行3540-3541）

**返回值：** 1（成功），0（内存分配失败）

---

### 3. `BN_lshift`（行3547-3587）

**入口签名：** `int BN_lshift(BIGNUM *r, const BIGNUM *a, int n)` — 左移n位

**调用链：**

| 被调函数 | 定义点 | 参数 | 返回值处理 |
|---|---|---|---|
| `BNerr(BN_F_BN_LSHIFT, BN_R_INVALID_SHIFT)` | 宏, `bn.h:231` → 为空 | `-` | 空, return 0（行3556-3557） |
| `bn_wexpand(r, a->top+nw+1)` | `bn_lib.c:1130` | `r`, `nw+1` | NULL → return 0（行3562-3563） |
| `memset(t, 0, sizeof(*t)*nw)` | libc | `t`, 0, `nw`字节 | 清零低位字 |
| `bn_correct_top(r)` | `bn_lib.c:1135` | `r` | 修正top |
| `bn_check_top(r)` | 宏 | `r` | 空操作 |

**关键变量：**
- `nw = n / BN_BITS2`（行3560）
- `lb = n % BN_BITS2`, `rb = BN_BITS2 - lb`（行3566-3567）
- **分支：** `lb == 0`（行3572）→ 单纯复制，否则逐字左移+进位（行3576-3580）
- **循环：** `for (i = a->top - 1; i >= 0; i--)`（行3573/3576）

**异常路径：**
- `n < 0` → BNerr, return 0（行3555-3558）
- `bn_wexpand`失败 → return 0（行3562-3563）

**返回值：** 1（成功），0（失败）

---

### 4. `BN_rshift`（行3589-3649）

**入口签名：** `int BN_rshift(BIGNUM *r, const BIGNUM *a, int n)` — 右移n位

**调用链：**

| 被调函数 | 定义点 | 参数 | 返回值处理 |
|---|---|---|---|
| `BNerr(BN_F_BN_RSHIFT, BN_R_INVALID_SHIFT)` | 宏→空 | - | return 0（行3598-3599） |
| `BN_zero(r)` | 宏→`BN_zero_ex` | `r` | 置0（行3607） |
| `BN_num_bits(a)` | `bn_lib.c:168` | `a` | 返回位数 |
| `bn_wexpand(r, i)` | `bn_lib.c:1130` | `r`, `i` | NULL→return 0（行3614-3615） |
| `bn_check_top(r)` | 宏（空） | `r` | 空操作 |

**关键变量：**
- `nw = n / BN_BITS2`, `rb = n % BN_BITS2`, `lb = BN_BITS2 - rb`（行3602-3604）
- **提前返回：** `nw >= a->top` 或 `a->top == 0` → `BN_zero(r)`, return 1（行3606-3609）
- `i = (BN_num_bits(a) - n + BN_BITS2 - 1) / BN_BITS2`（行3611）
- `f = &(a->d[nw])`, `j = a->top - nw`（行3623-3625）
- **分支：** `rb == 0`（行3628）→ 直接复制，否则移位合并（行3631-3642）

**异常路径：**
- `n < 0` → BNerr, return 0（行3597-3600）
- `bn_wexpand`失败 → return 0（行3614-3615）
- `r->top == 0` → `r->neg = 0`（行3644-3645）

**返回值：** 1（成功），0（失败）

---

### 5. `BN_nnmod`（行3651-3665）

**入口签名：** `int BN_nnmod(BIGNUM *r, const BIGNUM *m, const BIGNUM *d, BN_CTX *ctx)` — 非负模运算

**调用链：**

| 被调函数 | 定义点 | 参数 | 返回值处理 |
|---|---|---|---|
| `BN_mod(r, m, d, ctx)` | 宏, `bn.h:498` → `BN_div(NULL, r, m, d, ctx)` | `r`, `m`, `d`, `ctx` | 0→return 0（行3657-3658） |
| `BN_div(NULL, r, m, d, ctx)` | `bn_lib.c:4272` | `NULL`, `r`, `m`, `d`, `ctx` | 见下 |
| `BN_sub(r, r, d)` 或 `BN_add(r, r, d)` | `bn_lib.c:3990` / `bn_lib.c:3859` | `r`, `r`, `d` | 通过函数指针选择（行3664） |

**关键变量：**
- `r->neg`：若为0直接返回，否则修正（行3660-3664）

**异常路径：**
- `BN_mod`失败 → return 0

**函数指针使用（行3664）：** `(d->neg ? BN_sub : BN_add)(r, r, d)` — 根据`d->neg`选择加法或减法

**返回值：** 1（成功），0（失败）

---

### 6. `BN_mod_add`（行3667-3674）

**入口签名：** `int BN_mod_add(BIGNUM *r, const BIGNUM *a, const BIGNUM *b, const BIGNUM *m, BN_CTX *ctx)`

**调用链：** `BN_add(r, a, b)` → `BN_nnmod(r, r, m, ctx)` → `BN_mod` → `BN_div`

**异常路径：** `BN_add`失败 → return 0

---

### 7. `BN_mod_add_quick`（行3680-3690）

**入口签名：** `int BN_mod_add_quick(BIGNUM *r, const BIGNUM *a, const BIGNUM *b, const BIGNUM *m)` — 要求a,b非负且小于m

**调用链：**

| 被调函数 | 定义点 | 参数 | 返回值处理 |
|---|---|---|---|
| `BN_uadd(r, a, b)` | `bn_lib.c:3904` | `r`, `a`, `b` | 0→return 0（行3683-3684） |
| `BN_ucmp(r, m)` | `bn_lib.c:702` | `r`, `m` | ≥0→`BN_usub(r, r, m)`（行3686-3687） |
| `BN_usub(r, r, m)` | `bn_lib.c:3950` | `r`, `r`, `m` | 返回结果 |

**异常路径：** `BN_uadd`失败 → return 0

---

### 8. `BN_mod_sub`（行3692-3699）

**入口签名：** `int BN_mod_sub(BIGNUM *r, const BIGNUM *a, const BIGNUM *b, const BIGNUM *m, BN_CTX *ctx)`

**调用链：** `BN_sub(r, a, b)` → `BN_nnmod(r, r, m, ctx)`

**异常路径：** `BN_sub`失败 → return 0

---

### 9. `BN_mod_sub_quick`（行3705-3715）

**入口签名：** `int BN_mod_sub_quick(BIGNUM *r, const BIGNUM *a, const BIGNUM *b, const BIGNUM *m)`

**调用链：** `BN_sub(r, a, b)` → 若`r->neg`则 `BN_add(r, r, m)`

**异常路径：** `BN_sub`失败 → return 0

---

### 10. `BN_mod_mul`（行3718-3748）

**入口签名：** `int BN_mod_mul(BIGNUM *r, const BIGNUM *a, const BIGNUM *b, const BIGNUM *m, BN_CTX *ctx)`

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_CTX_start(ctx)` | `bn_lib.c:2453` | 3726 | 无返回值 |
| `BN_CTX_get(ctx)` | `bn_lib.c:2482` | 3728 | NULL → goto err（行3729-3730） |
| `BN_sqr(t, a, ctx)` | `bn_lib.c:2713` | 3733 | 0 → goto err（当a==b） |
| `BN_mul(t, a, b, ctx)` | `bn_lib.c:6096` | 3736 | 0 → goto err（当a!=b） |
| `BN_nnmod(r, t, m, ctx)` | `bn_lib.c:3651` | 3740 | 0 → goto err |
| `BN_CTX_end(ctx)` | `bn_lib.c:2465` | 3746 | 无返回值 |

**关键变量：**
- `t = BN_CTX_get(ctx)`：临时BIGNUM（行3728）
- **分支：** `a == b` → `BN_sqr`，否则 `BN_mul`（行3732-3738）

**异常路径：**
- `BN_CTX_get`返回NULL → goto err（行3729-3730）
- `BN_sqr`失败 → goto err（行3733-3734）
- `BN_mul`失败 → goto err（行3736-3737）
- `BN_nnmod`失败 → goto err（行3740-3741）
- **err标号（行3745-3747）：** `BN_CTX_end(ctx)`, return ret

**内存管理：** `BN_CTX_start`/`end`配对，无手动释放

---

### 11. `BN_mod_sqr`（行3750-3757）

**入口签名：** `int BN_mod_sqr(BIGNUM *r, const BIGNUM *a, const BIGNUM *m, BN_CTX *ctx)`

**调用链：** `BN_sqr(r, a, ctx)` → `BN_mod(r, r, m, ctx)` → `BN_div(NULL, r, r, m, ctx)`

**异常路径：** `BN_sqr`失败 → return 0

---

### 12. `BN_mod_lshift1`（行3759-3766）

**入口签名：** `int BN_mod_lshift1(BIGNUM *r, const BIGNUM *a, const BIGNUM *m, BN_CTX *ctx)`

**调用链：** `BN_lshift1(r, a)` → `BN_nnmod(r, r, m, ctx)` → `BN_mod` → `BN_div`

**异常路径：** `BN_lshift1`失败 → return 0

---

### 13. `BN_mod_lshift1_quick`（行3772-3783）

**入口签名：** `int BN_mod_lshift1_quick(BIGNUM *r, const BIGNUM *a, const BIGNUM *m)` — 要求a非负且小于m

**调用链：** `BN_lshift1(r, a)` → `BN_cmp(r, m) >= 0` → `BN_sub(r, r, m)`

**异常路径：** `BN_lshift1`失败 → return 0

---

### 14. `BN_mod_lshift`（行3785-3807）

**入口签名：** `int BN_mod_lshift(BIGNUM *r, const BIGNUM *a, int n, const BIGNUM *m, BN_CTX *ctx)`

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_nnmod(r, a, m, ctx)` | 3651 | 3791 | 0→return 0 |
| `BN_dup(m)` | `bn_lib.c:?` | 3795 | NULL→return 0 |
| `BN_mod_lshift_quick(r, r, n, abs_m?:m)` | 3813 | 3803 | 返回值到ret |
| `BN_free(abs_m)` | 209 | 3805 | 释放 |

**关键变量：**
- `abs_m`: 若m为负，取其绝对值（行3794-3801）

**异常路径：** `BN_nnmod`失败或`BN_dup`失败 → return 0

---

### 15. `BN_mod_lshift_quick`（行3813-3856）

**入口签名：** `int BN_mod_lshift_quick(BIGNUM *r, const BIGNUM *a, int n, const BIGNUM *m)`

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_copy(r, a)` | 402 | 3816 | NULL→return 0 |
| `BN_num_bits(m)` | 168 | 3823 | 返回位数 |
| `BN_num_bits(r)` | 168 | 3823 | 返回位数 |
| `BNerr(..., BN_R_INPUT_NOT_REDUCED)` | 宏→空 | 3827 | return 0 |
| `BN_lshift(r, r, max_shift)` | 3547 | 3835 | 0→return 0 |
| `BN_lshift1(r, r)` | 3464 | 3840 | 0→return 0 |
| `BN_cmp(r, m)` | 727 | 3848 | ≥0→`BN_sub(r, r, m)` |
| `BN_sub(r, r, m)` | 3990 | 3849 | 0→return 0 |

**关键变量/循环：**
- `while (n > 0)`（行3820-3852）
- `max_shift = BN_num_bits(m) - BN_num_bits(r)`（行3823）
- 若`max_shift > n`则截断（行3831-3832）

**异常路径：**
- `r != a`且`BN_copy`失败 → return 0（行3815-3817）
- `max_shift < 0` → BNerr, return 0（行3826-3829）
- `BN_lshift`/`BN_lshift1`/`BN_sub`失败 → return 0

---

### 16. `BN_add`（行3859-3901）

**入口签名：** `int BN_add(BIGNUM *r, const BIGNUM *a, const BIGNUM *b)` — 带符号加法

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_ucmp(a, b)` | 702 | 3882 | <0→`BN_usub(r, b, a)`（r->neg=1） |
| `BN_usub(r, b, a)` | 3950 | 3883 | 0→return 0 |
| `BN_usub(r, a, b)` | 3950 | 3888 | 0→return 0 |
| `BN_uadd(r, a, b)` | 3904 | 3897 | 返回值到ret |

**关键变量/逻辑：**
- `a_neg ^ b->neg`（行3871）：异号为减法，同号为加法
- 异号时交换确保`a >= b`（行3873-3878）
- `r->neg`根据比较结果设置（行3886/3891）

**异常路径：** `BN_usub`/`BN_uadd`失败 → return 0

---

### 17. `BN_uadd`（行3904-3947）

**入口签名：** `int BN_uadd(BIGNUM *r, const BIGNUM *a, const BIGNUM *b)` — 无符号加法

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `bn_wexpand(r, max+1)` | 1130 | 3923 | NULL→return 0 |
| `bn_add_words(rp, ap, bp, min)` | 1349 | 3930 | 返回carry |

**关键变量：**
- `max = max(a->top, b->top)`, `min = min`, `dif = max - min`（行3919-3921）
- **交换：** 若`a->top < b->top`交换a/b（行3912-3917）
- **循环1：** `bn_add_words`处理min个字（行3930）
- **循环2：** `while (dif)`处理剩余进位（行3934-3940）
- 若进位则在最高位加1（行3942-3943）

**异常路径：** `bn_wexpand`失败 → return 0

---

### 18. `BN_usub`（行3950-3988）

**入口签名：** `int BN_usub(BIGNUM *r, const BIGNUM *a, const BIGNUM *b)` — 无符号减法，要求 a >= b

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BNerr(BN_F_BN_USUB, BN_R_ARG2_LT_ARG3)` | 宏→空 | 3962 | return 0 |
| `bn_wexpand(r, max)` | 1130 | 3966 | NULL→return 0 |
| `bn_sub_words(rp, ap, bp, min)` | 1407 | 3972 | 返回borrow |
| `bn_correct_top(r)` | 1135 | 3986 | 修正top |

**关键变量：**
- `max = a->top`, `min = b->top`, `dif = max - min`（行3957-3959）
- **提前返回：** `dif < 0` → BNerr, return 0（行3961-3963）
- **循环1：** `bn_sub_words`处理min个字
- **循环2：** `while (dif)`处理剩余借位（行3976-3982）

**异常路径：** `dif < 0` → return 0；`bn_wexpand`失败 → return 0

---

### 19. `BN_sub`（行3990-4048）

**入口签名：** `int BN_sub(BIGNUM *r, const BIGNUM *a, const BIGNUM *b)` — 带符号减法

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_uadd(r, a, b)` | 3904 | 4021 | 0→return 0 |
| `bn_wexpand(r, max)` | 1130 | 4031 | NULL→return 0 |
| `BN_ucmp(a, b)` | 702 | 4034 | <0→`BN_usub(r, b, a)`, r->neg=1 |
| `BN_usub(r, b, a)` | 3950 | 4035 | 0→return 0 |
| `BN_usub(r, a, b)` | 3950 | 4040 | 0→return 0 |

**关键变量/逻辑（行3997-4018）：**
- 符号判断4分支：`a->neg`和`b->neg`组合决定加减和符号

**异常路径：** `BN_uadd`/`bn_wexpand`/`BN_usub`失败 → return 0

---

### 20. `BN_mod_word`（行4050-4099）

**入口签名：** `BN_ULONG BN_mod_word(const BIGNUM *a, BN_ULONG w)` — 单字模

**条件编译：** `#ifndef BN_LLONG`（行4052-4056, 4062-4079, 4084-4095）

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_dup(a)` | ？ | 4069 | NULL→return (BN_ULONG)-1 |
| `BN_div_word(tmp, w)` | 4101 | 4074 | 返回余数 |

**关键变量：**
- `ret`: 余数累加器（`BN_ULONG`或`BN_ULLONG`）
- **条件分支** `w > (1<<BN_BITS4)`且无`BN_LLONG` → 回退到`BN_div_word`（行4068-4077）
- **循环：** `for (i = a->top - 1; i >= 0; i--)`（行4083-4096）

**异常路径：** `w == 0` → return (BN_ULONG)-1（行4059-4060）
`BN_dup`失败 → return (BN_ULONG)-1（行4071-4072）

---

### 21. `BN_div_word`（行4101-4140）

**入口签名：** `BN_ULONG BN_div_word(BIGNUM *a, BN_ULONG w)` — 单字除法

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_num_bits_word(w)` | 133 | 4116 | 返回位数 |
| `BN_lshift(a, a, j)` | 3547 | 4119 | 返回NULL→return -1 |
| `bn_div_words(ret, l, w)` | 1466 | 4125 | 返回商d |

**关键变量：**
- `j = BN_BITS2 - BN_num_bits_word(w)`：规范化移位量（行4116）
- **循环：** `for (i = a->top - 1; i >= 0; i--)`（行4122-4128）

**异常路径：**
- `w == 0` → return (BN_ULONG)-1（行4108-4110）
- `a->top == 0` → return 0（行4112-4113）
- `BN_lshift`失败 → return -1（行4119-4120）

---

### 22. `BN_add_word`（行4142-4183）

**入口签名：** `int BN_add_word(BIGNUM *a, BN_ULONG w)` — BIGNUM加单字

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_is_zero(a)` | 1034 | 4154 | 真→`BN_set_word(a, w)` |
| `BN_set_word(a, w)` | 509 | 4155 | 返回值 |
| `BN_sub_word(a, w)` | 4185 | 4160 | 处理a为负时 |
| `bn_wexpand(a, a->top+1)` | 1130 | 4174 | NULL→return 0 |

**关键变量：**
- **循环：** `for (i = 0; w != 0 && i < a->top; i++)`（行4168-4171）
- `w = (w > l) ? 1 : 0`：进位产生（行4170）

**异常路径：** `bn_wexpand`失败 → return 0

---

### 23. `BN_sub_word`（行4185-4237）

**入口签名：** `int BN_sub_word(BIGNUM *a, BN_ULONG w)` — BIGNUM减单字

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_is_zero(a)` | 1034 | 4196 | 真→`BN_set_word(a, w)` + `BN_set_negative(a,1)` |
| `BN_set_word(a, w)` | 509 | 4197 | 返回值 |
| `BN_set_negative(a, 1)` | 866 | 4200 | 设负号 |
| `BN_add_word(a, w)` | 4142 | 4208 | 处理a为负时 |

**关键变量：**
- **循环：** `for (;;)`（行4221-4230）逐字借位
- 当`a->top == 1 && a->d[0] < w` → 交换差值并设负号（行4213-4217）
- `a->d[i] >= w` → 直接减，break（行4222-4224）
- 否则借位 `a->d[i] = (a->d[i] - w) & BN_MASK2`, `w=1`（行4226-4228）

---

### 24. `BN_mul_word`（行4239-4262）

**入口签名：** `int BN_mul_word(BIGNUM *a, BN_ULONG w)` — BIGNUM乘单字

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_zero(a)` | 宏 | 4247 | w==0时清零 |
| `bn_mul_words(a->d, a->d, a->top, w)` | 1279 | 4249 | 返回高位字ll |
| `bn_wexpand(a, a->top+1)` | 1130 | 4252 | NULL→return 0 |

**关键变量：**
- `ll = bn_mul_words(...)`：若ll非0，则扩展并存入（行4251-4255）

**异常路径：** `bn_wexpand`失败 → return 0

---

### 25. `BN_div`（行4272-4575）

**入口签名：** `int BN_div(BIGNUM *dv, BIGNUM *rm, const BIGNUM *num, const BIGNUM *divisor, BN_CTX *ctx)` — 大数除法

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BNerr(BN_F_BN_DIV, BN_R_NOT_INITIALIZED)` | 宏→空 | 4289 | return 0 |
| `BN_get_flags(num, BN_FLG_CONSTTIME)` | 1100 | 4296 | `no_branch = 1` |
| `BN_get_flags(divisor, BN_FLG_CONSTTIME)` | 1100 | 4297 | `no_branch = 1` |
| `BN_is_zero(divisor)` | 1034 | 4309 | 真→BNerr, return 0 |
| `BN_ucmp(num, divisor)` | 702 | 4314 | <0→复制余数, 商为0 |
| `BN_copy(rm, num)` | 402 | 4316 | NULL→return 0 |
| `BN_zero(dv)` | 宏 | 4321 | 商置0 |
| `BN_CTX_start(ctx)` | 2453 | 4326 | |
| `BN_CTX_get(ctx)` | 2482 | 4327-4329 | NULL→goto err |
| `BN_num_bits(divisor)` | 168 | 4340 | 规范化 |
| `BN_lshift(sdiv, divisor, norm_shift)` | 3547 | 4342 | 0→goto err |
| `BN_lshift(snum, num, norm_shift)` | 3547 | 4348 | 0→goto err |
| `bn_wexpand(snum, ...)` | 1130 | 4359/4367 | NULL→goto err |
| `bn_wexpand(res, loop+1)` | 1130 | 4397 | NULL→goto err |
| `bn_wexpand(tmp, div_n+1)` | 1130 | 4405 | NULL→goto err |
| `BN_ucmp(&wnum, sdiv)` | 702 | 4409 | 用于non-branch路径 |
| `bn_sub_words(wnum.d, wnum.d, sdiv->d, div_n)` | 1407 | 4415/4529 | 借位判断 |
| `bn_mul_words(tmp->d, sdiv->d, div_n, q)` | 1279 | 4521 | 返回l0 |
| `bn_div_words(n0, n1, d0)` | 1466 | 4455/4481 | 返回商q |
| `BN_rshift(rm, snum, norm_shift)` | 3589 | 4558 | 恢复余数 |
| `BN_correct_top(snum)` | 1135 | 4550 | |
| `BN_correct_top(res)` | 1135 | 4567 | no_branch路径 |
| `BN_CTX_end(ctx)` | 2465 | 4569/4573 | |

**关键变量：**
- `no_branch`：常数时间模式标志（行4280, 4296-4298）
- `norm_shift = BN_BITS2 - (BN_num_bits(divisor) % BN_BITS2)`（行4340）
- `loop = num_n - div_n`（行4377）
- `d0, d1`：sdiv最高2字（行4391-4392）
- **主循环：** `for (i = 0; i < loop - 1; i++, wnump--)`（行4433-4548）
- **商调整：** 当`bn_sub_words`返回借位时q--并加回sdiv（行4529-4542）

**条件编译分支（行4439-4520）：**
- `BN_DIV3W && !OPENSSL_NO_ASM`（行4439）→ `bn_div_3_words`
- 否则 `#ifdef BN_LLONG`（行4450）→ 64位除法
- 否则（行4479）→ 32位simulated `mul64`

**异常路径：**
- num/divisor有尾随零 → BNerr, return 0（行4287-4291）
- 除零 → BNerr, return 0（行4309-4312）
- 任何`BN_CTX_get`失败 → goto err
- 任何`BN_lshift`/`bn_wexpand`失败 → goto err
- `BN_rshift`失败（行4558-4559）→ BNerr但继续

---

### 26. `constant_time_msb`（行4577-4580）— static inline

**签名：** `static inline unsigned int constant_time_msb(unsigned int a)`
**逻辑：** `0 - (a >> (sizeof(a) * 8 - 1))` — 返回最高位掩码

---

### 27. `constant_time_is_zero`（行4583-4586）— static inline

**签名：** `static inline unsigned int constant_time_is_zero(unsigned int a)`
**逻辑：** `constant_time_msb(~a & (a - 1))` — 若a==0返回全1

---

### 28. `constant_time_eq`（行4589-4593）— static inline

**签名：** `static inline unsigned int constant_time_eq(unsigned int a, unsigned int b)`
**逻辑：** `constant_time_is_zero(a ^ b)` — 若a==b返回全1

---

### 29. `constant_time_eq_int`（行4595-4598）— static inline

**签名：** `static inline unsigned int constant_time_eq_int(int a, int b)`
**逻辑：** 调用`constant_time_eq((unsigned)a, (unsigned)b)`

---

### 30. `BN_exp`（行4605-4660）

**入口签名：** `int BN_exp(BIGNUM *r, const BIGNUM *a, const BIGNUM *p, BN_CTX *ctx)` — 简单指数运算（二进制展开）

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_get_flags(p, BN_FLG_CONSTTIME)` | 1100 | 4610 | 非0→BNerr, return 0 |
| `BN_get_flags(a, BN_FLG_CONSTTIME)` | 1100 | 4611 | 非0→BNerr, return 0 |
| `BN_CTX_start(ctx)` | 2453 | 4617 | |
| `BN_CTX_get(ctx)` | 2482 | 4620/4624 | NULL→goto err |
| `BN_copy(v, a)` | 402 | 4629 | NULL→goto err |
| `BN_num_bits(p)` | 168 | 4632 | 指数位数 |
| `BN_is_odd(p)` | 1049 | 4634 | 真→`BN_copy(rr, a)` |
| `BN_copy(rr, a)` | 402 | 4635 | NULL→goto err |
| `BN_one(rr)` | 宏→`BN_set_word(rr,1)` | 4638 | 0→goto err |
| `BN_sqr(v, v, ctx)` | 2713 | 4643 | 0→goto err |
| `BN_is_bit_set(p, i)` | 824 | 4646 | 判断指数位 |
| `BN_mul(rr, rr, v, ctx)` | 6096 | 4647 | 0→goto err |
| `BN_copy(r, rr)` | 402 | 4652 | NULL→goto err |
| `BN_CTX_end(ctx)` | 2465 | 4657 | |

**关键变量/循环：**
- `bits = BN_num_bits(p)`（行4632）
- 若p为奇数初始化为a，否则初始化为1（行4634-4640）
- **循环：** `for (i = 1; i < bits; i++)`（行4642-4650）每次平方，若指数位为1则乘

**异常路径：**
- 常数时间标志设置 → BNerr, return 0（行4610-4615）
- 任何内存/计算失败 → goto err

---

### 31. `BN_mod_exp`（行4662-4736）

**入口签名：** `int BN_mod_exp(BIGNUM *r, const BIGNUM *a, const BIGNUM *p, const BIGNUM *m, BN_CTX *ctx)` — 模幂分派器

**条件编译派发逻辑（行4699-4733）：**

```
#define MONT_MUL_MOD
#define MONT_EXP_WORD
#define RECP_MUL_MOD

if BN_is_odd(m):           // 模为奇数
  #ifdef MONT_EXP_WORD
    if 单字a且无比标志:
      → BN_mod_exp_mont_word  (行4718)
    else:
      → BN_mod_exp_mont       (行4721)
  #endif
else:                      // 模为偶数
  #ifdef RECP_MUL_MOD
    → BN_mod_exp_recp        (行4726)
  #else
    → BN_mod_exp_simple      (行4731)
  #endif
```

**调用链汇总：**

| 被调函数 | 定义点 | 行 | 条件 |
|---|---|---|---|
| `BN_mod_exp_mont_word` | 5746 | 4718 | 单字a + 奇数模 + 无标志 |
| `BN_mod_exp_mont` | 4888 | 4721 | 奇数模 |
| `BN_mod_exp_recp` | 4738 | 4726 | 偶数模（RECP分支） |
| `BN_mod_exp_simple` | 5913 | 4731 | 偶数模（回退） |

---

### 32. `BN_mod_exp_recp`（行4738-4886）

**入口签名：** `int BN_mod_exp_recp(BIGNUM *r, const BIGNUM *a, const BIGNUM *p, const BIGNUM *m, BN_CTX *ctx)` — 基于倒数的幂模运算

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_get_flags(p, BN_FLG_CONSTTIME)` | 1100 | 4748 | 非0→BNerr, return 0 |
| `BN_get_flags(a, BN_FLG_CONSTTIME)` | 1100 | 4749 | 同上 |
| `BN_get_flags(m, BN_FLG_CONSTTIME)` | 1100 | 4750 | 同上 |
| `BN_num_bits(p)` | 168 | 4756 | |
| `BN_is_one(m)` | 1039 | 4760 | 真→`BN_zero(r)`, return 1 |
| `BN_one(r)` | 宏 | 4764 | 设置结果为1 |
| `BN_CTX_start(ctx)` | 2453 | 4769 | |
| `BN_CTX_get(ctx)` | 2482 | 4770-4771 | NULL→goto err |
| `BN_RECP_CTX_init(&recp)` | 2506 | 4776 | |
| `BN_copy(aa, m)` | 402 | 4780 | NULL→goto err |
| `BN_RECP_CTX_set(&recp, aa, ctx)` | 2539 | 4785/4788 | ≤0→goto err |
| `BN_nnmod(val[0], a, m, ctx)` | 3651 | 4792 | 0→goto err |
| `BN_is_zero(val[0])` | 1034 | 4795 | 真→`BN_zero(r)`, ret=1, goto err |
| `BN_window_bits_for_exponent_size(bits)` | 宏, `bn.h:330` | 4801 | 返回窗口大小 |
| `BN_mod_mul_reciprocal(aa, val[0], val[0], &recp, ctx)` | 2550 | 4804 | 0→goto err |
| `BN_mod_mul_reciprocal(val[i], val[i-1], aa, &recp, ctx)` | 2550 | 4812 | 0→goto err |
| `BN_one(r)` | 宏 | 4822 | 0→goto err |
| `BN_is_bit_set(p, wstart)` | 824 | 4826 | 检查指数位 |
| `BN_mod_mul_reciprocal(r, r, r, &recp, ctx)` | 2550 | 4828/4863/4868 | 0→goto err |
| `BN_RECP_CTX_free(&recp)` | 2527 | 4883 | |
| `BN_CTX_end(ctx)` | 2465 | 4882 | |

**关键变量/循环：**
- `window = BN_window_bits_for_exponent_size(bits)`（行4801）
- `val[TABLESIZE=32]`：预计算表（行4745）
- **预计算：** `BN_mod_mul_reciprocal`建表（行4803-4815）
- **主循环：** `for (;;)`（行4825-4878）滑动窗口扫描指数位
- **窗口内循环：** `for (i = 1; i < window; i++)`（行4846-4855）

**异常路径：**
- 常数时间标志 → BNerr, return 0（行4748-4754）
- `bits == 0` → 处理m==1特殊情况（行4758-4766）
- 任何`BN_CTX_get`/`BN_RECP_CTX_set`/`BN_mod_mul_reciprocal`失败 → goto err

---

### 33. `BN_mod_exp_mont`（行4888-5091）

**入口签名：** `int BN_mod_exp_mont(BIGNUM *rr, const BIGNUM *a, const BIGNUM *p, const BIGNUM *m, BN_CTX *ctx, BN_MONT_CTX *in_mont)` — Montgomery幂模运算

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_get_flags(p, BN_FLG_CONSTTIME)` | 1100 | 4899 | 有标志 → `BN_mod_exp_mont_consttime` |
| `BN_get_flags(a, BN_FLG_CONSTTIME)` | 1100 | 4900 | 同上 |
| `BN_get_flags(m, BN_FLG_CONSTTIME)` | 1100 | 4901 | 同上 |
| `BN_is_odd(m)` | 1049 | 4908 | 非→BNerr, return 0 |
| `BN_num_bits(p)` | 168 | 4913 | |
| `BN_is_one(m)` | 1039 | 4917 | 真→`BN_zero(rr)`, ret=1 |
| `BN_one(rr)` | 宏 | 4921 | 设置1 |
| `BN_CTX_start(ctx)` | 2453 | 4926 | |
| `BN_CTX_get(ctx)` | 2482 | 4927-4929 | NULL→goto err |
| `BN_MONT_CTX_new()` | 2065 | 4941 | NULL→goto err |
| `BN_MONT_CTX_set(mont, m, ctx)` | 2101 | 4945 | 0→goto err |
| `BN_nnmod(val[0], a, m, ctx)` | 3651 | 4950 | 0→goto err |
| `BN_is_zero(aa)` | 1034 | 4957 | 真→`BN_zero(rr)`, ret=1, goto err |
| `BN_to_montgomery(val[0], aa, mont, ctx)` | 1059 | 4963 | 0→goto err |
| `BN_window_bits_for_exponent_size(bits)` | 宏, `bn.h:330` | 4966 | |
| `BN_mod_mul_montgomery(d, val[0], val[0], mont, ctx)` | 1863 | 4969 | 0→goto err |
| `BN_mod_mul_montgomery(val[i], val[i-1], d, mont, ctx)` | 1863 | 4977 | 0→goto err |
| `bn_wexpand(r, j)` | 1130 | 4989 | NULL→goto err |
| `BN_to_montgomery(r, BN_value_one(), mont, ctx)` | 1059 | 5005 | 0→goto err |
| `BN_is_bit_set(p, wstart)` | 824 | 5009 | |
| `BN_mod_mul_montgomery(r, r, r, mont, ctx)` | 1863 | 5011/5047/5052 | 0→goto err |
| `BN_mod_mul_montgomery(rr, r, val[0], mont, ctx)` | 1863 | 5075 | SPARC路径 |
| `BN_from_montgomery(rr, r, mont, ctx)` | 2011 | 5079 | 0→goto err |
| `BN_MONT_CTX_free(mont)` | 2088 | 5086 | in_mont==NULL时 |
| `BN_CTX_end(ctx)` | 2465 | 5088 | |

**关键变量/循环：**
- `mont`：Montgomery上下文，可由调用者传入`in_mont`（行4938-4939）
- **条件编译** `SPARC_T4_MONT`（行5064-5080）：SPARC硬件路径
- **滑动窗口算法**：同`BN_mod_exp_recp`结构
- `r`的初始化：若m的最高位置位则用`0-m`，否则`BN_to_montgomery(1)`（行4988-5006）

**异常路径：**
- 偶数模 → BNerr, return 0（行4908-4911）
- 常数时间标志 → 转调`BN_mod_exp_mont_consttime`（行4899-4902）
- 任何内存/计算失败 → goto err

---

### 34. `bn_get_bits`（行5094-5113）— `#if defined(SPARC_T4_MONT)` 条件

**签名：** `static BN_ULONG bn_get_bits(const BIGNUM *a, int bitpos)` — SPARC专用位提取

---

### 35. `MOD_EXP_CTIME_COPY_TO_PREBUF`（行5123-5138）— static

**签名：** `static int MOD_EXP_CTIME_COPY_TO_PREBUF(const BIGNUM *b, int top, unsigned char *buf, int idx, int window)` — 将BIGNUM写入常数时间预计算表

**循环：** `for (i = 0, j = idx; i < top; i++, j += width)`（行5134-5135）

---

### 36. `MOD_EXP_CTIME_COPY_FROM_PREBUF`（行5140-5198）— static

**签名：** `static int MOD_EXP_CTIME_COPY_FROM_PREBUF(BIGNUM *b, int top, unsigned char *buf, int idx, int window)` — 从预计算表常数时间加载

**分支（行5159）：**
- `window <= 3` → 线性扫描掩码
- 否则 → 四路xstride优化

**关键变量：**
- `volatile BN_ULONG *table`（行5154）：防止编译器重排
- `constant_time_eq_int`系列：常数时间选择（行5165, 5175-5178, 5188）

**异常路径：** `bn_wexpand(b, top)`失败 → return 0（行5156-5157）

---

### 37. `MOD_EXP_CTIME_ALIGN`（行5204-5205）— 宏

```c
#define MOD_EXP_CTIME_ALIGN(x_) \
    ((unsigned char *)(x_) + (MOD_EXP_CTIME_MIN_CACHE_LINE_WIDTH - (((size_t)(x_)) & (MOD_EXP_CTIME_MIN_CACHE_LINE_MASK))))
```
缓存行对齐

---

### 38. `BN_mod_exp_mont_consttime`（行5214-5744）

**入口签名：** `int BN_mod_exp_mont_consttime(BIGNUM *rr, const BIGNUM *a, const BIGNUM *p, const BIGNUM *m, BN_CTX *ctx, BN_MONT_CTX *in_mont)` — 常数时间Montgomery幂模

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_is_odd(m)` | 1049 | 5233 | 非→BNerr, return 0 |
| `BN_num_bits(p)` | 168 | 5239 | |
| `BN_is_one(m)` | 1039 | 5243 | 真→`BN_zero(rr)`, ret=1 |
| `BN_one(rr)` | 宏 | 5247 | |
| `BN_CTX_start(ctx)` | 2453 | 5252 | |
| `BN_MONT_CTX_new()` | 2065 | 5261 | NULL→goto err |
| `BN_MONT_CTX_set(mont, m, ctx)` | 2101 | 5265 | 0→goto err |

**条件编译分支1: `#ifdef RSAZ_ENABLED`（行5269-5300）**
- `BN_num_bits(m)==1024`且`rsaz_avx2_eligible()` → `RSAZ_1024_mod_exp_avx2`（行5277-5287）
- `BN_num_bits(m)==512` → `RSAZ_512_mod_exp`（行5288-5297）

**条件编译分支2: `SPARC_T4_MONT`（行5303-5515, 5380-5515）**
- `window >= 5`且`top & 15 == 0`且`top <= 64` → SPARC T4硬件路径
  - 函数指针表：`pwr5_funcs[4]`, `mul_funcs[4]`（行5398-5421）
  - `bn_pwr5_mont_t4_*`, `bn_mul_mont_t4_*`（行5386-5421）
  - `bn_flip_n_scatter5_t4`, `bn_gather5_t4`, `bn_flip_t4`（行5431-5435）

**条件编译分支3: `OPENSSL_BN_ASM_MONT5`（行5516-5645）**
- `window == 5 && top > 1` → x86_64 mont5优化路径
  - `bn_mul_mont_gather5`, `bn_scatter5`, `bn_gather5`, `bn_power5`, `bn_from_montgomery`（行5527-5539）
  - 预计算循环（行5558-5601）
  - 主扫描：`while (bits >= 0)`（行5614-5632）
  - `bn_get_bits5`（行5536, 5628）

**通用常数时间路径（行5646-5713）：**
- `MOD_EXP_CTIME_COPY_TO_PREBUF`（行5647-5650）
- 若`window > 1` → `BN_mod_mul_montgomery`预计算（行5659-5675）
- 主扫描：`while (bits >= 0)`（行5691-5712）

**最终转换：**
| 被调函数 | 行 | 返回值处理 |
|---|---|---|
| `BN_mod_mul_montgomery(rr, &tmp, &am, mont, ctx)` | 5724 | SPARC路径 |
| `BN_from_montgomery(rr, &tmp, mont, ctx)` | 5728 | 0→goto err |

**清理（行5732-5743）：**
- `BN_MONT_CTX_free(mont)`（in_mont==NULL时）
- `memset(powerbuf, 0, powerbufLen)`（清除敏感数据）
- `os_free_mem(powerbufFree)`
- `BN_CTX_end(ctx)`

**异常路径：**
- 偶数模 → BNerr, return 0（行5233-5236）
- 任何`BN_CTX_get`/`BN_MONT_CTX_set`失败 → goto err
- `os_alloc_mem`失败 → goto err（行5338-5339）
- 任何`BN_mod_mul_montgomery`/`BN_from_montgomery`失败 → goto err

---

### 39. `BN_mod_exp_mont_word`（行5746-5910）

**入口签名：** `int BN_mod_exp_mont_word(BIGNUM *rr, BN_ULONG a, const BIGNUM *p, const BIGNUM *m, BN_CTX *ctx, BN_MONT_CTX *in_mont)` — 单字底数Montgomery幂模

**局部宏：**

```c
#define BN_MOD_MUL_WORD(r, w, m) \
    (BN_mul_word(r, (w)) && \
     (BN_mod(t, r, m, ctx) && (swap_tmp = r, r = t, t = swap_tmp, 1)))
// 行5755-5758

#define BN_TO_MONTGOMERY_WORD(r, w, mont) \
    (BN_set_word(r, (w)) && BN_to_montgomery(r, r, (mont), ctx))
// 行5769-5770
```

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_get_flags(p, BN_FLG_CONSTTIME)` | 1100 | 5772 | 非0→BNerr, return 0 |
| `BN_get_flags(m, BN_FLG_CONSTTIME)` | 1100 | 5773 | 同上 |
| `BN_is_odd(m)` | 1049 | 5782 | 非→BNerr, return 0 |
| `BN_num_bits(p)` | 168 | 5790 | |
| `BN_is_one(m)` | 1039 | 5794 | 真→`BN_zero(rr)` |
| `BN_one(rr)` | 宏 | 5798 | |
| `BN_zero(rr)` | 宏 | 5804 | a==0时 |
| `BN_CTX_start(ctx)` | 2453 | 5809 | |
| `BN_CTX_get(ctx)` | 2482 | 5810-5812 | NULL→goto err |
| `BN_MONT_CTX_new()` | 2065 | 5820 | NULL→goto err |
| `BN_MONT_CTX_set(mont, m, ctx)` | 2101 | 5824 | 0→goto err |
| `BN_is_bit_set(p, b)` | 824 | 5859 | |
| `BN_mod_mul_montgomery(r, r, r, mont, ctx)` | 1863 | 5854 | 0→goto err |
| `BN_from_montgomery(rr, r, mont, ctx)` | 2011 | 5897 | 0→goto err |
| `BN_one(rr)` | 宏 | 5894 | |

**关键变量/循环：**
- `w = a`（初始化为底数，行5831）
- `r_is_one`：指示累积器是否为1（行5828）
- **主循环：** `for (b = bits - 2; b >= 0; b--)`（行5833-5878）
- 每轮先平方w（行5835），若指数位设则乘a（行5859）
- 溢出检查：`(next_w / w) != w`（行5837）

**异常路径：**
- 常数时间标志 → BNerr, return 0（行5772-5777）
- 偶数模 → BNerr, return 0（行5782-5785）
- 任何内存/计算失败 → goto err

---

### 40. `BN_mod_exp_simple`（行5913-6043）

**入口签名：** `int BN_mod_exp_simple(BIGNUM *r, const BIGNUM *a, const BIGNUM *p, const BIGNUM *m, BN_CTX *ctx)` — 简单版幂模（window方法），回退方案

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_get_flags` | 1100 | 5922-5924 | 非0→BNerr, return 0 |
| `BN_num_bits(p)` | 168 | 5930 | |
| `BN_is_one(m)` | 1039 | 5934 | 真→`BN_zero(r)`, ret=1 |
| `BN_one(r)` | 宏 | 5938 | |
| `BN_CTX_start(ctx)` | 2453 | 5943 | |
| `BN_CTX_get(ctx)` | 2482 | 5944-5945 | NULL→goto err |
| `BN_nnmod(val[0], a, m, ctx)` | 3651 | 5950 | 0→goto err |
| `BN_is_zero(val[0])` | 1034 | 5953 | 真→`BN_zero(r)`, ret=1, goto err |
| `BN_window_bits_for_exponent_size(bits)` | 宏, `bn.h:330` | 5959 | |
| `BN_mod_mul(d, val[0], val[0], m, ctx)` | 3718 | 5962 | 0→goto err |
| `BN_mod_mul(val[i], val[i-1], d, m, ctx)` | 3718 | 5970 | 0→goto err |
| `BN_one(r)` | 宏 | 5980 | 0→goto err |
| `BN_is_bit_set(p, wstart)` | 824 | 5984 | |
| `BN_mod_mul(r, r, r, m, ctx)` | 3718 | 5986/6021/6026 | 0→goto err |
| `BN_mod_mul(r, r, val[wvalue>>1], m, ctx)` | 3718 | 6026 | 0→goto err |
| `BN_CTX_end(ctx)` | 2465 | 6040 | |

**关键变量/循环：**
- 与`BN_mod_exp_recp`相同的滑动窗口结构，使用`BN_mod_mul`而非reciprocal
- 窗口大小由`BN_window_bits_for_exponent_size`宏决定

**异常路径：**
- 常数时间标志 → BNerr, return 0（行5922-5928）
- 任何`BN_CTX_get`/`BN_mod_mul`失败 → goto err

---

### 41. `bn_mul_normal`（行6045-6092）

**入口签名：** `void bn_mul_normal(BN_ULONG *r, BN_ULONG *a, int na, BN_ULONG *b, int nb)` — 普通乘法（学校方法）

**调用链：**

| 被调函数 | 定义点 | 行 |
|---|---|---|
| `bn_mul_words(r, a, na, 0)` | 1279 | 6063 |
| `bn_mul_words(r, a, na, b[0])` | 1279 | 6066 |
| `bn_mul_add_words(&(r[1]), a, na, b[1])` | 1240 | 6072/6077/6082/6087 |

**关键逻辑：**
- 若`na < nb`则交换a/b确保na>=nb（行6049-6058）
- **主循环：** `for (;;)`（行6068-6091）循环展开，每轮处理4个字
- `rr = &(r[na])`（行6060）

---

### 42. `BN_mul`（行6096-6226）

**入口签名：** `int BN_mul(BIGNUM *r, const BIGNUM *a, const BIGNUM *b, BN_CTX *ctx)` — 大数乘法（含Karatsuba/Comba调度）

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_zero(r)` | 宏 | 6115 | al==0||bl==0 |
| `BN_CTX_start(ctx)` | 2453 | 6120 | |
| `BN_CTX_get(ctx)` | 2482 | 6123 | NULL→goto err |
| `bn_wexpand(rr, 8/16/top/k*4/k*2)` | 1130 | 6138/6149/6182/6185/6191/6194/6207 | NULL→goto err |
| `bn_mul_comba8(rr->d, a->d, b->d)` | 1704 | 6153 | `BN_MUL_COMBA`条件8字 |
| `bn_mul_comba4(rr->d, a->d, b->d)` | 1600 | 6142 | `BN_MUL_COMBA`条件4字 |
| `bn_mul_part_recursive(rr->d, ...)` | 外部 | 6188 | `BN_RECURSION`条件 |
| `bn_mul_recursive(rr->d, ...)` | 外部 | 6197 | `BN_RECURSION`条件 |
| `bn_mul_normal(rr->d, a->d, al, b->d, bl)` | 6045 | 6211 | 默认路径 |
| `BN_copy(r, rr)` | 402 | 6218 | NULL→goto err |
| `bn_correct_top(rr)` | 1135 | 6216 | |
| `BN_CTX_end(ctx)` | 2465 | 6224 | |

**条件编译调度（行6132-6214）：**
```
#ifdef BN_MUL_COMBA
  if (al == bl == 8) → bn_mul_comba8    (行6148-6155)
#endif
#ifdef BN_RECURSION
  if (al>=BN_MULL_SIZE_NORMAL && bl>=BN_MULL_SIZE_NORMAL && |al-bl|<=1)
    j = 1 << (BN_num_bits_word(max)-1)
    if (al>j || bl>j) → bn_mul_part_recursive  (行6188)
    else              → bn_mul_recursive        (行6197)
#endif
  默认 → bn_mul_normal                         (行6211)
```

**关键变量：**
- `al = a->top`, `bl = b->top`, `top = al + bl`（行6111-6119）
- `t`: 递归乘法临时缓冲区（行6105, 6176）

**异常路径：**
- `al == 0 || bl == 0` → `BN_zero(r)`, return 1（行6114-6117）
- 任何`bn_wexpand`/`BN_CTX_get`失败 → goto err

---

### 43. `BN_kronecker`（行6232-6368）

**入口签名：** `int BN_kronecker(const BIGNUM *a, const BIGNUM *b, BN_CTX *ctx)` — Kronecker符号（Jacobi符号推广）

**算法：** Henri Cohen, "A Course in Computational Algebraic Number Theory" 算法1.4.10

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_CTX_start(ctx)` | 2453 | 6248 | |
| `BN_CTX_get(ctx)` | 2482 | 6249-6250 | NULL→goto end |
| `BN_copy(A, a)` | 402 | 6255 | 0→goto end |
| `BN_copy(B, b)` | 402 | 6260 | 0→goto end |
| `BN_is_zero(B)` | 1034 | 6273 | 真→`ret = BN_abs_is_word(A,1)`, goto end |
| `BN_abs_is_word(A, 1)` | 1029 | 6274 | 返回1/0 |
| `BN_is_odd(A)` | 1049 | 6280 | |
| `BN_is_odd(B)` | 1049 | 6280 | 两者都非奇→ret=0 |
| `BN_is_bit_set(B, i)` | 824 | 6288 | 找最低设定位 |
| `BN_rshift(B, B, i)` | 3589 | 6291 | 0→goto end |
| `BN_lsw(A)` | 宏, `bn.h:6229` | 6300 | 最低字 |
| `BN_is_zero(A)` | 1034 | 6322 | |
| `BN_is_one(B)` | 1039 | 6323 | |
| `BN_is_bit_set(A, i)` | 824 | 6330 | 找A中最低设定位 |
| `BN_rshift(A, A, i)` | 3589 | 6333 | 0→goto end |
| `BN_nnmod(B, B, A, ctx)` | 3651 | 6350 | 0→goto end |
| `BN_CTX_end(ctx)` | 2465 | 6362 | |

**关键变量/循环：**
- `static const int tab[8] = {0,1,0,-1,0,-1,0,1}`（行6245）
- **主循环：** `while (1)`（行6318-6359）
- 中间变量：`A, B, tmp` 交换模式（行6355-6358）

**异常路径：**
- `BN_CTX_get`失败 → ret=-2（行6252-6253）
- 任何`BN_copy`/`BN_rshift`/`BN_nnmod`失败 → err=1, ret=-2

---

### 44. `randombyte`（行6370-6393）— static

**签名：** `static UCHAR randombyte(void)` — 基于线性反馈移位寄存器的8位随机数生成

**依赖：**
- `LFSR_MASK` 定义于 `mlme.h:75` → `0x80000057`
- `NdisGetSystemUpTime` — NDIS API

**关键变量：**
- `static ULONG ShiftReg`（行6374）
- **循环：** `for (i = 0; i < 8; i++)`（行6380-6390）
- LFSR逻辑（行6381-6386）：
  - 若最低位=1：`ShiftReg = ((ShiftReg ^ LFSR_MASK) >> 1) | 0x80000000`
  - 否则：`ShiftReg = ShiftReg >> 1`
- 初始种子：若`ShiftReg == 0`从`NdisGetSystemUpTime`获取（行6377-6378）

---

### 45. `bnrand`（行6395-6475）— static

**签名：** `static int bnrand(int pseudorand, BIGNUM *rnd, int bits, int top, int bottom)` — 伪随机数生成

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_zero(rnd)` | 宏 | 6406 | bits==0 |
| `BNerr(BN_F_BNRAND, BN_R_BITS_TOO_SMALL)` | 宏→空 | 6419/6473 | goto err/toosmall |
| `os_alloc_mem(NULL, (UCHAR**)&buf, bytes)` | MTK API | 6416 | NULL→goto err |
| `NdisGetSystemUpTime(&tim)` | NDIS API | 6424 | 获取时间种子 |
| `randombyte()` | 6370 | 6427 | 逐字节填充 |
| `BN_bin2bn(buf, bytes, rnd)` | 523 | 6464 | NULL→goto err |

**关键变量/逻辑：**
- `pseudorand == 2`（行6429-6446）：测试模式，生成边界模式（全0/全1/重复）
- `top`参数（行6448-6456）：设置最高有效位
- `bottom`参数（行6461-6462）：设置最低位（奇数）

**异常路径：**
- `bits == 0`且非标准top/bottom → `goto toosmall`（行6402-6404）
- `bits < 0 || (bits==1 && top>0)` → `goto toosmall`（行6410-6411）
- `os_alloc_mem`失败 → BNerr, goto err

---

### 46. `bn_rand_range`（行6478-6531）— static

**签名：** `static int bn_rand_range(int pseudo, BIGNUM *r, const BIGNUM *range)` — 生成[0, range)范围内的随机数

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_num_bits(range)` | 168 | 6487 | 获取范围位数 |
| `BN_is_bit_set(range, n-2)` | 824 | 6493 | 判断范围形状 |
| `BN_is_bit_set(range, n-3)` | 824 | 6493 | 同上 |
| `BN_zero(r)` | 宏 | 6492 | n==1 |
| `BN_cmp(r, range)` | 727 | 6507 | ≥0→`BN_sub(r, r, range)` |
| `BN_sub(r, r, range)` | 3990 | 6508/6511 | 0→return 0 |
| `BN_pseudo_rand(r, n, -1, 0)` | 6539 | | 伪随机调用 |
| `BN_rand(r, n, -1, 0)` | 6534 | 6480 | 真随机调用 |

**函数指针（行6480）：**
```c
int (*bn_rand)(BIGNUM *, int, int, int) = pseudo ? BN_pseudo_rand : BN_rand;
```

**关键变量/循环：**
- `count = 100`：重试上限（行6482）
- **拒绝采样循环**（行6498-6517/6519-6526）：
  - 若range为`100..._2`形：生成n+1位，最多减3次（行6498-6517）
  - 否则：生成n位，直接比较（行6519-6526）

**异常路径：**
- `range->neg || BN_is_zero(range)` → return 0（行6484-6485）
- `--count == 0` → return 0（行6515-6516/6524-6525）
- `bn_rand`失败 → return 0

---

### 47. `BN_rand`（行6533-6536）

**入口签名：** `int BN_rand(BIGNUM *rnd, int bits, int top, int bottom)` — 真随机（伪随机实现，无硬件TRNG）
**实现：** 调用`bnrand(0, rnd, bits, top, bottom)`

---

### 48. `BN_pseudo_rand`（行6538-6541）

**入口签名：** `int BN_pseudo_rand(BIGNUM *rnd, int bits, int top, int bottom)` — 伪随机
**实现：** 调用`bnrand(1, rnd, bits, top, bottom)`

---

### 49. `BN_bntest_rand`（行6543-6546）

**入口签名：** `int BN_bntest_rand(BIGNUM *rnd, int bits, int top, int bottom)` — 测试用随机
**实现：** 调用`bnrand(2, rnd, bits, top, bottom)` — 生成易触发Bug的模式

---

### 50. `BN_rand_range`（行6548-6551）

**入口签名：** `int BN_rand_range(BIGNUM *r, const BIGNUM *range)` — 范围随机
**实现：** 调用`bn_rand_range(0, r, range)`（pseudo=0）

---

### 51. `BN_mod_sqrt`（行6553-6940）

**入口签名：** `BIGNUM *BN_mod_sqrt(BIGNUM *in, const BIGNUM *a, const BIGNUM *p, BN_CTX *ctx)` — 模平方根

**算法：** Tonelli/Shanks (Henri Cohen 算法1.5.1)，要求p为奇素数

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_is_odd(p)` | 1049 | 6566 | 非奇数且非2→BNerr, return NULL |
| `BN_abs_is_word(p, 1)` | 1029 | 6566 | 真→BNerr, return NULL |
| `BN_abs_is_word(p, 2)` | 1029 | 6567 | p==2→`BN_set_word(ret, a&1)` |
| `BN_is_bit_set(a, 0)` | 824 | 6574 | |
| `BN_set_word(ret, ...)` | 509 | 6574 | NULL→return NULL |
| `BN_new()` | 233 | 6569 | NULL→goto end |
| `BN_is_zero(a)` | 1034 | 6589 | a==0→`BN_set_word(ret, 0)` |
| `BN_is_one(a)` | 1039 | 6589 | a==1→`BN_set_word(ret, 1)` |
| `BN_CTX_start(ctx)` | 2453 | 6607 | |
| `BN_CTX_get(ctx)` | 2482 | 6608-6613 | NULL→goto end |
| `BN_nnmod(A, a, p, ctx)` | 3651 | 6625 | 0→goto end |
| `BN_is_bit_set(p, e)` | 824 | 6631 | 找p中最低设定位 |

**分支1: `e == 1`（行6636-6658）——简单路径**
| `BN_rshift(q, p, 2)` | 3589 | 6645 | 0→goto end |
| `BN_add_word(q, 1)` | 4142 | 6650 | 0→goto end |
| `BN_mod_exp(ret, A, q, p, ctx)` | 4662 | 6653 | 0→goto end |

**分支2: `e == 2`（行6660-6724）——Atkin方法**
| `BN_mod_lshift1_quick(t, A, p)` | 3772 | 6689 | 0→goto end |
| `BN_rshift(q, p, 3)` | 3589 | 6693 | 0→goto end |
| `BN_mod_exp(b, t, q, p, ctx)` | 4662 | 6698 | 0→goto end |
| `BN_mod_sqr(y, b, p, ctx)` | 3750 | 6702 | 0→goto end |
| `BN_mod_mul(t, t, y, p, ctx)` | 3718 | 6706 | 0→goto end |
| `BN_sub_word(t, 1)` | 4185 | 6709 | 0→goto end |
| `BN_mod_mul(x, A, b, p, ctx)` | 3718 | 6713 | 0→goto end |
| `BN_mod_mul(x, x, t, p, ctx)` | 3718 | 6716 | 0→goto end |
| `BN_copy(ret, x)` | 402 | 6719 | 0→goto end |

**分支3: `e > 2`（行6726-6910）——Tonelli/Shanks完整算法**
| `BN_copy(q, p)` | 402 | 6730 | 0→goto end |
| `BN_set_word(y, i)` | 509 | 6742 | 0→goto end |
| `BN_pseudo_rand(y, BN_num_bits(p), 0, 0)` | 6539 | 6745 | 0→goto end |
| `BN_ucmp(y, p)` | 702 | 6748 | |
| `BN_kronecker(y, q, ctx)` | 6232 | 6759 | < -1→goto end |
| `BN_rshift(q, q, e)` | 3589 | 6782 | 0→goto end |
| `BN_mod_exp(y, y, q, p, ctx)` | 4662 | 6789 | 0→goto end |
| `BN_is_one(y)` | 1039 | 6792 | 真→BNerr, goto end |
| `BN_rshift1(t, q)` | 3502 | 6817 | 0→goto end |
| `BN_is_zero(t)` | 1034 | 6821 | 真→特殊处理 |
| `BN_mod_exp(x, A, t, p, ctx)` | 4662 | 6833 | 0→goto end |
| `BN_is_zero(x)` | 1034 | 6836 | 真→特殊处理 |
| `BN_mod_sqr(b, x, p, ctx)` | 3750 | 6845 | 0→goto end |
| `BN_mod_mul(b, b, A, p, ctx)` | 3718 | 6848 | 0→goto end |
| `BN_mod_mul(x, x, A, p, ctx)` | 3718 | 6852 | 0→goto end |

**主循环（行6855-6910）：**
| `BN_is_one(b)` | 1034 | 6865 | 真→copy x到ret, goto vrfy |
| `BN_mod_sqr(t, b, p, ctx)` | 3750 | 6876 | 0→goto end |
| `BN_is_one(t)` | 1039 | 6879 | 找最小i |
| `BN_mod_mul(t, t, t, p, ctx)` | 3718 | 6887 | 0→goto end |
| `BN_copy(t, y)` | 402 | 6892 | 0→goto end |
| `BN_mod_sqr(t, t, p, ctx)` | 3750 | 6896 | 0→goto end |
| `BN_mod_mul(y, t, t, p, ctx)` | 3718 | 6900 | 0→goto end |
| `BN_mod_mul(x, x, t, p, ctx)` | 3718 | 6903 | 0→goto end |
| `BN_mod_mul(b, b, y, p, ctx)` | 3718 | 6906 | 0→goto end |

**验证（行6912-6926）：**
| `BN_mod_sqr(x, ret, p, ctx)` | 3750 | 6919 | err=1 |
| `BN_cmp(x, A)` | 727 | 6922 | 不等→BNerr, err=1 |

**清理（行6928-6939）：**
| `BN_clear_free(ret)` | 186 | 6932 | err时 |
| `BN_CTX_end(ctx)` | 2465 | 6937 | |

**关键变量：**
- `e`：p-1中因子2的指数（行6629）
- `q`：满足 `p-1 = 2^e * q`（行6634/6782）
- `y`：非平方生成元（行6736-6769）
- **循环`while (1)`**（行6855-6910）：逐步降低e

**异常路径：**
- `p`不是素数或过小 → BNerr, return NULL（行6566-6587）
- 非平方输入 → BNerr, return NULL（行6883-6885, 6923-6925）
- 找不到非平方元素（82轮后）→ BNerr, return NULL（行6771-6779）
- 任何BN操作失败 → goto end

---

### 52. `BN_bn2hex`（行6944-6975）

**入口签名：** `char *BN_bn2hex(const BIGNUM *a)` — BIGNUM转十六进制字符串

**调用链：**

| 被调函数 | 定义点 | 行 | 返回值处理 |
|---|---|---|---|
| `BN_is_zero(a)` | 1034 | 6950 | 真→return NULL |
| `os_alloc_mem(NULL, (UCHAR**)&buf, ...)` | MTK API | 6953 | NULL→goto err |

**关键变量：**
- 缓冲区大小：`a->top * BN_BYTES * 2 + 2`（行6953）
- **双层循环：** `for (i = a->top - 1; i >= 0; i--)` + `for (j = BN_BITS2 - 8; j >= 0; j -= 8)`（行6961-6971）

---

## 关键数据结构定义

### `BIGNUM`（`bn.h:131-138`）
```c
struct bignum_st {
    BN_ULONG *d;    // BN_BITS2位chunk数组指针
    int top;        // 最后使用的索引+1
    int dmax;       // d数组大小
    int neg;        // 1=负数
    int flags;      // BN_FLG_* 标志
};
```

### `BN_MONT_CTX`（`bn.h:141-148`）
```c
struct bn_mont_ctx_st {
    int ri;               // R的位数
    BIGNUM RR;            // Montgomery转换常数
    BIGNUM N;             // 模数
    BIGNUM Ni;            // R*(1/R mod N) - N*Ni = 1
    BN_ULONG n0[2];       // Ni的最低字
    int flags;
};
```

### `BN_RECP_CTX`（`bn.h:154-160`）
```c
struct bn_recp_ctx_st {
    BIGNUM N;             // 除数
    BIGNUM Nr;            // 倒数
    int num_bits;
    int shift;
    int flags;
};
```

### `BN_CTX`（`bn.h:208-221`）
```c
struct bignum_ctx {
    BN_POOL pool;         // BIGNUM池
    BN_STACK stack;       // 栈帧
    unsigned int used;    // 已分配数
    int err_stack;
    int too_many;
    int flags;
};
```

---

## 内存管理链

### 分配路径
```
BN_new() → os_alloc_mem → bn_init
BN_CTX_new() → os_alloc_mem → 初始化pool+stack
BN_CTX_get() → BN_POOL_get → 从pool获取预分配BIGNUM
bn_wexpand() → bn_expand_internal() → os_alloc_mem / os_realloc_mem
BN_MONT_CTX_new() → os_alloc_mem
```

### 释放路径
```
BN_free() → bn_free_d → os_free_mem
BN_clear_free() → memset → BN_free
BN_CTX_free() → BN_POOL_finish → BN_STACK_finish → os_free_mem
BN_CTX_start()/end() → 栈帧push/pop
BN_MONT_CTX_free() → BN_free内部BIGNUM → os_free_mem
```

---

## 关键常量定义

| 常量名 | 定义点 | 值 |
|---|---|---|
| `BN_BITS2` | `bn.h:242` | `BN_BYTES * 8 = 32` |
| `BN_BYTES` | `bn.h:233` | `4` |
| `BN_MASK2` | `bn.h:234` | `~((BN_ULONG)0)` = `0xFFFFFFFF` |
| `BN_TBIT` | `bn.h:244` | `((ULONG)1 << (BN_BITS2-1))` = `0x80000000UL` |
| `BN_MASK2l` | `bn.h:235` | `0xffff` |
| `BN_MASK2h1` | `bn.h:236` | `0xffff8000L` |
| `BN_MASK2h` | `bn.h:237` | `0xffff0000L` |
| `BN_BITS4` | `bn.h:238` | `16` |
| `BN_FLG_CONSTTIME` | `bn.h:255` | `0x04` |
| `BN_FLG_STATIC_DATA` | `bn.h:247` | `0x02` |
| `LFSR_MASK` | `mlme.h:75` | `0x80000057` |
| `TABLESIZE` | `bn_lib.c:4602` | `32` |
| `MOD_EXP_CTIME_MIN_CACHE_LINE_WIDTH` | `bn.h:340` | `64` |

---

## 函数返回边界汇总

| 函数 | 行 | 正常返回 | 异常返回 | 模块衔接 |
|---|---|---|---|---|
| `BN_lshift1` | 3464-3500 | return 1 (3499) | return 0 (3475/3480) | 纯算术 |
| `BN_rshift1` | 3502-3545 | return 1 (3544) | return 0 (3520) | 纯算术 |
| `BN_lshift` | 3547-3587 | return 1 (3586) | return 0 (3557/3563) | 纯算术 |
| `BN_rshift` | 3589-3649 | return 1 (3648) | return 0 (3599/3615) | 纯算术 |
| `BN_nnmod` | 3651-3665 | return 1 (3661) | return 0 (3658) | → `BN_mod` → `BN_div` |
| `BN_mod_add` | 3667-3674 | return `BN_nnmod` | return 0 | → `BN_add` → `BN_nnmod` |
| `BN_mod_add_quick` | 3680-3690 | return 1 | return 0 | → `BN_uadd` → `BN_usub` |
| `BN_mod_sub` | 3692-3699 | return `BN_nnmod` | return 0 | → `BN_sub` → `BN_nnmod` |
| `BN_mod_sub_quick` | 3705-3715 | return 1 | return 0 | → `BN_sub` → `BN_add` |
| `BN_mod_mul` | 3718-3748 | return ret=1 (3744) | return ret=0 (3747) | → `BN_sqr`/`BN_mul` → `BN_nnmod` |
| `BN_mod_sqr` | 3750-3757 | return `BN_mod` | return 0 | → `BN_sqr` → `BN_mod` |
| `BN_mod_lshift1` | 3759-3766 | return `BN_nnmod` | return 0 | → `BN_lshift1` → `BN_nnmod` |
| `BN_mod_lshift1_quick` | 3772-3783 | return 1/`BN_sub` | return 0 | → `BN_lshift1` → `BN_sub` |
| `BN_mod_lshift` | 3785-3807 | return ret | return 0 | → `BN_nnmod` → `BN_mod_lshift_quick` |
| `BN_mod_lshift_quick` | 3813-3856 | return 1 | return 0 | → `BN_lshift`/`BN_lshift1`/`BN_sub` |
| `BN_add` | 3859-3901 | return 1 | return 0 | → `BN_usub`/`BN_uadd` |
| `BN_uadd` | 3904-3947 | return 1 (3946) | return 0 (3924) | → `bn_add_words` |
| `BN_usub` | 3950-3988 | return 1 (3987) | return 0 (3963/3967) | → `bn_sub_words` |
| `BN_sub` | 3990-4048 | return 1 | return 0 | → `BN_uadd`/`BN_usub` |
| `BN_mod_word` | 4050-4099 | `BN_ULONG`余数 | `-1` (4060/4072) | → `BN_div_word`/`BN_dup` |
| `BN_div_word` | 4101-4140 | `BN_ULONG`余数 | `-1` (4110/4120) | → `BN_lshift`/`bn_div_words` |
| `BN_add_word` | 4142-4183 | return 1 | return 0 | → `BN_set_word`/`BN_sub_word` |
| `BN_sub_word` | 4185-4237 | return 1 | 隐含0 | → `BN_set_word`/`BN_add_word` |
| `BN_mul_word` | 4239-4262 | return 1 | return 0 | → `bn_mul_words` |
| `BN_div` | 4272-4575 | return 1 (4570) | return 0 (4290/4311/4574) | → `bn_mul_words`/`bn_sub_words`/`bn_div_words` |
| `BN_exp` | 4605-4660 | return 1 (4655) | return 0 (4659) | → `BN_sqr`/`BN_mul` |
| `BN_mod_exp` | 4662-4736 | return ret | ret=0 | 派发器 → mont/recp/simple |
| `BN_mod_exp_recp` | 4738-4886 | return 1 (4880) | return 0 (4885) | → `BN_mod_mul_reciprocal` |
| `BN_mod_exp_mont` | 4888-5091 | return 1 (5082) | return 0 (5090) | → `BN_mod_mul_montgomery`/`BN_from_montgomery` |
| `BN_mod_exp_mont_consttime` | 5214-5744 | return 1 (5731) | return 0 (5743) | → mont5/SPARC/RSAZ/MOD_EXP_CTIME |
| `BN_mod_exp_mont_word` | 5746-5910 | return 1 (5901) | return 0 (5909) | → `BN_mod_mul_montgomery` |
| `BN_mod_exp_simple` | 5913-6043 | return 1 (6038) | return 0 (6042) | → `BN_mod_mul` |
| `bn_mul_normal` | 6045-6092 | void | N/A | → `bn_mul_words`/`bn_mul_add_words` |
| `BN_mul` | 6096-6226 | return 1 (6221) | return 0 (6225) | → comba/recursive/normal |
| `BN_kronecker` | 6232-6368 | return ret | return -2 | → `BN_rshift`/`BN_nnmod` |
| `bnrand` | 6395-6475 | return 1 (6467) | return 0 (6474) | → `randombyte`/`BN_bin2bn` |
| `bn_rand_range` | 6478-6531 | return 1 (6530) | return 0 (6485/6500/6516) | → `BN_pseudo_rand`/`BN_rand`/`BN_sub`/`BN_cmp` |
| `BN_mod_sqrt` | 6553-6940 | return ret (BIGNUM*) | return NULL | → `BN_mod_exp`/`BN_mod_mul`/`BN_mod_sqr`... |
| `BN_bn2hex` | 6944-6975 | return buf | return NULL (6951/6974) | → `os_alloc_mem` |

---

## 循环、锁、内存说明

### 关键循环

| 函数 | 行 | 循环类型 | 迭代变量 | 复杂度 |
|---|---|---|---|---|
| `BN_lshift1` | 3487 | `for` | `i=0..a->top-1` | O(n) |
| `BN_rshift1` | 3532 | `while` | `i`递减 | O(n) |
| `BN_lshift` | 3573/3576 | `for` | `i=a->top-1..0` | O(n) |
| `BN_rshift` | 3629/3634 | `for` | `i=j..0` | O(n) |
| `BN_uadd` | 3934 | `while` | `dif`递减 | O(n) |
| `BN_usub` | 3976 | `while` | `dif`递减 | O(n) |
| `BN_mod_word` | 4083 | `for` | `i=a->top-1..0` | O(n) |
| `BN_div_word` | 4122 | `for` | `i=a->top-1..0` | O(n) |
| `BN_add_word` | 4168 | `for` | `i=0..a->top-1` | O(n) |
| `BN_sub_word` | 4221 | `for(;;)` | 隐含 | O(n) |
| `BN_div`主循环 | 4433 | `for` | `i=0..loop-2` | O(n^2) |
| `BN_div`商调整 | 4466/4501 | `for(;;)` | 至多几次 | O(1) |
| `BN_exp` | 4642 | `for` | `i=1..bits-1` | O(bits) |
| `BN_mod_exp_mont` | 5008 | `for(;;)` | 滑动窗口 | O(bits/window) |
| `BN_mod_exp_mont_consttime`扫描 | 5614/5627/5691 | `while` | `bits>=0` | O(bits) |
| `BN_mod_exp_mont_word` | 5833 | `for` | `b=bits-2..0` | O(bits) |
| `bn_mul_normal` | 6068 | `for(;;)` | `nb`递减 | O(n*m) |
| `BN_mod_sqrt`主循环 | 6855 | `while(1)` | 至多e次 | O(e) |

### 锁

本文件**无显式锁**。所有锁机制预期由调用者提供。BN_CTX 被注释为线程不安全（`bn_recp_ctx_st: "It cannot be shared between threads"`）。

### 内存分配

所有动态内存分配通过 `os_alloc_mem`/`os_free_mem`（MTK NDIS封装）。
敏感数据（幂模的powerbuf、密钥材料）在释放前通过 `memset(..., 0, ...)` 清空。

---

## 汇总表（末尾8项）

| # | 函数名 | 行号 | 类别 | 入口→出口 | 关键子调用 | 异常路径 |
|---|---|---|---|---|---|---|
| 1 | `BN_mod_exp` | 4662-4736 | 幂模分派 | r=a^p mod m | 分派到mont/recp/simple | 偶数模→recp/simple；奇数→mont |
| 2 | `BN_mod_exp_mont` | 4888-5091 | Montgomery幂模 | rr=a^p mod m | `BN_mod_mul_montgomery`, `BN_from_montgomery` | 偶数模→BNerr；常数时间标志→mont_consttime |
| 3 | `BN_mod_exp_mont_consttime` | 5214-5744 | 常数时间Montgomery | rr=a^p mod m | RSAZ/SPARC/mont5/MOD_EXP_CTIME 四路径 | 偶数模→BNerr；内存分配失败→goto err |
| 4 | `BN_mul` (含Karatsuba) | 6096-6226 | 大数乘法 | r=a*b | Comba8/recursive/normal三调度 | 零操作数→BN_zero；内存失败→goto err |
| 5 | `BN_div` | 4272-4575 | 大数除法 | dv=num/divisor, rm=rem | `bn_mul_words`, `bn_sub_words`, `bn_div_words` | 除零/初始化为零→BNerr；失败→goto err |
| 6 | `bnrand` → `BN_rand`/`BN_pseudo_rand` | 6395-6546 | 随机数生成 | rnd←随机bits | `randombyte`(LFSR), `BN_bin2bn` | bits太小→toosmall；内存→goto err |
| 7 | `BN_mod_sqrt` | 6553-6940 | Tonelli/Shanks模平方根 | ret^2≡a (mod p) | `BN_mod_exp`, `BN_mod_mul`, `BN_mod_sqr`, `BN_kronecker` | p非素数→NULL；非平方→NULL；至多82轮 |
| 8 | `BN_kronecker` | 6232-6368 | Kronecker符号 | ret=Kronecker(a,b) | `BN_rshift`, `BN_nnmod` | 格式错误→return -2 |

---

## 外部函数引用（非本文件定义）

| 函数 | 作用 | 可能定义位置 |
|---|---|---|
| `bn_mul_recursive` | Karatsuba递归乘法 | 外部 .c 文件（如 bn_mul.c） |
| `bn_mul_part_recursive` | Karatsuba部分递归 | 同上 |
| `os_alloc_mem` | MTK内存分配 | MTK NDIS API |
| `os_free_mem` | MTK内存释放 | MTK NDIS API |
| `NdisGetSystemUpTime` | 获取系统时间 | NDIS API / mtk驱动 |
| `rsaz_avx2_eligible` | RSAZ优化检查 | rsaz_exp.c |
| `RSAZ_1024_mod_exp_avx2` | RSAZ 1024位加速 | rsaz_exp.c |
| `RSAZ_512_mod_exp` | RSAZ 512位加速 | rsaz_exp.c |
| `BN_dup` | BIGNUM深拷贝 | 同文件（未见定义，可能在段1） |

---

*追溯完成。总函数覆盖：3463-6978行，52个函数全链追溯。*
