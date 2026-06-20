---
name: upstream-pull-only
description: 仓库与上游单向 pull-only 关系；冲突由用户主审，AI 永不自决切边，永不 push origin。
type: inline
whenToUse: 用户消息含「拉上游」「同步 origin」「merge upstream」「pull origin」；即将执行 git fetch origin / git pull / git merge origin/<branch> / git rebase origin/<branch>；或即将执行任何 git push（含 push origin / push --force / push 标签）时。
---

1. **永不 push origin**：本仓库是 fork，主分支与上游 `https://github.com/padavanonly/immortalwrt-mt798x-6.6.git` 单向 pull-only（详见 `docs/04-upstream-sync.md`）。即使本地有 commit，禁止 `git push origin` / `git push --force` / `git push --tags`。要把改动给别人看，用 patch / tar / 其他分支。

2. **同步前打锚点**：`git tag wip/pre-upstream-merge-$(date +%Y%m%d-%H%M%S) HEAD`。

3. **列冲突清单交用户主审**：
   - `git fetch origin`（取最新但不 merge）
   - `git log --oneline HEAD..origin/mt798x-mt799x-6.6-mtwifi`（看上游新 commit）
   - `git diff --name-only HEAD origin/mt798x-mt799x-6.6-mtwifi`（差异文件清单）
   - 把清单原样贴给用户，标出与 `docs/04-upstream-sync.md` 的「受保护文件清单」节相交的项

4. **AI 永不自决冲突切边**：
   - 禁用 `git checkout --theirs` / `--ours` 自动选边
   - 禁止在冲突未解时 `git commit`
   - 每个冲突 hunk 由用户拍板取舍后再 `git add`

5. **合并完成后核验**：受保护文件清单的每一项对照 `git diff HEAD~1 -- <file>` 看是否被意外覆盖；有覆盖立刻汇报。

冲突中若遇到工具/AI 觉得"显然该这样选"的情况——那正是最容易出错的时候。停下，原样问用户。
