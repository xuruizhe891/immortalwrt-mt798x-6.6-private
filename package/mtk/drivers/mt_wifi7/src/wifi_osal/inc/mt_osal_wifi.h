/* SPDX-License-Identifier: GPL-2.0 OR BSD-3-Clause */
/* Copyright (C) 2024 MediaTek Inc. */

/*
 * ECR 变更索引:
 * - ECR-v11-086: 私有 ioctl 在 ndo_siocdevprivate 入口上的转发层
 * - ECR-v11-100: 旧 WEXT 入口恢复, 白名单命令经 MT_IO_RAW_IOCTL 转调; show 走 MT_IO_SHOW
 */

#ifndef __MT_OSAL_WIFI_H_
#define __MT_OSAL_WIFI_H_

#include <linux/version.h>

#define MAX_CMD_DATA_LEN 2048

enum mt_io_cmd {
	/* GET CMD */
	MT_IO_GET_NAME,
	MT_IO_GET_IF_HW_ADDR,
	MT_IO_GET_ESSID,
	MT_IO_GET_FREQ,
	MT_IO_GET_RATE,
	MT_IO_GET_AP,
	MT_IO_GET_TXPOW,
	MT_IO_GET_IW_STATS,
	MT_IO_GET_ETHER_STATS,
	MT_IO_GET_END, /* Please add new get cmd above MT_IO_GET_END. */
	/* SET CMD */
	MT_IO_SET_PRIV,
	/* CFG80211 */
	MT_IO_CFG80211_INIT,
	MT_IO_CFG80211_VNDR,
	MT_IO_CSI_DOIT,
	MT_IO_PROC,
	MT_IO_CFG80211_OPS,
	MT_IO_DIAG,
	MT_IO_CMM_GENL,
	/* ECR-v11-100: 两模块共享的命令号, 只追加, 不改既有值 */
	MT_IO_RAW_IOCTL,
	/* ECR-v11-100: 旧 show 入口的命令分发 */
	MT_IO_SHOW
};

struct mt_os_wifi_ioctl_cmd_cfg {
	void *net_dev;
	void *data;
	unsigned int data_len;
	int priv_flags;
	enum mt_io_cmd cmd;
	unsigned short subcmd;
	unsigned short subid;
	char *name;
	int status;
	signed int s_int_val;
	unsigned long u_long_val;
};

int mt_os_wifi_ioctl(struct net_device *net_dev, struct ifreq *rq, int cmd);

#if (KERNEL_VERSION(5, 15, 0) <= LINUX_VERSION_CODE)
/*
 * ECR-v11-086: 内核自 5.15 起新增 ndo_siocdevprivate, 并把 SIOCDEVPRIVATE 段的
 * 私有 ioctl 交给它; 6.6 内核只在 ARPHRD_IEEE802154 上仍走 ndo_do_ioctl. 本函数
 * 是该回调的转发层, 把内核传入的 data 指针放回 ifr->ifr_data 后转调
 * mt_os_wifi_ioctl, 使实现体不必区分两个回调入口.
 */
int mt_os_wifi_ioctl_siocdevprivate(struct net_device *net_dev,
	struct ifreq *ifr, void __user *data, int cmd);
#endif /* KERNEL_VERSION(5, 15, 0) */

#endif /* __MT_OSAL_WIFI_H_ */
