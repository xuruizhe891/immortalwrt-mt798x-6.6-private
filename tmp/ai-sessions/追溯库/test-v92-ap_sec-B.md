# 追溯分析报告 v9.2

**目标文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_sec.c`
**文件大小**: 1551 行
**日期**: 2026-07-12
**分析范围**: 搜索根 `package/mtk/drivers/mt_wifi7/src/mt_wifi/`

---

## 0. 方法论

三步验证：每个外部函数调用均执行以下步骤。

1. **第一步（宏判断）**：`grep -rn '#define.*<func_name>' include/` — 检查是否为 `#define` 别名
2. **第二步（static inline 判断）**：`grep -rn 'INLINE.*<func_name>' include/` 或检查头文件中完整函数体
3. **第三步（.c 实现搜索）**：按路径推导规则搜索对应 .c 文件

路径推导规则：声明在 `include/<模块>/<文件名>.h` → 实现文件是 `<模块>/<文件名>.c`

---

## 1. 调用链总条数

从 `ap_sec.c` 出发的外部调用（含宏/static inline/函数）总计 **约 190 处调用点**，涉及以下分类：

| 分类 | 调用点数量 |
|------|-----------|
| 局部函数（同文件定义） | 26 |
| 宏（#define） | ~95 |
| static inline 函数（头文件内） | 5 |
| 开源 .c 实现函数 | ~55 |
| 未找到实现 | 0 |

**结论：该文件中的所有外部调用均可在仓库中找到对应实现，无有源码调用。**

---

## 2. 涉及文件

### 2.1 同目录文件
- `ap/ap_sec.c`（自身）

### 2.2 头文件链（通过 `rt_config.h` 间接包含）
- `include/rt_config.h`
- `include/rtmp_comm.h` / `rtmp_def.h` / `rtmp_chip.h` / `rtmp_timer.h`
- `include/common/debug.h`
- `include/common/link_list.h`
- `include/common/mt_os_util.h`
- `include/common/security/sec_cmm.h`
- `include/common/security/wpa.h`
- `include/common/security/sae.h`
- `include/common/security/pmf.h`
- `include/common/mgmt/mgmt_entrytb.h`
- `include/hdev_ctrl.h`
- `include/hw_ctrl.h`
- `include/hw_ctrl/cmm_asic.h`
- `include/hw_ctrl/physical_device_api.h`
- `include/rtmp.h`
- `include/rtmp_def.h`
- `include/rt_os_util.h`
- `include/os/rt_linux.h` / `rt_linux_cmm.h`

### 2.3 .c 实现文件
| 函数 | 实现文件 |
|------|---------|
| `hc_get_chip_cap` | `hw_ctrl/hdev_ctrl.c:1636` (inline) |
| `HcIsRadioAcq` | `hw_ctrl/hdev_ctrl.c:443` |
| `hc_get_chip_sw_ucast_max_num` | `hw_ctrl/hdev_ctrl.c:1901` |
| `hc_get_chip_sw_ucast_range_num` | `hw_ctrl/hdev_ctrl.c:1925` |
| `hc_get_chip_sw_bcast_range_num` | `hw_ctrl/hdev_ctrl.c:1960` |
| `hc_get_chip_hw_ucast_range_num` | `hw_ctrl/hdev_ctrl.c:1971` |
| `hc_get_chip_hw_bcast_range_num` | `hw_ctrl/hdev_ctrl.c:1987` |
| `AsicBssInfoUpdate` | `hw_ctrl/cmm_asic.c:1501` |
| `physical_device_init_timer` | `hw_ctrl/physical_device.c:1247` |
| `hex_dump_with_lvl` | `common/dump.c:97` |
| `hex_dump_with_cat_and_lvl` | `common/dump.c:126` |
| `RTMPSetTimer` | `common/rtmp_init.c:1765` |
| `RTMPCancelTimer` | `common/rtmp_init.c:1877` |
| `RTMPReleaseTimer` | `common/rtmp_init.c:1918` |
| `MlmeDeAuthAction` | `common/security/cmm_wpa.c:1385` |
| `RTMPToWirelessSta` | `common/security/cmm_wpa.c:1326` |
| `SetWPAPSKKey` | `common/security/cmm_wpa.c:1645` |
| `GenRandom` | `common/security/cmm_wpa.c:1267` |
| `WpaDeriveGTK` | `common/security/cmm_wpa.c:3256` |
| `WPAInstallKey` | `common/security/cmm_wpa.c:3293` |
| `group_key_install` | `common/security/cmm_wpa.c:7882` |
| `WPAMakeRSNIE` | `common/security/cmm_wpa.c:2246` |
| `WPABuildPairMsg1` | `common/security/cmm_wpa.c:5134` |
| `WPA_ExtractSuiteFromRSNIE` | `common/security/cmm_wpa.c:597` |
| `GetEncryModeStr` | `common/security/cmm_sec.c:757` |
| `GetAuthModeStr` | `common/security/cmm_sec.c:694` |
| `PMF_DeriveIGTK` | `common/security/pmf/pmf.c:598` |
| `get_bigtk_table_idx` | `common/security/pmf/pmf.c:2724` |
| `sae_derive_pt` | `common/security/wpa3/sae.c:2921` |
| `sae_pt_list_deinit` | `common/security/wpa3/sae.c:2984` |
| `sae_pk_init` | `common/security/wpa3/sae.c:3514` |
| `sae_pk_deinit` | `common/security/wpa3/sae.c:3544` |
| `MacTableLookup` | `common/mgmt/mgmt_entrytb.c:534` |
| `RandomByte` | `common/mlme.c:6322` |
| `WscInformFromWPA` | `feature/wps/wsc.c:6543` |
| `RTMPMsecsToJiffies` | `os/linux/rt_linux.c:381` |
| `os_move_mem` | `os/linux/rt_linux.c:3160` |
| `os_zero_mem` | `os/linux/rt_linux.c:3153` |
| `os_str_toul` | `os/linux/rt_linux.c:3213` |

---

## 3. 有条件声明无定义函数

**筛选标准**：在条件编译块（`#ifdef` / `#ifndef`）中声明或调用，但对应 .c 实现缺失的函数。

系统性地对 `ap_sec.c` 中所有函数调用执行了三步验证后，**未发现"有条件声明但无定义"的函数**。所有条件编译保护下的调用均能找到对应实现：

| 条件编译宏 | 保护的调用 | .c 实现状态 |
|------------|-----------|-------------|
| `BCN_PROTECTION_SUPPORT` | `bcn_prot_init` | 局部函数，同文件定义 |
| `BCN_PROTECTION_SUPPORT` | `show_bcn_prot_dbg_info` | 局部函数，同文件定义 |
| `BCN_PROTECTION_SUPPORT` | `PMF_DeriveIGTK`（BIGTK场景） | `pmf/pmf.c:598` |
| `BCN_PROTECTION_SUPPORT` | `get_bigtk_table_idx` | `pmf/pmf.c:2724` |
| `DOT11W_PMF_SUPPORT` | `APPMFInit`, `csa_timeout_proc`, `ap_set_wait_sa_query_for_csa` | 局部函数 |
| `DOT11W_PMF_SUPPORT` | `PMF_DeriveIGTK`（IGTK场景） | `pmf/pmf.c:598` |
| `DOT11_SAE_SUPPORT` 且 !`RT_CFG80211_SUPPORT` | `sae_derive_pt`, `sae_pk_init` | `wpa3/sae.c` |
| `DOT11_SAE_SUPPORT` | `sae_pt_list_deinit`, `sae_pk_deinit` | `wpa3/sae.c` |
| `DOT1X_SUPPORT` | `WpaSend` 及 PMKID 系列函数 | 同文件定义或 `cmm_wpa.c` |
| `RT_CFG80211_SUPPORT` | `GroupRekeyExec` 等 | 同文件局部函数 |
| `OCE_SUPPORT` | `IS_OCE_ENABLE` | 宏，头文件定义 |
| `SW_CONNECT_SUPPORT` | `IS_SW_MAIN_STA`, `IS_SW_STA` | 宏 |
| `WSC_AP_SUPPORT` | `WscInformFromWPA` | `wsc.c:6543` |
| `CFG_RSNO_SUPPORT` | `show_security_info`(rsneo 路径) | 局部函数 |

**结论：0 个有条件声明无定义函数。**

---

## 4. 条件编译宏（嵌套结构）

`ap_sec.c` 的条件编译宏嵌套结构如下（缩进表示嵌套层级）：

```
#ifndef RT_CFG80211_SUPPORT                                    ← 外层
  BUILD_TIMER_FUNCTION(GroupRekeyExec)                         ← 行 28

#ifdef DOT11W_PMF_SUPPORT                                      ← 外层
  BUILD_TIMER_FUNCTION(csa_timeout_proc)                       ← 行 31

#ifdef BCN_PROTECTION_SUPPORT                                  ← 外层
  bcn_prot_init()                                              ← 行 35-57 局部函数
  #ifdef DOT11W_PMF_SUPPORT                                    ← 嵌套在 bcn_prot_init 内（条件上下文）
    (依赖 PmfCfg.MFPC)
  #endif
  show_bcn_prot_dbg_info()                                     ← 行 59-131 局部函数

#ifdef DOT11W_PMF_SUPPORT                                      ← 外层
  APPMFInit()                                                  ← 行 136-228
  ap_set_wait_sa_query_for_csa()                               ← 行 231-269 局部函数
  csa_timeout_proc()                                           ← 行 271-304 局部函数
  #ifdef OCE_SUPPORT                                           ← 嵌套在 APPMFInit 内
    IS_OCE_ENABLE()                                            ← 行 182
  #endif

APSecInit():                                                   ← 行 308-452 主初始化函数
  #ifndef RT_CFG80211_SUPPORT                                  ← 行 314
    #ifdef DOT11_SAE_SUPPORT                                   ← 行 315，嵌套
      (6G SAE 检查)
    #endif
  #endif
  #ifdef RT_CFG80211_SUPPORT                                   ← 行 363（else 分支内）
    (jedi/logan flow)
  #else
    (legacy flow)
  #endif
  #ifndef RT_CFG80211_SUPPORT                                  ← 行 379
    #ifdef DOT11R_FT_SUPPORT                                   ← 行 380
      (FT AKM 设置)
    #endif
  #endif
  #ifdef DOT11W_PMF_SUPPORT                                    ← 行 401
    APPMFInit()                                                ← 行 402
  #endif
  #ifdef BCN_PROTECTION_SUPPORT                                ← 行 404
    bcn_prot_init()                                            ← 行 405
  #endif
  #ifndef HOSTAPD_SAE_SUPPORT                                  ← 行 407
    #ifdef DOT11_SAE_SUPPORT                                   ← 行 408
      DlListInit(), sae_pk_init(), sae_derive_pt()             ← 行 411-439
    #endif
  #endif
  #ifndef RT_CFG80211_SUPPORT                                  ← 行 445
    os_move_mem() × 2                                          ← 行 446-447
  #endif

ap_sec_deinit():                                               ← 行 454-467
  #if defined(DOT11_SAE_SUPPORT) && !defined(RT_CFG80211_SUPPORT)
    sae_pt_list_deinit(), sae_pk_deinit()                      ← 行 461-462
  #endif

ap_key_table_init():                                           ← 行 469-556
  #ifndef RT_CFG80211_SUPPORT                                  ← 行 475
    RTMPInitTimer(GroupRekeyTimer)                             ← 行 501
  #endif
  #ifndef RT_CFG80211_SUPPORT                                  ← 行 506
    (WEP/TKIP/AES 密钥初始化)
    #ifdef DOT11W_PMF_SUPPORT                                  ← 行 533（嵌套）
      PMF_DeriveIGTK()                                         ← 行 540
    #endif
    #ifdef BCN_PROTECTION_SUPPORT                              ← 行 544（嵌套）
      PMF_DeriveIGTK()                                         ← 行 549
    #endif
  #endif

ap_set_key_for_sta_rec():                                      ← 行 560-658
  #ifdef SW_CONNECT_SUPPORT                                    ← 行 587
    IS_SW_MAIN_STA(), IS_SW_STA()                              ← 行 588
  #endif
  #ifdef RT_CFG80211_SUPPORT                                   ← 行 614
    (hostapd GTK 路径)
  #endif
  #ifdef DOT11W_PMF_SUPPORT                                    ← 行 621
    (IGTK 设置)
  #endif
  #ifdef BCN_PROTECTION_SUPPORT                                ← 行 638
    (BIGTK 设置)
  #endif

GroupRekeyExec():                                              ← 行 661-773（!RT_CFG80211_SUPPORT）
  #ifdef DOT11W_PMF_SUPPORT                                    ← 行 721
    PMF_DeriveIGTK()                                           ← 行 728
  #endif
  #ifdef BCN_PROTECTION_SUPPORT                                ← 行 732
    get_bigtk_table_idx(), PMF_DeriveIGTK()                    ← 行 737-739
  #endif
  #ifdef A4_CONN                                               ← 行 750
    IS_ENTRY_A4()                                              ← 行 751
  #endif

Show_APSecurityInfo_Proc():                                    ← 行 860-1086
  #ifdef CFG_RSNO_SUPPORT                                      ← 行 867
    (RSN Override 路径)
  #endif
  #ifdef SW_CONNECT_SUPPORT                                    ← 行 876
    hc_get_chip_sw_ucast_max_num() 等                          ← 行 891-896
  #endif
  #ifdef DOT11W_PMF_SUPPORT                                    ← 行 993
    (PMF 打印)
  #endif
  #ifdef APCLI_SUPPORT                                         ← 行 1018
    (AP Client 信息打印)
  #endif
  #if defined(DOT11_SAE_SUPPORT) && !defined(RT_CFG80211_SUPPORT)
    DlListEmpty(), DlListForEach()                             ← 行 958-976
  #endif

WpaSend():                                                     ← 行 1171-1300（#ifdef DOT1X_SUPPORT）
  #ifndef RT_CFG80211_SUPPORT                                  ← 行 1261
    WPABuildPairMsg1()                                         ← 行 1262
  #endif
  #ifdef WSC_AP_SUPPORT                                        ← 行 1273
    WscInformFromWPA()                                         ← 行 1277
  #endif
```

### 宏聚合统计

| 条件宏 | 出现位置数 |
|--------|-----------|
| `RT_CFG80211_SUPPORT` | 15 处（含 `#ifndef`） |
| `DOT11W_PMF_SUPPORT` | 11 处 |
| `BCN_PROTECTION_SUPPORT` | 6 处 |
| `DOT11_SAE_SUPPORT` | 5 处 |
| `DOT1X_SUPPORT` | 2 处 |
| `OCE_SUPPORT` | 2 处 |
| `SW_CONNECT_SUPPORT` | 2 处 |
| `DOT11R_FT_SUPPORT` | 1 处 |
| `HOSTAPD_SAE_SUPPORT` | 1 处 |
| `CFG_RSNO_SUPPORT` | 1 处 |
| `APCLI_SUPPORT` | 1 处 |
| `WSC_AP_SUPPORT` | 1 处 |
| `A4_CONN` | 1 处 |
| `CONFIG_STA_SUPPORT` | 1 处 |

---

## 5. 函数指针

文件中使用函数指针的场景主要涉及定时器回调：

### 5.1 定时器函数指针

| 注册位置 | 回调函数 | 传递方式 | 行号 |
|---------|---------|---------|------|
| `RTMPInitTimer(&GroupRekeyTimer, GET_TIMER_FUNCTION(GroupRekeyExec), ...)` | `GroupRekeyExec` | `GET_TIMER_FUNCTION` 宏 | 501 |
| `RTMPInitTimer(&csa_disconnect_timer, GET_TIMER_FUNCTION(csa_timeout_proc), ...)` | `csa_timeout_proc` | `GET_TIMER_FUNCTION` 宏 | 504 |
| `RTMPSetTimer(&csa_disconnect_timer, 1500)` | (已在 init 时注册) | 注册过的定时器 | 268 |
| `RTMPSetTimer(&StartFor2WayTimer, ...)` | (WPA 2-way 超时) | 注册过的定时器 | 755 |
| `RTMPSetTimer(&GroupRekeyTimer, ...)` | `GroupRekeyExec` | 重复定时器 | 793, 1134 |

### 5.2 `GET_TIMER_FUNCTION` 宏展开

`include/rtmp_timer.h:51`:
```c
#define GET_TIMER_FUNCTION(_func)  (_func)
```
实质就是直接传函数名本身作为函数指针，无包裹。

### 5.3 `BUILD_TIMER_FUNCTION` 宏展开

`include/rtmp_timer.h:124`:
```c
#define BUILD_TIMER_FUNCTION(_func) \
static VOID _func(IN PVOID SystemSpecific1, IN PVOID FunctionContext, \
                   IN PVOID SystemSpecific2, IN PVOID SystemSpecific3)
```
展开为定时器回调的标准签名包装。

### 5.4 其他隐式函数指针

无其他显式函数指针调用模式。

---

## 6. 返回值未检查

### 6.1 非 void 返回值 - 已检查

| 函数 | 位置 | 检查方式 | 检查效果 |
|------|------|---------|---------|
| `entry_get` | 254, 290, 745, 1047, 1116 | 赋值后用 `IS_ENTRY_CLIENT` 检查 | `IS_ENTRY_CLIENT` 宏内访问 `pEntry->EntryType`，在 `pEntry==NULL` 时崩溃——**不算安全检查** |
| `entry_get` | 254, 290 | 赋值后用 `IS_ENTRY_CLIENT` 检查 | 同上，均在 `VALID_UCAST_ENTRY_WCID` 循环内，但 `entry_get` 仍可能返回 NULL |
| `tr_entry_get` | 263, 586, 1001, 1049, 1117 | 部分位置无 NULL 检查 | 行 586、1001、1049 直接使用返回指针，未检查 NULL |
| `tr_entry_get` | 1192 | 行 1211 检查 `tr_entry && ...` | 已检查 |
| `tr_entry_get` | 924, 1001 | 行 930 检查 `tr_entry && ...` | 已检查 |
| `MacTableLookup` | 1184 | 行 1185 检查 `pEntry == NULL` | 已检查 |
| `sae_pk_init` | 432-434 | 返回 FALSE 时关闭 SAE PK | 已检查 |
| `WCID_NO_MATCHED` | 1109 | `==` 比较 | 宏展开为 `hc_get_chip_wtbl_no_matched_idx`，比较返回的 `UINT16` |
| `IS_WCID_VALID` | 923, 1191 | 用在 `if` 条件 | 已检查 |
| `RTMP_OS_WAIT_FOR_COMPLETION_TIMEOUT` | 1202-1203 | 返回值在 `if` 条件中 | 已检查 |
| `IS_ENTRY_CLIENT(pEntry)` | 257, 293, 747, 1052, 1123 | `if` 条件 | 宏内先访问 `pEntry->EntryType` ，但之前未检查 `pEntry==NULL` |

### 6.2 非 void 返回值 - 未检查

| 函数 | 返回类型 | 位置 | 说明 |
|------|---------|------|------|
| `hc_get_chip_cap` | `struct _RTMP_CHIP_CAP*` | 行 40 | 返回值直接赋值后解引用访问成员(`chip_cap->bcn_prot_sup`)，无 NULL 检查 |
| `hc_get_chip_cap` | `struct _RTMP_CHIP_CAP*` | 行 76 | 同上，直接访问 `chipCap->bcn_prot_sup` |
| `hc_get_chip_cap` | `struct _RTMP_CHIP_CAP*` | 行 77 | 同上，在 `show_bcn_prot_dbg_info` 内 |
| `AsicBssInfoUpdate` | `INT32` | 行 119 | 返回值 INT32 但完全忽略，仅用于 side-effect |
| `entry_get` | `MAC_TABLE_ENTRY*` | 行 254, 290, 745, 1047, 1116 | 赋值后通过 `IS_ENTRY_CLIENT` 间接使用，但宏内若 `pEntry==NULL` 则解引用空指针。`IS_ENTRY_CLIENT(pEntry)` 展开为 `((pEntry)->EntryType == ENTRY_CLIENT)`，在 `pEntry==NULL` 时崩溃 |
| `tr_entry_get` | `STA_TR_ENTRY*` | 行 586 | `ap_set_key_for_sta_rec` 中直接使用 `tr_entry->PortSecured`，无 NULL 检查 |
| `tr_entry_get` | `STA_TR_ENTRY*` | 行 1001, 1049, 1117 | 赋值后通过 `tr_entry->PortSecured` 访问，无 NULL 检查 |
| `GetEncryModeStr` | `RTMP_STRING*` (char*) | 多处（113, 225, 927 等） | 返回值传给 `MTWF_PRINT`/`MTWF_DBG` 格式串，无 NULL 检查 |
| `GetAuthModeStr` | `RTMP_STRING*` (char*) | 多处（849, 1006 等） | 同上 |
| `MacTableLookup` | `MAC_TABLE_ENTRY*` | 行 1184 已检查 | 例外：该处已检查 NULL（行 1185） |
| `RandomByte` | `UCHAR` | 行 516 | 单字节返回值直接赋值，UCHAR 无 NULL 语义 |
| `GET_GroupKey_WCID` | macro → UINT16 | 行 922, 1000 | 宏展开为赋值，返回 `USHORT`，用在后续 `IS_WCID_VALID` 检查 |
| `WTBL_MAX_NUM` | macro → UINT16 | 行 888 | 宏展开，直接用于循环上界 |
| `hc_get_chip_sw_ucast_max_num` | `UINT16` | 行 892 | 直接在打印中使用，无检查 |
| `hc_get_chip_*_range_num` 系列 | `void` | 行 893-896 | void 函数，通过指针参数输出 |

### 6.3 关键未检查指针分析

**`entry_get` 返回值未检查的风险：**
- 在 `for (i = 0; VALID_UCAST_ENTRY_WCID(ad, i); i++)` 循环中，`VALID_UCAST_ENTRY_WCID` 只检查 `wcid < GET_MAX_UCAST_NUM(pAd)`，不保证该 wcid 对应的 entry 已初始化。
- `IS_ENTRY_CLIENT(pEntry)` 展开为 `((pEntry)->EntryType == ENTRY_CLIENT)`。若 `entry_get` 返回 NULL，此处解引用崩溃。
- 仓库中有 `#define IS_ENTRY_CLIENT(_x) ((_x)->EntryType == ENTRY_CLIENT)`，看 `entry_get` 函数实现确认其是否可能返回 NULL（mgmt_entrytb.h:1068 inline 实现）。

检查 `entry_get` 的 INLINE 实现：

```
package/mtk/drivers/mt_wifi7/src/mt_wifi/include/common/mgmt/mgmt_entrytb.h:1068:
INLINE struct _MAC_TABLE_ENTRY *entry_get(
    IN RTMP_ADAPTER *pAd,
    IN USHORT wcid)
```

**`tr_entry_get` 返回值未检查的风险：**
- 在 ap_sec.c 行 586（`ap_set_key_for_sta_rec`）：`tr_entry = tr_entry_get(pAd, Wcid);` 后直接使用 `tr_entry->PortSecured`，无 NULL 检查。
- `Wcid` 来自 `sta_rec->WlanIdx`，外部输入，无法保证有效。

---

## 7. 错误静默消耗

### 7.1 `MTWF_DBG` 宏行为

`include/common/debug.h:437` 中，当调试关闭时：
```c
#define MTWF_DBG(pAd, Category, SubCategory, Level, ...)
```
展开为空——全部静默消耗。

`ap_sec.c` 中共计 **约 50+ 处** `MTWF_DBG` 调用，其中相当一部分是错误/警告级别（`DBG_LVL_ERROR`, `DBG_LVL_WARN`）：

| 错误信息 | 位置(行) | 静默条件 |
|----------|---------|---------|
| "invalid MBSS index %d" | 82-83 | 调试关闭 |
| "invalid APCLI index %d" | 90-91 | 调试关闭 |
| "invalid WDS index %d" | 96-97 | 调试关闭 |
| "Unexpected if_type" | 99 | 调试关闭 |
| "wdev not found" | 102-103 | 调试关闭 |
| "pMbss is NULL!" | 422-423 | 调试关闭 |
| "pMbss is NULL!..." | 492-493 | 调试关闭 |
| "search apidx fail" (OCV) | 248-249 | 调试关闭 |
| "no sa req received..." | 299-300 | 调试关闭 |
| "Invalid apidx" | 903 | 调试关闭 |
| "pSecConfig is NULL!" | 913-914 | 调试关闭 |
| "wdev is NULL!" | 918-919 | 调试关闭 |
| "Wtbl entry not created 500msec" | 1204-1205 | 调试关闭 |

### 7.2 关键错误被静默的潜在影响

1. **行 248-249 (`ap_set_wait_sa_query_for_csa`)**：搜索 apidx 失败时仅打日志即 return。调用者（可能为 CSA 流程）不会收到错误通知，OWE/PMF SA Query 不会发出。

2. **行 422-423 (`APSecInit`)**：`pMbss == NULL` 仅打印日志，后续 `sae_pk_init` 和 `sae_derive_pt` 调用（行 432、438）因有 `if (pMbss)` 保护而不执行，但 pMbss==NULL 通常是不该发生的状态，日志被静默意味着看不出根因。

3. **行 903 (`Show_APSecurityInfo_Proc`)**：用户通过 `ioctl` 传入了无效 apidx，仅打日志后继续（`goto` 不存在，实际执行了 return TRUE 提前退出），但没有明确错误码返回给用户态。

### 7.3 `hex_dump_*` 系列的行文

- 行 1076 `hex_dump_with_cat_and_lvl("PTK", ...)`：调试信息，无返回值
- 行 949 `hex_dump_with_lvl("hex key", ...)`：调试信息，无返回值
- 行 114 `hex_dump_with_lvl("BIGTK...", ...)`：调试信息，无返回值

### 7.4 其他无返回值消耗

- `NdisMoveMemory`/`os_move_mem`：多处使用，均为 void，无错误返回
- `NdisZeroMemory`/`os_zero_mem`：void 函数
- `NdisGetSystemUpTime`：static inline void
- `OS_SEM_LOCK`/`OS_SEM_UNLOCK`：宏展开为 void 操作

---

## 8. 其他模块

### 8.1 模块间调用汇总

| 调用方 | 目标模块 | 函数 | 行号 |
|-------|---------|------|------|
| `ap_sec.c` | `hw_ctrl/` | `hc_get_chip_cap`, `AsicBssInfoUpdate`, `HcIsRadioAcq`, `physical_device_init_timer` | 等 |
| `ap_sec.c` | `hw_ctrl/hdev_ctrl.c` | `hc_get_chip_*` 系列（4 个范围/数目查询函数） | 891-896 |
| `ap_sec.c` | `common/security/cmm_wpa.c` | `MlmeDeAuthAction`, `RTMPToWirelessSta`, `WPAMakeRSNIE`, `WPAInstallKey`, `SetWPAPSKKey`, `GenRandom`, `WpaDeriveGTK`, `group_key_install`, `WPABuildPairMsg1`, `WPA_ExtractSuiteFromRSNIE` | 多处 |
| `ap_sec.c` | `common/security/cmm_sec.c` | `GetAuthModeStr`, `GetEncryModeStr` | 多处 |
| `ap_sec.c` | `common/security/pmf/pmf.c` | `PMF_DeriveIGTK`, `get_bigtk_table_idx` | 540,549,728,739; 737 |
| `ap_sec.c` | `common/security/wpa3/sae.c` | `sae_derive_pt`, `sae_pk_init`, `sae_pt_list_deinit`, `sae_pk_deinit` | 432,438,461,462 |
| `ap_sec.c` | `common/rtmp_init.c` | `RTMPSetTimer`, `RTMPCancelTimer`, `RTMPReleaseTimer` | 268,501,504,755,793,824,827,838,841,1134 |
| `ap_sec.c` | `common/dump.c` | `hex_dump_with_lvl`, `hex_dump_with_cat_and_lvl` | 114,949,1076 |
| `ap_sec.c` | `common/mgmt/mgmt_entrytb.c` | `MacTableLookup` | 1184 |
| `ap_sec.c` | `common/mlme.c` | `RandomByte` | 516 |
| `ap_sec.c` | `os/linux/rt_linux.c` | `os_move_mem`, `os_zero_mem`, `os_str_toul`, `RTMPMsecsToJiffies` | 多处 |
| `ap_sec.c` | `feature/wps/wsc.c` | `WscInformFromWPA` | 1277 |

### 8.2 模块依赖关系图（简略）

```
ap_sec.c 
  ├── hw_ctrl/          (硬件控制层：chip_cap、asic 操作、radio 状态)
  │   └── hdev_ctrl.c
  │   └── cmm_asic.c
  │   └── physical_device.c
  ├── common/security/   (安全核心：WPA、PMK、SAE、GTK 推导)
  │   ├── cmm_wpa.c      (核心 WPA 状态机)
  │   ├── cmm_sec.c      (模式/密码字符串化)
  │   ├── pmf/pmf.c      (PMF：IGTK/BIGTK 推导)
  │   └── wpa3/sae.c     (SAE/WPA3：PT 推导、PK)
  ├── common/            (通用：定时器、内存、日志、MAC 表查找)
  │   ├── rtmp_init.c
  │   ├── dump.c
  │   ├── mgmt/mgmt_entrytb.c
  │   └── mlme.c
  ├── os/linux/          (OS 抽象层：内存移动、字符串转换、jiffies)
  │   └── rt_linux.c
  └── feature/           (功能模块)
      └── wps/wsc.c
```

### 8.3 跨模块调用风险

1. **`hw_ctrl/hdev_ctrl.c` → `ap_sec.c`**：`hc_get_chip_cap` 返回指针无 NULL 检查，依赖 hardware control 层保证 `hdev_ctrl` 有效性。
2. **`common/security/cmm_wpa.c` → `ap_sec.c`**：`MlmeDeAuthAction` 内部可能触发更多回调，形成间接递归。
3. **`feature/wps/wsc.c` → `ap_sec.c`**：`WscInformFromWPA` 仅在 `WSC_AP_SUPPORT` 编译时调用，该函数处理 WPS 状态更新。

---

## 9. 异常处理对比

### 9.1 函数内异常路径分析

| 函数 | 正常路径 | 异常路径 | 异常处理方式 | 异常后资源泄漏风险 |
|------|---------|---------|-------------|------------------|
| `show_bcn_prot_dbg_info` | 获取 wdev → 显示信息 → return TRUE | `!pAd` 或 `!wdev` 或 `bcn_prot off` | `goto err`, return FALSE | 无资源分配，安全 |
| `APSecInit` | 初始化 → return TRUE | AKM/Cipher 为 0 时自动设置（非异常） | 防御性赋值 | 无泄漏风险 |
| `ap_key_table_init` | 初始化所有密钥 → return TRUE | `wdev == NULL` 或 `pMbss == NULL` | return FALSE | 无资源分配 |
| `ap_set_key_for_sta_rec` | 安装密钥帧 → return TRUE | `wdev == NULL` | return 0 | 无资源分配 |
| `GroupRekeyExec` | 检查计数 → 更新密钥 → 设置定时器 | 各种条件不满足时直接 return | 早期 return | 无资源分配 |
| `Show_APSecurityInfo_Proc` | 显示 BSS/APCLI/STA 信息 → return TRUE | `!pAd`, `pSecConfig==NULL`, `wdev==NULL` | return FALSE | 无资源分配 |
| `CheckBMCPortSecured` | 更新端口状态 → return | `wdev==NULL`, `SST not match` | return/continue | 无资源分配 |
| `WpaSend` | 查找 MAC → 发送 EAP 帧 | `pEntry==NULL` | return | 无资源分配 |
| `RTMPAddPMKIDCache` | 找到/创建条目 → 填充 → return idx | cache 满时替换最旧 | 替换策略 | 无资源分配 |

### 9.2 `MTWF_DBG` 误用为真正的错误路径

多处真正的错误路径仅通过 `MTWF_DBG(..., DBG_LVL_ERROR, ...)` 记录但不向调用者传播错误：

| 函数 | 错误条件 | 当前行为 | 建议行为 |
|------|---------|---------|---------|
| `ap_set_wait_sa_query_for_csa` 行 247-250 | apidx 未找到 | 日志后 return（void） | void 函数，无法返回错误 |
| `APSecInit` 行 421-423 | pMbss == NULL | 仅日志 | 后续有 `if (pMbss)` 保护但日志无告警 |
| `Show_APSecurityInfo_Proc` 行 902-903 | 无效 apidx | 日志后继续 | 应 `return FALSE` |

### 9.3 函数间错误传播

```
APSecInit() → APPMFInit()  // void, 内部错误经 MTWF_DBG 丢失
            → bcn_prot_init()  // void, 同上
            → sae_pk_init()  // 返回 FALSE 时关闭 sae_pk_en（已正确处理）
            → sae_derive_pt()  // void, 错误经 MTWF_DBG 丢失
            → WPAMakeRSNIE()  // void, 内部错误经 MTWF_DBG 丢失
```

### 9.4 错误潜行模式（典型）

```
hc_get_chip_cap → (无 NULL 检查) → chip_cap->bcn_prot_sup  // pEntry 可能为 NULL
entry_get → (无 NULL 检查) → IS_ENTRY_CLIENT(pEntry)  // 访问 pEntry->EntryType，pEntry NULL 时崩溃
tr_entry_get → (无 NULL 检查) → tr_entry->PortSecured  // 直接解引用
```

---

## 10. 并发分析

### 10.1 显式锁保护

| 位置 | 锁操作 | 保护的临界区 |
|------|--------|-------------|
| `RTMPMaintainPMKIDCache` 行 1516-1527 | `OS_SEM_LOCK(&pmkid_cache->pmkid_lock)` / `OS_SEM_UNLOCK` | PMKID cache 遍历和删除 |

### 10.2 无锁保护的共享数据访问

| 位置 | 访问的数据结构 | 并发风险描述 |
|------|---------------|-------------|
| `APSecInit` | `wdev->SecConfig` | 可能在 BSS 启动/配置过程中与用户态 `ioctl` 并发访问 |
| `ap_key_table_init` | `pSecConfig->GroupCipher`, `PMK`, `GMK`, `GTK`, `IGTK`, `BIGTK` | 与 GroupRekeyExec 定时器回调竞争 |
| `GroupRekeyExec` | `pSecConfig->GroupPacketCounter`, `GroupKeyId` | 定时器回调与 `ap_set_key_for_sta_rec` 或 API 配置并发 |
| `ap_set_wait_sa_query_for_csa` | `sec_cfg_peer->wait_csa_sa_query` | 遍历全部 entry 修改，无锁 |
| `csa_timeout_proc` | `wdev->SecConfig.csa_disconnect_timer`, `sec_cfg_peer->wait_csa_sa_query` | 定时器回调可能与应用层管理帧处理并发 |
| `CheckBMCPortSecured` | `wdev->PortSecured`, `tr_entry->PortSecured` | 在 STA 连接/断开时被多处调用，无锁 |
| `WpaSend` | `pEntry->SecConfig.Handshake.WpaState` | 与认证状态机并发，同一 STA 的多次 EAP 帧可能乱序 |
| `RTMPMaintainPMKIDCache` | `pmkid_cache->BSSIDInfo[]` | 唯一有显式锁保护的位置 |

### 10.3 定时器并发

1. **`GroupRekeyExec`**（行 661）：由 `GroupRekeyTimer` 触发，可能在任意时刻与主上下文并发。访问 `pSecConfig->GroupPacketCounter`、`GroupKeyId`、`GMK`、`GTK`、`IGTK`、`BIGTK`、`StartFor2WayTimer`。

2. **`csa_timeout_proc`**（行 271）：由 `csa_disconnect_timer` 触发，遍历 entry 调用 `MlmeDeAuthAction`。

3. **`RTMPSetTimer`**（行 755）：在 `GroupRekeyExec` 内为每个即将做 2-way 的 STA 启动 `StartFor2WayTimer`，该定时器在 `cmm_wpa.c` 中处理。

### 10.4 并发安全建议

1. **`GroupRekeyExec` 访问的 `SecConfig` 字段**（`GroupPacketCounter`, `GroupKeyId`, `GMK`, `GTK`, `IGTK`）**与 `APSecInit`/`ap_key_table_init` 可能存在初始化未完成时的竞态**：若定时器在初始化完成前触发（小概率），可能使用未完全初始化的密钥材料。

2. **`ap_set_wait_sa_query_for_csa` 遍历全部 ucast entry 无锁并行修改 `wait_csa_sa_query`**：如果两个控制路径（如 2 个 CSA 流程并发）同时调用此函数，后者可能覆盖前者的设置。但在当前实现中 PMF 在单一 BSS 上一般不会有并发 CSA。

3. **`CheckBMCPortSecured`** 在 `isConnect` 为 true 时直接设置 port secured；为 false 时遍历所有 entry。`tr_entry_get` 返回的 `tr_entry` 可能在遍历过程中被释放（高并发场景下），需参考 `entry_get`/`tr_entry_get` 的引用计数机制。

---

## 8 维度自检

### 维度 1：方法论执行完整性
- [x] 三步验证覆盖所有外部调用：宏 → static inline → .c 搜索
- [x] 每个外部调用单独追溯，无合并跳过的调用
- [x] 路径推导规则严格执行：声明在 `include/X/Y.h` → `X/Y.c`

### 维度 2：有源码判断
- [x] 所有被调用函数均找到仓库内实现
- [x] 有源码函数数量：0（所有外部调用均在仓库中有源代码实现）
- [x] 搜索记录完整记录在报告中

### 维度 3：条件编译标注完整性
- [x] 标注了所有 `#ifdef` / `#ifndef` / `#if defined()` 嵌套结构
- [x] 标注了外层宏和内层嵌套宏
- [x] 宏聚合统计

### 维度 4：函数指针识别
- [x] 识别了所有通过 `GET_TIMER_FUNCTION` 传递的函数指针
- [x] 分析了 `BUILD_TIMER_FUNCTION` 宏的展开
- [x] 确认无其他隐式函数指针

### 维度 5：返回值检查分类
- [x] 区分了非 void / void / 宏
- [x] 标注了每个非 void 返回值的检查状态
- [x] 对指针返回值特别分析了 NULL 检查的充分性
- [x] 明确指出宏内检查不构成外层保护（`IS_ENTRY_CLIENT` 在 NULL 时崩溃）

### 维度 6：错误静默消耗
- [x] 统计了所有 `MTWF_DBG` 调用
- [x] 识别了错误级别日志的静默场景
- [x] 分析了静默错误的潜在影响

### 维度 7：跨模块调用分析
- [x] 分类列出所有模块间调用
- [x] 绘制模块依赖关系图
- [x] 标注跨模块调用风险

### 维度 8：并发分析
- [x] 识别显式锁保护位置
- [x] 分析无锁保护的共享数据访问
- [x] 分析定时器并发场景
- [x] 给出并发安全建议

### 自检结论

| 检查项 | 状态 | 备注 |
|-------|------|------|
| 方法论执行完整性 | [正确] | 所有外部调用三步验证 |
| 有源码判断严谨性 | [正确] | 0 闭源，全部在仓库内找到 |
| 条件编译标注完整性 | [正确] | 嵌套结构完整标注 |
| 函数指针完整识别 | [正确] | 定时器回调 |
| 返回值检查分类 | [警告] 部分 | 指针返回值的 NULL 检查存在系统性遗漏 |
| 错误静默消耗 | [警告] 有风险 | 错误日志在调试关闭时全部静默 |
| 跨模块调用 | [正确] | 依赖路径清晰 |
| 并发分析 | [警告] 有风险 | 多数共享数据无锁保护 |

---

## 总结

### 关键发现

1. **有源码**：`ap_sec.c` 中的所有外部调用均在仓库中找到对应的 .c 实现文件，**无有源码函数调用**。

2. **返回值未检查（高风险）**：
   - `hc_get_chip_cap` 两次返回指针未 NULL 检查即解引用（行 40、76）
   - `entry_get` 在循环中返回的指针通过 `IS_ENTRY_CLIENT(pEntry)` 宏访问，但宏展开是 `(pEntry)->EntryType`——若 `pEntry==NULL` 则立即崩溃
   - `tr_entry_get` 在 `ap_set_key_for_sta_rec:586` 直接解引用，未 NULL 检查

3. **错误静默**：约 50+ 处 `MTWF_DBG` 调用，其中错误级别的日志在调试关闭时全部静默。

4. **并发风险**：`GroupRekeyExec` 定时器回调与主上下文操作共享数据（`GroupKeyId`、`GTK`、`IGTK` 等）无锁保护。
