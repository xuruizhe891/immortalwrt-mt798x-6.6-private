# warp 目录工作准则

> 本文件只放"进场时不带上就会系统性走错"的内容。通用方法论在 0802 文档保管仓(`/mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353`)的 `docs/SYSTEM.md` 与 `docs/01-rules.md`。0802 是另一个 git 仓库，本仓(798x)根目录下没有 `docs/`，不要在本仓找这两个文件。

## 1. 本目录已退出包扫描

1.1 本目录的 `Makefile` 是一份说明壳文件（内容不含 `include/scan.mk` 第 72 行定义的扫描模式、也不含第 77 行那条 grep 管线的命中串），原文全文保存在同目录 `Makefile.disabled`。**本目录不在包扫描的 FILELIST 里**，不定义任何 OpenWrt 包。

**订正说明（2026-11-19）**: 原写"`include/scan.mk` 第 77 行 grep 模式"——实测 `GREP_STRING=(Build/DefaultTargets|BuildPackage|KernelPackage)` **定义在第 72 行**，第 77 行是使用它的那条 `find … -name Makefile | xargs grep -aHE 'call $(GREP_STRING)'`。模式的定义行与使用行是两个位置，引用时写清是哪一行。

1.2 warp 驱动按用户决定统一由 `../mt_wifi7/` 包编译, 源码用 `../mt_wifi7/src/warp_driver/warp/` 这一份, 不用本目录 `src/` 那份旧基线. `mt_wifi7/Makefile` 的 `Build/Compile` 有**第三条** `M=` 指向该子目录(`mt_wifi7/Makefile:1021`; 前两条依次是 `wifi_osal` `:1005`、`mt_wifi_ap` `:1012`, 第四条是 `wlan_hwifi` `:1029`), `KernelPackage/warp` 定义(`FILES`、`AUTOLOAD`、`DEPENDS`)也迁在 `mt_wifi7/Makefile` 里, Kconfig 条目在 `../mt_wifi7/config.warp.in`.

**订正说明（2026-11-19）**: 原写"第四条 `M=`"——实测四条 `M=` 的顺序是 `wifi_osal`（`:1005`）、`mt_wifi_ap`（`:1012`）、`warp_driver/warp`（`:1021`）、`wlan_hwifi`（`:1029`）。**`warp_driver/warp` 是第三条，第四条是 `wlan_hwifi`。** 这个序号错会让人以为 warp 编译在 wlan_hwifi 之后，与实际依赖方向相反。

判错: 在本目录 `src/` 里改代码然后期待产物变化。改这里不影响任何产物，只会让两份副本分叉、破坏"用 `diff -rq` 复核同步"这个唯一凭据。

## 2. 包名与配置键不变

2.1 包名保持 `warp`（`mt_wifi7/Makefile` 里的定义仍叫 `KernelPackage/warp`），因此 `.config` 的 `CONFIG_PACKAGE_kmod-warp=y` 与 `config.warp.in` 首行 `PACKAGE_kmod-warp` 都不需要改，三份 `.config` 零改动。

「三份」指 `.config` 与 `configs/tl-7dr7230-v2.config`、`configs/tl-7dr7230-v2-diag.config`（版本号注入的那三处，见 `configs/AGENTS.md` 2.2）。判据用命令现取，不要凭本文件的数：`grep -n 'CONFIG_PACKAGE_kmod-warp' .config configs/*.config`。

2.2 八项 `WARP_*` 与 `TARGET_mediatek` 由 `mt_wifi7/Makefile` 的 `WARP_PKG_KCONFIG` 单独展开（读顶层键，不带 `MTK_WIFI7_` 前缀），**不进那 277 项的 `PKG_KCONFIG`**。混用会让这八项全部读空（展开式读的是 `$(CONFIG_MTK_WIFI7_$c)`，而这八项在 `.config` 里是 `CONFIG_WARP_VERSION` 这类顶层键）。

## 3. 符号依赖方向

3.1 `warp` 的导出被 `wlan_hwifi` 的 `mtk_wed.ko` 引用（**22 个符号**，口径：`nm -u mtk_wed.ko` 的 40 条未定义符号与 `warp_driver/warp/Module.symvers` 的 38 条导出取交集），因此它在 `Build/Compile` 里排在 `wlan_hwifi` 之前。`warp` 自身只引用内核侧符号，**不引用前两条（`wifi_osal` 与 `mt_wifi_ap`）的导出**（`mtk_warp.ko` 的 `nm -u` 110 条未定义符号与这两份 `Module.symvers` 交集为 0；第四条 `wlan_hwifi` 在它之后编译，物理上不可引用，不必列入这一条）。

**订正说明（2026-11-19）**: 原写"25 个函数"——实测交集 22 个。三处写法各不相同：本文件原写 25、`mt_wifi7/Makefile:971` 的注释也写 25、而 `git show c3ab9c23d6` 的提交信息写"10 个 warp_* 符号 undefined"。**三个数字互不相同，只有 22 是当次实测值。** 复跑方法：脚本 `tmp/py/1119/1119-70-全树ko对warp导出引用核对.py`（在 0802 仓）。

3.2 命令行赋值的 `KBUILD_EXTRA_SYMBOLS` 会覆盖 `M=` 目录内 Makefile 的 `+=`，不是叠加。因此传给 Kbuild 的必须是完整清单。

3.3 历史教训: warp 迁入时沿用"前三条不引用 warp"的错误断言，导致 `mtk_wed.ko` 报一批 `warp_*` 符号 undefined（ECR-v10-063 修复）。改依赖关系后必须按 `.o.cmd` 与 `Module.symvers` 重新取证，不沿用任何既有断言。

**订正说明（2026-11-19）**: 原写"25 个符号 undefined"，与 3.1 的订正同源。`git show c3ab9c23d6` 的提交信息原文写"10 个"；实测当前交集是 22。**当时报了多少个取决于当时的提交状态，现在无法复现；能确认的只有"当时报了一批、修复后当前是 22"。不要把 25 当历史事实写。**

## 4. 恢复为独立包的步骤（若将来需要）

见 `Makefile` 头部注释的四步：把 `Makefile.disabled` 改名回 `Makefile`；删 `mt_wifi7/Makefile` 里的 `KernelPackage/warp` 定义、config 段、**第三条** `M=` 与 `WARP_PKG_KCONFIG` 清单、eval 行里的 warp 一项；`mt_wifi7/src/warp_driver/warp/Makefile` **第 11 行**的 `ccflags-y` 里 `-I$(src)` 改回原形；确认 `.config` 的 `CONFIG_PACKAGE_kmod-warp` 与八项 `CONFIG_WARP_*` 仍有效。

**订正说明（2026-11-19）**: 原写"第 1 行"——实测该文件第 1 至 10 行是 ECR-v10-058 的注释块（第 2 行引用了原第 1 行的内容），**实际 `ccflags-y` 在第 11 行**。同理原写"第四条 `M=`"应为"第三条"（见 1.2 的订正）。

## 5. 观测面

5.0 判"本目录有没有参与编译"与"warp 的 ko 从哪来"是两个问题，证据不同。

- **本目录不参与编译**：`tmp/info/.files-packageinfo-<后缀>` 里看不到 `warp`（该清单存相对于 `package/` 的路径；2026-11-19 实测 `grep -n 'drivers/mt' tmp/info/.files-packageinfo-3023558` 只有 `217:mtk/drivers/mt_wifi7` 一行）；构建树里也没有独立的 `warp` 包目录（当次实测 `build_dir/.../linux-mediatek_filogic_a73/` 下无 `warp/`）。
- **warp 的 ko 由 `mt_wifi7` 包产出**：`build_dir/.../mt_wifi7/warp_driver/warp/` 是该 `M=` 的构建目录；安装侧见 `mt_wifi7/ipkg-aarch64_cortex-a53/kmod-warp/`（当次实测存在）。判据不是「源码在哪」，是「哪个包的 `M=` 指向它、哪个包的 ipkg 装了它」。

## 6. 交付要求

6.1 "warp 已编入"必须附 `mtk_warp.ko` 的 mtime、`mt_wifi7.symvers` 里 warp 导出的行数、以及 `mtk_wed.ko` 的 `nm -u` 里不再出现 warp 符号。

6.2 任何"两份副本已同步"的声明必须附 `diff -rq` 或 `sha256sum` 的当次输出。

6.3 结论要写清触发面：这个行为或缺陷在什么条件下触发，当前 `.config` 与当前构建是否触发。
