# common 层四个小功能文件

> 提取自 `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/`
> 日期：2026-07-11

---

## 1. `config_phy.c` — PHY 配置接口 (373 行)

**路径：** `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/config_phy.c`

**功能：** 提供 PHY 层配置的初始化/退出、Setter/Getter 函数。操作对象是 `struct phy_cfg`（嵌入在 `struct wlan_config` 中）。

### 关键结构 & 宏

- `struct phy_cfg` — 定义在 `config_internal.h`，包含信道带宽、MCS、TXBF 等字段
- `struct wlan_config` — 通过 `wdev->wpf_cfg` 访问
- `struct wpf_ctrl` — 多 wdev 容器，通过 `ctrl->pf[i].conf` 访问

### 函数清单

| 类别 | 函数 | 说明 |
|------|------|------|
| **Init/Exit** | `phy_cfg_init()` | 初始化 phy_cfg 默认值（TXBF off, MCS=0xff, mu_data_disable=1 等） |
| | `phy_cfg_exit()` | 清空 phy_cfg |
| **Helper** | `chip_get_max_nss()` | 获取芯片最大 NSS |
| **Setter (single)** | `wlan_config_set_ch_band()` | 设置信道频段（2G/5G/6G） |
| | `wlan_config_set_cen_ch_2()` | 设置第二中心信道 |
| | `wlan_config_set_ap_bw()` | 设置 AP 带宽（DOT11_HE_AX 下） |
| | `wlan_config_set_ap_cen()` | 设置 AP 中心信道（DOT11_HE_AX 下） |
| | `wlan_config_set_ack_policy()` | 设置 4 个 AC 的 ACK 策略 |
| | `wlan_config_set_tx_stream()` | 设置 TX 流数 |
| | `wlan_config_set_rx_stream()` | 设置 RX 流数 |
| | `wlan_config_set_etxbf()` | 设置显式 TXBF (TXBF_SUPPORT) |
| | `wlan_config_set_itxbf()` | 设置隐式 TXBF (TXBF_SUPPORT) |
| | `wlan_config_set_fixed_mcs()` | 设置固定 MCS |
| **Setter (all)** | `wlan_config_set_ch_band_all()` | 对所有 wdev 设置频段 |
| | `wlan_config_set_cen_ch_2_all()` | 对所有 wdev 设置第二中心信道 |
| | `wlan_config_set_ack_policy_all()` | 对所有 wdev 设置 ACK 策略 |
| **Getter** | `wlan_config_get_ch_band()` | 获取信道频段 |
| | `wlan_config_get_cen_ch_2()` | 获取第二中心信道 |
| | `wlan_config_get_ack_policy()` | 获取指定 AC 的 ACK 策略 |
| | `wlan_config_get_tx_stream()` | 获取 TX 流数 |
| | `wlan_config_get_rx_stream()` | 获取 RX 流数 |
| | `wlan_config_get_etxbf()` | 获取显式 TXBF (TXBF_SUPPORT) |
| | `wlan_config_get_itxbf()` | 获取隐式 TXBF (TXBF_SUPPORT) |
| | `wlan_config_get_fixed_mcs()` | 获取固定 MCS |
| | `wlan_cofig_get_phy_caps()` | 获取 PHY capabilities（注意函数名 typo: "cofig"） |

### 调用模式

所有 Setter/Getter 都遵循统一模式：
```c
struct wlan_config *cfg = (struct wlan_config *)wdev->wpf_cfg;
if (!cfg) {
    MTWF_DBG(NULL, DBG_CAT_CFG, CATCFG_DBGLOG, DBG_LVL_ERROR, "cfg NULL\n");
    return / return 0;
}
// 操作 cfg->phy_conf.<field>
```

---

## 2. `fd.c` — 帧描述符 / FILS Discovery (186 行)

**路径：** `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/fd.c`

**功能：** 构建 6GHz FILS Discovery (FD) 帧。仅当 `CONFIG_6G_SUPPORT` 启用时编译。

### 函数调用关系

```
build_fils_discovery_action()
  ├─ ActHeaderInit()                 — 802.11 Action 帧头
  ├─ add_fd_info_field()             — FD 信息字段
  │   ├─ add_fd_ssid_or_short_ssid() — SSID / Short SSID
  │   ├─ add_fd_capability()         — FD Capability（信道宽度、NSS、MBSSID、PHY Index）
  │   ├─ add_fd_op_class()           — Operating Class
  │   ├─ add_fd_prim_ch()            — 主信道号
  │   └─ add_fd_ccfs1()              — CCFS1（当前为空，直接返回）
  ├─ bss_mngr_query_rnr_ie()         — Reduced Neighbor Report IE
  └─ add_fils_tpe_ie()               — FILS TPE IE
```

### 内部辅助函数

| 函数 | 行号 | 说明 |
|------|------|------|
| `add_fd_capability()` | 7 | 填充 FD Capability：BSS 信道宽度、最大 NSS、Multi-BSSID 标志、PHY Index (HE/VHT/HT/HR-DSSS/ERP-OFDM)、FILS 最小速率 |
| `add_fd_ssid_or_short_ssid()` | 54 | 复制 SSID 或 Short SSID |
| `add_fd_ccfs1()` | 72 | CCFS1 字段（占位，当前直接返回） |
| `add_fd_prim_ch()` | 79 | 复制主信道号 |
| `add_fd_op_class()` | 90 | 通过 `get_regulatory_class()` 获取 Operating Class |
| `add_fd_info_field()` | 103 | 组装 FD 信息字段：Frame Control + Beacon Interval + SSID + Capability + Primary Channel + CCFS1 |
| `build_fils_discovery_action()` | 157 | **对外接口**：组装完整 FD Action 帧并返回帧长度 |

### 关键数据结构

- `struct fils_discovery_info` — 定义在 `dot11ai_fd.h`，包含 `fils_disc_frm_ctrl`、`bcn_interval`、`ssid`/`short_ssid` 等
- `DOT11AI_FD_CAP_*` / `DOT11AI_FD_FRM_CTRL_*` — 宏定义在 `dot11ai_fd.h`

---

## 3. `fpga.c` — FPGA 标志 / TX/RX 开关 (34 行)

**路径：** `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/fpga.c`

**功能：** FPGA 测试场景下通过 MAC_SYS_CTRL 寄存器控制 TX/RX 启停。

### 对外接口

```c
VOID fpga_tr_stop(RTMP_ADAPTER *pAd, UCHAR stop)
```

| stop 值 | 操作 | 掩码 |
|---------|------|------|
| `3` | 停止 TX + RX | 清除 bit[3:2] (0xc) |
| `2` | 停止 RX | 清除 bit[3] (0x8) |
| `1` | 停止 TX | 清除 bit[2] (0x4) |
| `4` / 其他 | 启用 TX + RX | 设置 bit[3:2] (0xc) |

**寄存器：** `MAC_SYS_CTRL` — 通过 `RTMP_IO_READ32` / `RTMP_IO_WRITE32` 访问。

### 典型用途

FPGA 验证阶段，需要手动控制 MAC 的 TX/RX 数据路径启停。bit[3:2] 含义：
- bit[2] = 1: TX 使能
- bit[3] = 1: RX 使能

---

## 4. `log_time.c` — 日志时间测量 (201 行)

**路径：** `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/log_time.c`

**功能：** 提供微秒/毫秒级时间测量、存储和转储功能。支持多种 tag 分类（MISC / SAE）。

### 数据结构

```c
static struct time_log all_tl[ALL_TL_SIZE];   // 通用时间日志环形缓冲区
static UCHAR all_tl_idx;                       // 当前写入位置
static struct sae_time_log sae_tl[SAE_TL_SIZE];// SAE 专用时间日志
static UCHAR sae_tl_idx;
```

`struct time_log` 字段：`unit`, `time`, `tag`, `name`, `t` (timespec64/timeval)

`struct sae_time_log` 包含多个 `struct time_log`，分别为 SAE 各阶段的耗时：
- `derive_pwe_time`
- `parse_commit_scalar_time`
- `parse_commit_element_time`
- `derive_commit_scalar_time`
- `derive_commit_element_time`
- `derive_k_time`
- `derive_pmk_time`

### 函数清单

| 函数 | 行号 | 说明 |
|------|------|------|
| `log_time_begin()` | 12 | 记录起始时间戳。单位 `LOG_TIME_UNIT_MS` 用 `NdisGetSystemUpTime`，`LOG_TIME_UNIT_US` 用 `ktime_get_real_ts64`/`do_gettimeofday` |
| `log_time_end()` | 33 | 计算耗时，写入 `all_tl[]` 环形缓冲区，可选通过 `MTWF_DBG` 打印 |
| `store_time_log_by_tag()` | 82 | 按 tag 将时间日志存入专用缓冲区（当前仅支持 `LOG_TIME_SAE`） |
| `print_time_log()` | 110 | 打印单条时间日志（jiffies/msec 或 usec） |
| `dump_time_log()` | 124 | 转储通用时间日志环形缓冲区（可指定条数和 tag 过滤） |
| `sae_dump_time_log()` | 148 | 转储 SAE 各阶段时间日志 |
| `show_time_log_info()` | 173 | **对外调试接口**：解析参数 `<tag>:<dump_cnt>`，调用对应 dump 函数 |

### 调用方式

调试接口通过 `show_time_log_info()` 暴露，参数格式 `tag:count`：
- `0:10` — 显示最近 10 条 MISC 日志
- `1:5` — 显示最近 5 条 SAE 日志

### 时间单位

| 宏 | 值 | 精度 | 实现 |
|----|-----|------|------|
| `LOG_TIME_UNIT_MS` | ms | jiffies | `NdisGetSystemUpTime` |
| `LOG_TIME_UNIT_US` | us | 纳秒级 | `ktime_get_real_ts64` (kernel ≥5.0) / `do_gettimeofday` (older) |

---

## 交叉依赖关系

```
config_phy.c                fd.c                    fpga.c                log_time.c
  ├─ rt_config.h              ├─ rt_config.h          ├─ (无头文件)          ├─ rt_config.h
  ├─ config_internal.h        ├─ action.h             └─ (直接读写寄存器)     └─ linux/time.h
  └─ (依赖 struct phy_cfg)    └─ dot11ai_fd.h
```

- `fd.c` 调用 `config_phy.c` 的 `wlan_config_get_tx_stream()` 获取 NSS
- `fd.c` 调用 `wlan_operate_get_ht_bw()` / `wlan_operate_get_vht_bw()` / `wlan_operate_get_prim_ch()` (operate 层)
- 四个文件之间无其他直接引用，均为独立功能模块
