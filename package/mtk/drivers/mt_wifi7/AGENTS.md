# mt_wifi7 目录工作准则

> 本文件只放"进场时不带上就会系统性走错"的内容. 通用方法论见 0802 文档保管仓的 `docs/SYSTEM.md` 与 `docs/01-rules.md`. 注意 0802 是另一个 git 仓库, 本仓(798x)根目录下没有 `docs/`, 不要在本仓找这两个文件.
> 本文件不写具体文件条数、符号条数、行号. 那些量随代码基线与 `.config` 变化. 需要时按第 2 节现取.
> 下游目录(源码子目录)的机制见 `src/wlan_hwifi/AGENTS.md`; 正在被并入的相邻包见 `../mt_hwifi/AGENTS.md`.

## 1. 结构认知: 一棵源码树, 多个 Kbuild 入口, 一个 OpenWrt 包

1.1 本目录是 OpenWrt 内核包, `PKG_NAME` 为 `mt_wifi7`, `PKG_BUILD_DIR` 为 `$(KERNEL_BUILD_DIR)/mt_wifi7`. 它的 `src/` 是完整的 MTK 无线驱动源码树, 提交进 git, `PKG_SOURCE` 为空, 因此源码准备方式是 `include/package-defaults.mk` 的 `Build/Prepare/Default`: 把 `src/` 整份复制进 `PKG_BUILD_DIR`, 然后打 `patches/`.

1.2 `src/` 下五个子目录, 按"是否参与编译"分四类. 每一条都要按第 2 节当次确认, 不要凭目录名推测:

- `src/mt_wifi_ap/`: 现役的 Kbuild 入口. 目录里只有 `Makefile` 一个文件, 它靠 `TOP_DIR := ../mt_wifi` 把 `src/mt_wifi/` 的全部源码组织进 `obj-$(CONFIG_MT_WIFI) += mt_wifi.o`, 产出 `mt_wifi.ko`. 因此 `src/mt_wifi/` 是被它 include 进来的源码库, 没有独立顶层 Makefile, 不构成独立入口.
- `src/mt_wifi/`: 不参与独立编译. 它是 `mt_wifi_ap/Makefile` 的源码库, 通过 `include $(TOP_DIR)/mk/config/config.mk` 与 `include $(TOP_DIR)/mk/obj/*.mk` 十二个 obj 清单参与链接. 里面还有少量工具(`tools/bin2h.c` 等)是编译期 host 工具, 不是目标模块的一部分.
- `src/wlan_hwifi/`: 第二个 Kbuild 入口(迁移完成后). 有独立顶层 Makefile, 产出 `mtk_hwifi.ko`、`mtk_pci.ko`、`mtk_wed.ko`、`connac_if.ko`、各芯片 ko 与各 dbg ko. 机制见 `src/wlan_hwifi/AGENTS.md`.
- `src/bin/`: 不编译. 是固件二进制库(各芯片各 SKU 的 MCU/ROM patch/PHY bin), 由 install 段按配置拷贝到 `lib/firmware/`.
- `src/warp_driver/`: 不编译. 有源码文件若干(条数按 `find src/warp_driver -type f | wc -l` 现取), 没有顶层 Makefile, 不在任何 `M=` 路径上. warp 驱动由独立的 `../warp/` 包编译, 与这份副本无关. 保留它是因为上游 tarball 里就是这样, 删掉会失去与上游比对的能力.

判错: 看到"目录里有 `.c` 文件"就断言"这些文件参与编译"; 看到 `src/mt_wifi/` 没有 Makefile 就断言"它不参与任何编译"(它参与了, 是通过 `mt_wifi_ap/Makefile` 的 include 链); 看到 `src/warp_driver/` 里有一批源码文件就断言"warp 驱动在本包里编"(实际在 `../warp/` 包).

1.3 上游的原始形态是"两个包共用一个构建目录". 上游 `mt_hwifi` 包的 `WIFI_DRIVER_NAME` 被写成 `mt_wifi7`, 于是它的 `PKG_BUILD_DIR` 与本包相同, 靠 `Build/Compile` 末尾 `touch .no_autorebuild` 让第二个包复用第一个包的已解包目录. 本仓库把 tarball 展开成 `src/` 之后, `PKG_SOURCE` 为空, 两个包的 `PKG_BUILD_DIR` 因 `WIFI_DRIVER_NAME` 取值不同而**分裂成两个目录**, 共用机制失效, 磁盘上出现两棵内容相同的树. 这正是"跨树符号依赖"现象的来源: 源码无依赖, 产物有符号依赖, 构建顺序有要求. 详见第 3 节.

判错: 把"跨目录符号依赖"当 MTK 的设计. 它是拆分构建目录引入的副作用. 上游形态下 `wlan_hwifi/Makefile` 里的 `-I$(MTK_WIFI_MAC)/include` 与 `KBUILD_EXTRA_SYMBOLS` 都指向同一个构建目录, 不存在跨目录.

## 2. 编译接线: 三个必须同时看的位置

2.1 `PKG_EXTMOD_SUBDIRS`. 它决定符号收集钩子(`include/kernel.mk` 的 `collect_module_symvers`)遍历哪些子目录. 默认值是 `.`, 即只读包根. 只在本包根下有 `Module.symvers` 时默认值够用; 若 `M=` 指向子目录, 必须显式列出全部子目录, 否则该子目录的导出的符号不进 `symvers/<包名>.symvers`, 对其他包不可见.

判断当前是否完整: 对比 `build_dir/.../symvers/mt_wifi7.symvers` 的行数与该包各 `M=` 目录下 `Module.symvers` 的行数之和. 不相等说明收集端读了错位置.

2.2 `Build/Compile` 里的 `M=` 与 `KBUILD_EXTRA_SYMBOLS`. 两条要点:

- 每个 `M=` 目录产出各自的 `Module.symvers` 在各自的目录下, 不在包根.
- 第二个及之后的 `M=`, 若其模块引用了前一个 `M=` 目录里的导出符号, 必须在命令行显式把它加进 `KBUILD_EXTRA_SYMBOLS`. 写法必须是**字面路径**, 不能用 `$(wildcard)` 包住: recipe 是整段一次性展开的, 展开时同 recipe 前一行刚产出的文件还看不到. 已实测: 同一 recipe 里前一行 `mkdir` 出来的文件, 后一行的 `$(wildcard)` 为空.
- `$(wildcard $(PKG_SYMVERS_DIR)/*.symvers)` 这一段必须保留在 `KBUILD_EXTRA_SYMBOLS` 里, 那是 `include/kernel.mk` 的 `KERNEL_MAKE_FLAGS` 给全局注入的那份, 覆盖掉等于丢掉所有其他包的 symvers.
- 命令行赋值的变量会覆盖 `M=` 目录内 Makefile 的 `+=`, 不是叠加. 已实测. 因此传给 Kbuild 的 `KBUILD_EXTRA_SYMBOLS` 必须是完整清单, 不能指望子目录 Makefile 自己补.

2.3 `patches/` 的路径前缀. `Build/Patch` 的打补丁目录是 `PKG_BUILD_DIR` 根, 不是 `M=` 目录. 因此 patch 里的路径要相对 `PKG_BUILD_DIR` 根写: 改 `mt_wifi/` 下文件的 patch 前缀是 `a/mt_wifi/...`; 改 `wlan_hwifi/` 下文件的 patch 前缀是 `a/wlan_hwifi/...`. 两类前缀在同一个 `patches/` 目录里可以共存, 互不干扰, 应用顺序按文件名排序(无 `series` 文件时).

无 `series` 时按 `ls | sort` 的字典序应用. 因此重编补丁编号时要确认没有两个 patch 改同一个文件的同一区域; 有重叠时顺序会影响结果.

`010-fix-fortify-mcu-wm-restart.patch` 迁自 `../mt_hwifi/patches/`, 出现在本目录是因为它改的 `wlan_hwifi/mcu/mcu_wm.c` 现在由本包编译. 目录里同时存在 `a/mt_wifi/...` 与 `a/wlan_hwifi/...` 两种前缀, 正是"一棵源码树两个 Kbuild 入口"的直接体现. 源码树里 `mcu_wm.c:640` 仍是 `memset(req, 0, sizeof(size))`(补丁前形态), 构建树里才是补丁后形态; 在源码树 grep 不到修正后的写法是正常形态.

2.4 `config.in` 的可见性条件. 本文件首行是 `if PACKAGE_kmod-mt_wifi7`, 末行是 `endif #PACKAGE_kmod-mt_wifi7#`. 类似地每个 `KernelPackage/*/config` 段都 source 一份 `config.in`. 合并外部 `config.in` 内容时, 首行条件与内部条目里的 `depends on PACKAGE_kmod-<某包>` 是两层独立叠加, 可见性由两者取交集. 判错: 只改首行条件, 以为内部条目全部跟着变.

## 3. 跨 `M=` 目录的符号依赖, 用矩阵判断而不是凭印象

3.1 依赖矩阵的取证方法. 对每个 `M=` 目录, 取它产出的每个 ko 的未定义符号清单(`nm -u`), 再逐个查这些符号出现在哪个 `M=` 目录的 `Module.symvers` 里. 只有"跨目录"的那些才需要在 `Build/Compile` 里显式传 symvers. 同目录内多 ko 共享一次 modpost 与同一个 `Module.symvers`, 它们之间的引用不需要任何注入.

3.2 本包的依赖方向已实测为单向: `wlan_hwifi` 的模块引用 `mt_wifi_ap` 的导出, 反向为零. 因此合并后的接线只需在第二个 `M=`, 即 `wlan_hwifi` 那一条, 追加 `mt_wifi_ap` 的 symvers. `mt_wifi_ap` 那一条不需要追加任何东西.

这条结论要每换一个代码基线重做一遍: 用 3.1 的方法, 不要沿用本条描述的绝对值.

3.3 依赖必须在同一次 Kbuild 调用里闭合, 否则整个包编译失败. 这是"一条 `Build/Compile` 里顺序执行两个 `M=`"的强制理由: 若拆成两个独立包的两次 `M=` 调用, 后一个调用能否看到前一个的 symvers 取决于 `symvers/` 目录里有没有对应文件, 而该文件由收集钩子在前一个包编译成功后产出. 这依赖两个包的构建顺序, 是可破坏的; 同一次调用里顺序执行则由 make 的 recipe 行序保证, 不依赖包顺序.

## 4. 本目录的证据陷阱

4.1 `src/` 复制发生在 `STAMP_PREPARED`, 它的 recipe 第一行是删除整个 `PKG_BUILD_DIR`. 因此"改一行源码"的实际行为是全量重编本包, 不是增量. 判断"改了为什么没生效"的顺序: 先看构建树里有没有 `.no_autorebuild`, 再看 stamp 文件时间, 再看包目录文件 mtime.

4.2 `.no_autorebuild` 是一次性语义. 它在第一次编译成功后才被 touch, 所以首次编译不生效, 只在后续编译起作用. 它冻结后即使包目录内容变了也不重新 Prepare, 只重跑编译. 因此"源码改了但构建树里是旧的"在该标记存在时是合法状态, 排查时必须先确认它.

4.3 补丁只在构建树生效. 源码树是未打补丁形态. 在 `src/` 里 grep 不到补丁新增的内容是正常形态, 不是缺陷.

4.4 判"某文件是否参与编译"的最终裁判是构建树里的 `.o` 与 `.o.cmd`, 不是 `src/` 里有没有该 `.c`, 也不是 `obj-m` 清单写了什么. `.o.cmd` 还有第二个用途: 它的依赖清单记着编译器实际打开的每个头文件绝对路径, 这是"某份同名头文件用的是哪一份"的唯一直接证据.

4.5 判"某宏是否生效"的最终裁判是 `.o.cmd` 命令行里的 `-D` 全集, 以及 `include/generated/autoconf.h`. `.config` 是输入, `autoconf.h` 是 Kbuild 预处理后的产物, 两者不等价. `.o.cmd` 依赖清单里形如 `$(wildcard include/config/XXX)` 的行只表示源码引用了该配置, 不表示启用状态.

4.6 本包 `src/` 下有两个嵌套的参考包目录(`src/wlan_hwifi/scripts/hwifi.package/` 与 `src/wlan_hwifi/tools/colgin/wlan_hwifi/`), 各有自己的 Makefile 与 `KernelPackage` 定义. 它们是否进入包扫描由 `include/scan.mk` 的 FILELIST 决定, 规则是 `include/scan.awk` 按路径末段作为键去重, 同键后出现者覆盖先出现者. 因此不能凭"目录里有 Makefile"就断言"这个包会被定义". 判定方法: 用第 2 节的方式直接查 `tmp/info/.files-packageinfo-*` 的 FILELIST 内容, 或 `make packageinfo` 后查包索引里该包名有几个来源.

判错: 看到嵌套目录里有 `config.in` 与 `KernelPackage` 就断言"包名会被定义两次".

## 5. 待验证登记

5.1 合并后的最终接线状态. 已落地并提交(`06369ad1f6` 迁移主体, `38df28a2cd` 三份目录工作准则): `PKG_EXTMOD_SUBDIRS` 显式列出 `mt_wifi_ap wlan_hwifi` 两个 `M=` 子目录, `Build/Compile` 顺序执行两条 `M=` 且第二条带 `mt_wifi_ap` 的字面 symvers 路径, `MTK_HWIFI_C_FLAGS` 改用独立三项清单 `MTK_HWIFI_PKG_KCONFIG`, 20 个 `KernelPackage` 定义从 `../mt_hwifi/` 迁入, `../mt_hwifi/Makefile` 退出包扫描. 编译验证进行中(run 42521777391, 分支 v10.8), 结果未出; 验证判据是真实编译的 modpost 段无 `undefined!` 与 `GPL-incompatible`, 且 `symvers/mt_wifi7.symvers` 行数不少于两个 `M=` 目录 `Module.symvers` 行数的去重并集.

5.2 `../mt_hwifi/files/` 的归属. 该目录当前配置下不参与打包(五处引用门的配置全部 not set). 合并后 `./files/` 的相对基准会从 `../mt_hwifi/` 变成本目录, 而本目录的 `files/` 是完全不同的一组脚本. 处置方式未定, 三种候选各有代价: 保留 `./files/` 并按当前配置登记为永不进入; 改成显式指向 `../mt_hwifi/files/` 的绝对路径; 把 `../mt_hwifi/files/` 的全部二进制搬进本目录. 该目录的规模按 `find ../mt_hwifi/files -mindepth 1 -maxdepth 1 -type d` 与 `du -sb ../mt_hwifi/files` 现取, 不写死.

5.3 两个 `M=` 顺序执行的并行性. 两条 `M=` 是同一 recipe 里的两行, 串行. 每一条内部的并行度由 `$(PKG_JOBS)` 决定. 合并后单包编译时间是否显著变长, 未实测.

## 6. 交付要求

6.1 任何"编译已通过"的声明必须附: 编译日志里 modpost 段无 `undefined!` 与 `GPL-incompatible`; 各 `symvers/*.symvers` 的行数; 构建树里目标 ko 的 mtime.

6.2 任何"两份副本已同步"的声明必须附 `diff -rq` 或 `sha256sum` 的当次输出.

6.3 结论要写清触发面: 这个行为或缺陷在什么条件下触发, 当前 `.config` 与当前构建是否触发. 追不到宏传递链时标待验证, 不冒充本构建缺陷.

6.4 数值与清单只出现在交付产物里, 不进本文件. 本文件只写机制.
