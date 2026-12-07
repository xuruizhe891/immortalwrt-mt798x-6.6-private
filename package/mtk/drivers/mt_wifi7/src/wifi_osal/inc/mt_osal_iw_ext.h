/* SPDX-License-Identifier: GPL-2.0 OR BSD-3-Clause */
/* Copyright (C) 2024 MediaTek Inc. */

/*
 * ECR 变更索引:
 * - ECR-v11-100: 6.6 私有 ioctl 枚举与驱动 rt_os.h 同序同号; show 宏使用 WEXT 私有段号
 */

#ifndef __MT_OSAL_WIRELESS_EXT_H_
#define __MT_OSAL_WIRELESS_EXT_H_

#include <linux/version.h>
#include <linux/wireless.h>

/* ECR-v11-100: 与驱动 kvr_def.h 同值的 WEXT 私有命令号 */
#ifndef RT_PRIV_IOCTL
#define RT_PRIV_IOCTL			(SIOCIWFIRSTPRIV + 0x01)
#endif

#if (KERNEL_VERSION(6, 5, 0) > LINUX_VERSION_CODE)
#define MT_PRIV_IOCTL_SET		(SIOCIWFIRSTPRIV + 0x02)
#define MT_PRIV_IOCTL_STATISTICS	(SIOCIWFIRSTPRIV + 0x09)
#define MT_PRIV_IOCTL_GSITESURVEY	(SIOCIWFIRSTPRIV + 0x0D)
#define MT_PRIV_IOCTL_QUERY_BATABLE	(SIOCIWFIRSTPRIV + 0x16)
#define MT_PRIV_IOCTL_RX_STATISTICS	(SIOCIWFIRSTPRIV + 0x1B)
#define MT_PRIV_IOCTL_GET_DRIVER_INFO	(SIOCIWFIRSTPRIV + 0x1D)
#define MT_PRIV_IOCTL_PHY_STATE		(SIOCIWFIRSTPRIV + 0x21)
#define MT_PRIV_IOCTL_EXT		(SIOCIWFIRSTPRIV + 0x0E)
#define MT_PRIV_IOCTL_SET_WSCOOB	(SIOCIWFIRSTPRIV + 0x19)

#else
/*
 * ECR-v11-100: 与驱动 rt_os.h 的 6.6 私有 ioctl 枚举同序同号;
 * 改一处须同步另一处.
 */
enum {
	MT_PRIV_IOCTL_SET = SIOCDEVPRIVATE,
	MT_PRIV_IOCTL_PHY_STATE,
	MT_PRIV_IOCTL_GSITESURVEY,
	MT_PRIV_IOCTL_GET_DRIVER_INFO,
	MT_PRIV_IOCTL_E2P,
	MT_PRIV_IOCTL_MAC,
	MT_PRIV_IOCTL_RF,
	MT_PRIV_IOCTL_QUERY_BATABLE,
	MT_PRIV_IOCTL_STATISTICS,
	MT_PRIV_IOCTL_RD,
	MT_PRIV_IOCTL_RX_STATISTICS,
	MT_PRIV_IOCTL_TESTENGINE,
	MT_PRIV_IOCTL_EXT,
	MT_PRIV_IOCTL_ATE,
	MT_PRIV_IOCTL_WSC_PROFILE,
	MT_PRIV_IOCTL_SET_WSCOOB,
	MT_PRIV_IOCTL_STA_SHOW,
	MT_PRIV_IOCTL_SUBCMD_SHOW,
};

#endif

/* ECR-v11-100: 旧 WEXT 私有段的 show 命令, 与驱动 rt_os.h 的 RTPRIV_IOCTL_SHOW 同值 */
#define MT_PRIV_IOCTL_SHOW		(SIOCIWFIRSTPRIV + 0x11)

struct mt_os_iw_stats {
	void *stats;		/* point to pAd->iw_stats */
	unsigned char qual;
	unsigned char level;
	unsigned char noise;
	unsigned char updated;
};

void mt_os_iw_reg_handlers(struct net_device *net_dev);
int mt_os_get_priv_tab(void *wrqin_);

#endif /* __MT_OSAL_WIRELESS_EXT_H_ */
