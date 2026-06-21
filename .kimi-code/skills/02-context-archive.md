---
description: 上下文需要压缩 / 长指令 / 多 agent 委派 / 高轮次前，把当前会话核心事实写入 CONTEXT 文件。
type: inline
whenToUse: 收到 system-reminder 含 compaction / context / auto-compact；用户单条指令字数 >200；即将派 ≥2 个子 agent；普通模式每 3 轮一次；复杂模式 ≥5 / ≥10 / ≥15 轮各一次。
---

按顺序完整执行；这是上下文压缩或会话中断后恢复状态的保障。

1. **先暂停当前任务**，压缩完成后再继续推进。

2. **写 `tmp/ai-sessions/CONTEXT-YYYYMMDD-N.md`**（N = 当日第几次，>1000 行就分页加 N+1）。固定 5 节：
   - **当前 HEAD**：commit hash + 分支 + 上次 commit 标题
   - **已做工作**：本次会话的动作清单（按时间序）
   - **未决问题**：用户确认的、AI 推迟的、后续要继续处理的任务或事件
   - **外部约束**：用户原话引用（非标注用语改写为标准用语，技术术语保留）、系统约束、决策来源和依据
   - **下一步计划**：数条可下次执行的计划（next action）

3. **提交到工作区分支**：CONTEXT 文件写入 `tmp/ai-sessions/` 后，默认提交到当前 `tmp/vX.Y-work` 分支。用户明确要求不提交时，才只保留在 `tmp/ai-sessions/` 工作区。

4. **告知用户已写入 CONTEXT 文件**（给出路径），然后继续原任务。

CONTEXT 文件应保留原始判断过程：信息来源、曾被放弃的替代方案、未决问题、当时的思考。不应只记录最终结论，以免后续 AI 误判问题已解决或决策彻底完成。

新 session 启动后的恢复流程见 session-resume skill。
