# Security 全链追溯报告：PMF + SAE

> **追溯日期**: 2026-07-11  
> **版本**: v20260711v2  
> **仓库**: immortalwrt-mt798x-6.6 (MediaTek SDK)  
> **文件路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/security/`  
> **范围**: `pmf/pmf.c` (2746 行) + `wpa3/sae.c` (5084 行)

---

## 目录

1. [总体架构](#1-总体架构)
2. [文件 1: pmf.c -- IEEE 802.11w PMF 全链追溯](#2-文件-1-pmfc)
3. [文件 2: sae.c -- WPA3 SAE 全链追溯](#3-文件-2-saec)
4. [有源码分析](#4-有源码分析)
5. [条件编译分支一览](#5-条件编译分支一览)
6. [汇总表](#6-汇总表)

---

## 1. 总体架构

```
+------------------------------------------------------------------+
|                     用户态 (iw, wpa_supplicant)                    |
+------------------------------------------------------------------+
        | nl80211 / cfg80211 / ioctl
        v
+------------------------------------------------------------------+
|                MTK cfg80211 适配层 (os/linux/cfg80211/)            |
+------------------------------------------------------------------+
        |                              ^
        v                              |
+------------------------------------------------------------------+
|  PMF (pmf.c)  |  SAE (sae.c)  |  WPA (cmm_wpa.c)  |  ECC (ecc.c) |
|  802.11w 保护  |  WPA3 握手    |  4-way handshake   |  椭圆曲线     |
|  管理帧加密    |  SAE 协议     |  TKIP/CCMP        |  大数运算     |
+------------------------------------------------------------------+
        |                              ^
        v                              |
+------------------------------------------------------------------+
|  crypt_aes.c  |  crypt_hmac.c  |  crypt_sha2.c  |  crypt_bignum.c |
|  AES-CMAC     |  HMAC-SHA256   |  SHA-256/384/512 |  bignum 基础   |
|  AES-GMAC     |  HMAC-SHA384   |                  |                |
|  AES-SIV      |  HMAC-SHA512   |                  |                |
+------------------------------------------------------------------+
        |                              ^
        v                              |
+------------------------------------------------------------------+
|  有源码 ──── 以下为 MTK 闭源/预编译部分                           |
|  cmm_data.c 中的 MiniportMMRequest() (Send MLME frames to HW)     |
|  MakeOutgoingFrame() (vararg frame builder, 在预编译 .o 中)        |
|  AsicBssInfoUpdate() (写硬件寄存器)                                 |
|  MlmeAllocateMemory() / MlmeFreeMemory()                          |
|  MacTableLookup() / MacTableDeleteEntry()                         |
|  RTMPSetTimer() / RTMPCancelTimer() / RTMPInitTimer()              |
|  RandomByte() / MtRandom8() (硬件随机数)                           |
|  WPA_ConstructKdeHdr() / WPA_ExtractSuiteFromRSNIE()              |
+------------------------------------------------------------------+
        |
        v
+------------------------------------------------------------------+
|                     MT798x 硬件 / 固件                              |
+------------------------------------------------------------------+
```

---

## 2. 文件 1: pmf.c

### 2.1 概要

| 属性 | 值 |
|------|-----|
| 路径 | `common/security/pmf/pmf.c` |
| 行数 | 2746 |
| 条件编译守卫 | `#ifdef DOT11W_PMF_SUPPORT` (第23行) |
| 所属标准 | IEEE 802.11w-2009 |
| 核心职责 | Protected Management Frame: SA Query, BIP (CMAC/GMAC), IGTK 派生, 帧分类加密 |

### 2.2 函数调用链 (按代码顺序)

#### 2.2.1 SA Query 发送（SA Query Request/Response）

```
上层触发
  │
  ├── PMF_MlmeSAQueryReq(pAd, pEntry)  [行62]
  │   ├── MgtMacHeaderInit() / ApCliMgtMacHeaderInit()  [行102-122]
  │   ├── MakeOutgoingFrame()  [行131]  ───> 有源码
  │   ├── build_oci_ie()  [行129]  ───> 有源码 (OCV)
  │   ├── RTMPSetTimer()  [行140,146]  ───> 有源码
  │   ├── MiniportMMRequest()  [行150]  ───> 有源码(发帧)
  │   └── os_free_mem()  [行151]
  │
  ├── PMF_PeerSAQueryReqAction(pAd, Elem)  [行159]
  │   ├── MacTableLookup() / MacTableLookup2()  [行182,186]
  │   ├── parse_oci_ie()  [行221]  ───> 闭源
  │   ├── MgtMacHeaderInit() / ApCliMgtMacHeaderInit()  [行247-263]
  │   ├── build_oci_ie()  [行272]
  │   ├── MakeOutgoingFrame()  [行274]  ───> 闭源
  │   └── MiniportMMRequest()  [行282]  ───> 闭源
  │
  └── PMF_PeerSAQueryRspAction(pAd, Elem)  [行289]
      ├── MacTableLookup() [行307/311]
      ├── parse_oci_ie()  [行338]
      ├── RTMPCancelTimer()  [行349-350]  ───> 闭源
      └── (比较 TransactionID)
```

#### 2.2.2 SA Query 超时处理

```
PMF_SAQueryTimeOut()  [行358] ─── 定时器回调
  ├── RTMPCancelTimer()  [行376-377]
  ├── cntl_disconnect_request()  [行378]  ───> 闭源 (控制面断开)
  ├── mac_entry_delete()  [行391]  ───> 闭源
  └── (AP模式: 删除 STA 条目)

PMF_SAQueryConfirmTimeOut()  [行399] ─── 确认超时回调
  └── PMF_MlmeSAQueryReq(pAd, pEntry)  [行413]  ─── 重发 SA Query
```

#### 2.2.3 BIP (Broadcast Integrity Protocol)

```
PMF_AddBIPMIC()  [行418]
  ├── MakeOutgoingFrame()  [行458]  ───> 闭源
  └── (在广播鲁棒管理帧后添加 MMIE)

PMF_ConstructBIPAad()  [行472]
  └── NdisMoveMemory()  ─── 构造 AAD 头部

PMF_CalculateBIPCMAC()  [行490]
  ├── os_alloc_mem()  [行504]
  ├── AES_CMAC()  [行519]  ───> open source (crypt_aes.c)
  └── os_free_mem()  [行522]

PMF_CalculateBIPGMAC()  [行526]
  ├── os_alloc_mem()  [行544]
  ├── AES_GMAC()  [行572]  ───> open source (crypt_aes.c)
  └── os_free_mem()  [行575]

PMF_EncapBIPAction()  [行1272]
  ├── wdev_search_by_address()  [行1296]
  ├── PMF_ConstructBIPAad()  [行1368]
  ├── PMF_CalculateBIPCMAC() / PMF_CalculateBIPGMAC()  [行1372-1388]
  └── (设置 FC.Wep = 0)

PMF_ExtractBIPAction()  [行1421]
  ├── MacTableLookup()  [行1442]
  ├── PMF_ConstructBIPAad()  [行1520]
  ├── PMF_CalculateBIPCMAC() / PMF_CalculateBIPGMAC()  [行1524-1545]
  └── NdisEqualMemory()  [行1556] ─── 比较 MIC
```

#### 2.2.4 IGTK 生命周期

```
PMF_DeriveIGTK()  [行598]
  └── RandomByte()  [行605]  ───> 闭源 (硬件随机数)

PMF_InsertIGTKKDE()  [行714]
  └── insert_igtk_kde()  [行608]
      ├── WPA_ConstructKdeHdr()  [行681]  ───> 闭源
      └── NdisMoveMemory / NdisZeroMemory

PMF_ExtractIGTKKDE()  [行738]
  └── NdisMoveMemory()  ─── 从帧中解析 IGTK
```

#### 2.2.5 RSN IE 构建/验证

```
PMF_MakeRsnIeGMgmtCipher()  [行791]
  └── NdisMoveMemory()  ─── 插入 BIP 密码套件 OUI

PMF_RsnCapableValidation()  [行849]
  ├── WPA_ExtractSuiteFromRSNIE()  [行863,912,956]  ───> 闭源
  ├── WPA_ExtractSuiteFromRSNIE(RSN_CAP_INFO)   ─── 解析 MFPC/MFPR
  ├── WPA_ExtractSuiteFromRSNIE(AKM_SUITE)       ─── 解析 AKM
  └── WPA_ExtractSuiteFromRSNIE(G_MGMT_SUITE)    ─── 解析管理组密码
```

#### 2.2.6 帧分类

```
PMF_RobustFrameClassify()  [行1011]
  ├── wdev_search_by_address()  [行1100]
  ├── GetStaCfgByWdev()  [行1111]
  └── (返回: NORMAL_FRAME / UNICAST_ROBUST_FRAME /
          GROUP_ROBUST_FRAME / NOT_ROBUST_*_FRAME)
```

#### 2.2.7 TX/RX 框架

```
PMF_PerformTxFrameAction()  [行1683]
  ├── MacTableLookup() / MacTableLookup2()  [行1696-1700]
  ├── IS_HIF_TYPE(pAd, HIF_MT)  ─── HIF类型判断
  ├── tr_entry_get()  [行1705]
  ├── PMF_RobustFrameClassify()  [行1718]
  ├── PMF_EncapBIPAction()  [行1732] (GROUP_ROBUST时)
  ├── PMF_FillMMIE()  [行1765]
  └── (*prot) 设置保护标记  ───> 硬件后续使用

PMF_PerformRxFrameAction()  [行1798]
  ├── entry_get()  [行1813]
  ├── MacTableLookup() / MacTableLookup2()  [行1824-1828]
  ├── PMF_RobustFrameClassify()  [行1839]
  ├── PMF_DecryptUniRobustFrameAction()  [行1893] (条件编译 SOFT_ENCRYPT)
  └── PMF_ExtractBIPAction()  [行1910/2001] (条件编译 SOFT_BIP)
```

#### 2.2.8 配置接口

```
Set_PMF_Config()  [行2055]  ─── cfg80211 配置入口
  └── 设置 Desired_MFPC / Desired_MFPR / Desired_PMFSHA256

Set_PMFMFPC_Proc()  [行2151]  ─── ioctl 接口
Set_PMFMFPR_Proc()  [行2221]
Set_PMFSHA256_Proc()  [行2278]
mtk_cfg80211_set_pmf_sha256()  [行2335]
Set_PMFSA_Q_Proc()  [行2386]
  ├── MacTableLookup()  [行2414]
  ├── tr_entry_get()  [行2427]
  └── PMF_MlmeSAQueryReq()  [行2448]  ─── SA Query 触发

SetWdevBIP()  [行2456]  ─── 设置 BIP 密码套件
Set_ApCliPMFMFPC_Proc()  [行2484]  ─── APCLI 配置
Set_ApCliPMFMFPR_Proc()  [行2551]
Set_ApCliPMFSHA256_Proc()  [行2614]
Set_ApCli_BIP()  [行2652]  ─── APCLI BIP 配置
```

#### 2.2.9 BCN Protection (条件编译)

```
build_bcn_mmie()  [行2679]  ─── 构建 Beacon MMIE
insert_bigtk_kde()  [行2713]  ─── 插入 BIGTK KDE
get_bigtk_table_idx()  [行2724]
bcn_prot_update_bipn()  [行2730]
  └── AsicBssInfoUpdate()  [行2742]  ───> 闭源 (更新硬件)
```

---

## 3. 文件 2: sae.c

### 3.1 概要

| 属性 | 值 |
|------|-----|
| 路径 | `common/security/wpa3/sae.c` |
| 行数 | 5084 |
| 条件编译守卫 | `#if !defined(RT_CFG80211_SUPPORT)` + `#if defined(DOT11_SAE_SUPPORT) \|\| defined(SUPP_SAE_SUPPORT)` |
| 所属标准 | IEEE 802.11-2016 第12.4节 |
| 核心职责 | SAE (Simultaneous Authentication of Equals) 协议实现, H2E, SAE-PK |

### 3.2 函数调用链

#### 3.2.1 SAE 状态机

```
sae_handle_auth(pAd, pSaeCfg, msg, msg_len, wdev, auth_seq, ...)  [行948]
  └── SAE 认证帧处理主入口
      ├── search_sae_instance()  [行963]  ─── 查找已有实例
      ├── sae_clear_retransmit_timer()  [行995]
      │
      ├── case SAE_COMMIT_SEQ:  [行1001]
      │   ├── create_sae_instance()  [行1056]  ─── 创建新实例
      │   ├── sae_parse_commit()  [行1074]  ─── 解析 Commit 帧
      │   ├── sae_check_rejected_group()  [行1166]
      │   ├── sae_check_token()  [行1176]
      │   ├── sae_build_token_req()  [行1187]  ─── (需要 token 时)
      │   └── sae_sm_step()  [行1195]  ─── 状态机推进
      │
      ├── case SAE_CONFIRM_SEQ:  [行1200]
      │   ├── sae_parse_confirm()  [行1214]  ─── 解析 Confirm 帧
      │   └── sae_sm_step()  [行1240]
      │
      └── sae_send_auth()  [行1257]  ─── 发送错误响应
```

#### 3.2.2 SAE 状态机步进

```
sae_sm_step(pAd, pSaeIns, auth_seq)  [行1288]
  │
  ├── F(NOTHING, COMMIT):  [行1298]
  │   ├── sae_prepare_commit()  [行1305]  ─── 派生 PWE + Commit
  │   ├── sae_process_commit()  [行1311]  ─── 处理对端 Commit
  │   ├── sae_send_auth_commit()  [行1316/1322]  ─── 发送 Commit
  │   ├── sae_send_auth_confirm()  [行1338]  ─── 发送 Confirm
  │   └── SET_CONFIRMED_STATE()  [行1340]
  │
  ├── F(COMMITTED, COMMIT):  [行1345]
  │   ├── sae_process_commit()  [行1352]
  │   ├── sae_send_auth_confirm()  [行1355]
  │   └── SET_CONFIRMED_STATE()  [行1357]
  │
  ├── F(COMMITTED, CONFIRM):  [行1362]
  │   └── sae_send_auth_commit()  [行1368]  ─── 重发 Commit
  │
  ├── F(CONFIRMED, COMMIT):  [行1373]
  │   ├── sae_process_commit()  [行1382]  ─── (如果需要)
  │   ├── sae_send_auth_commit()  [行1388]
  │   └── sae_send_auth_confirm()  [行1390]
  │
  └── F(CONFIRMED, CONFIRM):  [行1395]
      └── SET_ACCEPTED_STATE()  [行1411]  ─── 握手成功
```

#### 3.2.3 SAE 实例管理

```
create_sae_instance()  [行508]
  ├── delete_all_removable_sae_instance()  [行382]  ─── 清理可删实例
  └── sae_ins_init()  [行679]
      ├── NdisZeroMemory()
      ├── COPY_MAC_ADDR()
      ├── RTMPInitTimer()  [行696]  ───> 闭源
      └── SET_NOTHING_STATE()

search_sae_instance()  [行416]
  └── NdisAcquireSpinLock / NdisReleaseSpinLock
      └── RTMPEqualMemory()  ─── MAC 地址匹配

search_sae_instance_by_mlo_addr()  [行460]
  └── 同上, 额外匹配 MLD 地址

delete_sae_instance()  [行596]
  ├── delete_instance()  [行561]
  │   ├── RTMPReleaseTimer()  [行567]  ───> 闭源
  │   ├── group_op->sae_group_deinit()  ───> ecc/ffc
  │   ├── SAE_BN_FREE()  ───> crypt_bignum.c
  │   └── NdisZeroMemory()
  └── NdisAcquireSpinLock / NdisReleaseSpinLock
```

#### 3.2.4 Commit 消息处理

```
sae_parse_commit()  [行1613]
  ├── sae_group_allowed()  [行1631]
  │   └── sae_clear_data() + group_op->sae_group_init()  [行2665-2674]
  ├── sae_parse_commit_token_req()  [行1656]
  ├── sae_parse_commit_token()  [行1661]
  ├── sae_parse_commit_scalar()  [行1664]
  │   ├── SAE_BN_BIN2BI()  [行1773]
  │   └── SAE_BN_UCMP / SAE_BN_IS_ZERO / SAE_BN_IS_ONE  [行1800-1802]
  ├── sae_parse_commit_element()  [行1671]
  │   └── group_op->sae_parse_commit_element()  ───> ecc/ffc
  ├── group_op->sae_reflection_check()  [行1681]
  ├── sae_parse_password_identifier()  [行1689]
  ├── sae_parse_rejected_groups()  [行1696]
  ├── sae_parse_token_container()  [行1703]
  └── sae_parse_mlo_ie()  [行1709]  ─── (条件: DOT11_EHT_BE)
```

#### 3.2.5 密钥派生流水线

```
sae_prepare_commit()  [行2091]
  ├── group_op->sae_derive_pwe() / sae_derive_pwe_pt()  [行2099-2102]
  │   └── PWE 派生 (Hunting & Pecking / Hash-to-Element / SSWU)
  └── sae_derive_commit()  [行2111]

sae_derive_commit()  [行2115]
  ├── sae_gen_rand()  [行2583]
  │   ├── MtRandom8()  [行2602]  ───> 闭源 (硬件随机数)
  │   └── SAE_BN_BIN2BI()  [行2613]  ───> crypt_bignum.c
  ├── SAE_BN_MOD_ADD()  [行2150]  ─── commit-scalar = (rand + mask) mod r
  └── group_op->sae_derive_commit_element()  [行2159]  ─── COMMIT-ELEMENT

sae_process_commit()  [行2170]
  ├── group_op->sae_derive_k()  [行2182]  ─── K = scalar-op(...)
  └── sae_derive_key()  [行2186]

sae_derive_key()  [行2202]
  ├── hkdf_extract()  [行2231]  ─── keyseed = H(salt, k)
  ├── SAE_BN_MOD_ADD()  [行2247]
  ├── sae_kdf_hash()  [行2259/2262]  ─── KCK || PMK = KDF(keyseed, label, ...)
  │   └── KDF_256 / KDF_384 / KDF_512  [行322-327]  ───> open source (cmm_wpa.c)
  └── NdisCopyMemory()  ─── 保存 KCK/PMK/KEK
```

#### 3.2.6 Confirm 消息处理

```
sae_parse_confirm()  [行2491]
  ├── NdisMoveMemory()  ─── peer-send-confirm
  ├── sae_pk_parse_element()  [行2534]  ─── (SAE-PK supplicant)
  └── sae_check_confirm()  [行2546]

sae_check_confirm()  [行2550]
  └── group_op->sae_cn_confirm()  [行2564]  ─── 验证 Confirm
      └── sae_cn_confirm_cmm()  [行4345]
          ├── SAE_BN_BI2BIN_WITH_PAD()
          └── hkdf_extract()  [行4391]  ─── CN(KCK, ...) = HMAC-SHA256(...)

sae_send_auth_confirm()  [行2435]
  ├── sae_send_confirm 递增
  ├── group_op->sae_cn_confirm(is_send=TRUE)  [行2461]
  ├── sae_pk_build_fils_public_key()  [行2469]
  ├── sae_pk_build_fils_key_confirmation()  [行2471]
  ├── sae_pk_build_sae_pk_element()  [行2473]
  ├── eht_add_auth_rsp_ies()  [行2480]  ─── (条件: DOT11_EHT_BE)
  └── sae_send_auth()  [行2485]
```

#### 3.2.7 发送框架

```
sae_send_auth()  [行2276]
  ├── MlmeAllocateMemory()  [行2295]  ───> 闭源
  ├── MgtMacHeaderInitExt()  [行2300]  ───> closed source (mlme.c, open?)
  ├── MakeOutgoingFrame()  [行2304]  ───> 闭源
  ├── MiniportMMRequest()  [行2311]  ───> 闭源 (帧发送)
  └── MlmeFreeMemory()  [行2312]  ───> 闭源

sae_send_auth_commit()  [行2315]
  ├── os_alloc_mem()
  ├── SAE_BN_BI2BIN_WITH_PAD()  ─── scalar
  ├── SAE_BN_BI2BIN_WITH_PAD()  ─── element (x, y)
  ├── NdisMoveMemory()  ─── pwd-id, rejected-groups, token
  ├── eht_add_auth_rsp_ies()  [行2408]  ─── (条件: DOT11_EHT_BE)
  └── sae_send_auth()  [行2422]
```

#### 3.2.8 Token / Anti-Clogging

```
sae_build_token_req()  [行1528]
  ├── sae_renew_token_key()  [行1511]
  │   ├── NdisGetSystemUpTime()  [行1518]  ───> 闭源
  │   └── MtRandom8()  [行1524]
  └── RT_HMAC_SHA256()  [行1553]  ───> open source

sae_check_token()  [行1561]
  └── RT_HMAC_SHA256()  [行1572]  ─── 验证 token

sae_using_anti_clogging()  [行749]
  └── 检查阈值, 遍历实例
```

#### 3.2.9 ECC 群操作 (函数指针表)

```
const SAE_GROUP_OP ecc_group_op = {  [行8]
  .sae_group_init       = sae_group_init_ecc        [行4134]
  .sae_group_deinit     = sae_group_deinit_ecc      [行4203]
  .sae_cn_confirm       = sae_cn_confirm_ecc        [行4254]
  .sae_parse_commit_element = sae_parse_commit_element_ecc [行4398]
  .sae_derive_commit_element = sae_derive_commit_element_ecc [行4529]
  .sae_derive_pwe       = sae_derive_pwe_ecc        [行4614]
  .sae_derive_pwe_pt    = sae_derive_pwe_pt_ecc     [行4766]
  .sae_derive_k         = sae_derive_k_ecc          [行4970]
  .sae_reflection_check = sae_reflection_check_ecc  [行5056]
};

const SAE_GROUP_OP ffc_group_op = {  [行20]
  .sae_group_init       = sae_group_init_ffc        [行4158]
  .sae_group_deinit     = sae_group_deinit_ffc      [行4225]
  .sae_cn_confirm       = sae_cn_confirm_ffc        [行4296]
  .sae_parse_commit_element = sae_parse_commit_element_ffc [行4469]
  .sae_derive_commit_element = sae_derive_commit_element_ffc [行4579]
  .sae_derive_pwe       = sae_derive_pwe_ffc        [行4837]
  .sae_derive_k         = sae_derive_k_ffc          [行5005]
  .sae_reflection_check = sae_reflection_check_ffc  [行5072]
};
```

#### 3.2.10 ECC 底层操作

```
ECC 操作 (wpa3/ecc.c ─── open source)
├── ecc_point_init() / ecc_point_free()
├── ecc_point_is_on_curve()
├── ecc_point_find_by_x()
├── ecc_point_add()
├── ecc_point_inverse()
├── ECC_POINT_MUL()
├── SAE_ECC_3D_to_2D()
├── ecc_gen_key()
├── SAE_BN_INIT() / SAE_BN_FREE()
├── SAE_BN_BIN2BI() / SAE_BN_BI2BIN_WITH_PAD()
├── SAE_BN_MOD_ADD() / SAE_BN_MOD_MUL()
├── SAE_BN_MOD_EXP_MONT() / SAE_BN_MOD_MUL_INV()
├── SAE_BN_SUB() / SAE_BN_MOD()
├── SAE_BN_IS_ZERO() / SAE_BN_IS_ONE() / SAE_BN_IS_ODD()
└── SAE_BN_UCMP() / SAE_BN_COPY()

├── get_ecc_group_info()  ─── 返回 EC_GROUP_INFO  (预定义曲线参数)
└── get_ecc_group_info_bi()  ─── 返回 EC_GROUP_INFO_BI (大数版本)
```

#### 3.2.11 H2E (Hash-to-Element)

```
sae_derive_pt(pSaeCfg, psk, ssid, ssid_len, pwd_id, pt_list)  [行2921]
  └── sae_derive_pt_group()  [行2908]
      └── sae_derive_pt_ecc()  [行2828]
          ├── hkdf_extract(ssid, password)  ─── pwd-seed
          ├── hkdf_expand()  ─── pwd-value = HKDF-Expand(pwd-seed, "SAE Hash to Element u1 P1", len)
          ├── SAE_BN_MOD()  ─── u = pwd-value mod p
          ├── sswu()  [行2709]  ─── Simplified SWU 映射
          │   ├── SAE_BN_MOD_SQR / SAE_BN_MOD_MUL
          │   ├── SAE_BN_MOD_EXP_MONT / SAE_BN_MOD_MUL_INV
          │   └── ecc_point_find_by_x()
          ├── sswu()  ─── P2
          └── ecc_point_add(P1, P2)  ─── PT = P1 + P2

sae_derive_pwe_pt_ecc()  [行4766]
  ├── hkdf_extract()  ─── hash = H(0^n, MACs)
  ├── SAE_BN_MOD(val, q-1) + 1
  └── ECC_POINT_MUL(PT, val)  ─── PWE = scalar-op(val, PT)
```

#### 3.2.12 SAE-PK

```
sae_pk_init()  [行3514]
  ├── sae_pk_init_for_supplicant()  [行3936]  ─── STA 端
  │   ├── sae_pk_verhoeff_checksum_verify()  [行3888]
  │   ├── sae_pk_pwd_sec_encode_check()  [行3914]
  │   └── sae_pk_base32_decode()  [行3678]
  └── sae_pk_init_ecc()  [行3977]  ─── AP 端
      ├── ECC_POINT_MUL(gen, pri_key)  ─── 派生公钥
      ├── asn1_get_sub_pub_key_info()
      ├── sae_pk_deri_finger_print()  [行3573]
      │   └── RT_SHA256/SHA384/SHA512  ───> open source
      └── sae_pk_base32_encode()  ─── 生成密码

sae_pk_parse_element()  [行3349]
  ├── asn1_get_pub_key_from_sub_pub_key_info()
  ├── asn1_get_sig_from_ecdsa_sig_value()
  └── aes_siv_decrypt()  [行3417]  ───> crypt_aes.c

sae_pk_derive_signature()  [行3113]
  ├── sae_pk_derive_key_auth()  [行3008]
  │   ├── SAE_BN_BI2BIN_WITH_PAD()
  │   └── RT_SHA256/SHA384/SHA512
  └── ECC_POINT_MUL, ASN.1 ECDSA sig

sae_pk_check_signature()  [行3225]
  ├── sae_pk_check_pub_key_info()  [行3203]
  │   └── sae_pk_deri_finger_print(), NdisEqualMemory()
  ├── sae_pk_derive_key_auth()  ─── z = Hash(...)
  ├── SAE_BN_MOD_MUL_INV()  ─── s^-1 mod n
  ├── ECC_POINT_MUL() x 2  ─── u1*G + u2*QA
  └── SAE_BN_UCMP(point->x, r)  ─── 验证签名
```

#### 3.2.13 辅助函数

```
hkdf_extract()  [行279]  ─── open source
  └── RT_HMAC_SHA256 / RT_HMAC_SHA384 / RT_HMAC_SHA512  ───> crypt_hmac.c

hkdf_expand()  [行296]  ─── open source
  └── HKDF_expand_sha256 / sha384 / sha512  ───> crypt_hmac.c

sae_kdf_hash()  [行312]  ─── open source
  └── KDF_256 / KDF_384 / KDF_512  ───> cmm_wpa.c (行1079-1150)

sae_ecc_prime_len_2_hash_len()  [行1438]

sae_check_big_sync()  [行1449]  ─── 检查 sync 计数, 超则删除实例

sae_gen_rand()  [行2583]
  └── MtRandom8() + SAE_BN_BIN2BI()

sae_group_allowed()  [行2632]
  └── sae_clear_data() + group_op->sae_group_init()

sae_cfg_init()  [行331]
  ├── big_integer_pool_init()  [行339]  ───> crypt_bignum.c
  ├── OS_NdisAllocateSpinLock()
  └── NdisZeroMemory()

sae_cfg_deinit()  [行361]
  └── big_integer_pool_deinit()  + delete_sae_instance()

PMF_FillMMIE()  [行1566]  (在 pmf.c 末尾, 用于硬件 BIP 保护)
  └── os_move_mem / INC_TX_TSC

mac_table_delete_callback_pmf_deauth()  [行1633]
  └── MacTableDeleteEntry()  ─── 回调删除 MAC 表项
```

---

## 4. 有源码分析

### 4.1 闭源符号清单

以下函数在头文件中声明，但在 Open Source .c 文件中找不到定义。
它们属于 MTK 有源码（可能以预编译 .o 提供，位于 `dl/` 目录下的 `.tar.xz` 中）。

| 函数名 | 所在文件 | 用途 | 安全影响 |
|--------|---------|------|---------|
| `MakeOutgoingFrame()` | rtmp.h (decl) | 可变参数帧构建器 | [警告] 帧序列化 |
| `WPA_ConstructKdeHdr()` | rtmp.h (decl) | 构建 KDE 头部 | [警告] WPA IE 构建 |
| `WPA_ExtractSuiteFromRSNIE()` | rtmp.h (decl) | 从 RSN IE 提取密码套件 | [警告] 安全策略解析 |
| `RandomByte()` | rtmp.h (decl) | 随机数生成 | [警告] 密钥随机性 |
| `MtRandom8()` | rtmp.h (decl) | 随机字节 | [警告] 密钥随机性 |
| `AsicBssInfoUpdate()` | rtmp.h (decl) | 硬件配置更新 | [警告] 硬件写入 |
| `MlmeAllocateMemory()` | rtmp.h (decl) | MLME 内存分配 | 低 |
| `MlmeFreeMemory()` | rtmp.h (decl) | MLME 内存释放 | 低 |
| `MacTableLookup()` | rtmp.h (decl) | MAC 表查询 | 低 |
| `MacTableLookup2()` | rtmp.h (decl) | MAC 表查询(wdev) | 低 |
| `MacTableDeleteEntry()` | rtmp.h (decl) | MAC 表删除 | 低 |
| `wdev_search_by_address()` | rtmp.h (decl) | WiFi 设备搜索 | 低 |
| `tr_entry_get()` | rtmp.h (decl) | TR 条目获取 | 低 |
| `entry_get()` | rtmp.h (decl) | 条目获取 | 低 |
| `RTMPSetTimer()` | rtmp.h (decl) | 设置内核定时器 | 低 |
| `RTMPCancelTimer()` | rtmp.h (decl) | 取消内核定时器 | 低 |
| `RTMPInitTimer()` | rtmp.h (decl) | 初始化内核定时器 | 低 |
| `RTMPReleaseTimer()` | rtmp.h (decl) | 释放内核定时器 | 低 |
| `cntl_disconnect_request()` | rtmp.h (decl) | 控制面断开请求 | [警告] 连接管理 |
| `mac_entry_delete()` | rtmp.h (decl) | 删除 MAC 条目 | [警告] 连接管理 |
| `build_oci_ie()` / `parse_oci_ie()` | rtmp.h (decl) | OCV IE 构建/解析 | [警告] 信道验证 |
| `NdisGetSystemUpTime()` | os/linux/ | 系统运行时间 | 低 |
| `eht_parse_multi_link_ie()` | - | EHT ML IE 解析 | 低 |
| `eht_add_auth_rsp_ies()` | - | EHT auth 响应 IE | 低 |
| `asn1_get_*()` 系列 | - | ASN.1 解析 | 低 |
| `aes_siv_encrypt()` / `aes_siv_decrypt()` | crypt_aes.c [正确] | AES-SIV 加密 | [正确] 开源 |

### 4.2 开源边界 (已确认开源)

以下函数可以在 Open Source 目录中找到定义：

| 函数 | 文件 | 说明 |
|------|------|------|
| `AES_CMAC()` | `crypt_aes.c:1207` | AES-CMAC 计算 |
| `AES_GMAC()` | `crypt_aes.c:1468` | AES-GMAC 计算 |
| `RT_HMAC_SHA256()` | `crypt_hmac.c:160` | HMAC-SHA256 |
| `RT_HMAC_SHA384()` | `crypt_hmac.c:354` | HMAC-SHA384 |
| `RT_HMAC_SHA512()` | `crypt_hmac.c:548` | HMAC-SHA512 |
| `RT_SHA256()` | `crypt_sha2.c` | SHA-256 哈希 |
| `KDF_256()` | `cmm_wpa.c:1079` | NIST KDF (SHA256) |
| `KDF_384()` | `cmm_wpa.c:1127` | NIST KDF (SHA384) |
| `KDF_512()` | `cmm_wpa.c:1155` | NIST KDF (SHA512) |
| `HKDF_expand_sha256()` | `crypt_hmac.c` | HKDF-Expand (SHA256) |
| `SAE_BN_INIT/FREE/...` | `crypt_bignum.c` | 大数运算库 |
| `ecc_point_*()` | `wpa3/ecc.c` | ECC 点运算 |
| `ECC_POINT_MUL()` | `wpa3/ecc.c` | ECC 标量乘法 |
| `get_ecc_group_info()` | `wpa3/ecc.c` | ECC 曲线参数 |
| `MiniportMMRequest()` | `cmm_data.c:947` | MLME 帧发送 (OS 层) |
| `MgtMacHeaderInit()` | `mlme.c:4937` | MAC 头构建 |
| `MgtMacHeaderInitExt()` | `mlme.c:4963` | MAC 头构建(扩展) |
| `big_integer_pool_init/deinit()` | `crypt_bignum.c` | 大数池管理 |

---

## 5. 条件编译分支一览

### 5.1 pmf.c 条件编译分支

| 条件宏 | 行号 | 作用 |
|--------|------|------|
| `DOT11W_PMF_SUPPORT` | 23, 2745 | 整个文件守卫 |
| `CONFIG_AP_SUPPORT` | 97, 116, 180, 242, 260, 305, 370, 382, 634, 1090, 1292, 1460, 1694, 1751, 1823, 1847, 2061, 2390, 2437 | AP 模式路径 |
| `CONFIG_STA_SUPPORT` | 117, 184, 261, 309, 370, 1108, 1437, 1471, 1698, 1826, 1954, 2103, 2181, 2251, 2308, 2362 | STA 模式路径 |
| `APCLI_SUPPORT` | 99, 101, 244, 246, 1091, 1092, 1462, 1463, 1853, 1856, 1915, 1916, 2482, 2675 | AP Client 路径 |
| `SOFT_ENCRYPT` | 1160, 1269, 1370, 1396, 1522, 1731, 1735, 1891, 1979 | 软件 CCMP 加密 |
| `SOFT_BIP_GMAC` | 1271, 1400, 1563, 1731, 1747 | 软件 BIP-GMAC |
| `RT_CFG80211_SUPPORT` | 804, 2054, 2149, 2334 | cfg80211 适配 |
| `CFG_BIG_ENDIAN` | 1253, 1287, 1357, 1406 | 大端序支持 |
| `BCN_PROTECTION_SUPPORT` | 618, 629, 641, 657, 2677, 2744 | Beacon 保护 |
| `MAC_REPEATER_SUPPORT` | 384 | 中继模式 |
| `DOT11W_PMF_SUPPORT` (wpa3_test_ctrl) | 1712 | 测试模式 |
| `SW_CONNECT_SUPPORT` | 2429 | 软件 STA 连接 |
| `DPP_SUPPORT` | 2528 | DPP 支持 |
| `CONFIG_HOTSPOT_R3` | 808 | Hotspot R3 |

### 5.2 sae.c 条件编译分支

| 条件宏 | 行号 | 作用 |
|--------|------|------|
| `!RT_CFG80211_SUPPORT` | 1, 5084 | 整个文件守卫 (非 cfg80211 模式) |
| `DOT11_SAE_SUPPORT \|\| SUPP_SAE_SUPPORT` | 2, 5083 | SAE 功能守卫 |
| `BI_POOL_DBG` | 41 | Big Integer 池调试 |
| `BI_POOL` | 338, 367 | Big Integer 池 |
| `CFG_BIG_ENDIAN` | 1537, 2323, 2340, 2349 | 大端序 |
| `DOT11_EHT_BE` | 1708, 1990, 2404, 2476, 2539 | EHT (WiFi 7) MLO 支持 |
| SAE-PK test ctrl flags | 多处 | 测试控制标志 |

---

## 6. 汇总表

### 6.1 函数级调用关系汇总

| 层级 | 函数 | 类型 | 开源/有源码 | 所在文件 |
|------|------|------|----------|---------|
| **入口** | `PMF_PeerAction()` | dispatcher | [正确] 开源 | pmf.c:42 |
| | `PMF_MlmeSAQueryReq()` | SA Query 启动 | [正确] 开源 | pmf.c:62 |
| | `PMF_PeerSAQueryReqAction()` | SA Query 请求处理 | [正确] 开源 | pmf.c:159 |
| | `PMF_PeerSAQueryRspAction()` | SA Query 响应处理 | [正确] 开源 | pmf.c:289 |
| | `PMF_SAQueryTimeOut()` | 超时处理 | [正确] 开源 | pmf.c:358 |
| | `PMF_SAQueryConfirmTimeOut()` | 确认超时处理 | [正确] 开源 | pmf.c:399 |
| | `PMF_PerformTxFrameAction()` | TX PMF 入口 | [正确] 开源 | pmf.c:1683 |
| | `PMF_PerformRxFrameAction()` | RX PMF 入口 | [正确] 开源 | pmf.c:1798 |
| | `sae_handle_auth()` | SAE 认证帧入口 | [正确] 开源 | sae.c:948 |
| | `sae_sm_step()` | SAE 状态机 | [正确] 开源 | sae.c:1288 |
| | `sae_auth_init()` | SAE 主动初始化 | [正确] 开源 | sae.c:881 |
| | `sae_auth_retransmit()` | SAE 重传定时器回调 | [正确] 开源 | sae.c:811 |
| **加密** | `PMF_CalculateBIPCMAC()` | BIP-CMAC 计算 | [正确] 开源 | pmf.c:490 |
| | `AES_CMAC()` | AES-CMAC 原语 | [正确] 开源 | crypt_aes.c:1207 |
| | `AES_GMAC()` | AES-GMAC 原语 | [正确] 开源 | crypt_aes.c:1468 |
| | `RT_HMAC_SHA256/384/512()` | HMAC 原语 | [正确] 开源 | crypt_hmac.c |
| | `KDF_256/384/512()` | NIST KDF 原语 | [正确] 开源 | cmm_wpa.c |
| | `hkdf_extract/expand()` | HKDF 原语 | [正确] 开源 | sae.c:279 |
| | `SAE_BN_*()` | 大数运算宏 | [正确] 开源 | crypt_bignum.c |
| | `ecc_point_*()` | ECC 点运算 | [正确] 开源 | ecc.c |
| | `ECC_POINT_MUL()` | 标量乘法 | [正确] 开源 | ecc.c |
| | `aes_siv_encrypt/decrypt()` | AES-SIV | [正确] 开源 | crypt_aes.c |
| | `sswu()` | Simplified SWU 映射 | [正确] 开源 | sae.c:2709 |
| **密钥派生** | `sae_derive_pwe_ecc()` | PWE (Hunting&Pecking) | [正确] 开源 | sae.c:4614 |
| | `sae_derive_pwe_pt_ecc()` | PWE (Hash-to-Element) | [正确] 开源 | sae.c:4766 |
| | `sae_derive_commit()` | Commit 标量+元素 | [正确] 开源 | sae.c:2115 |
| | `sae_process_commit()` | 对端 Commit 处理 | [正确] 开源 | sae.c:2170 |
| | `sae_derive_key()` | KCK+PMK 派生 | [正确] 开源 | sae.c:2202 |
| **帧构建** | `MakeOutgoingFrame()` | 可变参数帧构建 | [错误] **有源码** | 预编译 .o |
| | `MgtMacHeaderInit()` | MAC 头构建 | [正确] 开源 | mlme.c:4937 |
| | `MiniportMMRequest()` | MLME 帧发送 | [正确] 开源 | cmm_data.c:947 |
| | `sae_send_auth()` | SAE 认证帧发送 | [正确] 开源 | sae.c:2276 |
| | `sae_send_auth_commit()` | SAE Commit 构建+发送 | [正确] 开源 | sae.c:2315 |
| | `sae_send_auth_confirm()` | SAE Confirm 构建+发送 | [正确] 开源 | sae.c:2435 |
| **IE解析** | `WPA_ExtractSuiteFromRSNIE()` | RSN IE 解析 | [错误] **有源码** | 预编译 .o |
| | `WPA_ConstructKdeHdr()` | KDE 头部构建 | [错误] **有源码** | 预编译 .o |
| | `sae_parse_commit()` | SAE Commit 解析 | [正确] 开源 | sae.c:1613 |
| | `sae_parse_confirm()` | SAE Confirm 解析 | [正确] 开源 | sae.c:2491 |
| | `build_oci_ie()` / `parse_oci_ie()` | OCV IE | [错误] **有源码** | 预编译 .o |
| **硬件接口** | `AsicBssInfoUpdate()` | 硬件配置更新 | [错误] **有源码** | 预编译 .o |
| | `RandomByte()` / `MtRandom8()` | 硬件随机数 | [错误] **有源码** | 预编译 .o |
| **定时器** | `RTMPSetTimer/Cancel/Init/Release()` | 内核定时器管理 | [错误] **有源码** | 预编译 .o |
| **表管理** | `MacTableLookup/Lookup2/DeleteEntry()` | MAC 表 | [错误] **有源码** | 预编译 .o |
| **内存** | `MlmeAllocateMemory/FreeMemory()` | MLME 内存 | [错误] **有源码** | 预编译 .o |
| | `os_alloc_mem/os_free_mem()` | OS 内存 | [正确] 开源 | OS 层 |
| **配置** | `Set_PMF_Config()` 系列 | ioctl/cfg80211 配置 | [正确] 开源 | pmf.c:2055 |
| | `Set_ApCliPMF*_Proc()` 系列 | APCLI 配置 | [正确] 开源 | pmf.c:2484 |
| **SAE-PK** | `sae_pk_init/ecc/deinit()` | SAE-PK 初始化 | [正确] 开源 | sae.c:3514 |
| | `sae_pk_parse_element()` | SAE-PK 元素解析 | [正确] 开源 | sae.c:3349 |
| | `asn1_get_*()` 系列 | ASN.1 解析 | [错误] **有源码** | 预编译 .o |

### 6.2 关键有源码交互路径

> [警告] `→B→` 表示跨越有源码

```
TX Path:
  sae_send_auth()
    → MgtMacHeaderInitExt() [开源]
    → MakeOutgoingFrame() →B→ [闭源: 帧序列化]
    → MiniportMMRequest() [开源:cmm_data.c]
      →B→ [闭源: 硬件/固件发送]

RX Path:
  [硬件接收] →B→
    → PMF_PerformRxFrameAction() [开源]
    → PMF_DecryptUniRobustFrameAction() [开源]
      → RTMPSoftDecryptCCMP() →B→ [闭源: crypt_aes 部分?]

Key Derivation (全开源):
  sae_prepare_commit()
    → sae_derive_pwe_ecc() [ecc.c 开源]
      → hkdf_extract() [sae.c 开源]
      → KDF_256_bit_len() [cmm_wpa.c 开源]
      → ecc_point_find_by_x() [ecc.c 开源]
    → sae_derive_commit() [sae.c 开源]
      → sae_gen_rand() [sae.c 开源]
        → MtRandom8() →B→ [闭源: 硬件TRNG]
      → ECC_POINT_MUL() [ecc.c 开源]

PMF BIP (开源可审计):
  PMF_EncapBIPAction()
    → PMF_CalculateBIPCMAC() / PMF_CalculateBIPGMAC()
      → AES_CMAC() / AES_GMAC() [crypt_aes.c 开源]
```

### 6.3 安全关键发现

1. **随机数依赖有源码**: `RandomByte()` / `MtRandom8()` 在闭源预编译 .o 中，无法审计随机数质量
2. **帧构建器有源码**: `MakeOutgoingFrame()` 可变参数帧构建器在闭源中，无法审计帧序列化安全性
3. **RSN IE 解析有源码**: `WPA_ExtractSuiteFromRSNIE()` 在闭源中，这是 PMF 安全策略协商的关键解析路径
4. **OCV 有源码**: `build_oci_ie()` / `parse_oci_ie()` 信道验证完全在闭源中
5. **密钥派生路径全开源**: SAE 的 PWE/PMK/KCK 派生全链路在开源代码中（`sae.c` → `crypt_hmac.c` → `crypt_bignum.c` → `ecc.c`）
6. **BIP 加密全开源**: PMF 的 BIP-CMAC/BIP-GMAC 验证全链路在开源代码中

---

> **文档版本**: v20260711v2  
> **生成时间**: 2026-07-11  
> **下次更新参考**: 当有源码 版本变更时，需重新验证 `MakeOutgoingFrame` / `WPA_ExtractSuiteFromRSNIE` / `RandomByte` 等函数的闭源状态
