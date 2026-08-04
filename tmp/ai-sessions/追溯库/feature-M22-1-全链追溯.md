# 全链追溯报告：mbss_11v.c

> **文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/mbss_11v/mbss_11v.c`
> **行数**: 955 行
> **编译守卫**: `#ifdef DOT11V_MBSSID_SUPPORT` ... `#endif`（L24-L954）
> **依赖头文件**: `#include "rt_config.h"` → 扩展为 `cfg80211/cfg80211.h`、`cfg80211/cfg80211_cmm.h`、`cfg80211/cfg80211extr.h`、`cfg80211/cfg80211_vndr.h` 等

---

## 一、文件结构总览

| 行号范围 | 内容 | 性质 |
|---|---|---|
| 1-24 | 版权 + 注释 + 编译守卫头 | 固定模板 |
| 26 | `#include "rt_config.h"` | 唯一头文件 |
| 28-36 | 注释段：PRIVATE DATA | — |
| 37-93 | 静态函数 3 个 | `mbss_11v_free_nt_list`, `mbss_11v_find_bss`, `mbss_11v_show_bss_information` |
| 95-98 | 注释段：FUNCTIONS | — |
| 100-954 | 公开函数 11 个 + 条件编译块内函数 | 详见下方函数表 |

---

## 二、函数一览表

| # | 函数名 | 行号 | 公开/静态 | 条件编译 | 功能简述 |
|---|---|---|---|---|---|
| 1 | `mbss_11v_bssid_num_to_max_indicator` | 100 | 公开 | — | bssid_num → 2^n >= num 的 n |
| 2 | `mbss_11v_init` | 115 | 公开 | — | 初始化 mbss_11v_ctrl |
| 3 | `mbss_11v_exit` | 126 | 公开 | — | 销毁 mbss_11v_ctrl，释放成员链表 |
| 4 | `mbss_11v_add_member_bss` | 134 | 静态 | — | 插入成员 BSS 到链表 |
| 5 | `mbss_11v_remove_member_bss` | 162 | 静态 | — | 从链表中删除成员 BSS |
| 6 | `mbss_11v_group_add` | 201 | 公开 | — | BSS 加入 11v 组（T/NT/CH） |
| 7 | `mbss_11v_group_remove` | 266 | 公开 | — | BSS 从 11v 组移除 |
| 8 | `mbss_11v_group_information` | 297 | 公开 | — | 打印 11v 组信息 |
| 9 | `mbss_11v_get_tx_wdev` | 388 | 公开 | — | NT-BSS → 转发到 T-BSS wdev |
| 10 | `mbss_11v_tim_ie_handle` | 415 | 公开 | — | 在 Beacon 中插入 MBSSID IE，更新 TIM/MLT 偏移 |
| 11 | `mbss_11v_set_if_addr_gen3` | 480 | 公开 | — | 分配 11v MAC 地址（Gen3 方式） |
| 12 | `gen_new_bssid` | 561 | 静态 | `APCLI_CFG80211_SUPPORT` | 生成新 BSSID |
| 13 | `gen_new_ie` | 575 | 静态 | `APCLI_CFG80211_SUPPORT` | 合并/生成新的 IE |
| 14 | `find_ie_match` | 688 | 静态内联 | `APCLI_CFG80211_SUPPORT` | 在 IE 中查找匹配 |
| 15 | `find_ie` | 706 | 静态内联 | `APCLI_CFG80211_SUPPORT` | 在 IE 中查找 |
| 16 | `get_profile_continuation` | 712 | 静态 | `APCLI_CFG80211_SUPPORT` | 获取 MBSSID profile 延续 |
| 17 | `merge_profile` | 756 | 静态 | `APCLI_CFG80211_SUPPORT` | 合并跨 MBSSID IE 的 profile |
| 18 | `parse_mbssid_data` | 792 | 静态 | `APCLI_CFG80211_SUPPORT` | 解析 MBSSID 帧数据 |
| 19 | `ap_ieee_802_11_rx_bcn_dup` | 934 | 公开 | `APCLI_CFG80211_SUPPORT` | Beacon 重复分发入口 |

---

## 三、条件编译分支全面分析

### 分支 1: `DOT11V_MBSSID_SUPPORT`（L24 / L954）

- **外层总开关**，整个文件被此宏包裹。
- 定义点：在 `Config-build.in` / 内核 kconfig 中定义，通常由 `device package` 配置开启。

### 分支 2: `DOT11_EHT_BE`（L457-L466）

```c
#ifdef DOT11_EHT_BE
    pbcn_buf->mlt_ie_offset =
        mbssie_offset + mbss_info.mlt_ie_offset[id_bss];
#endif /* DOT11_EHT_BE */
```

- **当启用 EHT（802.11be）时**，额外维护 `mlt_ie_offset`（Multi-Link Traffic IE 偏移）。
- `DOT11_EHT_BE` 未定义 → 跳过多链路流量 IE 处理。
- 影响范围：`mbss_11v_tim_ie_handle()` 内 NT-BSS 遍历循环。

### 分支 3: `MAC_ADDR_ADJACENT_CHK`（L498-L509 / L522-L528）

```c
#ifdef MAC_ADDR_ADJACENT_CHK
    if (PD_GET_MAC_ADDR_ADJ(pAd->physical_dev)) {
        if ((band_idx == BAND1 || band_idx == BAND2) &&
            (pAd->bLocalAdminMAC == FALSE)) {
            if_addr[0] &= 0xe7;
            if_addr[0] |= 0x2;
            if_addr[0] |= (band_idx << 3);
        }
    }
#endif /* MAC_ADDR_ADJACENT_CHK */
```

- **当开启 MAC 地址邻接检测时**，对 BAND1/BAND2 的 MAC 地址做 bit 修改，避免地址冲突。
- 两处位置：
  - L498-L509：`mbss_11v_set_if_addr_gen3()` 主体中，当 `mbss_trans_bss_idx > 0` 时
  - L522-L528：`mbss_11v_set_if_addr_gen3()` 的 Gen2 fallback 路径中
- `MAC_ADDR_ADJACENT_CHK` 未定义 → 跳过邻接检查，MAC 地址直接按算法分配。

### 分支 4: `APCLI_CFG80211_SUPPORT`（L560-L952）

```c
#ifdef APCLI_CFG80211_SUPPORT
static inline void gen_new_bssid(...) { ... }
/* ... 8 个函数 ... */
#endif /* APCLI_CFG80211_SUPPORT */
```

- **最大条件编译块**：约占文件 42%（393 行 / 955 行）。
- **当启用 AP Client cfg80211 支持时**，编译以下功能：
  - `gen_new_bssid()` — 生成 NT-BSS 的 BSSID
  - `gen_new_ie()` — 合并传输 BSS 和子元素的 IE
  - `find_ie_match()` / `find_ie()` — IE 查找辅助
  - `get_profile_continuation()` — 跨 MBSSID IE 的 profile 延续检测
  - `merge_profile()` — profile 合并
  - `parse_mbssid_data()` — MBSSID 帧解析（核心逻辑）
  - `ap_ieee_802_11_rx_bcn_dup()` — 外部调用入口
- **禁用时**：8 个函数被排除，`ap_data.c` 中 `.ieee_802_11_rx_bcn_dup` 函数指针为 NULL，Beacon 重复分发被跳过。

---

## 四、完整调用链（自顶向下）

### 4.1 初始化/销毁链路

```
rtmp_init.c:1061  mbss_11v_init(pAd, mbss)        ← BSS 创建时调用
  └─ initList(&mbss_11v->mbss_11v_member)
  └─ OS_NdisAllocateSpinLock()                     → OS 层自旋锁分配
  └─ mbss_11v->mbss_11v_enable = MBSS_11V_NONE

rtmp_init_inf.c:816  mbss_11v_exit(pAd, &MBSSID[j])  ← BSS 销毁时调用
  └─ mbss_11v_free_nt_list()                       → 释放链表
  └─ NdisFreeSpinLock()                            → OS 层自旋锁释放
```

### 4.2 BSS 注册/注销链路（bss_mngr_main.c）

```
bss_mngr_main.c:1374  mbss_11v_group_add(ad, wdev)   ← BMGR BSS 注册
  ├─ hc_get_chip_cap(ad->hdev_ctrl)                → HAL: 芯片能力查询 [有源码]
  ├─ mbss_11v_find_bss(t_bss, mbss)
  │   └─ OS_SEM_LOCK/UNLOCK                       → OS 信号量
  ├─ mbss_11v_add_member_bss(t_bss, mbss, role)
  │   ├─ os_alloc_mem()                            → OS 内存分配
  │   ├─ insertTailList()                          → 链表操作
  │   └─ mbss_11v_ctrl->mbss_11v_nt/ch_bss_num++
  └─ mbss_11v_bssid_num_to_max_indicator()         → bssid num → indicator

bss_mngr_main.c:1502  mbss_11v_group_remove(ad, wdev) ← BMGR BSS 注销
  └─ mbss_11v_remove_member_bss()
      ├─ delEntryList()
      └─ os_free_mem()
```

### 4.3 Beacon 发送链路（bcn.c）

```
bcn.c:1242  mbss_11v_tim_ie_handle(pAd, wdev, pMbss, pBeaconFrame, &FrameLen)
  ├─ IS_MBSSID_IE_NEEDED()                         → 宏检查是否需要插入 MBSSID IE
  ├─ bss_mngr_query_mbssid_ie(wdev, &mbss_info)    → BMGR 查询 MBSSID IE 内容
  │   └─ bmgr_ops.bmgr_query_mbss_info()           → BMGR ops [有源码? 通过函数指针]
  ├─ OS_SEM_LOCK/UNLOCK
  └─ 遍历 NT-BSS: 更新 tim_ie_offset / cap_ie_pos / mlt_ie_offset

bcn.c:1586/1903/3869  mbss_11v_get_tx_wdev(pAd, wdev, pMbss, &bMakeBeacon)
  └─ NT-BSS → 返回 T-BSS 的 wdev, 并置 bMakeBeacon = TRUE
```

### 4.4 cfg80211 AP 设置链路（cfg80211_ap.c）

```
cfg80211_ap.c:1377/1539  mbss_11v_get_tx_wdev(pAd, wdev, pMbss, &bMakeBeacon)
  └─ 同上，确保 cfg80211 操作在正确 wdev 上进行
```

### 4.5 MAC 地址分配链路（cmm_chip_mt.c）

```
cmm_chip_mt.c:483  mbss_11v_set_if_addr_gen3(pAd, wdev)   ← wdev 创建时
  ├─ hc_get_hw_band_idx(pAd)                       → HAL: 硬件 band 索引 [有源码]
  ├─ [MAC_ADDR_ADJACENT_CHK] PD_GET_MAC_ADDR_ADJ() → 物理设备 MAC 邻接查询 [有源码]
  ├─ L518: MtAsicSetMbssWdevIfAddrGen2(pAd, wdev)  → ASIC 寄存器编程 [有源码]
  └─ MAC 地址计算: BITS/MacMask/byte5 ← NdisEqualMemory/Copy_MAC_ADDR

cmm_chip_mt.c:486  MtAsicSetMbssWdevIfAddrGen2(pAd, wdev)  ← 非 11v 模式 fallback
```

### 4.6 Beacon 重复分发链路（ap_data.c → ap_ieee_802_11_rx_bcn_dup → parse_mbssid_data）

```
ap_data.c:5319  ops->ieee_802_11_rx_bcn_dup(pAd, recv_wdev, pRxBlk)  [APCLI_CFG80211_SUPPORT]
  │ 前提: DOT11V_MBSSID_SUPPORT + APCLI_CFG80211_SUPPORT + PD_GET_11V_BCN_DUP()
  │ FC 类型为 Beacon
  │
  └─ ap_ieee_802_11_rx_bcn_dup()                 → mbss_11v.c:934
      └─ parse_mbssid_data()                     → mbss_11v.c:792
          ├─ cfg80211_find_elem()                  → Linux kernel cfg80211 [GPL]
          ├─ os_alloc_mem() × 2                    → OS 内存分配
          ├─ for_each_element_id/sub               → 遍历所有 MBSSID IE / sub-element
          │   └─ merge_profile()                  → profile 合并
          │       └─ get_profile_continuation()    → profile 延续检测
          │   └─ gen_new_bssid()                  → BSSID 生成
          │   │   └─ ether_addr_to_u64() / u64_to_ether_addr() / GENMASK_ULL()
          │   └─ gen_new_ie()                     → IE 合并
          │       ├─ kmemdup() / kfree()
          │       ├─ cfg80211_find_ie()
          │       ├─ cfg80211_find_ext_elem()
          │       └─ cfg80211_is_element_inherited()
          ├─ MacTableLookup(pAd, new_bssid)        → MAC 表查询 [有源码?]
          └─ REPORT_MGMT_FRAME_TO_MLME()           → L1226 宏展开
              └─ MlmeEnqueueForRecv()              → MLME 帧入队 (mlme.c)
```

### 4.7 调试信息链路（ap_cfg.c）

```
ap_cfg.c:24433  mbss_11v_group_information(pAd, dump_lvl)   ← iwpriv debug
  ├─ hc_get_hw_band_idx(pAd)
  ├─ 遍历所有 BSS: 打印角色/索引/SSID/安全/Channel
  ├─ wmode_2_str()                               → 无线模式转字符串
  └─ mbss_11v_show_bss_information()              → 打印详细 BSS 信息
```

---

## 五、有源码分析

### 5.1 确定有源码接口（Binary-only / HAL / 固件交互）

| 接口 | 所在文件 | 来源 | 说明 |
|---|---|---|---|
| `hc_get_chip_cap()` | hw_ctrl/ (hal) | 闭源 HAL | 芯片能力查询，映射到固件/寄存器 |
| `hc_get_hw_band_idx()` | hw_ctrl/ (hal) | 闭源 HAL | 获取当前硬件 Band 序号 |
| `MtAsicSetMbssWdevIfAddrGen2()` | hw_ctrl/cmm_chip_mt.c | 闭源 HAL | ASIC MAC 地址寄存器编程 |
| `PD_GET_MAC_ADDR_ADJ()` | 宏定义 | 闭源 HAL | 物理设备 MAC 邻接能力查询 |
| `PD_GET_11V_BCN_DUP()` | 宏定义 | 闭源 HAL | 11v Beacon 重复能力查询 |
| `MacTableLookup()` | common/ (内部) | MediaTek SDK | MAC 表查找（可能调用固件） |
| `bmgr_ops.bmgr_query_mbss_info` | bss_mngr/ | 函数指针 | BSS Manager ops，实现可能在有源码模块 |
| `g_int_callback.sem_lock_fn/unlock_fn` | os/rt_none.h | 回调 | 信号量回调函数，实际由平台注入（有源码） |

### 5.2 半开半闭（源码在 SDK 内，但为 MediaTek 专有 API）

| 接口 | 文件 | 说明 |
|---|---|---|
| `OS_SEM_LOCK/UNLOCK` | os/rt_none.h / rt_linux.h | OS 信号量抽象，定义在 SDK |
| `os_alloc_mem()` / `os_free_mem()` | os/ | OS 内存分配 |
| `NdisAllocateSpinLock()` / `NdisFreeSpinLock()` | os/ | NDIS 自旋锁 |
| `MlmeEnqueueForRecv()` | common/mlme.c | MLME 帧入队 |
| `wmode_2_str()` | common/ | 无线模式字符串化 |
| `GetAuthModeStr()` / `GetEncryModeStr()` | common/ | 认证/加密模式字符串化 |
| `bss_mngr_query_mbssid_ie()` | bss_mngr/bss_mngr_main.c | BSS Manager：查询 MBSSID IE |
| `initList()` / `insertTailList()` / `delEntryList()` | os/ | 链表操作 |
| `COPY_MAC_ADDR()` / `NdisEqualMemory()` | os/ | MAC 地址操作 |
| `MTWF_PRINT()` / `MTWF_DBG()` | os/ | 日志宏 |
| `REPORT_MGMT_FRAME_TO_MLME()` | rtmp.h | 宏展开为 MlmeEnqueueForRecv |

### 5.3 开源（Linux Kernel GPL）

| 接口 | 来源 |
|---|---|
| `cfg80211_find_elem()` / `cfg80211_find_ie()` / `cfg80211_find_ext_elem()` | `<net/cfg80211.h>` |
| `cfg80211_is_element_inherited()` / `cfg80211_find_elem_match()` | `<net/cfg80211.h>` |
| `ether_addr_to_u64()` / `u64_to_ether_addr()` | `<linux/etherdevice.h>` |
| `ieee80211_is_beacon()` | `<linux/ieee80211.h>` |
| `get_unaligned_le16()` | `<asm/unaligned.h>` |
| `kmemdup()` / `kfree()` | `<linux/slab.h>` |
| `BIT_ULL()` / `GENMASK_ULL()` | `<linux/bits.h>` |
| `WARN_ON()` | `<linux/bug.h>` |
| `struct ieee80211_mgmt` / `struct element` | `<linux/ieee80211.h>` |

---

## 六、数据结构关系图

```
struct _BSS_STRUCT
  │
  └── mbss_11v: struct mbss_11v_ctrl
        ├── mbss_11v_enable           → enum mbss_11v_mode (NONE/T/NT/CH)
        ├── mbss_11v_t_bss_idx        → transmitted BSS index
        ├── mbss_11v_grp_idx          → TX group index (0~3)
        ├── mbss_11v_nt_bss_num       → non-transmitted BSS count
        ├── mbss_11v_ch_bss_num       → co-hosted BSS count
        ├── mbss_11v_nt_idx           → NT-BSS index within group
        ├── mbss_11v_member           → LIST_HEADER (成员链表)
        │     └── mbss_11v_member_node
        │           ├── pNext
        │           ├── role_bss      → struct _BSS_STRUCT*
        │           └── role          → enum mbss_11v_mode
        ├── NDIS_SPIN_LOCK mbss_11v_ctrl_lock
        ├── mbss_11v_t_bss            → struct _BSS_STRUCT* (指针指向 T-BSS)
        └── mbss_11v_max_bssid_indicator → 2^n 最大 BSSID 数
```

---

## 七、关键宏定义

```c
#define IS_MBSSID_IE_NEEDED(_bss_11v_ctrl) \
    (IS_BSSID_11V_TRANSMITTED(_bss_11v_ctrl) && \
    (((struct mbss_11v_ctrl *)_bss_11v_ctrl)->mbss_11v_nt_bss_num))
// 条件: T-BSS 且存在 NT-BSS → 需要在 Beacon 中添加 MBSSID IE
```

---

## 八、流程概要图

```
┌─────────────────────────────────────────────────────────────────────┐
│                       上层调用方                                      │
├─────────────────┬─────────────────┬─────────────────┬────────────────┤
│ rtmp_init.c     │ bss_mngr_main.c │ bcn.c           │ cfg80211_ap.c │
│ rtmp_init_inf.c │ ap_cfg.c        │                 │ cmm_chip_mt.c │
│                 │                 │                 │ ap_data.c     │
└────────┬────────┴───────┬─────────┴───────┬─────────┴───────┬────────┘
         │                │                 │                 │
         ▼                ▼                 ▼                 ▼
┌──────────────────────────────────────────────────────────────────────┐
│                     mbss_11v.c 公开函数层                              │
│  mbss_11v_init / exit / group_add / group_remove /                   │
│  group_information / get_tx_wdev / tim_ie_handle /                   │
│  set_if_addr_gen3 / ap_ieee_802_11_rx_bcn_dup                        │
├──────────────────────────────────────────────────────────────────────┤
│                     mbss_11v.c 静态函数层                              │
│  free_nt_list / find_bss / add_member_bss / remove_member_bss /      │
│  show_bss_information / bssid_num_to_max_indicator                   │
│  [APCLI] gen_new_bssid / gen_new_ie / find_ie_match / find_ie /     │
│          get_profile_continuation / merge_profile / parse_mbssid_data│
└──────────┬───────────────────────────────────────────────────────────┘
           │
     ┌─────┴──────────────────────────────────────┐
     │           下游依赖层（调用方向）              │
     ▼                                            ▼
┌─────────────────┐                    ┌───────────────────────────┐
│ **闭源 HAL 层**   │                    │ **Linux Kernel GPL**      │
│ hc_get_chip_cap  │                    │ cfg80211_find_elem       │
│ hc_get_hw_band_idx│                   │ cfg80211_find_ie         │
│ MtAsicSetMbss... │                    │ ether_addr_to_u64        │
│ PD_GET_MAC_...   │                    │ ieee80211_is_beacon      │
│ MacTableLookup   │                    │ kmemdup/kfree            │
└─────────────────┘                    └───────────────────────────┘
           │
           ▼
┌──────────────────────────────┐
│ **MediaTek SDK (源码但专有)**  │
│ OS_SEM_LOCK/UNLOCK           │
│ os_alloc_mem / os_free_mem   │
│ MlmeEnqueueForRecv           │
│ bss_mngr_query_mbssid_ie     │
│ initList/delEntryList等链表  │
│ MTWF_PRINT/MTWF_DBG          │
└──────────────────────────────┘
```

---

## 九、汇总表

| 维度 | 数据 |
|---|---|
| **总行数** | 955 |
| **公开函数数** | 11（含 1 个条件编译内公开函数） |
| **静态函数数** | 10（含 8 个条件编译内静态函数） |
| **条件编译分支数** | 4（`DOT11V_MBSSID_SUPPORT` / `DOT11_EHT_BE` / `MAC_ADDR_ADJACENT_CHK` / `APCLI_CFG80211_SUPPORT`） |
| **条件编译代码量** | ~430 行（`APCLI` 块 ~393 行，其他约 37 行） |
| **有源码接口数（HAL/二进制）** | ~8 个 |
| **半开半闭接口数（SDK 源码）** | ~15 个 |
| **开源接口数（Linux Kernel）** | ~10 个 |
| **调用方文件数** | 8 个（rtmp_init.c / rtmp_init_inf.c / bss_mngr_main.c / bcn.c / cfg80211_ap.c / cmm_chip_mt.c / ap_cfg.c / ap_data.c） |
| **内部函数调用深度** | 最深 5 层：ap_data.c → ap_ieee_802_11_rx_bcn_dup → parse_mbssid_data → merge_profile → get_profile_continuation |

---

## 十、关键观察

1. **有源码清晰**：`hc_*`、`MtAsic*`、`PD_*` 宏是确切的闭源 HAL 边界；`MacTableLookup` 和 `bmgr_ops` 函数指针构成第二道边界。

2. **最大复杂度在 APCLI 块**：`APCLI_CFG80211_SUPPORT` 保护了 8 个函数（~393 行），这些是 Linux kernel cfg80211 的 MBSSID 帧处理移植代码。`parse_mbssid_data()` 是本文件最复杂的函数，它复制并适配了 `cfg80211_parse_mbssid_frame_data()` 的行为用于 STA 端接收 Beacon 时重建 NT-BSS 帧。

3. **两个独立功能域**：
   - **AP 端（发送）**：`group_add/remove` → `tim_ie_handle` → 插入 MBSSID IE + `get_tx_wdev` → 转发帧到 T-BSS
   - **STA 端（接收）**：`ap_ieee_802_11_rx_bcn_dup` → `parse_mbssid_data` → 拆分 MBSSID IE 并逐一上报 MLME

4. **Gen2 vs Gen3 地址分配**：`mbss_11v_set_if_addr_gen3` 是 11v 专用的 MAC 地址分配器；fallback 路径调用 `MtAsicSetMbssWdevIfAddrGen2()`（Gen2 方式）。

5. **并发保护**：所有对 mbss_11v_member 链表的操作都通过 `OS_SEM_LOCK/UNLOCK` 以 `mbss_11v_ctrl_lock` 保护。
