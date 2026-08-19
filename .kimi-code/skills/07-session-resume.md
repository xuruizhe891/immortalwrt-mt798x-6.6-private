---
description: 新 session 启动后用户首句是任务指令时，立即执行上下文恢复，不待用户额外提示。
type: inline
whenToUse: 新 session 启动后用户首句直接给指令 / 提到具体路径 / 提到 commit hash / 提到本仓 / 含「检查」「继续」「还原」「记忆」「恢复」字面（literal）；或本会话至今没读过 docs/01-rules.md 而正要做仓内文件操作。
---

按顺序执行完成后才回应用户的首句任务。

1. **记录当前分支和 HEAD**：逐条执行 `git branch --show-current` 与 `git rev-parse HEAD`，记录当前分支名和 HEAD hash。不自动切分支。

2. **阅读仓库规则与技术构成（强制）**：按顺序阅读以下三个文件，建立完整的仓库认知：
   - `Read docs/01-rules.md` — AI 工作规则（含第 0 节仓库性质）
   - `Read docs/02-engineering.md` — 工程工作流（分支模型、提交规范、上游同步）
   - `Read docs/03-知识文档使用指南.md` 开头 — 仓库工作复核手册：第 0 节阅读顺序（两档：完整执行档/基础知识档，含任务类型判定表）、第一部分验证命令、心智建设（先验证后阅读）

3. **检查仓库当前状态**：逐条单独执行以下命令（不用 && 或分号组合——组合命令会被 hook 按组合筛选拦截；不用 git 自带条数参数与 head 截断——条数参数会被 hook 拦截，截断丢失证据）：`git status --short`；`git log --oneline`（全量输出；历史过长时落盘后全量读）；`ls -lht <BACKUP_ROOT>/*-auto-*.tar 2>/dev/null`（备份目录以 backup-repo.sh 内 `BACKUP_ROOT` 当次内容为准）。记录 HEAD hash、最新提交标题、最近备份 tar 的时间。

4. **读取会话归档**：从 `tmp/ai-sessions/` 中读取最新 CONTEXT（至少最新一份，必要时向前翻阅更多以获取完整上下文）。提取未决问题和下一步计划。

5. **向用户汇报恢复状态**：报告当前 HEAD、上次会话的关键结论、以及未决项。用户确认后继续执行首句任务。

恢复期间不修改任何文件，仅在用户首句明确要求时才执行文件改动。
