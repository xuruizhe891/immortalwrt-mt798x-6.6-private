---
name: delegate-to-agent
description: 大批量文件操作（读/写/跨文件修改/git commit）类全流程任务，派多个子agent执行具体变更；当前助手仅承担规划、监督与执行复核。任务 prompt 须含4个强制字段。
type: inline
whenToUse: 当前任务即将出现：出现以下任一情况：单次 Edit/Write 累计 >30 行；单次读取 ≥3 个独立文件；单文件 >1000 行或 >100 KiB；写入跨 ≥2 个文件；任务需经「读→改→验证→commit」多个步骤；或需子agent删文件/改文件名/批量处理文件。
---

当前助手不把上下文消耗在阅读大型文本或代码类工作上（除非需要当前助手自主操作以保证质量）；使用 explore（只读）/ coder（写）/ plan（设计）三类子agent。

**并发上限：最多3个子 agent 同时运行**（任务庞大时降到2个）。超过3个并发子 agent 将难以监督每个子 agent 的执行质量，须暂停并重新规划任务优先级。

**任务 prompt 须含4个强制字段**：

1. **仓库根 + HEAD**：让子agent自启动即明确所在位置与当前 HEAD 是哪个 commit。
2. **具体任务**：用文件路径、行号、命令字面量描述（literal），不让子agent猜测。
3. **边界**：是否允许 merge main、是否允许改 docs/01-rules.md、只读/可写、是否允许 git commit、是否允许安装依赖软件包。
4. **返回格式**：分支名 + commit hash + 摘要 ≤10 行 + 所有值得注意的信息。

**委派子agent 做删除 / 重命名 / 批量操作前**，当前助手必须先在主上下文执行这 3 步并把结果说明给子 agent：

- `git ls-files <path>` 列出被 git 追踪的子文件
- `du -sh <path>/*` 列出实际占用
- `cat .gitignore` 查看忽略规则

不让子 agent 自己查这三步——子agent的 context里可能没有当前助手看到的事实。

**当前助手仅承担规划、监督与执行复核，同时须避免以下情况**：

- 让一个子 agent 同时只做读取 + 写 + 验证 + commit（拆分为多个）
- 在主上下文先做三轮搜索式阅读再决定委派（可以先派一个 explore子agent了解具体情况）
