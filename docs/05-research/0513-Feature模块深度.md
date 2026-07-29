# MTK WiFi 7 驱动 Feature 模块深度技术文档

> **版本**: v9.2 | **日期**: 2026-06-30 | **设备**: MT7992 (WiFi 7 BE19000) / MT7988
> **阅读范围**: feature/ 子目录全部 42 个 .c 源文件
> **源路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/`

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
- `CLI_STATUS_REQ` / `CLI_STATUS_RSP`: 客户端状态查询（含 MCS(Modulation and Coding Scheme, 调制编码方案)/NSS/RSSI/吞吐量）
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

### 2.9 编译条件与配置参数

编译宏：`BAND_STEERING`，子宏 `BND_STRG_DBG`（调试）、`BND_STRG_HEARTBEAT_MONITOR`。驱动版本 `BNDSTRG_DRIVER_VER = "3.1.2"`（ap_band_steering.c:24）。CCN67 BS 子模块由 `CCN67_BS_SUPPORT` 条件编译。

| 参数名 | 说明 |
|--------|------|
| `BandSteering` | 频段引导使能（0/1），写入 `pAd->ApCfg.BandSteering` |
| `BndStrgBssIdx` | 参与频段引导的 BSS 索引列表，写入 `pAd->ApCfg.BndStrgBssIdx[]` |

Band Steering 不直接与 hw_ctrl/MCU 交互，通过 `BndStrgSendMsg()` 与用户态 daemon 通信。心跳监控机制：daemon 20 次心跳未变化后自动恢复（ap_band_steering.c:1922），防止 daemon 异常导致频段引导永久卡死。MT7992 完全兼容，无芯片排除条件。

---

## 3. COSR 协同空间复用

**文件**: `cosr/cosr_core.c` (15行)

该文件当前为空实现，仅包含条件编译头：
```c
#ifdef RT_CFG80211_SUPPORT
#endif /* RT_CFG80211_SUPPORT */
```
COSR（Coordinated Spatial Reuse）功能尚未在此驱动版本中实现。该特性在 WiFi 7 (802.11be) 中定义，用于多 AP 间的协同空间复用。

### 3.1 802.11ax Spatial Reuse（已实现，未暴露 UCI）

**文件**: `sr_cmd.c` (13376行)

驱动已完整实现 802.11ax Spatial Reuse，通过 `sr_cmd.c` 的固件命令下发。4 个 dat 字段控制：

| dat 字段 | 含义 | 默认值 | 当前 UCI/LuCI 映射 |
|----------|------|--------|-------------------|
| `SREnable` | SR 总开关 | 1 | 无 |
| `SRMode` | SR 模式（0/1/2，与 EasyMesh/MAP 相关） | 0 | 无 |
| `SRSDEnable` | SR Signal Detection 开关 | 1 | 无 |
| `SRDPDEnable` | SR Dynamic Packet Detection | 0 | 无 |

**代码路径**：`cmm_profile.c:7985-7992` 解析 → `sr_cmd.c:364-530` 通过 `UNI_CMD_SR_CFG_*` 下发固件 → `mgmt_he.c:969-995` 构造 HE SR IE。

> 当前 SR 通过 dat 模板默认值生效，无 UCI/LuCI 暴露。如需用户可配置，参考 BSS Color 链路（`he_bss_color` → `BSSColorValue`）新增 `spatial_reuse` 等 UCI 字段。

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

### 4.11 编译条件与配置参数

编译宏：`DOT11R_FT_SUPPORT`。子宏：`CONFIG_AP_SUPPORT`（AP侧）、`CONFIG_STA_SUPPORT`（STA侧）、`HOSTAPD_11R_SUPPORT`。编译5个.o文件（ap_ftkd.o/ft.o/ft_iocl.o/ft_rc.o/ft_tlv.o）。

| 参数名 | 说明 |
|--------|------|
| `Dot11rFtEnable` | FT 使能（0/1），写入 `FtCfg.FtCapFlag.Dot11rFtEnable` |
| `Dot11rFtRic` | RIC（Resource Information Container）使能 |
| `Dot11rFtOtd` | FT-over-DS 使能（0/1），写入 `FtCfg.FtCapFlag.FtOverDs` |
| `FtMdId{N}` | FT Mobility Domain ID（2字节hex），per-BSS，写入 `FtCfg.FtMdId` |

FT 不直接与 hw_ctrl/MCU 交互，通过 IAPP 协议与 KDP daemon 通信（`FT_KDP_EventInform()`），daemon 通过 TCP 传递 R0KH/R1KH 安全块。FT 显著降低漫游延迟（数百毫秒降至数十毫秒）。MT7992 完全兼容。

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

### 5.6 编译条件与关键要点

编译宏：`FTM_SUPPORT`。FTM 无直接 dat 参数，通过 ioctl/proc 命令配置（`Set_FtmLciValue_Proc` 等 LCI 参数设置函数）。核心函数：`ftm_switch_channel()`（测量前切换信道，临时忽略DFS）、`ftm_create_mac_entry()`（为FTM peer创建包含完整HT/VHT能力的fake mac entry，占用mac table资源）。

hw_ctrl交互：`UniCmdFTM(pAd, wdev, tag, val)`发送`UNI_CMD_LOC_TAG_RANGE_REQ_MC`/`RANGE_REQ_MC_BURST`等命令。`HW_SET_FTM_MC_BURST(pAd, wdev)`触发硬件MC burst。

关键风险：FTM测量期间AP在非工作信道上，短暂影响正常业务。FTM peer的fake mac entry测量完成后需清理。MT7992完全兼容。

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

### 6.9 编译条件

HS R2 实际包含三个独立协议：GAS（`CONFIG_DOT11U_INTERWORKING`）、Hotspot 2.0（`CONFIG_HOTSPOT`/`CONFIG_HOTSPOT_R2`）、WNM/BTM（`CONFIG_DOT11V_WNM`）。Proxy ARP由`CONFIG_PROXY_ARP`独立控制。

不直接与hw_ctrl/MCU交互，通过`RtmpOSWrielessEventSend()`向daemon发送wext事件。QoS Map通过CR4协处理器卸载（`hotspot_add_qos_map_pool_to_cr4()`）。Proxy ARP在数据路径中拦截ARP/ND报文代为响应，显著减少空口广播流量。MT7992完全兼容。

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

### 7.5 编译条件与配置参数

编译宏：`IGMP_SNOOP_SUPPORT`。子宏：`IGMP_TVM_SUPPORT`（TV Mode）、`IGMP_SNOOPING_OFFLOAD`（硬件offload）、`IGMP_SNOOPING_NON_OFFLOAD`（纯软件）。offload由`IS_ASIC_CAP(pAd, fASIC_CAP_MCU_OFFLOAD)`运行时判断。

| 参数名 | 说明 |
|--------|------|
| `IgmpSnEnable` | per-BSS IGMP Snooping使能（0/1），支持`;`分隔多BSS，写入`wdev->IgmpSnoopEnable`，含TV Mode子参数 |

使用预分配成员池（`FREE_MEMBER_POOL_SIZE`）避免频繁内存分配，引用计数管理全局单例表。MT7992完全兼容。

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

### 8.5 编译条件与配置参数

编译宏：`CONFIG_MAP_SUPPORT`。子宏版本：`MAP_R2`（profile+traffic separation+VLAN）、`MAP_R3`（SR集成）、`MAP_R4`（backhaul BSS VLAN）、`MAP_R5`（DSCP policy）。

| 参数名 | 说明 |
|--------|------|
| `MapMode` | MAP模式（0=禁用,1=R1,2=R2,3=R3），写入`pAd->MAPMode` |
| `MapStatsDisable` | MAP统计禁用 |
| `MapAccept3Addr` | 接受3地址帧（CONFIG_MAP_3ADDR_SUPPORT） |
| `MapBalance` | MAP负载均衡 |
| `SRMeshUlMode` | SR Mesh上行模式（CFG_SUPPORT_FALCON_SR） |

MAP OUI为`{0x50, 0x6F, 0x9A}`，1905.1组播MAC为`01:80:C2:00:00:13`。MAP使能后关闭RCSA、禁用ApCli（turnkey模式）、修改UniCmd逻辑、降低调试日志级别，影响范围远超其他Feature模块。MT7992完全兼容。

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

### 9.5 编译条件

编译宏：`MBO_SUPPORT`（与OCE共享mbo.c源文件在`MBO_SUPPORT || OCE_SUPPORT`下编译）。MBO不直接与hw_ctrl/MCU交互，通过`RtmpOSWrielessEventSend()`向用户态daemon发送wext事件。MT7992完全兼容。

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

### 10.6 编译条件

编译宏：`DOT11V_MBSSID_SUPPORT`。MBSS 11v不直接与hw_ctrl/MCU交互，通过`bss_mngr_query_mbssid_ie()`查询BSS管理器获取MBSSID IE。MT7915+芯片使用`mbss_11v_set_if_addr_gen3()`分配地址，支持多Tx Group场景。ApCli侧通过`REPORT_MGMT_FRAME_TO_MLME()`上报解析后的非TX BSS beacon。MT7992完全兼容。

---

## 11. MLR 多链路重配置

**文件**: `mlr/mlr.c`

实现 WiFi 7 MLO (Multi-Link Operation) 中的多链路重配置功能。因文件较大未逐行展示，核心功能包括：
- 处理 ML Reconfiguration Request/Response 帧
- 管理 TID-to-Link 映射的动态变更
- 与 T2LM 模块协同

### 11.1 编译条件与配置

编译宏：`MLR_SUPPORT`（源文件内宏控制）。MLR是MediaTek私有MLO特性，通过Vendor IE协商V1/V2版本。

| 参数名 | 说明 |
|--------|------|
| `MLREnable` | MLR使能（0/1），写入`pAd->CommonCfg.bMLREnable` |
| `MLRVersion` | MLR版本（1=V1, 2=V2），V2增加Low RCPI状态指示 |

与hw_ctrl交互：`UniCmdStaRecForceMlrState(pAd, wcid, state)`设置per-STA MLR强制状态（仅MLR_MODE_MLR_V2时执行）。MT7992完全兼容。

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

### 13.4 编译条件与关键要点

编译宏：`OCE_SUPPORT`，FILS子宏：`OCE_FILS_SUPPORT`。OCE与MBO共享源文件，使用相同OUI `{0x50,0x6f,0x9a,0x16}`。通过ioctl配置RSSI拒绝阈值、FILS Discovery Frame控制。hw_ctrl交互：`HW_SET_FRAME_OFFLOAD`将FILS Discovery帧offload到固件。MT7992完全兼容。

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

### 14.3 编译条件与关键要点

PS模块（ps.c）无编译宏保护，始终编译。UAPSD由`UAPSD_SUPPORT`控制（源文件内宏）。dat参数：`UAPSDCapable`（STA侧）、`ApCliUAPSDCapable`（ApCli侧）。

关键机制：当芯片支持APPS_MODE2（高级省电模式2）时，PS-Poll处理由固件完成，驱动仅更新entry状态——`RtmpHandleRxPsPoll()`直接返回，`RtmpPsIndicate()`仅更新entry/tr_entry而不执行传统PS队列管理。UAPSD的Service Period管理通过`UAPSD_TriggerFrameHandle`实现，包含Max SP Length限制和per-AC优先级排序。MT7992完全兼容。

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

### 15.5 编译条件与核心函数

编译宏：`CFG_RED_SUPPORT`。子模式：`CFG_RED_HOST_RED`（主机侧bad node检测）、`CFG_RED_RAAC_TAIL_DROP`（RAAC尾部丢弃）、`CFG_RED_HW_ACM`（硬件ACM）。MCU offload由`PD_GET_RED_MCU_OFFLOAD()`运行时判断。

| 函数 | 逻辑 |
|------|------|
| `acm_init(pAd)` | RED初始化（HW ACM模式），设置PBC控制 |
| `set_red_enable(pAd, arg)` | 使能/禁用RED，通过UniCmdSetRedEnable通知N9，MtCmdCr4Set通知CR4 |
| `red_bad_node(wlanIdx, ATC_WATF, pAd)` | 检测bad node，调整丢弃阈值和shift bit（Host RED模式） |
| `red_update_target_delay(ATC_WATF, pAd)` | 更新目标延迟（ATC/WATF模式切换） |
| `red_send_cmd(pAd, opMode, param, sta_num)` | 发送RED命令到MCU（RAAC模式） |

hw_ctrl交互：MCU命令`EXT_CMD_ID_CR4_SET`，CR4命令ID `CR4_SET_ID_RED_ENABLE`。UniCmd：`UniCmdSetRedEnable(pAd, HOST2N9)`通知N9 CPU。

**关键耦合**：RED的bad node检测直接读取`pAd->vow_cfg.en_bw_ctrl`和`en_airtime_fairness`（red_ctrl.c），RED行为受VOW配置影响。Host RED模式的bad node定时器（BADNODE_TIMER_PERIOD）增加CPU开销。MT7992完全兼容，无芯片级排除条件。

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

### 16.6 编译条件

编译宏：`DOT11K_RRM_SUPPORT`。dat参数：`RRMEnable`（per-BSS使能，支持`;`分隔多BSS）。RRM不直接与hw_ctrl/MCU交互，通过`RtmpOSWrielessEventSend()`发送wext事件。Quiet Period机制：`RRM_QUIET_IDLE`→`RRM_QUIET_SILENT`双定时器状态机。MT7992完全兼容。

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

### 17.3 编译条件

编译宏：`DOT11_EHT_BE`（仅WiFi 7/802.11be条件编译）。T2LM是代码量最大的WiFi 7 Feature模块（4007行），实现完整AP/STA侧TID-to-Link Mapping，包括AT2LM合约管理（id/state/sts/tid_map）、TSF过期自动切换、non-T2LM路径的Request/Response/Teardown处理。hw_ctrl交互通过`UniCmdStaRecEhtBasic`更新peer link tid_map，通过`wapp_report_t2lm_response_status()`上报状态。MT7992完全兼容。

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

### 18.5 编译条件与 dat 参数

编译宏：`DOT11_HE_AX` + `WIFI_TWT_SUPPORT` 双重条件（源文件内宏控制）。

| 参数名 | 说明 | 读取位置 |
|--------|------|----------|
| `TWTSupport` | TWT 支持等级（0=禁用, 1=支持，含 bTWT 标志） | cmm_profile.c:2604 |
| `TWTInfoFrame` | TWT Information Frame 发送控制（按 band） | cmm_profile.c:2682 |

### 18.6 核心函数

| 函数 | 逻辑 |
|------|------|
| `twt_ctrl_init(ad)` | 初始化 TWT_CTRL_T，分配自旋锁，初始化 SCH_LINK_NUM 条链表 |
| `twt_ctrl_acquire_twt_node(wdev, node, type)` | 分配 twt_link_node，设置 type 和 state=SW_OCCUPIED |
| `twt_ctrl_acquire_twt_agrt(wdev, node, mgmt)` | 调用 `mt_asic_twt_agrt_alloc()` 分配硬件 TWT 资源 |
| `twt_ctrl_release_twt_agrt_by_node(wdev, node)` | 调用 `mt_asic_twt_agrt_free()` 释放硬件资源 |
| `mt_asic_twt_agrt_update(wdev, para)` | 通过 MCU 命令更新 TWT 协议 |
| `mt_asic_twt_mgmt_frame_offload(wdev, ...)` | TWT 管理帧 offload 到固件 |

### 18.7 hw_ctrl 交互

- `HWCMD_ID_TWT_AGRT_UPDATE = 61` — 异步更新 TWT 协议
- `HWCMD_ID_TWT_AGRT_MGMT = 62` — TWT 协议管理（alloc/free）
- MCU 命令：`EXT_CMD_ID_TWT_AGRT_UPDATE = 0x94`
- MCU 事件：`EXT_EVENT_ID_TWT_RESUME_INFO = 0xC3`
- rTWT（Restricted TWT）：`DOT11_EHT_BE` 条件下自动启用 bTWT

### 18.8 对 AP 模式的影响

- bTWT 支持一组 STA 同步唤醒，适用于 IoT 场景
- TWT 协议过多可能占用硬件资源（TWT_HW_BTWT_MAX_MEMBER_CNT 限制）
- 对 AP 自身性能无负面影响，但对 STA 调度有直接影响
- MT7992 完全兼容，无排除条件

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
- **UL MU-MIMO**: 多个 STA 同时向 AP 发送 (OFDMA(Orthogonal Frequency Division Multiple Access, 正交频分多址) 协同)
- 用户分组 (Grouping): 基于信道相关性分组
- 资源单元 (RU) 分配 (OFDMA)

### 19.4 与 MT7992 硬件交互

- 波束成形矩阵计算在基带硬件执行
- 驱动通过 FW 命令配置 Sounding 参数
- CSI 矩阵从硬件读取

### 19.5 dat 参数

| 参数名 | 说明 |
|--------|------|
| `ITxBfEn` | I-TxBF（隐式波束成形）使能，per-band |
| `ETxBfEnCond` | E-TxBF（显式波束成形）使能条件，per-BSS |
| `BfSmthIntlBypass` | 波束成形平滑积分旁路 |
| `ETxBfNoncompress` | E-TxBF 非压缩模式 |
| `BfNDPARate` | NDPA 帧发送速率（73=24M, 75=6M） |

### 19.6 核心函数

| 函数 | 逻辑 |
|------|------|
| `bf_init(pAd)` | 初始化 Bfctrl.is_bf_enable=TRUE，调用 enable_ctrl/phy_cfg/type_ctrl |
| `bf_enable_ctrl(pAd, band_idx)` | 根据芯片能力设置 BF 模块使能、BF 数量、band 选择 |
| `bf_type_ctrl(pAd)` | 根据 ETxBfEnCond/ITxBfEn 设置 ebf/ibf bitmap |
| `bf_phy_cfg_ctrl(pAd, band_idx)` | 配置平滑积分旁路 |
| `mt_Trigger_Sounding_Packet(pAd, ...)` | 触发 Sounding 流程 |
| `UniCmdStaRecBfUpdate(pAd, ...)` | 通过 UniCmd 更新 STA REC BF 信息 |

### 19.7 MT7992 专门适配

TXBF 是 Feature 模块中唯一有 MT7992 芯片级特判的模块：

- `#ifdef MT7992` 条件下：`NDPA_RATE_DEFAULT=75`（OFDM 6M），`IBF_TIMEOUT=0xff`
- 非MT7992：`NDPA_RATE_DEFAULT=73`（OFDM 24M），`IBF_TIMEOUT=0x18`
- `MAX_IBF_NC=2`（全局常量，源码注释："max ibf nc is 3 for Harrier to Kite，可能后续作为chip cap实现"，当前所有芯片均为2）
- MT7992/MT7993 有 I-TxBF 能力特判（cmm_txbf_mt.c:755, 959）

### 19.8 hw_ctrl 交互

- 通过 Asic 抽象层直接调用：`AsicTxBfHwEnStatusUpdate()` / `AsicTxBfModuleEnCtrl()` / `AsicTxBfCfgBfPhy()`
- MCU 扩展命令：`EXT_CMD_ID_MU_MIMO`
- UniCmd：`UniCmdStaRecBfUpdate()` 更新 STA REC BF 状态
- MU-MIMO 依赖 TXBF：BF 关闭时 DL MU-MIMO 也应关闭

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

### 20.6 编译条件与子特性

- 编译宏：`VOW_SUPPORT`（源文件内宏控制，rules.mk 无条件编译 `ap_vow.o`）
- 子特性宏：
  - `VOW_FEATURE_ATF` — Air Time Fairness（空时公平）
  - `VOW_FEATURE_BWCTRL` — Bandwidth Control（带宽控制，ATC）
  - `VOW_FEATURE_BWCG` — Bandwidth Control Group
  - `WIFI_UNIFIED_COMMAND` — UniCmd 路径支持
- VOW 代次（VOW_GEN）：由 `vow_init_feature_by_chip()` 运行时判断，支持 VOW_GEN_1/VOW_GEN_2/TALOS

### 20.7 dat 参数（per-band / per-BSS / per-group / per-STA 四级配置）

| 参数名 | 级别 | 说明 |
|--------|------|------|
| `VOW_BW_Ctrl` | 全局 | 带宽控制使能（ATC），写入 `vow_cfg.en_bw_ctrl` |
| `VOW_Airtime_Fairness_En` | 全局 | 空时公平使能（ATF），写入 `vow_cfg.en_airtime_fairness` |
| `VOW_Airtime_Ctrl_En` | per-BSS | BSS 级空时控制，数组 `vow_bss_cfg[i].at_on` |
| `VOW_Rate_Ctrl_En` | per-BSS | BSS 级速率控制，数组 `vow_bss_cfg[i].bw_on` |
| `VOW_RX_En` | 全局 | RX 时间统计使能，`vow_rx_time_cfg.rx_time_en` |
| `VOW_Group_Min_Rate` / `Max_Rate` | per-group | 组最小/最大速率限制 |
| `VOW_Group_Min_Ratio` / `Max_Ratio` | per-group | 组最小/最大空时比率 |
| `VOW_Group_Min_Rate_Bucket_Size` | per-group | 最小速率令牌桶大小 |
| `VOW_Group_Max_Rate_Bucket_Size` | per-group | 最大速率令牌桶大小 |
| `VOW_Group_Min_Airtime_Bucket_Size` | per-group | 最小空时令牌桶大小 |
| `VOW_Group_Max_Airtime_Bucket_Size` | per-group | 最大空时令牌桶大小 |
| `VOW_Group_Backlog` | per-group | 最大积压包数限制 |
| `VOW_Group_Max_Wait_Time` | per-group | 最大排队等待时间 |
| `VOW_Group_DWRR_Quantum` | per-group | DWRR 量子值 |
| `VOW_Sta_VO/VI/BE/BK_DWRR_Quantum` | per-STA | 各 AC 的 STA DWRR 量子 |
| `VOW_WMM_Search_Rule_Band0/Band1` | per-band | WMM 搜索规则 |
| `VOW_Sta_DWRR_Max_Wait_Time` | per-STA | STA 最大 DWRR 等待时间 |
| `VOW_Group_DWRR_Max_Wait_Time` | per-group | 组最大 DWRR 等待时间 |

默认配置：ATC 禁用，ATF 使能（ap_vow.c:1209-1211）。

### 20.8 核心函数

| 函数 | 逻辑 |
|------|------|
| `vow_init(pad)` | VOW 主初始化：调用 vow_init_feature_by_chip/CR_offset/sta/group/rx/misc |
| `vow_init_feature_by_chip(pad)` | 根据芯片设置 VOW_FEATURE（ATF + BWCTRL + BWCG） |
| `vow_init_CR_offset(pad)` | 根据代次设置 CR 地址偏移 |
| `vow_init_sta(pad)` | STA DWRR 配置：quantum、max_wait_time、per-STA 设置 |
| `vow_init_group(pad)` | BSS 组配置：token、DWRR、速率限制 |
| `vow_init_rx(pad)` | RX 时间统计初始化 |
| `vow_mbss_init(pad, wdev)` | per-BSS VOW 初始化 |
| `vow_set_sta(pad, sta_id, subcmd)` | 通过 EXT_CMD_ID_DRR_CTRL 设置 STA 参数 |
| `vow_set_feature_all(pad)` | 通过 EXT_CMD_ID_VOW_FEATURE_CTRL 设置所有特性 |
| `vow_is_enabled(pad)` | 检查 ATC 或 ATF 是否使能 |

### 20.9 hw_ctrl / MCU 交互

- MCU 扩展命令：
  - `EXT_CMD_ID_DRR_CTRL = 0x36` — STA DWRR 配置（vow_set_sta）
  - `EXT_CMD_ID_BSSGROUP_CTRL = 0x37` — BSS 组配置
  - `EXT_CMD_ID_VOW_FEATURE_CTRL = 0x38` — 特性控制
- UniCmd 路径（`WIFI_UNIFIED_COMMAND`）：
  - `uni_cmd_vow_set_feature_all(pad)` — UniCmd 设置特性
  - `uni_cmd_vow_set_sta(pad, sta_id, subcmd)` — UniCmd 设置 STA
  - `uni_cmd_vow_set_sta_DWRR_max_time(pad)` — UniCmd 设置最大等待时间

### 20.10 对 AP 性能的影响

- ATC（Air Time Control）：按 BSS group 分配空时 token，防止单 BSS 独占空口
- ATF（Air Time Fairness）：per-STA DWRR 调度，防止慢速 STA 占用过多空口时间
- BWCG（Bandwidth Control）：per-group 速率限制，保证最小/最大带宽
- RED bad node 检测依赖 VOW 配置（`vow_cfg.en_bw_ctrl` / `en_airtime_fairness`），存在模块耦合
- 对 AP 性能正面影响：空口公平性、QoS 保障
- 潜在风险：ATC 配置不当可能导致某些 BSS 带宽不足；ATF 可能影响高速 STA 峰值吞吐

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

### 21.3 事件通知类型

WAPP 是驱动向用户态 daemon 发送事件的核心通道，被 MBO、RRM、MAP、WNM、T2LM 等多个模块调用：

| 事件 | 函数 | 说明 |
|------|------|------|
| CAC 停止 | `wapp_send_cac_period_event()` | Channel Availability Check 周期事件 |
| CSA 信道切换 | `wapp_send_csa_event()` | Channel Switch Announcement 事件 |
| STA 加入 | `wapp_send_cli_join_event()` | 客户端关联事件（含 RSSI/能力） |
| STA 离开 | `wapp_send_cli_leave_event()` | 客户端断开事件 |
| Beacon Report | `wapp_send_bcn_report()` / `_complete()` | RRM Beacon Report 上报 |
| AP 指标查询 | `wapp_send_ap_metric_query_rsp()` | 信道利用率/BSS 负载查询 |
| 客户端查询 | `wapp_send_cli_query_rsp()` | 客户端信息查询（RSSI/速率/模式） |
| WDEV 信息 | `wapp_send_wdev_info_report()` | wdev 能力信息上报 |
| T2LM Response | `wapp_report_t2lm_response_status()` | T2LM 协商结果上报 |

### 21.4 信道利用率计算

`get_channel_utilization()` 读取空时统计：
- `Get_OBSS_AirTime()` — OBSS 占用时间
- `Get_My_Tx_AirTime()` — 本 BSS TX 时间
- `Get_My_Rx_AirTime()` — 本 BSS RX 时间

MAP 场景下 WAPP 是核心通信通道，MAP 使能后自动激活 WAPP。

---

## 22. WHC 全屋覆盖事件通知

**文件**: `whc/event_notifier.c` (~200行)

### 22.1 概述

Whole Home Coverage 事件通知器，负责:
- 向用户空间守护进程发送拓扑变化事件
- 传递 STA 关联/断开事件
- 触发 EasyMesh 拓扑更新

### 22.2 事件类型与检测配置

WHC 通过 `RtmpOSWrielessEventSend()` 发送 wext 自定义事件，支持以下事件类型：

| 事件 ID | 处理函数 | 说明 |
|---------|---------|------|
| `WHC_DRVEVNT_STA_PROBE_REQ` | `WHCStaProbeReq()` | STA Probe Request 事件，上报 RSSI/能力/自定义 IE |
| `WHC_DRVEVNT_AP_PROBE_RSP` | `WHCApProbeRsp()` | AP Probe Response 事件 |
| `WHC_DRVEVNT_STA_JOIN` | `WHCStaJoin()` | STA 关联事件，上报 MAC/AID/能力 |
| `WHC_DRVEVNT_STA_LEAVE` | `WHCStaLeave()` | STA 离开事件 |
| `WHC_DRVEVNT_EXT_UPLINK_STAT` | `WHCExtUpLinkStatus()` | 扩展上行链路状态事件 |
| `WHC_DRVEVNT_STA_TIMEOUT` | `WHCStaTimeout()` | STA 超时事件 |
| `WHC_DRVEVNT_STA_AUTH_REJECT` | `WHCStaAuthReject()` | STA 认证拒绝事件 |
| `WHC_DRVEVNT_STA_RSSI_TOO_LOW` | `WHCStaRssiTooLow()` | STA RSSI 过低告警 |
| `WHC_DRVEVNT_STA_ACTIVITY_STATE` | `WHCStaActivityState()` | STA TX/RX 活动统计 |

IOCTL 可配置参数：信道负载检测周期、STA RSSI 检测阈值、STA TX/RX 包检测周期和阈值（`EventNotifierCfg` 结构）。通过 `WHCMlmePeriodicExec()` 周期性检查。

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

### 23.4 WPS 核心数据结构

`WSC_CTRL`（嵌入 per-wdev WpsControl）：
- `WscState` — WPS 状态机状态
- `WscMode` — WPS 模式（PBC/PIN）
- `WscPinCode` — PIN 码
- `WscConfig` — WPS 配置信息（SSID、加密等）
- 定时器：`Wsc2MinsTimer` / `WscEapMsgRetryTimer` 等

WPS 帧通过 EAPOL 交换，`WSC_FRAME` 结构承载 TLV 数据。`wsc_tlv.c` 定义了所有 WSC TLV 类型的构造和解析。

### 23.5 异步操作与 CMDTHREAD

WPS 完成后不直接阻塞操作，通过 `RTEnqueueInternalCmd` 异步执行：
- `CMDTHREAD_AP_RESTART` — WPS 完成后重启 AP 应用新配置
- `CMDTHREAD_APCLI_IF_DOWN` — ApCli 场景关闭接口
- `CMDTHREAD_MLME_RESET_STATE_MACHINE` — 重置 MLME 状态机
- `CMDTHREAD_APCLI_PBC_AP_FOUND` — PBC AP 发现通知
- `CMDTHREAD_WSC_APCLI_LINK_DOWN` — ApCli 链路断开

WPS 2.0（`WSC_V2_SUPPORT`）增加安全性增强，`CON_WPS` 支持多频段并发 WPS。

---

## 24. 与 HNAT/WHNAT/WED 硬件加速的交互

### 24.1 交互点

| 模块 | 交互方式 | 说明 |
|------|----------|------|
| Band Steering | 无直接交互 | 在 Probe/Auth 层拦截，不影响数据面 |
| IGMP Snoop | 组播表与 HNAT(Hardware NAT, 硬件网络地址转换) 共享 | 组播成员变化需同步到 HNAT 硬件表 |
| MWDS | 4-addr 帧与 WED(Wireless Ethernet Dispatch, 无线以太网调度) 协同 | WDS 帧需要特殊 WED 处理路径 |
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

## 附录 C: 跨模块发现与设计要点

> 以下观察来自对驱动源码和精读文档的交叉验证，记录了模块间的隐性依赖和设计意图。

1. **所有 rules.mk 均无条件编译**：编译控制完全由源文件内 `#ifdef` 宏实现，rules.mk 仅列出 .o 文件列表。所有特性默认参与编译，由 Kconfig/Makefile 层面的宏定义决定是否生效。

2. **仅 TXBF 有 MT7992 芯片级特判**：除 TXBF 外，所有 Feature 模块均无 MT7992 排除条件。TXBF 的 NDPA 速率（6M vs 24M）、I-TxBF 超时（0xff vs 0x18）、最大空间流数（NC=2）均为 MT7992 专用。

3. **RED 和 VOW 存在耦合**：RED 的 bad node 检测直接读取 `pAd->vow_cfg.en_bw_ctrl` 和 `en_airtime_fairness`（red_ctrl.c），RED 的行为受 VOW 配置影响。

4. **Band Steering 和 FT 不直接与 hw_ctrl/MCU 交互**：Band Steering 通过用户态 daemon 通信，FT 通过 MLME/IAPP 处理，两者都是纯协议层特性。

5. **MAP 使能会改变多个子系统行为**：关闭 RCSA、禁用 ApCli（turnkey 模式）、修改 UniCmd 逻辑、降低调试日志级别，影响范围远超其他特性。

6. **MBO 和 OCE 共享同一文件**：`mbo.c` 在 `MBO_SUPPORT || OCE_SUPPORT` 条件下编译，使用相同 OUI `{0x50, 0x6f, 0x9a, 0x16}`。HS R2 实际包含三个独立协议：GAS（`CONFIG_DOT11U_INTERWORKING`）、Hotspot 2.0（`CONFIG_HOTSPOT`）、WNM（`CONFIG_DOT11V_WNM`）。

7. **WAPP 是事件通知枢纽**：被 MBO、RRM、MAP、WNM、T2LM 等多个模块调用，是驱动向用户态 daemon 发送事件的核心通道。MAP 场景下 WAPP 是必需的。

8. **T2LM 是代码量最大的 WiFi 7 特性模块**（4007 行），实现了完整的 AP/STA 侧 TID-to-Link Mapping，包括 AT2LM 合约管理、TSF 过期处理。

9. **PS 模块的 APPS_MODE2 简化 AP 侧处理**：当芯片支持高级省电模式 2 时，PS-Poll 处理由固件完成，驱动仅更新 entry 状态。

10. **WNM Proxy ARP 是数据路径优化**：拦截 ARP/ND 报文代为响应，显著减少无线空口广播流量。同时支持 ICMPv4 Deny 过滤。

11. **WPS 通过 RTEnqueueInternalCmd 异步操作**：WPS 完成后通过 `CMDTHREAD_AP_RESTART` 异步重启 AP，避免在状态机中直接执行阻塞操作。

12. **IGMP Snooping 使用预分配成员池**：`FREE_MEMBER_POOL_SIZE` 大小的成员池避免频繁内存分配，使用引用计数管理全局单例表。

13. **MBSS 11v BSSID 生成逻辑复杂**：`mbss_11v_set_if_addr_gen3()` 基于 max_bssid_indicator 的 LSB 位掩码计算非 TX BSSID，支持多 band MAC 地址邻接检查，处理多传输组场景。

14. **FTM 创建 fake mac entry**：测量时为 peer 创建包含完整 HT/VHT 能力的 mac entry，占用 mac table 资源。

15. **Band Steering 心跳监控**：daemon 20 次心跳未变化后自动恢复，防止 daemon 异常导致频段引导永久卡死。

16. **目录拼写**：Legacy 协议层目录名为 `leagcy`（应为 legacy），全仓一致使用此拼写。

---

> **文档生成信息**: 基于对 42 个 .c 源文件的逐行阅读，总计超过 80,000 行源码。
> **关键发现**: COSR 模块为空存根 (15行)；dyn_steering_ld.c 为存根 (21行)；各模块主要通过 WEXT ioctl + RtmpOSWrielessEventSend 与用户空间守护进程通信；VoW 模块直接操作 MT7992 UMAC 寄存器；Hotspot QoS Map 通过 CR4 协处理器卸载。

## 附录 D: TL-7DR7230 v2 WiFi 驱动编译参数速查

> 来源：`configs/tl-7dr7230-v2.config`，逐参数分析对稳定性/性能的影响。

**已启用的核心参数（35 个）**：`FIRST_IF_MT7992` + `IPAILNA`（芯片/PA类型）、`MODE_AP` + `DBDC_MODE`（AP双频双并发）、`DOT11_BE/AX/VHT_AC/N_SUPPORT` + `HE_AX/EHT_BE`（全协议栈）、`UNIFIED_COMMAND`（MCU命令V2）、`WPA3/OWE_SUPPORT`（加密）、`FAST_NAT/WHNAT`(WiFi Hardware NAT, WiFi硬件NAT)（WiFi NAT加速，依赖加载顺序HNAT→WARP(WiFi Accelerated Radio Proxy)→WiFi）、`VOW/RED_SUPPORT`（QoS，两模块耦合须同步开关）、`TXBF/MUMIMO`（波束成形+多用户MIMO）、`MBSS/WDS/APCLI/MAC_REPEATER`（多BSS/桥接/中继）、`WSC/WSC_V2`（WPS）、`PMF_SUPPORT`（管理帧保护）、`DFS_SUPPORT`（5G雷达检测）、`OCE_SUPPORT`（连接优化）、`LINUX_NET_TXQ`（TX队列深度1000）、`GREENAP/PCIE_ASPM_DYM_CTRL`（省电）、`IGMP_SNOOP/UAPSD/MCAST_RATE_SPECIFIC`（组播/省电）、`BAND_STEERING`（频段引导）、`HDR_TRANS_TX/RX`（硬件header转换）。

**风险极高参数**：
- `RX_PROCESS_WORKQUEUE`：56处条件编译改PCI DMA路径，高概率导致QDMA Tx Hang（V9.1固件实测12次），**必须关闭**
- `CFG80211_SUPPORT`：切换整个控制面到cfg80211栈，与mtwifi-cfg+LuCI不兼容，**必须关闭**

**本设备必须关闭的参数**（26个）：`6G_SUPPORT`（硬件不支持）、`MODE_STA/BOTH`（AP定位）、`ZERO_PKT_LOSS`（固定AP不需要）、`ENTERPRISE_AP`（家用不需要802.1X）、`MAP_SUPPORT`（家用不需要mesh）、`FTM_SUPPORT/EVENT_NOTIFIER/AIR_MONITOR/CSI_SUPPORT`（调试/非必需）、`FPGA_MODE/MEMORY_SLIM/WARP_V2`（不适用于实机）、`COEX_SUPPORT`（无BT）、`PRE_CAL_TRX/RLM_CAL_CACHE/RF_LOCKDOWN`（产测/调试用）、`SNIFFER_SUPPORT`（抓包，调试用）。

**双固件策略**：纯净版 `tl-7dr7230-v2.config` 与诊断版 `tl-7dr7230-v2-diag.config` 唯一差异是诊断版额外开启 13 个调试宏（`DEBUGGER/LINK_TEST/ATE_SUPPORT` 等）+ 内核追踪。

## 附录 E: WiFi 驱动调试/测试编译宏速查

> 来源：`package/mtk/drivers/mt_wifi7/Makefile` PKG_KCONFIG + config.mk WFLAGS 映射，13 个宏逐项分析。

| 宏 | 功能 | 固件命令 | 风险 | 建议 |
|----|------|---------|------|------|
| TCP_RACK_SUPPORT | TX路径注入TCP ACK缩减，per-packet hash查找 | 无 | **高**（v9.2-debug导致kernel panic） | 生产关闭 |
| TPC_SUPPORT | 802.11h发射功率控制，响应STA TPC Request | EXT_CMD_ID_TX_POWER_FEATURE_CTRL→N9 | 低 | 保留 |
| ICAP_SUPPORT | 从WiFi基带采集原始IQ样本，配产测工具 | EXT_CMD_RF_TEST→N9 | 低 | 调试开启 |
| SPECTRUM_SUPPORT | 802.11h频谱管理，测量请求/报告+TPC+CSA | 无（纯协议） | 低 | 保留 |
| CAL_BIN_FILE_SUPPORT | 从文件加载WiFi校准数据替代eFuse | 无 | 中（DTS eeprom更可靠） | 关闭 |
| FDB_SUPPORT | 固件调试器，运行时可读/写固件内存/寄存器 | 多种调试命令 | **极高**（安全风险） | 生产关闭 |
| TXRX_STAT_SUPPORT | 详细的per-STA收发统计导出 | MCU统计查询 | 中（内存开销） | 调试开启 |
| ANTENNA_CONTROL_SUPPORT | 天线分集/选择控制，支持WIFI_ANTENNA_SWAP ioctl | 天线切换命令 | 低 | 按需 |
| NF_SUPPORT | 噪声基底采集和校准 | 频谱测量命令 | 低 | 调试开启 |
| RA_PHY_RATE_SUPPORT | 基于PHY信息的速率自适应增强 | PHY统计命令 | 低 | 保留 |
| AMPDU_CONF_SUPPORT | per-STA A-MPDU参数配置（聚合帧数/长度/density） | A-MPDU配置命令 | 低 | 保留 |
| AIR_MONITOR | 空口监控模式（channel monitor），占用信道时间 | 空口监控命令 | 中（空口占用） | 关闭 |
| ATE_SUPPORT | 工厂自动化测试（ATE/QA产测），含RF测试/校准 | 大量产测命令 | 低（仅QA用） | 生产关闭 |

## 附录 F: 补充：函数级精读

> 以下对 5 个 Feature 子模块的核心函数做深度分析，覆盖负载均衡决策、密钥派生、信道优选、调度协商、配对状态机。信息来自源码逐行阅读和归档精读文档交叉验证。

### F.1 `BndStrg_CheckConnectionReq` — Band Steering 负载均衡决策

**文件路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/band_steering/ap_band_steering.c`
**行号**: 787–966
**函数签名**: `BOOLEAN BndStrg_CheckConnectionReq(PRTMP_ADAPTER pAd, struct wifi_dev *wdev, PUCHAR pSrcAddr, MLME_QUEUE_ELEM *Elem, PEER_PROBE_REQ_PARAM *ProbeReqParam)`

**输入参数**:
- `pAd` (PRTMP_ADAPTER): 适配器上下文，含 `ApCfg.BndStrgTable`、`ApCfg.BndStrgBssIdx[]`
- `wdev` (struct wifi_dev *): 当前 BSS 设备，含 `func_idx`、`PhyMode`、`channel`
- `pSrcAddr` (PUCHAR[6]): 发起连接请求的 STA MAC 地址
- `Elem` (MLME_QUEUE_ELEM *): MLME 事件元素，含 `MsgType`（`APMT2_PEER_PROBE_REQ` / `APMT2_PEER_AUTH_REQ`）、`rssi_info`
- `ProbeReqParam` (PEER_PROBE_REQ_PARAM *): Probe Request 参数（含 `IsHtSupport`、`IsVhtSupport`、`RxMCSBitmask`）

**输出**: `TRUE` = 允许连接继续，`FALSE` = 拒绝连接（频段引导拦截）

**核心逻辑（6 步）**:
1. **前置条件检查**（行 802-812）：`wdev != NULL`、`func_idx` 在有效范围、`BndStrgBssIdx[func_idx] == 1`（该 BSS 参与频段引导）、`table->bEnabled == TRUE`。任一不满足直接返回 TRUE（放行）
2. **白名单检查**（行 815-826）：若 `table->WhiteList.size > 0`，调用 `FindBsListEntry(&table->WhiteList, pSrcAddr)`。命中 → 返回 TRUE（白名单 STA 无条件放行，如已关联过的双频 STA）
3. **RSSI 提取**（行 828-839）：从 `Elem->rssi_info.raw_rssi[0~3]` 通过 `ConvertToRssi()` 转换为 dBm 值。取 `min(pAd->Antenna.field.RxPath, 4)` 个天线
4. **CLI_EVENT 消息构建**（行 842-866）：填充 `msg.Action = CLI_EVENT`，根据 `wdev->PhyMode` 判断 `Band = BAND_24G / BAND_5G`。ProbeReq 时额外填充 `bAllowStaConnectInHt`、`bVHTCapable`、`Nss`（从 `RxMCSBitmask` 计算）、`Rssi[]`
5. **WPS 白名单处理**（行 868-900+）：检测 `bWscTrigger` + `bWpsCapable` → 自动加入 `WpsWhiteList`，返回 TRUE（WPS 期间不拦截）
6. **黑名单/状态决策**（行 900-966）：黑名单命中 → 返回 FALSE。`POST_CONNECTION_STEERING` 模式 → 直接放行。查找 `BndStrg_TableLookup(table, pSrcAddr)`：找到且状态 `BNDSTRG_STA_ASSOC` + `AuthReq` → 返回 FALSE；未找到 → 拒绝并等待 daemon 通过 `CLI_ADD` 添加白名单后再放行

**关键数据结构**: `BND_STRG_CLI_TABLE`（WhiteList、BlackList、WpsWhiteList、BndStrgTable[]），`BND_STRG_CLI_ENTRY`（addr、BndStrg_Sta_Cond）

**涉及寄存器**: 无。Band Steering 是纯软件决策，通过 `BndStrgSendMsg()` 向用户态 daemon 通信

> 来源: 精读-WiFi-feature子系统-上.md 第 5.4 节；ap_band_steering.c:787-966 源码

---

### F.2 `FT_DerivePTK` — FT（802.11r）PTK 密钥派生

**文件路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/ft/ft.c`
**行号**: 3146–3350（约 204 行）
**函数签名**: `VOID FT_DerivePTK(IN PUINT8 pmkr1, IN PUINT8 pmkr1_name, IN PUINT8 a_nonce, IN PUINT8 s_nonce, IN PUINT8 bssid, IN PUINT8 sta_mac, IN UINT key_len, OUT PUINT8 ptk, OUT PUINT8 ptk_name)`

**输入参数**:
- `pmkr1` (PUINT8[32]): PMK-R1 密钥（256-bit），由 `FT_DerivePMKR1()` 从 PMK-R0 派生
- `pmkr1_name` (PUINT8[16]): PMK-R1 名称（128-bit），用于 PTK-Name 派生
- `a_nonce` (PUINT8[32]): AP Nonce（认证方随机数）
- `s_nonce` (PUINT8[32]): STA Nonce（请求方随机数）
- `bssid` (PUINT8[6]): 目标 AP 的 BSSID
- `sta_mac` (PUINT8[6]): STA 的 MAC 地址
- `key_len` (UINT): 期望的 PTK 长度（通常 `LEN_PTK_KCK_KEK_TK = 48` 或 `LEN_PTK = 64`）

**输出**:
- `ptk` (OUT PUINT8[key_len]): 派生的 PTK，前 128 位为 KCK（Key Confirmation Key），后 128 位为 KEK（Key Encryption Key），剩余为 TK（Temporal Key）
- `ptk_name` (OUT PUINT8[16]): PTK 名称（128-bit），用于快速重关联时标识 PTK

**核心逻辑（5 步）**:
1. **PTK 派生上下文构建**（行 3164-3184）：拼接 `SNonce(32B) || ANonce(32B) || BSSID(6B) || STA-ADDR(6B)` 形成 76 字节 context
2. **KDF-256 密钥派生**（行 3186-3195）：非 cfg80211 模式下调用 `KDF_256(pmkr1, LEN_PMK, "FT-PTK", 6, context, c_len, temp_result, key_len)` — 使用 HMAC-SHA256 的 KDF，标签固定为 "FT-PTK"
3. **PTK 输出**（行 3196）：`NdisMoveMemory(ptk, temp_result, key_len)` — 前 16 字节为 KCK，后续为 KEK 和 TK
4. **PTK-Name 派生**（行 3200-3230）：构建 context = `PMK-R1-Name(16B) || SNonce(32B) || ANonce(32B) || BSSID(6B) || STA-ADDR(6B)`。调用 `KDF_256(pmkr1_name, LEN_PMK_NAME, "FT-PTKN", 7, ...)` → 输出 16 字节 PTK-Name
5. **TK 部分提取**（行 3230-3350）：根据 `key_len` 从 `temp_result` 中提取不同长度的 TK（`LEN_TK = 16` 用于 CCMP-128，`LEN_TK_256 = 32` 用于 GCMP-256）

**关键数据结构**: 无专用结构体，全部使用原始 `UCHAR[]` 缓冲区。密钥长度由 `LEN_PMK(32)`、`LEN_NONCE(32)`、`LEN_PMK_NAME(16)` 等宏定义

**涉及寄存器**: 无。FT 密钥派生是纯软件密码运算，cfg80211 模式下改用 Linux crypto API

> 来源: 精读-WiFi-feature子系统-上.md 第 6.4 节；ft.c:3146-3350 源码

---

### F.3 `MboUpdateNRElement` — MBO 邻居报告元素更新（信道优选）

**文件路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/mbo/mbo.c`
**行号**: 550–720（约 170 行）
**函数签名**: `static VOID MboUpdateNRElement(PRTMP_ADAPTER pAd, struct wifi_dev *pWdev, struct bss_entry *pBssEntry, wapp_nr_info *pNeighborEntry, UINT *pMyOwnBssNum)`

**输入参数**:
- `pAd` (PRTMP_ADAPTER): 适配器上下文
- `pWdev` (struct wifi_dev *): 当前 BSS 设备
- `pBssEntry` (struct bss_entry *): BSS 扫描结果条目，含 `bssid`、`channel`、`rssi`、`ht_cap`、`vht_cap`、`he_cap`、`rsn_ie` 等
- `pNeighborEntry` (wapp_nr_info *): 输出的邻居报告条目
- `pMyOwnBssNum` (UINT *): 输入/输出 — 已发现的自身 BSS 数量计数器

**输出**: 无返回值。修改 `pNeighborEntry` 和 `*pMyOwnBssNum`

**核心逻辑（5 步）**:
1. **自身 BSS 排除**（行 560-580）：如果 `pBssEntry->bssid == pWdev->bssid`（同 BSSID），递增 `*pMyOwnBssNum` 并返回
2. **BSSID Info 位图填充**（行 580-640）：逐位设置 32-bit `pNeighborEntry->BssidInfo`：`APReachAble`（bit 0, RSSI 达标）、`Security`（bit 1）、`KeyScope`（bit 2）、`SpectrumMng`（bit 4）、`Qos`（bit 5）、`HT`/`VHT`/`HE`（bit 11/12/22）
3. **PhyType 判断**（行 640-660）：`2.4GHz → 7`、`5GHz → 9`、`6GHz → 10`
4. **Candidate Preference 计算**（行 660-700）：默认 `CandidatePref = 0x00`（由 daemon 覆盖）。MBO 模式下从 `daemon_nr_list` 查找 daemon 下发的偏好值，写入 `CandidatePrefSubID = 0x03`
5. **FT Mobility Domain 填充**（行 700-720）：若 `DOT11R_FT_SUPPORT` 且 `wdev->FtCfg.FtCapFlag.Dot11rFtEnable`，从 `pBssEntry->md_ie` 提取 MDID

**与信道优选的关系**: `MboUpdateNRElement` 构建的邻居报告最终通过 `MboIndicateNeighborReportToDaemon()`（行 759）上报给 daemon。MBO daemon 根据信道负载、RSSI、候选偏好等因素做出 BTM 引导决策。`nr_list_get_target_bss()`（mbo.c:38）从列表中选择 `CandidatePref` 最高的 BSS 作为引导目标信道

**关键数据结构**: `wapp_nr_info`（Bssid、BssidInfo、RegulatoryClass、ChNum、PhyType、CandidatePref），`MBO_CTRL`（daemon_nr_list）

**涉及寄存器**: 无。MBO 是纯协议层，通过 wext 事件与 daemon 通信

> 来源: 精读-WiFi-feature子系统-下.md 第 2.4 节；mbo.c:550-720 源码

---

### F.4 `twt_ctrl_acquire_twt_agrt` — TWT 调度协商（协议分配）

**文件路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/twt/twt_core.c`
**行号**: 91–126
**函数签名**: `INT twt_ctrl_acquire_twt_agrt(struct wifi_dev *wdev, struct twt_link_node *node, struct TWT_AGRT_MGMT_T *mgmt)`

**输入参数**:
- `wdev` (struct wifi_dev *): 当前 BSS 设备，含 `bss_info_argument`（BSS 启动状态标志）
- `node` (struct twt_link_node *): TWT 链路节点，含 `type`（ITWT/BTWT）、`state`（TWT_STATE_SW_OCCUPIED）、`agrt_para`（协议参数：peer_id、wake_intvl_exponent、wake_intvl_mantissa、nominal_min_wake_duration、implicit、twt_channel）
- `mgmt` (struct TWT_AGRT_MGMT_T *): 输入/输出 — 输入含 `wcid` 和 `flow_id`，输出含 `sts`（0=成功）、`res_id`（硬件资源 ID）

**输出**: 返回 `NDIS_STATUS_SUCCESS` 或错误码。修改 `mgmt->sts`、`mgmt->res_id`

**核心逻辑（4 步）**:
1. **前置校验**（行 92-98）：检查 `wdev != NULL`、`node != NULL`、`mgmt != NULL`。`wdev->bss_info_argument` 必须有效（BSS 已启动）
2. **状态检查**（行 99-104）：验证 `node->state == TWT_STATE_SW_OCCUPIED`（节点已分配但尚未获得硬件资源）。`mgmt->wcid` 必须有效
3. **硬件协议分配**（行 105-120）：调用 `mt_asic_twt_agrt_alloc(wdev, &node->agrt_para, mgmt)` → 通过 MCU 命令 `EXT_CMD_ID_TWT_AGRT_UPDATE = 0x94`（操作码 `TWT_AGRT_ALLOC`）向 N9 固件请求分配 TWT 硬件资源。固件返回 `mgmt->sts` 和 `mgmt->res_id`
4. **失败回滚**（行 121-126）：若 `mgmt->sts != 0`（固件拒绝，如资源不足），调用 `twt_ctrl_release_twt_node(node)` 释放软件节点，返回错误码。TWT 硬件资源受 `TWT_HW_BTWT_MAX_MEMBER_CNT` 限制

**关键数据结构**: `struct TWT_AGRT_PARA_T`（peer_id、wake_intvl_exponent、wake_intvl_mantissa、nominal_min_wake_duration、implicit、twt_channel），`struct TWT_AGRT_MGMT_T`（wcid、flow_id、sts、res_id），`struct twt_link_node`（type、state、agrt_para）

**涉及 MCU 命令**: `EXT_CMD_ID_TWT_AGRT_UPDATE = 0x94`（TWT 协议 UPDATE 命令），操作码 `TWT_AGRT_ALLOC`。固件在 N9 CPU 中管理 TWT 调度表

> 来源: 精读-WiFi-feature子系统-上.md 第 1.4 节；twt_core.c:91-126 源码

---

### F.5 `WscEapRegistrarAction` — WPS Registrar 配对状态机

**文件路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/wps/wsc.c`
**行号**: 2527–3120（约 593 行）
**函数签名**: `VOID WscEapRegistrarAction(IN PRTMP_ADAPTER pAdapter, IN MLME_QUEUE_ELEM *Elem, IN UCHAR MsgType, IN MAC_TABLE_ENTRY *pEntry, IN PWSC_CTRL pWscControl)`

**输入参数**:
- `pAdapter` (PRTMP_ADAPTER): 适配器上下文
- `Elem` (MLME_QUEUE_ELEM *): MLME 事件元素，含 `Msg`（EAPOL 帧数据）、`MsgLen`、`MsgType`（`WSC_EAPOL_UPNP_MSG` / `WSC_EAPOL_EAP_MSG`）
- `MsgType` (UCHAR): WPS 消息类型 — `WSC_MSG_M1` ~ `WSC_MSG_M8`、`WSC_MSG_WSC_DONE`、`WSC_MSG_WSC_NACK`
- `pEntry` (MAC_TABLE_ENTRY *): 当前 STA 的 MAC 表条目
- `pWscControl` (PWSC_CTRL): per-wdev WPS 控制器，含 `WscState`（状态机状态）、`WscMode`（PBC/PIN）、`RegData`（Registrar 数据）、`WscUPnPNodeInfo`（UPnP 节点信息）

**输出**: 无返回值。修改 `pWscControl->WscState`、`pWscControl->WscStatus`、`pWscControl->RegData`

**核心逻辑 — Registrar 状态机（AP 侧作为 Registrar 为 Enrollee 配置 WiFi）：**

1. **M1 消息处理**（行 2597-2650）：`WSC_STATE_WAIT_M1` 状态接收 M1（Enrollee → Registrar）→ 调用 `ProcessMessageM1()` 解析 Enrollee 的 `UUID-E`、`MAC`、`Device Password ID`。设置 `WscStatus = STATUS_WSC_EAP_M1_RECEIVED`，进入 `WSC_STATE_WAIT_M3`
2. **M2 消息发送**（行 2651-2750）：`WSC_STATE_WAIT_M3` 状态 — 调用 `ProcessMessageM2()` 构建 M2（Registrar → Enrollee），包含 `UUID-R`、`Registrar Nonce`、`Public Key`、`Authentication Type`。通过 `WscSendMessage()` 发送 EAPOL 帧
3. **M3 消息处理**（行 2751-2850）：接收 M3（Enrollee → Registrar）→ 调用 `ProcessMessageM3()` 验证 `Enrollee Nonce`、`Authenticator`、加密设置的 HMAC。失败则发送 `WSC_NACK`（`ConfigError=18`：`DECRYPTION_CRC_FAILURE`）
4. **M4 消息发送**（行 2851-2920）：`ProcessMessageM4()` 构建 M4，包含 `R-SNonce1`、Encrypted Settings 的 HMAC。发送后进入 `WSC_STATE_WAIT_M5`
5. **M5 → M6 → M7 交换**（行 2920-3000）：
   - M5（Enrollee → Registrar）：解密 Settings → `Authenticator` 验证 → 提取 `SSID`、`AuthType`、`EncrypType`、`NetworkKey`
   - M6（Registrar → Enrollee）：加密 Settings 含 `R-SNonce1`、`Encrypted Settings HMAC`
   - M7（Enrollee → Registrar）：最终确认 `WSC_DONE`
6. **PBC 模式 PIN 生成**（行 2960-2970）：PBC 模式下 PIN 固定为 `00000000`（Device Password ID=0x0004）；PIN 模式使用用户输入的 8 位 PIN
7. **完成后异步重启**（行 3000-3120）：WPS 配对成功 → 调用 `RTEnqueueInternalCmd(pAd, CMDTHREAD_AP_RESTART, ...)` 异步重启 AP 应用新配置（SSID、加密、密钥）

**关键数据结构**: `WSC_CTRL`（WscState、WscMode、WscPinCode、RegData、WscV2Info、WscUPnPNodeInfo），`WSC_REG_DATA`（UUID-E/R、MAC、PublicKey、AuthType、EncrypType、SSID、NetworkKey）

**涉及寄存器**: 无。WPS 帧通过 `MiniportMMRequest()` 作为 EAPOL 数据帧发送，WPS 完成后通过 `RTEnqueueInternalCmd(CMDTHREAD_AP_RESTART)` 异步操作

> 来源: 精读-WiFi-feature子系统-下.md 第 11.4 节；wsc.c:2527-3120 源码

---

> **文档生成信息**: 基于对 42 个 .c 源文件的逐行阅读，总计超过 80,000 行源码。补充内容基于归档精读文档交叉验证。
> **文档版本**: v1.1  
> **生成日期**: 2026-07-02

---



## 交叉引用

| 文档 | 关联内容 |
|------|---------|
| 0523-sr_cmd-SpatialReuse深度 | SR（空间复用）特性函数级精读（sr_cmd.c 所有接口） |
| 0501-MT7992芯片驱动深度 | chipCap 特性控制位、EEPROM SKU 与特性的关系 |
| 0508-HwCtrl硬件控制深度 | 特性模块调用的 hw_ctrl 层接口（feature → cmm_asic / cmm_chip） |
| 0511-AP模块深度 | AP 模式下特性的启用条件（MbssInit、特性回调） |

## 修改记录

> （本文档创建以来暂无修改）
