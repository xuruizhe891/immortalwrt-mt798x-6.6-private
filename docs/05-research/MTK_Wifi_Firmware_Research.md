# MTK WiFi 固件研究记录（TL-7DR7230 v2 / MT7988 + MT7992）

> **研究目标**：把 TL-7DR7230 v2 上 MTK 闭源 WiFi 相关的所有固件/BIN 单独梳理清楚。市面上几乎找不到针对 `mt_wifi7` + `WARP` + `WOCPU` 的详细中文文档，而固件问题又最容易表现为“随机 MAC”“WOCPU 起不来”“射频异常”“吞吐低”。
>
> **阅读前提**：本仓库使用 MTK 闭源 `mt_wifi7` 驱动（WEXT 栈），不是开源 `mt76` / `mac80211`。

---

## 1. 为什么要单独写一份固件文档

1. **固件种类多**：一块主板同时涉及 `e2p`、`EEPROM fallback BIN`、`WOCPU0/1/2 firmware`，来源、格式、加载者都不一样。
2. **加载时机早**：很多固件在驱动 `probe` 阶段就通过 `request_firmware()` 请求，用户空间还没完全启动，失败后会静默 fallback，导致问题隐蔽。
3. **替换风险高**：`linux-firmware` 里有 `mt7988_wo_*.bin`，名字像，但接口版本、tailer 格式、region 布局都不匹配，直接替换会导致 WED/WOCPU 初始化失败。
4. **缺乏官方文档**：MTK SDK 只提供源码和 BIN，没有面向维护者的加载流程说明，必须读代码才能理解。

---

## 2. 固件全景图

| 固件 | 源码/来源 | 安装路径 | 加载者 | 作用 | 是否可替换 |
|------|----------|----------|--------|------|------------|
| `e2p` | 从 `factory` 分区提取（`0x1e001c` 偏移） | `/lib/firmware/e2p` | `mt_wifi7` (`request_firmware("e2p", ...)`) | EEPROM/校准数据、MAC 地址 | ❌ 必须从本机 factory 提取 |
| `MT7992_EEPROM.bin` | `package/mtk/drivers/mt_wifi7/src/bin/mt7992/rebb/` | `/lib/firmware/` | `mt_wifi7` fallback | EEPROM fallback | ❌ 只能用同版本 MTK SDK BIN |
| `MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin` | `package/mtk/drivers/mt_wifi7/src/bin/mt7992/rebb/` | `/lib/firmware/` | `mt_wifi7` fallback | 指定 SKU 的 fallback EEPROM | ❌ 同上 |
| `7988_WOCPU0_RAM_CODE_release.bin` | `package/mtk/drivers/warp/src/bin/` | `/lib/firmware/` | `WARP` (`warp_fwdl.c`) | WOCPU0 固件 | ❌ 只能用 `warp/src/bin/` 版本 |
| `7988_WOCPU1_RAM_CODE_release.bin` | `package/mtk/drivers/warp/src/bin/` | `/lib/firmware/` | `WARP` (`warp_fwdl.c`) | WOCPU1 固件 | ❌ 同上 |
| `7988_WOCPU2_RAM_CODE_release.bin` | `package/mtk/drivers/warp/src/bin/` | `/lib/firmware/` | `WARP` (`warp_fwdl.c`) | WOCPU2 固件 | ❌ 同上 |

> 上表所有“是否可替换”答案都是 **否**，不是说文件永远不能更新，而是**不能跨来源/跨版本随意替换**。更新必须来自同一 MTK SDK/同一闭源驱动版本。

---

## 3. e2p / EEPROM 固件

### 3.1 为什么 e2p 如此重要

`mt_wifi7` 在 `probe` 时会执行：

```c
request_firmware("e2p", ...);
```

> ⚠️ **核心原则**：正常流程应该是驱动直接从 `/lib/firmware/e2p` 加载本机 factory 提取的 EEPROM。后续所有“fallback BIN + patch MAC”的逻辑都是**不得已的 workaround**，不是 MTK 设计的正常路径。
>
> 之所以保留这个 workaround，是因为早期调试中驱动对从 factory 提取的 e2p 校验不稳定，会报 `The EEPROM in Flash is wrong, use default` 并 fallback 到默认 BIN；为了避免 fallback 时 MAC 出错，才在三级提取脚本里同时 patch 这些 fallback BIN。

如果 `/lib/firmware/e2p` 不存在或驱动拒绝，会 fallback 到默认 BIN，后果：

- MAC 地址变成 MTK 默认值或随机地址。
- TX power table、校准数据、国家码可能错误。
- SKU 决策虽然已被硬编码为 BE7200，但射频校准仍依赖 e2p。
- 后续 WHNAT/HNAT 数据路径的 WiFi 元数据（`wcid`/`bssid`）仍需要正确的 e2p 内容。

### 3.2 e2p 的三级提取

详细实现见 `docs/08-关键代码理解.md` 第 1 章，这里只列结论：

| 级别 | 文件 | 执行时机 |
|------|------|----------|
| L1 | `target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p` | preinit_main hook（编号 85） |
| L2 | `target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p` | 内核请求 `e2p` firmware 时 |
| L3 | `package/mtk/drivers/mt_wifi7/files/wifi_e2p.init` | procd boot / 手动 `wifi` |

### 3.3 真实 MAC 与 e2p 大小

- 真实 MAC 在 TP-Link factory 分区偏移 `0x1e001c`。
- Band1 MAC = `macaddr_add(real_mac, 1)`，写入 e2p 偏移 `0x0a`。
- e2p 精确大小：`INDEX0_EEPROM_size=0x15c800`（1427456 字节）。多一字节或少一字节都可能导致驱动拒绝。

### 3.4 正常路径 vs fallback BIN 路径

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

1. **`/lib/firmware/e2p` 不存在或大小不匹配**。
2. **驱动校验 e2p 失败**：日志出现 `The EEPROM in Flash is wrong, use default`，随后按 SKU 选择 BIN。

> ⚠️ **再次强调**：fallback BIN 是兜底方案。正确做法应确保 `/lib/firmware/e2p` 存在且内容正确，让驱动走 `fgBinMode=TRUE` 的正常路径。patch fallback BIN 只是为了防止驱动误判时至少 MAC 正确。

`mt7992.c` 中的 SKU → fallback 路径映射（`include/chip/mt7992.h`）：

| SKU | fallback BIN 路径 |
|-----|-------------------|
| BE7200 (MT7975+MT7979) | `/lib/firmware/MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin` |
| BE6500 (MT7978+MT7979) | `/lib/firmware/MT7992_MT7978_MT7979_EEPROM_BE6500_iPAiLNA.bin` |
| BE7200 (MT7976G+MT7977) | `/lib/firmware/MT7992_MT7976_MT7977_EEPROM_BE7200_ePAeLNA_midFEM.bin` |
| BE7200 (MT7975+MT7977) | `/lib/firmware/MT7992_MT7975_MT7977_EEPROM_BE7200_2i5e_sky_nonlinear.bin` |
| BE5040 (MT7976C) | `/lib/firmware/MT7991_MT7976_EEPROM_BE5040_iPAiLNA.bin` |
| BE5040 (MT7976DA) | `/lib/firmware/MT7991_MT7976_EEPROM_BE5040_ePAeLNA.bin` |
| 默认 | `/lib/firmware/MT7992_EEPROM.bin` |

因为 TL-7DR7230 v2 已硬编码为 `MT7992_SKU_BE7200_MT7975_MT7979`，正常运行时主要使用第一个 BIN。但驱动在 PreCal 和其他路径下可能直接请求 `MT7992_EEPROM.bin`，所以三个 BIN 都要 patch。

### 3.5 fallback EEPROM BIN 的 patch 细节（workaround）

> ⚠️ 这一节描述的是**不得已的 patch 逻辑**。如果你能让驱动稳定接受 `/lib/firmware/e2p`，这些 patch 理论上可以去掉。

三级提取都会同时 patch 以下三个 BIN：

```
MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin
MT7992_EEPROM.bin
MT7992_MT7978_MT7979_EEPROM_BE6500_iPAiLNA.bin
```

为什么只 patch 这三个？因为 TL-7DR7230 v2 硬编码为 BE7200（MT7975+MT7979），实际主要用第一个；`MT7992_EEPROM.bin` 是驱动在 PreCal、默认路径、未知 SKU 时请求的通用 fallback；`MT7992_MT7978_MT7979_EEPROM_BE6500_iPAiLNA.bin` 是因为早期 strap 读取不稳定，可能短暂误判为 BE6500，为避免该路径 MAC 出错而一并 patch。

patch 位置：

| 字段 | EEPROM 偏移 | 长度 | 说明 |
|------|------------|------|------|
| Band0 MAC | `0x04` | 6 字节 | 2.4G / 主 MAC |
| Band1 MAC | `0x0a` | 6 字节 | 5G MAC = Band0 MAC + 1 |

TP-Link TL-7DR 系列把真实 MAC 存在 factory 偏移 `0x1e001c`，脚本用 `mtd_get_mac_binary factory 0x1e001c` 读出后写入上述位置。

未 patch 的默认 BIN 中 MAC 示例（`MT7992_EEPROM.bin`）：

```
offset 0x04: 00:0c:43:26:60:10
offset 0x0a: 02:0c:43:26:60:10
```

如果不 patch，一旦 fallback，就会出现 MTK 默认 MAC 或导致 MAC 冲突。

### 3.6 排查命令

```bash
ls -l /lib/firmware/e2p
hexdump -C /lib/firmware/e2p | head
cat /tmp/preinit-wifi-e2p.log
cat /tmp/mt7992-e2p-hotplug.log
dmesg | grep -i "e2p\|EEPROM\|sku"
```

---

## 4. WOCPU / WARP 固件

### 4.1 WOCPU 是什么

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

MT7988 实际请求：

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
   根据 `dl_addr` 找到 `fwdl_region`（EMI/ILM/DLM），把 `ctrl->bin_ptr + offset` 拷贝到 `region->base_addr`。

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
   日志：
   ```
   wocpu is ready
   ```
   失败：
   ```
   WO FW DL failed!
   ```

### 4.5 固件格式关键字段（V3 tailer）

`warp_fwdl.h` 中定义：

```c
#define FW_V3_COMMON_TAILER_SIZE 36
#define FW_V3_REGION_TAILER_SIZE 40
```

**Common tailer**（固件尾部最后 36 字节）：

| 字段 | 偏移 | 长度 | 含义 |
|------|------|------|------|
| `chip_id` | 0 | 1 | 芯片 ID（release bin 中通常为 `0x00`） |
| `eco_ver` | 1 | 1 | ECO 版本 |
| `num_of_region` | 2 | 1 | region 数量 |
| `format_ver` | 3 | 1 | 格式版本 |
| `format_flag` | 4 | 1 | 格式标志 |
| reserved | 5 | 2 | 保留 |
| `ram_ver` | 7 | 10 | 固件版本字符串 |
| `ram_built_date` | 17 | 15 | 编译日期字符串 |
| `crc` | 32 | 4 | 校验 |

**Region tailer**（每个 region 40 字节，紧跟在 common tailer 前面）：

| 字段 | 长度 | 含义 |
|------|------|------|
| `decomp_crc` | 4 | 解压后 CRC |
| `decomp_len` | 4 | 解压后长度 |
| `decomp_block_size` | 4 | 解压块大小 |
| reserved | 4 | 保留 |
| `dl_addr` | 4 | 目标加载地址（物理地址） |
| `dl_len` | 4 | 下载长度 |
| `feature_set` | 4 | 特性标志（实际只使用低 1 字节） |
| reserved | 12 | 保留（未使用） |

### 4.6 本仓库实际 WOCPU 固件解析结果

用 `tools/parse_mtk_wocpu_fw.py` 解析 `package/mtk/drivers/warp/src/bin/` 下的 BIN：

| 文件 | 大小 | `ram_built_date` | region 0 target / dl_len | region 1 target / dl_len |
|------|------|------------------|--------------------------|--------------------------|
| `7988_WOCPU0_RAM_CODE_release.bin` | 108952 | `20240523183007` | `0x151e0000` / 21792 | `0x4f600000` / 87008 |
| `7988_WOCPU1_RAM_CODE_release.bin` | 109144 | `20240523183055` | `0x152e0000` / 20704 | `0x4f640000` / 88288 |
| `7988_WOCPU2_RAM_CODE_release.bin` | 109144 | `20240523183142` | `0x153e0000` / 20704 | `0x4f680000` / 88288 |

说明：

- `chip_id` 在 release bin 中是 `0x00`，不是 `0x7988`。WARP 驱动并不校验它，而是靠 `WARP_CHIP_SET="mt7988"` 决定文件名。
- `region 0` 的目标地址 `0x151e0000` / `0x152e0000` / `0x153e0000` 对应 DT 中的 `wo_ilm0/1/2`（32 KB）。
- `region 1` 的目标地址 `0x4f600000` / `0x4f640000` / `0x4f680000` 对应 DT 中的 `wo_emi0/1/2`（256 KB）。
- 三个 WOCPU 的编译时间接近（同一批次），必须成套使用。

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

### 4.8 为什么不能用 linux-firmware 的 `mt7988_wo_*.bin`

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
3. **版本更旧**：`2023-02-18`  vs `2024-05-23`，WOCPU 与 WARP 的 event/msg 接口可能已经变化。
4. **WHNAT 接口不兼容**：即使 WOCPU 能启动，闭源 WHNAT 插件与 `mt76` 的 WED 初始化流程、ring/token 配置、中断约定不同，会导致吞吐异常或 panic。
5. **调试/恢复困难**：一旦 `wocpu is not ready` 或 WED 异常，问题会表现为 WiFi 吞吐低、随机重启，很难直接定位到固件版本。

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

当前 `.config`：

```
# CONFIG_WARP_WO_EMBEDDED_LOAD is not set
```

因此当前固件**不内嵌到 `mtk_warp.ko`**，运行时必须从 `/lib/firmware/` 加载。如果 `/lib/firmware/7988_WOCPU*.bin` 缺失，会打印：

```
fw not available(/lib/firmware/7988_WOCPU0_RAM_CODE_release.bin)!
```

如果未来启用 `CONFIG_WARP_WO_EMBEDDED_LOAD`，则 `bin2h` 会把固件打包进内核模块，文件系统缺失也能启动，但会增大 `mtk_warp.ko` 体积约 330 KB。

### 4.10 解析工具

已新增 `tools/parse_mtk_wocpu_fw.py`，用法：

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
   - 三个 BIN 的 `ram_built_date` 接近
4. **刷机后检查**：
   ```bash
   dmesg | grep -i "wocpu\|WO FW\|warp"
   ls -l /lib/firmware/7988_WOCPU*
   python3 tools/parse_mtk_wocpu_fw.py /lib/firmware/7988_WOCPU*.bin
   cat /proc/whnat_ctrl/whnat0/stat
   ```
5. **不要只替换一个 WOCPU**：WOCPU0/1/2 通常必须同时来自同一版本，否则消息格式不一致。
6. **不要跨驱动版本使用**：即使 tailer 能解析，固件与 WARP 驱动的 event/msg 接口可能已经变化。

---

## 5. 固件加载顺序与时序

启动时大致顺序：

1. **preinit**：`85_wifi_e2p` 提取 `e2p` 到 `/lib/firmware/e2p`，patch fallback BIN。
2. **内核加载模块**：
   - `mediatek_hnat`（HNAT）
   - `mtk_warp`（WARP）→ 加载 `7988_WOCPU*.bin`
   - `mt_wifi` / `mt_wifi7` → 请求 `e2p`，加载 fallback BIN
3. **WHNAT 插件**：把 `ra0`/`rai0` 注册到 HNAT。
4. **netifd / mtwifi-cfg**：根据 UCI 生成 `.dat`，up 接口。

如果 WARP 在 `mt_wifi7` 之前加载失败，`mt_wifi7` 的 WHNAT 插件调用 HNAT hook 时可能拿到 NULL 指针，导致 panic。因此 `mt_wifi7` Makefile 中：

```makefile
DEPENDS:=blkid +MTK_WIFI7_CFG80211_SUPPORT:kmod-cfg80211 +kmod-mt_wifi_cmn

ifneq ($(CONFIG_MTK_WIFI7_FAST_NAT_SUPPORT), )
ifneq ($(CONFIG_MTK_WIFI7_WHNAT_SUPPORT), )
  DEPENDS+=+kmod-mediatek_hnat
endif
endif
```

- `kmod-mediatek_hnat` 仅在 `FAST_NAT_SUPPORT` 与 `WHNAT_SUPPORT` 同时启用时才追加；`kmod-warp` 并不在 `mt_wifi7` 的 `DEPENDS` 中，而是靠 WARP 包自己的 `AUTOLOAD` 顺序（`mtk_warp`=60）在 `mt_wifi`（61）之前加载。
- 因此包依赖只能保证安装，运行时 `modprobe` 顺序仍由 autoload 编号和启动脚本决定。

---

## 6. MT7992 芯片组合与 SKU 决策

> 这一章把视角从 SoC（MT7988D）转到 WiFi 芯片侧。MT7988D 只是 CPU/以太网侧，真正决定 WiFi 射频能力、EEPROM 选择、Tx power table、天线映射的是 **MT7992 + ADIE（MT7975/MT7976/MT7977/MT7978/MT7979）** 组合。

### 6.1 芯片角色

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

### 6.2 SKU 枚举与 EEPROM 路径

文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/include/chip/mt7992.h`

```c
#define MT7992_EEPROM_7200_7975_7979_FILE_PATH "/lib/firmware/MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin"
#define MT7992_EEPROM_6500_7978_7979_FILE_PATH "/lib/firmware/MT7992_MT7978_MT7979_EEPROM_BE6500_iPAiLNA.bin"
#define MT7992_EEPROM_7200_7976G_7977_FILE_PATH "/lib/firmware/MT7992_MT7976_MT7977_EEPROM_BE7200_ePAeLNA_midFEM.bin"
#define MT7992_EEPROM_7200_7975_7977_FILE_PATH "/lib/firmware/MT7992_MT7975_MT7977_EEPROM_BE7200_2i5e_sky_nonlinear.bin"
#define MT7992_EEPROM_5040_7976C_FILE_PATH     "/lib/firmware/MT7991_MT7976_EEPROM_BE5040_iPAiLNA.bin"
#define MT7992_EEPROM_5040_7976DA_FILE_PATH    "/lib/firmware/MT7991_MT7976_EEPROM_BE5040_ePAeLNA.bin"
#define MT7992_EEPROM_DEFAULT_FILE_PATH        "/lib/firmware/MT7992_EEPROM.bin"

#define MT7992_SKU_INVALID              0x0
#define MT7992_SKU_BE7200_MT7975_MT7979 0x1
#define MT7992_SKU_BE6500_MT7978_MT7979 0x2
#define MT7992_SKU_BE7200_MT7976G_MT7977 0x4
#define MT7992_SKU_BE7200_MT7975_MT7977 0x5
#define MT7992_SKU_BE5040_MT7976C       0x6
#define MT7992_SKU_BE5040_MT7976DA      0x8
```

### 6.3 SKU → 芯片组合 → EEPROM BIN 映射

| SKU 值 | 名称 | ADIE 组合 | 市场速率 | 对应 EEPROM BIN |
|--------|------|-----------|----------|-----------------|
| `0x1` | `MT7992_SKU_BE7200_MT7975_MT7979` | 2.4G MT7975 + 5G MT7979 | BE7200 | `MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin` |
| `0x2` | `MT7992_SKU_BE6500_MT7978_MT7979` | 2.4G MT7978 + 5G MT7979 | BE6500 | `MT7992_MT7978_MT7979_EEPROM_BE6500_iPAiLNA.bin` |
| `0x4` | `MT7992_SKU_BE7200_MT7976G_MT7977` | 2.4G MT7976G + 5G MT7977 | BE7200 | `MT7992_MT7976_MT7977_EEPROM_BE7200_ePAeLNA_midFEM.bin` |
| `0x5` | `MT7992_SKU_BE7200_MT7975_MT7977` | 2.4G MT7975 + 5G MT7977 | BE7200 | `MT7992_MT7975_MT7977_EEPROM_BE7200_2i5e_sky_nonlinear.bin` |
| `0x6` | `MT7992_SKU_BE5040_MT7976C` | 单 ADIE MT7976C | BE5040 | `MT7991_MT7976_EEPROM_BE5040_iPAiLNA.bin` |
| `0x8` | `MT7992_SKU_BE5040_MT7976DA` | 单 ADIE MT7976DA | BE5040 | `MT7991_MT7976_EEPROM_BE5040_ePAeLNA.bin` |
| `0x0` | `MT7992_SKU_INVALID` | — | — | `MT7992_EEPROM.bin`（默认 fallback） |

### 6.4 正常 SKU 决策 vs TL-7DR7230 v2 硬编码

#### 正常决策逻辑（`mt_hwifi` 参考实现）

```c
static UINT32 mt7992_get_sku_decision(RTMP_ADAPTER *ad)
{
    UINT32 sku_type = MT7992_SKU_INVALID;
    UINT32 adie_num = MT7992_ADIE_MULTI;
    UINT32 adie_type = 0;
    UINT32 chip_id = 0;

    RTMP_IO_READ32(ad->hdev_ctrl, MT7992_CBTOP_GPIO_ADIE_STRAP_ADDR, &adie_num);
    adie_num = (adie_num & MT7992_CBTOP_GPIO_ADIE_NUM_STRAP_MASK) >>
               MT7992_CBTOP_GPIO_ADIE_NUM_STRAP_SHIF;

    if (adie_num == MT7992_ADIE_SINGLE) {
        /* 读 ADIE0 chip ID，区分 MT7976C / MT7976DA → BE5040 */
    } else {
        /* 读 combination strap，区分 78_79 / 75_7779 / 76_77 */
        if (adie_type == MT7992_ADIE_78_79)
            sku_type = MT7992_SKU_BE6500_MT7978_MT7979;
        else if (adie_type == MT7992_ADIE_75_7779) {
            /* 再读 ADIE1 chip ID 区分 MT7979 / MT7977 */
            if (chip_id == MT7979_CHIP_ID)
                sku_type = MT7992_SKU_BE7200_MT7975_MT7979;
            else
                sku_type = MT7992_SKU_BE7200_MT7975_MT7977;
        }
        else if (adie_type == MT7992_ADIE_76_77)
            sku_type = MT7992_SKU_BE7200_MT7976G_MT7977;
    }
    return sku_type;
}
```

涉及的关键寄存器和常量：

```c
#define MT7992_CBTOP_GPIO_ADIE_STRAP_ADDR       0x700056F0
#define MT7992_CBTOP_GPIO_ADIE_NUM_STRAP_MASK   BIT(15)      /* 0=multi-ADIE, 1=single */
#define MT7992_CBTOP_GPIO_ADIE_COMBATION_STRAP_MASK BITS(16,17)

#define MT7992_ADIE_78_79   0x00   /* BE6500: MT7978 + MT7979 */
#define MT7992_ADIE_75_7779 0x01   /* BE7200: MT7975 + MT7977/MT7979 */
#define MT7992_ADIE_76_77   0x02   /* BE7200: MT7976G + MT7977 */

#define MT7976C_CHIP_ID     0x79768A10
#define MT7976C_HL_CHIP_ID  0x79768B00
#define MT7976C_PS_CHIP_ID  0x79768C10
#define MT7979_CHIP_ID      0x79790000

#define MT7992_ADIE0_OFFSET 0x400
#define MT7992_ADIE1_OFFSET 0x1200
```

#### TL-7DR7230 v2 的硬编码修改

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

**为什么硬编码？**

- 硬件固定为 MT7975 + MT7979 = BE7200。
- `CBTOP_GPIO_ADIE_STRAP_ADDR` 在早期初始化时读值不稳定，会短暂返回 `MT7992_ADIE_78_79`（BE6500）。
- 如果按 BE6500 加载 EEPROM 和 TX power table，会导致 2.4G 射频配置、天线映射、DFS `BW80DedicatedZWSupport` 等路径选错。
- 硬编码是最稳妥的 workaround，但代价是失去自动识别其他 MT7992 硬件变体的能力。

### 6.5 EEPROM BIN 文件名解码

示例：`MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin`

| 字段 | 含义 |
|------|------|
| `MT7992` / `MT7991` | 主 Wi-Fi SoC 型号（MT7991 用于 BE5040 单 ADIE 平台） |
| `MT7975/MT7976/MT7977/MT7978/MT7979` | 外挂 ADIE/RF 前端芯片型号 |
| `BE7200/BE6500/BE5040/BE6800/BE3600` | 市场命名，近似总无线速率等级 |
| `iPA` / `ePA` | internal Power Amplifier / external Power Amplifier |
| `iLNA` / `eLNA` | internal Low Noise Amplifier / external Low Noise Amplifier |
| `FEM` / `midFEM` | 是否使用前端模块，midFEM 表示中档 FEM |
| `2i5e` / `2i5i` / `2i6i` / `5i6i` | 频段+FEM 组合简写：`2`=2.4G、`5`=5G、`6`=6G；`i`=internal、`e`=external |
| `sky` | Skyworks FEM 供应商 |
| `nonlinear` | 非线性 PA 校准/功率表配置 |
| `SDB` | Single Data Band / 单频 DBDC 变体 |

### 6.6 关键 EEPROM 偏移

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

- `mt7992_check_RF_lock_down()` 读 `0x5B` bit7 判断是否锁定。
- `mt7992_get_sku_tbl_idx()` 若锁定，则 SKU table index 取自 `0x5B[6:0]`。
- `mt7992_Config_Effuse_Country()` 从 `0x5C/0x5D` 读国家码，`0x5E/0x5F` 读 2G/5G region。

### 6.7 ADIE eFuse 与 iCal merge

每种 SKU 都有对应的 `adie_def_xxxx[]` 数组，定义了 ADIE eFuse 中需要 merge 到 EEPROM 的偏移：

```c
static struct _kfree_def adie_def_7975[] = {
    {12, {0x5cd, 0x5cf, 0x5d1, 0x5d3, 0x6c0, 0x6c1, 0x6c2, 0x6c3,
          0x7a1, 0x7a6, 0x7a8, 0x7aa}},
    {12, {0x451, 0x453, 0x455, 0x457, 0x44c, 0x44d, 0x44e, 0x44f,
          0xba1, 0xba6, 0xba8, 0xbaa}}
};
```

`is_cal_free_ic()` 根据 SKU 选择 `adie_def_7975`、`adie_def_7979`、`adie_def_7978` 等，再调用 `is_cal_free_ic_check()` 检查 eFuse 中对应偏移是否有效。如果无效会打印：

```
\x1b[41m SKU:BE7200, ADIE:MT7975, iCal merge dismissed! \x1b[m
```

这说明该 ADIE 的 eFuse 校准数据不可用，驱动会退回到 EEPROM 中的校准表。

### 6.8 Tx power / Single SKU

`package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/mt7992/mt7992-sku.dat` 是 **Single SKU Max Power Table**，按信道列出 CCK/OFDM/VHT20/VHT40/…/EHT 各速率的最大发射功率（单位 dBm），以及 `Txstream_3T/2T/1T` 等空间流补偿。

SKU 决策错误会直接影响读取哪一张 power table，从而表现为：

- 发射功率异常（过高或过低）。
- 某些信道不可用或 DFS 行为异常。
- 天线映射错误，导致 MIMO 速率下降。

### 6.9 芯片组合排查要点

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
5. 如果硬编码 SKU 被意外还原为自动检测，可能看到 BE6500/BE7200 双值，导致射频异常。

---

## 7. 常见误区与事实

| 误区 | 事实 |
|------|------|
| `linux-firmware` 的 `mt7988_wo_*.bin` 可以直接用 | ❌ 文件名/路径不同、只有 2 个 BIN、版本更旧、为 `mt76`/`mtk_wed` 编译 |
| WOCPU 固件缺失也能工作 | ❌ WED/RX 卸载会失败，吞吐大幅下降 |
| e2p 可以用通用 MTK EEPROM | ❌ 必须用本机 factory 分区提取，包含本机校准和 MAC |
| fallback BIN 不需要 patch MAC | ❌ 三级提取都会 patch，否则 fallback 时 MAC 会错 |
| 固件版本越新越好 | ⚠️ 必须与 WARP 驱动版本匹配，否则 event/msg 接口不兼容 |
| `chip_id` 应该是 `0x7988` | ❌ release bin 中 `chip_id` 通常为 `0x00`，驱动靠文件名/DT 区分芯片 |

---

## 8. 调试与排障命令

### 7.1 确认所有固件存在

```bash
ls -l /lib/firmware/e2p
ls -l /lib/firmware/MT7992*.bin
ls -l /lib/firmware/7988_WOCPU*.bin
```

### 7.2 查看 e2p 加载

```bash
dmesg | grep -i "e2p\|EEPROM\|sku\|MT7992"
cat /tmp/preinit-wifi-e2p.log
cat /tmp/mt7992-e2p-hotplug.log
```

### 7.3 查看 WOCPU 加载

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

### 7.4 查看 WED/WHNAT 状态

```bash
cat /proc/whnat_ctrl/whnat0/stat
cat /proc/whnat_ctrl/whnat0/wed
echo 0 > /proc/whnat_ctrl/whnat0/wed
echo 1 > /proc/whnat_ctrl/whnat0/wed
```

### 7.5 查看 HNAT 绑定

```bash
cat /proc/mtkhnat/mib
cat /proc/mtkhnat/foe_dump
```

---

## 9. 参考

- `docs/08-关键代码理解.md` 第 1 章（e2p）、第 6 章（MTK 闭源 WiFi7 栈）
- `docs/archive/MTK_Wifi7_Closed_Stack_Research.md`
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
| 2026-06-15 | 第 2 节 | fallback EEPROM 来源路径从 `package/mtk/drivers/mt_wifi7/files/` 修正为 `package/mtk/drivers/mt_wifi7/src/bin/mt7992/rebb/` | 直接沿用了早期文档的源路径，未核对 `mt_wifi7/Makefile` 中 `$(PKG_BUILD_DIR)/bin/mt7992/rebb/` 的实际安装来源 |
| 2026-06-15 | 第 5 节 | 修正 `mt_wifi7` Makefile `DEPENDS` 描述：真实依赖为 `blkid +MTK_WIFI7_CFG80211_SUPPORT:kmod-cfg80211 +kmod-mt_wifi_cmn`；`kmod-mediatek_hnat` 仅在 `FAST_NAT_SUPPORT` 与 `WHNAT_SUPPORT` 同时启用时追加；没有 `+kmod-warp` | 错误地把包依赖写成 `+kmod-mediatek_hnat +kmod-warp +kmod-mt_wifi_cmn`，与 `package/mtk/drivers/mt_wifi7/Makefile` 实际内容不符 |
| 2026-06-15 | 第 4.9 节 | WOCPU 固件源路径修正为 `bin/7988_WOCPU*.bin`，无 `mt7988/` 子目录 | 误加了不存在的 `mt7988/` 子目录，未核对 `package/mtk/drivers/warp/src/bin/` 实际文件布局 |
