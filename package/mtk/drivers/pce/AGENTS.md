# pce 目录工作准则

> 本文件只放"进场时不带上就会系统性走错"的内容。通用方法论见 0802 文档保管仓的 `docs/SYSTEM.md` 与 `docs/01-rules.md`。本仓(798x)根目录下没有 `docs/`。

## 1. 本目录在两种形态下的角色

1.1 本包是 MTK Packet Classification Engine 驱动，提供按 IP 协议、目的地址、L4 头或数据匹配入向包并重定向到不同硬件卸载引擎（tunnel offload 与 inline crypto offload）的能力。

1.2 **在 lookaside 形态下本包不被选中**：`crypto-eip/Config.in` 的 `select PACKAGE_kmod-pce` 只在 `CONFIG_CRYPTO_OFFLOAD_INLINE=y` 时生效。本仓当前形态是 lookaside，因此 `.config` 里 `CONFIG_PACKAGE_kmod-pce` 是 `is not set`，`pce.ko` 不产出。**这不是漏配。**

1.3 即使本包不被选中，它的 `src/inc/` 仍被使用：`crypto-eip/Makefile` 的 `Build/Prepare` 会把 `pce/src/inc/*` 复制到 `$(KERNEL_BUILD_DIR)/pce/inc/`（`crypto-eip/Makefile:34-35`）。改 `src/inc/` 的后果会跨到 crypto-eip 包。2026-11-19 实测：构建树 `pce/` 下只有 `inc/` 一个子目录（mtime 11-14 18:21），`inc/` 下 8 个文件，与源码树 `pce/src/inc/` 的 8 个文件对应——**复制确实发生了，本包源码其余部分未进构建树**。

判错: 看到 `CONFIG_PACKAGE_kmod-pce is not set` 就以为 pce 完全无用而删目录。删了会让 crypto-eip 的 `Build/Prepare` 复制失败（`$(CP) -r` 的作用取决于 `rules.mk` 里 `CP:` 的实际赋值与其中的参数，不是 `make` 的行为），并且 inline 形态将来无法启用。

## 2. 两个包定义与依赖

2.1 `KernelPackage/pce`（`pce.ko`）与 `KernelPackage/pce-autoload`（`AutoLoad,50,pce`）都是本目录定义。`pce-autoload` 的 `DEPENDS:=kmod-pce`，即 autoload 只在 pce 被选中时才可用。

`pce.ko` 的来历：`Build/Prepare` 只做 `$(CP) -r src/* $(PKG_BUILD_DIR)/`（`Makefile:24-27`），`Build/Compile` 用 `M="$(PKG_BUILD_DIR)"` 调内核树（`:29-36`），所以 `pce.ko` 由 `src/Makefile` 的 Kbuild 入口在 `PKG_BUILD_DIR` 根产出，不是由某个子目录产出。

2.2 `KernelPackage/pce` 的 `DEPENDS:=PACKAGE_kmod-mediatek_hnat:kmod-mediatek_hnat`：只有在 HNAT 包被选中时 pce 才可选。本构建 HNAT 是选中的（`.config:2694` `CONFIG_PACKAGE_kmod-mediatek_hnat=y`），所以 inline 形态启用时这条依赖成立。

## 3. 观测面

3.1 判"pce 是否编入"要看两层，不能并列当同一件事。**输入层**：`.config` 的 `CONFIG_PACKAGE_kmod-pce` 取值（`is not set` 时不会编）。**产物层**：构建树里有没有 `pce.ko`，以及它的 mtime 与所在目录的 `.built` 是否晚于本轮编译开始时间——只看文件存在不足以证明本轮编入它，历史编译残留会一直留在构建树里（同一判据见 `../mt_hwifi/AGENTS.md` 2.2）。

3.2 判"pce 头是否被 crypto-eip 用到": `ls $(KERNEL_BUILD_DIR)/pce/inc/` 看复制是否发生；`crypto-eip` 的 `.o.cmd` 依赖清单里会出现该目录下的头路径。

**这条判据成立的原因是「三个无条件编入的单元都 include pce 头」，不是 xfrm 路径**（2026-11-19 实测）：`crypto-eip/src/init.c:40` 是 `#include <pce/netsys.h>`、`src/debugfs.c:12` 是 `<pce/cdrt.h>`、`src/crypto_hook.c:18` 是 `<pce/cdrt.h>`，这三个文件都在 `src/Makefile:12-15` 的无条件编入清单里；而 `xfrm-offload.o.cmd` 在 lookaside 形态下**不存在**（`src/Makefile:21` 的条件行不命中）。所以 lookaside 下「pce 头被用到」的证据只能从这三个单元取，不能从 xfrm 取。

3.3 本包 `EXTRA_CFLAGS` 带 `-Wall -Werror`(`Makefile:22`)；上游 `pce/src/cdrt.c` 与 `netsys.c` 的历史缺陷（自旋锁临界区直接 return、轮询无超时、错误退出漏 `of_node_put`）已在 ECR-v10-038 修过。改这两个文件前先在源码里定位该编号的注释处（`grep -rn 'ECR-v10-038' src/`），并核实当前文本里那三处修法是否仍在（2026-11-19 登记为待核项：同一包内修复被后续换源覆盖的形态在 `mt_wifi` 树已被实测到过，不能假定还在）。不要按 0601 的节号去找——那份手册的功能节会重排，节号不是稳定坐标。

## 4. 本目录的证据陷阱

4.1 `src/inc/` 是跨包共享面。改它的头文件（结构体、宏、枚举）会让 `crypto-eip` 的编译单元在下次编译时行为改变，**但 `crypto-eip` 现有的 `.o.cmd` 是上次编译留下的，看不出这次改动**。判据：改完 `src/inc/` 后，`crypto-eip` 必须重新编一次，用新的 `.o.cmd` 依赖清单里那几个头文件的 mtime 确认它读的是新版。

4.2 `EXTRA_KCONFIG` 与 `EXTRA_CFLAGS` 的展开把 `=m` 变成 `=1`。`Makefile:15-16` 是 `EXTRA_KCONFIG+= CONFIG_MTK_PCE=m`；`:18-20` 两行 `patsubst` 先把 `%=m` 剥成 `CONFIG_MTK_PCE`，再改写成 `-DCONFIG_MTK_PCE=1`。**`=1` 不是 `=m`**——在 `#if CONFIG_X` 与 `#ifdef CONFIG_X` 两种判法下语义不同，后者只看定义、前者看值。判宏传入形态时，查目标文件 `.o.cmd` 的 `-D` 全集，不要从 `EXTRA_KCONFIG` 的值推。

4.3 `-Wall -Werror`（`Makefile:22`）使任何新增的未使用变量、类型不匹配直接编译失败。**这不是风格问题，是编译闸门**：`crypto-eip/AGENTS.md` 3.2 记了同一机制在那边的一次实际后果（ECR-v10-064 的第一版被 `-Werror=unused-variable` 否掉，门控必须同时包住定义处与使用处）。

## 5. 交付要求

5.1 任何"pce 已编入"的声明必须附：`.config` 的 `CONFIG_PACKAGE_kmod-pce` 取值、`pce.ko` 的路径与 mtime、所在构建目录的 `.built` mtime。

5.2 任何"`src/inc/` 已改且下游已跟上"的声明必须附：改动后重新编出的 `crypto-eip` 目标文件的 `.o.cmd` 里，那几个头文件的路径与 mtime。

5.3 结论要写清触发面：这个缺陷在什么条件下触发，当前配置与本构建是否触发。
