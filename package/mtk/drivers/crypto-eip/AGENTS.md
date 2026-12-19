# crypto-eip 目录工作准则

> 本文件只放「进场时不带上就会系统性走错」的内容。通用方法论见 0802 文档保管仓（`/mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353`）的 `docs/SYSTEM.md` 与 `docs/01-rules.md`。0802 是另一个 git 仓库，本仓（798x）根目录下没有 `docs/`，不要在本仓找这两个文件。
> 本文件不写会随代码基线与 `.config` 变化的数值（包条数、ko 字节数、行号、`.o.cmd` 件数）。确需给出时，同时给观测时点与复跑命令；只给数值、不给时点与命令的，按未验证处理。

**文档时效义务**：本文件及其中引用的文档，若与当次代码、构建产物或实机读数不符，即属过期。发现过期时，先向使用者说明过期处与当次证据，再重新阅读对应代码与产物，更新本文件及相关文档。修改后不提交，但必须修正；不得以「历史记录」「上次已验证」为由保留过期内容。

## 1. 两种形态：lookaside 与 inline

1.1 本包按 `Config.in` 的两个开关分成两种形态，产物名都叫 `crypto-eip-inline.ko`（ko 名由上游 DDK 的 Kbuild 约定决定，改包名不会改 ko 名）：

- **lookaside（默认，本仓当前形态）**：`CONFIG_CRYPTO_MTK_DDK_LOOKASIDE=y`、`CONFIG_CRYPTO_OFFLOAD_INLINE` 未设。通过 Linux Crypto API 注册 AES、DES、SHA 族算法；不注册 `xfrmdev_ops`（xfrm 设备操作表），IPsec 走软件路径；不选 `kmod-pce`（`Config.in` 里 `select PACKAGE_kmod-pce` 只在 `CONFIG_CRYPTO_OFFLOAD_INLINE=y` 时生效）。
- **inline**：`CONFIG_CRYPTO_OFFLOAD_INLINE=y`，由 `Config.in` 的 `select` 语句一并拉入一组包（`kmod-crypto-eip-inline`、`kmod-pce`、`kmod-crypto-eip-ddk` 本体与 `-ksupport`/`-ctrl`/`-ctrl-app`/`-engine` 四项、`crypto-eip-inline-fw`、`strongswan` 与 `strongswan-mod-kdf`/`strongswan-default`）。注册 `xfrmdev_ops`，并在所有 netdev 上置 `NETIF_F_HW_ESP`。判据用 `grep -n 'select' Config.in` 取全部 select 行再按所在 config 段归属，不要凭本句的包数（本环境禁用 `awk`，不能用 `awk` 区间抽取）。

判错：看到 `CONFIG_PACKAGE_kmod-crypto-eip-inline=y` 就认为走 inline。该包在 lookaside 形态下也安装（ko 名相同）。判断形态的依据是 `CONFIG_CRYPTO_OFFLOAD_INLINE` 与 `CONFIG_CRYPTO_MTK_DDK_LOOKASIDE` 两个顶层开关，不是包名。

判据：`grep -n 'CONFIG_CRYPTO_MTK_DDK_LOOKASIDE\|CONFIG_CRYPTO_OFFLOAD_INLINE' .config`。`CONFIG_CRYPTO_MTK_DDK_LOOKASIDE=y` 且 `CONFIG_CRYPTO_OFFLOAD_INLINE` 行以 `#` 开头（`# CONFIG_CRYPTO_OFFLOAD_INLINE is not set`）即 lookaside。**注意 grep 退出码**：那行 `is not set` 是存在的文本，`grep` 退出码为 0；判「未设置」看行首有没有 `#`，不能用「`grep` 退出码 1」当判据。

1.2 「lookaside 形态不注册 `xfrmdev_ops`」这半句要在产物层成立，不能只看源码文本。

源码侧：`mtk_xfrmdev_ops` 结构体定义、`mtk_crypto_enable_ipsec_dev_features`、`mtk_crypto_disable_ipsec_dev_features` 三个实体，以及所有 `NETIF_F_HW_ESP` 的赋值，全部位于 `src/init.c` 同一个 `#if defined(CONFIG_CRYPTO_OFFLOAD_INLINE)` 条件块内（边界行与命中行号用 `grep -n` 现取，全部 `NETIF_F_HW_ESP` 赋值都落在该区间内）。条件不成立时这段在预处理阶段被删除。同一块内还有 `mtk_crypto_xfrm_offload_deinit` 与 `mtk_crypto_xfrm_offload_init` 两个函数（行号现取），它们调用上面两个 enable/disable 函数；判「块内有什么」不能只看三个实体。

判据两层同时核：

- 源码侧：`grep -n 'xfrmdev_ops\|NETIF_F_HW_ESP' src/init.c` 的全部命中都落在同一对 `#if defined(CONFIG_CRYPTO_OFFLOAD_INLINE)` 与 `#endif /* CONFIG_CRYPTO_OFFLOAD_INLINE */` 之间。判据分两步执行：先用 `grep -n 'CONFIG_CRYPTO_OFFLOAD_INLINE' src/init.c` 取全部边界行，确定目标区间（起始 `#if` 到配对 `#endif` 的那一对）；再用上面那条 `grep -n` 取全部命中行号，逐行确认落在区间内。不要用 `awk` 区间打印——本环境的 hook 禁用 `awk` 整命令。
- 产物侧：`nm crypto-eip-inline.ko | grep -E 'mtk_xfrmdev_ops|mtk_crypto_enable_ipsec_dev_features|mtk_crypto_disable_ipsec_dev_features'` 零命中；`nm -u crypto-eip-inline.ko | grep -i xfrm` 零命中。

只有产物侧零命中才判成立。源码侧有这些行不代表产物里有：条件不成立时它们不参与编译。

1.3 RX secpath（IPsec 解密路径的安全关联链）的完成状态跨本包与内核侧两层，只看本包会把未接通误判成已接通。

- 内核侧：函数指针 `mtk_crypto_set_dec_secpath` 由 `mtk_eth_soc.c` 定义并 `EXPORT_SYMBOL`。**该文件不在 `files-6.6`**（判据：`ls target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/` 无 `mtk_eth_soc.c`），它的形态由 `patches-6.6` 的补丁叠打而成，来历是 `999-2786-net-ethernet-mtk_eth_soc-add-cdrt-handle-definition.patch`。
- 本包侧：只在 `#if defined(CONFIG_CRYPTO_OFFLOAD_INLINE)` 条件块内把它赋为 `mtk_crypto_decrypt_sec_path_setup`（init 路径），并在 deinit 路径置 NULL。
- 调用点（call site）两侧都不存在：构建树 `build_dir/<target>/linux-mediatek_filogic_a73/linux-<版本>/drivers/net/ethernet/mediatek/mtk_eth_soc.c` 只有该指针的定义与 `EXPORT_SYMBOL`（`<target>` 与 `<版本>` 按构建树实际目录现取，版本串等于 `include/kernel-6.6` 的 `LINUX_VERSION-6.6`，行号现取），`mtk_eth_soc.h` 是 `extern` 声明，两文件都没有调用。

判据：不要在 `files-6.6` 里找这个文件——`grep` 会报「没有那个文件或目录」、退出码 2，那不是零命中。正确位置是构建树里的打补丁后形态。

复跑命令：`grep -rn 'mtk_crypto_set_dec_secpath' package/ target/ --include='*.c' --include='*.h' --include='*.patch'`

结论：RX secpath 路径只到「指针已定义、本包已赋值」；没有调用者把 cdrt 写进 secpath。这是 1.5 所述数据路径尚未移植的直接证据。

判错：看到本包 `init.c` 里有 `mtk_crypto_set_dec_secpath = ...` 的赋值就认为 RX secpath 已接通。赋值只说明本包准备好被调用；有没有调用者属内核侧，必须按上面的复跑命令两侧都核。

1.4 `-Wall -Werror` 位于包 `Makefile` 的 `EXTRA_CFLAGS+=` 行（不在 `crypto-eip.mk`，也不在 `src/Makefile`）。它使本包任何新增未使用变量、类型不匹配直接编译失败。改条件编译时必须同时包住定义处与使用处，不能只包调用点，否则被 `-Werror=unused-variable` 拒绝编译。

判「条件编译是否真的生效」要两个条件同时成立：
- 当前文本里条件仍在（`src/crypto_hook.c` 的 `mtk_crypto_register_nf_hooks` 与 `mtk_crypto_unregister_nf_hooks` 两处函数体内都是 `#if defined(CONFIG_CRYPTO_OFFLOAD_INLINE) && IS_ENABLED(CONFIG_NET_MEDIATEK_HNAT)`）；
- 产物符号面与条件一致（`.crypto_hook.o.cmd` 的 `-D` 面里 `-DCONFIG_CRYPTO_OFFLOAD_INLINE` 零命中，`crypto_hook.o` 的 `nm` 只有 `mtk_crypto_register_nf_hooks` 与 `mtk_crypto_unregister_nf_hooks` 两个导出，`nm -u` 零输出）。

只有前者成立不算生效——`mt_wifi` 树已实测到过「修复被后续换源覆盖」的形态。`ECR-v11-044` 的第一版就是被 `-Werror=unused-variable` 拒绝编译的，这一条是为避免重复同一处置。同一机制在 `../pce/AGENTS.md` 4.3 也记一处，改动时两侧保持一致。

1.5 inline 形态依赖完整 RX/TX 数据路径（TX forward 与 RX secpath 钩子），该路径尚未移植。只开 inline 不开数据路径会造成 IPsec 流量中断（上游 help 用语为 `IPsec traffic blackhole`）。这是 `Config.in` 把 inline 默认设为 `n` 并在 help 里写 "Keep disabled until the second phase lands" 的原因。

## 2. 观测面：判「当前是哪形态」的三个证据点

2.1 开关真值（build 输入层）：`.config` 与 `configs/tl-7dr7230-v2.config` 里查 `CONFIG_CRYPTO_MTK_DDK_LOOKASIDE` 与 `CONFIG_CRYPTO_OFFLOAD_INLINE` 两行，含 `is not set` 形态。

2.2 参与编译的源文件（build 输入层的中段）。判据分三层：

- 第一层 `src/Makefile` 的 obj 清单：`obj-$(CONFIG_MTK_CRYPTO_EIP_INLINE) += crypto-eip-inline.o`；`crypto-eip-inline-y +=` 四条不带配置变量（init、ddk-wrapper、debugfs、crypto_hook）；`crypto-eip-inline-$(CONFIG_*) +=` 五条带配置变量（`CONFIG_CRYPTO_MTK_DDK_LOOKASIDE` 三条、`CONFIG_CRYPTO_XFRM_OFFLOAD_MTK_PCE` 一条、`CONFIG_MTK_TOPS_CAPWAP_DTLS` 一条）。行号现取：`grep -n 'crypto-eip-inline' src/Makefile`。
- 第二层 include 路径：`src/Makefile` 的 `ccflags-y` 只加 `-I$(src)/inc`；两条包级 `-I` 在 `crypto-eip.mk` 的 `EXTRA_CFLAGS` 块（`-I$(LINUX_DIR)/drivers/net/ethernet/mediatek/` 与 `-I$(KERNEL_BUILD_DIR)/pce/inc/`）；`-Wall -Werror` 在包 `Makefile` 的 `EXTRA_CFLAGS+=` 行（行号现取）。
- 第三层构建树的 `.o.cmd` 集合（产物层）。

判读 lookaside 形态：取构建树 `crypto-eip/` 的 `.o.cmd` 全量，应含 `lookaside`、`lookaside-cipher`、`lookaside-hash`、`init`、`ddk-wrapper`、`debugfs`、`crypto_hook` 与模块级 `crypto-eip-inline`、`crypto-eip-inline.mod`；不应含 `xfrm-offload` 与 `capwap-dtls-offload`。前者是四条无条件项加三条 `LOOKASIDE` 条件项；后两件因 `CONFIG_CRYPTO_XFRM_OFFLOAD_MTK_PCE` 与 `CONFIG_MTK_TOPS_CAPWAP_DTLS` 未设而不产生。

复跑命令：先用 `find build_dir -maxdepth 3 -type d -name crypto-eip` 取构建树里本包目录的路径，再 `ls -1a <该路径>` 并只看 `.o.cmd` 结尾的行。用 `ls -1a` 取全量（含隐藏文件），不要用通配符 `*.o.cmd`：隐藏文件在部分 shell 配置下不被通配命中。不要用 `ls $(find ...)` 的命令替换写法。

全量重编后的核对（时点与命令同上一行）：清单件全部存在；`crypto_hook.o` 的 `nm` 只有 `T mtk_crypto_register_nf_hooks` 与 `T mtk_crypto_unregister_nf_hooks`，`nm -u` 无输出，`objdump -t` 里没有 `mtk_crypto_nf_pre_routing`。

2.3 符号面：lookaside 形态下 `nm -u crypto-eip-inline.ko` 不应出现 `nf_register_net_hooks` 与 `nf_unregister_net_hooks`（`ECR-v11-044` 把这两个空钩子的注册与注销一并纳入条件编译）。inline 加 HNAT 形态下这两个符号应出现。

判据：`nm -u` 全量取出后按符号名正查。lookaside 产物里这两个符号零命中即成立；inline 下「应出现」这一半只能在该形态实际构建时验证，不能从 lookaside 产物推断。

不要拿 `crypto_hook.c` 与 `xfrm-offload.c` 里 `is_magic_tag_valid` 的调用点当符号面证据：那是函数体内部的条件分支，与未定义符号清单不是同一件事。

## 3. 与 pce 的跨包耦合

3.1 本包 `Build/Prepare` 会把 `$(TOPDIR)/package/mtk/drivers/pce/src/inc/*` 复制到 `$(KERNEL_BUILD_DIR)/pce/inc/`（包 `Makefile` 的 `Build/Prepare` 段，行号现取）。因此**改 pce 的 `src/inc/` 会同时影响本包**，即使 pce 包本身不被选中。

引用这份副本头的单元分两类：三个不带配置变量的（`init.c` 的 `<pce/netsys.h>`、`debugfs.c` 的 `<pce/cdrt.h>`、`crypto_hook.c` 的 `<pce/cdrt.h>`），以及带配置变量的（`xfrm-offload.c` 等）。lookaside 形态下带变量的不产生，所以「pce 头被用到」的证据只能从三个不带变量的单元取（同一判据见 `../pce/AGENTS.md` 3.2）。

## 4. 交付要求

4.1 任何「形态已切换」的声明必须附三样：两个开关在 `.config` 与模板里的取值；构建树里本包 `.o.cmd` 的源文件清单；`nm -u` 的未定义符号清单。

4.2 任何「包已编入固件」的声明必须附 `FILES` 指向的实际 ko 路径与它的修改时间。

4.3 结论要写清触发面：这个缺陷或行为在什么条件下触发，本构建触发吗。追不到宏传递链时标待验证，不冒充本构建缺陷。
