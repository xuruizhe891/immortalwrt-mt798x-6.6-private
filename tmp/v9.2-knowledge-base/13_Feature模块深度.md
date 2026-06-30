# MTK WiFi 7 驱动 Feature 模块深度技术文档

> **仓库**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/`
> **芯片**: MT7992 (WiFi 7 BE19000) / MT7988
> **驱动版本**: v8.1 (基于 immortalwrt-mt798x-6.6)
> **文档范围**: feature/ 子目录全部 42 个 .c 源文件

---

## 目录

1. [架构总览](#1-架构总览)
2. [Band Steering 频段引导](#2-band-steering-频段引导)
3. [COSR 协同空间复用](#3-cosr-协同空间复用)
4. [FT 快速 BSS 切换 (802.11r)](#4-ft-快速-bss-切换-80211r)
5. [FTM 精细时间测量 (802.11mc)](#5-ftm-精细时间测量-80211mc)
6. [Hotspot 2.0 / Passpoint](#6-hotspot-20--passpoint)
7. [IGMP/MLD 组播侦听](#7-igmpmld-组播侦听)
8. [MAP Multi-AP (EasyMesh)](#8-map-multi-ap-easymesh)
9. [MBO 多频段操作](#9-mbo-多频段操作)
10. [MBSS 11v 多 BSSID](#10-mbss-11v-多-bssid)
11. [MLR 多链路重配置](#11-mlr-多链路重配置)
12. [MWDS 多 WDS](#12-mwds-多-wds)
13. [OCE 优化连接体验](#13-oce-优化连接体验)
14. [Power Save / U-APSD](#14-power-save--u-apsd)
15. [RED 随机早期检测](#15-red-随机早期检测)
16. [RRM 无线资源测量 (802.11k)](#16-rrm-无线资源测量-80211k)
17. [T2LM TID-to-Link 映射](#17-t2lm-tid-to-link-映射)
18. [TWT 目标唤醒时间 (802.11ax)](#18-twt-目标唤醒时间-80211ax)
19. [TxBF 发射波束成形 / MU-MIMO](#19-txbf-发射波束成形--mu-mimo)
20. [VoW 语音 WiFi 优化](#20-vow-语音-wifi-优化)
21. [WAPP 无线应用协议守护接口](#21-wapp-无线应用协议守护接口)
22. [WHC 全屋覆盖事件通知](#22-whc-全屋覆盖事件通知)
23. [WPS 无线保护设置](#23-wps-无线保护设置)
24. [与 HNAT/WHNAT/WED 硬件加速的交互](#24-与-hnatwhnatwed-硬件加速的交互)
25. [cfg80211/nl80211 内核接口映射](#25-cfg80211nl80211-内核接口映射)
26. [MT7992 硬件寄存器交互摘要](#26-mt7992-硬件寄存器交互摘要)

---

## 1. 架构总览

feature/ 目录包含 20 个子模块，覆盖 WiFi 7 AP 驱动的高级协议特性。模块按功能域分组：

| 功能域 | 子模块 | 文件数 | 总行数(约) | 编译开关 |
|--------|--------|--------|-----------|----------|
| 频段管理 | band_steering, cosr | 4 | ~2600 | `BAND_STEERING`, `CCN67_BS_SUPPORT` |
| 快速漫游 | ft | 5 | ~7800 | `DOT11R_FT_SUPPORT` |
| 定位服务 | ftm | 1 | ~3600 | `FTM_SUPPORT` |
| 运营商级 | hs_r2 | 3 | ~6900 | `CONFIG_HOTSPOT`, `CONFIG_DOT11U_INTERWORKING` |
| 组播优化 | igmp | 1 | ~4600 | `IGMP_SNOOP_SUPPORT` |
| Mesh 组网 | map | 1 | ~4300 | `CONFIG_MAP_SUPPORT` |
| 多频段操作 | mbo | 1 | ~1700 | `MBO_SUPPORT` |
| 多 BSSID | mbss_11v | 1 | ~950 | `DOT11V_MBSSID_SUPPORT` |
| 多链路 | mlr, t2lm, mwds | 3 | ~4900 | `DOT11_EHT_BE`, `MWDS` |
| 连接优化 | oce | 2 | ~1200 | `OCE_SUPPORT` |
| 节能管理 | ps | 2 | ~500 | (常驻) |
| QoS 队列 | red | 1 | ~1300 | `CFG_RED_SUPPORT` |
| 无线测量 | rrm | 3 | ~3300 | `DOT11K_RRM_SUPPORT` |
| 目标唤醒 | twt | 1 | ~5600 | `WIFI_TWT_SUPPORT`, `DOT11_HE_AX` |
| 波束成形 | txbf | 6 | 大量 | `TXBF_SUPPORT`, `MU_MIMO_SUPPORT` |
| 语音优化 | vow | 1 | ~6300 | (常驻) |
| 守护接口 | wapp | 1 | ~2700 | `WAPP_SUPPORT` |
| 覆盖事件 | whc | 1 | ~200 | 通用 |
| WPS | wps | 4 | 大量 | `WSC_INCLUDED` |

---

## 2. Band Steering 频段引导

**文件**: `band_steering/ap_band_steering.c` (2094行), `ccn67_bs.c` (458行), `dyn_steering_ld.c` (21行)

### 2.1 驱动版本与编译
- 驱动版本: `BNDSTRG_DRIVER_VER = "3.1.2"`
- 编译开关: `BAND_STEERING`, 子开关 `CCN67_BS_SUPPORT`
- `dyn_steering_ld.c` 为存根文件 (21行)，仅包含头文件

### 2.2 核心架构

Band Steering 通过 **内核驱动表 + 用户空间守护进程** 协作实现。驱动维护以下关键数据结构：

```
BND_STRG_CLI_TABLE  (ap_band_steering 专用)
├── Entry[BND_STRG_MAX_TABLE_SIZE]    // 客户端状态表，含 Hash 链表
├── WhiteList / BlackList             // 双向链表，白/黑名单
├── WpsWhiteList                      // WPS 临时白名单
├── bEnabled / bInitialized           // 使能与初始化标志
├── DaemonPid                         // 守护进程 PID (0xffffffff 表示未绑定)
├── Band / Channel                    // 当前频段/信道
├── bVHTCapable / nss                 // 能力上报
└── NeighborRepInfo                   // 11k 邻居报告 (供 BTM 使用)
```

### 2.3 客户端请求拦截流程

`BndStrg_CheckConnectionReq()` 是频段引导的核心入口，在 Probe Request / Auth Request 到达时被调用：

```
ProbeReq/AuthReq 到达
  → BndStrg_CheckConnectionReq(pAd, wdev, pSrcAddr, Elem, ProbeReqParam)
     ├─ 检查 BndStrgBssIdx[wdev->func_idx] 是否为 1 (该BSS参与频段引导)
     ├─ 检查 bEnabled 标志
     ├─ 白名单检查: FindBsListEntry(&table->WhiteList, pSrcAddr)
     │   → 命中则放行 (return TRUE)
     ├─ 提取 RSSI: ConvertToRssi() × 4 天线
     ├─ 构建 CLI_EVENT 消息发送守护进程
     │   ├─ ProbeReq: 填充 bAllowStaConnectInHt, bVHTCapable, Nss, Rssi[]
     │   └─ AuthReq: 填充 Rssi[]
     ├─ WPS 白名单处理: 检测 bWscTrigger + bWpsCapable
     │   → 自动加入 WpsWhiteList, 放行
     ├─ 黑名单检查: FindBsListEntry(&table->BlackList, pSrcAddr)
     │   → 命中则拒绝 (return FALSE)
     ├─ POST_CONNECTION_STEERING 模式: 直接放行
     ├─ 表查找: BndStrg_TableLookup(table, pSrcAddr)
     │   ├─ 找到且状态 BNDSTRG_STA_ASSOC + AuthReq → 拒绝
     │   └─ 未找到 → 拒绝
     └─ 返回决策
```

### 2.4 守护进程 IPC 机制

驱动通过 `RtmpOSWrielessEventSend()` 发送 `RT_WLAN_EVENT_CUSTOM` 事件与守护进程通信，OID 为 `OID_BNDSTRG_MSG`。

**消息类型 (Action 码)**:
- `CLI_ADD` / `CLI_DEL`: 守护进程添加/删除客户端条目
- `CLI_EVENT`: 驱动上报客户端连接请求事件
- `CLI_STATUS_REQ` / `CLI_STATUS_RSP`: 客户端状态查询（含 MCS/NSS/RSSI/吞吐量）
- `CHANLOAD_STATUS_REQ` / `CHANLOAD_STATUS_RSP`: 信道负载查询
  - 收集 `ChannelBusyTime`, `ObssAirTime`, `MyTxAirTime`, `MyRxAirTime`, `EDCCATime`
  - 信道负载 = `(MyTxAirTime + MyRxAirTime + ObssAirTime) * 100 / 1秒`
- `INF_STATUS_REQ` / `INF_STATUS_RSP`: 接口状态同步（频段/信道/VHT能力/NSS/表地址）
- `BNDSTRG_ONOFF`: 守护进程启动/停止通知
- `BNDSTRG_WNM_BTM`: WNM BSS Transition Management 请求转发
- `UPDATE_WHITE_BLACK_LIST`: 白/黑名单更新
- `HEARTBEAT_MONITOR`: 心跳监控（20次无心跳自动释放）
- `BNDSTRG_NEIGHBOR_REPORT`: 邻居报告发送

### 2.5 客户端状态机

```
BNDSTRG_STA_INIT → BNDSTRG_STA_ASSOC → BNDSTRG_STA_DISASSOC
```

- `BndStrg_UpdateEntry()` 在关联/断开时更新状态
- 关联时获取 HT/VHT 能力、MCS、Nss、BTM 支持标志
- 断开时自动标记 DISASSOC 状态

### 2.6 CCN67 BS 子模块

`ccn67_bs.c` 提供基于客户端数量的频段平衡（Band Balance）:

- `BS_CheckConnectionReq()` 调用 `CheckWithholdLimit()` 对 probe/auth 进行限流
- `CheckClientOnOtherBand()` 检查客户端是否在另一频段有更强的 RSSI
- `Bs_TableMaintain()` 周期性维护黑名单客户端超时
- 与 mesh 模式集成: `PD_GET_MESH_ENABLED()` 判断是否启用网格频段平衡

### 2.7 与 802.11k RRM 交互

`BndStrg_InsertNeighborRepIE()` 构建 RRM 邻居报告供守护进程使用，包含:
- BSSID, PhyType (2G=7, 5G=9), RegulatoryClass, Channel
- BssidInfo: APReachAble, Security, KeyScope, SpectrumMng, Qos, APSD, RRM, BlockAck

### 2.8 WNM BTM 集成

`BndStrg_send_BTM_req()` 在守护进程请求时构建并发送 BTM Request:
- 构建 BTM Request 帧
- 追加 RRM Neighbor Report IE
- 追加 BSS Preference Sub-IE (默认值 255)
- 通过 `MlmeEnqueue(BTM_STATE_MACHINE, BTM_REQ)` 进入 MLME 状态机

---

## 3. COSR 协同空间复用

**文件**: `cosr/cosr_core.c` (15行)

该文件当前为空实现，仅包含条件编译头：
```c
#ifdef RT_CFG80211_SUPPORT
#endif /* RT_CFG80211_SUPPORT */
```
COSR（Coordinated Spatial Reuse）功能尚未在此驱动版本中实现。该特性在 WiFi 7 (802.11be) 中定义，用于多 AP 间的协同空间复用。

---

## 4. FT 快速 BSS 切换 (802.11r)

**文件**: `ft/ft.c` (3543行), `ft/ft_iocl.c` (1447行), `ft/ft_rc.c` (788行), `ft/ft_tlv.c` (190行), `ft/ap_ftkd.c` (1657行)

### 4.1 协议概述

802.11r Fast BSS Transition 实现快速安全漫游，通过预建立密钥层级减少重关联时的握手开销。

### 4.2 密钥层级 (Key Hierarchy)

```
PMK (Pairwise Master Key)
  └─ PMK-R0 = KDF-384(XXKey, "FT-R0", SSID||MDID||R0KH-ID||S0KH-ID)
      ├─ PMK-R0-Name = Truncate-128(SHA-256("FT-R0N" || PMKR0NameSalt))
      └─ PMK-R1 = KDF-256(PMK-R0, "FT-R1", R1KH-ID||S1KH-ID)
          ├─ PMK-R1-Name
          └─ FT-PTK = KDF-256(PMK-R1, "FT-PTK", SNonce||ANonce||BSSID||STA-ADDR)
              ├─ KCK (前128位)
              └─ KEK (后128位)
```

### 4.3 核心数据结构

```
FT_TAB (pAd->ApCfg.FtTab)
├── FT_R1khEntryTab[FT_R1KH_ENTRY_HASH_TABLE_SIZE]  // R1KH 条目哈希表
├── FT_R1khEntryTabSize                               // 当前条目数
├── FT_R1khEntryTabLock                               // 自旋锁
├── pFT_KDP_Ctrl_BK                                   // FT KDP 控制块
├── FT_KdpLock                                        // KDP 锁
├── FT_R1khEntryTabReady                              // 就绪标志
└── FT_RadioOff                                       // 射频关闭标志 (R1KH_KEEP)

FT_R1HK_ENTRY
├── StaMac[6]               // 客户端 MAC
├── PmkR0Name[16]           // PMK-R0 名称
├── PmkR1Name[16]           // PMK-R1 名称
├── PmkR1Key[32]            // PMK-R1 密钥
├── R0khId[48], R0khIdLen   // R0KH 标识
├── PairwisChipher[4]       // 成对密码套件
├── AkmSuite[4]             // AKM 套件
├── KeyLifeTime, RassocDeadline
└── AKMMap                   // 更新标志

FT_CFG (per-VAP, wdev->FtCfg)
├── FtCapFlag: Dot11rFtEnable, FtOverDs, RsrReqCap
├── FtMdId[2]
├── FtR0khId[48], FtR0khIdLen
└── FtR1khId[6]  (HOSTAPD_11R_SUPPORT)
```

### 4.4 FT 动作帧处理流程

`FT_FtAction()` 是 FT 动作帧的主处理入口：

```
FT Action Frame 到达
├── FT_ACTION_BT_REQ (FT Request)
│   ├── IsTerminate? (本AP是目标AP)
│   │   ├── 解析MDIE/FTIE/RSNIE/RIC: FT_ReqActionParse()
│   │   ├── FT_AuthReqHandler(): 
│   │   │   ├── 验证MDID匹配
│   │   │   ├── 提取PMK-R0-Name
│   │   │   ├── FT_R1khEntryTabLookup() 查R1KH表
│   │   │   │   └── 缺失 → 发送 FT_KDP_SIG_KEY_REQ_AUTO 向R0KH查询
│   │   │   │       └── R1KH_HARD_RETRY: 等待30ms超时
│   │   │   ├── 验证AKM Suite / Pairwise Cipher / R0KHID
│   │   │   ├── 获取PMK-R1, 生成ANonce
│   │   │   ├── FT_DerivePTK() 推导PTK
│   │   │   └── 构建WPA2 RSNIE
│   │   └── 回复 FT_ACTION_BT_RSP
│   └── 非目标 → FT_RrbEnqueue() 转发给目标AP
│
├── FT_ACTION_BT_CONFIRM (FT Confirm)
│   ├── IsTerminate?
│   │   ├── FT_AuthConfirmHandler()
│   │   │   ├── FT_CalculateMIC() 验证MIC
│   │   │   ├── 查R1KH表, 验证AKM/FTIE字段
│   │   │   ├── 验证PMKR1Name
│   │   │   ├── FT_RIC_ResourceRequestHandle() 处理资源请求
│   │   │   └── 构建GTK/IGTK/OCI子IE
│   │   └── 回复 FT_ACTION_BT_ACK
│   └── 非目标 → 转发
│
├── FT_ACTION_BT_RSP / FT_ACTION_BT_ACK
│   └── 直接转发给对应STA (修改802.11头)
```

### 4.5 FT Association 处理

`FT_AssocReqHandler()` 在 (Re)Association 时调用：

```
(Re)Assoc Request → FT_AssocReqHandler()
├── 检查 FtCapFlag.Dot11rFtEnable
├── 验证 MDID
├── 有 RSNIE?
│   ├── FT_AssocReqRsnValidation():
│   │   ├── FT_CalculateMIC 验证 MIC (含 RSNXE 计数)
│   │   ├── 查 R1KH 表
│   │   ├── 验证 AKM/FTIE 字段 (R0KHID, R1KHID, ANonce, SNonce)
│   │   ├── 验证 RSNXE 中使用标志
│   │   ├── OCI 验证 (ocv_support)
│   │   ├── 验证 PMKID
│   │   ├── 构建 WPA2 RSNIE
│   │   ├── FT_ConstructGTKSubIe(): GTK 用 AES Key Wrap 加密
│   │   ├── FT_ConstructIGTKSubIe(): IGTK 加密
│   │   ├── FT_ConstructBIGTKSubIe(): Beacon保护 BIGTK
│   │   └── FT_ConstructOCISubIe(): OCI 信息
│   └── 构建 R0KHID/R1KHID 子 IE
└── 构建 MDIE 回复
```

### 4.6 GTK/IGTK 构造细节

`FT_ConstructGTKSubIe()` / `FT_ConstructIGTKSubIe()` 使用 AES Key Wrap (RFC 3394) 加密组密钥：

- **GTK**: 用 FT-PTK 的 KEK (128位) 加密，KeyInfo 含 KeyId, 8字节 RSC
- **IGTK**: PMF 连接时构造，含 IPN (6字节), KeyIndex
- **BIGTK**: Beacon 保护模式下构造，含 BIPN (6字节)，通过 `AsicGetTxTsc(TSC_TYPE_BIGTK_PN)` 获取

### 4.7 FT KDP 协议 (Key Distribution Protocol)

`ap_ftkd.c` 实现 AP 间的密钥分发协议：

- **FT_KDP_SIG_FT_ASSOCIATION**: STA 关联时广播 ADD-Notify
- **FT_KDP_SIG_FT_REASSOCIATION**: STA 重关联时发送 MOVE-Request (含 OldApMacAddr)
- **FT_KDP_SIG_KEY_REQ**: 请求 PMK-R1 密钥
- **FT_KDP_SIG_KEY_REQ_AUTO**: 自动密钥请求 (带 R1KHID/S1KHID)
- **FT_KDP_SIG_KEY_RSP_AUTO**: 密钥响应
- **FT_KDP_SIG_KEY_TIMEOUT**: 密钥超时 (踢出 STA)
- **FT_KDP_SIG_ACTION**: RRB 协议转发 FT Action Frame

**KDP 通信路径**:
1. 驱动事件 → `FT_KDP_EventInform()` → 插入队列 → 发送 SIGUSR2 给 IAPP daemon
2. IAPP daemon 通过 ioctl → `FT_KDP_EventGet()` 获取事件
3. `FT_KDP_KeyRequestToUs()`: R1KH 收到密钥请求后查询 PMK 缓存，推导 PMK-R1
4. `FT_KDP_KeyResponseToUs()`: 接收密钥响应，`FT_R1khEntryInsert()` 存储

**PMK 缓存查询**: `FT_QueryKeyInfoForKDP()` → `RTMPSearchPMKIDCache()` → `FT_DerivePMKR1()`

### 4.8 FT RIC (Resource Information Container)

`ft_rc.c` 实现 802.11r 资源信息容器，用于在 FT 切换中提前申请 QoS 资源：

- `FT_RIC_ResourceRequestHandle()` (AP侧): 解析 RIC 请求中的 BA 资源
- `BA_ResourceAllocate()`: 通过 `ba_resrc_rec_add()` 分配 BA 资源
- 资源类型: Block ACK (FT_RIC_TYPE_BA), TSPEC
- 响应格式: RDIE + Resource Descriptor (Status=0 表示成功)

### 4.9 TLV 构造

`ft_tlv.c` 提供 IE 构造原语：

- `FT_InsertMdIE()`: MD IE (EID=54, Len=3, MDID[2] + FtCapPlc[1])
- `FT_InsertFTIE()`: FT IE (EID=55, MICCtr[2] + MIC[16] + ANonce[32] + SNonce[32])
- `FT_FTIE_InsertKhIdSubIE()`: R0KH-ID(1~48字节) / R1KH-ID(6字节) 子IE
- `FT_FTIE_InsertSubIE()`: 通用子IE (GTK/IGTK/BIGTK/OCI)
- `FT_InsertTimeoutIntervalIE()`: 超时间隔 IE

### 4.10 FT初始化与维护

- `FT_CfgInitial()`: 为每个 VAP 初始化随机 R0KH-ID (格式 "Ralink:XX:XX:XX:XX:XX:XX")
- `FT_R1khEntryTabInit()`: 初始化 16 槽哈希表 + 自旋锁
- `FT_R1KHInfoMaintenance()`: 周期性减 KeyLifeTime，超时则 `cntl_disconnect_request()` 踢出 STA

---

## 5. FTM 精细时间测量 (802.11mc)

**文件**: `ftm/ftm.c` (3628行)

### 5.1 概述

802.11mc FTM 在 AP 侧作为 Responder 工作，处理来自 STA (Initiator) 的 FTM 请求帧，测量往返时间 (RTT) 以支持室内定位。

### 5.2 核心流程

```
FTM Request → FTM Session
├── ftm_create_mac_entry(): 创建/查找 MAC Table Entry (STA_REC)
│   ├── 若不存在，创建伪 entry 并填充:
│   │   ├── STA_REC_RA: HT/VHT MCS, BW, NSS
│   │   ├── STA_REC_HT_BASIC: htCI=16429
│   │   └── STA_REC_VHT_BASIC: vhtCI=0x33c939b1, RxMcsMap=0xfffa
│   ├── 调用 wifi_sys_conn_act_FTM()
│   └── sta_force_keep = TRUE
│
├── ftm_req_fw_mc_or_burst():
│   ├── FTMISTA_FIRST_BURST → UniCmdFTM(UNI_CMD_LOC_TAG_RANGE_REQ_MC)
│   ├── FTMISTA_IN_BURST → FtmMCBurst() → HW_SET_FTM_MC_BURST
│   └── FTMISTA_WAIT_SWITCH_BACK → 等待
│
├── ftm_switch_channel(): 切换信道 (忽略 DFS)
├── FtmAddPidPendingNode(): PID 管理
│   ├── PID 范围: 0x21~0x40 (从 DialogToken 派生)
│   └── 维护 PidPendingQ 链表
│
└── TMR 报告 → FtmDeqPidPendingNode() → FtmConvertTodToa()
    ├── TOD/TOA 单位转换: 0.25ns → 0.1ns (×5/2)
    └── 减去基础偏移
```

### 5.3 FTM 参数结构

`FTM_PARAMETER` (PeerReqParm / VerdictParm):
- `status`: FTM 会话状态
- `num_burst_exponent`: 突发次数指数
- `burst_duration`: 突发持续时间编码 (`FTMBST_250US` ~ `FTMBST_128MS`)
- `min_delta_ftm`: 最小 FTM 间隔 (单位 100μs)
- `ftms_per_burst`: 每突发 FTM 帧数
- `ftm_format_and_bw`: 格式和带宽
- `burst_period`: 突发周期
- `asap_capable` / `asap`: ASAP 模式
- `partial_tsf_timer`: 部分 TSF 定时器

### 5.4 LCI 位置信息

`FtmCtrl` 包含 `LCI_FIELD` (位置配置信息):
- Latitude (34位), Longitude (34位), Altitude (30位)
- 不确定性字段: LatitudeUncertainty, LongitudeUncertainty, AltitudeUncertainty
- AltitudeType, Datum, RegLocAgreement, RegLocDSE, DependentSTA

### 5.5 关键辅助函数

- `FtmEncodeBurstDuration()`: 100μs时间→FTM编码
- `FtmGetBurstDuration()`: min_delta_ftm × (ftms_per_burst+1) 计算所需突发时长
- `FtmMinDeltaToMS()`: 100μs → ms 换算
- `FtmGetTmrBaseOffset()`: 获取 TOA/TOD 基础偏移 (当前返回 0)
- `FtmGTE()`: 限制范围无符号比较

---

## 6. Hotspot 2.0 / Passpoint

**文件**: `hs_r2/hotspot.c` (1288行), `hs_r2/wnm.c` (4202行), `hs_r2/gas.c` (1396行)

### 6.1 架构概述

实现 WiFi 联盟 Hotspot 2.0 (Passpoint) 规范，支持:
- ANQP (Access Network Query Protocol) 通过 GAS 传输
- DGAF (Downstream Group-Addressed Frame) 过滤
- Proxy ARP (IPv4/IPv6)
- QoS Map (DSCP-to-UP mapping)
- 与 CR4 协处理器交互卸载

### 6.2 状态机

`HSCTRL_STATE_MACHINE`:
- `HSCTRL_ON`: 使能 Hotspot，设置 `HotspotBSSFlags`，更新 Beacon IE
- `HSCTRL_OFF`: 清除所有 IE，重置 DGAF/ProxyARP/QosMap/WNM 标志
- 状态: HSCTRL_IDLE → (HSCTRL_ON) → (HSCTRL_OFF)

### 6.3 DHCP/DGAF 处理

`HSIPv4Check()`: 拦截 DHCP 广播帧
- 检测 srcPort=67, dstPort=68 (DHCP)
- 若 `DGAFDisable=1` 且 wcid 为 bmc_wlan_idx:
  - 将广播帧源地址替换为客户端硬件地址
  - 调用 `ops->tx_pkt_allowed()` 验证

### 6.4 QoS Map (DSCP 映射)

`hotspot_qosmap_add_pool()` 管理 DSCP-to-UP 映射表:
- 池大小: `MAX_QOS_MAP_TABLE_SIZE`
- 通过 `MtCmdHotspotInfoUpdate()` 下发到 CR4 协处理器
- 更新类型: `fgUpdateBssCapability`, `fgUpdateDSCPPool`, `fgUpdateStaDSCP`
- 每 STA 单独维护 QoS Map 索引

### 6.5 Proxy ARP

`hs_r2/wnm.c` 中的 Proxy ARP 实现：

- **IPv4 Proxy ARP**: `IsIPv4ProxyARPCandidate()` 检测 ARP Request
- **IPv6 DAD**: `IsIpv6DuplicateAddrDetect()` 处理重复地址检测
  - 检查 NS 源地址为 :: (未指定)
  - 目标为 Solicited-Node Multicast (ff02::1:ffXX:XXXX)
- **IPv6 Router Solicitation**: `IsIPv6RouterSolicitation()` (ICMPv6 type 133)
- **IPv6 DHCPv6 Solicit**: `IsIPv6DHCPv6Solicitation()` (UDP src=546, dst=547, msg type=1/4)
- **IPv6 Router Advertisement**: `IsIPv6RouterAdvertisement()` (ICMPv6 type 134)

### 6.6 GRAT ARP / 非请求 NA 过滤

当 DGAF 禁用时:
- `IsGratuitousARP()`: 检测免费 ARP (SenderIP == TargetIP) + ARP Reply (op=2)
- `IsUnsolicitedNeighborAdver()`: 检测非请求邻居通告 (Solicited flag=0)

### 6.7 GAS 协议

`hs_r2/gas.c` 实现 Generic Advertisement Service:

- 协议 ID: `ACCESS_NETWORK_QUERY_PROTOCOL`
- `SendGASIndication()`: 发送 GAS 初始请求事件给守护进程
- `GAS_STATE_MACHINE`: 管理 GAS 会话生命周期
- IE 构造: Roaming Consortium IE, QoS Map Set IE, HS Indication IE
- Beacon/Probe Response 中插入 Hotspot 2.0 IEs

### 6.8 WNM 事件

`SendBTMQueryEvent()` / `SendBTMConfirmEvent()`: 向用户空间守护进程发送 BTM 查询/确认事件:
- 通过 `RtmpOSWrielessEventSend()` 发送 `RT_WLAN_EVENT_CUSTOM`
- OID: `OID_802_11_WNM_BTM_QUERY` / `OID_802_11_WNM_BTM_RSP` / `OID_802_11_WNM_EVENT`
- `OID_802_11_WNM_PROXY_ARP`: Proxy ARP 事件

---

## 7. IGMP/MLD 组播侦听

**文件**: `igmp/igmp_snoop.c` (4558行)

### 7.1 概述

实现 IGMP (IPv4) / MLD (IPv6) Snooping，用于优化无线网络组播流量分发。

### 7.2 核心数据结构

```
MULTICAST_FILTER_TABLE
├── Hash[MULTICAST_HASH_SIZE]      // 组播组哈希表
├── freeMemberPool                  // 成员条目池
├── freeEntryList                   // 空闲条目链表
├── FreeMemberPoolTabLock           // 池锁
└── ref_cnt                         // 引用计数 (支持多 AP 共享)
```

### 7.3 IGMP 表操作

- `MulticastFilterTableInit()`: 初始化组播过滤表，使用全局 `m2u_pMulticastFilterTable` 指针支持共享
- `InsertIgmpMember()`: 插入成员条目
- `DeleteIgmpMember()`: 删除成员
- `isIgmpMacAddr()`: 判断 MAC 是否为 IPv4/IPv6 组播地址 (01:00:5E 或 33:33 前缀)
- IPv6 组播过滤器排除列表: ICMPv6, PIM

### 7.4 MWDS 集成

`isMemberOnMWDSLink()`: 检查成员是否在 MWDS 链路上，用于 WDS 模式下的组播优化。

---

## 8. MAP Multi-AP (EasyMesh)

**文件**: `map/map.c` (4348行)

### 8.1 概述

实现 WiFi 联盟 EasyMesh (Multi-AP) 规范:
- MAP OUI: `{0x50, 0x6F, 0x9A}`, OUI Type: `0x1B`
- 1905 组播 MAC: `01:80:C2:00:00:13`

### 8.2 设备角色

```
MAP_ROLE_FRONTHAUL_BSS  (WDEV_TYPE_AP)
MAP_ROLE_BACKHAUL_STA   (WDEV_TYPE_STA)
```

### 8.3 IE 构造

- `MAP_InsertMapWscAttr()`: WPS Vendor Extension 中插入 MAP 属性
  - 格式: `{0x10,0x49, 0x00,0x06, 0x00,0x37,0x2A, 0x06, 0x01, DevOwnRole}`
- `MAP_InsertMapCapIE()`: Beacon/Probe Response 中插入 MAP Capability IE
  - MAP_R2: 支持 Profile 属性 (0x07) 和 Traffic Separation 属性 (0x08)
- MAP 扩展属性: 0x06 (Multi-AP Extension Attribute)

### 8.4 MAP R2 增强

- Profile 属性 (0x07): 指示 Backhaul 链路状态
- Traffic Separation (0x08): VLAN 分离支持
- 利用 `linux/if_vlan.h` 进行 VLAN 处理
- WNM Notify 事件: OID_802_11_WNM_NOTIFY_REQ (MAP R2 专用)

---

## 9. MBO 多频段操作

**文件**: `mbo/mbo.c` (1686行)

### 9.1 概述

WiFi 联盟 MBO (Multi Band Operation) 规范，提供:
- 增强的邻居报告 (Neighbor Report) 管理
- BTM (BSS Transition Management) 候选项选择
- 与 OCE 和 WNM 深度集成

### 9.2 邻居报告列表

`daemon_nr_list` (per-VAP):
- 最大条目: `DAEMON_NEIGHBOR_REPORT_MAX_NUM`
- 每个条目含: Bssid[6], ChNum, CandidatePref, CandidatePrefSubID=0x3

### 9.3 关键函数

- `nr_list_get_target_bss()`: 选择 CandidatePref 最高的 BSS
- `nr_list_lookup_by_mac_addr()`: 按 BSSID 查找
- `nr_entry_add()`: 添加/更新邻居报告条目

### 9.4 与 WAPP 的依赖

MBO 的所有操作均依赖 `WAPP_SUPPORT` 编译开关，利用 wapp 守护进程提供的邻居报告数据。如果 WAPP 未启用，MBO 函数返回空值。

---

## 10. MBSS 11v 多 BSSID

**文件**: `mbss_11v/mbss_11v.c` (955行)

### 10.1 概述

802.11v Multi-BSSID 支持，一个 Beacon 帧携带多个 BSS 的信息:
- **Transmitted BSSID** (T_BSS): 实际发送 Beacon 的 BSS
- **Non-Transmitted BSSID** (NT_BSS): 信息通过 MBSSID IE 携带
- **Co-Hosted BSSID** (CH_BSS): 协同托管 BSS

### 10.2 角色模式

```c
enum mbss_11v_mode {
    MBSS_11V_NONE = 0,
    MBSS_11V_T    = 1,  // Transmitted
    MBSS_11V_NT   = 2,  // Non-Transmitted
    MBSS_11V_CH   = 3,  // Co-Hosted
};
```

### 10.3 BSSID 地址分配

`mbss_11v_set_if_addr_gen3()` (MT7915+ 芯片):
- 使用 `max_bssid_indicator` 计算 MAC 地址掩码 `MacMask = BITS(0, max_indicator-1)`
- NT BSS 的 MAC = `ref_mac[5] &= ~MacMask; ref_mac[5] |= ((byte5 + mbss_idx) & MacMask)`
- 多 Tx Group 支持: 后续 Tx-BSS 使用 Gen2 地址方法，第 3 字节 bit[0] 翻转避免冲突

### 10.4 MBSSID IE 构建

`mbss_11v_tim_ie_handle()` 在 Beacon 发送时:
- 调用 `bss_mngr_query_mbssid_ie()` 构建 MBSSID IE
- 为每个 NT_BSS 记录 TIM IE 偏移: `pbcn_buf->tim_ie_offset`
- 记录 Capability Info 偏移: `pbcn_buf->cap_ie_pos`
- EHT BE: 额外记录 Multi-Link Traffic IE 偏移

### 10.5 cfg80211 集成 (APCLI)

`parse_mbssid_data()` 解析接收到的 MBSSID Beacon:
- 遍历 MBSSID IE 中的每个 NT Profile
- 调用 `gen_new_bssid()` 计算 NT BSS 的 BSSID
- 调用 `gen_new_ie()` / `merge_profile()` 合并 IE
- 通过 `REPORT_MGMT_FRAME_TO_MLME()` 上报解析后的 Beacon 帧

---

## 11. MLR 多链路重配置

**文件**: `mlr/mlr.c`

实现 WiFi 7 MLO (Multi-Link Operation) 中的多链路重配置功能。因文件较大未逐行展示，核心功能包括：
- 处理 ML Reconfiguration Request/Response 帧
- 管理 TID-to-Link 映射的动态变更
- 与 T2LM 模块协同

---

## 12. MWDS 多 WDS

**文件**: `mwds/mwds.c` (479行)

### 12.1 概述

Multi-WDS (Wireless Distribution System) 支持 4-address 模式帧转发，与 MLO 深度集成。

### 12.2 MLO MWDS 同步

- `mlo_mwds_ap_sync()`: 将 AP 模式下 MLO STA 的所有 link entries 标记 `bSupportMWDS = TRUE`
- `mlo_mwds_apcli_sync()`: AP-Client 模式下同步 MLO MWDS

### 12.3 关键逻辑

使用 RCU 保护访问 `mld_entry->link_entry[i]`:
```c
mt_rcu_read_lock();
mld_entry = rcu_dereference(pEntry->mld_entry);
for (i = 0; i < MLD_LINK_MAX; i++) {
    entry_ptr = mld_entry->link_entry[i];
    entry_ptr->bSupportMWDS = TRUE;
}
mt_rcu_read_unlock();
```

---

## 13. OCE 优化连接体验

**文件**: `oce/oce.c` (1088行), `oce/oce_fils.c`

### 13.1 概述

WiFi 联盟 OCE (Optimized Connectivity Experience) 规范，与 WFA MBO 协同：
- FILS Discovery Frame 发送
- OCE Capability IE (含 OCE Non-OCE Present, 11b Only Present)
- 扫描指示管理

### 13.2 FILS Discovery

- `OceSendFilsDiscoveryAction()`: 当 OCE 能力变化时发送 FILS Discovery Action 帧
- 定时器: `OceResetScanIndication` (重置扫描指示), `OceSetMaxChannelTimesUp` (信道占用计时)

### 13.3 OCE Capability Indication

通过位操作管理:
```c
OCE_SET_CONTROL_FIELD(pOceCtrl->OceCapIndication, value, OCE_NONOCE_PRESENT_MASK, OCE_NONOCE_PRESENT_OFFSET);
OCE_SET_CONTROL_FIELD(pOceCtrl->OceCapIndication, value, OCE_11B_ONLY_PRESENT_MASK, OCE_11B_ONLY_PRESENT_OFFSET);
```

---

## 14. Power Save / U-APSD

**文件**: `ps/ps.c` (200行), `ps/uapsd.c`

### 14.1 省电模式

- `RtmpPsIndicate()`: 更新 STA 省电模式状态
  - 芯片能力: `APPSMode == APPS_MODE2` 时由固件处理
  - 否则驱动管理 PS 队列
- `RtmpHandleRxPsPoll()`: 处理 PS-Poll 帧
- `RtmpCleanupPsQueue()`: 清理省电队列

### 14.2 U-APSD

`ps/uapsd.c` 实现非调度自动省电传输 (Unscheduled Automatic Power Save Delivery):
- AC-specific 触发/传输机制
- QoS Data 帧触发

---

## 15. RED 随机早期检测

**文件**: `red/red_ctrl.c` (1274行)

### 15.1 概述

硬件 RED (Random Early Detection) 用于 QoS 队列管理，在队列满之前主动丢弃报文，避免 TCP 全局同步。

### 15.2 阈值配置

```c
// 全阈值百分比 (共8级)
au4RedFullThdTBTC[HWRED_MAX_THLD_NUM] = {15, 30, 45, 60, 75, 95, 100, 107}
// 丢包阈值 (4个队列 × 8级)
au4RedDropThdTBTC[HWRED_MAX_BN_NUM][HWRED_MAX_THLD_NUM]
```

### 15.3 AC Tail Drop 阈值

每个 AC (Voice/Video/BestEffort/Background) 独立配置:
```c
auACTailDropMinThldSingleBand[4][AC_NUM] = {
    {900, 1500, 1900, 1900}, ...  // 4个频段
}
```

- 阈值单位: 页面数 (HWRED_MAX_PAGE_NUM)
- 支持 Single Band / Triple Band Two Chip (TBTC) 模式

### 15.4 硬件接口

通过 `MT_WM_RED_CTRL` 相关命令与硬件交互，RED 逻辑在 Wi-Fi MAC 中硬件执行。

---

## 16. RRM 无线资源测量 (802.11k)

**文件**: `rrm/rrm.c` (2584行), `rrm/rrm_sanity.c`, `rrm/rrm_tlv.c`

### 16.1 概述

802.11k Radio Resource Measurement:
- Beacon Report (信标报告)
- Neighbor Report (邻居报告)  — 与 Band Steering / MBO / WNM BTM 协作
- Quiet Element (静默期管理)

### 16.2 静默期 (Quiet)

`RRM_Quiet` 状态机:
- `RRM_QUIET_IDLE` → (设置QuietOffset/QuietDuration) → `RRM_QUIET_SILENT` → `RRM_QUIET_IDLE`
- 使用双定时器: `QuietOffsetTimer` (延迟启动) + `QuietTimer` (静默持续)
- 所有 BSSID 遍历设置

### 16.3 使能与 IOCTL

- `Set_Dot11kRRM_Enable_Proc()`: 设置 `bDot11kRRMEnable`
  - TRUE → CapabilityInfo 设置 RRM_CAP_BIT
  - 调用 `UpdateBeaconHandler()` 更新 Beacon
- `Set_BeaconReq_Proc()`: 信标请求配置
- `Set_BeaconReq_RandInt_Proc()`: 随机间隔
- `Set_BeaconReq_LastBcnRptInd_Proc()`: 最后信标报告指示

### 16.4 Neighbor Report IE 构造

`RRM_InsertNeighborRepIE()` 构造邻居报告 IE:
- BSSID Info (4字节): APReachAble, Security, KeyScope, SpectrumMng, Qos, APSD, RRM, DelayBlockAck, ImmediateBA
- Regulatory Class, Channel Number, PhyType (2G=7, 5G=9)
- 可选 Sub-Elements: BSS Transition Candidate Preference (最大224字节)

### 16.5 RRM TLV 解析

`rrm/rrm_tlv.c`: 解析 RRM 请求中的 TLV 元素
`rrm/rrm_sanity.c`: 合法性检查

---

## 17. T2LM TID-to-Link 映射

**文件**: `t2lm/t2lm.c` (4007行)

### 17.1 概述

WiFi 7 MLO TID-to-Link Mapping，将不同 TID 的流量映射到不同链路:
- TID 0-7: 802.11 QoS 优先级
- 每个 TID 可分配到一个或多个 Link
- 缺省映射: 所有 TID → 所有 Link

### 17.2 MLO 集成

- `get_bss_entry_by_netdev()`: 通过 net_device 查找 `bmgr_entry`
- `find_ap_mld_by_mld_addr()`: 通过 MLD MAC 地址查找 `bmgr_mlo_dev`
- 使用 `bss_mngr` 全局管理器查询 MLD 结构

---

## 18. TWT 目标唤醒时间 (802.11ax)

**文件**: `twt/twt_core.c` (5552行)

### 18.1 概述

Target Wake Time (802.11ax HE) 允许 STA 和 AP 协商唤醒时间表，实现节能:
- Individual TWT: 单 STA 协商
- Broadcast TWT: AP 广播 TWT 调度
- TWT Agreement: STA-AP 之间的 TWT 协议

### 18.2 核心结构

```c
struct TWT_CTRL_T {
    struct twt_link_node *twt_link[SCH_LINK_NUM];  // 调度/非调度链路
    NDIS_SPIN_LOCK twt_rec_lock;
};

struct twt_link_node {
    UINT8 type;          // Individual / Broadcast
    UINT8 state;         // TWT_STATE_SW_OCCUPIED, TWT_STATE_ACCEPTED...
    // ... TWT 参数, 唤醒时间等
};
```

### 18.3 TWT Agreement 生命周期

```
1. twt_ctrl_acquire_twt_node(): 分配节点
2. twt_ctrl_acquire_twt_agrt(): 分配 Agreement
   → mt_asic_twt_agrt_alloc(wdev, &agrt_para, agrt_mgmt)
   → FW 返回 agrt_mgmt->sts (0=成功), agrt_mgmt->res_id
3. ... TWT 活动 ...
4. twt_ctrl_release_twt_agrt_by_node(): 释放 Agreement
   → mt_asic_twt_agrt_free(wdev, &agrt_para)
5. twt_ctrl_release_twt_node(): 释放节点
```

### 18.4 硬件接口

- `mt_asic_twt_agrt_alloc()` / `mt_asic_twt_agrt_free()`: 通过 FW 命令与硬件交互
- `twt_agrt_cmd_set()`: 构建 TWT Agreement 控制命令

---

## 19. TxBF 发射波束成形 / MU-MIMO

**文件**: `txbf/bf.c`, `cmm_mumimo.c`, `cmm_txbf_cal_mt.c`, `cmm_txbf_mt.c`, `txbf_wrapper_embedded.c`, `ap_mumimo.c`

### 19.1 模块结构

| 文件 | 功能 |
|------|------|
| `bf.c` | Beamforming 基础架构 |
| `cmm_mumimo.c` | MU-MIMO 通用管理 |
| `cmm_txbf_cal_mt.c` | MTK 专用 TxBF 校准 |
| `cmm_txbf_mt.c` | MTK 专用 TxBF 算法 |
| `txbf_wrapper_embedded.c` | TxBF 嵌入式封装接口 |
| `ap_mumimo.c` | AP 侧 MU-MIMO 控制 |

### 19.2 TxBF 功能

- 显式波束成形 (Explicit BF): 基于 STA 反馈的信道状态信息 (CSI) 矩阵
- 隐式波束成形 (Implicit BF): 基于信道互易性 (利用 ACK 帧)
- 探测 (Sounding) 帧管理
- 校准 (Calibration): 补偿收发链路的相位/幅度差异

### 19.3 MU-MIMO

- **DL MU-MIMO**: AP 同时向多个 STA 发送
- **UL MU-MIMO**: 多个 STA 同时向 AP 发送 (OFDMA 协同)
- 用户分组 (Grouping): 基于信道相关性分组
- 资源单元 (RU) 分配 (OFDMA)

### 19.4 与 MT7992 硬件交互

- 波束成形矩阵计算在基带硬件执行
- 驱动通过 FW 命令配置 Sounding 参数
- CSI 矩阵从硬件读取

---

## 20. VoW 语音 WiFi 优化

**文件**: `vow/ap_vow.c` (6276行)

### 20.1 概述

Voice over WiFi 优化引擎，通过 DRR (Deficit Round Robin) 和 Airtime Fairness 机制保障语音/视频流量质量。

### 20.2 关键硬件寄存器

MT7992 UMAC 寄存器:
```
UMAC_DRR_TABLE_CTRL0     = 0x00008388  // DRR 表控制
UMAC_DRR_TABLE_WDATA0    = 0x00008340  // DRR 表写入数据
UMAC_DRR_TABLE_WDATA1    = 0x00008344
UMAC_DRR_TABLE_WDATA2    = 0x00008348
UMAC_DRR_TABLE_WDATA3    = 0x0000834C
UMAC_DRR_TABLE_RDATA0    = 0x00008350  // DRR 表读取数据
```

### 20.3 Charge 模式 (Token Bucket + DRR)

```c
#define UMAC_CHARGE_BW_TOKEN_BIT_MASK      BIT(0)  // 带宽 Token
#define UMAC_CHARGE_BW_DRR_BIT_MASK        BIT(1)  // 带宽 DRR
#define UMAC_CHARGE_AIRTIME_DRR_BIT_MASK   BIT(2)  // 空口时间 DRR
#define UMAC_CHARGE_ADD_MODE_BIT_MASK      BIT(3)  // 添加模式
```

- 操作码: `UMAC_CHARGE_OP_BASE (0x80)`
- STA ID 偏移: 0, Queue ID 偏移: 8
- BSS Group 偏移: 0 (最大16组)
- WDATA: Charge Length[0:15] + Charge Time[16:31]

### 20.4 默认空口时间

`VOW_DEF_AVA_AIRTIME = 1000000 μs` (1秒基线)

### 20.5 全局追踪

```c
UINT32 vow_tx_time[MAX_LEN_OF_MAC_TABLE];
UINT32 vow_rx_time[MAX_LEN_OF_MAC_TABLE];
```

每 STA 的发送/接收空口时间统计，用于公平调度计算。

---

## 21. WAPP 无线应用协议守护接口

**文件**: `wapp/wapp.c` (~2700行)

### 21.1 概述

WAPP (Wireless Application Protocol) 提供驱动与 `wappd` 用户空间守护进程之间的 IPC 通道:
- 邻居报告同步
- BTM 请求/响应传递
- WNM 通知事件
- MBO 参数同步

### 21.2 事件类型

通过 WEXT ioctl 传递消息:
- `OID_802_11_WNM_BTM_QUERY` / `OID_802_11_WNM_BTM_RSP`
- `OID_802_11_WNM_NOTIFY_REQ`
- `OID_802_11_WNM_EVENT` (通用 WNM 事件)
- WAPP 专用 OID 用于守护进程通信

---

## 22. WHC 全屋覆盖事件通知

**文件**: `whc/event_notifier.c` (~200行)

### 22.1 概述

Whole Home Coverage 事件通知器，负责:
- 向用户空间守护进程发送拓扑变化事件
- 传递 STA 关联/断开事件
- 触发 EasyMesh 拓扑更新

---

## 23. WPS 无线保护设置

**文件**: `wps/wsc.c`, `wsc_tlv.c`, `wsc_ufd.c`, `wsc_v2.c`

### 23.1 概述

Wi-Fi Protected Setup (WPS/WSC) 实现:
- **PBC** (Push Button Configuration)
- **PIN** (Personal Identification Number)
- **UFD** (USB Flash Drive) 配置
- **WPS 2.0** 增强安全性

### 23.2 TLV 处理

`wsc_tlv.c`: WSC IE TLV 解析和构造
- 厂商扩展: MAP Multi-AP 属性
- WPS 状态机在关联/认证时检查 `bWscTrigger` 标志

### 23.3 与 Band Steering 交互

当 WPS 触发时，Band Steering 自动将 WPS STA 加入白名单 (`AddWpsWhiteList`)，确保 WPS 配置过程不被频段引导拦截。

---

## 24. 与 HNAT/WHNAT/WED 硬件加速的交互

### 24.1 交互点

| 模块 | 交互方式 | 说明 |
|------|----------|------|
| Band Steering | 无直接交互 | 在 Probe/Auth 层拦截，不影响数据面 |
| IGMP Snoop | 组播表与 HNAT 共享 | 组播成员变化需同步到 HNAT 硬件表 |
| MWDS | 4-addr 帧与 WED 协同 | WDS 帧需要特殊 WED 处理路径 |
| Hotspot QoS Map | DSCP 映射影响 WED | QoS Map 变更需更新 WED DSCP→Queue 映射 |
| VoW | DRR/Airtime 与 WED 协调 | 空口公平性与 WED 加速的令牌桶需协调 |
| RED | 硬件队列管理 | RED 阈值直接作用于 WoR 硬件队列 |
| TxBF/MU-MIMO | 与 WED 聚合协同 | 波束成形组影响 WED 的数据聚合策略 |

### 24.2 Hotspot QoS Map → WED 交互

`hotspot_add_qos_map_pool_to_cr4()` 中设置了 `cp_support_off_by_qos_map`:
```c
pAd->cp_support_off_by_qos_map = TRUE;
set_cp_support_en(pAd, "1");
```
这会影响 WED 的 DSCP 卸载处理。

### 24.3 VoW DRR → 硬件加速协调

VoW 通过 UMAC 寄存器直接控制硬件 DRR 表，与 WED 的令牌桶机制共享底层硬件资源：
- DRR 表索引: STA ID + Queue ID
- Charge 操作: 更新令牌桶余额
- 与 WED 的流量整形策略需保持一致

---

## 25. cfg80211/nl80211 内核接口映射

### 25.1 各模块的 cfg80211 交互

| 模块 | cfg80211 交互 | 说明 |
|------|--------------|------|
| Band Steering | 无直接调用 | 通过私有 WEXT ioctl 与守护进程通信 |
| FT | `RT_CFG80211_SUPPORT` 条件编译 | CRYPTO API 用于密钥推导 (替代内置 KDF/SHA) |
| HS 2.0 | `RtmpOSWrielessEventSend()` | 通过 nl80211 vendor event 发送 HS 事件 |
| WNM | `cfg80211_find_ie()` 等 | Probe Response IE 解析 |
| MBSS 11v | `cfg80211_find_elem_match()` | 多 BSSID 解析使用 cfg80211 API |
| MAP | `cfg80211/cfg80211.h` | 配置接口 |

### 25.2 nl80211 Vendor Events

驱动通过 `RtmpOSWrielessEventSend(RT_WLAN_EVENT_CUSTOM, OID_*)` 向用户空间发送 vendor-specific nl80211 事件:
- `OID_BNDSTRG_MSG` → Band Steering 事件
- `OID_802_11_HS_ONOFF` → Hotspot 开关事件
- `OID_802_11_WNM_BTM_QUERY` → BTM Query 事件
- `OID_802_11_WNM_BTM_RSP` → BTM Response 事件
- `OID_802_11_WNM_PROXY_ARP` → Proxy ARP 事件
- `OID_802_11_WNM_EVENT` → 通用 WNM 事件

---

## 26. MT7992 硬件寄存器交互摘要

### 26.1 直接寄存器访问

| 模块 | 寄存器 | 操作 | 说明 |
|------|--------|------|------|
| VoW | `UMAC_DRR_TABLE_CTRL0` (0x8388) | R/W | DRR 表控制寄存器 |
| VoW | `UMAC_DRR_TABLE_WDATA0-3` (0x8340-834C) | W | DRR 表写入数据 |
| VoW | `UMAC_DRR_TABLE_RDATA0` (0x8350) | R | DRR 表读取数据 |
| VoW | `WF_WTBLON` (0x29000) | R/W | 无线表在线状态 |
| VoW | `LPON_FREE_RUN` (0x2B07C) | R | 低功耗自由运行计数器 |
| TWT | 通过 FW CMD | R/W | TWT Agreement 硬件分配 |

### 26.2 通过 FW 命令交互

| 模块 | FW 命令 | 方向 | 说明 |
|------|---------|------|------|
| Band Steering | 无 | - | 纯软件判断 |
| TWT | `mt_asic_twt_agrt_alloc/free` | Driver→FW | TWT Agreement 管理 |
| FTM | `UniCmdFTM(UNI_CMD_LOC_TAG_RANGE_REQ_MC)` | Driver→FW | FTM 突发请求 |
| FTM | `HW_SET_FTM_MC_BURST` | Driver→FW | FTM 硬件突发设置 |
| Hotspot QoS | `MtCmdHotspotInfoUpdate` | Driver→FW | QoS Map 卸载到 CR4 |
| Hotspot BSS | `hotspot_update_bss_info_to_cr4` | Driver→CR4 | BSS 配置卸载 |
| TxBF | (Sound/CSI 命令) | Driver↔FW | 波束成形参数 |
| RED | `MT_WM_RED_CTRL` | Driver→HW | RED 阈值配置 |

### 26.3 ASIC 硬件调用

| 函数 | 用途 | 模块 |
|------|------|------|
| `AsicGetTxTsc(TSC_TYPE_GTK_PN)` | 获取 GTK PN | FT (GTK 构造) |
| `AsicGetTxTsc(TSC_TYPE_BIGTK_PN)` | 获取 BIGTK BIPN | FT (BIGTK 构造) |
| `MtAsicSetMbssWdevIfAddrGen2` | BSSID 地址分配 | MBSS 11v |

### 26.4 CR4 协处理器卸载

多个模块将功能卸载到 MT7992 的 CR4 协处理器:
- **Hotspot BSS Flags**: 通过 `hotspot_update_bss_info_to_cr4()` 更新 CR4 BSS 配置
- **QoS Map**: 通过 `hotspot_add_qos_map_pool_to_cr4()` 卸载 DSCP 映射
- **DGAF**: `hotspot_update_bssflag(fgDGAFDisable, ...)` 更新 CR4 标志

### 26.5 Band 索引映射

所有硬件操作通过 `hc_get_hw_band_idx(pAd)` 获取当前频段索引:
- `BAND0` → 2.4GHz
- `BAND1` → 5GHz/6GHz
- `INVALID_WIFI_RAM_BAND_NUM` → 无效

---

## 附录 A: 编译开关清单

| 宏定义 | 模块 | 说明 |
|--------|------|------|
| `BAND_STEERING` | Band Steering | 频段引导主开关 |
| `CCN67_BS_SUPPORT` | CCN67 BS | 基于客户端数的频段平衡 |
| `DOT11R_FT_SUPPORT` | FT | 802.11r 快速漫游 |
| `HOSTAPD_11R_SUPPORT` | FT | Hostapd 11r 集成 |
| `FTM_SUPPORT` | FTM | 802.11mc 定位 |
| `CONFIG_HOTSPOT` | Hotspot | Hotspot 2.0 |
| `CONFIG_HOTSPOT_R2` | Hotspot R2 | Hotspot 2.0 Release 2 |
| `CONFIG_PROXY_ARP` | Proxy ARP | Proxy ARP (独立于 HS) |
| `CONFIG_DOT11U_INTERWORKING` | GAS | 802.11u 互联 |
| `CONFIG_DOT11V_WNM` | WNM | 802.11v WNM |
| `IGMP_SNOOP_SUPPORT` | IGMP | IGMP/MLD Snooping |
| `CONFIG_MAP_SUPPORT` | MAP | Multi-AP (EasyMesh) |
| `MBO_SUPPORT` | MBO | Multi Band Operation |
| `OCE_SUPPORT` | OCE | Optimized Connectivity |
| `DOT11V_MBSSID_SUPPORT` | MBSS 11v | 多 BSSID |
| `DOT11K_RRM_SUPPORT` | RRM | 802.11k 无线测量 |
| `DOT11_HE_AX` + `WIFI_TWT_SUPPORT` | TWT | Target Wake Time |
| `TXBF_SUPPORT` | TxBF | 波束成形 |
| `MU_MIMO_SUPPORT` | MU-MIMO | 多用户 MIMO |
| `MWDS` | MWDS | 多 WDS |
| `CFG_RED_SUPPORT` | RED | 随机早期检测 |
| `WSC_INCLUDED` | WPS | WPS/WSC |
| `WAPP_SUPPORT` | WAPP | 守护进程接口 |
| `BCN_PROTECTION_SUPPORT` | FT BIGTK | Beacon 保护 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | Band Steering | 速率控制固件卸载 |
| `MT_DFS_SUPPORT` | FTM | DFS 雷达检测 |
| `DOT11_EHT_BE` | T2LM, MWDS, MBSS | WiFi 7 EHT |

## 附录 B: 全局共享结构

`BSS_STRUCT` (pAd->ApCfg.MBSSID[i]) 各模块扩展:
```c
struct _BSS_STRUCT {
    struct wifi_dev wdev;
    // Band Steering
    BND_STRG_CLI_TABLE BndStrgTable;
    // CCN67 BS
    struct bs_cli_table BSTable;
    // Hotspot
    HOTSPOT_CTRL HotSpotCtrl;
    // GAS
    GAS_CTRL GASCtrl;
    // WNM
    WNM_CTRL WNMCtrl;
    // MBSS 11v
    struct mbss_11v_ctrl mbss_11v;
    // WPS
    WSC_CTRL WscControl;
    // ... 其余
};
```

---

> **文档生成信息**: 基于对 42 个 .c 源文件的逐行阅读，总计超过 80,000 行源码。
> **关键发现**: COSR 模块为空存根 (15行)；dyn_steering_ld.c 为存根 (21行)；各模块主要通过 WEXT ioctl + RtmpOSWrielessEventSend 与用户空间守护进程通信；VoW 模块直接操作 MT7992 UMAC 寄存器；Hotspot QoS Map 通过 CR4 协处理器卸载。
