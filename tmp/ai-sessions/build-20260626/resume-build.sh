#!/bin/bash
cd /mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2 || exit 99
export http_proxy=http://127.0.0.1:7897 https_proxy=http://127.0.0.1:7897 all_proxy=http://127.0.0.1:7897
export HTTP_PROXY=http://127.0.0.1:7897 HTTPS_PROXY=http://127.0.0.1:7897 ALL_PROXY=http://127.0.0.1:7897
export no_proxy=127.0.0.1,localhost NO_PROXY=127.0.0.1,localhost
echo "RESUME_START $(date '+%F %T')"
make -j16; rc=$?
if [ $rc -ne 0 ]; then echo "J16_FAIL rc=$rc, 转 -j1 V=s $(date '+%T')"; make -j1 V=s; rc=$?; fi
echo "BUILD_DONE rc=$rc $(date '+%F %T')"
