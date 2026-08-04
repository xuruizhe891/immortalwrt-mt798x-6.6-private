# 全链追溯报告：mlo_sec.c（226 行）

**目标文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/security/mlo_sec.c`  
**代码性质**: MediaTek MT798x Wi-Fi 7 SDK 安全模块（MLO 多链路安全）  
**追溯日期**: 2026-07-11  
**边界约束**: 只读不修改，所有输出中文  

---

## 0. 条件编译全景

该文件被四层防护套统领，每层控制不同函数集合：

```
#ifndef RT_CFG80211_SUPPORT  ─── 整个文件 (CFG80211 模式下全部跳过)
  #ifdef DOT11_EHT_BE  ─── build_mlo_link_kde, parse_mlo_link_kde, build_mlo_gtk_kde
    #ifdef DOT11W_PMF_SUPPORT  ─── build_mlo_igtk_kde
    #ifdef BCN_PROTECTION_SUPPORT  ─── build_mlo_bigtk_kde
```

| 编译宏 | 控制函数 | 默认值猜测 |
|--------|----------|-----------|
| `RT_CFG80211_SUPPORT` | 全部 | CFG80211 内核态栈时禁用传统驱动安全路径 |
| `DOT11_EHT_BE` | MLO 前三个函数 | 802.11be Extreme High Throughput 使能 |
| `DOT11W_PMF_SUPPORT` | `build_mlo_igtk_kde` | 802.11w Protected Management Frames |
| `BCN_PROTECTION_SUPPORT` | `build_mlo_bigtk_kde` | 802.11 Beacon Protection |

---

## 1. 文件级依赖链

```
mlo_sec.c
  ├─ #include "rt_config.h"  (第 20 行)
  │    └─ 间接引入所有 MTK SDK 头文件
  │         ├─ rtmp_def.h    → EID_STRUCT, IE_RSNXE 等
  │         ├─ oid.h         → MAC_ADDR_LEN (=6)
  │         ├─ os/rt_linux.h → NdisMoveMemory → memmove, MAC_ADDR_LEN
  │         ├─ common/security/sec.h       → build_rsnxe_ie 声明
  │         ├─ common/security/wpa.h       → WPA_ConstructKdeHdr 声明, IS_CIPHER_*
  │         ├─ common/security/sec_cmm.h   → IS_CIPHER_* 宏, SECURITY_CONFIG 定义
  │         ├─ common/security/dot11i_wpa.h→ KDE_MLO_* 枚举, LEN_* 常量
  │         ├─ common/security/pmf_cmm.h   → PMF_CFG, bcn_protection_cfg 定义
  │         ├─ common/security/pmf.h       → 间接依赖
  │         ├─ hw_ctrl/cmm_asic.h         → AsicGetTxTsc 声明, archGetTxTsc 函数指针
  │         └─ mcu/mt_cmd.h               → TSC_TYPE_*_MASK 枚举
```

---

## 2. 函数调用链全局图

```
bss_mngr_sec.c
  ├─ build_mlo_kde(data_type, entry, is_all_link, buf, offset)
  │    ├─ [KDE_MLO_GTK]    → build_mlo_gtk_kde()   ───(本文件)
  │    ├─ [KDE_MLO_IGTK]   → build_mlo_igtk_kde()  ───(本文件, PMF)
  │    ├─ [KDE_MLO_BIGTK]  → build_mlo_bigtk_kde() ───(本文件, BCN_PROT)
  │    └─ [KDE_MLO_LINK]   → build_mlo_link_kde()  ───(本文件)
  │
  └─ parse_all_mlo_link_kde() → parse_mlo_link_kde() ───(本文件)
```

---

## 3. 函数级全链追溯

---

### 3.1 `build_mlo_link_kde()`（第 23–62 行）

#### 入口信息

| 项目 | 内容 |
|------|------|
| 入口点 | `bss_mngr_sec.c:79` — `pos = build_mlo_link_kde(entry_ptr, basic.link_id, pos, &offset)` |
| 原型 | `u8 *build_mlo_link_kde(IN struct _MAC_TABLE_ENTRY *entry, IN u8 link_id, IN u8 *buf, OUT ULONG *offset)` |
| 返回值 | 指向 buf 中 KDE 数据尾部的下一个写入位置 (`buf + len`) |
| 条件编译 | `#ifdef DOT11_EHT_BE` (第 22 行) + `#ifndef RT_CFG80211_SUPPORT` |

#### 代码摘要

```
固定初始 len = 13
sae_group = &entry->wdev->SecConfig
buf[len] = sae_group->RSNE_EID[1][0]           → RSNE 元素 ID
len += 1
buf[len] = sae_group->BCN_RSNE_Len[1]           → RSNE 长度
len += 1
NdisMoveMemory(buf+len, BCN_RSNE_Content[1], BCN_RSNE_Len[1])  → RSNE 内容
len += BCN_RSNE_Len[1]
rsnxe_len = build_rsnxe_ie(entry->wdev, sae_group, buf+len)   → RSNXE 内容
len += rsnxe_len
WPA_ConstructKdeHdr(KDE_MLO_LINK, len-6, buf)  → 在 buf[0..5] 写 KDE 头
buf[6] = link_id                                → link_id 低 4 位
if (BCN_RSNE_Len[1] != 0)  buf[6] |= BIT(4)    → RSNE present 标志
if (rsnxe_len != 0)        buf[6] |= BIT(5)    → RSNXE present 标志
NdisMoveMemory(buf+7, entry->wdev->if_addr, 6) → AP 的 MAC 地址
*offset += len
return buf + len
```

#### 调用链展开

```
build_mlo_link_kde
  ├─ build_rsnxe_ie(wdev, sae_group, buf+len)
  │    ├─ 文件: cmm_sec.c:1933
  │    ├─ 功能: 构建 RSNXE (Robust Security Network Extension) IE
  │    ├─ 逻辑流:
  │    │    wdev/sec_cfg 空检查 → return 0
  │    │    IS_AKM_SAE() 检查 → 非 SAE AKM 则 return 0
  │    │    cap = 0
  │    │    SAE H2E 使能 → cap |= BIT(5)  (IE_RSNXE_CAPAB_SAE_H2E)
  │    │    SAE PK 使能 → cap |= BIT(6)  (IE_RSNXE_CAPAB_SAE_PK)
  │    │    cap == 0 → return 0 (无能力则跳过)
  │    │    buf == NULL → return 3 (查询长度)
  │    │    写 IE_RSNXE(244), len=1, cap 到 buf
  │    │    return 3
  │    ├─ 关键数据结构:
  │    │    struct wifi_dev *wdev
  │    │    struct _SECURITY_CONFIG *sec_cfg  (含 sae_cap gen_pwe_method, sae_pk_en)
  │    ├─ 宏: IS_AKM_SAE() — 检查 AKMMap 中的 SAE 位 (SEC_AKM_SAE_SHA256/FT_SAE_SHA256/SAE_EXT/FT_SAE_EXT)
  │    ├─ 常量: IE_RSNXE=244, IE_RSNXE_CAPAB_SAE_H2E=5, IE_RSNXE_CAPAB_SAE_PK=6
  │    ├─ 异常路径:
  │    │    wdev/sec_cfg 为 NULL → return 0 (静默跳过)
  │    │    非 SAE AKM → return 0
  │    │    所有能力位为 0 → return 0
  │    └─ 返回值: 成功 3，失败 0
  │
  └─ WPA_ConstructKdeHdr(KDE_MLO_LINK, len-6, buf)
       ├─ 文件: cmm_wpa.c:3276
       ├─ 功能: 在 buf 头部构建 WPA KDE 头部 (6 字节)
       ├─ 逻辑流:
       │    pHdr = (PKDE_HDR)buf
       │    NdisZeroMemory(pHdr, 6)
       │    pHdr->Type = 0xdd (WPA_KDE_TYPE)
       │    pHdr->Len = 4 + data_len  (data_len = len-6)
       │    NdisMoveMemory(pHdr->OUI, OUI_WPA2, 3)  → OUI_WPA2 = {0x00, 0x0F, 0xAC}
       │    pHdr->DataType = KDE_MLO_LINK (19)
       ├─ 关键数据结构:
       │    KDE_HDR { Type(1), Len(1), OUI(3), DataType(1), octet[0] }
       ├─ 常量: WPA_KDE_TYPE=0xdd, OUI_WPA2={0x00,0x0F,0xAC}
       └─ 返回值: void (就地修改 buf)
```

#### 返回值处理

| 路径 | 条件 | 返回值 | 调用方行为 |
|------|------|--------|-----------|
| 正常 | 全部成功 | `buf + len` (指向 KDE 数据尾部) | `bss_mngr_sec.c:79` 赋值给 `pos`，循环中继续拼接 |

#### 异常路径

| 异常 | 处理方式 | 影响 |
|------|----------|------|
| `entry->wdev` 为 NULL | **无检查** | 直接访问 NULL 指针 → 崩溃 |
| `entry->wdev->SecConfig.BCN_RSNE_Len[1]` 为 0 | `len` 不加 RSNE 长度 | KDE 中无 RSNE，flag bit(4)=0 |
| `build_rsnxe_ie` 返回 0 | `len` 不增加 | KDE 中无 RSNXE，flag bit(5)=0 |
| `buf` 空间不足 | **无边界检查** | 缓冲区溢出 → 内核内存损坏 |

#### 关键变量生命周期

| 变量 | 定义行 | 来源 | 生命周期 |
|------|--------|------|----------|
| `len` | L29 | 初始值 13 | 函数内累加 |
| `sae_group` | L31 | `&entry->wdev->SecConfig` | 指针，函数内有效 |
| `rsnxe_len` | L30 | `build_rsnxe_ie()` 返回值 | 函数内有效 |
| `*offset` | 参数 | 调用方 `ULONG` 变量 | 函数内累加，调用方可见 |

---

### 3.2 `parse_mlo_link_kde()`（第 64–109 行）

#### 入口信息

| 项目 | 内容 |
|------|------|
| 入口点 | `bss_mngr_sec.c:128` — `parse_mlo_link_kde(kde_ptr->octet, kde_ptr->Len-4, &link_id, &link_mac_addr, NULL, NULL)` |
| 原型 | `int parse_mlo_link_kde(IN u8 *buf, IN u32 buf_len, OUT u8 *link_id, OUT u8 **link_mac, OUT u8 **rsne, OUT u8 **rsnxe)` |
| 返回值 | `int`：0 成功，-1 失败 |
| 条件编译 | `#ifdef DOT11_EHT_BE` + `#ifndef RT_CFG80211_SUPPORT` |

#### 代码摘要

```
if (buf_len < 7) { MTWF_DBG(..., "wrong kde len %d\n", buf_len); return -1; }
is_rsne_existed  = (buf[0] & 0x10) ? TRUE : FALSE
is_rsnxe_existed = (buf[0] & 0x20) ? TRUE : FALSE
if (link_id)   *link_id   = buf[0] & 0x0f
if (link_mac)  *link_mac  = buf + 1
if (rsne) {
    if (!is_rsne_existed) *rsne = NULL
    else                  *rsne = buf + 1 + MAC_ADDR_LEN  (= buf+7)
}
if (rsnxe) {
    if (!is_rsnxe_existed)                                    *rsnxe = NULL
    else if (is_rsne_existed)  eid = (EID_STRUCT*)(buf+7); *rsnxe = buf+7 + eid->Len + 2
    else                       *rsnxe = buf + 1 + MAC_ADDR_LEN  (= buf+7)
}
return 0
```

#### 调用链展开

无外部函数调用，仅使用 `EID_STRUCT` 解析结构和 `MAC_ADDR_LEN`(6) 常量。

#### 关键数据结构

```
EID_STRUCT (rtmp_def.h:1080)  ─  4 字节（含 padding 则对齐）
  ┌──────┬──────┬────────┐
  │ Eid  │ Len  │ Octet[]│  ← 1 字节 Element ID, 1 字节长度, 变长内容
  └──1───┴──1───┴───n────┘
  总头部: 2 字节 (Eid + Len)
  所以: eid->Len 是 Octet 的长度; eid->Len + 2 是整个 IE 的长度
```

#### 返回值处理

| 路径 | 条件 | 返回值 | 调用方行为 |
|------|------|--------|-----------|
| 正常 | `buf_len >= 7` | `0` | `bss_mngr_sec.c:131`: `if (ret) return ret` → 继续循环 |
| 失败 | `buf_len < 7` | `-1` | `bss_mngr_sec.c:131-132`: `return ret;` → 函数退出 |

#### 异常路径

| 异常 | 处理方式 | 影响 |
|------|----------|------|
| `buf_len < 7` | 打印 `MTWF_DBG` 并 `return -1` | 调用方中断解析 |
| `link_id/link_mac/rsne/rsnxe` 为 NULL | **有检查**: `if (link_id) *link_id = ...` | 安全跳过 |
| `eid->Len` 超大 | **无范围检查** | 指针越界 → 读到错误内存 |
| RSNE 存在但 RSNXE 计算中 `eid->Len` 超出 `buf_len` | **无越界保护** | `*rsnxe = buf + 7 + eid->Len + 2` 可能越界 |

---

### 3.3 `build_mlo_gtk_kde()`（第 111–146 行）

#### 入口信息

| 项目 | 内容 |
|------|------|
| 入口点 | `bss_mngr_sec.c:66` — `pos = build_mlo_gtk_kde(entry_ptr, basic.link_id, pos, &offset)` |
| 原型 | `u8 *build_mlo_gtk_kde(IN struct _MAC_TABLE_ENTRY *entry, IN u8 link_id, IN u8 *buf, OUT ULONG *offset)` |
| 返回值 | `buf + 13 + gtk_len` (指向 KDE 数据尾部) |
| 条件编译 | `#ifdef DOT11_EHT_BE` |

#### 代码摘要

```
sae_group = &entry->wdev->SecConfig
gtk_len = 0
if IS_CIPHER_CCMP128(GroupCipher) → gtk_len = 16 (LEN_CCMP128_TK)
else if IS_CIPHER_CCMP256          → gtk_len = 32
else if IS_CIPHER_GCMP128          → gtk_len = 16
else if IS_CIPHER_GCMP256          → gtk_len = 32
WPA_ConstructKdeHdr(KDE_MLO_GTK, gtk_len+7, buf)
buf[6] = (GroupKeyId & 0x03) | (link_id << 4)
AsicGetTxTsc(pAd, wdev, TSC_TYPE_GTK_PN_MASK, tx_tsc)
NdisMoveMemory(buf+7,  tx_tsc,  LEN_WPA_TSC)    → 6 字节 PN
NdisMoveMemory(buf+13, GTK,     gtk_len)          → GTK 密钥
*offset += 13 + gtk_len
return buf + 13 + gtk_len
```

#### 调用链展开

```
build_mlo_gtk_kde
  ├─ WPA_ConstructKdeHdr(KDE_MLO_GTK, gtk_len+7, buf)
  │    └─ 同 3.1 节，DataType = KDE_MLO_GTK (16)
  │
  └─ AsicGetTxTsc(pAd, wdev, TSC_TYPE_GTK_PN_MASK, tx_tsc)
       ├─ 文件: cmm_asic.c:914
       ├─ 功能: 从硬件获取 Group Key 的发送 TSC (Packet Number)
       ├─ 逻辑流:
       │    arch_ops = hc_get_arch_ops(pAd->hdev_ctrl)
       │    if arch_ops->archGetTxTsc:
       │        arch_ops->archGetTxTsc(pAd, wdev, pn_type_mask, pTxTsc)
       │        return
       │    AsicNotSupportFunc(pAd, __func__)
       ├─ 芯片级实现:
       │    MT7990 (mt7990.c:12506): arch_ops->archGetTxTsc = MtAsicGetTxTscByFw
       │    MT7992 (mt7992.c:13407): arch_ops->archGetTxTsc = MtAsicGetTxTscByFw
       │    MtAsicGetTxTscByFw 在 cmm_asic_mt_fw.c 中实现 → 通过 MCU 命令从固件读取
       ├─ 常量:
       │    TSC_TYPE_GTK_PN_MASK = (1 << 0) = 0x01
       │    TSC_TYPE_GTK_PN = 0
       ├─ 异常路径:
       │    archGetTxTsc 函数指针为 NULL → AsicNotSupportFunc → 打印不支持
       └─ 返回值: void (通过参数 pTxTsc 返回 6 字节 PN)
```

#### 返回值处理

| 路径 | 条件 | 返回值 | 调用方行为 |
|------|------|--------|-----------|
| 正常 | 全部成功 | `buf + 13 + gtk_len` | 循环中继续拼接 pos |
| 无匹配 cipher | 所有 IS_CIPHER 均不成立 | `gtk_len=0` → `buf+13` | 写入 13 字节但不含 GTK 密钥 |

#### 异常路径

| 异常 | 处理方式 | 影响 |
|------|----------|------|
| cipher 无匹配 | `gtk_len` 保持 0 | GTK 长度 0，`NdisMoveMemory` 复制 0 字节 |
| `AsicGetTxTsc` 未实现 | 打印日志，`tx_tsc` 全零 | 使用全零 PN → 安全但不可用 |
| `entry->wdev` 为 NULL | **无检查** | 空指针访问 → 崩溃 |
| `sae_group->GroupCipher` 无效 | `gtk_len` 为 0 | GTK KDE 不包含密钥数据 |

---

### 3.4 `build_mlo_igtk_kde()`（第 149–182 行）

#### 入口信息

| 项目 | 内容 |
|------|------|
| 入口点 | `bss_mngr_sec.c:70` — `pos = build_mlo_igtk_kde(entry_ptr, basic.link_id, pos, &offset)` |
| 原型 | `u8 *build_mlo_igtk_kde(IN struct _MAC_TABLE_ENTRY *entry, IN u8 link_id, IN u8 *buf, OUT ULONG *offset)` |
| 返回值 | `buf + 15 + igtk_len` |
| 条件编译 | `#ifdef DOT11W_PMF_SUPPORT` (第 148 行) |

#### 代码摘要

```
sae_group = &entry->wdev->SecConfig
pmf_cfg   = &sae_group->PmfCfg
idx = (pmf_cfg->IGTK_KeyIdx == 4) ? 0 : 1
igtk_len = LEN_BIP128_IGTK (16)
if IS_CIPHER_BIP_CMAC128(igtk_cipher) || IS_CIPHER_BIP_GMAC128(igtk_cipher) → igtk_len = 16
else if IS_CIPHER_BIP_CMAC256 || IS_CIPHER_BIP_GMAC256 → igtk_len = 32
WPA_ConstructKdeHdr(KDE_MLO_IGTK, igtk_len+9, buf)
buf[6] = IGTK_KeyIdx
NdisMoveMemory(buf+8,  IPN[idx], LEN_WPA_TSC)    → 6 字节 IPN
buf[14] = (link_id << 4)
NdisMoveMemory(buf+15, IGTK, igtk_len)             → IGTK 密钥
*offset += 15 + igtk_len
return buf + 15 + igtk_len
```

#### 调用链展开

`WPA_ConstructKdeHdr(KDE_MLO_IGTK, igtk_len+9, buf)` — DataType = KDE_MLO_IGTK (17)，其余同 3.1

#### 关键数据结构

```
PMF_CFG (pmf_cmm.h:62-92)
  IGTK_KeyIdx       — 4 或 5
  IGTK[2][32]       — 两个 IGTK (索引 0/1)
  IPN[2][6]         — 两个 IPN (IGTK Packet Number)
  igtk_cipher        — IGTK 密码套件类型
  ...
```

#### 返回值与异常路径

| 条件 | 行为 |
|------|------|
| BIP 算法匹配 | `igtk_len` 分别 16 或 32 |
| 无匹配 | 默认 `LEN_BIP128_IGTK` (16) |
| `pmf_cfg->IGTK_KeyIdx` 非 4 非 5 | `idx = 1`，读取 `IPN[1]` 和 `IGTK[1]` |
| `entry->wdev` 为 NULL | **无检查** → 崩溃 |

---

### 3.5 `build_mlo_bigtk_kde()`（第 186–223 行）

#### 入口信息

| 项目 | 内容 |
|------|------|
| 入口点 | `bss_mngr_sec.c:75` — `pos = build_mlo_bigtk_kde(entry_ptr, basic.link_id, pos, &offset)` |
| 原型 | `u8 *build_mlo_bigtk_kde(IN struct _MAC_TABLE_ENTRY *entry, IN u8 link_id, IN u8 *buf, OUT ULONG *offset)` |
| 返回值 | `buf + 15 + bigtk_len` |
| 条件编译 | `#ifdef BCN_PROTECTION_SUPPORT` (第 185 行) |

#### 代码摘要

```
sae_group = &entry->wdev->SecConfig
bcn_prot_cfg = &sae_group->bcn_prot_cfg
idx = (bigtk_key_idx == 6) ? 0 : 1
bigtk_len = LEN_BIP128_IGTK (16)
if IS_CIPHER_BIP_CMAC128(bigtk_cipher) || IS_CIPHER_BIP_GMAC128 → bigtk_len = 16
else if IS_CIPHER_BIP_CMAC256 || IS_CIPHER_BIP_GMAC256 → bigtk_len = 32
WPA_ConstructKdeHdr(KDE_MLO_BIGTK, bigtk_len+9, buf)
buf[6] = bigtk_key_idx
AsicGetTxTsc(pAd, wdev, TSC_TYPE_BIGTK_PN_MASK, tx_tsc)
NdisMoveMemory(buf+8,  tx_tsc, LEN_WPA_TSC)         → 6 字节 BIPN
buf[14] = (link_id << 4)
NdisMoveMemory(buf+15, bigtk, bigtk_len)               → BIGTK 密钥
*offset += 15 + bigtk_len
return buf + 15 + bigtk_len
```

#### 调用链展开

```
build_mlo_bigtk_kde
  ├─ WPA_ConstructKdeHdr(KDE_MLO_BIGTK, bigtk_len+9, buf)
  │    └─ DataType = KDE_MLO_BIGTK (18)
  └─ AsicGetTxTsc(pAd, wdev, TSC_TYPE_BIGTK_PN_MASK, tx_tsc)
       └─ 同 3.3，pn_type_mask = TSC_TYPE_BIGTK_PN_MASK = (1 << 2) = 0x04
```

#### 数据结构

```
bcn_protection_cfg (pmf_cmm.h:101-109)
  desired_bcn_prot_en   — 期望的 Beacon Protection 使能
  bcn_prot_en           — 实际 BCN Protection 使能
  bigtk_cipher          — BIGTK 密码套件
  bigtk_key_idx         — 6 或 7
  bigtk[2][32]          — 两个 BIGTK
  bipn[2][6]            — 两个 BIPN
```

---

## 4. 宏定义追溯

### 4.1 密码套件检测宏（sec_cmm.h）

所有 `IS_CIPHER_*` 宏都是位掩码检查：

```c
#define IS_CIPHER_CCMP128(Cipher)  (((Cipher) & (1 << SEC_CIPHER_CCMP128)) > 0)
#define IS_CIPHER_CCMP256(Cipher)  (((Cipher) & (1 << SEC_CIPHER_CCMP256)) > 0)
#define IS_CIPHER_GCMP128(Cipher)  (((Cipher) & (1 << SEC_CIPHER_GCMP128)) > 0)
#define IS_CIPHER_GCMP256(Cipher)  (((Cipher) & (1 << SEC_CIPHER_GCMP256)) > 0)
#define IS_CIPHER_BIP_CMAC128(Cipher)  (((Cipher) & (1 << SEC_CIPHER_BIP_CMAC128)) > 0)
#define IS_CIPHER_BIP_CMAC256(Cipher)  (((Cipher) & (1 << SEC_CIPHER_BIP_CMAC256)) > 0)
#define IS_CIPHER_BIP_GMAC128(Cipher)  (((Cipher) & (1 << SEC_CIPHER_BIP_GMAC128)) > 0)
#define IS_CIPHER_BIP_GMAC256(Cipher)  (((Cipher) & (1 << SEC_CIPHER_BIP_GMAC256)) > 0)
```

| SEC_CIPHER_MODE 枚举值 | 位位置 | len 宏 |
|------------------------|--------|--------|
| `SEC_CIPHER_CCMP128=6` | 1<<6=64 | `LEN_CCMP128_TK=16` |
| `SEC_CIPHER_CCMP256=7` | 1<<7=128 | `LEN_CCMP256_TK=32` |
| `SEC_CIPHER_GCMP128=8` | 1<<8=256 | `LEN_GCMP128_TK=16` |
| `SEC_CIPHER_GCMP256=9` | 1<<9=512 | `LEN_GCMP256_TK=32` |
| `SEC_CIPHER_BIP_CMAC128=10` | ... | `LEN_BIP128_IGTK=16` |
| `SEC_CIPHER_BIP_CMAC256=11` | ... | `LEN_BIP256_IGTK=32` |

### 4.2 KDE 类型枚举（dot11i_wpa.h:167-188）

```c
KDE_GTK       = 1   (非 MLO)
KDE_IGTK      = 9   (非 MLO)
KDE_BIGTK     = 14  (非 MLO)
KDE_MLO_GTK   = 16
KDE_MLO_IGTK  = 17
KDE_MLO_BIGTK = 18
KDE_MLO_LINK  = 19
```

### 4.3 KDE 头部结构（dot11i_wpa.h:239-245）

```
KDE_HDR ── 6 字节 ── 0xDD WPA KDE 格式
┌──────┬──────┬──────────┬──────────┐
│ Type │ Len  │ OUI[3]   │ DataType │
│ 0xDD │ N    │00-0F-AC  │ KDE_ID   │
└──1───┴──1───┴────3────┴────1─────┘
Len = 4 + data_len   (OUI(3) + DataType(1) + 数据)
```

### 4.4 NdisMoveMemory → memmove（rt_linux.h:510）

```c
#define NdisMoveMemory(Destination, Source, Length) memmove(Destination, Source, Length)
```

### 4.5 WPA_KDE_TYPE

```c
#define WPA_KDE_TYPE  0xdd
```

### 4.6 OUI_WPA2（cmm_wpa.c:46）

```c
UCHAR OUI_WPA2[3] = {0x00, 0x0F, 0xAC};  // IEEE 802.11i WPA2 OUI
```

---

## 5. KDE 布局图

### 5.1 MLO Link KDE

```
Offset  Size  Field
──────  ────  ─────────────────────────────────
 0       1    Type = 0xDD
 1       1    Len = 4 + (RSNE_Content_Len + RSNXE_len + 1)
 2       3    OUI = 00-0F-AC
 5       1    DataType = 19 (KDE_MLO_LINK)
 6       1    Flags: [link_id:4][rsv:1][rsne:1][rsnxe:1][rsv:1]
                 bit4=1 RSNE present, bit5=1 RSNXE present
 7       6    AP MAC address (if_addr)
13      RSNE   RSNE Content (if present)
13+R    RSNXE  RSNXE IE (3 bytes, if present)
```

### 5.2 MLO GTK KDE

```
Offset  Size  Field
──────  ────  ─────────────────────────────────
 0       1    Type = 0xDD
 1       1    Len = 4 + (7 + gtk_len) = 11 + gtk_len
 2       3    OUI = 00-0F-AC
 5       1    DataType = 16 (KDE_MLO_GTK)
 6       1    [kid:2][tx:1][rsv:1][link_id:4]
 7       6    TSC / PN (LEN_WPA_TSC)
13    gtk_len  GTK Key Data
```

### 5.3 MLO IGTK / BIGTK KDE

```
Offset  Size  Field
──────  ────  ─────────────────────────────────
 0       1    Type = 0xDD
 1       1    Len = 4 + (9 + igtk_len) = 13 + igtk_len
 2       3    OUI = 00-0F-AC
 5       1    DataType = 17 (IGTK) / 18 (BIGTK)
 6       1    Key Index (IGTK_KeyIdx / bigtk_key_idx)
 7       2    Reserved (NdisMoveMemory 跳过 buf[7])
 8       6    IPN (for IGTK) / BIPN (for BIGTK)
14       1    [rsv:4][link_id:4] (link_id << 4)
15   igtk_len  IGTK/BIGTK Key Data
```

---

## 6. 汇总表

| 函数 | 行号 | 条件编译 | 调用者 | 返回值类型 | 成功路径 | 失败路径 | 关键外部依赖 |
|------|------|----------|--------|-----------|----------|----------|-------------|
| `build_mlo_link_kde` | 23-62 | `DOT11_EHT_BE` | `bss_mngr_sec.c:79` | `u8 *` (buf 写终点) | 返回 buf+len | 无（不返回错误） | `build_rsnxe_ie`, `WPA_ConstructKdeHdr` |
| `parse_mlo_link_kde` | 64-109 | `DOT11_EHT_BE` | `bss_mngr_sec.c:128` | `int` (0/-1) | return 0 | return -1 (buf_len<7) | `EID_STRUCT` 解析 |
| `build_mlo_gtk_kde` | 111-146 | `DOT11_EHT_BE` | `bss_mngr_sec.c:66` | `u8 *` (buf 写终点) | 返回 buf+13+gtk_len | 无（不返回错误） | `WPA_ConstructKdeHdr`, `AsicGetTxTsc` |
| `build_mlo_igtk_kde` | 149-182 | `DOT11W_PMF_SUPPORT` | `bss_mngr_sec.c:70` | `u8 *` (buf 写终点) | 返回 buf+15+igtk_len | 无（不返回错误） | `WPA_ConstructKdeHdr` |
| `build_mlo_bigtk_kde` | 186-223 | `BCN_PROTECTION_SUPPORT` | `bss_mngr_sec.c:75` | `u8 *` (buf 写终点) | 返回 buf+15+bigtk_len | 无（不返回错误） | `WPA_ConstructKdeHdr`, `AsicGetTxTsc` |

---

## 7. 关键发现

### 7.1 安全缺陷

1. **`build_*_kde` 系列函数均无 `buf` 空间检查** — 调用方 `bss_mngr_sec.c` 中 `build_mlo_kde` 没有传入 `buf_size` 参数，所有构建函数直接向 `buf` 写入，一旦 `buf` 空间不足将导致 **内核栈/堆缓冲区溢出**。

2. **空指针风险** — `build_mlo_link_kde`、`build_mlo_gtk_kde`、`build_mlo_igtk_kde`、`build_mlo_bigtk_kde` 均不对 `entry->wdev` 做 NULL 检查，直接解引用取 `SecConfig`。调用方 `build_mlo_kde` 虽然有 `entry_ptr->wdev` 检查（第 55 行），但 `entry_ptr` 可能为 NULL 时通过 `goto next` 跳过而非返回错误。

3. **`parse_mlo_link_kde` 中 RSNXE 指针越界** — 当 `is_rsne_existed=TRUE` 时，`eid->Len` 的值没有与 `buf_len` 做边界校验，`*rsnxe = buf + 7 + eid->Len + 2` 可能越界到 `buf` 之外。

### 7.2 硬件交互路径

`AsicGetTxTsc` → `arch_ops->archGetTxTsc` → `MtAsicGetTxTscByFw`（芯片级固件命令）

这是唯一一条通过函数指针表（`_RTMP_ARCH_OP`）调用硬件固件的路径。两个 MT7990/MT7992 芯片实现均指向同一函数。函数指针若为 NULL，则降级为 `AsicNotSupportFunc` 打印日志。

### 7.3 编译时剪裁

四个编译宏（`RT_CFG80211_SUPPORT`、`DOT11_EHT_BE`、`DOT11W_PMF_SUPPORT`、`BCN_PROTECTION_SUPPORT`）构成层次化的功能剪裁：
- `RT_CFG80211_SUPPORT` 定义时 → 整个文件被跳过（使用内核 CFG80211 栈的安全路径）
- 仅 `DOT11_EHT_BE` → 只有 Link/GTK KDE 被编译
- `DOT11W_PMF_SUPPORT` 额外加入 → IGTK KDE
- `BCN_PROTECTION_SUPPORT` 额外加入 → BIGTK KDE

### 7.4 头部声明与实现分离

所有 5 个函数的声明在 `include/common/security/sec.h:267-301`（与实现文件的 `#ifndef RT_CFG80211_SUPPORT` 条件一致）。调用方 `bss_mngr_sec.c` 通过间接包含 `rt_config.h` 获取声明。

---

## 附录 A：被调函数索引

| 被调函数 | 所在文件 | 行号 | 类型 | 简介 |
|----------|----------|------|------|------|
| `build_rsnxe_ie` | `common/security/cmm_sec.c` | 1933 | 函数 | 构建 RSNXE IE（SAE H2E/PK 能力） |
| `WPA_ConstructKdeHdr` | `common/security/cmm_wpa.c` | 3276 | 函数 | 写 WPA KDE 头部（0xDD 格式） |
| `AsicGetTxTsc` | `hw_ctrl/cmm_asic.c` | 914 | 函数 | 从硬件/固件获取 TSC/PN |
| `NdisMoveMemory` | `os/rt_linux.h` | 510 | 宏→memmove | 内存复制（内核态） |
| `NdisZeroMemory` | `os/rt_linux.h` | 512 | 宏→memset | 内存清零 |
| `IS_CIPHER_CCMP128` | `sec_cmm.h` | 286 | 宏 | 检测 CCMP128 密码套件 |
| `IS_CIPHER_CCMP256` | `sec_cmm.h` | 287 | 宏 | 检测 CCMP256 密码套件 |
| `IS_CIPHER_GCMP128` | `sec_cmm.h` | 288 | 宏 | 检测 GCMP128 密码套件 |
| `IS_CIPHER_GCMP256` | `sec_cmm.h` | 289 | 宏 | 检测 GCMP256 密码套件 |
| `IS_CIPHER_BIP_CMAC128` | `sec_cmm.h` | 290 | 宏 | 检测 BIP-CMAC-128 |
| `IS_CIPHER_BIP_CMAC256` | `sec_cmm.h` | 291 | 宏 | 检测 BIP-CMAC-256 |
| `IS_CIPHER_BIP_GMAC128` | `sec_cmm.h` | 292 | 宏 | 检测 BIP-GMAC-128 |
| `IS_CIPHER_BIP_GMAC256` | `sec_cmm.h` | 293 | 宏 | 检测 BIP-GMAC-256 |
| `IS_AKM_SAE` | `sec_cmm.h` | 193 | 宏 | 检测 SAE AKM 位 |

## 附录 B：数据文件索引

| 数据结构 | 定义文件 | 行号 | 大小（估计） |
|----------|----------|------|-------------|
| `EID_STRUCT` | `rtmp_def.h` | 1080 | 3+ 字节 |
| `KDE_HDR` | `dot11i_wpa.h` | 239 | 6 字节 |
| `MLO_GTK_KDE` | `dot11i_wpa.h` | 264 | 7+ 字节 |
| `SECURITY_CONFIG` | `sec_cmm.h` | 406 | ~1.5 KB+ |
| `PMF_CFG` | `pmf_cmm.h` | 62 | ~128 字节 |
| `bcn_protection_cfg` | `pmf_cmm.h` | 101 | ~80 字节 |
| `_RTMP_ARCH_OP` | `cmm_asic.h` | (ops table) | ~100+ 函数指针 |
| `_MAC_TABLE_ENTRY` | 多个头文件 | - | ~1 KB+ |

---

*追溯结束。文件涉 5 个函数，4 层条件编译，约 8 个外部函数/宏调用，2 条硬件交互路径。*
