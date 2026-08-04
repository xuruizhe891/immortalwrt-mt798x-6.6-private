# 探索 mt7992.c — Ralink 风格代码分布

文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c`（共 13569 行）

---

## 1. TXBF 区域（约 4044–6200 行）

随机抽取了 5 个函数进行检查：

| 函数 | 行号 | 返回类型 | 参数类型 | 体内发现的关键 Ralink API |
|---|---|---|---|---|
| `chip_dump_pfmu_tag1` | 4044 | `static VOID` | `union txbf_pfmu_tag1 *` | 仅 `MTWF_PRINT` |
| `chip_dump_pfmu_tag2` | 4091 | `static VOID` | `union txbf_pfmu_tag2 *` | 仅 `MTWF_PRINT` |
| `txbf_dump_tag` | 4120 | `static VOID` | `struct _RTMP_ADAPTER *pAd` | `RTMPEndianChange` |
| `txbf_show_pfmu_data` | 4519 | `VOID` | `IN PRTMP_ADAPTER pAd, IN USHORT, IN UINT8 *` | `RTMPEndianChange`, `NdisCopyMemory` |
| `mt7992_ibf_phase_cal_report` | 5444 | `VOID` | `IN PRTMP_ADAPTER pAd, IN UCHAR x5, IN PUCHAR pBuf` | `NdisZeroMemory`, `NdisCopyMemory` |

**观察：** 所有函数的返回类型和形参声明都使用 Ralink/NDIS 风格的 Windows NT 类型（`VOID`、`UCHAR`、`PUCHAR`、`USHORT`、`UINT_8`、`PRTMP_ADAPTER`），且使用 `IN` 宏做方向注解。函数体内的实际逻辑（位域操作、寄存器读写）是 MTK 新代码，但 **上层参数声明层完全是 Ralink 遗产**。

---

## 2. MURU 区域（约 6353–11000 行）

随机抽取了 5 个函数进行检查：

| 函数 | 行号 | 返回类型 | 参数类型 | 体内发现的关键 Ralink API |
|---|---|---|---|---|
| `muru_io_r_u8` | 6353 | `static UINT_8` | `struct _RTMP_ADAPTER *pAd` | `RTMP_IO_READ32` |
| `SyncMuruSram` | 6397 | `INT` | `struct _RTMP_ADAPTER *pAd` | —（命令发送，但返回值是 `INT` 类型配合 `TRUE`） |
| `SyncMuruSramCheckAddr` | 6430 | `VOID` | `struct _RTMP_ADAPTER *pAd, UINT32` | **`RtmpusecDelay(500)`** |
| `set_muru_data` | 6438 | `VOID` | `PRTMP_ADAPTER pAd, RTMP_STRING *arg` | `RTMP_STRING` 类型 |
| `show_muru_local_muru_para` | 6506 | `static VOID` | `struct _RTMP_ADAPTER *pAd, UINT32` | 参数基类型为 Ralink |

**观察：** MURU 区域同样全面继承 Ralink 参数约定。`RtmpusecDelay` 是 Ralink 时期遗留的微秒延时封装。`RTMP_STRING`、`RTMP_ADAPTER` 跨整个文件使用。

---

## 3. Ops 注册区域（约 13078–13506 行）

### `chip_op->` 赋值（`mt7992_chipOp_init`，行 13133–13345）

- 遗留驼峰命名占据主要位置：`AsicBbpInit`、`AsicMacInit`、`ChipSwitchChannel`、`ChipSetRxStream`、`AsicAntennaDefaultReset`、`AsicWOWEnable`、`DisableTxRx` 等
- 较新的 snake_case 命名出现在功能扩展字段：`show_pwr_info`、`bufferModeCmdFill`、`tx_deley_parm_init`、`get_tid_sn` 等
- **直接引用了 3 个以 `rtmp_` 为前缀的 Ralink 函数：** `rtmp_twt_agrt_update`、`rtmp_twt_agrt_mgmt`、`rtmp_mgmt_frame_offload`（行 13246–13248）
- TXBF 相关字段也在用驼峰命名：`iBFPhaseComp`、`iBFPhaseCalInit`、`iBfCaleBfPfmuMemAlloc`

### `arch_ops->` 赋值（`mt7992_archOp_init`，行 13348–13509）

- 以 `archXxx` 驼峰为主导：`archGetChBusyCnt`、`archSwitchChannel`、`archSetDevMac`、`archTOPInit`
- 也存在少量 snake_case：`show_mac_info`、`asic_rts_on_off`、`txd_post_process`

**观察：** chip_op 结构体本身使用 C++ 式驼峰 `XxxYyy = function` 模式，是 Ralink/MediaTek 驱动一贯的风格。arch_ops 新增字段也开始出现 snake_case，但整体驼峰占主导。

---

## 4. 全局 Ralink 特征量化

| 特征类别 | 示例 | 出现次数（近似） |
|---|---|---|
| **Ndis 函数** | `NdisZeroMemory`、`NdisCopyMemory`、`NdisMoveMemory`、`NdisCmpMemory`、`NdisAcquireSpinLock`、`NdisReleaseSpinLock`、`NdisGetSystemUpTime` | **38+ 次** |
| **Rtmp 前缀** | `RtmpusecDelay`、`RTMP_IO_READ32`、`RTMPEndianChange`、`RTMP_ADAPTER`、`RTMP_STRING`、`RTMP_CHIP_OP` | **10+ 次** |
| **NDIS_STATUS** | `NDIS_STATUS_SUCCESS`、`NDIS_STATUS_FAILURE` | **4 次** |
| **Windows NT 类型全文件** | `VOID`、`INT`、`UINT`、`ULONG`、`UCHAR`、`USHORT`、`PUCHAR`、`PVOID`、`PCHAR`、`PUSHORT`、`LONG` | **数百次** |
| **IN 参数注解** | `IN PRTMP_ADAPTER pAd`、`IN UCHAR`... | **22 次** |
| **`pAd` 变量名** | Ralink 经典 adapter 指针命名 | **1619 次** |
| **`rt_config.h`** | 入口头文件 `#include "rt_config.h"` | 1 次（行 16） |

---

## 5. 结论

> **这个文件不是「纯粹 MTK 新代码」，而是「Ralink 旧代码的抽象层 + 类型体系在 Wi-Fi 7 驱动下的延续」。**

具体来说：

1. **基础设施层是 Ralink 时代的遗产。** 整个驱动的类型系统（`VOID`/`INT`/`UCHAR`/`PRTMP_ADAPTER`）、底层 I/O 封装（`RTMP_IO_READ32`、`NdisZeroMemory`、`NdisAcquireSpinLock`）、参数约定（`IN` 注解、`pAd` 命名）全部来自 NDIS 驱动框架。这源于 Ralink 在 Windows XP/Vista 时代的驱动代码，后来移植到 Linux 后保留了这些抽象。

2. **Wi-Fi 7 功能代码是 MTK 重写/新增的。** TXBF（波束赋形）、MURU（多用户 RU）、EHT 等 Wi-Fi 7 特性的实际算法逻辑使用 `mt7992_` 前缀的新代码，操作的是现代 Linux 内核结构（`wifi_dev`、`hdev_ctrl`），但用 Ralink 遗留类型做包装。

3. **驱动架构路线：Ralink → MediaTek → 渐进改造。** 这既不是从零写的新代码，也不是简单"包装在 802.11 接口下"的旧代码——它是一个**分层混合体**：
   - **类型 + 基础工具层**（naming, type system, IO, spinlock, mem）：Ralink 遗产
   - **Ops 注册层**（chip_op/arch_ops）：Ralink 驼峰命名主导，新字段混入 snake_case
   - **Wi-Fi 7 功能逻辑层**：MTK 新代码，使用现代 Linux Wi-Fi 架构（mac80211-like 的 wifi_dev 等）

4. **历史痕迹可见：** `rtmp_twt_agrt_update` 这类直接以 `rtmp_` 前缀命名的函数仍然残留在 ops 表中，表明重构尚未完成。`IN`/`OUT` 宏的 22 处使用说明有些函数的声明尚未迁移到纯 Linux 风格。

**一句话判断：** 这是一份**从 Ralink 时代经过多次半重构演进到 MTK Wi-Fi 7 的混合代码**，底层抽象和类型系统保留了完整的 Ralink/NDIS 印记，而功能逻辑层已经是 MTK 针对 Linux 802.11 子系统的新实现。
