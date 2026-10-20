#!/usr/bin/env bash
# kimi-code hook：Bash 命令守卫 + Stop 阻断（tree-sitter-bash 分析层）
# 职责:Bash 命令拦截(config.toml 当次实测只注册 PreToolUse,matcher=^Bash$)。
#       Stop 注册已撤(Stop 注入无法区分会话、会误达其他会话,且与拦截提示重复),
#       Stop 分支代码保留待恢复,详见 Stop 分支注释;两事件的处理代码同在本文件。
#       未来新职责（Edit/Write 守卫、工具参数层检查等）= 新写 hook 文件（各自 matcher），
#       不扩展本文件（既定职责边界）
# 目的：
#   1. 机器安全（保护系统）：破坏性命令拦截——按可逆性与授权边界分层（refer_user/deny/backup_gate）
#   2. 结论可验证（保护分析结论）：截断/筛选/组合拦截（discipline）——本仓库 Wi-Fi 栈是静默失败系统
#      （MCU 手册证据：假成功/吞错/死回调/日志与实现不符），"看起来正常"的输出不可信，
#      完整原始数据是唯一可靠基础。组合筛选 = 预设多重叠加 = 证据破坏最大化
# 架构：
#   本文件 = bash 外壳（JSON 解析 / 调分析器 / 备份校验 / 裁决输出 / 拦截与放行日志）
#   bash-analyzer.mjs = node 分析器（tree-sitter-bash 语法树 + 全规则表驱动）——
#   词法分析层用官方语法解析器(tree-sitter-bash):
#   官方 kimi-code 仓库 packages/tree-sitter-bash（built for agent-side command
#   permission analysis; 来源提交 e55608845(2026-07-28, PR #2016)与 ca5cc7621(2026-09-03, 扫描层修复).
#   拷贝为同目录 tree-sitter-bash.mjs(MIT 许可;hash/来源/同步状态/行为契约详见同目录 AGENTS.md)。
#   引号/heredoc/命令替换/绝对路径由语法树天然正确处理。
# 已知漏洞面（诚实声明，不伪装完美）：
#   - fail-open:hook 超时/自身死亡 = 放行且无痕(官方设计) -- hook 自身 bug 就是安全漏洞, 可靠性第一.
#     判定层故障(node 异常/无 node/输出不可解析)已非静默: 崩溃检测留痕故障日志并按 HOOK_CRASH_MODE
#     两态处置(block 默认拦截当下可见 / pass 放行留痕由 crash-notice.sh 延迟提示).
#     仍无痕的面: sh 层崩溃(退出码非 0 非 2)与 hook 超时 -- 自救覆盖不了, 发现途径是拦截日志长期无新增.
#   - 解析降级: tree-sitter 预算耗尽(aborted)时用正则扫描关键危险模式(降级备用), 宁拦勿放.
#     单次性: 每条命令独立解析独立降级, 不需重启, 下一条命令即恢复.
#   - 语义边界:find -exec / xargs 内层命令经 dispatchDestroyInner 全族判定(与顶层同判据);
#     内层 sudo/doas 剥穿找真实命令, 命令位链上的提权词同时命中 privilege(与顶层同语义,
#     归并后 refer_user 优先; 裁决依据: refer_user 判据是授权, sudo 恒触发授权轴)
#   - 复杂命令大多放行——原 permission 备用层 v2 引擎下失效
#     （官方源码实证：addRules 零调用方，[[permission.deny]] 规则不注入运行时），
#     现防线只剩用户在场
# 临时停用(用户本人操作, 本段未当次实测): 注释 config.toml 的 [[hooks]] 段后重启 kimi-code CLI
#   即停止拦截, 恢复注释并重启即恢复; 停用期间无自动防线, 操作风险自负。
# 协议：stdin = JSON（snake_case）：hook_event_name/session_id/cwd/tool_name/tool_input
#   退出码：0 放行 / 2 阻止（stderr 全文写回上下文给 AI）
# 维护：本文件注释即当前状态的完整描述；历史变更依据见 git log
set -u

# ============ 常量（外壳只保留备份校验相关；阈值/名单在 bash-analyzer.mjs） ============
# ---- 受保护工作区的备份映射(备份校验的唯一数据源) ----
# 每行:备份目录|备份包名模式|工作区标识(放行留痕与日志用)。依据各仓备份脚本与备份目录实况:
#   旧仓 backup-repo.sh / immortalwrt 仓 backup-repo.sh / kimi-code 仓 kimicode-backup-repo.sh。
# 校验语义:任一工作区有 WINDOW_SEC 内新鲜备份即放行,不区分破坏对象——简单优先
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
WINDOW_STATE_SEC=7200                   # 状态文件消费窗口(秒), 允许范围 3600-7200, 当前取 2 小时
HOOK_STATE_DIR="${HOOK_STATE_DIR:-/home/rz/.kimi-code/hooklogs}"  # 系统层级一会话一文件目录（按 session_id 分文件，会话隔离）
HOOK_DIR=$(cd "$(dirname "$0")" && pwd)
# HOOK_ANALYZER 测试隔离口(与 HOOK_LOG_FILE 同族):指向替代分析器脚本以注入故障形态, 生产不设
ANALYZER="${HOOK_ANALYZER:-$HOOK_DIR/bash-analyzer.mjs}"

JSON=$(cat)

# 注：payload 的 cwd 字段是 bootstrap cwd，不可靠；hook 全局执行不区分仓库位置。
# payload 字段提取单一来源(与 extract_field 同构; 内部提取用 head -1 取首匹配, 不属证据截断纪律的对象)
# 职责: payload 四字段的 jq/sed 双路径收敛于此, 新增字段只加 case 分支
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
# 会话短标识(留痕定位用): session_id 形如 session_<uuid>, 去 session_ 前缀取 UUID 头 8 位
#   (直接取前 8 位会恒得字面量 session_ 无定位价值); 无前缀格式原样取 8 位
SESSION_SHORT="${session#session_}"
SESSION_SHORT="${SESSION_SHORT:0:8}"

# ============ 事件分流：Stop（官方阻断会话模式） ============
# 语义（官方 hooks.md + externalHooksService.ts 的 Stop 处理段）：模型准备结束本轮时触发，
# 阻断后注入 user 消息让模型继续。matcher 匹配空字符串（全开全关）。
# 本 hook 的 Stop 职责：PreToolUse 拒绝操作（refer_user/deny/backup_gate/discipline 全部）后写状态文件，
# Stop 时若有本会话未消费的记录 → 阻断（exit 2，stderr 为注入消息，按类型给警告），并消费记录。
# 目的：PreToolUse 的 stderr 是工具错误结果（AI 可忽略），Stop 注入 user 角色消息（AI 无法忽视）——
# 用官方 user 消息通道提高 AI 对拦截的重视权重（全部类型统一走此通道）。
# 防循环：记录一次性 + 官方 stopHookContinuationUsed 锁。

# Stop 注入文案 = 状态文件的 text 字段(判定层生成, 与 PreToolUse 通道同一套, 不搞两套);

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
# 内部提取用 head -1 取字段首匹配(状态行内字段唯一), 与用户侧证据截断纪律无关
# 职责：从一行状态记录 JSON 中提取指定字段值。消费逻辑（三态判定/窗口检查）只写一遍，
#       字段提取的差异（jq vs sed）收敛在本函数内——改提取方式只改这里。
# 实现：
#   - jq 路径（默认）：jq -r --arg f '.[$f] // empty' ——按字段名取 JSON 值，缺失返回空；
#     对非法 JSON 行 jq 解析失败输出空 → 调用方按损坏记录清理。
#   - sed 路径（HOOK_NO_JQ=1，无 jq 环境降级）：case 按字段名选对应正则提取。
#     已知边界：sed 不校验 JSON 合法性，非法行仍能提取出 session_id 被当异会话保留；
#     cmd 含双引号时 sed 提取在转义引号处截断。
#     text 提取贪婪取行尾最后引号
#     -- 依赖 record_veto 写入时 text 保持 JSON 末位(改字段序须同步改本分支正则)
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
      kind)       printf '%s' "$ln" | sed -n 's/.*"kind"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 ;;
      degraded)   printf '%s' "$ln" | sed -n 's/.*"degraded"[[:space:]]*:[[:space:]]*\(true\|false\).*/\1/p' | head -1 ;;
      text)       printf '%s' "$ln" | sed -n 's/.*"text"[[:space:]]*:[[:space:]]*"\(.*\)".*/\1/p' | head -1 ;;
    esac
  fi
}

# ---- Stop 链路(当前未启用:config.toml 只注册 PreToolUse,本分支不会执行) ----
# 保留不删(未启用备用):状态文件读写与消费逻辑维持原样,恢复启用只需在 config.toml 补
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
    # 实现: 逐行读本会话文件(多槽, 每行一条 JSON: session_id/action/label/cmd/ts/kind/text),
    #       每行经 extract_field 提取字段后按判定归属。
    # 判定顺序（分支互斥，每行只走一支）：
    #   1) 本会话 + 窗口内(ts 距今 <= WINDOW_STATE_SEC) -> matched=1 + 输出 text 注入
    #   2) 本会话 + 窗口外或 ts 缺失 -> expired=1, 静默清理(不注入不 exit 2), 3600-7200 秒覆盖 2 小时任务
    #   3) 异会话（仅旧共享文件形态出现，一会话一文件下不出现）→ kept 追加该行（保留写回，不破坏他人注入）
    #   4) 空 session -> dirty=1, 按损坏记录清理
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
          st_text=$(extract_field text "$line")
          if [ -n "$st_ts" ] && [ $((now - st_ts)) -le $WINDOW_STATE_SEC ]; then
            matched=1
            # 注入文案 = 判定层 text(与 PreToolUse 同一套); 旧格式记录无 text 时按 label 降级一行
            if [ -n "$st_text" ]; then
              printf '%s\n' "$st_text" >&2
            else
              echo "警告:拦截[$st_action] <$st_cmd>($st_label).文案字段缺失(旧格式记录),详见拦截日志." >&2
            fi
          else
            expired=1   # 窗口外或 ts 缺失:静默清理(3600-7200 秒硬窗口覆盖 2 小时任务)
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
record_veto() {  # record_veto <action> <label> -- 追加写(多槽: 每行一条 JSON, 一轮多次拦截全部保留)
  local act="$1" lbl="$2" f
  # 空 session 不写: 真实链路必有 session_id, 空 session 记录无法被任何 Stop 消费, 只会积累污染
  [ -n "$session" ] || return 0
  f=$(state_file_path)
  # 测试隔离(HOOK_STATE_FILE)形态不创建真实目录; 仅目录形态保证存在
  if [ -z "${HOOK_STATE_FILE:-}" ]; then mkdir -p "$HOOK_STATE_DIR" 2>/dev/null || true; fi
  # 追加写: 一会话一文件无并发交叉, >> 追加即可; 目录已保证存在
  # 字段: cmd 点名命令, text 判定层文案(Stop 注入直接输出), kind 形态标识; jq 构造保证 JSON 合法
  if command -v jq >/dev/null 2>&1; then
    jq -nc --arg s "$session" --arg a "$act" --arg l "$lbl" --arg c "$cmd" --arg k "$kind" \
      --arg t "$text" --argjson tstamp "$(date +%s)" \
      '{session_id:$s, action:$a, label:$l, cmd:$c, ts:$tstamp, kind:$k, text:$t}' >> "$f" 2>/dev/null || true
  else
    local esc esc_t
    esc=$(printf '%s' "$cmd" | sed 's/\\/\\\\/g; s/"/\\"/g')
    esc_t=$(printf '%s' "$text" | tr '\n' ' ' | sed 's/\\/\\\\/g; s/"/\\"/g')
    printf '{"session_id":"%s","action":"%s","label":"%s","cmd":"%s","ts":%s,"kind":"%s","text":"%s"}\n' \
      "$session" "$act" "$lbl" "$esc" "$(date +%s)" "$kind" "$esc_t" >> "$f" 2>/dev/null || true
  fi
}
# 日志行的命令字段单行化(压换行, 连续空白并一格; 消费点: record_allow/crash_record/intercept_exit)
log_cmd_single_line() {
  printf '%s' "$cmd" | tr '\n' ' ' | tr -s ' '
}
# 放行留痕:backup_gate 校验通过时记录放行依据(哪个工作区的哪个备份包、生成于几秒前)。
# fail-open:写失败不阻断放行。测试隔离用 HOOK_ALLOW_LOG_FILE。
ALLOW_LOG="${HOOK_ALLOW_LOG_FILE:-$REPO_ROOT/logs/hook-放行日志-请勿删除.md}"
record_allow() {  # record_allow <依据描述>
  local desc="$1" log_cmd
  if [ "${HOOK_LOG:-1}" != "0" ]; then
    log_cmd=$(log_cmd_single_line)
    mkdir -p "$REPO_ROOT/logs" 2>/dev/null || true
    printf '%s | allow-backup | 依据: %s | 命令: %s | ts=%s 会话=%s | 区域%s=%s\n' \
      "$(date '+%Y-%m-%d %H:%M:%S')" "$desc" "$log_cmd" "$(date +%s)" "${SESSION_SHORT}" \
      "$region" "$(region_desc "$region")" >> "$ALLOW_LOG" 2>/dev/null || true
  fi
}
# 判定层故障留痕: node 异常退出/无 node/空输出等 sh 仍活着的故障形态(判定层已死无法自救, 处置在外壳层).
# 独立故障日志, 不混入拦截日志(其语义是拦截留痕)与放行日志(其语义是 backup_gate 依据). 测试隔离用 HOOK_FAULT_LOG_FILE.
FAULT_LOG="${HOOK_FAULT_LOG_FILE:-$REPO_ROOT/logs/hook-故障日志-请勿删除.md}"
crash_record() {  # crash_record <node退出码> <故障摘要> -- 追加一行; 写失败不阻断后续处置
  local log_cmd
  log_cmd=$(log_cmd_single_line)
  mkdir -p "$REPO_ROOT/logs" 2>/dev/null || true
  printf '%s | 判定层故障 | exit=%s | 故障摘要: %s | 命令: %s | ts=%s 会话=%s | 处置=%s\n' \
    "$(date '+%Y-%m-%d %H:%M:%S')" "$1" "$2" "$log_cmd" "$(date +%s)" "${SESSION_SHORT}" \
    "${HOOK_CRASH_MODE:-block}" >> "$FAULT_LOG" 2>/dev/null || true
}
# 判定层故障统一处置(空输出与输出不可解析两形态共用): 留痕 + HOOK_CRASH_MODE 两态(block 拦截/pass 放行)
fault_handle() {  # fault_handle <形态描述> <故障摘要>
  crash_record "$node_rc" "$1; $2"
  if [ "${HOOK_CRASH_MODE:-block}" = "block" ]; then
    printf '%s\n' "判定层故障: $1(node 退出码 ${node_rc}), 命令已拦截. 影响: 本条命令未经安全判定, 故障期间 Bash 工具命令均被拦截. 处置: 停止其他动作, 直接向用户反馈判定层崩溃与上述影响, 后续处理由用户决定. 留痕: logs/hook-故障日志-请勿删除.md" >&2
    exit 2
  fi
  exit 0
}
# 区域文字解释(留痕行末尾给人看; 协议数字仍是主键, 与判定层 R 表语义对齐)
# 维护指引: mjs 的 R 表新增 region 协议值时, 必须同步在本函数追加对应文字行 --
#   两表并行无机械保障, 漏加的表现是留痕行显示"区域N=未映射"(region_desc 让缺陷显形)
region_desc() {
  case "$1" in
    1) printf '提权' ;;
    2) printf '远程连接传输' ;;
    3) printf '管道执行远程代码' ;;
    4) printf '系统重启关机挂起' ;;
    5) printf 'crontab删除全部定时任务' ;;
    6) printf '删除与清空' ;;
    7) printf 'mv移动覆盖' ;;
    8) printf '存储设备操作' ;;
    9) printf '进程终止' ;;
    10) printf 'git' ;;
    11) printf '写入强制' ;;
    12) printf '覆盖清空' ;;
    13) printf '证据截断筛选' ;;
    14) printf '任意代码执行' ;;
    15) printf '安装软件询问' ;;
    *) printf '未映射' ;;
  esac
}

intercept_exit() {
  if [ "${HOOK_LOG:-1}" != "0" ]; then
    # 留痕格式: 命令完整不截断只压换行; 带 kind/ts/会话短标识(去 session_ 前缀的 UUID 头 8 位), 区域文字解释放行末尾
    local log_cmd
    log_cmd=$(log_cmd_single_line)
    printf '%s | %s | %s | 命令: %s | %s | kind=%s | ts=%s 会话=%s | 区域%s=%s\n' \
      "$(date '+%Y-%m-%d %H:%M:%S')" "$act" "$2" "$log_cmd" "$3" "$kind" \
      "$(date +%s)" "${SESSION_SHORT}" "$1" "$(region_desc "$1")" >> "$LOG_FILE" 2>/dev/null || true
  fi
  exit 2
}

# ============ 调分析器（node + tree-sitter-bash 语法树，判定层在 bash-analyzer.mjs） ============
# 分析器输出:stdout JSON {action:"refer_user|deny|backup_gate|discipline", region, label, reason, kind, degraded, text} 或 {action:"allow", degraded}
#   (text 为教学文案只在拦截时带; 字段语义与 kind 取值域以 bash-analyzer.mjs 文件头协议注释为准)
#   跨文件同步(无法自动同步, 互指注释): 改 mjs 输出字段或字段序, 必须同步本文件 analysis_field
#   的 jq/sed 分支与本注释、以及 mjs 文件头协议注释; text 必须保持 JSON 末位 -- 本文件 sed
#   提取 text 贪婪取行尾最后引号依赖该顺序(改字段序时同步改提取正则)
# fail-open 备用行为：node 不可用 / 分析器异常 / 输出不可解析 → 放行（与官方 hook 设计一致）
# 崩溃检测: 捕获 node 退出码与 stderr 摘要供故障定位(三信息源: 退出码/stderr/输出内容).
# 空输出即判定层未产生协议输出(node 异常退出/node 不存在/异常空输出), 按故障处置并留痕.
err_tmp=$(mktemp)
ANALYSIS=$(printf '%s' "$cmd" | node "$ANALYZER" 2>"$err_tmp")
node_rc=$?
node_err=$(tr '\n' ' ' < "$err_tmp")
node_err="${node_err:0:200}"
rm -f "$err_tmp"
if [ -z "$ANALYSIS" ]; then
  # HOOK_CRASH_MODE: block=故障即拦截(默认, 防线失效宁拦勿放); pass=故障放行留痕(提示由 crash-notice.sh 延迟补).
  fault_handle "bash-analyzer.mjs 未产生判定输出" "$node_err"
fi

analysis_field() {  # analysis_field <field> -- 从 $ANALYSIS 提取字段值, 单一来源(协议字段全含, 能力面覆盖七个字段; 主流程当前只取 action/region/label/reason/kind/text, degraded 分支保留供消费方使用)
  local f="$1"
  if command -v jq >/dev/null 2>&1 && [ "${HOOK_NO_JQ:-0}" != "1" ]; then
    case "$f" in
      action) printf '%s' "$ANALYSIS" | jq -r '.action // "allow"' 2>/dev/null ;;
      region) printf '%s' "$ANALYSIS" | jq -r '.region // ""' 2>/dev/null ;;
      label) printf '%s' "$ANALYSIS" | jq -r '.label // ""' 2>/dev/null ;;
      reason) printf '%s' "$ANALYSIS" | jq -r '.reason // ""' 2>/dev/null ;;
      kind) printf '%s' "$ANALYSIS" | jq -r '.kind // ""' 2>/dev/null ;;
      degraded) printf '%s' "$ANALYSIS" | jq -r '.degraded // false' 2>/dev/null ;;
      text) printf '%s' "$ANALYSIS" | jq -r '.text // ""' 2>/dev/null ;;
    esac
  else
    case "$f" in
      action) printf '%s' "$ANALYSIS" | sed -n 's/.*"action"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 ;;
      region) printf '%s' "$ANALYSIS" | sed -n 's/.*"region"[[:space:]]*:[[:space:]]*"\{0,1\}\([0-9][0-9]*\)"\{0,1\}.*/\1/p' | head -1 ;;
      label) printf '%s' "$ANALYSIS" | sed -n 's/.*"label"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 ;;
      reason) printf '%s' "$ANALYSIS" | sed -n 's/.*"reason"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 ;;
      kind) printf '%s' "$ANALYSIS" | sed -n 's/.*"kind"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1 ;;
      degraded) printf '%s' "$ANALYSIS" | sed -n 's/.*"degraded"[[:space:]]*:[[:space:]]*\(true\|false\).*/\1/p' | head -1 ;;
      text) printf '%s' "$ANALYSIS" | sed -n 's/.*"text"[[:space:]]*:[[:space:]]*"\(.*\)".*/\1/p' | head -1 ;;
    esac
  fi
}
act=$(analysis_field action)
region=$(analysis_field region)
label=$(analysis_field label)
reason=$(analysis_field reason)
if [ -z "$act" ]; then
  # 输出非空但 action 不可提取(非 JSON 垃圾/截断输出) -- 判定层输出不可解析, 与空输出同族按故障处置
  fault_handle "bash-analyzer.mjs 输出不可解析" "输出摘要: ${ANALYSIS:0:120}"
fi
text=$(analysis_field text)
kind=$(analysis_field kind)

# ============ 裁决(case 字面量分派; 裁决桶序 refer_user > deny > backup_gate > discipline 在判定层) ============
# 拦截三档(refer_user/deny/discipline)同骨架合并一枝: 留痕 + 输出判定层 text + 拦截日志 + exit 2;
#   日志与状态文件的 act 字段取 $act 真实值, 档位语义不因合并丢失.
# 文案 = 判定层 text 字段(PreToolUse stderr 与 Stop 注入同一套, 不搞两套);
#   backup_gate 三态是 sh 独有的校验结果信息(未挂载/无备份/超窗口), 该档保留 sh 文案。
case "$act" in
  refer_user|deny|discipline)
    record_veto "$act" "$label"
    printf '%s\n' "$text" >&2
    intercept_exit "$region" "$label" "$reason"
    ;;
  backup_gate)
    if ! mountpoint -q "$MOUNT_POINT"; then
      record_veto "$act" "$label"
      echo "警告:你正在尝试破坏性操作($label).命令:<$cmd>.它可逆但依赖外部备份,而备份设备当前未挂载($MOUNT_POINT).已拦截.先执行 bash backup-repo.sh 完成备份,再重试." >&2
      intercept_exit "$region" "备份校验-未挂载" "外部备份设备未挂载"
    fi
    # 遍历全部工作区映射：取各备份目录最新包，以备份日志的 verify_tar=ok 结论判有效，再查新鲜窗口。
    # 配对:备份包文件名的时间戳对同时间戳的备份日志(不看日志 out= 行 -- 历史日志的 out= 行与包名时间戳不一致)。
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
        echo "警告:你正在尝试破坏性操作($label).命令:<$cmd>.而全部工作区的备份目录中都没有自动备份 tar.已拦截.请先检查备份目录的最后生成时间二次确认,再执行对应仓库根目录的备份脚本生成备份,再重试." >&2
        intercept_exit "$region" "备份校验-无备份" "全部备份目录无 tar"
      else
        echo "警告:你正在尝试破坏性操作($label).命令:<$cmd>.全部工作区中最新的备份包生成于 ${MIN_ELAPSED}s 前, 但它超出 ${WINDOW_SEC}s 窗口或备份日志无 verify_tar=ok 有效结论,当前没有可用的新鲜备份.已拦截.请先检查备份目录的最后生成时间二次确认,再执行对应仓库根目录的备份脚本生成新备份,再重试." >&2
        intercept_exit "$region" "备份校验-超窗口" "备份超过 ${WINDOW_SEC}s 窗口或无有效结论"
      fi
    fi
    record_allow "$FRESH_DESC"
    ;;
  *)
    # 未知 action(协议外新档值或提取异常)与 allow 同走下方 exit 0 放行 -- fail-open 方向,
    #   与官方 hook 异常放行一致; mjs 新增档值时必须在此登记分支, 否则新档值静默放行
    ;;
esac

exit 0
