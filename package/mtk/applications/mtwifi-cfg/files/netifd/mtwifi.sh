#!/bin/sh
#
# Copyright (c) 2023, hanwckf <hanwckf@vip.qq.com>
#
# ECR 变更索引:
# - ECR-v11-070: 配置写入失败时向 netifd 上报 setup 失败, 并过滤禁用 sta 接口
# - ECR-v11-073: 新增配置项在 netifd 侧的声明
# - ECR-v11-098: 接口布尔键声明; 声明 client_isolate 并移除 isolate 与 multicast_to_unicast, 使通用层注入的 isolate 不进入驱动判定
# - ECR-v11-099: 补声明设备级 noscan, 使 detect_mtwifi 写入的 Force 40MHz 默认值进入 setup 输入; 删去失效的 whnat 声明; ssid 由通用层声明, 不再重复; 补 vlan 与 station 钩子的空实现

. /lib/netifd/netifd-wireless.sh

init_wireless_driver "$@"

LOCK_FILE="/tmp/mtwifi.lock"

MTWIFI_MAX_AP_IDX=15
MTWIFI_MAX_APCLI_IDX=0
MTWIFI_CFG_IFNAME_KEY="mtwifi_ifname"

drv_mtwifi_init_device_config() {
	# ECR-v11-099: noscan 同时被 _wdev_common_device_config 声明为 string; 本声明在其后,
	# 同一 uci 键以 string 与 boolean 两个属性进入 netifd blob, 序列化为 JSON 后同名键取后者,
	# 最终为 boolean。脚本侧 cfg_is_on 按数值归一, 两种形态都能判定; 保留 boolean 以覆盖
	# uci 值为 true/false 的输入, 不依赖通用层的类型。
	config_add_int txpower beacon_int he_bss_color gi
	config_add_boolean mu_beamformer dbdc_main ldpc stbc igmp sr_enable noscan
	config_add_string country twt legacy_rates
}

drv_mtwifi_init_iface_config() {
	# ECR-v11-099: ssid 已由 netifd-wireless.sh 的 _wdev_common_iface_config 声明;
	# uci_to_blob 对同名同类型声明按类型位去重, 此处重复声明不改变下发结果, 删除重复声明。
	config_add_string macfilter bssid kicklow assocthres 'macaddr:macaddr'
	config_add_boolean mlo wmm hidden client_isolate ieee80211k bss_transition
	config_add_int wpa_group_rekey frag rts dtim_period pmf
	config_add_array 'maclist:list(macaddr)'
	config_add_boolean mumimo_dl mumimo_ul ofdma_dl ofdma_ul amsdu autoba uapsd
}

# ECR-v11-099: netifd-wireless.sh 的 dump 分支无条件调用 drv_<驱动>_init_vlan_config 与
# drv_<驱动>_init_station_config。本驱动不提供 vlan/station 专属键, 原实现每次 dump 都以
# "not found" 结束该 eval; 空实现使框架调用面完整, 通用 vlan/station 键仍由通用层声明。
drv_mtwifi_init_vlan_config() {
	return
}

drv_mtwifi_init_station_config() {
	return
}

drv_mtwifi_cleanup() {
	return
}

mtwifi_vif_ap_config() {
	local name="$1"
	local ifname=""
	local disabled=""

	json_select config
	json_get_var disabled disabled
	json_select ..

	[ "$disabled" = "1" ] && return

	json_get_var ifname $MTWIFI_CFG_IFNAME_KEY

	if [ -n "$ifname" ]; then
		logger -t "netifd-mtwifi" "add $ifname to vifidx $name"
		wireless_add_vif "$name" "$ifname"
	fi
}

mtwifi_vif_sta_config() {
	local name="$1"
	local ifname=""
	local disabled=""

	json_select config
	json_get_var disabled disabled
	json_select ..

	[ "$disabled" = "1" ] && return

	json_get_var ifname $MTWIFI_CFG_IFNAME_KEY

	if [ -n "$ifname" ]; then
		logger -t "netifd-mtwifi" "add $ifname to vifidx $name"
		wireless_add_vif "$name" "$ifname"
	fi
}

mtwifi_vif_ap_set_data() {
	local ifname=""

	if [ ! $AP_IDX -gt $MTWIFI_MAX_AP_IDX ]; then
		ifname="${MTWIFI_AP_IF_PREFIX}${AP_IDX}"
		AP_IDX=$((AP_IDX+1))
	fi

	json_add_string "$MTWIFI_CFG_IFNAME_KEY" "$ifname"
}

mtwifi_vif_sta_set_data() {
	local ifname=""
	local disabled=""

	if json_select config >/dev/null 2>&1; then
		json_get_var disabled disabled
		json_select ..
	fi

	# ECR-v11-070: 过滤禁用 sta, 避免其占用唯一 apcli 接口名而导致已启用的 sta 缺失接口名.
	if [ "$disabled" != "1" ] && [ ! $APCLI_IDX -gt $MTWIFI_MAX_APCLI_IDX ]; then
		ifname="${MTWIFI_APCLI_IF_PREFIX}${APCLI_IDX}"
		APCLI_IDX=$((APCLI_IDX+1))
	fi

	json_add_string "$MTWIFI_CFG_IFNAME_KEY" "$ifname"
}

drv_mtwifi_setup() {
	ubus -t 120 wait_for network.interface.lan

	local dev="$1"

	json_add_string device "$dev"

	lock $LOCK_FILE

	logger -t "netifd-mtwifi" "up: $dev"

	MTWIFI_AP_IF_PREFIX="$(l1util get $dev ext_ifname)"
	MTWIFI_APCLI_IF_PREFIX="$(l1util get $dev apcli_ifname)"

	AP_IDX=0
	for_each_interface ap mtwifi_vif_ap_set_data

	APCLI_IDX=0
	for_each_interface sta mtwifi_vif_sta_set_data

	# ECR-v11-070: json_dump 与 mtwifi_cfg 同处一条管道，退出码取最后一条命令。
	if ! json_dump | /sbin/mtwifi_cfg setup; then
		wireless_setup_failed "MTWIFI_CFG_SETUP_FAILED"
		lock -u "$LOCK_FILE"
		return 1
	fi

	for_each_interface ap mtwifi_vif_ap_config
	for_each_interface sta mtwifi_vif_sta_config

	wireless_set_up

	lock -u $LOCK_FILE
}

drv_mtwifi_teardown() {
	local dev="$1"

	lock $LOCK_FILE

	logger -t "netifd-mtwifi" "down: $dev"

	/sbin/mtwifi_cfg down "$dev"

	lock -u $LOCK_FILE
}

add_driver mtwifi
