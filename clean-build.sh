#!/bin/bash
# ============================================================
# clean-build.sh — 彻底清空编译产物（全量重编前执行）
# ============================================================
# 用法：bash clean-build.sh [-y]
#   -y：跳过确认直接执行（脚本本身是 rm -rf 破坏性操作，默认要确认）
#
# 做什么、为什么：
#   彻底重编前，把上一轮编译的一切产物删干净，避免增量编译残留
#   （旧 .ko、旧 stamp、旧 .packageinfo 等）污染新构建。2026-08-04
#   用户要求"把以前的产物删除"，配合 bump-version.sh 的版本号递增
#   使用：先 clean-build.sh 全清，再 bump-version.sh 递增版本号，
#   再编译。清空后首次编译是完整全量编译（约 1-1.5 小时，单线程 VM）。
#
# 清理范围（全部可再生成，不影响源码）：
#   1. build_dir/    — 全部编译中间产物（包源码副本、.o、stamp、内核树）
#   2. staging_dir/  — 全部暂存目录（host/toolchain/root 等）
#   3. bin/          — 全部产物（固件 itb、ipk、packages 索引）
#   4. tmp/build-*/  — TMP_DIR 构建临时目录（.packageinfo、opkg_install_list 等）
#
# 保留范围（重要，不删）：
#   - dl/            — 已下载的源码包（重下 140MB 内核是浪费）
#   - tmp/ai-sessions/ — 会话上下文与档案
#   - tmp/v9.2.*/    — 历史编译日志（审计记录）
#   - tmp/历史包/、tmp/仓库探索原始数据-*/ 等历史档案
# ============================================================
set -e
cd "$(dirname "$0")"

CONFIRM=1
[ "$1" = "-y" ] && CONFIRM=0

# 待清理目标（逐个确认存在性）
TARGETS="build_dir staging_dir bin"
TMP_BUILD_DIRS=$(ls -d tmp/build-* 2>/dev/null || true)

echo "将删除以下编译产物（全部可再生成）："
for d in $TARGETS; do
    [ -d "$d" ] && echo "  - $d/（$(du -sh "$d" 2>/dev/null | cut -f1)）"
done
for d in $TMP_BUILD_DIRS; do
    echo "  - $d/（TMP_DIR 构建临时目录）"
done
echo "保留：dl/、tmp/ai-sessions/、tmp/v9.2.*/、tmp/历史包/ 等"

if [ "$CONFIRM" = "1" ]; then
    read -r -p "确认删除以上内容？[y/N] " ans
    [ "$ans" = "y" ] || [ "$ans" = "Y" ] || { echo "已取消"; exit 1; }
fi

# 1. build_dir / staging_dir / bin 整体删除
for d in $TARGETS; do
    if [ -d "$d" ]; then
        rm -rf "$d"
        echo "已删除: $d/"
    fi
done

# 2. tmp/build-* 构建临时目录
for d in $TMP_BUILD_DIRS; do
    rm -rf "$d"
    echo "已删除: $d/"
done

echo ""
echo "清理完成。下一步："
echo "  bash bump-version.sh [v9.2.NN]   # 递增版本号"
echo "  make TMP_DIR=\"\$(pwd)/tmp/build-<版本号>\" V=s -j1 2>&1 | tee tmp/build-<版本号>/build.log"