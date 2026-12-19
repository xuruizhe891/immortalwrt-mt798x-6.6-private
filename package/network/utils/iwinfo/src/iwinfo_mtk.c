/*
 * ECR 变更索引:
 * - ECR-v11-102: 设备名按网络接口存在性、ra/apcli 前缀与长度校验解析, 释放 uci 上下文前复制 phy 与 band 缓冲, ifreq 清零;
 *   扫描触发改为 fork 加 execlp 不经过 shell, scanlist 按驱动列宽与表头 Security 间距解析并校验 Total、行长度、容量与 SSID 长度,
 *   按频率表填 band 与 mhz、按 Rssi_Quality 反推 signal, ExtCH 与 MaxBW 只填 HT 20/40;
 *   安全字段过滤与映射包含 SAE; freqlist 条目初始化 band 与 flags 并截断到调用方缓冲;
 *   hwmodelist/htmodelist 的 5G 能力位图包含 N、HT20 与 HT40, freqlist 回退分支支持 6G 并按长度上界遍历;
 *   mtk_get_frequency 与 scanlist 支持 6G 判定与信道换算, htmode 未知带宽按 NOHT 上报;
 *   assoclist 输出清零, 按最强有效链输出 signal 并以同链 SNR 计算 noise, DCM 从驱动 ABI 独立位读取;
 *   signal/quality 无数据源返回 -1, 加密映射补充 WPA2/WPA3 与 SAE/FT-SAE/SUITEB AKM 并清零输出;
 *   提供 lookup_phy 与 survey/phy_path 失败桩; mtd 标识读取失败或 id 全 0 时回退 l1profile;
 *   硬件标识按进程生命周期缓存, 首次读取 mtd 与 l1profile 后复用结果, 失败结果不缓存
 */
#include <errno.h>
#include <inttypes.h>
#include <sys/wait.h>
#include <unistd.h>
#include "iwinfo.h"
#include "iwinfo_wext.h"
#include "mtwifi.h"

#include "iwinfo_mtk_ccode.c"

static inline int mtk_ioctl(const char *ifname, int cmd, struct iwreq *wrq)
{
	strncpy(wrq->ifr_name, ifname, IFNAMSIZ);
	return iwinfo_ioctl(cmd, wrq);
}

static const char *mtk_dev2phy(const char *devname)
{
	static char phy_buf[IFNAMSIZ];
	const char *phy = NULL;
	struct uci_section *s;

	/* ECR-v11-102: 设备名缺失或达到接口名上限时直接拒绝, 防止 ifr_name 无终止符;
	 * 只有实际存在且以 MTK 接口前缀开头的网络接口才作为接口名, 避免 radio0 一类 uci 段名与其他 netdev 被误判. */
	if (!devname || strlen(devname) >= IFNAMSIZ)
		return NULL;

	if (if_nametoindex(devname) > 0 &&
	    (!strncmp(devname, "ra", 2) || !strncmp(devname, "apcli", 5)))
		return devname;

	s = iwinfo_uci_get_radio(devname, "mtwifi");
	if (!s)
		goto out;

	phy = uci_lookup_option_string(uci_ctx, s, "phy");
	if (phy) {
		strncpy(phy_buf, phy, IFNAMSIZ - 1);
		phy_buf[IFNAMSIZ - 1] = '\0';
	}

out:
	/* ECR-v11-102: 释放 uci 上下文前把 phy 复制到静态缓冲;
	 * 调用者须在同一次调用内立即使用该缓冲。 */
	iwinfo_uci_free();
	return phy ? phy_buf : NULL;
}

/*
 * ECR-v11-102: 在释放 uci 上下文前读取 band 选项并复制到调用者缓冲;
 * 以 uci 段名为设备名时使用.
 */
static int mtk_uci_get_band(const char *dev, char *band, size_t len)
{
	struct uci_section *s;
	const char *opt;
	int found = 0;

	if (!band || !len)
		return -1;

	band[0] = '\0';

	s = iwinfo_uci_get_radio(dev, "mtwifi");
	if (s) {
		opt = uci_lookup_option_string(uci_ctx, s, "band");
		if (opt) {
			snprintf(band, len, "%s", opt);
			found = 1;
		}
	}

	iwinfo_uci_free();
	return found ? 0 : -1;
}

static int mtk_probe(const char *dev)
{
	const char *phy = NULL;
	struct uci_section *s;

	/* ECR-v11-102: 设备名缺失或达到接口名上限时直接拒绝, 防止 ifr_name 无终止符;
	 * 只有实际存在且以 MTK 接口前缀开头的网络接口才作为接口名, 避免 radio0 一类 uci 段名与其他 netdev 被误判. */
	if (!dev || strlen(dev) >= IFNAMSIZ)
		return false;

	if (if_nametoindex(dev) > 0 &&
	    (!strncmp(dev, "ra", 2) || !strncmp(dev, "apcli", 5)))
		return true;

	s = iwinfo_uci_get_radio(dev, "mtwifi");
	if (!s)
		goto out;

	phy = uci_lookup_option_string(uci_ctx, s, "phy");
	if (phy) {
		iwinfo_uci_free();
		return true;
	}

out:
	iwinfo_uci_free();
	return false;
}

static void mtk_close(void)
{
	iwinfo_close();
}

static int mtk_is_ifup(const char *ifname)
{
	struct ifreq ifr = {};

	/* ECR-v11-102: 先清零 ifreq, strncpy 最多写入 IFNAMSIZ-1 字节, 保证 ifr_name 以空字符结尾. */
	strncpy(ifr.ifr_name, ifname, IFNAMSIZ - 1);

	if (iwinfo_ioctl(SIOCGIFFLAGS, &ifr) >= 0)
	{
		if (ifr.ifr_flags & IFF_UP)
			return 1;
	}

	return 0;
}

static int mtk_get_mode(const char *dev, int *buf)
{
	struct iwreq wrq;
	const char *ifname;

	ifname = mtk_dev2phy(dev);
	if (!ifname)
		return -1;

	if(mtk_ioctl(ifname, SIOCGIWMODE, &wrq) >= 0)
	{
		switch(wrq.u.mode)
		{
			case 1:
				*buf = IWINFO_OPMODE_ADHOC;
				break;

			case 2:
				*buf = IWINFO_OPMODE_CLIENT;
				break;

			case 3:
				*buf = IWINFO_OPMODE_MASTER;
				break;

			case 6:
				*buf = IWINFO_OPMODE_MONITOR;
				break;

			default:
				*buf = IWINFO_OPMODE_UNKNOWN;
				break;
		}

		return 0;
	}

	return -1;
}

static int mtk_get_ssid(const char *dev, char *buf)
{
	struct iwreq wrq = {};
	const char *ifname;

	ifname = mtk_dev2phy(dev);
	if (!ifname)
		return -1;

	wrq.u.essid.pointer = buf;
	wrq.u.essid.length  = IW_ESSID_MAX_SIZE;

	if(mtk_ioctl(ifname, SIOCGIWESSID, &wrq) >= 0)
		return 0;

	return -1;
}

static int mtk_get_bssid(const char *dev, char *buf)
{
	struct iwreq wrq;
	const char *ifname;

	ifname = mtk_dev2phy(dev);
	if (!ifname)
		return -1;

	if(mtk_ioctl(ifname, SIOCGIWAP, &wrq) >= 0)
	{
		sprintf(buf, "%02X:%02X:%02X:%02X:%02X:%02X",
			(uint8_t)wrq.u.ap_addr.sa_data[0], (uint8_t)wrq.u.ap_addr.sa_data[1],
			(uint8_t)wrq.u.ap_addr.sa_data[2], (uint8_t)wrq.u.ap_addr.sa_data[3],
			(uint8_t)wrq.u.ap_addr.sa_data[4], (uint8_t)wrq.u.ap_addr.sa_data[5]);

		return 0;
	}

	return -1;
}

static int mtk_get_bitrate(const char *dev, int *buf)
{
	struct iwreq wrq;
	const char *ifname;

	ifname = mtk_dev2phy(dev);
	if (!ifname)
		return -1;

	if(mtk_ioctl(ifname, SIOCGIWRATE, &wrq) >= 0)
	{
		*buf = (wrq.u.bitrate.value / 1000);
		return 0;
	}

	return -1;
}

static int mtk_get_channel(const char *dev, int *buf)
{
	struct iwreq wrq;
	const char *ifname;

	ifname = mtk_dev2phy(dev);
	if (!ifname)
		return -1;

	if (mtk_ioctl(ifname, SIOCGIWFREQ, &wrq) >= 0)
	{
		*buf = wrq.u.freq.m;
		return 0;
	}

	return -1;
}

static int mtk_get_center_chan1(const char *dev, int *buf)
{
	/* Not Supported */
	return -1;
}

static int mtk_get_center_chan2(const char *dev, int *buf)
{
	/* Not Supported */
	return -1;
}

/* ECR-v11-102: SIOCGIWRANGE 的频率表按当前接口频段生成, 首项 mhz 可判 6G;
 * 表项数受 IW_MAX_FREQUENCIES 上限约束, 6G 信道数可超出该上限, 首项判定不受影响;
 * num_frequency 为 0 或首项 m 为 0 时不判 6G. */
static int mtk_range_is_6g(const struct iw_range *range)
{
	if (!range || range->num_frequency == 0)
		return 0;

	return (range->freq[0].m >= 5925 && range->freq[0].m < 7125);
}

/* ECR-v11-102: 6G 信道换算与驱动 channel_to_frequency 的 6G 分支一致;
 * 6G 信道 1 至 14 与 2.4G 信道号重叠, 不能按信道号区间判频段. */
static int mtk_6g_channel_to_mhz(int channel)
{
	if (channel == 2)
		return 5935;

	if (channel > 0 && channel <= 233)
		return channel * 5 + 5950;

	return 0;
}

static int mtk_get_frequency(const char *dev, int *buf)
{
	int channel;
	int freq;
	struct iwreq wrq;
	struct iw_range range;
	struct iwreq range_wrq = {};
	const char *ifname;

	ifname = mtk_dev2phy(dev);
	if (!ifname)
		return -1;

	if (mtk_ioctl(ifname, SIOCGIWFREQ, &wrq) >= 0)
	{
		channel = wrq.u.freq.m;

		if (channel <= 0)
			return -1;

		/* ECR-v11-102: 6G 信道号与 2.4G/5G 重叠, 按 SIOCGIWRANGE 表首项判频段;
		 * 判为 6G 但公式无法换算时返回失败, 不回退到 5G 公式. */
		memset(&range, 0, sizeof(range));
		range_wrq.u.data.pointer = (caddr_t)&range;
		range_wrq.u.data.length = sizeof(range);
		range_wrq.u.data.flags = 0;
		if (mtk_ioctl(ifname, SIOCGIWRANGE, &range_wrq) >= 0 && mtk_range_is_6g(&range)) {
			freq = mtk_6g_channel_to_mhz(channel);
			if (!freq)
				return -1;
			*buf = freq;
			return 0;
		}

		if (channel > 14) {
			if (channel >= 182 && channel <= 196)
				*buf = 4000 + channel * 5;
			else
				*buf = 5000 + channel * 5;
		} else if (channel == 14) {
			*buf = 2484;
		} else {
			*buf = 2407 + channel * 5;
		}

		return 0;
	}

	return -1;
}

static int mtk_get_txpower(const char *dev, int *buf)
{
	struct iwreq wrq;
	const char *ifname;

	ifname = mtk_dev2phy(dev);
	if (!ifname)
		return -1;

	wrq.u.txpower.flags = 0;

	if(mtk_ioctl(ifname, SIOCGIWTXPOW, &wrq) >= 0)
	{
		*buf = wrq.u.txpower.value;
		return 0;
	}

	return -1;
}

static int mtk_get_signal(const char *dev, int *buf)
{
	/* ECR-v11-102: 接口级接收信号无可用读点, 不得返回发射功率。 */
	return -1;
}

static int mtk_get_noise(const char *dev, int *buf)
{
	return -1;
}

static int mtk_get_quality(const char *dev, int *buf)
{
	/* ECR-v11-102: 接口级链路质量无可用读点, 不得返回固定值。 */
	return -1;
}

static int mtk_get_quality_max(const char *dev, int *buf)
{
	return -1;
}

static void fill_rate_info(HTTRANSMIT_SETTING HTSetting, struct iwinfo_rate_entry *re,
	unsigned int mcs, unsigned int nss)
{
	unsigned long DataRate = 0;
	uint8_t mode = HTSetting.field.MODE;
	uint8_t bw = HTSetting.field.BW;
	uint8_t short_gi = HTSetting.field.ShortGI;
	/*
	 * ECR-v11-102: 用户态 ABI 的 MCS 高 2 位承载 NSS, 不能用来判断 DCM;
	 * DCM 由驱动固定 ABI 的独立 dcm 位承载, 仅对 HE/EHT 生效.
	 */
	uint8_t dcm = HTSetting.field.dcm ? 1 : 0;

	re->is_eht = 0;
	re->is_he = 0;
	re->is_vht = 0;
	re->is_ht = 0;

	if (mode >= MODE_HTMIX && mode <= MODE_VHT)
	{
		if (short_gi)
			re->is_short_gi = 1;
	}

	if (mode >= MODE_HE && mode < MODE_UNKNOWN) {
		if (mode == MODE_EHT || mode == MODE_EHT_ER_SU || mode == MODE_EHT_TB || mode == MODE_EHT_MU) {
			re->is_eht = 1;
			re->eht_gi = short_gi;
			re->eht_dcm = dcm;
		} else {
			re->is_he = 1;
			re->he_gi = short_gi;
			re->he_dcm = dcm;
		}
	} else if (mode == MODE_VHT) {
		re->is_vht = 1;
	} else if (mode >= MODE_HTMIX && mode <= MODE_HTGREENFIELD) {
		re->is_ht = 1;
	}

	switch (bw) {
		case BW_20:
			re->mhz = 20;
			break;
		case BW_40:
			re->mhz = 40;
			break;
		case BW_80:
			re->mhz = 80;
			break;
		case BW_160:
			re->mhz = 160;
			break;
		case BW_320:
			re->mhz_hi = 320 / 256, re->mhz = 320 % 256;
			break;
		default:
			re->mhz = 20;
			break;
	}

	re->is_40mhz = (re->mhz == 40);

	if (mode >= MODE_HE && mode < MODE_UNKNOWN) {
		if (mode == MODE_EHT || mode == MODE_EHT_ER_SU || mode == MODE_EHT_TB || mode == MODE_EHT_MU) {
			get_rate_eht((mcs & 0xf), bw, nss, dcm, &DataRate);
		} else {
			get_rate_he((mcs & 0xf), bw, nss, dcm, &DataRate);
		}
		if (short_gi == 1)
			DataRate = (DataRate * 967) >> 10;
		else if (short_gi == 2)
			DataRate = (DataRate * 870) >> 10;
	} else {
		getRate(HTSetting, &DataRate);
	}
	re->rate = (uint32_t)(DataRate * 1000);
}

static void mtk_parse_rateinfo(RT_802_11_MAC_ENTRY *pe, 
	struct iwinfo_rate_entry *rx_rate, struct iwinfo_rate_entry *tx_rate)
{
	HTTRANSMIT_SETTING TxRate;
	HTTRANSMIT_SETTING RxRate;

	unsigned int mcs = 0, mcs_r = 0;
	unsigned int nss = 0, nss_r = 0;

	memset(rx_rate, 0, sizeof(struct iwinfo_rate_entry));
	memset(tx_rate, 0, sizeof(struct iwinfo_rate_entry));

	TxRate.word = pe->TxRate.word;
	RxRate.word = pe->LastRxRate.word;

	mcs = TxRate.field.MCS;
	mcs_r = RxRate.field.MCS;

	if (TxRate.field.MODE >= MODE_VHT) {
		nss = ((mcs & (0x3 << 4)) >> 4) + 1;
		mcs = mcs & 0xF;
		tx_rate->nss = nss;
	} else {
		mcs = mcs & 0x3f;
		tx_rate->nss = 1;
	}
	tx_rate->mcs = mcs;

	if (RxRate.field.MODE == MODE_UNKNOWN) {
		mcs_r = mcs_r;
	} else if (RxRate.field.MODE >= MODE_VHT) {
		nss_r = (((mcs_r & (0x3 << 4)) >> 4) + 1) / (RxRate.field.STBC + 1);
		mcs_r = mcs_r & 0xF;
		rx_rate->nss = nss_r;
	} else {
		rx_rate->nss = 1;
		if (RxRate.field.MODE >= MODE_HTMIX) {
			mcs_r = mcs_r & 0x3f;
		} else if (RxRate.field.MODE == MODE_OFDM) {
			mcs_r = mcs_r & 0xf;
			RxRate.field.MCS = mcs_r;
		} else if (RxRate.field.MODE == MODE_CCK) {
			mcs_r = cck_to_mcs(mcs_r & 0x7);
			RxRate.field.MCS = mcs_r;
		}
	}
	rx_rate->mcs = mcs_r;

	fill_rate_info(TxRate, tx_rate, mcs, nss);
	fill_rate_info(RxRate, rx_rate, mcs_r, nss_r);
}

static int mtk_get_assoclist(const char *dev, char *buf, int *len)
{
	struct iwreq wrq = {};
	RT_802_11_MAC_TABLE *table;
	int i;
	const char *ifname;

	ifname = mtk_dev2phy(dev);
	if (!ifname)
		return -1;

	table = calloc(1, sizeof(RT_802_11_MAC_TABLE));
	if (!table)
		return -1;

	wrq.u.data.pointer = (caddr_t)table;
	wrq.u.data.length  = sizeof(RT_802_11_MAC_TABLE);

	if (mtk_ioctl(ifname, RTPRIV_IOCTL_GET_MAC_TABLE_STRUCT, &wrq) < 0) {
		free(table);
		return -1;
	}

	*len = 0;

	if (table->Num > MAX_NUMBER_OF_MAC)
		table->Num = MAX_NUMBER_OF_MAC;

	for (i = 0; i < table->Num; i++) {
		RT_802_11_MAC_ENTRY *pe = &(table->Entry[i]);
		struct iwinfo_assoclist_entry *e = (struct iwinfo_assoclist_entry *)buf + i;

		/* ECR-v11-102: 调用方缓冲按 IWINFO_BUFSIZE 约定, 超出时截断. */
		if (*len + sizeof(struct iwinfo_assoclist_entry) > IWINFO_BUFSIZE)
			break;

		/* ECR-v11-102: 每条输出结构先清零再填; noise 钳制到 int8 下界. */
		memset(e, 0, sizeof(*e));

		memcpy(e->mac, pe->Addr, 6);
		{
			const signed char rssi[4] = {
				pe->AvgRssi0, pe->AvgRssi1,
				pe->AvgRssi2, pe->AvgRssi3
			};
			int best = 0;
			int noise;
			int c;

			/* ECR-v11-102: 多条接收链中取最强有效链的 RSSI 作为接口输出值;
			 * 驱动 AvgSnr 与该链配对, 链 0 恰为弱链时不会同时拉低 signal 与 noise. */
			for (c = 1; c < 4; c++) {
				if (rssi[c] > -127 && rssi[c] < 0 &&
				    (rssi[best] <= -127 || rssi[best] >= 0 ||
				     rssi[c] > rssi[best]))
					best = c;
			}

			e->signal = rssi[best];
			e->signal_avg = rssi[best];
			noise = (int)rssi[best] - pe->AvgSnr;
			if (noise < -128)
				noise = -128;
			e->noise = (int8_t)noise;
		}
		e->inactive = pe->InactiveTime;
		e->connected_time = pe->ConnectedTime;
		e->rx_packets = pe->RxPackets;
		e->tx_packets = pe->TxPackets;
		e->rx_bytes = pe->RxBytes;
		e->tx_bytes = pe->TxBytes;
		mtk_parse_rateinfo(pe, &e->rx_rate, &e->tx_rate);

		*len += sizeof(struct iwinfo_assoclist_entry);
	}

	free(table);
	return 0;
}

static int mtk_get_txpwrlist(const char *dev, char *buf, int *len)
{
	return -1;
}

static int mtk_get_scanlist_dump(const char *ifname, int index, char *data, size_t len)
{
	struct iwreq wrq = {};

	snprintf(data, len, "%d", index);

	wrq.u.data.pointer = data;
	wrq.u.data.length = len;
	wrq.u.data.flags = GET_MAC_TABLE_STRUCT_FLAG_RAW_SSID;

	return mtk_ioctl(ifname, RTPRIV_IOCTL_GSITESURVEY, &wrq);
}

/* ECR-v11-102: 触发扫描不经过 shell, 设备名作为独立参数传给 iwpriv,
 * 避免设备名中的 shell 元字符被解释. */
static int mtk_trigger_scan(const char *ifname)
{
	pid_t pid;
	int status;

	pid = fork();
	if (pid < 0)
		return -1;

	if (pid == 0) {
		execlp("iwpriv", "iwpriv", ifname, "set", "SiteSurvey=", (char *)NULL);
		_exit(127);
	}

	while (waitpid(pid, &status, 0) < 0) {
		if (errno != EINTR)
			return -1;
	}

	return (WIFEXITED(status) && WEXITSTATUS(status) == 0) ? 0 : -1;
}

enum {
	SCAN_DATA_NO,
	SCAN_DATA_CH,
	SCAN_DATA_SSID,
	SCAN_DATA_BSSID,
	SCAN_DATA_SECURITY,
	SCAN_DATA_SIG,
	SCAN_DATA_WMODE,
	SCAN_DATA_EXTCH,
	SCAN_DATA_MAXBW,
	SCAN_DATA_NT,
	SCAN_DATA_SSID_LEN,
	SCAN_DATA_MAX
};

/* ECR-v11-102: 数据行列宽以驱动 RTMPCommSiteSurveyData 的格式串为准;
 * 表头列宽与数据行不一致, 不作整体偏移基准; Security 默认列宽按驱动 Security 列宽设置,
 * 表头校验要求必需列齐全, Security 与 Siganl 间距异常时回退默认值, 正常响应按间距覆盖. */
static const unsigned int mtk_scan_widths[SCAN_DATA_MAX] = {
	[SCAN_DATA_NO] = 4,
	[SCAN_DATA_CH] = 4,
	[SCAN_DATA_SSID] = 34,
	[SCAN_DATA_BSSID] = 20,
	[SCAN_DATA_SECURITY] = 37,
	[SCAN_DATA_SIG] = 9,
	[SCAN_DATA_WMODE] = 11,
	[SCAN_DATA_EXTCH] = 7,
	[SCAN_DATA_MAXBW] = 5,
	[SCAN_DATA_NT] = 3,
	[SCAN_DATA_SSID_LEN] = 9,
};

/* ECR-v11-102: 按驱动 Rssi_Quality 的分段函数反推 dBm, 避免把百分比当 dBm。 */
static int mtk_quality_to_rssi(int quality)
{
	int rssi;
	int q;

	if (quality >= 100)
		return -50;

	if (quality <= 0)
		return -95;

	if (quality >= 24) {
		for (rssi = -80; rssi <= -51; rssi++) {
			q = 24 + ((rssi + 80) * 26) / 10;
			if (q >= quality)
				return rssi;
		}
	} else {
		for (rssi = -90; rssi < -80; rssi++) {
			q = ((rssi + 90) * 26) / 10;
			if (q >= quality)
				return rssi;
		}
	}

	return -95;
}

static int mtk_get_scanlist(const char *dev, char *buf, int *len)
{
	struct iwinfo_scanlist_entry *e = (struct iwinfo_scanlist_entry *)buf;
	char *data = NULL;
	unsigned int data_len = 5000;
	int offsets[SCAN_DATA_MAX];
	unsigned int widths[SCAN_DATA_MAX];
	int index = 0;
	int total = -1;
	int retry = 0;
	int full = 0;
	int col;
	int off;
	int fi;
	struct iw_range range;
	struct iwreq range_wrq = {};
	int have_range = 0;
	char *pos;
	const char *ifname;
	char security_buf[64];

	ifname = mtk_dev2phy(dev);
	if (!ifname)
		return -1;

	/* ECR-v11-102: 频率表按信道填 band 与 mhz, 供 rpcd 与 Channel Analysis 使用。 */
	memset(&range, 0, sizeof(range));
	range_wrq.u.data.pointer = (caddr_t)&range;
	range_wrq.u.data.length = sizeof(range);
	range_wrq.u.data.flags = 0;
	if (mtk_ioctl(ifname, SIOCGIWRANGE, &range_wrq) >= 0)
		have_range = 1;

	*len = 0;

	if ((data = (char *)malloc(data_len)) == NULL)
		return -1;

	/* ECR-v11-102: iwpriv 触发失败时直接返回, 不进入 dump 轮询. */
	if (mtk_trigger_scan(ifname) != 0) {
		free(data);
		return -1;
	}

	while (1) {
		memset(data, 0, data_len);
		if (mtk_get_scanlist_dump(ifname, index, data, data_len)) {
			free(data);
			return -1;
		}

		/* ECR-v11-102: 驱动在 BssNr 为 0 时返回 No BssInfo, 按重试次数轮询。 */
		if (!strncmp(data, "No BssInfo", 10)) {
			if (retry++ < 10) {
				sleep(1);
				continue;
			}
			free(data);
			*len = 0;
			return 0;
		}

		total = -1;
		/* ECR-v11-102: 每轮响应重新解析 Total, 缺失或非正数返回失败; 驱动 BssNr 为 0 时返回 No BssInfo. */
		if (sscanf(data, "\nTotal=%d", &total) != 1 || total <= 0) {
			free(data);
			return -1;
		}

		strtok(data, "\n");
		pos = strtok(NULL, "\n");

		if (!pos || !strstr(pos, "Ch ") || !strstr(pos, "SSID ") ||
		    !strstr(pos, "BSSID ") || !strstr(pos, "Security ") ||
		    !strstr(pos, "Siganl") || !strstr(pos, "ExtCH") ||
		    !strstr(pos, "NT") || !strstr(pos, "SSID_Len")) {
			free(data);
			return -1;
		}

		/* ECR-v11-102: 以表头 Security 到 Siganl 的间距确定数据列宽,
		 * 使解析同时兼容旧驱动与扩宽后的驱动; 间距异常时回退默认宽度. */
		memcpy(widths, mtk_scan_widths, sizeof(widths));
		{
			const char *hdr_sec = strstr(pos, "Security ");
			const char *hdr_sig = strstr(pos, "Siganl");
			if (hdr_sec && hdr_sig && hdr_sig > hdr_sec) {
				unsigned int w = (unsigned int)(hdr_sig - hdr_sec);
				if (w > 0 && w < sizeof(security_buf))
					widths[SCAN_DATA_SECURITY] = w;
			}
		}

		off = 0;
		for (col = 0; col < SCAN_DATA_MAX; col++) {
			offsets[col] = off;
			off += (int)widths[col];
		}

		while (1) {
			struct iwinfo_crypto_entry *crypto;
			const char *security;
			const char *nt;
			uint8_t *mac;
			size_t row_len;
			int ssid_len = 0;
			int row_index;
			int avail;

			pos = strtok(NULL, "\n");
			if (!pos)
				break;

			row_len = strlen(pos);
			/* ECR-v11-102: 异常短行不足列偏移时跳过, 避免按固定偏移越界读取. */
			if (row_len <= (size_t)offsets[SCAN_DATA_SSID_LEN])
				continue;

			if (sscanf(pos + offsets[SCAN_DATA_NO], "%d", &row_index) != 1)
				continue;
			index = row_index;

			nt = pos + offsets[SCAN_DATA_NT];
			while (*nt == ' ')
				nt++;
			if (strncmp(nt, "In", 2))
				continue;

			security = pos + offsets[SCAN_DATA_SECURITY];
			/* ECR-v11-102: 只在 Security 列宽内判断, 不扫描到后续列;
			 * FT-SAE 与 FT-SAE-EXT 不含 PSK 子串, 保留条件补充 SAE;
			 * 映射时 WPA3PSK 与含 SAE 的字符串均置 WPA3 版本位与 SAE 认证套件. */
			snprintf(security_buf, sizeof(security_buf), "%.*s",
				 (int)widths[SCAN_DATA_SECURITY], security);
			security = security_buf;
			if (!strstr(security, "PSK") && !strstr(security, "OPEN") &&
			    !strstr(security, "OWE") && !strstr(security, "SAE"))
				continue;

			/* ECR-v11-102: 调用方缓冲按 IWINFO_BUFSIZE 约定, 先判断容量再写结构体. */
			if (*len + sizeof(struct iwinfo_scanlist_entry) > IWINFO_BUFSIZE) {
				full = 1;
				break;
			}

			/* ECR-v11-102: 先清结构体再填字段。 */
			memset(e, 0, sizeof(*e));
			crypto = &e->crypto;
			mac = e->mac;

			memset(crypto, 0, sizeof(struct iwinfo_crypto_entry));

			if (strstr(security, "PSK") || strstr(security, "OWE") ||
			    strstr(security, "SAE")) {
				crypto->enabled = true;

				if (strstr(security, "WPAPSK")) {
					crypto->wpa_version |= 1 << 0;
					crypto->auth_suites |= IWINFO_KMGMT_PSK;
				}

				if (strstr(security, "WPA2PSK")) {
					crypto->wpa_version |= 1 << 1;
					crypto->auth_suites |= IWINFO_KMGMT_PSK;
				}

				if (strstr(security, "WPA3PSK") || strstr(security, "SAE")) {
					crypto->wpa_version |= 1 << 2;
					crypto->auth_suites |= IWINFO_KMGMT_SAE;
				}

				if (strstr(security, "OWE")) {
					crypto->wpa_version |= 1 << 2;
					crypto->auth_suites |= IWINFO_KMGMT_OWE;
				}

				if (strstr(security, "AES")) {
					crypto->pair_ciphers |= IWINFO_CIPHER_CCMP;
				}

				if (strstr(security, "CCMP256")) {
					crypto->pair_ciphers |= IWINFO_CIPHER_CCMP256;
				}

				if (strstr(security, "TKIP")) {
					crypto->pair_ciphers |= IWINFO_CIPHER_TKIP;
				}

				if (strstr(security, "GCMP128")) {
					crypto->pair_ciphers |= IWINFO_CIPHER_GCMP;
				}

				if (strstr(security, "GCMP256")) {
					crypto->pair_ciphers |= IWINFO_CIPHER_GCMP256;
				}
			}

			e->mode = IWINFO_OPMODE_MASTER;

			sscanf(pos + offsets[SCAN_DATA_CH], "%"SCNu8, &e->channel);
			sscanf(pos + offsets[SCAN_DATA_SIG], "%"SCNu8, &e->quality);
			e->signal = (uint8_t)(256 + mtk_quality_to_rssi(e->quality));
			e->quality_max = 100;

			/* ECR-v11-102: 按信道填频率与频段; 频率表未命中时按接口频段回退。 */
			if (have_range) {
				for (fi = 0; fi < range.num_frequency; fi++) {
					if (range.freq[fi].i == e->channel) {
						e->mhz = range.freq[fi].m;
						break;
					}
				}
			}
			if (e->mhz) {
				e->band = (e->mhz < 3000) ? IWINFO_BAND_24 :
					  (e->mhz < 5925) ? IWINFO_BAND_5 :
					  (e->mhz < 7125) ? IWINFO_BAND_6 : IWINFO_BAND_60;
			} else if (have_range && mtk_range_is_6g(&range)) {
				/* ECR-v11-102: 频率表项数受 IW_MAX_FREQUENCIES 上限, 6G 高信道不在表内;
				 * 首项判为 6G 时按 6G 公式回退, 6G 信道号与 2.4G/5G 重叠不能按信道号判频段. */
				e->band = IWINFO_BAND_6;
				e->mhz = mtk_6g_channel_to_mhz(e->channel);
			} else {
				e->band = (e->channel <= 14) ? IWINFO_BAND_24 : IWINFO_BAND_5;
				if (e->channel <= 14)
					e->mhz = (e->channel == 14) ? 2484 : (2407 + e->channel * 5);
				else if (e->channel >= 182 && e->channel <= 196)
					e->mhz = 4000 + e->channel * 5;
				else
					e->mhz = 5000 + e->channel * 5;
			}

			/* ECR-v11-102: ExtCH 与 MaxBW 只填 HT 20/40; 更高带宽需驱动中心频率。 */
			{
				const char *extch = pos + offsets[SCAN_DATA_EXTCH];
				int maxbw = 0;

				while (*extch == ' ')
					extch++;
				if (!strncmp(extch, "ABOVE", 5))
					e->ht_chan_info.secondary_chan_off = 1;
				else if (!strncmp(extch, "BELOW", 5))
					e->ht_chan_info.secondary_chan_off = 3;
				else
					e->ht_chan_info.secondary_chan_off = 0;

				sscanf(pos + offsets[SCAN_DATA_MAXBW], "%d", &maxbw);
				if (maxbw == 20 || maxbw == 40) {
					e->ht_chan_info.primary_chan = e->channel;
					e->ht_chan_info.chan_width = (maxbw == 40) ? 1 : 0;
				}
			}

			sscanf(pos + offsets[SCAN_DATA_BSSID], "%02"SCNx8":%02"SCNx8":%02"SCNx8":%02"SCNx8":%02"SCNx8":%02"SCNx8"",
				mac + 0, mac + 1, mac + 2, mac + 3, mac + 4, mac + 5);

			/* ECR-v11-102: SSID 长度按行内剩余长度与用户态缓冲上限钳制后再复制. */
			sscanf(pos + offsets[SCAN_DATA_SSID_LEN], "%d", &ssid_len);
			if (ssid_len < 0)
				ssid_len = 0;
			avail = (int)(row_len - (size_t)offsets[SCAN_DATA_SSID]);
			if (ssid_len > avail)
				ssid_len = avail;
			if (ssid_len > IWINFO_ESSID_MAX_SIZE)
				ssid_len = IWINFO_ESSID_MAX_SIZE;
			memcpy(e->ssid, pos + offsets[SCAN_DATA_SSID], ssid_len);
			e->ssid[ssid_len] = '\0';

			*len += sizeof(struct iwinfo_scanlist_entry);
			e++;

			if (index + 1 == total)
				break;
		}

		if (full || index + 1 == total)
			break;
		else
			index++;
	}

	free(data);
	return 0;
}

static int mtk_get_freqlist(const char *dev, char *buf, int *len)
{
	struct iwreq wrq = {};
	struct iw_range range;
	struct iwinfo_freqlist_entry entry;
	const char* ifname;
	int i, bl;

	ifname = mtk_dev2phy(dev);
	if (!ifname)
		return -1;

	if (!mtk_is_ifup(ifname))
		return -1;

	memset(&range, 0, sizeof(range));

	wrq.u.data.pointer = (caddr_t) &range;
	wrq.u.data.length  = sizeof(struct iw_range);
	wrq.u.data.flags   = 0;

	if (mtk_ioctl(ifname, SIOCGIWRANGE, &wrq) >= 0)
	{
		bl = 0;

		for (i = 0; i < range.num_frequency; i++)
		{
			/* ECR-v11-102: band 与 flags 按频率填值, 避免用户态读到未赋值字段。 */
			memset(&entry, 0, sizeof(entry));
			entry.mhz        = range.freq[i].m;
			entry.channel    = range.freq[i].i;
			entry.band       = (entry.mhz < 3000) ? IWINFO_BAND_24 :
					   (entry.mhz < 5925) ? IWINFO_BAND_5 :
					   (entry.mhz < 7125) ? IWINFO_BAND_6 :
							      IWINFO_BAND_60;
			entry.restricted = 0;
			entry.flags      = 0;

			/* ECR-v11-102: 调用方缓冲按 IWINFO_BUFSIZE 约定, 超出时截断. */
			if (bl + sizeof(struct iwinfo_freqlist_entry) > IWINFO_BUFSIZE)
				break;

			memcpy(&buf[bl], &entry, sizeof(struct iwinfo_freqlist_entry));
			bl += sizeof(struct iwinfo_freqlist_entry);
		}

		*len = bl;
		return 0;
	}

	return -1;
}

static int mtk_get_country(const char *dev, char *buf)
{
	const char *ifname;
	char data[4] = {0};
	struct iwreq wrq;

	ifname = mtk_dev2phy(dev);
	if (!ifname)
		return -1;

	wrq.u.data.length = sizeof(data);
	wrq.u.data.pointer = &data;
	wrq.u.data.flags = OID_802_11_COUNTRYCODE;

	if (mtk_ioctl(ifname, RT_PRIV_IOCTL, &wrq) >= 0)
	{
		memcpy(buf, data, 2);
		return 0;
	}
	return -1;
}

static int mtk_get_countrylist(const char *dev, char *buf, int *len)
{
	int count = sizeof(mtk_country_codes)/sizeof(mtk_country_codes[0]);
	struct iwinfo_country_entry *c = (struct iwinfo_country_entry *)buf;

	for (int i=0; i<count; i++) {
		c->iso3166 = mtk_country_codes[i][0]<<8 | mtk_country_codes[i][1];
		snprintf(c->ccode, sizeof(c->ccode), "%s", mtk_country_codes[i]);
		c++;
	}

	*len = (count * sizeof(struct iwinfo_country_entry));
	return 0;
}

static int mtk_get_hwmodelist(const char *dev, int *buf)
{
	const char *ifname;
	char chans[IWINFO_BUFSIZE] = { 0 };
	struct iwinfo_freqlist_entry *e = NULL;
	char band[8] = { 0 };
	int len = 0;

	*buf = 0;

	/* get hwmode base on uci band config */
	if (!mtk_uci_get_band(dev, band, sizeof(band)) && band[0]) {
		if (!strcmp(band,"2g"))
			*buf = (IWINFO_80211_N | IWINFO_80211_AX | IWINFO_80211_BE);
		else if (!strcmp(band,"5g"))
			/* ECR-v11-102: 驱动 5G 模式含 WMODE_AN 且 PHY_CAP_N 以 fPHY_CAP_HT 判定, 能力位图包含 N. */
			*buf = (IWINFO_80211_N | IWINFO_80211_AC | IWINFO_80211_AX | IWINFO_80211_BE);
		else if (!strcmp(band,"6g"))
			/* ECR-v11-102: 6G 分支按 AX 与 BE 上报. */
			*buf = (IWINFO_80211_AX | IWINFO_80211_BE);
		return 0;
	}

	/* get hwmode base on iwrange */
	ifname = mtk_dev2phy(dev);
	if (!ifname)
		return -1;

	if (!mtk_get_freqlist(ifname, chans, &len))
	{
		int count = len / (int)sizeof(*e);

		/* ECR-v11-102: 按 freqlist 返回长度计数的上限遍历, 遇到 channel 为 0 的表项结束. */
		for (e = (struct iwinfo_freqlist_entry *)chans; count > 0 && e->channel; count--, e++)
		{
			/* ECR-v11-102: 6G 信道号与 2.4G 信道号重叠, 回退路径按 freqlist 的 mhz 分档判频段. */
			if (e->band == IWINFO_BAND_6)
			{
				*buf = (IWINFO_80211_AX | IWINFO_80211_BE);
			}
			else if (e->channel <= 14 ) //2.4Ghz
			{
				*buf = (IWINFO_80211_N | IWINFO_80211_AX | IWINFO_80211_BE);
			}
			else //5Ghz
			{
				/* ECR-v11-102: 5G 能力位图含 N, 与驱动 WMODE_AN 一致. */
				*buf = (IWINFO_80211_N | IWINFO_80211_AC | IWINFO_80211_AX | IWINFO_80211_BE);
			}
		}

		return 0;
	}

	return -1;
}

static int mtk_get_htmodelist(const char *dev, int *buf)
{
	const char *ifname;
	char chans[IWINFO_BUFSIZE] = { 0 };
	struct iwinfo_freqlist_entry *e = NULL;
	char band[8] = { 0 };
	int len = 0;

	*buf = 0;

	/* get htmode base on uci band config */
	if (!mtk_uci_get_band(dev, band, sizeof(band)) && band[0]) {
		if (!strcmp(band,"2g"))
			*buf = (IWINFO_HTMODE_HT20 | IWINFO_HTMODE_HT40 | IWINFO_HTMODE_HE20 | IWINFO_HTMODE_HE40 | IWINFO_HTMODE_EHT20 | IWINFO_HTMODE_EHT40);
		else if (!strcmp(band,"5g"))
			/* ECR-v11-102: 5G 支持 802.11n, htmodelist 包含 HT20 与 HT40. */
			*buf = (IWINFO_HTMODE_HT20 | IWINFO_HTMODE_HT40
			| IWINFO_HTMODE_VHT20 | IWINFO_HTMODE_VHT40 | IWINFO_HTMODE_VHT80 | IWINFO_HTMODE_VHT160
			| IWINFO_HTMODE_HE20 | IWINFO_HTMODE_HE40 | IWINFO_HTMODE_HE80 | IWINFO_HTMODE_HE160
			| IWINFO_HTMODE_EHT20 | IWINFO_HTMODE_EHT40 | IWINFO_HTMODE_EHT80 | IWINFO_HTMODE_EHT160);
		else if (!strcmp(band,"6g"))
			/* ECR-v11-102: 6G 分支按 HE 与 EHT 位图上报, 含 EHT320. */
			*buf = (IWINFO_HTMODE_HE20 | IWINFO_HTMODE_HE40 | IWINFO_HTMODE_HE80 | IWINFO_HTMODE_HE160
			| IWINFO_HTMODE_EHT20 | IWINFO_HTMODE_EHT40 | IWINFO_HTMODE_EHT80 | IWINFO_HTMODE_EHT160
			| IWINFO_HTMODE_EHT320);
		return 0;
	}

	/* get htmode base on iwrange */
	ifname = mtk_dev2phy(dev);
	if (!ifname)
		return -1;

	if (!mtk_get_freqlist(ifname, chans, &len))
	{
		int count = len / (int)sizeof(*e);

		/* ECR-v11-102: 按 freqlist 返回长度计数的上限遍历, 遇到 channel 为 0 的表项结束. */
		for (e = (struct iwinfo_freqlist_entry *)chans; count > 0 && e->channel; count--, e++)
		{
			/* ECR-v11-102: 6G 信道号与 2.4G 信道号重叠, 回退路径按 freqlist 的 mhz 分档判频段. */
			if (e->band == IWINFO_BAND_6)
			{
				*buf = (IWINFO_HTMODE_HE20 | IWINFO_HTMODE_HE40 | IWINFO_HTMODE_HE80 | IWINFO_HTMODE_HE160
				| IWINFO_HTMODE_EHT20 | IWINFO_HTMODE_EHT40 | IWINFO_HTMODE_EHT80 | IWINFO_HTMODE_EHT160
				| IWINFO_HTMODE_EHT320);
			}
			else if (e->channel <= 14 ) //2.4Ghz
			{
				*buf = (IWINFO_HTMODE_HT20 | IWINFO_HTMODE_HT40 | IWINFO_HTMODE_HE20 | IWINFO_HTMODE_HE40 | IWINFO_HTMODE_EHT20 | IWINFO_HTMODE_EHT40);
			}
			else //5Ghz
			{
				/* ECR-v11-102: 5G 支持 802.11n, htmodelist 包含 HT20 与 HT40. */
				*buf = (IWINFO_HTMODE_HT20 | IWINFO_HTMODE_HT40 | IWINFO_HTMODE_VHT20 | IWINFO_HTMODE_VHT40 | IWINFO_HTMODE_VHT80 | IWINFO_HTMODE_VHT160
				| IWINFO_HTMODE_HE20 | IWINFO_HTMODE_HE40 | IWINFO_HTMODE_HE80 | IWINFO_HTMODE_HE160
				| IWINFO_HTMODE_EHT20 | IWINFO_HTMODE_EHT40 | IWINFO_HTMODE_EHT80 | IWINFO_HTMODE_EHT160);
			}
		}

		return 0;
	}

	return -1;
}

static int mtk_get_htmode(const char *dev, int *buf)
{
	const char *ifname;
	struct iwreq wrq;
	unsigned char bw = 0;
	unsigned long wmode = 0;

	/* ECR-v11-102: 带宽值未覆盖时按 NOHT 上报, 避免返回成功但输出未赋值. */
	*buf = IWINFO_HTMODE_NOHT;

	ifname = mtk_dev2phy(dev);
	if (!ifname)
		return -1;

	if (!mtk_is_ifup(ifname))
		return -1;

	wrq.u.data.length = sizeof(bw);
	wrq.u.data.pointer = &bw;
	wrq.u.data.flags = OID_802_11_BW;

	if (mtk_ioctl(ifname, RT_PRIV_IOCTL, &wrq) >= 0)
	{
		wrq.u.data.length = sizeof(wmode);
		wrq.u.data.pointer = &wmode;
		wrq.u.data.flags = RT_OID_802_11_PHY_MODE;

		if (mtk_ioctl(ifname, RT_PRIV_IOCTL, &wrq) >= 0)
		{
			if (WMODE_CAP_BE(wmode)) {
				switch (bw) {
					case BW_20: *buf = IWINFO_HTMODE_EHT20; break;
					case BW_40: *buf = IWINFO_HTMODE_EHT40; break;
					case BW_80: *buf = IWINFO_HTMODE_EHT80; break;
					case BW_8080: *buf = IWINFO_HTMODE_EHT80_80; break;
					case BW_160: *buf = IWINFO_HTMODE_EHT160; break;
					case BW_320: *buf = IWINFO_HTMODE_EHT320; break;
				}
			} else if (WMODE_CAP_AX(wmode)) {
				switch (bw) {
					case BW_20: *buf = IWINFO_HTMODE_HE20; break;
					case BW_40: *buf = IWINFO_HTMODE_HE40; break;
					case BW_80: *buf = IWINFO_HTMODE_HE80; break;
					case BW_8080: *buf = IWINFO_HTMODE_HE80_80; break;
					case BW_160: *buf = IWINFO_HTMODE_HE160; break;
				}
			} else if (WMODE_CAP_AC(wmode)) {
				switch (bw) {
					case BW_20: *buf = IWINFO_HTMODE_VHT20; break;
					case BW_40: *buf = IWINFO_HTMODE_VHT40; break;
					case BW_80: *buf = IWINFO_HTMODE_VHT80; break;
					case BW_8080: *buf = IWINFO_HTMODE_VHT80_80; break;
					case BW_160: *buf = IWINFO_HTMODE_VHT160; break;
				}
			} else if (WMODE_CAP_N(wmode)) {
				switch (bw) {
					case BW_20: *buf = IWINFO_HTMODE_HT20; break;
					case BW_40: *buf = IWINFO_HTMODE_HT40; break;
				}
			} else {
				*buf = IWINFO_HTMODE_NOHT;
			}
			return 0;
		}
	}

	return -1;
}

static int mtk_get_encryption(const char *dev, char *buf)
{
	const char *ifname;
	struct iwreq wrq = {};
	struct security_info secinfo = {};
	unsigned int authMode, encryMode;
	struct iwinfo_crypto_entry *c = (struct iwinfo_crypto_entry *)buf;

	ifname = mtk_dev2phy(dev);
	if (!ifname)
		return -1;

	if (!mtk_is_ifup(ifname))
		return -1;

	/* ECR-v11-102: 输出结构先清零, 并补充 WPA2/WPA3 与 SAE/FT-SAE/SUITEB 的 AKM 映射. */
	memset(c, 0, sizeof(*c));

	wrq.u.data.length = sizeof(secinfo);
	wrq.u.data.pointer = &secinfo;
	wrq.u.data.flags = OID_802_11_SECURITY_TYPE;

	if (mtk_ioctl(ifname, RT_PRIV_IOCTL, &wrq) >= 0)
	{
		authMode = secinfo.auth_mode;
		encryMode = secinfo.encryp_type;

		c->auth_algs |= IWINFO_AUTH_OPEN;
		if (IS_AKM_SHARED(authMode))
			c->auth_algs |= IWINFO_AUTH_SHARED;			

		if (IS_AKM_WPA1(authMode) || IS_AKM_FT_WPA2(authMode) || IS_AKM_WPANONE(authMode) ||
			IS_AKM_WPA3(authMode) || IS_AKM_WPA2(authMode) || IS_AKM_WPA3_192BIT(authMode) ||
			IS_AKM_WPA2_SHA256(authMode) || IS_AKM_SUITEB_SHA256(authMode) ||
			IS_AKM_FT_WPA2_SHA384(authMode))
			c->auth_suites |= IWINFO_KMGMT_8021x;

		if (IS_AKM_WPA1PSK(authMode) || IS_AKM_WPA2PSK(authMode) || IS_AKM_FT_WPA2PSK(authMode) ||
			IS_AKM_WPA2PSK_SHA256(authMode))
			c->auth_suites |= IWINFO_KMGMT_PSK;

		if (IS_AKM_FT_SAE_SHA256(authMode) || IS_AKM_SAE_SHA256(authMode) ||
			IS_AKM_SAE_EXT(authMode) || IS_AKM_FT_SAE_EXT(authMode))
			c->auth_suites |= IWINFO_KMGMT_SAE;

		if (IS_AKM_OWE(authMode))
			c->auth_suites |= IWINFO_KMGMT_OWE;

		if (IS_AKM_WPA1(authMode) || IS_AKM_WPA1PSK(authMode))
			c->wpa_version |= 1 << 0;

		if (IS_AKM_WPA2(authMode) || IS_AKM_WPA2PSK(authMode) || IS_AKM_FT_WPA2(authMode) ||
			IS_AKM_FT_WPA2PSK(authMode) || IS_AKM_WPA2_SHA256(authMode) || IS_AKM_WPA2PSK_SHA256(authMode) ||
			IS_AKM_FT_WPA2_SHA384(authMode))
			c->wpa_version |= 1 << 1;

		if (IS_AKM_WPA3(authMode) || IS_AKM_WPA3PSK(authMode) ||
			IS_AKM_FT_SAE_SHA256(authMode) || IS_AKM_SAE_EXT(authMode) ||
			IS_AKM_FT_SAE_EXT(authMode) || IS_AKM_SUITEB_SHA256(authMode) ||
			IS_AKM_WPA3_192BIT(authMode) || IS_AKM_OWE(authMode))
			c->wpa_version |= 1 << 2;

		if (IS_CIPHER_NONE(encryMode))
			c->pair_ciphers |= IWINFO_CIPHER_NONE;

		if (IS_CIPHER_WEP40(encryMode))
			c->pair_ciphers |= IWINFO_CIPHER_WEP40;

		if (IS_CIPHER_WEP104(encryMode))
			c->pair_ciphers |= IWINFO_CIPHER_WEP104;

		if (IS_CIPHER_TKIP(encryMode))
			c->pair_ciphers |= IWINFO_CIPHER_TKIP;

		if (IS_CIPHER_CCMP128(encryMode))
			c->pair_ciphers |= IWINFO_CIPHER_CCMP;

		if (IS_CIPHER_GCMP128(encryMode))
			c->pair_ciphers |= IWINFO_CIPHER_GCMP;

		if (IS_CIPHER_CCMP256(encryMode))
			c->pair_ciphers |= IWINFO_CIPHER_CCMP256;

		if (IS_CIPHER_GCMP256(encryMode))
			c->pair_ciphers |= IWINFO_CIPHER_GCMP256;

		c->group_ciphers = c->pair_ciphers;

		if (IS_AKM_OPEN(authMode) && IS_CIPHER_NONE(encryMode))
			c->enabled = 0;
		else
			c->enabled = 1;

		return 0;
	}

	return -1;
}

static int mtk_get_phyname(const char *dev, char *buf)
{
	const char *ifname;

	ifname = mtk_dev2phy(dev);
	if (!ifname)
		return -1;

	strcpy(buf, ifname);

	return 0;
}

/*
 * ECR-v11-102: 提供 lookup_phy, 使 CLI 的 phyname 子命令与 rpcd 的 phyname
 * 方法可通过接口名或 uci 段名解析到接口名. mtk_dev2phy 返回静态缓冲, 本函数在
 * 同一次调用内复制到调用者缓冲.
 */
static int mtk_lookup_phy(const char *section, char *buf)
{
	const char *phy;

	phy = mtk_dev2phy(section);
	if (!phy)
		return -1;

	snprintf(buf, IFNAMSIZ, "%s", phy);
	return 0;
}

/* ECR-v11-102: MTK 接口没有 nl80211 wiphy 的 sysfs 路径. */
static int mtk_get_phy_path(const char *phyname, const char **path)
{
	(void)phyname;
	(void)path;
	return -1;
}

/* ECR-v11-102: 后端没有信道占用数据源; 返回失败, 避免 rpcd 直接调用空指针. */
static int mtk_get_survey(const char *dev, char *buf, int *len)
{
	(void)dev;
	(void)buf;
	(void)len;
	return -1;
}

static int mtk_get_mbssid_support(const char *dev, int *buf)
{
	*buf = 1;
	return 0;
}

static int mtk_get_l1profile_attr(const char *attr, char *data, int len)
{
	FILE *fp;
	char *key, *val, buf[512];

	fp = fopen(MTK_L1_PROFILE_PATH, "r");
	if (!fp)
		return -1;

	while (fgets(buf, sizeof(buf), fp))
	{
		key = strtok(buf, " =\n");
		val = strtok(NULL, "\n");
		
		if (!key || !val || !*key || *key == '#')
			continue;

		if (!strcmp(key, attr))
		{
			//printf("l1profile key=%s, val=%s\n", key, val);
			snprintf(data, len, "%s", val);
			fclose(fp);
			return 0;
		}
	}

	fclose(fp);
	return -1;
}

static int mtk_get_hardware_id_from_l1profile(struct iwinfo_hardware_id *id)
{
	const char *attr = "INDEX0";
	char buf[16] = {0};

	if (mtk_get_l1profile_attr(attr, buf, sizeof(buf)) < 0)
		return -1;
	
	if (!strcmp(buf, "MT7981")) {
		id->vendor_id = 0x14c3;
		id->device_id = 0x7981;
		id->subsystem_vendor_id = id->vendor_id;
		id->subsystem_device_id = id->device_id;
	} else if (!strcmp(buf, "MT7992")) {
		id->vendor_id = 0x14c3;
		id->device_id = 0x7992;
		id->subsystem_vendor_id = id->vendor_id;
		id->subsystem_device_id = id->device_id;
	} else if (!strcmp(buf, "MT7990")) {
		id->vendor_id = 0x14c3;
		id->device_id = 0x7990;
		id->subsystem_vendor_id = id->vendor_id;
		id->subsystem_device_id = id->device_id;
	} else {
		return -1;
	}

	return 0;
}

static int mtk_get_hardware_id(const char *dev, char *buf)
{
	struct iwinfo_hardware_id *id = (struct iwinfo_hardware_id *)buf;
	static struct iwinfo_hardware_id cached_id;
	static int cached;
	static int cached_ret;
	int ret = 0;

	/* ECR-v11-102: 硬件标识在进程生命周期内不变, 首次读取 mtd 与 l1profile 后缓存结果;
	 * mtd 命中芯片标识时直接返回, 未命中返回 -1 后回退 l1profile;
	 * 后续查询直接复制缓存, 避免每次打开 /proc/mtd 与 mtdblock;
	 * rpc_luci_get_iwinfo 对每个接口与 radio 查询 hardware_id 与 hardware_name,
	 * 多数界面加载与轮询都会反复触发. */
	if (!cached) {
		memset(&cached_id, 0, sizeof(cached_id));
		cached_ret = iwinfo_hardware_id_from_mtd(&cached_id);
		/* ECR-v11-102: mtd 返回非 0 或 id 全 0 时回退 l1profile;
		 * 0001 补丁在未识别标识时关闭句柄返回 -1, 不再执行旧芯片 mmap 全段扫描. */
		if (cached_ret != 0 || (!cached_id.vendor_id && !cached_id.device_id))
			cached_ret = mtk_get_hardware_id_from_l1profile(&cached_id);
		if (cached_ret == 0)
			cached = 1;
	}

	memcpy(id, &cached_id, sizeof(*id));
	ret = cached_ret;
	return ret;
}

static const struct iwinfo_hardware_entry *
mtk_get_hardware_entry(const char *dev)
{
	struct iwinfo_hardware_id id;

	if (mtk_get_hardware_id(dev, (char *)&id))
		return NULL;

	return iwinfo_hardware(&id);
}

static int mtk_get_hardware_name(const char *dev, char *buf)
{
	const struct iwinfo_hardware_entry *hw;

	if (!(hw = mtk_get_hardware_entry(dev)))
		sprintf(buf, "%s", "MediaTek");
	else
		sprintf(buf, "%s %s", hw->vendor_name, hw->device_name);

	return 0;
}

static int mtk_get_txpower_offset(const char *dev, int *buf)
{
	/* Stub */
	*buf = 0;
	return -1;
}

static int mtk_get_frequency_offset(const char *dev, int *buf)
{
	/* Stub */
	*buf = 0;
	return -1;
}

const struct iwinfo_ops mtk_ops = {
	.name             = "mtk",
	.probe            = mtk_probe,
	.channel          = mtk_get_channel,
	.center_chan1     = mtk_get_center_chan1,
	.center_chan2     = mtk_get_center_chan2,
	.frequency        = mtk_get_frequency,
	.frequency_offset = mtk_get_frequency_offset,
	.txpower          = mtk_get_txpower,
	.txpower_offset   = mtk_get_txpower_offset,
	.bitrate          = mtk_get_bitrate,
	.signal           = mtk_get_signal,
	.noise            = mtk_get_noise,
	.quality          = mtk_get_quality,
	.quality_max      = mtk_get_quality_max,
	.mbssid_support   = mtk_get_mbssid_support,
	.hwmodelist       = mtk_get_hwmodelist,
	.htmodelist       = mtk_get_htmodelist,
	.htmode           = mtk_get_htmode,
	.mode             = mtk_get_mode,
	.ssid             = mtk_get_ssid,
	.bssid            = mtk_get_bssid,
	.country          = mtk_get_country,
	.countrylist      = mtk_get_countrylist,
	.survey           = mtk_get_survey,
	.hardware_id      = mtk_get_hardware_id,
	.hardware_name    = mtk_get_hardware_name,
	.encryption       = mtk_get_encryption,
	.phyname          = mtk_get_phyname,
	.lookup_phy       = mtk_lookup_phy,
	.phy_path         = mtk_get_phy_path,
	.assoclist        = mtk_get_assoclist,
	.txpwrlist        = mtk_get_txpwrlist,
	.scanlist         = mtk_get_scanlist,
	.freqlist         = mtk_get_freqlist,
	.close            = mtk_close,
};
