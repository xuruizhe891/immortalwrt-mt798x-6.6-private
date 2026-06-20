---
name: naming-discipline
description: 即将写 commit message / docs / SKILL.md / hook stderr 字符串前，对照 docs/01-rules.md §5 黑名单与 §2 第 5 条仪式词清单自检。
type: inline
whenToUse: 即将 git commit / 写 docs/*.md / 写 .kimi-code/**/SKILL.md / 改 .kimi-code/hooks/*.sh 内 stderr 字符串 / 在回复正文中给某事物起编号或代号。
---

写之前对照下面两条清单逐字面值扫一遍。命中 → 改；不要把"已经写了再改"当例外。

**禁用字母+数字代号**（docs/01-rules.md §5 黑名单的字面 pattern）：

- `Turn[N]` `agent-[N]`
- 中文「阶段」+ 字母或一二三四五等顺序词
- `U[N]` `Q[N]` `S[N]` `R[N]` `M[NN]` `H[NNN]` `P[N]` `B[NN]` 这种"字母+数字"组合
- 自造的两层编号体系（M 开头三位、H 开头三位、P 开头一位 + 小数 等）
- 风险编号、规范编号、事故编号一律不用字母+数字代号

**禁用仪式型词**（docs/01-rules.md §2 第 5 条）：

- `铁律` `黄金法则` `三大法则` `N 句话总结` `封盘`
- `决策点` `决策路径` `决策门槛`

**真要新编号** → 先把定义和用途写进 docs/01-rules.md §5 白名单，再使用。当前白名单只有 3 项：`wip/pre-*` git tag / `local/v*` git tag / `mt798x-mt799x-6.6-mtwifi` 上游分支名。

**自检顺序**：

1. 写完文本 / 命令字符串 后，先 `grep -nE` 扫一下文本中是否有上述 pattern
2. 命中即改写为字面动作或人话——用具体动词或路径替代代号，用具体约束替代仪式词
3. 改完再回头读一遍；AI 的初稿往往在不察觉时写了简写

不创造新代号。要新名字，先在 docs/01-rules.md §5 登记。
