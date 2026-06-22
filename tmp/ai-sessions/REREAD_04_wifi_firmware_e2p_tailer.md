# REREAD_04 — WiFi 固件文件层：e2p 提取链 + WOCPU V3 tailer

> 子 agent 重读 `docs/05-research/MTK_Wifi_Firmware_Research.md` 的产物。
> 与 `REREAD_03_wifi7_wed_wocpu_hnat_hook.md` 互补：REREAD_03 偏「驱动侧加载行为」，本文件偏「固件文件本身的字节布局与提取/校验链路」。
> 与 `MTK_CODE_REVIEW_20260622.md` 第 7.5 节 互补：CODE_REVIEW 第 7.5 节 给出 WED+WOCPU 的路径分歧总览，本文件给出固件 bin 的实际字段值。
>
> - 分支：`tmp/v8.1-work`
> - HEAD：`0ec9a2e7`
> - 重读范围：`docs/05-research/MTK_Wifi_Firmware_Research.md`
>   - 第 3.2 节 e2p 三级提取（行 54-69）
>   - 第 3.4 节 正常路径 vs fallback BIN 路径（行 70-163）
>   - 第 4.4 节 加载流程（行 243-314）
>   - 第 4.5 节 V3 tailer 格式（行 315-350）
>   - 第 4.6 节 本仓实际 WOCPU 解析结果（行 351-367）
>   - 第 6.5 节 EEPROM BIN 文件名解码（行 695-712）
>   - 第 6.6 节 关键 EEPROM 偏移（行 712-756）
>   - 勘误记录（行 908-914）

---

## 1. e2p 三级提取链

**目标**：把 TP-Link factory 分区中真实 MAC patch 进 EEPROM，最终落到 `/lib/firmware/e2p`，让 `mt_wifi7` 走 `fgBinMode=TRUE` 的正常路径。

| 级别 | 文件 | 触发时机 | 输出 |
|------|------|---------|------|
| L1 | `target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p` | preinit hook 编号 85（早于 procd） | `/lib/firmware/e2p` 首次落盘 |
| L2 | `target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p` | 内核 `request_firmware("e2p")` 触发 uevent | 兜底再写一次 |
| L3 | `package/mtk/drivers/mt_wifi7/files/wifi_e2p.init` | procd boot / `wifi` 命令 | userspace 触发再 patch |

**字节布局**：

- 源数据：`mtd` 中的 factory 分区，前 `0x15c800` 字节（1 427 456 bytes）= EEPROM 全镜像。
- 真实 MAC 在 factory 偏移 `0x1e001c`（6 字节，TP-Link 自家约定，**不在** EEPROM 0x04）。
- 写入 e2p 的位置：
  - `0x04`：Band0 MAC（2.4G）= 真实 MAC
  - `0x0a`：Band1 MAC（5G） = `macaddr_add(real_mac, +1)`
- e2p 总大小必须严格 = `INDEX0_EEPROM_size = 0x15c800`，多一字节或少一字节驱动可能直接拒绝并 fallback。

**MAC patch 实现路径**：`mtd_get_mac_binary factory 0x1e001c` 读出 → 三级脚本各自再以 `dd if=… of=/lib/firmware/e2p bs=1 seek=4/10 conv=notrunc` patch 进去。

---

## 2. Fallback BIN 路径

**触发条件**（任一）：
1. `/lib/firmware/e2p` 缺失或大小 != `0x15c800`。
2. 驱动 EEPROM 校验失败（日志：`The EEPROM in Flash is wrong, use default`）。
3. `l1profile.dat` 的 `EEPROM_name` 被改成非 `e2p` 名字（罕见）。

**候选顺序**（`mt7992_get_sku_decision()` 决定）：

| SKU 决策结果 | fallback BIN |
|---|---|
| `BE7200_MT7975_MT7979`（TL-7DR7230 v2 硬编码命中） | `MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin` |
| `BE6500_MT7978_MT7979`（strap 早期误判窗口） | `MT7992_MT7978_MT7979_EEPROM_BE6500_iPAiLNA.bin` |
| `BE7200_MT7976_MT7977` | `MT7992_MT7976_MT7977_EEPROM_BE7200_ePAeLNA_midFEM.bin` |
| `BE7200_MT7975_MT7977` | `MT7992_MT7975_MT7977_EEPROM_BE7200_2i5e_sky_nonlinear.bin` |
| `BE5040_MT7976C` | `MT7991_MT7976_EEPROM_BE5040_iPAiLNA.bin` |
| `BE5040_MT7976DA` | `MT7991_MT7976_EEPROM_BE5040_ePAeLNA.bin` |
| default / PreCal / 未知 SKU | `MT7992_EEPROM.bin` |

**v8.1 实际行为**：因为 SKU 硬编码（见 第 6.4 节 of 原报告），99% 命中第一行。但 PreCal 等路径仍会请求 `MT7992_EEPROM.bin`，所以三级脚本同时 patch 这 3 个 fallback BIN：
- `MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin`（主用）
- `MT7992_EEPROM.bin`（PreCal/通用兜底）
- `MT7992_MT7978_MT7979_EEPROM_BE6500_iPAiLNA.bin`（strap 早期窗口）

未 patch 时 `MT7992_EEPROM.bin` 默认 MAC 是 `00:0c:43:26:60:10`（典型 MTK QA MAC），不 patch 会出现 MAC 冲突。

---

## 3. WOCPU V3 tailer 格式

WARP 驱动加载 `7988_WOCPU{0,1,2}_RAM_CODE_release.bin` 时，从 **文件末尾倒着** 解析。

**Common tailer**（末尾 36 字节，`FW_V3_COMMON_TAILER_SIZE`）：

| 偏移 | 长度 | 字段 | 含义 |
|---|---|---|---|
| 0 | 1 | `chip_id` | 芯片 ID（release bin 中实际为 `0x00`，驱动不校验） |
| 1 | 1 | `eco_ver` | ECO 版本 |
| 2 | 1 | `num_of_region` | region 数量（本仓为 2） |
| 3 | 1 | `format_ver` | 格式版本（V3） |
| 4 | 1 | `format_flag` | 格式标志 |
| 5 | 2 | — | reserved |
| 7 | 10 | `ram_ver` | 版本字符串 |
| 17 | 15 | `ram_built_date` | 编译日期字符串（如 `20240523183007`） |
| 32 | 4 | `crc` | CRC32 |

**Region tailer**（每个 region 40 字节，`FW_V3_REGION_TAILER_SIZE`，紧贴在 common tailer 前；多个 region 时按顺序排列）：

| 长度 | 字段 | 含义 |
|---|---|---|
| 4 | `decomp_crc` | 解压后 CRC |
| 4 | `decomp_len` | 解压后长度 |
| 4 | `decomp_block_size` | 解压块大小 |
| 4 | — | reserved |
| 4 | `dl_addr` | 目标加载物理地址（决定走 ILM/DLM/EMI 哪个 region） |
| 4 | `dl_len` | 下载长度 |
| 4 | `feature_set` | 特性标志（实际只用低 1 字节） |
| 12 | — | reserved |

**与 V2 区别**（原报告未单独列；从代码字面差异）：V2 没有 `format_ver` / `format_flag` 字段，region tailer 也不含 `decomp_*` 三元组；V3 走的是「先按 dl_addr 路由 region 到 ILM/EMI，再做 CRC 校验」流程，V2 则是单一 blob 直接 memcpy。driver 通过 `warp->wed.ver / sub_ver` 在 第 4.3 节 的两条路径间分流（也决定文件名是 `mt7988_` 还是 `7988_` 开头）。

---

## 4. 本仓 WOCPU 实际解析结果

`package/mtk/drivers/warp/src/bin/` 三个 bin，用 `tools/parse_mtk_wocpu_fw.py` 解析：

| 文件 | size (bytes) | `ram_built_date` | region 0 `dl_addr` / `dl_len` | region 1 `dl_addr` / `dl_len` |
|---|---|---|---|---|
| `7988_WOCPU0_RAM_CODE_release.bin` | 108 952 | `20240523183007` | `0x151e0000` / 21 792 | `0x4f600000` / 87 008 |
| `7988_WOCPU1_RAM_CODE_release.bin` | 109 144 | `20240523183055` | `0x152e0000` / 20 704 | `0x4f640000` / 88 288 |
| `7988_WOCPU2_RAM_CODE_release.bin` | 109 144 | `20240523183142` | `0x153e0000` / 20 704 | `0x4f680000` / 88 288 |

**关键事实**：

- `chip_id = 0x00`（不是 0x7988），驱动靠 `WARP_CHIP_SET="mt7988"` 文件名匹配而非字段校验。
- region 0 `0x151e0000 / 0x152e0000 / 0x153e0000` ↔ DT `wo_ilm0/1/2`（32 KiB 各）。
- region 1 `0x4f600000 / 0x4f640000 / 0x4f680000` ↔ DT `wo_emi0/1/2`（256 KiB 各）。
- 三个文件 build 时间相差 < 90s，**必须成套**：单换其中一个会出现 inter-WOCPU 通信失败。
- 若启用 `CONFIG_WARP_WO_EMBEDDED_LOAD`，`bin2h` 会把这三个 bin 内嵌进 `warp.ko`（`WO0/1/2_firmware.h`），`/lib/firmware/` 缺失时仍可启动。

---

## 5. EEPROM BIN 文件名解码

以 `MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin` 为例：

| 段位 | 取值 | 含义 |
|---|---|---|
| `MT7992` / `MT7991` | SoC | 主 Wi-Fi SoC 型号；MT7991 只用于 BE5040 单 ADIE |
| `MT7975/76/77/78/79` | ADIE/RF | 外挂 RF 前端 |
| `BE7200/6500/5040/6800/3600` | 市场速率 | 近似总无线速率等级 |
| `iPA` / `ePA` | PA | internal / external Power Amplifier |
| `iLNA` / `eLNA` | LNA | internal / external Low Noise Amplifier |
| `FEM` / `midFEM` | 前端模块 | midFEM = 中档 FEM |
| `2i5e` / `2i5i` / `2i6i` / `5i6i` | 频段+FEM | `2/5/6` = 频段，`i/e` = internal/external |
| `sky` | vendor | Skyworks FEM |
| `nonlinear` | PA 校准 | 非线性 PA 功率表 |
| `SDB` | 拓扑 | Single Data Band / 单频 DBDC 变体 |

「SDB 三组合」= TL-7DR7230 v2 走的 `iPA+iLNA+无FEM`，与 BIN 命名里没有 FEM 段且 `iPAiLNA` 连写一致。

---

## 6. EEPROM 关键偏移

来自 `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/chip/mt7992.h`：

| 偏移 | 名称 | 长度 | 用途 |
|---|---|---|---|
| `0x04` | `EEPROM_BAND0_MAC0..2` | 6 | 2.4G MAC（也是主 MAC） |
| `0x0A` | `EEPROM_BAND1_MAC0..2` | 6 | 5G MAC（= 2.4G + 1） |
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

**v8.1 须知**：

- e2p patch 脚本只动 `0x04` / `0x0a`，其它字段保持 factory 原值。
- 如果用户自定义国家码，要 patch `0x5C/0x5D/0x5E/0x5F`；本仓未做。
- `0x5B` bit7 = 0（未锁定）才会让 SKU 走 `mt7992_get_sku_decision()`；若 factory 出厂将 bit7 置 1，会强制走 `0x5B[6:0]` 表索引，绕过 SKU 决策。

---

## 7. 失败模式表 + 排查命令

| 现象 | 可能原因 | 第一道排查 |
|---|---|---|
| `dmesg` 出现 `The EEPROM in Flash is wrong, use default` | e2p 大小 ≠ `0x15c800`、文件缺失、内容损坏 | `ls -l /lib/firmware/e2p`（应为 1427456）；`hexdump -C /lib/firmware/e2p \| head` |
| 驱动 probe 失败、`wifi` 无设备 | factory 分区读不出 | `cat /proc/mtd \| grep factory`；`hexdump -C -s 0x1e001c -n 6 /dev/mtdblockN` |
| MAC 显示 `00:0c:43:26:60:10` 或类似 | patch 脚本未执行 / fallback BIN 未 patch | `cat /tmp/preinit-wifi-e2p.log`；`cat /tmp/mt7992-e2p-hotplug.log` |
| 2.4G/5G 任一频段缺失 | strap 早期误判 BE6500、走错 fallback | `dmesg \| grep -i "sku\|adie\|strap"` |
| `dmesg` 出现 `WO FW DL failed!` | WOCPU 固件加载失败（文件缺失 / size 错 / region tailer 解析错） | `ls -l /lib/firmware/7988_WOCPU*.bin`；预期 size = 108952 / 109144 / 109144 |
| WOCPU `wocpu is ready` 后 ping 不通 | WED region 地址与 DT `wo_ilm/wo_emi` 不一致 | `dtc -I fs /sys/firmware/devicetree/base \| grep -A2 -E "wocpu0_(ilm\|emi)"` 比对 第 4 节 表 |
| 三个 WOCPU bin 未成套 | 升级时只覆盖了部分 bin | 对比 `ram_built_date`，应相差 < 90s |
| 内核请求 `e2p` 但 hotplug 未触发 | `firmware_class.path` 配置 / busybox `udevd` 缺失 | `find /sys -name "loading" 2>/dev/null \| head`；查 hotplug 脚本 |

通用一键排查：

```bash
dmesg | grep -iE "e2p|EEPROM|sku|wocpu|warp|fwdl"
ls -l /lib/firmware/{e2p,7988_WOCPU?_RAM_CODE_release.bin,MT7992*EEPROM*.bin}
cat /tmp/preinit-wifi-e2p.log /tmp/mt7992-e2p-hotplug.log 2>/dev/null
```

---

## 8. 勘误更新（与 v8.1 落地状态对照）

| 时间 | 位置 | 原报告勘误 | v8.1 是否已落地 |
|---|---|---|---|
| 2026-06-15 | 第 2 节 | fallback EEPROM 来源路径改为 `package/mtk/drivers/mt_wifi7/src/bin/mt7992/rebb/`（不是 `mt_wifi7/files/`） | 已落地 — Makefile 安装链以 `$(PKG_BUILD_DIR)/bin/mt7992/rebb/` 为源 |
| 2026-06-15 | 第 5 节 | `mt_wifi7` Makefile `DEPENDS` 真实为 `blkid +MTK_WIFI7_CFG80211_SUPPORT:kmod-cfg80211 +kmod-mt_wifi_cmn`；`kmod-mediatek_hnat` 仅在 `FAST_NAT_SUPPORT && WHNAT_SUPPORT` 时追加；**无 `+kmod-warp`** | 已落地 — 与 REREAD_03 第 3 节 WOCPU 决策树及 CODE_REVIEW 第 7.5 节「WED+WOCPU 路径分歧」一致；v8.1 没有重新引入 `+kmod-warp` 依赖 |

本报告未发现 v8.1 阶段需要新增的勘误条目。

---

## 与既有文档的差异点

- **vs `MTK_CODE_REVIEW_20260622.md` 第 7.5 节（WED + WOCPU 路径分歧）**
  - 第 7.5 节 给「驱动加载路径」的两条分支总览（`mt7988_` vs `7988_` 命名、内嵌 fallback、WHNAT 协同）。
  - 本文件补 V3 tailer 的字节级布局（第 3 节）和本仓三个 bin 的具体 size/版本/region 地址（第 4 节），是 第 7.5 节 缺失的"数据层证据"。
- **vs `REREAD_03_wifi7_wed_wocpu_hnat_hook.md` 第 3 节（WOCPU 决策树）+ 第 8 节（e2p 三级提取时序）**
  - 第 3 节 重决策树（驱动选哪条加载路径、内嵌/外置切换）。本文件补「bin 文件本身末尾的 tailer 怎么读」（第 3 节）和「三个 bin 必须成套」的运维结论（第 4 节）。
  - 第 8 节 重三级 hook 的执行**时序**（preinit → hotplug → procd 之间的次序与边界条件）。本文件补三级 hook 写入的**字节位置**（factory `0x1e001c` → e2p `0x04`/`0x0a`）和大小校验值（`0x15c800`，第 1 节）。
  - 失败模式表（第 7 节）整合了驱动侧（REREAD_03）和文件侧（本文件）两端的现象 + 排查命令。

---

## v8.1 实机若 WiFi 起不来，3 步候选

按本报告排查顺序，从「文件侧 → 驱动侧 → DT 侧」逐级深入：

1. **第一步：e2p 文件本身**
   `ls -l /lib/firmware/e2p` 应为 1 427 456 字节；`hexdump -C -s 4 -n 12 /lib/firmware/e2p` 应输出真实 MAC（Band0 + Band1 = MAC+1）。若不对，看 `/tmp/preinit-wifi-e2p.log` 和 factory 分区是否能 `mtd_get_mac_binary factory 0x1e001c` 读出。
2. **第二步：WOCPU 三件套**
   `ls -l /lib/firmware/7988_WOCPU{0,1,2}_RAM_CODE_release.bin` 应为 108952 / 109144 / 109144；`dmesg | grep -E "wocpu is ready|WO FW DL failed"` 应见三次 ready。若失败，确认编译时三个 bin 是否成套（`ram_built_date` 时差 < 90s）。
3. **第三步：fallback BIN 与 SKU 决策**
   若 e2p 校验失败，`dmesg | grep -iE "sku|adie|strap"` 看落到哪个 fallback BIN；预期是 `MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin`，否则是 strap 早期误判触发 BE6500 路径，需要确认硬编码 SKU 是否生效。同时检查 `MT7992_EEPROM.bin`（PreCal 通用）是否也被 patch。

---

## 摘要

- 重读 7 节 + 勘误段（行 54-69、70-163、243-314、315-350、351-367、695-712、712-756、908-914）。
- e2p 三级提取链最关键事实：源 MAC 在 factory `0x1e001c`，目标 `/lib/firmware/e2p` 偏移 `0x04`/`0x0a`，文件总长必须 `0x15c800`。
- WOCPU V3 tailer 36 字节 common + 40 字节/region；本仓三个 bin 已逐字段对照 DT 中的 `wo_ilm/wo_emi` 物理地址一致。
- `chip_id` 字段在 release bin 中是 `0x00`，驱动只校验文件名，不校验该字段。
- fallback BIN 实际命中的是第一行（BE7200_MT7975_MT7979），但 `MT7992_EEPROM.bin` 和 BE6500 兜底也要同步 patch。
- 失败模式表整合了 8 类典型现象 + 排查命令；v8.1 实机 3 步候选按「文件 → WOCPU → SKU 决策」顺序排查。
- 与 CODE_REVIEW 第 7.5 节、REREAD_03 第 3 节/第 8 节 的差异：本文件补「bin 文件字节布局 + 本仓实际字段值 + e2p 字节位置」三类数据层证据。
- 报告自带勘误 2 条均已在 v8.1 落地，无需新增。
