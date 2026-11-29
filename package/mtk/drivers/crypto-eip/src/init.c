// SPDX-License-Identifier: GPL-2.0-or-later
/*
 * Copyright (C) 2023 MediaTek Inc.
 *
 * Author: Chris.Chou <chris.chou@mediatek.com>
 *         Ren-Ting Wang <ren-ting.wang@mediatek.com>
 */

/*
 * ECR 变更索引:
 * - ECR-v11-077: lookaside 形态下算法注册的失败不再被静默丢弃, 注册不完整即中止模块载入
 * - ECR-v11-080: PEC 初始化的返回值上传给载入路径, 失败时回退强制开时钟
 * - ECR-v11-081: lookaside 四环工作队列在模块卸载与载入失败时销毁
 * - ECR-v11-082: of_find_device_by_node 取得的 platform device 引用成对归还
 */

#include <linux/module.h>
#include <linux/netdevice.h>
#include <linux/of.h>
#include <linux/of_address.h>
#include <linux/of_platform.h>
#include <linux/crypto.h>
#include <linux/platform_device.h>
#include <crypto/internal/skcipher.h>
#include <crypto/internal/aead.h>
#include <crypto/internal/hash.h>
#include <net/dsa.h>

#include <mtk_eth_soc.h>

#if IS_ENABLED(CONFIG_NET_MEDIATEK_HNAT)
#include <mtk_hnat/hnat.h>
#include <net/netfilter/nf_flow_table.h>
#elif defined(CONFIG_CRYPTO_OFFLOAD_INLINE_FLOWBLOCK)
#include <mtk_ppe.h>
#endif

#include "crypto-eip/crypto-eip.h"
#include "crypto-eip/ddk-wrapper.h"

#if defined(CONFIG_CRYPTO_MTK_DDK_LOOKASIDE)
#include "crypto-eip/lookaside.h"
#endif

#include "crypto-eip/internal.h"
#include "crypto-eip/debugfs.h"

#include <pce/netsys.h>

#define DRIVER_AUTHOR	"Ren-Ting Wang <ren-ting.wang@mediatek.com, " \
			"Chris.Chou <chris.chou@mediatek.com"

struct mtk_crypto mcrypto;
struct device *crypto_dev;
struct mtk_crypto_priv *priv;

/* ECR-v11-082: of_find_device_by_node 取得的 device 引用. 成功路径留至模块卸载时
 * 归还, 使 crypto_dev 与 mcrypto.eth 在整个模块存活期内有引用保护; 失败路径由
 * mtk_crypto_eip_dts_deinit 归还.
 */
static struct platform_device *crypto_pdev_ref;
static struct platform_device *eth_pdev_ref;

#if defined(CONFIG_CRYPTO_MTK_DDK_LOOKASIDE)
static struct mtk_crypto_alg_template *mtk_crypto_algs[] = {
	&mtk_crypto_cbc_aes,
	&mtk_crypto_ecb_aes,
	&mtk_crypto_cfb_aes,
	&mtk_crypto_ofb_aes,
	&mtk_crypto_ctr_aes,
	&mtk_crypto_cbc_des,
	&mtk_crypto_ecb_des,
	&mtk_crypto_cbc_des3_ede,
	&mtk_crypto_ecb_des3_ede,
	&mtk_crypto_sha1,
	&mtk_crypto_hmac_sha1,
	&mtk_crypto_sha224,
	&mtk_crypto_hmac_sha224,
	&mtk_crypto_sha256,
	&mtk_crypto_hmac_sha256,
	&mtk_crypto_sha384,
	&mtk_crypto_hmac_sha384,
	&mtk_crypto_sha512,
	&mtk_crypto_hmac_sha512,
	&mtk_crypto_md5,
	&mtk_crypto_hmac_md5,
	&mtk_crypto_xcbcmac,
	&mtk_crypto_cmac,
	&mtk_crypto_hmac_sha1_cbc_aes,
	&mtk_crypto_hmac_sha224_cbc_aes,
	&mtk_crypto_hmac_sha256_cbc_aes,
	&mtk_crypto_hmac_sha384_cbc_aes,
	&mtk_crypto_hmac_sha512_cbc_aes,
	&mtk_crypto_hmac_md5_cbc_aes,
	&mtk_crypto_hmac_sha1_cbc_des3_ede,
	&mtk_crypto_hmac_sha224_cbc_des3_ede,
	&mtk_crypto_hmac_sha256_cbc_des3_ede,
	&mtk_crypto_hmac_sha384_cbc_des3_ede,
	&mtk_crypto_hmac_sha512_cbc_des3_ede,
	&mtk_crypto_hmac_md5_cbc_des3_ede,
	&mtk_crypto_hmac_sha1_cbc_des,
	&mtk_crypto_hmac_sha224_cbc_des,
	&mtk_crypto_hmac_sha256_cbc_des,
	&mtk_crypto_hmac_sha384_cbc_des,
	&mtk_crypto_hmac_sha512_cbc_des,
	//&mtk_crypto_hmac_sha1_ctr_aes, /* no testcase, todo */
	//&mtk_crypto_hmac_sha256_ctr_aes, /* no testcase, todo */
	&mtk_crypto_gcm,
	&mtk_crypto_rfc4106_gcm,
	&mtk_crypto_rfc4543_gcm,
	&mtk_crypto_rfc4309_ccm,
};

static int mtk_crypto_register_algorithms(struct mtk_crypto_priv *priv)
{
	int i;
	int j;
	int ret;

	for (i = 0; i < ARRAY_SIZE(mtk_crypto_algs); i++) {
		mtk_crypto_algs[i]->priv = priv;

		if (mtk_crypto_algs[i]->type == MTK_CRYPTO_ALG_TYPE_SKCIPHER)
			ret = crypto_register_skcipher(&mtk_crypto_algs[i]->alg.skcipher);
		else if (mtk_crypto_algs[i]->type == MTK_CRYPTO_ALG_TYPE_AEAD)
			ret = crypto_register_aead(&mtk_crypto_algs[i]->alg.aead);
		else
			ret = crypto_register_ahash(&mtk_crypto_algs[i]->alg.ahash);

		if (ret)
			goto fail;
	}

	return 0;

fail:
	for (j = 0; j < i; j++) {
		if (mtk_crypto_algs[j]->type == MTK_CRYPTO_ALG_TYPE_SKCIPHER)
			crypto_unregister_skcipher(&mtk_crypto_algs[j]->alg.skcipher);
		else if (mtk_crypto_algs[j]->type == MTK_CRYPTO_ALG_TYPE_AEAD)
			crypto_unregister_aead(&mtk_crypto_algs[j]->alg.aead);
		else
			crypto_unregister_ahash(&mtk_crypto_algs[j]->alg.ahash);
	}

	return ret;
}

static void mtk_crypto_unregister_algorithms(void)
{
	int i;

	for (i = 0; i < ARRAY_SIZE(mtk_crypto_algs); i++) {
		if (mtk_crypto_algs[i]->type == MTK_CRYPTO_ALG_TYPE_SKCIPHER)
			crypto_unregister_skcipher(&mtk_crypto_algs[i]->alg.skcipher);
		else if (mtk_crypto_algs[i]->type == MTK_CRYPTO_ALG_TYPE_AEAD)
			crypto_unregister_aead(&mtk_crypto_algs[i]->alg.aead);
		else
			crypto_unregister_ahash(&mtk_crypto_algs[i]->alg.ahash);
	}
}

static void mtk_crypto_lookaside_ring_release(int ring)
{
	cancel_work_sync(&priv->mtk_eip_ring[ring].work_data.work);
	destroy_workqueue(priv->mtk_eip_ring[ring].workqueue);
	priv->mtk_eip_ring[ring].workqueue = NULL;
}

/* ECR-v11-081: 工作队列必须先于 PEC 去初始化销毁. 内核的 destroy_workqueue
 * 会先排空已进入执行队列的工作再释放队列对象, 故在途请求得以完成后才关闭环.
 * cancel_work_sync 保证销毁开始后不再有新的请求进入处理函数.
 */
static void mtk_crypto_lookaside_data_exit(void)
{
	int i;

	if (!priv || !priv->mtk_eip_ring)
		return;

	for (i = PEC_MAX_INTERFACE_NUM - 1; i >= 0; i--) {
		if (!priv->mtk_eip_ring[i].workqueue)
			continue;

		mtk_crypto_lookaside_ring_release(i);
	}
}

static int __init mtk_crypto_lookaside_data_init(struct platform_device *pdev)
{
	struct device *dev = &pdev->dev;
	int created = 0;
	int i;
	int ret;

	priv = devm_kzalloc(dev, sizeof(*priv), GFP_KERNEL);
	if (!priv)
		return -ENOMEM;

	platform_set_drvdata(pdev, priv);

	priv->mtk_eip_ring = devm_kcalloc(dev, PEC_MAX_INTERFACE_NUM,
							sizeof(*priv->mtk_eip_ring), GFP_KERNEL);
	if (!priv->mtk_eip_ring)
		return -ENOMEM;

	for (i = 0; i < PEC_MAX_INTERFACE_NUM; i++) {
		char wq_name[17] = {0};
		char irq_name[6] = {0};
		int irq, cpu;

		// init workqueue for all rings
		priv->mtk_eip_ring[i].work_data.priv = priv;
		priv->mtk_eip_ring[i].work_data.ring = i;
		INIT_WORK(&priv->mtk_eip_ring[i].work_data.work, mtk_crypto_dequeue_work);

		if (snprintf(wq_name, 17, "mtk_crypto_work%d", i) >= 17) {
			ret = -EINVAL;
			goto err_rings;
		}
		priv->mtk_eip_ring[i].workqueue = create_singlethread_workqueue(wq_name);
		if (!priv->mtk_eip_ring[i].workqueue) {
			ret = -ENOMEM;
			goto err_rings;
		}
		created = i + 1;

		crypto_init_queue(&priv->mtk_eip_ring[i].queue, EIP197_DEFAULT_RING_SIZE);
		INIT_LIST_HEAD(&priv->mtk_eip_ring[i].list);

		spin_lock_init(&priv->mtk_eip_ring[i].ring_lock);
		spin_lock_init(&priv->mtk_eip_ring[i].queue_lock);

		// setup irq affinity
		if (snprintf(irq_name, 6, "ring%d", i) >= 6) {
			ret = -EINVAL;
			goto err_rings;
		}
		irq = platform_get_irq_byname(pdev,  irq_name);
		if (irq < 0) {
			ret = irq;
			goto err_rings;
		}

		cpu = cpumask_local_spread(i, NUMA_NO_NODE);
		irq_set_affinity_hint(irq, get_cpu_mask(cpu));
	}

	return 0;

err_rings:
	/* ECR-v11-081: 回退上界取已成功建立的环数. 命名检查失败与队列创建失败时
	 * 当前环尚未建立队列, 中断号检查失败时当前环的队列已建立.
	 */
	while (created)
		mtk_crypto_lookaside_ring_release(--created);

	return ret;
};

#endif /* CONFIG_CRYPTO_MTK_DDK_LOOKASIDE */

inline void crypto_eth_write(u32 reg, u32 val)
{
	writel(val, mcrypto.eth_base + reg);
}

static inline void crypto_eip_write(u32 reg, u32 val)
{
	writel(val, mcrypto.crypto_base + reg);
}

static inline void crypto_eip_set(u32 reg, u32 mask)
{
	setbits(mcrypto.crypto_base + reg, mask);
}

static inline void crypto_eip_clr(u32 reg, u32 mask)
{
	clrbits(mcrypto.crypto_base + reg, mask);
}

static inline void crypto_eip_rmw(u32 reg, u32 mask, u32 val)
{
	clrsetbits(mcrypto.crypto_base + reg, mask, val);
}

static inline u32 crypto_eip_read(u32 reg)
{
	return readl(mcrypto.crypto_base + reg);
}

#if IS_ENABLED(CONFIG_NET_MEDIATEK_HNAT) && defined(CONFIG_CRYPTO_OFFLOAD_INLINE)
static bool mtk_crypto_eip_offloadable(struct sk_buff *skb)
{
	/* TODO: check is esp */
	return true;
}
#endif // HNAT

u32 mtk_crypto_ppe_get_num(struct net_device *dev)
{
	struct mtk_mac *mac;
	struct dsa_port *dp;
#if IS_ENABLED(CONFIG_NET_MEDIATEK_HNAT)
	struct flow_offload_hw_path hw_path = { .dev = (struct net_device *) dev,
						.virt_dev = (struct net_device *) dev };

	if (dev->netdev_ops->ndo_flow_offload_check) {
		dev->netdev_ops->ndo_flow_offload_check(&hw_path);
		dev = hw_path.dev;
	}
#endif // HNAT

	if (mcrypto.ppe_num == 1)
		return PSE_PORT_PPE0;

#if KERNEL_VERSION(6, 7, 0) <= LINUX_VERSION_CODE
	if (dsa_user_dev_check(dev)) {
		dp = dsa_port_from_netdev(dev);
		if (IS_ERR(dp))
			return PSE_PORT_PPE0;

		dev = dp->cpu_dp->conduit;
	}
#else
	if (dsa_slave_dev_check(dev)) {
		dp = dsa_port_from_netdev(dev);
		if (IS_ERR(dp))
			return PSE_PORT_PPE0;

		dev = dp->cpu_dp->master;
	}
#endif

	mac = netdev_priv(dev);
	if (mac->id == MTK_GMAC2_ID)
		return PSE_PORT_PPE1;
	else if (mac->id == MTK_GMAC3_ID)
		return PSE_PORT_PPE2;
	else
		return PSE_PORT_PPE0;
}

#if defined(CONFIG_CRYPTO_OFFLOAD_INLINE)
static const struct xfrmdev_ops mtk_xfrmdev_ops = {
	.xdo_dev_state_add = mtk_xfrm_offload_state_add,
	.xdo_dev_state_delete = mtk_xfrm_offload_state_delete,
	.xdo_dev_state_free = mtk_xfrm_offload_state_free,
	.xdo_dev_offload_ok = mtk_xfrm_offload_ok,

	/* Not support at v5.4*/
	.xdo_dev_policy_add = mtk_xfrm_offload_policy_add,
	.xdo_dev_policy_delete = mtk_xfrm_offload_policy_delete,
	.xdo_dev_policy_free = mtk_xfrm_offload_policy_free,
};

void mtk_crypto_enable_ipsec_dev_features(struct net_device *dev)
{
	dev->xfrmdev_ops = &mtk_xfrmdev_ops;
	dev->features |= NETIF_F_HW_ESP;
	dev->hw_enc_features |= NETIF_F_HW_ESP;

	rtnl_lock();
	netdev_change_features(dev);
	rtnl_unlock();

	if (dev->features & NETIF_F_HW_ESP)
		CRYPTO_INFO("dev: %s, enable hw offload ipsec success\n", dev->name);
	else
		CRYPTO_INFO("dev: %s, enable hw offload ipsec failed\n", dev->name);
}

void mtk_crypto_disable_ipsec_dev_features(struct net_device *dev)
{
	dev->xfrmdev_ops = NULL;
	dev->features &= (~NETIF_F_HW_ESP);
	dev->hw_enc_features &= (~NETIF_F_HW_ESP);

	rtnl_lock();
	netdev_change_features(dev);
	rtnl_unlock();
}


static void mtk_crypto_xfrm_offload_deinit(struct mtk_eth *eth)
{
	struct net_device *dev;

#if IS_ENABLED(CONFIG_NET_MEDIATEK_HNAT)
	mtk_crypto_offloadable = NULL;
#elif defined(CONFIG_CRYPTO_OFFLOAD_INLINE_FLOWBLOCK)
	mtk_flow_offload_get_cdrt = NULL;
#endif // HNAT
	mtk_crypto_set_dec_secpath = NULL;
	/* wait for in-flight RX NAPI callers before module text goes away */
	synchronize_net();

	for_each_netdev(&init_net, dev)
		mtk_crypto_disable_ipsec_dev_features(dev);
}

static void mtk_crypto_xfrm_offload_init(struct mtk_eth *eth)
{
	struct net_device *dev;

	for_each_netdev(&init_net, dev)
		mtk_crypto_enable_ipsec_dev_features(dev);

#if IS_ENABLED(CONFIG_NET_MEDIATEK_HNAT)
	mtk_crypto_offloadable = mtk_crypto_eip_offloadable;
#elif defined(CONFIG_CRYPTO_OFFLOAD_INLINE_FLOWBLOCK)
	mtk_flow_offload_get_cdrt = mtk_crypto_xfrm_get_cdrt;
#endif // HNAT
	mtk_crypto_set_dec_secpath = mtk_crypto_decrypt_sec_path_setup;
}
#endif /* CONFIG_CRYPTO_OFFLOAD_INLINE */

static int __init mtk_crypto_eth_dts_init(struct platform_device *pdev)
{
	struct platform_device *eth_pdev;
	struct device_node *crypto_node;
	struct device_node *eth_node;
	struct resource res;
	int ret = 0;

	crypto_node = pdev->dev.of_node;

	eth_node = of_parse_phandle(crypto_node, "eth", 0);
	if (!eth_node)
		return -ENODEV;

	eth_pdev = of_find_device_by_node(eth_node);
	if (!eth_pdev) {
		ret = -ENODEV;
		goto out;
	}

	if (!eth_pdev->dev.driver) {
		ret = -EFAULT;
		goto put_dev;
	}

	if (of_address_to_resource(eth_node, 0, &res)) {
		ret = -ENXIO;
		goto put_dev;
	}

	mcrypto.eth_base = devm_ioremap(&pdev->dev,
					res.start, resource_size(&res));
	if (!mcrypto.eth_base) {
		ret = -ENOMEM;
		goto put_dev;
	}

	mcrypto.eth = platform_get_drvdata(eth_pdev);
	eth_pdev_ref = eth_pdev;

	return 0;

put_dev:
	put_device(&eth_pdev->dev);
out:
	of_node_put(eth_node);

	return ret;
}

static int __init mtk_crypto_ppe_num_dts_init(struct platform_device *pdev)
{
#if IS_ENABLED(CONFIG_NET_MEDIATEK_HNAT)
	struct device_node *hnat = NULL;
	u32 val = 0;
	int ret = 0;

	hnat = of_parse_phandle(pdev->dev.of_node, "hnat", 0);
	if (!hnat) {
		mcrypto.ppe_num = 1;
		return 0;
	}

	ret = of_property_read_u32(hnat, "mtketh-ppe-num", &val);
	if (ret)
		mcrypto.ppe_num = 1;
	else
		mcrypto.ppe_num = val;

	of_node_put(hnat);
#elif defined(CONFIG_CRYPTO_OFFLOAD_INLINE_FLOWBLOCK)
	mcrypto.ppe_num = mcrypto.eth->soc->ppe_num;
#endif

	return 0;
}

/* ECR-v11-082: 归还 of_find_device_by_node 取得的 device 引用. 与
 * mtk_crypto_eip_dts_init 的成功路径成对: 失败路径由 dts_init 的错误出口调用,
 * 成功路径由 mtk_crypto_eip_exit 调用.
 * devm_ioremap 与 devm_platform_ioremap_resource 的映射归平台设备所有, 不在此释放:
 * put_device 只减一份引用, 不触发 device_release.
 * 工作队列的销毁由调用方按逆序自行安排, 不在此函数内隐式完成.
 */
static void mtk_crypto_eip_dts_deinit(void)
{
	if (eth_pdev_ref) {
		put_device(&eth_pdev_ref->dev);
		eth_pdev_ref = NULL;
	}

	if (crypto_pdev_ref) {
		put_device(&crypto_pdev_ref->dev);
		crypto_pdev_ref = NULL;
	}

	crypto_dev = NULL;
}

static int __init mtk_crypto_eip_dts_init(void)
{
	struct platform_device *crypto_pdev;
	struct device_node *crypto_node;
	int ret;

	crypto_node = of_find_compatible_node(NULL, NULL, HWPAL_PLATFORM_DEVICE_NAME);
	if (!crypto_node)
		return -ENODEV;

	crypto_pdev = of_find_device_by_node(crypto_node);
	of_node_put(crypto_node);
	if (!crypto_pdev)
		return -ENODEV;

	/* 引用一经取得即登记, 使 mtk_crypto_eip_dts_deinit 成为唯一归还点 */
	crypto_pdev_ref = crypto_pdev;

	/* check crypto platform device is ready */
	if (!crypto_pdev->dev.driver) {
		ret = -EFAULT;
		goto err_dts;
	}

	crypto_dev = &crypto_pdev->dev;

	mcrypto.crypto_base = devm_platform_ioremap_resource(crypto_pdev, 0);
	if (IS_ERR(mcrypto.crypto_base)) {
		CRYPTO_ERR("Failed to get resource, please remove all ddk drivers\n");
		ret = -ENOMEM;
		goto err_dts;
	}

	ret = mtk_crypto_eth_dts_init(crypto_pdev);
	if (ret)
		goto err_dts;

	ret = mtk_crypto_ppe_num_dts_init(crypto_pdev);
	if (ret)
		goto err_dts;

#if defined(CONFIG_CRYPTO_MTK_DDK_LOOKASIDE)
	ret = mtk_crypto_lookaside_data_init(crypto_pdev);
	if (ret)
		goto err_dts;
#endif /* CONFIG_CRYPTO_MTK_DDK_LOOKASIDE */

	return 0;

err_dts:
	mtk_crypto_eip_dts_deinit();

	return ret;
}

/* ECR-v11-080: mtk_ddk_pec_init 的返回值上传给 mtk_crypto_eip_init, 使 PEC 初始化
 * 失败时模块载入失败而不是以成功状态留在内核里. 内核在 init 返回负值时走
 * free_module 而不调用 module_exit, 故这条失败路径必须在本函数内回退强制开时钟.
 */
static int __init mtk_crypto_eip_hw_init(void)
{
	int ret;

	crypto_eip_write(EIP197_FORCE_CLK_ON, 0xffffffff);

	crypto_eip_write(EIP197_FORCE_CLK_ON2, 0xffffffff);

	/* TODO: adjust AXI burst? */

	ret = mtk_ddk_pec_init();
	if (ret) {
		CRYPTO_ERR("crypto-eip pec init failed: %d\n", ret);
		crypto_eip_write(EIP197_FORCE_CLK_ON, 0);
		crypto_eip_write(EIP197_FORCE_CLK_ON2, 0);
		return ret;
	}

	return 0;
}

static void __exit mtk_crypto_eip_hw_deinit(void)
{
	mtk_ddk_pec_deinit();

	crypto_eip_write(EIP197_FORCE_CLK_ON, 0);

	crypto_eip_write(EIP197_FORCE_CLK_ON2, 0);
}

static int __init mtk_crypto_eip_init(void)
{
	int ret;

	ret = mtk_crypto_eip_dts_init();
	if (ret) {
		CRYPTO_ERR("crypto-eip dts init failed: %d\n", ret);
		return ret;
	}

	ret = mtk_crypto_eip_hw_init();
	if (ret) {
		CRYPTO_ERR("crypto-eip hw init failed: %d\n", ret);
#if defined(CONFIG_CRYPTO_MTK_DDK_LOOKASIDE)
		mtk_crypto_lookaside_data_exit();
#endif /* CONFIG_CRYPTO_MTK_DDK_LOOKASIDE */
		mtk_crypto_eip_dts_deinit();
		return ret;
	}

	ret = mtk_crypto_register_nf_hooks();
	if (ret)
		CRYPTO_ERR("crypto-eip register hook failed: %d\n", ret);

#if defined(CONFIG_CRYPTO_OFFLOAD_INLINE)
	mtk_crypto_xfrm_offload_init(mcrypto.eth);
#endif /* CONFIG_CRYPTO_OFFLOAD_INLINE */
	mtk_crypto_debugfs_init();

#if defined(CONFIG_CRYPTO_MTK_DDK_LOOKASIDE)
	/* ECR-v11-077: 算法注册失败必须让模块载入失败. 该函数在任一算法注册失败时
	 * 已回滚先前注册项并返回错误码; 丢弃返回值会让部分算法未注册的模块以成功
	 * 状态留在内核里, 用户态看到 crypto-eip 就绪而实际加速面缺失.
	 */
	ret = mtk_crypto_register_algorithms(priv);
	if (ret) {
		CRYPTO_ERR("crypto-eip register algorithms failed: %d\n", ret);
		goto err_algs;
	}
#endif /* CONFIG_CRYPTO_MTK_DDK_LOOKASIDE */

#if defined(CONFIG_MTK_TOPS_CAPWAP_DTLS)
	mtk_dtls_capwap_init();
#endif

	CRYPTO_INFO("crypto-eip init done\n");

	/* ECR-v11-044 的既定形态: nf 钩子注册失败只记录不阻断载入, 因此这里固定返回 0,
	 * 不把 mtk_crypto_register_nf_hooks 的返回值上传. 会阻断载入的只有算法注册失败,
	 * 它走上面的 err_algs 路径.
	 */
	return 0;

#if defined(CONFIG_CRYPTO_MTK_DDK_LOOKASIDE)
err_algs:
	/* ECR-v11-077: 内核在 init 返回负值时走 free_module 而不调用 module_exit,
	 * 因此这条失败路径必须自行按 exit 的逆序回退已就位的资源, 否则 debugfs 目录、
	 * 已注册的 nf 钩子与 EIP197 的强制开时钟会留在内核里.
	 * 顺序与 mtk_crypto_eip_exit 相反: 算法注册未完成, 故不调用 unregister_algorithms.
	 * ECR-v11-081: 工作队列先于 PEC 去初始化销毁; ECR-v11-082: device 引用最后归还.
	 */
	mtk_crypto_debugfs_exit();
#if defined(CONFIG_CRYPTO_OFFLOAD_INLINE)
	mtk_crypto_xfrm_offload_deinit(mcrypto.eth);
#endif /* CONFIG_CRYPTO_OFFLOAD_INLINE */
	mtk_crypto_unregister_nf_hooks();
	mtk_crypto_lookaside_data_exit();
	mtk_crypto_eip_hw_deinit();
	mtk_crypto_eip_dts_deinit();

	return ret;
#endif /* CONFIG_CRYPTO_MTK_DDK_LOOKASIDE */
}

static void __exit mtk_crypto_eip_exit(void)
{
	/* TODO: deactivate all tunnel */
#if defined(CONFIG_MTK_TOPS_CAPWAP_DTLS)
	mtk_dtls_capwap_deinit();
#endif

#if defined(CONFIG_CRYPTO_MTK_DDK_LOOKASIDE)
	mtk_crypto_unregister_algorithms();
	/* ECR-v11-081: 算法已注销, 不再有新的请求进入队列; 队列必须在 PEC 去初始化
	 * 之前销毁, 否则在途请求会访问已去初始化的环.
	 */
	mtk_crypto_lookaside_data_exit();
#endif /* CONFIG_CRYPTO_MTK_DDK_LOOKASIDE */

	mtk_crypto_debugfs_exit();
#if defined(CONFIG_CRYPTO_OFFLOAD_INLINE)
	mtk_crypto_xfrm_offload_deinit(mcrypto.eth);
#endif /* CONFIG_CRYPTO_OFFLOAD_INLINE */

	mtk_crypto_unregister_nf_hooks();
	mtk_crypto_eip_hw_deinit();

	/* ECR-v11-082: 归还两个 platform device 的引用. 这一步必须留在最后: 前面各步
	 * 仍会读 crypto_dev 与 mcrypto.eth.
	 */
	mtk_crypto_eip_dts_deinit();
}

module_init(mtk_crypto_eip_init);
module_exit(mtk_crypto_eip_exit);

MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("MediaTek Crypto EIP Control Driver");
MODULE_AUTHOR(DRIVER_AUTHOR);
#if (LINUX_VERSION_CODE >= KERNEL_VERSION(5, 12, 0))
MODULE_IMPORT_NS(CRYPTO_INTERNAL);
#endif
