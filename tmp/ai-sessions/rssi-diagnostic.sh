#!/bin/sh
# TL-7DR7230 v2 RSSI/RCPI 诊断脚本
# 所有命令均从 mt_wifi7 驱动源码 (mt7992) 验证
# 2026-07-02

echo "========================================="
echo "  7230V2 RSSI/RCPI 诊断"
echo "========================================="

# -- [1] WiFi 接口检测 --
echo ""
echo "--- [1] WiFi 接口检测 ---"
for iface in ra0 rai0 apcli0; do
    [ -d "/sys/class/net/$iface" ] && echo "  [OK] $iface" || echo "  [--] $iface"
done

# -- [2] stainfo (主命令: MAC/RSSI/速率/带宽/MCS) --
echo ""
echo "--- [2] iwpriv show stainfo (ap_cfg.c:2597) ---"
echo ">>> ra0 (2.4GHz):"
iwpriv ra0 show stainfo 2>&1 | head -80
echo ""
echo ">>> rai0 (5GHz):"
iwpriv rai0 show stainfo 2>&1 | head -80

# -- [3] peerinfo (站点 peer 详情) --
echo ""
echo "--- [3] iwpriv show peerinfo (ap_cfg.c:2670) ---"
iwpriv ra0 show peerinfo 2>&1 | head -30

# -- [4] wtbl (WTBL 硬件寄存器原始 RCPI) --
echo ""
echo "--- [4] iwpriv show wtbl (ap_cfg.c:2620) ---"
echo "# 输出含 WCID/MAC/硬件 RCPI/速率等"
iwpriv ra0 show wtbl 2>&1 | head -30

# -- [5] phy_stat_dbg RSSI (需要 WCID) --
echo ""
echo "--- [5] phy_stat_dbg RSSI (phystate.c:976) ---"
echo "# 格式: iwpriv <iface> show phy_stat_dbg 2:0:<WCID>"
WCID_LIST=$(iwpriv ra0 show stainfo 2>/dev/null | grep -oE '^[0-9]+' | tr '\n' ' ')
if [ -n "$WCID_LIST" ]; then
    for wcid in $WCID_LIST; do
        echo ">>> ra0 WCID=$wcid:"
        iwpriv ra0 show phy_stat_dbg 2:0:$wcid 2>&1
    done
else
    echo "[无连接站点, 手动执行: iwpriv ra0 show phy_stat_dbg 2:0:<WCID>]"
fi

# -- [6] GetCurrentRSSI (仅 apcli0/repeater 模式) --
echo ""
echo "--- [6] GetCurrentRSSI (cmm_info.c:12756, 仅 APCLI 模式) ---"
if [ -d "/sys/class/net/apcli0" ]; then
    iwpriv apcli0 show GetCurrentRSSI 2>&1
else
    echo "[apcli0 不存在, 非 repeater 模式, 跳过]"
fi

# -- [7] dmesg 日志 --
echo ""
echo "--- [7] dmesg RSSI/RCPI 日志 ---"
dmesg | grep -iE 'rssi|rcpi|signal|noise|phy_stat' 2>/dev/null | tail -30

# -- [8] iw nl80211 --
echo ""
echo "--- [8] iw nl80211 station dump ---"
for phy in $(iw dev 2>/dev/null | grep -oE 'phy#[0-9]+' | sort -u); do
    echo ">>> $phy:"
    iw $phy station dump 2>&1 | head -20
done

# -- [9] iwinfo --
echo ""
echo "--- [9] iwinfo ---"
echo ">>> iwinfo ra0 assoclist:"
iwinfo ra0 assoclist 2>&1
echo ""
echo ">>> iwinfo ra0 info | signal:"
iwinfo ra0 info 2>&1 | grep -iE 'signal|noise|channel'
echo ""
echo ">>> iwinfo rai0 info | signal:"
iwinfo rai0 info 2>&1 | grep -iE 'signal|noise|channel'

# -- [10] /proc 入口 --
echo ""
echo "--- [10] /proc & /sys 扫描 ---"
[ -d "/proc/net/wlan" ] && ls /proc/net/wlan/ 2>&1 || echo "[/proc/net/wlan 不存在]"
find /proc -maxdepth 3 -type d \( -name '*wifi*' -o -name '*wlan*' -o -name '*mtk*' \) 2>/dev/null

# -- [11] 补充诊断 --
echo ""
echo "--- [11] 补充命令 ---"
echo ">>> driverinfo:" && iwpriv ra0 show driverinfo 2>&1 | head -5
echo ">>> devinfo:" && iwpriv ra0 show devinfo 2>&1 | head -5
echo ">>> stat:" && iwpriv ra0 show stat 2>&1 | head -10

echo ""
echo "========================================="
echo "  诊断完成"
echo "========================================="
