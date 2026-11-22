include $(TOPDIR)/rules.mk

# ECR-v11-045: 补 +luci-base 依赖（旧号 ECR-v10.0-017）
LUCI_TITLE:=LuCI support for Easy QoS
LUCI_DEPENDS:=+luci-base +wget-ssl +tc +kmod-sched-core +kmod-ifb +ebtables-legacy-utils +ebtables-legacy  @!PACKAGE_luci-app-eqos

PKG_MAINTAINER:=Jianhui Zhao <jianhuizhao329@gmail.com>
PKG_NAME:=luci-app-eqos-mtk

include $(TOPDIR)/feeds/luci/luci.mk

# call BuildPackage - OpenWrt buildroot signature
