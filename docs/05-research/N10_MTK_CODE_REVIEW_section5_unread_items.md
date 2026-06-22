# N10: MTK_CODE_REVIEW 第 5 节"未读但可能相关的内容"阅读记录

> 2026-06-22 会话 17 后续阅读产物。
> 来源：10 个 explore 子 agent 并行阅读 `MTK_CODE_REVIEW_20260622.md` 第 5 节列出的 10 项未读内容。
> 目的：补齐 MTK 代码审查中标记为未读的遗留项，确认是否影响 v8.1 编译/刷机/实机验证。

---

## 1. `dl/datconf-757f9679.tar.bz2` 内的 C 源码

### 关键路径

- `dl/datconf-757f9679.tar.bz2` → 临时解压到 `/tmp/datconf-*/datconf/`
- 行级解析：`kvcutil/libkvcutil.c:101–217`（`kvc_parse_content`）
- 键值对按首个 `=` 切分：`libkvcutil.c:173`
- 分号索引取值：`datconf/libdatconf.c:221–264`（`dat_get_indexed_value`）
- 分号索引赋值：`datconf/libdatconf.c:266–329`（`dat_set_indexed_value`）

### 关键事实

1. **行格式**：`Key=Value`，注释行以 `#` 开头，无 `=` 的行为无效行但默认保留。
2. **键处理**：默认去除首尾空白；键名大小写敏感（`LF_KEY_CASE_SENSITIVE`）。
3. **值处理**：默认去除首尾空白；SSID/ApCliSsid 等键保留空白。
4. **分号字段**：值可视为 `;` 分隔的数组；`dat_get_indexed_value` 用 `strchr(..., ';')` 顺序切分，**无转义、无引号解析**。
5. **空值**：`Key=` 视为空字符串；连续 `;;` 也视为空字符串。
6. **等号**：只切分第一个 `=`，值内可包含 `=`。

### 影响

不影响 v8.1 编译与刷机；影响运行时 mtwifi-cfg 对 dat 文件的读写正确性。若字段值需要包含字面 `;`（如复杂 SSID、RADIUS 共享密钥），会被错误拆成多段。

### 后续动作

检查 `package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_cfg` 中调用 `dat_get_indexed_value` / `dat_set_indexed_value` 的字段，确认没有字段值需要嵌入字面 `;`；如有，需要在外部做 Base64/替换等预处理。

---

## 2. `luci-app-mtk/luasrc/view/admin_mtk/mtk_wifi_apcli.htm`

### 关键路径

- `package/mtk/applications/luci-app-mtk/luasrc/view/admin_mtk/mtk_wifi_apcli.htm:162–176`
- `mtk_wifi_apcli.htm:343–354`（扫描结果过滤）
- `mtk_wifi_apcli.htm:440–598`（`ApCliAuthMode_onchange`）

### 关键事实

- APCli 加密下拉框中直接过滤掉 **GCMP256**（`if v ~= "GCMP256"`），UI 层永远不允许选择 GCMP256。
- `ApCliAuthMode` 为 `WPA3PSK` 或 `OWE` 时，仅 AES 可选，TKIP/TKIPAES 被禁用。
- WPAPSK/WPA2PSK 启用 AES/TKIP/TKIPAES；WPA3PSK/Enhanced Open 锁定 AES；WEP 单独处理。
- 这是 `luci-app-mtk` 旧 DAT 直写路径的 UI 限制，与 `mtwifi-cfg` UCI 路径无关。

### 影响

不影响 v8.1 编译/刷机/实机验证核心流程。v8.1 已锁掉 `luci-app-mtk`，改用 `luci-app-mtwifi-cfg`。

### 后续动作

如后续要支持 APCli GCMP256，需同时改此处 UI 过滤和底层驱动/dat 解析。

---

## 3. `mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c`

### 关键路径

- `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c:810–823`（`mt7992_get_sku_decision()`）
- 配套头文件：`include/chip/mt7992.h`（与 mt_hwifi 完全一致）

### 关键事实

- `mt_wifi7` 与 `mt_hwifi` 源树唯一不同的文件就是 `mt7992.c`。
- v8.1 直接固定返回 `MT7992_SKU_BE7200_MT7975_MT7979`（0x1），注释说明原因是 strap 寄存器读取不稳定导致 BE6500/BE7200 双值。
- 原 `mt_hwifi` 逻辑读取 `MT7992_CBTOP_GPIO_ADIE_STRAP_ADDR`（0x700056F0）判断单/双 A-Die、组合类型、ADIE1 chip_id，再区分 6 种 SKU（BE7200/BE6500/BE5040 等）。
- 该 SKU 值被 `is_cal_free_ic`（行 926）、`cal_free_data_get`（行 1040）、`mt7992_get_default_bin_image_file`（行 3831）、`mt7992_testmode_get_chip_info`（行 13075）使用。
- v8.1 会强制加载 `/lib/firmware/MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin` 并校验 ADIE0=7975、ADIE1=7979 的 efuse 偏移。

### 影响

影响 7230v2 启动时加载哪份 EEPROM/二进制校准文件；硬编码正确则实机正常，若硬件 strap 实际为 BE6500 则会上错固件。

### 后续动作

实机验证时通过 `dmesg | grep "SKU:"` 确认输出为 `MT7992-BE7200-7975-7979 (forced for TL-7DR7230 v2)`，并确认 `/lib/firmware/MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin` 已打包进固件。

---

## 4. `mt_wifi7/src/mt_wifi/profiles/mt7992/map_mt7992.dbdc.{b0,b1}.dat`

### 关键路径

- `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/mt7992/map_mt7992.dbdc.b0.dat`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/mt7992/map_mt7992.dbdc.b1.dat`
- 主 AP 模板：`package/mtk/drivers/wifi-profile/files/mt7992/mt7992.b0.dat` / `mt7992.b1.dat`

### 关键事实

MAP/EasyMesh 专用模板与主 AP 模板的核心差异：

| 字段 | MAP 模板 | 主 AP 模板 |
|---|---|---|
| `MapMode` | 1 | 0 |
| `DBDC_MODE` | 1 | 0 |
| `WHNAT` | 0 | 字段缺失（默认启用） |
| `AuthMode` | `OPEN;OPEN;OPEN;OPEN` | `WPA2PSKWPA3PSK;OPEN` 等 |
| `EncrypType` | `NONE;NONE;NONE;NONE` | `AES;NONE` 等 |
| `WirelessMode` | 16/17 | 22/23 |
| `EHT_*` / `MLREnable` / `MldGroup` / `RROSupport` 等 Wi-Fi 7 字段 | **全部缺失** | 大量存在 |

- 当前 7230v2 打包的是主 AP 模板，`map_mt7992.dbdc.*` 不被 `l1profile` 引用，也不复制到 `/etc/wireless/mediatek/`。

### 影响

不影响 v8.1 编译/刷机/实机验证。

### 后续动作

如果后续计划开启 EasyMesh + Wi-Fi 7，需要把主模板的 Wi-Fi 7 字段迁移到 MAP 模板；否则无需处理。

---

## 5. `mt_wifi7/config.in` 第 1-440 / 500-1304 行

### 关键路径

- `package/mtk/drivers/mt_wifi7/config.in`（1304 行）
- `package/mtk/drivers/mt_wifi7/Makefile:336-338`（作为 Kconfig 源引入）
- `package/mtk/drivers/mt_wifi7/Makefile:376`（编译宏传给内核模块）

### 关键事实

- **6G_AFC_SUPPORT**（行 254-257）：默认 `n`，TL-7DR7230 v2（BE7200 2.4G+5G）无意义。
- **UNIFIED_COUNTRY_CONFIG_SUPPORT**（行 1255-1257）：默认 `y` 且已启用，但 `src/mt_wifi/` 全树无 `#ifdef` 引用，当前是惰性宏。
- **PROFILING_SUPPORT**（行 1238-1240）：默认 `n`，已禁用；**必须保持 n**，否则 Makefile 会用源码树 `profiles/mt7992/*` 覆盖 wifi-profile 的模板。
- **WHNAT_SUPPORT**（行 458-463）：默认 `n`，但当前 `.config` 为 `=m`；决定硬件 NAT/WHNAT 是否编入 `mt_wifi.ko`。

### 影响

当前 `.config` 状态正确，不影响 v8.1 编译/刷机/实机验证。

### 后续动作

menuconfig 时避免误开 `PROFILING_SUPPORT` 和 `SEL_DUAL_BAND_SUPPORT`。

---

## 6. `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v2.dts` 的 `mediatek,mtk-wed` 节点

### 关键路径

- `target/linux/mediatek/files-6.6/arch/arm64/boot/dts/mediatek/mt7988a.dtsi:1263-1303`
- `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v2.dts` → `mt7988d-tplink-tl-7dr7230-v1.dts` → `mt7988d-tplink-tl-7dr-common.dtsi`
- `mt7988d-tplink-tl-7dr-common.dtsi:343-345`（`&wbsys` 被 `status = "disabled"`）

### 关键事实

- `mediatek,mt7988-wed` 节点定义在 `mt7988a.dtsi`，phandle 为 `wed0`/`wed1`/`wed2`（基址 `0x15010000`/`0x15012000`/`0x15014000`），无版本/能力字段。
- 以太网节点通过 `mediatek,wed = <&wed0>, <&wed1>, <&wed2>` 引用 WED。
- `package/mtk/drivers/mt_wifi7/src/wlan_hwifi/bus/mtk_wed.c` 中的 `mtk_wed.ko` 是 WARP 客户端总线封装，调用 `mtk_bus_driver_register(&wed_bus)`。
- 真正绑定 DTS `mediatek,mt7988-wed` 的是上游内核 `drivers/net/ethernet/mediatek/mtk_wed.c`，由补丁 `target/linux/mediatek/patches-6.6/999-3056-mtk-wed-add-mt7992-hw-path-support.patch` 增加 mt7992 双 RX ring 与 AMSDU 流控兼容。

### 影响

节点已存在、驱动已通过补丁适配 mt7992，无需额外修改。

### 后续动作

无。

---

## 7. `luci-app-mtk` 中 `inspect.lua`、`shuci.lua`

### 关键路径

- `package/mtk/applications/luci-app-mtk/root/usr/lib/lua/inspect.lua`（337 行）
- `package/mtk/applications/luci-app-mtk/root/usr/lib/lua/shuci.lua`（130 行）
- `package/mtk/applications/luci-app-mtk/luasrc/model/cbi/mtk_wifi.lua:19`（`inspect` 被 require）
- `package/mtk/applications/luci-app-mtk/luasrc/model/cbi/mtk_wifi.lua:1699/1729`（`shuci` 仅在 `dat2uci`/`uci2dat` 内 require）

### 关键事实

- `inspect` 是 kikito 3.1.0 调试 pretty-printer，被 `mtkwifi.lua:19` 顶层 require，`save_profile()` 行 220 活跃调用。
- `shuci` 是自定义 UCI ↔ Lua table 转换器，仅在 `dat2uci()`/`uci2dat()` 函数内 require；这两个函数没有其他代码调用，因此 `shuci.lua` 是**半死代码**。
- 两文件都会被打包进 `luci-app-mtk` ipk。

### 影响

不影响 v8.1 编译/刷机/实机验证。

### 后续动作

可选删除 `shuci.lua` 及 `mtkwifi.lua` 中 `dat2uci`/`uci2dat` 包装函数以减少固件体积，但非必须。

---

## 8. `mt_wifi7/src/wlan_hwifi/scripts/hostapd.conf`

### 关键路径

- `package/mtk/drivers/mt_wifi7/src/wlan_hwifi/scripts/hostapd.conf`（2020 行）
- `package/mtk/applications/luci-app-mtk/luasrc/model/cbi/mtk_wifi.lua:103`（调用 `8021xd`）

### 关键事实

- 该文件是一份**静态参考模板**，不是运行时实际使用的 hostapd 配置。
- `mtwifi.lua`/`quick_setting.lua` 并不生成 hostapd.conf，而是通过 **iwpriv + 8021xd** 直接配置驱动。
- `mt_wifi7/Makefile` 没有把 `wlan_hwifi/scripts/` 目录安装到 rootfs，因此 **该 hostapd.conf 不会被打包进固件**。

### 影响

不影响 v8.1 编译/刷机/实机验证。

### 后续动作

如需调试 hostapd 路径，需关注 `/etc/hostapd/hostapd-minimal.conf` 的来源，而非本模板。

---

## 9. `wifi-profile` 与 `mt_wifi7/profiles` 完整 diff

### 关键路径

- `package/mtk/drivers/wifi-profile/files/mt7992/mt7992.b0.dat`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/mt7992/mt7992.b0.2g.dat`

### 关键事实

- `mt_wifi7` 的 `profiles/mt7992/` 下没有 `mt7992.b0.dat`，最接近的同频段文件是 `mt7992.b0.2g.dat`。
- 差异字段表：

| 字段 | wifi-profile (b0.dat) | mt_wifi7 (b0.2g.dat) |
|---|---|---|
| `BssidNum` | 4 | 2 |
| `ApEnable` | `1;1` | 无 |
| `SSID1` | `AP_MTK_MT7992_5040_2G` | `AP_MTK_MT7992_2G_SEL` |
| `SSID2` | `AP_MTK_MT7992_5040_2G_2` | `AP_MTK_MT7992_2G_2_SEL` |
| `PpOfdmaDlEnable` 等 | 有 | 无 |
| `MLREnable` / `MLRVersion` | `1` / `2` | 无 |

- 7230v2 默认由 `wifi-profile` 包安装 `/etc/wireless/mediatek/mt7992.b0.dat`。

### 影响

不直接影响 v8.1。`mt_wifi7` 的 profiling 模板仅在 `CONFIG_MTK_WIFI7_PROFILING_SUPPORT=y` 时才会覆盖安装，当前未启用。

### 后续动作

如需对齐上游行为，可评估是否把 `MLREnable=1;MLRVersion=2` 或 `BssidNum` 等差异同步到 `wifi-profile` 的 2.4G 模板。

---

## 10. 实机第二轮诊断块 2-6

### 关键路径

- `/home/rz/桌面/diag-7230-round2.txt`（236 行）

### 关键事实

| 块 | 行号 | 目的 | 主要命令 |
|---|---|---|---|
| 块 2 | 45-77 | 验证 `BSSColorValue` 驱动真实生效值 | `grep -i bsscolor` 查 dat；`iwpriv ra0/rai0 show bss_color/get_bss_color/heinfo/bsscolorinfo`；现场 `set BSSColorValue=24` |
| 块 3 | 80-109 | 内核模块与加速链路 | `lsmod`；查找 `mt_whnat/mtfwd/mtk_warp/mt_wifi/mtk_wed/*hnat*`；读 `/sys/kernel/debug/hnat/`、`/sys/kernel/debug/mtk_wed*`、`bridge link` |
| 块 4 | 112-150 | e2p / firmware / l1profile | 列 `/lib/firmware/`；dump EEPROM 文件 MAC 偏移；读 `l1profile.dat`、`/proc/mtd`、factory 偏移 `0x1e001c`；抓取三道 e2p 脚本及其日志 |
| 块 5 | 153-186 | iwpriv 全清单 + 加密 + 多 VAP MAC | `iwpriv ra0/rai0` 前 200 行；`show stainfo/ce/akmmap/cipher/security`；现场试 `EncrypType=GCMP256/GCMP128/TKIPAES/AES`；`ip link show` 多 VAP；`iwpriv e2p` 读前 16 字 |
| 块 6 | 189-235 | UCI 字段名实验（会改配置） | 快照后：A) `uci set wireless.MT7992_1_1.bss_color=20`；B) 删除 `bss_color`，改 `he_bss_color=30`；C) 手动 `set BSSColorValue=33` 后再 reload |

- 块 6 每次 `wifi reload` 会断流 5-10 秒，且 UCI 修改不复原。

### 影响

不影响 v8.1 编译/刷机/实机验证。本文件仅为实机诊断命令清单，不修改仓库源码。

### 后续动作

实机刷机后按块 2-6 顺序执行（块 6 需用户授权）。

---

## 总结

| 项 | 是否影响 v8.1 编译 | 是否影响刷机 | 是否影响实机验证 | 后续动作 |
|---|---|---|---|---|
| 1 datconf C 源码 | 否 | 否 | 间接影响 dat 读写 | 检查 mtwifi_cfg 是否有字段需嵌入 `;` |
| 2 luci-app-mtk APCli UI | 否 | 否 | 否（已禁用 luci-app-mtk） | 无 |
| 3 mt7992.c SKU | 否 | 是（决定 EEPROM 加载） | 是 | 实机 `dmesg | grep SKU:` 验证 |
| 4 map_mt7992.dbdc.dat | 否 | 否 | 否（不打包） | 无 |
| 5 mt_wifi7 config.in | 否 | 否 | 否（当前配置正确） | 避免误开 PROFILING_SUPPORT |
| 6 DTS mtk-wed 节点 | 否 | 否 | 否（已适配） | 无 |
| 7 inspect.lua / shuci.lua | 否 | 否 | 否（luci-app-mtk 已禁用） | 可选删除冗余 |
| 8 hostapd.conf | 否 | 否 | 否（不打包） | 无 |
| 9 wifi-profile diff | 否 | 否 | 否（PROFILING 未启用） | 可选同步差异字段 |
| 10 实机第二轮诊断块 | 否 | 否 | 是（诊断清单） | 刷机后执行 |

**当前结论**：10 项未读内容中，真正需要在实机验证时关注的有 3 项：

1. `mt7992.c` 强制 SKU 为 BE7200 是否正确（块 3/块 4 可验证）
2. datconf 分号无转义是否会导致某个字段异常（块 5/块 6 可间接验证）
3. 实机第二轮诊断块 2-6 必须在刷机后执行
