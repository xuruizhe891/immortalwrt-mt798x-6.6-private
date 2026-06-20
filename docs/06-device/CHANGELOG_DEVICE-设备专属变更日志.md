# TL-7DR7230 v2 固件设备专属变更日志

> 生成时间：2026-06-13
> 基于仓库：immortalwrt-mt798x-6.6-mtwifi-0613
> 目标设备：TP-Link TL-7DR7230 v1/v2 (MT7988D + MT7992 BE7200)
> 当前版本：v7.3
>
> 本文件给出各版本设备侧核心变更摘要，详细变更见 `04-ENGINEERING_CHANGE_LOG`，问题排查见 `13-CORRECTION_LOG_v7.3`（历史版本已归档 `docs/archive/`）。

---

## v7.3 摘要

| 项目 | 内容 |
|------|------|
| 版本 | v7.3 |
| 日期 | 2026-06-13 |
| 核心修复 | 新增 `files/etc/opkg/distfeeds.conf`，从根文件系统直接禁用外部 ImmortalWrt 包源，防止 uci-defaults 执行前误升级；`99_disable-distfeeds` 仍保留作为备用 |
| 密码策略 | root 空密码（与 v7.2/v7.1/v7.0 一致） |
| 保留机制 | rootfs_data 自动创建 hook、镜像无签名、`apply-my-config.sh` 配置恢复脚本 |
| MT7988 固件 | 无更新的可直接替换公开二进制，v7.3 暂不替换 |
| 编译状态 | 2026-06-13 17:53 CST 增量编译成功 |
| 详细排查 | 见 [03-当前问题排查.md](../03-当前问题排查.md) |

---

## v7.2 摘要

| 项目 | 内容 |
|------|------|
| 版本 | v7.2 |
| 日期 | 2026-06-13 |
| 核心修复 | 5GHz 面板显示 `whnat`（无线硬件加速）开关；MT7988 WOCPU firmware 已调查（linux-firmware-20241110 不直接兼容，暂不替换）；feeds update 已完成 |
| 编译状态 | 2026-06-13 11:25 CST 全量编译成功 |
| 密码策略 | root 空密码（与 v7.1/v7.0 一致） |
| 保留机制 | rootfs_data 自动创建 hook、镜像无签名、`apply-my-config.sh` 配置恢复脚本 |
| MT7988 固件 | 无更新的可直接替换公开二进制，v7.2 暂不替换 |
| 详细排查 | 见 [12-CORRECTION_LOG_v7.2-v7.2问题排查.md](./archive/CORRECTION_LOG_v7.2-v7.2问题排查.md) |

---

## v7.1 摘要

| 项目 | 内容 |
|------|------|
| 版本 | v7.1 |
| 日期 | 2026-06-13 |
| 核心修复 | e2p 提取改为精确 `head -c`，避免文件大小不匹配导致驱动拒绝；修复 hotplug 顶层 `local` 关键字；hotplug 同步 patch fallback BIN；`wifi_e2p.init` 同步改用 `head -c`；l1profile 缺失时降级默认值 |
| 密码策略 | root 空密码（与 v7.0 一致） |
| 保留机制 | rootfs_data 自动创建 hook、镜像无签名、`apply-my-config.sh` 配置恢复脚本 |
| MT7988 固件 | 未找到更新的公开二进制，v7.1 暂不替换 |
| 详细排查 | 见 [11-CORRECTION_LOG_v7.1-v7.1问题排查.md](./archive/CORRECTION_LOG_v7.1-v7.1问题排查.md) |

---

## v7.0 摘要

| 项目 | 内容 |
|------|------|
| 版本 | v7.0 |
| 日期 | 2026-06-13 |
| 核心修复 | WiFi EEPROM (e2p) 提取 `dd bs` 过大导致失败，改为 `bs=4096` 分块读取；同时修复 hotplug fallback 脚本 |
| 密码策略 | root 空密码；`package/base-files/files/etc/shadow` 和 `files/etc/shadow` 同时保留 |
| 保留机制 | rootfs_data 自动创建 hook、镜像无签名、`apply-my-config.sh` 配置恢复脚本 |
| MT7988 固件 | 调查上游/官方 feeds/linux-firmware，未找到更新的公开二进制，v7.0 暂不替换 |
| 详细排查 | 见 [10-CORRECTION_LOG_v7.0-v7.0问题排查.md](./archive/CORRECTION_LOG_v7.0-v7.0问题排查.md) |

---

## 一、修改文件总览

### 1.1 新增文件（untracked）

| 路径 | 说明 |
|------|------|
| `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr-common.dtsi` | TL-7DR 系列公共 DTSI，包含 7230 v1/v2 和 7250 v1 的公共定义 |
| `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v1.dts` | TL-7DR7230 v1 设备树 |
| `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v2.dts` | TL-7DR7230 v2 设备树（继承 v1.dts，只覆盖 LED GPIO） |
| `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7250-v1.dts` | TL-7DR7250 v1 设备树 |
| `package/boot/uboot-mediatek/patches/472-add-tplink_tl-7dr72x0.patch` | U-Boot patch：增加 7DR7230 v1/v2 和 7DR7250 v1 的 defconfig 与 env |
| `target/linux/mediatek/patches-6.6/340-mtd-spinand-Support-dosilicon.patch` | 替代被删除的 Fidelix patch，支持 dosilicon SPI-NAND |

### 1.2 修改文件（git tracked，已改动）

| 路径 | 说明 |
|------|------|
| `include/version.mk` | 版本号默认改为 V4 |
| `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_nf_hook.c` | HNAT NULL 指针解引用修复（2 处） |
| `target/linux/mediatek/filogic_a73/base-files/etc/board.d/01_leds` | 增加 7DR7230 v1/v2 的 LED 配置 |
| `target/linux/mediatek/filogic_a73/base-files/etc/board.d/02_network` | 增加 7DR7230 v1/v2 的网络接口配置 + 默认 root 密码 admin |
| `target/linux/mediatek/filogic_a73/base-files/lib/preinit/04_set_netdev_label` | 增加 netdev label 设置 |
| `target/linux/mediatek/filogic_a73/base-files/lib/upgrade/platform.sh` | 增加 sysupgrade 支持 |
| `target/linux/mediatek/filogic/base-files/etc/board.d/01_leds` | filogic 子目标的 LED 配置同步 + 修复 v1 pattern 续行符 |
| `target/linux/mediatek/filogic/base-files/etc/board.d/02_network` | filogic 子目标的网络配置同步 + 修复 setup_macs 中 v1/v2 错误代码 + 修复 v1 pattern 续行符 |
| `target/linux/mediatek/filogic/base-files/lib/upgrade/platform.sh` | filogic 子目标的升级脚本同步 |
| `target/linux/mediatek/image/filogic_a73.mk` | 新增 7DR7230 v1/v2 镜像构建规则，重构 common 模板 |
| `target/linux/mediatek/image/filogic.mk` | filogic 子目标镜像规则微调 |
| `target/linux/mediatek/filogic_a73/config-6.6` | 内核配置调整 |
| `target/linux/mediatek/filogic_a73/target.mk` | 子目标定义调整 |
| `package/boot/uboot-mediatek/Makefile` | U-Boot Makefile 增加 7DR7230 构建目标 |
| `package/mtk/drivers/mt_wifi7/files/wifi_e2p.init` | WiFi eeprom 初始化调整 |
| `target/linux/mediatek/patches-6.6/9993.patch` | 内核 patch 微调 |

### 1.3 删除文件

| 路径 | 说明 |
|------|------|
| `target/linux/mediatek/patches-6.6/340-mtd-spinand-Add-support-for-the-Fidelix-FM35X1GA.patch` | 原 Fidelix FM35X1GA SPI-NAND 支持 patch 已删除，由 dosilicon patch 替代 |

---

## 二、关键修改详解

### 2.1 mt7988d thermal cooling-maps 编译错误修复

**问题描述**：
`mt7988d-tplink-tl-7dr-common.dtsi` 中 `/delete-node/ cpu@3;` 删除了 `cpu3`，但继承自 `mt7988a.dtsi` 的 `/thermal-zones/cpu-thermal/cooling-maps/cpu-active-hot` 仍然引用 `&cpu3`，导致 DTC 编译报错：

```
ERROR (phandle_references): /thermal-zones/cpu-thermal/cooling-maps/cpu-active-hot:
Reference to non-existent node or label "cpu3"
```

**修复内容**：
在 `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr-common.dtsi` 中增加 `&cpu_thermal` 覆盖，仅保留 cpu0/cpu1/cpu2 的引用。

**验证结果**：`make target/linux/install` 成功通过，v2 固件镜像已生成。

---

### 2.2 HNAT NULL 指针解引用修复

**问题描述**：
在 DSA 模式下，当 `br-lan` 不存在或没有 up 的子接口时，`ppd_dev_setting()` 未设置 `hnat_priv->g_ppdev` 和 `ppd_dev`。后续 `pr_info` 直接访问成员，导致内核 panic。

**修复内容**：
1. `ppd_dev_setting()` 末尾增加 NULL 检查后再打印
2. `do_hnat_mape_w2l_fast()` 中增加 `g_ppdev` 为 NULL 时直接返回 `-1`，避免赋值给 `skb->dev` 后调用 `dev_queue_xmit`

**影响**：修复在修改 LAN IP 或切换桥接模式时可能触发的 HNAT 崩溃。

---

### 2.3 版本号与默认密码

**版本号**：`include/version.mk` 中 `VERSION_NUMBER` 默认改为 `V4`

**默认 root 密码**：`filogic_a73/base-files/etc/board.d/02_network` 中增加 `ucidef_set_root_password_plain "admin"`

---

### 2.4 LED 与网络配置

**LED 配置**：
- LAN1–LAN4：`mt7530-0:03` ~ `mt7530-0:00`（green:lan）
- WAN：`mdio-bus:0f:green:wan`
- v2 状态灯：green pio 54 active-low，red pio 28 active-low

**网络配置**：`lan1–lan4` 为 LAN，`wan` 为 WAN，MAC 从 factory 分区 `0x1e001c` 读取。

---

### 2.5 wpad-openssl 缺失修复（模块检查中发现）

**问题**：`.config` 中未包含 `wpad-openssl`，尽管 `filogic_a73/target.mk` 将其列为默认包。

**修复**：手动在 `.config` 中增加 `CONFIG_PACKAGE_wpad-openssl=y`，并执行 `make oldconfig` + `make defconfig` 同步。

**说明**：`wpad-openssl` 提供 WPA3/EAP 等无线认证功能；基础 AP 功能由 `mtwifi-cfg` + `luci-app-mtwifi-cfg` 管理，不强制依赖 wpad。

---

### 2.6 filogic 子目标残留代码清理（模块检查中发现）

**问题 1**：`filogic/base-files/etc/board.d/01_leds` 中 `tplink,tl-7dr7230-v1|` 后缺少 `\` 续行符，导致 pattern 写法不规范。

**修复**：补全 `\` 续行符。

**问题 2**：`filogic/base-files/etc/board.d/02_network` 中 `mediatek_setup_macs()` 对 v1/v2 错误调用了 `ucidef_set_interfaces_lan_wan`，且破坏了 `mercusys,mr90x-v1` 的原有 case 结构。

**修复**：从 `mediatek_setup_macs()` 中删除 v1/v2 的 case，恢复 `mercusys,mr90x-v1|\` 与 `tplink,re6000xd)` 的关联；同时在 `mediatek_setup_interfaces()` 中将 `wan` 加引号改为 `"wan"`。

---

### 2.7 U-Boot TFTP 默认文件名说明

**发现**：U-Boot env 中的 `bootfile`/`bootfile_upg` 等使用 `filogic` 前缀（如 `immortalwrt-mediatek-filogic-tplink_tl-7dr7230-v2-...`），而实际编译产出为 `filogic_a73` 前缀。

**结论**：不影响启动和 sysupgrade，仅在使用 U-Boot TFTP 默认文件名时可能需要手动修正。按用户要求暂不处理。

---

## 三、模块检查结果

| 模块 | 状态 | 说明 |
|------|------|------|
| 模块 1：DTS / 设备树 | 通过 | thermal、HNAT、LED、PCIe、SPI-NAND 均已确认正确 |
| 模块 2：HNAT 驱动 | 通过 | 2 处 NULL 修复已应用，WAN/LAN 配置无需修改 |
| 模块 3：WiFi7 / mtwifi | 通过 | `mtwifi-cfg` + `luci-app-mtwifi-cfg` 已启用，EEPROM/MAC fixup 已完成 |
| 模块 4：LED / 网络 / base-files | 通过 | filogic_a73 配置正确；filogic 残留代码已清理 |
| 模块 5：U-Boot / image build | 通过 | v2 使用 ddr3 preloader，镜像规则正确 |
| 模块 6：SPI-NAND / 内核 config | 通过 | DSA、MT7530、SPI-NAND、UBI、HNAT 内核配置均正确；`wpad-openssl` 已补全 |
| 模块 7：版本号 / 密码 | 通过 | V4 + admin 已确认 |

---

## 四、当前编译状态（v7.3）

**已通过**：v7.3 增量编译（基于 v7.2 全量编译）。

**已生成 v2 镜像**（路径 `bin/targets/mediatek/filogic_a73/`）：
- `immortalwrt-v7.3-r184-1301e9b8a1-mediatek-filogic_a73-tplink_tl-7dr7230-v2-squashfs-sysupgrade.itb`
- `immortalwrt-v7.3-r184-1301e9b8a1-mediatek-filogic_a73-tplink_tl-7dr7230-v2-initramfs-recovery.itb`
- `immortalwrt-v7.3-r184-1301e9b8a1-mediatek-filogic_a73-tplink_tl-7dr7230-v2-preloader.bin`
- `immortalwrt-v7.3-r184-1301e9b8a1-mediatek-filogic_a73-tplink_tl-7dr7230-v2-bl31-uboot.fip`

镜像签名已取消（`make target/install BUILD_KEY=`），避免网页 sysupgrade 校验失败。

---

## 五、待验证项（用户决定暂不刷机）

1. **LED 状态灯**：v2 的 green/red 状态灯 GPIO 极性。
2. **LAN/WAN 指示灯**：`mt7530-0:0x` 和 `mdio-bus:0f` 映射。
3. **HNAT 稳定性**：修改 LAN IP、切换桥接模式、热插拔网线时是否 panic。
4. **WiFi 7 (mt7992)**：PCIe、固件加载、2.4G/5G 扫描、e2p MAC 正确性。
5. **2.5G WAN**：内部 2.5G PHY 协商和 LED。
6. **root 密码**：首次启动后 SSH/LuCI 使用 root/空密码登录。
7. **5GHz `whnat` 面板**：无线高级设置出现"无线硬件加速"开关。
8. **distfeeds 禁用**：`/etc/opkg/distfeeds.conf` 出厂即无官方源 URL。

---

## 六、如何查看本次所有改动

```bash
# 相对于上游 merge base 的修改
git diff --stat 1301e9b8a1..HEAD

# 实际存在的 overlay 文件（被 .gitignore 忽略）
find files -type f | sort

# untracked 新增文件
git ls-files --others --exclude-standard
```
