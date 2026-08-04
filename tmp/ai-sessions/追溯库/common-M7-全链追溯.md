# common/bss_mngr/bss_mngr_sec.c — 全链追溯报告

**追溯日期**: 2026-07-11  
**目标文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/bss_mngr/bss_mngr_sec.c`  
**文件大小**: 429 行  
**编译守卫**: `#ifdef DOT11_EHT_BE`（最外层）

---

## 文件结构概要

整个文件被 `#ifdef DOT11_EHT_BE` 包裹。内含 6 个函数，分属两个编译条件层次：

| 守卫层次 | 函数 | 行号 |
|----------|------|------|
| `DOT11_EHT_BE && !RT_CFG80211_SUPPORT` | `build_mlo_kde()` | 20–95 |
| `DOT11_EHT_BE && !RT_CFG80211_SUPPORT` | `parse_all_mlo_link_kde()` | 97–151 |
| `DOT11_EHT_BE && !RT_CFG80211_SUPPORT` | `parse_all_mlo_gtk_kde()` | 153–222 |
| `DOT11_EHT_BE`（仅此条件） | `mlo_install_key()` | 224–309 |
| `DOT11_EHT_BE`（仅此条件） | `mlo_update_port_secure()` | 311–359 |
| `DOT11_EHT_BE && !RT_CFG80211_SUPPORT` | `mlo_install_group_key()` | 363–427 |

**关键观察**: 文件主体由两段 `#ifndef RT_CFG80211_SUPPORT` 分隔。`mlo_install_key()` 和 `mlo_update_port_secure()` 是唯二不受 `RT_CFG80211_SUPPORT` 限制的函数，表明它们在 cfg80211 和旧制 API 两种路径下都能被使用。

---

## 调用链追溯

---

### 调用链 1: `build_mlo_kde()` → KDE 构造链路

**入口**: `bss_mngr_sec.c:20`  
**签名**: `int build_mlo_kde(u8 data_type, struct _MAC_TABLE_ENTRY *entry, u8 is_all_link, u8 *buf, ULONG *offset)`  
**功能**: 构建 MLO Key Data Encapsulation (KDE)，支持单 link 或全 link 迭代。

#### 代码摘要

```
line 34:   mt_rcu_read_lock()                          // RCU 读锁：↓ 边界 [mt_linux.h:113 rcu_read_lock()]
line 35:   mld_entry = get_mld_entry_by_mac(entry->mlo.mld_addr)  // ↓ 边界 [mgmt_entrytb.c:3752]
line 36-41: 检查 mld_entry==NULL → return -1
line 42-43: 遍历 MLD_LINK_MAX(16) 复制 link_entry 指针到 tmp_entry_ptr[]
line 45:   mt_rcu_read_unlock()                         // RCU 读解锁
line 47-50: is_all_link ? entry_ptr=tmp_entry_ptr[0] : entry_ptr=entry
line 52-92: while(1) 循环
line 53:   检查 entry_ptr==NULL || entry_ptr->wdev==NULL → goto next
line 56:   WDEV_TYPE_AP 分支 → bss_mngr_query_mld_ap_basic() [bss_mngr_main.c:2156]
line 58-61: WDEV_TYPE_STA 分支 → get_sta_mld_link_by_idx() [mld_link_mgr.c:130]
line 64-83: switch(data_type) 分发
   KDE_MLO_GTK    → build_mlo_gtk_kde()    [mlo_sec.c:111]  ↓ 边界
   KDE_MLO_IGTK   → build_mlo_igtk_kde()   [mlo_sec.c:149]  ↓ 边界 (DOT11W_PMF_SUPPORT)
   KDE_MLO_BIGTK  → build_mlo_bigtk_kde()  [mlo_sec.c:186]  ↓ 边界 (BCN_PROTECTION_SUPPORT)
   KDE_MLO_LINK   → build_mlo_link_kde()   [mlo_sec.c:23]   ↓ 边界
   default        → return -1
line 84-92: is_all_link 迭代逻辑
```

#### 返回值处理
- 正常: `return 0`
- 异常: `return -1`（mld_entry 为 NULL，或 data_type 非法）

#### 异常路径
| 条件 | 位置 | 行为 |
|------|------|------|
| `mld_entry == NULL` | L36 | 打印 `mld_entry=NULL`，解锁，return -1 |
| `entry_ptr==NULL \|\| wdev==NULL` | L53 | `goto next`（静默跳过） |
| `data_type` 不匹配 case | L81 | `return -1`（静默） |
| `entry_ptr->wdev->wdev_type` 非 AP 也非 STA | L57-61 | `basic` 保持零值，`link_id=0` |

#### 关键变量
| 变量 | 类型 | 说明 |
|------|------|------|
| `mld_entry` | `struct mld_entry_t*` | 从哈希表查到的 MLD 条目 |
| `tmp_entry_ptr[]` | 指针数组[16] | 每个 link 的 MAC_TABLE_ENTRY 指针快照 |
| `entry_ptr` | 指针 | 当前迭代的 link entry |
| `pos` | `u8*` | 指向 buf 中当前写入位置 |
| `basic.link_id` | `u8` | AP 模式从 query 获取，STA 模式手动设置 |

---

### 调用链 2: `parse_all_mlo_link_kde()` → KDE 解析链路

**入口**: `bss_mngr_sec.c:97`  
**签名**: `int parse_all_mlo_link_kde(struct _MAC_TABLE_ENTRY *entry, u8 **mlo_kde, u8 mlo_kde_num)`  
**功能**: 解析收到的所有 MLO Link KDE，验证 link_id 和 link_mac_addr 一致性。

#### 代码摘要

```
line 111-122:  RCU 锁 → get_mld_entry_by_mac() → 快照 link_entry[] → 解锁
line 124-149:  遍历 mlo_kde_num 个 KDE
line 128:    parse_mlo_link_kde()         [mlo_sec.c:64]  ↓ 边界
line 131:    解析失败 → return -1
line 134:    link_id >= MLD_LINK_MAX(16) → return -1
line 140:    entry_ptr = tmp_entry_ptr[link_id]
line 142-148: entry_ptr==NULL 或 Addr 不匹配 → return -1
line 150:    return 0
```

#### 返回值处理
- 正常: `return 0`
- 异常: 三个位置 `return -1`，分别对应解析失败、link_id 越界、link_mac 不匹配

#### 异常路径
| 条件 | 位置 | 行为 |
|------|------|------|
| `mld_entry == NULL` | L113 | 打印错误，解锁，return -1 |
| `parse_mlo_link_kde() != 0` | L131 | 直接 return -1（不打印额外信息） |
| `link_id >= MLD_LINK_MAX` | L134 | 打印 "wrong link id" , return -1 |
| `entry_ptr==NULL \|\| Addr 不匹配` | L142-143 | 打印 "wrong link mac addr", return -1 |

#### 关键变量
| 变量 | 类型 | 说明 |
|------|------|------|
| `kde_ptr` | `KDE_HDR*` | KDE 头部指针 |
| `link_id` | `u8` | 从 Link KDE 解析出的 link ID |
| `link_mac_addr` | `u8*` | 指向 KDE 内的 MAC 地址字段 |

---

### 调用链 3: `parse_all_mlo_gtk_kde()` → GTK Key 提取链路

**入口**: `bss_mngr_sec.c:153`  
**签名**: `int parse_all_mlo_gtk_kde(struct _MAC_TABLE_ENTRY *entry, u8 **mlo_kde, u8 mlo_kde_num)`  
**功能**: 遍历 MLO GTK KDE 数组，提取 GTK 并更新到对应 link entry 的 SecConfig。

#### 代码摘要

```
line 170-220:  遍历 mlo_kde_num 个 KDE
line 172-176:  从 MLO_GTK_KDE 结构提取 link_id, key_id, tx, gtk
line 177-182:  link_id >= MLD_LINK_MAX → return -1
line 184-193:  RCU 锁 → get_mld_entry_by_mac() → entry_ptr → 解锁
line 195-199:  entry_ptr==NULL || wdev==NULL → return -1
line 202-207:  gtk_len 范围检查（LEN_WEP40 ~ LEN_MAX_GTK）→ return -1
line 209-210:  sae_config = &entry_ptr->SecConfig
line 210:    os_move_mem(sae_config, &entry->SecConfig, sizeof(SECURITY_CONFIG))
              // 从原 entry 复制整个安全配置到 link entry
line 212:    sae_config->GroupKeyId = key_id
line 213-214:  NdisZeroMemory + NdisMoveMemory 写入 GTK
line 219:    hex_dump 打印
line 221:    return 0
```

#### 返回值处理
- 正常: `return 0`
- 异常: 四个 `return -1` 位置

#### 异常路径
| 条件 | 位置 | 行为 |
|------|------|------|
| `link_id >= MLD_LINK_MAX` | L177 | 打印错误，return -1 |
| `mld_entry == NULL` | L186 | 打印错误，解锁，return -1 |
| `entry_ptr==NULL \|\| wdev==NULL` | L195 | 打印错误，return -1 |
| `gtk_len` 越界 | L203 | 打印错误，return -1 |

#### ⚠ 未检查的返回值
- `os_move_mem()` — 无返回值（memcpy/memmove 包装，不失败）

#### 关键逻辑
- **L210**: `os_move_mem(sae_config, &entry->SecConfig, ...)` — 整个安全配置被从 `entry` 覆盖到 `entry_ptr`。这意味着 `entry_ptr` 原有的 SecConfig 中可能包含 link 特有的字段（如本 link 的 GTK）会先被覆盖，然后 L212–214 再写入当前解析出的 GTK。这是典型的主 MLD 安全配置向 link 传播的模式。

---

### 调用链 4: `mlo_install_key()` → 密钥安装链路

**入口**: `bss_mngr_sec.c:224`  
**签名**: `int mlo_install_key(struct _MAC_TABLE_ENTRY *entry, struct _ASIC_SEC_INFO *pInfo, BOOLEAN bAE, BOOLEAN is_install)`  
**功能**: 对 MLD 的所有 link 安装密钥（PTK + IGTK），遍历 HW_ADDREMOVE_KEYTABLE 写硬件。

#### 代码摘要

```
line 236-249:  RCU 锁 → get_mld_entry_by_mac() → 快照 link_entry[] → 解锁
line 251-260:  根据 Cipher 算法设置 KeyLen
              TKIP→LEN_TKIP_TK, CCMP128→LEN_CCMP128_TK, CCMP256→LEN_CCMP256_TK,
              GCMP128→LEN_GCMP128_TK, GCMP256→LEN_GCMP256_TK
line 262-276:  如果 IGTKKeyLen != 0，将 IGTK 附加到 Key[] 末尾
              （有多个 IS_CIPHER_BIP 条件被跳过：// do nothing due to hw/fw not support）
line 278-286:  TKIP 特殊处理：根据 bAE 交换 TxMic/RxMic
line 288-289:  if (!is_install) return 0  // 仅更新 KeyLen，不真正安装
line 291-306:  do-while 遍历 link
line 296:      pInfo->Wcid = entry_ptr->wcid
line 297:      pInfo->BssIndex = entry_ptr->func_tb_idx
line 298:      pInfo->PeerAddr = entry_ptr->Addr
line 304:      HW_ADDREMOVE_KEYTABLE(entry_ptr->pAd, pInfo)  // ↓ 边界 [hw_ctrl.h:658]
line 305:      RtmpusecDelay(5000)  // 5ms 延迟
```

#### 返回值处理
- 正常: `return 0`
- 异常: `return -1`（mld_entry 为 NULL）

#### 异常路径
| 条件 | 位置 | 行为 |
|------|------|------|
| `mld_entry == NULL` | L239 | 打印错误，解锁，return -1 |
| `!is_install` | L288 | return 0（提前退出，不写硬件） |
| `entry_ptr == NULL` | L293 | `continue`（跳过该 link） |

#### 关键变量
| 变量 | 类型 | 说明 |
|------|------|------|
| `pKey` | `struct _SEC_KEY_INFO*` | 指向 pInfo->Key，包含 TK + TxMic + RxMic |
| `tmp_entry_ptr[]` | 指针数组[16] | link entry 快照 |
| `pInfo->Wcid` | `UINT16` | 每个 link 的 WCID |
| `pInfo->BssIndex` | `UCHAR` | 每个 link 的 func_tb_idx |

#### HW_ADDREMOVE_KEYTABLE 边界
在 `hw_ctrl.h:658` 声明为 `VOID HW_ADDREMOVE_KEYTABLE(struct _RTMP_ADAPTER *pAd, struct _ASIC_SEC_INFO *pInfo)`。该函数通过 ops 指针 `AsicAddRemoveKeyTab()` 最终调用 FW 命令填充（见 `cmm_asic.h:212`）。仓库内仅能找到声明，函数体在闭源部分或通过 chip ops 表间接调用。

#### 未检查的返回值
- `HW_ADDREMOVE_KEYTABLE()` — 声明为 `VOID`，无返回值，静默执行。写入失败不通知调用者。

---

### 调用链 5: `mlo_update_port_secure()` → 端口安全更新链路

**入口**: `bss_mngr_sec.c:311`  
**签名**: `int mlo_update_port_secure(struct _MAC_TABLE_ENTRY *entry, struct _ASIC_SEC_INFO *asic_sec_info)`  
**功能**: 更新 MLD 所有 link 的端口安全状态，设置 tr_entry->PortSecured = WPA_802_1X_PORT_SECURED。

#### 代码摘要

```
line 322-333:  RCU 锁 → get_mld_entry_by_mac() → 快照 → 解锁
line 335-344:  第一轮 do-while 遍历所有 link
line 339:      WifiSysUpdatePortSecur(entry_ptr->pAd, entry_ptr, asic_sec_info)
              // ↓ 边界 [wifi_sys_info.c:1731] — 内部填充 StaRec → HW_WIFISYS_PEER_UPDATE
line 346:      RtmpusecDelay(5000)  // 5ms
line 348-356:  第二轮 do-while 遍历所有 link
line 354:      tr_entry = tr_entry_get(ad, entry_ptr->wcid)  // ↓ 边界 [mgmt_entrytb.h:1076]
line 355:      tr_entry->PortSecured = WPA_802_1X_PORT_SECURED
```

#### 返回值处理
- 正常: `return 0`
- 异常: `return -1`（mld_entry 为 NULL）

#### 异常路径
| 条件 | 位置 | 行为 |
|------|------|------|
| `mld_entry == NULL` | L324 | 打印错误，解锁，return -1 |
| `entry_ptr == NULL` | L337, L351 | `continue`（跳过） |

#### ⚠ 静默错误
- L339 `WifiSysUpdatePortSecur()` — 声明为 `VOID`，无返回值。内部 `HW_WIFISYS_PEER_UPDATE` 宏是硬件操作，失败不通知。
- L354 `tr_entry_get()` — 如果 wcid 无效，返回的 `tr_entry` 可能为 NULL。后续 L355 直接解引用 `tr_entry->PortSecured`，**可能导致 NULL 指针访问**。需要确认实际运行时 `wcid` 是否始终有效。
- 同样 `ad = entry_ptr->pAd` (L353) 在第二轮循环中每次都覆盖了 `ad` 的值，但 L339 在第一轮时使用的 `ad` 是传入的 `entry->pAd`（L318 初始化的 `ad`），不是 link 特定的 adapter。这是有意为之（所有 link 共享同一 adapter），但在某些架构（多芯片）下可能不正确。

---

### 调用链 6: `mlo_install_group_key()` → 组密钥安装链路

**入口**: `bss_mngr_sec.c:363`  
**签名**: `int mlo_install_group_key(struct _MAC_TABLE_ENTRY *entry, BOOLEAN bAE, BOOLEAN is_install)`  
**守卫**: `DOT11_EHT_BE && !RT_CFG80211_SUPPORT`  
**功能**: 对 MLD 所有 link 安装 GTK，包含 GTK reinstall 攻击保护。

#### 代码摘要

```
line 374-378:  if (!entry) → return -1
line 380-391:  RCU 锁 → get_mld_entry_by_mac() → 快照 → 解锁
line 393-424:  for 遍历 MLD_LINK_MAX
line 395-396:  entry_ptr==NULL → continue
line 397-405:  填充 ASIC_SEC_INFO
line 410-423:  GTK reinstall 攻击保护检查
line 412:      WPAInstallKey(entry_ptr->pAd, &info, bAE, is_install)  // ↓ 边界 [wpa.h:621]
line 413-414:  更新 LastGroupKeyId 和 LastGTK
line 415:      entry_ptr->AllowUpdateRSC = TRUE
```

#### GTK Reinstall 攻击防护逻辑
```
if ((LastGroupKeyId != GroupKeyId) ||
    !NdisEqualMemory(LastGTK, GTK, LEN_MAX_GTK)) {
        安装 GTK
        更新 LastGroupKeyId/LastGTK
} else {
        跳过安装（打印 "GTK skip install"）
}
```
这意味着:
- 首次安装时 `LastGroupKeyId` 初始值不等于 `GroupKeyId` → 安装
- 相同 key_id + 相同 GTK 再次调用 → 跳过
- 只有 key_id 变化或 GTK 内容变化时才重新安装

#### 异常路径
| 条件 | 位置 | 行为 |
|------|------|------|
| `entry == NULL` | L374 | 打印错误，return -1 |
| `mld_entry == NULL` | L382 | 打印错误，解锁，return -1 |
| `entry_ptr == NULL` | L395 | `continue`（跳过） |

#### ⚠ 未检查的返回值
- `WPAInstallKey()` — 在 `wpa.h:621` 声明为 `VOID`，无返回值。硬件写操作的成败在调用后无法得知。
- `os_move_mem()`, `os_zero_mem()` — 无返回值。

#### 关键变量
| 变量 | 类型 | 说明 |
|------|------|------|
| `info` | `ASIC_SEC_INFO` | 局部变量，每次循环 `os_zero_mem` 清零 |
| `entry_ptr->SecConfig.LastGroupKeyId` | `u8` | 上次安装的 GroupKeyId |
| `entry_ptr->SecConfig.LastGTK[]` | `u8[LEN_MAX_GTK]` | 上次安装的 GTK 内容 |

---

## 外部函数/宏边界汇总

| 被调函数/宏 | 所在文件 | 行号 | 仓库内可追溯度 |
|------------|----------|------|---------------|
| `mt_rcu_read_lock()` | `include/os/mt_linux.h` | 113 | 宏展开为 `rcu_read_lock()`（内核 API） |
| `mt_rcu_read_unlock()` | `include/os/mt_linux.h` | 114 | 宏展开为 `rcu_read_unlock()`（内核 API） |
| `get_mld_entry_by_mac()` | `common/mgmt/mgmt_entrytb.c` | 3752 | 完全可追（哈希表 → RCU 遍历） |
| `bss_mngr_query_mld_ap_basic()` | `common/bss_mngr/bss_mngr_main.c` | 2156 | 完全可追（→ `bss_mngr_query_mld_info`） |
| `build_mlo_gtk_kde()` | `common/security/mlo_sec.c` | 111 | 完全可追（见本文档调用链 4a–4d 描述） |
| `build_mlo_igtk_kde()` | `common/security/mlo_sec.c` | 149 | 完全可追 |
| `build_mlo_bigtk_kde()` | `common/security/mlo_sec.c` | 186 | 完全可追 |
| `build_mlo_link_kde()` | `common/security/mlo_sec.c` | 23 | 完全可追 |
| `parse_mlo_link_kde()` | `common/security/mlo_sec.c` | 64 | 完全可追 |
| `get_sta_mld_link_by_idx()` | `common/mld_link_mgr.c` | 130 | 完全可追 |
| `NdisMoveMemory` | `include/os/rt_linux.h` | 510 | 宏 → `memmove`（libc） |
| `NdisZeroMemory` | `include/os/rt_linux.h` | 512 | 宏 → `memset`（libc） |
| `NdisEqualMemory` | `include/os/rt_linux.h` | 515 | 宏 → `!memcmp`（libc） |
| `os_move_mem` | (OS 抽象层) | — | **边界**：应该为 memcpy/memmove |
| `os_zero_mem` | (OS 抽象层) | — | **边界**：应该为 memset |
| `hex_dump` | — | — | **边界**：调试打印 |
| `MTWF_DBG` | — | — | **边界**：调试打印宏 |
| `HW_ADDREMOVE_KEYTABLE` | `include/hw_ctrl.h` | 658 | **边界**：声明 VOID，实现通过 chip ops |
| `WifiSysUpdatePortSecur` | `common/wifi_sys_info.c` | 1731 | 完全可追 |
| `tr_entry_get` | `include/common/mgmt/mgmt_entrytb.h` | 1076 | **边界**：inline 声明，实现在不可见范围 |
| `WPAInstallKey` | `include/common/security/wpa.h` | 621 | **边界**：VOID 声明 |
| `WPA_ConstructKdeHdr` | `common/security/cmm_wpa.c` | 3276 | 完全可追 |
| `AsicGetTxTsc` | `include/hw_ctrl/cmm_asic.h` | 349 | **边界**：芯片 ops 函数指针 |
| `RtmpusecDelay` | `include/rt_os_util.h` | 31 | **边界**：OS 延迟函数 |

---

## 条件编译表

| 守卫宏 | 影响范围 | 启用条件 |
|--------|----------|----------|
| `DOT11_EHT_BE` | 整个文件所有 6 个函数 | IEEE 802.11be EHT/MLO 支持 |
| `RT_CFG80211_SUPPORT` | 控制 `build_mlo_kde`, `parse_all_mlo_link_kde`, `parse_all_mlo_gtk_kde`, `mlo_install_group_key` 的编译 | Linux cfg80211 路径（新架构） |
| `DOT11W_PMF_SUPPORT` | `build_mlo_kde` 内的 KDE_MLO_IGTK 分支 | Protected Management Frames |
| `BCN_PROTECTION_SUPPORT` | `build_mlo_kde` 内的 KDE_MLO_BIGTK 分支 | Beacon Protection |

**条件组合含义**:
- 当 `RT_CFG80211_SUPPORT` 被定义时，文件只编译 `mlo_install_key()` 和 `mlo_update_port_secure()`。这对应 Linux 内核 cfg80211 路径——密钥安装和端口安全由内核管理，上层 KDE 构造/解析由其他路径处理。
- 当 `RT_CFG80211_SUPPORT` **未**定义时（旧制 NDIS/Ralink WPA 路径），所有 6 个函数都被编译。

---

## 函数指针表

本文件未直接使用 ops 函数指针调用。但下列被调函数的底层实现通过 chip ops 或全局 ops 表间接调用：

| 被调函数 | 底层 ops 路径 | 说明 |
|----------|---------------|------|
| `HW_ADDREMOVE_KEYTABLE` | → `AsicAddRemoveKeyTab()` (chip ops) | `cmm_chip.h` 中有 `fill_key_install_cmd` 等 chip 级 ops |
| `WifiSysUpdatePortSecur` | → `HW_WIFISYS_PEER_UPDATE` (宏) | 宏内部通过 `arch_ops` 结构体调用 |
| `AsicGetTxTsc` | → chip 级函数（如 `MtAsicGetTxTscByFw`） | 不同 chip 有不同实现 |
| `bss_mngr_query_mld_ap_basic` | → `bss_mngr_query_mld_info` | 内部调用 `bmgr_ops` 全局 ops 表 |

---

## 未检查返回值表

| 函数/宏 | 返回值类型 | 在文件中是否检查 | 潜在风险 |
|---------|-----------|-----------------|----------|
| `get_mld_entry_by_mac()` | `struct mld_entry_t*` | **是**（检查 NULL） | 安全 |
| `bss_mngr_query_mld_ap_basic()` | `int` | **否**（L57 返回值被忽略） | 如果查询失败，`basic.link_id` 保持 0 |
| `os_move_mem()` | 无 | N/A（无返回值） | 安全 |
| `NdisMoveMemory()` | 无 | N/A（无返回值） | 安全 |
| `NdisZeroMemory()` | 无 | N/A（无返回值） | 安全 |
| `NdisEqualMemory()` | `int` (bool) | 直接用于条件 | 安全 |
| `HW_ADDREMOVE_KEYTABLE()` | `VOID` | N/A（无返回值） | 硬件写入失败无法感知 |
| `WifiSysUpdatePortSecur()` | `VOID` | N/A（无返回值） | 硬件更新失败无法感知 |
| `WPAInstallKey()` | `VOID` | N/A（无返回值） | 硬件写入失败无法感知 |
| `tr_entry_get()` | `struct _STA_TR_ENTRY*` | **否**（L354 直接解引用） | **NULL 指针风险** |
| `hex_dump()` | `VOID` | N/A | 仅调试 |
| `RtmpusecDelay()` | `VOID` | N/A | 仅延时 |

---

## 静默错误表

| 位置 | 条件 | 表现 | 影响 |
|------|------|------|------|
| L53 | `entry_ptr==NULL \|\| wdev==NULL` | `goto next` | 静默跳过这个 link，不报告 |
| L57 | `bss_mngr_query_mld_ap_basic()` 返回值未检查 | `basic` 保持零值 | link_id 可能为 0 即使查询失败 |
| L293 | `entry_ptr == NULL` | `continue` | 静默跳过 |
| L337, L351 | `entry_ptr == NULL` | `continue` | 静默跳过 |
| L395 | `entry_ptr == NULL` | `continue` | 静默跳过 |
| L354 | `tr_entry_get()` 可能返回 NULL | 随后 `tr_entry->PortSecured` 解引用 | **可能引起 kernel panic** |

---

## 其他模块依赖

| 模块路径 | 说明 |
|----------|------|
| `common/mgmt/mgmt_entrytb.c` | MLD entry 哈希表查找/创建 |
| `common/mld_link_mgr.c` | STA 模式 MLD link 管理 |
| `common/bss_mngr/bss_mngr_main.c` | BSS Manager 查询函数 |
| `common/security/mlo_sec.c` | MLO KDE 构造和解析（GTK/IGTK/BIGTK/Link） |
| `common/security/cmm_wpa.c` | WPA 密钥处理、KDE 头部构造 |
| `common/wifi_sys_info.c` | 端口安全更新 (WifiSysUpdatePortSecur) |
| `hw_ctrl/` | 硬件密钥表操作、芯片 ops 表 |

---

## 统计汇总

| 项目 | 数值 |
|------|------|
| 调用链条数 | 6（每个函数一条） |
| 涉及源文件（仓库内） | 9 个 `.c` 文件 + 10+ 个 `.h` 文件 |
| 条件编译守卫 | 4 个（DOT11_EHT_BE, RT_CFG80211_SUPPORT, DOT11W_PMF_SUPPORT, BCN_PROTECTION_SUPPORT) |
| 条件组合路径 | 6 种（文件级别的有效组合） |
| 边界调用（闭源/内核/外部） | 5 个（HW_ADDREMOVE_KEYTABLE, WifiSysUpdatePortSecur 内核态, WPAInstallKey, AsicGetTxTsc, tr_entry_get 声明） |
| 未检查返回值 | 1 处（bss_mngr_query_mld_ap_basic 返回值被丢弃） |
| 静默错误 | 5 处（NULL entry 跳过 + 返回值未检查 + 可能的 NULL 解引用） |
| 潜在 NULL 指针解引用 | 1 处（tr_entry_get 在 L354 未判空） |
| VOID 硬件操作（无可观测返回值） | 3 处（AddRemoveKeyTable, PortSecur update, WPAInstallKey） |

---

## 结论

本文件是 MLO (Multi-Link Operation) 安全功能在 BSS Manager 层的核心实现，负责 MLD 场景下的 KDE 构造/解析和密钥安装/端口安全更新。

**关键发现**:

1. **bss_mngr_query_mld_ap_basic 返回值未检查 (L57)** — 当该查询失败时，`basic.link_id` 保持 0，在后续 KDE 构造中可能导致错误的 link_id 被编码。然而在调用路径中，该函数至少被保证 `wdev->wdev_type == WDEV_TYPE_AP` 时才进入，所以实际影响可能是 link_id 为默认值 0 而不是真实值。

2. **tr_entry_get() 未判空 (L354)** — 在 `mlo_update_port_secure()` 中，第二轮循环调用 `tr_entry_get(ad, entry_ptr->wcid)`，返回值直接解引用 `tr_entry->PortSecured`。如果 `wcid` 无效，`tr_entry_get` 可能返回 NULL，导致 kernel panic。

3. **所有硬件操作都是 VOID** — 密钥安装和端口安全更新都无返回值，调用者无法知道硬件/FW 端是否成功。这与整个驱动的设计模式一致（硬件命令通常通过异步方式执行）。

4. **所有函数共享相同的 RCU 模式** — RCU 读锁 → `get_mld_entry_by_mac()` → 快照 link_entry 数组 → RCU 解锁。这是 MLO 安全的典型 RCU 模式，避免在持有锁的情况下进行重量级操作。

5. **GTK Reinstall 攻击防护** 在 `mlo_install_group_key()` 中实现（L410-423），通过比较 LastGroupKeyId 和 LastGTK 来检测重复安装请求。
