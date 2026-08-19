---
description: 仓库与上游单向 pull-only 关系；冲突由用户主导审查，AI 只从上游拉取，把冲突选择决定权交给用户。
type: inline
whenToUse: 用户消息含「拉上游」「同步 origin」「merge upstream」「pull origin」；即将执行 git fetch origin / git pull / git merge origin/<branch> / git rebase origin/<branch>；或即将执行任何 git push（含 push origin / push --force / push 标签）时。
---

1. **只从上游拉取**：本仓库是 fork，主分支与上游 `https://github.com/padavanonly/immortalwrt-mt798x-6.6.git` 单向 pull-only（详见 `docs/02-engineering.md` 第 1.3 节）。本地 commit 保留在本地；要把改动给别人看，用 patch / tar / 其他分支。

2. **同步前执行备份**：`bash backup-repo.sh`，确认生成新备份 tar（备份目标路径口径见 06-pre-destructive-snapshot）。

3. **列冲突清单交给用户主导审查**：
   - `git fetch origin`（取最新但不 merge）
   - `git log --oneline HEAD..origin/mt798x-mt799x-6.6-mtwifi`（看上游新 commit）
   - `git diff --name-only HEAD origin/mt798x-mt799x-6.6-mtwifi`（差异文件清单）
   - 把清单原样展示给用户，标出与 `docs/02-engineering.md` 第 6 节「受保护文件清单」相交的项

4. **AI 把冲突选择决定权交给用户**：
   - 不用 `git checkout --theirs` / `--ours` 自动选边
   - 冲突全部解决后再 `git commit`
   - 每个冲突 hunk 由用户确认取舍，然后 AI 再 `git add`

5. **合并完成后核验**：先 `git merge-base HEAD origin/mt798x-mt799x-6.6-mtwifi` 取合并基点，再对受保护文件清单的每一项执行 `git diff <基点hash> -- <file>` 看是否被意外覆盖（基点口径覆盖合并引入的全部提交；`HEAD~1` 只在合并产生单笔提交时正确）；有覆盖立刻汇报。

冲突中若遇到工具/AI 觉得"显然该这样选"的情况——那正是最容易出错的时候。应暂停，原样询问用户。
