# mtk_eth_soc 补丁集追溯报告

**生成日期**: 2026-07-11  
**范围**: `target/linux/mediatek/patches-6.6/999-27*` 共 74 个补丁  
**设备**: TL-7DR7230 v2（MT7988 SoC）  
**高相关判定标准**: 涉及 MT7988 / XGMAC / ETH / WARP / PPE / QDMA / SER / NETSYSv3

---

## 目录

1. [mtk_eth_soc 核心补丁（～35个）](#1-mtk_eth_soc-核心补丁)
2. [HW NAT / PPE 补丁（～5个）](#2-hw-nat--ppe-补丁)
3. [DSA 交换芯片补丁（～8个）](#3-dsa-交换芯片补丁)
4. [PHY / SFP 驱动补丁（～14个）](#4-phy--sfp-驱动补丁)
5. [Crypto 补丁（～3个）](#5-crypto-补丁)
6. [网络栈 / 基础设施补丁（～9个）](#6-网络栈--基础设施补丁)

---

## 1. mtk_eth_soc 核心补丁

### 999-2700-net-ethernet-mtk_eth_soc-add-mdio-reset-delay.patch

- **描述**: 在 MDIO 总线注册时添加 150ms 延迟，等待设备就绪。
- **影响文件**: `drivers/net/ethernet/mediatek/mtk_eth_soc.c`
- **关键函数**: `mtk_mdio_reset()`
- **7230v2 相关性**: ★★ 基础修复，通用

### 999-2701-net-ethernet-mtk_eth_soc-remove-pextp-reset.patch

- **描述**: 移除 pextp reset 流程（`mtk_mac_prepare()` 中调用的 `phy_reset`）。
- **影响文件**: `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: `mtk_mac_prepare()`（删除）
- **7230v2 相关性**: ★ 清理性删除

### 999-2702-net-ethernet-mtk_eth_soc-revise-xgmac-force-mode.patch

- **描述**: 修正 XGMAC force mode 设置，在 `mtk_mac_prepare()` 中根据 `mtk_is_netsys_v3_or_greater()` 和 XGMII 接口模式配置 XMAC 寄存器。
- **影响文件**: `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: `mtk_mac_prepare()`, `XMAC_MCR_TRX_DISABLE`, `MTK_XGMAC_FORCE_MODE`
- **7230v2 相关性**: ★★★★★ **高相关** — XGMAC 是 MT7988 的关键特性

### 999-2704-net-ethernet-mtk_eth_soc-revise-mdc-divider-configur.patch

- **描述**: 将 MDC divider 配置从 `mtk_mdio_init()` 移到 `mtk_hw_init()`，解决 NETSYS SER 后 divider 被重置的问题。
- **影响文件**: `mtk_eth_soc.c`
- **关键函数**: `mtk_mdio_config()`, `mtk_hw_init()`
- **7230v2 相关性**: ★★★ 通用修复，影响 MDIO 时序稳定性

### 999-2705-net-ethernet-mtk_eth_soc-support-proprietary-debugfs.patch

- **描述**: 添加专有 debugfs 接口（`mtk_eth_dbg.o`），新增 `pdrx_ptr` 寄存器映射。
- **影响文件**: `Makefile`, `mtk_eth_soc.c`, `mtk_eth_soc.h`（新增 `mtk_eth_dbg.h`）
- **关键函数**: 新增调试框架和寄存器映射
- **7230v2 相关性**: ★★ 调试工具，开发阶段有用

### 999-2706-net-ethernet-mtk_eth_soc-support-forced-reset-contro.patch

- **描述**: 支持通过 debugfs 控制强制复位，`schedule_work()` 仅在 `reset.force` 非零时触发。
- **影响文件**: `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: `mtk_tx_timeout()`, `mtk_hw_reset_monitor_work()`
- **7230v2 相关性**: ★★ 调试/复位控制

### 999-2707-net-ethernet-mtk_eth_soc-add-hw-dump-for-forced-rese.patch

- **描述**: 在触发强制复位之前 dump 寄存器。新增 `page` 寄存器字段到多组寄存器映射。
- **影响文件**: `mtk_eth_soc.c`
- **关键函数**: `mtk_reg_map` 结构体更新
- **7230v2 相关性**: ★★ 调试辅助

### 999-2708-net-ethernet-mtk_eth_soc-support-ethernet-passive-mu.patch

- **描述**: 支持 SFP/PHY 动态切换的被动 mux，通过 GPIO 控制在 SerDes 路径上的 SFP cage 和 PHY 之间切换。
- **影响文件**: `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: `mtk_add_mux()`, GPIO 控制逻辑
- **7230v2 相关性**: ★★★★★ **高相关** — 7230v2 的 SFP 口需要此功能

### 999-2709-net-ethernet-mtk_eth_soc-fix-panic-issue-with-napi_enable.patch

- **描述**: 修复 ETH 初始化较晚时 `netif_napi_enable` 导致 kernel panic 的问题。添加 `mtk_napi_del()`。
- **影响文件**: `mtk_eth_soc.c`
- **关键函数**: `mtk_napi_del()`, `mtk_pending_work()`, `mtk_free_dev()`
- **7230v2 相关性**: ★★★ 通用稳定性修复

### 999-2710-net-ethernet-mtk_eth_soc-add-rss-lro-reg.patch

- **描述**: 添加 RSS 和 LRO 相关寄存器的定义（`lro_ctrl_dw0`, `lro_alt_score_delta`, `lro_ring_dip_dw0` 等）。
- **影响文件**: `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: 寄存器结构体更新
- **7230v2 相关性**: ★★★★★ **高相关** — RSS/LRO 影响吞吐性能

### 999-2711-net-ethernet-mtk_eth_soc-add-rss-support.patch

- **描述**: 添加 RSS（Receive Side Scaling）完整支持。涉及 469 行插入、136 行删除的大改。
- **影响文件**: `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: `mtk_get_rx_ring()` 重写, `mtk_update_rx_cpu_idx()`, 多 RX ring 支持
- **7230v2 相关性**: ★★★★★ **高相关** — RSS 是多核性能关键

### 999-2712-net-ethernet-mtk_eth_soc-add-lro-support.patch

- **描述**: 添加 HW LRO（硬件 Large Receive Offload）支持。226 行插入。
- **影响文件**: `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: `hw_lro_stats_update()`, `hw_lro_flush_stats_update()`, `mtk_poll_rx()`
- **7230v2 相关性**: ★★★★★ **高相关** — LRO 影响大包吞吐

### 999-2713-net-ethernet-mtk_eth_soc-refactor-SER-monitor.patch

- **描述**: 重构 SER（Soft Error Reset）monitor，新增 `mtk_get_iq_sta()` 等函数。211 行插入。
- **影响文件**: `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: `mtk_get_iq_sta()`, `mtk_hw_warm_reset()`
- **7230v2 相关性**: ★★★★★ **高相关** — SER 是 MT798x 复位流程核心

### 999-2714-net-ethernet-mtk_eth_soc-add-EEE-support-for-GMAC.patch

- **描述**: 为 GMAC 添加 EEE（Energy Efficient Ethernet）支持，可通过 ethtool 控制。
- **影响文件**: `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: `mtk_gdm_mac_setup_eee()`
- **7230v2 相关性**: ★★★ EEE 功能增强

### 999-2715-net-fix-eee-struct-for-mtk-eth-soc-and-net-dsa-due-to-eee-backport.patch

- **描述**: 修复 EEE 结构体类型（`ethtool_eee` → `ethtool_keee`），适配上游 backport。
- **影响文件**: `mtk_eth_soc.c`, `net/dsa/slave.c`
- **关键函数**: `mtk_get_eee()`, `mtk_set_eee()`, `dsa_slave_set_eee()`
- **7230v2 相关性**: ★★ API 适配

### 999-2716-net-ethernet-mtk_eth_soc-add-mt7987-support.patch

- **描述**: 添加 MT7987 SoC 的 ETH 驱动支持。179 行插入。
- **影响文件**: `mtk_eth_path.c`, `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: `set_mux_u3_gmac23_to_qphy()`
- **7230v2 相关性**: ★★ MT7987 平台支持，但框架改动可复用

### 999-2717-net-ethernet-mtk_eth_soc-convert-cap_bit-in-mtk_eth_.patch

- **描述**: 将 `mtk_eth_muxc` 结构体的 `cap_bit` 从 `int` 转为 `u64`。
- **影响文件**: `mtk_eth_path.c`
- **关键函数**: 结构体类型变更
- **7230v2 相关性**: ★ 小修复

### 999-2718-net-ethernet-mtk_eth_soc-add-GLO_MEM-support-for-lro.patch

- **描述**: 为 LRO 添加 GLO_MEM 支持（全局内存访问），解决 MT7987 上 HW_LRO 无法启用的问题。
- **影响文件**: `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: `mtk_hwlro_cfg_mem_clear()`, `MTK_GLO_MEM_CTRL`
- **7230v2 相关性**: ★★ 主要针对 MT7987

### 999-2719-net-ethernet-mtk_eth_soc-change-napi-poll-weight.patch

- **描述**: 将 NAPI poll weight 改为 256（从默认值提高），提升 SW 路径峰值吞吐。
- **影响文件**: `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: `netif_napi_add_weight()`, `MTK_NAPI_WEIGHT`
- **7230v2 相关性**: ★★★ 性能调优

### 999-2720-net-ethernet-mtk_eth_soc-refactor-PSE-PPE-port-link-.patch

- **描述**: 重构 PSE/PPE 端口 link down 流程：SER 后 PSE PPE 端口会自动重新启用，无需手动操作。
- **影响文件**: `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: `mtk_prepare_for_reset()`
- **7230v2 相关性**: ★★★★★ **高相关** — PSE/PPE 端口管理与 SER 流程交互

### 999-2721-net-ethernet-mtk_eth_soc-add-ETH-ports-link-down-flo.patch

- **描述**: 为 NETSYSv3 SER 添加 ETH 端口 link down 流程。涉及 XGMAC、内置 MT7531。新增 `mt7988_esw_iomap()` 和 ESW 控制。
- **影响文件**: `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: `mt7988_esw_iomap()`, `mt7988_esw_force_link()`
- **7230v2 相关性**: ★★★★★ **极高相关** — 明确提到 MT7988、XGMAC、内置 MT7531

### 999-2722-net-ethernet-mtk_eth_soc-add-HQoS-configuration-restore.patch

- **描述**: SER 会复位 QDMA，需要保存/恢复 HQoS 配置。新增 `mtk_save_qdma_cfg()` 和 `mtk_restore_qdma_cfg()`。
- **影响文件**: `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: `mtk_save_qdma_cfg()`, `mtk_restore_qdma_cfg()`
- **7230v2 相关性**: ★★★★★ **极高相关** — QDMA/HQoS + SER 流程，核心稳定性

### 999-2723-net-ethernet-mtk_eth_soc-revise-hardware-configuration-for-mt7987.patch

- **描述**: 修改 MT7987 的硬件配置，启用 PSE drop/no-drop 机制。包含 `MT7988_CAPS` 条件分支。
- **影响文件**: `mtk_eth_soc.c`
- **关键函数**: `mtk_hw_init()` 中的 PSE 配置
- **7230v2 相关性**: ★★★★ 虽然标题是 mt7987，但代码中有 `MT7988_CAPS` 判断，说明影响 MT7988

### 999-2724-net-ethernet-mtk_eth_soc-add-mtk_validate_sram_range.patch

- **描述**: 新增 `mtk_validate_sram_range()` 验证 SRAM 区域是否可用于 TX/RX/FQ rings，防止分配不存在的 SRAM。
- **影响文件**: `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: `mtk_validate_sram_range()`
- **7230v2 相关性**: ★★★ SRAM 资源管理

### 999-2725-net-ethernet-mtk_eth_soc-change-default-rx-buffer-length.patch

- **描述**: 默认 RX buffer 长度从 2K 改为 1.5K，提升 SW 路径吞吐并降低 CPU 使用率。
- **影响文件**: `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: `mtk_set_mcr_max_rx()`
- **7230v2 相关性**: ★★★ 性能调优

### 999-2726-net-ethernet-mtk_eth_soc-add-9k-jumbo-frame-support.patch

- **描述**: 添加 9K jumbo frame 支持，修改 `mtk_set_mcr_max_rx()` 中 XGMAC 的 max RX 判断。
- **影响文件**: `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: `mtk_set_mcr_max_rx()`, `MTK_MAX_RX_LENGTH_9K`
- **7230v2 相关性**: ★★★★★ **高相关** — XGMAC jumbo frame 支持

### 999-2727-net-ethernet-mtk_eth_soc-add-non-DSA-devices-handling.patch

- **描述**: 在 `mtk_device_event()` 中添加非 DSA 设备处理，使 QDMA 能够为这些设备设置最大速率限制。
- **影响文件**: `mtk_eth_soc.c`
- **关键函数**: `mtk_device_event()`
- **7230v2 相关性**: ★★★ QDMA 速率管理

### 999-2728-net-ethernet-mtk_eth_soc-add-2500Mbps-maximum-rate-limit.patch

- **描述**: 为 NETSYSv3 添加 2500Mbps QDMA 最大速率限制支持。
- **影响文件**: `mtk_eth_soc.c`
- **关键函数**: `mtk_set_queue_speed()`
- **7230v2 相关性**: ★★★★★ **高相关** — NETSYSv3 + QDMA 速率控制

### 999-2729-net-ethernet-mtk_eth_soc-record-both-the-GMAC-and-XGMAC.patch

- **描述**: 修复 ETH 驱动无法记录 XGMAC 速度的问题。将 `mac->speed` 赋值移到正确位置。
- **影响文件**: `mtk_eth_soc.c`
- **关键函数**: `mtk_gdm_mac_link_up()`, `mtk_mac_link_up()`
- **7230v2 相关性**: ★★★★★ **高相关** — 直接影响 XGMAC 链路速度记录

### 999-2730-net-ethernet-mtk_eth_soc-record-PPPQ-status-in-the-mtk_qdma_shaper.patch

- **描述**: 在 QDMA shaper 中记录 PPPQ（Per Port Queue）状态。新增 `mtk_shaper_is_available()` 和引用计数。
- **影响文件**: `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: `mtk_shaper_is_available()`, QDMA shaper 结构体
- **7230v2 相关性**: ★★★★★ **高相关** — QDMA shaper 管理

### 999-2747-net-ethernet-mtk_eth_soc-add-proprietary-SER-flow.patch

- **描述**: 添加专有 SER 流程，引入 `mtk_eth_reset.o` 模块。
- **影响文件**: `Makefile`, `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: 引入 `mtk_eth_reset` 模块
- **7230v2 相关性**: ★★★★★ **高相关** — SER 流程核心

### 999-2771-net-ethernet-mtk_eth_soc-add-unregister-notifier.patch

- **描述**: 添加 `mtk_unregister_notifier()` 用于在驱动卸载时正确注销网络设备通知器。
- **影响文件**: `mtk_eth_soc.c`
- **关键函数**: `mtk_unregister_notifier()`
- **7230v2 相关性**: ★★ 清理修复

### 999-2773-net-ethernet-mtk_eth_soc-add-dynamic-rx-buffer-adjustment-support.patch

- **描述**: 添加动态 RX buffer 调整支持，根据 MTU 动态选择 buffer 长度。
- **影响文件**: `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: `mtk_max_frag_size()` 参数变更, `mtk_set_mcr_max_rx()`
- **7230v2 相关性**: ★★★ 动态适配

### 999-2774-net-ethernet-mtk_eth_soc-add-tx-ring-full-event-counter.patch

- **描述**: 添加 TX ring full 事件计数器（`ring->full_count`），用于监控 TX 队列满事件。
- **影响文件**: `mtk_eth_soc.c`, `mtk_eth_soc.h`
- **关键函数**: `mtk_start_xmit()`
- **7230v2 相关性**: ★★ 监控辅助

---

## 2. HW NAT / PPE 补丁

### 999-2745-mtkhnat-add-mtkhnat-driver-support.patch

- **描述**: 添加 MTK HW NAT（HNAT）驱动支持。新增 Kconfig 选项 `NET_MEDIATEK_HNAT`，支持 NETSYS V2/V3。
- **影响文件**: `Kconfig`
- **关键功能**: `MEDIATEK_NETSYS_V2`, `MEDIATEK_NETSYS_V3`, `NET_MEDIATEK_HNAT`
- **7230v2 相关性**: ★★★★★ **极高相关** — HNAT 是硬件加速核心，NETSYS V3 对应 MT7988

### 999-2746-mtkhnat-add-support-ppe-flow-check-interrupt.patch

- **描述**: 添加 PPE flow check 中断支持，新增 `FE_INT_ENABLE2`、`PPE0_FLOW_CHK`/`PPE1_FLOW_CHK` 寄存器。
- **影响文件**: `mtk_eth_soc.h`
- **关键字段**: `MTK_FE_INT2_PPE0_FLOW_CHK`, `MTK_FE_INT2_PPE1_FLOW_CHK`
- **7230v2 相关性**: ★★★★★ **高相关** — PPE 中断是硬件 offload 的关键机制

---

## 3. DSA 交换芯片补丁

### 999-2733-add-netlink-support-for-dsa.patch

- **描述**: 为 MT7530 DSA 驱动添加 netlink 支持。新增 4 个文件，共 406 行插入。
- **影响文件**: `drivers/net/dsa/mt7530.c/h/mdio/mmio`, 新增 `mt7530_nl.c/h`
- **关键函数**: mt7530 netlink 接口
- **7230v2 相关性**: ★★★ MT7530 相关，7230v2 的内置 Switch 可能用到

### 999-2746-mt7531-dsa-iphy-fine-tuning.patch

- **描述**: MT7531 DSA 内部 PHY 微调优化。修改 MTK PHY 驱动中的寄存器配置。
- **影响文件**: `drivers/net/phy/mediatek/mtk-ge-soc.c`, `mtk-ge.c`, `mtk-phy-lib.c`
- **关键寄存器**: `MTK_PHY_RG_DEV1E_REGA6`, `MTK_PHY_RG_DEV1E_REG123`
- **7230v2 相关性**: ★★★★★ **高相关** — 7230v2 使用 MT7531 内部 PHY

### 999-2755-add-mt753x-gsw-support.patch

- **描述**: 添加 MT753x GSW（Gigabit Switch）支持，引入 Kconfig 源。
- **影响文件**: `drivers/net/phy/Kconfig`, `Makefile`
- **关键配置**: `CONFIG_MT753X_GSW`
- **7230v2 相关性**: ★★★★★ **高相关** — MT753x 交换芯片支持

### 999-2756-net-dsa-change-mt753x-agetime-setting-method.patch

- **描述**: 修改 MT753x aging time 设置方法，强制 AGE_UNIT 为 1 秒。
- **影响文件**: `drivers/net/dsa/mt7530.c`
- **关键函数**: `mt7530_set_ageing_time()`
- **7230v2 相关性**: ★★★ DSA 老化时间设置

### 999-2757-net-dsa-add-netlink-support-for-an8855.patch

- **描述**: 为 AN8855 DSA 驱动添加 netlink 支持。
- **影响文件**: `drivers/net/dsa/an8855.c/h`, `Makefile`
- **关键函数**: AN8855 netlink 接口
- **7230v2 相关性**: ★★ AN8855 是 Airoha 芯片，非 MTK 平台

### 999-2758-net-dsa-add-mxl862xx-special-tag-support.patch

- **描述:** 添加 MXL862xx DSA special tag 协议支持。
- **影响文件**: `include/net/dsa.h`, `net/dsa/Kconfig`, `Makefile`
- **关键定义**: `DSA_TAG_PROTO_MXL862_VALUE`, `DSA_TAG_PROTO_MXL862_8021Q_VALUE`
- **7230v2 相关性**: ★★ MaxLinear 芯片

### 999-2759-net-dsa-add-mxl862xx-dsa-driver.patch

- **描述**: 添加 MXL862xx DSA 驱动 Kconfig/Makefile。
- **影响文件**: `drivers/net/dsa/Kconfig`, `Makefile`
- **关键配置**: `obj-y += mxl862xx/`
- **7230v2 相关性**: ★★ MaxLinear 芯片

### 999-2772-net-dsa-fix-vlan-del-to-override-fid.patch

- **描述**: 修复 VLAN 删除时 FID（Filtering ID）覆盖问题。
- **影响文件**: `drivers/net/dsa/mt7530.c`
- **关键函数**: `mt7530_hw_vlan_del()`
- **7230v2 相关性**: ★★★ MT7530 VLAN 修复

---

## 4. PHY / SFP 驱动补丁

### 999-2750-net-phy-aquantia-add-frmware-load-to-config_init.patch

- **描述**: Aquantia PHY 在 `config_init` 中添加固件加载流程（重试路径）。
- **影响文件**: `drivers/net/phy/aquantia/aquantia_main.c`
- **关键函数**: `aqr107_config_init()`, `aqcs109_config_init()`, `aqr_firmware_load()`
- **7230v2 相关性**: ★★ Aquantia PHY 支持（7230v2 可能使用）

### 999-2751-net-phy-aquantia-add-mib-debugfs.patch

- **描述**: 为 Aquantia AQR113C 添加 MIB debugfs（`/sys/kernel/debug/aquantia/phyX`）。
- **影响文件**: `drivers/net/phy/aquantia/`（新增 `aquantia_mib.c`）
- **关键函数**: MIB 统计 dump
- **7230v2 相关性**: ★★ 调试工具

### 999-2752-net-phy-aquantia-add-cux3410.patch

- **描述**: Aquantia cux3410/CuX3410 PHY LED 控制修复（active stretch 和 mask 修正）。
- **影响文件**: `drivers/net/phy/aquantia/aquantia.h`, `aquantia_leds.c`
- **关键函数**: `aqr_phy_led_hw_control_set()`
- **7230v2 相关性**: ★★ 特定 PHY 型号 LED 修复

### 999-2753-net-phy-sfp-support-additional-RollBall-modules.patch

- **描述**: 支持更多 RollBall SFP 模块（ETU ESP-T5-R、OEM TNBYV02-C0X-C3、JESS-LINK P60000BBC001-1）。
- **影响文件**: `drivers/net/phy/sfp.c`
- **关键函数**: `sfp_quirks[]` 新增条目
- **7230v2 相关性**: ★★★ SFP 兼容性扩展

### 999-2754-net-phy-sfp-support-shared-mod-def0-gpio.patch

- **描述**: 将 SFP mod-def0 GPIO 改为共享模式（`GPIOD_FLAGS_BIT_NONEXCLUSIVE`），支持 passive mux 场景。
- **影响文件**: `drivers/net/phy/sfp.c`
- **关键函数**: `gpio_flags[]`
- **7230v2 相关性**: ★★★★★ **高相关** — 与 999-2708 passive mux 配合使用

### 999-2760-net-phy-mediatek-add-i2p5g-support-for-mt7987.patch

- **描述**: 为 MT7987 添加 2.5G PHY 支持。包含 MT7987 和 MT7988 的 PHY ID 以及 firmware 加载。
- **影响文件**: `drivers/net/phy/mediatek/mtk-2p5ge.c`
- **关键定义**: `MTK_2P5GPHY_ID_MT7987`, `MTK_2P5GPHY_ID_MT7988`
- **7230v2 相关性**: ★★★★★ **极高相关** — MT7988 2.5G PHY 驱动基础

### 999-2761-net-phy-check-an-complete-during-get-lpa-eee.patch

- **描述**: 在读取 LPA EEE 前检查 AN（Auto-Negotiation）是否完成。
- **影响文件**: `drivers/net/phy/phy-c45.c`
- **关键函数**: `genphy_c45_read_eee_lpa()`
- **7230v2 相关性**: ★★ EEE 读取健壮性

### 999-2762-net-phy-sfp-add-debug-information.patch

- **描述**: 添加 SFP 调试信息：dump SFP 状态机、系统/线路接口状态、SFP/PHY/Host 链路模式。
- **影响文件**: `sfp.c`, `sfp-bus.c`, `phylink.c`, `mdio-i2c.h`
- **关键函数**: 调试打印
- **7230v2 相关性**: ★★ 调试辅助

### 999-2763-net-phy-marvell-add-features-callback-for-88E1111.patch

- **描述**: 为 Marvell 88E1111 PHY 添加 `features = PHY_GBIT_FEATURES`。
- **影响文件**: `drivers/net/phy/marvell.c`
- **关键函数**: 驱动结构体
- **7230v2 相关性**: ★ Marvell PHY 支持

### 999-2764-net-phy-sfp-add-some-FS-copper-SFP-fixes.patch

- **描述**: 修复 FS copper SFP 模块的问题（Realtek PHY 的 2500Base-X/SGMII 检测逻辑）。
- **影响文件**: `realtek_main.c`, `sfp.c`
- **关键函数**: `rtl822xb_config_init()`
- **7230v2 相关性**: ★★ SFP 兼容性

### 999-2765-net-phy-sfp-add-some-checksum-fail-SFP-war.patch

- **描述**: 添加 checksum 失败的 SFP 模块的 workaround（JESS-LINK、SK-LINK 模块）。
- **影响文件**: `drivers/net/phy/sfp.c`
- **关键函数**: `sfp_module_supported()`
- **7230v2 相关性**: ★★ SFP 兼容性

### 999-2766-net-phy-airoha-add-an8801sb.patch

- **描述**: 添加 Airoha AN8801SB 千兆 PHY 驱动。
- **影响文件**: `drivers/net/phy/Kconfig`, `Makefile`
- **关键配置**: `CONFIG_AIROHA_AN8801_PHY`
- **7230v2 相关性**: ★ 非 MTK 平台

### 999-2768-net-phy-add-an8855-gsw-support.patch

- **描述**: 添加 AN8855 GSW 支持（Airoha 交换芯片）。
- **影响文件**: `drivers/net/phy/Kconfig`, `Makefile`
- **关键配置**: `CONFIG_AN8855_GSW`
- **7230v2 相关性**: ★ 非 MTK 平台

### 999-2769-net-phy-aquantia-add-software-reset-to-aqr107_probe.patch

- **描述**: 在 `aqr107_probe()` 中添加软件复位流程。
- **影响文件**: `drivers/net/phy/aquantia/aquantia_main.c`
- **关键函数**: `aqr107_phy_reset()`
- **7230v2 相关性**: ★★ Aquantia PHY 健壮性

### 999-2770-net-phy-add-mxl862xx-built-in-phy-support.patch

- **描述**: MXL862xx 内置 PHY 支持（MaxLinear GPY 系列扩展）。
- **影响文件**: `drivers/net/phy/mxl-gpy.c`
- **关键定义**: `PHY_ID_MXL862XX`
- **7230v2 相关性**: ★ MaxLinear PHY

### 999-2776-net-phy-mediatek-2p5ge-add-sysfs-support-and-fix-led.patch

- **描述**: 大幅重构 MTK 2.5GE PHY 驱动，添加 sysfs 支持，修复 LED。
- **影响文件**: `drivers/net/phy/mediatek/mtk-2p5ge.c`（~1208 行的大重构）
- **关键函数**: 系统 PM、PHY 控制、固件加载
- **7230v2 相关性**: ★★★★★ **极高相关** — MT7988 2.5G PHY 的关键驱动

---

## 5. Crypto 补丁

### 999-2700-crypto-add-eip197-inside-secure-support-for-kernel-6.6.patch

- **描述**: 修正 EIP197 Inside Secure crypto 引擎的固件加载路径，默认使用 mini 固件。
- **影响文件**: `drivers/crypto/inside-secure/safexcel.c`
- **关键函数**: `eip197_load_firmwares()`
- **7230v2 相关性**: ★ 非网络栈

### 999-2701-crypto-add-aead-3des-md5.patch

- **描述**: 为 Inside Secure crypto 引擎添加 MD5 AEAD 算法支持。
- **影响文件**: `drivers/crypto/inside-secure/safexcel_cipher.c`
- **关键函数**: `safexcel_aead_md5_cra_init()`
- **7230v2 相关性**: ★ 非网络栈

### 999-2702-crypto-avoid-rcu-stall.patch

- **描述**: 修复 crypto 驱动的 RCU stall 问题。
- **影响文件**: `drivers/crypto/inside-secure/safexcel.c`
- **关键函数**: `safexcel_handle_result()`
- **7230v2 相关性**: ★ 非网络栈

---

## 6. 网络栈 / 基础设施补丁

### 999-2730-net-pptp-bypass-seq-check.patch

- **描述**: 旁路 PPTP 数据包的 seq 检查，解决多核场景下的严重丢包。
- **影响文件**: `net/ppp/pptp.c`, `include/uapi/linux/ppp_defs.h`
- **关键函数**: `pptp_rcv_core()`, `PPP_PROTOCOL_CTRL()` 宏
- **7230v2 相关性**: ★★ VPN 相关修复

### 999-2731-per-vlan-gtk-support.patch

- **描述**: 导出 VLAN 注册/注销函数，支持 per-VLAN GTK（Group Temporal Key）。
- **影响文件**: `include/linux/if_vlan.h`, `net/8021q/vlan.c`
- **关键导出**: `register_vlan_dev()`, `unregister_vlan_dev()`, `vlan_setup()`
- **7230v2 相关性**: ★★ WiFi + VLAN 集成

### 999-2735-netfilter-nf_flow_table-support-hw-offload-through-v.patch

- **描述**: 支持通过虚拟接口（bridge/vlan/pppoe）的 HW offload。新增 `ndo_flow_offload_check` 回调。
- **影响文件**: `include/linux/netdevice.h`, `include/net/netfilter/nf_flow_table.h`
- **关键结构**: `flow_offload_hw_path`
- **7230v2 相关性**: ★★★★★ **高相关** — HW offload 的基础框架

### 999-2736-net-8021q-support-hardware-flow-table-offload.patch

- **描述**: 为 802.1q VLAN 设备添加 HW flow table offload 支持。
- **影响文件**: `net/8021q/vlan_dev.c`
- **关键函数**: `vlan_dev_flow_offload_check()`
- **7230v2 相关性**: ★★★ HW offload 链路

### 999-2737-net-bridge-support-hardware-flow-table-offload.patch

- **描述**: 为 bridge 设备添加 HW flow table offload 支持。
- **影响文件**: `net/bridge/br_device.c`
- **关键函数**: `br_flow_offload_check()`
- **7230v2 相关性**: ★★★ HW offload 链路

### 999-2738-net-pppoe-support-hardware-flow-table-offload.patch

- **描述**: 为 PPPoE 设备添加 HW flow table offload 支持。
- **影响文件**: `drivers/net/ppp/ppp_generic.c`, `pppoe.c`, `include/linux/ppp_channel.h`
- **关键函数**: PPPoE offload check
- **7230v2 相关性**: ★★★ HW offload 链路

### 999-2739-net-dsa-support-hardware-flow-table-offload.patch

- **描述**: 为 DSA 设备添加 HW flow table offload 支持（添加 `dsa_port` 到 `flow_offload_hw_path`）。
- **影响文件**: `include/net/netfilter/nf_flow_table.h`, `net/dsa/slave.c`
- **关键字段**: `flow_offload_hw_path.dsa_port`
- **7230v2 相关性**: ★★★ HW offload 链路

### 999-2740-net-macvlan-support-hardware-flow-table-offload.patch

- **描述**: 为 macvlan 设备添加 HW flow table offload 支持。
- **影响文件**: `drivers/net/macvlan.c`
- **关键函数**: macvlan flow offload check
- **7230v2 相关性**: ★★★ HW offload 链路

### 999-2741-mtkhnat-add-support-for-virtual-interface-a.patch

- **描述**: 为 mtkhnat 添加虚拟接口（DS-Lite、6RD）加速支持。扩展 `net_device_path_type`。
- **影响文件**: `include/linux/netdevice.h`, `net/ipv6/ip6_tunnel.c`, `net/ipv6/sit.c`
- **关键枚举**: `DEV_PATH_DSLITE`, `DEV_PATH_6RD`
- **7230v2 相关性**: ★★★ HW offload 隧道加速

### 999-2742-mtkhnat-tnl-interface-offload-check.patch.patch

- **描述**: 为 mtkhnat 添加隧道接口（L2TP）offload check。
- **影响文件**: `include/linux/netdevice.h`, `net/l2tp/l2tp_ppp.c`
- **关键枚举**: `DEV_PATH_TNL`
- **7230v2 相关性**: ★★★ HW offload L2TP 隧道

### 999-2743-mtkhnat-ipv6-fix-pskb-expand-head-limitatio.patch

- **描述**: 修复 mtkhnat IPv6 的 `pskb_expand_head` 限制。在 skb headroom 中复制 `FOE_INFO`。
- **影响文件**: `net/core/skbuff.c`
- **关键函数**: `pskb_expand_head()`, `FOE_INFO_LEN`
- **7230v2 相关性**: ★★★★★ **高相关** — 直接影响 PPE/HNAT 的 IPv6 转发

### 999-2744-mtk-gso-skb-headroom-copy.patch

- **描述**: 添加 `mtk_skb_headroom_copy` 回调，在 GSO 分段时将 headroom 信息复制到新 skb。
- **影响文件**: `include/linux/netdevice.h`, `net/core/dev.c`
- **关键函数**: `validate_xmit_skb()`, `mtk_skb_headroom_copy`
- **7230v2 相关性**: ★★★ GSO 兼容性修复

### 999-2747-crypto-eth-inline.patch

- **描述**: 当 `CONFIG_NET_MEDIATEK_HNAT` 未启用时，定义 `tnl_desc` 结构体。
- **影响文件**: `mtk_eth_soc.h`
- **关键结构**: `tnl_desc`（隧道描述符）
- **7230v2 相关性**: ★★★ HNAT 相关结构体定义

---

## 汇总统计

| 类别 | 数量 | 高相关（★≥4） |
|------|------|-------------|
| mtk_eth_soc 核心补丁 | 35 | 16 |
| HW NAT / PPE | 2 | 2 |
| DSA 交换芯片 | 8 | 3 |
| PHY / SFP | 15 | 3 |
| Crypto | 3 | 0 |
| 网络栈/基础设施 | 11 | 2 |
| **总计** | **74** | **26** |

## 对 7230v2 最关键的补丁（Top 10）

按对 MT7988 平台的重要程度排序：

1. **999-2721** — ETH 端口 link down for NETSYSv3 SER（XGMAC + MT7531 内置 switch）
2. **999-2722** — HQoS 配置 SER 恢复（QDMA 复位后恢复）
3. **999-2708** — Passive mux（SFP/PHY 切换，7230v2 的 SFP 口必需）
4. **999-2745** — HNAT 驱动（硬件 NAT 加速）
5. **999-2711** — RSS 支持（多核收包均衡）
6. **999-2712** — HW LRO 支持（大包吞吐）
7. **999-2728** — 2500Mbps 速率限制（NETSYSv3 QDMA）
8. **999-2729** — XGMAC 速度记录
9. **999-2713** — SER monitor 重构（复位监控）
10. **999-2776** — 2.5GE PHY 驱动（MT7988 内置 PHY）
