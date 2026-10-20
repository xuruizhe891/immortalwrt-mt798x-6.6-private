# hook 文件组维护与阅读手册

> 定位:本目录(`.kimi-code/hooks/`)的完整手册 -- 官方机制的功能限制(官方文档+官方源码双重证据)与本仓 hook 文件组(`01-bash-guard.sh` 外壳 / `bash-analyzer.mjs` 判定层 / `crash-notice.sh` 故障提示层 -- 现役测试为 hook测试/ 分区测试, 见 2.1)的阅读与维护方法.浓缩进场规则在同目录 `AGENTS.md`(改动本目录任何文件前必读);本手册是完整版.
> 证据纪律:官方机制结论全部标注官方文件路径与行号(官方仓库 `/home/rz/Openwrt Developer/kimi-code`,查证时点 HEAD `5eb8acd22`,2026-10-19 当次;tree-sitter 源码面与官方判定文件为 2026-10-19 当次);本仓结构结论标注本仓文件行号(2026-10-21 当次实测:sh 458 行 / mjs 1526 行 / crash-notice.sh 56 行 / tree-sitter 4306 行 / 分区测试 18 文件 426 条(当次 wc 与实跑)).行号会漂移 -- 引用前当次 grep/Read 复核,不凭本手册的数字.
> 知识来源:官方源码第一,官方文档第二,历史手册(`tmp/ai-sessions/hook文档中转-20260820/` 下 0814 变更历史与 0815 维护指南,非永久保留物)只作线索;本手册吸收其有效知识并全部经当次复核.
> 节导览:1 官方机制与功能限制 / 2 hook 文件组结构 / 3 阅读路径 / 4 维护规程(含修补方法论) / 5 已知边界与失败模式(事故完整记录) / 6 设计决策与用户裁决链 / 7 变更历史脉络 / 8 证据出处与查证命令.

---

## 1. 官方机制与功能限制

> 本节回答"官方给了我们什么,限制在哪".每条结论附官方证据位置;官方仓库会演进,引用前当次复核(本节目录式查证命令见第 8 节).

### 1.1 hook 是什么:事件驱动的本机脚本

官方定义(`docs/zh/customization/hooks.md` 第 3 行):hook 是自动触发机制 -- 预先告诉 CLI"每当发生 X,运行这个脚本",脚本在本机执行.触发时 CLI 把事件详情打包成 JSON 经 **stdin** 传给脚本;脚本的意图由**退出码**与 **stdout** 决定.

输入 JSON 的字段是 snake_case:`hook_event_name` / `session_id` / `session_title` / `client_type` / `cwd` / `tool_name` / `tool_input`(命令串在 `tool_input.command`;官方文档 61-71 行;PreToolUse 的 inputData 组装见 `packages/agent-core-v2/src/features/externalHooks/agent/agentExternalHooksService.ts:301-316` -- `toolName`/`toolInput`/`toolCallId` 加 `sessionTitle`).

### 1.2 返回值协议与 fail-open 的完整边界

证据:`packages/agent-core-v2/src/features/externalHooks/internal/runHook.ts`(243 行,当次全读).

| 脚本结局 | CLI 判定 | 证据 |
|---|---|---|
| 退出码 0 | 放行(输出的消费见表下注) | runHook.ts:153-172 |
| 退出码 2 | **阻断**,reason = `stderr.trim()` 全文 | runHook.ts:141-150 |
| 退出码 0 + stdout 是 JSON 且 `hookSpecificOutput.permissionDecision === "deny"` | **阻断**,reason 取 `permissionDecisionReason` | runHook.ts:153-164,:191-201 |
| 其他非零退出码 | 放行 | resultFromExitCode 落到 allowResult(:166-172) |
| 超时 | 放行(先发 SIGTERM,100ms 后 SIGKILL) | :115-118,:229-235 |
| spawn 失败(脚本不存在等) | 放行 | :71-72 |
| abort 信号 | 放行 | :120-123 |
| stdout JSON 解析失败 | 放行(structuredOutput 返回 undefined) | :175-206 |

**放行输出的消费边界(2026-10-19 当次查证)**:官方文档"退出码 0 时 stdout 可附加到上下文"(hooks.md:86)是泛化表述, 只有 UserPromptSubmit 路径实现(renderUserPromptHookResult 取 message 或 stdout 纯文本, userPrompt.ts:22-39, 64-73, 再经 HookResult 事件进 TUI 转录条目);PreToolUse 与 Stop 路径的放行输出(message/stdout/stderr)在 service 层被丢弃(runPreToolUse 只取 block?.reason, agentExternalHooksService.ts:301-316) -- 即 PreToolUse 放行时脚本无法让任何输出出现在会话, 这是崩溃提示机制两态设计的根据(当下可见只能靠 exit 2 阻断).

**fail-open 是官方设计**:hook 异常,超时,崩溃,输出不可解析全部等于放行.官方文档警告(hooks.md:22-24):"正因为 fail-open,Hooks 适合做提醒和轻量拦截,但**不应作为唯一的安全防线**." -- 本仓拿 hook 当主要自动防线(原因见 1.6),用法比官方定位硬,所以**本仓 hook 的可靠性要求最高:自身 bug 就是安全漏洞,任何改动必须实测真的拦**.

超时预算:默认 30 秒(runHook.ts:30,:136-138),config 可配 1-600 秒(见 1.4).本仓 hook 的总时延实测(2026-10-19, 每形态 3 次): sh 端到端放行 54 毫秒/拦截 62 毫秒, mjs 单独 26-38 毫秒(node 冷启动约 25 毫秒为主), 降级路径与 hasError 补扫 25-26 毫秒同量级 -- 距 30 秒约 480 倍余量, 无超时风险. 执行耗时是安全指标(超时=fail-open 放行=防线失效, 本仓目的不是放行而是拦截), 改动后复测要求见 2.4.

### 1.3 事件清单与可阻断事件

事件枚举 20 种(当次实测 types.ts HOOK_EVENT_TYPES, 2026-10-18)(`internal/types.ts:3-24`):PreToolUse,PostToolUse,PostToolUseFailure,PermissionRequest,PermissionResult,UserPromptSubmit,UserPromptQueued,TurnStarted,Stop,StopFailure,Interrupt,SessionStart,SessionEnd,SessionHeartbeat,SubagentStart,SubagentStop,TaskStarted,PreCompact,PostCompact,Notification.

**可阻断的只有三个**(返回值影响主流程;其余全是 fireAndForget 观察型 -- `agentExternalHooksService.ts:118-132` 的 fireAndForget 包装):

| 事件 | matcher 匹配什么 | 阻断语义 | 证据 |
|---|---|---|---|
| `PreToolUse` | 工具名 | 工具调用前 veto,工具不执行 | agentExternalHooksService.ts:160-168 |
| `UserPromptSubmit` | 用户提交的文本 | 阻断后本轮不调模型 | :192-201,:335-384 |
| `Stop` | 空字符串 | 模型准备结束本轮时触发;阻断后 reason 作为 **role:user 消息注入**上下文并排队续跑 | :235-260 |

其余 17 种事件的返回被完全忽略(官方文档 hooks.md:95-97 与源码一致).本仓用到三个:PreToolUse(命令拦截)、UserPromptSubmit(判定层故障的延迟提示, crash-notice.sh 消费故障日志)、Stop(阻断防"换方式重试", 代码保留未注册).

matcher 是 JavaScript 正则,匹配目标因事件而异(见上表);**非法正则静默永不匹配**(无报错).同事件多条规则并行运行,任一阻断即阻断;command 完全相同的规则只运行一次(官方文档 53 行).

### 1.4 config.toml 接线约束(四字段 strict)

证据:`packages/agent-core-v2/src/features/externalHooks/configSection.ts`(36 行,当次全读).

`[[hooks]]` 每条只允许四个字段:`event`(必填,事件枚举之一)/ `matcher`(可选,正则)/ `command`(必填,非空字符串)/ `timeout`(可选,整数 1-600) -- schema 是 `.strict()`(:10-17).**多写任何字段或 timeout 超上限,整个 hooks 段校验失败被静默丢弃,hook 完全失效** -- 历史事故实证:timeout 写 6000 导致 hook 失效而 258 个模拟用例全绿(模拟测试验证不了 config 加载层).

本仓当前接线(`/home/rz/.kimi-code/config.toml` 当次实测,530-539 行, 2026-10-19):两条 `[[hooks]]` -- `PreToolUse` matcher `^Bash$` timeout 599 command 指向 `01-bash-guard.sh`;`UserPromptSubmit` 无 matcher(匹配全部用户消息) timeout 5 command 指向 `crash-notice.sh`.Stop 注册已撤(sh 头注同口径).`[[hooks]]` 变更需重启 CLI 生效(2026-10-19 实测:注册 UserPromptSubmit 后重启才触发);改完必须走真实链路验证(4.6 节). 新 hook 文件注册前必须确认执行权限 -- config 的 command 以完整路径直接执行, 无 x 权限时 shell 报 Permission denied(退出 126)走 fail-open 静默失效(2026-10-19 实测教训, 模拟测试以 bash 前缀调用不依赖 x 权限覆盖不到).

### 1.5 Stop 事件的注入机制(本仓第二通道的原理)

证据:agentExternalHooksService.ts:235-260(registerLoopHooks)与 :409-420(runStop).

- 触发时机:每个 step 结束后(onDidFinishStep),若本轮 finishReason 非 tool_calls 非 filtered,无待决请求,才跑 Stop hook -- 即"模型准备结束本轮"那一刻.
- 阻断效果:hook 返回 reason 后,CLI 做三件事 -- 置位 `stopHookContinuationUsed`(:248),把 reason **全文**作为 `role: 'user'` 消息 append 进上下文(origin `system_trigger/stop_hook`,:249-254,**无长度截断**),入队续跑请求让模型继续(:255-256).
- 防循环:`stopHookContinuationUsed` 置位期间 runStop 直接返回(:411),回合结束时复位(:386-394).本仓状态文件记录另有一次性消费设计(2.2 节) -- 双重防护.
- PreToolUse 与 Stop 的文案通道差异:PreToolUse 的 stderr 是工具错误结果(模型可忽略),Stop 注入的是 user 角色消息(模型无法忽视) -- 本仓利用这个差异做"拦截时简洁,最终警告完整"双文案.

### 1.6 permission 层在 v2 引擎下失效(本仓的关键前提)

证据:当次全量 grep `addRules`(`packages/`+`apps/`) -- 命中全部是定义点(`agent/permissionRules/permissionRulesService.ts:38`,接口 :29)与 test 目录/test harness,**src/ 下生产代码零调用方**.即:`config.toml` 里的 `[[permission.rules]]` 段(本仓当前 24 条)在 v2 默认引擎下**不注入运行时,不生效**.

结论:**v2 引擎下 hook 是唯一自动防线**(官方 permission 层名义存在,实际断路).这是本仓 hook 可靠性要求最高的根本原因,也是"已知边界"一节里"复杂命令大多放行"的真实备用只剩用户在场.若官方未来修复(addRules 接入),本仓的 permission.rules 才会复活 -- 查证命令见第 8 节.

### 1.7 tree-sitter-bash 解析器依赖(判定层的全部根基)

证据:官方包 `packages/tree-sitter-bash/`(README 273 行当次全读;包 git 历史两笔(2026-10-19 当次实测): `e55608845`(2026-07-28, PR #2016)与 `ca5cc7621`(2026-09-03, 扫描层修复, 本仓拷贝已含) -- 本仓拷贝与官方 dist 对账一致无更新缺口).

- **是什么**:纯 TypeScript bash 解析器(无运行时依赖,无 wasm),命名节点类型与 tree-sitter-bash 0.25.0 一一对应,官方为"agent 侧命令权限分析"打造(README:5).本仓拷贝其构建产物 dist 为 `tree-sitter-bash.mjs`(4306 行;sha256 `7448adb3a712368911f24bd00ab062e818b1de733571fa905cb7235920631221`,2026-10-18 与官方 dist/index.mjs 逐字节对账一致).
- **行为契约**(README:9-11,:62-74):**永不抛错** -- 预算耗尽返回 `{ok:false, reason:'aborted'}`;畸形输入(未闭合引号/未完结构)返回降级树 `{ok:true, hasError:true}`(部分节点保留,无法恢复的包进 ERROR 节点);内部异常最后防线降级为单 ERROR 子节点树.官方根 AGENTS.md 明确要求:**调用方必须把 aborted/hasError 树当作"无法分析"并降级处理** -- 本仓落实为:aborted 走降级表(宁拦勿放),hasError 正常判定后追加降级表补扫(2.3 节).
- **预算语义**(README:51-60):预算限制总工作量而非输入大小 -- 数百 KB 字符串/heredoc 正常解析(节点少);触发中止需病态节点数输入(MB 级 case 语句,数万算术表达式).默认预算 50ms/50000 节点;本仓用 **200ms/50000**(官方性能节:100KB 现实脚本 20-60ms,与 50ms 同量级,官方建议解析整脚本时提高 timeoutMs;本仓单行命令场景 200ms 余量充足).可用环境变量 `ANALYZER_TIMEOUT_MS`/`ANALYZER_MAX_NODES` 覆盖(测试强制降级用).
- **深度上限**(README:41-49):`MAX_SUBSTITUTION_DEPTH=150`(命令替换嵌套)/ `MAX_PARSE_DEPTH=500` / `MAX_SCAN_DEPTH=1024` -- 病态嵌套局部降级(ERROR 节点)而不是栈溢出.
- **性能量级**(README:255-273):典型单行命令约 4µs;400KB 节点炸弹约 20ms 内中止(测试硬保证 <100ms).
- **已知差异**(README:76-253,与参考实现 79 组 pinned 差异):与本仓判定直接相关的一处 -- **前缀 heredoc(`<<EOF cat`)在本解析器正常解析,参考实现报错** -- judgeHeredoc 的前缀形态判定正依赖此行为.差异面存在性登记,不逐项核对.
- **不要修改这个文件**:dist 拷贝改了无法与官方同步;需要修复时去官方仓查证,整体替换,重新对账 hash.

#### 1.7.1 源码文件地图与节点 API(2026-10-19 当次实测官方仓)

上文 bullet 是 README 面的结论;本小节是源码面事实, 文件行数为当次 wc, 行号漂移复核命令见第 8 节.

文件地图(全部位于 `packages/tree-sitter-bash/src/`):

| 文件 | 行数 | 职责 |
|---|---|---|
| index.ts | 4 | 导出聚合 -- node/budget/parse/grammar 四模块 |
| parse.ts | 46 | parse 入口, ParseResult 判别联合, 退出契约三条(见上文行为契约 bullet) |
| node.ts | 121 | SyntaxNode 接口, SyntaxNodeBuilder, descendantsOfType |
| budget.ts | 69 | ParseBudget/Aborted, tick 每节点计数加时限检查, progress 只查时限(长扫描循环用) |
| grammar.ts | 134 | 静态语法表 -- FILE_REDIRECT_OPERATORS 11 个(grammar.ts:17, 含 0.25.0 解析不了但真实 bash 的 <>),SPECIAL_VARIABLES 9 个(grammar.ts:7),声明/unset 关键字,保留字,表达式优先级与操作符表 |
| parser.ts | 3787 | 递归下降核心 -- 一语法规则一方法(parseList/parsePipeline/parseCommand...), 节点范围与子布局对齐 tree-sitter-bash 0.25.0 |
| lexer.ts | 839 | 词法与平衡扫描(MAX_SCAN_DEPTH=1024, lexer.ts:99) |

dist 打包只含 `dist/index.mjs`(package.json 的 files 仅 `["dist"]`) -- 权限判定文件(bashGuard/dangerous-command-ask)天然不在解析器包内, 拷贝 dist 作同步对象是保守行为.

节点 API 要点(node.ts 1-121):

- SyntaxNode 字段:type/text/startIndex/endIndex/isNamed/parent/children/namedChildren.
- 与 tree-sitter 的刻意偏差:偏移是 UTF-16 码元(非 UTF-8 字节);text 创建时预计算, 恒等于 source.slice(startIndex, endIndex).
- children 含匿名节点(标点/关键字), namedChildren 只命名节点;descendantsOfType 只遍历命名后代(不含 root 自身), 显式栈防深树爆栈(node.ts 104-121).
- 判定层依赖的节点类型字符串 12 个(command/command_name/word/number/file_redirect/heredoc_redirect/command_substitution/process_substitution/variable_assignment/simple_expansion/redirected_statement/pipeline)与 tree-sitter-bash 0.25.0 命名一一对应(node.ts 1-4);判定层经 dist 拷贝 import { parse, descendantsOfType } 消费这棵树.
- 深度守卫(上限值 2026-10-19 当次 grep 实测):词级替换 MAX_SUBSTITUTION_DEPTH=150(parser.ts:79);复合命令 scopeDepth,${} 嵌套 literalDepth,表达式括号 exprDepth 三者共用 MAX_PARSE_DEPTH=500(parser.ts:67);超限是局部降级(ERROR 节点或复合关键字回落普通命令), 不爆栈不整体放弃.实测参照(2026-10-18): 4 层命令替换嵌套正常解析, 8 层触发降级 -- degraded:true 正是深度机制与 hasError 补扫的组合.

#### 1.7.2 树形构造细节十三条(2026-10-19 当次实测官方仓, 均影响判定层)

判定层的提取与归属逻辑按这些树形行为适配;读 redirsOf/argsOf/wordTexts/judgeHeredoc 等函数注释里的"实测树形"类声明时, 回本节对照.

1. heredoc_redirect 吞入行剩余(parser.ts 1805 swallowAfterHeredoc):行上的参数/重定向/管道尾/&& || 尾/;/& 后续语句全部嵌入 heredoc_redirect 节点(参考语法同此, 为树无重叠).`cat <<E; echo x` 的 echo x 也在该节点内 -- 判定层取本命令直接子重定向与 label 归属须按嵌套关系处理, redirsOf 只取父恰为 redirected_statement 的直接子,不跨层上溯即为此;judgeHeredoc 后缀形态与 judgeBareRedirect 的 heredoc 排除同样依赖此节点结构.
2. 一行一个 heredoc(parser.ts 1789 parseBrokenHeredoc):同行第二个 << 降级 ERROR 不排队 body, 后继行按普通命令解析.
3. file_redirect 目标贪心(parser.ts 1694 parseFileRedirect):命令名之后的重定向贪吃目标词(`cmd > out arg` 的 arg 归重定向不是参数), 前缀位置恰吃一个(`> a cmd x` 的 cmd 仍是命令名) -- redirsOf 目标取第一个词即按此.
4. command 子布局(parser.ts 1438 parseCommand):[前缀(variable_assignment/前缀重定向), command_name(一个 literal 子), 参数词, 内联 herestring, 尾随 subshell];trailing 重定向由 redirected_statement 包裹;`foo (ls)` 的 subshell 是 command 子 -- 参数提取须排除非词子节点(argsOf 的跳过清单据此).
5. 词的多片形态(parser.ts 1948 parseLiteralPieces):多片包 concatenation, 单片直返;`$"..."` 起始是 translated_string;纯数字片是 number.concatenation 不是 word, 词提取遇到按动态处理(官方 literalText 对它返回 undefined 丢弃) -- 本仓 wordTexts 按同语义四形态收口(word/number/raw_string/string 提文本, 其余节点按原样整词不拆静态片段).
6. $(< file) 特殊形态(parser.ts 2654 parseCommandSubstitution):内层为纯 file_redirect/herestring 的 redirected_statement 时拆壳, file_redirect 直挂 command_substitution -- judgeNestedWrite 须识别无 redirected_statement 包装的直挂形态.
7. 无名前缀组装(parser.ts 1533 assembleNamelessPrefix):纯赋值是 variable_assignments(多)/variable_assignment(单), 赋值与重定向混合是 redirected_statement, 均无 command 节点 -- variable_assignment 会进 args(gitSubcmdIdx 特意跳过), `> out` 纯形态走 judgeBareRedirect.
8. 扫描层六类干扰防护(lexer.ts 271 scanBalancedStatements 定义, 注释 242-270):case 模式收尾的 ) 不计数(词法近似语句位置, `echo case` 不混淆), heredoc body 整体跳过, (( 算术整体跳过(防左移 << 误判 heredoc), 注释行跳过(透过续行回溯判断前导), ${}/$[] 平衡跳过, [ ]/[[ ]] 平衡跳过 -- heredoc 树形正确性的基础, 官方 2026-10-15 构建的扫描层修复即这六类.
9. 深度超限三形态:词级替换超 MAX_SUBSTITUTION_DEPTH 返回 ERROR 加 hasError(parser.ts 302 parseScopedStatements);复合关键字超 MAX_PARSE_DEPTH 回落普通命令(parser.ts 545 parseCompoundGuarded);subshell 超深按 token 跳到匹配右括号, 词内括号不干扰计数(parser.ts 593 parseSubshell).
10. case_item 内 esac 不作参数(parser.ts 1481-1482, caseItemDepth 计数):解析器已知近似, case 内命令以 esac 为参数时在此截断.
11. 前缀赋值禁用保留字解读(parser.ts 494-497 注释, parseStatementCore 498):`x=1 if ...` 的 if 是普通词 -- 影响 VAR= 剥离与关键字判定的交互面.
12. heredoc_body 内容(parser.ts 3694 parseHeredocContent):quoted delimiter 的 body 不解析内容(completeHeredocs 的 1887 行分支);body 内 $' 非 ANSI-C;每个裸块(含开头)成 heredoc_content 节点.
13. materialize(parser.ts 3759):Frame 树两遍转 SyntaxNodeBuilder(先建节点后挂子), 显式栈防深树, 不再计预算.

#### 1.7.3 官方权限判定文件参照(名单对照源, 2026-10-19 当次实测)

改本仓名单(EXEC_WRAPPERS/INTERPRETERS/带值选项双表等)时对照这两个官方文件;两文件同名名单自身漂移(下表照实登记), 对照整理而不照搬.

- bashGuard.ts(523 行, packages/agent-core-v2/src/features/tower/):Tower 保护区 veto 专用, 解析失败即 veto(与本仓降级宁拦勿放同向).名单(当次逐项实测):PRIVILEGE_WRAPPERS=sudo/doas;PRIVILEGE_VALUE_OPTIONS 18 项(9 对短长选项, 与本仓 PRIV_VALUE_OPTS 逐项一致);LAUNCH_WRAPPERS 7 词 env/command/exec/nohup/builtin/nice/time;WRAPPER_VALUE_OPTIONS 13 项(与本仓 WRAP_VALUE_OPTS 的官方对照 13 项逐项一致, 本仓另补 xargs/timeout 带值选项 9 项 (见有意差异));NESTED_SHELLS=sh/bash/dash/zsh/ksh/ash(-c 载荷递归解析).动态操作数 DYNAMIC_OPERAND=/[$`*?[\]{}]/(374 行);normalizeCommandName=basename 加小写加去 .exe(本仓 commandNameOf 归一出处).
- dangerous-command-ask.ts(377 行, packages/agent-core-v2/src/agent/permissionPolicy/policies/):ask=UI 权限请求(本仓四档改名的对照根源);解析失败降 unanalyzable(yolo 模式放行, 非 yolo 询问);嵌套 shell 深度 MAX_NESTED_SHELL_DEPTH=4(17 行).与 bashGuard 的同名名单漂移(当次实测):LAUNCH_WRAPPERS 6 词无 time;WRAPPER_VALUE_OPTIONS 9 项;动态操作数 UNSAFE_OPERAND=/[$`*?[\]~]/(19 行, 含 ~ 不含 {}).危险名单:SIMPLE_DANGEROUS_COMMANDS 11 词(27-39 行: shutdown/halt/poweroff/reboot/bcdedit/diskpart/format/restart-computer/stop-computer/mkfs/wipefs)加 mkfs. 前缀变体(257 行);init|telinit 并判,参数含 0 或 6 拦(260-265 行);systemctl 危险子命令 4 词 poweroff/reboot/halt/kexec(87-92 行)加 SYSTEMCTL_VALUE_OPTIONS=-H/--host/-M/--machine(94 行);dd 仅拦 of= 指向非白名单设备 -- DD_SAFE_DEVICE_TARGETS 8 项(96-105 行, of= 指向普通文件不拦);rm 操作数全在 /tmp 与 /temp 且无 .. 时豁免(RM_SAFE_TEMP_ROOTS 两根, 107 行);command -v/-V 查询豁免(214-220 行, 本仓 isCommandQuery 出处; 仅此文件有, bashGuard 无 -- 官方两文件名单漂移第三处).
- 与本仓的有意差异(不照搬的理由):busybox 官方剥 applet 递归(250-255 行), 本仓词级直拦(不解析, 宁拦勿放);嵌套 shell 与 eval 官方递归解析载荷内容, 本仓内联代码一刀切(内容不可审一律拦);动态操作数官方按 dropped 放行 git 路径, 本仓剥离失败驳回;dd 豁免集合官方是安全白名单语义(DD_SAFE), 本仓 isDevNull 是零信息输出设备语义 -- 双向差异已登记于 isDevNull 注释; 带值选项名单官方 WRAPPER_VALUE_OPTIONS 13 项, 本仓 WRAP_VALUE_OPTS 另补 xargs 七项与 timeout 两项 (防命令位错位漏拦, 官方表无此二命令), 本仓名单共 22 项.

---

## 2. 本仓 hook 文件组的结构

> 本节回答"我们的代码长什么样".行号为 2026-10-21 当次实测(sh 458 / mjs 1526 / crash-notice.sh 56 / tree-sitter 4306 行, 分区测试 426 条(2026-10-21 当次 wc)),漂移后以当次 grep 为准.

### 2.1 文件地图与数据流

```
config.toml [[hooks]] 两条(PreToolUse matcher ^Bash$ timeout 599 / UserPromptSubmit timeout 5 指向 crash-notice.sh)
        |  PreToolUse: stdin JSON
        v
01-bash-guard.sh(外壳,458 行)
        |  printf ... cmd ... | node bash-analyzer.mjs(捕获退出码与 stderr; 空输出=判定层故障, 按 HOOK_CRASH_MODE 两态处置并写故障日志)
        v
bash-analyzer.mjs(判定层,1526 行) -- import ./tree-sitter-bash.mjs(官方解析器 dist 拷贝,4306 行,不改)
        |  stdout JSON {action, region, label, reason, kind, degraded, text} 或 {action:"allow", degraded}
        v
01-bash-guard.sh 裁决(case 字面量分派 refer_user/deny/backup_gate/discipline;backup_gate 由外壳做备份校验)
        拦截 = exit 2 + stderr 输出判定层 text + 拦截日志 + 写状态文件;放行 = exit 0
        |  Stop 事件(当前未注册, 代码保留): 读状态文件有本会话未消费记录 -> exit 2 + text 注入
        v
hook测试/ 分区测试(18 文件 426 条, 代码区一文件; 旧测试集 test-hooks.sh 已清理, 现役验收唯一依据)

UserPromptSubmit 通道(延迟提示): crash-notice.sh(提示层,56 行) 读故障日志未通知记录 -> stdout 提示文本(官方经 hookParts 进上下文并 dispatch HookResult 事件) -> 写已通知时间戳防重复;显示形态分客户端(TUI 独立条目 / web 为 <hook_result> 原文标签, 见 5.1)
```

- `01-bash-guard.sh` -- 外壳:payload JSON 解析,调分析器(含判定层故障检测与 HOOK_CRASH_MODE 两态处置),备份校验(backup_gate 级),裁决输出,拦截与放行日志(`logs/hook-拦截日志-请勿删除.md`),判定层故障留痕(`logs/hook-故障日志-请勿删除.md`),Stop 状态文件读写.职责边界:只管 Bash 命令守卫与 Stop 阻断;未来新职责(Edit/Write 守卫等)= 新写 hook 文件,不扩展本文件.
- `bash-analyzer.mjs` -- 判定层:tree-sitter 语法树 + 危险族轴心规则.全部"这条命令拦不拦,拦成什么"的判断在这里,含 text 教学文案生成(TPL 模板表).
- `crash-notice.sh` -- 故障提示层(UserPromptSubmit 事件):消费故障日志中未通知记录输出提示文本, 写已通知时间戳防重复;与外壳经故障日志文件衔接, 互不调用. 注册约束见 1.4, 显示形态与边界见 5.1.
- `tree-sitter-bash.mjs` -- 官方解析器 dist 拷贝(1.7 节).**供应商文件,不改**.
- `hook测试/` -- 分区测试(现役主力验收):按代码区一文件,危险与正当成对,断言 returncode 与 stdout JSON.
- `test-stop-all-types.sh` / `test-stop-event.sh` -- Stop 链路测试参考(保留, 未接入现役验收;Stop 注册恢复时作为测试起点).
- `AGENTS.md` -- 浓缩进场规则(自动注入);本手册是完整版.
- `*.bak-*` / `*.copy-*` -- 历史快照与工作副本,未跟踪,非现役;现役以无后缀文件为准.

### 2.2 `01-bash-guard.sh` 外壳分段导读(458 行, 2026-10-21 当次)

| 段 | 行号(当次) | 干什么 |
|---|---|---|
| 头注 | 1-38 | 职责/目的/架构/已知漏洞面(含降级两层恢复方式与 fail-open 分层)/临时停用/协议;Stop 注册已撤口径 |
| 常量 | 41-69 | 备份映射三仓/窗口(300 备份, 7200 状态)/HOOK_STATE_DIR(默认 ~/.kimi-code/hooklogs)/分析器路径(HOOK_ANALYZER 测试覆盖口) |
| payload 读入与会话短标识 | 71-101 | JSON=$(cat) 加 payload_field 四字段提取(jq/sed 双路径单一来源, 新增字段只加 case 分支)加 SESSION_SHORT(去 session_ 前缀取 UUID 头 8 位, 留痕定位用) |
| 状态文件路径与提取 | 103-165 | state_file_path 决策(118),writeback 写回,extract_field 字段提取(jq/sed 双路径, text 贪婪取末字段依赖其 JSON 末位) |
| Stop 消费(未启用) | 167-232 | 逐行消费四分支:本会话窗口内注入 text 并 exit 2 / 窗口外静默清理 / 异会话保留 / 损坏行清理 |
| 拦截日志与留痕函数 | 236-338 | record_veto 状态文件七字段(250)/record_allow backup 放行依据(274)/crash_record 判定层故障留痕(287, 摘要含形态描述)/fault_handle 故障统一处置(296, 留痕加 HOOK_CRASH_MODE 两态)/region_desc 区域 1-15 文字(307)/intercept_exit 拦截日志(328, 会话短标识) |
| 调分析器与崩溃检测 | 340-358 | ANALYSIS 调用捕获 node 退出码与 stderr 摘要(349-350);空输出=判定层故障 -> fault_handle(未产生判定输出形态) |
| analysis_field 七字段提取 | 360-393 | jq/sed 双路径;act 提取空(输出不可解析, 非 JSON 垃圾) -> fault_handle(输出不可解析形态, 不再静默回退 allow) |
| 裁决 case | 395-458 | 拦截三档(refer_user/deny/discipline)同骨架合并一枝, 输出判定层 text;backup_gate 三态校验(未挂载/无备份/超窗口);`*)` 兜底 fail-open;exit 0(458) |

外壳设计要点:全部字段提取走双路径(jq 优先,sed 备用);backup_gate 的备份校验只在外壳做(判定层无文件系统能力),所以降级表对 backup 类命令拦死(降级时无校验能力, 宁拦勿放);PreToolUse 与 Stop 消费的文案同源(判定层 text 字段, 单一文案两通道). 外壳自带文案仅两处且都是 sh 独有信息:backup_gate 三态(校验结果)与判定层故障提示(分析器死活状态, 崩溃检测段) -- "文案生成在判定层"的例外, 理由见 4.3.

维护注意 (三提取函数同构, 维护时逐处核对): payload_field/extract_field/analysis_field 各自是其数据源 (payload/状态行/分析器输出) 的字段定义单一来源, 同构的是 jq/sed 双路径分派骨架; bash 间接层的失败模式比重复更隐蔽 (见事故 8), 骨架维持三份不归一. 加字段时三个函数各加一个 case 分支 (jq 路径与 sed 路径都要), 漏一处即该数据源缺字段; 改提取方式只改对应函数.

### 2.3 `bash-analyzer.mjs` 判定层导读(1526 行, 危险族轴心, 2026-10-21 当次)

组织结构一句话:**共享层集中全部可复用机制(TPL 文案表/FORMS 形态表/R 协议号/命中收集/树提取/参数工具/命令位定位/git 子命令提取/阈值/降级表区域), 15 个危险族各一章(按 region 协议数字 1-15 序)各集中该族判定(judge 加非分派 stage 加降级表指针), 主流程三阶段编排;文案生成在判定层(TPL), 外壳只执行 text.**

| 区 | 内容 |
|---|---|
| 头注 | 输出协议七字段与跨文件同步要求/数据流/共享层表清单/15 族口径/拦截级别语义 |
| 共享层 | TPL 17 模板(文案唯一出处)/R 协议号 1-15(含细分名)/hits 四桶与裁决序(桶内条目字段清单在 hit 注释)/FORMS 51 形态(命中元数据单点定义)/hit 与 finalDecision(桶内归并加展示优先级加 text 生成)/降级表区域(11 组表项 + fallbackDeny 构造)/树提取(argsOf/commandNameOf/redirsOf)/参数工具(textOf/wordTexts/数字提取双函数(extractNums/extractOptionNums)/isBelowThreshold 阈值 300 与 50)/git 子命令提取(gitSubcmdIdx/gitSubcmd/isGitLogCmd)/命令位定位(commandAt 名单法)/查询豁免(isHelpQuery/isCommandQuery)/删除族词表(DESTROY_CMDS/FIND_EXEC_ACTIONS, 族 6 判定与降级词表与对齐测试共用) |
| 15 个族章 | 每族统一格式:族注(防什么/级别理由/命中点/降级指针)+ 判定函数; dd 与 perl 与 git 双挂分派 |
| 分派表 | COMMAND_RULES(命令名到 judge 数组, 双挂形态按数组序执行)+ DEFAULT_JUDGES(未登记命令走 PRIV/REMOTE/SYSTEM/STORAGE/KILL/OVERWRITE 六族) |
| 主流程 | 解析(aborted 走降级分支置 degraded)-> 阶段一命令替换全局 -> 阶段二逐命令分派(空名动态 deny/查询豁免/执行器剥链) -> 阶段三跨命令六 stage -> hasError 补扫(置 degraded) -> finalDecision |
| 入口 | stdin 读入,analyze,stdout JSON |

读代码的三个入口:

1. **region 数字是跨进程协议**:外壳按"区域N"写拦截日志,值不可变;代码内用 R 常量名(DESTROY_TRUNCATE/GIT_PUSH/GIT_CLEAN 等细分名值同协议数字, 注释如实声明).
2. **命中收集语义**:hit(FORMS.形态, label 实参) 只写形态名, action/region/kind/priority/reason/模板全部取自 FORMS 表;finalDecision 桶序定裁决(refer_user>deny>backup_gate>discipline), 桶内按展示优先级归并--同 kind 同 label 重复合并, 多命中以 "; " 拼接, 协议字段取归并排序后的第一条.
3. **双路径设计**:正常路径(语法树判定)+ 降级路径(aborted 时 FALLBACK_TABLE 扫原始串, 宁拦勿放)+ hasError 补扫(畸形树判定后追加降级表扫描); degraded 在进入任一降级路径时即置位(裁决 A, allow 也带).降级与主表的语义对齐由强制降级用例(ANALYZER_MAX_NODES=1)逐表项锁定.

### 2.4 测试体系(2026-10-21 当次)

- **分区测试 `hook测试/`(现役主力验收)**:18 个文件按代码区一文件(mjs 十四区 + sh 四区含判定层故障处置, 当次实跑合计 426 条).纪律:每用例断言 returncode=0 且 stdout 可解析为含 action 的 JSON(防分析器崩溃 fail-open 假通过);危险与正当成对;降级用例逐 FALLBACK_TABLE 表项配形.跑法:`cd .kimi-code/hooks/hook测试 && for f in *测试.py; do python3 "$f"; done`.
- **行为对照**:改前基线逐条对照(83 条行为对照加 16 条降级对照, 覆盖四桶与降级全表项;对照脚本断言 returncode 与 JSON 可解析, 白名单登记有意变化).
- **真实链路四步**(签字环节):见 4.6 节, 改动 config.toml 或 hook 文件后不可省.
- **链路执行耗时(性能测试)**: 超时对官方是 fail-open 放行, 对本仓是防线失效 -- 执行耗时是安全指标. 改动判定层/外壳后实测单次链路耗时(mjs 单独/强制降级 ANALYZER_MAX_NODES=1/hasError 补扫/sh 端到端), 对照 config timeout 599 秒与官方 30 秒; 基线与测法见 AGENTS 定位与测试方法论节.

### 2.5 `tree-sitter-bash.mjs`(4306 行) -- 供应商文件

不改,不读内容(除非追查解析行为本身).身份核验:`sha256sum` 应对上 1.7 节的值;与官方同步状态的复核命令见第 8 节.

---

## 3. 怎么读代码(三条常用路径)

### 3.1 追一条命令的完整判定链

以 `git push origin main` 为例:

1. config.toml 的 PreToolUse 条目(matcher `^Bash$` 命中)→ 外壳启动.
2. 外壳 `payload_field command` 提取命令串 → `node bash-analyzer.mjs`.
3. mjs 主流程 `analyze`:解析成语法树 → 阶段二逐命令分派:commandNameOf 得 `git` → 查 COMMAND_RULES → `judgeGit` → gitSubcmd 识别子命令 `push` → 查 GIT_TABLE → push 行 refer_user,无 `--dry-run` 豁免 → `hit(FORMS.gitPush)`(形态携带 region/kind/reason/模板).
4. `finalDecision` 出 refer_user, 用形态携带的模板生成 text → 外壳裁决 case refer_user → record_veto 写状态文件(含 text)+ stderr 输出 text + intercept_exit 写拦截日志 + exit 2.
5. CLI 收到 exit 2 → 工具不执行,stderr(text 全文)作为阻断原因变工具错误结果进 AI 上下文(denyToolExecution 形态).
6. 模型想结束本轮时触发 Stop(当前未注册, 恢复注册后生效)→ 外壳读状态文件命中本会话记录 → exit 2 并输出记录中的 text → CLI 注入 user 消息.

### 3.2 追一族危险的全部判定

只看一族章.例:STORAGE 族(mjs 族 8 章) -- 族注写清防什么(mkfs/parted/fdisk/dd of=/dev/),级别理由(deny=毁备份的载体),命中点(judgeStorage 名单 + judgeDdStorage 的 dd 分支 + 降级表 FALLBACK_STORAGE),分派表挂法(`dd` 双挂 STORAGE+WRITE).一族三件套(judge/stage/fallback)在同一章内,不用全文跳.

### 3.3 追一个判定在降级路径的行为

降级表项集中在共享层降级表区域(FALLBACK_族名, 族章留指针);主流程经 FALLBACK_TABLE 拼接 -- 拼接序即表项检查顺序, 先命中者胜.判定降级行为时按单词级语义读(单词出现即拦, 不检查参数与语义, 与主表精细判定的差异是有意取舍).

### 3.4 追一个形态的全部元数据(FORMS 反查)

命中形态的元数据(action/region/kind/priority/reason/tpl/label 模板)单点定义在 FORMS 表 -- 查"某形态拦成什么、用哪段文案"直接 grep FORMS 表一处可得, 不必读判定函数.
桶内条目字段(region/label/reason/kind/priority/tpl)清单在 hit 函数注释;主流程 ctx 的八个字段清单在 analyze 构造处(dispatchInner 的内层 ctx 是裁剪形态, 无 cmdText/root/allCmds) -- 读 judge/stage 时先看这两处集中清单, 不逐函数拼凑.
组展开语义: 形态行 {...G_组, 字段:值} 继承组默认, 行内同名字段即覆盖 -- 改元数据时先看清继承与覆盖, 覆盖字段想清语义再写.

---

## 4. 怎么维护(改动规程)

> 总原则:**改判定层后必须跑全量测试;改 config.toml 或 hook 文件后必须走真实链路验证(4.6);写入只用 Edit/Write;注释只写当前状态(历史依据进 git log,不写进注释).**

### 4.1 加一条拦截规则

1. **定位族**:新形态属于哪个危险族 → 该族章内加判定(命令形态加 judge,非分派形态加 stage,降级形态加共享层降级表区域的 FALLBACK_族名表项).新危险族:region 编号追加不插入(协议稳定),新写族章.
2. **写判定**:命中调用 `hit(FORMS.形态名, label 实参)`;action/region/kind/priority/reason/模板在 FORMS 表对应形态行单点定义, 新形态先在 FORMS 登记再调用 -- label 是给 AI/用户看的完整句子(含正确做法提示),reason 是短分类;组展开({...G_组, 字段:值})中行内字段覆盖组默认值, reason/kind 与组不同时显式写并想清语义(grepMaxCount 的 reason 覆盖曾与 kind 打架, 2026-10-19 统一随组).
3. **写测试**:hook测试/ 对应区文件加用例(所在区无文件时按 序号-区域名-测试.py 新建) -- **危险与正当成对写**(每个拦截形态配放行反例);"用例全过"只证明已覆盖形态正确,不证明未覆盖形态正确 -- 发现漏拦/误拦先写反例实测再改.
4. **跑全量**:`cd .kimi-code/hooks/hook测试 && for f in *测试.py; do python3 "$f"; done` 全 PASS 才算完成.
5. **验证真实链路**:4.6 节四步.

### 4.2 改阈值/窗口/名单

- mjs 侧:`THRESHOLD_LINES`(300,head/tail)/ `THRESHOLD_GITLOG`(50,git log)在共享层 isBelowThreshold 上方单一来源;名单(EXEC_WRAPPERS/INTERPRETERS/FILTER_TOOLS/WRITE_CMDS/INLINE_OPT/GIT_TABLE/STORAGE_FORMAT/STORAGE_PARTITION/PRIV_VALUE_OPTS/WRAP_VALUE_OPTS/CHAIN_PRIV/SUFFIX_START/KILL_SIGS/SYS_SUB/DESTROY_CMDS/FIND_EXEC_ACTIONS)各有消费点注释 -- 改名单前先 grep 名单名确认全部消费点.
- sh 侧:`WINDOW_SEC`(300 备份窗口)/ `WINDOW_STATE_SEC`(7200 状态窗口)/ 路径常量在 sh:39-66.
- 阈值有边界用例(49/50,299/300),改后跑全量.

### 4.3 改拦截文案

- 文案主出处:mjs 的 TPL 模板表(共享层文件头).PreToolUse 与 Stop 两通道共用判定层 text 字段 -- 外壳只输出 text.
- 例外两处(都是 sh 独有信息, 判定层拿不到):备份校验三态文案在 sh 裁决 case(校验结果);判定层故障提示文案在 sh 崩溃检测段(分析器死活状态 -- 判定层已死无法生成文案). 故障提示文案的处置句只写"停止动作向用户反馈", 不写停用/绕过防线的操作步骤(2026-10-19 用户裁决: 文案读者是 AI, 写停用方法等于把绕过防线的步骤教给被约束方).
- 改文案 = 改 TPL 对应模板函数;降级警告段 = TPL.degradeWarn(degraded 时由 finalDecision 追加一次);例外两处改 sh 对应段.
- 形态与模板的绑定看 FORMS 表的 tpl 字段(查某形态用哪个文案, grep FORMS 表一处可得).

### 4.4 重构还是修补(先问四问,记录再动手)

1. 缺陷是单点还是系统性?2. 根因在规则层还是结构层?3. 修补是收敛还是发散?4. 有没有既有裁决/文档支持? -- 四问回答完先写进工作底稿(tmp/ai-sessions/)再动手;系统性+结构层+发散+有依据才重构.历史教训:补丁堆到极限才重构(8/15 一天 12 笔提交实证发散修补的代价).

### 4.5 改动时的硬纪律

- **fail-open 面必须显式登记**:任何"分析器出错/输出空"的路径都是放行 -- 改动引入新异常面时在头注已知漏洞面登记.
- **语法检查(改动 .sh/.mjs 后必做, 不等测试)**:shell 脚本跑 `bash -n`, 判定层/提示层 mjs 跑 `node --check` -- 纯语法校验秒级完成, 编辑落盘后立即执行;语法错误的 sh 在真实链路里以退出码 2 被官方当主动阻断(表现是 bash 语法错误文案), 不是 fail-open, 勿把两者混淆.
- **链路耗时检查(改动判定层/外壳后必做, 时间检查设计)**:实测单次链路执行耗时, 每形态 3 次取值域, subprocess 全程墙钟口径 -- 形态组:mjs 单独 / 强制降级(ANALYZER_MAX_NODES=1)/ hasError 补扫 / sh 端到端放行与拦截;对照线为基线(AGENTS 定位与测试方法论节)与 config timeout 599 秒. 耗时异常升高即环境故障信号(超时 = fail-open 放行 = 防线失效), 按 fail-open 面排查.
- **零行为变更的验证标准**:重构类改动以"全量测试 PASS + 探针组输出逐字一致"为裁判,不以肉眼为裁判.
- **行为对照类验证必须校验提取完整性**(截断的用例静默计入"一致"会让对照结论失真 -- 8/15 实证).
- **region 数字不改**:协议值变即断拦截日志与文档历史口径;需要更细粒度时用细分名(值不变).

### 4.6 改动后的真实链路验证(签字环节,不可省略)

模拟测试只验证脚本逻辑,不验证 kimi-code 真实运行环境.改动 config.toml 或 hook 文件后必须在真实会话验证:

1. `kimi doctor config` -- schema 校验通过;
2. 执行一条应被拦的命令(如 `git log --oneline -3`) -- 确认被拦;
3. 执行一条应放行的命令(如 `git status`) -- 确认放行;
4. 查 `logs/hook-拦截日志-请勿删除.md` 新增第 2 步的记录.

缺一步都算未验证 -- "已生效"必须实测,不采信声明.

新增 hook 文件时的附加验证:以 config 的 command 形态(完整路径直接执行)跑通一次 -- 模拟测试用 bash 前缀调用不依赖执行权限, 覆盖不到"无 x 权限时 fail-open 静默失效"(2026-10-19 实测教训, 见 1.4).

### 4.7 修补方法论(补丁质量的三个判据)

改一条规则(不加新规则)时同样有三层质量判据,全部来自真实事故:

1. **匹配源选择**(事故 1/10):正则写对了不等于匹配源对 -- 先回答"在哪个文本上匹配"(原始命令串/剥引号后/语法树节点/参数级 word),引号内字样,参数值字样不进判定.现役标准:判定一律在语法树节点上做(wordTexts/args text),拼接全文子串匹配只许存在于降级表(无语法树可用的场景).
2. **行为对照与提取完整性**(事故 9/10):改动前后喂同一批输入对比输出 -- 对照的提取逻辑必须可校验(JSON 合法性/截断检查),截断的用例会静默计入"一致"让对照结论失真;对照覆盖不到测试没有的形态,验证链末端要回到语义分类主动找反例.
3. **等价性推演**(事故 9):"用例全过"证明不了语义等价(测试套件是旧版时代的,新代码路径无专项用例) -- 逐语义点对照旧版推演,发现差异当场补用例防回归.

修补 vs 重构的四问在 4.4 节;修补执行时的顺序:先写反例实测(确认缺陷真实存在)→ 改 → 跑全量 → 真实链路验证.

---

## 5. 已知边界与失败模式(诚实声明,不伪装完美)

### 5.1 当前已知边界(当次有效)

- **fail-open 面(2026-10-19 崩溃提示机制实施后重写)**: 分层表述 -- 1) 分析器故障(空输出: node 异常退出/node 不存在)已不再静默放行: 外壳崩溃检测捕获(sh 调分析器与崩溃检测段), crash_record 留痕故障日志, HOOK_CRASH_MODE 两态处置 -- block(默认)输出故障提示文案 exit 2(当下可见, 命令不执行)/ pass 放行留痕由 crash-notice.sh 延迟提示. 2) 仍 fail-open 无痕的面: sh 层崩溃(退出码非 0 非 2)整脚本死亡, 崩溃检测/留痕/提示全部失效(2026-10-19 实测: exit 1 注入时 mv -f 真执行且无任何痕, 自救覆盖不了 -- 死者不能自救, 发现途径仅剩拦截日志长期无新增的弱信号); hook 整体超时(config 599 秒)被 CLI 杀进程同样无痕; 非 JSON 垃圾输出(输出不可解析)已纳入故障处置(sh analysis_field 后 act 提取空分支, 与空输出同走 fault_handle 留痕加两态, 2026-10-19 实施). 3) sh 语法错(退出码 2)反为阻断(官方按主动阻断处理, 命令不执行, 显示 bash 语法错误). hook 自身 bug 就是安全漏洞 -- 可靠性优先于拦截面.
- **故障提示的显示形态分客户端(2026-10-19 实测)**: crash-notice.sh 的提示经 UserPromptSubmit 进上下文, 两处同源显示 -- hookParts 的 `<hook_result>` 原文标签(消息流)与 HookResult 事件条目. TUI 两处都显示(事件条目格式化为 `● UserPromptSubmit hook` 加正文, session-event-handler.ts:605-628); web(vis/web MessageBubble.tsx)无 hook_result 标签解析也不消费 hook.result 事件, 只显示原文标签(内容可读, 外观为内部包装). web 端独立条目渲染需改官方代码(只读), 方向不可行.
- **解析降级面 (单次性)**: aborted 时降级表只扫登记过的形态 (11 组表项), 未登记形态 (如证据截断类) 降级时不拦 -- 已知面; 正常 AI 命令触发降级的概率极低 (官方实测离预算约 4 个数量级). 单次性: 每条命令独立解析独立降级, 不需重启, 下一条命令即恢复. 两层降级的恢复方式不同, 文档与文案分开写, 不混为一谈.
- **多级包装降级不覆盖**:FALLBACK_PIPE_EXEC 只认直接管道解释器与经单级执行器两形态(注释如实登记).
- **rsync 判定面(当前完整状态)**:触发集合 = --delete 前缀族 + --del 别名 + --remove-source-files(发送端删源);豁免 = --dry-run/-n;`--force`/`--max-delete` 是删除族修饰(无独立删除动作)不在触发集合;主表逐参数判定,降级表谓词词边界化 -- 路径等参数值含选项字样不参与判定(拼接子串匹配已于 8/21 全部消除:git 族 48575793cc,kill/rsync 族同日).
- **形态枚举不完**:`curl -XHEAD` 等罕见粘连,`sh -crm` 无引号粘连(与文件名形态无法区分)等 -- 登记不覆盖.
- **permission 备用层失效**:v2 引擎下 `[[permission.rules]]` 不生效(1.6 节) -- 复杂命令的备用层只剩用户在场.
- **Stop 状态文件**:已结束会话的未消费记录在 hooklogs 目录残留至 Stop 窗口外静默清理(零消费风险);undo 不改变 session_id -- 已回滚操作的拦截记录仍匹配当前会话(Stop 消费段注释如实声明).
- **sed 降级路径提取边界**:无 jq 环境下 sed 不校验 JSON 合法性,cmd 含双引号时提取截断(extract_field 注释登记).
- **2026-10-19 内层 sudo 提权裁决(已实施)**:第一性原理 -- refer_user 判据是授权(谁有权执行), sudo 恒触发授权轴;风险事实并存时逐事实命中,归并取桶序(跨桶取首桶);sudo/doas 是包装+授权越界, 与纯包装(env/nice)不同类. 裁决:补命中 -- find/xargs 命令位链上的 sudo/doas hit privilege, find -exec sudo rm 归 refer_user 与顶层同档(一致性原则);非包装命令参数内的 sudo 不误伤. 实测 387 条测试全过.
- **2026-10-19 bug 评估裁决执行记录**:1) perl -pie 归 WRITE 档(SUFFIX_START 后缀语义); 2) 裸 >> 与 : >> 不判清空(isClearRedirect 只认 > 系); 3) merge --abort/bisect reset/rebase --abort 统一 backup_gate 不设豁免(用户裁决:只要移动 HEAD/工作区都去备份, rebase --abort 豁免已去除); 4) parted print 查询豁免; 5) find -name 文件名参数误拦消除(judgeParamInterpreter 删除, 并入 dispatchInner); 6) command --version 查询豁免; 7) cut -f 拦截(裁决反转既有放行断言, 测试已更新); 8) find/xargs 内层全族判定(dispatchInner, 与顶层同判据). 上述 8 项已实施并 383 条测试全过.

### 5.2 失败模式记录(历史事故完整记录,每条都是真实事故;素材源:0814 变更历史第四节与 0815 维护指南第十节,本节为当次复核后的完整固化)

> 读法:每起事故按"现象 → 根因 → 修复 → 教训"叙述.这些事故的修复产物就是现役代码里的对应机制 -- 读代码遇到"为什么这么写"时回这里查.

**事故 1:git add 误拦(2026-08-14,匹配源不统一)**
现象:`git add .kimi-code/hooks/... && git commit -m "tmp: 补漏(pkexec,systemctl reboot,kill -SIGKILL)"` 被提权规则拦截 -- commit message 引号内的字样被当真实命令.附带发现更严重的漏洞:dry-run 全局例外用原始命令串匹配 -- 命令串任何位置含 `--dry-run` 字样即短路放行(`git push origin main && echo "--dry-run"` 可绕过拦截).
根因:规则匹配源是原始 `$cmd`(含引号内容),不区分"命令执行"与"字样出现".
修复:全部规则统一用剥引号后的匹配源;dry-run 例外同理.现行版已由语法树根除这一类(引号内容是 string 节点不是 word).
教训:拦截器自身也是命令,匹配逻辑缺陷会先伤到自己;缺陷暴露依赖触发面,未暴露不等于不存在.

**事故 2:permission 规则未加载导致回收站被清空(2026-08-15,生产级事故)**
现象:实测 `gio trash --empty` 真实执行,回收站被清空(含用户文件,不可考).22 条 deny 规则全部未加载;此前 rm/mv 被拦是 hook 层的功劳,permission 层失效被掩盖 12 小时以上.
根因链:permission 规则唯一有效写法是官方文档的 `[[permission.rules]]` + `decision` 字段;配置写的是 `[[permission.deny]]` -- 依据源码推断写法而未查官方文档.
教训(审计方法核心):① 证据分层 -- 配置格式的权威来源是官方文档(契约层),不是源码(实现层),文档定格式,源码证机制,实测证行为;② 双层防线必须分别验证,只测"命令被拦"不够;③ 探针命令设计必须评估失败代价(清空命令做探针=拦截失效即数据丢失);④ "已生效"声明必须实测.

**事故 3:timeout=6000 导致 hook 完全失效(2026-08-15)**
现象:config.toml 写 `timeout = 6000`,超过官方上限 600 → 整个 hooks 段校验失败被丢弃 → hook 完全失效.**258 个模拟用例全绿也发现不了** -- 模拟测试只验证脚本逻辑,不验证 config 加载层.
修复:timeout 改回上限内(当前 599);真实链路验证四步法由此诞生(4.6 节).
教训:config 层错误只有真实链路验证能抓;改动 config/hook 后缺一步验证都算未验证.

**事故 4:管道误拦与解释器名单缺口(2026-08-15,测试方法论缺陷)**
现象:管道远程执行规则无条件拦"管道+解释器" -- 本地数据处理(`cat file | python3`)被误拦;同时解释器名单缺 node/perl/ruby,`curl|node` 放行=远程代码执行漏洞.
根因:测试用例只按设计意图写(危险形态拦了就算过),没有按用户实际需求反推误拦面.
修复:管道分段解析(仅前段 curl/wget+后段解释器才拦),名单扩展.
教训:测试不能只按设计意图写 -- "正当形态被拦"与"危险形态放行"同等重要;遇到误拦修 hook 本身,不换合规路径绕过去;一致性原则:python3 script.py 放行则 cat|python3 必须放行.

**事故 5:系统性重审(2026-08-15,重大错报后重启审计计划)**
现象:管道误拦不是孤立缺陷 -- 同类问题遍布全部五层(当次实测 30 项,修复前 15 项 FAIL).
根因(系统性):所有误拦同根 -- 子串匹配不区分"命令执行"与"字样出现"(`grep -rn reboot .` 的 reboot 是搜索词不是命令,却当系统重启拦).
修复:段首命令名分派重构(分段,段首词判定,段内检查),13 项误拦+漏拦全修复.
教训:发现重大错报→重启审计计划,不逐条修补;此前"审计通过"结论降级为待重验;误拦面必须由用户实际需求反推.

**事故 6:无空格形态漏拦(2026-08-15,11 漏拦+2 误拦)**
现象:重读代码发现可疑形态并当次实测 -- 裸重定向无空格(`>file`),写入工具无空格重定向(`cat>file`),管道绝对路径解释器(`curl x | /bin/bash`),绝对路径系统命令(`/sbin/reboot`),执行器带参(`nice -n 10 rm`),选项粘连(`mv -nf`,`crontab -ir`,`curl -XPOST`)全部漏拦;`head --lines=300` 误拦.
修复:13 处全修(执行器名单扩充,绝对路径模式,组合选项正则,无空格形态入口),测试 258→298 用例.
教训:形态枚举无穷,折中不可消除,结构吸收它 -- 每次发现补一条是近似解析的必然,关键是把形态族写进测试(危险+正当成对).缺陷记录:bash case 模式中裸 `>` 必须用引号(`'>'`),否则被当重定向记号报语法错误.

**事故 7:28 种控制结构/分组/分隔符形态系统性漏拦(2026-08-15,架构级,催生词法扫描器版)**
现象:段首命令名分派只检查每段第一个词 -- 危险命令藏在非段首语法位置时不被任何规则检查:`for ... do rm -rf x; done`,`if ... then`,`{ rm; }`,`( rm )`,`echo a & rm`,换行分隔,反引号/进程替换,函数定义,case 分支,赋值前缀(`x=1 rm -rf /tmp/y`) -- 28 种形态实测全部放行.
修复:词法扫描器替代段首分派(逐字符状态机识别全部命令位置);测试 344 用例,行为对照 316 一致+28 全部"旧漏新拦"+0 误拦引入.**现行版已由 tree-sitter 语法树全遍历根除这一层**(descendantsOfType 遍历全部 command 节点,测试集"语法位置覆盖组"回归锁定 9 条).
教训:测试证据适当性缺陷是系统性风险 -- "用例全过"只证明"测试覆盖的形态正确";形态枚举无穷,从"命令位置集合"这一层修复才能终结逐形态打补丁;反例优先 -- 发现问题先写反例命令实测.

**事故 8:彻底重写暴露的 case 变量展开缺陷(2026-08-15)**
现象:常量集中后 14 个用例失败 -- `case "$word" in $EXEC_WRAPPERS)` 中名单变量的 `|` 是字面量(case 模式不做二次展开),名单整体失效.
修复:名单类判断改用 grep 正则消费(正则中 `|` 是交替符).
教训:常量集中是对的,但 bash case 模式与正则对 `|` 的处理完全不同 -- 名单类常量必须按定义形式选消费方式;这个缺陷只有重写+全量测试才暴露(旧版字面名单没有这个问题) -- 重写暴露的结构性问题是修补式演化永远发现不了的.(现役 mjs 版为正则/数组,无此缺陷;同类"消费方式与定义形式不匹配"的警惕保留.)

**事故 9:重写语义等价失真两连(2026-08-15,extract_last_num 漏拦 + tail -f 阈值不一致)**
现象一:`extract_last_num` 只返回第一个匹配数字 -- `git log --max-count=60 -5`(60 与 -5 并存)旧版拦新版漏.修复:改 extract_all_nums 遍历比较,新增 3 用例.
现象二:`tail -f -n 300` 被拦(数字不参与阈值比较)而 `tail -n 300` 放行 -- 同一数字语义两种形态两个结论.修复:tail -f 数字参与阈值比较,新增 2 用例.
教训:重写语义等价不能靠"用例全过"证明 -- 测试套件是旧版时代的,重写新增代码路径无专项用例;等价性必须逐语义点对照旧版推演;一致性原则(同语义不能两种形态两个结论)是审计探针.现役对应物:extractNums 双路径提取全部数字(mjs 共享层).

**事故 10:多行 commit message 误拦与 heredoc 漏拦连环(2026-08-15,修补轮)**
现象:多行 commit message(引号内真实换行含 sh -c 字样)被误拦 -- 剥引号的 sed 按行处理,跨行引号剥不净.改匹配源修误拦后,自我审计反例发现:`sh << EOF` 的 heredoc 内容被扫描器跳过 -- 内容作为 sh 脚本执行却漏拦(第一版修补引入的回归).
根因:匹配源选择错误(规则意图对,匹配源错)+ "改一条规则"的副作用面没推演.
修复:参数位置规则改段内匹配 + 扫描器新增 heredoc 关联标志 + 新增"解释器从 heredoc 读取脚本"规则;顺带补齐旧版既有漏拦 4 形态(bash -s/python3 -/绝对路径/env 包装的 heredoc).
教训:① "正则写对了"不等于"匹配源对";② 改一条规则也要先写反例实测再改;③ 测试用例必须同时覆盖应拦与应放两侧;④ "行为对照 0 漏拦"只对测试覆盖的形态成立 -- 验证链末端要回到语义分类(heredoc 消费者是解释器还是数据工具)主动找反例.同轮对照脚本自身缺陷:提取正则在转义用例处截断→jq 解析失败→fail-open→**静默计入"一致"掩盖真实行为** -- 行为对照的提取完整性必须校验,截断=静默漏检.

**事故 11:解释器名单三处不一致(2026-08-15,自我审计)**
现象:"解释器"概念在 hook 中 4 处定义,3 处不一致 -- 实测 `curl | zsh/dash/php` 全部漏拦(既有漏拦非本轮引入).
修复:名单扩展并全部复用同一变量,消除字面量重复.
教训:一致性原则找"同语义不同名单";名单扩展复用变量不复制字面量(复制必漂移);"既有漏拦"与"本轮引入"要区分并如实分类报告.现役对应物:INTERPRETERS/EXEC_WRAPPERS 单一来源+消费点注释(mjs 共享层).

**事故 12:判断复杂性失控(2026-08-21,族轴心重构的起因)**
现象:判定按语法形态散在多个函数 -- judgeAux 一个函数混装六个危险族,judgeDelete/judgeWrite 各混装三族;一族危险的全部判定位置无法枚举,读者只能通读全文拼图.
修复:危险族轴心重组(14 族各一章,族内集中 judge+stage+降级表项),零行为变更经 461 用例+探针逐字一致验证.
教训:每次补丁在形态位置加判定而不归并,是补丁堆叠的结构性成因;重构的正当理由来自"结构无法满足要求"(一族一处可枚举),不是"发现 bug 就重构".

### 5.3 历史修补轮的方法论实例(0815 维护指南第十节固化)

**命令替换转义精确化(P1)**:`git commit -m "消息含 $( 字样"` 被命令替换规则误拦.根因两层:原始串匹配不区分转义(`\$(` 是字面量);扫描器把 `\$(` 当替换穿透.修复:正则改"前导反斜杠偶数个才命中"+扫描器加转义判断;第一版只改正则被测试抓回(转义字面量放行用例 FAIL) -- 修复必须到根因层.执行中再修正:正则初版末尾多余空格会漏拦.**现行状态**:tree-sitter 版由语法树天然区分(单引号 raw_string,注释 comment 天然不含 command_substitution 节点,零误拦).

**git commit --amend 放行(P2)**:从 backup 清单移除 -- 用户确认"确实会用";amend 可逆(reflog 可恢复);备份成本收益倒挂(6GB 级仓库备份 vs amend 低风险);pull-only 无 push 分叉风险.

**验证脚本自身缺陷(当次发现)**:真实链路验证脚本用 printf 拼 JSON 时引号未转义→JSON 非法→fail-open 放行→误报 3 条漏拦;改用 `jq -nc` 构造合法 JSON 后 9/9 全对.教训:真实链路验证的测试构造必须可校验(JSON 合法性),否则 fail-open 会静默掩盖行为.

---

## 6. 设计决策,用户裁决链与 hook 目的

> 本节回答"为什么这么设计" -- 裁决链是用户裁决的语义记录(后续不得违反);设计决策是结构选择的理由;hook 目的回答"为什么连截断/筛选都要拦".素材源:0814 手册第三节,0815 手册第八/九节,经当次复核固化;后续裁决(8/19-8/21)以 git log 与现行代码为准.

### 6.1 拦截级别的语义与演化

现行四动作(2026-10-18 起用新名, mjs 文件头协议注释;旧名 ask/dead/backup/soft 已废弃):**refer_user=交还用户**(AI 会话无权执行);**deny=备份也解除不了**(彻底不可逆);**backup_gate=备份能解除**(外壳做 300 秒新鲜备份校验后放行);**discipline=证据纪律**(截断/筛选/写入强制).

分层依据的定稿语义(8/14 用户定稿):按**可逆性与授权边界**分层,不按命令类型.两个维度的正交关系(8/21 推导定型):**refer_user/deny 的区分是"谁有权执行",deny/backup_gate 的区分才是"备份能否解除"** -- git push 是 refer_user 不是 deny:发布远端不可逆,远端不受本机备份控制(备份解除不了),但语义是"交还用户"(仓库与上游单向 pull-only,发布由用户决定;用户原意:仓库被当作数据库实体,整库历史发布到远端不可逆且远端不可控,与 curl 单文件外发不同级不同族).

用户修正实例(8/14 当日两次):gc/prune/reflog 从拦死层移备份层(备份 tar 含 .git 可恢复);rm 递归从备份层升拦死层(批量删除误操作成本最高,防手滑).

sudo 与拦死层的区别(设计理由):sudo 是**权限问题**(操作本身可能无害,AI 无密码) -- 处理为交还用户;重启/格式化/rm 是**行为问题**(操作本身就是破坏) -- 处理为彻底拦死.

### 6.2 用户裁决链(语义记录,后续不得违反)

| 裁决 | 语义 |
|---|---|
| rm 全形态拦死 | 直接删除不可逆,不区分位置;删文件请用 gio trash 丢回收站 |
| unlink 拦死 | 与 rm 单文件同语义(POSIX unlink=删除单个文件) |
| truncate 备份后放行 | 清空内容非删除文件,有正当用途(清空日志),无 gio trash 替代;降级路径拦死(无校验能力) |
| mv 不带 -n 拦(backup_gate) | 实测默认 mv 即覆盖(含纯重命名), 静态判定看不到目标是否存在;mv -n/--no-clobber 无损替代直接放行(2026-10-18 现役口径, 取代本表旧记录"只拦强制覆盖") |
| crontab -r 拦死 | 删全部定时任务(含 6 小时自动备份任务) -- crontab 配置不在仓库备份范围内,备份解除不了;无商量空间 |
| sudo/su/pkexec 拦截语义 | 提示 AI 停下来向用户说明(AI 会话没密码提不了权),不是防提权 |
| ssh/scp 拦截语义 | AI 无远程凭据,提示停下交用户 |
| git push 交还用户 | 仓库与上游单向 pull-only 关系;仓库实体边界保护 |
| git clean 拦死 | 未跟踪文件不在 git 历史,删了备份才能救;AI 会话无正当 clean 场景 |
| python 写文件放行 | 8/14 用户决定(python3 script.py 放行 → cat\|python3 放行,一致性) |
| heredoc 无重定向放行 | heredoc 本身不是写入,只有带 > 才写文件 |
| head/tail 阈值 300 | 用户按经验直接确定(仓库垃圾多,300 覆盖 60% 以上用途);返回教"全量输出",300 是防误伤线 |
| git log 阈值 50 | 与 head 阈值统一(用户定"直接 50");50 本数放行(8/16 边界本意,8/17 c7893ddda3 修复误拦) |
| awk 物理全禁 | 8/10 用户指令(head/tail 被拦后 AI 用 awk 实现同款截断,禁止名单列不完暂时全禁);sed -n 同理 |
| 拦截日志 | 8/15 用户问"实际被拦过几回" -- hook 无状态无记录,日志机制自建(logs/hook-拦截日志-请勿删除.md) |
| 纪律执行器移出 hook | skill 校验等纪律检查不是危险拦截器,职责错位(目的导向重构) |
| curl/wget 外发不拦截 | 8/21 用户裁决:搜索/查询是高频正当需求,拦截确认成本高于风险收益;本环境为虚拟机无高价值个人数据,现实世界危险不在 hook 深化防护.边界:curl\|sh 管道执行远程代码仍拦死(PIPE_EXEC 族) |
| git 判定参数级 | 8/21 裁决:--dry-run 是正当演练形态,修准匹配(参数级精确/前缀)而非放弃豁免 -- 拼接子串的假豁免/假触发消除 |
| 降级路径 backup 类统一拦死 | 8/21 裁决:降级无备份校验能力,宁拦勿放;truncate 降级 dead 方向推广到全部 backup 类 |
| hasError 降级树补扫 | 8/21 裁决:畸形输入(未闭合引号等)在 AI 会话实测常见(用户观察纠正"罕见"判断),正常判定后追加降级表扫描 |
| backup 路径归属盲区登记不动 | 8/21 裁决:与 rm 一律拦截不做路径区分同一原则 -- 不增加复杂性;仓外路径走 backup 通道的盲区登记为已知缺口 |
| 重构只在结构失效时 | 用户原则:"我要求不合理就重构" -- 需求与结构不匹配时才重构;需求合理但实现有缺陷时修补;补丁堆到极限才重构 |
| rsync 删除族覆盖 | 8/21 裁决:--del(--delete-during 别名)与 --remove-source-files 纳入拦截面(backup 级);--force/--max-delete 为修饰族不单独拦;改动一次性修好,不叠补丁 |
| 四档改名 | 2026-10-18:refer_user/deny/backup_gate/discipline 取代 ask/dead/backup/soft, 与官方权限词解耦 |
| degraded 置位语义 | 2026-10-18 裁决 A:进入降级路径(aborted 分支或 hasError 补扫)即置位, 不以表项命中为条件 |
| 命中形态表重组 | 2026-10-18:hit(FORMS.形态, label) 两参, 元数据 FORMS 单点;文案序号出代码, TPL 语义名单点 |
| git log 条数判定归 EVIDENCE 族 | 2026-10-18 方案二:git 子命令提取下沉共享层, 判定移 judgeEvidence 的 git 分支, 提取与判定分离 |
| git log 管道 grep -m 同阈值 | 2026-10-18 方案二:与 head/tail 同上下文同取值(gitlogSeen 参与分档), 消同函数两取值不一致 |
| wipefs 词级直拦 | 2026-10-18:存储签名擦除入主表加降级表, 查询形态同拦(不解析参数, 与词级直拦同一取舍) |
| apt 拦截定位 | 2026-10-18:单独给 AI 提示的独立设计, 与权限无关;apt-get 不纳入 |
| head/tail 查询词豁免 | 2026-10-18:--help/--version 是工具查询不构成截断, 放行 |
| 参数位置解释器全词扫 | 2026-10-18:解释器词之后全扫 isShellCFlag, 与主流程 judgeCodeExec 同语义(隔一个选项不豁免) |
| sh 裁决 case 合并 | 2026-10-19: refer_user/deny/discipline 三档同骨架合并一枝(零行为变更, 日志 act 取真实值), 三分支逐字重复按可维护性简化, 注释与本手册同步 |
| 拦截面遗留项放弃处理 | 2026-10-19: 名单补齐(telinit/kexec 等), grep -c/-l/-o 扩拦, dd 豁免面对齐官方, .exe 归一四项经用户裁决放弃处理, 拦截面维持现状 |
| grepMaxCount reason 统一 | 2026-10-19: reason 归证据截断(原组内覆盖证据筛选与 kind=truncate 打架), 随 G_TRUNC 组继承, 01/04 区断言同步 |
| 日志会话短标识 | 2026-10-19: 留痕会话字段取去 session_ 前缀的 UUID 头 8 位(原取前 8 位恒得字面量 session_ 无定位价值, 实测 f3f9a67c 形态) |
| 证据口径声明承接 | 2026-10-19: grep -c/-l/-o 全量摘要口径与截断样本声明写入仓库层 AGENTS.md 4.3 节(纪律层承接, hook 不拦此类) |
| 测试时间语义澄清 | 2026-10-19: 测试时间指链路单次执行耗时(性能测试性质, 防超时 fail-open 失防线), 非测试套件运行时间; 两者分别登记, 链路耗时基线进 AGENTS 方法论节 |
| 崩溃提示机制两态 | 2026-10-19: 判定层故障(空输出)按 HOOK_CRASH_MODE 处置 -- block(默认, 故障即拦截, 当下可见)/pass(放行留痕, 延迟提示); 默认值用户确认 block, 环境变量只作测试切换口生产不设 |
| 故障文案不写停用步骤 | 2026-10-19: 崩溃提示文案处置句只含"停止动作向用户反馈, 后续处理由用户决定", 不写注释 config/重启等停用方法 -- 文案读者是 AI, 写停用方法等于把绕过防线的步骤教给被约束方 |
| 故障延迟提示通道 | 2026-10-19: crash-notice.sh(UserPromptSubmit)消费故障日志, 用户下次发消息时提示; 显示形态 TUI 独立条目/web 原文标签(客户端差异见 5.1), web 端格式化方向不可行(官方代码只读); sh 层崩溃(非 0 非 2 退出)无痕放行为自救边界, 登记不设防 |
| find 执行类动作含 -ok/-okdir | 2026-10-21: 与 -exec 同语义(对每个结果执行内层命令), 内层删除同拦; label 参数化为实际内层命令 |
| 查询豁免统一 | 2026-10-21: --help/--version 无副作用, rm/unlink/truncate/find/xargs 与 head/tail 同口径豁免(isHelpQuery 单一来源) |
| xargs 无命令位默认命令 | 2026-10-21: xargs 无命令词时默认执行 echo(无危险)放行, 与动态命令位驳回区分; find 的动作后无命令词仍是驳回(命令不可知) |
| 降级删除族单词覆盖对齐 | 2026-10-21: FALLBACK_DESTROY_RM 扩 unlink, 新增 FALLBACK_DESTROY_FIND_DELETE(-delete); 02 区对齐清单机械核对主表形态与降级覆盖 |

### 6.3 hook 目的的认识论(为什么连截断/筛选都要拦)

本仓库 Wi-Fi 栈(mt_hwifi/mcu/)是 MTK 闭源驱动的**静默失败系统**(MCU 手册证据链,docs/03 已固化):假成功(命令未发出但返回 0),错误吞没(内部错误统一转 -EPERM,事件分派失败无感知),死回调(挂接存在但从未被调用),日志与实现不符(写 1024 实际分配 2048).**在这个系统上,"看起来正常"的输出都不可信 -- 完整原始数据+交叉验证是唯一可靠的基础.**

由此 hook 的拦截是三层反预设机制:

1. **机器安全**(破坏性拦截) -- 反"操作可以随便做"的预设;
2. **结论可验证**(截断/筛选/组合拦截,discipline) -- 反"我知道什么重要"的预设:多级过滤基于"我知道什么重要"的假设,而系统不告诉你什么重要(重要性被静默失效抹平) -- **组合筛选(一次筛多个)= 预设的多重叠加 = 证据破坏最大化 = 用户强调最该屏蔽的形态**;
3. **hook 自身治理**(名单单一来源/匹配源原则/测试矩阵/行为对照/每轮验证) -- 反"规则够了"的预设.

拦截优先级排序(8/21 用户定的权威排序):最核心防 AI 走近路导致返工(截断/筛选/写入强制等证据纪律面);其次拦截高危(删除文件,无备份 git 操作,日常看似不高危但实际高危的);重启/关机类最危险但日常极少用,属长尾风险预防;curl 类按效率权衡放松.

### 6.4 组织结构的演化逻辑(为什么会变成族轴心)

hook 的组织轴心历经四代,每代更换的触发都是旧轴心的结构性失效:

1. **枚举期**(6/21 出生版-8/14):规则按发现顺序堆叠 -- 补丁堆.
2. **五层架构**(8/14 定稿):按可逆性与授权边界分五层 -- 解决"级别凭什么"的问题.
3. **区域化**(8/15):区域=命令族平行容器(编号仅组织用途,不区分重要性 -- 重要性是主观判断会漂移,可逆性是客观标准);新增命令族=追加新区域不插入;裁决动作分层与区域顺序解耦.解决"规则在哪"的问题.
4. **危险族轴心**(8/21,现行):15 危险族各一章(8/21 定稿时 14 族, 2026-10-18 补 APT 族成 15),族内集中命令形态与非分派判定(降级表项集中共享层, 族章留指针) -- 解决"一族危险的全部判定无法枚举"的问题(judgeAux 六族混装,judgeDelete/judgeWrite 三族混装的结构失效).

辅助决策(同期):git 子命令提取(git -C 形态曾致 12 条规则整体失效);全局执行无仓库门控(cwd 是 bootstrap cwd 不可靠,8/7 事故);dry-run/abort 全局例外删除改分支级(全局例外曾致 rm -rf x --dry-run 绕过漏洞).

---

## 7. 变更历史脉络

> 本节回答"以前发生过什么" -- 演化主线+主表.主表为 8/15 时点冻结的 26 笔(此前全部历史);此后的历史以 git log 为准(8/16 tree-sitter 迁移,8/19-8/20 收敛,8/21 替换现役与族轴心重构).素材源:0814 手册第二节(当次读);表中"工作区未提交"等状态描述是 8/15 时点快照,非当前状态.

### 7.1 演化主线(行数与结构口径)

行数主线:79(出生版)→ 260 → 299 → 572 → 647(彻底重写)→ 1023(词法扫描器)→ 1054 → 951(孤儿版)→ 931(精简重构)→ 307+737(sh+mjs 分离,tree-sitter 迁移)→ 351/353+753/785(收敛轮)→ 356+952+892(族轴心,8/21 日间)→ 356+972+908(族轴心+kill/rsync 参数级与删除族补齐,2026-08-21 当次实测) -> 420+1429+937(2026-10-19 注释整治后) -> 424+1486+937(2026-10-19 外壳文案与注释同步后). -> 416+1486+937(2026-10-19 case 合并与文案半角化后, 当次 wc) -> 420+1497+937(2026-10-19 会话短标识与集中清单后, 当次 wc). -> 446+1497+937 加 crash-notice.sh 56(2026-10-19 崩溃提示机制后, 当次 wc). -> 454+1497+937 加 56(2026-10-19 非 JSON 纳入故障处置加 fault_handle 统一后, 当次 wc). -> 458+1526 加 56(2026-10-21 删除族覆盖缺口修复与注释治理后, sh 与 mjs 当次 wc).

结构主线:规则组织从"枚举"→"分类"→"可逆性分层"→"区域容器"→"常量集中"→"命令位置提取(词法扫描器)"→"语法树(官方解析器)"→"危险族轴心".

### 7.2 变更历史主表(8/15 时点冻结,26 笔/阶段)

| # | 提交 | 时间 | 核心改动 |
|---|---|---|---|
| 1 | d9cdaf960a | 06-21 | 79 行出生版:6 类 git 高危+rm -rf;备份=tag mtime 5 分钟窗口 |
| 2 | 0f5b635215 | 06-21 | 仓库标识改 0621V2;rm -rf 放宽任意位置;补 git rebase/push -f |
| 3 | cb521bf24b | 06-22 | 术语统一("高危"→"破坏性") |
| 4 | a3f69e38e3 | 06-22 | 注释措辞统一 |
| 5 | 12dde87315 | 06-25 | 路径迁移(旧机器→现机器) |
| 6 | 02fa4ed7d7 | 08-03 | 备份机制换代:废弃 tag 快照,换外置盘 tar(挂载校验+5 分钟窗口);"拒绝级别:必须,不区分指令来源" |
| 7 | 2505696853 | 08-07 | 现代版骨架:三类拦截体系(AI 代笔用户提交) |
| 8 | 0fc17e24de | 08-10 | awk 物理全禁;夹带 git log 阈值 50 等未入库修改 |
| 9 | cfb050515d | 08-14 | 结构整理+STRIPPED 统一匹配源(git add 事故根因修复);python 写文件放行 |
| 10 | 3dd13c5e53 | 08-14 | 五层架构定稿(可逆性与授权边界分层) |
| 11 | 0ec754f1e3 | 08-15 | 七轮修订收口;rm 全形态拦死;git log 阈值 50 |
| 12 | dc134609ab | 08-15 | 目的导向重构:范围重新编号;段首命令名分派;拦截日志机制 |
| 13 | 0bea32afc4 | 08-15 | 判定流程重构:单次遍历替代六循环 |
| 14 | ee3c90b6cb | 08-15 | 区域化重构收口+无空格形态审计轮(11 漏拦+2 误拦修复);298 用例 |
| 15 | 6b0a743135 | 08-15 | 彻底重写(包裹性注释旧代码→逐段重写→验证→删旧):常量区集中,注释模板化;647 行 |
| 16 | dfc76ec8c4 | 08-15 | 审查修正:extract_last_num 只取第一个数字漏拦 → extract_all_nums;301 用例 |
| 17 | adda17133e | 08-15 | 审计轮:tail -f 数字参与阈值比较;303 用例 |
| 18 | a6906e6aaf | 08-15 | 词法扫描器版(第三次彻底重写):28 种非段首形态漏拦结构性修复;344 用例 |
| 19 | 6d78c54ca7 | 08-15 | 文档同步 |
| 20 | c359adfeb7 | 08-15 | 拦截日志补充 |
| 21 | 9d12787af5 | 08-15 | 修补:多行 message 误拦面(参数位置规则匹配源改段内);352 用例 |
| 22 | 4b3bce77f5 | 08-15 | 修补:解释器 heredoc 漏拦(SCAN_HEREDOC 标志+新规则);358 用例 |
| 23 | e45d32f29f | 08-15 | 修补:解释器名单单一来源(zsh/dash/php 补齐);361 用例 |
| 24 | 964e4bb159 | 08-15 | 目的显式化:头部补两目的(机器安全/结论可验证);纯注释 |
| 25 | 工作区阶段 | 08-15 | 精简重构:git 判定表驱动(judge_git 9 层 case→表+循环),2 实测 bug 修复,死常量处理,改名 01-bash-guard.sh;366 用例 |
| 26 | 工作区阶段 | 08-15 | 测试套件重写:语义矩阵组织+jq 自动 JSON;366 语义点迁移 |

**模式识别**(为什么会一直重构):大笔成型+频繁小修+夹带未入库修改+测试形态单一 -- 历史产物不可全信,每条规则都要当次验证.

---

## 8. 证据出处与查证命令(复核入口)

官方仓库:`/home/rz/Openwrt Developer/kimi-code`(查证时点 HEAD `5eb8acd22`,2026-10-19;官方仓会演进,行号以当次复核为准).

| 查证什么 | 命令/位置 |
|---|---|
| hook 协议(退出码/超时/fail-open) | `packages/agent-core-v2/src/features/externalHooks/internal/runHook.ts`(243 行) |
| config schema(四字段/timeout 上限) | 同目录 `configSection.ts`(36 行) |
| 事件枚举 | 同目录 `internal/types.ts`(HOOK_EVENT_TYPES,20 种) |
| 可阻断事件与 Stop 注入 | 同目录 `agent/agentExternalHooksService.ts`(467 行) |
| permission 层是否仍失效 | `grep -rn "addRules" --include="*.ts" packages/ apps/` -- 生产调用方应为零 |
| 官方 hooks 文档 | `docs/zh/customization/hooks.md`(163 行);线上 https://moonshotai.github.io/kimi-code/zh/customization/hooks.html |
| 解析器包是否有更新 | `git log -- packages/tree-sitter-bash` -- 历史应为 e55608845 与 ca5cc7621 两笔 |
| 解析器行为契约/预算/差异 | `packages/tree-sitter-bash/README.md`(273 行) |
| 本仓拷贝与官方对账 | `sha256sum .kimi-code/hooks/tree-sitter-bash.mjs` 对 `7448adb3...`;官方 dist 是构建产物(不入 git),需官方仓本地构建后对账 |
| 本仓拦截实况 | `logs/hook-拦截日志-请勿删除.md`(每次拦截追加一行:时间/区域/规则/命令/原因) |
| 本仓判定层故障实况 | `logs/hook-故障日志-请勿删除.md`(每次故障一行:时间/exit/stderr 摘要/命令/会话/处置;未通知消费与提示在 crash-notice.sh) |
| tree-sitter 源码面(文件行数/深度常量) | `wc -l packages/tree-sitter-bash/src/*.ts`;深度常量 `grep -rn "MAX_.*DEPTH" packages/tree-sitter-bash/src/` |
| 官方权限判定文件(名单对照源) | `packages/agent-core-v2/src/features/tower/bashGuard.ts` 加 `packages/agent-core-v2/src/agent/permissionPolicy/policies/dangerous-command-ask.ts` |

历史档案:hook 演化史与事故过程记录(非永久保留物,只作线索)在 `tmp/ai-sessions/hook文档中转-20260820/`(0814 变更历史 386 行 / 0815 维护指南 326 行等 31 份);当前状态以本目录 `AGENTS.md`,本手册与代码注释为准.
