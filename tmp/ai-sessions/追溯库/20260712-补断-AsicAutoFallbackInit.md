# 补断报告：AsicAutoFallbackInit 函数体追溯

**追溯日期**：2026-07-12  
**目标设备**：tplink_tl-7dr7230-v2 (MT7988A + MT7992)  
**配置文件**：`.config` line 70 `CONFIG_TARGET_mediatek_filogic_a73_DEVICE_tplink_tl-7dr7230-v2=y`

---

## 1. 入口函数体

**文件**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/cmm_asic.c` lines 114-125

```c
INT AsicAutoFallbackInit(RTMP_ADAPTER *pAd)
{
#ifdef MT_MAC
    struct _RTMP_ARCH_OP *arch_ops = hc_get_arch_ops(pAd->hdev_ctrl);

    if (arch_ops->archAutoFallbackInit)
        return arch_ops->archAutoFallbackInit(pAd);

#endif
    AsicNotSupportFunc(pAd, __func__);
    return FALSE;
}
```

**局部变量**：`arch_ops` — 指向 `hdev_ctrl.arch_ops` 的指针（非堆分配，无释放问题）

---

## 2. 调用链展开

### 2.1 完整下调用链 (1条)

```
NICInitializeAdapter()                      [common/rtmp_init.c:274]
  └─ WfMacInit(pAd)                         [hw_ctrl/hw_init.c:52]
       └─ mac_init(pAd)                     [hw_ctrl/hw_init.c:35]  (static)
            ├─ ops->AsicMacInit(pAd)        [hw_ctrl/hw_init.c:43]  (chip_ops 函数指针)
            ├─ AsicAutoFallbackInit(pAd)    [hw_ctrl/hw_init.c:46]  ← 目标函数
            └─ AsicSetMacMaxLen(pAd)        [hw_ctrl/hw_init.c:47]
```

还有另一条调用路径：

```
hwifi_main() / hwifi_init()                [hw_ctrl/hwifi_main.c]
  └─ WfMacInit(ad)                          [hw_ctrl/hwifi_main.c:421]
       └─ mac_init(pAd)                     [同上]
```

### 2.2 AsicAutoFallbackInit 内部执行流

```
AsicAutoFallbackInit(pAd)
  ├── [MT_MAC 定义时]
  │     ├── hc_get_arch_ops(pAd->hdev_ctrl)   → &hdev_ctrl.arch_ops
  │     └── if (arch_ops->archAutoFallbackInit)  ← NULL，条件不成立
  └── [MT_MAC 未定义或函数指针为 NULL]
        └── AsicNotSupportFunc(pAd, __func__)   ← 只打日志，无错误返回
        └── return FALSE;
```

### 2.3 hc_get_arch_ops 实现

**文件**：`hw_ctrl/hdev_ctrl.c:2245`  
**定义**：
```c
inline struct _RTMP_ARCH_OP *hc_get_arch_ops(void *hdev_ctrl)
{
    struct hdev_ctrl *ctrl = hdev_ctrl;
    return &ctrl->arch_ops;
}
```
**说明**：空指针检查：无。若 `hdev_ctrl` 为 NULL，此处会解引用空指针崩溃。

### 2.4 archAutoFallbackInit 函数指针注册

**MT7992** — `chip/mt7992/mt7992.c:13356`
```c
arch_ops->archAutoFallbackInit = NULL;
```
**MT7990** — `chip/mt7990/mt7990.c:12460`
```c
arch_ops->archAutoFallbackInit = NULL;
```
**其他芯片**：不存在 `archOp_init` 函数，因此 `archAutoFallbackInit` 保持为结构体零值（NULL）。

**结论**：当前所有芯片都把 `archAutoFallbackInit` 设为 NULL。运行时永远走 `AsicNotSupportFunc` 分支。

---

## 3. 涉及文件清单（共 10 个）

| # | 文件路径 | 角色 |
|---|---------|------|
| 1 | `hw_ctrl/cmm_asic.c` | AsicAutoFallbackInit 定义 + AsicNotSupportFunc 定义 |
| 2 | `include/hw_ctrl/cmm_asic.h` | `_RTMP_ARCH_OP` 结构体定义 (line 465-693) + AsicAutoFallbackInit 声明 (line 347) |
| 3 | `include/hw_ctrl/cmm_asic_mt.h` | `MtAsicAutoFallbackInit` 声明 (line 340)，**无定义** |
| 4 | `hw_ctrl/hdev_ctrl.c` | `hc_get_arch_ops` 实现 (line 2245) |
| 5 | `include/hdev_ctrl.h` | `hc_get_arch_ops` 声明 (line 232) |
| 6 | `include/hw_ctrl/hdev/hdev_basic.h` | `struct hdev_ctrl` 定义 (line 164-180)，内嵌 `arch_ops` 字段 |
| 7 | `hw_ctrl/hw_init.c` | `mac_init` 和 `WfMacInit` — AsicAutoFallbackInit 的调用者 |
| 8 | `common/rtmp_init.c` | `NICInitializeAdapter` — WfMacInit 的上层调用者 |
| 9 | `chip/mt7992/mt7992.c` | `mt7992_archOp_init` — `archAutoFallbackInit = NULL` |
| 10 | `chip/mt7990/mt7990.c` | `mt7990_archOp_init` — `archAutoFallbackInit = NULL` |

---

## 4. 有条件声明无定义的函数名

| 函数名 | 声明位置 | 定义 | 备注 |
|--------|---------|------|------|
| `MtAsicAutoFallbackInit` | `include/hw_ctrl/cmm_asic_mt.h:340` | **不存在** | 永远不被调用，是死声明 |

说明：`cmm_asic_mt.h` 中声明了 `INT32 MtAsicAutoFallbackInit(struct _RTMP_ADAPTER *pAd)`，但没有任何 `.c` 文件实现该函数。所有芯片的 `archOp_init` 都把该槽位置为 NULL，这是一个**废弃的接口声明**。

---

## 5. 条件编译宏出现位置汇总

| 文件名:行号 | 宏 | 用途 |
|------------|---|------|
| `cmm_asic.c:116` | `#ifdef MT_MAC` | 包裹 AsicAutoFallbackInit 的函数体主体 |
| `cmm_asic.c:122` | `#endif` | MT_MAC 结束 |
| `cmm_asic.h:32-36` | `#ifdef MT_MAC` | 条件包含 cmm_asic_mt.h / cmm_asic_mt_fw.h / cmm_asic_mt_fmac.h |
| `cmm_asic.h:473` | `#ifdef DOT11_N_SUPPORT` | archSetRDG 字段 |
| `cmm_asic.h:488` | `#ifdef DOT11_EHT_BE` | EHT 相关字段组 |
| `cmm_asic.h:498` | `#ifdef ZERO_PKT_LOSS_SUPPORT` | 丢包统计字段组 |
| `cmm_asic.h:506` | `#ifdef HTC_DECRYPT_IOT` | 解密相关字段 |
| `cmm_asic.h:510` | `#if defined(MBSS_AS_WDS_AP_SUPPORT) \|\| defined(APCLI_AS_WDS_STA_SUPPORT)` | WDS 4地址头转换 |
| `cmm_asic.h:539` | `#ifdef WIFI_UNIFIED_COMMAND` | 统一命令接口的字段 |
| `cmm_asic.h:551` | `#ifdef WIFI_UNIFIED_COMMAND` | 统一命令接口的字段 |
| `cmm_asic.h:653` | `#if defined(TX_POWER_CONTROL_SUPPORT) \|\| defined(TX_POWER_CONTROL_SUPPORT_V2)` | 功率控制 |
| 更多... | (cmm_asic.h 中 `_RTMP_ARCH_OP` 结构体内还有多个条件编译) | — |
| `hw_init.c:55` | `#ifdef WIFI_UNIFIED_COMMAND` | WfMacInit 内部 |
| `hw_init.c:58` | `#ifdef CONFIG_3_WIRE_SUPPORT` | WfMacInit 内部 |
| `hw_init.c:63` | `#ifdef DMA_SCH_SUPPORT` | WfMacInit 内部 |
| `hw_init.c:68` | `#ifdef HDR_TRANS_RX_SUPPORT` | WfMacInit 内部 |
| `hw_init.c:75` | `if (IS_ASIC_CAP(...))` | 运行时条件判断（非编译期宏） |

**对当前路径的关键条件**：`MT_MAC` 宏决定 AsicAutoFallbackInit 的函数指针路径是否使能。在 MT7992 平台，`MT_MAC` 被定义（由芯片配置决定），因此走 `#ifdef MT_MAC` 分支。

---

## 6. 所有函数指针注册位置和调用位置

### 6.1 archAutoFallbackInit

| 操作 | 位置 | 值 |
|------|------|-----|
| 声明（结构体字段） | `include/hw_ctrl/cmm_asic.h:470` | `INT (*archAutoFallbackInit)(struct _RTMP_ADAPTER *pAd)` |
| 注册（MT7992） | `chip/mt7992/mt7992.c:13356` | `= NULL` |
| 注册（MT7990） | `chip/mt7990/mt7990.c:12460` | `= NULL` |
| 调用 | `hw_ctrl/cmm_asic.c:119-120` | `arch_ops->archAutoFallbackInit(pAd)` |

### 6.2 hc_get_arch_ops

| 操作 | 位置 |
|------|------|
| 声明 | `include/hdev_ctrl.h:232` |
| 定义 | `hw_ctrl/hdev_ctrl.c:2245` |
| 被调用 | `hw_ctrl/cmm_asic.c:117` |

---

## 7. 所有返回值没被检查的地方

| 位置 | 调用 | 返回值类型 | 未检查说明 |
|------|------|-----------|-----------|
| `hw_ctrl/hw_init.c:46` | `AsicAutoFallbackInit(pAd)` | `INT` | **返回值被完全丢弃**。`mac_init()` 返回 `TRUE` 无论如何。 |

说明：`mac_init()` 的返回值是硬编码的 `return TRUE`（line 49），完全忽略了 `AsicAutoFallbackInit` 的返回值。即使 `AsicAutoFallbackInit` 返回 `FALSE`（表示初始化失败），`mac_init` 也不会向上传播该错误。上层 `WfMacInit` 虽然会对 `mac_init` 的返回值做检查，但 `mac_init` 永远返回 TRUE。

对比：`WfMacInit` 中 `chip_init_hw_ring_setting(pAd)`（line 106）的返回值被正确检查并通过 `return ret` 传播。

---

## 8. 所有错误被静默消耗的地方

| 位置 | 说明 |
|------|------|
| `hw_ctrl/cmm_asic.c:123` | `AsicNotSupportFunc(pAd, __func__)`：该函数只调用 `MTWF_DBG` 打印一条日志，**无错误码返回、无错误传播**。其原型 `VOID AsicNotSupportFunc(...)` 本身就是无返回值的。 |
| `hw_ctrl/hw_init.c:46` | `AsicAutoFallbackInit` 的返回值未被检查，错误被 `mac_init` 的 `return TRUE` 静默消耗。 |
| `hw_ctrl/cmm_asic.c:119` | if 分支检查函数指针为空后不返回错误，直接落到 `AsicNotSupportFunc` |

**影响**：即使 future 芯片实现了 `archAutoFallbackInit` 并返回错误，该错误也无法传播到初始化调用链的上层。当前 MT7992/MT7990 上函数指针为 NULL 被视为"不支持"，只是打日志，不影响初始化成功与否。

---

## 9. 涉及的其他模块名称

| 模块名 | 文件 | 说明 |
|--------|------|------|
| **hdev_ctrl** (硬件设备控制) | `hw_ctrl/hdev_ctrl.c` | 提供 `hc_get_arch_ops` 实现 |
| **chip/mt7992** | `chip/mt7992/mt7992.c` | MT7992 芯片 archOp 初始化，将 `archAutoFallbackInit` 置 NULL |
| **chip/mt7990** | `chip/mt7990/mt7990.c` | MT7990 芯片 archOp 初始化，将 `archAutoFallbackInit` 置 NULL |
| **chip/common** | `include/chip/common.h` | 通用芯片头文件（当前路径未直接涉及） |
| **mcu** | `chip/mcu/andes_mt.c` | MCU 相关代码（当前路径未直接涉及，但有 `hc_get_arch_ops` 的调用） |
| **cfg80211** | `os/linux/cfg80211/cfg80211_ap.c` | cfg80211 接口层（有 `hc_get_arch_ops` 调用但与本路径无关） |

---

## 10. 锁/内存/循环行号记录

| 类型 | 位置 | 说明 |
|------|------|------|
| 锁 | 无 | AsicAutoFallbackInit 不涉及任何加锁操作 |
| 堆内存分配 | 无 | 函数内无 kmalloc/malloc |
| 栈内存 | `cmm_asic.c:117` | 仅分配局部指针 `arch_ops` (8字节)，无释放问题 |
| 循环 | 无 | AsicAutoFallbackInit 内无循环 |
| 递归 | 无 | AsicAutoFallbackInit 不会被递归调用 |

---

## 11. 总结发现的异常

### 11.1 死声明
`MtAsicAutoFallbackInit` 在 `cmm_asic_mt.h:340` 声明但从未被任何 `.c` 文件实现。推测是遗留代码，原本预期各芯片各自实现，但实际上从未有芯片提供实现。

### 11.2 空指针风险
`hc_get_arch_ops` 在 `hdev_ctrl.c:2245` 的实现不做 `hdev_ctrl` 参数的空指针检查。若 `pAd->hdev_ctrl` 为 NULL（比如在初始化早期阶段），将引发内核崩溃。但考虑到 AsicAutoFallbackInit 在 `WfMacInit → mac_init` 调用链中执行，此时 `hdev_ctrl` 应已初始化完成，实际风险较低。

### 11.3 返回值传递断裂
`AsicAutoFallbackInit` → `mac_init` → `WfMacInit` 链中：
- AsicAutoFallbackInit 返回 `INT` (FALSE=0)
- mac_init 声明为 `static INT` 但始终 `return TRUE`
- WfMacInit 检查 `mac_init` 的返回值但 `mac_init` 固定返回 TRUE

**结论**：即使 AsicAutoFallbackInit 未来被赋予实际功能并返回失败，该失败也无法影响设备初始化结果。

### 11.4 函数指针为 NULL 的处理模式
`AsicAutoFallbackInit` 使用的标准模式是"有实现则调用，无实现则打日志返回 FALSE"。这种模式在 `cmm_asic.c` 中大量使用（`AsicGetCrcErrCnt`, `AsicGetCCACnt`, `AsicGetChBusyCnt`, `AsicSetAutoFallBack` 等）。但对于 `AsicAutoFallbackInit`，当前没有任何芯片提供非 NULL 的实现，它是一个"全局不可用的接口"。

### 11.5 条件编译分支
在 `#ifdef MT_MAC` 未定义的情况下（非 MT 芯片或编译配置），函数直接走 `AsicNotSupportFunc` + `return FALSE`。当前目标设备 MT7992 定义了 MT_MAC，故走函数指针路径。

---

## 12. 函数调用关系图（文本）

```
NICInitializeAdapter()                    [rtmp_init.c:274]
  └─ WfMacInit(pAd)                       [hw_init.c:52]
       ├─ [DMA_SCH] AsicDMASchedulerInit()
       ├─ mac_init(pAd)                   [hw_init.c:35] static
       │    ├─ ops->AsicMacInit(pAd)       (chip_ops 函数指针)
       │    ├─ AsicAutoFallbackInit(pAd)   [cmm_asic.c:114]  ← 本追溯目标
       │    │    ├─ hc_get_arch_ops()      [hdev_ctrl.c:2245]
       │    │    │    └─ return &ctrl->arch_ops
       │    │    ├─ [MT_MAC] if (arch_ops->archAutoFallbackInit)  ← NULL
       │    │    │    └─ (不执行)
       │    │    └─ AsicNotSupportFunc()   [cmm_asic.c:45] 仅打印日志
       │    └─ AsicSetMacMaxLen(pAd)
       ├─ asic_init_wtbl()
       ├─ [HDR_TRANS] AsicRxHeaderTransCtl()
       ├─ [fASIC_CAP_MCU_OFFLOAD] AsicAutoBATrigger()
       ├─ [hwifi_get_inf_num==0] ...
       └─ chip_init_hw_ring_setting()      ← 返回值被正确检查
```
