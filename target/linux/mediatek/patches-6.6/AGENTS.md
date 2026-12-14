# AGENTS.md(patches-6.6/ 目录守卫)

> 本目录是 MT7988 内核补丁体系的生效层: 构建时本目录的补丁按 series 依次叠打在内核树上, 直接决定 drivers/net/ethernet/mediatek/ 等内核源码的最终形态. 改动本目录任何文件(补丁, series, 本文件)前读本文件. 补丁清单与固化史在 0802 仓 `docs/06-device/0605-设备-内核补丁清单.md`; 缺陷形态与验证判据在 `docs/05-research/0537-ECR缺陷形态与防御面手册.md`; 加密补丁面在 `docs/05-research/0538-加密栈移植形态与25.12基线差异.md`.

**文档时效义务**：本文件及其中引用的文档，若与当次代码、构建产物或实机读数不符，即属过期。发现过期时，先向使用者说明过期处与当次证据，再重新阅读对应代码与产物，更新本文件及相关文档。修改后不提交，但必须修正；不得以「历史记录」「上次已验证」为由保留过期内容。

## 1. 内核源码面的构成(构建时发生了什么)

内核树的最终形态 = vanilla 6.6(版本串取 include/kernel-6.6 的 LINUX_VERSION-6.6) + 三层 files 覆盖 + 四层补丁叠打, 顺序不可换. 依据 include/quilt.mk 的 Kernel/Patch/Default(94-106 行):

1. **files 三层覆盖**(先于补丁, quilt.mk:93 的 kernel_files 依次 $(CP)):
   - `target/linux/generic/files/`(件数现取; GENERIC_FILES_DIR 是 `files` 与 `files-$(KERNEL_PATCHVER)` 双目录 wildcard, include/target.mk:182, 本仓 generic/files-6.6 不存在故只有一层)
   - `target/linux/mediatek/files/`(件数现取)
   - `target/linux/mediatek/files-6.6/`(件数现取; FILES_DIR 同为双目录 wildcard, include/kernel.mk:51)
   覆盖顺序 generic 先, mediatek 的 files 先于 files-6.6(同名时后者生效). **files 优先级高于补丁**--固化机制的基础.
2. **四层补丁叠打**(quilt.mk:102-105 依次调 PatchDir):
   - `target/linux/generic/backport-6.6/`(件数现取, 文件名 glob 字典序)
   - `target/linux/generic/pending-6.6/`(件数现取)
   - `target/linux/generic/hack-6.6/`(件数现取)
   - 本目录(磁盘 .patch 件数与 series 生效件数用第 2 节的命令现取)
   generic 三层目录名带 `-$(KERNEL_PATCHVER)` 后缀(target.mk:179-181), 内核版本升级时四层与 files 的取值跟着版本走.
   件数的复跑命令与口径: `find <目录> -type f | wc -l` 得 files 三层与 generic 三层的件数; `ls -1 *.patch | wc -l` 得本目录磁盘件数; `wc -l series` / `grep -c '^#' series` / `grep -cE '^[^#]' series` 得 series 的总行、注释行、生效行. 当次复跑与 0605 记录不一致时以当次复跑为准, 并同步 0802 的 `docs/06-device/0605`(两处计数口径必须一致).

补丁应用的执行体是 `scripts/patch-kernel.sh`(KPATCH, rules.mk:300): 逐件 `${uncomp} 文件 | patch -f -p1 -d 目标树`; **任何一件失败立即 exit 1, 构建中断(零容错)**; glob 会跳过子目录; `-f` 是 force(不询问), 遇到内容已应用的补丁判 FAILED 并以退出码 1 结束(不反向, 见第 3 节).

## 2. series 机制(本目录的生效开关)

- 本目录存在 series 文件时, 构建**只应用 series 列出的补丁**; 磁盘上存在但不在 series 的补丁静默不生效(构建不报错, 产物缺内容). 新增补丁必须在 series 登记一行.
- PatchDir/Default 的分支(quilt.mk:61-71): 目录有非空 series 则 `filter_series | xargs -n1 KPATCH`(逐件, 每件单独调用); 无 series 则整目录 glob 交给 KPATCH. filter_series 的语义(quilt.mk:44-46)是 sed 去掉 `#` 注释段再过滤出含字母数字的行--注释行与空行都不打. 无 series 的整目录 glob 会把 series 文件本身当补丁打入, 所以有 series 的目录必须走 series 分支(本目录正是如此); generic 三层没有 series, 目录内只有补丁文件, 走 glob 安全.
- series 的行序就是应用序. 重号前缀的两件按行序先后打(重号组清单用 `ls -1 *.patch` 现取, 判据是同前缀但主题不同; 加密面那件一律在前).

**计数口径与现取命令**(件数是观测值不是定值, 引用前现取):

| 数 | 现取命令 |
|---|---|
| 本目录 .patch 件数 | `ls -1 *.patch \| wc -l` |
| series 总行 / 注释 / 生效 | `wc -l series` / `grep -c '^#' series` / `grep -cE '^[^#]' series` |
| generic 三层 | `find target/linux/generic/backport-6.6 -type f \| wc -l` 等 |
| 三层 files | `find <目录> -type f \| wc -l` |
| 已固化件 | series 注释区 `# [已固化]` 行 |

对账恒等式(用当次读数代入): series 总行 = 注释行 + 生效行; 生效行 + 已固化件 = 磁盘 .patch 件数. 两个式子对不上就说明 series 与磁盘脱节.

## 3. 固化机制(六件已固化)

**固化** = 把补丁的改动内容并入 files-6.6 的源文件, 补丁文件保留在目录但从 series 生效区移入注释区(行首 `# [已固化]` 加去向说明). 动机是压缩叠打面的比对噪音, 只用于 dts 类小面.

**禁止部分固化与重新生效**: patch -f 遇到"内容已应用"的补丁判 FAILED 并以退出码 1 结束, `patch-kernel.sh` 捕获非零后 `exit 1`, **构建中断**; 它不反向删除内容(反向删除只发生在 patch -t 或 -R 之下, 本仓不使用这两个参数, `patch --help` 的 `-f` 定义为 "Like -t, but ... assume unreversed")。同一文件上的补丁要么全部固化退出, 要么都不固化; 让已固化补丁回到 series 生效区等于引入构建失败.

已固化六件(全部去向 mt7988a.dtsi, 999-2005 另含 mt7988d-rfb.dts):

| 补丁 | 内容 | 去向 |
|---|---|---|
| 999-2000 | sgmii/usxgmii phys 移动 | mt7988a.dtsi |
| 999-2005 | cpufreq cooling 设备 | mt7988a.dtsi + mt7988d-rfb.dts |
| 999-cpufreq-03 | efuse 校准数据启用 CPU 电压 | mt7988a.dtsi |
| 9991 | hnat 节点注入 | mt7988a.dtsi |
| 9992(原件) | dtsi 四 hunk; pcie 两 hunk 拆为 9992-pcie-mediatek-gen3-shutdown-fix.patch 继续生效 | mt7988a.dtsi |
| 9993 | wifi 块替换加 simple-mfd | mt7988a.dtsi |

上游刷新已固化补丁时的处置: `git diff` 看上游改了什么 -> 净改动手工并入 files-6.6 对应文件 -> 确认 series 注释登记仍准确 -> 模拟两遍对跑零差异 -> 提交. 不可让已固化内容重新进入生效区.

## 4. 叠打面与"读哪份源码"

- `mtk_eth_soc.c` 与 `mtk_eth_soc.h` 被多件补丁叠打(件数用 `grep -l` 现取), 且它们**不在 files-6.6**(vanilla 有, MTK 全用补丁改). 判"某件是否真的改 mtk_eth_soc.c"要看补丁 `+++ b/` 行是不是真在 diff 头里, 不能只 grep 文件名(999-2745 文件名不含 mtk_eth_soc 却命中正文模式, 是反例).
- 叠打面**不固化**: 固化需要把 vanilla 叠加全部补丁后的整文件最终形态放进 files, 上游 refresh 这些补丁时 diff 对照会从补丁文件级恶化到源文件级, 内核小版本升级的冲突面也变大. 固化仅限 dts 小面.
- **"读 files 源码等于读编译源"按文件逐个判, 不按目录推广**: mt7988a.dtsi 成立(改它的补丁只有已固化六件, 两树零差异); `mtk_hnat/hnat_nf_hook.c` 不成立(999-3067 继续叠打 4 处, 构建树 = files 版本加那 4 处). 同一判据在不同文件上结论可以相反.
- vanilla 6.6 各小版本的 arch/arm64/boot/dts/mediatek/ 目录零个 mt7988*(mt7988 主线支持在 6.7+): mt7988a.dtsi 完全由本仓库控制, 这是 dts 固化没有上源基线风险的事实基础. 判据: 在 vanilla 源码树的该目录下 `find -name 'mt7988*'` 零命中.

## 5. 验证方法(改补丁或 files 后必跑)

**本地模拟**(判据 (a) 补丁干净应用的唯一可行路径; 本机没有历史 build.log):

1. 取一份 vanilla 源码复制到 /tmp(基底版本必须等于 include/kernel-6.6 的 LINUX_VERSION-6.6; 用旧版本做基底会得到假阳性--补丁在旧基线上"成功"是 offset/fuzz 命中的错位, 真实上下文在新基线).
2. 三层 files 依次覆盖进模拟树(generic/files -> mediatek/files -> mediatek/files-6.6).
3. 四层补丁按序真打(backport -> pending -> hack -> 本目录 series), 与 KPATCH 同语义 `patch -f -p1`; 不要用 dry-run 代替真打(dry-run 不暴露 reversed 反向行为).
4. 与构建树 diff -r 对照: 共有文件零差异是源码面一致的判据; Only in 构建树应全是编译产物与生成物(arm64 crypto 的 *-core.S 是 perlasm 生成物, Makefile 的 clean-files 行自证).
5. 固化类改动用**两遍对跑**验收: 改动前模拟一遍, 改动后模拟一遍, 两个模拟树 diff -r 必须零差异(等价搬移的判据).

**真实编译流对照**(防模拟与真实不一致): `make target/linux/clean && make target/linux/compile V=s` 重打全链, 从日志提取每件补丁的 Applying 段与 Hunk 状态, 与模拟记录逐件对照. 已实证一次: 补丁文件名序列与状态(offset/fuzz 分布)逐位一致.

**判读口径**: offset/fuzz 成功是常态(上游基线漂移), FAILED/Reversed 才是故障. 判补丁的改动行是否已进入构建树, 要用构建树目标文件的形态与补丁 `+` 行逐字比对, 不要对 vanilla 单件 dry-run(叠打面单件干跑的 offset 数字是假象). reversed 判定靠"反向匹配"(所有 `+` 行与上下文按序在目标文件里), 但 `-f` 下即使判出 reversed 也只是 FAILED 并中断构建, 不反向改写文件(用四种输入构造实测).

## 6. 硬约束

- 新增或改名补丁必须同步 series 一行, 否则静默不生效.
- 不可让已固化补丁重新生效; 同一文件的补丁不可只固化一部分.
- 改 files-6.6 的 dts 或本目录补丁后, 模拟验证通过才可提交(第 5 节).
- 本目录文件里的 ECR 注释形态 `/* ECR-v11-XXX: 防什么/为何改, 技术机制 */`; 文件头变更索引块有必要就留. 编号体系与映射见 0601.
- 行号会随叠打漂移, 引用行号必须标实测时点, 定位以符号名与函数名为准.

## 7. 文件地图

- `series` -- 生效清单加注释区(已固化登记, 维护纪律注释). 本目录唯一的开关.
- `AGENTS.md` -- 本文件.
- `*.patch` -- 补丁文件(件数现取); 文件名前缀 999-xxx 是 MTK SDK 形态编号, 100-499 是上游编号系; 重号组的判据见第 2 节.
- 已固化六件 -- 文件保留只作历史, series 注释区登记.

## 8. 与其他文档的分工

本节列的四份文档全部在 0802 文档保管仓的 `docs/`（本仓根目录没有 `docs/`, 不要在本仓找）, 按绝对路径读:

- 0802 的 `docs/06-device/0605` -- 补丁清单, 固化史, 上游处置流程, 件数漂移的同步对象(与本文件计数口径必须一致; 不一致时用本文件第 2 节的现取命令重新裁决并同步 0605).
- 0802 的 `docs/05-research/0537` -- 缺陷形态, 验证判据, 待验证清单.
- 0802 的 `docs/05-research/0538` -- 加密面补丁(999-2700 系)的移植形态与 25.12 对照.
- 0802 的 `docs/06-device/0601` -- ECR 编号到提交的映射与技术记录.

## 9. 典型维护场景(具体怎么处理)

**新增一件补丁**: 补丁文件放进本目录 -> 在 series 登记一行, 位置就是应用序(想清楚它叠打在哪些件之后, 上下文行必须与叠打后的形态匹配)-> 本地模拟真打 -> 与构建树 diff, 共有文件应零差异 -> 提交(补丁与 series 同笔).

**修改一件补丁内容**: 改文件 -> 本地模拟真打(这件的 offset/fuzz 变化是常态, 只看有没有 FAILED/Reversed)-> 若同时改了 files, 再跑两遍对跑 -> 提交. 叠打面的补丁改内容后, 后续叠打同文件的补丁也可能跟着变 offset, 模拟会一并暴露.

**固化一件 dts 补丁**: 内容按 hunk 逐段并入 files-6.6 对应源文件 -> series 里该行移入注释区, 加 `# [已固化] 文件名 -- 去向` -> 检查同一目标文件的其他补丁是否也要固化(必须同批处理, 见第 3 节)-> 改动前后各跑一遍模拟, 两棵模拟树 diff -r 零差异 -> 提交.

**内核版本升级**: 目录后缀(backport-6.6 等)与 files 的 wildcard 都跟着 include/kernel-6.6 的 LINUX_VERSION 走 -> 新基底上跑全链模拟(每件看 offset/fuzz/FAILED, FAILED 逐件修)-> 重建构建树做真实编译 -> 件数与清单同步 0605. 升级中删除的补丁要在 series 与 0605 同步删.

**上游 pull 后的补丁 refresh**: 先看上游对本目录的改动(`git diff` 补丁文件)-> 已固化六件之一被上游改了走第 3 节的处置流程 -> 生效补丁被上游 refresh 的, 决定接受新版还是保留本地版(保留本地版时下次 pull 还会冲突, 要在提交信息写明)-> 全链模拟 -> 提交.

**怀疑某补丁没生效**: 先查 series 有没有它(没登记就静默不生效)-> 再查构建树目标文件形态是否含它的 `+` 行(这是改动行是否在场的判据)-> 最后查应用序里前面的补丁是否把它改没了(叠打覆盖).
