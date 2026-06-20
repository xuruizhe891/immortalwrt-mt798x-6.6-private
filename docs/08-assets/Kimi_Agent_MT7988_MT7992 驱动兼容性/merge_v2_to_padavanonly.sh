#!/bin/bash
# ============================================================================
# TL-7DR7230 v2 设备适配融合脚本
# 从 ImmortalWrt 24.10 (6.6内核) → padavanonly mt798x-mt799x-6.6-mtwifi
# ============================================================================
# 使用方法:
#   cd /home/rz/immortalwrt-mt798x-6.6-mtwifi
#   bash /mnt/agents/output/merge_v2_to_padavanonly.sh
# ============================================================================

set -e

IW610_BASE="https://raw.githubusercontent.com/immortalwrt/immortalwrt/openwrt-24.10"
OWRT610_BASE="https://raw.githubusercontent.com/openwrt/openwrt/openwrt-24.10"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo "========================================"
echo "TL-7DR7230 v2 设备适配融合"
echo "来源: ImmortalWrt 24.10 + OpenWrt 24.10"
echo "目标: padavanonly mt798x-mt799x-6.6-mtwifi"
echo "========================================"
echo ""

# 验证当前目录是 padavanonly
if [ ! -f "target/linux/mediatek/Makefile" ]; then
    echo "[错误] 请在 padavanonly 仓库根目录运行此脚本"
    exit 1
fi

# ============================================================================
# 1/6 DTS 文件 (3个) — 从 ImmortalWrt 24.10
# ============================================================================
echo "[1/6] 安装 DTS 文件..."
mkdir -p target/linux/mediatek/dts

# common.dtsi — 共享硬件配置
cp -v "${SCRIPT_DIR}/iw610_v2_files/mt7988d-tplink-tl-7dr-common.dtsi" \
    target/linux/mediatek/dts/

# v1.dts — v2 依赖它 (包含 common.dtsi)
cp -v "${SCRIPT_DIR}/iw610_v2_files/mt7988d-tplink-tl-7dr7230-v1.dts" \
    target/linux/mediatek/dts/

# v2.dts — 只覆盖 v1 的 model/compatible 和 LED GPIO
cp -v "${SCRIPT_DIR}/iw610_v2_files/mt7988d-tplink-tl-7dr7230-v2.dts" \
    target/linux/mediatek/dts/

echo "      完成 (3个文件)"
echo ""

# ============================================================================
# 2/6 Fidelix SPI-NAND 补丁 — 从 OpenWrt 24.10
# ============================================================================
echo "[2/6] 安装 dosilicon SPI-NAND 支持补丁..."
mkdir -p target/linux/mediatek/patches-6.6

cp -v "${SCRIPT_DIR}/iw610_v2_files/340-mtd-spinand-Add-support-for-the-Fidelix-FM35X1GA.patch" \
    target/linux/mediatek/patches-6.6/

echo "      完成 (Fidelix FM35X1GA, Manufacturer ID: 0xE5)"
echo "      此补丁支持 dosilicon DS35Q1GA (芯片ID: e5f1)"
echo ""

# ============================================================================
# 3/6 image Makefile 定义 — 手动添加
# ============================================================================
echo "[3/6] 添加 image Makefile 设备定义..."

FLOGIC_MK="target/linux/mediatek/image/filogic_a73.mk"

# 移除之前可能存在的不完整 v2 定义
# 添加完整的 common + v2 定义
if ! grep -q "tplink_tl-7dr7230-v2" "${FLOGIC_MK}" 2>/dev/null; then
    cat >> "${FLOGIC_MK}" << 'EOF'

define Device/tplink_tl-7dr-common
  DEVICE_VENDOR := TP-Link
  DEVICE_DTS_DIR := ../dts
  DEVICE_DTS_LOADADDR := 0x45f00000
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
  $(call Device/tplink_tl-7dr-common)
  DEVICE_MODEL := TL-7DR7230
  DEVICE_VARIANT := v2
  DEVICE_DTS := mt7988d-tplink-tl-7dr7230-v2
  ARTIFACT/preloader.bin := mt7988-bl2 spim-nand-ddr3
  ARTIFACT/bl31-uboot.fip := mt7988-bl31-uboot tplink_tl-7dr7230-v2
endef
TARGET_DEVICES += tplink_tl-7dr7230-v2
EOF
    echo "      已添加 Device/tplink_tl-7dr-common + tplink_tl-7dr7230-v2"
else
    echo "      v2 定义已存在，跳过"
fi
echo ""

# ============================================================================
# 4/6 U-Boot 目标 — 手动添加
# ============================================================================
echo "[4/6] 添加 U-Boot 编译目标..."

UBOOT_MK="package/boot/uboot-mediatek/Makefile"

if ! grep -q "mt7988_tplink_tl-7dr7230-v2" "${UBOOT_MK}" 2>/dev/null; then
    # 在 v1 行后添加 v2
    sed -i '/mt7988_tplink_tl-7dr7230-v1/a\\    mt7988_tplink_tl-7dr7230-v2 \\' "${UBOOT_MK}"

    # 添加 U-Boot/mt7988_tplink_tl-7dr7230-v2 定义
    cat >> "${UBOOT_MK}" << 'EOF'

define U-Boot/mt7988_tplink_tl-7dr7230-v2
  NAME:=TP-Link TL-7DR7230 v2
  BUILD_SUBTARGET:=filogic_a73
  BUILD_DEVICES:=tplink_tl-7dr7230-v2
  UBOOT_CONFIG:=mt7988d_tplink_tl-7dr7230-v2
  UBOOT_IMAGE:=u-boot.fip
  BL2_BOOTDEV:=spim-nand
  BL2_SOC:=mt7988
  BL2_DDRTYPE:=ddr3
endef
EOF
    echo "      已添加 mt7988_tplink_tl-7dr7230-v2 U-Boot 目标"
else
    echo "      v2 U-Boot 目标已存在，跳过"
fi
echo ""

# ============================================================================
# 5/6 .config 检查
# ============================================================================
echo "[5/6] 检查 .config 包配置..."
echo ""
echo "      请确认 .config 中包含以下配置:"
echo ""
echo "      # Trusted Firmware (BL2/BL31)"
echo "      CONFIG_PACKAGE_trusted-firmware-a-mt7988-spim-nand-ddr3=y"
echo ""
echo "      # U-Boot"
echo "      CONFIG_PACKAGE_u-boot-mt7988_tplink_tl-7dr7230-v2=y"
echo ""
echo "      如果不存在，请手动添加或使用 make menuconfig 选中"
echo ""

# ============================================================================
# 6/6 清理编译缓存
# ============================================================================
echo "[6/6] 清理编译缓存..."
rm -rf build_dir/target-*/u-boot-mt7988_tplink_tl-7dr7230-v2 2>/dev/null || true
echo "      已清理 U-Boot 缓存"
echo ""

# ============================================================================
# 总结
# ============================================================================
echo "========================================"
echo "融合完成"
echo "========================================"
echo ""
echo "新增文件:"
echo "  + target/linux/mediatek/dts/mt7988d-tplink-tl-7dr-common.dtsi"
echo "  + target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v1.dts"
echo "  + target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v2.dts"
echo "  + target/linux/mediatek/patches-6.6/340-mtd-spinand-Add-support-for-the-Fidelix-FM35X1GA.patch"
echo ""
echo "修改文件:"
echo "  ~ target/linux/mediatek/image/filogic_a73.mk"
echo "  ~ package/boot/uboot-mediatek/Makefile"
echo ""
echo "下一步:"
echo "  1. make defconfig"
echo "  2. make menuconfig → Target Devices → 选中 TP-Link TL-7DR7230 v2"
echo "  3. 确认 CONFIG_PACKAGE_trusted-firmware-a-mt7988-spim-nand-ddr3=y"
echo "  4. 确认 CONFIG_PACKAGE_u-boot-mt7988_tplink_tl-7dr7230-v2=y"
echo "  5. make -j\$(nproc) V=s"
echo ""
