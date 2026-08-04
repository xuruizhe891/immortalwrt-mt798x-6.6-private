# Protocol Layer 全链追溯报告

**生成时间**: 2026-07-11  
**分析范围**: mt_wifi7 protocol/ 层 11 个源文件  
**实际路径基**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/protocol/`  

---

## 路径映射（用户指定 vs 实际）

| # | 文件名 | 用户指定路径 | 实际路径 (mt_wifi7) | 行数 |
|---|---|---|---|---|
| 1 | be_vht.c | protocol/be/ | protocol/ac/be_vht.c | 157 |
| 2 | config_vht.c | protocol/be/ | protocol/ac/config_vht.c | 227 |
| 3 | bcolor_ctrl.c | protocol/be/ | protocol/ax/bcolor_ctrl.c | 177 |
| 4 | be_he.c | protocol/be/ | protocol/ax/be_he.c | 443 |
| 5 | be_eht.c | common/ | protocol/be/be_eht.c | 95 |
| 6 | be_basic.c | common/ | protocol/be_basic.c | 227 |
| 7 | config_basic.c | common/ | protocol/config_basic.c | 375 |
| 8 | mgmt_phy.c | protocol/be/ | protocol/mgmt_phy.c | 265 |
| 9 | protection.c | protocol/be/ | protocol/protection.c | 57 |
| 10 | be_ht.c | protocol/be/ | protocol/leagcy/be_ht.c | 684 |
| 11 | config_ht.c | protocol/be/ | protocol/leagcy/config_ht.c | 555 |

> 所有文件均在 `protocol/` 子树下，**无文件在 `common/` 中**。  
> 用户所述的 "文件5-6在 common/ 下" 与实际不符。

---

## 1. 文件级详细追溯

### 1.1 be_vht.c (157 行) — `protocol/ac/be_vht.c`

**条件编译守卫**: `#ifdef DOT11_VHT_AC` / `#endif`

**内部定义的函数**（本文件导出）：

| 函数名 | 行号 | 说明 |
|---|---|---|
| `vht_oper_init()` | 26 | 初始化 vht_op 对象，设置 vht_bw = VHT_BW_160 |
| `vht_oper_exit()` | 37 | 清零 vht_op 对象 |
| `operate_loader_vht_bw()` | 49 | 空函数 (占位) |
| `operate_loader_vht_ldpc()` | 53 | 设置 op->vht_oper.vht_ldpc |
| `wlan_operate_set_vht_bw()` | 60 | **主入口**: 设置 VHT 带宽，含 DFS ZeroWait 保护 |
| `wlan_operate_set_vht_ldpc()` | 106 | 设置 VHT LDPC |
| `wlan_operate_get_vht_bw()` | 132 | 获取 VHT 带宽 |
| `wlan_operate_get_vht_ldpc()` | 145 | 获取 VHT LDPC |

**调用链**（→ 表示跨文件调用）：

```
wlan_operate_set_vht_bw(wdev, vht_bw)
  ├→ wlan_config_get_vht_bw(wdev)          → config_vht.c (本层)
  ├→ phy_freq_get_cfg(wdev, &cfg)          → common/mgmt/be_phy.c (本层 common)
  ├→ operate_loader_phy(wdev, &cfg)        → common/mgmt/be_phy.c (本层 common)
  └→ [条件] BW_VENDOR10_CUSTOM_FEATURE
       └→ wlan_operate_get_vht_bw(wdev)    → 本文件 getter (递归)

vht_oper_init(wdev, obj)
  └→ [条件] wlan_operate_get_vht_bw(wdev)  → 本文件 getter
```

**有源码调用**: `os_zero_mem()` — OS 抽象层

---

### 1.2 config_vht.c (227 行) — `protocol/ac/config_vht.c`

**条件编译守卫**: `#ifdef DOT11_VHT_AC` / `#endif`

**内部定义的函数**：

| 函数名 | 行号 | 说明 |
|---|---|---|
| `vht_cfg_init()` | 25 | 初始化 vht_cfg（默认 bw=80, ldpc=1, stbc=1, sgi=400, bfer=1） |
| `vht_cfg_exit()` | 36 | 清零 |
| `wlan_config_set_vht_bw()` | 56 | 设置 cfg->vht_conf.vht_bw |
| `wlan_config_set_vht_bw_all()` | 67 | 所有 wdev 批量设置 VHT BW |
| `wlan_config_set_vht_xxx()` | 80-139 | stbc/ldpc/sgi/bw_sig/ext_nss/max_mpdu/bfer_cap 各设一个字段 |
| `wlan_config_get_vht_bw()` | 144 | 获取 cfg->vht_conf.vht_bw |
| `wlan_config_get_vht_xxx()` | 154-225 | 其余各 Getter |

**调用链**: 纯字段 Set/Get 操作，**不调用其他 .c 文件**。唯一依赖是数据结构 `struct wlan_config`（定义在 `include/common/mgmt/be_internal.h`）。

**有源码调用**: `os_zero_mem()` — OS 抽象层

---

### 1.3 bcolor_ctrl.c (177 行) — `protocol/ax/bcolor_ctrl.c`

**条件编译守卫**: `#ifdef DOT11_HE_AX` / `#endif`

**内部定义的函数**（BSS Color 表管理接口）：

| 函数名 | 行号 | 说明 |
|---|---|---|
| `bss_color_table_init()` | 23 | 初始化 color_tbl 自旋锁 |
| `bss_color_table_deinit()` | 31 | 释放自旋锁，清零 |
| `bcolor_acquire_entry()` | 40 | 基于时间 + 轮询分配新 Color |
| `bcolor_release_entry()` | 72 | 释放 Color 槽位 |
| `bcolor_occupy_entry()` | 85 | 占用 Color（标记最新时间） |
| `bcolor_entry_is_occupied()` | 100 | 检查 Color 是否被占用 |
| `bcolor_entry_ageout()` | 120 | 超时清理 Color 表（基于 OS_HZ） |
| `bcolor_get_bitmap()` | 138 | 将 Color 表导出为 8 字节 bitmap |
| `bcolor_update_by_bitmap()` | 157 | 从 bitmap 更新 Color 表 |

**调用链**: 纯本文件操作 `ad->color_tbl`。依赖 `struct bss_color_table`（`include/bcolor_ctrl.h` 定义）。

**有源码调用**:
- `OS_NdisAllocateSpinLock() / NdisFreeSpinLock()` — NDIS 抽象层
- `NdisAcquireSpinLock() / NdisReleaseSpinLock()` — NDIS 抽象层
- `NdisGetSystemUpTime()` — NDIS 抽象层
- `os_zero_mem()` / `os_move_mem()` — OS 抽象层

---

### 1.4 be_he.c (443 行) — `protocol/ax/be_he.c`

**条件编译守卫**: 无宏守卫（始终编译）

**内部定义的函数**：

| 函数名 | 行号 | 说明 |
|---|---|---|
| `he_oper_init()` | 25 | 从 bss_info_argument 读取 bss_color 初始化 he_op |
| `he_oper_exit()` | 47 | 清零 |
| `wlan_operate_set_he_bss_color()` | 55 | 设置 bss_color + bss_color_dis |
| `wlan_operate_set_he_partial_bss_color()` | 75 | 设置 partial_bss_color |
| `wlan_operate_set_he_bss_next_color()` | 93 | 设置 next_bss_color + bcc_count |
| `wlan_operate_set_he_txop_dur_rts_thld()` | 111 | 设置 txop_dur_rts_thld |
| `wlan_operate_set_he_af()` | 129 | 设置 he_af (A-MPDU length exp) |
| `wlan_operate_set_he_6g_qos_tu()` | 147 | 设置 6GHz qos_tx_tu |
| `wlan_operate_set_he_6g_qos_state()` | 170 | 设置 6GHz qos_tx_state |
| `wlan_operate_set_unsolicit_tx_type()` | 193 | 设置 unsolicit_tx_type |
| `wlan_operate_set_unsolicit_tx_mode()` | 201 | 设置 unsolicit_tx_mode |
| `wlan_operate_set_unsolicit_tx_tu()` | 209 | 设置 unsolicit_tx_tu |
| `wlan_operate_get_he_intra_bss_info()` | 221 | 打包 bss_color 信息为 UINT8 |
| `wlan_operate_get_he_bss_next_color()` | 249 | 读取 next_bss_color + bcc_count |
| `wlan_operate_get_he_txop_dur_rts_thld()` | 276 | 获取 txop_dur_rts_thld |
| `wlan_operate_get_he_af()` | 297 | 获取 he_af |
| `wlan_operate_get_he_bw()` | 315 | 根据 ht_bw + vht_bw 合成 he_bw |
| `wlan_operate_get_he_6g_qos_tu()` | 359 | 获取 6GHz qos_tx_tu |
| `wlan_operate_get_he_6g_qos_state()` | 382 | 获取 6GHz qos_tx_state |
| `wlan_operate_get_unsolicit_*()` | 405-441 | 3 个 unsolicit 相关 getter |

**调用链**：

```
he_oper_init(wdev, obj)
  ├→ wlan_config_get_ppdu_caps(wdev)     → config_basic.c (本层)
  └→ wlan_config_get_he_txop_dur_rts_thld(wdev) → ax/config_he.c (本层)

wlan_operate_get_he_bw(wdev)
  └→ 依 op->ht_oper.ht_bw 和 op->vht_oper.vht_bw 计算
     依赖 ht_op 和 vht_op 结构体
```

**有源码调用**: 无。全部是结构体内存操作。

---

### 1.5 be_eht.c (95 行) — `protocol/be/be_eht.c`

**条件编译守卫**: `#ifdef DOT11_EHT_BE` / `#endif`

**内部定义的函数**：

| 函数名 | 行号 | 说明 |
|---|---|---|
| `wlan_operate_get_mld_addr()` | 17 | 获取 MLD MAC 地址 |
| `wlan_operate_set_mld_addr()` | 30 | 设置 MLD MAC 地址 |
| `wlan_operate_set_eht_bw()` | 43 | **主入口**: 设置 EHT 带宽，含 DFS ZeroWait |
| `wlan_operate_get_eht_bw()` | 83 | 获取 EHT 带宽 |

**调用链**：

```
wlan_operate_set_eht_bw(wdev, eht_bw)
  ├→ wlan_config_get_eht_bw(wdev)          → be/config_eht.c (本层)
  ├→ phy_freq_get_cfg(wdev, &cfg)          → common/mgmt/be_phy.c
  └→ operate_loader_phy(wdev, &cfg)        → common/mgmt/be_phy.c
```

**有源码调用**: `NdisMoveMemory()` — NDIS 抽象层

---

### 1.6 be_basic.c (227 行) — `protocol/be_basic.c`

**条件编译守卫**: 无

**内部定义的函数**：

| 函数名 | 行号 | 说明 |
|---|---|---|
| `dump_ht_cap()` | 22 | 调试打印 HT Capability |
| `radio_operate_init()` | 56 | **核心**: 初始化射频, 含 DFS/CSA 处理 |
| `wlan_operate_init()` | 143 | **主入口**: 初始化整个 wlan_operate 对象 |
| `wlan_operate_exit()` | 180 | 反初始化 |
| `wlan_operate_get_state()` | 201 | 获取 operate 状态 |
| `wlan_operate_set_state()` | 214 | 设置 operate 状态 |

**调用链（wlan_operate_init → 全链汇聚点）**：

```
wlan_operate_init(wdev)                    → be_basic.c
  ├→ phy_oper_init(wdev, &obj->phy_oper)   → common/mgmt/be_phy.c
  ├→ ht_oper_init(wdev, &obj->ht_oper)     → leagcy/be_ht.c
  ├→ ht_op_status_init(wdev, &obj->ht_status) → leagcy/be_ht.c
  ├→ [DOT11_VHT_AC] vht_oper_init()        → ac/be_vht.c
  ├→ [DOT11_HE_AX]  he_oper_init()         → ax/be_he.c
  ├→ radio_operate_init(wdev)              → 本文件 static
  │    ├→ phy_freq_get_cfg(wdev, &fcfg)    → common/mgmt/be_phy.c
  │    ├→ [DFS_VENDOR10] DfsV10* 系列      → common/ (DFS 模块)
  │    ├→ [MT_DFS_SUPPORT] RadarStateCheck → common/ (DFS 模块)
  │    └→ operate_loader_phy(wdev, &fcfg)  → common/mgmt/be_phy.c
  ├→ dump_ht_cap(wdev)                     → 本文件
  └→ [BACKGROUND_SCAN] dfs_pre_cac_detect  → common/ (DFS 模块)
```

**有源码调用**:
- `hc_get_hw_band_idx()` — `hdev_ctrl.h` (hdev 抽象层)
- `DfsV10FindNonNopChannel()` / `DfsV10CheckChnlGrp()` / `AutoChSelUpdateChannel()` — DFS 模块
- `CheckNonOccupancyChannel()` — 通道管理
- `FirstChannel()` — 通道管理
- `RadarStateCheck()` / `DfsBypassRadarStateCheck()` — DFS 模块
- `hc_radio_res_request()` — `hdev_ctrl.h` (闭源 hdev 边界)
- `bss_mngr_dev_update()` / `bss_mngr_mld_sync_ml_probe_rsp()` — BSS 管理层

---

### 1.7 config_basic.c (375 行) — `protocol/config_basic.c`

**条件编译守卫**: 无（内含条件编译段）

**内部定义的函数**：

| 函数名 | 行号 | 说明 |
|---|---|---|
| `wlan_config_init()` (static) | 24 | 初始化 wlan_config（依次调用各子 cfg_init） |
| `wlan_config_exit()` (static) | 40 | 反初始化 |
| `wlan_config_get_asic_caps()` | 56 | 通过 hdev_ctrl 获取 ASIC 能力 |
| `wlan_config_get_phy_caps()` | 64 | 获取 PHY 能力 |
| `wlan_config_get_ppdu_caps()` | 72 | 获取 PPDU 能力 |
| `wlan_config_get_mcs_nss_caps()` | 80 | 获取 MCS/NSS |
| `wlan_config_get_qos_caps()` | 87 | 获取 QoS 能力 |
| `wlan_config_get_chip_caps()` | 95 | 获取 Chip 能力 |
| `wlan_config_get_asic_twt_caps()` | 104 | [DOT11_HE_AX][WIFI_TWT] TWT 能力 |
| `wpf_config_acquire()` (static) | 114 | 分配 wpf 槽位 |
| `wpf_config_release()` (static) | 137 | 释放 wpf 槽位 |
| `wpf_config_init()` | 160 | **初始化**: 创建所有 wdev 的 config + operate 内存 |
| `wpf_config_exit()` | 185 | 析构 |
| `wpf_init()` | 214 | **主入口**: 按 MBSS→WDS→APCLI→SNIFFER→STA→SERVICE 顺序绑定 wdev |
| `wpf_exit()` | 306 | 反绑定 |

**调用链**：

```
wpf_config_init(ad)
  └→ for each pf:
       ├→ os_alloc_mem → 分配 struct wlan_config + struct wlan_operate
       └→ wlan_config_init(pf->conf)       → 本文件 static
            ├→ phy_cfg_init()              → common/config_phy.c
            ├→ ht_cfg_init()               → leagcy/config_ht.c
            ├→ [VHT] vht_cfg_init()        → ac/config_vht.c
            ├→ [HE]  he_cfg_init()         → ax/config_he.c
            └→ [EHT] eht_cfg_init()        → be/config_eht.c

wpf_init(ad)
  └→ wpf_config_acquire(ad, wdev)          → 本文件 static
```

**有源码调用**:
- `hc_get_hdev_ctrl()` — `hdev_ctrl.h`
- `hc_get_chip_cap()` — `hdev_ctrl.h`
- `hc_get_asic_cap()` — `hdev_ctrl.h`
- `os_alloc_mem()` / `os_free_mem()` — OS 抽象层

---

### 1.8 mgmt_phy.c (265 行) — `protocol/mgmt_phy.c`

**条件编译守卫**: 无

**内部定义的函数**：

| 函数名 | 行号 | 说明 |
|---|---|---|
| `build_txpwr_envelope_eirp()` | 30 | 构建 EIRP 类型 Tx Power Envelope IE |
| `build_txpwr_envelope_eirp_psd()` | 100 | 构建 PSD 类型 Tx Power Envelope IE |
| `build_txpwr_envelope()` | 192 | 分派器：选择 EIRP 或 PSD 路径 |
| `build_bw_indication_ie()` | 217 | 构建带宽指示 IE（EHT 320MHz 支持） |

**调用链**：

```
build_txpwr_envelope(ad, wdev, tpe_ie)
  ├→ wlan_config_get_ch_band(wdev)         → config_xxx.c (本层)
  ├→ build_txpwr_envelope_eirp()           → 本文件
  │    ├→ wlan_operate_get_ht_bw(wdev)     → leagcy/be_ht.c
  │    ├→ wlan_config_get_he_bw(wdev)      → ax/config_he.c
  │    ├→ [EHT] wlan_config_get_eht_bw()   → be/config_eht.c
  │    └→ [EHT] wlan_config_get_eht_dscb_enable() → be/config_eht.c
  └→ build_txpwr_envelope_eirp_psd()       → 本文件
       └→ 同上 + afc_update_txpwr_envelope_params() [6G AFC]

build_bw_indication_ie(ad, wdev, bw_ind_ie, bw)
  ├→ wlan_config_get_eht_csa_dis_subch_bitmap(wdev) → be/config_eht.c
  ├→ rf_bw_2_eht_bw(bw)                   → common/rt_channel.c
  └→ eht_cent_ch_freq(...)                → common/rt_channel.c
```

**有源码调用**:
- `afc_update_txpwr_envelope_params()` — 6G AFC 模块
- `cpu2le16()` — 字节序转换（宏或内联）

---

### 1.9 protection.c (57 行) — `protocol/protection.c`

**条件编译守卫**: `#ifdef CONFIG_AP_SUPPORT` / `#endif`

**内部定义的函数**：

| 函数名 | 行号 | 说明 |
|---|---|---|
| `nonerp_sta_num()` | 31 | 统计 non-ERP STA 数量 |
| `nonerp_protection()` | 46 | 判断是否需要 non-ERP 保护 |

**调用链**: 纯本文件操作 `bss_struct->conn_sta.nonerp_sta_cnt`。**无跨文件调用**。

**有源码调用**: 无

---

### 1.10 be_ht.c (684 行) — `protocol/leagcy/be_ht.c`

**条件编译守卫**: 无

**内部定义的函数**：

| 函数名 | 行号 | 说明 |
|---|---|---|
| `ht_oper_init()` | 24 | 初始化 ht_op（读取所有配置字段） |
| `ht_oper_exit()` | 42 | 清零 |
| `ht_op_status_init()` | 50 | 触发 ht_cap 更新 |
| `ht_op_status_exit()` | 55 | 清零 |
| `ht_oper_set_ext_cha()` (static) | 64 | 更新扩展信道（遍历所有 wdev） |
| `operate_loader_trx_stream()` | 100 | 设置 MCS set 基于 RX stream 数 |
| `operate_loader_eap_trx_stream()` | 123 | [RA_PHY_RATE] EAP MCS 设置 |
| `operate_loader_ht_bw()` | 148 | 设置 AddHtInfo.RecomWidth |
| `operate_loader_ext_cha()` | 153 | 设置 ExtChanOffset |
| `operate_loader_ht_stbc()` | 158 | 设置 STBC (tx_nsts, rx_nsts 检查) |
| `operate_loader_ht_ldpc()` | 176 | 设置 LDPC |
| `operate_loader_ht_gi()` | 182 | 设置 ShortGI (20/40 分别) |
| `operate_loader_greenfield()` | 196 | 设置 GF |
| `operate_loader_max_amsdu_len()` | 202 | 设置 AMSduSize |
| `operate_loader_min_mpdu_start_space()` | 209 | 设置 MpduDensity |
| `operate_loader_ht_max_ampdu_len_exp()` | 214 | 设置 MaxRAmpduFactor |
| `operate_loader_support_ch_width_set()` | 220 | 设置 ChannelWidth |
| `operate_loader_smps()` | 226 | 设置 MimoPs |
| `operate_loader_cckin40()` | 232 | 设置 CCKmodein40 |
| `operate_loader_rts_len_thld()` | 241 | 设置 RTS 长度阈值 |
| `operate_loader_frag_thld()` | 246 | 设置分片阈值 |
| `operate_loader_rts_pkt_thld()` | 251 | 设置 RTS 包数阈值 |
| `wlan_operate_set_support_ch_width_set()` | 261 | 导出：设置 ChannelWidth |
| `wlan_operate_set_ht_bw()` | 281 | **主入口**: 设置 HT BW + ext_cha |
| `wlan_operate_set_non_gf_sta()` | 336 | 设置 non_gf_sta 计数 |
| `wlan_operate_set_ht_stbc()` | 349 | 设置 STBC（委托 update） |
| `wlan_operate_set_ht_ldpc()` | 358 | 设置 LDPC |
| `wlan_operate_loader_greenfield()` | 370 | 设置 GF |
| `wlan_operate_set_max_amsdu_len()` | 382 | 设置 A-MSDU 长度 |
| `wlan_operate_set_min_start_space()` | 394 | 设置 MPDU 起始间隔 |
| `wlan_operate_set_mmps()` | 406 | 设置 MMPS |
| `wlan_operate_set_ht_max_ampdu_len_exp()` | 418 | 设置 A-MPDU 长度指数 |
| `wlan_operate_set_ht_delayed_ba()` | 430 | 设置 DelayedBA |
| `wlan_operate_set_lsig_txop_protect()` | 442 | 设置 L-SIG TXOP 保护 |
| `wlan_operate_set_psmp()` | 455 | 设置 PSMP |
| `wlan_operate_set_frag_thld()` | 467 | 设置分片阈值（委托 loader） |
| `wlan_operate_set_rts_pkt_thld()` | 479 | 设置 RTS 包数阈值 |
| `wlan_operate_set_rts_len_thld()` | 494 | 设置 RTS 长度阈值 |
| `wlan_operate_get_ht_bw()` | 512 | 获取 HT BW |
| `wlan_operate_get_ht_stbc()` | 523 | 获取 HT STBC |
| `wlan_operate_get_ht_ldpc()` | 533 | 获取 HT LDPC |
| `wlan_operate_get_ext_cha()` | 543 | 获取扩展信道 |
| `wlan_operate_get_addht()` | 554 | 获取 AddHT Info IE 指针 |
| `wlan_operate_get_non_gf_sta()` | 565 | 获取 non-GF STA 计数 |
| `wlan_operate_get_frag_thld()` | 577 | 获取分片阈值 |
| `wlan_operate_get_rts_pkt_thld()` | 590 | 获取 RTS 包数阈值 |
| `wlan_operate_get_rts_len_thld()` | 600 | 获取 RTS 长度阈值 |
| `wlan_operate_get_ht_cap()` | 610 | 获取 HT Capability IE 指针 |
| `wlan_operate_update_ht_stbc()` | 624 | 更新 HT STBC（读取硬件 TxPath/RxPath） |
| `wlan_operate_update_ht_cap()` | 644 | **核心**: 从 config + chip cap 刷新全部 HT Cap |

**关键调用链**：

```
wlan_operate_set_ht_bw(wdev, ht_bw, ext_cha)
  ├→ wlan_config_get_ht_bw(wdev)           → leagcy/config_ht.c
  ├→ phy_freq_get_cfg(wdev, &cfg)          → common/mgmt/be_phy.c
  ├→ operate_loader_phy(wdev, &cfg)        → common/mgmt/be_phy.c
  └→ ht_oper_set_ext_cha(wdev, ext_cha)    → 本文件 static

wlan_operate_update_ht_cap(wdev)           → 本文件
  ├→ operate_loader_ht_ldpc()              → 本文件
  ├→ operate_loader_support_ch_width_set() → 本文件
  ├→ operate_loader_ht_gi()               → 本文件
  ├→ operate_loader_greenfield()          → 本文件
  ├→ operate_loader_trx_stream()          → 本文件
  ├→ operate_loader_max_amsdu_len()       → 本文件
  ├→ operate_loader_ht_max_ampdu_len_exp()→ 本文件
  ├→ operate_loader_cckin40()             → 本文件
  └→ [TXBF] mt_WrapSetETxBFCap()           → feature/txbf/ (闭源 TxBF)
```

**有源码调用**:
- `HW_SET_RTS_THLD()` — HW 寄存器操作（宏，闭源硬件边界）
- `hc_get_chip_cap()` — hdev_ctrl
- `mt_WrapSetETxBFCap()` — TxBF 模块

---

### 1.11 config_ht.c (555 行) — `protocol/leagcy/config_ht.c`

**条件编译守卫**: 无

**内部定义的函数**：

| 函数名 | 行号 | 说明 |
|---|---|---|
| `ht_cfg_init()` | 24 | 初始化 ht_cfg 默认值 |
| `ht_cfg_exit()` | 46 | 清零 |
| `wlan_config_set_ht_bw()` | 57 | 设置 HT BW + 同步 ChannelWidth |
| `wlan_config_set_ht_bw_all()` | 69 | 批量设置 |
| `wlan_config_set_ext_cha()` | 81 | 设置扩展信道 |
| `wlan_config_set_ht_stbc()` | 89 | 设置 STBC |
| `wlan_config_set_ht_ldpc()` | 98 | 设置 LDPC |
| `wlan_config_set_ht_mode()` | 107 | 设置 HT Mode + gf_support |
| `wlan_config_set_40M_intolerant()` | 120 | 设置 40MHz intolerant |
| `wlan_config_set_mmps()` | 129 | 设置 MMPS |
| `wlan_config_set_edca_valid()` | 138 | 设置 EDCA 有效标志 |
| `wlan_config_set_edca_valid_all()` | 145 | 批量设置 EDCA 有效 |
| `wlan_config_set_ht_edca()` | 156 | **复杂入口**: 设置 WMM EDCA 参数（Cwmin/Cwmax/Aifsn/Txop） |
| `wlan_config_set_ht_gi()` | 248 | 设置 GI |
| `wlan_config_set_ht_protect_en()` | 257 | 设置保护使能 |
| `wlan_config_set_amsdu_en()` | 266 | 设置 A-MSDU 使能 |
| `wlan_config_set_frag_thld()` | 275 | 设置分片阈值 |
| `wlan_config_set_rts_len_thld()` | 284 | 设置 RTS 长度阈值 |
| `wlan_config_set_rts_pkt_thld()` | 293 | 设置 RTS 包数阈值 |
| `wlan_config_set_min_mpdu_start_space()` | 302 | 设置 MPDU 起始间隔 |
| `wlan_config_set_ba_decline()` | 311 | 设置 BA decline |
| `wlan_config_set_ba_enable()` | 320 | 设置 BA 使能 |
| `wlan_config_set_ba_txrx_wsize()` | 329 | 设置 BA TX/RX window size |
| `wlan_config_get_ht_bw()` | 350 | 获取 HT BW |
| `wlan_config_get_*()` | 362-555 | 其余所有 Getter |

**调用链**：

```
wlan_config_set_ht_edca(wdev, param, aci, value)
  ├→ wlan_config_get_ht_edca(wdev)        → 本文件
  ├→ bcn_bpcc_op_lock()                   → common/ (Beacon BPCC)
  └→ UpdateBeaconHandler_BPCC()           → common/ (Beacon BPCC)

wlan_config_set_ht_bw(wdev, ht_bw)
  └→ wlan_operate_set_support_ch_width_set(wdev, ht_bw) → leagcy/be_ht.c
```

**有源码调用**: `bcn_bpcc_op_lock()` / `UpdateBeaconHandler_BPCC()` — Beacon BPCC 模块

---

## 2. 调用链总图（数据流 + 控制流）

```
外部入口（cfg80211 / ioctl / AP 管理）
    │
    ▼
┌─────────────────────────────────────────────────────────────┐
│                  上层入口函数（本层导出的 API）                  │
│  wlan_operate_init / wlan_operate_set_* / wlan_config_set_* │
│  wpf_init / build_txpwr_envelope / 等                         │
└──────────────┬──────────────────────────────────────────────┘
               │
    ┌──────────┼──────────┬──────────────┬──────────────┐
    ▼          ▼          ▼              ▼              ▼
 本层跨文件   本层跨文件  本层跨文件     本层跨文件     本层内部
 调用         调用       调用           调用           静态函数
 (be_ht.c→    (be_basic→ (mgmt_phy→     (be_he.c→
  config_ht)   be_vht)    config_he)     config_basic)
    │          │          │              │              │
    └──────────┴──────────┴──────────────┴──────────────┘
               │
               ▼
┌─────────────────────────────────────────────────────────────┐
│               common/mgmt/ 层（开源边界内）                   │
│  be_phy.c: phy_freq_get_cfg() / operate_loader_phy()       │
│  config_phy.c: phy_cfg_init/exit                            │
│  rt_channel.c: rf_bw_2_* / eht_cent_ch_freq / 等            │
│  config_eht.c / config_he.c: 各 cfg_init/set/get            │
└──────────────┬──────────────────────────────────────────────┘
               │
               ▼
┌─────────────────────────────────────────────────────────────┐
│                   有源码（完全有源码模块）                      │
│                                                             │
│  ┌─── hdev_ctrl (hdev 抽象层) ──────────────────────────┐   │
│  │  hc_radio_res_request()    硬件射频资源请求              │   │
│  │  hc_get_hdev_ctrl()        获取 hdev 控制块            │   │
│  │  hc_get_chip_cap()         获取芯片能力                 │   │
│  │  hc_get_asic_cap()         获取 ASIC 能力              │   │
│  │  hc_get_hw_band_idx()      获取硬件 band 索引           │   │
│  │  hc_radio_query_by_wdev()  查询 wdev 对应的射频状态     │   │
│  └───────────────────────────────────────────────────────┘  │
│                                                             │
│  ┌─── DFS 模块 ─────────────────────────────────────────┐   │
│  │  DfsRadarChannelCheck() / DfsCacNormalStart()        │   │
│  │  WrapDfsRadarDetectStart() / RadarStateCheck()       │   │
│  │  DfsV10FindNonNopChannel() / DfsV10CheckChnlGrp()    │   │
│  └───────────────────────────────────────────────────────┘  │
│                                                             │
│  ┌─── HW 寄存器 / MCU 命令 ────────────────────────────┐   │
│  │  HW_SET_RTS_THLD()        硬件 RTS 阈值写入           │   │
│  │  chip_do_extra_action()   芯片额外操作                 │   │
│  └───────────────────────────────────────────────────────┘  │
│                                                             │
│  ┌─── 其他有源码模块 ───────────────────────────────────┐   │
│  │  mt_WrapSetETxBFCap()     TxBF 能力设置              │   │
│  │  UpdateBeaconHandler_BPCC() Beacon BPCC 更新         │   │
│  │  bcn_bpcc_op_lock()       Beacon BPCC 锁             │   │
│  │  bss_mngr_dev_update()    BSS 管理器更新             │   │
│  │  afc_update_txpwr_envelope_params() AFC 更新         │   │
│  └───────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────────┘
               │
               ▼
┌─────────────────────────────────────────────────────────────┐
│                OS / NDIS 抽象层                                │
│  os_zero_mem / os_alloc_mem / os_free_mem / os_move_mem     │
│  NdisMoveMemory / NdisAcquireSpinLock / NdisGetSystemUpTime │
└─────────────────────────────────────────────────────────────┘
```

---

## 3. 条件编译全分支清单

每个文件启用的条件编译宏、分支含义和影响范围：

| 宏 | 所在文件 | 含义 | 影响 |
|---|---|---|---|
| `DOT11_VHT_AC` | ac/be_vht.c, ac/config_vht.c | 802.11ac VHT 支持 | 整文件包围 —— 未定义则 VHT 功能完全移除 |
| `DOT11_HE_AX` | ax/bcolor_ctrl.c | 802.11ax HE 支持 | bcolor 表管理仅在 HE 启用时编译 |
| `DOT11_EHT_BE` | be/be_eht.c, be/config_eht.c, mgmt_phy.c, be_basic.c, be_phy.c 等 | 802.11be EHT 支持 | EHT 320MHz / MLD 地址 / DSCB 等特性 |
| `BW_VENDOR10_CUSTOM_FEATURE` | ac/be_vht.c, be_basic.c | 厂商自定义带宽特性 | APCLI_SYNC_PEER_DEAUTH 使能分支 |
| `DFS_VENDOR10_CUSTOM_FEATURE` | be_basic.c | 厂商 V10 DFS | 非 NOP 信道查找、W56 信道组处理 |
| `MT_DFS_SUPPORT` | be_basic.c, be_phy.c | MediaTek DFS 框架 | RadarStateCheck / CAC 流程 |
| `CONFIG_AP_SUPPORT` | protection.c, be_basic.c, config_basic.c | AP 模式 | BSS 管理 / protection 仅在 AP 模式编译 |
| `CONFIG_STA_SUPPORT` | config_basic.c | STA 模式 | STA wdev 绑定 |
| `CONFIG_WLAN_SERVICE` | config_basic.c | 服务/ATE wdev | ATE 测试模式 wdev 分配 |
| `WDS_SUPPORT` | config_basic.c | WDS 中继 | WDS wdev 绑定 |
| `APCLI_SUPPORT` | config_basic.c | AP-Client | APCLI wdev 绑定 |
| `SNIFFER_SUPPORT` | config_basic.c | 嗅探器 | Monitor wdev 绑定 |
| `WIFI_TWT_SUPPORT` | config_basic.c, config_he.c | TWT 协议 | TWT 能力查询 |
| `ZERO_PKT_LOSS_SUPPORT` | be_basic.c | 零丢包 | 信道切换时间记录 |
| `CONFIG_RA_PHY_RATE_SUPPORT` | leagcy/be_ht.c | RA PHY 速率 | EAP TRX Stream |
| `TXBF_SUPPORT` | leagcy/be_ht.c | TxBF | WrapSetETxBFCap 调用 |
| `ANTENNA_CONTROL_SUPPORT` | be_phy.c (common), be_ht.c | 天线控制 | TxStream/RxStream 覆盖 |
| `CONFIG_MAP_SUPPORT` | be_phy.c (common) | EasyMesh MAP | 信道变更通知 MAP |
| `CONFIG_ATE` | be_phy.c (common) | ATE 测试模式 | Stream 设置跳过 |
| `CONFIG_6G_AFC_SUPPORT` | mgmt_phy.c | 6G AFC | AFC 更新 Tx Power Envelope |
| `BGND_SCAN` / `BACKGROUND_SCAN_SUPPORT` | be_basic.c | 后台扫描 | dfs_pre_cac_detect |
| `RT_CFG80211_SUPPORT` | be_phy.c (common) | cfg80211 通知 | 信道变更通知内核 |

---

## 4. 有源码详细清单

按模块分组的闭源/外部函数调用：

### 4.1 HDEV 控制层 (`hdev_ctrl.h`)

| 函数 | 调用方文件 | 作用 |
|---|---|---|
| `hc_get_hdev_ctrl()` | config_basic.c | 获取 hdev 控制块 |
| `hc_get_chip_cap()` | config_basic.c, be_ht.c, be_phy.c | 获取芯片能力结构 |
| `hc_get_asic_cap()` | config_basic.c | 获取 ASIC 能力位图 |
| `hc_get_hw_band_idx()` | be_vht.c, be_eht.c, be_ht.c, be_basic.c, be_phy.c | 获取硬件 band 索引 |
| `hc_radio_res_request()` | be_basic.c, be_phy.c | 射频资源请求 |
| `hc_radio_query_by_wdev()` | be_phy.c | 查询 wdev 射频状态 |
| `hc_get_channel_ctrl()` | be_phy.c | 获取信道控制块 |

### 4.2 DFS 模块

| 函数 | 调用方 | 作用 |
|---|---|---|
| `DfsRadarChannelCheck()` | be_phy.c | DFS 雷达信道检测 |
| `DfsCacNormalStart()` | be_phy.c | CAC 启动 |
| `WrapDfsRadarDetectStart()` | be_phy.c | 雷达检测启动 |
| `DfsBypassRadarStateCheck()` | be_basic.c | DFS 状态绕过检查 |
| `RadarStateCheck()` | be_basic.c | 雷达状态检查 |
| `CheckNonOccupancyChannel()` | be_basic.c | 非占用信道检查 |
| `FirstChannel()` | be_basic.c | 获取首信道 |
| `DfsV10FindNonNopChannel()` | be_basic.c | V10 DFS 查找非 NOP 信道 |
| `DfsV10CheckChnlGrp()` | be_basic.c | V10 DFS 信道组检查 |
| `DfsV10W56APDownStart()` | be_basic.c | V10 W56 AP 关闭 |
| `dfs_pre_cac_detect_next_channel()` | be_basic.c | CAC 前检测下一信道 |

### 4.3 HW 寄存器 / MCU 命令

| 符号 | 调用方 | 作用 |
|---|---|---|
| `HW_SET_RTS_THLD(ad, wdev, pkt, len)` | be_ht.c | 宏：写入 RTS 阈值到硬件寄存器 |
| `chip_do_extra_action()` | be_phy.c | 芯片额外操作回调 |
| `PD_MTK_MLO_V1_DISABLE()` | config_eht.c | MLO V1 禁用（宏） |

### 4.4 Beacon / BPCC / BSS 管理

| 函数 | 调用方 | 作用 |
|---|---|---|
| `bcn_bpcc_op_lock()` | config_ht.c, config_he.c, be_phy.c | Beacon BPCC 操作锁 |
| `UpdateBeaconHandler_BPCC()` | config_ht.c, config_he.c, be_phy.c | 异步通知 Beacon 更新 |
| `bss_mngr_dev_update()` | be_phy.c | BSS 管理器设备更新 |
| `bss_mngr_mld_sync_ml_probe_rsp()` | be_phy.c | MLD 探测响应同步 |

### 4.5 TxBF

| 函数 | 调用方 | 作用 |
|---|---|---|
| `mt_WrapSetETxBFCap()` | be_ht.c | 设置 TxBF 能力 |

### 4.6 6G AFC

| 函数 | 调用方 | 作用 |
|---|---|---|
| `afc_update_txpwr_envelope_params()` | mgmt_phy.c | AFC 更新 Tx Power 参数 |

---

## 5. 汇总表

### 5.1 文件维度汇总

| 文件 | 行数 | 条件守卫 | 导出 API 数 | 跨文件调用 | 有源码调用 | OS 抽象调用 |
|---|---|---|---|---|---|---|
| ac/be_vht.c | 157 | DOT11_VHT_AC | 8 | 3 | 0 | 1 |
| ac/config_vht.c | 227 | DOT11_VHT_AC | 14 | 0 | 0 | 1 |
| ax/bcolor_ctrl.c | 177 | DOT11_HE_AX | 9 | 0 | 0 | 5 |
| ax/be_he.c | 443 | 无 | 25 | 2 | 0 | 0 |
| be/be_eht.c | 95 | DOT11_EHT_BE | 4 | 3 | 0 | 1 |
| be_basic.c | 227 | 无 (内片段) | 5 | 10+ | 10+ | 0 |
| config_basic.c | 375 | 无 (内片段) | 14 | 10+ | 5 | 2 |
| mgmt_phy.c | 265 | 无 | 4 | 6 | 1 | 0 |
| protection.c | 57 | CONFIG_AP_SUPPORT | 2 | 0 | 0 | 0 |
| leagcy/be_ht.c | 684 | 无 | 30+ | 3 | 4 | 0 |
| leagcy/config_ht.c | 555 | 无 | 28+ | 2 | 2 | 0 |
| **合计** | **3,262** | - | **~143** | **~39** | **~22** | **~10** |

### 5.2 有源码函数调用频次

| 有源码函数 | 被调用次数 | 调用者文件 |
|---|---|---|
| `hc_get_hw_band_idx()` | 5 | be_vht, be_eht, be_ht, be_basic, be_phy |
| `hc_get_chip_cap()` | 3 | config_basic, be_ht, be_phy |
| `hc_radio_res_request()` | 2 | be_basic, be_phy |
| `hc_get_hdev_ctrl()` | 3 | config_basic |
| `bcn_bpcc_op_lock()` | 3 | config_ht, config_he, be_phy |
| `UpdateBeaconHandler_BPCC()` | 3 | config_ht, config_he, be_phy |
| `HW_SET_RTS_THLD()` | 2 | be_ht |
| `DfsCacNormalStart()` | 2 | be_phy |
| 其余各 DFS 函数 | 1 次/个 | be_basic, be_phy |
| `mt_WrapSetETxBFCap()` | 1 | be_ht |
| `bss_mngr_dev_update()` | 1 | be_phy |
| `afc_update_txpwr_envelope_params()` | 1 | mgmt_phy |

### 5.3 内部跨文件调用矩阵（本层文件之间的调用关系）

| 调用方 \ 被调用方 | be_ht.c | config_ht.c | be_vht.c | config_vht.c | be_he.c | config_he.c | config_eht.c | be_basic | config_basic | be_phy | config_phy |
|---|---|---|---|---|---|---|---|---|---|---|---|
| **be_vht.c** | - | - | - | G | - | - | - | - | - | G,L | - |
| **be_eht.c** | - | - | - | - | - | - | G | - | - | G,L | - |
| **be_he.c** | - | - | - | - | - | G | - | - | G | - | - |
| **be_ht.c** | - | G | - | - | - | - | - | - | - | G,L | - |
| **be_basic.c** | I,G | - | I | - | I | - | - | - | - | G,L | - |
| **config_basic.c** | - | - | - | I | - | I | I | - | - | - | I |
| **config_ht.c** | L | - | - | - | - | - | - | - | - | - | - |
| **mgmt_phy.c** | G | - | - | - | - | G | G | - | - | - | - |

> 图例: I=init/cfg_init, G=getter, L=loader(operate_loader_phy), S=setter

---

## 6. 关键发现

1. **架构模式**: Protocol 层严格采用 **Config ↔ Operate 双层分离** 架构。`config_*.c` 管理 `wlan_config`（配置意图/持久化），`be_*.c` 管理 `wlan_operate`（生效状态）。Setter 从 config 读取 → 调用 operate_loader / operate_loader_phy → 最终落入 hdev 或 HW。

2. **汇聚函数**: `operate_loader_phy()` (`common/mgmt/be_phy.c:474`) 是整个协议层 **唯一的射频硬件操作汇聚点**。所有 BW 变更（HT/VHT/EHT）最终经过 `phy_freq_get_cfg → phy_freq_adjust → operate_loader_phy → hc_radio_res_request`。

3. **有源码最密集的文件**: `be_basic.c`（`wlan_operate_init` 的 radio_operate_init 部分）和 `be_phy.c`（common）—— 它们直接调用 `hc_radio_res_request`, DFS 模块和 `bss_mngr_*`。

4. **零跨文件调用文件**: `bcolor_ctrl.c`、`protection.c`、`config_vht.c` —— 这些文件是纯 self-contained 的实现，仅操作传入的结构体。

5. **条件编译影响评估**: `DOT11_EHT_BE` 和 `DOT11_VHT_AC` 是最关键的条件守卫。若关闭 EHT，则 `be_eht.c`、`config_eht.c` 整文件跳过，且 `mgmt_phy.c`、`be_phy.c`、`be_basic.c` 中的 `#ifdef` 段也会跳过。320MHz 带宽支持完全依赖该宏。

6. **路径偏差**: 用户指定的 `protocol/be/` + `common/` 路径与实际文件布局不一致。实际 11 个文件分散在 `protocol/ac/`、`protocol/ax/`、`protocol/be/`、`protocol/leagcy/` 以及 `protocol/` 根目录下。`common/` 目录下的对应文件是 `common/mgmt/be_phy.c`（996 行），**不在用户指定的 11 个文件列表中但却是调用链核心**。
