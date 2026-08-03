#!/bin/bash
# 用法：bash bump-version.sh [可选：目标版本号 v9.2.NN]
# 功能：读当前 CONFIG_VERSION_NUMBER → 自动递增（v9.2.N → v9.2.N+1）或使用指定版本
#       → 同步 .config 与 configs/tl-7dr7230-v2.config → 创建日志目录 → 打印编译命令
# 背景：见 docs/06-device/0603-编译版本号与构建基础事项.md 第 3/4 节
#       手工改版本号多次出错（改漏/改错），故自动化
# 2026-08-04 创建（v9.2.15 之后启用）
set -e
cd "$(dirname "$0")"

CONFIG_FILE=".config"
CONFIG_SRC="configs/tl-7dr7230-v2.config"

if [ ! -f "$CONFIG_FILE" ]; then
    echo "错误：$CONFIG_FILE 不存在（请在仓库根目录运行）"
    exit 1
fi

cur=$(grep -oP '^CONFIG_VERSION_NUMBER="\K[^"]+' "$CONFIG_FILE" || true)
if [ -z "$cur" ]; then
    echo "错误：$CONFIG_FILE 中未找到 CONFIG_VERSION_NUMBER"
    exit 1
fi

if [ -n "$1" ]; then
    new="$1"
else
    case "$cur" in
        v9.2.*)
            n=$((${cur#v9.2.} + 1))
            new="v9.2.$n"
            ;;
        *)
            echo "错误：当前版本格式不支持自动递增（$cur），请显式指定目标版本，如 bash bump-version.sh v9.2.16"
            exit 1
            ;;
    esac
fi

# 同步两处配置（保持一致，避免手工改漏）
sed -i "s/^CONFIG_VERSION_NUMBER=.*/CONFIG_VERSION_NUMBER=\"$new\"/" "$CONFIG_FILE"
sed -i "s/^CONFIG_VERSION_NUMBER=.*/CONFIG_VERSION_NUMBER=\"$new\"/" "$CONFIG_SRC"

# 创建日志目录（日志规范：tmp/<版本号>/）
mkdir -p "tmp/$new"

echo "版本已更新: $cur -> $new"
echo "已同步: $CONFIG_FILE + $CONFIG_SRC"
echo "日志目录: tmp/$new"
echo ""
echo "下一步编译命令:"
echo "  make TMP_DIR=\"\$(pwd)/tmp/build-20260803\" -j1 2>&1 | tee tmp/$new/build.log"
echo "编译完成后提取错误摘要:"
echo "  grep -iaE 'error|failed' tmp/$new/build.log > tmp/$new/build.err.log"
