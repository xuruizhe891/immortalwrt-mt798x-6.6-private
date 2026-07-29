# U-Boot 补丁 472 完整精读

> 日期：2026-06-23
> 来源：代码阅读计划-24模块总览 第一层 1.2
> 文件：package/boot/uboot-mediatek/patches/472-add-tplink_tl-7dr72x0.patch
> 补丁行数：555 行
> 分支：tmp/v8.1-work，HEAD: 9d1202fe

## 1. 补丁结构概览

补丁 472 新增 7 个文件，不修改任何已有文件。各文件职责如下：

| # | 文件路径 | 行数 | 职责 |
|---|---------|------|------|
| 1 | `configs/mt7988d_tplink_tl-7dr7230-v1_defconfig` | 123 | v1 版 U-Boot defconfig，定义编译选项 |
| 2 | `configs/mt7988d_tplink_tl-7dr7230-v2_defconfig` | 123 | v2 版 U-Boot defconfig，与 v1 仅 3 行不同 |
| 3 | `tplink_tl-7dr7230-v1_env` | 56 | v1 版默认 env 文件，定义全部启动变量和菜单 |
| 4 | `tplink_tl-7dr7230-v2_env` | 56 | v2 版默认 env 文件，与 v1 仅 4 行不同 |
| 5 | `arch/arm/dts/mt7988d-tplink-tl-7-dr-common.dtsi` | 158 | v1/v2 共享的 U-Boot DTS include 文件 |
| 6 | `arch/arm/dts/mt7988d-tplink-tl-7dr7230-v1.dts` | 9 | v1 版 DTS，include common + model/compatible |
| 7 | `arch/arm/dts/mt7988d-tplink-tl-7dr7230-v2.dts` | 9 | v2 版 DTS，include common + model/compatible |

**关键观察**：补丁不包含任何 C 源码（board init、NMBM、DDR calibration），全部是配置和 DTS。板级初始化逻辑依赖 MT7988 通用 board 代码 + env 脚本实现。

## 2. v1/v2 defconfig 完整对比

两个 defconfig 各 123 行，**仅 3 行不同**（均为版本号字面值）：

| 配置项 | v1 值 | v2 值 | 说明 |
|--------|-------|-------|------|
| `CONFIG_DEFAULT_DEVICE_TREE` | `"mt7988d-tplink-tl-7dr7230-v1"` | `"mt7988d-tplink-tl-7dr7230-v2"` | 内嵌 DTB 的设备树源文件名 |
| `CONFIG_DEFAULT_FDT_FILE` | `"mediatek/mt7988d-tplink-tl-7dr7230-v1.dtb"` | `"mediatek/mt7988d-tplink-tl-7dr7230-v2.dtb"` | 传递给内核的默认 FDT 文件路径 |
| `CONFIG_DEFAULT_ENV_FILE` | `"tplink_tl-7dr7230-v1_env"` | `"tplink_tl-7dr7230-v2_env"` | 编译时嵌入的默认 env 文件名 |

**v1 = v2 的共同配置项（完整列表）**：

| 配置项 | 值 | 说明 |
|--------|-----|------|
| `CONFIG_ARM` | y | ARM 架构 |
| `CONFIG_SYS_HAS_NONCACHED_MEMORY` | y | 支持 non-cached 内存区域 |
| `CONFIG_POSITION_INDEPENDENT` | y | 位置无关代码 |
| `CONFIG_ARCH_MEDIATEK` | y | MediaTek 平台 |
| `CONFIG_TEXT_BASE` | 0x41e00000 | U-Boot 代码段基址 |
| `CONFIG_SYS_MALLOC_F_LEN` | 0x4000 | malloc 早期池大小 16KB |
| `CONFIG_NR_DRAM_BANKS` | 1 | 单 DRAM bank |
| `CONFIG_OF_LIBFDT_OVERLAY` | y | 支持 FDT overlay |
| `CONFIG_TARGET_MT7988` | y | 目标 SoC: MT7988 |
| `CONFIG_PRE_CON_BUF_ADDR` | 0x4007EF00 | pre-console 缓冲区地址 |
| `CONFIG_DEBUG_UART_BASE` | 0x11000000 | 调试 UART 基址（UART0） |
| `CONFIG_DEBUG_UART_CLOCK` | 40000000 | UART 时钟 40MHz |
| `CONFIG_SYS_LOAD_ADDR` | 0x50000000 | 默认加载地址 |
| `CONFIG_PCI` | y | PCI 支持 |
| `CONFIG_DEBUG_UART` | y | 调试 UART 启用 |
| `CONFIG_AHCI` | y | AHCI/SATA 支持 |
| `CONFIG_FIT` | y | FIT image 支持 |
| `CONFIG_BOOTDELAY` | 30 | 编译时 bootdelay=30s（首次启动用；env 中覆盖为 3） |
| `CONFIG_AUTOBOOT_KEYED` | y | 按键中断 autoboot |
| `CONFIG_AUTOBOOT_MENU_SHOW` | y | autoboot 时显示菜单 |
| `CONFIG_OF_SYSTEM_SETUP` | y | 启用 `ft_system_setup()` 回调（可修改 FDT 传给内核） |
| `CONFIG_SYS_CBSIZE` | 512 | 控制台缓冲区大小 |
| `CONFIG_SYS_PBSIZE` | 1049 | 打印缓冲区大小 |
| `CONFIG_LOGLEVEL` | 7 | 日志级别（DEBUG） |
| `CONFIG_PRE_CONSOLE_BUFFER` | y | pre-console 缓冲（保存早期日志） |
| `CONFIG_LOG` | y | 日志系统启用 |
| `CONFIG_BOARD_LATE_INIT` | y | 启用 `board_late_init()` |
| `CONFIG_HUSH_PARSER` | y | hush shell 解析器 |
| `CONFIG_SYS_PROMPT` | "MT7988> " | U-Boot 命令行提示符 |
| `CONFIG_CMD_CPU` | y | cpuinfo 命令 |
| `CONFIG_CMD_LICENSE` | y | license 命令 |
| `CONFIG_CMD_BOOTEFI_BOOTMGR` | not set | **禁用** EFI boot manager（避免干扰） |
| `CONFIG_CMD_BOOTMENU` | y | bootmenu 命令 |
| `CONFIG_CMD_ASKENV` | y | askenv 命令（交互式 env 输入） |
| `CONFIG_CMD_ERASEENV` | y | eraseenv 命令 |
| `CONFIG_CMD_ENV_FLAGS` | y | env flags 支持 |
| `CONFIG_CMD_STRINGS` | y | strings 命令 |
| `CONFIG_CMD_DM` | y | driver model 命令 |
| `CONFIG_CMD_GPIO` | y | GPIO 命令 |
| `CONFIG_CMD_PWM` | y | PWM 命令 |
| `CONFIG_CMD_GPT` | y | GPT 分区命令 |
| `CONFIG_CMD_MMC` | y | MMC/SD 命令 |
| `CONFIG_CMD_MTD` | y | MTD 命令 |
| `CONFIG_CMD_PART` | y | partition 命令 |
| `CONFIG_CMD_PCI` | y | PCI 命令 |
| `CONFIG_CMD_SF_TEST` | y | SPI flash 测试命令 |
| `CONFIG_CMD_DHCP` | y | DHCP 命令 |
| `CONFIG_CMD_TFTPSRV` | y | TFTP server 命令 |
| `CONFIG_CMD_RARP` | y | RARP 命令 |
| `CONFIG_CMD_PING` | y | ping 命令 |
| `CONFIG_CMD_CDP` | y | Cisco Discovery Protocol |
| `CONFIG_CMD_SNTP` | y | SNTP 命令 |
| `CONFIG_CMD_DNS` | y | DNS 查询命令 |
| `CONFIG_CMD_LINK_LOCAL` | y | link-local IP 命令 |
| `CONFIG_CMD_PXE` | y | PXE boot 命令 |
| `CONFIG_CMD_CACHE` | y | cache 命令 |
| `CONFIG_CMD_PSTORE` | y | pstore 命令 |
| `CONFIG_CMD_PSTORE_MEM_ADDR` | 0x42ff0000 | pstore 内存地址 |
| `CONFIG_CMD_UUID` | y | uuid 命令 |
| `CONFIG_CMD_HASH` | y | hash 命令 |
| `CONFIG_CMD_SMC` | y | SMC（ARM Trusted Firmware）调用命令 |
| `CONFIG_CMD_EXT4` | y | ext4 文件系统命令 |
| `CONFIG_CMD_FAT` | y | FAT 文件系统命令 |
| `CONFIG_CMD_FS_GENERIC` | y | 通用文件系统命令 |
| `CONFIG_CMD_FS_UUID` | y | 文件系统 UUID 命令 |
| `CONFIG_CMD_UBI` | y | UBI 命令 |
| `CONFIG_CMD_UBI_RENAME` | y | UBI volume 重命名命令 |
| `CONFIG_OF_EMBED` | y | **DTB 内嵌到 U-Boot 二进制中**（非 OF_SEPARATE） |
| `CONFIG_ENV_OVERWRITE` | y | 允许覆盖 env 变量 |
| `CONFIG_ENV_IS_IN_UBI` | y | env 存储在 UBI volume 中 |
| `CONFIG_SYS_REDUNDAND_ENVIRONMENT` | y | 冗余 env（ubootenv + ubootenv2） |
| `CONFIG_ENV_UBI_PART` | "ubi" | env 所在 UBI 分区名 |
| `CONFIG_ENV_UBI_VOLUME` | "ubootenv" | 主 env volume 名 |
| `CONFIG_ENV_UBI_VOLUME_REDUND` | "ubootenv2" | 冗余 env volume 名 |
| `CONFIG_SYS_RELOC_GD_ENV_ADDR` | y | 运行时重定位 env 地址 |
| `CONFIG_USE_DEFAULT_ENV_FILE` | y | 使用外部默认 env 文件 |
| `CONFIG_ENV_VARS_UBOOT_RUNTIME_CONFIG` | y | 运行时配置 env 变量 |
| `CONFIG_VERSION_VARIABLE` | y | `ver` 变量包含 U-Boot 版本 |
| `CONFIG_NETCONSOLE` | y | 网络控制台支持 |
| `CONFIG_USE_IPADDR` | y | 固定 IP 地址 |
| `CONFIG_IPADDR` | "192.168.1.1" | U-Boot 默认 IP |
| `CONFIG_USE_SERVERIP` | y | 固定 server IP |
| `CONFIG_SERVERIP` | "192.168.1.254" | TFTP server IP |
| `CONFIG_BUTTON` | y | 按键支持 |
| `CONFIG_BUTTON_GPIO` | y | GPIO 按键支持 |
| `CONFIG_CLK` | y | 时钟框架 |
| `CONFIG_GPIO_HOG` | y | GPIO hog（自动配置 GPIO） |
| `CONFIG_LED` | y | LED 支持 |
| `CONFIG_LED_BLINK` | y | LED 闪烁支持 |
| `CONFIG_LED_GPIO` | y | GPIO LED 支持 |
| `CONFIG_MTD` | y | MTD 支持 |
| `CONFIG_DM_MTD` | y | Driver Model MTD |
| `CONFIG_MTD_SPI_NAND` | y | SPI NAND 支持 |
| `CONFIG_DM_SPI_FLASH` | y | Driver Model SPI flash |
| `CONFIG_MTD_UBI_FASTMAP` | y | UBI FastMap（加速 attach） |
| `CONFIG_PHY_FIXED` | y | fixed-link PHY |
| `CONFIG_MEDIATEK_ETH` | y | MediaTek 以太网驱动 |
| `CONFIG_PCIE_MEDIATEK` | y | MediaTek PCIe 控制器 |
| `CONFIG_PHY` | y | PHY 框架 |
| `CONFIG_PHY_MTK_TPHY` | y | MediaTek T-PHY（PCIe/USB PHY） |
| `CONFIG_PINCTRL` | y | pinctrl 框架 |
| `CONFIG_PINCONF` | y | pin config 支持 |
| `CONFIG_PINCTRL_MT7988` | y | MT7988 pinctrl 驱动 |
| `CONFIG_POWER_DOMAIN` | y | 电源域框架 |
| `CONFIG_MTK_POWER_DOMAIN` | y | MediaTek 电源域驱动 |
| `CONFIG_DM_REGULATOR` | y | 稳压器框架 |
| `CONFIG_DM_REGULATOR_FIXED` | y | 固定稳压器 |
| `CONFIG_DM_REGULATOR_GPIO` | y | GPIO 控制稳压器 |
| `CONFIG_DM_PWM` | y | PWM 框架 |
| `CONFIG_PWM_MTK` | y | MediaTek PWM 驱动 |
| `CONFIG_RAM` | y | RAM 驱动（Driver Model RAM） |
| `CONFIG_SCSI` | y | SCSI 支持 |
| `CONFIG_DM_SERIAL` | y | Driver Model 串口 |
| `CONFIG_MTK_SERIAL` | y | MediaTek 串口驱动 |
| `CONFIG_SPI` | y | SPI 框架 |
| `CONFIG_DM_SPI` | y | Driver Model SPI |
| `CONFIG_MTK_SPIM` | y | MediaTek SPI master 驱动 |
| `CONFIG_ZSTD` | y | ZSTD 解压支持 |
| `CONFIG_HEXDUMP` | y | hexdump 命令 |
| `CONFIG_LMB_MAX_REGIONS` | 64 | LMB（逻辑内存块）最大区域数 |

## 3. env 默认变量完整列表

v1 和 v2 的 env 文件各 56 行，**仅 4 行不同**（TFTP 文件名中的版本号）。

| 变量名 | v1 值 | v2 值 | 说明 |
|--------|-------|-------|------|
| `ethaddr_factory` | `mtd read factory 0x46000000 0x0 0x1e0022 && env readmem -b ethaddr 0x461e001c 0x6 ; setenv ethaddr_factory` | 同左 | 从 factory 分区读取 MAC 地址：读取 factory 分区前 0x1e0022 字节到 0x46000000，从偏移 0x1e001c 处提取 6 字节 MAC，然后自删除 |
| `ipaddr` | 192.168.1.1 | 同左 | U-Boot IP 地址 |
| `serverip` | 192.168.1.254 | 同左 | TFTP server IP |
| `loadaddr` | 0x50000000 | 同左 | 加载地址 |
| `bootargs` | `console=ttyS0,115200n1 pci=pcie_bus_perf root=/dev/fit0 rootwait ubi.block=0,fit` | 同左 | 内核命令行参数 |
| `bootconf` | config-1 | 同左 | FIT image 配置名 |
| `bootcmd` | `if pstore check ; then run boot_recovery ; else run boot_ubi ; fi` | 同左 | 主启动命令：pstore 检测到崩溃则走 recovery，否则正常 UBI 启动 |
| `bootdelay` | 3 | 同左 | 启动延迟 3 秒（注：defconfig 编译值为 30，env 覆盖为 3） |
| `bootfile` | `immortalwrt-mediatek-filogic-tplink_tl-7dr7230-v1-initramfs-recovery.itb` | `...v2...` | TFTP recovery 文件名 |
| `bootfile_bl2` | `immortalwrt-mediatek-filogic-tplink_tl-7dr7230-v1-preloader.bin` | `...v2...` | TFTP BL2 preloader 文件名 |
| `bootfile_fip` | `immortalwrt-mediatek-filogic-tplink_tl-7dr7230-v1-bl31-uboot.fip` | `...v2...` | TFTP FIP（BL31+U-Boot）文件名 |
| `bootfile_upg` | `immortalwrt-mediatek-filogic-tplink_tl-7dr7230-v1-squashfs-sysupgrade.itb` | `...v2...` | TFTP sysupgrade 文件名 |
| `bootled_pwr` | green:status | 同左 | 正常启动 LED（绿色） |
| `bootled_rec` | red:status | 同左 | recovery LED（红色） |
| `bootmenu_confirm_return` | `askenv - Press ENTER to return to menu ; bootmenu 60` | 同左 | 菜单操作后等待回车返回，超时 60 秒 |
| `bootmenu_default` | 0 | 同左 | 默认菜单项索引 |
| `bootmenu_delay` | 0 | 同左 | 菜单自动选择延迟 0 秒（立即执行默认项） |
| `bootmenu_title` | `      [0;34m( ( ( [1;39mOpenWrt[0;34m ) ) )` | 同左 | 菜单标题（蓝色 ANSI 颜色） |
| `bootmenu_0` | `Initialize environment.=run _firstboot` | 同左 | 菜单项 0：初始化环境（首次启动） |
| `bootmenu_0d` | `Run default boot command.=run boot_default` | 同左 | 菜单项 0 的替代项（firstboot 后替换 bootmenu_0） |
| `bootmenu_1` | `Boot system via TFTP.=run boot_tftp ; run bootmenu_confirm_return` | 同左 | 菜单项 1：TFTP 启动（不写入 NAND） |
| `bootmenu_2` | `Boot production system from NAND.=run boot_production ; run bootmenu_confirm_return` | 同左 | 菜单项 2：从 NAND 启动生产系统 |
| `bootmenu_3` | `Boot recovery system from NAND.=run boot_recovery ; run bootmenu_confirm_return` | 同左 | 菜单项 3：从 NAND 启动 recovery |
| `bootmenu_4` | `Load production system via TFTP then write to NAND.=setenv noboot 1 ; setenv replacevol 1 ; run boot_tftp_production ; setenv noboot ; setenv replacevol ; run bootmenu_confirm_return` | 同左 | 菜单项 4：TFTP 下载生产固件并写入 NAND |
| `bootmenu_5` | `Load recovery system via TFTP then write to NAND.=setenv noboot 1 ; setenv replacevol 1 ; run boot_tftp_recovery ; setenv noboot ; setenv replacevol ; run bootmenu_confirm_return` | 同左 | 菜单项 5：TFTP 下载 recovery 并写入 NAND |
| `bootmenu_6` | `[31mLoad BL31+U-Boot FIP via TFTP then write to NAND.[0m=run boot_tftp_write_fip ; run bootmenu_confirm_return` | 同左 | 菜单项 6（红色警告）：TFTP 刷写 FIP |
| `bootmenu_7` | `[31mLoad BL2 preloader via TFTP then write to NAND.[0m=run boot_tftp_write_bl2 ; run bootmenu_confirm_return` | 同左 | 菜单项 7（红色警告）：TFTP 刷写 BL2 |
| `bootmenu_8` | `Reboot.=reset` | 同左 | 菜单项 8：重启 |
| `bootmenu_9` | `Reset all settings to factory defaults.=run reset_factory ; reset` | 同左 | 菜单项 9：恢复出厂设置后重启 |
| `boot_first` | `if button reset ; then led $bootled_rec on ; run boot_tftp_recovery ; setenv flag_recover 1 ; run boot_default ; fi ; bootmenu` | 同左 | 首次启动逻辑：按住 reset 键则 TFTP recovery，否则进菜单 |
| `boot_default` | `if env exists flag_recover ; then else run bootcmd ; fi ; run boot_recovery ; setenv replacevol 1 ; run boot_tftp_forever` | 同左 | 默认启动：无 flag_recover 则执行 bootcmd；失败后 recovery；再失败则无限 TFTP |
| `boot_production` | `led $bootled_pwr on ; run ubi_read_production && bootm $loadaddr#$bootconf ; led $bootled_pwr off` | 同左 | 启动生产系统：绿灯亮→读 UBI fit→bootm→绿灯灭 |
| `boot_recovery` | `led $bootled_rec on ; run ubi_read_recovery && bootm $loadaddr#$bootconf ; led $bootled_rec off` | 同左 | 启动 recovery：红灯亮→读 UBI recovery→bootm→红灯灭 |
| `boot_ubi` | `run boot_production ; run boot_recovery` | 同左 | 顺序尝试：先生产系统，失败再 recovery |
| `boot_tftp_forever` | `led $bootled_rec on ; while true ; do run boot_tftp_recovery ; sleep 1 ; done` | 同左 | 无限 TFTP recovery 循环（红灯常亮） |
| `boot_tftp_production` | `tftpboot $loadaddr $bootfile_upg && env exists replacevol && iminfo $loadaddr && run ubi_write_production ; if env exists noboot ; then else bootm $loadaddr#$bootconf ; fi` | 同左 | TFTP 下载 sysupgrade 固件：若 replacevol 则写入 NAND；若非 noboot 则启动 |
| `boot_tftp_recovery` | `tftpboot $loadaddr $bootfile && env exists replacevol && iminfo $loadaddr && run ubi_write_recovery ; if env exists noboot ; then else bootm $loadaddr#$bootconf ; fi` | 同左 | TFTP 下载 recovery 固件：若 replacevol 则写入 NAND；若非 noboot 则启动 |
| `boot_tftp` | `tftpboot $loadaddr $bootfile && bootm $loadaddr#$bootconf` | 同左 | 纯 TFTP 启动（不写入 NAND） |
| `boot_tftp_write_fip` | `tftpboot $loadaddr $bootfile_fip && run mtd_write_fip && run reset_factory` | 同左 | TFTP 刷写 FIP 后恢复出厂 |
| `boot_tftp_write_bl2` | `tftpboot $loadaddr $bootfile_bl2 && run mtd_write_bl2` | 同左 | TFTP 刷写 BL2 |
| `part_default` | production | 同左 | 默认分区名（未直接使用，保留参考） |
| `part_recovery` | recovery | 同左 | recovery 分区名（未直接使用，保留参考） |
| `reset_factory` | `ubi part ubi ; mw $loadaddr 0x0 0x800 ; ubi write $loadaddr ubootenv 0x800 ; ubi write $loadaddr ubootenv2 0x800` | 同左 | 恢复出厂：写 0x800 字节全零到 ubootenv 和 ubootenv2（清空 env） |
| `mtd_write_fip` | `mtd erase fip && mtd write fip $loadaddr` | 同左 | 擦写 FIP 分区 |
| `mtd_write_bl2` | `mtd erase bl2 && mtd write bl2 $loadaddr` | 同左 | 擦写 BL2 分区 |
| `ubi_create_env` | `ubi check ubootenv \|\| ubi create ubootenv 0x100000 dynamic ; ubi check ubootenv2 \|\| ubi create ubootenv2 0x100000 dynamic` | 同左 | 创建 UBI env volume（各 1MB），如不存在 |
| `ubi_prepare_rootfs` | `if ubi check rootfsdata ; then else if env exists rootfs_data_max ; then ubi create rootfs_data $rootfs_data_max dynamic \|\| ubi create rootfs_data - dynamic ; else ubi create rootfs_data - dynamic ; fi ; fi` | 同左 | 准备 rootfs_data volume（如不存在则创建，支持 rootfs_data_max 指定大小） |
| `ubi_read_production` | `ubi read $loadaddr fit && iminfo $loadaddr && run ubi_prepare_rootfs` | 同左 | 从 UBI fit volume 读取生产固件并验证 + 准备 rootfs_data |
| `ubi_read_recovery` | `ubi check recovery && ubi read $loadaddr recovery` | 同左 | 从 UBI recovery volume 读取 recovery 固件 |
| `ubi_remove_rootfs` | `ubi check rootfs_data && ubi remove rootfs_data` | 同左 | 删除 rootfs_data volume（如存在） |
| `ubi_write_production` | `ubi check fit && ubi remove fit ; run ubi_remove_rootfs ; ubi create fit $filesize dynamic && ubi write $loadaddr fit $filesize` | 同左 | 写入生产固件到 fit volume（先删除旧 fit 和 rootfs_data） |
| `ubi_write_recovery` | `ubi check recovery && ubi remove recovery ; run ubi_remove_rootfs ; ubi create recovery $filesize dynamic && ubi write $loadaddr recovery $filesize` | 同左 | 写入 recovery 固件到 recovery volume（先删除旧 recovery 和 rootfs_data） |
| `_init_env` | `setenv _init_env ; run ubi_create_env ; saveenv ; saveenv` | 同左 | 初始化 env：创建 UBI volume，保存两次（冗余） |
| `_firstboot` | `setenv _firstboot ; run ethaddr_factory ; run _switch_to_menu ; run _init_env ; run boot_first` | 同左 | 首次启动完整流程：读 MAC→切换菜单模式→初始化 env→执行 boot_first |
| `_switch_to_menu` | `setenv _switch_to_menu ; setenv bootdelay 3 ; setenv bootmenu_delay 3 ; setenv bootmenu_0 $bootmenu_0d ; setenv bootmenu_0d ; run _bootmenu_update_title` | 同左 | 切换到菜单模式：设 bootdelay=3，菜单延迟=3，用 bootmenu_0d 替换 bootmenu_0（从"初始化环境"变为"执行默认启动"），更新标题加版本号 |
| `_bootmenu_update_title` | `setenv _bootmenu_update_title ; setenv bootmenu_title "$bootmenu_title       [33m$ver[0m"` | 同左 | 在菜单标题后追加黄色 U-Boot 版本号 |

## 4. bootcmd 启动流程

### 首次启动流程（_firstboot）

```
_firstboot（bootmenu_0 触发）
  ├─ 1. setenv _firstboot（自删除，确保只执行一次）
  ├─ 2. run ethaddr_factory（从 factory 分区读取 MAC 到 ethaddr）
  ├─ 3. run _switch_to_menu
  │     ├─ setenv bootdelay 3（从编译值 30 改为 3）
  │     ├─ setenv bootmenu_delay 3
  │     ├─ setenv bootmenu_0 $bootmenu_0d（菜单项 0 从"初始化环境"变为"执行默认启动"）
  │     ├─ setenv bootmenu_0d（清空临时变量）
  │     └─ setenv bootmenu_title "$bootmenu_title [33m$ver[0m"（标题追加版本号）
  ├─ 4. run _init_env
  │     ├─ run ubi_create_env（创建 ubootenv/ubootenv2 volume，各 1MB）
  │     ├─ saveenv（保存主 env）
  │     └─ saveenv（保存冗余 env）
  └─ 5. run boot_first
```

### boot_first 逻辑

```
boot_first
  ├─ if button reset（检测 reset 按键）
  │   ├─ YES: led red:status on
  │   │        run boot_tftp_recovery（TFTP 下载并尝试启动 recovery）
  │   │        setenv flag_recover 1（标记 recovery 标志）
  │   │        run boot_default
  │   └─ NO:  bootmenu（进入启动菜单）
```

### boot_default 逻辑

```
boot_default
  ├─ if env exists flag_recover
  │   ├─ YES: 跳过 bootcmd（已从 recovery 尝试过来）
  │   └─ NO:  run bootcmd（正常启动路径）
  ├─ run boot_recovery（上述失败后的 fallback：从 NAND 启动 recovery）
  ├─ setenv replacevol 1
  └─ run boot_tftp_forever（无限 TFTP recovery 循环，最后手段）
```

### bootcmd 逻辑（正常启动核心）

```
bootcmd
  ├─ if pstore check（检测 pstore 是否有崩溃记录）
  │   ├─ YES: run boot_recovery（崩溃恢复：从 NAND 启动 recovery）
  │   └─ NO:  run boot_ubi
  │            ├─ run boot_production
  │            │   ├─ led green:status on
  │            │   ├─ run ubi_read_production（读 UBI fit volume + iminfo 验证 + 准备 rootfs_data）
  │            │   ├─ bootm $loadaddr#config-1（启动 FIT image）
  │            │   └─ led green:status off（启动失败才走到这）
  │            └─ run boot_recovery（生产系统失败后的 fallback）
  │                ├─ led red:status on
  │                ├─ run ubi_read_recovery（读 UBI recovery volume）
  │                ├─ bootm $loadaddr#config-1
  │                └─ led red:status off
```

### 完整 fallback 链

```
_firstboot → boot_first → boot_default → bootcmd → boot_ubi
                                                      ├─ boot_production（NAND fit）
                                                      └─ boot_recovery（NAND recovery）
                                           ↓（全部失败）
                                     boot_recovery（再次尝试）
                                           ↓（失败）
                                     boot_tftp_forever（无限 TFTP recovery 循环）
```

### TFTP 启动分支

| 变量 | 触发条件 | 行为 |
|------|---------|------|
| `boot_tftp` | 菜单项 1 | TFTP 下载 recovery image 直接 bootm，不写入 NAND |
| `boot_tftp_production` | 菜单项 4 / boot_tftp_forever 间接 | TFTP 下载 sysupgrade image：若 replacevol=1 则写入 fit volume；若 noboot 未设则 bootm |
| `boot_tftp_recovery` | 菜单项 5 / boot_first / boot_tftp_forever | TFTP 下载 recovery image：若 replacevol=1 则写入 recovery volume；若 noboot 未设则 bootm |
| `boot_tftp_write_fip` | 菜单项 6 | TFTP 下载 FIP → 擦写 fip 分区 → reset_factory |
| `boot_tftp_write_bl2` | 菜单项 7 | TFTP 下载 BL2 → 擦写 bl2 分区 |
| `boot_tftp_forever` | boot_default 最终 fallback | 无限循环 boot_tftp_recovery + sleep 1 |

## 5. bootargs 完整内容

```
console=ttyS0,115200n1 pci=pcie_bus_perf root=/dev/fit0 rootwait ubi.block=0,fit
```

| 参数 | 值 | 含义 |
|------|-----|------|
| `console` | ttyS0,115200n1 | 控制台：UART0，波特率 115200，8N1 |
| `pci` | pcie_bus_perf | PCIe 总线性能模式（优化 PCIe 吞吐） |
| `root` | /dev/fit0 | 根文件系统：FIT image 中的第 0 个 rootfs |
| `rootwait` | — | 无限等待根文件系统就绪（适用于 UBI/NAND 等异步初始化设备） |
| `ubi.block=0,fit` | — | 在 UBI device 0 上创建名为 "fit" 的 block device（允许 block 级别访问 fit volume） |

**关键点**：
- `root=/dev/fit0` 配合 `ubi.block=0,fit`：内核通过 UBI block 层访问 fit volume，映射为 `/dev/fit0` 块设备
- `bootconf=config-1`：bootm 时使用 `bootm $loadaddr#config-1`，指定 FIT image 中的配置节点
- bootargs 在 U-Boot env 中硬编码，不通过 FDT 传递（`bootm` 会将 env bootargs 注入 FDT chosen 节点）

## 6. recovery 模式触发条件

共 **5 条路径**可进入 recovery 启动：

| # | 路径 | 触发条件 | 行为 |
|---|------|---------|------|
| 1 | **pstore 崩溃检测** | `bootcmd` 中 `pstore check` 返回 true（pstore 区域 0x42ff0000 有数据，表示上次内核崩溃） | `run boot_recovery`：从 NAND UBI recovery volume 启动 |
| 2 | **reset 按键（首次启动）** | `boot_first` 中 `button reset` 为 true（开机时按住 reset 键） | TFTP 下载 recovery → setenv flag_recover 1 → boot_default |
| 3 | **生产系统启动失败** | `boot_ubi` 中 `boot_production` 失败（ubi_read_production 或 bootm 失败） | 自动 fallback 到 `boot_recovery`：从 NAND UBI recovery volume 启动 |
| 4 | **bootmenu 手动选择** | 用户在菜单中选择项 3 | `run boot_recovery`：从 NAND 启动 recovery |
| 5 | **bootmenu 手动 TFTP recovery** | 用户在菜单中选择项 5 | TFTP 下载 recovery image 并写入 NAND recovery volume，然后启动 |

**pstore 机制详解**：
- pstore 内存地址：`0x42ff0000`（CONFIG_CMD_PSTORE_MEM_ADDR）
- pstore 位于 RAM 末尾区域，内核崩溃时写入 panic 记录
- U-Boot `pstore check` 命令检查该区域是否有有效 pstore 记录
- 如果有 → 说明上次启动内核崩溃 → 自动进入 recovery
- recovery 成功启动后，内核应清除 pstore 记录

**flag_recover 机制**：
- `boot_first` 中 reset 按键触发 TFTP recovery 后设置 `flag_recover=1`
- `boot_default` 检查 `flag_recover`：如果存在则跳过 `bootcmd`（因为已经尝试过 TFTP recovery），直接走 NAND recovery → TFTP forever
- 这是一个一次性的"已尝试过 recovery"标记

## 7. NMBM 初始化

**补丁 472 不包含任何 NMBM 代码。**

- defconfig 中**没有** `CONFIG_NMBM` 或相关配置
- DTS 中没有 NMBM 节点
- env 脚本中没有 NMBM 相关命令
- SPI-NAND 直接通过 `MTD_SPI_NAND` + `DM_MTD` + `CMD_MTD` + `CMD_UBI` 管理

**结论**：该设备的 SPI-NAND 坏块管理完全依赖 UBI 层（UBI 自带坏块管理），不使用 MTK NMBM（NAND Mapping Bad Block Management）。这是与其他 MT7988 设备（如使用 NMBM 的设备）的一个显著区别。

## 8. DDR calibration

**补丁 472 不包含任何 DDR calibration 代码。**

- defconfig 中有 `CONFIG_RAM=y`（Driver Model RAM），但没有具体频率/时序参数
- DTS 中 memory 节点仅声明地址和大小：`reg = <0 0x40000000 0 0x20000000>`（512MB @ 0x40000000）
- DDR 初始化由 **BL2 preloader** 完成（在 U-Boot/FIP 之前运行），不在 U-Boot 补丁范围内

**内存配置（从 DTS 提取）**：
- 起始地址：0x40000000
- 大小：0x20000000 = 512MB
- bank 数：1（CONFIG_NR_DRAM_BANKS=1）

## 9. bootmenu 实现

### 菜单项列表

| 索引 | 标题 | 动作 | 颜色/备注 |
|------|------|------|----------|
| 0 | Initialize environment. | `run _firstboot` | 首次启动时显示；firstboot 后被替换为 bootmenu_0d |
| 0d | Run default boot command. | `run boot_default` | firstboot 后替换 bootmenu_0 |
| 1 | Boot system via TFTP. | `run boot_tftp ; run bootmenu_confirm_return` | — |
| 2 | Boot production system from NAND. | `run boot_production ; run bootmenu_confirm_return` | — |
| 3 | Boot recovery system from NAND. | `run boot_recovery ; run bootmenu_confirm_return` | — |
| 4 | Load production system via TFTP then write to NAND. | `setenv noboot 1 ; setenv replacevol 1 ; run boot_tftp_production ; ...` | — |
| 5 | Load recovery system via TFTP then write to NAND. | `setenv noboot 1 ; setenv replacevol 1 ; run boot_tftp_recovery ; ...` | — |
| 6 | Load BL31+U-Boot FIP via TFTP then write to NAND. | `run boot_tftp_write_fip ; run bootmenu_confirm_return` | **红色**（危险操作） |
| 7 | Load BL2 preloader via TFTP then write to NAND. | `run boot_tftp_write_bl2 ; run bootmenu_confirm_return` | **红色**（危险操作） |
| 8 | Reboot. | `reset` | — |
| 9 | Reset all settings to factory defaults. | `run reset_factory ; reset` | — |

### 菜单行为参数

| 参数 | 值 | 说明 |
|------|-----|------|
| `bootmenu_default` | 0 | 默认选中项 0（首次启动=初始化环境；之后=执行默认启动） |
| `bootmenu_delay` | 0（初始）→ 3（firstboot 后） | 菜单自动执行延迟：初始 0 秒（立即执行 firstboot）；firstboot 后 3 秒 |
| `bootmenu_title` | `( ( ( OpenWrt ) ) )` + 版本号 | 蓝色标题 + 黄色版本号 |
| `bootmenu_confirm_return` | `askenv - Press ENTER to return to menu ; bootmenu 60` | 操作完成后等待回车返回菜单，超时 60 秒自动返回 |

### 菜单显示与交互逻辑

1. **首次启动**：`bootmenu_delay=0`，`bootmenu_default=0` → 立即执行 `bootmenu_0`（`run _firstboot`）
2. **firstboot 后**：`_switch_to_menu` 将 `bootmenu_0` 替换为 `bootmenu_0d`（`run boot_default`），设置 `bootmenu_delay=3`
3. **正常菜单显示**：3 秒倒计时，用户可按键选择；超时执行默认项（`boot_default`）
4. **菜单项执行后**：`bootmenu_confirm_return` 等待回车，超时 60 秒返回菜单
5. **bootdelay**：env 中 `bootdelay=3`，autoboot 3 秒倒计时期间按任意键进入菜单

### 与补丁 010/011/012 的交互

补丁 010/011/012 修改 U-Boot 通用菜单代码（`common/menu.c`、`cmd/bootmenu.c`），对 472 的 bootmenu 行为有直接影响：

| 补丁 | 修改内容 | 对 472 的影响 |
|------|---------|-------------|
| 010 | 修复 `bootmenu_loop` 中 ESC 键检测：在 10ms 超时后再次检查 `tstc()`，避免方向键序列被误判为 ESC | **高**：串口菜单导航时方向键不再被误判为退出，菜单操作更可靠 |
| 011 | 给 `menu_create()` 添加 `need_reprint` 回调，菜单内容未变时跳过重新打印 | **中**：减少串口流量，菜单浏览更流畅 |
| 012 | 实现 `bootmenu_need_reprint()`：比较 `last_active` 和 `active`，仅在选中项变化时重绘 | **中**：配合 011 实现按需重绘，在 `bootmenu_confirm_return` 的 60 秒等待循环中减少不必要刷新 |

## 10. LED/按键 GPIO

### LED

| LED 标签 | GPIO 编号 | 活跃电平 | 用途 |
|----------|----------|---------|------|
| `red:status` | GPIO 53 | GPIO_ACTIVE_HIGH（高电平亮） | recovery 指示灯（`bootled_rec`） |
| `green:status` | GPIO 54 | GPIO_ACTIVE_HIGH（高电平亮） | 正常/电源指示灯（`bootled_pwr`） |

**LED 在启动流程中的使用**：
- `boot_production`：绿灯亮 → bootm → 绿灯灭（失败）
- `boot_recovery`：红灯亮 → bootm → 红灯灭（失败）
- `boot_first` 中 reset 按键：红灯亮（进入 TFTP recovery）
- `boot_tftp_forever`：红灯亮（无限 TFTP 循环）

### 按键

| 按键标签 | GPIO 编号 | 活跃电平 | Linux 事件码 | 用途 |
|----------|----------|---------|-------------|------|
| `reset` | GPIO 13 | GPIO_ACTIVE_LOW（低电平有效） | KEY_RESTART (0x167) | 恢复出厂/进入 recovery |
| `mesh` | GPIO 14 | GPIO_ACTIVE_LOW（低电平有效） | BTN_9 (0x109) | Mesh 功能键（U-Boot 阶段未使用） |

**按键在 U-Boot 中的使用**：
- `boot_first` 中通过 `button reset` 命令检测 reset 按键状态
- `button` 命令由 `CONFIG_BUTTON=y` + `CONFIG_BUTTON_GPIO=y` 提供
- DTS 中 `gpio-keys` 节点定义了按键的 GPIO 映射
- mesh 按键在 U-Boot 阶段未被 env 脚本使用，仅定义在 DTS 中供内核使用

## 11. 板级初始化代码

**补丁 472 不包含任何 C 语言板级初始化代码**（无 board.c、misc.c 等）。

板级初始化依赖 MT7988 通用代码 + env 脚本：

| 初始化阶段 | 实现方式 | 说明 |
|-----------|---------|------|
| `board_init_f` | MT7988 通用代码 | 早期初始化（时钟、DDR 已由 BL2 完成） |
| `board_init` | MT7988 通用代码 | 基本板级初始化 |
| `board_late_init` | MT7988 通用代码 + env 脚本 | defconfig 启用 `CONFIG_BOARD_LATE_INIT=y`；通用代码执行后，env 中的 `_firstboot`/`boot_first` 脚本完成设备特定逻辑 |
| `misc_init_r` | MT7988 通用代码 | 可能在此时设置 MAC 地址等（由通用代码处理） |
| `ft_system_setup` | MT7988 通用代码 | `CONFIG_OF_SYSTEM_SETUP=y` 启用；通用代码可能修改 FDT（如内存、reserved 区等） |

**设备特定逻辑全部通过 env 脚本实现**：
- MAC 地址读取：`ethaddr_factory` 脚本
- 首次初始化：`_firstboot` → `_init_env` → `ubi_create_env`
- 启动逻辑：`boot_first` / `boot_default` / `bootcmd` / `boot_ubi`
- recovery 检测：`pstore check` + `button reset` + `flag_recover`

## 12. U-Boot 传递给内核的设备树修改

### FDT 来源
- `CONFIG_OF_EMBED=y`：DTB 内嵌在 U-Boot 二进制中
- `CONFIG_DEFAULT_FDT_FILE="mediatek/mt7988d-tplink-tl-7dr7230-v1.dtb"`（v2 对应 v2）
- `CONFIG_OF_SYSTEM_SETUP=y`：U-Boot 在 `ft_system_setup()` 中可修改 FDT

### bootm 传参
- `bootm $loadaddr#$bootconf`：$loadaddr 是 FIT image 地址，$bootconf=config-1
- FIT image 内部包含 kernel + dtb + rootfs
- U-Boot 从 FIT 中提取 dtb，执行 `ft_system_setup()` 修改后传给内核
- bootargs 通过 env `bootargs` 变量注入 FDT chosen 节点

### U-Boot 自身 DTS 内容（传给 U-Boot 驱动，非传给内核）

U-Boot DTS（`mt7988d-tplink-tl-7-dr-common.dtsi`）定义了 U-Boot 运行时的硬件描述：

**memory 节点**：
```
memory@40000000 {
    device_type = "memory";
    reg = <0 0x40000000 0 0x20000000>;  // 512MB @ 0x40000000
};
```

**稳压器**：
- `reg_3p3v`：3.3V fixed，always-on，boot-on
- `reg_1p8v`：1.8V fixed，always-on，boot-on

**以太网**：
```
&eth {
    mediatek,gmac-id = <0>;
    phy-mode = "usxgmii";
    mediatek,switch = "mt7988";
    fixed-link { speed = <1000>; full-duplex; pause; };
};
```
- GMAC ID 0，USXGMII 模式（10G SerDes），但 fixed-link 设为 1000Mbps
- 使用 mt7988 内置 switch

**SPI0 + SPI-NAND**：
```
spi-max-frequency = <52000000>;  // 52MHz
spi-rx-bus-width = <4>;          // Quad SPI 读
spi-tx-bus-width = <4>;          // Quad SPI 写
```
- SPI 属性：must_tx, enhance_timing, dma_ext, ipm_design, support_quad, tick_dly=2, sample_sel=0

**NAND 分区布局**：

| 分区名 | 偏移 | 大小 | 说明 |
|--------|------|------|------|
| bl2 | 0x000000 | 0x100000 (1MB) | BL2 preloader |
| u-boot-env | 0x100000 | 0x080000 (512KB) | U-Boot env 备份（实际 env 在 UBI 中，此分区保留） |
| factory | 0x180000 | 0x400000 (4MB) | 出厂数据（含 MAC 地址 @ offset 0x1e001c） |
| fip | 0x580000 | 0x200000 (2MB) | FIP（BL31 + U-Boot） |
| ubi | 0x780000 | 0x7080000 (112.5MB) | UBI 分区（含 fit/recovery/ubootenv/ubootenv2/rootfs_data volumes） |

**总 NAND 范围**：0x0 ~ 0x7800000 = 120MB（推测为 128MB NAND，末尾 8MB 未分区或保留）

### factory 分区 MAC 地址位置
- `ethaddr_factory` 读取 factory 分区前 0x1e0022 字节
- MAC 地址位于偏移 0x1e001c（距 factory 分区起始约 1.87MB）
- 绝对 NAND 地址：0x180000 + 0x1e001c = 0x35e001c

## 13. 编译/启动影响分析

### 影响编译的配置

| 配置项 | 影响 |
|--------|------|
| `CONFIG_OF_EMBED=y` | DTB 编译进 U-Boot 二进制，不需要单独加载 DTB |
| `CONFIG_DEFAULT_ENV_FILE="tplink_tl-7dr7230-vX_env"` | 编译时将 env 文件嵌入 U-Boot |
| `CONFIG_ENV_IS_IN_UBI=y` + `CONFIG_SYS_REDUNDAND_ENVIRONMENT=y` | env 存储在 UBI 双 volume 中 |
| `CONFIG_MTD_SPI_NAND=y` | 编译 SPI-NAND 驱动 |
| `CONFIG_MTD_UBI_FASTMAP=y` | 编译 UBI FastMap 支持 |
| `CONFIG_ZSTD=y` | 编译 ZSTD 解压（用于压缩内核） |
| `CONFIG_CMD_PSTORE=y` | 编译 pstore 命令 |
| `CONFIG_FIT=y` | 编译 FIT image 支持 |
| `CONFIG_LED_BLINK=y` | 编译 LED 闪烁支持 |
| `CONFIG_BUTTON_GPIO=y` | 编译 GPIO 按键驱动 |
| `CONFIG_OF_SYSTEM_SETUP=y` | 编译 ft_system_setup 调用 |
| `CONFIG_BOARD_LATE_INIT=y` | 编译 board_late_init 调用 |
| `CONFIG_CMD_UBI_RENAME=y` | 编译 UBI volume 重命名命令 |

### 影响启动序列的配置/变量

| 项目 | 影响 |
|------|------|
| `CONFIG_BOOTDELAY=30` (defconfig) | 编译时 bootdelay=30s（首次启动，给串口连接时间） |
| `bootdelay=3` (env) | env 覆盖为 3s（firstboot 后生效） |
| `CONFIG_AUTOBOOT_KEYED=y` + `CONFIG_AUTOBOOT_MENU_SHOW=y` | autoboot 期间按键可进入菜单 |
| `CONFIG_PRE_CONSOLE_BUFFER=y` + `CONFIG_PRE_CON_BUF_ADDR=0x4007EF00` | 保存 UART 初始化前的日志，UART 就绪后回放 |
| `CONFIG_CMD_PSTORE_MEM_ADDR=0x42ff0000` | pstore 区域地址，影响崩溃检测 |
| `bootmenu_delay=0 → 3` | 首次启动菜单立即执行 firstboot；之后 3 秒倒计时 |
| `CONFIG_MTD_UBI_FASTMAP=y` | UBI attach 时使用 FastMap，加速启动 |
| `CONFIG_NR_DRAM_BANKS=1` | 单 DRAM bank，影响内存布局 |

### 启动时序

```
BL2 (preloader, bl2 分区)
  ├─ DDR 初始化 + 基本时钟
  ├─ 加载 FIP (fip 分区)
  └─ 跳转到 BL31

BL31 (ARM Trusted Firmware, in FIP)
  ├─ Secure world 初始化
  └─ 跳转到 U-Boot (in FIP)

U-Boot (in FIP)
  ├─ board_init_f: 早期初始化
  ├─ relocate: 重定位到 RAM 高地址
  ├─ board_init: 基本初始化
  ├─ misc_init_r: 杂项初始化
  ├─ board_late_init: 后期初始化
  ├─ autoboot: bootdelay 倒计时
  │   ├─ 首次: bootmenu_delay=0 → 立即执行 _firstboot
  │   └─ 之后: bootdelay=3 → 按键进菜单 or 执行 bootcmd
  ├─ bootcmd: pstore check → boot_ubi / boot_recovery
  └─ bootm: 加载 FIT image → ft_system_setup → 跳转内核
```

## 14. 排障索引

### U-Boot 阶段排障时需要查看的代码位置

| 问题 | 查看位置 | 说明 |
|------|---------|------|
| U-Boot 无法启动 | `bl2` 分区 (0x0) + `fip` 分区 (0x580000) | 检查 BL2/FIP 是否完整 |
| 串口无输出 | DTS `&uart0` 节点 + `CONFIG_DEBUG_UART_BASE=0x11000000` | UART0 基址 0x11000000，40MHz 时钟 |
| 早期日志丢失 | `CONFIG_PRE_CON_BUF_ADDR=0x4007EF00` | pre-console 缓冲区，UART 就绪后回放 |
| MAC 地址错误 | env `ethaddr_factory` + factory 分区 offset 0x1e001c | MAC 从 factory 分区读取 |
| env 丢失/损坏 | UBI volume `ubootenv`/`ubootenv2` (各 1MB) | 冗余 env，双重备份 |
| 首次启动异常 | env `_firstboot` / `_init_env` / `ubi_create_env` | 检查 UBI volume 创建是否成功 |
| 无法进入菜单 | 补丁 010 (`common/menu.c` bootmenu_loop) | ESC 键检测逻辑修复 |
| 菜单刷新异常 | 补丁 011/012 (`cmd/bootmenu.c` need_reprint) | 菜单重绘逻辑 |
| NAND 读写错误 | DTS `spi_nand@0` 节点 (52MHz, Quad SPI) | 检查 SPI 时序和频率 |
| UBI attach 慢 | `CONFIG_MTD_UBI_FASTMAP=y` | 确认 FastMap 是否生效 |
| 误进 recovery | env `bootcmd` 中 `pstore check` | 检查 pstore 区域 0x42ff0000 是否有误数据 |
| reset 按键无响应 | DTS `button-reset` GPIO 13 + `CONFIG_BUTTON_GPIO=y` | 检查 GPIO 13 配置 |
| LED 不亮 | DTS `led_status_green` GPIO 54 / `led_status_red` GPIO 53 | 检查 GPIO 活跃电平（均为 HIGH） |
| bootm 失败 | env `boot_production` / `boot_recovery` + `bootconf=config-1` | 检查 FIT image 完整性和 config 节点 |
| TFTP 下载失败 | env `ipaddr=192.168.1.1` / `serverip=192.168.1.254` | 检查网络配置和 TFTP server |
| 内核启动后无根文件系统 | bootargs `root=/dev/fit0` + `ubi.block=0,fit` | 检查 UBI fit volume 和 ubi.block |
| PCIe 设备不识别 | bootargs `pci=pcie_bus_perf` + `CONFIG_PCIE_MEDIATEK=y` | 检查 PCIe 链路训练 |

### 关键地址速查

| 地址 | 用途 |
|------|------|
| 0x40000000 | DDR 起始地址（512MB） |
| 0x4007EF00 | pre-console 缓冲区 |
| 0x41e00000 | U-Boot TEXT_BASE |
| 0x42ff0000 | pstore 区域 |
| 0x46000000 | factory 分区读取缓冲区 |
| 0x461e001c | ethaddr 在 factory 数据中的偏移（0x46000000 + 0x1e001c） |
| 0x50000000 | 默认 loadaddr（kernel/recovery 加载地址） |

### 关键分区地址速查

| 分区 | NAND 偏移 | 大小 |
|------|----------|------|
| bl2 | 0x000000 | 1MB |
| u-boot-env | 0x100000 | 512KB |
| factory | 0x180000 | 4MB |
| fip | 0x580000 | 2MB |
| ubi | 0x780000 | 112.5MB |

### UBI volume 布局（在 ubi 分区内）

| volume 名 | 大小 | 用途 |
|-----------|------|------|
| ubootenv | 1MB (0x100000) | 主 env |
| ubootenv2 | 1MB (0x100000) | 冗余 env |
| fit | 动态 | 生产系统 FIT image |
| recovery | 动态 | recovery FIT image |
| rootfs_data | 动态 | 可写 rootfs 数据 |
