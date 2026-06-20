#!/usr/bin/env bash
# kimi-code PreToolUse hook: 拦 Edit/Write 命中 .kimi-code/skills/**/SKILL.md
# 协议：
#   stdin = JSON（snake_case）：cwd / tool_name / tool_input
#   退出码：0 放行 / 2 阻止（stderr.trim() 作为 reason 给 AI）
# 自门控：cwd 不在本仓库 AND path 不命中 → exit 0
# 推荐 matcher: ^(Edit|Write)$
#
# 设计：
#   不再要求模型贴"自检字符串"作为放行钥匙（hook 看不到模型回复，仪式无意义）
#   改为对 tool_input 的内容做实质校验：
#     1. Write 模式：frontmatter 必须含 name 和 description（否则启动 fail-loud）
#     2. 任何模式：内容含 docs/01-rules.md §5 黑名单字母代号 → 拦
#     3. 任何模式：内容含 docs/01-rules.md §2 第 5 条仪式型词 → 拦
set -u

REPO_MARK="mt798x-6.6-mtwifi-new"

JSON=$(cat)

if command -v jq >/dev/null 2>&1; then
  cwd=$(printf '%s' "$JSON" | jq -r '.cwd // empty' 2>/dev/null)
  path=$(printf '%s' "$JSON" | jq -r '.tool_input.path // .tool_input.file_path // empty' 2>/dev/null)
  tool=$(printf '%s' "$JSON" | jq -r '.tool_name // empty' 2>/dev/null)
  body=$(printf '%s' "$JSON" | jq -r '.tool_input.content // .tool_input.new_string // empty' 2>/dev/null)
else
  cwd=$(printf '%s' "$JSON"  | sed -n 's/.*"cwd"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  p1=$(printf '%s' "$JSON"   | sed -n 's/.*"path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  p2=$(printf '%s' "$JSON"   | sed -n 's/.*"file_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  path="${p1:-$p2}"
  tool=$(printf '%s' "$JSON" | sed -n 's/.*"tool_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  body=""
fi

# 自门控：cwd 命中 OR 目标 path 命中仓库标识 → 检查；都不命中 → 放行
in_repo=0
case "$cwd"  in *"$REPO_MARK"*) in_repo=1 ;; esac
case "$path" in *"$REPO_MARK"*) in_repo=1 ;; esac
[ "$in_repo" = "0" ] && exit 0

# 仅命中 .kimi-code/skills/**/SKILL.md
case "$path" in
  *.kimi-code/skills/*SKILL.md|*/.kimi-code/skills/*SKILL.md) ;;
  *) exit 0 ;;
esac

# 例外：naming-discipline 本身就是禁用清单的载体；frontmatter 仍校验，但跳过黑名单 + 仪式词字面扫描
naming_exception=0
case "$path" in
  *naming-discipline/SKILL.md) naming_exception=1 ;;
esac

# 校验 1：Write 全量替换时，frontmatter 必含 name 和 description
if [ "$tool" = "Write" ]; then
  if ! printf '%s' "$body" | grep -qE '^name:[[:space:]]*[^[:space:]]'; then
    echo "拦截：SKILL.md frontmatter 缺 name 字段，CLI 启动会 fail-loud。" >&2
    exit 2
  fi
  if ! printf '%s' "$body" | grep -qE '^description:[[:space:]]*[^[:space:]]'; then
    echo "拦截：SKILL.md frontmatter 缺 description 字段，CLI 启动会 fail-loud。" >&2
    exit 2
  fi
fi

[ "$naming_exception" = "1" ] && exit 0

# 校验 2：字母代号黑名单（仅高频字面 pattern，避免误伤）
if printf '%s' "$body" | grep -qE '(\bTurn[0-9]+|\bagent-[0-9]+|阶段 [A-Z一二三四五六七八九十])'; then
  echo "拦截：SKILL.md 内容含 docs/01-rules.md §5 黑名单的字母代号（Turn[N] / agent-[N] / 阶段 [字]）。" >&2
  exit 2
fi

# 校验 3：仪式型词
if printf '%s' "$body" | grep -qE '(铁律|黄金法则|三大法则|封盘|决策门槛|决策路径|决策点)'; then
  echo "拦截：SKILL.md 内容含 docs/01-rules.md §2 第 5 条禁用的仪式型词。" >&2
  exit 2
fi

exit 0
