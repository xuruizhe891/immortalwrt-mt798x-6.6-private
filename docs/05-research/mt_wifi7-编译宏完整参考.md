# MT7992 mt_wifi7 编译宏完整参考

> 适用：TL-7DR7230 v2，MT7992 闭源 mt_wifi7 驱动，内核 6.6。
> 本文覆盖 13 个可配置编译宏的源码级分析：配置链、WFLAGS 映射、涉及源文件、固件命令、数据路径影响、风险评估。
> 编写日期：2026-06-28，基于 commit a18b637553 之后源码全量阅读。

---

## 目录

1. TCP_RACK_SUPPORT
2. TPC_SUPPORT
3. ICAP_SUPPORT
4. SPECTRUM_SUPPORT
5. CAL_BIN_FILE_SUPPORT
6. FDB_SUPPORT
7. TXRX_STAT_SUPPORT
8. ANTENNA_CONTROL_SUPPORT
9. NF_SUPPORT
10. RA_PHY_RATE_SUPPORT
11. AMPDU_CONF_SUPPORT
12. AIR_MONITOR
13. ATE_SUPPORT

---

## 配置链通用说明

每个宏经过三层映射到达编译：

```
.config (CONFIG_MTK_WIFI7_XXX=y)
  → Makefile PKG_KCONFIG 变量映射 (CONFIG_XXX=y)
    → config.mk / config_ap.mk / config_chipset.mk WFLAGS (-DXXX)
      → 源码 #ifdef XXX / #if defined(XXX)
```

`PKG_KCONFIG` 列表在 `package/mtk/drivers/mt_wifi7/Makefile` 第 15-292 行。
WFLAGS 定义在 `package/mtk/drivers/mt_wifi7/src/mt_wifi/mk/config/` 目录的各 `.mk` 文件。
额外 `ccflags-y` 在 `src/mt_wifi_ap/Makefile` 和 `src/mt_wifi/os/linux/Makefile.mt_wifi_ap`。

---

## 1. TCP_RACK_SUPPORT

### 配置链

| 层级 | 名称 | 值 |
|------|------|-----|
| `.config` | `CONFIG_MTK_WIFI7_TCP_RACK_SUPPORT` | `=y` 或 `not set` |
| PKG_KCONFIG | `CONFIG_TCP_RACK_SUPPORT` | `=y` |
| `config_ap.mk` L469-471 | `WFLAGS += -DREDUCE_TCP_ACK_SUPPORT` | |

### 涉及源文件

| 文件 | 关键行 | 功能 |
|------|--------|------|
| `os/linux/plug_in/tcp_rack.c` | 1-367 | TCP RACK 核心逻辑 |
| `os/linux/plug_in/tcp_rack.h` | 1-78 | 数据结构定义 |
| `ap/ap_data.c` | 多处 `#ifdef REDUCE_TCP_ACK_SUPPORT` | TX 路径中的 ACK 缩减调用点 |
| `include/rtmp.h` | `ReduceTcpAckInfo` 结构体 | per-adapter TCP RACK 状态 |

### 功能描述

在 WiFi 驱动的 TX 发包路径上注入 TCP ACK 缩减逻辑。检测到 TCP ACK 包时，如果同方向有更晚的 ACK 在队列中，则丢弃较早的 ACK 以节省空口带宽。

核心函数 `ReduceTcpAck()`：检查 `skb` 是否为 TCP ACK，通过五元组 hash 查找已有的 ACK 条目，决定丢弃或替换。维护 per-adapter 的 `ReduceTcpAckInfo` 哈希表。

### 固件命令

无。纯驱动侧软件逻辑。

### 数据路径影响

**是**。在 `ap_data.c` 的 `ap_tx_ok_update()` 和 `rt28xx_packet_xmit()` 调用链上，每个发出的包都要经过 TCP ACK 检测逻辑。

### 已知问题

**v9.2-debug 中导致 kernel panic**。调用链 `ndisc_send_ns → ip6_output → __dev_queue_xmit → rt28xx_send_packets → ReduceTcpAck` 中访问野指针崩溃。IPv6 DAD 的邻居请求包通过 WiFi 接口发出时触发。

### 风险评估

**高**。当前版本导致确定性崩溃。即使修复野指针问题，该功能在发包热路径上增加了 per-packet hash 查找开销。

### 建议

**生产固件关闭**。TCP ACK 缩减在 WiFi AP 场景下收益有限（ACK 包本身很小），风险远大于收益。

---

## 2. TPC_SUPPORT

### 配置链

| 层级 | 名称 | 值 |
|------|------|-----|
| `.config` | `CONFIG_MTK_WIFI7_TPC_SUPPORT` | `=y` |
| PKG_KCONFIG | `CONFIG_TPC_SUPPORT` | `=y` |
| `config.mk` L410-412 | `WFLAGS += -DTPC_SUPPORT` | |

### 涉及源文件

| 文件 | 关键行 | 功能 |
|------|--------|------|
| `common/spectrum.c` | 545, 1726, 1938, 2070, 2329 | TPC Request/Report action frame 处理 |
| `chip/mcu/mt_cmd.c` | 15268 | `MtCmdTpcFeatureCtrl()` |
| `chip/mcu/cmm_fw_uni_cmd.c` | 24019 | Unified command 版 TPC 控制 |
| `include/spectrum.h` | 170 | TPC 数据结构 |
| `include/rtmp.h` | 3435 | `TPC_REQ_ENTRY` 哈希表 |
| `include/mcu/mt_cmd.h` | 9957 | `CMD_POWER_TPC_CTRL_T` 结构体 |
| `ap/ap_cfg.c` | 1618 | TPC ioctl 处理 |

### 功能描述

实现 802.11h TPC（Transmit Power Control）机制。处理 STA 发来的 TPC Request action frame（`IE_TPC_REQUEST`），维护 `pTpcReqTab` 哈希表（按 DialogToken 索引）。根据请求向固件发送 `EXT_CMD_ID_TX_POWER_FEATURE_CTRL` 命令设置指定频段/信道的最大发射功率上限。

支持 V0/V1 两种功率控制格式（`TPC_FEATURE_CTRL_V0`/`V1`）。V1 增加了 per-band 独立功率配置。

### 固件命令

| 命令 | 目标核 | 触发条件 |
|------|--------|---------|
| `EXT_CMD_ID_TX_POWER_FEATURE_CTRL` | N9 (HOST2N9) | STA 发送 TPC Request 时，驱动解析后下发 |

参数：`TpcPowerValue`（dBm 单位）、band_idx、中心信道号。

### 数据路径影响

无。仅在 action frame 接收路径和初始化时执行，不参与数据收发的热路径。

### 风险评估

**低**。被动响应机制，仅在 STA 主动请求时才发送固件命令。初始化时发送一次配置命令。属于标准 802.11h 合规要求。

### 建议

**保留**。不影响稳定性，提供合规的功率管理。

---

## 3. ICAP_SUPPORT（Internal Capture）

### 配置链

| 层级 | 名称 | 值 |
|------|------|-----|
| `.config` | `CONFIG_MTK_WIFI7_ICAP_SUPPORT` | `=y` |
| PKG_KCONFIG | `CONFIG_ICAP_SUPPORT` | `=y` |
| `config.mk` L217-219 | `WFLAGS += -DINTERNAL_CAPTURE_SUPPORT` | |

### 涉及源文件

| 文件 | 关键行 | 功能 |
|------|--------|------|
| `chip/mcu/mt_cmd.c` | 554, 1232, 2822, 2833 | ICAP IQ 数据采集 MCU 命令 |
| `chip/mt7992/mt7992.c` | 13161 | MT7992 芯片 ICAP 初始化 |
| `common/cmm_info.c` | 19087-19588 | ICAP ioctl/proc 信息导出 |
| `common/rtmp_init.c` | 1393 | ICAP buffer 分配与释放 |
| `common/rtmp_init_inf.c` | 1087 | ICAP 接口层初始化 |
| `include/icap.h` | 29-183 | ICAP 核心数据结构 |
| `include/mcu/mt_cmd.h` | 2161, 9044 | ICAP MCU 命令结构体 |
| `include/rtmp.h` | 7300, 12697 | 全局 ICAP 状态字段 |

### 功能描述

Internal Capture：驱动从 WiFi 基带采集原始 IQ 样本数据。通过 `EXT_CMD_RF_TEST` 命令控制 ICAP 硬件：

- `GET_ICAP_CAPTURE_STATUS`：查询 ICAP 捕获状态（是否正在采集、采集进度）
- `GET_ICAP_RAW_DATA`：读取捕获的原始 IQ 数据

驱动初始化时分配 `pAd->icap_ctrl` 专用 buffer。卸载时释放。通常配合产测工具（ATE/WLAN Service）使用以分析 RF 链路性能（EVM、频率偏移等）。

### 固件命令

| 命令 | 目标核 | 触发条件 |
|------|--------|---------|
| `EXT_CMD_RF_TEST` (action=`GET_ICAP_CAPTURE_STATUS`) | N9 | 手动触发（ioctl） |
| `EXT_CMD_RF_TEST` (action=`GET_ICAP_RAW_DATA`) | N9 | 手动触发（ioctl） |

### 数据路径影响

无直接 per-packet 开销。但在 `#if defined(INTERNAL_CAPTURE_SUPPORT) || defined(WIFI_SPECTRUM_SUPPORT)` 的联合条件分支中增加了少量运行时检查。

### 风险评估

**中低**。命令按需触发，正常 AP 运行时不主动采集。初始化时分配额外内存（ICAP buffer 约几十 KB）。与 SPECTRUM_SUPPORT 共享部分代码路径。

### 建议

**可按需关闭**。日常运维不需要，调试 RF 问题时才用。

---

## 4. SPECTRUM_SUPPORT（WiFi 频谱）

### 配置链

| 层级 | 名称 | 值 |
|------|------|-----|
| `.config` | `CONFIG_MTK_WIFI7_SPECTRUM_SUPPORT` | `=y` |
| PKG_KCONFIG | `CONFIG_SPECTRUM_SUPPORT` | `=y` |
| `config.mk` L221-223 | `WFLAGS += -DWIFI_SPECTRUM_SUPPORT` | |

### 涉及源文件

| 文件 | 关键行 | 功能 |
|------|--------|------|
| `chip/mcu/mt_cmd.c` | 819, 2822, 2833 | Spectrum MCU 命令 |
| `chip/mt7992/mt7992.c` | 13169 | MT7992 chip spectrum 初始化 |
| `ap/ap_cfg.c` | 6539, 10263 | Spectrum ioctl 注册 |
| `common/cmm_info.c` | 19285-19404 | Spectrum 信息展示 |
| `include/oid.h` | 1832 | Spectrum OID 定义 |

### 功能描述

WiFi 频谱分析：使能硬件频谱扫描，测量各信道的噪声和干扰强度。与 ICAP 共享底层硬件通路（多处 `#if defined(INTERNAL_CAPTURE_SUPPORT) || defined(WIFI_SPECTRUM_SUPPORT)` 联合判断）。通过 `EXT_CMD_RF_TEST` 触发固件扫描，返回各信道的 RSSI/噪声数据。用户态通过 `iwpriv` 命令查询结果。

### 固件命令

| 命令 | 目标核 | 触发条件 |
|------|--------|---------|
| `EXT_CMD_RF_TEST` (action=SPECTRUM) | N9 | 手动触发（ioctl） |

### 数据路径影响

无直接 per-packet 开销。按需触发。

### 风险评估

**低**。按需触发，不影响数据面。运维场景有用（排查同频干扰时查看各信道噪声水平）。

### 建议

**保留**。日常运维常用工具。

---

## 5. CAL_BIN_FILE_SUPPORT（校准文件）

### 配置链

| 层级 | 名称 | 值 |
|------|------|-----|
| `.config` | `CONFIG_MTK_WIFI7_CAL_BIN_FILE_SUPPORT` | `=y` |
| PKG_KCONFIG | `CONFIG_CAL_BIN_FILE_SUPPORT` | `=y` |
| `src/mt_wifi_ap/Makefile` L135 | `ccflags-y += -DCAL_BIN_FILE_SUPPORT` | |
| `src/mt_wifi/os/linux/Makefile.mt_wifi_ap` L123 | 同上 | |

### 涉及源文件

| 文件 | 关键行 | 功能 |
|------|--------|------|
| `ate/include/mt_testmode.h` | 261 | `MtATE_PA_Trim_Proc()` 声明（仅 MT7615） |

### 功能描述

允许驱动从外部二进制文件加载 PA 功率放大器校准数据。`MtATE_PA_Trim_Proc()` 仅在 MT7615 芯片上实现，且被 `#ifdef MT7615` 限定。

**关键发现：此宏对 MT7992 / MT7990 / MT7993 无任何实际代码激活。** 整个驱动源码中仅 `mt_testmode.h` 有一行声明，且受 MT7615 芯片限定。这是旧 SDK（MT7615 时代）残留的编译宏，在 WiFi 7 平台上完全是死代码。

### 固件命令

无。

### 数据路径影响

无。

### 风险评估

**可忽略**。对 MT799x 无运行时效果。但在 `.config` 中占用一个配置项，未来可能引起混淆（用户可能以为校准数据来源有问题）。

### 建议

**坚决关闭**。死代码不应留在配置中。

---

## 6. FDB_SUPPORT（固件调试器）

### 配置链

| 层级 | 名称 | 值 |
|------|------|-----|
| `.config` | `CONFIG_MTK_WIFI7_FDB_SUPPORT` | `=y` |
| PKG_KCONFIG | `CONFIG_FDB_SUPPORT` | `=y` |
| `config_chipset.mk` L95-97 / L171-173 / L245-247 | `WFLAGS += -DMT_FDB` | |

MT7990、MT7992、MT7993 三个芯片配置块中均硬编码了 `CONFIG_FDB_SUPPORT=y` 和对应的 WFLAGS。

### 涉及源文件

| 文件 | 关键行 | 功能 |
|------|--------|------|
| `chip/mcu/mt_fdb.c` | 22-719 (`#ifdef MT_FDB` 包裹整个文件) | FDB 调试命令核心实现 |
| `include/mcu/mt_fdb.h` | 22-238 | DI 命令 ID 枚举、CPU 寄存器定义 |
| `ap/ap_cfg.c` | 2661 | 注册 `fdbn9log`/`fdbcr4log` proc 入口 |
| `ap/ap.c` | 6734 | FDB 功能开关处理 |

### 功能描述

**固件调试器（Firmware Debug，FDB）**：通过 DI（Debug Interface）命令直接访问 WiFi 固件的 N9/CR4 CPU 内部状态，功能等同于 JTAG 调试器。

#### DI 命令全集（`enum DI_CMD`）

**读/写内存**：

| 命令 | ID | 功能 |
|------|-----|------|
| `DIC_READ1` | 0x1001 | 读固件内存（1 字节） |
| `DIC_READ2` | 0x1002 | 读固件内存（2 字节） |
| `DIC_READ4` | 0x1003 | 读固件内存（4 字节） |
| `DIC_WRITE1` | 0x1004 | 写固件内存（1 字节） |
| `DIC_WRITE2` | 0x1005 | 写固件内存（2 字节） |
| `DIC_WRITE4` | 0x1006 | 写固件内存（4 字节） |

**调试控制**：

| 命令 | ID | 功能 |
|------|-----|------|
| `DIC_FDB_ENABLE` | 0x1101 | **暂停固件 CPU**（类似 JTAG halt） |
| `DIC_FDB_DISABLE` | 0x1102 | 恢复固件运行 |
| `DIC_FDB_HW_BKPT_SET` | 0x1103 | 设置硬件断点 |
| `DIC_FDB_HW_BKPT_DELETE` | 0x1104 | 删除硬件断点 |
| `DIC_FDB_HW_BKPT_ENABLE` | 0x1105 | 启用硬件断点 |
| `DIC_FDB_HW_BKPT_DISABLE` | 0x1106 | 禁用硬件断点 |
| `DIC_FDB_CONTINUE` | 0x1107 | 断点后继续执行 |
| `DIC_FDB_STEP` | 0x1108 | 单步执行 |
| `DIC_FDB_STOP` | 0x1109 | 停止执行 |

**寄存器/栈操作**：

| 命令 | ID | 功能 |
|------|-----|------|
| `DIC_FDB_GET_CPU_REG` | 0x1110 | 读 CPU 寄存器（支持 NDS32 全部 SR） |
| `DIC_FDB_SET_CPU_REG` | 0x1111 | 写 CPU 寄存器 |
| `DIC_FDB_GET_TASK` | 0x1112 | dump 当前任务信息 |
| `DIC_FDB_GET_STACK` | 0x1113 | dump 调用栈 |

**Watchpoint（监视点）**：

| 命令 | ID | 功能 |
|------|-----|------|
| `DIC_FDB_WATCH` | 0x1120 | 设置监视点（数据访问断点） |
| `DIC_FDB_RWATCH` | 0x1121 | 设置读监视点 |
| `DIC_FDB_AWATCH` | 0x1122 | 设置写监视点 |

**远程调用**：

| 命令 | ID | 功能 |
|------|-----|------|
| `DIC_FDB_FUNC_CALL` | 0x1123 | 远程调用固件函数 |

#### proc 导出

- `fdbn9log`：dump N9 核心状态（ASSERT/EXCEPTION、调用栈寄存器、约 130 个固件全局变量）
- `fdbcr4log`：dump CR4 核心状态（心跳、Task/PC、异常、SER 各阶段、PDMA 寄存器）

### 固件命令

通过 `HostAccessFwCr()` 直接 MMIO 读写固件 CR 地址空间（`CR4_CMD_CR` / `CR4_TRIGGER_CR` / `CR4_RET0_CR`），不走 unified command 通道。

### 数据路径影响

正常运行时无影响。但 `DIC_FDB_ENABLE` 会**暂停固件 CPU 执行**，此时所有 WiFi 数据收发完全中断。`DIC_WRITE*` 可能修改固件内存导致崩溃。

### 风险评估

**高**。这个功能等同于 JTAG 调试器——它可以暂停固件、修改内存、操作寄存器。任何误触发（包括用户态 `iwpriv` 命令）可立即导致 WiFi 服务完全中断。`DIC_WRITE*` 如果写入错误地址会导致固件崩溃。

### 建议

**生产固件关闭**。仅在固件开发调试时启用。注意 `config_chipset.mk` 中硬编码了 `CONFIG_FDB_SUPPORT=y`，关闭需同时删除硬编码。

---

## 7. TXRX_STAT_SUPPORT（收发统计）

### 配置链

| 层级 | 名称 | 值 |
|------|------|-----|
| `.config` | `CONFIG_MTK_WIFI7_TXRX_STAT_SUPPORT` | `=y` |
| PKG_KCONFIG | `CONFIG_TXRX_STAT_SUPPORT` | `=y` |
| `config_ap.mk` L458-460 | `WFLAGS += -DTXRX_STAT_SUPPORT` | |

### 涉及源文件（仅列主要文件）

| 文件 | 关键行 | 功能 |
|------|--------|------|
| `ap/ap_data.c` | 19, 99, 122, 130, 187, 205, 1651, 2245, 2717, 3353, 3737, 3994, 4035, 4317, 4367, 4515, 4661, 4718, 4772, 4786, 5233 | TX/RX 每包统计更新 |
| `ap/ap_cfg.c` | 2608, 15230 | `radio_stat`/`rate_report` 注册 |
| `chip/mcu/andes_mt.c` | 2847, 3836 | MCU 统计初始化/查询 |
| `chip/mt7992/mt7992.c` | 13461 | MT7992 芯片统计初始化 |

### 功能描述

收发统计引擎：在 TX 完成和 RX 完成的回调中更新精细计数器。

**TX 路径统计（`ap_tx_ok_update` / `ap_tx_drop_update`）**：
- per-BSS：`TxPacketDroppedCount`
- per-Radio：`TxPacketDroppedCount`
- per-STA（`TrEntry`）：`TxDropCount`、`TxCount`

**RX 路径统计**：
- per-STA：`RxCount`、`RxErrorCount`

统计字段共 100+ 项，涵盖：
- 基本统计（包数/字节数/吞吐/PER）
- 每 AC 数据分布（BK/BE/VI/VO）
- 天线 RSSI（4 天线独立报告）
- TX 详细统计（A-MPDU/重试/ACK 失败/分片/管理帧/Bar/Ba 等 20+ 项）
- RX 详细统计（FCS 错误/FIFO 满/重复帧/Beacon 等 10+ 项）
- 加密统计（TKIP/CCMP 解密错误/重放检测/MIC 错误 8 项）

### 固件命令

| 命令 | 目标核 | 触发条件 |
|------|--------|---------|
| `UNI_CMD_ID_GET_TXRX_STAT` | N9 | 查询固件侧统计数据时 |
| 统计事件 (event) | 自动上报 | 固件周期性或阈值触发 |

### 数据路径影响

**是**。TX 发包热路径（`ap_data.c`）中 100+ 处 `#ifdef TXRX_STAT_SUPPORT` 增加了统计更新逻辑。每条包完成时额外执行计数器递增操作。对吞吐有轻微影响（约 1-3%），但属于可接受的运维开销。

### 风险评估

**中**。per-packet 开销但属于标准运维需求。计数器溢出或统计结构损坏不会影响数据路径稳定性（统计独立于转发逻辑）。

### 建议

**保留**。运维必需的统计能力。`radio_stat` 和 `rate_report` 是最常用的现场排障命令。

---

## 8. ANTENNA_CONTROL_SUPPORT

### 配置链

| 层级 | 名称 | 值 |
|------|------|-----|
| `.config` | `CONFIG_MTK_WIFI7_ANTENNA_CONTROL_SUPPORT` | `=y` |
| PKG_KCONFIG | `CONFIG_ANTENNA_CONTROL_SUPPORT` | `=y` |
| `config.mk` L422-424 | `WFLAGS += -DANTENNA_CONTROL_SUPPORT` | |

### 涉及源文件

| 文件 | 关键行 | 功能 |
|------|--------|------|
| `ap/ap.c` | 1044 | `Antenna_Control_Init()` |
| `ap/ap_cfg.c` | 2392, 2942 | 天线控制 ioctl |
| `chip/mcu/mt_cmd.c` | 2436, 2624 | 信道切换时覆盖 TxStream/RxStream |
| `chip/mcu/cmm_fw_uni_cmd.c` | 6464 | Unified 信道切换流数设置 |
| `common/rt_channel.c` | 2917, 2921 | 信道切换天线选择 |
| `feature/txbf/cmm_txbf_mt.c` | 724, 1487 | TxBF 校准的天线配置 |
| `common/cmm_radar.c` | 980 | DFS 检测时的天线选择 |
| `profiles/cmm_profile.c` | 4563, 8033 | 默认 profile 天线配置 |

### 功能描述

天线流数动态控制：允许驱动修改 Tx/Rx 天线流数配置，不受硬件固定配置限制。

核心机制：
1. `Antenna_Control_Init()` 在 AP 启动时初始化 per-wdev 的天线 mask（`TxAntennaMask`/`RxAntennaMask`）。
2. 信道切换时（`EXT_CMD_CHANNEL_SWITCH` / `UNI_CMD_ID_CHAN_SWITCH`），如果 `pAd->bAntennaSetAPEnable=TRUE`，覆盖固件默认的 `TxStream`/`RxStream` 字段。
3. 与 TxBF 联动——波束成形的校准和 sounding 依赖正确的天线流数配置。
4. DFS 检测时的天线选择也受此宏控制。

### 固件命令

| 命令 | 携带字段 | 触发条件 |
|------|---------|---------|
| `EXT_CMD_CHANNEL_SWITCH` | `ucTxStreamNum` / `ucRxStreamNum` | 每次信道切换 |
| `UNI_CMD_ID_CHAN_SWITCH` | `TxStream` / `RxStream` | Unified 模式信道切换 |

### 数据路径影响

无直接 per-packet 开销。配置在信道切换时一次性下发。

### 风险评估

**中高**。如果误配置（例如设为硬件不支持的流数），会导致固件 crash 或 RF 异常。在 TI 7230 v2 的 4×4 天线下，配置 ≤4 流数是安全的。但该功能在标准 AP 场景下不是必需的（硬件默认使用全部天线）。

### 建议

**关闭**。标准场景不需要动态天线控制，减少固件配置交互频率。仅在天线调试或非标准天线配置时才需要。

---

## 9. NF_SUPPORT（噪声基底）

### 配置链

| 层级 | 名称 | 值 |
|------|------|-----|
| `.config` | `CONFIG_MTK_WIFI7_NF_SUPPORT` | `=y` |
| PKG_KCONFIG | `CONFIG_NF_SUPPORT` | `=y` |
| WFLAGS | **缺失！** | 无对应 `-D` 定义 |

### 涉及源文件

| 文件 | 关键行 | 功能 |
|------|--------|------|
| `hw_ctrl/cmm_asic.c` | 4032-4056 | `asic_calculate_nf()` 等函数 |
| `common/mlme.c` | 2211 | MLME 周期更新中调用 |
| `common/rtmp_init_inf.c` | 1104 | 卸载时清理 |

### 功能描述

噪声基底（Noise Floor）计算：定期从硬件寄存器读取当前各 band 的噪声水平。

`asic_calculate_nf()` 调用芯片架构特定函数从基带寄存器读取值，通过 MLME 周期性定时器（`MlmePeriodicExec`）定期更新。

**关键发现：`NF_SUPPORT` 在 `PKG_KCONFIG` 中有定义，但 `config.mk` / `config_ap.mk` 中没有对应的 `-DNF_SUPPORT` WFLAGS。** 因此源码中 `#ifdef NF_SUPPORT` 的代码块永远不会被编译。

实际生效的噪声检测功能由另一个独立宏 `NF_SUPPORT_V2` 驱动（固件通过 event 上报噪声值），该宏不依赖于此 `.config` 选项。

### 固件命令

无（通过直接读硬件寄存器实现）。

### 数据路径影响

无。宏未生效。

### 风险评估

**无法评估**（宏未实际生效）。`.config` 中有此选项但编译时无效，属于配置与源码不一致的残留问题。

### 建议

**关闭**。无效选项应清理，避免未来维护者误以为它控制噪声检测功能。

---

## 10. RA_PHY_RATE_SUPPORT（速率管理）

### 配置链

| 层级 | 名称 | 值 |
|------|------|-----|
| `.config` | `CONFIG_MTK_WIFI7_RA_PHY_RATE_SUPPORT` | `=y` |
| PKG_KCONFIG | `CONFIG_RA_PHY_RATE_SUPPORT` | `=y` |
| `config.mk` L275-277 | `WFLAGS += -DCONFIG_RA_PHY_RATE_SUPPORT` | |

### 涉及源文件

| 文件 | 关键行 | 功能 |
|------|--------|------|
| `ap/ap_cfg.c` | 1444, 2724, 19720, 23097 | `mgmtrate`/`highprirate` ioctl 注册 |
| `ap/ap_data.c` | 1982, 2557, 2664 | TX 路径速率选择 |
| `common/wdev.c` | 1280, 1337 | wdev 速率配置 |
| `common/mlme.c` | 3863, 4430 | MLME 速率适配 |
| `common/bcn.c` | 362 | Beacon 速率选择 |
| `protocol/leagcy/mgmt_ht.c` | 333, 431 | HT Supported MCS IE |
| `protocol/ax/mgmt_he.c` | 374 | HE Supported MCS IE |
| `protocol/be/mgmt_eht.c` | 380, 436 | EHT Supported MCS IE |
| `os/linux/cfg80211/cfg80211_ap.c` | 3108 | cfg80211 接口速率设置 |

### 功能描述

速率适配管理：允许用户配置和限制各协议层的支持速率集。

提供的 ioctl 命令：
- `mgmtrate`：管理帧速率（6 种类型独立设置：BCN/MGMT/PROBE/AUTH/ASSOC/ACTION）
- `highprirate`：高优先级帧速率（4 种类型独立设置：ARP/DHCP/PING/EAPOL）
- `suprateset`：Supported Rates IE 配置
- `htsuprateset`：HT Supported MCS Set IE 配置
- `vhtsuprateset`：VHT Supported MCS Set IE 配置
- `hesuprateset`：HE Supported MCS Set IE 配置
- `ehtsuprateset`：EHT Supported MCS Set IE 配置

与 `RACTRL_LIMIT_MAX_PHY_RATE` 配合，在 RA（Rate Adaptation）层限制最高 PHY 速率。Beacon 和 WDS 帧也受速率配置影响。

### 固件命令

速率限制通过 `CFGINFO_*` / `UniCmdCfgInfoUpdate()` 下发。RA 速率适配本身由固件 offload 完成，驱动仅在固件结果上做策略限制。

### 数据路径影响

**是**。TX 路径中根据 per-STA 速率配置选择发送速率。

### 风险评估

**低中**。正确配置不影响稳定性，且提供重要的管理能力。但错误配置（如移除所有基本速率）可能导致部分客户端无法关联。所有命令均需手动触发。

### 建议

**保留**。速率管理是现场排障的重要手段（例如锁定某客户端到特定 MCS 来隔离问题）。

---

## 11. AMPDU_CONF_SUPPORT（A-MPDU 配置）

### 配置链

| 层级 | 名称 | 值 |
|------|------|-----|
| `.config` | `CONFIG_MTK_WIFI7_AMPDU_CONF_SUPPORT` | `=y` |
| PKG_KCONFIG | `CONFIG_AMPDU_CONF_SUPPORT` | `=y` |
| `config_ap.mk` L445-447 | `WFLAGS += -DAMPDU_CONF_SUPPORT` | |

### 涉及源文件

| 文件 | 关键行 | 功能 |
|------|--------|------|
| `common/cmm_cfg.c` | 7011 | `Set_AMPDU_MPDU_Count()` |
| `ap/ap_cfg.c` | 2101, 3059 | AMPDU 配置 ioctl 注册 |
| `include/rtmp.h` | 2784, 12888 | AMPDU 配置结构体 |

### 功能描述

A-MPDU 聚合参数管理：允许用户配置每个 A-MPDU 中最大 MPDU 帧数（默认最大 1024，范围 1-1024）。

`Set_AMPDU_MPDU_Count()` 通过 `CFGINFO_AGG_AC_LIMT_FEATURE` 向固件下发每 AC 的聚合限制。支持 WMM 四个 AC（BK/BE/VI/VO）独立配置。

### 固件命令

| 命令 | 目标核 | 触发条件 |
|------|--------|---------|
| `CFGINFO_AGG_AC_LIMT_FEATURE` | N9 (via `UniCmdCfgInfoUpdate`) | 手动触发 |

### 数据路径影响

无。仅配置下发时一次性生效。

### 风险评估

**低**。默认值已最大化聚合效率。降低该值会减少聚合减少吞吐，但不会导致异常。不影响稳定性。

### 建议

**保留**。可选的调优参数，不开启时固件使用默认值。

---

## 12. AIR_MONITOR（空口监控）

### 配置链

| 层级 | 名称 | 值 |
|------|------|-----|
| `.config` | `CONFIG_MTK_WIFI7_AIR_MONITOR` | `=y` |
| PKG_KCONFIG | `CONFIG_AIR_MONITOR` | `=y` |
| `config_ap.mk` L302-305 | `WFLAGS += -DAIR_MONITOR` | |

### 涉及源文件

| 文件 | 关键行 | 功能 |
|------|--------|------|
| `ap/ap_cfg.c` | 812, 8457, 26780 | Air Monitor ioctl 注册和执行 |
| `ap/ap_data.c` | 363, 558, 3821, 4188, 4212 | TX/RX 路径中的监控过滤检查 |
| `common/cmm_data.c` | 665, 2618, 5008, 5915, 6139, 6225, 6491 | 数据帧监控逻辑 |
| `hw_ctrl/cmm_asic.c` | 4089-4112 | `asic_set_air_mon_enable/rule/idx()` |
| `common/rtmp_init.c` | 1612 | monitor 资源初始化 |

### 功能描述

无线空口监控：对指定 STA 的无线帧进行实时捕获和分析。

用户接口（通过 ioctl）：
- `mnt_en`：启用/禁用监控
- `mnt_rule`：设置捕获规则（过滤条件，如仅抓管理帧或数据帧）
- `mnt_sta[0-15]`：监控目标 STA 列表（最多 16 个）
- `mnt_idx`：监控索引
- `mnt_show`：显示捕获结果
- `mnt_clr`：清零计数器
- `mnt_max_pkt_app`：最大抓包数

硬件层：`asic_set_air_mon_enable/rule/idx` 将规则下发到芯片 MAC 层监控硬件。

数据路径：在 TX/RX 中检查 `IS_ENTRY_MONITOR(entry)` 标记，对目标 STA 的帧进行计数和记录。与 WAPP（MAP 控制器）联动。

### 固件命令

| 命令 | 目标核 | 触发条件 |
|------|--------|---------|
| `arch_set_air_mon_enable/rule/idx` | 直接操作硬件寄存器 | 配置时 |

### 数据路径影响

**是**。TX/RX 热路径（`ap_data.c`、`cmm_data.c`）中增加了 per-packet 的 monitor 标记检查（`IS_ENTRY_MONITOR`）。当启用监控且目标 STA 有流量时，每个包都要额外检查。

### 风险评估

**中高**。在数据路径热代码中注入监控逻辑，持续启用且监控大量 STA 时影响吞吐。监控硬件占用 MAC 层资源。生产固件中通常不需要。

### 建议

**生产固件关闭**。仅在特定客户端排障时临时开启。

---

## 13. ATE_SUPPORT（工厂测试）

### 配置链

| 层级 | 名称 | 值 |
|------|------|-----|
| `.config` | `CONFIG_MTK_WIFI7_ATE_SUPPORT` | `=y` 或 `not set` |
| PKG_KCONFIG | `CONFIG_ATE_SUPPORT` | `=y` |
| `config.mk` L125-128 | `WFLAGS += -DCONFIG_ATE -I$(TOP_DIR)/ate/include` | |

### 涉及源文件

| 文件 | 关键行 | 功能 |
|------|--------|------|
| `ate/ate_agent.c` | 2762 | ATE agent 核心（产测命令分发） |
| `ap/ap_cfg.c` | 1204-2914 | 40+ ATE ioctl 注册 |
| `ap/ap_mlme.c` | 712, 748 | ATE 模式 MLME 特殊处理 |
| `common/cmm_cfg.c` | 1903-6267 | ATE 配置命令 |
| `common/rtmp_init_inf.c` | 526, 923 | ATE 模块初始化 |
| `feature/txbf/cmm_txbf_mt.c` | 2732-3009 | ATE TxBF 测试 |
| `common/fsm/ap_mgmt_cntl.c` | 42 | ATE 模式检测 |
| `os/linux/sta_ioctl.c` | 2907 | STA ioctl ATE |
| `protocol/ax/bss_color.c` | 623 | BSS Color 的 ATE 豁免 |
| `include/rtmp.h` | `ATE_ON()` / `ATE_RX()` 等宏定义 | 全局 ATE 模式检测 |

### 功能描述

工厂产测模式（Automatic Test Equipment）：将 WiFi 芯片置于 RF 测试模式，完全绕过正常 WiFi 协议栈。

#### ATE 模式全局影响

- `ATE_ON(pAd)` 宏检测驱动是否处于 ATE 模式
- `IF_DEV_CONFIG_OPMODE_ON_WFD` 检查使部分正常 AP/STA 逻辑失效
- ATE 模式下：**不发送 Beacon、不响应 Probe Request、不维护关联状态**

#### 40+ ATE ioctl 命令（分类）

**TX 测试**（发包测试）：
- `ATETXMODE`：设置 TX 模式（连续/单次/突发）
- `ATETXCNT`：TX 包数
- `ATETXBANDWIDTH`：TX 带宽
- `ATETXMCS`：TX MCS 索引
- `ATETXNSS`：TX 空间流数
- `ATETXGI`：TX Guard Interval
- `ATETXLDPC`：TX LDPC 开关
- `ATETXSTBC`：TX STBC 开关
- `ATETXPOW`：TX 功率 (dBm)
- `ATETXANT`：TX 天线 mask
- `ATETXFREQOFFSET`：TX 频率偏移
- `ATEPKT`：自定义 payload
- `ATEPKTLEN`：payload 长度
- `ATETXSTART`：开始 TX
- `ATETXSTOP`：停止 TX

**RX 测试**：
- `ATERXSTATRESET`：清零 RX 统计
- `ATERXPACKETCNT`：查询 RX 包数
- `ATERXPER`：查询 RX PER（丢包率）

**EEPROM/校准**：
- `ATELDE2P`：从 EEPROM 加载校准数据
- `ATERE2P`：读 EEPROM
- `ATEWE2P`：写 EEPROM
- 外部 bin 文件加载（`ATE_LOAD_E2P_FW`）

**TxBF 校准**：
- `ATETxBfInit`：初始化 TxBF 校准
- `ATETXBF`：执行 TxBF sounding
- `ATEIBfInstCal`：TxBF 瞬时校准
- `ATETxBfGOLDEN`：载入 golden 校准值
- `ATETxBfVerify`：验证 TxBF 结果

**RF IQ 验证**：
- `ATERXSTATUS`：RX 链路状态
- `ATERV`：RF 验证

**TSSI**（发射信号强度指示）：
- `ATETSSION`：开启 TSSI
- `ATETSSIOFF`：关闭 TSSI
- `ATETSSICAL`：TSSI 校准
- `ATETSSIREF`：TSSI 参考值

### 固件命令

| 命令 | 目标核 | 触发条件 |
|------|--------|---------|
| `EXT_CMD_RF_TEST`（多种子 action） | N9 | ATE 模式下各测试命令触发 |
| `EXT_CMD_CHANNEL_SWITCH`（特殊天线流数计算） | N9 | ATE 模式信道切换 |

### 数据路径影响

**完全替代正常协议栈**。ATE 模式下 `ATE_ON()` 返回 TRUE 时，正常 AP 功能（Beacon、关联、数据转发）全部被绕过。

### 风险评估

**高危（生产环境）**。ATE 模式的存在本身就是风险：
1. 40+ ioctl 暴露底层硬件控制，任何误触发可导致 AP 完全中断
2. `DIC_WRITE*` 类命令可修改 EEPROM
3. ATE 模式下 TX 连续发包可能导致 FCC/CE 合规违规（功率/频率不受 regulatory 限制）
4. 存在安全隐患（未授权用户态程序可触发产测模式）

### 建议

**生产固件坚决关闭**。仅工厂产测时编译专用固件。

---

## 附录 A：决策参考表

| 宏 | 风险 | 数据路径影响 | 固件命令 | 建议 |
|----|------|-------------|---------|------|
| TCP_RACK | **高**（已知崩溃） | 是 | 否 | **关** |
| FDB | **高**（可暂停固件） | 否 | 是（23 个 DI 命令） | **关** |
| ATE | **高**（替代协议栈） | 完全替代 | 是（EXT_CMD_RF_TEST 等） | **关** |
| AIR_MONITOR | 中高 | 是（per-packet 检查） | 是（硬件寄存器） | **关** |
| ANTENNA_CONTROL | 中高 | 否 | 是（信道切换携带流数） | **关** |
| ICAP | 中低 | 否 | 是（按需触发） | 按需 |
| CAL_BIN_FILE | 可忽略（死代码） | 否 | 否 | **关** |
| NF_SUPPORT | 无（未生效） | 否 | 否 | **关** |
| TXRX_STAT | 中 | 是（per-packet） | 是（查询/事件） | 保留 |
| SPECTRUM | 低 | 否 | 是（按需触发） | 保留 |
| TPC | 低 | 否 | 是（被动响应） | 保留 |
| RA_PHY_RATE | 低中 | 是（速率选择） | 否（CFGINFO） | 保留 |
| AMPDU_CONF | 低 | 否 | 是（配置下发） | 保留 |

---

## 附录 B：config_chipset.mk 硬编码问题

`package/mtk/drivers/mt_wifi7/src/mt_wifi/mk/config/config_chipset.mk` 中硬编码了部分 `CONFIG_*=y`，导致即使 `.config` 中关闭，编译时仍生效。

当前硬编码的宏（MT7992 配置块）：
```
CONFIG_FDB_SUPPORT=y      ← 与 .config 中的 CONFIG_MTK_WIFI7_FDB_SUPPORT 独立
CONFIG_CSI_SUPPORT=y      ← 与 .config 中的 CSI_SUPPORT 独立
```

要真正关闭 FDB，必须同时修改此文件。

---

> 本文档基于以下源码的全量阅读编写（2026-06-28）：
> `package/mtk/drivers/mt_wifi7/Makefile` (518 行，PKG_KCONFIG 映射)
> `config.mk` (598 行) / `config_ap.mk` / `config_chipset.mk`（WFLAGS 定义）
> `chip/mcu/mt_fdb.c` (719 行) / `chip/mcu/mt_cmd.c` (>15000 行) / `ap/ap_cfg.c` (29851 行)
> `ate/ate_agent.c` / `common/cmm_info.c` / `common/cmm_cfg.c` / `hw_ctrl/cmm_asic.c`
