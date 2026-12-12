/* SPDX-License-Identifier: GPL-2.0 OR BSD-3-Clause */
/* Copyright (C) 2024 MediaTek Inc. */

/*
 * ECR 变更索引:
 * - ECR-v11-086: 补 ndo_siocdevprivate 转发. 内核自 5.15 起把私有 ioctl 从
 *   ndo_do_ioctl 迁到 ndo_siocdevprivate, 6.6 内核仅在 ARPHRD_IEEE802154 上仍走
 *   ndo_do_ioctl; 本模块只注册 ndo_do_ioctl, 用户态 iwpriv set 到 SIOCDEVPRIVATE
 *   段时内核走 dev_siocdevprivate 并因该回调缺失返回 -EOPNOTSUPP.
 * - ECR-v11-100: 旧 WEXT 入口恢复, 白名单命令经 MT_IO_RAW_IOCTL 转调; show 经 MT_IO_SHOW 转调,
 *   并在 osal 层要求 CAP_NET_ADMIN.
 */

#include <linux/kernel.h>
#include <linux/capability.h>
#include <linux/version.h>
#include <linux/module.h>
#include <linux/errno.h>
#include <linux/rcupdate.h>
#include <linux/types.h>
#include <linux/timekeeping.h>
#include <net/cfg80211.h>
#include <linux/skbuff.h>
#include <linux/debugfs.h>
#include <linux/idr.h>
#include <linux/device.h>
#include <linux/firmware.h>
#include <linux/cpu.h>
#include <linux/cpumask.h>
#include <linux/if_arp.h>
#include <linux/wireless.h>

#define SUBMODULE "mt_osal_wifi"
#include <mt_osal_debug.h>
#include <mt_osal_wifi.h>
#include <mt_osal_net.h>
#include <mt_osal_iw_ext.h>
#include <mt_osal_module.h>

#define MT_INT_APCLI	0x0400

/* ECR-v11-100: 白名单转调; 全量转调会让 SIOCSIWESSID 等未实现命令假成功 */
static int mt_os_wifi_ioctl_is_raw_cmd(int cmd)
{
	switch (cmd) {
	case SIOCGIWRANGE:
	case RT_PRIV_IOCTL:
	case MT_PRIV_IOCTL_EXT:
	case MT_PRIV_IOCTL_PHY_STATE:
	case MT_PRIV_IOCTL_GSITESURVEY:
#if (KERNEL_VERSION(6, 5, 0) <= LINUX_VERSION_CODE)
	case MT_PRIV_IOCTL_QUERY_BATABLE:
	case MT_PRIV_IOCTL_STATISTICS:
#endif
	case MT_PRIV_IOCTL_RX_STATISTICS:
	case MT_PRIV_IOCTL_SET_WSCOOB:
#if (KERNEL_VERSION(6, 5, 0) <= LINUX_VERSION_CODE)
	case 0x8BED: /* ECR-v11-100: iwinfo 的 GSITESURVEY 旧号 */
	case 0x8BFF: /* ECR-v11-100: iwinfo 的 GET_MAC_TABLE_STRUCT 旧号 */
#endif
		return 1;
	default:
		return 0;
	}
}

int mt_os_wifi_ioctl(struct net_device *net_dev, struct ifreq *rq, int cmd)
{
	struct iwreq *wrqin = (struct iwreq *)rq;
	int status = 0;
	struct mt_os_wifi_ioctl_cmd_cfg IoctlConfig, *pIoctlConfig = &IoctlConfig;
	struct mt_net_dev_priv *priv_info = NULL;
	struct iw_point *erq;

	priv_info = (struct mt_net_dev_priv *)netdev_priv((struct net_device *)net_dev);
	if (!priv_info)
		return -ENETDOWN;
	if (!priv_info->ioctl)
		return -ENETDOWN;
	memset(&IoctlConfig, 0, sizeof(IoctlConfig));
	pIoctlConfig->data = NULL;
	pIoctlConfig->status = 0;
	pIoctlConfig->net_dev = net_dev;
	pIoctlConfig->priv_flags = mt_os_net_dev_get_priv_flags(net_dev);
	pIoctlConfig->cmd = cmd;
	pIoctlConfig->subcmd = 0;
	pIoctlConfig->name = net_dev->name;
	pIoctlConfig->s_int_val = 0;
	switch(cmd) {
	case SIOCGIWNAME:
		pIoctlConfig->data = wrqin->u.name;
		pIoctlConfig->data_len = sizeof(wrqin->u.name);
		pIoctlConfig->cmd = MT_IO_GET_NAME;
		status = priv_info->ioctl((void *)net_dev, pIoctlConfig);
		break;
	case SIOCGIFHWADDR:
		pIoctlConfig->data = wrqin->u.name;
		pIoctlConfig->data_len = sizeof(wrqin->u.name);
		pIoctlConfig->cmd = MT_IO_GET_IF_HW_ADDR;
		status = priv_info->ioctl((void *)net_dev, pIoctlConfig);
		break;
	case SIOCGIWESSID:
		erq = &wrqin->u.essid;
		pIoctlConfig->cmd = MT_IO_GET_ESSID;
		status = priv_info->ioctl((void *)net_dev, pIoctlConfig);
		if (status)
			break;
		erq->length = pIoctlConfig->data_len;
		erq->flags = 1;
		if (erq->pointer && erq->length) {
			if (copy_to_user(
				erq->pointer, pIoctlConfig->data, erq->length))
				status = -EFAULT;
		}
		break;
	case SIOCGIWFREQ:
		pIoctlConfig->cmd = MT_IO_GET_FREQ;
		status = priv_info->ioctl((void *)net_dev, pIoctlConfig);
		if (status)
			break;
		wrqin->u.freq.m = pIoctlConfig->s_int_val;
		wrqin->u.freq.e = 0;
		wrqin->u.freq.i = 0;
		break;
	case SIOCGIWRATE:
		pIoctlConfig->cmd = MT_IO_GET_RATE;
		status = priv_info->ioctl((void *)net_dev, pIoctlConfig);
		if (status)
			break;
		wrqin->u.bitrate.value = pIoctlConfig->u_long_val;
		wrqin->u.bitrate.disabled = 0;
		break;
	case SIOCGIWAP:
		pIoctlConfig->cmd = MT_IO_GET_AP;
		status = priv_info->ioctl((void *)net_dev, pIoctlConfig);
		if (status)
			break;
		wrqin->u.ap_addr.sa_family = ARPHRD_ETHER;
		if (pIoctlConfig->data)
			memcpy(wrqin->u.ap_addr.sa_data, pIoctlConfig->data, ETH_ALEN);
		else
			memset(wrqin->u.ap_addr.sa_data, 0, ETH_ALEN);
		break;
	case SIOCGIWMODE:
		if (mt_os_net_dev_get_priv_flags(net_dev) == MT_INT_APCLI)
			wrqin->u.mode = IW_MODE_INFRA;		/* ApCli Mode. */
		else
			wrqin->u.mode = IW_MODE_MASTER;		/* AP Mode. */
		break;
	case SIOCGIWTXPOW:
		pIoctlConfig->cmd = MT_IO_GET_TXPOW;
		status = priv_info->ioctl((void *)net_dev, pIoctlConfig);
		if (status)
			break;
		wrqin->u.txpower.value = pIoctlConfig->s_int_val;
		wrqin->u.txpower.disabled = 0;/* Disable the feature */
		wrqin->u.txpower.flags = 0;/* dBm */
		wrqin->u.txpower.fixed = 0;/* Hardware should not use auto select */
		break;
	case SIOCGIWPRIV:
		status = mt_os_get_priv_tab(wrqin);
		break;
	case MT_PRIV_IOCTL_SET:
		pIoctlConfig->cmd = MT_IO_SET_PRIV;
		pIoctlConfig->subcmd = wrqin->u.data.flags;
#if (KERNEL_VERSION(5, 0, 0) > LINUX_VERSION_CODE)
		if (access_ok(VERIFY_READ, wrqin->u.data.pointer, wrqin->u.data.length) == true)
#else
		if (access_ok(wrqin->u.data.pointer, wrqin->u.data.length) == true)
#endif
		{
			pIoctlConfig->data_len = wrqin->u.data.length;
			if (wrqin->u.data.length) {
				pIoctlConfig->data = kmalloc(wrqin->u.data.length + 1, GFP_ATOMIC);
				if (pIoctlConfig->data) {
					if (copy_from_user(
						pIoctlConfig->data,
						wrqin->u.data.pointer,
						wrqin->u.data.length)) {
						kfree(pIoctlConfig->data);
						return -EFAULT;
					}
				} else
					return -ENOMEM;
			}
			else
				pIoctlConfig->data = NULL;
			status = priv_info->ioctl((void *)net_dev, pIoctlConfig);
		}
		if (status) {
			kfree(pIoctlConfig->data);
			break;
		}
		if (wrqin->u.data.length != pIoctlConfig->data_len)
			wrqin->u.data.length = pIoctlConfig->data_len;
		kfree(pIoctlConfig->data);
		break;
	case MT_PRIV_IOCTL_SHOW:
		/* ECR-v11-100: 旧 show 入口, 参数为整段子命令字符串, 复制到内核缓冲后交给功能层;
		 * show 的奇数命令号不受 wext_permission_check 的 CAP_NET_ADMIN 约束,
		 * 故在此显式要求管理权限, 避免本地非特权进程进入展示函数 */
		if (!capable(CAP_NET_ADMIN)) {
			status = -EPERM;
			break;
		}
		pIoctlConfig->cmd = MT_IO_SHOW;
		pIoctlConfig->subcmd = 0;
#if (KERNEL_VERSION(5, 0, 0) > LINUX_VERSION_CODE)
		if (access_ok(VERIFY_READ, wrqin->u.data.pointer, wrqin->u.data.length) == true)
#else
		if (access_ok(wrqin->u.data.pointer, wrqin->u.data.length) == true)
#endif
		{
			pIoctlConfig->data_len = wrqin->u.data.length;
			if (!wrqin->u.data.length) {
				status = -EINVAL;
				break;
			}
			/* ECR-v11-100: iwpriv 的私有命令缓冲为 4096 字节, 超过该长度的请求不受理,
			 * 以免非特权用户经直接 ioctl 提交超大长度触发大块内存分配. */
			if (wrqin->u.data.length > 4096) {
				status = -EINVAL;
				break;
			}
			pIoctlConfig->data = kmalloc(wrqin->u.data.length + 1, GFP_ATOMIC);
			if (!pIoctlConfig->data) {
				status = -ENOMEM;
				break;
			}
			if (copy_from_user(pIoctlConfig->data, wrqin->u.data.pointer,
					   wrqin->u.data.length)) {
				kfree(pIoctlConfig->data);
				status = -EFAULT;
				break;
			}
			status = priv_info->ioctl((void *)net_dev, pIoctlConfig);
		} else {
			status = -EFAULT;
		}
		kfree(pIoctlConfig->data);
		break;
	default:
		if (mt_os_wifi_ioctl_is_raw_cmd(cmd)) {
			pIoctlConfig->cmd = MT_IO_RAW_IOCTL;
			pIoctlConfig->data = rq;
			pIoctlConfig->s_int_val = cmd;
			status = priv_info->ioctl((void *)net_dev, pIoctlConfig);
		} else {
			status = -EOPNOTSUPP;
		}
		break;
	}

	return status;
}
EXPORT_SYMBOL(mt_os_wifi_ioctl);

#if (KERNEL_VERSION(5, 15, 0) <= LINUX_VERSION_CODE)
/*
 * ECR-v11-086: ndo_siocdevprivate 的转发层.
 * 内核 dev_siocdevprivate 把用户态的 ifr_data 作为独立参数 data 传入, 而
 * mt_os_wifi_ioctl 的实现体从 ifr->ifr_data (与 struct iwreq 的 u.data.pointer
 * 同址) 取指针. 两者的值在内核 dev_ioctl 的调用路径上相同, 此处仍显式写回,
 * 以便 compat 调用等 ifr 内容与 data 不一致的分支也能取到正确指针.
 */
int mt_os_wifi_ioctl_siocdevprivate(struct net_device *net_dev,
	struct ifreq *ifr, void __user *data, int cmd)
{
	ifr->ifr_data = (char __user *)data;
	return mt_os_wifi_ioctl(net_dev, ifr, cmd);
}
EXPORT_SYMBOL(mt_os_wifi_ioctl_siocdevprivate);
#endif /* KERNEL_VERSION(5, 15, 0) */

DECLARE_SUB_MODULE_INIT(mt_osal_wifi_init)
{
	MT_DEBUG_TRACE("loaded");

	return 0;
}
sub_module_init(mt_osal_wifi_init);

DECLARE_SUB_MODULE_EXIT(mt_osal_wifi_exit)
{
	MT_DEBUG_TRACE("unloaded");
}
sub_module_exit(mt_osal_wifi_exit);
