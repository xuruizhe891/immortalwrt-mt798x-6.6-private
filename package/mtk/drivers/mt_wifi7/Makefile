# All rights reserved.
#
# This is free software, licensed under the GNU General Public License v2.
# See /LICENSE for more information.

# ECR 变更索引:
# - ECR-v11-115: SYSDVT 配置键由 WIFI_SYSDVT 改为 SYSDVT, 与 Kconfig 符号及源码消费变量对齐
# - ECR-v11-119: Build/Compile 的四条 Kbuild 调用加 + 前缀, 使嵌套 make 继承 jobserver 并行度
# - ECR-v11-120: 修正 warp 源基线与 M= 序数注释

include $(TOPDIR)/rules.mk
include $(INCLUDE_DIR)/kernel.mk

PKG_NAME:=mt_wifi7
P4REV:=
PKG_VERSION:=TEST
PKG_SOURCE_URL:=
PKG_BUILD_DIR:=$(KERNEL_BUILD_DIR)/$(PKG_NAME)

# ==============================================================================
# 本包的编译配置: 一棵源码树, 四个 Kbuild 入口, 一个 OpenWrt 包.
#
# src/ 下参与编译的四个入口与产物:
#   src/mt_wifi_ap/       第一个入口, 产出 mt_wifi.ko. 它靠 TOP_DIR := ../mt_wifi
#                         把 src/mt_wifi/ 的全部源码 include 进 obj 列表.
#   src/wlan_hwifi/       第二个入口, 产出 mtk_hwifi.ko / mtk_pci.ko / mtk_wed.ko /
#                         connac_if.ko / 各芯片 ko 与 dbg ko.
#   src/wifi_osal/        第三个入口, 产出 mt_wifi_osal.ko (20250613 的 OS 抽象层).
#   src/warp_driver/warp/ 第四个入口, 产出 mtk_warp.ko 与 WOCPU 三件 bin
#                         (以 20250613 独立 warp 包为基线的树内副本, 本地修复见各 ECR; ECR-v11-120 修正表述; 独立 warp 包退出扫描).
# 不参与编译的: src/mt_wifi/ (无顶层 Makefile, 由 mt_wifi_ap 带入), src/bin/ (固件二进制库).
#
# 上游形态是 mt_wifi7 与 mt_hwifi 两个包共用一个 PKG_BUILD_DIR (靠
# mt_hwifi 的 WIFI_DRIVER_NAME 写成 mt_wifi7, 以及 .no_autorebuild 复用
# Prepare). 本仓库把 tarball 展开成 src/ 后 PKG_SOURCE 为空, 两个包的
# PKG_BUILD_DIR 因 WIFI_DRIVER_NAME 取值不同而分裂成两个目录, 磁盘上出现
# 两棵内容相同的树, 跨目录符号依赖随之出现. ECR-v11-054 把两个包合并成
# 一个包, 恢复上游形态: 只有一个构建目录, 一次 Build/Compile 顺序执行全部入口.
#
# 源码不动, src/ 不复制, src/ 不删除. 只改本文件的编译配置与 config.in.
# 机制说明见同目录 AGENTS.md; 符号依赖的取证方法见 AGENTS.md 第 3 节.
# 变更编号: ECR-v11-054 (wlan_hwifi 与 warp 编译迁入本包, mt_wifi_cmn 与 mt_hwifi、warp 两个旧包退出包扫描)
# ==============================================================================

# ECR-v11-115: SYSDVT 对应 Kconfig 键 CONFIG_MTK_WIFI7_SYSDVT, 展开为 CONFIG_SYSDVT;
# 源码消费变量已同步由 CONFIG_WIFI_SYSDVT 改为 CONFIG_SYSDVT.
PKG_KCONFIG:= \
	AP_SUPPORT \
	RT_FIRST_CARD \
	RT_SECOND_CARD \
	RT_FIRST_IF_RF_OFFSET \
	RT_SECOND_IF_RF_OFFSET \
	MT_WIFI \
	WIFI_BASIC_FUNC \
	MT_WIFI_PATH \
	FIRST_IF_NONE \
	FIRST_IF_EEPROM_FLASH \
	FIRST_IF_EEPROM_EFUSE \
	RT_FIRST_CARD_EEPROM \
	SECOND_IF_NONE \
	SECOND_IF_EEPROM_FLASH \
	SECOND_IF_EEPROM_PROM \
	SECOND_IF_EEPROM_EFUSE \
	RT_SECOND_CARD_EEPROM \
	MULTI_INF_SUPPORT \
	WIFI_BASIC_FUNC \
	WIRELESS_EXT \
	WEXT_SPY \
	WEXT_PRIV \
	DOT11_N_SUPPORT \
	DOT11_VHT_AC \
	DOT11_HE_AX \
	DOT11_EHT_BE \
	CFG_SUPPORT_FALCON_MURU \
	CFG_SUPPORT_FALCON_TXCMD_DBG \
	CFG_SUPPORT_FALCON_SR \
	CFG_SUPPORT_FALCON_PP \
	WIFI_DRIVER \
	G_BAND_256QAM_SUPPORT \
	BRCM_256QAM_SUPPORT \
	ICAP_SUPPORT \
	MT_AP_SUPPORT \
	BACKGROUND_SCAN_SUPPORT \
	SMART_CARRIER_SENSE_SUPPORT \
	SCS_FW_OFFLOAD \
	THERMAL_PROTECT_SUPPORT \
	MT_DFS_SUPPORT \
	MT_BAND4_DFS_SUPPORT \
	HDR_TRANS_TX_SUPPORT \
	CHIP_MT7615E \
	HDR_TRANS_RX_SUPPORT \
	DBDC_MODE \
	MULTI_PROFILE_SUPPORT \
	DEFAULT_5G_PROFILE \
	SUPPORT_DYNAMIC_TXOP \
	WSC_INCLUDED \
	MT_STA_SUPPORT \
	WSC_V2_SUPPORT \
	DOT11W_PMF_SUPPORT \
	PASSPOINT_R2 \
	PROXYARP_SUPPORT \
	OFFCHANNEL_SUPPORT \
	BS_MAP_BL_SUPPORT \
	TXBF_SUPPORT \
	IGMP_SNOOP_SUPPORT \
	RATE_ADAPTION \
	RATE_ADAPT_AGBS_SUPPORT \
	RTMP_FLASH_SUPPORT \
	ATE_SUPPORT \
	FPGA_MODE \
	WLAN_SERVICE \
	UAPSD \
	RTMP_PCI_SUPPORT \
	RTMP_USB_SUPPORT \
	RTMP_RBUS_SUPPORT \
	WIFI_MODE_AP \
	WIFI_MODE_STA \
	WIRELESS_EXT \
	WEXT_SPY \
	WEXT_PRIV \
	WDS_SUPPORT \
	MBSS_SUPPORT \
	APCLI_SUPPORT \
	APCLI_CERT_SUPPORT \
	APCLI_CONNECTION_TRIAL \
	MAC_REPEATER_SUPPORT \
	RALINK_RT6352 \
	RALINK_MT7620 \
	RALINK_MT7603E \
	CON_WPS_SUPPORT \
	VOW_SUPPORT \
	BAND_STEERING \
	TXOP_ARBITER \
	CFG_SUPPORT_DYNAMIC_TXOP \
	WIFI_MODE_BOTH \
	CHIP_MT7603E \
	CHIP_MT7615E \
	MT_MAC \
	RATE_ADAPTION \
	SUPPORT_OPENWRT \
	SDK_USER_LIGHTY \
	MUMIMO_SUPPORT \
	MU_RA_SUPPORT \
	LED_CONTROL_SUPPORT \
	RA_HW_NAT \
	RA_HW_NAT_WIFI_NEW_ARCH \
	CFG80211_SUPPORT \
	HOSTAPD_MBSS_SUPPORT \
	SER_SUPPORT \
	GREENAP_SUPPORT \
	RADIUS_ACCOUNTING_SUPPORT \
	TPC_SUPPORT \
	RLM_CAL_CACHE_SUPPORT \
	CAL_BIN_FILE_SUPPORT \
	RF_LOCKDOWN_SUPPORT \
	PASSPOINT_R2 \
	RED_SUPPORT \
	FIRST_IF_EPAELNA \
	FIRST_IF_IPAILNA \
	FIRST_IF_IPAELNA \
	FIRST_IF_EPAILNA \
	SECOND_IF_EPAELNA \
	SECOND_IF_IPAILNA \
	SECOND_IF_IPAELNA \
	SECOND_IF_EPAILNA \
	THIRD_IF_EPAELNA \
	THIRD_IF_IPAILNA \
	THIRD_IF_IPAELNA \
	THIRD_IF_EPAILNA \
	WIFI_PKT_FWD \
	DOT11K_RRM_SUPPORT \
	DOT11R_FT_SUPPORT \
	ENTERPRISE_AP_SUPPORT \
	WIFI_EAP_FEATURE \
	TXRX_STAT_SUPPORT \
	ANTENNA_CONTROL_SUPPORT \
	MGMT_TXPWR_CTRL \
	DATA_TXPWR_CTRL \
	TXD_MGMT_TXPWR_CTRL \
	CHUTIL_SUPPORT \
	NF_SUPPORT \
	RA_PHY_RATE_SUPPORT \
	MBSS_DTIM_SUPPORT \
	AMPDU_CONF_SUPPORT \
	ACK_CTS_TIMEOUT_SUPPORT \
	TX_LATENCY_SUPPORT \
	RADIUS_MAC_AUTH_SUPPORT \
	VLAN_SUPPORT \
	VLAN_GTK_SUPPORT \
	DYNAMIC_VLAN_SUPPORT \
	CUSTOMISED_HOSTAPD_SUPPORT \
	APCLI_SUPPLICANT_SUPPORT \
	WDS_STA_SUPPORT \
	MBSS_AS_WDS_AP_SUPPORT \
	MBO_SUPPORT \
	MAP_SUPPORT \
	MAP_R2_VER_SUPPORT \
	MAP_R3_VER_SUPPORT \
	MAP_R4_VER_SUPPORT \
	MAP_R5_VER_SUPPORT \
	MAP_R2_6E_SUPPORT \
	MAP_R3_6E_SUPPORT \
	MAP_VENDOR_SUPPORT \
	MAP_R6_SUPPORT \
	MAP_HOSTAPD_SUPPORT \
	REPORT_CH_TXPWR_SUPPORT \
	WPA3_SUPPORT \
	OWE_SUPPORT \
	WIFI_PKT_FWD_V1 \
	FIRST_IF_MT7915 \
	FIRST_IF_MT7990 \
	FIRST_IF_BELLWETHER \
	FIRST_IF_MT7992 \
	FIRST_IF_MT7993 \
	FIRST_IF_BLACKHAWK \
	SECOND_IF_MT7915 \
	SECOND_IF_MT7990 \
	SECOND_IF_BELLWETHER \
	SECOND_IF_MT7992 \
	SECOND_IF_MT7993 \
	SECOND_IF_BLACKHAWK \
	THIRD_IF_NONE \
	THIRD_IF_MT7915 \
	THIRD_IF_MT7990 \
	THIRD_IF_BELLWETHER \
	THIRD_IF_MT7992 \
	THIRD_IF_MT7993 \
	THIRD_IF_BLACKHAWK \
	CHIP_MT7915 \
	CHIP_MT7990 \
	CHIP_BELLWETHER \
	CHIP_MT7992 \
	CHIP_MT7993 \
	CHIP_BLACKHAWK \
	RT_THIRD_CARD \
	RT_THIRD_IF_RF_OFFSET \
	THIRD_IF_EEPROM_FLASH \
	THIRD_IF_EEPROM_PROM \
	THIRD_IF_EEPROM_EFUSE \
	RT_THIRD_CARD_EEPROM \
	SPECTRUM_SUPPORT \
	PHY_ICS_SUPPORT \
	MULTI_PROFILE_SUPPORT \
	PRE_CAL_TRX_SET1_SUPPORT \
	MWDS \
	MCAST_RATE_SPECIFIC \
	WLAN_HOOK \
	COEX_SUPPORT \
	EASY_SETUP_SUPPORT \
	EVENT_NOTIFIER_SUPPORT \
	AIR_MONITOR \
	OFFCHANNEL_SCAN_FEATURE \
	WNM_SUPPORT \
	INTERWORKING \
	LINUX_NET_TXQ_SUPPORT \
	MEMORY_SHRINK \
	RPS_EFFICIENCY \
	WHNAT_SUPPORT \
	DEBUGGER_SUPPORT \
	FAST_NAT_SUPPORT \
	PRE_CAL_TRX_SET2_SUPPORT \
	LINK_TEST_SUPPORT \
	TCP_RACK_SUPPORT \
	FQ_SCH_SUPPORT \
	BRCM_256QAM_SUPPORT \
	VHT_TXBF_2G_EPIGRAM_IE_SUPPORT \
	DSCP_QOS_MAP_SUPPORT \
	DSCP_PRI_SUPPORT \
	QOS_R1_SUPPORT \
	VERIFICATION_MODE \
	PCIE_ASPM_DYM_CTRL_SUPPORT \
	MIN_PHY_RATE_SUPPORT \
	FAST_UP_RATE_SUPPORT \
	TXRX_STAT_SUPPORT \
	VENDOR_FEATURE11_SUPPORT \
	WIFI_TWT_SUPPORT \
	CTXD_MEM_CPY_SUPPORT \
	CTXD_SCATTER_AND_GATHER_SUPPORT \
	SINGLE_SKU \
	SNIFFER_SUPPORT \
	SNIFFER_RADIOTAP_SUPPORT \
	SYSDVT \
	WARP_V2 \
	OCE_SUPPORT \
	WIFI_FW_BIN_LOAD \
	CONNINFRA_APSOC \
	HWIFI_SUPPORT \
	UNIFIED_COMMAND \
	6G_SUPPORT \
	6G_AFC_SUPPORT \
	ADIE_MT7977 \
	SKU_TYPE \
	SEL_DUAL_BAND_SUPPORT \
	FW_LOG_TYPE \
	ADIE_TYPE \
	TR181_SUPPORT \
	MLME_MULTI_QUEUE_SUPPORT \
	EXPERIMENTAL_FEATURES \
	IGMP_SNOOP_SUPPORT \
	SPECIAL_RPS_SUPPORT \
	BA_REORDER_ARRAY_SUPPORT \
	CSI_SUPPORT \
	RTMP_WLAN_HOOK_SUPPORT \
	CCN34_SPLIT_MAC_SUPPORT \
	CCN67_SPLIT_MAC_SUPPORT \
	EAP_QUICK_CHANNEL_SWITCH_WITHOUT_CSA \
	SW_CONNECT_SUPPORT \
	DFS_SLAVE_SUPPORT \
	ANDLINK_SUPPORT \
	GTB_APP_SUPPORT \
	EXT_BUILD_CHANNEL_LIST \
	MEMORY_SLIM_SUPPORT \
	HIGH_PRIO_QUEUE_SUPPORT \
	BCN_EXTCAP_VAR_LEN \
	FTM_SUPPORT \
	ZERO_PKT_LOSS_SUPPORT \
	IWCOMMAND_CFG80211_SUPPORT \
	CFG80211_FULL_OPS_SUPPORT \
	PWHM_SUPPORT \
	RSNO_SUPPORT \
	ICVERR_RESET_RRO \
	NON_WIFI_FREQ_5MHZ_SHIFT_SUPPORT \
	MLD_GROUP_RESTORE \
	UNIFIED_COUNTRY_CONFIG_SUPPORT

PKG_CONFIG_DEPENDS:=$(foreach c, $(PKG_KCONFIG),$(if $(CONFIG_MTK_WIFI7_$c),CONFIG_$(c)))

# warp 迁入本包的八项桥接键. 单列清单的理由同下方 MTK_HWIFI_PKG_KCONFIG 的注释:
# 这八项在 .config 里是顶层键(CONFIG_WARP_VERSION 等)不带 MTK_WIFI7_ 前缀,
# 展开式必须读 $(CONFIG_$c) 而非 $(CONFIG_MTK_WIFI7_$c), 与 277 项清单混用会全部读空.
# 清单内容与退出扫描前的 ../warp/Makefile 的 PKG_KCONFIG 一致.
WARP_PKG_KCONFIG := \
	WARP_VERSION \
	WARP_DBG_SUPPORT \
	WED_HW_RRO_SUPPORT \
	MTK_MEMORY_SHRINK \
	WARP_CHIPSET \
	WARP_WO_EMBEDDED_LOAD \
	WARP_MEMORY_LEAK_DBG \
	TARGET_mediatek

PKG_CONFIG_DEPENDS+=$(foreach c, $(WARP_PKG_KCONFIG),$(if $(CONFIG_$c),CONFIG_$(c)))

PKG_BUILD_PARALLEL:=1

# 与 ../mt_hwifi/Makefile 里 PKG_KCONFIG 的内容一致 (三项). 名字不同是为了不与
# 本包的 PKG_KCONFIG (mt_wifi 侧的 277 项) 混淆: MTK_HWIFI_C_FLAGS 的展开若误用
# 本包的 PKG_KCONFIG, 会把 277 个 mt_wifi 宏塞进 wlan_hwifi 的编译命令行.
# 这三项本身已在本包的 PKG_KCONFIG 里 (SUPPORT_OPENWRT / CCN34 / CCN67), 因此
# 配置指纹 PKG_CONFIG_DEPENDS 的覆盖范围已经包含它们, 不需要再追加一次.
MTK_HWIFI_PKG_KCONFIG := \
	SUPPORT_OPENWRT \
	CCN34_SPLIT_MAC_SUPPORT \
	CCN67_SPLIT_MAC_SUPPORT

# 收集钩子 (include/kernel.mk 的 collect_module_symvers) 按本变量遍历子目录.
# 默认值是 ".", 只读包根; 本包有四个 M= 子目录(mt_wifi_ap、wlan_hwifi、wifi_osal、warp_driver/warp), 必须显式列全,
# 否则各入口产出的 Module.symvers 都不会进入全局符号目录.
PKG_EXTMOD_SUBDIRS := mt_wifi_ap wlan_hwifi wifi_osal warp_driver/warp

include $(INCLUDE_DIR)/package.mk


TAR_CMD=$(HOST_TAR) -C $(1)/ $(TAR_OPTIONS)

BACKPORT_VERSION:=$(lastword $(subst /, , $(shell find $(KERNEL_BUILD_DIR) -type 'd' -name 'backports*')))

define KernelPackage/mt_wifi7
  CATEGORY:=MTK Properties
  TITLE:=MTK wifi7 AP driver
  DEPENDS:=blkid +MTK_WIFI7_CFG80211_SUPPORT:kmod-cfg80211 +kmod-mt_osal
ifeq ($(CONFIG_MTK_CONNINFRA_APSOC),y)
  DEPENDS+=+kmod-conninfra
endif

ifneq ($(CONFIG_MTK_WIFI7_FAST_NAT_SUPPORT), )
ifneq ($(CONFIG_MTK_WIFI7_WHNAT_SUPPORT), )
  DEPENDS+=+kmod-mediatek_hnat
endif
endif
  FILES:=$(PKG_BUILD_DIR)/mt_wifi_ap/mt_wifi.ko
  AUTOLOAD:=$(call AutoLoad,61,mt_wifi)
ifneq ($(CONFIG_MTK_WIFI7_DEBUGGER_SUPPORT), )
  FILES+=$(PKG_BUILD_DIR)/mt_wifi/os/linux/plug_in/debugger/debugger_wifi.ko
endif

ifeq ($(CONFIG_MTK_CONNINFRA_APSOC),y)
ifeq ($(CONFIG_FPGA_EARLY_PORTING),y)
  AUTOLOAD:=
endif
endif
  SUBMENU:=Drivers
  MENU:=1

ifeq ($(CONFIG_MTK_WIFI7_CFG80211_SUPPORT),y)
	AUTOLOAD:=$(call AutoLoad,61,mt_wifi)
endif
endef
define KernelPackage/mt_wifi7/config
	source "$(SOURCE)/config.in"
endef


NOSTDINC_FLAGS :=
ifeq ($(CONFIG_MTK_WIFI7_CFG80211_SUPPORT),y)
NOSTDINC_FLAGS += \
        $(KERNEL_NOSTDINC_FLAGS) \
        -DBACKPORT_NOSTDINC \
        -I$(PKG_BUILD_DIR) \
        -I$(PKG_BUILD_DIR)/include \
        -I$(STAGING_DIR)/usr/include/mac80211-backport \
        -I$(STAGING_DIR)/usr/include/mac80211-backport/uapi \
        -I$(STAGING_DIR)/usr/include/mac80211 \
        -I$(STAGING_DIR)/usr/include/mac80211/uapi \
        -include backport/backport.h
endif

# MT_WIFI_COMMON_SUPPORT 控制 mt_wifi/include/os/mt_linux.h 走"函数声明"分支而不是"宏映射"分支。
# 声明由 wifi_osal 提供实现与导出; 该宏与 kmod-mt_wifi_cmn 是否选中无关(ECR-v11-054)。
NOSTDINC_FLAGS += \
	-DMT_WIFI_COMMON_SUPPORT

ifneq ($(CONFIG_MTK_WIFI7_CCN34_SPLIT_MAC_SUPPORT),y)
ifneq ($(CONFIG_MTK_WIFI7_CCN67_SPLIT_MAC_SUPPORT),y)
ifeq ($(CONFIG_MTK_WIFI7_CFG80211_SUPPORT),y)
KCFLAGS += \
	-DNO_MTK_WEXT_PRIV
endif
endif
endif

KCFLAGS += $(if $(CONFIG_MTK_WIFI7_OSAL_SUPPORT), -DMT_WIFI_COMMON_SUPPORT -DMT_WIFI_OSAL_SUPPORT -I$(STAGING_DIR)/usr/include/mt_wifi -I$(STAGING_DIR)/usr/include/mt_wifi/os)

# ==============================================================================
# 以下内容迁自 ../mt_hwifi/Makefile, 目的: 一个包内顺序编出两组模块.
# 迁入项: 20 个 KernelPackage 定义, KernelPackage/mt_hwifi/install,
#   MTK_HWIFI_C_FLAGS 编译宏清单, Build/Compile/mt7992 与 mt7990 两个子 define.
# 未迁入项: KernelPackage/mt_hwifi/config (它 source 的 config.in 与本包
#   KernelPackage/mt_wifi7/config 是同一份文件, 迁入会导致 Kconfig 重复 source
#   同一文件; 该 config.in 的内容已并入本包 config.in).
# 未迁入项: ../mt_hwifi/Makefile 里那两条 KCFLAGS 追加. 理由分两条, 都不是
#   "重复了也无害"这种含糊判断:
#     一, -DMT_WIFI_COMMON_SUPPORT: 该宏在 src/wlan_hwifi/ 全树零消费点
#       (grep -rn MT_WIFI_COMMON_SUPPORT src/wlan_hwifi/ 无命中), 传与不传
#       不影响任何目标文件的预处理结果. 本包第一条 M= 的 NOSTDINC_FLAGS
#       仍带该宏, 因为 src/mt_wifi/ 侧有消费点.
#     二, OSAL 分支 (-DMT_WIFI_COMMON_SUPPORT -I$(STAGING_DIR)/usr/include/mt_wifi):
#       本文件上方的 KCFLAGS 已有同名分支且多给一个 -I$(STAGING_DIR)/usr/include/mt_wifi/os.
#       两条都写会产生重复 -D, 所以只保留本文件上方那条.
# 保留但冗余: 本包 Build/Compile 末尾那条
#   cp mt_wifi_ap/Module.symvers 到包根.
#   它的原用途是让 PKG_EXTMOD_SUBDIRS 默认值 "." 扫到 mt_wifi_ap 的符号;
#   本改动显式列了子目录, 收集钩子不再读包根, 所以这条 cp 已无消费方.
#   保留的理由是不改变既有产物形态(包根有 Module.symvers 是可观测事实),
#   删除它的收益为零, 而删掉后若有未知路径在包根找该文件就会出问题.
# ==============================================================================

# warp 迁入本包(2026-11-14 决定: 与 mt_wifi、wifi_osal、wlan_hwifi 统一由本包编译).
# ECR-v11-120: 修正 warp 源基线与 M= 序数注释.
# 包名仍为 warp, 因此 .config 的 CONFIG_PACKAGE_kmod-warp=y 与 config.in 首行
# PACKAGE_kmod-warp 都不需要改. 源码用 src/warp_driver/warp 这份(以 20250613 独立
# warp 包为基线, 本地修复见各 ECR), 不再用 ../warp/src 那份旧基线.
# FILES 的路径带 warp_driver/warp 中缀, 因为该 M= 指向该子目录, ko 落在子目录下.
define KernelPackage/warp
	CATEGORY:=MTK Properties
	TITLE:=MTK warp driver
	DEPENDS:=+(TARGET_mediatek):kmod-mediatek_hnat
	FILES:=$(PKG_BUILD_DIR)/warp_driver/warp/mtk_warp.ko
	AUTOLOAD:=$(call AutoLoad,60,mtk_warp,1)
	SUBMENU:=Drivers
	MENU:=1
endef

define KernelPackage/warp/config
	source "$(SOURCE)/config.warp.in"
endef

# WOCPU 固件安装: 迁自退出扫描前的 ../warp/Makefile, 唯一改动是 bin 路径
# 从 $(PKG_BUILD_DIR)/bin 改为 $(PKG_BUILD_DIR)/warp_driver/warp/bin
# ECR-v11-120: 修正 M= 序数注释.
# (该 M= 指向该子目录, 源码与 bin 随 Prepare 拷进同名子路径).
ifeq ($(CONFIG_WED_HW_RRO_SUPPORT), y)
define KernelPackage/warp/install
	$(INSTALL_DIR) $(1)/lib/firmware
	cp $(PKG_BUILD_DIR)/warp_driver/warp/bin/*WOCPU*_RAM_CODE_release.bin $(1)/lib/firmware/;
endef
endif

define KernelPackage/mt_osal
	CATEGORY:=MTK Properties
	TITLE:=MediaTek WiFi OS Abstraction Layer driver
	FILES:=$(PKG_BUILD_DIR)/wifi_osal/mt_wifi_osal.ko
	AUTOLOAD:=$(call AutoLoad,59,mt_wifi_osal)
	SUBMENU:=Drivers
endef

define KernelPackage/mt_hwifi
	CATEGORY:=MTK Properties
	TITLE:=MediaTek HW abstraction layer driver
	DEPENDS:=+kmod-mt_wifi7 +kmod-mt_osal
	FILES:=$(PKG_BUILD_DIR)/wlan_hwifi/mtk_hwifi.ko
	AUTOLOAD:=$(call AutoLoad,62,mtk_hwifi)
	SUBMENU:=Drivers
	MENU:=1
endef

define KernelPackage/mt_hwifi/description
	Provide HW abstraction layer for CONNAC3/5 interface, mac80211 driver
endef


define KernelPackage/mtk_pci
	CATEGORY:=MTK Properties
	TITLE:=MediaTek HWIFI PCI driver
	DEPENDS:=kmod-mt_hwifi @MTK_HWIFI_PCI_SUPPORT +kmod-mt_osal
	FILES+=$(PKG_BUILD_DIR)/wlan_hwifi/mtk_pci.ko
	AUTOLOAD:=$(call AutoLoad,63,mtk_pci)
	SUBMENU:=Drivers
endef

define KernelPackage/mtk_wed
	CATEGORY:=MTK Properties
	TITLE:=MediaTek HWIFI WED driver
	DEPENDS:=kmod-mt_hwifi kmod-warp kmod-mtk_pci @MTK_HWIFI_WED_SUPPORT
	FILES+=$(PKG_BUILD_DIR)/wlan_hwifi/mtk_wed.ko
	AUTOLOAD:=$(call AutoLoad,64,mtk_wed)
	SUBMENU:=Drivers
endef

define KernelPackage/en_npu
	CATEGORY:=MTK Properties
	TITLE:=AIROHA HWIFI NPU driver
	DEPENDS:=kmod-mt_hwifi kmod-warp kmod-mtk_pci kmod-mtk_wed @EN_HWIFI_NPU_SUPPORT
	FILES+=$(PKG_BUILD_DIR)/wlan_hwifi/en_npu.ko
	AUTOLOAD:=$(call AutoLoad,65,en_npu)
	SUBMENU:=Drivers
endef

define KernelPackage/connac_if
	CATEGORY:=MTK Properties
	TITLE:=MediaTek HWIFI CONNAC3/5 interface layer driver
	DEPENDS:=kmod-mt_hwifi @MTK_HWIFI_CONNAC_IF_SUPPORT
	FILES+=$(PKG_BUILD_DIR)/wlan_hwifi/connac_if.ko
	AUTOLOAD:=$(call AutoLoad,63,connac_if)
	SUBMENU:=Drivers
endef

define KernelPackage/mt7915_
	CATEGORY:=MTK Properties
	TITLE:=MediaTek HWIFI MT7915 driver
	DEPENDS:=kmod-mt_hwifi @MTK_HWIFI_MT7915
	FILES+=$(PKG_BUILD_DIR)/wlan_hwifi/mt7915.ko \
	       $(PKG_BUILD_DIR)/wlan_hwifi/mt7915_dbg.ko
	AUTOLOAD:=$(call AutoLoad,66,mt7915)
	SUBMENU:=Drivers
endef

define KernelPackage/mt7916_
        CATEGORY:=MTK Properties
        TITLE:=MediaTek HWIFI MT7916 driver
        DEPENDS:=kmod-mt_hwifi @MTK_HWIFI_MT7916
        FILES+=$(PKG_BUILD_DIR)/wlan_hwifi/mt7916.ko
        AUTOLOAD:=$(call AutoLoad,66,mt7916)
        SUBMENU:=Drivers
endef

define KernelPackage/bellwether
	CATEGORY:=MTK Properties
	TITLE:=MediaTek HWIFI Bellwether driver
	DEPENDS:=kmod-mt_hwifi @MTK_HWIFI_BELLWETHER
	FILES+=$(PKG_BUILD_DIR)/wlan_hwifi/bellwether.ko
	AUTOLOAD:=$(call AutoLoad,66,bellwether)
	SUBMENU:=Drivers
endef

define KernelPackage/mt7990
	CATEGORY:=MTK Properties
	TITLE:=MediaTek HWIFI MT7990 driver
	DEPENDS:=kmod-mt_hwifi @MTK_HWIFI_MT7990
	FILES+=$(PKG_BUILD_DIR)/wlan_hwifi/mt7990.ko
	MODPARAMS.mt7990:=option_type=$(CONFIG_MTK_HWIFI_MT7990_OPTION_TYPE) \
			  rro_enable=$(CONFIG_MTK_HWIFI_MT7990_RRO_SUPPORT) \
			  intr_option_set=$(CONFIG_MTK_HWIFI_MT7990_INTR_OPTION_SET)
	AUTOLOAD:=$(call AutoLoad,66,mt7990)
	SUBMENU:=Drivers
endef

define KernelPackage/mt7990/config
	if PACKAGE_kmod-mt7990

	config MTK_HWIFI_MT7990_RRO_SUPPORT
		string "HWIFI MT7990 RRO Support"
		default Y
		depends on PACKAGE_kmod-mt_hwifi

	config MTK_HWIFI_MT7990_OPTION_TYPE
		int "HWIFI MT7990 Option Type"
		default 1
		depends on PACKAGE_kmod-mt_hwifi

	config MTK_HWIFI_MT7990_INTR_OPTION_SET
		int "HWIFI MT7990 Interrupt Option Set"
		default 0
		depends on PACKAGE_kmod-mt_hwifi

	endif #PACKAGE_kmod-mt7990#
endef

define KernelPackage/mt7990_dbg
	CATEGORY:=MTK Properties
	TITLE:=MediaTek HWIFI MT7990 Debug driver
	DEPENDS:=kmod-mt7990 kmod-mtk_pci @MTK_HWIFI_MT7990
	FILES+=$(PKG_BUILD_DIR)/wlan_hwifi/mt7990_dbg.ko
	SUBMENU:=Drivers
	DEFAULT:=PACKAGE_kmod-mt7990
endef

define KernelPackage/mt7991
	CATEGORY:=MTK Properties
	TITLE:=MediaTek HWIFI MT7991 driver
	DEPENDS:=kmod-mt_hwifi @MTK_HWIFI_MT7991
	FILES+=$(PKG_BUILD_DIR)/wlan_hwifi/mt7991.ko
	AUTOLOAD:=$(call AutoLoad,66,mt7991)
	SUBMENU:=Drivers
endef

define KernelPackage/mt7992
	CATEGORY:=MTK Properties
	TITLE:=MediaTek HWIFI MT7992 driver
	DEPENDS:=kmod-mt_hwifi @MTK_HWIFI_MT7992
	FILES+=$(PKG_BUILD_DIR)/wlan_hwifi/mt7992.ko
	MODPARAMS.mt7992:=option_type=$(CONFIG_MTK_HWIFI_MT7992_OPTION_TYPE) \
			  rro_mode=$(CONFIG_MTK_HWIFI_MT7992_RRO_MODE) \
			  intr_option_set=$(CONFIG_MTK_HWIFI_MT7992_INTR_OPTION_SET)
	AUTOLOAD:=$(call AutoLoad,66,mt7992)
	SUBMENU:=Drivers
endef

define KernelPackage/mt7992/config
	if PACKAGE_kmod-mt7992

	config MTK_HWIFI_MT7992_RRO_MODE
		int "HWIFI MT7992 RRO Mode"
		default 5
		depends on PACKAGE_kmod-mt_hwifi

	config MTK_HWIFI_MT7992_OPTION_TYPE
		int "HWIFI MT7992 Option Type"
		default 1
		depends on PACKAGE_kmod-mt_hwifi

	config MTK_HWIFI_MT7992_INTR_OPTION_SET
		int "HWIFI MT7992 Interrupt Option Set"
		default 4
		depends on PACKAGE_kmod-mt_hwifi

	endif #PACKAGE_kmod-mt7992#
endef

define KernelPackage/mt7992_dbg
	CATEGORY:=MTK Properties
	TITLE:=MediaTek HWIFI MT7992 Debug driver
	DEPENDS:=kmod-mt7992 kmod-mtk_pci @MTK_HWIFI_MT7992
	FILES+=$(PKG_BUILD_DIR)/wlan_hwifi/mt7992_dbg.ko
	SUBMENU:=Drivers
	DEFAULT:=PACKAGE_kmod-mt7992
endef

define KernelPackage/mt799a
	CATEGORY:=MTK Properties
	TITLE:=MediaTek HWIFI MT799A driver
	DEPENDS:=kmod-mt_hwifi @MTK_HWIFI_MT799A
	FILES+=$(PKG_BUILD_DIR)/wlan_hwifi/mt799a.ko
	AUTOLOAD:=$(call AutoLoad,66,mt799a)
	SUBMENU:=Drivers
endef

define KernelPackage/mt7993
	CATEGORY:=MTK Properties
	TITLE:=MediaTek HWIFI MT7993 driver
	DEPENDS:=kmod-mt_hwifi @MTK_HWIFI_MT7993
	FILES+=$(PKG_BUILD_DIR)/wlan_hwifi/mt7993.ko
	MODPARAMS.mt7993:=option_type=$(CONFIG_MTK_HWIFI_MT7993_OPTION_TYPE) \
			  rro_mode=$(CONFIG_MTK_HWIFI_MT7993_RRO_MODE) \
			  intr_option_set=$(CONFIG_MTK_HWIFI_MT7993_INTR_OPTION_SET)
	AUTOLOAD:=$(call AutoLoad,66,mt7993)
	SUBMENU:=Drivers
endef

define KernelPackage/mt7993/config
	if PACKAGE_kmod-mt7993

	config MTK_HWIFI_MT7993_RRO_MODE
		int "HWIFI MT7993 RRO Mode"
		default 5
		depends on PACKAGE_kmod-mt_hwifi

	config MTK_HWIFI_MT7993_OPTION_TYPE
		int "HWIFI MT7993 Option Type"
		default 1
		depends on PACKAGE_kmod-mt_hwifi

	config MTK_HWIFI_MT7993_INTR_OPTION_SET
		int "HWIFI MT7993 Interrupt Option Set"
		default 4
		depends on PACKAGE_kmod-mt_hwifi

	endif #PACKAGE_kmod-mt7993#
endef

define KernelPackage/mt7993_dbg
	CATEGORY:=MTK Properties
	TITLE:=MediaTek HWIFI MT7993 Debug driver
	DEPENDS:=kmod-mt7993 kmod-mtk_pci @MTK_HWIFI_MT7993
	FILES+=$(PKG_BUILD_DIR)/wlan_hwifi/mt7993_dbg.ko
	SUBMENU:=Drivers
	DEFAULT:=PACKAGE_kmod-mt7993
endef

define KernelPackage/mt799b
	CATEGORY:=MTK Properties
	TITLE:=MediaTek HWIFI MT799B driver
	DEPENDS:=kmod-mt_hwifi @MTK_HWIFI_MT799B
	FILES+=$(PKG_BUILD_DIR)/wlan_hwifi/mt799b.ko
	AUTOLOAD:=$(call AutoLoad,66,mt799b)
	SUBMENU:=Drivers
endef

define KernelPackage/blackhawk_a0
	CATEGORY:=MTK Properties
	TITLE:=MediaTek HWIFI BLACKHAWK_A0 driver
	DEPENDS:=kmod-mt_hwifi @MTK_HWIFI_BLACKHAWK_A0
	FILES+=$(PKG_BUILD_DIR)/wlan_hwifi/blackhawk_a0.ko
	MODPARAMS.blackhawk_a0:=option_type=$(CONFIG_MTK_HWIFI_BLACKHAWK_A0_OPTION_TYPE) \
			  rro_mode=$(CONFIG_MTK_HWIFI_BLACKHAWK_A0_RRO_MODE) \
			  intr_option_set=$(CONFIG_MTK_HWIFI_BLACKHAWK_A0_INTR_OPTION_SET)
	AUTOLOAD:=$(call AutoLoad,66,blackhawk_a0)
	SUBMENU:=Drivers
endef

define KernelPackage/blackhawk_a0/config
	if PACKAGE_kmod-blackhawk_a0

	config MTK_HWIFI_BLACKHAWK_A0_RRO_MODE
		int "HWIFI BLACKHAWK_A0 RRO Mode"
		default 4
		depends on PACKAGE_kmod-mt_hwifi

	config MTK_HWIFI_BLACKHAWK_A0_OPTION_TYPE
		int "HWIFI BLACKHAWK_A0 Option Type"
		default 0
		depends on PACKAGE_kmod-mt_hwifi

	config MTK_HWIFI_BLACKHAWK_A0_INTR_OPTION_SET
		int "HWIFI BLACKHAWK_A0 Interrupt Option Set"
		default 0
		depends on PACKAGE_kmod-mt_hwifi

	endif #PACKAGE_kmod-blackhawk_a0#
endef

define KernelPackage/blackhawk_a0_dbg
	CATEGORY:=MTK Properties
	TITLE:=MediaTek HWIFI BLACKHAWK_A0 Debug driver
	DEPENDS:=kmod-blackhawk_a0 kmod-mtk_pci @MTK_HWIFI_BLACKHAWK_A0
	FILES+=$(PKG_BUILD_DIR)/wlan_hwifi/blackhawk_a0_dbg.ko
	SUBMENU:=Drivers
	DEFAULT:=PACKAGE_kmod-blackhawk_a0
endef

define KernelPackage/blackhawk_a0_pcie1
	CATEGORY:=MTK Properties
	TITLE:=MediaTek HWIFI BLACKHAWK_A0_PCIE1 driver
	DEPENDS:=kmod-mt_hwifi @MTK_HWIFI_BLACKHAWK_A0_PCIE1
	FILES+=$(PKG_BUILD_DIR)/wlan_hwifi/blackhawk_a0_pcie1.ko
	AUTOLOAD:=$(call AutoLoad,66,blackhawk_a0_pcie1)
	SUBMENU:=Drivers
endef

MTK_HWIFI_C_FLAGS:=$(foreach c, $(MTK_HWIFI_PKG_KCONFIG),$(if $(CONFIG_MTK_WIFI7_$c),CONFIG_$(c)=$(CONFIG_MTK_WIFI7_$(c))))

ifeq ($(CONFIG_MTK_HWIFI_WED_SUPPORT),y)
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_HIF_WED=m
else
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_HIF_WED=n
endif

ifeq ($(CONFIG_EN_HWIFI_NPU_SUPPORT),y)
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_HIF_NPU=m
else
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_HIF_NPU=n
endif

ifeq ($(CONFIG_MTK_HWIFI_MD_COEX_SUPPORT),y)
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_MD_COEX_SUPPORT=y
endif

ifeq ($(CONFIG_MTK_HWIFI_SW_AMSDU),y)
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_SW_AMSDU=y
endif

ifeq ($(CONFIG_MTK_HWIFI_FW_HDR_SUPPORT),y)
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_FW_HDR_SUPPORT=y
endif

ifeq ($(CONFIG_MTK_HWIFI_RX_PROCESS_WORKQUEUE),y)
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_RX_PROCESS_WORKQUEUE=y
endif

ifeq ($(CONFIG_MTK_HWIFI_MEM_SHRINK),y)
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_MEM_SHRINK=y
endif

ifneq ($(CONFIG_PACKAGE_kmod-mt7915_),y)
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_CHIP_MT7915=n
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_CHIP_MT7915_DBG=n
endif

ifneq ($(CONFIG_PACKAGE_kmod-mt7916_),y)
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_CHIP_MT7916=n
endif

ifneq ($(CONFIG_PACKAGE_kmod-bellwether),y)
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_CHIP_BELLWETHER=n
endif

ifneq ($(CONFIG_PACKAGE_kmod-mt7990),y)
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_CHIP_MT7990=n
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_CHIP_MT7990_DBG=n
endif

ifneq ($(CONFIG_PACKAGE_kmod-mt7991),y)
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_CHIP_MT7991=n
endif

ifneq ($(CONFIG_PACKAGE_kmod-mt7992),y)
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_CHIP_MT7992=n
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_CHIP_MT7992_DBG=n
endif

ifneq ($(CONFIG_PACKAGE_kmod-mt799a),y)
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_CHIP_MT799A=n
endif

ifneq ($(CONFIG_PACKAGE_kmod-mt7993),y)
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_CHIP_MT7993=n
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_CHIP_MT7993_DBG=n
endif

ifneq ($(CONFIG_PACKAGE_kmod-mt799b),y)
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_CHIP_MT799B=n
endif

ifneq ($(CONFIG_PACKAGE_kmod-blackhawk_a0),y)
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_CHIP_BLACKHAWK_A0=n
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_CHIP_BLACKHAWK_A0_DBG=n
endif

ifneq ($(CONFIG_PACKAGE_kmod-blackhawk_a0_pcie1),y)
	MTK_HWIFI_C_FLAGS+=CONFIG_HWIFI_CHIP_BLACKHAWK_A0_PCIE1=n
endif

define Build/Compile/mt7992
#Copy Kite FW header for differnet SKUs
ifeq ($(CONFIG_MTK_WIFI7_CHIP_MT7992),y)
ifeq ($(CONFIG_MTK_WIFI7_SKU_TYPE),"BE7200")
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_PATCH_MCU_1_1_hdr_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_PATCH_MCU_1_1_hdr.h
ifeq ($(CONFIG_MTK_WIFI7_FW_LOG_TYPE),"idx_log")
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_idx_1_1_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1.h
else
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1.h
endif
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1_TESTMODE_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1_TESTMODE.h
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_WACPU_RAM_CODE_1_1_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_WACPU_RAM_CODE_1_1.h
endif

ifeq ($(CONFIG_MTK_WIFI7_SKU_TYPE),"AX6000")
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_PATCH_MCU_1_1_hdr_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_PATCH_MCU_1_1_hdr.h
ifeq ($(CONFIG_MTK_WIFI7_FW_LOG_TYPE),"idx_log")
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_idx_1_1_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1.h
else
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1.h
endif
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1_TESTMODE_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1_TESTMODE.h
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_WACPU_RAM_CODE_1_1_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_WACPU_RAM_CODE_1_1.h
endif

ifeq ($(CONFIG_MTK_WIFI7_SKU_TYPE),"BE5040")
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_PATCH_MCU_2_1_hdr_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_PATCH_MCU_1_1_hdr.h
ifeq ($(CONFIG_MTK_WIFI7_FW_LOG_TYPE),"idx_log")
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_idx_2_1_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1.h
else
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_2_1_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1.h
endif
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_2_1_TESTMODE_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1_TESTMODE.h
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_WACPU_RAM_CODE_2_1_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_WACPU_RAM_CODE_1_1.h
endif

ifeq ($(CONFIG_MTK_WIFI7_SKU_TYPE),"BE6500")
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_PATCH_MCU_3_1_hdr_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_PATCH_MCU_1_1_hdr.h
ifeq ($(CONFIG_MTK_WIFI7_FW_LOG_TYPE),"idx_log")
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_idx_3_1_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1.h
else
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_3_1_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1.h
endif
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_3_1_TESTMODE_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1_TESTMODE.h
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_WACPU_RAM_CODE_3_1_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_WACPU_RAM_CODE_1_1.h
endif

ifeq ($(CONFIG_MTK_WIFI7_SKU_TYPE),"BE3600SDB")
	cat $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_4_1_TESTMODE_.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_5_1_TESTMODE_.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_6_1_TESTMODE_.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1_TESTMODE_sdb.h > $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1_TESTMODE.h
ifeq ($(CONFIG_MTK_WIFI7_CCN34_SPLIT_MAC_SUPPORT),y)
	cat $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_PATCH_MCU_4_1_hdr_ccn34.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_PATCH_MCU_5_1_hdr_ccn34.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_PATCH_MCU_6_1_hdr_ccn34.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_PATCH_MCU_1_1_hdr_sdb_ccn34.h > $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_PATCH_MCU_1_1_hdr.h
	cat $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_WACPU_RAM_CODE_4_1_ccn34.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_WACPU_RAM_CODE_5_1_ccn34.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_WACPU_RAM_CODE_6_1_ccn34.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_WACPU_RAM_CODE_1_1_sdb_ccn34.h > $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_WACPU_RAM_CODE_1_1.h
ifeq ($(CONFIG_MTK_WIFI7_FW_LOG_TYPE),"idx_log")
	cat $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_idx_4_1_ccn34.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_idx_5_1_ccn34.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_idx_6_1_ccn34.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_idx_1_1_sdb_ccn34.h > $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1.h
else
	cat $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_4_1_ccn34.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_5_1_ccn34.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_6_1_ccn34.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1_sdb_ccn34.h > $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1.h
endif
else
	cat $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_PATCH_MCU_4_1_hdr_.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_PATCH_MCU_5_1_hdr_.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_PATCH_MCU_6_1_hdr_.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_PATCH_MCU_1_1_hdr_sdb.h > $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_PATCH_MCU_1_1_hdr.h
ifeq ($(CONFIG_MTK_WIFI7_FW_LOG_TYPE),"idx_log")
	cat $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_idx_4_1_.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_idx_5_1_.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_idx_6_1_.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_idx_1_1_sdb.h > $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1.h
else
	cat $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_4_1_.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_5_1_.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_6_1_.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1_sdb.h > $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7992_1_1.h
endif
endif
	cat $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_WACPU_RAM_CODE_4_1_.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_WACPU_RAM_CODE_5_1_.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_WACPU_RAM_CODE_6_1_.h \
		$(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_WACPU_RAM_CODE_1_1_sdb.h > $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7992_WACPU_RAM_CODE_1_1.h
endif
endif
endef

define Build/Compile/mt7990
#Copy Eagle FW header for differnet SKUs
ifeq ($(CONFIG_MTK_HWIFI_MT7990),y)
ifeq ($(CONFIG_MTK_WIFI7_2ADIE_TRIBAND),y)
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7990_PATCH_MCU_1_1_hdr_2adie.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7990_PATCH_MCU_1_1_hdr.h
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7990_WACPU_RAM_CODE_1_1_2adie.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7990_WACPU_RAM_CODE_1_1.h
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7990_1_1_2adie.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7990_1_1.h
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7990_1_1_TESTMODE_2adie.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7990_1_1_TESTMODE.h
else
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7990_PATCH_MCU_1_1_hdr_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7990_PATCH_MCU_1_1_hdr.h
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7990_WACPU_RAM_CODE_1_1_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_MT7990_WACPU_RAM_CODE_1_1.h
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7990_1_1_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7990_1_1.h
	cp -rf $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7990_1_1_TESTMODE_.h $(PKG_BUILD_DIR)/mt_wifi/include/hw_ctrl/mcu_hdr/WIFI_RAM_CODE_MT7990_1_1_TESTMODE.h
endif
endif
endef

# 一个 Build/Compile 顺序执行四条 Kbuild M=, 顺序固定: 先 wifi_osal, 再 mt_wifi_ap, 再 warp, 最后 wlan_hwifi.
# 依赖方向(取证方法见同目录 AGENTS.md 第 3 节): wlan_hwifi 的 mtk_wed.ko 引用 warp 的导出
# (warp_register_client 族), 因此 warp 必须先于 wlan_hwifi 编译, 由后者的 KBUILD_EXTRA_SYMBOLS
# 带前者的 Module.symvers; warp 只引用内核侧 mediatek_hnat 的符号(全局 PKG_SYMVERS_DIR 覆盖),
# 不引用 mt_wifi/osal/wlan_hwifi 的导出.
#
# 为什么要四条: mt_wifi 树对 osal 符号的引用在树内既无函数体也无 static inline 实现,
# 只能由 wifi_osal 提供; wlan_hwifi 同理; warp 独立成条是
# ECR-v11-120: 修正 warp 源基线表述.
# ECR-v11-054 把 warp 驱动迁入本包的结果(源码 src/warp_driver/warp, 以 20250613 独立 warp 包为基线, 本地修复见各 ECR).
#
# 第二条(mt_wifi_ap)与第四条(wlan_hwifi)的 KBUILD_EXTRA_SYMBOLS 必须显式带前序 M= 目录的
# Module.symvers 字面路径:
#   (1) 依赖方向: osal 不引用其余入口的符号; mt_wifi 与 wlan_hwifi 引用 osal 的; wlan_hwifi 还引用
#       mt_wifi_ap 与 warp 的; warp 不引用前三条的;
#   (2) recipe 整段一次性展开, $(wildcard) 看不到同一 recipe 前一行刚产出的文件,
#       因此这些路径必须是字面值, 不能包 $(wildcard);
#   (3) 前半段 $(wildcard $(PKG_SYMVERS_DIR)/*.symvers) 必须保留, 那是
#       KERNEL_MAKE_FLAGS 注入的全局符号目录, 覆盖掉会丢掉其余包的 symvers;
#   (4) 命令行变量覆盖 M= 目录内 Makefile 的同名 +=, 这里是完整清单而非追加.
#
# 第二、四条的 glob 需 filter-out 本包自己的 mt_wifi7.symvers(2026-11-14 第五轮实测):
#   collect_module_symvers 是 Hooks/Compile/Post, 每次编译成功后把四个 M= 子目录的
#   Module.symvers 合并写进 PKG_SYMVERS_DIR/mt_wifi7.symvers.
#   此后每一轮的 glob 都带上这份收集文件, 再叠加字面路径指向的同一份 Module.symvers,
#   modpost 对同一符号读到两遍, 报 exported twice 并使 modpost 失败.
#   剔除的只是本包自己的收集文件(其内容已由字面路径覆盖), 其余包的 symvers 一个不少.
#   第三条 warp 不带任何字面路径, glob 单次读入无重复, 保持原样.
#
# 第二、四条 M= 不传 NOSTDINC_FLAGS: 与 ../mt_hwifi/Makefile 原来的写法一致.
#   NOSTDINC_FLAGS 是 cfg80211 backport 的头文件与 -nostdinc 开关, 这两条入口
#   不使用 backport. 当前 cfg80211 未启用时传了也是空; 一旦启用, 传入的
#   -nostdinc 与 -include backport/backport.h 会给它们引入不必要的编译前提.
# ECR-v11-119: 四条 $(MAKE) 前加 + 前缀, 嵌套 make 才能继承 jobserver 的文件描述符;
#   缺 + 时子 make 报 jobserver unavailable 并退化为 -j1.
define Build/Compile
	$(Build/Compile/mt7990)
	$(Build/Compile/mt7992)
	+$(MAKE) $(PKG_JOBS) -C "$(LINUX_DIR)" V=1 \
		$(KERNEL_MAKE_FLAGS) \
		M="$(PKG_BUILD_DIR)/wifi_osal" \
		LINUX_DIR="$(KERNEL_BUILD_DIR)" \
	 	KCFLAGS="$(KCFLAGS)" \
		modules
	+$(MAKE) $(PKG_JOBS) -C "$(LINUX_DIR)" V=1 \
		$(KERNEL_MAKE_FLAGS) \
		KBUILD_EXTRA_SYMBOLS="$(filter-out $(PKG_SYMVERS_DIR)/mt_wifi7.symvers,$(wildcard $(PKG_SYMVERS_DIR)/*.symvers)) $(PKG_BUILD_DIR)/wifi_osal/Module.symvers" \
		M="$(PKG_BUILD_DIR)/mt_wifi_ap" \
		LINUX_DIR="$(KERNEL_BUILD_DIR)" \
		$(foreach c, $(PKG_KCONFIG),$(if $(CONFIG_MTK_WIFI7_$c),CONFIG_$(c)=$(CONFIG_MTK_WIFI7_$(c)))) \
		NOSTDINC_FLAGS="$(NOSTDINC_FLAGS)" \
	 	KCFLAGS="$(KCFLAGS)" \
		modules
	+$(MAKE) $(PKG_JOBS) -C "$(LINUX_DIR)" V=1 \
		$(KERNEL_MAKE_FLAGS) \
		KBUILD_EXTRA_SYMBOLS="$(wildcard $(PKG_SYMVERS_DIR)/*.symvers)" \
		M="$(PKG_BUILD_DIR)/warp_driver/warp" \
		LINUX_DIR="$(KERNEL_BUILD_DIR)" \
		$(foreach c, $(WARP_PKG_KCONFIG),$(if $(CONFIG_$c),CONFIG_$(c)=$(CONFIG_$(c)))) \
	 	KCFLAGS="$(KCFLAGS)" \
		modules
	+$(MAKE) $(PKG_JOBS) -C "$(LINUX_DIR)" V=1 \
		$(KERNEL_MAKE_FLAGS) \
		KBUILD_EXTRA_SYMBOLS="$(filter-out $(PKG_SYMVERS_DIR)/mt_wifi7.symvers,$(wildcard $(PKG_SYMVERS_DIR)/*.symvers)) $(PKG_BUILD_DIR)/wifi_osal/Module.symvers $(PKG_BUILD_DIR)/mt_wifi_ap/Module.symvers $(PKG_BUILD_DIR)/warp_driver/warp/Module.symvers" \
		M="$(PKG_BUILD_DIR)/wlan_hwifi" \
		LINUX_DIR="$(KERNEL_BUILD_DIR)" \
		$(MTK_HWIFI_C_FLAGS) \
	 	KCFLAGS="$(KCFLAGS)" \
		modules
	touch $(PKG_BUILD_DIR)/.no_autorebuild
	cp $(PKG_BUILD_DIR)/mt_wifi_ap/Module.symvers $(PKG_BUILD_DIR)/Module.symvers
endef
define KernelPackage/mt_wifi7/install
	rm -rf $(1)/lib/firmware/
	$(INSTALL_DIR) $(1)/lib/firmware/
	$(INSTALL_DIR) $(1)/etc/wireless/mediatek
ifeq ($(CONFIG_MTK_WIFI7_WFA_SCRIPTS),y)
	rm -rf $(1)/etc/wireless/mediatek/wfa_scripts
	$(INSTALL_DIR) $(1)/etc/wireless/mediatek/wfa_scripts/APSetting
	$(INSTALL_DIR) $(1)/etc/wireless/mediatek/wfa_scripts/FixedRate
	$(INSTALL_DIR) $(1)/etc/wireless/mediatek/wfa_scripts/handy_commands
	$(INSTALL_DIR) $(1)/etc/wireless/mediatek/wfa_scripts/Performance_BRCM
	$(INSTALL_DIR) $(1)/etc/wireless/mediatek/wfa_scripts/SnifferSetting
	$(INSTALL_DIR) $(1)/etc/wireless/mediatek/wfa_scripts/TX_pwr
	$(INSTALL_DIR) $(1)/etc/wireless/mediatek/wfa_scripts/WiFi7_setting
endif
ifeq ($(CONFIG_MTK_WIFI7_CHIP_BELLWETHER),y)
ifeq ($(CONFIG_MTK_WIFI7_ADIE_MT7977),y)
ifeq ($(CONFIG_MTK_WIFI7_DUAL_ADIE_MT7977), y)
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/bellwether/rebb/BELLWETHER_EEPROM_MT7977D.bin $(1)/lib/firmware/BELLWETHER_EEPROM.bin
else
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/bellwether/rebb/BELLWETHER_EEPROM_MT7977_5G.bin $(1)/lib/firmware/BELLWETHER_EEPROM.bin
endif
else
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/bellwether/rebb/BELLWETHER_EEPROM.bin $(1)/lib/firmware/.
ifeq ($(CONFIG_MTK_WIFI7_WFA_SCRIPTS),y)
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/wifi_driver/tools/wfa_scripts/APSetting/* $(1)/etc/wireless/mediatek/wfa_scripts/APSetting
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/wifi_driver/tools/wfa_scripts/FixedRate/* $(1)/etc/wireless/mediatek/wfa_scripts/FixedRate
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/wifi_driver/tools/wfa_scripts/handy_commands/* $(1)/etc/wireless/mediatek/wfa_scripts/handy_commands
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/wifi_driver/tools/wfa_scripts/Performance_BRCM/* $(1)/etc/wireless/mediatek/wfa_scripts/Performance_BRCM
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/wifi_driver/tools/wfa_scripts/SnifferSetting/* $(1)/etc/wireless/mediatek/wfa_scripts/SnifferSetting
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/wifi_driver/tools/wfa_scripts/TX_pwr/* $(1)/etc/wireless/mediatek/wfa_scripts/TX_pwr
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/wifi_driver/tools/wfa_scripts/WiFi7_setting/* $(1)/etc/wireless/mediatek/wfa_scripts/WiFi7_setting
endif
endif
endif
ifeq ($(CONFIG_MTK_WIFI7_CHIP_MT7990),y)
ifeq ($(CONFIG_MTK_WIFI7_SKU_TYPE),"BE13000_255")
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/MT7990_EEPROM_255_eFEM.bin $(1)/lib/firmware/.
else
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/MT7990_EEPROM.bin $(1)/lib/firmware/.
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/MT7990_iPAiLNA_EEPROM.bin $(1)/lib/firmware/.
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/MT7990_EEPROM_iFEM233.bin $(1)/lib/firmware/.
endif
ifeq ($(CONFIG_MTK_WIFI7_ADIE_TYPE),"MT7977")
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/uni_e2p_7977/MT7990_7977_EEPROM.bin $(1)/lib/firmware/MT7990_EEPROM.bin
else ifeq ($(CONFIG_MTK_WIFI7_ADIE_TYPE),"MT7979")
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/pre8_7979/MT7990_7979_EEPROM.bin $(1)/lib/firmware/MT7990_EEPROM.bin
else ifeq ($(CONFIG_MTK_WIFI7_ADIE_TYPE),"MT7777")
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/uni_e2p_7777/MT7990_7777_EEPROM.bin $(1)/lib/firmware/MT7990_EEPROM.bin
endif

endif
ifeq ($(CONFIG_MTK_WIFI7_CHIP_MT7992),y)
ifeq ($(CONFIG_MTK_WIFI7_SEL_DUAL_BAND_SUPPORT),y)
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/MT7992_SDB_EEPROM.bin $(1)/lib/firmware/.
else
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/MT7992_EEPROM.bin $(1)/lib/firmware/.
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin $(1)/lib/firmware/.
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/MT7992_MT7978_MT7979_EEPROM_BE6500_iPAiLNA.bin $(1)/lib/firmware/.
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/MT7992_MT7976_MT7977_EEPROM_BE7200_ePAeLNA_midFEM.bin $(1)/lib/firmware/.
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/MT7992_MT7975_MT7977_EEPROM_BE7200_2i5e_sky_nonlinear.bin $(1)/lib/firmware/.
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/MT7991_MT7976_EEPROM_BE5040_iPAiLNA.bin $(1)/lib/firmware/.
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/MT7991_MT7976_EEPROM_BE5040_ePAeLNA.bin $(1)/lib/firmware/.
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/mt_wifi/tools/fw_parser/get_consys_log.sh $(1)/etc/wireless/mediatek/
endif
endif
ifeq ($(CONFIG_MTK_WIFI7_CHIP_MT7993),y)
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7993/rebb/MT7993_EEPROM.bin $(1)/lib/firmware/.
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7993/rebb/MT7993_MT7976_EEPROM_BE3600_iPAiLNA.bin $(1)/lib/firmware/.
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7993/rebb/MT7993_MT7976_EEPROM_BE3600_ePAeLNA.bin $(1)/lib/firmware/.
	if [ -d "$(PKG_BUILD_DIR)/wifi_driver" ]; then \
		$(INSTALL_BIN) $(PKG_BUILD_DIR)/mt_wifi/tools/fw_parser/get_consys_log.sh $(1)/etc/wireless/mediatek/; \
	else \
		$(INSTALL_BIN) $(PKG_BUILD_DIR)/mt_wifi/tools/fw_parser/get_consys_log.sh $(1)/etc/wireless/mediatek/; \
	fi
endif
ifeq ($(CONFIG_MTK_WIFI7_CHIP_BLACKHAWK),y)
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/blackhawk/rebb/BLACKHAWK_A0_EEPROM.bin $(1)/lib/firmware/.
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/blackhawk/rebb/BLACKHAWK_A0_MT7976_EEPROM_BN25000_iPAiLNA.bin $(1)/lib/firmware/.
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/blackhawk/rebb/BLACKHAWK_A0_MT7976_EEPROM_BN25000_ePAeLNA.bin $(1)/lib/firmware/.
endif
	$(INSTALL_DIR) $(1)/etc/init.d
	$(INSTALL_BIN) ./files/wifi_e2p.init $(1)/etc/init.d/wifi_e2p
ifeq ($(CONFIG_MTK_WIFI7_SEL_DUAL_BAND_SUPPORT),y)
	$(INSTALL_BIN) ./files/wifi_e2p_sdb.init $(1)/etc/init.d/wifi_e2p
endif
	$(INSTALL_BIN) ./files/wifi_testmode.init $(1)/etc/init.d/wifi_testmode
	$(INSTALL_BIN) ./files/wifi_fw_path.init $(1)/etc/init.d/wifi_fw_path
	$(INSTALL_BIN) ./files/wifi_msp.init $(1)/etc/init.d/wifi_msp
	$(INSTALL_DIR) $(1)/sbin
	$(INSTALL_BIN) ./files/wifi-testmode.sh $(1)/sbin/testmode.sh
	$(INSTALL_BIN) ./files/wifi-launch_testmode.sh $(1)/sbin/launch_testmode.sh
ifeq ($(CONFIG_MTK_WIFI7_SEL_DUAL_BAND_SUPPORT),y)
	$(INSTALL_BIN) ./files/wifi-select_sku.sh $(1)/sbin/select_sku.sh
endif
ifeq ($(CONFIG_MTK_WIFI7_PROFILING_SUPPORT),y)
	$(INSTALL_DIR) $(1)/etc/wireless/
	if [ "$$(CONFIG_first_card_name)" = "MT7990" -o "$$(CONFIG_second_card_name)" = "MT7990" ] ; then \
		$(INSTALL_DATA) $(PKG_BUILD_DIR)/mt_wifi/profiles/mt7990/* $(1)/etc/wireless/mediatek/; \
		if [ "$$(CONFIG_MTK_WIFI7_SKU_TYPE)" = "BE13000_255" ] ; then \
			$(INSTALL_DATA) $(PKG_BUILD_DIR)/mt_wifi/profiles/mt7990/mt7990.b1.5g.dat $(1)/etc/wireless/mediatek/mt7990.b1.dat; \
			$(INSTALL_DATA) $(PKG_BUILD_DIR)/mt_wifi/profiles/mt7990/mt7990.b2.5g.dat $(1)/etc/wireless/mediatek/mt7990.b2.dat; \
		fi; \
		if [ "$$(CONFIG_MTK_WIFI7_2ADIE_TRIBAND)" = "y" ] ; then \
			sed -i 's/DfsZeroWait=0/DfsZeroWait=1/g' $(1)/etc/wireless/mediatek/mt7990.b1.dat ; \
			sed -i 's/DfsDedicatedZeroWait=1/DfsDedicatedZeroWait=0/g' $(1)/etc/wireless/mediatek/mt7990.b1.dat ; \
			sed -i 's/DfsZeroWaitDefault=1/DfsZeroWaitDefault=0/g' $(1)/etc/wireless/mediatek/mt7990.b1.dat ; \
			sed -i '/DfsZeroWaitDefault/a\DfsNopExpireSetChPolicy=0' $(1)/etc/wireless/mediatek/mt7990.b1.dat ; \
		fi; \
	fi

	# Example combination mt7622 + Kite.
	if [ "$$(CONFIG_first_card_name)" = "MT7992" -o "$$(CONFIG_second_card_name)" = "MT7992" ] ; then \
		$(INSTALL_BIN) $(PKG_BUILD_DIR)/mt_wifi/profiles/mt7992/* $(1)/etc/wireless/mediatek/; \
		if [ "$$(CONFIG_MTK_WIFI7_SKU_TYPE)" = "BE3600SDB" ] ; then \
			cp $(1)/etc/wireless/l1profile.dat $(1)/etc/wireless/l1profile_3.dat ; \
			sed -i "s/mt7992.1_1.dat/mt7992.1_3.dat/" $(1)/etc/wireless/l1profile_3.dat; \
			sed -i "s/EEPROM_offset="0x0"/EEPROM_offset="0x4000"/" $(1)/etc/wireless/l1profile_3.dat; \
			cp $(1)/etc/wireless/l1profile.dat $(1)/etc/wireless/l1profile_2.dat ; \
			sed -i "s/mt7992.1_1.dat/mt7992.1_2.dat/" $(1)/etc/wireless/l1profile_2.dat; \
			sed -i "s/EEPROM_offset="0x0"/EEPROM_offset="0x2000"/" $(1)/etc/wireless/l1profile_2.dat; \
			cp $(1)/etc/wireless/l1profile.dat $(1)/etc/wireless/l1profile_1.dat ; \
		fi; \
	fi

	# griffin
	if [ "$$(CONFIG_first_card_name)" = "MT7993" -o "$$(CONFIG_second_card_name)" = "MT7993" ] ; then \
		$(INSTALL_DATA) $(PKG_BUILD_DIR)/mt_wifi/profiles/griffin/* $(1)/etc/wireless/mediatek/; \
		if [ "$$(CONFIG_MTK_WIFI7_SKU_TYPE)" = "BE3600_26" ] ; then \
			sed -i "s/mt7993.b1.dat/mt7993.b2.dat/" $(1)/etc/wireless/mediatek/mt7993.1.dat ; \
		fi; \
	fi
endif
endef

define KernelPackage/mt_hwifi/install
	$(INSTALL_DIR) $(1)/lib/firmware/mediatek
ifeq ($(CONFIG_MTK_HWIFI_MT7915),y)
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7915/rebb/7915_WACPU_RAM_CODE_release.bin $(1)/lib/firmware/mediatek/mt7915_wa.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7915/rebb/WIFI_RAM_CODE_7915_E2.bin $(1)/lib/firmware/mediatek/mt7915_wm.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7915/rebb/mt7915_patch_e2_hdr.bin $(1)/lib/firmware/mediatek/mt7915_rom_patch.bin
endif

ifeq ($(CONFIG_MTK_HWIFI_BELLWETHER),y)
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/bellwether/rebb/bellwether_WACPU_RAM_CODE_release.bin $(1)/lib/firmware/bellwether_WACPU_RAM_CODE_release.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/bellwether/rebb/WIFI_RAM_CODE_bellwether.bin $(1)/lib/firmware/WIFI_RAM_CODE_bellwether.bin
#	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/bellwether/rebb/mtbellwether_patch_e1_hdr.bin $(1)/lib/firmware/mediatek/bellwether_rom_patch.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/bellwether/rebb/wf_rom.bin $(1)/lib/firmware/wf_rom.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/bellwether/rebb/wf_rom_sram.bin $(1)/lib/firmware/wf_rom_sram.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/bellwether/rebb/WIFI_RAM_CODE_bellwether_TESTMODE_MT7976.bin $(1)/lib/firmware/WIFI_RAM_CODE_bellwether_TESTMODE_MT7976.bin
ifeq ($(CONFIG_MTK_WIFI7_ADIE_MT7977),y)
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/bellwether/rebb/WIFI_RAM_CODE_bellwether_MT7977.bin $(1)/lib/firmware/WIFI_RAM_CODE_bellwether.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/bellwether/rebb/wf_rom_7977.bin $(1)/lib/firmware/wf_rom.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/bellwether/rebb/wf_rom_sram_7977.bin $(1)/lib/firmware/wf_rom_sram.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/bellwether/rebb/WIFI_RAM_CODE_bellwether_TESTMODE_MT7977.bin $(1)/lib/firmware/WIFI_RAM_CODE_bellwether_TESTMODE_MT7977.bin
endif
ifeq ($(CONFIG_MTK_WIFI7_DUAL_ADIE_MT7977),y)
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/bellwether/rebb/WIFI_RAM_CODE_bellwether_MT7977D.bin $(1)/lib/firmware/WIFI_RAM_CODE_bellwether.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/bellwether/rebb/wf_rom_7977D.bin $(1)/lib/firmware/wf_rom.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/bellwether/rebb/wf_rom_sram_7977D.bin $(1)/lib/firmware/wf_rom_sram.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/bellwether/rebb/WIFI_RAM_CODE_bellwether_TESTMODE_MT7977D.bin $(1)/lib/firmware/WIFI_RAM_CODE_bellwether_TESTMODE_MT7977.bin
endif
endif

ifeq ($(CONFIG_MTK_HWIFI_MT7990),y)
ifneq ($(CONFIG_MTK_HWIFI_FW_PATH_BE19000),)
	$(INSTALL_BIN) ./files/$$(CONFIG_MTK_HWIFI_FW_PATH_BE19000)/* $(1)/lib/firmware/
else ifneq ($(CONFIG_MTK_HWIFI_FW_PATH_BE14000),)
	$(INSTALL_BIN) ./files/$$(CONFIG_MTK_HWIFI_FW_PATH_BE14000)/* $(1)/lib/firmware/
endif
ifeq ($(CONFIG_MTK_WIFI7_CCN34_SPLIT_MAC_SUPPORT),y)
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/ccn34/WIFI_MT7990_WACPU_RAM_CODE_1_1.bin $(1)/lib/firmware/WIFI_MT7990_WACPU_RAM_CODE_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/ccn34/WIFI_RAM_CODE_MT7990_1_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7990_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/ccn34/WIFI_MT7990_PATCH_MCU_1_1_hdr.bin $(1)/lib/firmware/WIFI_MT7990_PATCH_MCU_1_1_hdr.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/WIFI_MT7990_PHY_RAM_CODE_1_1.bin $(1)/lib/firmware/WIFI_MT7990_PHY_RAM_CODE_1_1.bin
else
ifeq ($(CONFIG_MTK_WIFI7_2ADIE_TRIBAND),y)
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/2adie_triband/WIFI_MT7990_WACPU_RAM_CODE_1_1.bin $(1)/lib/firmware/WIFI_MT7990_WACPU_RAM_CODE_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/2adie_triband/WIFI_RAM_CODE_MT7990_1_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7990_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/2adie_triband/WIFI_MT7990_PATCH_MCU_1_1_hdr.bin $(1)/lib/firmware/WIFI_MT7990_PATCH_MCU_1_1_hdr.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/2adie_triband/WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/WIFI_MT7990_PHY_RAM_CODE_1_1.bin $(1)/lib/firmware/WIFI_MT7990_PHY_RAM_CODE_1_1.bin
else ifeq ($(CONFIG_MTK_WIFI7_ADIE_TYPE),"MT7977")
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/uni_e2p_7977/WIFI_MT7990_WACPU_RAM_CODE_1_1.bin $(1)/lib/firmware/WIFI_MT7990_WACPU_RAM_CODE_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/uni_e2p_7977/WIFI_RAM_CODE_MT7990_1_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7990_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/uni_e2p_7977/WIFI_MT7990_PATCH_MCU_1_1_hdr.bin $(1)/lib/firmware/WIFI_MT7990_PATCH_MCU_1_1_hdr.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/uni_e2p_7977/WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/WIFI_MT7990_PHY_RAM_CODE_1_1.bin $(1)/lib/firmware/WIFI_MT7990_PHY_RAM_CODE_1_1.bin
else ifeq ($(CONFIG_MTK_WIFI7_ADIE_TYPE),"MT7979")
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/pre8_7979/WIFI_MT7990_WACPU_RAM_CODE_1_1.bin $(1)/lib/firmware/WIFI_MT7990_WACPU_RAM_CODE_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/pre8_7979/WIFI_RAM_CODE_MT7990_1_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7990_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/pre8_7979/WIFI_MT7990_PATCH_MCU_1_1_hdr.bin $(1)/lib/firmware/WIFI_MT7990_PATCH_MCU_1_1_hdr.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/pre8_7979/WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/WIFI_MT7990_PHY_RAM_CODE_1_1.bin $(1)/lib/firmware/WIFI_MT7990_PHY_RAM_CODE_1_1.bin
else ifeq ($(CONFIG_MTK_WIFI7_ADIE_TYPE),"MT7777")
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/uni_e2p_7777/WIFI_MT7990_WACPU_RAM_CODE_1_1.bin $(1)/lib/firmware/WIFI_MT7990_WACPU_RAM_CODE_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/uni_e2p_7777/WIFI_RAM_CODE_MT7990_1_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7990_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/uni_e2p_7777/WIFI_MT7990_PATCH_MCU_1_1_hdr.bin $(1)/lib/firmware/WIFI_MT7990_PATCH_MCU_1_1_hdr.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/uni_e2p_7777/WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/WIFI_MT7990_PHY_RAM_CODE_1_1.bin $(1)/lib/firmware/WIFI_MT7990_PHY_RAM_CODE_1_1.bin
else
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/WIFI_MT7990_WACPU_RAM_CODE_1_1.bin $(1)/lib/firmware/WIFI_MT7990_WACPU_RAM_CODE_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/WIFI_RAM_CODE_MT7990_1_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7990_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/WIFI_MT7990_PATCH_MCU_1_1_hdr.bin $(1)/lib/firmware/WIFI_MT7990_PATCH_MCU_1_1_hdr.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7990/rebb/WIFI_MT7990_PHY_RAM_CODE_1_1.bin $(1)/lib/firmware/WIFI_MT7990_PHY_RAM_CODE_1_1.bin
endif
endif
endif

ifeq ($(CONFIG_MTK_HWIFI_MT7992),y)
ifneq ($(CONFIG_MTK_HWIFI_FW_PATH_BE7200),)
	$(INSTALL_BIN) ./files/$$(CONFIG_MTK_HWIFI_FW_PATH_BE7200)/* $(1)/lib/firmware/
else
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_WACPU_RAM_CODE_1_1.bin $(1)/lib/firmware/WIFI_MT7992_WACPU_RAM_CODE_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_PHY_RAM_CODE_1_1.bin $(1)/lib/firmware/WIFI_MT7992_PHY_RAM_CODE_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_PATCH_MCU_1_1_hdr.bin $(1)/lib/firmware/WIFI_MT7992_PATCH_MCU_1_1_hdr.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_RAM_CODE_MT7992_1_1_TESTMODE.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_1_1_TESTMODE.bin

ifeq ($(CONFIG_MTK_WIFI7_FW_LOG_TYPE),"idx_log")
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_RAM_CODE_MT7992_idx_1_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_1_1.bin
else
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_RAM_CODE_MT7992_1_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_1_1.bin
endif
endif

ifeq ($(CONFIG_MTK_WIFI7_FW_CASAN_SUPPORT),y)
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_RAM_CODE_MT7992_1_1_casan.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_WACPU_RAM_CODE_1_1_casan.bin $(1)/lib/firmware/WIFI_MT7992_WACPU_RAM_CODE_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_PHY_RAM_CODE_1_1_casan.bin $(1)/lib/firmware/WIFI_MT7992_PHY_RAM_CODE_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_PATCH_MCU_1_1_hdr_casan.bin $(1)/lib/firmware/WIFI_MT7992_PATCH_MCU_1_1_hdr.bin
endif

ifeq ($(CONFIG_MTK_WIFI7_SKU_TYPE),"BE5040")
ifneq ($(CONFIG_MTK_HWIFI_FW_PATH_BE5040),)
	$(INSTALL_BIN) ./files/$$(CONFIG_MTK_HWIFI_FW_PATH_BE5040)/* $(1)/lib/firmware/
else
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_WACPU_RAM_CODE_2_1.bin $(1)/lib/firmware/WIFI_MT7992_WACPU_RAM_CODE_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_PHY_RAM_CODE_2_1.bin $(1)/lib/firmware/WIFI_MT7992_PHY_RAM_CODE_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_PATCH_MCU_2_1_hdr.bin $(1)/lib/firmware/WIFI_MT7992_PATCH_MCU_1_1_hdr.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_RAM_CODE_MT7992_2_1_TESTMODE.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_1_1_TESTMODE.bin

ifeq ($(CONFIG_MTK_WIFI7_FW_LOG_TYPE),"idx_log")
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_RAM_CODE_MT7992_idx_2_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_1_1.bin
else
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_RAM_CODE_MT7992_2_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_1_1.bin
endif
endif

ifeq ($(CONFIG_MTK_WIFI7_FW_CASAN_SUPPORT),y)
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_RAM_CODE_MT7992_2_1_casan.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_WACPU_RAM_CODE_2_1_casan.bin $(1)/lib/firmware/WIFI_MT7992_WACPU_RAM_CODE_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_PHY_RAM_CODE_2_1_casan.bin $(1)/lib/firmware/WIFI_MT7992_PHY_RAM_CODE_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_PATCH_MCU_2_1_hdr_casan.bin $(1)/lib/firmware/WIFI_MT7992_PATCH_MCU_1_1_hdr.bin
endif

endif
ifeq ($(CONFIG_MTK_WIFI7_SKU_TYPE),"BE6500")
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_WACPU_RAM_CODE_3_1.bin $(1)/lib/firmware/WIFI_MT7992_WACPU_RAM_CODE_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_PHY_RAM_CODE_3_1.bin $(1)/lib/firmware/WIFI_MT7992_PHY_RAM_CODE_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_PATCH_MCU_3_1_hdr.bin $(1)/lib/firmware/WIFI_MT7992_PATCH_MCU_1_1_hdr.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_RAM_CODE_MT7992_3_1_TESTMODE.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_1_1_TESTMODE.bin

ifeq ($(CONFIG_MTK_WIFI7_FW_LOG_TYPE),"idx_log")
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_RAM_CODE_MT7992_idx_3_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_1_1.bin
else
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_RAM_CODE_MT7992_3_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_1_1.bin
endif

ifeq ($(CONFIG_MTK_WIFI7_FW_CASAN_SUPPORT),y)
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_RAM_CODE_MT7992_3_1_casan.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_WACPU_RAM_CODE_3_1_casan.bin $(1)/lib/firmware/WIFI_MT7992_WACPU_RAM_CODE_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_PHY_RAM_CODE_3_1_casan.bin $(1)/lib/firmware/WIFI_MT7992_PHY_RAM_CODE_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_PATCH_MCU_3_1_hdr_casan.bin $(1)/lib/firmware/WIFI_MT7992_PATCH_MCU_1_1_hdr.bin
endif

endif
ifeq ($(CONFIG_MTK_WIFI7_SKU_TYPE),"BE3600SDB")
ifeq ($(CONFIG_MTK_WIFI7_CCN34_SPLIT_MAC_SUPPORT),y)
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/ccn34/WIFI_RAM_CODE_MT7992_4_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/ccn34/WIFI_RAM_CODE_MT7992_4_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_4_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/ccn34/WIFI_RAM_CODE_MT7992_5_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_5_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/ccn34/WIFI_RAM_CODE_MT7992_6_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_6_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/ccn34/WIFI_MT7992_PATCH_MCU_4_1_hdr.bin $(1)/lib/firmware/WIFI_MT7992_PATCH_MCU_1_1_hdr.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/ccn34/WIFI_MT7992_PATCH_MCU_4_1_hdr.bin $(1)/lib/firmware/WIFI_MT7992_PATCH_MCU_4_1_hdr.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/ccn34/WIFI_MT7992_PATCH_MCU_5_1_hdr.bin $(1)/lib/firmware/WIFI_MT7992_PATCH_MCU_5_1_hdr.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/ccn34/WIFI_MT7992_PATCH_MCU_6_1_hdr.bin $(1)/lib/firmware/WIFI_MT7992_PATCH_MCU_6_1_hdr.bin
else
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_RAM_CODE_MT7992_4_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_RAM_CODE_MT7992_4_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_4_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_RAM_CODE_MT7992_5_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_5_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_RAM_CODE_MT7992_6_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_6_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_PATCH_MCU_4_1_hdr.bin $(1)/lib/firmware/WIFI_MT7992_PATCH_MCU_1_1_hdr.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_PATCH_MCU_4_1_hdr.bin $(1)/lib/firmware/WIFI_MT7992_PATCH_MCU_4_1_hdr.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_PATCH_MCU_5_1_hdr.bin $(1)/lib/firmware/WIFI_MT7992_PATCH_MCU_5_1_hdr.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_MT7992_PATCH_MCU_6_1_hdr.bin $(1)/lib/firmware/WIFI_MT7992_PATCH_MCU_6_1_hdr.bin
endif
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_RAM_CODE_MT7992_4_1_TESTMODE.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_1_1_TESTMODE.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_RAM_CODE_MT7992_4_1_TESTMODE.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_4_1_TESTMODE.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_RAM_CODE_MT7992_5_1_TESTMODE.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_5_1_TESTMODE.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7992/rebb/WIFI_RAM_CODE_MT7992_6_1_TESTMODE.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7992_6_1_TESTMODE.bin
endif
endif

ifeq ($(CONFIG_MTK_HWIFI_MT7993),y)
ifneq ($(CONFIG_MTK_HWIFI_FW_PATH_BE3600),)
	$(INSTALL_BIN) ./files/$$(CONFIG_MTK_HWIFI_FW_PATH_BE3600)/* $(1)/lib/firmware/
else
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7993/rebb/WIFI_MT7993_PATCH_MCU_1_1_hdr.bin $(1)/lib/firmware/WIFI_MT7993_PATCH_MCU_1_1_hdr.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7993/rebb/WIFI_RAM_CODE_MT7993_1_1.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7993_1_1.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7993/rebb/WIFI_RAM_CODE_MT7993_1_1_TESTMODE.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7993_1_1_TESTMODE.bin
endif
ifneq ($(wildcard $(PKG_BUILD_DIR)/bin/mt7993/rebb/WIFI_RAM_CODE_idxlog.bin),)
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7993/rebb/WIFI_RAM_CODE_idxlog.bin $(1)/lib/firmware/WIFI_RAM_CODE_idxlog.bin
endif
ifeq ($(CONFIG_MTK_WIFI7_FW_CASAN_SUPPORT),y)
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7993/rebb/WIFI_MT7993_PATCH_MCU_1_1_hdr_casan.bin $(1)/lib/firmware/WIFI_MT7993_PATCH_MCU_1_1_hdr.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7993/rebb/WIFI_RAM_CODE_MT7993_1_1_casan.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7993_1_1.bin
endif
ifeq ($(CONFIG_MTK_WIFI7_FIPS_140_3_SELF_TEST),y)
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/mt7993/rebb/WIFI_RAM_CODE_MT7993_1_1_fips.bin $(1)/lib/firmware/WIFI_RAM_CODE_MT7993_1_1.bin
endif
endif

ifeq ($(CONFIG_MTK_HWIFI_BLACKHAWK_A0),y)
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/blackhawk/rebb/WIFI_BLACKHAWK_A0_PATCH_MCU_hdr.bin $(1)/lib/firmware/WIFI_BLACKHAWK_A0_PATCH_MCU_hdr.bin
	$(INSTALL_BIN) $(PKG_BUILD_DIR)/bin/blackhawk/rebb/WIFI_RAM_CODE_BLACKHAWK_A0.bin $(1)/lib/firmware/WIFI_RAM_CODE_BLACKHAWK_A0.bin
endif

endef

$(eval $(call KernelPackage,mt_wifi7))
$(eval $(call KernelPackage,warp))

$(eval $(call KernelPackage,mt_osal))
$(eval $(call KernelPackage,mt_hwifi))
$(eval $(call KernelPackage,mtk_pci))
$(eval $(call KernelPackage,mtk_wed))
$(eval $(call KernelPackage,en_npu))
$(eval $(call KernelPackage,connac_if))
$(eval $(call KernelPackage,mt7915_))
$(eval $(call KernelPackage,mt7916_))
$(eval $(call KernelPackage,bellwether))
$(eval $(call KernelPackage,mt7990))
$(eval $(call KernelPackage,mt7990_dbg))
$(eval $(call KernelPackage,mt7991))
$(eval $(call KernelPackage,mt7992))
$(eval $(call KernelPackage,mt7992_dbg))
$(eval $(call KernelPackage,mt799a))
$(eval $(call KernelPackage,mt7993))
$(eval $(call KernelPackage,mt7993_dbg))
$(eval $(call KernelPackage,mt799b))
$(eval $(call KernelPackage,blackhawk_a0))
$(eval $(call KernelPackage,blackhawk_a0_dbg))
$(eval $(call KernelPackage,blackhawk_a0_pcie1))
