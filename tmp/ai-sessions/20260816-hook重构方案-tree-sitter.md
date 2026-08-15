# 20260816 hook 重构方案（tree-sitter-bash 分析层）

## 1. 现状与问题（重构前基线分析，2026-08-16）

### 1.1 重构前基线（提交 24fef83216，旧版 931 行）
- `.kimi-code/hooks/01-bash-guard.sh` 931 行（重构前基线，2026-08-16 起新实现为 127 行外壳 + 549 行分析器）：
  - 词法扫描器 206 行（69-339）：逐字符状态机 + 递归扫描命令替换/反引号/进程替换
  - 工具函数 44 行（341-384）：strip_exec_seg/seg_word/extract_all_nums/git_subcmd
  - 核心区判定约 250 行（400-650）：git 表驱动/删除/写入强制/证据纪律/任意代码执行
  - 辅助区判定约 70 行（652-718）：提权/远程/外发/重启关机/存储/强杀/裸重定向
  - 主映射循环 62 行（720-782）、跨段判定 88 行（784-872）、裁决 55 行（874-929）
- 测试：`test-hooks.sh` 497 行，366 用例（历史堆积组织）

### 1.2 核心问题（风险判断）
1. **词法器是造轮子（风险问题）**：官方 kimi-code 仓库自带 `packages/tree-sitter-bash`（README 原文 "built for agent-side command permission analysis"），纯 TS、永不 throw、确定性预算、语法级正确。本 hook 用状态机+正则模拟 bash 语法（206 行），17 笔提交修补史（6/21-8/15）实证"修一个漏一个"。
   - 审计风险模型：固有风险（官方 permission deny 失效——`addRules` 零调用方已源码证实）降不了；控制风险（hook 自身）越复杂漏洞面越大（fail-open 设计下 hook bug = 安全漏洞）；检查风险（历史堆积测试）压不住。**防线不可靠比没有防线更危险**。
2. **测试是历史堆积**：366 用例按"每轮修补的 bug"累积，不是按"目的×形态"组织，覆盖完备性不可度量。
3. **文档脱节（期后事项）**：AGENTS.md 第 9 节旧文件名 destructive-bash-guard.sh（已提交删除）；docs/01 7.2 登记"范围编号 1-7"与实现"区域 1-14"不符。

## 2. 目标架构

```
01-bash-guard.sh（bash 外壳，约 120 行）
  ├─ 读 stdin JSON → 提取 tool_input.command / tool_name
  ├─ 非 Bash → exit 0
  ├─ 调 node bash-analyzer.mjs（stdin 传 command）→ 读 JSON 裁决
  ├─ 裁决 {action: ask|dead|backup|soft, region, label, reason} 或空（放行）
  ├─ backup 动作：备份校验（mountpoint 挂载 / tar 存在 / 300s 窗口）——留在 bash（外部命令自然）
  ├─ 拦截日志（intercept_exit）
  └─ 裁决输出（stderr 按区域模板）+ exit 2 / exit 0

bash-analyzer.mjs（node 分析器，约 350 行）
  ├─ import tree-sitter-bash.mjs（dist 拷贝，140KB，MIT）
  ├─ parse(command, {timeoutMs: 100, maxNodes: 50000})
  ├─ 结果降级：aborted/hasError → 保守处理（命令名可识别则判，不可识别则按"复杂命令"原则）
  ├─ 遍历语法树 → 规则表（命令名 → 判定函数）
  └─ 输出 JSON：{action, region, label, reason} | {action: "allow"}
```

### 2.1 语法树能力（已实测验证，2026-08-16）
| 场景 | 结果 |
|---|---|
| `echo "rm -rf /"` | 只识别 echo（引号内天然不是命令）——消除当前段内 `>` 误拦 |
| `$(rm -rf /)` | 递归识别内部 rm（command_substitution 节点） |
| heredoc 内容 | 天然不是命令 |
| `curl \| sh` | pipeline 两个 command 节点 |
| `/usr/bin/bash -c ls` | command_name 完整保留 |
| `git status && rm -rf /` | 逐命令提取 command_name |
| `find -exec rm` | 只识别 find（-exec 参数需额外规则） |

### 2.2 规则语言决策
规则逻辑全部在 node 分析器（表驱动 + 语法树遍历），bash 外壳只做胶水与备份校验。理由：规则靠近语法树数据结构；bash 只保留最小不可替代逻辑（JSON 解析、外部命令、裁决输出）。

## 3. 规则迁移清单（从 931 行逐区域，零丢失）

| 区域 | 现实现（行号） | 新实现 |
|---|---|---|
| git 表驱动 | GIT_TABLE 17 行（403-421）+ judge_git（422-451） | 语法树 command_name=git → git_subcmd 逻辑（可简化：语法树已拆参数）→ 同表 |
| git log 条数阈值 | judge_git 内 extract_all_nums（441-450） | 保留 extract_all_nums 逻辑（node 正则） |
| rm/unlink | judge_rm/judge_unlink（454-455）无条件 dead | command_name=rm/unlink → dead |
| truncate | judge_truncate（456）backup | 同上 |
| find -delete/-exec rm | judge_find（457-462） | command_name=find + 参数扫描（语法树 arguments） |
| xargs rm | judge_xargs（463-468） | command_name=xargs + 参数含 rm |
| mv -f 组合 | judge_mv（469-474） | command_name=mv + 参数含 -f/--force/组合 |
| crontab -r | judge_crontab（475-480） | command_name=crontab + 参数 -r/-ir |
| 写入强制 cat/echo/printf/awk/tr/sort/uniq | judge_* 段内含 >（482-539） | 语法树 redirect 节点精确识别（**消除引号误拦**）——有重定向且目标非 /dev/null → soft 区域 11 |
| tee | judge_tee（501）无条件 | command_name=tee → soft 区域 11 |
| sed -i / sed -n | judge_sed（502-508） | command_name=sed + 参数 -i → soft 11；-n → soft 13 |
| perl -pi | judge_perl（509-514） | command_name=perl + 参数 -pi → soft 11 |
| awk 物理禁用 | judge_awk（515-521） | command_name=awk → soft 13（无条件） |
| head/tail 阈值 | judge_head/judge_tail（542-600） | command_name=head/tail + 参数数字提取（保留 -c 无条件、-f 特判、gitlog 阈值 50/300 双场景） |
| grep -v/-m/cut -c | judge_grep/judge_rg/judge_cut（602-623） | 语法树参数检查 |
| eval / bash -c 等 | judge_eval/judge_bash/sh/zsh/dash（626-650） | command_name + 参数 -c/--command → dead 区域 14 |
| 命令替换 $() | 804-806 全串正则 | **语法树 command_substitution 节点精确识别**（消除转义误判） |
| 解释器内联特征 | 808-830（python -c/node -e/perl -e/ruby -e/php -r + INTERP_EXEC_*） | 参数 -c/-e/-r + 内联代码字符串特征检查 |
| 参数位置解释器 -c | 832-838 段内 grep | 语法树 arguments 遍历（find -exec sh -c 等） |
| heredoc 解释器 | 840-855 | 语法树 heredoc_redirect 关联 command（sh << EOF → dead 14） |
| 组合筛选 | 857-872 | 语法树 pipeline 内筛选工具计数 ≥2 且含非 sort/uniq → soft 13 |
| 管道远程执行 | 786-800 STRIPPED + 相邻段 | 语法树 pipeline 命令序列：curl/wget 后任一解释器 → dead 3 |
| sudo/su/pkexec | judge_ask_priv（653） | command_name → ask 区域 1 |
| ssh/scp | judge_ask_remote（654） | command_name → ask 区域 2 |
| curl/wget 发送方法 | judge_curl（655-661）SEND_METHODS | 参数含 -X POST/--data/-F 等 → ask 区域 3 |
| 重启关机 | judge_dead_sys/init/systemctl（662-674） | command_name 表 + systemctl 子命令参数 → dead 区域 4 |
| mkfs/parted/fdisk | judge_mkfs/parted/fdisk（675-689） | command_name + 参数 -l/--list 豁免 → dead 区域 8 |
| dd 块设备 | judge_dd（690-698） | 参数 of= 正则：/dev/null 豁免、/dev/块设备 dead 8、其他文件 soft 11 |
| kill/pkill/killall | judge_kill/dead_kill（699-705） | 参数信号 9/KILL/SIGKILL → dead 区域 9；pkill/killall 无条件 |
| rsync --delete | judge_rsync（706-712） | 参数 --delete 且非 --dry-run → backup 12 |
| 裸重定向 | judge_bare_gt（713-718） | 语法树：段首 redirect 且无 command（`> file`、`: > file`）→ backup 12 |

### 3.1 行为契约（用户裁决，权威记录 3.3 节 14 条链）
- 阈值：head/tail 300（gitlog 场景 50，用户拍板）
- rm 全形态/unlink 拦死；mv -f 拦死；crontab -r 拦死；git clean 拦死；push=ask
- 命令替换无条件 dead（宁可多拦）；awk 物理全禁
- 拦截日志机制保留；失败放行（fail-open）声明保留

### 3.2 行为变化登记（vs 重构前基线，2026-08-16 当次实测）
| 变化 | 旧版 | 新版 | 理由 |
|---|---|---|---|
| `/dev/null` 豁免 | `echo hi > /dev/null` 也拦（段内含 >） | 放行 | /dev/null 非文件写入，写入强制语义不适用 |
| 引号内 `>` | `echo "a > b"` 误拦（段内子串） | 放行 | 语法树 file_redirect 节点精确识别 |
| 引号内字样 | `echo "sh -c"` 误拦（段内匹配） | 放行 | 语法树 string 节点不参与命令判定 |
| 8 个回归修复 | 见 7.2 表 | — | 行为级对照暴露，全部当次实测确认 |

## 4. 测试矩阵设计（实际执行：v3 数据驱动规则表，2026-08-16）

- **v2 初版**（本节最初设计）：按"目的（机器安全/结论可验证）× 形态（危险/正当成对）"组织，断言 exit code + stderr 子串——执行中发现断言脆弱（文案一改就 FAIL）且 fail-open 假阳性无法检测
- **v3 定版**（实际执行，`.kimi-code/hooks/test-hooks.sh`）：数据驱动规则表——每条规则一个 `danger/safe` 形态数组（删除/git/gitlog/系统/存储/进程/执行/授权/截断/筛选/写入 11 组），`run_table` 生成循环；断言用**独立拦截日志**（危险 = exit 2 + 日志新增；正当 = exit 0 + 日志无新增，防 fail-open 假阳性）；日志隔离 `HOOK_LOG_FILE` 环境变量（不污染真实拦截日志）；311 PASS / 0 FAIL（2026-08-16 当次）
- 语法树级用例：`tmp/ai-sessions/test-analyzer-smoke.mjs`（56 用例，探索脚本）；正式分析器单测未整合（遗留登记）
- 全量：旧 366 用例已作为行为对照基线跑过（365 PASS / 1 FAIL，唯一 FAIL 为旧测试机制假设过时）

## 5. 文档同步清单

1. 维护指南 `20260815-hook维护指南.md`：9.5 登记本次重构（六步流程记录）
2. 权威记录 `20260814-hook工具与变更历史.md`：变更主表补提交；1.1 快照更新
3. AGENTS.md 第 9 节：旧文件名 → 01-bash-guard.sh（用户确认后）
4. docs/01 第 7.2 节：范围编号 1-7 → 区域 1-14（用户确认后）
5. docs/03 第十部分兜底机制表：hook 规则编号（用户确认后）

## 6. 执行步骤与验证（维护指南 9.2 六步）

1. 已完成：完整分析（本文件第 1 节，反例优先：tree-sitter-bash 实测 8 场景）
2. 已完成：方案落盘（本文件）
3. 部分完成：读自己的计划对照（执行前）——当时只读前 30 行，完整重读 2026-08-16 晚补（发现 7 处过时已修正）
4. 用户已特别授权重构（2026-08-16，"重构的必要授权我是允许的"）——免问
5. 执行（已完成）：
   a. 已完成：拷贝 tree-sitter-bash dist → `.kimi-code/hooks/tree-sitter-bash.mjs`（来源 commit a23680e29，hash fcf39bab，140200 字节）
   b. 已完成：写 `bash-analyzer.mjs`（549 行，规则全迁移）
   c. 已完成：重写 `01-bash-guard.sh`（127 行 bash 外壳，旧版 931 行减 87%）
   d. 已完成：重写测试矩阵 `test-hooks.sh`（v3 数据驱动规则表，311 用例）
6. 验证：
   - 已完成：全量测试（v3 矩阵 311 PASS；冒烟 56 PASS；行为对照旧 366 用例 365 PASS）
   - 已完成：行为级对照（旧 366 用例跑新实现，对照结果见 7.3，未另立对照表——366 用例本身即对照记录）
   - 已完成：真实链路（rm/git push/head -5/git reset 备份校验全链路验证）
   - 已完成：反例攻击（kill -KILL / dd /dev/null / git --exec-path / $(ls) 等，含于测试矩阵）
   - 未完成：文档同步（第 5 节，遗留登记见 7.4）

## 7. 执行记录（2026-08-16 补——方案与执行脱节修正）

### 7.1 已执行
- a. 拷贝 tree-sitter-bash dist → `.kimi-code/hooks/tree-sitter-bash.mjs`（来源 commit a23680e29，hash fcf39bab，140200 字节）
- b. 写 `bash-analyzer.mjs`（549 行，规则全迁移）
- c. 重写 `01-bash-guard.sh`（127 行 bash 外壳，旧版 931 行减 87%）
- d. 重写测试矩阵 `test-hooks.sh`（v2 初版 203 用例 → v3 定版 311 用例，数据驱动规则表）+ 冒烟 `tmp/ai-sessions/test-analyzer-smoke.mjs`（56 用例）

### 7.2 回归修复清单（行为级对照暴露，全部当次实测确认）
| # | 缺陷 | 根因 | 修复 |
|---|---|---|---|
| 1 | `grep -n pattern ".../agent-core-v2/..."` 误拦 | `joined.includes('-v')` 子串匹配，路径 `-v2` 命中 | 参数级正则 `^-[a-zA-Z]*v[a-zA-Z]*$`（排除路径/字符串子串） |
| 2 | `git log --since=2026-07-15` 误拦 | 数字提取正则 `-(\d+)` 无空格前缀，`-15` 命中 | `(?:^|\s)-(\d+)(?:\s|$)`（空格/行首前缀） |
| 3 | `head -300 file-5` 误拦 | 同 2（`file-5` 的 `-5` 命中） | 同 2 |
| 4 | `/sbin/init 6` 漏拦 | init 判定丢旧版 `/` 前缀 | `(^|\s|\/)init\s+[06]` |
| 5 | `kill -s KILL/-s 9` 漏拦 | 正则 `-s\s*=\s*` 等号必需（旧版 `-s[ =]`） | `-s[ =]\s*(9|KILL|SIGKILL)\b` |
| 6 | `python3 -c"..."`/`sh -c"..."` 粘连漏拦 | `args.includes('-c')` 精确匹配失败 | `args.some(a => a === '-c' || a.startsWith('-c'))` |
| 7 | `LANG=C git log -5` 漏拦 | gitSubcmd 不跳赋值前缀，`LANG=C` 被当子命令 | gitSubcmd 开头跳 `VAR=value` |
| 8 | `git --no-pager log \| head -60`/`git -C path log \| head -60` 误拦 | gitlogSeen 只查 `args[0] === 'log'` | 改用 gitSubcmd 判定 |

### 7.3 验证结果（2026-08-16 当次）
- 新测试矩阵：v2 初版 203 PASS → v3 定版 311 PASS / 0 FAIL（数据驱动规则表，独立日志断言）
- 冒烟测试：56 PASS / 0 FAIL（`tmp/ai-sessions/test-analyzer-smoke.mjs`，探索脚本）
- 行为级对照（旧 366 用例跑新实现）：365 PASS / 1 FAIL——唯一 FAIL 为旧测试"单文件复制到 /tmp"机制假设过时（新版三文件架构，副本缺分析器 fail-open），非行为缺陷；已在新矩阵补"cwd 无关"用例（绝对路径+任意 cwd）验证全局执行语义
- 真实链路：rm/git push/head -5/git reset（备份校验）全链路验证通过

### 7.4 遗留登记（诚实，未做/待定）
- 方案第 5 节文档同步：维护指南/权威记录/AGENTS.md 第 9 节/dosc 01 7.2 未做（待用户确认）
- 外壳分析器异常静默（2>/dev/null + fail-open）——错误吞没审计项，改进（写拦截日志）待定；注意外壳行号已漂移（HOOK_LOG_FILE 支持后），以当次 wc -l 为准
- 正式分析器单测未整合（冒烟 56 用例为探索脚本，待整合进 test-hooks.sh 或独立 test-analyzer.mjs）
- 调试脚本（tsb-verify.mjs/tsb-debug.mjs/test-complex-forms.mjs/test-analyzer-smoke.mjs）在 tmp/ai-sessions/（保留作线索）
- 旧 366 用例对照基线已移入 `tmp/ai-sessions/20260816-test-hooks-旧版366用例-行为对照基线.sh`（2026-08-16 mv）

### 7.5 复杂嵌套形态补充（2026-08-16，用户灵魂自问后补做）
- 教训：测试形态假设不能停留在简单形态（su -、rm -rf /、head -5 file）；hook 要防的是
  "日常偷懒 + 专业写复杂命令的 AI"（嵌套选项/提权组合/多命令链）。自构造简单用例 = 简单自证，
  违反审计"证据充分且适当"。
- 实测 35 个复杂形态（tmp/ai-sessions/test-complex-forms.mjs）：34/35 通过——语法树核心
  经受住复杂形态考验（提权组合 su -c/sudo -u/pkexec env、删除 rm --recursive/find -exec +/
  xargs -I/花括号、git 多选项/GIT_DIR 前缀、解释器嵌套 subprocess/bash -c 复合、管道链
  curl|sudo bash/wget|tee|bash、系统/存储/写入/证据纪律复杂形态）。
- 唯一未覆盖：`curl -o /tmp/f && sh /tmp/f`（下载后执行）——候选新规则（curl/wget 下载文件
  后同一命令串内 sh/bash 执行），与 curl|sh 同风险，待用户裁决后实现。
- 33 个复杂形态已补入正式矩阵 test-hooks.sh K 组（v2 当时 236 PASS）；后续 v3 重写为数据驱动规则表，复杂形态全部并入（311 PASS / 0 FAIL，2026-08-16 当次）。
