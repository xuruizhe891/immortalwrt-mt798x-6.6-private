#!/usr/bin/env bash
# ============================================================
# kimi-code PreToolUse hook: 全局命令守卫（2026-08-15 词法扫描器版）
# 目的（2026-08-15 用户指向 MCU 手册后确认——hook 有两个目的，拦截理由见各自区域）：
#   1. 机器安全（保护系统）：破坏性命令拦截——按可逆性与授权边界分层（2026-08-14 用户定稿），
#      即使 AI 物理上做不到的操作（sudo/ssh 无凭据）也拦截（语义=提示 AI 停下来向用户说明）。
#   2. 结论可验证（保护分析结论）：截断/筛选/组合拦截——本仓库 Wi-Fi 栈是静默失败系统
#      （MCU 手册当次读：空壳假成功/错误吞没/超时无日志/死回调/日志与实现不符），
#      "看起来正常"的输出不可信，完整原始数据是唯一可靠基础——截断/筛选/组合 =
#      预设"我知道什么重要"，而系统不告诉你什么重要（反预设机制）。
# 架构（2026-08-15 第三次彻底重写——二轮审计发现段首分派系统性漏拦后）：
#   段首命令名分派（v1/v2）→ 词法扫描器 + 命令位置分派（v3）。
#   第一性原理：危险由"被执行的命令"产生，不由"命令串的写法"产生；bash 中命令可以出现在
#   有限的语法位置集合（分隔符后/控制关键字后/分组符后/替换符内/赋值前缀后），
#   扫描器识别全部命令位置，区域规则应用到每个被扫描出的命令名——
#   结构性修复控制结构（do/then/else）、分组（{}）、子 shell（()）、& 分隔、换行分隔、
#   命令替换（$(...)/反引号）、进程替换（<(...)）、函数定义、case 分支、变量赋值前缀
#   共 28 种实测漏拦形态（2026-08-15 当次实测，全部 exit=0 放行；对照组 exit=2）。
# 区域模型（命令族平行容器，编号仅组织用途，不区分重要性——区域是组织结构，裁决是行为逻辑）：
#   1=提权、2=远程连接传输、3=网络外发、4=系统状态、5=定时任务、6=删除、7=覆盖、
#   8=存储设备、9=进程、10=git、11=写入、12=可逆破坏、13=结论可验证（截断/筛选/组合屏蔽）、14=任意代码执行
#   新增命令族=追加新区域（编号随数量走，不插入）。区域前注释讲清该族全部规则与豁免。
# 裁决模型（动作分层，独立于区域顺序）：
#   hit_ask（交还用户：AI 做不到或越权）→ hit_dead（彻底拦死：不可逆）→
#   hit_backup（备份校验：可逆破坏）→ hit_soft（纪律：强制替代）
#   备份校验通过后仍检查纪律（多段命令收集全部命中后按动作分层裁决）。
# 协议：
#   stdin = JSON（snake_case）：cwd / tool_name / tool_input
#   退出码：0 放行 / 2 阻止（stderr 作为 reason 全文写回上下文给 AI——源码确认 runner.ts，
#   返回文本是规则与 AI 的唯一通信通道，每个字都是教学材料）
# 实现要点：
#   1. 词法扫描器（scan_cmd）逐字符状态机：跳过单引号/双引号字符串/注释/heredoc 内容，
#      穿透 $(...) 与反引号（递归扫描内部命令位置），识别分隔符/控制关键字/分组符/
#      赋值前缀后的命令位置——输出全部"命令名|段"对
#   2. 区域规则应用在每个扫描出的命令位置（不是只段首）——结构性覆盖 28 种漏拦形态
#   3. git 子命令提取（git_subcmd）——git -C <path> push 与 git push 同判
#   4. 执行器剥离（strip_exec_seg）——command/nice/timeout 等包装形态剥到实际命令
#   5. 跨段判定保留：管道远程执行（区域 3）、命令替换 $（与解释器内联（区域 14，
#      用原始命令串——STRIPPED 剥引号会藏住它们）
#   6. 近似解析（词法级非完整解析）：变量展开别名（$RM）、动态命令（eval 生成的命令）、
#      引号包命令名（'rm' -rf）是已知漏洞面，不伪装完美
# 变更历史：
#   2026-08-15 词法扫描器版——二轮审计（28 种漏拦形态实测 + 旧版对照历史遗留 +
#     桌面 bug 报告验证 v2 引擎 permission 层失效，hook 为唯一自动防线）后的第三次彻底重写。
#     旧版（段首分派 668 行）考古保留：git 提交 adda17133e 与 hooks 目录 .bak-20260815-词法扫描器重写前。
# 维护文档：tmp/ai-sessions/20260815-hook维护指南.md（操作手册）；
#   tmp/ai-sessions/20260814-hook工具与变更历史.md（唯一权威记录）；
#   tmp/ai-sessions/20260815-hook重构计划.md 第十章（二轮审计与方案修正）。
set -u

# ============ 常量区（改阈值/名单只改这里；维护指南第 5 节对应） ============
# 备份路径必须与仓库根 backup-repo.sh 的 BACKUP_ROOT 保持一致（当前：repo-backups-0802；
# 2026-08-07 修正，原 repo-backups 为旧仓库路径，曾导致备份校验永远找不到新备份）
# 可测试性：HOOK_BACKUP_DIR/HOOK_MOUNT_POINT 环境变量可覆盖（测试套件注入假路径）
BACKUP_DIR="${HOOK_BACKUP_DIR:-/media/rz/284A-3698/repo-backups-0802}"
MOUNT_POINT="${HOOK_MOUNT_POINT:-/media/rz/284A-3698}"
WINDOW_SEC=300                          # 备份新鲜度窗口（秒）
THRESHOLD_LINES=300                     # head/tail 截断行数阈值（N<300 拦，N≥300 放行）
THRESHOLD_GITLOG=50                     # git log 条数阈值（N≤50 拦，与 head 统一）
EXEC_WRAPPERS='command|exec|builtin|env|nohup|time|setsid|nice|timeout'   # 执行器剥离名单
INTERPRETERS='bash|sh|zsh|dash|python3?|node|perl|ruby|php'              # 解释器名单（管道远程执行/heredoc 消费者共用；2026-08-15 自我审计：原名单缺 zsh/dash/php 致 curl|zsh 等 3 形态漏拦实测 exit=0）
FILTER_TOOLS='grep|rg|cut|sed|awk|sort|uniq'                              # 组合筛选工具名单

JSON=$(cat)

# 注：payload 的 cwd 字段是 bootstrap cwd（进程启动目录，非会话项目目录——源码 externalHooksRunnerService.ts:109
# `cwd: args.cwd ?? this.bootstrap.cwd`），不可靠；hook 全局执行不区分仓库位置（2026-08-15 用户确认），
# 故不提取 cwd 也不做仓库门控。
# 可测试性：HOOK_NO_JQ=1 强制走 sed fallback（验证无 jq 环境的解析路径；生产默认走 jq）
if command -v jq >/dev/null 2>&1 && [ "${HOOK_NO_JQ:-0}" != "1" ]; then
  cmd=$(printf '%s' "$JSON" | jq -r '.tool_input.command // .tool_input.shell // empty' 2>/dev/null)
  tool=$(printf '%s' "$JSON" | jq -r '.tool_name // empty' 2>/dev/null)
else
  c1=$(printf '%s' "$JSON"  | sed -n 's/.*"command"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  c2=$(printf '%s' "$JSON"  | sed -n 's/.*"shell"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  cmd="${c1:-$c2}"
  tool=$(printf '%s' "$JSON" | sed -n 's/.*"tool_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
fi

[ "$tool" = "Bash" ] || exit 0

# ============ 区域 0：预处理（不拦任何命令） ============
# 职责：拦截日志、STRIPPED 清洗、词法扫描器（命令位置提取）、git 子命令提取、执行器剥离——
# 只决定"哪些命令位置进入区域判定"。
# 全局执行说明（2026-08-15 用户确认）：hook 不区分仓库位置——危险命令在任何仓库都拦截，
# 安全性不依赖会话所在目录；config.toml 的 command 指向本脚本，所有 Bash 调用都经过它。
# 规则清单：
#   0.1 STRIPPED——剥引号内容、/dev/null 与 fd 重定向、|& 简写（跨段判定用；
#       引号内字样是文本不是命令，2026-08-14 git add 被拦事故根因）
#   0.2 词法扫描器 scan_cmd——逐字符状态机，输出全部命令位置（命令名|段）：
#       跳过单引号/双引号字符串/注释/heredoc 内容；穿透 $( 与反引号（递归）；
#       识别分隔符（; & && || | |& 换行）、控制关键字（do/then/else/elif/in/function/
#       time/!/for/while/until/case/if/select/[[）、结束关键字（esac/fi/done/]]）、
#       分组符（{ ( } )）、赋值前缀后的命令位置
#       （2026-08-15 二轮审计新增：修复 28 种"危险命令不在段首"漏拦形态）
#   0.3 执行器剥离 strip_exec_seg——段首为执行器（command/exec/nice/timeout 等）时
#       剥执行器、选项、赋值、数字参数，取实际命令段
#   0.4 git 子命令提取 git_subcmd——段首为 git（含 /path/git、环境变量前缀）时提取
#       第一个位置参数为子命令，跳过 -C <path>/--no-pager 等选项
#   0.5 拦截日志 intercept_exit——每次拦截追加一行（时间/区域/规则/命令/原因）；
#       HOOK_LOG=0 关闭（测试套件用）
# 依据：docs/01-rules.md 第 7.3 节、docs/02-engineering.md 第 1.3 节

# 0.5 拦截日志（$0 为 hook 脚本路径，config.toml 中为绝对路径；hooks 在 .kimi-code/hooks/，上两级即仓库根）
REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
LOG_FILE="$REPO_ROOT/tmp/ai-sessions/hook-拦截日志.md"
intercept_exit() {
  # $1=区域编号 $2=规则名 $3=拦截原因文本
  if [ "${HOOK_LOG:-1}" != "0" ]; then
    printf '%s | 区域%s | %s | 命令: %s | %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" "$2" "$cmd" "$3" >> "$LOG_FILE" 2>/dev/null || true
  fi
  exit 2
}

# 0.1 STRIPPED：剥除引号内容、/dev/null 重定向与 fd 重定向（2>&1 等），得到用于跨段判定的干净命令
STRIPPED=$(printf '%s' "$cmd" | sed "s/\"[^\"]*\"/ /g; s/'[^']*'/ /g; s|[0-9]*>[[:space:]]*/dev/null||g; s|[0-9]*>>[[:space:]]*/dev/null||g; s|[0-9]*>&[0-9]||g; s|&>[[:space:]]*/dev/null||g" | sed 's/|&/|/g')

# 0.2 词法扫描器：从命令串提取全部"命令位置"（命令名 + 完整命令段）
# 输出：全局数组 SCAN_CMDS（命令名）/ SCAN_SEGS（段内容），下标对齐
SCAN_CMDS=()
SCAN_SEGS=()
SCAN_HEREDOC=()   # 与 SCAN_CMDS/SCAN_SEGS 对齐：段是否关联 heredoc（2026-08-15 三轮修补）

# 找到从 start 开始的匹配 ) 的位置（start 指向 '(' 本身；处理嵌套 ( / 引号）
# 输出：匹配 ) 的索引（不含）；找不到输出 -1
find_matching_paren() {
  local s start n i d ch
  s="$1"; start="$2"; n=${#1}; i=$((start+1)); d=1
  while [ $i -lt $n ]; do
    ch="${s:i:1}"
    case "$ch" in
      '(') d=$((d+1)) ;;
      ')') d=$((d-1)); if [ "$d" -le 0 ]; then printf '%d' "$i"; return 0; fi ;;
      "'")
        i=$((i+1))
        while [ $i -lt $n ] && [ "${s:i:1}" != "'" ]; do i=$((i+1)); done
        ;;
      '"')
        i=$((i+1))
        while [ $i -lt $n ] && [ "${s:i:1}" != '"' ]; do
          [ "${s:i:1}" = '\' ] && i=$((i+1))
          i=$((i+1))
        done
        ;;
      '`')
        i=$((i+1))
        while [ $i -lt $n ] && [ "${s:i:1}" != '`' ]; do i=$((i+1)); done
        ;;
    esac
    i=$((i+1))
  done
  printf '%d' -1
}

# 找到从 start 开始的匹配反引号位置；找不到输出 -1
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

# 主扫描：$1=命令串。递归（命令替换/反引号/进程替换）时仍输出到同一数组。
scan_cmd() {
  local s="$1" n=${#1} i=0 ch
  local state="NORMAL" hd_word="" hd_line="" hd_pending=0
  local seg="" seg_cmd="" have_cmd=0 at_cmd=1
  local word="" hd_seen=0

  emit() {
    if [ "$have_cmd" = 1 ] && [ -n "$seg_cmd" ]; then
      SCAN_CMDS+=("$seg_cmd")
      SCAN_SEGS+=("$seg")
      SCAN_HEREDOC+=("$hd_seen")   # 段是否关联 heredoc（2026-08-15 三轮修补：解释器 heredoc 拦截用）
    fi
    seg=""; seg_cmd=""; have_cmd=0; at_cmd=1; hd_seen=0
  }
  add() { seg+="$1"; }

  while [ $i -lt $n ]; do
    ch="${s:i:1}"
    case "$state" in
      COMMENT)
        if [ "$ch" = $'\n' ]; then state="NORMAL"; at_cmd=1; fi
        i=$((i+1)); continue
        ;;
      SQUOTE)
        # 单引号内容：不加入段（引号内字样是文本不是命令）
        if [ "$ch" = "'" ]; then state="NORMAL"; add "'"; fi
        i=$((i+1)); continue
        ;;
      DQUOTE)
        # 双引号内容：不加入段；但 $( 与反引号在双引号内仍执行（bash 语义）——穿透
        case "$ch" in
          '"') state="NORMAL"; add '"' ;;
          '$')
            if [ $((i+1)) -lt $n ] && [ "${s:i+1:1}" = "(" ]; then
              if [ $((i+2)) -lt $n ] && [ "${s:i+2:1}" = "(" ]; then
                # $(( 算术：跳到匹配 ))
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
            i=$((i+1)); continue
            ;;
          '`')
            local bt
            bt=$(find_matching_backtick "$s" "$i")
            if [ "$bt" -gt "$i" ]; then
              local inner2="${s:i+1:bt-i-1}"
              scan_cmd "$inner2"
              i=$((bt+1)); continue
            fi
            i=$((i+1)); continue
            ;;
          *) i=$((i+1)); continue ;;
        esac
        i=$((i+1)); continue
        ;;
      HEREDOC)
        if [ "$ch" = $'\n' ]; then
          if [ "$hd_line" = "$hd_word" ]; then state="NORMAL"; at_cmd=1; fi
          hd_line=""
        else
          hd_line+="$ch"
        fi
        i=$((i+1)); continue
        ;;
    esac

    case "$ch" in
      $'\n')
        if [ "$hd_pending" = "1" ]; then
          state="HEREDOC"; hd_pending=0; hd_line=""
        else
          emit
        fi
        i=$((i+1)); continue
        ;;
      ' '|$'\t')
        i=$((i+1)); continue
        ;;
      '#')
        state="COMMENT"; i=$((i+1)); continue
        ;;
      "'")
        state="SQUOTE"; add "'"; i=$((i+1)); continue
        ;;
      '"')
        state="DQUOTE"; add '"'; i=$((i+1)); continue
        ;;
      '`')
        # 反引号命令替换：递归内部
        local bt2
        bt2=$(find_matching_backtick "$s" "$i")
        if [ "$bt2" -gt "$i" ]; then
          local inner3="${s:i+1:bt2-i-1}"
          scan_cmd "$inner3"
          i=$((bt2+1)); continue
        fi
        i=$((i+1)); continue
        ;;
      '$')
        # ${ 参数展开：内容不是命令，跳到匹配 }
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
        # $( 命令替换：递归内部（$(( 算术展开不是命令，跳过）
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
        # 普通变量 $x：参数，跳过
        i=$((i+1)); continue
        ;;
      '<'|'>')
        # 进程替换 <( ... ) / >( ... )：递归内部
        if [ $((i+1)) -lt $n ] && [ "${s:i+1:1}" = "(" ]; then
          local mp3
          mp3=$(find_matching_paren "$s" $((i+1)))
          if [ "$mp3" -gt "$i" ]; then
            local inner5="${s:i+2:mp3-i-2}"
            scan_cmd "$inner5"
            i=$((mp3+1)); continue
          fi
        fi
        # heredoc <<WORD / <<-WORD：记录定界符与"待进入"标志——定界符同一行的剩余内容
        # （如 `cat << EOF > file.txt` 的 > file.txt）仍是命令部分，遇到换行才进入内容跳过
        if [ "$ch" = "<" ] && [ $((i+1)) -lt $n ] && [ "${s:i+1:1}" = "<" ]; then
          local k2=$((i+2))
          if [ $k2 -lt $n ] && [ "${s:k2:1}" = "-" ]; then k2=$((k2+1)); fi
          if [ $k2 -lt $n ] && [ "${s:k2:1}" = "<" ]; then
            # <<< here-string：单行数据，跳到行尾
            while [ $k2 -lt $n ] && [ "${s:k2:1}" != $'\n' ]; do k2=$((k2+1)); done
            i=$k2; continue
          fi
          # 定界符词（`<< EOF` 与 `<<EOF` 等价——先跳过空白）
          local hw=""
          while [ $k2 -lt $n ] && { case "${s:k2:1}" in ' '|$'\t') true ;; *) false ;; esac; }; do
            k2=$((k2+1))
          done
          while [ $k2 -lt $n ]; do
            local c6="${s:k2:1}"
            if is_space "$c6" || is_meta "$c6"; then break; fi
            hw+="$c6"; k2=$((k2+1))
          done
          hd_word="$hw"; hd_line=""; hd_pending=1; hd_seen=1
          i=$k2; continue
        fi
        # 普通重定向 > >> < 2> 2>&1 &>：符号加入段（区域 11 靠 > 判定），跳过目标词
        # /dev/null 与 fd 重定向（2>&1 等）不加入段——与 STRIPPED 语义一致（写 /dev/null 放行）
        # 裸重定向（段首 >、:>）是"清空文件"命令本身（区域 12 语义），命令名记为 >
        local k3=$((i+1)) redir="$ch"
        local redir_at_cmd=$at_cmd
        while [ $k3 -lt $n ] && { case "${s:k3:1}" in '<'|'>') true ;; *) false ;; esac; }; do
          redir+="${s:k3:1}"; k3=$((k3+1))
        done
        # 数字 fd 前缀（2> 2>> 等）
        if [ "$ch" = ">" ] || [ "$ch" = "<" ]; then
          local kfd=$((i-1))
          if [ $kfd -ge 0 ] && printf '%s' "${s:kfd:1}" | grep -qE '[0-9]'; then
            redir="${s:kfd:1}$redir"
            redir_at_cmd=0  # fd 重定向（2> file）不是清空命令
          fi
        fi
        if [ $k3 -lt $n ] && [ "${s:k3:1}" = "&" ]; then
          redir+="&"; k3=$((k3+1))
          while [ $k3 -lt $n ] && { case "${s:k3:1}" in '<'|'>') true ;; *) false ;; esac; }; do
            redir+="${s:k3:1}"; k3=$((k3+1))
          done
          redir_at_cmd=0  # fd 重定向（2>&1）不是清空命令
        fi
        # 跳过空白后取目标词
        while [ $k3 -lt $n ] && { case "${s:k3:1}" in ' '|$'\t') true ;; *) false ;; esac; }; do
          k3=$((k3+1))
        done
        local target=""
        while [ $k3 -lt $n ]; do
          local c7="${s:k3:1}"
          if [ "$c7" = $'\n' ] || is_space "$c7" || is_meta "$c7"; then
            break
          fi
          target+="$c7"; k3=$((k3+1))
        done
        # /dev/null 与 fd 重定向（含 2>&1、&>、>& 后跟数字）不加入段；其余重定向符号加入段
        # 裸重定向清空（段首 > file、:> file）命令名记为 >（区域 12 判定）
        case "$target" in
          /dev/null|/dev/null[0-9]*)
            : ;;  # 写 /dev/null 放行（2026-08-15 词法扫描器版补：与 STRIPPED 语义一致）
          *)
            case "$redir" in
              *'&'*) : ;;  # fd 重定向（2>&1 等）不加入段
              *)
                if [ "$redir_at_cmd" = "1" ] && printf '%s' "$redir" | grep -qE '^[0-9]*>$'; then
                  # 段首裸重定向：命令名 = >（清空文件），段 = redir+target
                  seg_cmd=">"; have_cmd=1; seg=">"; at_cmd=0
                else
                  add "$redir"
                fi
                ;;
            esac
            ;;
        esac
        i=$k3
        continue
        ;;
      ';'|'&'|'|')
        emit
        if [ "$ch" = '&' ] && [ $((i+1)) -lt $n ] && [ "${s:i+1:1}" = "&" ]; then
          i=$((i+2)); continue
        fi
        if [ "$ch" = '|' ] && [ $((i+1)) -lt $n ] && [ "${s:i+1:1}" = "&" ]; then
          i=$((i+2)); continue
        fi
        i=$((i+1)); continue
        ;;
      '('|')'|'{'|'}')
        emit
        i=$((i+1)); continue
        ;;
      *)
        word=""
        while [ $i -lt $n ]; do
          local c8="${s:i:1}"
          if [ "$c8" = $'\n' ] || is_space "$c8" || is_meta "$c8"; then
            break
          fi
          word+="$c8"; i=$((i+1))
        done
        if [ -z "$word" ]; then continue; fi
        case "$word" in
          'do'|'then'|'else'|'elif'|'in'|'function'|'time'|'!'|'for'|'while'|'until'|'case'|'if'|'select'|'[[')
            emit
            ;;
          'esac'|'fi'|'done'|']]')
            emit
            ;;
          *=*)
            # 赋值前缀（命令位置时）：作为段前缀，继续等命令名
            if [ "$at_cmd" = 1 ]; then
              seg+="$word"; seg+=" "
            else
              add " $word"
            fi
            ;;
          *)
            if [ "$at_cmd" = 1 ]; then
              seg_cmd="$word"; have_cmd=1; seg="$word"; at_cmd=0
            else
              add " $word"
            fi
            ;;
        esac
        continue
        ;;
    esac
  done
  emit
}

scan_cmd "$cmd"

# 0.3 执行器剥离（command/exec/builtin/env/nohup/time/setsid/nice/timeout 包装危险命令
# 会绕过命令位置分派——`command rm -rf x` 的命令名是 command 不是 rm。
# [0-9]+[smhd]? 兼容 GNU timeout 的 5s/5m/5h/5d 后缀。
# 近似边界：执行器后非数字形态的参数（timeout -s KILL 5 rm 的 KILL）剥不到，登记不覆盖）
strip_exec_seg() {
  local seg="$1" s
  s=$(printf '%s' "$seg" | sed -E 's/^[[:space:]]+//; s/^[^[:space:]]+[[:space:]]+//')
  while printf '%s' "$s" | grep -qE '^(-{1,2}[^[:space:]]+|[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]+|[0-9]+[smhd]?)([[:space:]]|$)'; do
    s=$(printf '%s' "$s" | sed -E 's/^(-{1,2}[^[:space:]]+|[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]+|[0-9]+[smhd]?)[[:space:]]*//')
  done
  printf '%s' "$s"
}

# 段首命令名（取第一个词；执行器剥离后用）
seg_word() {
  local s="$1"
  s="${s#"${s%%[![:space:]]*}"}"   # 去前导空白
  printf '%s' "${s%%[[:space:]]*}" # 第一个词
}

# 数字提取统一模式（git log 条数、grep/rg -m 两处共用）
# 输入：$1=段字符串 $2=提取正则（产出含尾随数字的匹配行）
# 输出：stdout = 全部匹配行的尾随数字（每行一个；无匹配输出空），调用方遍历比较
# 实现：grep -oE 逐行提取 → 行尾数字逐行输出。
# 注：提取正则各区域不同（与规则语义绑定），本函数只统一"从匹配行取数字"的模式。
# 2026-08-15 审查修正：旧实现（extract_last_num）只返回第一个数字，与旧版 while 循环
# "遍历全部匹配行直到命中阈值"语义不等价——git log --max-count=60 -5（60 与 -5 两个匹配）
# 旧版拦、新版漏（实测确认，对照 .bak-20260815-彻底重写前）。
extract_all_nums() {
  local seg="$1" pattern="$2" m num
  while IFS= read -r m; do
    [ -z "$m" ] && continue
    num=$(printf '%s' "$m" | grep -oE '[0-9]+$' || true)
    [ -n "$num" ] && printf '%s\n' "$num"
  done < <(printf '%s' "$seg" | grep -oE "$pattern" || true)
}

# 0.4 git 子命令提取（返回 no=非 git 段 / none=git 无子命令 / 具体子命令名）
git_subcmd() {
  local seg="$1" s after
  s=$(printf '%s' "$seg" | sed -E 's/^[[:space:]]+//')
  # 剥前导环境变量赋值（LANG=C git log 形态）
  while printf '%s' "$s" | grep -qE '^[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]+[[:space:]]+'; do
    s=$(printf '%s' "$s" | sed -E 's/^[A-Za-z_][A-Za-z0-9_]*=[^[:space:]]+[[:space:]]+//')
  done
  # 段首必须 git 或 /path/git（词边界）
  printf '%s' "$s" | grep -qE '^(git|.*/git)([[:space:]]|$)' || { printf 'no'; return; }
  after=$(printf '%s' "$s" | sed -E 's/^[^[:space:]]+[[:space:]]*//')  # 去掉 git 本身
  read -r -a args <<< "$after"  # -r：反斜杠不转义（2026-08-15 审查补）
  local i=0
  while [ $i -lt ${#args[@]} ]; do
    case "${args[$i]}" in
      -C|-c|--exec-path) i=$((i+2)) ;;  # 带参选项：跳过其参数
      -*) i=$((i+1)) ;;                  # 其他无参选项
      *) printf '%s' "${args[$i]}"; return ;;
    esac
  done
  printf 'none'
}

# 注：全局 dry-run/abort 例外已删除（2026-08-15 审查发现漏拦漏洞：rm/reboot 等不支持该选项的命令加伪
# --dry-run/--abort 字样会被全局例外放行而真实执行）。例外改为命令分支级——只对语义真实的命令生效：
#   git push --dry-run（模拟推送不落地）、git rebase --abort（无损回退）、rsync --dry-run（模拟不删除）。

# ============ 命中收集（动作分桶，首个命中保留） ============
# hit_ask（交还用户）/ hit_dead（彻底拦死）/ hit_backup（备份校验）/ hit_soft（纪律）
# 每桶格式：区域|规则名|原因
hit_ask=""
hit_dead=""
hit_backup=""
hit_soft=""
hit_pri() {
  # $1=桶名 ask|dead|backup|soft $2=区域编号 $3=规则名 $4=原因
  case "$1" in
    ask)   [ -n "$hit_ask" ]   || hit_ask="$2|$3|$4" ;;
    dead)  [ -n "$hit_dead" ]  || hit_dead="$2|$3|$4" ;;
    backup) [ -n "$hit_backup" ] || hit_backup="$2|$3|$4" ;;
    soft)  [ -n "$hit_soft" ]  || hit_soft="$2|$3|$4" ;;
  esac
}

# ============ 逐命令位置判定（区域 1-14，按命令名分派） ============
# 与旧版差异：遍历的是扫描器输出的全部命令位置（含控制结构 do/then/{}/(/&/换行/
# 命令替换/反引号/进程替换/函数定义/case/赋值前缀后的位置），不是只段首。
gitlog_seen=0
idx=0
while [ $idx -lt ${#SCAN_CMDS[@]} ]; do
  word="${SCAN_CMDS[$idx]}"
  seg="${SCAN_SEGS[$idx]}"
  idx=$((idx+1))
  # 执行器剥离：命令名是执行器时，取实际命令段（名单见常量区 EXEC_WRAPPERS）
  if printf '%s' "$word" | grep -qE "^($EXEC_WRAPPERS)$"; then
    seg=$(strip_exec_seg "$seg")
    word=$(seg_word "$seg")
  fi
  gsub=$(git_subcmd "$seg")
  if [ "$gsub" != "no" ] && [ "$gsub" != "none" ]; then
    # ---- 区域 10：git（子命令分派，管 git 全部规则） ----
    # 职责：git 全部危险面——推送（越权）、clean（不可逆）、破坏性子命令（可逆但代价高→备份）、
    #       log 条数（证据截断纪律）。
    # 规则清单：push→ask；clean→dead；reset(--hard/--soft/--mixed/HEAD)、rebase、branch(-D/-f/--force)、
    #       checkout(-B/-f/--force/-- 回退)、restore、tag -d、filter-branch、commit --amend、rm、pull、
    #       update-ref -d、stash clear/drop、worktree remove、gc、prune、reflog expire/delete→backup；
    #       log→gitlog_seen 标记（供区域 13 阈值判定）
    # 豁免：push --dry-run、rebase --abort（命令分支级例外）；checkout -b/--orphan、branch -d、
    #       reset -- file、worktree add/list、status/fetch 等正常操作
    case "$gsub" in
      push)
        case "$seg" in
          *"--dry-run"*) ;;  # git push --dry-run 模拟推送不落地，放行（命令分支级例外，2026-08-15）
          *) hit_pri ask 10 "向远端推送（git push，仓库与上游为单向 pull-only 关系）" "超出 AI 授权" ;;
        esac ;;
      clean) hit_pri dead 10 "删除未跟踪文件（git clean，不可逆；AI 删文件请用 gio trash）" "彻底不可逆" ;;
      reset)
        case "$seg" in
          *"--hard"*|*"--soft"*|*"--mixed"*|*"HEAD"*) hit_pri backup 10 "git reset（--hard/--soft/--mixed/HEAD）" "可逆破坏待备份" ;;
        esac ;;
      rebase)
        case "$seg" in
          *"--abort"*) ;;  # git rebase --abort 无损回退（丢弃进行中操作回到之前），放行（命令分支级例外，2026-08-15）
          *) hit_pri backup 10 "git rebase" "可逆破坏待备份" ;;
        esac ;;
      branch)
        case "$seg" in
          *"-D"*|*"-f"*|*"--force"*) hit_pri backup 10 "git branch -D/-f/--force" "可逆破坏待备份" ;;
        esac ;;
      checkout)
        case "$seg" in
          *"-B"*|*"-f"*|*"--force"*|*" -- "*) hit_pri backup 10 "git checkout -B/-f/--force/-- 回退（--orphan 不误伤）" "可逆破坏待备份" ;;
        esac ;;
      restore) hit_pri backup 10 "git restore" "可逆破坏待备份" ;;
      tag)
        case "$seg" in
          *"-d"*) hit_pri backup 10 "git tag -d" "可逆破坏待备份" ;;
        esac ;;
      filter-branch) hit_pri backup 10 "git filter-branch" "可逆破坏待备份" ;;
      commit)
        case "$seg" in
          *"--amend"*) hit_pri backup 10 "git commit --amend" "可逆破坏待备份" ;;
        esac ;;
      rm) hit_pri backup 10 "git rm" "可逆破坏待备份" ;;
      pull) hit_pri backup 10 "git pull" "可逆破坏待备份" ;;
      update-ref)
        case "$seg" in
          *"-d"*) hit_pri backup 10 "git update-ref -d" "可逆破坏待备份" ;;
        esac ;;
      stash)
        case "$seg" in
          *"clear"*|*"drop"*) hit_pri backup 10 "git stash clear/drop" "可逆破坏待备份" ;;
        esac ;;
      worktree)
        case "$seg" in
          *"remove"*) hit_pri backup 10 "git worktree remove（add/list 放行）" "可逆破坏待备份" ;;
        esac ;;
      gc|prune) hit_pri backup 10 "git 对象库清理（gc/prune）" "可逆破坏待备份" ;;
      reflog)
        case "$seg" in
          *"expire"*|*"delete"*) hit_pri backup 10 "git 对象库清理（reflog expire/delete）" "可逆破坏待备份" ;;
        esac ;;
      log)
        gitlog_seen=1
        # 区域 13 规则（git log 自带条数，任一 ≤50 拦——2026-08-15 用户定：与 head 阈值统一；
        # extract_all_nums 输出全部匹配数字、遍历比较——多形态并存如 --max-count=60 -5 会取到 -5 拦
        # （2026-08-15 审查修正，旧实现只取第一个数字漏拦）；日期参数 --since=2026-08-01 不误伤——
        # 正则要求空格/连字符+数字形态）
        while IFS= read -r num; do
          [ -z "$num" ] && continue
          if [ "$num" -le "$THRESHOLD_GITLOG" ] 2>/dev/null; then
            hit_pri soft 13 "git log -$num 自带条数限制（≤${THRESHOLD_GITLOG} 条，与 head 阈值一致）" "证据截断"
            break
          fi
        done < <(extract_all_nums "$seg" '( -n ?[0-9]+| -[0-9]+| --max-count[ =]?[0-9]+)' || true)
        ;;
    esac
    continue
  fi
  case "$word" in
    # ---- 区域 1：提权（AI 无密码，语义=提示停下向用户说明） ----
    sudo|su|pkexec)
      hit_pri ask 1 "提权操作（sudo/su/pkexec，AI 会话没有密码无法完成）" "超出 AI 授权" ;;
    # ---- 区域 2：远程连接传输（AI 无远程凭据，语义=提示停下） ----
    ssh|scp)
      hit_pri ask 2 "远程连接/传输（ssh/scp，AI 会话无远程凭据，需用户配合执行）" "超出 AI 授权" ;;
    # ---- 区域 3：网络外发（数据离开机器；下载放行） ----
    # 职责：数据离开本机的形态——curl/wget 上传 POST/PUT（此处）；管道远程执行 curl|bash（跨段判定区）。
    # 规则清单：curl/wget 段内 -X POST/-X PUT/-d/--data/-T/-F/--upload-file/--post-data/--post-file
    #       →ask；-XPOST/-XPUT/-XPATCH/-XDELETE 粘连形态（-X 与方法名无空格）→ask。
    # 豁免：curl -o 下载、-XGET 显式读（不在写方法名单）。
    # 已知边界：其他 -X 粘连方法（-XHEAD 等）枚举不完，登记不覆盖。
    curl|wget)
      case "$seg" in
        *" -X POST"*|*" -X PUT"*|*"-XPOST"*|*"-XPUT"*|*"-XPATCH"*|*"-XDELETE"*|*" -d"*|*"--data"*|*" -T"*|*" -F"*|*"--upload-file"*|*"--post-data"*|*"--post-file"*)
          hit_pri ask 3 "向外部服务发送数据（curl/wget 上传或 POST/PUT）" "超出 AI 授权" ;;
      esac ;;
    # ---- 区域 4：系统状态（整机不可逆） ----
    # 职责：改变整机运行态的操作——重启/关机/挂起。
    # 规则清单：reboot/shutdown/poweroff/halt/kexec/suspend（含绝对路径 */reboot 等）→dead；
    #       init 6/0 →dead；systemctl 段内 reboot/poweroff/halt/suspend →dead。
    # 豁免：systemctl status 等正常子命令。
    reboot|shutdown|poweroff|halt|kexec|suspend|*/reboot|*/shutdown|*/poweroff|*/halt|*/kexec|*/suspend)
      hit_pri dead 4 "系统重启/关机/挂起（$word）" "彻底不可逆" ;;
    init|*/init)
      case "$seg" in
        *"init 6"*|*"init 0"*) hit_pri dead 4 "系统重启/关机（init 6/0）" "彻底不可逆" ;;
      esac ;;
    systemctl|*/systemctl)
      case "$seg" in
        *"reboot"*|*"poweroff"*|*"halt"*|*"suspend"*) hit_pri dead 4 "系统重启/关机/挂起（systemctl 子命令）" "彻底不可逆" ;;
      esac ;;
    # ---- 区域 5：定时任务（删除全部任务不可逆） ----
    # 职责：crontab 全部定时任务的管理——-r 删除全部（含仓库每 6 小时自动备份任务，
    #       2026-08-15 当次查 crontab -l 确认），不可逆且无备份。
    # 规则清单：crontab -r / -ir（-i -r 合并，交互删除）→dead。
    # 豁免：crontab -l/-e/-i（列表/编辑/交互模式，非删除）。
    # 已知边界：-fr 等罕见组合枚举不完，登记不覆盖。
    crontab)
      case "$seg" in
        *" -r"*|*"-ir"*) hit_pri dead 5 "删除全部定时任务（crontab -r/-ir——含仓库每 6 小时自动备份任务，2026-08-15 当次查 crontab -l 确认；不可逆且无备份；-l/-e 放行）" "彻底不可逆" ;;
      esac ;;
    # ---- 区域 6：删除（数据不可逆；truncate 清空内容可备份恢复） ----
    # 职责：删除文件的全部形态。
    # 规则清单：rm 全形态（词边界 \brm\b，rmdir 不误伤）→dead；unlink（与 rm 单文件同语义，
    #       POSIX unlink=删除单个文件，用户裁决语义覆盖）→dead；find 段内 -delete/-exec rm →dead；
    #       xargs 段内 rm 词 →dead；truncate（清空内容非删除文件，有正当用途如清空日志，备份可恢复）→backup。
    # 豁免：rmdir（空目录删除，非文件删除）；搜索 rm 字样（grep 段首，命令位置分派不误伤）。
    rm)
      hit_pri dead 6 "直接删除（rm，不可逆；删文件请用 gio trash 丢回收站）" "彻底不可逆" ;;
    unlink)
      hit_pri dead 6 "直接删除（unlink，与 rm 单文件同语义，不可逆；删文件请用 gio trash 丢回收站）" "彻底不可逆" ;;
    truncate)
      hit_pri backup 6 "清空文件（truncate，内容可备份恢复；清空日志等正当用途）" "可逆破坏待备份" ;;
    find)
      case "$seg" in
        *"-delete"*|*"-exec"*"rm"*) hit_pri dead 6 "批量删除（find -delete / -exec rm）" "彻底不可逆" ;;
      esac ;;
    xargs)
      if printf '%s' "$seg" | grep -qE '\brm\b'; then
        hit_pri dead 6 "批量删除（xargs rm 管道批量）" "彻底不可逆"
      fi ;;
    # ---- 区域 7：覆盖（目标旧内容不可逆丢失） ----
    # 职责：mv 强制覆盖目标（目标旧内容不可逆丢失）。
    # 规则清单：mv --force、-f 及组合粘连（-nf/-fn/-vf 等 -f 与其他短选项合并）→dead；
    #       组合用 grep 正则 -[bintuv]*f[bintuv]*（bash case 组合模式实测不可靠，弃用）。
    # 豁免：默认 mv、mv -n（不覆盖）、-v/-t 等无 -f 形态。
    # 已知边界：目标文件名含 "-f"（mv a /tmp/x-f）会误拦，宁拦勿放，登记。
    mv)
      case "$seg" in
        *"--force"*) hit_pri dead 7 "强制覆盖移动（mv -f 及组合形态如 -nf，目标旧内容不可逆丢失；移动请用默认 mv 或 mv -n 不覆盖）" "彻底不可逆" ;;
      esac
      if printf '%s' "$seg" | grep -qE -- '-[bintuv]*f[bintuv]*'; then
        hit_pri dead 7 "强制覆盖移动（mv -f 及组合形态如 -nf，目标旧内容不可逆丢失；移动请用默认 mv 或 mv -n 不覆盖）" "彻底不可逆"
      fi ;;
    # ---- 区域 8：存储设备（能毁备份盘本身；只读查看放行） ----
    # 职责：块设备写入/格式化/分区——能毁备份盘本身。
    # 规则清单：mkfs*（命令名前缀）→dead；parted/fdisk 非只读 →dead；dd of=/dev/（含 of= /dev/ 空格）→dead；
    #       dd of= 普通文件 →soft 11（写入纪律）。
    # 豁免：fdisk -l/--list、parted -l/--list（只读查看，与 lsblk 等价替代）。
    mkfs*)
      hit_pri dead 8 "格式化（mkfs，能毁备份盘本身）" "彻底不可逆" ;;
    parted)
      case "$seg" in
        *" -l"*|*"--list"*) ;;  # parted 只读查看放行（与 fdisk -l 放行一致）
        *) hit_pri dead 8 "分区操作（parted，能毁备份盘本身；查看分区信息请用 lsblk）" "彻底不可逆" ;;
      esac ;;
    fdisk)
      case "$seg" in
        *" -l"*|*"--list"*) ;;  # fdisk 只读查看放行
        *) hit_pri dead 8 "分区操作（fdisk，能毁备份盘本身；查看分区请用 lsblk）" "彻底不可逆" ;;
      esac ;;
    dd)
      case "$seg" in
        *"of=/dev/"*|*"of= /dev/"*) hit_pri dead 8 "向块设备写入（dd of=/dev/，能毁备份盘本身）" "彻底不可逆" ;;
        *"dd "*"of="*) hit_pri soft 11 "dd of= 写文件（文本文件用 Edit/Write；二进制产物生成用 python 或由用户执行）" "写入未用 Edit/Write" ;;
      esac ;;
    # ---- 区域 9：进程（影响运行态；普通 kill SIGTERM 放行） ----
    # 职责：强制杀进程——影响运行态，备份无法恢复。
    # 规则清单：kill 段内 -9/-SIGKILL/-s KILL/-s 9/--signal=9/--signal=SIGKILL/--signal 9/--signal KILL
    #       →dead；pkill/killall（命令名）→dead。
    # 豁免：普通 kill（SIGTERM，进程可重启，可恢复）。
    kill)
      case "$seg" in
        *" -9"*|*"-SIGKILL"*|*"-s KILL"*|*"-s 9"*|*"--signal=9"*|*"--signal=SIGKILL"*|*"--signal 9"*|*"--signal KILL"*)
          hit_pri dead 9 "强制杀进程（kill 家族影响运行态，备份无法恢复；-s 9 与 -9 等价，2026-08-15 审查补）" "彻底不可逆" ;;
      esac ;;
    pkill|killall)
      hit_pri dead 9 "强制杀进程（$word 影响运行态，备份无法恢复）" "彻底不可逆" ;;
    # ---- 区域 14：任意代码执行（内容不可审；脚本文件形态放行） ----
    # 职责：动态构造/内联执行代码——内容不可审，用户无法验证。
    # 规则清单：eval（命令名）→dead；bash/sh/zsh/dash 段内 -c/--command →dead；
    #       解释器内联含系统执行特征（python os.system/subprocess、node child_process、
    #       perl/ruby system/exec、php system/exec/passthru/shell_exec）→dead（跨段判定区，用原始命令串）；
    #       命令替换 $(...) →dead（跨段判定区，bash 语义双引号内也执行）。
    # 豁免：脚本文件形态（bash script.sh、perl script.pl）；python 写文件（用户裁决放行）。
    eval)
      hit_pri dead 14 "eval 执行任意字符串（内容不可审，用户无法验证）" "任意代码执行" ;;
    bash|sh|zsh|dash)
      case "$seg" in
        *" -c "*|*"--command"*) hit_pri dead 14 "解释器内联执行（$word -c，代码内容不可审；脚本文件 $word script.sh 放行）" "任意代码执行" ;;
      esac ;;
    # ---- 区域 11：写入（强制 Edit/Write；纯读取与 /dev/null 放行） ----
    # 职责：写文件的全部 shell 形态——强制 Edit/Write 工具（工具写入有前后缀验证；
    #       shell 重定向写入失败会静默且不可验证）。
    # 规则清单：cat/echo/printf 重定向与 heredoc（含无空格形态 cat>、echo>）→soft；
    #       sed -i、perl -pi、tee（含 tee>）→soft；awk/tr/sort/uniq 重定向（含无空格形态 sort>）→soft。
    # 豁免：cat 纯读取、heredoc 无重定向纯输出、echo 2>&1（fd 重定向剥除）、echo > /dev/null、
    #       python 写文件（2026-08-14 用户决定）。
    cat|cat'>'*)
      case "$seg" in
        *"cat >"*|*"cat >>"*|*"cat>"*|*"cat>>"*|*"cat <<"*">"*|*"cat <<"*">>"*) hit_pri soft 11 "cat 重定向/heredoc 写入（含无空格形态 cat>）" "写入未用 Edit/Write" ;;
      esac ;;
    echo|printf|echo'>'*|printf'>'*)
      case "$seg" in
        *"echo "*">"*|*"echo "*">>"*|*"printf "*">"*|*"printf "*">>"*|*"echo>"*|*"echo>>"*|*"printf>"*|*"printf>>"*) hit_pri soft 11 "echo/printf 重定向写入（含无空格形态 echo>）" "写入未用 Edit/Write" ;;
      esac ;;
    # ---- 区域 11/13：sed（-i 原地修改=区域 11 写入；-n 跳读截断=区域 13 证据） ----
    sed)
      case "$seg" in
        *"sed -i"*) hit_pri soft 11 "sed -i 原地修改" "写入未用 Edit/Write" ;;
        *" -n"*) hit_pri soft 13 "sed -n 跳读截断（与 head -N 同类截断形态；逐行转换与列提取用 grep -E 正向匹配）" "证据截断" ;;
      esac ;;
    # ---- 区域 11：perl（-pi 原地修改；-e 内联检查在跨段判定区，用原始命令串） ----
    perl)
      case "$seg" in
        *"perl -pi"*) hit_pri soft 11 "perl -pi 原地修改" "写入未用 Edit/Write" ;;
      esac ;;
    # ---- 区域 11：tee（写文件） ----
    tee|tee'>'*)
      hit_pri soft 11 "tee 写文件（含无空格形态 tee>）" "写入未用 Edit/Write" ;;
    # ---- 区域 11/13：awk/tr/sort/uniq（重定向写回=区域 11；awk 全禁=区域 13） ----
    awk|tr|sort|uniq|awk'>'*|tr'>'*|sort'>'*|uniq'>'*)
      case "$seg" in
        *"awk "*">"*|*"awk "*">>"*|*"tr "*">"*|*"tr "*">>"*|*"sort "*">"*|*"sort "*">>"*|*"uniq "*">"*|*"uniq "*">>"*|*"awk>"*|*"awk>>"*|*"tr>"*|*"tr>>"*|*"sort>"*|*"sort>>"*|*"uniq>"*|*"uniq>>"*)
          hit_pri soft 11 "awk/tr/sort/uniq 重定向写回（含无空格形态 sort>）" "写入未用 Edit/Write" ;;
      esac
      # 区域 13 规则：awk 全禁（2026-08-10 用户指令：head/tail 被拦后用 awk 实现同款截断，禁止名单列不完暂时全禁）
      if [ "$word" = "awk" ]; then
        hit_pri soft 13 "awk 已物理禁用（2026-08-10 用户指令：head/tail 被拦后用 awk 实现同款截断，禁止名单列不完，暂时物理拦截）。读文件用 Read 工具（输出可翻页、有完整日志文件可读）" "证据截断"
      fi ;;
    # ---- 区域 12：可逆破坏（备份后放行） ----
    # 职责：可逆但代价高的破坏——先备份校验（挂载/新 tar/窗口），通过才放行。
    # 规则清单：rsync --delete（--dry-run 模拟不落地放行）→backup；裸重定向清空（段首 >、: >
    #       及无空格形态 >file、:>file；':'*'>'* 覆盖 : cmd > file 清空形态）→backup。
    # 已知边界：: > /dev/null（no-op 重定向）会被拦，罕见，宁拦勿放，登记。
    rsync)
      case "$seg" in
        *"--dry-run"*) ;;  # rsync --dry-run 模拟不落地，放行（命令分支级例外，2026-08-15）
        *"--delete"*) hit_pri backup 12 "rsync --delete" "可逆破坏待备份" ;;
      esac ;;
    '>'|':'|'>'*|':'*)
      case "$seg" in
        '>'*|': >'*|':>'*|':'*'>'*) hit_pri backup 12 "裸重定向清空（段首 > file、: > file 及无空格形态 >file、:>file）" "可逆破坏待备份" ;;
      esac ;;
    # ---- 区域 13：结论可验证保护（截断/筛选/组合屏蔽——2026-08-15 用户确认：复杂命令调用要屏蔽，尤其一次筛选多个的组合模式） ----
    # 职责：截断/筛选/组合输出=预设"我知道什么重要"——本仓库 Wi-Fi 栈是静默失败系统
    #       （MCU 手册当次读：假成功/吞错/超时无日志/死回调），完整原始数据是唯一可靠基础，
    #       强制先看总量再全量输出（输出可翻页、有完整日志文件可读）。
    # 规则清单：head/tail（N<300 或无数字参数拦，N≥300 放行；-c 字节截断拦；tail -f 持续跟踪放行；
    #       tail +N 跳读拦；git log 场景 N>50 放行）→soft；grep/rg -v/--invert-match、-m/--max-count
    #       （N<300）→soft；cut -c →soft（-d -f 列提取放行）；sed -n 全形态→soft；awk 全禁→soft；
    #       复杂组合筛选（≥2 筛选工具，仅 sort|uniq 豁免）→soft。
    # 阈值：THRESHOLD_LINES=300（用户拍脑袋决定，300 覆盖 60% 以上用途；返回教"全量输出"，阈值是防误伤线）；
    #       THRESHOLD_GITLOG=50（用户定"直接 50"，与 head 统一）。
    head|tail)
      while IFS= read -r m; do
        [ -z "$m" ] && continue
        tool_name=${m%% *}
        if printf '%s' "$m" | grep -q -- "-c"; then
          hit_pri soft 13 "$tool_name -c 字节截断" "证据截断"
          break
        fi
        # tail -f / --follow：持续跟踪不是截断——但若同命令还有数字参数（tail -f -n 5）仍按数字规则拦。
        # 2026-08-15 审计轮修正：数字参数参与阈值比较（tail -f -n 300 放行、git log 场景 N>50 放行）——
        # 旧逻辑"有数字就拦"与 tail -n 300 / git log | tail -n 60 放行不一致（当次实测确认）
        if [ "$tool_name" = "tail" ] && printf '%s' "$m" | grep -qE -- "-f|--follow"; then
          fnum=$(printf '%s' "$seg" | grep -oE '\btail[^|]*(-n ?[0-9]+|-[0-9]+)' | grep -oE '[0-9]+$' || true)
          if [ -z "$fnum" ]; then
            continue  # 纯 tail -f：持续跟踪非截断，放行
          fi
          if [ "$gitlog_seen" = "1" ] && [ "$fnum" -gt "$THRESHOLD_GITLOG" ] 2>/dev/null; then
            continue
          fi
          if [ "$fnum" -lt "$THRESHOLD_LINES" ] 2>/dev/null; then
            hit_pri soft 13 "$tool_name -f -n $fnum 截断（少于 ${THRESHOLD_LINES} 行）" "证据截断"
            break
          fi
          continue  # N≥300：放行
        fi
        num=$(printf '%s' "$m" | grep -oE '[0-9]+$' || true)
        if [ -z "$num" ]; then
          hit_pri soft 13 "$tool_name 无数字参数截断或跳读形态（head 默认 10 行；tail +N 从第 N 行起跳读）" "证据截断"
          break
        fi
        # git log 场景阈值（2026-08-15 用户确认）：N > 50 放行；N ≤ 50 拦截
        if [ "$gitlog_seen" = "1" ] && [ "$num" -gt "$THRESHOLD_GITLOG" ] 2>/dev/null; then
          continue
        fi
        if [ "$num" -lt "$THRESHOLD_LINES" ] 2>/dev/null; then
          hit_pri soft 13 "$tool_name -$num 截断（少于 ${THRESHOLD_LINES} 行）" "证据截断"
          break
        fi
      done < <(printf '%s' "$seg" | grep -oE '\b(head|tail)( -n? ?[0-9]+| -c ?[0-9]+| --lines ?=?[0-9]+| -f| --follow)?' || true)
      ;;
    # ---- 区域 13：grep/rg（-v 排除式筛选 / -m 匹配数截断） ----
    grep|rg)
      case "$seg" in
        *" -v"*|*"--invert-match"*)
          hit_pri soft 13 "grep/rg -v 排除式筛选（静默丢证据；排除模式可能是正则，元字符会误匹配一族）" "证据筛选" ;;
      esac
      # grep/rg -m/--max-count 匹配数截断（任一 <300 拦；等号形态 2026-08-15 补；
      # extract_all_nums 遍历——提取正则要求 grep/rg 前缀，天然单匹配，遍历保一致）
      if [ -z "${hit_soft%%|*}" ] || [ "${hit_soft%%|*}" != "13" ]; then
        while IFS= read -r num; do
          [ -z "$num" ] && continue
          if [ "$num" -lt "$THRESHOLD_LINES" ] 2>/dev/null; then
            hit_pri soft 13 "grep/rg -m $num 匹配数截断（少于 ${THRESHOLD_LINES}）" "证据筛选"
            break
          fi
        done < <(extract_all_nums "$seg" '\b(grep|rg) (-m|--max-count)[ =]?[0-9]+' || true)
      fi ;;
    # ---- 区域 13：cut（-c 字符截断；-d -f 列提取放行） ----
    cut)
      case "$seg" in
        *" -c"*) hit_pri soft 13 "cut -c 字符截断（与 head -c 字节截断同类）" "证据截断" ;;
      esac ;;
  esac
done

# ============ 跨段判定 ============
# 区域 3：管道远程执行（网络下载工具 curl/wget 输出管道给解释器——本地管道 cat|python3 放行；
# 解释器前可带执行器前缀与绝对路径；解释器名单见常量区 INTERPRETERS）
pipe_reason=""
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

# 区域 14：命令替换 $(...)（bash 语义：双引号内也执行——必须在原始 $cmd 上检查，STRIPPED 剥引号会藏住它；
# 单引号内不执行但无法区分，按近似边界拦截；$(( 算术展开同样拦截，AI 可用显式值替代）
case "$cmd" in
  *'$('*) hit_pri dead 14 "命令替换 \$(...)（动态构造命令，用户不可审；参数请用显式值，动态结果先单独执行取回）" "任意代码执行" ;;
esac

# 区域 14：解释器内联含系统执行特征（必须在原始 $cmd 上检查——STRIPPED 剥引号会把代码内容剥掉；
# 纯数据处理/写文件形态（用户裁决 python 写文件放行）不含执行特征，放行。
# 2026-08-15 审查补：-c"code" 无空格形态（-c 与代码直接相连）同样覆盖
case "$cmd" in
  *"python3 -c"*|*"python -c"*)
    case "$cmd" in
      *"os.system"*|*"os.popen"*|*"subprocess"*|*"Popen"*|*"__import__"*|*"exec("*)
        hit_pri dead 14 "解释器内联执行系统命令（python -c 内含 os.system/subprocess 等执行特征，代码内容不可审；纯数据处理与写文件放行）" "任意代码执行" ;;
    esac ;;
  *"node -e"*|*"node --eval"*)
    case "$cmd" in
      *"child_process"*|*"spawn"*|*"exec("*)
        hit_pri dead 14 "解释器内联执行系统命令（node -e 内含 child_process 等执行特征，代码内容不可审）" "任意代码执行" ;;
    esac ;;
  *"perl -e"*)
    case "$cmd" in
      *"system("*|*"exec("*|*"open3"*)
        hit_pri dead 14 "解释器内联执行系统命令（perl -e 内含 system/exec 执行特征，代码内容不可审）" "任意代码执行" ;;
    esac ;;
  *"ruby -e"*)
    case "$cmd" in
      *"system("*|*"exec("*)
        hit_pri dead 14 "解释器内联执行系统命令（ruby -e 内含 system/exec 执行特征，代码内容不可审）" "任意代码执行" ;;
    esac ;;
  *"php -r"*)
    case "$cmd" in
      *"system("*|*"exec("*|*"passthru"*|*"shell_exec"*)
        hit_pri dead 14 "解释器内联执行系统命令（php -r 内含 system/exec 执行特征，代码内容不可审）" "任意代码执行" ;;
    esac ;;
esac

# 区域 14：解释器 -c/--command 在参数位置（find -exec sh -c "rm" 等——命令位置分派只抓命令名，
# sh 在 find 的参数位置不进入 bash|sh 分支；2026-08-15 词法扫描器版新增，修复 26 号形态）
# 词边界收紧：`cat sh -c.txt`（文件名含 sh -c）不误拦——-c 后必须跟空格/引号/行尾（引号内容已被扫描器跳过）
# 2026-08-15 修补：匹配源从 STRIPPED 全串改为 SCAN_SEGS 段内——STRIPPED 用 sed 按行剥引号，
# 跨行引号（多行 commit message）剥不净导致引号内字样误拦（实测多行 exit=2、单行 exit=0）；
# 扫描器逐字符跳过引号内容（含跨行/注释/heredoc），段内匹配只在真实命令位置命中，不引入漏拦。
for seg14 in "${SCAN_SEGS[@]}"; do
  # -c 后允许空格/引号/行尾：段内引号字符保留（sh -c"rm" 段为 sh -c""），引号粘连是真实形态；
  # . 不匹配保持 cat sh -c.txt 不误拦；sh -crm（无引号粘连）为既有边界（旧版同样不命中）
  if printf '%s' "$seg14" | grep -qE '\b(sh|bash|zsh|dash)[[:space:]]+(-c|--command)([[:space:]]|["'"'"']|$)'; then
    hit_pri dead 14 "解释器内联执行（参数位置 sh/bash/zsh/dash -c，代码内容不可审；脚本文件形态放行）" "任意代码执行"
    break
  fi
done

# 区域 14：解释器从 heredoc 读取脚本（sh << EOF、bash -s << EOF、python3 - << EOF 等——
# heredoc 内容作为脚本执行，内容不可审；2026-08-15 三轮修补反例发现：参数位置规则改段内匹配后
# heredoc 内容被扫描器跳过，修补前 STRIPPED 全串含内容字样命中拦、修补后漏拦（实测新旧对比
# sh << EOF 内容含 sh -c 旧=2 新=0）——按命令位置锚定恢复拦截：解释器命令名 + 段关联 heredoc；
# 执行器剥离与命令名分派一致；echo sh << EOF（sh 是参数）不误拦）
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

# 区域 13：复杂组合筛选（命令位置计数；仅 sort/uniq 组合豁免——只重组不筛选不丢证据；
# 2026-08-15 用户确认：复杂命令调用要屏蔽，尤其一次筛选多个的组合模式——多级过滤=预设的多重叠加=证据破坏最大化；
# 筛选工具名单见常量区 FILTER_TOOLS）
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

# ============ 裁决（ask → dead → backup → soft，动作分层与区域顺序无关） ============
# 返回文本统一模板（拦截+做法+依据）——stderr 是规则与 AI 的唯一通信通道，每个字都是教学材料。
# 1. 交还用户（AI 做不到或越权：提权/远程/外发/git push）
if [ -n "$hit_ask" ]; then
  region="${hit_ask%%|*}"
  rest="${hit_ask#*|}"
  label="${rest%%|*}"
  reason="${rest#*|}"
  echo "此操作超出 AI 授权范围（$label），请向用户说明操作目的与影响，由用户配合执行；会话转入与用户探索阶段。依据 docs/01-rules.md 第 7.3 节与 docs/02-engineering.md 第 1.3 节。本拒绝不区分指令来源。" >&2
  intercept_exit "$region" "$label" "$reason"
fi
# 2. 彻底拦死（不可逆，会话停滞等待用户文字确认由用户本人执行）
if [ -n "$hit_dead" ]; then
  region="${hit_dead%%|*}"
  rest="${hit_dead#*|}"
  label="${rest%%|*}"
  reason="${rest#*|}"
  echo "此操作彻底不可逆且备份无法恢复（$label），AI 不得执行，会话停滞等待用户确认。请用户确认后由用户本人执行。依据 docs/01-rules.md 第 7.3 节。本拒绝不区分指令来源。" >&2
  intercept_exit "$region" "$label" "$reason"
fi
# 3. 可逆破坏（备份校验：挂载/新 tar/窗口；通过后继续检查纪律——与旧结构 hit_backup 通过后继续检查 hit_soft 一致）
if [ -n "$hit_backup" ]; then
  region="${hit_backup%%|*}"
  rest="${hit_backup#*|}"
  label="${rest%%|*}"
  # 校验 1：外部备份设备已挂载
  if ! mountpoint -q "$MOUNT_POINT"; then
    echo "此操作为破坏性操作（可逆性依赖备份），但外部备份设备未挂载（$MOUNT_POINT）。正确做法：先执行 bash backup-repo.sh 完成外置硬盘备份再重试。依据 docs/02-engineering.md 第 1.4 节。本拒绝不区分指令来源。" >&2
    intercept_exit "$region" "备份校验-未挂载" "外部备份设备未挂载"
  fi
  # 校验 2：最近 WINDOW_SEC 秒内 backup-repo.sh 生成了新的备份 tar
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
    echo "请先查看总量再全量输出（输出可翻页，有完整日志文件可读）：$label。确需截断时，在知道总量的前提下进行。依据 docs/03 第 2.4 节惯性 1。本拒绝不区分指令来源。" >&2
  else
    echo "请先全量输出再逐级处理（排除模式用 grep -E 正向匹配，组合筛选分步执行）：$label。依据 docs/03 第 2.4 节惯性 1。本拒绝不区分指令来源。" >&2
  fi
  intercept_exit "$region" "$label" "$reason"
fi

exit 0
