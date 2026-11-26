# ------------------------------------------------------------------------------
# 本目录已退出包扫描, 不再定义任何 OpenWrt 包.
# 变更编号: ECR-v11-054 (本目录退出包扫描, 编译职责迁入 ../mt_wifi7)
# ------------------------------------------------------------------------------
#
# 这里原本是本目录的包 Makefile, 定义下列 KernelPackage:
#   mt_hwifi  mtk_pci  mtk_wed  en_npu  connac_if
#   mt7915_   mt7916_  bellwether  mt7990  mt7990_dbg  mt7991
#   mt7992    mt7992_dbg  mt799a  mt7993  mt7993_dbg  mt799b
#   blackhawk_a0  blackhawk_a0_dbg  blackhawk_a0_pcie1
#
# 这些定义, 连同它们的 install 段与编译宏清单, 已整段迁入
#   ../mt_wifi7/Makefile
# 并编进同一个 OpenWrt 包的同一个 Build/Compile.
#
# 迁移的机制理由: 上游形态是一棵源码树两个 Kbuild 入口
#   (mt_wifi_ap 与 wlan_hwifi), 由 mt_wifi7 与 mt_hwifi 两个包共用同一个
#   PKG_BUILD_DIR 共同编译. 本仓库把上游 tarball 展开成 src/ 之后 PKG_SOURCE 为空,
#   两个包的 PKG_BUILD_DIR 因 WIFI_DRIVER_NAME 取值不同而分裂成两个目录, 共用机制
#   失效, 磁盘上出现两棵内容相同的树, 跨目录符号依赖随之出现. 合并成一个包即恢复
#   上游形态. 详见 ../mt_wifi7/AGENTS.md 与本目录 AGENTS.md.
#
# 原 Makefile 全文原样保存在同目录的 Makefile.disabled, 供对照与追溯.
#
# 本文件不含任何会被 include/scan.mk 第 77 行 grep 命中的字样. 那行的模式是
#   call (Build/DefaultTargets|BuildPackage|KernelPackage)
# 它不理会行首 '#'; 把那一行 eval 注释掉仍会被命中, 所以处置方式是让本文件
# 内容不含该串, 而不是注释掉某几行.
#
# 不要在本文件里重新加入包定义, 也不要改名回 Makefile: 那样会与
# ../mt_wifi7/Makefile 里的同名定义冲突, 而冲突形态不会在编译期报错, 只会在
# 包索引里表现为同名包有两个来源, 两者的 FILES 指向不同构建目录.
#
# 本目录的 src/ 与 config.in 保留原样作为对照副本, 不要改动:
#   src/ 是迁移后核对两侧是否同步的对照副本(是否同步用 diff -rq 现取, 各子树
#   分别判, 见本目录 AGENTS.md 1.3); config.in 的内容已并入 ../mt_wifi7/config.in.
#
# 恢复方式(若将来需要把本目录重新变成独立包):
#   一, 把 Makefile.disabled 改名回 Makefile;
#   二, 删掉 ../mt_wifi7/Makefile 里迁入的 KernelPackage 定义, install 段与宏清单;
#   三, 把 ../mt_wifi7/config.in 里迁入的整段删回本目录 config.in;
#   四, 确认 mt_hwifi/Makefile 的 WIFI_DRIVER_NAME 与 PKG_BUILD_DIR 取值,
#       使其与 mt_wifi7 的构建目录关系符合预期.
# ------------------------------------------------------------------------------
