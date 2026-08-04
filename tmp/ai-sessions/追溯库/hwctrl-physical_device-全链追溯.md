# physical_device.c — 全链追溯报告

> **文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/physical_device.c`  
> **总行数**: 1284 行  
> **源代码类型**: MediaTek SDK 闭源驱动 (GPL 头 + 专有内容)  
> **追溯日期**: 2026-07-11

---

## 0. 读取过程记录

| 段次 | 行范围 | 主要覆盖内容 |
|------|--------|-------------|
| 1 | 1–350 | 版权头、数据结构定义、static 私有函数 (find_master_dev / find_device_node / free_mac_ad_list / chip_init / load_default_setting / main_timer)、public API 前段 (get_mac_adapter_by_band / by_dev_idx / first / first_up / get_mac_list_by_chip_hw_id) |
| 2 | 350–700 | show_information、get_band_en、proc_handle_init/exit、physical_device_init/exit、**physical_device_init_device** (核心初始化) 前半段 |
| 3 | 700–1049 | physical_device_init_device 后半段、exit_device、find_physical_dev、**add_main_device** (入口)、remove_main_device、**add_mac_adapter / remove_mac_adapter**、timer_list_add 前半段 |
| 4 | 1049–1284 | timer_list_add 后半段、timer_list_release、show_timer_list、all_timer_list_release、**init_timer** |

---

## 1. 数据结构一览

### 1.1 全局数据

```c
static LIST_HEADER physical_device_list;             // L29  全局物理设备链表头
DEFINE_SPINLOCK(physical_device_list_lock);           // L33  全局链表锁
```

### 1.2 内部结构体定义

| 结构体 | 行号 | 字段 | 用途 |
|--------|------|------|------|
| `physical_device_node` | L34–37 | `pNext`, `device_entry` | 链表节点，包装 `struct physical_device` |
| `mac_ad_node` | L39–42 | `pNext`, `*ad` | 链表节点，包装 `struct _RTMP_ADAPTER *` |
| `chip_handle` | L44–47 | `chip_id`, `*chip_cap_init` | 芯片 ID → 初始化函数映射表 |

### 1.3 chip_handle_proc 表 (条件编译)

```c
struct chip_handle chip_handle_proc[] = {             // L49–60
#ifdef MT7990
    {NIC7990_PCIe_DEVICE_ID(0x7990), mt7990_init_default},    // L51
#endif
#ifdef MT7992
    {NIC7992_PCIe_DEVICE_ID(0x7992), mt7992_init_default},    // L54
#endif
#ifdef MT7993
    {NIC7993_PCIe_DEVICE_ID(0x7993), mt7993_init_default},    // L57
#endif
    {0, NULL}                                            // 哨兵
};
```

芯片 ID 宏定义于 `include/chip/chip_id.h:34–36`。

---

## 2. 内部函数 (static) — 调用链

### 2.1 `physical_device_find_master_dev()` (L80–104)
- **入参**: `void *hw_dev` — 硬件设备指针
- **逻辑**: 遍历 `physical_device_list`，匹配 `device->hw_dev == hw_dev`
- **无外部依赖** (纯链表遍历)

### 2.2 `physical_device_find_device_node()` (L116–135)
- **入参**: `struct physical_device *ph_dev`
- **逻辑**: 加锁遍历链表，匹配 `device == ph_dev` (指针相等)
- **依赖**: `OS_SEM_LOCK` / `OS_SEM_UNLOCK` → OS 抽象层锁宏

### 2.3 `physical_device_free_mac_ad_list()` (L146–155)
- **依赖**: `removeHeadList`, `os_free_mem`

### 2.4 `physical_device_chip_init()` (L168–181)
```
chip_handle_proc[] 查表 → handle->chip_cap_init(ph_dev)
```
- **关键有源码**: `mt7990_init_default` / `mt7992_init_default` / `mt7993_init_default`

### 2.5 `physical_device_load_default_setting()` (L193–233)

```
txpower init (DEFAULT_LOCAL_MAX_TXPWR / PSD)
E2pAccessMode = E2P_FLASH_MODE
band_num = chip_cap.hw_band_num
#ifdef DOT11_EHT_BE    → eht_global_cfg_init(ph_dev)       // protocol/be/config_eht.c:42
#if SAE && !RT_CFG80211 → sae_cfg_init(ph_dev)
pmkid_cache init
#ifdef PEAK_ENHANCE    → peak_adjust_init_ph_dev(ph_dev)   // common/performance/cmm_peak_adjust.c
PD_SET_11V_BCN_DUP
#ifdef CCN67_BS_SUPPORT → PD_SET_BB_STA_THRESHOLD / PD_SET_MESH_ENABLED
```

### 2.6 `physical_device_main_timer()` (L247–268)

```
ph_dev->periodic_round++;
OS_SEM_LOCK → mt_queue_delayed_work()          // OS 工作队列
RTCMDUp(PD_GET_DEVICE_TASK_PTR(ph_dev))        // → RtmpOsCmdUp (os/linux/rt_linux.c)
WaitTxsTOPeriodicHandler(ph_dev)                // common/txs.c:366
```

- 宏 `DECLARE_TIMER_FUNCTION` / `BUILD_TIMER_FUNCTION` → `include/rtmp_timer.h`

### 2.7 `physical_device_init_device()` (L683–743) — **核心初始化**

这是整个文件中最重要的函数。以下是完整调用链：

```
┌──────────────────────────────────────────────────────────┐
│ physical_device_init_device(device, hw_dev, chip_id,    │
│                            hw_flags, mac_cap_info)       │  L684
├──────────────────────────────────────────────────────────┤
│ device->hw_dev = hw_dev / chip_id = chip_id              │  L688–689
│ wifi_sys_init(&device->wifi_sys_info)                    │  L691 → common/wifi_sys_info.c:473
│ OS_NdisAllocateSpinLock(×4)                              │  L693–709 → OS 抽象
│ InitializeQueueHeader / initList / ...                   │  L702–709
│──────────────────────────────────────────────────────────┤
│ physical_device_chip_init(device)                        │  L712 → static, 见 2.4
│   └── mt7990/92/93_init_default()                        │       → chip/*/xxx.c
│       └── mt799x_chipCap_init(ph_dev, &ph_dev->chip_cap) │       → chip/*/xxx.c
│         PD_SET_BAND_EN(ph_dev, BAND*_ENABLED)             │
├──────────────────────────────────────────────────────────┤
│ hwifi_update_hw_cap(device, hw_flags, mac_cap_info)      │  L713 → hw_ctrl/hwifi_main.c:1845
├──────────────────────────────────────────────────────────┤
│ qm_init(device)                                          │  L716 → common/qm.c:2029
│   └── ge_qm_init(pAd) [per-band]                         │       → common/qm.c:1812
├──────────────────────────────────────────────────────────┤
│ #ifdef MAT_SUPPORT                                       │  L718
│   MATEngineInit(device)                                  │  L719 → common/cmm_mat.c:357
│ #endif                                                   │
├──────────────────────────────────────────────────────────┤
│ #ifdef CFG_RED_SUPPORT                                   │  L722
│   red_setting_init(device)                               │  L723 → feature/red/red_ctrl.c
│ #endif                                                   │
├──────────────────────────────────────────────────────────┤
│ physical_device_load_default_setting(device)              │  L727 → static, 见 2.5
├──────────────────────────────────────────────────────────┤
│ load_dev_l1profile(device)                               │  L731 → os/linux/rt_profile.c:837
│   L1 profile.dat → /etc/wireless/l1profile.dat            │
├──────────────────────────────────────────────────────────┤
│ #ifndef CONFIG_PROFILE_OFF                               │  L737
│   load_physical_device_profile(device)                    │  L738 → profiles/cmm_profile.c
│ #endif                                                   │
├──────────────────────────────────────────────────────────┤
│ ba_ctl_init(device)                                      │  L740 → common/ba_action.c
│ entry_table_init(device)                                 │  L741 → common/mgmt/mgmt_entrytb.c
│ pause_bitmap_init(device)                                │  L742 → common/mgmt/mgmt_entrytb.c
└──────────────────────────────────────────────────────────┘
```

---

## 3. Public API 函数调用链

### 3.1 Module 级

```
physical_device_init()         (L638–644)
  ├── initList(&physical_device_list)
  └── OS_NdisAllocateSpinLock(&physical_device_list_lock)

physical_device_exit()         (L652–670)
  ├── 遍历链表 → physical_device_free_mac_ad_list()
  ├── removeHeadList / os_free_mem
  └── NdisFreeSpinLock
```

### 3.2 设备生命周期

```
physical_device_add_main_device(hw_dev, chip_id, hw_flags, mac_cap_info)  (L821–867)
  ├── physical_device_find_master_dev()  — 去重检查
  ├── vmalloc(sizeof(*device_node))
  ├── device->device_idx = device_list->size
  ├── insertTailList → physical_device_list
  ├── physical_device_init_device(…)    — 核心初始化 (见 2.7)
  ├── #ifdef WF_RESET_SUPPORT
  │     wf_reset_init(device)           → hw_ctrl/hw_ctrl_basic.c
  │   #endif
  └── EXPORT_SYMBOL(physical_device_add_main_device)

physical_device_remove_main_device(physical_dev)  (L876–912)
  ├── physical_device_find_device_node()
  ├── #ifdef WF_RESET_SUPPORT → wf_reset_exit()
  ├── physical_device_exit_device()
  │   ├── reset_dev_l1profile()
  │   ├── sae_cfg_deinit()
  │   ├── qm_exit()
  │   ├── MATEngineExit()
  │   ├── ba_ctl_exit()
  │   ├── physical_device_free_mac_ad_list()
  │   ├── entry_table_deinit()
  │   ├── pause_bitmap_deinit()
  │   └── os_free_mem(profile_path[i])
  ├── NdisFreeSpinLock(×4)
  ├── delEntryList / vfree
  └── (无 EXPORT_SYMBOL)
```

### 3.3 MAC Adapter 管理

```
physical_device_add_mac_adapter(hw_dev, mac_hw)  (L924–982)
  ├── hw_to_mac_dev(hw) → container_of
  ├── physical_device_find_master_dev(hw_dev)
  ├── 去重检查 (按 ad 指针)
  ├── os_alloc_mem(sizeof(mac_ad_node))
  ├── ad->physical_dev / MacTab / MacTabLock / dev_idx / WifiSysInfo  → 关联
  ├── 首个 adapter → device->hw_id = hw->hw_id
  └── insertTailList(&device->mac_ad_list)

physical_device_remove_mac_adapter(hw_dev, mac_ad)  (L994–1029)
  ├── physical_device_find_master_dev()
  ├── 遍历 mac_ad_list → delEntryList + os_free_mem
  └── (不清理 ad 内部指针)
```

### 3.4 查询 API

| 函数 | 行号 | 逻辑 |
|------|------|------|
| `physical_device_get_mac_adapter_by_band()` | L292–315 | 按 `hc_get_hw_band_idx(ad)` 匹配 |
| `physical_device_get_mac_adapter_by_dev_idx()` | L331–353 | 按 `ad->dev_idx` 匹配 |
| `physical_device_get_first_mac_adapter()` | L365–383 | 返回链表头第一个 ad |
| `physical_device_get_first_up_mac_adapter()` | L396–419 | 按 `VIRTUAL_IF_NUM(ad) > 0` |
| `physical_device_get_mac_list_by_chip_hw_id()` | L436–473 | 按 chip_id + hw_id 取批量 |
| `physical_device_get_band_en()` | L541–573 | 读 `PD_GET_BAND_EN` 位掩码 |
| `physical_device_find_physical_dev()` | L793–807 | `EXPORT_SYMBOL` 封装 |

### 3.5 定时器管理

```
physical_device_proc_handle_init(physical_dev)  (L582–607)
  ├── physical_device_thread_init(ph_dev)       → thread 抽象层
  ├── physical_device_workq_init(ph_dev)        → workqueue 抽象层
  ├── NdisAllocateSpinLock(&pd_main_timer_lock)
  ├── physical_device_init_timer(NULL, ph_dev, &pd_main_timer,
  │     GET_TIMER_FUNCTION(physical_device_main_timer), ph_dev, TRUE, "main_timer")
  │   └── RTMP_OS_Init_Timer()                  → OS 定时器抽象
  ├── RTMPSetTimer(&pd_main_timer, TIMER_EXEC_INTV) → 启动周期定时器
  └── TxsCbListInit(ph_dev)                     → common/txs.c

physical_device_proc_handle_exit(physical_dev)  (L616–630)
  ├── RTMP_CLEAR_FLAG(PH_DEV_SYSTEM_START_UP)
  ├── RTMPCancelTimer / RTMPReleaseTimer
  ├── NdisFreeSpinLock
  ├── TxsCbListDestroy
  ├── physical_device_thread_exit
  └── physical_device_workq_exit
```

### 3.6 定时器资源列表 API

| 函数 | 行号 | 用途 |
|------|------|------|
| `physical_device_timer_list_add()` | L1040–1072 | 注册定时器到 `RscTimerCreateList` |
| `physical_device_timer_list_release()` | L1082–1125 | 从列表中移除并释放 |
| `physical_device_show_timer_list()` | L1134–1166 | 调试打印所有定时器状态 |
| `physical_device_all_timer_list_release()` | L1175–1232 | 遍历列表逐个 Cancel + 释放 |
| `physical_device_init_timer()` | L1247–1283 | 通用定时器初始化封装 |

---

## 4. 条件编译全分支清单

| 条件宏 | 出现位置 | 开启时引入的行为 | 关闭时 |
|--------|---------|-----------------|--------|
| `MT7990` | L50 | `chip_handle_proc[]` 注册 MT7990 初始化 | 不注册，不支持该芯片 |
| `MT7992` | L53 | `chip_handle_proc[]` 注册 MT7992 初始化 | 同上 |
| `MT7993` | L56 | `chip_handle_proc[]` 注册 MT7993 初始化 | 同上 |
| `DOT11_EHT_BE` | L212 | `eht_global_cfg_init()` — EHT/Wi-Fi 7 全局配置 | 跳过 EHT 初始化 |
| `DOT11_SAE_SUPPORT` / `SUPP_SAE_SUPPORT` | L215 | `sae_cfg_init()` — SAE 配置 | 跳过 SAE |
| `PEAK_ENHANCE` | L222 | `peak_adjust_init_ph_dev()` — 峰值功率调整 | 跳过 |
| `CCN67_BS_SUPPORT` | L229 | `PD_SET_BB_STA_THRESHOLD` / `PD_SET_MESH_ENABLED` | 跳过 CCN67 配置 |
| `MAT_SUPPORT` | L718 | `MATEngineInit()` — MediaTek HW 加速引擎 | 跳过 |
| `CFG_RED_SUPPORT` | L722 | `red_setting_init()` — RED 队列管理 | 跳过 |
| `CONFIG_PROFILE_OFF` | L737 | **(取反)** `load_physical_device_profile()` | `#ifndef` = 默认开启，关闭时跳过 Profile 加载 |
| `WF_RESET_SUPPORT` | L859 | `wf_reset_init()` / `wf_reset_exit()` | 跳过 |
| `RT_CFG80211_SUPPORT` | L215, L760 | 与 `DOT11_SAE_SUPPORT` 联合取反 | 启用 cfg80211 时跳过 SAE 配置 |

> 总计 **11 个条件编译标签**，其中芯片选型 (`MT7990`/`MT7992`/`MT7993`) 为编译期互斥或组合。

---

## 5. 有源码 (Closed-Source Boundary) 精确定位

### 5.1 函数指针边界 (间接调用，不可推导目标)

| 位置 | 调用表达式 | 目标定义文件 (开) | 备注 |
|------|-----------|-------------------|------|
| L175 | `handle->chip_cap_init(ph_dev)` | `chip/mt7990/mt7990.c:12651` 等 | 通过函数指针表间接跳转，编译期才能确定具体芯片 |

### 5.2 芯片能力初始化边界

| 符号 | 定义文件 (开) | 行号 | 再调用 |
|------|-------------|------|--------|
| `mt7990_init_default` | `chip/mt7990/mt7990.c` | 12651 | → `mt7990_chipCap_init()` (同文件) → 设 `chip_cap` + `PD_SET_BAND_EN` |
| `mt7992_init_default` | `chip/mt7992/mt7992.c` | 13558 | 同模式，芯片能力参数不同 |
| `mt7993_init_default` | (声明于 `include/chip/mt7993.h:227`，预期在 `chip/mt7993/` 目录) | — | 该目录在源码树中可能存在但不在当前检查范围 |

### 5.3 OS 抽象层边界 (Linux Kernel 封装)

以下函数调用进入 `include/os/` 或 `os/linux/`，封装 Linux 内核 API：

| 符号 | 封装位置 | 底层 Linux API |
|------|---------|---------------|
| `OS_SEM_LOCK` / `OS_SEM_UNLOCK` | `include/os/rt_linux.h:381–384` | `spin_lock_irqsave` |
| `os_alloc_mem` | `os/linux/rt_linux.c:388` | `kmalloc` |
| `os_free_mem` | `os/linux/rt_linux.c` | `kfree` |
| `os_zero_mem` | (宏) | `memset(…, 0, …)` |
| `RTMP_OS_Init_Timer` | `os/linux/rt_linux.c` | `timer_setup` |
| `RTMP_OS_Del_Timer` | `os/linux/rt_linux.c` | `del_timer_sync` |
| `RTCMDUp` (= `RtmpOsCmdUp`) | `os/linux/rt_linux.c` | 驱动任务调度 |
| `vmalloc` / `vfree` | Linux 内核 API | 直接使用 |
| `mt_queue_delayed_work` | `include/…/workqueue` | `queue_delayed_work` |
| `NdisAllocateSpinLock` | OS 封装 | `spin_lock_init` |
| `NdisZeroMemory` | OS 封装 | `memset` |

### 5.4 公共模块边界 (本文件同 SD KMOD 内，同源)

以下符号定义在同等开源状态的 `.c` 文件中，不是有源码：

| 符号 | 文件 |
|------|------|
| `wifi_sys_init` | `common/wifi_sys_info.c:473` |
| `eht_global_cfg_init` | `protocol/be/config_eht.c:42` |
| `qm_init` | `common/qm.c:2029` |
| `MATEngineInit` | `common/cmm_mat.c:357` |
| `red_setting_init` | `feature/red/red_ctrl.c` |
| `load_dev_l1profile` | `os/linux/rt_profile.c:837` |
| `load_physical_device_profile` | `profiles/cmm_profile.c` |
| `ba_ctl_init` | `common/ba_action.c` |
| `entry_table_init` | `common/mgmt/mgmt_entrytb.c` |
| `pause_bitmap_init` | `common/mgmt/mgmt_entrytb.c` |
| `wf_reset_init` | `hw_ctrl/hw_ctrl_basic.c` |
| `TxsCbListInit` / `WaitTxsTOPeriodicHandler` | `common/txs.c` |
| `peak_adjust_init_ph_dev` | `common/performance/cmm_peak_adjust.c` |
| `hwifi_update_hw_cap` | `hw_ctrl/hwifi_main.c:1845` |
| `sae_cfg_init` | (协议模块) |
| `sae_cfg_deinit` | (协议模块) |

> 结论：**本文件的真正有源码只有 1 处 — `chip_handle_proc[]` 函数指针表**。其余所有外部调用均落在 SDK 开放源代码的其他模块中或 Linux 内核 API 上。

---

## 6. 完整调用链关系图 (物理设备粒度)

```
初始化入口: physical_device_add_main_device()
         │
         ├──[本文件]── physical_device_init_device()
         │     ├── wifi_sys_init()                      ← common/wifi_sys_info.c
         │     ├── physical_device_chip_init()          ← 本文件 static
         │     │     └── mt799x_init_default()          ← chip/*/*.c ← 芯片能力硬件参数
         │     ├── hwifi_update_hw_cap()                ← hw_ctrl/hwifi_main.c
         │     ├── qm_init()                            ← common/qm.c
         │     ├── MATinit() [条件]                      ← common/cmm_mat.c
         │     ├── red_setting_init() [条件]             ← feature/red/red_ctrl.c
         │     ├── physical_device_load_default_setting()← 本文件 static
         │     │     ├── eht_global_cfg_init() [条件]    ← protocol/be/config_eht.c
         │     │     ├── sae_cfg_init() [条件]           ← 协议模块
         │     │     └── peak_adjust_init() [条件]       ← common/performance/
         │     ├── load_dev_l1profile()                 ← os/linux/rt_profile.c (文件系统)
         │     ├── load_physical_device_profile()       ← profiles/cmm_profile.c (文件系统)
         │     ├── ba_ctl_init()                        ← common/ba_action.c
         │     ├── entry_table_init()                   ← common/mgmt/mgmt_entrytb.c
         │     └── pause_bitmap_init()                  ← common/mgmt/mgmt_entrytb.c
         │
         └── wf_reset_init() [条件]                      ← hw_ctrl/hw_ctrl_basic.c

周期运行: physical_device_proc_handle_init()
         ├── physical_device_thread_init()              ← thread 抽象
         ├── physical_device_workq_init()               ← workqueue 抽象
         └── physical_device_init_timer()
               └── 定时器 → physical_device_main_timer()
                     ├── mt_queue_delayed_work()         ← OS/Linux workqueue
                     ├── RTCMDUp() → RtmpOsCmdUp()      ← OS/Linux 任务调度
                     └── WaitTxsTOPeriodicHandler()      ← common/txs.c

MAC 加入: physical_device_add_mac_adapter()
         ├── hw_to_mac_dev() → container_of
         └── 链表插入 + 关联 ad/device 指针
```

---

## 7. 汇总表

| 纬度 | 数据 |
|------|------|
| **文件总行数** | 1284 |
| **版权声明** | MediaTek Inc. © [2020], 专有许可 |
| **单头文件依赖** | `rt_config.h` (含 ~130+ 子头文件) |
| **全局变量** | `physical_device_list` (链表头) |
| **全局锁** | `physical_device_list_lock` (spinlock) |
| **内部 struct** | 3 (`physical_device_node`, `mac_ad_node`, `chip_handle`) |
| **static 函数** | 7 (`find_master_dev`, `find_device_node`, `free_mac_ad_list`, `chip_init`, `load_default_setting`, `main_timer`, `init_device`) |
| **Public API** | 18 个 (含 1 个 `EXPORT_SYMBOL`) |
| **条件编译标签** | 11 个 (3 芯片选型 + 8 功能开关) |
| **外部调用点** | ~40+ 个 (分散在所有函数中) |
| **有源码(真)** | **1 处**: `chip_handle_proc[]` 函数指针间接跳转 |
| **有源码(假)** | OS 抽象层 — 全为 Linux 内核 API 封装 |
| **同源可追溯** | 其余所有外部调用均在同一源码树的 `.c` 文件中 |
| **数据类型连接** | `_RTMP_ADAPTER` ↔ `physical_device` ↔ `mtk_mac_hw` / `mtk_mac_dev` |
| **典型初始化深度** | `add_main_device` → `init_device` → 12 个子模块链式初始化 |
