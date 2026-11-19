# crypto-eip 目录工作准则

> 本文件只放"进场时不带上就会系统性走错"的内容。通用方法论见 0802 文档保管仓的 `docs/SYSTEM.md` 与 `docs/01-rules.md`。本仓(798x)根目录下没有 `docs/`。
> 本文件不写会随代码基线与 `.config` 变化的数值（包数量、ko 大小、行号、`.o.cmd` 件数）。确需给出时，必须同时给观测时点与复跑命令；只给数字、不给时点与命令的，按未验证处理。

## 1. 两种形态: lookaside 与 inline

1.1 本包按 `Config.in` 的两个开关分成两种互斥形态，产物名都叫 `crypto-eip-inline.ko`（ko 名由上游 DDK 的 Kbuild 约定决定，改包名不会改 ko 名）：

- **lookaside（默认，本仓当前形态）**：`CONFIG_CRYPTO_MTK_DDK_LOOKASIDE=y`、`CONFIG_CRYPTO_OFFLOAD_INLINE` 未设。走 Linux Crypto API 注册 AES/DES/SHA 族算法，不注册 `xfrmdev_ops`，IPsec 仍在软件路径；`kmod-pce` 不选（`Config.in` 里 `select PACKAGE_kmod-pce` 只在 inline 打开时生效）。
- **inline**：`CONFIG_CRYPTO_OFFLOAD_INLINE=y`，由 `Config.in` 连锁 `select` 出 11 项（当次实测 `Config.in:18-28` 逐行数）：`kmod-crypto-eip-inline`、`kmod-pce`、ddk 系 5 项（`kmod-crypto-eip-ddk` 本体加 `-ksupport`、`-ctrl`、`-ctrl-app`、`-engine`）、`crypto-eip-inline-fw`、strongswan 三项（`strongswan`、`strongswan-mod-kdf`、`strongswan-default`）。注册 `xfrmdev_ops` 并在所有 netdev 上开 `NETIF_F_HW_ESP`。

判错: 看到 `CONFIG_PACKAGE_kmod-crypto-eip-inline=y` 就以为走 inline。该包在 lookaside 形态下也装（ko 名相同），判断形态的裁判是 `CONFIG_CRYPTO_OFFLOAD_INLINE` 与 `CONFIG_CRYPTO_MTK_DDK_LOOKASIDE` 两个顶层开关，不是包名。**2026-11-19 实测三重印证这个判错**：`.config:5493` `CONFIG_CRYPTO_MTK_DDK_LOOKASIDE=y`、`.config:5502` `CONFIG_PACKAGE_kmod-crypto-eip-inline=y`（包被选中且形态是 lookaside）、`.config` 里 `CONFIG_CRYPTO_OFFLOAD_INLINE` 全无命中（`grep` 退出码 1）。

1.2 inline 形态依赖完整 RX/TX 数据路径（TX forward 与 RX secpath 钩子），该路径尚未移植；只开 inline 不开数据路径会造成 IPsec 流量黑洞。这是 `Config.in` 把 inline 默认设为 `n` 并在 help 里写"Keep disabled until the second phase lands"的原因。

## 2. 观测面: 判"当前是哪形态"的三个证据点

2.1 开关真值: `.config` 与 `configs/tl-7dr7230-v2.config` 里查 `CONFIG_CRYPTO_MTK_DDK_LOOKASIDE` 与 `CONFIG_CRYPTO_OFFLOAD_INLINE` 两行（含 `is not set` 形态）。

2.2 参与编译的源文件: 读构建树里 `crypto-eip-inline.ko` 的 `.o.cmd` 集合（`lookaside*.o` 有没有、`xfrm-offload.o` 有没有）。源码 `src/Makefile` 用 `obj-$(CONFIG_MTK_CRYPTO_EIP_INLINE)` 与**五条** `crypto-eip-inline-$(CONFIG_*) +=` 条件行控制（`grep -c 'crypto-eip-inline-$(CONFIG' src/Makefile` 得 5：`LOOKASIDE` 三条在 `:17`、`:18`、`:19`，`XFRM_OFFLOAD_MTK_PCE` 一条在 `:21`，`MTK_TOPS_CAPWAP_DTLS` 一条在 `:22`），`src/Makefile:10` 的 `ccflags-y` 只加 `-I$(src)/inc`；包级 `EXTRA_CFLAGS` 另有两条 `-I`（`Makefile:31-33` 的 `-I$(LINUX_DIR)/drivers/net/ethernet/mediatek/` 与 `-I$(KERNEL_BUILD_DIR)/pce/inc/`）与 `-Wall -Werror`（`Makefile:22`）。
2026-11-19 实测（lookaside 形态）：构建树 `crypto-eip/` 下有 `.lookaside.o.cmd`、`.lookaside-cipher.o.cmd`、`.lookaside-hash.o.cmd`；**无 `.xfrm-offload.o.cmd`、无 `.capwap-dtls-offload.o.cmd`**；另有 `.init.o.cmd`、`.ddk-wrapper.o.cmd`、`.debugfs.o.cmd`、`.crypto_hook.o.cmd`。与 `src/Makefile` 第 8 至 10 行三个无条件项、第 12 至 14 行三个条件项完全对应。

2.3 符号面: lookaside 形态下 `nm -u crypto-eip-inline.ko` 不应出现 `nf_register_net_hooks` 与 `nf_unregister_net_hooks`（ECR-v10-064 把空钩子的注册与注销一起门控掉了）。inline + HNAT 形态下**这两个符号应回来**。当次实测（lookaside 产物）：这两个符号零命中（`grep` 退出码 1），「lookaside 下不出现」这一半成立。
**原文此处写「这三个符号应回来」而前一句只列两个，第三个没有对应物**（2026-11-19 登记为待核项）。若第三个指的是 inline 形态 `src/xfrm-offload.c` 与 `src/crypto_hook.c` 里的悬空符号（`skb_hnat_tops`、`hnat_bind_crypto_entry`、`skb_hnat_cdrt`、`foe_clear_crypto_entry` 之一），须写明具体名字；若是 `nf_conntrack_*` 系，也须写明。**不要凭「三个」这个数继续推。**

## 3. 与 pce 的跨包耦合

3.1 本包 `Build/Prepare` 会把 `../pce/src/inc/*` 复制到 `$(KERNEL_BUILD_DIR)/pce/inc/`，供 `src/xfrm-offload.c` 等引用 pce 头。因此**改 pce 的 `src/inc/` 会同时影响本包**，即使 pce 包本身不被选中。

3.2 `EXTRA_CFLAGS` 带 `-Wall -Werror`：本包里任何新增未使用变量、类型不匹配都会直接编译失败。**这不是风格问题，是编译闸门**：门控必须同时包住定义处与使用处，不能只包调用点，否则被 `-Werror=unused-variable` 否掉。
历史记录（保留作防止重走弯路）：ECR-v10-064 的第一版就是被 `-Werror=unused-variable` 否掉的。**这条的当前状态未核**——`grep -rn 'ECR-v10-064' src/` 当次未跑（2026-11-19 登记为待核项）。核的时候判据是「门控仍在当前文本里，且当前产物的符号面与门控一致」，不是「文件里写了 064 就算修过」；`mt_wifi` 树已实测到过「修复被后续换源覆盖」的形态。
同一机制在 `../pce/AGENTS.md` 4.3 也记一处——两边是同一件事，改动时保持一致。

## 4. 交付要求

4.1 任何"形态已切换"的声明必须附三样: 两个开关在 `.config` 与模板里的取值、构建树里本包 `.o.cmd` 的源文件清单、`nm -u` 的未定义符号清单。

4.2 任何"包已编入固件"的声明必须附 `FILES` 指向的实际 ko 路径与它的 mtime。

4.3 结论要写清触发面：这个缺陷或行为在什么条件下触发，本构建触发吗。追不到宏传递链时标待验证，不冒充本构建缺陷。
