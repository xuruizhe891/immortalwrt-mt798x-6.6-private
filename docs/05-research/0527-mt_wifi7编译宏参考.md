# mt_wifi7 编译宏参考

> **版本**: v9.2 | **日期**: 2026-07-07 | **设备**: TL-7DR7230 v2 (MT7988D + MT7992)
> **来源**: 从 0501-MT7992 芯片驱动深度 第17节 独立拆分，经源码验证
> **阅读范围**: 13 个关键编译宏的三层配置链 + 风险评估

---

## 配置链通用说明

每个宏经过三层映射到达编译：

```
.config (CONFIG_MTK_WIFI7_XXX=y)
  → Makefile:294 PKG_KCONFIG 变量映射 (CONFIG_XXX=y)
    → config.mk / config_ap.mk / config_chipset.mk WFLAGS (-DYYY)
      → 源码 #ifdef YYY
```

`PKG_KCONFIG` 列表在 `Makefile` 第 15-292 行。WFLAGS 定义在 `config.mk`（598行）、`config_ap.mk`、`config_chipset.mk`。

---

## 1. TCP_RACK -- TCP ACK 缩减

**配置链**：`.config` `CONFIG_MTK_WIFI7_TCP_RACK_SUPPORT=y` → `PKG_KCONFIG` `CONFIG_TCP_RACK_SUPPORT=y` → `config.mk:209-211` `WFLAGS += -DREDUCE_TCP_ACK_SUPPORT`。默认关闭（`config_common.mk:44` `CONFIG_TCP_RACK_SUPPORT=n`）。

**涉及源文件**：`common/cmm_tcprack.c`（1326行，`ReduceTcpAck` 函数 L773）、`include/cmm_tcprack.h`（`ReduceAckUpdateDataCnx` 声明 L190）、`ap/ap_data.c`（L4287-4291 `#ifdef REDUCE_TCP_ACK_SUPPORT`）。

**功能**：在 WiFi 驱动的 TX 发包路径上注入 TCP ACK 缩减逻辑。检测到 TCP ACK 包时，如果同方向有更晚的 ACK 在队列中，则丢弃较早的 ACK 以节省空口带宽。维护 per-adapter 的 TCP 连接哈希表。

**数据路径影响**：有。`ap_data.c` 的 TX 转发路径上 `ReduceAckUpdateDataCnx()` + `ReduceTcpAck()` 双重调用，每个包都做 TCP 头解析和哈希查找，持 spinlock。

**风险**：高。已知在 v9.2-debug 中触发 kernel panic（IPv6 DAD 邻居请求包经过 WiFi 接口时 `ReduceTcpAck` 访问野指针）。生产固件已默认关闭。

**建议**：坚决关闭。TCP ACK 缩减在 WiFi AP 场景收益有限。

---

## 2. TPC -- 发射功率控制 (802.11h)

**配置链**：`config.mk:410-412` `WFLAGS += -DTPC_SUPPORT`。

**涉及源文件**：`common/spectrum.c`、`chip/mcu/mt_cmd.c`（`MtCmdTpcFeatureCtrl` L15268）、`ap/ap_cfg.c`（TPC ioctl L1618）。

**功能**：802.11h TPC 机制。处理 STA 的 TPC Request action frame，维护 `pTpcReqTab` 哈希表，向固件发送 `EXT_CMD_ID_TX_POWER_FEATURE_CTRL` 命令设置功率上限。支持 V0/V1 两种格式。

**数据路径影响**：无。仅在 action frame 接收路径和初始化时执行。

**风险**：低。被动响应，标准 802.11h 合规要求。

**建议**：保留。

---

## 3. ICAP -- 内部 IQ 采集

**配置链**：`config.mk:217-219` `WFLAGS += -DINTERNAL_CAPTURE_SUPPORT`。

**涉及源文件**：`chip/mcu/mt_cmd.c`（ICAP IQ 数据采集 L554,1232,2822）、`chip/mt7992/mt7992.c`（L13161）、`include/icap.h`（核心数据结构）。

**功能**：从 WiFi 基带采集原始 IQ 样本。通过 `EXT_CMD_RF_TEST` 的 `GET_ICAP_CAPTURE_STATUS` / `GET_ICAP_RAW_DATA` 子命令控制。驱动分配 `pAd->icap_ctrl` buffer（几十 KB）。

**数据路径影响**：无。按需触发。

**风险**：中低。正常 AP 运行时不主动采集。与 SPECTRUM 共享部分代码。

**建议**：按需关闭。

---

## 4. SPECTRUM -- WiFi 频谱分析

**配置链**：`config.mk:221-223` `WFLAGS += -DWIFI_SPECTRUM_SUPPORT`。

**涉及源文件**：`chip/mcu/mt_cmd.c`、`chip/mt7992/mt7992.c`（L13169）、`ap/ap_cfg.c`（L6539,10263）。

**功能**：使能硬件频谱扫描，测量各信道噪声和干扰强度。通过 `EXT_CMD_RF_TEST` 触发，返回各信道 RSSI/噪声数据。

**数据路径影响**：无。按需触发。

**风险**：低。运维常用工具。

**建议**：保留。

---

## 5. CAL_BIN_FILE -- 校准文件（死代码）

**配置链**：`PKG_KCONFIG` `CONFIG_CAL_BIN_FILE_SUPPORT=y` → Makefile `ccflags-y += -DCAL_BIN_FILE_SUPPORT`。

**涉及源文件**：仅 `ate/include/mt_testmode.h:261` 一处 `#if defined(CAL_BIN_FILE_SUPPORT) && defined(MT7615)` -- 限定 MT7615 芯片。

**功能**：允许从外部二进制文件加载 PA 校准数据。对 MT7992/MT7990/MT7993 无任何实际代码激活。

**风险**：可忽略。MT7615 时代残留。

**建议**：坚决关闭。

---

## 6. FDB -- 固件调试器

**配置链**：`config_chipset.mk` 三个芯片配置块（MT7990/MT7992/MT7993）各有一组 `WFLAGS += -DMT_FDB`。当前三块均已设为 `CONFIG_FDB_SUPPORT=n`（注释 "per N12 analysis: can halt firmware CPU"）。

**涉及源文件**：`chip/mcu/mt_fdb.c`（719行，整个文件被 `#ifdef MT_FDB` 包裹）、`include/mcu/mt_fdb.h`（23个 DI 命令枚举 L236-269）、`ap/ap_cfg.c`（`fdbn9log`/`fdbcr4log` proc 入口 L2661）。

**DI 命令全集**（`mt_fdb.h:236-269`）：读写固件内存（`DIC_READ1~4`/`DIC_WRITE1~4` 0x1001-0x1006）、暂停/恢复/单步固件 CPU（`DIC_FDB_ENABLE` 0x1101 / `DIC_FDB_STOP` 0x1109）、读写 CPU 寄存器（0x1110-0x1111）、dump 任务/栈（0x1112-0x1113）、watchpoint（0x1120-0x1122）、远程调用固件函数（`DIC_FDB_FUNC_CALL` 0x1123）。

**数据路径影响**：正常运行无影响。但 `DIC_FDB_ENABLE` 会暂停固件 CPU，所有 WiFi 数据收发完全中断。

**风险**：高。等同于 JTAG 调试器--可暂停固件、修改内存、操作寄存器。任何误触发可导致 WiFi 服务完全中断。

**建议**：已关闭（`config_chipset.mk` 三块均为 `=n`）。

---

## 7. TXRX_STAT -- 收发统计

**配置链**：`config_ap.mk:458-460` `WFLAGS += -DTXRX_STAT_SUPPORT`。

**涉及源文件**：`ap/ap_data.c`（100+ 处 `#ifdef TXRX_STAT_SUPPORT`）、`ap/ap_cfg.c`（`radio_stat`/`rate_report` 注册）、`chip/mt7992/mt7992.c`（L13461）。

**功能**：在 TX 完成和 RX 完成回调中更新精细计数器，覆盖 per-BSS/per-STA 的 100+ 统计项（包数/字节/吞吐/PER、每 AC 分布、4 天线 RSSI、TX/RX 详细统计、加密统计）。

**数据路径影响**：有。每包完成后额外执行计数器递增，对吞吐轻微影响（约 1-3%）。

**风险**：中。标准运维需求，`radio_stat` 和 `rate_report` 是最常用的排障命令。

**建议**：保留。

---

## 8. ANTENNA_CONTROL -- 天线流数动态控制

**配置链**：`config.mk:422-424` `WFLAGS += -DANTENNA_CONTROL_SUPPORT`。

**涉及源文件**：`ap/ap.c`（`Antenna_Control_Init` L1044）、`chip/mcu/mt_cmd.c`（信道切换时覆盖 TxStream/RxStream）、`feature/txbf/cmm_txbf_mt.c`（TxBF 天线配置）。

**功能**：允许动态修改 Tx/Rx 天线流数。信道切换时覆盖固件默认的 `TxStream`/`RxStream` 字段。与 TxBF、DFS 联动。

**数据路径影响**：无。配置在信道切换时一次性下发。

**风险**：中高。误配置（如设为硬件不支持流数）会导致固件 crash 或 RF 异常。

**建议**：关闭。标准场景不需要动态天线控制。

---

## 9. NF_SUPPORT -- 噪声基底（无效宏）

**配置链**：`PKG_KCONFIG` 中有 `CONFIG_NF_SUPPORT=y`，但 `config.mk` / `config_ap.mk` 中没有对应的 `-DNF_SUPPORT` WFLAGS。源码中 `#ifdef NF_SUPPORT` 的代码块永远不会被编译。

**功能**：实际生效的噪声检测由另一个独立宏 `NF_SUPPORT_V2` 驱动（固件通过 event 上报噪声值）。

**风险**：无（宏未生效）。

**建议**：关闭。`.config` 与 WFLAGS 不一致的残留选项。

---

## 10. RA_PHY_RATE -- 速率适配管理

**配置链**：`config.mk:275-277` `WFLAGS += -DCONFIG_RA_PHY_RATE_SUPPORT`。

**涉及源文件**：`ap/ap_cfg.c`（`mgmtrate`/`highprirate` ioctl）、`ap/ap_data.c`（TX 路径速率选择）、`protocol/` 各协议层的 Supported MCS IE 设置。

**功能**：允许配置管理帧/高优先级帧的发送速率，以及各协议层（HT/VHT/HE/EHT）的 Supported MCS Set。提供 `mgmtrate`、`highprirate`、`suprateset` 等 7 个 ioctl 命令。

**数据路径影响**：有。TX 路径根据 per-STA 速率配置选择发送速率。

**风险**：低中。错误配置可能导致部分客户端无法关联，但不影响稳定性。

**建议**：保留。速率管理是现场排障的重要手段。

---

## 11. AMPDU_CONF -- A-MPDU 聚合参数

**配置链**：`config_ap.mk:445-447` `WFLAGS += -DAMPDU_CONF_SUPPORT`。

**涉及源文件**：`common/cmm_cfg.c`（`Set_AMPDU_MPDU_Count` L7011）、`ap/ap_cfg.c`（AMPDU ioctl L2101,3059）。

**功能**：配置每个 A-MPDU 最大 MPDU 帧数（1-1024，默认 1024）。通过 `CFGINFO_AGG_AC_LIMT_FEATURE` 向固件下发每 AC 的聚合限制。

**数据路径影响**：无。配置下发时一次性生效。

**风险**：低。

**建议**：保留。

---

## 12. AIR_MONITOR -- 空口监控

**配置链**：`config_ap.mk:302-305` `WFLAGS += -DAIR_MONITOR`。

**涉及源文件**：`ap/ap_cfg.c`（监控 ioctl 注册 L812,8457,26780）、`ap/ap_data.c`（TX/RX 路径 `IS_ENTRY_MONITOR` 检查）、`hw_ctrl/cmm_asic.c`（`asic_set_air_mon_enable/rule/idx` L4089-4112）。

**功能**：对指定 STA 的无线帧实时捕获和分析。用户接口：`mnt_en`/`mnt_rule`/`mnt_sta[0-15]`/`mnt_show` 等 9 个 ioctl。最多监控 16 个 STA。

**数据路径影响**：有。TX/RX 热路径中增加 per-packet 的 monitor 标记检查。

**风险**：中高。持续启用且监控大量 STA 时影响吞吐。

**建议**：生产固件关闭。

---

## 13. ATE -- 工厂产测模式

**配置链**：`config.mk:125-128` `WFLAGS += -DCONFIG_ATE -I$(TOP_DIR)/ate/include`。

**涉及源文件**：`ate/ate_agent.c`（2762行，产测命令分发）、`ap/ap_cfg.c`（40+ ATE ioctl 注册 L1204-2914）、`common/rtmp_init_inf.c`（ATE 模块初始化）。

**功能**：将 WiFi 芯片置于 RF 测试模式，完全绕过正常协议栈。`ATE_ON(pAd)` 返回 TRUE 时：不发送 Beacon、不响应 Probe Request、不维护关联状态。提供 40+ ioctl 命令覆盖 TX 测试（MCS/带宽/功率/天线等 15 项）、RX 测试（3 项）、EEPROM 读写（4 项）、TxBF 校准（6 项）、TSSI 校准（4 项）。

**数据路径影响**：完全替代正常协议栈。

**风险**：高。误触发可导致 AP 完全中断、FCC/CE 合规违规、EEPROM 被修改。

**建议**：生产固件坚决关闭。

---

## 14. 决策参考表

| 宏 | 风险 | 数据路径影响 | 当前默认 | 建议 |
|----|------|-------------|---------|------|
| TCP_RACK | 高（已知崩溃） | 是 | `=n` | 关 |
| FDB | 高（可暂停固件） | 否 | `=n` | 关 |
| ATE | 高（替代协议栈） | 完全替代 | 按 `.config` | 关 |
| AIR_MONITOR | 中高 | 是（per-packet） | 按 `.config` | 关 |
| ANTENNA_CONTROL | 中高 | 否 | 按 `.config` | 关 |
| ICAP | 中低 | 否 | 按 `.config` | 按需 |
| CAL_BIN_FILE | 可忽略（死代码） | 否 | 按 `.config` | 关 |
| NF_SUPPORT | 无（未生效） | 否 | 按 `.config` | 关 |
| TXRX_STAT | 中 | 是（per-packet） | 按 `.config` | 保留 |
| SPECTRUM | 低 | 否 | 按 `.config` | 保留 |
| TPC | 低 | 否 | 按 `.config` | 保留 |
| RA_PHY_RATE | 低中 | 是（速率选择） | 按 `.config` | 保留 |
| AMPDU_CONF | 低 | 否 | 按 `.config` | 保留 |

---

## 交叉引用

| 文档 | 关联内容 |
|------|---------|
| 0501-MT7992芯片驱动深度 | 芯片级 BBPInit/init_mac_cr 空函数分析（第17.4节 已保留在 0501 中）|
| 0506-内核补丁深度分析 | 内核补丁中的编译选项对应关系 |
| docs/04-命令行排障手册 | 附录 A 编译宏完整参考（本文的简短版本）|

---

## 修改记录

> **2026-07-07**：从 0501 第17节 独立拆分，经源码逐宏验证
