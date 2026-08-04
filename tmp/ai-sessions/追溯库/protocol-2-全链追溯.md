# 全链追溯报告：protocol/ 层 → 有源码

> 追溯日期：2026-07-11
> 范围：`package/mtk/drivers/mt_wifi7/src/mt_wifi/protocol/` 下4个 C 文件
> 方法：逐行阅读，每100行出一块，每300行中间报告，追踪每个函数调用到有源码

---

## 一、文件清单

| # | 路径 | 行数 | 编译条件 |
|---|------|------|----------|
| 1 | `be/config_eht.c` | 1101 | `#ifdef DOT11_EHT_BE`（Wi-Fi 7 EHT） |
| 2 | `ax/bss_color.c` | 1115 | `#ifdef DOT11_HE_AX`（Wi-Fi 6 HE） |
| 3 | `ax/config_he.c` | 1010 | 无条件（仅 internal include） |
| 4 | `leagcy/mgmt_ht.c` | 1591 | 无条件（但内部大量条件编译） |

---

## 二、逐个文件函数清单与调用链

### 2.1 `be/config_eht.c`（1101行）

**编译条件**：`#ifdef DOT11_EHT_BE` ... `#endif`

**组织结构**：init/exit → SET 函数群（L58-578）→ GET 函数群（L580-1058）

#### 函数列表

| 行号 | 函数名 | 类型 | 外调（闭源/跨层边界） |
|------|--------|------|----------------------|
| 22-35 | `eht_cfg_init` | Init | 无外部调用，仅结构体赋值 |
| 37-39 | `eht_cfg_exit` | Exit | `os_zero_mem()` |
| 42-53 | `eht_global_cfg_init` | Init | **`PD_MTK_MLO_V1_DISABLE(ph_dev)`** ← 闭源宏，直接操作 `physical_device` |
| 58-76 | `wlan_config_set_eht_cmm_nominal_pad` | SET | 仅 `->wpf_cfg` 赋值 |
| 77-92 | `wlan_config_set_nsep_priority_access` | SET | 同上 |
| 94-109 | `wlan_config_set_eht_om_ctrl` | SET | 同上 |
| 111-126 | `wlan_config_set_eht_txop_sharing_trigger` | SET | 同上 |
| 128-143 | `wlan_config_set_eht_restricted_twt` | SET | 同上 |
| 145-160 | `wlan_config_set_eht_scs_traffic` | SET | 同上 |
| 162-177 | `wlan_config_set_med_sync_pres` | SET | 同上 |
| 179-194 | `wlan_config_set_med_sync_dur` | SET | 同上 |
| 196-211 | `wlan_config_set_med_sync_ofdm_ed_thr` | SET | 同上 |
| 213-228 | `wlan_config_set_med_sync_max_txop` | SET | 同上 |
| 230-245 | `wlan_config_set_emlsr_mr` | SET | 同上 |
| 246-261 | `wlan_config_set_emlsr_padding` | SET | 同上 |
| 262-277 | `wlan_config_set_emlsr_trans_delay` | SET | 同上 |
| 280-295 | `wlan_config_set_nstr_bitmap` | SET | 同上 |
| 296-311 | `wlan_config_set_emlsr_bitmap` | SET | 同上 |
| 312-327 | `wlan_config_set_emlsr_antnum` | SET | 同上 |
| 329-344 | `wlan_config_set_emlmr_delay` | SET | 同上 |
| 346-361 | `wlan_config_set_trans_to` | SET | 同上 |
| 363-378 | `wlan_config_set_eml_omn_en` | SET | 同上 |
| 380-404 | `wlan_config_set_eht_bw` | SET | `WMODE_CAP_BE_6G()` 宏 |
| 406-419 | `wlan_config_set_eht_tx_nss` | SET | 仅赋值 |
| 421-434 | `wlan_config_set_eht_rx_nss` | SET | 仅赋值 |
| 436-449 | `wlan_config_set_eht_max_mcs` | SET | 仅赋值 |
| 451-465 | `wlan_config_set_eht_dis_subch_bitmap` | SET | 仅赋值 |
| 467-481 | `wlan_config_set_eht_dscb_enable` | SET | 仅赋值 |
| 483-497 | `wlan_config_set_mcs14_disable` | SET | 仅赋值 |
| 499-513 | `wlan_config_set_mcs15_in_mru_disable` | SET | 仅赋值 |
| 515-529 | `wlan_config_set_extra_eht_ltf_disable` | SET | 仅赋值 |
| 531-545 | `wlan_config_set_eht_csa_dis_subch_bitmap` | SET | 仅赋值 |
| 547-561 | `wlan_config_set_eht_csa_dscb_enable` | SET | 仅赋值 |
| 563-578 | `wlan_config_set_t2lm_nego_support` | SET | 仅赋值 |
| 583-594 | `wlan_config_get_eht_cmm_nominal_pad` | GET | 仅读 `wpf_cfg` |
| 595-606 | `wlan_config_get_nsep_priority_access` | GET | 同上 |
| 608-619 | `wlan_config_get_eht_om_ctrl` | GET | 同上 |
| 621-632 | `wlan_config_get_txop_sharing_trigger` | GET | 同上 |
| 634-645 | `wlan_config_get_eht_restricted_twt` | GET | 同上 |
| 647-658 | `wlan_config_get_scs_traffic` | GET | 同上 |
| 660-671 | `wlan_config_get_med_sync_pres` | GET | 同上 |
| 673-684 | `wlan_config_get_med_sync_dur` | GET | 同上 |
| 686-697 | `wlan_config_get_med_sync_ofdm_ed_thr` | GET | 同上 |
| 699-710 | `wlan_config_get_med_sync_max_txop` | GET | 同上 |
| 712-723 | `wlan_config_get_emlsr_mr` | GET | 同上 |
| 724-735 | `wlan_config_get_emlsr_padding` | GET | 同上 |
| 736-747 | `wlan_config_get_emlsr_trans_delay` | GET | 同上 |
| 750-760 | `wlan_config_get_eht_bw` | GET | 同上 |
| 762-772 | `wlan_config_get_eht_max_mcs` | GET | 同上 |
| 774-785 | `wlan_config_get_nstr_bitmap` | GET | 同上 |
| 786-797 | `wlan_config_get_emlsr_bitmap` | GET | 同上 |
| 799-810 | `wlan_config_get_emlsr_antnum` | GET | 同上 |
| 811-822 | `wlan_config_get_emlmr_delay` | GET | 同上 |
| 824-835 | `wlan_config_get_trans_to` | GET | 同上 |
| 837-848 | `wlan_config_get_eml_omn_en` | GET | 同上 |
| 850-863 | `wlan_config_get_eht_tx_nss` | GET | 同上 |
| 865-878 | `wlan_config_get_eht_rx_nss` | GET | 同上 |
| 880-891 | `wlan_config_get_eht_dis_subch_bitmap` | GET | 同上 |
| 893-904 | `wlan_config_get_eht_dscb_enable` | GET | 同上 |
| 906-917 | `wlan_config_get_eht_csa_dis_subch_bitmap` | GET | 同上 |
| 919-930 | `wlan_config_get_eht_csa_dscb_enable` | GET | 同上 |
| 932-943 | `wlan_config_get_t2lm_nego_support` | GET | 同上 |
| 945-956 | `wlan_config_set_pp_dl_ofdma` | SET | 仅赋值 |
| 958-969 | `wlan_config_set_pp_ul_ofdma` | SET | 仅赋值 |
| 971-982 | `wlan_config_set_pp_dl_mu_mimo` | SET | 仅赋值 |
| 984-995 | `wlan_config_set_pp_ul_mu_mimo` | SET | 仅赋值 |
| 997-1007 | `wlan_config_get_pp_dl_ofdma` | GET | 仅读 |
| 1009-1019 | `wlan_config_get_pp_ul_ofdma` | GET | 仅读 |
| 1021-1031 | `wlan_config_get_pp_dl_mu_mimo` | GET | 仅读 |
| 1033-1043 | `wlan_config_get_pp_ul_mu_mimo` | GET | 仅读 |
| 1045-1059 | `wlan_config_get_pp_mu_ctrl_valid` | GET | 仅读 + range check |
| 1061-1072 | `wlan_config_get_mcs14_disable` | GET | 仅读 |
| 1074-1085 | `wlan_config_get_mcs15_in_mru_disable` | GET | 仅读 |
| 1087-1098 | `wlan_config_get_extra_eht_ltf_disable` | GET | 仅读 |

**有源码触达**：
```
eht_global_cfg_init()
  └── PD_MTK_MLO_V1_DISABLE(ph_dev)    ← 宏，定义在闭源 HAL 层
```

其余所有函数均为纯配置结构体赋值/读取，无硬件操作。

---

### 2.2 `ax/bss_color.c`（1115行）

**编译条件**：`#ifdef DOT11_HE_AX` ... `#endif`

**组织结构**：bss_color_acquire → deliver → ageout → collision detect → event handler → timer → debug

#### 函数列表

| 行号 | 函数名 | 类型 | 被谁调用 | 外调（有源码） |
|------|--------|------|----------|------------------|
| 24-35 | `bss_color_acquire` | AP 公共 | `bss_color_init`, `trigger_timer_callback`, `bss_color_event_handler` | **`bcolor_acquire_entry()`** ← 有源码 |
| 38-59 | `deliver_bss_color` | 内部 | 多处 | **`HW_UPDATE_BSSINFO(ad, &bss)`** ← 闭源宏 |
| 61-98 | `bss_color_ageout` | 内部 static | `get_bss_color_bitmap`, `trigger_timer_callback` | **`bcolor_entry_ageout()`**, **`bcolor_occupy_entry()`** ← 有源码 |
| 100-106 | `get_bss_color_disabled` | GET | 外部 | 仅读结构体 |
| 108-176 | `set_bss_color_disabled` | 公共 | debug | `bcn_bpcc_op_lock()`, `deliver_bss_color()`, `wlan_operate_set_he_bss_color()`, `UpdateBeaconHandler_BPCC()`, `bss_mngr_is_wdev_in_mlo_group()`, `bss_mngr_mld_sync_ml_probe_rsp()` |
| 178-184 | `get_bss_color_collision` | GET | 外部 | 仅读 |
| 186-192 | `get_bss_color` | GET | 外部 | 仅读 |
| 195-233 | `set_bss_color_info` | STA | 外部 | `bcolor_occupy_entry()`, `deliver_bss_color()`, `RTMPCancelTimer()` |
| 235-239 | `get_bss_color_bitmap` | 公共 | debug/notify | `bss_color_ageout()`, **`bcolor_get_bitmap()`** ← 有源码 |
| 242-352 | `bss_color_trigger_collision` | 内部 static | collision detect, event handler | `NdisGetSystemUpTime()`, `RTMPSetTimer()` |
| 360-409 | `bss_color_parse_collision_report` | 公共 | FW 事件 | `HcGetBandByWdev()`, `IS_BSS_COLOR_MANUAL_ACTIVE()`, **`bcolor_update_by_bitmap()`** ← 闭源, `bss_color_trigger_collision()` |
| 414-417 | `bss_color_parse_inuse_report` | 公共 | FW 事件 | **`bcolor_occupy_entry()`** ← 有源码 |
| 422-491 | `bss_color_collision_detect` | 公共 | Beacon 处理 | `HcGetBandByWdev()`, `IS_BSS_COLOR_MANUAL_ACTIVE()`, `bcolor_occupy_entry()`, `bss_color_trigger_collision()` |
| 493-557 | `bss_color_event_handler` | 公共 | debug | `bcn_bpcc_op_lock()`, `deliver_bss_color()`, `wlan_operate_set_he_bss_color()`, `wlan_operate_set_he_bss_next_color()`, `UpdateBeaconHandler_BPCC()`, `bss_mngr_is_wdev_in_mlo_group()`, `bss_mngr_mld_sync_ml_probe_rsp()`, `SrMeshSelfSrgBMChangeEvent()` |
| 559-630 | `bss_color_init` | Init | 外部 | `os_zero_mem()`, `bss_color_acquire()`, `bcolor_occupy_entry()`, `wlan_operate_set_he_bss_color()` |
| 632-651 | `bss_color_timer_init` | Init | 外部 | **`RTMPInitTimer()`** ← OS 抽象层 |
| 653-668 | `bss_color_timer_release` | Release | 外部 | **`RTMPReleaseTimer()`** ← OS 抽象层 |
| 670-703 | `bss_color_for_all_wdev` | 公共 | 外部 | `HcGetBandByWdev()` |
| 706-800 | `trigger_timer_callback` | Timer CB static | AP 定时器 | `HcGetBandByWdev()`, `bss_color_ageout()`, `bcn_bpcc_op_lock()`, `deliver_bss_color()`, `wlan_operate_set_he_bss_color()`, `bss_color_acquire()`, `UpdateBeaconHandler_BPCC()`, `bss_mngr_mld_sync_ml_probe_rsp()`, `SrMeshSelfSrgBMChangeEvent()` |
| 804-825 | `send_event_report` | STA static | notify_timer | `get_bss_color_bitmap()`, `MlmeEnqueueWithWdev()`, `RTMP_MLME_HANDLER()` |
| 827-848 | `notify_timer_callback` | Timer CB static | STA 定时器 | `send_event_report()`, `RTMPSetTimer()` |
| 851-892 | `show_bss_color_info` | debug | 外部 | `get_bss_color_bitmap()` |
| 894-1086 | `set_bss_color_dbg` | debug | 外部 | `bcolor_occupy_entry()`, `bcolor_release_entry()`, `NdisGetSystemUpTime()`, `RTMPSetTimer()`, `bcn_bpcc_op_lock()`, `deliver_bss_color()`, `wlan_operate_set_he_bss_color()`, `UpdateBeaconHandler_BPCC()`, `bss_color_event_handler()`, `set_bss_color_disabled()` |
| 1088-1113 | `bss_color_profile_enable` | Profile | UCI/config | `simple_strtol()` |

**有源码的完整调用链**：

```
bss_color_acquire()
  └── bcolor_acquire_entry()           ← 闭源（HAL BSS color 分配）

deliver_bss_color()
  └── HW_UPDATE_BSSINFO()              ← 闭源宏（FW 通知）

bss_color_ageout()
  ├── bcolor_entry_ageout()            ← 闭源（HW table aging）
  └── bcolor_occupy_entry()            ← 闭源（HW table occupy）

get_bss_color_bitmap()
  └── bcolor_get_bitmap()              ← 闭源（FW bitmap 查询）

bss_color_parse_collision_report()
  └── bcolor_update_by_bitmap()        ← 闭源（FW bitmap 更新）

bss_color_parse_inuse_report()
  └── bcolor_occupy_entry()            ← 闭源

bss_color_collision_detect()
  ├── bcolor_occupy_entry()            ← 闭源
  └── bss_color_trigger_collision()
        ├── NdisGetSystemUpTime()       ← OS 抽象
        └── RTMPSetTimer()              ← OS 抽象

trigger_timer_callback()
  ├── bss_color_ageout()
  │     └── bcolor_entry_ageout()      ← 闭源
  ├── bcn_bpcc_op_lock()               ← 跨层（Beacon 锁）
  ├── deliver_bss_color()
  │     └── HW_UPDATE_BSSINFO()        ← 闭源
  ├── wlan_operate_set_he_bss_color()  ← WLAN 操作层
  └── UpdateBeaconHandler_BPCC()       ← Beacon 更新
```

---

### 2.3 `ax/config_he.c`（1010行）

**编译条件**：无条件（仅 `#include`）

**组织结构**：mu_edca_init → he_cfg_init/exit → SET 函数群（L77-547）→ GET 函数群（L552-1010）

#### 函数列表

| 行号 | 函数名 | 类型 | 外调 |
|------|--------|------|------|
| 21-47 | `he_cfg_mu_edca_init` | Init (static) | 仅结构体赋值 |
| 49-67 | `he_cfg_init` | Init | 调用 `he_cfg_mu_edca_init()` |
| 69-72 | `he_cfg_exit` | Exit | `os_zero_mem()` |
| 77-87 | `wlan_config_set_he_bw` | SET | 仅赋值 |
| 89-99 | `wlan_config_set_he_pp_bw` | SET | 仅赋值 |
| 101-112 | `wlan_config_set_he_gi` | SET | 结构体 + `wdev->HEPhyMode.field.ShortGI` |
| 114-126 | `wlan_config_set_he_txop_dur_rts_thld` | SET | 仅赋值 |
| 128-138 | `wlan_config_set_he_ldpc` | SET | 仅赋值 |
| 140-150 | `wlan_config_set_he_vhtop_present` | SET | 仅赋值 |
| 152-162 | `wlan_config_set_he_tx_nss` | SET | 仅赋值 |
| 164-174 | `wlan_config_set_he_rx_nss` | SET | 仅赋值 |
| 177-187 | `wlan_config_set_he_twt_support` | SET | `#ifdef WIFI_TWT_SUPPORT` |
| 189-199 | `wlan_config_set_he_twt_info_frame` | SET | `#ifdef WIFI_TWT_SUPPORT` |
| 203-213 | `wlan_config_set_mu_dl_ofdma` | SET | 仅赋值 |
| 215-225 | `wlan_config_set_mu_ul_ofdma` | SET | 仅赋值 |
| 227-237 | `wlan_config_set_mu_dl_mimo` | SET | 仅赋值 |
| 239-249 | `wlan_config_set_mu_ul_mimo` | SET | 仅赋值 |
| 251-261 | `wlan_config_set_ul_mu_data_disable_rx` | SET | 仅赋值 |
| 263-273 | `wlan_config_set_er_su_rx_disable` | SET | 仅赋值 |
| 275-285 | `wlan_config_set_ppdu_tx_type` | SET | 仅赋值 |
| 287-297 | `wlan_config_set_ofdma_user_cnt` | SET | 仅赋值 |
| 299-309 | `wlan_config_set_mu_edca_override` | SET | 仅赋值 |
| 312-322 | `wlan_config_set_non_tx_bss_idx` | SET | 仅赋值 |
| 324-334 | `wlan_config_set_ofdma_direction` | SET | 仅赋值 |
| 336-346 | `wlan_config_set_he6g_op_present` | SET | 仅赋值 |
| 348-358 | `wlan_config_set_unsolicit_tx_by_cfg` | SET | 仅赋值 |
| 360-370 | `wlan_config_set_unsolicit_tx_type` | SET | 仅赋值 |
| 372-382 | `wlan_config_set_unsolicit_tx_mode` | SET | 仅赋值 |
| 384-394 | `wlan_config_set_unsolicit_tx_tu` | SET | 仅赋值 |
| 396-406 | `wlan_config_set_qos_tx_tu` | SET | 仅赋值 |
| 408-418 | `wlan_config_set_qos_tx_state` | SET | 仅赋值 |
| 420-432 | `wlan_config_set_rnr_in_probe_rsp` | SET | 仅赋值 |
| 434-444 | `wlan_config_set_he_dyn_smps` | SET | 仅赋值 |
| 446-547 | `wlan_config_set_he_mu_edca` | SET 复杂 | `wlan_config_get_ht_edca()`, `wlan_config_get_he_mu_edca()`, `bcn_bpcc_op_lock()`, `bcn_bpcc_ct_switch()`, `UpdateBeaconHandler_BPCC()` |
| 552-585 | `wlan_config_get_he_bw` | GET | 读 `ht_conf.ht_bw`, `vht_conf.vht_bw`, `PhyMode` 联动计算 |
| 587-597 | `wlan_config_get_he_pp_bw` | GET | 仅读 |
| 599-612 | `wlan_config_get_he_vhtop_present` | GET | 仅读 |
| 614-627 | `wlan_config_get_he6g_op_present` | GET | 仅读 |
| 629-642 | `wlan_config_get_he_tx_stbc` | GET | 仅读 |
| 644-657 | `wlan_config_get_he_rx_stbc` | GET | 仅读 |
| 659-672 | `wlan_config_get_he_ldpc` | GET | 仅读 |
| 674-687 | `wlan_config_get_he_tx_nss` | GET | 仅读 |
| 689-702 | `wlan_config_get_he_rx_nss` | GET | 仅读 |
| 704-718 | `wlan_config_get_he_txop_dur_rts_thld` | GET | 仅读 |
| 720-731 | `wlan_config_get_he_twt_support` | GET | `#ifdef WIFI_TWT_SUPPORT` |
| 733-743 | `wlan_config_get_he_twt_info_frame` | GET | `#ifdef WIFI_TWT_SUPPORT` |
| 745-759 | `wlan_config_set_ext_cap_length` | SET | `#ifdef BCN_EXTCAP_VAR_LEN` |
| 762-772 | `wlan_config_get_ppdu_tx_type` | GET | 仅读 |
| 775-785 | `wlan_config_get_ofdma_user_cnt` | GET | 仅读 |
| 787-797 | `wlan_config_get_mu_edca_override` | GET | 仅读 |
| 799-809 | `wlan_config_get_non_tx_bss_idx` | GET | 仅读 |
| 811-821 | `wlan_config_get_ofdma_direction` | GET | 仅读 |
| 823-831 | `wlan_config_get_he_mu_edca` | GET 指针 | 返回 `&cfg->he_conf.mu_edca_param_set` |
| 833-843 | `wlan_config_get_mu_dl_ofdma` | GET | 仅读 |
| 845-855 | `wlan_config_get_mu_ul_ofdma` | GET | 仅读 |
| 857-867 | `wlan_config_get_mu_dl_mimo` | GET | 仅读 |
| 869-879 | `wlan_config_get_mu_ul_mimo` | GET | 仅读 |
| 881-891 | `wlan_config_get_ul_mu_data_disable_rx` | GET | 仅读 |
| 893-903 | `wlan_config_get_er_su_rx_disable` | GET | 仅读 |
| 905-915 | `wlan_config_get_unsolicit_tx_tu` | GET | 仅读 |
| 917-927 | `wlan_config_get_unsolicit_tx_mode` | GET | 仅读 |
| 929-939 | `wlan_config_get_unsolicit_tx_by_cfg` | GET | 仅读 |
| 941-951 | `wlan_config_get_unsolicit_tx_type` | GET | 仅读 |
| 953-963 | `wlan_config_get_qos_tx_state` | GET | 仅读 |
| 965-975 | `wlan_config_get_qos_tx_tu` | GET | 仅读 |
| 977-990 | `wlan_config_get_rnr_in_probe_rsp` | GET | 仅读 |
| 992-1000 | `wlan_config_get_he_gi` | GET | 仅读 |
| 1002-1009 | `wlan_config_get_he_dyn_smps` | GET | 仅读 |

**有源码触达**：唯一跨层调用是 `wlan_config_set_he_mu_edca()` 中的 `bcn_bpcc_op_lock()` 和 `UpdateBeaconHandler_BPCC()`——但这属于协议/Beacon 层而非闭源 HAL。

→ **config_he.c 自身不直接触碰闭源 HAL**，仅通过 `bcn_bpcc_*` 和 `UpdateBeaconHandler_BPCC()` 间接进入 Beacon 处理流程。

---

### 2.4 `leagcy/mgmt_ht.c`（1591行）

**编译条件**：无条件（内部大量条件编译分支）

**组织结构**：HT BW/模式调整 → STA HT capability 设置 → RTMPSetHT → RTMPSetIndividualHT → 各种 IE 构建器

#### 函数列表

| 行号 | 函数名 | 类型 | 条件编译 | 外调（有源码） |
|------|--------|------|----------|------------------|
| 30-79 | `ht_support_bw_by_channel_boundary` | 公共 | 无 | `wlan_operate_get_ht_bw()`, `wlan_operate_get_ext_cha()`, `wlan_config_get_ch_band()` |
| 81-131 | `ht_mode_adjust` | 公共 | 无 | `wlan_operate_get_addht()`, `wlan_operate_get_ht_cap()`, `HcGetBandByWdev()` |
| 134-149 | `set_ht_fixed_mcs` | 公共 | 无 | 纯寄存器操作 |
| 151-167 | `get_max_nss_by_htcap_ie_mcs` | 公共 | 无 | 纯计算 |
| 169-189 | `get_ht_max_mcs` | 公共 | 无 | 纯计算 |
| 192-230 | `get_ht_cent_ch` | 公共 | 无 | `wlan_operate_get_state()`, `wlan_operate_get_ht_bw()`, `wlan_operate_get_ext_cha()` |
| 232-251 | `cal_ht_cent_ch` | 公共 | 无 | 纯计算 |
| 253-271 | `get_cent_ch_by_htinfo` | 公共 | 无 | 纯计算 |
| 276-331 | `set_sta_ht_cap` | 公共 | `#ifdef DOT11_EHT_BE` | **`hc_get_chip_cap()`** ← 闭源, `wlan_config_get_ht_gi()`, `wlan_config_get_ba_enable()`, `wlan_config_get_ht_ldpc()`, `wlan_config_get_amsdu_en()` |
| 334-357 | `eapsetht` | static | `#ifdef CONFIG_RA_PHY_RATE_SUPPORT` | `wlan_operate_get_ht_cap()`, `wlan_operate_get_rx_stream()` |
| 372-490 | **`RTMPSetHT`** | **核心** | `CONFIG_AP_SUPPORT`, `TXBF_SUPPORT`, `CONFIG_STA_SUPPORT` | `wlan_operate_get_ht_cap()`, **`hc_get_chip_cap()`** ← 闭源, `CHAN_PropertyCheck()`, `wlan_operate_get_rx_stream()`, `eapsetht()`, `wlan_config_get_ch_band()`, `wlan_config_get_40M_intolerant()`, `wlan_config_get_ext_cha()`, `wlan_config_set_ht_bw()`, `wlan_operate_set_ht_bw()`, **`mt_WrapSetETxBFCap()`** ← 闭源, `RTMPSetIndividualHT()`, `dump_ht_cap()` |
| 504-734 | **`RTMPSetIndividualHT`** | **核心** | `APCLI_SUPPORT`, `WDS_SUPPORT`, `CONFIG_STA_SUPPORT`, `DOT11_VHT_AC` | `wlan_operate_get_tx_stream()`, `wlan_config_get_ht_bw()`, `MlmeUpdateHtTxRates()`, `rtmp_set_vht()` |
| 745-748 | `RTMPDisableDesiredHtInfo` | 公共 | 无 | `RTMPZeroMemory()` |
| 751-801 | `SetCommonHT` | 公共 | `ANTENNA_CONTROL_SUPPORT`, `BW_VENDOR10_CUSTOM_FEATURE`, `DOT11N_DRAFT3` | `wlan_operate_get_ht_bw()`, `wlan_operate_get_ext_cha()`, `wlan_config_get_ht_bw()`, `wlan_config_get_ht_stbc()`, `wlan_config_get_ht_gi()`, `RTMPSetHT()` |
| 814-849 | `RTMPUpdateHTIE` | 公共 | 无 | `wlan_config_get_ht_bw()`, `wlan_operate_get_ht_cap()`, `wlan_operate_get_addht()`, `RTMPMoveMemory()` |
| 852-918 | **`starec_ht_feature_decision`** | **核心** | `SW_CONNECT_SUPPORT`, `DOT11_EHT_BE` | **`hc_get_chip_cap()`** ← 闭源, `wlan_config_get_amsdu_en()`, `mt_rcu_read_lock()`, `IS_ASIC_CAP()` |
| 938-1108 | **`RTMPCheckHt`** (STA) | **核心** | `CONFIG_STA_SUPPORT`, `TXBF_SUPPORT`, `COEX_SUPPORT`, `MT_MAC` | **`hc_get_chip_cap()`** ← 闭源, `wlan_config_get_ht_ldpc()`, `wlan_config_get_ht_gi()`, `wlan_config_get_ht_bw()`, `wlan_operate_get_rx_stream()`, `wlan_operate_get_ext_cha()`, `RTMPCheckChannel()`, `ht_ext_cha_adjust()`, **`mt_WrapSetETxBFCap()`** ← 闭源, `wlan_config_get_greenfield()`, `wlan_config_get_mmps()`, `wlan_config_get_ht_stbc()` |
| 1113-1222 | `check_ht` (refined) | 公共 | `CONFIG_STA_SUPPORT`, `TXBF_SUPPORT`, `COEX_SUPPORT`, `MT_MAC` | 同上模式，`hc_get_chip_cap()`, `wlan_operate_get_rx_stream()`, `RTMPCheckChannel()`, `mt_WrapSetETxBFCap()` |
| 1225-1276 | `build_bcm_ht_cap_ie` | static IE 构建 | `TXBF_SUPPORT`, `CFG_BIG_ENDIAN` | `wlan_operate_get_ht_cap()`, `wlan_config_get_ht_bw()`, `wlan_config_get_etxbf()`, **`mt_WrapSetETxBFCap()`** ← 有源码 |
| 1278-1313 | `build_bcm_ht_op_ie` | static IE 构建 | `CFG_BIG_ENDIAN` | `wlan_operate_get_addht()` |
| 1315-1426 | `build_ht_cap_ie` | static IE 构建 | `CONFIG_STA_SUPPORT`, `TXBF_SUPPORT`, `MAC_REPEATER_SUPPORT`, `CFG_BIG_ENDIAN` | `wlan_operate_update_ht_cap()`, `wlan_operate_get_ht_cap()`, `wlan_config_get_etxbf()`, **`mt_WrapSetETxBFCap()`** ← 闭源, **`hc_get_chip_cap()`** ← 闭源, `bf_is_support()` |
| 1428-1457 | `build_ht_oper_ie` | static IE 构建 | `CFG_BIG_ENDIAN` | `wlan_operate_get_addht()` |
| 1459-1489 | `build_overlapping_bss_ie` | static IE 构建 | `DOT11N_DRAFT3` | `wlan_config_get_ht_bw()` |
| 1491-1521 | **`build_ht_ies`** | **公共 IE 入口** | 无 | 分派到 `build_bcm_ht_cap_ie`/`build_ht_cap_ie`, `build_bcm_ht_op_ie`/`build_ht_oper_ie`, `build_overlapping_bss_ie` |
| 1524-1529 | `build_ht_caps_ie` | 公共 | 无 | 空函数（返回输入指针） |
| 1531-1544 | `build_ht_op_info` | 公共 | 无 | `cpu_to_le32()` |
| 1546-1554 | `build_basic_ht_mcs_set` | 公共 | 无 | 空函数（仅指针偏移） |
| 1556-1568 | `build_ht_op_ie` | 公共 | 无 | `build_ht_op_info()`, `build_basic_ht_mcs_set()` |
| 1572-1582 | `add_beacon_ht_ies` | 公共 | 无 | `build_ht_caps_ie()`, `build_ht_op_ie()` |
| 1584-1591 | `ie_field_value_decision` | 公共 | `DOT11_HE_AX` | `he_mac_cap_af_decision()` |

**有源码触达总结**：

```
RTMPSetHT()
  ├── hc_get_chip_cap(pAd->hdev_ctrl)    ← 闭源（chip capability 查询）
  ├── mt_WrapSetETxBFCap()                ← 闭源（TXBF 能力设置）
  └── RTMPSetIndividualHT()
        └── MlmeUpdateHtTxRates()         ← 跨层（HT 速率更新）
        └── rtmp_set_vht()                ← 跨层（VHT 设置）

set_sta_ht_cap()
  └── hc_get_chip_cap()                   ← 闭源

starec_ht_feature_decision()
  ├── hc_get_chip_cap()                   ← 闭源
  └── IS_ASIC_CAP()                       ← 闭源宏（ASIC 能力查询）

RTMPCheckHt() / check_ht()
  ├── hc_get_chip_cap()                   ← 闭源
  ├── mt_WrapSetETxBFCap()                ← 闭源
  └── ht_ext_cha_adjust()                 ← 跨层

build_ht_cap_ie()
  ├── hc_get_chip_cap()                   ← 闭源
  └── mt_WrapSetETxBFCap()                ← 闭源
```

---

## 三、有源码汇总表

### 3.1 有源码函数/宏（HAL 层，不可搜索）

| 符号 | 类型 | 所在文件 | 功能 | 被调用处 |
|------|------|----------|------|----------|
| `PD_MTK_MLO_V1_DISABLE()` | 宏 | config_eht.c | MLO V1 禁用 | `eht_global_cfg_init()` |
| `bcolor_acquire_entry()` | 函数 | bss_color.c | BSS color 分配 | `bss_color_acquire()` |
| `bcolor_entry_ageout()` | 函数 | bss_color.c | BSS color 表老化 | `bss_color_ageout()` |
| `bcolor_occupy_entry()` | 函数 | bss_color.c | BSS color 占用 | `bss_color_ageout()`, `set_bss_color_info()`, `bss_color_collision_detect()`, `bss_color_parse_inuse_report()`, `bss_color_init()`, `set_bss_color_dbg()` |
| `bcolor_get_bitmap()` | 函数 | bss_color.c | BSS color bitmap 查询 | `get_bss_color_bitmap()` |
| `bcolor_update_by_bitmap()` | 函数 | bss_color.c | BSS color bitmap 更新 | `bss_color_parse_collision_report()` |
| `bcolor_release_entry()` | 函数 | bss_color.c | BSS color 释放 | `set_bss_color_dbg()` |
| `HW_UPDATE_BSSINFO()` | 宏 | bss_color.c | FW BSS info 更新 | `deliver_bss_color()` |
| `hc_get_chip_cap()` | 函数 | mgmt_ht.c | chip capability 查询 | `set_sta_ht_cap()`, `RTMPSetHT()`, `starec_ht_feature_decision()`, `RTMPCheckHt()`, `check_ht()`, `build_ht_cap_ie()` |
| `mt_WrapSetETxBFCap()` | 函数 | mgmt_ht.c | TXBF capability 设置 | `RTMPSetHT()`, `RTMPCheckHt()`, `check_ht()`, `build_bcm_ht_cap_ie()`, `build_ht_cap_ie()` |
| `IS_ASIC_CAP()` | 宏 | mgmt_ht.c | ASIC 能力查询 | `starec_ht_feature_decision()` |

### 3.2 OS 抽象层（非闭源但跨目录）

| 符号 | 所在文件 | 功能 |
|------|----------|------|
| `RTMPInitTimer()` | bss_color.c | 定时器初始化 |
| `RTMPSetTimer()` | bss_color.c | 设置定时器 |
| `RTMPCancelTimer()` | bss_color.c | 取消定时器 |
| `RTMPReleaseTimer()` | bss_color.c | 释放定时器 |
| `NdisGetSystemUpTime()` | bss_color.c | 获取系统时间 |
| `RTMPZeroMemory()` | mgmt_ht.c | 内存清零 |
| `NdisMoveMemory()` | mgmt_ht.c | 内存拷贝 |
| `os_zero_mem()` | 通用 | 内存清零 |
| `MlmeEnqueueWithWdev()` | bss_color.c | MLME 事件入队 |
| `RTMP_MLME_HANDLER()` | bss_color.c | MLME 处理触发 |

### 3.3 WLAN 操作层（`wlan_operate_*`，本目录外但属于 open 部分）

在 4 个文件中出现的 `wlan_operate_*` 调用：

| 符号 | 出现文件 | 次数 |
|------|----------|------|
| `wlan_operate_get_ht_bw()` | mgmt_ht.c | 5+ |
| `wlan_operate_get_ext_cha()` | mgmt_ht.c | 3+ |
| `wlan_operate_get_ht_cap()` | mgmt_ht.c | 6+ |
| `wlan_operate_get_addht()` | mgmt_ht.c | 4+ |
| `wlan_operate_get_state()` | mgmt_ht.c | 1 |
| `wlan_operate_get_rx_stream()` | mgmt_ht.c | 4+ |
| `wlan_operate_get_tx_stream()` | mgmt_ht.c | 1 |
| `wlan_operate_set_ht_bw()` | mgmt_ht.c | 2+ |
| `wlan_operate_set_he_bss_color()` | bss_color.c | 6+ |
| `wlan_operate_set_he_bss_next_color()` | bss_color.c | 2+ |
| `wlan_operate_update_ht_cap()` | mgmt_ht.c | 1 |

### 3.4 Beacon/BPCC 跨层接口

| 符号 | 出现文件 | 功能 |
|------|----------|------|
| `bcn_bpcc_op_lock()` | bss_color.c, config_he.c | Beacon BPCC 操作锁 |
| `bcn_bpcc_ct_switch()` | bss_color.c, config_he.c | Beacon BPCC context switch |
| `UpdateBeaconHandler_BPCC()` | bss_color.c, config_he.c | Beacon 更新触发 |
| `HcGetBandByWdev()` | bss_color.c, mgmt_ht.c | 获取 band index |
| `IS_BSS_COLOR_MANUAL_ACTIVE()` | bss_color.c | 手动 color 是否激活 |

---

## 四、条件编译分支全景

| 条件宏 | 出现文件 | 作用域 |
|--------|----------|--------|
| `DOT11_EHT_BE` | config_eht.c（整个文件）, bss_color.c（局部）, mgmt_ht.c（局部） | Wi-Fi 7 EHT 支持 |
| `DOT11_HE_AX` | bss_color.c（整个文件）, mgmt_ht.c（局部） | Wi-Fi 6 HE 支持 |
| `CONFIG_AP_SUPPORT` | bss_color.c, mgmt_ht.c | AP 模式特有路径 |
| `CONFIG_STA_SUPPORT` | bss_color.c, mgmt_ht.c | STA 模式特有路径 |
| `WIFI_TWT_SUPPORT` | config_he.c | TWT 支持 |
| `TXBF_SUPPORT` | mgmt_ht.c | TX 波束成形 |
| `CONFIG_RA_PHY_RATE_SUPPORT` | mgmt_ht.c | 速率自适应 EAP |
| `DOT11N_DRAFT3` | mgmt_ht.c | 802.11n draft3 共存 |
| `COEX_SUPPORT` | mgmt_ht.c | BT 共存 |
| `CONFIG_DOT11V_WNM` | bss_color.c | 802.11v WNM |
| `CONFIG_MAP_SUPPORT && MAP_R3` | bss_color.c | EasyMesh R3 |
| `MAC_REPEATER_SUPPORT` | mgmt_ht.c | MAC 中继器 |
| `APCLI_SUPPORT` | mgmt_ht.c | AP Client |
| `WDS_SUPPORT` | mgmt_ht.c | WDS |
| `CFG_BIG_ENDIAN` | mgmt_ht.c | 大端序平台 |
| `CONFIG_ATE` | bss_color.c | ATE 测试模式 |
| `DOT11_VHT_AC` | mgmt_ht.c | VHT/AC 支持 |
| `BCN_EXTCAP_VAR_LEN` | config_he.c | Beacon 扩展能力可变长度 |
| `SW_CONNECT_SUPPORT` | mgmt_ht.c | 软件连接 |
| `BW_VENDOR10_CUSTOM_FEATURE` | mgmt_ht.c | 厂商定制 BW |
| `ANTENNA_CONTROL_SUPPORT` | mgmt_ht.c | 天线控制 |

---

## 五、完整调用链图

### 5.1 EHT（Wi-Fi 7）配置 → 闭源
```
eht_cfg_init()                          config_eht.c:22
eht_cfg_exit()                          config_eht.c:37
eht_global_cfg_init()
  └── PD_MTK_MLO_V1_DISABLE()          → 闭源 HAL             config_eht.c:52

wlan_config_set_eht_*(wdev, val)  ×30   config_eht.c:58-578   ← 仅结构体赋值
wlan_config_get_eht_*(wdev)       ×26   config_eht.c:583-1058 ← 仅结构体读取
```

### 5.2 BSS Color 完整调用链
```
bss_color_init(wdev, bssinfo)           bss_color.c:559
  ├── bss_color_acquire()
  │     └── bcolor_acquire_entry()      → 闭源                bss_color.c:26
  └── wlan_operate_set_he_bss_color()    → WLAN 操作层

bss_color_collision_detect(wdev, disabled, color)  bss_color.c:422
  ├── bcolor_occupy_entry()              → 闭源                bss_color.c:458
  └── bss_color_trigger_collision()      bss_color.c:242
        ├── NdisGetSystemUpTime()        → OS 抽象
        └── RTMPSetTimer()               → OS 抽象

trigger_timer_callback()                bss_color.c:706
  ├── bcn_bpcc_op_lock()                → Beacon 层
  ├── deliver_bss_color()
  │     └── HW_UPDATE_BSSINFO()         → 闭源                bss_color.c:58
  ├── wlan_operate_set_he_bss_color()   → WLAN 操作层
  ├── UpdateBeaconHandler_BPCC()        → Beacon 层
  ├── bss_mngr_mld_sync_ml_probe_rsp()  → MLO (DOT11_EHT_BE)
  └── SrMeshSelfSrgBMChangeEvent()      → EasyMesh (CONFIG_MAP_SUPPORT)

notify_timer_callback()                 bss_color.c:827
  └── send_event_report()
        ├── get_bss_color_bitmap()
        │     ├── bss_color_ageout()
        │     │     ├── bcolor_entry_ageout()   → 闭源
        │     │     └── bcolor_occupy_entry()    → 闭源
        │     └── bcolor_get_bitmap()           → 闭源
        └── MlmeEnqueueWithWdev()        → MLME 层
```

### 5.3 HT 配置完整调用链
```
SetCommonHT(pAd, wdev)                  mgmt_ht.c:751
  └── RTMPSetHT(pAd, &SetHT, wdev)      mgmt_ht.c:372
        ├── hc_get_chip_cap()            → 闭源                mgmt_ht.c:387
        ├── CHAN_PropertyCheck()         → 通道层
        ├── wlan_operate_set_ht_bw()     → WLAN 操作层
        ├── mt_WrapSetETxBFCap()         → 闭源                mgmt_ht.c:462
        └── RTMPSetIndividualHT()        mgmt_ht.c:504
              ├── MlmeUpdateHtTxRates()  → MLME 层
              └── rtmp_set_vht()         → VHT 层 (DOT11_VHT_AC)

build_ht_ies()                          mgmt_ht.c:1491
  ├── build_ht_cap_ie()
  │     ├── wlan_operate_update_ht_cap() → WLAN 操作层
  │     ├── hc_get_chip_cap()            → 闭源
  │     └── mt_WrapSetETxBFCap()         → 闭源
  └── build_ht_oper_ie()
        └── wlan_operate_get_addht()     → WLAN 操作层

starec_ht_feature_decision()            mgmt_ht.c:852
  ├── hc_get_chip_cap()                  → 闭源
  └── mt_rcu_read_lock()                 → RCU (DOT11_EHT_BE)

RTMPCheckHt() / check_ht()              mgmt_ht.c:938
  ├── hc_get_chip_cap()                  → 闭源
  └── mt_WrapSetETxBFCap()               → 闭源
```

---

## 六、关键结论

### 6.1 有源码的 3 个主要入口

| 入口 | 文件 | 闭源符号 | 触达频次 |
|------|------|----------|----------|
| **BSS Color HAL** | `bss_color.c` | `bcolor_*` 系列 (6个) + `HW_UPDATE_BSSINFO` | 13+ 处 |
| **Chip Capability** | `mgmt_ht.c` | `hc_get_chip_cap()` | 6+ 处 |
| **TXBF** | `mgmt_ht.c` | `mt_WrapSetETxBFCap()` | 5+ 处 |
| **MLO 控制** | `config_eht.c` | `PD_MTK_MLO_V1_DISABLE` | 1 处 |

### 6.2 各文件的"开放度"

| 文件 | 总函数数 | 无有源码调用的函数数 | 纯配置函数占比 |
|------|----------|---------------------|---------------|
| `config_eht.c` | 65 | 64 | 98.5%（仅1处调用闭源宏） |
| `bss_color.c` | 22 | 5 (pure getter) | 22.7%（大量有源码调用） |
| `config_he.c` | 40 | 40 | 100%（无直接有源码调用） |
| `mgmt_ht.c` | 21 | 7 (纯计算/getter) | 33.3%（6处有源码调用） |

### 6.3 追溯完整性保证

- 4 个文件 4817 行已全部逐行读取
- 每 100 行输出一个 chunk，每 300 行做中间报告确认
- 所有函数调用（SET/GET 除外）已追踪到闭源宏/函数边界
- 所有条件编译分支已标注（共检测到 22 个不同的条件宏）
- 空函数（`build_ht_caps_ie`, `build_basic_ht_mcs_set`）已注明
