# dvt-M19-3 全链追溯：sdo_admctrl_dvt

> 模块：DVT（设备验证测试）— 调度器/准入控制（SDO/ADMCTRL）DVT 测试框架
> 文件：`sdo_admctrl_dvt.c`（850 行）+ `sdo_admctrl_dvt_setting.c`（432 行）
> 编译条件：`#ifdef WIFI_UNIFIED_COMMAND`（两文件均以此包裹）
> 形成日期：2026-07-11

---

## 目录

1. [文件结构总览](#1-文件结构总览)
2. [逐段读报告](#2-逐段读报告)
3. [函数调用链全图](#3-函数调用链全图)
4. [有源码分析](#4-有源码分析)
5. [条件编译分支](#5-条件编译分支)
6. [汇总表](#6-汇总表)

---

## 1. 文件结构总览

```
sdo_admctrl_dvt.c（850 行）
 ├── 全局变量/数据模板（1-66）
 ├── 伪站操作（68-137）
 │   ├── adm_ut_pseudo_sta_template_get
 │   ├── adm_dvt_destroy_starec
 │   └── adm_dvt_create_starec
 ├── 速率设置（140-191）
 │   └── adm_dvt_set_rate
 ├── 包设置（193-291）
 │   └── adm_dvt_set_packet
 ├── 站记录更新（294-399）
 │   └── adm_dvt_update_starec
 ├── 命令入口（401-500）
 │   └── set_adm_dvt_cmd
 ├── 发送线程（502-619）
 │   ├── pad_to_mac_dev（inline）
 │   └── adm_dvt_thread
 ├── TX 状态回调（621-668）
 │   └── adm_dvt_tx_status
 ├── TX 包处理（670-751）
 │   └── fp_adm_dvt_tx_pkt
 ├── PLE 使用率统计（753-780）
 │   └── adm_dvt_ple_usage_dump
 ├── 定时器超时处理（782-812）
 │   └── adm_dvt_timeout
 ├── 定时器初始化（815-834）
 │   └── adm_dvt_timer_init
 ├── 定时器去初始化（836-849）
 │   └── adm_dvt_timer_deinit
 └── #endif /* WIFI_UNIFIED_COMMAND */（850）

sdo_admctrl_dvt_setting.c（432 行）
 ├── 物理层速率配置表 adm_dvt_phy[]（1-27）
 ├── 包配置表 adm_dvt_packet[]（29-47）
 ├── 测试用例表 adm_dvt_tc[]（51-213）
 ├── 查找函数（215-266）
 │   ├── search_phy_setting
 │   ├── search_packet_setting
 │   ├── adm_dvt_phy_config
 │   └── adm_dvt_packet_config
 ├── 测试编排（268-383）
 │   ├── adm_dvt_create_sta
 │   ├── adm_dvt_test_deinit
 │   ├── adm_dvt_test_init
 │   └── adm_dvt_test_start
 └── 结果检查（385-431）
     └── adm_dvt_check_result_tc
```

---

## 2. 逐段读报告

### 2.1 sdo_admctrl_dvt.c

#### 行 1-100：头部 + 伪站模板/创建/销毁

```c
#include "rt_config.h"      // 主配置头
#include "rtmp.h"            // RTMP 核心
#ifdef WIFI_UNIFIED_COMMAND  // 编译条件防护
#include "wlan_tr.h"
#include "cmm_fw_uni_cmd.h"  // MCU 命令结构
#include "cmm_fw_uni_event.h"
#include "framework_dvt.h"   // DVT 框架
#include "sdo_admctrl_dvt.h" // 本模块头
#include <net/ip.h>
#include <linux/wait.h>
```

- 全局数据结构：`pattern[34]`（以太+IP头模板）、`tcp_header[20]`、`dvt_mac_addr[6]`
- 全局变量：`adm_dvt_var`（结构体 `adm_dvt_var_t`）、`adm_sta_packet_cnt[128][4]`、`adm_sta_drop_cnt[128][4]`
- 内核资源：`adm_dvt_task`（内核线程指针）、`adm_dvt_timer`（定时器）
- 函数 `adm_ut_pseudo_sta_template_get(wdev, sta, idx)` — 填充伪站模板（MAC、WMM、phy_mode）
- 函数 `adm_dvt_destroy_starec(idx, band_idx)` — 销毁伪站，调 `dvt_ut_seudo_sta_disconnect`
- 函数 `adm_dvt_create_starec(idx, band_idx)` — 创建伪站，调 `wdev_search_by_idx` → `dvt_ut_seudo_sta_connect` → `tr_entry_get` → 设置 `PortSecured`

#### 行 100-200：创建站续 + 速率设置 + 包设置开始

- `adm_dvt_create_starec` 续：获取 `pEntry`，设 `StaIdleTimeout=0x7FFFFFFF`、`sta_force_keep=TRUE`
- `adm_dvt_set_rate(idx, phy_setting)` — 固定速率，调 `RAParamUpdate` + `UniCmdStaRecUpdate(STA_REC_RA_FEATURE)`
- `adm_dvt_set_packet(idx, packet_setting)` — 配置 skb、DSCP、BA session

#### 行 200-300：包设置续 + 站记录更新

- `adm_dvt_set_packet` 续：`dev_alloc_skb` → 填充模板 → `ip_send_check` → `AsicUpdateBASession`
- 条件编译：`ple_pause` 下写 HW register（`HW_IO_WRITE32(0x820c88e0)`）
- `adm_dvt_update_starec(idx, band_idx)` — `fill_starec_he` → `UniCmdStaRecUpdate`（含大量条件编译分支控制 STA_REC 特征位）

#### 行 300-400：站记录更新续

- 三个被注释的旧 `u8EnableFeature` 配置版本（条件编译历史痕迹）
- 当前特征位：`BASIC_STA_RECORD | HT_INFO | VHT_INFO | AP_PS | HE_BASIC | MURU | EHT_MLD | EHT_BASIC | HW_AMSDU | BA`
- `ple_pause` 时清除 `AMSDU | HW_AMSDU`
- 入口：`UniCmdStaRecUpdate`（MCU 命令接口，有源码）

#### 行 400-500：命令入口 set_adm_dvt_cmd

```
cmd=0:   初始化 band，设 AMSDU/BA enable
cmd=1:   启动测试用例（adm_dvt_test_init）
cmd=2:   启动发送（adm_dvt_test_start）
cmd=3:   开始收集数据
cmd=4:   停止收集，dump PLE 使用率
cmd=5:   去初始化定时器
cmd=6:   去初始化测试
cmd=11:  打印 wdev 调试信息
```

- 静态 inline `pad_to_mac_dev(ad)` — 通过 `ad->OS_Cookie->mac_dev` 获取 MAC 设备

#### 行 500-600：adm_dvt_thread 内核发送线程

- 主循环发送流程：
  1. `skb_clone` 克隆模板 skb
  2. 设 `wcid`、`q_idx`、UP、`high_prio` 标记
  3. `skb->pkt_type = PKT_TYPE_RED_DVT`（DVT 标记）
  4. `fp_adm_dvt_tx_pkt(ad, pkt, idx)` 发送
  5. 若返回 < 0，`tx_kick` + `wait_event_interruptible` 等待
  6. 若成功，`tx_kick` + `udelay(1000)`

#### 行 600-700：线程续 + TX 状态回调 + fp_adm_dvt_tx_pkt

- 线程结束条件：`tot_dvt_pkt_cnt == 0` 或 `kthread_running == false`
- `adm_dvt_tx_status(param)` — TX 完成回调：
  - 统计 `adm_sta_drop_cnt` / `adm_sta_packet_cnt`
  - 若 `kthread_running == FALSE`，`wake_up` 唤醒发送线程
- `fp_adm_dvt_tx_pkt(ad, pkt, idx)` — 包发送：
  - 获取 `tr_entry` → `tr_entry->mac_sta`（底层 STA 结构）
  - `tx_check_resource` 检查资源
  - 填充 `_TX_BLK` 块
  - 标 `PKT_TYPE_RED_DVT` 时设 `fTX_bNoRetry`、`fTX_HIGH_PRIO`
  - **调 `wdev_ops->tx_pkt_handle`（wdev ops 虚函数，进入 AP/STA 模式特有路径）**

#### 行 700-800：fp_adm_dvt_tx_pkt 续 + PLE dump + 定时器超时

- `tx_pkt_handle` 返回结果
- `adm_dvt_ple_usage_dump(ad, reset)` — 打印 PLE 使用率统计直方图
- `adm_dvt_timeout` — 定时器超时处理：
  - 读 HW register `0x820c03a8` 获取 PLE 使用率
  - 超时 30 分钟 × 100 = 3000 ticks 后自动 `adm_dvt_test_deinit`

#### 行 800-850：定时器配置 + 结束

- `BUILD_TIMER_FUNCTION(adm_dvt_timeout)` — 宏生成 timer 包装函数
- `adm_dvt_timer_init` — `RTMPInitTimer` + `RTMPSetTimer(10ms 周期)`
- `adm_dvt_timer_deinit` — `adm_dvt_ple_usage_dump` + `RTMPReleaseTimer`
- `#endif /* WIFI_UNIFIED_COMMAND */`

---

### 2.2 sdo_admctrl_dvt_setting.c

#### 行 1-100：配置表 + 测试用例 0-6

```c
#ifdef WIFI_UNIFIED_COMMAND
#include "rt_config.h"
#include "sdo_admctrl_dvt.h"
```

- `adm_dvt_phy[8]` — 8 种 PHY 速率配置（VHT/HT/HE/EHT × HIGH/LOW）
- `adm_dvt_packet[16]` — 16 种包类型（AC_VO/VI/BE/BK × 长短 × 轻重）
- `adm_dvt_tc[0-6]` — 测试用例配置

#### 行 100-200：测试用例 7-18

- 每种 TC 定义：`{test_case_id, group_num, check_result_fn, {group_setting[4]}}`
- 各 group 含：`{band_idx, phy_type, packet_type, bitmap[32位 STA 位图]}`

#### 行 200-300：测试用例 19 + 查找/配置函数 + create_sta 开始

- TC19 为 EHT 5G HIGH RATE 测试
- `search_phy_setting(type)` — 线性查找 phy 表
- `search_packet_setting(type)` — 线性查找 packet 表
- `adm_dvt_phy_config(idx, type)` — 配置 PHY → `adm_dvt_set_rate`
- `adm_dvt_packet_config(idx, type)` — 配置 Packet → `adm_dvt_set_packet`
- `adm_dvt_create_sta(tc_id)` — 按 TC bitmap 创建所有伪站 → 配置 PHY + 更新 Station Record + 配置 Packet

#### 行 300-400：create_sta 续 + deinit/init/start + check_result 开始

- `adm_dvt_test_deinit` — 停线程、释放 skb、destroy_starec
- `adm_dvt_test_init(tc_id)` — 创建站（`adm_dvt_create_sta`）
- `adm_dvt_test_start` — `kthread_run(adm_dvt_thread, ...)`
- `adm_dvt_check_result_tc(tc_id)` — 遍历 bitmap，打印每个 STA 的统计计数

#### 行 400-432：check_result 续 + #endif

- 遍历所有 group/bitmap/STA，打印 `packet_cnt` 和 `drop_cnt`
- 末尾 `#endif /* WIFI_UNIFIED_COMMAND */`

---

## 3. 函数调用链全图

### 3.1 测试启动路径

```
用户命令（iwpriv）
    ↓
set_adm_dvt_cmd(pAd, arg)                 [dvt.c:401]
    ├── cmd=0 → wdev_search_by_idx, wlan_config_set_amsdu_en, wlan_config_set_ba_enable
    ├── cmd=1 → adm_dvt_test_init(tc_id)
    │               └── adm_dvt_create_sta(tc_id)          [setting.c:268]
    │                   ├── [for each group/bitmap/idx]
    │                   │   ├── adm_dvt_create_starec(idx, band_idx)    [dvt.c:95]
    │                   │   │   ├── wdev_search_by_idx(ad, 0)            → RTMP
    │                   │   │   ├── dvt_ut_seudo_sta_connect(ad, sta)    → framework_dvt (opensource)
    │                   │   │   └── tr_entry_get(ad, idx)                → RTMP
    │                   │   ├── adm_dvt_phy_config(idx, phy_type)        [setting.c:246]
    │                   │   │   └── adm_dvt_set_rate(idx, phy_setting)  [dvt.c:140]
    │                   │   │       ├── RAParamUpdate(ad, pEntry, &rRaParam)  → RTMP
    │                   │   │       └── UniCmdStaRecUpdate(ad, &StaCfg)       → MCU CMD（有源码，走 AndesSendCmdMsg）
    │                   │   ├── adm_dvt_update_starec(idx, band_idx)    [dvt.c:294]
    │                   │   │   ├── fill_starec_he(wdev, pEntry, &sta_rec) → RTMP
    │                   │   │   └── UniCmdStaRecUpdate(ad, &StaCfg)         → MCU CMD（有源码，走 AndesSendCmdMsg）
    │                   │   └── adm_dvt_packet_config(idx, pkt_type)    [setting.c:257]
    │                   │       └── adm_dvt_set_packet(idx, pkt_setting)[dvt.c:193]
    │                   │           ├── dev_alloc_skb / skb_put          → Linux 内核
    │                   │           ├── ip_send_check                   → Linux 内核
    │                   │           ├── AsicUpdateBASession(ad,...)      → ASIC (有源码)
    │                   │           └── HW_IO_WRITE32(if ple_pause)      → 硬件寄存器
    │                   └── ... next STA
    │
    ├── cmd=2 → adm_dvt_test_start()
    │               └── kthread_run(adm_dvt_thread, ...)    [dvt.c:371]
    │
    └── cmd=3 → collect_data = 1
```

### 3.2 发送路径（内核线程）

```
adm_dvt_thread(data)                      [dvt.c:510]
    └── do {
        ├── skb_clone(adm_sta->skb)            → Linux 内核
        ├── RTMP_SET_PACKET_WCID/UP/QUEIDX     → 包标记宏
        ├── fp_adm_dvt_tx_pkt(ad, pkt, idx)    [dvt.c:670]
        │   ├── tr_entry_get(ad, idx)           → RTMP
        │   ├── tr_entry->mac_sta               → 底层 STA
        │   ├── mac_dev->ops->tx_check_resource → mtk_mac_hw_ops (有源码)
        │   ├── tx_pkt_classification(ad, pkt)  → RTMP
        │   ├── TX_BLK_SET_FLAG(fTX_bNoRetry)   → DVT 特殊标记
        │   └── wdev_ops->tx_pkt_handle(ad, wdev, tx_blk) → wifi_dev_ops
        │       └── (AP 模式) ap_tx_pkt_handle  → AP 数据路径 → ...
        │           └── ... (经 QM → HW queue → 芯片)
        │
        ├── [if ret < 0] mac_dev->ops->tx_kick  → mtk_mac_hw_ops (有源码)
        │                   + wait_event_interruptible → Linux 内核
        │
        └── [if success] mac_dev->ops->tx_kick  → mtk_mac_hw_ops (有源码)
    } while (tot_dvt_pkt_cnt > 0 && kthread_running)
```

### 3.3 TX 完成回调路径

```
硬件 TX 完成中断
    → (驱动层) → adm_dvt_tx_status(param)    [dvt.c:621]
        ├── 更新 adm_sta_packet_cnt[][]
        ├── 更新 adm_sta_drop_cnt[][]
        ├── 更新 adm_dvt_var.dbgcnt[]
        ├── adm_dvt_var.txdone_pkt_cnt++
        └── [if kthread_running == FALSE] wake_up(kthread_q)
```

### 3.4 定时器路径

```
RTMP 定时器（10ms 周期）
    → adm_dvt_timeout(...)                    [dvt.c:782]
        ├── HW_IO_READ32(0x820c03a8)          → 硬件寄存器 (PLE 使用率)
        ├── 统计 ple_usage_level_cnt[]
        ├── [if 超时 30min] adm_dvt_test_deinit()
        └── [if txdone >= tot] adm_dvt_test_deinit()
```

---

## 4. 有源码分析

### 4.1 边界层次图

```
┌──────────────────────────────────────────────────────────┐
│  DVT 测试框架（开源 MediaTek SDK）                      │
│  sdo_admctrl_dvt.c + sdo_admctrl_dvt_setting.c         │
│  framework_dvt.c / .h                                    │
├──────────────────────────────────────────────────────────┤
│  ▲ 接口调用方向                                          │
├──────────────────────────────────────────────────────────┤
│  RTMP 协议层（混合—部分开源，部分二进制）               │
│  rt_config.h / rtmp.h / cmm_info.c / rtmp_init.c        │
│  wdev_search_by_idx / tr_entry_get / entry_get          │
│  RAParamUpdate / fill_starec_he                          │
│  wlan_config_set_amsdu_en / wlan_config_set_ba_enable    │
│  tx_pkt_classification                                   │
├──────────────────────────────────────────────────────────┤
│  ▼ 跨边界点                                              │
├──────────────────────────────────────────────────────────┤
│  ① MCU 命令接口（固件边界）                             │
│  UniCmdStaRecUpdate           → cmm_fw_uni_cmd.c → MCU FW│
│  ② ASIC 硬件接口（芯片边界）                             │
│  AsicUpdateBASession          → cmm_asic.c → 硬件寄存器  │
│  HW_IO_WRITE32 / HW_IO_READ32 → 直接硬件寄存器访问      │
│  ③ MAC 设备 ops（hwifi 边界）                            │
│  mtk_mac_hw_ops::tx_kick        → chip/* 实现 (有源码)    │
│  mtk_mac_hw_ops::tx_check_resource → chip/* 实现 (有源码)  │
│  ④ wdev ops（协议分流边界）                              │
│  wifi_dev_ops::tx_pkt_handle    → ap/sta_data.c (混合)   │
│  ⑤ 内核定时器/任务原语                                  │
│  RTMPInitTimer / RTMPSetTimer / RTMPReleaseTimer         │
│  kthread_run / wait_event_interruptible → Linux 内核 API │
└──────────────────────────────────────────────────────────┘
```

### 4.2 边界名称与实现位置

| 边界编号 | 接口/函数 | 所在文件（调用方） | 被调用实现位置 | 闭源程度 |
|---------|----------|-------------------|---------------|---------|
| B1 | `UniCmdStaRecUpdate` | `sdo_admctrl_dvt.c:183,389` | `chip/mcu/cmm_fw_uni_cmd.c` | **有源码 MCU（走 AndesSendCmdMsg 路径） FW** |
| B2 | `AsicUpdateBASession` | `sdo_admctrl_dvt.c:278` | `hw_ctrl/cmm_asic.c` | **闭源 ASIC** |
| B3 | `mtk_mac_hw_ops->tx_kick` | `sdo_admctrl_dvt.c:586,595,607` | `chip/*/mt7992.c` 等 | **闭源芯片驱动** |
| B4 | `mtk_mac_hw_ops->tx_check_resource` | `sdo_admctrl_dvt.c:718` | `chip/*/*.c` | **闭源芯片驱动** |
| B5 | `wifi_dev_ops->tx_pkt_handle` | `sdo_admctrl_dvt.c:749` | `ap/ap_data.c:3372` | **混合（opensource 封装→闭源硬件）** |
| B6 | `HW_IO_WRITE32 / HW_IO_READ32` | `sdo_admctrl_dvt.c:258-263,806` | 内联宏 → 直接寄存器 | **硬件寄存器** |
| B7 | `RTMPInitTimer / RTMPSetTimer` | `sdo_admctrl_dvt.c:823-825` | `common/rtmp_init.c` | **开源 SDK** |
| B8 | `fill_starec_he` | `sdo_admctrl_dvt.c:318` | `protocol/ax/mgmt_he.c` | **开源 SDK** |
| B9 | `RAParamUpdate` | `sdo_admctrl_dvt.c:180` | `common/cmm_cfg.c` | **开源 SDK** |

### 4.3 有源码特征总结

1. **MCU 命令（有源码，走 AndesSendCmdMsg）（B1）**：`UniCmdStaRecUpdate` 打包命令经 `cmm_fw_uni_cmd.c` 通过 `mtk_mac_hw_ops->mcu_tx` 发送到有源码 MCU（走 AndesSendCmdMsg 路径） 固件，返回 `NDIS_STATUS_SUCCESS/FAILURE`。这是最重要的固件边界。

2. **ASIC 硬件操作（B2, B6）**：
   - `AsicUpdateBASession` → `cmm_asic.c` → 寄存器操作
   - `HW_IO_WRITE32/READ32` → 直接写 `0x820c88e0/e4`（PLE 控制）和 `0x820c03a8`（PLE 使用率）
   - 地址 `0x820cxxxx` 系列属于 MT7988 chip 的 PLE/WED 寄存器空间

3. **hwifi MAC 层 ops（B3, B4）**：`mtk_mac_hw_ops` 在 `hwifi_main.c` 注册，由芯片层 `chip/mt7992/mt7992.c` 等实现。DVT 直接调 `tx_kick` 和 `tx_check_resource`，这两者是芯片验证的关键硬件接口。

4. **协议分流路径（B5）**：`wdev_ops->tx_pkt_handle` 按 `wdev->wdev_ops` 不同指向 `ap_tx_pkt_handle`（AP 模式）或 `sta_tx_pkt_handle`（STA 模式）。经 QM(Queue Manager) 层入 HW queue。

---

## 5. 条件编译分支

### 5.1 顶层条件编译

| 宏 | 作用范围 | 含义 |
|----|---------|------|
| `WIFI_UNIFIED_COMMAND` | 整个文件（两文件均包裹） | 关闭则 DVT 被完全编译排除 |

### 5.2 文件内部条件编译

`sdo_admctrl_dvt.c` 内部无额外的 `#ifdef` 条件编译，但有**运行时条件**:

| 条件变量 | 位置 | 作用 |
|---------|------|------|
| `adm_dvt_var.ple_pause` | L255-267, L387-388 | 启用 PLE 暂停时，写 HW 寄存器 + 禁用 AMSDU |
| `is_tcp` | L237-241 | TCP 模式时添加 TCP header |
| `tcp_ctrl_flag` | L240 | TCP 控制标记位 |
| `adm_dvt_var.collect_data` | L789 | 定时器是否收集数据 |

`sdo_admctrl_dvt_setting.c` 内部无额外条件编译。

### 5.3 被注释的旧代码（历史条件编译痕迹）

在 `sdo_admctrl_dvt.c:352-386` 有三段被注释的旧 `StaCfg.u8EnableFeature` 配置：

```
// 版本 1（注释）：BASIC+HT+VHT+AP_PS+AMSDU+HW_AMSDU+WTBL+HE_BASIC+MURU
// 版本 2（注释）：+EHT_MLD+EHT_BASIC（不含 HE_INFO）
// 版本 3（注释）：+HE_INFO（不含 EHT）
// 当前版本（生效）：BASIC+HT+VHT+AP_PS+HE_BASIC+MURU+EHT_MLD+EHT_BASIC+HW_AMSDU+BA
```

---

## 6. 汇总表

### 6.1 函数清单

| 函数 | 文件:行 | 类型 | 用途 | 调用边界 |
|------|--------|------|------|---------|
| `adm_ut_pseudo_sta_template_get` | dvt.c:68 | 内部 | 填充伪站模板 | 无 |
| `adm_dvt_destroy_starec` | dvt.c:83 | 内部 | 销毁伪站 | framework_dvt |
| `adm_dvt_create_starec` | dvt.c:95 | 内部 | 创建伪站 | framework_dvt, RTMP |
| `adm_dvt_set_rate` | dvt.c:140 | 内部 | 设置固定速率 | RTMP, **MCU CMD (B1)** |
| `adm_dvt_set_packet` | dvt.c:193 | 内部 | 配置发送包 | Linux 内核, **ASIC (B2)**, **HW REG (B6)** |
| `adm_dvt_update_starec` | dvt.c:294 | 内部 | 更新站记录 | RTMP, **MCU CMD (B1)** |
| `set_adm_dvt_cmd` | dvt.c:401 | **入口** | 用户命令分发 | 以上全部 |
| `pad_to_mac_dev` | dvt.c:502 | inline | 获取 mac_dev | hwifi 层 |
| `adm_dvt_thread` | dvt.c:510 | 内核线程 | 批量发送 | Linux 内核, **hwifi ops (B3,B4,B5)** |
| `adm_dvt_tx_status` | dvt.c:621 | 回调 | TX 完成通知 | 中断上下文 |
| `fp_adm_dvt_tx_pkt` | dvt.c:670 | 内部 | 单包发送 | **hwifi ops (B4)**, **wdev ops (B5)** |
| `adm_dvt_ple_usage_dump` | dvt.c:753 | 内部 | 打印 PLE 统计 | 无 |
| `adm_dvt_timeout` | dvt.c:782 | 定时器 | 超时监测 | **HW REG (B6)** |
| `adm_dvt_timer_init` | dvt.c:815 | 内部 | 初始化定时器 | RTMP (B7) |
| `adm_dvt_timer_deinit` | dvt.c:836 | 内部 | 销毁定时器 | RTMP (B7) |
| `search_phy_setting` | setting.c:215 | 内部 | 查找 PHY 配置 | 无 |
| `search_packet_setting` | setting.c:231 | 内部 | 查找包配置 | 无 |
| `adm_dvt_phy_config` | setting.c:246 | 编排 | PHY 配置封装 | `adm_dvt_set_rate` |
| `adm_dvt_packet_config` | setting.c:257 | 编排 | 包配置封装 | `adm_dvt_set_packet` |
| `adm_dvt_create_sta` | setting.c:268 | 编排 | 创建全组伪站 | 上述编排函数 |
| `adm_dvt_test_deinit` | setting.c:312 | 编排 | 测试去初始化 | `destroy_starec`, `kfree_skb` |
| `adm_dvt_test_init` | setting.c:352 | 编排 | 测试初始化 | `adm_dvt_create_sta` |
| `adm_dvt_test_start` | setting.c:371 | 编排 | 启动测试 | `kthread_run` |
| `adm_dvt_check_result_tc` | setting.c:385 | 编排 | 检查测试结果 | 仅打印日志 |

### 6.2 外部依赖清单

| 依赖源 | 具体接口 | 数量 |
|-------|---------|------|
| **Linux 内核** | `dev_alloc_skb`, `skb_put`, `skb_clone`, `kfree_skb`, `kthread_run`, `wait_event_interruptible`, `wake_up`, `init_waitqueue_head`, `ip_send_check`, `udelay` | 10 |
| **RTMP 协议层** | `wdev_search_by_idx`, `tr_entry_get`, `entry_get`, `RAParamUpdate`, `fill_starec_he`, `tx_pkt_classification`, `wlan_config_set_amsdu_en`, `wlan_config_set_ba_enable`, `RTMPInitTimer`, `RTMPSetTimer`, `RTMPReleaseTimer`, `NdisZeroMemory`, `os_zero_mem`, `os_move_mem`, `GET_OS_PKT_DATAPTR`, `GET_OS_PKT_LEN` | 16 |
| **DVT 框架** | `dvt_ut_seudo_sta_connect`, `dvt_ut_seudo_sta_disconnect` | 2 |
| **MCU 固件边界** | `UniCmdStaRecUpdate` | 1（多次调用） |
| **ASIC 硬件边界** | `AsicUpdateBASession`, `HW_IO_WRITE32`, `HW_IO_READ32` | 3 |
| **hwifi MAC ops** | `tx_kick`, `tx_check_resource` | 2 |
| **wdev ops** | `tx_pkt_handle` | 1 |

### 6.3 有源码穿越统计

| 边界 | 穿越点位置 | 方向（DVT→ ...） | 调用计数 |
|------|-----------|-----------------|---------|
| **→ MCU 固件** | `set_adm_dvt_cmd` → cmd=1: `adm_dvt_test_init` → `UniCmdStaRecUpdate` (×2 per STA) | 协议→固件 | ~256/TC |
| **→ ASIC 寄存器** | `adm_dvt_set_packet` → `AsicUpdateBASession` (×1 per STA) | 协议→硬件 | ~128/TC |
| **→ HW 寄存器** | `adm_dvt_set_packet` → `HW_IO_WRITE32(0x820c88e0/e4)` (if ple_pause) | 协议→硬件 | ~2/TC |
| **→ HW 寄存器** | `adm_dvt_timeout` → `HW_IO_READ32(0x820c03a8)` (10ms) | 协议→硬件 | 10Hz |
| **→ hwifi ops** | `adm_dvt_thread` → `mac_dev->ops->tx_kick` (×1 per burst) | 协议→芯片 | ~NV |
| **→ hwifi ops** | `fp_adm_dvt_tx_pkt` → `mac_dev->ops->tx_check_resource` (×1 per pkt) | 协议→芯片 | ~件数 |
| **→ wdev ops** | `fp_adm_dvt_tx_pkt` → `wdev_ops->tx_pkt_handle` (×1 per pkt) | 协议→AP/STA 路径 | ~件数 |

### 6.4 文件信息

| 属性 | sdo_admctrl_dvt.c | sdo_admctrl_dvt_setting.c |
|------|-------------------|--------------------------|
| 行数 | 850 | 432 |
| 函数数 | 15 | 9 |
| 入口点 | `set_adm_dvt_cmd`（iwpriv 入口） | 被 `dvt.c` 调用 |
| 编译条件 | `#ifdef WIFI_UNIFIED_COMMAND` | `#ifdef WIFI_UNIFIED_COMMAND` |
| 有源码数 | 7 类（B1-B7） | 0（纯配置编排） |
| 核心功能 | 伪站管理 + 发送 + 硬件操作 | 测试用例配置 + 编排 + 结果检查 |

### 6.5 锁/并发分析

| 同步对象 | 类型 | 保护内容 |
|---------|------|---------|
| `adm_dvt_var.kthread_q` | waitqueue | 发送线程暂停/恢复 |
| `adm_dvt_var.kthread_running` | bool flag | 线程生命周期 |
| `adm_sta_packet_cnt[][]` | 裸全局数组 | TX 完成统计（中断上下文写） |
| `adm_sta_drop_cnt[][]` | 裸全局数组 | TX 丢弃统计（中断上下文写） |
| `adm_dvt_var.dbgcnt[]` | 裸全局数组 | 调试计数（多上下文写） |
| `adm_dvt_var.txdone_pkt_cnt` | u32 裸变量 | 完成计数（中断+线程共享） |

> **注意**：统计计数器 `adm_sta_packet_cnt`、`adm_sta_drop_cnt`、`dbgcnt` 等无显式锁保护。它们在 task 上下文和中断上下文（`adm_dvt_tx_status`）中被并发访问，适用于测试验证上下文（不要求精确性）。

---

## 附：数据流示意

```
用户空间 iwpriv
    ⬇ cmd
set_adm_dvt_cmd()
    ⬇
adm_dvt_test_init(tc_id)
    ⬇
adm_dvt_create_sta(tc_id)
    ⬇ per STA in bitmap
    ├── adm_dvt_create_starec()  ──→ framework_dvt ──→ RTMP MAC table
    ├── adm_dvt_set_rate()       ──→ RAParamUpdate + UniCmdStaRecUpdate(RA) ──→ MCU FW
    ├── adm_dvt_update_starec()  ──→ fill_starec_he + UniCmdStaRecUpdate(feature) ──→ MCU FW
    └── adm_dvt_set_packet()     ──→ dev_alloc_skb
                                    → AsicUpdateBASession ──→ HW register
                                    → pattern fill + ip_send_check

adm_dvt_test_start()
    ⬇
kthread_run(adm_dvt_thread)
    ⬇ loop
    ├── skb_clone(template)
    ├── fp_adm_dvt_tx_pkt()
    │   ├── tx_check_resource ──→ hwifi ops (chip)
    │   ├── tx_pkt_classification
    │   └── tx_pkt_handle ──→ ap_tx_pkt_handle → QM → HW queue → chip
    │
    └── tx_kick ──→ hwifi ops (chip)

TX 完成 ⬇
adm_dvt_tx_status()
    ├── 统计 packet_cnt / drop_cnt
    └── 唤醒 kthread_q

定时器 10ms ⬇
adm_dvt_timeout()
    ├── HW_IO_READ32(0x820c03a8)  ← PLE 使用率
    ├── 累积统计
    └── [超时/完成] → adm_dvt_test_deinit()
```
