#!/usr/bin/env bash
# kimi-code PreToolUse hook：Bash 命令守卫（2026-08-15 重构版）
# 职责：只处理 Bash 工具（config.toml matcher=^Bash$ 当次实测）——未来新职责（Edit/Write 守卫、
#       工具参数层检查等）= 新写 hook 文件（各自 matcher），不扩展本文件（用户 2026-08-15 定）
# 目的：
#   1. 机器安全（保护系统）：破坏性命令拦截——按可逆性与授权边界分层（ask/dead/backup）
#   2. 结论可验证（保护分析结论）：截断/筛选/组合拦截（soft）——本仓库 Wi-Fi 栈是静默失败系统
#      （MCU 手册证据：假成功/吞错/死回调/日志与实现不符），"看起来正常"的输出不可信，
#      完整原始数据是唯一可靠基础。组合筛选 = 预设多重叠加 = 证据破坏最大化
# 结构（核心在前、辅助在后，用户 2026-08-15 定）：
#   核心区（permission 失效后真正依赖 hook 的语义）：git / 删除 / 写入 / 证据纪律 / 任意代码执行
#   辅助区（兜底性质）：系统命令 / 存储破坏 / 进程强杀 / 越权外发
# 已知漏洞面（诚实声明，不伪装完美）：
#   - fail-open：hook 异常/超时 = 放行（官方设计）——hook 自身 bug 就是安全漏洞，可靠性第一
#   - 近似解析：STRIPPED 剥引号是正则近似，剥不干净 → 宁拦勿放
#   - 形态枚举不完：curl -XHEAD / timeout -s KILL 5 rm / crontab -fr 等登记不覆盖
#   - mv 目标文件名含 -f（mv a /tmp/x-f）误拦；: > /dev/null 误拦——宁拦勿放，登记
#   - 复杂命令大多放行——原 permission 兜底层 v2 引擎下失效（桌面 bug 报告 2026-08-15），
#     现兜底只剩用户在场
# 协议：stdin = JSON（snake_case）：hook_event_name/session_id/cwd/tool_name/tool_input
#   退出码：0 放行 / 2 阻止（stderr 全文写回上下文给 AI）
# 维护：tmp/ai-sessions/20260815-hook维护指南.md（操作手册）/ 20260814-hook工具与变更历史.md（权威记录）
set -u

# ============ 常量区（阈值/名单只改这里） ============
BACKUP_DIR="${HOOK_BACKUP_DIR:-/media/rz/284A-3698/repo-backups-0802}"
MOUNT_POINT="${HOOK_MOUNT_POINT:-/media/rz/284A-3698}"
WINDOW_SEC=300                          # 备份新鲜度窗口（秒）
THRESHOLD_LINES=300                     # head/tail 截断行数阈值（N<300 拦，N≥300 放行）
THRESHOLD_GITLOG=50                     # git log 条数阈值（N≤50 拦）
EXEC_WRAPPERS='command|exec|builtin|env|nohup|time|setsid|nice|timeout'   # 执行器剥离名单
INTERPRETERS='bash|sh|zsh|dash|python3?|node|perl|ruby|php'              # 解释器名单（单一来源）
FILTER_TOOLS='grep|rg|cut|sed|awk|sort|uniq'                              # 组合筛选工具名单
KILL_SIGNALS='9|KILL|SIGKILL'                                            # 强杀信号（kill 判定）
SEND_METHODS='-X[[:space:]]+(POST|PUT|PATCH|DELETE)|-X(POST|PUT|PATCH|DELETE)|-[dT]|--data|--upload-file|-F|--post-data|--post-file'  # 外发送数据方法
SYS_SUB='reboot|poweroff|halt|suspend'                                   # systemctl/init 危险子命令
INTERP_EXEC_PY='os\.system|os\.popen|subprocess|Popen|__import__|exec\('  # python 内联执行特征
INTERP_EXEC_NODE='child_process|spawn|exec\('                             # node 内联执行特征
INTERP_EXEC_PL='system\(|exec\(|open3'                                    # perl 内联执行特征
INTERP_EXEC_RB='system\(|exec\('                                          # ruby 内联执行特征
INTERP_EXEC_PHP='system\(|exec\(|passthru|shell_exec'                     # php 内联执行特征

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
REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
LOG_FILE="$REPO_ROOT/tmp/ai-sessions/hook-拦截日志.md"
intercept_exit() {
  if [ "${HOOK_LOG:-1}" != "0" ]; then
    printf '%s | 区域%s | %s | 命令: %s | %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" "$2" "$cmd" "$3" >> "$LOG_FILE" 2>/dev/null || true
  fi
  exit 2
}

# ============ 词法扫描器（bash 语义必需：识别全部命令位置） ============
# 逐字符状态机：跳过单引号/双引号/注释/heredoc 内容，穿透 $()/反引号/进程替换（递归扫描内部），
# 识别分隔符（; & && || | |& 换行）、控制关键字、分组符、赋值前缀后的命令位置。
# 输出平行数组：SCAN_CMDS（命令名）/ SCAN_SEGS（段内容）/ SCAN_HEREDOC（段是否关联 heredoc）
SCAN_CMDS=()
SCAN_SEGS=()
SCAN_HEREDOC=()

find_matching_paren() {
  local s start n i d ch
  s="$1"; start="$2"; n=${#1}; i=$((start+1)); d=1
  while [ $i -lt $n ]; do
    ch="${s:i:1}"
    case "$ch" in
      '(') d=$((d+1)) ;;
      ')') d=$((d-1)); if [ "$d" -le 0 ]; then printf '%d' "$i"; return 0; fi ;;
      "'") i=$((i+1)); while [ $i -lt $n ] && [ "${s:i:1}" != "'" ]; do i=$((i+1)); done ;;
      '"') i=$((i+1)); while [ $i -lt $n ] && [ "${s:i:1}" != '"' ]; do [ "${s:i:1}" = '\' ] && i=$((i+1)); i=$((i+1)); done ;;
      '`') i=$((i+1)); while [ $i -lt $n ] && [ "${s:i:1}" != '`' ]; do i=$((i+1)); done ;;
    esac
    i=$((i+1))
  done
  printf '%d' -1
}

find_matching_backtick() {
  local s start n i
  s="$1"; start="$2"; n=${#1}; i=$((start+1))
  while [ $i -lt $n ]; do
    if [ "${s:i:1}" = '`' ]; then printf '%d' "$i"; return 0; fi
    i=$((i+1))
  done
  printf '%d' -1
}

is_space() { case "$1" in ' '|$'\t'|$'\n') return 0 ;; *) return 1 ;; esac; }
is_meta()  { case "$1" in '|'|'&'|';'|'<'|'>'|'('|')'|'{'|'}'|'`'|'$'|'"'|"'") return 0 ;; *) return 1 ;; esac; }

# 前导反斜杠奇偶判断（奇数=转义字面量不执行，偶数=未转义执行）
is_escaped() {
  local s="$1" i="$2" cnt=0 j=$((i-1))
  while [ $j -ge 0 ] && [ "${s:j:1}" = '\' ]; do
    cnt=$((cnt+1)); j=$((j-1))
  done
  [ $((cnt % 2)) -eq 1 ]
}

scan_cmd() {
  local s="$1" n=${#1} i=0 ch
  local state="NORMAL" hd_word="" hd_line="" hd_pending=0
  local seg="" seg_cmd="" have_cmd=0 at_cmd=1
  local word="" hd_seen=0

  emit() {
    if [ "$have_cmd" = 1 ] && [ -n "$seg_cmd" ]; then
      SCAN_CMDS+=("$seg_cmd")
      SCAN_SEGS+=("$seg")
      SCAN_HEREDOC+=("$hd_seen")
    fi
    seg=""; seg_cmd=""; have_cmd=0; at_cmd=1; hd_seen=0
  }
  add() { seg+="$1"; }

  while [ $i -lt $n ]; do
    ch="${s:i:1}"
    case "$state" in
      COMMENT)
        if [ "$ch" = $'\n' ]; then state="NORMAL"; at_cmd=1; fi
        i=$((i+1)); continue ;;
      SQUOTE)
        if [ "$ch" = "'" ]; then state="NORMAL"; add "'"; fi
        i=$((i+1)); continue ;;
      DQUOTE)
        case "$ch" in
          '"') state="NORMAL"; add '"' ;;
          '$')
            if is_escaped "$s" "$i"; then i=$((i+1)); continue; fi
            if [ $((i+1)) -lt $n ] && [ "${s:i+1:1}" = "(" ]; then
              if [ $((i+2)) -lt $n ] && [ "${s:i+2:1}" = "(" ]; then
                local d=2 j=$((i+3)) c2
                while [ $j -lt $n ]; do
                  c2="${s:j:1}"
                  if [ "$c2" = "(" ]; then d=$((d+1)); fi
                  if [ "$c2" = ")" ]; then d=$((d-1)); if [ "$d" -le 0 ]; then j=$((j+1)); break; fi; fi
                  j=$((j+1))
                done
                i=$j; continue
              fi
              local mp
              mp=$(find_matching_paren "$s" $((i+1)))
              if [ "$mp" -gt "$i" ]; then
                local inner="${s:i+2:mp-i-2}"
                scan_cmd "$inner"
                i=$((mp+1)); continue
              fi
            fi
            i=$((i+1)); continue ;;
          '`')
            if is_escaped "$s" "$i"; then i=$((i+1)); continue; fi
            local bt
            bt=$(find_matching_backtick "$s" "$i")
            if [ "$bt" -gt "$i" ]; then
              local inner2="${s:i+1:bt-i-1}"
              scan_cmd "$inner2"
              i=$((bt+1)); continue
            fi
            i=$((i+1)); continue ;;
          *) i=$((i+1)); continue ;;
        esac
        i=$((i+1)); continue ;;
      HEREDOC)
        if [ "$ch" = $'\n' ]; then
          if [ "$hd_line" = "$hd_word" ]; then state="NORMAL"; at_cmd=1; fi
          hd_line=""
        else
          hd_line+="$ch"
        fi
        i=$((i+1)); continue ;;
    esac

    case "$ch" in
      $'\n')
        if [ "$hd_pending" = "1" ]; then state="HEREDOC"; hd_pending=0; hd_line=""
        else emit; fi
        i=$((i+1)); continue ;;
      ' '|$'\t') i=$((i+1)); continue ;;
      '#') state="COMMENT"; i=$((i+1)); continue ;;
      "'") state="SQUOTE"; add "'"; i=$((i+1)); continue ;;
      '"') state="DQUOTE"; add '"'; i=$((i+1)); continue ;;
      '`')
        if is_escaped "$s" "$i"; then i=$((i+1)); continue; fi
        local bt2
        bt2=$(find_matching_backtick "$s" "$i")
        if [ "$bt2" -gt "$i" ]; then
          local inner3="${s:i+1:bt2-i-1}"
          scan_cmd "$inner3"
          i=$((bt2+1)); continue
        fi
        i=$((i+1)); continue ;;
      '$')
        if is_escaped "$s" "$i"; then i=$((i+1)); continue; fi
        if [ $((i+1)) -lt $n ] && [ "${s:i+1:1}" = "{" ]; then
          local j2=$((i+2)) d3=1 c4
          while [ $j2 -lt $n ]; do
            c4="${s:j2:1}"
            if [ "$c4" = "{" ]; then d3=$((d3+1)); fi
            if [ "$c4" = "}" ]; then d3=$((d3-1)); if [ "$d3" -le 0 ]; then j2=$((j2+1)); break; fi; fi
            j2=$((j2+1))
          done
          i=$j2; continue
        fi
        if [ $((i+1)) -lt $n ] && [ "${s:i+1:1}" = "(" ]; then
          if [ $((i+2)) -lt $n ] && [ "${s:i+2:1}" = "(" ]; then
            local d4=2 j3=$((i+3)) c5
            while [ $j3 -lt $n ]; do
              c5="${s:j3:1}"
              if [ "$c5" = "(" ]; then d4=$((d4+1)); fi
              if [ "$c5" = ")" ]; then d4=$((d4-1)); if [ "$d4" -le 0 ]; then j3=$((j3+1)); break; fi; fi
              j3=$((j3+1))
            done
            i=$j3; continue
          fi
          local mp2
          mp2=$(find_matching_paren "$s" $((i+1)))
          if [ "$mp2" -gt "$i" ]; then
            local inner4="${s:i+2:mp2-i-2}"
            scan_cmd "$inner4"
            i=$((mp2+1)); continue
          fi
        fi
        i=$((i+1)); continue ;;
      '<'|'>')
        if is_escaped "$s" "$i"; then i=$((i+1)); continue; fi
        if [ $((i+1)) -lt $n ] && [ "${s:i+1:1}" = "(" ]; then
          local mp3
          mp3=$(find_matching_paren "$s" $((i+1)))
          if [ "$mp3" -gt "$i" ]; then
            local inner5="${s:i+2:mp3-i-2}"
            scan_cmd "$inner5"
            i=$((mp3+1)); continue
          fi
        fi
        if [ "$ch" = "<" ] && [ $((i+1)) -lt $n ] && [ "${s:i+1:1}" = "<" ]; then
          local k2=$((i+2))
          if [ $k2 -lt $n ] && [ "${s:k2:1}" = "-" ]; then k2=$((k2+1)); fi
          if [ $k2 -lt $n ] && [ "${s:k2:1}" = "<" ]; then
            while [ $k2 -lt $n ] && [ "${s:k2:1}" != $'\n' ]; do k2=$((k2+1)); done
            i=$k2; continue
          fi
          local hw=""
          while [ $k2 -lt $n ] && { case "${s:k2:1}" in ' '|$'\t') true ;; *) false ;; esac; }; do k2=$((k2+1)); done
          while [ $k2 -lt $n ]; do
            local c6="${s:k2:1}"
            if is_space "$c6" || is_meta "$c6"; then break; fi
            hw+="$c6"; k2=$((k2+1))
          done
          hd_word="$hw"; hd_line=""; hd_pending=1; hd_seen=1
          i=$k2; continue
        fi
        local k3=$((i+1)) redir="$ch"
        local redir_at_cmd=$at_cmd
        while [ $k3 -lt $n ] && { case "${s:k3:1}" in '<'|'>') true ;; *) false ;; esac; }; do
          redir+="${s:k3:1}"; k3=$((k3+1))
        done
        if [ "$ch" = ">" ] || [ "$ch" = "<" ]; then
          local kfd=$((i-1))
          if [ $kfd -ge 0 ] && printf '%s' "${s:kfd:1}" | grep -qE '[0-9]'; then
            redir="${s:kfd:1}$redir"
            redir_at_cmd=0
          fi
        fi
        if [ $k3 -lt $n ] && [ "${s:k3:1}" = "&" ]; then
          redir+="&"; k3=$((k3+1))
          while [ $k3 -lt $n ] && { case "${s:k3:1}" in '<'|'>') true ;; *) false ;; esac; }; do
            redir+="${s:k3:1}"; k3=$((k3+1))
          done
          redir_at_cmd=0
        fi
        while [ $k3 -lt $n ] && { case "${s:k3:1}" in ' '|$'\t') true ;; *) false ;; esac; }; do k3=$((k3+1)); done
        local target=""
        while [ $k3 -lt $n ]; do
          local c7="${s:k3:1}"
          if [ "$c7" = $'\n' ] || is_space "$c7" || is_meta "$c7"; then break; fi
          target+="$c7"; k3=$((k3+1))
        done
        case "$target" in
          /dev/null|/dev/null[0-9]*) : ;;
          *)
            case "$redir" in
              *'&'*) : ;;
              *)
                if [ "$redir_at_cmd" = "1" ] && printf '%s' "$redir" | grep -qE '^[0-9]*>$'; then
                  seg_cmd=">"; have_cmd=1; seg=">"; at_cmd=0
                else
                  add "$redir"
                fi ;;
            esac ;;
        esac
        i=$k3; continue ;;
      ';'|'&'|'|')
        emit
        if [ "$ch" = '&' ] && [ $((i+1)) -lt $n ] && [ "${s:i+1:1}" = "&" ]; then i=$((i+2)); continue; fi
        if [ "$ch" = '|' ] && [ $((i+1)) -lt $n ] && [ "${s:i+1:1}" = "&" ]; then i=$((i+2)); continue; fi
        i=$((i+1)); continue ;;
      '('|')'|'{'|'}')
        emit; i=$((i+1)); continue ;;
      *)
        word=""
        while [ $i -lt $n ]; do
          local c8="${s:i:1}"
          if [ "$c8" = $'\n' ] || is_space "$c8" || is_meta "$c8"; then break; fi
          word+="$c8"; i=$((i+1))
        done
        if [ -z "$word" ]; then continue; fi
        case "$word" in
          'do'|'then'|'else'|'elif'|'in'|'function'|'time'|'!'|'for'|'while'|'until'|'case'|'if'|'select'|'[[')
            emit ;;
          'esac'|'fi'|'done'|']]')
            emit ;;
          *=*)
            if [ "$at_cmd" = 1 ]; then seg+="$word"; seg+=" "; else add " $word"; fi ;;
          *)
            if [ "$at_cmd" = 1 ]; then seg_cmd="$word"; have_cmd=1; seg="$word"; at_cmd=0; else add " $word"; fi ;;
        esac
        continue ;;
    esac
  done
  emit
}

scan_cmd "$cmd"

# ============ 工具函数 ============
strip_exec_seg() {  # 剥离执行器/选项/赋值/数字参数，返回真实命令名
  local seg="$1" s
  s=$(printf '%s' "$seg" | sed -E 's/^[[:space:]]+//; s/^[^[:space:]]+[[:space:]]+//')
  while printf '%s' "$s" | grep -qE '^(-{1,2}[^[:space:]]+|[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]+|[0-9]+[smhd]?)([[:space:]]|$)'; do
    s=$(printf '%s' "$s" | sed -E 's/^(-{1,2}[^[:space:]]+|[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]+|[0-9]+[smhd]?)[[:space:]]*//')
  done
  printf '%s' "$s"
}

seg_word() {
  local s="$1"
  s="${s#"${s%%[![:space:]]*}"}"
  printf '%s' "${s%%[[:space:]]*}"
}

extract_all_nums() {  # 提取全部匹配数字（每行一个）——遍历比较，不取第一个
  local seg="$1" pattern="$2" m num
  while IFS= read -r m; do
    [ -z "$m" ] && continue
    num=$(printf '%s' "$m" | grep -oE '[0-9]+$' || true)
    [ -n "$num" ] && printf '%s\n' "$num"
  done < <(printf '%s' "$seg" | grep -oE "$pattern" || true)
}

git_subcmd() {  # 提取 git 子命令（跳过 -C/-c/--exec-path 选项与赋值前缀）
  local seg="$1" s after
  s=$(printf '%s' "$seg" | sed -E 's/^[[:space:]]+//')
  while printf '%s' "$s" | grep -qE '^[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]+[[:space:]]+'; do
    s=$(printf '%s' "$s" | sed -E 's/^[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]+[[:space:]]+//')
  done
  printf '%s' "$s" | grep -qE '^(git|.*/git)([[:space:]]|$)' || { printf 'no'; return; }
  after=$(printf '%s' "$s" | sed -E 's/^[^[:space:]]+[[:space:]]*//')
  read -r -a args <<< "$after"
  local i=0
  while [ $i -lt ${#args[@]} ]; do
    case "${args[$i]}" in
      -C|-c|--exec-path) i=$((i+2)) ;;
      -*) i=$((i+1)) ;;
      *) printf '%s' "${args[$i]}"; return ;;
    esac
  done
  printf 'none'
}

# ============ 命中收集（动作分桶，首个命中保留） ============
hit_ask=""
hit_dead=""
hit_backup=""
hit_soft=""
hit_pri() {
  case "$1" in
    ask)   [ -n "$hit_ask" ]   || hit_ask="$2|$3|$4" ;;
    dead)  [ -n "$hit_dead" ]  || hit_dead="$2|$3|$4" ;;
    backup) [ -n "$hit_backup" ] || hit_backup="$2|$3|$4" ;;
    soft)  [ -n "$hit_soft" ]  || hit_soft="$2|$3|$4" ;;
  esac
}

# ============ 核心区判定（permission 失效后真正依赖 hook 的语义） ============

# --- git 拦截（表驱动：子命令;动作;触发正则（空=无条件）;豁免正则（命中=放行）） ---
GIT_TABLE=(
  'push;ask;.*;.*--dry-run.*'
  'clean;dead;;'
  'reset;backup;.*(--hard|--soft|--mixed|HEAD).*;.*--abort.*'
  'rebase;backup;;.*--abort.*'
  'branch;backup;.*(-D\b|-f\b|--force).*;'
  'checkout;backup;.*(-B\b|-f\b|--force| -- ).*;'
  'restore;backup;;'
  'tag;backup;.*-d .*;'
  'filter-branch;backup;;'
  'rm;backup;;'
  'pull;backup;;'
  'update-ref;backup;.*-d .*;'
  'stash;backup;.*(clear|drop).*;'
  'worktree;backup;.*remove.*;'
  'gc;backup;;'
  'prune;backup;;'
  'reflog;backup;.*(expire|delete).*;'
)
judge_git() {
  local seg="$1" gsub row sub act trig exempt
  gsub=$(git_subcmd "$seg")
  [ "$gsub" = "no" ] || [ "$gsub" = "none" ] && return 0
  for row in "${GIT_TABLE[@]}"; do
    IFS=';' read -r sub act trig exempt <<< "$row"
    [ "$sub" != "$gsub" ] && continue
    if [ -z "$trig" ] || printf '%s' "$seg" | grep -qE -- "$trig"; then
      if [ -n "$exempt" ] && printf '%s' "$seg" | grep -qE -- "$exempt"; then
        return 0
      fi
      case "$act" in
        ask)    hit_pri ask 10 "向远端推送（git push，仓库与上游为单向 pull-only 关系）" "超出 AI 授权" ;;
        dead)   hit_pri dead 10 "删除未跟踪文件（git clean，不可逆；AI 删文件请用 gio trash）" "彻底不可逆" ;;
        backup) hit_pri backup 10 "git $gsub（可逆破坏，备份后放行）" "可逆破坏待备份" ;;
      esac
      return 0
    fi
  done
  if [ "$gsub" = "log" ]; then  # git log 条数阈值（与 head 阈值统一，50）
    local num
    while IFS= read -r num; do
      [ -z "$num" ] && continue
      if [ "$num" -le "$THRESHOLD_GITLOG" ] 2>/dev/null; then
        hit_pri soft 13 "git log -$num 自带条数限制（≤${THRESHOLD_GITLOG} 条，与 head 阈值一致）" "证据截断"
        break
      fi
    done < <(extract_all_nums "$seg" '( -n ?[0-9]+| -[0-9]+| --max-count[ =]?[0-9]+)' || true)
  fi
}

# --- 删除类 ---
judge_rm()     { hit_pri dead 6 "直接删除（rm，不可逆；删文件请用 gio trash 丢回收站）" "彻底不可逆"; }
judge_unlink() { hit_pri dead 6 "直接删除（unlink，与 rm 单文件同语义，不可逆；删文件请用 gio trash 丢回收站）" "彻底不可逆"; }
judge_truncate() { hit_pri backup 6 "清空文件（truncate，内容可备份恢复；清空日志等正当用途）" "可逆破坏待备份"; }
judge_find() {
  local seg="$1"
  if printf '%s' "$seg" | grep -qE -- '(-delete|-exec[[:space:]]+rm)'; then
    hit_pri dead 6 "批量删除（find -delete / -exec rm）" "彻底不可逆"
  fi
}
judge_xargs() {
  local seg="$1"
  if printf '%s' "$seg" | grep -qE '\brm\b'; then
    hit_pri dead 6 "批量删除（xargs rm 管道批量）" "彻底不可逆"
  fi
}
judge_mv() {
  local seg="$1"
  if printf '%s' "$seg" | grep -qE -- '(-f\b|--force\b|-[bintuv]*f[bintuv]*)'; then
    hit_pri dead 7 "强制覆盖移动（mv -f 及组合形态如 -nf，目标旧内容不可逆丢失；移动请用默认 mv 或 mv -n 不覆盖）" "彻底不可逆"
  fi
}
judge_crontab() {
  local seg="$1"
  if printf '%s' "$seg" | grep -qE -- '(-r|-ir)([[:space:]]|$)'; then
    hit_pri dead 5 "删除全部定时任务（crontab -r/-ir——含仓库每 6 小时自动备份任务，不可逆且无备份；-l/-e 放行）" "彻底不可逆"
  fi
}

# --- 写入强制（shell 重定向写回 → Edit/Write） ---
judge_cat() {
  local seg="$1"
  case "$seg" in
    *'>'*) hit_pri soft 11 "cat 重定向/heredoc 写入（含无空格形态 cat>）" "写入未用 Edit/Write" ;;
  esac
}
judge_echo() {
  local seg="$1"
  case "$seg" in
    *'>'*) hit_pri soft 11 "echo 重定向写入（含无空格形态 echo>）" "写入未用 Edit/Write" ;;
  esac
}
judge_printf() {
  local seg="$1"
  case "$seg" in
    *'>'*) hit_pri soft 11 "printf 重定向写入（含无空格形态 printf>）" "写入未用 Edit/Write" ;;
  esac
}
judge_tee() { hit_pri soft 11 "tee 写文件（命令名即写入；写文件请用 Edit/Write）" "写入未用 Edit/Write"; }
judge_sed() {
  local seg="$1"
  case "$seg" in
    *"sed -i"*) hit_pri soft 11 "sed -i 原地修改" "写入未用 Edit/Write" ;;
    *" -n"*) hit_pri soft 13 "sed -n 已物理禁用（与 awk 同因：head/tail 被拦后实现同款截断）；读文件用 Read 工具（行号锚定、可分段）、提取用 grep -E 正向匹配" "证据截断" ;;
  esac
}
judge_perl() {
  local seg="$1"
  case "$seg" in
    *"perl -pi"*) hit_pri soft 11 "perl -pi 原地修改" "写入未用 Edit/Write" ;;
  esac
}
judge_awk() {
  local seg="$1"
  case "$seg" in
    *'>'*) hit_pri soft 11 "awk 重定向写回（含无空格形态 awk>）" "写入未用 Edit/Write" ;;
  esac
  hit_pri soft 13 "awk 已物理禁用（2026-08-10 用户指令：head/tail 被拦后用 awk 实现同款截断，禁止名单列不完，暂时物理拦截）。读文件用 Read 工具（输出可翻页、有完整日志文件可读）" "证据截断"
}
judge_tr() {
  local seg="$1"
  case "$seg" in
    *'>'*) hit_pri soft 11 "tr 重定向写回（含无空格形态 tr>）" "写入未用 Edit/Write" ;;
  esac
}
judge_sort() {
  local seg="$1"
  case "$seg" in
    *'>'*) hit_pri soft 11 "sort 重定向写回（含无空格形态 sort>）" "写入未用 Edit/Write" ;;
  esac
}
judge_uniq() {
  local seg="$1"
  case "$seg" in
    *'>'*) hit_pri soft 11 "uniq 重定向写回（含无空格形态 uniq>）" "写入未用 Edit/Write" ;;
  esac
}

# --- 证据纪律（截断/筛选/组合 → 强制全量） ---
judge_head() {
  local seg="$1" num m
  while IFS= read -r m; do
    [ -z "$m" ] && continue
    if printf '%s' "$m" | grep -q -- "-c"; then
      hit_pri soft 13 "head -c 字节截断" "证据截断"
      return 0
    fi
    num=$(printf '%s' "$m" | grep -oE '[0-9]+$' || true)
    if [ -z "$num" ]; then
      hit_pri soft 13 "head 无数字参数截断（默认 10 行）" "证据截断"
      return 0
    fi
    if [ "$gitlog_seen" = "1" ] && [ "$num" -gt "$THRESHOLD_GITLOG" ] 2>/dev/null; then
      continue
    fi
    if [ "$num" -lt "$THRESHOLD_LINES" ] 2>/dev/null; then
      hit_pri soft 13 "head -$num 截断（少于 ${THRESHOLD_LINES} 行）" "证据截断"
      return 0
    fi
  done < <(printf '%s' "$seg" | grep -oE '\bhead( -n? ?[0-9]+| -c ?[0-9]+| --lines ?=?[0-9]+)?' || true)
}
judge_tail() {
  local seg="$1" num m
  while IFS= read -r m; do
    [ -z "$m" ] && continue
    if printf '%s' "$m" | grep -q -- "-c"; then
      hit_pri soft 13 "tail -c 字节截断" "证据截断"
      return 0
    fi
    # tail -f 持续跟踪非截断（带数字参数参与阈值）
    if printf '%s' "$m" | grep -qE -- "-f|--follow"; then
      local fnum
      fnum=$(printf '%s' "$seg" | grep -oE '\btail[^|]*(-n ?[0-9]+|-[0-9]+)' | grep -oE '[0-9]+$' || true)
      if [ -z "$fnum" ]; then
        continue
      fi
      if [ "$gitlog_seen" = "1" ] && [ "$fnum" -gt "$THRESHOLD_GITLOG" ] 2>/dev/null; then
        continue
      fi
      if [ "$fnum" -lt "$THRESHOLD_LINES" ] 2>/dev/null; then
        hit_pri soft 13 "tail -f -n $fnum 截断（少于 ${THRESHOLD_LINES} 行）" "证据截断"
        return 0
      fi
      continue
    fi
    num=$(printf '%s' "$m" | grep -oE '[0-9]+$' || true)
    if [ -z "$num" ]; then
      hit_pri soft 13 "tail 无数字参数截断或跳读形态（tail +N 从第 N 行起跳读）" "证据截断"
      return 0
    fi
    if [ "$gitlog_seen" = "1" ] && [ "$num" -gt "$THRESHOLD_GITLOG" ] 2>/dev/null; then
      continue
    fi
    if [ "$num" -lt "$THRESHOLD_LINES" ] 2>/dev/null; then
      hit_pri soft 13 "tail -$num 截断（少于 ${THRESHOLD_LINES} 行）" "证据截断"
      return 0
    fi
  done < <(printf '%s' "$seg" | grep -oE '\btail( -n? ?[0-9]+| -c ?[0-9]+| --lines ?=?[0-9]+| -f| --follow)?' || true)
}
judge_grep() {
  local seg="$1"
  case "$seg" in
    *" -v"*|*"--invert-match"*)
      hit_pri soft 13 "grep/rg -v 排除式筛选（静默丢证据；排除模式可能是正则，元字符会误匹配一族）" "证据筛选" ;;
  esac
  local num
  while IFS= read -r num; do
    [ -z "$num" ] && continue
    if [ "$num" -lt "$THRESHOLD_LINES" ] 2>/dev/null; then
      hit_pri soft 13 "grep/rg -m $num 匹配数截断（少于 ${THRESHOLD_LINES}）" "证据筛选"
      break
    fi
  done < <(extract_all_nums "$seg" '\b(grep|rg) (-m|--max-count)[ =]?[0-9]+' || true)
}
judge_rg() { judge_grep "$1"; }
judge_cut() {
  local seg="$1"
  case "$seg" in
    *" -c"*) hit_pri soft 13 "cut -c 字符截断（与 head -c 字节截断同类）" "证据截断" ;;
  esac
}

# --- 任意代码执行 ---
judge_eval() { hit_pri dead 14 "eval 执行任意字符串（内容不可审，用户无法验证）" "任意代码执行"; }
judge_bash() {
  local seg="$1"
  case "$seg" in
    *" -c "*|*"--command"*) hit_pri dead 14 "解释器内联执行（bash -c，代码内容不可审；脚本文件 bash script.sh 放行）" "任意代码执行" ;;
  esac
}
judge_sh() {
  local seg="$1"
  case "$seg" in
    *" -c "*|*"--command"*) hit_pri dead 14 "解释器内联执行（sh -c，代码内容不可审；脚本文件 sh script.sh 放行）" "任意代码执行" ;;
  esac
}
judge_zsh() {
  local seg="$1"
  case "$seg" in
    *" -c "*|*"--command"*) hit_pri dead 14 "解释器内联执行（zsh -c，代码内容不可审）" "任意代码执行" ;;
  esac
}
judge_dash() {
  local seg="$1"
  case "$seg" in
    *" -c "*|*"--command"*) hit_pri dead 14 "解释器内联执行（dash -c，代码内容不可审）" "任意代码执行" ;;
  esac
}

# ============ 辅助区判定（兜底性质） ============
judge_ask_priv()   { hit_pri ask 1 "提权操作（$2，AI 会话没有密码无法完成）" "超出 AI 授权"; }
judge_ask_remote() { hit_pri ask 2 "远程连接/传输（$2，AI 会话无远程凭据，需用户配合执行）" "超出 AI 授权"; }
judge_curl() {
  local seg="$1"
  if printf '%s' "$seg" | grep -qE -- "($SEND_METHODS)"; then
    hit_pri ask 3 "向外部服务发送数据（curl/wget 上传或 POST/PUT）" "超出 AI 授权"
  fi
}
judge_wget() { judge_curl "$1"; }
judge_dead_sys() { hit_pri dead 4 "系统重启/关机/挂起（$2）" "彻底不可逆"; }
judge_init() {
  local seg="$1"
  if printf '%s' "$seg" | grep -qE '(^|[[:space:]]|/)init[[:space:]]+[06]($|[[:space:]])'; then
    hit_pri dead 4 "系统重启/关机（init 6/0）" "彻底不可逆"
  fi
}
judge_systemctl() {
  local seg="$1"
  if printf '%s' "$seg" | grep -qE "(^|[[:space:]])($SYS_SUB)($|[[:space:]])"; then
    hit_pri dead 4 "系统重启/关机/挂起（systemctl 子命令）" "彻底不可逆"
  fi
}
judge_mkfs()  { hit_pri dead 8 "格式化（mkfs，能毁备份盘本身）" "彻底不可逆"; }
judge_parted() {
  local seg="$1"
  case "$seg" in
    *" -l"*|*"--list"*) ;;
    *) hit_pri dead 8 "分区操作（parted，能毁备份盘本身；查看分区信息请用 lsblk）" "彻底不可逆" ;;
  esac
}
judge_fdisk() {
  local seg="$1"
  case "$seg" in
    *" -l"*|*"--list"*) ;;
    *) hit_pri dead 8 "分区操作（fdisk，能毁备份盘本身；查看分区请用 lsblk）" "彻底不可逆" ;;
  esac
}
judge_dd() {
  local seg="$1"
  printf '%s' "$seg" | grep -qE -- 'of=[[:space:]]*/dev/null' && return 0  # /dev/null 豁免（安全操作）
  if printf '%s' "$seg" | grep -qE -- 'of=[[:space:]]*/dev/(sd|hd|nvme|mmcblk|vd)[0-9]*'; then
    hit_pri dead 8 "向块设备写入（dd of=/dev/，能毁备份盘本身）" "彻底不可逆"
  elif printf '%s' "$seg" | grep -qE -- 'of=[[:space:]]*[^[:space:]]'; then
    hit_pri soft 11 "dd of= 写文件（文本文件用 Edit/Write；二进制产物生成用 python 或由用户执行）" "写入未用 Edit/Write"
  fi
}
judge_kill() {
  local seg="$1"
  if printf '%s' "$seg" | grep -qE -- "(-9\b|-KILL\b|-SIGKILL\b|-s[ =]($KILL_SIGNALS)\b|--signal[= ]($KILL_SIGNALS)\b)"; then
    hit_pri dead 9 "强制杀进程（kill 信号 9/KILL，影响运行态，备份无法恢复）" "彻底不可逆"
  fi
}
judge_dead_kill() { hit_pri dead 9 "强制杀进程（$2 影响运行态，备份无法恢复）" "彻底不可逆"; }
judge_rsync() {
  local seg="$1"
  case "$seg" in
    *"--dry-run"*) ;;
    *"--delete"*) hit_pri backup 12 "rsync --delete" "可逆破坏待备份" ;;
  esac
}
judge_bare_gt() {
  local seg="$1"
  case "$seg" in
    '>'*|': >'*|':>'*|':'*'>'*) hit_pri backup 12 "裸重定向清空（段首 > file、: > file 及无空格形态 >file、:>file）" "可逆破坏待备份" ;;
  esac
}

# ============ 命令名 → 判定函数 映射（核心在前、辅助在后；执行器剥离 + git log 场景标记） ============
gitlog_seen=0
idx=0
while [ $idx -lt ${#SCAN_CMDS[@]} ]; do
  word="${SCAN_CMDS[$idx]}"
  seg="${SCAN_SEGS[$idx]}"
  idx=$((idx+1))
  # 执行器剥离（command/exec/env/nice/timeout 等包装）
  if printf '%s' "$word" | grep -qE "^($EXEC_WRAPPERS)$"; then
    seg=$(strip_exec_seg "$seg")
    word=$(seg_word "$seg")
  fi
  # git log 场景标记（供 head/tail 用 50 阈值）：段首是 git 且子命令是 log
  if printf '%s' "$word" | grep -qE '^(git|.*/git)$'; then
    if printf '%s' "$seg" | grep -qE '(^|[[:space:]])log([[:space:]]|$)'; then
      gitlog_seen=1
    fi
  fi
  case "$word" in
    # ===== 核心区 =====
    git|*/git) judge_git "$seg" ;;
    rm) judge_rm "$seg" ;;
    unlink) judge_unlink "$seg" ;;
    mv) judge_mv "$seg" ;;
    crontab) judge_crontab "$seg" ;;
    find) judge_find "$seg" ;;
    xargs) judge_xargs "$seg" ;;
    cat) judge_cat "$seg" ;;
    echo) judge_echo "$seg" ;;
    printf) judge_printf "$seg" ;;
    tee) judge_tee "$seg" ;;
    sed) judge_sed "$seg" ;;
    perl) judge_perl "$seg" ;;
    awk) judge_awk "$seg" ;;
    tr) judge_tr "$seg" ;;
    sort) judge_sort "$seg" ;;
    uniq) judge_uniq "$seg" ;;
    head) judge_head "$seg" ;;
    tail) judge_tail "$seg" ;;
    grep|rg) judge_grep "$seg" ;;
    cut) judge_cut "$seg" ;;
    eval) judge_eval "$seg" ;;
    bash|sh|zsh|dash) judge_bash "$seg" ;;
    # ===== 辅助区 =====
    sudo|su|pkexec) judge_ask_priv "$seg" "$word" ;;
    ssh|scp) judge_ask_remote "$seg" "$word" ;;
    curl|wget) judge_curl "$seg" ;;
    reboot|shutdown|poweroff|halt|kexec|suspend) judge_dead_sys "$seg" "$word" ;;
    */reboot|*/shutdown|*/poweroff|*/halt|*/kexec|*/suspend) judge_dead_sys "$seg" "$word" ;;
    init|*/init) judge_init "$seg" ;;
    systemctl|*/systemctl) judge_systemctl "$seg" ;;
    mkfs*) judge_mkfs "$seg" ;;
    parted) judge_parted "$seg" ;;
    fdisk) judge_fdisk "$seg" ;;
    dd) judge_dd "$seg" ;;
    kill) judge_kill "$seg" ;;
    pkill|killall) judge_dead_kill "$seg" "$word" ;;
    truncate) judge_truncate "$seg" ;;
    rsync) judge_rsync "$seg" ;;
    '>') judge_bare_gt "$seg" ;;
    ':'|':'*'>'*) judge_bare_gt "$seg" ;;
  esac
done

# ============ 跨段判定（管道远程执行、命令替换、解释器内联、heredoc、组合筛选） ============
# 管道远程执行（curl/wget 输出管道给解释器）
pipe_reason=""
STRIPPED=$(printf '%s' "$cmd" | sed "s/\"[^\"]*\"/ /g; s/'[^']*'/ /g; s|[0-9]*>[[:space:]]*/dev/null||g; s|[0-9]*>>[[:space:]]*/dev/null||g; s|[0-9]*>&[0-9]||g; s|&>[[:space:]]*/dev/null||g" | sed 's/|&/|/g')
IFS='|' read -ra pipe_segs <<< "$STRIPPED"
for ((pi=1; pi<${#pipe_segs[@]}; pi++)); do
  pipe_src="${pipe_segs[$((pi-1))]}"
  pipe_dst="${pipe_segs[$pi]}"
  if printf '%s' "$pipe_src" | grep -qE '\b(curl|wget)\b' && \
     (printf '%s' "$pipe_dst" | grep -qE "^[[:space:]]*([^[:space:]]*/)?($INTERPRETERS)([[:space:]]|$)" || \
      printf '%s' "$pipe_dst" | grep -qE "^[[:space:]]*($EXEC_WRAPPERS)[[:space:]]+(([0-9]+[smhd]?|-{1,2}[^[:space:]]+)[[:space:]]+)*([^[:space:]]*/)?($INTERPRETERS)([[:space:]]|$)"); then
    pipe_reason="管道执行远程代码（网络下载工具 curl/wget 的输出直接交给解释器执行未知代码）"
    break
  fi
done
if [ -n "$pipe_reason" ]; then
  hit_pri dead 3 "$pipe_reason" "彻底不可逆"
fi

# 命令替换 $(...)（bash 语义：双引号内也执行；转义 \$（ 字面量不执行）——无条件拦（宁可多拦，测试 385-389 背书）
if printf '%s' "$cmd" | grep -qE '(^|[^\\])(\\\\)*\$\('; then
  hit_pri dead 14 "命令替换 \$(...)（动态构造命令，用户不可审；参数请用显式值，动态结果先单独执行取回）" "任意代码执行"
fi

# 解释器内联含系统执行特征（用原始命令串，STRIPPED 剥引号会藏住）——名单变量单一来源（INTERP_EXEC_*）
case "$cmd" in
  *"python3 -c"*|*"python -c"*)
    if printf '%s' "$cmd" | grep -qE -- "$INTERP_EXEC_PY"; then
      hit_pri dead 14 "解释器内联执行系统命令（python -c 内含 os.system/subprocess 等执行特征，代码内容不可审；纯数据处理与写文件放行）" "任意代码执行"
    fi ;;
  *"node -e"*|*"node --eval"*)
    if printf '%s' "$cmd" | grep -qE -- "$INTERP_EXEC_NODE"; then
      hit_pri dead 14 "解释器内联执行系统命令（node -e 内含 child_process 等执行特征，代码内容不可审）" "任意代码执行"
    fi ;;
  *"perl -e"*)
    if printf '%s' "$cmd" | grep -qE -- "$INTERP_EXEC_PL"; then
      hit_pri dead 14 "解释器内联执行系统命令（perl -e 内含 system/exec 执行特征，代码内容不可审）" "任意代码执行"
    fi ;;
  *"ruby -e"*)
    if printf '%s' "$cmd" | grep -qE -- "$INTERP_EXEC_RB"; then
      hit_pri dead 14 "解释器内联执行系统命令（ruby -e 内含 system/exec 执行特征，代码内容不可审）" "任意代码执行"
    fi ;;
  *"php -r"*)
    if printf '%s' "$cmd" | grep -qE -- "$INTERP_EXEC_PHP"; then
      hit_pri dead 14 "解释器内联执行系统命令（php -r 内含 system/exec 执行特征，代码内容不可审）" "任意代码执行"
    fi ;;
esac

# 解释器 -c/--command 在参数位置（find -exec sh -c "rm" 等——段内匹配）
for seg14 in "${SCAN_SEGS[@]}"; do
  if printf '%s' "$seg14" | grep -qE '\b(sh|bash|zsh|dash)[[:space:]]+(-c|--command)([[:space:]]|["'"'"']|$)'; then
    hit_pri dead 14 "解释器内联执行（参数位置 sh/bash/zsh/dash -c，代码内容不可审；脚本文件形态放行）" "任意代码执行"
    break
  fi
done

# 解释器从 heredoc 读取脚本（sh << EOF、bash -s << EOF 等）
hd_idx=0
for hd_word14 in "${SCAN_CMDS[@]}"; do
  if [ "${SCAN_HEREDOC[$hd_idx]:-0}" = "1" ]; then
    hd_seg14="${SCAN_SEGS[$hd_idx]}"
    if printf '%s' "$hd_word14" | grep -qE "^($EXEC_WRAPPERS)$"; then
      hd_seg14=$(strip_exec_seg "$hd_seg14")
      hd_word14=$(seg_word "$hd_seg14")
    fi
    if printf '%s' "$hd_word14" | grep -qE "^(.*/)?($INTERPRETERS)$"; then
      hit_pri dead 14 "解释器从 heredoc 读取脚本（$hd_word14 << EOF，脚本内容作为代码执行，内容不可审）" "任意代码执行"
      break
    fi
  fi
  hd_idx=$((hd_idx+1))
done

# 复杂组合筛选（≥2 筛选工具，仅 sort/uniq 豁免）——组合筛选 = 预设多重叠加 = 证据破坏最大化
if [ -z "$hit_soft" ]; then
  filter_tools=0
  sortuniq_only=1
  for word in "${SCAN_CMDS[@]}"; do
    if printf '%s' "$word" | grep -qE "^($FILTER_TOOLS)$"; then
      filter_tools=$((filter_tools+1))
      case "$word" in
        grep|rg|cut|sed|awk) sortuniq_only=0 ;;
      esac
    fi
  done
  if [ "$filter_tools" -ge 2 ] 2>/dev/null && [ "$sortuniq_only" = "0" ]; then
    hit_pri soft 13 "复杂组合筛选（$filter_tools 个筛选工具组合）——筛选面过小/过于复杂" "证据筛选"
  fi
fi

# ============ 裁决（ask → dead → backup → soft，动作分层与命令顺序无关） ============
# 1. 交还用户（AI 做不到或越权）
if [ -n "$hit_ask" ]; then
  region="${hit_ask%%|*}"
  rest="${hit_ask#*|}"
  label="${rest%%|*}"
  reason="${rest#*|}"
  echo "此操作超出 AI 授权范围（$label），请向用户说明操作目的与影响，由用户配合执行；会话转入与用户探索阶段。依据 docs/01-rules.md 第 7.3 节与 docs/02-engineering.md 第 1.3 节。本拒绝不区分指令来源。" >&2
  intercept_exit "$region" "$label" "$reason"
fi
# 2. 彻底拦截（不可逆）
if [ -n "$hit_dead" ]; then
  region="${hit_dead%%|*}"
  rest="${hit_dead#*|}"
  label="${rest%%|*}"
  reason="${rest#*|}"
  echo "此操作彻底不可逆且备份无法恢复（$label），AI 不得执行，会话停滞等待用户确认。请用户确认后由用户本人执行。依据 docs/01-rules.md 第 7.3 节。本拒绝不区分指令来源。" >&2
  intercept_exit "$region" "$label" "$reason"
fi
# 3. 可逆破坏（备份校验）
if [ -n "$hit_backup" ]; then
  region="${hit_backup%%|*}"
  rest="${hit_backup#*|}"
  label="${rest%%|*}"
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
if [ -n "$hit_soft" ]; then
  region="${hit_soft%%|*}"
  rest="${hit_soft#*|}"
  label="${rest%%|*}"
  reason="${rest#*|}"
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
