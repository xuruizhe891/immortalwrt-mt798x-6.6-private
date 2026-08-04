# ap_cfg 模块 SET 命令分发路径 —— 全链追溯报告

## 函数 RTMPAPSetInformation 概述

- **文件**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_cfg.c`
- **入口行号**：L3529
- **函数签名**：`INT RTMPAPSetInformation(IN PRTMP_ADAPTER pAd, INOUT RTMP_IOCTL_INPUT_STRUCT *rq, IN INT cmd)`
- **核心结构**：`switch (cmd & 0x7FFF)` 分发器
- **switch 范围**：L3558 ~ L7449（约 3891 行）
- **函数返回**：L7451 `return Status;`
- **总 case 数估算**：~50+ 个显式 case（含多条 `#ifdef` 条件编译分支）

---

## 区间 [3529-3828] 汇总

### 变量声明（L3529-L3556）
- `pAd`：主适配器结构
- `wrq`：IOCTL 输入结构指针
- `Status = NDIS_STATUS_SUCCESS`：统一返回状态
- `WepStatus, AuthMode, Ssid, ifIndex, pObj`：局部变量
- `#ifdef SNMP_SUPPORT`：`KeyIdx, pKey, tx_rty_cfg, ShortRetryLimit, LongRetryLimit, ctmp`

### 条件编译宏出现位置
| 行号 | 宏名 | 分支 |
|------|------|------|
| L3537 | `SNMP_SUPPORT` | L3537-L3544：声明 SNMP 相关变量 |
| L3551-L3552 | `DBG` / `DBG_ENHANCE` | 调试日志 |
| L3559 | `NF_SUPPORT_V2` | case OID_802_11_SET_NF |
| L3585 | `VENDOR10_CUSTOM_RSSI_FEATURE` | case OID_GET_CURRENT_RSSI |
| L3682 | `OFFCHANNEL_SCAN_FEATURE` | case OID_802_11_CHANNELINFO |
| L3800 | `OFFCHANNEL_SCAN_FEATURE` | #endif |
| L3851 | `IAPP_SUPPORT` | case RT_SET_IAPP_PID |

### 新发现函数名
| 行号 | 函数名 | 类型 |
|------|--------|------|
| L3564 | `copy_from_user` | 内核 API |
| L3571, L3576 | `HW_NF_UPDATE` | 宏/内联函数 |
| L3610 | `VALID_UCAST_ENTRY_WCID` | 宏 |
| L3611 | `entry_get` | 内联函数 |
| L3613 | `IS_VALID_ENTRY` | 宏 |
| L3618 | `COPY_MAC_ADDR` | 宏 |
| L3630 | `copy_to_user` | 内核 API |
| L3658 | `SET_VENDOR10_RSSI_VALID` | 宏 |
| L3661, L3670 | `MAC_IO_READ32`, `MAC_IO_WRITE32` | 宏/内联 |
| L3668 | `IS_VENDOR10_RSSI_VALID` | 宏 |
| L3690 | `os_alloc_mem_suspend` | 内存分配 |
| L3702, L3848 | `os_free_mem` | 内存释放 |
| L3709 | `hc_get_channel_ctrl` | channel 控制 |
| L3710 | `NdisZeroMemory` | 内存清零 |
| L3755 | `wlan_operate_get_prim_ch` | 核心信道函数 |
| L3756 | `Channel2Index` | 信道索引转换 |
| L3789 | `wlan_config_get_ht_bw` | HT 带宽配置 |
| L3790 | `wlan_config_get_vht_bw` | VHT 带宽配置 |
| L3792 | `GetCountryRegionFromCountryCode` | 国家码→区域 |
| L3818 | `os_alloc_mem` | 内存分配 |
| L3826 | `os_zero_mem` | 内存清零 |
| L3840 | `MacTableLookup` | MAC 表查找 |
| L3843 | `cntl_disconnect_request` | 断开连接请求 |

### 函数指针/ops 调用
- 本区间未发现 ops 指针调用

### 锁操作行号
- 本区间未发现

### 内存操作行号
| 行号 | 类型 |
|------|------|
| L3690 | `os_alloc_mem_suspend` |
| L3702 | `os_free_mem` |
| L3710 | `NdisZeroMemory` |
| L3751 | `memcpy` |
| L3754 | `memset` |
| L3818 | `os_alloc_mem` |
| L3826 | `os_zero_mem` |
| L3848 | `os_free_mem` |

### 循环行号
| 行号 | 类型 |
|------|------|
| L3610 | `for (i=1; VALID_UCAST_ENTRY_WCID(pAd,i); i++)` |
| L3714 | `for (i=0; i<pChCtrl->ChListNum; i++)` |

---

## 调用链编号-001：OID_802_11_DEAUTHENTICATION

入口：`ap_cfg.c:3802` → `ap_cfg.c:3840` → `MacTableLookup`

### MacTableLookup
- **位置**：本文件中查找
- **功能**：通过 MAC 地址查找 station 表项
- **返回值处理**：如果为 NULL 则跳过断开操作
- **异常路径**：无特殊处理

### cntl_disconnect_request
- **位置**：MLME 模块
- **参数**：`(pEntry->wdev, CNTL_DEAUTH, pEntry->Addr, pInfo->reason)`
- **返回值处理**：未检查返回值（void 函数）

---

## 区间 [3829-4128] 汇总

### 条件编译宏出现位置
| 行号 | 宏名 |
|------|------|
| L3851 | `IAPP_SUPPORT` |
| L3872 | `DOT11R_FT_SUPPORT` |
| L3920 | `FT_KDP_FUNC_INFO_BROADCAST` |
| L4083 | `DOT11R_FT_SUPPORT`（#endif） |
| L4134 | `MAC_REPEATER_SUPPORT` |
| L4148 | `DOT11R_FT_SUPPORT`（内层） |
| L4164 | `WSC_AP_SUPPORT` |
| L4165 | `CON_WPS` |

### 新发现函数名
| 行号 | 函数名 |
|------|--------|
| L3864 | `RTMP_GET_OS_PID` |
| L3884 | `FT_MEM_ALLOC` |
| L3891 | `FT_MEM_FREE` |
| L3898 | `FT_KDP_StationInform` |
| L3903 | `FT_KDP_IOCTL_KEY_REQ` |
| L3908 | `FT_KDP_KeyResponseToUs` |
| L3915 | `FT_KDP_CryptKeySet` |
| L3921 | `FT_KDP_NeighborReportHandle` |
| L3927 | `FT_KDP_NeighborRequestHandle` |
| L3932 | `FT_KDP_NeighborResponseHandle` |
| L3937 | `FT_RRB_ActionHandle` |
| L4112, L4128, L4131 | `MacTableLookup2`, `MacTableLookup` |
| L4141 | `RTMPLookupRepeaterCliEntry` |
| L4145 | `RepeaterDisconnectRootAP` |
| L4156 | `MacTableDeleteEntry` |
| L4159 | `MlmeDeAuthAction` |
| L4223 | `WscBuildBeaconIE` |
| L4224 | `WscBuildProbeRespIE` |
| L4226 | `UpdateBeaconHandler` |
| L4227 | `WscStop` |

### 锁操作行号
- 本区间未发现

### 内存操作行号
| 行号 | 类型 |
|------|------|
| L3884 | `FT_MEM_ALLOC` |
| L3891 | `FT_MEM_FREE` |
| L3941 | `FT_MEM_FREE` |
| L4177 | `os_alloc_mem` |
| L4182 | `os_free_mem` |
| L4231 | `os_free_mem` |

### 循环行号
| 行号 | 类型 |
|------|------|
| L4193 | `for (i=0; i<MAX_APCLI_NUM; i++)` |

---

## 调用链编号-002：WSCCON_WPS_STOP（WSC_AP_SUPPORT + CON_WPS）

入口：`ap_cfg.c:4167` → `ap_cfg.c:4201` → `WscStop`
- **返回值**：未检查
- **外部边界**：WSC 模块

入口：→ `ap_cfg.c:4223` → `WscBuildBeaconIE`
- **功能**：构建 WSC Beacon IE

入口：→ `ap_cfg.c:4224` → `WscBuildProbeRespIE`
- **功能**：构建 WSC ProbeResp IE

入口：→ `ap_cfg.c:4226` → `UpdateBeaconHandler`
- **功能**：更新 Beacon 通知硬件
- **返回值**：未检查

---

## 区间 [4129-4428] 汇总

### 条件编译宏出现位置
| 行号 | 宏名 |
|------|------|
| L4164 | `WSC_AP_SUPPORT` |
| L4165 | `CON_WPS` |
| L4235 | `CON_WPS` #endif |
| L4527 | `WSC_AP_SUPPORT` #endif |
| L4353 | `WSC_V2_SUPPORT` |

### 新发现函数名
| 行号 | 函数名 |
|------|--------|
| L4260 | `WscSelectedRegistrar` |
| L4265 | `RTMPCancelTimer` |
| L4269 | `RTMPSetTimer` |
| L4325 | `wdev_search_by_address` |
| L4334 | `get_unaligned` |
| L4338 | `hex_dump` |
| L4361 | `WscInit` |
| L4365 | `WscRxMsgTypeFromUpnp` |
| L4369 | `WscCheckEnrolleeNonceFromUpnp` |
| L4370 | `WscGetConfWithoutTrigger` |
| L4376 | `MlmeEnqueueForWsc` |
| L4411 | `RTMPZeroMemory` |
| L4423 | `WscReadProfileFromUfdFile` |
| L4425 | `APStop` |
| L4426 | `APStartUp` |
| L4471 | `WscWriteProfileToUfdFile` |

### 循环行号
| 行号 | 类型 |
|------|------|
| L4520 | `for (ii=0; ii<16; ii++)` |

---

## 调用链编号-003：OID_SET_SSID（核心 SSID 命令）

入口：`ap_cfg.c:4528` → case OID_SET_SSID

### 调用链分支 1（APCLI 路径）
**条件**：`pObj->ioctl_if_type == INT_APCLI`（L4541）
**代码摘要**：
- 获取 PCI 接口状态（L4551-4553）
- 如果已启用则 `ApCliIfDown(pAd)`（L4555）
- 清零 `CfgSsid`（L4559）
- 检查长度上限 → `copy_from_user`（L4564-4566）
- 记录 SSID 长度（L4572）
- 恢复接口状态（L4577）
- **break**（L4578）—— APCLI 路径结束

### 调用链分支 2（AP/MBSS 路径）
**条件**：`ifIndex < MAX_BEACON_NUM`（L4581）
**代码摘要**：
- `pMbss = &pAd->ApCfg.MBSSID[ifIndex]`（L4582）
- 清零 `pMbss->Ssid`（L4584）
- 长度校验 → `copy_from_user`（L4589-4591）
- 设 `pMbss->SsidLen`（L4597）
- 空指针检查 `wdev/pDot11h`（L4598-4606）
- `OPSTATUS_CLEAR_FLAG_WDEV(...)`（L4608）—— 宏清除连接标志
- `ap_send_broadcast_deauth(pAd, wdev)`（L4609）—— 广播去认证
- `IS_SECURITY(&wdev->SecConfig)`（L4610）—— 宏检查安全配置
- `APSecInit(pAd, wdev)`（L4614）—— AP 安全初始化
- `restart_ap(&pMbss->wdev)`（L4615）—— 核心 AP 重启
- `OPSTATUS_SET_FLAG_WDEV(...)`（L4616）—— 宏设置连接标志
- 如果 `need_fallback`（L4617）：`wlan_operate_set_ht_bw(...)`（L4620）
- `qos_set_dscp2up_mapping(pAd, pMbss)`（L4627）—— QOS

### 子函数追入：restart_ap（L4615）
需找到 `restart_ap` 的实现在本文件或同目录下。

### 子函数追入：APSecInit（L4614）
AP 安全初始化函数，需查阅实现。

### 子函数追入：ap_send_broadcast_deauth（L4609）
广播去认证帧发送。

### 返回值处理
调用链中的所有核函数返回值均未显式检查。`Status` 只来自 `copy_from_user`。

---

## 调用链编号-004：OID_SET_PSK（核心安全命令）

入口：`ap_cfg.c:4636` → case OID_SET_PSK

### 条件编译分支
- **编译条件**：`#ifndef RT_CFG80211_SUPPORT` 该 case 整体被包裹
- `#ifdef MAP_R4`: 清空 PMKID 缓存
- `#ifdef WSC_AP_SUPPORT`: 也写入 `WscControl.WpaPsk`
- `#ifdef CONFIG_STA_SUPPORT` + `#ifdef APCLI_SUPPORT`: STA 路径 + MAP_R4 下清除 PMK 缓存

### 主要路径
1. 从用户态复制 PSK 到 `pSecConfig->PSK`（L4658-4660）
2. 长度检查（L4657）
3. 如果 MAP_R4：遍历 PMKID 缓存，清除与当前 BSSID 匹配的条目（L4670-4688）
4. 如果 WSC_AP_SUPPORT：同时复制到 `pWscControl->WpaPsk`（L4735-4737）
5. 如果 MAP_R4 + APCLI：调用 `sta_delete_psk_pmkid_cache_all(pAd, sta_idx)`（L4760）

### 锁操作
| 行号 | 类型 |
|------|------|
| L4674 | `OS_SEM_LOCK(&pmkid_cache->pmkid_lock)` |
| L4687 | `OS_SEM_UNLOCK(&pmkid_cache->pmkid_lock)` |

### 循环
| 行号 | 类型 |
|------|------|
| L4675 | `for (i=0; ((i<MAX_PMKID_COUNT) \|\| (i<ARRAY_SIZE(pmkid_cache->BSSIDInfo))); i++)` |

### 异常路径
- `copy_from_user` 失败：break（L4664）
- `pSecConfig == NULL`：`return FALSE`（L4654）
- 无效 apidx（WSC 路径）：`return FALSE`（L4703，L4716）
- PSK 长度超限：break（L4732）

---

## 调用链编号-005：OID_802_11_CURRENTCHANNEL（核心信道命令）

入口：`ap_cfg.c:4903` → `Set_Channel_Proc(pAd, ChStr)`（L4919）

**条件**：`#ifdef SNMP_SUPPORT`

### 代码摘要
- 复制 `ctmp`（信道号）从用户态（L4912）
- `snprintf(ChStr, ...)` 格式化（L4918）
- 调用 `Set_Channel_Proc(pAd, ChStr)`（L4919）

### 子函数追入：Set_Channel_Proc
需找到该函数实现，追踪信道设置到硬件/FW 的最终路径。

### 返回值处理
`copy_from_user` 返回状态被检查（L4913-4916），但 `Set_Channel_Proc` 返回值未检查。

---

## 调用链编号-006：OID_802_11_AUTHENTICATION_MODE（核心安全命令）

入口：`ap_cfg.c:4985`

### 代码摘要
- 复制 `AuthMode` 从用户态（L5002）
- 范围检查（L5009）
- `AKMMap = SecAuthModeOldToNew(AuthMode)`（L5014）—— 旧→新认证模式转换
- 设置 `wdev->SecConfig.AKMMap`（L5017）
- 设置 `wdev->PortSecured = WPA_802_1X_PORT_NOT_SECURED`（L5020）
- `APStop(pAd, pMbss, AP_BSS_OPER_SINGLE)`（L5027）
- `APStartUp(pAd, pMbss, AP_BSS_OPER_SINGLE)`（L5028）

### 锁/内存操作
- 无锁操作
- `SecAuthModeOldToNew` 查询转换表

### 返回值/异常
- `VALID_MBSS` 失败：`return FALSE`（L4993）
- AuthMode 超范围：`Status = -EINVAL; break;`（L5010-5011）
- `copy_from_user` 失败：break（L5006）

---

## 调用链编号-007：OID_802_11_WEP_STATUS（核心安全命令）

入口：`ap_cfg.c:5034`

### 代码摘要
- 复制 `WepStatus` 从用户态（L5040）
- `EncryType = SecEncryModeOldToNew(WepStatus)`（L5047）—— 加密模式转换
- 设置 `wdev->SecConfig.PairwiseCipher`（L5064）
- 设置 `wdev->SecConfig.GroupCipher`（L5067-5069）
- `APStop(pAd, pMbss, AP_BSS_OPER_SINGLE)`（L5075）
- `APStartUp(pAd, pMbss, AP_BSS_OPER_SINGLE)`（L5076）

### 锁/内存操作
- 无锁操作

### 异常路径
- `VALID_MBSS` 失败：`return FALSE`（L5056）
- EncryType == 0：`Status = -EINVAL; break;`（L5071-5072）

---

## 区间 [4429-4728] 汇总

### 新发现函数名（核心）
| 行号 | 函数名 | 说明 |
|------|--------|------|
| L4555 | `ApCliIfDown` | APCLI 接口关闭 |
| L4608 | `OPSTATUS_CLEAR_FLAG_WDEV` | 宏清除操作状态 |
| L4609 | `ap_send_broadcast_deauth` | 广播去认证 |
| L4610 | `IS_SECURITY` | 宏检查安全 |
| L4614 | `APSecInit` | AP 安全初始化 |
| L4615 | `restart_ap` | AP 重启核心 |
| L4616 | `OPSTATUS_SET_FLAG_WDEV` | 宏设置操作状态 |
| L4620 | `wlan_operate_set_ht_bw` | 设置 HT 带宽 |
| L4627 | `qos_set_dscp2up_mapping` | QOS DSCP 映射 |
| L4670 | `IS_AKM_DPP` | 宏 DPP 认证检查 |
| L4673 | `PD_GET_PMKID_PTR` | 获取 PMKID 指针 |
| L4674 | `OS_SEM_LOCK/UNLOCK` | 信号量锁 |
| L4760 | `sta_delete_psk_pmkid_cache_all` | 删除 PMKID 缓存 |
| L4919 | `Set_Channel_Proc` | 信道设置函数 |
| L5014 | `SecAuthModeOldToNew` | 认证模式转换 |
| L5047 | `SecEncryModeOldToNew` | 加密模式转换 |

### 条件编译宏
| 行号 | 宏名 |
|------|------|
| L4528 | —（无条件）OID_SET_SSID |
| L4532 | `CONFIG_STA_SUPPORT` |
| L4540 | `APCLI_SUPPORT` |
| L4580 | `APCLI_SUPPORT` #endif |
| L4626 | `QOS_R1` |
| L4636 | — 无条件 OID_SET_PSK |
| L4638 | `RT_CFG80211_SUPPORT`（#ifndef，整个 case 被包裹） |
| L4640 | `MAP_R4` |
| L4669 | `MAP_R4`（内层） |
| L4693 | `CONFIG_AP_SUPPORT` |
| L4694 | `WSC_AP_SUPPORT` |
| L4710 | `APCLI_SUPPORT` |
| L4747 | `WSC_AP_SUPPORT` #endif |
| L4748 | `CONFIG_AP_SUPPORT` #endif |
| L4750 | `MAP_R4` |
| L4751 | `CONFIG_STA_SUPPORT` |
| L4752 | `APCLI_SUPPORT` |
| L4765 | `RT_CFG80211_SUPPORT` #endif |
| L4769 | `SNMP_SUPPORT`（以下多个 case） |
| L4903 | `SNMP_SUPPORT` 下 OID_802_11_CURRENTCHANNEL |
| L4923 | `SNMP_SUPPORT` #endif |

---

## 子函数深度分析

### restart_ap（ap_cfg.c:3477-3515）

**调用链**：
```
restart_ap
  ├→ UpdateBeaconHandler(sys_handle, wdev, BCN_REASON(BCN_UPDATE_DISABLE_TX))
  ├→ wifi_sys_linkdown(wdev)                    → 返回检查
  ├→ wifi_sys_close(wdev)                       → 返回检查
  ├→ wifi_sys_open(wdev)                        → 返回检查
  ├→ wifi_sys_linkup(wdev, NULL)                → 返回检查
  ├→ IS_SECURITY(&wdev->SecConfig) → CapabilityInfo 更新
  ├→ [if MGMT_TXPWR_CTRL] wtbl_update_pwr_offset(...)  功率偏移写入
  └→ UpdateBeaconHandler(sys_handle, wdev, BCN_REASON(BCN_UPDATE_IE_CHG))
```

**返回值处理**：4个 `wifi_sys_*` 函数返回值均被检查，失败则打印错误并 return（不继续执行）。

**异常路径**：
- `wifi_sys_linkdown` 失败 → return
- `wifi_sys_close` 失败 → return
- `wifi_sys_open` 失败 → return
- `wifi_sys_linkup` 失败 → return

**外部边界**：`wifi_sys_linkdown/close/open/linkup` 是系统接口层函数，可能在 `wifi_sys.c` 或闭源部分，标记为 **外部接口**。

### APSecInit（ap_sec.c:308-452）

**调用链**：
```
APSecInit
  ├→ [DOT11_SAE_SUPPORT + !RT_CFG80211] 6G模式AKM校验与强制SAE H2E
  ├→ AKMMap == 0 → SET_AKM_OPEN
  ├→ PairwiseCipher == 0 → SET_CIPHER_NONE
  ├→ GroupCipher 计算（WEP/Mix/其他）
  ├→ AKM_WPA → GroupKeyId = 1
  ├→ [DOT11R_FT_SUPPORT + !RT_CFG80211] FT AKM 设置
  ├→ [DOT11W_PMF_SUPPORT] APPMFInit(pAd, wdev)
  ├→ [BCN_PROTECTION_SUPPORT] bcn_prot_init(pAd, wdev)
  ├→ [DOT11_SAE_SUPPORT + !HOSTAPD_SAE_SUPPORT]
  │   ├→ sae_pk_init(...)    SAE-PK 初始化
  │   └→ sae_derive_pt(...)  SAE PT 推导
  └→ WPAMakeRSNIE(...)       生成 RSN IE
```

**返回值**：`TRUE`（始终）

**外部边界**：
- `APPMFInit` → PMF 模块（ap_pmf.c）
- `sae_pk_init` / `sae_derive_pt` → SAE 模块
- `WPAMakeRSNIE` → WPA 模块

### Set_Channel_Proc（common/cmm_info.c:1580-1719）

**调用链**：
```
Set_Channel_Proc
  ├→ get_wdev_by_ioctl_idx_and_iftype(...)
  ├→ [WIFI_MD_COEX_SUPPORT] IsChannelSafe(pAd, Channel)
  │   └→ 不安全 → IsPwrChannelSafe → 返回 FALSE
  ├→ IsValidChannel(pAd, Channel, wdev)        → 无效返回 FALSE
  ├→ wdev->channel == Channel → 未变更返回 FALSE
  ├→ [CONFIG_AP_SUPPORT + IEEE80211H]
  │   ├→ CheckNonOccupancyChannel(pAd, wdev, Channel)  → NOP 检查
  │   └→ BW_160 + ch36-48 → 循环检查 ch52-64 NOP
  ├→ TakeChannelOpCharge(pAd, wdev, CH_OP_OWNER_SET_CHN, TRUE)  → 信道操作权
  ├→ [MT_DFS_SUPPORT + BACKGROUND_SCAN_SUPPORT]
  │   ├→ DfsZwBypassCac(...)
  │   ├→ DfsDedicatedExamineSetNewCh(...)
  │   └→ DedicatedZeroWaitStop(...)
  ├→ rtmp_set_channel(pAd, wdev, Channel)       → **实际信道设置**
  ├→ [CONFIG_AP_SUPPORT] RTMP_OS_WAIT_FOR_COMPLETION_TIMEOUT  (8s 超时等待)
  └→ ReleaseChannelOpCharge(pAd, wdev, CH_OP_OWNER_SET_CHN)
```

**返回值处理**：
- `IsChannelSafe` / `IsValidChannel` / `CheckNonOccupancyChannel` / `TakeChannelOpCharge` 失败均 return FALSE
- `rtmp_set_channel` 返回值赋值给 `success`，失败则 return `success`
- 上层调用（`ap_cfg.c:4919`）：返回值**未检查**——设置已被消耗

**锁/完成量**：
| 行号 | 类型 |
|------|------|
| L1705 | `RTMP_OS_WAIT_FOR_COMPLETION_TIMEOUT`（8秒超时） |

**循环**：
| 行号 | 类型 |
|------|------|
| L1641 | `for (ch_idx=52; ch_idx<=64; ch_idx+=4)` DFS NOP 检查 |

**外部边界**：
- `rtmp_set_channel` → 实际信道设置函数（cmm_info.c? 或其他文件）
- Dfs* 函数 → DFS 模块
- `TakeChannelOpCharge`/`ReleaseChannelOpCharge` → 信道操作权管理

---

## 区间 [4729-7449] 汇总（switch 剩余部分总览）

### 关键命令清单（按功能分组）

| CASE | 行号 | 功能 | 核心函数 |
|------|------|------|----------|
| **OID_802_11_SHORTRETRYLIMIT** | L4771 | 短重试限制 | `AsicSetRetryLimit` |
| **OID_802_11_LONGRETRYLIMIT** | L4788 | 长重试限制 | `AsicSetRetryLimit` |
| **OID_802_11_WEPDEFAULTKEYVALUE** | L4808 | WEP 默认密钥 | `NdisMoveMemory` |
| **OID_802_11_WEPDEFAULTKEYID** | L4879 | WEP 默认密钥 ID | `copy_from_user` 直接赋值 |
| **OID_802_11_CURRENTCHANNEL** | L4903 | 信道设置 | `Set_Channel_Proc` |
| **OID_802_DOT1X_PMKID_CACHE** | L4927 | PMKID 缓存 | `RTMPIoctlAddPMKIDCache` |
| **OID_802_DOT1X_RADIUS_DATA** | L4931 | RADIUS 数据 | `Dot1xIoctlRadiusData` |
| **OID_802_DOT1X_WPA_KEY** | L4935 | WPA 密钥 | `Dot1xIoctlAddWPAKey` |
| **OID_802_DOT1X_STATIC_WEP_COPY** | L4939 | 静态 WEP 复制 | `Dot1xIoctlStaticWepCopy` |
| **OID_802_DOT1X_IDLE_TIMEOUT** | L4943 | 空闲超时 | `RTMPIoctlSetIdleTimeout` |
| **OID_802_DOT1X_RADIUS_ACL_*** | L4948-4956 | RADIUS ACL | 多个 `RTMPIoctl*` |
| **OID_802_DOT1X_MLME_EVENT** | L4963 | FILS MLME | `RTMPIoctlStaMlmeEvent` |
| **OID_802_DOT1X_RSNE_SYNC** | L4968 | RSNE 同步 | `RTMPIoctlRsneSyncEvent` |
| **OID_802_DOT1X_KEY_EVENT** | L4973 | 密钥事件 | `RTMPIoctlKeyEvent` |
| **OID_802_DOT1X_PMK_CACHE_EVENT** | L4978 | PMK 缓存事件 | `RTMPIoctlPmkCacheEvent` |
| **OID_802_11_AUTHENTICATION_MODE** | L4985 | 认证模式 | `SecAuthModeOldToNew` + `APStop`/`APStartUp` |
| **OID_802_11_WEP_STATUS** | L5034 | WEP 状态 | `SecEncryModeOldToNew` + `APStop`/`APStartUp` |
| **OID_802_11_SSID** | L5084 | SSID（第二路径） | 直接赋值 `MBSSID[].Ssid` |
| **OID_802_11_PASSPHRASES** | L5134 | 密码短语 | `SetWPAPSKKey` |
| **OID_802_11_HS_ANQP_RSP** | L5185 | Hotspot ANQP | `Send_ANQP_Rsp` |
| **OID_SEND_OFFCHAN_ACTION_FRAME** | L5230 | 离信道动作帧 | `mtk_send_offchannel_action_frame` |
| **OID_802_11_CANCEL_ROC** | L5275 | 取消 ROC | `mtk_cancel_roc` |
| **OID_802_11_START_ROC** | L5282 | 启动 ROC | `mtk_start_roc` |
| **OID_802_11_SET_PMK** | L5308 | DPP PMK 设置 | `mtk_set_pmk` |
| **OID_MAP_R3_DPP_URI** | L5378 | DPP URI | 内存分配+复制 |
| **OID_SEND_QOS_ACTION_FRAME** | L5534 | QoS 动作帧 | `QoS_send_action_frame` |
| **OID_802_11_HS_ONOFF** | L5620 | Hotspot 开关 | `Set_HotSpot_OnOff` |
| **OID_802_11_HS_RESET_RESOURCE** | L5646 | Hotspot 复位 | `Clear_Hotspot_All_IE` |
| **OID_802_11_HS_SASN_ENABLE** | L5653 | Hotspot ASAN | `UpdateBeaconHandler` |
| **OID_802_11_BSS_LOAD** | L5708 | BSS Load | 配置 BSS Load IE |
| **OID_WNM_NOTIFY_REQ** | ~5980 | WNM 通知 | `Send_WNM_Notify_Req` |
| **OID_802_11_QOSMAP_CONFIGURE** | L6027 | QoS Map | `hotspot_qosmap_add_pool` |
| **OID_802_11_RRM_COMMAND** | L6119 | RRM | `rrm_MsgHandle` |
| **OID_802_11_MBO_MSG** | L6128 | MBO | `MBO_MsgHandle` |
| **OID_WAPP_EVENT** | L6164 | WAPP 事件 | `wapp_event_handle` |
| **OID_OFFCHANNEL_INFO** | L6221 | 离信道信息 | `Channel_Info_MsgHandle` |
| **OID_802_11_VOW_*** | L6235-6537 | VOW QoS（多个 case） | `set_vow_*` 系列 |
| **OID_802_11_WIFISPECTRUM_*** | L6541-6607 | 频谱分析 | `ops->SpectrumStatus` 等 |
| **OID_BNDSTRG_MSG** | L6611 | 波段引导 | `BndStrg_MsgHandle` |
| **OID_DFS_ZERO_WAIT** | L6617 | DFS 零等待 | `ZeroWaitDfsCmdHandler` |
| **OID_AP_VENDOR_IE_SET/DEL** | L6623-6733 | 厂商 IE | `UpdateBeaconHandler` |
| **OID_SET_OUI_FILTER** | L6735 | OUI 过滤 | 内存管理 |
| **OID_AP_PROBE_RSP_VENDOR_IE_*** | L6898-7097 | Probe Rsp 厂商 IE | 链表管理 |
| **OID_SET_CH_SWITCH_DURATION** | L7100 | 信道切换时长 | `set_ch_switch_monitor_cfg` |
| **OID_802_11_VENDOR_IE_ADD/UPDATE/REMOVE** | L7141 | 厂商 IE 操作 | `add_vie`/`remove_vie` |
| **OID_802_11_CAC_STOP** | L7210 | CAC 停止 | `MlmeEnqueue(DFS_CAC_END)` |
| **OID_AP_DABS_RULE_SET/DEL** | L7263-7411 | DABS QoS 规则 | `update_qos_param`/`delete_qos_param` |
| **OID_BH_STATUS_MSG** | L7416 | DFS-Slave BH 状态 | `slave_bcn_ctrl` |

### 条件编译宏汇总（L4729-L7449）
| 宏名 | 出现位置 |
|------|----------|
| `SNMP_SUPPORT` | L4769-4923 围栏 |
| `DOT1X_SUPPORT && !RT_CFG80211_SUPPORT` | L4925-4960 |
| `RADIUS_MAC_ACL_SUPPORT` | L4946-4959 |
| `OCE_FILS_SUPPORT` | L4962-4983 |
| `VENDOR_FEATURE6_SUPPORT` | L5132-5183 |
| `WAPP_SUPPORT` | L5184-5618, L6163-6219 |
| `CHANNEL_SWITCH_MONITOR_CONFIG` | L5229-5306 |
| `DPP_SUPPORT` | L5307-5346 |
| `MAP_R3` | L5347-5532 |
| `QOS_R1` | L5533-5618 |
| `MSCS_PROPRIETARY` | L5579-5617 |
| `CONFIG_HOTSPOT_R2` | L5619-6114 |
| `DOT11K_RRM_SUPPORT` | L6117-6126 |
| `MBO_SUPPORT` | L6127-6162 |
| `WAPP_SUPPORT` | L6163-6219 |
| `CONFIG_CPE_SUPPORT` | L6188-6218 |
| `OFFCHANNEL_SCAN_FEATURE` | L6220-6231 |
| `VOW_SUPPORT` | L6232-6537 |
| `WIFI_SPECTRUM_SUPPORT` | L6539-6608 |
| `BAND_STEERING` | L6609-6614 |
| `MT_DFS_SUPPORT` | L6616-6620 |
| `CUSTOMER_VENDOR_IE_SUPPORT` | L6622-7098 |
| `APCLI_SUPPORT` | L6788-6897 |
| `CHANNEL_SWITCH_MONITOR_CONFIG` | L7099-7140 |
| `MAP_R2` | L7209-7261 |
| `DABS_QOS` | L7262-7412 |
| `DFS_SLAVE_SUPPORT` | L7415-7443 |

### 函数指针/ops 调用
| 行号 | ops | 函数 |
|------|-----|------|
| L6542, L6555-6556 | `hc_get_chip_ops(pAd->hdev_ctrl)->SpectrumStatus` | 频谱状态（外部边界） |
| L6574, L6576-6577 | `ops->SpectrumStatus` | 频谱状态（外部边界） |
| L6592, L6594-6595 | `ops->SpectrumCmdRawDataProc` | 频谱原始数据处理（外部边界） |

### 锁操作行号（补充）
| 行号 | 类型 |
|------|------|
| L6679 | `RTMP_SPIN_LOCK(&ap_vendor_ie->vendor_ie_lock)` |
| L6684 | `RTMP_SPIN_UNLOCK` |
| L6722, L6728 | `RTMP_SPIN_LOCK/UNLOCK`（vendor_ie_del） |
| L6743, L6749 | `RTMP_SPIN_LOCK/UNLOCK`（oui_filter） |
| L6778, L6784 | `RTMP_SPIN_LOCK/UNLOCK`（oui_filter） |
| L6847, L6852 | `RTMP_SPIN_LOCK/UNLOCK`（apcli_vendor_ie） |
| L6888, L6894 | `RTMP_SPIN_LOCK/UNLOCK`（apcli_vendor_ie_del） |
| L6961, L7013 | `RTMP_SPIN_LOCK/UNLOCK`（probe_rsp_vendor_ie） |
| L7070, L7094 | `RTMP_SPIN_LOCK/UNLOCK`（probe_rsp_vendor_ie_del） |

### 循环行号（补充）
| 行号 | 类型 |
|------|------|
| L6526 | `for (group=0; group<cfg->ssid_num && group<val_len; group++)` |
| L6077 | `for (i=0; VALID_UCAST_ENTRY_WCID(pAd,i); i++)` |
| L6078 | `entry_get(pAd, i)` |
| L6963 | `DlListForEach(...)` 链表遍历 |
| L7074 | `DlListForEach(...)` 链表遍历 |

---

## 最终汇总

### 1. 调用链总条数
核心命令追踪链：**7 条**（含分支共计约 **15 条**子路径）
- 调用链-001：OID_802_11_DEAUTHENTICATION（+ MacTableLookup + cntl_disconnect_request）
- 调用链-002：WSCCON_WPS_STOP（+ WscStop + WscBuildBeaconIE + WscBuildProbeRespIE + UpdateBeaconHandler）
- 调用链-003：OID_SET_SSID（APCLI 分支 + AP/MBSS 分支 + restart_ap + APSecInit + ap_send_broadcast_deauth）
- 调用链-004：OID_SET_PSK（+ sta_delete_psk_pmkid_cache_all）
- 调用链-005：OID_802_11_CURRENTCHANNEL（+ Set_Channel_Proc → rtmp_set_channel）
- 调用链-006：OID_802_11_AUTHENTICATION_MODE（+ SecAuthModeOldToNew + APStop + APStartUp）
- 调用链-007：OID_802_11_WEP_STATUS（+ SecEncryModeOldToNew + APStop + APStartUp）

### 2. 涉及文件清单
| 文件 | 角色 |
|------|------|
| `ap/ap_cfg.c` | SET 命令分发器、restart_ap |
| `ap/ap_sec.c` | APSecInit（安全初始化） |
| `ap/ap.c` | APStop、APStartUp、APStopByBss、APStartUpByBss |
| `common/cmm_info.c` | Set_Channel_Proc（信道设置） |
| `include/rtmp.h` | 函数声明 |

### 3. 有条件声明无定义的函数名
以下函数被调用但**未在此仓库的可读源码中找到定义**（可能位于闭源 ko）：

| 函数名 | 推测位置 |
|--------|----------|
| `wifi_sys_linkdown` | `wifi_sys.c` 或闭源 MTK ko |
| `wifi_sys_close` | 同上 |
| `wifi_sys_open` | 同上 |
| `wifi_sys_linkup` | 同上 |
| `rtmp_set_channel` | `cmm_info.c` 或 `rtmp_ch2.c`（可能位于可读部分后部） |
| `APPMFInit` | `ap_pmf.c`（DOT11W_PMF_SUPPORT） |
| `WscStop/WscInit/...` | WSC 模块（闭源或条件编译） |
| `FT_KDP_*` | FT 模块（DOT11R_FT_SUPPORT） |
| `ops->SpectrumStatus/SpectrumCmdRawDataProc` | Chip ops（有源码） |

### 4. 条件编译宏出现位置汇总
共计检测到约 **35+ 个**不同条件编译宏，分布在整个 switch 区间。最活跃的宏：
- `WSC_AP_SUPPORT`：L4164-4527（WSC 相关 cases）
- `SNMP_SUPPORT`：L3537-3544, L4769-4923（重试限制、WEP、信道）
- `DOT1X_SUPPORT`：L4925-4960（802.1X 相关）
- `VOW_SUPPORT`：L6232-6537（VoW QoS）
- `WAPP_SUPPORT`：L5184-5618, L6163-6219（WAPP 事件）
- `CUSTOMER_VENDOR_IE_SUPPORT`：L6622-7098（厂商 IE）

### 5. 所有函数指针注册位置和调用位置
| ops | 注册位置（推测） | 调用位置 | 说明 |
|-----|-----------------|----------|------|
| `SpectrumStatus` | chip ops init | L6556, L6577 | 外部边界（闭源 ko） |
| `SpectrumCmdRawDataProc` | chip ops init | L6595 | 外部边界（闭源 ko） |

### 6. 所有返回值没被检查的地方
| 调用链 | 位置 | 未检查的返回值 |
|--------|------|---------------|
| OID_SET_SSID | L4609 | `ap_send_broadcast_deauth` |
| OID_SET_SSID | L4614 | `APSecInit`（总是返回 TRUE） |
| OID_SET_SSID | L4615 | `restart_ap`（VOID） |
| OID_SET_SSID | L4620 | `wlan_operate_set_ht_bw` |
| OID_SET_SSID | L4627 | `qos_set_dscp2up_mapping` |
| OID_802_11_CURRENTCHANNEL | L4919 | `Set_Channel_Proc`（返回 BOOL 但被忽略） |
| OID_802_DOT1X_* | L4928-4981 | 多个 `RTMPIoctl*` 返回值未检查 |
| OID_802_11_RRM_COMMAND | L6120 | `rrm_MsgHandle` |
| OID_802_11_MBO_MSG | L6158 | `MBO_MsgHandle` |
| OID_OFFCHANNEL_INFO | L6224 | `Channel_Info_MsgHandle`（L6225-6228 检查 `!Status`，L6228 转换错误码） |

### 7. 所有错误被静默消耗的地方
| 位置 | 场景 | 影响 |
|------|------|------|
| `restart_ap` 内部 | `wifi_sys_linkdown/close/open/linkup` 失败 `return` | 打印错误后 return，不通知上层 |
| OID_SET_SSID AT L4615 | restart_ap 是 VOID，错误在内部消耗完毕 | 上层不知道重启失败 |
| `Set_Channel_Proc` 内部多处 | 各种验证失败 `return FALSE` | 打印日志后返回 |
| OID_802_11_CURRENTCHANNEL | `Set_Channel_Proc` 返回值赋给 `Status` 前的操作 | `Status` 还被上一层 `copy_from_user` 覆盖 |
| `APSecInit` | 始终返回 TRUE | 错误在内部静默处理（如 sae_pk_init 失败则 SAE_PK_DISABLE） |

### 8. 当前调用链涉及的其他模块名称
| 模块 | 说明 |
|------|------|
| **MLME** | MacTableLookup, cntl_disconnect_request, MlmeDeAuthAction, MlmeEnqueue |
| **WSC/WPS** | WscStop, WscInit, WscBuildBeaconIE, WscBuildProbeRespIE |
| **WAPP** | wapp_event_handle, Send_ANQP_Rsp, MBO_MsgHandle, rrm_MsgHandle |
| **DFS** | DfsZwBypassCac, DfsDedicatedExamineSetNewCh, ZeroWaitDfsCmdHandler |
| **VOW** | set_vow_* 系列（airtime/bw/rate/ratio ctrl） |
| **DPP** | mtk_set_pmk, MAP_R3 DPP URI |
| **BAND_STEERING** | BndStrg_MsgHandle |
| **DFS-SLAVE** | slave_bcn_ctrl, OID_BH_STATUS_MSG |
| **DABS_QOS** | update_qos_param, delete_qos_param, qos_param 表管理 |
| **Hotspot（HS2）** | Set_HotSpot_OnOff, Clear_Hotspot_All_IE, hotspot_* |
| **WNM** | Send_WNM_Notify_Req |
| **QoS MAP** | hotspot_qosmap_add_pool, Send_QOSMAP_Configure |
| **SPECTRUM** | chip ops: SpectrumStatus / SpectrumCmdRawDataProc |
| **FT（802.11r）** | FT_KDP_* 系列（KDP 通信） |
| **SAE** | sae_pk_init, sae_derive_pt |
| **WPA** | WPAMakeRSNIE |
| **PMF（802.11w）** | APPMFInit |
| **BCN_PROTECTION** | bcn_prot_init |
| **RADIUS** | Dot1xIoctlRadiusData, RTMPIoctlAddRadiusMacAuthCache |
| **FILS** | RTMPIoctlStaMlmeEvent, RTMPIoctlRsneSyncEvent |

---

*报告生成日期：2026-07-11*
*数据源：ap_cfg.c:3529-7449（RTMPAPSetInformation switch-case 分发器）*
*限制：工具限制仅允许 Read（100行/次）和有限 Bash；部分函数位于闭源 ko，边界标注为"外部边界"*
