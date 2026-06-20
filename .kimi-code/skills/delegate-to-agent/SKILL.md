---
name: delegate-to-agent
description: 大批量读 / 写 / 跨文件改 / 全链路任务委派给子 agent，当前助手只做编排。任务 prompt 必含 4 字段。
type: inline
whenToUse: 当前任务即将出现：单次 Edit/Write 累计 >30 行；单次任务读 ≥3 个独立文件；单文件 >1000 行或 >100 KiB；任务跨 ≥2 个文件写入;任务含「读→改→验证→commit」全链路；或委派给子 agent 做删除/重命名/批量操作时。
---

当前助手不把 context 消耗在批量细节上；用 explore（只读）/ coder（写）/ plan（设计）三类子 agent。

**并发上限：≤3 个子 agent 同时运行**（任务庞大时降到 ≤2）。一次委派超过 3 个 = 当前助手已用委派代替思考，应暂停并重新排列优先级。

**任务 prompt 必含 4 字段**：

1. **仓库根 + HEAD**：让子 agent 一开始就知道所在位置、HEAD 是哪个 commit。
2. **具体任务**：用文件路径、行号、命令字面量描述，不让子 agent 猜测。
3. **边界**：是否允许 merge main、是否允许改 docs/01-rules.md、只读 / 可写、是否允许 git commit、是否允许装包。
4. **返回格式**：分支名 + commit hash + 摘要 ≤10 行 + 风险点。

**委派 agent 做删除 / 重命名 / 批量操作前**，当前助手必须先在主上下文执行这 3 步并把结果**说明**给子 agent：

- `git ls-files <path>` 列出被 git 追踪的子文件
- `du -sh <path>/*` 列出实际占用
- `cat .gitignore` 查看忽略规则

不让子 agent 自己查这三步——子 agent 的 context 里可能没有当前助手看到的事实。

**当前助手只做编排，避免以下情况**：

- 委派完 agent 又自己 Read/Grep 验证一遍（浪费 context）
- 让一个子 agent 同时只做读取 + 写 + 验证 + commit（拆分为多个）
- 在主上下文先做三轮搜索式阅读再决定委派（先委派一个 explore agent 了解情况）
