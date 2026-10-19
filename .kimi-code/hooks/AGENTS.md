# hooks Agent Guide

> kimi-code hook 文件组:Bash 命令守卫(PreToolUse)加故障提示层(UserPromptSubmit), Stop 阻断代码保留未注册.判定层建立在官方 tree-sitter-bash 解析器拷贝之上 -- 改动本目录任何文件前读本文件.

## 文件地图

- `01-bash-guard.sh`  --  hook 外壳:处理两个官方事件的代码(PreToolUse 命令拦截现役, Stop 阻断代码保留待恢复, 注册与否以 config.toml 当次实测为准).职责:payload JSON 解析,调分析器(含判定层故障检测与 HOOK_CRASH_MODE 两态处置),备份校验,裁决输出,拦截日志与判定层故障留痕,Stop 状态文件消费.config.toml 当次实测两条 [[hooks]] 之 PreToolUse(matcher=^Bash$)指向它.
- `bash-analyzer.mjs`  --  判定层:tree-sitter-bash 语法树 + 规则表驱动,stdin 读命令文本,stdout 输出 {action, region, label, reason, kind, degraded, text} JSON(text 教学文案仅拦截时带且恒为末位字段, sh 的 sed 提取依赖此序)或 {action:"allow", degraded};字段语义与跨文件同步要求以文件头协议注释为准.
- `crash-notice.sh`  --  故障提示层:UserPromptSubmit 事件, 消费故障日志(logs/hook-故障日志-请勿删除.md)中未通知记录输出提示文本, 写已通知时间戳防重复;与外壳经故障日志衔接, 互不调用.config.toml 两条 [[hooks]] 之 UserPromptSubmit 指向它;注册前必须确认执行权限(无 x 权限时 fail-open 静默失效).
- `tree-sitter-bash.mjs`  --  官方解析器 dist 拷贝:见下节"关键依赖".
- `hook测试/`  --  分区测试(现役主力验收):按代码区一文件, 18 个文件覆盖判定层十四区与外壳四区(当次实跑合计 411 条, 条数以当次实跑为准, 套件运行耗时约 11 秒(2026-10-19 当次 18 区 411 条实测)), 每用例断言 returncode=0 且 stdout 可解析为含 action 的 JSON.跑法: cd .kimi-code/hooks/hook测试 && for f in *测试.py; do python3 "$f"; done.改判定层后跑全量分区测试 PASS 才算完成.
- `test-stop-all-types.sh` / `test-stop-event.sh`  --  Stop 链路测试参考(保留, 未接入现役验收;Stop 注册恢复时作为测试起点).
- `GUIDE.md`  --  完整手册:Hooks相关官方机制功能限制(官方文档+源码双证据)+ hook 文件组阅读/维护方法 + 已知边界与失败模式.本文件是浓缩进场规则,完整版在 GUIDE.md.
- `*.bak-*` / `*.copy-*`  --  历史快照与工作副本,未跟踪,非现役;现役以无后缀文件为准.

## 关键依赖:tree-sitter-bash.mjs

- **是什么**:官方 kimi-code 仓库 `packages/tree-sitter-bash` 的构建产物拷贝 -- 官方为"agent 侧命令权限分析"打造的纯 TypeScript bash 解析器(无运行时依赖,无 wasm),命名节点类型与 tree-sitter-bash 0.25.0 一一对应.来源提交 e55608845(2026-07-28,PR #2016)与 ca5cc7621(2026-09-03, 扫描层修复).
- **为什么关键**:它是全部判定的根基 -- 分析器的命令名/参数/重定向/管道/heredoc 提取全部经它的语法树.它解析错,上层规则全错.
- **同步状态**: 2026-10-18 与官方当前 dist/index.mjs 对账逐字节一致(sha256 7448adb3a712368911f24bd00ab062e818b1de733571fa905cb7235920631221); 官方 2026-10-15 构建含扫描层修复(heredoc 正文/注释/算术区域不再干扰括号平衡扫描), 替换前后 24 条形态判定输出零变化(2026-10-18 对照). 官方 dist 不入 git, 是构建产物.
- **行为契约**(官方 README):永不抛错 -- 预算耗尽返回 `{ok:false, reason:'aborted'}`;畸形输入返回降级树 `{ok:true, hasError:true}`.官方调用约定:aborted/hasError 树必须当作"无法分析"并降级处理.官方默认预算 50ms/50000 节点;本仓分析器用 200ms/50000(官方建议解析整脚本时提高 timeoutMs;可用环境变量 ANALYZER_TIMEOUT_MS/ANALYZER_MAX_NODES 覆盖).
- **不要修改这个文件**:dist 拷贝改了无法与官方同步.需要修复时去官方仓查证,整体替换,重新对账 hash.
- **已知差异**:官方 README 列 79 组与参考实现的已知树形差异(pinned fixtures).与本 hook 直接相关的一处:前缀 heredoc(`<<EOF cat`)在本解析器正常解析(参考实现报错) -- judgeHeredoc 前缀形态判定依赖此行为.

## 硬约束

- **fail-open**:hook 异常/超时 = 放行(官方 runner 语义:默认 30 秒超时,超时/异常/输出不可解析一律放行).hook 自身 bug 就是安全漏洞 -- 可靠性优先于拦截面.
- **拦截级别语义**:refer_user=交还用户(AI 会话无权执行);deny=备份也解除不了(彻底不可逆);backup_gate=备份能解除(300 秒新鲜备份校验后放行);discipline=证据纪律(截断/筛选/写入强制).
- **region 数字是跨进程协议**:外壳按"区域N"写拦截日志 -- 值不可变,变即断日志与文档的历史口径;新增 region 值时须同步在 sh 的 region_desc 函数追加文字映射(双表并行无机械保障, 漏加时留痕行显示 "区域N=未映射" 让缺陷显形).
- **Stop 状态文件**:一会话一文件($HOOK_STATE_DIR/<session_id>.json, 默认 ~/.kimi-code/hooklogs/, 3600-7200 秒窗口),子代理各自独立文件不混合;HOOK_STATE_FILE 仅供测试隔离.
- **注释只写当前状态**:是什么,为什么这样;历史变更依据见 git log.

## 写入与标点规范(2026-10-16 用户确认)

- **标点统一半角**:AI 写入的一切文本(注释, 文档, 提交信息, hook 文案)标点一律半角(逗号 , 句点 . 冒号 : 分号 ; 括号 () 惊叹号 ! 问号 ? 引号 " ');符号与标点优先使用英文字符形态,没有英文形态对应的才用中文字符;顿号改用逗号,破折号改用 --.历史文本不动,修改到哪段就按本规范重写哪段.用户自己书写的文本不受本条约束.
- **Edit/Write 匹配失败时的字节诊断**:用 `grep <关键词> 文件 | cat -A` 读写过的段落核对字节形态(不可见字符与异体标点显示为转义序列),定位失配的字节差异后按原文精确匹配.

## config 层约束(config.toml 的 [[hooks]] 段)

- 条目只允许 event/matcher/command/timeout 四字段(官方 schema 严格模式) -- 多写任何字段,**整个 hooks 段被静默丢弃,hook 完全失效**.
- timeout 上限 600 秒(默认 30) -- 写超上限同样整段丢弃.历史事故实证:timeout=6000 致 hook 失效而 258 个模拟用例全绿(模拟测试验证不了 config 加载层).
- matcher 是 JavaScript 正则;非法正则静默永不匹配.

## 改动后的真实链路验证(签字环节,不可省略)

模拟测试(hook测试/ 分区测试)只验证脚本逻辑,不验证 kimi-code 真实运行环境.改动 config.toml 或 hook 文件后必须在真实会话验证:
1. `kimi doctor config`  --  schema 校验通过;
2. 执行一条应被拦的命令(如 `git log --oneline -3`) -- 确认被拦;
3. 执行一条应放行的命令(如 `git status`) -- 确认放行;
4. 查 `logs/hook-拦截日志-请勿删除.md` 新增第 2 步的记录.
缺一步都算未验证 -- "已生效"必须实测,不采信声明.

## 定位与测试方法论

- 官方定位警告:hooks "should not be used as the sole security barrier" -- 本仓在 v2 引擎 permission 层失效(addRules 生产零调用)的现状下拿 hook 当主要自动防线,用法比官方定位更硬,因此可靠性要求最高:fail-open 面必须显式登记,不伪装完美.
- 测试用例危险与正当成对写(每个拦截形态配放行反例) -- "用例全过"只证明已覆盖形态正确,不证明未覆盖形态正确;发现漏拦/误拦先写反例实测再改.
- 行为对照类验证必须校验提取完整性(截断的用例静默计入"一致"会让对照结论失真).
- 重构还是修补的判断(四问):缺陷是单点还是系统性?根因在规则层还是结构层?修补是收敛还是发散?有没有既有裁决支持?四问回答完先写进工作底稿再动手.
- 链路执行耗时是安全指标(超时=放行=防线失效, 本仓目的不是 fail-open 放行而是拦截): 改动判定层/外壳后实测单次链路执行耗时(mjs 单独/强制降级 ANALYZER_MAX_NODES=1/hasError 补扫/sh 端到端), 对照线 config timeout 599 秒与官方默认 30 秒. 基线(2026-10-19 当次每形态 3 次): mjs 单独 26-38 毫秒(大头是 node 冷启动约 25 毫秒, 解析与判定在毫秒级), 降级表全表扫与 hasError 补扫同量级(25-26 毫秒, 无额外开销), sh 端到端放行 54 毫秒/拦截 62 毫秒(含日志写入). 耗时异常升高即环境故障信号, 按 fail-open 面排查.

## 历史档案

历史变更依据见 git log;演化史过程记录(事故与教训)在 tmp/ai-sessions/ 下 -- 非永久保留物,只作线索不作证据;当前状态以本文件与代码注释为准.
