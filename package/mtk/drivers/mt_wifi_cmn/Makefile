# ------------------------------------------------------------------------------
# 本目录已退出包扫描, 不再定义任何 OpenWrt 包 (ECR-v11-054).
# ------------------------------------------------------------------------------
#
# 退出理由: 20250613 引入的 wifi_osal 树是新的 OS 抽象层, 它已在
#   ../mt_wifi7/src/wifi_osal/ 里编译成 mt_wifi_osal.ko 并导出符号
#   (与本包曾提供的导出重名的清单按双方 Module.symvers 现取; 无消费者的另按 2.4 判)。
#   mt_wifi 与 wlan_hwifi 对这批符号的引用由 mt_wifi_osal.ko 提供, 不再需要第三个提供者。
#
# 该包与 wifi_osal 的导出符号全部同名, 两个 ko 同时在位会造成重复导出。
# 正确处置是让旧包退出, 而不是削减新层的导出面 —— 提交 a81b3c9d15 曾做反方向的裁剪,
#   已用 git revert 撤销。
#
# 迁移项(已做, 见 ../mt_wifi7/Makefile 与 configs 的 .config):
#   一, DEPENDS 的 +kmod-mt_wifi_cmn 改为 +kmod-mt_osal;
#   二, NOSTDINC_FLAGS 的 -DMT_WIFI_COMMON_SUPPORT 改为无条件(不再依赖本包被选中);
#   三, .config 与 configs 的 CONFIG_PACKAGE_kmod-mt_wifi_cmn 置 not set。
#
# 原 Makefile 全文原样保存在同目录的 Makefile.disabled, 供对照与追溯。
#
# 本文件不含任何会被 include/scan.mk 第 77 行 grep 命中的字样. 那一行的模式是
#   三个 eval 入口名(Build/DefaultTargets、BuildPackage、KernelPackage)
# 它不理会行首 '#'; 把 eval 行注释掉仍会被命中, 所以处置方式是让本文件
# 内容不含该串, 而不是注释掉某几行。
#
# 不要在本文件里重新加入包定义, 也不要改名回 Makefile: 那样会与
#   ../mt_wifi7/Makefile 里的同名依赖关系冲突, 且包索引里会出现同名包的两个来源。
#
# 恢复方式(若将来需要把本目录重新变成独立包):
#   一, 把 Makefile.disabled 改名回 Makefile;
#   二, 把 ../mt_wifi7/Makefile 的 DEPENDS 改回 +kmod-mt_wifi_cmn;
#   三, 把 NOSTDINC_FLAGS 的 -DMT_WIFI_COMMON_SUPPORT 改回按 CONFIG_PACKAGE_kmod-mt_wifi_cmn 条件追加;
#   四, .config 的 CONFIG_PACKAGE_kmod-mt_wifi_cmn 改回 y;
#   五, 从 ../mt_wifi7/src/wifi_osal/ 里删掉与本包重名的导出
#       (重名清单按双方 Module.symvers 现取; 否则两个 ko 重复导出, 后加载者被内核拒绝)。
# ------------------------------------------------------------------------------
