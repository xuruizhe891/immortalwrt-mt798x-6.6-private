# OpenWrt Image / Recovery / Sysupgrade 研究记录（TL-7DR7230 v2）

> **研究目标**：梳理 TL-7DR7230 v2 在 `mediatek/filogic_a73` 子目标下的镜像生成、FIT 打包、`initramfs` recovery、`sysupgrade` 刷写与 overlay 持久化机制，明确各产物用途、关键 Makefile/脚本字段以及现场排查命令。
>
> **阅读前提**：本仓库基于 ImmortalWrt 24.10.2 / Linux 6.6，平台为 MT7988D + MT7992；镜像使用 U-Boot FIT 格式，NAND 上采用 UBI 分区布局。

---

## 1. 5 行摘要

1. TL-7DR7230 v2 主要产出四种文件：`preloader.bin`（BL2）、`bl31-uboot.fip`（BL31 + U-Boot）、`initramfs-recovery.itb`（内存救援系统）、`squashfs-sysupgrade.itb`（生产固件）。
2. `target/linux/mediatek/image/filogic_a73.mk` 通过 `DEVICE_DTS`、`KERNEL_INITRAMFS`、`IMAGES`、`ARTIFACTS` 控制产物；FIT 由 `scripts/mkits.sh` 生成 ITS，再由 `mkimage` 把 dtb + kernel + rootfs/initrd 打包成 `.itb`。
3. `initramfs-recovery.itb` 将 rootfs 作为 `initrd` 嵌入 FIT，全程运行在 RAM，不写入闪存，配置不保留；`squashfs-sysupgrade.itb` 把 rootfs 以 FIT loadable 形式外挂，最终写入 UBI `fit` 卷，overlay 由 `rootfs_data` 卷承载。
4. `target/linux/mediatek/filogic_a73/base-files/lib/upgrade/platform.sh` 对 v2 使用 `fit_do_upgrade` → `nand_do_upgrade` → `nand_upgrade_fit` 路径，将 FIT 更新到 UBI `fit` 卷；`files/lib/preinit/79_create_rootfs_data` 在 `80_mount_root` 前自动补建缺失的 `rootfs_data` 卷，解决 U-Boot 选项 5 刷机后 overlay 只读问题。
5. 本地构建镜像的签名密钥与设备当前预置公钥不一致，会导致 LuCI 网页 sysupgrade 校验失败；已按 `docs/archive/UNSHELVEABLE_ISSUES.md` 的 `U-17` 通过 `make target/install BUILD_KEY=` 取消镜像签名。

---

## 2. 本设备（TL-7DR7230 v2）产出的镜像类型

构建完成后，产物位于：

```
bin/targets/mediatek/filogic_a73/
```

| 产物 | 构建来源 | 用途 | 是否写入闪存 |
|------|----------|------|--------------|
| `preloader.bin` | `ARTIFACT/preloader.bin := mt7988-bl2 spim-nand-ddr3` | 芯片 Boot ROM 加载的第一阶段加载器（BL2） | 是，写入 NAND `bl2` 区 |
| `bl31-uboot.fip` | `ARTIFACT/bl31-uboot.fip := mt7988-bl31-uboot tplink_tl-7dr7230-v2` | ARM Trusted Firmware（BL31）+ U-Boot 的 FIP 包 | 是，写入 NAND `fip` 区 |
| `initramfs-recovery.itb` | `KERNEL_INITRAMFS := kernel-bin \| lzma \| fit lzma ... with-initrd` | 救援/测试镜像，运行在内存中 | 否（仅临时 TFTP 启动） |
| `squashfs-sysupgrade.itb` | `IMAGE/sysupgrade.itb := append-kernel \| fit gzip ... external-with-rootfs` | 日常升级/首次刷机的生产固件 | 是，写入 UBI `fit` 卷 |

实际文件名示例（v7.4）：

- `immortalwrt-v7.4-r184+37-1301e9b8a1-mediatek-filogic_a73-tplink_tl-7dr7230-v2-preloader.bin`
- `immortalwrt-v7.4-r184+37-1301e9b8a1-mediatek-filogic_a73-tplink_tl-7dr7230-v2-bl31-uboot.fip`
- `immortalwrt-v7.4-r184+37-1301e9b8a1-mediatek-filogic_a73-tplink_tl-7dr7230-v2-initramfs-recovery.itb`
- `immortalwrt-v7.4-r184+37-1301e9b8a1-mediatek-filogic_a73-tplink_tl-7dr7230-v2-squashfs-sysupgrade.itb`

---

## 3. `filogic_a73.mk` 中 Device 定义的关键字段

TL-7DR7230 v1/v2 共享 `Device/tplink_tl-7dr-common`，v2 仅覆盖 `DEVICE_VARIANT`、`DEVICE_DTS` 与 `ARTIFACT` 参数：

```makefile
define Device/tplink_tl-7dr-common
  DEVICE_VENDOR := TP-Link
  DEVICE_DTS_DIR := ../dts
  DEVICE_DTS_LOADADDR := 0x45f00000
  DEVICE_PACKAGES := mt798x-2p5g-phy-firmware-internal kmod-mt7992-firmware mt7988-wo-firmware
  KERNEL_LOADADDR := 0x46000000
  UBINIZE_OPTS := -E 5
  BLOCKSIZE := 128k
  PAGESIZE := 2048
  KERNEL_IN_UBI := 1
  UBOOTENV_IN_UBI := 1
  IMAGES := sysupgrade.itb
  KERNEL_INITRAMFS_SUFFIX := -recovery.itb
  KERNEL := kernel-bin | gzip
  KERNEL_INITRAMFS := kernel-bin | lzma | \
    fit lzma $$(KDIR)/image-$$(firstword $$(DEVICE_DTS)).dtb with-initrd | pad-to 64k
  IMAGE/sysupgrade.itb := append-kernel | \
    fit gzip $$(KDIR)/image-$$(firstword $$(DEVICE_DTS)).dtb external-with-rootfs | append-metadata
  ARTIFACTS := preloader.bin bl31-uboot.fip
endef

define Device/tplink_tl-7dr7230-v2
  DEVICE_MODEL := TL-7DR7230
  DEVICE_VARIANT := v2
  DEVICE_DTS := mt7988d-tplink-tl-7dr7230-v2
  ARTIFACT/preloader.bin := mt7988-bl2 spim-nand-ddr3
  ARTIFACT/bl31-uboot.fip := mt7988-bl31-uboot tplink_tl-7dr7230-v2
  $(call Device/tplink_tl-7dr-common)
endef
TARGET_DEVICES += tplink_tl-7dr7230-v2
```

关键字段含义：

| 字段 | 说明 |
|------|------|
| `DEVICE_DTS` | 设备树源文件，决定内核使用 `mt7988d-tplink-tl-7dr7230-v2.dts` |
| `DEVICE_DTS_DIR` | 设备树相对目录为 `target/linux/mediatek/dts/` |
| `DEVICE_DTS_LOADADDR` | FDT 加载地址 `0x45f00000` |
| `KERNEL_LOADADDR` | 内核加载/入口地址 `0x46000000` |
| `KERNEL` | 普通内核流水线：`kernel-bin \| gzip` |
| `KERNEL_INITRAMFS` | initramfs 内核流水线：`kernel-bin \| lzma \| fit lzma <dtb> with-initrd \| pad-to 64k`，产物后缀为 `-recovery.itb` |
| `IMAGES` | 最终镜像列表，仅 `sysupgrade.itb` |
| `IMAGE/sysupgrade.itb` | 生产固件流水线：`append-kernel \| fit gzip <dtb> external-with-rootfs \| append-metadata` |
| `ARTIFACTS` | 附加产物：`preloader.bin`、`bl31-uboot.fip` |
| `KERNEL_IN_UBI` / `UBOOTENV_IN_UBI` | 内核与 U-Boot env 放在 UBI 卷中 |
| `BLOCKSIZE` / `PAGESIZE` / `UBINIZE_OPTS` | NAND 物理参数与 UBI 额外擦除计数（`-E 5`） |

---

## 4. FIT 打包流程

### 4.1 命令入口：`include/image-commands.mk` 的 `Build/fit`

```makefile
define Build/fit
	$(call locked,$(TOPDIR)/scripts/mkits.sh \
		-D $(DEVICE_NAME) -o $@.its -k $@ \
		-C $(word 1,$(1)) \
		$(if $(word 2,$(1)), -d $(KERNEL_BUILD_DIR)/image-$$(basename $(word 2,$(1)))) \
		$(if $(findstring with-rootfs,$(word 3,$(1))),-r $(IMAGE_ROOTFS)) \
		$(if $(findstring with-initrd,$(word 3,$(1))), -i $(KERNEL_BUILD_DIR)/initrd...cpio.lzma) \
		-a $(KERNEL_LOADADDR) -e $(KERNEL_LOADADDR) \
		-c "config-1" -A $(LINUX_KARCH) -v $(LINUX_VERSION), gen-cpio...)
	PATH=$(LINUX_DIR)/scripts/dtc:$(PATH) mkimage \
		$(if $(findstring external,$(word 3,$(1))),-E -B 0x1000) -f $@.its $@.new
	@mv $@.new $@
endef
```

要点：

- `-C` 指定 FIT 内 kernel 的压缩算法（`lzma` / `gzip`）。
- `-d` 指定 dtb；`-r` 指定外部 rootfs（`with-rootfs`）；`-i` 指定 initrd（`with-initrd`）。
- `mkimage -f $@.its $@.new` 把 ITS 编译成 `.itb`。
- `external-with-rootfs` 会传入 `-E -B 0x1000`，让 rootfs 以 loadable 形式外挂在 FIT 中，而不是被包进 FIT blob。

### 4.2 ITS 生成：`scripts/mkits.sh`

`mkits.sh` 生成一个标准 FIT ITS，核心结构为：

```dts
/dts-v1/;

/ {
    description = "ARM64 OpenWrt FIT (Flattened Image Tree)";
    #address-cells = <1>;

    images {
        kernel@1 {
            description = "ARM64 OpenWrt Linux-6.6.x";
            data = /incbin/("$@");
            type = "kernel";
            arch = "arm64";
            os = "linux";
            compression = "gzip";
            load = <0x46000000>;
            entry = <0x46000000>;
            hash@1 { algo = "crc32"; };
            hash@2 { algo = "sha1"; };
        };

        fdt@1 {
            description = "ARM64 OpenWrt tplink_tl-7dr7230-v2 device tree blob";
            data = /incbin/("$(KDIR)/image-mt7988d-tplink-tl-7dr7230-v2.dtb");
            type = "flat_dt";
            load = <0x45f00000>;
            arch = "arm64";
            compression = "none";
            hash@1 { algo = "crc32"; };
            hash@2 { algo = "sha1"; };
        };

        rootfs@1 {           /* external-with-rootfs */
            description = "ARM64 OpenWrt tplink_tl-7dr7230-v2 rootfs";
            data = /incbin/("rootfs.squashfs.pagesync");
            type = "filesystem";
            arch = "arm64";
            compression = "none";
            hash@1 { algo = "crc32"; };
            hash@2 { algo = "sha1"; };
        };

        initrd@1 {           /* with-initrd */
            description = "ARM64 OpenWrt tplink_tl-7dr7230-v2 initrd";
            data = /incbin/("initrd.cpio.lzma");
            type = "ramdisk";
            arch = "arm64";
            os = "linux";
            hash@1 { algo = "crc32"; };
            hash@2 { algo = "sha1"; };
        };
    };

    configurations {
        default = "config-1";
        config-1 {
            description = "OpenWrt tplink_tl-7dr7230-v2";
            kernel = "kernel@1";
            fdt = "fdt@1";
            loadables = "rootfs@1";   /* 或 ramdisk = "initrd@1" */
        };
    };
};
```

### 4.3 dtb + kernel + rootfs 组合

| 产物 | dtb | kernel | rootfs/initrd | 说明 |
|------|-----|--------|---------------|------|
| `initramfs-recovery.itb` | 嵌入 | 压缩后嵌入 | `initrd` 嵌入 FIT | 内核启动后把 initrd 挂载为 `/`，运行在 RAM |
| `squashfs-sysupgrade.itb` | 嵌入 | 压缩后嵌入 | rootfs 作为 FIT loadable 外挂 | 启动后挂载 UBI `fit` 卷中的 rootfs，并叠加 `rootfs_data` |

---

## 5. U-Boot 选项 5 TFTP 刷入流程

基于 `docs/05-固件构建信息.md`、`docs/08-关键代码理解.md` 与 `docs/04-工程变更记录.md` 的实践经验，U-Boot 菜单两种典型用法：

### 5.1 推荐救援流程（选项 2）

1. 串口进入 U-Boot，设置 `ipaddr` / `serverip`，TFTP 服务器放置 `initramfs-recovery.itb`。
2. 选择 **U-Boot 选项 2**（或手动）：
   ```
   tftpboot 0x50000000 immortalwrt-v7.4-...-initramfs-recovery.itb
   bootm 0x50000000
   ```
3. 系统完全在内存中启动，不会改写 NAND。
4. 在 initramfs 中把 `squashfs-sysupgrade.itb` 传到 `/tmp/`，执行：
   ```bash
   sysupgrade -n /tmp/immortalwrt-v7.4-...-squashfs-sysupgrade.itb
   ```

### 5.2 U-Boot 选项 5（直接刷入 production FIT）

1. U-Boot 通过 TFTP 下载 `squashfs-sysupgrade.itb`。
2. 菜单选项 5 把 FIT 镜像直接写入 NAND 的 UBI `fit` 卷。
3. **问题**：U-Boot 只写 `fit` 卷，不会创建 `rootfs_data` 卷；没有 `rootfs_data` 时 `mount_root` 只能挂载内部只读 overlay。
4. **缓解**：`files/lib/preinit/79_create_rootfs_data` 在 `80_mount_root` 之前自动检测并创建 `rootfs_data` 卷，使 U-Boot 选项 5 刷机后也能获得可写 overlay。

---

## 6. initramfs vs squashfs：区别与 recovery 为什么不保存配置

### 6.1 机制对比

| 特性 | `initramfs-recovery.itb` | `squashfs-sysupgrade.itb` |
|------|--------------------------|---------------------------|
| rootfs 位置 | 作为 `initrd` 嵌入 FIT，加载到 RAM | 外挂于 FIT，写入 NAND UBI `fit` 卷 |
| 文件系统类型 | `tmpfs` / initramfs | `squashfs`（只读）+ `ubifs` overlay |
| 是否写入闪存 | 否 | 是 |
| 配置持久化 | 不保存，重启/断电后全部丢失 | 保存在 `rootfs_data` 卷的 `/overlay` |
| 用途 | 救援、测试、不破坏原系统 | 生产系统、日常升级 |
| 启动命令行 | 通常带 `initrd=` | 通常带 `ubi.mtd=... root=ubi0:fit` |

### 6.2 为什么 recovery 不保存配置

`initramfs` 是内核启动时一次性加载到内存的 cpio 归档。启动后：

- `/` 是 `tmpfs` 或直接从 initrd 解压出来的内存文件系统；
- 没有独立的可写 overlay 分区；
- 任何 `uci set`、`passwd` 修改都只在 RAM 中，掉电即失。

这与故障无关，是 initramfs 启动模式的固有特性。要持久化配置，必须刷入 `squashfs-sysupgrade.itb` 并确保 `rootfs_data` 卷存在。

---

## 7. sysupgrade 检查与写入流程

### 7.1 校验链路

```
sysupgrade /tmp/xxx-squashfs-sysupgrade.itb
  └─ /usr/libexec/validate_firmware_image $IMAGE
       ├─ fwtool_check_signature   （签名，可被 BUILD_KEY= 取消）
       ├─ fwtool_check_image       （设备匹配、compat_version）
       └─ platform_check_image     （板级 magic 检查）
```

### 7.2 板级检查：`platform_check_image`

`target/linux/mediatek/filogic_a73/base-files/lib/upgrade/platform.sh` 对 v2 的处理：

```sh
platform_check_image() {
    local board=$(board_name)
    local magic="$(get_magic_long "$1")"

    [ "$#" -gt 1 ] && return 1

    case "$board" in
    mediatek,mt7988a-rfb|\
    bananapi,bpi-r4|\
    bananapi,bpi-r4-poe|\
    bananapi,bpi-r4-pro|\
    tplink,tl-7dr7230-v1|\
    tplink,tl-7dr7230-v2|\
    tplink,tl-7dr7230-rev1.0-sp2|\
    tplink,tl-7dr7299-v1)
        magic="$(dd if="$1" bs=1 skip=257 count=5 2>/dev/null)"

        [ "$magic" != "ustar" ] && {
            echo "Invalid image type."
            return 1
        }

        return 0
        ;;

    *)
        nand_do_platform_check "$board" "$1"
        return $?
        ;;
    esac
}
```

> **注意**：当前代码检查 offset 257 处的 `ustar` 字符串（tar 归档 magic），但 `IMAGE/sysupgrade.itb` 实际生成的是 FIT `.itb` 文件，其头部为 `0xd00dfeed`。两者并不一致，实际刷机时该检查是否会触发、是否被其他流程覆盖，需进一步验证（见第 9 节“待进一步研究”）。

### 7.3 写入链路：`fit_do_upgrade` → `nand_upgrade_fit`

```sh
platform_do_upgrade() {
    ...
    tplink,tl-7dr7230-v1|\
    tplink,tl-7dr7230-v2|...
        fit_do_upgrade "$1"
        ;;
    ...
}
```

`fit_do_upgrade`（来自 `package/utils/fitblk/files/fit.sh`）先通过 `export_fitblk_bootdev` 根据 `/sys/firmware/devicetree/base/chosen/rootdisk` 决定 `CI_METHOD`：

- v2 从 NAND UBI 启动，`CI_METHOD=ubi`。
- 随后调用 `nand_do_upgrade "$1"`。

`nand_do_upgrade`（`package/base-files/files/lib/upgrade/nand.sh`）识别文件类型为 `fit` 后进入 `nand_upgrade_fit`：

```sh
nand_upgrade_fit() {
    local fit_file="$1"
    local cmd="$2"

    local fit_length=$( ($cmd < "$fit_file" | wc -c) 2> /dev/null)

    nand_upgrade_prepare_ubi "" "" "$fit_length" "1" || return 1

    local fit_ubidev="$(nand_find_ubi "$CI_UBIPART")"
    local fit_ubivol="$(nand_find_volume $fit_ubidev "$CI_KERNPART")"
    $cmd < "$fit_file" | ubiupdatevol /dev/$fit_ubivol -s "$fit_length" -
}
```

流程总结：

1. 计算 FIT 文件长度；
2. `nand_upgrade_prepare_ubi` 准备/重置 UBI 分区，并确保 `fit` 卷存在；
3. 通过 `ubiupdatevol` 把 FIT 写入 `/dev/ubi0_X`（`fit` 卷）；
4. 成功后 `nand_do_upgrade_success` 保存配置、sync、重启。

### 7.4 签名模型限制（U-17）

`docs/archive/UNSHELVEABLE_ISSUES.md` 的 `U-17` 已记录：

> **问题简述**：LuCI 网页 sysupgrade 因镜像签名与系统中公钥不匹配而提示校验不通过。  
> **根因**：本地构建的固件签名密钥与设备当前系统中预置公钥不一致。  
> **搁置理由**：签名模型本身限制；已通过 `make target/install BUILD_KEY=` 取消镜像签名解决。

`include/image-commands.mk` 中的 `Build/append-metadata` 控制签名逻辑：

```makefile
define Build/append-metadata
	$(if $(SUPPORTED_DEVICES),-echo $(call metadata_json) | fwtool -I - $@)
	sha256sum "$@" | cut -d" " -f1 > "$@.sha256sum"
	[ ! -s "$(BUILD_KEY)" -o ! -s "$(BUILD_KEY).ucert" -o ! -s "$@" ] || { \
		cp "$(BUILD_KEY).ucert" "$@.ucert" ;\
		usign -S -m "$@" -s "$(BUILD_KEY)" -x "$@.sig" ;\
		ucert -A -c "$@.ucert" -x "$@.sig" ;\
		fwtool -S "$@.ucert" "$@" ;\
	}
endef
```

当 `BUILD_KEY` 为空时，`[ ! -s "$(BUILD_KEY)" ]` 为真，跳过 `usign`/`ucert` 签名，仅保留 `metadata.json` 与 SHA256 校验文件。这样网页 sysupgrade 不再因签名失败而拒绝本地构建镜像。

---

## 8. 排查命令

### 8.1 构建产物核对

```bash
# 列出产物
ls -la bin/targets/mediatek/filogic_a73/

# 核对 SHA256
sha256sum bin/targets/mediatek/filogic_a73/*.itb
sha256sum bin/targets/mediatek/filogic_a73/*.bin
sha256sum bin/targets/mediatek/filogic_a73/*.fip
```

### 8.2 FIT 结构检查

```bash
# 查看 FIT 内包含的 image/configuration
PATH=build_dir/target-aarch64_cortex-a53_musl/linux-mediatek_filogic_a73/linux-6.6.94/scripts/dtc:$PATH \
  mkimage -l bin/targets/mediatek/filogic_a73/...-squashfs-sysupgrade.itb

# 使用 dumpimage 查看单个组件
staging_dir/host/bin/dumpimage -l bin/targets/mediatek/filogic_a73/...-squashfs-sysupgrade.itb
```

### 8.3 运行时 UBI / overlay 检查

```bash
# 查看所有 UBI 卷
ubinfo -a

# 查看卷名、大小、是否只读
cat /sys/class/ubi/ubi0_*/name
cat /sys/class/ubi/ubi0_*/vol_size

# 查看启动日志中的 UBI 信息
dmesg | grep ubi
dmesg | grep -i "rootfs_data\|fit\|mount_root"

# 查看挂载点
mount | grep -E "overlay|ubi|squashfs"

# 检查 rootfs_data 是否缺失
ls /sys/class/ubi/ubi0_*/name | xargs -I{} cat {}
```

### 8.4 sysupgrade 过程调试

```bash
# 仅测试校验，不刷写
sysupgrade -T /tmp/xxx-squashfs-sysupgrade.itb

# 强制刷写（绕过部分检查，危险）
sysupgrade -F -n /tmp/xxx-squashfs-sysupgrade.itb

# 查看 validate_firmware_image 输出
/usr/libexec/validate_firmware_image /tmp/xxx-squashfs-sysupgrade.itb
```

---

## 9. 待进一步研究

1. **`platform_check_image` 的 `ustar` 校验与 FIT 产物不一致**：当前 `filogic_a73` 的 `platform_check_image` 检查 offset 257 的 `ustar`，但生成的 `sysupgrade.itb` 是 FIT 格式。需要确认实际刷机时该检查是否生效、是否被 `fwtool`/`-F` 覆盖，或是否应将检查改为 FIT magic。
2. **`pad-rootfs` 与 squashfs end-marker 的精确行为**：`IMAGE/sysupgrade.itb` 流水线末尾的 `pad-rootfs` 对 JFFS2 marker 的处理细节，以及对 FIT 写入 UBI 卷的影响。
3. **运行时 UBI 卷名映射**：`nand_upgrade_prepare_ubi` 如何创建/重命名 `fit`、`rootfs_data`、`u-boot-env` 等卷，需要结合运行时 `/sys/class/ubi` 输出进一步验证。
4. **U-Boot 选项 5 的实际命令**：当前仅能从现象推断 U-Boot 菜单将 FIT 写入 `fit` 卷，U-Boot 环境变量与选项 5 的精确脚本尚未 dump。
5. **recovery NAND 启动 MLO panic（U-15）**：`initramfs-recovery.itb` 若被写入 NAND `recovery` 卷启动，会触发 `UniEventAllStaUnsolicitHandler` panic；其触发条件与生产路径差异可进一步抓串口日志确认。
6. **secure-boot / `KERNEL_INITRAMFS` 路径**：`mediatek_mt7988a-rfb` 使用 `secure-boot-initramfs` 与 `secure-boot`，TL-7DR7230 v2 未启用，但相关命令对 FIT 结构的影响值得归档。
7. **`external-with-rootfs` 下 rootfs 的 hash 验证**：`mkits.sh` 对 rootfs 做 `pagesync` 后生成 SHA1/CRC32，实际启动时 U-Boot / 内核是否校验该 hash，失败后的回退行为。

---

## 10. 参考

- `target/linux/mediatek/image/filogic_a73.mk`
- `include/image-commands.mk`
- `scripts/mkits.sh`
- `target/linux/mediatek/filogic_a73/base-files/lib/upgrade/platform.sh`
- `package/utils/fitblk/files/fit.sh`
- `package/base-files/files/lib/upgrade/nand.sh`
- `package/base-files/files/lib/upgrade/common.sh`
- `files/lib/preinit/79_create_rootfs_data`
- `docs/archive/UNSHELVEABLE_ISSUES.md`（U-15、U-16、U-17）
- `docs/05-固件构建信息.md`
- `docs/08-关键代码理解.md`
- `docs/04-工程变更记录.md`
