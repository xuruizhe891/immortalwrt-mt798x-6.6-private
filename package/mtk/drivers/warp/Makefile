# ------------------------------------------------------------------------------
# 本目录已退出包扫描, 不再定义任何 OpenWrt 包 (ECR-v10-057, 2026-11-14).
# ------------------------------------------------------------------------------
#
# 退出理由: warp 驱动按用户决定统一由 ../mt_wifi7/ 包编译 ——
#   源码用 ../mt_wifi7/src/warp_driver/warp/ 这份(与 250613 主包内嵌副本零差异),
#   不再用本目录 src/ 那份旧基线(与 250613 独立 warp 包差 8 个文件)。
#   mt_wifi7/Makefile 的 Build/Compile 已加第四条 M= 指向该子目录,
#   KernelPackage/warp 定义(FILES、AUTOLOAD、DEPENDS)也已迁入 mt_wifi7/Makefile,
#   Kconfig 条目在 ../mt_wifi7/config.warp.in(内容与本目录 config.in 逐字相同)。
#
# 包名保持 warp: mt_wifi7/Makefile 里的定义仍叫 KernelPackage/warp,
#   所以 .config 的 CONFIG_PACKAGE_kmod-warp=y 与 config.in 首行
#   PACKAGE_kmod-warp 都不需要改, 三份 .config 零改动。
#
# 桥接: 八项 WARP_* 与 TARGET_mediatek 由 mt_wifi7/Makefile 的 WARP_PKG_KCONFIG
#   单独展开(读顶层键, 不带 MTK_WIFI7_ 前缀), 不进那 277 项的 PKG_KCONFIG。
#
# 原 Makefile 全文原样保存在同目录的 Makefile.disabled(与 git 历史逐字 diff 为零),
#   供对照与追溯。
#
# 本文件不含 include/scan.mk 第 77 行 grep 模式的命中串
#   (模式为 call 后紧跟 Build/DefaultTargets、BuildPackage、KernelPackage 三者之一)。
#   判定不理会行首 '#', 所以处置方式是让本文件内容不含该串, 而不是注释掉某几行。
#
# 不要在本文件里重新加入包定义: 那样与 ../mt_wifi7/Makefile 的同名定义冲突,
#   包索引里会出现 warp 包的两个来源。
#
# 恢复方式(若将来要把本目录重新变成独立包):
#   一, 把 Makefile.disabled 改名回 Makefile;
#   二, 删除 ../mt_wifi7/Makefile 里的 KernelPackage/warp 定义、config 段、
#       第四条 M= 与 WARP_PKG_KCONFIG 清单, eval 行里的 warp 一项;
#   三, ../mt_wifi7/src/warp_driver/warp/Makefile 第 1 行改回原形
#       (否则 -I$(src) 仍指向 mt_wifi7 内的源码副本, 与独立包布局不匹配);
#   四, 确认 .config 的 CONFIG_PACKAGE_kmod-warp 与八项 CONFIG_WARP_* 仍有效。
# ------------------------------------------------------------------------------
