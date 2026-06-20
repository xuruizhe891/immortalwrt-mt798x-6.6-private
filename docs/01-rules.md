# AI 工作规则

> 本文件是 `0621V2` 仓库的 AI 工作总规则。
> `AGENTS.md` 只列最易违反的强制规则，详细规则在本文件。

---

## 1. Skill 调用强制规则

以下场景命中时，**必须调用 `Skill()` 工具**，由运行时注入 skill 内容执行：

| 场景 | Skill |
|---|---|
| 备份上下文 / 存档 / 上下文压缩 | `context-archive` |
| 即将 git commit | `commit-message` |
| 即将 reset --hard / rm -rf / push --force / branch -D / rebase | `pre-destructive-snapshot` |
| 用户说"拉上游" / "同步 origin" / git fetch origin | `upstream-pull-only` |
| 改 SKILL.md frontmatter / docs/01-rules.md 的节编号 | `cross-ref-sync` |
| 写 commit message / docs / SKILL.md / hook stderr | `naming-discipline` |
| 新 session 启动后用户首句是任务指令 | `session-resume` |
| 单次 Edit/Write >30 行 / 读 ≥3 文件 / 跨 ≥2 文件写 | `delegate-to-agent` |

## 2. 分支模型

| 分支 | 用途 | 规则 |
|---|---|---|
| `main` | 规范主干 | 严格线性，只放干净、经用户确认的提交 |
| `archive/vX.Y-work` | 历史档案 | 只读，保留旧阶段完整历史 |
| `tmp/vX.Y-work` | AI 工作区 | 放过程记录、上下文、实验 |

## 3. AI 写入权限

- AI 可以写入 `tmp/ai-sessions/` 和当前存在的 `tmp/vX.Y-work`。
- AI 写入 `main` 或 `archive/*` 必须得到用户**明确授权**。
- 过程记录、CONTEXT、日记类内容只写入 `tmp/ai-sessions/` 或 `tmp/vX.Y-work`，`main` 只接收代码、配置和用户确认的文档改动。

## 4. 工作目标

把 `0621V2` 建设成为干净、可维护、可回溯的固件仓库：
- 每个提交单一目的
- 历史档案完整保留
- AI 工作区与规范主干严格隔离

这是使用 `0613-snaoshots` 重建 `0621V2` 的核心目标。`tmp/vX.Y-work` 是 AI 工作区，允许混乱，但阶段结束要清理。

## 5. 提交规范

### 5.1 main 提交格式

- `v8.1: <description>` — 设备适配、target 配置、文档整理等阶段性内容
- `fix: <description>` — 代码修复
- `docs: <description>` — 文档改动

### 5.2 main 只接受这些提交

- 每个提交只包含一个明确目的
- 使用线性历史（rebase / cherry-pick，不用 merge commit）
- 提交内容是代码、配置或用户确认的文档改动
- 不写 AI 过程记录、CONTEXT、日记类内容进 `main`

## 6. SKILL 与 HOOK

- `.kimi-code/skills/` 和 `.kimi-code/hooks/` 由用户维护；AI 只使用和维护现有文件。
- 新增 skill 或 hook 需用户明确授权。
- 改 SKILL.md 前需调用 `Skill(skill="cross-ref-sync")` 检查跨文档引用。
- 改 `AGENTS.md` 或 `.kimi-code/hooks/*.sh` 后，需同步 `/home/rz/.kimi-code/config.toml` 中的 `[[hooks]]` 路径，确保 hook 指向当前仓库。

## 7. 沟通与命名规范

### 7.1 用中文完整解释

每个操作、每个方案、每个决策，都要用**完整的中文句子**解释清楚：

- **做什么**：具体命令或动作
- **为什么**：原因和预期效果
- **影响范围**：会改哪些文件、哪些分支、哪些功能
- **回退方式**：如果出错怎么恢复

用完整的中文句子说明操作、原因、影响范围和回退方式。

### 7.2 命名用字面动作或人话

给事物命名时，优先使用：

- 具体动词 + 具体对象，例如 "TL-7DR7230 LED 配置"
- 人话描述，例如 "上下文压缩前备份"

如果确实需要引入字母序列、数字编号、缩写代号，必须：

1. 先向用户说明用途
2. 用户同意
3. 把定义写进本文档或 `docs/02-engineering.md`
4. 之后才能使用

当前已登记的合法代号只有：

| 代号 | 定义位置 | 用途 |
|---|---|---|
| `wip/pre-*` git tag | 本文档第 8 节 | 高危操作前快照 |
| `local/v*` git tag | 用户约定 | 本地版本里程碑 |
| `mt798x-mt799x-6.6-mtwifi` | 上游仓库 | 上游分支名 |

### 7.3 主动约束

- 只执行用户明确授权的操作
- 不确定时先向用户确认，再执行
- 在回复中用中文完整解释，不用仪式型表达

## 8. 文档目录

| 目录 | 用途 |
|---|---|
| `docs/01-rules.md` | 本文件，AI 工作总规则 |
| `docs/02-engineering.md` | 工程工作流 |
| `docs/05-research/` | 研究文档 |
| `docs/06-device/` | ECR 设备记录 |
| `docs/08-assets/` | 参考资料、数据手册 |
| `tmp/ai-sessions/` | AI 会话上下文（保留在工作区） |

## 9. 当前阶段

- **阶段**：v8.1
- **状态**：device 适配 baseline 已完成，待编译验证
- **工作重点**：编译验证、上游更新合并、规则稳定
