#!/bin/sh
# ECR 变更索引:
# - ECR-v10-023: 运维工具链与升级保留清单补齐 (纠正 diag-5g dat 路径为 mediatek/)
# 5GHz 诊断脚本，保存到路由器执行
# 用法: sh /root/diag-5g.sh

echo "=== 1. 射频状态 ==="
iwpriv rai0 show devinfo

echo ""
echo "=== 2. 当前信道/带宽 ==="
iwpriv rai0 show radio

echo ""
echo "=== 3. 客户端连接 ==="
iwpriv rai0 show stainfo

echo ""
echo "=== 4. 统计(关注ACKFailure/FcsError/重试率) ==="
iwpriv rai0 show stat

echo ""
echo "=== 5. AP配置对照(关注VHT/HE/EHT BW和HT_PROTECT) ==="
iwpriv rai0 show apcfginfo

echo ""
echo "=== 6. BSS Color(看dis是否=1被禁用) ==="
iwpriv rai0 show bsscolor

echo ""
echo "=== 7. 接口MAC(看rai0是否跟br-lan一样) ==="
ip link show rai0 | grep link/ether
ip link show br-lan | grep link/ether

echo ""
echo "=== 8. dat文件关键字段 ==="
grep -E "WirelessMode|AuthMode|EncrypType|PMF|HtBw|VhtBw|Channel|HT_PROTECT|HT_BAWinSize|HT_GI|HT_LDPC|HT_STBC|BasicRate" /etc/wireless/mediatek/mt7992.b1.dat 2>/dev/null | head -20

echo ""
echo "=== 9. 驱动日志最近50行 ==="
dmesg | grep -iE "rai0|7992.*5g|5g.*7992" | tail -50
