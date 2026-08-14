#!/usr/bin/env bash
# kimi-code PreToolUse hook: 本仓库命令守卫（危险拦截器，2026-08-15 目的导向重构版）
# 目的：拦截真实的、可能的危险操作——按可逆性与授权边界分层（2026-08-14 用户定稿），
#       即使 AI 物理上做不到的操作（sudo/ssh 无凭据）也拦截（语义=提示 AI 停下来向用户说明）。
# 范围编号（2026-08-15 登记，docs/01-rules.md 第 7.2 节）：
#   1=门控预处理例外、2=超出授权、3=彻底不可逆、4=可逆备份、5=写入强制工具、6=证据截断筛选
#   编号落在定稿层（稳定骨架），层内规则以"区域前置说明"描述，新增规则追加不后插。
# 判定模型（2026-08-15 真正重构：单次遍历 + 按命令集中规则 + 三分类命中）：
#   旧结构：六个独立循环各扫全部段（范围 2 扫全段、范围 3 扫全段……），同一命令的规则分散在
#   多个循环（git push 在范围 2、git clean 在范围 3、git reset 在范围 4）。
#   新结构：一次遍历全部命令段，按段首命令名集中分派该命令的全部危险规则（git 的规则在一处）；
#   命中按三类收集——hard（范围 2/3 无条件拦）、backup（范围 4 条件拦，备份校验通过继续）、
#   soft（范围 5/6 无条件拦）；裁决顺序：hard 拦 → backup 备份校验（不满足拦，满足继续）→ soft 拦。
#   语义与旧结构等价（优先级 2>3>4>5>6；范围 4 校验通过后仍检查范围 5/6）。
# 协议：
#   stdin = JSON（snake_case）：cwd / tool_name / tool_input
#   退出码：0 放行 / 2 阻止（stderr 作为 reason 全文写回上下文给 AI——官方文档确认，返回文本是规则与 AI 的唯一通信通道）
# 实现要点：全部规则统一用 STRIPPED（剥引号内容、/dev/null 与 fd 重定向、|& 简写后匹配），
#      引号内字样是文本不是命令（2026-08-14 git add 被拦事故根因即规则用原始命令串匹配）。
#      命令分段 + 段首命令名分派（2026-08-15 系统性重审：搜索字样/文件名不再误拦）。
#      本脚本为近似解析（sed 正则剥引号），嵌套引号/转义引号/变量展开是已知漏洞面，不伪装完美。
# 变更历史见 tmp/ai-sessions/20260814-hook工具与变更历史.md（唯一权威记录，第三十三节起为本版本）。
set -u

REPO_MARK="0621V2-mt798x-6.6-mtwifi"
# 备份路径必须与仓库根 backup-repo.sh 的 BACKUP_ROOT 保持一致（当前：repo-backups-0802；
# 2026-08-07 修正，原 repo-backups 为旧仓库路径，曾导致备份校验永远找不到新备份）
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

# ============ 范围 1：门控、预处理与例外 ============
# 职责：判定仓库范围、清洗命令串、分段解析、放行例外——本范围不拦任何命令，只决定"进不进后续判定"与"是否提前放行"
# 规则清单：
#   1.1 仓库门控——用脚本自身路径（SELF_DIR）判断：不在本仓库 → 放行（2026-08-07 修复：CLI 传的 cwd 是进程启动目录
#       实测为 /home/rz 而非会话项目目录，原 cwd 检查永远不匹配导致全部放行；脚本路径含仓库名是权威来源）
#   1.2 STRIPPED 预处理——剥引号内容、/dev/null 与 fd 重定向、|& 简写（引号内字样是文本不是命令，2026-08-14 git add 被拦事故根因）
#   1.3 命令分段——按 | 分段（管道）、每段再按 &&/||/; 分段；seg_word 取段首命令名（2026-08-15 系统性重审引入，
#       解决"搜索字样被当命令执行"的系统性误拦；管道分段同时供范围 3 的远程代码执行判定）
#   1.4 dry-run/abort 例外——含 --dry-run/--abort 放行（模拟执行不落地；abort 无损回退；2026-08-15 收紧移除
#       --continue/--skip——写操作不得豁免；引号内字样不构成例外）
#   1.5 拦截日志——每次拦截追加一行到 仓库根/tmp/ai-sessions/hook-拦截日志.md（时间/范围/规则/命令/原因），
#       HOOK_LOG=0 关闭（测试套件用）；2026-08-15 加入：规则触发可观测——此前 hook 无日志，真实拦截次数不可查
# 依据：docs/01-rules.md 第 7.3 节、docs/02-engineering.md 第 1.3 节
SELF_DIR=$(cd "$(dirname "$0")" && pwd)
case "$SELF_DIR" in *"$REPO_MARK"*) ;; *) exit 0 ;; esac

# 1.5 拦截日志（2026-08-15 加入；$0 为 hook 脚本路径，config.toml 中为绝对路径；hooks 在 .kimi-code/hooks/，上两级即仓库根）
REPO_ROOT=$(cd "$(dirname "$0")/../.." && pwd)
LOG_FILE="$REPO_ROOT/tmp/ai-sessions/hook-拦截日志.md"
intercept_exit() {
  # $1=范围编号 $2=规则名 $3=拦截原因文本
  if [ "${HOOK_LOG:-1}" != "0" ]; then
    printf '%s | 范围%s | %s | 命令: %s | %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1" "$2" "$cmd" "$3" >> "$LOG_FILE" 2>/dev/null || true
  fi
  exit 2
}

# 剥除引号内容、/dev/null 重定向与 fd 重定向（2>&1 等），得到用于模式匹配的干净命令
STRIPPED=$(printf '%s' "$cmd" | sed "s/\"[^\"]*\"/ /g; s/'[^']*'/ /g; s|[0-9]*>[[:space:]]*/dev/null||g; s|[0-9]*>>[[:space:]]*/dev/null||g; s|[0-9]*>&[0-9]||g; s|&>[[:space:]]*/dev/null||g" | sed 's/|&/|/g')

# 命令分段与段首命令名（2026-08-15 系统性重审引入）
seg_word() {
  local s="$1"
  s="${s#"${s%%[![:space:]]*}"}"   # 去前导空白
  printf '%s' "${s%%[[:space:]]*}" # 第一个词
}
cmd_segs=()
IFS='|' read -ra pipe_segs <<< "$STRIPPED"
for pseg in "${pipe_segs[@]}"; do
  while IFS= read -r cseg; do
    [ -z "$cseg" ] && continue
    cmd_segs+=("$cseg")
  done < <(printf '%s\n' "$pseg" | sed 's/&&/\n/g; s/||/\n/g; s/;/\n/g')
done

# 1.4 dry-run/abort 例外：含 --dry-run / --abort 的命令放行（--dry-run 模拟执行不落地；--abort 无损回退；
# 2026-08-15 收紧：移除 --continue/--skip——二者是写操作，不得豁免；引号内字样不构成例外）
case "$STRIPPED" in
  *--dry-run*|*--abort*) exit 0 ;;
esac

# ============ 范围 2-6 统一判定（2026-08-15 真正重构：单次遍历 + 按命令集中规则 + 三分类命中） ============
# 职责：对全部命令段做一次遍历，每段按段首命令名集中分派该命令的全部危险规则；
#       命中按三类收集——hard（范围 2/3：无条件拦）、backup（范围 4：备份校验，不满足拦、满足继续）、
#       soft（范围 5/6：无条件拦）；裁决顺序 hard → backup → soft，语义与旧六循环结构等价。
# 规则清单（按命令集中，跨范围）：
#   范围 2（超出授权）：sudo/su/pkexec、ssh/scp、git push、curl/wget 外发
#   范围 3（彻底不可逆）：reboot 家族/init/systemctl、mkfs/fdisk/parted、dd of=/dev/、kill 家族、
#       pkill/killall、mv -f、crontab -r、rm 全形态、find -delete/-exec rm、xargs rm、git clean、管道远程执行
#   范围 4（可逆备份）：git 破坏性清单、对象库清理、rsync --delete、truncate/unlink、裸重定向
#   范围 5（写入强制工具）：cat/echo/printf/sed -i/perl -pi/tee/dd of= 普通文件/awk tr sort uniq 重定向
#   范围 6（证据截断筛选）：head/tail、git log 条数、grep/rg -v/-m、cut -c、sed -n、awk 全禁、复杂组合
hit_hard=""      # 范围 2/3 命中："范围|规则名|原因"
hit_backup=""    # 范围 4 命中
hit_soft=""      # 范围 5/6 命中
hit_pri() {      # 记录命中（取同类中范围数值更小者优先）
  local scope="$1" label="$2" reason="$3" target
  if [ "$scope" -le 3 ] 2>/dev/null; then target="hit_hard"
  elif [ "$scope" = "4" ]; then target="hit_backup"
  else target="hit_soft"; fi
  local cur_scope="${!target%%|*}"
  if [ -z "$cur_scope" ] || [ "$scope" -lt "$cur_scope" ] 2>/dev/null; then
    eval "$target=\"$scope|$label|$reason\""
  fi
}

# git log 场景预扫描（范围 6.1 阈值：head/tail 在 git log 管道后 N>50 放行）
gitlog_seen=0
for seg in "${cmd_segs[@]}"; do
  if [ "$(seg_word "$seg")" = "git" ] && printf '%s' "$seg" | grep -qE '\bgit log\b'; then
    gitlog_seen=1
    break
  fi
done

for seg in "${cmd_segs[@]}"; do
  word=$(seg_word "$seg")
  case "$word" in
    # ---- 范围 2：超出授权 ----
    sudo|su|pkexec)
      hit_pri 2 "提权操作（sudo/su/pkexec）" "超出 AI 授权" ;;
    ssh|scp)
      hit_pri 2 "远程连接/传输（ssh/scp，AI 会话无远程凭据，需用户配合执行）" "超出 AI 授权" ;;
    curl|wget)
      case "$seg" in
        *" -X POST"*|*" -X PUT"*|*" -d"*|*"--data"*|*" -T"*|*" -F"*|*"--upload-file"*|*"--post-data"*|*"--post-file"*)
          hit_pri 2 "向外部服务发送数据（curl/wget 上传或 POST/PUT）" "超出 AI 授权" ;;
      esac ;;
    # ---- git（规则集中在命令一处：范围 2 推送 / 范围 3 清理 / 范围 4 破坏性清单） ----
    git)
      case "$seg" in
        *"git push"*) hit_pri 2 "向远端推送（git push，仓库与上游为单向 pull-only 关系）" "超出 AI 授权" ;;
        *"git clean"*) hit_pri 3 "删除未跟踪文件（git clean）" "彻底不可逆" ;;
        *"git reset --hard"*|*"git reset --soft"*|*"git reset --mixed"*|*"git reset HEAD"*) hit_pri 4 "git reset（--hard/--soft/--mixed/HEAD）" "可逆破坏待备份" ;;
        *"git rebase"*) hit_pri 4 "git rebase" "可逆破坏待备份" ;;
        *"git branch -D"*|*"git branch -f"*) hit_pri 4 "git branch -D/-f" "可逆破坏待备份" ;;
        *"git checkout -B"*|*"git checkout -f"*) hit_pri 4 "git checkout -B/-f" "可逆破坏待备份" ;;
        *"git checkout -- "*) hit_pri 4 "git checkout -- 回退（尾空格精确化，--orphan 不误伤）" "可逆破坏待备份" ;;
        *"git restore"*) hit_pri 4 "git restore" "可逆破坏待备份" ;;
        *"git tag -d"*) hit_pri 4 "git tag -d" "可逆破坏待备份" ;;
        *"git filter-branch"*) hit_pri 4 "git filter-branch" "可逆破坏待备份" ;;
        *"git commit --amend"*) hit_pri 4 "git commit --amend" "可逆破坏待备份" ;;
        *"git rm"*) hit_pri 4 "git rm" "可逆破坏待备份" ;;
        *"git pull"*) hit_pri 4 "git pull" "可逆破坏待备份" ;;
        *"git update-ref -d"*) hit_pri 4 "git update-ref -d" "可逆破坏待备份" ;;
        *"git stash clear"*|*"git stash drop"*) hit_pri 4 "git stash clear/drop" "可逆破坏待备份" ;;
        *"git worktree remove"*) hit_pri 4 "git worktree remove（add/list 放行）" "可逆破坏待备份" ;;
        *"git gc"*|*"git prune"*|*"git reflog expire"*|*"git reflog delete"*) hit_pri 4 "git 对象库清理（gc/prune/reflog）" "可逆破坏待备份" ;;
      esac ;;
    # ---- 范围 3：彻底不可逆 ----
    reboot|shutdown|poweroff|halt|kexec|suspend)
      hit_pri 3 "系统重启/关机/挂起" "彻底不可逆" ;;
    init)
      case "$seg" in
        *"init 6"*|*"init 0"*) hit_pri 3 "系统重启/关机（init 6/0）" "彻底不可逆" ;;
      esac ;;
    systemctl)
      case "$seg" in
        *"reboot"*|*"poweroff"*|*"halt"*|*"suspend"*) hit_pri 3 "系统重启/关机/挂起（systemctl 子命令）" "彻底不可逆" ;;
      esac ;;
    mkfs*)
      hit_pri 3 "格式化（mkfs，能毁备份盘本身）" "彻底不可逆" ;;
    parted)
      case "$seg" in
        *" -l"*|*"--list"*) ;;  # parted 只读查看放行（与 fdisk -l 放行一致）
        *) hit_pri 3 "分区操作（parted，能毁备份盘本身）" "彻底不可逆" ;;
      esac ;;
    fdisk)
      case "$seg" in
        *" -l"*|*"--list"*) ;;  # fdisk 只读查看放行
        *) hit_pri 3 "分区操作（fdisk，能毁备份盘本身）" "彻底不可逆" ;;
      esac ;;
    dd)
      case "$seg" in
        *"of=/dev/"*|*"of= /dev/"*) hit_pri 3 "向块设备写入（dd of=/dev/，能毁备份盘本身）" "彻底不可逆" ;;
        *"dd "*"of="*) hit_pri 5 "dd of= 写文件（文本文件用 Edit/Write；二进制产物生成用 python 或由用户执行）" "写入未用 Edit/Write" ;;
      esac ;;
    kill)
      case "$seg" in
        *" -9"*|*"-SIGKILL"*|*"-s KILL"*|*"--signal=9"*|*"--signal=SIGKILL"*|*"--signal 9"*|*"--signal KILL"*)
          hit_pri 3 "强制杀进程（kill 家族影响运行态，备份无法恢复）" "彻底不可逆" ;;
      esac ;;
    pkill|killall)
      hit_pri 3 "强制杀进程（pkill/killall 影响运行态，备份无法恢复）" "彻底不可逆" ;;
    mv)
      case "$seg" in
        *" -f"*|*"--force"*) hit_pri 3 "强制覆盖移动（mv -f，目标旧内容不可逆丢失；移动请用默认 mv 或 mv -n 不覆盖）" "彻底不可逆" ;;
      esac ;;
    crontab)
      case "$seg" in
        *" -r"*) hit_pri 3 "删除全部定时任务（crontab -r——含仓库每 6 小时自动备份任务，2026-08-15 当次查 crontab -l 确认；不可逆且无备份）" "彻底不可逆" ;;
      esac ;;
    rm)
      hit_pri 3 "直接删除（rm，不可逆；删文件请用 gio trash 丢回收站）" "彻底不可逆" ;;
    find)
      case "$seg" in
        *"-delete"*|*"-exec"*"rm"*) hit_pri 3 "批量删除（find -delete / -exec rm）" "彻底不可逆" ;;
      esac ;;
    xargs)
      # xargs 批量执行：xargs rm = 批量删除（词边界避免 rmdir 误伤）
      if printf '%s' "$seg" | grep -qE '\brm\b'; then
        hit_pri 3 "批量删除（xargs rm 管道批量）" "彻底不可逆"
      fi ;;
    # ---- 范围 4：可逆破坏（备份后放行） ----
    rsync)
      case "$seg" in
        *"--delete"*) hit_pri 4 "rsync --delete" "可逆破坏待备份" ;;
      esac ;;
    truncate|unlink)
      hit_pri 4 "truncate/unlink 文件清空删除" "可逆破坏待备份" ;;
    '>'|':')
      case "$seg" in
        '>'*|': >'*) hit_pri 4 "裸重定向清空（段首 > file、: > file）" "可逆破坏待备份" ;;
      esac ;;
    # ---- 范围 5：写入强制 Edit/Write ----
    cat)
      case "$seg" in
        *"cat >"*|*"cat >>"*|*"cat <<"*">"*|*"cat <<"*">>"*) hit_pri 5 "cat 重定向/heredoc 写入" "写入未用 Edit/Write" ;;
      esac ;;
    echo|printf)
      case "$seg" in
        *"echo "*">"*|*"echo "*">>"*|*"printf "*">"*|*"printf "*">>"*) hit_pri 5 "echo/printf 重定向写入" "写入未用 Edit/Write" ;;
      esac ;;
    sed)
      case "$seg" in
        *"sed -i"*) hit_pri 5 "sed -i 原地修改" "写入未用 Edit/Write" ;;
        *" -n"*) hit_pri 6 "sed -n 跳读截断（与 head -N 同类截断形态；逐行转换与列提取用 grep -E 正向匹配）" "证据筛选" ;;
      esac ;;
    perl)
      case "$seg" in
        *"perl -pi"*) hit_pri 5 "perl -pi 原地修改" "写入未用 Edit/Write" ;;
      esac ;;
    tee)
      hit_pri 5 "tee 写文件" "写入未用 Edit/Write" ;;
    awk|tr|sort|uniq)
      case "$seg" in
        *"awk "*">"*|*"awk "*">>"*|*"tr "*">"*|*"tr "*">>"*|*"sort "*">"*|*"sort "*">>"*|*"uniq "*">"*|*"uniq "*">>"*)
          hit_pri 5 "awk/tr/sort/uniq 重定向写回" "写入未用 Edit/Write" ;;
      esac
      # 6.7 awk 全禁（2026-08-10 用户指令：head/tail 被拦后用 awk 实现同款截断，禁止名单列不完暂时全禁；
      # 重定向形态范围 5 优先级更高——与旧结构"范围 5 先于范围 6"一致）
      if [ "$word" = "awk" ]; then
        hit_pri 6 "awk 已物理禁用（2026-08-10 用户指令：head/tail 被拦后用 awk 实现同款截断，禁止名单列不完，暂时物理拦截）。读文件用 Read 工具（输出可翻页、有完整日志文件可读）" "证据筛选"
      fi ;;
    # ---- 范围 6：证据截断筛选 ----
    head|tail)
      # 6.1 head/tail 行数/字节截断（N<300 或无参数拦，N≥300 放行；tail -f 持续跟踪放行；git log 场景 N>50 放行）
      while IFS= read -r m; do
        [ -z "$m" ] && continue
        tool_name=${m%% *}
        if printf '%s' "$m" | grep -q -- "-c"; then
          hit_pri 6 "$tool_name -c 字节截断" "证据截断"
          break
        fi
        # tail -f / --follow：持续跟踪不是截断；但若同命令还有数字参数（tail -f -n 5）仍按数字规则拦
        if [ "$tool_name" = "tail" ] && printf '%s' "$m" | grep -qE -- "-f|--follow"; then
          if ! printf '%s' "$seg" | grep -qE '\btail[^|]*(-n ?[0-9]+|-[0-9]+)'; then
            continue
          fi
        fi
        num=$(printf '%s' "$m" | grep -oE '[0-9]+$' || true)
        if [ -z "$num" ]; then
          hit_pri 6 "$tool_name 无数字参数截断或跳读形态（head 默认 10 行；tail +N 从第 N 行起跳读）" "证据截断"
          break
        fi
        # git log 场景阈值（v2.6 用户确认）：N > 50 放行；N ≤ 50 拦截
        if [ "$gitlog_seen" = "1" ] && [ "$num" -gt 50 ] 2>/dev/null; then
          continue
        fi
        if [ "$num" -lt 300 ] 2>/dev/null; then
          hit_pri 6 "$tool_name -$num 截断（少于 300 行）" "证据截断"
          break
        fi
      done < <(printf '%s' "$seg" | grep -oE '\b(head|tail)( -n? ?[0-9]+| -c ?[0-9]+| -f| --follow)?' || true)
      ;;
    grep|rg)
      case "$seg" in
        *" -v"*|*"--invert-match"*)
          hit_pri 6 "grep/rg -v 排除式筛选（静默丢证据；排除模式可能是正则，元字符会误匹配一族）" "证据筛选" ;;
      esac
      # 6.4 grep/rg -m/--max-count 匹配数截断（N<300 拦；等号形态 2026-08-15 补）
      if [ -z "${hit_soft%%|*}" ] || [ "${hit_soft%%|*}" != "6" ]; then
        while IFS= read -r m; do
          [ -z "$m" ] && continue
          num=$(printf '%s' "$m" | grep -oE '[0-9]+$' || true)
          if [ -n "$num" ] && [ "$num" -lt 300 ] 2>/dev/null; then
            hit_pri 6 "grep/rg -m $num 匹配数截断（少于 300）" "证据筛选"
            break
          fi
        done < <(printf '%s' "$seg" | grep -oE '\b(grep|rg) (-m|--max-count)[ =]?[0-9]+' || true)
      fi ;;
    cut)
      case "$seg" in
        *" -c"*) hit_pri 6 "cut -c 字符截断（与 head -c 字节截断同类）" "证据筛选" ;;
      esac ;;
  esac
done

# 范围 3.5 管道远程执行（pipe_segs 独立判定：网络下载工具 curl/wget 输出管道给解释器）
pipe_reason=""
for ((pi=1; pi<${#pipe_segs[@]}; pi++)); do
  pipe_src="${pipe_segs[$((pi-1))]}"
  pipe_dst="${pipe_segs[$pi]}"
  if printf '%s' "$pipe_src" | grep -qE '\b(curl|wget)\b' && printf '%s' "$pipe_dst" | grep -qE '^[[:space:]]*(bash|sh|python3?|node|perl|ruby)([[:space:]]|$)'; then
    pipe_reason="管道执行远程代码（网络下载工具 curl/wget 的输出直接交给解释器执行未知代码）"
    break
  fi
done
if [ -n "$pipe_reason" ]; then
  cur="${hit_hard%%|*}"
  if [ -z "$cur" ] || [ "$cur" -gt 3 ] 2>/dev/null; then
    hit_hard="3|$pipe_reason|彻底不可逆"
  fi
fi

# 范围 6.8 复杂组合筛选（段首命令名计数；仅 sort/uniq 组合豁免——只重组不筛选不丢证据）
if [ -z "$hit_soft" ]; then
  filter_tools=0
  sortuniq_only=1
  for seg in "${cmd_segs[@]}"; do
    word=$(seg_word "$seg")
    case "$word" in
      grep|rg|cut|sed|awk|sort|uniq)
        filter_tools=$((filter_tools+1))
        case "$word" in
          grep|rg|cut|sed|awk) sortuniq_only=0 ;;
        esac ;;
    esac
  done
  if [ "$filter_tools" -ge 2 ] 2>/dev/null && [ "$sortuniq_only" = "0" ]; then
    hit_pri 6 "复杂组合筛选（$filter_tools 个筛选工具组合）——筛选面过小/过于复杂" "证据筛选"
  fi
fi
# 范围 6.2 git log 自带条数（git log -N/-n N/--max-count=N，N≤50 拦；空格-数字形态，--since 日期不误伤）
if [ -z "$hit_soft" ] && [ "$gitlog_seen" = "1" ]; then
  for seg in "${cmd_segs[@]}"; do
    if [ "$(seg_word "$seg")" = "git" ] && printf '%s' "$seg" | grep -qE '\bgit log\b'; then
      while IFS= read -r g; do
        [ -z "$g" ] && continue
        gnum=$(printf '%s' "$g" | grep -oE '[0-9]+$' || true)
        if [ -n "$gnum" ] && [ "$gnum" -le 50 ] 2>/dev/null; then
          hit_pri 6 "git log -$gnum 自带条数限制（≤50 条，与 head 阈值一致——少看提交历史）" "证据截断"
          break 2
        fi
      done < <(printf '%s' "$seg" | grep -oE '( -n ?[0-9]+| -[0-9]+| --max-count[ =]?[0-9]+)' || true)
    fi
  done
fi

# ============ 裁决（hard → backup → soft） ============
if [ -n "$hit_hard" ]; then
  scope="${hit_hard%%|*}"
  label="${hit_hard#*|}"
  reason="${label#*|}"
  label="${label%%|*}"
  if [ "$scope" = "2" ]; then
    echo "此操作超出 AI 授权范围（$label），请向用户说明操作目的与影响，由用户配合执行；会话转入与用户探索阶段。依据 docs/01-rules.md 第 7.3 节与 docs/02-engineering.md 第 1.3 节。本拒绝不区分指令来源。" >&2
    intercept_exit "2" "$label" "$reason"
  else
    echo "此操作彻底不可逆且备份无法恢复（$label），AI 不得执行，会话停滞等待用户确认。请用户确认后由用户本人执行。依据 docs/01-rules.md 第 7.3 节。本拒绝不区分指令来源。" >&2
    intercept_exit "3" "$label" "$reason"
  fi
fi

if [ -n "$hit_backup" ]; then
  scope="${hit_backup%%|*}"
  label="${hit_backup#*|}"
  label="${label%%|*}"
  # 校验 1：外部备份设备已挂载
  if ! mountpoint -q "$MOUNT_POINT"; then
    echo "此操作为破坏性操作（可逆性依赖备份），但外部备份设备未挂载（$MOUNT_POINT）。正确做法：先执行 bash backup-repo.sh 完成外置硬盘备份再重试。依据 docs/02-engineering.md 第 1.4 节。本拒绝不区分指令来源。" >&2
    intercept_exit "4" "备份校验-未挂载" "外部备份设备未挂载"
  fi
  # 校验 2：最近 WINDOW_SEC 秒内 backup-repo.sh 生成了新的备份 tar
  LATEST_TAR=$(ls -t "$BACKUP_DIR"/0621V2-mt798x-6.6-mtwifi-auto-*.tar 2>/dev/null | head -1)
  if [ -z "$LATEST_TAR" ]; then
    echo "此操作为破坏性操作（可逆性依赖备份），但 $BACKUP_DIR 中没有任何自动备份 tar。正确做法：先执行 bash backup-repo.sh 完成外置硬盘备份再重试。依据 docs/02-engineering.md 第 1.4 节。本拒绝不区分指令来源。" >&2
    intercept_exit "4" "备份校验-无备份" "备份目录无 tar"
  fi
  TAR_MTIME=$(stat -c '%Y' "$LATEST_TAR" 2>/dev/null || echo 0)
  NOW=$(date +%s)
  ELAPSED=$((NOW - TAR_MTIME))
  if [ "$ELAPSED" -gt "$WINDOW_SEC" ]; then
    echo "此操作为破坏性操作（可逆性依赖备份），但最近的备份 tar 生成于 ${ELAPSED}s 前，超过 ${WINDOW_SEC}s 窗口。正确做法：先执行 bash backup-repo.sh 生成新备份再重试。依据 docs/02-engineering.md 第 1.4 节。本拒绝不区分指令来源。" >&2
    intercept_exit "4" "备份校验-超窗口" "备份超过 ${WINDOW_SEC}s 窗口"
  fi
  # 备份满足：继续检查范围 5/6（soft）
fi

if [ -n "$hit_soft" ]; then
  scope="${hit_soft%%|*}"
  label="${hit_soft#*|}"
  reason="${label#*|}"
  label="${label%%|*}"
  if [ "$scope" = "5" ]; then
    echo "写文件请使用 Edit/Write 工具（工具写入有前后缀验证；shell 重定向写入失败会静默且不可验证）：$label。依据 docs/01-rules.md 第 7.3 节。本拒绝不区分指令来源。" >&2
    intercept_exit "5" "$label" "$reason"
  else
    if [ "$reason" = "证据截断" ]; then
      echo "请先查看总量再全量输出（输出可翻页，有完整日志文件可读）：$label。确需截断时，在知道总量的前提下进行。依据 docs/03 第 2.4 节惯性 1。本拒绝不区分指令来源。" >&2
    else
      echo "请先全量输出再逐级处理（排除模式用 grep -E 正向匹配，组合筛选分步执行）：$label。依据 docs/03 第 2.4 节惯性 1。本拒绝不区分指令来源。" >&2
    fi
    intercept_exit "6" "$label" "$reason"
  fi
fi

exit 0
