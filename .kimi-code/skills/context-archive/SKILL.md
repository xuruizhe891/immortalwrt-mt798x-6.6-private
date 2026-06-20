---
name: context-archive
description: 上下文压缩 / 长指令 / 多 agent 派单 / 高轮次前，把当前会话核心事实写入 CONTEXT 文件。
type: inline
whenToUse: 收到 system-reminder 含 compaction / context / auto-compact；用户单条指令字数 >200；即将派 ≥2 个子 agent；上下文利用率达到 50% / 65% / 75% 任一阈值；普通模式每 3 轮一次；复杂模式 ≥10 / ≥15 / ≥25 轮各一次。
---

按顺序完整执行；这是上下文压缩或 session 中断后恢复状态的保障。

1. **先停下当前任务**，压缩完成后再继续推进。

2. **写 `tmp/ai-sessions/CONTEXT-YYYYMMDD-N.md`**（N = 当日第几次，>1000 行就分页加 N+1）。固定 5 节：
   - **当前 HEAD**：commit hash + 分支 + 上次 commit 标题
   - **已做工作**：本次会话的关键动作清单（按时间序）
   - **未决问题**：用户确认的、AI 推迟的、后续要继续的
   - **外部约束**：用户原话引用、系统约束、决策依据
   - **下一步计划**：3-5 条可执行的 next action

3. **保留在工作区**：CONTEXT 文件留在 `tmp/ai-sessions/` 即可。如果用户要求写入 git，用 `tmp/vX.Y-work` 分支或本地 tag。

4. **告知用户已写入 CONTEXT 文件**（给出路径），然后继续原任务。

不把 CONTEXT 写成"打磨过的总结"——保留犹豫、来源、被推翻的方案、第一人称思考流。新 session 启动后的 AI 看打磨过的结论会以为问题已解决。

新 session 启动后的恢复流程见 session-resume skill。
