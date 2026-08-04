# Common/Mgmt 小文件

> 追溯日期：2026-07-11
> 来源路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/mgmt/`

---

## 1. `be_phy.c`（996 行）

**路径：** `common/mgmt/be_phy.c`

### 概要

PHY（物理层）操作和频率配置管理模块。核心职责：

- **PHY 操作初始化/退出**（`phy_oper_init` / `phy_oper_exit`）：初始化 wdev 的 TX/RX 流数、带宽，支持天线控制覆盖（ANTENNA_CONTROL_SUPPORT）。
- **带宽调整**（`phy_bw_adjust` / `phy_bw_adjust_eht` / `phy_ht_vht_bw_adjust`）：HT/VHT/EHT 带宽之间的转换和对等协商。
- **频率配置调整**（`phy_freq_adjust`）：根据原始信道、HT/VHT/EHT 带宽、区域法规能力、DFS ZeroWait 逻辑等计算出最终的 `freq_oper`（包括中心信道、扩展信道等）。
- **频率配置更新**（`phy_freq_update`）：将 `freq_oper` 写回 wdev 的 operate 层，触发 VHTOP/EHTOP Beacon 更新。
- **配置读取与加载**（`phy_freq_get_cfg` / `operate_loader_phy` / `operate_loader_prim_ch`）：从 wlan_config 读取频率配置，执行频率调整与更新，并处理 DFS CAC、radio 资源请求、多 wdev 同步、cfg80211 信道切换通知等。
- **operate 层 getter/setter**：`wlan_operate_get_bw`、`wlan_operate_set_prim_ch`、`wlan_operate_set_tx_stream` 等，提供 operate 层 PHY 参数的统一访问接口。
- **扫描辅助**（`wlan_operate_full_bw_scan` / `wlan_operate_scan`）：构造扫描用的 radio 资源请求。

### 关键函数清单

| 函数 | 简述 |
|---|---|
| `phy_oper_init` | PHY 操作对象初始化 |
| `phy_oper_exit` | PHY 操作对象清零 |
| `phy_bw_adjust` | HT/VHT 带宽调整 |
| `phy_bw_adjust_eht` | EHT 带宽协商调整 |
| `phy_ht_vht_bw_adjust` | 根据 bw 设置 ht_bw/vht_bw |
| `cal_cent_ch_ate` | ATE 测试模式下计算中心信道 |
| `phy_freq_adjust` | 频率配置全面调整（核心函数） |
| `phy_freq_update` | 频率配置写回 operate 层 |
| `phy_freq_get_cfg` | 从 wlan_config 读取频率配置 |
| `operate_loader_prim_ch` | 加载主信道到 HT 状态 |
| `operate_loader_phy` | PHY 整体配置加载（含 DFS/radio/同步） |
| `wlan_config_get_bw` | 从 config 层获取带宽 |
| `wlan_operate_get_bw/prim_ch/ch_band/...` | operate 层 getter 系列 |
| `wlan_operate_set_prim_ch/set_ch_band/set_phy/...` | operate 层 setter 系列 |
| `wlan_operate_full_bw_scan` | 全带宽扫描（按配置 BW 用 20/40/80 扫描） |
| `wlan_operate_scan` | 基础扫描（强制 BW_20） |

---

## 2. `mgmt_dev.c`（128 行）

**路径：** `common/mgmt/mgmt_dev.c`

### 概要

wifi_dev 查找辅助函数。根据 ioctl 接口类型和索引，或者直接根据索引，从适配器结构中定位对应的 `struct wifi_dev`。

### 关键函数

| 函数 | 简述 |
|---|---|
| `get_wdev_by_ioctl_idx_and_iftype` | 根据 ioctl 设备类型（INT_MAIN / INT_MBSSID / INT_APCLI / INT_WDS / INT_MSTA）和索引，加上相应的 `MIN_NET_DEVICE_FOR_*` 偏移量后调用 `get_wdev_by_idx` |
| `get_wdev_by_idx` | 核心查找函数：根据偏移量，依次从 APCLI → WDS → MBSSID → STA 的 wdev 数组中定位目标 wdev |

### 查找顺序

`get_wdev_by_idx` 的 `do { } while (FALSE)` 一次遍历逻辑：

1. 若 idx 落在 APCLI 区间 → 返回 `pAd->StaCfg[idx].wdev`
2. 若 idx 落在 WDS 区间 → 返回 `pAd->WdsTab.WdsEntry[idx].wdev`
3. 否则在 MBSSID 区间 → 返回 `pAd->ApCfg.MBSSID[idx].wdev`
4. STA 模式直接返回 `pAd->StaCfg[idx].wdev`
5. 未找到则打印错误日志

---

## 3. `mgmt_hw.c`（27 行）

**路径：** `common/mgmt/mgmt_hw.c`

### 概要

仅包含许可证头部和 `#include <rt_config.h>`，无任何函数实现。属于空壳文件或未来预留扩展点。

### 内容

```c
/*
 * Copyright (c) [2020], MediaTek Inc. All rights reserved.
 * ... 许可证 ...
 */

/*
 * Module Name:
 * Abstract:
 * Revision History:
 */

#include <rt_config.h>
```

无导出的函数、变量或宏定义。
