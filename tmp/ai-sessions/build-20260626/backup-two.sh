#!/bin/bash
set -u
TS=$(date +%Y%m%d-%H%M%S)
PARENT="/home/rz/Openwrt Developer"
REPO="0621V2-mt798x-6.6-mtwifi"
DESK="/home/rz/桌面"
EXT="/media/rz/1CED-75F9/repo-backups"
mkdir -p "$EXT"
LEAN="${REPO}-v9编译成功-不含编译缓存-${TS}.tar"
FULL="${REPO}-v9编译成功-完整含build_dir-${TS}.tar"

echo "==== 备份开始 $(date '+%F %T') ===="

# ① 不带编译缓存 → 桌面，再复制到外盘
echo "---- ① 不带(排除 build_dir/staging_dir) → 桌面 ----"
cd "$PARENT" || exit 9
tar --exclude="${REPO}/build_dir" --exclude="${REPO}/staging_dir" -cf "${DESK}/${LEAN}" "$REPO"
ls -lh "${DESK}/${LEAN}"
echo "---- 复制不带份到外盘并校验 ----"
cp "${DESK}/${LEAN}" "${EXT}/${LEAN}" && sync
if cmp -s "${DESK}/${LEAN}" "${EXT}/${LEAN}"; then echo "不带份 校验一致 ✅"; else echo "不带份 校验失败 ❌"; fi

# ② 带全部数据(整仓含 build_dir/staging_dir) → 外盘
echo "---- ② 带全部数据(整仓) → 外盘 ----"
tar -cf "${EXT}/${FULL}" "$REPO" && sync
ls -lh "${EXT}/${FULL}"
echo "---- 带全部份 内容抽检(前5项) ----"
tar -tf "${EXT}/${FULL}" | head -5

echo "==== 备份完成 $(date '+%F %T') ===="
echo "不带(桌面): ${DESK}/${LEAN}"
echo "不带(外盘): ${EXT}/${LEAN}"
echo "带全部(外盘): ${EXT}/${FULL}"
echo "BACKUP_DONE"
