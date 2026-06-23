# WiFi protocol 层精读

> 日期：2026-06-23
> 来源：代码阅读计划-24模块总览 第三层 3.2
> 文件：package/mtk/drivers/mt_wifi7/src/mt_wifi/protocol/

## 1. 文件结构概览

```
protocol/
├── rules.mk              # 顶层编译规则：be_basic.o, config_basic.o, protection.o, mgmt_phy.o
├── be_basic.c            # 227 行 — wlan_operate 初始化/退出、radio operate init、HT cap dump
├── config_basic.c        # 375 行 — wlan_config 框架初始化、wpf (WiFi PHY Framework) 分配/释放
├── mgmt_phy.c            # 265 行 — TPE (Transmit Power Envelope) IE 构建、BW Indication IE 构建
├── protection.c          # 57 行  — NonERP STA 保护（802.11 Legacy/HT/nonHT protection）
│
├── be/                   # 802.11be (WiFi 7 / EHT)
│   ├── rules.mk          # be_eht.o, config_eht.o, mgmt_eht.o
│   ├── be_eht.c          # 95 行  — EHT operate 层：MLD 地址读写、EHT BW set/get
│   ├── config_eht.c      # 1101 行 — EHT 配置层：所有 EHT/BW/NSS/MLO 参数的 set/get 函数
│   └── mgmt_eht.c        # 2677 行 — EHT 管理帧：MAC/PHY cap 构建、MLO IE 构建/解析、
│                                  #   MCS-NSS map、信道布局、模式降级
│
├── ax/                   # 802.11ax (WiFi 6 / HE)
│   ├── rules.mk          # be_he.o, bss_color.o, bss_ops.o, config_he.o, mgmt_he.o, bcolor_ctrl.o
│   ├── be_he.c           # 443 行  — HE operate 层：BSS color、TXOP RTS 阈值、HE BW、6GHz QoS
│   ├── bcolor_ctrl.c     # 177 行  — BSS Color 表底层操作：acquire/release/occupy/ageout/bitmap
│   ├── bss_color.c       # 1115 行 — BSS Color 高层逻辑：碰撞检测、冲突处理、定时器、Change Announcement
│   ├── bss_ops.c         # 1928 行 — BSS 扫描表管理、BSS entry 解析（cipher/HT/VHT/HE/EHT）、ML 信息存储
│   ├── config_he.c       # 1010 行 — HE 配置层：BW/GI/STBC/LDPC/NSS/OFDMA/MU-MIMO/TWT/MU-EDCA 参数 set/get
│   └── mgmt_he.c         # 2714 行 — HE 管理帧：MAC/PHY cap 构建、HE OP IE、BSS Color Change、
│                                  #   TWT (BTWT IE)、SR (Spatial Reuse)、peer caps 解析、mode adjust
│
├── ac/                   # 802.11ac (WiFi 5 / VHT)
│   ├── rules.mk          # be_vht.o, config_vht.o, mgmt_vht.o
│   ├── be_vht.c          # 157 行  — VHT operate 层：VHT BW set/get、LDPC set/get
│   ├── config_vht.c      # 227 行  — VHT 配置层：BW/STBC/LDPC/SGI/BW sig/Ext NSS/MPDU len/MU BFer set/get
│   └── mgmt_vht.c        # 2185 行 — VHT 管理帧：VHT cap/op IE 构建、peer caps 解析、
│                                  #   信道组（40/80/160）、BW 转换、VHT NDPA、mode adjust
│
└── leagcy/               # 802.11a/b/g/n (Legacy + HT)  ← 拼写为 "leagcy"
    ├── rules.mk          # be_ht.o, config_ht.o, mgmt_ht.o
    ├── be_ht.c           # 684 行  — HT operate 层：BW/ext_cha/STBC/LDPC/GI/GF/AMSDU/BA/RTS/frag set/get
    ├── config_ht.c       # 555 行  — HT 配置层：BW/ext_cha/STBC/LDPC/GI/mode/EDCA/BA/frag/RTS set/get
    └── mgmt_ht.c         # 1591 行 — HT 管理帧：HT cap/op IE 构建、peer HT caps、信道计算、
                                  #   RTMPSetHT、IndividualHT、40MHz intolerant 处理
```

### 架构分层模式

每个协议代（BE/AX/AC/HT）遵循三层结构：

| 层 | 命名模式 | 职责 |
|---|---|---|
| **config** | `config_*.c` | 配置存储（`wlan_config` 结构），set/get 函数，不涉及硬件操作 |
| **be_*** | `be_*.c` | 操作层（`wlan_operate` 结构），与配置 loader 交互，可触发 PHY 重配 |
| **mgmt_*** | `mgmt_*.c` | 管理帧 IE 构建/解析，peer capability 解析，mode adjust |

### 编译条件宏

| 宏 | 协议代 |
|---|---|
| `DOT11_EHT_BE` | 802.11be (EHT/WiFi7) |
| `DOT11_HE_AX` | 802.11ax (HE/WiFi6) |
| `DOT11_VHT_AC` | 802.11ac (VHT/WiFi5) |
| `DOT11_N_SUPPORT` | 802.11n (HT) |
| `CONFIG_AP_SUPPORT` / `CONFIG_STA_SUPPORT` | AP/STA 模式 |

---

## 2. BE (802.11be) 协议

### 2.1 MLO 支持

**MLD 地址管理**（`be_eht.c`）：
- `wlan_operate_get_mld_addr(wdev, mld_addr)` — 从 `wlan_operate.eht_oper.mld_addr` 读取 MLD MAC 地址
- `wlan_operate_set_mld_addr(wdev, mld_addr)` — 写入 MLD MAC 地址

**MLO 全局配置**（`config_eht.c: eht_global_cfg_init()`）：
```c
ph_dev->mlo.mlo_config_op_set = FALSE;     // MLO 操作默认未启用
ph_dev->mlo.str_bitmap = DEFAULT_STR_BITMAP; // 0x7 = 3 strands
ph_dev->mlo.sync_tx_enable = FALSE;          // 同步 TX 默认关闭
for (i = 0; i < CFG_WIFI_RAM_BAND_NUM; i++)
    ph_dev->mlo.link_ant_num[i] = DEFAULT_LINK_ANT_NUM; // 每条链路默认 1 天线
PD_MTK_MLO_V1_DISABLE(ph_dev);              // MLO V1 默认禁用
```

**Multi-Link IE 构建**（`mgmt_eht.c`）：
- `eht_build_multi_link_ie()` — 构建多链路 IE，区分 AP/STA 路径
  - AP 路径：检查 `wdev->ap_mlo_disable`，调用 `bss_mngr_query_multi_link_ie()`
  - STA 路径：调用 `sta_mld_build_multi_link_ie()`，类型含 PROBE_REQ / AUTH_REQ / BASIC
- `eht_build_reconfig_multi_link_ie()` — MLO 重配置变体
- `eht_build_multi_link_traffic_ie()` — 多链路流量 IE
- `eht_build_at2lm_ie()` — AT2LM (Ambiguous T2LM) IE
- `eht_parse_multi_link_ie()` — 解析收到的多链路 IE
- `eht_get_multi_link_ie()` — 获取已构建的 ML IE 副本

**MLO Beacon/Probe Response IE 构建**：
- `eht_add_beacon_ies()` — Beacon 依次添加：Basic ML IE → Reconfig ML IE → EHT Cap → EHT Op → ML Traffic IE → AT2LM
- `eht_add_probe_rsp_ies()` — Probe Response 中 EHT IE 构建遵循 802.11be Per-STA Profile 继承规则

**MLO STA Profile**：
- `eht_ap_mlo_is_valid_sta_profile_ie()` — 校验 STA Profile 中 IE 合法性
- `eht_mlo_sta_profile_inheritance_rule()` — 执行 STA Profile IE 继承规则
- `eht_mlo_query_link_probe_rsp_frame()` — 查询 MLO 链路 Probe Response 帧

**MLO 与 BSS Color 联动**（`bss_color.c`）：
- BSS Color 变更时检查 `bss_mngr_is_wdev_in_mlo_group(wdev)`，在 MLO 组内同步 ML Probe Response

**EMLSR/EMLMR 参数**（`config_eht.c`）：
- `emlsr_mr` — EMLSR (Enhanced Multi-Link Single Radio) MR
- `emlsr_padding` — EMLSR padding
- `emlsr_trans_delay` — EMLSR 转换延迟
- `emlsr_bitmap` — EMLSR 链路 bitmap (u16)
- `emlsr_antnum` — EMLSR 天线数
- `emlmr_delay` — EMLMR (Enhanced Multi-Link Multi-Radio) 延迟
- `trans_to` — 转换超时
- `nstr_bitmap` — NSTR (Non-Simultaneous Transmit and Receive) bitmap
- `eml_omn_enable` — EML OMN (Operating Mode Notification) 使能
- `t2lm_nego_support` — T2LM (TID-to-Link Mapping) 协商支持

### 2.2 EHT PHY 能力

**MAC Capability 构建**（`eht_build_mac_cap()`）：
- NSEP Priority Access
- OM (Operating Mode) Control
- TXOP Sharing Mode 1
- Restricted TWT
- SCS Traffic
- Max MPDU Length（从 chip_cap->ppdu.max_mpdu_len）

**PHY Capability 构建**（`eht_build_phy_cap()`）：
- **320MHz**：仅 6GHz 频段支持，`DOT11BE_PHY_CAP_320M_6G`
- **EHT Duplexer**：6GHz，受 `mcs14_disable` 控制
- **PPE Threshold Present**：仅 AP 模式
- **MU Beamformer**：≤80MHz / 160MHz / 320MHz（320MHz 仅 6GHz）
- **Partial BW DL MU-MIMO**（STA 侧，`EHT_PARTIAL_BW_MU_MIMO_FEATURE`）
- **Non-OFDMA UL MU-MIMO**：≤80MHz / 160MHz / 320MHz（320MHz 仅 6GHz）
- **SU Beamformer/Beamformee**：声探维度数 ≤80/160/320MHz
- **Codebook 支持**：4×2 SU / 7×5 SU / NG16 SU / NG16 MU feedback
- **Triggered SU/MU BF Feedback**、**Triggered/Non-Triggered CQI Feedback**
- **Max NC**（非零组合数）
- **Max EHT LTF 数量**（受 `extra_eht_ltf_disable` 控制）
- **Common Nominal Packet Padding**
- **MCS 15 in MRU**：20MHz(106/52+26 tone) / 80MHz(484+242) / 160MHz(996+242) / 320MHz(3×996)
- **4096-QAM in ≤242 tone RU**（TX/RX）

**Peer PHY Capability 解析**（`eht_update_peer_phy_caps()`）：
解析 peer 的全部 EHT PHY cap 字段到 `peer->cap.eht_phy_cap` 和 `peer->cap.eht_bf`，包括：
- 320MHz 6G 支持
- Partial BW DL MU-MIMO
- PSR Based SR
- Power Boost Factor
- MU PPDU 4× EHT LTF 0.8μs GI
- Non-OFDMA UL MU-MIMO ≤80/160/320MHz
- MU BFormer ≤80/160/320MHz
- EHT Duplexer 6G
- 20MHz NDP with Wider BW
- 1024QAM/4096QAM in ≤242 tone RU

### 2.3 320MHz 信道

**EHT BW 枚举**（从 `config_eht.c` 和 `mgmt_eht.c` 推断）：
| 枚举值 | 含义 |
|---|---|
| `EHT_BW_20` | 20MHz |
| `EHT_BW_2040` | 20/40MHz |
| `EHT_BW_80` | 80MHz |
| `EHT_BW_160` | 160MHz |
| `EHT_BW_320` | 320MHz（仅 6GHz） |
| `EHT_BW_MAX` | 边界值 |

**320MHz 限制**（`config_eht.c: wlan_config_set_eht_bw()`）：
```c
if (eht_bw >= EHT_BW_MAX)
    eht_bw = EHT_BW_2040;  // 越界回退到 20/40
if ((eht_bw == EHT_BW_320) && !WMODE_CAP_BE_6G(wdev->PhyMode)) {
    eht_bw = EHT_BW_160;  // 320MHz 仅限 EHT 6GHz 模式
}
```

**320MHz 信道布局**（`mgmt_eht.c: eht_ch_320M_6G[]`）：
```
{1, 61, 31}, {33, 93, 63}, {65, 125, 95}, {97, 157, 127}, {129, 189, 159}, {161, 221, 191}
```
每组 60MHz 范围（16 个 20MHz 信道），中心频率索引分别为 31/63/95/127/159/191。

**320MHz 中心信道计算**（`eht_cent_ch_freq()`）：
- 2.4GHz 或 EHT_BW_20：返回主信道
- 320MHz 时检查 `ext_cha`（EXTCHA_BELOW → 中心信道 < 主信道；否则 > 主信道）
- 主信道 ≤29 或 ≥193 时强制使用当前组中心频率

**320MHz 信道组校验**（`eht320_channel_group()`）：
- 从 6GHz 信道列表构建 BW320 信道组
- 校验组内每个 4MHz 步进的信道是否有效（`IsValidChannel()`）

**BW 转换函数**：
- `rf_bw_2_eht_bw()`：BW_320→EHT_BW_320, BW_160→EHT_BW_160, BW_80→EHT_BW_80, BW_40→EHT_BW_2040
- `eht_bw_2_rf_bw()`：反向转换

**TPE IE 中 320MHz 功率**（`mgmt_phy.c`）：
- EIRP 模式：`pwr_cnt = 4`（含 BW320 功率值 `txpwr->local_max_txpwr_bw320`）
- EIRP PSD 模式：`bw_diff = eht_bw - he_bw > 0` 时追加 K 值功率项

**BW Indication IE**（`mgmt_phy.c: build_bw_indication_ie()`）：
- BW_320 → `EHT_OP_CH_BW320`，CCFS0 = `GET_BW320_PRIM160_CENT(prim_ch, eht_cen_ch)`

### 2.4 16-strand MU-MIMO

代码中未见显式的 "16-strand" 术语。MU-MIMO 相关能力通过以下机制支持：

- **Sound Dimension Number**：`SET_DOT11BE_PHY_CAP_SOUND_DIM_NUM_LE_EQ_80M/160M/320M` — 声探维度数分别对应 ≤80/160/320MHz 带宽
- **Partial BW DL MU-MIMO**：`DOT11BE_PHY_CAP_PARTIAL_BW_DL_MU_MIMO`（STA 侧）
- **Non-OFDMA UL MU-MIMO**：≤80/160/320MHz 三级
- **MU Beamformer**：≤80/160/320MHz 三级
- EHT 默认配置 `tx_nss = 4`, `rx_nss = 4`（`eht_cfg_init()`）
- 声探维度数实际值由 `eht_bf_struct.snd_dim_le_eq_bw80 / snd_dim_bw160 / snd_dim_bw320` 决定，这些来自芯片能力 `mt_wrap_get_eht_bf_cap()`

**PP (Per-Profile) MU 控制**（`config_eht.c`）：
- `pp_dl_ofdma` / `pp_ul_ofdma` — DL/UL OFDMA per-profile 使能
- `pp_dl_mu_mimo` / `pp_ul_mu_mimo` — DL/UL MU-MIMO per-profile 使能
- `pp_mu_ctrl_valid[PP_MU_OP_MAX_NUM]` — 各模式有效标志

---

## 3. AX (802.11ax) 协议

### 3.1 OFDMA 调度

**OFDMA 配置**（`config_he.c`）：
- `mu_dl_ofdma` / `mu_ul_ofdma` — DL/UL MU OFDMA 使能（存储在 `phy_conf` 中）
- `ofdma_usr_num` — OFDMA 用户数
- `ofdma_dir` — OFDMA 方向
- `ul_mu_data_disable_rx` — UL MU 数据接收禁用

**EHT 中的 PP OFDMA**（`config_eht.c`）：
- `pp_dl_ofdma` / `pp_ul_ofdma` — Per-Profile DL/UL OFDMA
- 与 HE 的 `mu_dl_ofdma`/`mu_ul_ofdma` 分开存储，在 `phy_conf` 中

**HE OP IE 中 OFDMA 相关**（`mgmt_he.c: build_he_op_params()`）：
- `DOT11AX_OP_TWT_REQUIRED` — TWT Required 位
- HE OP 参数包含 BSS Color、TXOP Duration RTS Threshold 等

### 3.2 BSS Color

**底层表操作**（`bcolor_ctrl.c`）：
- 全局表 `ad->color_tbl`，数组大小 `BSS_COLOR_VALUE_MAX`（63，值 1-63）
- `bcolor_acquire_entry()` — 随机起点遍历寻找空闲 color，返回 color+1（0 表示无可用）
- `bcolor_release_entry()` — 清除 `last_detected_time`
- `bcolor_occupy_entry()` — 标记占用，记录当前时间
- `bcolor_entry_is_occupied()` — 检查是否被占用
- `bcolor_entry_ageout()` — 按秒数老化所有超期条目
- `bcolor_get_bitmap()` — 生成 8 字节 bitmap
- `bcolor_update_by_bitmap()` — 用 bitmap 批量更新占用状态

**高层逻辑**（`bss_color.c`）：
- `bss_color_init()` — 初始化：DISABLE → 禁用；AUTO_INIT → 自动获取；AUTO_SEL_ALL_MBSS → 获取并设为全局；手动值 → 直接使用
- `bss_color_collision_detect()` — 检测 Beacon 中的 BSS Color 碰撞，支持 per-band 和 per-device 模式
- `bss_color_trigger_collision()` — 触发碰撞处理：AP 启动 `trigger_timer`；STA 启动 `notify_timer`
- `trigger_timer_callback()` — AP 侧：禁用当前 color → 获取新 color → 设置 BSS Color Change Announcement → 更新 Beacon
- `notify_timer_callback()` — STA 侧：发送 Event Report（WNM 802.11v），最多重试 `BSS_COLOR_NOTIFY_TIMES_DEFAULT` 次
- `bss_color_event_handler()` — Color 变更完成：切换到新 color，恢复 disabled=FALSE，更新 Beacon
- `bss_color_parse_collision_report()` — 解析 STA 上报的碰撞 bitmap
- `bss_color_parse_inuse_report()` — 解析非关联 STA 上报的在用 color
- `set_bss_color_disabled()` — 按 BAND 或 SINGLE 模式禁用/启用 color
- 两种操作模式：`BSS_COLOR_OPMODE_BAND`（per-band 同步）和 `BSS_COLOR_OPMODE_SINGLE`（per-device 独立）

**BSS Color 与 BPCC**：
- 所有 color 变更操作都通过 `bcn_bpcc_op_lock()/unlock()` 获取 BPCC (Beacon Protection and Color Change) 锁
- 使用 `UpdateBeaconHandler_BPCC()` 更新 Beacon 内容
- 在中断上下文中锁获取失败时延迟到 workqueue 执行

### 3.3 TWT 协议帧

**TWT 配置**（`config_he.c`）：
- `twt_support` — TWT 支持位图（ITWT/BTWT）
- `twt_info_frame` — TWT Information Frame 支持
- `wlan_config_get_asic_twt_caps()` — 检查 ASIC 是否支持 TWT（`fASIC_CAP_TWT`）
- `wlan_config_set_ext_cap_length()` — 根据 TWT 支持设置 Extended Capabilities IE 长度

**TWT MAC Capability**（`mgmt_he.c: build_he_mac_cap()`）：
- AP 模式：`DOT11AX_MAC_CAP_TWT_RSP`（响应者），支持 BTWT 时设置 `DOT11AX_MAC_CAP_BROADCAST_TWT`
- STA 模式：`DOT11AX_MAC_CAP_TWT_REQ`（请求者），支持 BTWT 时设置 `DOT11AX_MAC_CAP_BROADCAST_TWT`
- Flexible TWT Scheduling：AP 和 STA 均可设置
- 受 `wlan_config_get_asic_twt_caps()` 和 `wlan_config_get_he_twt_support()` 双重控制

**Broadcast TWT IE**（`mgmt_he.c: build_btwt_ie()`）：
- 从 `ad->ApCfg.btwt` 获取 BTWT 元素
- 支持 restricted TWT（EHT 扩展，`wlan_config_get_eht_restricted_twt()`）

**HE OP 中的 TWT**：
- `build_he_op_params()` 中设置 `DOT11AX_OP_TWT_REQUIRED` 位

### 3.4 MU-MIMO

**MU-MIMO 配置**（`config_he.c`）：
- `mu_dl_mimo` / `mu_ul_mimo` — DL/UL MU-MIMO 使能
- `er_su_rx_disable` — Extended Range SU 接收禁用

**HE PHY Capability**（`mgmt_he.c: build_he_phy_cap()`）：
- HE SU Beamformer/Beamformee
- HE MU Beamformer
- Sounding Dimensions
- Full Bandwidth UL MU-MIMO
- Partial Bandwidth UL MU-MIMO
- DCM (Dual Carrier Modulation)

**fill_starec_he()** 中写入 STA Record：
- `he_sta.phy_info` 包含 ch_width_set、punctured_preamble_rx、ldpc_support、stbc_support、gi_cap 等
- MCS-NSS：bw80/bw160/bw8080 三组
- TGAX 认证 SW patch：2 NSTS 时强制 MCS=3

---

## 4. AC (802.11ac) 协议

**VHT 配置默认值**（`config_vht.c: vht_cfg_init()`）：
```c
vht_bw = VHT_BW_80;          // 默认 80MHz
vht_ldpc = TRUE;
vht_stbc = STBC_USE;
vht_sgi = GI_400;             // Short GI 400ns
vht_bw_sig = BW_SIGNALING_DISABLE;
max_mpdu_len = MPDU_7991_OCTETS;
bfer_cap_mu = 1;              // MU Beamformer 默认使能
```

**VHT Operate 层**（`be_vht.c`）：
- `vht_oper_init()` — 默认 `VHT_BW_160`（Vendor10 自定义时从配置读取）
- `wlan_operate_set_vht_bw()` — 设置 VHT BW，超 cap 时降级，DFS Zero-Wait 时跳过
- `wlan_operate_set_vht_ldpc()` — 设置 LDPC

**VHT 管理帧**（`mgmt_vht.c`）：
- `RTMPSetVHT()` — 设置 VHT TXBF 能力
- `rtmp_set_vht()` — 从配置设置 VHT BW 到 PHY info
- `RTMPCheckVht()` / `check_vht()` — STA 侧验证 peer VHT 能力
- `set_vht_cap()` — 设置 peer VHT cap（SGI、STBC、LDPC、ChannelWidth、MCS map）
- `build_vht_caps_ie()` — 构建 VHT Capabilities IE（ch_width、BF caps、MCS map）
- `build_vht_op_ie()` — 构建 VHT Operation IE
- `vht_prim_ch_idx()` — 计算主信道索引
- `vht_cent_ch_freq()` / `vht_cent_ch_freq_40mhz()` — 计算 VHT 中心信道频率
- `update_vht_op_info()` — 更新 VHT OP 信息

**信道组**：
- `vht40_channel_group()` — 40MHz 信道组
- `vht80_channel_group()` — 80MHz 信道组
- `vht160_channel_group()` — 160MHz 信道组
- `CheckWeatherChannel()` — 天气信道检查

**BW 转换**：
- `vht_bw_2_rf_bw()`：VHT_BW_160/8080→BW_160, VHT_BW_80→BW_80, VHT_BW_2040→BW_40
- `rf_bw_2_vht_bw()`：反向转换

**VHT BW 枚举**：
| 值 | 含义 |
|---|---|
| `VHT_BW_2040` | 20/40MHz |
| `VHT_BW_80` | 80MHz |
| `VHT_BW_160` | 160MHz |
| `VHT_BW_8080` | 80+80MHz |

**Wave 1/Wave 2 区分**：
代码中未见显式 Wave 1/Wave 2 标记，但通过以下能力字段隐式区分：
- `bfer_cap_mu` — MU Beamformer（Wave 2 特性）
- `ext_nss_bw` — Extended NSS BW
- `vht_bw_sig` — BW Signaling
- 信道宽度支持（80MHz vs 160MHz/80+80MHz）

---

## 5. Legacy 协议

**HT 配置默认值**（`config_ht.c: ht_cfg_init()`）：
```c
ht_bw = HT_BW_20;             // 默认 20MHz
ext_cha = EXTCHA_NOASSIGN;
ht_ldpc = TRUE;
ht_stbc = STBC_USE;
ht_gi = GI_400;               // Short GI 400ns
ht_protect_en = TRUE;
min_mpdu_start_space = INTERVAL_NO_RESTRICTION;
amsdu_en = TRUE;
ht40_intolerant = FALSE;
mmps = MMPS_DISABLE;
frag_thld = DEFAULT_FRAG_THLD;
len_thld = DEFAULT_RTS_LEN_THLD;
pkt_thld = DEFAULT_RTS_PKT_THLD;
ba_enable = 1;
ba_tx_wsize = BA_WIN_SZ_64;   // BA 窗口 64
ba_rx_wsize = BA_WIN_SZ_64;
```

**HT Operate 层**（`be_ht.c`）：
- `ht_oper_init()` — 从 config 初始化 ht_bw, ext_cha, ldpc, stbc, gi, frag/RTS 阈值
- `operate_loader_trx_stream()` — 根据 rx_stream 数量设置 MCSSet（1→[0], 2→[0-1], 3→[0-2], 4→[0-3]）
- `operate_loader_ht_stbc()` — STBC 设置需考虑 tx_nsts > 1（TX STBC）和 rx_nsts ≥ 1（RX STBC，HW 仅支持 1ss STBC）
- `operate_loader_ht_gi()` — GI 400ns 仅在 BW40 时同时启用 SGI20+SGI40
- `wlan_operate_update_ht_cap()` — 从 config 和 chip_cap 综合设置 HT cap
- `wlan_operate_set_ht_bw()` — 设置 HT BW，同时更新同信道其他 wdev 的 ext_cha

**HT 管理帧**（`mgmt_ht.c`）：
- `RTMPSetHT()` — 主入口：信道校验 → MCS Set → BW 设置 → TXBF → 各 wdev RTMPSetIndividualHT
- `RTMPSetIndividualHT()` — 按 apidx 设置独立 HT PHY
- `set_sta_ht_cap()` — 设置 peer HT 能力（GF/Mix 模式、BW、SGI、STBC、MCS）
- `build_ht_cap_ie()` / `build_ht_oper_ie()` — 构建 HT Cap/Op IE
- `build_bcm_ht_cap_ie()` / `build_bcm_ht_op_ie()` — Broadcom 兼容 HT IE
- `build_overlapping_bss_ie()` — Overlapping BSS IE
- `RTMPCheckHt()` / `check_ht()` — 验证 peer HT 能力
- `cal_ht_cent_ch()` — 计算HT中心信道
- `get_cent_ch_by_htinfo()` — 从 HT info 获取中心信道

**Legacy 保护**（`protection.c`）：
- `nonerp_sta_num()` — 统计 NonERP STA 数量（MODE_CCK 且已关联）
- `nonerp_protection()` — 有 NonERP STA 时启用保护（use_prot = 1）

**802.11b/g 兼容**：
- `MODE_CCK` — 802.11b 模式
- `ht_cap->HtCapInfo.CCKmodein40` — 40MHz 下的 CCK 模式（仅 2.4GHz + HT_BW_40）
- 2.4GHz 40MHz Intolerant 处理：`bForty_Mhz_Intolerant` 时强制降为 BW_20
- `ht40_intolerant` 配置项

---

## 6. 协议选择/降级逻辑

### 6.1 PhyMode 枚举

代码中使用 `WMODE_CAP_*` 宏判断 PhyMode，推断枚举层次：

| 宏 | 协议 | MODE 字段值 |
|---|---|---|
| `WMODE_CAP_BE_6G` / `WMODE_CAP_BE_5G` / `WMODE_CAP_BE_2G` | 802.11be (EHT) | `MODE_EHT` |
| `WMODE_CAP_AX_6G` / `WMODE_CAP_AX_5G` / `WMODE_CAP_AX_2G` | 802.11ax (HE) | `MODE_HE` |
| `WMODE_CAP_AC` | 802.11ac (VHT) | `MODE_VHT` |
| `WMODE_CAP_N` | 802.11n (HT) | `MODE_HTMIX` / `MODE_HTGREENFIELD` |
| `WMODE_CAP_G` | 802.11g | — |
| `WMODE_CAP_B` | 802.11b | `MODE_CCK` |
| `WMODE_CAP_A` | 802.11a | — |
| `WMODE_CAP_2G` / `WMODE_CAP_5G` / `WMODE_CAP_6G` | 频段判断 | — |

### 6.2 降级条件

**EHT 模式降级**（`eht_mode_adjust()`）：
1. 检查 `WMODE_CAP_BE(wdev->PhyMode)` — 不支持 BE 直接返回
2. 设置 peer->cap.modes 标记 EHT_24G/5G/6G_SUPPORT
3. 2.4GHz：PeerMaxBw 从 peer HE cap 获取（最大 40MHz）
4. 5GHz：PeerMaxBw = BW_160（EHT 5G 最大 160MHz）
5. 6GHz：PeerMaxBw = BW_160，若 peer 支持 `EHT_320M_6G`：
   - STA：PeerMaxBw = BW_160（STA 侧不主动升级到 320）
   - AP：PeerMaxBw = BW_320
   - 若有 EHT OP IE：从 OP control 字段读取实际 BW
6. `peer->MaxHTPhyMode.field.MODE = MODE_EHT`
7. 取 `min(PeerMaxBw, wlan_operate_get_eht_bw(wdev))` 作为最终 BW
8. 若 HE BW 已达 BW_160，不截断 EHT BW_320

**HE 模式降级**（`he_mode_adjust()`）：
1. 检查 `WMODE_CAP_AX(wdev->PhyMode)` — 不支持 AX 直接返回
2. `peer->MaxHTPhyMode.field.MODE = MODE_HE`
3. 2.4GHz：最大 BW_40（需 `SUPP_40M_CW_IN_24G_BAND`）
4. 5G/6G：BW_80 → BW_160（需 `SUPP_160M_CW`）→ BW_160（需 `SUPP_160M_8080M_CW`）
5. 6GHz：从 `peer->cap.ch_bw.he6g_ch_width` 直接获取
6. 取 `min(PeerMaxBw, he_bw_2_rf_bw(wlan_operate_get_he_bw(wdev)))`
7. 6GHz 时忽略 HT/VHT cap（`ht_vht_cap = FALSE`）

**VHT 模式降级**（`sta_vht_mode_adjust()`，在 mgmt_vht.c 中）：
- 从 peer VHT cap 获取支持的信道宽度
- 取与 `wlan_operate_get_vht_bw(wdev)` 的最小值

**HT 模式降级**（`set_sta_ht_cap()`）：
- BW = `peer_ht_cap->ChannelWidth & wlan_operate_get_ht_bw(wdev)`
- MCS 受 `mcs_bound` 限制（由 rx_stream 数量决定）
- 2.4GHz 40MHz Intolerant 时强制 BW_20

**HE BW 从 HT/VHT BW 推导**（`wlan_operate_get_he_bw()` 和 `wlan_config_get_he_bw()`）：
```c
if (ht_bw == HT_BW_20) he_bw = HE_BW_20;
if (ht_bw == HT_BW_40) {
    switch (vht_bw) {
    case VHT_BW_2040: he_bw = HE_BW_2040; break;
    case VHT_BW_80:   he_bw = HE_BW_80;   break;
    case VHT_BW_160:  he_bw = HE_BW_160;  break;
    case VHT_BW_8080: he_bw = HE_BW_8080; break;
    }
}
if (he_bw > HE_BW_2040 && WMODE_CAP_AX_2G(PhyMode))
    he_bw = HE_BW_2040;  // 2.4GHz AX 限制最大 40MHz
```

### 6.3 带宽选择

**BW 层级关系**：
```
320MHz (仅 EHT 6G) > 160MHz > 80MHz > 40MHz > 20MHz
```

**各协议 BW 枚举映射**：
| BW | HT | VHT | HE | EHT |
|---|---|---|---|---|
| 20MHz | HT_BW_20 | VHT_BW_2040* | HE_BW_20 | EHT_BW_20 |
| 40MHz | HT_BW_40 | VHT_BW_2040* | HE_BW_2040 | EHT_BW_2040 |
| 80MHz | — | VHT_BW_80 | HE_BW_80 | EHT_BW_80 |
| 160MHz | — | VHT_BW_160 | HE_BW_160 | EHT_BW_160 |
| 80+80MHz | — | VHT_BW_8080 | HE_BW_8080 | — |
| 320MHz | — | — | — | EHT_BW_320 (仅 6G) |

*VHT 中 20/40 共用 `VHT_BW_2040`，由 HT BW 区分。

**BW 设置的公共逻辑**：
1. 检查请求 BW 是否超过 cap（`cap_*_bw`），超过则降级到 cap
2. DFS Zero-Wait 模式下跳过 BW 变更
3. 通过 `phy_freq_get_cfg()` + `operate_loader_phy()` 将 BW 变更应用到硬件

---

## 7. Protection 机制

### 7.1 NonERP 保护（`protection.c`）

**机制**：
- `nonerp_sta_num(peer, peer_state)` — 当 peer 的 `MaxHTPhyMode.field.MODE == MODE_CCK`（802.11b）且已关联时，递增 BSS 的 `nonerp_sta_cnt`
- `nonerp_protection(bss_struct)` — 当 `nonerp_sta_cnt > 0` 时返回 `use_prot = 1`

**用途**：当 BSS 中存在 802.11b 非 ERP STA 时，启用保护机制（RTS/CTS、保护帧），防止 11b STA 无法理解高速帧导致碰撞。

### 7.2 HT 保护

**配置**（`config_ht.c`）：
- `ht_protect_en = TRUE` — 默认启用 HT 保护

**RTS/CTS 阈值**（`be_ht.c`）：
- `pkt_thld` — RTS 包数阈值（`DEFAULT_RTS_PKT_THLD`）
- `len_thld` — RTS 长度阈值（`DEFAULT_RTS_LEN_THLD`）
- `wlan_operate_set_rts_pkt_thld()` / `wlan_operate_set_rts_len_thld()` — 设置后调用 `HW_SET_RTS_THLD()` 更新硬件

**Fragment 阈值**：
- `frag_thld` — 分片阈值（`DEFAULT_FRAG_THLD`）
- `wlan_operate_get_frag_thld()` 被 `EXPORT_SYMBOL` 导出

### 7.3 HE TXOP Duration RTS Threshold

**配置**（`config_he.c`）：
- `txop_duration = DISABLE_TXOP_DURATION_RTS_THRESHOLD`（默认禁用，值 1023，单位 32μs）

**操作**（`be_he.c`）：
- `wlan_operate_set_he_txop_dur_rts_thld()` — 设置 TXOP Duration RTS 阈值
- `wlan_operate_get_he_txop_dur_rts_thld()` — 获取，默认返回 `MAX_TXOP_DURATION_RTS_THRESHOLD`

### 7.4 L-SIG TXOP Protection

**配置**（`be_ht.c`）：
- `wlan_operate_set_lsig_txop_protect(wdev, support)` — 设置 L-SIG TXOP 保护支持位
- 同时设置 `ht_oper.l_sig_txop` 和 `ht_cap_ie.HtCapInfo.LSIGTxopProSup`

### 7.5 Protection 与 PhyMode 的关系

- **802.11b STA 在场** → NonERP protection（`MODE_CCK` 触发）
- **HT 模式** → HT protection（`ht_protect_en`）
- **Greenfield** → 非 GF STA 在场时需保护（`non_gf_sta` 计数）
- **HE 模式** → TXOP Duration RTS Threshold 控制
- **40MHz in 2.4GHz** → 40MHz Intolerant 机制（强制降 20MHz）

---

## 8. mgmt_phy

**文件**：`mgmt_phy.c`（265 行），模块名 "Phy Elements build/process"

### 8.1 Transmit Power Envelope (TPE) IE

**`build_txpwr_envelope()`** — 入口函数：
- 非 6GHz：使用 EIRP 模式（`TX_PWR_INTERPRET_REG_CLIENT_EIRP`）
- 6GHz：使用 EIRP PSD 模式（`TX_PWR_INTERPRET_REG_CLIENT_EIRP_PSD`）

**`build_txpwr_envelope_eirp()`** — 802.11ac 定义的 EIRP 模式：
- 功率计数由 BW 决定：BW20→0, BW40→1, BW80→2, BW160/8080→3, BW320→4
- 功率值从 `txpwr_cfg` 结构获取：`local_max_txpwr_bw20/40/80/160/320`
- AFC 运行时切换为 `TX_PWR_INTERPRET_REG_CLIENT_EIRP` 并调用 `afc_update_txpwr_envelope_params()`

**`build_txpwr_envelope_eirp_psd()`** — 802.11ax 定义的 PSD 模式：
- 功率计数由 HE BW 决定：BW2040→1, BW80→2, BW160/8080→3（HE_BW_20→0 路径未直接列出但 pwr_cnt=1 对应 HE_BW_2040... 实际 BW20→1, 2040→2, 80→3, 160/8080→4）
- N 值映射：1→0, 2→1, 3→3, 4→7
- 功率值从 `txpwr->max_txpwr_psd[]` 获取
- EHT BW > HE BW 时追加 K 值额外功率项（`bw_diff > 0`）
  - K 值由 EHT BW 决定：`TXPWR_PSD_N_K_NUM_BW320/160/80/40`
- `bTpePSDsingleBW20Flag` 且 EHT_BW_320 时：`pwr_cnt = 0`（仅单 BW20 功率）
- 6GHz AFC 时复用额外项

### 8.2 BW Indication IE

**`build_bw_indication_ie()`**：
- 用于 Channel Switch Announcement
- 参数：`bw`（RF 带宽），转换为 EHT BW 并计算中心信道
- DSCB (Disabled Sub-Channel Bitmap) 支持：`csa_dis_subch_bitmap_enable`
- BW 映射：
  - BW_320 → `EHT_OP_CH_BW320`，CCFS0 = `GET_BW320_PRIM160_CENT`
  - BW_160 → `EHT_OP_CH_BW160`，CCFS0 = `GET_BW160_PRIM80_CENT`
  - BW_80 → `EHT_OP_CH_BW80`
  - BW_40 → `EHT_OP_CH_BW40`
  - BW_20 → `EHT_OP_CH_BW20`
- DSCB 使能时追加 2 字节 bitmap

---

## 9. config_basic

**文件**：`config_basic.c`（375 行），WiFi PHY Framework (WPF) 配置管理

### 9.1 配置初始化层次

```
wlan_config_init()
├── phy_cfg_init()      — PHY 层配置（频段、流数、OFDMA/MU-MIMO）
├── ht_cfg_init()       — HT 配置
├── vht_cfg_init()      — VHT 配置（DOT11_VHT_AC）
├── he_cfg_init()       — HE 配置（DOT11_HE_AX）
└── eht_cfg_init()      — EHT 配置（DOT11_EHT_BE）
```

### 9.2 WPF (WiFi PHY Framework) 分配

**`wpf_config_init(ad)`** — 为每个 wdev 分配 config 和 operate 结构：
- 数组 `ad->wpf.pf[WDEV_NUM_MAX]`，每个元素含 `conf`（`wlan_config`）和 `oper`（`wlan_operate`）
- 分配内存并调用 `wlan_config_init()`

**`wpf_init(ad)`** — 按 wdev 类型顺序分配 WPF slot：
```
优先级顺序：MBSS/STA > WDS > APCLI > SNIFFER > SERVICE(ATE)
```
- `wpf_config_acquire()` — 寻找空闲 slot，绑定 wdev
- `wpf_config_release()` — 解绑 wdev

### 9.3 Capability 查询函数

| 函数 | 返回 | 来源 |
|---|---|---|
| `wlan_config_get_asic_caps()` | `enum ASIC_CAP` | `chip_cap->asic_caps` |
| `wlan_config_get_phy_caps()` | `enum PHY_CAP` | `chip_cap->phy_caps` |
| `wlan_config_get_ppdu_caps()` | `struct ppdu_caps *` | `chip_cap->ppdu` |
| `wlan_config_get_mcs_nss_caps()` | `struct mcs_nss *` | `ad->mcs_nss` |
| `wlan_config_get_qos_caps()` | `struct qos *` | `chip_cap->qos` |
| `wlan_config_get_chip_caps()` | `struct _RTMP_CHIP_CAP *` | `hc_get_chip_cap()` |
| `wlan_config_get_asic_twt_caps()` | `BOOLEAN` | `asic_cap & fASIC_CAP_TWT` |

### 9.4 be_basic.c 中的 wlan_operate 初始化

**`wlan_operate_init(wdev)`**：
1. `phy_oper_init()` — PHY 操作层初始化
2. `ht_oper_init()` — HT 操作层初始化
3. `ht_op_status_init()` → `wlan_operate_update_ht_cap()` — 从 config 和 chip_cap 综合设置 HT cap
4. VHT 操作层初始化（仅 `WMODE_CAP_AC`）
5. HE 操作层初始化（仅 `WMODE_CAP_AX`）
6. `radio_operate_init()` — 射频操作初始化：
   - DFS Non-Occupancy 检查
   - DFS Radar State 检查
   - `operate_loader_phy()` — 加载 PHY 配置到硬件
7. `dump_ht_cap()` — 打印 HT 能力
8. Background Scan / Pre-CAC detect

**`wlan_operate_exit(wdev)`** — 逆序退出各操作层

---

## 10. 编译/运行时影响分析

### 10.1 编译宏依赖

| 宏 | 影响文件 | 效果 |
|---|---|---|
| `DOT11_EHT_BE` | be_eht.c, config_eht.c, mgmt_eht.c | 整个 EHT/WiFi7 协议层 |
| `DOT11_HE_AX` | be_he.c, bss_color.c, bcolor_ctrl.c, config_he.c, mgmt_he.c | 整个 HE/WiFi6 协议层 |
| `DOT11_VHT_AC` | be_vht.c, config_vht.c, mgmt_vht.c | 整个 VHT/WiFi5 协议层 |
| `DOT11_N_SUPPORT` | mgmt_ht.c (条件包含) | HT/WiFi4 协议层 |
| `CONFIG_AP_SUPPORT` | protection.c, bss_color.c | AP 模式功能 |
| `CONFIG_STA_SUPPORT` | bss_color.c, mgmt_vht.c | STA 模式功能 |
| `WIFI_TWT_SUPPORT` | config_he.c, mgmt_he.c | TWT 功能 |
| `CONFIG_6G_AFC_SUPPORT` | mgmt_phy.c | 6GHz AFC 功率控制 |
| `MT_DFS_SUPPORT` | be_basic.c | DFS 雷达检测 |
| `DFS_VENDOR10_CUSTOM_FEATURE` | be_basic.c | Vendor10 DFS 自定义 |
| `EHT_PARTIAL_BW_MU_MIMO_FEATURE` | mgmt_eht.c | Partial BW MU-MIMO |
| `CONFIG_RA_PHY_RATE_SUPPORT` | be_ht.c, mgmt_he.c | RA PHY 速率支持 |
| `TXBF_SUPPORT` | be_ht.c, mgmt_vht.c | TX Beamforming |
| `BCN_EXTCAP_VAR_LEN` | config_he.c | Beacon Extended Cap 可变长度 |

### 10.2 对 TL-7DR7230 v2 的影响

- MT7988 芯片支持 BE/AX/AC/N 全协议栈
- 6GHz 支持（`fPHY_CAP_6G`）决定 320MHz 是否可用
- MLO 默认禁用（`PD_MTK_MLO_V1_DISABLE`），需手动启用
- BSS Color 默认 AUTO_INIT 模式
- TWT 需 ASIC 支持（`fASIC_CAP_TWT`）

### 10.3 运行时关键路径

1. **wdev 启动**：`wpf_init()` → `wpf_config_acquire()` → `wlan_operate_init()` → `radio_operate_init()` → `operate_loader_phy()`
2. **Peer 关联**：`update_peer_he_capabilities()` / `eht_update_peer_caps()` → `he_mode_adjust()` / `eht_mode_adjust()` → BW/MCS 降级
3. **BSS Color 碰撞**：Beacon 接收 → `bss_color_collision_detect()` → `trigger_timer_callback()` → Beacon 更新
4. **信道切换**：`wlan_operate_set_*_bw()` → `phy_freq_get_cfg()` → `operate_loader_phy()` → 硬件重配

---

## 11. 排障索引

| 症状 | 可能原因 | 关键函数/文件 |
|---|---|---|
| EHT 320MHz 不工作 | 非 6GHz 模式或 chip 不支持 | `wlan_config_set_eht_bw()` (config_eht.c:380) |
| HE BW 被限制到 40MHz | 2.4GHz AX 模式 | `wlan_operate_get_he_bw()` (be_he.c:315) |
| BSS Color 频繁变更 | 邻居 AP 碰撞 | `trigger_timer_callback()` (bss_color.c:706) |
| 802.11b STA 关联后速率下降 | NonERP protection 启用 | `nonerp_protection()` (protection.c:46) |
| MLO 不工作 | `PD_MTK_MLO_V1_DISABLE` 默认禁用 | `eht_global_cfg_init()` (config_eht.c:42) |
| TPE IE 功率值错误 | BW 与功率计数不匹配 | `build_txpwr_envelope_eirp()` (mgmt_phy.c:30) |
| HT 40MHz 被强制降为 20MHz | 40MHz Intolerant 或 DFS | `RTMPSetHT()` (mgmt_ht.c:372), `radio_operate_init()` (be_basic.c:56) |
| VHT BW 超出 cap | 请求 BW > chip cap | `wlan_operate_set_vht_bw()` (be_vht.c:60) |
| EHT MCS 14 不工作 | `mcs14_disable` 配置 | `wlan_config_get_mcs14_disable()` (config_eht.c:1061) |
| Beacon 中 EHT IE 缺失 | `wdev->ap_mlo_disable` 或 MLO V1 禁用 | `eht_build_multi_link_ie()` (mgmt_eht.c:30) |
| HE OP 中 TWT Required 丢失 | TWT 支持未启用 | `build_he_op_params()` (mgmt_he.c:581) |
| BSS Color Change Announcement 不生效 | BPCC 锁获取失败 | `bcn_bpcc_op_lock()` 调用链 (bss_color.c) |
| EHT PHY cap 中 320MHz 缺失 | 非 6G 或 `fPHY_CAP_6G` 未设 | `eht_build_phy_cap()` (mgmt_eht.c:200) |
| DFS 信道 BW 变更被跳过 | Zero-Wait DFS 模式 | `wlan_operate_set_eht_bw()` (be_eht.c:43) |
| 6GHz Probe Response 继承错误 | Per-STA Profile 继承规则 | `eht_mlo_sta_profile_inheritance_rule()` (mgmt_eht.c:1459) |

---

## 附录：关键发现汇总

1. **目录拼写**：Legacy 目录名为 `leagcy`（拼写错误，应为 `legacy`），但全仓一致使用此拼写
2. **MLO 默认禁用**：`PD_MTK_MLO_V1_DISABLE(ph_dev)` 在 `eht_global_cfg_init()` 中默认调用，MLO 功能需手动启用
3. **320MHz 仅限 6GHz**：`wlan_config_set_eht_bw()` 中明确检查 `WMODE_CAP_BE_6G`，非 6G 降为 160MHz
4. **HE BW 从 HT+VHT BW 推导**：HE 层不独立设置 BW，而是从 `ht_oper.ht_bw` + `vht_oper.vht_bw` 组合推导
5. **BSS Color 支持 per-band 和 per-device 两种模式**：`BSS_COLOR_OPMODE_BAND` vs `BSS_COLOR_OPMODE_SINGLE`
6. **BPCC 机制**：所有 Beacon IE 变更（BSS Color、EDCA、MU-EDCA、HE OP）都需获取 BPCC 锁，中断上下文失败时延迟到 workqueue
7. **EHT MCS 支持到 MCS-13**：`eht_mcs_map()` 和 `peer_eht_txrx_mcs_nss()` 中处理 MCS 0-7/8-9/10-11/12-13 四组
8. **TWT 双层控制**：ASIC 能力（`fASIC_CAP_TWT`）和配置（`twt_support`）双重门控
9. **wlan_operate_get_frag_thld 被 EXPORT_SYMBOL 导出**：说明有外部模块依赖此函数
10. **EHT 5GHz 最大 160MHz**：`eht_mode_adjust()` 中 5GHz 直接设 `PeerMaxBw = BW_160`，不支持 320MHz
11. **STA 侧 EHT 320MHz 降级**：即使 peer 支持 `EHT_320M_6G`，STA 侧仍设 `PeerMaxBw = BW_160`，仅 AP 侧允许 BW_320
12. **config_eht.c 中有 EMLSR/EMLMR 完整参数集**：包括 bitmap、antnum、delay、padding、transition timeout 等，表明 MLO EMLSR/EMLMR 功能已有框架支持
13. **T2LM (TID-to-Link Mapping) 协商**：`t2lm_nego_support` 配置项存在，`eht_build_tid_to_link_map_ie()` 和 `eht_build_at2lm_ie()` 已实现
14. **bss_ops.c 是最大的非 mgmt 文件**（1928 行）：包含 BSS 扫描表完整管理、cipher 解析（WPA/WPA2/WPA3/SAE/OWE/DPP）、EHT MLD 信息存储
15. **VHT Wave 1/2 无显式区分**：通过 `bfer_cap_mu`、`ext_nss_bw`、信道宽度等能力字段隐式区分
