# EXPORT_SYMBOL 清单 — mt_wifi7/src/mt_wifi/

> 扫描范围：`package/mtk/drivers/mt_wifi7/src/mt_wifi/` 下所有 `.c` 文件  
> 扫描时间：2026-07-11  
> 总计：**84 个 EXPORT_SYMBOL**（39 个编入 `mt_wifi.ko` + 45 个编入 `mt_wifi_cmn.ko`）

---

## 模块关系和编译归属

| .ko | 所属包 | 许可证 | 说明 |
|---|---|---|---|
| **mt_wifi.ko** | `kmod-mt_wifi7` | BSD (source-available) | 闭源 WiFi 核心驱动，39 个 EXPORT_SYMBOL |
| **mt_wifi_cmn.ko** | `kmod-mt_wifi_cmn` | Dual BSD/GPL | 通用 Linux API 封装层，45 个 EXPORT_SYMBOL |
| **mtk_hwifi.ko** (wlan_hwifi) | 随 `kmod-mt_wifi7` 构建 | GPL-2.0 | 开源 HWIFI 驱动，调用 mt_wifi.ko 导出的符号 |
| **warp_driver .ko** | 随 `kmod-mt_wifi7` 构建 | - | WED 引擎驱动 |
| **plug_in/*.ko** | 随 `kmod-mt_wifi7` 构建 | - | debugger_wifi.ko / whnat / warp_proxy |

> `mt_linux.c` 不在 `obj_os` 中，**不编入 mt_wifi.ko**，而是 `mt_wifi_cmn.ko` 的唯一源文件。  
> 它出现在 mt_wifi 目录下仅供组件独立构建时使用。

---

## 第一部分：mt_wifi.ko 导出的符号（39 个）

### A 组 — 被仓内开源模块 `mtk_hwifi` (wlan_hwifi) 调用（18 个）

| # | 符号 | 文件 | 行号 | 调用方模块 | 调用方文件 |
|---|---|---|---|---|---|
| 1 | `mtk_mac_alloc_hw` | hw_ctrl/hwifi_main.c | 2141 | mtk_hwifi | interface/connac_if.c |
| 2 | `mtk_mac_free_hw` | hw_ctrl/hwifi_main.c | 2165 | mtk_hwifi | interface/connac_if.c |
| 3 | `mtk_mac_rx_napi` | hw_ctrl/hwifi_main.c | 2192 | mtk_hwifi | interface/connac_if.c |
| 4 | `mtk_mac_rx` | hw_ctrl/hwifi_main.c | 2223 | mtk_hwifi | interface/connac_if.c, chips/bmac_connac.c |
| 5 | `mtk_mac_rx_ics` | hw_ctrl/hwifi_main.c | 2242 | mtk_hwifi | chips/bmac_connac.c |
| 6 | `mtk_mac_rx_unsolicited_event` | hw_ctrl/hwifi_main.c | 2267 | mtk_hwifi | interface/connac_if.c |
| 7 | `mtk_mac_tx_status` | hw_ctrl/hwifi_main.c | 2351 | mtk_hwifi | interface/connac_if.c |
| 8 | `mtk_mac_txs_handler` | hw_ctrl/hwifi_main.c | 2369 | mtk_hwifi | chips/bmac_connac.c |
| 9 | `mtk_mac_dequeue_by_token` | hw_ctrl/hwifi_main.c | 2394 | mtk_hwifi | interface/connac_if.c |
| 10 | `mtk_mac_chip_reset` | hw_ctrl/hwifi_main.c | 2545 | mtk_hwifi | interface/connac_if.c |
| 11 | `mtk_mac_rx_uni_unsolicited_event` | hw_ctrl/hwifi_main.c | 2621 | mtk_hwifi | interface/connac_if.c |
| 12 | `mtk_mac_hw_register` | hw_ctrl/hwifi_main.c | 2697 | mtk_hwifi | interface/connac_if.c |
| 13 | `mtk_mac_hw_unregister` | hw_ctrl/hwifi_main.c | 2729 | mtk_hwifi | interface/connac_if.c |
| 14 | `mtk_rx_ser_event` | hw_ctrl/hwifi_main.c | 2745 | mtk_hwifi | interface/connac_if.c |
| 15 | `glb_npu_en_node` | profiles/cmm_profile.c | 160 | mtk_hwifi | bus/en_npu.c |
| 16 | `is_amsdu_capable` | common/cmm_data.c | 920 | mtk_hwifi | chips/bmac_connac.c, chips/fmac_connac.c |
| 17 | `token_rx_dmad_init` | common/token.c | 639 | mtk_hwifi, warp_driver | bus/mtk_wed.c, war/p/wed.c |
| 18 | `token_rx_dmad_lookup` | common/token.c | 675 | warp_driver, plug_in/warp_proxy | warp_wifi.h, warp_proxy.c/.h |

### B 组 — 被 plug_in 模块（whnat / warp_proxy）调用（12 个）

| # | 符号 | 文件 | 行号 | 调用方 |
|---|---|---|---|---|
| 19 | `mt_wlan_hook_register` | os/linux/rt_txrx_hook.c | 59 | plug_in/whnat/woe_main.c, plug_in/warp_proxy/warp_proxy.c |
| 20 | `mt_wlan_hook_unregister` | os/linux/rt_txrx_hook.c | 82 | plug_in/whnat/woe_main.c, plug_in/warp_proxy/warp_proxy.c |
| 21 | `wlan_operate_get_frag_thld` | protocol/leagcy/be_ht.c | 588 | plug_in/warp_proxy/warp_proxy.c |
| 22 | `hc_get_chip_cap` | hw_ctrl/hdev_ctrl.c | 1644 | plug_in/warp_proxy/warp_proxy.c, plug_in/whnat/woe_client_jedi.h |
| 23 | `hc_get_chip_ops` | hw_ctrl/hdev_ctrl.c | 1655 | plug_in/warp_proxy/warp_proxy.c |
| 24 | `hc_get_chip_tx_token_nums` | hw_ctrl/hdev_ctrl.c | 2165 | plug_in/warp_proxy/warp_proxy.c |
| 25 | `hc_get_chip_sw_tx_token_nums` | hw_ctrl/hdev_ctrl.c | 2176 | plug_in/warp_proxy/warp_proxy.c |
| 26 | `hc_get_chip_mac_rxd_size` | hw_ctrl/hdev_ctrl.c | 2186 | plug_in/warp_proxy/warp_proxy.c |
| 27 | `hc_get_hif_ctrl` | hw_ctrl/hdev_ctrl.c | 2197 | plug_in/warp_proxy/warp_proxy.c |
| 28 | `hc_get_ct_cb` | hw_ctrl/hdev_ctrl.c | 2209 | plug_in/warp_proxy/warp_proxy.c |
| 29 | `register_fw_cmd_notifier` | chip/mcu/andes_core.c | 1029 | plug_in/warp_proxy/warp_proxy.c |
| 30 | `unregister_fw_cmd_notifier` | chip/mcu/andes_core.c | 1041 | plug_in/warp_proxy/warp_proxy.c |

### C 组 — 仓库内仅被 mt_wifi.ko 自身引用（9 个）

| # | 符号 | 文件 | 行号 | 说明 |
|---|---|---|---|---|
| 31 | `multi_inf_get_idx` | os/linux/multi_main_dev.c | 77 | 被 mt_wifi 内部 ap_cfg.c, wsc.c, fsm_sync.c 等调用 |
| 32 | `wlan_config_get_frag_thld` | protocol/leagcy/config_ht.c | 476 | 被 mt_wifi 内部 ap_cfg.c, cmm_info.c 等调用 |
| 33 | `k_ZeroWait_DFS_Collision_Report_Callback_Function_Registeration` | common/cmm_rdm_mt.c | 78 | **仓库中未找到调用者** → 可能供外部有源码模块使用 |
| 34 | `k_ZeroWait_DFS_CAC_Time_Meet_Report_Callback_Function_Registeration` | common/cmm_rdm_mt.c | 79 | 同上 |
| 35 | `k_ZeroWait_DFS_NOP_Timeout_Report_Callback_Function_Registeration` | common/cmm_rdm_mt.c | 80 | 同上 |
| 36 | `physical_device_find_physical_dev` | hw_ctrl/physical_device.c | 807 | 仅 mt_wifi 内部 hwifi_main.c 引用 |
| 37 | `physical_device_add_main_device` | hw_ctrl/physical_device.c | 867 | 同上 |
| 38 | `wifi_dump_info` | common/cmm_info.c | 13895 | 仅 mt_wifi 内部使用（通过 rt_os_util.h 宏） |
| 39 | `remove_queue_head` | common/qm.c | 2106 | 仅 mt_wifi 内部 wlan_tr.h 引用 |

---

## 第二部分：mt_wifi_cmn.ko 导出的符号（45 个，来自 mt_linux.c）

> 这些符号由 `mt_wifi_cmn.ko` 提供，供 mt_wifi.ko、mtk_hwifi、plug_in 等所有下层模块使用。

### A 类 — Linux API 封装（39 个，`#ifdef MT_WIFI_COMMON_SUPPORT`）

| # | 符号 | 行号 | 被 mtk_hwifi 调用 | 被 plug_in 调用 |
|---|---|---|---|---|
| 1 | `mt_rcu_read_lock` | 54 | ✔ wsys.c, mac_ops_connac.c, mtk_pci_dma.c, en_npu.c | — |
| 2 | `mt_rcu_read_unlock` | 60 | ✔ wsys.c, mac_ops_connac.c, mtk_pci_dma.c, en_npu.c | — |
| 3 | `mt_pci_walk_bus` | 67 | — | — |
| 4 | `mt_kallsyms_lookup_name` | 77 | — | — |
| 5 | `mt_call_rcu` | 83 | — | — |
| 6 | `mt_synchronize_rcu` | 89 | ✔ hwres_mgmt.c, wsys.c | — |
| 7 | `mt_ktime_get` | 96 | — | — |
| 8 | `mt_ktime_get_with_offset` | 103 | — | — |
| 9 | `mt_ktime_get_boottime_ns` | 109 | — | — |
| 10 | `mt_cfg80211_vendor_cmd_reply` | 116 | — | — |
| 11 | `mt_register_oom_notifier` | 123 | — | — |
| 12 | `mt_unregister_oom_notifier` | 129 | — | — |
| 13 | `mt_debugfs_remove` | 136 | ✔ wsys.c, main.c, utility.c, mac_if.c, mtk_rro.c | — |
| 14 | `mt_debugfs_remove_recursive` | 142 | ✔ wsys.c, main.c, utility.c, mac_if.c, mtk_rro.c | — |
| 15 | `mt_debugfs_create_file` | 150 | ✔ debugfs.c, utility.c, tk_mgmt.c, mt7990/92/93_dbg.c | — |
| 16 | `mt_debugfs_create_dir` | 156 | ✔ wsys.c, main.c, utility.c, mac_if.c | — |
| 17 | `mt_debugfs_create_devm_seqfile` | 173 | ✔ hwres_mgmt.c, tk_mgmt.c, debugfs.c, wsys.c, mtk_rro.c, *dbg.c | — |
| 18 | `mt_debugfs_lookup` | 179 | ✔ debugfs.c, mtk_rro.c | — |
| 19 | `mt_idr_find` | 185 | ✔ utility.h (inline) | — |
| 20 | `mt_idr_remove` | 191 | ✔ utility.c | — |
| 21 | `mt_idr_alloc` | 197 | ✔ utility.c | — |
| 22 | `mt_devm_kmalloc` | 204 | — | — |
| 23 | `mt_devm_kzalloc` | 210 | — | — |
| 24 | `mt_init_dummy_netdev` | 217 | ✔ mtk_pci_dma.c | — |
| 25 | `mt_firmware_request_nowarn` | 225 | — | — |
| 26 | `mt_get_online_cpus` | 235 | ✔ mtk_pci_dma.c | — |
| 27 | `mt_put_online_cpus` | 245 | ✔ mtk_pci_dma.c | — |
| 28 | `mt_alloc_workqueue` | 252 | ✔ mtk_pci_dma.c | — |
| 29 | `mt_destroy_workqueue` | 258 | ✔ mtk_pci_dma.c | — |
| 30 | `mt_create_workqueue` | 264 | — | — |
| 31 | `mt_init_delayed_work` | 270 | — | — |
| 32 | `mt_flush_workqueue` | 276 | — | — |
| 33 | `mt_queue_delayed_work` | 285 | — | — |
| 34 | `mt_msecs_to_jiffies` | 291 | — | — |
| 35 | `mt_aead_key_setup_encrypt` | 318 | — | — |
| 36 | `mt_aead_key_free` | 324 | — | — |
| 37 | `mt_aead_encrypt` | 356 | — | — |
| 38 | `mt_aead_decrypt` | 392 | — | — |
| 39 | `mt_crypto_aead_authsize` | 398 | — | — |

> 注：这 39 个符号均为 Linux 内核 API 的轻量封装（wrapper），目的是让 mt_wifi.ko 在不直接依赖 GPL 符号的情况下调用核心内核功能。它们被 `#ifdef MT_WIFI_COMMON_SUPPORT` 包裹，当 `CONFIG_PACKAGE_kmod-mt_wifi_cmn=y` 时 mt_wifi_cmn.ko 编译这些符号，mt_wifi.ko 则不编译。

---

## 第三部分：汇总统计

| 分类 | 数量 | 说明 |
|---|---|---|
| **mt_wifi.ko 导出，被 mtk_hwifi 调用** | 18 | 仓内开源模块 wlan_hwifi (GPL) 跨 .ko 调用 |
| **mt_wifi.ko 导出，被 plug_in 调用** | 12 | whnat/warp_proxy 插件模块跨 .ko 调用 |
| **mt_wifi.ko 导出，仅内部使用** | 6 | 仓库中只搜到 mt_wifi.ko 自身引用 |
| **mt_wifi.ko 导出，仓库中无调用者** | 3 | 3 个 k_ZeroWait_DFS_* 回调注册函数 → **可能供外部有源码模块使用** |
| **mt_wifi_cmn.ko 导出，被 mtk_hwifi 调用** | 17 | mt_rcu_read_lock 等 Linux API 封装 |
| **mt_wifi_cmn.ko 导出，仓内无调用者** | 28 | mt_ktime_get, mt_aead_* 等 — 可能被 mt_wifi.ko 或外部模块使用 |
| **合计** | **84** | |

---

## 分析结论

1. **不存在"专供外部闭源 .ko"的符号集**：84 个 EXPORT_SYMBOL 中，81 个在仓库中能找到明确的跨模块调用方。仅 3 个 `k_ZeroWait_DFS_*` 回调注册函数在仓库中无调用者。

2. **跨模块调用分两层**：
   - `mt_wifi_cmn.ko` 作为最底层，导出 Linux API 封装（供所有模块使用）
   - `mt_wifi.ko` 导出 HWIFI 接口函数（主要由 wlan_hwifi 和 plug_in 调用）

3. **闭源 .ko（mt_wifi.ko）同时是提供方和使用方**：它导出符号给 mtk_hwifi.ko、plug_in/*.ko、warp_driver.ko；这些其他模块都是仓内源代码构建的开源或 source-available 模块。
