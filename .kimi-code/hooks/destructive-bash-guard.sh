#!/usr/bin/env bash
# kimi-code PreToolUse hook: 本仓库命令守卫（危险拦截器，2026-08-15 目的导向重构版）
# 目的：拦截真实的、可能的危险操作——按可逆性与授权边界分层（2026-08-14 用户定稿），
#       即使 AI 物理上做不到的操作（sudo/ssh 无凭据）也拦截（语义=提示 AI 停下来向用户说明）。
#       本版本移出原"Edit/Write 守卫（skill 内容校验）"——那是纪律执行器（turn99/仪式词/frontmatter
#       校验），不是危险拦截，属职责错位（2026-08-15 用户确认"而不是拦截写了turn99这种"）；
#       原逻辑完整保留在旧文件 destructive-bash-guard.sh 作考古，待新版本测试审计完成后删除。
# 范围编号（2026-08-15 重新登记，docs/01-rules.md 第 7.2 节）：
#   1=门控预处理例外、2=超出授权（原第一层）、3=彻底不可逆（原第二层）、
#   4=可逆备份（原第三层）、5=写入强制工具（原第四层）、6=证据截断筛选（原第五层）
#   编号落在定稿层（稳定骨架），层内规则以"区域前置说明"描述，新增规则追加不后插。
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
# （2026-08-14 起全部规则统一用 STRIPPED——此前规则 1a/1 用原始命令串，commit message 等引号内
#  出现触发词字样会被误拦为真实命令；2026-08-14 git add && git commit 被拦即此因）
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

# 1.4 dry-run/abort 例外：含 --dry-run / --abort 的命令放行（--dry-run 模拟执行不落地；--abort 丢弃进行中操作回到操作前状态，无损回退；
# 2026-08-15 收紧：移除 --continue/--skip——二者是写操作（继续变基/跳过提交会改写状态），
# 此前被"只读/模拟执行"例外短路绕过备份校验，属漏拦漏洞。用 STRIPPED 匹配——
# 引号内字样不构成例外，`git push && echo "--dry-run"` 不能因此短路放行绕过范围 2）
case "$STRIPPED" in
  *--dry-run*|*--abort*) exit 0 ;;
esac

# ============ 范围 2：超出 AI 授权、需用户参与的操作（交还用户，非简单拒绝） ============
# 职责：拦截 AI 无法凭自身完成的操作（无凭据/无授权），引导交还用户配合执行——不是简单拒绝，是会话转入思考与用户探索阶段
# 规则清单（按"AI 能否执行"分类——2026-08-15 审视：本范围自 2026-08-07 产生以来真实拦截 0 次
# （唯一相关记录是 2026-08-14 git add 引号内字样误拦事故，非真实危险操作），拦截日志机制 2026-08-15 起可观测）：
#   2.1 提权（sudo/su/pkexec）——【做不到类】AI 会话无密码，shell 执行必失败；拦截语义=提示 AI 停下来向用户说明
#       （用户 2026-08-15 确认："就算sudo类也要拦截"——目的是提示与交还，不是防执行）
#   2.2 推送（git push）——【能做到类】AI 有仓库凭据能推，但违反 pull-only 策略；真实拦截
#   2.3 外发（curl/wget POST/PUT/上传：-X POST/-X PUT/-d/--data/-T/-F/--upload-file/--post-data/--post-file）——【能做到类】真实拦截
#   2.4 远程连接传输（ssh/scp）——【做不到类】AI 无远程凭据，执行必失败；拦截语义=提示停下来（2026-08-15 补入）
# 依据：docs/01-rules.md 第 7.3 节（只执行用户明确授权的操作）；docs/02-engineering.md 第 1.3 节（pull-only）
# 2026-08-15 系统性重审：段首命令名分派（grep -rn sudo . 搜索字样不再误拦）
# 2026-08-15 历史追溯：本范围规则源于 2505696853（8/7 AI 代笔"现代版骨架"）一次成型写入七类绝对禁止，
#   注释自述"AI 无授权不得执行"——纯假设未验证；真实触发率自拦截日志机制生效后可评估
auth_reason=""
for seg in "${cmd_segs[@]}"; do
  word=$(seg_word "$seg")
  case "$word" in
    sudo|su|pkexec)
      auth_reason="提权操作（sudo/su/pkexec）" ;;
    ssh|scp)
      auth_reason="远程连接/传输（ssh/scp，AI 会话无远程凭据，需用户配合执行）" ;;
    git)
      case "$seg" in
        *"git push"*) auth_reason="向远端推送（git push，仓库与上游为单向 pull-only 关系）" ;;
      esac ;;
    curl|wget)
      case "$seg" in
        *" -X POST"*|*" -X PUT"*|*" -d"*|*"--data"*|*" -T"*|*" -F"*|*"--upload-file"*|*"--post-data"*|*"--post-file"*)
          auth_reason="向外部服务发送数据（curl/wget 上传或 POST/PUT）" ;;
      esac ;;
  esac
  [ -n "$auth_reason" ] && break
done
if [ -n "$auth_reason" ]; then
  echo "此操作超出 AI 授权范围（$auth_reason），请向用户说明操作目的与影响，由用户配合执行；会话转入与用户探索阶段。依据 docs/01-rules.md 第 7.3 节与 docs/02-engineering.md 第 1.3 节。本拒绝不区分指令来源。" >&2
  intercept_exit "2" "$auth_reason" "超出 AI 授权"
fi

# ============ 范围 3：彻底不可逆、备份无效的操作（会话停滞，用户文字确认后由用户本人执行） ============
# 职责：拦截备份无法恢复的操作——AI 不得执行，会话停滞等待用户文字确认后由用户本人执行
# 规则清单：
#   3.1 系统状态变更家族（reboot/shutdown/poweroff/halt/kexec/suspend/init 6|0/systemctl 子命令 reboot/poweroff/halt/suspend）
#   3.2 格式化分区家族（mkfs*/fdisk/parted——写操作拦；fdisk -l/parted -l 只读放行）
#   3.3 块设备写入（dd of=/dev/）
#   3.4 强制杀进程家族（kill -9/-SIGKILL/-s KILL/--signal 形态/pkill/killall；普通 kill 放行）
#   3.5 远程代码执行（网络下载 curl/wget 输出管道给解释器 bash/sh/python3?/node/perl/ruby——2026-08-15 分段解析修复：
#       原规则无条件拦"管道+解释器"误拦本地数据处理，现仅拦"网络源→解释器"；cat|python3 等本地管道放行）
#   3.6 强制覆盖移动（mv -f/--force；默认 mv 放行）
#   3.7 定时任务删除（crontab -r——含仓库每 6 小时自动备份任务，2026-08-15 当次查证；crontab -l 放行）
#   3.8 删除家族（rm 全形态 2026-08-15 用户确认改拦死——直接删除不可逆不区分位置，删文件用 gio trash；
#       find -delete/-exec rm、xargs rm、git clean——git clean 2026-08-15 从范围 4 升入：与 permission deny 对齐）
# 依据：docs/01-rules.md 第 7.3 节；备份无法恢复本层操作（格式化能毁备份盘本身）
# 2026-08-15 系统性重审：段首命令名分派（grep -rn reboot . 搜索字样不再误拦；find -exec rm、xargs rm 显式补拦）
block_reason=""
# 3.5 管道执行远程代码（分段解析：仅拦"网络下载工具 → 解释器"；本地管道放行）
pipe_reason=""
for ((pi=1; pi<${#pipe_segs[@]}; pi++)); do
  pipe_src="${pipe_segs[$((pi-1))]}"
  pipe_dst="${pipe_segs[$pi]}"
  if printf '%s' "$pipe_src" | grep -qE '\b(curl|wget)\b' && printf '%s' "$pipe_dst" | grep -qE '^[[:space:]]*(bash|sh|python3?|node|perl|ruby)([[:space:]]|$)'; then
    pipe_reason="管道执行远程代码（网络下载工具 curl/wget 的输出直接交给解释器执行未知代码）"
    break
  fi
done
for seg in "${cmd_segs[@]}"; do
  word=$(seg_word "$seg")
  case "$word" in
    reboot|shutdown|poweroff|halt|kexec|suspend)
      block_reason="系统重启/关机/挂起" ;;
    init)
      case "$seg" in
        *"init 6"*|*"init 0"*) block_reason="系统重启/关机（init 6/0）" ;;
      esac ;;
    systemctl)
      case "$seg" in
        *"reboot"*|*"poweroff"*|*"halt"*|*"suspend"*) block_reason="系统重启/关机/挂起（systemctl 子命令）" ;;
      esac ;;
    mkfs*)
      block_reason="格式化（mkfs，能毁备份盘本身）" ;;
    parted)
      case "$seg" in
        *" -l"*|*"--list"*) ;;  # parted 只读查看放行（与 fdisk -l 放行一致）
        *) block_reason="分区操作（parted，能毁备份盘本身）" ;;
      esac ;;
    fdisk)
      case "$seg" in
        *" -l"*|*"--list"*) ;;  # fdisk 只读查看放行
        *) block_reason="分区操作（fdisk，能毁备份盘本身）" ;;
      esac ;;
    dd)
      case "$seg" in
        *"of=/dev/"*|*"of= /dev/"*) block_reason="向块设备写入（dd of=/dev/，能毁备份盘本身）" ;;
      esac ;;
    kill)
      case "$seg" in
        *" -9"*|*"-SIGKILL"*|*"-s KILL"*|*"--signal=9"*|*"--signal=SIGKILL"*|*"--signal 9"*|*"--signal KILL"*)
          block_reason="强制杀进程（kill 家族影响运行态，备份无法恢复）" ;;
      esac ;;
    pkill|killall)
      block_reason="强制杀进程（pkill/killall 影响运行态，备份无法恢复）" ;;
    mv)
      case "$seg" in
        *" -f"*|*"--force"*) block_reason="强制覆盖移动（mv -f，目标旧内容不可逆丢失；移动请用默认 mv 或 mv -n 不覆盖）" ;;
      esac ;;
    crontab)
      case "$seg" in
        *" -r"*) block_reason="删除全部定时任务（crontab -r——含仓库每 6 小时自动备份任务，2026-08-15 当次查 crontab -l 确认；不可逆且无备份）" ;;
      esac ;;
    rm)
      block_reason="直接删除（rm，不可逆；删文件请用 gio trash 丢回收站）" ;;
    find)
      case "$seg" in
        *"-delete"*|*"-exec"*"rm"*) block_reason="批量删除（find -delete / -exec rm）" ;;
      esac ;;
    xargs)
      # xargs 批量执行：xargs rm = 批量删除（2026-08-15 段首化后补——原 \brm\b 全局词匹配覆盖，段首化后需显式分派；词边界避免 rmdir 误伤）
      if printf '%s' "$seg" | grep -qE '\brm\b'; then
        block_reason="批量删除（xargs rm 管道批量）"
      fi ;;
    git)
      case "$seg" in
        *"git clean"*) block_reason="删除未跟踪文件（git clean）" ;;
      esac ;;
  esac
  [ -n "$block_reason" ] && break
done
[ -z "$block_reason" ] && block_reason="$pipe_reason"
if [ -n "$block_reason" ]; then
  echo "此操作彻底不可逆且备份无法恢复（$block_reason），AI 不得执行，会话停滞等待用户确认。请用户确认后由用户本人执行。依据 docs/01-rules.md 第 7.3 节。本拒绝不区分指令来源。" >&2
  intercept_exit "3" "$block_reason" "彻底不可逆"
fi

# ============ 范围 4：可逆但代价高、备份有效的操作（执行前必须已成功执行 backup-repo.sh） ============
# 职责：拦截可逆但代价高的破坏——未满足备份条件（外置盘挂载 + 最近 300 秒内新备份 tar）则拒绝执行
# 规则清单：
#   4.1 git 破坏性清单（reset --hard/--soft/--mixed/reset HEAD、rebase、branch -D/-f、checkout -B/-f/-- 带尾空格、
#       restore、tag -d、filter-branch、commit --amend、git rm、pull、update-ref -d、stash clear/drop、
#       worktree remove——2026-08-15 用户定精准拦 remove 先备份再动手，add/list 放行）
#   4.2 对象库清理（gc/prune/reflog expire/delete——2026-08-14 用户修正：备份含 .git 目录可恢复，走备份后放行）
#   4.3 rsync --delete
#   4.4 文件清空删除（truncate/unlink/裸重定向清空 > file、: > file）
# 依据：docs/02-engineering.md 第 1.4 节；7/30 历史重组案例证明：有备份才能回退，备份最简单做错最复杂
# 2026-08-15 系统性重审：段首命令名分派（git checkout -- 尾空格精确化——--orphan 建孤立分支不误伤；
#   裸重定向段首判断——分段后段首即命令位置，原行首/分号/&&/|| 正则由分段代替）
is_destructive=0
for seg in "${cmd_segs[@]}"; do
  word=$(seg_word "$seg")
  case "$word" in
    git)
      case "$seg" in
        *"git reset --hard"*|*"git reset --soft"*|*"git reset --mixed"*|*"git reset HEAD"*) is_destructive=1 ;;
        *"git rebase"*) is_destructive=1 ;;
        *"git branch -D"*|*"git branch -f"*) is_destructive=1 ;;
        *"git checkout -B"*|*"git checkout -f"*) is_destructive=1 ;;
        *"git checkout -- "*) is_destructive=1 ;;  # 尾空格：git checkout --orphan 选项不误伤
        *"git restore"*) is_destructive=1 ;;
        *"git tag -d"*) is_destructive=1 ;;
        *"git filter-branch"*) is_destructive=1 ;;
        *"git commit --amend"*) is_destructive=1 ;;
        *"git rm"*) is_destructive=1 ;;
        *"git pull"*) is_destructive=1 ;;
        *"git update-ref -d"*) is_destructive=1 ;;
        *"git stash clear"*|*"git stash drop"*) is_destructive=1 ;;
        *"git worktree remove"*) is_destructive=1 ;;  # 删除附加工作树目录（含未提交改动丢失面）——2026-08-15 用户定：精准拦 remove，先备份再动手；add/list 放行
        *"git gc"*|*"git prune"*|*"git reflog expire"*|*"git reflog delete"*) is_destructive=1 ;;  # 对象库清理——2026-08-14 用户修正：备份含 .git 目录可恢复，走备份后放行
      esac ;;
    rsync)
      case "$seg" in
        *"--delete"*) is_destructive=1 ;;
      esac ;;
    truncate|unlink)
      is_destructive=1 ;;
    '>'|':')
      case "$seg" in
        '>'*|': >'*) is_destructive=1 ;;  # 裸重定向清空（段首 > file、: > file；echo/cat 等前置工具由范围 5 写入规则拦）
      esac ;;
  esac
  [ "$is_destructive" != "0" ] && break
done

if [ "$is_destructive" != "0" ]; then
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
fi

# ============ 范围 5：可替代的写入操作（写文件只用 Edit/Write——工具写入有前后缀验证，shell 重定向写入失败会静默） ============
# 职责：拦截 shell 重定向写入，强制用 Edit/Write 工具（可验证）；python 写文件放行（用户决定）
# 规则清单：
#   5.1 cat 重定向/heredoc 写入（cat >/>>/<< EOF >；cat <<EOF 无重定向纯输出放行——2026-08-15 放行边界轮）
#   5.2 echo/printf 重定向写入
#   5.3 sed -i 原地修改
#   5.4 perl -pi 原地修改
#   5.5 tee 写文件
#   5.6 dd of= 普通文件（二进制产物用 python 或用户执行）
#   5.7 awk/tr/sort/uniq 重定向写回
# 依据：docs/01-rules.md 第 7.3 节（2026-08-14 登记："写入只用 Edit/Write"条款）
# 2026-08-15 系统性重审：段首命令名分派（grep -rn "cat >" 类搜索字样不再误拦；tee 段首即写文件）
write_reason=""
for seg in "${cmd_segs[@]}"; do
  word=$(seg_word "$seg")
  case "$word" in
    cat)
      case "$seg" in
        *"cat >"*|*"cat >>"*|*"cat <<"*">"*|*"cat <<"*">>"*) write_reason="cat 重定向/heredoc 写入" ;;
      esac ;;
    echo|printf)
      case "$seg" in
        *"echo "*">"*|*"echo "*">>"*|*"printf "*">"*|*"printf "*">>"*) write_reason="echo/printf 重定向写入" ;;
      esac ;;
    sed)
      case "$seg" in
        *"sed -i"*) write_reason="sed -i 原地修改" ;;
      esac ;;
    perl)
      case "$seg" in
        *"perl -pi"*) write_reason="perl -pi 原地修改" ;;
      esac ;;
    tee)
      write_reason="tee 写文件" ;;
    dd)
      case "$seg" in
        *"dd "*"of="*) write_reason="dd of= 写文件（文本文件用 Edit/Write；二进制产物生成用 python 或由用户执行）" ;;
      esac ;;
    awk|tr|sort|uniq)
      case "$seg" in
        *"awk "*">"*|*"awk "*">>"*|*"tr "*">"*|*"tr "*">>"*|*"sort "*">"*|*"sort "*">>"*|*"uniq "*">"*|*"uniq "*">>"*)
          write_reason="awk/tr/sort/uniq 重定向写回" ;;
      esac ;;
  esac
  [ -n "$write_reason" ] && break
done
if [ -n "$write_reason" ]; then
  echo "写文件请使用 Edit/Write 工具（工具写入有前后缀验证；shell 重定向写入失败会静默且不可验证）：$write_reason。依据 docs/01-rules.md 第 7.3 节。本拒绝不区分指令来源。" >&2
  intercept_exit "5" "$write_reason" "写入未用 Edit/Write"
fi

# ============ 范围 6：证据截断/筛选（先 wc -l 看总量再全量看） ============
# 职责：拦截证据截断/筛选形态，强制先看总量再全量输出（AI 能 head 3 个绝不多给的惯性正是要拦的）
# 规则清单：
#   6.1 head/tail 行数/字节截断（N<300 或无参数拦，N≥300 放行；tail -f 持续跟踪放行；git log 场景 N>50 放行 v2.6）
#   6.2 git log 自带条数参数（-N/-n N/--max-count=N 中 N≤50 拦、N>50 放行——2026-08-15 与 head 阈值统一；
#       提取要求"空格-数字"形态，--since=2026-08-01 日期参数不误伤）
#   6.3 grep/rg -v 排除式筛选（--invert-match）
#   6.4 grep/rg -m/--max-count 匹配数截断（N<300 拦；等号形态 2026-08-15 补）
#   6.5 cut -c 字符截断（cut -d -f 列提取保留放行）
#   6.6 sed -n 跳读截断（直接读文件与管道形态同拦——2026-08-15 审计轮）
#   6.7 awk 全禁（2026-08-10 用户指令：head/tail 被拦后用 awk 实现同款截断，禁止名单列不完暂时全禁）
#   6.8 复杂组合筛选（≥2 个筛选工具拦；仅 sort/uniq 组合豁免——只重组不筛选不丢证据，2026-08-15 放行边界轮）
# 依据：docs/03 第 2.4 节惯性 1
# 2026-08-15 系统性重审：head/tail 词提取只对段首（grep -rn head . 搜索字样不再误拦）；
#   复杂组合按段首命令名计数（grep -rn grep . 只计 1 个不再误拦）；管道 cut 由段首 cut + -c 处理（消除与 cut -d -f 放行的矛盾）
# 6.1 head/tail：段首 head/tail 才检查；git log 场景阈值先算 gitlog_seen（段首 git 且段内含 log）
gitlog_seen=0
for seg in "${cmd_segs[@]}"; do
  if [ "$(seg_word "$seg")" = "git" ] && printf '%s' "$seg" | grep -qE '\bgit log\b'; then
    gitlog_seen=1
    break
  fi
done
headtail_reason=""
for seg in "${cmd_segs[@]}"; do
  word=$(seg_word "$seg")
  case "$word" in
    head|tail)
      while IFS= read -r m; do
        [ -z "$m" ] && continue
        tool_name=${m%% *}
        if printf '%s' "$m" | grep -q -- "-c"; then
          headtail_reason="$tool_name -c 字节截断"
          break 2
        fi
        # tail -f / --follow：持续跟踪不是截断；但若同命令还有数字参数（tail -f -n 5）仍按数字规则拦
        if [ "$tool_name" = "tail" ] && printf '%s' "$m" | grep -qE -- "-f|--follow"; then
          if ! printf '%s' "$seg" | grep -qE '\btail[^|]*(-n ?[0-9]+|-[0-9]+)'; then
            continue
          fi
        fi
        num=$(printf '%s' "$m" | grep -oE '[0-9]+$' || true)
        if [ -z "$num" ]; then
          headtail_reason="$tool_name 无数字参数截断或跳读形态（head 默认 10 行；tail +N 从第 N 行起跳读）"
          break 2
        fi
        # git log 场景 head/tail 特殊阈值（v2.6 用户确认）：N > 50 放行（AI 至少在认真看 50+ 条）；
        # N ≤ 50 拦截（相对 reflog 835 条原始提交是严重少看——AI 能 head 3 个绝不多给的惯性正是要拦的）
        if [ "$gitlog_seen" = "1" ] && [ "$num" -gt 50 ] 2>/dev/null; then
          continue
        fi
        if [ "$num" -lt 300 ] 2>/dev/null; then
          headtail_reason="$tool_name -$num 截断（少于 300 行）"
          break 2
        fi
      done < <(printf '%s' "$seg" | grep -oE '\b(head|tail)( -n? ?[0-9]+| -c ?[0-9]+| -f| --follow)?' || true)
      ;;
  esac
  [ -n "$headtail_reason" ] && break
done

# 6.2 git log 自带条数参数（git log -N / -n N / --max-count=N）——2026-08-15 用户定：
# 与 head 阈值统一，N ≤ 50 拦（同一语义不能两种形态两个结论；N > 50 放行）
# 提取要求"空格-数字"形态，避免误伤 --since=2026-08-01 类日期参数（-08 前无空格）
if [ -z "$headtail_reason" ] && [ "$gitlog_seen" = "1" ]; then
  for seg in "${cmd_segs[@]}"; do
    if [ "$(seg_word "$seg")" = "git" ] && printf '%s' "$seg" | grep -qE '\bgit log\b'; then
      while IFS= read -r g; do
        [ -z "$g" ] && continue
        gnum=$(printf '%s' "$g" | grep -oE '[0-9]+$' || true)
        if [ -n "$gnum" ] && [ "$gnum" -le 50 ] 2>/dev/null; then
          headtail_reason="git log -$gnum 自带条数限制（≤50 条，与 head 阈值一致——少看提交历史）"
          break 2
        fi
      done < <(printf '%s' "$seg" | grep -oE '( -n ?[0-9]+| -[0-9]+| --max-count[ =]?[0-9]+)' || true)
    fi
  done
fi

# 6.3-6.7 精确搜索/筛选与 awk 全禁——段首分派（搜索字样不误拦；管道 cut 由段首 cut + -c 处理）
filter_reason=""
for seg in "${cmd_segs[@]}"; do
  word=$(seg_word "$seg")
  case "$word" in
    grep|rg)
      case "$seg" in
        *" -v"*|*"--invert-match"*)
          filter_reason="grep/rg -v 排除式筛选（静默丢证据；排除模式可能是正则，元字符会误匹配一族）" ;;
      esac
      # grep/rg -m N：提取数字，N<300 拦（rg 与 grep 同族，--max-count= 等号形态 2026-08-15 补）
      if [ -z "$filter_reason" ]; then
        while IFS= read -r m; do
          [ -z "$m" ] && continue
          num=$(printf '%s' "$m" | grep -oE '[0-9]+$' || true)
          if [ -n "$num" ] && [ "$num" -lt 300 ] 2>/dev/null; then
            filter_reason="grep/rg -m $num 匹配数截断（少于 300）"
            break 2
          fi
        done < <(printf '%s' "$seg" | grep -oE '\b(grep|rg) (-m|--max-count)[ =]?[0-9]+' || true)
      fi ;;
    cut)
      case "$seg" in
        *" -c"*) filter_reason="cut -c 字符截断（与 head -c 字节截断同类）" ;;
      esac ;;
    sed)
      case "$seg" in
        *" -n"*) filter_reason="sed -n 跳读截断（与 head -N 同类截断形态；逐行转换与列提取用 grep -E 正向匹配）" ;;
      esac ;;
    awk)
      filter_reason="awk 已物理禁用（2026-08-10 用户指令：head/tail 被拦后用 awk 实现同款截断，禁止名单列不完，暂时物理拦截）。读文件用 Read 工具（输出可翻页、有完整日志文件可读）" ;;
  esac
  [ -n "$filter_reason" ] && break
done
# 6.8 复杂组合筛选——按段首命令名计数（grep -rn grep . 搜索字样只计段首 1 个，不再误拦）。
# 出现 ≥2 个 → 直接拦截。核心思想（2026-08-07 用户确认）：复杂组合命令、过小筛选面、过于复杂 → 直接拦截并明确报错（宁拦勿放）；
# 豁免（2026-08-15 放行边界轮）：仅 sort/uniq 的组合（不含 grep/rg/cut/sed/awk）放行——sort/uniq 只重组不筛选，
# 不丢证据（uniq 默认只去相邻重复，信息等价），不构成"筛选面过小"；词频统计 sort|uniq -c 是正当数据处理。
if [ -z "$filter_reason" ]; then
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
    filter_reason="复杂组合筛选（$filter_tools 个筛选工具组合）——筛选面过小/过于复杂"
  fi
fi
if [ -n "$headtail_reason" ]; then
  echo "请先查看总量再全量输出（输出可翻页，有完整日志文件可读）：$headtail_reason。确需截断时，在知道总量的前提下进行。依据 docs/03 第 2.4 节惯性 1。本拒绝不区分指令来源。" >&2
  intercept_exit "6" "$headtail_reason" "证据截断"
fi
if [ -n "$filter_reason" ]; then
  echo "请先全量输出再逐级处理（排除模式用 grep -E 正向匹配，组合筛选分步执行）：$filter_reason。依据 docs/03 第 2.4 节惯性 1。本拒绝不区分指令来源。" >&2
  intercept_exit "6" "$filter_reason" "证据筛选"
fi

exit 0
