# common/bcn.c 段1（第1-1924行）全链追溯报告

> 追溯日期：2026-07-11
> 目标文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/bcn.c`（4306行，mt_wifi7副本）
> 追溯段：第1-1924行
> 底层架构：MediaTek SDK (Ralink NDIS架构，2002年起源)
> 配置参考：`.config`（mt7988d, TL-7DR7230 v2）

---

## 1. 全局数据结构与宏

### 1.1 BCN_BPCC IE类型枚举（L72-97）
```c
static char BCN_BPCC_IE_TYPE_STR[BCN_BPCC_MAX][64] = {
    "BCN_BPCC_CSA",        // 0
    "BCN_BPCC_ECSA",       // 1
    "BCN_BPCC_EDCA",       // 2
    "BCN_BPCC_QUIET",      // 3
    "BCN_BPCC_DSSS",       // 4
    "BCN_BPCC_HTOP",       // 5
    "BCN_BPCC_WBCS",       // 6
    "BCN_BPCC_CSW",        // 7
    "BCN_BPCC_OMN",        // 8
    "BCN_BPCC_QUIETC",     // 9
    "BCN_BPCC_VHTOP",      // 10
    "BCN_BPCC_HEOP",       // 11
    "BCN_BPCC_BTWT",       // 12
    "BCN_BPCC_BTWTSET",    // 13
    "BCN_BPCC_BSSCCA",     // 14
    "BCN_BPCC_MUEDCA",     // 15
    "BCN_BPCC_SR",         // 16
    "BCN_BPCC_UORA",       // 17
    "BCN_BPCC_EHTOP",      // 18
    "BCN_BPCC_CH_CHANGED", // 19
    "BCN_BPCC_RECONFIG",   // 20
    "BCN_BPCC_ADD_LINK",   // 21
    "BCN_BPCC_AT2LM",      // 22
    "BCN_BPCC_LEGACY_BCN"  // 23
};
```

### 1.2 BCN_BPCC锁超时常量（L98-101）
- `BCN_BPCC_OP_LOCK_MAX_TIME` = `(3 * OS_HZ)` (3秒)
- `BCN_BPCC_OP_TO_MAX_TIME` = 3000 (3秒)
- `bpcc_op_lock_max_time_adjust` / `bpcc_op_lock_max_to_adjust` — 运行时动态可调

### 1.3 BPCC命令表（L107-110）
```c
static struct MT_BCN_BPCC_CMD_TABL_T _bcn_bpcc_CMDHdlrTable[] = {
    {BPCC_CMDTHREAD_BPCC_CT_SWITCH, _bcn_bpcc_ct_switch_handler},
    {BPCC_CMDTHREAD_END_CMD_ID, NULL}
};
```

### 1.4 全局变量（L112）
```c
UCHAR PowerConstraintIE[3] = {IE_POWER_CONSTRAINT, 1, 0};
```

---

## 2. 调用链追溯

### 2.1 `BeaconTransmitRequired` (L123-179)

**入口** → `BOOLEAN BeaconTransmitRequired(RTMP_ADAPTER *pAd, struct wifi_dev *wdev)`

| 行号 | 调用/引用 | 定义点 | 说明 | 有源码 |
|------|-----------|--------|------|----------|
| 126 | `BCN_BUF_STRUCT *bcn_info = &wdev->bcn_buf` | `struct wifi_dev`定义: `include/rtmp.h`中`struct _WIFI_DEV` | 取beacon缓冲区指针 | |
| 129 | `MTWF_DBG(...)` | `include/rtmp.h` → 宏定义 → Linux `printk`封装 | 调试日志 | NDIS→Linux printk |
| 134 | `bcn_info->stop_tx & STOP_BCN_TX_NO_BCN` | `STOP_BCN_TX_NO_BCN`定义: `include/bcn.h` | 检查beacon tx是否被外部禁用 | |
| 141 | `WDEV_WITH_BCN_ABILITY(wdev)` | 宏 `include/rtmp.h:2188` → 检查 `wdev_type` 是否为 AP/GO/MESH/ADHOC | | |
| 141 | `ATE_ON(pAd)` | `CONFIG_ATE`条件编译宏 | ATE测试模式检查 | |
| 148 | `bcn_info->BeaconPkt == NULL` | `BCN_BUF_STRUCT` 成员指针检查 | 空包检查 | |
| 160 | `pAd->WdsTab.Mode == WDS_BRIDGE_MODE` | `WDS_SUPPORT`条件编译 | WDS桥模式下不发Beacon | |
| 167 | `IS_RRM_QUIET(wdev)` | 宏 `include/rrm.h:48` → `(wdev)->RrmCfg.QuietCB.QuietState == RRM_QUIET_SILENT` | RRM静默期检查 | |
| 172 | `bcn_info->bBcnSntReq == TRUE` | `BCN_BUF_STRUCT` 成员 | beacon发送请求标志 | |

**返回值处理**: 
- 默认 `result = FALSE`（不发Beacon）
- L173: 条件全部通过时 `result = TRUE`
- 异常路径：bcn_info==NULL→return FALSE; stop_tx→return FALSE; ATE_ON→return FALSE; BeaconPkt==NULL→return FALSE

**关键变量**: 
- `bcn_info` (L126) → `wdev->bcn_buf` 地址
- `result` (L125) → 初始FALSE，条件驱动

---

### 2.2 `bcn_buf_init` (L181-220)

**入口** → `INT bcn_buf_init(RTMP_ADAPTER *pAd, struct wifi_dev *wdev)`

| 行号 | 调用/引用 | 定义点 | 说明 | 有源码 |
|------|-----------|--------|------|----------|
| 186 | `hc_get_chip_cap(pAd->hdev_ctrl)` | 声明: `include/hdev_ctrl.h:229` → 实现: `hw_ctrl/hdev_ctrl.c` | 获取芯片能力结构体 | NDIS抽象层 |
| 192-194 | `bcn_info->at2lm_info.vld_id = 0` | `DOT11_EHT_BE`条件编译 | AT2LM初始化 | |
| 195 | `NdisAllocateSpinLock(pAd, &bcn_info->BcnContentLock)` | 宏: `include/os/rt_linux_cmm.h:105` → `spin_lock_init` | 分配beacon内容自旋锁 | Linux kernel API |
| 200-202 | `RTMPAllocateNdisPacket(...)` | 声明: `include/rt_os_util.h:79` | 分配NDIS数据包，`BCN_V2_SUPPORT`分支选择 `MAX_BEACONV2_LENGTH` 或 `MAX_BEACON_LENGTH` | NDIS抽象层 |
| 204 | `RTMPAllocateNdisPacket(...)` | 同上（非BCN_V2分支） | | NDIS抽象层 |
| 207 | `Status == NDIS_STATUS_FAILURE` | `include/os/rt_linux.h:285` → `#define NDIS_STATUS_FAILURE 0x01` | 分配失败检查 | |
| 212 | `IS_HIF_TYPE(pAd, HIF_MT)` | 宏 `include/rtmp.h:984` → `hc_get_hif_type(pAd->hdev_ctrl) == HIF_MT` | 判断HIF类型是否为MT | |
| 213 | `bcn_info->bcn_state = BCN_TX_IDLE` | `MT_MAC`条件编译 | 设置beacon状态为IDLE | |
| 217 | `bcn_bpcc_init(pAd, wdev)` | 本文件L3412 | BPCC保护机制初始化 | 有源码（同文件L3412有定义） |

**返回值处理**:
- L207: `RTMPAllocateNdisPacket` 返回 `NDIS_STATUS_FAILURE` 时，立即 `return Status`（传播NDIS错误）
- 正常路径: `return Status`（`NDIS_STATUS_SUCCESS=0`）

**锁**: `NdisAllocateSpinLock` @L195 → `BcnContentLock` 自旋锁
**内存**: `RTMPAllocateNdisPacket` → `BeaconPkt` 分配，最大长度 `MAX_BEACON_LENGTH` 或 `MAX_BEACONV2_LENGTH`

---

### 2.3 `bcn_buf_deinit` (L222-253)

**入口** → `INT bcn_buf_deinit(RTMP_ADAPTER *pAd, struct wifi_dev *wdev)`

| 行号 | 调用/引用 | 定义点 | 说明 | 有源码 |
|------|-----------|--------|------|----------|
| 227 | `IS_HIF_TYPE(pAd, HIF_MT)` | `include/rtmp.h:984` | HIF类型检查 | |
| 229-234 | bcn状态检查&设为`BCN_TX_UNINIT` | `MT_MAC`条件编译 | 确保beacon已停止后再释放 | |
| 240 | `OS_SEM_LOCK(&bcn_info->BcnContentLock)` | 宏 `include/os/rt_linux.h:381` → `down(&(__lock)->lock)` | 获取信号量锁 | Linux kernel API |
| 241 | `RTMPFreeNdisPacket(pAd, bcn_info->BeaconPkt)` | `include/rt_os_util.h:87` → 释放NDIS包 | 释放beacon数据包 | NDIS抽象层 |
| 244 | `OS_SEM_UNLOCK(&bcn_info->BcnContentLock)` | `include/os/rt_linux.h:382` → `up(&(__lock)->lock)` | 释放信号量锁 | Linux kernel API |
| 247 | `NdisFreeSpinLock(&bcn_info->BcnContentLock)` | `include/os/rt_linux_cmm.h:106` → `spin_lock_destroy` | 销毁自旋锁 | Linux kernel API |
| 250 | `bcn_bpcc_deinit(pAd, wdev)` | 本文件L3490 | BPCC机制反初始化 | 同文件 |

**返回值**: 固定 `return TRUE`（L252）
**锁**: 
- `OS_SEM_LOCK/UNLOCK` L240/244 → 保护 `BeaconPkt` 释放
- `NdisFreeSpinLock` L247 → 销毁 `BcnContentLock`

---

### 2.4 `MakeBeacon` (L264-409) — 核心Beacon构造函数

**入口** → `UINT16 MakeBeacon(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, BOOLEAN UpdateRoutine)`

#### 主要调用链
| 行号 | 调用/引用 | 定义点 | 说明 | 有源码 |
|------|-----------|--------|------|----------|
| 269 | `hc_get_chip_cap(pAd->hdev_ctrl)` | `include/hdev_ctrl.h:229` | 获取芯片能力 | NDIS抽象层 |
| 278-279 | `pAd->cfg80211_ctrl.beaconIsSetFromHostapd == TRUE` | `RT_CFG80211_SUPPORT` | hostapd接管时跳过内核beacon构造 | |
| 282 | `OS_SEM_LOCK(&pbcn_buf->BcnContentLock)` | `include/os/rt_linux.h:381` | 获取beacon内容锁 | Linux kernel API |
| 283 | `GET_OS_PKT_DATAPTR(pbcn_buf->BeaconPkt)` | 宏 `include/os/rt_linux.h:931` → `skb_put`/`skb->data` | 获取beacon包的data指针 | Linux kernel API |
| 285-288 | `IS_HIF_TYPE` + `tx_hw_hdr_len` / `TXWISize` | | 计算beacon帧起始偏移：MT模式=tx_hw_hdr_len，否则=TXWISize | |
| 293 | **`ComposeBcnPktHead(pAd, wdev, pBeaconFrame)`** | 本文件L3934（段2） | 构建beacon帧头部(802.11 Header + SSID + DS参数集 + 支持速率) | 同文件段2 |
| 294 | `pbcn_buf->tim_ie_offset = FrameLen` | | 记录TIM IE偏移 | |
| 305 | `pbcn_buf->cap_ie_pos = sizeof(HEADER_802_11) + TIMESTAMP_LEN + 2` | | Capability IE在帧中的位置 | |
| 310-316 | `pMbss->CapabilityInfo` | `CFG_BIG_ENDIAN`条件分支 | Capability IE字节序处理 | |
| 321 | **`BcnTimAdd(pAd, wdev, ptr)`** | 本文件L3908（段2） | 添加TIM IE | 同文件段2 |
| 325 | **`ComposeBcnPktTail(pAd, wdev, &UpdatePos, pBeaconFrame, TRUE)`** | 本文件L1181 | 构建beacon帧尾部（所有IE组装） | 见2.15详细追溯 |
| 328-330 | `MakeTVMIE(pAd, wdev, pBeaconFrame, &FrameLen)` | `IGMP_TVM_SUPPORT`条件编译 | IGMP电视监控IE | 条件编译 |
| 335 | `WMODE_CAP_5G/6G(wdev->PhyMode)` | 宏 `include/rtmp_def.h:307-308` | 判断5G/6G模式 | |
| 342-349 | `WMODE_EQUAL` + `GN_MIXMODE_SUPPORT` | 宏 | G/N混合模式降速 | 条件编译 |
| 351 | `IS_OCE_ENABLE(wdev)` | 宏 `include/oce.h:73` | OCE使能判断 | |
| 357-361 | `wdev->cfg80211_bcn_rate` | `RT_CFG80211_SUPPORT` | cfg80211指定beacon速率 | |
| 363-367 | `wdev->eap.eap_mgmrate_en` | `CONFIG_RA_PHY_RATE_SUPPORT` | EAP管理帧速率 | |
| 370 | `pbcn_buf->FrameLen = FrameLen` | | 写回beacon帧长度 | |
| 374 | `wlan_operate_get_unsolicit_tx_mode(wdev)` | `CONFIG_6G_SUPPORT` | 6G非请求发送模式 | 条件编译 |
| 384-388 | `is_afc_in_run_state(pAd)` | `CONFIG_6G_AFC_SUPPORT` | AFC运行状态 | |
| 397-398 | **`write_tmac_info_offload_pkt(pAd, wdev, FC_TYPE_MGMT, SUBTYPE_BEACON, tmac_info, &BeaconTransmit, FrameLen)`** | 定义: `chip/mt_cmm_mac.c:243` | 写入TMAC/TXD信息头 → MCU 命令层（有源码） | **MCU 命令边界（有源码）** |
| 400 | `RTMPFrameEndianChange(pAd, pBeaconFrame, DIR_WRITE, FALSE)` | `CFG_BIG_ENDIAN` | 大端字节序转换 | |
| 402 | `OS_SEM_UNLOCK(&pbcn_buf->BcnContentLock)` | | 释放beacon内容锁 | |
| 405 | `diag_bcn_tx(pAd, pMbss, pBeaconFrame, FrameLen)` | `WIFI_DIAG` | 诊断beacon发送 | 条件编译 |

#### `write_tmac_info_offload_pkt` 深入追溯（L397）
定义: `chip/mt_cmm_mac.c:243-347`
- **输入**: `pAd`, `wdev`, `FC_TYPE_MGMT`, `SUBTYPE_BEACON`, `tmac_buf`, `&BeaconTransmit`, `FrameLen`
- **功能**: 填充 `MAC_TX_INFO` 结构体 → 调用 `asic_write_tmac_info_fixed_rate(pAd, wdev, tmac_buf, &mac_info, TransmitSet)`（芯片级函数，写入TMAC硬件描述符）
- **有源码**: `asic_write_tmac_info_fixed_rate` — 芯片层函数指针，闭源二进制

#### 返回值
- L278-279: `RT_CFG80211_SUPPORT` + `beaconIsSetFromHostapd == TRUE` → `return -1`
- L408: 正常路径 → `return FrameLen`（beacon帧长度，>0）

#### 错误路径
- L282-402: `OS_SEM_LOCK` 区间未检查任何错误
- 锁、错误都不返回失败——如果ComposeBcnPktHead/Tail内部失败，FrameLen不可预测

#### 关键变量
- `pBeaconFrame` (L288): 帧数据起始指针（跳过头部的tmac_info/TXWI）
- `FrameLen` (L266): 当前帧长度累加器
- `UpdatePos` (L296/325): TIM IE后的写入位置
- `BeaconTransmit` (L268): PHY速率设置(MODE+MCS)

---

### 2.5 `ComposeWPSIE` (L411-461)

**入口** → `VOID ComposeWPSIE(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, ULONG *pFrameLen, UCHAR *pBeaconFrame)`

| 行号 | 调用/引用 | 定义点 | 说明 |
|------|-----------|--------|------|
| 429-434 | `wdev->WscIEBeacon.ValueLen` | `DISABLE_HOSTAPD_BEACON`条件分支 | WPS IE数据长度 |
| 438-440 | `MakeOutgoingFrame(pBeaconFrame+FrameLen, &WscTmpLen, wdev->WscIEBeacon.ValueLen, wdev->WscIEBeacon.Value, END_OF_ARGS)` | 声明: `include/rtmp.h:9869` | 序列化WPS IE到beacon帧 |
| 444-458 | `WSC_AP_SUPPORT` + `DOT1X_SUPPORT` | 条件编译块 | WSC AP扩展：为WEP加密AP添加 0xDD050050F20500 IE |

**返回值处理**: 不返回值，通过 `*pFrameLen` 指针更新帧长度
**有源码**: `MakeOutgoingFrame` — 通用序列化函数（内部调用`memcpy`等）

---

### 2.6 `MakeErpIE` (L463-490)

**入口** → `VOID MakeErpIE(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, ULONG *pFrameLen, UCHAR *pBeaconFrame)`

| 行号 | 调用/引用 | 定义点 | 说明 |
|------|-----------|--------|------|
| 474 | `IE_ERP` | `include/rtmp_def.h`中IE枚举 | ERP IE标签0x2A |
| 479 | `pAd->ApCfg.ErpIeContent` | AP模式 | ERP内容字段 |
| 485 | 硬编码0x04 | STA模式 | NonERP_Present=1, Use_Protection=1 |

**返回值处理**: 通过`*pFrameLen`更新

---

### 2.7 `MakeChSwitchAnnounceIEandExtend` (L493-753) — 条件编译: A_BAND_SUPPORT + CONFIG_AP_SUPPORT

**入口** → `VOID MakeChSwitchAnnounceIEandExtend(...)`

| 行号 | 调用 | 定义点 | 说明 |
|------|------|--------|------|
| 519 | `get_channel_bw_cap(wdev, channel)` | 外部函数 | 获取通道带宽能力 |
| 520 | `wlan_config_get_ht_bw(wdev)` | `include/wlan/wlan_asic.h`系列 | 获取HT配置带宽 |
| 522 | `wlan_config_get_vht_bw(wdev)` | (DOT11_VHT_AC) | VHT配置带宽 |
| 525 | `wlan_config_get_he_bw(wdev)` | (DOT11_HE_AX) | HE配置带宽 |
| 528-583 | WMODE_CAP_N/AC/AX/BE分支 | `include/rtmp_def.h:312-319` | 带宽选择逻辑树 |
| 586-588 | bw vs reg_cap_bw比较 | | 带宽降级逻辑（遵循regulatory） |
| 602-612 | IE_CHANNEL_SWITCH_ANNOUNCEMENT | | 通道切换通告IE构造 |
| 606-609 | `ZERO_PKT_LOSS_SUPPORT` | | 零丢包模式下的帧策略 |
| 618-629 | `DOT11_N_SUPPORT` + `bExtChannelSwitchAnnouncement` | | 扩展通道切换通告IE（通过`build_ext_channel_switch_ie`+`NdisMoveMemory`） |
| 634-683 | `ZERO_PKT_LOSS_SUPPORT` + SecondaryChannelOffset IE | | 次要通道偏移IE（用于5GHz） |
| 658 | `wlan_operate_get_ht_bw(wdev)` | | 运行HT带宽 |
| 673 | `wlan_operate_get_ext_cha(wdev)` | | 运行扩展通道 |
| 685-748 | `DOT11_VHT_AC` + CH_SWITCH_WRAPPER | | VHT通道切换封装器 |
| 691-746 | `vc_cent_ch_freq_40mhz`, `vht_cent_ch_freq`, `wlan_operate_get_cen_ch_2` | | VHT中心频率计算链 |
| 739 | `build_txpwr_envelope(pAd, wdev, &tpe_ie)` | | 发送功率包络IE |

**返回值处理**: 通过`*pFrameLen`更新，若无错误
**错误路径**: L511-515 wdev==NULL→return; L595-599 pDot11h==NULL→return

---

### 2.8 `MakeHTIe` (L756-851)

**入口** → `VOID MakeHTIe(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, ULONG *pFrameLen, UCHAR *pBeaconFrame)`

| 行号 | 调用 | 定义点 | 说明 |
|------|------|--------|------|
| 768 | `wlan_operate_get_addht(wdev)` | `include/wlan/wlan_asic.h` | 获取ADDHT info指针 |
| 773 | `WMODE_CAP_AX_6G(wdev->PhyMode)` | `include/rtmp_def.h:325` | 6G模式下不添加HT IE |
| 776 | `wlan_operate_get_ht_cap(wdev)` | | 获取HT Capability指针 |
| 780 | `wlan_operate_update_ht_cap(wdev)` | | 更新HT Capability |
| 783-819 | `NdisMoveMemory` + `MakeOutgoingFrame` | | HT Capability IE + ADDHT Info IE序列化（含大端转换） |
| 821-849 | `DOT11N_DRAFT3` + OBSS Scan IE | | 重叠BSS扫描参数IE |

**返回值处理**: 通过`*pFrameLen`更新
**错误路径**: L777-778 ht_cap==NULL→return（静默）

---

### 2.9 `MakeHotSpotIE` (L854-877) — CONFIG_HOTSPOT

**入口** → `VOID MakeHotSpotIE(struct wifi_dev *wdev, ULONG *pFrameLen, UCHAR *pBeaconFrame)`

| 行号 | 调用 | 说明 |
|------|------|------|
| 861 | `OS_SEM_LOCK(&pMbss->HotSpotCtrl.IeLock)` | 锁HotSpot IE |
| 863-866 | `MakeOutgoingFrame(..., pMbss->HotSpotCtrl.HSIndicationIE, ...)` | HS指示IE |
| 868-871 | `MakeOutgoingFrame(..., pMbss->HotSpotCtrl.P2PIE, ...)` | P2P IE |
| 872 | `OS_SEM_UNLOCK(...)` | 解锁 |

**返回值处理**: 通过`*pFrameLen`更新

---

### 2.10 `MakeCountryIe` (L879-1018)

**入口** → `VOID MakeCountryIe(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, ULONG *pFrameLen, UCHAR *pBeaconFrame)`

| 行号 | 调用 | 定义点 | 说明 |
|------|------|--------|------|
| 887-892 | 条件判断：bCountryFlag、bIEEE80211H、IS_RRM_ENABLE | | 是否添加Country IE |
| 893 | `os_alloc_mem(NULL, (UCHAR **)&TmpFrame, 256)` | `include/os/rt_linux.h` → `kmalloc` | 分配临时缓冲区256B |
| 896 | `NdisZeroMemory(TmpFrame, 256)` | → `memset` | 清空缓冲区 |
| 899 | `BuildBeaconChList(pAd, wdev, TmpFrame, &TmpLen2)` | `EXT_BUILD_CHANNEL_LIST` | 外部通道列表 |
| 907 | `get_reg_class_list_for_6g(pAd, wdev->PhyMode, reg_class_value)` | | 6G regulatory class列表 |
| 917-929 | `MakeOutgoingFrame` + 6G OpExtIdentifier | | 6G操作扩展IE |
| 934 | `GetCuntryMaxTxPwr(pAd, wdev->PhyMode, wdev, op_ht_bw)` | | 获取国家最大发射功率 |
| 936 | `MaxTxPower = MAX_TRANSMIT_POWER` | L32: `#define MAX_TRANSMIT_POWER 30` | 硬编码30dBm |
| 938-972 | 遍历pChDesc（5G/2G通道描述符）→ MakeOutgoingFrame序列化 | | 通道三元组(FirstChannel, NumOfCh, MaxTxPower) |
| 980 | `IS_MBO_ENABLE(wdev)` | MBO_SUPPORT | MBO环境标志 |
| 985-1008 | MakeOutgoingFrame组合Country IE | | CountryCode + Environment + 通道列表 |

**返回值处理**: 通过`*pFrameLen`更新
**错误路径**: L912-913 `TmpFrame==NULL`→return; L954-958 `pChDesc==NULL`→return
**内存管理**: `os_alloc_mem` @L893 → `os_free_mem` @L1011
**锁**: 无

---

### 2.11 `MakeChReportIe` (L1020-1060)

**入口** → `VOID MakeChReportIe(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, ULONG *pFrameLen, UCHAR *pBeaconFrame)`

| 行号 | 调用 | 定义点 | 说明 |
|------|------|--------|------|
| 1031-1034 | `InsertChannelRepIE(pAd, ...)` | `DOT11K_RRM_SUPPORT` | RRM通道报告IE → **有源码** |
| 1046-1058 | `MakeOutgoingFrame` + rclass32/rclass33硬编码 | 非RRM路径 | 802.11n D2.0 Annex J 通道集 |

**返回值处理**: 通过`*pFrameLen`更新

---

### 2.12 `MakeExtSuppRateIe` (L1062-1068)

**入口** → `VOID MakeExtSuppRateIe(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, ULONG *pFrameLen, UCHAR *pBeaconFrame)`

| 行号 | 调用 | 说明 |
|------|------|------|
| 1066 | `build_support_ext_rate_ie(wdev, rate->sup_rate_len, rate->ext_rate, rate->ext_rate_len, pBeaconFrame + *pFrameLen)` | 构建扩展支持速率IE |

**返回值处理**: 帧长度增量通过 `*pFrameLen` 更新

---

### 2.13 `MakeTransIe` (L1070-1085) — HOSTAPD_OWE_SUPPORT

**入口** → `VOID MakeTransIe(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, struct _BSS_STRUCT *pMbss, ULONG *pFrameLen, UCHAR *pFrame)`

| 行号 | 调用 | 说明 |
|------|------|------|
| 1078-1080 | `MakeOutgoingFrame(pFrame+FrameLen, &TmpLen, pMbss->TRANSIE_Len, pMbss->TRANS_IE, END_OF_ARGS)` | OWE过渡IE |

---

### 2.14 `MakePwrConstraintIe` (L1087-1179)

**入口** → `VOID MakePwrConstraintIe(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, ULONG *pFrameLen, UCHAR *pBeaconFrame)`

| 行号 | 调用 | 说明 |
|------|------|--------|
| 1101-1105 | IEEE80211H/RRM条件 | 是否包含功率约束IE |
| 1110-1115 | `MakeOutgoingFrame(..., PwrConstraintIE, ...)` | Power Constraint IE (IE=32) |
| 1117-1121 | `InsertTpcReportIE(pAd, pBeaconFrame+FrameLen, &FrameLen, GetMaxTxPwr(pAd), 0)` | TPC Report IE (IE=35) → **有源码** |
| 1123-1137 | `build_txpwr_envelope` + `MakeOutgoingFrame` | VHT/HE/BE发送功率包络IE (IE=195) |
| 1139-1152 | `build_txpwr_envelope_eirp_psd` (6G+非AFC Standard Power) | 6G EIRP PSD包络 |
| 1154-1173 | `is_afc_in_run_state` + AFC LP_SP_COEX分支 | AFC共存模式额外IE |
| 1166 | `build_txpwr_envelope_eirp` | AFC EIRP包络 |

**返回值处理**: 通过`*pFrameLen`更新

---

### 2.15 `ComposeBcnPktTail` (L1181-1461) — Beacon尾部IE组装器（所有IE的调度入口）

**入口** → `VOID ComposeBcnPktTail(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, ULONG *pFrameLen, UCHAR *pBeaconFrame, BOOLEAN bcn)`

**调用链（按调用顺序）**:

| 行号 | 调用 | 文件:行号 | 说明 | 有源码 |
|------|------|-----------|------|----------|
| 1217-1219 | `vht_ie_info` 填充 | | frame_subtype=BEACON, channel, phy_mode, wdev | |
| 1221 | `MakeCountryIe(pAd, wdev, &FrameLen, pBeaconFrame)` | 本文件L879 | Country IE | |
| 1223 | `MakePwrConstraintIe(pAd, wdev, &FrameLen, pBeaconFrame)` | 本文件L1087 | 功率约束IE | |
| 1224-1225 | pDot11h==NULL→return | | **静默返回**（不设置错误标志） | |
| 1229-1236 | 初始化CSAIE偏移量 | `CONFIG_AP_SUPPORT` | bcn_buf CSA/EHT位置重置 | |
| 1238 | `MakeCSAIe(pAd, wdev, bcn, &FrameLen, pBeaconFrame)` | `common/cmm_info_element.c:500` | 通道切换通告IE | |
| 1242 | `mbss_11v_tim_ie_handle(pAd, wdev, pMbss, pBeaconFrame, &FrameLen)` | `DOT11V_MBSSID_SUPPORT` | 多BSSID 11v TIM IE | 条件编译 |
| 1247 | `RRM_InsertRRMEnCapIE(pAd, wdev, pBeaconFrame+FrameLen, &FrameLen, apidx)` | `DOT11K_RRM_SUPPORT` | RRM能力IE | 条件编译 |
| 1251 | `MakeChReportIe(pAd, wdev, &FrameLen, pBeaconFrame)` | 本文件L1020 | 通道报告IE | |
| 1253 | `MakeFtMdIe(pAd, wdev, apidx, &FrameLen, pBeaconFrame)` | `DOT11R_FT_SUPPORT` | FT移动域ID IE | 条件编译 |
| 1257-1260 | `MakeErpIE(pAd, wdev, &FrameLen, pBeaconFrame)` | 本文件L463 | ERP IE（仅在2.4G+非B模式时添加） | |
| 1262 | `MakeExtSuppRateIe(pAd, wdev, &FrameLen, pBeaconFrame)` | 本文件L1062 | 扩展支持速率IE | |
| 1263 | `build_rsn_ie(pAd, wdev, pBeaconFrame+FrameLen)` | `common/cmm_info_element.c:943` | RSN IE (WPA2/WPA3) | |
| 1264 | `ComposeWPSIE(pAd, wdev, &FrameLen, pBeaconFrame)` | 本文件L411 | WPS IE | |
| 1267 | `MakeTransIe(pAd, wdev, pMbss, &FrameLen, pBeaconFrame)` | 本文件L1071 | OWE Transition IE | |
| 1271 | `MakeQBSSLoadIe(pAd, wdev, pMbss, apidx, &FrameLen, pBeaconFrame)` | `AP_QLOAD_SUPPORT` | QBSS负载IE | 条件编译 |
| 1276 | `MakeHotSpotIE(wdev, &FrameLen, pBeaconFrame)` | 本文件L854 | HotSpot 2.0 IE | |
| 1281 | `MakeRoamingConsortiumIe(pAd, wdev, &FrameLen, pBeaconFrame)` | `CONFIG_DOT11U_INTERWORKING` | 漫游联盟IE | 条件编译 |
| 1287 | `MakeHTIe(pAd, wdev, &FrameLen, pBeaconFrame)` | 本文件L756 | HT IE (802.11n) | |
| 1290 | `build_vht_ies(pAd, &vht_ie_info)` | `protocol/ac/mgmt_vht.c:1493` | VHT IE (802.11ac) | |
| 1296 | `MakeWfaCapaIe(pAd, wdev, apidx, &FrameLen, pBeaconFrame)` | `QOS_R2` | WFA Capability IE | 条件编译 |
| 1302 | `build_extended_cap_ie(pAd, &vht_ie_info)` | | 扩展能力IE | |
| 1310-1318 | `RRM_InsertQuietIE`, `RRM_InsertBssACDelayIE`, `RRM_InsertBssAvailableACIE` | `DOT11K_RRM_SUPPORT` | RRM IE系列 | 条件编译 |
| 1324 | `add_beacon_he_ies(wdev, pBeaconFrame, FrameLen)` | `DOT11_HE_AX` → 声明: `include/he.h:249` | HE IE (802.11ax) | 条件编译 |
| 1331-1334 | `MakeMboIE` / `MakeMboOceIE` | `MBO_SUPPORT/OCE_SUPPORT` | MBO/OCE IE | 条件编译 |
| 1342 | `MakeMAPIe(pAd, wdev, &FrameLen, pBeaconFrame)` | `CONFIG_MAP_SUPPORT+WAPP_SUPPORT` | MAP IE | 条件编译 |
| 1347 | `MakeDPPVendorIe(pAd, wdev, &FrameLen, pBeaconFrame)` | `DPP_R2_SUPPORT` | DPP Vendor IE | 条件编译 |
| 1353-1385 | `CUSTOMER_VENDOR_IE_SUPPORT` | `hc_get_chip_cap` + 长度检查 + `MakeOutgoingFrame` | 客户厂商特定IE | |
| 1391 | `oce_build_ies(pAd, &vht_ie_info, TRUE)` | `OCE_FILS_SUPPORT` | OCE FILS IE | 条件编译 |
| 1394-1395 | `build_rsnxe_ie(wdev, &wdev->SecConfig, pBeaconFrame+FrameLen)` | | RSNXE IE (WPA3 SAE) | |
| 1397 | `bss_mngr_query_rnr_ie(wdev, pBeaconFrame+FrameLen)` | | 简化邻居报告RNR IE → **bss_mngr模块边界** | |
| 1400-1432 | `DOT11_EHT_BE` ML IE | `eht_add_beacon_ies` + `build_mtk_tlv1_vendor_ie` | EHT/BE MLO IE | 条件编译 |
| 1435-1439 | `build_rsn_override_ie` | `CFG_RSNO_SUPPORT` | RSN覆盖IE | 条件编译 |
| 1442 | `build_vendor_ie(pAd, wdev, pBeaconFrame+FrameLen, VIE_BEACON)` | | 厂商特定IE | |
| 1446 | `build_wmm_cap_ie(pAd, &vht_ie_info)` | | WMM Capability IE | |
| 1450 | `build_mtk_tlv1_vendor_ie(pAd, wdev, ..., VIE_BEACON, BIT(MEDIATEK_TLV1_TYPE1))` | `MLR_SUPPORT` | MTK MLO Vendor IE (MLR) | |
| 1456-1457 | `build_bcn_mmie(&wdev->SecConfig.bcn_prot_cfg, pBeaconFrame+FrameLen)` | `BCN_PROTECTION_SUPPORT` | Beacon保护MMIE（必须是最后一个IE） | |

**关键错误路径**:
- L1209-1213: `pMbss == NULL` → return（不更新`*pFrameLen`，不报错给调用方）
- L1224-1225: `pDot11h == NULL` → return（不更新`*pFrameLen`，**静默失败**）

**锁**: L1353 `RTMP_SPIN_LOCK(&pAd->ApCfg.MBSSID[apidx].ap_vendor_ie.vendor_ie_lock)` + L1385 RTMP_SPIN_UNLOCK（`CUSTOMER_VENDOR_IE_SUPPORT`）
**内存**: 无直接分配（子函数各自管理）

---

### 2.16 `updateBeaconRoutineCase` (L1462-1554)

**入口** → `VOID updateBeaconRoutineCase(RTMP_ADAPTER *pAd, BOOLEAN UpdateAfterTim)`

| 行号 | 调用 | 说明 |
|------|------|------|
| 1477 | `get_default_wdev(pAd)` | `common/wdev.c:67` → 返回主BSS wdev |
| 1478-1482 | wdev==NULL→return | 错误路径 |
| 1484-1487 | `wlan_config_get_ht_bw`, `wlan_config_get_ext_cha`, `wlan_operate_get_ht_bw`, `wlan_operate_get_ext_cha` | 带宽/扩展通道配置vs运行值 |
| 1489-1504 | MBSS_DTIM_SUPPORT DTIM递减 | 多BSS DTIM计数递减 |
| 1507 | `QBSS_LoadIsAlarmIssued(pAd)` | `AP_QLOAD_SUPPORT` | QBSS负载告警 |
| 1510-1544 | BSS 2040 Coexistence逻辑 | 40MHz干扰检测→动态切换20/40MHz |
| 1519 | `wlan_config_get_ch_band(wdev) == CMD_CH_BAND_24G` | 仅在2.4G执行 |
| 1527-1528 | `wlan_operate_get_ht_bw/ext_cha` | 保存当前带宽设置 |
| 1534-1536 | `wlan_operate_set_ht_bw(wdev, HT_BW_20, EXTCHA_NONE)` / `wlan_operate_set_ht_bw(wdev, cfg_ht_bw, cfg_ext_cha)` | 切换到20MHz或恢复配置带宽 |
| 1543 | `pAd->CommonCfg.Bss2040CoexistFlag |= BSS_2040_COEXIST_INFO_NOTIFY` | 设置通知标志 |
| 1548-1553 | 遍历`WDEV_NUM_MAX` wdev_list | 对每个有效wdev调用 `MakeBeacon(pAd, wdev, UpdateAfterTim)` |

**返回值处理**: VOID，无返回值
**错误路径**: L1478-1482 get_default_wdev==NULL→return

---

### 2.17 `UpdateBeaconHandler` (L1556-1710) — Beacon更新统一入口

**入口** → `VOID UpdateBeaconHandler(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, BCN_UPDATE_REASON reason)`

| 行号 | 调用 | 定义点 | 说明 |
|------|------|--------|------|
| 1564 | `in_interrupt()` | Linux kernel `include/linux/preempt.h` | 判断是否在中断上下文 |
| 1565-1569 | wdev==NULL检查 | | caller:%pS 打印调用者 |
| 1573-1590 | `DOT11V_MBSSID_SUPPORT`: `mbss_11v_get_tx_wdev(pAd, wdev, &pAd->ApCfg.MBSSID[wdev->func_idx], &bMakeBeacon)` | | 11v多BSSID→转发到发送wdev |
| 1594-1598 | `CONFIG_6G_AFC_SUPPORT`: `afc_beacon_init_handler(pAd, wdev)` | | 6G AFC Beacon初始化 |
| 1600-1607 | `DFS_SLAVE_SUPPORT`: SLAVE_BEACON_STOPPED检查 | | DFS从设备beacon停止 |
| 1609-1611 | `RtmpOsGetNetDevName(pAd->net_dev)` | | 打印网络设备名 |
| 1613-1618 | `WDEV_WITH_BCN_ABILITY(wdev)` | 宏 `include/rtmp.h:2188` | 无beacon能力的wdev→goto end |
| 1620-1625 | `WDEV_BSS_STATE(wdev) < BSS_READY` | 宏 `include/common/wifi_sys_info.h:152` | BSS未就绪→goto end |
| 1627-1641 | CSA计数期间非CSA更新忽略 | `pDot11h->csa_ap_bitmap` + `bss_mngr_is_in_mlo_csa` | CSA周期保护 |
| 1644-1683 | `BCN_UPDATE_INIT` / `BCN_UPDATE_ENABLE_TX` 处理 | | init: `bcn_buf_init`; enable_tx: 记录BcnInitedRnd |
| 1651 | `bcn_buf_init(pAd, wdev)` | 本文件L181 | beacon缓冲区初始化 |
| 1660-1663 | `pBcnCheckInfo->BcnInitedRnd` | | 记录beacon活跃轮次 |
| 1685-1695 | `CONVERTER_MODE_SWITCH_SUPPORT` | | 转换器模式下的伪状态检查 |
| 1700-1703 | BPCC路径: `bcn_bpcc_ct_switch(pAd, wdev, BCN_BPCC_LEGACY_BCN, reason)` | 本文件L3292 | 条件：reason=IE_CHG + BcnBPCC_Init + 非CRIT_UPD |
| 1706 | **`HW_BEACON_UPDATE(pAd, wdev, (UCHAR)reason)`** | `hw_ctrl/hw_ctrl_cmd.c:1108` | 硬件Beacon更新→**MCU 命令边界（有源码，走 AndesSendCmdMsg）** |

#### `HW_BEACON_UPDATE` 深入追溯（hw_ctrl_cmd.c:1108-1124）
```
VOID HW_BEACON_UPDATE(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, UCHAR UpdateReason) {
    MT_UPDATE_BEACON rMtUpdateBeacon = {.wdev = wdev, .UpdateReason = UpdateReason};
    ret = HW_CTRL_BASIC_ENQ(pAd, HWCMD_TYPE_RADIO, HWCMD_ID_UPDATE_BEACON,
                             sizeof(MT_UPDATE_BEACON), &rMtUpdateBeacon);
}
```
- `HW_CTRL_BASIC_ENQ` → 硬件命令队列入队
- `HWCMD_ID_UPDATE_BEACON` → MCU固件处理
- **结论**: **明确有源码** — 一旦入队hw命令队列，后续由MTK MCU固件处理

**返回值处理**: VOID，无返回值
**错误路径**:
- L1568: wdev==NULL→return
- L1581-1585: func_idx越界→return
- L1595-1597: afc_beacon_init_handler失败→return
- L1602-1606: DFS_SLAVE slave beacon stopped→return
- L1614-1618: WDEV_WITH_BCN_ABILITY=false→goto end→return
- L1628-1641: CSA计数中+非CSA更新→goto end→return
- L1651-1654: bcn_buf_init失败→goto end→return
- L1669-1673: stop_tx使能+非ENABLE_TX→goto end→return
- L1689-1694: converter mode伪状态→return
- L1700-1703: BPCC路径→return（不继续执行HW_BEACON_UPDATE）

**关键变量**:
- `is_in_interrupt` (L1564): 中断上下文标记
- `pDot11h` (L1561): 802.11h管理指针
- `reason` (L1559): Beacon更新原因枚举

---

### 2.18 `_bcn_bpcc_get_value_by_key` (L1712-1766)

**入口** → `static BOOLEAN _bcn_bpcc_get_value_by_key(RTMP_STRING *key, RTMP_STRING *dest, UINT32 dest_size, RTMP_STRING *buffer)`

| 行号 | 调用 | 说明 |
|------|------|------|
| 1720 | `strlcpy(temp_buf1, key, strlen(key) + 1)` | 字符串复制 |
| 1721 | `strncat(temp_buf1, "=", strlen("="))` | 拼接"="构造"key=" |
| 1724 | `rtstrstr(buffer, temp_buf1)` | 搜索键 |
| 1732 | `rtstrstr(start_ptr, ",")` | 查找值结束（逗号分隔） |
| 1749 | `NdisMoveMemory(temp_buf2, start_ptr, end_ptr - start_ptr)` | 复制键值对 |
| 1753 | `rtstrstr(temp_buf2, "=")` | 定位"="后的值 |
| 1762-1763 | `NdisZeroMemory` + `strlcpy(dest, ptr, dest_size)` | 复制值到输出 |

**返回值**: TRUE(找到) / FALSE(未找到)
**错误路径**: L1725-1729 start_ptr==NULL→return FALSE; L1733-1740 end_ptr==NULL或无效→return FALSE; L1742-1746 长度超限→return FALSE; L1754-1755 "="未找到→return FALSE

---

### 2.19 `_bcn_bpcc_info_dump` (L1768-1894)

**入口** → `static VOID _bcn_bpcc_info_dump(struct wifi_dev *wdev, BOOLEAN detail, BOOLEAN reset, BOOLEAN ignore_hist)`

| 行号 | 调用 | 说明 |
|------|------|------|
| 1780-1782 | `NdisAcquireSpinLock/ReleaseSpinLock(&pAd->BPCC_CmdQLock)` | 读取BPCC命令队列大小 |
| 1784 | `OS_SEM_LOCK(&wdev->BcnBPCCLock)` | 获取BPCC锁 |
| 1804-1817 | `MTWF_PRINT(...)` | 概览统计信息打印 |
| 1819-1869 | detail分支：详细统计信息打印 | 含ANSI颜色码 |
| 1871-1892 | reset分支：清零所有统计计数器 | memset操作 |
| 1893 | `OS_SEM_UNLOCK(&wdev->BcnBPCCLock)` | 释放BPCC锁 |

**返回值**: VOID
**错误路径**: L1774-1778 wdev/wdev->BcnBPCC_Init/pAd任一无效→return

---

### 2.20 `_bcn_bpcc_available_tx_wdev` (L1896-1923)

**入口** → `static struct wifi_dev *_bcn_bpcc_available_tx_wdev(RTMP_ADAPTER *pAd, struct wifi_dev *wdev)`

| 行号 | 调用 | 说明 |
|------|------|------|
| 1903 | `mbss_11v_get_tx_wdev(pAd, wdev, &pAd->ApCfg.MBSSID[wdev->func_idx], &bMakeBeacon)` | `DOT11V_MBSSID_SUPPORT` 获取11v发送wdev |
| 1905 | `OS_SEM_LOCK(&wdev->BcnBPCCLock)` | bpcc锁 |
| 1912 | `OS_SEM_UNLOCK(&wdev->BcnBPCCLock)` | bpcc解锁 |
| 1916-1921 | `!wdev->BcnBPCC_Init` → `return NULL` | BPCC未初始化 |

**返回值**: wdev指针（可用）或 NULL（BPCC未初始化）

---

## 3. 条件编译全分支标注

| 宏 | 涉及行 | 功能 | 编译状态推测 |
|----|--------|------|-------------|
| `CONFIG_AP_SUPPORT` | 29,414-426,477-479,1186-1215,1222-1250,1299-1338,1573 | AP模式支持 | **编译**（核心功能） |
| `CONFIG_ATE` | 140-147,4084-4095 | ATE测试模式 | 当前配置未编译 |
| `WDS_SUPPORT` | 155-163,4102-4109 | WDS支持 | **编译** |
| `DOT11K_RRM_SUPPORT` | 164-171,890,975-978,1024-1034,1103,1245-1249,1304-1321 | 802.11k RRM | **编译** |
| `QUIET_SUPPORT` | 165-170,1307-1313 | RRM Quiet | 未确定 |
| `BCN_V2_SUPPORT` | 185-187,198-205,1359-1366,1817-1819,1830-1838,1868-1869,1884-1916 | 1.5k Beacon V2 | **编译** |
| `DOT11_EHT_BE` | 192-194,1230-1235,1400-1433,1632 | 802.11be EHT | **编译** |
| `MT_MAC` | 211-214,226-237,480-496 | Mediatek MAC | **编译** |
| `A_BAND_SUPPORT` | 333-340,492-754,1190-1191 | 5G频段 | **编译** |
| `GN_MIXMODE_SUPPORT` | 341-349 | G/N混合模式 | 未确定 |
| `OCE_SUPPORT` | 350-355,1327-1336 | OCE | 未确定 |
| `RT_CFG80211_SUPPORT` | 277-280,356-361,1195-1199,1330-1333,1350 | cfg80211 | **编译** |
| `CONFIG_RA_PHY_RATE_SUPPORT` | 362-367 | RA PHY速率 | 未确定 |
| `CONFIG_6G_SUPPORT` | 371-395 | 6G支持 | **编译** |
| `CONFIG_6G_AFC_SUPPORT` | 383-389,1140-1173,1593-1598 | 6G AFC | **编译** |
| `CFG_BIG_ENDIAN` | 310-313,397-401,765-768,792-818,301-302 | 大端字节序 | 当前配置未编译 |
| `WIFI_DIAG` | 404-406 | Wi-Fi诊断 | 未确定 |
| `IGMP_TVM_SUPPORT` | 328-331 | IGMP TVM IE | 未确定 |
| `WSC_AP_SUPPORT` | 444-459 | WSC AP | 未确定 |
| `DOT1X_SUPPORT` | 447-448 | 802.1X | 未确定 |
| `DISABLE_HOSTAPD_BEACON` | 429-430 | 禁用hostapd beacon | 未确定 |
| `DOT11_N_SUPPORT` | 616-751,821-851,1284-1293,4077-4082 | 802.11n | **编译** |
| `DOT11N_DRAFT3` | 821-849,4078-4081 | 802.11n draft 3 | 未确定 |
| `ZERO_PKT_LOSS_SUPPORT` | 604-610,630-683 | 零丢包 | 未确定 |
| `DOT11_VHT_AC` | 504-506,535-560,685-748,1288-1291 | 802.11ac VHT | **编译** |
| `DOT11_HE_AX` | 507-509,562-583,686-687,734-736,1123-1125,1322-1325,1809-1812 | 802.11ax HE | **编译** |
| `CONFIG_HOTSPOT` | 853-877,1273-1278 | HotSpot 2.0 | 未确定 |
| `EXT_BUILD_CHANNEL_LIST` | 898-899 | 外部通道列表 | 未确定 |
| `MBO_SUPPORT` | 979-982,1196-1198,1327-1336 | MBO | 未确定 |
| `AP_QLOAD_SUPPORT` | 1270-1272,1506-1508 | AP负载 | 未确定 |
| `CONFIG_DOT11U_INTERWORKING` | 1280-1282 | 802.11u | 未确定 |
| `DOT11R_FT_SUPPORT` | 1252-1254 | 802.11r FT | 未确定 |
| `DOT11V_MBSSID_SUPPORT` | 1240-1243,1573-1590,1899-1913 | 802.11v多BSSID | **编译** |
| `HOSTAPD_OWE_SUPPORT` | 1070-1085,1266-1268 | OWE过渡模式 | 未确定 |
| `QOS_R2` | 1295-1297 | WFA QoS R2 | 未确定 |
| `CUSTOMER_VENDOR_IE_SUPPORT` | 1352-1386 | 客户厂商IE | 未确定 |
| `OCE_FILS_SUPPORT` | 1388-1392 | OCE FILS | 未确定 |
| `CFG_RSNO_SUPPORT` | 1435-1439 | RSN覆盖 | 未确定 |
| `MLR_SUPPORT` | 1448-1451 | MLR | 未确定 |
| `BCN_PROTECTION_SUPPORT` | 1455-1458,285-287 | Beacon保护 | 未确定 |
| `MBSS_DTIM_SUPPORT` | 1472-1498,1511-1512 | 多BSS DTIM | 未确定 |
| `DFS_SLAVE_SUPPORT` | 1600-1607 | DFS从设备 | 未确定 |
| `CONVERTER_MODE_SWITCH_SUPPORT` | 1685-1695 | 转换器模式 | 未确定 |
| `CONFIG_MAP_SUPPORT` / `WAPP_SUPPORT` | 1340-1344 | MAP/WAPP | 未确定 |
| `DPP_R2_SUPPORT` | 1346-1348 | DPP R2 | 未确定 |
| `CONFIG_STA_SUPPORT` | 482-487,3948-3952,3984-4008,4043-4058 | STA模式 | **编译** |
| `UNALIGNMENT_SUPPORT` | 797-807 | 非对齐访问 | 未确定 |

---

## 4. 函数指针注册和调用位置

| 函数指针名 | 注册位置 | 调用位置 | 有源码 |
|------------|----------|----------|----------|
| `arch_ops->archUpdateBeacon` | `chip/mt7992/mt7992.c:13382` → `MtUpdateBcnToMcuV2`; `mt7990/mt7990.c` → 类似 | `hw_ctrl/cmm_asic.c:423` → `AsicUpdateBeacon` | **MCU固件** — `MtCmdBcnOffloadSet` / `MtCmdBcnV2OffloadSet` |
| `g_int_callback.sem_lock_fn` | 运行时注册 | `OS_SEM_LOCK` 宏 (L240,282,402等) | **闭源回调** — NDIS抽象层 |
| `_bcn_bpcc_CMDHdlrTable[].CmdHdlr` | 本文件L108静态表 | `_bcn_bpcc_CMDHandler` (段2) | 同文件 |

---

## 5. 关键硬件/有源码汇总

### 5.1 MCU 命令边界（有源码）（Hard Barrier）
```
UpdateBeaconHandler → HW_BEACON_UPDATE (hw_ctrl_cmd.c:1108)
  → HW_CTRL_BASIC_ENQ(pAd, HWCMD_TYPE_RADIO, HWCMD_ID_UPDATE_BEACON, ...)
    → MCU固件处理（有源码）
```

### 5.2 Chip ASIC操作边界
```
AsicUpdateBeacon (cmm_asic.c:423)
  → arch_ops->archUpdateBeacon = MtUpdateBcnToMcu / MtUpdateBcnToMcuV2
    → MtCmdBcnOffloadSet / MtCmdBcnV2OffloadSet → FW命令
```

### 5.3 Chip TMAC写入边界
```
write_tmac_info_offload_pkt (mt_cmm_mac.c:243)
  → asic_write_tmac_info_fixed_rate(pAd, wdev, tmac_buf, &mac_info, TransmitSet)
    → 芯片层函数 → 硬件描述符写入
```

### 5.4 OS抽象层边界
| 函数/宏 | 角色 |
|----------|------|
| `NdisAllocateSpinLock` | Linux `spin_lock_init` |
| `NdisFreeSpinLock` | Linux `spin_lock_destroy` |
| `OS_SEM_LOCK/UNLOCK` | Linux `down/up` 信号量 |
| `NdisMoveMemory` | `memcpy` |
| `NdisZeroMemory` | `memset` |
| `os_alloc_mem/os_free_mem` | `kmalloc/kfree` |
| `RTMPAllocateNdisPacket` | NDIS包分配 |
| `GET_OS_PKT_DATAPTR` | `skb->data` |

---

## 6. 有条件声明但未找到定义的函数

| 函数名 | 引用位置 | 定义搜索范围 | 状态 |
|--------|----------|-------------|------|
| `add_beacon_he_ies` | L1324 | 声明在 `include/he.h:249`，未在mt_wifi7 src找到定义 | 可能在闭源库或obj中 |
| `eht_add_beacon_ies` | L1414 | 声明在 `include/eht.h:329` | 同上，闭源obj |
| `bss_mngr_query_rnr_ie` | L1397 | 在 bss_mngr 模块中，同项目其他路径 | 跨模块调用 |
| `afc_beacon_init_handler` | L1595 | `common/afc.c` | AFC模块 |
| `build_extended_cap_ie` | L1302 | 未在追踪范围内找到 | cmm_info_element或有源码 |
| `build_vendor_ie` | L1442 | 本文件或vendor.c | vendor模块 |
| `build_wmm_cap_ie` | L1446 | 未在追踪范围内找到 | cmm_info_element |
| `build_bcn_mmie` | L1456 | 未在追踪范围内找到 | 安全模块 |

---

## 7. 返回值未检查位置

| 位置 | 调用 | 问题 |
|------|------|------|
| L293-294 | `ComposeBcnPktHead` → `FrameLen` | 未检查返回值是否为FALSE（ComposeBcnPktHead返回FALSE表示wdev/pMbss/pDot11h为NULL） |
| L321 | `BcnTimAdd` → `FrameLen +=` | 未检查BcnTimAdd返回值是否为0 |
| L893 | `os_alloc_mem(NULL, &TmpFrame, 256)` | 后续L895检查了非NULL，但分配大小固定256 |
| L1224-1225 | `pDot11h == NULL → return` | 静默返回，调用方(L1238)的`MakeCSAIe`将不会被调用 |
| L1651-1654 | `bcn_buf_init` 返回值 `!= NDIS_STATUS_SUCCESS` | 正确检查但goto end |

---

## 8. 静默错误位置

| 位置 | 说明 |
|------|------|
| **L777-778**: `if (ht_cap == NULL) return;` | `MakeHTIe`中ht_cap为NULL时直接return，不更新`*pFrameLen` |
| **L1224-1225**: `if (pDot11h == NULL) return;` | `ComposeBcnPktTail`中pDot11h为NULL时直接return，后续所有IE(CSA、HT、HE等)全部跳过 |
| **L1209-1213**: `if (pMbss == NULL) return;` | `ComposeBcnPktTail`中pMbss为NULL时直接return，不更新`*pFrameLen` |
| **L1651-1654**: `bcn_buf_init fail → goto end` | 仅goto end，未设置wdev错误状态 |

---

## 9. 涉及的其他模块

| 模块 | 文件 | 段1中的引用 |
|------|------|-------------|
| **hw_ctrl** | `hw_ctrl/hw_ctrl_cmd.c`, `hw_ctrl/hdev_ctrl.c` | `HW_BEACON_UPDATE`, `hc_get_chip_cap`, `hc_get_hw_band_idx` |
| **chip/mcu** | `chip/mcu/andes_mt.c` | `MtUpdateBcnToMcu`/`V2`（通过函数指针） |
| **chip/mt_cmm_mac** | `chip/mt_cmm_mac.c` | `write_tmac_info_offload_pkt`, `asic_write_tmac_info_fixed_rate` |
| **wlan** | `common/wlan_asic.c`/`wlan_if.c` | `wlan_config_get_*`, `wlan_operate_get_*` 系列 |
| **cmm_info_element** | `common/cmm_info_element.c` | `MakeCSAIe`, `build_rsn_ie`, `build_extended_cap_ie` |
| **protocol/ac** | `protocol/ac/mgmt_vht.c` | `build_vht_ies` |
| **feature/mbo** | `feature/mbo/mbo.c` | `MakeMboOceIE` |
| **afc** | `common/afc.c` | `is_afc_in_run_state`, `afc_beacon_init_handler` |
| **wdev** | `common/wdev.c` | `get_default_wdev` |
| **bss_mngr** | 跨模块 | `bss_mngr_query_rnr_ie`, `bss_mngr_is_in_mlo_csa` |
| **chip专用** | `chip/mt7992/mt7992.c`, `chip/mt7990/mt7990.c` | 函数指针注册 `archUpdateBeacon` |
| **os/linux** | `os/linux/cfg80211/cfg80211_ap.c` | cfg80211 beacon接口 |
| **vendor** | `common/vendor.c` | `build_mtk_tlv1_vendor_ie` |

---

## 10. 汇总统计

### 10.1 调用链总条数
段1包含**20个函数定义**，其中直接暴露的公开接口（带EXPORT_SYMBOL的边界）:
- `BeaconTransmitRequired` — 在 `include/bcn.h:184` 有声明
- `MakeBeacon` — `include/bcn.h:179`
- `bcn_buf_init` / `bcn_buf_deinit` — `include/bcn.h`
- `ComposeBcnPktTail` — `include/bcn.h:176`
- `UpdateBeaconHandler` — `include/bcn.h:188`
- `updateBeaconRoutineCase` — `include/bcn.h:217`

实际调用链数（到有源码为止）：约 **35条**（每个被调用的内部函数形成一条分支）

### 10.2 涉及文件清单
1. **本文件**: `common/bcn.c`
2. **头文件**: `include/bcn.h`, `include/rtmp.h`, `include/rtmp_def.h`, `include/hdev_ctrl.h`, `include/hw_ctrl.h`, `include/oce.h`, `include/mbo.h`, `include/rrm.h`, `include/he.h`, `include/eht.h`, `include/vendor.h`, `include/vht.h`, `include/rt_os_util.h`
3. **OS抽象层**: `include/os/rt_linux.h`, `include/os/rt_linux_cmm.h`, `include/os/rt_none.h`
4. **其他模块**: `hw_ctrl/hw_ctrl_cmd.c`, `hw_ctrl/hdev_ctrl.c`, `hw_ctrl/cmm_asic.c`, `chip/mt_cmm_mac.c`, `chip/mcu/andes_mt.c`, `chip/mt7992/mt7992.c`, `common/wdev.c`, `common/cmm_info_element.c`, `common/vendor.c`, `protocol/ac/mgmt_vht.c`, `feature/mbo/mbo.c`, `common/afc.c`

### 10.3 有条件声明无定义的函数
见第6节。关键缺少定义的函数为：
- **`add_beacon_he_ies`** — 声明在 `include/he.h:249`，但在mt_wifi7源码树中未发现实现（可能在预编译obj中）
- **`eht_add_beacon_ies`** — 声明在 `include/eht.h:329`，在源码树中未发现实现（预编译obj）

### 10.4 条件编译宏位置汇总
见第3节。段1中使用条件编译宏 **48个**，其中**核心编译**的有约12个。

### 10.5 函数指针注册和调用位置
见第4节。关键函数指针：
- `arch_ops->archUpdateBeacon` → `MtUpdateBcnToMcu`/`MtUpdateBcnToMcuV2` → FW命令 → **有源码 MCU 命令**

### 10.6 返回值未检查位置
见第7节。**4处**未检查或处理不完整。

### 10.7 静默错误位置
见第8节。**4处**静默错误（调用方无法感知）。
其中最严重：**`ComposeBcnPktTail`** 中 pDot11h==NULL 或 pMbss==NULL 时直接return，导致 `*pFrameLen` 不再更新，调用方 MakeBeacon 使用旧值/错误值继续构建beacon。

### 10.8 涉及的其他模块
见第9节。涉及**12个**跨模块调用。

---

## 11. 调用拓扑图（文本形式）

```
UpdateBeaconHandler (L1556)
  ├── [DOT11V_MBSSID_SUPPORT] mbss_11v_get_tx_wdev
  ├── [CONFIG_6G_AFC_SUPPORT] afc_beacon_init_handler
  ├── bcn_buf_init (L181)
  │     ├── hc_get_chip_cap
  │     ├── NdisAllocateSpinLock
  │     ├── RTMPAllocateNdisPacket
  │     └── bcn_bpcc_init (L3412)
  ├── [BPCC] bcn_bpcc_ct_switch (L3292) → 段2
  └── HW_BEACON_UPDATE (hw_ctrl_cmd.c:1108)
        └── HW_CTRL_BASIC_ENQ → MCU固件 [有源码]

MakeBeacon (L264)
  ├── OS_SEM_LOCK (BcnContentLock)
  ├── GET_OS_PKT_DATAPTR
  ├── ComposeBcnPktHead (L3934, 段2)
  │     ├── MgtMacHeaderInit
  │     ├── MakeOutgoingFrame × 2
  │     └── build_support_rate_ie
  ├── BcnTimAdd (L3908, 段2)
  ├── ComposeBcnPktTail (L1181)
  │     ├── MakeCountryIe (L879)
  │     ├── MakePwrConstraintIe (L1087)
  │     ├── MakeCSAIe (cmm_info_element.c:500)
  │     ├── MakeChReportIe (L1020)
  │     ├── MakeErpIE (L463)
  │     ├── MakeExtSuppRateIe (L1062)
  │     ├── build_rsn_ie (cmm_info_element.c:943)
  │     ├── ComposeWPSIE (L411)
  │     ├── [DOT11N] MakeHTIe (L756)
  │     │     └── MakeOutgoingFrame × 2
  │     ├── [DOT11VHT] build_vht_ies (mgmt_vht.c:1493)
  │     ├── [DOT11HE] add_beacon_he_ies [闭源obj]
  │     ├── [EHT] eht_add_beacon_ies [闭源obj]
  │     ├── build_rsnxe_ie
  │     ├── bss_mngr_query_rnr_ie
  │     ├── build_vendor_ie
  │     ├── build_wmm_cap_ie
  │     └── [BCN_PROT] build_bcn_mmie
  ├── [IGMP_TVM] MakeTVMIE
  ├── write_tmac_info_offload_pkt (mt_cmm_mac.c:243)
  │     └── asic_write_tmac_info_fixed_rate → 芯片硬件 [有源码]
  └── OS_SEM_UNLOCK (BcnContentLock)
```

---

## 12. 追溯结论

**有源码点（6个）**:
1. **`MtCmdBcnOffloadSet` / `MtCmdBcnV2OffloadSet`** — MCU固件命令（贝让加载/更新）
2. **`HW_CTRL_BASIC_ENQ`** — 硬件命令队列（`HWCMD_ID_UPDATE_BEACON`）
3. **`asic_write_tmac_info_fixed_rate`** — TMAC硬件描述符写入
4. **`add_beacon_he_ies`** — HE IE构建函数（声明在he.h但实现仅在预编译obj中）
5. **`eht_add_beacon_ies`** — EHT IE构建函数（同上，声明在eht.h但实现预编译）
6. **NDIS/OS抽象层**（`NdisAllocateSpinLock`、`os_alloc_mem`、`RTMPAllocateNdisPacket`等）— 最终映射到Linux内核API

**段1追溯范围**：第1-1924行覆盖了 `bcn_bpcc` 基础设施（L1-122）、Beacon状态查询（L123-179）、缓冲区生命周期管理（L181-253）、Beacon帧完整构造（L264-409、L1181-1461）、各个独立IE构造器（L411-1179）、定时更新例程（L1462-1554）、以及统一的Beacon更新入口（L1556-1710），最后是bpcc辅助函数（L1712-1923）。

**关键风险**：`ComposeBcnPktTail` 内部的静默错误（pMbss/pDot11h为NULL时直接return）会导致后续所有IE丢失而不通知调用方。
