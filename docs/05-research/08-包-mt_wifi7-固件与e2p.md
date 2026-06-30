# MTK mt_wifi7 固件与EEPROM研究记录

> **研究目标**：整理 TL-7DR7230 v2（MT7988D + MT7992 + MT7975/MT7979）上 MTK 闭源 WiFi 相关的所有固件/BIN。目前缺少针对 `mt_wifi7` + `WARP` + `WOCPU` 的详细中文文档，固件问题通常表现为 MAC 地址异常、WOCPU 无法启动、射频异常、吞吐量低。
>
> **阅读前提**：本仓库使用 MTK 闭源 `mt_wifi7` 驱动（WEXT 栈），不是开源 `mt76` / `mac80211`。
>
> **单独编写本文的原因**：
> 1. **固件种类多**：一块主板同时涉及 `e2p`、`EEPROM fallback BIN`、`WOCPU0/1/2 firmware`，来源、格式、加载者都不一样。
> 2. **加载时机早**：很多固件在驱动 `probe` 阶段就通过 `request_firmware()` 请求，用户空间还没完全启动，失败后会静默 fallback，导致问题隐蔽。
> 3. **替换容易失败**：`linux-firmware` 里有 `mt7988_wo_*.bin`，名字像，但接口版本、tailer 格式、region 布局都不匹配，直接替换会导致 WED/WOCPU 初始化失败。
> 4. **缺乏官方文档**：MTK SDK 只提供源码和 BIN，没有面向维护者的加载流程说明，必须读代码才能理解。

> **版本：V2（2026-06-30 重组）** — 按仓库代码路径重新分块，合并 `tmp/ai-sessions/` 精读/深读笔记。上一版本：V1（原 03-14 旧编号文档）。
---

## 1. 固件全景图

| 固件 | 源码/来源 | 安装路径 | 加载者 | 作用 | 是否可替换 |
|------|----------|----------|--------|------|------------|
| `e2p` | 从 `factory` 分区提取（`0x1e001c` 偏移） | `/lib/firmware/e2p` | `mt_wifi7` (`request_firmware("e2p", ...)`) | EEPROM/校准数据、MAC 地址 | ❌ 必须从本机 factory 提取 |
| `MT7992_EEPROM.bin` | `package/mtk/drivers/mt_wifi7/src/bin/mt7992/rebb/` | `/lib/firmware/` | `mt_wifi7` fallback | EEPROM fallback | ❌ 只能用同版本 MTK SDK BIN |
| `MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin` | `package/mtk/drivers/mt_wifi7/src/bin/mt7992/rebb/` | `/lib/firmware/` | `mt_wifi7` fallback | 指定 SKU 的 fallback EEPROM | ❌ 同上 |
| `7988_WOCPU0_RAM_CODE_release.bin` | `package/mtk/drivers/warp/src/bin/` | `/lib/firmware/` | `WARP` (`warp_fwdl.c`) | WOCPU0 固件 | ❌ 只能用 `warp/src/bin/` 版本 |
| `7988_WOCPU1_RAM_CODE_release.bin` | `package/mtk/drivers/warp/src/bin/` | `/lib/firmware/` | `WARP` (`warp_fwdl.c`) | WOCPU1 固件 | ❌ 同上 |
| `7988_WOCPU2_RAM_CODE_release.bin` | `package/mtk/drivers/warp/src/bin/` | `/lib/firmware/` | `WARP` (`warp_fwdl.c`) | WOCPU2 固件 | ❌ 同上 |

> 上表所有"是否可替换"答案都是 **否**，不是说文件永远不能更新，而是**不能跨来源/跨版本随意替换**。更新必须来自同一 MTK SDK/同一闭源驱动版本。

---

## 2. e2p / EEPROM 固件

### 2.1 e2p 的重要性

`mt_wifi7` 在 `probe` 时会执行：

```c
request_firmware("e2p", ...);
```

> ⚠️ **要点**：正常流程是驱动直接从 `/lib/firmware/e2p` 加载本机 factory 提取的 EEPROM。后续所有"fallback BIN + patch MAC"的逻辑都是**不得已的 workaround**，不是 MTK 设计的正常路径。
>
> 保留这个 workaround 是因为早期调试中驱动对从 factory 提取的 e2p 校验不稳定，会报 `The EEPROM in Flash is wrong, use default` 并 fallback 到默认 BIN；为了避免 fallback 时 MAC 出错，三级提取脚本会同时 patch 这些 fallback BIN。

如果 `/lib/firmware/e2p` 不存在或驱动拒绝，会 fallback 到默认 BIN，后果：

- MAC 地址变成 MTK 默认值或随机地址。
- TX power table、校准数据、国家码可能错误。
- SKU 决策虽然已被硬编码为 BE7200，但射频校准仍依赖 e2p。
- 后续 WHNAT/HNAT 数据路径的 WiFi 元数据（`wcid`/`bssid`）仍需要正确的 e2p 内容。

### 2.2 e2p 提取流程：三级提取链

**目标**：把 TP-Link factory 分区中真实 MAC patch 进 EEPROM，最终落到 `/lib/firmware/e2p`，让 `mt_wifi7` 走 `fgBinMode=TRUE` 的正常路径。

| 级别 | 文件 | 执行时机 | 输出 |
|------|------|---------|------|
| L1 | `target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p` | preinit_main hook（编号 85，早于 procd） | `/lib/firmware/e2p` 首次写入磁盘 |
| L2 | `target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p` | 内核 `request_firmware("e2p")` 触发 uevent | 兜底再写一次 |
| L3 | `package/mtk/drivers/mt_wifi7/files/wifi_e2p.init` | procd boot / `wifi` 命令 | userspace 触发再 patch |

**字节布局**：

- 源数据：`mtd` 中的 factory 分区，前 `0x15c800` 字节（1 427 456 bytes）= EEPROM 全镜像。
- 真实 MAC 在 factory 偏移 `0x1e001c`（6 字节，TP-Link 自家约定，**不在** EEPROM 默认 MAC 位置 `0x04`）。
- 写入 e2p 的位置：
  - `0x04`：Band0 MAC（2.4G / 主 MAC）= 真实 MAC
  - `0x0a`：Band1 MAC（5G）= `macaddr_add(real_mac, +1)`
- e2p 精确大小：`INDEX0_EEPROM_size=0x15c800`（1427456 字节）。多一字节或少一字节都可能导致驱动拒绝并 fallback。

**MAC patch 实现路径**：`mtd_get_mac_binary factory 0x1e001c` 读出后，三级脚本各自再以 `dd if=… of=/lib/firmware/e2p bs=1 seek=4/10 conv=notrunc` patch 进去。

### 2.3 正常路径 vs fallback BIN 路径

#### 正常路径（推荐）

```
factory 分区前 0x15c800 字节
        ↓
/lib/firmware/e2p
        ↓
mt_wifi7 驱动 probe：request_firmware("e2p") → 直接加载
```

`mt7992_get_default_bin_image_file(..., fgBinMode=TRUE)` 会优先返回 `/lib/firmware/e2p`：

```c
if (fgBinMode) {
    if (get_dev_eeprom_binary(ad) ...)
        ret = snprintf(path, 100, "/lib/firmware/%s", get_dev_eeprom_binary(ad));
    else
        ret = snprintf(path, 100, "%s", "/lib/firmware/e2p");
}
```

`get_dev_eeprom_binary()` 来自 `l1profile.dat` 的 `EEPROM_name`，默认就是 `e2p`。

#### fallback BIN 路径（workaround）

当 `fgBinMode=FALSE`（驱动判定 e2p 非法或没有 e2p）时，进入 SKU 选择 fallback BIN：

```c
sku = mt7992_get_sku_decision(ad);
switch (sku) {
    case MT7992_SKU_BE7200_MT7975_MT7979:
        path = "/lib/firmware/MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin";
        break;
    ...
    default:
        path = "/lib/firmware/MT7992_EEPROM.bin";
}
```

触发 fallback 的两种情况：

1. **`/lib/firmware/e2p` 不存在或大小不匹配**（`!= 0x15c800`）。
2. **驱动校验 e2p 失败**：日志出现 `The EEPROM in Flash is wrong, use default`，随后按 SKU 选择 BIN。

> ⚠️ **说明**：fallback BIN 是备用方案。正确做法应确保 `/lib/firmware/e2p` 存在且内容正确，让驱动走 `fgBinMode=TRUE` 的正常路径。patch fallback BIN 用于在驱动误判时仍保证 MAC 正确。

### 2.4 排查命令

```bash
ls -l /lib/firmware/e2p
hexdump -C /lib/firmware/e2p | head
cat /tmp/preinit-wifi-e2p.log
cat /tmp/mt7992-e2p-hotplug.log
dmesg | grep -i "e2p\|EEPROM\|sku"
```

---

## 3. EEPROM fallback BIN

### 3.1 MT7992 SKU 决策与 fallback 路径映射

文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/include/chip/mt7992.h`

```c
#define MT7992_SKU_INVALID              0x0
#define MT7992_SKU_BE7200_MT7975_MT7979 0x1
#define MT7992_SKU_BE6500_MT7978_MT7979 0x2
#define MT7992_SKU_BE7200_MT7976G_MT7977 0x4
#define MT7992_SKU_BE7200_MT7975_MT7977 0x5
#define MT7992_SKU_BE5040_MT7976C       0x6
#define MT7992_SKU_BE5040_MT7976DA      0x8
```

`mt7992.c` 中的 SKU → fallback 路径映射：

| SKU 值 | SKU 名称 | ADIE 组合 | 市场速率 | fallback BIN 路径 |
|--------|---------|-----------|----------|-------------------|
| `0x1` | `MT7992_SKU_BE7200_MT7975_MT7979` | 2.4G MT7975 + 5G MT7979 | BE7200 | `/lib/firmware/MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin` |
| `0x2` | `MT7992_SKU_BE6500_MT7978_MT7979` | 2.4G MT7978 + 5G MT7979 | BE6500 | `/lib/firmware/MT7992_MT7978_MT7979_EEPROM_BE6500_iPAiLNA.bin` |
| `0x4` | `MT7992_SKU_BE7200_MT7976G_MT7977` | 2.4G MT7976G + 5G MT7977 | BE7200 | `/lib/firmware/MT7992_MT7976_MT7977_EEPROM_BE7200_ePAeLNA_midFEM.bin` |
| `0x5` | `MT7992_SKU_BE7200_MT7975_MT7977` | 2.4G MT7975 + 5G MT7977 | BE7200 | `/lib/firmware/MT7992_MT7975_MT7977_EEPROM_BE7200_2i5e_sky_nonlinear.bin` |
| `0x6` | `MT7992_SKU_BE5040_MT7976C` | 单 ADIE MT7976C | BE5040 | `/lib/firmware/MT7991_MT7976_EEPROM_BE5040_iPAiLNA.bin` |
| `0x8` | `MT7992_SKU_BE5040_MT7976DA` | 单 ADIE MT7976DA | BE5040 | `/lib/firmware/MT7991_MT7976_EEPROM_BE5040_ePAeLNA.bin` |
| `0x0` | `MT7992_SKU_INVALID` | — | — | `/lib/firmware/MT7992_EEPROM.bin`（默认 fallback） |

### 3.2 TL-7DR7230 v2 硬编码

正常决策逻辑是读 `CBTOP_GPIO_ADIE_STRAP_ADDR`（`0x700056F0`）寄存器的 ADIE strap 来识别 ADIE 组合，但 TL-7DR7230 v2 上 strap 早期读值不稳定（会短暂返回 `MT7992_ADIE_78_79` = BE6500），导致射频配置错误。因此做了硬编码：

文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c:820`

```c
static UINT32 mt7992_get_sku_decision(RTMP_ADAPTER *ad)
{
    UINT32 sku_type = MT7992_SKU_BE7200_MT7975_MT7979;

    /*
     * TP-Link TL-7DR7230 v2 hardware:
     *   - 2.4G RF: MT7975N (4T4R, built-in FEM)
     *   - 5G RF: MT7979N (4T5R, built-in FEM)
     *   - Wireless rate: 1376 + 5765 = ~7200 Mbps (BE7200)
     *
     * The original strap register reading is unstable and sometimes
     * returns MT7992_ADIE_78_79 (BE6500) during early init, causing
     * wrong RF configuration (TX power table, antenna mapping, etc).
     * Force BE7200 to ensure correct SKU for this device.
     */
    MTWF_PRINT("\033[1;33mSKU: #%d.MT7992-BE7200-7975-7979 (forced for TL-7DR7230)\033[0m\n",
        sku_type);
    return sku_type;
}
```

**硬编码原因**：
- 硬件固定为 MT7975 + MT7979 = BE7200。
- strap 早期误判会走 BE6500 路径，导致 2.4G 射频配置、天线映射、DFS 路径选错。
- 硬编码是稳妥的 workaround，代价是失去自动识别其他 MT7992 硬件变体的能力。

### 3.3 fallback EEPROM BIN 的 patch 细节（workaround）

> ⚠️ 这一节描述的是**不得已的 patch 逻辑**。如果你能让驱动稳定接受 `/lib/firmware/e2p`，这些 patch 理论上可以去掉。

因为 TL-7DR7230 v2 硬编码为 `MT7992_SKU_BE7200_MT7975_MT7979`，正常运行时主要使用第一个 BIN。但驱动在 PreCal 和其他路径下可能直接请求 `MT7992_EEPROM.bin`，所以三级提取会同时 patch 以下三个 BIN：

```
MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin  ← 主用（SKU 硬编码命中）
MT7992_EEPROM.bin                                ← PreCal / 通用兜底 / 未知 SKU
MT7992_MT7978_MT7979_EEPROM_BE6500_iPAiLNA.bin  ← strap 早期误判窗口兜底
```

只 patch 这三个的原因：前两个覆盖实际命中路径和通用兜底；第三个用于早期 strap 读取不稳定、可能短暂误判为 BE6500 时，避免该路径 MAC 出错。

patch 位置：

| 字段 | EEPROM 偏移 | 长度 | 说明 |
|------|------------|------|------|
| Band0 MAC | `0x04` | 6 字节 | 2.4G / 主 MAC，写入真实 MAC |
| Band1 MAC | `0x0a` | 6 字节 | 5G MAC = Band0 MAC + 1 |

TP-Link TL-7DR 系列把真实 MAC 存在 factory 偏移 `0x1e001c`，脚本用 `mtd_get_mac_binary factory 0x1e001c` 读出后写入上述位置。

未 patch 的默认 BIN 中 MAC 示例（`MT7992_EEPROM.bin`）：

```
offset 0x04: 00:0c:43:26:60:10
offset 0x0a: 02:0c:43:26:60:10
```

如果不 patch，一旦 fallback，就会出现 MTK 默认 MAC（`00:0c:43:26:60:10` 是典型 MTK QA MAC），导致 MAC 冲突。

### 3.4 EEPROM BIN 文件名解码

以 `MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin` 为例：

| 字段 | 含义 |
|------|------|
| `MT7992` / `MT7991` | 主 Wi-Fi SoC 型号（MT7991 用于 BE5040 单 ADIE 平台） |
| `MT7975/MT7976/MT7977/MT7978/MT7979` | 外挂 ADIE/RF 前端芯片型号 |
| `BE7200/BE6500/BE5040/BE6800/BE3600` | 市场命名，近似总无线速率等级 |
| `iPA` / `ePA` | internal Power Amplifier / external Power Amplifier |
| `iLNA` / `eLNA` | internal Low Noise Amplifier / external Low Noise Amplifier |
| `FEM` / `midFEM` | 是否使用前端模块，midFEM 表示中档 FEM |
| `2i5e` / `2i5i` / `2i6i` / `5i6i` | 频段+FEM 组合简写：`2`=2.4G、`5`=5G；`i`=internal、`e`=external |
| `sky` | Skyworks FEM 供应商 |
| `nonlinear` | 非线性 PA 校准/功率表配置 |
| `SDB` | Single Data Band / 单频 DBDC 变体 |

**TL-7DR7230 v2 对应**：`iPA+iLNA`，无 FEM 段，即"SDB 三组合"。

### 3.5 关键 EEPROM 偏移

来自 `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/chip/mt7992.h`：

```c
#define EEPROM_BAND0_MAC0   0x04   /* 2.4G */
#define EEPROM_BAND0_MAC1   0x06
#define EEPROM_BAND0_MAC2   0x08

#define EEPROM_BAND1_MAC0   0x0A   /* 5G */
#define EEPROM_BAND1_MAC1   0x0C
#define EEPROM_BAND1_MAC2   0x0E

#define EEPROM_BAND2_MAC0   0x2C0  /* 6G */
#define EEPROM_BAND2_MAC1   0x2C2
#define EEPROM_BAND2_MAC2   0x2C4

#define EEPROM_ANTENNA_CFG_OFFSET   0x190  /* BAND_SELECT / TX / RX / STREAM */
#define EEPROM_ANTENNA_CFG_OFFSET_1 0x191
#define EEPROM_ANTENNA_CFG_OFFSET_2 0x192
#define EEPROM_ANTENNA_CFG_OFFSET_3 0x193
#define EEPROM_ANTENNA_CFG_OFFSET_4 0x194
#define EEPROM_ANTENNA_CFG_OFFSET_5 0x195

#define TSSI_CAL_2G_EEPROM_OFST  0x308
#define TSSI_CAL_5G_EEPROM_OFST  0x380
#define TX_DNL_CAL_EEPROM_OFST   0xAFC
#define RX_GAIN_CAL_EEPROM_OFST  0x1830

#define COUNTRY_CODE_BYTE0_EEPROME_OFFSET   0x5C
#define COUNTRY_CODE_BYTE1_EEPROME_OFFSET   0x5D
#define COUNTRY_REGION_2G_EEPROME_OFFSET    0x5E
#define COUNTRY_REGION_5G_EEPROME_OFFSET    0x5F

#define RF_LOCKDOWN_EEPROME_OFFSET          0x5B
#define RF_LOCKDOWN_EEPROME_MASK            BIT(7)      /* bit7: RF lockdown 使能 */
#define RF_LOCKDOWN_EEPROME_SKU_TBL_OFFSET  0x5B
#define RF_LOCKDOWN_EEPROME_SKU_TBL_MASK    BITS(0,6)   /* bits0-6: SKU table index */
```

**关键要点**：

| 偏移 | 名称 | 长度 | 用途 |
|------|------|------|------|
| `0x04` | `EEPROM_BAND0_MAC0..2` | 6 | 2.4G MAC（也是主 MAC） |
| `0x0A` | `EEPROM_BAND1_MAC0..2` | 6 | 5G MAC（= 2.4G MAC + 1） |
| `0x2C0` | `EEPROM_BAND2_MAC0..2` | 6 | 6G MAC（MT7992 6G 路径，TL-7DR7230 v2 不使用） |
| `0x5B` | `RF_LOCKDOWN` | 1 | bit7 = lockdown 使能；bits[6:0] = SKU table index |
| `0x5C` | `COUNTRY_CODE_BYTE0` | 1 | 国家码字节 0 |
| `0x5D` | `COUNTRY_CODE_BYTE1` | 1 | 国家码字节 1 |
| `0x5E` | `COUNTRY_REGION_2G` | 1 | 2G region |
| `0x5F` | `COUNTRY_REGION_5G` | 1 | 5G region |
| `0x190..0x195` | `EEPROM_ANTENNA_CFG_OFFSET[_1.._5]` | 6 | BAND_SELECT / TX / RX / STREAM |
| `0x308` | `TSSI_CAL_2G` | — | 2G TSSI 校准 |
| `0x380` | `TSSI_CAL_5G` | — | 5G TSSI 校准 |
| `0xAFC` | `TX_DNL_CAL` | — | TX DNL 校准 |
| `0x1830` | `RX_GAIN_CAL` | — | RX gain 校准 |

**注意事项**：
- e2p patch 脚本只动 `0x04` / `0x0a`，其它字段保持 factory 原值。
- 如果用户自定义国家码，要 patch `0x5C/0x5D/0x5E/0x5F`；本仓未做。
- `0x5B` bit7 = 0（未锁定）才会让 SKU 走 `mt7992_get_sku_decision()`；若 factory 出厂将 bit7 置 1，会强制走 `0x5B[6:0]` 表索引，绕过 SKU 决策。

### 3.6 MT7992 芯片组合背景

> 本节从 SoC（MT7988D）转到 WiFi 芯片侧。MT7988D 仅负责 CPU/以太网，WiFi 射频能力、EEPROM 选择、Tx power table、天线映射由 **MT7992 + ADIE（MT7975/MT7976/MT7977/MT7978/MT7979）** 组合决定。

| 芯片 | 角色 | 说明 |
|------|------|------|
| **MT7992** | 主 Wi-Fi 7 SoC（MAC/BB/PCIe） | 负责协议栈、调度、WPDMA、WED 交互、EEPROM 加载 |
| **MT7975 / MT7978 / MT7976** | 2.4 GHz ADIE（射频前端） | 决定 2.4G 通道、FEM 类型、PA/LNA |
| **MT7977 / MT7979** | 5 GHz ADIE（射频前端） | 决定 5G 通道、FEM 类型、PA/LNA |
| **MT7976C / MT7976DA** | 单 ADIE SKU | 用于 BE5040 单频/单 ADIE 平台 |

TL-7DR7230 v2 的硬件组合：
- 2.4G RF：`MT7975N`（4T4R，built-in FEM）
- 5G RF：`MT7979N`（4T5R，built-in FEM）
- 无线速率：1376 + 5765 ≈ 7200 Mbps → 市场命名 **BE7200**

### 3.7 ADIE eFuse 与 iCal merge

每种 SKU 都有对应的 `adie_def_xxxx[]` 数组，定义了 ADIE eFuse 中需要 merge 到 EEPROM 的偏移。`is_cal_free_ic()` 根据 SKU 选择对应的定义，再调用 `is_cal_free_ic_check()` 检查 eFuse 中对应偏移是否有效。如果无效会打印：

```
\x1b[41m SKU:BE7200, ADIE:MT7975, iCal merge dismissed! \x1b[m
```

这说明该 ADIE 的 eFuse 校准数据不可用，驱动会退回到 EEPROM 中的校准表。

### 3.8 Tx power / Single SKU

`package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/mt7992/mt7992-sku.dat` 是 **Single SKU Max Power Table**，按信道列出各速率的最大发射功率（单位 dBm）及空间流补偿。

SKU 决策错误会直接影响读取哪一张 power table，表现为：
- 发射功率异常（过高或过低）。
- 某些信道不可用或 DFS 行为异常。
- 天线映射错误，导致 MIMO 速率下降。

---

## 4. WOCPU 固件

### 4.1 WOCPU 概述

MT7988 上 WED（WiFi Ethernet Dispatch）和 RX 卸载由 **WOCPU**（WiFi Offload CPU）执行。WOCPU 是芯片内部的微核，需要单独固件。

WARP 驱动（`kmod-warp`）负责：
1. 初始化 WED 硬件。
2. 把 WOCPU 固件加载到预留内存（EMI/ILM/DLM）。
3. 释放 WOCPU reset，等待其 ready。
4. 与 `mt_wifi7` 的 WHNAT 插件协同完成数据路径卸载。

### 4.2 固件来源

```
package/mtk/drivers/warp/src/bin/
├── 7988_WOCPU0_RAM_CODE_release.bin
├── 7988_WOCPU1_RAM_CODE_release.bin
└── 7988_WOCPU2_RAM_CODE_release.bin
```

`package/mtk/drivers/warp/src/Makefile`：

```makefile
ifeq ($(CONFIG_WARP_CHIPSET), mt7988)
    ...
endif
```

安装阶段：

```makefile
cp $(PKG_BUILD_DIR)/bin/*WOCPU*_RAM_CODE_release.bin $(1)/lib/firmware/;
```

### 4.3 运行时请求的文件名

`package/mtk/drivers/warp/src/mcu/warp_fwdl.c` 中：

```c
print_ret = snprintf(chip_name, strlen(WARP_CHIP_SET)+1, "%s", WARP_CHIP_SET);
// WARP_CHIP_SET = "mt7988"

if (warp->wed.ver == 2 && warp->wed.sub_ver == 0) {
    snprintf(bin_name, sizeof(bin_name),
        "%s_WOCPU%d_RAM_CODE_release.bin", chip_name, warp->idx);
    // -> mt7988_WOCPU0_RAM_CODE_release.bin
} else {
    // 去掉 chip_name 前两位 -> "7988"
    memcpy(bin_name, &chip_name[2], strlen(WARP_CHIP_SET)-2);
    snprintf(&bin_name[(strlen(WARP_CHIP_SET)-2)], ...,
        "_WOCPU%d_RAM_CODE_release.bin", warp->idx);
    // -> 7988_WOCPU0_RAM_CODE_release.bin
}
```

MT7988 实际请求（V3 路径）：

```
/lib/firmware/7988_WOCPU0_RAM_CODE_release.bin
/lib/firmware/7988_WOCPU1_RAM_CODE_release.bin
/lib/firmware/7988_WOCPU2_RAM_CODE_release.bin
```

> 注意：build 时 `tools/bin2h.c` 会把这些 BIN 转成 `WO0_firmware.h`、`WO1_firmware.h`、`WO2_firmware.h` 内嵌到 `warp.ko` 中。如果 `CONFIG_WARP_WO_EMBEDDED_LOAD` 启用且 `/lib/firmware/` 下文件缺失，会 fallback 到内嵌版本。

### 4.4 加载流程

`warp_fwdl.c` 中 `warp_fwdl_mcu_mode()`：

1. **请求固件**：
   ```c
   request_firmware_direct(&fw_entry, bin_name, &pdev->dev);
   ```
   如果失败且启用 `CONFIG_WARP_WO_EMBEDDED_LOAD`，则使用 `warp_get_wo_bin_ptr()` 内嵌数组。

2. **分配内存**：
   ```c
   ctrl->bin_ptr = kmalloc(ctrl->bin_size, GFP_KERNEL);
   memcpy(ctrl->bin_ptr, fw_entry->data, ctrl->bin_size);
   release_firmware(fw_entry);
   ```

3. **解析 common tailer**（固件尾部最后一段）：
   ```c
   img_ptr = img_ptr_tail - FW_V3_COMMON_TAILER_SIZE;
   img_get_8bit(&fw_info->chip_id, &img_ptr, ...);
   img_get_8bit(&fw_info->eco_ver, &img_ptr, ...);
   img_get_8bit(&fw_info->num_of_region, &img_ptr, ...);
   img_get_8bit(&fw_info->format_ver, &img_ptr, ...);
   img_get_8bit(&fw_info->format_flag, &img_ptr, ...);
   img_get_8bit(fw_info->ram_ver, &img_ptr, ...);
   img_get_8bit(fw_info->ram_built_date, &img_ptr, ...);
   img_get_32bit(&fw_info->crc, &img_ptr, 1);
   ```
   打印示例：
   ```
   ########## WO Firmware ##########
   Chip ID: 0x7988
   ECO version: 0
   Version: 20240613
   Build date: Jun 13 2024
   Total region: 3
   #################################
   ```

4. **解析并加载每个 region**：
   ```c
   img_get_32bit(&decomp_crc, &img_ptr, 1);
   img_get_32bit(&decomp_len, &img_ptr, 1);
   img_get_32bit(&decomp_block_size, &img_ptr, 1);
   img_get_32bit(&dl_addr, &img_ptr, 1);
   img_get_32bit(&dl_len, &img_ptr, 1);
   img_get_8bit(&dl_feature_set, &img_ptr, 1);
   ```
   根据 `dl_addr` 找到 `fwdl_region`（EMI/ILM/DLM），把 `ctrl->bin_ptr + offset` 复制到 `region->base_addr`。

5. **写启动地址并释放 reset**：
   ```c
   warp_fwdl_write_start_address(ctrl, ctrl->region[0].base_addr_pa, wed_idx);
   warp_fwdl_reset(ctrl, 1, wed_idx);
   ```

6. **等待 WOCPU ready**：
   ```c
   do {
       warp_dummy_cr_get(wed, WED_DUMMY_CR_FWDL, &v);
   } while (v != 0 && !time_after(jiffies, timeout));
   ```
   成功日志：
   ```
   wocpu is ready
   ```
   失败日志：
   ```
   WO FW DL failed!
   ```

### 4.5 固件格式关键字段（V3 tailer）

`warp_fwdl.h` 中定义：

```c
#define FW_V3_COMMON_TAILER_SIZE 36
#define FW_V3_REGION_TAILER_SIZE 40
```

WARP 驱动加载 `7988_WOCPU{0,1,2}_RAM_CODE_release.bin` 时，从 **文件末尾倒着** 解析。

**Common tailer**（固件尾部最后 36 字节）：

| 偏移 | 长度 | 字段 | 含义 |
|------|------|------|------|
| 0 | 1 | `chip_id` | 芯片 ID（release bin 中实际为 `0x00`，驱动不校验此字段） |
| 1 | 1 | `eco_ver` | ECO 版本 |
| 2 | 1 | `num_of_region` | region 数量（本仓为 2） |
| 3 | 1 | `format_ver` | 格式版本（V3） |
| 4 | 1 | `format_flag` | 格式标志 |
| 5 | 2 | — | reserved |
| 7 | 10 | `ram_ver` | 固件版本字符串 |
| 17 | 15 | `ram_built_date` | 编译日期字符串（如 `20240523183007`） |
| 32 | 4 | `crc` | CRC32 校验 |

**Region tailer**（每个 region 40 字节，紧贴在 common tailer 前；多个 region 时按顺序排列）：

| 长度 | 字段 | 含义 |
|------|------|------|
| 4 | `decomp_crc` | 解压后 CRC |
| 4 | `decomp_len` | 解压后长度 |
| 4 | `decomp_block_size` | 解压块大小 |
| 4 | — | reserved |
| 4 | `dl_addr` | 目标加载物理地址（决定走 ILM/DLM/EMI 哪个 region） |
| 4 | `dl_len` | 下载长度 |
| 4 | `feature_set` | 特性标志（实际只用低 1 字节） |
| 12 | — | reserved |

**V2 vs V3 区别**：V2 没有 `format_ver` / `format_flag` 字段，region tailer 也不含 `decomp_*` 三元组；V3 走的是"先按 dl_addr 路由 region 到 ILM/EMI，再做 CRC 校验"流程，V2 则是单一 blob 直接 memcpy。驱动通过 `warp->wed.ver / sub_ver` 在两条路径间分流（也决定文件名是 `mt7988_` 还是 `7988_` 开头）。

### 4.6 本仓库实际 WOCPU 固件解析结果

用 `tools/parse_mtk_wocpu_fw.py` 解析 `package/mtk/drivers/warp/src/bin/` 下的 BIN：

| 文件 | 大小 (bytes) | `ram_built_date` | region 0 `dl_addr` / `dl_len` | region 1 `dl_addr` / `dl_len` |
|------|-------------|------------------|-------------------------------|-------------------------------|
| `7988_WOCPU0_RAM_CODE_release.bin` | 108 952 | `20240523183007` | `0x151e0000` / 21 792 | `0x4f600000` / 87 008 |
| `7988_WOCPU1_RAM_CODE_release.bin` | 109 144 | `20240523183055` | `0x152e0000` / 20 704 | `0x4f640000` / 88 288 |
| `7988_WOCPU2_RAM_CODE_release.bin` | 109 144 | `20240523183142` | `0x153e0000` / 20 704 | `0x4f680000` / 88 288 |

**关键事实**：

- `chip_id` 在 release bin 中是 `0x00`，不是 `0x7988`。WARP 驱动并不校验它，而是靠 `WARP_CHIP_SET="mt7988"` 决定文件名。
- `region 0` 的目标地址 `0x151e0000` / `0x152e0000` / `0x153e0000` 对应 DT 中的 `wo_ilm0/1/2`（32 KiB 各）。
- `region 1` 的目标地址 `0x4f600000` / `0x4f640000` / `0x4f680000` 对应 DT 中的 `wo_emi0/1/2`（256 KiB 各）。
- 三个 WOCPU 的编译时间接近（同一批次，相差 < 90s），**必须成套使用**：单换其中一个会出现 inter-WOCPU 通信失败。

### 4.7 Device Tree 预留内存

`package/mtk/drivers/warp/src/regs/reg_v3/warp_mt7988.c` 使用的 compatible：

```c
#define WOCPU0_EMI_DEV_NODE "mediatek,wocpu0_emi"
#define WOCPU1_EMI_DEV_NODE "mediatek,wocpu1_emi"
#define WOCPU2_EMI_DEV_NODE "mediatek,wocpu2_emi"
#define WOCPU0_ILM_DEV_NODE "mediatek,wocpu0_ilm"
#define WOCPU1_ILM_DEV_NODE "mediatek,wocpu1_ilm"
#define WOCPU2_ILM_DEV_NODE "mediatek,wocpu2_ilm"
#define WOCPU_DLM_DEV_NODE  "mediatek,wocpu_dlm"
```

`target/linux/mediatek/files-6.6/arch/arm64/boot/dts/mediatek/mt7988a.dtsi` 中的实际节点：

```dts
wo_emi0: wo-emi@4f600000 { reg = <0 0x4f600000 0 0x40000>; no-map; };
wo_emi1: wo-emi@4f640000 { reg = <0 0x4f640000 0 0x40000>; no-map; };
wo_emi2: wo-emi@4f680000 { reg = <0 0x4f680000 0 0x40000>; no-map; };

wo_ilm0: syscon@151e0000 { reg = <0 0x151e0000 0 0x8000>; };
wo_ilm1: syscon@152e0000 { reg = <0 0x152e0000 0 0x8000>; };
wo_ilm2: syscon@153e0000 { reg = <0 0x153e0000 0 0x8000>; };

wo_dlm0: syscon@151e8000 { reg = <0 0x151e8000 0 0x2000>; };
wo_dlm1: syscon@152e8000 { reg = <0 0x152e8000 0 0x2000>; };
wo_dlm2: syscon@153e8000 { reg = <0 0x153e8000 0 0x2000>; };

wo_cpuboot0: syscon@15194000 { reg = <0 0x15194000 0 0x1000>; };
wo_cpuboot1: syscon@15294000 { reg = <0 0x15294000 0 0x1000>; };
wo_cpuboot2: syscon@15394000 { reg = <0 0x15394000 0 0x1000>; };
```

reset 地址：

```c
#define WOCPU0_MCUSYS_RESET_ADDR 0x15194050
#define WOCPU1_MCUSYS_RESET_ADDR 0x15294050
```

WARP probe 时会通过 `of_find_compatible_node()` 找到这些节点，ioremap 后作为 `fwdl_region` 使用。如果 DTS 里没有正确预留这些内存，WOCPU 固件无法加载。

### 4.8 不使用 linux-firmware 的 `mt7988_wo_*.bin` 的原因

> **修正说明**：经过实际解析，`linux-firmware` 的 `mt7988_wo_*.bin` 尾部**也有相同的 V3 tailer**，但它是为开源 `mt76` / `mtk_wed` 驱动编译的 WO 固件，与闭源 `WARP` + `mt_wifi7` WHNAT 插件并不等价。

`linux-firmware` 与本仓库固件对比：

| 对比项 | 本仓库 MTK 闭源 WARP 固件 | `linux-firmware` mt7988-wo-firmware |
|--------|--------------------------|-------------------------------------|
| 文件名 | `7988_WOCPU{0,1,2}_RAM_CODE_release.bin` | `mediatek/mt7988/mt7988_wo_{0,1}.bin` |
| 文件数量 | 3 个（WOCPU0/1/2） | 2 个（wo_0/wo_1） |
| `ram_built_date` | `20240523183xxx` | `20230218204xxx` |
| region 0 dl_len | 20704 / 21792 | 19456 / 20544 |
| region 1 dl_len | 88288 / 87008 | 88144 / 87120 |
| 目标地址 | 相同（`0x151e/152e/153e0000`、`0x4f60/4f64/4f680000`） | 相同 |
| 驱动对象 | 闭源 `kmod-warp` + `mt_wifi7` WHNAT 插件 | 开源 `mt76` / `mtk_wed` |

风险：

1. **文件名/路径不匹配**：WARP 请求 `/lib/firmware/7988_WOCPU*_RAM_CODE_release.bin`，`linux-firmware` 安装到 `/lib/firmware/mediatek/mt7988/mt7988_wo_*.bin`，不复制/重命名根本找不到。
2. **缺少 WOCPU2**：闭源 `mt_wifi7` 在 MT7988 DBDC 场景下需要 3 个 WOCPU，而 `linux-firmware` 只有 2 个。
3. **版本更旧**：`2023-02-18` vs `2024-05-23`，WOCPU 与 WARP 的 event/msg 接口可能已经变化。
4. **WHNAT 接口不兼容**：即使 WOCPU 能启动，闭源 WHNAT 插件与 `mt76` 的 WED 初始化流程、ring/token 配置、中断约定不同，会导致吞吐异常或 panic。
5. **调试/恢复困难**：一旦 `wocpu is not ready` 或 WED 异常，问题表现为 WiFi 吞吐量下降、随机重启，定位到固件版本较困难。

结论：**不要尝试用 `linux-firmware` 的 `mt7988_wo_*.bin` 替换 MTK 闭源 WARP 固件**。

### 4.9 内嵌固件 fallback（bin2h）

`package/mtk/drivers/warp/src/Makefile`：

```makefile
all: build_tools
build_tools:
	gcc -g tools/bin2h.c -o tools/bin2h
	tools/bin2h
```

`tools/bin2h.c` 在编译阶段把 `bin/7988_WOCPU*.bin` 转成 C 数组 `WO0_FirmwareImage`、`WO1_FirmwareImage`、`WO2_FirmwareImage`，写入 `mcu/WO0_firmware.h`、`WO1_firmware.h`、`WO2_firmware.h`。

`warp_mt7988.c`：

```c
#ifdef CONFIG_WARP_WO_EMBEDDED_LOAD
u8 *warp_get_wo_bin_ptr(u8 wed_idx)
{
    if (wed_idx == WARP_WED1)
        return WO1_FirmwareImage;
    else if (wed_idx == WARP_WED2)
        return WO2_FirmwareImage;
    else
        return WO0_FirmwareImage;
}
#endif
```

`.config` 中的相关配置：

```
# CONFIG_WARP_WO_EMBEDDED_LOAD is not set
```

因此固件**不内嵌到 `mtk_warp.ko`**，运行时必须从 `/lib/firmware/` 加载。如果 `/lib/firmware/7988_WOCPU*.bin` 缺失，会打印：

```
fw not available(/lib/firmware/7988_WOCPU0_RAM_CODE_release.bin)!
```

如果未来启用 `CONFIG_WARP_WO_EMBEDDED_LOAD`，则 `bin2h` 会把固件打包进内核模块，文件系统缺失也能启动，但会增大 `mtk_warp.ko` 体积约 330 KB。

### 4.10 解析工具

`tools/parse_mtk_wocpu_fw.py` 用法：

```bash
python3 tools/parse_mtk_wocpu_fw.py
# 或指定文件
python3 tools/parse_mtk_wocpu_fw.py /lib/firmware/7988_WOCPU*.bin
python3 tools/parse_mtk_wocpu_fw.py build_dir/.../mediatek/mt7988/mt7988_wo_*.bin
```

输出示例：

```
=== package/mtk/drivers/warp/src/bin/7988_WOCPU0_RAM_CODE_release.bin (size=108952) ===
chip_id=0x0000 eco_ver=0 num_region=2 fmt_ver=2 fmt_flag=1
ram_ver='____000000' ram_built_date='20240523183007' crc=0x2972ed2b
  region 0: target=0x151e0000 dl_len=21792 feature_set=0x00000000 ...
  region 1: target=0x4f600000 dl_len=87008 feature_set=0x00000000 ...
```

### 4.11 如何安全地更新 WOCPU 固件

如果确实需要更新（例如 MTK SDK 发新版）：

1. **来源一致**：新 BIN 必须来自同一版本 `package/mtk/drivers/warp/src/bin/`，或同一 MTK SDK 的 WARP 包。
2. **保留旧 BIN**：替换前备份 `/lib/firmware/7988_WOCPU*.bin`。
3. **核对 tailer**：使用 `tools/parse_mtk_wocpu_fw.py` 确认：
   - `num_region=2`
   - region 0 目标为 `0x151e/152e/153e0000`
   - region 1 目标为 `0x4f60/4f64/4f680000`
   - 三个 BIN 的 `ram_built_date` 接近（相差 < 90s）
4. **更新后检查**：
   ```bash
   dmesg | grep -i "wocpu\|WO FW\|warp"
   ls -l /lib/firmware/7988_WOCPU*
   python3 tools/parse_mtk_wocpu_fw.py /lib/firmware/7988_WOCPU*.bin
   cat /proc/whnat_ctrl/whnat0/stat
   ```
5. **不要只替换一个 WOCPU**：WOCPU0/1/2 通常必须同时来自同一版本，否则消息格式不一致。
6. **不要跨驱动版本使用**：即使 tailer 能解析，固件与 WARP 驱动的 event/msg 接口可能已经变化。

---

## 5. e2p 加载时序与常见问题

### 5.1 启动加载顺序

启动时大致顺序：

1. **preinit**：`85_wifi_e2p` 提取 `e2p` 到 `/lib/firmware/e2p`，patch fallback BIN。
2. **内核加载模块**：
   - `mediatek_hnat`（HNAT）
   - `mtk_warp`（WARP，autoload 编号 60）→ 加载 `7988_WOCPU*.bin`
   - `mt_wifi`（autoload 编号 61）/ `mt_wifi7` → 请求 `e2p`，加载 fallback BIN
3. **WHNAT 插件**：把 `ra0`/`rai0` 注册到 HNAT。
4. **netifd / mtwifi-cfg**：根据 UCI 生成 `.dat`，up 接口。

如果 WARP 在 `mt_wifi7` 之前加载失败，`mt_wifi7` 的 WHNAT 插件调用 HNAT hook 时可能拿到 NULL 指针，导致 panic。因此包依赖和 autoload 顺序至关重要：

- `kmod-mediatek_hnat` 仅在 `FAST_NAT_SUPPORT` 与 `WHNAT_SUPPORT` 同时启用时才追加为 `mt_wifi7` 的 DEPENDS。
- `kmod-warp` 并不在 `mt_wifi7` 的 `DEPENDS` 中，而是靠 WARP 包自己的 `AUTOLOAD` 顺序（`mtk_warp`=60）在 `mt_wifi`（61）之前加载。
- 包依赖只能保证安装，运行时 `modprobe` 顺序仍由 autoload 编号和启动脚本决定。

### 5.2 失败模式表

| 现象 | 可能原因 | 第一道排查 |
|------|---------|-----------|
| `dmesg` 出现 `The EEPROM in Flash is wrong, use default` | e2p 大小 ≠ `0x15c800`、文件缺失、内容损坏 | `ls -l /lib/firmware/e2p`（应为 1427456）；`hexdump -C /lib/firmware/e2p \| head` |
| 驱动 probe 失败、`wifi` 无设备 | factory 分区读不出 | `cat /proc/mtd \| grep factory`；`hexdump -C -s 0x1e001c -n 6 /dev/mtdblockN` |
| MAC 显示 `00:0c:43:26:60:10` 或类似 MTK 默认值 | patch 脚本未执行 / fallback BIN 未 patch MAC | `cat /tmp/preinit-wifi-e2p.log`；`cat /tmp/mt7992-e2p-hotplug.log` |
| 2.4G/5G 任一频段缺失 | strap 早期误判 BE6500、走错 fallback | `dmesg \| grep -i "sku\|adie\|strap"`；确认硬编码是否生效 |
| `dmesg` 出现 `WO FW DL failed!` | WOCPU 固件加载失败（文件缺失 / size 错 / region tailer 解析错） | `ls -l /lib/firmware/7988_WOCPU*.bin`；预期 size = 108952 / 109144 / 109144 |
| WOCPU `wocpu is ready` 后 ping 不通 | WED region 地址与 DT `wo_ilm/wo_emi` 不一致 | 比对固件 region `dl_addr` 与 `mt7988a.dtsi` 中对应节点 |
| 三个 WOCPU bin 未成套 | 升级时只覆盖了部分 bin | 对比 `ram_built_date`，应相差 < 90s |
| 内核请求 `e2p` 但 hotplug 未触发 | `firmware_class.path` 配置 / busybox `udevd` 缺失 | `find /sys -name "loading" 2>/dev/null \| head`；查 hotplug 脚本 |

### 5.3 实机 WiFi 起不来时的 3 步排查

按"文件侧、驱动侧、DT 侧"逐级深入：

**第一步：e2p 文件本身**

```bash
ls -l /lib/firmware/e2p                    # 应为 1 427 456 字节
hexdump -C -s 4 -n 12 /lib/firmware/e2p    # 应输出真实 MAC（Band0 + Band1 = MAC+1）
```

若不对，看 `/tmp/preinit-wifi-e2p.log` 和 factory 分区是否能 `mtd_get_mac_binary factory 0x1e001c` 读出。

**第二步：WOCPU 三件套**

```bash
ls -l /lib/firmware/7988_WOCPU{0,1,2}_RAM_CODE_release.bin   # 应为 108952 / 109144 / 109144
dmesg | grep -E "wocpu is ready|WO FW DL failed"              # 应见三次 ready
```

若失败，确认编译时三个 bin 是否成套（`ram_built_date` 时差 < 90s）。

**第三步：fallback BIN 与 SKU 决策**

若 e2p 校验失败，`dmesg | grep -iE "sku|adie|strap"` 看落到哪个 fallback BIN；预期是 `MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin`，否则是 strap 早期误判触发 BE6500 路径，需要确认硬编码 SKU 是否生效。同时检查 `MT7992_EEPROM.bin`（PreCal 通用）是否也被 patch。

---

## 6. 检查清单与调试命令

### 6.1 确认所有固件存在

```bash
ls -l /lib/firmware/e2p
ls -l /lib/firmware/MT7992*.bin
ls -l /lib/firmware/7988_WOCPU*.bin
```

预期：
- `e2p` = 1 427 456 字节
- `7988_WOCPU0_RAM_CODE_release.bin` = 108 952 字节
- `7988_WOCPU1_RAM_CODE_release.bin` = 109 144 字节
- `7988_WOCPU2_RAM_CODE_release.bin` = 109 144 字节

### 6.2 查看 e2p 加载

```bash
dmesg | grep -i "e2p\|EEPROM\|sku\|MT7992"
cat /tmp/preinit-wifi-e2p.log
cat /tmp/mt7992-e2p-hotplug.log
```

### 6.3 查看 WOCPU 加载

```bash
dmesg | grep -iE "wocpu|WO FW|warp|wed"
```

成功日志示例（真实运行输出，chip_id 在 release bin 中为 0x00）：

```
warp_fwdl_mcu_mode(): mcu mode, need fwdl
loading 7988_WOCPU0_RAM_CODE_release.bin from /lib/firmware/!
########## WO Firmware ##########
Chip ID: 0x0000
ECO version:0
Version: ____000000
Build date: 20240523183007
Total region:2
#################################
wocpu is ready
```

失败日志示例：

```
fw not available(/lib/firmware/7988_WOCPU0_RAM_CODE_release.bin)!
WO FW DL failed!
wocpu is not ready
```

### 6.4 查看 WED/WHNAT 状态

```bash
cat /proc/whnat_ctrl/whnat0/stat
cat /proc/whnat_ctrl/whnat0/wed
echo 0 > /proc/whnat_ctrl/whnat0/wed
echo 1 > /proc/whnat_ctrl/whnat0/wed
```

### 6.5 查看 HNAT 绑定

```bash
cat /proc/mtkhnat/mib
cat /proc/mtkhnat/foe_dump
```

### 6.6 通用一键排查

```bash
dmesg | grep -iE "e2p|EEPROM|sku|wocpu|warp|fwdl"
ls -l /lib/firmware/{e2p,7988_WOCPU?_RAM_CODE_release.bin,MT7992*EEPROM*.bin}
cat /tmp/preinit-wifi-e2p.log /tmp/mt7992-e2p-hotplug.log 2>/dev/null
```

### 6.7 芯片组合排查要点

1. 开机时先看 dmesg 中的 SKU 打印：
   ```
   SKU: #1.MT7992-BE7200-7975-7979 (forced for TL-7DR7230)
   ```
2. 确认 EEPROM BIN 存在：
   ```bash
   ls -l /lib/firmware/MT7992*.bin
   ```
3. 确认 e2p 被正确加载：
   ```bash
   dmesg | grep -i "EEPROM\|e2p\|sku"
   ```
4. 如果看到 `The EEPROM in Flash is wrong, use default`，说明驱动走了 fallback BIN 路径。
5. 如果硬编码 SKU 被意外还原为自动检测，SKU 可能在 BE6500 与 BE7200 之间切换，导致射频异常。

---

## 7. 待进一步研究

### 7.1 常见误区与事实

| 误区 | 事实 |
|------|------|
| `linux-firmware` 的 `mt7988_wo_*.bin` 可以直接用 | ❌ 文件名/路径不同、只有 2 个 BIN、版本更旧、为 `mt76`/`mtk_wed` 编译 |
| WOCPU 固件缺失也能工作 | ❌ WED/RX 卸载会失败，吞吐大幅下降 |
| e2p 可以用通用 MTK EEPROM | ❌ 必须用本机 factory 分区提取，包含本机校准和 MAC |
| fallback BIN 不需要 patch MAC | ❌ 三级提取都会 patch，否则 fallback 时 MAC 会错 |
| 固件版本越新越好 | ⚠️ 必须与 WARP 驱动版本匹配，否则 event/msg 接口不兼容 |
| `chip_id` 应该是 `0x7988` | ❌ release bin 中 `chip_id` 通常为 `0x00`，驱动靠文件名/DT 区分芯片 |

### 7.2 开放问题

1. **e2p 校验为何不稳定**：factory 分区提取出的 `0x15c800` 字节在某些条件下驱动校验失败，不稳定触发 fallback。需进一步研究 `ee_flash.c` / `eeprom.c` 中校验逻辑的触发条件。
2. **strap 早期误判的时序窗口**：`CBTOP_GPIO_ADIE_STRAP_ADDR`（`0x700056F0`）在什么时候读是准确的？是上电时序问题还是驱动读取时机问题？
3. **国家码 patch**：如果用户有自定义国家码需求，三级提取需要同时 patch `0x5C/0x5D/0x5E/0x5F`，目前未实现。
4. **`CONFIG_WARP_WO_EMBEDDED_LOAD` 可行性评估**：内嵌 WOCPU 固件可避免文件系统缺失问题，但会增大 `mtk_warp.ko` 约 330 KB，需评估利弊。
5. **WOCPU 版本与 WARP 驱动的精确兼容性矩阵**：WOCPU `ram_built_date` 与 WARP 驱动版本之间的兼容性边界目前仅靠"同一 SDK 版本"来保证，缺少精确记录。

### 7.3 相关信息源

- `docs/08-关键代码理解.md` 第 1 章（e2p）、第 6 章（MTK 闭源 WiFi7 栈）
- `docs/archive/MTK_Wifi7_Closed_Stack_Research.md`
- `tmp/ai-sessions/REREAD_03_wifi7_wed_wocpu_hnat_hook.md`：驱动侧 WOCPU 决策树 + e2p 三级提取时序
- `tmp/ai-sessions/MTK_CODE_REVIEW_20260622.md` 第 7.5 节（WED + WOCPU 路径分歧总览）
- `tools/parse_mtk_wocpu_fw.py`
- `package/mtk/drivers/warp/src/mcu/warp_fwdl.c`
- `package/mtk/drivers/warp/src/mcu/warp_fwdl.h`
- `package/mtk/drivers/warp/src/Makefile`
- `package/mtk/drivers/warp/src/tools/bin2h.c`
- `package/mtk/drivers/warp/src/regs/reg_v3/warp_mt7988.c`
- `target/linux/mediatek/files-6.6/arch/arm64/boot/dts/mediatek/mt7988a.dtsi`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/chip/mt7992.h`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/eeprom.c`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/ee_flash.c`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/ee_efuse.c`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/mt7992/mt7992-sku.dat`
- `package/mtk/drivers/mt_wifi7/files/wifi_e2p.init`
- `target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p`
- `target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p`
- `package/mtk/drivers/mt_wifi7/Makefile`

---

## 勘误记录

| 时间 | 位置 | 修正内容 | 原错误原因 |
|------|------|----------|------------|
| 2026-06-15 | 第 1 节全景图 | fallback EEPROM 来源路径从 `package/mtk/drivers/mt_wifi7/files/` 修正为 `package/mtk/drivers/mt_wifi7/src/bin/mt7992/rebb/` | 直接沿用了早期文档的源路径，未核对 `mt_wifi7/Makefile` 中 `$(PKG_BUILD_DIR)/bin/mt7992/rebb/` 的实际安装来源 |
| 2026-06-15 | 第 5 节加载顺序 | 修正 `mt_wifi7` Makefile `DEPENDS` 描述：真实依赖为 `blkid +MTK_WIFI7_CFG80211_SUPPORT:kmod-cfg80211 +kmod-mt_wifi_cmn`；`kmod-mediatek_hnat` 仅在 `FAST_NAT_SUPPORT` 与 `WHNAT_SUPPORT` 同时启用时追加；没有 `+kmod-warp` | 错误地把包依赖写成 `+kmod-mediatek_hnat +kmod-warp +kmod-mt_wifi_cmn`，与 `package/mtk/drivers/mt_wifi7/Makefile` 实际内容不符 |
| 2026-06-15 | 第 4.9 节 | WOCPU 固件源路径修正为 `bin/7988_WOCPU*.bin`，无 `mt7988/` 子目录 | 误加了不存在的 `mt7988/` 子目录，未核对 `package/mtk/drivers/warp/src/bin/` 实际文件布局 |
| 2026-06-30 | 全文 | 将 `06-WiFi-固件与e2p.md` 与 `REREAD_04` 合并为本文；新增 V2 vs V3 tailer 差异说明、失败模式表、3 步实机排查流程、本仓 WOCPU 实际字段值对照；SKU 决策内容整合到第 3 节 | 原有两篇文档互补但分散，合并便于统一维护 |
