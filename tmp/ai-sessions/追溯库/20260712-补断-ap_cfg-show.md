# 补断 — ap_cfg SHOW 分发器追溯

## 追溯范围

从 `iwpriv ra0 show <cmd>` 的用户空间入口 → kernel ioctl → `RTMPAPPrivIoctlShow` → SHOW 表匹配 → handler 分发 → 内核/硬件边界。

---

## 1. 调用链总览

### 调用链 1：用户态 → 内核 IOCTL → RTMPAPPrivIoctlShow

```
iwpriv ra0 show stainfo
  → do_ioctl (kernel net/core)
  → mtk_ioctl (驱动注册的 do_ioctl)
  → RTMPAPPrivIoctlShow (ap_cfg.c:3294)
```

**RTMPAPPrivIoctlShow** (`ap_cfg.c:3294-3365`)

```
入口: ap_cfg.c:3294 → 3298-3365
函数签名:
  INT RTMPAPPrivIoctlShow(
    IN RTMP_ADAPTER *pAd,
    IN RTMP_IOCTL_INPUT_STRUCT *pIoctlCmdStr)

调用者代码摘要:
  os_alloc_mem(NULL, &buf, len+1);              // L3303
  if (!buf) return -ENOMEM;                     // L3305-3306
  copy_from_user(buf, ptr, len);                // L3308
  buf[len] = 0;                                 // L3314
  while ((this_char = strsep(&tmp, ","))) {      // L3318 — 逗号分隔多命令
    if (!*this_char) continue;                  // L3319-3320
    value = strchr(this_char, '=');              // L3323 — 查找 '=' 后的值
    for (PRTMP_PRIVATE_AP_SHOW_PROC =            // L3342
         RTMP_PRIVATE_AP_SHOW_SUPPORT_PROC;
         PRTMP_PRIVATE_AP_SHOW_PROC->name;
         PRTMP_PRIVATE_AP_SHOW_PROC++) {
      if (rtstrcasecmp(this_char,                // L3344
          PRTMP_PRIVATE_AP_SHOW_PROC->name)) {
        if (!PRTMP_PRIVATE_AP_SHOW_PROC->        // L3345
            set_proc(pAd, value))
          Status = -EINVAL;                      // L3347
        break;                                   // L3350
      }
    }
    if (PRTMP_PRIVATE_AP_SHOW_PROC->name == NULL) // L3354 — 未匹配
      Status = -EINVAL, break;                   // L3356-3360
  }
  os_free_mem(buf);                              // L3363
  return Status;                                 // L3364
```

**返回值处理：**
- `-ENOMEM`: os_alloc_mem 失败（L3306）
- `-EFAULT`: copy_from_user 失败（L3310）
- `-EINVAL`: handler 返回 FALSE（L3347）或命令未匹配（L3356）
- `NDIS_STATUS_SUCCESS`: 所有 handler 都返回 TRUE

**关键变量：**
- `PRTMP_PRIVATE_AP_SHOW_PROC`: 全局指针变量，指向 SHOW 表（`ap_cfg.c:3102`）
- `RTMP_PRIVATE_AP_SHOW_SUPPORT_PROC[]`: SHOW 命令表（`ap_cfg.c:2592-3097`）
- `Status`: 累计状态，最终返回，但循环不会在失败时提前退出

**异常路径：**
- 任意 token handler 返回 FALSE → Status=-EINVAL 但不 break 循环，继续处理后续 token
- 未匹配命令 → Status=-EINVAL + break 跳出 while
- 注意：`Status` 会被后续成功 token 覆盖为 NDIS_STATUS_SUCCESS（bug？）

---

### 调用链 2：SHOW 表结构

**表类型定义**（`ap_cfg.h:458-461`）：
```c
struct PRIVATE_SHOW_PROC {
    RTMP_STRING *name;        // 命令名，如 "stainfo"
    INT (*set_proc)(          // handler 函数指针
        RTMP_ADAPTER *pAd,
        RTMP_STRING *arg);
};
```

**全局指针**（`ap_cfg.c:3101-3102`）：
```c
struct PRIV_SET_PROC    *PRTMP_PRIVATE_AP_SET_PROC  = RTMP_PRIVATE_AP_SUPPORT_PROC;
struct PRIVATE_SHOW_PROC *PRTMP_PRIVATE_AP_SHOW_PROC = RTMP_PRIVATE_AP_SHOW_SUPPORT_PROC;
```

extern 声明在 `ap_cfg.h:463-466`。

**SHOW 表定义**（`ap_cfg.c:2592-3097`），终止符 `{NULL,}` 在 L3097。

SET 表定义（`ap_cfg.c:803-2533`），终止符 `{NULL,}` 在 L2533。

---

### 调用链 3：stainfo → Show_MacTable_Proc（最常用路径）

```
ap_cfg.c:2597  {"stainfo", Show_MacTable_Proc}
  → cmm_info.c:12469 Show_MacTable_Proc(RTMP_ADAPTER *pAd, RTMP_STRING *arg)
```

**Show_MacTable_Proc**（`cmm_info.c:12469-12551`）：
```
if arg 为 NULL 或空:
  → dump_mac_table(pAd, ENTRY_CLIENT, FALSE)

if arg 包含 "rate:N":
  → entrytb_traversal(pAd, traversal_func_dump_entry_rate_by_aid, &aid)
    → mgmt_entrytb.c:3161 — 遍历 MAC_TABLE_ENTRY，回调打印 aid 匹配的条目速率
  return

if arg 包含 "psm:N":
  → entrytb_traversal(pAd, traversal_func_dump_entry_psm_by_aid, &aid)
    → mgmt_entrytb.c:2847 — 遍历，打印匹配条目的 PSM 睡眠信息
  return

if arg 包含 "bss:N":
  → entrytb_traversal(pAd, traversal_func_dump_entry_associated_to_bss, &bss_search)
    → mgmt_entrytb.c:2565 — 遍历，打印关联到指定 BSSIDX 的条目
  return

否则:
  → dump_mac_table(pAd, ent_type, FALSE)
```

**dump_mac_table**（`cmm_info.c:11899-12467`，static，568 行）：
```
for (i = 1; VALID_UCAST_ENTRY_WCID(pAd, i); i++)    // L11963
  pEntry = entry_get(pAd, i);                        // L11964
  
  if (ent_type == ENTRY_NONE)   → dump all 非 ENTRY_NONE
  else                          → 过滤匹配 ent_type && SST_ASSOC
  
  对每个 entry 打印:
  MAC | MODE | AID | WCID | BSS/BN | PSM | WMM | MIMOPS
  RSSI0/1/2/3 | SNR0/1/2/3 | PhMd(T/R) | BW(T/R) | MCS(T/R)
  SGI(T/R) | STBC(T/R) | Idle | Rate(T/R)
  
  关键内联调用:
  Get_All_Connected_Sta_Rate(pAd, ent_type)         // L11960
  entry_get(pAd, i)                                 // L11964
  rtmp_get_rssi(pAd, wcid, rssi, rssi_len)          // L12025
  UniCmdPerStaGetSNR(pAd, wcid, u1Snr)              // L12041
  MtCmdGetTxStatistic(..., wcid, ...)               // L12076
  Get_Connected_Sta_RxRate(..., wcid, ...)           // L12101
  MtCmdPhyGetRxRate(..., wcid, ...)                  // L12102 (fallback)
  get_rate_he / get_rate_eht / getRate               // L12248-12275
  get_phymode_str / get_bw_str / get_bw_str_stainfo  // 格式化
  HcGetBandByWdev(pEntry->wdev)                     // L11996
```

**边界标注：**
- `entry_get(pAd, i)` → 访问 `pAd->MacTab.Content[i]`（软件 entry 表）
- `MtCmdGetTxStatistic` → 发送 FW 命令 `CMD_FWCMD` 获取 TX 统计
- `MtCmdPhyGetRxRate` → 发送 FW 命令获取 PHY RX 速率（FW 接口）
- `UniCmdPerStaGetSNR` → 发送 FW 命令获取 SNR
- 之后所有 snprintf 拼接 → 最终由 `MTWF_PRINT` → `printk` 输出到 kernel log

---

### 调用链 4：peerinfo → show_stainfo_proc

```
ap_cfg.c:2670  {"peerinfo", show_stainfo_proc}
  → cmm_info.c:13470 show_stainfo_proc(RTMP_ADAPTER *pAd, RTMP_STRING *arg)
```

**show_stainfo_proc**（`cmm_info.c:13470-13623`）：
```
arg = MAC 地址 (格式 XX:XX:XX:XX:XX:XX)
rstrtok(arg, ":") 解析 → AtoH 转二进制  → L13484-13493

MacTableLookup(pAd, mac_addr)    // AP 模式, L13503
MacTableLookup2(pAd, mac_addr)   // STA 模式, L13507
if (!pEntry) return FALSE        // L13510-13511

打印: EntryType, MaxPhyMode, BW, DataRate, MCS, SGI, STBC
打印: AID, BSS, PSM, WMM, RSSI0/1/2, PhMd, BW, MCS, SGI, STBC, Idle, Rate

tr_entry = tr_entry_get(pAd, pEntry->wcid)   // L13577
打印: EntryType, HookingWdev, FuncTd, WCID, TxRx features

for (i = 0; i < WMM_QUE_NUM; i++):            // L13601
  RTMP_IRQ_LOCK(&tr_entry->txq_lock[i])       // L13602 — 自旋锁
  打印 tx_queue 信息
  RTMP_IRQ_UNLOCK                             // L13610

RTMP_IRQ_LOCK(&tr_entry->ps_queue_lock)       // L13613 — 自旋锁
打印 ps_queue 信息
RTMP_IRQ_UNLOCK                               // L13620
return TRUE
```

**边界标注：**
- `MacTableLookup` → 遍历 `pAd->MacTab.Content[]` 软件表
- `MacTableLookup2` → 遍历 STA 模式的 entry 表
- `tr_entry_get` → 获取 `pAd->tr_entry[wcid]`
- 自旋锁 `RTMP_IRQ_LOCK/UNLOCK` 保护 tx/ps 队列 → L13602, L13613

---

### 调用链 5：entrytb_traversal（通用遍历框架）

```
mgmt_entrytb.c:3161
UINT32 entrytb_traversal(struct _RTMP_ADAPTER *ad,
                         entrytb_traversal_func func,
                         void *cookie)

for (i = 0; VALID_UCAST_ENTRY_WCID(ad, i); i++)  // L3168
  entry = entry_get(ad, i)                        // L3169
  if (!IS_ENTRY_CLIENT(entry)) continue           // L3171-3172
  result = func(entry, cookie)                    // L3174
  if (result == TRUE) break                       // L3181-3182
return result                                     // L3185
```

**遍历回调函数**（均在 `mgmt_entrytb.c`）：

| 函数名 | 行号 | 用途 |
|---|---|---|
| `traversal_func_dump_entry_rate_by_aid` | ~2790 | 按 AID 打印速率信息 |
| `traversal_func_dump_entry_psm_by_aid` | 2847 | 按 AID 打印 PSM 睡眠信息 |
| `traversal_func_dump_entry_associated_to_bss` | 2565 | 按 BSSIDX 打印关联条目 |

---

### 调用链 6：其他重要 SHOW handler

| 命令名 | Handler | 位置 | 说明 |
|---|---|---|---|
| wtbl | `show_wtbl_proc` | 待查 (MT_MAC) | 打印 WTBL 表 |
| psinfo | `Show_PSTable_Proc` | 待查 (MT_MAC) | 打印 PS 表 |
| mibinfo | `show_mib_proc` | 待查 (MT_MAC) | 打印 MIB 统计 |
| secinfo | `Show_APSecurityInfo_Proc` | 待查 | 打印安全配置 |
| scan_table | `Show_ScanTable_Proc` | ap_cfg.c:2542 | 打印扫描结果 |
| sta_tr | `Show_sta_tr_proc` | 待查 | 打印 STA TR 信息 |
| devinfo | `show_devinfo_proc` | cmm_info.c:13626 | 打印设备信息 |
| e2pinfo | `show_e2pinfo_proc` | 待查 | 打印 EEPROM |
| amsduinfo | `show_amsdu_proc` | 待查 (MT_MAC) | 打印 AMSDU 信息 |
| wmm_info | `show_wmm_info` | 待查 | 打印 WMM |
| channelinfo | `ShowChCtrl` | 待查 | 打印信道控制 |
| driverinfo | `show_driverinfo_proc` | 待查 | 打印驱动信息 |

---

## 2. 涉及文件清单

| 文件 | 路径 | 行号范围 |
|---|---|---|
| ap_cfg.c | `package/.../mt_wifi/ap/ap_cfg.c` | 803-3365, 2592-3102 |
| ap_cfg.h | `package/.../include/ap/ap_cfg.h` | 455-466 |
| cmm_info.c | `package/.../common/cmm_info.c` | 11899-12551, 13470-13623 |
| mgmt_entrytb.c | `package/.../common/mgmt/mgmt_entrytb.c` | 2565-3186 |
| rtmp.h | `package/.../include/rtmp.h` | 11802（show_stainfo_proc 声明） |

---

## 3. 有条件声明无定义的函数名

以下函数只在特定条件编译下声明，未找到跨条件编译的完整定义验证。可能在其他源文件中定义：

| 函数名 | 条件编译 | 可能的位置 |
|---|---|---|
| `Show_WdsTable_Proc` | `WDS_SUPPORT` | 待查 |
| `Show_BaTable_Proc` | `DOT11_N_SUPPORT` | 待查 |
| `Show_PSTable_Proc` | `MT_MAC` | 待查 |
| `show_wtbl_proc` | `MT_MAC` | 待查 |
| `show_wtbl_mlo_omac_proc` | `MT_MAC` | 待查 |
| `show_wtbltlv_proc` | `MT_MAC` | 待查 |
| `show_mib_proc` | `MT_MAC` | 待查 |
| `show_amsdu_proc` | `MT_MAC` | 待查 |
| `show_wifi_sys` | `MT_MAC` | 待查 |
| `ShowTmacInfo` | `MT_MAC` | 待查 |
| `ShowAggInfo` | `MT_MAC` | 待查 |
| `ShowPseInfo` | `MT_MAC` | 待查 |
| `Show_PSTable_Proc` | `MT_MAC` | 待查 |
| `Show_ChannelSwitchTime_Proc` | `ZERO_PKT_LOSS_SUPPORT` | 待查 |
| `Show_PerSTA_StopTx_Proc` | `ZERO_PKT_LOSS_SUPPORT` | 待查 |
| `Show_Rate_Report_Proc` | `TXRX_STAT_SUPPORT` | 待查 |
| `Show_MemInfo_Proc` | `MEM_ALLOC_INFO_SUPPORT` | 待查 |
| `Show_PktInfo_Proc` | `MEM_ALLOC_INFO_SUPPORT` | 待查 |
| `show_twt_support_cap_proc` | `DOT11_HE_AX && WIFI_TWT_SUPPORT` | 待查 |
| `show_client_idle_time` | `DFS_VENDOR10_CUSTOM_FEATURE` | 待查 |
| `show_current_rssi` | `VENDOR10_CUSTOM_RSSI_FEATURE` | 待查 |

未涵盖上述表格的 SHOW 表条目（约 80+ 条），其 handler 定义分布在 `common/cmm_info.c`、`ap/ap_cfg.c` 自身以及 `mt_wifi/` 下的其他模块文件中。

---

## 4. 条件编译宏出现位置汇总

### 出现在 `RTMPAPPrivIoctlShow` 函数体内

| 行号 | 宏 | 影响 |
|---|---|---|
| 3337-3340 | `RT_CFG80211_SUPPORT` | 打印 iwpriv 废弃警告 |

### 出现在 SHOW 表定义中（`ap_cfg.c:2592-3097`）

| 宏 | 出现次数 | 影响命令数 |
|---|---|---|
| `ACL_BLK_COUNT_SUPPORT` | 1 | ACLRejectCount |
| `ZERO_PKT_LOSS_SUPPORT` | 1 | ChannelSwitchTime, PerSTATxStop, ZeroLossStaList |
| `TXRX_STAT_SUPPORT` | 1 | sta_stat, mbss_stat, radio_stat, rate_report |
| `MEM_ALLOC_INFO_SUPPORT` | 1 | meminfo, pktmeminfo |
| `MT_MAC` | 1（大块） | psinfo, wtbl, wtbl_mlo_omac, wtbltlv, mibinfo, amsduinfo, wifi_sys, ...（约 20+ 命令） |
| `DFS_VENDOR10_CUSTOM_FEATURE` | 1 | GetClientIdleTime |
| `VENDOR10_CUSTOM_RSSI_FEATURE` | 1 | GetCurrentRSSI |
| `GREENAP_SUPPORT` | 1 | greenapinfo |
| `PCIE_ASPM_DYM_CTRL_SUPPORT` | 1 | pcieaspminfo |
| `DOT11_HE_AX && WIFI_TWT_SUPPORT` | 1 | twtsupportinfo |
| `MT_FDB` | 1 | fdbn9log, fdbcr4log |
| `EAP_STATS_SUPPORT` | 1 | eap_stats |
| `CONFIG_TP_DBG` | 1 | tpdbginfo |
| `AP_SCAN_SUPPORT` | 1 | scaninfo |
| `RTMP_EFUSE_SUPPORT` | 1 | efuseinfo |
| `WDS_SUPPORT` | 1 | wdsinfo |
| `DOT11_N_SUPPORT` | 1 | bainfo, channelset |
| `RTMP_MAC_PCI && DBG_DIAGNOSE` | 1 | diag |
| `IGMP_SNOOP_SUPPORT` | 1+ | igmpinfo, igmpwl, igmpfwwl |
| `CONFIG_RA_PHY_RATE_SUPPORT` | 1 | mgmtrate, highprirate |
| `MCAST_RATE_SPECIFIC` | 1 | mcastrate |
| `MAT_SUPPORT` | 1 | matinfo |
| `MT_DFS_SUPPORT` | 1 | DfsProvideChList, DfsNOP, ... |
| `DOT11R_FT_SUPPORT` | 1 | ftinfo |
| `DOT11K_RRM_SUPPORT` | 1 | rrminfo |
| `AP_QLOAD_SUPPORT` | 1 | qload |
| `APCLI_SUPPORT` | 1 | connStatus |
| `MAC_REPEATER_SUPPORT` | 1 | reptinfo, rept_table |
| `TXBF_SUPPORT` | 1 | txbfinfo |
| `MBSS_SUPPORT` | 1 | mbss |
| `WSC_AP_SUPPORT` | 1 | WscPeerList, WscPin |
| `VLAN_SUPPORT` | 1 | vlaninfo |
| `CONFIG_VLAN_GTK_SUPPORT` | 1 | vlan_gtk_info |
| `WIFI_MD_COEX_SUPPORT` | 1 | unsafeinfo, idcinfo |
| `CFG_SUPPORT_MU_MIMO` | 1 | hqa_mu_\*, get_mu_\* |
| `CFG_SUPPORT_FALCON_SR` | 1 | sr\*, CSR\* |
| `DSCP_PRI_SUPPORT` | 1 | DscpPri |
| `MGMT_TXPWR_CTRL` | 1 | mgmt_frame_pwr |
| `DATA_TXPWR_CTRL` | 1 | data_frame_pwr |
| `MAP_R2` | 1 | ts_info |
| `ACK_CTS_TIMEOUT_SUPPORT` | 1 | CCK_ACK_TOUT, OFDM_ACK_TOUT, Distance |
| `AMPDU_CONF_SUPPORT` | 1 | AMPDUretrycount |
| `QOS_R1` | 1+ | QoSMapIE, qos_dabs_table |
| `CONFIG_6G_AFC_SUPPORT` | 1 | afcparams, afcSkipChannel |
| `DOT11_EHT_BE` | 1+ | eht_config, mldinfo |
| `BCN_PROTECTION_SUPPORT` | 1 | BcnProtDbgInfo |
| `DFS_SLAVE_SUPPORT` | 1 | DfsSlaveInfo |
| `WIFI_UNIFIED_COMMAND` | 1 | mldrec |

---

## 5. 函数指针注册位置和调用位置

### 注册位置

| 指针变量 | 注册位置 | 注册方式 |
|---|---|---|
| `PRTMP_PRIVATE_AP_SHOW_PROC` | `ap_cfg.c:3102` | 全局指针 = `RTMP_PRIVATE_AP_SHOW_SUPPORT_PROC`（SHOW 表首地址） |
| `PRTMP_PRIVATE_AP_SET_PROC` | `ap_cfg.c:3101` | 全局指针 = `RTMP_PRIVATE_AP_SUPPORT_PROC`（SET 表首地址） |
| SHOW 表各 handler | `ap_cfg.c:2592-3097` | 静态数组中的 `set_proc` 字段 |
| SET 表各 handler | `ap_cfg.c:803-2533` | 静态数组中的 `set_proc` 字段 |

### 调用位置

| 函数指针调用 | 位置 | 调用方式 |
|---|---|---|
| `PRTMP_PRIVATE_AP_SHOW_PROC->set_proc(pAd, value)` | `ap_cfg.c:3345` | 在 `for` 循环中遍历 SHOW 表，匹配后调用 |
| `PRTMP_PRIVATE_AP_SET_PROC->set_proc(pAd, value)` | `ap_cfg.c:3272` | 在 `for` 循环中遍历 SET 表，匹配后调用 |

### 其他函数指针（在追踪范围中发现）

| 类型 | 位置 | 用途 |
|---|---|---|
| `entrytb_traversal_func` | `mgmt_entrytb.c:3161` | 遍历 Entry Table 的回调 |
| `PRTMP_PRIVATE_PHT_STATE` | `ap_cfg.c:3108` | PHY state 表的指针 |
| `PRTMP_PRIVATE_RX_PROC` | `ap_cfg.c:3122` | RX 处理表的指针 |

---

## 6. 所有返回值没被检查的地方

| 位置 | 调用 | 问题 |
|---|---|---|
| `ap_cfg.c:3303` | `os_alloc_mem(NULL, &buf, ...)` | 返回值未检查，仅后续检查 `!buf` |
| `ap_cfg.c:3345` | `set_proc(pAd, value)` | 返回值若 FALSE 只设 Status=-EINVAL，不跳出循环，不 return |
| `cmm_info.c:12498` | `entrytb_traversal(...)` | 返回值赋给 ret，但最终 return ret，未处理错误 |
| `cmm_info.c:12515` | `entrytb_traversal(...)` | 同上 |
| `cmm_info.c:12543` | `entrytb_traversal(...)` | 同上 |
| `cmm_info.c:12005` | `getRate(...)` | 返回值未检查 |
| `cmm_info.c:12025` | `rtmp_get_rssi(...)` | 返回值未检查 |
| `cmm_info.c:12041` | `UniCmdPerStaGetSNR(...)` | 返回值未检查 |
| `cmm_info.c:12076` | `MtCmdGetTxStatistic(...)` | 返回值未检查 |
| `cmm_info.c:12101-12102` | `Get_Connected_Sta_RxRate / MtCmdPhyGetRxRate` | 返回值未检查 |
| `dump_mac_table` 全局 | `snprintf` | 每次调用均通过 `os_snprintf_error` 检查但仅打印错误，不影响流程 |
| `show_stainfo_proc:13503` | `MacTableLookup` | 后续有 `if (!pEntry) return FALSE`，但调用处未直接检查返回值 |

---

## 7. 所有错误被静默消耗的地方

| 位置 | 错误点 | 处理方式 |
|---|---|---|
| `ap_cfg.c:3347` | handler 返回 FALSE | 仅 `Status = -EINVAL`，继续处理下一个 token |
| `ap_cfg.c:3356` | 命令未匹配 | 仅 `Status = -EINVAL`，break while |
| `cmm_info.c:12500-12501` | rate_str 解析失败 | 只打印 DBG 错误，return `ret`（TRUE） |
| `cmm_info.c:12518-12519` | psm_str 解析失败 | 只打印 DBG 错误，return `ret`（TRUE） |
| `cmm_info.c:12534-12536` | bss_str 解析失败 | 只打印 DBG 错误，return `ret`（TRUE） |
| `show_stainfo_proc:13489-13490` | token 长度/格式不合法 | return FALSE（不打印原因） |
| `show_stainfo_proc:13513-13515` | Invalid MAC | 打印错误后 `return FALSE` |
| `dump_mac_table` 中多个 `os_snprintf_error` | snprintf 溢出 | 只打印错误，继续执行 |

---

## 8. 涉及的其他模块名称

| 模块 | 调用方式 | 说明 |
|---|---|---|
| **MT_MAC（Firmware）** | `MtCmdGetTxStatistic` | 发送 FW 命令获取 TX 统计 |
| **MT_MAC（Firmware）** | `MtCmdPhyGetRxRate` | 发送 FW 命令获取 PHY RX 速率 |
| **MT_MAC（Firmware）** | `UniCmdPerStaGetSNR` | 发送 FW 命令获取 SNR |
| **HDEV（硬件设备抽象）** | `hc_get_chip_cap`, `hc_get_chip_dbg`, `HcGetBandByWdev` | 硬件能力/调试/带宽查询 |
| **MAC Entry Table** | `entry_get`, `entrytb_traversal` | 软件 MAC entry 管理 |
| **RACTRL（速率控制）** | `getRate`, `get_rate_he`, `get_rate_eht` | 速率计算 |
| **TR（Tx/Rx 队列）** | `tr_entry_get`, `txq_lock`, `ps_queue_lock` | 传输队列管理 |
| **Security** | `MacTableLookup`, security info | 安全相关 |
| **PHY/信道管理** | `rtmp_get_rssi`, `get_bw_str`, `get_phymode_str` | 物理层信息 |
| **OS 层** | `MTWF_PRINT` (→ `printk`), `os_alloc_mem`, `copy_from_user`, `strsep` | 内核接口 |
| **802.11 协议层** | `DOT11_EHT_BE`, `DOT11_HE_AX`, `DOT11_VHT_AC`, `DOT11_N_SUPPORT` | 条件编译影响显示内容 |

---

## 9. 锁/内存/循环操作汇总

### 锁操作

| 位置 | 锁类型 | 保护对象 |
|---|---|---|
| `show_stainfo_proc:13602` | `RTMP_IRQ_LOCK(&tr_entry->txq_lock[i])` | WMM 队列 i 的 tx_queue |
| `show_stainfo_proc:13610` | `RTMP_IRQ_UNLOCK` | 解锁 |
| `show_stainfo_proc:13613` | `RTMP_IRQ_LOCK(&tr_entry->ps_queue_lock)` | ps_queue |
| `show_stainfo_proc:13620` | `RTMP_IRQ_UNLOCK` | 解锁 |

### 内存操作

| 位置 | 操作 | 说明 |
|---|---|---|
| `ap_cfg.c:3303` | `os_alloc_mem(NULL, &buf, len+1)` | 分配用户输入缓存 |
| `ap_cfg.c:3308` | `copy_from_user(buf, pointer, len)` | 从用户空间拷贝 |
| `ap_cfg.c:3363` | `os_free_mem(buf)` | 释放缓存 |
| `cmm_info.c:12528` | `os_zero_mem(&bss_search, ...)` | 清零局部结构 |

### 循环结构

| 位置 | 循环类型 | 遍历对象 |
|---|---|---|
| `ap_cfg.c:3318` | `while (strsep)` | 用户输入 token |
| `ap_cfg.c:3342` | `for` | SHOW 表条目 |
| `cmm_info.c:11963` | `for (i=1; VALID_UCAST_ENTRY_WCID; i++)` | MAC entry 表 |
| `cmm_info.c:12027` | `for (j=0; j<4; j++)` | RSSI 数组格式化 |
| `cmm_info.c:12043` | `for (j=0; j<4; j++)` | SNR 数组格式化 |
| `mgmt_entrytb.c:3168` | `for (i=0; VALID_UCAST_ENTRY_WCID; i++)` | entrytb_traversal 遍历 |
| `show_stainfo_proc:13601` | `for (i=0; i<WMM_QUE_NUM; i++)` | WMM 队列 |
| `dump_mac_table:12455` | `for (band_idx=0; band_idx<MAX_BAND_NUM; band_idx++)` | band 统计 |

---

## 10. 已知未覆盖的追溯缺口

1. **Firmware 命令接口**：`MtCmdGetTxStatistic`、`MtCmdPhyGetRxRate`、`UniCmdPerStaGetSNR` 的内部实现 —— 位于 `mac_mt/` 目录下，是 FW 交互边界
2. **`Get_All_Connected_Sta_Rate`**：在 `dump_mac_table` 开头调用，用于预取所有连入 STA 速率
3. **`Get_Connected_Sta_RxRate`**：缓存查询函数，fallback 到 FW 命令
4. **约 80+ SHOW 表 handler**：仅追踪了最常用的 stainfo 和 peerinfo；其余 handler 的完整路径需要逐个补充
5. **`MacTableLookup` / `MacTableLookup2`**：MAC 地址查找函数的内部实现
6. **`show_wtbl_proc` 等 MT_MAC 专属 handler**：硬件 WTBL 表访问路径
7. **`MTWF_PRINT` 的实际输出路径**：基于 DEBUG 等级可能到 `printk` 或 `/dev/null`
