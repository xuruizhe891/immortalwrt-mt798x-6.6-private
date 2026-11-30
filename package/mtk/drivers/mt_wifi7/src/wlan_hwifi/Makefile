# SPDX-License-Identifier: GPL-2.0
ifeq ($(CONFIG_SUPPORT_OPENWRT),y)
	SRC_DIR := $(shell dirname $(realpath $(lastword $(MAKEFILE_LIST))))/../wlan_hwifi
else
	SRC_DIR := $(PWD)
endif

include $(SRC_DIR)/config.mk

ifneq ($(CONFIG_HWIFI_IF_CONNAC), n)
	ifeq ($(CONFIG_SUPPORT_OPENWRT),y)
		MTK_WIFI_MAC := $(shell dirname $(realpath $(lastword $(MAKEFILE_LIST))))/../mt_wifi
	else
		MTK_WIFI_MAC ?=$(SRC_DIR)/../wifi_driver
	endif
KBUILD_EXTRA_SYMBOLS += $(MTK_WIFI_MAC)/os/linux/Module.symvers
endif

#core
ccflags-y += -Werror -Wall -g \
	     -I$(SRC_DIR) \
	     -I$(MTK_WIFI_MAC)/include \
	     -I$(MTK_WIFI_MAC)/include/lib \
	     -I$(MTK_WIFI_MAC)/include/hw_ctrl \
	     -I$(MTK_WIFI_MAC)/../wifi_osal/inc

# ---------------------------------------------------------------------------
# ECR-v11-058: 本目录树调用 wifi_osal 提供的 mt_rcu_*、mt_idr_*、mt_alloc_workqueue、
# mt_get_online_cpus、mt_init_dummy_netdev、mt_debugfs_* 等函数, 这些函数的实现与导出
# 都在 wifi_osal(mt_wifi_osal.ko) 里. 本目录自身不 include 那些头文件, 所以只加 -I 路径
# 不会让声明可见; 必须 -include 顶层头 mt_osal.h, 由它把 mt_osal_lock.h、mt_osal_task.h、
# mt_osal_system.h、mt_osal_net.h、mt_osal_fs.h、mt_osal_util.h、mt_osal_timer.h 一并引入.
# 不要改成在源码里 include: 本目录要与上游 tarball 保持 diff 可比, 变更只加在编译命令行.
# -include 只作用于本包的编译单元, 不影响其他 Kbuild 入口.
# ---------------------------------------------------------------------------
ccflags-y += -include mt_osal.h

# ---------------------------------------------------------------------------
# ECR-v11-084: 本目录的编译单元经 core.h 与 utility.h 引入
# mt_wifi/include/os/mt_linux.h, 该头按 MT_WIFI_COMMON_SUPPORT 分成两支: 定义时给出
# mt_debugfs_* 等函数声明, 未定义时走 #else 分支, 把 mt_debugfs_* 宏映射为裸 debugfs_*.
# 内核侧的 debugfs_* 是 EXPORT_SYMBOL_GPL; 本目录产出的模块引用了 proprietary 模块
# mt_wifi 的符号后继承 taint, 内核在解析其未定义符号时按非 GPL 模块处理, GPL-only 符号
# 拒绝解析, 加载时逐个报 Unknown symbol. mt_wifi_osal.ko 以裸 EXPORT_SYMBOL 导出同名的
# mt_* 封装, 走声明分支才能取到这些封装.
# 该宏的消费点在引入的 mt_linux.h 内, 不在本目录树内 —— 判断它是否生效的唯一依据是
# 目标文件 .o.cmd 命令行里的 -D 全集, 不是在本目录里能否 grep 到宏名.
# ---------------------------------------------------------------------------
ccflags-y += -DMT_WIFI_COMMON_SUPPORT

ifeq ($(WM_RAM),mobile)
	ccflags-y += -DCONFIG_HWIFI_MOBILE_SUPPORT
else
	ccflags-y += -DCONFIG_HWIFI_REBB_SUPPORT
endif

ifneq ($(CONFIG_HWIFI_HIF_WED), n)
	MTK_WED ?= $(SRC_DIR)/../warp_driver/warp
	KBUILD_EXTRA_SYMBOLS += $(MTK_WED)/Module.symvers
	ccflags-y += -I$(MTK_WED) -DCONFIG_HWIFI_HIF_WED
endif

ifneq ($(CONFIG_HWIFI_HIF_NPU), n)
	ccflags-y += -DCONFIG_HWIFI_HIF_NPU
endif

ifeq ($(CONFIG_HWIFI_HE_SUPPORT),y)
	ccflags-y += -DCONFIG_HWIFI_HE_SUPPORT
endif

ifeq ($(CONFIG_HWIFI_SW_AMSDU),y)
	ccflags-y += -DCONFIG_HWIFI_SW_AMSDU
endif

ifeq ($(CONFIG_HWIFI_DBG), y)
	ccflags-y += -DDEBUG -DCONFIG_HWIFI_DBG
endif

ifeq ($(CONFIG_HWIFI_DBG_ISR), y)
	ccflags-y += -DCONFIG_HWIFI_DBG_ISR
endif

ifeq ($(CONFIG_HWIFI_USE_PCIE0_TXRING21), y)
	ccflags-y += -DCONFIG_HWIFI_USE_PCIE0_TXRING21
endif

ifeq ($(CONFIG_HWIFI_MD_COEX_SUPPORT), y)
	ccflags-y += -DCONFIG_HWIFI_MD_COEX_SUPPORT
endif

ifeq ($(CONFIG_HWIFI_RX_PROCESS_WORKQUEUE), y)
	ccflags-y += -DCONFIG_HWIFI_RX_PROCESS_WORKQUEUE
endif

ifeq ($(CONFIG_HWIFI_MEM_SHRINK), y)
	ccflags-y += -DCONFIG_HWIFI_MEM_SHRINK
endif

ifeq ($(CONFIG_ARCH_DMA_ADDR_T_64BIT), y)
	ccflags-y += -DCONFIG_HWIFI_64BIT_SUPPORT
endif

ifeq ($(CONFIG_HWIFI_ARCH_NEW_FWDL), y)
	ccflags-y += -DCONFIG_HWIFI_ARCH_NEW_FWDL
endif

# ECR 变更索引:
# - ECR-v11-088: mcu_hdr 的 _1_1 家族五个头文件重新生成为与
#   src/bin/mt7992/rebb 下 .bin 同代，消除编译期嵌入旧代固件的问题。
# - ECR-v11-089: 与上一条配套。删除下面这行 -DCONFIG_HWIFI_FW_HDR_SUPPORT 即关闭
#   HEADER_METHOD 路径：mcu.c 的 mcu_entry->applied_method 取 BIN_METHOD，
#   fw 与 rom_patch 走 request_firmware，运行期从 /lib/firmware 读取 .bin。
#   前提是 install 段把固件装进 /lib/firmware（install 行勿删）。
#   保留 HEADER_METHOD 的本意是编译期嵌入、不依赖运行期文件存在；
#   但嵌入数组与 src/bin 下的 .bin 不同代，二者必须同代，故改为运行期单一来源。
# ccflags-y += -DCONFIG_HWIFI_FW_HDR_SUPPORT
# ECR-v11-058: 本 Makefile 自带 -Werror -Wall, 告警在本目录的编译单元里会中断编译.
# 这五项把本目录源码里合规写法触发的告警降回警告. 与 mt_wifi_ap/Makefile 的七项同源:
# 七项里的 attribute-warning、enum-conversion、enum-int-mismatch、cast-function-type、
# implicit-fallthrough 与本处五项重合, 另两项 misleading-indentation 与 discarded-qualifiers
# 属于 mt_wifi 面源码的形态, 本目录不重复加.
ccflags-y += -Wno-error=enum-conversion
ccflags-y += -Wno-error=attribute-warning
ccflags-y += -Wno-error=enum-int-mismatch
ccflags-y += -Wno-error=cast-function-type
ccflags-y += -Wno-error=implicit-fallthrough

obj-$(CONFIG_HWIFI) += mtk_hwifi.o
mtk_hwifi-y := main.o bus.o mac_if.o chips.o utility.o
mtk_hwifi-y += chips/fmac.o
mtk_hwifi-y += chips/fmac_connac.o
mtk_hwifi-y += chips/bmac.o
mtk_hwifi-y += chips/bmac_connac.o
mtk_hwifi-y += wsys.o
mtk_hwifi-y += hwres_mgmt.o tk_mgmt.o
mtk_hwifi-y += mac_ops.o mac_ops_connac.o
mtk_hwifi-y += debugfs.o
mtk_hwifi-y += mcu/mcu.o
mtk_hwifi-y += mcu/mcu_wm.o
mtk_hwifi-y += mcu/mcu_wa.o
mtk_hwifi-y += mcu/mcu_wo.o
mtk_hwifi-y += mcu/mcu_dsp.o
mtk_hwifi-y += mcu/mcu_ops.o
mtk_hwifi-y += debug.o

#muldf hepler
mtk_hwifi-$(CONFIG_MULDF_HELPER) += hwifi_muldf.o

#hif
obj-$(CONFIG_HWIFI_HIF_PCI) += mtk_pci.o
mtk_pci-y := bus/mtk_pci.o
mtk_pci-y += bus/mtk_pci_dma.o
mtk_pci-$(CONFIG_HWIFI_RRO) += bus/mtk_rro.o

#wed
obj-$(CONFIG_HWIFI_HIF_WED) += mtk_wed.o
mtk_wed-y := bus/mtk_wed.o

#airoha npu
obj-$(CONFIG_HWIFI_HIF_NPU) += en_npu.o
en_npu-y := bus/en_npu.o

#interface

ccflags-y += -DPER_PKT_CTRL_FOR_CTMR

#connac_if
obj-$(CONFIG_HWIFI_IF_CONNAC) += connac_if.o
connac_if-y := interface/connac_if.o
connac_if-$(CONFIG_HWIFI_MD_COEX_SUPPORT) += interface/connac_if_md_coex.o

#mac80211_if
obj-$(CONFIG_HWIFI_IF_MAC80211) += mac80211_if.o
mac80211_if-y := interface/mac80211_if.o
mac80211_if-y += interface/mac80211_if_core.o
mac80211_if-y += interface/mac_rx.o
mac80211_if-y += interface/mac_cmd.o
mac80211_if-y += interface/eeprom.o

#chip
obj-$(CONFIG_HWIFI_CHIP_MT7915) += mt7915.o
mt7915-y := chips/mt7915/mt7915.o

obj-$(CONFIG_HWIFI_CHIP_MT7916) += mt7916.o
mt7916-y := chips/mt7915/mt7916.o

obj-$(CONFIG_HWIFI_CHIP_MT7990) += mt7990.o
mt7990-y := chips/mt7990/mt7990.o

obj-$(CONFIG_HWIFI_CHIP_MT7991) += mt7991.o
mt7991-y := chips/mt7990/mt7991.o

obj-$(CONFIG_HWIFI_CHIP_BELLWETHER) += bellwether.o
bellwether-y := chips/bellwether/bellwether.o

obj-$(CONFIG_HWIFI_CHIP_MT7992) += mt7992.o
mt7992-y := chips/mt7992/mt7992.o

obj-$(CONFIG_HWIFI_CHIP_MT799A) += mt799a.o
mt799a-y := chips/mt7992/mt799a.o

obj-$(CONFIG_HWIFI_CHIP_MT7993) += mt7993.o
mt7993-y := chips/mt7993/mt7993.o

obj-$(CONFIG_HWIFI_CHIP_MT799B) += mt799b.o
mt799b-y := chips/mt7993/mt799b.o

obj-$(CONFIG_HWIFI_CHIP_BLACKHAWK_A0) += blackhawk_a0.o
blackhawk_a0-y := chips/blackhawk_a0/blackhawk_a0.o
blackhawk_a0-y += chips/blackhawk_a0/blackhawk_a0_pcie0.o

obj-$(CONFIG_HWIFI_CHIP_BLACKHAWK_A0_PCIE1) += blackhawk_a0_pcie1.o
blackhawk_a0_pcie1-y := chips/blackhawk_a0/blackhawk_a0_pcie1.o

#tools
obj-$(CONFIG_HWIFI_CHIP_MT7915_DBG) += mt7915_dbg.o
mt7915_dbg-y := tools/mt7915_dbg.o

obj-$(CONFIG_HWIFI_CHIP_MT7990_DBG) += mt7990_dbg.o
mt7990_dbg-y := tools/mt7990_dbg.o

obj-$(CONFIG_HWIFI_CHIP_MT7992_DBG) += mt7992_dbg.o
mt7992_dbg-y := tools/mt7992_dbg.o

obj-$(CONFIG_HWIFI_CHIP_MT7993_DBG) += mt7993_dbg.o
mt7993_dbg-y := tools/mt7993_dbg.o

obj-$(CONFIG_HWIFI_CHIP_BLACKHAWK_A0_DBG) += blackhawk_a0_dbg.o
blackhawk_a0_dbg-y := tools/blackhawk_a0_dbg.o
