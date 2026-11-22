// SPDX-License-Identifier: GPL-2.0-or-later
/*
 * Copyright (C) 2023 MediaTek Inc.
 *
 * Author: Chris.Chou <chris.chou@mediatek.com>
 */

/*
 * ECR 变更索引:
 * - ECR-v11-044: nf 钩子注册与注销按 CONFIG_CRYPTO_OFFLOAD_INLINE 与 CONFIG_NET_MEDIATEK_HNAT 双条件门控（旧号 ECR-v10-064）
 */

#include <linux/netfilter.h>
#include <linux/netfilter_ipv4.h>

#include "crypto-eip/crypto-eip.h"

#include <pce/cdrt.h>

#if IS_ENABLED(CONFIG_NET_MEDIATEK_HNAT)
#include <mtk_hnat/hnat.h>
#include <mtk_hnat/nf_hnat_mtk.h>
#endif // HNAT

#if defined(CONFIG_CRYPTO_OFFLOAD_INLINE) && IS_ENABLED(CONFIG_NET_MEDIATEK_HNAT)
static unsigned int
mtk_crypto_nf_pre_routing(void *priv, struct sk_buff *skb,
			  const struct nf_hook_state *state)
{
	struct xfrm_params_list *xfrm_params_list;
	struct mtk_xfrm_params *xfrm_params;

	if (!skb)
		return NF_DROP;

	if (!is_magic_tag_valid(skb))
		return NF_ACCEPT;

	if (skb_hnat_cdrt(skb)) {
		xfrm_params_list = mtk_xfrm_params_list_get();
		spin_lock_bh(&xfrm_params_list->lock);
		list_for_each_entry(xfrm_params, &xfrm_params_list->list, node) {
			if (skb_hnat_cdrt(skb) == xfrm_params->cdrt->idx) {
				atomic64_add(skb->len, &xfrm_params->bytes);
				atomic64_inc(&xfrm_params->packets);
				break;
			}
		}
		spin_unlock_bh(&xfrm_params_list->lock);
	}
	return NF_ACCEPT;
}

static struct nf_hook_ops mtk_crypto_nf_ops[] __read_mostly = {
	{
		.hook = mtk_crypto_nf_pre_routing,
		.pf = NFPROTO_IPV4,
		.hooknum = NF_INET_PRE_ROUTING,
		.priority = NF_IP_PRI_FIRST + 1,
	},
	{
		.hook = mtk_crypto_nf_pre_routing,
		.pf = NFPROTO_IPV6,
		.hooknum = NF_INET_PRE_ROUTING,
		.priority = NF_IP_PRI_FIRST + 1,
	},
};
#endif /* CONFIG_CRYPTO_OFFLOAD_INLINE && CONFIG_NET_MEDIATEK_HNAT */

int mtk_crypto_register_nf_hooks(void)
{
#if defined(CONFIG_CRYPTO_OFFLOAD_INLINE) && IS_ENABLED(CONFIG_NET_MEDIATEK_HNAT)
	/* ECR-v11-044: 与钩子实质逻辑的条件同源. 条件不成立时函数体只剩
	 * "return NF_ACCEPT", 注册它等于在 IPv4/IPv6 的 PRE_ROUTING 上各挂一次
	 * 空调用, lookaside 构建下没有收益, 因此不注册. */
	return nf_register_net_hooks(&init_net, mtk_crypto_nf_ops, ARRAY_SIZE(mtk_crypto_nf_ops));
#else
	return 0;
#endif
}

void mtk_crypto_unregister_nf_hooks(void)
{
#if defined(CONFIG_CRYPTO_OFFLOAD_INLINE) && IS_ENABLED(CONFIG_NET_MEDIATEK_HNAT)
	nf_unregister_net_hooks(&init_net, mtk_crypto_nf_ops, ARRAY_SIZE(mtk_crypto_nf_ops));
#endif
}
