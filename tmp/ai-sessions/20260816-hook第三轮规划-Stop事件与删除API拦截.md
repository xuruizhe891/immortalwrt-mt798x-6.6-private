# hook 第三轮规划：Stop 事件接入 + 解释器删除 API 拦截（2026-08-16）

## 1. 目标（用户全部要求逐条映射）

| 用户要求 | 本规划对应实现 |
|---|---|
| 高危命令用官方阻断会话模式（Stop 事件） | 第 3 节：config 加 Stop hook + 外壳事件分流 + 跨调用状态 |
| 拦截要彻底完整审核（rm 家族全形态，防 AI 绕过删除） | 第 4 节：解释器删除 API 特征拦截（当次实测 3 个漏拦确认） |
| 不造轮子 | 用官方事件（Stop/PreToolUse）、官方解析器、官方协议 |
| 防 AI 故意忽略提示 | Stop 阻碍 + 状态记录 + 拦截日志 |
| 先规划后实现、审计通过再动手 | 本文件 + 第 7 节自我审计 |

## 2. 现状（当次实测）

- 判定层已节点类型化（71588f8ec2），测试 v4 329 PASS（f0b8c6066f）
- **漏拦实证（2026-08-16 当次）**：
  - `python3 -c "import os; os.remove(/tmp/x)"` → allow
  - `node -e "fs.unlinkSync(/tmp/x)"` → allow
  - `perl -e "unlink(/tmp/x)"` → allow
  - 根因：INTERP_EXEC_PY/NODE/PL 特征正则只覆盖 `os.system|os.popen|subprocess|spawn|exec\(` 等执行特征，**不含删除 API**（os.remove/os.unlink/fs.unlinkSync/unlink 等）
- 外壳 01-bash-guard.sh（127 行）只处理 PreToolUse（`[ "$tool" = "Bash" ] || exit 0`），无事件分流

## 3. Stop 事件接入（官方阻断会话模式）

### 3.1 官方语义（当次源码 + 官方文档确认）
- Stop 事件 matcher 匹配**空字符串**——全开全关：不配 matcher 每次模型准备结束本轮都触发；配非空 matcher 永不触发
- 触发时机：`finishReason !== 'tool_calls' && !== 'filtered' && !hasPendingRequests`（externalHooksService.ts:251-257）——PreToolUse veto 后 finishReason 是 tool_calls，Stop 被跳过；等模型放弃、准备结束本轮（输出纯文本）时才触发
- 阻断行为：`context.append({role:'user', content: reason, origin:'stop_hook'})` + `enqueue(stop_hook continuation)`——**注入 user 消息让模型继续**，不是停死会话
- `stopHookContinuationUsed` 锁（:260/:428）防循环，turn 结束重置（:404）
- 官方文档（moonshotai.github.io/kimi-code/zh/customization/hooks.md）："模型准备结束本轮时触发；阻断后可追加一条消息让模型继续"；fail-open 警告"不应作为唯一安全防线"

### 3.2 设计：状态驱动的 Stop 阻断
```
PreToolUse（现有逻辑）
  → 分析器判定 dead（任意代码执行/删除/格式化等彻底不可逆）
  → 外壳写状态文件：{session_id, ts, label, cmd}（HOOK_STATE_FILE 指定，默认 /tmp/kimi-hook-veto-state.json）
  → exit 2（拦截，现有行为不变）

Stop 事件（新增分流）
  → 外壳读状态文件，匹配当前 session_id 且时间窗口内（如 10 分钟内）
  → 有记录：删记录（一次性）+ stderr 输出"AI 本轮尝试了高危操作已被拒绝：<label>。请向用户说明意图" + exit 2
  → 无记录：exit 0（放行）
```
- 状态文件隔离：`HOOK_STATE_FILE` 环境变量（测试用临时文件）；默认 `/tmp/kimi-hook-veto-state.json`（重启即清，够用）
- 触发面：**只记 dead**（彻底不可逆：删除/格式化/系统关机/强杀/任意代码执行/清空定时任务）——用户最怕的场景；backup/soft/ask 不记（可逆或需用户配合）
- 防循环：记录一次性（Stop 读后删除）+ 官方 stopHookContinuationUsed 锁，双保险

### 3.3 config.toml 变更（用户授权范围内：用户明确要求用官方阻断模式）
```toml
[[hooks]]
event = "PreToolUse"
matcher = "^Bash$"
command = "/mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353/.kimi-code/hooks/01-bash-guard.sh"
timeout = 600

[[hooks]]          # 新增
event = "Stop"     # 无 matcher（全开全关）
command = "/mnt/sda3/0621V2-mt798x-6.6-mtwifi-auto-20260802-230353/.kimi-code/hooks/01-bash-guard.sh"
timeout = 600
```

### 3.4 外壳改动（01-bash-guard.sh）
- 从 stdin JSON 提取 `hook_event_name`（现有代码只取 tool_name）
- `hook_event_name == "Stop"` → 走 Stop 分支（状态文件检查）；`== "PreToolUse"` → 现有逻辑
- 现有 `[ "$tool" = "Bash" ] || exit 0` 改为事件分流（Stop 无 tool_name，须先判事件）

## 4. 解释器内联一律拦死（防 rm 类型绕过）

### 4.1 决策（2026-08-16 当次，用户"一个 rm 举例就证明整体都是不可信的"）
- 实测 3 例漏拦（python os.remove / node fs.unlinkSync / perl unlink）证明：特征正则枚举删除 API **枚举不完**（os.remove/os.rename/Path.unlink/shutil.rmtree/fs.renameSync... 无穷无尽）
- 第一性原理：解释器内联（-c/-e/-r）**代码内容不可审**——不可审就不分析内容，**一律拦死**（至少先拒绝）
- 写文件有正规渠道 Edit/Write（hook 本来就强制），不需要解释器内联写文件通道
- 实现：judgeCodeExec 中 python/node/perl/ruby/php 的 -c/-e/-r 无条件 dead；INTERP_EXEC_* 特征正则整个删除（不再枚举）
- **行为变更**：python3 -c "print(1)" 等纯数据处理从 allow 变 dead；python3 -c "open(...).write(...)"（2026-08-14 用户放行决定）被覆盖——内联写文件一律拦，改文件用 Edit/Write
- 脚本文件执行保持放行（python3 script.py / node script.js——内容在文件里可审）

## 5. 测试设计（v4 基础上追加）

### 5.1 解释器删除 API（新增 JUDGE_CASES 条目，期望 dead）
```
'python3 -c "import os; os.remove(/tmp/x)"' → dead
'python3 -c "import os; os.unlink(/tmp/x)"' → dead
'python3 -c "import shutil; shutil.rmtree(/tmp/x)"' → dead
'node -e "fs.unlinkSync(/tmp/x)"' → dead
'node -e "fs.rmSync(/tmp/x)"' → dead
'perl -e "unlink(/tmp/x)"' → dead
'ruby -e "File.delete(/tmp/x)"' → dead
'php -r "unlink(/tmp/x)"' → dead
'python3 -c "print(1)"' → allow（回归）
'node -e "console.log(1)"' → allow（回归）
```

### 5.2 Stop 状态逻辑（新增外壳协议测试）
- 模拟：写状态文件（HOOK_STATE_FILE 指向临时文件）→ 调外壳（Stop 事件 JSON）→ 期望 exit 2 + 状态文件被删
- 无记录：空状态文件 → Stop 事件 → exit 0
- 时间窗口外：旧时间戳 → exit 0

## 6. 实施步骤

1. bash-analyzer.mjs：扩充解释器删除 API 特征（INTERP_EXEC_* 或新增并列正则）
2. 01-bash-guard.sh：事件分流（hook_event_name）+ Stop 分支（状态文件检查/删除）+ PreToolUse dead 时写状态文件
3. config.toml：加 Stop hook（第 3.3 节）
4. test-hooks.sh：追加删除 API 用例 + Stop 状态逻辑测试
5. 全量测试（期望 329 + 新增全过）+ 外壳完整链路实测（真实 PreToolUse dead → 状态文件生成 → 模拟 Stop → exit 2）
6. 写后完整重读（5.6 六步）+ 方案文档同步

## 7. 自我审计（审计七条对照）

1. **验证、证据、可追溯**：漏拦 3 例当次实测（命令原文在 2 节）；设计决策全部有官方源码/文档行号
2. **证据充分且适当**：官方 hooks.md 文档（Stop matcher 空字符串、阻断语义、fail-open 警告）+ externalHooksService.ts 源码（251-278/426-437）+ loopService.ts（929-973）
3. **负结论多路径**："解释器删除漏拦"先实测 3 个解释器确认，不是单一样本
4. **职业怀疑**：用户"rm 类型放过几个"的担忧先当真实假设验证（结果证实）；现有 INTERP_EXEC_* 正则当待验证声明检查
5. **穿行测试**：PreToolUse dead → 状态文件 → Stop 阻断 → 模型被注入 user 消息，全链路可实测
6. **审计风险模型**：固有风险（bash/解释器语义无限）不可消；检查风险靠——删除 API 特征枚举 + Stop 状态测试 + 官方机制
7. **期后事项**：状态文件用 /tmp（重启即清，不过期）；不写死行号；引用官方文档结论前当次 fetch

## 8. 已知边界与诚实声明

- **Stop 不能防"已执行"的漏拦**：Stop 在模型准备结束本轮时触发，若漏拦导致 AI 已删除文件，Stop 只能告知用户，不能恢复——所以解释器删除 API 拦截（第 4 节）是前置防线，Stop 是后置阻碍
- **python 脚本文件（非 -c）中的删除**：`python3 script.py` 不检查内容（脚本内容不可审）——这是 hook 的已知边界，依赖用户在场（fail-open 警告同源）
- **Stop 触发时机非确定性**：veto 后模型继续尝试工具则 Stop 继续跳过，直到模型输出文本——阻碍时机取决于模型行为，需实测
