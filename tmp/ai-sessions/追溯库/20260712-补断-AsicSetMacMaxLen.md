# 追溯报告：AsicSetMacMaxLen 函数体

**日期**: 2026-07-12
**入口文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/cmm_asic.c`
**入口行号**: 第 898 行
**阶段**: 最终报告

---

## 1. 函数体逐行分析

### 1.1 `AsicSetMacMaxLen`（cmm_asic.c:898-911）

```c
INT AsicSetMacMaxLen(RTMP_ADAPTER *pAd)          // 898: 函数定义，返回 INT
{
    struct _RTMP_ARCH_OP *arch_ops = hc_get_arch_ops(pAd->hdev_ctrl);  // 900: 获取 arch_ops 指针

    if (arch_ops->archSetMacMaxLen) {             // 902: 函数指针判空
        INT ret = 0;                              // 903: 声明局部 ret
        ret = arch_ops->archSetMacMaxLen(pAd);    // 905: 调用函数指针
        return ret;                               // 906: 返回函数指针结果
    }

    AsicNotSupportFunc(pAd, __func__);            // 909: 降级日志
    return FALSE;                                 // 910: 返回 FALSE
}
```

**路径分析**:
- **正常路径**（函数指针非空）：调用 `archSetMacMaxLen`，返回其返回值
- **异常/降级路径**（函数指针为空）：调用 `AsicNotSupportFunc` 打印日志，返回 `FALSE`
- 无锁、无内存分配、无循环
- 返回值 `INT` 没有被调用者检查（见下文调用链第 5 节）

---

## 2. `hc_get_arch_ops`（hdev_ctrl.c:2245-2250）

**实现**:
```c
inline struct _RTMP_ARCH_OP *hc_get_arch_ops(void *hdev_ctrl)
{
    struct hdev_ctrl *ctrl = hdev_ctrl;            // 2247: 类型转换
    return &ctrl->arch_ops;                        // 2249: 返回 arch_ops 成员地址
}
```

**说明**:
- `inline` 定义在 .c 文件（hdev_ctrl.c:2245），可能被编译器内联
- `struct hdev_ctrl` 的 `arch_ops` 是**嵌入成员**（非指针），定义在 `hdev_basic.h:169`
- 零开销：仅做指针类型转换 + 取成员地址

### `struct hdev_ctrl` 中 `arch_ops` 的位置（hdev_basic.h:164-180）

```c
struct hdev_ctrl {
    struct radio_dev rdev;               // 165
    CHANNEL_CTRL ChCtrl;                 // 166
    struct hif_ctrl hif;                 // 167
    struct _RTMP_CHIP_OP chip_ops;       // 168
    struct _RTMP_ARCH_OP arch_ops;       // 169  ← arch_ops 嵌入成员
    struct _RTMP_CHIP_DBG chip_dbg;      // 170
    struct mt_io_ops io_ops;             // 171
    struct mtk_hdev_ops *hdev_ops;       // 172
    struct _HD_RESOURCE_CFG HwResourceCfg; // 173
    VOID *mcu_ctrl;                      // 174
    VOID *cookie;                        // 175
    VOID *priv;                          // 176
};
```

---

## 3. `struct _RTMP_ARCH_OP` 结构体（cmm_asic.h:465-693）

`archSetMacMaxLen` 在第 554 行：
```c
INT (*archSetMacMaxLen)(struct _RTMP_ADAPTER *pAd);  // 554
```

该结构体总计约 230 个函数指针成员。`archSetMacMaxLen` 是其中之一，签名：
- **参数**: `struct _RTMP_ADAPTER *pAd`
- **返回值**: `INT`
- **语义**: 设置 MAC 最大长度（MaxMacLen）

---

## 4. `AsicNotSupportFunc`（cmm_asic.c:45-58）

```c
VOID AsicNotSupportFunc(RTMP_ADAPTER *pAd, const RTMP_STRING *caller)
{
    RTMP_STRING *str;                     // 47
    UINT32 hif_type = GET_HIF_TYPE(pAd);  // 48: 获取 HIF 类型

    if (hif_type <= HIF_MAX)              // 50
        str = hif_2_str[hif_type];        // 51
    else
        str = hif_2_str[HIF_MAX];         // 53

    MTWF_DBG(NULL, DBG_CAT_HW, CATHW_MAC, DBG_LVL_INFO,
        "%s(): NotSupportedFunc for this arch(%s)!\n",
        caller, str);                     // 55-58: 打日志
}
```

**说明**:
- 仅打印调试日志，不返回错误码（`VOID`）
- 日志类别: `DBG_CAT_HW`/`CATHW_MAC`, 等级 `DBG_LVL_INFO`
- 仅在调试启用时输出，生产环境静默消耗

---

## 5. `archSetMacMaxLen` 函数指针的注册（赋值位置）

### mt7990.c:12514
```c
arch_ops->archSetMacMaxLen = NULL;
```
- **无条件**（无 `#ifdef` 包裹）
- 位于 `mt7990_ops_register` 或类似初始化函数中

### mt7992.c:13415
```c
arch_ops->archSetMacMaxLen = NULL;
```
- **无条件**
- 位于 `mt7992_ops_register` 或类似初始化函数中

**结论**: 两个芯片实现都将 `archSetMacMaxLen` 设为 `NULL`。**无任何实现被赋值**。这意味着运行时永远走 `AsicNotSupportFunc` 降级路径。

---

## 6. 调用链（正向追溯）

```
WfMacInit(hw_init.c:52)
  └→ mac_init(hw_init.c:35)          [static 函数]
       └→ AsicSetMacMaxLen(pAd)      (hw_init.c:47)
            ├→ hc_get_arch_ops()     (hdev_ctrl.c:2245)
            ├→ [archSetMacMaxLen]    → NULL，不执行
            └→ AsicNotSupportFunc()  (cmm_asic.c:45)
                 └→ MTWF_DBG(...)    [调试日志，生产环境消耗]
```

### WfMacInit 的被调用者：
- `rtmp_init.c:278` — `ret = WfMacInit(pAd);`
- `hwifi_main.c:421` — `ret = WfMacInit(ad);`

### WfMacInit 内调用顺序（关键）：
```
WfMacInit (hw_init.c:52)
  ├─ AsicDMASchedulerInit          (line 64, #ifdef DMA_SCH_SUPPORT)
  ├─ mac_init()                     (line 66)
  │   ├─ AsicMacInit               (line 42-43, 通过 chip_ops 函数指针)
  │   ├─ AsicAutoFallbackInit      (line 46)
  │   └─ AsicSetMacMaxLen          (line 47)  ← 追溯目标
  ├─ asic_init_wtbl                (line 67)
  ├─ AsicRxHeaderTransCtl          (line 68-72, #ifdef HDR_TRANS_RX_SUPPORT)
  └─ ...
```

### WfMacInit 的返回值：

`mac_init` 的返回值固定为 `TRUE`（恒成功），`WfMacInit` 的返回值固定为 `NDIS_STATUS_SUCCESS`。
但 `AsicSetMacMaxLen` 的返回值在 `mac_init` 内**没有被检查**——语句是：
```c
AsicSetMacMaxLen(pAd);    // hw_init.c:47，返回值被丢弃
```
这是**返回值未被检查**的情况。

---

## 7. 条件编译

| 宏 | 文件位置 | 涉及内容 |
|---|---|---|
| `#ifdef DMA_SCH_SUPPORT` | hw_init.c:63 | AsicDMASchedulerInit 调用 |
| `#ifdef HDR_TRANS_RX_SUPPORT` | hw_init.c:68 | AsicRxHeaderTransCtl 调用 |
| `#ifdef MT_MAC` | cmm_asic.c:63,77,91... | 包在 cmm_asic.c 前面多个 Asic* 函数外 |
| `#ifdef COMPOS_WIN` / `COMPOS_TESTMODE_WIN` | cmm_asic.c:29-39 | 平台头文件选择 |

`AsicSetMacMaxLen` 函数体本身在 `#ifdef` 之外，无条件编译。

---

## 8. 错误/异常处理汇总

| 位置 | 问题类型 | 描述 |
|---|---|---|
| hw_init.c:47 | **返回值被丢弃** | `AsicSetMacMaxLen(pAd)` 的 `INT` 返回值未被检查 |
| cmm_asic.c:909-910 | **错误被静默消耗** | `archSetMacMaxLen` 为 NULL 时仅打调试日志，返回 `FALSE`；调用者无视返回值 |
| AsicNotSupportFunc | **错误被静默消耗** | `VOID` 函数，仅写调试日志，无错误上报机制 |

---

## 9. 涉及的文件清单

| 文件路径 | 作用 |
|---|---|
| `.../hw_ctrl/cmm_asic.c` | 函数 `AsicSetMacMaxLen` 和 `AsicNotSupportFunc` 实现 |
| `.../hw_ctrl/hw_init.c` | `mac_init` 和 `WfMacInit`，调用 `AsicSetMacMaxLen` |
| `.../hw_ctrl/hdev_ctrl.c` | `hc_get_arch_ops` 实现 |
| `.../include/hw_ctrl/cmm_asic.h` | `_RTMP_ARCH_OP` 结构体定义，`archSetMacMaxLen` 成员声明 |
| `.../include/hw_ctrl/hdev/hdev_basic.h` | `struct hdev_ctrl` 定义，含 `arch_ops` 成员 |
| `.../include/hdev_ctrl.h` | `hc_get_arch_ops` 声明 |
| `.../chip/mt7990/mt7990.c` | `archSetMacMaxLen = NULL` 注册 |
| `.../chip/mt7992/mt7992.c` | `archSetMacMaxLen = NULL` 注册 |
| `.../include/hw_ctrl/hw_init.h` | `WfMacInit` 外部声明 |
| `.../common/rtmp_init.c` | `WfMacInit` 的调用者之一 |
| `.../hw_ctrl/hwifi_main.c` | `WfMacInit` 的调用者之二 |

---

## 10. 汇总（第 1 次报告）

| 项目 | 值 |
|---|---|
| 调用链总条数 | 1 条（WfMacInit → mac_init → AsicSetMacMaxLen） |
| 涉及文件数 | 11 个 |
| 有条件声明无定义的函数 | 无（`archSetMacMaxLen` 有声明有定义，但定义为 NULL） |
| 条件编译宏出现位置 | DMA_SCH_SUPPORT, HDR_TRANS_RX_SUPPORT, MT_MAC, COMPOS_WIN, COMPOS_TESTMODE_WIN |
| 函数指针注册位置 | mt7990.c:12514, mt7992.c:13415（均为 NULL） |
| 函数指针调用位置 | cmm_asic.c:905 |
| 返回值未被检查 | hw_init.c:47（AsicSetMacMaxLen 返回值被丢弃） |
| 错误被静默消耗 | AsicNotSupportFunc 仅打调试日志，调用者不检查返回值 |
| 涉及其他模块 | mt7990 芯片模块, mt7992 芯片模块 |

### 关键发现

1. **`archSetMacMaxLen` 在所有支持的芯片中均为 NULL**：代码库中只有 `mt7990.c` 和 `mt7992.c` 两个芯片实现文件，均在芯片 OPS 注册函数中无条件赋值 `archSetMacMaxLen = NULL`。无任何芯片提供真实实现。`mt_hwifi` 驱动树中情况完全相同。

2. **`AsicSetMacMaxLen` 永远走降级路径**：运行时函数指针始终为 NULL，调用 `AsicNotSupportFunc` 打印一行调试日志后返回 `FALSE`。

3. **返回值被丢弃链**：
   - `AsicSetMacMaxLen` 的返回值在 `mac_init`（hw_init.c:47）中**未被检查**
   - `mac_init` 固定返回 `TRUE`，其返回值在 `WfMacInit`（hw_init.c:66）中**被丢弃**
   - `WfMacInit` 固定返回 `NDIS_STATUS_SUCCESS`，其返回值在两个调用处 `rtmp_init.c:278` 和 `hwifi_main.c:421` **被检查**——但由于恒为成功，检查无实际效果

4. **错误静默消耗**：`AsicNotSupportFunc` 仅通过 `MTWF_DBG` 打印调试级别日志。在生产构建中（DBG_LVL_INFO 级别被编译排除时），该调用完全无副作用。

5. **无 `EXPORT_SYMBOL`**：`AsicSetMacMaxLen`、`AsicNotSupportFunc`、`WfMacInit` 均未导出为内核符号，属于模块内部使用。

6. **`mt_hwifi` 驱动树**：`package/mtk/drivers/mt_hwifi/` 是 `mt_wifi7` 的并行实现，同样只有 MT7990/MT7992 芯片，`archSetMacMaxLen` 同样赋值 NULL。

---

*追溯完成。无其他芯片文件存在，无需后续补充。*
