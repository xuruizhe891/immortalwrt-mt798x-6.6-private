#!/bin/bash
# ============================================================
# bump-version.sh — 固件版本号自动递增脚本
# ============================================================
# 用法：bash bump-version.sh [可选：目标版本号 v9.2.NN]
#
# 这个脚本做什么（写给以后的人/会话）：
#   1. 读取 .config 里的 CONFIG_VERSION_NUMBER（当前固件版本，如 v9.2.15）
#   2. 自动递增（v9.2.N -> v9.2.N+1），或者用你显式给的版本号
#   3. 同步更新两处配置：.config 和 configs/tl-7dr7230-v2.config
#      （两处必须一致，手工改容易漏一处，导致固件名和版本文件不一致）
#   4. 创建日志目录 tmp/<新版本号>/（日志规范见 docs/06-device/0603 第 4.2 节）
#   5. 打印下一步编译命令（日志 tee 到该目录）
#
# 为什么需要它：2026-08-04 会话中手工改版本号多次出错（改漏/改错/改完不生效），
#   用户要求"每次打包自动版本变更"。版本号规则：v9.2.<N>，N = 打包次数递增。
#
# 版本号生效的三个层面（详见 docs/06-device/0603 第 1/2 节）：
#   - OpenWrt 层：CONFIG_VERSION_NUMBER -> 固件文件名 / etc/openwrt_release
#   - 内核层：include/kernel.mk 的 KERNELRELEASE 自动拼接本版本号 -> uname -r
#   - ipk 层：不动（风险大，用户决策维持现状）
# ============================================================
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
