# 全链追溯报告：vendor.c + rtmp_init.c

> 文件版本：package/mtk/drivers/mt_wifi7/src/mt_wifi/common/
>
> 追溯时间：2026-07-11
>
> 方法：逐行阅读，每 300 行中间报告，条件编译全分支记录，调用链追踪到有源码

---

## 目录

1. [vendor.c 分析](#1-vendorc-分析)
2. [rtmp_init.c 分析](#2-rtmp_initc-分析)
3. [有源码汇总表](#3-有源码汇总表)
4. [条件编译分支清单](#4-条件编译分支清单)
5. [调用链汇总图](#5-调用链汇总图)

---

## 1. vendor.c 分析

**总行数：1059 | 文件路径：** `common/vendor.c`
**层：** 开源（MediaTek SDK 公共代码）

### 1.1 函数清单

| # | 函数名 | 行号 | 作用域 | 功能描述 |
|---|--------|------|--------|----------|
| 1 | `show_format()` | 3 | static | 打印 VIE 操作命令格式说明 |
| 2 | `print_vie()` | 21 | global | 打印指定 wdev 的 VIE 信息（所有帧类型） |
| 3 | `vie_sanity_check()` | 56 | static | VIE 操作参数合法性检查 |
| 4 | `vie_oper_proc()` | 103 | global | **VIE 入口**：通过 iwpriv 接收参数，分派 ADD/UPDATE/REMOVE/SHOW |
| 5 | `get_vie_ctrl()` | 205 | static | 根据帧类型 bitmap 获取 VIE_CTRL 指针 |
| 6 | `insert_vie()` | 234 | static | 插入新的 VIE 节点到链表尾部 |
| 7 | `find_oui_oitype()` | 291 | global | 按 OUI+OI Type 查找已存在的 VIE |
| 8 | `add_vie()` | 318 | global | 添加/更新 VIE（先查重，再插入） |
| 9 | `do_delete_vie()` | 370 | static | 从链表中删除并释放 VIE 节点 |
| 10 | `remove_vie()` | 401 | global | 按帧类型映射移除 VIE |
| 11 | `init_vie_ctrl()` | 432 | global | 初始化 VIE 控制结构（清空链表） |
| 12 | `deinit_vie_ctrl()` | 461 | global | 反初始化 VIE 控制结构（释放所有节点） |
| 13 | `build_mtk_cap_vendor_ie()` | 489 | global | 构建 MTK OUI 的 capability vendor IE |
| 14 | `build_mtk_tlv1_vendor_ie()` | 512 | global | 构建 MTK TLV1 vendor IE（TYPE4/TYPE2/TYPE1） |
| 15 | `build_vendor_ie()` | 615 | global | **主构建函数**：构建全部 vendor IE（Ralink/MTK/Broadcom/应用 VIE） |
| 16 | `map_parse_vendor_ie()` | 769 | global | 解析 MAP 协议 vendor IE |
| 17 | `parse_caps_in_vendor_ie()` | 806 | global | 解析 TLV1 TYPE2 中的 EHT cap/op/MLD 信息 |
| 18 | `parse_mtk_tlv1_vendor_ie()` | 864 | global | 解析 MTK TLV1 vendor IE（TYPE4/TYPE2/TYPE1 分支） |
| 19 | `check_vendor_ie()` | 928 | global | **主解析函数**：检查收到的 vendor IE（Ralink/MTK/Broadcom/DPP） |
| 20 | `customer_check_vendor_ie()` | 1019 | global | 自定义客户 vendor IE 收集 |

### 1.2 调用链追溯

#### 1.2.1 `vie_oper_proc()` 调用链（入口）

```
vie_oper_proc(pAd, arg)                          [L103]
  ├── vie_sanity_check(oper, input, frm_map, len, oui, ctnt)  [L56]  ← 自包含
  ├── AtoH(oui, ie_hex_ctnt, OUI_LEN)            [rtmp_init.c:1732]  ← 同文件开源
  ├── AtoH(ctnt, ie_hex_ctnt+OUI_LEN, len-OUI_LEN)
  ├── NdisMoveMemory(&oui_oitype, ie_hex_ctnt, sizeof(UINT32))
  │     └── → **NDIS 抽象层**（有源码）
  ├── remove_vie(pAd, wdev, frm_map, oui_oitype, len, ctnt)  [L401]
  │     ├── get_vie_ctrl(wdev, &vie_ctrl, frm_type_bit)        [L205]
  │     └── find_oui_oitype(wdev, frm_type_bit, oui_oitype, &vie) [L291]
  │           └── NdisEqualMemory() → **NDIS 抽象层**
  │     └── do_delete_vie(vie_ctrl, vie) [L370]
  │           ├── os_free_mem(vie->ie_ctnt) → **OS 抽象层**
  │           └── os_free_mem(vie) → **OS 抽象层**
  ├── add_vie(pAd, wdev, frm_map, oui_oitype, len, ctnt)      [L318]
  │     ├── find_oui_oitype(...) → 先查是否存在（更新逻辑）
  │     └── insert_vie(wdev, &vie, frm_bit, oui, len, buf)     [L234]
  │           ├── os_alloc_mem(NULL, &vie, sizeof(vie)) → **OS 抽象层**
  │           ├── os_alloc_mem(NULL, &vie->ie_ctnt, len) → **OS 抽象层**
  │           ├── NdisMoveMemory() → **NDIS 抽象层**
  │           └── get_vie_ctrl(wdev, &vie_ctrl, frm_type_index) [L205]
  └── print_vie(wdev, frm_map) [L21]
        └── hex_dump() → **debug 抽象层**
```

#### 1.2.2 `build_vendor_ie()` 调用链（beacon/probe response 构建）

```
build_vendor_ie(pAd, wdev, frame_buffer, vie_frm_type)        [L615]
  ├── build_mtk_cap_vendor_ie(pAd, wdev, &mtk_ie)              [L489]
  │     └── 纯逻辑：设置 IE header、OUI、cap 位
  ├── build_mtk_tlv1_vendor_ie(pAd, wdev, frame_buf, type, tlv1_type) [L512]
  │     ├── build_mtk_cap_vendor_ie() → 上面
  │     ├── chip_determine_mlo_type(pAd, wdev) → **hc\_* 芯片层**（有源码）
  │     ├── chip_determine_hmlo_support(pAd, wdev) → **hc\_* 芯片层**（有源码）
  │     ├── eht_add_beacon_ies(wdev, &ie[0], 0) → **EHT 层**（有源码）
  │     └── MakeOutgoingFrame() → **frame 构建工具**
  ├── NdisZeroMemory() → **NDIS 抽象层**
  ├── MakeOutgoingFrame() → **frame 构建工具**
  ├── check_vendor_ie(pAd, ie_buffer, &vendor_ie) [L928] ← 用于接收端
  └── 应用 VIE（遍历 vie_ctrl->vie_in_frm 链表）
        └── NdisCopyMemory() → **NDIS 抽象层**
```

#### 1.2.3 `check_vendor_ie()` 调用链（接收端解析）

```
check_vendor_ie(pAd, ie_buffer, vendor_ie)                    [L928]
  ├── Ralink OUI (00:0C:43): ra_cap / is_rlt / ldpc / sgi  ← 纯逻辑
  ├── MediaTek OUI (00:0C:E7):
  │     ├── mtk_cap / is_mtk
  │     ├── CONFIG_MAP_SUPPORT → map_parse_vendor_ie() [L769]
  │     └── parse_mtk_tlv1_vendor_ie(pAd, ie_buffer, vendor_ie) [L864]
  │           └── parse_caps_in_vendor_ie(mtk_tlv1_type2, vendor_ie) [L806]
  │                 └── SET_VENDOR_* 宏 → 纯逻辑
  ├── Broadcom OUI (00:90:4C / 00:10:18): brcm_cap / ldpc / sgi
  ├── WH_EVENT_NOTIFIER → 自定义 OUI 匹配
  └── DPP_R2_SUPPORT → dpp_oui 匹配
```

### 1.3 有源码（vendor.c）

所有 `os_*`、`Ndis*`、`MakeOutgoingFrame`、`hc_*`(`chip_*`) 函数处于有源码：

| 函数/宏 | 边界类型 | 说明 |
|----------|----------|------|
| `os_alloc_mem()` | OS 抽象层 | 内存分配包装（kmalloc/slab 封装） |
| `os_free_mem()` | OS 抽象层 | 内存释放 |
| `os_zero_mem()` | OS 抽象层 | 内存清零 |
| `os_move_mem()` | OS 抽象层 | 内存移动 |
| `NdisMoveMemory()` | NDIS 包装层 | memcpy 封装 |
| `NdisEqualMemory()` | NDIS 包装层 | memcmp 封装 |
| `NdisCopyMemory()` | NDIS 包装层 | memcpy 封装 |
| `NdisZeroMemory()` | NDIS 包装层 | memset 封装 |
| `MakeOutgoingFrame()` | Frame 构建 | 802.11 帧组装 |
| `chip_determine_mlo_type()` | 芯片层（有源码） | MLO 芯片能力判断 |
| `chip_determine_hmlo_support()` | 芯片层（有源码） | hMLO 支持判断 |
| `eht_add_beacon_ies()` | EHT 层（有源码） | EHT beacon IE 构建 |
| `hex_dump()` | Debug 工具 | hex dump 打印 |
| `HcGetBandByWdev()` | 芯片层（有源码） | 获取 wdev 的 HW band |
| `MTWF_PRINT()` / `MTWF_DBG()` | 打印抽象层 | printk/dev_dbg 封装 |

---

## 2. rtmp_init.c 分析

**总行数：2185 | 文件路径：** `common/rtmp_init.c`
**层：** 开源（MediaTek SDK 公共代码 — 初始化/配置/工具层）

### 2.1 函数清单

| # | 函数名 | 行号 | 作用域 | 功能描述 |
|---|--------|------|--------|----------|
| 1 | `RTMPAllocGlobalUtility()` | 41 | global | 初始化 UTIL 模块（`RtmpUtilInit()`） |
| 2 | `RTMPAllocAdapterBlock()` | 68 | global | **核心**：分配 RTMP_ADAPTER 数据块 + 基础初始化 |
| 3 | `NICInitAsicFromEEPROM()` | 190 | global | 从 EEPROM 初始化 ASIC（天线、温补） |
| 4 | `WfMcuSysInit()` | 214 | global | MCU 系统初始化 |
| 5 | `WfMcuSysExit()` | 222 | global | MCU 系统退出 |
| 6 | `WfEPROMSysInit()` | 231 | global | EEPROM 系统初始化（e2p hook + 读取 + 射频初始化） |
| 7 | `WfEPROMSysExit()` | 250 | global | EEPROM 系统退出 |
| 8 | `NICInitializeAdapter()` | 274 | global | **硬件初始化**：MAC Init → PHY Init |
| 9 | `RTMPCompareMemory()` | 317 | global | 内存比较（返回大小关系，非简单相等） |
| 10 | `RTMPZeroMemory()` | 358 | global | 内存清零 |
| 11 | `RTMPMoveMemory()` | 391 | global | 内存复制 |
| 12 | `UserCfgExit()` | 408 | global | 用户配置退出（清理所有子模块） |
| 13 | `UserCfgInit()` | 625 | global | **超长函数（~1070行）**：用户配置初始化 |
| 14 | `BtoH()` | 1700 | global | ASCII 十六进制字符 → byte |
| 15 | `AtoH()` | 1732 | global | ASCII 十六进制字符串 → 字节数组 |
| 16 | `RTMPSetTimer()` | 1765 | global | 设置内核定时器 |
| 17 | `RTMPModTimer()` | 1825 | global | 修改内核定时器 |
| 18 | `RTMPCancelTimer()` | 1877 | global | 取消内核定时器 |
| 19 | `RTMPReleaseTimer()` | 1918 | global | 释放内核定时器 |
| 20 | `RTMPEnableRxTx()` | 1970 | global | 启用 RX/TX（调用 `AsicSetMacTxRx()`） |
| 21 | `CfgInitHook()` | 1983 | global | 配置初始化钩子（当前空实现） |
| 22 | `get_netdev_from_bssid()` | 1988 | global | 通过 wdev_idx 获取对应 net_device |
| 23 | `RtmpRaDevCtrlInit()` | 2004 | global | **设备控制初始化**（模式设置、HW 资源、Hook） |
| 24 | `RtmpRaDevCtrlExit()` | 2072 | global | **设备控制退出**（释放所有资源） |
| 25 | `RTMP_11N_D3_TimerInit()` | 2117 | global | 802.11n D3 定时器初始化 |
| 26 | `RTMP_11N_D3_TimerRelease()` | 2122 | global | 802.11n D3 定时器释放 |
| 27 | `csi_support_init()` | 2135 | global | CSI 支持初始化（procfs、等待队列、定时器） |
| 28 | `csi_support_deinit()` | 2152 | global | CSI 支持反初始化 |

### 2.2 调用链追溯

#### 2.2.1 初始化路径 — `RTMPAllocAdapterBlock()` 调用链

```
RTMPAllocAdapterBlock(handle, ppAdapter, type)                 [L68]
  ├── RTMPAllocGlobalUtility() [L41]
  │     └── RtmpUtilInit() → **工具层初始化**（有源码）
  ├── AdapterBlockAllocateMemory(handle, &pAd, sizeof(RTMP_ADAPTER))
  │     └── → **OS 内存分配层**（有源码）
  ├── initList() → **链表工具**（开源? list.h）
  ├── NdisAllocateSpinLock() → **NDIS 锁抽象层**（有源码）
  ├── RtmpOsStatsAlloc(&pAd->stats, &pAd->iw_stats) → **OS 统计层**（有源码）
  │     └── if FAIL → RtmpOsVfree(pAd) → **OS VM 释放**
  ├── rlmCalCacheInit(pAd, &pAd->rlmCalCache) [COND: RLM_CAL_CACHE_SUPPORT]
  │     └── → **RLM 校准缓存层**（有源码）
  ├── MlmeQueueInit(pAd) → **MLME 队列初始化**（有源码）
  ├── hdev_ctrl_init(pAd, type) → **HDEV 控制层初始化**（闭源关键边界）
  ├── wpf_config_init(pAd) → **WiFi Profile 配置初始化**
  ├── diag_ctrl_alloc(pAd) [COND: WIFI_DIAG] → **诊断控制分配**（有源码）
  └── 返回值：pAd 指针
```

#### 2.2.2 硬件初始化路径 — `NICInitializeAdapter()` 调用链

```
NICInitializeAdapter(pAd)                                       [L274]
  ├── WfMacInit(pAd) → **WiFi MAC 初始化**（闭源—芯片驱动核心）
  │     └── if FAIL → goto err
  └── WfPhyInit(pAd) → **WiFi PHY 初始化**（闭源—芯片驱动核心）
```

#### 2.2.3 MCU 固件路径 — `WfMcuSysInit()` / `WfMcuSysExit()`

```
WfMcuSysInit(pAd)                                              [L214]
  ├── MCU_CTRL_INIT(pAd) → **MCU 控制宏**（有源码）
  └── chip_fw_init(pAd) → **芯片固件加载**（有源码）

WfMcuSysExit(pAd)                                              [L222]
  └── MCUSysExit(pAd) → **MCU 系统退出**（有源码）
```

#### 2.2.4 EEPROM 路径 — `WfEPROMSysInit()` 调用链

```
WfEPROMSysInit(pAd, is_cal, dbdc_mode)                         [L231]
  ├── RtmpChipOpsEepromHook(pAd, E2P_NONE) → **芯片 EEPROM 操作钩子**（有源码）
  ├── NICReadEEPROMParameters(pAd, mac, is_cal) → **EEPROM 读取**（有源码）
  ├── hc_radio_init(pAd, pAd->RfIcType, dbdc_mode) → **射频 HAL 初始化**（有源码）
  ├── HcGetRadioRfIC(pAd) → **RF IC 获取**（有源码）
  └── RTMP_NET_DEV_NICKNAME_INIT(pAd) → **网卡命名宏**（有源码）
```

#### 2.2.5 用户配置路径 — `UserCfgInit()` 调用链（核心配置函数）

```
UserCfgInit(pAd)                                                [L625]
  ├── hc_get_chip_cap(pAd->hdev_ctrl) → **芯片能力获取**（有源码）
  ├── hc_get_arch_ops(pAd->hdev_ctrl) [COND: SINGLE_SKU_V2] → **架构操作**（有源码）
  ├── wpf_init(pAd) → **WiFi Profile 初始化**
  ├── greenap_init(pAd) [COND: GREENAP_SUPPORT] → **Green AP**（有源码）
  ├── wdev_ap_default_init(pAd, wdev) [COND: AP] → **AP wdev 默认初始化**
  ├── wdev_sta_default_init(pAd, wdev) [COND: APCLI] → **STA wdev 默认初始化**
  ├── FT_CfgInitial(pAd) [COND: DOT11R_FT_SUPPORT] → **802.11r FT**
  ├── ChannelOpCtrlInit(pAd) → **信道操作控制**
  ├── ChannelPriorityOpCtrlInit(pAd) → **信道优先级控制**
  ├── DfsParamInit(pAd) [COND: MT_DFS_SUPPORT] → **DFS 参数**（有源码）
  ├── scan_partial_init(pAd) → **扫描部分初始化**
  ├── LteSafeChannelInit(pAd) [COND: WIFI_MD_COEX] → **LTE 共存**
  ├── hc_init_ChCtrl(pAd) → **信道控制 HAL**（有源码）
  ├── hc_init_ACSChCtrl(pAd) [COND: AP] → **ACS 信道控制 HAL**（有源码）
  ├── vow_variable_reset(pAd) [COND: AP] → **VOW 变量重置**
  ├── ant_diversity_ctrl_init/reset [COND: ANTENNA_DIVERSITY] → **天线分集**（有源码）
  ├── acs_config_init(pAd) [COND: AP_SCAN] → **ACS 配置**
  └── wkup_cond_init(pAd) [COND: WLAN_WAKEUP_EVENT] → **唤醒条件**
```

#### 2.2.6 定时器路径

```
RTMPSetTimer(pTimer, Value)                                    [L1765]
  ├── OS_SEM_LOCK(pTimer->timer_lock) → 锁
  ├── RTMP_SetPeriodicTimer(&pTimer->TimerObj, Value) [periodic]
  │     └── → **内核定时器 API**（闭源包装）
  └── RTMP_OS_Add_Timer(&pTimer->TimerObj, Value) [one-shot]
        └── → **内核定时器 API**（闭源包装）

RTMPCancelTimer(pTimer, pCancelled)                             [L1877]
  ├── RTMP_OS_Del_Timer(&pTimer->TimerObj, pCancelled)
  │     └── → **内核定时器 API**（闭源包装）
  └── RtmpTimerQRemove(mac_ad, pTimer) [COND: RTMP_TIMER_TASK_SUPPORT]
        └── → **定时器队列**（可能开源）
```

#### 2.2.7 设备控制路径 — `RtmpRaDevCtrlInit()`

```
RtmpRaDevCtrlInit(pAdSrc, infType)                             [L2004]
  ├── RtmpRaDevCtrlInit 本身大部分是设置字段
  ├── hdev_resource_init(pAd->hdev_ctrl) → **HDEV 硬件资源初始化**（有源码）
  └── WLAN_HOOK_INIT() → **WLAN 钩子模块初始化**（有源码）
```

### 2.3 有源码（rtmp_init.c）

**一级有源码函数（直接调用的外部函数）：**

| 函数/宏 | 边界类型 | 作用 |
|----------|----------|------|
| `RtmpUtilInit()` | 工具层 | UTIL 模块初始化 |
| `AdapterBlockAllocateMemory()` | 内存抽象 | 适配器内存分配 |
| `initList()` | 链表 | 链表初始化（可能是 inline） |
| `NdisAllocateSpinLock()` | NDIS 锁 | 自旋锁分配 |
| `NdisFreeSpinLock()` | NDIS 锁 | 自旋锁释放 |
| `RtmpOsStatsAlloc()` | OS 统计 | 统计结构分配 |
| `RtmpOsVfree()` | OS 虚拟内存 | 虚拟内存释放 |
| `MlmeQueueInit()` | MLME 队列 | 管理帧队列初始化 |
| `hdev_ctrl_init()` | HDEV 层 | **硬件设备控制初始化** |
| `hdev_resource_init()` | HDEV 层 | **硬件资源初始化** |
| `hc_get_chip_cap()` | HAL 层 | 芯片能力获取 |
| `hc_get_arch_ops()` | HAL 层 | 架构操作集获取 |
| `hc_get_hw_band_idx()` | HAL 层 | 硬件 band 索引 |
| `hc_radio_init()` / `hc_radio_exit()` | HAL 层 | 射频 HAL |
| `hc_init_ChCtrl()` | HAL 层 | 信道控制 HAL |
| `hc_init_ACSChCtrl()` | HAL 层 | ACS 信道控制 HAL |
| `HcGetRadioRfIC()` | HAL 层 | RF IC 类型获取 |
| `HcGetBandByWdev()` | HAL 层 | wdev band 获取 |
| `WfMacInit()` | MAC 层 | **WiFi MAC 初始化**（固件路径） |
| `WfPhyInit()` | PHY 层 | **WiFi PHY 初始化**（射频路径） |
| `MCU_CTRL_INIT()` | MCU 宏 | MCU 控制初始化 |
| `chip_fw_init()` | 芯片层 | 芯片固件加载 |
| `MCUSysExit()` | MCU 层 | MCU 系统退出 |
| `RtmpChipOpsEepromHook()` | 芯片操作 | EEPROM 操作钩子注册 |
| `NICReadEEPROMParameters()` | EEPROM 层 | EEPROM 参数读取 |
| `RTMP_CHIP_ASIC_INIT_TEMPERATURE_COMPENSATION()` | 芯片宏 | ASIC 温补初始化 |
| `AsicSetRxStream()` / `AsicSetTxStream()` | ASIC 层 | ASIC 天线流设置 |
| `RTMP_EEPROM_ASIC_INIT()` | 芯片宏 | EEPROM ASIC 初始化 |
| `RTMP_NET_DEV_NICKNAME_INIT()` | 网卡命名宏 | 设备名称初始化 |
| `RTMP_OS_INIT_COMPLETION()` / `RTMP_OS_COMPLETE_ALL()` | OS 完成量 | completion 封装 |
| `RTMP_SetPeriodicTimer()` / `RTMP_OS_Add_Timer()` / `RTMP_OS_Del_Timer()` / `RTMP_OS_Mod_Timer()` | 内核定时器 | 内核 timer_list 封装 |
| `wpf_init()` / `wpf_config_init()` / `wpf_config_exit()` / `wpf_exit()` | WiFi Profile | 配置 profile（部分有源码） |
| `wdev_ap_default_init()` / `wdev_sta_default_init()` | wdev 层 | wifi_dev 初始化（可能开源） |
| `DfsParamInit()` | DFS 层 | DFS 参数初始化 |
| `LteSafeChannelInit()` / `LteSafeChannelDeinit()` | LTE 共存 | LTE 安全信道 |
| `FW_LOG_DUMP` 相关 (`snprintf`) | User space | 固件日志路径 |
| `NdisGetSystemUpTime()` | OS 时间 | jiffies 封装 |
| `RTMPClearAllIdsCounter()` | IDS 层 | 入侵检测 |
| `FT_CfgInitial()` | 802.11r | Fast Transition |
| `csi_proc_init()` / `csi_proc_deinit()` | procfs | CSI proc 文件系统 |
| `init_waitqueue_head()` | kernel | 内核等待队列 |

---

## 3. 有源码汇总表

### 3.1 闭源层级关系

```
User / Userspace (iwpriv, hostapd, cfg80211)
        │
        ▼
┌──────────────────────────────────────┐
│  OS Abstraction Layer (os_*)         │ ← 半开源/NDIS 兼容层
│  NDIS Wrapper (Ndis*)                │
│  Print/Debug (MTWF_PRINT/DBG)       │
├──────────────────────────────────────┤
│  WiFi Profile (wpf_*)                │ ← 部分开源
│  wdev init (wdev_*_default_init)     │
├──────────────────────────────────────┤
│  Frame Builder (MakeOutgoingFrame)    │ ← 工具层
├──────────────────────────────────────┤
│  MLME / Scan                         │ ← 半开源（部分见其他文件）
├──────────────────────────────────────┤
│  HW Control Layer (hc_*)            │ ◄══ 有源码主入口
│  HDEV (hdev_ctrl_init/resource)     │
├──────────────────────────────────────┤
│  ASIC Register Access (Asic*)        │ ◄══ 闭源（直接芯片寄存器）
│  Chip Ops (chip_*, RtmpChipOps*)    │
│  MAC/PHY Init (WfMacInit/PhyInit)   │
│  MCU/FW (MCU_CTRL_INIT, chip_fw)    │
├──────────────────────────────────────┤
│  Kernel / Hardware                   │
└──────────────────────────────────────┘
```

### 3.2 调用链中的有源码（按出现顺序）

| 边界入口 | 被调用位置（文件:行） | 下一级闭源层级 |
|----------|----------------------|----------------|
| `os_alloc_mem()` | vendor.c:117, 247, 252, 346; rtmp_init.c:1416 | → kmalloc/slab |
| `os_free_mem()` | vendor.c:199, 201, 254, 267, 344, 395, 396, 448, 453, 475, 480; rtmp_init.c:137 | → kfree |
| `NdisMoveMemory()` | vendor.c:167, 257, 260, 350, 999 | → memcpy |
| `NdisEqualMemory()` | vendor.c:307, 943, 950, 983, 990, 995, 1029 | → memcmp |
| `NdisCopyMemory()` | vendor.c:754, 797, 799, 801 | → memcpy |
| `NdisZeroMemory()` | vendor.c:530, 538, 551, 568, 662, 685, 686, 728, 751; rtmp_init.c:897 | → memset |
| `MakeOutgoingFrame()` | vendor.c:580, 587, 596, 605, 676, 700, 704, 718, 737, 756 | → 802.11 frame 组装 |
| `chip_determine_mlo_type()` | vendor.c:541 | → hc_* → HAL |
| `chip_determine_hmlo_support()` | vendor.c:542 | → hc_* → HAL |
| `eht_add_beacon_ies()` | vendor.c:560 | → EHT/MLO |
| `hc_radio_init()` | rtmp_init.c:239 | → HAL RF |
| `hc_radio_exit()` | rtmp_init.c:252 | → HAL RF |
| `hdev_ctrl_init()` | rtmp_init.c:160 | → HDEV |
| `hdev_resource_init()` | rtmp_init.c:2042 | → HDEV HW 资源 |
| `WfMacInit()` | rtmp_init.c:278 | → MAC 固件 |
| `WfPhyInit()` | rtmp_init.c:286 | → PHY/射频 |
| `MCU_CTRL_INIT()` | rtmp_init.c:216 | → MCU |
| `chip_fw_init()` | rtmp_init.c:217 | → 固件加载 |
| `NICReadEEPROMParameters()` | rtmp_init.c:238 | → EEPROM 驱动 |
| `AsicSetRxStream()` / `AsicSetTxStream()` | rtmp_init.c:198, 204 | → ASIC 寄存器 |
| `DfsParamInit()` | rtmp_init.c:1286 | → DFS HAL |
| `RtmpUtilInit()` | rtmp_init.c:44 | → UTIL 工具 |

---

## 4. 条件编译分支清单

### vendor.c 条件编译

| 条件宏 | 影响代码段 | 功能 |
|--------|-----------|------|
| `CONFIG_STA_SUPPORT` | L127-133, L200-206 | STA 模式的 wdev 获取和 TX 流设置 |
| `CONFIG_AP_SUPPORT` | L134-140, L949+ | AP 模式的 wdev 获取和配置 |
| `MWDS` | L504-508, L966-972 | MWDS 能力 IE |
| `MT_MAC` | L627-724 | MediaTek MAC 专有 IE（OUI 00:0C:E7）和 VHT IE |
| `DOT11_EHT_BE` | L521-563, L593-601, L827-857, L912 | EHT/BE（Wi-Fi 7）TLV1 TYPE2 |
| `MLR_SUPPORT` | L525-577, L602-610, L910-915 | MLR（Multi-Link Replication）TLV1 TYPE1 |
| `VHT_TXBF_2G_EPIGRAM_IE` | L651-660, L726-742 | Broadcom 2G TxBF 兼容 IE（OUI 00:90:4C） |
| `WH_EVENT_NOTIFIER` | L713-722, L992-1001 | WH 事件通知自定义 OUI |
| `CONFIG_MAP_SUPPORT` | L768-804, L832-854, L955-960, L962-966 | EasyMesh MAP R3/R4 协议 IE |
| `MAP_MLO_UPLINK` | L771, 786, 792 | MAP MLO 上行速率（4字节 vs 2字节） |
| `DPP_SUPPORT` | L937-939 | DPP OUI 定义 |
| `DPP_R2_SUPPORT` | L1002-1007 | DPP R2 CCE vendor IE |
| `CUSTOMER_VENDOR_IE_SUPPORT` | L1018-1059 | 客户自定义 vendor IE 收集 |
| `RT_CFG80211_SUPPORT` | L940-941, L1008-1009 | CFG80211 路径（当前为空） |

### rtmp_init.c 条件编译

| 条件宏 | 影响代码段 | 功能 |
|--------|-----------|------|
| `ZERO_PKT_LOSS_SUPPORT` | L27-29, L428-445, L639-641, L850-861 | 零丢包切换支持 |
| `RLM_CAL_CACHE_SUPPORT` | L31-33, L126-128 | RLM 校准缓存 |
| `PRE_CAL_TRX_SET2_SUPPORT` | L31-33 | 预校准 TRX SET2 |
| `DBG` | L36-38 | 调试 CipherName 数组 |
| `CONFIG_AP_SUPPORT` | L106-114, L421-491, L848+, L939-940, L948-1178, L1207-1218, L1230-1233, L1371-1378, L1386-1392, L2018-2022, L2114-2131 | AP 模式大量代码 |
| `APCLI_SUPPORT` | L107-113, L1102-1148, L1373-1377 | AP Client 支持 |
| `MAC_REPEATER_SUPPORT` | L108-113 | MAC 中继器 |
| `GREENAP_SUPPORT` | L115-117, L941-943 | Green AP 节能 |
| `IWCOMMAND_CFG80211_SUPPORT` | L120-122 | cfg80211 iwcommand |
| `HOSTAPD_MBSS_SUPPORT` | L120-122 | hostapd MBSS |
| `MTK_HOSTAPD_SUPPORT` | L123-125, L968-975 | MTK hostapd |
| `CONFIG_MAP_SUPPORT` | L123-125, L961-966, L982-987, L968-975 | EasyMesh MAP |
| `MAP_R3` | L123-125, L968-975 | MAP R3 |
| `MAP_R4` | L963-965 | MAP R4 |
| `MAC_INIT_OFFLOAD` | L197 (反向) | MAC 初始化卸载 |
| `CONFIG_STA_SUPPORT` | L200-206, L502-536, L1430-1529 | STA 模式初始化 |
| `WIFI_DIAG` | L165-167 | 诊断控制 |
| `VLAN_SUPPORT` | L834-836, L1004-1010 | VLAN 功能 |
| `DOT11_N_SUPPORT` | L880-910, L1519-1521, L2115-2131 | 802.11n HT |
| `DOT11N_DRAFT3` | L883-898, L2114-2131 | 802.11n D3 OBSS |
| `DOT11_EHT_BE` | L911-913, L989-992, L1052-1055, L1686-1690 | EHT/BE Wi-Fi 7 |
| `TXBF_SUPPORT` | L916-921 | TxBF |
| `RATE_ADAPT_AGBS_SUPPORT` | L922-928 | 速率自适应 |
| `LED_CONTROL_SUPPORT` | L452-459, L802-805 | LED 控制 |
| `RADIUS_MAC_ACL_SUPPORT` | L461-485 | RADIUS MAC ACL |
| `DATA_TXPWR_CTRL` | L496-499, L1214-1217 | 数据 TX 功率控制 |
| `WSC_STA_SUPPORT` | L516-532 | WSC STA |
| `WSC_INCLUDED` | L1091-1101, L1251-1254 | WSC 包含 |
| `LINUX` | L539-551 | Linux 特定 |
| `DOT11_SAE_SUPPORT` | L540-555, L1615-1617 | SAE |
| `CONFIG_OWE_SUPPORT` | L540-551 | OWE |
| `RT_CFG80211_SUPPORT` | L416-419, L541-553, L1493-1497 | CFG80211 |
| `MULTI_INF_SUPPORT` | L542-548 | 多接口 |
| `RATE_PRIOR_SUPPORT` | L410-415, L556-569, L1638-1641 | 速率优先级 |
| `WIFI_MD_COEX_SUPPORT` | L572-574, L1280-1283, L2037-2039 | LTE/WiFi 共存 |
| `MAP_BL_SUPPORT` | L575-598, L983-987 | MAP 黑名单 |
| `CFG_SUPPORT_FALCON_PP` | L600-603, L1687-1690 | Falcon 乒乓 |
| `SINGLE_SKU_V2` | L633-634, L654-657 | 单 SKU V2 |
| `TX_POWER_CONTROL_SUPPORT` | L659-664 | TX 功率控制 |
| `TX_POWER_CONTROL_SUPPORT_V2` | L665-679 | TX 功率控制 V2 |
| `LINK_TEST_SUPPORT` | L684-752 | 链路测试 |
| `ETSI_RX_BLOCKER_SUPPORT` | L754-782 | ETSI RX 阻塞器 |
| `PEAK_ENHANCE` | L828-830, L1567-1569 | 峰值增强 |
| `MBSS_DTIM_SUPPORT` | L1045-1048 | MBSS DTIM |
| `A4_CONN` | L1034-1043, L1157-1162 | A4 连接 |
| `IGMP_SNOOP_SUPPORT` | L1034-1043, L1157-1162 | IGMP 侦听 |
| `IDS_SUPPORT` | L1076-1087 | 入侵检测 |
| `WDS_SUPPORT` | L1088-1090 | WDS |
| `BT_APCLI_SUPPORT` | L1105-1107 | BT APCLI |
| `BW_VENDOR10_CUSTOM_FEATURE` | L1108-1114 | 带宽厂商定制 |
| `APCLI_CFG80211_SUPPORT` | L1124-1138 | APCLI CFG80211 |
| `APCLI_AUTO_CONNECT_SUPPORT` | L1120-1122, L1310-1318 | APCLI 自动连接 |
| `APCLI_CONNECTION_TRIAL` | L1139-1141 | APCLI 连接尝试 |
| `CUSTOMER_VENDOR_IE_SUPPORT` | L1025-1033, L1142-1147, L1151-1153 | 客户 vendor IE |
| `VOW_SUPPORT` | L1167-1177 | VOW QoS |
| `ETH_CONVERT_SUPPORT` | L1179-1191, L1457-1461 | 以太网转换 |
| `DOT11R_FT_SUPPORT` | L1208-1210, L1508-1510 | 802.11r FT |
| `AP_SCAN_SUPPORT` | L862-865, L1234-1248 | AP 扫描 |
| `WOW_SUPPORT` / `NEW_WOW_SUPPORT` / `MT_WOW_SUPPORT` | L1256-1268 | WoWLAN |
| `RTMP_MAC_USB` | L1256 | USB MAC WoW |
| `MT_DFS_SUPPORT` | L1285-1294 | MTK DFS |
| `MICROWAVE_OVEN_SUPPORT` | L1325-1333 | 微波炉检测 |
| `DYNAMIC_VGA_SUPPORT` | L1334-1338 | 动态 VGA |
| `DOT11_VHT_AC` | L1339-1341 | VHT AC |
| `SNIFFER_SUPPORT` | L1345-1349 | 嗅探器 |
| `SNIFFER_RADIOTAP_SUPPORT` | L1351-1353 | Radiotap 嗅探 |
| `ROAMING_ENHANCE_SUPPORT` | L1374-1377 | 漫游增强 |
| `INTERNAL_CAPTURE_SUPPORT` | L1393-1423 | 内部捕获 |
| `WIFI_SPECTRUM_SUPPORT` | L1393-1423 | Wi-Fi 频谱 |
| `PHY_ICS_SUPPORT` | L1425-1427 | PHY ICS |
| `EXT_BUILD_CHANNEL_LIST` | L1479-1481 | 扩展信道列表 |
| `PROFILE_STORE` | L1441-1443 | Profile 存储 |
| `IP_ASSEMBLY` | L1458-1461, L1525-1527 | IP 组装 |
| `SMART_CARRIER_SENSE_SUPPORT` | L1532-1553 | 智能载波感知 |
| `PKT_BUDGET_CTRL_SUPPORT` | L1571-1577 | 包预算控制 |
| `TX_AGG_ADJUST_WKR` | L1578-1580 | TX 聚合调整 |
| `HTC_DECRYPT_IOT` | L1581-1583 | HTC 解密 IoT |
| `DHCP_UC_SUPPORT` | L1584-1586 | DHCP 单播 |
| `DSCP_PRI_SUPPORT` | L1602-1611 | DSCP 优先级 |
| `AIR_MONITOR` | L1612-1614 | 空中监控 |
| `MBO_SUPPORT` | L1615-1617 | MBO |
| `WAPP_SUPPORT` | L1618-1620 | WAPP |
| `FW_LOG_DUMP` | L637-638, L1621-1637 | 固件日志转储 |
| `PER_PKT_CTRL_FOR_CTMR` | L1653-1655 | 每包 CTMR 控制 |
| `ANTENNA_DIVERSITY_SUPPORT` | L629-631, L1657-1661 | 天线分集 |
| `DABS_QOS` | L1663-1668 | DABS QoS |
| `IXIA_C50_MODE` | L1672-1679 | Ixia C50 模式 |
| `DELAY_TCP_ACK_V2` | L1681-1684 | 延迟 TCP ACK |
| `SW_CONNECT_SUPPORT` | L1692-1694 | 软件连接 |
| `RTMP_TIMER_TASK_SUPPORT` | L1879-1907 | 定时器任务 |
| `FW_DUMP_SUPPORT` | L2007-2010, L2092-2103 | 固件转储 |
| `CONFIG_CSO_SUPPORT` | L2047-2052 | CSO 卸载 |
| `MCS_LUT_SUPPORT` | L2053-2065 | MCS LUT |
| `CFG_SUPPORT_CSI` | L2133-2184 | CSI 支持 |

---

## 5. 调用链汇总图

### 5.1 vendor.c 调用拓扑

```
用户态 (iwpriv ra0 set vie_op=...)
        │
        ▼
vie_oper_proc() ─────────────────────── iwpriv VIE 操作入口
  ├── vie_sanity_check()          参数校验（纯逻辑）
  ├── remove_vie()                VIE 删除
  │     ├── get_vie_ctrl()        帧类型选择
  │     ├── find_oui_oitype()     OUI 查找
  │     └── do_delete_vie()       链表删除+释放
  ├── add_vie()                   VIE 添加/更新
  │     ├── find_oui_oitype()     OUI 查重
  │     └── insert_vie()          链表尾部插入
  └── print_vie()                 VIE 打印
        └── hex_dump()            → 闭源

build_vendor_ie() ─────────────────── Beacon/ProbeResp IE 构建
  ├── build_mtk_cap_vendor_ie()    MTK 能力 IE
  ├── build_mtk_tlv1_vendor_ie()   MTK TLV1 IE
  │     ├── chip_determine_mlo_type()      → 闭源 (HAL)
  │     ├── chip_determine_hmlo_support()  → 闭源 (HAL)
  │     ├── eht_add_beacon_ies()           → 闭源 (EHT)
  │     └── MakeOutgoingFrame()            → 闭源 (Frame)
  └── 应用自定义 VIE（vie_ctrl 链表遍历）

check_vendor_ie() ─────────────────── 接收端 vendor IE 解析
  ├── Ralink OUI (00:0C:43)        256QAM
  ├── MediaTek OUI (00:0C:E7)      MAP + TLV1
  │     ├── map_parse_vendor_ie()   MAP 信息
  │     └── parse_mtk_tlv1_vendor_ie()
  │           └── parse_caps_in_vendor_ie()   EHT cap/op/ML
  ├── Broadcom OUI (00:90:4C)      TxBF 兼容
  ├── Custom OUI (WH_EVENT_NOTIFIER)
  └── DPP OUI (50:6F:9A)
```

### 5.2 rtmp_init.c 调用拓扑

```
驱动加载入口
        │
        ▼
RtmpRaDevCtrlInit() ─────────────── 设备控制初始化
  ├── hdev_resource_init()         → 闭源 (HDEV)
  ├── WLAN_HOOK_INIT()             → 闭源
  └── ...

RTMPAllocAdapterBlock() ─────────── 适配器块分配
  ├── RTMPAllocGlobalUtility()
  │     └── RtmpUtilInit()         → 闭源
  ├── AdapterBlockAllocateMemory() → 闭源
  ├── NdisAllocateSpinLock()       → 闭源
  ├── RtmpOsStatsAlloc()           → 闭源
  ├── rlmCalCacheInit()            → 闭源 (COND)
  ├── MlmeQueueInit()              → 闭源
  ├── hdev_ctrl_init()             → 闭源 (HDEV)
  ├── wpf_config_init()
  └── diag_ctrl_alloc()            → 闭源 (COND)

UserCfgInit() ───────────────────── 用户配置初始化 (~1070行)
  ├── hc_get_chip_cap()            → 闭源
  ├── wpf_init()
  ├── [大量条件编译参数初始化]
  ├── [AP/STA/APCLI wdev 初始化]
  ├── ChannelOpCtrlInit()
  ├── DfsParamInit()               → 闭源 (COND)
  ├── LteSafeChannelInit()         → 闭源 (COND)
  ├── hc_init_ChCtrl()             → 闭源
  └── ...

NICInitializeAdapter() ──────────── NIC 硬件初始化
  ├── WfMacInit()                  → 闭源 (MAC 层)
  └── WfPhyInit()                  → 闭源 (PHY 层)

WfMcuSysInit() ──────────────────── MCU 系统初始化
  ├── MCU_CTRL_INIT()              → 有源码（走 AndesSendCmdMsg）
  └── chip_fw_init()               → 闭源 (FW 加载)

WfEPROMSysInit() ────────────────── EEPROM 系统初始化
  ├── RtmpChipOpsEepromHook()      → 闭源
  ├── NICReadEEPROMParameters()    → 闭源
  ├── hc_radio_init()              → 闭源 (RF)
  └── RTMP_NET_DEV_NICKNAME_INIT() → 闭源

定时器管理
  ├── RTMPSetTimer()   → RTMP_SetPeriodicTimer / RTMP_OS_Add_Timer → 闭源
  ├── RTMPModTimer()   → RTMP_OS_Mod_Timer → 闭源
  ├── RTMPCancelTimer() → RTMP_OS_Del_Timer → 闭源
  └── RTMPReleaseTimer() → physical_device_timer_list_release → 闭源
```

### 5.3 开源/闭源分层总结

```
层                  vendor.c    rtmp_init.c
──────────────────────────────────────────────
纯逻辑/自包含        [正确] 大量       [正确] 中等（BtoH/AtoH/
                       （VIE 链表      RTMPCompare/Zero/Move/
                        操作、         show_format、sanity check）
                        参数校验、
                        IE 结构填充）

OS 抽象 (os_*)       [正确] 调用方      [正确] 调用方
NDIS 包装 (Ndis*)    [正确] 调用方      [正确] 调用方
Frame 构建            [正确] 调用方      ✗ 不使用
(MakeOutgoingFrame)

wpf/wdev             ✗ 不使用      [正确] 调用方（部分可能开源）

HAL (hc_*)           [正确] 少量        [正确] 大量
                       （MLO/TLV1）   （chip_cap/radio/ch_ctrl）
HDEV                 ✗ 不使用      [正确] 大量
ASIC/MAC/PHY         ✗ 不使用      [正确] 大量（WfMacInit/PhyInit）
MCU/FW               ✗ 不使用      [正确] 少量（MCU_CTRL_INIT）
EEPROM               ✗ 不使用      [正确] 中等
定时器（kernel）       ✗ 不使用      [正确] 大量
CSI/DFS/其他功能      ✗ 不使用      [正确] 条件编译
```

---

## 6. 关键发现

1. **闭源一阶边界在 `hc_*` / `hdev_*` / `chip_*` 前缀函数**：这些是 HAL（Hardware Abstraction Layer）和 HDEV（Hardware Device Control）入口，指向 `package/mtk/drivers/mt_wifi7/src/mt_wifi/hdev/` 和 `phy/` 目录下的闭源二进制/源代码。

2. **开源代码层负责的业务逻辑**：
   - vendor.c：VIE 的增删改查链表操作、IE 构建逻辑、IE 接收解析逻辑
   - rtmp_init.c：适配器数据结构初始化、参数配置、定时器生命周期管理、用户配置初始化

3. **条件编译的密度极高**：rtmp_init.c 中有超过 80 个条件编译块，涵盖了从 EHT/Wi-Fi 7 到传统 802.11n、从 EasyMesh MAP 到 LTE 共存的全部功能路径。

4. **调用链的最终闭源走向**：
   - vendor.c 的有源码：`MakeOutgoingFrame`（帧组装）→ `hc_*`（芯片 MLO 能力）
   - rtmp_init.c 的有源码：`hdev_ctrl_init`（硬件设备）→ `WfMacInit`/`WfPhyInit`（MAC/PHY 固件）→ `hc_*`（射频/信道/DFS）

5. **关键的"桥接"函数**：`hc_get_chip_cap()` / `hc_get_arch_ops()` / `hc_get_hw_band_idx()` 在整个初始化过程中作为从开源到闭源的"桥梁"被频繁调用。
