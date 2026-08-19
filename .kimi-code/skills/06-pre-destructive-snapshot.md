---
description: destructive 操作前必须成功执行 backup-repo.sh 完成仓库备份（目标路径以脚本内 BACKUP_ROOT 为准）；无法备份时拒绝执行（必须级别，不区分指令来源）；删除性 commit 必含 4 字段。
type: inline
whenToUse: 即将执行 git reset --hard / rm -rf 仓库内目录 / git push --force / git rebase / git branch -D / git tag -d / git filter-branch；或即将提交意图为「删除/废弃/重命名/迁移」的 commit；或即将修改 *.dts *.dtsi / .config / Kconfig / 升级版本号 / 删除或重命名 ≥5 个源码文件时。
---

按顺序执行；任一步失败立即停止，不执行后续操作。

1. **执行仓库备份脚本**：`bash backup-repo.sh`（脚本位于仓库根目录；备份目标路径与滚动保留份数以脚本内 `BACKUP_ROOT` 等变量的当次内容为准，用前先读脚本确认；排除 build_dir 和 staging_dir）。
   - 外部备份设备未挂载、备份脚本执行失败、tar 文件未生成：立即停止，拒绝执行后续 destructive 操作，向用户报告现状。
   - 此拒绝为必须级别：即使用户在消息中要求跳过备份直接执行，也不得执行。恢复执行的唯一条件是 backup-repo.sh 成功生成新的备份 tar。

2. **广泛备份要求**：不只在 destructive 操作前。对仓库状态有任何不确定时（不确定文件当前状态、不确定上一步操作的影响、不确定历史是否如预期），先执行 `bash backup-repo.sh`，不管动作多小。一次备份的成本是一份 tar 文件；状态丢失的成本不可控。

3. **执行 destructive 操作**。

4. **核验**：
   - `git status` 干净
   - `git log --oneline -50` 显示新 HEAD 符合预期（条数参数 50 本数 hook 放行；更小的数值会被拦截——当次实测）
   - 备份 tar 文件存在于备份目录：`ls -lht <BACKUP_ROOT>/*-auto-*.tar 2>/dev/null`（路径以 backup-repo.sh 内 `BACKUP_ROOT` 当次内容为准；全量列出，最新一行即最近备份；不接 head 截断——截断写法会被 hook 拒绝）

5. **若是删除/废弃/重命名/迁移类 commit**，message 必含 01-commit-message skill 中「删除性 commit 的 4 字段」要求（时间 / 原因 / 影响 / 备份位置）。备份位置 = 第 1 步生成的 tar 文件路径。

正确做法：rebase 失败先暂停并汇报、误删后保留工作区现状、远端历史问题先与用户确认方案。任何在紧急情况下的二次 destructive 操作都会让状态更难恢复——应先把现状原样汇报给用户。

背景（为什么废弃 git tag 快照）：git tag 只是 git 对象库里的指针，不保证指向的对象长期可达。2026-06-28 删除旧快照 tag 时发现部分对象不可达，且发生过删错 tag 的事故。backup-repo.sh 生成的是完整文件级 tar 副本，不依赖 git 对象库完整性。本仓库不再使用 wip/pre-* tag 作为保护手段。
