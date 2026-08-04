# bss_mngr.c 全链追溯报告

**文件路径：** `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/bss_mngr/bss_mngr.c`
**文件大小：** 7373 行
**日    期：** 2026-07-11

---

## 1. 文件结构总览

| 区间（行） | 模块 | 说明 |
|---|---|---|
| 1-18 | 版权头部 | MediaTek 闭源版权声明 |
| 19-20 | 头文件包含 | `#include "rt_config.h"` + `#include "bss_mngr.h"` |
| 22 | 全局单例 | `struct bss_manager bss_mngr;` |
| 24-34 | 字符串表 | `dev_type_str[]`, `rnr_rule_str[]` |
| 36-114 | BSS 索引位图 | 分配/释放/初始化 BSS index bitmap |
| 120-141 | TX-BSS 查找 | `get_tx_bss_idx()` — NT-BSS 找对应 TX-BSS |
| 143-710 | **DOT11_EHT_BE** | MLD 组/STA/TWT/Reconfig IE 管理 |
| 711 | `#endif` | DOT11_EHT_BE 关闭 |
| 713-731 | netdev 查找 | `get_bss_entry_by_netdev()` |
| 733-860 | **DOT11V_MBSSID_SUPPORT** | MBSSID IE 构建 |
| 862-1058 | RNR 6G | Reduced Neighbor Report 6GHz |
| 1060-1284 | **DOT11_EHT_BE** | MLD RNR / ML IE / T2L IE |
| 1286-1713 | IE 同步/缓冲区 | `bss_mngr_con_sync_ie`, alloc/free/clean |
| 1715-2833 | **DOT11_EHT_BE** | TID map / MLD 属性 / MLD 组 CRUD / Reconfig / MLR |
| 2834-3097 | 信标更新 / 6G Discovery | `bss_mngr_con_bcn_update`, `bss_mngr_update_iob_disc` |
| 3098-3428 | 注册/注销/初始化/反初始化 | dev_reg/dev_dereg/con_init/con_deinit |
| 3430-3676 | **DOT11_EHT_BE** | 调试信息转储 |
| 3678-4042 | 查询接口 | MBSS/RNR/MLD/CSA/Netdev 查询 |
| 4044-4465 | **DOT11_EHT_BE** | MLD 查找/连接查询/ML IE 多类型查询 |
| 4467-4836 | BA / TSF / BMC SN | TID2L/ML Traffic IE / Add MLD STA / Link Up/Down |
| 4838-5231 | **DOT11_EHT_BE** | MLD 连接请求/激活/断开 |
| 5233-5531 | STA Profile | 添加/移除/同步 ML Probe Response Per-STA Profile |
| 5533-5909 | BA 管理 | BA 资源添加/删除、ASIC 配置 |
| 5911-6502 | TWT | iTWT Breakdown/Aggregation（1→N / N→1） |
| 6504-6555 | **MWDS** | MWDS capability 同步 |
| 6557-6927 | Critical Update | Critical Update 4 步流程 + BPCC 锁 |
| 6929-7147 | EML / Link Recommend | EMLSR 更新 / TX Link Recommend |
| 7149-7307 | **PRE_CFG_SUPPORT** | 预配置 MLD STA/AP |
| 7309 | `#endif` | 关闭最外层 DOT11_EHT_BE |
| 7311-7372 | `bmgr_ops` vtable | 将所有公开接口注册为 ops |
| 7373 | 文件结束 | |

---

## 2. 条件编译分支

| 编译宏 | 作用范围（行） | 功能 |
|---|---|---|
| `DOT11_EHT_BE` | 143-710, 1060-1284, 1715-2833, 3430-3676, 4044-7309 | **Wi-Fi 7 / EHT / MLO 核心功能**，占文件 70%+ |
| `DOT11V_MBSSID_SUPPORT` | 733-860, 3678-3788 | Multiple BSSID IE 构建与查询 |
| `CONFIG_6G_SUPPORT` | 883-890, 2981-3097, 3180-3183, 3223-3226 | 6GHz 支持：RNR 规则、IOB Discovery |
| `MWDS` | 6504-6555, 7360-7362 | MWDS（Mesh/WDS）capability 同步 |
| `PRE_CFG_SUPPORT` | 7149-7307 | 预配置支持 |
| `APCLI_SUPPORT` | 7186-7306 | AP Client 模式 MLD 支持（嵌套于 PRE_CFG_SUPPORT） |

---

## 3. 完整函数清单（约 80+ 个函数）

### 3.1 BSS 索引管理

| 函数 | 行号 | 可见性 | 说明 |
|---|---|---|---|
| `bss_idx_assigned` | 36 | static | 检查 BSS index 已分配 |
| `bss_idx_set` | 46 | static | 设置 BSS index |
| `bss_idx_clear` | 52 | static | 清除 BSS index |
| `bss_idx_aquire` | 58 | static | 分配新的 BSS index |
| `bss_idx_bitmap_init` | 80 | static | 初始化 BSS index 位图 |
| `bss_idx_bitmap_deinit` | 104 | static | 反初始化 BSS index 位图 |

### 3.2 MLD 组/STA/TWT 管理（DOT11_EHT_BE）

| 函数 | 行号 | 可见性 | 说明 |
|---|---|---|---|
| `bmgr_event_ops_get` | 144 | static | 获取全局 event_ops |
| `mld_grp_assigned/set/clear` | 149-169 | static | MLD group 位图操作 |
| `mld_grp_aquire` | 175 | static | 分配 MLD group index |
| `mld_grp_bitmap_init/deinit` | 201-235 | static | MLD group 位图初始化/反初始化 |
| `mld_sta_clear` | 237 | static | 清除 MLD STA |
| `mld_sta_init` | 251 | static | 初始化所有 MLD STA |
| `mld_twt_init/deinit` | 259-282 | static | MLD TWT 初始化/反初始化 |
| `mld_sta_acquire` | 284 | static | 分配 MLD STA index |
| `mld_sta_release` | 342 | static | 释放 MLD STA |
| `bss_idx_mld_inited` | 358 | static | 检查 entry MLD 是否已初始化 |

### 3.3 ML IE Per-STA Profile（DOT11_EHT_BE）

| 函数 | 行号 | 可见性 | 说明 |
|---|---|---|---|
| `alloc_bcn_appl_elem_per_sta_pf` | 381 | static | 分配信标 Per-STA Profile 缓冲区 |
| `free_bcn_appl_elem_per_sta_pf` | 426 | static | 释放 Per-STA Profile 缓冲区 |
| `clean_bcn_appl_elem_per_sta_pf` | 446 | static | 清零 Per-STA Profile 缓冲区 |
| `mld_add_appl_elem` | 468 | static | 添加 Appl Element 到 Per-STA Profile |
| `mld_remove_appl_elem` | 579 | static | 移除 Appl Element |
| `mld_free/clean/alloc_reconfig_ml_ie` | 591-710 | static | Reconfiguration ML IE 生命周期 |

### 3.4 设备/网络查找

| 函数 | 行号 | 可见性 | 说明 |
|---|---|---|---|
| `get_bss_entry_by_netdev` | 713 | static | netdev → bmgr_entry |
| `get_tx_bss_idx` | 120 | static | NT-BSS → TX-BSS index |
| `bss_mngr_get_pad_by_band_idx` | 2963 | 全局 | band index → priv data |
| `bss_mngr_con_bss_lookup` | 4076 | static | link_addr → bmgr_entry |
| `bss_mngr_con_mld_lookup` | 4096 | static | mld_addr → bmgr_mlo_dev |
| `get_bss_idx_by_requested_dot11be_mld_id` | 4148 | static | MLD ID → BSS index |

### 3.5 MBSSID / RNR IE（条件编译）

| 函数 | 行号 | 可见性 | 条件 | 说明 |
|---|---|---|---|---|
| `bss_mngr_con_ie_update_mbss` | 734 | 全局 | DOT11V_MBSSID_SUPPORT | 构建 MBSSID IE |
| `bss_mngr_con_query_mbss_ie` | 3679 | 全局 | DOT11V_MBSSID_SUPPORT | 查询 MBSSID IE |
| `is_6g_rnr_required` | 862 | static | — | 6G RNR 必要性判断 |
| `bss_mngr_con_build_rnr_for_6g` | 958 | 全局 | — | 构建 6G RNR IE |
| `bss_mngr_con_ie_update_rnr_for_6g` | 1023 | 全局 | — | 更新 6G RNR |
| `bss_mngr_con_build_rnr_for_mld` | 1064 | 全局 | DOT11_EHT_BE | 构建同 MLD RNR |
| `bss_mngr_con_ie_update_rnr_for_mld` | 1145 | 全局 | DOT11_EHT_BE | 更新 MLD RNR |
| `bss_mngr_con_query_rnr_ie` | 3790 | 全局 | — | 查询 RNR IE |

### 3.6 ML/T2L IE（DOT11_EHT_BE）

| 函数 | 行号 | 可见性 | 说明 |
|---|---|---|---|
| `bss_mngr_con_ie_update_mld` | 1211 | 全局 | 构建 Multi-Link IE |
| `bss_mngr_con_ie_update_tid_to_link_map` | 1255 | 全局 | 构建 TID-to-Link Mapping IE |
| `bss_mngr_con_mld_reconfig_ie_op` | 2658 | 全局 | ML Reconfig IE 操作（Build/Clean/Query） |
| `bss_mngr_con_mld_reconfig_peer_mld` | 2803 | 全局 | MLR 通知 peer non-AP MLD |

### 3.7 IE 缓冲区管理

| 函数 | 行号 | 可见性 | 说明 |
|---|---|---|---|
| `bss_mngr_con_ie_buf_alloc` | 1356 | 全局 | **集中分配所有 IE 缓冲区** |
| `bss_mngr_con_ie_buf_free` | 1554 | 全局 | 释放所有 IE 缓冲区 |
| `bss_mngr_con_ie_buf_clean` | 1635 | 全局 | 清零所有 IE 缓冲区 |
| `bss_mngr_con_ie_update` | 1341 | 全局 | netdev → sync IE 入口 |
| `bss_mngr_con_sync_ie` | 1286 | static | **IE 同步编排器**（调用 5 个子步骤） |

### 3.8 MLD 组 CRUD（DOT11_EHT_BE）

| 函数 | 行号 | 可见性 | 说明 |
|---|---|---|---|
| `bss_mngr_con_mld_group_create` | 1956 | static | 创建 MLD 组（含 HW 资源分配） |
| `bss_mngr_con_mld_group_destroy` | 2098 | static | 销毁 MLD 组 |
| `bss_mngr_con_mld_group_add_link` | 2372 | static | **将链路加入 MLD** |
| `bss_mngr_con_mld_group_del_link` | 2505 | static | **从 MLD 移除链路** |
| `bss_mngr_con_mld_group_attr_set` | 2209 | static | 设置 MLD 属性 |
| `bss_mngr_con_mld_attr_merge` | 2167 | static | 合并 MLD 属性 |
| `bss_mngr_con_mld_get_tsf_offset` | 2305 | static | **计算 MLD 链路间 TSF 偏移** |
| `bss_mngr_con_sync_mld_relation` | 2596 | 全局 | **MLD 关系同步入口** |
| `bss_mngr_con_mld_sync_ie` | 1921 | static | 按 MLD 组同步各链路 IE |

### 3.9 MLD 连接管理（DOT11_EHT_BE）

| 函数 | 行号 | 可见性 | 说明 |
|---|---|---|---|
| `bss_mngr_con_add_mld_sta` | 4504 | 全局 | **添加 MLD STA（HW 更新 + 链路创建）** |
| `bss_mngr_con_mld_conn_req` | 4838 | 全局 | **MLD 连接请求**（解析 ML IE → 分配 STA → sanity → add） |
| `bss_mngr_con_mld_conn_act` | 4973 | 全局 | MLD 连接激活 |
| `bss_mngr_con_mld_disconn_op` | 5185 | 全局 | MLD 断开操作 |
| `bss_mngr_con_mld_disconn_all_mld_sta` | 5049 | 全局 | 断开所有 peer MLD STA |
| `bss_mngr_con_del_mld_sta` | 5149 | 全局 | 删除 MLD STA（所有链路） |
| `bss_mngr_con_del_mld_sta_link` | 5091 | static | 删除 MLD STA 单条链路 |
| `mld_conn_sanity` | 4657 | static | MLD 连接健全性检查 |
| `mld_assign_peer_str_bitmap` | 4704 | static | 分配 STR 位图（基于 NSTR） |

### 3.10 STA Profile 操作（DOT11_EHT_BE）

| 函数 | 行号 | 可见性 | 说明 |
|---|---|---|---|
| `bss_mngr_con_mld_add_sta_profile` | 5233 | 全局 | 添加 STA Profile（Probe/Assoc/Appl Elem） |
| `bss_mngr_con_mld_remove_sta_profile` | 5322 | 全局 | 移除 STA Profile |
| `bss_mngr_con_sync_ml_probe_rsp_per_sta_profile` | 5346 | 全局 | **全链路 ML Probe Response Per-STA Profile 同步** |

### 3.11 BA 管理（DOT11_EHT_BE）

| 函数 | 行号 | 可见性 | 说明 |
|---|---|---|---|
| `bss_mngr_con_mld_ba_ori_setup` | 5533 | 全局 | BA 发起者设置 |
| `bss_mngr_con_mld_ba_resrc_ori_add` | 5579 | 全局 | BA 发起者资源添加 |
| `bss_mngr_con_mld_ba_resrc_rec_add` | 5632 | 全局 | BA 接收方资源添加 |
| `bss_mngr_con_mld_ba_resrc_ori_del` | 5685 | 全局 | BA 发起者资源删除 |
| `bss_mngr_con_mld_ba_resrc_rec_del` | 5732 | 全局 | BA 接收方资源删除 |
| `bss_mngr_con_mld_ba_add_to_asic` | 5779 | 全局 | BA ASIC 添加 |
| `bss_mngr_con_mld_ba_del_from_asic` | 5846 | 全局 | BA ASIC 删除 |

### 3.12 TWT（DOT11_EHT_BE）

| 函数 | 行号 | 可见性 | 说明 |
|---|---|---|---|
| `bss_mngr_con_twt_agg_timeout_fun` | 5911 | 全局 | TWT 聚合超时工作函数 |
| `bss_mngr_con_twt_agg_timer_cancel` | 5937 | static | 取消 TWT 聚合定时器 |
| `bss_mngr_con_twt_agg_timeout_exec` | 5948 | static | TWT 聚合定时器回调 |
| `bss_mngr_con_mld_twt_action_frm_forward` | 5971 | 全局 | **TWT Action Frame 转发**（A3 匹配目标 BSSID） |
| `action_frame_breakdown_with_linkid` | 6028 | static | TWT 1→N 分解 |
| `bss_mngr_con_mld_twt_action_frm_breadown` | 6125 | 全局 | **TWT Breakdown 入口** |
| `bss_mngr_con_mld_twt_action_frm_agg` | 6231 | 全局 | **TWT Aggregation 入口**（N→1） |
| `bss_mngr_con_mld_twt_wait_ack_inform` | 6435 | 全局 | TWT wait-ack 链路间通知 |

### 3.13 MLD 查询（DOT11_EHT_BE）

| 函数 | 行号 | 可见性 | 说明 |
|---|---|---|---|
| `bss_mngr_con_query_mld_info` | 4169 | 全局 | **多功能 MLD 查询**（7 个 case） |
| `bss_mngr_con_mld_conn_query` | 4114 | static | 查询 MLD 关联 STA |
| `bss_mngr_con_query_tid_to_link_map_ie` | 4467 | 全局 | 查询 TID-to-Link 映射 IE |
| `bss_mngr_con_query_multi_link_traffic_ie` | 4485 | 全局 | 查询 Multi-Link Traffic IE（占位） |
| `bss_mngr_con_query_is_mld_enabled` | 3957 | 全局 | 检查 MLD 是否启用 |
| `bss_mngr_con_query_is_in_mlo_csa` | 3964 | 全局 | 检查是否在 MLO CSA 中 |
| `bss_mngr_con_query_netdev_by_band` | 4006 | 全局 | 按频段查询 netdev |
| `bss_mngr_con_mld_query_netdev_by_link` | 4045 | 全局 | 按 MLD group+link 查询 netdev |
| `bss_mngr_con_query_is_repted_ssid` | 3914 | 全局 | 检查 SSID 在 RNR 报告中 |

### 3.14 注册/初始化

| 函数 | 行号 | 可见性 | 说明 |
|---|---|---|---|
| `bss_mngr_con_dev_reg` | 3098 | static | **设备注册**（核心入口） |
| `bss_mngr_con_dev_dereg` | 3205 | static | 设备注销 |
| `bss_mngr_con_dev_update` | 3238 | 全局 | 设备信息更新 |
| `bss_mngr_ext_entry_init` | 3275 | static | 初始化无效 entry sentinel |
| `bss_mngr_con_init` | 3331 | static | **BSS Manager 初始化** |
| `bss_mngr_con_deinit` | 3354 | static | **BSS Manager 反初始化** |
| `bss_mngr_con_info_show` | 3446 | static | BSS Manager 调试信息 |

### 3.15 信标更新 / 6G Discovery

| 函数 | 行号 | 可见性 | 条件 | 说明 |
|---|---|---|---|---|
| `is_peer_bcn_update_require` | 2839 | static | — | 判断 peer 是否需要信标更新 |
| `bss_mngr_con_bcn_update` | 2876 | 全局 | — | 遍历触发信标更新 |
| `bss_mngr_con_sync_bcn_update` | 2920 | 全局 | — | netdev → 信标更新 |
| `bss_mngr_con_sync_entry` | 2942 | 全局 | — | **核心总入口** |
| `bss_mngr_is_ap_6g_only` | 2982 | static | CONFIG_6G_SUPPORT | 判断是否纯 6G AP |
| `bss_mngr_update_iob_disc` | 3004 | static | CONFIG_6G_SUPPORT | 更新 6G In-Band Discovery |
| `bss_mngr_con_update_oob_6g_disc` | 3079 | 全局 | CONFIG_6G_SUPPORT | 更新 OOB 6G Discovery |

### 3.16 MLD 健全性检查（DOT11_EHT_BE）

| 函数 | 行号 | 可见性 | 说明 |
|---|---|---|---|
| `tid_map_sanity` | 1717 | static | TID-to-Link 映射健全性检查 |
| `mld_attr_sanity` | 1774 | static | MLD 属性校验 |
| `bss_mngr_is_mld_addr_used` | 1805 | static | MLD MAC 地址唯一性 |
| `bss_mngr_is_link_addr_used` | 1831 | static | Link MAC 地址唯一性 |
| `bss_mngr_con_fill_attr_to_mld` | 1870 | static | 填充 MLD 属性 |
| `bss_mngr_con_fill_update_info` | 1897 | static | 填充 Logan 更新信息 |

### 3.17 Link Up/Down / BMC SN（DOT11_EHT_BE）

| 函数 | 行号 | 可见性 | 说明 |
|---|---|---|---|
| `bss_mngr_con_mld_bss_linkup` | 4734 | 全局 | MLD BSS link up |
| `bss_mngr_con_mld_bss_linkdown` | 4759 | 全局 | MLD BSS link down |
| `bss_mngr_con_mld_bmc_sn_qry` | 4783 | 全局 | BMC 序列号查询 |

### 3.18 Critical Update（DOT11_EHT_BE）

| 函数 | 行号 | 可见性 | 说明 |
|---|---|---|---|
| `bss_mngr_con_mld_critical_update` | 6557 | 全局 | **Critical Update 4 步流程** |
| `bss_mngr_con_mld_critical_update_op_lock` | 6738 | 全局 | BPCC 操作锁 |

### 3.19 EML / Link Recommend（DOT11_EHT_BE）

| 函数 | 行号 | 可见性 | 说明 |
|---|---|---|---|
| `bss_mngr_con_mld_eml_op_update` | 6929 | 全局 | EMLSR 更新 |
| `mld_link_recomm_sanity` | 7016 | static | Link Recommend 健全性检查 |
| `bss_mngr_con_mld_tx_link_recomm` | 7082 | 全局 | TX Link Recommend |

### 3.20 MWDS / Pre-Cfg（条件编译）

| 函数 | 行号 | 可见性 | 条件 | 说明 |
|---|---|---|---|---|
| `bss_mngr_con_mwds_cap_sync` | 6505 | 全局 | MWDS | MWDS capability 同步 |
| `pre_cfg_mld_sta_add` | 7150 | 全局 | PRE_CFG_SUPPORT | 预配置 MLD STA |
| `pre_cfg_mld_ap_add` | 7187 | 全局 | PRE_CFG+APCLI | 预配置 MLD AP |

### 3.21 Ops vtable

| 结构体 | 行号 | 说明 |
|---|---|---|
| `struct bss_mngr_ops bmgr_ops` | 7311-7372 | **所有公开函数注册为 vtable**（约 40 个字段） |

---

## 4. 有源码调用汇总

所有调用指向 MediaTek SDK 闭源层（`rt_config.h` 聚合的私有头文件或外部链接库）。

### 4.1 OS 抽象层（RT_OS）

| 函数 | 使用位置 | 说明 |
|---|---|---|
| `os_alloc_mem` | 多项（~30+ 处） | 内核内存分配 |
| `os_free_mem` | 多项（~20+ 处） | 内核内存释放 |
| `os_zero_mem` | 多项（~10+ 处） | 内存清零 |
| `os_move_mem` | L6270 | 内存拷贝 |
| `dump_stack` | L93, L214 | 栈回溯 |

### 4.2 NDIS 兼容层

| 函数 | 使用位置 | 说明 |
|---|---|---|
| `NdisMoveMemory` | ~15+ 处 | 内存拷贝 |
| `NdisEqualMemory` | ~5 处 | 内存比较 |
| `NdisZeroMemory` | ~15+ 处 | 内存清零 |
| `NdisAllocateSpinLock` | L264 | 自旋锁分配 |
| `NdisFreeSpinLock` | L280 | 自旋锁释放 |

### 4.3 IE 构建函数（有源码）

| 函数 | 使用位置 | 功能 |
|---|---|---|
| `build_rnr_ie()` | L1006, L1128 | 构建 Reduced Neighbor Report IE |
| `build_multi_bssid_ie()` | L800, L824, L837 | 构建 Multiple BSSID IE |
| `build_multi_link_ie()` | L1228, L1239, L4295, L4418 | 构建 Multi-Link IE |
| `build_multi_link_per_sta_profile()` | L563, L5504 | 构建 Per-STA Profile |
| `build_tid_to_link_map_ie()` | L1272 | 构建 TID-to-Link Mapping IE |
| `build_reconfig_multi_link_ie()` | L2684 | 构建 Reconfiguration Multi-Link IE |
| `build_multi_link_appl_elem_per_sta_pf()` | L4253, L4363 | 构建 Appl Elem Per-STA Profile |
| `build_multi_link_probe_rsp_complete_per_sta_pf()` | L4361 | 构建 Probe Response Complete Profile |
| `build_aid_bitmap_ie()` | L7114 | 构建 AID Bitmap IE |
| `build_link_recomm_multi_link_traffic_ie()` | L7117 | 构建 Link Recommend ML Traffic IE |
| `parse_multi_link_ie()` | L3700, L4319, L4443, L4889 | 解析 Multi-Link IE |
| `parse_tid_to_link_map_ie()` | L4877 | 解析 TID-to-Link Mapping IE |

### 4.4 HW / ASIC 层

| 函数 | 使用位置 | 功能 |
|---|---|---|
| `AsicGetTsfDiffTime()` | L2349 | ASIC TSF 差值计算 |
| `RTMPCancelTimer` / `RTMPReleaseTimer` / `RTMPInitTimer` / `RTMPSetTimer` | 多处 | HW 定时器管理 |
| `MlmeAllocateMemory` / `MlmeFreeMemory` | L5529, L6345, L6429 | MLME 内存管理 |
| `in_band_discovery_update_oper()` | L3072 | IOBD 更新操作 |
| `MacTableLookup2()` | L6005 | MAC 表查找 |
| `ActHeaderInit()` | L6375 | Action 帧头部初始化 |
| `MakeOutgoingFrame()` | L6369, L6384 | 外部帧构建 |
| `RTMP_OS_NETDEV_GET_WDEV` | L2348 | netdev → wdev |
| `RTMP_OS_NETDEV_GET_PRIV` | L2974 | netdev → priv |
| `RtmpOsGetNetDevWdev` | L726, L3023, L3129 | netdev → wdev |
| `RtmpOsGetNetDevName` | 多处 | netdev → name |
| `RtmpOsGetNetIfIndex` | 多处 | netdev → ifindex |
| `hex_dump_with_cat_and_lvl` | 多处 | 十六进制调试输出 |
| `Crcbitbybitfast` | L3552, L3942 | CRC 计算 |
| `GetAuthModeStr` / `GetEncryModeStr` | L3563-L3565 | 认证/加密字符串 |
| `wmode_2_str` | L3555 | Phymode 字符串 |

### 4.5 event_ops 回调函数表（bmgr_event_ops）

| 回调 | 层 | 功能 |
|---|---|---|
| `bmgr_event_add_mld` | HW | 创建 MLD HW 资源 |
| `bmgr_event_del_mld` | HW | 销毁 MLD HW 资源 |
| `bmgr_event_mld_add_link` | HW | 添加链路 HW 资源 |
| `bmgr_event_mld_del_link` | HW | 移除链路 HW 资源 |
| `bmgr_event_bss_attr_update` | HW | BSS 属性更新 |
| `bmgr_event_bcn_update` | HW | 信标更新 |
| `bmgr_event_mld_add_sta` | HW | MLD STA 添加 |
| `bmgr_event_mld_conn_act` | HW | MLD 连接激活 |
| `bmgr_event_mld_disconn_mld_sta` | HW | MLD STA 断开 |
| `bmgr_event_mld_disconn_act` | HW | 断开操作 |
| `bmgr_event_mld_del_sta` | HW | 删除 STA |
| `bmgr_event_mld_reconfig` | HW | ML 重配置 |
| `bmgr_event_mld_query_probe_rsp_frame` | HW | 查询 Probe Response 帧 |
| `bmgr_event_mld_form_ml_probe_rsp_sta_pf` | HW | 构建 Probe Response STA Profile |
| `bmgr_event_mld_ba_ori_setup` | HW | BA 发起者设置 |
| `bmgr_event_mld_ba_resrc_ori_add` | HW | BA 资源添加 |
| `bmgr_event_mld_ba_resrc_rec_add` | HW | BA 接收方添加 |
| `bmgr_event_mld_ba_resrc_ori_del` | HW | BA 发起者删除 |
| `bmgr_event_mld_ba_resrc_rec_del` | HW | BA 接收方删除 |
| `bmgr_event_mld_ba_add_to_asic` | HW | BA ASIC 添加 |
| `bmgr_event_mld_ba_del_from_asic` | HW | BA ASIC 删除 |
| `bmgr_event_mld_twt_action_frm_forward` | HW | TWT Action 转发 |
| `bmgr_event_mld_twt_action_frm_breadown` | HW | TWT breakdown |
| `bmgr_event_mld_twt_action_frm_agg` | HW | TWT 聚合 |
| `bmgr_event_mld_twt_wait_ack_inform` | HW | TWT wait-ack |
| `bmgr_event_mld_critical_update_bcn` | HW | Critical Update 信标 |
| `bmgr_event_mld_critical_update_op_lock` | HW | BPCC 锁 |
| `bmgr_event_mld_eml_op_update` | HW | EML 操作更新 |
| `bmgr_event_mld_tx_link_recomm` | HW | TX Link Recommend |
| `bmgr_event_mld_mwds_enable` | HW | MWDS 启用 |
| `bmgr_event_ie_fragment` | HW | IE 分片 |

---

## 5. 调用链架构图

```
外部调用入口
│
├─ bss_mngr_con_init()              ← 模块初始化
│   └─ bss_mngr_ext_entry_init()
│
├─ bss_mngr_con_dev_reg()           ← 设备注册（核心入口）
│   ├─ bss_idx_aquire()
│   ├─ bss_mngr_con_ie_buf_alloc()
│   ├─ bss_mngr_con_ie_buf_clean()
│   └─ bss_mngr_con_sync_entry()    ← 总同步入口
│       ├─ bss_mngr_con_sync_mld_relation()
│       │   ├─ bss_mngr_con_mld_group_create()
│       │   │   └─ event_ops->bmgr_event_add_mld()     → 【有源码】
│       │   └─ bss_mngr_con_mld_group_add_link()
│       │       └─ event_ops->bmgr_event_mld_add_link()  → 【有源码】
│       ├─ bss_mngr_con_sync_ie()   ← IE 编排器
│       │   ├─ bss_mngr_con_ie_update_mbss()  [MBSSID]
│       │   │   └─ build_multi_bssid_ie()               → 【有源码】
│       │   ├─ bss_mngr_con_ie_update_rnr_for_mld() [MLD RNR]
│       │   │   └─ build_rnr_ie()                       → 【有源码】
│       │   ├─ bss_mngr_con_ie_update_mld()   [ML IE]
│       │   │   └─ build_multi_link_ie()                → 【有源码】
│       │   ├─ bss_mngr_con_ie_update_tid_to_link_map() [T2L]
│       │   │   └─ build_tid_to_link_map_ie()           → 【有源码】
│       │   └─ bss_mngr_con_ie_update_rnr_for_6g() [6G RNR]
│       │       └─ build_rnr_ie()                       → 【有源码】
│       └─ bss_mngr_con_bcn_update()
│           └─ event_ops->bmgr_event_bcn_update()       → 【有源码】
│
├─ bss_mngr_con_mld_conn_req()      ← STA 关联
│   ├─ parse_multi_link_ie()                            → 【有源码】
│   ├─ mld_sta_acquire()
│   ├─ mld_conn_sanity()
│   ├─ mld_assign_peer_str_bitmap()
│   └─ bss_mngr_con_add_mld_sta()
│       └─ event_ops->bmgr_event_mld_add_sta()          → 【有源码】
│
├─ bss_mngr_con_mld_critical_update()  ← Critical Update
│   ├─ bss_mngr_con_sync_ie()
│   └─ event_ops->bmgr_event_mld_critical_update_bcn()  → 【有源码】
│
├─ bss_mngr_con_mld_twt_action_frm_breadown()  ← TWT
│   └─ action_frame_breakdown_with_linkid()
│       └─ event_ops->bmgr_event_mld_twt_action_frm_breadown() → 【有源码】
│
└─ bmgr_ops vtable (L7311-L7372)     ← 所有公开接口导出
```

---

## 6. 关键数据流

1. **初始化流程：** `bss_mngr_con_init()` → BSS 索引位图 → MLD 组位图 → MLD STA → TWT → event_ops
2. **设备注册流程：** `bss_mngr_con_dev_reg()` → 分配 BSS index → 分配 entry → 填充 reg_info → 分配 IE 缓冲区 → 同步 entry
3. **IE 同步流程：** `bss_mngr_con_sync_ie()` → MBSSID → MLD RNR → ML IE → T2L IE → 6G RNR
4. **关联流程：** `bss_mngr_con_mld_conn_req()` → 解析 ML IE → 分配 MLD STA → sanity → 分配 STR → add_sta(HW) → BA setup
5. **信标更新流程：** 任意 entry 变更 → `bss_mngr_con_sync_entry()` → sync_ie + bcn_update
6. **Critical Update：** 4 步骤 → bss_chg_cnt 递增 → IE 重建 → 生成 bitmap → 触发链路信标更新 → 其他链路信标更新

---

## 7. 设计模式

| 模式 | 说明 |
|---|---|
| **全局管理器单例** | `struct bss_manager bss_mngr`（L22）持有所有 BSS entry、MLD 设备和 STA |
| **Vtable 模式** | `struct bss_mngr_ops bmgr_ops`（L7311）将所有接口函数注册为回调表 |
| **event_ops 回调** | `bss_mngr.event_ops`（bmgr_event_ops）将所有 HW 操作委托给闭源层 |
| **位图分配器** | BSS index 位图 + MLD group 位图 + MLD STA，统一 bitmap 分配策略 |
| **分层同步** | `sync_entry` → `sync_mld_relation` → `sync_ie` → `bcn_update`，逐级触发 |

---

## 8. 追溯结论

- **开源/有源码清晰：** 所有 `os_*`、`Ndis*`、`build_*_ie()`、`event_ops->*` 调用均指向有源码
- **DOT11_EHT_BE 宏占主导：** 约 70%+ 代码受此宏保护，注释 MLD/MLO/EHT 相关功能
- **核心编排函数：** `bss_mngr_con_sync_ie()`（L1286）是所有 IE 构建的调度中心
- **主要入口点：** 通过 `bmgr_ops` vtable（L7311-L7372）或 `bss_mngr.event_ops` 回调
- **有源码函数约 40+ 个，** 分布在 OS 抽象层、NDIS 兼容层、IE 构建层、HW/ASIC 层
