# owe.c 全链追溯报告

**文件路径**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/security/wpa3/owe.c`  
**总行数**：576 行  
**编译条件**：`CONFIG_OWE_SUPPORT`（L1） && `!RT_CFG80211_SUPPORT`（L2）  
**hwifi 版本**：`package/mtk/drivers/mt_hwifi/src/mt_wifi/common/security/wpa3/owe.c` 与 mt_wifi7 版本完全一致  
**EXPORT_SYMBOL**：本文件无任何 `EXPORT_SYMBOL`，所有公开函数通过头文件 `owe_cmm.h` 声明，模块内部链接

---

## 0. 文件整体结构

```
L1   #ifdef CONFIG_OWE_SUPPORT
L2   #ifndef RT_CFG80211_SUPPORT          ← 非 cfg80211 模式入口
L3-5 #include (rt_config.h / ecc.h / crypt_sha2.h)
L8        OWE_TRANS_OUI[]                 ← 全局变量：OWE 过渡 OUI {0x50,0x6f,0x9a,0x1c}
L10-14    GET_LE16()                      ← static inline 小端读取
L16-50    owe_process_peer_pubkey()        ← static: 解析对端公钥
L52-76    owe_calculate_secret()           ← ECDH 共享秘密计算
L78-81    get_owe_pub_key()                ← static: 取本端公钥
L83-147   owe_calculate_pmkid()            ← static: 计算 PMKID
L149-316  process_ecdh_element()           ← 核心入口：处理 ECDH 元素（非 static）
L318-349  init_owe_group()                 ← 初始化 OWE 群组
L351-404  build_owe_dh_ie()               ← 构建 ECDH IE
L406-434  deinit_owe_group()               ← 释放 OWE 群组
L436-496  owe_pmkid_ecdh_process()         ← AP侧：PMKID 缓存 + ECDH 流程
L498-534  extract_pair_owe_bss_info()      ← 解析 OWE 过渡 BSS 信息
L536-574  wext_send_owe_trans_chan_event() ← STA侧：发送过渡信道事件
L575     #endif /* RT_CFG80211_SUPPORT */
L576     #endif/*CONFIG_OWE_SUPPORT*/
```

编译条件目录：
- **`CONFIG_OWE_SUPPORT`**（L1~L576）：整个文件开关
- **`!RT_CFG80211_SUPPORT`**（L2~L575）：非 cfg80211 模式（WEXT/私有接口）
- **`CONFIG_AP_SUPPORT`**（L436~L496）：`owe_pmkid_ecdh_process` 仅 AP 编译
- **`CONFIG_STA_SUPPORT`**（L536~L574）：`wext_send_owe_trans_chan_event` 仅 STA 编译
- **`DOT11_EHT_BE`**（L461~L465）：MLO 连接时用 MLD 地址

---

## 1. 全局变量

### `OWE_TRANS_OUI[]`（L8）
```c
unsigned char OWE_TRANS_OUI[] = {0x50, 0x6f, 0x9a, 0x1c};
```
- 用途：OWE Transition Element 的 OUI，Wi-Fi Alliance 分配
- 引用：`owe_cmm.h` L86 `extern`
- 不在此文件外定义，此文件为定义点

---

## 2. 函数调用链全图

```
[外部调用者]
   ├── ap_mgmt_assoc.c / sta_mgmt_assoc.c
   │   └── owe_pmkid_ecdh_process()          ← AP侧
   │       ├── WPA_ExtractSuiteFromRSNIE()    ← 解析RSN IE拿PMKID列表
   │       ├── RTMPSearchPMKIDCache()         ← 搜索PMKID缓存
   │       ├── store_pmkid_cache_in_sec_config() ← 命中缓存则存储
   │       └── process_ecdh_element()         ← 未命中才做ECDH
   │
   ├── cmm_wpa.c / ap_sec.c / fsm_assoc.c
   │   └── build_owe_dh_ie()                 ← 构建ECDH参数IE
   │       └── SAE_BN_BI2BIN_WITH_PAD → BigInteger_BI2Bin_with_pad()
   │
   ├── ap_mgmt_assoc.c / sta_mgmt_assoc.c
   │   └── init_owe_group()                  ← 初始化ECC群组
   │       ├── get_ecc_group_info()
   │       ├── get_ecc_group_info_bi()
   │       ├── ecc_gen_key()
   │       │   ├── SAE_BN_INIT → BigInteger_Init()
   │       │   ├── SAE_GET_RAND_RANGE → BigInteger_rand_range()
   │       │   ├── ecc_point_init()
   │       │   ├── ECC_POINT_MUL → ecc_point_mul_windowed()
   │       │   │   ├── ecc_point_copy()
   │       │   │   ├── ecc_point_double()
   │       │   │   └── ecc_point_add()
   │       │   └── SAE_ECC_3D_to_2D → ecc_point_3d_to_2d()
   │       └── owe->inited = TRUE
   │
   ├── ap_mgmt_assoc.c
   │   └── deinit_owe_group()
   │
   └── sta.c
       └── wext_send_owe_trans_chan_event()  ← 发送过渡信道事件
           └── RtmpOSWrielessEventSend()
```

---

## 3. 函数逐链详细追溯

---

### 3.1 `GET_LE16()` — L11~L14

| 项目 | 内容 |
|------|------|
| 声明 | `static inline UINT16 GET_LE16(const UCHAR *a)` |
| 文件作用域 | 仅本文件（L10 `#ifndef RT_CFG80211_SUPPORT` 分支内） |
| 实现 | `return (a[1] << 8) \| a[0];` 小端两字节读取 |
| 调用点 | L179：`peer_group = GET_LE16(...)` 从 ECDH IE 中读取群组编号 |
| 返回值 | 无校验，直接返回两字节组合值 |
| 异常路径 | 无异常处理，调用者负责校验 |

---

### 3.2 `owe_process_peer_pubkey()` — L16~L50

| 项目 | 内容 |
|------|------|
| 声明 | `static UINT owe_process_peer_pubkey(OWE_INFO *owe, UCHAR *peer_pub_key, UCHAR pubkey_len)` |
| 语义 | 解析对端 ECDH 公钥为椭圆曲线点，验证点在曲线上 |
| 类型 | `static`，仅本文件 L220 调用 |

**变量表**：

| 变量 | 类型 | 用途 | 生命周期 |
|------|------|------|----------|
| `peer_pubkey_bn` | `SAE_BN*` | 对端公钥 x 坐标的 BN 表示 | L18 声明；L47 释放 |
| `peer_pub_point` | `BIG_INTEGER_EC_POINT*` | 对端公钥的椭圆曲线点 | L19 声明；L41 存入 `owe->peer_pub_key` |
| `ec_group_bi` | `EC_GROUP_INFO_BI*` | 椭圆曲线群组信息（大整数版） | L20 从 `owe->group_info_bi` 转型 |
| `ret` | `UINT` | 返回值，0=失败，1=成功 | L21 初始化 0；L43 置 1 |

**调用链**：

```
owe_process_peer_pubkey
  ├── L24: ecc_point_free(&owe->peer_pub_key)      ← 释放旧的 peer_pub_key（首次为 NULL，安全）
  ├── L26: ecc_point_init(&peer_pub_point)          ← 分配新的 EC 点结构
  │        定义: ecc.c:213-229
  │        → os_alloc_mem(NULL, ..., sizeof(BIG_INTEGER_EC_POINT))
  │        → 分配失败则 panic()（内核崩溃），无优雅降级
  ├── L27-29: SAE_BN_BIN2BI → BigInteger_Bin2BI()  ← 将二进制公钥转为 BN
  ├── L31: SAE_BN_COPY → BigInteger_Copy()         ← x 坐标复制到点的 x
  ├── L33-34: while(peer_pub_point->y == NULL)
  │       ecc_point_find_by_x()                     ← 通过 x 求 y
  │       └── 定义: ecc.c:1008-1044
  │           ├── y² = x³ + ax + b 求解
  │           ├── SAE_BN_IS_QUADRATIC_RESIDE()      ← 判断 y 是否存在
  │           └── SAE_BN_MOD_SQRT()                 ← 开平方求 y
  │       while 循环：若 y 为 NULL 则重试（理论上最多 2 次）
  ├── L36-39: ecc_point_is_on_curve() == FALSE → goto err
  │       └── 定义: ecc.c:898-940
  │           y² ≡ x³+ax+b (mod p) 验证
  │           同时校验 y 和 p-y 两种情况
  ├── L40: SAE_ECC_SET_Z_TO_1 → ecc_point_set_z_to_one()
  │       └── 定义: ecc.c:730-737: z=1, z_is_one=1
  ├── L41: owe->peer_pub_key = peer_pub_point       ← 保存到 OWE_INFO
  └── L43: ret = 1
```

**错误路径**（L36-38→L45）：
- 若点不在曲线上，记录 DBG_LVL_ERROR 日志，跳转到 err
- L46-48：释放 `peer_pubkey_bn`（不为 NULL 则 `SAE_BN_FREE`）
- 返回 0

**关键观察**：
- `while(peer_pub_point->y == NULL)` 循环（L33）没有上限，若 `ecc_point_find_by_x` 总是返回 `!need_res_y`（即返回 0），会无限循环
- `ecc_point_find_by_x` 的第三个参数是 `SAE_BN **res_y`（OUT），第四个参数 `need_res_y=TRUE` 时需要 y 才计算。`while` 条件为 `y == NULL`，但当 `find_by_x` 返回 0（has_y=FALSE）时，y 保持 NULL，循环永不退出
- 第一次调用 `find_by_x` 时 `*res_y` 未初始化（`peer_pub_point->y` 为 NULL），但 `find_by_x` 会将结果通过 `SAE_BN_COPY(res, res_y)` 写入 `*res_y`，若 `has_y=FALSE` 则 `*res_y` 不变仍为 NULL
- **潜在风险**：ECC 群组参数错误或对端公钥非有效 x 坐标时，此 `while` 是硬循环

---

### 3.3 `owe_calculate_secret()` — L52~L76

| 项目 | 内容 |
|------|------|
| 声明 | `INT owe_calculate_secret(OWE_INFO *owe, SAE_BN **secret)` |
| 语义 | ECDH：计算共享秘密 `secret = peer_pub * priv_key` |
| 调用关系 | 被 L228 `process_ecdh_element` 调用；头文件 `owe_cmm.h:46` 声明 |

**调用链**：

```
owe_calculate_secret
  ├── L60: ECC_POINT_MUL → ecc_point_mul_windowed()  ← 核心 ECDH 乘法
  │       └── 定义: ecc.c:810-872
  │           ├── 预处理查找表 p[0..W_POW/2-1] ← 窗口法预计算
  │           ├── 标量分解为 W_POW 进制（W_POW=16）
  │           │   while 循环（L843-850）：SAE_BN_IS_ZERO / IS_ODD / MOD_DW / RSHIFT1
  │           └── 主循环（L854-860）：double-and-add
  │               ├── ecc_point_double(res, ...)
  │               └── ecc_point_add(res, p[...], ...)
  ├── L61: SAE_ECC_3D_to_2D → ecc_point_3d_to_2d()  ← Jacobian → 仿射坐标
  │       └── 定义: ecc.c:669-728
  │           若 z_is_one 已置位则跳过；否则 Z⁻¹ → Z⁻² → Z⁻³ → 转换
  ├── L63-66: secret_point == NULL 检查 → return 0
  ├── L69: SAE_BN_COPY(secret_point->x, secret)     ← 仅取 x 坐标作为共享秘密
  ├── L71-72: ecc_point_free(&secret_point)          ← 释放临时点
  └── L73-75: ret = 1 → return 1
```

**错误路径**：
- `secret_point == NULL`（L63）：ECC_POINT_MUL 返回 NULL 点 → 日志错误 → return 0
- `ecc_point_free`（L71）在 `secret_point` 非 NULL 时释放：L63 路径已直接 return，不会走到 L71，但 L63 处未释放资源

**内存观察**：
- L60 `ECC_POINT_MUL` 内部会动态分配点结构
- L61 `SAE_ECC_3D_to_2D` 内部分配多个临时 BN（Z_1, Z_2, Z_3, res_x, res_y, res_z），函数退出前全部释放
- L69 `SAE_BN_COPY` 是深拷贝，`*secret` 指向新分配的 BN
- L71-72 释放 `secret_point` 但不释放 `*secret`（调用者负责）

---

### 3.4 `get_owe_pub_key()` — L78~L81

```c
static BIG_INTEGER_EC_POINT *get_owe_pub_key(OWE_INFO *owe)
{   return (BIG_INTEGER_EC_POINT *)owe->pub_key;   }
```
- 纯转型函数，无校验无分配
- L251 被 `process_ecdh_element` 调用

---

### 3.5 `owe_calculate_pmkid()` — L83~L147

| 项目 | 内容 |
|------|------|
| 声明 | `static VOID owe_calculate_pmkid(OWE_INFO *owe, SAE_BN *my_pubkey, UCHAR *peer_pub, UCHAR type, UINT16 group, UCHAR *pmkid)` |
| 语义 | 根据 802.11-2016 12.12.4 计算 PMKID = Truncate-128(Hash(C | A)) |
| 类型 | `static`，仅 L259 `process_ecdh_element` 调用 |

**变量表**：

| 变量 | 类型 | 行号 | 说明 |
|------|------|------|------|
| `ec_group` | `EC_GROUP_INFO*` | L91/97 | 群组信息，确定 prime_len |
| `material` | `UCHAR*` | L92 | 本端公钥序列化缓冲区 |
| `material_length` | `UINT` | L93 | 实际序列化长度 |
| `_addr[2]` | `const UCHAR*[2]` | L94 | SHA 向量输入 |
| `_len[2]` | `INT[2]` | L95 | SHA 向量长度 |

**调用链**：

```
owe_calculate_pmkid
  ├── L99-103: os_alloc_mem(material, prime_len)     ← 分配序列化缓冲区
  │           失败则 goto err（return，无返回值）
  ├── L106-119: 按 type 分叉
  │   ├── SUBTYPE_ASSOC_REQ: C = peer_pub | A = my_pubkey
  │   ├── 其他(SUBTYPE_ASSOC_RSP): C = my_pubkey | A = peer_pub
  │   └── SAE_BN_BI2BIN_WITH_PAD → BigInteger_BI2Bin_with_pad()
  ├── L121-130: switch(group)
  │   ├── ECDH_GROUP_256 / default: rt_sha256_vector()
  │   ├── ECDH_GROUP_384: rt_sha384_vector()
  │   └── ECDH_GROUP_521: break（不计算 hash，仅占位）
  │   └── rt_sha256_vector 定义: crypt_sha2.c:614-628
  │       ├── 循环 num 次调用 RT_SHA256_Append
  │       └── RT_SHA256_End 输出
  ├── L132: hex_dump("OWE PMKID:", pmkid, LEN_PMKID)
  ├── L134-135: 释放旧 owe->pmkid（非 NULL 时）
  ├── L137-141: os_alloc_mem(owe->pmkid, LEN_PMKID)  ← 分配 PMKID 存储
  │           失败 goto err（之前已释放旧 pmkid，漏释放则泄漏）
  ├── L142: NdisMoveMemory(owe->pmkid, pmkid, LEN_PMKID)
  └── L144-146 err: if(material) os_free_mem(material)
```

**错误路径**：
- L99-102：`material` 分配失败 → goto err → err 处释放 material（NULL os_free_mem 安全）→ return（void 无返回值）
- L137-140：`owe->pmkid` 重新分配失败 → goto err → material 释放 → 此时 `owe->pmkid` 仍为 NULL，旧值已在 L134-135 被释放 → PMKID 丢失

**关键观察**：
- L106 `type == SUBTYPE_ASSOC_REQ`：注意此分支第一个 if 中 `type` 的比较是 `SUBTYPE_ASSOC_REQ`，而非 `SUBTYPE_ASSOC_RSP`，且该文件未定义这些常量，应来自外部头文件
- L121：`ECDH_GROUP_521` case 仅 break，不计算任何 hash，但 pmkid 缓冲区未被清零——这可能是一个问题
- L137-141：若 `os_alloc_mem` 失败，`owe->pmkid` 仍为 NULL（已在 L135 释放），后续引用 `owe->pmkid` 会解引用 NULL 指针

---

### 3.6 `process_ecdh_element()` — L149~L316

| 项目 | 内容 |
|------|------|
| 声明 | `INT process_ecdh_element(struct _RTMP_ADAPTER *ad, struct _MAC_TABLE_ENTRY *entry, EXT_ECDH_PARAMETER_IE *ext_ie_ptr, UCHAR ie_len, UCHAR type)` |
| 语义 | **核心函数**：处理收到的 ECDH 参数 IE，执行 ECDH 密钥交换并派生 PMK |
| 返回 | `MLME_SUCCESS`（0）/ `MLME_FINITE_CYCLIC_GROUP_NOT_SUPPORTED`（特定错误码）/ `MLME_UNSPECIFY_FAIL` |
| 调用者 | `owe_pmkid_ecdh_process`（L488-492），间接被 AP/STA 关联流程调用 |

**变量表**（L156~L171）：

| 变量 | 类型 | 行号 | 说明 |
|------|------|------|------|
| `owe` | `OWE_INFO*` | L156 | 指向 entry->SecConfig.owe |
| `peer_group` | `UINT16` | L157 | 对端 ECDH 群组 ID |
| `remain_len` | `UCHAR` | L158 | IE 中 ECDH 参数剩余长度 |
| `pos` | `UCHAR*` | L159 | 遍历指针 |
| `peer_pub` | `UCHAR*` | L160 | 对端公钥二进制，堆分配 |
| `secret` | `SAE_BN*` | L161 | 共享秘密 BN |
| `hkey` | `UCHAR*` | L162 | HMAC 密钥材料 |
| `my_pubkey` | `BIG_INTEGER_EC_POINT*` | L163 | 本端公钥点 |
| `ec_group` | `EC_GROUP_INFO*` | L164 | 群组信息 |
| `hkey_length` | `UINT` | L165 | HMAC 密钥材料长度 |
| `sec_buf` | `UCHAR*` | L166 | 共享秘密序列化缓冲区 |
| `sec_length` | `UINT` | L167 | 序列化长度 |
| `prk` | `UCHAR[SHA512_DIGEST_SIZE]` | L168 | 伪随机密钥（栈上） |
| `pmkid` | `UCHAR[SHA512_DIGEST_SIZE]` | L168 | PMKID（栈上） |
| `hash_len` | `UCHAR` | L169 | hash 长度 |
| `ret` | `BOOLEAN` | L171 | 返回值，默认 MLME_SUCCESS |

**完整调用链**：

```
process_ecdh_element
  ├── L173-174: 空 IE 检查 → 直接 return MLME_SUCCESS
  │             ext_ie_id==0 && length==0 视为空 IE
  │
  ├── L176-179: 解析 group 字段
  │   └── GET_LE16() 从小端读取 peer_group
  │
  ├── L180-196: 群组校验 + 密钥派生算法选择
  │   ├── peer_group ∉ {256,384,521} → owe->last_try_group = 0
  │   ├── peer_group == ECDH_GROUP_521 →
  │   │       sec_config->key_deri_alg = SEC_KEY_DERI_SHA512
  │   │       return MLME_FINITE_CYCLIC_GROUP_NOT_SUPPORTED
  │   │       ← 注意：返回值表示"有限循环群不支持"，但 521 是椭圆曲线群
  │   │         语义上可能只是暂不支持，但仍返回特定错误码
  │   ├── peer_group == ECDH_GROUP_384 →
  │   │       sec_config->key_deri_alg = SEC_KEY_DERI_SHA384
  │   └── peer_group == ECDH_GROUP_256 / default →
  │           sec_config->key_deri_alg = SEC_KEY_DERI_SHA256
  │
  ├── L202-203: last_try_group == 0 → return MLME_FINITE_CYCLIC_GROUP_NOT_SUPPORTED
  │
  ├── L205-206: pos 后移 2 字节（跳过 group 字段），remain_len 减 2
  │
  ├── L208-212: init_owe_group(owe, peer_group)
  │   └── 成功则继续，失败 return MLME_UNSPECIFY_FAIL
  │
  ├── L214-218: os_alloc_mem(peer_pub, remain_len) ← 对端公钥缓冲区
  │             失败 return MLME_UNSPECIFY_FAIL
  ├── L219:     NdisMoveMemory(peer_pub, pos, remain_len)
  │
  ├── L220-225: owe_process_peer_pubkey(owe, peer_pub, remain_len)
  │             失败 → ret=MLME_UNSPECIFY_FAIL, goto LabelErr
  │
  ├── L227:     SAE_BN_INIT(&secret)
  ├── L228-233: owe_calculate_secret(owe, &secret)
  │             失败 → ret=MLME_UNSPECIFY_FAIL, goto LabelErr
  │
  ├── L235-241: os_alloc_mem(sec_buf, prime_len) ← 共享秘密序列化
  │             失败 goto LabelErr
  ├── L242:     SAE_BN_BI2BIN_WITH_PAD(secret, sec_buf, &sec_length, prime_len)
  │
  ├── L244-249: os_alloc_mem(hkey, prime_len + remain_len + 2) ← HMAC 密钥材料
  │             失败 goto LabelErr
  │
  ├── L251-257: get_owe_pub_key(owe) 取本端公钥
  │             NULL → goto LabelErr
  │
  ├── L259:     owe_calculate_pmkid(owe, my_pubkey->x, peer_pub, type, peer_group, pmkid)
  │
  ├── L261-280: 构造 HKDF 输入 (C | A | group)
  │   ├── SUBTYPE_ASSOC_REQ: hkey = peer_pub || my_pubkey->x || peer_group
  │   ├── SUBTYPE_ASSOC_RSP: hkey = my_pubkey->x || peer_pub || peer_group
  │   └── else: ret=MLME_UNSPECIFY_FAIL, goto LabelErr
  │
  ├── L281-300: 密钥派生（按群组分支）
  │   ├── ECDH_GROUP_256:
  │   │   ├── hash_len = SHA256_DIGEST_SIZE (32)
  │   │   ├── RT_HMAC_SHA256(hkey, hkey_length, sec_buf, sec_length, prk, hash_len)
  │   │   │   └── 定义: crypt_hmac.c:160-238
  │   │   │       HMAC(K, M) = H((K'⊕opad) || H((K'⊕ipad) || M))
  │   │   │       栈上分配 4 个指针（sha_ctx1/2, K0, Digest）
  │   │   │       分配失败 goto end（不返回错误，HMAC 无输出）
  │   │   └── HKDF_expand_sha256(prk, hash_len, "OWE Key Generation", 18, PMK, LEN_PMK)
  │   │       └── 定义: cmm_wpa.c:1218-1226
  │   │           └── hkdf_expand_cmm() 定义: cmm_wpa.c:1153-1214
  │   │               ├── get_mic_len_by_alg() 获取 MIC 长度
  │   │               ├── 迭代 T(i) = HMAC(secret, T(i-1) || info || i)
  │   │               └── 迭代上限 255，超限清零 return
  │   │
  │   ├── ECDH_GROUP_384:
  │   │   ├── hash_len = SHA384_DIGEST_SIZE (48)
  │   │   ├── RT_HMAC_SHA384(...)
  │   │   │   └── 定义: crypt_hmac.c:354-434
  │   │   └── HKDF_expand_sha384(prk, hash_len, "OWE Key Generation", 18, PMK, LEN_PMK_SHA384)
  │   │
  │   └── ECDH_GROUP_521: 本分支不存在（L188 已 return）
  │
  ├── L301-302: hex_dump("OWE PRK:", ...)和hex_dump("OWE PMK:", ...)
  │
  └── L304-315 LabelErr: 清理
      ├── L305-306: free sec_buf
      ├── L307-308: free hkey
      ├── L310-311: SAE_BN_FREE(&secret)
      ├── L312-313: free peer_pub
      └── L315: return ret
```

**错误路径汇总**（L304 LabelErr 之前的所有 goto）：

| 触发点 | 条件 | goto/return | LabelErr 时各指针状态 |
|--------|------|-------------|----------------------|
| L174 | 空 IE | return(0) | 未分配任何资源 |
| L188 | ECDH_GROUP_521 | return(ERR) | `key_deri_alg` 已改，但无资源分配 |
| L203 | last_try_group==0 | return(ERR) | 同上 |
| L211 | init_owe_group==0 | return(ERR) | 无分配 |
| L217 | peer_pub 分配失败 | return(ERR) | 无分配 |
| L225 | owe_process_peer_pubkey==0 | goto LabelErr | peer_pub ✓; secret✗; sec_buf✗; hkey✗ |
| L233 | owe_calculate_secret==0 | goto LabelErr | peer_pub✓; secret✓(init'd); sec_buf✗; hkey✗ |
| L241 | sec_buf 分配失败 | goto LabelErr | peer_pub✓; secret✓; sec_buf✗; hkey✗ |
| L249 | hkey 分配失败 | goto LabelErr | peer_pub✓; secret✓; sec_buf✓; hkey✗ |
| L257 | my_pubkey==NULL | goto LabelErr | peer_pub✓; secret✓; sec_buf✓; hkey✓ |
| L279 | type 既不是 ASSOC_REQ 也不是 ASSOC_RSP | goto LabelErr | 同上 |

**关键观察**：
- **ECDH_GROUP_521**（L186-188）：收到 521 群组时直接 return，不释放任何资源。`sec_config->key_deri_alg` 被修改为 `SEC_KEY_DERI_SHA512`，但函数返回错误码后调用方是否使用此值不确定
- **HKDF 标签硬编码**（L287/296）：固定字符串 `"OWE Key Generation"`（18 字节），符合 RFC 标准
- **PMK 长度**：L290 使用 `LEN_PMK`（对应 SHA256），L299 使用 `LEN_PMK_SHA384`（对应 SHA384）。这两个常量的定义不在本文件
- **栈缓冲区**：`prk` 和 `pmkid` 使用 `SHA512_DIGEST_SIZE`（64 字节）栈数组，足以容纳 SHA256/384 输出
- **`remain_len` 类型为 `UCHAR`**（L158），若 IE 中 ECDH 参数长度超过 255 字节会溢出截断——但 ECDH 256/384/521 的公钥长度分别为 32/48/66 字节，加上 group 字段后仍远小于 255，实际安全

---

### 3.7 `init_owe_group()` — L318~L349

| 项目 | 内容 |
|------|------|
| 声明 | `INT init_owe_group(OWE_INFO *owe, UCHAR group)` |
| 语义 | 初始化 OWE 的 EC 群组参数并生成密钥对 |
| 调用者 | `process_ecdh_element` L208（核心路径）

**调用链**：

```
init_owe_group
  ├── L320:     get_ecc_group_info(group)       ← 查全局数组 ec_groups[] 获取群组信息
  │             └── 定义: ecc.c:23-33: O(n) 遍历匹配 group_id
  ├── L321:     get_ecc_group_info_bi(group)    ← 查全局数组 ec_groups_bi[]
  │             └── 定义: ecc.c:35-...: 若首次使用，初始化 BN 参数
  │                 ├── 为 prime/order/a/b/gx/gy 做 SAE_BN_BIN2BI
  │                 ├── ecc_point_init(&generator)
  │                 └── 初始化 Montgomery 上下文
  ├── L324-325: owe->inited == TRUE → return 1（幂等保护）
  ├── L327-331: ec_group==NULL || ec_group_bi==NULL → goto err → return 0
  ├── L333-336: 若 owe->group_info / group_info_bi 为 NULL，填充缓存
  ├── L338-342: ecc_gen_key(ec_group_bi, &owe->priv_key, &owe->pub_key)
  │             └── 定义: ecc.c:1133-1183
  │                 ├── priv_key 分配或复用
  │                 ├── do-while 循环生成随机数直到非零（L1152-1158）
  │                 │   └── SAE_GET_RAND_RANGE → BigInteger_rand_range()
  │                 ├── pub_key 分配
  │                 ├── ECC_POINT_MUL(generator, priv_key, ...) → 公钥 = 生成元 × 私钥
  │                 └── SAE_ECC_3D_to_2D → 仿射坐标
  ├── L344:     owe->inited = TRUE
  └── L346-348: ret = 1 → return
```

**错误路径**：
- L327-331：`get_ecc_group_info` 返回 NULL → goto err → return 0（只释放局部变量，不涉及堆分配）
- L338：`ecc_gen_key` 返回 0 → goto err → return 0（`ecc_gen_key` 内部分配的 priv/pub 不会回写到 `owe`，但 `ecc_gen_key` 内部失败时其局部分配已在其内部分支中部分释放——注意 `ecc_gen_key` L1141-1148 若 `priv` 分配成功但随机数生成失败，`priv` 已通过 `*priv_key = priv` 回写到调用者入参，但外层 `init_owe_group` 的 err 分支不会释放它）

**幂等设计**：L324 检查 `inited`，同一 `OWE_INFO` 多次调用只初始化一次，后续直接 return 1

---

### 3.8 `build_owe_dh_ie()` — L351~L404

| 项目 | 内容 |
|------|------|
| 声明 | `INT build_owe_dh_ie(struct _RTMP_ADAPTER *ad, struct _MAC_TABLE_ENTRY *pentry, UCHAR *buf, UCHAR group)` |
| 语义 | 构建 ECDH 参数 IE 填入 `buf` |
| 返回 | 构造的 IE 长度（extend_length），失败时返回 0（err 路径未设 ret，fallthrough 到 L399 err:） |
| 调用者 | AP 关联流程（ap_mgmt_assoc.c）/ STA 关联流程（sta_mgmt_assoc.c） |

**调用链**：

```
build_owe_dh_ie
  │ 前提: owe->group_info / group_info_bi / pub_key 已由 init_owe_group 初始化
  │
  ├── L369-372: 指针赋值
  │
  ├── L374-378: os_alloc_mem(pub_buf, prime_len) ← 分配公钥序列化缓冲区
  │             失败 → goto err → L400-401 free(pub_buf) → return extend_length(0)
  │
  ├── L379:     SAE_BN_BI2BIN_WITH_PAD(pub_key->x, pub_buf, &pub_buf_length, prime_len)
  │
  ├── L381-396: 组装 IE 帧：
  │   偏移  字段      长度    值
  │   0     IE         1      IE_WLAN_EXTENSION
  │   1     IE Length  1      1 + 2 + prime_len
  │   2     Ext IE ID  1      IE_EXTENSION_ID_ECDH
  │   3     Group      2      group (UINT16)
  │   5     Public Key prime_len  pub_buf
  │
  ├── L397:     hex_dump("ECDH parameter:", ...)
  │
  └── L399-404 err: free(pub_buf); return extend_length
```

**错误路径**：
- L374-378：`os_alloc_mem` 失败 → goto err → L400 `if(pub_buf)` free（pub_buf==NULL 安全）→ return 0
- `buf` 由调用者提供，本函数不负责边界检查——调用者需确保 `buf` 至少有 `1 + 1 + 1 + 2 + prime_len` 字节

---

### 3.9 `deinit_owe_group()` — L406~L434

| 项目 | 内容 |
|------|------|
| 声明 | `INT deinit_owe_group(OWE_INFO *owe)` |
| 语义 | 释放 OWE 相关 EC 点、私钥、PMKID，重置状态 |
| 返回 | 恒为 0 |
| 调用者 | AP 断开流程（ap_mgmt_assoc.c / cmm_wpa.c） |

**清理顺序**：
```
L408-411:  ecc_point_free(&owe->peer_pub_key)    ← 释放对端公钥点
L412-415:  ecc_point_free(&owe->pub_key)          ← 释放本端公钥点
L416-419:  SAE_BN_FREE(&owe->priv_key)            ← 释放私钥 BN
L421-424:  os_free_mem(owe->pmkid)                ← 释放 PMKID
L427-428:  指针置 NULL
L430-431:  last_try_group=0, inited=FALSE
L433:      return 0
```

**关键观察**：
- `ecc_point_free`（ecc.c:232-243）：释放 x/y/z 三个 BN 后 `os_free_mem` 释放结构体本身，并将入参指针置 NULL（通过 `**ec_point_res`）
- `SAE_BN_FREE`：根据编译配置调用 `Bignum_Free` 或 `BigInteger_Free`
- 每个清理步骤都检查了非 NULL 条件，空指针安全

---

### 3.10 `owe_pmkid_ecdh_process()` — L436~L496（`#ifdef CONFIG_AP_SUPPORT`）

| 项目 | 内容 |
|------|------|
| 声明 | `USHORT owe_pmkid_ecdh_process(RTMP_ADAPTER *pAd, MAC_TABLE_ENTRY *pEntry, UCHAR *rsn_ie, UCHAR rsn_ie_len, EXT_ECDH_PARAMETER_IE *ecdh_ie, UCHAR ecdh_ie_length, PUINT8 pPmkid, UINT8 *pmkid_count, UCHAR type)` |
| 语义 | AP 侧 PMKID 缓存匹配 + 条件 ECDH 流程 |
| 类型 | 非 static，头文件声明 `owe_cmm.h:49-58`，受 `#ifdef CONFIG_AP_SUPPORT` 保护 |
| 调用者 | `ap_mgmt_assoc.c` 关联流程 |

**调用链**：

```
owe_pmkid_ecdh_process
  │ 变量: pPmkid, CacheIdx, cache_check, peer_mac, own_mac, is_mlo_connect
  │
  ├── L455-458: WPA_ExtractSuiteFromRSNIE(rsn_ie, rsn_ie_len, PMKID_LIST, pmkid_count)
  │             ← 从 RSN IE 中提取 PMKID 列表
  │             返回值 pPmkid: 指向提取的 PMKID 或 NULL
  │
  ├── L459-485: if (pPmkid != NULL)  ← 对端发来了 PMKID
  │   ├── L461-465（#ifdef DOT11_EHT_BE）:
  │   │   MLO 连接时用 MLD 地址替代 BSSID/STA MAC
  │   ├── L467-473: RTMPSearchPMKIDCache() 搜索 PMKID 缓存
  │   │   └── 返回 cache_check: ≥0 命中且返回索引；-1 未命中
  │   ├── L475-483: 检查命中且匹配
  │   │   ├── 命中且匹配 → store_pmkid_cache_in_sec_config()
  │   │   └── 未命中或不匹配 → need_process_ecdh_ie = TRUE
  │   └── L484-485: pPmkid == NULL → need_process_ecdh_ie = TRUE
  │
  ├── L487-493: if (need_process_ecdh_ie == TRUE)
  │             process_ecdh_element(pAd, pEntry, ecdh_ie, ecdh_ie_length, type)
  │
  └── L494:     return ret
```

**参数传递问题**：
- L452 声明 `UCHAR *peer_mac = pEntry->Addr;` 但 L455 的 `pPmkid = WPA_ExtractSuiteFromRSNIE(...)` 覆盖了 `pPmkid` 形参（形参 `PUINT8 pPmkid` 在 L447）
- 函数形参 `UINT8 *pmkid_count` 和局部 `UINT32 CacheIdx` 命名风格不一致
- 形参 `pPmkid` 被函数内的局部赋值覆盖，但该形参在函数外未被使用（纯输出参数？实际未使用）

**错误路径**：
- 主要错误由 `process_ecdh_element` 返回，直接传递
- 本函数不分配内存，无清理路径

---

### 3.11 `extract_pair_owe_bss_info()` — L498~L534

| 项目 | 内容 |
|------|------|
| 声明 | `BOOLEAN extract_pair_owe_bss_info(UCHAR *owe_vendor_ie, UCHAR owe_vendor_ie_len, UCHAR *pair_bssid, UCHAR *pair_ssid, UCHAR *pair_ssid_len, UCHAR *pair_ch)` |
| 语义 | 从 OWE 过渡 IE 中解析配对 BSS 信息（BSSID, SSID, 信道） |
| 返回 | TRUE=解析成功 / FALSE=长度校验失败 |

**解析逻辑**：

```
extract_pair_owe_bss_info
  │ owe_vendor_ie 布局: [BSSID(6)][SSID_LEN(1)][SSID(N)][CH(1)] ← 可选
  │
  ├── L508: local_ssid_len = owe_vendor_ie[MAC_ADDR_LEN]  ← SSID 长度
  ├── L510: at_least_length = local_ssid_len + MAC_ADDR_LEN + 1
  │
  ├── L514-518: 长度校验
  │   ├── owe_vendor_ie_len < (local_ssid_len + MAC_ADDR_LEN) → ret=FALSE, goto end
  │   └── owe_vendor_ie_len > at_least_length → has_band_ch_info = TRUE
  │
  ├── L520-522: 复制 BSSID（6 字节），跳过 SSID_LEN，复制 SSID
  ├── L524:     *pair_ssid_len = local_ssid_len
  ├── L526-530: 若 has_band_ch_info，读取信道字节
  └── L532-533: return ret
```

**错误路径**：
- L514-516：长度不足（IE 小于 BSSID + SSID 最小要求）→ ret = FALSE → goto end → return FALSE
- 无堆分配，无内存问题
- **潜在问题**：L508 直接从 offet MAC_ADDR_LEN 处读取 `local_ssid_len` 前未校验 `owe_vendor_ie_len` 是否大于等于 `MAC_ADDR_LEN + 1`，若 IE 长度刚好为 6（仅有 BSSID），读取 `owe_vendor_ie[6]` 越界。但 L514 的 `owe_vendor_ie_len < (local_ssid_len + MAC_ADDR_LEN)` 会在 `local_ssid_len` 读取后校验，无法防止越界读取本身

---

### 3.12 `wext_send_owe_trans_chan_event()` — L536~L574（`#ifdef CONFIG_STA_SUPPORT`）

| 项目 | 内容 |
|------|------|
| 声明 | `void wext_send_owe_trans_chan_event(PNET_DEV net_dev, UCHAR event_id, UCHAR *pair_bssid, UCHAR *pair_ssid, UCHAR *pair_ssid_len, UCHAR *pair_band, UCHAR *pair_ch)` |
| 语义 | STA 侧：构造并发送 OWE 过渡信道变更事件到上层 |
| 返回 | void |
| 调用者 | STA 管理关联流程（sta.c） |

**调用链**：

```
wext_send_owe_trans_chan_event
  ├── L549-550: buflen = sizeof(owe_event) + sizeof(owe_trans_channel_change_info)
  │            os_alloc_mem(NULL, &buf, buflen)
  ├── L551-552: buf == NULL 直接 return（分配失败静默退出）
  ├── L553:     NdisZeroMemory(buf, buflen)
  ├── L554-557: 填充 event_data 头部
  ├── L558:     NdisCopyMemory(ifname, RtmpOsGetNetDevName(net_dev), IFNAMSIZ)
  │            ← 注意：L558-559 两次复制 ifname，似乎为重复代码（bug?）
  ├── L560-568: 复制可选的 pair_bssid/pair_ssid/pair_band/pair_ch（指针非 NULL 时）
  ├── L570-571: RtmpOSWrielessEventSend(net_dev, RT_WLAN_EVENT_CUSTOM,
  │                                      OID_802_11_OWE_TRANS_EVENT, ...)
  └── L572:     os_free_mem(buf)
```

**关键观察**：
- **L558-559**：`NdisCopyMemory(ifname, ..., IFNAMSIZ)` 连续执行两次，语义相同，可能是复制粘贴 bug，但结果正确（无副作用）
- **内存**：堆分配 `buf`，发送事件后立即释放。`RtmpOSWrielessEventSend` 是否异步持有该缓冲区？从代码看是同步调用，释放安全
- **L551**：`os_alloc_mem` 失败直接 return，不发送事件，静默失败

---

## 4. 数据结构汇总

### `OWE_INFO`（`owe_cmm.h:20-29`）
```c
typedef struct owe_info {
    VOID *group_info;          // EC_GROUP_INFO*（非 BI 版，用于序列化长度等）
    VOID *group_info_bi;       // EC_GROUP_INFO_BI*（大整数版，用于计算）
    VOID *peer_pub_key;        // BIG_INTEGER_EC_POINT* 对端公钥点
    VOID *pub_key;             // BIG_INTEGER_EC_POINT* 本端公钥点
    SAE_BN *priv_key;          // 本端私钥 BN
    UCHAR last_try_group;      // 最后尝试的群组（0=不支持）
    BOOLEAN inited;            // 是否已初始化
    UCHAR *pmkid;              // 堆分配的 PMKID（LEN_PMKID 字节）
} OWE_INFO;
```

### `EXT_ECDH_PARAMETER_IE`（`owe_cmm.h:12-18`）
```c
typedef struct GNU_PACKED _EXT_ECDH_PARAMETER_IE {
    UCHAR ext_ie_id;           // IE_WLAN_EXTENSION
    UCHAR length;              // IE body 长度
    UCHAR ext_id_ecdh;         // IE_EXTENSION_ID_ECDH
    UINT16 group;              // ECDH 群组（256/384/521）
    UCHAR public_key[128];     // 公钥值（定长 128 字节，实际使用按 length 截取）
} EXT_ECDH_PARAMETER_IE;
```

---

## 5. 宏展开追踪

| 宏名 | 展开（`!RT_CFG80211_SUPPORT` / `!DOT11_SAE_OPENSSL_BN` 分支） | 定义位置 |
|------|---------|----------|
| `SAE_BN` | `BIG_INTEGER` | sae_cmm.h:59 |
| `SAE_BN_INIT` | `BigInteger_Init()` | sae_cmm.h:61 |
| `SAE_BN_FREE` | `BigInteger_Free()` | sae_cmm.h:62 |
| `SAE_BN_COPY` | `BigInteger_Copy()` | sae_cmm.h:66 |
| `SAE_BN_BIN2BI` | `BigInteger_Bin2BI()` | sae_cmm.h:67 |
| `SAE_BN_BI2BIN_WITH_PAD` | `BigInteger_BI2Bin_with_pad()` | sae_cmm.h:68-69 |
| `SAE_BN_MOD_SQRT` | `BigInteger_Mod_Sqrt()` | sae_cmm.h:92 |
| `SAE_BN_MOD_SQR` | `BigInteger_Mod_Square()` | sae_cmm.h:91 |
| `SAE_BN_MOD_ADD` | `BigInteger_Mod_Add()` | sae_cmm.h:85 |
| `SAE_BN_MOD_SUB` | `BigInteger_Mod_Sub()` | sae_cmm.h:86 |
| `SAE_BN_MOD_MUL` | `BigInteger_Mod_Mul()` | sae_cmm.h:89 |
| `SAE_BN_IS_ZERO` | `BigInteger_is_zero()` | sae_cmm.h:72 |
| `SAE_BN_IS_ODD` | `BigInteger_is_odd()` | sae_cmm.h:74 |
| `SAE_BN_RSHIFT1` | `BigInteger_Shift_Right1()` | sae_cmm.h:75 |
| `SAE_BN_MOD_DW` | `BigInteger_Mod_DW()` | sae_cmm.h:94 |
| `SAE_BN_UCMP` | `BigInteger_UnsignedCompare()` | sae_cmm.h:71 |
| `SAE_BN_MOD_SUB_QUICK` | `BigInteger_Mod_Sub_quick()` | sae_cmm.h:88 |
| `SAE_BN_GET_LEN` | `BigInteger_getlen()` | sae_cmm.h:70 |
| `SAE_BN_IS_QUADRATIC_RESIDE` | `BigInteger_is_quadratic_residue()` | sae_cmm.h:78 |
| `SAE_BN_RELEASE_BACK_TO_POOL` | `release_temporal_usage_big_interger()` | sae_cmm.h:65 |
| `SAE_GET_RAND_RANGE` | `BigInteger_rand_range()` | sae_cmm.h:100 |
| `ECC_POINT_MUL` | `ecc_point_mul_windowed()` | sae_cmm.h:177 |
| `SAE_ECC_3D_to_2D` | `ecc_point_3d_to_2d()` | sae_cmm.h:106 |
| `SAE_ECC_SET_Z_TO_1` | `ecc_point_set_z_to_one()` | sae_cmm.h:107 |
| `GET_LE16` | `(a[1]<<8)\|a[0]` | owe.c L11-14 |

---

## 6. 关键行号索引

| 行号 | 内容 | 类别 |
|------|------|------|
| L1 | `#ifdef CONFIG_OWE_SUPPORT` | 编译开关 |
| L8 | `OWE_TRANS_OUI[]` 定义 | 全局变量 |
| L16 | `owe_process_peer_pubkey` | static 函数 |
| L33-34 | `while(y==NULL) find_by_x` | 潜在无限循环 |
| L52 | `owe_calculate_secret` | 函数定义 |
| L60 | `ECC_POINT_MUL` ECDH 核心乘法 | 计算 |
| L83 | `owe_calculate_pmkid` | static 函数 |
| L99 | `os_alloc_mem(material)` 分配 | 内存分配 |
| L106 | `type==SUBTYPE_ASSOC_REQ` 条件分支 | 条件编译 |
| L121-130 | `switch(group)` SHA 选择 | 算法选择 |
| L149 | `process_ecdh_element` 核心函数 | 函数定义 |
| L173 | 空 IE 检查 `return MLME_SUCCESS` | 错误路径 |
| L180-196 | 群组校验 | 错误路径 |
| L208 | `init_owe_group` 调用 | 调用链 |
| L220 | `owe_process_peer_pubkey` 调用 | 调用链 |
| L228 | `owe_calculate_secret` 调用 | 调用链 |
| L259 | `owe_calculate_pmkid` 调用 | 调用链 |
| L281-300 | HKDF 密钥派生 | 核心计算 |
| L304 | `LabelErr` 清理标签 | 错误路径 |
| L318 | `init_owe_group` | 函数定义 |
| L338 | `ecc_gen_key` 密钥生成 | 关键调用 |
| L351 | `build_owe_dh_ie` | 函数定义 |
| L374 | `os_alloc_mem(pub_buf)` | 内存分配 |
| L406 | `deinit_owe_group` | 函数定义 |
| L436 | `owe_pmkid_ecdh_process` (CONFIG_AP_SUPPORT) | 函数定义 |
| L455 | `WPA_ExtractSuiteFromRSNIE` PMKID 提取 | 调用链 |
| L467 | `RTMPSearchPMKIDCache` 缓存搜索 | 调用链 |
| L498 | `extract_pair_owe_bss_info` | 函数定义 |
| L536 | `wext_send_owe_trans_chan_event` (CONFIG_STA_SUPPORT) | 函数定义 |
| L558-559 | 重复 ifname 复制 | 疑似 bug |
| L575 | `#endif RT_CFG80211_SUPPORT` | 编译开关结束 |
| L576 | `#endif CONFIG_OWE_SUPPORT` | 编译开关结束 |

---

## 7. 发现的问题与风险

### 7.1 潜在无限循环（L33-34）
```
while (peer_pub_point->y == NULL)
    ecc_point_find_by_x(ec_group_bi, peer_pub_point->x, &peer_pub_point->y, TRUE);
```
当 `ecc_point_find_by_x` 返回 0（点不存在曲线上）时，`*peer_pub_point->y` 保持 NULL，循环永不退出。在恶意或异常公钥输入时导致软锁。

### 7.2 越界读风险（L508）
```
UCHAR local_ssid_len = *(owe_vendor_ie + MAC_ADDR_LEN);
```
在未校验 `owe_vendor_ie_len` 是否大于 `MAC_ADDR_LEN` 之前就从偏移 6 处读取 SSID 长度。若 IE 长度为 6（仅有 BSSID），此处的读操作越界。

### 7.3 重复代码（L558-559）
```
NdisCopyMemory(owe_tran_ch_data->ifname, RtmpOsGetNetDevName(net_dev), IFNAMSIZ);
NdisCopyMemory(owe_tran_ch_data->ifname, RtmpOsGetNetDevName(net_dev), IFNAMSIZ);
```
第二行是冗余操作，无实际效果。

### 7.4 ECDH_GROUP_521 处理（L186-188）
收到 521 群组时直接返回 `MLME_FINITE_CYCLIC_GROUP_NOT_SUPPORTED`，但已修改了 `sec_config->key_deri_alg = SEC_KEY_DERI_SHA512`。调用方可能认为行为不一致。

### 7.5 `owe_pmkid_ecdh_process` 形参覆盖（L452 vs L455）
形参 `PUINT8 pPmkid`（L447）被局部赋值覆盖（L455），该形参在函数输入时带有调用者值，但函数内未使用该输入值。若调用者期望该参数作为输出，则功能错误。

### 7.6 `owe_calculate_pmkid` PMKID 分配失败导致空指针（L137-141）
L134-135 释放旧 `owe->pmkid`，L137-141 分配新缓冲区失败 goto err，此时 `owe->pmkid` 为 NULL。后续代码若引用 `owe->pmkid` 将解引用空指针。

### 7.7 非对称错误清理（`process_ecdh_element` LabelErr）
`SAE_BN_INIT(&secret)` 在 L227，而 `sec_buf` 和 `hkey` 的分配在 L236 和 L244。LabelErr 的释放逻辑（L305-313）对所有指针都做了 `if(ptr)` 检查后释放，正确。

### 7.8 `build_owe_dh_ie` 失败返回值（L399-403）
err 路径不设置 `extend_length` 为负或错误码，直接 return 0（调用者可将其解释为 "IE 长度为 0"）。调用方需同时检查返回值是否为 0 作为失败信号。

---

## 8. 外部依赖关系

| 文件 | 依赖方向 | 提供的符号 |
|------|----------|------------|
| `owe_cmm.h` | ← 被包含 | 结构体定义、函数声明 |
| `ecc.h` | ← 被包含 | ECC 函数声明 |
| `crypt_sha2.h` | ← 被包含 | `rt_sha256_vector`, `rt_sha384_vector` |
| `sae_cmm.h` | ← 间接（通过 `owe_cmm.h`） | SAE_BN 宏系、ECC_POINT_MUL 等 |
| `ecc.c` | 调用 → | `ecc_point_*` 系列, `get_ecc_group_info*`, `ecc_gen_key` |
| `crypt_sha2.c` | 调用 → | `rt_sha256_vector`, `rt_sha384_vector` |
| `crypt_hmac.c` | 调用 → | `RT_HMAC_SHA256`, `RT_HMAC_SHA384` |
| `cmm_wpa.c` | 调用 → | `HKDF_expand_sha256`, `HKDF_expand_sha384` |
| （外部） | 调用 → | `WPA_ExtractSuiteFromRSNIE`, `RTMPSearchPMKIDCache`, `store_pmkid_cache_in_sec_config` |
| （外部 OS 抽象层） | 调用 → | `os_alloc_mem`, `os_free_mem`, `NdisMoveMemory`, `NdisZeroMemory`, `NdisCopyMemory` |

---

## 9. 条件编译分支覆盖

| #ifdef/#ifndef | 行域 | 覆盖路径 |
|----------------|------|----------|
| `#ifdef CONFIG_OWE_SUPPORT` | L1~L576 | 整体文件开关 |
| `#ifndef RT_CFG80211_SUPPORT` | L2~L575 | 非 cfg80211 模式（本文件体积） |
| `#ifdef CONFIG_AP_SUPPORT` | L436~L496 | `owe_pmkid_ecdh_process` |
| `#ifdef DOT11_EHT_BE` | L461~L465 | MLO 地址覆盖 |
| `#ifdef CONFIG_STA_SUPPORT` | L536~L574 | `wext_send_owe_trans_chan_event` |

---

## 10. 总结表

| 函数名 | 行号 | 类型 | 调用者 | 复杂度 | 关键资源 | 风险等级 |
|--------|------|------|--------|--------|----------|----------|
| `GET_LE16` | 11 | static inline | process_ecdh_element | O(1) | 无 | 低 |
| `owe_process_peer_pubkey` | 16 | static | process_ecdh_element | O(n) 曲线运算 | EC 点、BN | **高**（无限循环） |
| `owe_calculate_secret` | 52 | 全局 | process_ecdh_element | O(n) ECDH 乘法 | EC 点、BN | 中 |
| `get_owe_pub_key` | 78 | static | process_ecdh_element | O(1) | 无 | 低 |
| `owe_calculate_pmkid` | 83 | static | process_ecdh_element | O(1) SHA+分配 | 堆内存 pmkid | **高**（空指针） |
| `process_ecdh_element` | 149 | 全局 | owe_pmkid_ecdh_process | O(n) 完整 ECDH | 多个堆缓冲区 | 中 |
| `init_owe_group` | 318 | 全局 | process_ecdh_element | O(n) ECC 初始化 | EC 点、BN、随机数 | 中 |
| `build_owe_dh_ie` | 351 | 全局 | AP/STA 关联流程 | O(1) 帧构造 | 堆内存 pub_buf | 低 |
| `deinit_owe_group` | 406 | 全局 | AP 断开流程 | O(1) | 多级释放 | 低 |
| `owe_pmkid_ecdh_process` | 436 | 全局（AP） | ap_mgmt_assoc | O(n) 缓存+ECDH | 无直接分配 | 中（形参问题） |
| `extract_pair_owe_bss_info` | 498 | 全局 | BSS 扫描流程 | O(1) | 无 | **高**（越界读） |
| `wext_send_owe_trans_chan_event` | 536 | 全局（STA） | sta.c | O(1) | 堆内存 event buf | 低（重复代码） |

**风险等级说明**：
- **高**：可能导致崩溃、数据损坏或安全漏洞
- **中**：逻辑问题或资源管理不当，特定条件下触发
- **低**：风格/冗余问题，不影响运行正确性
