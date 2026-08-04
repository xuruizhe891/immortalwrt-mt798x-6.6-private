# cmm_profile.c 入口函数调用链追溯报告

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/cmm_profile.c`  
**总行数**: 9305  
**追溯目标**: `RTMPSetProfileParameters` (line 5039~8150)  
**追溯日期**: 2026-07-12  

---

## 1. 文件结构总览

| 区间 | 内容 | 角色 |
|------|------|------|
| 1~23 | License / 头注释 | — |
| 24~25 | `#include "rt_config.h"` / `#include "hdev/hdev.h"` | 头文件 |
| 42~55 | `RTMPFindSection` | 工具函数 |
| 79~155 | `RTMPGetKeyParameter` | 核心键值提取函数 |
| 157~161 | `glb_npu_en_node` (ifdef TCSUPPORT_NPU_WIFI_OFFLOAD) | 全局变量 |
| 163~249 | `GetDefaultChannel` / `RTMPChannelCfg` | 频道配置 |
| 252~278 | `RTMPMultiIntrCfg` (ifdef MULTI_INTR_SUPPORT) | 多中断配置 |
| 281~370+ | `RTMPOldChannelCfg` / `RTMPOldBWCfg` (ifdef DFS_VENDOR10_CUSTOM_FEATURE) | 旧版DFS频道配置 |
| ~5000 | 大量辅助函数 (read_xxx_param, WSC, AFC, 等) | 各模块参数读取函数 |
| **5039~8150** | **`RTMPSetProfileParameters`** | **主入口 - 适配器级配置参数解析** |
| 4512~4531 | `RTMPSetPreProfileParameters` | 预读取入口 |
| 8152~8700+ | WSC/AFC 等辅助函数 | 各模块参数读取函数 |
| **8764~9144** | **`rtmp_read_physical_device_parms`** | **物理设备级配置参数解析** |
| 9195~9223 | `RTMPReadParametersHook` | L2 profile 读取钩子 |
| 9226~9253 | `RTMPPreReadProfile` | 系统就绪前预读取 |
| 9270~9302 | `load_physical_device_profile` | 物理设备配置加载 |
| 9304 | `#endif /* !CONFIG_PROFILE_OFF */` | 文件尾条件编译关闭 |

---

## 2. 函数 `RTMPSetProfileParameters` (line 5039~8150)

### 2.1 函数签名与角色

```c
NDIS_STATUS RTMPSetProfileParameters(
    IN RTMP_ADAPTER *pAd,
    IN RTMP_STRING *pBuffer)           // line 5039-5041
```

- **角色**: **配置分发入口** — 从 profile 文本缓冲区 `pBuffer` 中解析 key=value 参数，将值写入 `pAd` (适配器) 各子结构体
- **调用来源**: 
  - `RTMPReadParametersHook` (line 9217) — L2 profile 读取
  - 其他模块可能直接调用

### 2.2 变量声明 (line 5043~5064)

| 变量 | 类型 | 条件 | 说明 |
|------|------|------|------|
| `tmpbuf` | `RTMP_STRING *` | 始终 | 临时解析缓冲区 (动态分配) |
| `macptr` | `RTMP_STRING *` | 始终 | 字符串分割游标 |
| `tmpptr` | `RTMP_STRING *` | `#ifdef DOT11_EHT_BE` | PP黑名单用 |
| `i, retval` | `INT` | 始终 | 循环/返回值 |
| `value` | `CHAR *` | `TX_POWER_CONTROL_SUPPORT \|\| MBSS_AS_WDS_AP_SUPPORT` | 功率解析 |
| `cap` | `struct _RTMP_CHIP_CAP *` | 始终 | = `hc_get_chip_cap(pAd->hdev_ctrl)` |
| `value2` / `ucPwrBoostReg` | `CHAR *` / `UINT8[2]` | `TX_POWER_CONTROL_SUPPORT` | 功率boost |
| `j`, `tok_str[16]` | `INT` / `RTMP_STRING[16]` | `CONFIG_AP_SUPPORT` | BSSID遍历 |
| `BssidCountSupposed` | `UCHAR` | `CONFIG_AP_SUPPORT` | SSID校验 |
| `bSSIDxIsUsed` | `BOOLEAN` | `CONFIG_AP_SUPPORT` | SSID读取模式 |
| `readvalue` | `long` | `CONFIG_AP_SUPPORT` | 通用解析 |
| `ret` | `INT` | `CONFIG_AP_SUPPORT` | 通用返回值 |

### 2.3 初始化路径 (line 5066~5076)

```
5066  os_alloc_mem(NULL, &tmpbuf, MAX_PARAM_BUFFER_SIZE)
5067  if (tmpbuf == NULL)
5068      return NDIS_STATUS_FAILURE;          ← 错误边界 #1
5071  hc_init_ChCtrl(pAd);                      // 重置信道列表
5075  hc_init_ACSChCtrl(pAd);                   // 重置ACS参数 (CONFIG_AP_SUPPORT)
```

### 2.4 主循环结构 (line 5078~8146)

```c
do {
    // ~200+ 个 if (RTMPGetKeyParameter(...)) 分支
    // 解析所有配置参数
} while (0);                                 // 单次伪循环
```

整个函数体被包裹在 `do { ... } while (0)` 中。这是 Linux 内核惯用模式，允许用 `break` 模拟 goto 跳到结尾。  
但此函数未使用 `break`，所有参数均顺序解析。

### 2.5 返回值边界

| 返回值 | 行号 | 触发条件 |
|--------|------|---------|
| `NDIS_STATUS_FAILURE` | 5068 | `tmpbuf` 内存分配失败 |
| `NDIS_STATUS_SUCCESS` | 8149 | 正常结束 |

### 2.6 锁 / 内存 / 循环

- **内存分配**: `os_alloc_mem(NULL, &tmpbuf, MAX_PARAM_BUFFER_SIZE)` (line 5066)
- **内存释放**: `os_free_mem(tmpbuf)` (line 8148)
- **伪循环**: `do { ... } while (0)` (line 5078~8146)
- **遍历循环**: 大量 `for (i = 0, macptr = rstrtok(...); ...)`，按 `;` 分割多值参数，遍历 `BssidNum` 或 `CFG_WIFI_RAM_BAND_NUM`
- **索引映射**: 多处使用 `PF_TO_BSS_IDX(pAd, i)` 宏转换 Profile 索引到 BSS 索引

---

## 3. 调用链明细 — 被调函数清单

### 3.1 本文件内定义 (cmm_profile.c)

| 函数名 | 定义行 | 被调行 | 角色 |
|--------|--------|--------|------|
| `RTMPGetKeyParameter` | 79 | **~200处** | 核心键值提取 |
| `RTMPChannelCfg` | 172 | 5552 | 频道配置 |
| `RTMPWirelessModeCfg` | ? | 5480 | 无线模式配置 |
| `RTMPSetCountryCode` | ? | 5257 | 国家码配置 |
| `RTMPDtimPeriodCfg` | ? | 5635 | DTIM周期配置 |
| `RTMPOldChannelCfg` | 282 | 7093, 7095 | DFS旧频道配置 |
| `RTMPOldBWCfg` | ? | 7098, 7100, 7103, 7105 | DFS旧带宽配置 |
| `MTSetChGrp` | ? | 5538 | 信道组设置 |
| `auto_ch_select_set_cfg` | ? | 5489 | ACS自动信道选择 |
| `acs_set_scan_mode` | ? | 5491 | ACS扫描模式 |
| `acs_set_scan_dwell` | ? | 5493 | ACS扫描驻留时间 |
| `acs_set_restore_dwell` | ? | 5495 | ACS恢复驻留时间 |
| `acs_set_partial_scan_ch_num` | ? | 5497 | ACS部分扫描信道数 |
| `acs_set_ch_util_thr` | ? | 5499 | ACS信道利用率阈值 |
| `acs_set_sta_num_thr` | ? | 5501 | ACS站点数阈值 |
| `auto_ch_select_PSC_cfg` | ? | 5504 | PSC ACS配置 |
| `edcca_mode_set_cfg` | ? | 5485 | EDCCA模式设置 |
| `RT_CfgSetMacAddress` | ? | 5186, 5200, 5208 | MAC地址设置 |
| `RT_CfgSetCountryRegion` | ? | 5223, 5230 | 国家地区设置 |
| `CfgSetFreqList` | ? | 5237 | 频率列表设置 |
| `RTMPSetSTASSID` | ? | 5392 | STA模式SSID设置 |
| `RT_CfgSetShortSlot` | ? | 6638 | Short Slot设置 |
| `RT_CfgSetWscPinCode` | ? | 7764 | WSC Pin码设置 |
| `ApCfg_Set_PerMbssMaxStaNum_Proc` | ? | 6129 | 每BSS最大站点数 |
| `HcGetBandByWdev` | ? | 6666, 4591 | 通过 wdev 获取频段 |
| `ReadSecurityParameterFromFile` | ? | 6901 | 安全参数读取 |
| `ReadMboParameterFromFile` | ? | 6903 | MBO参数读取 |
| `ReadMapParameterFromFile` | ? | 6906 | MAP参数读取 |
| `WNM_ReadParametersFromFile` | ? | 5629 | WNM参数读取 |
| `Oce_read_parameters_from_file` | ? | 7810 | OCE参数读取 |
| `RRM_ReadParametersFromFile` | ? | 7815 | RRM参数读取 |
| `FT_rtmp_read_parameters_from_file` | ? | 7807 | FT参数读取 |
| `BndStrgSetProfileParam` | ? | 5640 | Band Steer参数 |
| `ParseChPriority` | ? | 8134 | 信道优先级解析 |
| `ParseForbidBW40` | ? | 8143 | 禁止BW40解析 |
| `Set_EthConvertMode_Proc` | ? | 7394 | 以太网转换模式 |
| `Set_EthCloneMac_Proc` | ? | 7401 | MAC克隆设置 |
| `ZeroWait_DFS_Pre_Assign_Next_Target_Channel` | ? | 6433 | 零等待DFS目标信道预分配 |
| `AsicSetReptFuncEnable` | ? | 7008 | MAC中继功能启用 |
| `set_sniffer_mode` | ? | 7883 | 嗅探器模式设置 |
| `rtmp_set_pp_black_list` | ? | 8014 | PP黑名单设置 |
| `bss_color_profile_enable` | ? | 7998 | BSS颜色配置 |
| `SrProfileSREnable` / `SrProfileSRMode` / `SrProfileSRSDEnable` / `SrProfileSRDPDEnable` | ? | 7986-7992 | SR空间复用配置 |
| `pp_profile_pp_en` | ? | 8005 | 前导码穿孔启用 |

### 3.2 xxx_read_xxx_from_file 辅助函数群 (本文件)

| 函数 | 条件宏 | 被调行 |
|------|--------|--------|
| `read_ht_param_from_file` | DOT11_N_SUPPORT | 7082 |
| `read_vht_param_from_file` | DOT11_VHT_AC | 7084 |
| `read_he_param_from_file` | DOT11_HE_AX | 7087 |
| `read_mu_param_from_file` | DOT11_HE_AX | 6782 |
| `read_he_dyn_smps_from_file` | DOT11_HE_AX | 6783 |
| `read_ul_mu_data_param_from_file` | DOT11_HE_AX | 6784 |
| `read_er_su_param_from_file` | DOT11_HE_AX | 6785 |
| `read_txbf_param_from_file` | TXBF_SUPPORT | 6686 |
| `read_rts_pkt_thld_from_file` | — | 6038 |
| `read_rts_len_thld_from_file` | — | 6040 |
| `read_frag_thld_from_file` | — | 6042 |
| `read_dscp_pri_param` | DSCP_PRI_SUPPORT | 6969 |
| `read_eaprate_param_from_file` | CONFIG_RA_PHY_RATE_SUPPORT | 7570 |
| `read_peak_adjust_cfg_from_file` | PEAK_ENHANCE | 8047 |
| `rtmp_read_ap_wmm_parms_from_file` | CONFIG_AP_SUPPORT | 6080 |
| `rtmp_read_sta_wmm_parms_from_file` | CONFIG_STA_SUPPORT | 6084 |
| `rtmp_read_acl_parms_from_file` | CONFIG_AP_SUPPORT | 6984 |
| `rtmp_read_ap_client_from_file` | APCLI_SUPPORT | 6986 |
| `rtmp_read_igmp_snoop_from_file` | IGMP_SNOOP_SUPPORT | 6990 |
| `rtmp_read_ids_from_file` | IDS_SUPPORT | 6993 |
| `rtmp_read_MWDS_from_file` | MWDS | 6996 |
| `rtmp_read_wds_from_file` | WDS_SUPPORT | 6898 |
| `rtmp_read_wsc_user_parms_from_file` | WSC_INCLUDED | 7711 |
| `rtmp_read_cp_parms_from_file` | — | 7929 |
| `rtmp_read_multi_cli_nums_eap_th_parms_from_file` | — | 7930 |
| `rtmp_read_mgmt_pwr_parms_from_file` | MGMT_TXPWR_CTRL | 7932 |
| `rtmp_read_retry_parms_from_file` | — | 7934 |
| `rtmp_read_dot11v_mbssid_cfg_from_file[_ext]` | DOT11V_MBSSID_SUPPORT | 7938-7940 |
| `rtmp_read_6g_discov_cfg_from_file` | CONFIG_6G_SUPPORT | 7944 |
| `read_ap_eht_config_from_file` | DOT11_EHT_BE | 7948 |
| `read_sta_eht_config_from_file` | DOT11_EHT_BE | 7949 |
| `rtmp_read_ant_ctrl_parms_from_file` | ANTENNA_CONTROL_SUPPORT | 8034 |
| `rtmp_read_andlink_parms_from_file` | ANDLINK_FEATURE_SUPPORT | 8037 |
| `rtmp_read_ackcts_timeout_parms_from_file` | ACK_CTS_TIMEOUT_SUPPORT | 8040 |
| `rtmp_read_mlme_multiqueue_parms_from_file` | MLME_MULTI_QUEUE_SUPPORT | 8043 |
| `rtmp_read_quick_channel_switch_parms_from_file` | — | 8045 |
| `rtmp_read_vow_parms_from_file` | VOW_SUPPORT | 7923 |
| `rtmp_read_fw_log_dump_parms_from_file` | FW_LOG_DUMP | 7927 |
| `rtmp_read_coex_param_from_file` | WIFI_MD_COEX_SUPPORT | 8106 |
| `rtmp_read_afc_*_param` 系列 (12个函数) | CONFIG_6G_AFC_SUPPORT | 5507~5531 |

### 3.3 外部模块调用 (跨文件)

| 函数 | 所属模块 | 被调行 | 说明 |
|------|---------|--------|------|
| `hc_get_chip_cap(pAd->hdev_ctrl)` | `hdev/hdev.h` | 5052 | 获取chip capabilities指针 |
| `hc_get_chip_ops(pAd->hdev_ctrl)` | hdev | 5243 | 获取chip操作函数表 |
| `hc_get_arch_ops(pAd->hdev_ctrl)` | hdev | 5843 | 获取arch操作函数表 |
| `hc_get_channel_ctrl(pAd->hdev_ctrl)` | hdev | ? (RTMPChannelCfg中) | 获取信道控制块 |
| `hc_init_ChCtrl(pAd)` | hdev | 5071 | 初始化信道控制 |
| `hc_init_ACSChCtrl(pAd)` | hdev | 5075 | 初始化ACS信道控制 |
| `hc_set_txcmd_mode(pAd->hdev_ctrl, ...)` | hdev | 5131 | 设置TX命令模式 |
| `hc_get_hw_band_idx(pAd)` | hdev | 多处 | 获取硬件频段索引 |
| `hc_get_chip_wtbl_max_num(pAd)` | hdev | 8367 | 获取WTBL最大条目数 |
| `wlan_config_get_ht_bw(wdev)` | wifi_dev 模块 | 多处 | 获取HT带宽能力 |
| `wlan_config_get_vht_bw(wdev)` | wifi_dev 模块 | 多处 | 获取VHT带宽能力 |
| `wlan_config_get_ch_band(wdev)` | wifi_dev 模块 | 多处 | 获取信道频段 |
| `get_curr_wdev(pAd, i)` | wifi_dev 模块 | 5011, 5030 | 获取当前 wdev |
| `get_wdev_by_ioctl_idx_and_iftype` | wifi_dev 模块 | 7503 | 通过ioctl索引获取wdev |
| `entry_get(pAd, MCAST_WCID)` | MAC表模块 | 7599 | 获取MAC表条目 |
| `NdisMoveMemory` / `NdisZeroMemory` / `NdisCmpMemory` | OS抽象层 | 多处 | 内存操作 |
| `os_alloc_mem` / `os_free_mem` | OS抽象层 | 5066, 8148 等 | 内存管理 |
| `os_str_tol` / `simple_strtol` / `kstrtol` | OS抽象层 | 大量 | 字符串转数字 |
| `strlcpy` / `snprintf` / `rstrtok` / `strsep` | OS/工具 | 多处 | 字符串操作 |
| `AtoH` | 工具 | 8835+ | ASCII转Hex |
| `MTWF_DBG` / `MTWF_PRINT` | 调试模块 | ~400处 | 调试日志 |
| `PD_*` 宏系列 (`PD_SET_*`, `PD_GET_*`) | physical_device 模块 | 多处 | 物理设备属性访问 |
| `hc_get_hw_band_idx` | hdev | 多处 | 获取硬件频段索引 |
| `afc_update_*` 系列 | AFC模块 | 8400~8696 | AFC数据更新 |

### 3.4 函数指针调用

```c
// line 5843-5846: Arch ops 函数指针
struct _RTMP_ARCH_OP *arch_ops = hc_get_arch_ops(pAd->hdev_ctrl);
if (arch_ops && arch_ops->arch_txpower_boost_profile)
    arch_ops->arch_txpower_boost_profile(pAd, tmpbuf, pBuffer);

// line 5243-5246: Chip ops 函数指针置空
struct _RTMP_CHIP_OP *ops = hc_get_chip_ops(pAd->hdev_ctrl);
if (DisableCalFree)
    ops->is_cal_free_ic = NULL;           // 条件编译 CAL_FREE_IC_SUPPORT

// line 273 (RTMPMultiIntrCfg): Chip ops 函数指针
if (chip_ops && chip_ops->post_config_hif)
    chip_ops->post_config_hif(pAd);
```

### 3.5 函数指针注册位置 (供追溯)

| 函数指针 | 注册位置 | 调用位置 |
|----------|---------|---------|
| `arch_ops->arch_txpower_boost_profile` | arch ops 初始化表 (外部文件) | cmm_profile.c:5846 |
| `ops->is_cal_free_ic` | chip ops 初始化表 | cmm_profile.c:5246 (被置NULL) |
| `chip_ops->post_config_hif` | chip ops 初始化表 | cmm_profile.c:274 |

---

## 4. 条件编译宏完整清单 (`#ifdef` / `#if defined`)

以下按在 `RTMPSetProfileParameters` 函数内出现的顺序排列：

| 宏名 | 出现行 | 作用域 |
|------|--------|--------|
| `DOT11_EHT_BE` | 5045, 7947, 7948, 8008 | tmpptr声明, EHT配置, PP黑名单 |
| `TX_POWER_CONTROL_SUPPORT` | 5049, 5053, 5687 | 功率控制变量/解析 |
| `MBSS_AS_WDS_AP_SUPPORT` | 5049, 5642 | WDS变量 |
| `CONFIG_AP_SUPPORT` | 5057, 5073, 5096, 5127, 5170, 5292, 5385, 5482, 5627, 5664, 5992, 6014, 6557, 6811, 6981, 7115, 7568, 7708, 7805, 7813, 7923, 7935, 7942, 7995 | AP模式参数群 |
| `CONFIG_STA_SUPPORT` | 5151, 5386, 5401, 5679, 6082, 7295, 7456, 7878 | STA模式参数群 |
| `ICAP_FW_SUPPORT` | 5140 | ICAP固件 |
| `MT_MAC` | 5169 | MTK MAC |
| `MBSS_SUPPORT` | 5172, 5196 | 多BSS |
| `CONFIG_APSTA_MIXED_SUPPORT` | 5198 | AP+STA混合 |
| `CAL_FREE_IC_SUPPORT` | 5238 | 免校准IC |
| `EXT_BUILD_CHANNEL_LIST` | 5267, 5279 | 外部构建信道列表 |
| `MASK_PARTIAL_MACADDR` | 5313 | 敏感日志掩码 |
| `MT_DFS_SUPPORT` | 5432, 6299, 6557, 6809 | DFS支持 |
| `MT_BAND4_DFS_SUPPORT` | 5445, 6811 | 4频段DFS |
| `CONFIG_RCSA_SUPPORT` | 5457 | RCSA支持 |
| `CONFIG_6G_SUPPORT` | 5502, 7943 | 6G支持 |
| `CONFIG_6G_AFC_SUPPORT` | 5505~5532 | AFC支持 |
| `GN_MIXMODE_SUPPORT` | 5579 | GN混合模式 |
| `DBDC_ONE_BAND_SUPPORT` | 5588 | DBDC单频段 |
| `CONFIG_DOT11V_WNM` | 5628 | 802.11v WNM |
| `BAND_STEERING` | 5638 | 频段引导 |
| `SINGLE_SKU_V2` | 5850 | 单SKU V2 |
| `CFG_SUPPORT_FALCON_MURU` | 5906, 7952 | Falcon MU-MIMO/MU-RU |
| `LINK_TEST_SUPPORT` | 5937 | 链路测试 |
| `RLM_CAL_CACHE_SUPPORT` | 5956 | RLM校准缓存 |
| `BACKGROUND_SCAN_SUPPORT` | 6273, 6600+ | 后台扫描 |
| `DFS_SDB_SUPPORT` | 6493 | DFS SDB |
| `AP_SCAN_SUPPORT` | 6589 | AP扫描 |
| `TXBF_SUPPORT` | 6682 | 发射波束成形 |
| `CFG_SUPPORT_MU_MIMO_RA` | 6715 | MU-MIMO RA |
| `DOT11_HE_AX` | 6781, 6786, 7996 | 802.11ax(HE) |
| `SYSTEM_LOG_SUPPORT` | 6882 | 系统日志 |
| `WDS_SUPPORT` | 6897 | WDS |
| `MBO_SUPPORT` | 6902 | MBO |
| `CONFIG_MAP_SUPPORT` | 6905 | MAP |
| `QOS_R1` / `QOS_R2` / `MAP_R5` | 6908-6944 | QoS相关 |
| `MSCS_PROPRIETARY` | 6947 | MSCS |
| `DSCP_PRI_SUPPORT` | 6966 | DSCP优先级 |
| `DPP_SUPPORT` | 6971 | DPP |
| `APCLI_SUPPORT` | 6985, 7287 | AP-Client |
| `IGMP_SNOOP_SUPPORT` | 6988 | IGMP监听 |
| `IDS_SUPPORT` | 6992 | IDS |
| `MWDS` | 6995 | MWDS |
| `MAC_REPEATER_SUPPORT` | 6998 | MAC中继 |
| `DFS_VENDOR10_CUSTOM_FEATURE` | 7091, 7106, 6378 | 厂商定制DFS |
| `WSC_AP_SUPPORT` | 7117 | WSC AP |
| `ROAMING_ENHANCE_SUPPORT` | 7288 | 漫游增强 |
| `ETH_CONVERT_SUPPORT` | 7390 | 以太网转换 |
| `DOT11R_FT_SUPPORT` | 7428, 7806 | 802.11r FT |
| `BT_APCLI_SUPPORT` | 7457 | BT APCLI |
| `BW_VENDOR10_CUSTOM_FEATURE` | 7465 | 带宽厂商定制 |
| `CONFIG_RA_PHY_RATE_SUPPORT` | 7569 | RA PHY速率 |
| `MCAST_RATE_SPECIFIC` | 7573 | 组播速率专用 |
| `MCAST_VENDOR10_CUSTOM_FEATURE` | 7589, 7660 | 组播厂商定制 |
| `WSC_INCLUDED` | 7710, 7804 | WSC包含 |
| `WSC_V2_SUPPORT` | 6222, 7776 | WSC V2 |
| `OCE_SUPPORT` | 7809 | OCE |
| `DOT11K_RRM_SUPPORT` | 7814 | 802.11k RRM |
| `SINGLE_SKU` | 7818 | 单SKU |
| `WOW_SUPPORT` / `NEW_WOW_SUPPORT` / `MT_WOW_SUPPORT` | 7837 | WoWLAN |
| `MICROWAVE_OVEN_SUPPORT` | 7872 | 微波炉检测 |
| `SNIFFER_SUPPORT` | 7879 | 嗅探器 |
| `FW_DUMP_SUPPORT` | 7900 | 固件dump |
| `INTERNAL_CAPTURE_SUPPORT` / `WIFI_SPECTRUM_SUPPORT` | 7909 | 内部捕获 |
| `VOW_SUPPORT` | 7921 | VoW |
| `FW_LOG_DUMP` | 7926 | FW日志dump |
| `MGMT_TXPWR_CTRL` | 7931 | 管理帧功率 |
| `DOT11V_MBSSID_SUPPORT` | 7936, 9044 | 802.11v多BSSID |
| `CFG_SUPPORT_FALCON_SR` | 7983 | Falcon空间复用 |
| `CFG_SUPPORT_FALCON_PP` | 8002 | Falcon前导码穿孔 |
| `ANTENNA_CONTROL_SUPPORT` | 8033 | 天线控制 |
| `ANDLINK_FEATURE_SUPPORT` | 8036 | Andlink |
| `ACK_CTS_TIMEOUT_SUPPORT` | 8039 | ACK/CTS超时 |
| `MLME_MULTI_QUEUE_SUPPORT` | 8042 | MLME多队列 |
| `PEAK_ENHANCE` | 8046, 8920 | 峰值增强 |
| `MLR_SUPPORT` | 8069 | MLR |
| `DFS_SLAVE_SUPPORT` | 8087 | DFS从属 |
| `WIFI_MD_COEX_SUPPORT` | 8105 | Wi-Fi MD共存 |

---

## 5. 同文件其他入口函数

### 5.1 `RTMPReadParametersHook` (line 9195~9223)

```
角色: L2 profile 读取钩子
流程:
  9195  NDIS_STATUS RTMPReadParametersHook(RTMP_ADAPTER *pAd)
  9202  src = get_dev_l2profile(pAd)          // 获取l2profile路径
  9204  if (!src || *src == '\0') return FAILURE
  9210  os_load_code_from_bin(pAd, &buffer, src, &buf_size)
  9212  if (buffer == NULL) return FAILURE
  9217  retval = RTMPSetProfileParameters(pAd, buffer)  ← 调用目标函数
  9220  os_free_mem(buffer)
  9222  return retval
```

### 5.2 `RTMPPreReadProfile` (line 9226~9253)

```
角色: 系统就绪前预读取配置
流程: 与RTMPReadParametersHook 结构相同
      但最后调用 RTMPSetPreProfileParameters (仅处理 MultiIntr)
```

### 5.3 `RTMPSetPreProfileParameters` (line 4512~4531)

```
角色: 预读取参数
当前仅处理: MultiIntr (ifdef MULTI_INTR_SUPPORT)
```

### 5.4 `load_physical_device_profile` (line 9270~9302)

```
角色: 物理设备配置加载
流程:
  9281  src = get_dev_profile_path(ph_dev_obj)
  9289  os_load_code_from_bin(NULL, &buffer, src, &buf_size)
  9296  rtmp_read_physical_device_parms(ph_dev_obj, buffer)  ← 调用物理设备参数解析
```

### 5.5 `rtmp_read_physical_device_parms` (line 8764~9144)

```
角色: 物理设备级参数解析 (与 RTMPSetProfileParameters 互补)
输入: ph_dev_obj (void*) → pBuffer (RTMP_STRING*)
处理: BN_profile_path, E2pAccessMode, MacAddress[0/1/2], LocalMaxTxPwrBW*,
      WHNAT, RxEnhanceEn, ThreeWire, BandNum, BandEnabled, MLO配置,
      WtblDupNum, TestModeEn, MacAddrAdj, Dot11vHostDupBcn, SwStaEnable,
      RRO timeout, RSSMAP, EDCCARegion
```

---

## 6. 外部依赖模块清单

| 模块 | 头文件/源文件 | 接入方式 | 依赖强度 |
|------|-------------|---------|---------|
| **hdev (Hardware Device)** | `hdev/hdev.h` | `hc_*()` API / `pAd->hdev_ctrl` | 强依赖 — 几乎每个功能都经此访问硬件能力 |
| **physical_device** | `struct physical_device *ph_dev` | `PD_*` 宏系列 | 强依赖 — 物理设备属性 |
| **OS 抽象层** | `rt_config.h` | `os_alloc/free_mem`, `os_str_tol`, `NdisMove*` | 强依赖 — 内存/字符串/调试 |
| **wifi_dev** | wifi_dev 模块 | `wlan_config_get_*`, `get_wdev_*`, `HcGetBandByWdev` | 强依赖 — wdev属性访问 |
| **chip_cap / chip_ops / arch_ops** | hdev 子模块 | 结构体指针 + 函数指针表 | 强依赖 — 芯片能力查询 |
| **AFC** | 本文件 + 外部 | `afc_update_*()` API | 条件依赖 (CONFIG_6G_AFC_SUPPORT) |
| **WSC** | 本文件 + 外部 | `rtmp_read_wsc_*`, `RT_CfgSetWscPinCode` | 条件依赖 (WSC_INCLUDED) |
| **DFS** | 外部 | `ZeroWait_DFS_*`, `UPDATE_MT_ZEROWAIT_*` | 条件依赖 (MT_DFS_SUPPORT) |
| **OWE/SME/MBO/MAP** | 外部 | `Read*ParameterFromFile` 系列 | 条件依赖 |

---

## 7. 边界状态总结

### 7.1 成功路径

```
RTMPSetProfileParameters → 解析全部参数 → free tmpbuf → return NDIS_STATUS_SUCCESS
```

### 7.2 失败路径

```
RTMPSetProfileParameters 
  → os_alloc_mem 失败 → return NDIS_STATUS_FAILURE     (5068)
```

**注意**: 函数内部不检查 `RTMPGetKeyParameter` 返回值(除少数例外)，不中断流程。  
参数解析错误仅打印日志，不阻止后续处理。

### 7.3 内存生命周期

```
5066  os_alloc_mem(..., &tmpbuf, MAX_PARAM_BUFFER_SIZE)
       ↓
5078~8146  所有参数解析 (使用 tmpbuf)
       ↓
8148  os_free_mem(tmpbuf)
       ↓
8149  return NDIS_STATUS_SUCCESS
```

tmpbuf 在整个函数体生命周期内有效。

---

## 8. 有条件声明但无定义/外部定义的函数

以下函数在 cmm_profile.c 中被调用但定义在其他文件中，需追溯外部定义：

| 函数 | 可能的外部位置 |
|------|-------------|
| `RTMPWirelessModeCfg` | cmm_wireless.c 或类似 |
| `RTMPSetCountryCode` | cmm_country.c 或类似 |
| `RTMPDtimPeriodCfg` | cmm_bcn.c 或类似 |
| `RTMPOldBWCfg` | cmm_dfs.c 或类似 |
| `MTSetChGrp` | cmm_ch.c 或类似 |
| `auto_ch_select_set_cfg` / `acs_*` | cmm_acs.c 或类似 |
| `edcca_mode_set_cfg` | cmm_edcca.c |
| `RT_CfgSetMacAddress` | cmm_cfg.c |
| `RT_CfgSetCountryRegion` | cmm_cfg.c |
| `CfgSetFreqList` | cmm_cfg.c |
| `ReadSecurityParameterFromFile` | cmm_security.c |
| `WNM_ReadParametersFromFile` | wnm.c |
| `Oce_read_parameters_from_file` | oce.c |
| `RRM_ReadParametersFromFile` | rrm.c |
| `FT_rtmp_read_parameters_from_file` | ft.c |
| `BndStrgSetProfileParam` | band_steering.c |
| `ParseChPriority` | cmm_ch.c |
| `ParseForbidBW40` | cmm_ch.c |
| `Set_WOW_*` 系列 | wow.c |
| `set_sniffer_mode` | sniffer.c |
| `ZeroWait_DFS_Pre_Assign_Next_Target_Channel` | mt_dfs.c |
| `SrProfile*` 系列 | sr.c |
| `pp_profile_pp_en` | pp.c |
| `bss_color_profile_enable` | he.c |
| `HcGetBandByWdev` | hdev 模块 |
| `get_curr_wdev` | wifi_dev 模块 |
| `wlan_config_get_ht_bw/vht_bw/ch_band` | wifi_dev 模块 |
| `ApCfg_Set_PerMbssMaxStaNum_Proc` | ap_cfg.c |
| `XT_CfgSetWscPinCode` | wsc.c |
| `ConfigVlanTxPolicy/RxPolicy` | vlan 模块 |
| `QoS_Init_DSCP2UP_Mapping` | qos.c |
| `afc_update_*` 系列 | afc.c |
| `read_red_parms_from_file` | red.c 或类似 |
| `read_peak_adjust_cfg_from_file` | peak.c |
| `rtmp_read_coex_param_from_file` | coex.c |
| `read_ap_eht_config_from_file` / `read_sta_eht_config_from_file` | eht.c |
| `rtmp_read_dot11v_mbssid_cfg_from_file[_ext]` | dot11v.c |
| `rtmp_read_quick_channel_switch_parms_from_file` | cmm_quick_switch.c |
| `Set_EthConvertMode_Proc` / `Set_EthCloneMac_Proc` | eth_convert.c |
| `AsicSetReptFuncEnable` | asic 模块 |
| `hc_get_chip_wtbl_max_num` | hdev 模块 |

---

## 9. 关键发现

### 9.1 整体架构

`RTMPSetProfileParameters` 是一个巨大的配置分发器（约3100行），内部无子函数调用层次，所有配置参数在 `do { } while (0)` 内顺序解析。这是典型的 **"神函数"** (God Function) 模式。

### 9.2 调用模式

```
[外部模块]
    ↓ 调用 RTMPSetProfileParameters(pAd, buffer)
[RTMPSetProfileParameters]
    ├── hc_*() — 硬件抽象层 (hdev)
    ├── RTMPGetKeyParameter() — 约200次键值提取
    ├── RTMP*Cfg() — 本文件配置函数
    ├── read_*_from_file() — 模块专用参数读取
    ├── xxx_ReadParametersFromFile() — 外部模块参数读取
    └── arch_ops->fn() — 函数指针调用
```

### 9.3 条件编译复杂度

- **约 80+ 个 `#ifdef` 开关** 控制不同功能模块的编译
- 每个 `#ifdef` 包裹的代码块可能完全独立，也可能依赖前置配置
- 没有统一的配置依赖关系图

### 9.4 `rtmp_read_physical_device_parms` 的分离

Line 8764~9144 的函数处理的是**物理设备级**参数（MLO、功率、MAC地址等），与 `RTMPSetProfileParameters` 处理的**适配器级**参数互补。两者使用不同的对象类型（`ph_dev` vs `pAd`）。

---

## 10. 未解决问题

1. **函数指针注册位置**: `arch_ops->arch_txpower_boost_profile` 的实际实现和注册位置需追溯 hdev 初始化代码
2. **`hc_get_chip_cap` 返回值**: 函数内直接 `cap = hc_get_chip_cap(pAd->hdev_ctrl)`，未检查 NULL
3. **循环补全**: `do { ... } while (0)` 内部未使用 `break`，全部 200+ 个参数无条件顺序执行

---

*本报告仅覆盖 `cmm_profile.c` 文件内追溯，跨文件函数的外部定义需进一步排查。*
