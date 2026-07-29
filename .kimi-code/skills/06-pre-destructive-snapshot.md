---
description: destructive 操作前先执行备份脚本 + tag 快照 + 外置硬盘备份；删除性 commit 必含 4 字段。
type: inline
whenToUse: 即将执行 git reset --hard / rm -rf 仓库内目录 / git push --force / git rebase / git branch -D / git tag -d / git filter-branch；或即将提交意图为「删除/废弃/重命名/迁移」的 commit；或即将修改 *.dts *.dtsi / .config / Kconfig / 升级版本号 / 删除或重命名 ≥5 个源码文件时。
---

按顺序执行；任一步失败或边界模糊应暂停并询问用户。

1. **执行仓库备份脚本**：`bash backup-repo.sh`（脚本位于仓库根目录，备份到外置硬盘 `/media/rz/284A-3698/repo-backups/`，排除 build_dir 和 staging_dir，保留最近 48 份自动备份）。确认备份 tar 文件生成成功后再继续。

2. **创建可恢复 tag**：`git tag wip/pre-<topic>-$(date +%Y%m%d-%H%M%S) HEAD`

3. **仓库外双备份**：
   - 普通 destructive 操作：先创建不压缩 tar 归档，只排除 `build_dir/`、`staging_dir/` 等体积很大的编译缓存；`bin/`、`tmp/`、`logs/` 要进入备份，因为这些目录可能保存固件产物、日常过程记录、上下文和排错日志：
     `tar --exclude='<repo名>/build_dir' --exclude='<repo名>/staging_dir' -cf ~/桌面/repo-bk-$(date +%Y%m%d-%H%M%S).tar -C <repo父目录> <repo名>`
   - 编译固件前、重大仓库变动前、Git 历史修复前：同样使用上面的不压缩 tar 归档，并把这份 tar 复制到外置硬盘；外置硬盘路径不确定时先 `lsblk -f` / `df -h` 确认挂载点，不要猜路径。
   - 如果备份命令失败、外置硬盘不可写、空间不足或路径不确定，暂停并向用户汇报，不继续执行后续高风险操作。

4. **执行 destructive 操作**。

5. **核验**：
   - `git status` 干净
   - `git log --oneline -5` 显示新 HEAD 符合预期
   - 第 2 步的 tag 仍指向旧 HEAD

6. **若是删除/废弃/重命名/迁移类 commit**，message 必含 commit-message skill 中「删除性 commit 的 4 字段」要求（时间 / 原因 / 影响 / 备份位置）。备份位置 = 第 2 步 tag 名或第 3 步 tar 路径。

正确做法：rebase 失败先暂停并汇报、误删后保留工作区现状、远端历史问题先与用户确认方案。任何在紧急情况下的二次 destructive 操作都会让状态更难恢复——应先把现状原样汇报给用户。
