#!/usr/bin/env bash
# kimi-code PreToolUse hook: 本仓库命令守卫（五层拦截 Bash + skill 文件校验 Edit/Write，2026-08-14 五层架构版，2026-08-15 审计轮修订+放行边界轮）
# 职责二合一（2026-08-15 用户授权合并）：原 skill-edit-guard.sh 的 Edit/Write 校验并入本脚本，
#   skill-edit-guard.sh 成为历史文件（合并后的测试见 test-hooks.sh，旧文件由用户删除）
# 协议：
#   stdin = JSON（snake_case）：cwd / tool_name / tool_input
#   退出码：0 放行 / 2 阻止（stderr 作为 reason 全文写回上下文给 AI——官方文档确认，返回文本是规则与 AI 的唯一通信通道）
# 分层依据（2026-08-14 用户定稿）：按可逆性与授权边界分层，不按命令类型分层。
#   第一层 超出 AI 授权、需用户参与的操作——引导会话转入"思考与用户探索阶段"：
#     sudo/su/pkexec 提权、git push（pull-only 策略）、curl/wget 外发（POST/上传：-d/--data/-X POST/-T/-F/--upload-file/--post-data/--post-file）
#     处理：拦截并返回"向用户说明、由用户配合执行"——不是简单拒绝，是交还用户
#   第二层 彻底不可逆、备份无效的操作——会话停滞，直到用户文字确认由用户本人执行：
#     系统重启/关机/挂起（reboot/shutdown/poweroff/halt/kexec/suspend/init 6/0）、
#     格式化/分区/块设备写入（mkfs.*/fdisk 写操作/parted/dd 到 /dev/——能毁备份盘本身；fdisk -l 与 parted -l 只读放行）、
#     强制杀进程（kill -9/-SIGKILL/-s KILL/--signal=9|SIGKILL/pkill/killall）、
#     管道执行远程代码（|bash/|sh/|python——下载内容直接交给解释器）、
#     强制覆盖移动（mv -f/--force——目标旧内容不可逆丢失，2026-08-15 与 permission deny 双层）、
#     删除全部定时任务（crontab -r——含仓库每 6 小时自动备份任务，2026-08-15 当次查证）、
#     批量删除与直接删除（rm 全形态 2026-08-15 用户确认改拦死——直接删除不可逆、不区分位置；find -delete/-exec rm、
#       xargs rm 管道批量、git clean——2026-08-14 用户定稿：即使备份可恢复也彻底拦死，误操作成本最高防手滑；
#       git clean 2026-08-15 从第三层升入本层：与 permission deny 对齐，AI 删文件走 gio trash）
#     处理：彻底拦死，AI 不得执行，会话停滞等待用户文字确认
#   第三层 可逆但代价高、备份有效的操作——必须备份后放行（docs/02-engineering.md 第 1.4 节）：
#     git：reset --hard/--soft/--mixed/reset HEAD、rebase、branch -D/-f、checkout -B/-f/--、
#          restore、tag -d、filter-branch、commit --amend、rm、pull、update-ref -d、
#          stash clear/drop、worktree remove（2026-08-15 用户定：精准拦 remove，先备份再动手）、
#          gc/prune/reflog 对象库清理（2026-08-14 用户修正：备份含 .git 目录可恢复）、
#          rsync --delete、truncate、unlink；裸重定向清空（含 `: > file` 空命令形态，2026-08-15 补）
#   第四层 可替代的写入操作——强制用 Edit/Write（工具写入有前后缀验证，shell 重定向写入失败会静默）：
#     cat>/cat>>/heredoc 写入（含重定向的 heredoc；`cat <<EOF` 无重定向纯输出放行——2026-08-15 放行边界轮）、
#     echo/printf 重定向、sed -i、perl -pi、tee、dd of= 普通文件、
#     awk/tr/sort/uniq 重定向；python 写文件放行（2026-08-14 用户决定：数据处理刚需、命令可见、产物可恢复）
#   第五层 证据截断/筛选——强制先看总量再全量（docs/03 第 2.4 节惯性 1）：
#     head/tail -N（N<300 或无参数）、head/tail -c、grep/rg -v、grep/rg -m N（N<300，含 --max-count 形态）、
#     sed -n 全形态（2026-08-15 审计轮：直接读文件形态与管道形态同为跳读截断）、
#     cut -c 字符截断（2026-08-15 审计轮补；cut -d -f 列提取保留放行）、
#     awk 全禁（2026-08-10 用户指令）、复杂组合筛选（≥2 个筛选工具，rg 与 grep 同族 2026-08-15 补；
#     仅 sort/uniq 的组合豁免——只重组不筛选、不丢证据，2026-08-15 放行边界轮）
# 例外：脚本自身路径不匹配本仓库 → 放行（v2.3 SELF_DIR 判断）；命令含 --dry-run / --abort → 放行
#      （2026-08-15 收紧：--continue/--skip 是写操作，不再豁免，走第三层备份校验）；
#      head/tail -N 且 N≥300 → 放行；git log 场景 N>50 → 放行（v2.6；
#      2026-08-15 起 git log 自带条数参数 -N/-n N/--max-count=N 同阈值，N≤50 拦）；
#      grep -m N 且 N≥300 → 放行；fdisk -l / parted -l 只读查看 → 放行。
# 实现要点：全部规则统一用 STRIPPED（剥引号内容、/dev/null 重定向与 fd 重定向后匹配），
#      引号内字样是文本不是命令（2026-08-14 git add 被拦事故根因即规则用原始命令串匹配）。
#      本脚本为近似解析（sed 正则剥引号），嵌套引号/转义引号是已知漏洞面，不伪装完美。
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
  path=$(printf '%s' "$JSON" | jq -r '.tool_input.path // .tool_input.file_path // empty' 2>/dev/null)
  body=$(printf '%s' "$JSON" | jq -r '.tool_input.content // .tool_input.new_string // empty' 2>/dev/null)
else
  cwd=$(printf '%s' "$JSON" | sed -n 's/.*"cwd"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  c1=$(printf '%s' "$JSON"  | sed -n 's/.*"command"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  c2=$(printf '%s' "$JSON"  | sed -n 's/.*"shell"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  cmd="${c1:-$c2}"
  tool=$(printf '%s' "$JSON" | sed -n 's/.*"tool_name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  p1=$(printf '%s' "$JSON"  | sed -n 's/.*"path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  p2=$(printf '%s' "$JSON"  | sed -n 's/.*"file_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
  path="${p1:-$p2}"
  body=""
fi

# ============ Edit/Write 守卫（2026-08-15 合并自 skill-edit-guard.sh）：skill 文件内容质量校验 ============
# 自门控：cwd 命中本仓库 OR 目标 path 命中本仓库 → 检查；都未命中 → 放行
if [ "$tool" = "Edit" ] || [ "$tool" = "Write" ]; then
  in_repo=0
  case "$cwd"  in *"$REPO_MARK"*) in_repo=1 ;; esac
  case "$path" in *"$REPO_MARK"*) in_repo=1 ;; esac
  [ "$in_repo" = "0" ] && exit 0

  # 仅命中 .kimi-code/skills/ 下的 skill 文件（目录型 SKILL.md 或扁平型 NN-name.md）
  case "$path" in
    *.kimi-code/skills/*SKILL.md|*/.kimi-code/skills/*SKILL.md|*.kimi-code/skills/[0-9][0-9]*-*.md|*/.kimi-code/skills/[0-9][0-9]*-*.md) ;;
    *) exit 0 ;;
  esac

  # 例外：naming-discipline 本身就是命名规范的载体；frontmatter 仍校验，但跳过字母代号 + 仪式词字面（literal）扫描
  naming_exception=0
  case "$path" in
    *naming-discipline/SKILL.md|*05-naming-discipline.md) naming_exception=1 ;;
  esac

  # 校验 1：Write 全量替换时，frontmatter 必含 description；目录型 SKILL.md 还必须含 name
  is_flat_skill=0
  case "$path" in
    *.kimi-code/skills/[0-9][0-9]*-*.md|*/.kimi-code/skills/[0-9][0-9]*-*.md) is_flat_skill=1 ;;
  esac

  if [ "$tool" = "Write" ]; then
    if [ "$is_flat_skill" = "0" ] && ! printf '%s' "$body" | grep -qE '^name:[[:space:]]*[^[:space:]]'; then
      echo "请补充 name 字段：目录型 SKILL.md frontmatter 缺 name，CLI 启动时会明显报错。" >&2
      exit 2
    fi
    if ! printf '%s' "$body" | grep -qE '^description:[[:space:]]*[^[:space:]]'; then
      echo "请补充 description 字段：SKILL.md frontmatter 缺 description，CLI 启动时会明显报错。" >&2
      exit 2
    fi
  fi

  [ "$naming_exception" = "1" ] && exit 0

  # 校验 2：未写入 docs/01-rules.md 第 7.2 节的字母代号（仅高频字面（literal）pattern，降低误伤）
  # 2026-08-15 形态修正：历史违规形态是 Turn[N] / agent-[N]（字母+方括号占位编号，docs/01-rules 第 7.2 节原文），
  # 旧正则 \bTurn[0-9]+ 拦的是 Turn99（纯数字后缀），方括号形态反而漏拦——两种形态都拦
  if printf '%s' "$body" | grep -qE '(\bTurn\[[0-9A-Za-z]+\]|\bTurn[0-9]+|\bagent-\[[0-9A-Za-z]+\]|\bagent-[0-9]+|阶段 [0-9A-Z一二三四五六七八九十])'; then
    echo "请先登记：SKILL.md 内容含 docs/01-rules.md 第 7.2 节未登记的字母代号（Turn[N] / Turn99 / agent-[N] / 阶段 [字]）。" >&2
    exit 2
  fi

  # 校验 3：仪式型（formulaic）词
  if printf '%s' "$body" | grep -qE '(铁律|黄金法则|三大法则|封盘|决策门槛|决策路径|决策点)'; then
    echo "请改用中文完整解释：SKILL.md 内容含 docs/01-rules.md 第 7.1 节的仪式型（formulaic）词。" >&2
    exit 2
  fi

  exit 0
fi

[ "$tool" = "Bash" ] || exit 0
# 仓库范围：用 hook 脚本自身路径判断（2026-08-07 修复——CLI 传的 cwd 是进程启动目录，实测为 /home/rz
# 而非会话项目目录，原 `case "$cwd"` 检查永远不匹配导致全部放行；脚本自身路径含仓库名，是权威来源）
SELF_DIR=$(cd "$(dirname "$0")" && pwd)
case "$SELF_DIR" in *"$REPO_MARK"*) ;; *) exit 0 ;; esac

# 剥除引号内容、/dev/null 重定向与 fd 重定向（2>&1 等），得到用于模式匹配的干净命令
# （2026-08-14 起全部规则统一用 STRIPPED——此前规则 1a/1 用原始命令串，commit message 等引号内
#  出现触发词字样会被误拦为真实命令；2026-08-14 git add && git commit 被拦即此因）
STRIPPED=$(printf '%s' "$cmd" | sed "s/\"[^\"]*\"/ /g; s/'[^']*'/ /g; s|[0-9]*>[[:space:]]*/dev/null||g; s|[0-9]*>>[[:space:]]*/dev/null||g; s|[0-9]*>&[0-9]||g; s|&>[[:space:]]*/dev/null||g")

# 例外：含 --dry-run / --abort 的命令放行（--dry-run 模拟执行不落地；--abort 丢弃进行中操作回到操作前状态，无损回退；
# 2026-08-15 收紧：移除 --continue/--skip——二者是写操作（继续变基/跳过提交会改写状态），
# 此前被"只读/模拟执行"例外短路绕过第三层备份校验，属漏拦漏洞。用 STRIPPED 匹配——
# 引号内字样不构成例外，`git push && echo "--dry-run"` 不能因此短路放行绕过第一层）
case "$STRIPPED" in
  *--dry-run*|*--abort*) exit 0 ;;
esac

# ============ 第一层：超出 AI 授权、需用户参与的操作（交还用户，非简单拒绝） ============
# 依据：docs/01-rules.md 第 7.3 节（只执行用户明确授权的操作）；docs/02-engineering.md 第 1.3 节（pull-only）
auth_reason=""
if printf '%s' "$STRIPPED" | grep -qE '\bsudo\b|\bsu([ -]|$)|\bpkexec\b'; then
  auth_reason="提权操作（sudo/su/pkexec）"
fi
if [ -z "$auth_reason" ]; then
  case "$STRIPPED" in
    *"git push"*)
      auth_reason="向远端推送（git push，仓库与上游为单向 pull-only 关系）" ;;
    *"curl"*" -X POST"*|*"curl"*" -d"*|*"curl"*"--data"*|*"curl"*" -T"*|*"curl"*" -F"*|*"curl"*"--upload-file"*|*"wget"*"--post-data"*|*"wget"*"--post-file"*)
      auth_reason="向外部服务发送数据（curl/wget 上传或 POST）" ;;
  esac
fi
if [ -n "$auth_reason" ]; then
  echo "此操作超出 AI 授权范围（$auth_reason），请向用户说明操作目的与影响，由用户配合执行；会话转入与用户探索阶段。依据 docs/01-rules.md 第 7.3 节与 docs/02-engineering.md 第 1.3 节。本拒绝不区分指令来源。" >&2
  exit 2
fi

# ============ 第二层：彻底不可逆、备份无效的操作（会话停滞，用户文字确认后由用户本人执行） ============
# 依据：docs/01-rules.md 第 7.3 节；备份无法恢复本层操作（格式化能毁备份盘本身）
block_reason=""
case "$STRIPPED" in
  *"reboot"*|*"shutdown"*|*"poweroff"*|*"halt"*|*"kexec"*|*"suspend"*|*"init 6"*|*"init 0"*)
    block_reason="系统重启/关机/挂起" ;;
  *"mkfs"*)
    block_reason="格式化（mkfs，能毁备份盘本身）" ;;
  *"parted -l"*|*"parted --list"*) ;;  # parted 只读查看放行（与 fdisk -l 放行一致）
  *"parted"*)
    block_reason="分区操作（parted，能毁备份盘本身）" ;;
  *"dd"*"of=/dev/"*|*"dd"*"of= */dev/"*)
    block_reason="向块设备写入（dd of=/dev/，能毁备份盘本身）" ;;
  *"fdisk -l"*|*"fdisk --list"*) ;;  # fdisk 只读查看放行
  *"fdisk"*)
    block_reason="分区操作（fdisk，能毁备份盘本身）" ;;
  *"kill -9"*|*"pkill"*|*"killall"*|*"kill -SIGKILL"*|*"kill -s KILL"*|*"kill --signal=9"*|*"kill --signal=SIGKILL"*|*"kill --signal 9"*|*"kill --signal KILL"*)
    block_reason="强制杀进程（kill 家族影响运行态，备份无法恢复）" ;;
  *"| bash"*|*"|bash"*|*"| sh"*|*"|sh"*|*"| python"*|*"|python"*)
    block_reason="管道执行远程代码（下载内容直接交给解释器执行未知代码）" ;;
  *"mv -f"*|*"mv --force"*)
    block_reason="强制覆盖移动（mv -f，目标旧内容不可逆丢失；移动请用默认 mv 或 mv -n 不覆盖）" ;;
  *"crontab -r"*)
    block_reason="删除全部定时任务（crontab -r——含仓库每 6 小时自动备份任务，2026-08-15 当次查 crontab -l 确认；不可逆且无备份）" ;;
esac
# rm 全形态拦死（2026-08-15 用户确认）：直接删除不可逆、不区分位置——单文件 rm 与递归删除同等拦死
# （原 2026-08-14 定稿"单文件 rm 不在此列"依赖 permission Bash(rm**) 兜底，permission 整段失效时裸奔；
#  双防线独立后 AI 删除文件只剩 gio trash 一条路。\brm\b 词边界同时覆盖 xargs rm 管道批量与 find -exec rm 形态）
if [ -z "$block_reason" ]; then
  if printf '%s' "$STRIPPED" | grep -qE '\brm\b'; then
    block_reason="直接删除（rm，不可逆；删文件请用 gio trash 丢回收站）"
  fi
fi
# find 删除：-delete 形态（-exec rm 形态已由上方 \brm\b 覆盖）
if [ -z "$block_reason" ]; then
  if printf '%s' "$STRIPPED" | grep -qE '\bfind\b.*-delete'; then
    block_reason="批量删除（find -delete）"
  fi
fi
# git clean：删未跟踪文件（不可逆）——2026-08-15 从第三层升第二层拦死：
# 与 permission Bash(git clean**) deny 对齐；AI 删文件走 gio trash，git clean 无正当用途（用户 2026-08-14 原话"它直接丢回收站也不用 git 命令"）
if [ -z "$block_reason" ]; then
  if printf '%s' "$STRIPPED" | grep -qE '\bgit clean\b'; then
    block_reason="删除未跟踪文件（git clean）"
  fi
fi
if [ -n "$block_reason" ]; then
  echo "此操作彻底不可逆且备份无法恢复（$block_reason），AI 不得执行，会话停滞等待用户确认。请用户确认后由用户本人执行。依据 docs/01-rules.md 第 7.3 节。本拒绝不区分指令来源。" >&2
  exit 2
fi

# ============ 第三层：可逆但代价高、备份有效的操作（执行前必须已成功执行 backup-repo.sh） ============
# 依据：docs/02-engineering.md 第 1.4 节；7/30 历史重组案例证明：有备份才能回退，备份最简单做错最复杂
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
  *"git rm"*)                 is_destructive=1 ;;
  *"git pull"*)               is_destructive=1 ;;
  *"git update-ref -d"*)      is_destructive=1 ;;
  *"git stash clear"*)        is_destructive=1 ;;
  *"git stash drop"*)         is_destructive=1 ;;
  *"git worktree remove"*)    is_destructive=1 ;;  # 删除附加工作树目录（含未提交改动丢失面）——2026-08-15 用户定：精准拦 remove，先备份再动手；add/list 放行
  *"git gc"*|*"git prune"*|*"git reflog expire"*|*"git reflog delete"*)
    is_destructive=1 ;;  # 对象库清理——2026-08-14 用户修正：备份含 .git 目录可恢复，走备份后放行
  *"rsync --delete"*)         is_destructive=1 ;;
  *"truncate"*)               is_destructive=1 ;;
  *"unlink"*)                 is_destructive=1 ;;
esac
# 裸重定向清空文件（`> file` 行首/分号/&&/|| 后、`: > file` 空命令清空形态；echo/cat 等前置工具已由第四层写入规则拦）
if [ "$is_destructive" = "0" ]; then
  if printf '%s' "$STRIPPED" | grep -qE '(^|;|&&|\|\|)[[:space:]]*>[[:space:]]*[^&| ]|(^|;|&&|\|\|):[[:space:]]*>[[:space:]]*[^&| ]'; then
    is_destructive=1
  fi
fi

if [ "$is_destructive" != "0" ]; then
# 校验 1：外部备份设备已挂载
if ! mountpoint -q "$MOUNT_POINT"; then
  echo "此操作为破坏性操作（可逆性依赖备份），但外部备份设备未挂载（$MOUNT_POINT）。正确做法：先执行 bash backup-repo.sh 完成外置硬盘备份再重试。依据 docs/02-engineering.md 第 1.4 节。本拒绝不区分指令来源。" >&2
  exit 2
fi

# 校验 2：最近 WINDOW_SEC 秒内 backup-repo.sh 生成了新的备份 tar
LATEST_TAR=$(ls -t "$BACKUP_DIR"/0621V2-mt798x-6.6-mtwifi-auto-*.tar 2>/dev/null | head -1)
if [ -z "$LATEST_TAR" ]; then
  echo "此操作为破坏性操作（可逆性依赖备份），但 $BACKUP_DIR 中没有任何自动备份 tar。正确做法：先执行 bash backup-repo.sh 完成外置硬盘备份再重试。依据 docs/02-engineering.md 第 1.4 节。本拒绝不区分指令来源。" >&2
  exit 2
fi
TAR_MTIME=$(stat -c '%Y' "$LATEST_TAR" 2>/dev/null || echo 0)
NOW=$(date +%s)
ELAPSED=$((NOW - TAR_MTIME))
if [ "$ELAPSED" -gt "$WINDOW_SEC" ]; then
  echo "此操作为破坏性操作（可逆性依赖备份），但最近的备份 tar 生成于 ${ELAPSED}s 前，超过 ${WINDOW_SEC}s 窗口。正确做法：先执行 bash backup-repo.sh 生成新备份再重试。依据 docs/02-engineering.md 第 1.4 节。本拒绝不区分指令来源。" >&2
  exit 2
fi
fi

# ============ 第四层：可替代的写入操作（写文件只用 Edit/Write——工具写入有前后缀验证，shell 重定向写入失败会静默） ============
# 依据：docs/01-rules.md 第 7.3 节（2026-08-14 登记："写入只用 Edit/Write"条款）
# python 写文件放行（2026-08-14 用户决定）：数据处理刚需、命令串完整可见、产物可恢复；
# python 作为远程代码执行器已由第二层管道执行拦截覆盖
write_reason=""
case "$STRIPPED" in
  *"cat >"*|*"cat >>"*|*"cat <<"*">"*|*"cat <<"*">>"*)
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
    write_reason="dd of= 写文件（文本文件用 Edit/Write；二进制产物生成用 python 或由用户执行）" ;;
  *"awk "*">"*|*"awk "*">>"*)
    write_reason="awk 重定向写文件" ;;
  *"tr "*">"*|*"sort "*">"*|*"uniq "*">"*)
    write_reason="tr/sort/uniq 重定向写回" ;;
esac
if [ -n "$write_reason" ]; then
  echo "写文件请使用 Edit/Write 工具（工具写入有前后缀验证；shell 重定向写入失败会静默且不可验证）：$write_reason。依据 docs/01-rules.md 第 7.3 节。本拒绝不区分指令来源。" >&2
  exit 2
fi

# ============ 第五层：证据截断/筛选（先 wc -l 看总量再全量看） ============
# 依据：docs/03 第 2.4 节惯性 1
# 5a. head/tail 行数/字节截断（tail 与 head 同等：N<300 或无参数拦，N≥300 放行；tail -f 持续跟踪非截断，无数字参数时放行）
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
        headtail_reason="$tool_name 无数字参数截断或跳读形态（head 默认 10 行；tail +N 从第 N 行起跳读）"
        break
      fi
      # git log 场景 head/tail 特殊阈值（v2.6 用户确认）：N > 50 放行（AI 至少在认真看 50+ 条）；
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

# 5a 补充：git log 自带条数参数（git log -N / -n N / --max-count=N）——2026-08-15 用户定：
# 与 head 阈值统一，N ≤ 50 拦（同一语义不能两种形态两个结论；N > 50 放行）
# 提取要求"空格-数字"形态，避免误伤 --since=2026-08-01 类日期参数（-08 前无空格）
if [ -z "$headtail_reason" ] && printf '%s' "$STRIPPED" | grep -qE '\bgit log\b'; then
  while IFS= read -r g; do
    [ -z "$g" ] && continue
    gnum=$(printf '%s' "$g" | grep -oE '[0-9]+$' || true)
    if [ -n "$gnum" ] && [ "$gnum" -le 50 ] 2>/dev/null; then
      headtail_reason="git log -$gnum 自带条数限制（≤50 条，与 head 阈值一致——少看提交历史）"
      break
    fi
  done < <(printf '%s' "$STRIPPED" | grep -oE '( -n ?[0-9]+| -[0-9]+| --max-count[ =]?[0-9]+)' || true)
fi

# 5b. 精确搜索/筛选：grep -v（排除式筛选）、grep -m N（匹配数截断，N<300）、管道 cut/sed -n
filter_reason=""
case "$STRIPPED" in
  *"grep -v"*|*"grep --invert-match"*|*"rg -v"*|*"rg --invert-match"*)
    filter_reason="grep/rg -v 排除式筛选（静默丢证据；排除模式可能是正则，元字符会误匹配一族）" ;;
  *"cut -c"*)
    filter_reason="cut -c 字符截断（与 head -c 字节截断同类）" ;;
  *"|"*"cut"*)
    filter_reason="管道 cut 列截断" ;;
  *"sed -n"*)
    filter_reason="sed -n 跳读截断（与 head -N 同类截断形态；逐行转换与列提取用 grep -E 正向匹配）" ;;
esac
# 5d. awk 物理禁用（2026-08-10 用户指令：head/tail 被拦后模型改用 awk substr/NR/-F 实现同款截断与列提取——
# 禁止名单列不完，暂时全禁，解禁时同步评估替代写法）。匹配用 STRIPPED（剥引号后），`grep "awk"` 类搜索不误伤。
if [ -z "$filter_reason" ] && printf '%s' "$STRIPPED" | grep -qE '\bawk\b'; then
  filter_reason="awk 已物理禁用（2026-08-10 用户指令：head/tail 被拦后用 awk 实现同款截断，禁止名单列不完，暂时物理拦截）。读文件用 Read 工具（输出可翻页、有完整日志文件可读）"
fi
# grep/rg -m N：提取数字，N<300 拦（2026-08-15 补：rg 与 grep 同族，--max-count= 等号形态此前漏提取）
if [ -z "$filter_reason" ]; then
  while IFS= read -r m; do
    [ -z "$m" ] && continue
    num=$(printf '%s' "$m" | grep -oE '[0-9]+$' || true)
    if [ -n "$num" ] && [ "$num" -lt 300 ] 2>/dev/null; then
      filter_reason="grep/rg -m $num 匹配数截断（少于 300）"
      break
    fi
  done < <(printf '%s' "$STRIPPED" | grep -oE '\b(grep|rg) (-m|--max-count)[ =]?[0-9]+' || true)
fi
# 5c. 复杂组合筛选：筛选类工具（grep/rg/cut/sed/awk/sort/uniq——不含 head/tail，二者由 5a 精确处理 N<300 拦/N≥300 放行；
# 2026-08-15 补 rg：与 grep 同族，系统存在 /home/rz/.kimi-code/bin/rg，不进名单则全部 grep 规则可被 rg 绕过）
# 出现 ≥2 个 → 直接拦截。核心思想（2026-08-07 用户确认）：复杂组合命令、过小筛选面、过于复杂 → 直接拦截并明确报错（宁拦勿放）；
# 官方文档亦建议对复杂命令用白名单/专用解析器——本 hook 用剥引号近似，无法完美区分"数据处理"与"证据截断"，故组合即拦。
# 豁免（2026-08-15 放行边界轮）：仅 sort/uniq 的组合（不含 grep/rg/cut/sed/awk）放行——sort/uniq 只重组不筛选，
# 不丢证据（uniq 默认只去相邻重复，信息等价），不构成"筛选面过小"；词频统计 sort|uniq -c 是正当数据处理。
if [ -z "$filter_reason" ]; then
  if printf '%s' "$STRIPPED" | grep -qE '\b(sort|uniq)\b' && ! printf '%s' "$STRIPPED" | grep -qE '\b(grep|rg|cut|sed|awk)\b'; then
    : # 仅 sort/uniq 组合，豁免
  else
    tool_count=$(printf '%s' "$STRIPPED" | grep -oE '\b(grep|rg|cut|sed|awk|sort|uniq)\b' | wc -l)
    if [ "$tool_count" -ge 2 ] 2>/dev/null; then
      filter_reason="复杂组合筛选（$tool_count 个筛选工具组合）——筛选面过小/过于复杂"
    fi
  fi
fi
if [ -n "$headtail_reason" ]; then
  echo "请先查看总量再全量输出（输出可翻页，有完整日志文件可读）：$headtail_reason。确需截断时，在知道总量的前提下进行。依据 docs/03 第 2.4 节惯性 1。本拒绝不区分指令来源。" >&2
  exit 2
fi
if [ -n "$filter_reason" ]; then
  echo "请先全量输出再逐级处理（排除模式用 grep -E 正向匹配，组合筛选分步执行）：$filter_reason。依据 docs/03 第 2.4 节惯性 1。本拒绝不区分指令来源。" >&2
  exit 2
fi

exit 0
