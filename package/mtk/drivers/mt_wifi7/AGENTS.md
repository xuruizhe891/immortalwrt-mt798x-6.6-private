# mt_wifi7 目录工作准则

> 本文件只放"进场时不带上就会系统性走错"的内容. 通用方法论在 0802 文档保管仓(`/mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353`)的 `docs/SYSTEM.md` 与 `docs/01-rules.md`. 0802 是另一个 git 仓库, 本仓(798x)根目录下没有 `docs/`, 不要在本仓找这两个文件.
> 本文件不写会随代码基线与 `.config` 变化的值（文件条数、符号条数、行号）。需要时按第 2 节现取。
> 下游目录(源码子目录)的机制见 `src/wlan_hwifi/AGENTS.md`; 已合并退出扫描的旧包历史形态见 `../mt_hwifi/AGENTS.md`.

## 1. 结构认知: 一棵源码树, 多个 Kbuild 入口, 一个 OpenWrt 包

1.1 本目录是 OpenWrt 内核包, `PKG_NAME` 为 `mt_wifi7`, `PKG_BUILD_DIR` 为 `$(KERNEL_BUILD_DIR)/mt_wifi7`. 它的 `src/` 是完整的 MTK 无线驱动源码树, 提交进 git, `PKG_SOURCE` 为空, 因此源码准备方式是 `include/package-defaults.mk` 的 `Build/Prepare/Default`: 把 `src/` 整份复制进 `PKG_BUILD_DIR`, 然后打 `patches/`.

1.2 `src/` 下六个子目录, 按"是否参与编译"分四类. 每一条都要按第 2 节当次确认, 不要凭目录名推测:

- `src/mt_wifi_ap/`: 现役的 Kbuild 入口. 目录里只有 `Makefile` 一个文件, 它靠 `TOP_DIR := ../mt_wifi` 把 `src/mt_wifi/` 的全部源码组织进 `obj-$(CONFIG_MT_WIFI) += mt_wifi.o`, 产出 `mt_wifi.ko`. 因此 `src/mt_wifi/` 是被它 include 进来的源码库, 没有独立顶层 Makefile, 不构成独立入口.
- `src/mt_wifi/`: 不参与独立编译. 它是 `mt_wifi_ap/Makefile` 的源码库, 通过 `include $(TOP_DIR)/mk/config/config.mk` 与逐条 `include $(TOP_DIR)/mk/obj/<名字>.mk` 参与链接(条目数量与名字按 `grep -n 'mk/obj' mt_wifi_ap/Makefile` 与 `ls -1 mk/obj/` 现取; 两个命令的结果不必相等 —— 目录里可能有一件不被该入口引用). 里面还有少量工具(`tools/bin2h.c` 等)是编译期 host 工具, 不是目标模块的一部分.
- `src/wlan_hwifi/`: 第二个 Kbuild 入口(迁移完成后). 有独立顶层 Makefile, 产出 `mtk_hwifi.ko`、`mtk_pci.ko`、`mtk_wed.ko`、`connac_if.ko`、各芯片 ko 与各 dbg ko. 机制见 `src/wlan_hwifi/AGENTS.md`.
  **序的声明**: 本文件用两个不同的序, 不要混读. 「第 N 个 Kbuild 入口」按"包内有独立顶层 Makefile 的子目录"计数; 「第 N 条 `M=`」按 `Build/Compile` 里 recipe 的执行顺序计数(`wifi_osal` → `mt_wifi_ap` → `warp_driver/warp` → `wlan_hwifi`, 位置 `mt_wifi7/Makefile:1005`/`:1012`/`:1021`/`:1029`). **本目录是第二个入口、第四条 `M=`.**
- `src/wifi_osal/`: 第三个 Kbuild 入口(按入口序; 按 `M=` 序是第一条, `mt_wifi7/Makefile:1005`). 产出 `mt_wifi_osal.ko`, 是 20250613 的 OS 抽象层; 先于其余入口编译, 符号被 `mt_wifi_ap` 与 `wlan_hwifi` 引用(见 2.2 与 3.2).
- `src/bin/`: 不编译. 是固件二进制库(各芯片各 SKU 的 MCU/ROM patch/PHY bin), 由 install 段按配置复制到 `lib/firmware/`.
- `src/warp_driver/warp/`: 第四个 Kbuild 入口(按入口序; 按 `M=` 序在 `mt_wifi_ap` 之后、`wlan_hwifi` 之前, 位置用 `grep -n 'M=' mt_wifi7/Makefile` 现取). warp 驱动自 ECR-v11-054 迁入本包(源码为本包树内副本), 产出 `mtk_warp.ko` 与 WOCPU 三件 bin. 符号依赖(取证方法见 3.1): 它的导出被 `wlan_hwifi` 的 `mtk_wed.ko` 引用(数目用 `nm -u` 与 `warp_driver/warp/Module.symvers` 取交集现取), 自身只引用内核侧符号; 因此它编译在 `wlan_hwifi` 之前, 不是"与其前入口无符号依赖". `../warp/` 独立包退出包扫描.

判错: 看到"目录里有 `.c` 文件"就断言"这些文件参与编译"; 看到 `src/mt_wifi/` 没有 Makefile 就断言"它不参与任何编译"(它参与了, 是通过 `mt_wifi_ap/Makefile` 的 include 链); 沿用"warp 由 `../warp/` 包编译、本包副本不编"的旧描述(自 ECR-v11-054 起, `src/warp_driver/warp/` 是 warp 的 `M=` 编译源, 位置用 `grep -n 'M=' mt_wifi7/Makefile` 现取).

1.3 上游的原始形态是"两个包共用一个构建目录". 上游 `mt_hwifi` 包的 `WIFI_DRIVER_NAME` 被写成 `mt_wifi7`, 于是它的 `PKG_BUILD_DIR` 与本包相同, 靠 `Build/Compile` 末尾 `touch .no_autorebuild` 让第二个包复用第一个包的已解包目录. 本仓库把 tarball 展开成 `src/` 之后, `PKG_SOURCE` 为空, 两个包的 `PKG_BUILD_DIR` 因 `WIFI_DRIVER_NAME` 取值不同而**分裂成两个目录**, 共用机制失效, 磁盘上出现两棵内容相同的树. 这正是"跨树符号依赖"现象的来源: 源码无依赖, 产物有符号依赖, 构建顺序有要求. 详见第 3 节.

判错: 把"跨目录符号依赖"当 MTK 的设计. 它是拆分构建目录引入的副作用. 上游形态下 `wlan_hwifi/Makefile` 里的 `-I$(MTK_WIFI_MAC)/include` 与 `KBUILD_EXTRA_SYMBOLS` 都指向同一个构建目录, 不存在跨目录.

## 2. 编译配置: 三个必须同时看的位置

2.1 `PKG_EXTMOD_SUBDIRS`. 它决定符号收集钩子(`include/kernel.mk` 的 `collect_module_symvers`)遍历哪些子目录. 默认值是 `.`, 即只读包根. 只在本包根下有 `Module.symvers` 时默认值够用; 若 `M=` 指向子目录, 必须显式列出全部子目录, 否则该子目录的导出的符号不进 `symvers/<包名>.symvers`, 对其他包不可见.

判断当前是否完整: 对比 `build_dir/.../symvers/mt_wifi7.symvers` 的行数与该包各 `M=` 目录下 `Module.symvers` 的行数之和. 不相等说明收集端读了错位置.

2.2 `Build/Compile` 里的四条 `M=` 与 `KBUILD_EXTRA_SYMBOLS`. 顺序固定: 先 `wifi_osal`, 再 `mt_wifi_ap`, 再 `warp_driver/warp`, 最后 `wlan_hwifi`. 要点:

- 每个 `M=` 目录产出各自的 `Module.symvers` 在各自的目录下, 不在包根; recipe 末尾把 `mt_wifi_ap/Module.symvers` 复制一份到包根.
- `KBUILD_EXTRA_SYMBOLS` 按"引用谁带谁"组装, 当前形态: 第一条(wifi_osal)不带该变量; 第二条带全局段加 wifi_osal 字面路径; 第三条(warp)只带全局段, 它引用内核侧符号, 不引用前两条与第四条(wlan_hwifi)的导出; 第四条(wlan_hwifi)带全局段加 wifi_osal、mt_wifi_ap 与 warp_driver/warp 三条字面路径(取证方法见 3.1: 缺 warp 路径时 mtk_wed.ko 的 warp 符号报 undefined). 改动依赖关系后按第 3 节方法重新取证, 不沿用本句.
- 字面路径不能用 `$(wildcard)` 包住: recipe 是整段一次性展开的, 展开时同 recipe 前一行刚产出的文件还看不到. 已实测: 同一 recipe 里前一行 `mkdir` 出来的文件, 后一行的 `$(wildcard)` 为空.
- 全局段 `$(wildcard $(PKG_SYMVERS_DIR)/*.symvers)` 必须保留, 那是 `include/kernel.mk` 的 `KERNEL_MAKE_FLAGS` 给全局注入的其余包符号, 覆盖掉等于丢掉所有其他包的 symvers; 第二、四条须对该段 `filter-out` 本包自己的 `mt_wifi7.symvers`, 否则收集文件与字面路径对同一符号读两遍, modpost 报 exported twice; 第三条(warp)不带字面路径, 无重复, 不 filter.
- 命令行赋值的变量会覆盖 `M=` 目录内 Makefile 的 `+=`, 不是叠加. 已实测. 因此传给 Kbuild 的 `KBUILD_EXTRA_SYMBOLS` 必须是完整清单, 不能指望子目录 Makefile 自己补.
- 配置宏经命令行传入, 分三条通道: 第二条带 `foreach` 把包内 `CONFIG_MTK_WIFI7_*` 键展开为 `CONFIG_x=value`, 第三条(warp)带 `foreach` 把 `.config` 顶层 `CONFIG_*` 键展开, 第四条(wlan_hwifi)经 `MTK_HWIFI_C_FLAGS` 独立清单展开; 命令行赋值优先于 makefile 赋值, 所以源码 Makefile 里的同名赋值会被压过. 第一条不传 `foreach`, 其宏面由其目录内机制决定.

2.3 `patches/` 的路径前缀. `Build/Patch` 的打补丁目录是 `PKG_BUILD_DIR` 根, 不是 `M=` 目录. 因此 patch 里的路径要相对 `PKG_BUILD_DIR` 根写: 改 `mt_wifi/` 下文件的 patch 前缀是 `a/mt_wifi/...`; 改 `wlan_hwifi/` 下文件的 patch 前缀是 `a/wlan_hwifi/...`. 两类前缀在同一个 `patches/` 目录里可以共存, 互不干扰, 应用顺序按文件名排序(无 `series` 文件时).

无 `series` 时按 `ls | sort` 的字典序应用. 因此重编补丁编号时要确认没有两个 patch 改同一个文件的同一区域; 有重叠时顺序会影响结果.

`patches/` 里现存补丁的前缀形态：本目录 2026-11-26 实测只剩 `972-fix-PeerProbeReqSanity.patch` 一件，它的三个 `+++` 行都是 `b/mt_wifi/...`（改 `mt_wifi/` 下文件）。历史上一度同时存在 `a/mt_wifi/...` 与 `a/wlan_hwifi/...` 两种前缀（如已删除的 `010-fix-fortify-mcu-wm-restart.patch` 改 `wlan_hwifi/mcu/mcu_wm.c`），那正是"一棵源码树两个 Kbuild 入口"的体现。判断当前形态不要凭本句：用 `grep -n '^+++' patches/*.patch` 现取。

`010-fix-fortify-mcu-wm-restart.patch` 的处置已经终结：`ECR-v11-043`（提交 `8f637fe5fa`，2026-11-22）把它的唯一 hunk 并入源码后删除了补丁文件。源码树 `wlan_hwifi/mcu/mcu_wm.c:640-643` 是 `/* ECR-v11-043: 来源 010-fix-fortify-mcu-wm-restart.patch ... */` 四行注释，`:644` 已是修正后的 `memset(req, 0, size)`、`:645` 是 `memcpy((u8 *)req + sizeof(*req), &tag, sizeof(tag))`。因此**"在源码树 grep 不到修正后的写法"这条判据已失效**——现在源码树与构建树在这一处形态相同，判据改为比对两侧该函数的 md5 或逐行文本。

2.4 `config.in` 的可见性条件. 本文件首行是 `if PACKAGE_kmod-mt_wifi7`, 末行是 `endif #PACKAGE_kmod-mt_wifi7#`. 类似地每个 `KernelPackage/*/config` 段都 source 一份 `config.in`. 合并外部 `config.in` 内容时, 首行条件与内部条目里的 `depends on PACKAGE_kmod-<某包>` 是两层独立叠加, 可见性由两者取交集. 判错: 只改首行条件, 以为内部条目全部跟着变.

**末尾是两层嵌套，不是一层**：末尾两个 `endif` 分别配对 `PACKAGE_kmod-mt_hwifi` 与 `PACKAGE_kmod-mt_wifi7`（行号用 `grep -n 'endif'` 现取）。所以 `mt_hwifi` 的条目在本文件里也受 `PACKAGE_kmod-mt_hwifi` 这一层条件控制。改动本文件末尾的 `endif` 之前先确认这两层都在。

## 3. 跨 `M=` 目录的符号依赖, 用矩阵判断而不是凭印象

3.1 依赖矩阵的取证方法. 对每个 `M=` 目录, 取它产出的每个 ko 的未定义符号清单(`nm -u`), 再逐个查这些符号出现在哪个 `M=` 目录的 `Module.symvers` 里. 只有"跨目录"的那些才需要在 `Build/Compile` 里显式传 symvers. 同目录内多 ko 共享一次 modpost 与同一个 `Module.symvers`, 它们之间的引用不需要任何注入.

3.2 本包的依赖方向(取证方法见 3.1): `mt_wifi_ap` 与 `wlan_hwifi` 引用 `wifi_osal` 的导出, `wlan_hwifi` 还引用 `mt_wifi_ap` 与 `warp` 的导出(`mtk_wed.ko` 引用 warp 的导出), `warp` 只引用内核侧符号; `wifi_osal` 与 `warp` 不引用其余入口的导出. 因此 KBUILD_EXTRA_SYMBOLS 的形态是第二条带 wifi_osal 的 symvers、第四条带 wifi_osal 加 mt_wifi_ap 加 warp 的 symvers、第三条(warp)只带全局段. 早期版本曾记录"warp 与前三条互不引用", 那是 warp 迁入前(独立包经全局 symvers 供给)的形态, 已被实测推翻.

这条结论要每换一个代码基线重做一遍: 用 3.1 的方法, 不要沿用本条描述的绝对值.

3.3 依赖必须在同一次 Kbuild 调用里解析完整, 否则整个包编译失败. 这是"一条 `Build/Compile` 里顺序执行多个 `M=`"的强制理由: 若拆成两个独立包的两次 `M=` 调用, 后一个调用能否看到前一个的 symvers 取决于 `symvers/` 目录里有没有对应文件, 而该文件由收集钩子在前一个包编译成功后产出. 这依赖两个包的构建顺序, 是可破坏的; 同一次调用里顺序执行则由 make 的 recipe 行序保证, 不依赖包顺序.

## 4. 本目录的证据陷阱

4.1 `src/` 复制发生在 `STAMP_PREPARED`, 它的 recipe 第一行是删除整个 `PKG_BUILD_DIR`. 因此"改一行源码"的实际行为是全量重编本包, 不是增量. 判断"改了为什么没生效"的顺序: 先看构建树里有没有 `.no_autorebuild`, 再看 stamp 文件时间, 再看包目录文件 mtime.

4.2 `.no_autorebuild` 是一次性语义. 它在第一次编译成功后才被 touch, 所以首次编译不生效, 只在后续编译起作用. 它冻结后即使包目录内容变了也不重新 Prepare, 只重跑编译. 因此"源码改了但构建树里是旧的"在该标记存在时是合法状态, 排查时必须先确认它.

4.3 补丁只在构建树生效. 源码树是未打补丁形态. 在 `src/` 里 grep 不到补丁新增的内容是正常形态, 不是缺陷.

2026-11-26 实测的对照方法（`972-fix-PeerProbeReqSanity.patch` 的三个 hunk）: 补丁新增的独有变量 `ie_scan`(hunk 1) 在源码树 `cmm_sanity.c` 零命中、在构建树同一文件 5 处命中; 补丁新增的注释 `some clients place vendor IEs first` 源码树 0、构建树 1; hunk 2 的 `DBG_LVL_WARN` 在构建树 `fsm_sync.c` 1 处。**判据必须取补丁里才出现的字符串**（新增的变量名或注释），不要用"某函数名在源码树有就说明补丁已打"这种判法——函数名在两侧都有, 区分不了打没打补丁。

4.4 判"某文件是否参与编译"的最终判据是构建树里的 `.o` 与 `.o.cmd`, 不是 `src/` 里有没有该 `.c`, 也不是 `obj-m` 清单写了什么. `.o.cmd` 还有第二个用途: 它的依赖清单记着编译器实际打开的每个头文件绝对路径, 这是"某份同名头文件用的是哪一份"的唯一直接证据.

4.5 判"某宏是否生效"的最终判据是 `.o.cmd` 命令行里的 `-D` 全集, 以及**构建树**的 `include/generated/autoconf.h`(`build_dir/<target>/linux-<board>_<subtarget>/linux-<版本>/include/generated/autoconf.h`; 源码树里没有这个文件). `.config` 是输入, `autoconf.h` 是 Kbuild 预处理后的产物, 两者不等价. `.o.cmd` 依赖清单里形如 `$(wildcard include/config/XXX)` 的行只表示源码引用了该配置, 不表示启用状态.

4.6 本包 `src/` 下有两个嵌套的参考包目录(`src/wlan_hwifi/scripts/hwifi.package/` 与 `src/wlan_hwifi/tools/colgin/wlan_hwifi/`), 各有自己的 Makefile 与 `KernelPackage` 定义. 它们是否进入包扫描由 `include/scan.mk` 的 FILELIST 决定, 规则是 `include/scan.awk` 按路径末段作为键去重, 同键后出现者覆盖先出现者. 因此不能凭"目录里有 Makefile"就断言"这个包会被定义". 判定方法: 用第 2 节的方式直接查 `tmp/info/.files-packageinfo-*` 的 FILELIST 内容, 或 `make packageinfo` 后查包索引里该包名有几个来源.

判错: 看到嵌套目录里有 `config.in` 与 `KernelPackage` 就断言"包名会被定义两次".

4.7 命令消息的所有权: 分配一处, 消费一处, 释放分两级.

分配: `AndesAllocCmdMsgGe`(`src/mt_wifi/chip/mcu/andes_core.c`)同时分配 `net_pkt` 与 `msg`, 并让两者互指(`msg->net_pkt` 指向 skb, skb 的 CB 反向指向 msg). 三个分配入口 `AndesAllocCmdMsg`、`AndesAllocUniCmdMsg` 与 `MtAndesAllocCmdMsg` 最终都落到这里(经 `hif_mcu_alloc_msg` → `ops->mcu_alloc_msg` 或 `AndesAllocCmdMsgGe`).

消费: 正常发送路径是 `chip_cmd_tx`(`src/mt_wifi/hw_ctrl/cmm_chip.c`) → `ops->MtCmdTx` → `AndesSendCmdMsg`(`src/mt_wifi/hw_ctrl/hdev_ctrl.c`) → `hdev_ops->mcu_tx` → `hwifi_mcu_tx`(`src/mt_wifi/hw_ctrl/hwifi_main.c`). 最后一环在成功与失败两条路径都先 `RTMPFreeNdisPacket(ad, msg->net_pkt)` 再 `AndesFreeCmdMsg(msg)`. 因此整条正常路径的约定是"发送函数消费 msg, 调用方交出去之后不再持有".

释放分两级: `AndesFreeCmdMsg` 只放 `retry_pkt` 与 msg 自身, **不碰 `msg->net_pkt`**; `AndesForceFreeCmdMsg` 才同时放 `net_pkt` 与 msg. 推论三条:
- 在"发送函数未接手"的失败分支(发送钩子未注册、非法上下文、错误恢复期)里, 必须用 Force 变体, 否则 `net_pkt` 无人释放;
- 在 `hwifi_mcu_tx` 已消费之后再补一次 Force 是 double free;
- 走 `call_fw_cmd_notifieriers` 的替代路径(经 notify chain 交 `warp_msg_send_cmd` 复制载荷)不接管 `net_pkt`, 调用方必须自己先 `RTMPFreeNdisPacket` 再 `AndesFreeCmdMsg`.

判错: 看到 `AndesFreeCmdMsg` 就以为消息已彻底释放; 或看到某处补了 `RTMPFreeNdisPacket` 就断言 double free —— 必须先确认那条路径有没有经过 `hwifi_mcu_tx`.

4.8 表项取用: `entry_get` 不判越界, 判据必须自己加.

`entry_get`(`src/mt_wifi/common/mgmt/mgmt_entrytb.c`)只做 `&mac_ad->MacTab->Content[wcid]`, 既不做范围判定, 也不返回可判空的引用语义 —— 越界时它照样返回一个越界地址. `Content` 的分配长度在 `entry_table_init` 里取 `PD_GET_HW_WTBL_MAX(physical_dev)`, 与 `IS_WCID_VALID` 用的 `WTBL_MAX_NUM` 同源, 所以这条判据与数组实际长度一致, 不是估算.

**行号必须标树别**：该文件在构建树与源码树各有一份。两份的形态要当次核（`md5sum` 两侧对比），不要假定相同也不要假定不同。判"哪一份是当次编译输入"用构建树，判"当前源码形态"用源码树；引用行号前用 `grep -n` 现取。

2026-11-26 实测（复跑入口）：两份 `wc -l` 都是 4744、`md5sum` 都是 `537d9b9a6b2f382c4a3a976552d76dc9`、`SecConfig.auth_algo = 0` 在两侧都是 `:1171`。

两个判据的覆盖范围不同, 不能互相替代: `IS_WCID_VALID` 判的是总表项数(`WTBL_MAX_NUM` → `PD_GET_HW_WTBL_MAX`), `VALID_UCAST_ENTRY_WCID` 判的是 ucast 段项数(`GET_MAX_UCAST_NUM` → `PD_GET_HW_UCAST_WTBL_MAX`). 两者的数值来自 `chip_cap` 里两个不同字段(`wtbl_max_entries` 与 `wtbl_ucast_entries`), 都由 `hc_set_chip_wtbl_num`(`src/mt_wifi/hw_ctrl/hdev_ctrl.c`)的两个形参分别写入; 本构建的写入点是 `src/mt_wifi/chip/mt7992/mt7992.c` 的 mactbl 调整函数, 其中 `max` 形参来自 `get_max_uwtbl_num(hw, TRUE)`(含 bcast 段)、`ucast` 形参来自同一函数的 `FALSE` 分支(纯 unicast 段). 需要哪一层由用途决定 —— 走 BC/MC 段的逻辑必须用总表判据, 只处理单播 STA 的逻辑用 ucast 判据 —— 但**任何从固件事件、ATE 命令或上层命令拿到的 wcid 在使用前必须自己判**, 因为整条链上的上游入口未必判过.

判错: 看到 `entry_get` 之后有判空就以为越界被挡住 —— `entry_get` 返回的是 `&Content[wcid]` 的地址, 只要 `Content` 非空就不会是空指针, 那个判空判的是别的字段(`AsicUpdateBASession` 里 `mac_entry && mac_entry->wdev` 判的实际是 `wdev`); 以为同一调用链上某一侧的早退覆盖了对侧 —— `AsicUpdateBASession` 里 `archUpdateBASession` 与 `archUpdateStaRecBa` 是两条并列路径, 一侧内部的 `Tid > 7` 早退挡不住另一侧.

4.9 同名 `.o.cmd` 有多份, 取命令行必须按 `M=` 目录精确取.

同一份源文件在构建树里可能对应多个 `.o.cmd`: 同一个芯片文件可在 `wlan_hwifi/`、`wlan_hwifi/chips/<chip>/` 与 `mt_wifi/chip/<chip>/` 三处各有编译单元. 用 `.o.cmd` 的编译命令行做 `-fsyntax-only` 或 `-E -dM` 时取错副本, 会拿到不同的 `-D` 宏面与 `-I` 顺序, 结论随之失效.

判定方法: 先 `find <构建树>/mt_wifi7 -name '<目标>.o.cmd'` 列出同名文件的全部路径, 再按上层包 `Build/Compile` 的四条 `M=` 顺序(见第 2.2 节)确定目标源码树路径属于哪一条, 取那一条目录下的副本. 不要用"文件名唯一"的假设直接取第一份.

4.10 `RTMP_CHIP_OP` 的成员分三类, 判"某回调是否为 NULL"之前必须先判它在不在结构体里.

`RTMP_CHIP_OP`(`src/mt_wifi/include/hw_ctrl/cmm_chip.h`)的成员声明散落在几十组条件编译块里. 同一份源码文本, 在不同 `-D` 面下结构体的字段集合不同. 因此"某成员是否为空"这个问题实际有三个分支, 必须依次判:

1. **该成员在本构建的结构体里存在吗** —— 看声明处的 `#if` / `#ifdef` 栈, 用目标编译单元 `.o.cmd` 的 `-D` 全集(或 `autoconf.h`)判定. 条件不成立时, 结构体里根本没有该字段, 任何"是否为 NULL"的判断都无意义; 而且源码里给它的赋值语句会在预处理阶段被删除, 所以"源码里能看到赋值"不构成它存在的证据.
2. **它在源码里有非 NULL 的赋值点吗** —— 注意赋值的指针名不止一个: 芯片绑定函数写 `chip_op->成员 = ...`, 而 `eeprom.c` 按 E2P 类型写 `pChipOps->成员 = ...`, `mcu.c` 的 MCU 挂钩写 `pChipOps->成员 = ...`, `hwifi_main.c` 与 `warp_proxy.c` 也各有赋值. 只扫一个文件名会漏掉其它入口.
3. **那个赋值函数真的被调用吗** —— 有赋值点不等于运行时非 NULL. 结构体是零初始化的静态实例(`static struct _RTMP_CHIP_OP ... = { 0 }`), 赋值函数若从未被调用, 成员仍是零.

判错: 看到源码里 `chip_op->成员 = NULL` 就断言"该芯片不支持该功能"(它可能是上游显式置空, 见第 4.11 条); 看到某成员被赋值就断言"运行期可用"(赋值函数可能没有调用点, 见第 4.11 条); 把"全树零赋值"直接当成"本构建为 NULL"(条件不成立时该成员根本不在结构体里).

消费侧的既有形态是安全的: 调用这批回调的宏(`cmm_chip.h` 里那批 `RTMP_CHIP_*` 与 `MCU_CTRL_*`)普遍写成 `if (ops && ops->成员 != NULL)` 或 `if (ops->成员)`, 因此缺失的成员表现为"跳过"而不是崩溃. 判"某功能缺失"时要说清是哪一层缺失(结构体没有 / 结构体有但为 NULL / 有值但入口未接), 三者处置不同.

4.11 名字像 Hook 的函数, 先查调用点再信它的作用.

本目录有实例: `src/mt_wifi/chip/mcu/mcu.c` 的 `ChipOpsMCUHook` 给 `RTMP_CHIP_OP` 的 **5 个**成员赋了非 NULL 实现(`FwInit`、`FwExit`、`MtCmdTx`、`MCUCtrlInit`、`MCUCtrlExit`, 赋值行 `mcu.c:48-52`), 而在 `src/` 全树**没有调用点** —— `grep -rn 'ChipOpsMCUHook' src/` 只命中定义(`mcu.c:43`)与声明(`mcu.h:70`)两行. 后果: 其中四个 MCU 成员(`FwInit`、`FwExit`、`MCUCtrlInit`、`MCUCtrlExit`)运行期仍为零初始化; **`MtCmdTx` 不受影响**, 它另有三个芯片侧的独立赋值点(`chip/mt7992/mt7992.c:13483`、`chip/mt7993/mt7993.c:13125`、`chip/mt7990/mt7990.c:12858`, 均赋 `MtCmdSendMsg`), 消费点在 `hw_ctrl/cmm_chip.c:57-58` 且带判空. 判「某成员是否零初始化」必须逐个查它的全部赋值点, 不能因为共用同一个赋值函数就一起判.

这四条的消费面要分开看, 不能笼统说"消费点全不可达": `FwInit` 的消费链起点 `WfMcuSysInit` 与 `FwExit` 的起点 `WfMcuSysExit` 在 `src` 全树**零调用点**(只有定义与 `hw_init.h` 里的声明); `MCUCtrlExit` 经 `MCUSysExit` ← `WfMcuSysExit` 同样不可达; **但 `MCUCtrlInit` 有一个在用路径** —— `src/mt_wifi/common/mlme.c:4820` 调 `MTMlmeLpExit`(该函数在 `#ifdef RTMP_MAC_PCI` 内, 定义 `hw_ctrl/cmm_chip_mt.c:106`), 其函数体首句(`:112`)就是 `MCU_CTRL_INIT(pAd)`; `MCU_CTRL_INIT` 宏定义在 `include/hw_ctrl/cmm_chip.h:1490`. 该路径存在, 只是成员为 NULL 所以在判空处跳过.

判错: 看到 `pChipOps->FwInit = hif_mcu_fw_init` 这样的赋值就断言"固件下载入口已挂上". 正确的判法三步: 赋值点是否存在、赋值所在函数是否有调用点、消费点是否带判空. 第一与第二条都成立才算挂上; 只有第一条时, 结论是"源码写了、运行期没接".

同类风险面还有一批: 本目录大量函数只在旧基线`../mt_hwifi/src/` 里被调用(那棵树已退出编译), 或只在 `plug_in/` 的注释掉的 `obj-` 行里被引用. 判"某函数在本构建起作用"的最终依据是产物: 该函数所在 `.o` 存在, 且调用它的函数也在产物的调用链上, 不是源码里有调用语句.

4.12 同一份 EEPROM 镜像里可能有两套偏移: 驱动宏指向的一段与文档分析的一段不是同一段.

本目录有实例: `mt_wifi/include/chip/mt7992.h` 的四个 EEPROM 偏移宏(`:172-175`: `TSSI_CAL_2G_EEPROM_OFST 0x308`、`TSSI_CAL_5G_EEPROM_OFST 0x380`、`TX_DNL_CAL_EEPROM_OFST 0xAFC`、`RX_GAIN_CAL_EEPROM_OFST 0x1830`; 尺寸 `:168-169`: `TSSI_CAL_2G_SIZE (9*4)`、`TSSI_CAL_5G_SIZE (48*4)`)分别是 TSSI 2G、TSSI 5G、TX_DNL、RX Gain 四区的起点; 而 `docs/06-device/0697`(0802 仓)分析的 TSSI 温度补偿区、per-channel delta、per-rate TX delta、per-chain gain 四区用的是另一组偏移. 用本机 factory 镜像逐段核对(2026-11-26 复跑, 镜像 `tmp/历史包/9.10/ImmortalWrt.mtd2.factory.bin` 4194304 字节 md5 `dbe337fb74c7d9e06ca8abe01159c09b`): **驱动宏指向的 TSSI 2G(0x308, 36 字节)、TSSI 5G(0x380, 192 字节)、RX Gain(0x1830, 64 字节)三区非零字节数都是 0**; `TX_DNL`(0xAFC, 632 字节)非零 12; 0697 那组四区非零数分别是 146/230、172/176、38/256、618/692. 复跑脚本 `/tmp/20261126-94-eeprom-offset-check.py`(非永久保留; 重建方法: 按本节列出的偏移与尺寸切段统计非零字节). 完整数值见 0802 的 `docs/06-device/0697` 十三节与 `tmp/ai-sessions/20261118-源码问题处理底稿.md` 第十三节, 本文件按第 6.4 节不展开.

这意味着两件事必须分开取证, 不能相互替代:
- "驱动宏写的是哪个偏移" —— 看头文件的宏定义, 是源码事实;
- "该偏移在实物镜像里有没有数据" —— 要看镜像, 是实物事实.

判错: 用文档里的偏移去反推驱动行为, 或用驱动宏的偏移去断言"该区未校准". 判"某校准区是否被 host 使用"要三步: 宏偏移是多少、谁把 `EEPROMImage + 该偏移` 赋给指针、该指针的消费点在不在业务路径. 本目录的 `TxDnlCal`/`TssiCal2G`/`TssiCal5G`/`RXGainCal` 四个指针在 `mt7992_prek_preinit` 建立, 消费点只在 ATE 服务路径(`net_adaption_logan.c` 与 `operation_logan.c`); 有真实 host 发送路径的是 PreCal 与 TxDPD 两区(经 `UniCmdSetPreCalSetResult` 复制进命令载荷发给固件).

4.13 EEPROM 提取与 MAC 分配的链路形态(e2p 文件从哪来、MAC 由谁给).

e2p 文件(`/lib/firmware/e2p`)在本仓**只有一个生效的生成脚本**：`files/wifi_e2p.init`（装成 `/etc/init.d/wifi_e2p`，`START=07`）。`files/` 下另有一件 `wifi_e2p_sdb.init`，只在 `CONFIG_MTK_WIFI7_SEL_DUAL_BAND_SUPPORT=y` 时覆盖安装（`Makefile:1117-1121`），本构建该选项 `is not set`（`.config:5634`），故不生效。判据：`find package -name 'wifi_e2p*'`、`grep -n 'wifi_e2p' mt_wifi7/Makefile`、`grep -n 'CONFIG_MTK_WIFI7_SEL_DUAL_BAND_SUPPORT' .config` 三个命令当次取；`85_wifi_e2p` 与 `10-mt7992-e2p` 这两个文件名在代码面（`package/`、`target/` 下除本文件外的全部文件）零命中（2026-11-26 实测）。复跑命令要把本文件排除在外 —— 本句本身就含这两个名字，`grep -rn` 全仓会命中本行，那是自指不是证据。`ECR-v11-036`（`dd157847b3`）的提交说明写明初版三件合并成这一件及依据（`START=07` 早于 boot 的 `START=10`，WiFi 模块由 boot 里的 `/sbin/kmodloader` 触发，故 e2p 在驱动起来之前已就位）。

提取公式是 `head -c (offset+size)` 按字节读 factory 分区，offset/size 取自 `l1profile.dat` 的 `INDEX0_EEPROM_name`/`_offset`/`_size`（缺省 `e2p`/`0x0`/`0x15c800`），带尺寸校验（短读即删 `$FW.tmp` 不交付）。

本构建 `-DPROPRIETARY_DRIVER_SUPPORT` 成立——来源是 `src/mt_wifi/mk/config/config.mk:61` 的 `WFLAGS += -DMT_WIFI_MODULE -DPROPRIETARY_DRIVER_SUPPORT`（无条件），产物证据是 `hw_ctrl/.ee_flash.o.cmd` 命令行里该宏命中 1 次。因此 `ee_flash.c` 走 `flash_bin_read`（`:37` 定义、`:60` 绑定 `flash_read`）读 e2p 文件填充 EEPROMImage，不读 MTD（`:103` 的 `ra_mtd_read_nm` 分支在 `#ifdef` 内被预处理删除）。

WiFi MAC **不经 e2p 补写**(历史: 早期版本曾向 e2p 0x04/0x0a 写 MAC, 实现写成十六进制文本而非字节, 写坏 MAC 致 rai0 起不来, 后整块撤销). 正解是 dat 链路: `02_network` 从 factory 0x1e001c 提取真 MAC 写 dat 的 `MacAddress_Default`, `mtwifi_cfg` 转写为 `MacAddress`, 驱动侧 `NICReadEEPROMParameters`(`eeprom.c:490`)三级覆盖——dat 的 MacAddress 优先(`bLocalAdminMAC` 置位, `eeprom.c:567`)→ 模块参数 → EEPROM 0x04/0x0a 回退(该两位是 MTK 模板默认值, 产线未覆写).

**两个机型的 MAC 偏移不同, 不可互抄**: 7230 是 band0=label+2、band1=label+3(网口占 +0/+1); 7299 才是 +0/+2. `MAC_ADDR_ADJACENT_CHK`(**配置面无条件开**: `src/mt_wifi/mk/config/config_ap.mk` 的 `WFLAGS += -DMAC_ADDR_ADJACENT_CHK`, 不受任何 `ifeq` 条件控制; 产物证据 `hw_ctrl/.eeprom.o.cmd` 命令行里该宏存在)在最高 band 初始化末尾比较相邻 band MAC 末字节高 4 位, 相同即打印告警(`eeprom.c` 的 `#ifdef MAC_ADDR_ADJACENT_CHK` 块, 行号现取)——两 band 的 MAC 由 label 加连续值派生时该告警属预期, 不表示异常. 本设备的依据见 `target/linux/mediatek/filogic_a73/base-files/etc/board.d/02_network` 的 `ECR-v11-036` 注释段.

判错: 看 e2p 里 0x04/0x0a 是 MTK 默认 MAC 就以为提取丢了真 MAC(真 MAC 在 factory 0x1e001c 的 M1CT 块, 由 dat 链路消费); 以为 WiFi MAC 走 dts nvmem(7230 的 WiFi 节点只挂 `eeprom_factory_0` 整镜像, MAC cell 只挂 gmac0/gmac1); 把 7299 的偏移表当 7230 的. iBF 相位校准区(0xC00 起, G0 至 G12)的偏移表是 `au2Mt7992IBfCalEEPROMOffset[13]`(`mt7992.c:6087` 定义), ATE 写回面, 上界校验在 `:6155` 与 `:6374`(两处都是 `ARRAY_SIZE` 比较). 判据: `grep -n 'au2Mt7992IBfCalEEPROMOffset' src/mt_wifi/chip/mt7992/mt7992.c` 现取全部消费点(2026-11-26 实测 11 处), 不要只凭 `:6087` 与 `:6155` 两个数字.

## 5. 待验证登记

5.1 合并后的最终编译配置状态. 已实施: `PKG_EXTMOD_SUBDIRS` 显式列出四个 `M=` 子目录(`mt_wifi_ap`、`wlan_hwifi`、`wifi_osal`、`warp_driver/warp`), `Build/Compile` 顺序执行四条 `M=` 且第二、四条带前序字面 symvers(见 2.2), `MTK_HWIFI_C_FLAGS` 用独立清单 `MTK_HWIFI_PKG_KCONFIG`, 20 个 `KernelPackage` 定义从 `../mt_hwifi/` 迁入, `../mt_hwifi/Makefile` 退出包扫描. 验证判据: 真实编译的 modpost 段无 `undefined!` 与 `GPL-incompatible`, 且 `symvers/mt_wifi7.symvers` 行数不少于四个 `M=` 目录 `Module.symvers` 行数的去重并集. 轮次与 run id 不进本文件, 见 0802 仓 docs/07.

5.2 `../mt_hwifi/files/` 的归属. 该目录当前配置下不参与打包(五处引用门的配置全部 not set). 合并后 `./files/` 的相对基准会从 `../mt_hwifi/` 变成本目录, 而本目录的 `files/` 是完全不同的一组脚本. 处置方式未定, 三种候选各有代价: 保留 `./files/` 并按当前配置登记为永不进入; 改成显式指向 `../mt_hwifi/files/` 的绝对路径; 把 `../mt_hwifi/files/` 的全部二进制搬进本目录. 该目录的规模按 `find ../mt_hwifi/files -mindepth 1 -maxdepth 1 -type d` 与 `du -sb ../mt_hwifi/files` 现取, 不写死.

5.3 两个 `M=` 顺序执行的并行性. 两条 `M=` 是同一 recipe 里的两行, 串行. 每一条内部的并行度由 `$(PKG_JOBS)` 决定. 合并后单包编译时间是否显著变长, 未实测.

## 6. 交付要求

6.1 任何"编译已通过"的声明必须附: 编译日志里 modpost 段无 `undefined!` 与 `GPL-incompatible`; 各 `symvers/*.symvers` 的行数; 构建树里目标 ko 的 mtime.

6.2 任何"两份副本已同步"的声明必须附 `diff -rq` 或 `sha256sum` 的当次输出.

6.3 结论要写清触发面: 这个行为或缺陷在什么条件下触发, 当前 `.config` 与当前构建是否触发. 追不到宏传递链时标待验证, 不冒充本构建缺陷.

6.4 数值与清单只出现在交付产物里, 不进本文件. 本文件只写机制.

## 7. 编译依赖速查与失败排查

7.1 进场先知道的依赖面: 四条 `M=` 与符号清单见 2.2; 配置宏经命令行 `foreach` 传入, 命令行优先于 makefile 赋值. 关键真值(CFG80211、RT_CFG80211、CHIPSET 之类)不写死在本文件, 每次现取——宏面判据是各构建面 `.o.cmd` 的 `-D` 全集与 `obj-cmd-macros.txt` 等构建产物, `.config` 只是输入.

7.2 失败后的六步证据链: 取日志并 `wc -l` 拿总量; 用**正向匹配**（如 `grep -aE 'error|Error'`）全量取出报错行，再按归属逐个过滤——**不要用 `grep -v` 排除式写法**（本环境的 hook 把 `grep -v` 判为排除式筛选并拦截，且排除式会挡不住"没预料到的噪音"）；噪音三类是 cat Broken pipe、源码 fprintf 文本、groff 工具报错，判噪音时按这三类逐个确认，不靠排除；看 `build-errors.txt` 的终止链, 最后一个 `Error` 往上找第一条归属的 `M=`; 看 build-info 补丁统计(`hunk_failed` 与 `patch_reversed` 才是故障, offset/fuzz 是常态); 判失败形态(7.3); 按 7.4 修复并做二阶效应检查.

7.3 失败形态速查(历史六轮实证): 旧基线补丁(Hunk FAILED, patch 阶段中止, 用 dry-run 全量清); 头文件缺失(`KERNEL_VERSION` undeclared 加 `-Werror=undef`, 内核版本头变化); 定义被条件编译排除(modpost undefined, 定义在 `#ifdef` 内被预处理删而引用无条件); 修复的二阶效应(移出符号后的依赖 undeclared, 见 7.4); 条件编译不对称(`declared inside parameter list`, 定义与使用的 `#ifdef` 栈不一致); 跨编译单元范围(undeclared 且定义在另一个 `.c`, 编译单元局部定义被跨文件引用). 快速判别: 看错误行与定义行是否同一文件——同文件不同条件是不对称, 不同文件是范围, 无定义是排除或缺失.

7.4 修复的二阶效应检查(每次动条件编译必做): 把符号移出或移入条件编译块时连锁查四样——宏依赖(用到的宏在新位置可见吗)、类型依赖(struct 与 typedef 在新位置可见吗)、include 依赖(引入这些宏与类型的头在新位置可见吗)、使用点分布(全树 grep 定义名, 每个使用点的条件栈逐个过).

7.5 静态扫描(编译器走不到的面, 排查前先跑): 条件编译对称扫描, 判据是定义在条件内而引用条件不含该条件, 结论必须三步验证(词边界 grep、双侧条件栈、obj 编入性), 已知误报类型见 0802 仓 `20261114-门控扫描收尾与九类误报.md`; 跨文件宏范围扫描, 判据是宏仅在 `.c` 定义且被其他文件引用, 引用收集为词边界文本匹配需人工核引用点是否当宏用. 扫描脚本多在 /tmp 下, 非永久保留, 本文件只写判据与口径.

7.6 编译证据的交付形态与第 6 节一致: modpost 段无 `undefined!` 与 `GPL-incompatible`、symvers 行数对账、目标 ko 的 mtime.
