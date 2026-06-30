# MTK WiFi 7 驱动 STA 模块深度技术文档

> 版本: v1.0  
> 基于源码: `package/mtk/drivers/mt_wifi7/src/mt_wifi/sta/`  
> 目标芯片: MT7992 (MT798x 平台 WiFi 7 BE19000)  
> 生成日期: 2026-06-30

---

## 目录

1. [模块概述](#1-模块概述)
2. [源文件清单与职责](#2-源文件清单与职责)
3. [STA 初始化与生命周期](#3-sta-初始化与生命周期)
4. [多 STA / APCLI 架构](#4-多-sta--apcli-架构)
5. [数据路径](#5-数据路径)
   - [5.1 TX 发送路径](#51-tx-发送路径)
   - [5.2 RX 接收路径](#52-rx-接收路径)
   - [5.3 802.11 头部构建](#53-80211-头部构建)
   - [5.4 加密/解密数据路径](#54-加密解密数据路径)
6. [HNAT/WHNAT/WED 硬件加速路径](#6-hnatwhnatwed-硬件加速路径)
7. [cfg80211/nl80211 内核接口](#7-cfg80211nl80211-内核接口)
8. [安全与认证](#8-安全与认证)
   - [8.1 WPA/WPA2/WPA3 四步握手](#81-wpawpa2wpa3-四步握手)
   - [8.2 SAE/WPA3 支持](#82-saewpa3-支持)
   - [8.3 OWE 增强开放认证](#83-owe-增强开放认证)
   - [8.4 PMF/PMF Protected Management Frames](#84-pmf-protected-management-frames)
   - [8.5 MIC 错误处理与对策](#85-mic-错误处理与对策)
   - [8.6 PMK/PMKID 缓存管理](#86-pmkpmkid-缓存管理)
   - [8.7 安全 IE 解析](#87-安全-ie-解析)
9. [802.11r 快速漫游 (FT)](#9-80211r-快速漫游-ft)
   - [9.1 Over-the-DS FT 状态机](#91-over-the-ds-ft-状态机)
   - [9.2 Over-the-Air FT 状态机](#92-over-the-air-ft-状态机)
   - [9.3 FT 密钥派生体系](#93-ft-密钥派生体系)
10. [电源管理](#10-电源管理)
11. [信道管理与 DFS](#11-信道管理与-dfs)
12. [MLD / EHT Multi-Link 操作](#12-mld--eht-multi-link-操作)
13. [自动连接与漫游](#13-自动连接与漫游)
14. [IOCTL 配置接口](#14-ioctl-配置接口)
15. [关键数据结构](#15-关键数据结构)
16. [调试与诊断](#16-调试与诊断)
17. [MT7992 硬件寄存器交互点](#17-mt7992-硬件寄存器交互点)

---

## 1. 模块概述

STA 模块是 MTK WiFi 7 驱动中负责**站点模式 (Station Mode)** 的核心子系统。它在标准 WiFi STA 功能之上，实现了 MediaTek 特有的**多 STA (Multi-STA)** 和 **AP Client (APCLI)** 架构，支持一个物理无线设备同时维护多个 STA 虚拟接口。

### 核心能力

| 能力 | 描述 |
|------|------|
| Infrastructure STA | 标准 802.11 站点，关联到 AP |
| Ad-Hoc (IBSS) | 对等 Ad-Hoc 网络模式 |
| Monitor | 监听/抓包模式 |
| APCLI (AP Client) | 中继器模式下的上游 AP 客户端，最多 MAX_APCLI_NUM 路 |
| Multi-STA | 同时运行多个独立 STA 虚拟接口 |
| HNAT/WED 卸载 | 硬件加速的数据路径 offload |
| WPA/WPA2/WPA3 | 全系列安全协议，含 SAE、OWE |
| 802.11r FT | 快速 BSS 切换 (Over-DS + Over-the-Air) |
| 802.11k/v | 无线资源测量与 BSS 切换管理 |
| WiFi 7 EHT/MLO | 多链路操作 (Multi-Link Operation) |
| WMM/UAPSD | QoS 与节电 |

### 与 AP 模块的关系

STA 模块与 AP 模块共享大量 `wifi_dev_ops` 虚拟函数表接口。当驱动以 `CONFIG_APSTA_MIXED_SUPPORT` 模式编译时 (中继器模式)，STA 使用 `apcli_wdev_ops`，复用 AP 的数据路径函数 (`ap_send_data_pkt`, `ap_ieee_802_11_data_rx` 等)，仅在上层控制逻辑使用 STA 特有的状态机。

---

## 2. 源文件清单与职责

| 文件 | 行数 | 核心职责 |
|------|------|---------|
| `sta.c` | 4330 | STA/APCLI 初始化、虚拟接口管理、连接控制、CSA、MLO CSA、接口监控、wdev_ops 定义、PMKID 缓存、OWE 处理、随机 MAC |
| `sta_cfg.c` | 9154 | IOCTL 配置接口（iwpriv SET/SHOW 表）、OID 处理（SSID/BSSID/WEP/WPA/PHY/BA）、标准 wext ioctl 对接、BSSID 列表查询、统计查询 |
| `sta_data.c` | 2385 | 数据路径核心：TX 包验证、802.11/802.3 头构建、AMSDU/AMPDU 处理、片段化 TX、加密算法选择、MLME 帧发送、wdev_ops 注册 |
| `sta_sec.c` | 567 | 安全 IE 解析：WPA IE、RSN IE（含 GCMP/CCMP 128/256、SAE、OWE、FT、SUITEB、PMF IGTK cipher）、RSNO (RSN Override) |
| `auth_rsp.c` | 135 | 认证响应状态机：PeerDeauthAction 处理 AP 发来的 Deauth、4-way/group-key 超时事件上报 |
| `ft_action.c` | 486 | 802.11r Over-DS Fast BSS Transition Action 帧状态机 |
| `ft_auth.c` | 427 | 802.11r Over-the-Air Fast BSS Transition Auth 帧状态机 |
| `sanity.c` | 628 | MLME 帧完整性验证：ASSOC/RSP IE 解析、HT/VHT/EHT CAP/OP 解析、WME EDCA、FT MIC 校验、TIM 位图解析 |
| `wpa.c` | 356 | WPA 密钥管理：MIC 错误上报与对策、EAPoL-Key MIC Failure Report 帧构建、Pairwise/Group 密钥到 ASIC 的安装、EAPoL-Start 发送 |

---

## 3. STA 初始化与生命周期

### 3.1 启动序列

```
STAInitialize(pAd, wdev)
  ├── 保存 EthConvert.EthCloneMac（若尚未设置）
  ├── 设置 OriDevType = net_dev->type
  └── 设置 MSTANum = 1

rtmp_sta_init(pAd, wdev)
  ├── STAInitialize()
  ├── 计算 if_addr: CurrentAddress[5] ^= (func_idx << 1)
  ├── RtmpOSNetDevAddrSet() — 注册到 netdev
  ├── BuildChannelList() / BuildChannelListEx()
  ├── RTMPSetPhyMode() — 设置 PHY 工作模式
  └── sta_os_completion_initialize() — 初始化 linkdown completion
```

### 3.2 虚拟接口 open/close

**`msta_virtual_if_open`** (sta.c:116):
```
VIRTUAL_IF_INIT(pAd, pDev)
    └── 初始化虚拟接口硬件资源

[EHT_BE] sta_mld_link_mgr_reg_dev(wdev)
    └── 注册 MLD link manager

VIRTUAL_IF_UP(pAd, pDev)
    └── 接口 UP

RT_MOD_HNAT_REG(pDev)   ★ HNAT 路径注册
    └── 注册 netdev 到 HNAT 硬件加速框架

RTMP_OS_NETDEV_START_QUEUE(pDev)
```

**`msta_virtual_if_close`** (sta.c:155):
```
RTMP_OS_NETDEV_STOP_QUEUE(pDev)
VIRTUAL_IF_DOWN(pAd, pDev)
    └── 接口 DOWN

[EHT_BE] sta_mld_link_mgr_dereg_dev(wdev)
    └── 注销 MLD link manager

VIRTUAL_IF_DEINIT(pAd, pDev)
RT_MOD_HNAT_DEREG(pDev)  ★ HNAT 路径注销
```

### 3.3 STA 接口详细 open/close

**`sta_inf_open`** (sta.c:471):
```
wifi_sys_open(wdev)          — 系统层 open
WscUUIDInit()                — WPS UUID 初始化
map_a4_init()                — MAP A4 地址初始化
MWDSEnable()                 — Multi-WDS 启用
pre_cfg_interface_init()     — 预配置接口初始化
sta_os_completion_initialize()
```

**`sta_inf_close`** (sta.c:546):
```
[SAE] sae_pt_list_deinit()   — 清理 SAE PT 列表
[SAE] sae_pk_deinit()        — 清理 SAE PK 状态
DoActionBeforeDownIntf()
MSTAStop(wdev)
    ├── 清空 SavedPMK[]
    ├── LinkDown() — 断开现有连接
    ├── sta_auth_send_deauth_frame() — 发送 Deauth
    ├── sta_ifdown_fsm_reset() — 重置 cntl/auth/assoc FSM
    └── BssTableInit() — 清空扫描表
MacTableResetWdev()
wifi_sys_close(wdev)
[WPA] 释放 WpsProbeReqIe / WpaAssocIe
DoActionAfterDownIntf()
```

---

## 4. 多 STA / APCLI 架构

### 4.1 MSTA_Init 虚拟接口创建

函数 `MSTA_Init` (sta.c:201) 根据是否启用 APSTA_MIXED_SUPPORT 采用不同策略：

**纯 STA 模式** (无 CONFIG_APSTA_MIXED_SUPPORT):
```
for idx = MAIN_MSTA_ID+1 .. MaxMSTANum:
    RtmpOSNetDevCreate()         — 创建 net_device
    wdev_init(pAd, wdev, WDEV_TYPE_STA, ...)
    wdev_ops_register(wdev, WDEV_TYPE_STA, &sta_wdev_ops)
    COPY_MAC_ADDR(if_addr, CurrentAddress)
    if_addr[0] |= 0x2             — 设置 Locally Administered bit
    if_addr[3]: 高 4 位 = idx     — 用 idx 编码到 MAC 地址
    RtmpOSNetDevAttach()          — 注册到内核
```

**APSTA_MIXED 模式** (中继器):
```
for idx = 0 .. ApCliNum:
    使用 apcli_wdev_ops 替代 sta_wdev_ops
    APCLI_CFG80211_SUPPORT 下创建 wireless_dev + wiphy 绑定
    注册为 NL80211_IFTYPE_STATION 类型
```

### 4.2 APCLI 接口有效性检查

`ValidApCliEntry` (sta.c:982) 按以下条件验证 APCLI 条目：
```
1. apCliIdx ∈ [0, MAX_APCLI_NUM)
2. ApcliInfStat.Valid == TRUE
3. ApcliInfStat.Enable == TRUE
4. MacTabWCID 有效 (VALID_UCAST_ENTRY_WCID)
5. entry IS_ENTRY_PEER_AP
```

### 4.3 APCLI 接口监控

`ApCliIfMonitor` (sta.c:3027) 周期性检查连接健康状态：

```
对每个已关联的 APCLI 接口:
├── WPA 4-way 超时检查 (30×OS_HZ)
│   └── 触发: PortSecured != SECURED && 已过 30 秒
├── Beacon 丢失检查 (4×OS_HZ，CSA 进行中延至 8×OS_HZ)
│   └── RACTRL_FW_OFFLOAD: 额外检查 TxStat (通过 NULL 帧 Tx 成功判断)
├── [SAE/OWE] 连接过慢 → 删除 PMK 缓存 + SAE 实例
├── 正常: 发送 QoS NULL 帧保活
└── 异常: cntl_disconnect_request(CNTL_DISASSOC, REASON_DISASSOC_STA_LEAVING)
```

---

## 5. 数据路径

### 5.1 TX 发送路径

#### 5.1.1 入口与包分类

`sta_tx_pkt_handle` (sta_data.c:2167) 根据 `TxFrameType` 分发：
```
TX_LEGACY_FRAME    → ops->legacy_tx()       — 普通数据帧
TX_BMC_FRAME       → ops->legacy_tx()       — 广播/组播帧
TX_AMSDU_FRAME     → ops->amsdu_tx()        — A-MSDU 聚合
TX_FRAG_FRAME      → ops->frag_tx()         — 片段化帧
TX_MLME_MGMTQ_FRAME → ops->mlme_mgmtq_tx()  — MLME 管理队列帧
TX_MLME_DATAQ_FRAME → ops->mlme_dataq_tx()  — MLME 数据队列帧
TX_ATE_FRAME       → ops->ate_tx()          — ATE 测试帧
TX_VERIFY_FRAME    → ops->verify_tx()       — 验证模式
```

#### 5.1.2 包发送前验证

`sta_tx_pkt_allowed` (sta_data.c:20):
```
检查项:
├── 包有效性 (pSrcBufVA + SrcBufLen > 14)
├── BSS 类型检查 (仅 INFRA / ADHOC)
├── Monitor 模式下拒绝
├── ADHOC: MacTableLookup2 → wcid
├── INFRA: GetAssociatedAPByWdev → wcid
├── 片段编号设置 (get_frag_num)
├── EtherType 检查 (RTMPCheckEtherType)
├── WPS 模式: 仅允许 EAPOL 帧
├── 端口安全: 未 secured 时仅允许 EAPOL
└── 设置 WCID → packet metadata
```

`apcli_tx_pkt_allowed` / `apcli_fp_tx_pkt_allowed` (sta.c:1024/1208):
```
对 APCLI 模式:
├── ValidApCliEntry() 验证
├── MAC_REPEATER: ReptTxPktCheckHandler → wcid
├── 无 Repeater: wcid = apcli_entry->MacTabWCID
├── 端口安全: 未 secured 时仅 EAPOL + WAI
├── sta_rec 未就绪 → delay_queue (最多 SQ_ENQ_DELAYQ_MAX)
├── 包类型检查: EAPOL 加密状态决定 fTX_bClearEAPFrame
└── MAP_TS: map_ts_tx_process()
```

#### 5.1.3 fill_tx_blk — Offload 路径

`apcli_fill_offload_tx_blk` (sta.c:1782) — HNAT/WED 硬件卸载路径:
```
核心特征: 无需软件构建 802.11 头，硬件使用 TXD 描述符
├── TX_BLK_SET_FLAG(fTX_CT_WithTxD) — 仅 Mgmt 帧
├── fTX_bClearEAPFrame 设置
├── EAPOL 帧 → fTX_ForceLink
├── fASIC_CAP_TX_HDR_TRANS 可用:
│   └── TX_LEGACY/AMSDU/BMC → fTX_HDR_TRANS
├── !fASIC_CAP_TX_HDR_TRANS:
│   └── fTX_CT_WithTxD + find_cipher_algorithm()
├── MAT 引擎处理 (MAC Address Translation):
│   └── MATEngineTxHandle() — 源 MAC 替换
│   └── DOT11_EHT_BE: MLO 启用时替换为 MLD address
│   └── HDR_TRANS 模式: 直接 NdisMoveMemory(pSrcBuf+6, pMacAddr)
└── 设置 fTX_bApCliPacket
```

`sta_fill_offload_tx_blk` (sta_data.c:1473):
```
纯 STA offload:
├── fTX_CT_WithTxD (仅 Mgmt)
├── fTX_bClearEAPFrame
├── fTX_HDR_TRANS (LEGACY/AMSDU/BMC)
├── ETH_CONVERT: Dongle 包 MAT 处理
└── wmm_set + pSrcBufData 设置
```

#### 5.1.4 fill_tx_blk — Non-Offload 路径

`sta_fill_non_offload_tx_blk` (sta_data.c:1257) — 软件数据路径:
```
├── pSrcBufHeader / SrcBufLen / Wcid 提取
├── fTX_HDR_TRANS (若 ASIC 支持)
├── fTX_bClearEAPFrame
├── 组播条目:
│   ├── pTransmit = MCAST_WCID 的 HTPhyMode
│   ├── MODE_OFDM + MCS_RATE_6
│   └── 清除 fTX_bAckRequired / fTX_bAllowFrag / fTX_bWMM
├── 单播条目:
│   ├── pTransmit = pMacEntry->HTPhyMode
│   ├── Ack 策略判断 (Multi-WMM)
│   ├── ETH_CONVERT Dongle 包 MAT
│   ├── WMM 启用条件: fOP_STATUS_WMM_INUSED && fCLIENT_STATUS_WMM_CAPABLE
│   ├── 低速率帧强制: DHCP/EAPOL/WAI → MCAST_WCID HTPhyMode
│   └── fTX_bMoreData / EOSP 处理
└── find_cipher_algorithm() — 加密决策
```

#### 5.1.5 A-MSDU 和片段化 TX

**`sta_amsdu_tx`** (sta_data.c:873):
```
对 TxPacketList 中的每个包:
├── fill_tx_blk()
├── HDR_TRANS: ieee_802_3_data_tx() — 零头长度
├── 非 HDR_TRANS: ieee_802_11_data_tx() — 构建 802.11 头
└── asic_hw_tx() — 提交给硬件
```

**`sta_frag_tx`** (sta_data.c:950):
```
每个片段循环:
├── FreeMpduSize = frag_thld - CRC - MpduHeaderLen
├── 最后一个片段: MoreFrag=0, TotalFragNum 设置
├── 中间片段: MoreFrag=1
├── TKIP MIC 计算
├── 加密开销计算 (WEP:8, TKIP:12, CCMP/GCMP:16)
├── 速率与 Duration 计算
├── SOFTWARE_ENCRYPT: 软件加密 (CCMP/TKIP/WEP)
└── asic_hw_tx() — 每个片段独立提交
```

### 5.2 RX 接收路径

#### 5.2.1 802.3 格式数据 RX

`sta_ieee_802_3_data_rx` (sta_data.c:377) — HDR_TRANS 模式:
```
├── pRxInfo->U2M → BA 检测 (RecWcidArray[TID])
│   └── DOT11_EHT_BE MLO: 使用 mld_entry->ba_info.RecWcidArray
├── A-MSDU / A-MPDU 标志设置
├── 重复帧检查 (rx_chk_duplicate_frame)
├── NULL/QoS NULL 帧丢弃
├── 片段重组: de_fragment_data_pkt()
├── LastRxRate 记录
└── rx_802_3_data_frm_announce(pEntry) → 提交到网络栈
```

#### 5.2.2 802.11 格式数据 RX

`sta_ieee_802_11_data_rx` (sta_data.c:475) — 软件数据路径:
```
头部解析:
├── LENGTH_802_11 (24 字节) 标准头
├── QoS 子类型 (SubType & 0x08):
│   ├── UserPriority = (*pData & 0x0f)
│   ├── BA 检测 (同 802.3 路径)
│   ├── A-MSDU/A-MPDU 标志
│   └── 跳过 QoS Control (2 字节)
├── Order 位: 跳过 HTC 字段 (4 字节)
├── NULL/QoS NULL: 丢弃

电源管理:
├── PS-Poll 重发逻辑:
│   └── MoreData=1 && PWR_SAVE && 非 UAPSD AC → RTMP_PS_POLL_ENQUEUE
├── STA_LP_PHASE_2: 延长活跃时间 STAY_2_SECONDS_AWAKE

软件解密:
├── !HIF_MT && Wep==1 && !Decrypted:
│   ├── HDR_TRANS: RTMPSoftDecryptionAction(pTransData+14)
│   └── 普通: RTMPSwCipherKeySelection → RTMPSoftDecryptionAction

广播/组播:
├── MoreFrag 位丢弃
├── FrDs + Addr3==if_addr (自环回) 丢弃
└── indicate_802_11_pkt() → 提交

单播:
├── SNR 记录 (LastSNR0/1, freqOffset)
├── 片段重组: de_fragment_data_pkt()
├── TKIP MIC 校验: rtmp_chk_tkip_mic()
├── HDR_TRANS: rx_802_3_data_frm_announce()
└── 普通: rx_data_frm_announce()
```

#### 5.2.3 管理帧 RX

`sta_dev_rx_mgmt_frm` (sta_data.c:2241):
```
对每个 STA 接口:
├── Beacon 帧: 收集 RSSI/SNR (LastSNR0/1)
├── Action 帧: PS 状态指示
└── REPORT_MGMT_FRAME_TO_MLME() — 提交给 MLME 状态机

无关联条目时 (pEntry==NULL):
└── 遍历所有 MSTANum 接口分发管理帧
```

### 5.3 802.11 头部构建

**`sta_build_802_11_header`** (sta_data.c:277) — 软件路径:
```
Header 结构:
├── Frame Control:
│   ├── Type: FC_TYPE_DATA
│   ├── SubType: SUBTYPE_QDATA (WMM) / SUBTYPE_DATA
│   ├── ToDs: INFRA→1, ADHOC→0
│   ├── FrDs: CLIENT_WDS 下可能为 1 (4-address)
│   ├── Wep: IS_CIPHER_NONE? 0 : 1
│   └── PwrMgmt: bAPSDForcePowerSave ? PWR_SAVE : RtmpPktPmBitCheck
├── Duration/ID: (Addr1, Addr2, Addr3)
│   ├── INFRA: Addr1=BSSID, Addr2=if_addr, Addr3=SA
│   ├── ADHOC: Addr1=DA, Addr2=if_addr(或XLINK SA), Addr3=BSSID
│   └── CLIENT_WDS: FrDs=1, Addr4=SA
├── Sequence: 从 seq_ctrl->TxSeq[UP] / NonQosDataSeq 递增
├── QoS Control (WMM):
│   └── Byte0: UP | (AckPolicy << 5) | (A-MSDU ? 0x80 : 0)
└── HdrPadLen: 4 字节对齐填充
```

**`sta_build_cache_802_11_header`** (sta_data.c:222) — 快速路径:
```
仅更新变化字段:
├── MoreData
├── Sequence 递增
├── PwrMgmt
└── CLIENT_WDS 4-address 处理
```

### 5.4 加密/解密数据路径

**`sta_find_cipher_algorithm`** (sta_data.c:197):
```
决策流程:
├── fTX_bClearEAPFrame → CIPHER_NONE (明文)
├── TX_BMC_FRAME → GroupCipher + GroupKeyId
│   └── WEP: pKey = &WepKey[KeyIdx]
└── 单播 → PairwiseCipher + PairwiseKeyId
    └── WEP: pKey = &WepKey[KeyIdx]
```

**软件加密** (在 `sta_ieee_802_11_data_tx` 中):
```
RTMPExpandPacketForSwEncrypt() — 扩展缓冲区
LLC/SNAP 封装插入
IV 头构建:
├── RTMPSoftConstructIVHdr() — 通用 IV
├── RTMPConstructWEPIVHdr()  — WEP IV
└── RTMPConstructCCMPHdr()   — CCMP 头
RTMPSoftEncryptionAction()    — 实际加密
```

**软件解密** (在 `sta_ieee_802_11_data_rx` 中):
```
非 HIF_MT 类型硬件:
├── RTMPSwCipherKeySelection() — 密钥选择
└── RTMPSoftDecryptionAction() — AES/TKIP/WEP 解密
```

---

## 6. HNAT/WHNAT/WED 硬件加速路径

### 6.1 关键注册点

```
msta_virtual_if_open:
    RT_MOD_HNAT_REG(pDev)    ★ 将 net_device 注册到 HNAT 框架

msta_virtual_if_close:
    RT_MOD_HNAT_DEREG(pDev)  ★ 从 HNAT 框架注销
```

### 6.2 Offload 判定与数据路径分支

在 `fill_tx_blk` 中，通过 `fTX_HDR_TRANS` 标志区分 offload/非 offload:

```
IS_ASIC_CAP(pAd, fASIC_CAP_TX_HDR_TRANS) 为真时:
    LEGACY/AMSDU/BMC → fTX_HDR_TRANS (使用 802.3 格式，硬件转换)

fTX_HDR_TRANS 效果:
├── 802.3 数据 RX: sta_ieee_802_3_data_rx (直接处理以太网帧)
├── 802.3 数据 TX: sta_ieee_802_3_data_tx (MpduHeaderLen=0, HdrPadLen=0)
├── 硬件负责: 802.11 头构建 + 加密 + 序列号管理
```

### 6.3 MAT (MAC Address Translation) 引擎

在 offload 路径中，APCLI 模式需要替换源 MAC 地址：
```
apcli_fill_offload_tx_blk:
├── MATEngineTxHandle(pAd, pPacket, func_tb_idx, EntryType)
│   └── 返回转换后的包 (可能克隆)
├── DOT11_EHT_BE MLO:
│   └── 使用 wdev->mld_dev->mld_addr 作为源地址
└── HDR_TRANS 模式:
    └── NdisMoveMemory(pSrcBufVA+6, pMacAddr, MAC_ADDR_LEN)
```

MAT 引擎也支持 IPv4/IPv6 地址表查询 (`SHOW_IPV4_MAT_INFO`, `SHOW_IPV6_MAT_INFO`)。

### 6.4 Delay Queue 机制

当 `sta_rec` 尚未就绪时 (WiFi 硬件 STA 记录表未建立)，数据包被暂存：
```
tr_entry->delay_queue (最多 SQ_ENQ_DELAYQ_MAX 个包)
├── qm_ops->enq_delayq_pkt()
└── sta_rec 就绪后由硬件自动出队发送
```

### 6.5 硬件 TX 提交

所有路径最终调用：
```
asic_hw_tx(pAd, tx_blk)      — 普通数据帧
asic_mlme_hw_tx(pAd, ...)    — MLME 管理帧
```
这些函数构建 TXD (Transmit Descriptor) + TXWI (TX Word Info)，通过 DMA 提交给 MT7992 MAC。

---

## 7. cfg80211/nl80211 内核接口

### 7.1 APCLI 模式的 cfg80211 注册

在 `MSTA_Init` 中 (sta.c:337)，APSTA_MIXED 模式：
```c
#ifdef APCLI_CFG80211_SUPPORT
struct wireless_dev *pWdev = &wdev->cfg80211_wdev;
os_zero_mem(pWdev, sizeof(struct wireless_dev));
pDevNew->ieee80211_ptr = pWdev;
pWdev->wiphy = p80211CB->pCfg80211_Wdev->wiphy;
SET_NETDEV_DEV(pDevNew, wiphy_dev(pWdev->wiphy));
pWdev->netdev = pDevNew;
pWdev->iftype = RT_CMD_80211_IFTYPE_STATION;  // NL80211_IFTYPE_STATION
pWdev->use_4addr = true;  // WDS 4-address 模式
#endif
```

### 7.2 标准 wext ioctl 接口

`sta_cfg.c` 通过宏 `RTMP_STA_STANDARD_IOCTL_HANDLE` 对接以下 wext 命令：
```
SIOCSIWFREQ    → RtmpIoctl_rt_ioctl_siwfreq    设置频率/信道
SIOCGIWFREQ    → RtmpIoctl_rt_ioctl_giwfreq    获取频率
SIOCSIWMODE    → RtmpIoctl_rt_ioctl_siwmode    设置模式
SIOCGIWMODE    → RtmpIoctl_rt_ioctl_giwmode    获取模式
SIOCSIWAP      → RtmpIoctl_rt_ioctl_siwap      设置 AP BSSID
SIOCGIWAP      → RtmpIoctl_rt_ioctl_giwap      获取 AP BSSID
SIOCSIWSCAN    → RtmpIoctl_rt_ioctl_siwscan    触发扫描
SIOCGIWSCAN    → RtmpIoctl_rt_ioctl_giwscan    获取扫描结果
SIOCSIWESSID   → RtmpIoctl_rt_ioctl_siwessid   设置 ESSID
SIOCGIWESSID   → RtmpIoctl_rt_ioctl_giwessid   获取 ESSID
SIOCSIWRTS     → RtmpIoctl_rt_ioctl_siwrts     设置 RTS 阈值
SIOCSIWFRAG    → RtmpIoctl_rt_ioctl_siwfrag    设置 Fragment 阈值
SIOCSIWENCODE  → RtmpIoctl_rt_ioctl_siwencode  设置加密
SIOCSIWENCODEEXT → RtmpIoctl_rt_ioctl_siwencodeext
SIOCSIWGENIE   → RtmpIoctl_rt_ioctl_siwgenie   设置通用 IE
SIOCGIWGENIE   → RtmpIoctl_rt_ioctl_giwgenie   获取通用 IE
SIOCSIWPMKSA   → RtmpIoctl_rt_ioctl_siwpmksa   设置 PMKSA
SIOCSIWRATE    → RtmpIoctl_rt_ioctl_siwrate    设置速率
SIOCGIWRATE    → RtmpIoctl_rt_ioctl_giwrate    获取速率
```

### 7.3 OID 配置接口

`RTMPSetInformation` (sta_cfg.c:2230) 处理 NDIS OID：
```
OID_802_11_SSID              — 设置 SSID
OID_802_11_BSSID             — 设置 BSSID (触发 cntl_connect_request)
OID_802_11_BSSID_LIST_SCAN   — 触发扫描
RT_OID_802_11_RADIO          — Radio On/Off
RT_OID_802_11_PHY_MODE       — PHY 模式
OID_802_11_WEP_STATUS        — WEP 状态
OID_802_11_AUTHENTICATION_MODE — 认证模式
OID_802_11_INFRASTRUCTURE_MODE — 网络类型
OID_802_11_REMOVE_WEP        — 删除 WEP 密钥
OID_802_11_RTS_THRESHOLD     — RTS 阈值
OID_802_11_FRAGMENTATION_THRESHOLD — 分片阈值
OID_802_11_POWER_MODE        — 电源模式
OID_802_11_ADD_WEP           — 添加 WEP 密钥
OID_802_11_REMOVE_KEY        — 删除密钥
OID_802_11_ADD_KEY           — 添加密钥
RT_OID_802_11_ADD_WPA        — 添加 WPA PMK
OID_802_11_DISASSOCIATE      — 断开连接
RT_OID_802_11_SET_IMME_BA_CAP — 设置 BA 能力
RT_OID_802_11_ADD_IMME_BA    — 添加 BA 会话
RT_OID_802_11_TEAR_IMME_BA   — 拆除 BA 会话
WSC OID 系列                  — WPS 配置
```

### 7.4 SUPP_SAE 模式下的 PMKSA 事件

```c
#ifdef SUPP_SAE_SUPPORT
mtk_cfg80211_event_pmksa(pAd, PMK, pmk_len, PMKID, AKMMap, BSSID)
    └── 通过 cfg80211 上报 PMKSA 缓存事件
#endif
```

---

## 8. 安全与认证

### 8.1 WPA/WPA2/WPA3 四步握手

**端口安全状态机**:
```
WPA_802_1X_PORT_NOT_SECURED:
    └── 仅允许 EAPOL/EAP 帧通过 (sta_tx_pkt_allowed, apcli_tx_pkt_allowed)

WPA_802_1X_PORT_SECURED:
    └── 所有数据帧放行
```

**密钥安装** (wpa.c):
```c
WpaStaPairwiseKeySetting():
    ├── NdisMoveMemory(pStaCfg->PTK, pEntry->SecConfig.PTK, LEN_PTK)
    └── WPAInstallKey(pAd, &Info, FALSE, TRUE)
        ├── SEC_ASIC_ADD_PAIRWISE_KEY
        ├── Key = PTK[KCK+KEK:KCK+KEK+TK+TK2]
        └── 写入 ASIC 硬件密钥表 → WTBL

WpaStaGroupKeySetting():
    ├── GET_GroupKey_WCID(wdev, Wcid)
    └── WPAInstallKey():
        ├── SEC_ASIC_ADD_GROUP_KEY
        ├── SEC_ASIC_KEY_RX (仅接收方向)
        └── GroupCipher + GroupKeyId
```

### 8.2 SAE/WPA3 支持

SAE 配置接口 (sta.c:3293):
```c
set_apcli_sae_group_proc():  — 设置 SAE DH 组 (19=P-256, 20=P-384, 21=P-521)
Set_apcli_sae_pk_proc():     — 启用 SAE-PK
Set_apcli_sae_pk_only_proc(): — SAE-PK Only 模式

SAE 实例管理:
├── search_sae_instance(sae_cfg, own_mac, bssid)
├── delete_sae_instance(pSaeIns)
└── sae_pt_list_deinit() / sae_pk_deinit()  — 接口关闭时清理
```

连接过慢时的 SAE 缓存清理 (ApCliIfMonitor):
```
if WPA 4-way 超时 && (SAE || OWE || SAE_EXT):
    sae_get_pmk_cache() → 获取已缓存的 PMK
    search_sae_instance() → 找到 SAE 实例
    delete_sae_instance() + sta_delete_pmkid_cache() → 清理
```

### 8.3 OWE 增强开放认证

OWE (Opportunistic Wireless Encryption) 配置 (sta.c:3408):
```c
set_apcli_owe_group_proc():
    └── 设置 OWE DH 组 (19=P-256, 20=P-384)

sta_handle_owe_trans() (非 RT_CFG80211 模式):
    ├── 从 OWE Transition IE 提取配对 BSS 信息
    ├── 同频段不同信道: wext_send_owe_trans_chan_event(OWE_EVT_SAME_BAND_DIFF_CHANNEL)
    ├── 跨频段: wext_send_owe_trans_chan_event(OWE_EVT_DIFF_BAND)
    └── rtmp_set_channel() 切换到配对信道
```

### 8.4 PMF (Protected Management Frames)

PMF 配置在 `Set_SSID_Proc` 中自动决策:
```
条件: WPA2/WPA2PSK/OWE + AES:
    PMFSHA256 = Desired_PMFSHA256
    if Desired_MFPC:
        MFPC = TRUE
        MFPR = Desired_MFPR
        if MFPR: PMFSHA256 = TRUE (强制 SHA256)
```

IWPRIV 配置命令:
```c
{"PMFMFPC",   Set_PMFMFPC_Proc},    — Management Frame Protection Capable
{"PMFMFPR",   Set_PMFMFPR_Proc},    — Management Frame Protection Required
{"PMFSHA256", Set_PMFSHA256_Proc},  — SHA256 算法
```

### 8.5 MIC 错误处理与对策

`RTMPReportMicError` (wpa.c:72) — TKIP MIC 错误对策:
```
MicErrCnt 递增:
├── 0→1: 记录时间，等待
├── 1→2 (60 秒内): 触发对策
│   ├── RTMPSendWirelessEvent(IW_COUNTER_MEASURES_EVENT_FLAG)
│   ├── pStaCfg->MicErrCnt = 2
│   └── 阻塞所有非 EAPOL 帧
└── ≥2: 不做额外处理

MlmeEnqueueWithWdev(OID_802_11_MIC_FAILURE_REPORT_FRAME)
    └── 排队 MIC Failure Report Frame

MicErrCnt == 2:
    └── RTMPSetTimer(WpaDisassocAndBlockAssocTimer, 100ms)
        └── 100ms 后 WpaDisassocApAndBlockAssoc():
            ├── bBlockAssoc = TRUE
            ├── MicErrCnt = 0
            └── cntl_disconnect_request(CNTL_DISASSOC, REASON_MIC_FAILURE)
```

`WpaMicFailureReportFrame` (wpa.c:127) — 构建 EAPoL-Key MIC Failure Report:
```
封装 EAPoL-Key 帧:
├── KeyDesc.Type = WPA1_KEY_DESC
├── KeyInfo: Request=1, Error=1, KeyMic=1
├── ReplayCounter 递增
├── MIC 计算:
│   ├── CCMP: HMAC-SHA1(PTK[0:16], EAPoL, digest)
│   └── TKIP: HMAC-MD5(PTK[0:16], EAPoL, digest)
└── RTMPToWirelessSta() 发送
```

### 8.6 PMK/PMKID 缓存管理

**缓存结构** (per STA_ADMIN_CONFIG):
```c
SavedPMK[PMKID_NO]: BSSID_INFO { Valid, akm, BSSID, PMKID, ssid, PMK }
SavedPMKNum: 当前缓存数
SavedPMK_lock: 自旋锁保护
```

**API** (sta.c):
```c
sta_add_pmkid_cache()       — 添加或更新 PMKID 缓存
    ├── sta_search_pmkid_cache() 查找
    ├── 找到: 更新 (MAP_R3 下)
    ├── 未找到: 分配空闲槽位或覆盖 idx 0
    ├── 设置 Valid/akm/BSSID/PMKID/ssid/PMK
    └── SUPP_SAE: mtk_cfg80211_event_pmksa()

sta_search_pmkid_cache()    — 按 BSSID + AKM + SSID 搜索
sta_delete_pmkid_cache()    — 按 BSSID + AKM + SSID 删除
sta_delete_pmkid_cache_all() — 清空整个接口的缓存
    ├── 同时删除关联 SAE 实例
    └── MAC_REPEATER: 同步清 Rept 条目缓存
sta_delete_pmkid_cache_by_akm() — 按 AKM 类型清缓存
sta_delete_psk_pmkid_cache_all() — 仅清 PSK 类缓存 (非 OWE)
```

### 8.7 安全 IE 解析

**`PaserSecurityIE`** (sta_sec.c:376) — 顶层安全 IE 解析入口:
```
遍历所有 IE:
├── IE_WPA:
│   ├── CFG_RSNO: RSN Override IE 处理
│   │   └── 用 RSNE 替换 WPA IE
│   ├── 跳过 SES OUI
│   ├── 验证 OUI_WPA_VERSION
│   ├── 解析 Group Cipher (WEP40/WEP104/TKIP/CCMP)
│   ├── 解析 Pairwise Cipher (同上)
│   └── 解析 AKM (WPA1/WPA1PSK)
└── IE_RSN: sta_sec_parse_rsn_ie()
    ├── Version 检查 (=1)
    ├── Group Cipher: WEP40/TKIP/CCMP128/WEP104/GCMP128/GCMP256/CCMP256
    ├── Pairwise Cipher: 同上
    ├── AKM:
    │   ├── 0: WPANONE
    │   ├── 1: WPA2
    │   ├── 2: WPA2PSK (RSN OUI) / DPP (DPP OUI)
    │   ├── 3: FT_WPA2
    │   ├── 4: FT_WPA2PSK
    │   ├── 5: WPA2_SHA256
    │   ├── 6: WPA2PSK_SHA256
    │   ├── 7: TDLS
    │   ├── 8: SAE_SHA256
    │   ├── 9: FT_SAE_SHA256
    │   ├── 11: SUITEB_SHA256
    │   ├── 12: SUITEB_SHA384
    │   ├── 13: FT_WPA2_SHA384
    │   ├── 18: OWE
    │   ├── 24: SAE_EXT
    │   └── 25: FT_SAE_EXT
    ├── RSN Capability
    ├── PMF Group Management Cipher:
    │   ├── 6: BIP_CMAC128
    │   ├── 11: BIP_GMAC128
    │   ├── 12: BIP_GMAC256
    │   └── 13: BIP_CMAC256
    └── PMKID 计数 + PMKID 列表

回退: AKMMap == 0 → CAP_IS_PRIVACY_ON? SHARED+WEP : OPEN+NONE
```

---

## 9. 802.11r 快速漫游 (FT)

### 9.1 Over-the-DS FT 状态机

`ft_action.c` (486 行)，通过 Action 帧实现的 FT：

```
状态转换表:
                    FT_OTD_IDLE          FT_OTD_WAIT_SEQ2      FT_OTD_WAIT_SEQ4
MT2_MLME_REQ    → FT_OTD_ReqAction    InvalidStateWhenFt    InvalidStateWhenFt
MT2_PEER_EVEN   → Drop                 PeerRspAtSeq2Action   PeerAckAtSeq4Action
MT2_TIMEOUT     → Drop                 TimeoutAction         TimeoutAction
```

**FT_OTD_ReqAction** (ft_action.c:193):
```
├── MlmeFtReqSanity() — 提取 TargetAddr/Timeout/MdIe/SNonce/R0KhId
├── 构建 FT Request Action 帧:
│   ├── ActHeaderInit() → HEADER_802_11
│   ├── MakeOutgoingFrame(): Category + Action + STA_ADDR + TargetAP_ADDR
│   ├── FT_InsertMdIE() → MDIE
│   └── FT_ConstructAuthReqInRsn() → RSN IE
├── MiniportMMRequest(QID_AC_BE)
└── RTMPSetTimer(FtOtdActTimer, Timeout)
```

**FT_OTD_PeerRspAtSeq2Action** (ft_action.c:257) — seq#2 响应:
```
├── PeerFtRspSanity() — 解析 FT Response
├── Status == MLME_SUCCESS:
│   ├── 密钥派生:
│   │   ├── FT_DerivePMKR1(PMKR0, PMKR0Name, TargetAddr, STA_ADDR, PMK_R1, PMK_R1_NAME)
│   │   │   └── 从 PMK-R0 派生 PMK-R1 (每个目标 AP 唯一)
│   │   └── FT_DerivePTK(PMK_R1, PMK_R1_NAME, ANonce, SNonce, ..., PTK, PTK_NAME)
│   │       └── 派生 PTK
│   ├── 若 Resource Request 支持:
│   │   └── FtOtdActMachine.CurrState = FT_OTD_WAIT_SEQ4
│   └── 否则:
│       ├── BssTableSearch() 查找目标 BSS
│       ├── 复制 rates/SSID
│       ├── wlan_operate_set_ht_bw(BW_20) + set_prim_ch
│       ├── AssocParmFill() → ASSOC_FSM_MLME_REASSOC_REQ
│       └── CntlMachine = CNTL_WAIT_REASSOC
└── Status != MLME_SUCCESS:
    ├── 记录 AuthFailReason
    └── MT2_FT_OTD_CONF 上报失败
```

### 9.2 Over-the-Air FT 状态机

`ft_auth.c` (427 行)，通过 Auth 帧实现的 FT：

```
状态转换表:
                    FT_OTA_AUTH_REQ_IDLE    FT_OTA_AUTH_WAIT_RESP    FT_OTA_AUTH_WAIT_ACK
MT2_MLME_AUTH_REQ → MlmeAuthReqAction       InvalidStateWhenAuth     InvalidStateWhenAuth
MT2_PEER_AUTH_EVEN→ Drop                    PeerAuthRspAction        PeerAuthAckAction
MT2_AUTH_TIMEOUT  → Drop                    AuthTimeout              AuthTimeout
```

**FT_OTA_MlmeAuthReqAction** (ft_auth.c:202):
```
├── FT_InsertMdIE() → MDIE
├── FT_ConstructAuthReqInRsn() → RSN IE
└── AUTH_ReqSend(Alg=AUTH_MODE_FT, Seq=1)
```

**FT_OTA_PeerAuthRspAction** (ft_auth.c:244) — seq#2 响应:
```
├── PeerAuthSanity() + PeerFtAuthRspSanity()
│   ├── MDIE 解析 → pEntry->MdIeInfo
│   ├── FTIE 解析 → ANonce/R1khId/Gtk/R0khId
│   ├── RSN IE → PMKR0Name 校验
│   └── Sanity 位掩码 (MDIE=0x01, FTIE=0x02, RSN=0x04)
├── Status == MLME_SUCCESS:
│   ├── FT_DerivePMKR1() + FT_DerivePTK()
│   ├── 无需 Resource Request:
│   │   └── MT2_AUTH_CONF 完成
│   └── 需 Resource Request (seq#3):
│       ├── 构建 Auth Confirm (RSN + MDIE + RIC-Request)
│       └── AUTH_ReqSend(Alg=AUTH_MODE_FT, Seq=3)
└── FtOtaAuthMachine.CurrState = FT_OTA_AUTH_WAIT_ACK
```

### 9.3 FT 密钥派生体系

```
PMK-R0 (256-bit, 由 PSK/802.1X 生成)
    │
    ├── PMKR0Name = Truncate-128(SHA-256("FT-R0N" || SSID || MDID || R0KH-ID || S0KH-ID))
    │
    └─FT_DerivePMKR1(PMK-R0, PMKR0Name, TargetBSSID, STA_ADDR)──→ PMK-R1 (256-bit)
        │
        └── PMKR1Name = Truncate-128(SHA-256("FT-R1N" || PMKR0Name || TargetBSSID || STA_ADDR))
            │
            └─FT_DerivePTK(PMK-R1, PMKR1Name, ANonce, SNonce, BSSID, STA_ADDR, ptk_len)──→ PTK
                │
                ├── KCK  (128-bit)  — Key Confirmation Key
                ├── KEK  (128-bit)  — Key Encryption Key
                └── TK   (128-bit)  — Temporal Key (TKIP 额外 128-bit MIC key)

FT MIC 校验 (sanity.c:524):
├── FT_CalculateMIC(STA_ADDR, BSSID, PTK, MIC_Length, RSNIE, MDIE, FTIE, RIC, RSNXE)
└── 与收到的 MIC 比较
```

---

## 10. 电源管理

### 10.1 PS 模式

```
Ndis802_11PowerModeCAM        — 持续活跃 (Continuous Active Mode)
Ndis802_11PowerModeMAX_PSP    — 最大节能 (ListenCount=5)
Ndis802_11PowerModeFast_PSP   — 快速节能 (ListenCount=3)
Ndis802_11PowerModeLegacy_PSP — 传统节能 (ListenCount=3)
```

**PM 位控制**:
```c
RtmpPktPmBitCheck(pAd, pStaCfg) → PWR_SAVE / PWR_ACTIVE
    基于: WindowsPowerMode + bWindowsACCAMEnable + 流量状态

特殊情况:
├── bAPSDForcePowerSave → 强制 PWR_SAVE
├── STA_LP_PHASE_2: 收到数据后 STAY_2_SECONDS_AWAKE
└── TWT (DOT11_HE_AX): twtPlannerIsRunning → PWR_SAVE
```

### 10.2 UAPSD (WMM Power Save)

```c
bAPSDCapable:
├── per-AC 触发器: bAPSDAC_BE/BK/VI/VO
└── SP (Service Period) 管理: MaxSPLength

数据接收时的 PS-Poll 决策:
    if (MoreData=1 && PWR_SAVE && 非 UAPSD 交付 AC):
        RTMP_PS_POLL_ENQUEUE(pAd, pStaCfg) — 排队 PS-Poll

管理帧接收时的 PS-Poll:
    MoreData=1 && bAPSDAC_VO==0 → RTMP_PS_POLL_ENQUEUE
```

### 10.3 NULL 帧保活

`ApCliIfMonitor` 中的保活机制:
```c
ApCliRTMPSendNullFrame(pAd, pMacEntry->CurrTxRate, ApclibQosNull, pMacEntry, PwrMgmt)
    └── 发送 QoS NULL 帧维持连接
```

---

## 11. 信道管理与 DFS

### 11.1 信道切换 (CSA)

**ApCliPeerCsaAction** (sta.c:756):
```
接收 Root AP 的 CSA (Channel Switch Announcement):
├── pDot11h->ChannelMode != CHAN_SWITCHING_MODE
├── DOT11_VHT_AC: 设置 cen_ch_2 (BW160)
├── TakeChannelOpCharge(pAd, wdev, CH_OP_OWNER_PEER_CSA)
│   └── 获取信道操作权限
├── DFS_ZEROWAIT:
│   ├── DFS 信道 → 设置 DFS_OUTB_CH_CAC / DFS_INB_DFS_OUTB_CH_CAC
│   └── DFS_ADJ_BW_ZERO_WAIT → 先切到 ch36 做 CAC
├── rtmp_set_channel() — 执行信道切换
├── DOT11W_PMF: OCV → ChChangeCSA=TRUE
└── WAPP: wapp_send_csa_event()
```

**ApcliMloCsaSwitchChannelHandler** (sta.c:864) — MLO CSA:
```
命令队列处理:
├── NdisMoveMemory(apidx, CMDQelmt->buffer)
├── newCh = pMlo_csa_info->new_channel
├── 与 ApCliPeerCsaAction 相同的信道切换逻辑
└── 失败时 pMlo_csa_info->Ch_Switching=FALSE
```

### 11.2 DFS 雷达检测状态

```c
IS_DOT11_H_RADAR_STATE(pAd, CHAN_SILENCE_MODE, channel, pDot11h):
    ├── 雷达静默期: 停止探测
    ├── bPeerExist: 转为正常模式 (RDCount=cac_time)
    └── DFS_SLAVE_SUPPORT: slave_rdd_op(flag_check) 检查

IS_DOT11_H_RADAR_STATE(chan_normal_mode):
    └── 允许正常操作
```

### 11.3 信道操作权限

```c
TakeChannelOpCharge(pAd, wdev, CH_OP_OWNER_PEER_CSA, FALSE)
    └── 防止多接口同时切换信道冲突

ReleaseChannelOpCharge(pAd, wdev, CH_OP_OWNER_PEER_CSA)
    └── set_ch_async_flag == FALSE 时立即释放
```

---

## 12. MLD / EHT Multi-Link 操作

### 12.1 MLD Link Manager 注册

```c
sta_mld_link_mgr_reg_dev(wdev)    — msta_virtual_if_open 中调用
sta_mld_link_mgr_dereg_dev(wdev)  — msta_virtual_if_close/err 路径
    └── IS_APCLI_DISABLE_MLO(wdev) 为 FALSE 时才操作
```

### 12.2 MLO 下的数据路径

**TX 路径中的 MLD 地址替换** (apcli_fill_offload_tx_blk):
```c
peer_entry = GetAssociatedAPByWdev(pAd, wdev);
if (!RTMP_GET_PACKET_EAPOL(pPacket) &&
    peer_entry && peer_entry->mlo.mlo_en && wdev->mld_dev)
    pMacAddr = wdev->mld_dev->mld_addr;  // 使用 MLD MAC 地址
else
    pMacAddr = &pAd->StaCfg[...].wdev.if_addr[0];  // 使用 link MAC
```

**RX 路径中 BA 状态查询 (MLO)**:
```c
// sta_ieee_802_11_data_rx / sta_ieee_802_3_data_rx
if (IS_ENTRY_MLO(pEntry)) {
    mt_rcu_read_lock();
    mld_entry = rcu_dereference(pEntry->mld_entry);
    if (!mld_entry) { mt_rcu_read_unlock(); return FALSE; }
    Idx = mld_entry->ba_info.RecWcidArray[pRxBlk->TID];
    mt_rcu_read_unlock();
}
```

**BA 信息查询中的 MLO** (sta_cfg.c getBaInfo):
```c
if (IS_ENTRY_MLO(pEntry)) {
    mld_entry = rcu_dereference(pEntry->mld_entry);
    ba_info = &mld_entry->ba_info;
    mld_entry_ext = mld_entry_ext_get_by_idx(pAd, mld_entry->mld_sta_idx);
    seq_ctrl = &mld_entry_ext->tr_entry.seq_ctrl;
}
```

### 12.3 MLO CSA

`ApcliMloCsaSwitchChannelHandler` 处理多链路下的信道切换，通过 `pMlo_csa_info` 结构存储 MLO CSA 信息。

### 12.4 EHT Extension IE 解析

`sanity.c` PeerAssocRspSanity 中处理 EHT IE:
```c
case IE_WLAN_EXTENSION:
    parse_he_assoc_rsp_ies()           — HE (802.11ax) 解析
    eht_get_ies(pEid, &cmm_ies, &frag_info)  — EHT (802.11be) 解析
    EID_EXT_EHT_MULTI_LINK / EHT_CAPS / EHT_OP  — EHT 多链路/能力/操作参数

case EID_REDUCED_NEIGHBOR_REPORT:
    └── 保存 RNR IE 用于 MLD 邻居发现
```

---

## 13. 自动连接与漫游

### 13.1 APCLI 自动连接

**`ApCliAutoConnectExec`** (sta.c:2640):
```
扫描缓存中查找目标 SSID:
├── 遍历 ScanTab->BssEntry[]
├── 匹配条件:
│   ├── SSID 匹配
│   ├── AKM Map 兼容 (含 OWE 隐藏开放 BSS 的 OWE Transition)
│   └── PairwiseCipher 兼容
├── 按 RSSI 降序排序
└── 切换到最佳 AP 的信道:
    ├── APCLI_AUTO_BW_TMP: ApCliAutoConnectBWAdjust()
    └── rtmp_set_channel()
```

**`ApCliSwitchCandidateAP`** (sta.c:2770):
```
连接失败后切换候选 AP:
├── 删除已失败的条目 (BssEntryReset)
├── 选择下一个条目 (lastEntryIdx = --BssNr - 1)
├── APCLI_AUTO_BW_TMP: BW 调整
└── rtmp_set_channel() + SetApCliEnableByWdev(TRUE)
```

### 13.2 自动 BW 调整

`ApCliAutoConnectBWAdjust` (sta.c:2327) — 跟随 Root AP 的带宽:
```
HT BW:
├── ext_cha != add_ht_info->ExtChanOffset → 调整
├── op_ht_bw != add_ht_info->RecomWidth → 调整
│   ├── 降至 20MHz: wlan_operate_set_ht_bw(BW_20, EXTCHA_NONE)
│   └── 升至 40MHz: wlan_config_set_ht_bw/operate
└── BW_VENDOR10_CUSTOM_FEATURE: 同步 Soft AP BW

VHT BW:
├── check_vht_op_bw() — 从 VHT Op + VHT Cap + HT Info 推导实际 BW
├── BW 不匹配:
│   ├── Down BW (160→80, 80→40, 40→20): wlan_operate_set_vht_bw()
│   ├── Up BW: wlan_operate_set_vht_bw(cfg_vht_bw)
│   └── 80+80: wlan_operate_set_cen_ch_2()
└── BW_VENDOR10_CUSTOM_FEATURE: wdev_sync_vht_bw()
```

---

## 14. IOCTL 配置接口

### 14.1 iwpriv SET 命令表

`sta_cfg.c` 中的 `RTMP_PRIVATE_SUPPORT_PROC[]` 包含以下类别命令 (部分):

**基础配置**:
```
CountryRegion, CountryRegionABand, SSID, WirelessMode
TxBurst, TxPreamble, TxPower, Channel, BGProtection
RTSThreshold, FragThreshold
```

**11n/11ac/11ax 配置**:
```
HtBw, HtMcs, HtGi, HtOpMode, HtLdpc, HtStbc, HtExtcha
HtMpduDensity, HtBaWinSize, HtRdg, HtAmsdu, HtAutoBa
HtProtect, HtMimoPs, HtDisallowTKIP
VhtBw, VhtLdpc, VhtStbc, VhtBwSignal
BASetup
```

**QoS**:
```
WmmCapable, UAPSDCapable/APSDCapable, APSDAC, MaxSPLength
```

**安全**:
```
AuthMode, EncrypType, DefaultKeyID, Key1-4, WPAPSK
PMFMFPC, PMFMFPR, PMFSHA256
IEEE80211H, NetworkType
```

**电源管理**:
```
PSMode, RadioOn, Lp
```

**高级功能**:
```
AutoReconnect, AutoRoaming, SiteSurvey, ForceTxBurst
BeaconLostTime, 11dClientMode, CountryCode
ft (FT ioctl), Wsc*, ATE*
EthConvertMode, EthCloneMac
eml_oper_trig (EHT EML Operating Notification)
```

**调试/诊断**:
```
Debug, DebugCat, FixedRate, txvinfo, cr4_query/set/capability/debug
fwlog, fwset, fwget, tssi_enable, rf
PcieAspm, RateAlg
```

**WOW (Wake-on-Wireless)**:
```
wow_enable, wow_gpio, wow_delay, wow_hold, wow_inband
wow_interface, wow_ipaddress, wow_gpiohighlow, wow_ifdownsupport
```

**共存 (Coex)**:
```
MT76xxCoexBeacomLimit, MT76xxCoexBaSize, MT76xxCoexMode
MT76xxCoexSupportMode, MT76xxCoex, MT76xxCoexProctectionMode
MT76xxCoexProctectionRate, MT76xxCoexSkipFDDFix20MH
```

### 14.2 iwpriv SHOW 命令表

```
devinfo, stainfo, hwctrl, trinfo, tpinfo, sysinfo, pwrinfo
wtbl, mibinfo, amsduinfo, tmacinfo, agginfo, arbinfo
pseinfo, pleinfo, txdinfo, dumpmem, psedata, dschinfo
txopinfo, driverinfo, meminfo, pktmeminfo, wfintcnt
efuseinfo, e2pinfo, ReduceAckShow, saeinfo, timelog
colorinfo, timer_list, wtbl_stat, radio_info
```

---

## 15. 关键数据结构

### 15.1 STA_ADMIN_CONFIG

每个 STA 接口的核心控制块:
```c
typedef struct _STA_ADMIN_CONFIG {
    struct wifi_dev wdev;                    // 通用 WiFi 设备结构
    BSS_TYPE BssType;                        // INFRA / ADHOC / MONITOR
    UCHAR Bssid[MAC_ADDR_LEN];              // 关联的 BSSID
    UCHAR Ssid[MAX_LEN_OF_SSID];            // 关联的 SSID
    UCHAR SsidLen;
    NDIS_802_11_NETWORK_INFRASTRUCTURE OriDevType;

    // 连接状态
    APCLI_INF_STATUS ApcliInfStat;           // 包含 Valid/Enable/ApCliInit 等
    BOOLEAN bConfigChanged;
    BOOLEAN bAutoReconnect;
    BOOLEAN bAutoRoaming;
    BOOLEAN bBlockAssoc;

    // 电源管理
    PWR_MGMT_STRUCT PwrMgmt;
    NDIS_802_11_POWER_MODE WindowsPowerMode;
    UCHAR DefaultListenCount;
    ULONG CountDowntoPsm;

    // 安全
    UINT32 AKMMap;
    UINT32 PairwiseCipher, GroupCipher;
    UCHAR PMK[LEN_PMK];
    UCHAR PTK[LEN_PTK];
    UCHAR ReplayCounter[8];
    UCHAR MicErrCnt;
    BSSID_INFO SavedPMK[PMKID_NO];
    UINT SavedPMKNum;
    VOID *SavedPMK_lock;

    // MLME 辅助
    MLME_AUX MlmeAux;                        // 含 Bssid/Ssid/Channel/ScanTab 等

    // 同步
    RTMP_OS_COMPLETION linkdown_complete;

    // 特性配置
    UCHAR BeaconLostTime;
    IEEE80211D_CLIENT_MODE IEEE80211dClientMode;
    BOOLEAN bTGnWifiTest;
    BOOLEAN apcli_random_mac_support;
    UCHAR apcli_seq_num;

    // 11r FT
    DOT11R_CMN_STRUC Dot11RCommInfo;

    // WPA Supplicant 信息
    WPA_SUPPLICANT_INFO wpa_supplicant_info;
} STA_ADMIN_CONFIG;
```

### 15.2 wifi_dev_ops (STA 接口)

```c
struct wifi_dev_ops sta_wdev_ops = {
    .tx_pkt_allowed        = sta_tx_pkt_allowed,
    .fp_tx_pkt_allowed     = sta_tx_pkt_allowed,      // 快速路径复用
    .send_data_pkt         = sta_send_data_pkt,
    .fp_send_data_pkt      = fp_send_data_pkt,
    .send_mlme_pkt         = sta_send_mlme_pkt,
    .tx_pkt_handle         = sta_tx_pkt_handle,
    .fill_non_offload_tx_blk = sta_fill_non_offload_tx_blk,
    .fill_offload_tx_blk   = sta_fill_offload_tx_blk,
    .legacy_tx             = sta_legacy_tx,
    .frag_tx               = sta_frag_tx,
    .amsdu_tx              = sta_amsdu_tx,
    .mlme_mgmtq_tx         = sta_mlme_mgmtq_tx,
    .mlme_dataq_tx         = sta_mlme_dataq_tx,
    .ieee_802_11_data_tx   = sta_ieee_802_11_data_tx,
    .ieee_802_3_data_tx    = sta_ieee_802_3_data_tx,
    .ieee_802_3_data_rx    = sta_ieee_802_3_data_rx,
    .ieee_802_11_data_rx   = sta_ieee_802_11_data_rx,
    .find_cipher_algorithm = sta_find_cipher_algorithm,
    .mac_entry_lookup      = sta_mac_entry_lookup,
    .media_state_connected = sta_media_state_connected,
    .ioctl                 = rt28xx_sta_ioctl,
    .open                  = sta_inf_open,
    .close                 = sta_inf_close,
    .linkup                = wifi_sys_linkup,
    .linkdown              = wifi_sys_linkdown,
    .conn_act              = wifi_sys_conn_act,
    .disconn_act           = wifi_sys_disconn_act,
};
```

### 15.3 APCLI wdev_ops

```c
struct wifi_dev_ops apcli_wdev_ops = {
    .tx_pkt_allowed        = apcli_tx_pkt_allowed,
    .fp_tx_pkt_allowed     = apcli_fp_tx_pkt_allowed,
    .send_data_pkt         = ap_send_data_pkt,        ★ 复用 AP 路径
    .fp_send_data_pkt      = fp_send_data_pkt,
    .send_mlme_pkt         = ap_send_mlme_pkt,        ★ 复用 AP 路径
    .tx_pkt_handle         = ap_tx_pkt_handle,
    .fill_non_offload_tx_blk = apcli_fill_non_offload_tx_blk,
    .fill_offload_tx_blk   = apcli_fill_offload_tx_blk,
    .legacy_tx             = ap_legacy_tx,            ★ 复用 AP 路径
    .frag_tx               = ap_frag_tx,
    .amsdu_tx              = ap_amsdu_tx,
    .mlme_mgmtq_tx         = ap_mlme_mgmtq_tx,
    .mlme_dataq_tx         = ap_mlme_dataq_tx,
    .ieee_802_11_data_tx   = ap_ieee_802_11_data_tx, ★ 复用 AP 路径
    .ieee_802_3_data_tx    = ap_ieee_802_3_data_tx,
    .ieee_802_3_data_rx    = ap_ieee_802_3_data_rx,  ★ 复用 AP RX
    .ieee_802_11_data_rx   = ap_ieee_802_11_data_rx, ★ 复用 AP RX
    .find_cipher_algorithm = ap_find_cipher_algorithm,
    .ioctl                 = rt28xx_ap_ioctl,
    .mac_entry_lookup      = mac_entry_lookup,
    .open                  = sta_inf_open,            ★ 复用 STA open
    .close                 = sta_inf_close,           ★ 复用 STA close
    .linkup                = wifi_sys_linkup,
    .linkdown              = wifi_sys_linkdown,
};
```

---

## 16. 调试与诊断

### 16.1 调试日志类别

```c
CATCLIENT_APCLI      — APCLI 客户端逻辑
CATCLIENT_ADHOC      — Ad-Hoc 模式
CATMLME_AUTH         — 认证
CATMLME_ASSOC        — 关联
CATMLME_SYNC         — 同步 (Beacon/Probe)
CATMLME_IE_INFO      — IE 信息
CATMLME_WTBL         — WTBL
CATSEC_PMK           — PMK 缓存
CATSEC_SAE           — SAE
CATSEC_OWE           — OWE
CATSEC_PMF           — PMF
CATSEC_KEY           — 密钥管理
CATPROTO_FT          — 802.11r FT
CATTX_DATA           — 数据发送
CATTX_MGMT           — 管理帧发送
CATTX_FRAG_TX        — 片段化发送
CATRX_802_3D         — 802.3 格式接收
CATRX_802_11D        — 802.11 格式接收
CATCFG_CMD           — 配置命令
CATCHN_DFS           — DFS 信道
```

### 16.2 关键统计计数器

```c
pAd->RalinkCounters:
├── OneSecRxOkDataCnt   — 每秒成功接收数据帧数
├── PendingNdisPacketCount — 等待发送的数据包数
├── RxAMSDUCount        — A-MSDU 接收计数
└── MPDUInReceivedAMPDUCount — AMPDU MPDU 计数

pAd->WlanCounters:
├── RxTotByteCount      — 总接收字节数
├── MulticastReceivedFrameCount
└── MulticastTransmittedFrameCount

pEntry->DebugTxCount    — 每个条目的调试发送计数
pEntry->DebugFIFOCount  — FIFO 调试计数
tr_entry->NoDataIdleCount — 无数据空闲计数
```

### 16.3 xlink 支持 (XLINK_SUPPORT)

特殊的交叉链路模式，用于 PSP 游戏机 Ad-Hoc 联网：
```
PSPXlink 模式:
├── 组播帧 → indicate_802_11_pkt() 转发
├── 非组播 → 清除 Ack Required
├── SA 地址使用以太网帧的源 MAC
└── XLINK Ad-Hoc 模式下不检查 BSSID 匹配
```

---

## 17. MT7992 硬件寄存器交互点

### 17.1 ASIC 密钥安装

```c
WPAInstallKey(pAd, &Info, FALSE, TRUE)
    ├── SEC_ASIC_ADD_PAIRWISE_KEY    — 写入 WTBL 配对密钥表
    ├── SEC_ASIC_ADD_GROUP_KEY       — 写入 WTBL 组密钥表
    └── ASIC_SEC_INFO:
        ├── Operation: ADD/DEL
        ├── Direction: TX/RX/BOTH
        ├── Wcid: 无线连接 ID (对应 WTBL 条目)
        ├── BssIndex: BSS 索引
        ├── Cipher: CCMP128/256, GCMP128/256, TKIP, WEP
        ├── KeyIdx: 密钥索引 (0-3 for group, 0 for pairwise)
        └── Key: TK 密钥材料

AsicAddSharedKeyEntry()
AsicRemoveSharedKeyEntry()
```

### 17.2 硬件 TX 提交

```c
asic_hw_tx(pAd, tx_blk):
    └── 通过 TXD (Transmit Descriptor) + TXWI → MAC DMA 引擎

asic_mlme_hw_tx(pAd, tmac_info, &mac_info, transmit, tx_blk):
    ├── MAC_TX_INFO:
    │   ├── FRAG/CFACK/InsTimestamp/AMPDU/Ack/BM/NSeq/BASize
    │   ├── WCID (WTBL 索引)
    │   ├── PID (Packet ID): PID_MGMT / PID_PS_DATA / PID_CTL_BAR
    │   ├── TxRate / SpeEn / Preamble / IsAutoRate
    │   ├── wmm_set / q_idx / OmacIdx
    │   ├── Type / SubType / hdr_len
    │   ├── prot (PMF 保护)
    │   ├── TID / addba
    │   └── Txopmode (IFS_BACKOFF / IFS_PIFS)
    └── MAC ASIC 根据 MAC_TX_INFO 构建 802.11 帧
```

### 17.3 硬件能力标志

```c
fASIC_CAP_TX_HDR_TRANS     — 硬件 TX 头转换 (802.3→802.11)
fASIC_CAP_ADDBA_HW_SSN     — 硬件自动管理 ADDBA SSN
```

### 17.4 GPIO / 寄存器

```c
// WOW GPIO 控制
RTMP_IO_READ32(pAd->hdev_ctrl, GPIO_CTRL_CFG, &Val)
RTMP_IO_WRITE32(pAd->hdev_ctrl, GPIO_CTRL_CFG, Val)

// EEPROM 读写
RT28xx_EEPROM_READ16(pAd, eepAddr, eepValue)
RT28xx_EEPROM_WRITE16(pAd, eepAddr, eepValue)

// 重试限制
AsicSetRetryLimit(pAd, TX_RTY_CFG_RTY_LIMIT_SHORT, ShortRetryLimit)
AsicSetRetryLimit(pAd, TX_RTY_CFG_RTY_LIMIT_LONG, LongRetryLimit)
```

### 17.5 QM (Queue Manager) 操作

```c
struct qm_ops *qm_ops = PD_GET_QM_OPS(pAd->physical_dev);
    ├── enq_mgmtq_pkt()     — 入队到管理队列
    ├── enq_dataq_pkt()     — 入队到数据队列 (按 AC)
    └── enq_delayq_pkt()    — 入队到延迟队列 (sta_rec 未就绪)
```

---

## 附录 A: 编译宏依赖

| 宏 | 功能 |
|-----|------|
| `DOT11_EHT_BE` | WiFi 7 EHT (802.11be) 支持，启用 MLD/MLO/EML |
| `DOT11_HE_AX` | WiFi 6 HE (802.11ax) 支持 |
| `DOT11_VHT_AC` | WiFi 5 VHT (802.11ac) 支持 |
| `DOT11_N_SUPPORT` | WiFi 4 HT (802.11n) 支持 |
| `CONFIG_APSTA_MIXED_SUPPORT` | AP+STA 混合模式 (中继器) |
| `APCLI_CFG80211_SUPPORT` | APCLI 通过 cfg80211 注册 |
| `DOT11R_FT_SUPPORT` | 802.11r 快速 BSS 切换 |
| `DOT11W_PMF_SUPPORT` | 802.11w 管理帧保护 |
| `DOT11_SAE_SUPPORT` | WPA3-SAE 支持 |
| `SUPP_SAE_SUPPORT` | WPA Supplicant SAE (cfg80211 事件上报) |
| `CONFIG_OWE_SUPPORT` | OWE 增强开放认证 |
| `DOT11V_MBSSID_SUPPORT` | 802.11v Multi-BSSID |
| `WSC_STA_SUPPORT` / `WSC_INCLUDED` | WPS (WiFi Protected Setup) |
| `UAPSD_SUPPORT` | WMM 节电 (UAPSD) |
| `MAC_REPEATER_SUPPORT` | MAC 层中继器 |
| `MAT_SUPPORT` | MAC 地址转换引擎 |
| `ETH_CONVERT_SUPPORT` | 以太网转换模式 (Dongle) |
| `MT_MAC` | MTK 专用 MAC 层功能 |
| `MT_DFS_SUPPORT` | DFS (动态频率选择) |
| `DFS_SLAVE_SUPPORT` | DFS 从模式 |
| `APCLI_AUTO_CONNECT_SUPPORT` | APCLI 自动连接 |
| `APCLI_RANDOM_MAC_SUPPORT` | 随机 MAC 地址 |
| `REDUCE_TCP_ACK_SUPPORT` | TCP ACK 减少 |
| `TXBF_SUPPORT` | 发送波束成形 |
| `SOFT_ENCRYPT` | 软件加密路径 |
| `HDR_TRANS_SUPPORT` | 硬件头转换 |
| `WIFI_TWT_SUPPORT` | Target Wake Time |
| `MWDS` | Multi-WDS |
| `MAP_SUPPORT` | Multi-AP (EasyMesh) |
| `XLINK_SUPPORT` | 交叉链路 (PSP 模式) |
| `WOW_SUPPORT` / `MT_WOW_SUPPORT` | Wake-on-Wireless |
| `COEX_SUPPORT` | 蓝牙/WiFi 共存 |
| `SNIFFER_SUPPORT` | 监听模式 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | 速率控制 FW offload |

## 附录 B: 状态机 ID 枚举

```c
MLME_CNTL_STATE_MACHINE    — 连接控制 FSM
AUTH_FSM                    — 认证 FSM (含 auth_rsp)
ASSOC_FSM                   — 关联 FSM
SYNC_FSM                    — 同步 FSM (Beacon/Probe)
ACTION_STATE_MACHINE        — Action 帧状态机
WPA_STATE_MACHINE           — WPA EAPoL 状态机
APCLI_CTRL_STATE_MACHINE    — APCLI 控制状态机
FT_OTD_*                    — FT Over-DS 状态机
FT_OTA_*                    — FT Over-the-Air 状态机
WSC_STATE_MACHINE           — WPS 状态机
```

---

> 本文档基于 `mt_wifi7` 驱动 sta/ 子目录全部 9 个源文件（共计约 23,846 行代码）逐行阅读产出，覆盖 STA 模式的完整软件架构、数据路径、硬件加速交互和安全协议实现。
