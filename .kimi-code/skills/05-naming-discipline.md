---
description: 即将写 commit message / docs / SKILL.md / hook stderr 字符串前，对照 docs/01-rules.md 第 7 节沟通与命名规范自检。
type: inline
whenToUse: 即将 git commit / 写 docs/*.md / 写 .kimi-code/**/SKILL.md / 改 .kimi-code/hooks/*.sh 内 stderr 字符串 / 在回复正文中给某事物起编号或代号。
---

写之前对照 docs/01-rules.md 第 7 节逐字检查。每次都要检查，不能因为之前改过就跳过。

**命名用具体动词和直接描述**（docs/01-rules.md 第 7.2 节）：

给事物起名时，用「具体动词 + 具体对象」或直接描述事实。例如 "TL-7DR7230 LED 配置" 而非 "L1 问题"，"上下文压缩前备份" 而非 "阶段 A 存档"。

如果发现文本中出现了自造的字母+数字组合（如 `Turn[N]`、`agent-[N]`、`U[N]`、`Q[N]`、`M[NN]` 等），替换为对应的中文描述。

**文本中避免特殊格式字符**：

文档和提交信息中不使用 emoji（如 ✅ ❌ ⚠️ ✗ ✓）、不使用 `§` 等特殊排版符号。用中文文字表述状态和结论。

**回复用完整中文句子解释**（docs/01-rules.md 第 7.1 节）：

每个操作和结论都用完整的中文句子说明做了什么、为什么、影响范围。不写口号式短句或笼统总结。

**新编号需先登记**（docs/01-rules.md 第 7.2 节）：

确实需要引入新编号或代号时，先把定义和用途写进 docs/01-rules.md 第 7.2 节已登记合法代号表，登记后再使用。

当前已登记的代号：`wip/pre-*` git tag / `local/v*` git tag / `mt798x-mt799x-6.6-mtwifi` 上游分支名 / `ECR-vx.x-xxx` 设备适配变更记录编号。

新名字先在 docs/01-rules.md 第 7.2 节登记，登记后再使用。
