# ECR 变更索引:
# - ECR-v11-052: include 路径改用 Kbuild 的 $(src)
# - ECR-v11-120: CONFIG_MTK_MEMORY_SHRINK 与 CONFIG_WARP_MEMORY_LEAK_DBG 消费面说明
# ECR-v11-052: warp 的 include 路径改用 Kbuild 的 $(src), 不再依赖包框架变量.
# - $(src) 是 Kbuild 给出的本次 M= 调用的源码目录; -I$(src) 与 -I$(src)/mcu 在 warp 独立包
#   与 mt_wifi7 包内两种构建布局下都指向实际存在的源码树.
# - 不用 -I$(PKG_BUILD_DIR)../warp: $(PKG_BUILD_DIR) 是 OpenWrt 包框架的变量, 子 Kbuild 里
#   为空, 该 -I 于是以 make -C 的目录(内核源码目录)为基准解析, 落在内核源码目录的兄弟目录
#   warp, 即 warp 独立包时代的构建目录; warp 迁入本包后该目录不再创建.
# - #include <warp.h> 这类尖括号形式不在被包含文件的同目录查找, 只能由 -I 提供;
#   缺少这条 -I 时编译失败.
# - 不写 $(MODULE_FLAGS): 它在 mt_wifi_ap/Makefile 内赋值并 export, 只对那一次 make 生效;
#   warp 是 Build/Compile 里另一次独立的 make 调用, 环境不继承, 该变量展开为空.
# - 保留 -Inet/nat: 被引用的 ra_nat.h 由内核构建自带的 -I./include 提供, 该开关无消费者;
#   删除不改变编译结果, 保留与 20250613 交付形态一致.
ccflags-y += -Inet/nat -I$(src) -I$(src)/mcu -DCONFIG_WARP_VERSION=$(CONFIG_WARP_VERSION)

ifeq ($(CONFIG_WARP_DBG_SUPPORT), y)
ccflags-y += -DCONFIG_WARP_DBG_SUPPORT
endif

# CONFIG_MTK_MEMORY_SHRINK：MEMORY_SHRINK 只在 CONFIG_WARP_VERSION 为 1 或 2 时
# 编入的 warp_tx_bm.c 中有消费点（wed->ver >= 2 且 txbm.enable 为 false 时把
# bm_max_grp 由 MAX_GROUP_SIZE 降为 bm_vld_grp，缩小 des_buf/fbuf 的 DMA 缓冲）；
# CONFIG_WARP_VERSION 为 3 与 3_1 时编入的 warp_tx_bm_v2.c、warp_rx_bm.c、
# warp_rx_page_bm.c，以及 3_2 时编入的 warp_rx_page_bm.c，均不消费该宏，开启
# 本选项不缩小缓冲。mt_hif_pci.h 的 pci_free_fw_ring_mem 只有声明且无调用点，
# 不产生内存收益。
ifeq ($(CONFIG_MTK_MEMORY_SHRINK), y)
ccflags-y += -DMEMORY_SHRINK
endif

# ECR-v11-120: CONFIG_WARP_MEMORY_LEAK_DBG 仅生成 -DMEM_LEAK_DBG；源码无独立
# MEM_LEAK_DBG 消费点，内存跟踪实际由 warp_cfg.h 的 CFG_WED_MEM_LEAK_DBG 控制。
ifeq ($(CONFIG_WARP_MEMORY_LEAK_DBG), y)
ccflags-y += -DMEM_LEAK_DBG
endif

ifeq ($(CONFIG_ARCH_DMA_ADDR_T_64BIT), y)
ccflags-y += -DCONFIG_WARP_64BIT_SUPPORT
endif

ccflags-y += -DWARP_CHIP_SET="\"$(CONFIG_WARP_CHIPSET)\""

ccflags-y += -Werror -Wall -I$(srctree)/drivers/misc/mediatek/include/

all: build_tools
build_tools:
	gcc -g tools/bin2h.c -o tools/bin2h
	tools/bin2h

MODULE_NAME=mtk_warp

OBJS:= warp_main.o
OBJS+= warp_utility.o
OBJS+= wed.o
OBJS+= warp_proc.o
OBJS+= warp_wifi.o
OBJS+= warp_bus.o
OBJS+= warp_ser.o
ifeq ($(CONFIG_MULDF_HELPER), y)
OBJS+= warp_dbg.o
endif

ifneq (, $(filter y, $(CONFIG_TARGET_mediatek) $(CONFIG_TARGET_gem6xxx)))
	OBJS+= warp_platform/warp_mtk.o
	ccflags-y += -DCONFIG_WARP_PLATFORM_MTK
endif

ifeq ($(CONFIG_MULDF_HELPER), y)
OBJS+= warp_muldf.o
endif

#HW
REG_DIR=regs
ifeq ($(CONFIG_WARP_VERSION), 1)
	OBJS+= $(REG_DIR)/reg_v1/warp_hw_v1.o
	OBJS+= wdma.o
	OBJS+= warp_tx_bm.o
	ccflags-y += -DCONFIG_WARP_V1

	ifeq ($(CONFIG_WARP_CHIPSET), mt7622)
		OBJS+= $(REG_DIR)/reg_v1/warp_mt7622.o
		OBJS+= $(REG_DIR)/reg_v1/warp_hw_mtk.o
	endif

else ifeq ($(CONFIG_WARP_VERSION), 2)
	OBJS+= $(REG_DIR)/reg_v2/warp_hw_v2.o
	OBJS+= $(REG_DIR)/reg_v2/warp_hw_ccif.o
	OBJS+= wdma.o
	OBJS+= warp_tx_bm.o
	OBJS+= warp_rx_bm.o
	ccflags-y += -DCONFIG_WARP_V2
	ccflags-y += -DCONFIG_WARP_HW_RRO_WO

	ifeq ($(CONFIG_WARP_CHIPSET), colgin)
		OBJS+= $(REG_DIR)/reg_v2/warp_mt6890.o
	endif

	ifeq ($(CONFIG_WARP_CHIPSET), mt7915)
		OBJS+= $(REG_DIR)/reg_v2/warp_mt7915.o
	endif

	ifeq ($(CONFIG_WARP_CHIPSET), mt7986)
		OBJS+= $(REG_DIR)/reg_v2/warp_mt7986.o
	endif

	ifeq ($(CONFIG_WARP_CHIPSET), mt7916)
		OBJS+= $(REG_DIR)/reg_v2/warp_mt7916.o
	endif

	ifeq ($(CONFIG_WARP_CHIPSET), mt7981)
		OBJS+= $(REG_DIR)/reg_v2/warp_mt7981.o
	endif

	ifeq ($(CONFIG_WARP_CHIPSET), mt6990)
		OBJS+= $(REG_DIR)/reg_v2/warp_mt6990.o
	endif

else ifeq ($(CONFIG_WARP_VERSION), 3)
	OBJS+= $(REG_DIR)/reg_v3/warp_hw.o
	OBJS+= $(REG_DIR)/reg_v3/warp_hw_ccif.o
	OBJS+= $(REG_DIR)/reg_v3/pao_hw.o
	OBJS+= $(REG_DIR)/reg_v3/txbm_hw_v2.o
	OBJS+= wdma.o
	OBJS+= warp_tx_bm_v2.o
	OBJS+= warp_rx_bm.o
	OBJS+= warp_rx_page_bm.o
	ccflags-y += -DCONFIG_WARP_V3
	ccflags-y += -DCONFIG_WARP_HW_RRO_WO

	ifeq ($(CONFIG_WARP_CHIPSET), mt7988)
		OBJS+= $(REG_DIR)/reg_v3/warp_mt7988.o
	endif

else ifeq ($(CONFIG_WARP_VERSION), 3_1)
	OBJS+= $(REG_DIR)/reg_v3_1/warp_hw.o
	OBJS+= $(REG_DIR)/reg_v3_1/pao_hw.o
	OBJS+= $(REG_DIR)/reg_v3_1/txbm_hw_v2.o
	OBJS+= wdma.o
	OBJS+= warp_tx_bm_v2.o
	OBJS+= warp_rx_bm.o
	OBJS+= warp_rx_page_bm.o
	ccflags-y += -DCONFIG_WARP_V3_1
	ccflags-y += -DCONFIG_WARP_NEW_DTS_FORMAT

	ifeq ($(CONFIG_WARP_CHIPSET), mt7987)
		OBJS+= $(REG_DIR)/reg_v3_1/warp_mt7987.o
	endif

else
	OBJS+= $(REG_DIR)/reg_v3_2/warp_hw.o
	OBJS+= $(REG_DIR)/reg_v3_2/pao_hw.o
	OBJS+= $(REG_DIR)/reg_v3_2/txbm_hw_v2.o
	#OBJS+= $(REG_DIR)/reg_v3_2/wdma_netsys3.o
	OBJS+= $(REG_DIR)/reg_v3_2/wdma_netsys6.o
	#OBJS+= wdma.o
	#OBJS+= warp_tx_bm_v2.o
	#OBJS+= warp_rx_bm.o
	OBJS+= warp_rx_page_bm.o
	OBJS+= warp_rx_tkid.o
	ccflags-y += -DCONFIG_WARP_V3_2
	ccflags-y += -DCONFIG_WARP_NEW_DTS_FORMAT

	ifeq ($(CONFIG_WED_HW_RRO_SUPPORT), y)
		ccflags-y += -DCONFIG_WARP_HW_RRO_WO
		OBJS+= $(REG_DIR)/reg_v3_2/warp_hw_ccif.o
	endif

	ifeq ($(CONFIG_WARP_CHIPSET), mt6988)
		OBJS+= $(REG_DIR)/reg_v3_2/warp_mt6988.o
	endif
endif

ifeq ($(CONFIG_WED_HW_RRO_SUPPORT), y)
	OBJS+= mcu/warp_msg.o
	OBJS+= mcu/warp_evt.o
	OBJS+= mcu/warp_ccif.o
	OBJS+= mcu/warp_cmd.o
	OBJS+= mcu/warp_fwdl.o
	OBJS+= mcu/warp_woif.o
	OBJS+= mcu/warp_wo.o
	OBJS+= mcu/warp_woctrl.o

	ifeq ($(CONFIG_WARP_WO_EMBEDDED_LOAD), y)
		ccflags-y += -DCONFIG_WARP_WO_EMBEDDED_LOAD
	endif
endif

#######################################
# For integrating to kernel source
######################################
obj-m += $(MODULE_NAME).o


$(MODULE_NAME)-objs += $(OBJS)

install:

clean:
	rm -rf *.o *.ko *.modules .*.cmd .*.o *.order $(MODULE_NAME).mod.c tools/bin2h
