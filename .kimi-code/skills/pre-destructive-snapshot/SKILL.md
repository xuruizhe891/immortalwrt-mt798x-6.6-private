---
name: pre-destructive-snapshot
description: destructive 操作前先做可恢复双备份；删除性 commit 必含 4 字段。
type: inline
whenToUse: 即将执行 git reset --hard / rm -rf 仓库内目录 / git push --force / git rebase / git branch -D / git tag -d / git filter-branch；或即将提交意图为「删除/废弃/重命名/迁移」的 commit；或即将修改 *.dts *.dtsi / .config / Kconfig / 升级版本号 / 删除或重命名 ≥5 个源码文件时。
---

按顺序执行；任一步失败或边界模糊立刻停下问用户。**不要用第二个 destructive 命令补救第一个的失败**。

1. **打可恢复 tag**：`git tag wip/pre-<topic>-$(date +%Y%m%d-%H%M%S) HEAD`

2. **仓库外双备份**：`tar -czf ~/桌面/repo-bk-$(date +%Y%m%d-%H%M%S).tgz -C <repo父目录> <repo名>`

3. **执行 destructive 操作**。

4. **核验**：
   - `git status` 干净
   - `git log --oneline -5` 显示新 HEAD 符合预期
   - 第 1 步的 tag 仍指向旧 HEAD

5. **若是删除/废弃/重命名/迁移类 commit**，message 必含 commit-message skill 中「删除性 commit 的 4 字段」要求（时间 / 原因 / 影响 / 备份位置）。备份位置 = 第 1 步 tag 名或第 2 步 tar 路径。

避免：rebase 失败立刻 `git reset --hard ORIG_HEAD`、误删后 `git checkout -- .` 想找回未 add 的文件、用 `git push --force` 修远端历史。三种都会让状态进一步不可恢复——停下，把现状原样汇报给用户。
