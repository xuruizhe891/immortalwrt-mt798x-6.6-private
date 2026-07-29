# base-files 升级/启动/preinit/hotplug 精读

> 日期：2026-06-23
> 来源：代码阅读计划-24模块总览 第一层 1.3
> 文件：platform.sh, mtk_nand.sh, mtk_mmc.sh, 10_fix_eth_mac.sh, 05_fix-compat-version, bootcount, 10-mt7992-e2p, 11-mt76-caldata, 11_fix_wifi_mac, 05-wifi-migrate, 30-ext-devices-rps-setting (×2), 02_network, 及 board.d 全部文件、preinit 全部文件

## 1. 文件清单概览

| # | 文件路径 | 行数 | 职责 |
|---|---------|------|------|
| 1 | `lib/upgrade/platform.sh` | 118 | sysupgrade 入口：镜像校验、升级方式分发、配置拷贝 |
| 2 | `lib/upgrade/mtk_nand.sh` | 217 | MTK NAND/UBI 双启动 A/B 升级（FIT → UBI volume） |
| 3 | `lib/upgrade/mtk_mmc.sh` | 111 | MTK MMC/eMMC 双启动 A/B 升级（FIT → block device） |
| 4 | `lib/preinit/10_fix_eth_mac.sh` | 10 | 以太网 MAC 修复（**空壳**，无实际逻辑） |
| 5 | `etc/uci-defaults/05_fix-compat-version` | 8 | compat version 修复（**空壳**，无实际逻辑） |
| 6 | `etc/init.d/bootcount` | 12 | 启动计数（**空壳**，仅启动 telnetd） |
| 7 | `etc/hotplug.d/firmware/10-mt7992-e2p` | 91 | MT7992 EEPROM 热插拔加载（rz 自定义，CRITICAL） |
| 8 | `etc/hotplug.d/firmware/11-mt76-caldata` | 13 | caldata 加载（**空壳**，直接 exit 1） |
| 9 | `etc/hotplug.d/ieee80211/11_fix_wifi_mac` | 23 | WiFi MAC 修复（仅 BPI-R4 和 rev1.0-sp2） |
| 10 | `etc/hotplug.d/ieee80211/05-wifi-migrate` | 63 | WiFi 设备路径迁移（platform/→platform/soc/） |
| 11 | `etc/hotplug.d/usb/30-ext-devices-rps-setting` | 21 | USB/外部设备 RPS 设置 |
| 12 | `etc/hotplug.d/iface/30-ext-devices-rps-setting` | 21 | iface 事件 RPS 设置（与 #11 完全相同） |
| 13 | `etc/board.d/02_network` | 220 | 网络接口/VLAN/桥接/MAC 配置 |

### 补充文件（board.d 其他 + preinit 其他）

| 文件 | 行数 | 职责 |
|------|------|------|
| `board.d/01_leds` | 65 | LED 配置（TL-7DR7230-v1/v2 有 lan1-4+wan LED） |
| `board.d/03_gpio_switches` | 14 | GPIO 开关（**空壳**） |
| `board.d/04_defaults` | 14 | 默认配置（**空壳**） |
| `board.d/05_compat-version` | 14 | compat version（**空壳**） |
| `preinit/04_set_netdev_label` | 27 | 根据 DTS label 重命名网口（rz 自定义，CRITICAL） |
| `preinit/09_mount_cfg_part` | 20 | 挂载配置分区（**空壳**，定义了 mount_ubi_part 但未调用） |
| `preinit/75_rootfs_prepare` | 29 | rootfs 准备（**空壳**，定义了 rootfs_create 但未调用） |
| `preinit/85_wifi_e2p` | 131 | WiFi EEPROM 预提取（rz 自定义，CRITICAL，第一道防线） |

## 2. platform.sh 升级校验逻辑

### 2.1 全局设置

```sh
REQUIRE_IMAGE_METADATA=1
RAMFS_COPY_BIN='fitblk blkid dmsetup'
```

- `REQUIRE_IMAGE_METADATA=1`：要求 sysupgrade 镜像包含 FIT metadata（内核会据此校验兼容性），**但 platform_check_image 本身不做板名校验**。
- `RAMFS_COPY_BIN`：升级时把 `fitblk`、`blkid`、`dmsetup` 拷入 ramfs，供升级流程使用。

### 2.2 platform_check_image() — 镜像校验

```
platform_check_image(file)
├── [ "$#" -gt 1 ] && return 1          # 参数数量校验：只接受 1 个参数
├── magic = get_magic_long(file)         # 读取前 4 字节 magic
├── case board:
│   ├── mediatek,mt7988a-rfb |
│   │   bananapi,bpi-r4* |
│   │   tplink,tl-7dr7230-v1/v2/rev1.0-sp2 |
│   │   tplink,tl-7dr7299-v1
│   │   → 检查 magic == "d00dfeed"（FIT magic, big-endian）
│   │   → 不匹配则 echo "Invalid image type." && return 1
│   │   → 匹配则 return 0
│   │   **不做板名校验**
│   │
│   └── * (其他板)
│       → nand_do_platform_check(board, file)
│       → 返回其结果
└── return 0  (不可达)
```

**关键发现**：
- TL-7DR7230-v2 走 FIT magic 校验分支，只检查 `0xd00dfeed`，**不校验镜像内嵌的板名**。
- 板名兼容性由 `REQUIRE_IMAGE_METADATA=1` + sysupgrade 框架的 metadata 校验隐式保证，但 platform 层无额外校验。
- 若刷入错误板型的 FIT 镜像，platform_check_image 不会拦截（只要 magic 正确）。

### 2.3 platform_do_upgrade() — 升级执行

```
platform_do_upgrade(file)
├── board = board_name
├── case board:
│   ├── mediatek,mt7988a-rfb（第一匹配）
│   │   ├── [ -e /dev/dm-0 ] && dmsetup remove_all    # 清除 device-mapper
│   │   ├── [ -e /dev/fit0 ] && fitblk /dev/fit0       # FIT block 设备处理
│   │   ├── [ -e /dev/fitrw ] && fitblk /dev/fitrw
│   │   ├── export_fitblk_bootdev                       # 导出 FIT 启动设备环境变量
│   │   └── case CI_METHOD:
│   │       ├── emmc    → mmc_do_upgrade(file)
│   │       ├── default → default_do_upgrade(file)
│   │       ├── ubi     → CI_KERNPART="firmware"; ubi_do_upgrade(file)
│   │       └── *       → if grep "rootfs_data" /proc/mtd: default_do_upgrade(file)
│   │                      (注意：无 else 分支，不匹配则什么都不做)
│   │
│   ├── bananapi,bpi-r4/r4-poe/r4-pro |
│   │   mediatek,mt7988a-rfb（不会匹配，已被上面截获）|
│   │   tplink,tl-7dr7230-v1/v2/rev1.0-sp2 |
│   │   tplink,tl-7dr7299-v1
│   │   → fit_do_upgrade(file)     ★ TL-7DR7230-v2 走这里
│   │
│   ├── arcadyan,mozart | smartrg,sdg-8733/8733a/8734
│   │   → CI_KERNPART="kernel"; CI_ROOTPART="rootfs"; emmc_do_upgrade(file)
│   │
│   └── * (其他所有板)
│       → nand_do_upgrade(file)
```

**TL-7DR7230-v2 升级路径**：`fit_do_upgrade "$1"` — 这是 OpenWrt 标准 FIT 升级流程，通过 fitblk 机制写入。

**注意**：`mediatek,mt7988a-rfb` 在 case 中出现两次，但第一个匹配（带 dmsetup/fitblk/CI_METHOD 分发）优先，第二个分支中的 `mediatek,mt7988a-rfb` 实际不可达。

### 2.4 platform_copy_config() — 配置拷贝

```
platform_copy_config()
├── mediatek,mt7988a-rfb | bananapi,bpi-r4*
│   → if CI_METHOD == "emmc": emmc_copy_config
│   → (否则不做任何事)
├── arcadyan,mozart | smartrg,sdg-8733*
│   → emmc_copy_config
└── (其他板不做任何事)
```

**TL-7DR7230-v2 不在列表中** — 配置备份/恢复由 `fit_do_upgrade` 内部的标准 sysupgrade 机制处理（通常通过 fitblk 写入 backup 区域或 UBI rootfs_data）。

### 2.5 platform_pre_upgrade() — 升级前处理

空函数，所有板型都走 `*) ;;`，无任何预处理。

## 3. mtk_nand.sh NAND 升级流程

此脚本是 MediaTek 定制的 NAND/UBI 双启动 A/B 升级逻辑，**TL-7DR7230-v2 不走此路径**（走 fit_do_upgrade），但 mtk_nand.sh 被 platform.sh 中的 `ubi_do_upgrade()` 调用（用于 mt7988a-rfb 的 ubi 方法）。

### 3.1 函数调用关系

```
ubi_do_upgrade(file)                         ← 入口
├── 检查 dual-boot DT 标志: /sys/firmware/devicetree/base/mediatek,dual-boot
├── file_type = identify(file)
├── case "fit":
│   ├── sync
│   ├── nand_verify_if_gzip_file(file, gz)
│   ├── if NOT dual_boot:
│   │   ├── nand_upgrade_itb(file, gz)
│   │   │   ├── fit_length = gzcat(file) | wc -c
│   │   │   ├── nand_upgrade_prepare_ubi("", "", fit_length, "")   ← 标准函数(不在本文件)
│   │   │   ├── fit_ubivol = nand_find_volume(CI_UBIPART, CI_KERNPART)
│   │   │   ├── gzcat(file) | ubiupdatevol(fit_ubivol, fit_length, -)
│   │   │   └── ubi_prepare_u_boot_env(fit_ubidev)
│   │   └── nand_do_upgrade_success()    ← 标准函数(不在本文件)
│   │       (失败则 nand_do_upgrade_failed)
│   │
│   └── if dual_boot:
│       └── ubi_dual_boot_upgrade_itb(file, gz)
│           ├── 读取 boot-firmware-part（DT）→ boot_firmware_vol_name
│           ├── 读取 upgrade-firmware-part（DT）→ firmware_vol_name
│           ├── fit_length = gzcat(file) | wc -c
│           ├── reserve_rootfs_data = 检查 DT mediatek,reserve-rootfs_data
│           ├── dual_boot_upgrade_prepare_ubi(boot_fw, fw, fit_length, reserve)
│           │   ├── ubidev = nand_attach_ubi(CI_UBIPART, 0)
│           │   ├── 查找 boot_fw/fw/rootfs_data 三个 volume
│           │   ├── 移除三个 volume 的 ubiblock
│           │   ├── ubirmvol firmware volume
│           │   ├── if NOT reserve_rootfs_data: ubirmvol rootfs_data volume
│           │   ├── ubimkvol firmware volume (size = fit_length)
│           │   ├── ubi_prepare_u_boot_env(ubidev)
│           │   ├── if reserve_rootfs_data: sync; return 0 (不碰 rootfs_data)
│           │   ├── 读取 rootfs_data-size-limit（DT）
│           │   ├── ubimkvol rootfs_data volume (指定大小或 -m 剩余空间)
│           │   └── sync; return 0
│           ├── fit_ubivol = nand_find_volume(CI_UBIPART, firmware_vol_name)
│           ├── gzcat(file) | ubiupdatevol(fit_ubivol, fit_length, -)
│           ├── 读取 upgrade-image-slot（DT）
│           ├── if slot 非空:
│           │   ├── mkdir /var/lock; touch fw_printenv.lock
│           │   ├── fw_setenv dual_boot.current_slot = slot
│           │   └── fw_setenv dual_boot.slot_${slot}_invalid = 0
│           ├── if NOT reserve_rootfs_data:
│           │   └── ubi_dual_boot_do_upgrade_success()
│           │       ├── ubi_dual_boot_do_restore_config()
│           │       │   └── ubi_dual_boot_restore_config(/tmp/sysupgrade.tgz)
│           │       │       ├── 查找 rootfs_data volume (DT mediatek,upgrade-rootfs_data-part)
│           │       │       ├── mount -t ubifs → /tmp/new_root
│           │       │       ├── mv sysupgrade.tgz → /tmp/new_root/$BACKUP_FILE
│           │       │       └── umount; rmdir
│           │       ├── sync
│           │       ├── umount -a
│           │       └── reboot -f
│           └── if reserve_rootfs_data:
│               ├── sync
│               ├── echo "sysupgrade successful"
│               ├── umount -a
│               └── reboot -f
│
└── case *: v "Unsupported firmware type"
```

### 3.2 ubi_prepare_u_boot_env() — U-Boot 环境 volume 创建

```
ubi_prepare_u_boot_env(ubidev)
├── env_size = 读 DT mediatek,env-size
├── [空] return
├── env_vol = 读 DT mediatek,env-ubi-volume
├── if env_vol 非空:
│   ├── 查找 volume，不存在则 ubimkvol(ubidev, env_vol, env_size)
├── env2_vol = 读 DT mediatek,env-ubi-volume-redund
└── if env2_vol 非空:
    ├── 查找 volume，不存在则 ubimkvol(ubidev, env2_vol, env_size)
```

### 3.3 关键 DT 属性依赖

| DT 属性 | 用途 |
|---------|------|
| `mediatek,dual-boot` | 双启动模式标志 |
| `mediatek,boot-firmware-part` | 当前启动固件 volume 名 |
| `mediatek,upgrade-firmware-part` | 升级目标固件 volume 名 |
| `mediatek,upgrade-rootfs_data-part` | 升级目标 rootfs_data volume 名 |
| `mediatek,upgrade-image-slot` | 升级后切换的启动槽位 |
| `mediatek,reserve-rootfs_data` | 保留 rootfs_data 不动 |
| `mediatek,env-size` | U-Boot 环境 volume 大小 |
| `mediatek,env-ubi-volume` | U-Boot 环境 volume 名 |
| `mediatek,env-ubi-volume-redund` | 冗余 U-Boot 环境 volume 名 |
| `mediatek,rootfs_data-size-limit` | rootfs_data volume 大小限制 |

## 4. mtk_mmc.sh MMC 升级流程

### 4.1 与 NAND 升级的差异

| 维度 | NAND (mtk_nand.sh) | MMC (mtk_mmc.sh) |
|------|--------------------|-------------------|
| 分区发现 | UBI volume 名（DT 属性） | PARTLABEL/PARTUUID（blkid 查找） |
| 写入方式 | `ubiupdatevol` | `dd bs=512` |
| volume 管理 | ubimkvol/ubirmvol | 无（直接写 block device） |
| rootfs_data 处理 | ubirmvol + ubimkvol 重建 | `dd if=/dev/zero` 擦除前 8 扇区 |
| 配置恢复 | mount ubifs → mv | `dd of=rootfs_data_dev` |
| ubiblock | 需 nand_remove_ubiblock | 不涉及 |
| U-Boot env | ubi_prepare_u_boot_env 创建 volume | 不涉及 |

### 4.2 mmc_do_upgrade() 流程

```
mmc_do_upgrade(file)
├── dual_boot = 检查 DT mediatek,dual-boot
├── file_type = identify_magic_long(get_magic_long(file))
├── case "fit":
│   ├── if NOT dual_boot:
│   │   ├── emmc_upgrade_fit(file)     ← 标准函数(不在本文件)
│   │   └── sync; return
│   └── if dual_boot:
│       └── mmc_dual_boot_upgrade_itb(file)
│           ├── reserve_rootfs_data = 检查 DT
│           ├── firmware_part = 读 DT mediatek,upgrade-firmware-part
│           ├── EMMC_KERN_DEV = block_dev_path(firmware_part)
│           │   ├── /dev/mmcblk* → 直接使用
│           │   ├── PARTLABEL=*/PARTUUID=* → blkid -t 查找
│           │   └── 其他 → return 1
│           ├── EMMC_KERNEL_BLOCKS = get_image(file) | fwtool | dd → 记录写入块数
│           ├── upgrade_image_slot = 读 DT mediatek,upgrade-image-slot
│           ├── if slot 非空:
│           │   ├── fw_setenv dual_boot.current_slot = slot
│           │   └── fw_setenv dual_boot.slot_${slot}_invalid = 0
│           ├── rootfs_data_dev = 读 DT mediatek,rootfs_data-part
│           ├── if rootfs_data_dev 为空:
│           │   └── 每个 slot 独立 rootfs_data: dd zero 8 扇区到 KERN_DEV 后
│           ├── if reserve_rootfs_data: return (不动 rootfs_data)
│           ├── rootfs_data_dev = block_dev_path(rootfs_data_dev)
│           └── dd if=/dev/zero of=rootfs_data_dev bs=512 count=8  (擦除前 8 扇区)
│       └── sync
└── case *: v "Unsupported firmware type"
```

### 4.3 mmc_copy_config() — 双启动感知配置拷贝

```
mmc_copy_config()
├── if NOT dual_boot: emmc_copy_config; return
├── if reserve_rootfs_data: return (不动)
├── rootfs_data_dev = 读 DT mediatek,rootfs_data-part
├── if 为空: emmc_copy_config; return
├── rootfs_data_dev = block_dev_path(...)
└── dd if=$UPGRADE_BACKUP of=rootfs_data_dev bs=512
```

## 5. preinit 10_fix_eth_mac.sh

```sh
. /lib/functions/system.sh
preinit_set_mac_address() {
    case $(board_name) in
    *)
        ;;
    esac
}
boot_hook_add preinit_main preinit_set_mac_address
```

**完全空壳**。函数注册了 preinit hook，但 case 体为空，对所有板型什么都不做。TL-7DR7230-v2 的以太网 MAC 由 DTS 直接配置（`/proc/device-tree/.../mac-address`），不需要此脚本修复。

## 6. uci-defaults 05_fix-compat-version

```sh
. /lib/functions.sh
case "$(board_name)" in
    *)
        ;;
esac
exit 0
```

**完全空壳**。board.d/05_compat-version 也是空壳。没有任何板型需要 compat version 修复。这意味着从旧版本升级时不会有 compat version 检查/修复逻辑。

## 7. init.d bootcount

```sh
#!/bin/sh /etc/rc.common
START=99
boot() {
    /usr/sbin/telnetd -l /bin/login
    case $(board_name) in
    *)
        ;;
    esac
}
```

**名不副实**：名为 bootcount 但实际功能是：
1. 启动 telnetd（`/usr/sbin/telnetd -l /bin/login`）
2. 板型 case 为空，无 boot count 逻辑

`START=99` 表示在启动流程最后执行。没有实际的 boot count 计数或清除逻辑——这意味着此固件不使用 boot count 机制（无 A/B 回滚计数）。

## 8. hotplug.d firmware 脚本

### 8.1 10-mt7992-e2p（EEPROM 加载）— rz 自定义 CRITICAL

**触发条件**：内核通过 firmware_class 请求 `FIRMWARE=e2p`，且 `/lib/firmware/e2p` 不存在时触发。

**头部注释**：
```
# rz: v7.1 | e2p firmware hotplug fallback | TL-7DR7230 v2 | CRITICAL
# reason: 内核请求 e2p firmware 时若文件不存在，即时从 factory 提取并 patch MAC
# history: v7.0 新增 → v7.1 移除顶层 local、head -c 精确提取、patch fallback BIN
# depends: 85_wifi_e2p(preinit), wifi_e2p.init(init)
# protect: merge=ours
```

**完整流程**：
```
10-mt7992-e2p (hotplug firmware)
├── 日志重定向: exec >> /tmp/mt7992-e2p-hotplug.log 2>&1
├── [ FIRMWARE != "e2p" ] → exit 0
├── [ /lib/firmware/e2p 已存在 ] → exit 0 (第一道防线 85_wifi_e2p 已处理)
├── [ /etc/wireless/l1profile.dat 不存在 ] → exit 0
├── board_name 匹配 tplink,tl-7dr7230-v1/v2 → 否则 exit 0
├── mtd = find_mtd_part factory → 转换 mtdblock→mtd
├── FW = /lib/firmware/e2p
├── 提取 EEPROM:
│   ├── final_size = 1427456 (0x15C800)
│   ├── head -c 1427456 $mtd > $FW (首选)
│   └── dd bs=4096 + head -c 1427456 (fallback)
├── MAC 修复:
│   ├── real_mac = mtd_get_mac_binary factory 0x1e001c
│   ├── [ mac 为空或全零 ] → 跳过 patch
│   ├── band1_mac = macaddr_add(real_mac, 1)
│   ├── mac_hex → dd seek=4 count=6 → e2p offset 0x04 (主 MAC)
│   ├── band1_hex → dd seek=10 count=6 → e2p offset 0x0A (Band1 MAC)
│   └── 同步 patch 3 个 fallback BIN:
│       ├── /lib/firmware/MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin
│       ├── /lib/firmware/MT7992_EEPROM.bin
│       └── /lib/firmware/MT7992_MT7978_MT7979_EEPROM_BE6500_iPAiLNA.bin
└── 完成
```

**关键参数**：
- EEPROM 来源：factory MTD 分区，offset 0x0，size 0x15C800（1427456 字节）
- 真实 MAC 位置：factory 分区 offset 0x1e001c（非标准 EEPROM offset 0x04）
- e2p 内 MAC 写入位置：offset 0x04（主 MAC）、offset 0x0A（Band1 = real+1）

**三层防线架构**：
1. **preinit 85_wifi_e2p**（第一道）：驱动加载前预提取，最可靠
2. **hotplug 10-mt7992-e2p**（第二道）：驱动请求 firmware 时的即时 fallback
3. **init wifi_e2p**（第三道，注释中引用，不在本次文件列表中）

### 8.2 11-mt76-caldata（caldata 加载）

```sh
#!/bin/sh
[ -e /lib/firmware/$FIRMWARE ] && exit 0
. /lib/functions/caldata.sh
board=$(board_name)
case "$FIRMWARE" in
*)
    exit 1
    ;;
esac
```

**完全空壳**。`case "$FIRMWARE" *) exit 1` — 对所有 firmware 请求都返回失败。此板型不使用 caldata 机制（WiFi 校准数据通过 e2p 文件提供，不走 caldata 路径）。

## 9. hotplug.d ieee80211 脚本

### 9.1 05-wifi-migrate（WiFi 配置迁移）

**触发条件**：WiFi phy 添加事件（`ACTION=add`），在 `10-wifi-detect` 之前运行。

**迁移逻辑**：
```
05-wifi-migrate
├── [ ACTION != "add" ] → return
├── migrate_radio(from, to):
│   ├── config_load wireless
│   ├── 检查是否已有 path=to 的 wifi-device（安全检查）
│   │   └── 如果已存在 → return（避免重复迁移破坏配置）
│   └── 遍历所有 wifi-device，path=from 的改为 to
│       └── logger -t wifi-migrate "Updated path ..."
├── 对所有板型 (*) 执行:
│   ├── 'platform/18000000.wifi' → 'platform/soc/18000000.wifi'
│   └── 'platform/18000000.wifi+1' → 'platform/soc/18000000.wifi+1'
└── uci commit wireless (如果有变更)
```

**迁移路径**：`platform/` → `platform/soc/` — 这反映了 DTS 中 wifi 节点路径从旧内核到新内核的变化。安全检查确保不会在已迁移的系统上重复执行。

### 9.2 11_fix_wifi_mac（WiFi MAC 修复）

**触发条件**：WiFi phy 添加事件（`ACTION=add`）。

```
11_fix_wifi_mac
├── [ ACTION != "add" ] → exit 0
├── PHYNBR = 从 DEVPATH 提取 phy 编号
├── case board:
│   ├── bananapi,bpi-r4 | bananapi,bpi-r4-poe:
│   │   ├── addr = cat /sys/class/net/eth0/address
│   │   ├── phy0: macaddr_add(addr, 2) → /sys/.../macaddress
│   │   ├── phy1: macaddr_add(addr, 3)
│   │   └── phy2: macaddr_add(addr, 4)
│   ├── tplink,tl-7dr7230-rev1.0-sp2:
│   │   └── phy1: mtd_get_mac_binary factory 0xa → /sys/.../macaddress
│   └── (其他板不做任何事)
```

**关键发现**：**TL-7DR7230-v2 不在此脚本中**。v2 的 WiFi MAC 修复通过 e2p 文件的 MAC patch 实现（85_wifi_e2p / 10-mt7992-e2p），而非通过 ieee80211 hotplug 的 macaddress sysfs。`tplink,tl-7dr7230-rev1.0-sp2` 有独立处理（从 factory offset 0xa 读取 MAC），但 v1/v2 不走此路径。

## 10. hotplug.d usb/iface RPS 设置

### 10.1 脚本内容（usb 和 iface 完全相同）

```sh
#!/bin/sh
NPROCS="$(grep -c "^processor.*:" /proc/cpuinfo)"
[ "$NPROCS" -gt 1 ] || exit

for IFACE in /sys/class/net/*; do
    INTERFACE=$(basename "$IFACE")
    IFNAME_PREFIX="${INTERFACE%%[0-9]*}"
    if [ "$INTERFACE" != "eth0" ] && [ "$INTERFACE" != "eth1" ] && \
       { [ "$IFNAME_PREFIX" = "usb" ] || [ "$IFNAME_PREFIX" = "wwan" ] || \
         [ "$IFNAME_PREFIX" = "rmnet" ] || [ "$IFNAME_PREFIX" = "eth" ]; }; then
        if [ "$NPROCS" -gt 2 ]; then
            echo 6 > "/sys/class/net/${INTERFACE}/queues/rx-0/rps_cpus"
        else
            echo 1 > "/sys/class/net/${INTERFACE}/queues/rx-0/rps_cpus"
        fi
    fi
done
[ -f /etc/init.d/mtk_smp ] && /etc/init.d/mtk_smp restart
```

### 10.2 逻辑分析

- **触发条件**：USB 设备插拔事件（usb/ 目录）或网络接口事件（iface/ 目录）；CPU 核心数 > 1
- **目标接口**：排除 eth0/eth1，匹配前缀为 `usb`、`wwan`、`rmnet`、`eth` 的接口
- **RPS 设置**：
  - NPROCS > 2（如 4 核）：`rps_cpus = 6`（二进制 110，即 CPU1+CPU2 处理 RX 中断，CPU0 被排除）
  - NPROCS = 2：`rps_cpus = 1`（二进制 01，即 CPU1 处理）
- **后续动作**：如果存在 `/etc/init.d/mtk_smp` 则重启它（MTK SMP 亲和性设置）

**双重触发**：同一脚本分别放在 `usb/` 和 `iface/` 下，意味着 USB 设备插入和网络接口 up 事件都会触发 RPS 配置。这确保了 USB 网卡在不同事件路径下都能被正确配置。

**对 TL-7DR7230-v2 的影响**：MT7988 为多核（通常 4 核），NPROCS > 2，rps_cpus=6。主要影响 USB 网卡/WWAN 设备的接收性能。

## 11. 02_network 完整网络配置

### 11.1 mediatek_setup_interfaces() — 接口定义

| 板型 | LAN 接口 | WAN 接口 | 特殊配置 |
|------|---------|---------|---------|
| `arcadyan,mozart` | lan0 eth1 | eth2 | — |
| `tplink,tl-7dr7299-v1` | lan1 lan2 eth2 | eth1 | switch0: 1-5:lan, 0u@eth2 |
| `tplink,tl-7dr7230-rev1.0-sp2` | lan1 lan2 lan3 | eth2 | — |
| **`tplink,tl-7dr7230-v1/v2`** | **lan1 lan2 lan3 lan4** | **wan** | — |
| `bananapi,bpi-r4/r4-poe` | lan1 lan2 lan3 eth1 eth2 | wan | — |
| `smartrg,sdg-8733a` | lan | wan | — |
| `mt7988a-mxl86252-rfb*` | mxl_lan0-3 lan2 lan3 | eth1 | — |
| `mediatek,mt7988*`（动态） | 见下文 | eth1 | 根据 switch 类型和 P5 存在性动态配置 |
| `*`（默认） | lan1 lan2 lan3 lan4 | wan | — |

### 11.2 mediatek,mt7988* 动态网络配置

```
mediatek,mt7988*
├── sys_switch = mediatek_get_switch_type()
│   ├── 检查 DSA 路径: /proc/device-tree/soc_netsys/ethernet@15100000/mdio-bus/*/
│   │   ├── airoha,an8855-mfd + okay → dsa
│   │   └── mediatek,mt7531 + okay → dsa
│   ├── 检查内置 DSA: /proc/device-tree/soc/switch*/
│   │   └── mediatek,mt7988-switch + okay → dsa
│   ├── 检查 GSW: /proc/device-tree/gsw*/
│   │   ├── airoha,an8855 + okay → gsw
│   │   └── mediatek,mt753x + okay → gsw
│   └── 优先 DSA：如果 gsw 和 dsa 都检测到，配置为 dsa
│
├── sys_mt7531_p5 = mediatek_check_mt7531_P5()
│   ├── GSW 路径: /proc/device-tree/gsw@0/compatible + port@5/compatible
│   │   └── mediatek,mt753x + mediatek,mt753x-port → p5_exist
│   ├── DSA 路径: /proc/device-tree/soc_netsys/.../switch@31/...
│   │   └── mediatek,mt7531 + lan5 → p5_exist
│   └── 任一路径匹配 → p5_exist
│
├── if sw_is_dsa:
│   ├── if p5_exist: LAN = "lan0 lan1 lan2 lan3 lan5 eth2", WAN = eth1
│   └── else:        LAN = "lan0 lan1 lan2 lan3 eth2", WAN = eth1
│
└── if sw_is_gsw:
    ├── LAN = "eth0 eth2", WAN = eth1
    ├── if p5_exist: switch0: 0-3:lan, 5:lan, 6u@eth0
    └── else:        switch0: 0-3:lan, 6u@eth0
```

### 11.3 mediatek_setup_macs() — MAC 地址配置

| 板型 | LAN MAC | WAN MAC | Label MAC | 特殊 |
|------|---------|---------|-----------|------|
| `bananapi,bpi-r4*` | — | eth0 addr + 1 | — | — |
| `mediatek,mt7988*` | Factory 0xFFFF4 | Factory 0xFFFFA | — | — |
| `tplink,tl-7dr7299-v1` | — | — | get_mac_label | 写 l1profile dat: ra0=label+0, rai0=label+2 |
| **其他（含 TL-7DR7230-v2）** | — | — | — | 不设置 MAC |

**TL-7DR7230-v2 的 MAC 来源**：
- 以太网 MAC：由 DTS `mac-address` 属性直接提供
- WiFi MAC：由 e2p 文件 patch 提供（factory 0x1e001c 读取后写入 e2p offset 0x04/0x0A）
- 02_network 中不显式设置 v2 的任何 MAC

### 11.4 其他 board.d 文件

**01_leds** — TL-7DR7230-v1/v2 LED 配置：
```
lan1 → mt7530-0:03:green:lan
lan2 → mt7530-0:02:green:lan
lan3 → mt7530-0:01:green:lan
lan4 → mt7530-0:00:green:lan
wan  → mdio-bus:0f:green:wan
```
注意 LED 与端口的映射是**反向**的：lan1 对应 mt7530 port 3，lan4 对应 port 0。

**03_gpio_switches / 04_defaults / 05_compat-version** — 全部空壳。

## 12. 编译/启动/刷机影响分析

### 12.1 影响 sysupgrade 的脚本

| 脚本 | 影响点 |
|------|--------|
| `platform.sh` | 升级入口：TL-7DR7230-v2 走 `fit_do_upgrade`，只校验 FIT magic 0xd00dfeed |
| `mtk_nand.sh` | v2 不直接使用，但被 mt7988a-rfb 的 ubi 升级路径引用 |
| `mtk_mmc.sh` | v2 不直接使用，但被 mt7988a-rfb 的 emmc 路径和 arcadyan/smartrg 引用 |

**sysupgrade 流程（TL-7DR7230-v2）**：
1. `platform_check_image`：校验 magic == d00dfeed ✓
2. `platform_pre_upgrade`：空操作
3. `fit_do_upgrade`：标准 FIT 升级（fitblk 机制）
4. `platform_copy_config`：不在列表中，由 sysupgrade 框架默认处理

### 12.2 影响首次启动的脚本

| 脚本 | 阶段 | 影响点 |
|------|------|--------|
| `preinit/04_set_netdev_label` | preinit | 根据 DTS label 重命名网口（eth0→wan 等） |
| `preinit/85_wifi_e2p` | preinit | **第一道** WiFi EEPROM 提取 + MAC patch |
| `preinit/10_fix_eth_mac.sh` | preinit | 空壳，无影响 |
| `preinit/09_mount_cfg_part` | preinit | 空壳，无影响 |
| `preinit/75_rootfs_prepare` | preinit | 空壳，无影响 |
| `board.d/01_leds` | board_config | LED 绑定 |
| `board.d/02_network` | board_config | LAN/WAN 接口、MAC 配置 |
| `uci-defaults/05_fix-compat-version` | uci-defaults | 空壳，无影响 |
| `init.d/bootcount` | rc.d (START=99) | 启动 telnetd |

### 12.3 影响 WiFi 初始化的脚本

| 脚本 | 阶段 | 作用 |
|------|------|------|
| `preinit/85_wifi_e2p` | preinit（最早） | 从 factory 提取 e2p，patch MAC，写入 /lib/firmware/e2p + 3 个 BIN |
| `hotplug/firmware/10-mt7992-e2p` | 内核请求 firmware | **fallback**：如果 preinit 没生成 e2p，此处补生成 |
| `hotplug/firmware/11-mt76-caldata` | 内核请求 firmware | 空壳，不使用 caldata |
| `hotplug/ieee80211/05-wifi-migrate` | phy add | 迁移 wifi-device path（platform/→platform/soc/） |
| `hotplug/ieee80211/11_fix_wifi_mac` | phy add | v2 不在此列表，MAC 由 e2p patch 处理 |

**WiFi 初始化时序**：
```
1. preinit/04_set_netdev_label → 网口重命名
2. preinit/85_wifi_e2p → 提取 e2p + patch MAC（第一道防线）
3. 内核加载 mt7992 驱动 → 请求 FIRMWARE=e2p
   ├── 如果 /lib/firmware/e2p 已存在（preinit 已生成）→ 直接加载
   └── 如果不存在 → hotplug/10-mt7992-e2p 补生成（第二道防线）
4. ieee80211 phy add 事件
   ├── 05-wifi-migrate → 迁移 path（如需要）
   └── 11_fix_wifi_mac → v2 不处理
5. init wifi_e2p（第三道防线，注释中引用）
```

### 12.4 影响外部设备/USB 的脚本

| 脚本 | 触发 | 作用 |
|------|------|------|
| `hotplug/usb/30-ext-devices-rps-setting` | USB 插拔 | 设置 RPS for usb/wwan/rmnet/eth 接口 |
| `hotplug/iface/30-ext-devices-rps-setting` | 接口 up | 同上（双重保障） |

## 13. 排障索引

### 13.1 WiFi 无法启动 / EEPROM 问题

| 症状 | 检查脚本 | 检查方法 |
|------|---------|---------|
| WiFi 驱动找不到 e2p | `preinit/85_wifi_e2p` | `cat /tmp/preinit-wifi-e2p.log` |
| e2p 文件存在但 MAC 错误 | `preinit/85_wifi_e2p` + `hotplug/10-mt7992-e2p` | `xxd /lib/firmware/e2p \| head`；检查 offset 0x04 和 0x0A |
| factory 分区无法读取 | `preinit/85_wifi_e2p` | `find_mtd_part factory`；`cat /proc/mtd` |
| MAC 全零 | `preinit/85_wifi_e2p` | `mtd_get_mac_binary factory 0x1e001c` |
| hotplug 未触发 | `hotplug/10-mt7992-e2p` | `cat /tmp/mt7992-e2p-hotplug.log` |
| BIN fallback 未 patch | `hotplug/10-mt7992-e2p` | 检查 /lib/firmware/MT7992_*.bin 的 offset 0x04 |

### 13.2 升级失败

| 症状 | 检查脚本 | 检查方法 |
|------|---------|---------|
| 镜像校验失败 | `platform.sh` | 确认 magic = d00dfeed；`REQUIRE_IMAGE_METADATA=1` |
| fit_do_upgrade 失败 | OpenWrt 标准 `fit_do_upgrade` | 检查 fitblk 设备：`ls /dev/fit*` |
| 配置未恢复 | `platform.sh platform_copy_config` | v2 不在列表，检查 sysupgrade 默认逻辑 |

### 13.3 网络问题

| 症状 | 检查脚本 | 检查方法 |
|------|---------|---------|
| 网口名称不对 | `preinit/04_set_netdev_label` | `ip link show`；检查 DTS label |
| LAN/WAN 配置错误 | `board.d/02_network` | `uci show network` |
| MAC 地址错误 | `board.d/02_network` + DTS | v2 不在 setup_macs 列表，检查 DTS mac-address |
| LED 不亮/映射错 | `board.d/01_leds` | 注意 lan1→port3 反向映射 |
| switch 类型检测错误 | `board.d/02_network mediatek_get_switch_type` | 检查 `/proc/device-tree/gsw*/compatible` |

### 13.4 性能问题

| 症状 | 检查脚本 | 检查方法 |
|------|---------|---------|
| USB 网卡性能差 | `hotplug/usb/30-ext-devices-rps-setting` | `cat /sys/class/net/usb0/queues/rx-0/rps_cpus` |
| RPS 未生效 | 同上 | 确认 NPROCS > 1；检查 mtk_smp 状态 |

### 13.5 函数/脚本引用关系

```
platform.sh
├── platform_check_image → get_magic_long (标准)
├── platform_do_upgrade
│   ├── fit_do_upgrade (标准) ← TL-7DR7230-v2
│   ├── mmc_do_upgrade (mtk_mmc.sh)
│   ├── ubi_do_upgrade (mtk_nand.sh)
│   ├── default_do_upgrade (标准)
│   ├── emmc_do_upgrade (标准)
│   └── nand_do_upgrade (标准)
├── platform_copy_config
│   ├── emmc_copy_config (标准)
│   └── mmc_copy_config (mtk_mmc.sh)
└── platform_pre_upgrade (空)

mtk_nand.sh
├── ubi_do_upgrade
│   ├── nand_verify_if_gzip_file (标准)
│   ├── nand_upgrade_itb
│   │   ├── nand_upgrade_prepare_ubi (标准)
│   │   ├── nand_find_ubi / nand_find_volume (标准)
│   │   └── ubi_prepare_u_boot_env
│   ├── nand_do_upgrade_success / _failed (标准)
│   └── ubi_dual_boot_upgrade_itb
│       ├── dual_boot_upgrade_prepare_ubi
│       │   ├── nand_attach_ubi / nand_find_volume (标准)
│       │   ├── nand_remove_ubiblock (标准)
│       │   ├── ubirmvol / ubimkvol (系统命令)
│       │   └── ubi_prepare_u_boot_env
│       ├── ubiupdatevol (系统命令)
│       ├── fw_setenv (系统命令)
│       └── ubi_dual_boot_do_upgrade_success
│           └── ubi_dual_boot_do_restore_config
│               └── ubi_dual_boot_restore_config

mtk_mmc.sh
├── mmc_do_upgrade
│   ├── emmc_upgrade_fit (标准)
│   └── mmc_dual_boot_upgrade_itb
│       ├── block_dev_path → blkid
│       ├── get_image / fwtool / dd
│       └── fw_setenv
└── mmc_copy_config → dd

WiFi e2p 三层防线:
├── preinit/85_wifi_e2p (第一道)
│   ├── find_mtd_part factory (标准)
│   ├── head -c / dd (系统命令)
│   ├── mtd_get_mac_binary (标准)
│   ├── macaddr_add (标准)
│   └── dd patch (系统命令)
├── hotplug/10-mt7992-e2p (第二道, fallback)
│   └── (同上逻辑)
└── init wifi_e2p (第三道, 注释引用)
```

---

## 附：值得注意的发现

1. **platform_check_image 不做板名校验**：TL-7DR7230-v2 只检查 FIT magic 0xd00dfeed，不校验镜像内嵌板名。板名兼容性完全依赖 `REQUIRE_IMAGE_METADATA=1` 的 sysupgrade 框架。若绕过 sysupgrade 直接 dd 写入，无法拦截错误板型镜像。

2. **mediatek,mt7988a-rfb 在 platform_do_upgrade 中出现两次**：第一个 case（带 dmsetup/fitblk/CI_METHOD 分发）优先匹配，第二个分支中的 mt7988a-rfb 不可达。这是代码冗余，不是 bug。

3. **bootcount 名不副实**：init.d/bootcount 实际只启动 telnetd，无 boot count 逻辑。此固件不使用 A/B 回滚计数机制。

4. **大量空壳脚本**：10_fix_eth_mac.sh、05_fix-compat-version、03_gpio_switches、04_defaults、05_compat-version、09_mount_cfg_part、75_rootfs_prepare、11-mt76-caldata 均为空壳（case 体为空 `*) ;;`）。这些是上游模板，filogic_a73 子目标未填充。

5. **WiFi MAC 三层防线 + MAC 来源非标准**：TL-7DR7230-v2 的 WiFi MAC 存储在 factory 分区 offset 0x1e001c（而非标准 EEPROM offset 0x04），需要运行时提取并 patch 到 e2p 文件的 offset 0x04 和 0x0A。三层防线（preinit → hotplug → init）确保驱动在任何时序下都能获得正确的 e2p。

6. **11_fix_wifi_mac 不覆盖 v2**：v2 的 WiFi MAC 修复通过 e2p patch 实现，而非 ieee80211 hotplug 的 sysfs macaddress。rev1.0-sp2 有独立处理（factory 0xa），v1/v2 不在此脚本中。

7. **RPS 脚本双重部署**：30-ext-devices-rps-setting 在 usb/ 和 iface/ 下完全相同，双重保障 USB 网卡 RPS 配置。4 核时 rps_cpus=6（CPU1+CPU2），2 核时 rps_cpus=1（CPU1）。

8. **02_network v2 无显式 MAC 配置**：TL-7DR7230-v2 不在 mediatek_setup_macs 的任何 case 中，以太网 MAC 完全依赖 DTS，WiFi MAC 依赖 e2p patch。

9. **LED 映射反向**：01_leds 中 lan1→mt7530 port3, lan4→port0，与端口号反向对应。

10. **mtk_nand.sh 双启动依赖大量 DT 属性**：10+ 个 `mediatek,*` DT 属性控制双启动行为，包括分区名、槽位、rootfs_data 保留策略、U-Boot env volume 等。这些属性必须在 DTS 中正确定义。
