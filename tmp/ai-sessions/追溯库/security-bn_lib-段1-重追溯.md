# 全链追溯报告：bn_lib.c 段1（第1-3462行）
## BIGNUM 基础层：内存管理、词算术原语、Comba乘/平方、Montgomery模约简、倒数加速除法、递归Karatsuba平方、模逆运算

> 编译条件：`#ifndef RT_CFG80211_SUPPORT` + `#ifdef DOT11_SAE_OPENSSL_BN`
> 硬件：32位 BN_ULONG (UINT32)，BN_BITS2=32
> 输出路径：`tmp/ai-sessions/追溯库/20260711v2/security-bn_lib-段1-重追溯.md`

---

## 前置知识：核心类型与宏定义（bn.h）

所有类型定义见 `include/common/security/bn.h`：

| 符号 | 定义位置 | 值/说明 |
|------|---------|--------|
| `BN_ULONG` | bn.h:129 | `UINT32`（32位无符号） |
| `BIGNUM` | bn.h:131-138 | `d`(数据指针), `top`(最高有效字索引+1), `dmax`(分配容量), `neg`(符号), `flags`(标志) |
| `BN_MONT_CTX` | bn.h:141-148 | `ri`(R位数), `RR`(R^2 mod N), `N`(模数), `Ni`(R*Ri-1/N), `n0[2]`(Ni低字) |
| `BN_RECP_CTX` | bn.h:154-160 | `N`(除数), `Nr`(倒数), `num_bits`, `shift`(移位), `flags` |
| `BN_CTX` | bn.h:208-221 | `pool`(BN_POOL), `stack`(BN_STACK), `used`(使用计数), `err_stack`(错误栈深度), `too_many`(限制标志), `flags` |
| `BN_BITS2` | bn.h:242 | `32` (BN_BYTES=4, *8) |
| `BN_MASK2` | bn.h:234 | `0xFFFFFFFF` (~(BN_ULONG)0) |
| `BN_FLG_MALLOCED` | bn.h:246 | `0x01` — 结构体由malloc分配 |
| `BN_FLG_STATIC_DATA` | bn.h:247 | `0x02` — d数组指向静态数据 |
| `BN_FLG_CONSTTIME` | bn.h:255 | `0x04` — 常数时间标志 |
| `BN_FLG_SECURE` | bn.h:256 | `0x08` — 安全标志 |
| `bn_check_top(a)` | bn.h:226 | 空宏（调试用，生产环境无操作） |
| `bn_pollute(a)` | bn.h:225 | 空宏 |
| `BNerr(f, r)` | bn.h:231 | 空宏（错误记录禁用） |
| `os_alloc_mem` / `os_free_mem` | 外部定义 | MTK驱动层内存分配/释放包装 |

---

## 第1节：辅助函数与基础信息（L1-L177）

### 1.1 `OPENSSL_cleanse()` — L121-L124
- **入口**：`void OPENSSL_cleanse(void *ptr, ULONG len)`
- **调用链**：`memset(ptr, 0, len)` — 标准库清零
- **语义**：安全内存擦除
- **返回值**：void
- **关键变量**：`ptr`(待擦除指针), `len`(长度)
- **调用者推测**：BN_clear_free(内存清零后调用)

### 1.2 `BN_value_one()` — L126-L131
- **入口**：`const BIGNUM *BN_value_one(void)`
- **调用链**：返回静态常量 `const_one`（d指向静态`data_one=1`, top=1, dmax=1, flags=BN_FLG_STATIC_DATA）
- **返回值**：常量BIGNUM指针，值=1
- **不使用堆分配**，静态只读
- **调用者推测**：常用于模运算中的常量1需求

### 1.3 `BN_num_bits_word()` — L133-L166
- **入口**：`int BN_num_bits_word(BN_ULONG l)`
- **调用链**：基于256条目查找表`bits[]`（L135-L152），分4个条件分支确定最高位位置
- **分支结构**：
  - `l & 0xffff0000L` → 高位16位
    - `l & 0xff000000L` → bits[l>>24] + 24
    - 否则 → bits[l>>16] + 16
  - 否则 → 低位16位
    - `l & 0xff00L` → bits[l>>8] + 8
    - 否则 → bits[l]
- **返回值**：位数（0-32），或l=0时返回bits[0]=0
- **无错误路径**，无内存/锁操作
- **被调用者**：BN_num_bits(L176), BN_div_words(L1474)

### 1.4 `BN_num_bits()` — L168-L177
- **入口**：`int BN_num_bits(const BIGNUM *a)`
- **调用链**：
  - `bn_check_top(a)` — L171（空宏）
  - `BN_is_zero(a)` 宏 — L173，展开为 `(a->top == 0)`；若零则返回0
  - L176：`(i * BN_BITS2) + BN_num_bits_word(a->d[i])` — 其中 `i = a->top - 1`
- **关键变量**：`i`(最高字索引), `a->d[i]`(最高字)
- **返回值**：总位数，BN_is_zero时返回0
- **内存操作**：无分配
- **异常路径**：a->top≤0时，BN_is_zero返回true→返回0

---

## 第2节：BIGNUM生命周期管理（L179-L261）

### 2.1 `bn_free_d()` — L179-L183 `static`
- **入口**：`static void bn_free_d(BIGNUM *a)`
- **调用链**：`os_free_mem(a->d)` — L182（MTK驱动内存释放）
- **守卫**：`if (a->d)` — L181
- **语义**：仅释放BIGNUM的`d`数组，不释放结构体自身
- **被调用者**：BN_clear_free(L199), BN_free(L217), bn_expand2(L357)

### 2.2 `BN_clear_free()` — L186-L207
- **入口**：`void BN_clear_free(BIGNUM *a)`
- **守卫**：`if (a == NULL) return;` — L190-L191
- **调用链**：
  - `bn_check_top(a)` — L193
  - `if (a->d != NULL)` — L195
    - `memset(a->d, 0, a->dmax * sizeof(a->d[0]))` — L196（清零数据）
    - `if (!BN_get_flags(a, BN_FLG_STATIC_DATA))` — L198
      - `bn_free_d(a)` — L199（释放d数组）
  - L202：`i = BN_get_flags(a, BN_FLG_MALLOCED)` — 保存标志
  - `memset(a, 0, sizeof(*a))` — L203（清零结构体）
  - `if (i) os_free_mem(a)` — L205-L206（若malloced则释放结构体）
- **关键变量**：`i`(保存MALLOCED标志)
- **返回值**：void
- **异常路径**：a==NULL→直接返回
- **调用者推测**：BN_MONT_CTX_free(L2093-2095), BN_POOL_finish(L2342)

### 2.3 `BN_free()` — L209-L224
- **入口**：`void BN_free(BIGNUM *a)`
- **守卫**：`if (a == NULL) return;` — L211-L212
- **调用链**：
  - `bn_check_top(a)` — L214
  - `if (!BN_get_flags(a, BN_FLG_STATIC_DATA))` — L216
    - `bn_free_d(a)` — L217（释放d数组）
  - `if (a->flags & BN_FLG_MALLOCED)` — L219
    - `os_free_mem(a)` — L220（释放结构体）
  - `else { a->d = NULL; }` — L222-L223（非malloced结构体只置空d指针）
- **与BN_clear_free区别**：不执行清零操作
- **异常路径**：a==NULL→直接返回

### 2.4 `bn_init()` — L226-L231
- **入口**：`void bn_init(BIGNUM *a)`
- **调用链**：`*a = nilbn` — L229，nilbn为静态零初始化BIGNUM
- **`bn_check_top(a)`** — L230
- **语义**：将BIGNUM结构体初始化为全零状态，**不分配d数组**
- **被调用者**：BN_MONT_CTX_init(L2081-2083), BN_POOL_get(L2368), BN_RECP_CTX_init(L2509-2510), BN_RECP_CTX_new(L2521-2522), BN_MONT_CTX_set(L2125)

### 2.5 `BN_new()` — L233-L249
- **入口**：`BIGNUM *BN_new(void)`
- **调用链**：
  - `os_alloc_mem(NULL, (UCHAR **)&ret, sizeof(struct bignum_st))` — L236（堆分配BIGNUM结构体）
  - `if (ret == NULL) return NULL;` — L238-L239
  - `ret->flags = BN_FLG_MALLOCED` — L241
  - `ret->top = 0; ret->dmax = 0; ret->d = NULL; ret->neg = 0;` — L243-L246
  - `bn_check_top(ret)` — L247
- **返回值**：初始化后的BIGNUM指针（值为0），失败返回NULL
- **异常路径**：os_alloc_mem失败→返回NULL
- **内存操作**：分配sizeof(BIGNUM)，d=NULL不分配
- **调用者**：BN_secure_new(L253), BN_dup(L388), BN_bin2bn(L531), BN_lebin2bn(L627), BN_mod_inverse_no_branch(L2965), int_bn_mod_inverse(L3146)

### 2.6 `BN_secure_new()` — L251-L259
- **入口**：`BIGNUM *BN_secure_new(void)`
- **调用链**：
  - ret = `BN_new()` — L253
  - `if (ret != NULL) ret->flags |= BN_FLG_SECURE` — L255-L256
- **返回值**：同BN_new，多设置SECURE标志
- **调用者**：BN_dup(L388: 当原数有BN_FLG_SECURE标志时)

---

## 第3节：BIGNUM扩容与数据操作（L263-L456）

### 3.1 `bn_expand_internal()` — L263-L333 `static`
- **入口**：`static BN_ULONG *bn_expand_internal(const BIGNUM *b, int words)`
- **变量**：`A`(新数组), `a`(保存A), `B`(旧数组), `i`(循环索引)
- **守卫与错误路径**：
  - L270：`if (words > (INT_MAX / (4 * BN_BITS2)))` — 溢出保护
    - `BNerr(...)` → 返回NULL
  - L275：`if (BN_get_flags(b, BN_FLG_STATIC_DATA))` — 禁止扩容静态数据
    - `BNerr(...)` → 返回NULL
  - L280：`os_alloc_mem(NULL, (UCHAR **)&A, sizeof(BN_ULONG)*words)` — 分配新d数组
  - L281-L283：`if (A == NULL)` → `BNerr(...)` → 返回NULL
- **主逻辑**：
  - `memset(A, 0, sizeof(BN_ULONG)*words)` — L286（清零）
  - L292：`if (B != NULL)` 旧数据复制
    - L293：4路循环展开复制（`b->top >> 2`次循环）
    - L314-L330：switch尾处理（`b->top & 3`：处理剩余1-3个字）
- **返回值**：新分配的BN_ULONG数组指针，失败返回NULL
- **循环**：L293 `for (i = b->top >> 2; i > 0; i--, A+=4, B+=4)` — 4路展开
- **被调用者**：bn_expand2(L350)

### 3.2 `bn_expand2()` — L345-L365
- **入口**：`BIGNUM *bn_expand2(BIGNUM *b, int words)`
- **调用链**：
  - `bn_check_top(b)` — L347
  - L349：`if (words > b->dmax)` — 需要扩容
    - `a = bn_expand_internal(b, words)` — L350
    - `if (!a) return NULL` — L352-L353
    - L355-L356：`if (b->d) { memset(b->d, 0,...); bn_free_d(b); }` — 清零并释放旧d
    - `b->d = a; b->dmax = words` — L360-L361
  - `bn_check_top(b)` — L364
- **返回值**：`b`（成功）或NULL（失败）
- **关键变量作用域**：`a`(新分配数组), 扩容后旧数组被释放
- **被调用者**：bn_wexpand(L1132), 间接被几乎所有写操作调用

### 3.3 `bn_expand()` — L368-L377 `static inline`
- **入口**：`static inline BIGNUM *bn_expand(BIGNUM *a, int bits)`
- **调用链**：
  - L370：溢出检查 `if (bits > (INT_MAX - BN_BITS2 + 1)) return NULL`
  - L373：`if (((bits + BN_BITS2 - 1) / BN_BITS2) <= (a)->dmax) return a` — 容量足够
  - L376：`return bn_expand2((a), (bits + BN_BITS2 - 1) / BN_BITS2)`
- **返回值**：`a`或NULL
- **调用者**：BN_set_word(L513), BN_MONT_CTX_set(L2166)

### 3.4 `bn_wexpand()` — L1130-L1132
- **入口**：`BIGNUM *bn_wexpand(BIGNUM *a, int words)`
- **调用链**：`return (words <= a->dmax) ? a : bn_expand2(a, words)`
- **语义**：按"字"扩容的便捷包装
- **被调用者极多**，是BIGNUM写入操作的通用入口。包括：BN_copy(L412), BN_bin2bn(L552), BN_lebin2bn(L649), BN_set_bit(L791), BN_mod_mul_montgomery(L1872), BN_from_montgomery_word(L1935), BN_sqr(L2736), BN_mod_mul_reciprocal间接等

### 3.5 `BN_dup()` — L380-L399
- **入口**：`BIGNUM *BN_dup(const BIGNUM *a)`
- **守卫**：`if (a == NULL) return NULL` — L384-L385
- **调用链**：
  - `bn_check_top(a)` — L387
  - L388：`t = BN_get_flags(a, BN_FLG_SECURE) ? BN_secure_new() : BN_new()`
  - L390：`if (t == NULL) return NULL`
  - L393：`if (!BN_copy(t, a)) { BN_free(t); return NULL; }`
  - `bn_check_top(t)` — L398
- **返回值**：a的深拷贝副本，失败返回NULL
- **异常路径**：a==NULL→NULL；BN_new失败→NULL；BN_copy失败→BN_free(t)后NULL
- **内存操作**：分配新BIGNUM结构体 + 通过BN_copy扩容d数组

### 3.6 `BN_copy()` — L402-L456
- **入口**：`BIGNUM *BN_copy(BIGNUM *a, const BIGNUM *b)`
- **守卫**：`if (a == b) return a` — L409-L410（自复制直接返回）
- **调用链**：
  - `bn_wexpand(a, b->top)` — L412；if NULL→return NULL
  - L418-L428：4路循环展开复制d数据（`b->top >> 2`次）
  - L431-L446：switch尾处理（剩余1-3个字）
  - L449-L450：`if (BN_get_flags(b, BN_FLG_CONSTTIME)) BN_set_flags(a, BN_FLG_CONSTTIME)` — 传播常数时间标志
  - `a->top = b->top; a->neg = b->neg` — L452-L453
  - `bn_check_top(a)` — L454
- **返回值**：`a`或NULL
- **异常路径**：bn_wexpand失败→NULL
- **被调用者极多**：BN_dup(L393), BN_from_montgomery(L2020), BN_MONT_CTX_copy(L2264-2270), BN_RECP_CTX_set(L2541), BN_div_recp(L2607), BN_mod_inverse_no_branch(L2975/2978), int_bn_mod_inverse(L3156/3159)等

### 3.7 `BN_swap()` — L458-L485
- **入口**：`void BN_swap(BIGNUM *a, BIGNUM *b)`
- **调用链**：逐字段交换 `d`, `top`, `dmax`, `neg`, `flags`
- **flags处理**：L479-L482 — `MALLOCED`和`STATIC_DATA`标志特殊交换
- **返回值**：void
- **无内存分配/释放**
- **被调用者推测**：不直接在本段被调用

---

## 第4节：清零/字操作（L487-L578）

### 4.1 `BN_clear()` — L487-L496
- **入口**：`void BN_clear(BIGNUM *a)`
- **调用链**：`bn_check_top(a)` → `memset(a->d, 0, ...)` → `a->top=0; a->neg=0`
- **守卫**：`if (a->d != NULL)` — L491
- **返回值**：void
- **不清除flags**，不释放d数组

### 4.2 `BN_get_word()` — L498-L507
- **入口**：`BN_ULONG BN_get_word(const BIGNUM *a)`
- **分支**：
  - a->top > 1 → 返回 `BN_MASK2` = 0xFFFFFFFF（溢出指示）
  - a->top == 1 → 返回 `a->d[0]`
  - a->top == 0 → 返回 0
- **返回值**：低32位值或溢出标记

### 4.3 `BN_set_word()` — L509-L521
- **入口**：`int BN_set_word(BIGNUM *a, BN_ULONG w)`
- **调用链**：
  - `bn_expand(a, (int)sizeof(BN_ULONG)*8)` — L513；if NULL→return 0
  - `a->neg = 0; a->d[0] = w; a->top = (w ? 1 : 0)` — L516-L518
  - `bn_check_top(a)` — L519
- **返回值**：1成功，0失败
- **异常路径**：bn_expand失败→0
- **宏 `BN_one(a)`** 展开为 `BN_set_word((a), 1)`（bn.h:296）
- **宏 `BN_zero(a)`** 展开为 `BN_zero_ex(a)`（bn.h:298）

### 4.4 `BN_bin2bn()` — L523-L577
- **入口**：`BIGNUM *BN_bin2bn(const unsigned char *s, int len, BIGNUM *ret)`
- **变量**：`i`(目标字索引), `m`(字节偏移), `n`(有效长度), `l`(累计值), `bn`(新分配指针)
- **调用链**：
  - L530：`if (ret == NULL) ret = bn = BN_new()`
  - L533：`if (ret == NULL) return NULL`
  - L539-L540：跳过前导零字节 `for (; len > 0 && *s == 0; s++, len--)`
  - `n = len` — L542
  - L544-L546：`if (n == 0) { ret->top = 0; return ret; }` — 全零快速路径
  - L549：`i = ((n - 1) / BN_BYTES) + 1` — 需要的字数
  - L550：`m = ((n - 1) % (BN_BYTES))` — 首字中的字节偏移
  - L552：`bn_wexpand(ret, (int)i)` — 扩容；失败→`BN_free(bn); return NULL`
  - `ret->top = i; ret->neg = 0` — L557-L558
  - L561-L569：**while循环**逐字节读取，每`BN_BYTES`字节组装一个字
  - L575：`bn_correct_top(ret)` — 修正top（清除高位零）
- **返回值**：ret指针/BIGNUM指针，失败返回NULL
- **异常路径**：BN_new失败→NULL；bn_wexpand失败→BN_free+NULL
- **循环**：L561 `while (n--)` — 遍历所有有效字节
- **调用者推测**：外部接口，将大端字节序列转为BIGNUM

---

## 第5节：BIGNUM转字节序列（L580-L700）

### 5.1 `bn2binpad()` — L580-L604 `static`
- **入口**：`static int bn2binpad(const BIGNUM *a, unsigned char *to, int tolen)`
- **调用链**：
  - `BN_num_bytes(a)` — L585 → 展开为 `(BN_num_bits(a) + 7) / 8`
  - L587：`if (tolen == -1) tolen = i`（自动长度）
  - L589：`else if (tolen < i) return -1`（缓冲区不足）
  - L593-L596：前导填充零 `memset(to, 0, tolen - i)`
  - L598-L600：**while循环**逐字节输出 `*(to++) = (unsigned char)(l >> (8 * (i % BN_BYTES))) & 0xff`
- **返回值**：实际输出字节数（tolen），失败返回-1
- **被调用者**：BN_bn2binpad(L611), BN_bn2bin(L616)

### 5.2 `BN_bn2binpad()` — L606-L612
- **入口**：`int BN_bn2binpad(const BIGNUM *a, unsigned char *to, int tolen)`
- **守卫**：`if (tolen < 0) return -1` — L608
- **调用链**：`return bn2binpad(a, to, tolen)` — L611

### 5.3 `BN_bn2bin()` — L614-L617
- **入口**：`int BN_bn2bin(const BIGNUM *a, unsigned char *to)`
- **调用链**：`return bn2binpad(a, to, -1)` — L616（tolen=-1表示自动）

### 5.4 `BN_lebin2bn()` — L619-L675
- **入口**：`BIGNUM *BN_lebin2bn(const unsigned char *s, int len, BIGNUM *ret)`
- **与BN_bin2bn区别**：输入为小端字节序
- 跳过**尾部**零 `s += len; for (; len > 0 && s[-1] == 0; s--, len--)` — L633-L637
- 其余逻辑与BN_bin2bn类似
- **异常路径**：同BN_bin2bn

### 5.5 `BN_bn2lebinpad()` — L677-L700
- **入口**：`int BN_bn2lebinpad(const BIGNUM *a, unsigned char *to, int tolen)`
- **调用链**：
  - `BN_num_bytes(a)` — L682
  - `if (tolen < i) return -1` — L684
  - L688-L689：尾部填充零 `memset(to + i, 0, tolen - i)`
  - L693-L697：**while循环**小端输出
- **返回值**：`tolen`（成功），-1（失败）

---

## 第6节：比较运算（L702-L931）

### 6.1 `BN_ucmp()` — L702-L725 — 无符号比较
- **入口**：`int BN_ucmp(const BIGNUM *a, const BIGNUM *b)`
- **调用链**：
  - `bn_check_top(a); bn_check_top(b)` — L706-L707
  - L708：`i = a->top - b->top`；`if (i != 0) return i` — 长度比较
  - L716-L722：**for循环**从最高字向最低字比较（`i = a->top - 1; i >= 0; i--`）
- **返回值**：1(a>b), -1(a<b), 0(相等)
- **被调用者**：BN_cmp, BN_div_recp(L2604/2661), int_bn_mod_inverse(L3164/3256/3302/3317), BN_mod_inverse_no_branch(L2983/3092), BN_from_montgomery(L2052)

### 6.2 `BN_cmp()` — L727-L778 — 有符号比较
- **入口**：`int BN_cmp(const BIGNUM *a, const BIGNUM *b)`
- **NULL守卫**：L733-L740 — 处理NULL指针情形
- **分支**：
  - L745-L750：符号不同，负数为小
  - 符号相同后根据`a->neg`确定gt/lt方向（L752-L758）
  - L760-L764：长度比较
  - L766-L775：**for循环**逐字比较
- **返回值**：1/0/-1

### 6.3 `bn_cmp_words()` — L874-L893
- **入口**：`int bn_cmp_words(const BN_ULONG *a, const BN_ULONG *b, int n)`
- **先比较最高字**（L878-L882），然后**for循环**从n-2向下到0
- **被调用者**：bn_cmp_part_words(L923), bn_sqr_recursive(L2881)

### 6.4 `bn_cmp_part_words()` — L904-L924
- **入口**：`int bn_cmp_part_words(const BN_ULONG *a, const BN_ULONG *b, int cl, int dl)`
- **dl<0分支**：b有额外字，检查是否非零（L909-L914）
- **dl>0分支**：a有额外字，检查是否非零（L916-L921）
- **最终调用**`bn_cmp_words(a, b, cl)` — L923

### 6.5 `BN_set_bit()` — L780-L803
- **入口**：`int BN_set_bit(BIGNUM *a, int n)`
- **守卫**：`if (n < 0) return 0`
- **调用链**：
  - `i = n / BN_BITS2; j = n % BN_BITS2` — L787-L788
  - L790：`if (a->top <= i)` — 需要扩容
    - `bn_wexpand(a, i + 1)` — L791；失败→return 0
    - **for循环**L794：`for (k = a->top; k < i + 1; k++) a->d[k] = 0` — 清零新字
    - `a->top = i + 1` — L797
  - `a->d[i] |= (((BN_ULONG)1) << j)` — L800
  - `bn_check_top(a)` — L801

### 6.6 `BN_clear_bit()` — L805-L822
- **入口**：`int BN_clear_bit(BIGNUM *a, int n)`
- **守卫**：`if (n < 0) return 0`
- **调用链**：
  - `i = n / BN_BITS2; j = n % BN_BITS2`
  - `if (a->top <= i) return 0`（无需清除）
  - `a->d[i] &= (~(((BN_ULONG)1) << j))`
  - `bn_correct_top(a)` — L820（可能降低top值）

### 6.7 `BN_is_bit_set()` — L824-L839
- **入口**：`int BN_is_bit_set(const BIGNUM *a, int n)`
- **分支**：n<0→0；a->top≤i→0
- **返回值**：位值(0/1)

### 6.8 `BN_mask_bits()` — L841-L864
- **入口**：`int BN_mask_bits(BIGNUM *a, int n)`
- **调用链**：
  - `if (n < 0) return 0`
  - `if (w >= a->top) return 0`（无需操作）
  - `a->d[w] &= ~(BN_MASK2 << b)` — L859（掩码）
  - `bn_correct_top(a)` — L862

### 6.9 `BN_set_negative()` — L866-L872
- **入口**：`void BN_set_negative(BIGNUM *a, int b)`
- **分支**：`if (b && !BN_is_zero(a)) a->neg = 1 else a->neg = 0`
- **注意**：零不允许为负

---

## 第7节：常数时间交换与安全（L933-L1104）

### 7.1 `BN_consttime_swap()` — L933-L991
- **入口**：`void BN_consttime_swap(BN_ULONG condition, BIGNUM *a, BIGNUM *b, int nwords)`
- **调用链**：
  - `bn_wcheck_size(a, nwords); bn_wcheck_size(b, nwords)` — L937-L938（空宏）
  - `ASSERT(a != b)` — L939
  - L942：`condition = ((condition - 1) >> (BN_BITS2 - 1)) - 1` — 将condition转为全1或全0掩码
  - L943-L945：条件交换`top`字段
  - L946-L951：宏 `BN_CONSTTIME_SWAP(ind)` — 条件交换单个字
  - L953-L990：**switch-case**（无break，fallthrough设计）从case 10向下展开到case 1，处理10个字的显式交换，default分支用**for循环**处理剩余字
- **关键变量**：`condition`(转换后的条件掩码), `t`(临时交换变量)
- **语义**：无分支的条件交换，防止侧信道攻击
- **循环**：L955 `for (i = 10; i < nwords; i++)` — 处理10+个字的场景
- **宏作用域**：`#undef BN_CONSTTIME_SWAP` at L990

### 7.2 `BN_security_bits()` — L995-L1021
- **入口**：`int BN_security_bits(int L, int N)`
- **条件分支**（L999-L1010）：L≥15360→256; ≥7680→192; ≥3072→128; ≥2048→112; ≥1024→80; else→0
- L1012：`if (N == -1) return secbits`
- L1015-L1020：取`min(N/2, secbits)`，若bits<80→0

### 7.3 `BN_zero_ex()` — L1023-L1027
- `a->top = 0; a->neg = 0`
- **宏**`BN_zero(a)`展开为此

### 7.4 `BN_abs_is_word()` — L1029-L1032
- `return ((a->top == 1) && (a->d[0] == w)) || ((w == 0) && (a->top == 0))`

### 7.5 `BN_is_zero()` — L1034-L1037
- `return a->top == 0`

### 7.6 `BN_is_one()` — L1039-L1042
- `return BN_abs_is_word(a, 1) && !a->neg`

### 7.7 `BN_is_word()` — L1044-L1047
- `return BN_abs_is_word(a, w) && (!w || !a->neg)`

### 7.8 `BN_is_odd()` — L1049-L1052
- `return (a->top > 0) && (a->d[0] & 1)`

### 7.9 `BN_is_negative()` — L1054-L1057
- `return (a->neg != 0)`

### 7.10 `BN_to_montgomery()` — L1059-L1063
- **入口**：`int BN_to_montgomery(BIGNUM *r, const BIGNUM *a, BN_MONT_CTX *mont, BN_CTX *ctx)`
- **调用链**：`return BN_mod_mul_montgomery(r, a, &(mont->RR), mont, ctx)` — L1062
- **数学意义**：将a转为Montgomery域：`aR mod N`

### 7.11 `BN_with_flags()` — L1065-L1074
- **入口**：`void BN_with_flags(BIGNUM *dest, const BIGNUM *b, int flags)`
- **语义**：创建b的别名（共享d指针），附加flags
- **关键**：dest的flags保留MALLOCED位，b的flags去除MALLOCED位，再附加STATIC_DATA和传入flags
- **被调用者**：BN_mod_inverse_no_branch(L2991/3023), 用于临时设置CONSTTIME标志

### 7.12 `BN_GENCB_new()` — L1076-L1085
- **入口**：`BN_GENCB *BN_GENCB_new(void)`
- **调用链**：`os_alloc_mem(NULL, (UCHAR **)&ret, sizeof(BN_GENCB))` → 失败返回NULL
- **返回值**：新分配的BN_GENCB或NULL

### 7.13 `BN_GENCB_free()` — L1087-L1093
- **入口**：`void BN_GENCB_free(BN_GENCB *cb)`
- **守卫**：`if (cb == NULL) return` → `os_free_mem(cb)`

### 7.14 `BN_set_flags()` — L1095-L1098
- `b->flags |= n`

### 7.15 `BN_get_flags()` — L1100-L1103
- `return b->flags & n`

### 7.16 `BN_GENCB_set_old()` — L1106-L1113
- 设置ver=1风格回调（cb_1 + arg）

### 7.17 `BN_GENCB_set()` — L1116-L1123
- 设置ver=2风格回调（cb_2 + arg）

### 7.18 `BN_GENCB_get_arg()` — L1125-L1128
- `return cb->arg`

---

## 第8节：bn_correct_top与内联宏（L1135-L1237）

### 8.1 `bn_correct_top()` — L1135-L1155
- **入口**：`void bn_correct_top(BIGNUM *a)`
- **变量**：`ftl`(字指针), `tmp_top`(临时top)
- **调用链**：
  - L1140：`if (tmp_top > 0)`
    - **for循环**L1141：`for (ftl = &(a->d[tmp_top]); tmp_top > 0; tmp_top--)` — 从顶向下扫描
      - `ftl--; if (*ftl != 0) break` — 找到非零字即停止
    - `a->top = tmp_top` — L1148
  - L1151：`if (a->top == 0) a->neg = 0` — 零不能为负
  - `bn_pollute(a)` — L1154（空宏）
- **语义**：移除高位零字，确保top精确
- **被调用者极多**：BN_bin2bn(L575), BN_lebin2bn(L673), BN_clear_bit(L820), BN_mask_bits(L862), BN_mod_mul_montgomery(L1878), BN_from_montgomery_word(L2004-2005), BN_MONT_CTX_set(间接), BN_sqr等

### 8.2 内联宏（L1157-L1236）— Comba基础宏

| 宏名 | 行号 | 语义 |
|------|------|------|
| `LBITS(a)` | L1157 | `(a) & BN_MASK2l` = 低16位 |
| `HBITS(a)` | L1158 | `((a)>>BN_BITS4) & BN_MASK2l` = 高16位 |
| `L2HBITS(a)` | L1159 | `((a)<<BN_BITS4) & BN_MASK2` = 低16位移至高位 |
| `mul64(l, h, bl, bh)` | L1161-L1181 | 64位乘法 `(h,l) = bl*bh`，使用16位分解法 |
| `sqr64(lo, ho, in)` | L1183-L1200 | 64位平方 `(ho,lo) = in^2` |
| `mul_add(r, a, bl, bh, c)` | L1202-L1220 | 乘加：`{l,h}=a*bl*bh; r+=l+c; c=h+carry` |
| `mul(r, a, bl, bh, c)` | L1222-L1236 | 乘法（不含加）：`{l,h}=a*bl*bh; r=l+c; c=h+carry` |

- **所有宏依赖**：`BN_MASK2`, `BN_MASK2l`, `BN_MASK2h`, `BN_BITS4`

---

## 第9节：词算术原语（L1240-L1598）

这些函数是BIGNUM的"汇编级"原语，所有上层算术操作最终分解到这些函数。

### 9.1 `bn_mul_add_words()` — L1240-L1277 `static`
- **入口**：`static BN_ULONG bn_mul_add_words(BN_ULONG *rp, const BN_ULONG *ap, int num, BN_ULONG w)`
- **签名**：`rp[i] += ap[i] * w`，返回进位
- **守卫**：`if (num <= 0) return 0` — L1245-L1246
- **调用链**：
  - `bl = LBITS(w); bh = HBITS(w)` — L1248-L1249（分解乘数为16+16位）
  - **无限循环**L1251-L1274：使用`mul_add`宏，4路展开
    - 每处理一个字`num--`，检查是否为0
    - 每4个字后`ap += 4; rp += 4`
- **返回值**：最终进位c
- **被调用者**：bn_sqr_normal(L2831), BN_from_montgomery_word(L1951)

### 9.2 `bn_mul_words()` — L1279-L1316 `static`
- **入口**：`static BN_ULONG bn_mul_words(BN_ULONG *rp, const BN_ULONG *ap, int num, BN_ULONG w)`
- **签名**：`rp[i] = ap[i] * w`，返回进位
- **调用链**：同bn_mul_add_words，使用`mul`宏而非`mul_add`
- **被调用者**：bn_sqr_normal(L2824)

### 9.3 `bn_sqr_words()` — L1318-L1347 `static`
- **入口**：`static void bn_sqr_words(BN_ULONG *r, const BN_ULONG *a, int n)`
- **签名**：`r[2*i] = a[i]^2（低32位）, r[2*i+1] = a[i]^2（高32位）`
- **调用链**：4路展开使用`sqr64`宏
- **被调用者**：bn_sqr_normal(L2837)

### 9.4 `bn_add_words()` — L1349-L1405 `static`
- **入口**：`static BN_ULONG bn_add_words(BN_ULONG *r, const BN_ULONG *a, const BN_ULONG *b, int n)`
- **签名**：`r[i] = a[i] + b[i]`，返回进位
- **实现**：4路展开，用临时变量`t`检测进位：`c = (t < c); c += (l < t)`
- **循环**：L1358-L1402无限循环，每次4字后`a+=4; b+=4; r+=4`
- **被调用者**：bn_sqr_normal(L2835/2838), bn_sqr_recursive(L2906/2908/2915), BN_from_montgomery_word(L2000)

### 9.5 `bn_sub_words()` — L1407-L1462 `static`
- **入口**：`static BN_ULONG bn_sub_words(BN_ULONG *r, const BN_ULONG *a, const BN_ULONG *b, int n)`
- **签名**：`r[i] = a[i] - b[i]`，返回借位
- **实现**：`r[0] = (t1 - t2 - c) & BN_MASK2`，借位检测：`c = (t1 < t2)`
- **被调用者**：BN_from_montgomery_word(L2000), bn_sqr_recursive(L2885/2887/2908)

### 9.6 `bn_div_words()` — L1466-L1537
- **入口**：`BN_ULONG bn_div_words(BN_ULONG h, BN_ULONG l, BN_ULONG d)`
- **签名**：返回 `(h,l) / d` 的商（64位/32位→32位商）
- **守卫**：`if (d == 0) return BN_MASK2` — L1471-L1472
- **变量**：`dh, dl`(d的高/低16位), `q`(试商), `ret`(返回值), `th, tl`(试乘积), `count=2`(两轮迭代)
- **调用链**：
  - `BN_num_bits_word(d)` — L1474
  - L1476：`i = BN_BITS2 - i`（需要移位数）
  - L1478：`if (h >= d) h -= d`（规范化）
  - L1481-L1485：左移规范化 `d <<= i; h = (h << i) | (l >> ...); l <<= i`
  - `dh = (d & BN_MASK2h) >> BN_BITS4; dl = (d & BN_MASK2l)` — L1487-L1488
  - **外层循环**L1490-L1533：两轮迭代（count=2→1→break）
    - 试商q = h/dh或BN_MASK2l — L1491-L1494
    - **内层循环**L1499-L1509：校正试商（递减q直到乘积≤h）
    - 计算余数调整
    - L1520-L1525：若h<th，加d回退
    - L1530-L1533：拼接结果 `ret = q << BN_BITS4 | q`
- **返回值**：商（32位），d=0时返回BN_MASK2
- **被调用者推测**：上层BN_div函数

---

## 第10节：Comba乘/平方展开（L1539-L1853）

### 条件编译
- L1539-L1540：`#define BN_MUL_COMBA` 和 `#define BN_SQR_COMBA` — **无条件定义**
- L1542：`#ifdef BN_MUL_COMBA` — 条件为真，编译以下所有Comba函数
- L1703：`#ifdef BN_RECURSION` — **BN_RECURSION未定义**，故bn_mul_comba4不编译
- L1743/L1853：`#endif /*BN_RECURSION*/` 和 `#endif /*!BN_MUL_COMBA*/`

### 10.1 Comba宏（L1554-L1598）

这些宏实现Comba算法的核心操作，使用3字进位累加器(c0,c1,c2)：

| 宏名 | 行号 | 语义 |
|------|------|------|
| `mul_add_c(a,b,c0,c1,c2)` | L1554-L1565 | `(c2,c1,c0) += a*b` |
| `mul_add_c2(a,b,c0,c1,c2)` | L1567-L1584 | `(c2,c1,c0) += 2*a*b` |
| `sqr_add_c(a,i,c0,c1,c2)` | L1586-L1595 | `(c2,c1,c0) += a[i]^2` |
| `sqr_add_c2(a,i,j,c0,c1,c2)` | L1597-L1598 | `(c2,c1,c0) += 2*a[i]*a[j]` |

所有宏使用内部变量 `t1, t2, bl, bh`（通过宏展开的局部变量）。

### 10.2 `bn_mul_comba8()` — L1600-L1702 `static`
- **入口**：`static void bn_mul_comba8(BN_ULONG *r, BN_ULONG *a, BN_ULONG *b)`
- **语义**：8字×8字→16字乘法，Comba半约束展开
- **实现**：16个"列"的累加，每列调用`mul_add_c`/`mul_add_c2`
- **调用链**：内部使用`mul_add_c`宏（→`mul64`宏→16位分解乘法）
- **输出**：`r[0]`到`r[15]`共16个字
- **被调用者**：上层BN_mul函数（条件编译选择）

### 10.3 `bn_mul_comba4()` — L1704-L1742 `static` [条件编译：BN_RECURSION]
- **此函数在BN_RECURSION未定义时不编译**
- 语义：4字×4字→8字乘法
- 调用链同bn_mul_comba8

### 10.4 `bn_sqr_comba8()` — L1744-L1818 `static`
- **入口**：`static void bn_sqr_comba8(BN_ULONG *r, const BN_ULONG *a)`
- **语义**：8字平方→16字，利用对称性`a[i]*a[j] + a[j]*a[i] = 2*a[i]*a[j]`
- 使用`sqr_add_c`（对角线项）和`sqr_add_c2`（交叉项）
- **被调用者**：BN_sqr(L2751, 当al==8且BN_SQR_COMBA定义时)

### 10.5 `bn_sqr_comba4()` — L1820-L1852 `static`
- **入口**：`static void bn_sqr_comba4(BN_ULONG *r, const BN_ULONG *a)`
- 语义：4字平方→8字
- **被调用者**：BN_sqr(L2744, 当al==4且BN_SQR_COMBA定义时)，bn_sqr_recursive(L2863)

---

## 第11节：Montgomery模约简（L1856-L2277）

### 条件编译
- L1856：`#define MONT_WORD` — **无条件定义**（使用基于字的算法）
- L1868：`#if defined(OPENSSL_BN_ASM_MONT) && defined(MONT_WORD)` — **ASM路径未启用**

### 11.1 `BN_mod_mul_montgomery()` — L1863-L1917
- **入口**：`int BN_mod_mul_montgomery(BIGNUM *r, const BIGNUM *a, const BIGNUM *b, BN_MONT_CTX *mont, BN_CTX *ctx)`
- **变量**：`tmp`(临时BIGNUM), `ret`(返回值)
- **调用链**：
  - **可选ASM快速路径**（L1868-L1883，OPENSSL_BN_ASM_MONT + MONT_WORD，本编译环境下不启用）
  - L1884：`BN_CTX_start(ctx)`
  - L1885：`tmp = BN_CTX_get(ctx)`
  - L1887：`if (tmp == NULL) goto err`
  - L1892-L1898：**a==b分支** → `BN_sqr(tmp, a, ctx)`；否则 → `BN_mul(tmp, a, b, ctx)`
  - **默认路径**（L1901-L1904）：`BN_from_montgomery_word(r, tmp, mont)`
    - 此路径通过MONT_WORD条件选择
  - L1914-1916：`err:` → `BN_CTX_end(ctx); return ret`
- **异常路径**：
  - BN_CTX_get失败→goto err→BN_CTX_end→return 0
  - BN_sqr/BN_mul失败→goto err→BN_CTX_end→return 0
  - BN_from_montgomery_word失败→goto err→BN_CTX_end→return 0
- **返回值**：1成功，0失败
- **关键函数**：`BN_from_montgomery_word()`, `BN_sqr()`, `BN_mul()`

### 11.2 `BN_from_montgomery_word()` — L1920-L2008 `static`（条件：MONT_WORD）
- **入口**：`static int BN_from_montgomery_word(BIGNUM *ret, BIGNUM *r, BN_MONT_CTX *mont)`
- **变量**：`n`(指向N), `ap`, `np`, `rp`(各数组指针), `n0`(Ni[0]), `v`(中间值), `carry`(进位), `nl`(N的字数), `max`(2*nl)
- **守卫**：L1928-L1931 `if (nl == 0) { ret->top = 0; return 1; }` — 零模数
- **调用链**：
  - L1935：`bn_wexpand(r, max)` — 扩容至2倍；失败→return 0
  - L1938：`r->neg ^= n->neg`
  - L1939-L1940：`np = n->d; rp = r->d`
  - L1942-L1945：清除r的高位零字 `memset(&rp[r->top], 0, ...)`；`r->top = max`
  - `n0 = mont->n0[0]` — L1948
  - **外层for循环**L1950-L1956：`for (carry = 0, i = 0; i < nl; i++, rp++)`
    - `v = bn_mul_add_words(rp, np, nl, (rp[0] * n0) & BN_MASK2)` — L1951
    - L1952-L1955：进位合并
  - L1958：`bn_wexpand(ret, nl)` — 失败→return 0
  - L1961-L1963：设置ret
  - **条件编译分支**（L1965-L2003）：
    - `#if BRANCH_FREE` — **BRANCH_FREE=0**，走else分支
    - `#else` L1999-L2001：`if (bn_sub_words(rp, ap, np, nl) - carry) memcpy(rp, ap, nl * sizeof(BN_ULONG))` — 条件借位修正
  - L2004-L2005：`bn_correct_top(r); bn_correct_top(ret)`
- **返回值**：1成功，0失败
- **内存操作**：bn_wexpand两次
- **循环**：L1950 `for (carry=0,i=0; i<nl; i++,rp++)` — Montgomery"字乘加"主循环
- **被调用者**：BN_mod_mul_montgomery(L1903), BN_from_montgomery(L2021)

### 11.3 `BN_from_montgomery()` — L2011-L2063
- **入口**：`int BN_from_montgomery(BIGNUM *ret, const BIGNUM *a, BN_MONT_CTX *mont, BN_CTX *ctx)`
- **条件编译分支**：
  - **MONT_WORD路径**（L2015-L2023）：
    - `BN_CTX_start(ctx)` → `t = BN_CTX_get(ctx)` → `BN_copy(t, a)` → `BN_from_montgomery_word(ret, t, mont)`
  - **非MONT_WORD路径**（L2024-L2061）：使用标准模约简算法（bignum版本）
    - `BN_mask_bits(t1, mont->ri)` → `BN_mul(t2, t1, &mont->Ni, ctx)` → `BN_mask_bits(t2, mont->ri)` → `BN_mul(t1, t2, &mont->N, ctx)` → `BN_add(t2, a, t1)` → `BN_rshift(ret, t2, mont->ri)` → `BN_ucmp`+`BN_usub`修正
- **返回值**：1成功，0失败
- **在本段不被调用**（MONT_WORD路径使用BN_from_montgomery_word）

### 11.4 `BN_MONT_CTX_new()` — L2065-L2076
- **入口**：`BN_MONT_CTX *BN_MONT_CTX_new(void)`
- **调用链**：
  - `os_alloc_mem(NULL, (UCHAR **)&ret, sizeof(BN_MONT_CTX))` — L2068
  - `if (ret == NULL) return NULL` — L2070-L2071
  - `BN_MONT_CTX_init(ret)` — L2073
  - `ret->flags = BN_FLG_MALLOCED` — L2074
- **返回值**：新BN_MONT_CTX或NULL

### 11.5 `BN_MONT_CTX_init()` — L2078-L2086
- **入口**：`void BN_MONT_CTX_init(BN_MONT_CTX *ctx)`
- **调用链**：`bn_init(&(ctx->RR))`, `bn_init(&(ctx->N))`, `bn_init(&(ctx->Ni))` — 初始化三个内嵌BIGNUM
- `ctx->ri = 0; ctx->n0[0] = n0[1] = 0; ctx->flags = 0`

### 11.6 `BN_MONT_CTX_free()` — L2088-L2099
- **入口**：`void BN_MONT_CTX_free(BN_MONT_CTX *mont)`
- **守卫**：`if (mont == NULL) return`
- **调用链**：
  - `BN_clear_free(&(mont->RR))` — L2093
  - `BN_clear_free(&(mont->N))` — L2094
  - `BN_clear_free(&(mont->Ni))` — L2095
  - `if (mont->flags & BN_FLG_MALLOCED) os_free_mem(mont)` — L2097-L2098

### 11.7 `BN_MONT_CTX_set()` — L2101-L2257
- **入口**：`int BN_MONT_CTX_set(BN_MONT_CTX *mont, const BIGNUM *mod, BN_CTX *ctx)`
- **变量**：`Ri`, `R`(BIGNUM指针)
- **守卫**：`if (BN_is_zero(mod)) return 0` — L2106-L2107
- **调用链**：
  - L2109：`BN_CTX_start(ctx)`
  - L2111：`Ri = BN_CTX_get(ctx)`；`if (Ri == NULL) goto err`
  - L2115：`R = &(mont->RR)`（作为临时变量）
  - L2117：`BN_copy(&(mont->N), mod)` — 复制模数
  - `mont->N.neg = 0` — L2120
  - **MONT_WORD分支**（L2121-L2218）：
    - L2123-L2128：初始化tmod（内嵌BIGNUM，d指向buf[2]栈数组）
    - L2130-L2131：传播CONSTTIME标志
    - L2133：`mont->ri = (BN_num_bits(mod) + BN_BITS2 - 1) / BN_BITS2 * BN_BITS2`
    - **OPENSSL_BN_ASM_MONT子分支**（L2134-L2183，未启用）：
      - BN_zero(R) → BN_set_bit(R, 2*BN_BITS2) → BN_mod_inverse(Ri, R, &tmod, ctx) → BN_lshift(Ri, Ri, 2*BN_BITS2) → BN_sub_word/BN_set_word修正 → BN_div(Ri, NULL, Ri, &tmod, ctx) → 提取n0[0], n0[1]
    - **非ASM分支**（L2184-L2217，本编译路径）：
      - BN_zero(R) → `BN_set_bit(R, BN_BITS2)` — L2187（R=2^32）
      - `buf[0] = mod->d[0]; buf[1] = 0` — L2190-L2191
      - `BN_mod_inverse(Ri, R, &tmod, ctx)` — L2195（R^-1 mod N mod word）
      - `BN_lshift(Ri, Ri, BN_BITS2)` — L2198（R*Ri）
      - `BN_is_zero(Ri) ? BN_set_word(Ri, BN_MASK2) : BN_sub_word(Ri, 1)` — L2201-L2207
      - `BN_div(Ri, NULL, Ri, &tmod, ctx)` — L2209（(R*Ri-1)/N）
      - `mont->n0[0] = Ri->d[0]; mont->n0[1] = 0` — L2215-L2216
  - **非MONT_WORD分支**（L2219-L2243，bignum版本）：
    - `mont->ri = BN_num_bits(&mont->N)` → BN_zero(R) → BN_set_bit(R, mont->ri) → BN_mod_inverse(Ri, R, &mont->N, ctx) → BN_lshift(Ri, Ri, mont->ri) → BN_sub_word(Ri,1) → BN_div(&mont->Ni, NULL, Ri, &mont->N, ctx)
  - **公共部分**（L2245-L2251）：
    - BN_zero(&(mont->RR)) → BN_set_bit(&(mont->RR), mont->ri*2) → `BN_mod(&(mont->RR), &(mont->RR), &(mont->N), ctx)`（RR = R^2 mod N）
  - `ret = 1` → `err:` → `BN_CTX_end(ctx); return ret`
- **异常路径**：多处BN_*操作失败→goto err→return 0
- **深度调用链**：嵌套调用BN_mod_inverse(→int_bn_mod_inverse→BN_mod_inverse_no_branch→BN_div→...)
- **关键变量**：`mont->n0[0]`(Montgomery参数Ni的最低字), `mont->ri`(R的位数)
- **返回值**：1成功，0失败

### 11.8 `BN_MONT_CTX_copy()` — L2259-L2277
- **入口**：`BN_MONT_CTX *BN_MONT_CTX_copy(BN_MONT_CTX *to, BN_MONT_CTX *from)`
- **调用链**：
  - `BN_copy(&(to->RR), &(from->RR))` — L2264
  - `BN_copy(&(to->N), &(from->N))` — L2267
  - `BN_copy(&(to->Ni), &(from->Ni))` — L2270
  - 赋值 `ri`, `n0[0]`, `n0[1]` — L2273-L2275
- **异常路径**：任一BN_copy失败→return NULL

---

## 第12节：BN_CTX上下文管理（L2279-L2504）

### 12.1 `BN_STACK` 系列
- **`BN_STACK_init()`** L2279-L2282：`indexes=NULL; depth=size=0`
- **`BN_STACK_finish()`** L2285-L2291：`os_free_mem(st->indexes); st->indexes=NULL`
- **`BN_STACK_push()`** L2294-L2318：
  - L2296：`if (st->depth == st->size)` — 需要扩容
    - L2298-L2299：`newsize = st->size ? (st->size * 3 / 2) : BN_CTX_START_FRAMES(32)`
    - L2301：`os_alloc_mem(NULL, (UCHAR **)&newitems, sizeof(*newitems) * newsize)`
    - L2303：`if (newitems == NULL) return 0`
    - L2306-L2310：复制旧数据`memcpy`+释放旧数组
    - L2312-L2313：`st->indexes = newitems; st->size = newsize`
  - `st->indexes[(st->depth)++] = idx` — L2316
- **`BN_STACK_pop()`** L2320-L2323：`return st->indexes[--(st->depth)]`
- **异常路径**：内存分配失败→return 0

### 12.2 `BN_POOL` 系列
- **`BN_POOL_init()`** L2325-L2332：将head/curr/tail置NULL，used/size=0
- **`BN_POOL_finish()`** L2334-L2351：
  - **while循环**L2339-L2349：遍历链表 `while (p->head)`
    - **for循环**L2340：`for (loop=0, bn=p->head->vals; loop++<16; bn++)` — 释放每个BN_POOL_ITEM中的16个BIGNUM
      - `if (bn->d) BN_clear_free(bn)` — L2341-L2342
    - `os_free_mem(p->head)` — L2347释放pool项
    - `p->head = p->curr` — L2349
- **`BN_POOL_get()`** L2354-L2397：
  - L2360：`if (p->used == p->size)` — **池满，分配新块**
    - L2362：`os_alloc_mem(NULL, (UCHAR **)&item, sizeof(BN_POOL_ITEM))`
    - L2364：`if (item == NULL) return NULL`
    - **for循环**L2367-L2372：初始化16个BIGNUM
      - `bn_init(bn)` — L2368
      - `if (flag & BN_FLG_SECURE) BN_set_flags(bn, BN_FLG_SECURE)` — L2370-L2371
    - 链入链表尾部 L2374-L2383
    - `p->size += 16; p->used++`
    - L2388：`return item->vals`（从新块返回第一个BIGNUM）
  - L2391-L2396：池不满时的指针计算
    - `p->curr->vals + ((p->used++) % BN_CTX_POOL_SIZE)` — L2396
- **`BN_POOL_release()`** L2399-L2413：
  - L2401：`offset = (p->used - 1) % 16`
  - **while循环**L2404-L2412：递减使用计数，必要时回退到前一个pool项
  - 不释放内存，仅减少p->used

### 12.3 `BN_CTX` 系列
- **`BN_CTX_new()`** L2416-L2429：
  - `os_alloc_mem(NULL, (UCHAR **)&ret, sizeof(BN_CTX))` — L2419
  - `memset(ret, 0, sizeof(BN_CTX))` — L2423
  - `BN_POOL_init(&ret->pool)` — L2426
  - `BN_STACK_init(&ret->stack)` — L2427
- **`BN_CTX_secure_new()`** L2431-L2439：`ret = BN_CTX_new(); ret->flags = BN_FLG_SECURE`
- **`BN_CTX_free()`** L2441-L2451：
  - `BN_STACK_finish(&ctx->stack)` — L2446
  - `BN_POOL_finish(&ctx->pool)` — L2447
  - `os_free_mem(ctx)` — L2450
- **`BN_CTX_start()`** L2453-L2463：
  - 若`err_stack`或`too_many` → `err_stack++`（错误状态传播）
  - 否则 `BN_STACK_push(&ctx->stack, ctx->used)` — L2459
- **`BN_CTX_end()`** L2465-L2480：
  - 若`err_stack` → `err_stack--`
  - 否则 `fp = BN_STACK_pop(&ctx->stack)`; `BN_POOL_release(&ctx->pool, ctx->used - fp)`; `ctx->used = fp; ctx->too_many = 0`
- **`BN_CTX_get()`** L2482-L2504：
  - `if (ctx->err_stack || ctx->too_many) return NULL` — L2486-L2487
  - `ret = BN_POOL_get(&ctx->pool, ctx->flags)` — L2489
  - 失败时设置`ctx->too_many=1`并BNerr→return NULL
  - `BN_zero(ret)` — L2501（返回零初始化BIGNUM）
  - `ctx->used++` — L2502

---

## 第13节：BN_RECP_CTX（倒数加速除法）（L2506-L2711）

### 13.1 `BN_RECP_CTX_init()` — L2506-L2511
- `memset(recp, 0, sizeof(*recp)); bn_init(&(recp->N)); bn_init(&(recp->Nr))`

### 13.2 `BN_RECP_CTX_new()` — L2513-L2525
- `os_alloc_mem(...) → bn_init(N) → bn_init(Nr) → flags=BN_FLG_MALLOCED`

### 13.3 `BN_RECP_CTX_free()` — L2527-L2537
- `BN_free(&(recp->N)); BN_free(&(recp->Nr)); if (flags&MALLOCED) os_free_mem(recp)`

### 13.4 `BN_RECP_CTX_set()` — L2539-L2548
- `BN_copy(&(recp->N), d)` → `BN_zero(&(recp->Nr))` → `recp->num_bits = BN_num_bits(d); recp->shift = 0`

### 13.5 `BN_mod_mul_reciprocal()` — L2550-L2580
- **入口**：`int BN_mod_mul_reciprocal(BIGNUM *r, const BIGNUM *x, const BIGNUM *y, BN_RECP_CTX *recp, BN_CTX *ctx)`
- **调用链**：
  - `BN_CTX_start(ctx)` → `a = BN_CTX_get(ctx)` — L2556-L2558
  - L2562-L2573：**y!=NULL分支**：`x==y ? BN_sqr(a, x, ctx) : BN_mul(a, x, y, ctx)`
  - **y==NULL分支**：`ca = x`（直接模约简）
  - `ret = BN_div_recp(NULL, r, ca, recp, ctx)` — L2575
- **异常路径**：同BN_CTX_get/BN_sqr/BN_mul/BN_div_recp失败

### 13.6 `BN_div_recp()` — L2582-L2682
- **入口**：`int BN_div_recp(BIGNUM *dv, BIGNUM *rem, const BIGNUM *m, BN_RECP_CTX *recp, BN_CTX *ctx)`
- **变量**：`a, b, d, r`(BIGNUM指针), `i, j`(临时)
- **调用链**：
  - L2587-L2599：`BN_CTX_start` + 3次`BN_CTX_get`（a, b, d, r）
  - L2601：`if (a == NULL || b == NULL || d == NULL || r == NULL) goto err`
  - L2604：`if (BN_ucmp(m, &(recp->N)) < 0) — 余数小于除数
    - `BN_zero(d); BN_copy(r, m); BN_CTX_end; return 1`
  - L2621-L2629：计算i = max(BN_num_bits(m), 2*num_bits(N))
    - `if (i != recp->shift) recp->shift = BN_reciprocal(&(recp->Nr), &(recp->N), i, ctx)` — L2628-L2629
    - `if (recp->shift == -1) goto err` — L2632-L2633
  - L2641：`BN_rshift(a, m, recp->num_bits)` — m的高位部分
  - L2644：`BN_mul(b, a, &(recp->Nr), ctx)` — 乘以倒数
  - L2647：`BN_rshift(d, b, i - recp->num_bits)` — 商的近似值
  - L2652：`BN_mul(b, &(recp->N), d, ctx)` — 除数*商
  - L2655：`BN_usub(r, m, b)` — 余数 = m - N*d
  - **while循环**L2661-L2672：`while (BN_ucmp(r, &(recp->N)) >= 0)` — 最多3次修正
    - `j++ > 2` → BNerr(BAD_RECIPROCAL) → goto err
    - `BN_usub(r, r, &(recp->N))` — 减去除数
    - `BN_add_word(d, 1)` — 商加1
  - L2674-L2675：设置符号
  - `ret = 1`
- **异常路径**：内存/BN操作失败→goto err
- **循环**：L2661 `while (BN_ucmp(r, &(recp->N)) >= 0)` — 商修正循环
- **被调用者**：BN_mod_mul_reciprocal(L2575), 间接被BN_mod_exp_recp调用

### 13.7 `BN_reciprocal()` — L2690-L2711
- **入口**：`int BN_reciprocal(BIGNUM *r, const BIGNUM *m, int len, BN_CTX *ctx)`
- **语义**：计算 `r = 2^len / m`（商≈倒数）
- **调用链**：
  - `BN_CTX_start(ctx)` → `t = BN_CTX_get(ctx)` — L2694-L2696
  - `BN_set_bit(t, len)` — L2700（t=2^len）
  - `BN_div(r, NULL, t, m, ctx)` — L2703（除法）
- **返回值**：len（成功）或-1（失败）

---

## 第14节：BN_sqr平方运算（L2713-L2937）

### 14.1 `BN_sqr()` — L2713-L2807
- **入口**：`int BN_sqr(BIGNUM *r, const BIGNUM *a, BN_CTX *ctx)`
- **变量**：`max, al, tmp, rr`
- **守卫**：L2721-L2725 `if (al <= 0) { r->top=0; r->neg=0; return 1 }` — 零输入
- **调用链**：
  - L2727：`BN_CTX_start(ctx)`
  - L2728：`rr = (a != r) ? r : BN_CTX_get(ctx)` — 处理原地/异地平方
  - L2729：`tmp = BN_CTX_get(ctx)`
  - L2731：`if (!rr || !tmp) goto err`
  - L2734：`max = 2 * al`
  - L2736：`bn_wexpand(rr, max)` → 失败→goto err
  - **条件编译选择算法**：
    - **al==4分支**：L2740-L2745
      - `#ifndef BN_SQR_COMBA` → bn_sqr_normal (4字, t[8])
      - `#else` → bn_sqr_comba4 (4字Comba)
    - **al==8分支**：L2746-L2752
      - `#ifndef BN_SQR_COMBA` → bn_sqr_normal (8字, t[16])
      - `#else` → bn_sqr_comba8 (8字Comba)
    - **通用分支**：L2753-L2785
      - `#if defined(BN_RECURSION)` — **BN_RECURSION未定义**，走`#else`
      - `#else` L2779-L2784：`bn_wexpand(tmp, max)` → `bn_sqr_normal(rr->d, a->d, al, tmp->d)`
  - L2787：`rr->neg = 0`
  - L2793-L2796：高位修正 `if (a->d[al-1] == (a->d[al-1] & BN_MASK2l)) rr->top = max-1`
  - L2798：`if (r != rr && BN_copy(r, rr) == NULL) goto err`
  - L2801：`ret = 1`
- **异常路径**：若干goto err→BN_CTX_end→return 0
- **内存操作**：BN_CTX_get两次，bn_wexpand一次
- **被调用者**：BN_mod_mul_montgomery(L1893), BN_mod_mul_reciprocal(L2564)

### 14.2 `bn_sqr_normal()` — L2810-L2839
- **入口**：`void bn_sqr_normal(BN_ULONG *r, const BN_ULONG *a, int n, BN_ULONG *tmp)`
- **语义**：O(n^2)普通平方算法：`(a[0]+...+a[n-1])^2`
- **变量**：`i, j, max, ap, rp`
- **调用链**：
  - L2818：`r[0] = r[max-1] = 0`
  - L2822-L2826：首列 `rp[j] = bn_mul_words(rp, ap, j, ap[-1])`
  - **for循环**L2828-L2833：`for (i = n-2; i > 0; i--)` — 中间列使用bn_mul_add_words
    - `rp[j] = bn_mul_add_words(rp, ap, j, ap[-1])`
  - L2835：`bn_add_words(r, r, r, max)` — 双倍累加（2*交叉项）
  - L2837：`bn_sqr_words(tmp, a, n)` — 计算平方项
  - L2838：`bn_add_words(r, r, tmp, max)` — 加上平方项
- **被调用者**：BN_sqr（各条件分支路径）, bn_sqr_recursive（作为base case）
- **调用链深度**：bn_sqr_normal → bn_mul_words/bn_mul_add_words (→mul宏→mul64宏→16位分解乘)
- **（注：本文件中无bn_sqr_normal的调用者在段1内，它由BN_sqr调用，BN_sqr在段1内）**

### 14.3 `bn_sqr_recursive()` — L2853-L2936 [条件编译：BN_RECURSION]
- **`#ifdef BN_RECURSION`** — **本编译条件下BN_RECURSION未定义，此函数不编译**
- 入口：`void bn_sqr_recursive(BN_ULONG *r, const BN_ULONG *a, int n2, BN_ULONG *t)`
- 语义：Karatsuba递归平方算法（n2必须是2的幂）
- **如果编译**，调用链为：
  - base case：n2==4→bn_sqr_comba4/bn_sqr_normal；n2==8→bn_sqr_comba8/bn_sqr_normal
  - 递归分解：`bn_cmp_words`比较高低半 → `bn_sub_words`计算差 → 三次递归调用自身
  - `bn_add_words` + `bn_sub_words`合并结果
  - **循环**L2928-L2934：处理进位传播 `do { p++; lo = *p; ln = (lo+1)&BN_MASK2; *p = ln; } while(ln == 0)`

---

## 第15节：模逆运算（L2939-L3462）

### 15.1 `BN_mod_inverse_no_branch()` — L2943-L3113 `static`
- **入口**：`static BIGNUM *BN_mod_inverse_no_branch(BIGNUM *in, const BIGNUM *a, const BIGNUM *n, BN_CTX *ctx)`
- **语义**：常数时间模逆（无分支版本，避免侧信道泄露）
- **变量**：`A, B, X, Y, M, D, T, R`(BIGNUM指针), `sign`(符号), `ret`
- **调用链**：
  - L2952：`BN_CTX_start(ctx)`
  - L2953-L2959：7次`BN_CTX_get`（A, B, X, D, M, Y, T）
  - L2961：`if (T == NULL) goto err`
  - L2964-L2967：`R = (in == NULL) ? BN_new() : in`
  - L2969：`if (R == NULL) goto err`
  - L2972：`BN_one(X)` — X=1
  - L2973：`BN_zero(Y)` — Y=0
  - L2975-L2979：`BN_copy(B, a); BN_copy(A, n)`
  - L2981：`A->neg = 0`（|n|）
  - L2983-L2998：**规范化分支** `if (B->neg || BN_ucmp(B, A) >= 0)`
    - 使用`BN_with_flags(&local_B, B, BN_FLG_CONSTTIME)`设常数时间标志
    - `BN_nnmod(B, &local_B, A, ctx)` — B = a mod |n|
  - `sign = -1` — L3000
  - **while循环**L3009-L3073：`while (!BN_is_zero(B))` — 扩展欧几里得算法
    - **子块**L3020-L3030：使用BN_with_flags设A的CONSTTIME标志
    - `BN_div(D, M, &local_A, B, ctx)` — D=A/B, M=A%B
    - L3037-L3040：交换 (A, B) = (B, M)
    - L3063-L3071：更新 (X, Y) = (Y + D*X, X), sign = -sign
  - L3083-L3086：`if (sign < 0) BN_sub(Y, n, Y)` — Y = n - Y
  - L3090-L3102：`if (BN_is_one(A))` → `BN_copy(R, Y)` / `BN_nnmod(R, Y, n, ctx)`
    - 否则 `BNerr(NO_INVERSE)` → goto err
  - L3104：`ret = R`
  - L3105-L3112：`err:` → 清理
- **异常路径**：直接返回NULL（R在in==NULL时被BN_free）
- **循环**：L3009 `while (!BN_is_zero(B))` — 扩展欧几里得主循环
- **深层调用**：BN_div(D, M, A, B, ctx) → BN_div → BN_div_no_branch（常数时间）
- **本函数特点**：全程使用BN_FLG_CONSTTIME确保常数时间

### 15.2 `int_bn_mod_inverse()` — L3116-L3449
- **入口**：`BIGNUM *int_bn_mod_inverse(BIGNUM *in, const BIGNUM *a, const BIGNUM *n, BN_CTX *ctx, int *pnoinv)`
- **语义**：模逆主实现（含分支优化），若任意输入有CONSTTIME标志则委派给BN_mod_inverse_no_branch
- **变量**：同BN_mod_inverse_no_branch + `pnoinv`
- **守卫与分支**：
  - L3127-L3129：**常数时间标志检查** → `if (a或n有BN_FLG_CONSTTIME) return BN_mod_inverse_no_branch(in, a, n, ctx)`
  - L3133-L3162：BN_CTX_start + 7次BN_CTX_get + R分配 + X=1/Y=0 + 复制a/n
  - L3164-L3166：规范化 `if (B->neg || BN_ucmp(B, A) >= 0) BN_nnmod(B, B, A, ctx)`
  - L3169：`sign = -1`
  - **主分支切换**（L3178）：`if (BN_is_odd(n) && (BN_num_bits(n) <= 2048))`
    - **二进制算法分支**（L3178-L3278） — 奇模+小模：
      - **while循环**L3187-L3278：`while (!BN_is_zero(B))`
        - **内层while**L3201-L3214：去除B的因子2
          - `while (!BN_is_bit_set(B, shift)) { shift++; if (BN_is_odd(X)) BN_uadd(X, X, n); BN_rshift1(X, X); }`
        - L3216-L3219：`BN_rshift(B, B, shift)`
        - **内层while**L3226-L3237：去除A的因子2（相同模式）
        - L3239-L3241：`BN_rshift(A, A, shift)`
        - L3256-L3277：**比较分支** `if (BN_ucmp(B, A) >= 0)` 或 `else`
          - `BN_uadd(X, X, Y)` / `BN_uadd(Y, Y, X)` — 更新系数
          - `BN_usub(B, B, A)` / `BN_usub(A, A, B)` — 更新余数
    - **通用算法分支**（L3279-L3406）— 欧几里得除法：
      - **while循环**L3281-L3406：`while (!BN_is_zero(B))`
        - L3291-L3340：计算D(商)和M(余数)
          - L3291：`if (BN_num_bits(A) == BN_num_bits(B))` → D=1
          - L3297：`else if (BN_num_bits(A) == BN_num_bits(B) + 1)` → D=1/2/3优化
          - L3337：`else → BN_div(D, M, A, B, ctx)` — 通用除法
        - L3350-L3406：交换和更新 (A,B)和(X,Y)，同no_branch版本
  - **后处理**（L3417-L3438）：
    - `if (sign < 0) BN_sub(Y, n, Y)`
    - `if (BN_is_one(A))` → `BN_copy(R, Y)` / `BN_nnmod(R, Y, n, ctx)`
    - `else` → `*pnoinv = 1; goto err`
  - L3440-L3449：ret=R；清理返回
- **异常路径**：同no_branch版本，增加pnoinv指示
- **关键循环**：
  - 二进制算法：L3187 `while (!BN_is_zero(B))` + 内层L3201/L3226 `while (!BN_is_bit_set(...))`
  - 通用算法：L3281 `while (!BN_is_zero(B))`
- **被调用者**：BN_mod_inverse(L3456)

### 15.3 `BN_mod_inverse()` — L3451-L3462
- **入口**：`BIGNUM *BN_mod_inverse(BIGNUM *in, const BIGNUM *a, const BIGNUM *n, BN_CTX *ctx)`
- **调用链**：
  - `rv = int_bn_mod_inverse(in, a, n, ctx, &noinv)` — L3456
  - L3458：`if (noinv) BNerr(BN_F_BN_MOD_INVERSE, BN_R_NO_INVERSE)`
- **返回值**：BIGNUM指针（模逆结果），若不可逆返回NULL
- **段1边界**：此函数在L3451-L3462作为段1的最后一个完整函数

---

## 段1末尾汇总表（8项）

| # | 函数 | 行号范围 | 类别 | 调用链深度 | 内存操作(分配/释放) | 循环(含内层) | 异常路径数 | 条件编译分支 |
|---|------|---------|------|-----------|-------------------|-------------|-----------|-------------|
| 1 | **bn_mul_add_words** | L1240-L1277 | 词算术原语 | 1(mul_add宏→mul64宏) | 无 | L1251(无限,4路展开) | 1(num≤0) | 无 |
| 2 | **bn_mul_words** | L1279-L1316 | 词算术原语 | 1(mul宏→mul64宏) | 无 | L1290(无限,4路展开) | 1(num≤0) | 无 |
| 3 | **bn_add_words** | L1349-L1405 | 词算术原语 | 0(纯32位运算) | 无 | L1358(无限,4路展开) | 1(n≤0) | 无 |
| 4 | **BN_div_words** | L1466-L1537 | 词除法原语 | 1(BN_num_bits_word) | 无 | L1490(外层,2次)+L1499(内层) | 1(d=0) | 无 |
| 5 | **BN_mod_mul_montgomery** | L1863-L1917 | Montgomery乘 | 3+：BN_sqr/BN_mul → bn_* → 宏 | BN_CTX_get(1次) | 无直接(下层有) | 3+ | MONT_WORD/OPENSSL_BN_ASM_MONT |
| 6 | **BN_MONT_CTX_set** | L2101-L2257 | Montgomery参数设置 | 5+：BN_mod_inverse → int_bn → no_branch → BN_div → bn_div_words | BN_CTX_get(1次) | 间接(下层) | 10+ | MONT_WORD/ASM |
| 7 | **BN_sqr** | L2713-L2807 | 大数平方 | 3：bn_sqr_normal→bn_mul_words/bn_mul_add_words/bn_add_words/bn_sqr_words→宏 | BN_CTX_get(2次)+bn_wexpand | 无直接(下层for循环) | 4+ | BN_SQR_COMBA/BN_RECURSION |
| 8 | **int_bn_mod_inverse** | L3116-L3449 | 模逆(主实现) | 5+：BN_nnmod/BN_div/BN_rshift/BN_uadd/BN_sub等 | BN_CTX_get(7次)+BN_new(1次) | L3187/L3201/L3226/L3281 | 10+ | BN_is_odd奇模分支(≤2048bit) |

---

## 条件编译分支总表

| 条件符号 | 定义状态 | 影响范围(L行) | 效果 |
|---------|---------|--------------|------|
| `RT_CFG80211_SUPPORT` | 未定义(排除) | L111文件头 | 整个文件被跳过 |
| `DOT11_SAE_OPENSSL_BN` | 已定义(包含) | L112文件头 | 整个文件被编译 |
| `BN_MUL_COMBA` | **已定义**(L1539) | L1542-1853 | Comba乘/平方被编译 |
| `BN_SQR_COMBA` | **已定义**(L1540) | L1542-1853 | Comba平方被编译 |
| `BN_RECURSION` | **未定义** | L1703/L2754/L2841 | bn_mul_comba4/bn_sqr_recursive不编译；bn_sqr走fallback |
| `MONT_WORD` | **已定义**(L1856) | L1858-2009/L1901/L2015-2023 | Montgomery使用基于字的算法 |
| `OPENSSL_BN_ASM_MONT` | **未定义** | L1868/L2134 | ASM优化Montgomery路径不启用 |
| `BRANCH_FREE` | **0**(L1965) | L1966-2003 | from_montgomery_word走`#else`支路 |
| `BN_SQR_RECURSIVE_SIZE_NORMAL` | **未定义** | L2756/L2875 | 不影响(BN_RECURSION未定义) |

---

## 段1调用链全局依赖图(简化)

```
BN_mod_inverse(L3451)
  └─ int_bn_mod_inverse(L3116)
       ├─ [BN_FLG_CONSTTIME] → BN_mod_inverse_no_branch(L2943)
       │     └─ BN_div → [BN_div_no_branch]
       │     └─ BN_nnmod / BN_sub / BN_mul / BN_add / BN_copy
       ├─ [奇模+≤2048] → 二进制欧几里得算法
       │     └─ BN_uadd / BN_usub / BN_rshift1 / BN_rshift / BN_is_bit_set
       └─ [通用] → 欧几里得除法
             └─ BN_div / BN_sub / BN_lshift1 / BN_mul / BN_add / BN_copy

BN_MONT_CTX_set(L2101)
  └─ BN_mod_inverse → ↑
  └─ BN_div / BN_lshift / BN_sub_word / BN_set_bit / BN_zero / BN_mod

BN_mod_mul_montgomery(L1863)
  └─ BN_sqr(L2713) → bn_sqr_normal(L2810) → bn_mul_words/mul_add_words/sqr_words/add_words
  └─ BN_mul → (段2)
  └─ BN_from_montgomery_word(L1920) → bn_mul_add_words/bn_sub_words

BN_div_recp(L2582)
  └─ BN_reciprocal(L2690) → BN_set_bit/BN_div
  └─ BN_rshift/BN_mul/BN_usub/BN_add_word

bn_mul_add_words(L1240) / bn_mul_words(L1279)
  └─ mul_add宏 / mul宏 → mul64宏(L1161) → 16位分解乘法

bn_add_words(L1349) / bn_sub_words(L1407)
  └─ 纯32位加法/减法(无子调用)

BN_CTX_get(L2482) → BN_POOL_get(L2354)
  └─ os_alloc_mem(必要时) / bn_init

BN_CTX_start(L2453) → BN_STACK_push(L2294)
  └─ os_alloc_mem(必要时)

BN_CTX_end(L2465) → BN_STACK_pop + BN_POOL_release
```

---

## 关键变量追踪

| 变量 | 定义位置 | 关键写点 | 关键读点 | 作用 |
|------|---------|---------|---------|------|
| `a->d` | bn.h:132 | BN_copy(L415-446), bn_expand_internal(L280-310), bn_expand2(L360) | BN_num_bits(L176), BN_bin2bn(L565) | BIGNUM数据数组指针 |
| `a->top` | bn.h:133 | BN_copy(L452), bn_correct_top(L1148), BN_bin2bn(L557) | BN_num_bits(L170), BN_ucmp(L708/716) | 有效字数量 |
| `a->dmax` | bn.h:135 | bn_expand2(L361) | bn_wexpand(L1132), bn_expand(L373) | d数组容量 |
| `a->neg` | bn.h:136 | BN_set_negative(L869/871), BN_copy(L453) | BN_cmp(L745-758) | 符号位 |
| `a->flags` | bn.h:137 | BN_set_flags(L1097), BN_new(L241) | BN_get_flags(L1102), BN_free(L219) | 内存/安全标志 |
| `mont->n0[0]` | bn.h:146 | BN_MONT_CTX_set(L2182/2215) | BN_from_montgomery_word(L1948) | Montgomery参数 |
| `mont->ri` | bn.h:142 | BN_MONT_CTX_set(L2133/2221) | BN_MONT_CTX_copy(L2273) | R的位数 |
| `recp->shift` | bn.h:158 | BN_div_recp(L2628-2629) | BN_div_recp(L2628守卫) | 倒数移位 |
| `p->used` | bn.h:192 | BN_POOL_get(L2386/2396), BN_POOL_release(L2402) | BN_POOL_get(L2360/2391) | BN_POOL使用计数 |
| `st->depth` | bn.h:201 | BN_STACK_push(L2316), BN_STACK_pop(L2322) | BN_STACK_push(L2296守卫) | BN_STACK栈深度 |
| `ctx->err_stack` | bn.h:216 | BN_CTX_start(L2457/2461), BN_CTX_end(L2468) | BN_CTX_get(L2486), BN_CTX_end(L2467) | 错误栈溢出计数 |
| `ctx->too_many` | bn.h:218 | BN_CTX_get(L2495), BN_CTX_end(L2478) | BN_CTX_get(L2486), BN_CTX_start(L2456) | "取太多"限制标志 |

---

## 注意事项

1. **未定义符号**：`BN_RECURSION` 未定义，故 `bn_sqr_recursive()` (Karatsuba递归平方) 和 `bn_mul_comba4()` 不编译，`bn_sqr()` 走 `bn_sqr_normal()` fallback
2. **ASM优化未启用**：`OPENSSL_BN_ASM_MONT` 未定义，Montgomery乘法走纯C路径
3. **错误处理被禁用**：`BNerr` 展开为空宏，错误信息不记录
4. **调试宏为空**：`bn_check_top`、`bn_pollute`、`bn_wcheck_size` 均为空宏
5. **BRANCH_FREE=0**：`BN_from_montgomery_word()` 走条件分支版本（非常数时间）
6. **os_alloc_mem/os_free_mem**：MTK驱动层包装，具体定义在外部头文件
7. **段1边界**：段1以 `BN_mod_inverse()` (L3451-L3462) 结束，段2从 `BN_lshift1()` (L3464) 开始
