# hw_ctrl EEPROM 全链追溯报告 — M26

> 追溯目标：`package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/`
> 文件：`ee_flash.c`(608行) · `ee_i2cprom.c`(146行) · `ee_prom.c`(217行)
> 工具版本：mt_wifi7 SDK（WiFi7 闭源驱动）
> 追溯日期：2026-07-11

---

## 总调用链拓扑

```
[OpenWrt kernel / 用户态]
    │
    ├─ request_firmware()  ←────────────────────────────────── os_load_code_from_bin()
    ├─ filp_open()/kernel_read()  ←─────────────────────────── RtmpOSFileOpen/Read/Seek/Close()
    ├─ ra_mtd_read_nm()  [Ralink MTD SDK, EXTERN]
    ├─ ra_mtd_read/write()  [Ralink MTD SDK, EXTERN]
    ├─ mt_mtd_read_nm_wifi()  [mt_wifi_mtd.c, EXTERN]
    │
    └─ mac_io_read32()/mac_io_write32()  ──→ hif ops → MMIO
                                              ↑
     ┌────────────────────────────────────────┘
     │
[hw_ctrl 层 — 本追溯范围]
     │
     ├─ ee_flash.c:  RtmpFlashRead/Write() → flash_read/write() macro → MTD
     ├─ ee_i2cprom.c: rtmp_ee_load_from_i2c_eeprom() → MtCmdEepromAccessRead/Write()
     └─ ee_prom.c:    rtmp_ee_prom_read16/write16() → RTMP_IO_READ32/WRITE32() → MMIO
     │
     ├─ RtmpChipOpsEepromHook()  ← 注册 eeread/eewrite/eeread_range/eewrite_range
     │   ├─ E2P_FLASH_MODE → rtmp_ee_flash_read/write (DRAM buffer ops)
     │   ├─ E2P_EEPROM_MODE → rtmp_ee_i2c_eeprom_read16/write16 (I2C)
     │   ├─ E2P_BIN_MODE → rtmp_ee_bin_read16/write16 (file-based BIN)
     │   └─ E2P_EFUSE_MODE → rtmp_ee_efuse_read/write (efuse, 另见 ee_efuse.c)
     │
     ├─ rtmp_nv_init()  ← 初始化入口
     │   ├─ RtmpFlashRead() → 从 MTD 读到 DRAM
     │   ├─ rtmp_ee_flash_init() → validFlashEepromID() / rtmp_ee_flash_reset()
     │   ├─ 条件编译预校准指针: PRE_CAL_MT7915/7990/7992/7993/BELLWETHER
     │   └─ 条件编译校准指针: MT7990/7992/7993
     │
     └─ rtmp_ee_fr_host() / rtmp_ee_fr_mcu() → 通过 ops->bufferModeCmdFill 发命令
```

---

## 文件 1: ee_flash.c（608 行）

### 结构总览

| 行号 | 符号 | 性质 | 备注 |
|------|------|------|------|
| 25–108 | **条件编译树** | 宏分支 | 见下方详细展开 |
| 111–127 | `RtmpFlashRead()` / `RtmpFlashWrite()` | 公开包装 | 直接转发到 `flash_read/write` 宏 |
| 132–139 | `rtmp_ee_init_check()` / `IS_EE_INIT()` | 状态检查 | 检查 `cap->ee_inited` |
| 148–162 | `rtmp_ee_flash_read()` | 单字读 | 从 `ph_dev->EEPROMImage` memcpy 2B |
| 165–178 | `rtmp_ee_flash_write()` | 单字写 | memcpy → `RtmpFlashWrite()` 写回 MTD |
| 181–200 | `rtmp_ee_flash_read_with_range()` | 区间读 | memcpy |
| 203–216 | `rtmp_ee_flash_write_with_range()` | 区间写 | memcpy → `RtmpFlashWrite()` |
| 219–239 | `rtmp_ee_flash_read_all/write_all()` | 全量读写 | 批量操作 |
| 241–306 | `rtmp_ee_flash_reset()` | 回退/重置 | 从 bin 文件或默认 BIN 加载 |
| 308–395 | `Set_EECMD_Proc()` | proc 调试接口 | 仅 `#ifdef LINUX` |
| 398–414 | `validFlashEepromID()` | ID 校验 | 读偏移 0 对比 `pAd->ChipID` |
| 417–477 | `rtmp_ee_flash_init()` | 初始化 | 含 MAC 地址回退随机 |
| 480–605 | `rtmp_nv_init()` | **主初始化入口** | 分配/读/初始化 EEPROMImage |

### 条件编译全分支（25–108 行）

```
ee_flash.c (25) #ifdef RTMP_FLASH_SUPPORT  ← 整个文件守卫
│
├── (31) #ifdef PROPRIETARY_DRIVER_SUPPORT
│   ├── 37: flash_bin_read()  → os_load_code_from_bin() → request_firmware()
│   ├── 54: flash_bin_write() → 不支持（打印日志）
│   └── flash_read/write → flash_bin_read/write
│
└── (63) #else  /* 标准 OpenWrt MTD 路径 */
    │
    ├── (66) #ifdef RA_MTD_RW_BY_NUM
    │   ├── 72:    #ifdef CONFIG_RT2880_FLASH_32M → MTD_NUM_FACTORY=5
    │   ├── 75:    #else                          → MTD_NUM_FACTORY=2
    │   ├── 77:    extern ra_mtd_write(int num, ...)
    │   ├── 78:    extern ra_mtd_read(int num, ...)
    │   └── 80-81: flash_read/write → ra_mtd_read/write(MTD_NUM_FACTORY, ...)
    │
    └── (83) #else
        │
        ├── (85) #ifdef CONFIG_WIFI_MTD
        │   ├── 89: extern mt_mtd_write_nm_wifi(char *name, ...)
        │   ├── 90: extern mt_mtd_read_nm_wifi(char *name, ...)
        │   └── 92-93: flash_read/write → mt_mtd_read/write_nm_wifi("Factory", ...)
        │
        └── (95) #else  /* SDK export func */
            ├── 100: extern ra_mtd_write_nm(char *name, ...)
            ├── 101: extern ra_mtd_read_nm(char *name, ...)
            └── 103-104: flash_read/write → ra_mtd_read/write_nm("Factory", ...)
```

### 关键数据结构流向

```
rtmp_nv_init() (行 480)
  │  os_alloc_mem() → ph_dev->EEPROMImage
  │  RtmpFlashRead() → 从 MTD 读取到 ph_dev->EEPROMImage
  │
  ├── PRE_CAL_MT7915_SUPPORT:  pAd->PreCalImage/TxDPDImage
  ├── PRE_CAL_BELLWETHER_SUPPORT: 同上
  ├── PRE_CAL_MT7990_SUPPORT: 同上 + cap->prek_ee_info.dpd_flash_offset
  ├── PRE_CAL_MT7992_SUPPORT: 同上
  ├── PRE_CAL_MT7993_SUPPORT: 同上
  ├── #ifdef MT7990: TssiCal2G/5G, TxDnlCal, RXGainCal
  ├── #ifdef MT7992: 同上
  └── #ifdef MT7993: 同上
```

---

## 文件 2: ee_i2cprom.c（146 行）

### 结构总览

| 行号 | 符号 | 性质 |
|------|------|------|
| 32–50 | `rtmp_ee_write_to_i2c_eeprom()` | 全量写 I2C EEPROM（循环 1K block） |
| 52–74 | `valid_i2c_eeprom_chip_id()` | ID 校验（读偏移 0，对比 ChipID） |
| 76–111 | `rtmp_ee_load_from_i2c_eeprom()` | 从 I2C EEPROM 加载到 DRAM |
| 113–117 | `rtmp_ee_i2c_eeprom_init()` | 初始化：调用 load |
| 118–135 | `rtmp_ee_i2c_eeprom_read16()` | 读 16-bit: 通过 MtCmdEepromAccessRead |
| 136–145 | `rtmp_ee_i2c_eeprom_write16()` | 写 16-bit: 通过 MtCmdEepromAccessWrite |

### 调用链

```
rtmp_ee_i2c_eeprom_init()
  └─ rtmp_ee_load_from_i2c_eeprom()
       ├─ valid_i2c_eeprom_chip_id()
       │    └─ rtmp_ee_i2c_eeprom_read16() → MtCmdEepromAccessRead()
       ├─ MtCmdEepromAccessRead()   ← EXTERN, 跨有源码
       │   → chip/mcu/mt_cmd.c → MCU 命令
       └─ RtmpChipOpsEepromHook(E2P_BIN_MODE)  ← 切换为 BIN 模式
```

### 有源码

`MtCmdEepromAccessRead`/`MtCmdEepromAccessWrite` 在 `include/mcu/mt_cmd.h` 中声明，实现在 `chip/mcu/mt_cmd.c`。这些函数通过 MCU 命令（有源码，走 AndesSendCmdMsg）完成 I2C EEPROM 访问，**MCU 协议部分有源码（走 AndesSendCmdMsg）**。

#### 相关宏定义

```c
// include/eeprom.h:57
#define I2C_EEPROM_BLOCK  1024
#define EEPROM_SIZE       0x1E00  // 7680 bytes
```

---

## 文件 3: ee_prom.c（217 行）

### 结构总览

| 行号 | 符号 | 性质 | 备注 |
|------|------|------|------|
| 34–48 | `RaiseClock()` / `LowerClock()` | EEPROM 时钟操作 | 写 E2PROM_CSR 寄存器 |
| 52–71 | `ShiftInBits()` | 从 EEPROM 读 16-bit | 时序模拟 |
| 75–96 | `ShiftOutBits()` | 写数据到 EEPROM | 时序模拟 |
| 100–108 | `EEpromCleanup()` | 清理片选 | EECS/EEDI 清零 + 时钟脉冲 |
| 111–126 | `EWEN()` | 写使能 | 发 EWEN 指令 |
| 129–144 | `EWDS()` | 写禁止 | 发 EWDS 指令 |
| 148–173 | `rtmp_ee_prom_read16()` | 读 16-bit | 发 READ opcode → ShiftInBits |
| 176–199 | `rtmp_ee_prom_write16()` | 写 16-bit | EWEN → WRITE opcode → ShiftOutBits → EWDS |
| 202–216 | `rtmp_ee_write_to_prom()` | 全量写 EEPROM | 循环逐字写 |

### 调用链（完整软件模拟 SPI-like 总线）

```
rtmp_ee_prom_read16()
  ├─ RTMP_IO_READ32(E2PROM_CSR)    ← mac_io_read32 → hif ops → MMIO
  ├─ ShiftOutBits(EEPROM_READ_OPCODE)  ← 时序模拟
  ├─ ShiftOutBits(offset)
  ├─ ShiftInBits()  ← 读回 16-bit
  └─ EEpromCleanup()

rtmp_ee_prom_write16()
  ├─ EWEN()  ← 写使能时序
  ├─ ShiftOutBits(EEPROM_WRITE_OPCODE)
  ├─ ShiftOutBits(offset)
  ├─ ShiftOutBits(data, 16)
  ├─ RtmpusecDelay(10000)  ← 10ms 等待写完成
  └─ EWDS()  ← 写禁止
```

### 硬件寄存器

```c
// include/eeprom.h:2366-2369
#define EEDO  0x08  // Data Out pin
#define EEDI  0x04  // Data In pin
#define EECS  0x02  // Chip Select pin
#define EESK  0x01  // Serial Clock pin

// include/eeprom.h:2372-2375
#define EEPROM_WRITE_OPCODE  0x05
#define EEPROM_READ_OPCODE   0x06
#define EEPROM_EWDS_OPCODE   0x10
#define EEPROM_EWEN_OPCODE   0x13

// chip/mac_mt/dmac/mt_dmac.h:1983
#define E2PROM_CSR  0x0004  // MAC DMAC 寄存器地址
```

### 有源码

`RTMP_IO_READ32`/`RTMP_IO_WRITE32`（定义在 `include/mt_io.h:80-81`）：
- 展开为 `mac_io_read32()`/`mac_io_write32()`，定义在 `hif/mt_io.c:166-180`
- 内部通过 `hc_get_io_ops()` 获取函数指针 `ops->mac_io_read32`/`ops->mac_io_write32`
- 这些 ops 由 HIF 层（PCIe/USB/MMIO 接口）注册，最终执行 `writel()`/`readl()` 到硬件

---

## EEPROM 模式选择与函数指针分发

### 入口：`RtmpChipOpsEepromHook()`（hw_ctrl/eeprom.c:1209）

```
RtmpChipOpsEepromHook(pAd, forceMode)
  │
  ├─ e2p_type = forceMode (E2P_NONE=0x00 ~ E2P_BIN_MODE=0x04)
  │
  ├─ case E2P_EEPROM_MODE (0x03):
  │     eeinit  = rtmp_ee_i2c_eeprom_init
  │     eeread  = rtmp_ee_i2c_eeprom_read16
  │     eewrite = rtmp_ee_i2c_eeprom_write16
  │     ee_gen_cmd = rtmp_ee_fr_mcu
  │
  ├─ case E2P_BIN_MODE (0x04):
  │     eeinit  = rtmp_ee_bin_init
  │     eeread  = rtmp_ee_bin_read16
  │     eewrite = rtmp_ee_bin_write16
  │     eeread_range  = rtmp_ee_bin_read_with_range
  │     eewrite_range = rtmp_ee_bin_write_with_range
  │     ee_gen_cmd = rtmp_ee_fr_host
  │
  ├─ case E2P_FLASH_MODE (0x02):
  │     由 rtmp_nv_init() 直接使用 RtmpFlashRead() 加载
  │
  └─ case E2P_EFUSE_MODE (0x01):
       由 ee_efuse.c 处理（本追溯不覆盖）
```

### 调用链路由

```
chip_eeprom_read16()  (cmm_chip.c:61)
  └─ ops->eeread(ad, offset, value)
       ├── (E2P_EEPROM_MODE) → rtmp_ee_i2c_eeprom_read16 → MtCmdEepromAccessRead → MCU
       ├── (E2P_BIN_MODE)    → rtmp_ee_bin_read16        → memcpy from DRAM buffer
       └── (E2P_FLASH_MODE)  → rtmp_ee_flash_read        → memcpy from DRAM buffer

RT28xx_EEPROM_READ16()  (cmm_chip.h:1273)
  └─ chip_eeprom_read16()
```

---

## 有源码汇总

| 边界类型 | 函数/符号 | 定义位置 | 闭源原因 |
|----------|-----------|----------|----------|
| **Linux 内核 API** | `request_firmware()` | kernel/ | 标准内核 API |
| **Linux 内核 API** | `filp_open()` / `kernel_read()` | kernel/ | 标准内核 API |
| **Linux 内核 API** | `writel()` / `readl()` | kernel/ | 标准内核 API |
| **Linux 内核 API** | `udelay()` | kernel/ | 标准内核 API |
| **Ralink MTD SDK** | `ra_mtd_read()` / `ra_mtd_write()` | 不在本仓（Ralink SDK） | 有源码 |
| **Ralink MTD SDK** | `ra_mtd_read_nm()` / `ra_mtd_write_nm()` | 不在本仓（Ralink SDK） | 有源码 |
| **WiFi MTD 模块** | `mt_mtd_read_nm_wifi()` / `mt_mtd_write_nm_wifi()` | 不在本仓（mt_wifi_mtd.c） | 有源码 |
| **HIF 层 ops** | `ops->mac_io_read32` / `ops->mac_io_write32` | hif/mt_io.c → 函数指针 | 函数指针由闭源 HIF 模块注册 |
| **MCU 命令** | `MtCmdEepromAccessRead()` / `MtCmdEepromAccessWrite()` | chip/mcu/mt_cmd.c → MCU 协议 | MCU 固件二进制 |
| **MCU 命令** | `ops->bufferModeCmdFill` | 函数指针 | 由芯片层有源码注册 |
| **BIN 默认数据** | `cap->EEPROM_DEFAULT_BIN` | 芯片描述结构体 | 由芯片层闭源填充 |
| **chip_cap/chip_ops** | `hc_get_chip_cap()` / `hc_get_chip_ops()` | hdev_ctrl.c | 透明转发，数据由闭源注册 |

### 透明度统计

| 层级 | 文件 | 行数 | 状态 |
|------|------|------|------|
| ee_flash.c | 本追溯 | 608 | 全开源 |
| ee_i2cprom.c | 本追溯 | 146 | 全开源（调用 有源码 MCU接口） |
| ee_prom.c | 本追溯 | 217 | 全开源（通过 MMIO 操作硬件） |
| cmm_chip.c | 同目录 | 858 | 分发层，开源 |
| hdev_ctrl.c | 同目录 | 2507 | 基础设施，开源 |
| eeprom.c | 同目录 | 1924 | 含 RtmpChipOpsEepromHook 等，开源 |
| mt_io.c | hif/ | 274 | HIF 分发层，开源 |
| rt_linux.c | os/linux/ | 4128 | OS 抽象层，开源 |
| rt_profile.c | os/linux/ | 869 | 设备 profile，开源 |
| mt_cmd.c | chip/mcu/ | — | **闭源二进制** |
| mt_wifi_mtd.c | extern | — | **有源码模块** |
| Ralink SDK | extern | — | **有源码** |

---

## 条件编译启用默认路径（针对 TL-7DR7230 v2）

根据 `.config` 与 `configs/` 目录推断的编译配置：

```
RTMP_FLASH_SUPPORT       = y  （整个 ee_flash.c 使能）
PROPRIETARY_DRIVER_SUPPORT = n （走标准 MTD 路径）
RA_MTD_RW_BY_NUM         = n （非 Ralink APSoC）
CONFIG_WIFI_MTD          = y （mt_wifi_mtd.c 模块）
→ flash_read/write → mt_mtd_read_nm_wifi("Factory", ...)
```

即当前设备使用 **`CONFIG_WIFI_MTD`** 路径，通过 `mt_mtd_read_nm_wifi`/`mt_mtd_write_nm_wifi` 访问 `Factory` 分区。

---

## 初始化时序

```
rtmp_nv_init()                    ← rt_linux.c 驱动入口
  │
  ├─ os_alloc_mem() → EEPROMImage (DRAM)
  ├─ RtmpFlashRead()              → mt_mtd_read_nm_wifi("Factory", ...) → MTD → SPI-NAND
  ├─ rtmp_ee_flash_init()
  │    ├─ validFlashEepromID()    → 读偏移 0 校验
  │    └─ rtmp_ee_flash_reset()   ← 若校验失败，从 bin 文件回退
  │         ├─ get_bin_image_file()  ← 芯片 ops（有源码）
  │         ├─ RtmpOSFileOpen/Read   ← filp_open/kernel_read
  │         └─ cap->EEPROM_DEFAULT_BIN ← 芯片默认数据（有源码）
  │
  ├─ 条件编译: 预校准/校准指针映射
  └─ pE2pCtrl->e2pCurMode = E2P_FLASH_MODE
     pE2pCtrl->e2pSource  = E2P_SRC_FROM_FLASH
```
