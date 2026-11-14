# pce 目录工作准则

> 本文件只放"进场时不带上就会系统性走错"的内容。通用方法论见 0802 文档保管仓的 `docs/SYSTEM.md` 与 `docs/01-rules.md`。本仓(798x)根目录下没有 `docs/`。

## 1. 本目录在两种形态下的角色

1.1 本包是 MTK Packet Classification Engine 驱动，提供按 IP 协议、目的地址、L4 头或数据匹配入向包并重定向到不同硬件卸载引擎（tunnel offload 与 inline crypto offload）的能力。

1.2 **在 lookaside 形态下本包不被选中**：`crypto-eip/Config.in` 的 `select PACKAGE_kmod-pce` 只在 `CONFIG_CRYPTO_OFFLOAD_INLINE=y` 时生效。本仓当前形态是 lookaside，因此 `.config` 里 `CONFIG_PACKAGE_kmod-pce` 是 `is not set`，`pce.ko` 不产出。**这不是漏配。**

1.3 即使本包不被选中，它的 `src/inc/` 仍被使用：`crypto-eip/Makefile` 的 `Build/Prepare` 会把 `pce/src/inc/*` 复制到 `$(KERNEL_BUILD_DIR)/pce/inc/`。改 `src/inc/` 的后果会跨到 crypto-eip 包。

判错: 看到 `CONFIG_PACKAGE_kmod-pce is not set` 就以为 pce 完全无用而删目录。删了会让 crypto-eip 的 `Build/Prepare` 复制失败（`$(CP) -r` 源不存在时行为随 make 版本而异），并且 inline 形态将来无法启用。

## 2. 两个包定义与依赖

2.1 `KernelPackage/pce`（`pce.ko`）与 `KernelPackage/pce-autoload`（`AutoLoad,50,pce`）都是本目录定义。`pce-autoload` 的 `DEPENDS:=kmod-pce`，即 autoload 只在 pce 被选中时才可用。

2.2 `KernelPackage/pce` 的 `DEPENDS:=PACKAGE_kmod-mediatek_hnat:kmod-mediatek_hnat`：只有在 HNAT 包被选中时 pce 才可选。本构建 HNAT 是选中的（`CONFIG_PACKAGE_kmod-mediatek_hnat`），所以 inline 形态启用时这条依赖成立。

## 3. 观测面

3.1 判"pce 是否编入": 构建树里有没有 `pce.ko`，以及 `.config` 的 `CONFIG_PACKAGE_kmod-pce` 取值。

3.2 判"pce 头是否被 crypto-eip 用到": `ls $(KERNEL_BUILD_DIR)/pce/inc/` 看复制是否发生；`crypto-eip` 的 `.o.cmd` 依赖清单里会出现该目录下的头路径。

3.3 本包 `EXTRA_CFLAGS` 带 `-Wall -Werror`；上游 `pce/src/cdrt.c` 与 `netsys.c` 的历史缺陷（自旋锁临界区直接 return、轮询无超时、错误退出漏 `of_node_put`）已在 ECR-v10-038 修过，改这两个文件前先读 0601 的 3.10 节。
