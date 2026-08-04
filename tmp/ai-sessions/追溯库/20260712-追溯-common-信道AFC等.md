# common 模块追溯分析报告

> 分析日期: 2026-07-12  
> 文件路径: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/`  
> 分析文件: rt_channel.c, spectrum.c, op_class.c, action.c, afc.c, ba_action.c, mld_link_mgr.c, bgnd_scan.c, capi.c, wifi_sys_info.c

---

## 总览

本报告覆盖 MediaTek MT7996/MT7981/MT7988 WiFi 驱动 common 层的 10 个核心 C 文件，按模块功能分为五大领域：

1. **信道/频谱/监管 (rt_channel.c, spectrum.c, op_class.c)** — 信道频率映射、国家监管区域、操作分类表
2. **动作帧处理 (action.c)** — 802.11 动作帧状态机、ADDBA/DELBA/TPC/CSA
3. **6G AFC (afc.c)** — 自动频率协调（功率限制表、信令、状态机）
4. **Block ACK / MLO (ba_action.c, mld_link_mgr.c)** — BA 会话管理、多链路操作
5. **扫描/API/系统信息 (bgnd_scan.c, capi.c, wifi_sys_info.c)** — 后台扫描、客户端配置API、WiFi 系统信息管理

---

## 1. rt_channel.c (4309 行)

### 1.1 文件概述

频率-信道映射表 + 世界各国信道法规描述 + 信道列表构建。这是整个驱动的「监管地基」。

### 1.2 全局数据表

| 数据表 | 类型 | 说明 |
|--------|------|------|
| `CH_HZ_ID_MAP[]` | CH_FREQ_MAP[] | 信道→频率(KHz)映射表，2G/5G/日本全部信道共约93项 |
| `CH_HZ_ID_MAP_NUM` | INT | 映射表长度 |
| `Country_RegionX_ChDesc_2GHZ[]` | CH_DESC[] | 2.4G 国家区域描述（Region 0~7, 31~33），定义信道范围+属性 |
| `Country_Region_ChDesc_2GHZ[]` | COUNTRY_REGION_CH_DESC[] | 2.4G 区域汇总表，连接 REGION_X 编号到具体 ChDesc |
| `Country_RegionX_ChDesc_5GHZ[]` | CH_DESC[] | 5G 国家区域描述（Region 0~27），带 DFS 标志 |
| `Country_Region_ChDesc_5GHZ[]` | COUNTRY_REGION_CH_DESC[] | 5G 区域汇总表 |
| `Country_RegionX_ChDesc_6GHZ[]` | CH_DESC[] | 6G 区域描述（Region 0~7） |
| `Country_Region_ChDesc_6GHZ[]` | COUNTRY_REGION_CH_DESC[] | 6G 区域汇总表 |
| `Channel_GRP[]` | CH_GROUP_DESC[] | 5G 信道分组（36/52/100/149起始） |
| `Country_XX_ChDesp[]` | CH_DESP[] | **约150个国家**的详细信道描述（首信道、信道数、最大发射功率、地理、DFS要求） |
| `ChRegion[]` | CH_REGION[] | 约140个条目，两字母国家码→区域映射表 |
| `allCountry[]` | COUNTRY_CODE_TO_COUNTRY_REGION[] | 完整国家编号/ISO码/5G区域/6G区域/2G区域映射表 |

### 1.3 函数总表

| 函数 | 作用域 | 说明 | 条件编译 |
|------|--------|------|---------|
| `TotalChNum()` | 全局 | 计算信道描述中的总信道数 | 无 |
| `GetChannel_5GHZ()` | 全局 | 根据索引获取5G信道号（索引×4步进） | 无 |
| `GetChannel_2GHZ()` | 全局 | 根据索引获取2G信道号（索引×1步进） | 无 |
| `GetChannelFlag()` | 全局 | 获取信道标志 | 无 |
| `GetChRegion()` | 全局 | **核心函数**：根据国家码查表返回区域描述 | 无 |
| `ChBandCheck()` | static | 检查 RFIC 支持的频段 | `EXT_BUILD_CHANNEL_LIST` |
| `FillChList()` | static | 将信道描述填充到控制信道列表 | `EXT_BUILD_CHANNEL_LIST` |
| `CeateChListByRf()` | static | 按 RFIC 创建信道列表 | `EXT_BUILD_CHANNEL_LIST` |
| `CreateChList()` | static inline | 调用创建信道列表的入口 | `EXT_BUILD_CHANNEL_LIST` |
| `BuildChannelListEx()` | 全局 | 构建完整信道列表（默认实现） | `EXT_BUILD_CHANNEL_LIST` |
| `BuildBeaconChList()` | 全局 | 构建 Beacon 中的信道列表 | `EXT_BUILD_CHANNEL_LIST` |
| `GetEDCCASupport()` | 全局 | 查询 ECCA 支持状态 | 无 |
| `GetEDCCAStd()` | 全局 | 获取 ECCA 标准（FCC/JAPAN/ETSI） | 无 |
| `GetCountryRegionFromCountryCode()` | 全局 | 国家码→监管区域（FCC/CE/CHN/JAP） | 无 |
| `IsValidChannel()` | 全局 | 验证信道是否有效 | `DOT11_N_SUPPORT` |
| `GetExtCh()` | 全局 | 获取扩展信道号（±4） | `DOT11_N_SUPPORT` |
| `ExtChCheck()` | 全局 | 检查扩展信道有效性 | `DOT11_N_SUPPORT` |
| `N_ChannelGroupCheck()` | 全局 | HT 40M 信道组检查 | `DOT11_N_SUPPORT` |
| `ht_ext_cha_adjust()` | 全局 | 调整 HT 扩展信道 | `DOT11_N_SUPPORT` |
| `GetCuntryMaxTxPwr()` | 全局 | 获取国家最大发射功率（含SINGLE_SKU逻辑） | 无 |
| `RTMP_MapChannelID2KHZ()` | 全局 | OS ABL 接口：信道→频率(KHz) | 无 |
| `RTMP_MapKHZ2ChannelID()` | 全局 | OS ABL 接口：频率(KHz)→信道 | 无 |

### 1.4 条件编译宏

- `EXT_BUILD_CHANNEL_LIST` — 信道列表构建（默认开启）
- `DOT11_N_SUPPORT` — HT/40M 信道相关
- `DOT11_VHT_AC` — VHT 80M/160M 信道组
- `SINGLE_SKU` — 单 SKU 功率校准
- `ANTENNA_CONTROL_SUPPORT` — 天线控制
- `RT_CFG80211_SUPPORT` — cfg80211 注册规则更新
- `CONFIG_AP_SUPPORT` — AP 模式 DFS 室内限制
- `TR181_SUPPORT` — TR181 管理协议

### 1.5 空函数

无显著空函数。

### 1.6 跨模块引用

- 引用 `hdev_ctrl.h`（硬件控制层）
- 引用 `mgmt/be_internal.h`（Beacon 内部）
- 依赖 `CH_FREQ_MAP`, `CH_DESC`, `CH_DESP`, `CH_REGION` 等类型（定义在头文件）
- 调用 `hc_get_channel_ctrl()`, `HcGetBandByWdev()`, `HcIsRfSupport()` 等 HDEV 接口

---

## 2. spectrum.c (3008 行)

### 2.1 文件概述

802.11h 频谱管理实现：TPC（发射功率控制）、测量请求/报告、信道切换通告（CSA）。

### 2.2 函数总表

| 函数 | 作用域 | 说明 | 条件编译 |
|------|--------|------|---------|
| `GetRegulatoryMaxTxPwr()` | 全局 | 获取监管最大发射功率 | 无 |
| `RTMP_GetTxPwr()` | 全局 | 获取当前发射功率（含UI百分比衰减） | 无 |
| `MeasureReqTabInit()` | 全局 | 测量请求表初始化 | 无 |
| `MeasureReqTabExit()` | 全局 | 测量请求表释放 | 无 |
| `MeasureReqLookUp()` | 全局 | 查询测量请求条目 | 无 |
| `MeasureReqInsert()` | 全局 | 插入测量请求条目 | 无 |
| `MeasureReqDelete()` | 全局 | 删除测量请求条目 | 无 |
| `TpcReqTabInit()` | 全局 | TPC 请求表初始化 | 无 |
| `TpcReqTabExit()` | 全局 | TPC 请求表释放 | 无 |
| `TpcReqLookUp()` | static | TPC 请求查询 | 无 |
| `TpcReqInsert()` | static | TPC 请求插入 | 无 |
| `TpcReqDelete()` | static | TPC 请求删除 | `TPC_SUPPORT` |
| `GetCurrentTimeStamp()` | static | 获取当前时间戳（始终返回0） | 无 |
| `GetMaxTxPwr()` | 全局 | 获取最大发射功率（固定22dBm） | 无 |
| `InsertChannelRepIE()` | 全局 | 插入信道报告 IE | 无 |
| `InsertBcnReportIndicationReqIE()` | 全局 | 插入最后 Beacon 报告指示请求 IE | 无 |
| `InsertDialogToken()` | 全局 | 插入对话令牌 | 无 |
| `InsertTpcReqIE()` | static | 插入 TPC 请求 IE | 无 |
| `InsertTpcReportIE()` | 全局 | 插入 TPC 报告 IE | 无 |
| `InsertMeasureReqIE()` | static | 插入测量请求 IE | 无 |
| `InsertMeasureReportIE()` | static | 插入测量报告 IE | 无 |
| `MakeMeasurementReqFrame()` | 全局 | 构造测量请求帧 | 无 |
| `EnqueueMeasurementRep()` | 全局 | 入队测量报告帧 | 无 |
| `EnqueueTPCReq()` | 全局 | 入队 TPC 请求帧 | 无 |
| `EnqueueTPCRep()` | 全局 | 入队 TPC 报告帧 | 无 |
| `InsertChSwAnnIE()` | static | 插入信道切换通告 IE | 无 |
| `InsertSecondaryChOffsetIE()` | static | 插入次要信道偏移 IE | `DOT11_N_SUPPORT` |
| `InsertWideBWChnlSwitchIESpecificCh()` | static | 插入宽带宽信道切换 IE | `DOT11_VHT_AC` |
| `ap_chnl_switch_xmit()` | 全局 | AP 发送信道切换帧 | 无 |
| `EnqueueChSwAnn()` | 全局 | 入队信道切换通告帧 | `WDS_SUPPORT` |
| `DfsRequirementCheck()` | static | DFS 需求检查 | 无 |
| `NotifyChSwAnnToPeerAPs()` | 全局 | 通知对等 AP 信道切换 | 无 |
| `StartDFSProcedure()` | static | 启动 DFS 过程 | 无 |
| `PeerChSwAnnSanity()` | 全局 | 对端信道切换通告完整性检查 | 无 |
| `PeerMeasureReqSanity()` | 全局 | 对端测量请求完整性检查 | 无 |
| `PeerMeasureReportSanity()` | 全局 | 对端测量报告完整性检查 | 无 |
| `PeerTpcReqSanity()` | 全局 | 对端 TPC 请求完整性检查 | `TPC_SUPPORT` |
| `PeerTpcRepSanity()` | 全局 | 对端 TPC 报告完整性检查 | `TPC_SUPPORT` |
| `PeerMeasureReqAction()` | static | 对端测量请求处理 | 无 |
| `PeerMeasureReportAction()` | 全局 | 对端测量报告处理 | 无 |
| `PeerTpcReqAction()` | static | 对端 TPC 请求处理 | `TPC_SUPPORT` |
| `PeerTpcRepAction()` | static | 对端 TPC 报告处理 | `TPC_SUPPORT` |
| `PeerSpectrumAction()` | 全局 | 频谱动作帧总入口（CSA/测量/TPC） | 无 |
| `Set_MeasureReq_Proc()` | 全局 | iwpriv 接口：设置测量请求 | 无 |
| `Set_TpcReq_Proc()` | 全局 | iwpriv 接口：设置 TPC 请求 | 无 |
| `Set_TpcReqByAddr_Proc()` | 全局 | iwpriv 接口：按 MAC 地址设置 TPC 请求 | 无 |
| `Set_TpcCtrl_Proc()` | 全局 | iwpriv 接口：TPC 控制 | `TPC_SUPPORT` |
| `Set_TpcEnable_Proc()` | 全局 | iwpriv 接口：TPC 使能 | `TPC_SUPPORT` |
| `Set_PwrConstraint()` | 全局 | iwpriv 接口：设置功率约束 | `CONFIG_AP_SUPPORT` |
| `RguClass_BuildBcnChList()` | 全局 | 按监管分类构建 Beacon 信道列表 | `CONFIG_AP_SUPPORT` |
| `InsertExtChSwAnnIE()` | static | 插入扩展信道切换通告 IE | 无 |
| `InsertWideBWChSwitchIE()` | static | 插入宽带宽信道切换 IE | `DOT11_VHT_AC` |
| `EnqueueChSwAnnApCli()` | 全局 | APCLI 入队信道切换通告 | `APCLI_SUPPORT` |
| `apcli_peer_csa_sanity()` | 全局 | APCLI 对端 CSA 完整性检查 | 无 |
| `ChannelSwitchAction()` | 全局 | 信道切换动作执行 | 无 |
| `notify_channel_switch_to_backhaulAP()` | 全局 | 通知回传 AP 信道切换 | `CONFIG_RCSA_SUPPORT` |
| `rcsa_recovery()` | 全局 | RCSA 恢复 | `CONFIG_RCSA_SUPPORT` |
| `InsertChSwAnnIENew()` | 全局 | 新格式信道切换通告 IE 插入 | `ZERO_PKT_LOSS_SUPPORT` |
| `InsertExtChSwAnnIENew()` | 全局 | 新格式扩展信道切换通告 IE 插入 | `ZERO_PKT_LOSS_SUPPORT` |
| `NotifyBroadcastChSwAnn()` | 全局 | 广播信道切换通告 | `ZERO_PKT_LOSS_SUPPORT` |
| `NotifyBroadcastExtChSwAnn()` | 全局 | 广播扩展信道切换通告 | `ZERO_PKT_LOSS_SUPPORT` |
| `EnqueueChSwAnnNew()` | 全局 | 新格式入队信道切换通告 | `ZERO_PKT_LOSS_SUPPORT` |

### 2.3 条件编译宏

- `DOT11_N_SUPPORT` — HT 相关（扩展信道插入）
- `DOT11_VHT_AC` — VHT 宽带宽切换
- `DOT11W_PMF_SUPPORT` — PMF BIP MIC
- `WDS_SUPPORT` — WDS 信道切换
- `TPC_SUPPORT` — TPC 完整功能
- `CONFIG_AP_SUPPORT` — AP 模式
- `CONFIG_STA_SUPPORT` — STA 模式
- `APCLI_SUPPORT` — APCLI 模式
- `ZERO_PKT_LOSS_SUPPORT` — 零丢包增强
- `CONFIG_RCSA_SUPPORT` — 反向 CSA

### 2.4 空函数/存根

- `GetCurrentTimeStamp()` — 始终返回 0
- `GetMaxTxPwr()` — 固定返回 0x16 (22dBm)
- `MlmeDLSAction()` — 空函数体
- `MlmeInvalidAction()` — 空函数体
- `PeerQOSAction()` — 空函数体

### 2.5 跨模块引用

- 依赖 `action.h`（动作帧协议类型定义）
- 调用 `MiniportMMRequest()`（管理帧发送）
- 调用 `MlmeEnqueue/AllocateMemory/FreeMemory`（MLME 队列管理）
- 调用 `hc_get_channel_ctrl()`, `hc_get_chip_ops()`, `hc_get_chip_cap()`（硬件抽象层）
- 引用 `CMT_CAL_CTRL` 等配置文件

---

## 3. op_class.c (3061 行)

### 3.1 文件概述

802.11 操作分类（Operating Class）实现，包含监管分类表定义、分类查询/解析，以及 MAP/WAPP 相关的操作分类能力计算。

### 3.2 全局数据类型

| 类型 | 说明 |
|------|------|
| `START_FREQ` 枚举 | 起始频率枚举（2.4G~6G） |
| `BEHAVIOR_LIMITS_SET` 枚举 | 行为限制集（如 DFS、CCA-ED、PLUS_80） |
| `REG_CLASS` | 基础监管分类结构（带 channel_set） |
| `REG_CLASS_VHT` | VHT 扩展监管分类（带 center_freq） |
| `REG_CLASS_HE_EHT` | HE/EHT 扩展监管分类（带 center_freq 数组） |

### 3.3 函数总表

| 函数 | 作用域 | 说明 | 条件编译 |
|------|--------|------|---------|
| `get_reg_table_by_country()` | 全局 | **核心函数**：按国家码和 PhyMode 获取监管分类表 | `DOT11_N_SUPPORT` |
| `is_channel_in_channelset()` | 全局 | 检查信道是否在信道集中 | 无 |
| `get_channelset_by_reg_class()` | 全局 | 按监管分类获取信道集 | `DOT11_N_SUPPORT` |
| `get_channel_set_num()` | 全局 | 获取信道集大小 | 无 |
| `wapp_get_cac_cap()` | 全局 | 获取 CAC 能力（DFS信道/时隙） | `CONFIG_MAP_SUPPORT` |
| `wapp_CACAbandCheck_central_channel()` | 全局 | WAPP CAC 中心信道检查 | 无 |
| `get_regulatory_class()` | 全局 | **核心函数**：信道+PhyMode→监管分类号 | 无 |
| `get_operating_class_list()` | 全局 | 获取支持的操作分类列表 | 无 |
| `get_regulatory_class_for_newCh()` | 全局 | 为新信道获取监管分类 | 无 |
| `Show_ChannelSet_Proc()` | 全局 | iwpriv 接口：显示信道集 | 无 |
| `Set_Reg_Domain_Proc()` | 全局 | iwpriv 接口：设置监管域（Local/Global） | 无 |
| `get_reg_class_list_for_6g()` | 全局 | 获取6G监管分类列表（最多5个） | 无 |
| `map_set_op_class_info()` | 全局 | MAP 操作分类信息查询（带扩展） | `CONFIG_MAP_SUPPORT` |
| `map_set_op_class_info_6g()` | 全局 | MAP 6G 操作分类信息查询 | `CONFIG_MAP_SUPPORT` && `MAP_6E_SUPPORT` |
| `ChannelPreferredSanity()` | static | 信道优先合法性检查 | `CONFIG_MAP_SUPPORT` |
| `ChannelPreferredSanity_80M()` | static | 80M 信道优先合法性 | `CONFIG_MAP_SUPPORT` |
| `ChannelPreferredSanity_160M()` | static | 160M 信道优先合法性 | `CONFIG_MAP_SUPPORT` |

### 3.4 条件编译宏

- `DOT11_N_SUPPORT` — 整个文件的基础条件编译
- `DOT11_VHT_AC` — VHT 带宽处理
- `DOT11_HE_AX` — HE 带宽处理
- `DOT11_EHT_BE` — EHT 带宽处理（含320MHz）
- `CONFIG_MAP_SUPPORT` — MAP 协议操作分类
- `MAP_6E_SUPPORT` — MAP 6E 扩展
- `MAP_VENDOR_SUPPORT` — MAP 厂商扩展
- `CONFIG_6G_SUPPORT` — 6G 支持

### 3.5 跨模块引用

- 引用 `rt_channel.c` 中的 `Country_Region_ChDesc_5GHZ[]` 和 `Country_Region_ChDesc_6GHZ[]`
- 引用 `hc_get_channel_ctrl()` 获取信道列表
- 依赖 `BW_VALUE[]` 数组（带宽值映射）

---

## 4. action.c (2021 行)

### 4.1 文件概述

802.11 动作帧处理状态机，分类处理频谱/BA/HT/VHT/QoS/DLS/RM/PMF/WNM/S1G/EHT 动作帧。

### 4.2 状态机定义

单一状态 `ACT_IDLE`，通过 `ActionStateMachineInit()` 注册约 **20个** 动作帧分类处理器：

```
ActionStateMachine:
  ACT_IDLE:
    MT2_PEER_SPECTRUM_CATE  → PeerSpectrumAction(spectrum.c)
    MT2_PEER_QOS_CATE       → PeerQOSAction (空)
    MT2_PEER_DLS_CATE       → ReservedAction
    MT2_PEER_BA_CATE        → PeerBAAction       [DOT11_N_SUPPORT]
    MT2_PEER_HT_CATE        → PeerHTAction       [DOT11_N_SUPPORT]
    MT2_PEER_VHT_CATE       → PeerVHTAction      [DOT11_VHT_AC]
    MT2_MLME_ADD_BA_CATE    → MlmeADDBAAction    [DOT11_N_SUPPORT]
    MT2_MLME_ORI_DELBA_CATE → MlmeDELBAAction    [DOT11_N_SUPPORT]
    MT2_MLME_REC_DELBA_CATE → MlmeDELBAAction    [DOT11_N_SUPPORT]
    MT2_PEER_PUBLIC_CATE    → PeerPublicAction
    MT2_PEER_PD_CATE        → PeerPublicAction
    MT2_PEER_RM_CATE        → PeerRMAction
    MT2_MLME_QOS_CATE       → MlmeQOSAction
    MT2_MLME_DLS_CATE       → MlmeDLSAction (空)
    MT2_ACT_INVALID         → MlmeInvalidAction (空)
    FT_CATEGORY_BSS_TRANSITION → FT_FtAction  [DOT11R_FT_SUPPORT+AP]
    MT2_PEER_PMF_CATE       → PMF_PeerAction  [DOT11W_PMF_SUPPORT]
    CATEGORY_WNM            → PeerWNMAction   [CONFIG_DOT11V_WNM]
    MT2_PEER_S1G_CATE       → peer_twt_action  [DOT11_HE_AX+TWT]
    MT2_PEER_PROTECTED_EHT_CATE → PeerProtectEHTAction [DOT11_EHT_BE]
    ... (更多 TWT/事件报告)
```

### 4.3 函数总表

| 函数 | 作用域 | 说明 | 条件编译 |
|------|--------|------|---------|
| `ActionStateMachineInit()` | 全局 | 状态机初始化 | 无 |
| `act_fsm_state_transition()` | 全局 | 状态迁移 | 无 |
| `MlmeADDBAAction()` | 全局 | 发送 ADDBA 请求 | `DOT11_N_SUPPORT` |
| `MlmeDELBAAction()` | 全局 | 发送 DELBA 请求 | `DOT11_N_SUPPORT` |
| `mlme_send_addba_resp()` | 全局 | 发送 ADDBA 响应 | `DOT11_N_SUPPORT` |
| `MlmeQOSAction()` | 全局 | QOS 动作帧处理 | 无 |
| `MlmeDLSAction()` | 全局 | DLS 动作帧（空） | 无 |
| `MlmeInvalidAction()` | 全局 | 无效动作帧（空） | 无 |
| `PeerQOSAction()` | 全局 | 对端 QOS 动作（空） | 无 |
| `PeerBAAction()` | 全局 | 对端 BA 动作帧分发（AddBA/DelBA） | `DOT11_N_SUPPORT` |
| `ApPublicAction()` | 全局 | AP 公共动作处理 | `CONFIG_AP_SUPPORT` + `DOT11N_DRAFT3` |
| `SendBSS2040CoexistMgmtAction()` | 全局 | 发送 20/40 共存管理帧 | `CONFIG_AP_SUPPORT` + `DOT11N_DRAFT3` |
| `StaPublicAction()` | 全局 | STA 公共动作处理 | `CONFIG_STA_SUPPORT` + `DOT11N_DRAFT3` |
| `StaSendVhtOmnAction()` | 全局 | STA 发送 VHT 操作模式通知 | `CONFIG_STA_SUPPORT` + `DOT11_VHT_AC` |
| `BuildIntolerantChannelRep()` | 全局 | 构建不耐受信道报告 | `DOT11N_DRAFT3` |
| `Update2040CoexistFrameAndNotify()` | 全局 | 更新 2040 共存帧并通知 | `DOT11N_DRAFT3` |
| `Send2040CoexistAction()` | 全局 | 发送 2040 共存动作帧 | `DOT11N_DRAFT3` |
| `UpdateBssScanParm()` | 全局 | 更新 BSS 扫描参数 | `CONFIG_STA_SUPPORT` |
| `ChannelSwitchSanityCheck()` | 全局 | 信道切换完整性检查 | 无 |
| `PeerBss2040CoexistAction()` | static | 对端 2040 共存动作处理 | 无 |
| `PeerPublicAction()` | 全局 | **核心**：公共动作帧分发（GAS/DPP/FTM/2040共存） | 无 |
| `ReservedAction()` | static | 预留动作帧处理（仅日志） | 无 |
| `PeerRMAction()` | 全局 | 无线资源测量动作帧 | 无 |
| `SendNotifyBWActionFrame()` | 全局 | 发送通知带宽动作帧 | `CONFIG_AP_SUPPORT` |
| `PeerHTAction()` | 全局 | HT 动作帧（带宽通知/SMPS/PCI） | `DOT11_N_SUPPORT` |
| `PeerVHTAction()` | 全局 | VHT 动作帧（操作模式通知/压缩BF） | `DOT11_VHT_AC` |
| `SendRefreshBAR()` | 全局 | 发送刷新 BAR 帧 | `DOT11_N_SUPPORT` |
| `ActHeaderInit()` | 全局 | 动作帧 MAC 头初始化 | 无 |
| `BarHeaderInit()` | 全局 | BAR 帧头初始化 | 无 |
| `InsertActField()` | 全局 | 插入 Category+Action 字段 | 无 |
| `SendSMPSAction()` | 全局 | 发送 SMPS 动作帧 | 无 |
| `SendBeaconRequest()` | 全局 | 发送 Beacon 请求 | `CONFIG_AP_SUPPORT` |
| `sta_send_event_report()` | 全局 | STA 发送事件报告 | `DOT11_HE_AX` |
| `PeerProtectEHTAction()` | 全局 | 保护 EHT 动作帧（T2LM/EPCS/EML Op） | `DOT11_EHT_BE` |

### 4.4 条件编译宏

- `DOT11_N_SUPPORT` — BA/HT 动作
- `DOT11_VHT_AC` — VHT 动作
- `DOT11_HE_AX` — HE/TWT 动作
- `DOT11_EHT_BE` — EHT 保护动作
- `DOT11R_FT_SUPPORT` — FT 快速漫游
- `DOT11W_PMF_SUPPORT` — PMF
- `CONFIG_DOT11V_WNM` — WNM
- `WIFI_TWT_SUPPORT` — TWT
- `APCLI_SUPPORT` — APCLI
- `QOS_R1/R2` — QoS 扩展
- `MSCS_PROPRIETARY` — MSCS
- `CONFIG_AP_SUPPORT / CONFIG_STA_SUPPORT`

### 4.5 空函数

- `MlmeDLSAction()` — 空
- `MlmeInvalidAction()` — 空
- `PeerQOSAction()` — 空

---

## 5. afc.c (4275 行)

### 5.1 文件概述

6 GHz AFC（自动频率协调）完整实现：功率限制表计算、AFC 服务器响应解析、状态机、信道切换、ioctl 接口。

### 5.2 全局数据

| 数据/宏 | 说明 |
|---------|------|
| `g_afc_channel_pwr[16][59]` | 全局功率限制表（16列×59行）：BW20/40/80/160/320 + RU26/52/78/106/132/726/1480/1772/2476/2988/3472 |
| `g_afc_Freq_range_tbl` | 频率范围表 |
| `g_afc_opclass_skip_channel` | 操作分类跳过信道列表 |
| `_afc_switch_chan_params` | AFC 切换信道参数缓存 |
| `AFC_PWR_LIMIT_TBL_PATH` | 功率表文件路径 `/etc/wireless/mediatek/AFCPwrLimitTbl.dat` |
| `AFC_6G_FIRST_CHANNEL_INDEX / LAST_CHANNEL_INDEX` | 6G 信道范围 1~233 |
| `AFC_6G_CHANNEL_20MHZ_NUM = 59` | 6G 20MHz 信道数 |
| `AFC_MAX_PSD = 46 (23dBm)` / `AFC_MAX_EIRP = 72 (36dBm)` | 功率上限 |
| 6G UNII-5/6/7 信道数宏（各带宽） | 24/12/6/3/2 等 |

### 5.3 枚举/状态机

- `AFC_BW` — BW20/40/80/160/320
- `AFC_SET_PARAM_REF` — 参数设置参考类型（复位/EIRP/PSD/到期/响应/信道/FW/发射使能/禁用/锁定）
- `AFC_TEST_MODE_TYPE` — 测试模式
- AFC 状态机状态: `AFC_IDLE` / `AFC_DISABLE` / `AFC_HOLD` / `AFC_RUN`

### 5.4 函数总表（主要）

| 函数 | 作用域 | 说明 |
|------|--------|------|
| `afc_get_num20MHz_in_bw()` | static | 获取带宽内的20MHz子信道数 |
| `afc_get_eirp_val_per_bw()` | static | 获取指定子带/带宽的 EIRP 值 |
| `afc_table_get_offset_params()` | static | 获取功率表的行偏移、PSD最大值、带宽偏移 |
| `afc_table_get_ru_txpwr_offset()` | static | 获取 RU 功率偏移 |
| `afc_check_non_overlap_channel_freq()` | static | 检查非重叠信道频率 |
| `afc_fill_void_params()` | static | 填充空缺的功率参数 |
| `afc_check_params_valid_channels()` | static | 检查通道参数有效性 |
| `afc_table_update_non_afc_channels()` | static | 更新非 AFC 信道列表 |
| `afc_table_update_bw20_txpwr_with_psd()` | static | 按 PSD 更新 20MHz 发射功率 |
| `afc_table_update_txpwr_with_psd()` | static | 按 PSD 更新所有带宽发射功率 |
| `afc_table_check_min_txpwr()` | static | 检查最小发射功率 |
| `afc_table_assign_txpwr_by_index()` | static | 按索引分配发射功率 |
| `afc_table_update_txpwr_with_eirp()` | static | 按 EIRP 更新发射功率 |
| `afc_table_update_ru_txpwr()` | static | 更新 RU 发射功率 |
| `afc_table_update_unallowed_afc_channels()` | static | 更新不允许的 AFC 信道 |
| `afc_table_txpwr_print()` | static | 打印功率表（调试） |
| `afc_table_update_tx_pwr_limits()` | static | **核心**：更新发射功率限制（7步流水线） |
| `afc_update_pwr_limit_table()` | static | 更新功率限制表并写入文件 |
| `afc_cmd_set_eirp_from_index()` | static | 按索引设置 EIRP |
| `afc_cmd_set_psd_from_index()` | static | 按索引设置 PSD |
| `afc_cmd_set_afc_params()` | 全局 | iwpriv 接口：设置 AFC 参数 |
| `afc_show_afc_params()` | static | 显示 AFC 参数 |
| `afc_cmd_show_afc_params()` | 全局 | iwpriv 接口：显示 AFC 参数 |
| `afc_cmd_show_skip_channel()` | 全局 | 显示跳过信道列表 |
| `afc_save_switch_channel_params()` | 全局 | 保存切换信道参数 |
| `afc_set_beacon_bw()` | 全局 | 设置 Beacon 带宽 |
| `set_afc_event()` | 全局 | 触发 AFC 事件（AFC_INQ_EVENT / AFC_STOP_EVENT） |
| `set_afc_device_type()` | 全局 | 设置 AFC 设备类型 |
| `set_afc_spectrum_type()` | 全局 | 设置频谱类型（OpClass Only / Freq Only / Both） |
| `set_afc_freq_range()` | 全局 | 设置频率范围 |
| `set_afc_op_class131~137()` | 全局 | 设置各操作分类的启用和信道（7个函数） |
| `afc_get_psd()` | 全局 | 解析 PSD 字符串（含小数） |
| `afc_get_6g_wdev()` | 全局 | 获取 6G wdev 索引 |
| `afc_update_psd()` | 全局 | 按频率范围更新 PSD 到 UNII-5/6/7 |
| `afc_update_eirp()` | 全局 | 按操作分类更新 EIRP |
| `afc_update_params_from_response()` | 全局 | **核心**：解析 AFC 服务器 TLV 响应 |
| `nl80211_afc_daemon_response()` | 全局 | NL80211 AFC 守护进程响应处理 |
| `afc_fill_channel_info()` | 全局 | 填充信道信息（含跳过信道过滤） |
| `afc_set_op_class()` | 全局 | 设置全局操作分类 |
| `afc_set_freq_range()` | 全局 | 设置频率范围 |
| `nl80211_afc_daemon_channel_info()` | 全局 | 获取信道信息并发送给 AFC 守护进程 |
| `afc_get_channel_index()` | 全局 | 信道号→功率表行索引 |
| ... | | 另有约30+个 static 辅助函数 |

### 5.5 条件编译

整个文件在 `#ifdef CONFIG_6G_AFC_SUPPORT` 内，仅 6G AFC 启用时编译。

### 5.6 跨模块引用

- 引用 `rt_config.h`, `ap.h`, `cfg80211/cfg80211.h`
- 调用 `hc_get_channel_ctrl()`, `hc_get_chip_cap()`, `hc_get_chip_ops()`（HDEV 层）
- 调用 `SetSKUCtrl()`, `SetBfBackoffCtrl()`（功率校准/波束赋形回退）
- 调用 `mt_cmd_get_rdd_ipi_hist()`（DFS 雷达检测）
- 调用 `RtmpOSFileOpen/Write/Close`（文件系统写入功率表）

---

## 6. ba_action.c (3938 行)

### 6.1 文件概述

Block ACK 完整实现：BA 发起方/接收方会话管理、MPDU 重排序、BA 资源管理。

### 6.2 函数分类

**BA 重排序核心**（约30+函数）：
- `update_last_in_sn()` / `ba_enqueue_head/tail()` / `ba_dequeue_head()` — 链表操作
- `ba_reordering_mpdu_dequeue/probe()` — 重排序队列操作
- `ba_indicate_reordering_mpdus_blk()` — 指示重排序 MPDU（数组版）
- `__ba_refresh_reordering_mpdus()` — 刷新重排序 MPDU（链表/数组两版）
- `ba_refresh_reordering_mpdus()` — 带锁的刷新

**BA 会话管理**：
- `ba_ori_session_setup_timeout()` — 发起方 BA 会话超时处理（含重试逻辑）
- `ba_reordering_mpdu_insertsorted()` — 插入排序（链表版）

**BA 资源管理**：
- `ba_resource_raw_dump()` / `ba_resource_dump_all()` — BA 资源调试输出
- `ba_reordering_resource_release()` — 释放重排序资源
- `reclaim_ba_rec_session_by_seid()` — 按 session ID 回收接收方 BA 会话
- `ba_free_ori_entry()` — 释放发起方 BA 条目

### 6.3 条件编译宏

- `CONFIG_BA_REORDER_ARRAY_SUPPORT` — 数组版重排序（否则链表版）
- `DOT11_EHT_BE` — EHT MLO 支持
- `CONFIG_STA_SUPPORT` — STA 模式省电检查
- `RACTRL_FW_OFFLOAD_SUPPORT` — FW 卸载

### 6.4 跨模块引用

- 引用 `ba_control` (PD_GET_BA_CTRL_PTR)
- 引用 `MAC_TABLE_ENTRY`, `BA_ORI_ENTRY`, `BA_REC_ENTRY`
- 调用 `MiniportMMRequest()` 发送 BAR 帧
- 调用 `entry_get()`, `entry_wdev_get()` 等 MAC 表操作

---

## 7. mld_link_mgr.c (3668 行)

### 7.1 文件概述

MLO（多链路操作）链路管理器：STA 侧的 MLD 设备/链路管理、多链路 IE 解析、per-STA profile 解析。

### 7.2 函数分类

**MLD 设备管理**：
- `sta_mld_link_mgr_reg_dev()` — 注册 wdev 为 MLD 链路
- `sta_mld_link_mgr_dereg_dev()` — 注销 wdev、变更主链路
- `get_sta_mld_setup_wdev()` — 获取 setup 链路 wdev
- `get_sta_mld_link_by_idx/wdev()` — 按索引/wdev 获取链路

**MLO 连接管理**：
- `sta_mld_ra_init()` — 多链路速率适配初始化
- `sta_mld_disconn_req()` — 多链路断连请求
- `sta_mld_insert_link()` — 插入对端 MLD 链路（含 MAC 表条目分配）
- `fill_peer_mlo_info()` — 填充对端 MLD 信息

**IE 解析**：
- `sta_sync_no_inheritance_cap()` — 同步不继承能力
- `sta_parse_sta_profile_cap()` — 解析 per-STA profile 能力
- `sta_parse_multi_link_per_sta_profile()` — 解析多链路 per-STA profile
- `sta_parse_multi_link_ie()` — 解析多链路 IE（Basic/Reconfig 类型）

**CSA 支持**：
- `sta_sync_sta_profile_mlo_csa()` — 同步 STA profile MLO CSA 信息

### 7.3 条件编译

整个文件在 `#ifdef DOT11_EHT_BE` 内。

### 7.4 跨模块引用

- 引用 `MacTableLookup/InsertEntry/DeleteEntry` 等 MAC 表操作
- 引用 `wifi_dev`, `mld_dev`, `mld_entry_t`, `peer_mld_entry` 等 MLO 结构
- 调用 `chip_ra_init()`（芯片速率适配初始化）

---

## 8. bgnd_scan.c (2542 行)

### 8.1 文件概述

后台扫描完整实现：信道选择、IPI 噪声测量、DFS 零等待扫描、信道切换决策。

### 8.2 函数总表

| 函数 | 作用域 | 说明 | 条件编译 |
|------|--------|------|---------|
| `BackgroundScanSkipChannelCheck()` | 全局 | 跳过信道检查 | 无 |
| `GetABandChOffset()` | static inline | 获取 A 频段信道偏移 | 无 |
| `BgndSelectBestChannel()` | 全局 | 选择最佳信道（基于噪声/CCA） | 无 |
| `NextBgndScanChannel()` | 全局 | 下一个扫描信道 | 无 |
| `FirstBgndScanChannel()` | 全局 | 首个扫描信道 | 无 |
| `BuildBgndScanChList()` | 全局 | 构建后台扫描信道列表 | 无 |
| `GroupChListSearch/Insert/Update()` | 全局 | 分组信道列表管理 | 无 |
| `GenerateGroupChannelList()` | 全局 | 生成分组信道列表 | 无 |
| `BackgroundScanStateMachineInit()` | 全局 | 状态机初始化 | 无 |
| `BackgroundScanInit()` | 全局 | 后台扫描初始化 | 无 |
| `BackgroundScanDeInit()` | 全局 | 后台扫描反初始化 | 无 |
| `BackgroundScanStart()` | 全局 | 启动后台扫描（partial/continuous） | 无 |
| `BackgroundScanStartAction()` | 全局 | 状态机：开始扫描 | 无 |
| `BackgroundScanTimeout()` | 全局 | 扫描超时回调 | 无 |
| `BackgroundScanTimeoutAction()` | 全局 | 状态机：超时处理（读IPI/PCCA） | 无 |
| `BackgroundScanWaitAction()` | 全局 | 状态机：等待 | 无 |
| `BackgroundScanPartialAction()` | 全局 | 状态机：部分扫描 | 无 |
| `BackgroundScanCancelAction()` | 全局 | 状态机：取消扫描 | 无 |
| `BackgroundScanNextChannel()` | 全局 | 切换到下一个扫描信道 | 无 |
| `BackgroundSwitchChannelAction()` | 全局 | 后台切换信道 | 无 |
| `BackgroundChannelSwitchAnnouncementAction()` | 全局 | 后台信道切换通告 | 无 |
| `set_dfs_dedicated_rx_proc()` | 全局 | 设置 DFS 专用 RX | 无 |

### 8.3 条件编译

整个文件在 `#ifdef BACKGROUND_SCAN_SUPPORT` 内。子条件：
- `RDD_2_SUPPORTED` — 专用 RX 模式
- `MT_DFS_SUPPORT` — DFS 零等待
- `GREENAP_SUPPORT` — 绿色 AP
- `IPI_MAINRADIO_SCAN_SUPPORT` — 主无线电 IPI 扫描
- `DOT11_N_SUPPORT / DOT11_VHT_AC / DOT11_EHT_BE` — 信道列表构建

### 8.4 跨模块引用

- 调用 `hc_get_channel_ctrl()`, `hc_get_chip_ops()`, `HcGetBandByWdev()`
- 调用 `rtmp_set_channel()` 切换信道
- 调用 `mt_cmd_get_rdd_ipi_hist()` 获取 IPI 噪声

---

## 9. capi.c (2567 行)

### 9.1 文件概述

客户端 API 配置接口：封装 iwpriv 测试命令为结构化 API，包括无线特征设置、RF 特征设置、帧发送。

### 9.2 命令注册表

- `ap_set_wireless_capi[]` — 8 项（mcs_fixedrate, ofdma, ppdu_tx_type, mumimo, num_users_ofdma, non_tx_bss_idx, mu_edca_override, discovery_apply）
- `ap_set_rfeature_capi[]` — **约70项**（ack_type/policy, ppdu_type, trig_type, he_ltf/gi, txbf, mu_edca, wmm_pe, eht 扩展等）
- `dev_send_frame_capi[]` — 4 项（smpdu, unicast_deauth, om_qos_null）

### 9.3 函数分类

**API 分发**：
- `set_ap_wireless()` — 无线特征设置分发
- `set_ap_rfeatures()` — RF 特征设置分发
- `dev_send_frame()` — 帧发送分发

**QoS Null / HTC 构造**：
- `construct_htc_ie()` — 构造 HTC 控制字段（HE OM / EHT OM / UPH）
- `dev_send_frame_qos_null()` — 发送 QoS Null 帧（含 HTC 控制）
- `dev_send_frame_om_qos_null()` — OM QoS Null 帧参数解析和发送

**无线特征处理函数**（约15个）：
- `ap_set_wireless_fixed_mcs()` / `ofdma_direction()` / `ppdu_tx_type()` / `mumimo()` / `nusers_ofdma()` 等

**RF 特征处理函数**（约50个以上）：
- `ap_set_rfeature_ack_type/policy/ppdu_tx_type/trig_type/he_ltf/he_gi/trig_txbf` 等

### 9.4 条件编译宏

- `DOT11_HE_AX` — 大部分 MU/MU-MIMO 功能
- `DOT11_EHT_BE` — EHT OM CTRL/EPCS/最大MPDU
- `CFG_SUPPORT_FALCON_MURU` — Falcon MU/MU-MIMO
- `CONFIG_6G_SUPPORT` — 6G 发现
- `CONFIG_AP_SUPPORT` — AP 模式

### 9.5 跨模块引用

- 引用 `wlan_config_get/set_*` 系列配置接口
- 调用 `entry_get()`, `MacTableLookup()`
- 调用 `MiniportMMRequest()`, `MlmeAllocateMemory/FreeMemory`
- 调用 `set_muru_*` 系列 Falcon MU 命令

---

## 10. wifi_sys_info.c (2089 行)

### 10.1 文件概述

WiFi 系统信息管理：设备信息（DevInfo）、BSS 信息、STA 记录（StaRec）的增删改查和通知链。

### 10.2 数据结构

- `_WIFI_SYS_INFO` — 主结构，包含 DevInfo/BssInfo/StaRec 三个双向链表
- `_DEV_INFO_CTRL_T` — 设备信息控制块
- `_BSS_INFO_ARGUMENT_T` — BSS 信息参数
- `_STA_REC_CTRL_T` — STA 记录控制块
- `wsys_notify_head` — 通知链（open/linkup/connt_act/sta_update）

### 10.3 函数总表

| 函数 | 作用域 | 说明 |
|------|--------|------|
| `get_network_type_str()` | static | 网络类型→字符串 |
| `update_igmpinfo()` | static | 更新 IGMP 信息 |
| `dump_devinfo/bssinfo/starec()` | static | 调试信息打印 |
| `add_devinfo/bssinfo/starec()` | static | 添加条目到链表 |
| `del_devinfo/bssinfo/starec()` | static | 删除条目 |
| `get_starec_by_wcid()` | 全局 | 按 WCID 查询 STA 记录 |
| `fill_devinfo/bssinfo/starec()` | static | 填充设备/BSS/STA 信息 |
| `call_wsys_notifieriers()` | static | 调用通知链 |
| `register/unregister_wsys_notifier()` | 全局 | 注册/注销通知 |
| `wifi_sys_reset/init/dump()` | 全局 | 系统初始化/重置/调试 |
| `wifi_sys_update_devinfo()` | 全局 | 更新设备信息（触发 open/release） |
| `wifi_sys_update_bssinfo()` | 全局 | 更新 BSS 信息（触发 linkup） |
| `wifi_sys_update_starec()` | 全局 | 更新 STA 记录（触发 connt_act） |
| `wifi_sys_update_starec_info()` | 全局 | 更新 STA 记录信息（触发 sta_update） |
| `bssinfo_feature_decision()` | 全局 | BSS 特性决策 |
| `starec_feature_decision()` | static | STA 记录特性决策（含 HT/VHT/HE/EHT/TXBF/A4） |
| `starec_security_decision()` | static | STA 安全状态决策 |
| `starec_security_set()` | static | STA 安全设置（密钥下发）
| `wifi_sys_op_lock/unlock()` | 全局 | 操作锁（防竞争） |
| `wifi_sys_open()` | 全局 | 系统打开 |

### 10.4 条件编译宏

- `CONFIG_AP_SUPPORT` — AP 模式
- `IGMP_SNOOP_SUPPORT` / `IGMP_TVM_SUPPORT` — IGMP 侦听
- `DOT11_N_SUPPORT` / `DOT11_VHT_AC` / `DOT11_HE_AX` / `DOT11_EHT_BE` — 各代 WiFi
- `TXBF_SUPPORT` — 波束赋形
- `MLR_SUPPORT` — MLR
- `MWDS` — 4 地址帧
- `CONFIG_MAP_SUPPORT` — MAP 协议
- `RACTRL_FW_OFFLOAD_SUPPORT` — FW 卸载
- `AIR_MONITOR` — 空中监听

### 10.5 跨模块引用

- 引用 `wifi_dev` 的 DevInfo/bss_info_argument 字段
- 调用 `HcReleaseGroupKeyWcid()`, `HcReleaseRadioForWdev()`（硬件资源释放）
- 调用 `MacTableLookup/InsertEntry`
- 引用 `BssInfoArgumentLink/UnLink`

---

## 综合跨模块引用图谱

```
rt_channel.c  ←── op_class.c  ←── spectrum.c
     │                 │                 │
     │                 │              action.c (状态机)
     │                 │                 │
     │                 │            ba_action.c
     │                 │                 │
     │              afc.c ──── mld_link_mgr.c
     │                 │
bgnd_scan.c ──── capi.c ──── wifi_sys_info.c
```

### 核心引用链

1. **信道查询链**: `op_class.c:get_reg_table_by_country()` → `rt_channel.c:Country_Region_ChDesc_XGHZ[]`
2. **动作帧处理链**: `action.c:ActionStateMachineInit()` → `spectrum.c:PeerSpectrumAction()` → 各种 `PeerXxxAction`
3. **功率限制链**: `afc.c:afc_table_update_tx_pwr_limits()` → 7步流水线 → `/etc/wireless/mediatek/AFCPwrLimitTbl.dat`
4. **BA 处理链**: `action.c:PeerBAAction()` → `ba_action.c:peer_addba_req/rsp/delba_action()`
5. **MLO 处理链**: `action.c:PeerProtectEHTAction()` → `mld_link_mgr.c` 的 T2LM/EPCS 处理
6. **硬件抽象**: 所有文件通过 `hc_get_*()` 系列函数调用 HDEV 层

---

## 总结

| 文件 | 行数 | 主要数据表 | 主要函数 | 条件编译宏数 | 空函数 |
|------|------|-----------|---------|-------------|-------|
| rt_channel.c | 4309 | ~10个大型静态表 | ~25个函数 | ~8个 | 无 |
| spectrum.c | 3008 | TxPwrCfg | ~55个函数 | ~10个 | 4个 |
| op_class.c | 3061 | REG_CLASS 表 | ~15个函数 | ~10个 | 无 |
| action.c | 2021 | 状态机 | ~40个函数 | ~15个 | 3个 |
| afc.c | 4275 | g_afc_channel_pwr[16][59] | ~70+个函数 | 1个(CONFIG_6G_AFC_SUPPORT) | 无 |
| ba_action.c | 3938 | BA_ORI/REC_ENTRY | ~40+个函数 | ~5个 | 无 |
| mld_link_mgr.c | 3668 | mld_device | ~25+个函数 | 1个(DOT11_EHT_BE) | 无 |
| bgnd_scan.c | 2542 | BgndScanCtrl | ~25个函数 | ~8个 | 无 |
| capi.c | 2567 | 3个命令表 | ~60+个函数 | ~5个 | 少量 |
| wifi_sys_info.c | 2089 | WIFI_SYS_INFO | ~30+个函数 | ~12个 | 无 |

**合计**: 约 29681 行代码，覆盖 MediaTek WiFi 驱动的监管合规、频谱管理、动作帧协议、AFC、BA、MLO 等核心模块。
