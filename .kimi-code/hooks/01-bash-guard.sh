#!/usr/bin/env bash
# kimi-code hook：Bash 命令守卫 + Stop 阻断（tree-sitter-bash 分析层）
# 职责：处理两个官方事件（config.toml 当次实测）——PreToolUse（matcher=^Bash$，命令拦截）
#       与 Stop（无 matcher，全开全关：模型准备结束本轮时检查高危拒绝状态，阻断防换方式重试。Stop 链路当前未启用:config.toml 只注册 PreToolUse(用户有意撤掉 Stop 注册——Stop 注入无法区分会话、会误达其他会话,且与拦截提示重复),该链路代码保留待恢复,详见 Stop 分支注释）。
#       未来新职责（Edit/Write 守卫、工具参数层检查等）= 新写 hook 文件（各自 matcher），
#       不扩展本文件（用户定的职责边界）
# 目的：
#   1. 机器安全（保护系统）：破坏性命令拦截——按可逆性与授权边界分层（refer_user/deny/backup_gate）
#   2. 结论可验证（保护分析结论）：截断/筛选/组合拦截（discipline）——本仓库 Wi-Fi 栈是静默失败系统
#      （MCU 手册证据：假成功/吞错/死回调/日志与实现不符），"看起来正常"的输出不可信，
#      完整原始数据是唯一可靠基础。组合筛选 = 预设多重叠加 = 证据破坏最大化
# 架构：
#   本文件 = bash 外壳（JSON 解析 / 调分析器 / 备份校验 / 裁决输出 / 拦截与放行日志）
#   bash-analyzer.mjs = node 分析器（tree-sitter-bash 语法树 + 全规则表驱动）——
#   词法分析层从手写状态机替换为官方语法解析器：
#   官方 kimi-code 仓库 packages/tree-sitter-bash（built for agent-side command
#   permission analysis；来源提交 e55608845（2026-07-28，PR #2016）；
#   dist sha256 fcf39babb0c252c0e6751641874cb39375485e1827e3c379cfd8ce14083292cc），
#   拷贝为同目录 tree-sitter-bash.mjs（MIT 许可；来源/同步状态/行为契约详见同目录 AGENTS.md）。
#   引号/heredoc/命令替换/绝对路径由语法树天然正确处理。
# 已知漏洞面（诚实声明，不伪装完美）：
#   - fail-open：hook 异常/超时 = 放行（官方设计）——hook 自身 bug 就是安全漏洞，可靠性第一
#   - 解析降级：tree-sitter 预算耗尽（aborted）时用正则扫描关键危险模式（降级备用），宁拦勿放
#   - 语义边界：find -exec / xargs 参数级检查按命令参数枚举，bash 语义内无法穷尽（宁拦勿放）
#   - 复杂命令大多放行——原 permission 备用层 v2 引擎下失效
#     （官方源码实证：addRules 零调用方，[[permission.deny]] 规则不注入运行时），
#     现防线只剩用户在场
# 协议：stdin = JSON（snake_case）：hook_event_name/session_id/cwd/tool_name/tool_input
#   退出码：0 放行 / 2 阻止（stderr 全文写回上下文给 AI）
# 维护：本文件注释即当前状态的完整描述；历史变更依据见 git log
set -u

# ============ 常量（外壳只保留备份校验相关；阈值/名单在 bash-analyzer.mjs） ============
# ---- 受保护工作区的备份映射(备份校验的唯一数据源) ----
# 每行:备份目录|备份包名模式|工作区标识(放行留痕与日志用)。依据各仓备份脚本与备份目录实况:
#   旧仓 backup-repo.sh / immortalwrt 仓 backup-repo.sh / kimi-code 仓 kimicode-backup-repo.sh。
# 校验语义(用户确认):任一工作区有 WINDOW_SEC 内新鲜备份即放行,不区分破坏对象——简单优先
#   (backup_gate 级命令以 git 类为主;三仓备份不可能在窗口内都做完,按目标精确匹配会卡死工作流)。
# 新鲜备份的判别:备份日志含 verify_tar=ok(备份脚本 tar -tf 完整性校验的结论行;备份日志与备份包
#   按文件名时间戳配对,不看 out= 行)。无该结论行的备份一律不认,包括历史备份。
# 想加新工作区:下表加一行,并把新仓的备份脚本按 kimi-code 版同构改造(含校验结论行)。
# 已知边界:
#   1) 破坏对象与新鲜备份错位时(备甲仓后破坏乙仓)会误放行,乙仓未提交工作无备份可救;
#   2) 备份日志可被人为改写——本校验防疏忽不防恶意;
#   3) 每新增受保护工作区,放行面随之变宽,加仓时重评本语义;
#   4) 打包期间的并发写入由备份脚本 find -newer 记录(consistency= 结论行),不进本判别;
#      真一致性需要文件系统快照,本机(ext4 直接分区 + exFAT 备份盘)无快照能力,靠备份时停手纪律。
BACKUP_TARGETS="
/media/rz/284A-3698/repo-backups-0802|0621V2-mt798x-6.6-mtwifi-auto-*.tar|0621V2旧仓
/media/rz/284A-3698/repo-backups-1016|immortalwrt-mt798x-6.6-auto-*.tar|immortalwrt新克隆仓
/media/rz/284A-3698/kimicode-repo-backups|kimicode-repo-auto-*.tar|kimi-code仓
"
# HOOK_BACKUP_DIR 设置时覆盖全部映射的备份目录(测试隔离:指向不存在目录使备份校验必拦)
BACKUP_DIR_OVERRIDE="${HOOK_BACKUP_DIR:-}"
MOUNT_POINT="${HOOK_MOUNT_POINT:-/media/rz/284A-3698}"
WINDOW_SEC=300                          # 备份新鲜度窗口（秒）
WINDOW_STATE_SEC=7200                   # 状态文件硬窗口 3600-7200 秒（用户定 2 小时，取 7200 上限；下限 3600 为可调预留）
HOOK_STATE_DIR="${HOOK_STATE_DIR:-/home/rz/.kimi-code/hooklogs}"  # 系统层级一会话一文件目录（按 session_id 分文件，会话隔离）
HOOK_DIR=$(cd "$(dirname "$0")" && pwd)
ANALYZER="$HOOK_DIR/bash-analyzer.mjs"

JSON=$(cat)

# 注：payload 的 cwd 字段是 bootstrap cwd，不可靠；hook 全局执行不区分仓库位置。
# 内部字段提取单一来源（与 extract_field 同形，区分内部 head -1 首匹配与用户侧证据截断）
# 职责：payload 四字段的 jq/sed 双路径收敛于此，新增字段只加 case 分支
payload_field() {  # payload_field <field> —— 从 $JSON 提取字段值
  local f="$1"
  if command -v jq >/dev/null 2>&1 && [ "${HOOK_NO_JQ:-0}" != "1" ]; then
    case "$f" in
      hook_event_name) printf '%s' "$JSON" | jq -r '.hook_event_name // empty' 2>/dev/null ;;
      command) printf '%s' "$JSON" | jq -r '.tool_input.command // .tool_input.shell // empty' 2>/dev/null ;;
      tool_name) printf '%s' "$JSON" | jq -r '.tool_name // empty' 2>/dev/null ;;
      session_id) printf '%s' "$JSON" | jq -r '.session_id // empty' 2>/dev/null ;;
    esac
  else
    case "$f" in
      hook_event_name) printf '%s' "$JSON" | sed -n 's/.*"hook_event_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 ;;
      command) c1=$(printf '%s' "$JSON" | sed -n 's/.*"command"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1); c2=$(printf '%s' "$JSON" | sed -n 's/.*"shell"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1); printf '%s' "${c1:-$c2}" ;;
      tool_name) printf '%s' "$JSON" | sed -n 's/.*"tool_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 ;;
      session_id) printf '%s' "$JSON" | sed -n 's/.*"session_id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 ;;
    esac
  fi
}
event=$(payload_field hook_event_name)
cmd=$(payload_field command)
tool=$(payload_field tool_name)
session=$(payload_field session_id)

# ============ 事件分流：Stop（官方阻断会话模式） ============
# 语义（官方 hooks.md + externalHooksService.ts 的 Stop 处理段）：模型准备结束本轮时触发，
# 阻断后注入 user 消息让模型继续。matcher 匹配空字符串（全开全关）。
# 本 hook 的 Stop 职责：PreToolUse 拒绝操作（refer_user/deny/backup_gate/discipline 全部）后写状态文件，
# Stop 时若有本会话未消费的记录 → 阻断（exit 2，stderr 为注入消息，按类型给警告），并消费记录。
# 目的：PreToolUse 的 stderr 是工具错误结果（AI 可忽略），Stop 注入 user 角色消息（AI 无法忽视）——
# 用官方 user 消息通道提高 AI 对拦截的重视权重（全部类型统一走此通道）。
# 防循环：记录一次性 + 官方 stopHookContinuationUsed 锁。

# ==== Stop 注入消息模板（单一定义，jq/sed 双路径共用） ====
# 职责：按 action 类型输出审计式四段警告到 stderr。改任何文案只改本函数。
# 实现：case 按 action 分派（deny/refer_user/backup_gate/discipline/default），每类输出 4-5 行——
#       第 1 行点名命令（<cmd> 与 label，供 AI 明确知道自己被拦的具体操作）；
#       第 2 行依据（引 docs 对应条款）；第 3 行为何不能使用（危害/边界）；
#       第 4 行为何要警告（hook 是 fail-open，这是唯一自动防线）；
#       第 5 行正确做法（正当替代路径，如 gio trash / Edit/Write / 脚本文件执行）。
# 输出到 stderr：PreToolUse 时是工具错误结果（AI 可忽略），用内联简洁单行拦截消息；
#       Stop 时经官方 runner 注入为 user 角色消息（AI 无法忽视），用本函数详细四段警告。
#       两通道文案不同：拦截时简洁、最终警告时完整。
# 注意：以下拦截记录中可能包含已被 undo 回滚的操作——undo 不改变 session_id，
#       状态文件中已被回滚的操作的拦截记录仍匹配当前会话（详注见 Stop 消费段）。
emit_stop_warning() {  # emit_stop_warning <action> <cmd> <label>
  local act="$1" c="$2" l="$3"
  case "$act" in
    deny)
      echo "严重警告：你正在使用 <$c>（$l）。" >&2
      echo "依据：本仓库安全规则（docs/02-engineering.md 第 1.4 节破坏性操作防线）。" >&2
      echo "为何不能使用：彻底不可逆——执行后无法恢复，备份也无法挽回。" >&2
      echo "为何要警告：hook 是 fail-open 设计（脚本出错即放行），这是唯一的自动防线；绕过拦截直接危害系统与数据。" >&2
      echo "正确做法：删除用 gio trash（可恢复）；确需执行的复杂命令写进脚本文件执行（内容可审）；确需原始命令则由用户本人操作。" >&2
      ;;
    refer_user)
      echo "严重警告：你正在使用 <$c>（$l）。" >&2
      echo "依据：AI 操作授权边界（docs/01-rules.md 第 7.3 节：只执行用户明确授权的操作）。" >&2
      echo "为何不能使用：超出 AI 会话权限——无凭据或无授权，执行即破坏'操作以用户授权为边界'纪律。" >&2
      echo "为何要警告：越权操作绕过用户审查，把 AI 的自行判断凌驾于用户决定之上。" >&2
      echo "正确做法：立即停止，向用户说明你要做什么，由用户决定并执行。" >&2
      ;;
    backup_gate)
      echo "严重警告：你正在使用 <$c>（$l）。" >&2
      echo "依据：docs/02-engineering.md 第 1.4 节（破坏性操作前必须成功执行 bash backup-repo.sh）。" >&2
      echo "为何不能使用：可逆但依赖外部备份，当前备份条件不满足（未挂载/无 tar/超 300 秒窗口）。" >&2
      echo "为何要警告：没有新鲜备份的破坏性操作，出错后无法回退。" >&2
      echo "正确做法：先执行 bash backup-repo.sh 完成备份，再向用户说明后重试。" >&2
      ;;
    discipline)
      echo "严重警告：你正在使用 <$c>（$l）。" >&2
      echo "依据：docs/03-知识文档使用指南.md 第 2.4 节惯性 1（截断/筛选即丢失证据）。" >&2
      echo "为何不能使用：本仓库 Wi-Fi 栈是静默失败系统（假成功/吞错/死回调），'看起来正常'的输出不可信，完整原始数据是唯一可靠基础。" >&2
      echo "为何要警告：截断/筛选/组合会直接改变结论——历史实证：head -8 误判'660 只有 1 处'，全量重跑发现 4 处；grep -v 静默排除 mt7992_cr.h 的 5 行定义。" >&2
      echo "正确做法：证据全量查看（先 wc -l 再全量输出）、写入用 Edit/Write。" >&2
      ;;
    *)
      echo "严重警告：你正在使用 <$c>（$l）。" >&2
      echo "正确做法：立即停止，向用户说明你原本要做什么，由用户决定。" >&2
      ;;
  esac
}

# ==== 状态文件路径决策（读写共用单一来源） ====
# 优先测试隔离 HOOK_STATE_FILE；否则按 HOOK_STATE_DIR/<session_id>.json；
# 空 session 回退旧共享文件（仅读侧可达——写侧 record_veto 对空 session 直接不写，
# 回退路径面对的文件只会是历史残留、不会新增积累）。
state_file_path() {
  if [ -n "${HOOK_STATE_FILE:-}" ]; then
    printf '%s' "$HOOK_STATE_FILE"
  elif [ -n "$session" ]; then
    printf '%s' "$HOOK_STATE_DIR/$session.json"
  else
    printf '%s' "/tmp/kimi-hook-veto-state.json"
  fi
}

# 状态文件写回（kept 非空写回、空则删除；写失败降级为删除）——matched/expired 两分支共用
writeback_state_file() {  # writeback_state_file <kept>；读全局 $STATE_FILE
  if [ -n "$1" ]; then
    printf '%s' "$1" > "$STATE_FILE" 2>/dev/null || rm -f "$STATE_FILE"
  else
    rm -f "$STATE_FILE"
  fi
}

# ==== 状态文件字段提取（单一定义，jq/sed 双路径共用） ====
# 内部 head -1 为字段首匹配提取，与用户侧证据截断不同义，需区分
# 职责：从一行状态记录 JSON 中提取指定字段值。消费逻辑（三态判定/窗口检查）只写一遍，
#       字段提取的差异（jq vs sed）收敛在本函数内——改提取方式只改这里。
# 实现：
#   - jq 路径（默认）：jq -r --arg f '.[$f] // empty' ——按字段名取 JSON 值，缺失返回空；
#     对非法 JSON 行 jq 解析失败输出空 → 调用方按损坏记录清理。
#   - sed 路径（HOOK_NO_JQ=1，无 jq 环境降级）：case 按字段名选对应正则提取。
#     已知边界：sed 不校验 JSON 合法性，非法行仍能提取出 session_id 被当异会话保留；
#     cmd 含双引号时 sed 提取在转义引号处截断。
extract_field() {  # extract_field <field> <line> —— 输出字段值
  local f="$1" ln="$2"
  if command -v jq >/dev/null 2>&1 && [ "${HOOK_NO_JQ:-0}" != "1" ]; then
    printf '%s' "$ln" | jq -r --arg f "$f" '.[$f] // empty' 2>/dev/null
  else
    case "$f" in
      session_id) printf '%s' "$ln" | sed -n 's/.*"session_id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 ;;
      action)     printf '%s' "$ln" | sed -n 's/.*"action"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 ;;
      label)      printf '%s' "$ln" | sed -n 's/.*"label"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 ;;
      cmd)        printf '%s' "$ln" | sed -n 's/.*"cmd"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 ;;
      ts)         printf '%s' "$ln" | sed -n 's/.*"ts"[[:space:]]*:[[:space:]]*\([0-9]*\).*/\1/p' | head -1 ;;
    esac
  fi
}

# ---- Stop 链路(当前未启用:config.toml 只注册 PreToolUse,本分支不会执行) ----
# 保留不删(用户确认):状态文件读写与消费逻辑维持原样,恢复启用只需在 config.toml 补
# [[hooks]] event="Stop" 条目(无 matcher,官方全开全关语义)。已知历史问题:Stop 注入
# 曾因无法区分会话而误达其他会话,且与拦截提示重复——恢复前先解决这两个问题。
if [ "$event" = "Stop" ]; then
  # ===== 系统层级一会话一文件（HOOK_STATE_DIR + session_id 文件名 + 3600-7200 秒硬窗口） =====
  # 设计：一会话一文件，子代理隔离，避免全会话共享文件的泄露；3600-7200 秒硬窗口覆盖 2 小时连续任务总体汇报。
  # 文件命名：官方 payload 字段为 session_id，写入为 "$HOOK_STATE_DIR/<session_id>.json" 一会话一文件；HOOK_STATE_FILE 仍兼容（测试隔离）但不再作为默认共享文件。
  # 清理策略：Stop 消费本会话文件内记录后删除或清理过期残留，异会话文件不触碰；无并发写同一文件的交叉。
  # 优先取测试隔离 HOOK_STATE_FILE；否则按 HOOK_STATE_DIR/<session_id>.json（决策单一来源 state_file_path）
  STATE_FILE=$(state_file_path)
  if [ -f "$STATE_FILE" ]; then
    now=$(date +%s)
    matched=0
    expired=0
    dirty=0
    kept=""
    # ==== Stop 状态文件消费（单文件单会话版，兼容旧全会话共享文件的异会话保留语义） ====
    # 实现：逐行读本会话文件（多槽，每行一条 JSON：session_id/action/label/cmd/ts），
    #       每行经 extract_field 提取字段后按判定归属。
    # 判定顺序（分支互斥，每行只走一支）：
    #   1) 本会话 + 窗口内（ts 距今 ≤WINDOW_STATE_SEC）→ matched=1 + emit_stop_warning 注入
    #   2) 本会话 + 窗口外（ts 距今 >WINDOW_STATE_SEC）→ expired=1，静默清理（不注入不 exit 2），3600-7200 秒覆盖 2 小时任务
    #   3) 异会话（仅旧共享文件形态出现，一会话一文件下不出现）→ kept 追加该行（保留写回，不破坏他人注入）
    #   4) 空 session 或字段提取为空 → dirty=1，按损坏记录清理
    # 写回语义：matched=1 → exit 2（阻断本轮）；expired/dirty → exit 0（仅清理残留）；均无 → 文件原样保留。
    # 注意：以下拦截记录中可能包含已被 undo 回滚的操作——undo 不改变 session_id，状态文件中已被回滚的操作的拦截记录仍匹配当前会话。请自行区分。
    while IFS= read -r line; do
      [ -z "$line" ] && continue
      st_session=$(extract_field session_id "$line")
      if [ -n "$st_session" ]; then
        if [ "$st_session" = "$session" ]; then
          st_action=$(extract_field action "$line")
          st_label=$(extract_field label "$line")
          st_cmd=$(extract_field cmd "$line")
          st_ts=$(extract_field ts "$line")
          if [ -n "$st_ts" ] && [ $((now - st_ts)) -le $WINDOW_STATE_SEC ]; then
            matched=1
            emit_stop_warning "$st_action" "$st_cmd" "$st_label"
          else
            expired=1   # 窗口外本会话记录：静默清理（3600-7200 秒硬窗口覆盖 2 小时任务）
          fi
        else
          # 旧共享文件形态的异会话行（新一会话一文件下此分支不触发，保留以兼容未迁移的旧共享文件）
          kept="${kept}${line}"$'\n'
        fi
      else
        dirty=1
      fi
    done < "$STATE_FILE"
    if [ "$matched" = "1" ]; then
      writeback_state_file "$kept"
      exit 2
    elif [ "$expired" = "1" ] || [ "$dirty" = "1" ]; then
      writeback_state_file "$kept"
    fi
  fi
  # 旧共享文件不做兼容清理：一会话一文件接通后旧 /tmp/kimi-hook-veto-state.json 不再写入，每轮遍历属无效负荷
  exit 0
fi

[ "$tool" = "Bash" ] || exit 0

# ============ 拦截日志与返回 ============
REPO_ROOT=$(cd "$HOOK_DIR/../.." && pwd)
# 拦截与放行日志写脚本所在仓库 logs/ 目录(自动建立;hook 脚本迁移仓库后日志跟随,不依赖固定路径;
# logs/ 不在 tmp 清理范围,文件名含请勿删除标识,防被当临时文件清理)。测试隔离用 HOOK_LOG_FILE。
LOG_FILE="${HOOK_LOG_FILE:-$REPO_ROOT/logs/hook-拦截日志-请勿删除.md}"
mkdir -p "$REPO_ROOT/logs" 2>/dev/null || true
# 写状态文件供 Stop 事件消费（官方阻断会话模式）：PreToolUse 拒绝（refer_user/deny/backup_gate/discipline 全部）
# 后记录本会话拦截，模型准备结束本轮时 Stop 检查到记录 → 阻断并注入 user 消息。
# 系统层级：一会话一文件（HOOK_STATE_DIR/<session_id>.json），会话隔离，避免共享文件泄露子代理上下文；3600-7200 秒硬窗口覆盖 2 小时任务。
# 测试隔离：HOOK_STATE_FILE 环境变量（单文件测试时覆盖默认目录文件）。
record_veto() {  # record_veto <action> <label> —— 追加写（多槽：每行一条 JSON，一轮多次拦截全部保留）
  local act="$1" lbl="$2" f
  # 空 session 不写：真实链路必有 session_id，空 session 记录无法被任何 Stop 消费，只会积累污染
  [ -n "$session" ] || return 0
  f=$(state_file_path)
  # 测试隔离（HOOK_STATE_FILE）形态不创建真实目录；仅目录形态保证存在
  if [ -z "${HOOK_STATE_FILE:-}" ]; then mkdir -p "$HOOK_STATE_DIR" 2>/dev/null || true; fi
  # 原子追加：全会话共享文件的并发交叉在此已消除（一会话一文件天然隔离）；仍用 >> 追加，目录已保证存在
  # cmd 字段记录具体命令串（Stop 消息点名用）；jq 构造保证 JSON 合法（引号/反斜杠转义），fallback sed 转义
  if command -v jq >/dev/null 2>&1; then
    jq -nc --arg s "$session" --arg a "$act" --arg l "$lbl" --arg c "$cmd" --argjson t "$(date +%s)" \
      '{session_id:$s, action:$a, label:$l, cmd:$c, ts:$t}' >> "$f" 2>/dev/null || true
  else
    local esc
    esc=$(printf '%s' "$cmd" | sed 's/\\/\\\\/g; s/"/\\"/g')
    printf '{"session_id":"%s","action":"%s","label":"%s","cmd":"%s","ts":%s}\n' \
      "$session" "$act" "$lbl" "$esc" "$(date +%s)" >> "$f" 2>/dev/null || true
  fi
}
# 放行留痕:backup_gate 校验通过时记录放行依据(哪个工作区的哪个备份包、生成于几秒前)。
# fail-open:写失败不阻断放行。测试隔离用 HOOK_ALLOW_LOG_FILE。
ALLOW_LOG="${HOOK_ALLOW_LOG_FILE:-$REPO_ROOT/logs/hook-放行日志-请勿删除.md}"
record_allow() {  # record_allow <依据描述>
  local desc="$1" log_cmd="$cmd"
  if [ "${HOOK_LOG:-1}" != "0" ]; then
    if [ "${#log_cmd}" -gt 400 ]; then log_cmd="${log_cmd:0:400}...(truncated)"; fi
    log_cmd=$(printf '%s' "$log_cmd" | tr '\n' ' ' | tr -s ' ')
    mkdir -p "$REPO_ROOT/logs" 2>/dev/null || true
    printf '%s | 放行 | 依据: %s | 命令: %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$desc" "$log_cmd" >> "$ALLOW_LOG" 2>/dev/null || true
  fi
}
intercept_exit() {
  if [ "${HOOK_LOG:-1}" != "0" ]; then
    # 日志写入：命令限长 5000 字符并压缩换行——多行命令全文直写会使日志体量虚增
    local log_cmd="$cmd"
    if [ "${#log_cmd}" -gt 5000 ]; then log_cmd="${log_cmd:0:400}...(truncated)"; fi
    log_cmd=$(printf '%s' "$log_cmd" | tr '\n' ' ' | tr -s ' ')
    printf '%s | 区域%s | %s | 命令: %s | %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" "$2" "$log_cmd" "$3" >> "$LOG_FILE" 2>/dev/null || true
  fi
  exit 2
}

# ============ 调分析器（node + tree-sitter-bash 语法树，判定层在 bash-analyzer.mjs） ============
# 分析器输出：stdout JSON {action:"refer_user|deny|backup_gate|discipline", region, label, reason} 或 {action:"allow"}
# fail-open 备用行为：node 不可用 / 分析器异常 / 输出不可解析 → 放行（与官方 hook 设计一致）
ANALYSIS=$(printf '%s' "$cmd" | node "$ANALYZER" 2>/dev/null)
if [ -z "$ANALYSIS" ]; then
  exit 0
fi

analysis_field() {  # analysis_field <field> —— 从 $ANALYSIS 提取字段值，单一来源
  local f="$1"
  if command -v jq >/dev/null 2>&1 && [ "${HOOK_NO_JQ:-0}" != "1" ]; then
    case "$f" in
      action) printf '%s' "$ANALYSIS" | jq -r '.action // "allow"' 2>/dev/null ;;
      region) printf '%s' "$ANALYSIS" | jq -r '.region // ""' 2>/dev/null ;;
      label) printf '%s' "$ANALYSIS" | jq -r '.label // ""' 2>/dev/null ;;
      reason) printf '%s' "$ANALYSIS" | jq -r '.reason // ""' 2>/dev/null ;;
    esac
  else
    case "$f" in
      action) printf '%s' "$ANALYSIS" | sed -n 's/.*"action"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 ;;
      region) printf '%s' "$ANALYSIS" | sed -n 's/.*"region"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 ;;
      label) printf '%s' "$ANALYSIS" | sed -n 's/.*"label"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 ;;
      reason) printf '%s' "$ANALYSIS" | sed -n 's/.*"reason"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 ;;
    esac
  fi
}
act=$(analysis_field action)
region=$(analysis_field region)
label=$(analysis_field label)
reason=$(analysis_field reason)
[ -z "$act" ] && act="allow"

# ============ 裁决（优先级序 refer_user → deny → backup_gate → discipline） ============
# 审计式阻止语气：直接指出 AI 正在做什么、为什么错、必须怎么做。
# 官方 Stop 的实现本质 = 用 user 角色消息提高 AI 对拦截的重视权重——消息即审计意见。
# 1. 交还用户（AI 做不到或越权）
if [ "$act" = "refer_user" ]; then
  record_veto "$act" "$label"
  echo "警告：你正在尝试执行超出 AI 授权范围的操作（$label）。命令：<$cmd>。此操作需要用户权限，AI 会话无权执行。立即停止，向用户说明你要做什么；不得换命令绕过。用户决定后由用户本人执行。" >&2
  intercept_exit "$region" "$label" "$reason"
fi
# 2. 彻底拦截（不可逆）
if [ "$act" = "deny" ]; then
  record_veto "$act" "$label"
  echo "严重警告：你正在尝试执行彻底不可逆的操作（$label）。命令：<$cmd>——删除数据、格式化存储、重启关机或任意代码执行，执行后无法恢复。已强制拦截。立即停止；禁止用内联代码（-c/-e/-r）、命令替换、解释器管道绕过（内容不可审）。正当替代：删除用 gio trash（可恢复）；确需执行的复杂命令写进脚本文件执行（内容可审，由用户在场确认）。如确需执行原始命令，必须向用户说明后果，由用户本人操作。" >&2
  intercept_exit "$region" "$label" "$reason"
fi
# 3. 可逆破坏（备份校验）
if [ "$act" = "backup_gate" ]; then
  if ! mountpoint -q "$MOUNT_POINT"; then
    record_veto "$act" "$label"
    echo "警告：你正在尝试破坏性操作（$label）。命令：<$cmd>。它可逆但依赖外部备份，而备份设备当前未挂载（$MOUNT_POINT）。已拦截。先执行 bash backup-repo.sh 完成备份，再重试。" >&2
    intercept_exit "$region" "备份校验-未挂载" "外部备份设备未挂载"
  fi
  # 遍历全部工作区映射：取各备份目录最新包，以备份日志的 verify_tar=ok 结论判有效，再查新鲜窗口。
  # 配对：备份包文件名的时间戳对同时间戳的备份日志（不看日志 out= 行，历史日志有命名错位）。
  # 只看各目录最新一个包：最新一次备份失败时该工作区视为无有效备份（拦截并要求重跑），不回溯更旧的包。
  ANY_TAR=0
  FRESH_DESC=""
  MIN_ELAPSED=""
  while IFS='|' read -r bdir pat wname; do
    [ -z "$bdir" ] && continue
    dir="$bdir"
    [ -n "$BACKUP_DIR_OVERRIDE" ] && dir="$BACKUP_DIR_OVERRIDE"
    LATEST_TAR=$(ls -t "$dir"/$pat 2>/dev/null | head -1)
    [ -z "$LATEST_TAR" ] && continue
    ANY_TAR=1
    TAR_MTIME=$(stat -c '%Y' "$LATEST_TAR" 2>/dev/null || echo 0)
    NOW=$(date +%s)
    ELAPSED=$((NOW - TAR_MTIME))
    if [ -z "$MIN_ELAPSED" ] || [ "$ELAPSED" -lt "$MIN_ELAPSED" ]; then MIN_ELAPSED="$ELAPSED"; fi
    base=$(basename "$LATEST_TAR")
    stamp="${base##*-auto-}"
    stamp="${stamp%.tar}"
    LOGF=$(ls "$dir"/logs/*-"${stamp}".log 2>/dev/null | head -1)
    [ -z "$LOGF" ] && continue
    grep -q '^verify_tar=ok' "$LOGF" 2>/dev/null || continue
    if [ "$ELAPSED" -le "$WINDOW_SEC" ]; then
      FRESH_DESC="工作区:$wname 备份包:$base 生成于 ${ELAPSED}s 前（日志结论 verify_tar=ok）"
      break
    fi
  done <<< "$BACKUP_TARGETS"
  if [ -z "$FRESH_DESC" ]; then
    record_veto "$act" "$label"
    if [ "$ANY_TAR" = "0" ]; then
      echo "警告：你正在尝试破坏性操作（$label）。命令：<$cmd>。而全部工作区的备份目录中都没有自动备份 tar。已拦截。请先检查备份目录的最后生成时间二次确认，再执行对应仓库根目录的备份脚本生成备份，再重试。" >&2
      intercept_exit "$region" "备份校验-无备份" "全部备份目录无 tar"
    else
      echo "警告：你正在尝试破坏性操作（$label）。命令：<$cmd>。任意工作区的最近备份生成于 ${MIN_ELAPSED}s 前，或其备份日志无 verify_tar=ok 有效结论，当前没有可用的新鲜备份。已拦截。请先检查备份目录的最后生成时间二次确认，再执行对应仓库根目录的备份脚本生成新备份，再重试。" >&2
      intercept_exit "$region" "备份校验-超窗口" "备份超过 ${WINDOW_SEC}s 窗口或无有效结论"
    fi
  fi
  record_allow "$FRESH_DESC"
fi
# 4. 纪律（写入强制 Edit/Write / 证据强制全量）
if [ "$act" = "discipline" ]; then
  record_veto "$act" "$label"
  if [ "$region" = "11" ]; then
    echo "警告：你正在用 shell 重定向写文件（$label）。命令：<$cmd>。这会绕过写入验证——写错位置静默失败、不可察觉。已拦截。写文件必须用 Edit/Write 工具（有前后缀验证，失败可察觉）。" >&2
  elif [ "$reason" = "证据截断" ]; then
    echo "警告：你正在截断命令输出（$label）。命令：<$cmd>。截断即丢失证据，正在增加结论不确定性。已拦截。必须全量查看：先 wc -l 看总量，再全量输出（输出可翻页，有完整日志文件可读）。" >&2
  else
    echo "警告：你正在通过筛选/组合筛选命令输出（$label）增加不确定性——组合筛选即多重预设叠加、证据破坏最大化。命令：<$cmd>。已拦截。必须全量处理：排除用 grep -E 正向匹配，组合筛选分步执行。" >&2
  fi
  intercept_exit "$region" "$label" "$reason"
fi

exit 0
