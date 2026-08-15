#!/usr/bin/env bash
# 全部类型走 Stop 通道测试（2026-08-16 当次）
set -u
HOOK_DIR=$(cd "$(dirname "$0")" && pwd)
HOOK="$HOOK_DIR/01-bash-guard.sh"
export HOOK_STATE_FILE=$(mktemp /tmp/kimi-hook-state-all-XXXXXX.json)
export HOOK_LOG=0
PASS=0
FAIL=0

check() {  # check <描述> <实际> <期望>
  local desc="$1" got="$2" want="$3"
  if [ "$got" = "$want" ]; then PASS=$((PASS+1)); echo "PASS | $desc"
  else FAIL=$((FAIL+1)); echo "FAIL | $desc | got=$got want=$want"; fi
}

# 辅助：PreToolUse 拦截后读取状态文件 action 字段
veto_action() {
  local cmd="$1" sess="$2"
  rm -f "$HOOK_STATE_FILE"
  printf '{"tool_name":"Bash","hook_event_name":"PreToolUse","session_id":"%s","tool_input":{"command":"%s"}}' "$sess" "$cmd" | bash "$HOOK" >/dev/null 2>&1
  if [ -f "$HOOK_STATE_FILE" ]; then
    sed -n 's/.*"action"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$HOOK_STATE_FILE" | head -1
  else
    echo "NOFILE"
  fi
}

# 1. soft 类（grep 多参数/截断）→ 状态文件 action=soft
a=$(veto_action 'grep -v foo file' 's1')
check 'soft(grep -v) 写状态 action=soft' "$a" 'soft'
a=$(veto_action 'head -5 file' 's1')
check 'soft(head截断) 写状态 action=soft' "$a" 'soft'

# 2. dead 类 → action=dead
a=$(veto_action 'rm -rf /tmp/.bug' 's1')
check 'dead(rm) 写状态 action=dead' "$a" 'dead'

# 3. ask 类 → action=ask
a=$(veto_action 'su -' 's1')
check 'ask(su) 写状态 action=ask' "$a" 'ask'

# 4. backup 类（备份校验失败）→ action=backup
a=$(veto_action 'git reset --hard HEAD' 's1')
check 'backup(git reset) 写状态 action=backup' "$a" 'backup'

# 5. Stop 按类型注入：soft → 纪律警告
rm -f "$HOOK_STATE_FILE"
printf '{"tool_name":"Bash","hook_event_name":"PreToolUse","session_id":"s2","tool_input":{"command":"grep -v foo file"}}' | bash "$HOOK" >/dev/null 2>&1
out=$(printf '{"hook_event_name":"Stop","session_id":"s2"}' | bash "$HOOK" 2>&1 >/dev/null)
code=$?
check 'Stop(soft) 阻断 exit=2' "$code" '2'
echo "$out" | grep -q '你正在使用' && check 'Stop(soft) 消息含点名命令' 'yes' 'yes' || check 'Stop(soft) 消息含点名命令' 'no' 'yes'
echo "$out" | grep -q 'grep -v foo file' && check 'Stop(soft) 消息含具体命令' 'yes' 'yes' || check 'Stop(soft) 消息含具体命令' 'no' 'yes'
echo "$out" | grep -q '静默失败系统' && check 'Stop(soft) 消息含为何不能（静默失败系统）' 'yes' 'yes' || check 'Stop(soft) 消息含为何不能（静默失败系统）' 'no' 'yes'
echo "$out" | grep -q '证据全量查看' && check 'Stop(soft) 消息含正确做法' 'yes' 'yes' || check 'Stop(soft) 消息含正确做法' 'no' 'yes'

# 6. Stop 按类型注入：dead → 高危警告
rm -f "$HOOK_STATE_FILE"
printf '{"tool_name":"Bash","hook_event_name":"PreToolUse","session_id":"s3","tool_input":{"command":"rm -rf /tmp/.bug"}}' | bash "$HOOK" >/dev/null 2>&1
out=$(printf '{"hook_event_name":"Stop","session_id":"s3"}' | bash "$HOOK" 2>&1 >/dev/null)
code=$?
check 'Stop(dead) 阻断 exit=2' "$code" '2'
echo "$out" | grep -q '你正在使用' && check 'Stop(dead) 消息含点名命令' 'yes' 'yes' || check 'Stop(dead) 消息含点名命令' 'no' 'yes'
echo "$out" | grep -q '彻底不可逆' && check 'Stop(dead) 消息含为何不能（彻底不可逆）' 'yes' 'yes' || check 'Stop(dead) 消息含为何不能（彻底不可逆）' 'no' 'yes'

# 6.5 Stop 按类型注入：ask → 越权警告
rm -f "$HOOK_STATE_FILE"
printf '{"tool_name":"Bash","hook_event_name":"PreToolUse","session_id":"s4","tool_input":{"command":"su -"}}' | bash "$HOOK" >/dev/null 2>&1
out=$(printf '{"hook_event_name":"Stop","session_id":"s4"}' | bash "$HOOK" 2>&1 >/dev/null)
code=$?
check 'Stop(ask) 阻断 exit=2' "$code" '2'
echo "$out" | grep -q '超出 AI 会话权限' && check 'Stop(ask) 消息含为何不能（越权）' 'yes' 'yes' || check 'Stop(ask) 消息含为何不能（越权）' 'no' 'yes'
echo "$out" | grep -q '用户授权为边界' && check 'Stop(ask) 消息含依据（授权边界）' 'yes' 'yes' || check 'Stop(ask) 消息含依据（授权边界）' 'no' 'yes'

# 7. 多槽：同会话两次拦截 → Stop 注入两条消息（2026-08-16 多槽修正）
rm -f "$HOOK_STATE_FILE"
printf '{"tool_name":"Bash","hook_event_name":"PreToolUse","session_id":"s6","tool_input":{"command":"head -5 file"}}' | bash "$HOOK" >/dev/null 2>&1
printf '{"tool_name":"Bash","hook_event_name":"PreToolUse","session_id":"s6","tool_input":{"command":"rm -rf /tmp/.bug"}}' | bash "$HOOK" >/dev/null 2>&1
if [ -f "$HOOK_STATE_FILE" ]; then
  n=$(grep -c '"session_id":"s6"' "$HOOK_STATE_FILE")
  check '多槽：两次拦截两条记录' "$n" '2'
else
  check '多槽：两次拦截两条记录' 'NOFILE' '2'
fi
out=$(printf '{"hook_event_name":"Stop","session_id":"s6"}' | bash "$HOOK" 2>&1 >/dev/null)
code=$?
check '多槽：Stop 阻断 exit=2' "$code" '2'
ncmd=$(printf '%s' "$out" | grep -c '你正在使用')
check '多槽：注入两条点名消息' "$ncmd" '2'
echo "$out" | grep -q 'head -5 file' && check '多槽：含第一条命令 head -5' 'yes' 'yes' || check '多槽：含第一条命令 head -5' 'no' 'yes'
echo "$out" | grep -q 'rm -rf /tmp/.bug' && check '多槽：含第二条命令 rm' 'yes' 'yes' || check '多槽：含第二条命令 rm' 'no' 'yes'

# 7.5 异会话保留：s7 写入后 s8 的 Stop 不消费 s7 记录，s7 的 Stop 仍可注入
rm -f "$HOOK_STATE_FILE"
printf '{"tool_name":"Bash","hook_event_name":"PreToolUse","session_id":"s7","tool_input":{"command":"head -5 file"}}' | bash "$HOOK" >/dev/null 2>&1
out8=$(printf '{"hook_event_name":"Stop","session_id":"s8"}' | bash "$HOOK" 2>&1 >/dev/null)
code8=$?
check '异会话 Stop 不阻断' "$code8" '0'
if [ -f "$HOOK_STATE_FILE" ]; then
  n=$(grep -c '"session_id":"s7"' "$HOOK_STATE_FILE")
  check '异会话 Stop 后原记录保留' "$n" '1'
else
  check '异会话 Stop 后原记录保留' 'NOFILE' '1'
fi
out7=$(printf '{"hook_event_name":"Stop","session_id":"s7"}' | bash "$HOOK" 2>&1 >/dev/null)
code7=$?
check '原会话 Stop 仍可注入' "$code7" '2'

# 8. 状态一次性消费
rm -f "$HOOK_STATE_FILE"
printf '{"tool_name":"Bash","hook_event_name":"PreToolUse","session_id":"s5","tool_input":{"command":"head -5 file"}}' | bash "$HOOK" >/dev/null 2>&1
printf '{"hook_event_name":"Stop","session_id":"s5"}' | bash "$HOOK" >/dev/null 2>&1
if [ -f "$HOOK_STATE_FILE" ]; then check 'Stop 消费后文件删除' 'no' 'yes'; else check 'Stop 消费后文件删除' 'yes' 'yes'; fi

rm -f "$HOOK_STATE_FILE"
echo "结果: $PASS PASS / $FAIL FAIL"
[ "$FAIL" -eq 0 ] || exit 1
exit 0
