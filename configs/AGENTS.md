# configs 构建配置模板目录工作准则

> 本文件只放"进场时不带上就会系统性走错"的内容. 通用方法论见 0802 文档保管仓的 `docs/SYSTEM.md` 与 `docs/01-rules.md`. 注意 0802 是另一个 git 仓库, 本仓(798x)根目录下没有 `docs/`.
> 本文件不写行数与开关数量等随基线变化的数值, 需要时现取.

## 1. 本目录是什么

1.1 本目录存放 TL-7DR7230 v2 设备的构建配置模板, 提交进 git. 两个文件按用途区分: `tl-7dr7230-v2.config` 是正式固件的配置模板, `tl-7dr7230-v2-diag.config` 是诊断固件的配置模板. 两者的开关差异面用 `diff` 现取, 不在本文件罗列.

1.2 模板不是直接使用的配置. 构建流程把 `configs/tl-7dr7230-v2.config` 复制为仓库根的 `.config`, 再执行 `make defconfig` 让 Kconfig 体系按当前环境补全与修剪, 然后才进入编译. CI(Openwrt-action 仓的 `openwrt-builder.yml`)与本地流程一致.

判错: 直接把模板当 `.config` 用而不执行 defconfig; 或把 `.config` 的改动直接写回模板而不分析两者差异的来源.

## 2. .config 的性质与漂移

2.1 `.config` 是工作产物, 不是基准. 它随构建环境变化: `make defconfig` 与 `make oldconfig` 按当前环境实际存在的包(含 feeds 安装状态)修剪符号, feeds 未安装时 feed 包的启用项会整体消失(行数大幅减少). 行数变化先查 feeds 与包索引(`tmp/.config-package.in` 里 `config PACKAGE_` 条目的覆盖面), 不要先怀疑配置写错.

2.2 版本号注入四个位置(由 CI 的 `diy-part2.sh` 执行): `CONFIG_VERSION_NUMBER` 写入 `.config` 与两份 configs 模板, `CONFIG_LOCALVERSION` 带 `-` 前缀写入 `target/linux/mediatek/filogic_a73/config-6.6`. 四处必须一致, 该脚本自带读回校验. 本地手动改版本号时按同样四处改.

2.3 诊断模板相对正式模板开了哪些诊断开关, 用 `diff configs/tl-7dr7230-v2.config configs/tl-7dr7230-v2-diag.config` 现取.

## 3. 开关面与驱动包的关系

3.1 `CONFIG_MTK_WIFI7_*` 系开关经 `package/mtk/drivers/mt_wifi7/Makefile` 的 `foreach` 展开为 Kbuild 命令行变量传给各 `M=` 目录; 命令行赋值优先于驱动源码内 Makefile 的赋值. 某开关最终是否生效, 判据是构建产物 `.o.cmd` 的 `-D` 全集与 `include/generated/autoconf.h`, 不是本目录模板里的文本.

3.2 修改模板里的开关值属于构建配置变更, 需同步考虑 `mt_wifi7/Makefile` 的 `PKG_KCONFIG` 清单(未列入清单的开关不会传入驱动)以及 `.config` 与两份模板的同步.

## 4. 交付要求

4.1 任何"配置已同步"的声明必须附: 复制与 defconfig 的执行命令、`.config` 与模板的行数、差异行的定性(环境漂移还是有意修改).
