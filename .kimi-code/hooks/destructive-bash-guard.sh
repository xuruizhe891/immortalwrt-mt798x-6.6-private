#!/usr/bin/env bash
# kimi-code PreToolUse hook: 破坏性 Bash 命令前必须已创建 wip/pre-* tag
# 协议：
#   stdin = JSON（snake_case）：cwd / tool_name / tool_input
#   退出码：0 放行 / 2 阻止（stderr.trim() 作为 reason 给 AI）
# 触发命令：git reset --hard / git rebase / git branch -D / git push --force / rm -rf
# 例外：路径不匹配本仓库 → 放行；命令带 --dry-run / --abort / --continue / --skip → 放行
# 校验：最近一个 wip/pre-* tag 指向当前 HEAD，且 tag 创建时间距现在 ≤ 5 分钟
set -u

REPO_MARK="immortalwrt-mt798x-6.6-mtwifi-0621V2"
REPO_ROOT="/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2"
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

# 校验 wip/pre-* tag
cd "$REPO_ROOT" || { echo "无法进入仓库根目录" >&2; exit 2; }
HEAD_HASH=$(git rev-parse HEAD 2>/dev/null) || { echo "无法读取 HEAD" >&2; exit 2; }
LATEST_TAG=$(git tag --sort=-creatordate --list 'wip/pre-*' | head -1)
[ -z "$LATEST_TAG" ] && {
  echo "请先打快照 tag：未找到 wip/pre-* tag。按 docs/02-engineering.md 第 1.4 节，破坏性 Bash 前必须先执行。" >&2
  exit 2
}
TAG_HASH=$(git rev-list -n1 "$LATEST_TAG" 2>/dev/null)
[ "$TAG_HASH" != "$HEAD_HASH" ] && {
  echo "请先更新快照 tag：最新 tag $LATEST_TAG 不指向当前 HEAD。" >&2
  exit 2
}
TAG_TIME=$(git log -1 --format='%ct' "$LATEST_TAG" 2>/dev/null)
NOW=$(date +%s)
ELAPSED=$((NOW - TAG_TIME))
[ "$ELAPSED" -gt "$WINDOW_SEC" ] && {
  echo "请重新打 wip/pre-* tag：快照 tag $LATEST_TAG 已超过 ${WINDOW_SEC}s。" >&2
  exit 2
}

exit 0
