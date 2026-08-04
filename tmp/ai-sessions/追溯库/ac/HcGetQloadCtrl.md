# 外部函数 `HcGetQloadCtrl` 追溯报告

> 追溯日期：2026-07-13
> 目标文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_qload.c`
> 定义文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hdev_ctrl.c`
> 声明文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/include/hdev_ctrl.h`

---

## Step 1 — 搜索全仓库定义

```
grep -rn "^QLOAD_CTRL \*HcGetQloadCtrl\(" package/mtk/drivers/
```

**结果：** 无匹配（函数签名与搜索模式不完全一致，因为宏名展开后为 `QLOAD_CTRL`）。

放宽搜索后实际定义位置：

- 定义：`package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hdev_ctrl.c:1274`
- 对称定义：`package/mtk/drivers/mt_hwifi/src/mt_wifi/hw_ctrl/hdev_ctrl.c:1274`
- 声明：`package/mtk/drivers/mt_wifi7/src/mt_wifi/include/hdev_ctrl.h:197`

---

## Step 2 — 宏定义展开

```
grep -rn "#define HcGetQloadCtrl" package/mtk/
```

**结果：无。** `HcGetQloadCtrl` 是直接的函数名，不是宏别名。

不过有两个宏在 `rtmp.h` 中通过 `HcGetQloadCtrl` 获得核心字段：

```c
// package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h:5463-5464
#ifdef QLOAD_FUNC_BUSY_TIME_ALARM
#define QLOAD_DOES_ALARM_OCCUR(pAd)  (HcGetQloadCtrl(pAd)->FlgQloadAlarmIsSuspended == TRUE)
#define QLOAD_ALARM_EVER_OCCUR(pAd)  (HcGetQloadCtrl(pAd)->QloadAlarmNumber > 0)
```

---

## Step 3 — 打开定义文件，读实现体，贴源码

### 声明（`hdev_ctrl.h:197`）

```c
struct _QLOAD_CTRL *HcGetQloadCtrl(struct _RTMP_ADAPTER *pAd);
```

前后上下文（`hdev_ctrl.h:195-202`）：

```c
struct _QLOAD_CTRL *HcGetQloadCtrlByRf(struct _RTMP_ADAPTER *pAd, UINT32 RfIC);
VOID *hc_get_qload_by_wdev(struct wifi_dev *wdev);
struct _QLOAD_CTRL *HcGetQloadCtrl(struct _RTMP_ADAPTER *pAd);
struct _AUTO_CH_CTRL *HcGetAutoChCtrl(struct _RTMP_ADAPTER *pAd);
```

无类型定义宏别名——声明中使用 `struct _QLOAD_CTRL *`，定义中使用 `QLOAD_CTRL *`。

### 定义（`hdev_ctrl.c:1234-1281`）

```c
#ifdef CONFIG_AP_SUPPORT
#ifdef AP_QLOAD_SUPPORT
/*
*
*/
QLOAD_CTRL *HcGetQloadCtrlByRf(RTMP_ADAPTER *pAd, UINT32 RfIC)
{
    struct hdev_ctrl *ctrl = pAd->hdev_ctrl;
    HD_RESOURCE_CFG *pHwResource = &ctrl->HwResourceCfg;

    if (pHwResource->PhyCtrl.rf_band_cap & RfIC)
        return &pHwResource->PhyCtrl.QloadCtrl;

    return 0;
}

/*
*
*/
QLOAD_CTRL *HcGetQloadCtrl(RTMP_ADAPTER *pAd)
{
    struct hdev_ctrl *ctrl = pAd->hdev_ctrl;
    HD_RESOURCE_CFG *pHwResource = &ctrl->HwResourceCfg;

    return &pHwResource->PhyCtrl.QloadCtrl;
}
#endif /*AP_QLOAD_SUPPORT*/
```

**关键行为分析：**

| 特性 | `HcGetQloadCtrl` | `HcGetQloadCtrlByRf`（对比） |
|------|-------------------|------------------------------|
| 返回值 | **永远非 NULL** | 可能返回 NULL（`return 0`） |
| Null 检查 | **不做** | 调用方需要检查 |
| 条件编译守卫 | `CONFIG_AP_SUPPORT && AP_QLOAD_SUPPORT` | 同左 |
| 间接层级 | `pAd->hdev_ctrl->HwResourceCfg.PhyCtrl.QloadCtrl` | 同左，增加 rf_band_cap 检查 |

**`HcGetQloadCtrl` 不返回 NULL 的原因：** 它只是从 `pAd` 的成员链取出结构体地址，不涉及条件判断或动态分配检查。只要 `pAd` 非空且 `hdev_ctrl` 已初始化，该指针就一定有效。

---

## Step 4 — 追溯 Include 链，确认是否经过 `rt_drv.h`

```
ap_qload.c → `#include "rt_config.h"` → ... → `#include "hdev_ctrl.h"`
```

完整链：

```
ap_qload.c:29    #include "rt_config.h"
rt_config.h:351  #include "hdev_ctrl.h"
```

从 `rt_config.h` 的 include 列表（行 34–458）看，**没有** `#include "rt_drv.h"`。

`rt_drv.h` 不包含在这条路径中。`hdev_ctrl.h` 是直接从 `rt_config.h` 行 351 引入的。

---

## Step 5 — `ap_qload.c` 中所有调用点行号

共 **14 处**直接调用（HcGetQloadCtrl）+ 1 处调用 `HcGetQloadCtrlByRf`（对比用）。

| 行号 | 调用语句（变量定义） | 所在函数 |
|------|----------------------|----------|
| 117  | `QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);` | `QBSS_LoadAlarm()` |
| 253  | `QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);` | `QBSS_LoadAlarmBusyTimeThresholdReset()` |
| 290  | `pQloadCtrl = (struct _QLOAD_CTRL *) HcGetQloadCtrlByRf(pAd, ...);` *对比* | `QBSS_LoadInit()` |
| 345  | `QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);` | `QBSS_LoadAlarmReset()` |
| 374  | `QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);` | `QBSS_LoadAlarmResume()` |
| 399  | `QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);` | `QBSS_LoadAlarmSuspend()` |
| 423  | `QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);` | `QBSS_LoadBusyTimeGet()` |
| 452  | `QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);` | `QBSS_LoadIsAlarmIssued()` |
| 483  | `QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);` | `QBSS_LoadIsBusyTimeAccepted()` |
| 528  | `QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);` | `QBSS_LoadElementAppend_HSTEST()` |
| 603  | `QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);` | `update_ap_qload_to_bcn()` |
| 662  | `QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);` | `QBSS_LoadUpdate()` |
| 939  | `QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);` | `Show_QoSLoad_Proc()` |
| 1018 | `QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);` | `Set_QloadAlarmTimeThreshold_Proc()` |
| 1046 | `QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);` | `Set_QloadAlarmNumThreshold_Proc()` |

### 其他文件的调用点（补充）

| 文件 | 行号 | 语句 |
|------|------|------|
| `feature/oce/oce.c` | 806 | `QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);` |
| `os/linux/cfg80211/cfg80211drv.c` | 3010 | `QLOAD_CTRL *pQloadCtrl = HcGetQloadCtrl(pAd);` (在 `#ifdef AP_QLOAD_SUPPORT` 内) |

---

## Step 6 — 每个调用点的返回值检查情况

| 行号 | 有 NULL 检查？ | 细节 |
|------|---------------|------|
| 117  | **否** | 直接解引用 `pQloadCtrl->QloadAlarmNumber++` 等 |
| 253  | **否** | 直接解引用 `pQloadCtrl->QloadBusyTimeThreshold` |
| 290  | **是** (HcGetQloadCtrlByRf) | `if (!pQloadCtrl) continue;` — 因为 `HcGetQloadCtrlByRf` 可能返回 NULL |
| 345  | **否** | 直接解引用 |
| 374  | **否** | 直接解引用 |
| 399  | **否** | 直接解引用 |
| 423  | **否** | 直接解引用，但访问前检查 `QloadChanUtilBeaconCnt == 0` |
| 452  | **否** | 直接解引用 |
| 483  | **否** | 直接解引用 |
| 528  | **否** | 直接解引用 |
| 603  | **否** | 直接解引用 |
| 662  | **否** — 但行 683 有冗余检查 | `if (!pQloadCtrl) return;` — **这段代码不可达**，因为 `HcGetQloadCtrl` 永不返回 NULL |
| 939  | **否** | 直接解引用 |
| 1018 | **否** | 直接解引用 |
| 1046 | **否** | 直接解引用 |

---

## 结论

### 函数签名

| 属性 | 值 |
|------|-----|
| 函数名 | `HcGetQloadCtrl` |
| 原型 | `QLOAD_CTRL *HcGetQloadCtrl(RTMP_ADAPTER *pAd)` |
| 声明头 | `include/hdev_ctrl.h:197` |
| 定义文件 | `hw_ctrl/hdev_ctrl.c:1274` |
| 条件编译 | `#ifdef CONFIG_AP_SUPPORT` + `#ifdef AP_QLOAD_SUPPORT` |
| 宏替代 | 无，直接函数 |

### 返回值语义

**永不返回 NULL。** 实现体仅做 `pAd->hdev_ctrl->HwResourceCfg.PhyCtrl.QloadCtrl` 的成员链寻址，不含条件分支或动态分配。其合法性完全依赖于调用前 `pAd` 和 `pAd->hdev_ctrl` 已正确初始化。

### 设计反差（与 `HcGetQloadCtrlByRf` 对比）

| | `HcGetQloadCtrl` | `HcGetQloadCtrlByRf` |
|---|---|---|
| 可返回 NULL | 否 | 是（`return 0`） |
| 调用方做 NULL 检查 | 从不 | 必须做（行 291 有 `if (!pQloadCtrl) continue;`） |

### 调用点总结

- `ap_qload.c` 内 **14 处直接调用**，全部在 `#ifdef AP_QLOAD_SUPPORT` / `QLOAD_FUNC_BUSY_TIME_ALARM` 区域内
- 所有调用点中：
  - 13 处**不做 NULL 检查**（符合设计，因为函数保证不返回 NULL）
  - 1 处（行 683）有冗余的 `if (!pQloadCtrl) return;`，该行永远不可达
- `rtmp.h` 中还有 2 个宏（`QLOAD_DOES_ALARM_OCCUR`、`QLOAD_ALARM_EVER_OCCUR`）间接调用它
- 外部还有 2 个调用文件：`oce.c` 和 `cfg80211drv.c`

### Include 链

**`rt_drv.h` 不在这条路径上。** 链为：

```
ap_qload.c → rt_config.h (line 351) → hdev_ctrl.h
```

### 潜在风险

1. **`hdev_ctrl` 空指针**：若 `pAd->hdev_ctrl` 未初始化或为 NULL，行 1276 `ctrl = pAd->hdev_ctrl` 将导致解引用崩溃。所有调用点均不做此预检查，完全依赖软件初始化时序。
2. **条件编译覆盖**：若 `CONFIG_AP_SUPPORT` 或 `AP_QLOAD_SUPPORT` 未定义，整个函数体和所有调用点一起消失（被 `#ifdef` 消除），不会产生链接错误。
