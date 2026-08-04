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
#   4. 创建构建与日志目录 tmp/build-<新版本号>/（构建临时目录 TMP_DIR 与
#      编译日志统一放这里，2026-08-04 用户要求：构建目录用版本号命名，
#      日志合并输出到仓库 tmp/build-版本号，不再用日期命名或系统 /tmp）
#   5. 打印下一步编译命令（日志 tee 到该目录，V=s 详细版）
#
# 为什么需要它：2026-08-04 会话中手工改版本号多次出错（改漏/改错/改完不生效），
#   用户要求"每次打包自动版本变更"。版本号规则：v9.2.<N>，N = 打包次数递增。
#
# 版本号生效的三个层面（详见 docs/06-device/0603 第 1/2 节）：
#   - OpenWrt 层：CONFIG_VERSION_NUMBER -> 固件文件名 / etc/openwrt_release
#   - 内核层：include/kernel.mk 的 KERNELRELEASE 自动拼接本版本号 -> uname -r
#   - ipk 层：不动（风险大，用户决策维持现状）
#
# kmod 自动清零（2026-08-04 补，用户要求"一旦启动新编译就自动删除需要
# 手工删除的文件"）：
#   版本号递增 -> KERNELRELEASE 变化 -> 内核全量重编 -> 所有内核模块包
#   （kmod 与依赖内核的驱动包 mt_wifi7/mt_hwifi/warp 等）必须重建。
#   但包的构建 stamp 不会自动失效（stamp 名只依赖内核 .config 的
#   kconfig.pl md5，与 CONFIG_VERSION_NUMBER 无关）。若上次编译被中断
#   （内核重编未完成时模块包已打包），续跑编译会沿用旧模块产物，固件里
#   出现"新内核 + 旧模块"（vermagic 不匹配，modprobe 全挂）——2026-08-04
#   v9.2.16 实测踩中：内核 6.6.94-v9.2.16 配模块 6.6.94-v9.2.15，
#   WiFi 驱动栈全挂。且只删 stamp 不够：install 阶段会复制构建目录里
#   残留的旧 .ko（目录名已新、vermagic 仍旧），必须连 .ko 编译产物一起删。
#   所以版本号变化后必须主动清零以下四类构建产物（均可再生成，不影响源码）：
#     1. kmod 内核包 stamp 与 .pkgdir（build_dir/.../linux-mediatek_filogic_a73/packages/）
#     2. 依赖内核的驱动包 stamp/.pkgdir/.ko（同上目录下含 .ko 的包目录）
#     3. staging root 的 lib/modules/（root-copy 来源，装的是旧模块）
#     4. bin/targets/.../packages/kmod-*.ipk（旧 ipk，打包时会被复用）
# ============================================================
set -e
cd "$(dirname "$0")"

clean_kmod_stale() {
    local kdir
    kdir=$(ls -d build_dir/target-*/linux-mediatek_filogic_a73 2>/dev/null | head -1 || true)
    if [ -z "$kdir" ]; then
        echo "提示：未找到内核构建目录，跳过 kmod 清理（首次编译无需清理）"
        return 0
    fi
    echo "清理内核模块包残留（版本号变化 -> 内核模块必须重建）："
    # 1. kmod 内核包（packages/）：构建 stamp + .pkgdir（强制重建）
    rm -rf "$kdir"/packages/.built_* "$kdir"/packages/.configured_* \
           "$kdir"/packages/.prepared_* "$kdir"/packages/.pkgdir \
           "$kdir"/packages/ipkg-*
    echo "  - kmod 构建 stamp/.pkgdir: $kdir/packages/"
    # 2. 依赖内核的驱动包（mt_wifi7/mt_hwifi/mt_wifi_cmn/warp/fullconenat/
    #    gpio-button-hotplug 等，构建目录内含 .ko 的全部处理）：
    #    stamp + .pkgdir + 已编译 .ko 全部删除，强制用新内核头文件重编。
    #    只删 stamp 不够——install 阶段会从构建目录复制残留的旧 .ko
    #    （2026-08-04 实测：目录名已是新版本但 .ko vermagic 仍是旧版）。
    for d in "$kdir"/*/; do
        name=$(basename "$d")
        [ "$name" = "linux-6.6.94" ] && continue   # 内核树本身不动（会自动重编）
        [ "$name" = "packages" ] && continue       # 已在上一步处理
        if find "$d" -maxdepth 2 -name '*.ko' 2>/dev/null | grep -q .; then
            rm -rf "$d"/.built "$d"/.built_check "$d"/.configured_* \
                   "$d"/.prepared_* "$d"/.no_autorebuild "$d"/.pkgdir \
                   "$d"/ipkg-*
            find "$d" -name '*.ko' -delete 2>/dev/null
            echo "  - 驱动包: $name（stamp/.pkgdir/.ko 已删）"
        fi
    done
    # 3. staging root 旧模块目录（root-copy 来源）
    rm -rf staging_dir/target-*/root-mediatek/lib/modules
    echo "  - staging root 模块目录: staging_dir/target-*/root-mediatek/lib/modules"
    # 4. 旧 kmod ipk（避免打包时复用旧包）
    rm -f bin/targets/mediatek/filogic_a73/packages/kmod-*.ipk
    echo "  - 旧 kmod ipk: bin/targets/mediatek/filogic_a73/packages/kmod-*.ipk"
}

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

# 创建构建与日志目录（版本号命名，日志规范见 docs/06-device/0603 第 4.2 节）
mkdir -p "tmp/build-$new"

# 版本号变化 -> kmod 必须重建 -> 清理可能残留的旧 kmod 产物（见文件头注释）
clean_kmod_stale

echo "版本已更新: $cur -> $new"
echo "已同步: $CONFIG_FILE + $CONFIG_SRC"
echo "构建与日志目录: tmp/build-$new"
echo ""
echo "下一步编译命令:"
echo "  make TMP_DIR=\"\$(pwd)/tmp/build-$new\" V=s -j1 2>&1 | tee tmp/build-$new/build.log"
echo "编译完成后提取错误摘要:"
echo "  grep -iaE 'error|failed' tmp/build-$new/build.log > tmp/build-$new/build.err.log"
