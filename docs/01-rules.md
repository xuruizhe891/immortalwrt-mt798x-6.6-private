# AI 工作规则

> 本文件是 `0621V2` 仓库的 AI 工作总规则。
> `AGENTS.md` 只列最易违反的强制规则，详细规则在本文件。

---

## 1. Skill 调用强制规则

以下场景命中时，**必须调用 `Skill()` 工具**，不得手动执行：

| 场景 | Skill |
|---|---|
| 备份上下文 / 存档 / 上下文压缩 | `context-archive` |
| 即将 git commit | `commit-message` |
| 即将 reset --hard / rm -rf / push --force / branch -D / rebase | `pre-destructive-snapshot` |
| 用户说"拉上游" / "同步 origin" / git fetch origin | `upstream-pull-only` |
| 改 SKILL.md frontmatter / docs/01-rules.md § 编号 | `cross-ref-sync` |
| 写 commit message / docs / SKILL.md / hook stderr | `naming-discipline` |
| 新 session 启动后用户首句不是问候 | `session-resume` |
| 单次 Edit/Write >30 行 / 读 ≥3 文件 / 跨 ≥2 文件写 | `delegate-to-agent` |

## 2. 分支模型

| 分支 | 用途 | 规则 |
|---|---|---|
| `main` | 规范主干 | 严格线性，只放干净、经用户确认的提交 |
| `archive/vX.Y-work` | 历史档案 | 只读，保留旧阶段完整历史 |
| `tmp/vX.Y-work` | AI 工作区 | 放过程记录、上下文、实验 |

## 3. AI 写入权限

- AI 可以写入 `tmp/v8.1-work` 和 `tmp/ai-sessions/`。
- AI 写入 `main` 或 `archive/*` 必须得到用户**明确授权**。
- AI 不得在 `main` 上直接提交过程记录、CONTEXT、日记类内容。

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

### 5.2 禁止的提交

- 一个提交混合多个不相关改动
- merge commit（`main` 保持线性）
- AI 过程记录、CONTEXT、日记类内容
- 大杂烩提交

## 6. SKILL 与 HOOK

- `.kimi-code/skills/` 和 `.kimi-code/hooks/` 由用户维护。
- AI 不得擅自新增 skill 或 hook。
- 改 SKILL.md 前需调用 `Skill(skill="cross-ref-sync")` 检查跨文档引用。

## 7. 禁止事项

- 不写字母代号（Turn99 / agent-7 / U10 / R6 等）
- 不写仪式词（铁律 / 黄金法则 / 封盘 / 决策点）
- 不主动 push origin
- 不主动改本文件（除非用户明确要求）
- 不创造新口令 / 新编号体系 / 新 skill / 新 hook

## 8. 文档目录

| 目录 | 用途 |
|---|---|
| `docs/01-rules.md` | 本文件，AI 工作总规则 |
| `docs/02-engineering.md` | 工程工作流 |
| `docs/05-research/` | 研究文档 |
| `docs/06-device/` | ECR 设备记录 |
| `docs/08-assets/` | 参考资料、数据手册 |
| `tmp/ai-sessions/` | AI 会话上下文（在 `tmp/v8.1-work` 跟踪） |

## 9. 当前阶段

- **阶段**：v8.1
- **状态**：device 适配 baseline 已完成，待编译验证
- **工作重点**：编译验证、上游更新合并、规则稳定
