# Kimi Code CLI 可定制机制研究报告

> **研究目标**：梳理 Kimi Code CLI 的 Agent、Hooks、Skills、MCP 四种可定制机制，评估它们对本工程（MTK 闭源固件 / OpenWrt）的适用性，并给出实际使用建议。
> **研究时间**：2026-06-15
> **参考文档**：
> - <https://www.kimi.com/code/docs/kimi-code-cli/customization/agents.html>
> - <https://www.kimi.com/code/docs/kimi-code-cli/customization/hooks.html>
> - <https://www.kimi.com/code/docs/kimi-code-cli/customization/skills.html>
> - <https://www.kimi.com/code/docs/kimi-code-cli/customization/mcp.html>

---

## 1. 五句话摘要

1. **Agent / 子 Agent**：Kimi Code CLI 内置 `coder`、`explore`、`plan` 三种子 Agent；主 Agent 可根据任务复杂度自动派发，`explore` 适合只读审计，`coder` 适合实施改动；子 Agent 独立上下文、可并行，但会额外消耗 token。
2. **Hooks**：通过 `~/.kimi-code/config.toml` 的 `[[hooks]]` 在事件（如 `PreToolUse`、`SubagentStop`、`UserPromptSubmit`）触发本地脚本，可实现危险命令拦截、后台任务通知、上下文注入；fail-open 设计意味着不能作为唯一安全防线。
3. **Skills**：带 YAML frontmatter 的 Markdown 文档，放在 `~/.kimi-code/skills/`（用户级）或项目 `.kimi-code/skills/`（项目级），可通过 `/skill:name` 调用或让模型自动触发；适合把重复性工作流（如代码审查、提交规范）整理为可复用指令。
4. **MCP**：Kimi Code CLI 作为 MCP client 接入外部工具（stdio 或 HTTP），工具名格式 `mcp__<server>__<tool>`；本工程目前未接入任何 MCP server，主要用于未来集成 GitHub、数据库、远程服务等。
5. **对本工程的结论**：没有现成 skill 可直接使用；建议创建一个“自我监督 / 防偏离主题” skill 并在 hooks 中增加后台任务通知；MCP 当前不是必需，但未来可考虑接入文件系统或 issue 追踪 server。

---

## 2. Agent 与子 Agent

### 2.1 内置子 Agent

| 类型 | 用途 | 是否修改文件 | 适用场景 |
|---|---|---|---|
| `coder` | 通用软件工程助手 | 是 | 读写文件、执行命令、搜索代码、实施改动 |
| `explore` | 代码库探索 | 否（只读） | 快速搜索、阅读、总结、审计 |
| `plan` | 实现规划 | 否（无 Shell） | 想清楚怎么做，输出计划 |

### 2.2 调用方式

- 主 Agent 自动根据任务复杂度派发，无需用户手动指定（除非用户明确说“先用 explore”）。
- 子 Agent 支持后台运行（`run_in_background=true`），完成后结果自动回到主 Agent。
- 同一会话中可唤起已有子 Agent 实例继续推进。

### 2.3 上下文隔离

- 子 Agent 只能看到主 Agent 显式传入的任务描述，看不到完整对话历史。
- 子 Agent 的中间思考和工具调用记录不会回流，只有最终结果进入主上下文。
- 优点：主上下文保持精炼；多个子 Agent 可并行。
- 成本：每个子 Agent 独立消耗 token；简单任务自己处理更经济。

### 2.4 权限继承

- 子 Agent 继承主 Agent 的权限规则。
- `Agent` 工具本身默认放行，因此主 Agent 可多次委派而不需要逐次审批（在 YOLO/自动模式下）。

### 2.5 对本工程的建议

- **继续使用 `explore`**：在需要宽范围源码审计、复查已有文档、规划数据路径研究时启动。
- **谨慎使用 `coder` 子 Agent**：涉及多文件修改时，为防止分支/提交混乱，应明确指定分支名、禁止直接 merge、要求返回摘要。
- **避免子 Agent 嵌套**：文档说明子 Agent 不支持继续嵌套调度；不要把子任务再拆给子 Agent。

---

## 3. Hooks

### 3.1 机制

- 在 `~/.kimi-code/config.toml` 中配置 `[[hooks]]`。
- 每条 hook 指定：`event`（事件）、`matcher`（正则过滤）、`command`（本地脚本）、`timeout`（超时，默认 30s）。
- 触发时，CLI 通过 stdin 把事件 JSON 传给脚本；脚本通过退出码和标准输出响应。

### 3.2 返回值

| 退出码 | 含义 | CLI 处理 |
|---|---|---|
| `0` | 放行 | 继续执行；stdout 内容可附加到上下文 |
| `2` | 阻断 | 停止当前操作；stderr 作为阻断原因 |
| 其他非零 / 超时 / 崩溃 | 异常 | 默认放行（fail-open） |

### 3.3 可阻断事件

- `UserPromptSubmit`：用户发送消息前。
- `PreToolUse`：工具调用前（权限检查前）。
- `Stop`：模型准备结束本轮时。

### 3.4 观察型事件

- `PostToolUse`、`PostToolUseFailure`、`PermissionRequest`、`PermissionResult`
- `SessionStart`、`SessionEnd`、`SubagentStart`、`SubagentStop`
- `Notification`（如 `task.completed`）
- `Interrupt`、`PreCompact`、`PostCompact`

### 3.5 对本工程的建议

- **后台任务通知**：
  ```toml
  [[hooks]]
  event = "Notification"
  matcher = "task\\.completed"
  command = "notify-send 'Kimi' 'Background task completed'"
  ```
- **危险命令提醒（不阻断，仅提醒）**：
  ```toml
  [[hooks]]
  event = "PreToolUse"
  matcher = "Bash"
  command = "python3 ~/.kimi-code/hooks/warn-dangerous.py"
  ```
- **不要依赖 hook 作为唯一安全防线**：fail-open 设计决定了它只能做提醒和轻量拦截。

---

## 4. Skills

### 4.1 文件格式

Skill 是带 YAML frontmatter 的 Markdown 文件：

```markdown
---
name: self-supervision
description: 多文件/多阶段任务时的自我监督与防偏离主题检查清单
type: prompt
whenToUse: 当任务跨越多个文件、需要子代理、或需要二次审查时
arguments:
  - task_name
---

任务：$task_name

1. 是否已读取 `docs/02-工程管理规则.md` 第 0 节 + `docs/09-当前进程记录.md`？
2. 是否已创建 TodoList 或 CreateGoal？
3. 是否已确认当前分支，避免直接在 main 修改？
4. 高风险操作前是否已运行 `tools/snapshot-context.sh`？
5. 是否使用了子 Agent 进行二次审查？
6. 完成是否验证了 `git status --short` 干净？
```

### 4.2 存放位置

作用域优先级：**Project > User > Extra > Built-in**

| 作用域 | 路径 |
|---|---|
| 用户级 | `~/.kimi-code/skills/<name>/SKILL.md`、 `~/.agents/skills/<name>/SKILL.md` |
| 项目级 | `<project>/.kimi-code/skills/<name>/SKILL.md`、 `<project>/.agents/skills/<name>/SKILL.md` |
| 额外目录 | `config.toml` 顶层 `extra_skill_dirs` |

### 4.3 调用方式

- 用户主动：`/skill:04-delegate-to-agent`
- 模型自动：根据 `description` + `whenToUse` 触发（除非 `disableModelInvocation: true` 或 `type: flow`）。
- 最多嵌套 3 层。

### 4.4 对本工程的结论

- **当前没有可用 skill**：系统只暴露 built-in `update-config`。
- **建议创建用户级 skill**：由于本工程规则已集中在 `docs/02` 和 `docs/00-AI-速查.md`，可抽取为一个 `self-supervision` skill，跨项目复用。
- **不建议把 skill 文件提交到固件仓库**：`.kimi-code/skills/` 属于 IDE/AI 配置，不是固件源码；应放在用户级 `~/.kimi-code/skills/`。

---

## 5. MCP（Model Context Protocol）

### 5.1 机制

- Kimi Code CLI 作为 MCP client，可接入外部 MCP server 暴露的工具。
- 支持 stdio（本地子进程）和 HTTP（远程端点）。
- 配置在 `~/.kimi-code/mcp.json`（用户级）或 `<project>/.kimi-code/mcp.json`（项目级）。

### 5.2 工具命名与权限

- 工具名：`mcp__<server>__<tool>`。
- 权限规则支持 `mcp__github__*` 等通配；未命中规则触发审批。
- YOLO 模式下自动批准，仅在完全信任 server 时使用。

### 5.3 对本工程的结论

- **当前未接入任何 MCP server**。
- **短期非必需**：本工程的核心工作（源码阅读、文档编写、构建验证）用内置工具即可覆盖。
- **长期可探索**：
  - `filesystem` server：在受限路径下读写文件（但本仓库已有 `Read`/`Write`/`Edit`）。
  - GitHub server：自动读取 issue / PR / release 信息。
  - 远程日志/数据库 server：聚合设备日志进行故障分析。

---

## 6. 实际使用建议

### 6.1 立即可以做的

1. 在 `~/.kimi-code/skills/self-supervision/SKILL.md` 创建自我监督 skill（见第 7 节模板）。
2. 在 `~/.kimi-code/config.toml` 添加 `Notification` hook，后台任务完成时弹通知。
3. 继续使用 `explore` 子 Agent 做源码审计，但明确限制其只读、不修改文件。

### 6.2 不建议做的

1. 把 skill/hook/mcp 配置提交到固件仓库：这些是个人/IDE 配置，不属于 `immortalwrt-mt798x` 源码。
2. 依赖 hook 作为唯一安全防线：fail-open 设计不适合做最终防线。
3. 盲目接入不可信 MCP server：YOLO 模式下会自动批准其工具调用。

---

## 7. 附录：建议的 `self-supervision` skill 模板

保存为 `~/.kimi-code/skills/self-supervision/SKILL.md`：

```markdown
---
name: self-supervision
description: 多文件/多阶段任务时的自我监督与防偏离主题检查清单
type: prompt
whenToUse: 当任务跨越多个文件、需要使用子 Agent、或需要二次审查时
---

请在继续前先确认：

1. 已读取 `docs/02-工程管理规则.md` 第 0 节 + `docs/09-当前进程记录.md`。
2. 已用 TodoList / CreateGoal 记录阶段与交付物。
3. 当前不在 `mt798x-mt799x-6.6-mtwifi` main 上直接修改（高风险文档更新除外）。
4. 删除/重命名/上游合并/版本升级前已说明影响范围。
5. 子 Agent 任务描述中已明确禁止直接 merge 到 main。
6. 完成后检查 `git status --short` 是否干净，并验证 HEAD 与文档一致。
```

调用方式：

```
/skill:04-delegate-to-agent
```

---

## 8. 报告结论

- **Agent**：继续作为主力工具，`explore` 用于审计，`coder` 用于实施修改。
- **Hooks**：适合通知和轻量拦截；建议添加 `Notification` 后台任务完成通知。
- **Skills**：当前无内置可用 skill；建议创建用户级 `self-supervision` skill，不提交到固件仓库。
- **MCP**：当前非必需；未来如需集成外部服务再评估。
