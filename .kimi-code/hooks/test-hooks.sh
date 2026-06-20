#!/usr/bin/env bash
# 验证两个 hook 脚本的协议正确性（无 kimi-code 运行时依赖）
set -u
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$SCRIPT_DIR/../.." && pwd)"

PASS=0
FAIL=0

run() {
  local name="$1"; shift
  local hook="$1"; shift
  local stdin_json="$1"; shift
  local expected_exit="$1"; shift
  local expected_reason_substr="$1"; shift

  local err exit_code
  err=$(printf '%s' "$stdin_json" | "$hook" 2>&1 >/dev/null)
  exit_code=$?

  if [ "$exit_code" != "$expected_exit" ]; then
    echo "[FAIL] $name: 期望 exit=$expected_exit 实际 exit=$exit_code"
    FAIL=$((FAIL+1))
    return
  fi

  if [ -n "$expected_reason_substr" ] && ! printf '%s' "$err" | grep -q "$expected_reason_substr"; then
    echo "[FAIL] $name: 期望 stderr 含 \"$expected_reason_substr\" 实际无"
    FAIL=$((FAIL+1))
    return
  fi

  echo "[PASS] $name"
  PASS=$((PASS+1))
}

# === skill-edit-guard.sh（内容校验版） ===
H="$REPO/.kimi-code/hooks/skill-edit-guard.sh"

run "skill-guard: cwd 非本仓库 + path 不含仓库标识 → 放行" "$H" \
  '{"hook_event_name":"PreToolUse","cwd":"/tmp","tool_name":"Edit","tool_input":{"path":"/tmp/.kimi-code/skills/foo/SKILL.md"}}' \
  0 ""

run "skill-guard: 普通文件放行" "$H" \
  '{"hook_event_name":"PreToolUse","cwd":"'$REPO'","tool_name":"Edit","tool_input":{"path":"docs/00-README.md"}}' \
  0 ""

run "skill-guard: cwd 外部 + path 不含仓库标识 → 放行" "$H" \
  '{"hook_event_name":"PreToolUse","cwd":"/home/rz","tool_name":"Edit","tool_input":{"path":"/tmp/foo.md"}}' \
  0 ""

# Write 校验 1：frontmatter 缺 name → 拦
run "skill-guard: Write SKILL.md 缺 name → 拦" "$H" \
  '{"hook_event_name":"PreToolUse","cwd":"'$REPO'","tool_name":"Write","tool_input":{"path":"'$REPO'/.kimi-code/skills/foo/SKILL.md","content":"---\ndescription: x\n---\n正文"}}' \
  2 "缺 name"

# Write 校验 1：frontmatter 缺 description → 拦
run "skill-guard: Write SKILL.md 缺 description → 拦" "$H" \
  '{"hook_event_name":"PreToolUse","cwd":"'$REPO'","tool_name":"Write","tool_input":{"path":"'$REPO'/.kimi-code/skills/foo/SKILL.md","content":"---\nname: foo\n---\n正文"}}' \
  2 "缺 description"

# Write 校验 1：合法 frontmatter → 放行
run "skill-guard: Write SKILL.md 合法 frontmatter → 放行" "$H" \
  '{"hook_event_name":"PreToolUse","cwd":"'$REPO'","tool_name":"Write","tool_input":{"path":"'$REPO'/.kimi-code/skills/foo/SKILL.md","content":"---\nname: foo\ndescription: x\n---\n正文"}}' \
  0 ""

# 校验 2：字母代号拦截
run "skill-guard: content 含 Turn99 → 拦" "$H" \
  '{"hook_event_name":"PreToolUse","cwd":"'$REPO'","tool_name":"Write","tool_input":{"path":"'$REPO'/.kimi-code/skills/foo/SKILL.md","content":"---\nname: foo\ndescription: x\n---\nTurn99 干了 X"}}' \
  2 "字母代号"

run "skill-guard: content 含 agent-7 → 拦" "$H" \
  '{"hook_event_name":"PreToolUse","cwd":"'$REPO'","tool_name":"Edit","tool_input":{"path":"'$REPO'/.kimi-code/skills/foo/SKILL.md","new_string":"派 agent-7 做 X"}}' \
  2 "字母代号"

# 校验 3：仪式词拦截
run "skill-guard: content 含仪式词 → 拦" "$H" \
  '{"hook_event_name":"PreToolUse","cwd":"'$REPO'","tool_name":"Edit","tool_input":{"path":"'$REPO'/.kimi-code/skills/foo/SKILL.md","new_string":"这是封盘 commit"}}' \
  2 "仪式型词"

# 例外：naming-discipline 必须能写黑名单字面，跳过校验 2/3
run "skill-guard: naming-discipline 含 Turn99 → 放行" "$H" \
  '{"hook_event_name":"PreToolUse","cwd":"'$REPO'","tool_name":"Write","tool_input":{"path":"'$REPO'/.kimi-code/skills/naming-discipline/SKILL.md","content":"---\nname: naming-discipline\ndescription: x\n---\n禁用 Turn99 这种代号"}}' \
  0 ""

# 例外仍校验 frontmatter
run "skill-guard: naming-discipline 缺 name → 拦" "$H" \
  '{"hook_event_name":"PreToolUse","cwd":"'$REPO'","tool_name":"Write","tool_input":{"path":"'$REPO'/.kimi-code/skills/naming-discipline/SKILL.md","content":"---\ndescription: x\n---\n正文"}}' \
  2 "缺 name"

# === destructive-bash-guard.sh ===
H="$REPO/.kimi-code/hooks/destructive-bash-guard.sh"

run "bash-guard: ls 放行" "$H" \
  '{"hook_event_name":"PreToolUse","cwd":"'$REPO'","tool_name":"Bash","tool_input":{"command":"ls -la"}}' \
  0 ""

run "bash-guard: 仓库外 rm -rf 放行" "$H" \
  '{"hook_event_name":"PreToolUse","cwd":"/tmp","tool_name":"Bash","tool_input":{"command":"rm -rf /tmp/foo"}}' \
  0 ""

run "bash-guard: cwd 外部 + command 含仓库路径 + reset --hard → 拦" "$H" \
  '{"hook_event_name":"PreToolUse","cwd":"/home/rz","tool_name":"Bash","tool_input":{"command":"cd /mnt/sda2/home/rz/mt798x-6.6-mtwifi-new \u0026\u0026 git reset --hard HEAD~1"}}' \
  2 "wip/pre-"

run "bash-guard: cwd 外部 + command 不含仓库路径 + reset --hard → 放行" "$H" \
  '{"hook_event_name":"PreToolUse","cwd":"/home/rz","tool_name":"Bash","tool_input":{"command":"git reset --hard HEAD~1"}}' \
  0 ""

run "bash-guard: 高危 git filter-branch 拒绝" "$H" \
  '{"hook_event_name":"PreToolUse","cwd":"'$REPO'","tool_name":"Bash","tool_input":{"command":"git filter-branch --tree-filter ..."}}' \
  2 "wip/pre-"

run "bash-guard: 高危 git push --force 拒绝" "$H" \
  '{"hook_event_name":"PreToolUse","cwd":"'$REPO'","tool_name":"Bash","tool_input":{"command":"git push origin main --force"}}' \
  2 "wip/pre-"

run "bash-guard: 高危 git reset --hard 拒绝" "$H" \
  '{"hook_event_name":"PreToolUse","cwd":"'$REPO'","tool_name":"Bash","tool_input":{"command":"git reset --hard HEAD~1"}}' \
  2 "wip/pre-"

run "bash-guard: 高危 rm -rf 拒绝" "$H" \
  '{"hook_event_name":"PreToolUse","cwd":"'$REPO'","tool_name":"Bash","tool_input":{"command":"rm -rf docs/"}}' \
  2 "wip/pre-"

# 创建 wip/pre-* tag 并测试 5 分钟内放行
TMPTAG="$REPO/.git/refs/tags/wip/pre-test-$(date +%s)"
mkdir -p "$(dirname "$TMPTAG")"
echo "0000000000000000000000000000000000000000" > "$TMPTAG"
touch "$TMPTAG"

run "bash-guard: 5 分钟内有 tag 高危命令放行" "$H" \
  '{"hook_event_name":"PreToolUse","cwd":"'$REPO'","tool_name":"Bash","tool_input":{"command":"git reset --hard HEAD~1"}}' \
  0 ""

rm -f "$TMPTAG"
rmdir "$(dirname "$TMPTAG")" 2>/dev/null || true

echo ""
echo "==== mock 测试结果: $PASS pass / $FAIL fail ===="
[ "$FAIL" = "0" ] && exit 0 || exit 1
