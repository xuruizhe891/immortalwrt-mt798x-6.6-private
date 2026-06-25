---
description: 新 session 启动后用户首句是任务指令时，立即执行上下文恢复 3 步，不待用户额外提示。
type: inline
whenToUse: 新 session 启动后用户首句直接给指令 / 提到具体路径 / 提到 commit hash / 提到本仓 / 含「检查」「继续」「还原」「记忆」「恢复」字面（literal）；或本会话至今没读过 docs/01-rules.md 而正要做仓内文件操作。
---

按顺序执行完成后才回应用户的首句任务。

1. **记录当前分支和 HEAD**：先执行 `git branch --show-current && git rev-parse HEAD`，记录当前分支名和 HEAD hash。**不要自动切分支**。然后 **读规则全文**：`Read docs/01-rules.md`（≤200 行，全读）。读完知道当前规则边界。

2. **检查仓库当前状态**：`git status --short && git log --oneline -10 && git tag --sort=-creatordate | head -5`。把 HEAD hash + 上次 commit 标题 + 最新 wip/pre-* tag 记到当前上下文。

3. **读取最新会话归档**：`ls tmp/ai-sessions/CONTEXT-*.md | sort | tail -1` 找最新 CONTEXT，`Read` 全文。重点提取「未决问题」和「下一步计划」。

4. **回应用户首句前**先报告本仓 HEAD + 上次会话最后做了什么 + 是否有未决项。这样用户能立刻判断恢复的状态是否正确。

只读 docs/01-rules.md 和最新 CONTEXT 作为恢复依据。读完先汇报状态，改文件需用户首句明确要求。
