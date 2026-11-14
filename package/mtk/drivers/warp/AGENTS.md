# warp 目录工作准则

> 本文件只放"进场时不带上就会系统性走错"的内容。通用方法论见 0802 文档保管仓的 `docs/SYSTEM.md` 与 `docs/01-rules.md`。本仓(798x)根目录下没有 `docs/`。

## 1. 本目录已退出包扫描

1.1 本目录的 `Makefile` 是一份说明壳文件（内容不含 `include/scan.mk` 第 77 行 grep 模式的命中串），原文全文保存在同目录 `Makefile.disabled`。**本目录不在包扫描的 FILELIST 里**，不定义任何 OpenWrt 包。

1.2 warp 驱动按用户决定统一由 `../mt_wifi7/` 包编译，源码用 `../mt_wifi7/src/warp_driver/warp/` 这一份（与 20250613 独立包零差异），不用本目录 `src/` 那份旧基线。`mt_wifi7/Makefile` 的 `Build/Compile` 有第四条 `M=` 指向该子目录，`KernelPackage/warp` 定义（`FILES`、`AUTOLOAD`、`DEPENDS`）也迁在 `mt_wifi7/Makefile` 里，Kconfig 条目在 `../mt_wifi7/config.warp.in`。

判错: 在本目录 `src/` 里改代码然后期待产物变化。改这里不影响任何产物，只会让两份副本分叉、破坏"用 `diff -rq` 复核同步"这个唯一凭据。

## 2. 包名与配置键不变

2.1 包名保持 `warp`（`mt_wifi7/Makefile` 里的定义仍叫 `KernelPackage/warp`），因此 `.config` 的 `CONFIG_PACKAGE_kmod-warp=y` 与 `config.warp.in` 首行 `PACKAGE_kmod-warp` 都不需要改，三份 `.config` 零改动。

2.2 八项 `WARP_*` 与 `TARGET_mediatek` 由 `mt_wifi7/Makefile` 的 `WARP_PKG_KCONFIG` 单独展开（读顶层键，不带 `MTK_WIFI7_` 前缀），**不进那 277 项的 `PKG_KCONFIG`**。混用会让这八项全部读空（展开式读的是 `$(CONFIG_MTK_WIFI7_$c)`，而这八项在 `.config` 里是 `CONFIG_WARP_VERSION` 这类顶层键）。

## 3. 符号依赖方向

3.1 `warp` 的导出被 `wlan_hwifi` 的 `mtk_wed.ko` 引用（25 个函数，2026-11-14 modpost 实测），因此它在 `Build/Compile` 里排在 `wlan_hwifi` 之前。`warp` 自身只引用内核侧符号，不引用前三条 `M=` 的导出。

3.2 命令行赋值的 `KBUILD_EXTRA_SYMBOLS` 会覆盖 `M=` 目录内 Makefile 的 `+=`，不是叠加。因此传给 Kbuild 的必须是完整清单。

3.3 历史教训: warp 迁入时沿用"前三条不引用 warp"的错误断言，导致 `mtk_wed.ko` 报 25 个符号 undefined（ECR-v10-063 修复）。改依赖关系后必须按 `.o.cmd` 与 `Module.symvers` 重新取证，不沿用任何既有断言。

## 4. 恢复为独立包的步骤（若将来需要）

见 `Makefile` 头部注释的四步：把 `Makefile.disabled` 改名回 `Makefile`；删 `mt_wifi7/Makefile` 里的 `KernelPackage/warp` 定义、config 段、第四条 `M=` 与 `WARP_PKG_KCONFIG` 清单、eval 行里的 warp 一项；`mt_wifi7/src/warp_driver/warp/Makefile` 第 1 行的 `-I$(src)` 改回原形；确认 `.config` 的 `CONFIG_PACKAGE_kmod-warp` 与八项 `CONFIG_WARP_*` 仍有效。

## 5. 交付要求

5.1 "warp 已编入"必须附 `mtk_warp.ko` 的 mtime、`mt_wifi7.symvers` 里 warp 导出的行数、以及 `mtk_wed.ko` 的 `nm -u` 里不再出现 warp 符号。
