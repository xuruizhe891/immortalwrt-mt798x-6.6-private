#!/usr/bin/env bash
# kimi-code PreToolUse hook: 本仓库 Bash 命令守卫（拦截四段，2026-08-14 结构整理版）
# 协议：
#   stdin = JSON（snake_case）：cwd / tool_name / tool_input
#   退出码：0 放行 / 2 阻止（stderr 作为 reason 全文写回上下文给 AI——官方文档确认，返回文本是规则与 AI 的唯一通信通道）
# 拦截四段（拒绝级别：必须，不区分指令来源，含用户直接命令；执行顺序按危害降序：1a→1→2→3）：
#   1a. 绝对禁止（直接拦截，无备份豁免）：sudo/su/pkexec 提权、git push、curl/wget POST 外发、
#       管道执行远程脚本（|bash/|sh/|python）、系统重启关机（含 systemctl reboot/init 6）、
#       强制杀进程（kill -9/-SIGKILL/pkill/killall）、git gc/prune/reflog 对象库清理
#   1. 破坏性命令——执行前必须已成功执行 backup-repo.sh（docs/02-engineering.md 第 1.4 节）：
#      git：reset --hard/--soft/--mixed/reset HEAD、rebase、branch -D/-f、checkout -B/-f/--、
#           restore、tag -d、filter-branch、commit --amend、clean -f、rm、pull、update-ref -d、
#           stash clear/drop、rsync --delete、truncate、unlink
#      rm：-rf 任意组合、含 -r 的递归删除、长选项 --recursive；find -delete/-exec rm；裸重定向清空
#   2. 非官方工具写入（cat>/cat>>/heredoc、echo/printf 重定向、sed -i、perl -pi、tee、dd of=、
#      awk/tr/sort/uniq 重定向）——写文件只用 Edit/Write（docs/01-rules.md 第 7.3 节）
#      python 写文件放行（2026-08-14 用户决定）：数据处理刚需、命令串可见、产物可恢复；
#      python 作为远程代码执行器由 1a 管道执行拦截覆盖
#   3. 证据截断/筛选（docs/03 第 2.4 节惯性 1）：
#      head/tail -N（N<300 或无参数）、head/tail -c（字节）、grep -v（排除式筛选）、
#      grep -m N（N<300）、管道 cut/sed -n、awk 全禁（2026-08-10 用户指令）、
#      复杂组合筛选（grep/cut/sed/awk/sort/uniq 出现 ≥2 个）
# 例外：脚本自身路径不匹配本仓库 → 放行（v2.3 SELF_DIR 判断，脚本自身路径是权威来源）；
#      命令含 --dry-run / --abort / --continue / --skip → 放行；写入目标为 /dev/null → 放行；
#      head/tail -N 且 N≥300 → 放行；git log 场景 head/tail -N 且 N>50 → 放行（v2.6）；
#      grep -m N 且 N≥300 → 放行；sed -n '范围p' 直接读文件（无管道）→ 放行。
# 实现要点：匹配前先剥除引号内容、/dev/null 重定向与 fd 重定向（2>&1，STRIPPED），避免误伤
#      `echo "a > b"`、`grep "head"`、`cmd 2>/dev/null`、`echo x 2>&1` 类合法命令。
set -u

REPO_MARK="0621V2-mt798x-6.6-mtwifi"
# 备份路径必须与 backup-repo.sh 的 BACKUP_ROOT 一致（当前仓库：repo-backups-0802；2026-08-07 修正，
# 原 repo-backups 为旧仓库路径，曾导致备份校验永远找不到新备份）
BACKUP_DIR="/media/rz/284A-3698/repo-backups-0802"
MOUNT_POINT="/media/rz/284A-3698"
WINDOW_SEC=300

JSON=$(cat)

if command -v jq >/dev/null 2>&1; then
  cwd=$(printf '%s' "$JSON" | jq -r '.cwd // empty' 2>/dev/null)
  cmd=$(printf '%s' "$JSON" | jq -r '.tool_input.command // .tool_input.shell // empty' 2>/dev/null)
  tool=$(printf '%s' "$JSON" | jq -r '.tool_name // empty' 2>/dev/null)
else
  cwd=$(printf '%s' "$JSON" | sed -n 's/.*"cwd"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  c1=$(printf '%s' "$JSON"  | sed -n 's/.*"command"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  c2=$(printf '%s' "$JSON"  | sed -n 's/.*"shell"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  cmd="${c1:-$c2}"
  tool=$(printf '%s' "$JSON" | sed -n 's/.*"tool_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
fi

[ "$tool" = "Bash" ] || exit 0
# 仓库范围：用 hook 脚本自身路径判断（2026-08-07 修复——CLI 传的 cwd 是进程启动目录，实测为 /home/rz
# 而非会话项目目录，原 `case "$cwd"` 检查永远不匹配导致全部放行；脚本自身路径含仓库名，是权威来源）
SELF_DIR=$(cd "$(dirname "$0")" && pwd)
case "$SELF_DIR" in *"$REPO_MARK"*) ;; *) exit 0 ;; esac

# 剥除引号内容、/dev/null 重定向与 fd 重定向（2>&1 等），得到用于模式匹配的干净命令
# （2026-08-14 起全部规则统一用 STRIPPED——此前规则 1a/1 用原始 $cmd 匹配，commit message 等引号内
#  出现 sudo/pkexec/reboot 等字样会被误拦为真实命令；2026-08-14 git add && git commit 被拦即此因）
STRIPPED=$(printf '%s' "$cmd" | sed "s/\"[^\"]*\"/ /g; s/'[^']*'/ /g; s|[0-9]*>[[:space:]]*/dev/null||g; s|[0-9]*>>[[:space:]]*/dev/null||g; s|[0-9]*>&[0-9]||g")

# 例外：含 --dry-run / --abort / --continue / --skip 的命令放行（只读/模拟执行；用 STRIPPED 匹配——
# 引号内字样不构成例外，`git push && echo "--dry-run"` 不能因此短路放行绕过规则 1a）
case "$STRIPPED" in
  *--dry-run*|*--abort*|*--continue*|*--skip*) exit 0 ;;
esac

# ============ 规则 1a：绝对禁止（直接拦截，无需备份——由用户执行） ============
# 仓库 pull-only：任何 git push 都由用户执行（docs/02-engineering.md 第 1.3 节；--dry-run 已被全局例外放行）
# 提权/系统操作/外发/远程执行/对象库清理：AI 无授权不得执行
# python 边界（2026-08-14）：本地数据处理/写文件放行；`| python` 与 `| bash` 同类（执行下载的未知代码），拦截
forbidden_reason=""
if printf '%s' "$STRIPPED" | grep -qE '\bsudo\b|\bsu([ -]|$)|\bpkexec\b'; then
  forbidden_reason="sudo/su/pkexec（无授权提权，系统级操作由用户执行）"
fi
if [ -z "$forbidden_reason" ]; then
  case "$STRIPPED" in
    *"git push"*)
      forbidden_reason="git push（仓库与上游为单向 pull-only 关系，push 由用户执行）" ;;
    *"curl"*" -X POST"*|*"curl"*" -d"*|*"curl"*"--data"*|*"wget"*"--post-data"*)
      forbidden_reason="curl/wget POST 外发（向外部服务发送数据属于外发操作，由用户执行）" ;;
    *"| bash"*|*"|bash"*|*"| sh"*|*"|sh"*|*"| python"*|*"|python"*)
      forbidden_reason="管道执行远程脚本（下载内容直接交给解释器执行未知代码，由用户执行）" ;;
    *"reboot"*|*"shutdown"*|*"poweroff"*|*"systemctl reboot"*|*"systemctl poweroff"*|*"init 6"*|*"init 0"*)
      forbidden_reason="系统重启/关机（中断工作，由用户执行）" ;;
    *"kill -9"*|*"pkill"*|*"killall"*|*"kill -SIGKILL"*|*"kill -s KILL"*)
      forbidden_reason="强制杀进程（kill 家族影响运行态，由用户执行）" ;;
    *"git gc"*|*"git prune"*|*"git reflog expire"*|*"git reflog delete"*)
      forbidden_reason="git 对象库清理（gc/prune/reflog 会删除不可达对象与恢复信息——历史教训：squash 原始 hash 已被 gc 清除；由用户执行）" ;;
  esac
fi
if [ -n "$forbidden_reason" ]; then
  echo "拒绝执行命令：$forbidden_reason。本拒绝为绝对禁止级别，不区分指令来源。" >&2
  exit 2
fi

# ============ 规则 1：高危/破坏性命令（执行前必须已成功执行 backup-repo.sh） ============
# 依据：docs/02-engineering.md 第 1.4 节
is_destructive=0
case "$STRIPPED" in
  *"git reset --hard"*)       is_destructive=1 ;;
  *"git reset --soft"*)       is_destructive=1 ;;
  *"git reset --mixed"*)      is_destructive=1 ;;
  *"git reset HEAD"*)         is_destructive=1 ;;
  *"git rebase"*)             is_destructive=1 ;;
  *"git branch -D"*)          is_destructive=1 ;;
  *"git branch -f"*)          is_destructive=1 ;;
  *"git checkout -B"*)        is_destructive=1 ;;
  *"git checkout -f"*)        is_destructive=1 ;;
  *"git checkout --"*)        is_destructive=1 ;;
  *"git restore"*)            is_destructive=1 ;;
  *"git tag -d"*)             is_destructive=1 ;;
  *"git filter-branch"*)      is_destructive=1 ;;
  *"git commit --amend"*)     is_destructive=1 ;;
  *"git clean -f"*)           is_destructive=1 ;;
  *"git rm"*)                 is_destructive=1 ;;
  *"git pull"*)               is_destructive=1 ;;
  *"git update-ref -d"*)      is_destructive=1 ;;
  *"git stash clear"*)        is_destructive=1 ;;
  *"git stash drop"*)         is_destructive=1 ;;
  *"rsync --delete"*)         is_destructive=1 ;;
  *"truncate"*)               is_destructive=1 ;;
  *"unlink"*)                 is_destructive=1 ;;
esac
# rm 变体：参数同时含 r 与 f（-rf/-fr/-Rf/-r -f 任意组合）、含 r 的递归删除（-r）、长选项递归（--recursive，无论是否带 --force）
if [ "$is_destructive" = "0" ]; then
  if printf '%s' "$STRIPPED" | grep -qE '\brm([[:space:]]+-[a-zA-Z]*[rR][a-zA-Z]*[fF]|[[:space:]]+-[a-zA-Z]*[fF][a-zA-Z]*[rR]|[[:space:]]+-[a-zA-Z]*[rR]|[[:space:]]+--recursive)'; then
    is_destructive=1
  fi
fi
# find 删除（-delete / -exec rm / -execdir rm）
if [ "$is_destructive" = "0" ]; then
  if printf '%s' "$STRIPPED" | grep -qE '\bfind\b.*(-delete|-exec[^|]*rm)'; then
    is_destructive=1
  fi
fi
# 裸重定向清空文件（`> file` 行首/分号/&&/|| 后；echo/cat 等前置工具已由写入规则拦）
if [ "$is_destructive" = "0" ]; then
  if printf '%s' "$STRIPPED" | grep -qE '(^|;|&&|\|\|)[[:space:]]*>[[:space:]]*[^&| ]'; then
    is_destructive=1
  fi
fi

if [ "$is_destructive" != "0" ]; then
# 校验 1：外部备份设备已挂载
if ! mountpoint -q "$MOUNT_POINT"; then
  echo "拒绝执行破坏性命令：外部备份设备未挂载（$MOUNT_POINT）。正确做法：先执行 bash backup-repo.sh 完成外置硬盘备份再重试。依据 docs/02-engineering.md 第 1.4 节。本拒绝不区分指令来源。" >&2
  exit 2
fi

# 校验 2：最近 WINDOW_SEC 秒内 backup-repo.sh 生成了新的备份 tar
LATEST_TAR=$(ls -t "$BACKUP_DIR"/0621V2-mt798x-6.6-mtwifi-auto-*.tar 2>/dev/null | head -1)
if [ -z "$LATEST_TAR" ]; then
  echo "拒绝执行破坏性命令：$BACKUP_DIR 中没有任何自动备份 tar。正确做法：先执行 bash backup-repo.sh 完成外置硬盘备份再重试。依据 docs/02-engineering.md 第 1.4 节。本拒绝不区分指令来源。" >&2
  exit 2
fi
TAR_MTIME=$(stat -c '%Y' "$LATEST_TAR" 2>/dev/null || echo 0)
NOW=$(date +%s)
ELAPSED=$((NOW - TAR_MTIME))
if [ "$ELAPSED" -gt "$WINDOW_SEC" ]; then
  echo "拒绝执行破坏性命令：最近的备份 tar 生成于 ${ELAPSED}s 前，超过 ${WINDOW_SEC}s 窗口。正确做法：先执行 bash backup-repo.sh 生成新备份再重试。依据 docs/02-engineering.md 第 1.4 节。本拒绝不区分指令来源。" >&2
  exit 2
fi
fi

# ============ 规则 2：非官方工具写入（写文件只用 Edit/Write） ============
# 依据：docs/01-rules.md 第 7.3 节；docs/03 第 2.4 节惯性清单
# python 写文件放行（2026-08-14 用户决定）：数据处理刚需、命令串完整可见、产物可恢复；python 作为远程代码执行器由规则 1a 管道执行拦截覆盖
write_reason=""
case "$STRIPPED" in
  *"cat >"*|*"cat >>"*|*"cat <<"*)
    write_reason="cat 重定向/heredoc 写入" ;;
  *"echo "*">"*|*"echo "*">>"*|*"printf "*">"*|*"printf "*">>"*)
    write_reason="echo/printf 重定向写入" ;;
  *"sed -i"*)
    write_reason="sed -i 原地修改" ;;
  *"perl -pi"*)
    write_reason="perl -pi 原地修改" ;;
  *"tee "*)
    write_reason="tee 写文件" ;;
  *"dd "*"of="*)
    write_reason="dd of= 写文件" ;;
  *"awk "*">"*|*"awk "*">>"*)
    write_reason="awk 重定向写文件" ;;
  *"tr "*">"*|*"sort "*">"*|*"uniq "*">"*)
    write_reason="tr/sort/uniq 重定向写回" ;;
esac
if [ -n "$write_reason" ]; then
  echo "拒绝执行写入命令：$write_reason。正确做法：写文件只用 Edit/Write 工具（命令输出需保存为文件时同理）。依据 docs/01-rules.md 第 7.3 节。本拒绝不区分指令来源。" >&2
  exit 2
fi

# ============ 规则 3：证据截断/筛选（先 wc -l 看总量再全量看） ============
# 依据：docs/03 第 2.4 节惯性 1
# 3a. head/tail 行数/字节截断（tail 与 head 同等：N<300 或无参数拦，N≥300 放行；tail -f 持续跟踪非截断，无数字参数时放行）
headtail_reason=""
while IFS= read -r m; do
  [ -z "$m" ] && continue
  tool_name=${m%% *}
  case "$tool_name" in
    head|tail)
      if printf '%s' "$m" | grep -q -- "-c"; then
        headtail_reason="$tool_name -c 字节截断"
        break
      fi
      # tail -f / --follow：持续跟踪不是截断；但若同命令还有数字参数（tail -f -n 5）仍按数字规则拦
      if [ "$tool_name" = "tail" ] && printf '%s' "$m" | grep -qE -- "-f|--follow"; then
        if ! printf '%s' "$STRIPPED" | grep -qE '\btail[^|]*(-n ?[0-9]+|-[0-9]+)'; then
          continue
        fi
      fi
      num=$(printf '%s' "$m" | grep -oE '[0-9]+$' || true)
      if [ -z "$num" ]; then
        headtail_reason="$tool_name 无参数截断（默认 10 行）"
        break
      fi
      # git log 场景 head 特殊阈值（v2.6 用户确认）：N > 50 放行（AI 至少在认真看 50+ 条）；
      # N ≤ 50 拦截（相对 reflog 835 条原始提交是严重少看——AI 能 head 3 个绝不多给的惯性正是要拦的）
      if printf '%s' "$STRIPPED" | grep -qE '\bgit log\b' && [ "$num" -gt 50 ] 2>/dev/null; then
        continue
      fi
      if [ "$num" -lt 300 ] 2>/dev/null; then
        headtail_reason="$tool_name -$num 截断（少于 300 行）"
        break
      fi
      ;;
  esac
done < <(printf '%s' "$STRIPPED" | grep -oE '\b(head|tail)( -n? ?[0-9]+| -c ?[0-9]+| -f| --follow)?' || true)

# 3b. 精确搜索/筛选：grep -v（排除式筛选）、grep -m N（匹配数截断，N<300）、管道 cut/sed -n
filter_reason=""
case "$STRIPPED" in
  *"grep -v"*|*"grep --invert-match"*)
    filter_reason="grep -v 排除式筛选（静默丢证据；排除模式可能是正则，元字符会误匹配一族）" ;;
  *"|"*"cut"*)
    filter_reason="管道 cut 列截断" ;;
  *"|"*"sed -n"*)
    filter_reason="管道 sed -n 跳读截断" ;;
esac
# 3d. awk 物理禁用（2026-08-10 用户指令：head/tail 被拦后模型改用 awk substr/NR/-F 实现同款截断与列提取——
# 禁止名单列不完，暂时全禁，解禁时同步评估替代写法）。匹配用 STRIPPED（剥引号后），`grep "awk"` 类搜索不误伤。
if [ -z "$filter_reason" ] && printf '%s' "$STRIPPED" | grep -qE '\bawk\b'; then
  filter_reason="awk 已物理禁用（2026-08-10 用户指令：head/tail 被拦后用 awk substr/NR/-F 实现同款截断，禁止名单列不完，暂时物理拦截）。读文件用 Read 工具（输出可翻页、有 output_path，超长单行同样完整读完）"
fi
# grep -m N：提取数字，N<300 拦
if [ -z "$filter_reason" ]; then
  while IFS= read -r m; do
    [ -z "$m" ] && continue
    num=$(printf '%s' "$m" | grep -oE '[0-9]+$' || true)
    if [ -n "$num" ] && [ "$num" -lt 300 ] 2>/dev/null; then
      filter_reason="grep -m $num 匹配数截断（少于 300）"
      break
    fi
  done < <(printf '%s' "$STRIPPED" | grep -oE '\bgrep (-m|--max-count) ?[0-9]+' || true)
fi
# 3c. 复杂组合筛选：筛选类工具（grep/cut/sed/awk/sort/uniq——不含 head/tail，二者由 3a 精确处理 N<300 拦/N≥300 放行）
# 出现 ≥2 个 → 直接拦截。核心思想（2026-08-07 用户确认）：复杂组合命令、过小筛选面、过于复杂 → 直接拦截并明确报错（宁拦勿放）；
# 官方文档亦建议对复杂命令用白名单/专用解析器——本 hook 用剥引号近似，无法完美区分"数据处理"与"证据截断"，故组合即拦。
if [ -z "$filter_reason" ]; then
  tool_count=$(printf '%s' "$STRIPPED" | grep -oE '\b(grep|cut|sed|awk|sort|uniq)\b' | wc -l)
  if [ "$tool_count" -ge 2 ] 2>/dev/null; then
    filter_reason="复杂组合筛选（$tool_count 个筛选工具组合）——筛选面过小/过于复杂"
  fi
fi
if [ -n "$headtail_reason" ]; then
  echo "拒绝执行截断命令：$headtail_reason。正确做法：先 wc -l 看总量，再全量输出（有 output_path 可完整读取）。依据 docs/03 第 2.4 节惯性 1。本拒绝不区分指令来源。" >&2
  exit 2
fi
if [ -n "$filter_reason" ]; then
  echo "拒绝执行筛选命令：$filter_reason。正确做法：先全量输出再逐级处理；排除模式用 grep -E 正向匹配；组合筛选分步执行。依据 docs/03 第 2.4 节惯性 1。本拒绝不区分指令来源。" >&2
  exit 2
fi

exit 0
