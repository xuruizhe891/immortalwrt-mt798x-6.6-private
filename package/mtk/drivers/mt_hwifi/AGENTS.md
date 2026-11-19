# mt_hwifi 目录工作准则

> 本文件只放"进场时不带上就会系统性走错"的内容. 通用方法论见 0802 文档保管仓的 `docs/SYSTEM.md` 与 `docs/01-rules.md`. 注意 0802 是另一个 git 仓库, 本仓(798x)根目录下没有 `docs/`, 不要在本仓找这两个文件.
> 本文件不写具体文件条数、符号条数、行号. 那些量随代码基线与 `.config` 变化, 抄进文档必然过期. 需要时按第 2 节现取.

## 1. 当前状态: 已退出包扫描, 编译职责已迁入 mt_wifi7

1.1 本目录已不参与编译. 本目录的 `Makefile` 已改写为一份说明壳文件(行数按 `wc -l` 现取, 内容不含任何会被 `include/scan.mk` 命中的字样), 原文全文另存为同目录 `Makefile.disabled`(行数按 `wc -l` 现取, sha256 与原文件一致). 这意味着本目录**不在包扫描的 FILELIST 里**, 那 20 个 `KernelPackage` 定义不再由本目录负责, 全部由 `../mt_wifi7/Makefile` 提供, 并在同一个 `Build/Compile` 里编译. 该文件当前共定义 **23** 个 `KernelPackage`——除上述 20 个外另有 `mt_wifi7`(本包自身)、`warp`(ECR-v10-058 迁入)、`mt_osal`(ECR-v10-055 换源后的 OS 抽象层); 按名字现取用 `grep -n -oE 'call KernelPackage,[a-z0-9_-]+' ../mt_wifi7/Makefile`.

判错: 看到本目录里还有 `src/` 与 `config.in`, 就以为它仍在编译. 判断某个包当前由谁编译, 只看两处: `.config` 里是否有 `CONFIG_PACKAGE_kmod-mt_hwifi`(该值只表示这个包被选中, 不表示由哪个目录定义), 以及 `tmp/info/.files-packageinfo-*` 的 FILELIST 里有没有本目录. FILELIST 是包扫描的最终裁判.

1.2 本目录源码不动. 本目录下的 `src/` 与 `config.in` 是**对照副本**, 不是编译输入:
- `src/` 与 `../mt_wifi7/src/` 同源(按子树分别核, 见 1.3), 是迁移后核对两侧是否同步的唯一凭据;
- `config.in` 的内容**已并入** `../mt_wifi7/config.in`(逐字一致, 可用 `grep -F` 核);
- `patches/010-fix-fortify-mcu-wm-restart.patch` **已迁入** `../mt_wifi7/patches/`(sha256 一致), 本目录原件保留作对照.

因此对本目录的要求是: **不改任何源码、不改 `config.in` 的条目内容、不改 `Makefile.disabled`**. 修改本目录 `src/` 里的代码不会影响任何产物, 只会让两份副本分叉, 破坏"用 `diff -rq` 复核同步"这个唯一凭据.

1.3 与 mt_wifi7 的同源关系, 按子树分别成立. 下面每条都要用 `diff -rq` 当次确认, 不要沿用本文件的描述当证据:

- `src/wlan_hwifi/`: 与 `../mt_wifi7/src/wlan_hwifi/` **已分叉, 不再逐字相同** (`diff -rq` 退出码 1, 差异面每次现取). 这是迁移的核心对象, 也是两侧分叉最快的子树. **判定"哪一份是权威"只看构建树 `M=` 路径与 `.o` 是否存在, 不看 `diff` 结果**.
- `src/bin/`: 与 `../mt_wifi7/src/bin/` **已分叉** (`diff -rq` 退出码 1, 差异含只在一侧存在的新目录与固件副本). 上游形态下同源, 迁移后被新增芯片的固件打散.
- `src/warp_driver/`: 与 `../mt_wifi7/src/warp_driver/` **已分叉** (`diff -rq` 退出码 1). 本目录这份不参与任何包编译; 参与编译的是 `../mt_wifi7/src/warp_driver/warp/`, 它是 `mt_wifi7/Makefile` 的**第三条** `M=`.
- `src/mt_wifi/`: 与 `../mt_wifi7/src/mt_wifi/` **有差异** (`diff -rq` 退出码 1). 差异量级远超"若干 ECR 修复文件", 用 `diff -rq | wc -l` 现取. 本目录这份**不是**权威版本.
- `src/mt_wifi_ap/Makefile`: 与 `../mt_wifi7/src/mt_wifi_ap/Makefile` **有六处差异** (`diff -u` 得六个 hunk: `CHIPSET=blackhawk` 新增、`-Wno-error` 七行整组恢复、`-Wno-error=unused-result` 一行、`ICVERR_RESET_RRO` 四行、`MTK_FE_RESET_RECOVER` 从无条件改为 `ifeq CONFIG_MEDIATEK_NETSYS_V3`、一处空行). 不是"一行差异".

**订正说明（2026-11-19）**: 上面五条原写四条的"逐字相同"与一条"一行差异", 实测全部是分叉. 实测值: `wlan_hwifi` 53 行 `diff -rq` 输出、`bin` 82 行（其中 7 条"只在 mt_wifi7 侧"）、`warp_driver` 8 行、`mt_wifi` 497 行、`mt_wifi_ap/Makefile` 6 个 hunk. **原表述的问题是"同源"与"逐字相同"混用——同源只说明历史来源一致, 不说明当前内容一致。**

判错: 把"两个目录内容相同"当"改哪边都生效". 源码相同只说明它们同源, 不说明哪一份参与编译. 哪一份参与编译由第 1.1 条的文件名与 FILELIST 决定, 最终裁判是构建树里有没有对应 `.o`.

## 2. 观测面: 确认本目录已不参与编译

2.1 看 FILELIST. `tmp/info/.files-packageinfo-<后缀>` 是包扫描的结果清单, 每行一个参与扫描的包目录相对路径(相对于 `package/`, 所以是 `mtk/drivers/...` 而不是 `package/mtk/drivers/...`). `grep -n 'drivers/mt' tmp/info/.files-packageinfo-*` 应看到 `mt_wifi7` 而**看不到** `mt_hwifi`. 若看到 `mt_hwifi`, 说明本目录的 `Makefile` 里还有会被 `scan.mk` 命中的字样, 需要按第 4.3 条处置.
通配符要收窄到 `.files-packageinfo-*`: 同目录下另有 `.files-packageinfo.mk`(一份 makefile 片段)与两个 `.stamp*` 文件, 用 `*` 会把它们的无关行混进输出.

2.2 看构建树里哪个目录有产物. 两个候选: `build_dir/target-*/linux-*/mt_hwifi/` 与 `.../mt_wifi7/`. 迁移后只有 `mt_wifi7/` 下有 `.built` 与目标 `.ko`. 若 `mt_hwifi/` 下还有旧产物, 那是历史编译残留, 不是本轮产物——判据是 mtime 与 `.built` 是否晚于本轮编译开始时间.

2.3 看目标文件的头文件来源. `.o.cmd` 的依赖清单记着编译器实际打开过的每个头文件绝对路径. 这是"某份同名头文件到底用的是哪一份"的唯一直接证据, 强度高于 `-I` 顺序推算. 迁移后应看到 `mt_wifi7/` 构建树下的路径, 而非 `mt_hwifi/` 构建树下的.

2.4 看符号来源. 某消费方 ko 的未定义符号清单(`nm -u`)只能证明链接需求; 某包导出了什么, 权威口径是该包构建树 `M=` 目录下的 `Module.symvers`, 不是源码里的 `EXPORT_SYMBOL` 文本, 也不是 `nm --defined-only` 的符号条数.

2.5 版本口径. 源码树 `git rev-parse HEAD` 与构建树所在轮次的版本串必须同值, 才能把两边的观测放在一起. 不同轮的构建树混用是最常见的错判来源.

## 3. 本目录的证据陷阱

3.1 `src/` 里存在的目录不等于参与编译. 本目录的 `src/` 整体已不参与任何编译(见 1.1). 下面这条仍然成立, 供理解上游形态: `src/warp_driver/` 有源码文件若干(条数按 `find src/warp_driver -type f | wc -l` 现取), 但它没有顶层 Makefile, 也不在任何 `M=` 路径上, 上游形态下它同样一个文件都不编译. 判据是 `M=` 路径与 obj 清单, 不是目录列举.

3.2 本目录 `Makefile.disabled` 里的 `Build/Compile` 只做一次 Kbuild 调用, `M=` 指向 `$(PKG_BUILD_DIR)/wlan_hwifi`. 而 `mt_wifi` 子目录由同一次调用里的 `../mt_wifi` 相对路径被 `include` 进来, 它不是独立的 `M=` 入口. 这两件事必须分清: `mt_wifi` 目录的文件之所以参与编译, 是因为 `wlan_hwifi/Makefile` 与 `mt_wifi_ap/Makefile` 里 `include $(TOP_DIR)/mk/obj/*.mk` 组织出的 obj 列表把它们纳入了链接, 不是因为它自己有一个 Kbuild 入口. 迁移后这条入口由 `../mt_wifi7/Makefile` 承担, 且 `wlan_hwifi` 变成了第二个独立的 `M=`.

3.3 符号收集缺口是本目录退出编译前的形态, 现已在 `../mt_wifi7` 修复. 本目录原来 `PKG_EXTMOD_SUBDIRS` 保持默认值 `.`, `M=` 指向子目录, 收集钩子读包根那份不存在的 `Module.symvers`, 产出 `symvers/mt_hwifi.symvers` 为空. `../mt_wifi7/Makefile` 现在显式写 `PKG_EXTMOD_SUBDIRS := mt_wifi_ap wlan_hwifi wifi_osal warp_driver/warp`(**四项, 不是两项**), 新形态下该缺口不存在. 这条保留在此是为了提醒: 判断"某包导出对其他包可见与否"必须对比 `symvers/<包名>.symvers` 的行数与子目录 `Module.symvers` 行数之和.

**订正说明（2026-11-19）**: 原写"`mt_wifi_ap wlan_hwifi` 两项", 实测 `mt_wifi7/Makefile:353` 是四项. 原表述会让人以为 `wifi_osal` 与 `warp_driver/warp` 两个 `M=` 目录的符号不被收集——实际都被收集, 这正是 `mt_wifi7.symvers` 281 行等于四个目录 `Module.symvers` 之和（38 + 26 + 179 + 38）的原因.

3.4 补丁只在构建树生效, 且本目录 `patches/` 现在不参与任何编译. 原来的 `010-fix-fortify-mcu-wm-restart.patch` 已迁入 `../mt_wifi7/patches/`. 本目录 `patches/` 保留原文件作对照, 改它不产生任何效果.

3.5 旧结论一律待重验. 归档文档、旧分析、本文件上一版、甚至自己刚写的标注, 都按未验证处理. 本仓库有大量"看起来对"的历史产出.

## 4. 动手前必读

4.1 不要改本目录的 `Makefile` 与 `Makefile.disabled`. 前者是说明壳文件(改它不影响任何编译, 只会让后来者误解); 后者是原文存档(它的价值就是逐字保留原样).

4.2 不要改本目录 `src/` 与 `config.in`. 见 1.2. 需要改驱动代码时改 `../mt_wifi7/src/` 那一份.

4.3 若因某种原因要让本目录重新参与编译(例如回退整个迁移), 按 `Makefile` 首部注释里写的四步恢复流程做, 不要只把 `Makefile.disabled` 改名回来——那样会与 `../mt_wifi7/Makefile` 里的同名定义冲突, 冲突形态不会在编译期报错, 只会在包索引里表现为同名包有两个来源.

4.4 `files/` 目录不参与当前配置的打包, 且"不参与"这一点在迁移前后没有变化. 本目录 `files/` 下是若干 SKU 的自定义固件二进制, 按 SKU 与日期分子目录(清单与体积按当次 `find package/mtk/drivers/mt_hwifi/files -mindepth 1 -maxdepth 1 -type d` 与 `du -sb` 现取, 本文件不写死条数), 由 `Makefile.disabled` 里五处 `./files/$$(CONFIG_MTK_HWIFI_FW_PATH_*)` 引用, 这些引用已随 install 段迁入 `../mt_wifi7/Makefile`. **注意: 合并后 `./files/` 的相对基准已从本目录变为 `../mt_wifi7/`**, 而两边的 `files/` 内容完全不重叠. 当前 `.config` 的**六个** `CONFIG_MTK_HWIFI_FW_*` 全部 `is not set`, 走 else 分支的 `$(PKG_BUILD_DIR)/bin/...`, 所以不触发; 一旦启用某个 SKU 固件, install 会在 `../mt_wifi7/files/` 下找不到对应目录而中断打包. 处置未定, 见 `../mt_wifi7/AGENTS.md` 第 5.2 节.

**订正说明（2026-11-19）**: 原写"五个 `CONFIG_MTK_HWIFI_FW_*`", 实测 `.config` 有六个（`HDR_SUPPORT`、`BE3600`、`BE5040`、`BE7200`、`BE14000`、`BE19000`）; 另有五个 `CONFIG_MTK_HWIFI_FW_PATH_*` 键根本不写进 `.config`。**"六个开关 + 五个路径键"是两件事, 不要合成一个数字。**

4.5 不要改本目录 `config.in`. 它的内容已逐字并入 `../mt_wifi7/config.in`. 在本目录单方面改条目, 会造成两份不一致, 而 Kconfig 的重定义行为不会报错.

## 5. 待验证登记

5.1 迁移完成后的最终形态. 已落地: `Makefile` 改写为说明壳文件(行数按 `wc -l` 现取, 不含任何会被 `scan.mk` 命中的字样), 原文全文另存 `Makefile.disabled`(行数按 `wc -l` 现取, sha256 与迁移前的原文件一致, 需要时用 `sha256sum` 现算并与迁移前记录比对). 包扫描实测: 用真实 `grep -aHE 'call (Build/DefaultTargets|BuildPackage|KernelPackage)'` 跑, 壳文件无命中, `Makefile.disabled` 有命中但文件名不是 `Makefile`, 不进 `find -name Makefile` 管线. 结果: 本目录不在 FILELIST, 20 个包名全部由 `../mt_wifi7/Makefile` 提供. 迁移已提交为 `06369ad1f6`. 验证方式补一条: 真编译后跑 `make packageinfo` 确认 `kmod-mt_hwifi` 等包名仍存在且只有一个来源.

**订正说明（2026-11-19）**: 原末句写"编译轮 run 42521777391 正在进行, 结果未出"——该轮早已出结果（构建树 11-14 23:12 已有全套产物）, 属已失效的临时口径, 已删。

5.2 注释掉 eval 是否足以退出包扫描. 已实测: `include/scan.mk` 的扫描 grep 模式是 `call (Build/DefaultTargets|BuildPackage|KernelPackage)`, 它不理会行首 `#`. 因此 `#$(eval $(call KernelPackage,mt_hwifi))` 这样的注释行**仍会被 grep 命中**, 该目录仍会被 `PackageDir` 执行. 结论: 注释法不能退出包扫描, 必须改名 `Makefile` 或让 `call` 字样不连续. 本轮采用的是"壳文件 + 原文另存".

5.3 `patches/` 的去留. 已处置: `010-fix-fortify-mcu-wm-restart.patch` 已迁入 `../mt_wifi7/patches/`(sha256 一致), 原文件保留在本目录作对照. 迁移理由: 它改的 `wlan_hwifi/mcu/mcu_wm.c` 现在由 `../mt_wifi7` 编译; 本目录退出包扫描后 `patches/` 不再被任何 `Build/Patch` 处理. `files/` 的去留仍未决, 见 4.4 与 `../mt_wifi7/AGENTS.md` 第 5.2 节.

## 6. 交付要求

6.1 任何改动都要附当次命令输出: `diff -rq` 的退出码、`.config` 的取值、构建树里 `.built` 与 ko 的 mtime、`Module.symvers` 的行数.

6.2 声明"两份副本已同步"必须附 `sha256sum` 或 `diff -rq` 当次输出, 不能凭"我记得一样".

6.3 结论要写清触发面: 这个缺陷在什么条件下触发, 当前 `.config` 与当前构建是否触发. 追不到宏传递链时标待验证, 不冒充本构建缺陷.
