#!/bin/bash
cd /mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2 || exit 99
SCRIPT_PID=1390724
REC=tmp/ai-sessions/build-20260626/rebuild2.recovered.log
snap(){ for p in 1390724 1435667; do if [ -r /proc/$p/fd/1 ]; then cat /proc/$p/fd/1 > "$REC" 2>/dev/null && return 0; fi; done; return 1; }
while kill -0 $SCRIPT_PID 2>/dev/null; do snap; sleep 30; done
snap
echo "=== 脚本进程已退出，最终报告 ==="
echo "=== 阶段标记 ==="; grep -aE 'DOWNLOAD_DONE|DIRCLEAN|BUILD_DONE' "$REC"
echo "=== hash不符次数 ==="; grep -ac 'does not match' "$REC"
echo "=== 编译失败(若有) ==="; grep -anE 'ERROR: package|failed to build|Error 2$' "$REC" | tail -20
echo "=== 末尾20行 ==="; grep -avE '^\r|%\[' "$REC" | tail -20
echo "=== 镜像产物 ==="; ls -lh bin/targets/mediatek/*/*sysupgrade* bin/targets/mediatek/*/*factory* 2>/dev/null
echo "=== WIFI_RAM_CODE md5 ==="; find . -name 'WIFI_RAM_CODE_MT7992_1_1.bin' 2>/dev/null -exec md5sum {} \;
