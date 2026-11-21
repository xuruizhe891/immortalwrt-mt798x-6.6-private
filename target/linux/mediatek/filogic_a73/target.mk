# ECR 变更索引:
# - ECR-v11-025: 注入 FEATURES 特性声明并清理 kmod-crypto-hw-safexcel 死声明
# - ECR-v11-025: VERSION_SUBTARGET 子目标标识(见 include/version.mk 的 %S 展开)
ARCH:=aarch64
SUBTARGET:=filogic_a73
VERSION_SUBTARGET:=filogic
BOARDNAME:=Filogic 8x0 (MT798x - A73)
CPU_TYPE:=generic
CPU_SUBTYPE:=cortex-a73
ARCH_PACKAGES:=aarch64_cortex-a53
CFLAGS:=-Os -pipe -march=armv8-a+crypto+crc -mtune=cortex-a73
FEATURES:=dt-overlay fpu gpio nand pci pcie rootfs-part separate_ramdisk squashfs
DEFAULT_PACKAGES += fitblk wpad-openssl uboot-envtools kmod-mt798x-2p5g-phy mtkhqos_util
KERNELNAME:=Image dtbs

define Target/Description
	Build firmware images for MediaTek Filogic MT7988 boards with Cortex-A73 tuning.
endef
