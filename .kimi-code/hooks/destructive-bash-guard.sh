#!/usr/bin/env bash
# kimi-code PreToolUse hook: 破坏性 Bash 命令前必须已成功执行 backup-repo.sh
# 协议：
#   stdin = JSON（snake_case）：cwd / tool_name / tool_input
#   退出码：0 放行 / 2 阻止（stderr.trim() 作为 reason 给 AI）
# 触发命令：git reset --hard / git rebase / git branch -D / git push --force / git push -f / git tag -d / git filter-branch / rm -rf
# 例外：路径不匹配本仓库 → 放行；命令带 --dry-run / --abort / --continue / --skip → 放行
# 校验：外部备份设备已挂载，且最近 ≤ 5 分钟内 backup-repo.sh 生成了新的备份 tar
# 拒绝级别：必须。不区分指令来源（含用户直接命令）。本仓库已废弃 wip/pre-* tag 快照机制。
set -u

REPO_MARK="0621V2-mt798x-6.6-mtwifi"
BACKUP_DIR="/media/rz/284A-3698/repo-backups"
MOUNT_POINT="/media/rz/284A-3698"
WINDOW_SEC=300

JSON=$(cat)

if command -v jq >/dev/null 2>&1; then
  cwd=$(printf '%s' "$JSON" | jq -r '.cwd // empty' 2>/dev/null)
  cmd=$(printf '%s' "$JSON" | jq -r '.tool_input.command // .tool_input.shell // empty' 2>/dev/null)
  tool=$(printf '%s' "$JSON" | jq -r '.tool_name // empty' 2>/dev/null)
else
  cwd=$(printf '%s' "$JSON" | sed -n 's/.*"cwd"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  c1=$(printf '%s' "$JSON"  | sed -n 's/.*"command"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  c2=$(printf '%s' "$JSON"  | sed -n 's/.*"shell"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  cmd="${c1:-$c2}"
  tool=$(printf '%s' "$JSON" | sed -n 's/.*"tool_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
fi

[ "$tool" = "Bash" ] || exit 0
case "$cwd"  in *"$REPO_MARK"*) ;; *) exit 0 ;; esac

# 拒绝含危险字的命令，但允许 --dry-run / --abort / --continue / --skip
case "$cmd" in
  *--dry-run*|*--abort*|*--continue*|*--skip*) exit 0 ;;
esac

is_destructive=0
# git 破坏性子命令
case "$cmd" in
  *"git reset --hard"*)       is_destructive=1 ;;
  *"git rebase"*)             is_destructive=1 ;;
  *"git branch -D"*)          is_destructive=1 ;;
  *"git push --force"*)       is_destructive=1 ;;
  *"git push -f"*)            is_destructive=1 ;;
  *"git tag -d"*)             is_destructive=1 ;;
  *"git filter-branch"*)      is_destructive=1 ;;
  *"rm -rf"*)                 is_destructive=1 ;;
esac

[ "$is_destructive" = "0" ] && exit 0

# 校验 1：外部备份设备已挂载
if ! mountpoint -q "$MOUNT_POINT"; then
  echo "拒绝执行 destructive 命令：外部备份设备未挂载（$MOUNT_POINT）。按 docs/02-engineering.md 第 1.4 节，破坏性操作前必须成功执行 bash backup-repo.sh 完成外置硬盘备份；无法备份时必须拒绝执行，此拒绝不区分指令来源。" >&2
  exit 2
fi

# 校验 2：最近 WINDOW_SEC 秒内 backup-repo.sh 生成了新的备份 tar
LATEST_TAR=$(ls -t "$BACKUP_DIR"/0621V2-mt798x-6.6-mtwifi-auto-*.tar 2>/dev/null | head -1)
if [ -z "$LATEST_TAR" ]; then
  echo "拒绝执行 destructive 命令：$BACKUP_DIR 中没有任何自动备份 tar。按 docs/02-engineering.md 第 1.4 节，破坏性操作前必须成功执行 bash backup-repo.sh；无法备份时必须拒绝执行，此拒绝不区分指令来源。" >&2
  exit 2
fi
TAR_MTIME=$(stat -c '%Y' "$LATEST_TAR" 2>/dev/null || echo 0)
NOW=$(date +%s)
ELAPSED=$((NOW - TAR_MTIME))
if [ "$ELAPSED" -gt "$WINDOW_SEC" ]; then
  echo "拒绝执行 destructive 命令：最近的备份 tar（$LATEST_TAR）生成于 ${ELAPSED}s 前，超过 ${WINDOW_SEC}s 窗口。请先执行 bash backup-repo.sh 生成新备份；无法备份时必须拒绝执行，此拒绝不区分指令来源。" >&2
  exit 2
fi

exit 0
