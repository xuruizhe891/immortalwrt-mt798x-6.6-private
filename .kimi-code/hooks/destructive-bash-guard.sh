#!/usr/bin/env bash
# kimi-code PreToolUse hook: 拦高危 Bash 命令；要求最近 5 分钟内有 wip/pre-* tag
# 协议同 skill-edit-guard.sh
# 推荐 matcher: ^Bash$
# 时间窗判定：取 .git/refs/tags/wip/pre-* 文件 mtime（loose ref）的最大值
#              packed 的旧 tag 用 commit 时间兜底（基本都老于 5 分钟，不会误放行）
set -u

REPO_MARK="mt798x-6.6-mtwifi-new"
REPO_ROOT="/mnt/sda2/home/rz/mt798x-6.6-mtwifi-new"
WINDOW_SEC=300

JSON=$(cat)

if command -v jq >/dev/null 2>&1; then
  cwd=$(printf '%s' "$JSON" | jq -r '.cwd // empty' 2>/dev/null)
  cmd=$(printf '%s' "$JSON" | jq -r '.tool_input.command // empty' 2>/dev/null)
else
  cwd=$(printf '%s' "$JSON" | sed -n 's/.*"cwd"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  cmd=$(printf '%s' "$JSON" | sed -n 's/.*"command"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
fi

# 自门控：cwd 命中 OR command 串内出现仓库标识 → 视为针对本仓库；都不命中 → 放行
in_repo=0
case "$cwd" in *"$REPO_MARK"*) in_repo=1 ;; esac
case "$cmd" in *"$REPO_MARK"*) in_repo=1 ;; esac
[ "$in_repo" = "0" ] && exit 0

# tag 目录：cwd 在仓库内时用 cwd，否则用绝对仓库根（覆盖"用户在 /home/rz 调命令针对仓库"场景）
case "$cwd" in
  *"$REPO_MARK"*) tag_base="$cwd" ;;
  *) tag_base="$REPO_ROOT" ;;
esac

# 检查命令是否高危
is_destructive=0
case "$cmd" in
  *"git filter-branch"*) is_destructive=1 ;;
  *"git push"*"--force"*|*"git push"*" -f"*) is_destructive=1 ;;
  *"git reset"*"--hard"*) is_destructive=1 ;;
  *"git branch"*" -D"*) is_destructive=1 ;;
  *"git tag"*" -d"*) is_destructive=1 ;;
esac
# rm -rf：仅当紧跟行首/分隔符
case "$cmd" in
  "rm -rf "*|*"; rm -rf "*|*"&& rm -rf "*|*"|| rm -rf "*|*"| rm -rf "*) is_destructive=1 ;;
esac

[ "$is_destructive" = "0" ] && exit 0

# 高危命令 → 检查 wip/pre-* tag mtime
TAG_DIR="$tag_base/.git/refs/tags/wip"
latest_mtime=0
if [ -d "$TAG_DIR" ]; then
  for f in $(find "$TAG_DIR" -type f -name 'pre-*' 2>/dev/null); do
    m=$(stat -c %Y "$f" 2>/dev/null || echo 0)
    [ "$m" -gt "$latest_mtime" ] && latest_mtime=$m
  done
fi

now=$(date +%s)
elapsed=$((now - latest_mtime))

if [ "$latest_mtime" -gt 0 ] && [ "$elapsed" -le "$WINDOW_SEC" ]; then
  exit 0  # 5 分钟内有 tag，放行
fi

# 拒绝
mins_ago=$((elapsed / 60))
[ "$latest_mtime" = "0" ] && mins_ago="∞"
cat >&2 <<EOF
拦截：高危命令需要 5 分钟内有 wip/pre-* tag 备份。最近 tag 距今 $mins_ago 分钟。

按 docs/01-rules.md §2 第 2 条 + .kimi-code/skills/pre-destructive-snapshot/SKILL.md：
1. git tag wip/pre-<topic>-\$(date +%Y%m%d-%H%M%S) HEAD
2. tar -czf ~/桌面/repo-bk-\$(date +%Y%m%d-%H%M%S).tgz -C <repo父目录> <repo名>
3. 再重试本命令
EOF
exit 2
