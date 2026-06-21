#!/usr/bin/env bash
# kimi-code PreToolUse hook: 拦 Edit/Write 命中 .kimi-code/skills/**/SKILL.md
# 协议：
#   stdin = JSON（snake_case）：cwd / tool_name / tool_input
#   退出码：0 放行 / 2 阻止（stderr.trim() 作为 reason 给 AI）
# 自门控：cwd 命中本仓库 OR path 命中本仓库 → 检查；都未命中 → exit 0
# 推荐 matcher: ^(Edit|Write)$
#
# 设计：
#   不再要求模型贴"自检字符串"作为放行钥匙（hook 看不到模型回复，仪式无意义）
#   改为对 tool_input 的内容做实质校验：
#     1. Write 模式：frontmatter 必须含 description；目录型 SKILL.md 还必须含 name，扁平型 NN-name.md 由文件名提供 name
#     2. 任何模式：内容含 docs/01-rules.md 第 7.2 节未登记的字母代号 → 拦
#     3. 任何模式：内容含 docs/01-rules.md 第 7.1 节要求用中文完整解释的仪式型（formulaic）词 → 拦
set -u

REPO_MARK="immortalwrt-mt798x-6.6-mtwifi-0621V2"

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

# 自门控：cwd 命中 OR 目标 path 命中仓库标识 → 检查；都未命中 → 放行
in_repo=0
case "$cwd"  in *"$REPO_MARK"*) in_repo=1 ;; esac
case "$path" in *"$REPO_MARK"*) in_repo=1 ;; esac
[ "$in_repo" = "0" ] && exit 0

# 仅命中 .kimi-code/skills/ 下的 skill 文件（目录型 SKILL.md 或扁平型 NN-name.md）
case "$path" in
  *.kimi-code/skills/*SKILL.md|*/.kimi-code/skills/*SKILL.md|*.kimi-code/skills/[0-9][0-9]-*.md|*/.kimi-code/skills/[0-9][0-9]-*.md) ;;
  *) exit 0 ;;
esac

# 例外：naming-discipline 本身就是命名规范的载体；frontmatter 仍校验，但跳过字母代号 + 仪式词字面（literal）扫描
naming_exception=0
case "$path" in
  *naming-discipline/SKILL.md|*05-naming-discipline.md) naming_exception=1 ;;
esac

# 校验 1：Write 全量替换时，frontmatter 必含 description；目录型 SKILL.md 还必须含 name
is_flat_skill=0
case "$path" in
  *.kimi-code/skills/[0-9][0-9]-*.md|*/.kimi-code/skills/[0-9][0-9]-*.md) is_flat_skill=1 ;;
esac

if [ "$tool" = "Write" ]; then
  if [ "$is_flat_skill" = "0" ] && ! printf '%s' "$body" | grep -qE '^name:[[:space:]]*[^[:space:]]'; then
    echo "请补充 name 字段：目录型 SKILL.md frontmatter 缺 name，CLI 启动时会明显报错。" >&2
    exit 2
  fi
  if ! printf '%s' "$body" | grep -qE '^description:[[:space:]]*[^[:space:]]'; then
    echo "请补充 description 字段：SKILL.md frontmatter 缺 description，CLI 启动时会明显报错。" >&2
    exit 2
  fi
fi

[ "$naming_exception" = "1" ] && exit 0

# 校验 2：未写入 docs/01-rules.md 第 7.2 节的字母代号（仅高频字面（literal）pattern，降低误伤）
if printf '%s' "$body" | grep -qE '(\bTurn[0-9]+|\bagent-[0-9]+|阶段 [A-Z一二三四五六七八九十])'; then
  echo "请先登记：SKILL.md 内容含 docs/01-rules.md 第 7.2 节未登记的字母代号（Turn[N] / agent-[N] / 阶段 [字]）。" >&2
  exit 2
fi

# 校验 3：仪式型（formulaic）词
if printf '%s' "$body" | grep -qE '(铁律|黄金法则|三大法则|封盘|决策门槛|决策路径|决策点)'; then
  echo "请改用中文完整解释：SKILL.md 内容含 docs/01-rules.md 第 7.1 节的仪式型（formulaic）词。" >&2
  exit 2
fi

exit 0
