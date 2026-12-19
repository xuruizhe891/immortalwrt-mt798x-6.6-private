# pce 目录工作准则

> 本文件只放「进场时不带上就会系统性走错」的内容。通用方法论见 0802 文档保管仓（`/mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353`）的 `docs/SYSTEM.md` 与 `docs/01-rules.md`。0802 是另一个 git 仓库，本仓（798x）根目录下没有 `docs/`。
> 本文件不写会随后续改动变化的数值（文件条数、行号）。确需给出时，同时给观测时点与复跑命令。

**文档时效义务**：本文件及其中引用的文档，若与当次代码、构建产物或实机读数不符，即属过期。发现过期时，先向使用者说明过期处与当次证据，再重新阅读对应代码与产物，更新本文件及相关文档。修改后不提交，但必须修正；不得以「历史记录」「上次已验证」为由保留过期内容。

## 1. 本目录在两种形态下的角色

1.1 本包是 MTK Packet Classification Engine 驱动，提供按 IP 协议、目的地址、L4 头或数据匹配入向包并重定向到不同硬件卸载引擎（tunnel offload 与 inline crypto offload）的能力。

1.2 **lookaside 形态下本包不被选中**：`../crypto-eip/Config.in` 的 `select PACKAGE_kmod-pce` 只在 `CONFIG_CRYPTO_OFFLOAD_INLINE=y` 时生效。本仓当前形态是 lookaside，`.config` 里 `CONFIG_PACKAGE_kmod-pce` 是 `is not set`，`pce.ko` 不产出。这不是配置遗漏。

判据：`grep -n 'CONFIG_PACKAGE_kmod-pce' .config`，输出行以 `#` 开头即未选中。

1.3 即使本包不被选中，它的 `src/inc/` 仍被使用：`../crypto-eip/Makefile` 的 `Build/Prepare` 会把 `src/inc/*` 复制到 `$(KERNEL_BUILD_DIR)/pce/inc/`。改 `src/inc/` 的后果会跨到 `crypto-eip` 包。

复制范围是 `src/inc/*` 下的整个 `pce/` 子目录（件数以当次 `find package/mtk/drivers/pce/src/inc -type f` 现取），不是 `src/inc/` 顶层——`src/inc/` 下的目录结构是 `src/inc/pce/*.h`，因此复制后路径为 `pce/inc/pce/*.h`，与 `#include <pce/netsys.h>` 的写法一致。

复跑命令：`find package/mtk/drivers/pce/src/inc -type f` 与 `find build_dir -maxdepth 3 -type d -name pce`，先取构建树那份 pce 目录的实际路径（不同 `.config` 下 target 目录名不同），再 `find <该路径> -type f` 列出副本，两份清单应一一对应。不要用 `find $(find ...)` 的命令替换写法——本环境的 hook 拦命令替换。

判错：看到 `CONFIG_PACKAGE_kmod-pce is not set` 就认为本目录可以删除。删掉会让 `../crypto-eip/Makefile` 的 `Build/Prepare` 里 `$(CP) -r $(TOPDIR)/package/mtk/drivers/pce/src/inc/*` 找不到源，复制失败；同时 inline 形态将来无法启用。

## 2. 两个包定义与依赖

2.1 `KernelPackage/pce`（产出 `pce.ko`）与 `KernelPackage/pce-autoload`（`AUTOLOAD:=$(call AutoLoad,50,pce)`）都由本目录 `Makefile` 定义。`pce-autoload` 的 `DEPENDS:=kmod-pce`，即 autoload 只在 pce 被选中时可用。

`pce.ko` 的产出位置：`Build/Prepare` 只做 `$(CP) -r src/* $(PKG_BUILD_DIR)/`，`Build/Compile` 用 `M="$(PKG_BUILD_DIR)"` 调内核树，所以 `pce.ko` 由 `src/Makefile` 的 Kbuild 入口在 `PKG_BUILD_DIR` 根产出，不由某个子目录产出。

2.2 `KernelPackage/pce` 的 `DEPENDS:=PACKAGE_kmod-mediatek_hnat:kmod-mediatek_hnat`：只有 HNAT 包被选中时本包才可选。本构建 HNAT 已选中（`grep -n 'CONFIG_PACKAGE_kmod-mediatek_hnat' .config` 得 `=y`），inline 形态启用时这条依赖成立。

## 3. 观测面

3.1 判「pce 是否编入」要分输入层与产物层，两层不能并列当同一件事。

- 输入层：`.config` 的 `CONFIG_PACKAGE_kmod-pce` 取值。`is not set` 时不会编。
- 产物层：构建树里有没有 `pce.ko`，以及它的修改时间与所在目录的 `.built` 是否晚于本次编译的开始时间。只看文件存在不足以证明本次编入了它：历史编译残留会一直留在构建树里（同一判据见 `../mt_hwifi/AGENTS.md` 2.2）。

3.2 判「pce 头是否被 crypto-eip 用到」：先用 `find build_dir -maxdepth 3 -type d -name pce` 取构建树里 pce 目录的路径，再 `ls -1a <该路径>/inc/pce/` 看复制是否发生；`crypto-eip` 的 `.o.cmd` 依赖清单里会出现该目录下的头路径。不要用 `ls $(find ...)` 的命令替换写法。

这条判据成立的依据是「三个不带配置变量的编译单元都 include pce 头」，与 xfrm 路径无关：`../crypto-eip/src/init.c` 的 `#include <pce/netsys.h>`、`../crypto-eip/src/debugfs.c` 与 `../crypto-eip/src/crypto_hook.c` 的 `#include <pce/cdrt.h>`，这三个文件都在 `../crypto-eip/src/Makefile` 的 `crypto-eip-inline-y +=` 无条件清单里；而 `xfrm-offload.o` 在 lookaside 形态下不产生（`crypto-eip-inline-$(CONFIG_CRYPTO_XFRM_OFFLOAD_MTK_PCE) += xfrm-offload.o` 这条不命中）。所以 lookaside 下「pce 头被用到」的证据只能从这三个不带配置变量的单元取，不能从 `xfrm-offload.c` 取。

3.3 本包 `EXTRA_CFLAGS+= -Wall -Werror`（包 `Makefile` 的该行，行号现取）。上游 `src/cdrt.c` 与 `src/netsys.c` 曾修过三类缺陷（自旋锁临界区内直接 return、轮询无超时上限、错误退出漏 `of_node_put`，`ECR-v11-008`）。

改这两个文件前先在源码里定位 `ECR-v11-008` 的注释处（`grep -rn 'ECR-v11-008' src/`），并核实当前文本里各处修法是否仍在，不能假定还在。不要按 0601 的节号去找，那份清单的功能节会重排，节号不是稳定坐标。

核对（命令同上）：两个文件的文件头索引块、`src/netsys.c` 的超时注释与 `src/cdrt.c` 的 `unlock:` 统一出口注释是否仍在，以当次 `grep` 结果为准。

## 4. 本目录的证据陷阱

4.1 `src/inc/` 是跨包共享面。改它的头文件（结构体、宏、枚举）会让 `../crypto-eip` 的编译单元在下次编译时行为改变，但 `../crypto-eip` 现有的 `.o.cmd` 是上一次编译留下的，看不出这次改动。判据：改完 `src/inc/` 后，`../crypto-eip` 必须重新编一次，用新的 `.o.cmd` 依赖清单里那几个头文件的修改时间确认它读的是新版。

4.2 `EXTRA_KCONFIG` 与 `EXTRA_CFLAGS` 的展开把 `=m` 变成 `=1`。`Makefile` 的 `EXTRA_KCONFIG+= CONFIG_MTK_PCE=m` 与随后的两行 `patsubst`(行号现取)先把 `%=m` 剥成 `CONFIG_MTK_PCE`，再改写成 `-DCONFIG_MTK_PCE=1`。`=1` 不是 `=m`：在 `#if CONFIG_X` 与 `#ifdef CONFIG_X` 两种判法下语义不同，后者只看是否定义、前者看值。判宏传入形态时查目标文件 `.o.cmd` 的 `-D` 全集，不要从 `EXTRA_KCONFIG` 的值推断。

4.3 `-Wall -Werror`（包 `Makefile` 的该行，行号现取）使任何新增的未使用变量、类型不匹配直接编译失败。这不是风格问题，是任何告警即失败的强制关卡：条件编译必须同时包住定义处与使用处，只包调用点会被 `-Werror=unused-variable` 拒绝编译（`ECR-v11-044` 第一版即如此；同一机制在 `../crypto-eip/AGENTS.md` 1.4 也记一处）。

## 5. 交付要求

5.1 任何「pce 已编入」的声明必须附：`.config` 的 `CONFIG_PACKAGE_kmod-pce` 取值、`pce.ko` 的路径与修改时间、所在构建目录的 `.built` 修改时间。

5.2 任何「`src/inc/` 已改且下游已跟上」的声明必须附：改动后重新编出的 `../crypto-eip` 目标文件的 `.o.cmd` 里，那几个头文件的路径与修改时间。

5.3 结论要写清触发面：这个缺陷在什么条件下触发，当前配置与本构建是否触发。
