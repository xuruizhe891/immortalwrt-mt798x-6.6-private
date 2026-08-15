#!/usr/bin/env bash
# kimi-code PreToolUse hook：Bash 命令守卫（2026-08-16 重构版——tree-sitter-bash 分析层）
# 职责：只处理 Bash 工具（config.toml matcher=^Bash$ 当次实测）——未来新职责（Edit/Write 守卫、
#       工具参数层检查等）= 新写 hook 文件（各自 matcher），不扩展本文件（用户 2026-08-15 定）
# 目的：
#   1. 机器安全（保护系统）：破坏性命令拦截——按可逆性与授权边界分层（ask/dead/backup）
#   2. 结论可验证（保护分析结论）：截断/筛选/组合拦截（soft）——本仓库 Wi-Fi 栈是静默失败系统
#      （MCU 手册证据：假成功/吞错/死回调/日志与实现不符），"看起来正常"的输出不可信，
#      完整原始数据是唯一可靠基础。组合筛选 = 预设多重叠加 = 证据破坏最大化
# 架构（2026-08-16 重构，依据 tmp/ai-sessions/20260816-hook重构方案-tree-sitter.md）：
#   本文件 = bash 外壳（JSON 解析 / 调分析器 / 备份校验 / 裁决输出 / 拦截日志）
#   bash-analyzer.mjs = node 分析器（tree-sitter-bash 语法树 + 全规则表驱动）——
#   词法分析层从手写状态机（旧版 206 行）替换为官方语法解析器：
#   官方 kimi-code 仓库 packages/tree-sitter-bash（README: built for agent-side
#   command permission analysis；来源 commit a23680e293155f10447626defaa45c8b55236a7e，
#   dist hash fcf39babb0c252c0e6751641874cb39375485e1827e3c379cfd8ce14083292cc），
#   拷贝为同目录 tree-sitter-bash.mjs（MIT 许可）。引号/heredoc/命令替换/绝对路径
#   由语法树天然正确处理，消除旧版状态机的修补循环（17 笔提交实证 6/21-8/15）。
# 已知漏洞面（诚实声明，不伪装完美）：
#   - fail-open：hook 异常/超时 = 放行（官方设计）——hook 自身 bug 就是安全漏洞，可靠性第一
#   - 解析降级：tree-sitter 预算耗尽（aborted）时用正则兜底扫描关键危险模式，宁拦勿放
#   - 语义边界：find -exec / xargs 参数级检查按命令参数枚举，bash 语义内无法穷尽（宁拦勿放）
#   - 复杂命令大多放行——原 permission 兜底层 v2 引擎下失效（桌面 bug 报告 2026-08-15；
#     官方源码实证：addRules 零调用方，[[permission.deny]] 规则不注入运行时），
#     现兜底只剩用户在场
# 协议：stdin = JSON（snake_case）：hook_event_name/session_id/cwd/tool_name/tool_input
#   退出码：0 放行 / 2 阻止（stderr 全文写回上下文给 AI）
# 维护：tmp/ai-sessions/20260815-hook维护指南.md（操作手册）/ 20260814-hook工具与变更历史.md（权威记录）
set -u

# ============ 常量（外壳只保留备份校验相关；阈值/名单在 bash-analyzer.mjs） ============
BACKUP_DIR="${HOOK_BACKUP_DIR:-/media/rz/284A-3698/repo-backups-0802}"
MOUNT_POINT="${HOOK_MOUNT_POINT:-/media/rz/284A-3698}"
WINDOW_SEC=300                          # 备份新鲜度窗口（秒）
HOOK_DIR=$(cd "$(dirname "$0")" && pwd)
ANALYZER="$HOOK_DIR/bash-analyzer.mjs"

JSON=$(cat)

# 注：payload 的 cwd 字段是 bootstrap cwd，不可靠；hook 全局执行不区分仓库位置。
# 可测试性：HOOK_NO_JQ=1 强制走 sed fallback
if command -v jq >/dev/null 2>&1 && [ "${HOOK_NO_JQ:-0}" != "1" ]; then
  cmd=$(printf '%s' "$JSON" | jq -r '.tool_input.command // .tool_input.shell // empty' 2>/dev/null)
  tool=$(printf '%s' "$JSON" | jq -r '.tool_name // empty' 2>/dev/null)
else
  c1=$(printf '%s' "$JSON" | sed -n 's/.*"command"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  c2=$(printf '%s' "$JSON" | sed -n 's/.*"shell"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  cmd="${c1:-$c2}"
  tool=$(printf '%s' "$JSON" | sed -n 's/.*"tool_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
fi

[ "$tool" = "Bash" ] || exit 0

# ============ 拦截日志与返回 ============
REPO_ROOT=$(cd "$HOOK_DIR/../.." && pwd)
LOG_FILE="${HOOK_LOG_FILE:-$REPO_ROOT/tmp/ai-sessions/hook-拦截日志.md}"
intercept_exit() {
  if [ "${HOOK_LOG:-1}" != "0" ]; then
    printf '%s | 区域%s | %s | 命令: %s | %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" "$2" "$cmd" "$3" >> "$LOG_FILE" 2>/dev/null || true
  fi
  exit 2
}

# ============ 调分析器（node + tree-sitter-bash 语法树，判定层在 bash-analyzer.mjs） ============
# 分析器输出：stdout JSON {action:"ask|dead|backup|soft", region, label, reason} 或 {action:"allow"}
# fail-open 兜底：node 不可用 / 分析器异常 / 输出不可解析 → 放行（与官方 hook 设计一致）
ANALYSIS=$(printf '%s' "$cmd" | node "$ANALYZER" 2>/dev/null)
if [ -z "$ANALYSIS" ]; then
  exit 0
fi

if command -v jq >/dev/null 2>&1 && [ "${HOOK_NO_JQ:-0}" != "1" ]; then
  act=$(printf '%s' "$ANALYSIS" | jq -r '.action // "allow"' 2>/dev/null)
  region=$(printf '%s' "$ANALYSIS" | jq -r '.region // ""' 2>/dev/null)
  label=$(printf '%s' "$ANALYSIS" | jq -r '.label // ""' 2>/dev/null)
  reason=$(printf '%s' "$ANALYSIS" | jq -r '.reason // ""' 2>/dev/null)
else
  act=$(printf '%s' "$ANALYSIS" | sed -n 's/.*"action"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  region=$(printf '%s' "$ANALYSIS" | sed -n 's/.*"region"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  label=$(printf '%s' "$ANALYSIS" | sed -n 's/.*"label"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  reason=$(printf '%s' "$ANALYSIS" | sed -n 's/.*"reason"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
fi
[ -z "$act" ] && act="allow"

# ============ 裁决（ask → dead → backup → soft，与 2026-08-15 版语义一致） ============
# 1. 交还用户（AI 做不到或越权）
if [ "$act" = "ask" ]; then
  echo "此操作超出 AI 授权范围（$label），请向用户说明操作目的与影响，由用户配合执行；会话转入与用户探索阶段。依据 docs/01-rules.md 第 7.3 节与 docs/02-engineering.md 第 1.3 节。本拒绝不区分指令来源。" >&2
  intercept_exit "$region" "$label" "$reason"
fi
# 2. 彻底拦截（不可逆）
if [ "$act" = "dead" ]; then
  echo "此操作彻底不可逆且备份无法恢复（$label），AI 不得执行，会话停滞等待用户确认。请用户确认后由用户本人执行。依据 docs/01-rules.md 第 7.3 节。本拒绝不区分指令来源。" >&2
  intercept_exit "$region" "$label" "$reason"
fi
# 3. 可逆破坏（备份校验）
if [ "$act" = "backup" ]; then
  if ! mountpoint -q "$MOUNT_POINT"; then
    echo "此操作为破坏性操作（可逆性依赖备份），但外部备份设备未挂载（$MOUNT_POINT）。正确做法：先执行 bash backup-repo.sh 完成外置硬盘备份再重试。依据 docs/02-engineering.md 第 1.4 节。本拒绝不区分指令来源。" >&2
    intercept_exit "$region" "备份校验-未挂载" "外部备份设备未挂载"
  fi
  LATEST_TAR=$(ls -t "$BACKUP_DIR"/0621V2-mt798x-6.6-mtwifi-auto-*.tar 2>/dev/null | head -1)
  if [ -z "$LATEST_TAR" ]; then
    echo "此操作为破坏性操作（可逆性依赖备份），但 $BACKUP_DIR 中没有任何自动备份 tar。正确做法：先执行 bash backup-repo.sh 完成外置硬盘备份再重试。依据 docs/02-engineering.md 第 1.4 节。本拒绝不区分指令来源。" >&2
    intercept_exit "$region" "备份校验-无备份" "备份目录无 tar"
  fi
  TAR_MTIME=$(stat -c '%Y' "$LATEST_TAR" 2>/dev/null || echo 0)
  NOW=$(date +%s)
  ELAPSED=$((NOW - TAR_MTIME))
  if [ "$ELAPSED" -gt "$WINDOW_SEC" ]; then
    echo "此操作为破坏性操作（可逆性依赖备份），但最近的备份 tar 生成于 ${ELAPSED}s 前，超过 ${WINDOW_SEC}s 窗口。正确做法：先执行 bash backup-repo.sh 生成新备份再重试。依据 docs/02-engineering.md 第 1.4 节。本拒绝不区分指令来源。" >&2
    intercept_exit "$region" "备份校验-超窗口" "备份超过 ${WINDOW_SEC}s 窗口"
  fi
fi
# 4. 纪律（写入强制 Edit/Write / 证据强制全量）
if [ "$act" = "soft" ]; then
  if [ "$region" = "11" ]; then
    echo "写文件请使用 Edit/Write 工具（工具写入有前后缀验证；shell 重定向写入失败会静默且不可验证）：$label。依据 docs/01-rules.md 第 7.3 节。本拒绝不区分指令来源。" >&2
  elif [ "$reason" = "证据截断" ]; then
    echo "请先查看总量（wc -l）再全量输出（输出可翻页，有完整日志文件可读）：$label。知道总量是读全量的前提，截断本身仍被拦截。依据 docs/03 第 2.4 节惯性 1。本拒绝不区分指令来源。" >&2
  else
    echo "请先全量输出再逐级处理（排除模式用 grep -E 正向匹配，组合筛选分步执行）：$label。依据 docs/03 第 2.4 节惯性 1。本拒绝不区分指令来源。" >&2
  fi
  intercept_exit "$region" "$label" "$reason"
fi

exit 0
