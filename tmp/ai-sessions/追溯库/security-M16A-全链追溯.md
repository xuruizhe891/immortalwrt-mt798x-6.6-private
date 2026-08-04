# security/M16A 全链追溯报告

## 文件清单

| 文件 | 行数 | 路径 |
|------|------|------|
| crypt_hmac.c | 829 | `common/security/crypt_hmac.c` |
| crypt_md5.c | 348 | `common/security/crypt_md5.c` |
| crypt_sha2.c | 1130 | `common/security/crypt_sha2.c`（被调方，追溯） |
| crypt_hmac.h | 124 | `include/common/security/crypt_hmac.h`（API声明） |
| crypt_sha2.h | 177 | `include/common/security/crypt_sha2.h`（SHA结构体/宏） |
| crypt_md5.h | 76 | `include/common/security/crypt_md5.h`（MD5结构体/宏） |

---

## 1. crypt_hmac.c — 全链分析

### 1.1 编译条件守卫

```
第15行: #ifndef RT_CFG80211_SUPPORT
...全部代码...
第827行: #endif /*#ifndef RT_CFG80211_SUPPORT*/
```

> 当定义了 `RT_CFG80211_SUPPORT` 时整个文件被跳过。条件编译仅此一个分支。

---

### 1.2 函数一览

| 函数名 | 行号 | 条件宏 | 参数摘要 | 返回值 |
|--------|------|--------|----------|--------|
| RT_HMAC_SHA1 | 54-136 | SHA1_SUPPORT | Key,KeyLen,Message,MessageLen → MAC,MACLen | void（通过MAC[]输出） |
| RT_HMAC_SHA256 | 160-240 | SHA256_SUPPORT | 同上 | void |
| RT_HMAC_SHA256_VECTOR | 242-330 | SHA256_SUPPORT | key,key_len,element_num,message[],message_len[] → mac,mac_len | void |
| RT_HMAC_SHA384 | 354-434 | SHA384_SUPPORT | Key,KeyLen,Message,MessageLen → MAC,MACLen | void |
| RT_HMAC_SHA384_VECTOR | 436-524 | SHA384_SUPPORT | 同Vector模式 | void |
| RT_HMAC_SHA512 | 548-629 | SHA512_SUPPORT | Key,KeyLen,Message,MessageLen → MAC,MACLen | void |
| RT_HMAC_SHA512_VECTOR | 631-719 | SHA512_SUPPORT | 同Vector模式 | void |
| RT_HMAC_MD5 | 743-823 | MD5_SUPPORT | Key,KeyLen,Message,MessageLen → MAC,MACLen | void |

> **VECTOR变体**（SHA256/384/512）：输入为多个分散消息段（`message[]`数组+`message_len[]`数组），先拼接K0再逐个Append分片，最后通过 `rt_sha*_vector()` 一次完成哈希。`_addr[6]` / `_len[6]` 表明最多支持6个分片。

---

### 1.3 HMAC 核心算法（所有函数模式一致）

以 `RT_HMAC_SHA256`（160行）为例：

```
HMAC(K, M) = H( (K' ⊕ opad) || H( (K' ⊕ ipad) || M ) )
```

**步骤**：

1. **分配4块堆内存**（第174-177行）：
   - `sha_ctx1` / `sha_ctx2`：两个 SHA256 上下文结构体
   - `K0`：一个 Block 大小的密钥缓冲区（SHA256_BLOCK_SIZE=64）
   - `Digest`：一个 Digest 大小的摘要缓冲区（SHA256_DIGEST_SIZE=32）

2. **内存分配失败检查**（第179-182行）：
   ```
   if (!sha_ctx1 || !sha_ctx2 || !K0 || !Digest) {
       MTWF_DBG(..., "Allocate memory failed!");
       goto end;
   }
   ```
   → 任一分配失败即跳转 `end` 释放已分配内存

3. **密钥填充 K0**（第195-198行）：
   - `KeyLen <= SHA256_BLOCK_SIZE` → 直接 `NdisMoveMemory` 拷贝
   - `KeyLen > SHA256_BLOCK_SIZE` → `RT_SHA256(Key, KeyLen, K0)` 先对密钥做SHA256压缩到Digest大小，零填充至Block大小

4. **ipad 异或**（第201-203行）：`K0[index] ^= 0x36`

5. **内层哈希 H((K0⊕ipad) || Message)**（第206-211行）：
   ```
   RT_SHA256_Init(sha_ctx1)
   RT_SHA256_Append(sha_ctx1, K0, SHA256_BLOCK_SIZE)  // 先喂ipad密钥
   RT_SHA256_Append(sha_ctx1, Message, MessageLen)     // 再喂消息
   RT_SHA256_End(sha_ctx1, Digest)                     // 得到Digest
   ```

6. **opad 异或**（第215-216行）：`K0[index] ^= 0x36^0x5c`（从ipad状态切换为opad）

7. **外层哈希 H((K0⊕opad) || InnerDigest)**（第219-224行）：
   ```
   RT_SHA256_Init(sha_ctx2)
   RT_SHA256_Append(sha_ctx2, K0, SHA256_BLOCK_SIZE)
   RT_SHA256_Append(sha_ctx2, Digest, SHA256_DIGEST_SIZE)
   RT_SHA256_End(sha_ctx2, Digest)
   ```

8. **MAC截断输出**（第226-229行）：
   ```
   if (MACLen > SHA256_DIGEST_SIZE)
       NdisMoveMemory(MAC, Digest, SHA256_DIGEST_SIZE)  // 上限为Digest大小
   else
       NdisMoveMemory(MAC, Digest, MACLen)              // 按请求长度截断
   ```

9. **end: 释放**（第231-239行）：逐个 `os_free_mem`，每个指针判空。

> **关键观察**：所有 HMAC 函数共享完全相同的控制流模板，仅因算法不同而使用不同的 BLOCK/DIGEST SIZE 和不同的 SHA Init/Append/End 函数。

---

### 1.4 内存分配与释放模式

```
os_alloc_mem(NULL, (UCHAR **)&ptr, size)  → 返回 0=成功 / 非0=失败
```

- 参数1 `pAd` 传 `NULL`（不依赖特定 adapter）
- 释放用 `os_free_mem(ptr)`，每个指针判空后再释放
- `os_alloc_mem`/`os_free_mem` 是 OS 抽象层函数（声明于 `mt_os_util.h:22-30`），底层映射到内核 `kmalloc`/`kfree` 或类似机制

---

### 1.5 异常路径汇总

| 异常场景 | 触发条件 | 行为 |
|----------|----------|------|
| 内存分配失败 | `!sha_ctx1 \|\| !sha_ctx2 \|\| !K0 \|\| !Digest` | 日志 + `goto end` → 跳过计算直接释放 |
| 部分分配成功 | 仅部分成功（如sha_ctx1成功、sha_ctx2失败） | `os_free_mem` 中的判空保护避免双重释放 |
| MACLen超限 | `MACLen > SHA*_DIGEST_SIZE` | 截断至 Digest 大小，不报错 |
| KeyLen超Block | 走 `RT_SHA*(Key, KeyLen, K0)` | 哈希后零填充到 Block 大小 |

> **未处理路径**：HMAC 函数本身不检查 `MAC`/`Message` 指针是否为 NULL。调用方 `cmm_wpa.c` 等传入的指针有效性由调用方保证。

---

### 1.6 VECTOR 变体差异

```
RT_HMAC_SHA256_VECTOR (242行)
```

与普通版的关键差异：

- 不直接调用 `RT_SHA256_Append` 两次，而是构建 `_addr[]`/`_len[]` 数组后调用 `rt_sha256_vector(element_num+1, _addr, _len, Digest)`（第302行）
- 内层哈希等效于 `H(K0 || msg[0] || msg[1] || ... || msg[N-1])`
- `_addr[6]`/`_len[6]` 硬编码数组大小 → 上限 6 个分片（1个K0 + 5个消息段）

---

### 1.7 锁、循环、边界标记

| 类型 | 位置 | 说明 |
|------|------|------|
| 循环（for） | 第98-99行 | ipad异或，次数=SHA1_BLOCK_SIZE |
| 循环（for） | 第111-112行 | opad异或 |
| 循环（for） | 第202-203行 | SHA256 ipad异或 |
| 循环（for） | 第215-216行 | SHA256 opad异或 |
| 循环（for） | 第287-288行 | SHA256_VECTOR ipad异或 |
| 循环（for） | 第305-306行 | SHA256_VECTOR opad异或 |
| 循环（for） | 第396-397行 | SHA384 ipad异或 |
| 循环（for） | 第409-410行 | SHA384 opad异或 |
| 循环（for） | 第481-482行 | SHA384_VECTOR ipad异或 |
| 循环（for） | 第499-500行 | SHA384_VECTOR opad异或 |
| 循环（for） | 第590-591行 | SHA512 ipad异或 |
| 循环（for） | 第603-604行 | SHA512 opad异或 |
| 循环（for） | 第676-677行 | SHA512_VECTOR ipad异或 |
| 循环（for） | 第694-695行 | SHA512_VECTOR opad异或 |
| 循环（for） | 第785-786行 | MD5 ipad异或 |
| 循环（for） | 第798-799行 | MD5 opad异或 |
| 循环（for） | 第297-299行 | _addr/_len 填充循环（VECTOR） |
| 循环（for） | 第491-493行 | SHA384 _addr/_len 填充循环 |
| 循环（for） | 第686-688行 | SHA512 _addr/_len 填充循环 |
| **无锁** | 全部 | HMAC函数内部无自旋锁/互斥锁，调用方需保证串行 |
| **无goto出口** | 第127/231/321/425/515/619/710/814行 | 每个函数含一个 `end:` 标签 |

---

## 2. crypt_md5.c — 全链分析

### 2.1 编译条件守卫

```
第15行: #ifndef RT_CFG80211_SUPPORT
第348行: #endif /* RT_CFG80211_SUPPORT */
```

内部还有：
```
第32行: #ifdef MD5_SUPPORT
第344行: #endif /* MD5_SUPPORT */
```

> `MD5_SUPPORT` 在 `crypt_md5.h:46` 无条件 `#define MD5_SUPPORT`，因此该分支始终编译。

---

### 2.2 函数一览

| 函数名 | 行号 | 参数摘要 | 返回值 |
|--------|------|----------|--------|
| RT_MD5_Init | 86-93 | pMD5_CTX | void（初始化HashValue+Block+计数器） |
| RT_MD5_Hash | 111-221 | pMD5_CTX | void（单Block MD5压缩） |
| RT_MD5_Append | 242-268 | pMD5_CTX, Message, MessageLen | void（消息分块追加） |
| RT_MD5_End | 288-313 | pMD5_CTX → DigestMessage | void（填充+输出） |
| RT_MD5 | 332-343 | Message, MessageLen → DigestMessage | void（一次完成MD5） |

---

### 2.3 MD5 核心实现

#### 2.3.1 宏定义

```
第36行: F(x,y,z) = (x & y) | ((~x) & z)
第37行: G(x,y,z) = (x & z) | (y & (~z))
第38行: H(x,y,z) = x ^ y ^ z
第39行: I(x,y,z) = y ^ (x | (~z))
第41行: ROTL(x,n,w) = (x<<n) | (x>>(w-n))
第44-63行: ROUND1/2/3/4 — 四轮基本运算
```

初始向量（第64-66行）：
```
MD5_DefaultHashValue[4] = { 0x67452301, 0xefcdab89, 0x98badcfe, 0x10325476 }
```

#### 2.3.2 RT_MD5_Init（第86-93行）

```
NdisMoveMemory(pMD5_CTX->HashValue, MD5_DefaultHashValue, 4*4)
NdisZeroMemory(pMD5_CTX->Block, 64)
pMD5_CTX->BlockLen   = 0
pMD5_CTX->MessageLen = 0
```

#### 2.3.3 RT_MD5_Hash（第111-221行）

单块压缩流程：

1. **端序转换**（第118-121行）：`X[i] = cpu2le32(X[i])`
2. **初始化工作变量**（第126-129行）：a,b,c,d = HashValue[0..3]
3. **4轮×16步 = 64步运算**（第135-213行）：
   - Round1: ROUND1 × 16 (行135-150)
   - Round2: ROUND2 × 16 (行156-171)
   - Round3: ROUND3 × 16 (行177-192)
   - Round4: ROUND4 × 16 (行198-213)
4. **中间哈希值累加**（第215-218行）：
   ```
   HashValue[0..3] += a,b,c,d
   ```
5. **清空Block**（第219-220行）：`BlockLen = 0`

#### 2.3.4 RT_MD5_Append（第242-268行）

```
while (appendLen != MessageLen) {
    diffLen = MessageLen - appendLen
    if (BlockLen + diffLen < 64): // 不超Block
        直接拷贝到Block尾部
    else:                         // 超Block
        填满当前Block → RT_MD5_Hash()
}
MessageLen += MessageLen          // 总消息长度累加
```

#### 2.3.5 RT_MD5_End（第288-313行）

1. **追加 0x80**（第295行）：`NdisFillMemory(Block+BlockLen, 1, 0x80)`
2. **如果BlockLen>55（即不足8字节存长度）**（第298-299行）：先做一次Hash
3. **追加消息长度（64位bit计数）**（第303-305行）：
   ```
   message_length_bits = MessageLen * 8
   message_length_bits = cpu2le64(message_length_bits)
   NdisMoveMemory(&Block[56], &message_length_bits, 8)
   ```
4. **最后一次Hash**（第306行）：`RT_MD5_Hash(pMD5_CTX)`
5. **端序转回并输出**（第309-312行）：
   ```
   HashValue[i] = cpu2le32(HashValue[i])
   NdisMoveMemory(DigestMessage, HashValue, 16)
   ```

#### 2.3.6 RT_MD5（第332-343行）

一次性MD5接口：
```
RT_MD5_Init         → 初始化
RT_MD5_Append       → 喂消息
RT_MD5_End          → 输出摘要
```

> **栈上分配**：MD5_CTX_STRUC 在栈上分配（第337行），不需要堆内存，无分配失败风险。

---

### 2.4 异常路径分析

| 异常场景 | 文件 | 行为 |
|----------|------|------|
| 堆内存分配失败 | HMAC各函数 | `goto end`，释放已分配内存，跳过计算 |
| SHA_Hash内部分配失败 | crypt_sha2.c:185,435,683,929 | 直接 `return`，不更新HashValue |
| BlockLen > 55/112 | MD5_End/SHA*_End | 多做一次Hash后再填长度 |
| 消息长度递增溢出 | Append系列 | `MessageLen += MessageLen` 可能UINT64溢出（实际场景不可能） |

---

## 3. 调用链结构（完整追溯）

```
                             ┌──────────────────────┐
                             │    调用方（上层）      │
                             │  cmm_wpa.c / sae.c    │
                             │  owe.c / pmf.c        │
                             └───────┬──────────────┘
                                     │ RT_HMAC_SHA*()
                                     │ RT_HMAC_MD5()
                                     ▼
                     ┌───────────────────────────────┐
                     │     crypt_hmac.c               │  ← 本文件
                     │     HMAC 包装层                 │
                     │ 1. 分配 K0 / Digest / CTX×2    │
                     │ 2. Key 填充 → ipad异或         │
                     │ 3. 内层哈希                    │
                     │ 4. opad异或 → 外层哈希         │
                     │ 5. MAC截断输出                 │
                     │ 6. 释放内存                    │
                     └───────┬───────────────────────┘
                             │ RT_SHA*_Init/Append/End()
                             │ RT_MD5_Init/Append/End()
              ┌──────────────┴──────────────┐
              ▼                              ▼
 ┌─────────────────────┐    ┌───────────────────────┐
 │  crypt_sha2.c       │    │  crypt_md5.c           │ ← 本文件
 │  SHA-1 / 256 / 384   │    │  MD5 核心实现           │
 │  / 512 核心实现      │    │  Init / Hash / Append   │
 │  Init / Hash / Append│    │  / End / 一次性接口     │
 │  / End / 一次性接口   │    │                        │
 │  / vector 接口       │    │  栈上分配 CTX           │
 └─────────────────────┘    └───────────────────────┘
         │                           │
         └───────────┬───────────────┘
                     ▼
        ┌────────────────────────┐
        │   OS抽象层              │
        │  os_alloc_mem / kalloc │
        │  os_free_mem / kfree   │
        │  NdisMoveMemory=memmove│
        │  NdisZeroMemory=memset │
        │  cpu2be32/64 = SWAP/nop│
        └────────────────────────┘
```

---

## 4. 关键常量表

| 宏名 | 值 | 定义位置 |
|------|-----|----------|
| SHA1_BLOCK_SIZE | 64 | crypt_sha2.h:53 |
| SHA1_DIGEST_SIZE | 20 | crypt_sha2.h:54 |
| SHA256_BLOCK_SIZE | 64 | crypt_sha2.h:80 |
| SHA256_DIGEST_SIZE | 32 | crypt_sha2.h:81 |
| SHA384_BLOCK_SIZE | 128 | crypt_sha2.h:113 |
| SHA384_DIGEST_SIZE | 48 | crypt_sha2.h:114 |
| SHA512_BLOCK_SIZE | 128 | crypt_sha2.h:144 |
| SHA512_DIGEST_SIZE | 64 | crypt_sha2.h:145 |
| MD5_BLOCK_SIZE | 64 | crypt_md5.h:49 |
| MD5_DIGEST_SIZE | 16 | crypt_md5.h:50 |

---

## 5. 被调函数追溯摘要

### 5.1 OS 抽象层

| 函数/宏 | 定义位置 | 底层映射 |
|----------|----------|----------|
| `os_alloc_mem(pAd, mem, size)` | mt_os_util.h:22 | 内核内存分配（kmalloc类） |
| `os_free_mem(mem)` | mt_os_util.h:28 | 内核内存释放（kfree类） |
| `NdisMoveMemory(d,s,len)` | rt_linux.h:510 | `memmove(d,s,len)` |
| `NdisZeroMemory(d,len)` | rt_linux.h:512 | `memset(d,0,len)` |
| `NdisFillMemory(d,len,f)` | rt_linux.h:513 | `memset(d,f,len)` |
| `cpu2be32(x)` | rtmp_comm.h:198 | 小端CPU: `SWAP32(x)`；大端CPU: `(UINT32)(x)` |
| `cpu2be64(x)` | rtmp_comm.h:196 | 小端CPU: `SWAP64(x)`；大端CPU: `(UINT64)(x)` |
| `cpu2le32(x)` | rtmp_comm.h:207 | 小端CPU: `(UINT32)(x)`；大端CPU: `SWAP32(x)` |
| `cpu2le64(x)` | rtmp_comm.h:205 | 小端CPU: `(UINT64)(x)`；大端CPU: `SWAP64(x)` |

### 5.2 SHA 结构体（crypt_sha2.h）

```c
typedef struct _SHA1_CTX_STRUC {     // line 55-60
    UINT32 HashValue[5];             // 5个32位中间哈希值
    UINT64 MessageLen;               // 总消息长度（字节数）
    UINT8  Block[SHA1_BLOCK_SIZE];   // 64字节消息块缓冲区
    UINT   BlockLen;                 // 当前块已填充字节数
} SHA1_CTX_STRUC;

// SHA256 同构，HashValue[8]
// SHA384/SHA512 同构，HashValue[8]类型为UINT64
```

### 5.3 MD5 结构体（crypt_md5.h）

```c
typedef struct {                     // line 51-56
    UINT32 HashValue[4];             // 4个32位中间哈希值
    UINT64 MessageLen;               // 总消息长度（字节数）
    UINT8  Block[MD5_BLOCK_SIZE];    // 64字节消息块缓冲区
    UINT   BlockLen;                 // 当前块已填充字节数
} MD5_CTX_STRUC;
```

---

## 6. EXPORT_SYMBOL

**未找到** `EXPORT_SYMBOL` 标记。所有 HMAC/MD5/SHA 函数均仅在模块内部通过头文件声明可见，不导出到 Linux 内核符号表。这符合 MediaTek Wi-Fi 驱动内部私有 API 的设计风格。

---

## 7. 调用方（外部引用）

| 调用方文件 | 调用的函数 | 场景 |
|-----------|-----------|------|
| `cmm_wpa.c` | RT_HMAC_SHA1/SHA256/SHA384/SHA512/MD5 | WPA PTK生成、MIC计算、PMKID计算 |
| `cmm_wpa.c` | RT_HMAC_SHA256_VECTOR/384_VECTOR/512_VECTOR | PTK PRF扩展 |
| `sae.c` | RT_HMAC_SHA256/SHA384/SHA512 | SAE密钥确认、令牌生成、PWD_SEED派生 |
| `owe.c` | RT_HMAC_SHA256/SHA384 | OWE HKDF提取阶段 |
| `crypt_hmac.c` | RT_MD5 (通过RT_HMAC_MD5) | HMAC-MD5内部调用 |
| `crypt_hmac.c` | RT_SHA1/SHA256/SHA384/SHA512系列 | HMAC-SHA*内部调用 |

---

## 8. 代码质量发现

| 发现 | 严重程度 | 位置 |
|------|----------|------|
| HMAC_SHA384_Hash 使用 `SHA384_K[t]`（第710行），而 SHA512_Hash 也使用 `SHA384_K[t]`（第956行） | **注意**：SHA384_K 与 SHA512_K 共用同一个常数表，这在 FIPS 180-2 中是正确的（SHA-384 和 SHA-512 使用相同的 K 常数） | crypt_sha2.c:710,956 |
| SHA384 注释 `SHA384_DIGEST_SIZE 48 /* 384 bits = 64 bytes */` | 低-注释错误：48 != 64 bytes | crypt_sha2.h:114 |
| SHA512 注释 `SHA512_DIGEST_SIZE 64 /* 384 bits = 64 bytes */` | 低-注释错误：64 != 384 bits | crypt_sha2.h:145 |
| SHA_Hash 内部 `os_alloc_mem` 失败时直接 `return`（不更新 HashValue，不释放已分配资源——但此时只有W指针在执行分配，所以无泄漏） | 中-函数中途return可能使CTX处于不一致状态（Block被清零但MessageLen未回滚） | crypt_sha2.c:185-187 |
| RT_HMAC_SHA256 声明注释为 "HMAC using SHA256" 但参数日志写 829行注释 "End of RT_HMAC_SHA256" 在 MD5 函数体后 | 低-注释残留 | crypt_hmac.c:823 |

---

## 9. 汇总表

| 指标 | crypt_hmac.c | crypt_md5.c |
|------|-------------|-------------|
| 总行数 | 829 | 348 |
| 公开函数数 | 8（4普通+4VECTOR） | 5 |
| 内部static函数 | 0 | 0 |
| 条件编译分支 | `#ifndef RT_CFG80211_SUPPORT` + 5个算法宏 | `#ifndef RT_CFG80211_SUPPORT` + MD5_SUPPORT |
| 内存分配点 | 每个函数4次 `os_alloc_mem` | 0（栈上分配） |
| 循环数 | 约20个（异或/地址填充） | 1个（Append主循环） |
| goto标签 | 8个 `end:` | 0 |
| 异常路径 | 内存分配失败→goto end→释放 | 无（不分配堆内存） |
| EXPORT_SYMBOL | 无 | 无 |
| 锁机制 | 无 | 无 |
| 调用深度 | HMAC→SHA*_Init/Append/End→OS抽象层 | MD5→OS抽象层 |
| 输入上限 | VECTOR支持≤6个分片 | 无硬上限 |

---

*追溯完成时间：2026-07-11T15:22 UTC*
*追溯工具：全链代码追溯子代理（只读模式）*
