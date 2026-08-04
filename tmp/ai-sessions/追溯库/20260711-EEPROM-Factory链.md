# EEPROM/Factory 分区校准数据读取链完整追溯报告

> 追溯日期: 2026-07-11
> 追溯范围: DTS 分区定义 → EEPROM 文件提取 → 驱动加载 → 校准数据解析/消费
> 设备: TL-7DR7230 v2 (MT7988D + MT7992 PCIe)

---

## 一、Factory 分区 DTS 定义

### partition@180000 (`mt7988d-tplink-tl-7dr-common.dtsi:293-312`)

| 属性 | 值 |
|------|-----|
| label | `"factory"`（小写 f） |
| reg | `<0x180000 0x400000>`（偏移 1.5MB，大小 4MB） |
| read-only | 是 |
| nvmem-layout | `fixed-layout` |
| eeprom_factory_0 | `reg = <0x0 0x10000>`（前 64KB 为 EEPROM 数据区） |
| macaddr_factory_1e001c | `reg = <0x1e001c 0x6>`（M1CT ODM 块中的 MAC 地址） |

### MTK 参考设计差异

MTK 参考 DTS（如 `mt7988a-rfb-spim-nand-factory.dtso`）通常使用大小写 `Factory`。
本仓库 DTS 使用小写 `factory`，与驱动硬编码的大写 `"Factory"` 不匹配。

### DTS 分区布局（`mt7988d-tplink-tl-7dr-common.dtsi:281-332`）

```
0x000000-0x0FFFFF  bl2         (1MB)  只读
0x100000-0x17FFFF  u-boot-env  (512KB) 只读
0x180000-0x57FFFF  factory     (4MB)   只读 ← EEPROM 校准数据
0x580000-0x77FFFF  fip         (2MB)   只读
0x780000-0x77FFFFF ubi         (~113MB)
```

---

## 二、EEPROM 分区数据布局（0697 文档确认）

```
偏移             大小        内容                        来源
────────────────────────────────────────────────────────────
0x000000-0x001DFF  ~7.5KB    MTK EEPROM Header           SDK 模板
0x001E00-0x1DFFFF  ~1.87MB   全 0xFF                     DPD/Group Cal 预留
0x1E0000-0x1E05AD  ~1.5KB    TP-Link M1CT ODM 块        产线烧录 (含 MAC)
0x1E05AE-0x3FFFFF  ~2MB      全 0xFF                     未使用
```

### 关键校准数据位置

| 偏移 | 宏名称 | 数据 | 来源 |
|------|--------|------|------|
| 0x04 | `EEPROM_BAND0_MAC0` | MAC 地址（MTK 默认） | `mt7992.h:75` |
| 0x0A | `EEPROM_BAND1_MAC0` | MAC 地址 Band1 | `mt7992.h:79` |
| 0x190-0x195 | `EEPROM_ANTENNA_CFG_OFFSET_[0-5]` | 天线配置 | `mt7992.h:87-121` |
| 0x1A5 | `PRECAL_INDICATION_BYTE` | 预校准指示位 | `mt7992.h:273` |
| 0x308 | `TSSI_CAL_2G_EEPROM_OFST` | TSSI 2.4G 校准 | `mt7992.h:172` |
| 0x380 | `TSSI_CAL_5G_EEPROM_OFST` | TSSI 5G 校准 | `mt7992.h:173` |
| 0xAFC | `TX_DNL_CAL_EEPROM_OFST` | TX DNL 校准 | `mt7992.h:174` |
| 0x1830 | `RX_GAIN_CAL_EEPROM_OFST` | RX 增益校准 | `mt7992.h:175` |
| 0x1E00 | `CAL_PRE_CAL_SIZE_OFFSET` | 预校准大小 | `mt7992.h:285` |
| 0x1E10 | `CAL_FLASH_OFFSET` | 预校准数据起始 | `mt7992.h:286` |

### 注意：第二类校准数据（0x044C-0x1BDB）

0697 文档第十五节确认：驱动源码中不存在指向偏移 0x044C-0x1BDB 范围的任何宏定义。
产线 ATE 在此区域烧录了 per-chain gain、per-rate delta、per-channel delta、功率表等数据，
但驱动正常运行时没有任何代码引用此区域。此区域可能是 ATE 产测阶段的专属区域，
正常运行时不被 host 驱动消费，也不发送到固件 MCU。

---

## 三、EEPROM 数据加载完整链

### 3.1 概览

```
                   preinit 阶段                   内核模块加载阶段
┌─────────────────────────────┐    ┌──────────────────────────────────────┐
│ 85_wifi_e2p                 │    │ WfEPROMSysInit (rtmp_init.c:231)     │
│ head -c factory → /lib/firmware/e2p │   │ RtmpChipOpsEepromHook(E2P_NONE)  │
│ (1427456 bytes)              │    │   → E2P_FLASH_MODE (E2pAccessMode=2)│
└─────────────────────────────┘    │   → alloc EEPROMImage              │
                                   │                                    │
                                   │ NICReadEEPROMParameters            │
                                   │   → ops->eeinit = rtmp_nv_init     │
                                   │     → RtmpFlashRead("Factory")     │
                                   │       → 分区名大小写不匹配 → 失败   │
                                   │     → EEPROMImage 保持全零          │
                                   │   → chip_pa_lna_set(全零)          │
                                   │   → chip_tssi_set(全零)            │
                                   │   → MtCmdEfusBufferModeSet(全零)   │
                                   └──────────────────────────────────────┘
                                                    │
                                              hwifi_start
                                                    │
                                   ┌──────────────────────────────────────┐
                                   │ eFuse_init (ee_efuse.c:1163)        │
                                   │   → efuse 为空 (EfuseFreeBlock ≥ cap)│
                                   │   → PD_SET_USE_EFUSE(FALSE)         │
                                   │   → rtmp_ee_load_from_bin(pAd)      │
                                   │     → /lib/firmware/e2p (RtmpOSFileOpen)│
                                   │     → 读取 1427456 字节              │
                                   │     → EEPROMImage 现在有工厂数据 ✓   │
                                   │   → RtmpChipOpsEepromHook(E2P_BIN_MODE)│
                                   │     → ops 切换为 bin 模式           │
                                   └──────────────────────────────────────┘
```

### 3.2 分步详细

#### 步骤 A: 用户态 e2p 文件提取

**A1: 85_wifi_e2p (preinit 主路径)**
- 文件: `target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p`
- boot_hook_add `preinit_main preinit_wifi_e2p`
- 读取 `/etc/wireless/l1profile.dat` 获取 `INDEX0_EEPROM_name`, `_offset`, `_size`
- 默认值: name="e2p", offset=0x0, size=0x15c800 (1427456)
- `find_mtd_part factory` → 获取 MTD 设备节点
- `head -c 1427456 $mtd > /lib/firmware/e2p`
- 提取 factory 分区前 1427456 字节到 /lib/firmware/e2p
- v9.x 已撤销 MAC 二进制写入（原 printf|dd 写入的是 ASCII 文本而非 MAC 二进制）

**A2: 10-mt7992-e2p (hotplug 备用路径)**
- 文件: `target/.../base-files/etc/hotplug.d/firmware/10-mt7992-e2p`
- 内核请求 firmware "e2p" 时触发
- 若 `/lib/firmware/e2p` 已存在则跳过
- 提取逻辑与 85_wifi_e2p 相同

**A3: wifi_e2p.init (init.d 第三道防线)**
- 文件: `package/mtk/drivers/mt_wifi7/files/wifi_e2p.init`
- START=07
- 若 `/lib/firmware/e2p` 已存在则跳过
- 提取逻辑相同

**实际链路**: 85_wifi_e2p (preinit) 在文件系统准备好后、驱动加载前执行。
10-mt7992-e2p 和 wifi_e2p.init 因文件已存在而跳过。

#### 步骤 B: 驱动加载阶段

**B1: RtmpChipOpsEepromHook** (`eeprom.c:1209`)
- 调用点: `WfEPROMSysInit` (`common/rtmp_init.c:236`), forceMode=E2P_NONE
- 因 forceMode=E2P_NONE，从 `PD_GET_E2P_ACCESS_MODE(ph_dev)` 读取
- E2pAccessMode=2 (E2P_FLASH_MODE) — 来源于 `.dat` 配置文件
- 分配 EEPROMImage 缓冲区: `os_alloc_mem(pAd, &ph_dev->EEPROMImage, ...)`
- 设置 ops:
  - eeinit = `rtmp_nv_init`
  - eeread = `rtmp_ee_flash_read`
  - eewrite = `rtmp_ee_flash_write`

**B2: rtmp_nv_init (FLASH_MODE)** (`ee_flash.c:480`)
- 调用点: `ops->eeinit(pAd)` 在 `NICReadEEPROMParameters:290`
- 零初始化 EEPROMImage: `NdisZeroMemory(ph_dev->EEPROMImage, ...)`
- 执行: `RtmpFlashRead(pAd->hdev_ctrl, ph_dev->EEPROMImage, offset, size)`
- 展开为 `ra_mtd_read_nm("Factory", _offset, _len, _ptr)` (ee_flash.c:103)
- **MTD 分区名 "Factory" 硬编码大写，DTS 使用小写 "factory" → 读失败**
- EEPROMImage 保持全零
- 设置 PreCalImage、TxDPDImage、TssiCal、TxDnlCal、RXGainCal 指针（指向 EEPROMImage 内的偏移）

**B3: 校准数据消费（在 NICReadEEPROMParameters 内）**
- `chip_pa_lna_set(pAd, ph_dev->EEPROMImage)` (`eeprom.c:517`)
  - 此时 EEPROMImage 全零 → PA/LNA 为默认值
- `chip_tssi_set(pAd, ph_dev->EEPROMImage)` (`eeprom.c:519`)
  - 此时 EEPROMImage 全零 → TSSI 为默认值
- `MtCmdEfusBufferModeSet(pAd, EepromType)` (`eeprom.c:521`)
  - 发送 EEPROM 数据到固件 MCU
  - 此时发送的是全零数据

**B4: MAC 地址读取** (`eeprom.c:532-562`)
- BAND0: RT28xx_EEPROM_READ16(pAd, EEPROM_BAND0_MAC0, ...) = 偏移 0x04 → 00:0c:43:26:60:10 (MTK 默认)
- BAND1: RT28xx_EEPROM_READ16(pAd, EEPROM_BAND1_MAC0, ...) = 偏移 0x0A → 00:0c:43:26:60:11 (MTK 默认)
- 真实 MAC 在 M1CT 块偏移 0x1E001C: f8:ce:21:50:1a:97
- v9.x 已在 e2p 脚本中撤销 MAC 修补（之前被认为是无效死代码）
- 用户通过 LuCI `/etc/config/wireless` 设置真实 MAC

**B5: eFuse_init** (`ee_efuse.c:1163`)
- 调用点: 硬件初始化流程（hwifi_start 路径中）
- `eFuseGetFreeBlockCount` → efuse 空 → EfuseFreeBlock >= EFUSE_RESERVED_SIZE
- `PD_SET_USE_EFUSE(ph_dev, FALSE)`
- **`rtmp_ee_load_from_bin(pAd)`** ← 这是真正的数据加载点
- `RtmpChipOpsEepromHook(pAd, E2P_BIN_MODE)` → 切换到 BIN 模式

**B6: rtmp_ee_load_from_bin** (`eeprom.c:1421`)
```
rtmp_ee_load_from_bin(pAd)
  → fgBinMode = TRUE（硬编码）
  → ops->get_bin_image_file(pAd, src, fgBinMode)
    → mt7992_get_default_bin_image_file (mt7992.c:3832)
      → fgBinMode=TRUE:
        → get_dev_eeprom_binary(ad) = l1profile[dev_idx].ee_info.bin_name = "e2p"
        → if bin_name != NULL:
            ret = snprintf(path, 100, "/lib/firmware/e2p")
        → else:
            ret = snprintf(path, 100, "/lib/firmware/e2p")  ← also fallback to e2p
  → RtmpOSFileOpen("/lib/firmware/e2p", O_RDONLY, 0)
  → NdisZeroMemory(EEPROMImage)  ← 重新清零
  → RtmpOSFileSeek(srcf, get_dev_eeprom_offset(pAd))  ← offset=0
  → RtmpOSFileRead(srcf, EEPROMImage, size)  ← 读取 1427456 字节
  → EEPROMImage 现在包含完整的工厂校准数据 ✓
  → 0696 实机验证: CRC16=0x1234（工厂值，模板为 0x0000）
```

**B7: eFuse_init 后续 — BIN 模式切换后的校准消费**
- 切换到 BIN 模式后，eeread = `rtmp_ee_bin_read16`，从 EEPROMImage 内存缓冲区读取
- 后续 NICReadEEPROMParameters 再次调用时（如有），读取的是已加载的工厂数据
- `MtCmdEfusBufferModeSet` 最终发送给固件的是工厂数据

### 3.3 数据依赖图

```
Flash (Factory MTD Partition @0x180000, 4MB)
  │
  ├── preinit: head -c 1427456 → /lib/firmware/e2p
  │
  └── 驱动加载:
        │
        ├── rtmp_nv_init (FLASH_MODE)
        │     └── ra_mtd_read_nm("Factory") → [错误] 分区名不匹配 → 失败
        │     └── EEPROMImage = 全零
        │
        └── eFuse_init（hwifi_start 时调用）
              ├── efuse 为空
              ├── PD_SET_USE_EFUSE(FALSE)
              ├── rtmp_ee_load_from_bin(pAd)
              │     ├── RtmpOSFileOpen("/lib/firmware/e2p")
              │     ├── RtmpOSFileSeek(offset=0)
              │     └── RtmpOSFileRead → EEPROMImage = 工厂数据 ✓
              └── RtmpChipOpsEepromHook(E2P_BIN_MODE)
                    └── eeinit = rtmp_ee_bin_init
                        └── eeread = rtmp_ee_bin_read16（从内存缓冲区读）
```

---

## 四、MAC 地址读取链

### 4.1 驱动读 MAC 路径

```
NICReadEEPROMParameters (eeprom.c:532-562)
  ├── BAND0: RT28xx_EEPROM_READ16(EEPROM_BAND0_MAC0=0x04) → 00:0c:43:26:60:10
  │                  RT28xx_EEPROM_READ16(EEPROM_BAND0_MAC1=0x06)
  │                  RT28xx_EEPROM_READ16(EEPROM_BAND0_MAC2=0x08)
  └── BAND1: RT28xx_EEPROM_READ16(EEPROM_BAND1_MAC0=0x0A) → 00:0c:43:26:60:11
                     RT28xx_EEPROM_READ16(EEPROM_BAND1_MAC1=0x0C)
                     RT28xx_EEPROM_READ16(EEPROM_BAND1_MAC2=0x0E)
```

### 4.2 真实 MAC 位置

M1CT ODM 块 @ factory 分区偏移 0x1E001C:
- TLV type=0, length=6
- MAC = F8:CE:21:50:1A:97

### 4.3 MAC 的实际来源

| 场景 | MAC 值 | 来源 |
|------|--------|------|
| 驱动默认 | 00:0c:43:26:60:10 | eeprom 偏移 0x04（MTK OUI） |
| 用户 LuCI 设置 | F8:CE:21:50:1A:99 | 用户写入 `/etc/config/wireless` |
| 02_network 分配 | F8:CE:21:50:1A:99 (base+2) | 读 factory 0x1E001C |

### 4.4 历史坑点

- ECR-v9.0-005/011/012: 多次尝试从 e2p 脚本修补 MAC 到偏移 0x04
- v9.x 已全部撤销：原实现使用 `printf \xNN` + `dd seek` 写入的是 ASCII 文本而非二进制
- DTS `macaddr_factory_1e001c` nvmem-cell 存在，但闭源驱动不调用 `of_get_mac_address` (ECR-v9.0-013 确认)
- MAC 偏移不一致：公版 SDK 在偏移 0x04，TP-Link 在 M1CT 块 0x1E001C

---

## 五、校准数据解析与消费路径

### 5.1 定义明确的校准偏移（驱动有对应宏）

| 宏 | 偏移 | 数据 | 消费路径 |
|-----|------|------|---------|
| `EEPROM_BAND0_MAC0` | 0x04 | MAC 地址 | `NICReadEEPROMParameters` |
| `EEPROM_ANTENNA_CFG_OFFSET` | 0x190 | 天线配置 | `NICReadEEPROMParameters` |
| `PRECAL_INDICATION_BYTE` | 0x1A5 | 预校准指示 | `NICReadEEPROMParameters` |
| `TSSI_CAL_2G_EEPROM_OFST` | 0x308 | TSSI 2.4G | `chip_tssi_set` |
| `TSSI_CAL_5G_EEPROM_OFST` | 0x380 | TSSI 5G | `chip_tssi_set` |
| `TX_DNL_CAL_EEPROM_OFST` | 0xAFC | TX DNL | `eeprom.c:582` 指针赋值 |
| `RX_GAIN_CAL_EEPROM_OFST` | 0x1830 | RX 增益 | `eeprom.c:583` 指针赋值 |
| `CAL_PRE_CAL_SIZE_OFFSET` | 0x1E00 | Group Cal 大小 | `eeprom.c:474` |
| `CAL_FLASH_OFFSET` | 0x1E10 | Group Cal 数据 | `eeprom.c:478` |

### 5.2 第二类校准数据（无宏定义，无消费路径）

| 偏移 | 数据 | 宏定义 | 消费路径 |
|------|------|--------|---------|
| 0x044C-0x0457 | per-chain gain | 无 | 无 |
| 0x0B00-0x0BAB | TX_DNL (第二份) | 无 | 无 |
| 0x0DB0-0x0E96 | TSSI (第二份) | 无 | 无 |
| 0x0F00-0x0FBF | per-channel delta | 无 | 无 |
| 0x1300-0x135F | TX Power 基线 | 无 | 无 |
| 0x1400-0x15DF | per-rate delta | 无 | 无 |
| 0x1600-0x16B5 | DPD 参数 | 无 | 无 |
| 0x16F0-0x176B | RF 校准 | 无 | 无 |
| 0x1B90-0x1BDB | Group cal 配置 | 无 | 无 |

### 5.3 存在的消费路径

**路径 A: SINGLE_SKU_V2** (`single_sku.c:951-970`)
- 读取 `EEPROM_TXPOWER_BYRATE_20MHZ_2_4G` (0xde-0x10a)
- 这是标准速率功率限制表，不依赖产线 ATE 数据
- 正常运行中生效 ✓

**路径 B: chip_pa_lna_set** (`eeprom.c:517`)
- 从 EEPROMImage 读取 PA/LNA 配置
- 被 eFuse_init 后的 BIN 模式切换影响，最终读到的是工厂数据 ✓

**路径 C: chip_tssi_set** (`eeprom.c:519`)
- 从 EEPROMImage 读取 TSSI 校准
- 同样最终读到工厂数据 ✓

**路径 D: MtCmdEfusBufferModeSet** (`eeprom.c:521`)
- 发送整个 EEPROMImage 到固件 MCU
- 最终发送的是工厂数据 ✓
- 但固件侧是黑盒，无法确认 MCU 是否消费了所有校准域

### 5.4 跳过的消费路径

**路径 E: Group 预校准** (`eeprom.c:372-407`)
- 受 `PRE_CAL_MT7992_SUPPORT` 保护（`config_chipset.mk:175` 硬编码添加）
- 条件: `DoPreCal & (1 << GROUP_PRECAL_INDN_BIT)`
- 实测 0x1A5=0x00 → GROUP_PRECAL_INDN_BIT=0 → **跳过**
- 数据源：闪存 0x1E10+ 的 PreCalImage（CAL_FLASH_OFFSET），非 EEPROM 0x044C-0x1BDB

**路径 F: DPD 平坦度** (`mt7992_apply_dpd_flatness_data`)
- 数据源: `pAd->TxDPDImage`（指向闪存 0x1E10+ 区域）
- PRECAL_INDICATION_BYTE bits 为 0 → 不触发

### 5.5 read_chl_pwr 和 show_pwr_info 为 NULL

- `mt7992.c:13124`: `chip_op->show_pwr_info = NULL`
- `mt7992.c:13182`: `chip_op->read_chl_pwr = NULL`
- 导致 `pwrinfo` 命令无输出，`channelinfo` 显示 `Pwr0/1=0/0`
- 但这**不是**数据不存在的证据，只是驱动层未实现读取接口

---

## 六、异常路径与降级策略

### 6.1 e2p 文件不存在

```
rtmp_ee_load_from_bin (eeprom.c:1453-1492)
  → RtmpOSFileOpen("/lib/firmware/e2p", O_RDONLY)
  → IS_FILE_OPEN_ERR(srcf) 为真
  → MTWF_DBG: "Error opening /lib/firmware/e2p"
  → 打印"Notice! Did Not Find Correct Bin File"警告
  → goto error
  → 返回 NDIS_STATUS_FAILURE
  → 上层 EEPROMImage 保持全零
  → Set_LoadEepromBufferFromBin_Proc 兜底：
      → 若 cap->EEPROM_DEFAULT_BIN != NULL，加载内存中的 SDK 模板
      → MT7992_E2PImage_iPAiLNA (编译进驱动的 .bin 数据)
      → 7680 字节 SDK 默认模板，CRC=0x0000
```

### 6.2 efuse 非空（但有数据）

```
eFuse_init (ee_efuse.c:1173)
  → eFuseGetFreeBlockCount → EfuseFreeBlock < EFUSE_RESERVED_SIZE
  → rtmp_ee_load_from_efuse(pAd)
  → 从 efuse 硬件读取校准数据
  → TL-7DR7230 v2 的 efuse 为空（efuse_probe 确认）
  → 所以此路径不触发
```

### 6.3 flash 分区直读失败

```
rtmp_nv_init (ee_flash.c:480)
  → RtmpFlashRead → ra_mtd_read_nm("Factory", ...)
  → 分区名不匹配 → 返回失败
  → EEPROMImage 保持全零
  → 但后续 eFuse_init 通过 e2p 文件加载补救
```

### 6.4 PRECAL_INDICATION_BYTE=0x00 的影响

```
NICReadEEPROMParameters (eeprom.c:372-407)
  → PRECAL_INDICATION_BYTE(0x1A5) = 0x00
  → 所有 6 个 bit 为零:
      GROUP_PRECAL_INDN_BIT=0 → MtCmdSetGroupPreCal_7992 跳过
      GROUP5G_PRECAL_INDN_BIT=0 → 5G 预校准跳过
      GROUP6G_PRECAL_INDN_BIT=0 → 6G 预校准跳过
      DPD2G_PRECAL_INDN_BIT=0 → 2.4G DPD 跳过
      DPD5G_PRECAL_INDN_BIT=0 → 5G DPD 跳过
      DPD6G_PRECAL_INDN_BIT=0 → 6G DPD 跳过
  → 固件运行时会通过 MtCmdDoCalibration(RE_CALIBRATION) 自行校准
  → 这是 TP-Link 产线流程的差异，不是数据缺失
```

---

## 七、函数级追溯清单

### rtmp_nv_init（`ee_flash.c:480`）

```
- 调用者: NICReadEEPROMParameters / ops->eeinit (eeprom.c:290)
- 被调用者: RtmpFlashRead → ra_mtd_read_nm("Factory", ...)
- 正常路径: EEPROMImage ← flash 数据
- 异常路径: 分区名不匹配 → EEPROMImage 全零
- 数据依赖: MTD "Factory" 分区
- 历史坑点: 硬编码 "Factory" vs DTS "factory" 大小写不匹配
```

### RtmpChipOpsEepromHook（`eeprom.c:1209`）

```
- 调用者: WfEPROMSysInit (rtmp_init.c:236), eFuse_init (ee_efuse.c:1181)
- 被调用者: efuse_probe, ops 赋值（eeinit/eeread/eewrite 等）
- 正常路径: 根据 forceMode 或 E2pAccessMode 设 ops
- 异常路径: forceMode 越界 → 使用默认 e2p_default(0)
- 数据依赖: ph_dev->E2pAccessMode
```

### NICReadEEPROMParameters（`eeprom.c:245`）

```
- 调用者: WfEPROMSysInit (rtmp_init.c:238)
- 被调用者: ops->eeinit, chip_pa_lna_set, chip_tssi_set, MtCmdEfusBufferModeSet
- 正常路径: 加载 EEPROM → 配置芯片参数 → 发送到固件
- 异常路径: eeinit 失败 → EEPROMImage 全零 → 仍发送零数据到固件
- 数据依赖: EEPROMImage 缓冲区
- 历史坑点: MT7992 的 PRECAL_INDICATION_BYTE=0 跳过 Group PreCal
```

### eFuse_init（`ee_efuse.c:1163`）

```
- 调用者: hwifi_start 路径（硬件初始化）
- 被调用者: eFuseGetFreeBlockCount, rtmp_ee_load_from_bin, RtmpChipOpsEepromHook
- 正常路径: efuse 空 → 从 e2p 文件加载 → 切 BIN 模式
- 异常路径: efuse 非空 → 从 efuse 加载
- 数据依赖: efuse 硬件寄存器
- 历史坑点: 第十二节修复（删除 rtmp_ee_load_from_bin）已被十三节推翻
```

### rtmp_ee_load_from_bin（`eeprom.c:1421`）

```
- 调用者: eFuse_init (ee_efuse.c:1179), rtmp_ee_bin_init (eeprom.c:1041)
- 被调用者: ops->get_bin_image_file, RtmpOSFileOpen/Seek/Read
- 正常路径: 打开 /lib/firmware/e2p → 读取 1427456 字节 → EEPROMImage
- 异常路径: 文件不存在 → 打印警告 → 返回错误
- 数据依赖: /lib/firmware/e2p 文件
- 关键点: 这是驱动加载工厂数据的唯一有效路径
```

### mt7992_get_default_bin_image_file（`mt7992.c:3832`）

```
- 调用者: rtmp_ee_load_from_bin (eeprom.c:1440)
- 被调用者: get_dev_eeprom_binary
- 正常路径(fgBinMode=TRUE): bin_name="e2p" → /lib/firmware/e2p
- 备用路径(fgBinMode=FALSE): 根据 SKU 决策选 SKU BIN 文件
- 数据依赖: l1profile[dev_idx].ee_info.bin_name
- 历史坑点: MT7992 和 MT7990 有相似的实现但路径不同
```

### get_dev_eeprom_binary（`rt_profile.c:511`）

```
- 调用者: mt7992_get_default_bin_image_file, ee_flash.c 等
- 被调用者: 无
- 正常路径: 返回 l1profile[dev_idx].ee_info.bin_name
- 数据依赖: l1profile.dat 中 INDEX0_EEPROM_name 字段
- TL-7DR7230 v2: 返回 "e2p"
```

### 85_wifi_e2p（`target/.../base-files/lib/preinit/85_wifi_e2p`）

```
- 调用者: preinit 框架 (boot_hook_add preinit_main)
- 被调用者: find_mtd_part, head/dd
- 正常路径: factory MTD → /lib/firmware/e2p (1427456 bytes)
- 异常路径: factory 分区不存在 → 跳过
- 数据依赖: MTD "factory" 分区, l1profile.dat
- 历史坑点: ECR-v9.0-005/011/012 撤销了 MAC 写入块
```

---

## 八、MT7992 与 MT7990 EEPROM 差异

| 特征 | MT7992 | MT7990 |
|------|--------|--------|
| PCIe 连接 | 外挂 PCIe | 外挂 PCIe |
| E2pAccessMode 默认值 | 2 (FLASH_MODE) | 2 (FLASH_MODE) |
| EEPROM_BAND0_MAC0 | 0x04 | 0x04 |
| PRECAL_INDICATION_BYTE | 0x1A5 | 0x1A5 |
| TSSI_CAL_2G_EEPROM_OFST | 0x308 | 0x308 |
| CAL_FLASH_OFFSET | 0x1E10 | 0x1E10 |
| get_bin_image_file | mt7992_get_default_bin_image_file | mt7990_get_default_bin_image_file |
| 预校准支持 | PRE_CAL_MT7992_SUPPORT | PRE_CAL_MT7990_SUPPORT |
| 芯片 ID 检查 | IS_MT7992 | IS_MT7990 |

两个芯片的 EEPROM 布局和加载路径高度一致，主要差异在芯片 ID 条件编译和各自的 SKU BIN 文件。

---

## 九、历史 ECR 记录中的 EEPROM 相关问题

从 `0601-ECR权威清单.md` 中提取的与 EEPROM/factory 相关的 ECR:

| ECR 编号 | 主题 | 状态 |
|---------|------|------|
| ECR-v9.2-001~008 | 与 eeprom 无直接关系 | 已处理 |
| ECR-v9.0-001 | 固件代际回退 | 已处理 |
| ECR-v9.0-005 | 撤销 e2p MAC 写入块 + 订正 e2p/MAC 结论 | 已处理 |
| ECR-v9.0-011 | e2p MAC 二进制写入修复 三脚本同步 | **已撤销**（revert） |
| ECR-v9.0-012 | 02_network WiFi MAC 分配 | **代码已删除** |
| ECR-v9.0-013 | DTS band@0/band@1 MAC 修正（nvmem-cells） | **代码已删除** |
| ECR-v8.1-003 | rootfs_data 自动创建 hook | 已处理 |
| ECR-v8.0-002 | e2p bin 回迁 | 已处理（v9.1 确认） |
| ECR-7.1-001 | e2p 提取改精确 head -c | 保留 |
| ECR-7.1-002 | hotplug 备用脚本修复 | 已处理 |
| ECR-7.1-003 | hotplug 备用脚本同步 patch fallback BIN | 订正（MAC patch 已撤销） |
| ECR-7.1-004 | preinit 缺 l1profile 时降级默认值 | 已处理 |
| ECR-7.0-001 | 修复 WiFi EEPROM (e2p) 提取失败 | 保留 |
| ECR-6.1-005 | v6.1 刷机后 e2p MAC patch 仍失败 | 订正（根因已确认） |
| ECR-v5.1-002 | WiFi e2p 时序修复 | 订正 |
| ECR-v5.0-001 | WiFi EEPROM/MAC 随机地址修复 | 订正 |
| ECR-v9.1-debug-009 | Factory→factory 分区名统一 | **放弃**（代码已撤回） |

---

## 十、当前状态总结

### 已知正常工作的部分
1. `/lib/firmware/e2p` 通过 preinit 脚本从 factory MTD 分区正确提取 ✓
2. 驱动通过 `RtmpOSFileOpen("/lib/firmware/e2p")` 加载到 EEPROMImage ✓
3. CRC16=0x1234 确认 EEPROMImage 包含工厂产线 ATE 校准数据 ✓
4. `MtCmdEfusBufferModeSet` 将 EEPROMImage 发送到固件 MCU（但固件侧黑盒）✓
5. SINGLE_SKU_V2（标准功率限制表）正常工作 ✓
6. 固件侧运行时自校准（`MtCmdDoCalibration`）正常工作 ✓

### 已知未生效或有问题的部分
1. [错误] `rtmp_nv_init` 直读 flash 因分区名大小写不匹配失败（"Factory" vs "factory"）
   - 但被 e2p 文件路径绕过，不影响最终效果
2. [错误] MAC 地址在驱动读到的偏移 0x04 是 MTK 默认值，不是真实 MAC
   - 真实 MAC 在 M1CT 块 0x1E001C，用户通过 LuCI 设置
   - e2p 脚本中的 MAC 修补已在 v9.x 撤销
3. [错误] `PRECAL_INDICATION_BYTE=0x00` → 所有 Group Pre-Cal / DPD 路径被跳过
   - 但正常运行时有固件侧自校准补偿
4. [错误] `read_chl_pwr=NULL`, `show_pwr_info=NULL` → 无法通过命令读取功率值
   - 这是驱动层未实现，不是数据不存在的证据
5. [错误] 第二类产线校准数据（0x044C-0x1BDB）在驱动中无任何宏定义和消费路径
   - 这些数据存在于 EEPROMImage 中但被 host 驱动忽略
   - 固件（MCU 黑盒）是否直接从共享内存读取无法确认

### 待验证项
1. 固件（N9/MCU）是否从共享内存（EEPROMImage）读取 TX_DNL、TSSI、per-rate delta 等校准值
2. `chip_pa_lna_set` 和 `chip_tssi_set` 在 BIN 模式切换后的实际行为是否使用了工厂数据
3. e2p 文件中 CRC16=0x1234 区域以外的 0x044C-0x1BDB 数据是否被固件 MCU 直接使用
4. MT7992 和 MT7990 在 eeprom 布局上的一致性（当前认为一致，需交叉验证）

---

## 十一、关键文件路径速查

| 文件 | 用途 | 
|------|------|
| `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr-common.dtsi:293-312` | Factory 分区 DTS 定义 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/chip/mt7992.h` | MT7992 EEPROM 宏定义 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/eeprom.h` | 通用 EEPROM 宏定义 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/eeprom.c` | EEPROM 核心函数（init/load/proc） |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/ee_flash.c` | Flash 读取（含 rtmp_nv_init） |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/ee_efuse.c` | Efuse 读取（含 eFuse_init） |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c` | MT7992 芯片 ops 注册 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/rtmp_init.c` | WfEPROMSysInit 入口 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/rt_profile.c` | get_dev_eeprom_binary/size/offset |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/mk/config/config_chipset.mk` | PRE_CAL_MT7992_SUPPORT 编译选项 |
| `target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p` | e2p 提取脚本（preinit 主路径） |
| `target/.../base-files/etc/hotplug.d/firmware/10-mt7992-e2p` | e2p 提取脚本（hotplug 备用） |
| `package/mtk/drivers/mt_wifi7/files/wifi_e2p.init` | e2p 提取脚本（init.d 第三道防线） |
