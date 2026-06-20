---
name: session-resume
description: 新 session 启动后用户首句不是问候时，立即跑失忆恢复 3 步，不等用户提示。
type: inline
whenToUse: 新 session 启动后用户首句直接给指令 / 提到具体路径 / 提到 commit hash / 提到本仓 / 含「检查」「继续」「还原」「记忆」「恢复」字面；或本会话至今没读过 docs/01-rules.md 而正要做仓内文件操作。
---

按顺序跑完才回应用户的首句任务。

1. **切到 draft 分支**：`git checkout draft/mt798x-local-work`（主线 `mt798x-mt799x-6.6-mtwifi` 是纯净上游，无 docs/ 目录，必须先切）。然后 **读规则全文**：`Read docs/01-rules.md`（≤200 行，全读）。读完知道当前规则边界。

2. **看仓库当前状态**：`git status --short && git log --oneline -10 && git tag --sort=-creatordate | head -5`。把 HEAD hash + 上次 commit 标题 + 最新 wip/pre-* tag 记到工作记忆。

3. **读最新会话归档**：`ls docs/archive/CONTEXT-*.md | sort | tail -1` 找最新 CONTEXT，`Read` 全文。重点抓 5 节中「未决问题」和「下一步计划」。

4. **回应用户首句前**先报告本仓 HEAD + 上次会话最后做了什么 + 是否有未决项。这样用户能立刻判断你恢复的状态对不对。

不读其他规则文档；docs/01-rules.md + 最新 CONTEXT 是恢复全部依据。读完不主动改任何文件——除非用户首句明确要改。
