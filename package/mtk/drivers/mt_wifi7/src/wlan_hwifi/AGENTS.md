# wlan_hwifi 源码目录工作准则

> 本文件只放"进场时不带上就会系统性走错"的内容. 通用方法论见 0802 文档保管仓的 `docs/SYSTEM.md` 与 `docs/01-rules.md`. 注意 0802 是另一个 git 仓库, 本仓(798x)根目录下没有 `docs/`.
> 上层包机制见 `../../AGENTS.md`(即 `package/mtk/drivers/mt_wifi7/AGENTS.md`); 正在被并入的相邻包见 `../../../mt_hwifi/AGENTS.md`.
> 本文件不写具体文件条数、符号条数、行号, 那些量随代码基线与 `.config` 变化. 需要时按第 2 节现取.

**文档时效义务**：本文件及其中引用的文档，若与当次代码、构建产物或实机读数不符，即属过期。发现过期时，先向使用者说明过期处与当次证据，再重新阅读对应代码与产物，更新本文件及相关文档。修改后不提交，但必须修正；不得以「历史记录」「上次已验证」为由保留过期内容。

## 1. 本目录是什么, 不是什么

1.1 本目录是 MTK Hwifi 抽象层的完整源码树, 一个 Kbuild 外部模块入口. 它的顶层 `Makefile` 是 Kbuild 的 `M=` 目标, 决定哪些源文件参与编译、产哪些 ko.

1.2 本目录在磁盘上有两份历史同源、现已分叉的副本(差异面每次 `diff -rq` 现取, 不再逐字相同):

- `package/mtk/drivers/mt_wifi7/src/wlan_hwifi/` — 20250613 换源后的现役版本, 由 `mt_wifi7` 包以 `M=` 编译(四条 `M=` 的顺序是 `wifi_osal`、`mt_wifi_ap`、`warp_driver/warp`、本目录; 行号现取 `grep -n 'M=' mt_wifi7/Makefile`), 这是**唯一应当改动**的一份; 它相对对照版含 20250613 新增内容(芯片目录、muldf、sdo 等)与本仓的 osal 头路径引入(-I 与 -include)和 -Wno-error 豁免.
- `package/mtk/drivers/mt_hwifi/src/wlan_hwifi/` — 换源前的旧基线对照副本, 已退出包扫描, 只作历史对照保留. 两棵树的差异面用 `diff -rq` 现取.

判错: 改第二份并以为生效; 或沿用"两份逐字相同"的旧描述当一致性证据(自 20250613 换源起不成立). 哪一份参与编译由 `.config` 的包选择与 `M=` 路径共同决定, 最终判据是构建树里哪个目录下有 `.o`.

1.3 本目录**不是**"依赖 mt_wifi 树"的独立工程. 它编译时需要 `../mt_wifi/` 的头文件, 而 `../mt_wifi/` 是同一棵源码树里的兄弟目录, 由 `Makefile` 里的相对路径 `$(SRC_DIR)/../mt_wifi` 定位. 当上层包把本目录作为 `M=` 目标时, `../mt_wifi/` 就在同一构建目录里, 路径天然成立. 若上层包把本目录复制到别处编译, 这个相对路径就会失效, 头文件找不到.

判错: 把 `MTK_WIFI_MAC := $(shell dirname $(realpath $(lastword $(MAKEFILE_LIST))))/../mt_wifi` 读成"跨树依赖". 它是同树内相对路径.

## 2. 观测面

2.1 参与编译面. 问题: 某文件是否编进去了. 证据: 本目录 `Makefile` 的 `obj-` 与 `xxx-y` 列表; 构建树里有没有对应 `.o` 与 `.o.cmd`. 判错: 看目录里有没有该 `.c`.

2.2 头文件来源面. 问题: 编译时读的是哪一份同名头文件. 证据: 目标文件 `.o.cmd` 依赖清单里的实体绝对路径. 判错: 靠 `-I` 顺序推算.

2.3 编译宏面. 问题: 某段代码在当次构建里是否参与编译. 证据: `.o.cmd` 命令行里的 `-D` 全集(这是最终判据, 已展开完毕), 以及**构建树**的 `include/generated/autoconf.h`(源码树里没有这个文件, 它是 Kbuild 预处理产物). 判错: 在 `Makefile` 里看到 `+= -DXXX` 就断言生效; 把 `.config` 的值当 `autoconf.h` 的值.

2.4 符号面. 问题: 本目录的模块导出了什么, 谁在引用. 证据: 本目录 `Module.symvers` 的行与第四列(形态); 消费方 ko 的 `nm -u`. 判错: 用源码 `EXPORT_SYMBOL` 文本当形态证据; 用 `nm --defined-only` 的条数当导出条数.

2.5 产物形态面. 问题: 某函数在产物里到底是什么. 证据: 反汇编. 判错: 用源码文本想象产物. 本仓库有实证: 源码里有调用点, 但调用者所在函数在某条件分支下被恒置为常量, 整条调用链被编译期删掉.

## 3. 本目录的证据陷阱

3.1 两条 `KBUILD_EXTRA_SYMBOLS +=` 永不生效. `Makefile` 里有两条追加:

- `KBUILD_EXTRA_SYMBOLS += $(MTK_WIFI_MAC)/os/linux/Module.symvers`
- `KBUILD_EXTRA_SYMBOLS += $(MTK_WED)/Module.symvers`

第一条指向 `../mt_wifi/os/linux/Module.symvers`, 但 `mt_wifi` 不是独立 `M=` 目录, 它的产物 symvers 落在 `../mt_wifi_ap/Module.symvers`. 因此第一条永远指向不存在的文件. 第二条指向 `../warp_driver/warp/Module.symvers`: `warp_driver/warp` 是上层包的 `M=` 子目录, 该目录会产出 `Module.symvers`, 但这条 `+=` 被上层命令行的完整清单覆盖, 仍然不生效. 它与 `Makefile` 里 `ccflags-y += -I$(MTK_WED)` 那一行(行号现取 `grep -n 'ccflags-y += -I$(MTK_WED)' Makefile`)是配套设计(头文件与符号都指向 warp), 实际只有 `-I` 那半生效——声明可见故编译单元通过, symvers 未注入故 modpost 报 warp 符号 undefined. 跨目录符号的真正来源必须由上层包的 `Build/Compile` 命令行注入, 见 `../../AGENTS.md` 第 2.2 节. 不要指望本目录这两条能解决问题.

后果与处置: 这两条不影响编译(kbuild 对不存在的 symvers 路径静默跳过), 但它们会给人"符号已经接上了"的错觉.

3.2 `CONFIG_SUPPORT_OPENWRT=y` 是硬需求. `Makefile` 第一段就是 `ifeq ($(CONFIG_SUPPORT_OPENWRT),y)` 来定 `SRC_DIR`; 少了它, `SRC_DIR` 退化成 `$(PWD)`, 后面四条 `-I` 全部落到内核目录, 编译会在头文件搜索阶段失败. 因此上层包的编译宏清单里必须包含 `CONFIG_SUPPORT_OPENWRT=y`. 本仓库这个值来自 `.config` 的 `CONFIG_MTK_WIFI7_SUPPORT_OPENWRT`, 由上层 Makefile 的 `$(foreach c, $(PKG_KCONFIG), ...)` 展开成命令行参数.

判错: 只把 `src/` 复制过去, 不带这个宏.

3.3 `config.mk` 是纯文本 Kbuild 变量赋值, 不是 Kconfig. 它的每一行是 `CONFIG_XXX=y`、`CONFIG_XXX=m` 或 `CONFIG_XXX=n`, 由 `Makefile` 里的 `include $(SRC_DIR)/config.mk` 读入(行号随文件变化, 用 `grep -n` 现取). 优先级规则: 命令行传入的同名变量覆盖 `config.mk` 里的赋值. 因此"`config.mk` 写了 `n`, 但上层命令行写了 `y`, 实际生效的是 `y`". 判断某宏最终值, 只看 `.o.cmd` 与 `autoconf.h`, 不看 `config.mk` 的文本.

覆盖产生的数值差异要分开看: 有的键被命令行真的改值(如 WED 一条由 `n` 改为 `m`), 有的只是语义被覆盖而数值不变。判据是上层 `Build/Compile` 传的 `CONFIG_x=value` 与 `config.mk` 原值的对比, 以及 `.o.cmd` 的 `-D` 全集; 不要从「`config.mk` 写了 `n`」推断「该宏不生效」。

判错: 只改 `config.mk` 就期待生效(会被命令行覆盖); 只改上层 Makefile 就期待生效(会被 `config.mk` 覆盖, 若上层没有传该变量); 看到 `config.mk` 是 `n` 就断言该宏不生效(上层命令行可能传了 `y` 或 `m`).

3.4 固件头文件的 8 处引用全部在条件编译块内. `chips/mt7992/mt7992.c` 与 `chips/mt7990/mt7990.c` 各四处 `#include "mcu_hdr/WIFI_*.h"`, 全部包在 `#ifdef CONFIG_HWIFI_FW_HDR_SUPPORT` 里(`mt7992.c` 与 `mt7990.c` 均为先 `#ifdef` 后四个 include 再 `#endif`, 行号现取 `grep -n 'CONFIG_HWIFI_FW_HDR_SUPPORT' <文件>`). 该宏未定义时这 8 个 include 在预处理阶段被物理删除, 不会报找不到文件. 因此"上层包有没有把 `mcu_hdr` 的头文件准备好"这个问题, 只在 `CONFIG_HWIFI_FW_HDR_SUPPORT=y` 时才需要回答.

判错: 看到 include 路径 `mcu_hdr/...` 就以为这些头文件必须在本目录里存在; 或从源码与 `.config` 推断该宏已定义——本目录 `Makefile` 的对应 `ccflags-y` 行已注释(ECR-v11-089 关闭编译期嵌入, 固件改走运行期 `.bin` 读取), 当前构建的三个同名 `.mt7992.o.cmd` 均无该宏. 判"某构建是否定义该宏"只看目标文件 `.o.cmd` 的 `-D` 全集.

3.5 `../mt_wifi/include/hw_ctrl/mcu_hdr/` 的内容与 `CONFIG_HWIFI_FW_HDR_SUPPORT` 是配套的. 该宏有两条可能的来源, 当前都不产生: 本目录 `Makefile` 的 `ccflags-y += -DCONFIG_HWIFI_FW_HDR_SUPPORT` 行已注释; `../../Makefile` 的 `MTK_HWIFI_C_FLAGS` 对应条目条件是 `ifeq ($(CONFIG_MTK_HWIFI_FW_HDR_SUPPORT),y)`(行号现取), 而 `.config` 里该 Kconfig 项 `is not set`. 判据: 目标文件 `.o.cmd` 命令行里该宏的形态区分来源——不带 `=y` 的写法来自本目录 Makefile, 带 `=y` 的写法来自 `MTK_HWIFI_C_FLAGS` 生效的构建.
启用后, 上层包的 `Build/Compile` 里有复制/拼接步骤, 把变体改成无后缀的正式文件名. 两侧形态(数字随基线变化, 按本行命令现取): 构建树 `mt_wifi/include/hw_ctrl/mcu_hdr/` 的 `.h` 件数与源码树同名目录的件数、其中无后缀件与带后缀变体的分布, 用 `ls -1 <目录> | wc -l` 与逐件文件名后缀形态现取, 不要凭本节数字. 无后缀件不必然是"简单去后缀"得来——有的已是正式名形态原样复制, 不走 recipe 改名.
**并非所有无后缀文件都是"简单去后缀"**：判据是上层 `../../Makefile` 的 `Build/Compile/mt7992` 与 `Build/Compile/mt7990` 两段(行号现取), 不要假定统一去后缀。核对方法(脚本逐件 md5 对照两侧同名文件): 大部分件与源码树同名同 md5(原样复制), 少数件是 recipe 生成的新名, 都在 mt7992 侧, 取自带后缀变体——实例: `WIFI_RAM_CODE_MT7992_1_1.h` 的内容等于 `WIFI_RAM_CODE_MT7992_idx_1_1_.h` 而不等于 `WIFI_RAM_CODE_MT7992_1_1_.h`, 原因是 `.config` 的 `CONFIG_MTK_WIFI7_FW_LOG_TYPE="idx_log"` 命中 `../../Makefile` 的 `idx_log` 分支。源码树里本就没有的只有 recipe 生成的那几件; `WIFI_MT7993_*` 的无后缀件在源码树里已是正式名形态, 属原样复制, 不是 recipe 生成。

3.6 `MT_WIFI_COMMON_SUPPORT` 的消费点不在本目录树内, 而在被引入的 `mt_wifi/include/os/mt_linux.h`.

本目录的 `core.h` 与 `utility.h` 都 `#include "os/mt_linux.h"`(行号现取 `grep -n 'os/mt_linux.h' core.h utility.h`). 该头按 `MT_WIFI_COMMON_SUPPORT` 分成两支:

- 定义时给出 `mt_debugfs_*`、`mt_init_dummy_netdev`、`mt_get_online_cpus`、`mt_put_online_cpus`、`mt_unregister_oom_notifier` 的函数声明, 实现在 `mt_wifi_osal.ko` 并以裸 `EXPORT_SYMBOL` 导出;
- 未定义时走 `#else` 分支, 把 `mt_debugfs_*` 宏映射为裸 `debugfs_*`, 把 `mt_init_dummy_netdev` 宏映射为 `init_dummy_netdev`.

因此**在本目录里 `grep -rn MT_WIFI_COMMON_SUPPORT .` 零命中不构成"该宏无消费点"的证据**, 该判据的检索范围取错了: 消费点在被 include 进来的头里, 不在本目录内.

为什么这个宏必须定义: 内核侧的 `debugfs_*` 与 `init_dummy_netdev` 都是 `EXPORT_SYMBOL_GPL`. 本目录产出的模块引用 proprietary 模块 `mt_wifi` 的符号后会继承 `TAINT_PROPRIETARY_MODULE`; 内核 `kernel/module/main.c` 的 `resolve_symbol` 用 `gplok = !(mod->taints & (1 << TAINT_PROPRIETARY_MODULE))` 决定能否解析 GPL-only 符号, 于是这些符号在加载期逐个报 `Unknown symbol`, 模块加载失败, 且 modpost 阶段不会报错(它只看 `MODULE_LICENSE` 字符串, 本目录全树是 `Dual BSD/GPL`, 判为兼容). 走声明分支后调用的是 osal 的裸导出封装, 不受 GPL-only 限制.

判据:`grep -n` 于 `../../Makefile` 找 `NOSTDINC_FLAGS` 的赋值与第四条 `M=` 的命令行; 本目录 `Makefile` 里应当有一条无条件的 `ccflags-y += -DMT_WIFI_COMMON_SUPPORT`(行号现取). 最终判据是目标文件 `.o.cmd` 命令行里该宏存在, 以及该 ko 的 `nm -u` 里没有裸 `debugfs_*` 与 `init_dummy_netdev`.

判错: 只把 `-DMT_WIFI_COMMON_SUPPORT` 加到上层的 `NOSTDINC_FLAGS`(那条只作用于 `mt_wifi_ap` 入口); 只加到 `KCFLAGS` 而 `CONFIG_MTK_WIFI7_OSAL_SUPPORT` 未选(那个分支不产生宏); 在本目录 grep 不到宏名就断言该宏无消费点.

风险面:`tools/mt7992_dbg.c` 与另外三个 `tools/*_dbg.c` 里的 `mt_debugfs_create_file_unsafe` 在 `#ifdef HW_DBG` 内, 而 osal 没有该函数的封装与声明. `HW_DBG` 在本构建未定义, 故当前不触发; 一旦有人定义它, 定义 `MT_WIFI_COMMON_SUPPORT` 后会立即产生未解析符号.

3.7 模块与 netdev 生命周期（ECR-v11-127）：`mtk_interface_alloc_device` 在设备分配时对接口实现的 `owner` 执行 `try_module_get`；`mtk_interface_free_device` 在调用 `free_device` 前清空 `dev->inf_ops`、调用后执行 `module_put`，接口模块不能早于其设备卸载。`mtk_bus_driver_unregister` 在移除 bus driver 前注销 `chip->bus_drv` 的 `sub_drv` 链包含它的芯片驱动，并断开其它 bus driver 的 `sub_drv` 引用；`mtk_bus_register_chip` 失败时清空 `chip->bus_drv`；`mtk_bus_unregister_chip` 使用注册时保存的 `chip->bus_drv`，成功时清空并传播 `drv_unregister` 返回值，失败时保留该引用；`mtk_chip_clear` 仅在注销成功后释放芯片内存。`net_device_ops` 放在 netdev 私有区尾部并随 netdev 释放，`mt_os_net_dev_detach` 清空 `ioctl`，`mt_os_net_dev_free` 清空 `ioctl`/`init`/`uninit`；`mtk_bus_unregister_trans` 仅由 master trans 注销设备；`MSTA_Remove` 的非 APSTA 分支逐个清理 net_device 并清除 `ApCliInit`。判错：以为接口实现模块可在设备仍存在时卸载，或在 `free_netdev` 之后单独 `vfree` net_device_ops，或在 `free_device` 返回后访问 `dev->inf_ops`。

## 4. 动手前必读

4.1 先确认改的是哪一份副本(见 1.2), 再动手. 两份已分叉, 只有 mt_wifi7 版那一份参与编译.

4.2 改 `config.mk` 的默认值之前先确认上层包有没有在命令行传同名变量. 有传则以命令行为准, 改 `config.mk` 无效.

4.3 改 `Makefile` 的 `obj-` 或 `xxx-y` 列表之前先确认目标文件里的 `.o` 是否真的会重编. 本目录的产物在 `PKG_BUILD_DIR` 的对应子目录下, 重编由上层包的 stamp 机制决定.

4.4 加新源文件要同时做两件事: 进 `obj-$(CONFIG_HWIFI...)`(模块级)与进对应的 `xxx-y`(目标文件内的 obj 列表). 只做一件不会编进去, 且不会报错.

4.5 本目录是源码树。除 `AGENTS.md` 外不新增文档——加文件会破坏与上游 tarball 的 `diff` 可比性。**但 `AGENTS.md` 本身有已知副作用**：上层包的 `Build/Prepare` 用 `cp -a` 把整个 `src/` 复制进构建树，`AGENTS.md` 会被一起带进去并停留在当时的版本。**所以改完本目录的 `AGENTS.md` 后，构建树里那份不会自动更新；判断构建树里那份的效力时以 mtime 与 `diff -u` 为准，不要把它当现行版引用。**

4.6 不要删 `Makefile.6`、`scripts/`、`tools/` 这些看似无关的部分. `Makefile.6` 是脱离 OpenWrt 编译时用的入口(本仓库不用, 但删掉就失去与上游的可比); `scripts/checkpatch.pl` 与 `tools/*_dbg.c` 里有的参与编译(`tools/mt7992_dbg.c` 等进 `mt7992_dbg.o`), 要逐个看 `obj-` 列表判断, 不能整目录当废物.

## 5. 待验证登记

5.1 本目录被并入 `mt_wifi7` 包之后的实际编译形态. 编译配置已实施: 上层包的 `Build/Compile` 顺序执行四条 `M=`(wifi_osal、mt_wifi_ap、warp、本目录), 本目录排最后, 命令行显式带上 `../wifi_osal`、`../mt_wifi_ap` 与 `../warp_driver/warp` 三份 `Module.symvers` 字面路径(缺 warp 时 `mtk_wed.ko` 的 warp 符号报 undefined, 补上后消除). 验证内容: 本目录产出的 ko 逐个用 `modinfo` 核对 vermagic; 每个 ko 的未定义符号全部能在内核 `Module.symvers` 或其他包的 `symvers/*.symvers` 里找到; modpost 段无 `undefined!` 与 `GPL-incompatible`.

5.2 本目录 `Makefile` 里两条永不生效的 `KBUILD_EXTRA_SYMBOLS` 赋值的处置. 现状: 保留, 不影响编译. 三个候选: 保留并加注释说明其永不生效; 改成正确路径(但正确路径由上层命令行已覆盖, 改成本目录的写法可能与命令行冲突); 删掉两条. 未决定, 需要上层编译配置定型后再判断.

5.3 `../warp_driver/` 的编译归属(已定): 自 `ECR-v11-054` 起它由上层包的 `M=` 编译, 产出 `mtk_warp.ko`; 原独立包 `../../warp/` 已退出包扫描, 不存在重复产同名 ko 的冲突. 本目录 `mtk_wed.ko` 对 warp 导出的符号依赖由上层命令行的字面 symvers 路径满足(见 3.1 与 5.1), 本目录 Makefile 里的 `KBUILD_EXTRA_SYMBOLS += $(MTK_WED)/Module.symvers` 只是历史意图的痕迹.

## 6. 交付要求

6.1 任何"已生效"的声明必须附: 构建树里对应 `.o` 与 `.o.cmd` 的存在与 mtime; `.o.cmd` 命令行里 `-D` 关键宏的命中; 或反汇编的指令片段.

6.2 任何"两份副本已同步"的声明必须附 `diff -rq` 或 `sha256sum` 的当次输出.

6.3 结论要写清触发面: 这个行为在什么条件下触发, 当前 `.config` 与当前构建是否触发.

6.4 数值与清单只出现在交付产物里, 不进本文件.
