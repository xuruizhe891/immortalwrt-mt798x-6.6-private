#!/usr/bin/env bash
# kimi-code hook:判定层故障提示(UserPromptSubmit 事件).
# 职责:故障日志存在未通知的判定层故障记录时, 把提示文本写到 stdout(官方通道将其显示为
#   "*UserPromptSubmit hook*" 独立转录条目并注入模型上下文), 并记录已通知位置防重复提示;
#   无新故障记录时无输出(exit 0, 不产生条目).
# 与 01-bash-guard.sh 的关系:该文件崩溃检测时写故障日志, 本文件消费并提示;两者经故障
#   日志文件衔接, 互不调用. 提示时机是用户下一次提交消息, 不是故障当下(当下提示只能靠
#   HOOK_CRASH_MODE=block 拦截文案, 官方 PreToolUse 放行时输出不可见 -- 见 GUIDE.md).
# config.toml 注册(四字段严格, 多写任何字段整段静默失效):
#   [[hooks]]
#   event = "UserPromptSubmit"
#   command = "<本文件绝对路径>"
#   timeout = 5
set -u

HOOK_DIR=$(cd "$(dirname "$0")" && pwd)
REPO_ROOT=$(cd "$HOOK_DIR/../.." && pwd)
FAULT_LOG="${HOOK_FAULT_LOG_FILE:-$REPO_ROOT/logs/hook-故障日志-请勿删除.md}"
NOTIFIED_FILE="${HOOK_FAULT_NOTIFIED_FILE:-$REPO_ROOT/logs/.hook-crash-notified}"

[ -f "$FAULT_LOG" ] || exit 0
last_notified=$(cat "$NOTIFIED_FILE" 2>/dev/null || echo 0)
case "$last_notified" in
  ''|*[!0-9]*) last_notified=0 ;;
esac

# 遍历故障日志行, 统计 ts 大于已通知位置的记录;取最新一条生成摘要.
new_count=0
latest_ts=$last_notified
latest_line=""
while IFS= read -r ln; do
  ts=$(printf '%s' "$ln" | sed -n 's/.*ts=\([0-9]*\).*/\1/p')
  case "$ts" in
    ''|*[!0-9]*) continue ;;
  esac
  if [ "$ts" -gt "$last_notified" ]; then
    new_count=$((new_count + 1))
    if [ "$ts" -ge "$latest_ts" ]; then
      latest_ts=$ts
      latest_line=$ln
    fi
  fi
done < "$FAULT_LOG"

if [ "$new_count" -eq 0 ]; then
  exit 0
fi

# 下面三行字段提取依赖 01-bash-guard.sh 的 crash_record 写入行格式
#   (时间 | 判定层故障 | exit= | 故障摘要: | 命令: | ts= | 处置=), 改写入格式须同步本处正则.
latest_time=$(printf '%s' "$latest_line" | sed -n 's/^\([^|]*\).*/\1/p')
latest_cmd=$(printf '%s' "$latest_line" | sed -n 's/.*| 命令: \(.*\) | ts=.*/\1/p')
latest_mode=$(printf '%s' "$latest_line" | sed -n 's/.*| 处置=\([^|]*\).*/\1/p')
printf '%s\n' "判定层故障提示: 自上次提示以来判定层故障 ${new_count} 次, 最近一次 ${latest_time} 命令: ${latest_cmd}. 故障记录处置=${latest_mode}(block 表示命令已拦截, pass 表示命令已放行). 故障期间判定防线失效, 请核对故障日志确认期间的 Bash 操作并修复环境(node 可用性/异常栈). 详情: logs/hook-故障日志-请勿删除.md"

mkdir -p "$(dirname "$NOTIFIED_FILE")" 2>/dev/null || true
printf '%s' "$latest_ts" > "$NOTIFIED_FILE" 2>/dev/null || true
exit 0
