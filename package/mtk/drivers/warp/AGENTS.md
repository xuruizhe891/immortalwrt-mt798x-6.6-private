# warp 目录工作准则

> 本文件只放"进场时不带上就会系统性走错"的内容。通用方法论在 0802 文档保管仓(`/mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353`)的 `docs/SYSTEM.md` 与 `docs/01-rules.md`。0802 是另一个 git 仓库，本仓(798x)根目录下没有 `docs/`，不要在本仓找这两个文件。

**文档时效义务**：本文件及其中引用的文档，若与当次代码、构建产物或实机读数不符，即属过期。发现过期时，先向使用者说明过期处与当次证据，再重新阅读对应代码与产物，更新本文件及相关文档。修改后不提交，但必须修正；不得以「历史记录」「上次已验证」为由保留过期内容。

## 1. 本目录已退出包扫描

1.1 本目录的 `Makefile` 是一份说明壳文件（内容不含 `include/scan.mk` 定义行的扫描模式 `GREP_STRING=(Build/DefaultTargets|BuildPackage|KernelPackage)`，也不含使用行那条 `find … -name Makefile | xargs grep -aHE 'call $(GREP_STRING)'` 管线的命中串），原文全文保存在同目录 `Makefile.disabled`。**本目录不在包扫描的 FILELIST 里**，不定义任何 OpenWrt 包。引用该模式时写清是定义行还是使用行，两者不是同一位置；行号以当次 `grep -n 'GREP_STRING' include/scan.mk` 现取。

1.2 warp 驱动统一由 `../mt_wifi7/` 包编译，源码用 `../mt_wifi7/src/warp_driver/warp/` 这一份，不用本目录 `src/` 那份旧基线。`mt_wifi7/Makefile` 的 `Build/Compile` 有指向该子目录的 `M=` 行（四条 `M=` 的顺序是 `wifi_osal`、`mt_wifi_ap`、`warp`、`wlan_hwifi`；行号现取 `grep -n 'M=' mt_wifi7/Makefile`）。`KernelPackage/warp` 定义（`FILES`、`AUTOLOAD`、`DEPENDS`）也迁在 `mt_wifi7/Makefile` 里，Kconfig 条目在 `../mt_wifi7/config.warp.in`。
这个顺序决定编译先后：`warp` 在 `wlan_hwifi` **之前**编译，因为 `wlan_hwifi` 的 `mtk_wed.ko` 引用 warp 的导出。把次序写反会让人以为依赖方向相反。

判错: 在本目录 `src/` 里改代码然后期待产物变化。改这里不影响任何产物，只会让两份副本分叉、破坏"用 `diff -rq` 复核同步"这个唯一凭据。

## 2. 包名与配置键不变

2.1 包名保持 `warp`（`mt_wifi7/Makefile` 里的定义仍叫 `KernelPackage/warp`），因此 `.config` 的 `CONFIG_PACKAGE_kmod-warp=y` 与 `config.warp.in` 首行 `PACKAGE_kmod-warp` 都不需要改。

「不需要改的 `.config`」指 `.config` 与 `configs/tl-7dr7230-v2.config`、`configs/tl-7dr7230-v2-diag.config`（版本号注入的那几处，见 `configs/AGENTS.md` 2.2）。判据用命令现取，不要凭本文件的数：`grep -n 'CONFIG_PACKAGE_kmod-warp' .config configs/*.config`。

2.2 `WARP_*` 各键与 `TARGET_mediatek` 由 `mt_wifi7/Makefile` 的 `WARP_PKG_KCONFIG` 单独展开（读顶层键，不带 `MTK_WIFI7_` 前缀），**不进 `PKG_KCONFIG`**。混用会让这些键全部读空（展开式读的是 `$(CONFIG_MTK_WIFI7_$c)`，而这几项在 `.config` 里是 `CONFIG_WARP_VERSION` 这类顶层键）。

## 3. 符号依赖方向

3.1 `warp` 的导出被 `wlan_hwifi` 的 `mtk_wed.ko` 引用（数目现取，口径：`nm -u mtk_wed.ko` 的未定义符号与 `warp_driver/warp/Module.symvers` 的导出取交集），因此它在 `Build/Compile` 里排在 `wlan_hwifi` 之前。`warp` 自身只引用内核侧符号，**不引用前两条（`wifi_osal` 与 `mt_wifi_ap`）的导出**（`mtk_warp.ko` 的 `nm -u` 与这两份 `Module.symvers` 交集为空；第四条 `wlan_hwifi` 在它之后编译，物理上不可引用，不必列入这一条）。
复跑方法：取 `nm -u` 与 `Module.symvers` 两份全量后做集合交集，不要凭历史数字。仓内曾有三种互不相同的写法（本文件、`mt_wifi7/Makefile` 的注释、某次提交信息各一种），只有实测交集可信。

3.2 命令行赋值的 `KBUILD_EXTRA_SYMBOLS` 会覆盖 `M=` 目录内 Makefile 的 `+=`，不是叠加。因此传给 Kbuild 的必须是完整清单。

3.3 历史教训: warp 迁入时沿用「前三条不引用 warp」的错误断言，导致 `mtk_wed.ko` 报一批 `warp_*` 符号 undefined（该内容由 `ECR-v11-054` 一并带入）。改依赖关系后必须按 `.o.cmd` 与 `Module.symvers` 重新取证，不沿用任何既有断言。符号数取决于当时的提交状态，不可复现；可确认的是「当时报了一批、修复后不再出现」。

## 4. 恢复为独立包的步骤（若将来需要）

见 `Makefile` 头部注释的四步：把 `Makefile.disabled` 改名回 `Makefile`；删 `mt_wifi7/Makefile` 里的 `KernelPackage/warp` 定义、config 段、指向 warp_driver/warp 的 `M=` 行与 `WARP_PKG_KCONFIG` 清单、eval 行里的 warp 一项；`mt_wifi7/src/warp_driver/warp/Makefile` 的 `ccflags-y` 行里 `-I$(src)` 改回原形（该文件头部是 `ECR-v11-052` 的注释块，`ccflags-y` 的位置用 `grep -n ccflags-y` 现取）；确认 `.config` 的 `CONFIG_PACKAGE_kmod-warp` 与 `CONFIG_WARP_*` 各项仍有效。

## 5. 观测面

5.0 判"本目录有没有参与编译"与"warp 的 ko 从哪来"是两个问题，证据不同。

- **本目录不参与编译**：`tmp/info/.files-packageinfo-<后缀>` 里看不到 `warp`（该清单存相对于 `package/` 的路径；判据用 `grep -n 'drivers/mt' tmp/info/.files-packageinfo-*` 现取，只应看到 `mtk/drivers/mt_wifi7`）；构建树里也没有独立的 `warp` 包目录（`build_dir/.../linux-mediatek_filogic_a73/` 下无 `warp/`）。
- **warp 的 ko 由 `mt_wifi7` 包产出**：`build_dir/.../mt_wifi7/warp_driver/warp/` 是该 `M=` 的构建目录；安装侧见 `mt_wifi7/ipkg-aarch64_cortex-a53/kmod-warp/`。判据不是「源码在哪」，是「哪个包的 `M=` 指向它、哪个包的 ipkg 装了它」。

## 6. 交付要求

6.1 "warp 已编入"必须附 `mtk_warp.ko` 的 mtime、`mt_wifi7.symvers` 里 warp 导出的行数、以及 `mtk_wed.ko` 的 `nm -u` 里不再出现 warp 符号。

6.2 任何"两份副本已同步"的声明必须附 `diff -rq` 或 `sha256sum` 的当次输出。

6.3 结论要写清触发面：这个行为或缺陷在什么条件下触发，当前 `.config` 与当前构建是否触发。
