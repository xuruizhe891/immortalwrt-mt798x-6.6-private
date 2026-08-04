# 全链追溯：`sta_ioctl.c`（3180 行）

> **目标文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/sta_ioctl.c`  
> **总行数**: 3180  
> **归档日期**: 2026-07-11  
> **分析目的**: 逐行追溯调用链，明确开源/有源码，展开所有条件编译分支

---

## 一、文件概览

```
sta_ioctl.c
├── 1. 头文件与宏定义           (L1–66)
├── 2. privtab[] 私有 IOCTL 表   (L68–365)
├── 3. 辅助函数                 (L367–388)
├── 4. 标准 WEXT Handler 层     (L392–2711, 约 37 个函数)
│   ├── 基础操作 (name/freq/mode/sens/range)       L392–714
│   ├── Android 私有处理                             L716–805
│   ├── AP/BSS 操作 (AP/APLIST/SCAN)                L808–1531
│   ├── ESSID/NICKNAME                              L1534–1671
│   ├── 参数 (RTS/FRAG/ENCODE)                      L1673–1913
│   ├── 参数 Set/Show 私有函数                       L1915–2014
│   ├── WSC 私有函数                                 L2017–2080
│   ├── WCX 私有函数                                 L2082–2117
│   ├── 统计/Show 私有函数                           L2119–2191
│   ├── MLME/AUTH/ENCODEEXT/GENIE/PMKSA (WE>17)    L2193–2655
│   └── Rate                                        L2657–2711
├── 5. Std Handler 调度表        (L2714–2781)  rt_handler[]
├── 6. Priv Handler 调度表       (L2783–2838)  rt_priv_handlers[]
├── 7. iw_handler_def 注册       (L2840–2855)  rt28xx_iw_handler_def
├── 8. 主 IOCTL 分发             (L2857–3180)  rt28xx_sta_ioctl()
└── 9. 有源码汇总
```

---

## 二、条件编译分支清单（展开所有可编译路径）

每个 `#ifdef` / `#if` 分支的用途、覆盖行号、缺省行为：

| # | 符号 | 起始行 | 结束行 | 用途 | 未定义时的行为 |
|---|------|--------|--------|------|---------------|
| 1 | `DBG` | 34 | 38 | 外部声明 DebugLevel/DebugCategory/DebugSubCategory | 跳过调试变量声明 |
| 2 | `KERNEL_VERSION(2,6,27) <= LINUX_VERSION_CODE` | 46 | 54 | IWE_STREAM_ADD_* 宏，新版 5 参数 vs 旧版 4 参数 | 使用 4 参数旧版宏 |
| 3 | `MAT_SUPPORT` | 85 | 98 | IPv4/IPv6 MAT 信息 + Clone MAC 子 IOCTL 表项 | 跳过 3 项 |
| 4 | `MT_MAC` | 155 | 208 | MAC 层调试子命令：WTBL/MIB/TMAC/AGG/PSE/PLE/TXD/DUMPMEM/PSEDATA + DMA_SCH + CUT_THROUGH + TXOP | 跳过约 12 项 |
| 5 | `DMA_SCH_SUPPORT` | 192 | 197 | DMA 调度器信息子项（嵌套在 MT_MAC 内） | 跳过该项 |
| 6 | `CUT_THROUGH` | 198 | 203 | Cut-Through 信息（嵌套在 MT_MAC 内） | 跳过该项 |
| 7 | `MEM_ALLOC_INFO_SUPPORT` | 209 | 218 | 内存分配信息子项 | 跳过 2 项 |
| 8 | `DBG` (第二次) | 234 | 245 | 调试 MAC/E2P 读写私有 IOCTL | 跳过 2 项 |
| 9 | `WSC_STA_SUPPORT` | 258 | 345 | WSC Credential/Profile 子命令（~15 项） | 跳过全部 WSC 子项 |
| 10 | `WCX_SUPPORT` | 346 | 357 | WCX meta_set/meta_query | 跳过 2 项 |
| 11 | `REDUCE_TCP_ACK_SUPPORT` | 358 | 364 | ReduceAckShow | 跳过该项 |
| 12 | `KERNEL_VERSION(2,4,20) < LINUX_VERSION_CODE` | 490 | 494 | siwmode 的 Monitor 模式支持 | 跳过 Monitor 模式 |
| 13 | `KERNEL_VERSION(2,4,20) < LINUX_VERSION_CODE` | 539 | 552 | giwmode 的 Monitor/Radiotap/Prism 模式 | 跳过 Monitor 模式 |
| 14 | `RT_CFG80211_SUPPORT` | 607 | 615 | giwrange 的 sanity check | 跳过 sanity check（直接走 cfg80211） |
| 15 | `ANDROID_SUPPORT` | 721 | 805 | giwpriv 扩展 Android 处理 | 返回 0 |
| 16 | `SIOCGIWSCAN` / `RT_CFG80211_SUPPORT` | 984 | 1532 | siwscan/giwscan 整体条件编译 | 两个 handler 为 NULL |
| 17 | `ANDROID_SUPPORT`（第二次） | 997 | 1005 | siwscan 跳过 interface-down 检查 | 检查 interface down |
| 18 | `ANDROID_SUPPORT`（第三次） | 1040 | 1048 | giwscan 跳过 interface-down 检查 | 检查 interface down |
| 19 | `IWEVGENIE` | 1366 | 1515 | WPA/RSN/WPS IE 使用 IWEVGENIE 事件流（左） vs IWEVCUSTOM 方式（右） | 走 IWEVCUSTOM 分支（含 `WSC_INCLUDED` 子分支） |
| 20 | `WSC_INCLUDED`（嵌套在 IWEVGENIE 的 else 内） | 1488 | 1514 | WPS IE 的 custom 事件上报 | 跳过 WPS IE |
| 21 | `WSC_STA_SUPPORT`（函数级） | 2017 | 2080 | WSC u32/string 私有 IOCTL handler 注册 | handler 为 NULL |
| 22 | `WCX_SUPPORT`（函数级） | 2082 | 2117 | mt_private_meta_set/qurey 注册 | handler 为 NULL 或替换 |
| 23 | `NO_MTK_WEXT_PRIV` / `CONFIG_WEXT_PRIV` | 2119 | 2191 | 私有 handler 注册开关 | 跳过所有私有 handler |
| 24 | `SIOCSIWMLME` | 2193 | 2244 | rt_ioctl_siwmlme 函数 | handler 为 NULL |
| 25 | `IW_MLME_DEAUTH` | 2222 | 2227 | MLME DEAUTH 子命令 | 跳过该 case |
| 26 | `IW_MLME_DISASSOC` | 2228 | 2233 | MLME DISASSOC 子命令 | 跳过该 case |
| 27 | `WIRELESS_EXT > 17` | 2246 | 2655 | AUTH/ENCODEEXT/GENIE/PMKSA 整套扩展 WEXT | 跳过所有扩展 handler |
| 28 | `SIOCSIWGENIE` | 2564 | 2583 | rt_ioctl_siwgenie（返回 -EOPNOTSUPP） | 跳过 |
| 29 | `SIOCGIWSCAN`（handler 表） | 2743 | 2749 | handler 表中 siwscan/giwscan 注册 | handler 为 NULL |
| 30 | `WIRELESS_EXT > 17`（handler 表） | 2772 | 2780 | handler 表中 GENIE/AUTH/ENCODEEXT/PMKSA 注册 | 跳过 6 项 |
| 31 | `CONFIG_AP_SUPPORT` | 2788 | 2792 | rt_priv_handlers[+0x02] 为 rt_ioctl_setparam vs NULL | 跳过 setparam |
| 32 | `WCX_SUPPORT`（priv handler 表） | 2798 | 2804 | +0x08/+0x09: meta_set/meta_qurey vs rt_private_get_statistics | 不同分配 |
| 33 | `WCX_SUPPORT`（priv handler 表，第二次） | 2806 | 2810 | +0x0B: rt_private_get_statistics vs NULL | 跳过 |
| 34 | `WSC_STA_SUPPORT`（priv handler 表） | 2819 | 2823 | +0x14: rt_private_set_wsc_u32_item vs NULL | 跳过 |
| 35 | `WCX_SUPPORT`（priv handler 表，第三次） | 2824 | 2828 | +0x15: rt_private_get_statistics vs NULL | 跳过 |
| 36 | `WSC_STA_SUPPORT`（priv handler 表，第二次） | 2829 | 2833 | +0x16: rt_private_set_wsc_string_item vs NULL | 跳过 |
| 37 | `CONFIG_ATE` | 2907 | 2913 | ATE 测试模式 IOCTL | 跳过 |
| 38 | `RT_CFG80211_ANDROID_PRIV_LIB_SUPPORT` | 3076 | 3080 | Android 私有 lib 入口 | 跳过 |

> **条件编译总分支**: 38 个独立编译路径（含嵌套）。最关键的 Runtime 条件分支在 `KERNEL_VERSION`（2 种）、`WIRELESS_EXT`（3 种）、`WSC_STA_SUPPORT` / `WCX_SUPPORT` / `CONFIG_WEXT_PRIV` 的组合。

---

## 三、函数调用链（开源层 → 有源码）

### 3.1 调用模式

本文件所有 IOCTL handler 遵循 **完全相同的调用模式**：

```
├── [入口] 内核 WEXT 子系统
│   → rt28xx_iw_handler_def.standard[] / .private[]
│       → 具体 handler 函数（开源，本文件）
│           → GET_PAD_FROM_NET_DEV(pAd, dev)         [宏，获取 adapter 上下文]
│           → RTMP_DRIVER_IOCTL_SANITY_CHECK(pAd)     [宏，有源码]
│           → DetermineCallerInterface(dev, pAd)       [开源辅助，L370-388]
│               → RTMP_STA_IoctlHandle(CMD_RTPRIV_IOCTL_PREPARE)  [闭源第一跳]
│           → RTMP_STA_IoctlHandle(CMD_xxx, ...)       [闭源第二跳：实际业务]
│           → RT_CMD_STATUS_TRANSLATE(status)          [宏，有源码]
│       ← 返回内核
```

### 3.2 完整 handler → CMD 映射表

| Handler 函数 | 行号 | 对应的 CMD 常量 | 方向 |
|---|---|---|---|
| `rt_ioctl_giwname` | 392 | *(直接返回字符串，无分发)* | Get |
| `rt_ioctl_siwfreq` | 400 | `CMD_RTPRIV_IOCTL_STA_SIOCSIWFREQ` | Set |
| `rt_ioctl_giwfreq` | 435 | `CMD_RTPRIV_IOCTL_STA_SIOCGIWFREQ` | Get |
| `rt_ioctl_siwmode` | 470 | `CMD_RTPRIV_IOCTL_STA_SIOCSIWMODE` | Set |
| `rt_ioctl_giwmode` | 510 | `CMD_RTPRIV_IOCTL_STA_SIOCGIWMODE` | Get |
| `rt_ioctl_siwsens` | 561 | *(仅检查，无分发)* | Set |
| `rt_ioctl_giwsens` | 580 | *(直接返回 0)* | Get |
| `rt_ioctl_giwrange` | 587 | ① `CMD_RTPRIV_IOCTL_STA_SIOCGIWMODE` ② `CMD_RTPRIV_IOCTL_CHAN_LIST_NUM_GET` ③ `CMD_RTPRIV_IOCTL_CHAN_LIST_GET` ④ `CMD_RTPRIV_IOCTL_FREQ_LIST_GET` | Get (多跳) |
| `rt_ioctl_giwpriv` | 716 | ① `CMD_RTPRIV_IOCTL_STA_SIOCSIWPRIVRSSI` ② `CMD_RTPRIV_IOCTL_STA_SIOCGIFHWADDR` | Get (ANDROID) |
| `rt_ioctl_siwap` | 808 | `CMD_RTPRIV_IOCTL_STA_SIOCSIWAP` | Set |
| `rt_ioctl_giwap` | 836 | `CMD_RTPRIV_IOCTL_STA_SIOCGIWAP` | Get |
| `rt_ioctl_iwaplist` | 909 | `CMD_RTPRIV_IOCTL_BSS_LIST_GET` | Get |
| `rt_ioctl_siwscan` | 985 | `CMD_RTPRIV_IOCTL_STA_SIOCSIWSCAN` | Set |
| `rt_ioctl_giwscan` | 1019 | ① `CMD_RTPRIV_IOCTL_STA_SIOCGIWSCAN` ② `CMD_RTPRIV_IOCTL_CHID_2_FREQ`（循环内） ③ `CMD_RTPRIV_IOCTL_STA_SCAN_END` | Get (多跳) |
| `rt_ioctl_siwessid` | 1534 | `CMD_RTPRIV_IOCTL_STA_SIOCSIWESSID` | Set |
| `rt_ioctl_giwessid` | 1571 | `CMD_RTPRIV_IOCTL_STA_SIOCGIWESSID` | Get |
| `rt_ioctl_siwnickn` | 1610 | `CMD_RTPRIV_IOCTL_STA_SIOCSIWNICKN` | Set |
| `rt_ioctl_giwnickn` | 1637 | `CMD_RTPRIV_IOCTL_STA_SIOCGIWNICKN` | Get |
| `rt_ioctl_siwrts` | 1673 | `CMD_RTPRIV_IOCTL_STA_SIOCSIWRTS` | Set |
| `rt_ioctl_giwrts` | 1707 | `CMD_RTPRIV_IOCTL_STA_SIOCGIWRTS` | Get |
| `rt_ioctl_siwfrag` | 1741 | `CMD_RTPRIV_IOCTL_STA_SIOCSIWFRAG` | Set |
| `rt_ioctl_giwfrag` | 1777 | `CMD_RTPRIV_IOCTL_STA_SIOCGIWFRAG` | Get |
| `rt_ioctl_siwencode` | 1813 | `CMD_RTPRIV_IOCTL_STA_SIOCSIWENCODE` | Set |
| `rt_ioctl_giwencode` | 1861 | `CMD_RTPRIV_IOCTL_STA_SIOCGIWENCODE` | Get |
| `rt_ioctl_setparam` | 1915 | `CMD_RTPRIV_IOCTL_PARAM_SET` | Set |
| `rt_ioctl_showparam` | 1971 | `CMD_RTPRIV_IOCTL_PARAM_SHOW` | Get |
| `rt_private_set_wsc_u32_item` | 2020 | `CMD_RTPRIV_IOCTL_STA_IW_SET_WSC_U32_ITEM` | Set |
| `rt_private_set_wsc_string_item` | 2048 | `CMD_RTPRIV_IOCTL_STA_IW_SET_WSC_STR_ITEM` | Set |
| `mt_private_meta_set` | 2085 | `CMD_MTPRIV_IOCTL_STA_META_SET` | Set |
| `mt_private_meta_qurey` | 2098 | `CMD_MTPRIV_IOCTL_STA_META_QUERY` | Get |
| `rt_private_get_statistics` | 2122 | `CMD_RTPRIV_IOCTL_STA_IW_GET_STATISTICS` | Get |
| `rt_private_show` | 2153 | `CMD_RTPRIV_IOCTL_SHOW` | Get |
| `rt_ioctl_siwmlme` | 2194 | `CMD_RTPRIV_IOCTL_STA_SIOCSIWMLME` (子命令: `RT_CMD_STA_IOCTL_IW_MLME_DEAUTH` / `RT_CMD_STA_IOCTL_IW_MLME_DISASSOC`) | Set |
| `rt_ioctl_siwauth` | 2249 | `CMD_RTPRIV_IOCTL_STA_SIOCSIWAUTH` | Set |
| `rt_ioctl_giwauth` | 2381 | `CMD_RTPRIV_IOCTL_STA_SIOCGIWAUTH` | Get |
| `rt_ioctl_siwencodeext` | 2441 | `CMD_RTPRIV_IOCTL_STA_SIOCSIWENCODEEXT` | Set |
| `rt_ioctl_giwencodeext` | 2501 | `CMD_RTPRIV_IOCTL_STA_SIOCGIWENCODEEXT` | Get |
| `rt_ioctl_siwgenie` | 2565 | *(直接返回 -EOPNOTSUPP)* | Set |
| `rt_ioctl_giwgenie` | 2585 | `CMD_RTPRIV_IOCTL_STA_SIOCGIWGENIE` | Get |
| `rt_ioctl_siwpmksa` | 2614 | `CMD_RTPRIV_IOCTL_STA_SIOCSIWPMKSA` | Set |
| `rt_ioctl_siwrate` | 2657 | `CMD_RTPRIV_IOCTL_STA_SIOCSIWRATE` | Set |
| `rt_ioctl_giwrate` | 2688 | `CMD_RTPRIV_IOCTL_STA_SIOCGIWRATE` | Get |

### 3.3 主分发函数 `rt28xx_sta_ioctl()` 直接分发

| IOCTL CMD | 行号 | 动作 | 有源码调用 |
|---|---|---|---|
| `RTPRIV_IOCTL_ATE` | 2908 | ATE 测试模式 | `RTMP_COM_IoctlHandle()` |
| `SIOCGIFHWADDR` | 2915 | 获取 MAC 地址 | `RTMP_STA_IoctlHandle(CMD_RTPRIV_IOCTL_STA_SIOCGIFHWADDR)` |
| `SIOCGIWNAME` | 2922 | -EOPNOTSUPP | 无 |
| `SIOCGIWESSID/SIOCSIWESSID` | 2925-2937 | 委托 handler | 间接 |
| `SIOCSIWNWID/SIOCGIWNWID` | 2939-2942 | -EOPNOTSUPP | 无 |
| `SIOCSIWFREQ/SIOCGIWFREQ` | 2944-2956 | 委托 handler | 间接 |
| `SIOCGIWNICKN` | 2964 | 直接调用 | `RTMP_STA_IoctlHandle(CMD_RTPRIV_IOCTL_STA_SIOCGIWNICKN)` |
| `SIOCGIWRATE/SIOCSIWRATE` | 2979-2985 | 委托 handler | 间接 |
| `SIOCGIWRTS/SIOCSIWRTS` | 2987-2998 | 委托 handler | 间接 |
| `SIOCGIWFRAG/SIOCSIWFRAG` | 3001-3012 | 委托 handler | 间接 |
| `SIOCGIWENCODE/SIOCSIWENCODE` | 3015-3031 | 委托 handler | 间接 |
| `SIOCGIWAP/SIOCSIWAP` | 3033-3044 | 委托 handler | 间接 |
| `SIOCGIWMODE/SIOCSIWMODE` | 3047-3058 | 委托 handler | 间接 |
| `SIOCGIWSENS/SIOCSIWSENS/.../SIOCSIWRETRY` | 3061-3071 | -EOPNOTSUPP | 无 |
| `RT_PRIV_IOCTL` | 3075 | Android 私有 lib | `rt_android_private_command_entry()` (有源码) |
| `RT_PRIV_IOCTL_EXT` | 3082 | 扩展私有 IOCTL | `RTMP_STA_IoctlHandle(CMD_RT_PRIV_IOCTL)` |
| `SIOCGIWPRIV` | 3088 | 复制 privtab 到用户空间 | 无 |
| `RTPRIV_IOCTL_SET` | 3108 | 委托 rt_ioctl_setparam | 间接 |
| `RTPRIV_IOCTL_STA_SHOW` | 3118 | 委托 rt_ioctl_showparam | 间接 |
| `RTPRIV_IOCTL_GSITESURVEY` | 3128 | 获取站点勘测 | `RTMP_STA_IoctlHandle(CMD_RTPRIV_IOCTL_SITESURVEY_GET)` |
| `RTPRIV_IOCTL_MAC` | 3135 | MAC 寄存器调试（DBG） | `RTMP_STA_IoctlHandle(CMD_RTPRIV_IOCTL_MAC)` |
| `RTPRIV_IOCTL_E2P` | 3141 | E2PROM 调试（DBG） | `RTMP_STA_IoctlHandle(CMD_RTPRIV_IOCTL_E2P)` |
| `SIOCETHTOOL` | 3150 | *(空，直接 break)* | 无 |
| default | 3153 | -EOPNOTSUPP | 无 |

---

## 四、有源码分析

### 4.1 边界接口签名

```c
NDIS_STATUS RTMP_STA_IoctlHandle(
    VOID *pAd,                     // [IN]  adapter 上下文 (opaque pointer)
    RTMP_IOCTL_INPUT_STRUCT *wrq,  // [IN]  IOCTL 请求结构 (可 NULL)
    UINT32 cmd,                    // [IN]  命令 ID (CMD_RTPRIV_IOCTL_* 枚举)
    ULONG subcmd,                  // [IN]  子命令 (0 或具体值)
    VOID *buf,                     // [IN/OUT] 数据缓冲区
    ULONG value,                   // [IN]  标量值
    ULONG priv_flags               // [IN]  接口类型标志
);
```

### 4.2 闭源符号清单（未在本文件定义）

| 符号 | 类别 | 推测定义位置 |
|---|---|---|
| `RTMP_STA_IoctlHandle()` | **有源码分发函数** | `os/linux/rt_os_util.h` → 闭源库 |
| `RTMP_COM_IoctlHandle()` | **通用闭源分发函数** | `os/linux/rt_os_util.h` → 闭源库 |
| `GET_PAD_FROM_NET_DEV()` | 宏 | `os/linux/rt_os_net.h` |
| `RTMP_DRIVER_IOCTL_SANITY_CHECK()` | 宏 | `os/linux/rt_os_util.h` |
| `RT_CMD_STATUS_TRANSLATE()` | 宏 | 公共头文件 |
| `RT_DEV_PRIV_FLAGS_GET()` | 宏 | 公共头文件 |
| `MTWF_DBG()` | 宏 | 公共头文件 |
| `CMD_RTPRIV_IOCTL_*` 系列常量 | 命令枚举 | `rtmp_comm.h` 或私有头文件 |
| `RT_CMD_STA_IOCTL_*` 系列结构体 | 数据结构 | `rtmp_comm.h` |
| `RTMP_IOCTL_INPUT_STRUCT` | 结构体 | 公共头文件 |
| `ralinkrate[]` | 外部数组 | "open" (行 367 声明) |
| `CipherWpa2Template[]` | 外部数组 | 行 56 声明 |
| `rt28xx_get_wireless_stats` | 函数 | 另一 OS 层文件 |
| `rt_android_private_command_entry` | 函数 | ANDROID 支持文件 |
| `get_sniffer_mode` | 函数 | 另一 OS 层文件 |
| `os_alloc_mem` / `os_free_mem` / `os_zero_mem` | 函数 | OS 抽象层 |
| `RTMP_STA_IoctlHandle` 的 Prepare 子命令 | 初始化流程 | 有源码 |

### 4.3 有源码的本质

`RTMP_STA_IoctlHandle(pAd, ...)` 是一个 **命令路由（Command Router）** 函数。它接收一个 32-bit 命令 ID 和不透明上下文 `pAd`：

```
[用户空间] → [内核 WEXT] → [本文件 handler] → RTMP_STA_IoctlHandle()
                                                     ↓
                                            (switch/case on cmd)
                                           /        |        \
                              [硬件寄存器访问]  [固件消息]  [状态查询]
                                          \        |        /
                                           [闭源核心层]
```

所有 "怎么做" 的逻辑都在闭源侧；本文件只负责：
- 将 WEXT 请求参数装填为 `RT_CMD_STA_IOCTL_*` 结构体
- 调用 `DetermineCallerInterface()` 准备接口索引
- 调用 `RTMP_STA_IoctlHandle()` → 检查返回值 → 翻译状态码

---

## 五、数据流模式分类

### 5.1 纯 Set（无返回值）

```
用户 → handler → RTMP_STA_IoctlHandle(CMD, buf) → 闭源处理 → void
```

适用: 大多数 Set 操作 (siwfreq, siwmode, siwap, siwessid, siwrts, siwfrag, siwencode, siwrate, siwauth, siwpmksa)

### 5.2 Set → Get 组合（查询）

```
用户 → handler → RTMP_STA_IoctlHandle(CMD, &local_var) → 闭源填充 → 读 local_var → 返回用户
```

适用: giwfreq, giwmode, giwap, giwessid, giwrts, giwfrag, giwencode, giwrate, giwauth, giwencodeext, giwgenie

### 5.3 多跳查询（内部多次调用有源码）

```
用户 → handler → ① RTMP_STA_IoctlHandle(GET_MODE, &mode)
                → ② RTMP_STA_IoctlHandle(CHAN_LIST_NUM, &num)
                → ③ 分配内存
                → ④ RTMP_STA_IoctlHandle(CHAN_LIST, buf)
                → ⑤ RTMP_STA_IoctlHandle(FREQ_LIST, buf)
                → 组装 range → 返回用户
```

适用: `giwrange` (4次)、`giwscan` (3次 + 循环内每 BSS 1次 chid2freq)

### 5.4 纯开源路径

```
用户 → handler → 直接返回 / 纯本地计算 → 返回
```

适用: `giwname`、`siwsens`、`giwsens`、`siwgenie` (-EOPNOTSUPP)

---

## 六、汇总表

| 维度 | 计数 |
|---|---|
| 文件总行数 | 3180 |
| 标准 WEXT handler 函数 | 34 个 |
| 私有 WEXT handler 函数 | 9 个 |
| 辅助函数 | 2 个 (`DetermineCallerInterface`, `set_quality`) |
| 调度/注册结构 | 3 个 (`rt_handler[]`, `rt_priv_handlers[]`, `rt28xx_iw_handler_def`) |
| 主分发函数 | 1 个 (`rt28xx_sta_ioctl`) |
| **跨有源码的调用点** | **~60 处** (每个 handler 1-4 次 `RTMP_STA_IoctlHandle` 调用) |
| 条件编译分支 | 38 个 (含嵌套) |
| 外部/闭源符号依赖 | ~30+ 个 |
| 调用的不同 CMD 常量 | ~35 个唯一值 |
| 独立的 CMD 枚举前缀 | `CMD_RTPRIV_IOCTL_` / `CMD_MTPRIV_IOCTL_` / `CMD_RT_PRIV_IOCTL` |
| 数据结构系列 | `RT_CMD_STA_IOCTL_*` 约 12 种 |

### 开源 vs 有源码量估算

```
本文件开源层:
  ┌─────────────────────────────────────────────────┐
  │  头文件/宏/数据结构定义      ~66 行    (2%)      │
  │  privtab[] 注册表           ~300 行   (9%)      │
  │  WEXT handler 实现体        ~2350 行  (74%)     │
  │  调度表/注册结构            ~140 行   (4%)      │
  │  主分发函数                 ~324 行   (10%)     │
  │  空行/注释                  ~? 行                │
  └─────────────────────────────────────────────────┘
  
本文件只做"翻译-路由"——每个 handler 约 90% 的代码是
  参数校验 + 结构体装填 + 有源码调用 + 结果回填
约 10% 的代码有纯粹的开源逻辑（如 giwscan 的 IE 组装）
```

---

## 七、关键结论

1. **单一闭源入口点**: 所有 IOCTL 请求最终收敛到 `RTMP_STA_IoctlHandle()`。完全可以通过 trace 该函数的 35 个命令枚举来逆向闭源侧的模块划分。

2. **pAd 是万能钥匙**: `pAd` (VOID*) 是唯一跨有源码的上下文对象。闭源侧通过它访问完整的 adapter 状态机。开源侧完全不知道 pAd 指向什么结构。

3. **命令协议是核心**: `CMD_RTPRIV_IOCTL_*` 枚举和 `RT_CMD_STA_IOCTL_*` 数据结构是开源/闭源的契约。本文档已列出全部 35+ 个命令和 12+ 个数据结构——这是闭源逆向最有价值的入口。

4. **条件编译分支以扩展特性为主**: 38 个分支中，WSC (4 处)、WCX (2 处)、WE > 17 (3 处)、ANDROID (3 处) 是最活跃的维度。核心 IOCTL 路径不受影响。

5. **状态机路径**: `rt_ioctl_siwmlme` 是唯一直接触发 MLME 状态机动作的入口（DEAUTH/DISASSOC），其余 handler 仅读写配置/状态。

---

*追溯完成时间: 2026-07-11*  
*下一阶段建议: 对 `rtmp_comm.h` 中的 `CMD_RTPRIV_IOCTL_*` 枚举进行源码级追踪，定位闭源符号表。*
