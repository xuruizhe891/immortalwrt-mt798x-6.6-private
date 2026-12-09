#!/bin/sh
#
# Copyright (C) 2023, hanwckf <hanwckf@vip.qq.com>
#
# ECR 变更索引:
# - ECR-v11-097: channel 纳入局部变量并在 6G 分支补自动信道默认值; 二次提交循环初始化局部状态并处理单频无 subidx 分支
# - ECR-v11-098: 补充第三频段 6G 缺省推断; 第三次提交为默认接口写 client_isolate=0, 撤销 multicast_to_unicast 写入并补 uci 写入与提交失败日志

append DRIVERS "mtwifi"

detect_mtwifi() {
	local idx ifname
	# ECR-v11-097: channel 纳入局部变量; 6g 分支补 auto, 避免空串进入 uci。
	local band htmode htbsscoex ssid dbdc_main channel
	if [ -d "/sys/module/mt_wifi" ]; then
		dev_list="$(l1util list)"
		for dev in $dev_list; do
			config_get type ${dev} type
			[ "$type" = "mtwifi" ] || {
				# ECR-v11-097: 每轮重置循环变量并在 subidx 为空 (单频非 DBDC) 时视作主频段。
				band=""
				htmode=""
				htbsscoex=""
				ssid=""
				channel=""
				ifname="$(l1util get ${dev} main_ifname)"

				idx="$(l1util get ${dev} subidx)"
				if [ -z "$idx" ] || [ "$idx" -eq 1 ]; then
					dbdc_main="1"
				else
					dbdc_main="0"
				fi

				band="$(l1util get ${dev} band)"
				if [ -z "$band" ] || [ "$band" = "nil" ]; then
					# ECR-v11-098: 与 mtwifi_cfg 的 subidx 缺省映射保持一致, 覆盖第三个频段的 6G 分支。
					if [ -z "$idx" ] || [ "$idx" -eq 1 ]; then
						band="2g"
					elif [ "$idx" -eq 3 ]; then
						band="6g"
					else
						band="5g"
					fi
				fi

				if [ "$band" = "2g" ]; then
					htmode="EHT40"
					htbsscoex="1"
					ssid="ImmortalWrt-2.4G"
					channel="auto"
				elif [ "$band" = "5g" ]; then
					htmode="EHT160"
					htbsscoex="0"
					ssid="ImmortalWrt-5G"
					channel="36"
				elif [ "$band" = "6g" ]; then
					htmode="EHT160"
					htbsscoex="0"
					ssid="ImmortalWrt-6G"
					channel="auto"
				fi

				# ECR-v11-098: 第三次提交默认关闭客户端隔离; client_isolate 是驱动专用键,
				# 与 netifd 的 bridge 端口 isolate 解耦, 不再写 multicast_to_unicast。
				uci -q batch <<-EOF
					set wireless.${dev}=wifi-device
					set wireless.${dev}.type=mtwifi
					set wireless.${dev}.phy=${ifname}
					set wireless.${dev}.band=${band}
					set wireless.${dev}.dbdc_main=${dbdc_main}
					set wireless.${dev}.channel=${channel}
					set wireless.${dev}.txpower=100
					set wireless.${dev}.htmode=${htmode}
					set wireless.${dev}.country=US
					set wireless.${dev}.mu_beamformer=1
					set wireless.${dev}.noscan=${htbsscoex}
					set wireless.${dev}.serialize=1
					
					set wireless.default_${dev}=wifi-iface
					set wireless.default_${dev}.device=${dev}
					set wireless.default_${dev}.network=lan
					set wireless.default_${dev}.mode=ap
					set wireless.default_${dev}.ssid=${ssid}
					set wireless.default_${dev}.encryption=none
					set wireless.default_${dev}.client_isolate=0
EOF
				if [ $? -ne 0 ]; then
					logger -t mtwifi "detect: write wireless config failed"
					return 0
				fi
				uci -q commit wireless || logger -t mtwifi "detect: commit wireless failed"
			}
		done
	fi
}
