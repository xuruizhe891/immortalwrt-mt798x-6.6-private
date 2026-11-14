# crypto-eip 目录工作准则

> 本文件只放"进场时不带上就会系统性走错"的内容。通用方法论见 0802 文档保管仓的 `docs/SYSTEM.md` 与 `docs/01-rules.md`。本仓(798x)根目录下没有 `docs/`。
> 本文件不写包数量、ko 大小、行号等随基线变化的数值；需要时按第 2 节现取。

## 1. 两种形态: lookaside 与 inline

1.1 本包按 `Config.in` 的两个开关分成两种互斥形态，产物名都叫 `crypto-eip-inline.ko`（ko 名由上游 DDK 的 Kbuild 约定决定，改包名不会改 ko 名，见 0601 的 3.23 节第 3 条）：

- **lookaside（默认，本仓当前形态）**：`CONFIG_CRYPTO_MTK_DDK_LOOKASIDE=y`、`CONFIG_CRYPTO_OFFLOAD_INLINE` 未设。走 Linux Crypto API 注册 AES/DES/SHA 族算法，不注册 `xfrmdev_ops`，IPsec 仍在软件路径；`kmod-pce` 不选（`Config.in` 里 `select PACKAGE_kmod-pce` 只在 inline 打开时生效）。
- **inline**：`CONFIG_CRYPTO_OFFLOAD_INLINE=y`，由 `Config.in` 连锁 `select` 出 `kmod-crypto-eip-inline`、`kmod-pce`、`kmod-crypto-eip-ddk` 四个 ddk 包、`crypto-eip-inline-fw`、`strongswan` 三件套。注册 `xfrmdev_ops` 并在所有 netdev 上开 `NETIF_F_HW_ESP`。

判错: 看到 `CONFIG_PACKAGE_kmod-crypto-eip-inline=y` 就以为走 inline。该包在 lookaside 形态下也装（ko 名相同），判断形态的裁判是 `CONFIG_CRYPTO_OFFLOAD_INLINE` 与 `CONFIG_CRYPTO_MTK_DDK_LOOKASIDE` 两个顶层开关，不是包名。

1.2 inline 形态依赖完整 RX/TX 数据路径（TX forward 与 RX secpath 钩子），该路径尚未移植；只开 inline 不开数据路径会造成 IPsec 流量黑洞。这是 `Config.in` 把 inline 默认设为 `n` 并在 help 里写"Keep disabled until the second phase lands"的原因。

## 2. 观测面: 判"当前是哪形态"的三个证据点

2.1 开关真值: `.config` 与 `configs/tl-7dr7230-v2.config` 里查 `CONFIG_CRYPTO_MTK_DDK_LOOKASIDE` 与 `CONFIG_CRYPTO_OFFLOAD_INLINE` 两行（含 `is not set` 形态）。

2.2 参与编译的源文件: 读构建树里 `crypto-eip-inline.ko` 的 `.o.cmd` 集合（`lookaside*.o` 有没有、`xfrm-offload.o` 有没有）。源码 `src/Makefile` 用 `obj-$(CONFIG_MTK_CRYPTO_EIP_INLINE)` 与四个 `crypto-eip-inline-$(CONFIG_*) +=` 条件行控制，`ccflags-y` 只加 `-I$(src)/inc`。

2.3 符号面: lookaside 形态下 `nm -u crypto-eip-inline.ko` 不应出现 `nf_register_net_hooks` 与 `nf_unregister_net_hooks`（ECR-v10-064 把空钩子的注册与注销一起门控掉了）。inline + HNAT 形态下这三个符号应回来。

## 3. 与 pce 的跨包耦合

3.1 本包 `Build/Prepare` 会把 `../pce/src/inc/*` 复制到 `$(KERNEL_BUILD_DIR)/pce/inc/`，供 `src/xfrm-offload.c` 等引用 pce 头。因此**改 pce 的 `src/inc/` 会同时影响本包**，即使 pce 包本身不被选中。

3.2 `EXTRA_CFLAGS` 带 `-Wall -Werror`：本包里任何新增未使用变量、类型不匹配都会直接编译失败。ECR-v10-064 的第一版就是被 `-Werror=unused-variable` 否掉的（门控必须同时包住定义处与使用处，不能只包调用点）。

## 4. 交付要求

4.1 任何"形态已切换"的声明必须附三样: 两个开关在 `.config` 与模板里的取值、构建树里本包 `.o.cmd` 的源文件清单、`nm -u` 的未定义符号清单。

4.2 任何"包已编入固件"的声明必须附 `FILES` 指向的实际 ko 路径与它的 mtime。
