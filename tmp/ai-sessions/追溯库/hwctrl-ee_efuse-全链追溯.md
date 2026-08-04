# ee_efuse.c 全链追溯分析

> 文件: `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/ee_efuse.c`
> 总行数: 1369 行
> 外层守卫: `#ifdef RTMP_EFUSE_SUPPORT` (L25) — `#endif` (L1368)

---

## 一、条件编译分支表

| 宏 | 出现位置 | 影响 |
|---|---|---|
| `RTMP_EFUSE_SUPPORT` | L25 | 整文件守卫开关 |
| `MT_MAC` | L71, L115, L124, L165, L226, L330, L370, L393 | HIF_MT 类型分支：寄存器地址切换 `EFUSE_CTRL` ↔ `MT_EFUSE_CTRL`；小端/大端数据偏移处理 |
| `CFG_BIG_ENDIAN` | L144, L235 | 大端序时 data 左移，小端右移 |
| `CAL_FREE_IC_SUPPORT` | L1064 | `eFuseGetFreeBlockCount()` 跳过 `PD_GET_USE_EFUSE` 检查 |
| `CONFIG_ATE` | L1254—L1278 | ATE 测试模式下的 proc 接口（LoadEepromBufferFromEfuse, eFuseBufferModeWriteBack, BinModeWriteBack） |
| `MT7990` | L1335 | `show_efuseinfo_proc()` 中为 MT7990 ADIE 增加 3K 偏移 |

---

## 二、函数调用链（从高层到底层）

### 2.1 公共入口函数

```
eFuse_init()                          ← L1163: efuse 初始化入口
├─ eFuseGetFreeBlockCount()           ← L1168: 检测空闲块数
│  ├─ hc_get_chip_cap()               →  hdev_ctrl → chip_cap (open source)
│  ├─ [V2] ops->get_efuse_free_blk_bnum_v2()  → chip/mt7990.c / mt7992.c
│  ├─ [V1] ops->get_efuse_free_blk_bnum()      → chip/mt7990.c / mt7992.c
│  └─ [Fallback] EfusePhysicalReadRegisters()   L1097 ← 纯软件扫描 free block
├─ rtmp_ee_load_from_bin()            ← L1179: 备选从 BIN 加载
└─ rtmp_ee_load_from_efuse()          ← L1183: 从 efuse 加载
   ├─ eFuseGetFreeBlockCount()
   ├─ rtmp_ee_efuse_read16()
   └─ RtmpChipOpsEepromHook()         → hw_ctrl/eeprom.c → 切换 eeprom ops

efuse_probe()                         ← L1188: 探测 efuse 存在性
└─ EFUSE_IO_READ32()                  → mac_io_read32 → 读取 MT_EE_CTRL 寄存器
```

### 2.2 eFuse 逻辑读取路径

```
eFuseRead()                           ← L289: 逻辑地址读（NTSTATUS 封装）
└─ eFuseReadRegisters()               ← L64: 带映射表解析
   ├─ [MT_MAC] EFUSE_CTRL ↔ MT_EFUSE_CTRL 分支
   ├─ EFUSE_IO_READ32()               → 读 EFUSE_CTRL 寄存器
   ├─ RTMP_TEST_FLAG()                → 检查 NIC 是否存在
   ├─ RtmpusecDelay()                 → 忙等待
   └─ EFUSE_IO_READ32()               → 读 EFUSE_DATA0-3 / MT_EFUSE_RDATA0

eFuseReadPhysical()                   ← L257: 物理地址读（proc 回调用）
└─ EfusePhysicalReadRegisters()       ← L157: 物理模式 (EFSROM_MODE=1)
   └─ (同上 EFUSE_IO_READ/WRITE 流程)
```

### 2.3 eFuse 逻辑写入路径

```
eFuseWrite()                          ← L723: 逻辑地址写（含奇地址对齐）
├─ os_alloc_mem()                     → OS 内存分配
├─ eFuseRead()                        ← L750: 读回现有值做 merge
└─ eFuseWriteRegisters()              ← L441: 核心写入逻辑
   ├─ hc_get_chip_cap()               → 获取 EFUSE_USAGE_MAP 边界
   ├─ eFuseReadRegisters()            ← L473: 查询映射表
   ├─ EfusePhysicalReadRegisters()    ← L483: 扫描空闲映射项
   ├─ eFuseReadPhysical()             ← L525: 读回 block 原值
   ├─ eFuseWritePhysical()            ← L542/549/573/656: 写 block + 映射表
   ├─ eFuseReadPhysical()             ← L582: 写后校验
   └─ (失败时 invalidate + 找新映射项重试)
```

### 2.4 物理写入路径

```
eFuseWritePhysical()                  ← L680: 物理写分发
└─ eFusePhysicalWriteRegisters()      ← L318: 物理模式 (EFSROM_MODE=3)
   ├─ EFUSE_IO_READ32()               → 读 EFUSE_CTRL
   ├─ EFUSE_IO_WRITE32()              → 写 EFSROM_AIN + EFSROM_MODE=3 + KICK
   ├─ [循环] 轮询 EFSROM_KICK == 0
   ├─ 读回 EFUSE_DATA0-3 做 Read-Modify-Write
   └─ EFUSE_IO_WRITE32()              → 写回修改后的 data buffer
```

### 2.5 MCU 命令路径（WiFi7 新模式）

```
rtmp_ee_efuse_read16()                ← L934: 新架构 16-bit 读
├─ MtCmdEfuseAccessRead()             → chip/mcu/mt_cmd.c
│  └─ [WIFI_UNIFIED_COMMAND] UniCmdEfuseAccessRead()
│     → chip/mcu/cmm_fw_uni_cmd.c L13187
│     ├─ AndesAllocUniCmdMsg()        → 分配 MCU 命令消息
│     ├─ AndesInitCmdMsg()            → 初始化命令属性
│     ├─ SET_CMD_ATTR_MCU_DEST(HOST2N9) → 目标: N9 MCU
│     ├─ SET_CMD_ATTR_TYPE(UNI_CMD_ID_EFUSE_CONTROL)
│     ├─ SET_CMD_ATTR_RSP_HANDLER(UniEventEffuseHandleEvent)
│     ├─ AndesAppendCmdMsg()          → 打包 TLV 参数
│     └─ chip_cmd_tx()                → hw_ctrl/cmm_chip.c L52
│        └─ ops->MtCmdTx()            → chip 层 MCU 命令发送 → 固件

rtmp_ee_efuse_write16()               ← L955: 新架构 16-bit 写
├─ MtCmdEfuseAccessRead()             → 先读回
└─ MtCmdEfuseAccessWrite()            → chip/mcu/mt_cmd.c
   └─ [WIFI_UNIFIED_COMMAND] UniCmdEfuseAccessWrite()
      → (与读同路径) → chip_cmd_tx() → ops->MtCmdTx()

rtmp_ee_write_to_efuse()              ← L973: 批量写回 efuse（EEPROMImage→efuse）
├─ hc_get_chip_cap()
├─ hc_get_chip_ops()
├─ chip_check_rf_lock_down()          → cmm_chip.c → ops->check_RF_lock_down()
├─ [可选] ops->keep_efuse_field_only() → 保留指定字段
├─ MtCmdEfuseAccessRead()             → 逐 block 读回
└─ MtCmdEfuseAccessWrite()            → 差异写入
```

### 2.6 debug/proc 接口路径

```
set_eFuseGetFreeBlockCount_Proc()     ← L780: proc 显示空闲块数
├─ hc_get_chip_cap()
├─ PD_GET_USE_EFUSE()
├─ eFuseGetFreeBlockCount()
└─ PD_GET_EFUSE_BLK_INFO_PTR()

set_eFusedump_Proc()                  ← L807: 导出 efuse 全部内容
└─ eFuseReadPhysical()                → 物理模式逐 block 读

set_eFuseLoadFromBin_Proc()           ← L831: 从 BIN 文件加载到 buffer
├─ os_alloc_mem()
├─ RtmpOSFileOpen/RtmpOSFileRead/RtmpOSFileClose  → VFS 层
└─ (仅打印, 不写入 efuse)

show_efuseinfo_proc()                 ← L1328: 显示 efuse 信息
├─ hc_get_chip_cap()
├─ [MT7990] ops->get_sku_decision()   → sku 判断
└─ rtmp_ee_efuse_read16()             → MCU 命令路径逐 block 读取

set_eFuseWrite_Proc()                 ← L1280: 单字节写入（ATE）
└─ rtmp_ee_efuse_read16/write16()     → MCU 命令路径

[CONFIG_ATE] Set_LoadEepromBufferFromEfuse_Proc()  ← L1255
└─ rtmp_ee_load_from_efuse()

[CONFIG_ATE] set_eFuseBufferModeWriteBack_Proc()   ← L1262
└─ Set_EepromBufferWriteBack_Proc()   → hw_ctrl/eeprom.c L1786

[CONFIG_ATE] set_BinModeWriteBack_Proc()            ← L1271
└─ Set_EepromBufferWriteBack_Proc()   → hw_ctrl/eeprom.c L1786
```

---

## 三、IO 访问底层追溯

```
EFUSE_IO_READ32(pAd, reg, val)         ← L37  static inline
└─ RTMP_IO_READ32(pAd->hdev_ctrl, reg, val)
   → include/mt_io.h L80:  #define RTMP_IO_READ32(_hdc, _R, _pV) mac_io_read32(_hdc, _R, _pV)
   → hif/mt_io.c L166:  mac_io_read32()
      ├─ hc_get_io_ops(hdev_ctrl)       → hdev_ctrl.io_ops (struct mt_io_ops)
      └─ ops->mac_io_read32()           → 已注册函数指针
         └─ hwifi_main.c L1831:         ops->mac_io_read32 = hwifi_map_io_read32
            → hwifi_main.c L1790:       hwifi_map_io_read32()
               ├─ mt_mac_cr_range_mapping()  → 地址重映射
               ├─ mac_dev->ops->bus_io_read()  → Linux 总线层（PCIe MMIO）
               │                           ↓
               │                     [有源码] — 实际由内核 PCI 子系统和
               │                     硬件平台固件完成 MMIO 访问
               └─ [fallback] ops->hif_io_remap_read32()
```

**关键边界**：`mac_dev->ops->bus_io_read` / `mac_dev->ops->bus_io_write` 是 `struct mtk_mac_ops` 中的函数指针定义于 `include/os/hwifi_mac.h` L505-506。此 ops 由底层的 Linux MAC 总线驱动注册（通常是 PCI 或 AXI 总线驱动），该部分代码可能位于独立的 Linux 内核驱动模块中（open/closed 取决于 MediaTek 发布策略）。

---

## 四、MCU 命令（有源码，走 AndesSendCmdMsg）追溯

```
MtCmdEfuseAccessRead() / MtCmdEfuseAccessWrite()
→ chip/mcu/mt_cmd.c
  ├─ [WIFI_UNIFIED_COMMAND] UniCmdEfuseAccessRead/Write
  │  → chip/mcu/cmm_fw_uni_cmd.c L13187/L13259
  │     ├─ AndesAllocUniCmdMsg()         → include/mcu/andes_core.h
  │     ├─ AndesInitCmdMsg()
  │     ├─ AndesAppendCmdMsg()
  │     └─ chip_cmd_tx()
  │        → hw_ctrl/cmm_chip.c L52
  │           └─ ops->MtCmdTx()
  │              → chip/mt7990.c / mt7992.c 中的 MtCmdTx 实现
  │                 → 最终通过 MCU 门铃寄存器（HW_IO_WRITE32）通知 MCU
  │                    ↓
  │              [有源码] — MCU (N9) 固件处理 EFUSE_ACCESS 命令并返回结果
  │
  └─ [legacy 路径] 直接构造 cmd_msg → chip_cmd_tx()
```

---

## 五、芯片能力/操作接口追溯

```
hc_get_chip_cap(pAd->hdev_ctrl)        → include/hdev_ctrl.h L229
└─ hdev_ctrl.c → 返回 &hdev_ctrl.chip_cap  (struct _RTMP_CHIP_CAP)
   包含: EFUSE_USAGE_MAP_START/END, EFUSE_RESERVED_SIZE,
         EEPROM_DEFAULT_BIN_SIZE, efuse_free_block_ver, efuse_total_bank_num

hc_get_chip_ops(pAd->hdev_ctrl)        → include/hdev_ctrl.h L230
└─ hdev_ctrl.c → 返回 &hdev_ctrl.chip_ops  (struct _RTMP_CHIP_OP)
   ├─ .keep_efuse_field_only     → chip/mt7990.c / mt7992.c (open source)
   ├─ .get_efuse_free_blk_bnum   → chip/mt7990.c / mt7992.c (open source)
   ├─ .get_efuse_free_blk_bnum_v2 → chip/mt7990.c / mt7992.c (open source)
   ├─ .check_RF_lock_down        → chip/mt7990.c / mt7992.c (open source)
   ├─ .get_sku_decision          → chip/mt7990.c / mt7992.c (open source)
   └─ .MtCmdTx                   → chip 层 MCU 发送 (open source, 最终写 MCU 门铃寄存器)

hc_get_io_ops(hdev_ctrl)              → include/hdev_ctrl.h L233
└─ hdev_ctrl.c → 返回 &hdev_ctrl.io_ops  (struct mt_io_ops)
   注册点: hwifi_main.c L1828-1841
   └─ .mac_io_read32 = hwifi_map_io_read32  (open source, 桥接到 mac_dev->ops)
```

---

## 六、有源码汇总

| 边界点 | 类型 | 描述 | 位置 |
|---|---|---|---|
| `mac_dev->ops->bus_io_read/write` | **函数指针** | Linux 总线层 MMIO 读写，由底层总线驱动注册 | `include/os/hwifi_mac.h:505-506` |
| `ops->MtCmdTx()` 写入 MCU 门铃后 | **固件** | Andes N9 MCU 固件处理 `UNI_CMD_ID_EFUSE_CONTROL` 命令 | 独立固件二进制 |
| `readl()` / `writel()` 底层 | **内核** | Linux 内核 PCIe/MMIO 访问原语 | 内核源码（open，但非本仓库范围） |
| `UniEventEffuseHandleEvent` 响应解析 | **固件→驱动** | MCU 固件返回的 efuse 数据事件处理 | `cmm_fw_uni_cmd.c` 中回调（open source 但依赖固件行为） |

---

## 七、文件内全部函数清单

| 行号 | 函数名 | 作用域 | 说明 |
|---|---|---|---|
| 29 | `eFuseWritePhysical` | static | 物理写分发（前向声明） |
| 37 | `EFUSE_IO_READ32` | static | 寄存器读封装 |
| 44 | `EFUSE_IO_WRITE32` | static | 寄存器写封装 |
| 64 | `eFuseReadRegisters` | 全局 | 逻辑地址读（带映射表） |
| 157 | `EfusePhysicalReadRegisters` | 全局 | 物理地址读（EFSROM_MODE=1） |
| 257 | `eFuseReadPhysical` | 全局 | 物理读分发（供 proc 调用） |
| 289 | `eFuseRead` | 全局 | 逻辑读 NTSTATUS 封装 |
| 318 | `eFusePhysicalWriteRegisters` | static | 物理写寄存器序列 |
| 441 | `eFuseWriteRegisters` | static | 逻辑写（映射表管理 + 重试） |
| 680 | `eFuseWritePhysical` | static | 物理写分发 |
| 723 | `eFuseWrite` | 全局 | 逻辑写 NTSTATUS 封装（含奇地址对齐） |
| 780 | `set_eFuseGetFreeBlockCount_Proc` | 全局 | proc 读: 显示空闲块数 |
| 807 | `set_eFusedump_Proc` | 全局 | proc 读: 导出 efuse 全部内容 |
| 831 | `set_eFuseLoadFromBin_Proc` | 全局 | proc 写: 从 BIN 文件加载 |
| 934 | `rtmp_ee_efuse_read16` | 全局 | 新架构: 16-bit 读（MCU 命令） |
| 955 | `rtmp_ee_efuse_write16` | 全局 | 新架构: 16-bit 写（MCU 命令） |
| 973 | `rtmp_ee_write_to_efuse` | 全局 | 批量: EEPROMImage → efuse |
| 1056 | `eFuseGetFreeBlockCount` | 全局 | 计算空闲 block 数 |
| 1163 | `eFuse_init` | 全局 | efuse 子系统初始化入口 |
| 1188 | `efuse_probe` | 全局 | efuse 硬件存在性探测 |
| 1205 | `rtmp_ee_load_from_efuse` | 全局 | 从 efuse 加载到 BIN buffer |
| 1255 | `Set_LoadEepromBufferFromEfuse_Proc` | 全局 | ATE: 从 efuse 加载 |
| 1262 | `set_eFuseBufferModeWriteBack_Proc` | 全局 | ATE: buffer 写回 efuse |
| 1271 | `set_BinModeWriteBack_Proc` | 全局 | ATE: buffer 写回 BIN |
| 1280 | `set_eFuseWrite_Proc` | 全局 | 单字节写入（offset=0x300 限定） |
| 1328 | `show_efuseinfo_proc` | 全局 | 显示 efuse 详细信息 |

---

## 八、调用层关系图

```
┌─────────────────────────────────────────────────────────┐
│                    用户态 / proc                         │
│  (set_eFuse*_Proc / show_efuseinfo_proc)                │
└────────────────────────┬────────────────────────────────┘
                         │
┌────────────────────────▼────────────────────────────────┐
│                ee_efuse.c (本文件)                       │
│  传统路径: eFuseRegisters → EFUSE_IO_READ/WRITE         │
│  新路径:   rtmp_ee_efuse_read16 → MtCmdEfuseAccess*    │
│  混合路径: rtmp_ee_write_to_efuse → 批量 MCU 命令       │
└────┬────────────────────────────┬───────────────────────┘
     │                            │
     ▼                            ▼
┌────────────┐          ┌──────────────────────────────┐
│ hif/mt_io  │          │ chip/mcu/mt_cmd.c            │
│ mac_io_*   │          │ MtCmdEfuseAccessRead/Write   │
│ → ops 转发  │          │ → UniCmdEfuseAccessRead/Write│
└─────┬──────┘          └──────────┬───────────────────┘
      │                            │
      ▼                            ▼
┌────────────┐          ┌──────────────────────────────┐
│ hwifi_main │          │ chip/mcu/cmm_fw_uni_cmd.c    │
│ hwifi_map_ │          │ Andes* 命令生命周期管理       │
│ io_read/wr │          │ → chip_cmd_tx()              │
└─────┬──────┘          └──────────┬───────────────────┘
      │                            │
      ▼                            ▼
┌────────────────┐      ┌──────────────────────────────┐
│ mac_dev->ops   │      │ hw_ctrl/cmm_chip.c            │
│ bus_io_read/   │      │ chip_cmd_tx()                 │
│ write          │      │ → ops->MtCmdTx()             │
└───────┬────────┘      └──────────┬───────────────────┘
        │                          │
        ▼                          ▼
┌────────────────┐      ┌──────────────────────────────┐
│ [有源码]      │      │ chip/mt7990/mt7992 层        │
│ PCIe 总线驱动   │      │ MtCmdTx → 写 MCU 门铃寄存器  │
│ readl/writel    │      │ → N9 MCU 固件处理            │
└────────────────┘      └──────────────────────────────┘
```

---

## 九、关键结论

1. **本文件 `ee_efuse.c` 全部为开源代码**，无闭源内嵌。

2. **两条独立的 efuse 访问路径并存**：
   - **传统路径**（`eFuseReadRegisters`/`eFusePhysicalWriteRegisters`）：直接通过 `EFUSE_IO_READ32/WRITE32` → MMIO 寄存器操作 EFUSE_CTRL。适用于老芯片或非 `HIF_MT` 接口。
   - **新 MCU 命令路径**（`rtmp_ee_efuse_read16`/`write16`）：通过 `MtCmdEfuseAccessRead/Write` → MCU 命令（有源码，走 AndesSendCmdMsg）。适用于 WiFi7 芯片（MT7990/MT7992 等），通过 `chip_cmd_tx` 发往 N9 MCU 固件处理。

3. **有源码**在 MMIO 访问链路末端（`bus_io_read/write` → 实际 PCIe MMIO 操作）和 MCU 固件（N9 固件二进制）。

4. **所有 chip_ops 函数指针**（`keep_efuse_field_only`, `get_efuse_free_blk_bnum`, `check_RF_lock_down`, `get_sku_decision`）均在开源 chip 目录实现（`mt7990.c`/`mt7992.c`），未进入闭源。

5. **条件编译分支简单**：核心为 `MT_MAC` 区分传统 HIF 与 MT_HIF，`CFG_BIG_ENDIAN` 处理字节序，`CONFIG_ATE` 增加测试 proc 接口，`MT7990` 在 dump 时调整长度。

6. **调用关系最深处**：`eFuseWriteRegisters`（L441）是最复杂的函数，实现了完整的 efuse 映射表管理（find → write → verify → invalidate → retry），是本文件的核心逻辑所在。
