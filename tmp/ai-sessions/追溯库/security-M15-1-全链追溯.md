# 全链追溯报告：security/ 模块

> 追溯时间：2026-07-11  
> 边界声明：只读分析，不修改任何代码  
> 目标文件：`crypt_arc4.c` (131行) / `cmm_wep.c` (355行) / `cmm_tkip.c` (899行)  
> 总行数：1,385行  
> 内核：MediaTek MT7916/MT798x Wi-Fi 7 驱动  
> 底层架构：Ralink NDIS (2002年起源)，Linux kernel module

---

## 目录

1. [crypt_arc4.c — ARC4流密码实现](#1-crypt_arc4c--arc4流密码实现)
2. [cmm_wep.c — WEP加密/解密引擎](#2-cmm_wecc--wep加密解密引擎)
3. [cmm_tkip.c — TKIP加密/解密/MIC引擎](#3-cmm_tkipc--tkip加密解密mic引擎)
4. [跨文件调用链总图](#4-跨文件调用链总图)
5. [数据结构汇总表](#5-数据结构汇总表)
6. [关键宏定义与常量表](#6-关键宏定义与常量表)
7. [异常/错误路径汇总](#7-异常错误路径汇总)
8. [EXPORT_SYMBOL / 外部接口表](#8-export_symbol--外部接口表)

---

## 1. crypt_arc4.c — ARC4流密码实现

**文件路径**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/security/crypt_arc4.c`  
**总行数**：131行  
**包含头文件**：
- `security/crypt_arc4.h` → `rtmp_type.h`
- `rt_config.h`（全局配置）

### 1.1 数据结构定义（crypt_arc4.h L45-L49）

```c
typedef struct {
    UINT BlockIndex1;       // 状态：索引1 (8位，以UINT存储)
    UINT BlockIndex2;       // 状态：索引2 (8位，以UINT存储)
    UINT8 KeyBlock[256];    // 256字节S-box
} ARC4_CTX_STRUC, *PARC4_CTX_STRUC;
```

### 1.2 ARC4_INIT (L44-L66)

**原型**：`VOID ARC4_INIT(ARC4_CTX_STRUC *pARC4_CTX, PUCHAR pKey, UINT KeyLength)`

**调用链入口**：
- ← `cmm_wep.c:RTMPInitWepEngine` (L174)
- ← `cmm_tkip.c:RTMPSoftDecryptTKIP` (L790)
- ← `cmm_tkip.c:TKIP_GTK_KEY_WRAP` (L880)

**代码摘要**：
1. `pARC4_CTX->BlockIndex1 = 0; BlockIndex2 = 0;` (L52-L53)
2. 填充S-box为恒等排列：`KeyBlock[i] = i`，循环256次 (L55-L56)
3. 密钥调度（KSA）：再次循环256次 (L59-L65)：
   - `TempValue = KeyBlock[BlockIndex]`
   - `KeyIndex = BlockIndex % KeyLength`
   - `SWAPIndex = (SWAPIndex + TempValue + pKey[KeyIndex]) & 0xff`
   - 交换 `KeyBlock[BlockIndex]` 与 `KeyBlock[SWAPIndex]`

**关键变量**：

| 变量 | 类型 | 用途 |
|------|------|------|
| BlockIndex | UINT | 主循环计数器 (0-255) |
| SWAPIndex | UINT | KSA交换索引，初始0 |
| KeyIndex | UINT | 密钥字节索引 `BlockIndex % KeyLength` |
| TempValue | UINT8 | 暂存被交换的值 |

**异常路径**：无返回值（VOID），无内存操作，无错误路径。

### 1.3 ARC4_Compute (L83-L101)

**原型**：`VOID ARC4_Compute(ARC4_CTX_STRUC *pARC4_CTX, UINT8 InputBlock[], UINT InputBlockSize, UINT8 OutputBlock[])`

**调用链入口**：
- ← `cmm_wep.c:RTMPSoftEncryptWEP` (L256)
- ← `cmm_wep.c:RTMPSoftDecryptWEP` (L327-L330)
- ← `cmm_tkip.c:RTMPSoftDecryptTKIP` (L794)
- ← `cmm_tkip.c:TKIP_GTK_KEY_WRAP` (L884)

**代码摘要**（PRGA，伪随机生成算法）：
对每个输入字节 (L92-L100)：
```
BlockIndex1 = (BlockIndex1 + 1) & 0xff
TempValue = KeyBlock[BlockIndex1]
BlockIndex2 = (BlockIndex2 + TempValue) & 0xff
KeyBlock[BlockIndex1] = KeyBlock[BlockIndex2]
KeyBlock[BlockIndex2] = TempValue
TempValue = (TempValue + KeyBlock[BlockIndex1]) & 0xff
OutputBlock[InputIndex] = InputBlock[InputIndex] ^ KeyBlock[TempValue]
```

**关键变量**：

| 变量 | 类型 | 用途 |
|------|------|------|
| InputIndex | UINT | 输入缓冲区偏移 |
| TempValue | UINT8 | 多用途：S-box取值、交换暂存、密钥流索引 |

**异常路径**：无。当 `InputBlockSize=0` 时，循环体不执行，直接返回。

### 1.4 ARC4_Discard_KeyLength (L115-L129)

**原型**：`VOID ARC4_Discard_KeyLength(ARC4_CTX_STRUC *pARC4_CTX, UINT Length)`

**调用链入口**：
- ← `cmm_tkip.c:TKIP_GTK_KEY_WRAP` (L882)

**代码摘要**：对ARC4状态执行Length次空转（只更新状态，不输出）。逻辑与ARC4_Compute相同但无XOR输出。

**异常路径**：无。`Length=0` 时直接返回。

---

## 2. cmm_wep.c — WEP加密/解密引擎

**文件路径**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/security/cmm_wep.c`  
**总行数**：355行  
**包含头文件**：`rt_config.h`

### 2.1 FCSTAB_32[256] (L30-L95)

CRC32查找表，IEEE 802.3标准多项式 `0xEDB88320`（反转表示）。

### 2.2 RTMP_CALC_FCS32 (L117-L126)

**原型**：`UINT RTMP_CALC_FCS32(UINT Fcs, PUCHAR Cp, INT Len)`

**调用链入口**：
- ← `RTMPSoftEncryptWEP` (L250)
- ← `RTMPSoftDecryptWEP` (L338)
- ← `cmm_tkip.c:RTMPSoftDecryptTKIP` (L802)

**代码摘要**：
```c
while (Len--)
    Fcs = (((Fcs) >> 8) ^ FCSTAB_32[((Fcs) ^ (*Cp++)) & 0xff]);
return Fcs;
```

**关键点**：
- 使用 `PPPINITFCS32 = 0xffffffff` 作为初始值
- 调用者需对结果 `^= 0xffffffff` 取补

**异常路径**：`Len <= 0` 时直接返回 `Fcs` 原值。

### 2.3 RTMPInitWepEngine (L150-L176)

**原型**：`VOID RTMPInitWepEngine(PUCHAR pIv, PUCHAR pKey, UCHAR KeyLen, ARC4_CTX_STRUC *pARC4_CTX)`

**调用链入口**：
- ← `RTMPSoftEncryptWEP` (L245-L248)
- ← `RTMPSoftDecryptWEP` (L311-L314)

**代码摘要**：
1. `os_alloc_mem(NULL, &seed, 16)` — 分配16字节seed缓冲区 (L159)
2. **错误路径**：if `seed == NULL` → 打印错误 → `return` (L161-L165)
3. `NdisZeroMemory(seed, 16)` (L168)
4. `NdisMoveMemory(seed, pIv, 3)` — 复制3字节IV (L169)
5. `NdisMoveMemory(&seed[3], pKey, KeyLen)` — 复制KeyLen字节密钥 (L170)
6. `seed_len = 3 + KeyLen` (L171)
7. `ARC4_INIT(pARC4_CTX, &seed[0], seed_len)` (L174)
8. `os_free_mem(seed)` — 释放seed (L175)

**异常路径**：
- `os_alloc_mem` 失败：`seed == NULL` → 打印 "seed Allocate memory fail!!!" → return（无后续操作）
- 该函数不释放 `pARC4_CTX`（由调用者管理）

### 2.4 RTMPConstructWEPIVHdr (L193-L202)

**原型**：`VOID RTMPConstructWEPIVHdr(UINT8 key_idx, UCHAR *pn, UCHAR *iv_hdr)`

**代码摘要**：
1. `NdisZeroMemory(iv_hdr, 4)` (L198)
2. `NdisMoveMemory(iv_hdr, pn, 3)` — 3字节PN/TSC (L199)
3. `iv_hdr[3] = (key_idx << 6)` — 第4字节高2位为KeyID (L201)

### 2.5 RTMPSoftEncryptWEP (L221-L259)

**原型**：`BOOLEAN RTMPSoftEncryptWEP(PUCHAR pIvHdr, PSEC_KEY_INFO pKey, PUCHAR pData, ULONG DataByteCnt)`

**调用链入口**：
- ← `cmm_wpa.c:RTMPSoftEncryptionAction` (L538) — 软件加密入口
- ← `sta_mgmt_auth.c` (L655) — 管理帧加密

**代码摘要**：
1. `os_alloc_mem(NULL, &ARC4_CTX, sizeof(ARC4_CTX_STRUC))` (L230)
2. **错误路径**：if `ARC4_CTX == NULL` → 打印错误 → `return FALSE` (L232-L236)
3. **错误路径**：if `pKey->KeyLen == 0` → `os_free_mem(ARC4_CTX)` → 打印错误 → `return FALSE` (L238-L242)
4. `RTMPInitWepEngine(pIvHdr, pKey->Key, pKey->KeyLen, ARC4_CTX)` (L245-L248)
5. `FCSCRC32 = RTMP_CALC_FCS32(PPPINITFCS32, pData, DataByteCnt)` (L250)
6. `FCSCRC32 ^= 0xffffffff; FCSCRC32 = cpu2le32(FCSCRC32)` (L251-L252)
7. `NdisMoveMemory(pData + DataByteCnt, &FCSCRC32, 4)` — 追加4字节ICV (L254)
8. `ARC4_Compute(ARC4_CTX, pData, DataByteCnt + 4, pData)` — 加密数据+ICV (L256)
9. `os_free_mem(ARC4_CTX)` (L257)
10. `return TRUE` (L258)

**异常路径**：
- ARC4_CTX分配失败 → return FALSE（不修改`pData`）
- KeyLen == 0 → 释放ARC4_CTX → return FALSE

### 2.6 RTMPSoftDecryptWEP (L281-L352)

**原型**：`BOOLEAN RTMPSoftDecryptWEP(PSEC_KEY_INFO pKey, PUCHAR pData, UINT16 *DataByteCnt)`

**调用链入口**：
- ← `cmm_wpa.c:RTMPSoftDecryptionAction` (L398) — 软件解密入口

**代码摘要**：
1. `os_alloc_mem(NULL, &ARC4_CTX, sizeof(ARC4_CTX_STRUC))` (L295)
2. **错误路径**：if `ARC4_CTX == NULL` → `return FALSE` (L297-L301)
3. **错误路径**：if `pKey->KeyLen == 0` → 释放ARC4_CTX → `return FALSE` (L303-L308)
4. `RTMPInitWepEngine(pData, pKey->Key, pKey->KeyLen, ARC4_CTX)` (L311-L314)
5. `ciphertext_ptr = pData + 4; ciphertext_len = *DataByteCnt - 4` (L316-L317)
6. **错误路径**：if `(*DataByteCnt) <= 4` → 释放ARC4_CTX → `return FALSE` (L320-L323)
7. `ARC4_Compute(ARC4_CTX, ciphertext_ptr, ciphertext_len, pData)` (L327-L330)
8. `plaintext_ptr = pData; plaintext_len = ciphertext_len - 4` (L332-L333)
9. `NdisMoveMemory(&trailfcs, plaintext_ptr + plaintext_len, 4)` — 提取ICV (L335)
10. `crc32 = RTMP_CALC_FCS32(PPPINITFCS32, plaintext_ptr, plaintext_len)` (L338)
11. `crc32 ^= 0xffffffff` (L339)
12. **错误路径**：if `crc32 != cpu2le32(trailfcs)` → 释放ARC4_CTX → 打印 "WEP Data CRC Error" → `return FALSE` (L341-L346)
13. `*DataByteCnt = plaintext_len` — 更新长度 (L349)
14. `os_free_mem(ARC4_CTX); return TRUE` (L350-L351)

**异常路径**（4处）：
- `ARC4_CTX` 分配失败
- 空密钥（KeyLen == 0）
- Payload长度 <= IV头长度（无数据）
- CRC校验失败

---

## 3. cmm_tkip.c — TKIP加密/解密/MIC引擎

**文件路径**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/security/cmm_tkip.c`  
**总行数**：899行  
**包含头文件**：`rt_config.h`

### 3.1 静态数据表

| 符号 | 类型 | 位置 | 用途 |
|------|------|------|------|
| `Tkip_Sbox_Lower[256]` | UINT[256] | L37-L70 | TKIP S-box低字节表 |
| `Tkip_Sbox_Upper[256]` | UINT[256] | L72-L105 | TKIP S-box高字节表 |

### 3.2 结构 `_IV_CONTROL_` (L109-L136)

用于TKIP扩展IV打包，包含：
- `IV16`：3字节TSC低16位 + 控制字节（KeyID:2, ExtIV:1, Rsvd:5）
- `IV32`：4字节TSC高32位

条件编译分支：`CFG_BIG_ENDIAN` vs 小端（位域顺序反转）。

### 3.3 RTMPTkipGetUInt32 (L155-L165)

**原型**：`UINT32 RTMPTkipGetUInt32(PUCHAR pMICKey)`

将4字节UCHAR[]以小端方式拼装为UINT32：`res |= (*pMICKey++) << (8*i)`

**调用者**：`RTMPTkipSetMICKey` (L222-L223)

### 3.4 RTMPTkipPutUInt32 (L186-L196)

**原型**：`VOID RTMPTkipPutUInt32(PUCHAR pDst, UINT32 val)`

将UINT32以小端方式写入4字节UCHAR[]。

**调用者**：`RTMPTkipGetMIC` (L340-L341)

### 3.5 RTMPTkipSetMICKey (L217-L229)

**原型**：`VOID RTMPTkipSetMICKey(PTKIP_KEY_INFO pTkip, PUCHAR pMICKey)`

初始化Michael MIC状态：
- `K0, K1` ← 从pMICKey读取两个UINT32
- `L = K0, R = K1` ← 初始化状态
- `nBytesInM = 0, M = 0` ← 清零消息缓冲区

**调用者**：
- `RTMPInitMICEngine` (L376)
- `RTMPTkipCompareMICValue` (L423)

### 3.6 RTMPTkipAppendByte (L250-L273)

**原型**：`VOID RTMPTkipAppendByte(PTKIP_KEY_INFO pTkip, UCHAR uChar)`

**核心**：Michael MIC算法的单字节处理。

**逻辑**（L255-L272）：
- 当 `nBytesInM >= 4`（字已满）时：
  ```
  L ^= M
  R ^= ROL32(L, 17)
  L += R
  R ^= ((L & 0xff00ff00) >> 8) | ((L & 0x00ff00ff) << 8)   // 字节交换
  L += R
  R ^= ROL32(L, 3)
  L += R
  R ^= ROR32(L, 2)
  L += R
  M = 0; nBytesInM = 0
  ```
- 否则：`M |= (uChar << (8 * nBytesInM)); nBytesInM++`

**使用的宏**：
- `ROL32(A, n)` (L33) — 32位循环左移
- `ROR32(A, n)` (L35) — 32位循环右移（由ROL32实现）

**调用者**：
- `RTMPTkipAppend` (L302) — 逐字节处理
- `RTMPTkipGetMIC` (L329-L337) — 填充和padding

### 3.7 RTMPTkipAppend (L295-L305)

**原型**：`VOID RTMPTkipAppend(PTKIP_KEY_INFO pTkip, PUCHAR pSrc, UINT nBytes)`

逐字节调用 `RTMPTkipAppendByte` 处理缓冲区。

**调用者**：
- `RTMPInitMICEngine` (L378-L382)
- `RTMPTkipCompareMICValue` (L425-L431)
- `RTMPCalculateMICValue` (L549-L559)

### 3.8 RTMPTkipGetMIC (L325-L342)

**原型**：`VOID RTMPTkipGetMIC(PTKIP_KEY_INFO pTkip)`

**逻辑**：
1. 追加0x5a + 四个0x00作为最小填充 (L329-L333)
2. 补零直到 `nBytesInM == 0` (L336-L337)
3. 将L和R写入 `pTkip->MIC[0..7]` (L340-L341)

**调用者**：
- `RTMPTkipCompareMICValue` (L435)
- `RTMPCalculateMICValue` (L565)

### 3.9 RTMPInitMICEngine (L365-L383)

**原型**：`VOID RTMPInitMICEngine(PRTMP_ADAPTER pAd, PUCHAR pKey, PUCHAR pDA, PUCHAR pSA, UCHAR UserPriority, PUCHAR pMICKey)`

**逻辑**：
1. `RTMPTkipSetMICKey(&pAd->PrivateInfo.Tx, pMICKey)` (L376)
2. `RTMPTkipAppend(&pAd->PrivateInfo.Tx, pDA, 6)` — DA (L378)
3. `RTMPTkipAppend(&pAd->PrivateInfo.Tx, pSA, 6)` — SA (L380)
4. `RTMPTkipAppend(&pAd->PrivateInfo.Tx, Priority, 4)` — Priority+3字节0 (L382)

**调用者**：
- `RTMPCalculateMICValue` (L498-L544) — 多条件分支
- `RTMPSoftDecryptTKIP` (L814) — 接收路径MIC验证

### 3.10 RTMPTkipCompareMICValue (L409-L446)

**原型**：`BOOLEAN RTMPTkipCompareMICValue(PRTMP_ADAPTER pAd, PUCHAR pSrc, PUCHAR pDA, PUCHAR pSA, PUCHAR pMICKey, UCHAR UserPriority, UINT Len)`

**调用链入口**：
- ← `cmm_wpa.c` (L1716) — 数据帧接收路径

**逻辑**：
1. `RTMPTkipSetMICKey(&pAd->PrivateInfo.Rx, pMICKey)` — 使用Rx MIC key (L423)
2. `RTMPTkipAppend(&pAd->PrivateInfo.Rx, pDA, 6)` (L425)
3. `RTMPTkipAppend(&pAd->PrivateInfo.Rx, pSA, 6)` (L427)
4. `RTMPTkipAppend(&pAd->PrivateInfo.Rx, &Priority, 4)` (L429)
5. `RTMPTkipAppend(&pAd->PrivateInfo.Rx, pSrc, Len)` — 明文数据 (L431)
6. `NdisMoveMemory(OldMic, pSrc + Len, 8)` — 提取帧尾部MIC (L433)
7. `RTMPTkipGetMIC(&pAd->PrivateInfo.Rx)` — 计算本地MIC (L435)
8. **错误路径**：if `NdisEqualMemory(pAd->PrivateInfo.Rx.MIC, OldMic, 8)` == FALSE → 打印 "TKIP MIC Error" → `return FALSE` (L439-L443)
9. `return TRUE` (L445)

**异常路径**：MIC不匹配 → return FALSE（调用者触发Counter Measure）

### 3.11 RTMPCalculateMICValue (L470-L566)

**原型**：`VOID RTMPCalculateMICValue(PRTMP_ADAPTER pAd, PNDIS_PACKET pPacket, PUCHAR pEncap, PUCHAR pKey, PUCHAR pMIC, UCHAR apidx)`

**调用链入口**：搜索未发现其他文件调用此函数（仅在此文件定义）。可能是历史遗留接口或通过函数指针调用。

**逻辑**（最复杂的函数之一，含多层条件编译分支）：

1. 获取数据包源地址和长度 (L483-L484)
2. 获取UserPriority (L486)
3. 检测VLAN标签：`*(pSrc+12)<<8 + *(pSrc+13) == 0x8100` → vlan_offset=4 (L489-L490)

**条件编译分支**：

**分支A**：`CONFIG_AP_SUPPORT + APCLI_SUPPORT` (L492-L505)
- 条件：`apidx >= MIN_NET_DEVICE_FOR_APCLI && apidx < MIN_NET_DEVICE_FOR_APCLI+MAX_APCLI_NUM && pAd->OpMode == OPMODE_AP`
- SA来源：`pAd->StaCfg[apidx-MIN_NET_DEVICE_FOR_APCLI].wdev.if_addr`

**分支B**：`CONFIG_AP_SUPPORT + IGMP_SNOOP_SUPPORT` (L507-L518)
- 条件：`wcid != 0 && *pSrc & 0x01 && OpMode == OPMODE_AP`
- SA来源：`entry_addr_get(pAd, wcid)`，DA = `pSrc + 6`

**分支C**：`CONFIG_STA_SUPPORT + ETH_CONVERT_SUPPORT` (L521-L535)
- 条件：`apidx > 0 && OpMode == OPMODE_STA`
- SA来源：`pAd->CurrentAddress`

**分支D**：默认路径 (L537-L545)
- SA来源：`pSrc + 6`（即源MAC）

统一操作：调用 `RTMPInitMICEngine(pAd, pKey, pSrc, SA, UserPriority, pMIC)` (L538-L544)

**后续处理**：
- 如果 `pEncap != NULL`：追加LLC封装6字节 + 协议类型2字节 (L547-L552)
- `SrcBufLen -= (14 + vlan_offset); pSrc += (14 + vlan_offset)` — 跳过MAC头 (L554-L555)
- `RTMPTkipAppend(&pAd->PrivateInfo.Tx, pSrc, SrcBufLen)` — 处理数据负载 (L558-L559)
- `RTMPTkipGetMIC(&pAd->PrivateInfo.Tx)` — 最终化MIC (L565)

### 3.12 tkip_sbox (L575-L586)

**原型**：`UINT tkip_sbox(UINT index)`

合成16位S-box输出：`left ^ right`，其中：
- `left = Tkip_Sbox_Lower[index_low] + Tkip_Sbox_Upper[index_low] * 256`
- `right = Tkip_Sbox_Upper[index_high] + Tkip_Sbox_Lower[index_high] * 256`

**调用者**：
- `RTMPTkipMixKey` (L634-L655) — Phase 1 & Phase 2

### 3.13 rotr1 (L588-L599)

**原型**：`UINT rotr1(UINT a)`

16位循环右移1位：`(a & 0x01) ? (a>>1)|0x8000 : (a>>1)&0x7fff`，结果 `% 65536`

**调用者**：
- `RTMPTkipMixKey` (L656-L661) — Phase 2 Step 2末尾

### 3.14 RTMPTkipMixKey (L601-L683)

**原型**：`VOID RTMPTkipMixKey(UCHAR *key, UCHAR *ta, UINT32 pnl, UINT32 pnh, UCHAR *rc4key, UINT *p1k)`

**调用链入口**：
- ← `RTMPSoftDecryptTKIP` (L779)

**IEEE 802.11i TKIP 混合密钥算法**：

**Phase 1**（每发完2^16个包执行一次）(L625-L640)：
```
p1k[0] = tsc1 (PN高32位低16位)
p1k[1] = tsc0 (PN高32位高16位)  
p1k[2-4] = TA[0..5] 转换为3个16位值
8轮迭代：每轮用 tkip_sbox 更新 p1k[0..4]
```

**Phase 2**（每个包执行）(L642-L682)：
```
ppk[0-4] = p1k[0-4]
ppk5 = p1k[4] + tsc2 (PN低16位)
6轮tkip_sbox + 6轮rotr1 混合
最终生成16字节RC4Key[0..15]
```

**关键输出**：`rc4key[0..15]` — 用于ARC4初始化的16字节密钥

**关键变量**：

| 变量 | 位置 | 用途 |
|------|------|------|
| tsc0/tsc1/tsc2 | L621-L623 | PN拆分为3个16位块 |
| p1k[0..4] | L625-L640 | Phase 1中间数组 |
| ppk[0..5] | L643-L648 | Phase 2中间数组 |

### 3.15 RTMPSoftDecryptTKIP (L690-L838)

**这是三个文件中最复杂的函数（149行）**。

**原型**：`BOOLEAN RTMPSoftDecryptTKIP(PRTMP_ADAPTER pAd, PUCHAR pHdr, UCHAR UserPriority, PCIPHER_KEY pKey, ... , PUCHAR pData, UINT16 *DataByteCnt)`

**调用链入口**：
- ← `cmm_wpa.c:RTMPSoftDecryptionAction` (L410)

**完整数据流**：

**Step 0**：条件编译 — `CFG_BIG_ENDIAN` 下对帧头做字节序交换 (L728-L730)

**Step 1**：STA模式获取wdev和pStaCfg (L731-L735)

**Step 2**：空密钥检查 (L737-L740)
- **错误路径**：`pKey->KeyLen == 0` → `return FALSE`

**Step 3**：解析802.11帧头 (L742-L755)
- `frame_type`, `frame_subtype` ← 帧控制字段
- `from_ds`, `to_ds` ← DS位
- `a4_exists = from_ds & to_ds`
- `qc_exists` ← QoS数据帧子类型判断

**Step 4**：地址分配 (L758-L774)
根据 `to_ds`/`from_ds` 四种组合分配 DA/SA/TA：

| to_ds | from_ds | DA来源 | TA来源 | SA来源 |
|-------|---------|--------|--------|--------|
| 0 | 1 | Addr1 | Addr2 | Addr3 |
| 0 | 0 | Addr1 | Addr2 | Addr2 |
| 1 | 0 | Addr3 | Addr2 | Addr2 |
| 1 | 1 | Addr3 | Addr2 | Octet(Addr4) |

**Step 5**：PN提取与混合密钥生成 (L776-L779)
- `pnl = (pData[0] << 8) \| pData[2]` — PN低16位
- `pnh = *(PUINT32)(pData+4); pnh = cpu2le32(pnh)` — PN高32位
- `RTMPTkipMixKey(pKey->Key, TA, pnl, pnh, RC4Key, p1k)`

**Step 6**：分离密文 (L781-L785)
- `ciphertext_ptr = pData + 8` — 跳过TKIP IV头
- `ciphertext_len = *DataByteCnt - 8`
- **错误路径**：`*DataByteCnt <= 8` → `return FALSE`

**Step 7**：ARC4解密 (L789-L794)
- `ARC4_INIT(&ARC4_CTX, RC4Key, 16)`
- `ARC4_Compute(&ARC4_CTX, ciphertext_ptr, ciphertext_len, pData)` — 解密到原位置

**Step 8**：ICV校验 (L796-L808)
- `plaintext_len = ciphertext_len - 4` — 减去ICV长度
- 提取ICV，计算CRC32
- **错误路径**：`crc32 != cpu2le32(trailfcs)` → 打印 "WEP Data CRC Error" → `return FALSE` (L805-L809)

**Step 9**：MIC验证 (L812-L830)
- `plaintext_len -= 8` — 减去MIC长度 (L812)
- 提取 `TrailMIC[8]` (L813)
- `RTMPInitMICEngine(pAd, pKey->Key, DA, SA, UserPriority, pKey->RxMic)` (L814)
- 如果 `0 < plaintext_len < 5` 则处理明文 (L815-L817) <!-- 注意此处条件特殊，>0且<5 -->
- `RTMPTkipGetMIC(&pAd->PrivateInfo.Tx)` (L818)
- 提取计算的MIC (L819)
- **错误路径**：MIC不匹配 (L821-L830)：
  - 打印 "TKIP MIC Error"
  - `CONFIG_STA_SUPPORT` 激活时调用 `RTMPReportMicError(pAd, pStaCfg, pKey)` (L826)
  - `return FALSE`

**Step 10**：成功返回 (L832-L837)
- `*DataByteCnt = plaintext_len` — 更新长度为去除MIC+ICV后的明文长度
- `CFG_BIG_ENDIAN` 下恢复帧头字节序
- `return TRUE`

**异常路径汇总**（5处）：
1. 空密钥 → L740
2. Payload <= TKIP IV头(8字节) → L786
3. ICV CRC32校验失败 → L808
4. MIC不匹配 → L829（STA模式下额外调用RTMPReportMicError）
5. `ARC4_CTX` 为栈变量（非堆分配），不存在分配失败路径

### 3.16 TKIP_GTK_KEY_WRAP (L856-L888)

**原型**：`VOID TKIP_GTK_KEY_WRAP(UCHAR *key, UCHAR *iv, UCHAR *input_text, UINT32 input_len, UCHAR *output_text)`

**用途**：IEEE 802.11i定义的GTK封装（用RC4保护EAPoL-Key帧的Key Data字段）。

**逻辑**：
1. `os_alloc_mem(NULL, &pARC4_CTX, sizeof(ARC4_CTX_STRUC))` (L867)
2. **错误路径**：if NULL → 打印 "Allocate memory fail!!!" → `return` (L869-L873)
3. 拼接ekey = IV(16字节) + KEK(16字节) (L877-L878)
4. `ARC4_INIT(pARC4_CTX, ekey, 32)` (L880)
5. `ARC4_Discard_KeyLength(pARC4_CTX, 256)` — 丢弃前256字节 (L882)
6. `ARC4_Compute(pARC4_CTX, input_text, input_len, output_text)` (L884)
7. `os_free_mem(pARC4_CTX)` (L887)

### 3.17 TKIP_GTK_KEY_UNWRAP (L890-L898)

**原型**：`VOID TKIP_GTK_KEY_UNWRAP(UCHAR *key, UCHAR *iv, UCHAR *input_text, UINT32 input_len, UCHAR *output_text)`

直通调用 `TKIP_GTK_KEY_WRAP` — 因为RC4是对称的，加解密同一操作。

---

## 4. 跨文件调用链总图

```
cmm_wpa.c
│
├─ RTMPSoftDecryptionAction()                        [L382]
│  ├─→ RTMPSoftDecryptWEP()                    [cmm_wep.c L281]  (CIPHER_WEP64/128)
│  │   ├─→ os_alloc_mem()                      [rt_linux.c L3051 → kmalloc(GFP_ATOMIC)]
│  │   ├─→ RTMPInitWepEngine()                 [cmm_wep.c L150]
│  │   │   ├─→ os_alloc_mem()
│  │   │   ├─→ NdisZeroMemory()                [→ memset]
│  │   │   ├─→ NdisMoveMemory()                [→ memmove]
│  │   │   ├─→ ARC4_INIT()                     [crypt_arc4.c L44]
│  │   │   └─→ os_free_mem()                   [rt_linux.c L3129 → kfree]
│  │   ├─→ RTMP_CALC_FCS32()                   [cmm_wep.c L117]
│  │   ├─→ cpu2le32()                          [宏, rtmp_comm.h]
│  │   ├─→ ARC4_Compute()                      [crypt_arc4.c L83]
│  │   └─→ os_free_mem()
│  │
│  └─→ RTMPSoftDecryptTKIP()                   [cmm_tkip.c L690]  (CIPHER_TKIP)
│      ├─→ RTMPTkipMixKey()                    [cmm_tkip.c L601]
│      │   ├─→ tkip_sbox()                     [cmm_tkip.c L575]
│      │   └─→ rotr1()                         [cmm_tkip.c L588]
│      ├─→ ARC4_INIT()
│      ├─→ ARC4_Compute()
│      ├─→ RTMP_CALC_FCS32()
│      ├─→ cpu2le32()
│      ├─→ RTMPInitMICEngine()                 [cmm_tkip.c L365]
│      │   ├─→ RTMPTkipSetMICKey()             [cmm_tkip.c L217]
│      │   │   └─→ RTMPTkipGetUInt32()         [cmm_tkip.c L155] (×2)
│      │   └─→ RTMPTkipAppend()                [cmm_tkip.c L295]
│      │       └─→ RTMPTkipAppendByte()        [cmm_tkip.c L250]
│      ├─→ RTMPTkipGetMIC()                    [cmm_tkip.c L325]
│      │   ├─→ RTMPTkipAppendByte()            (×N)
│      │   └─→ RTMPTkipPutUInt32()             [cmm_tkip.c L186] (×2)
│      └─→ NdisEqualMemory()                   [→ memcmp]
│
├─ RTMPSoftEncryptionAction()                        [L525]
│  └─→ RTMPSoftEncryptWEP()                   [cmm_wep.c L221]  (CIPHER_WEP64/128)
│      ├─→ os_alloc_mem()
│      ├─→ RTMPInitWepEngine()
│      │   └─→ (同上)
│      ├─→ RTMP_CALC_FCS32()
│      ├─→ cpu2le32()
│      ├─→ ARC4_Compute()
│      └─→ os_free_mem()
│
└─ RTMPTkipCompareMICValue()                        [L1716] (接收路径MIC验证)
    ├─→ RTMPTkipSetMICKey()
    ├─→ RTMPTkipAppend() (×N)
    ├─→ RTMPTkipGetMIC()
    └─→ NdisEqualMemory()

cmm_tkip.c (内部)
├─ TKIP_GTK_KEY_WRAP()                              [L856]
│  ├─→ os_alloc_mem()
│  ├─→ NdisMoveMemory() (×2)
│  ├─→ ARC4_INIT()
│  ├─→ ARC4_Discard_KeyLength()               [crypt_arc4.c L115]
│  ├─→ ARC4_Compute()
│  └─→ os_free_mem()
│
└─ TKIP_GTK_KEY_UNWRAP()                            [L890]
    └─→ TKIP_GTK_KEY_WRAP()                  (直通，RC4对称)

sta_mgmt_auth.c (管理帧加密)
└─→ RTMPSoftEncryptWEP()                     [cmm_wep.c L221]
```

---

## 5. 数据结构汇总表

### 5.1 `ARC4_CTX_STRUC`（crypt_arc4.h L45-L49）
| 字段 | 类型 | 说明 |
|------|------|------|
| BlockIndex1 | UINT | ARC4状态索引i (0..255) |
| BlockIndex2 | UINT | ARC4状态索引j (0..255) |
| KeyBlock[256] | UINT8[256] | ARC4 S-box |

### 5.2 `SEC_KEY_INFO`（hw_ctrl.h L387-L394）
| 字段 | 类型 | 说明 |
|------|------|------|
| Key[32] | UCHAR[32] | 临时密钥TK (最长32字节) |
| TxMic[8] | UCHAR[8] | 发送端MIC密钥 |
| RxMic[8] | UCHAR[8] | 接收端MIC密钥 |
| TxTsc[16] | UCHAR[16] | 发送TSC计数器 |
| RxTsc[16] | UCHAR[16] | 接收TSC计数器 |
| KeyLen | UCHAR | 密钥长度 (0=无效) |

### 5.3 `CIPHER_KEY`（wpa_cmm.h L221-L231）
与 `SEC_KEY_INFO` 相同布局，增加：
| 字段 | 类型 | 说明 |
|------|------|------|
| CipherAlg | UCHAR | 加密算法 (0=none, 1=WEP64, 2=WEP128, 3=TKIP, 4=AES...) |
| BssId[6] | UCHAR[6] | BSSID (#ifdef CONFIG_STA_SUPPORT) |

### 5.4 `TKIP_KEY_INFO`（rtmp.h L1578-L1589）
| 字段 | 类型 | 说明 |
|------|------|------|
| nBytesInM | UINT | Michael MIC消息缓冲区字节数 |
| IV16 | UINT32 | TKIP IV低16位 |
| IV32 | UINT32 | TKIP IV高32位 |
| K0, K1 | UINT32 | Michael MIC密钥 |
| L, R | UINT32 | Michael MIC状态（左/右） |
| M | UINT32 | Michael MIC消息累加器 |
| RC4KEY[16] | UCHAR[16] | TKIP混合密钥输出 |
| MIC[8] | UCHAR[8] | 最终MIC值 |

### 5.5 `PRIVATE_STRUC`（rtmp.h L1594-L1600）
| 字段 | 类型 | 说明 |
|------|------|------|
| TxRingFullCnt | UINT | 发送环满计数 |
| Tx | TKIP_KEY_INFO | 发送端TKIP/MIC状态 |
| Rx | TKIP_KEY_INFO | 接收端TKIP/MIC状态 |

### 5.6 `_IV_CONTROL_`（cmm_tkip.c L109-L136）
TKIP扩展IV头部结构，包含IV16（3字节TSC+控制字节）+ IV32（4字节TSC高32位），通过 `word` 字段可做32位访问。

---

## 6. 关键宏定义与常量表

| 常量 | 值 | 定义位置 | 用途 |
|------|-----|---------|------|
| `ARC4_KEY_BLOCK_SIZE` | 256 | `crypt_arc4.h` | ARC4 S-box大小 |
| `PPPINITFCS32` | 0xffffffff | `rtmp_def.h:1957` | CRC32初始值 |
| `LEN_WEP_IV_HDR` | 4 | `dot11i_wpa.h:163` | WEP IV头部长度 |
| `LEN_WEP_TSC` | 3 | `dot11i_wpa.h:161` | WEP TSC长度 |
| `LEN_ICV` | 4 | `dot11i_wpa.h:164` | ICV长度 |
| `LEN_TKIP_IV_HDR` | 8 | `dot11i_wpa.h:157` | TKIP IV头部长度 |
| `LEN_TKIP_MIC` | 8 | `dot11i_wpa.h:118` | TKIP MIC长度 |
| `LEN_KEY_DESC_IV` | 16 | `dot11i_wpa.h:42` | EAPoL-Key IV长度 |
| `LEN_PTK_KEK` | 16 | `dot11i_wpa.h:116` | PTK KEK长度 |
| `MAC_ADDR_LEN` | 6 | `dot11_base.h` | MAC地址长度 |

| 内存宏 | 展开 | 定义位置 |
|--------|------|---------|
| `os_alloc_mem(pAd, mem, size)` | `kmalloc(size, GFP_ATOMIC)` | `rt_linux.c:3051` |
| `os_free_mem(mem)` | `kfree(mem)` | `rt_linux.c:3129` |
| `NdisMoveMemory(d,s,l)` | `memmove(d,s,l)` | `rt_none.h:707` |
| `NdisZeroMemory(d,l)` | `memset(d,0,l)` | `rt_none.h:711` |
| `NdisEqualMemory(s1,s2,l)` | `!memcmp(s1,s2,l)` | `rt_none.h:717` |
| `cpu2le32(x)` | `SWAP32(x)` 或直接转换 | `rtmp_comm.h:192/207` |

---

## 7. 异常/错误路径汇总

| 文件 | 函数 | 行号 | 条件 | 行为 | 返回值 |
|------|------|------|------|------|--------|
| cmm_wep.c | RTMPInitWepEngine | L161-L165 | `seed == NULL` (alloc失败) | 打印error | VOID return |
| cmm_wep.c | RTMPSoftEncryptWEP | L232-L236 | `ARC4_CTX == NULL` | 打印error | FALSE |
| cmm_wep.c | RTMPSoftEncryptWEP | L238-L242 | `pKey->KeyLen == 0` | 释放ARC4_CTX, 打印error | FALSE |
| cmm_wep.c | RTMPSoftDecryptWEP | L297-L301 | `ARC4_CTX == NULL` | 打印error | FALSE |
| cmm_wep.c | RTMPSoftDecryptWEP | L303-L308 | `pKey->KeyLen == 0` | 释放ARC4_CTX, 打印error | FALSE |
| cmm_wep.c | RTMPSoftDecryptWEP | L320-L323 | `*DataByteCnt <= 4` | 释放ARC4_CTX | FALSE |
| cmm_wep.c | RTMPSoftDecryptWEP | L341-L346 | CRC32不匹配 | 释放ARC4_CTX, 打印error | FALSE |
| cmm_tkip.c | RTMPSoftDecryptTKIP | L738-L740 | `pKey->KeyLen == 0` | 打印error | FALSE |
| cmm_tkip.c | RTMPSoftDecryptTKIP | L785-L786 | `*DataByteCnt <= 8` | (无log) | FALSE |
| cmm_tkip.c | RTMPSoftDecryptTKIP | L805-L809 | CRC32不匹配 | 打印error | FALSE |
| cmm_tkip.c | RTMPSoftDecryptTKIP | L821-L830 | MIC不匹配 | 打印error + RTMPReportMicError(STA) | FALSE |
| cmm_tkip.c | RTMPTkipCompareMICValue | L439-L443 | MIC不匹配 | 打印error | FALSE |
| cmm_tkip.c | TKIP_GTK_KEY_WRAP | L869-L873 | `pARC4_CTX == NULL` | 打印error | VOID return |

**注意**：`RTMPCalculateMICValue` (L470) 无返回值，无显式错误路径。

---

## 8. EXPORT_SYMBOL / 外部接口表

以下函数在三个文件中定义，被其他文件调用（跨编译单元接口）：

| 函数 | 定义文件 | 行号 | 外部调用者 |
|------|---------|------|-----------|
| `ARC4_INIT` | crypt_arc4.c | L44 | cmm_wep.c, cmm_tkip.c |
| `ARC4_Compute` | crypt_arc4.c | L83 | cmm_wep.c, cmm_tkip.c |
| `ARC4_Discard_KeyLength` | crypt_arc4.c | L115 | cmm_tkip.c |
| `RTMP_CALC_FCS32` | cmm_wep.c | L117 | cmm_wep.c(内部), cmm_tkip.c |
| `RTMPInitWepEngine` | cmm_wep.c | L150 | cmm_wep.c(内部) |
| `RTMPConstructWEPIVHdr` | cmm_wep.c | L193 | 其他文件可能调用 |
| `RTMPSoftEncryptWEP` | cmm_wep.c | L221 | cmm_wpa.c, sta_mgmt_auth.c |
| `RTMPSoftDecryptWEP` | cmm_wep.c | L281 | cmm_wpa.c |
| `RTMPTkipGetUInt32` | cmm_tkip.c | L155 | cmm_tkip.c(内部) |
| `RTMPTkipPutUInt32` | cmm_tkip.c | L186 | cmm_tkip.c(内部) |
| `RTMPTkipSetMICKey` | cmm_tkip.c | L217 | cmm_tkip.c(内部) |
| `RTMPTkipAppendByte` | cmm_tkip.c | L250 | cmm_tkip.c(内部) |
| `RTMPTkipAppend` | cmm_tkip.c | L295 | cmm_tkip.c(内部) |
| `RTMPTkipGetMIC` | cmm_tkip.c | L325 | cmm_tkip.c(内部) |
| `RTMPInitMICEngine` | cmm_tkip.c | L365 | cmm_tkip.c(内部) |
| `RTMPTkipCompareMICValue` | cmm_tkip.c | L409 | cmm_wpa.c |
| `RTMPCalculateMICValue` | cmm_tkip.c | L470 | 未知（可能是函数指针调用） |
| `tkip_sbox` | cmm_tkip.c | L575 | cmm_tkip.c(内部) |
| `rotr1` | cmm_tkip.c | L588 | cmm_tkip.c(内部) |
| `RTMPTkipMixKey` | cmm_tkip.c | L601 | cmm_tkip.c(内部) |
| `RTMPSoftDecryptTKIP` | cmm_tkip.c | L690 | cmm_wpa.c |
| `TKIP_GTK_KEY_WRAP` | cmm_tkip.c | L856 | 其他文件 |
| `TKIP_GTK_KEY_UNWRAP` | cmm_tkip.c | L890 | 其他文件 |

**未使用函数**：搜索结果显示 `RTMPCalculateMICValue` 仅在 `cmm_tkip.c` 内部定义，在本仓库的 `cmm_wpa.c` 及其他文件中未找到调用点。可能是历史遗留接口、或不在此源代码树中的外部调用者通过函数指针调用。

---

## 附注

- **分析边界**：所有被调系统函数（`kmalloc`, `kfree`, `memmove`, `memset`, `memcmp`）未深度追溯。
- **条件编译分支覆盖**：
  - `CFG_BIG_ENDIAN` / 默认小端 — 位域打包顺序不同
  - `CONFIG_AP_SUPPORT` / `CONFIG_STA_SUPPORT` — AP/STA模式差异
  - `APCLI_SUPPORT` — AP-Client中继路径
  - `IGMP_SNOOP_SUPPORT` — 组播侦听
  - `ETH_CONVERT_SUPPORT` — 以太网转换
  - `MEM_ALLOC_INFO_SUPPORT` — 内存分配调试
  - `VENDOR_FEATURE4_SUPPORT` — 厂商特性计数
- **内存模型**：`os_alloc_mem` 使用 `GFP_ATOMIC`（不可睡眠），故所有函数均可在中断上下文调用。
- **代码注释质量**：函数头部有Routine Description但部分参数描述不完整。函数体内部注释稀少（特别是 `RTMPCalculateMICValue` 和 `RTMPTkipMixKey`）。

