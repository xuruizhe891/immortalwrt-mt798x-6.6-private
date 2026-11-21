#!/bin/bash
# ============================================================
# bump-version.sh -- 固件版本号自动递进脚本(CI 编译线版)
# ============================================================
# 用法:bash bump-version.sh [目标版本 vX.Y.Z] [选项]
#   选项:
#     --check          只校验四处版本串一致性,打印当前版本,不改任何文件
#     --round N        轮次编号(提交与 tag message 用,如 --round 10)
#     --commit         git add 四文件并提交(message 按 docs/02 8.5 形态)
#     --tag            打附注 tag(与新版本号同名)
#     --push           push 当前分支与 tag 到 github remote(私有仓库)
#     --trigger        gh workflow run 触发 CI 编译(version=新版本,ref=当前分支)
#   不带目标版本时自动递增第三段(v10.1.1 -> v10.1.2)。
#   不带任何动作选项时只改版本串并校验(最安全形态),其余动作逐个显式加。
#
# 这个脚本做什么(写给以后的人/会话):
#   1. 校验四处版本串一致(不一致立即停下,不带病递进)
#   2. 递增或指定新版本号,同步写入四处:
#        .config                                    CONFIG_VERSION_NUMBER
#        configs/tl-7dr7230-v2.config               CONFIG_VERSION_NUMBER
#        configs/tl-7dr7230-v2-diag.config          CONFIG_VERSION_NUMBER
#        target/linux/mediatek/filogic_a73/config-6.6  CONFIG_LOCALVERSION(带 - 前缀)
#   3. 写后读回校验:新值四处各命中一次、旧值零残留,任何一处不符即报错退出
#   4. 按选项依次执行 commit / tag / push / trigger
#
# 为什么需要它:手工四处递进多次出错(0802 的 bump-version.sh 前身注释记载
#   2026-08-04 手工改版本号改漏/改错/改完不生效);v10.x 起版本串写源码四处
#   (docs/02-engineering.md 8.5,2026-11-01 复查确立四处口径),漏改一处就会
#   固件名与内核 vermagic 不一致。本脚本把递进、校验、流程动作串成一条命令。
#
# 版本号语义(docs/02 8.5):vX.Y.Z,X=产品代际,Y=特性批次,Z=编译序号(每轮递增,
#   同号不得跨轮复用 -- 失败轮作废其版本号,下轮用新号)。
#
# 已知风险登记(2026-11-01):CI 的 actions/cache 用 restore-keys 前缀匹配恢复
#   上一轮 build_dir(含旧 kmod stamp 与 .ko);版本号变化若未使 stamp 失效,
#   会出现"新内核 + 旧模块"vermagic 不匹配(0802 本地编译 2026-08-04 v9.2.16
#   实测踩中过同型坑)。防线:每轮编译产物必须核对模块 vermagic 含 -<版本号>
#   (docs/06-device/0604 验收清单);若核对失败,在 workflow 的 make 前移植
#   0802 bump-version.sh 的 clean_kmod_stale 清理逻辑,或 cache key 混入版本号。
# ============================================================
set -e
cd "$(dirname "$0")"

CONFIG_MAIN=".config"
CONFIG_SRC1="configs/tl-7dr7230-v2.config"
CONFIG_SRC2="configs/tl-7dr7230-v2-diag.config"
CONFIG_KCFG="target/linux/mediatek/filogic_a73/config-6.6"

die() { echo "错误:$*" >&2; exit 1; }

read_version() {
    # $1=file 读 CONFIG_VERSION_NUMBER;config-6.6 读 CONFIG_LOCALVERSION(去 - 前缀)
    if [ "$1" = "$CONFIG_KCFG" ]; then
        grep -oP '^CONFIG_LOCALVERSION="-\K[^"]+' "$1" || true
    else
        grep -oP '^CONFIG_VERSION_NUMBER="\K[^"]+' "$1" || true
    fi
}

for f in "$CONFIG_MAIN" "$CONFIG_SRC1" "$CONFIG_SRC2" "$CONFIG_KCFG"; do
    [ -f "$f" ] || die "$f 不存在(请在仓库根目录运行)"
done

v_main=$(read_version "$CONFIG_MAIN")
v_s1=$(read_version "$CONFIG_SRC1")
v_s2=$(read_version "$CONFIG_SRC2")
v_kcfg=$(read_version "$CONFIG_KCFG")

# 一致性校验:四处当前值必须相同,否则停下报告差异(不带病递进)
if [ -z "$v_main" ] || [ "$v_main" != "$v_s1" ] || [ "$v_main" != "$v_s2" ] || [ "$v_main" != "$v_kcfg" ]; then
    echo "四处版本串不一致,请先人工核对:"
    echo "  $CONFIG_MAIN: ${v_main:-未找到}"
    echo "  $CONFIG_SRC1: ${v_s1:-未找到}"
    echo "  $CONFIG_SRC2: ${v_s2:-未找到}"
    echo "  $CONFIG_KCFG: ${v_kcfg:-未找到}"
    die "一致性校验失败"
fi

if [ "$1" = "--check" ]; then
    echo "四处版本串一致: $v_main"
    exit 0
fi

# 确定新版本号:参数指定或第三段递增
if [ -n "$1" ] && [[ "$1" != --* ]]; then
    new="$1"
    [[ "$new" =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "目标版本格式应为 vX.Y.Z,实际:$new"
else
    IFS=. read -r xmaj xmin xpatch <<< "${v_main#v}"
    new="v$xmaj.$xmin.$((xpatch + 1))"
fi

# 四处同步写入
sed -i "s/^CONFIG_VERSION_NUMBER=.*/CONFIG_VERSION_NUMBER=\"$new\"/" "$CONFIG_MAIN" "$CONFIG_SRC1" "$CONFIG_SRC2"
sed -i "s/^CONFIG_LOCALVERSION=.*/CONFIG_LOCALVERSION=\"-$new\"/" "$CONFIG_KCFG"

# 写后读回校验:新值四处各命中一次,旧值零残留
for f in "$CONFIG_MAIN" "$CONFIG_SRC1" "$CONFIG_SRC2"; do
    [ "$(grep -c "^CONFIG_VERSION_NUMBER=\"$new\"" "$f")" = 1 ] || die "$f 新值写入校验失败"
    [ "$(grep -c "^CONFIG_VERSION_NUMBER=\"$v_main\"" "$f")" = 0 ] || die "$f 旧值残留"
done
[ "$(grep -c "^CONFIG_LOCALVERSION=\"-$new\"" "$CONFIG_KCFG")" = 1 ] || die "$CONFIG_KCFG 新值写入校验失败"
[ "$(grep -c "^CONFIG_LOCALVERSION=\"-$v_main\"" "$CONFIG_KCFG")" = 0 ] || die "$CONFIG_KCFG 旧值残留"

echo "版本已更新: $v_main -> $new(四处同步,读回校验通过)"

# 流程动作(逐个显式开关,不带不动作)
branch=$(git branch --show-current)
round=""
shift_args=()
for arg in "$@"; do shift_args+=("$arg"); done
i=0
while [ $i -lt ${#shift_args[@]} ]; do
    case "${shift_args[$i]}" in
        --round) i=$((i+1)); round="${shift_args[$i]}" ;;
    esac
    i=$((i+1))
done

do_commit=0; do_tag=0; do_push=0; do_trigger=0
for arg in "${shift_args[@]}"; do
    case "$arg" in
        --commit) do_commit=1 ;;
        --tag) do_tag=1 ;;
        --push) do_push=1 ;;
        --trigger) do_trigger=1 ;;
    esac
done

if [ $do_commit = 1 ]; then
    git add "$CONFIG_MAIN" "$CONFIG_SRC1" "$CONFIG_SRC2" "$CONFIG_KCFG"
    title="${v_main%.*}: 版本号递进至 $new(轮 ${round:-?} 编译)"
    git commit -m "$title" -m "改动:版本串四处同值递进为 $new($CONFIG_KCFG 的 CONFIG_LOCALVERSION,$CONFIG_SRC1 与 $CONFIG_SRC2 与 $CONFIG_MAIN 的 CONFIG_VERSION_NUMBER)。
为什么:按 docs/02-engineering.md 8.5 每轮编译前提交版本号递进(编译序号写源码);轮次登记见 docs/07-CI编译方案与流程手册.md 第 5 节。
影响面:仅版本标识,固件版本串显示 $new-r0-<git 短 hash>;对应 tag $new。
验证:bump-version.sh 写后读回校验四处一致。"
    echo "已提交:${title}"
fi

if [ $do_tag = 1 ]; then
    git tag -a "$new" HEAD -m "$new: 轮 ${round:-?} 编译基线。版本递进笔见 git log。"
    echo "已打 tag:$new"
fi

if [ $do_push = 1 ]; then
    git push github "$branch" "$new"
    echo "已推送:github $branch $new"
fi

if [ $do_trigger = 1 ]; then
    gh workflow run openwrt-builder.yml --repo xuruizhe891/Openwrt-action -f version="$new" -f ref="$branch"
    echo "已触发 CI:version=$new ref=$branch(轮次记得登记 docs/07 第 5 节,vermagic 含 -$new 为产物验收必查)"
fi
