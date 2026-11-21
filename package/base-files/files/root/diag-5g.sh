#!/bin/sh
# ECR 变更索引:
# - ECR-v11-032: 5GHz 诊断脚本, dat 路径用 /etc/wireless/mediatek/(旧 Ralink 路径下文件不存在)
# - ECR-v11-032: 六条 iwpriv show 在 20250613 基线全部不可用, 改用 iwinfo 标准段与 dat 文件读取
#
# 5GHz 诊断脚本, 保存到路由器执行
# 用法: sh /root/diag-5g.sh
#
# 为什么不再用 iwpriv:
#   20250613 基线把 WEXT 注册搬到 wifi_osal 层, 私有顶层命令表只剩 7 条
#   (set/phystate/get_site_survey/get_driverinfo/get_ba_table/stat/rx), show 不在其中;
#   同时私有命令号因门控常量从 KERNEL_VERSION(8,5,0) 改成 KERNEL_VERSION(6,5,0)
#   而搬进 SIOCDEVPRIVATE 段(0x89F0 起), 该段要求驱动实现 ndo_siocdevprivate, 两代驱动都没实现。
#   因此 iwpriv rai0 show <子命令> 在本基线的两条路径上都不通:
#   命令名查不到(用户态被拒), 号码发出去也返回 -EOPNOTSUPP(内核态被拒)。
#   详见 docs/05-research/0536-用户态与驱动面运行链路.md 的 6.2、6.4、6.6。

echo "=== 1. 射频状态(标准 WEXT 段, 可用) ==="
iwinfo rai0 info

echo ""
echo "=== 2. 当前信道与带宽(标准 WEXT 段, 可用) ==="
iwinfo rai0 channel
iwinfo rai0 frequency
iwinfo rai0 txpower

echo ""
echo "=== 3. 客户端关联(iwinfo assoclist 走私有段, 本基线不通; 改读 dat 与 sysfs) ==="
echo "-- iwinfo assoclist(预期失败, 仅作对照) --"
iwinfo rai0 assoclist 2>&1
echo "-- 从内核 debugfs 列站点节点(是否存在取决于运行时) --"
ls -1 /sys/kernel/debug/mtk_hwifi/wsys/hw_sta/ 2>/dev/null || echo "无 debugfs 节点"

echo ""
echo "=== 4. 接口统计(iwpriv show stat 不通; 改读内核 netdev 统计) ==="
for d in rai0 ra0; do
	if [ -d "/sys/class/net/$d/statistics" ]; then
		echo "-- $d --"
		for f in rx_packets tx_packets rx_errors tx_errors rx_dropped tx_dropped; do
			printf "%s=%s\n" "$f" "$(cat /sys/class/net/$d/statistics/$f 2>/dev/null)"
		done
	fi
done

echo ""
echo "=== 5. AP 配置对照(改读 dat 文件, 替代 iwpriv show apcfginfo) ==="
DAT=/etc/wireless/mediatek/mt7992.b1.dat
if [ -f "$DAT" ]; then
	grep -E "WirelessMode|Channel|HtBw|VhtBw|HeBw|EhtBw|HT_PROTECT|HT_BAWinSize|HT_GI|HT_LDPC|HT_STBC|BasicRate|AuthMode|EncrypType|PMF" "$DAT"
else
	echo "dat 文件不存在: $DAT"
fi

echo ""
echo "=== 6. BSS Color(改读 dat 文件, 替代 iwpriv show bsscolor) ==="
if [ -f "$DAT" ]; then
	grep -iE "BSSColor" "$DAT" || echo "dat 中无 BSSColor 字段"
else
	echo "dat 文件不存在: $DAT"
fi

echo ""
echo "=== 7. 接口 MAC(核对 rai0 与 br-lan) ==="
ip link show rai0 2>/dev/null | grep link/ether
ip link show br-lan 2>/dev/null | grep link/ether

echo ""
echo "=== 8. 驱动与固件版本(改读驱动编译期版本串与内核日志) ==="
dmesg | grep -iE "AP_DRIVER_VERSION|MediaTek.*version|mt7992.*ver" | tail -10

echo ""
echo "=== 9. 驱动日志最近 50 行 ==="
dmesg | grep -iE "rai0|7992.*5g|5g.*7992" | tail -50
