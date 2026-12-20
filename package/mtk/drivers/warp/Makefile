# ECR 变更索引:
# - ECR-v11-054: 本目录退出包扫描, warp 驱动统一由 ../mt_wifi7/ 包编译
# - ECR-v11-120: 修正 warp 源基线与扫描模式/ccflags-y 位置说明
# ------------------------------------------------------------------------------
# 本目录已退出包扫描, 不再定义任何 OpenWrt 包 (ECR-v11-054).
# ------------------------------------------------------------------------------
#
# 退出理由: warp 驱动按用户决定统一由 ../mt_wifi7/ 包编译 ——
# ECR-v11-120: 修正 warp 源基线表述.
#   源码用 ../mt_wifi7/src/warp_driver/warp/ 这份(以 20250613 独立 warp 包为基线,
#   本地修复见各 ECR), 不再用本目录 src/ 那份旧基线。
#   mt_wifi7/Makefile 的 Build/Compile 已有指向该子目录的 M= 行,
#   KernelPackage/warp 定义(FILES、AUTOLOAD、DEPENDS)也已迁入 mt_wifi7/Makefile,
#   Kconfig 条目在 ../mt_wifi7/config.warp.in(内容与本目录 config.in 逐字相同)。
#
# 包名保持 warp: mt_wifi7/Makefile 里的定义仍叫 KernelPackage/warp,
#   所以 .config 的 CONFIG_PACKAGE_kmod-warp=y 与 config.in 首行
#   PACKAGE_kmod-warp 都不需要改。
#
# 桥接: 八项 WARP_* 与 TARGET_mediatek 由 mt_wifi7/Makefile 的 WARP_PKG_KCONFIG
#   单独展开(读顶层键, 不带 MTK_WIFI7_ 前缀), 不进 PKG_KCONFIG。
#
# 原 Makefile 全文原样保存在同目录的 Makefile.disabled(与 git 历史中的原文逐字一致),
#   供对照与追溯。
#
# ECR-v11-120: 修正扫描模式说明.
# 本文件不含 include/scan.mk 扫描使用行的命中串
#   (使用行为 `grep -aHE 'call $(GREP_STRING)'`; GREP_STRING 定义模式为 Build/DefaultTargets、BuildPackage、KernelPackage 三者之一; 定义位置以 `grep -n 'GREP_STRING' include/scan.mk` 现取)。
#   判定不理会行首 '#', 所以处置方式是让本文件内容不含该串, 而不是注释掉某几行。
#
# 不要在本文件里重新加入包定义: 那样与 ../mt_wifi7/Makefile 的同名定义冲突,
#   包索引里会出现 warp 包的两个来源。
#
# 恢复方式(若将来要把本目录重新变成独立包):
#   一, 把 Makefile.disabled 改名回 Makefile;
#   二, 删除 ../mt_wifi7/Makefile 里的 KernelPackage/warp 定义、config 段、
#       指向 warp_driver/warp 的 M= 行与 WARP_PKG_KCONFIG 清单, eval 行里的 warp 一项;
# ECR-v11-120: 修正 ccflags-y 位置说明.
#   三, ../mt_wifi7/src/warp_driver/warp/Makefile 的 ccflags-y 行里 -I$(src) 改回原形
#       (否则 -I$(src) 仍指向 mt_wifi7 内的源码副本, 与独立包布局不匹配);
#   四, 确认 .config 的 CONFIG_PACKAGE_kmod-warp 与八项 CONFIG_WARP_* 仍有效。
# ------------------------------------------------------------------------------
