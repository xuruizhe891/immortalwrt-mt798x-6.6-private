# 追溯报告：asic_init_wtbl 函数体追溯

**日期**: 2026-07-12
**入口**: `cmm_asic.c:2731` — `INT asic_init_wtbl(struct _RTMP_ADAPTER *pAd, BOOLEAN bHardReset)`

---

## 调用链编号-1 — asic_init_wtbl（调度层）

**入口**: `cmm_asic.c:2731-2740`
**调用者代码摘要**:
```c
INT asic_init_wtbl(struct _RTMP_ADAPTER *pAd, BOOLEAN bHardReset)
{
    struct _RTMP_ARCH_OP *arch_ops = hc_get_arch_ops(pAd->hdev_ctrl);
    if (arch_ops->init_wtbl)
        return arch_ops->init_wtbl(pAd, bHardReset);
    AsicNotSupportFunc(pAd, __func__);
    return 0;
}
```

**返回值处理**:
- 若 `arch_ops->init_wtbl` 非 NULL，返回其调用结果
- 若为 NULL，返回 `0`（成功）

**异常路径**:
- `arch_ops->init_wtbl == NULL` → 调用 `AsicNotSupportFunc`，返 0，**错误被静默消耗**

**关键变量**:
- `arch_ops` = `hc_get_arch_ops(pAd->hdev_ctrl)`，指向 `ctrl->arch_ops`
- `ctrl->arch_ops` 类型 `struct _RTMP_ARCH_OP`，在 `hdev_basic.h:169` 嵌入 `hdev_ctrl` 结构体

---

## 调用链编号-2 — hc_get_arch_ops

**入口**: `cmm_asic.c:2733` → `hdev_ctrl.c:2245`
```c
inline struct _RTMP_ARCH_OP *hc_get_arch_ops(void *hdev_ctrl)
{
    struct hdev_ctrl *ctrl = hdev_ctrl;
    return &ctrl->arch_ops;
}
```
**说明**: 简单的内联函数，从 `hdev_ctrl` 取出内嵌的 `arch_ops` 结构体指针。`struct hdev_ctrl` 定义在 `hdev_basic.h:164`。

---

## 调用链编号-3 — arch_ops->init_wtbl 函数指针注册

**注册位置 1**: `mt7990.c:12459`
```c
arch_ops->init_wtbl = mtf_init_wtbl;
```
在 `mt7990_archOp_init()` 中赋值（12452-12551+行，含大量条件编译），随后由 `mt7990_init()` 在 `WfSysPreInit` 阶段调用。

**注册位置 2**: `mt7992.c:13355`
```c
arch_ops->init_wtbl = mtf_init_wtbl;
```
在 `mt7992_archOp_init()` 中赋值（13348-13508行，含大量条件编译），随后由 `mt7992_init()` 在 `WfSysPreInit` 阶段调用。

**说明**: 两个芯片路径指向同一个 backend 函数 `mtf_init_wtbl`。

---

## 调用链编号-4 — mtf_init_wtbl（实际执行体）

**入口**: `mt_fmac.c:1379-1385`
```c
INT mtf_init_wtbl(RTMP_ADAPTER *pAd, BOOLEAN bHardReset)
{
    pAd->mac_ctrl.wtbl_base_addr[0] = (UINT32)WTBL_BASE_ADDR + WTBL_BASE_ADDR_OFFSET;
    pAd->mac_ctrl.wtbl_entry_size[0] = (UINT16)WTBL_PER_ENTRY_SIZE;
    pAd->mac_ctrl.wtbl_entry_cnt[0] = hc_get_chip_wtbl_max_num(pAd);
    return TRUE;
}
```

**返回值处理**: 永远返回 `TRUE`（1），无失败路径。

**宏展开**:
- `WTBL_BASE_ADDR` = `0x30000`（`wf_wtbl.h:33`）
- `WTBL_BASE_ADDR_OFFSET` = `0x8000`（`mt_fmac.c:1377`，注释说明因 WTBL 基址从 `0x820e0000` 变为 `0x820e8000`，PCIE 重映射偏移）
- `WTBL_PER_ENTRY_SIZE` = `0x100`（`wf_wtbl.h:34`，256 字节/条目）
- `hc_get_chip_wtbl_max_num(pAd)` = `_pAd->physical_dev->chip_cap.wtbl_max_entries`（`hdev_ctrl.h:245`）

**最终计算值**:
- `wtbl_base_addr[0]` = `0x30000 + 0x8000` = `0x38000`
- `wtbl_entry_size[0]` = `256`（字节）
- `wtbl_entry_cnt[0]` = 见 `wtbl_max_entries` 赋值

**关键变量**: `pAd->mac_ctrl` 类型为 `struct rtmp_mac_ctrl`（`rtmp.h:5412`），含 `wtbl_entry_cnt[4]`, `wtbl_entry_size[4]`, `wtbl_base_addr[4]`。

---

## 调用链编号-5 — hc_get_chip_wtbl_max_num（宏→字段访问）

**定义**: `hdev_ctrl.h:245`
```c
#define hc_get_chip_wtbl_max_num(_pAd) (_pAd->physical_dev->chip_cap.wtbl_max_entries)
```

**赋值位置**:
- `mt7990.c:10763`: `chip_cap->wtbl_max_entries = MT7990_MT_WTBL_SIZE;`
- `mt7992.c:11712`: `chip_cap->wtbl_max_entries = MT7992_MT_WTBL_SIZE;`

**MT7990_MT_WTBL_SIZE** = `1088`（`mt7990.h:36`），同时作为 `CFG_STA_REC_NUM` 和 `MAX_LEN_OF_MAC_TABLE`。

**MT7992_MT_WTBL_SIZE**:
- `#ifdef MEMORY_SLIM`: `MAX_STA_NUM + MAX_BSS_NUM + 1` = `256 + 16 + 1` = `273`（`mt7992.h:59-62`）
- `#else`: `544`（`mt7992.h:64`）

**类型**: `UINT16`，定义在 `_RTMP_CHIP_CAP` 结构体 `cmm_chip.h:1158`。

---

## 调用链编号-6 — AsicNotSupportFunc（降级路径）

**入口**: `cmm_asic.c:45-58`
```c
VOID AsicNotSupportFunc(RTMP_ADAPTER *pAd, const RTMP_STRING *caller)
{
    RTMP_STRING *str;
    UINT32 hif_type = GET_HIF_TYPE(pAd);
    if (hif_type <= HIF_MAX)
        str = hif_2_str[hif_type];
    else
        str = hif_2_str[HIF_MAX];
    MTWF_DBG(NULL, DBG_CAT_HW, CATHW_MAC, DBG_LVL_INFO,
             "%s(): NotSupportedFunc for this arch(%s)!\n", caller, str);
}
```

**说明**: 仅打印一条调试信息，无错误返回值，无恢复机制。调用 `asic_init_wtbl` 时若 `init_wtbl` 为 NULL，**静默降级**（返回 0，上层也不检查）。

---

## 调用链编号-7 — WfMacInit（asic_init_wtbl 的调用者）

**入口**: `hw_init.c:52-108`
```c
INT32 WfMacInit(RTMP_ADAPTER *pAd)
{
    INT ret = NDIS_STATUS_SUCCESS;
    ...
    mac_init(pAd);           // line 66 — 返回值未检查
    asic_init_wtbl(pAd, TRUE); // line 67 — 返回值未检查
    ...
    ret = chip_init_hw_ring_setting(pAd); // line 106
    return ret;                           // line 107
}
```

**关键发现**:
- `asic_init_wtbl` 的返回值**未被检查**
- `mac_init` 的返回值**未被检查**
- `WfMacInit` 的返回仅取决于 `chip_init_hw_ring_setting`（`cmm_chip.c:773`）

**WfMacInit 被调用位置**:
1. `rtmp_init.c:278`: `NICInitializeAdapter()` → 调用 `WfMacInit` 并检查其返回值
2. `hwifi_main.c:421`: `HwCtrlInit()` → 调用 `WfMacInit` 并检查其返回值

---

## 调用链编号-8 — mac_init（asiC_init_wtbl 前的初始化）

**入口**: `hw_init.c:35-50`
```c
static INT mac_init(RTMP_ADAPTER *pAd)
{
    struct _RTMP_CHIP_OP *ops = hc_get_chip_ops(pAd->hdev_ctrl);
    if (ops->AsicMacInit != NULL)
        ops->AsicMacInit(pAd);
    AsicAutoFallbackInit(pAd);
    AsicSetMacMaxLen(pAd);
    return TRUE;
}
```

**说明**: static 函数，调用芯片特定的 `AsicMacInit`，然后设置 auto-fallback 和 MAC 最大长度。返回值恒为 TRUE。

---

## 调用链编号-9 — WfSysPreInit（确保 init_wtbl 被注册的前置条件）

**入口**: `hw_init.c:136-166`
```c
INT32 WfSysPreInit(RTMP_ADAPTER *pAd)
{
#ifdef MT7990
    if (IS_MT7990(pAd))
        mt7990_init(pAd);   // 注册 arch_ops，含 init_wtbl
#endif
#ifdef MT7992
    if (IS_MT7992(pAd))
        mt7992_init(pAd);   // 注册 arch_ops，含 init_wtbl
#endif
    ...
    return 0;
}
```

**说明**: `WfSysPreInit` 必须在 `WfMacInit` **之前**调用。若芯片匹配不到 `MT7990`/`MT7992` 任一分支，`arch_ops->init_wtbl` 保持 NULL，后续 `asic_init_wtbl` 走 `AsicNotSupportFunc` 降级路径。

---

## 条件编译宏出现位置汇总

| 宏定义 | 文件 | 行号 | 影响 |
|---|---|---|---|
| `#ifdef MT7990` | `mt7990.c:14` | 整个文件条件编译 | 控制 mt7990 初始化代码是否编入 |
| `#ifdef MT7992` | `mt7992.c:14` | 整个文件条件编译 | 控制 mt7992 初始化代码是否编入 |
| `#ifdef MEMORY_SLIM` | `mt7992.h:59` | WTBL 容量 | `273` vs `544` |
| `#ifdef CONFIG_AP_SUPPORT` | `mt7992.c:13366` | archSetWdevIfAddr 等 | AP 模式额外 ops |
| `#if defined(MBSS_AS_WDS_AP_SUPPORT) \|\| defined(APCLI_AS_WDS_STA_SUPPORT)` | `mt7992.c:13373` | WDS 4-Addr 转发 | WDS 功能 |
| `#ifdef HTC_DECRYPT_IOT` | `mt7992.c:13376` | archSetWcidAAD_OM | IOT 解密 |
| `#ifdef DOT11V_MBSSID_SUPPORT` | `mt7992.c:13381` | archUpdateBeacon 选型 | MBSSID 支持 |
| `#ifdef WIFI_UNIFIED_COMMAND` | `mt7992.c:13391` | uniCmd 系列 ops | 统一命令框架 |
| `#ifdef ZERO_PKT_LOSS_SUPPORT` | `mt7992.c:13402` | 零丢包功能 | 信道统计/跳过 TX |
| `#ifdef VLAN_SUPPORT` | `mt7992.c:13430` | VLAN ID/优先级 | VLAN 功能 |
| `#ifdef IGMP_SNOOP_SUPPORT` | `mt7992.c:13436` | IGMP 侦听 | 组播管理 |
| `#ifdef WFDMA_WED_COMPATIBLE` | `mt7992.c:13449` | asic_wa_update | WED 兼容 |
| `#ifdef WF_RESET_SUPPORT` | `mt7992.c:13454` | 子系统复位/心跳 | 复位恢复 |
| `#ifdef TX_POWER_CONTROL_SUPPORT_V2` | `mt7992.c:13476` | 功率校准 ops | TX 功率控制 v2 |
| `#ifdef SINGLE_SKU_V2` | `mt7992.c:13483` | SKU 参数配置 | 单 SKU v2 |
| `#ifdef AIR_MONITOR` | `mt7992.c:13487` | 空中监测 | 监控模式 |
| `#ifdef DOT11_EHT_BE` | `mt7992.c:13493` | EHT BE 特性 ops | EHT 功能 |
| `#ifdef TXRX_STAT_SUPPORT` | `mt7992.c:13502` | MIB 统计 | TX/RX 统计 |
| `#ifdef HWIFI_SUPPORT` | `cmm_asic.h:608` | fill_cmd_header 等 | 管理帧 TX 路径 |
| `#ifdef SNIFFER_RADIOTAP_SUPPORT` | `cmm_asic.h:616` | radiotap 转换 | 嗅探器 |
| `#ifdef DOT11_N_SUPPORT` | `cmm_asic.h:473` | archSetRDG | RDG 支持 |
| `#ifdef DOT11_VHT_AC` | `mt7992.c:13418` | archSetRtsSignalTA | VHT AC |
| `#ifdef CONFIG_ATE` | `cmm_asic.h:601` | ate_hw_tx | ATE 测试模式 |
| `#ifdef SW_CONNECT_SUPPORT` | `cmm_chip.h:1163` | 软件连接扩展 WTBL | SW STA 连接 |

---

## 有条件声明无定义的函数名

| 函数名 | 声明位置 | 定义状态 |
|---|---|---|
| `mtd_init_wtbl` | `mt_dmac.h:2052` | **无定义** — 仅有声明，对应的实现体不存在 |

---

## 所有函数指针注册位置和调用位置

| 函数指针 | 结构体| 注册位置 | 调用位置 |
|---|---|---|---|
| `init_wtbl` | `_RTMP_ARCH_OP` | `mt7990.c:12459` / `mt7992.c:13355` | `cmm_asic.c:2736` |
| (注册的实际函数) | — | `mtf_init_wtbl` | — |
| `get_wtbl_entry234` | `_RTMP_ARCH_OP` | `mt7990.c:12458` / `mt7992.c:13354` | `cmm_asic.c:2747` |
| **注意**: `init_wtbl` 仅在这两个芯片文件中注册，均指向 `mtf_init_wtbl` |

---

## 所有返回值没被检查的地方

| 位置 | 未检查的调用 | 影响 |
|---|---|---|
| `hw_init.c:66` | `mac_init(pAd)` 返回值被忽略 | `mac_init` 返回 `TRUE`（非错误值），即使失败上层也不感知 |
| `hw_init.c:67` | `asic_init_wtbl(pAd, TRUE)` 返回值被忽略 | 即使 `init_wtbl` 未注册（路径 NULL 时返 0），`WfMacInit` 仍返回成功 |

---

## 所有错误被静默消耗的地方

| 位置 | 场景 | 后果 |
|---|---|---|
| `cmm_asic.c:2738-2739` | `arch_ops->init_wtbl` 为 NULL | 调用 `AsicNotSupportFunc` 仅打印一行调试日志 → 返回 0 → `WfMacInit` 不检查 → 初始化看似成功，但 `mac_ctrl.wtbl_*` 保持未初始化状态 |
| `hw_init.c:66-67` | `mac_init` / `asic_init_wtbl` 返回值被忽略 | 任何初始化失败都被 `WfMacInit` 屏障消除，上层 `NICInitializeAdapter`/`HwCtrlInit` 的返回值检查无意义 |

---

## 涉及的模块名称

| 模块 | 文件（mt_wifi7 路径） | 作用 |
|---|---|---|
| **hw_ctrl（硬件控制层）** | `hw_ctrl/cmm_asic.c` | `asic_init_wtbl` 定义、`AsicNotSupportFunc` 定义 |
| **hw_ctrl（硬件控制层）** | `hw_ctrl/hw_init.c` | `WfMacInit` 调用者、`WfSysPreInit` 芯片初始化调度 |
| **hw_ctrl（硬件控制层）** | `hw_ctrl/hdev_ctrl.c` | `hc_get_arch_ops` 实现、`hc_set_chip_wtbl_num` |
| **hw_ctrl（硬件控制层）** | `hw_ctrl/cmm_chip.c` | `chip_init_hw_ring_setting` |
| **include/hw_ctrl（头文件）** | `include/hw_ctrl/cmm_asic.h` | `_RTMP_ARCH_OP` 结构体定义、`init_wtbl` 声明 |
| **include/hw_ctrl（头文件）** | `include/hw_ctrl/hdev/hdev_basic.h` | `hdev_ctrl` 结构体定义（含 `arch_ops` 成员） |
| **include** | `include/hdev_ctrl.h` | `hc_get_arch_ops` 和 `hc_get_chip_wtbl_max_num` 声明/宏 |
| **chip/mt7990** | `chip/mt7990/mt7990.c` | `mt7990_archOp_init`（注册 `init_wtbl`）、`mt7990_init` |
| **chip/mt7992** | `chip/mt7992/mt7992.c` | `mt7992_archOp_init`（注册 `init_wtbl`）、`mt7992_init` |
| **chip/mac_mt（FMAC）** | `chip/mac_mt/mt_fmac.c` | `mtf_init_wtbl` 实际函数体、`WTBL_BASE_ADDR_OFFSET` 宏 |
| **chip/mac_mt（DMAC）** | `include/chip/mac_mt/dmac/mt_dmac.h` | 声明了未定义的 `mtd_init_wtbl` |
| **chip/mac_mt（DMAC）** | `include/chip/mac_mt/dmac/wf_wtbl.h` | `WTBL_BASE_ADDR`、`WTBL_PER_ENTRY_SIZE` 宏 |
| **include/chip** | `include/chip/mt7990.h` | `MT7990_MT_WTBL_SIZE`（1088） |
| **include/chip** | `include/chip/mt7992.h` | `MT7992_MT_WTBL_SIZE`（544/273） |
| **include** | `include/rtmp.h` | `rtmp_mac_ctrl` 结构体（含 wtbl 字段） |
| **common** | `common/rtmp_init.c` | `NICInitializeAdapter` 顶层初始化入口 |
| **hw_ctrl** | `hw_ctrl/hwifi_main.c` | `HwCtrlInit` 另一入口 |
| **mt_hwifi（镜像路径）** | `mt_hwifi/...` | 与 mt_wifi7 完全相同的代码结构 |

---

## 调用链总览

```
NICInitializeAdapter (rtmp_init.c:274)
  └→ WfMacInit (hw_init.c:52)
       ├─ mac_init (hw_init.c:35) [返回值未检查]
       │    └─ ops->AsicMacInit(pAd)     ← 芯片特定 MAC 寄存器初始化
       │    └─ AsicAutoFallbackInit(pAd)
       │    └─ AsicSetMacMaxLen(pAd)
       ├─ asic_init_wtbl (cmm_asic.c:2731) [返回值未检查]
       │    ├─ hc_get_arch_ops (hdev_ctrl.c:2245)
       │    ├─ arch_ops->init_wtbl(pAd, TRUE)
       │    │    └─ mtf_init_wtbl (mt_fmac.c:1379)
       │    │         ├─ WTBL_BASE_ADDR + WTBL_BASE_ADDR_OFFSET = 0x30000 + 0x8000
       │    │         ├─ WTBL_PER_ENTRY_SIZE = 0x100 (256)
       │    │         └─ hc_get_chip_wtbl_max_num(pAd) = chip_cap.wtbl_max_entries
       │    │                                                ├─ MT7990: 1088
       │    │                                                └─ MT7992: 544 (或273 if MEMORY_SLIM)
       │    └─ [if init_wtbl==NULL] → AsicNotSupportFunc (仅打印日志, 返0)
       └─ chip_init_hw_ring_setting (cmm_chip.c:773) [唯一影响WfMacInit返回值]

WfSysPreInit (hw_init.c:136) [在 WfMacInit 之前调用]
  └─ mt7992_init() 或 mt7990_init()
       └─ mt799X_archOp_init() → arch_ops->init_wtbl = mtf_init_wtbl;
```

---

## 关键风险点总结

1. **函数指针 NULL 降级不可恢复**: `init_wtbl` 为 NULL 时，仅打印一行 INFO 级日志后返回 0，上层不感知。若 `WfSysPreInit` 未匹配到芯片导致 arch_ops 未填充，`mac_ctrl.wtbl_*` 保持零值不会报错。

2. **初始化返回值链断路**: `WfMacInit` 中 `mac_init()` 和 `asic_init_wtbl()` 的返回值均被忽略。`WfMacInit` 的返回仅取决于 `chip_init_hw_ring_setting()` 的结果。

3. **`mtd_init_wtbl` 悬空声明**: `mt_dmac.h:2052` 声明了 `mtd_init_wtbl`，但没有任何 .c 文件提供定义。DMAC（BMAC）路径当前不存在独立的 init_wtbl 实现。

4. **bHardReset 参数被忽略**: `asic_init_wtbl` 接受 `bHardReset` 参数并原样传入 `init_wtbl` 回调，但 `mtf_init_wtbl` 的函数体**未使用** `bHardReset` 参数。
