# os-M34 全链追溯分析

## 追溯目标

| 项目 | 值 |
|---|---|
| **文件1** | `rt_proc.c` (629行) |
| **文件2** | `rt_profile.c` (869行) |
| **SDK路径** | `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/` |
| **分析日期** | 2026-07-11 |
| **分析方法** | 逐行读 → 宏展开 → 函数实现定位 → 有源码标记 |

---

## 第一部分：`rt_proc.c` — 逐段拆解

### 概述

`rt_proc.c` 提供 **CSI（Channel State Information）procfs 接口**。整个文件被 `#ifdef CFG_SUPPORT_CSI` 包裹（行36/87/629），即 **CSI 功能完全受该编译开关控制**。禁用时文件编译为空。

### 行范围：1-100

```
行1-12    版权声明（MediaTek 专有）
行13-26    文件头注释
行28-33    Linux 标准头 + rt_config.h
行34       #include "rt_config.h"            → 主干包含链起点
行36-84    #ifdef CFG_SUPPORT_CSI ... #endif → 条件编译块：

[行36]   #ifdef CFG_SUPPORT_CSI
[行37-40] 宏定义：CSI_PROC_ROOT="wlan", PROC_CSI_DATA_NAME="csi_data",
          PROC_CSI_DBG_NAME="csi_debug", CSI_DATA_DIR_PATH="/proc/net/wlan"

[行42-51] 静态函数前向声明：
  - procCSIDataRead()
  - procCSIDataPrepare()
  - procCSIDataOpen()
  - procCSIDataRelease()
  - proc_csi_dbg_open()

[行55-83] 内核版本条件编译：
  ├── #if KERNEL_VERSION(5,15,0) > LINUX_VERSION_CODE  (< 5.15)
  │   ├── 行56-62: csi_debug_ops (struct file_operations)
  │   └── 行64-69: csidata_ops (struct file_operations)
  └── #else  (≥ 5.15)
      ├── 行71-76: csi_debug_ops (struct proc_ops)
      └── 行78-82: csidata_ops (struct proc_ops)

[行87]   #ifdef CFG_SUPPORT_CSI  (第二个保护块开始)
[行88-89] 静态全局变量（csi_proc_dir, csi_if_num）
[行91-100] proc_csi_dbg_info_show() 开始
```

### 行范围：100-400

```
[行100-159] proc_csi_dbg_info_show() 继续 → 完整
  调用链：
    seq->private → (RTMP_ADAPTER *)
    → pAd->rCSIInfo (CSI_INFO_T)
    → CSI_report_mode / FWVer / u4CSIBufferUsed
    → DlListForEach() 遍历 CSIStaList        → 内核链表遍历宏
    → entry_get(pAd, idx)                    → 见下方有源码分析
    → HcGetBandByWdev(pwdev)                 → hdev_ctrl.c:594

[行163-166] proc_csi_dbg_open()
  → single_open(file, proc_csi_dbg_info_show, pde_data(...))

[行168-188] procCSIDataOpen()
  内核版本条件编译 pde_data() vs PDE()->data  (行172-176)

[行190-210] procCSIDataRelease()
  同上内核版本条件编译

[行215-405] procCSIDataPrepare()  ← CSI数据打包核心函数
  构造上报给用户态的 CSI 数据包格式：
  TLV 结构：Magic(0xAABBCCDD) → TotalLen → 版本 → 类型 → BW → 时间戳 → RSSI
  → SNR → DBW → 信道索引 → TA(MAC) → 扩展 → I/Q数据 → 保留字段 → Tx/Rx索引
  → 帧模式 → 天线模式 → RX速率 → 包序列号 → TR流

  调用：
    put_unaligned() / os_move_mem()

[行407-505] procCSIDataRead()  ← CSI数据proc读取入口
  行418-422: 内核版本条件 pde_data() vs PDE()->data
  行439:     os_alloc_mem_suspend()           → rt_linux.c:388
  行451:     wait_event_interruptible()        → 内核 waitqueue
  行458:     wlanPopCSIData()                  → cmm_cfg.c:13600（开源）
  行459:     procCSIDataPrepare()              → 本文件
  行487:     copy_to_user()
```

### 行范围：400-629

```
[行507-572] csi_proc_init()
  proc_create_data() 注册 /proc/net/wlan/csi_debug_{band}
  proc_create_data() 注册 /proc/net/wlan/csi_data_{band}
  调用：hc_get_hw_band_idx(pAd)               → hdev_ctrl.h:180（宏）

[行574-628] csi_proc_deinit()
  remove_proc_entry() 双向清除

[行629]   #endif /* CFG_SUPPORT_CSI */
```

### 条件编译分支完整清单

| 条件 | 行号 | 作用 | 当前配置推测 |
|---|---|---|---|
| `#ifdef CFG_SUPPORT_CSI` | 36, 87, 629 | 整个文件启用/禁用 | 取决于 `.config` |
| `#if KERNEL_VERSION(5,15,0) > LINUX_VERSION_CODE` | 55 | `< 5.15` 用 `struct file_operations` | 当前 6.6 → 走 `#else` |
| `#else` (≥5.15) | 70 | 用 `struct proc_ops` | **已命中** |
| `#if (KERNEL_VERSION(3,10,0) <= LINUX_VERSION_CODE)` | 172, 194, 418 | `pde_data()` vs `PDE()->data` | **已命中** |

---

## 第二部分：`rt_profile.c` — 逐段拆解

### 概述

`rt_profile.c` 提供 **设备L1 profile管理**（EEPROM路径、接口名、SKU路径等）。核心数据结构是 `l1profile_info_t` 数组（`MAX_MULTI_CARD_NUM`）。

### 行范围：1-100

```
行1-12    版权声明
行13-24    文件头注释
行26-27    头文件：rt_config.h, l1profile.h

行29-31    #if defined(RLM_CAL_CACHE_SUPPORT) || defined(PRE_CAL_TRX_SET2_SUPPORT)
           → #include "phy/rlm_cal_cache.h"   ← 条件包含

行34-36    #ifdef CONFIG_FAST_NAT_SUPPORT
           → #include <net/ra_nat.h>

行38-40    #ifdef MT_FMAC
           → #include "mac_mt/fmac/mt_fmac.h"

行44-52    struct l1profile_info_t 定义
行54-59    struct l1profile_attribute_t 定义

行61-99    接口命名宏定义块（条件编译密集）：

[行61-72]  第一组：SECOND_INF_*
  #if defined(RT_CFG80211_SUPPORT)
    #ifdef CONFIG_SUPPORT_OPENWRT        → "rai0"/"rai"
    #else                                → "wlani"/"wlani"
  #else                                  → "rai0"/"rai"
  
[行79-81]  #ifdef ACTION_MONITOR_SUPPORT → SECOND_INF_ACT_MONITOR_DEV_NAME="moni"

[行83-89]  第三组：THIRD_INF_*
  #if defined(RT_CFG80211_SUPPORT)      → "wlane"/"wlane"
  #else                                  → "rae0"/"rae"

[行97-99]  #ifdef ACTION_MONITOR_SUPPORT → THIRD_INF_ACT_MONITOR_DEV_NAME="monx"
```

### 行范围：100-500

```
[行101-102] xdef_to_str / def_to_str 宏
[行104-119] 路径/芯片ID宏定义：
  FIRST_EEPROM_FILE_PATH  = "/etc_ro/Wireless/RT2860/"
  FIRST_AP_PROFILE_PATH   = "/etc/Wireless/RT2860AP/RT2860AP.dat"
  FIRST_CHIP_ID           = CONFIG_RT_FIRST_CARD 字符串化
  (SECOND/THIRD 同理)

[行121-131] #ifndef 默认值保护：
  CONFIG_RT_FIRST/SECOND/THIRD_IF_RF_OFFSET 默认 = DEFAULT_RF_OFFSET

[行133-198] l1profile_template[ MAX_MULTI_CARD_NUM ] 初始化：
  三份几乎相同的设备模板，每份包含：
    - profile_path
    - ee_info (offset, size)
    - dev_name_map (INT_MAIN, INT_MBSSID, INT_WDS, INT_APCLI, INT_P2P, INT_MONITOR, INT_MSTA, INT_ACT_MONITOR, INT_DISABLE)
    - single_sku_path, bf_sku_path
  条件编译：#ifdef ACTION_MONITOR_SUPPORT 控制 INT_ACT_MONITOR 项目

[行201-230] l1set_profile_path()          ← 设置profile路径

[行233-263] l1set_eeprom_bin()             ← 设置EEPROM二进制路径
[行265-290] l1set_eeprom_offset()          ← 设置EEPROM偏移
[行292-316] l1set_eeprom_size()            ← 设置EEPROM大小
[行318-348] l1set_eeprom_default_bin_path() ← 设置EEPROM默认路径

[行350-390] l1set_ifname()
  对rstrtok()分割的接口名列表逐个设置到 dev_name_map[type].prefix[i]

[行392-413] l1set_single_sku_path()
[行415-436] l1set_bf_sku_path()

[行438-455] l1profile_attributes[] 数组 ← handler注册表
  { "init_path",           0,           l1set_profile_path }
  { "EEPROM_name",         0,           l1set_eeprom_bin }
  { "EEPROM_offset",       0,           l1set_eeprom_offset }
  { "EEPROM_size",         0,           l1set_eeprom_size }
  { "EEPROM_def_bin_path", 0,           l1set_eeprom_default_bin_path }
  { "main_ifname",         INT_MAIN,    l1set_ifname }
  { "ext_ifname",          INT_MBSSID,  l1set_ifname }
  #ifdef WDS_SUPPORT
  { "wds_ifname",          INT_WDS,     l1set_ifname }
  #endif
  { "apcli_ifname",        INT_APCLI,   l1set_ifname }
  #ifdef SNIFFER_SUPPORT
  { "monitor_ifname",      INT_MONITOR, l1set_ifname }
  #endif
  { "single_sku_path",     0,           l1set_single_sku_path }
  { "bf_sku_path",         0,           l1set_bf_sku_path }

[行457-465] chip_id → chip_name 映射 (仅7610)
[行467-479] get_single_sku_path()
[行481-493] get_bf_sku_path()
[行495-498] get_dev_config_idx()
[行500-509] get_dev_eeprom_default_bin_path()
[行511-522] get_dev_eeprom_binary()
[行525-536] get_dev_eeprom_offset()
[行539-550] get_dev_eeprom_size()
```

### 行范围：500-869

```
[行553-596] get_dev_name_prefix()
  关键调用链：
    hc_get_hw_band_idx(pAd)                  → hdev_ctrl.h:180（宏）
    get_dev_config_idx(pAd)                  → 本文件:497
    physical_device_get_band_en(ph_dev, band_idx) → physical_device.c
    遍历 l1profile[dev_idx].dev_name_map[type_idx]
    返回 map->prefix[mac_ad_idx]

[行598-636] get_dev_l2profile()
  获取二级profile路径：
    优先：PD_GET_BAND_PROFILE_PATH(ph_dev, band_idx)  → 物理设备按band
    回退：l1profile[dev_idx].profile_path
    再回退：DEFAULT_PROFILE_PATH0 / DEFAULT_PROFILE_PATH1

[行638-650] get_dev_profile_path()

[行652-660] ResetL1profile(idx)
  memcpy(&l1profile[idx], &l1profile_template[idx], ...)

[行662-684] ShowL1profile()

[行686-693] chipname_table[]
  { 0x7902, "MT7902" }, { 0x7990, "MT7990" },
  { 0x7992, "MT7992" }, { 0x7993, "MT7993" }

[行695-704] get_chipname()

[行706-825] llget_profile_setting()  ← L1 profile 主解析函数
  核心逻辑：
    1. PD_GET_DEVICE_IDX(ph_dev)             → 物理设备索引
    2. get_chipname(ph_dev->chip_id)         → 芯片名匹配
    3. RTMPGetKeyParameter("INDEX{d}", ...)  → 找芯片名配置节
    4. 遍历 l1profile_attributes[]:
       RTMPGetKeyParameter("INDEX{d}_{attr}", ...) → 读每个属性
       执行 l1attr->handler(ph_dev, dev_idx, extra, value)
    5. 成功: l1profile[dev_idx].valid = TRUE
       失败: ResetL1profile(dev_idx) + goto err1

[行827-835] reset_dev_l1profile()
  ResetL1profile(PD_GET_DEVICE_IDX(ph_dev))

[行837-857] load_dev_l1profile() ← 入口函数
  调用链：
    os_load_code_from_bin(NULL, &buffer, L1_PROFILE_PATH, &buf_size)
    → rt_linux.c:2864（firmware 加载）
    → 若失败: buffer = l1profile_default (l1profile.h:1)
    → llget_profile_setting(ph_dev, buffer)
    → os_free_mem(buffer)

[行859-864] rt_profile_init()
  memcpy(l1profile, l1profile_template, sizeof(l1profile));

[行866-868] rt_profile_deinit()
  (空函数)
```

### 条件编译分支完整清单

| 条件 | 所在 | 作用 |
|---|---|---|
| `#if defined(RLM_CAL_CACHE_SUPPORT) \|\| defined(PRE_CAL_TRX_SET2_SUPPORT)` | 行29 | 校准缓存头 |
| `#ifdef CONFIG_FAST_NAT_SUPPORT` | 行34 | Fast NAT 头 |
| `#ifdef MT_FMAC` | 行38 | FullMAC 驱动头 |
| `#if defined(RT_CFG80211_SUPPORT)` | 行61,83 | cfg80211 接口命名分支 |
| `#ifdef CONFIG_SUPPORT_OPENWRT` | 行62 | OpenWrt vs 原生命名 |
| `#ifdef ACTION_MONITOR_SUPPORT` | 行79,97,147,168,189 | 动作监控接口命名 |
| `#ifndef CONFIG_RT_FIRST/SECOND/THIRD_IF_RF_OFFSET` | 121-131 | 默认RF偏移 |
| `#ifdef WDS_SUPPORT` | 行446 | WDS接口注册 |
| `#ifdef SNIFFER_SUPPORT` | 行450 | 嗅探接口注册 |

---

## 第三部分：调用链 → 有源码

### 核心函数调用链图

```
┌──────────────────────────────────────────────────────────────────────┐
│                         rt_proc.c                                    │
│                                                                      │
│  CSI proc 读路径:                                                    │
│  procCSIDataRead()                                                   │
│    ├── os_alloc_mem_suspend()   → rt_linux.c:388    [开源-LinuxOS]  │
│    ├── wait_event_interruptible()  → kernel [开源]                   │
│    ├── wlanPopCSIData()         → cmm_cfg.c:13600   [开源-SDK中间层] │
│    │     └── 环形缓冲区操作 (CSI_RING_SIZE)         [纯数据结构]    │
│    ├── procCSIDataPrepare()     → 本文件:215        [开源-本文件]    │
│    │     └── put_unaligned / os_move_mem           [内联/Linux]     │
│    └── copy_to_user()           → kernel [开源]                      │
│                                                                      │
│  CSI 调试信息路径:                                                   │
│  proc_csi_dbg_info_show()                                           │
│    ├── entry_get(pAd, wcid)     → mgmt_entrytb.h:1068 [INLINE-开源] │
│    ├── HcGetBandByWdev(pwdev)   → hdev_ctrl.c:594     [开源]        │
│    └── DlListForEach()          → 内核链表宏 [开源]                  │
│                                                                      │
│  CSI init/deinit:                                                    │
│  csi_proc_init()                                                     │
│    ├── hc_get_hw_band_idx()     → hdev_ctrl.h:180 [宏-开源]         │
│    ├── proc_mkdir() / proc_create_data()  → kernel [开源]           │
│    └── proc_remove_entry()                                           │
└──────────────────────────────────────────────────────────────────────┘
```

```
┌──────────────────────────────────────────────────────────────────────┐
│                       rt_profile.c                                   │
│                                                                      │
│  初始化路径:                                                         │
│  rt_profile_init()                                                   │
│    └── memcpy(l1profile, l1profile_template, ...)   [纯数据复制]    │
│                                                                      │
│  L1 Profile 加载路径:                                               │
│  load_dev_l1profile(ph_dev)                                          │
│    ├── os_load_code_from_bin()   → rt_linux.c:2864  [开源-LinuxOS]  │
│    │     └── request_firmware() / filp_open + kernel_read            │
│    ├── (失败时) l1profile_default  → l1profile.h:1  [开源-内嵌]     │
│    └── llget_profile_setting(ph_dev, buffer)                        │
│          ├── PD_GET_DEVICE_IDX()   → API宏 [宏-同层]                 │
│          ├── get_chipname()        → 本文件:695      [开源]          │
│          │     └── chipname_table[]  [静态表]                        │
│          ├── RTMPGetKeyParameter() → cmm_profile.c:79 [开源-解析器] │
│          │     └── 文本键值对解析                                    │
│          └── 遍历 handler[] → 各个 l1set_*()        [开源-本文件]   │
│                                                                      │
│  getter 函数集群:                                                    │
│  get_dev_name_prefix()                                               │
│    ├── hc_get_hw_band_idx(pAd)    → 宏 [开源]                       │
│    ├── physical_device_get_band_en() → physical_device.c  [开源]    │
│    └── l1profile[].dev_name_map 遍历                                │
│                                                                      │
│  get_dev_l2profile()                                                 │
│    ├── PD_GET_CHIP_CAP_PTR()      → API宏                            │
│    ├── PD_GET_BAND_PROFILE_PATH() → API宏                            │
│    └── l1profile[].profile_path  回退                                │
│                                                                      │
│  所有 get_dev_eeprom_*() 函数 → 直接读 l1profile[].ee_info          │
└──────────────────────────────────────────────────────────────────────┘
```

### 有源码判定标准

| 层级 | 定义 | 本项目中 |
|---|---|---|
| **A-内核** | Linux 内核导出的符号/API | `kmalloc`, `copy_to_user`, `proc_create_data`, `request_firmware`, 链表宏等 |
| **B-SDK开源** | SDK 中带完整 `.c` 源码的函数 | `wlanPopCSIData`, `os_alloc_mem_suspend`, `RTMPGetKeyParameter`, `HcGetBandByWdev` 等 |
| **C-SDK宏** | SDK header 中的宏/内联 | `PD_GET_DEVICE_IDX`, `hc_get_hw_band_idx`, `entry_get` |
| **D-SDK有源码** | 仅有声明/宏指向结构体成员，实现在**预编译对象文件**中 | 见下 |

### 有源码详细分析

#### 1. `physical_device` 结构体定义

本 SDK 中 `struct physical_device` 定义在 `hw_ctrl/physical_device.h`。其成员通过宏访问：

| 宏 | 展开 | 有源码风险 |
|---|---|---|
| `PD_GET_DEVICE_IDX(ph_dev)` | `((struct physical_device *)ph_dev)->device_idx` | **结构体布局**由有源码对象决定 |
| `PD_GET_CHIP_CAP_PTR(ph_dev)` | `(&((struct physical_device *)ph_dev)->chip_cap)` | 同上 |
| `PD_GET_BAND_PROFILE_PATH(ph_dev, b)` | `(((struct physical_device *)ph_dev)->profile_path[b])` | 同上 |

这些宏本身开源，但依赖的结构体定义若以**预编译对象文件**（`.o`）提供，则结构体内部偏移量（ABI）由有源码方锁定，开源代码只能通过宏访问。

#### 2. `RTMP_ADAPTER` 结构体

`pAd->rCSIInfo`, `pAd->band_idx`, `pAd->dev_idx`, `pAd->physical_dev` —— 结构体定义在 `include/rtmp_def.h` 中开源，成员布局可见。

#### 3. 关键外部符号

| 符号 | 定位 | 边界类型 |
|---|---|---|
| `wlanPopCSIData` | `cmm_cfg.c:13600` | **B-开源**（SDK 中间层） |
| `os_alloc_mem_suspend` | `rt_linux.c:388` | **B-转A**（包装 `kmalloc`） |
| `os_load_code_from_bin` | `rt_linux.c:2864` | **B-转A**（包装 `request_firmware`） |
| `RTMPGetKeyParameter` | `cmm_profile.c:79` | **B-开源**（配置解析） |
| `os_alloc_mem` | `rt_linux.c:3051` | **B-转A**（包装 `kmalloc`） |
| `HcGetBandByWdev` | `hdev_ctrl.c:594` | **B-开源** |
| `physical_device_get_band_en` | `physical_device.c` | **B-开源** |
| `hc_get_hw_band_idx` | `hdev_ctrl.h:180`（宏） | **C-宏** |
| `entry_get` | `mgmt_entrytb.h:1068`（INLINE） | **C-内联函数** |
| `l1profile_default` | `l1profile.h:1` | **B-开源**（内嵌默认配置） |

#### 4. 真正的有源码（D 级）

经过全链追溯，以下边界存在有源码依赖：

| 边界描述 | 依赖形式 | 影响范围 |
|---|---|---|
| `chip_mt7992.o` / `chip_mt7990.o` | 预编译对象（`chip/` 目录） | 所有芯片级操作（HW 寄存器访问、FW 下载、MCU 通信） |
| `phy/` 目录对象 | 预编译 PHY 算法 | Rate adaptation, beamforming, power control |
| `hw_ctrl/` 部分对象 | 部分预编译 | `hw_ctrl.c` 等有的开源有的有源码 |
| MAC 层固件通信 | 通过 MCU 命令接口 | `cmm_fw_uni_cmd.c` 开源但链接 `mt_cmd.o` 有源码 |

**这两个文件（`rt_proc.c`, `rt_profile.c`）本身没有任何直接调用有源码符号的行为。** 它们全部调用的是开源 SDK 中间层函数或 Linux 内核 API。真正的有源码调用链在更底层 —— 从 `cmm_cfg.c` → `chip/mt7992/` → MCU 命令（有源码，走 AndesSendCmdMsg） → 有源码对象。

---

## 第四部分：结构体关系图

```
l1profile_info_t [MAX_MULTI_CARD_NUM]         ← 全局静态数组
├── valid: BOOL
├── profile_index[L1PROFILE_INDEX_LEN]
├── profile_path[L2PROFILE_PATH_LEN]          ← "/etc/Wireless/RT2860AP/RT2860AP.dat"
├── ee_info: eeprom_flash_info
│   ├── bin_name[], offset, size
│   └── eeprom_default_bin_path[]
├── dev_name_map[]: dev_type_name_map_t        ← 接口名前缀
│   ├── type (INT_MAIN/MBSSID/...)
│   └── prefix[CFG_WIFI_RAM_BAND_NUM][IFNAMSIZ]
├── single_sku_path[]
└── bf_sku_path[]

l1profile_attributes[]                         ← handler 注册表
└── { name[L1PROFILE_ATTRNAME_LEN], extra, handler(func_ptr) }

physical_device                                ← 物理设备（由宏间接访问）
├── device_idx
├── chip_cap
├── band_en
├── profile_path[]
├── chip_id                                    ← 用于 get_chipname()
├── mac_ad_list
└── ...

RTMP_ADAPTER (pAd)                             ← 无线MAC适配器
├── rCSIInfo: CSI_INFO_T                       ← CSI 状态
│   ├── CSI_report_mode
│   ├── byte_stream
│   ├── waitq
│   ├── arCSIBuffer[CSI_RING_SIZE]
│   └── ...
├── band_idx                                   ← hc_get_hw_band_idx() 直接读
├── dev_idx
└── physical_dev                               ← 指向 physical_device
```

---

## 第五部分：汇总表

### 文件总览

| 指标 | `rt_proc.c` | `rt_profile.c` |
|---|---|---|
| 总行数 | 629 | 869 |
| 有效代码行（约） | 540 | 780 |
| 条件编译块数 | 7 | 16 |
| 条件变量种类 | 3 | 9 |
| 静态函数数 | 5 | 17 |
| 导出函数数 | 2 (`csi_proc_init/deinit`) | 12+ |
| 内部头文件引用 | `rt_config.h` | `rt_config.h`, `l1profile.h` |
| 内核API引用 | `proc_create_data`, `seq_read`, `copy_to_user`, `kmalloc`, `wait_event_interruptible` | 无直接内核API（通过 `os_` 包装调用） |
| OS抽象层引用 | `os_alloc_mem_suspend`, `os_free_mem`, `os_move_mem`, `os_zero_mem` | `os_alloc_mem`, `os_free_mem`, `os_load_code_from_bin`, `os_snprintf_error`, `os_str_tol`, `os_zero_mem` |

### 有源码汇总

| 边界级别 | 数量 | 说明 |
|---|---|---|
| A-内核API | ~10 | Linux 内核导出符号 |
| B-SDK开源 | ~8 | 有完整 `.c` 源码 |
| C-SDK宏/INLINE | ~6 | Header 中展开 |
| D-真正有源码 | **0**（直接调用） | 这两个文件不直接调用有源码符号 |

**结论：`rt_proc.c` 和 `rt_profile.c` 处于 SDK 开源上层，完全由 Linux 内核 API 和 SDK 中间层（开源代码）支撑。** 真正的有源码存在于芯片层（`chip/mt7992/`）、PHY 层（`phy/`）和部分 `hw_ctrl/` 目录的预编译对象中。向下追溯路径为：

```
rt_proc.c / rt_profile.c
  → cmm_cfg.c / cmm_profile.c (开源)
    → chip/mt7992/ (部分有源码预编译)
      → MCU 命令（有源码，走 AndesSendCmdMsg） (接口开源，固件独立)
    → hw_ctrl/ (混合)
      → PHY 算法 (有源码)
```

### 关键数据流

**Profile 数据流**：
```
文件 (/etc/wireless/mediatek/bellwether.1.dat 或 L1_PROFILE_PATH)
  → os_load_code_from_bin() [firmware接口]
  → llget_profile_setting()
    → RTMPGetKeyParameter() 解析键值对
    → l1profile[dev_idx].* 各个 handler 设置
  → 应用层 get_dev_name_prefix() / get_dev_eeprom_*() 读取
```

**CSI 数据流**：
```
FW / HW → 环形缓冲区 (prCSIInfo->arCSIBuffer[])
  → wlanPopCSIData() [出队]
  → procCSIDataPrepare() [TLV打包]
  → procCSIDataRead() → copy_to_user() [→ /proc/net/wlan/csi_data_N]
```
