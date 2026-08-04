# SrInit 全链追溯报告（完整版）

> **目标文件：** `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/sr_cmd.c`
> **入口函数：** `SrInit`（第 163 行）
> **追踪时间：** 2026-07-12
> **当前配置：** `CONFIG_MTK_WIFI7_CFG_SUPPORT_FALCON_SR=y`，SR 代码全量编译

---

## 调用链编号-1：Kernel → SrInit（完整链）

### 调用链全路径

```
[Linux Kernel 网络框架]
    → ndo_open (net_device_ops)                         ← 内核边界
        → ap_inf_open (ap/ap.c:9391)                    ← AP 模式接口打开
            → wifi_sys_open (ap/ap.c:9430)
                → mt_wifi_open (rt_main_dev.c:259)
                    → mt_wifi_init (rtmp_init_inf.c:406)
                        → SrInit (sr_cmd.c:163)          ← 返回值丢弃
                            → os_zero_mem (rt_linux.c:3153)
                                → memset (ptr, 0, len)   ← Linux 内核标准库 / 有源码
```

**备选入口：**
```
virtual_if_init_handler (rt_main_dev.c:498)
    → mt_wifi_open(pAd->net_dev) (rt_main_dev.c:523)
        → ... → SrInit (同上)
```

---

### 入口1: SrInit 函数实现 — sr_cmd.c:163-176

```c
NDIS_STATUS SrInit(RTMP_ADAPTER *pAd)
{
    if (pAd == NULL)
        return NDIS_STATUS_INVALID_DATA;       /* 行 165-166 */

    os_zero_mem(&pAd->SrMeshTopologyUpdateParams, sizeof(struct sr_mesh_topology_update_params));
    os_zero_mem(&pAd->SrSelfSrgBM, sizeof(struct SR_MESH_SRG_BITMAP_T));
    os_zero_mem(&pAd->SrSelfSrgBMMan, sizeof(struct SR_MESH_SRG_BITMAP_T));

    pAd->SrSelfSrgBMMode = 0;                 /* 对应 ENUM_SR_SELF_BM_AUTO */
    pAd->SrMeshTopoLock = 0;                  /* 对应 ENUM_SR_TOPO_LOCK_AUTO */
    pAd->SrMeshUlMode = 0;

    return NDIS_STATUS_SUCCESS;                /* 行 175-176 */
}
```

**返回值：**
| 返回值 | 值 | 条件 |
|---|---|---|
| `NDIS_STATUS_INVALID_DATA` | `0x02` | `pAd == NULL` |
| `NDIS_STATUS_SUCCESS` | `0x00` | 正常路径 |

---

### 入口2: 初始化字段清单

所有字段属于 `_RTMP_ADAPTER` 结构体（`#ifdef CFG_SUPPORT_FALCON_SR` 内），定义在 `rtmp.h:7638-7646`：

| 字段名 | 类型 | 初始值 | enum 语义 | 文件引用计数(除SrInit外) |
|---|---|---|---|---|
| `SrMeshTopologyUpdateParams` | `struct sr_mesh_topology_update_params` | 全零 memset | — | ~6处读/写 |
| `SrSelfSrgBM` | `struct SR_MESH_SRG_BITMAP_T` | 全零 memset | — | ~5处读 |
| `SrSelfSrgBMMan` | `struct SR_MESH_SRG_BITMAP_T` | 全零 memset | — | ~4处读 |
| `SrSelfSrgBMMode` | `UINT_8` | **0** | `ENUM_SR_SELF_BM_AUTO` | ~4处读/写 |
| `SrMeshTopoLock` | `UINT_8` | **0** | `ENUM_SR_TOPO_LOCK_AUTO` | ~8处读/写 |
| `SrMeshUlMode` | `UINT_8` | **0** | — | ~3处读/写 |

**注意：** 同 `#ifdef` 块内还有 `StaModeRptUnLock`（`rtmp.h:7645`）**未被 SrInit 初始化**，仅在 `sr_cmd.c:6356` 由 `SrSetMeshRemoteStaModeRpt` 延迟赋值。

---

### 入口3: os_zero_mem 展开 — 终点在 memset

**声明：** `common/mt_os_util.h:39-42`
```c
VOID os_zero_mem(VOID *ptr, ULONG length);
```

**实现：** `os/linux/rt_linux.c:3153-3158`
```c
VOID os_zero_mem(PVOID ptr, ULONG length)
{
    memset(ptr, 0, length);
}
```

**边界：** Linux 内核标准库 `memset` — 不可再追溯的闭源/内核符号边界。

**被清零的结构体定义：**

1. `struct sr_mesh_topology_update_params`（`rtmp.h:6390-6398`）：
```c
struct GNU_PACKED sr_mesh_topology_update_params {
    struct sr_mesh_topology_params topo_params;  /* 嵌入式子结构 */
    BOOLEAN skip_scan;
    BOOLEAN scan_fail;
    BOOLEAN scan_start;
    UINT_8  scan_count;
    INT_8   scan_rssi;
    struct wifi_dev *wdev;
};
```

2. `struct sr_mesh_topology_params`（`rtmp.h:6379-6388`）：
```c
struct GNU_PACKED sr_mesh_topology_params {
    UINT_8 map_dev_count;
    UINT_8 map_dev_sr_support_mode;
    UINT_8 self_role;
    UINT_8 map_remote_al_mac[MAC_ADDR_LEN];
    UINT_8 map_remote_fh_bssid[MAC_ADDR_LEN];
    UINT_8 map_remote_bh_mac[MAC_ADDR_LEN];
    UCHAR  ssid_len;
    UCHAR  ssid[MAX_LEN_OF_SSID + 1];
};
```

3. `struct SR_MESH_SRG_BITMAP_T`（`rtmp.h:6371-6376`）：
```c
struct SR_MESH_SRG_BITMAP_T {
    UINT_32 u4Color_31_0;
    UINT_32 u4Color_63_32;
    UINT_32 u4pBssid_31_0;
    UINT_32 u4pBssid_63_32;
};
```

---

### 入口4: 调用者 mt_wifi_init — rtmp_init_inf.c:406-619

**调用点：** `rtmp_init_inf.c:504-506`
```c
#ifdef CFG_SUPPORT_FALCON_SR
        SrInit(pAd);
#endif /* CFG_SUPPORT_FALCON_SR */
```

**返回值处理：** [错误] **完全丢弃。** `SrInit` 的 `NDIS_STATUS` 返回值未赋值给任何变量，也未进行任何错误检查。

**函数签名：**
```c
int mt_wifi_init(VOID *pAdSrc, RTMP_STRING *pDefaultMac, RTMP_STRING *pHostName)
```

**调用顺序（精简）：**
```
行 422:  if (!pAd) return FALSE;          ← pAd NULL 检查
行 444:  cap = hc_get_chip_cap(pAd->hdev_ctrl);
行 452:  rtmp_sys_init() → 失败 goto err2
行 455:  hw_start() → 失败 goto err2
行 464:  MlmeInit() → 失败 goto err3
行 472:  tr_ctl_init();
行 504:  SrInit(pAd);                       ← 返回值不检查
行 611:  return TRUE;

err3: (612) MlmeHalt(pAd);
err2: (614) rtmp_sys_exit(pAd);
      (616) RTMP_SET_FLAG(pAd, fRTMP_ADAPTER_INIT_FAIL);
      (617) return FALSE;
```

**错误路径分析：**
- `SrInit` 所处位置在所有可能跳转 error label 的检查点之后
- 如果 `SrInit` 返回错误（虽然目前仅 pAd==NULL 时会出错，但该条件在行 422 已被拦截），不会触发 `err3`/`err2` 的任何清理
- 但该问题在实际运行中不显现（pAd==NULL 已被调用者拦截）

---

### 入口5: mt_wifi_open — rt_main_dev.c:259-381

**调用点：** `rt_main_dev.c:328`
```c
if (mt_wifi_init(pAd, mac, hostname) == FALSE)
    goto err;
```
返回值检查方式：与 `FALSE` 比较。失败时 `err:` 返回 `-1`。

**通过 ndo_open 注册到内核：** `rt_linux.c:1880`
```c
pNetDevOps->ndo_open = pDevOpHook->open;
```
`pDevOpHook` 类型为 `RTMP_OS_NETDEV_OP_HOOK`（`rtmp_os.h:74`），
AP 模式下 `.open = ap_inf_open`（`ap/ap_data.c:5382`）。

**AP 接口打开链：** `ap_inf_open`（`ap/ap.c:9391`）→ `wifi_sys_open`（`ap/ap.c:9430`）→ `mt_wifi_open`

**边界：** Linux 内核 `net_device_ops.ndo_open` 回调 — 不可再追溯的内核框架边界。

---

### 入口6: AdapterBlockAllocateMemory — rt_linux.c:2114-2123

`SrInit` 的零化行为是否必要？检查适配器内存分配方式：

```c
NDIS_STATUS AdapterBlockAllocateMemory(VOID *handle, VOID **ppAd, UINT32 SizeOfpAd)
{
    *ppAd = (PVOID) vmalloc(SizeOfpAd);
    if (*ppAd) {
        os_zero_mem(*ppAd, SizeOfpAd);          /* 立即全结构体清零 */
        return NDIS_STATUS_SUCCESS;
    } else
        return NDIS_STATUS_FAILURE;
}
```

**结论：** 适配器是用 `vmalloc` 分配后立即 `memset` 清零的，所以 `SrInit` 的零化操作 **在适配器首次初始化时是冗余的**，但提供防御性安全——防止在其他调用路径上适配器复用/热重启时残留数据。`StaModeRptUnLock` 也会因适配器全局清零而初始为 0，尽管 `SrInit` 未显式初始化它。

---

### 条件编译宏出现位置

| 宏 | 文件：行号 | 用途 |
|---|---|---|
| `CFG_SUPPORT_FALCON_SR` | `sr_cmd.h:24` | 控制整个 sr_cmd.h 头文件内容 |
| `CFG_SUPPORT_FALCON_SR` | `rt_config.h:400` | 控制 `#include "sr_cmd.h"` |
| `CFG_SUPPORT_FALCON_SR` | `rtmp_init_inf.c:504` | 控制 `SrInit()` 的调用 |
| `CFG_SUPPORT_FALCON_SR` | `rtmp.h:6369` | 控制 SR 结构体定义 |
| `CFG_SUPPORT_FALCON_SR` | `rtmp.h:7638` | 控制 `_RTMP_ADAPTER` 中 SR 字段 |
| `CFG_SUPPORT_FALCON_SR` | `Makefile:44` | 无条件加入 CFLAGS（通过 OpenWrt Kconfig 实际控制） |
| `CONFIG_AP_SUPPORT` | `rt_config.h:401` | 在 CFG_SUPPORT_FALCON_SR 内二次控制 sr_cmd.h 包含 |
| `BELLWETHER` / `MT7990` / `MT7992` / `MT7993` | `sr_cmd.c:35` | 控制 IS_SR_V1/V2 及相关宏定义 |
| `CONFIG_AP_SUPPORT` | `rtmp_init_inf.c:428` | 控制 wdev 赋值的 AP 分支 |
| `CONFIG_STA_SUPPORT` | `rtmp_init_inf.c:433` | 控制 wdev 赋值的 STA 分支 |
| `CFG_SUPPORT_FALCON_SR` | `sr_cmd.c:36` | 控制 sr_cmd.c 中约 250 行 SR V1/V2 差异宏定义 |

**当前配置状态：**
```
CONFIG_MTK_WIFI7_CFG_SUPPORT_FALCON_SR=y   → CFG_SUPPORT_FALCON_SR 已定义
CONFIG_MTK_WIFI7_BELLWETHER=n              → sr_cmd.c:35 条件不满足（但 sr_cmd.h 仍有条件）
```

---

### EXPORT_SYMBOL 检查

**`SrInit` 无 `EXPORT_SYMBOL`** — 仅在模块内部使用，不导出到其他内核模块。

---

### 锁操作行号

（`SrInit` 内部无锁操作。调用链中出现的锁操作需独立分析。）

---

### 内存操作行号

| 文件：行号 | 操作 | 用途 |
|---|---|---|
| `sr_cmd.c:168` | `os_zero_mem` → `memset` | 清零 `SrMeshTopologyUpdateParams` |
| `sr_cmd.c:169` | `os_zero_mem` → `memset` | 清零 `SrSelfSrgBM` |
| `sr_cmd.c:170` | `os_zero_mem` → `memset` | 清零 `SrSelfSrgBMMan` |
| `rt_linux.c:2119` | `os_zero_mem` → `memset` | 适配器分配时全局清零 |

---

### 循环行号

（`SrInit` 内部无循环。）

---

### 函数指针/ops 调用

| ops 名称 | 赋值位置（文件：行号） | 调用位置 | 备注 |
|---|---|---|---|
| `net_device_ops.ndo_open` | `rt_linux.c:1880` | Linux 内核网络框架 | 注册 `pDevOpHook->open` |
| `RTMP_OS_NETDEV_OP_HOOK.open` | `ap/ap_data.c:5382` = `ap_inf_open` | 通过 ndo_open 间接 | AP 模式接口打开 |

---

### 区间 [1-1600] 汇总

（粗略统计，跨越 sr_cmd.c、rt_config.h、mt_os_util.h、rt_os_util.h、rt_linux.c、rtmp_init_inf.c、sr_cmd.h、rtmp.h、rt_main_dev.c、rtmp_os.h、ap/ap.c）

**条件编译宏出现位置（已见于上表）：** 11 处

**新发现函数名：**
- `SrInit`（sr_cmd.c:163）
- `os_zero_mem`（rt_linux.c:3153）
- `mt_wifi_init`（rtmp_init_inf.c:406）
- `mt_wifi_open`（rt_main_dev.c:259）
- `virtual_if_init_handler`（rt_main_dev.c:498）
- `ap_inf_open`（ap/ap.c:9391）
- `wifi_sys_open`（ap/ap.c:9430）
- `AdapterBlockAllocateMemory`（rt_linux.c:2114）
- `MlmeInit`、`hw_start`、`rtmp_sys_init`（同在 mt_wifi_init 中）
- `MlmeHalt`、`rtmp_sys_exit`（error label 清理路径）

**函数指针/ops 调用：** 2 处（ndo_open、RTMP_OS_NETDEV_OP_HOOK.open）

**锁操作行号：** 本追踪链未深入的内层函数可能有锁操作，暂未计入。

**内存操作行号：** 4 处（SrInit 内 3 次 os_zero_mem + 适配器分配 1 次全局清零）

**循环行号：** 无

---

## 最后汇总

### 1. 调用链总条数

**1 条完整调用链**（含 1 个备选入口）：

```
Kernel ndo_open → ap_inf_open → wifi_sys_open → mt_wifi_open
                                                      ↓
                                    mt_wifi_init → SrInit → os_zero_mem → memset
```

备选：`virtual_if_init_handler → mt_wifi_open`（首次虚拟接口初始化时）

### 2. 涉及文件清单

| 文件 | 行数范围 | 用途 |
|---|---|---|
| `hw_ctrl/sr_cmd.c` | 163-176 | SrInit 函数实现 |
| `include/sr_cmd.h` | 24, 48 | 函数声明、条件编译保护 |
| `include/common/mt_os_util.h` | 39-42 | os_zero_mem 声明 |
| `os/linux/rt_linux.c` | 2116-2119, 3153-3158 | 适配器分配 + os_zero_mem 实现 |
| `common/rtmp_init_inf.c` | 406-619 | mt_wifi_init 调用 SrInit |
| `include/rt_config.h` | 400-404 | sr_cmd.h 的条件包含 |
| `include/rtmp.h` | 6371-6398, 7638-7646 | SR 结构体定义 + 适配器字段 |
| `os/linux/rt_main_dev.c` | 259-381, 498-533 | mt_wifi_open + virtual_if_init_handler |
| `include/rtmp_os.h` | 74-91 | RTMP_OS_NETDEV_OP_HOOK 定义 |
| `include/os/rt_linux.h` | 170, 284-286 | NDIS_STATUS 类型和常量 |
| `ap/ap.c` | 9391-9440 | ap_inf_open |
| `ap/ap_data.c` | 5382 | netdev hook 注册 |
| `Makefile` | 44 | CFG_SUPPORT_FALCON_SR 加入 CFLAGS |
| `.config` | 5790 | CONFIG_MTK_WIFI7_CFG_SUPPORT_FALCON_SR=y |

### 3. 有条件声明无定义的函数名

无。`SrInit` 本身有定义；`os_zero_mem` 在 `rt_linux.c` 有实现；链中所有被调用函数均有实现。

### 4. 条件编译宏出现位置汇总

共 **11 处**（详见上方表格），主要集中在：
- `CFG_SUPPORT_FALCON_SR`：6 处（控制 SR 模块整体编译）
- `CONFIG_AP_SUPPORT`：3 处（控制 AP 相关路径）
- 平台宏（`BELLWETHER/MT7990/MT7992/MT7993`）：1 处多选
- `CONFIG_STA_SUPPORT`：1 处

### 5. 所有函数指针注册位置和调用位置

| 注册位置 | 调用位置 | 说明 |
|---|---|---|
| `ap/ap_data.c:5382` `.open = ap_inf_open` | `rt_linux.c:1880` `pNetDevOps->ndo_open = pDevOpHook->open` | AP 模式接口打开 |
| `rt_linux.c:1880` `ndo_open = pDevOpHook->open` | Linux 内核网络框架 | 内核在 `dev_open()` 时调用 |

**`SrInit` 本身不是函数指针**，它是直接函数调用。

### 6. 所有返回值没被检查的地方

| 文件：行号 | 调用 | 返回值类型 | 处理方式 |
|---|---|---|---|
| **`rtmp_init_inf.c:505`** | **`SrInit(pAd)`** | **`NDIS_STATUS`** | **[错误] 完全丢弃，未赋值、未检查** |
| 但该处 `pAd` 已由行 422 验证非 NULL，实际上 SrInit 不会返回错误 | | | |

### 7. 所有错误被静默消耗的地方

| 文件：行号 | 调用 | 错误条件 | 处理方式 |
|---|---|---|---|
| `rtmp_init_inf.c:505` | `SrInit(pAd)` | `pAd == NULL` → `NDIS_STATUS_INVALID_DATA` | **静默丢弃**，但该路径已被调用者行 422 拦截 |
| `rtmp_init_inf.c:495-497` | `bf_init(pAd)` | 非 NDIS_STATUS_SUCCESS | **仅打日志，不终止初始化**（同文件邻近行，为上下文参考） |

### 8. 当前调用链涉及的其他模块名称

| 模块 | 涉及方式 |
|---|---|
| **Linux 内核网络框架**（`net_device_ops`） | 通过 `ndo_open` 回调进入驱动 |
| **系统初始化**（`rtmp_sys_init`、`rtmp_sys_exit`） | mt_wifi_init 中包含的适配器系统初始化 |
| **硬件初始化**（`hw_start`） | mt_wifi_init 中调用的硬件启动函数 |
| **MLME 初始化**（`MlmeInit`、`MlmeHalt`） | mt_wifi_init 中的 MAC 层管理实体初始化 |
| **HDEVCTRL**（`hc_get_chip_cap`、`hc_get_hw_band_idx`） | 硬件设备控制抽象 |
| **网络接口管理**（`virtual_if_init_handler`） | 虚拟接口生命周期管理 |
| **IWLWIFI CFG80211**（`RTMP_DRIVER_CFG80211_REGISTER`） | 通过 cfg80211 与内核无线子系统接口 |

---

### 最终结论

1. **`SrInit` 是一个纯粹的初始化函数**，功能是将 SR（Spatial Reuse，空间复用）模块的 6 个适配器字段清零，并设置 3 个枚举控制字段为默认值（AUTO 模式）。

2. **返回值当前不会被触发**：唯一的错误路径（`pAd == NULL`）在调用者 `mt_wifi_init` 行 422 已被拦截，因此始终返回 `NDIS_STATUS_SUCCESS`。

3. **零化是防御性的**：适配器在分配时已全局清零（`AdapterBlockAllocateMemory`→`vmalloc`+`memset`），但 `SrInit` 的独立清零提供了对适配器状态复用/热重启场景的保护。

4. **`StaModeRptUnLock` 未被 SrInit 初始化**是设计上的轻微不一致，同属 `CFG_SUPPORT_FALCON_SR` 块但只有它被遗漏。不过由于适配器全局清零，实际运行时其初始值也为 0。

5. **唯一的返回值处理缺陷**在 `rtmp_init_inf.c:505` — 虽然当前不会触发，但从代码健壮性角度，该返回值应当被检查并处理（即使只是打一条调试日志）。
