# Ralink 根基与 MTK 演进深度文档

> **版本**: v9.2 | **日期**: 2026-07-13 | **设备**: TL-7DR7230 v2 (MT7988D + MT7992)
> **阅读范围**: 全仓 .c/.h 文件的版权声明、许可证、类型体系、OS 抽象层
> **目的**: 建立正确的心智模型——这个仓库不是标准 Linux/OpenWrt，全是 MTK 私有代码或 Ralink 根基代码
> **说明**: Ralink 不是"遗产"，是活着用的代码。这个仓库的整个驱动架构都建立在 Ralink 2002 年的原始设计上。

---

## 一、核心结论

> **这个仓库的 WiFi 驱动代码全部是 MediaTek 私有代码或 Ralink 时代遗留代码。不存在"标准 Linux 内核实现"。**

**能看到源码不代表是开源，看到源码也不代表闭源。** 这个仓库的 .c/.h 文件都是可见的源码，但：
- MTK BSD 许可 ≠ 开源（BSD 许可允许闭源使用）
- 无许可 ≠ 开源（无许可意味着没有授权）
- Dual BSD/GPL 声明 ≠ 开源（版权属于 MTK）
- 真正闭源的是编译后的 .ko/.o 二进制文件

**Ralink 不是"死了"，是活着用的代码。** 2002 年由 Paul Lin 创建的代码框架至今仍是整个驱动的编译基础。`struct _RTMP_ADAPTER` 有 5819 次引用，299 个文件。`NdisMoveMemory` 等宏被调用 5000+ 次。谁说 RTMP 是历史遗迹？它活着。谁说 NDIS 是过时的东西？它是这个仓库的返回码体系。

---

## 二、许可证统计

### 2.1 mtk 目录下的许可证分布

`package/mtk/` 目录下共 2424 个 .c/.h 文件：

| 许可类型 | 文件数 | 占比 | 说明 |
|---------|--------|------|------|
| MediaTek BSD | 1582 | 65.3% | MTK 私有代码，BSD 许可允许闭源使用 |
| GPL（Dual BSD/GPL 等） | 140 | 5.8% | 声明 GPL 兼容，但版权属于 MTK |
| 无许可/Ralink 遗留 | 376 | 15.5% | 无任何版权声明，Ralink 时代遗留 |
| 其他 | 326 | 13.4% | 可能有其他许可证 |

**验证命令**：
```bash
# 统计 MediaTek BSD 许可
grep -rl "MediaTek" package/mtk --include="*.c" --include="*.h" | wc -l

# 统计 GPL 许可
grep -rl "GNU General Public\|GPL" package/mtk --include="*.c" --include="*.h" | wc -l

# 统计无许可/Ralink 遗留
grep -rL "MediaTek\|GPL\|GNU\|license\|License\|LICENSE\|Copyright\|copyright" package/mtk --include="*.c" --include="*.h" | wc -l
```

### 2.2 版权声明类型

| 类型 | 示例 | 文件数 | 说明 |
|------|------|--------|------|
| `Copyright (c) [2020] MediaTek Inc.` | mt_linux.c, cmm_info.c | ~1500 | MTK 私有代码 |
| `MediaTek Inc. All rights reserved.` | warp_proc.c | ~80 | MTK 私有代码（旧格式） |
| `MODULE_LICENSE("Dual BSD/GPL")` | mt_linux.c | ~140 | 声明 GPL 兼容，但版权属于 MTK |
| 无版权声明 | rt_rbus_pci_util.c, rt_os_util.c | ~376 | Ralink 时代遗留 |

### 2.3 "Dual BSD/GPL" 的真实含义

mt_linux.c 声明 `MODULE_LICENSE("Dual BSD/GPL")`，但版权声明是 `Copyright (c) [2020] MediaTek Inc.`。这意味着：
- **模块可以加载到 Linux 内核**（GPL 兼容）
- **但代码版权属于 MTK**（不是 Linux 内核社区）
- **MTK 可以闭源发布**（BSD 许可允许）
- **这不是"开源代码"**（版权和许可证是两回事）

### 2.4 "GPL 兼容" 的真相

那些被 grep 匹配到"GPL"的文件，大多数是：
1. **声明了 `MODULE_LICENSE("Dual BSD/GPL")`**——这是为了能加载到 Linux 内核，但版权属于 MTK（如 `warp_main.c`：`MediaTek Inc. All rights reserved.` + `MODULE_LICENSE("Dual BSD/GPL")`）
2. **有条件编译宏如 `CRYPT_GPL_ALGORITHM`**——某些代码只在 GPL 许可下编译（如 `crypt_biginteger.c`）
3. **注释中提到 GPL**——如 `cmm_cfg.c` 的注释 `/* maybe can be moved to GPL code, ap_mbss.c, but the code will be open */`（MTK 自己也知道这些代码是私有的，如果移到 GPL 部分就会变成开源）

**结论**：那些"GPL 兼容"的文件，本质上是 MTK 私有代码，只是通过各种方式"兼容"GPL，以便能加载到 Linux 内核中。`MODULE_LICENSE("Dual BSD/GPL")` 是胶水，`CRYPT_GPL_ALGORITHM` 是条件编译，注释中的 "maybe can be moved to GPL code" 是 MTK 自己的备注。

---

## 三、Ralink 根基是核心功能级别

### 3.1 七模块扫描数据

扫描结果（来源：`tmp/ai-sessions/追溯库/20260711v2/20260711-Ralink遗产-全模块分析.md`）：

| 模块 | NDIS_STATUS | NdisMoveMemory | RTMP_ADAPTER | 结论 |
|------|-------------|----------------|--------------|------|
| common/ | 1275次 | 1073次 | 3144次 | 核心功能 |
| hw_ctrl/ | 1470次 | — | 1372次 | 核心功能 |
| feature/ | 290次 | 649次 | 1401次 | 核心功能 |
| ap/ | 381次 | 367次 | 1202次 | 核心功能 |
| sta/ | 335次 | — | 230次 | 核心功能 |
| os/linux/ | 278次 | — | 715次 | 核心功能 |
| profiles/ | — | — | 140次 | 核心功能 |

**7 个模块全部判定为"核心功能"级别，没有一个是边缘残留。**

### 3.2 关键 Ralink API 的调用次数

| API | 调用次数 | 说明 |
|-----|---------|------|
| `NdisMoveMemory` | 2355次/146文件 | 内存拷贝，映射到 `memmove` |
| `NdisZeroMemory` | 1632次/171文件 | 内存清零，映射到 `memset` |
| `NdisCopyMemory` | 468次/94文件 | 内存拷贝，映射到 `memcpy` |
| `NdisAcquireSpinLock` | 316次/46文件 | 自旋锁获取 |
| `NdisReleaseSpinLock` | 416次/48文件 | 自旋锁释放 |
| `RTMP_IO_READ32` | 414次/22文件 | 寄存器读取 |
| `RTMP_IO_WRITE32` | 176次/22文件 | 寄存器写入 |
| `RTMPGetKeyParameter` | ~600次 | 配置文件解析 |

**三项内存操作合计 4455 次**（2355+468+1632），覆盖所有数据包的 SNAP 封装、IE 构建、缓冲区操作。

### 3.3 死代码很少

真正的死代码很少：
- `NdisAllocateMemory`/`NdisFreeMemory`：0 次引用
- `RTMP_OS_SLEEP`/`RTMP_OS_GET_TIME`：0 次引用
- `none_cmm.h`（2002 Ralink 版权文件）：编译排除（`NONE` 未定义）

**~90%+ 的 Ralink 宏在当前代码中仍然活跃。**

---

## 四、rt_linux.h 是 Ralink OS 抽象层的"宪法"

### 4.1 文件性质

- **路径**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/rt_linux.h`
- **版权声明**：无（Ralink 时代遗留）
- **作用**：把 NDIS 风格函数名映射到 Linux 内核 API

### 4.2 关键宏定义

```c
// 内存操作
#define NdisMoveMemory(Destination, Source, Length)  memmove(Destination, Source, Length)
#define NdisZeroMemory(Destination, Length)          memset(Destination, 0, Length)
#define NdisCopyMemory(Destination, Source, Length)  memcpy(Destination, Source, Length)
#define NdisFillMemory(Destination, Length, Fill)    memset(Destination, Fill, Length)
#define NdisCmpMemory(Destination, Source, Length)   memcmp(Destination, Source, Length)

// 自旋锁
#define OS_NdisAcquireSpinLock    OS_SEM_LOCK
#define OS_NdisReleaseSpinLock    OS_SEM_UNLOCK
#define NDIS_SPIN_LOCK            OS_NDIS_SPIN_LOCK  // → spinlock_t
```

### 4.3 调用次数

| 宏 | 调用次数 | 说明 |
|----|---------|------|
| NdisMoveMemory + NdisZeroMemory + NdisCopyMemory | 4455次 | 内存操作 |
| NdisAcquireSpinLock + NdisReleaseSpinLock | 732次 | 自旋锁 |
| RTMP_IO_READ32 + RTMP_IO_WRITE32 | 590次 | 寄存器 I/O |

**这些宏被调用 5000+ 次，是整个驱动的基础。**

### 4.4 排查问题时的注意事项

- 排查内存问题要查 `NdisMoveMemory` 而不是 `memmove`——因为代码里写的就是 `NdisMoveMemory`
- 排查锁问题要查 `NdisAcquireSpinLock` 而不是 `spin_lock`——因为代码里写的就是 `NdisAcquireSpinLock`
- 排查寄存器问题要查 `RTMP_IO_READ32` 而不是 `readl`——因为代码里写的就是 `RTMP_IO_READ32`

---

## 五、mt7992.c 是 Ralink + MTK 混合体

### 5.1 文件性质

- **路径**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c`
- **总行数**：13569 行
- **版权声明**：`Copyright (c) [2020] MediaTek Inc.`

### 5.2 Ralink 根基部分

| 类别 | 示例 | 出现次数 | 说明 |
|------|------|---------|------|
| 类型系统 | `VOID`/`INT`/`UCHAR`/`PRTMP_ADAPTER` | 数百次 | Windows NT 风格类型 |
| 底层 I/O | `RTMP_IO_READ32`/`NdisZeroMemory` | 38+ 次 | Ralink I/O 封装 |
| 参数约定 | `IN` 注解/`pAd` 命名 | `pAd` 1619 次 | Ralink 参数风格 |
| 返回码 | `NDIS_STATUS_SUCCESS`/`NDIS_STATUS_FAILURE` | 4 次 | NDIS 错误码体系 |

### 5.3 MTK 新代码部分

Wi-Fi 7 功能逻辑（TXBF/MURU/EHT）使用 `mt7992_` 前缀的新代码，操作的是现代 Linux 内核结构（`wifi_dev`、`hdev_ctrl`），但用 Ralink 遗留类型做包装。

### 5.4 重构未完成的证据

- `rtmp_twt_agrt_update`、`rtmp_twt_agrt_mgmt`、`rtmp_mgmt_frame_offload`：直接以 `rtmp_` 前缀命名的函数仍残留在 ops 表中
- `IN`/`OUT` 宏的 22 处使用：有些函数的声明尚未迁移到纯 Linux 风格
- 驼峰命名（`AsicBbpInit`、`ChipSwitchChannel`）占主导，新字段混入 snake_case

### 5.5 结论

> **这不是"纯粹 MTK 新代码"，而是"Ralink 旧代码的抽象层 + 类型体系在 Wi-Fi 7 驱动下的延续"。**

驱动架构路线：**Ralink → MediaTek → 渐进改造**。底层抽象保留了完整的 Ralink/NDIS 印记，功能逻辑层已经是 MTK 针对 Wi-Fi 7 的新实现。

---

## 六、Ralink 2002 年的代码框架依然统治着 MT7992 驱动

> **这不是"历史遗留"，是架构核心。**

审计报告（来源：`tmp/ai-sessions/追溯库/20260711v2/20260711-Ralink遗留审计.md`）确认：

1. **`rt_config.h` 包含链**：2002 年由 Paul Lin 创建，至今仍是整个驱动的编译基础。所有 .c 文件都通过 `#include "rt_config.h"` 间接包含它。

2. **`struct _RTMP_ADAPTER` 是驱动核心**：5819 次引用，299 个文件。它不是"遗留物"，而是 MT7992 驱动当前的主要适配器结构体。驱动没有使用 `ieee80211_hw`（mac80211），整个架构基于 Ralink 2002 年的原始设计。

3. **真正的死代码很少**：~90%+ 的 Ralink 宏在当前代码中仍然活跃。`NdisAllocateMemory`/`NdisFreeMemory`/`RTMP_OS_SLEEP` 这类明显过时的 API 已经归零，但它们只是冰山一角。

4. **Ralink 品牌名仍然出现在运行时行为中**：WSC 协议应答包含 "Ralink Technology, Corp." 和 "RT2860" 作为制造商和型号。配置文件路径仍为 `/etc/Wireless/RT2860AP/RT2860AP.dat`。连接到 MT7992 AP 的 Wi-Fi 客户端可能会看到制造商为 "Ralink Technology, Corp."。

### 6.1 RTMP_IO_READ32/WRITE32 和 readl/writel 不是替代关系

`RTMP_IO_READ32/WRITE32` 被 `mt_io.h` 标注为 "to be removed. @20220331"，但 4 年后仍未移除。原因是它们有不同的访问域：

| API | 访问域 | 用途 |
|-----|--------|------|
| `RTMP_IO_READ32/WRITE32` | MAC 寄存器空间 | 通过 hif 间接层访问 MAC 寄存器 |
| `readl/writel` | CPU 内存映射空间 | 系统寄存器、DMA 描述符等 |

MTK 芯片有多个 IO 域（MAC/HIF/PHY/MCU/SYS），每个域的访问方式不同（可能涉及不同的总线窗口、间接索引、时序要求）。`RTMP_IO_READ32/WRITE32` 专门访问 MAC 寄存器，与 `readl/writel` 有不同的硬件映射路径。

### 6.2 最大的技术债务

最大的技术债务不是死代码，而是活跃代码中的 Ralink 封装层：
- `RTMP_IO_READ32/WRITE32` 被标注为"待移除"但 4 年未移除
- `Ndis` 命名的 spinlock/memory 操作每日被调用数千次
- 如果未来要迁移到标准内核 API，工作量大且收益有限

---

## 七、rtmp.h 的年代层分析

考古报告（来源：`tmp/ai-sessions/追溯库/20260712-考古-rtmp.h.md`）确认：

### 7.1 年代层分布

| 年代层 | 时间跨度 | 占比 | 特征 |
|--------|---------|------|------|
| Ralink-NDIS | ~2003-2011 | ~15% | NDIS 命名、Windows 驱动习惯 |
| Ralink-Linux | ~2008-2011 | ~25% | Ralink 向 Linux 移植期间加的 |
| MTK-Early | 2011-2018 | ~30% | MTK 收购后早期 |
| MTK-Modern | 2018-2026 | ~30% | WiFi 6/7 时代 |

**Ralink 根基占 ~40%（15%+25%），MTK 新代码占 ~60%（30%+30%）。**

### 7.2 struct _RTMP_ADAPTER 的年代层

`struct _RTMP_ADAPTER`（第 6440-7703 行，1264 行）是整个驱动的灵魂结构体，从 Ralink 时代一直累积到今天。主要字段分组：

| 字段分组 | 年代层 | 说明 |
|---------|--------|------|
| OS 抽象层 | Ralink-NDIS | `OS_Cookie`, `net_dev`, `wdev_list` |
| 物理设备 | MTK-Early | `physical_dev`, `hdev_ctrl` |
| Tx/Rx 控制 | Ralink-NDIS | `TxSwQueue`, `FragFrame` |
| MAC/HW 版本 | Ralink-Linux | `MACVersion`, `ChipID`, `FWVersion` |
| BBP/RF 控制 | Ralink-NDIS | `BbpRssiToDbmDelta`, `RfIcType`, `LatchRfRegs` |
| 信道/功率 | Ralink-NDIS | `TxPower[]`, `ChannelList[]`, `ChannelListNum` |
| AP 配置 | Ralink-Linux | `ApCfg`, `ApMlmeAux` |
| STA 配置 | Ralink-Linux | `StaCfg[]` |
| 加密 | Ralink-NDIS | `SharedKey[]` |
| 计数器 | Ralink-NDIS | `Counters8023`, `WlanCounters`, `RalinkCounters` |
| MLME | Ralink-NDIS | `Mlme` |
| 扫描 | Ralink-Linux | `ScanCtrl` |
| CFG80211 | MTK-Early | `cfg80211_ctrl` |
| TXBF | MTK-Early | 大量 BF 参数 |
| 温度/热保护 | MTK-Modern | `temperature` |
| CSI | MTK-Modern | `rCSIInfo` |
| 信道操作控制 | MTK-Modern | `ChOpCtrl` |
| MLO | MTK-Modern | `wdev_list_backup` |

**Ralink 根基字段（OS 抽象层、Tx/Rx 控制、BBP/RF 控制、信道/功率、加密、计数器、MLME）是结构体的核心基础。MTK 新字段（物理设备、CFG80211、TXBF、温度、CSI、MLO）是后来添加的。**

### 7.3 struct wifi_dev 的年代层

`struct wifi_dev`（第 2459-2823 行）是 MTK 时代引入的核心抽象层，独立于原有的物理适配器 `RTMP_ADAPTER`。它引用了大量 WiFi 6/7 时代的特性宏（`DOT11_EHT_BE`、`CONFIG_6G_SUPPORT`、`MLR_SUPPORT`），属于 MTK-Modern。

**这是 MTK 的重构尝试：引入新的 `wifi_dev` 抽象层，逐步替代 `RTMP_ADAPTER` 的部分功能。但重构未完成——`RTMP_ADAPTER` 仍是核心，`wifi_dev` 只是补充。**

---

## 八、Ralink 根基集中在 mt_wifi 内

### 8.1 比对数据

比对文档（来源：`tmp/ai-sessions/追溯库/20260711-0712与Ralink遗产比对.md`）确认：

| 代码区域 | Ralink 根基级别 | 说明 |
|---------|---------------|------|
| mt_wifi 的 7 个模块 | 核心功能级别 | NDIS_STATUS、NdisMoveMemory、RTMP_ADAPTER 大量使用 |
| 以太网驱动（mtk_eth_soc.c） | 零 | 使用标准 Linux 内核 API |
| 硬件 NAT 驱动（mtk_hnat） | 零 | 使用标准 Linux 内核 API |
| WARP 驱动 | 近零 | 入口经 hw_ctrl（Ralink 根基），但 WARP 本身不使用 Ralink 框架 |

### 8.2 接口边界

mt_wifi 与外部子系统（以太网、硬件 NAT、WARP）之间的接口通过标准内核机制通信：
- `call_netdevice_notifiers()`：网络设备事件通知
- `struct sk_buff`：网络数据包
- `NF_HOOK`：netfilter hook
- `wait_for_completion()`：同步机制

**这些接口不经过 Ralink 类型层。**

### 8.3 RTMPSendPackets 链路

从 `RTMPSendPackets` 的 `PPNDIS_PACKET` 参数到 `asic_hw_tx` 的 `RTMP_ADAPTER *pAd`，整条链路 100% 重度依赖 Ralink 类型。这条链路跨越 os/linux → common → ap → hw_ctrl → wlan_hwifi 五个模块，每个模块都是 Ralink 根基核心功能级别。

---

## 九、排查问题时的正确方法

### 9.1 不要假设函数名 = 标准 Linux API

| 你看到的 | 不要假设 | 实际是什么 |
|---------|---------|-----------|
| `NdisMoveMemory` | 标准 Linux `memmove` | Ralink 根基宏，映射到 `memmove` |
| `NdisAcquireSpinLock` | 标准 Linux `spin_lock` | Ralink 根基宏，映射到 `OS_SEM_LOCK` |
| `RTMP_IO_READ32` | 标准 Linux `readl` | Ralink 根基宏，映射到 `mac_io_read32` |
| `RTMP_ADAPTER` | 标准 Linux `ieee80211_hw` | Ralink 根基结构体，是整个驱动的核心适配器 |
| `NDIS_STATUS` | 标准 Linux `int` | Ralink 根基返回码类型 |
| `mt_rcu_read_lock` | 标准 Linux `rcu_read_lock` | MTK OS Adaption Layer 薄包装 |

### 9.2 验证方法

对任意 .c 文件执行 `head -5`，即可看到版权声明。然后：
- 看到 `MediaTek Inc.` → MTK 私有代码
- 看到 `Ralink` → Ralink 根基代码
- 什么都没有 → 大概率是 Ralink 根基代码

### 9.3 查找代码时的正确路径

- 排查内存问题 → 搜 `NdisMoveMemory`/`NdisZeroMemory`（不要搜 `memmove`/`memset`）
- 排查锁问题 → 搜 `NdisAcquireSpinLock`/`NdisReleaseSpinLock`（不要搜 `spin_lock`）
- 排查寄存器问题 → 搜 `RTMP_IO_READ32`/`RTMP_IO_WRITE32`（不要搜 `readl`/`writel`）
- 排查配置问题 → 搜 `RTMPGetKeyParameter`（这个函数被调用 ~600 次）

---

## 十、OS 抽象层的三层架构

分析文档（来源：`tmp/ai-sessions/追溯库/20260711v2/20260711-rt_config-OS抽象层.md`）确认：

### 10.1 三层抽象

```
rt_config.h（总入口头文件，460行）
  └── rtmp_comm.h
        ├── rtmp_type.h       ← 基础类型（UINT8, UINT32, BOOLEAN...）
        └── rtmp_os.h         ← OS 抽象总入口
              ├── os/rt_linux.h     ← Linux backend（主力）
              │     └── os/rt_linux_cmm.h  ← Linux 通用宏封装
              ├── os/rt_none.h      ← NONE backend（裸机/模拟器）
              │     └── os/none_cmm.h      ← NONE 通用宏封装
              └── os/rt_drv.h       ← DRV backend（轻量虚拟化）
```

- **rtmp_type.h**：基础 C 类型别名（`UINT32`、`INT`、`BOOLEAN` 等），与 OS 无关
- **rtmp_os.h**：OS 抽象总入口，按 `LINUX`/`NONE` 条件选择后端
- **os/rt_linux.h**：Linux 内核原生类型映射（主力）
- **os/rt_none.h**：NONE OS 类型映射（用于模拟器/单元测试）
- **os/rt_drv.h**：驱动层独立 OS 抽象（轻量虚拟化）

### 10.2 NDIS → Linux 类型映射

| NDIS 名称 | 实际映射 | Linux 原生等价 |
|-----------|---------|---------------|
| `NDIS_STATUS` | `INT` | `signed int` |
| `PNDIS_PACKET` | `void *` | 指向 `struct sk_buff` 的 void 指针 |
| `OS_NDIS_SPIN_LOCK` | `spinlock_t` | Linux 自旋锁 |
| `OS_NDIS_MINIPORT_TIMER` | `struct timer_list` | Linux 内核定时器 |
| `OS_SEM` | `struct semaphore` | Linux 信号量 |
| `OS_EVENT` | `struct completion` | Linux completion |
| `OS_TIMER` | `struct timer_list` | Linux 内核定时器 |
| `RTMP_OS_ATOMIC` | `atomic_t` | Linux 原子变量 |

### 10.3 Spinlock 映射链

```
NDIS_SPIN_LOCK                       (rt_linux_cmm.h:104)
  └── OS_NDIS_SPIN_LOCK              (rt_linux.h:369)
        └── spinlock_t               (Linux <linux/spinlock.h>)

NdisAcquireSpinLock                  (rt_linux_cmm.h:122)
  └── OS_SEM_LOCK                    (rt_linux.h:381)
        └── spin_lock_bh(lock)       (Linux spinlock API)
```

### 10.4 NDIS 函数宏 → Linux 实现

| NDIS 宏 | Linux 实现 |
|---------|-----------|
| `NdisMoveMemory(d,s,l)` | `memmove(d,s,l)` |
| `NdisCopyMemory(d,s,l)` | `memcpy(d,s,l)` |
| `NdisZeroMemory(d,l)` | `memset(d,0,l)` |
| `NdisFillMemory(d,l,f)` | `memset(d,f,l)` |
| `NdisCmpMemory(d,s,l)` | `memcmp(d,s,l)` |
| `NdisGetSystemUpTime(t)` | `*t = jiffies` |

### 10.5 PNDIS_PACKET 的本质

在 Linux 下 `PNDIS_PACKET` 实际上是 `void *`，但运行时指向 `struct sk_buff`。驱动通过 `RTPKT_TO_OSPKT()` / `OSPKT_TO_RTPKT()` 宏在两者间转换。

**这意味着：代码中看到 `PNDIS_PACKET` 不要以为是 Windows NDIS 包——它实际上就是 `struct sk_buff` 的别名。**

### 10.6 设计模式

1. **三层映射**：NDIS 名称 → OS 抽象层类型别名 → Linux 内核原生类型
2. **多后端支持**：编译时通过 `#ifdef LINUX` / `#ifdef NONE` 切换
3. **内核版本兼容**：多处通过 `LINUX_VERSION_CODE >= KERNEL_VERSION(x,y,z)` 适配不同内核 API 变化

---

## 十一、RTMPSendPackets 数据路径分析

全链追溯（来源：`tmp/ai-sessions/追溯库/20260712-RTMPSendPackets-全链追溯.md`）确认：

### 11.1 完整调用链（16级）

```
OS网络层
  → mt_data.c:1277 RTMPSendPackets
    → cmm_data.c:6611 wdev_tx_pkts
      → cmm_data.c:6774 send_data_pkt
        → cmm_data.c:1385 send_data_pkt_exec
          → fp_send_data_pkt (FAST_PATH_QM)
            → ge_enq_dataq_pkt → ge_enq_req
              → ge_schedule_tx_que
                → tm.c ge_tx_pkt_deq_tasklet (TX_DEQ_TASK tasklet)
                  → fp_qm.c fp_hwifi_tx_pkt_deq_func
                    → ap_data.c ap_tx_pkt_handle
                      → ap_legacy_tx → asic_hw_tx
                        → hwifi_tx_data (mt7992.c:13424注册)
                          → connac_if_tx_queue → mtk_ge_tx_data
                            → DMA操作 → 硬件发送
```

### 11.2 关键发现

1. **MT7992 始终走 FAST_PATH**：`mt7992.c:11665` 设置 `cap->qm = FAST_PATH_QM`，FP路径优先。

2. **所有错误路径返回值均不被检查**：从 `wdev_tx_pkts` 固定返回 0 开始，到 `ge_enq_req` 返回 `FALSE` 不被其调用者检查，错误被计数累加后丢弃。**系统无向上层报告 TX 丢包的机制。**

3. **从入队到硬件发送是异步的**：`ge_enq_dataq_pkt` 将包入 SW 队列后触发 `TX_DEQ_TASK` tasklet，实际硬件发送发生在 tasklet 上下文中。入队函数和出队函数之间没有同步等待。

4. **硬件 TX 的最后一步是闭源的**：`mtk_hw_write_txd`、`mtk_hw_write_txp`、`mtk_bus_dma_tx_data_queue`、`dev->dev_ops->tx_kick` 均在 WARP/WED 闭源驱动中实现，本仓库无法追溯。

5. **FP 路径绕过了一些检查**：FP 路径跳过了 VLAN 处理、MLD 组播克隆、IGMP 处理、省电队列 PS 处理。

### 11.3 Ralink 代码在此链路中的位置

- **os/linux/mt_data.c**：RTMPSendPackets 入口，使用 RTMP_ADAPTER、PNDIS_PACKET
- **common/cmm_data.c**：wdev_tx_pkts、send_data_pkt、send_data_pkt_exec，使用 NdisCopyMemory
- **ap/ap_data.c**：ap_tx_pkt_handle、ap_legacy_tx，使用 NdisCopyMemory
- **hw_ctrl/cmm_asic.c**：asic_hw_tx，使用 RTMP_ADAPTER
- **hw_ctrl/hwifi_main.c**：hwifi_tx_data，使用 RTMP_ADAPTER

**整条链路 100% 依赖 Ralink 类型体系。**

---

## 十二、修改记录

> **2026-07-13**：创建本文档，整合 Ralink 根基相关事实。
