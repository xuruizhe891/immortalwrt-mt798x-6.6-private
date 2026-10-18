# hook 调整规划稿(2026-10-18)

> 定位:本轮调整的执行规划, 也是未来 GUIDE 的指引底稿 -- 设计总纲与分层设计节写明每层"为何这么做/这样执行/这样妥协", 是理解当时设计与取舍的唯一出处.替代 CONTEXT-20261017-01-hook调整计划.md 的计划部分;历史裁决过程保留在该文件,本稿吸收其有效决策.
> 格式:每项 = 目的 / 现在问题 / 历史问题 / 计划重构逻辑 / 拦截原因与目的(第 12 条要求:分析拦截的原因和目的,拦截松的写明特殊原因).
> 范围:已确认项全量(2026-10-18 收口).文案模板当前最优解见 9.1 区域一至区域十八(非终局, 可演进);注入逻辑见设计 3/6(判定层生成 text 字段, sh 只执行).
> 写作纪律:注释即说明书 -- mjs 函数必有解释,跨文件或外联重要函数解释清楚,修代码顺便修注释,能简化就简化;注释自足 -- 注释写当前状态的"是什么/为什么",不引用本稿内部编号(设计 N/细节 N/历史裁决号),编号引用造成注释与本稿双重维护(本稿演化后注释成死引用),理念唯一出处是本稿设计总纲,注释与本稿各自独立成立;跨文件协议双处描述加互指 -- 无法自动同步的协议字段(输出 JSON 字段清单等)在两个文件各写完整清单,并写明改哪边必须同步哪个文件的哪个函数/分支/定义(用户裁决 2026-10-18, 不做指针化单处引用);协议取值域参数(kind 等)注释分层 -- 文件头注总体(取值清单与语义),对应代码区间注详细用法(用户裁决 2026-10-18);新写入标点半角,英文词首现给中文定义.
> 抽象标准:原来的抽象(函数化)不符合的,优先直接重构,不迁就旧结构;只为现存重复收口,不为未来预留 -- 零消费的预留抽象删除(如 joinedTexts 曾定义无调用).

## 官方实现知识点(kimi-code packages/tree-sitter-bash, 2026-10-18 重读加固)

> 用途:判定层上游依赖的速查 -- 常用函数/定义/契约的原文出处与文件区间, 免全文件查找. 共享层与 R 常量的跨函数引用指针指向本节.

文件地图(区间为当次读取行号):

- src/index.ts(1-4):导出聚合 -- node/budget/parse/grammar 四模块.
- src/parse.ts(1-46):parse 入口, ParseResult 判别联合, 退出契约三条.
- src/node.ts(1-121):SyntaxNode 接口, SyntaxNodeBuilder, descendantsOfType.
- src/budget.ts(1-69):ParseBudget/Aborted, 默认预算 50 毫秒/50000 节点.
- src/grammar.ts(1-134):静态语法表 -- 重定向操作符 11 个(含 <>, 0.25.0 解析不了但真实 bash), 特殊变量 9 个, 声明/unset 关键字, 保留字, 表达式优先级与操作符表.
- src/parser.ts(1-3787):递归下降核心 -- 一语法规则一方法(parseList/parsePipeline/parseCommand...), 节点范围与子布局对齐 tree-sitter-bash 0.25.0.
- src/lexer.ts(1-839):词法与平衡扫描(MAX_SCAN_DEPTH=1024, lexer.ts:99).
- dist/index.mjs:构建产物 -- 打包只含它(package.json files 仅 dist), 判定文件(bashGuard/dangerous-command-ask)天然不在包里(2026-10-18 确认);拷贝它作为同步对象是保守行为.

核心契约(parse.ts 1-46 逐条):

1. 预算耗尽(时间或节点数) -> { ok:false, reason:'aborted' }, Aborted 异常不外泄.
2. 畸形输入 -> { ok:true, hasError:true } 带 ERROR 节点/部分节点(解析器恢复后继续).
3. 解析器内部 bug 兜底 -> program 根加全源 ERROR 子节点, hasError:true -- 不抛异常也不报 aborted(预算没到, 下游在降级树上继续工作).

节点 API(node.ts 1-121):

- SyntaxNode 字段:type/text/startIndex/endIndex/isNamed/parent/children/namedChildren.
- 与 tree-sitter 的刻意偏差:偏移是 UTF-16 码元(非 UTF-8 字节);text 创建时预计算, 恒等于 source.slice(startIndex, endIndex).
- children 含匿名节点(标点/关键字), namedChildren 只命名节点;descendantsOfType 只遍历命名后代(不含 root 自身), 显式栈防深树爆栈(node.ts 104-121).

预算机制(budget.ts 1-69):tick 每节点计数加时限检查, progress 只查时限(长扫描循环用);默认 50 毫秒/50000 节点, 本分析器用 200 毫秒/50000(环境变量 ANALYZER_TIMEOUT_MS/ANALYZER_MAX_NODES 可覆盖, 测试降级注入用).

深度守卫(parser.ts 22-39 注释, 上限值实测):词级替换 MAX_SUBSTITUTION_DEPTH=150(parser.ts:79);复合命令 scopeDepth, ${} 嵌套 literalDepth, 表达式括号 exprDepth 后三者共用 MAX_PARSE_DEPTH=500(parser.ts:67);lexer 扫描 MAX_SCAN_DEPTH=1024(lexer.ts:99).超限是局部降级(ERROR 节点/复合关键字回落普通命令), 不爆栈不整体放弃 -- 8 层嵌套实测 degraded:true 正是此机制与 hasError 补扫的组合.

与判定层的接口(引用指针):

- 判定层 import { parse, descendantsOfType } from './tree-sitter-bash.mjs'(dist 拷贝).
- 依赖的节点类型字符串(command/command_name/word/number/file_redirect/heredoc_redirect/command_substitution/process_substitution/variable_assignment/simple_expansion/redirected_statement/pipeline)与 tree-sitter-bash 0.25.0 命名一一对应(node.ts 1-4).
- 共享层与 R 常量注释的跨函数引用写"见官方实现知识点节", 免全文件查找.
- 上游同步原则:拷贝对象为 dist/index.mjs;上游文件名/结构漂移跟随(名字变跟着变), hash 对账结果更新 AGENTS.md 记录.

树形构造细节(2026-10-18 扩展阅读补充, 均影响判定层, 行号为当次读取):

1. heredoc_redirect 吞入行剩余(parser.ts 1739-1754 注释, 1805-1879 swallowAfterHeredoc): 行上的参数/重定向/管道尾/&& || 尾/;/& 后续语句全部嵌入 heredoc_redirect 节点(参考语法同此, 为树无重叠). `cat <<E; echo x` 的 echo x 也在该节点内 -- 判定层取本命令直接子重定向与 label 归属时须按嵌套关系处理(与 重定向归属重建直接相关(见设计 2d)).
2. 一行一个 heredoc(parser.ts 1746-1753 注释, 1789-1802 parseBrokenHeredoc): 同行第二个 << 降级 ERROR 不排队 body, 后继行按普通命令解析(参考对 `cat <<A <<B` 同样报错).
3. file_redirect 目标贪心(parseFileRedirect, parser.ts 1689-1720): 命令名之后的重定向贪吃目标词(`cmd > out arg` 的 arg 归重定向不是参数), 前缀位置恰吃一个(`> a cmd x` 的 cmd 仍是命令名).
4. command 子布局(parseCommand, parser.ts 1430-1504): [前缀(variable_assignment/前缀重定向), command_name(一个 literal 子), 参数词, 内联 herestring, 尾随 subshell]; trailing 重定向由 redirected_statement 包裹; `foo (ls)` 的 subshell 是 command 子 -- 参数提取须排除非词子节点.
5. 词的多片形态(parseLiteralPieces, parser.ts 1948-2071): 多片包 concatenation, 单片直返; $"..." 起始是 translated_string; 纯数字片是 number. concatenation 不是 word, 词提取遇到按动态处理(官方 literalText 对它返回 undefined 丢弃).
6. $(< file) 特殊形态(parseCommandSubstitution, parser.ts 2661-2668): 内层为纯 file_redirect/herestring 的 redirected_statement 时拆壳, file_redirect 直挂 command_substitution.
7. 无名前缀组装(assembleNamelessPrefix, parser.ts 1531-1540): 纯赋值是 variable_assignments(多)/variable_assignment(单), 赋值与重定向混合是 redirected_statement, 均无 command 节点.
8. 扫描层六类干扰防护(scanBalancedStatements, lexer.ts 242-269 注释): case 模式收尾的 ) 不计数(词法近似语句位置, `echo case` 不混淆), heredoc body 整体跳过, (( 算术整体跳过(防左移 << 误判 heredoc), 注释行跳过(透过续行回溯判断前导), ${}/$[] 平衡跳过, [ ]/[[ ]] 平衡跳过. 步骤 1 所得"扫描层修复"即这六类 -- heredoc 树形正确性的基础.
9. 深度超限三形态: 词级替换超 MAX_SUBSTITUTION_DEPTH 返回 ERROR 加 hasError(parseScopedStatements, parser.ts 302-312); 复合关键字超 MAX_PARSE_DEPTH 回落普通命令(parseCompoundGuarded 545-559); subshell 超深按 token 跳到匹配右括号, 词内括号不干扰计数(parseSubshell 595-615).
10. case_item 内 esac 不作参数(parser.ts 1479-1482, caseItemDepth): 解析器已知近似, case 内命令以 esac 为参数时在此截断.
11. 前缀赋值禁用保留字解读(parser.ts 494-496): `x=1 if ...` 的 if 是普通词, 影响 VAR= 剥离与关键字判定的交互.
12. heredoc_body 内容(parseHeredocContent, parser.ts 3690-3745): quoted delimiter 的 body 不解析内容(completeHeredocs 1887); body 内 $' 非 ANSI-C; 每个裸块(含开头)成 heredoc_content 节点.
13. materialize(parser.ts 3753-3787): Frame 树两遍转 SyntaxNodeBuilder(先建节点后挂子), 显式栈防深树, 不再计预算.

判定文件参照(2026-10-18 扩展阅读补充, 细节 4/5 名单对照源, 两文件全文已读):

- bashGuard.ts(523 行, packages/agent-core-v2/src/features/tower/): Tower 保护区 veto 专用, 解析失败即 veto(与我们降级宁拦勿放同向). 名单: PRIVILEGE_WRAPPERS=sudo/doas 加 PRIVILEGE_VALUE_OPTIONS 18 项(2026-10-19 实测订正, 原记 15); LAUNCH_WRAPPERS=env/command/exec/nohup/builtin/nice/time 加 WRAPPER_VALUE_OPTIONS 13 项; NESTED_SHELLS=sh/bash/dash/zsh/ksh/ash(-c 载荷递归解析, 深度 4). busybox 剥 applet 递归(我们裁决不剥, 词级直拦, 有意差异); normalizeCommandName=basename 加小写加去 .exe(2b 归一出处); 动态操作数 DYNAMIC_OPERAND 含 $`*?[\]{}, git 路径 dropped 直接放行(与我们"剥离失败驳回"相反, 有意差异).
- dangerous-command-ask.ts(377 行, packages/agent-core-v2/src/agent/permissionPolicy/policies/): ask=UI 权限请求(四档改名根源); 解析失败降 unanalyzable, yolo 放行非 yolo 询问. 与 bashGuard 同名名单漂移: LAUNCH_WRAPPERS 无 time; WRAPPER_VALUE_OPTIONS 9 项(2026-10-19 实测订正, 原记 8); 动态操作数 UNSAFE_OPERAND 含 ~ 不含 {}. SIMPLE_DANGEROUS_COMMANDS 11 词(shutdown/halt/poweroff/reboot/bcdedit/diskpart/format/restart-computer/stop-computer/mkfs/wipefs)加 mkfs. 前缀变体(细节 5 须核对 mkfs 变体覆盖); init|telinit 并判, 参数含 0 或 6 拦(细节 5 telinit 方案出处); systemctl 危险子命令 poweroff/reboot/halt/kexec 加 SYSTEMCTL_VALUE_OPTIONS=-H/--host/-M/--machine(细节 5 除 kexec 外三个须核对现状 SYS_SUB); dd 仅拦 of= 指向非白名单 /dev 设备(DD_SAFE 8 项: /dev/null/zero/full/random/urandom/stdin/stdout/stderr, of= 指向普通文件不拦); rm 仅拦 -rf 组合, 操作数全在 /tmp 与 /temp 且无 .. 时豁免(RM_SAFE_TEMP_ROOTS 是两根, 此前记 /tmp 一处, 现更正); command -v/-V 豁免仅此文件有(2c 豁免规则出处, 双文件漂移第三处).

mjs 消费点映射(2026-10-18 副本 bash-analyzer.mjs 1100 行全文复核后补, 行号为副本 -- 重构定位用, 免重读源码):

- heredoc 吞行(树形细节 1)→ redirsOf 形态一(副本 154-172)的 descendantsOfType(st,'file_redirect') 会把 heredoc 吞入的重定向一并收给外层命令; judgeHeredoc 后缀形态(909-933)与 judgeBareRedirect 的 heredoc 排除(765)也依赖该树形.
- 重定向目标贪心(树形细节 3)→ redirsOf 取"最后一个 word"当目标(162/169), 贪心形态(`cmd > out arg`)取到 arg 不是 out -- 设计 2d 重定向归属重建一并修目标提取.
- command 子含尾随 subshell 与内联 herestring(树形细节 4)→ argsOf 跳过清单只有 command_name/file_redirect/heredoc_redirect(127-136), subshell/herestring_redirect 混进 args; 其注释的参数类型清单与实现不一致(注释即说明书要修).
- 词的多片形态(树形细节 5)→ wordTexts 只收 type==='word'(175-179), string/raw_string/concatenation 参数提取不到(`rm "a b"` 漏操作数, 引号短选项 `crontab "-r"` 不判) -- 2a 字面量提取按官方 literalText 四形态收口(word/number/raw_string/string, concatenation 按动态).
- $(< file) 形态(树形细节 6)→ 2d 新增的嵌套内写入判定须识别 command_substitution 直挂 file_redirect(无 redirected_statement 包装)这一形态.
- 无名前缀组装(树形细节 7)→ variable_assignment 子进 args(gitSubcmdIdx 642 特意跳过它); `> out` 纯形态走 judgeBareRedirect(760-775).
- 前缀赋值禁用保留字(树形细节 11)→ 执行器剥离的 VAR= 跳过(isExecCandidate 276 正则)与关键字分派的交互面.

副本现状缺口清单(2026-10-18 全文复核, 与实测/裁决对齐, 按执行顺序总览逐条销号):

1. isExecCandidate 启发式(274-277)带值选项值错位(`env -u PATH rm` 漏拦, 实测) -- 执行序步骤 4 名单法改造.
2. find -exec 只剥一层执行器(437)/xargs 取第一个非选项词当命令位(448), 与主流程链式剥离(1056-1060)三处不一致(`find -exec env A=1 rm`, `xargs env rm` 实测漏拦) -- 执行序步骤 4 三处统一为命令位定位函数.
3. crontab 只判短选项组合正则(405), `--remove`/`--force` 长选项漏(实测) -- 执行序步骤 4 附带修复.
4. 名单缺失: doas(judgePriv 307)/telinit(judgeSystem 378)/ksh 与 ash(INTERPRETERS 272, judgeCodeExec 876)/busybox(无分派)/systemctl kexec(SYS_SUB 369 缺 kexec, 实测漏)/apt(无分派) -- 执行序步骤 7.
5. command -v/-V 误拦: command 在 EXEC_WRAPPERS(269), `command -v rm` 剥到 rm 触发 DESTROY dead(实测) -- 2c 查询豁免规则.
6. 动态命令名: commandNameOf 对空名(`$cmd foo`)返回 ''(139-145)走 DEFAULT_JUDGES 全不命中放行(实测); 拼接名(`x$y`)取第一个 word 后代按字面量 'x' 判定 -- 2b 判据按 command_name 子节点类型判"非单字面即动态", 两形态都要覆盖.
7. redirsOf 过收集与目标错位(154-172): 嵌套内/ heredoc 吞入的重定向归给外层命令(`cat <(ls > /tmp/y)` 的 label 归属错, 实测 6.2), 贪心形态目标取错 -- 2d.
8. hit 每桶只记第一个(110-112), 同桶多命中丢展示 -- 设计 3 展示优先级归并加 "; " 拼接.
9. allow 输出不带 degraded(117), 与拦截分支(115)不对称 -- 执行序步骤 3.
10. WRITE_CMDS 含 awk(674)但 COMMAND_RULES 的 awk 只挂 judgeEvidence(972), 分派不到 judgeWrite, 死条目 -- 细节 7 与执行序步骤 4 删除.
11. judgeParamInterpreter 只认 -c/--command 精确词(945), `-xc` 组合形态漏(设计 4 已记) -- isShellCFlag 单一来源.
12. THRESHOLD_FILTER_TOOLS=2(255) -- 细节 7 改 3.
13. stash 只拦 clear/drop(603), pop 漏拦(裁决 pop 归 backup) -- 执行序步骤 8.
14. GIT_TABLE(581-608)无 merge/switch/commit --amend/bisect 行 -- 执行序步骤 8 新增.
15. judgePipelineExec 的 plCmds 含命令替换内 command(343), 管道位置序列过收集 -- 已知面登记(轻度, 不改).
16. 降级表 10 项散在各族章 -- 执行序步骤 6 集中常量区.

## 设计总纲与分层设计(未来 GUIDE 的指引底稿)

> 本节写明每层"为何这么做 / 这样执行 / 这样妥协" -- 这是理解当时设计与取舍的唯一出处, 未来 GUIDE 以本节为指引重写.
> 非终局声明:本稿一切条目(含区域一至十八文案,四档命名,阈值取值,名单边界)都是当前最优解, 不是终局定论 -- 可随理解深化演进, 演进方向是更简单与更有效, 不是"定了就不能改"; 保留裁决记录是为了让演进知道当初为何这样定, 而不是锁死选择.

### 连串问题的四个根因(2026-10-18 扩展阅读发现, 重构的出发点)

> 单点 bug 修补已证明发散(修一个漏一个) -- 连串症状共享同一根因: 一个抽象缺失牵出一串形态问题. 重构目标是把根因收口, 症状随之消失.

| 根因(缺失的抽象) | 牵出的症状串 |
|---|---|
| A. 字面量提取层(节点到可判文本) | wordTexts 只收 word: 引号参数全漏(`rm "a b"`/`crontab "-r"`/`kill "-9"`); commandNameOf 取第一个 word 后代: 拼接名 `x$y` 按 x 判; 各判定自行处理 number/string/concatenation 或漏处理; 归一无处安放 |
| B. 命令位定位层(哪个词是真实命令) | `env -u PATH rm` 错位; `find -exec env A=1 rm` 与 `xargs env rm` 漏; 三处剥壳能力递减; 剥不动不驳回; `command -v` 查询误拦; VAR=/时长词/占位符规则散落 |
| C. 重定向归属层(哪个重定向属于哪个命令) | redirsOf 全收集后代: heredoc 吞行与嵌套内重定向误归属(6.2 label 错位); 目标取"最后一个 word": 贪心形态取错; 嵌套内写入无显式判定(6.3 靠歪打正着) |
| D. 展示与裁决耦合(hit 一槽两用) | 每桶只记第一个: 多命中丢展示; label 首中漂移(9.2); priority 无处安放 |

另有两处结构错位: 文案生成位置错层(message 注释仍写 sh 模板层分派, 与方案二冲突); 降级表散在族章(全局兜底路径混进族判定).

### 分层设计

#### 1. 解析层(tree-sitter-bash.mjs, dist 拷贝)

职责: 文本到语法树. 为何这么做: 错误的树导致错误的判定, 解析正确性优先; 官方解析器是唯一上游, 改拷贝即断同步. 这样执行: 不改 dist 拷贝, hash 对账整体替换, 预算与退出契约按官方(aborted/hasError 见官方知识点节). 这样妥协: 接受官方树形怪癖(heredoc 吞行/重定向目标贪心/case_item 内 esac 截断等, 见知识点节树形细节), 在语义层适配而不是改解析器 -- 解析正确性是共用资产, 判定层适配成本低于维护分叉. 接口: parse/descendantsOfType.

#### 2. 判定语义层(共享层重建, 本次重构的重心)

职责: 节点语义到判定语义的唯一转换层 -- 四个单一来源抽象, 所有 judge 不再直接消费节点类型. 为何这么做: 根因 A/B/C 都在这里收口; 判定逻辑被迫处理词法细节是全部连串症状的共同结构. 这样执行: 四个抽象一次建齐, 消费点全部改走新接口(词提取/命令名/命令位/重定向归属), 旧行为逐条实测对照. 这样妥协: 见各抽象.

语义层契约(2026-10-18 漏点连发后架构评估定, 替代"消费点全走新接口"的人眼清单验收 -- 清单本身不全导致步骤 2a 自我验收失真):

1. 产出完整性: 提取函数的产出必须含消费判定所需的全部语义, 消费点拿到产物后不需要再碰节点 -- redirsOf 曾把重定向压扁为目标字符串(丢方向、丢 string 目标), 消费点无从判定读写, 方向误拦与 string 误放同根.
2. 边界规则: 判定文本一律经语义层入口 -- textOf(单节点去引号)/wordTexts(词表)/commandNameOf(命令名归一)/redirsOf(写方向重定向目标), 族章 judge 与 stage 禁止直接读取节点 .text 做判定; 树形结构遍历(.type/.parent/children 判容器与归属)是跨命令 stage 与提取函数的职责, 不受此限(否则结构判定无从做); 语义层内部转换点是全文件唯一读 .text 的位置, 这也是机械验收的白名单划分依据.
3. 机械验收: grep '\.text' 全文件白名单核对 -- 族章区零出现, 共享层转换点逐行列白名单; 此项进执行序集中实测轮, 不靠人眼清单自证完成.

**2a 字面量提取(literalOf: 节点到文本或动态标记)**

- 为何这么做: 根因 A. 节点类型语义渗进判定, 每个判定各自处理或漏处理.
- 这样执行: 语义对齐官方 literalText(判定文件参照节): word/number/raw_string/string(纯 string_content)提文本; concatenation/expansion/simple_expansion/command_substitution/ansi_c_string 等一律"动态"标记不提取; 全部消费点(选项判定/操作数清单/gitSubcmd 词表/重定向目标/命令名)改吃它的产物; API 双入口 -- textOf 单节点去引号(判定条件逐节点的消费点用, isShellCFlag/前驱选项名/子命令词这类), wordTexts 数组词表(遍历判定的消费点用), 两入口共用同一去引号实现.
- 这样妥协: 动态不深挖 -- concatenation 里的静态片段不提取, 整词按动态(提取目的是判定安全, 宁粗勿错); 动态参数的保守方向: 豁免类判定遇动态视为不可豁免(宁拦勿放), 触发类判定遇动态保留触发.
- 实现变体(2026-10-18 执行时定, 简单第一位): 落地为 wordTexts 收宽而非 literalOf 新函数 -- string/raw_string 去外层引号提内容, word/number 与其余 named 节点(含 concatenation/动态替换)按原样 text 整词给出, 不拆静态片段; "动态标记"以原样文本的匹配性质实现(精确豁免不命中即不可豁免, 宽松触发不被阻断), 消费点 API 维持文本数组零改名. 数字提取双函数(extractNums/extractOptionNums)独立于词表(区分 number 节点与粘连 word), 引号包裹数字参数判定不到维持现状登记已知面: head/grep 类无数字即拦方向保守, git log -n "5" 放行为漏(罕见形态). 消费点补收: judgeSystem 的 init 0/6 判定从自行按 type 判 word/number 改走 wordTexts 词表(引号形态 "0" 可命中); 消费点补收二(2026-10-18 分段审查发现步骤 2a 执行残留, 引号形态实测漏拦): judgeCodeExec 的 isShellCFlag 输入与 INLINE_OPT 表分支从 a.text 改走 wordTexts(sh "-c" ls 与 python3 "-c" print(1) 曾放行), judgeGit 的 gsub 与 gitSubcmd 的子命令词改走 wordTexts(git "push" origin main 曾放行); 消费点补收三(2026-10-18 审查实测发现): extractOptionNums 的前驱选项名匹配从 prev.text 改走 textOf 去引号(grep "-m" 5 f 曾漏拦 -- 选项词匹配属本层选项判定收口, 既有例外裁决只限数字提取), textOf 从 wordTexts 拆出作单节点去引号底层, wordTexts 改为 map 复用. 已知面维持登记并补全变体: 引号包裹的数字(grep -m "5")与引号包裹的粘连选项(grep "-m5")仍判定不到 -- 数字提取双函数独立于词表是既定裁决, 不为此改节点类型判定.

**2b 命令名判定(nameOf: 命令名到归一文本或动态)**

- 为何这么做: 根因 A 在命令名上的投影 -- 空名(`$cmd foo`)放行, 拼接名(`x$y`)按 x 判, 动态命令名两形态都绕过.
- 这样执行: command_name 的命名子恰为单字面(word/string/raw_string/number; 树结构取证 2026-10-18: $cmd 是 simple_expansion 单子, x$y 是 concatenation 单子)则提取并归一(basename/小写/去 .exe, 原 7.3 归位本层); 否则(空名与动态)返回空串, 主流程见空串命中 deny(CODE_EXEC 族"内容不可审"语义, 原 7.10 落地)并跳过分派; 各 stage 消费点对空串不匹配名单自然跳过, 动态拦截统一在主流程一处; 归一内置后调用点外层 baseName 冗余随之去除.
- 这样妥协: 归一是预防式(本环境 Linux 少触发), 做在本层一行函数; 动态命令名只拦不解析(替代指引在文案区域十三).

**2c 命令位定位(commandAt: 词序列到真实命令词)**

- 为何这么做: 根因 B. 启发式猜不对带值选项, 三处剥离能力递减, 剥不动就漏拦.
- 这样执行: 名单法单一函数(执行器包装/带值选项/VAR=/时长词/xargs 占位符, 名单语义见细节 4 第 1 点), 三处消费(主流程剥离/find -exec/xargs)统一, 形态差异只在起扫位置; `command -v/-V` 查询豁免为本函数规则之一(原 7.2 归位); 剥不动/动态/带值选项值不可靠 -> 放弃判断一律驳回(宁拦勿放, 与解析降级同哲学).
- 这样妥协: 名单维护成本换判定精确(选项语义因命令而异, 名单必须逐项核对, 启发式必错位); 官方两文件名单自身漂移, 对照整理而不照搬; xargs 其余带值选项(-a/-E 等)的值恰为 rm/unlink 时误拦方向登记为已知面.

**2d 重定向归属(redirsOf 重写 + 嵌套内写入判定)**

- 为何这么做: 根因 C. 过收集歪打正着(嵌套内写入靠外层误归属才拦住)不可持续, 贪心目标取错, label 归属错位.
- 这样执行: "本命令的直接子重定向" = command 直接子 加 redirected_statement 直接子, 不递归后代; 目标取 file_redirect 的第一个 destination(树形细节 3: 贪心吞入的后续词不是目标); heredoc 吞入的重定向不归外层命令(树形细节 1); 新增嵌套内写入判定 -- process_substitution/command_substitution 子树内的非豁免 file_redirect 按写入拦, label 指向内层命令, 6.1/6.2/6.3 三形态由显式判据同时满足(三形态裁决见细节 7).
- 这样妥协: 6.1 显式写入放行是用户裁决的拦截松(名单外命令的重定向属转存/生成, 特殊原因见细节 7); heredoc 吞行的复杂形态(管道尾/后续语句嵌入)只按"不归属外层"处理, 不做更细语义切分 -- 30 秒可读优先.
- 实现定稿(2026-10-18 树结构取证后定): file_redirect 子是直接 word 列表无 destination 包装节点(贪心形态 cmd > out arg 两词并列), 目标取第一个 word; 后缀形态只取父恰为 redirected_statement 时的直接子, 取消跨层上溯(实测四种 parent 链: 管道与布尔的重定向都在命令级直接父, 跨层上溯正是嵌套错位根源 -- sort 无自己重定向时父是 process_substitution, 旧 while 会穿到外层 tee 的重定向); 前缀形态取 command 直接子; 新增 judgeNestedWrite 挂阶段三(process_substitution 与 command_substitution 容器内 file_redirect 非豁免即命中, label 取 file_redirect 最近 command 的归一名); 方向区分(2026-10-18 分段审查发现误拦后补): 重定向按操作符方向判定, 只有写方向(>, >>, >|)是写入, 读方向(<, <>)不算 -- redirsOf 只收写方向目标, judgeNestedWrite 与 judgeBareRedirect 无 command 分支同判(实测 cat < /tmp/in.txt 被判"重定向写入"误拦, 裸 < /tmp/x 被判"裸重定向清空"误拦, 输入重定向是读不是清空; heredoc_redirect 是独立节点类型本就排除); 目标类型补全(2026-10-18 审查发现): 目标词不只 word, string/raw_string 目标(> "out file")也收并经 textOf 去引号 -- redirsOf 与 judgeNestedWrite 曾只认 word 类型跳过 string 目标, echo hi > "out file" 曾误放.

#### 3. 命中收集层(hits/finalDecision)

职责: 多命中归并为单裁决加单条展示. 为何这么做: 根因 D -- hit 一槽两用(既定裁决又当展示)导致多命中丢展示与首中漂移. 这样执行: hit(action, region, label, reason, kind, priority); 四桶裁决序不变(refer_user>deny>backup_gate>discipline); 桶内按展示优先级归并(组合筛选 > 单工具截断/排除 > 写入 > 其余, 数字仅排序用), 全部命中按优先级降序以 "; " 拼接, 同 kind 同 label 的重复命中合并为一. 这样妥协: 展示优先级表是人为排序(可演进); 拼接不做去重之外的智能合并 -- 展示是目的, 语义无歧义即可, 不过度设计.

设计 3 执行细化(2026-10-18 分段读 1100 行生产 mjs 核对规划稿后补; 行号为 1100 行基线, 步骤 3 重建命中收集区后其后行号漂移, 引用以当次 Read 为准):

- priority 只作用于 discipline 桶内展示序(桶间裁决序 refer_user>deny>backup_gate>discipline 不变); 全文件 hit 调用 47 处(grep -c 当次实测), discipline 桶 15 处需 priority 归属, 其余桶与降级表项走默认档不传:
  - 组合筛选(最高展示序): judgeFilterCombo 一处(基线行 851);
  - 单工具截断与排除: judgeEvidence 的 head/tail 四处(794/802/806/810)加 grep -v(817)加 grep -m(821)加 cut(828), 加 judgeGit 的 git log 条数一处(632), 共八处;
  - 写入: judgeWrite 三处(684/691/701)加 judgeDdWrite 一处(723), 共四处;
  - 其余默认档: judgeEvidence 的 awk/sed 整命令禁用两处(833/837).
- priority 数值(仅桶内排序, 非协议字段, 可演进): 组合筛选 3, 单工具截断与排除 2, 写入 1, 其余 0.
- 步骤 3 注释同步落点: 重建的 hit 与 finalDecision 带解释注释(签名参数与 priority 语义); judgeFilterCombo 头注的「每桶只记第一个」占位句(基线行 841-842)随归并逻辑改写; message 表头注释的 sh 模板层分派句(基线行 18-19)是文案生成位置错层的原文, 归步骤 5 文案模板层改写.

形态表重组定稿(2026-10-18 用户质问触发 -- "编号统一是语义断裂的显性体现", 第一性原理与设计总纲复核后定; 触发过程见分段审查修正块发现十二):

- 触发与根因: hit 七参中 region/zone/kind/priority/reason 对每种命中形态恒定, 却在 60 个调用点人肉重复手写(证据截断组 8 次/写入组 5 次/内联组 10 次) -- 现存重复未收口违背头部抽象标准; 文案序号(区域一至十八)是本稿 9.1 文案清单的文档编号泄漏进代码, 纯序号无语义, 且与 region 序号(危险族 1-15)共用"区域"一词而数字错位(region 13 是证据族, 文案"区域十三"是内联代码) -- 一词多义、纯序号、恒定组合散写, 三者是语义断裂的全部源头.
- 三表终态: TPL(语义名到文案模板函数, 原区域一至十八序号退化回文档编号, 代码中消失) 加 FORMS(语义名到 action/region/kind/priority/tpl/label 模板/reason 的组合, 命中形态元数据单点定义) 加 R(协议号 1-15, 消费点收到 R 定义与 FORMS 两处, 值不动). zone 字段从 hit 删除(纯内部字段, 不进输出协议, 当次确认 JSON 只有 action/region/label/reason/kind/degraded/text).
- hit 签名演进: hit(形态, 动态 label 参数) -- action/region/kind/priority/reason/模板全部取自形态定义, region 与模板的搭配错位在结构上不可能发生; finalDecision 持形态直接取模板生成 text, 不再按序号查表. 7 参降到 2 参.
- 反查索引: 形态表即索引 -- "region N 被哪些形态用"与"某模板被谁引用"各 grep 形态表一处可得, 回答"文案覆盖哪些代码怎么知道".
- 归纳纪律: 以调用点实际值为准逐点归纳(busybox 用通用威慑模板等刻意差异原样保留), 先成对照清单核对, 再动代码; 七元组逐形态对照加实测回归保证行为零变化.
- sh 同步: region 与日志"区域N"格式不动(留痕格式定稿协议); sh 头注的分析器输出协议字段补齐(kind/degraded/text), 与 mjs 头注一致 -- 协议描述双处各写完整清单加互指同步注释(用户裁决 2026-10-18: 跨文件协议理论上无法自动同步, 正确做法是两处注释各自写明"改 mjs 输出字段必须同步 sh 的 analysis_field 分支与两处协议注释", 即显式化耦合; 不做指针化单处引用, sh 读者需就地看到字段形态, 指针引用破坏注释自足).
- 利弊: 收益是一词一义、序号出代码、组合单点、调用点减负; 代价是 hit 调用点与 finalDecision 全部改写, 归属归纳错误是主要风险, 靠对照清单控制.

#### 4. 族判定层(14 族章)

职责: 形态判定(主表). 为何这么做: 族轴心是组织原则 -- 一族危险在哪里判只看一族章; judge 吃节点数组时被迫处理词法细节(根因 A 的消费端). 这样执行: judge 消费语义层产物(name 归一文本/args 字面量数组/redirs 归属结果); isShellCFlag 单一来源(judgeCodeExec 与 judgeParamInterpreter 共用, 原 7.4); 名单与 GIT_TABLE 是本层数据(细节 5/6 是数据改动(执行序步骤 7/8 落地)). 这样妥协: 不做参数值考古(谓词只做形态分类); git 三档按恢复知识成本(放行=零知识重做/backup_gate=reflog 或备份才能回/refer_user 与 deny=用户裁决); 已知面(单参数裸文件名 checkout 与分支名静态不可分等)登记放行.

#### 5. 降级层(FALLBACK 集中常量区)

职责: 无法精确判定时的全局兜底. 为何这么做: 解析失败/剥离失败不是某族的危险形态; 散在族章时全局规则(主表 backup_gate/refer_user 档的降级一律 deny)不自明. 这样执行: 表项集中加拼接序加设计理由注释; 命令词级判定粗粒度(不区分命令与参数的风险差异); label 统一"(解析降级备用)"后缀; degraded 单一来源; 剥离失败驳回与解析降级同哲学(原 7.12). 这样妥协: 粗粒度误伤由单次性封顶(拦错只影响本条命令); 触发按官方契约(aborted/hasError), 处置是我们定义; 不追求降级判定精确, 已知面登记接受.

#### 6. 输出协议层(stdout JSON 与 text 文案)

职责: 跨进程契约与教学文案生成. 为何这么做: 文案是规则与 AI 的唯一通信通道的教学材料, 生成位置必须在懂判定语义的一侧(判定层); 两套文案(Stop/PreToolUse)必然漂移. 这样执行: 字段 action/region/label(拼接)/reason/kind/degraded(allow 也带)/text; template 表按命中形态携带的模板引用生成 text -- 区域二与区域三同为 discipline/filter, (action, kind) 区分不了文案, 故模板由形态绑定(初版为命中时携带文案序号, 序号是文档编号泄漏; 形态表重组后序号删除, 形态直接持模板, 歧义从结构上消失, 见设计 3 形态表重组定稿); **text 多命中形态(2026-10-18 定稿): 命令不拆分解释, 只展示错误点** -- 一个命中一段(label/cmd 点名加反问加正向方案), 多命中按展示优先级降序逐段拼接, 同 kind 同 label 重复命中合并为一, 段间换行; 每段 cmd 照常替换(段内点名, 重复可接受, 零特殊逻辑); 降级追加段(区域十七)在全部错误点段之后追加一次; 区域十六(sh 独有)不走此路径. 这样妥协: text 不做命令结构分析与段间交叉引用(不复杂第一位); 每段独立成文的轻微冗余换实现零特例; region 数字不可变; kind 四值稳定(write/truncate/filter/disabled)而 text 内容可变; md 日志行不写 text(长文案破坏日志可读性), hooklog 状态文件写 text(Stop 消费). 接口: JSON 行.

#### 7. sh 外壳层(01-bash-guard.sh)

职责: 裁决执行/文案输出/留痕/备份校验/状态文件. 为何这么做: stderr 是规则与 AI 的唯一通信通道; sh 间接层的失败模式比重复隐蔽. 这样执行: 文案执行 -- echo 判定层 text 字段(单一文案两通道共用, Stop 是死代码不搞两套); 裁决 case 化(字面量匹配); 抽象三层封顶(jq -nc JSON 构造/case 字面量分派/printf 日志行); fail-open(解析不了/超时=放行); sh 批细化见细节 9. 这样妥协: 不做参数表驱动/模板引擎式替换(文案生成在判定层); 日志不含 text; 备份校验三态文案保留在 sh(区域十六, 校验结果是 sh 独有信息).

#### 8. 文档层(GUIDE/AGENTS/注释)

职责: 知识承载. 为何这么做: 双档并存必漂移. 这样执行: AGENTS.md 唯一维护(设计逻辑/官方依赖同步方法/测试耗时), GUIDE 降级为历史设计参考; 注释即说明书. 这样妥协: GUIDE 不再双写同步(历史参考价值大于维护成本); 本稿是执行依据与未来 GUIDE 的指引底稿, 历史裁决在 CONTEXT-20261017-01.

#### 9. 测试层

职责: 验证. 为何这么做: test-hooks.sh 自身缺陷待查, 模拟测试验证不了 config 加载层(历史事故实证). 这样执行: 测试重建为 hooks/test/ 目录, 测试脚本按代码区一个区域一个文件(取代集中实测轮的单轮大清单 -- 用户裁决 2026-10-18; 分区随执行细化, 方向是 mjs 共享层/族章分组/主流程与分派各成文件, sh 按 payload/状态文件/裁决/日志分区); 每文件含该区形态的危险与正当成对用例, 降级用例逐 FALLBACK_TABLE 表项配形(发现十三教训: 降级对照漏表项则崩溃面无人触发); 无风险测试(printf 喂分析器, jq -nc 喂 sh, 不跑 test-hooks.sh); 改前后实测对照基线(输出逐条对照, 对照脚本断言 returncode 与 stdout 可解析, 零意外变化); 静态验收 -- grep '\.text' 白名单核对语义层边界(契约见设计 2, 族章区零出现); 真实链路四步验证(kimi doctor config/应拦/应放/查日志)不可省. 这样妥协: 对照基线全量不抽查; 测试运行时间与降级时间记录进 AGENTS.md.

## 0. 执行顺序总览(地基序 -- 根因抽象先行, 消费点归位随后)

> 排序原则: 先收根因(语义抽象), 后归消费(族/名单/表), 协议与文案在语义层产出稳定后定稿 -- 避免同批代码改两次, 每步可独立实测对照. 细节节编号的销号归属在括号内标注.

1. tree-sitter-bash.mjs 同步拷贝(基线先正) -- 已完成(2026-10-18, 执行状态见细节 1)
2. 四档改名(机械替换加 grep 零残留加实测对照) -- 协议值先行, 后续代码按新名写(细节 2 前半)
3. 命中收集层重建(hit 签名/桶内归并/"; " 拼接/allow 带 degraded) -- 销号: 原 7.1, 9.2
4. 判定语义层重建(2a 字面量提取/2b 命令名判定/2c 命令位定位/2d 重定向归属) -- 核心重构, 销号: 原 7.2, 7.3, 7.4, 7.7, 7.8, 7.10, 7.11 与细节 4 全部(连带 argsOf 注释修正)
5. 文案模板层(template 表/text 生成/降级追加段) -- 落地 9.1 区域一至十八(text 多命中形态见设计 6)
6. 降级层集中(表项集中/剥离失败驳回归位/label 后缀/阈值常量提头) -- 销号: 原 7.5, 7.6, 7.12 与细节 3
7. 名单补齐与直接拦截(doas/telinit/ksh/ash/busybox/systemctl kexec/apt) -- 细节 5
8. git 判据定稿(stash pop/merge/switch -f/commit --amend/bisect) -- 细节 6
9. sh 批(裁决 case 简化/文案执行/日志/状态文件/头注) -- 细节 9
10. 命中形态表重组(元数据组合收口/文案序号出代码/三表终态, 含发现七至十二小修) -- 设计 3 形态表重组定稿; 集中实测轮之前必成
11. 测试重建轮(hooks/test/ 新建, 测试脚本按代码区一个区域一个文件, 取代原集中实测轮方案 -- 用户裁决 2026-10-18) -- 危险与正当成对、改前后对照、真实链路四步验证要求见设计 9; 降级用例逐 FALLBACK_TABLE 表项配形(发现十三教训); 不含 test-hooks.sh
12. 文档批(GUIDE/AGENTS/注释说明书化) -- 细节 8

测试集裁决(2026-10-18 用户): test-hooks.sh 依赖过去的代码 -- 用例失效检查、用例修正与全量跑, 全部放到以上全部步骤处理完之后最后执行; 集中实测轮只用 printf/jq 喂真实链路, 不碰测试集.

步骤 10 执行状态(2026-10-18, 已完成):

1. 形态表重组落地: TPL 17 语义模板(中文数字序号全部出代码) + 元数据组 10 个 + FORMS 形态 49 个(按危险族 10 组分组注释, codeKshAsh 与 codeInline 完全同构合并为一形态; 2026-10-18 当次 git show 54db483454 复核为 49 行, 本条原记 50 为笔误订正) + hit 签名改 (form, ...labelArgs) 七参变两参 + finalDecision 改形态持模板直取(53 处调用点经 48 条映射逐条计数断言替换, codeKshAsh 与 codeInline 完全同构合并为一形态).
2. 文件头补数据流与共享层表清单(TPL/FORMS/R 缩写首现定义与依赖单向说明), 输出协议行补 text 字段; FORMS 头注补字段职责与反查说明; finalDecision 消费点补模板生成注释; sh 分析器输出协议注释同步补 kind/degraded/text(协议描述两处一致) -- 回写时发现 sh 中文行 Edit 两次失配(全角冒号不可见), 改 python 行号加无标点子串断言完成.
3. 发现七完成: judgeSystem 的两类型旧注句删除; judgeCodeExec 的 ruby 归 WRITE 失实注句随发现九改写.
4. 发现八完成: peelExecChain 的 name 死形参删除, 两调用点同步, 行为零变化.
5. 发现九完成: -i 豁免收窄为裸 -i 加点后缀; 实测五条 -- python -ic 从放行改 deny(漏拦修正), perl -ie 从 discipline 升 deny, perl -i.bak -pe 与 perl -pi 与 python -c 保持 deny, 方向全部为加严零放松.
6. 验证: 行为对照改前 60fe3e8c0a 版 83 条(覆盖四桶/放行反例/引号与动态/降级组)两轮全过逐字一致; 机械验收 -- grep message./zone/TEMPLATE 归零, 中文数字区域序号归零, .text 白名单 12 处代码访问全在共享层与输出协议(族章仅行尾注释提及); bash -n 通过; 生产与副本 sha256 对账一致(mjs ad4b6e34, sh c9d7de11).
7. 过程记录: 对照脚本首跑 83 条全 FAIL 的根因是改前版放 /tmp 缺 tree-sitter-bash.mjs 依赖(import 即崩), 补符号链接后全过 -- 对照脚本的依赖完整性先于对照本身; 断言计数 54 与清单 53 的差一是文件头数据流示例行的示例串, 断言漏算注释所致, 修正为 54.
8. 形态数现势订正(2026-10-19): 步骤 10 执行时点记 49 已过时, wipefs 裁决新增 storageWipe 后当次 grep -c "region: R." 实测为 50.

历史决策的顺带处理不变: 数字提取双函数注释一致性核对,三提取函数缺陷写 GUIDE,纪律层口径声明承接归属,sh 头注矛盾/Stop 注释偏差等, 按原裁决并入对应步骤, 不单独开步.

### 分段审查修正(2026-10-18 插入步骤 9 之前)

> 触发: 用户要求分段全文阅读 mjs(每段 50-100 行), 以本稿头部要求(注释即说明书/抽象标准/拦截原因与目的)为判据找设计不合格与 bug 残留; 先分析回写本稿, 再修 mjs.

- 发现一(重定向方向误拦, bug): redirsOf/judgeNestedWrite/judgeBareRedirect 无 command 分支都不读操作符方向, 输入重定向被当写入或清空 -- 实测改前: cat < /tmp/in.txt 判 discipline "重定向写入", tee /dev/null < /tmp/in.txt 判 discipline "tee 写文件", 裸 < /tmp/x 判 backup_gate "裸重定向清空", cat <(sort < /tmp/y) > /dev/null 判 discipline "sort 重定向写入". 处置: 三处补写方向判定(设计 2d 实现定稿追加).
- 发现二(引号词漏拦, 步骤 2a 执行残留): judgeCodeExec 的 isShellCFlag 输入与 INLINE_OPT 分支直接用 a.text, judgeGit 的 gsub 与 gitSubcmd 直接取 text -- 实测改前: sh "-c" ls 放行, python3 "-c" print(1) 放行, git "push" origin main 放行(不带引号三者均拦). 处置: 消费点补收二(设计 2a 实现变体追加).
- 发现三(注释与实现失配, 注释即说明书违规, 不改行为只改注释): 文件头"每族集中...解析降级表项(fallback 常量)"句(步骤 6 后表项已集中共享层, 族章只剩指针); message 表头注"替代指引由 sh 模板层按 action 与 kind 分派"(设计 3 执行细化行 163 点名归步骤 5, 步骤 5 执行漏改 -- 文案已由判定层 TEMPLATE 表按 zone 生成); judgePipelineExec 步骤 4 注释"剥不动保持原名不命中"(实现是 peelExecChain 返回空串不命中); judgeFilterCombo 头注"≥2 个丢数据筛选工具"(实现阈值 3, 细节 7.11 已改未同步); 主流程 base 注释"含 peelExecChain 内部"(主流程实际用 commandAt, peelExecChain 只服务管道与 heredoc); message 表 aptInstall 落在 deny 注释分区(实际 judgeApt 传 refer_user, 步骤 7 插入错位); R 常量 APT 行缩进.
- 未改并登记(不复杂第一位): judgeNestedWrite 的嵌套 box 重复扫描同一 file_redirect(去重 key=kind/label 在 finalDecision 合并, 无行为影响); commandNameOf 取 names[0] 依赖文档序(外层命令名先于嵌套替换词, 当前正确).
- 发现四(语义层契约缺失, 架构评估后定, 对应用户第 3 条"评估架构是否合理"): 引号与方向连发漏点暴露三重失效叠加 -- 消费点清单不全(人眼验收失真)、a.text 手写无强制(收口靠纪律)、提取产出不完整(API 信息压扁). 延伸实测新漏点: git "-C" /tmp push 放行(gitSubcmdIdx 带值全局选项匹配未去引号, "-C" 被当子命令), echo hi > "out file" 放行(redirsOf 与 judgeNestedWrite 目标只认 word 类型跳过 string 目标). 处置: 设计 2 增语义层契约三要素(产出完整性/边界规则/机械验收), 2a 补 API 双入口, 2d 补目标类型.
- 发现五(死代码, 抽象标准违背): joinedTexts 定义后零消费调用(grep 全文仅定义行一处) -- 为未来预留的抽象违反"只为现存重复收口"标准. 处置: 删除, 头部抽象标准补该条款.
- 发现六(注释引用本稿编号, 双重维护): mjs 注释约 44 行引用本稿内部编号(设计 N/细节 N/原 7.x/16.7/树形细节 N) -- 本稿演化后注释成死引用, 理念出处被摊到两处. 处置: 注释全部改自足表述(是什么/为什么, 零编号引用), 头部写作纪律补"注释自足"条款, 理念唯一出处=本稿设计总纲(用户第 2 条).

### 重审轮发现(发现七至十二, 2026-10-18 全文 7 段重读 1344 行 mjs 带规划核对; 发现十二由用户编号质问触发)

- 发现七(注释与实现矛盾两处, 不改行为只改注释): judgeSystem 的 "数字参数是 number 节点(非 word),判定两种类型都看" 旧注句 -- 实现已改 wordTexts 统一词表判定, 与紧邻新注 "词级判定走 wordTexts" 自相矛盾, 旧句删除; judgeCodeExec 的 "-i 开头除外(perl/ruby 的 -i 带粘连后缀,归 WRITE 族)" 注句中 ruby 部分失实 -- 分派表 ruby 只挂 judgeCodeExec 不挂 judgeWrite, ruby 的 -i 形态不经 WRITE 判定, 注释随发现九一并改写.
- 发现八(死参数, 零消费预留抽象): peelExecChain(name, args) 的 name 形参在函数体内零消费(只用 args 走 wordTexts+commandAt), 两调用点(heredoc 包装与管道包装)传入值无任何读取 -- 与已删除的 joinedTexts 同类, 按头部抽象标准删形参, 调用点同步, 行为零变化.
- 发现九(漏拦, 行为变化): judgeCodeExec 的 -i 豁免条件过宽 -- t.startsWith('-i') 把一切 -i 开头词全部跳出内联 flag 判定, 本意只豁免裸 -i 与粘连后缀(-i.bak 归原地修改族). 实测五条: python -ic 'print(1)' 放行(选项聚合形态含 c 即内联执行, 漏拦确认), perl -ie 'print 1' 被原地修改族拦为 discipline 档位偏低(应 deny), perl -i.bak -pe 拦 deny 正确, python -c 与 perl -e 拦 deny 正确. 处置: 豁免收窄为 t === '-i' 或 t.startsWith('-i.'), 变化方向全部为放行改拦截或低档改高档, 零放行面收窄; 测试集唯一相关用例 sed -i.bak 走整命令禁用不经此判定, 零影响.
- 发现十(dd 的 of= 解析两处同构, 登记不改): judgeDdStorage 与 judgeDdWrite 的 of= 目标提取循环逐行重复(空格形态/trim/分类三段同构) -- 现存真实重复, 但两处跨族各挂分派表, 收口与否影响两族行为对照面, 归设计核心重审一并评估, 本轮不动.
- 发现十一(族章归属结构小出入, 登记不改): judgeApt 物理寄居远程族章内而协议值 region 15 独立, 文件头 "14 个危险族各一章" 的口径与 region 15 无独立章并存 -- 执行序未要求开新族章, 归设计核心重审一并评估, 本轮不动.
- 发现十二(编号体系语义断裂, 重构触发, 用户质问): mjs 的 region(危险族协议号 1-15)与 zone(文案模板号 区域一至十八)共用 "区域" 一词而数字错位, zone 是本稿 9.1 文案清单的文档编号泄漏进代码, 且 hit 的 region/zone/kind/priority/reason 五个恒定参在 60 个调用点散写; sh 只消费 region(日志区域N), 但 sh 头注的输出协议字段清单与 mjs 不一致(缺 kind/degraded/text) -- 三处 "区域" 加两处协议描述是断裂的显性体现. 用户裁决: 统一(含 mjs 内部定义统一)是设计核心, 要按第一性原理与设计总纲彻底重组, 不打补丁. 处置: 设计 3 形态表重组定稿(三表终态, zone 序号出代码, hit 七参变两参, sh 协议描述单点化); 执行序插入步骤 10, 测试集裁决同步改写.

### 代码审查轮发现(发现十三至十五与处置更新, 2026-10-18 第二轮; 用户指定审查任务: 合理性/抽象度(过度与缺失)/设计符合度, 分段带思考重读 mjs 1374 行与 sh 410 行)

> 方法: 每段读完先写观察再读下段; 判据为本稿头部(写作纪律/抽象标准)与设计总纲; bug 先实测取证再回写本稿, 修码在回写之后.

- 发现十三(降级表 hit 旧签名崩溃, bug, 漏拦方向, 已实测): 现象两条 — `printf '%s' "> /tmp/x" | ANALYZER_MAX_NODES=1 node bash-analyzer.mjs`(解析降级路径)与 `printf '%s' 'echo "unclosed; > /tmp/y' | node bash-analyzer.mjs`(hasError 补扫路径)均抛 `TypeError: Cannot read properties of undefined (reading 'push')` at hit(mjs:178), 进程 exit 1 且 stdout 空, sh 空输出放行 — 降级与补扫两路径的裸重定向拦截全部失效(漏拦).
  根因: 形态表重组把 hit 从七参改两参, 族章 53 处调用点经映射清单逐条替换, 但 FALLBACK_OVERWRITE 第二项(降级表区域内手写谓词项, mjs:252)是降级表内唯一手写 hit 调用, 物理位置在共享层降级表区域不在族章, 按族章 grep 的计数口径把它漏掉; 字符串 'deny' 无 .action 属性, hits[undefined] 为 undefined, .push 抛 TypeError — fail-open 把崩溃转成放行.
  对照取证: 改前 60fe3e8c0a 版(sha256 ddb4f174)同两用例输出 `deny/region 12/degraded:true` 正常, 回归在步骤 10 引入.
  83 条行为对照漏检原因: 降级组只 3 条(rm -rf/reboot/echo $(ls)), 不含 OVERWRITE 表项形态, 崩溃从未触发; 且对照脚本 run() 只比 stdout 不看 returncode — 空 stdout 本身会在比较中 FAIL, 但前提是有用例走到崩溃. 教训两条(素材归步骤 12, 与事故 10 的"提取完整性"同族): 降级对照用例须逐 FALLBACK_TABLE 表项配形(10 组全覆盖); 对照脚本须断言 returncode 与 stderr 非空.
  修复方向: fallbackDeny 泛化为接受谓词的单一 push 构造来源(降级命中保持独立 push 不走 hit/形态表, 与设计 3"降级表项不走 hit"一致), 裸重定向项改走同一构造.
  GUIDE 材料: 按"现象 -> 根因 -> 修复 -> 教训"固化为事故条目, 签名重构类事故的核查要点是"调用点清单按函数名全文 grep 统计, 不按所在区域统计".

- 发现十四(FORMS 分组注释错位, 不改行为只改注释): systemToolbox(deny 桶, region CODE_EXEC, mjs:163)物理落在"证据纪律(discipline)"分组注释区间内, 与其下一注释"代码执行与命令位驳回(deny)"(mjs:164)断开 — 组边界注释与形态归属不符, 违反形态表"按危险族分组排列, 组边界有注释"的设计(本稿设计 3 形态表重组定稿). 处置: 本轮 mjs 修改时把该行移入代码执行分组或修正组边界注释.

- 发现十五(sh 侧审查五点, 登记后随 sh 批执行):
  1. 协议描述措辞落差: sh:304 写"协议描述两处同步维护", 本稿设计 3"sh 同步"条曾写"协议描述单点化, 消除双处维护" — 实际执行是两处一致而非单点化. 用户裁决(2026-10-18): 跨文件协议理论上无法自动同步, 正确做法是两个文件各写注释说明"改 mjs 输出字段时必须同步 sh 的 analysis_field 分支与两处协议注释", 即双处描述加互指同步注释; 单点化的真目标是显式化耦合而非删一处描述 — sh 读者需就地看到字段形态, 指针化引用破坏注释自足. 本稿"单点化"措辞按此修正.
  2. text 为 JSON 末字段的隐性契约: sh 的 sed 提取依赖 text 贪婪取行尾最后引号(analysis_field 与 extract_field 两处), 本稿步骤 9 执行状态有记录但两侧代码注释均未写 — 随协议注释批补: mjs 输出对象字段序必须保持 text 末位, 或同步改 sh 提取正则.
  3. sh 裁决 case 无 *) 兜底: 未知 action 落到脚本末 exit 0 放行(与官方 fail-open 同向), 但无注释声明该行为 — 随 sh 注释批补一行.
  4. analysis_field 的 degraded 分支主流程零调用: 判断为协议字段全含的通用提取能力(双路径能力面, 测试可消费), 不是 joinedTexts 类零消费预留 — 保留, 注释写明"当前主流程不提取, 能力面覆盖协议全字段".
  5. region_desc(sh:269)与 mjs R 表平行双表: 新增 region 须双处同步(协议数字 + 文字映射), sh:268 已声明"与判定层 R 表语义对齐"但无机械保障 — 维护指引归步骤 12(AGENTS 补"新增 region 时同步 region_desc").

- 发现十处置更新(dd 的 of= 两处同构, 本轮收口执行): 四问 — 现存重复两处(非单点); 根因结构层(of= 目标提取无单一来源); 收口是收敛(消两处 18 行同构循环); 抽象标准支持(只为现存重复收口). 处置: 提取单一来源函数(返回首个非豁免 of= 目标与分类), judgeDdStorage/judgeDdWrite 改消费, 行为对照验证零变化.

- 发现十一处置更新(judgeApt 寄居, 本轮归位执行): region 15 协议值存在而无独立章, 文件头"14 个危险族各一章(按 region 数字序)"(mjs:6)口径与现实不符. 四问: 结构层(章序 = region 序的组织轴承诺有缺口); 归位收敛(移动 judgeApt 加改口径, 零行为变化). 处置: 开"族 15:APT"章移入 judgeApt, 文件头族数口径 14 改 15, 分派表注释同步; GUIDE 与 AGENTS 的"14 族"口径归步骤 12 文档批.

- 用户裁决合入(2026-10-18 本轮指令, 生效约束):
  1. 两处维护处理法: 无法自动同步的跨文件协议, 在两个文件各写注释说明必须更新哪个文件对应什么函数/调用/定义(双处描述加互指), 不做指针化单处引用(见发现十五第 1 点).
  2. 协议参数注释结构: kind 这类取值域参数, 文件头注释写总体(取值清单与语义), 对应代码区间写详细用法 — mjs 文件头输出协议补 kind 四值等取值域, FORMS 组注释维持区间用法; sh 侧随协议注释批同构.
  3. 测试方向改写: 不推荐原"集中实测轮"方案, 改为在 hooks/ 下新建 test/ 目录, 测试脚本按代码区一个区域一个文件(执行序步骤 11 改写, 分区方案随执行细化).
  4. 找茬方法确认: 设计是复杂性/合理性/可维护性/阅读理解性/风险性的综合考虑; 既不过度规划也不拒绝规划; 与本稿冲突处以证据和理由反驳后由用户裁决.
  5. degraded 置位语义裁决(2026-10-18, 选 A): degraded = 进入降级路径(aborted 分支或 hasError 补扫触发)即置位, 与表项是否命中无关 -- 原实现"命中才置位"使 allow+降级谎报正常解析, 且 hasError 拦截可不带降级警告段(模板"输入畸形"分支不可达). 官方核对(dangerous-command-ask.ts 100-229 行当次阅读): 行 161 parse 结果层面 `!ok || hasError` 无条件返回 unanalyzable, 行 134-145 状态传播到裁决 reason -- A 与官方状态传播同构; 官方仓 AGENTS 行 117-119 "Silent failure outranks a crash" 支持消除静默谎报. 已声明的处置差异不变: 官方对 hasError 整体 unanalyzable, 我们残缺树正常判定加补扫(设计 5"处置是我们定义"). 执行: 两分支入口置位加注释同步(变量声明/文件头协议/分支注释), 区域 1 测试 17 条含新增 hasError 警告段用例, 83 条对照全过, 16 条降级对照的 2 条差异(hasError 无命中 allow 的 degraded false 变 true)登记白名单断言差异形态恰等于登记集.
  6. 阅读方向指引(2026-10-18 用户): 本仓 mjs 常见形态是"注释写了、桩位打了、代码逻辑丝毫未动" -- 注释与设计稿声明的语义(机器判断/抽象/上游对照)未必落进实现; 历史 guide 或设计稿要求的"该上游代码判断(机器判断)"与"重读的抽象化函数化", 部分实际是人肉补丁. 复杂面已靠禁用与简化(复杂命令拦截/嵌套查询)妥协过一轮, 判定逻辑不能再靠补丁 -- 后续阅读必须带"声明 vs 实现差异"视角, 分歧时问上游源码大区间(上下 100 行以上)二次确认, 用第一性原理裁决, 不信注释单独作证.

- 发现十六(commandNameOf 的 string 分支不查动态内容, 漏拦 bug, 已修): 实测 `"$cmd" foo` 放行(设计 2b 要求动态命令名返回空串命中 deny, `x$y foo` 拼接形态正确拦) -- 根因: commandNameOf 对 command_name 的 string 子直接 slice(1,-1) 提取, 双引号含替换时把替换文本当字面命令名(字面 `$cmd` 不在分派表走默认分派放行); 官方 literalText 的 string 分支(dangerous-command-ask.ts 348-377 当次阅读)是逐子遍历 -- string_content 累加, 遇任何命名子(expansion 等)立即返回 undefined 按动态处理, 我们的实现没对齐(设计 2a 写明"语义对齐官方 literalText", 属"声明了上游对照实际没做"的实例). 取证: `"rm"`(纯 string 字面)与 `'rm'`(raw_string)与 `""`(空串走空名)三形态修复前后行为正确, 仅 `"$cmd"` 漏拦. 修复: string 分支改官方同构遍历, 含命名子返回空串; raw_string(单引号无替换语义)维持 slice; textOf/wordTexts 的参数侧裁决不动(2a 既定: 参数 string 去引号宁粗, 与命令名侧语义不同). 验证: 四形态实测 + 区域 03 测试用例锁定.
- 发现十七(extractOptionNums 注释收数范围声明与实现不符, 不改行为只改注释): 433 行注释把"上下文行数(-A/-B/-C)"列进收数范围, 但实现 opts 由消费点传入且从不含 -A/-B/-C(grep 只传 -m/--max-count, git log 只传 -n/--max-count) -- 且上下文是扩展不是截断, 实现不收才是对的, 注释措辞错(声明与实现差异, 阅读方向指引点名的形态). 处置: 注释改为"收哪些由消费点 opts 决定, 上下文/偏移/搜索串数字一律不参与"; 区域 04 测试以 `grep -A 5 foo f` 放行锁定实现语义.
- 发现十八(commandAt 占位跳过清单缺 find -exec 终结符, 漏拦加一致性破坏, 已修): 区域 08 构造用例实测 `find . -exec env {} +` 放行 -- commandAt 剥掉 env、跳过 {} 后把终结符 `+` 当命令词返回, `+` 不在删除名单故不命中; 与主流程 `env` 单独执行的"剥不动驳回"(区域 05 锁定)矛盾 -- 同语义(包装词后无真实命令)两种形态两个结论, 违反一致性原则. 根因: commandAt 占位跳过清单只有 `-` 与 `{}`, 细节 4 实现定稿未列 find -exec 的两种终结符(`{} +` 与 `{} ;`). 修复: 占位清单补 `+` 与 `;`(命令位起扫区不可能有合法命令叫 + 或 ;), 剥完无命令返回空串走既有驳回路径. 验证: `find . -exec env {} +` 与 `env +` 两形态改后 deny 驳回, `find . -exec rm {} +` 与 `env rm -rf /tmp/x` 两正常形态不变, 83 条与 16 条对照零新差异(该形态不在对照集), 区域 08 测试 20 条全过.
- 发现十九(STORAGE 主表词表窄于降级表, 正常路径漏拦, 已修): 快验 `mkswap /dev/sda2` 与 `mke2fs /dev/sda2` 放行 -- 降级表 FALLBACK_STORAGE 词表含 mkdosfs/mke2fs/mkswap/sfdisk/cfdisk, 主表 judgeStorage 只认 mkfs 前缀加 parted/fdisk, 同族危险词在正常解析路径全部漏拦(降级路径反而拦, 方向倒挂); 规划稿判定文件参照节自挂"细节 5 须核对 mkfs 变体覆盖"即此核对项. 修复: 主表补 STORAGE_FORMAT(mkdosfs/mke2fs/mkswap 归格式化组)与 STORAGE_PARTITION(sfdisk/cfdisk 归分区组, -l/--list 查询豁免同适用), 与降级表同族对齐, 组注释写明两表词表关系. wipefs(官方 11 词之一)与 apt-get 不在本轮 -- 属扩名单决策变更, 登记待用户裁决. 验证: 四变体改后 deny、sfdisk -l 与 parted --list 豁免保持、mkfs.ext4 与 fdisk -l 既有形态不回归, 区域 09 测试 24 条全过, 83 与 16 对照零新差异(变体不在对照集).

### 第三轮代码审查发现(发现二十至二十五, 2026-10-18; 分段带思考重读 mjs 1399 行七段加 sh 421 行三段, 判据为本稿头部写作纪律/抽象标准/设计总纲, 全部当次实测取证)

- 发现二十(judgeParamInterpreter 紧邻判定漏拦, 漏拦方向, 已实测, 已修): 实测 `find . -exec python3 -O -c "print(1)" +` 放行、`xargs python3 -O -c` 放行, 而对照 `find . -exec python3 -c "print(1)" +` deny、主流程 `nice python3 -O -c` deny、`python3 -O -c` deny、`sh x.sh -c` deny. 根因: judgeParamInterpreter 只检查解释器词紧邻下一词的 isShellCFlag(隔一个无害选项 -O 即失效), 主流程 judgeCodeExec 对同语义是全词扫描(wordTexts.some) -- 同族内联 -c 判定两种判定法并存, 与发现十八(同语义两形态两结论)同型. 主流程对 `sh script.sh -c` 的全词扫是既有先例(区域 13 锁定), 参数位置分支与之对齐无新增误伤面(紧邻形态误伤面与全扫相同, 全扫只多覆盖隔选项形态). 修复(本轮已执行): 解释器词位置向后全扫 isShellCFlag(words.slice(i+1).some), 命中即 break, 头注补判定范围说明; 修复后两形态实测 deny, `find . -name "*.py"` 放行不回归, `find . -exec env sh -c` 与 `find . -exec python3 -c` 既有 deny 不回归; 区域 05 追加三条锁定用例(两隔选项 deny 加 xargs 非解释器放行)至 23 条全过, 17 区 346 条全过, 83 与 16 对照零新差异. 处置归属: 漏拦修复类(用户裁决自行执行), 修码前本稿回写完成.
- 发现二十一(gitlogSeen 不查上游条数限制, 漏拦方向, 已实测, 方案待用户裁决): 实测 `git log --oneline | head -60` 放行(源是全量历史, head -60 截断未拦)、`git log -n 500 | head -60` 放行(源 500 截断到 60 未拦)、`git log -n 50 | head -60` 放行(正确, 源 50 不截断). 根因: isGitLogCmd 只查 gitSubcmd 是 log, 不查 -n/--max-count 条数限制; gitlogSeen=true 即 head/tail 按 50 阈值, 隐含假设"上游已限 50 行"不成立. 同根因另一面: grep -m 分支硬编码 false -- `git log -n 50 | grep -m 60` 拦(源 50 不截断, 过拦), `git log | grep -m 60` 拦(源全量, 碰巧正确) -- 硬 false 是保守选择, 方向对但与 head/tail 不对称. 修复候选: (a) isGitLogCmd 解析上游条数限制, gitlogSeen 记限制值, head/tail 阈值与上游限制联动(改动大, 语义最准); (b) gitlogSeen 仅当上游 git log 带不大于 50 的条数限制才置 true(最小改动, 消漏拦; `git log -n 40 | head -60` 放行正确, `git log -n 500 | head -60` 回 300 阈值拦 60 正确); (c) 登记已知面不改(接受漏拦). 属判定语义重定义, 按决策边界问用户选方案.
- 发现二十二(head/tail 的 --help 查询形态过拦, 已实测, 处置待用户裁决): 实测 `head --help` 与 `tail --help` 均命中 headTailNoNumber 判 discipline 拦(无数字参数默认按截断处理, 对查询词误伤); 对照 `grep --help` 放行(grep 分支无无数字形态). 根因: head/tail 无数字时默认截断判定(--help 是查询不是截断), 既有裁决未覆盖查询词. 修复候选: (a) 豁免 --help/--version 精确词(放宽拦截面, 需用户批准); (b) 登记已知面不改(discipline 档, 影响轻, 查询可换 Read 工具). 过拦修复属放宽拦截面, 不在"漏拦自行执行"授权内, 问用户.
- 发现二十三(isDevNull 与官方 DD_SAFE 对照差异未登记, 文档层): isDevNull 集合(null/stdout/stderr/tty/fd)与规划稿判定文件参照节记录的官方 DD_SAFE 8 项(null/zero/full/random/urandom/stdin/stdout/stderr)双向差异 -- 我们拦 zero/full/random/urandom/stdin(官方不拦), 放 tty/fd(官方拦). isDevNull 的语义是"零信息输出设备豁免"(写入不产生有效证据), 与官方"安全设备白名单"语义不同, 差异有语义自洽性但注释与本稿均未登记. 处置: mjs isDevNull 注释与本稿补差异说明(文档层自行执行); 行为不动, 改行为(对齐任一方向)属拦截面调整问用户.
- 发现二十四(judgeCodeExec 的 --command 分支疑似不可达, 死分支, 处置待定): mjs judgeCodeExec 的长选项分支含 `t === '--command' || /^--(command)=/` -- bash/sh/zsh/dash 在前一分支已用 isShellCFlag(其中 --command 已独立判定)处理并 return, 非 shell 解释器(python/node/ruby/php/perl)无 --command 选项, 该分支语义消费者不存在, 属零消费预留残留(与已删 joinedTexts 同型). 删除的微行为变化: `python3 --command x` 从 deny 改 allow(命令自身报 unknown option 失败). 处置: 登记; 删或留按抽象标准由用户裁决(收益是死代码清理, 风险是删错不可达判断).
- 发现二十五(record_veto 的 sed 路径压 text 换行, 双路径降级差异, 轻微, 登记): 无 jq 环境写状态文件时 `tr '\n' ' '` 把 text 真实换行压成空格, jq 路径经 --arg 保留换行编码 -- 多段文案(段间换行)在降级路径 Stop 注入时压平为单行. 降级路径格式劣化, fail-open 方向可接受, 但双路径差异未登记. 处置: 登记已知面; 行为不动(改法是 sed 路径保留换行的 JSON 转义, 收益低).
- sh 侧其余核对: 发现十五五点(协议互指/degraded 能力面/`*)` 兜底/region_desc 维护指引/text 末字段契约)全部落地确认; record_allow 的 region 参数链路正确(backup_gate 拦截时 region 已从分析器输出提取, 放行留痕可用); hooks/AGENTS.md 行 8 输出协议字段与行 28 状态文件路径过时再获实测证据(sh:60 实际 HOOK_STATE_DIR 为 ~/.kimi-code/hooklogs), 归文档批.
- 发现二十一撤回(2026-10-18 同日复核, 用户提问 `git log | head -60` 触发): 原定性"不查上游条数限制=漏拦"错误. 第一性原理复核: git log 是时间倒序有序输出, head 取有序头部, 上游加不加 -n 不改变 head 前 N 行内容(`git log -n 500 | head -60` 与 `git log | head -60` 逐行相同) -- "源全量截断"的说法混淆了"上游行数"与"head 实际取到的行"; 且区域一文案已裁决 git log 场景 50 条窗口(看最新提交是精确查询不是抽样, 再往前翻换 -n 50), 测试"gitlogSeen 50 阈值两向"锁定的放行正是设计意图. 三个实测(裸 git log 接 head 60 / -n 500 接 head 60 / -n 50 接 head 60)全部 allow 均为正确行为, 不修. 残留的真问题收敛为一条: judgeEvidence 内 grep -m 分支硬编码 false 与 head/tail 分支用 ctx.gitlogSeen 同函数两取值, 注释未写理由 -- 归发现二十一残项, 处置见设计评估.
- 用户裁决合入(2026-10-18 第三轮指令, 生效约束):
  1. 发现二十四(--command 死分支)明确同意处理(删除).
  2. 发现二十二(head/tail --help 过拦)放过不修(用户: 可以放过, 也没啥用).
  3. apt-get 不纳入安装询问名单(用户理由: AI 会话没有 su 能力, 装不了). 遗留矛盾已向用户提出: apt 同样没有 su 能力却在名单(细节 5 当时理由是占用空间/依赖冲突/回退), apt 保留或撤销待用户明确.
  4. wipefs 已向用户说明用途(util-linux 擦除磁盘/分区签名, 毁存储元数据, 与 mkfs 同族), 是否纳入待用户定.
  5. 工作重心指令: 不着急修 bug, 先读 GUIDE 并做整体设计评估(优雅性/抽象合理性/工程合理性/可维护性/可读可理解性, 平衡理解与复杂度); 先广义设计问题后漏拦问题; 判定分支/判定区域不得跨区域散落(用户原话大意, 作为设计判据登记); 评估不过度防御也不过度不防御, 从软件工程第一性原理出发.
- 方案二执行记录(2026-10-18 用户裁决"归位+统一取值", 已完成):
  1. 归位: gitSubcmdIdx/gitSubcmd/isGitLogCmd 三函数从族 10 GIT 章移入共享层(阈值区与命令位定位区之间开"git 子命令提取"小区), 头注写明提取与判定分离的边界; GIT 章头注改"git log 条数判定归 EVIDENCE 族", EVIDENCE 章头注改"本族集中全部截断/筛选判定不跨族", 文件头共享层清单补三函数.
  2. 判定移动: judgeGit 的 log 条数分支删除, judgeEvidence 链首加 git 分支(gitSubcmd 识别 log, extractOptionNums 收 -n/--max-count, 恒按 git log 阈值分档); COMMAND_RULES 的 git 从 [judgeGit] 双挂为 [judgeGit, judgeEvidence](与 perl/dd 双挂同构).
  3. 统一取值: judgeEvidence 的 grep 分支 isBelowThreshold 第二参从硬编码 false 改 ctx.gitlogSeen(与 head/tail 同上下文同取值), 注释写明统一前后; 行为变化实测 -- `git log --oneline | grep -m 60 foo` 从拦改放(与 head -60 一致), `git log | grep -m 30` 拦(30<50), 无管道 `grep -m 60` 拦不变.
  4. 验证: node --check; 八形态实测(git log -n 10 拦/-n 60 放/管道 grep 两向/管道 head 放/git push refer_user/git reset backup_gate 不回归); 17 区全过(当次实跑合计 344 条, 区域 12 增 2 条统一取值锁定用例至 23 条); 83 与 16 对照零差异(管道 grep -m 形态不在旧对照集, 由区域 12 覆盖); 副本 sha256 对账一致 d7ef6c89.
  5. 过程插曲: 一次验证命令因含 `tail -c 400` 被生产 hook 当场拦截(discipline 字节截断) -- 真实链路生效的附带证据, 改全量输出写法未绕过.
- 文档批执行记录(2026-10-18 用户指令"修正 guide 和 agent.md, 部分素材从设计稿做借鉴", 已完成):
  1. 当次事实先行: wc 实测 sh 421 / mjs 1429 / test-hooks.sh 937 / tree-sitter 4306 行; 分区测试加总脚本实测 17 文件 344 条(纠正手算 354 的错误, AGENTS 与本稿同步改); config.toml 实测单条 [[hooks]](PreToolUse ^Bash$ timeout 599, 530-534 行); 官方 types.ts 当次实测 20 个事件枚举(GUIDE 原写 21 种是计数错).
  2. hooks/AGENTS.md 五处(python 行号加子串断言, 一次 Edit 批因全角标点三处失配改走脚本): 行 7 sh 职责与 hooks 条数改现役口径; 行 8 输出协议补七字段与 text 末位契约; 行 10-11 拆为 hook测试 分区测试(现役主力, 跑法与 344 条)与 test-hooks.sh(旧集最后处理); 状态文件路径 /tmp/hook拦截 改 ~/.kimi-code/hooklogs; 真实链路段模拟测试提法改分区测试.
  3. GUIDE.md 单行硬事实 16 片段(锚行加片段替换脚本, 断言拦下一次 anchor 抢占后修正): 头部行数、事件 20 种与忽略 17 种、1.4 config 行号与单条 hooks 与 Stop 撤注、1.7 与 8 节 hash 7448adb3、2 节导言行数、2.5 行数、5.1 降级 10 组表项与状态路径、8 节事件数与 hash; 另两处行文修(行 4 第二处日期改 10-18、行 61 timeout 括号注释改分号分句).
  4. GUIDE 2 节五段重写(素材借鉴本稿设计总纲与文件头): 2.1 数据流图与文件条目(七字段协议/四档新名/344 条测试体系/单条 hooks); 2.2 sh 分段表按 421 行当次结构(八段, 含 Stop 未启用与 text 同源); 2.3 mjs 导读(共享层清单加 TPL/FORMS/git 子命令提取, 15 族, 三入口改 hit 两参与归并语义与裁决 A); 2.4 测试体系(分区测试主力/对照两套/旧集最后处理/真实链路).
  5. GUIDE 指引与裁决批: 3.1 追链例子改现役协议(hit(FORMS.gitPush)/refer_user case/text 两通道/Stop 未注册标注); 4.1 加规则三步改 FORMS 登记与 hook测试 跑法; 4.2 名单清单补 STORAGE/带值双表与 sh 行号 35-62; 4.3 改文案整段改 TPL 唯一出处; 6.1 四档名全改新名并标旧名废弃与 refer_user/deny 维度对; 6.2 mv 裁决行改现役口径(不带 -n 拦, 取代旧记录)并补 2026-10-18 九条裁决行(四档改名/degraded A/形态表/方案二两行/wipefs/apt 定位/head--help 豁免/参数位置全词扫); 6.4 现行族数 14 改 15; 7.1 行数主线补 421+1429+937 尾注(尾注顺序经三轮脚本修正: heredoc 被拦一次换文件、全角括号 find 失败改字符位移).
  6. 残留扫描: emit_stop_warning/旧 hit 签名/每桶只记第一个/972 行/908 行/474 用例//tmp/hook拦截/四段警告/旧行号引用全部零命中; 旧档名两处命中均为有意的废弃标注; 族数残留仅事故 12 历史记录(保留当时事实正确).
  7. 过程教训: 本轮三次违反自身纪律被生产 hook 拦截(tail -c 字节截断/awk 加多工具组合/heredoc 内联 python) -- 全部改写法未绕过; GUIDE 全角标点导致 Edit 与脚本片段断言多次失配, 片段避标点加纯 ASCII 锚是稳定路径.
  8. 结果: GUIDE 480 行, AGENTS 61 行; 分区测试与对照在文档批前全过(文档批只动 md, 代码零改动).
- 用户裁决合入(2026-10-18 第三轮指令补充, 前一条裁决的三处澄清):
  1. apt 保留拦截名单, 定位明确为"单独给 AI 提示"的独立设计 -- 拦截目的不是权限(AI 无 su 能力装不了), 是给 AI 一个停下转用户的提示; 与 apt-get 的差别由此解释: apt 不加, 两者不按同一权限逻辑裁决, 矛盾解除.
  2. wipefs 纳入拦截(执行): 主表词级直拦加降级表词表, 按细节 5 哲学不解析参数(wipefs -l 查询形态同拦, 与 busybox 词级直拦同一取舍).
  3. head/tail 的 --help 查询形态放弃拦截(执行): 加查询词豁免, 上一轮"放过"确认为"修复使不拦".

## 可维护性评估与处置记录(2026-10-19, 问题 1-6 按评估推荐执行)

> 任务: 用户指令评估代码可维护性/可读性/抽象度(不过度不缺失)/注释自足性(不看其他文件能否读懂)/函数缩写注释/注释与代码一致性. 判据为本稿头部写作纪律与 hooks/AGENTS 规则; 材料 mjs 1429 行、sh 421 行、本稿 614 行、AGENTS 61 行全部分段读完, 结论均附当次实测.

- 问题 1(isBelowThreshold 头注归属过时, 已修): 474 行原写"GIT 族与 EVIDENCE 族共 4 处", 方案二归位后 grep 实测 4 处调用(1085/1102/1110/1123)全在 judgeEvidence 内 -- 改为"EVIDENCE 族 4 处".
- 问题 2(isDevNull 计数口径, 已修): 385 行原写"4 处共用"与 grep 逐行 5 处调用(394/954/955/962/1001)有落差 -- 补口径: 按代码区域 4 处(tee 分支/名单重定向/嵌套重定向/ddTargetClass), tee 分支内两用法故 grep 逐行是 5 个调用点.
- 问题 3(stage 术语定义与用法漂移, 已修, 采用方案 A 改头注): 代码无 stage 命名函数(跨命令函数全叫 judgeXxx), 头注原定义"跨命令形态(stage 函数)"与 1162 行把 judgeSubstitution(阶段一命令替换)归 stage 矛盾 -- 头注 15 行改"分派判定(judge 函数, 经 COMMAND_RULES 分派)+ 非分派判定(stage 函数, 阶段一与阶段三直调)", 17 行数据流同步"judge/stage 命中", 其余 8 处既有用法在新定义下自洽不改.
- 问题 4(本稿发现十五第 5 点登记未落实, 已补): AGENTS 双路径核对(全文 Read 加 grep region 仅命中行 8 与行 28)无"新增 region 同步 region_desc"指引 -- AGENTS 行 28 句尾追加该指引, 含漏加时"区域N=未映射"显形说明.
- 问题 5(历史句 9 处与 AGENTS"注释只写当前状态"的张力, 已分类处置): 清理纯变更痕迹 5 处 -- mjs 676(原缺实测漏, 改为关机/重启类子命令名单语义)、946(原死条目已删, 删尾句)、1122(曾硬编码 false 统一于本轮, 删尾句)、1199(曾列不可达分支, 删尾句), sh 101-102(旧四段模板已删, 删 101 行尾注后整行 102 删除, sh 421 行变 420 行); 保留实证论据 4 处 -- mjs 346(读方向误拦实证)、797(两表词表对齐由来)、1254(参数位置全词扫实证)、1329(degraded 置位语义论据), 它们支撑"为什么"不属变更记录.
- 问题 6(本稿形态数 49 过时, 已订正): 步骤 10 执行状态补第 8 条 -- grep -c "region: R." 当次实测 50(storageWipe 加入后的现势值).
- 评估通过项(全量读后的正面结论): 输出协议七字段与 text 末位契约双处互指存在(mjs 头 12-13 行加 sh 309-311 行); 15 族章三段式头注(防什么/级别理由/命中点)统一; TPL/R/FORMS/G_ 缩写首现定义; FALLBACK 设计理由与 GIT 三档恢复知识成本判据自足; 无死代码(joinedTexts/peelExecChain 死形参/--command 死分支均已清); firstDdTarget/isShellCFlag/commandAt/FORMS 的收口全部对应现存重复, 无过度抽象; region_desc 平行双表与 sh 三提取函数 sed 手写属有声明的已知边界, 不为它引入框架.
- 验证(2026-10-19): node --check 与 bash -n 通过; 17 区 344 条分区测试全 PASS(零行为变化); 生产与副本 sha256 三文件两处一致(mjs 69d72e55、sh f357b6cc、AGENTS 243fc371); 全部改动段写后读核对. 本轮零 git 操作(禁令有效), GUIDE 未改动(不在问题 1-6 范围).

## 注释规范整治记录(2026-10-19 第二批, 用户指令: 修四段表述加清过程性时点文字加补引用)

> 用户指令要点: 1319 四段表述按评估意见修; 代码注释里"什么时候裁决"这类过程性时点文字不需要, 注释要符合现在的代码、起指引作用不误导; 注释头与对应代码、跨函数引用写出来记得补, 不确定就查设计稿.

- 修四段表述(mjs 1318): 原"四段顺序执行(顺序有语义):"下挂五项箭头串有歧义 -- 改"顺序执行(顺序有语义): 解析与阶段一/二/三共四段, finalDecision 为四段之后的出口裁决:", 箭头串不动.
- 过程性时点文字清理(mjs 5 处): 222 删"; 实测教训"(崩溃机理句保留); 624 删"(用户裁决:"标签, 放行理由句保留; 880 删"(用户裁决)"; 910 "新增行(补漏拦," 改"以下各行一律 backup_gate:"(表行无新旧); 1340 删"(用户观察)"(实测常见事实保留); 1204 删"(漏拦方向修正)"尾注.
- 过程性时点文字清理(sh 5 处): 4 "已被用户有意撤掉"改"已撤"; 7 "(用户定的职责边界)"改"(既定职责边界)"; 39 删"(用户确认)"标签; 59 "(用户定 2 小时,...)"改"(取 7200 秒即 2 小时为上限;下限 3600 秒为可调预留)"; 157 "(用户确认)"改"(未启用备用)".
- 四档改名误伤修复(mjs 884, 本轮新发现): GIT_TABLE reset 注释写"裸/--discipline/--mixed", git 无 --discipline 选项 -- 对照设计稿细节 6 原文是 --soft, 属四档改名(soft 改 discipline)机械替换波及 git 选项文本; grep 全文 "soft" 零命中确认唯一误伤, 改回 --soft. 教训: 协议值改名的机械替换须排除非协议上下文(命令选项同形文本).
- 引用修正与补齐(mjs 2 处): 523 EXEC_WRAPPERS 第 4 消费点原写"peelExecChain 内部", grep EXEC_WRAPPERS.test 实测 4 处为 576(commandAt)/604(unwrapExecHeredocName)/658(管道)/1377(主循环) -- 改"commandAt 链内判定", 数量与实测对上; INTERPRETERS 3 处注释 grep 实测准确不动. 头注共享层清单 25 行"数字提取"补函数名 extractNums/extractOptionNums.
- 保留清单(业务语义与时点无关, 有意不动): "裁决序/交还用户/由用户决定"全部术语与四档语义; sh 28 临时停用的操作主体与验证状态标注; sh 93/181/232 "本轮"指对话轮; sh 158-159 恢复启用前的已知障碍清单; 日期取证戳(树结构取证/官方行号阅读日期, 是证据溯源不是裁决时点); mjs 346/797/1254/1329 四处"曾"论据句(上批已裁决保留); mjs 1274 "回退方式需用户裁决"是业务语义(装不装由用户决定).
- 验证(2026-10-19): node --check 与 bash -n 通过; 17 区 344 条分区测试全 PASS(零行为变化, 全部改动为注释行); 生产与副本 sha256 两文件两处一致(mjs ee531366, sh 7e5622b2); 12 项新短语 grep 全部命中, 过程性词(实测教训/漏拦方向修正/用户裁决标签/用户确认/用户定/用户观察/新增行补漏拦)除业务语义 1274 外零残留.
- 过程教训: sh 两处 Edit 失配(全半角括号不可见)按纪律改 python 行号加无标点子串断言; 脚本首版两处错 -- 删行后行号前移未重核(行号经当次 grep 订正), "用户确认"字符数算 5 实为 4(断言在写盘前拦下, 文件未损).

## GUIDE 适配批记录(2026-10-19, 用户指令: 读规划稿后分段读并处理 GUIDE 以适配新代码)

> 方法: 先分段重读本稿 641 行, 再分段读 GUIDE 480 行(每段带对照清单), 对照新代码与本会话两批注释整治的现势逐处修; GUIDE 行号引用全部当次 grep/wc 实测, 不沿用文档批旧值.

- 行数与日期 5 处: 头部证据纪律行(行 4)、第 2 节导言行(行 94)、数据流图(行 102)、2.2 标题(行 123)、行数主线尾项(行 424) -- sh 421 全部改 420(问题 5 删 sh 一行注释所致), 日期改 2026-10-19, wc 当次实测 sh 420 / mjs 1429 / test-hooks.sh 937 / tree-sitter 4306.
- 2.2 段表行号前移 1(5 行): 删行发生在 sh 102, 段表 104 起全部前移 -- 状态文件 104-155 改 103-154, Stop 消费 157-222 改 156-221, 主链 224-348 改 223-347, 裁决 350-419 改 349-418, 留痕 236-304 改 235-303(边界行号当次 grep: 103 状态文件路径决策/156 Stop 链路/349 裁决段/418 esac/303 intercept_exit 尾); 行 133 描述同步 echo 改输出(现代码是 printf).
- stage 术语对齐 3 处: 行 140 组织结构句、行 199 加规则指引、行 412 现行结构描述 -- "跨命令形态 stage" 改头注新定义"非分派判定"(judge 加非分派 stage).
- 降级表现状 2 处: 行 189 整段重写 -- 原写"降级表项在族章内(mjs:865-875), FALLBACK_GIT 的 branch/tag 项按参数拦"与现代码双重不符(表已集中共享层 FALLBACK_TABLE 272-283; FALLBACK_GIT 是 \bgit\b 词级一把抓无子命令细分), 改为集中共享层加词级粗粒度语义; 行 199 降级表项定位补"共享层降级表区域".
- 3.2 追族例修正(行 185): STORAGE 族行号 mjs:370-414 是旧 1100 行基线 -- 改当次实测 790-828(族 9 起始 830 前一行); 级别理由 dead 改 deny(旧档名残留).
- 共享层清单补全(行 145): FORMS 49 形态改 50(storageWipe 后当次 grep -c 实测); "数字提取双函数"补函数名 extractNums/extractOptionNums.
- 行号与措辞 4 处: 行 255 fail-open 引用 sh:275-278 改当次 313-315(ANALYSIS 空输出放行); 行 115 删"(用户定)"过程标签(与 sh 改后措辞一致); 行 213 "外壳只 echo text" 改"只输出 text"(现代码 printf); 行 400 现役描述 soft 改 discipline(6.1 已声明旧名废弃, 此处漏改).
- 有意不改: 行 269/302 的 echo 是事故叙述中的命令示例; 行 378 历史裁决表内 dead 是 8/21 时点旧档名(6.1 已声明废弃标注, 历史记录保留); 行 148 "阶段三跨命令六 stage" 与新定义兼容(阶段三六个确为 stage); 事故记录 5.2 内 "族内集中降级表项"(行 329)是事故 12 修复时点的历史事实, 保留; 官方行号与 git hash 类外部引用不动.
- 验证(2026-10-19): 残留扫描(sh 421/421+1429/370-414/865-875/FORMS 49/dead=毁/sh:275-278/跨命令形态加 stage/soft/段表五组旧行号)全部零命中; python 脚本 18 处断言全过并输出逐行复核; GUIDE 与副本 sha256 两处一致 903e3d0c; 本批只动 md, 代码零改动(344 条本批无需重跑, 上批已过).
- 过程: 行 4 与 94 两处 Edit 失配(中文冒号全半角), 按既定路径改 python 行号加无标点子串断言批量脚本一次执行 18 处, 断言拦下任何行号或子串不符.

## 官方知识点转移批记录(2026-10-19, 用户指令: 重读本稿官方知识点节并转移到 GUIDE, 不确定处查官方仓)

> 转移范围: 文件地图/节点 API/预算与深度守卫/树形构造细节十三条/官方权限判定文件参照 -- 全部为官方源码客观事实, 写入 GUIDE 1.7.1-1.7.3 三个子节(480 行增至 533 行); 不转移"mjs 消费点映射"(行号是 1100 行旧副本基线, 描述是重构前问题状态, 用途已完成)与"副本现状缺口清单"(历史执行清单已全部销号).

- 官方仓当次核实(全部只读, /home/rz/Openwrt Developer/kimi-code): wc 实测 src 七文件 4/46/121/69/134/3787/839 与本稿逐项一致; 深度常量 MAX_PARSE_DEPTH=500(parser.ts:67)/MAX_SUBSTITUTION_DEPTH=150(parser.ts:79)/MAX_SCAN_DEPTH=1024(lexer.ts:99) 与本稿一致; grammar FILE_REDIRECT_OPERATORS 11 个(grammar.ts:17)加 SPECIAL_VARIABLES 9 个(grammar.ts:7) 与本稿一致; package.json files 仅 ["dist"] 确认; 两判定文件 523/377 行与本稿一致; MAX_NESTED_SHELL_DEPTH=4(dangerous:17) 与本稿"深度 4"一致.
- 树形细节十三条行号全部当次 grep 重核实: 八处精确命中(1805/1789/1948/302/545/1481-1482/1887/494-497), 六处定义行与本稿记数差 2-7 行(本稿记数疑为含注释区间起点) -- GUIDE 一律采用实测定义行: parseFileRedirect 1694(本稿 1689)、parseCommand 1438(本稿 1430)、parseCommandSubstitution 2654(本稿 2661)、assembleNamelessPrefix 1533(本稿 1531)、parseSubshell 593(本稿 595)、parseHeredocContent 3694(本稿 3690)、materialize 3759(本稿 3753); scanBalancedStatements 定义 lexer:271 加注释区 242-270.
- 名单项数矛盾裁决(本稿两处记数冲突, 当次逐行实测): 判定文件参照节记"15 项/13 项"与细节 4 记"16 项/14 项"都不对 -- 实测 bashGuard PRIVILEGE_VALUE_OPTIONS 18 项(419-436 行九对)、WRAPPER_VALUE_OPTIONS 13 项(450-462 行)、LAUNCH_WRAPPERS 7 词含 time; dangerous PRIVILEGE_VALUE_OPTIONS 18 项、WRAPPER_VALUE_OPTIONS 9 项(76-84 行)、LAUNCH_WRAPPERS 6 词无 time; 本仓 PRIV_VALUE_OPTS 18 项与 WRAP_VALUE_OPTS 13 项恰与 bashGuard 逐项一致(当次对照). 本稿三处记数已订正加勘误标注(65/66/478 行); GUIDE 1.7.3 写实测值.
- dangerous 其余名单当次核实: SIMPLE_DANGEROUS_COMMANDS 11 词(27-39 行)加 mkfs. 前缀(257 行); init|telinit 含 0 或 6(260-265); systemctl 危险子命令 4 词(87-92)加值选项 4 项(94); DD_SAFE 8 项(96-105); RM_SAFE_TEMP_ROOTS 两根 /tmp 加 /temp(107); command -v/-V 豁免(214-220); NESTED_SHELLS 载荷紧邻 -c 判定(232-237); busybox 剥 applet(250-255); UNSAFE_OPERAND 19 行含 ~ 不含 {}; DYNAMIC_OPERAND bashGuard 374 行.
- GUIDE 写入(三子节): 1.7.1 源码文件地图与节点 API(表格加节点 API 要点加深度守卫行号); 1.7.2 树形构造细节十三条(每条带实测行号加对判定层的影响, 影响描述去本稿编号, 改函数名指向现势); 1.7.3 官方权限判定文件参照(两文件名单实测值加与本仓的有意差异四项); 另第 8 节查证命令表补两行(tree-sitter 源码面 wc 加 grep, 两判定文件路径), 兑现 1.7.1 的"复核命令见第 8 节"引用.
- 验证(2026-10-19): 插入区域写后读逐行核对(86-141 行衔接正确); 第 8 节两行经锚行断言插入; 规划稿四处订正经计数断言; GUIDE 与副本 sha256 两处一致 bf4b8e55; 本批只动 md 与规划稿, 代码零改动.
- 过程: 首版订正脚本按 641 行版本行号写 463, 被断言拦下(实际 478, 回写块致行号漂移), 规划稿未损; grep 重新定位后重跑通过 -- 行号随回写漂移, 动手前先 grep 是必要步骤.

### 转移完整性验收(2026-10-19 重读补遗, 按"规划稿最终删除"前提做逐条去向核对)

> 触发: 用户指令"写完请你重读, 如果规划稿最后删除呢" -- 验收标准从"搬过去"升级为"本稿官方知识点节(9-96 行)删除后 GUIDE 零知识缺口". 重读方式: 先 grep 证实 mjs 与 sh 注释零指向本稿的死引用(官方实现知识点/本稿/设计 N/细节 N 全部零命中, 代码层不依赖本稿), 再完整重读 GUIDE 1.7.1-1.7.3 全文逐条对照.

- 逐条去向清单(本稿 9-96 行每条的落点): 行 11 用途说明 -> 1.7.2 导语; 文件地图 8 条 -> 1.7.1 表加 dist 段; 契约三条 -> 1.7 原行为契约 bullet(1.7.1 表格指回, 不重复); 节点 API -> 1.7.1 四 bullet; 预算机制 -> 1.7.1 budget 行加 1.7 原 bullet; 深度守卫 -> 1.7.1 深度守卫 bullet; import 与节点类型清单 -> 1.7.1 节点类型 bullet 加 2.1 数据流图; 指针说明(行 44) -> 不适用(死引用零命中已证); 同步原则 -> 1.7 不要修改 bullet 加 AGENTS 同步状态; 树形 13 条 -> 1.7.2 条 1-13(行号全部当次实测订正); 判定文件参照两文件 -> 1.7.3 三条(数字实测订正); 消费点映射 7 条 -> 内核分散进 1.7.2 各条影响句(条 1 覆盖 redirsOf 加 judgeHeredoc 加 judgeBareRedirect, 条 3 redirsOf, 条 4 argsOf, 条 5 wordTexts 四形态收口, 条 6 judgeNestedWrite, 条 7 gitSubcmdIdx 加 judgeBareRedirect, 条 11 VAR= 跳过), 不整段转移(行号是 1100 行旧副本基线且描述重构前状态); 缺口清单 16 条 -> 不转移(已全部销号的历史执行清单, 修复产物是现役代码与测试, 教训在 GUIDE 5.2 事故记录).
- 重读发现五处遗漏, 已全部补齐: A 节点类型字符串 12 个清单加 node.ts 1-4 与 0.25.0 对应与 import 出处(1.7.1 节点类型 bullet); B 深度机制实测边界 4 层正常加 8 层降级(degraded 为深度机制与 hasError 补扫组合, 1.7.1 深度守卫尾); C command -v 豁免是官方两文件名单漂移第三处(仅 dangerous 有, bashGuard 无, 1.7.3 dangerous 条尾); D 树形条 1 影响句补 judgeHeredoc 后缀形态加 judgeBareRedirect heredoc 排除; E 树形条 5 影响句补本仓 wordTexts 四形态收口决策(word/number/raw_string/string 提文本, 其余整词).
- 验证(2026-10-19): 补遗后 1.7.1-1.7.3 全文重读(90-140 行逐行); GUIDE 534 行; 与副本 sha256 两处一致 3c4d9b91; 死引用 grep 零命中; 本批代码零改动.
- 结论: 按"规划稿删除"前提, 官方知识点节的有效知识(文件地图/契约/API/预算/深度/树形 13 条/判定文件参照/消费点映射内核)已全部在 GUIDE 自足承载; 删除本稿不产生官方知识缺口. 本稿其余部分(设计总纲/发现一至二十五/裁决过程)是历史过程记录, 是否另行归档由用户决定, 不在本批转移范围.

## 区域测试执行状态(2026-10-18, hook测试/ 目录按代码区一文件)

> 方法(用户指定): 从第一个区域起重读该区当前代码再构造测试, 危险与正当成对; 断言 returncode=0 且 stdout 可解析(发现十三教训); 分区目的是快速定位问题、每次只测一个区.

- 区域 01 命中收集与形态表: 17 条全过(协议键序/四档 region/kind 四值/多命中拼接与同键合并/桶序裁决/降级段/hasError 警告段/组展开 reason 覆盖).
- 区域 02 降级表: 18 条全过(十组表项逐组 region 与 label 精确断言/谓词三形态/词边界与命令级重定向反例/多表项命中拼接序/mv -n 同拦/hasError 补扫共用表项).
- 区域 03 树提取: 17 条全过(命令名归一三形态/字面与动态五形态含发现十六修复锁定/写方向与 string 目标/贪心首词/devnull 豁免/前缀形态/heredoc 吞行不归属/引号词三形态).
- 区域 04 参数工具: 24 条全过(动态参数不豁免/devnull 名单两形态/firstDdTarget 四分类/数字提取双路径一致性/阈值 299 与 300 边界/gitlogSeen 50 阈值两向/选项粘连等号引号前驱/非截断选项不收/终止符与引号豁免).
- 区域 05 命令位定位: 20 条全过(链式剥离含时长词与赋值/带值跳值/顶层提权不剥与链中提权剥穿/剥不动驳回/查询三形态/isShellCFlag 三形态/管道包装剥链/heredoc 双形态含执行器包装/参数位置解释器两形态).
- 区域 06 提权远程安装: 14 条全过(四提权名单词/ssh 与 scp/curl wget 外发放行裁决/apt 不解析子命令/pip npm 放行裁决/apt-get 现状放行待裁决/默认分派不误伤).
- 区域 07 系统重启与定时任务: 22 条全过(六命令名单/init 与 telinit 词级 0 6 含引号形态/非 06 放行/systemctl 子命令含 kexec 补名单/复合命令参数不误拦/crontab 短组合长选项与查询放行).
- 区域 08 删除与移动: 20 条全过(rm unlink truncate 三档/find 五形态含剥不动与查询豁免/xargs 三形态/mv 豁免词表五形态含终止符与路径子串; 构造用例发现十八).
- 区域 09 存储与进程: 24 条全过(格式化组四词含发现十九修复变体/分区组四词含查询豁免/kill 信号三形态族九变体/非致命信号与无信号放行/pkill killall; 构造用例发现十九).
- 区域 10 git: 43 条全过(GIT_TABLE 22 行逐行覆盖含三档与豁免/带值全局选项跳过两形态/参数值不误触发/log 条数两向; 单区最大).
- 区域 11 写入与覆盖: 28 条全过(tee 三形态/WRITE_CMDS 名单与 devnull 豁免/perl 双挂桶序与原地修改三形态/嵌套写入 label 归属与同桶拼接/裸重定向四形含读方向放行/rsync 触发集六形与豁免; 构造用例澄清 perl 双挂桶序期望).
- 区域 12 证据纪律: 18 条全过(字节截断两形/tail -f 三向/排除式筛选三形与粘连不误判/cut 字符与列选择/整命令禁用 kind/组合筛选阈值两向与计数范围含排序去重不计).
- 区域 13 管道远程与代码执行: 26 条全过(管道方向与包装剥穿/词级三名单内联表八语言形/长选项不误拦/引号 c/命令替换三形含单引号零误拦/heredoc 数据工具区分).
- 区域 14 分派与主流程: 12 条全过(阶段一同桶推送序/阶段三优先级降序/gitlogSeen 跨管道边界/动态命令名跳分派/默认分派触达/dd 双挂互斥/空输入/畸形树正常命中与降级标志并存).
- 合计: mjs 十四区域 313 条 + 行为对照 83 条 + 降级对照 16 条, 全部通过(2026-10-18 当次全量实测).
- 区域 15 外壳payload与事件分流: 14 条全过(7 用例乘 jq 与 sed 双路径: deny 拦截回写文案与日志/非 Bash 分流/shell 字段回退/allow 无拦截日志/坏 JSON 与空负载 fail-open/Stop 无记录 exit 0).
- 区域 16 外壳裁决四档与日志: 9 条全过(refer_user 与 discipline 两档文案 kind 与区域文字/deny 区域6/备份校验三态各就位未挂载无备份超窗口/新鲜备份放行留痕含 verify_tar 依据/空 session 不写状态文件).
- 区域 17 外壳状态文件与Stop链路: 7 条全过(拦截写入七字段/Stop 消费注入 text 并清空/窗口外静默清理/异会话行保留写回/损坏行清理/多槽两行全部注入/旧格式无 text 按 label 降级).
- sh 三区 30 条累计, 全部通过(2026-10-18 当次全量实测); 全部十七区 343 条加两套对照当次实测通过.

## 执行与提交策略(2026-10-18 用户裁决)

- 工作对象是生产 `.kimi-code/hooks/` 正式文件: 只有生产文件的改动才有连续的 git 历史线, 副本目录仅作无历史的工作参照, 两处保持内容同步.
- 覆盖与同步: 阶段实测通过后把工作成果同步到生产(mjs 与 sh 同步覆盖), 覆盖前备份可回退.
- git 保护提交: 基线提交 09cb4d6ab1(2026-10-18, 判定层 1100 行工作版覆盖生产, 六文件); 之后按执行序阶段及时提交保护, 前缀 `hooks:`, 分支 tmp/v9.2-work, 提交前调 01-commit-message skill.
- 风险警示(重要): 修改生产 hook 期间拦截防线可能失效 -- 高风险操作的拦截不保证生效. 纪律要求因此更严: 不执行 git 破坏性命令(reset --hard/push --force/rebase/branch -D 等), 不执行 rm -rf 等高危删除, 危险形态只做无风险模拟测试(printf 喂分析器/jq -nc 喂 sh), 绝不在真实会话试"看它拦不拦".
- 备份位置: /tmp/bash-analyzer.mjs.bak-prod-997(旧 997 行判定层), /tmp/tree-sitter-bash.mjs.bak-prod 与 .bak-copy(旧解析器拷贝).

## 细节 1: tree-sitter-bash.mjs 同步拷贝(已完成)

目的:判定层的解析基座与官方一致,取得扫描层修复(heredoc 正文/注释/算术区域不再干扰括号平衡扫描).

现在问题:hook 两处拷贝(生产与副本)为 2026-08-21 对账版本(sha256 fcf39ba),官方 dist/index.mjs 已更新(sha256 7448adb3, 2026-10-15 构建),差 234 行.

历史问题:AGENTS.md 记录的"与官方逐字节一致"声明已过期;hooks/AGENTS.md 的同步纪律是"整体替换,重新对账 hash,不改 dist 拷贝".

计划重构逻辑:整体替换两处 tree-sitter-bash.mjs(不打补丁);更新 AGENTS.md 的同步状态记录(hash 与日期);替换前后对同一批形态跑判定输出对比,列出行为变化清单(预期方向:heredoc 类复杂输入更少误降级).export 接口未变(parse/descendantsOfType),判定层兼容.

拦截原因与目的:本步不涉及拦截面;同步的目的是解析正确性(错误的树导致错误的判定).

执行状态(2026-10-18, 已完成):

1. 备份可回退:旧拷贝存 /tmp/tree-sitter-bash.mjs.bak-prod 与 /tmp/tree-sitter-bash.mjs.bak-copy.
2. 两处整体替换:生产与副本的 tree-sitter-bash.mjs 均替换为官方 dist/index.mjs;三处 sha256 对账一致(7448adb3...).
3. 行为对照零回归:22 条形态清单(正常/危险成对, heredoc 正文括号引号, 命令替换, 嵌套写入, 复合内 rm, 前缀 heredoc, 算术左移)加极端 heredoc 1 条加降级注入 2 条, 替换前后判定输出逐条一致;对照档 /tmp/tree-before.txt 与 /tmp/tree-after.txt.补测极端形态(heredoc 正文不平衡括号)新旧均 degraded:false -- 旧版未误判, 扫描修复是纯增益, 生效面在更极端输入, 零回归即达标.
4. 其他需一同拷贝的代码检查结论:无 -- dist 仅 index.mjs 一个构建产物, hook 目录其余文件为自有文件无官方对应物.
5. AGENTS.md 两处同步状态行更新(行 18:新 hash 加扫描层修复说明加对照记录), 写后读验证.
6. 过程教训:Edit 锚点的中文全角标点抄写连错两轮(冒号/逗号), 改用 python 无标点子串模式一轮成功 -- 中文行匹配一律走 python 子串模式, 再次确认.

## 细节 2: 四档改名与定义重写(协议值 refer_user/deny/backup_gate/discipline)

目的:档位名称与机制一致.现状 ask 借用了官方权限策略的词(kind: 'ask' 发起 UI 权限请求),我们的机制是 PreToolUse deny(AI 停下,用户处理),借词错位;soft 字面像可绕过,实为硬拦.

详细目的(定义重写后的四档语义):

- refer_user(原 ask):拦下后转交用户处理.网页端无 TUI 辅助执行(官方 TUI 可在确认框直接辅助执行,本环境不用 TUI),所以是纯转交 -- AI 在回复里说明情况,由用户决定或由用户本人执行.
- deny(原 dead):无解除通道的硬拦.备份也解除不了;用户可临时停用 hook 自行执行(方法写 sh 头注).
- backup_gate(原 backup):备份校验门.300 秒新鲜备份校验通过即放行 -- 四档中唯一有解除通道的.
- discipline(原 soft):证据纪律与写入强制的拦截.拦截方向是纪律不是安全:截断/筛选改变结论可靠性,写入绕过 Edit/Write 验证.

现在问题:名称误导新读者(ask 像有权限请求,soft 像可绕过),注释纠正成本长期存在.

历史问题:16.2 曾裁决"action 四值不变";2026-10-18 用户裁决彻底重写(变动面已经不小,设计未必合理).历史日志的旧值保留旧记录,新记录用新值,文档注明切换点.

计划重构逻辑:mjs 的 hit 调用/PRIORITY 优先级轴(改为 user 序:refer_user>deny>backup_gate>discipline)/hits 桶/finalDecision/全部注释;sh 的裁决 case 与日志格式同步新档名(文案分派随 text 上移判定层而消失);GUIDE/AGENTS/docs/01 的档位表述;批量替换执行, 替换后 grep 旧值零残留核对.标识符形式(2026-10-18 定稿):refer_user/deny/backup_gate/discipline,下划线风格统一.四档不合并(用户裁决;合并影响面评估:refer_user 与 deny 的文案模板不同(转交口吻对威慑加解释要求),合并后 sh 要按 kind 二次分派,优先级轴变化(sudo rm 的展示归属),日志语义丢失 -- 影响面大,按"合并影响面大就不分开"维持四档).

拦截原因与目的:改名不改拦截面(各档行为不变,只改名);风险是协议与文档口径同步遗漏,用 grep 零残留核对控制.

## 细节 3: 降级表集中常量区

目的:降级是"解析失败时的全局兜底路径",不是某族的危险判定;族定义不应覆盖降级路径(用户 2026-10-18 裁决).

降级定义来源(2026-10-18 与用户对齐):触发条件按官方契约 -- tree-sitter-bash 的 parse 返回 aborted(预算耗尽)或 hasError(畸形树),官方约定调用方按无法分析降级处理;降级后的处置是我们自己的定义 -- 命令词级判定,粗粒度,不区分命令与参数的风险差异,宁拦勿放,degraded 标志,单次性.实测佐证(2026-10-18):4 层命令替换嵌套正常解析(树形完整),8 层触发降级(degraded:true,词级拦死) -- 解析能力边界自动划界,超界即放弃解析一律驳回,不需要显式层数限制.用户要求的提示语义("命令构造太复杂请拆分命令组合")落 text 文案(区域十七).

现在问题:10 个 FALLBACK_* 表项定义散在各族章内,读族章时混入降级逻辑;降级的档位规则(主表 backup_gate/refer_user 档的降级一律 deny)是全局规则,散置后不自明.

历史问题:17.5 时期曾裁决"FALLBACK_MV 移回族 7 章"(族轴心承诺"一族危险在哪里判只看一族章");2026-10-18 用户裁决降级独立成区,覆盖前述.族轴心承诺收窄为"主表判定只看一族章".

计划重构逻辑:共享层设降级表区域(10 个表项定义 + FALLBACK_TABLE 拼接序 + 降级设计理由注释集中),族章删表项定义,留一行指针注释("降级表项见降级表区域");fallbackDead 构造函数随区域;拼接序逐字不变(先命中者胜, 序即优先序);label 统一"(解析降级备用)"后缀(已批准, 16.7 对齐).

拦截原因与目的:降级拦全部危险词是宁拦勿放(降级无备份校验能力);命令词级判定,粗粒度,不区分命令与参数的风险差异 -- 解析降级是单次失败,误伤代价被单次性封顶,不值得复杂判定.已知面(接受项)见历史登记(curl|grep 的 sh 参数位等).

## 细节 4: 执行器剥离重构(命令位定位单一来源)

目的:把"哪个词是真正要执行的命令"抽象为单一来源函数,名单法替代启发式,消除三处不一致.

现在问题:(1) isExecCandidate 启发式(非选项/非时长/非 VAR= 即命令位)对带值选项错位 -- 实测 env -u PATH rm -rf x 漏拦(-u 的值 PATH 被当命令位);(2) 主流程 peelExecChain/find -exec"跳一跳"/xargs 命令位三处逻辑不一致且能力递减(实测 find -exec env A=1 rm 与 xargs env rm 漏拦);(3) 名单(执行器包装/解释器/带值选项)散在判断语句内.

历史问题:启发式是历史实现;官方 kimi-code 两文件(bashGuard.ts/dangerous-command-ask.ts)是参照源,但官方两文件名单自身漂移(LAUNCH_WRAPPERS 一含 time 一不含;带值选项一 13 项一 8 项)照搬会继承漂移;官方 timeout 剥不动即放弃,sh -c 走递归解析内容(与我们内联代码一刀切的裁决不同),不可照搬.

计划重构逻辑(用户批准, 参数化名单写文件头作注释):

1. 文件头常量区(注释即说明书):执行器包装名单(保留我们特有的 setsid/timeout, 对照官方补 time 语义),带值选项名单(对照官方 WRAPPER_VALUE_OPTIONS/PRIVILEGE_VALUE_OPTIONS 整理, 覆盖 env/nice/time/sudo 类),解释器名单,时长词正则(timeout 的 5/5s 形态),VAR= 赋值正则,xargs -I/--replace 占位符规则 -- 每个名单注释写清语义与消费点.
2. 命令位定位函数(词序列输入):从位置起跳过选项,带值选项的值,VAR= 形态,时长词,执行器包装词,xargs 占位符,返回真实命令词(basename 归一).30 秒可读:名单加循环,无启发式.
3. 三处消费统一:主流程执行器剥离,find -exec 命令位,xargs 命令位;各自只保留形态差异(find 从 -exec 后起找, xargs 从头起找).
4. 附带修复:crontab 长选项 --remove(词级判定加精确项);judgeParamInterpreter 与 judgeCodeExec 的 -c 判据收敛为单一函数(消 find -exec sh -xc 组合形态漏), 即已批准的 isShellCFlag.
5. 已知面登记:xargs 其余带值选项(-a/-E 等)的值若恰为 rm/unlink 会被当命令位(误拦方向, 罕见形态).
6. 剥离失败放弃判断(2026-10-18 用户要求,降级逻辑驱动):命令位剥离不出来时(剥不动/动态参数/带值选项值不可靠)放弃判断,一律驳回 -- 不猜命令位,宁拦勿放,与解析降级同哲学.现状剥不动是保持原名不命中(漏),改为驳回.

实现定稿(2026-10-18 执行时定, 依据官方 bashGuard.ts 416-485 行当次阅读):

- commandAt(words, start) 返回 {name, idx}: 循环跳过选项(等号粘连含值跳 1, 分离带值按当前包装名单跳 2), -- 终止符, VAR= 前缀, 时长词, - 与 {} 占位; 遇包装词(执行器名单加 sudo/doas)跳过并记录当前包装; 首个非包装词即真实命令词(basename 归一); 剥完无命令返回 name 空串(idx 为 -1), 调用方按第 6 点驳回.
- 带值选项双表按当前包装切换(官方两名单语义): sudo/doas 用提权表(官方 PRIVILEGE_VALUE_OPTIONS 18 项(2026-10-19 实测订正, 原记 16), 含 -h/--host 带值), 其余与初始用包装表(官方 WRAPPER_VALUE_OPTIONS 13 项(2026-10-19 实测订正, 原记 14), env -h 是 help 无值不跳) -- 合并单表会把 env -h 的下一词当值跳过(过拦方向), 分表忠实官方.
- 顶层包装判定边界: 主流程只对执行器名单(不含量 sudo/doas)走剥链, 顶层 sudo/doas 不剥保持 judgePriv 的 refer_user 语义; 链中与 find/xargs 命令位处 sudo/doas 视为包装跳过(找真实命令, 如 find -exec sudo rm 剥到 rm 按删除拦).
- peelExecChain 保留为薄外壳(内部改调 commandAt 并切片返回); 管道与 heredoc 两个消费点剥不动时得到空串不命中(它们只找解释器, 不做命令位裁决); 驳回只发生在命令位裁决三处(主流程 find -exec xargs).
- 驳回命中形态: deny 档, region 14(CODE_EXEC 族内容不可审语义), label "命令位剥离失败 驳回".
- 已知面追加: 包装词单独执行(env 打印环境, time 无命令)被驳回拦死 -- 第 6 点用户裁决覆盖, AI 会话正当性低; xargs -a 等带值选项维持第 5 点登记.
- isShellCFlag(t): --command 与 --command= 粘连命中, 非 -- 开头的短选项串含 c 命中 -- judgeCodeExec 现行内联条件等价改调, judgeParamInterpreter 的精确 -c 比较改调(消 -xc 组合形态漏, 销号缺口 11).
- crontab 长选项: 词级判定加精确项 --remove(短选项正则维持).
- isExecCandidate 与 findExecCandidateIndex 删除, 被 commandAt 替代(销号缺口 1).

拦截原因与目的:执行器剥离的目的是"看穿包装找真实命令"(timeout 5 env rm 的真实命令是 rm), 不看穿就漏拦;名单法比启发式精确的原因是选项语义因命令而异, 启发式猜不对带值选项.

## 细节 5: 名单补齐与直接拦截(不常用命令)

目的:doas/telinit/ksh/ash/busybox(含 applet 形态)/systemctl kexec 属不常用命令, 不为它们做精细解析, 出现即拦(用户 2026-10-18 裁决:直接不解析处理直接拦截).

现在问题:名单缺失漏拦 -- 实测 busybox rm x(本机 busybox 存在, 可执行)/telinit 0(本机存在)/ksh -c 'ls'/systemctl kexec 全部 allow;doas 本机不存在但属提权工具.

历史问题:名单与官方对照发现(18.1);本机存在性实测 busybox/telinit 存在, doas/ksh/独立 ash 不存在(busybox 内有 ash applet).

计划重构逻辑:

- doas:入提权名单(与 sudo/su/pkexec 并列), refer_user 档.
- telinit:并入 init 判定(名单改 init|telinit, 共用"参数含 0 或 6 才拦") -- 一行改动, 不复杂(方案解释:telinit 是 init 的符号链接, 切换运行级别语义相同;并入后 telinit --help 与裸 telinit 查询放行, 只拦关机重启语义;比词级直拦精确, 成本一行).
- ksh/ash:入解释器名单, 词级直接拦(deny 档, 内联代码一族;不解析 -c 参数).
- busybox:词级直接拦(deny 档) -- 不剥 applet(简单化;busybox 本身是工具箱, 含 rm/mkfs 等毁坏能力, 不解析就宁拦).
- systemctl kexec:入 SYS_SUB 名单(一行).
- apt:入安装询问名单(refer_user 档;仅 apt 进名单, pip/npm 等放行(虚拟机可复用);不解析子命令, install/remove 等一律转用户, 文案走区域十一).

拦截原因与目的:这些命令在 AI 会话无正当场景(用户本人不受 hook 限制), 出现即可疑;不解析的理由是不常用, 精细判定是不必要的复杂性.档位归属按族语义(提权 refer_user, 其余 deny), 确认时可调.

## 细节 6: git 判据定稿(GIT_TABLE, 2026-10-18 逐条裁决)

目的:git 系列判据逐条定档 -- 只放裸 reset(不动 HEAD 取消暂存, 常用), 拆分豁免(简单就拆), 新增漏拦子命令.

现在问题:表格外子命令(switch/amend/merge/bisect)漏拦;stash 子命令风险未细分.定稿后 reset 不需要黑名单化 -- 现状谓词(裸/纯选项放行, 带参数/破坏选项 backup_gate)正是目标形态, 维持.

历史问题:17.1 三档设计;2026-10-18 用户逐条裁决(只放裸 reset, 其余 git 命令拆分豁免简单就拆, 推荐 backup_gate 的一律进 backup_gate, 其余推荐放行的维持现状).

计划重构逻辑(定稿清单):

- 维持现状不改:reset 裸/--soft/--mixed 放行, 带 commit/--hard/--merge/--keep 归 backup_gate;checkout 切/建分支放行, -B/-f/--force/--/路径/多参数归 backup_gate;restore --staged 放行, 工作区恢复归 backup_gate;branch -d 放行, -D/-f/--force 归 backup_gate;tag -d/-f/--force 归 backup_gate;update-ref/worktree remove/filter-branch/gc/prune/reflog expire|delete/pull/rm 归 backup_gate;rebase 归 backup_gate(--abort 豁免);push 归 refer_user(--dry-run 豁免);clean 归 deny;log 条数限制归 discipline.
- stash 逐个风险(用户裁决):pop/drop/clear 归 backup_gate -- pop 删栈记录(冲突时要 reflog 才能回), drop/clear 丢栈内工作变动;push/apply/list/show 放行 -- push 不丢变动(进栈), apply 不删栈(可重试), 查询无风险.
- 新增行(补漏拦, 一律 backup_gate):merge 全部(冲突时工作区变乱);switch -f/--discard-changes(强制切分支丢工作区, 并入 checkout 谓词;switch 切/建分支放行);commit --amend(改写最近提交);bisect(切 HEAD 调试, bisect reset 可恢复).
- 低风险不进表(维持放行):add/fetch/mv/revert/remote/config/submodule/init/clone/archive/format-patch/cherry-pick/am/apply/查询类.

拦截原因与目的:backup_gate 档是防错设计(丢工作区/移指针靠 reflog 或备份才能回);放行档是零知识重做(取消暂存/切分支/查询).超级风险(丢工作区)维持 backup_gate 的理由:备份含工作区文件, 备份校验通过即有恢复源;历史管控类(gc/prune/filter-branch)维持 backup_gate 不升 deny:备份含 .git 可救, 且升档增加用户操作成本.

## 细节 7: 专项裁决记录(原小项打包, 未被设计吸收的裁决)

> 原 7.1/7.2/7.3/7.4/7.6/7.10/7.12 已被设计总纲吸收(销号归属见执行顺序总览), 不再重复记录; 以下为设计三要素之外的独立裁决, 拦截松的写明特殊原因(第 12 条要求).

7.5 阈值与常量清单(销号: 执行序步骤 4/6): gitlog 50(THRESHOLD_GITLOG)/其他 300(THRESHOLD_LINES)/组合筛选 3(THRESHOLD_FILTER_TOOLS, 见本节 7.11)/checkout 谓词裸数字 2/解析预算 200 毫秒与 50000 节点 -- 全部提文件头常量区唯一定位, 改阈值只改一处(用户第 8 条: 数值不写死). 目的: 消改阈值时的行为意外; 现值下行为等价.

7.7 bareRedirectColon 模板化(销号: 执行序步骤 4): bareRedirectColon 改模板函数传命令名(true/false/: 三形态文案精确); WRITE_CMDS 删 awk 死条目见缺口清单 10.

7.8 redirsOf 三形态裁决(销号: 执行序步骤 4, 实现见设计 2d):

- 6.1 ls > /tmp/y 单独形态: 允许(维持现状) -- 拦截松的特殊原因: 名单外命令的重定向属转存/生成, 合理需求.
- 6.2 tee <(sort > /tmp/y) > /dev/null: 改 label 归属(实测报"tee 写文件"应报 sort 的写入).
- 6.3 cat <(ls > /tmp/y) > /dev/null: 维持拦截 -- 嵌套内藏写入(外层重定向到 /dev/null 掩护内层写文件)是隐蔽形态要拦.
- 实现: redirsOf 精确化加嵌套内写入判定, 三形态由显式判据同时满足, 消过收集的歪打正着.

7.9 grep -c/-l/-o 不扩拦(拦截松的特殊原因 -- 用户第 12 条点名的分析, 维持现状):

- 现状: 三形态均放行(实测).
- 特殊原因: -c(只输出匹配数)与 -l(只输出文件名)给出的是全量统计摘要 -- 每个匹配都数了/列了, 数字与清单本身精确; 而 head -N 截断给的是样本(历史事故"head -8 误判 660 只有 1 处"正是样本误导). 全量摘要与样本截断不是一类证据破坏. -o(只输出匹配串)丢行上下文, 风险居中, 但匹配串是全量的.
- 目的(不拦的目的): 统计与定位文件是高频正当操作(数错误次数/找哪个文件含关键字), 拦截摩擦大而证据收益小; 口径要求("引用计数时声明这是 grep -c 的结果")由纪律层口径声明原则承接.
- 裁决(2026-10-18): 不再扩拦(用户定).

7.10 动态命令名场景分析(判据归设计 2b): AI 会话单条命令无正当场景(命令文本直接可见, 不需要变量装命令名); 替代: 直接写命令名或写脚本文件(替代指引进 text 文案, 区域十三).

7.11 组合筛选阈值放宽(销号: 执行序步骤 4 连带): 2 个筛选工具放行, 第 3 个起拦(THRESHOLD_FILTER_TOOLS 2 改 3, 达到即拦语义不变). 计数范围维持"整个命令串" -- 多命令组合筛选拦截是有意设计(防 AI 用多条独立 grep 拼统计面, 用户确认非误拦), 分号/&&/管道连接都计数; &&/||/管道联用本身不拦(现状维持). 拦截松的特殊原因: 放宽到 2 个是常用妥协(两段式统计/过滤), 第 3 个起拦防证据面拼凑最大化.

## 细节 8: 文档批(历史决策并入)

- GUIDE:降级单次性/持续性原理,git 三档判据(含 merge/switch/amend/bisect 新增行),隐式耦合史(reason 曾兼任文案/判据/日志),三提取函数维护注意点(第 10 项裁决),纪律层口径声明承接(第 12 项裁决, 归属确认后写).
- AGENTS.md(hooks):两条 hooks 与 /tmp/hook拦截 路径过时修正(17.8-5),tree-sitter 同步状态更新,执行器剥离名单的维护指引.
- 注释说明书化(全程):mjs 函数必有解释, 跨文件/外联重要函数(tree-sitter-bash 的 parse 契约/EXPORT 接口)解释清楚, 修代码顺便修注释, 能简化就简化.
- sh 批的注释修正(17.8-3/4)随 sh 批执行.

## 细节 9: sh 批细化(执行序步骤 9, 2026-10-18 重读 419 行后逻辑一致处直接定稿)

- 裁决分支简化: sh:407-417 的 soft 三分支文案分派删除(region=11 判据与 reason 字面判据随文案上移 text 而消失); 裁决段各档 echo 改为输出 text; analysis_field(sh:320-337)与 extract_field(sh:182-195)加 text/kind/degraded 分支(既有字段名不变).
- md 双日志(16.2 定稿): 拦截/放行两份单文件, 命令不截断(16.1/16.2 裁决"命令完整不截断, 跨行无所谓", 删除 record_allow/intercept_exit 的 400/5000 截断逻辑 sh:295/305, 只压换行), ts 原始时间戳, 会话尾缀 8 位, 区域文字解释放末尾; 日志行不含 text(见设计 6 日志层适配).
- record_veto(sh:270-288)状态文件加 kind/text 字段(text 供 Stop 输出); 头注修正(两个官方事件矛盾 sh:3-4, Stop 消费 dirty/expired 注释偏差 sh:221 与 sh:250, 临时停用说明).

执行状态(2026-10-18, 已完成):

1. 头注三块: 事件表述改为"只注册 PreToolUse, Stop 注册已撤代码保留"(消两事件矛盾); 删过时 dist sha256 具体值改指 AGENTS.md(消双处维护); 加临时停用说明(注释 config.toml [[hooks]] 段加重启 CLI, 登记口径未复验)。
2. emit_stop_warning 函数(49 行)删除: Stop 消费改为直接输出状态文件 text 字段(设计 7 单一文案两通道), 旧格式记录无 text 时按 label 降级一行; Stop 消费注释同步(注入方式/窗口外含 ts 缺失/dirty 只判空 session)。
3. extract_field 与 analysis_field 双路径各加 text/kind/degraded 分支(jq 通用加 case; sed 按字段形态: 字符串带引号、degraded 取 true|false、text 贪婪取到行尾最后引号 -- text 是 JSON 末字段)。
4. 留痕格式按 16.2 定稿: 拦截行 = 时间 | action | label | 命令(不截断只压换行) | reason | kind= | ts=原始时间戳 会话=尾缀8位 | 区域N=文字解释; 放行行同构(action=allow-backup 加依据描述); record_allow 400 截断与 intercept_exit 5000/400 截断 bug 一并删除; 新增 region_desc 区域文字映射 1-15(含 region 15 安装软件询问)。
5. 裁决段 case 字面量分派: refer_user/deny/discipline 三档 echo sh 自写长文案改 printf 判定层 text; discipline 的 region=11 与 reason 字面量三分支删除(随文案上移消失); backup_gate 三态(未挂载/无备份/超窗口)原文保留仅缩进平移(区域十六 sh 独有)。
6. 执行中发现并修既有 bug: analysis_field 的 sed region 提取正则要求引号包值, 而 mjs 输出 region 是数字("region":5 无引号), NO_JQ 双路径下 region 恒空致日志"区域=未映射"(region_desc 让缺陷显形); 改数字兼容正则后实测 区域5=crontab删除全部定时任务 正确。
7. 无风险实测 8 组全过: deny 链路(exit 2 加 stderr=text 加日志新格式加状态文件 kind/text)、discipline 三形态 text、backup_gate 两态、allow、NO_JQ 双路径、Stop 注入 text(exit 2)、长命令 7135 字节无 truncated、放行日志新格式(造 verify_tar=ok 新鲜备份); 测试过程两次被生产 hook 当场拦截(命令替换与 tail -1), 是真实链路生效的附带证据; bash -n 每步通过; 生产与副本 sha256 一致 b2fc3215。

## 9. 文案模板与展示裁决

### 9.1 拦截模板语句(2026-10-18 逐条判定, 顺序编号区域命名; 当前最优解非终局, 文案内容可演进)

> 占位符:label=形态标识短句, cmd=原始命令. 软化程度:威慑级/教导级/询问级/提示级. 每区域:内容/目的/软化程度/判定. 实现归属:本清单是 text 模板的内容源 -- 判定层 template 表(区域一至区域十八各一模板函数, 按 hit 携带的文案区域号分派)生成 text 字段;降级追加段(区域十七)由 degraded 标志触发拼接;md 日志不含 text(见设计 6 日志层适配).

区域一:筛选截断类(discipline/truncate:head/tail/grep -m/git log 少于阈值) -- 教导版
内容:反问你是否知道输出总量 -- <cmd>(label)截断后样本小于总体, 结论可能被样本误导. 正向方案:先 wc -l 看总量再选窗口;超过 300 行的输出大部分是日志类, 用 300 以上的窗口分段看;git log 的 50 条阈值用意是防止少看历史, 被拦时把条数换到 50(如 git log -n 50)再按需往前翻;结论里声明看了多少,口径是什么.
目的:防样本误导(历史事故:head -8 误判 660 只有 1 处). 软化:教导级. 判定:教导版.

区域二:排除式筛选类(discipline/filter:grep -v/rg -v) -- 教导版
内容:反问你要排除的模式真实存在吗 -- 排除式筛选静默丢行, 模式若是正则会误匹配一族(实证:静默排除过 5 行定义). 正向方案:用 grep -E 正向匹配你要的行;确要排除时先对比排除前后的 wc -l, 在结论里声明排除口径.
目的:防静默丢证据. 软化:教导级. 判定:教导版.

区域三:组合筛选类(discipline/filter:第 3 个筛选工具起) -- 教导版
内容:反问多级筛选的每一级你都核对过行数吗 -- 组合筛选是多重预设叠加,证据破坏最大化. 正向方案:分步执行,每步 wc -l 留痕;阈值是 2 个筛选工具内放行, 第 3 个起拦, 拆开分步做.
目的:防预设叠加. 软化:教导级. 判定:教导版.

区域四:shell 写入类(discipline/write:tee/重定向写/perl -i/dd of= 写文件) -- 风险询问版加正向解释
内容:反问你知不知道 shell 写入的风险 -- 写错位置静默失败,不可察觉(没有 Edit/Write 的前后缀验证). 正向方案:文本写入用 Edit/Write 工具;必须用 shell 写时(生成物/二进制), 用 Write 工具写脚本到系统 /tmp 下再运行. 附加声明:hook 无法防止恶意破坏, 请 AI 自觉 -- 这是真实生产环境.
目的:写入可验证. 软化:询问级. 判定:风险询问版+正向+自觉声明.

区域五:整命令禁用类(discipline/disabled:sed/awk) -- 教导版加脚本三纪律
内容:反问你知不知道 sed/awk 的风险面 -- sed 的 e 动作可执行 shell,awk 可写文件, 动作判定有盲区, 已整命令禁用(替代齐全后禁用, 不是不让干活). 正向方案:读文件用 Read,筛选用 grep -E,改文件用 Edit/Write,流式处理写 python 脚本到 /tmp 运行;python 脚本三条纪律:匹配错一行即写入失败(校验不齐不写),写入后阅读前后 50 行验证,脚本文件名用日期加动作. 附加声明:hook 无法防止恶意破坏, 请 AI 自觉 -- 这是真实生产环境.
目的:替代齐全才禁用. 软化:教导级. 判定:教导版+三纪律+自觉声明.

区域六:git 破坏类(backup_gate:reset 带参/checkout 强制/restore 工作区/stash pop-drop-clear/merge/rebase/branch -D/tag -d/gc/prune/filter-branch/update-ref/worktree remove/pull/rm/amend/bisect/switch -f)
内容:反问你看过工作区状态吗(git status) -- 当前仓库工作区可能有大量未提交变动, 丢工作区是超级风险. 风险分档:移 HEAD 类(reset 带 commit/checkout -B/rebase)靠 reflog 才能回;丢工作区类(reset --hard/checkout -f/restore 工作区)改动直接丢;历史管控类(gc/prune/filter-branch/reflog expire)清恢复线索. 特别提示:reset --hard 执行前确认无未提交工作;restore/checkout 文件形态会覆盖工作区文件(先看 git diff);git clean 删未跟踪文件不走本通道(硬拦). 正向方案:备份是成本最低的恢复手段 -- hook 只校验任意工作区的新鲜备份, 无法防止恶意破坏(只能防错不防坏), 请自觉不要破坏;执行 bash backup-repo.sh 备份(300 秒内有效), 备份校验通过即解除拦截.
目的:防错(恢复知识成本). 软化:教导级. 判定:采纳(可能有/只能防错不防坏表述).

区域七:mv 覆盖类(backup_gate:mv 不带 -n)
内容:反问目标是否存在,是否要保留 -- mv 对已存在目标静默覆盖(含纯重命名). 正向方案:无损替代是 mv -n(直接放行);真的需要覆盖就先备份工作区再执行;移动非仓库目录请不要使用本通道的备份解除(备份只覆盖受保护工作区, 非仓库路径没法防护).
目的:防静默覆盖. 软化:教导级. 判定:采纳.

区域八:提权类(refer_user:sudo/su/pkexec/doas)
内容:提示 AI 会话没有密码, 此操作(label, <cmd>)执行即停. 用户也不应当给会话密码 -- API 请求链路存在泄密风险, 密码进入上下文就是泄露面. 正确做法:向用户说明要做什么,用处在哪, 由用户本人执行(不得因效率拒绝中断).
目的:授权边界+凭据安全. 软化:提示级. 判定:提示版.

区域九:远程连接类(refer_user:ssh/scp)
内容:区域八同构变体 -- AI 会话无远程凭据, 由用户执行;同样不给会话凭据.
目的:授权边界+凭据安全. 软化:提示级. 判定:同区域八逻辑.

区域十:git push 教用户类(refer_user:git push)
内容:提示仓库与上游单向 pull-only, 发布远端不可逆;AI 停止执行是为了用户不犯错(这是为了用户好). AI 教用户自己做:git push 的正确步骤 -- 先 git status 确认要发布的提交,git log 核对将推送的提交范围,明确目标分支与远端名(如 git push origin main),推送前想清楚是否要公开. 需要帮助时向用户说明后果, 由用户决定执行(不得因效率拒绝中断).
目的:发布边界+用户教育. 软化:提示级+教学级. 判定:融合版.

区域十一:安装软件询问类(apt -- 仅 apt 进拦截名单, 其他包管理器放行)
内容:直接文字问用户, 必须停下来等回答 -- 能不能装 X? 装了占用多少空间? 有没有其他恶劣影响(服务变更/依赖冲突)? 怎么回退(卸载命令)? 很多软件可以复用, 问用户最简单.
目的:环境可复用+可回退. 软化:询问级. 判定:仅 apt 拦(判定层加名单), pip/npm 等放行(虚拟机可复用).

区域十二:rm 删除类(deny:rm/unlink/find -delete/-exec rm/xargs rm)
内容:保持原样+写清风险 -- rm 删除不可恢复(误删的仓外文件备份也救不了). 必要时使用移动至回收站(gio trash, 可恢复);清空回收站由用户自己清理(用户知道哪些需要保留).
目的:不可逆删除的风险提示. 软化:威慑级. 判定:原样+风险说明+回收站替代.

区域十三:内联代码/命令替换类(deny:eval/解释器 -c/命令替换/heredoc 读脚本/参数位置解释器/动态命令名)
内容:风险询问版类似区域四 -- 反问你知不知道内联代码的风险:内容不可审(用户无法验证要执行什么), 命令替换动态构造命令. 正向方案:复杂命令写成脚本文件(内容可审)再运行;必要参数用显式值, 动态结果先单独执行取回. 附加声明:hook 无法防止恶意破坏, 请 AI 自觉 -- 这是真实生产环境.
目的:内容可审. 软化:询问级. 判定:风险询问版+自觉声明.

区域十四:管道执行远程代码类(deny:curl/wget 输出交解释器)
内容:写清风险 -- 网络下载的代码直接执行等于运行未知远程内容, 供应链风险无法回滚. 如果确实需要, 请找用户 -- 用户会替你解决拦截问题(不要自行寻找解除方法).
目的:供应链安全. 软化:威慑级+转交. 判定:采纳(不告知解除方法).

区域十五:其他 deny 类(deny:系统重启/存储毁坏/kill/系统工具箱)
内容:四段式(综合现状与 Stop 文案) -- 点名 <cmd>(label)已强制拦截;依据(docs 条款);为何不能:执行后无法恢复, 备份也无法挽回;解释要求:回复里说明你为何要调用这个高危命令,用处在哪;如需用户帮助, 告知执行后果, 由用户辅助执行(不得因效率拒绝中断).
目的:威慑+解释要求. 软化:威慑级. 判定:采纳.

区域十六:备份校验三态(sh 独有, 不走判定层 -- backup_gate 通道的校验结果)
内容:未挂载/无备份/超窗口三态现状文案保留(sh:363/397/400), 末端统一"先执行 bash backup-repo.sh 完成备份再重试".
目的:备份校验反馈. 软化:提示级. 判定:维持现状.

区域十七:降级警告(追加段, degraded=true 时任何 action 追加)
内容:本次为解析降级拦截, 命令形态超出解析预算或输入畸形, 请会话重点关注此命令;命令构造太复杂请拆分命令组合;如果是正常代码请重试, 重试仍失败则提示用户排查.
目的:降级可见+指导拆分+重试指引. 软化:提示级. 判定:采纳+重试段.

区域十八:其他 backup_gate 类(backup_gate:truncate 清空/rsync 删除同步/裸重定向清空)
内容:反问目标内容是否还要保留 -- truncate 清空文件、rsync --delete 删除同步、裸重定向清空目标, 已有内容丢了要靠备份或 git 才能回. 正向方案:确认目标可丢弃再执行;写入类操作用 Edit/Write 工具替代清空重定向;需要保留先执行 bash backup-repo.sh 备份(300 秒内校验有效即解除拦截).
目的:防静默清空与删除同步. 软化:教导级. 判定:新增(9.1 覆盖缺口 -- backup_gate 非 git 非 mv 形态原无归属, 步骤 5 执行时发现, 2026-10-18 补).

### 9.2 label 首中漂移(2026-10-18 已裁决:修)

已裁决:按命中收集层的展示优先级归并框架修(见设计 3), 四条执行约束获批准(不改拦截面/与细节 7 的阈值裁决同批测/action 逐条不变的实测对照/hit 注释同步).多命中展示用 "; " 拼接(协议字段不变, Stop 与 PreToolUse 统一).

已确认归档(原 9.1/9.3):组合筛选阈值与 &&/|| 联用见细节 7;标识符定稿 refer_user/deny/backup_gate/discipline 见细节 2;动态命令名拦见设计 2b;嵌套过深放弃判断见设计 5.

## 代码 bug 评估与修复记录(2026-10-19 第二轮, 评估视角: 判定逻辑缺陷)

任务:以代码评估分析 bug 的角度重读 bash-analyzer.mjs(1429 行)与 01-bash-guard.sh(420 行), 看完再对照 GUIDE 与本稿。方法:无风险模拟(命令文本喂分析器看判定 JSON, 不执行被测命令), 27 加 10 条用例当次实测, 基线对照组三条验证分析器工作正常后才采信结果。

### 已修复漏拦(实测确认后按约束"漏拦修复自行执行"处理)

1. dd 多 of= 取值语义相反(毁盘级):firstDdTarget 取首个非豁免目标, 而 GNU dd 对 of= 重复赋值只有最后一项生效 -- 实测 dd of=/tmp/f of=/dev/sda 只判写文件(实际毁盘)、dd of=/dev/sda of=/dev/null 误拦 deny(实际写空设备)。发现十的收口把"取首个"固化为单一来源, 设计时未对照 dd 真实语义。修复:firstDdTarget 改名 lastDdTarget 取最后一个 of= 项, 两个消费点同步; 04 区描述同步, 09/11 区补双向用例。
2. 重定向目标动态/数字节点丢失:目标提取只认 word/string/raw_string, 目标是 simple_expansion(> $out)/concatenation(> pre_$y)/number(> 5)时直接丢弃 -- 实测 echo x > $out 全放行。树形取证(2026-10-19)确认 fd 是独立节点类型 file_descriptor 非 number, 目标类型不限。修复:抽 targetOf 单一来源(第一个非 file_descriptor 命名子), redirsOf/judgeNestedWrite 两处消费; cat <(sort > $out) 现正确归属内层 sort。
3. 命令位定位错位(timeout 小数时长):DURATION_RE 不吃 3.5(timeout 支持小数秒), timeout -k 2 3.5 rm 的 3.5 当命令名, rm 被跳过 -- 实测 allow。修复:DURATION_RE 加小数形态, WRAP_VALUE_OPTS 补 timeout 的 -k/--kill-after。
4. 命令位定位错位(xargs 带值选项):WRAP_VALUE_OPTS 无 xargs 专有带值选项, xargs -d x rm 与 xargs -I FOO rm FOO 的字母值被当命令位 -- 实测 allow。设计 4 第 5 点只登记了"值恰为 rm/unlink 误拦方向"的已知面, 漏了反向漏拦。修复:WRAP_VALUE_OPTS 补 -d/-E/-e/-I/-L/-P/-s, 注释说明超出官方对照范围的原因。
5. 动态词在命令位/子命令位不保守:commandAt 对含替换词返回非空名字(与 commandNameOf 动态返回空串的语义不一致), find -exec $c {} + 不驳回; git $op 的子命令动态 GIT_TABLE 不命中直接放行(可为 push/clean)。修复:commandAt 遇含 $ 或反引号的词返回空名走驳回, judgeGit 对动态子命令命中 codeDynamicName。
6. git branch 改名移引用漏:branch 谓词只查 [Df] 与 --force, -m/-M/--move(改名移引用)不命中 -- 实测 allow。修复:谓词加 --move 与 [fmM]。
7. killall5 不在进程终止名单 -- 实测 allow。修复:judgeKill 名单补 killall5。
8. crontab 空内容安装漏:crontab /dev/null 装空 crontab 等价删除全部定时任务, 原只拦 -r 形态 -- 实测 allow。修复:isDevNull 词命中独立形态 crontabInstallEmpty(label 分开, 不动 crontabRemove 既有 label 与断言)。
9. systemctl 关机 target 漏:SYS_SUB 严格匹配, systemctl isolate reboot.target 与 poweroff.target 不命中 -- 实测 allow。修复:正则加 (.target)? 后缀(词级语义与现有一致扩展)。
10. perl -E 漏:INLINE_OPT 的 perl 只有 'e', -E 是 -e 的特性增强等价执行(区分大小写漏) -- 实测 allow。修复:flags 改 'eE'。
11. 撤销项:cut -f 曾按"取列丢列"注释加拦截, 测试揭示"cut 列选择高频正当放行"是既有裁决(断言 allow), 注释那句是组合筛选计数语义 -- 撤销修改, 列为待裁决问题。

### 待裁决面(过拦修复与设计取舍须用户批准, 已登记 GUIDE 5.1)

1. perl -pie(原地后缀 e)被 -i 后缀字母判为内联 flag 拦 deny 级(实际原地修改应 WRITE 档);
2. 裸 >> 追加与 : >> 被判"裸重定向清空"(追加不清空, 文案也不准; judgeBareRedirect 与降级谓词都不分 > 与 >>);
3. git merge --abort 与 bisect reset(安全恢复操作)无豁免(rebase --abort 有, 不对称);
4. parted print 只读查询无豁免(fdisk -l 有, 不对称);
5. judgeParamInterpreter 全词扫把 find -name python3 文件名参数当解释器词(发现二十修复引入);
6. command --version 查询不被 isCommandQuery 认, 剥不动驳回 deny;
7. cut -f 与 FILTER_TOOLS"取列丢列"注释的设计张力(-f 是否同 -c 拦);
8. find/xargs 内层非删除危险命令不判(find -exec reboot/mkfs/xargs rm 等, 实测 allow) -- 判定架构只对内层查删除族, 全族判定是架构扩展。

### 验证与同步

- 修复后 344 条全过; 新增 26 条锁定用例(07 加 4/08 加 7/09 加 3/10 加 5/11 加 5/13 加 2, 危险与正当成对), 370 条全过(当次实测)。
- 04 区描述同步 lastDdTarget 新语义; sh 头注"find/xargs 宁拦勿放"改漏拦方向如实表述; GUIDE 5.1 补登记两条。
- 副本同步与 sha256 对账在收尾执行。

### 本轮暴露的教训

1. 改判定方向前必须核对既有裁决(cut -f 的 allow 断言就是裁决固化) -- 注释语境(组合计数)与单工具判定语义不同, 单凭注释推断方向会改错;
2. "收口/单一来源"不等于语义正确(dd 收口把错误的"取首个"固化, 设计时未对照真实语义) -- 收口前先验证语义本身;
3. 修复引入的测试失败要逐条鉴别是断言过时(label 变更)还是方向冲突(判定变更), 处置不同。

## 待裁决面处置记录(2026-10-19 第二轮续, 用户逐项裁决后执行)

用户对八项待裁决面的裁决与执行结果:

1. perl -pie 归 WRITE 档(按建议):新增 SUFFIX_START 表(perl 的 i 是原地后缀起始, 之后字母不判内联 flag), -pie 判定为原地修改 discipline, -pe/-e/-E 仍拦内联. 11 区补锁定用例.
2. 裸 >> 判清空(批准处理):新增 isClearRedirect(清空操作符只认 >/>|/&>, 追加 >>/&>> 不算清空), judgeBareRedirect 两分支(无 command 与冒号/true/false)统一消费, 降级谓词加负向前瞻 (?!>). 执行中发现冒号分支漏改(: >> 仍拦), 补判定后五形态实测正确(> 与 : > 拦, >>/true >>/: >> 放). 11 区补 3 用例.
3. merge --abort 与 bisect reset(解释后按原则统一):两者都是恢复类操作且确实移动分支指针/工作区(merge --abort 是 reset --merge 语义回退, bisect reset 切回起点恢复工作区), 按用户裁决"只要移动 HEAD/工作区都去备份"维持 backup_gate; 同理 rebase --abort 也移分支指针回退, 其豁免去除 -- 三者统一不设豁免, 消除不对称. GIT_TABLE 注释写明判据, 10 区补 merge --abort/bisect reset 用例并更新 rebase --abort 断言.
4. parted print 查询豁免(按推荐):豁免条件加 print 词(与 fdisk -l 对称). 09 区补 print 放行与 mklabel 拦截成对用例.
5. find -name python3 误拦(按推荐):根治于 judgeParamInterpreter 删除(见第 8 项), 文件名参数不再被当解释器词. 08 区保留 find 查询放行用例.
6. command --version(改造不复杂就修):isCommandQuery 加 --version/--help 长选项信息查询豁免. 05 区补用例.
7. cut -f 拦截(裁决):恢复 cutFields 形态与判定, 12 区断言反转(原"高频正当放行"用例改拦截断言, 组合筛选归并 label 断言更新).
8. find/xargs 内层全族判定(出方案处理, 先想设计框架与复杂度):树形取证确认内层命令只是 word 参数非 command 节点(主流程遍历覆盖不到); 四问评估(系统性缺陷/结构层根因/收敛建议/一致性原则裁决支持); 复杂度评估结论 -- mjs 主体合理复杂, 唯一不合理处是 judgeParamInterpreter 的全词扫(用过宽判定弥补结构缺口). 方案:抽 dispatchInner(内层命令走 COMMAND_RULES/DEFAULT_JUDGES 全族分派, 与顶层同判据), find/xargs 分支的 rm/unlink 特判保留专属形态, 其余命令 dispatchInner; 删除 judgeParamInterpreter 及 codeParamInterpreter 形态(内层解释器 -c 由 judgeCodeExec 经分派自然覆盖); 净行数约持平, 结构收敛. 实测:find -exec reboot/mkfs/xargs rm 全拦, find -name python3 误拦消除, 05 区 4 条断言更新为经 judgeCodeExec 的 label, 08 区补 4 内层用例.

遗留待裁决(新增):内层 sudo/doas 提权语义 -- 链内剥穿只找真实命令判危险(既有裁决, 规划稿 500 行), 提权本身不单独命中 refer_user(顶层 sudo rm 是 refer_user 而 find -exec sudo rm 是 deny, 不一致); 是否补命中待用户定.

验证:383 条测试全过(370 加 13: 05 +1/08 +4/09 +2/10 +2/11 +4), 当次实测; sh 头注与 GUIDE 5.1 同步为裁决后状态.

## 内层 sudo 提权语义裁决记录(2026-10-19 第二轮续二, 用户要求第一性原理解释后定案)

问题:链内剥穿(既有裁决:找真实命令判危险)使 find -exec sudo rm 归 deny(删除)而顶层 sudo rm 归 refer_user(提权), 同风险构成两种形态两个裁决.

第一性原理解释(定案依据):1) 判据正交 -- refer_user 的判据是授权(谁有权执行), deny/backup_gate 的判据是可逆性, sudo 恒触发授权轴(改变执行身份, 与后续动作无关);2) 风险事实并存 -- find -exec sudo rm 同含提权与删除两事实, 应逐事实命中、归并取桶序(refer_user 优先), 现状漏登记提权事实;3) 分类错误 -- sudo/doas 是包装+授权越界, 与纯包装(env/nice/timeout)不同类, 剥穿跳过可以但恒定的授权事实不能随之丢弃;4) 一致性检验 -- 两形态风险构成相同裁决应相同, 若"不补"正确则顶层判 refer_user 就错, 而顶层 refer_user 是 8/14 定稿不可动, 故错在内层.

裁决与实施:补命中 -- judgeDestroy 的 find/xargs 分支在命令位起扫段扫 CHAIN_PRIV, 命中即 hit(FORMS.privilege);链终剥不动时扫到词尾(与顶层 sudo 单独同档);非包装命令参数内的 sudo 不误伤(foo sudo rm 放行). 实测:find -exec sudo rm / xargs sudo rm / find -exec env sudo rm / find -exec sudo 四形态全部 refer_user region=1 '提权操作 sudo', 与顶层同档;foo sudo rm 保持 allow.

一处认识修正(如实登记):预期"归并文案两段(提权+删除)都在"不成立 -- finalDecision 跨桶不归并(取第一个非空桶即 return), 实际文案只有提权段, 与顶层 sudo rm 完全同形态;一致性达成, 但"文案更全"的说法作废.

测试:05 区"链中提权剥穿"用例断言更新(refer_user), 补 4 条锁定用例(xargs 链/多级包装链/链终剥不动/参数内不误伤), 387 条全过.
