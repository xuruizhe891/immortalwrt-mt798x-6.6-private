# configs 构建配置模板目录工作准则

> 本文件只放"进场时不带上就会系统性走错"的内容. 通用方法论在 0802 文档保管仓(`/mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353`)的 `docs/SYSTEM.md` 与 `docs/01-rules.md`. 0802 是另一个 git 仓库, 本仓(798x)根目录下没有 `docs/`, 不要在本仓找这两个文件.
> 本文件不写行数与开关数量等随基线变化的数值, 需要时现取.

## 1. 本目录是什么

1.1 本目录存放 TL-7DR7230 v2 设备的构建配置模板, 提交进 git. 两个文件按用途区分: `tl-7dr7230-v2.config` 是正式固件的配置模板, `tl-7dr7230-v2-diag.config` 是诊断固件的配置模板. 两者的开关差异面用 `diff` 现取, 不在本文件罗列.

1.2 模板不是直接使用的配置. 构建流程有四步, 顺序不能换: 把 `configs/tl-7dr7230-v2.config` 复制为仓库根的 `.config` → 执行 `diy-part2.sh`(把版本号注入四处、补两个版本开关) → 执行 `make defconfig` 让 Kconfig 体系按当前环境补全与修剪 → 进入编译. CI(`Openwrt-action` 仓的 `openwrt-builder.yml`)与本地流程一致.

四步的依据(2026-11-19 当次实测): workflow 第 172 行 `cp openwrt/$CONFIG_FILE openwrt/.config`、第 175 行 `$GITHUB_WORKSPACE/$DIY_P2_SH`、第 181 行 `make defconfig`; `diy-part2.sh` 全文 64 行, 第 22 至 30 行把版本号写进 `.config` 与两份模板、第 33 至 34 行补 `CONFIG_VERSIONOPT=y` 与 `CONFIG_VERSION_FILENAMES=y`、第 37 至 50 行把 `CONFIG_LOCALVERSION` 写进 `target/linux/mediatek/filogic_a73/config-6.6`、第 45 与 53 行两处读回校验.

**漏掉第二步的后果**: 成品固件的版本串是模板里的旧值, 内核 vermagic 与驱动模块版本不匹配. 这一步在 defconfig 之前做, 因为 `CONFIG_VERSIONOPT` 与 `CONFIG_VERSION_FILENAMES` 是 Kconfig 布尔项, defconfig 会按它们决定是否把版本号带进产物文件名与 `/etc/openwrt_release` 那五个文件.

判错: 直接把模板当 `.config` 用而不执行 defconfig; 或跳过 `diy-part2.sh` 直接 defconfig; 或把 `.config` 的改动直接写回模板而不分析两者差异的来源.

## 2. .config 的性质与漂移

2.1 `.config` 是工作产物, 不是基准. 它随构建环境变化: `make defconfig` 与 `make oldconfig` 按当前环境实际存在的包(含 feeds 安装状态)修剪符号, feeds 未安装时 feed 包的启用项会整体消失(行数大幅减少). 行数变化先查 feeds 与包索引(`tmp/.config-package.in` 里 `config PACKAGE_` 条目的覆盖面), 不要先怀疑配置写错.

2.2 版本号注入四个位置(由 CI 的 `diy-part2.sh` 执行): `CONFIG_VERSION_NUMBER` 写入 `.config` 与两份 configs 模板, `CONFIG_LOCALVERSION` 带 `-` 前缀写入 `target/linux/mediatek/filogic_a73/config-6.6`. 四处必须一致.

**读回校验只覆盖两处**（当次实测 `/mnt/sda3/Openwrt-action/diy-part2.sh` 全文 64 行）：`:44-49` 对 `$KCFG` 的 `CONFIG_LOCALVERSION` 做读回校验、`:53-54` 对 `.config` 的 `CONFIG_VERSION_NUMBER` 做读回校验；**两份 `configs/` 模板写后没有读回校验**——它们的正确性只能靠事后 `grep -n 'CONFIG_VERSION_NUMBER'` 四处比对。本地手动改版本号时按同样四处改，并自己比对四处同值.

2.3 诊断模板相对正式模板开了哪些诊断开关, 用 `diff configs/tl-7dr7230-v2.config configs/tl-7dr7230-v2-diag.config` 现取.

## 3. 开关面与驱动包的关系

3.1 `CONFIG_MTK_WIFI7_*` 系开关经 `package/mtk/drivers/mt_wifi7/Makefile` 的 `foreach` 展开为 Kbuild 命令行变量传给 `M=` 目录; 命令行赋值优先于驱动源码内 Makefile 的赋值.

**四条 `M=` 的传宏通道不同，不能笼统说「传给各 M=」**（当次实测 `mt_wifi7/Makefile` 的 `Build/Compile` 段）：第一条（`wifi_osal`，`:1003-1008`）**不带 `foreach`**；第二条（`mt_wifi_ap`，`:1014`）用 `$(foreach c, $(PKG_KCONFIG), ...)` 展开包内 `CONFIG_MTK_WIFI7_*` 键；第三条（`warp_driver/warp`，`:1023`）用 `$(foreach c, $(WARP_PKG_KCONFIG), ...)` 展开 `.config` 顶层 `CONFIG_*` 键（八项）；第四条（`wlan_hwifi`，`:1031`）走 `$(MTK_HWIFI_C_FLAGS)` 的独立清单（三项）加 `:774-784` 两条 `ifeq` 追加的 WED 与 NPU。

某开关最终是否生效, 判据是构建产物 `.o.cmd` 的 `-D` 全集与**构建树**的 `include/generated/autoconf.h`(`build_dir/<target>/linux-<board>_<subtarget>/linux-<版本>/include/generated/autoconf.h`; 源码树里没有这个文件, 它是 Kbuild 预处理产物), 不是本目录模板里的文本.

3.2 修改模板里的开关值属于构建配置变更, 需同步考虑 `mt_wifi7/Makefile` 的 `PKG_KCONFIG` 清单(未列入清单的开关不会传入驱动)以及 `.config` 与两份模板的同步.

该文件里有三个相关清单, 混用会让宏读空, 不要当成一个: `PKG_KCONFIG` 定义在 `package/mtk/drivers/mt_wifi7/Makefile:41`, 展开在 `:320` 与 `:1014`; `WARP_PKG_KCONFIG` 在 `:326`(八项桥接键, 读顶层 `$(CONFIG_$c)`); `MTK_HWIFI_PKG_KCONFIG` 在 `:345`(三项, 供 `MTK_HWIFI_C_FLAGS`). `:322` 至 `:343` 的注释写明三者区别与误用的后果. 改动前先读那段注释.

## 4. 交付要求

4.1 任何"配置已同步"的声明必须附: 复制与 `diy-part2.sh` 与 defconfig 三步的执行命令、`.config` 与模板的行数、差异行的定性(环境漂移还是有意修改).

4.2 任何"版本号已更新"的声明必须附四处同值的当次读数: `.config` 的 `CONFIG_VERSION_NUMBER`、两份 `configs/*.config` 的同项、`target/linux/mediatek/filogic_a73/config-6.6` 的 `CONFIG_LOCALVERSION`. 四处不同值就是没做完(2026-11-19 实测四处均为 `v10.9.7` / `-v10.9.7`).
