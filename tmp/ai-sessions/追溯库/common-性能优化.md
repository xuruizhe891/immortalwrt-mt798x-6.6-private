# common-性能优化（峰值调优子系统）

> 源文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/performance/cmm_peak_adjust.c`
> 头文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/include/peak_adjust.h`
> 编译开关：`PEAK_ENHANCE`（在 `config_chipset.mk` 中默认定义）
> 行数：639 行（实际代码约 600 行）
> 本文件追溯日期：2026-07-11

---

## 一、概述

本文件是 MediaTek Wi-Fi 7 驱动中的**峰值吞吐量动态调优**子系统。核心思路是：根据实时 TX/RX 流量特征（包长、包计数、吞吐量），动态调整 EDCA 参数（TXOP、AIFS）和 PSE drop 行为，以在峰值吞吐场景下获得最优性能。

### 设计目标

- 大包/多流场景 → 开启 TXOP（允许突发传输）以提升吞吐
- 小包/少流场景 → 关闭 TXOP（减少延迟）以避免空占信道
- MLO STA 存在时 → 关闭 PSE drop 保证 MLO 连接不丢包
- 非 MLO 场景 → 开启 PSE drop 以降低干扰

### 外部调用链路

```
APMlmePeriodicExec (ap.c, 每秒)
  └─> reset_txop_all_txrx_counter()        ← 每个周期开始清零
  └─> (遍历各 STA 统计) sum_txop_all_txrx_counter()
  └─> peak_adjust_txop()                    ← 根据累计统计决策 TXOP

physical_device_thread (thread.c, 定周期)
  └─> peak_adjust_rx_drop_handle()          ← 动态控制 PSE drop

rtmp_init (rtmp_init.c, 初始化)
  └─> peak_adjust_init_mac_ad()             ← 初始化 MAC 层调优参数

physical_device_init (physical_device.c)
  └─> peak_adjust_init_ph_dev()             ← 初始化 PHY 层调优参数

ap_cfg.c (procfs 接口)
  └─> Set_peak_adjust_enable_Proc           ← "Txoppeaktpen"
  └─> Set_peak_adjust_aifsn_Proc            ← "Txoppeaktpaifsn"
  └─> Set_peak_adjust_rx_avg_len_th_Proc    ← "Txoppeaktprxavglen"
  └─> Set_peak_adjust_rx_low_bound_th_Proc  ← "PeakTpRxLowBoundTh"
  └─> Set_peak_adjust_rx_high_bound_th_Proc ← "PeakTpRxHigherBoundTh"
  └─> Set_peak_adjust_sim_avg_rx_pkt_len    ← "SimAvgRxPktLen"
  └─> Set_peak_adjust_sim_avg_tx_pkt_len    ← "SimAvgTxPktLen"
  └─> Set_peak_adjust_sim_tx_count          ← "SimTxCount"
  └─> Set_peak_adjust_tx_pkt_len_th_Proc    ← "TxopTxPktLenTh"
  └─> Set_peak_adjust_tx_count_th_Proc      ← "TxopTxCountTh"
  └─> show_peak_adjust_ctrl_info            ← "TxopAdjustInfo"（只读显示）
```

---

## 二、数据结构

### 2.1 `struct peak_enhance_ctrl`（`peak_adjust.h:36`）— 核心调优控制块

每个 `_RTMP_ADAPTER` 关联一个，存放在 `CommonCfg.peek_enhance`。

| 字段 | 类型 | 默认值 | 说明 |
|------|------|--------|------|
| `enable_adjust` | `u8` | `0x80 \| 0x01` = MLO 专用 + TXOP 调优 | 调优使能掩码（bit0=TXOP, bit1=AIFS, bit7=仅 MLO entry） |
| `aifsn` | `u8` | 5 | AIFSN 值（用于 AIFS 调优，当前代码未主动设） |
| `txop` | `u16` | `chip_cap->peak_txop`（若 bEnableTxBurst） | TXOP 时长（us） |
| `avg_rx_pkt_len` | `u32` | 1000 (`PEAK_TP_AVG_RX_PKT_LEN`) | RX 平均包长阈值，用于 UL 场景判断 |
| `avg_tx_pkt_len` | `u32` | 700 (`PEAK_TP_AVG_TX_PKT_LEN`) | TX 平均包长阈值，用于 MLO entry 场景 |
| `rx_low_bound` | `u32` | 20 | RX 低吞吐边界（非代码使用字段，通过 procfs 可设） |
| `rx_high_bound` | `u32` | 1450 | RX 高吞吐边界（非代码使用字段，通过 procfs 可设） |
| `sim_avg_rx_pkt_len` | `u32` | 0 | 模拟 RX 包长（调试用，设非零则覆盖实时值） |
| `sim_avg_tx_pkt_len` | `u32` | 0 | 模拟 TX 包长（调试用） |
| `tx_count_th[]` | `u32[8]` | 100000 (每 band) | TX MPDU 计数阈值，低于此值认为非活跃 |
| `sim_tx_count[]` | `u32[8]` | 0 | 模拟 TX 计数（调试用，设非零则覆盖实时值） |

### 2.2 `struct peak_rx_enhance_ctrl`（`peak_adjust.h:50`）— PSE drop 控制

每个 `physical_device` 关联一个，存放在 `peak_rx_ctrl`。

| 字段 | 类型 | 默认值 | 说明 |
|------|------|--------|------|
| `enable` | `u8` | FALSE | 功能使能 |
| `rx_drop` | `u8` | TRUE | 当前是否在 PSE 层丢弃 RX（仅 `WHNAT_SUPPORT` 时） |

### 2.3 `struct txop_ctl`（`rtmp.h:5696`）— TXOP 决策统计

每个 `_RTMP_ADAPTER` 一个，存放在 `txop_ctl`。峰值调优子系统的决策依据来自此结构。

| 字段 | 类型 | 说明 |
|------|------|------|
| `spot_ap_wdev` | `wifi_dev *` | 当前 TB（AP 侧）关注的 wdev |
| `spot_sta_wdev` | `wifi_dev *` | 当前 TB（STA 侧）关注的 wdev |
| `all_tx_bytes_ap` | `ULONG` | 该周期 AP 侧累计 TX 字节 |
| `all_rx_bytes_ap` | `ULONG` | 该周期 AP 侧累计 RX 字节 |
| `all_tx_pkts_ap` | `ULONG` | 该周期 AP 侧累计 TX 包数 |
| `all_rx_pkts_ap` | `ULONG` | 该周期 AP 侧累计 RX 包数 |
| `all_tx_bytes_sta` | `ULONG` | 该周期 STA 侧累计 TX 字节（仅 APCLI） |
| `all_rx_bytes_sta` | `ULONG` | 该周期 STA 侧累计 RX 字节（仅 APCLI） |
| `all_tx_pkts_sta` | `ULONG` | 该周期 STA 侧累计 TX 包数（仅 APCLI） |
| `all_rx_pkts_sta` | `ULONG` | 该周期 STA 侧累计 RX 包数（仅 APCLI） |

### 2.4 `struct peak_tp_ctl`（`rtmp.h:5596`）— 峰值 STA 选择

用于跟踪当前"主 STA"（吞吐量最大的 client）。

| 字段 | 类型 | 说明 |
|------|------|------|
| `main_wdev` | `wifi_dev *` | 主 STA 的 wdev |
| `main_entry` | `MAC_TABLE_ENTRY *` | 主 STA 的 MAC entry |
| `main_tx_tp` | `UINT32` | 主 STA TX 吞吐量 |
| `main_rx_tp` | `UINT32` | 主 STA RX 吞吐量 |

---

## 三、关键宏与编译选项

### 3.1 编译选项

| 选项 | 说明 |
|------|------|
| `PEAK_ENHANCE` | 本文件全局编译开关（默认开启） |
| `ADJUST_TXOP_NEW_ARCH` | 新架构 TXOP 调优（默认开启，`config_chipset.mk` 中定义）。影响 `peak_adjust_txop()` 走哪个代码分支，以及 `update_txop_stats()` 是否处理 MLO 多 link |
| `WHNAT_SUPPORT` | 硬件 NAT 卸载支持，影响 `peak_adjust_rx_drop_handle()` 和 `peak_adjust_init_ph_dev()` 中的 `rx_drop` 字段 |
| `APCLI_SUPPORT` | STA 模式支持，影响 `txop_ctl` 中 STA 侧统计和 MLO peer 判断 |
| `DOT11_EHT_BE` | Wi-Fi 7 EHT 支持，影响 `peak_adjust_rx_drop_handle()` 中 MLO STA 遍历逻辑 |

### 3.2 关键阈值常量（`peak_adjust.h`）

| 宏 | 值 | 说明 |
|----|----|------|
| `PEAK_TP_AVG_TX_PKT_LEN` | 700 | 判断"小包"的 TX 包长阈值（byte） |
| `PEAK_TP_AVG_RX_PKT_LEN` | 1000 | 判断"大包"的 RX 包长阈值（byte） |
| `PEAK_TP_TX_COUNT_TH` | 100000 | TX 包计数下限，低于此认为 STA 不活跃 |
| `UL_AVG_RX_PKT_LEN` | 1000 | UL 场景大包判断阈值 |
| `LEGACY_TPUT_THRESHOLD` | 500 | Legacy 吞吐量阈值（`(AvgRxBytes+AvgTxBytes)>>17` 与此比较） |
| `ENABLE_TXOP_ADJUST` | `0x01` | TXOP 调优使能位 |
| `ENABLE_AIFS_ADJUST` | `0x02` | AIFS 调优使能位（预留） |
| `ENABLE_MLO_ENTRY_ADJUST_ONLY` | `0x80` | 仅对 MLO entry 做调优 |

---

## 四、函数逐项分析

### 4.1 `peak_adjust_init_ph_dev()` — PHY 层初始化

```c
void peak_adjust_init_ph_dev(void *dev_obj)
```

- **位置**：`cmm_peak_adjust.c:54`
- **调用时机**：`physical_device.c:223`，物理设备初始化时
- **功能**：将 `ph_dev->peak_rx_ctrl.enable` 初始化为 FALSE，`rx_drop` 初始化为 TRUE（仅 `WHNAT_SUPPORT`）
- **影响范围**：初始化时 PSE drop 为开启状态，等待后续 `peak_adjust_rx_drop_handle()` 根据 MLO 是否存在来调整

### 4.2 `peak_adjust_init_mac_ad()` — MAC 层初始化

```c
void peak_adjust_init_mac_ad(struct _RTMP_ADAPTER *ad)
```

- **位置**：`cmm_peak_adjust.c:66`
- **调用时机**：`rtmp_init.c:829`，MAC 适配器初始化时
- **功能**：零初始化 `peak_enhance_ctrl`，然后设置默认值：
  - `enable_adjust = ENABLE_MLO_ENTRY_ADJUST_ONLY | ENABLE_TXOP_ADJUST`（= `0x81`）
  - `aifsn = 5`
  - `txop = chip_cap->peak_txop`（如果 `bEnableTxBurst` 开启，否则为 0）
  - 各类包长/计数阈值设默认值（见数据结构章节）
- **影响范围**：MAC 层 TXOP 调优的初始状态

### 4.3 `peak_adjust_txop()` — TXOP 动态调优核心函数

```c
void peak_adjust_txop(struct _RTMP_ADAPTER *pAd)
```

- **位置**：`cmm_peak_adjust.c:89`
- **调用时机**：`ap.c:4135`，每秒在 `APMlmePeriodicExec()` 中，`dynamic_txop_adjust()` 之后
- **前置条件**：该周期内 `reset_txop_all_txrx_counter()` 清零后，`sum_txop_all_txrx_counter()` 已经遍历累计了各 STA 的统计

#### 算法逻辑

该函数分两个代码路径，由 `ADJUST_TXOP_NEW_ARCH` 编译分支决定：

**旧架构（`#ifndef ADJUST_TXOP_NEW_ARCH`，行 113-197）：**

1. **MLO entry 模式**（`txop_ctl->mlo_entry == TRUE`）：
   - 获取主 STA 的 `avg_rx_pkt_len`、`avg_tx_mpdu_pkts`、`AvgTxBytes`
   - 计算 `entry_tx_mpdu_pkt_len = AvgTxBytes / entry_tx_count`
   - 检查 MU EDCA timer（若 timer 未到期则 skip）
   - **决策**：如果 `entry_tx_mpdu_pkt_len <= avg_tx_pkt_len_th`（小包）→ **关闭 TXOP**（`HW_SET_TX_BURST(..., 0)`）；否则 → **开启 TXOP**（设为 `ctrl->txop`）

2. **非 MLO 模式**（else，行 165-196）：
   - **AP 方向**：计算 `avg_rx_msdu_len = all_rx_bytes_ap / all_rx_pkts_ap`
     - 若平均 RX 包长 > `UL_AVG_RX_PKT_LEN`（1000）且 MU EDCA timer 到期 → **开启 UL TXOP**
     - 若 RX bytes > TX bytes * 10（几乎全下行）→ **开启 UL TXOP**
     - 否则 → **关闭 UL TXOP**
   - **STA 方向**（仅 `APCLI_SUPPORT`）：同样逻辑判断 `avg_rx_msdu_len > UL_AVG_RX_PKT_LEN` → 决定 UL TXOP 开关

**新架构（`#ifdef ADJUST_TXOP_NEW_ARCH`，行 198-232）：**

- 与旧架构非 MLO 分支逻辑完全一致，但移除了 MLO entry 分支的判断
- 新架构下 MLD STA 的 `mlo_entry` 判断在 `ap.c` 的 `dynamic_xxx_adjust()` 中独立处理

### 4.4 `reset_txop_all_txrx_counter()` — 周期计数器清零

```c
void reset_txop_all_txrx_counter(struct _RTMP_ADAPTER *ad)
```

- **位置**：`cmm_peak_adjust.c:236`
- **调用时机**：`ap.c:2781`，每秒周期开始处
- **功能**：清零 `txop_ctl` 中所有累计统计 + 清除 `spot_ap_wdev` / `spot_sta_wdev`

### 4.5 `_update_txop_stats()` / `update_txop_stats()` — 统计累计

```c
void update_txop_stats(struct txop_ctl *ctl, struct _MAC_TABLE_ENTRY *entry)
```

- **位置**：`cmm_peak_adjust.c:259`（内部函数），`280`（对外接口）
- **功能**：将指定 entry 的单秒 TX/RX 字节/包数累加到 `txop_ctl`
- **MLO 处理**（`ADJUST_TXOP_NEW_ARCH`）：若 entry 启用了 MLO，则遍历所有 `MLD_LINK_MAX` 个 link entry，将每个 link 的统计都累加

### 4.6 `sum_txop_all_txrx_counter()` — STA 遍历累计入口

```c
void sum_txop_all_txrx_counter(struct _RTMP_ADAPTER *ad, struct _MAC_TABLE_ENTRY *entry)
```

- **位置**：`cmm_peak_adjust.c:320`
- **调用时机**：`ap.c:3008`，在每秒周期性遍历各 STA 时调用
- **功能**：
  1. 对于 client STA（`IS_ENTRY_CLIENT`）：记录 `spot_ap_wdev`；跳过吞吐量过低的 STA（`(AvgRxBytes+AvgTxBytes)>>17 < LEGACY_TPUT_THRESHOLD` 即 500）；通过后调用 `update_txop_stats()` 累加统计
  2. 对于 peer AP STA（`IS_ENTRY_PEER_AP`，仅 `APCLI_SUPPORT`）：累加统计 + 设置 `spot_sta_wdev`；低吞吐 STA 的 RX 统计强制清零

### 4.7 `peak_adjust_rx_drop_handle()` — PSE 丢包控制

```c
void peak_adjust_rx_drop_handle(void *dev_obj)
```

- **位置**：`cmm_peak_adjust.c:572`
- **编译条件**：`PEAK_ENHANCE` + `WHNAT_SUPPORT`
- **调用时机**：`physical_device_thread.c:211`，物理设备线程定周期循环中
- **功能**：
  1. 遍历 `bss_mngr` 中所有 MLO STA（`DOT11_EHT_BE`），检查是否有任何 MLO STA active
  2. 若存在至少一个 MLO STA：
     - 之前如果开启 drop，则调用 `mtk_set_pse_drop(0x0)` **关闭 PSE drop**
  3. 若不存在 MLO STA：
     - 之前如果关闭 drop，则调用 `mtk_set_pse_drop(0x300)` **开启 PSE drop**
- **设计意图**：MLO 场景下 PSE 丢包会导致多 link 连接不稳定，需要在有 MLO STA 时关闭硬件层面的 RX drop

### 4.8 Set_*_Proc 系列 — procfs 可调参数接口

共 11 个 procfs 读写函数（`ap_cfg.c:904-915` 注册），用于运行时调整调优参数：

| proc 名称 | 对应函数 | 参数范围 |
|-----------|---------|----------|
| `Txoppeaktpen` | `Set_peak_adjust_enable_Proc` | 任意 32bit，设为 0 可关闭调优 |
| `Txoppeaktpaifsn` | `Set_peak_adjust_aifsn_Proc` | 1-15 |
| `Txoppeaktprxavglen` | `Set_peak_adjust_rx_avg_len_th_Proc` | 1-1600 |
| `PeakTpRxLowBoundTh` | `Set_peak_adjust_rx_low_bound_th_Proc` | 0-3000 |
| `PeakTpRxHigherBoundTh` | `Set_peak_adjust_rx_high_bound_th_Proc` | 0-3000 |
| `SimAvgRxPktLen` | `Set_peak_adjust_sim_avg_rx_pkt_len` | 任意（调试用） |
| `SimAvgTxPktLen` | `Set_peak_adjust_sim_avg_tx_pkt_len` | 任意（调试用） |
| `SimTxCount` | `Set_peak_adjust_sim_tx_count` | 任意（调试用） |
| `TxopTxPktLenTh` | `Set_peak_adjust_tx_pkt_len_th_Proc` | 任意 |
| `TxopTxCountTh` | `Set_peak_adjust_tx_count_th_Proc` | 任意 |
| `TxopAdjustInfo` | `show_peak_adjust_ctrl_info` | 只读显示 |

---

## 五、数据流与状态机

### 5.1 每周期（1 秒）执行流

```
1. APMlmePeriodicExec 周期开始
   ├─ reset_txop_all_txrx_counter()     // 清空上一周期统计
   └─ (遍历所有关联 STA)
       └─ sum_txop_all_txrx_counter()   // 逐个 STA 判断和累计
           ├─ 跳过低吞吐 STA (< 500)
           ├─ 记录 AP 侧 tput 最高的 wdev
           ├─ 记录 STA 侧 wdev (APCLI)
           └─ update_txop_stats()       // 累加字节/包计数
               └─ _update_txop_stats()
                   ├─ 普通 STA: 直接累加
                   └─ MLO STA(新架构): 遍历所有 link 累加

2. 之后调用 peak_adjust_txop()
   ├─ 检查 enable_adjust & ENABLE_TXOP_ADJUST
   ├─ MLO entry 模式(旧架构):
   │   ├─ 计算 entry_tx_mpdu_pkt_len = AvgTxBytes / entry_tx_count
   │   ├─ ≤ avg_tx_pkt_len_th? → TXOP=0 (小包场景)
   │   └─ > avg_tx_pkt_len_th?  → TXOP=ctrl->txop (大包场景)
   ├─ 非 MLO 模式(新旧架构):
   │   ├─ AP方向: avg_rx_msdu_len = rx_bytes/rx_pkts
   │   │   ├─ > UL_AVG_RX_PKT_LEN && MU EDCA timer 到期? → TXOP开启
   │   │   ├─ rx_bytes > tx_bytes*10? → TXOP开启
   │   │   └─ else → TXOP关闭
   │   └─ STA方向: 与AP方向类似逻辑
   └─ 调用 HW_SET_TX_BURST() 写入硬件
```

### 5.2 PSE drop 控制状态机

```
初始化: rx_drop = TRUE (开启丢包)

                     ┌─────────────────────┐
                     │  有 MLO STA active?  │
                     └──────────┬──────────┘
                                │
                 ┌──────┬───────┴───────┬──────┐
                 │ YES                 │ NO   │
                 ▼                     ▼
          rx_drop==TRUE?        rx_drop==FALSE?
                 │                     │
          ┌──────┴──────┐       ┌──────┴──────┐
          │YES    │NO   │       │YES    │NO   │
          ▼       ▼     │       ▼       ▼     │
     mtk_set_   (已关闭) │  mtk_set_   (已开启)│
     pse_drop(0)        │  pse_drop(0x300)    │
     rx_drop=FALSE      │  rx_drop=TRUE       │
                        └──────────────────────┘
```

---

## 六、与同仓库 mt_hwifi 版本的差异

本文件在 `mt_wifi7` 和 `mt_hwifi` 两个驱动目录下各有一份。经对比：

- 两个版本的 `cmm_peak_adjust.c`、`peak_adjust.h` 代码完全一致，无任何差异
- `config_chipset.mk` 中对 `PEAK_ENHANCE` 和 `ADJUST_TXOP_NEW_ARCH` 的定义也一致

---

## 七、依赖的外部函数

| 函数 | 来源模块 | 说明 |
|------|---------|------|
| `HW_SET_TX_BURST()` | 硬件抽象层 | 写入硬件 TXOP 寄存器，决定是否允许突发传输 |
| `mtk_set_pse_drop()` | WHNAT 模块 | 控制 PSE 引擎的 RX 丢包开关 |
| `wlan_config_get_he_mu_edca()` | HE/MLME | 获取 MU EDCA 配置，含 timer 状态 |
| `hc_get_hw_band_idx()` | 硬件控制层 | 获取当前硬件 band 索引 |
| `HcGetWmmIdx()` | 硬件控制层 | 获取 WMM 队列索引 |

---

## 八、调试与排查

### 查看当前调优参数

```bash
# 查看当前配置（需设备 shell）
cat /proc/net/wlan0/TxopAdjustInfo

# 输出示例:
# Band0:
#     enable_adjust=0x81
#     avg_tx_pkt_len_th=700
#     tx_count_th=100000
#     sim_tx_count=0
#     sim_avg_tx_pkt_len=0
```

### 实时调优示例

```bash
# 关闭 TXOP 调优（排查是否 TXOP 导致问题）
echo 0 > /proc/net/wlan0/Txoppeaktpen

# 恢复默认（开启 MLO entry + TXOP 调优）
echo 129 > /proc/net/wlan0/Txoppeaktpen    # 0x81 = 129

# 调低 TX 小包阈值（让更多场景使用 TXOP）
echo 500 > /proc/net/wlan0/TxopTxPktLenTh

# 模拟特定场景测试
echo 1200 > /proc/net/wlan0/SimAvgRxPktLen  # 模拟大包 RX
echo 200 > /proc/net/wlan0/SimTxCount       # 模拟高 TX 计数
```

### 日志调试

```c
// 在代码中有条件日志，通过 DBG_CAT_MLME + CATMLME_TXOP / CATMLME_RX_DROP 分类输出
// 可通过驱动日志级别控制查看
```

---

## 九、总结

`cmm_peak_adjust.c` 实现了一个轻量级的**基于流量特征的 EDCA 参数动态调整引擎**。其核心设计模式是：

- 每 1 秒周期统计各 STA 的 TX/RX 流量特征
- 根据平均包长和包计数判断当前是"大包吞吐场景"还是"小包延迟敏感场景"
- 动态开关 TXOP burst 能力 + 控制 PSE drop 行为

关键设计选择：
- `ADJUST_TXOP_NEW_ARCH` 分支将 MLO entry 的判断从本文件移到了 `ap.c` 的 `dynamic_xxx_adjust()` 系列函数，使 `peak_adjust_txop()` 专注于非 MLO 的 UL TXOP 控制
- PSE drop 控制独立在线程中运行，不与 1 秒周期绑定，以保证 MLO 连接后能尽快关闭丢包
- 提供完整的 procfs 接口用于调试和运行时参数调整
