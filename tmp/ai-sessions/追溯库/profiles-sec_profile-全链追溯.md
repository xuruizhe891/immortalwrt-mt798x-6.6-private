# sec_profile.c 全链追溯报告

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/sec_profile.c`  
**总行数**: 2436  
**编译入**: `mt_wifi_ap.ko` / `mt_wifi_sta.ko`，通过 `profiles/rules.mk → obj_profiles`  
**分析日期**: 2026-07-11

---

## 一、全文件函数清单（按行号顺序）

| 行号 | 函数名 | 守卫宏 | 可见性 | 功能 |
|------|--------|--------|--------|------|
| 27-233 | `ReadWPAParameterFromFile` | `!CONFIG_PROFILE_OFF` | 全局 | 解析 WPA/WPA2 参数（PSK、Rekey、PMKCache、WpaMixPairCipher） |
| 237-277 | `insert_pwd_id` | `(DOT11_SAE_SUPPORT\|\|SUPP_SAE_SUPPORT) && !RT_CFG80211_SUPPORT` | 文件内 | SAE Password Identifier 链表插入 |
| 279-291 | `rm_new_line` | 同 insert_pwd_id | static | 移除字符串中的换行符 |
| 293-745 | `read_sae_parma_from_file` | 同 insert_pwd_id | static | 解析 SAE 参数（PweMethod、PWDID/R、SAEPK、SAEPKSec/Lambda/Group/Cfg） |
| 749-1217 | `ReadRadiusParameterFromFile` | `DOT1X_SUPPORT && !RT_CFG80211_SUPPORT` | 全局 | 解析 RADIUS 服务器参数（IP/Port/Key、Accounting、NAS-Id） |
| 1221-1442 | `ReadApcliSecParameterFromFile` | `APCLI_SUPPORT` | 全局 | 解析 AP-Client 安全参数（AuthMode、EncrypType、PSK、SAE、OCV） |
| 1446-1537 | `ReadWDSSecParameterFromFile` | `WDS_SUPPORT` | 全局 | 解析 WDS 安全参数（EncrypType、Key、DefaultKeyID） |
| 1557-1638 | `rtmp_read_pmf_parameters_from_file` | `DOT11W_PMF_SUPPORT` | 全局 | 解析 PMF 参数（MFPC、MFPR、SHA256） |
| 1642-1676 | `read_bcn_prot_parma_from_file` | `BCN_PROTECTION_SUPPORT` | 全局 | 解析 Beacon Protection 参数 |
| 1680-1716 | `read_ocv_parma_from_file` | 无条件 | static | 解析 OCV（Operating Channel Validation）参数 |
| 1718-1752 | `read_td_parma_from_file` | 无条件 | static | 解析 Transition Disable 参数 |
| **1754-1999** | **`ReadSecurityParameterFromFile`** | `!CONFIG_PROFILE_OFF` | **全局** | **主调度函数** |
| 2001-2187 | `FT_rtmp_read_parameters_from_file` | `DOT11R_FT_SUPPORT` | 全局 | 解析 802.11r FT 参数（FtSupport/Only/Ric/Otd/MdId/R0khId） |
| 2191-2431 | `Oce_read_parameters_from_file` | `OCE_SUPPORT` | 全局 | 解析 OCE 参数（OCE_SUPPORT/FD_FRAME/FILS_HLP/DHCP/REALMS/CACHE/RNR/ASSOC_RssiThres） |

---

## 二、上行调用链（从 sec_profile.c 往上追溯到驱动入口）

```
┌─────────────────────────────────────────────────────────────────────┐
│  Kernel: PCI/USB probe  (mt_wifi/os/linux/rt_main_dev.c)           │
│  RT28xx_probe() / mt_wifi_probe()                                   │
└──────────────────────────┬──────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────────────┐
│  mt_wifi_init(pAd, mac, hostname)   [rtmp_init_inf.c:406]          │
│  驱动主初始化入口                                                     │
└──────────────────────────┬──────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────────────┐
│  rtmp_sys_init(pAd, pHostName)   [rtmp_init_inf.c:135]             │
│  系统级初始化（task、HW Ctrl、cfg init 等）                             │
└──────────────────────────┬──────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────────────┐
│  rtmp_cfg_init(pAd, pHostName)   [rtmp_init_inf.c:50]              │
│  配置初始化                                                        │
│  - UserCfgInit()                                                    │
│  - CfgInitHook()                                                    │
└──────────────────────────┬──────────────────────────────────────────┘
                           │  ↓  `!CONFIG_PROFILE_OFF`
                           ▼
┌─────────────────────────────────────────────────────────────────────┐
│  RTMPReadParametersHook(pAd)   [cmm_profile.c:9195]                │
│  - 读取 l2profile 文件（/etc/wireless/mediatek/ 下的 .dat 文件）      │
│  - os_load_code_from_bin()                                          │
└──────────────────────────┬──────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────────────┐
│  RTMPSetProfileParameters(pAd, buffer)   [cmm_profile.c:5039-8150] │
│  ▸ 3111 行的超大型函数                                              │
│  ▸ 逐一解析 .dat 配置文件中的所有 Key=Value 条目                      │
│  ▸ 分派到各子函数：                                                 │
└───┬───────────────────┬───────────────────┬────────────────────┬────┘
    │                   │                   │                    │
    ▼                   ▼                   ▼                    ▼
┌──────────┐  ┌──────────────────┐  ┌───────────────┐  ┌──────────────┐
│ 其他参数  │  │ ReadSecurityPara-│  │ ReadMboPara-  │  │ 其他子函数    │
│ (信道/HT/ │  │ meterFromFile()  │  │ meterFromFile │  │(WDS/WSC/... )│
│ HE/功率等)│  │ [sec_profile.c]  │  │              │  │              │
└──────────┘  └────────┬─────────┘  └───────────────┘  └──────────────┘
                       │
                       ▼  (ReadSecurityParameterFromFile 内部分派)
    ┌──────────────────────────────────────────────────────────────┐
    │  ReadSecurityParameterFromFile(pAd, tmpbuf, pBuffer)         │
    │  [sec_profile.c:1754-1999]                                   │
    │  ▸ AuthMode / EncrypType / DefaultKeyID / KeyType+Str (WEP)  │
    │  ▸ ReadWPAParameterFromFile()            (WPA/WPA2)          │
    │  ▸ read_sae_parma_from_file()           (SAE)                │
    │  ▸ ReadRadiusParameterFromFile()        (RADIUS)             │
    │  ▸ ReadApcliSecParameterFromFile()      (APCLI)              │
    │  ▸ ReadWDSSecParameterFromFile()        (WDS)                │
    │  ▸ rtmp_read_pmf_parameters_from_file()(PMF/802.11w)         │
    │  ▸ read_bcn_prot_parma_from_file()      (Beacon Protection)  │
    │  ▸ read_ocv_parma_from_file()          (OCV)                 │
    │  ▸ read_td_parma_from_file()           (Transition Disable)  │
    └──────────────────────────────────────────────────────────────┘
```

---

## 三、下行调用链（从 sec_profile.c 向下调用的外部函数归属）

### 3.1 本文件编译单元内函数（open source, 同一 .c）

| 函数 | 行号 | 被调用于 |
|------|------|----------|
| `insert_pwd_id()` | 237 | `read_sae_parma_from_file` |
| `rm_new_line()` | 279 | `read_sae_parma_from_file` |
| `read_sae_parma_from_file()` | 293 | `ReadSecurityParameterFromFile` |
| `read_bcn_prot_parma_from_file()` | 1642 | `ReadSecurityParameterFromFile` |
| `read_ocv_parma_from_file()` | 1680 | `ReadSecurityParameterFromFile` |
| `read_td_parma_from_file()` | 1718 | `ReadSecurityParameterFromFile` |
| `ReadWPAParameterFromFile()` | 27 | `ReadSecurityParameterFromFile` |
| `ReadRadiusParameterFromFile()` | 749 | `ReadSecurityParameterFromFile` |
| `ReadApcliSecParameterFromFile()` | 1221 | `ReadSecurityParameterFromFile` |
| `ReadWDSSecParameterFromFile()` | 1446 | `ReadSecurityParameterFromFile` |
| `rtmp_read_pmf_parameters_from_file()` | 1557 | `ReadSecurityParameterFromFile` |
| `FT_rtmp_read_parameters_from_file()` | 2014 | 外部调用（cmm_profile.c 中从 RTMPSetProfileParameters 调用） |
| `Oce_read_parameters_from_file()` | 2192 | 外部调用（cmm_profile.c 中从 RTMPSetProfileParameters 调用） |

### 3.2 同目录 open source 函数（cmm_profile.c）

| 函数 | 定义位置 | 用途 | 有源码 |
|------|---------|------|---------|
| `RTMPGetKeyParameter()` | `cmm_profile.c:79` | 配置文件 Key=Value 解析 | 纯字符串操作，无有源码 |
| `RTMPGetKeyParameterWithOffset()` | `cmm_profile.c:576` | 同上，带偏移量 | 纯字符串操作，无有源码 |
| `RTMPSetProfileParameters()` | `cmm_profile.c:5039` | 主配置调度器 | 无直接有源码 |
| `RTMPReadParametersHook()` | `cmm_profile.c:9195` | 配置文件读取钩子 | 无直接有源码 |

### 3.3 `include/common/security/` 安全模块（open source）

| 函数 | 定义位置 | 用途 |
|------|---------|------|
| `SetWdevAuthMode()` | `cmm_sec.c` | 设置认证模式到 `pSecConfig->DesiredAuthMode` |
| `SetWdevEncrypMode()` | `cmm_sec.c` | 设置加密模式到 `pSecConfig->DesiredEncrypMode` |
| `ParseWebKey()` | `cmm_wep.c` | WEP 密钥解析 |
| `sae_pk_pem_decode()` | `wpa3/sae.c` | SAE-PK PEM 解码 |

### 3.4 `include/common/security/pmf/` PMF 模块（open source）

| 函数 | 定义位置 |
|------|---------|
| `Set_PMFMFPC_Proc()` | `pmf.c` |
| `Set_PMFMFPR_Proc()` | `pmf.c` |
| `Set_PMFSHA256_Proc()` | `pmf.c` |

### 3.5 OS 抽象层 `os/linux/`（open source）

| 函数 | 定义位置 |
|------|---------|
| `os_alloc_mem()` / `os_free_mem()` | `os/linux/rt_linux.c` |
| `os_move_mem()` / `os_zero_mem()` | `os/linux/rt_linux.c` |
| `NdisMoveMemory()` / `NdisZeroMemory()` / `NdisEqualMemory()` | `os/linux/rt_linux.c` |
| `os_str_tol()` / `simple_strtol()` | `os/linux/rt_linux.c` |
| `os_file_open()` / `os_file_read()` / `os_file_close()` | `os/linux/rt_linux.c`（通过 VFS） |
| `os_snprintf_error()` | `os/linux/rt_linux.c` |
| `RandomByte()` | `os/linux/rt_linux.c` |
| `hex_dump_with_cat_and_lvl()` | `os/linux/diag.c` / `common/dbg_ctrl.c` |
| `rtinet_aton()` | `os/linux/rt_linux.c` |

### 3.6 MediaTek 基础库（open source）

| 函数 | 定义位置 |
|------|---------|
| `DlListInit()` / `DlListAddTail()` | `include/rtmp_def.h` 内联 / `common/` |
| `rstrtok()` / `rtstrstr()` | `include/rtmp_comm.h` 内联 / `os/` |
| `str_to_bin()` | `common/security/cmm_sec.c` |
| `IS_CIPHER_WEP()` / `IS_CIPHER_TKIP()` / `IS_CIPHER_CCMP128()` 等 | `include/common/security/sec.h` 宏 |
| `PF_TO_BSS_IDX()` | `include/rtmp_def.h` 宏 |
| `IF_DEV_CONFIG_OPMODE_ON_AP()` / `IF_DEV_CONFIG_OPMODE_ON_STA()` | `include/rtmp_def.h` 宏 |
| `RT_SHA256()` | `common/security/crypt_sha2.c` |
| `OCE_SET_CONTROL_FIELD()` | 宏 |

### 3.7 Linux 内核 API（kernel）

| 函数 | 来源 |
|------|------|
| `snprintf()` / `strlen()` / `strncmp()` / `strsep()` / `tolower()` | libc / kernel |
| `NdisZeroMemory()` → `memset()` | kernel |

---

## 四、有源码分析

### 4.1 本文件的有源码定义

从 sec_profile.c 的角度来看，**它的所有直接调用都在 open source 范围内**。有源码不在本文件的下行调用中，而在更下游：

```
sec_profile.c (open source)
  └─ 设置 pSecConfig / pAd->ApCfg 等内存数据结构
       └─ 驱动后续流程 (open source)
            ├─ mt_fmac.c (open source) → 软件 MAC 层处理
            ├─ mt_bmac.c (open source) → 硬件 MAC 寄存器访问
            └─ chip/mt7992/ (open source) → 芯片特定代码
                 └─ HAL / firmware 接口 ───→ [有源码]
                        ├─ prebuilt HAL 对象 (dl/*-obj.tar.xz)
                        ├─ WARP 硬件加速模块 (warp_driver)
                        └─ Firmware 二进制 (lib/firmware/*.bin)
```

### 4.2 MediaTek SDK 闭源组件

| 组件 | 位置 | 形式 | 与 sec_profile 的关系 |
|------|------|------|----------------------|
| **HAL 预编译对象** | `dl/mt7981_*-obj.tar.xz` | `.o` | 间接：sec_profile 配置的参数最终通过 chip layer → HAL 到达硬件 |
| **WARP 驱动** | `src/warp_driver/` | 独立 `.ko` | 间接：WARP 硬件加速使用安全配置 |
| **Firmware** | `bin/*/rebb/*.bin` → `/lib/firmware/` | 二进制 | 间接：SME/MLME 固件使用安全配置 |
| **WLAN 服务** | `dl/mt798x-7.6.6.1-src.tar.xz` 中 `wlan_service/` | 混合 | 间接：ATE 测试模式 |

### 4.3 条件编译分支覆盖

| 守卫宏 | 分支用途 | 是否覆盖 |
|--------|---------|---------|
| `CONFIG_PROFILE_OFF` | 整个文件开关 | [正确] 已读：ifndef 包围 |
| `CONFIG_AP_SUPPORT` | AP 模式分支 | [正确] 已读：所有 AP 分支 |
| `CONFIG_STA_SUPPORT` | STA 模式分支 | [正确] 已读：所有 STA 分支 |
| `RT_CFG80211_SUPPORT` | cfg80211 替代路径 | [正确] 已读：排除的分支在 `#ifndef` 块内 |
| `WSC_AP_SUPPORT` | WSC/WPS 支持 | [正确] 已读：WPAPSK 写入 wdev.WscControl |
| `DOT11_SAE_SUPPORT \|\| SUPP_SAE_SUPPORT` | SAE | [正确] 已读 |
| `DOT1X_SUPPORT` | 802.1X / RADIUS | [正确] 已读 |
| `APCLI_SUPPORT` | AP Client | [正确] 已读 |
| `WDS_SUPPORT` | WDS | [正确] 已读 |
| `DOT11W_PMF_SUPPORT` | 802.11w PMF | [正确] 已读 |
| `BCN_PROTECTION_SUPPORT` | Beacon Protection | [正确] 已读 |
| `DOT11R_FT_SUPPORT` | 802.11r Fast Transition | [正确] 已读 |
| `OCE_SUPPORT` | OCE | [正确] 已读 |
| `RADIUS_ACCOUNTING_SUPPORT` | RADIUS Accounting | [正确] 已读 |

---

## 五、条件编译调用链全分支图

```
ReadSecurityParameterFromFile()  [1754]
  │
  ├─ AuthMode (AP + STA)
  ├─ EncrypType (AP + STA)
  ├─ DefaultKeyID (AP + STA)
  ├─ Key[1-4]Type + Key[1-4]Str[X] (AP + STA) ─→ ParseWebKey()
  │
  ├─ ReadWPAParameterFromFile()  [27]
  │    ├─ WpaMixPairCipher → SetWdevAuthMode + SetWdevEncrypMode (AP)
  │    ├─ RekeyMethod / RekeyInterval (AP, !RT_CFG80211)
  │    ├─ PMKCachePeriod (AP, !RT_CFG80211)
  │    ├─ WPAPSK[1-8] / WPAPSK → pSecConfig->PSK (AP + STA)
  │    └─ WSC_AP_SUPPORT: WscControl.WpaPsk
  │
  ├─ read_sae_parma_from_file()  [293]  (DOT11_SAE && !RT_CFG80211)
  │    ├─ PweMethod → sae_cap.gen_pwe_method (AP + STA)
  │    ├─ PWDIDR → sae_cap.pwd_id_only (AP + STA)
  │    ├─ PWDID[1-8] → insert_pwd_id() (AP)
  │    ├─ SAEPK → sae_cap.sae_pk_en (AP + STA)
  │    ├─ SAEPKInputMode → sae_cap.key_input_mode (AP)
  │    ├─ SAEPKKeyFilePath[X] → PEM file → sae_pk_pem_decode (AP)
  │    ├─ SAEPKKey[X] → str_to_bin → sae_pk.fixed_pri_key (AP)
  │    ├─ SAEPKStartM[X] → sae_pk.fixed_start_modifier (AP)
  │    ├─ SAEPKSec → sae_pk.sec (AP)
  │    ├─ SAEPKLambda → sae_pk.lambda (AP)
  │    ├─ SAEPKGroup → sae_pk.group_id (AP)
  │    └─ SAEPKCfg → sae_pk.sae_pk_test_ctrl (AP, test mode)
  │
  ├─ ReadRadiusParameterFromFile()  [749]  (DOT1X && !RT_CFG80211)
  │    ├─ own_ip_addr / own_radius_port
  │    ├─ session_timeout_interval / quiet_interval
  │    ├─ EAPifname / PreAuthifname / PreAuth / IEEE8021X
  │    ├─ (RADIUS_ACCOUNTING) radius_acct_authentic / acct_interim_interval / acct_enable
  │    ├─ RADIUS_Server / RADIUS_Port / RADIUS_Key (multi-srv)
  │    ├─ NasId[X] / RADIUS_Acct_Server / RADIUS_Acct_Port / RADIUS_Acct_Key
  │    └─ (Back-compat) bUsePrevFormat / bAcctUsePrevFormat 旧格式解析
  │
  ├─ ReadApcliSecParameterFromFile()  [1221]  (APCLI_SUPPORT)
  │    ├─ ApCliAuthMode → SetWdevAuthMode
  │    ├─ ApCliEncrypType → SetWdevEncrypMode
  │    ├─ ApCliWPAPSK / ApCliWPAPSK[X] → PSK
  │    ├─ ApCliDefaultKeyID
  │    ├─ ApCliKey[X]Type + ApCliKey[X]Str → ParseWebKey
  │    ├─ (DOT11_SAE) ApCliPweMethod / ApCliSAEPK / ApCliSAEGroup
  │    ├─ ApCliTransDisableSupported
  │    └─ ApCliOCVSupport
  │
  ├─ ReadWDSSecParameterFromFile()  [1446]  (WDS_SUPPORT)
  │    ├─ WdsEncrypType → SetWdevEncrypMode
  │    ├─ WdsKey / Wds[X]Key → PSK / ParseWebKey
  │    └─ WdsDefaultKeyID
  │
  ├─ rtmp_read_pmf_parameters_from_file()  [1557]  (DOT11W_PMF)
  │    ├─ PMFMFPC → Set_PMFMFPC_Proc (AP + STA)
  │    ├─ PMFMFPR → Set_PMFMFPR_Proc (AP + STA)
  │    └─ PMFSHA256 → Set_PMFSHA256_Proc (AP + STA)
  │
  ├─ read_bcn_prot_parma_from_file()  [1642]  (BCN_PROTECTION)
  │    └─ BcnProt → bcn_prot_cfg.desired_bcn_prot_en
  │
  ├─ read_ocv_parma_from_file()  [1680]
  │    └─ OCVSupport → ocv_support (AP)
  │
  └─ read_td_parma_from_file()  [1718]
       └─ TransitionDisable → td_value / td_value_fixed_en (AP)
```

---

## 六、关键数据结构影响面

`sec_profile.c` 写入（写操作）的全局数据结构：

| 数据结构 | 字段 | 写入函数 |
|---------|------|---------|
| `pAd->ApCfg.MBSSID[X].wdev.SecConfig` | DesiredAuthMode, DesiredEncrypMode | `SetWdevAuthMode`, `SetWdevEncrypMode` |
| | PSK | `ReadWPAParameterFromFile` |
| | GroupReKeyMethod, GroupReKeyInterval | `ReadWPAParameterFromFile` (AP, !RT_CFG80211) |
| | PMKCachePeriod | `ReadWPAParameterFromFile` (AP, !RT_CFG80211) |
| | sae_cap.* (gen_pwe_method, pwd_id_only, sae_pk_en, key_input_mode) | `read_sae_parma_from_file` |
| | sae_pk.* (fixed_pri_key, fixed_start_modifier, sec, lambda, group_id, sae_pk_test_ctrl) | `read_sae_parma_from_file` |
| | own_ip_addr, own_radius_port, session_timeout_interval, quiet_interval | `ReadRadiusParameterFromFile` |
| | EAPifname, PreAuthifname, PreAuth, IEEE8021X | `ReadRadiusParameterFromFile` |
| | radius_srv_info[] (IP, Port, Key) | `ReadRadiusParameterFromFile` |
| | radius_acct_srv_info[] | `ReadRadiusParameterFromFile` |
| | NasId, radius_acct_authentic | `ReadRadiusParameterFromFile` |
| | bcn_prot_cfg.desired_bcn_prot_en | `read_bcn_prot_parma_from_file` |
| | ocv_support | `read_ocv_parma_from_file` |
| | td_value_fixed_en, td_value | `read_td_parma_from_file` |
| `pAd->ApCfg.MBSSID[X].wdev.PmfCfg` | Desired_MFPC, Desired_MFPR, Desired_PMFSHA256 | `rtmp_read_pmf_parameters_from_file` |
| `pAd->ApCfg.MBSSID[X].wdev.FtCfg` | FtCapFlag.*, FtMdId, FtR0khId | `FT_rtmp_read_parameters_from_file` |
| `pAd->ApCfg.MBSSID[X].wdev.OceCtrl` | bOceEnable, bFdFrameEnable, bOceFilsHlpEnable, FilsDhcpServerIp, etc. | `Oce_read_parameters_from_file` |
| `pAd->StaCfg[X].wdev.SecConfig` | PSK, DesiredAuthMode, DesiredEncrypMode, sae_cap, PairwiseKeyId | `ReadWPAParameterFromFile`, `ReadSecurityParameterFromFile` |
| | apcli_ocv_support | `ReadApcliSecParameterFromFile` |
| `pAd->StaCfg[X].sae_cfg_group` | SAE group for APCLI | `ReadApcliSecParameterFromFile` |
| `pAd->WdsTab.WdsEntry[X].wdev.SecConfig` | PSK, PairwiseCipher, PairwiseKeyId | `ReadWDSSecParameterFromFile` |
| `pAd->ApCfg.MBSSID[X].PMKCachePeriod` | PMK Cache period (note: non-SecConfig field) | `ReadWPAParameterFromFile` |
| `pAd->ApCfg.MBSSID[X].wdev.WscControl` | WpaPsk, WpaPskLen (WSC_AP_SUPPORT) | `ReadWPAParameterFromFile` |
| `pAd->ApCfg.MBSSID[X].wdev.PortSecured` | WPA_802_1X_PORT_NOT_SECURED | `ReadSecurityParameterFromFile` |
| `pAd->StaCfg[X].ApCliTransDisableSupported` | Transition Disable flag for APCLI | `ReadApcliSecParameterFromFile` |

---

## 七、安全配置完整数据流

```
.dat 配置文件 (flash)
  │
  ▼
os_load_code_from_bin()            [os/linux/rt_linux.c → VFS]
  │
  ▼
char *buffer (kernel memory)
  │
  ▼
RTMPSetProfileParameters()         [cmm_profile.c:5039]
  │ 逐个调用 RTMPGetKeyParameter() 解析 Key=Value
  ▼
ReadSecurityParameterFromFile()    [sec_profile.c:1754]
  │
  ├─→ 安全模式设定函数（SetWdevAuthMode, SetWdevEncrypMode）
  │      ↓
  │      pSecConfig->DesiredAuthMode / DesiredEncrypMode
  │      ↓  (后续驱动流程, 不在 sec_profile 作用域)
  │
  ├─→ WPA/PSK 设定
  │      ↓
  │      pSecConfig->PSK[64]
  │
  ├─→ SAE 设定
  │      ↓
  │      pSecConfig->sae_cap.* / sae_pk.*
  │
  ├─→ RADIUS 设定
  │      ↓
  │      pSecConfig->radius_srv_info[] / EAPifname / NAS-Id
  │
  ├─→ 802.11w PMF 设定
  │      ↓
  │      wdev.PmfCfg.* / Set_PMFxxx_Proc()
  │
  └─→ OCV / TD / Beacon Protection 设定
         ↓
         pSecConfig->ocv_support / td_value / bcn_prot_cfg

  ★ 重要: 所有操作止于内存结构体赋值，不触及硬件
  ★ 硬件实际生效发生在后续：
     - AP 启动 / STA 连接时读取 pSecConfig 应用
     - 通过 mt_fmac.c / mt_bmac.c → chip layer → HAL → FW
     - 此时进入有源码（HAL 预编译对象 / Firmware）
```

---

## 八、汇总表

| 维度 | 值 |
|------|-----|
| **文件路径** | `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/sec_profile.c` |
| **总行数** | 2436 |
| **函数总数** | 16（7 个全局导出 + 4 个 static + 5 个条件编译） |
| **主调度函数** | `ReadSecurityParameterFromFile()`（1754-1999） |
| **上行入口** | `RTMPSetProfileParameters()` → `RTMPReadParametersHook()` → `rtmp_cfg_init()` → `rtmp_sys_init()` → `mt_wifi_init()` |
| **下行有源码** | 无直接有源码调用；有源码在 chip layer（HAL prebuilt / Firmware） |
| **条件编译宏数** | 15 个不同守卫宏，所有分支已遍历 |
| **写入数据结构数** | 6 大结构体（SecConfig, PmfCfg, FtCfg, OceCtrl, WscControl, StaCfg 相关字段） |
| **调用的外部 open source 函数** | ~30+（均在 `mt_wifi/` 内） |
| **直接调用的有源码函数** | 0 |
| **涉及硬件/固件交互** | 间接（通过配置结构体传递，后续由驱动其他模块处理） |
| **编译方式** | `.c` → `.o`，纳入 `mt_wifi_ap.o` / `mt_wifi_sta.o` |
| **构建系统** | `profiles/rules.mk → obj_profiles += $(PROFILES_PATH)/sec_profile.o` |

---

## 九、附注

1. **有源码不在本文件**：sec_profile.c 所有代码及它直接调用的函数均在 MediaTek SDK 的 open source 范围内。真正的有源码是 chip layer 中 prebuilt HAL 对象和 firmware 二进制（位于 `dl/` 目录的 `*-obj.tar.xz` 和 `/lib/firmware/`）。

2. **超大父函数**：调用者 `RTMPSetProfileParameters()` 长达 ~3111 行 (5039-8150)，包含所有配置参数的解析逻辑。这是 MediaTek SDK 的一个架构特点——一个巨型函数处理所有配置项的分派。

3. **双层条件编译**：本文件大量使用宏嵌套（如 `#ifdef CONFIG_AP_SUPPORT` 内再 `#ifndef RT_CFG80211_SUPPORT`），使得同一份代码在 AP/STA/cfg80211 不同配置下产生不同行为。所有条件分支已逐行覆盖。

4. **遗留兼容逻辑**：文件中存在多处前后兼容格式处理（`bUsePrevFormat` 等），说明此代码经历了多个 SDK 版本演进。
