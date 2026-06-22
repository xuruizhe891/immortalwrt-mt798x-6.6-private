# N13: 编译/刷机/实机验证关键代码路径

> 2026-06-23 会话产物。
> 来源：主 agent 直接阅读源码 + 2 个 explore agent 调查结果 + 1 个误报纠正。
> 目的：记录影响编译、刷机、实机验证的关键代码路径，为未来排障提供索引。

---

## 1. sysupgrade/recovery 镜像构建与校验

### 镜像定义

**文件**：`target/linux/mediatek/image/filogic_a73.mk` 第 307-345 行

TL-7DR7230 v2 镜像定义（`Device/tplink_tl-7dr-common` + `Device/tplink_tl-7dr7230-v2`）：

| 产物 | 构建命令 | 说明 |
|---|---|---|
| `sysupgrade.itb` | `append-kernel \| fit gzip <dtb> external-with-rootfs \| append-metadata` | 升级镜像，kernel gzip 压缩，rootfs 外置 |
| `-recovery.itb` | `kernel-bin \| lzma \| fit lzma <dtb> with-initrd \| pad-to 64k` | 恢复镜像，kernel lzma 压缩，含 initrd |
| `preloader.bin` | `mt7988-bl2 spim-nand-ddr3` | BL2 预加载器（v2 专用 DDR3） |
| `bl31-uboot.fip` | `mt7988-bl31-uboot tplink_tl-7dr7230-v2` | BL31 + U-Boot FIP |

关键配置：
- `KERNEL_IN_UBI := 1`：内核打包到 UBI 卷
- `UBOOTENV_IN_UBI := 1`：U-Boot 环境也打包到 UBI
- `UBINIZE_OPTS := -E 5`：UBI 预留 5 个 PEB 用于坏块管理
- `BLOCKSIZE := 128k` / `PAGESIZE := 2048`：SPI NAND 页面参数

### sysupgrade 校验

**文件**：`target/linux/mediatek/filogic_a73/base-files/lib/upgrade/platform.sh`

- `REQUIRE_IMAGE_METADATA=1`：强制要求镜像元数据
- `platform_check_image()`：只检查 FIT magic `0xd00dfeed`（第 75 行），不做板名校验
- `platform_do_upgrade()`：TL-7DR7230 v2 走 `fit_do_upgrade()`（第 39 行）

### fit_do_upgrade 流程

**文件**：`package/utils/fitblk/files/fit.sh`

1. `export_fitblk_bootdev()`：从设备树 `chosen/rootdisk` 确定启动方式
   - 遍历 `/sys/class/mtd/mtd*/of_node/volumes/*/phandle` 匹配 rootdisk phandle
   - 匹配到 UBI 卷 → `CI_METHOD="ubi"` + `CI_UBIPART` + `CI_KERNPART`
   - 匹配到 MTD 分区 → `CI_METHOD="default"` + `PART_NAME`
   - 匹配到 block 设备 → `CI_METHOD="emmc"` + `EMMC_KERN_DEV`
2. `fitblk /dev/fit0` / `fitblk /dev/fitrw`：通知 fitblk 驱动解锁写保护
3. 根据 `CI_METHOD` 分发：TL-7DR7230 v2（SPI NAND + UBI）走 `nand_do_upgrade()`

**影响**：sysupgrade 只检查 FIT magic，不校验板名。如果刷错设备的镜像，只要 FIT magic 正确就会尝试写入，可能变砖。recovery 镜像不经过 sysupgrade 校验，直接由 U-Boot 加载。

---

## 2. EEPROM（e2p）加载链路

### 三道脚本执行顺序

| 顺序 | 脚本 | 路径 | 触发时机 | 实际生效 |
|---|---|---|---|---|
| 1 | preinit hook | `/lib/preinit/85_wifi_e2p` | preinit_main 阶段（所有 init.d 之前） | 是 |
| 2 | init.d | `/etc/init.d/wifi_e2p` (START=07) | kmodloader(START=10) 之前 | 否（文件已存在则跳过） |
| 3 | hotplug | `/etc/hotplug.d/firmware/10-mt7992-e2p` | 内核 request_firmware("e2p") 失败时 | 否（兜底） |

### preinit hook 逻辑

**文件**：`target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p`（131 行）

1. 检查 board_name 为 `tplink,tl-7dr7230-v2` 或 `tplink,tl-7dr7230-v1`
2. 从 `/etc/wireless/l1profile.dat` 解析 EEPROM_name/offset/size，默认 `e2p`/`0x0`/`0x15c800`
3. 如果 `/lib/firmware/e2p` 已存在则跳过
4. 用 `head -c 1427456` 从 factory mtd 分区提取 e2p
5. 从 factory 偏移 `0x1e001c` 读取真实 MAC（6 字节）
6. patch e2p 偏移 `0x04`（band0 MAC）和 `0x0a`（band1 MAC = base+1）
7. 同时 patch 三个 fallback BIN 文件的 MAC

### l1profile.dat 路径

**文件**：`package/mtk/drivers/wifi-profile/Makefile` 第 178、191-193 行

- 模板安装到 `/etc/wireless/mediatek/l1profile.dat`
- 然后 `mv` 到 `/etc/wireless/l1profile.dat`（驱动实际读取的位置）
- `/etc/wireless/mediatek/l1profile.dat` 安装后为空（被 mv 移走）

**实机日志中 `cat /etc/wireless/mediatek/l1profile.dat` 为空是正常的。** 驱动读取的是 `/etc/wireless/l1profile.dat`。

### 驱动加载 EEPROM 的 fallback 链

**文件**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/rt_profile.c` 第 837-857 行

1. `load_dev_l1profile()` 读取 `/etc/wireless/l1profile.dat`
2. 如果文件缺失 → 使用编译时嵌入的 `l1profile_default`（`l1profile.h`）
3. `E2pAccessMode = E2P_FLASH_MODE` → `flash_bin_read()` → `request_firmware("e2p")`
4. 如果 e2p 校验失败 → `rtmp_ee_flash_reset()` → 加载默认 BIN 文件

### factory 分区 MAC 偏移

**文件**：`target/linux/mediatek/dts/mt7988d-tplink-tl-7dr-common.dtsi` 第 286-305 行

```dts
factory: partition@180000 {
    label = "factory";
    reg = <0x180000 0x400000>;
    nvmem-layout {
        eeprom_factory_0: eeprom@0 { reg = <0x0 0x10000>; };
        macaddr_factory_1e001c: eeprom@1e001c {
            compatible = "mac-base";
            reg = <0x1e001c 0x6>;
            #nvmem-cell-cells = <1>;
        };
    };
};
```

`0x1e001c` 是 TP-Link 出厂烧录基础 MAC 的偏移。DTS 中 gmac0/gmac1 和 WiFi band0/band1 通过 nvmem 引用同一 MAC 源。

---

## 3. SKU 硬编码修改

### mt7992.c 差异

**文件**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c` 第 810-822 行

`mt_wifi7` 版本（我们使用的）与 `mt_hwifi` 版本（上游原始）的差异：

- **mt_hwifi（原始）**：`mt7992_get_sku_decision()` 读取硬件 ADIE strap 寄存器和 chip_id 自动判断 SKU
- **mt_wifi7（我们的）**：直接返回 `MT7992_SKU_BE7200_MT7975_MT7979`，跳过所有硬件检测

修改原因（注释记录）：strap 寄存器读取不稳定，导致 BE6500/BE7200 双值。

### 影响

- SKU 硬编码影响默认 BIN 文件选择：`mt7992_get_default_bin_image_file()` 根据 SKU 返回 `/lib/firmware/MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin`
- 如果上游同步时丢失此 hunk，SKU 检测可能不稳定
- 注释标注 `protect: merge=ours`，提醒合并时保留

### 默认 BIN 路径定义

**文件**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/include/chip/mt7992.h`

| 宏 | 路径 |
|---|---|
| `MT7992_EEPROM_7200_7975_7979_FILE_PATH` | `/lib/firmware/MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin` |
| `MT7992_EEPROM_DEFAULT_FILE_PATH` | `/lib/firmware/MT7992_EEPROM.bin` |

---

## 4. HNAT debugfs 使用方式

### hnat_setting 和 qos_toggle 读取为空的原因

**文件**：`target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_debugfs.c`

`__hnat_setting_read()`（第 1932 行）和 `hnat_qos_toggle_read()`（第 2526 行）使用 `pr_info()` 输出到 dmesg，而不是 `seq_printf()` 输出到 seq_file。

**正确查看方式**：
1. `cat /sys/kernel/debug/hnat/hnat_setting` → 触发 read
2. `dmesg | tail` → 查看实际输出

`qos_toggle` 同理：`cat` 后 `dmesg | tail` 查看 HQoS 状态。

### HNAT 节点注入

HNAT 节点不在原始 DTS 中，通过补丁 `target/linux/mediatek/patches-6.6/9991-dsa-hnat.patch` 注入：

```dts
hnat: hnat@15000000 {
    compatible = "mediatek,mtk-hnat_v5";
    mtketh-wan = "wan";
    mtketh-lan = "lan";
    mtketh-lan2 = "eth2";
    mtketh-max-gmac = <3>;
    mtketh-ppe-num = <3>;
    ext-devices-prefix = "usb","wwan","rmnet","eth3","eth4","phy";
};
```

v1 DTS 覆盖了 `mtketh-wan` 为 `"wan"`（v1 用 wan 口，common 模板用 eth1）。

---

## 5. WED/WARP 加速链路

### DTS 补丁 9993 替换 WED 节点

**文件**：`target/linux/mediatek/patches-6.6/9993.patch`

补丁 9993 对 `mt7988a.dtsi` 做了关键替换：

| 原始 DTS | 补丁后 DTS |
|---|---|
| `wed0`/`wed1`/`wed2` 三个独立节点 | `wed`/`wed2`/`wed3` 三个节点 |
| `compatible = "mediatek,mt7988-wed"` | `compatible = "mediatek,wed"` / `"mediatek,wed2"` / `"mediatek,wed3"` |
| 无 `wed_num` 属性 | `wed_num = <3>` |
| 无 `pci_slot_map` 属性 | `pci_slot_map = <0>, <1>, <2>` |
| `mediatek,wed = <&wed0>, <&wed1>, <&wed2>` | `mediatek,wed = <&wed>` |

**WARP 驱动期望的 compatible**（`warp_mtk.h` 第 29-37 行）：
- `WED_DEV_NODE` = `"mediatek,wed"`（用于 `wed_get_entry_num()`）
- `WED0_DEV_NODE` = `"mediatek,wed"` / `WED1_DEV_NODE` = `"mediatek,wed2"` / `WED2_DEV_NODE` = `"mediatek,wed3"`（非 NEW_DTS_FORMAT 模式）

补丁后的 DTS compatible 与 WARP 驱动期望完全匹配。**不存在 compatible 不匹配问题。**

### WARP 调试接口

WARP 使用 procfs 而非 debugfs：
- 全局 proc 目录：`/proc/warp_ctrl/`（`warp_proc.c` 第 38 行 `PROC_ROOT_DIR = "warp_ctrl"`）
- `/sys/kernel/debug/mtk_wed*` 和 `warp*` 不存在是正常的

### 模块依赖链

```
mtkhnat (CONFIG_NET_MEDIATEK_HNAT=m)
  └── mtk_warp (kmod-warp)
        └── WARP 内部管理 WED 硬件 (wed.o 编译进 mtk_warp.ko)
        └── mtk_wed (kmod-mtk_wed, WiFi 与 WED 总线接口)
              └── mt_hwifi, mtk_pci
```

`mtk_wed` 模块的 used-by 为空是正常的——它通过 platform driver probe 动态绑定，不通过符号依赖。

### WHNAT 和 warp_proxy 未编译

**文件**：`package/mtk/drivers/mt_hwifi/src/mt_wifi/os/linux/plug_in/Makefile` 第 6-12 行

`warp_proxy/` 和 `whnat/` 两个子目录的 `obj-$(CONFIG_WHNAT_SUPPORT)` 被注释掉，不会编译。

---

## 6. 实机验证待查项汇总

| 待验证项 | 验证方法 | 预期结果 | 源码依据 |
|---|---|---|---|
| sysupgrade 正常升级 | `sysupgrade -n /tmp/sysupgrade.itb` | 成功写入 UBI 并重启 | `fit_do_upgrade` → `nand_do_upgrade` |
| recovery 模式启动 | U-Boot 选择 recovery.itb | 正常启动 initramfs | U-Boot env `bootfile=...recovery.itb` |
| BSS Color UCI→dat 映射 | 设 `he_bss_color=24` 后 `wifi reload`，检查 dat | `BSSColorValue=24` | `mtwifi_cfg` 行 596-598 |
| iwpriv show colorinfo | `iwpriv ra0 show colorinfo` | 输出 BSS Color 信息 | `ap_cfg.c:2850` |
| iwpriv show ser | `iwpriv ra0 show ser` | 输出 SER 状态 | `ap_cfg.c:2902`，`ERR_RECOVERY` 已启用 |
| HNAT 加速生效 | `cat /sys/kernel/debug/hnat/hnat_setting && dmesg \| tail` | dmesg 中有 PPE CR dump | `hnat_debugfs.c:1932` 用 `pr_info` |
| WARP procfs | `ls /proc/warp_ctrl/` | 有条目 | `warp_proc.c:1927` |
| e2p MAC 正确 | `iwpriv ra0 e2p 4` 和 `iwpriv ra0 e2p a` | 与 factory 0x1e001c 一致 | preinit hook patch |
| SKU 硬编码 | `dmesg \| grep SKU` | "BE7200-7975-7979 (forced)" | `mt7992.c:820-821` |
| bootdelay 3 秒 | 启动时 U-Boot 等待 3 秒 | 可中断进入 U-Boot 菜单 | U-Boot env `bootdelay=3` |

---

## 7. U-Boot 启动流程

### U-Boot env 关键变量

**文件**：`package/boot/uboot-mediatek/patches/472-add-tplink_tl-7dr72x0.patch` 第 314-369 行（v2 env）

| 变量 | 值 | 说明 |
|---|---|---|
| `bootdelay` | `3` | 启动等待 3 秒，可中断进入菜单 |
| `bootcmd` | `if pstore check ; then run boot_recovery ; else run boot_ubi ; fi` | 有 pstore 记录则走 recovery，否则走 UBI 生产分区 |
| `bootargs` | `console=ttyS0,115200n1 pci=pcie_bus_perf root=/dev/fit0 rootwait ubi.block=0,fit` | 内核命令行 |
| `bootfile` | `immortalwrt-...-v2-initramfs-recovery.itb` | TFTP recovery 文件名 |
| `bootfile_upg` | `immortalwrt-...-v2-squashfs-sysupgrade.itb` | TFTP 升级文件名 |

### 启动流程

```
上电 → BL2 → BL31+U-Boot FIP
  ↓
bootdelay 3 秒（可中断进 bootmenu）
  ↓
bootcmd: pstore check
  ├─ 有 pstore → boot_recovery（从 UBI recovery 卷启动 initramfs）
  └─ 无 pstore → boot_ubi
       ├─ boot_production: ubi read fit → bootm $loadaddr#config-1
       └─ boot_recovery: ubi read recovery → bootm $loadaddr#config-1
```

### 首次启动流程

`_firstboot`（env 第 357 行 v2 对应行）：
1. `ethaddr_factory`：从 factory 分区 0x1e001c 读取 MAC
2. `_switch_to_menu`：设置 bootdelay=3，进入 bootmenu
3. `_init_env`：创建 UBI env 卷，saveenv
4. `boot_first`：检查 reset 按钮是否按下
   - 按下 → LED 红色 → TFTP recovery
   - 未按下 → bootmenu

### rootfs_data 自动创建

U-Boot env 中 `ubi_prepare_rootfs`（第 302 行 v1，v2 同）：
```
ubi_prepare_rootfs=if ubi check rootfs_data ; then else ... ubi create rootfs_data - dynamic ; fi
```

`ubi_read_production` 调用 `ubi_prepare_rootfs`——首次从 UBI 启动时自动创建 rootfs_data 卷。

OpenWrt 侧 `75_rootfs_prepare`（`target/linux/mediatek/filogic_a73/base-files/lib/preinit/75_rootfs_prepare`）定义了 `rootfs_create()` 但未注册到 boot_hook，实际不执行。rootfs_data 创建完全由 U-Boot 侧完成。

---

## 8. turboacc init.d 与 HNAT/WiFi 冲突

### stop_service 冲突

**文件**：`package/mtk/applications/luci-app-turboacc-mtk/root/etc/init.d/turboacc` 第 128-133 行

```sh
stop_service() {
    ifconfig rai0 down
    ifconfig ra0 down
    echo 0 > /sys/kernel/debug/hnat/hook_toggle
    stop
}
```

`stop_service()` 会强制 `ra0 down` / `rai0 down`，然后关闭 HNAT hook。如果 turboacc reload 时 mtwifi 正在运行，WiFi 接口会被强制 down，可能导致：
- 已连接的 STA 断开
- mtwifi 驱动状态不一致
- 后续 `wifi reload` 无法正常恢复

### start_service 中的 HNAT hook 切换

第 24-28 行：
```sh
echo 0 > /sys/kernel/debug/hnat/hook_toggle
echo 1 > /sys/kernel/debug/hnat/hook_toggle
```

先关再开 HNAT hook，相当于重置 HNAT 绑定表。如果 `fastpath != mediatek_hnat` 且 `mtkhnat` 已加载，则关闭 hook（第 26-28 行）。

### AP 模式陷阱

第 79-116 行有一段 AP 模式配置逻辑：如果 `fastpath_mh_eth_hnat_ap` 被设为有效 IPv4 地址，会：
- 删除 `network.wan` / `network.wwan` / `network.wan6`
- 修改 br-lan 端口（把 `eth0`/`eth1`/`wan` 中存在的加入）
- 修改 `lan.ipaddr` 为该 IPv4 地址
- 设置 `dhcp.lan.ignore=1`

**这段代码在正常路由模式下不应触发**（`fastpath_mh_eth_hnat_ap` 默认为空），但如果用户在 LuCI 中误设此字段，会导致网络配置被意外修改。

### uci-defaults 默认值

**文件**：`package/mtk/applications/luci-app-turboacc-mtk/root/etc/uci-defaults/turboacc`

首次启动时检测 `mtkhnat.ko` 存在则设置：
- `fastpath=mediatek_hnat`
- `fastpath_mh_eth_hnat=1`（HNAT hook 开启）
- `fastpath_mh_eth_hnat_v6=1`（IPv6 加速）
- `fastpath_mh_eth_hnat_bind_rate=30`（绑定速率阈值 30 包/秒）
- `fullcone=1`（NAT fullcone 模式）

---

## 9. 以太网接口名与 br-lan 构成

### DTS 接口命名

| DTS 节点 | `openwrt,netdev-name` | 内核接口名 | 连接 |
|---|---|---|---|
| `gmac0` | 未设置（默认） | `eth0` | 内部 switch trunk 口 |
| `gmac1` | `"wan"` | `wan` | 2.5G PHY（MT7988 内建） |
| `gsw_port0` | `"lan4"` | `lan4` | 物理网口 1 |
| `gsw_port1` | `"lan3"` | `lan3` | 物理网口 2 |
| `gsw_port2` | `"lan2"` | `lan2` | 物理网口 3 |
| `gsw_port3` | `"lan1"` | `lan1` | 物理网口 4 |

### 02_network 配置

**文件**：`target/linux/mediatek/filogic_a73/base-files/etc/board.d/02_network` 第 140-142 行

```sh
tplink,tl-7dr7230-v1|\
tplink,tl-7dr7230-v2)
    ucidef_set_interfaces_lan_wan "lan1 lan2 lan3 lan4" "wan"
```

- **br-lan** = `lan1 lan2 lan3 lan4`（4 个物理 LAN 口）
- **WAN** = `wan`（2.5G PHY）
- `eth0` 不在 br-lan 中（它是 switch trunk 口，由 DSA 管理）
- `ra0` / `rai0` 由 mtwifi 驱动通过 netifd 动态加入 br-lan

### HNAT 接口配置

**文件**：`target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v1.dts` 第 56-58 行

```dts
&hnat {
    mtketh-wan = "wan";
};
```

HNAT 的 `mtketh-wan` 覆盖为 `"wan"`（与 02_network 一致）。`mtketh-lan = "lan"` 和 `mtketh-lan2 = "eth2"` 来自补丁 9991 的默认值。

### eth0 在 br-lan 中的风险

正常配置下 `eth0` 不在 br-lan 中。但 turboacc init.d 的 AP 模式逻辑（第 79-107 行）会检测 `eth0` 是否存在并加入 br-lan。如果此逻辑被误触发，`eth0`（switch trunk 口）会直接加入 br-lan，与 DSA 框架冲突。
