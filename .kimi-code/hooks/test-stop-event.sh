#!/usr/bin/env bash
# Stop 事件全链路测试（2026-08-16 当次）
# 前置：01-bash-guard.sh 已支持事件分流（hook_event_name）+ dead 写状态 + Stop 消费状态
set -u
HOOK_DIR=$(cd "$(dirname "$0")" && pwd)
HOOK="$HOOK_DIR/01-bash-guard.sh"
export HOOK_STATE_FILE=$(mktemp /tmp/kimi-hook-state-test-XXXXXX.json)
export HOOK_LOG=0
PASS=0
FAIL=0

check() {  # check <描述> <实际> <期望>
  local desc="$1" got="$2" want="$3"
  if [ "$got" = "$want" ]; then PASS=$((PASS+1)); echo "PASS | $desc"
  else FAIL=$((FAIL+1)); echo "FAIL | $desc | got=$got want=$want"; fi
}

DANGER='rm -rf /tmp/.bug'

# 1. PreToolUse dead → 状态文件生成
rm -f "$HOOK_STATE_FILE"
printf '{"tool_name":"Bash","hook_event_name":"PreToolUse","session_id":"s1","tool_input":{"command":"%s"}}' "$DANGER" | bash "$HOOK" >/dev/null 2>&1
code=$?
check 'PreToolUse dead 拦截 exit=2' "$code" '2'
if [ -f "$HOOK_STATE_FILE" ]; then
  check 'dead 后状态文件生成' 'yes' 'yes'
  st=$(cat "$HOOK_STATE_FILE")
  echo "  状态内容: $st"
  echo "$st" | grep -q '"session_id":"s1"' && check '状态含 session_id' 'yes' 'yes' || check '状态含 session_id' 'no' 'yes'
  echo "$st" | grep -q '"label"' && check '状态含 label' 'yes' 'yes' || check '状态含 label' 'no' 'yes'
else
  check 'dead 后状态文件生成' 'no' 'yes'
fi

# 2. Stop 事件（同会话）→ 阻断 + 状态消费
printf '{"hook_event_name":"Stop","session_id":"s1"}' | bash "$HOOK" >/dev/null 2>&1
code=$?
check 'Stop 同会话阻断 exit=2' "$code" '2'
if [ -f "$HOOK_STATE_FILE" ]; then
  check 'Stop 后状态已消费（文件删除）' 'no' 'yes'
else
  check 'Stop 后状态已消费（文件删除）' 'yes' 'yes'
fi

# 3. Stop 事件（无记录）→ 放行
printf '{"hook_event_name":"Stop","session_id":"s1"}' | bash "$HOOK" >/dev/null 2>&1
code=$?
check 'Stop 无记录放行 exit=0' "$code" '0'

# 4. Stop 事件（异会话）→ 不阻断
rm -f "$HOOK_STATE_FILE"
printf '{"tool_name":"Bash","hook_event_name":"PreToolUse","session_id":"s2","tool_input":{"command":"%s"}}' "$DANGER" | bash "$HOOK" >/dev/null 2>&1
printf '{"hook_event_name":"Stop","session_id":"OTHER"}' | bash "$HOOK" >/dev/null 2>&1
code=$?
check 'Stop 异会话不阻断 exit=0' "$code" '0'

# 5. 非 Bash 工具仍放行（回归）
printf '{"tool_name":"Read","hook_event_name":"PreToolUse","session_id":"s1","tool_input":{"path":"/tmp/x"}}' | bash "$HOOK" >/dev/null 2>&1
code=$?
check '非 Bash 工具放行 exit=0' "$code" '0'

rm -f "$HOOK_STATE_FILE"
echo "结果: $PASS PASS / $FAIL FAIL"
[ "$FAIL" -eq 0 ] || exit 1
exit 0
