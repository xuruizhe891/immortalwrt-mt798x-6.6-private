# AP 模式核心精读

> 日期：2026-06-23
> 来源：代码阅读计划-24模块总览 第三层 3.3
> 文件：package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/

## 1. 文件结构概览

| 文件 | 行数 | 功能 |
|------|------|------|
| `ap_cfg.c` | 29851 | 配置管理，IOCTL 处理，MU 参数配置，安全配置接口 |
| `ap.c` | 9741 | AP 启停（APStartUp/APStop/APShutdown），MAC 表维护，ACL，ERP/HT 保护 |
| `ap_muru.c` | 6443 | MU-MIMO/OFDMA 调度控制，通过 AndesCmd 发往 N9 FW |
| `ap_data.c` | 5388 | 数据收发核心：TX/RX 路径、wdev_ops、加解密选路 |
| `ap_autoChSel.c` | 4528 | 自动信道选择（ACS）：扫描状态机、信道评分、多 BW 分组 |
| `ap_wds.c` | 1750 | WDS 模式：Entry 管理、PhyMode 协商、加解密 |
| `ap_sec.c` | 1551 | 安全初始化（APSecInit）、PMF/BCN Protection、Group Rekey、PMKID Cache |
| `ap_repeater.c` | 1517 | MAC Repeater：ReptCliEntry 池、链路映射、自动重连 |
| `ap_qload.c` | 1055 | QBSS Load：信道利用率统计、忙时告警 |
| `ap_mlme.c` | 970 | MLME 周期执行、帧类型分发（APMsgTypeSubst）、DFS CAC 计数 |
| `ap_mbss.c` | 841 | Multi-BSS：虚拟接口创建/移除、EHT Reconfig 状态机 |
| `ap_ch_prio.c` | 496 | 信道优先级：SpinLock 保护、静态/运行时优先级、优先信道设置 |
| `ap_ids.c` | 357 | IDS：泛洪检测、伪造检测、重放攻击检测 |
| `ap_wpa.c` | 222 | WPA：MIC 错误处理、Countermeasure、PTK Rekey 触发 |
| `ap_mbss_inf.c` | 188 | MBSS 网络接口层：open/close/Init/Remove |
| `apcli_link_cover.c` | 135 | APCLI 双频链路覆盖监控线程（桩实现） |
| `ap_wds_inf.c` | 112 | WDS 网络接口层：open/close/Init/Remove |
| `ap_sanity.c` | 30 | 空壳文件（仅包含头文件，无实现） |

### wdev_ops 注册体系

AP 模式通过 `struct wifi_dev_ops ap_wdev_ops`（定义在 `ap_data.c:5350`）统一注册所有数据路径回调：

```
TX 路径:  tx_pkt_allowed → send_data_pkt → tx_pkt_handle → {legacy_tx, frag_tx, amsdu_tx, mlme_mgmtq_tx, mlme_dataq_tx}
RX 路径:  rx_pkt_allowed → rx_pkt_foward → {ieee_802_3_data_rx, ieee_802_11_data_rx}
链路:     open/close/linkup/linkdown/conn_act/disconn_act
```

WDS 模式有独立的 `wds_wdev_ops`（`ap_wds.c:1329`），复用 AP 的 tx/rx 函数但替换 `tx_pkt_allowed` 和 `rx_pkt_foward`。

## 2. AP 接口 up/down 流程

### 2.1 AP 启动流程

**入口**：`APStartUp(pAd, pMbss, oper)`（`ap.c:1485`）

`oper` 参数支持三种粒度：
- `AP_BSS_OPER_ALL`：遍历所有 BSS，跳过 `if_up_down_state == FALSE` 的
- `AP_BSS_OPER_BY_RF`：仅启动同一信道（同 RF）的 BSS
- `AP_BSS_OPER_SINGLE`：仅启动指定 BSS

每个 BSS 的实际启动调用 `APStartUpByBss → APStartUpForMbss`。

**APStartUpForMbss（ap.c:1025）关键步骤**：

1. **SSID 合法性检查**：如果 SSID 为空或过长，自动生成 "HT_AP0" 等默认名
2. **MCast Entry 设置**：`MgmtTableSetMcastEntry` 设置组播 WCID
3. **安全初始化**：`APSecInit(pAd, wdev)` — 设置 AKM/Cipher/PMF/SAE/GTK
4. **MWDS/MAP A4 初始化**
5. **Capability IE 设置**：`ap_mlme_set_capability`
6. **WPS V2 检查**：WEP/TKIP 时关闭 WPS
7. **EDCA 参数配置**：设置 AP 和 STA 侧 EDCA
8. **信道列表构建**：`BuildChannelList`
9. **速率信息更新**：`RTMPUpdateRateInfo` + `RTMPSetPhyMode`
10. **HT/VHT/HE 速率更新**：`MlmeUpdateTxRates` / `MlmeUpdateHtTxRates`
11. **EHT/MLD 参数填充**（Wi-Fi 7）：生成 MLD MAC 地址，填充 MLD 参数
12. **BSS Info 下发**：通过 `HW_WIFISYS_LINKUP` 发送 BSSINFO 命令到 N9 FW
13. **Beacon 使能**：`UpdateBeaconHandler(..., BCN_UPDATE_IFS_UP)`
14. **Group Rekey Timer 启动**：`APStartRekeyTimer`
15. **IDS Timer 启动**（仅主 BSS）

**APInitForMain（ap.c:1605）**：仅在首次启动时执行：
- 硬件 WTBL 初始化 `ap_hw_tb_init`
- 清除 `fRTMP_ADAPTER_HALT_IN_PROGRESS` 标志
- 设置 Pre-TBTT 中断
- 启动 IDS Timer
- FT 初始化

### 2.2 AP 停止流程

**入口**：`APStop(pAd, pMbss, oper)`（`ap.c:1842`），同样支持 ALL/BY_RF/SINGLE 三种粒度。

**APStopByBss（ap.c:1676）关键步骤**：

1. 清除 `fOP_AP_STATUS_MEDIA_STATE_CONNECTED` 标志
2. **APCLI 接口下线**：同信道的 APCLI 接口先 down
3. **TWT 资源释放**
4. **禁用 Beacon**：`UpdateBeaconHandler(..., BCN_UPDATE_DISABLE_TX)`
5. **MAC 表重置**：`MacTableResetWdev` — 踢出该 wdev 的所有 STA
6. **禁用 Pre-TBTT 中断**
7. **MWDS/MAP A4 反初始化**
8. **DFS 雷达检测停止**：`WrapDfsRadarDetectStop`
9. **wdev linkdown**：`wdev_do_linkdown` → 通知 FW 释放 BSS 资源
10. **wdev close**：`wdev_do_close` → 释放 DevInfo 资源
11. **Rekey Timer 释放**
12. **Countermeasure Timer 取消**
13. **IDS Timer 停止**
14. **VOW/OCE 反初始化**

**APShutdown（ap.c:569）**：完全关闭，先 `APStop(ALL)` 再 `rtmp_ap_exit` 清理软件资源。

### 2.3 虚拟接口 open/close

**MBSS 虚拟接口**（`ap_mbss_inf.c`）：
- `mbss_virtual_if_open`：`VIRTUAL_IF_INIT` → `VIRTUAL_IF_UP` → `RT_MOD_INC_USE_COUNT` → `RTMP_OS_NETDEV_START_QUEUE`
- `mbss_virtual_if_close`：`RTMP_OS_NETDEV_STOP_QUEUE` → `VIRTUAL_IF_DOWN` → `VIRTUAL_IF_DEINIT` → `RT_MOD_DEC_USE_COUNT`

`VIRTUAL_IF_UP/DOWN` 宏内部最终调用 `APStartUp/APStop`。

**WDS 虚拟接口**（`ap_wds_inf.c`）：结构与 MBSS 相同，但使用 `wds_virtual_if_open/close`。

## 3. 数据包收发路径

### 3.1 RX 路径

**完整路径**：硬件 RX → `ap_rx_pkt_allowed` → `ap_rx_pkt_foward` → `ap_ieee_802_3_data_rx` 或 `ap_ieee_802_11_data_rx` → 内核协议栈

#### ap_rx_pkt_allowed（ap_data.c:3756）

核心入口，返回 header 长度表示允许通过，返回 FALSE 表示丢弃。

**关键逻辑**：
1. 通过 `PACInquiry(wcid)` 查找 MAC 表条目
2. **4 地址帧处理**（FrDs=1, ToDs=1）：
   - CLIENT_WDS：更新 Proxy 表
   - A4_CONN：检测 STA 漫游（TA≠SA 时删除旧条目），更新 A4 Proxy 表
   - WDS：`FindWdsEntry` 查找/创建 WDS Entry（Lazy 模式自动学习）
3. **3 地址帧处理**（FrDs=0, ToDs=1）：
   - Replay Attack 检测（IDS）
   - Class 2/3 错误检查（`ap_chk_cl2_cl3_err`）
   - `BANClass3Data` 检查（Countermeasure 期间禁止数据）
   - RADIUS MAC Auth 检查

#### ap_rx_pkt_foward（ap_data.c:4081）

决定数据包是送 OS（to_os=TRUE）还是转发到空中（to_air=TRUE）。

**转发决策矩阵**：

| 场景 | to_os | to_air | 说明 |
|------|-------|--------|------|
| 广播/组播，STA>1 | TRUE | TRUE | 同时送 OS 和空口 |
| 广播/组播，STA≤1 | TRUE | FALSE | 仅送 OS |
| 同 BSS 单播 | FALSE* | FALSE* | 默认送 OS，IsolateInterStaTraffic 时隔离 |
| 跨 BSS 单播 | TRUE* | FALSE* | IsolateInterStaTrafficBTNBSSID 时隔离 |
| A4 Proxy 目标 | FALSE | TRUE | 代理转发 |

LLDP 包总是 to_air=FALSE（仅送 OS）。

#### ap_ieee_802_3_data_rx（ap_data.c:4310）

处理 802.3 格式 RX 数据：
- 更新 `NoDataIdleCount = 0`（重置老化计数）
- 更新 RxBytes 统计
- 处理分片重组
- 调用 `ap_rx_pkt_foward` 做转发决策
- 通过 `wdev->if_dev` 上送内核

### 3.2 TX 路径

**完整路径**：内核 `hard_start_xmit` → `ap_fp_tx_pkt_allowed` / `ap_tx_pkt_allowed` → `ap_send_data_pkt` → `ap_tx_pkt_handle` → {`ap_legacy_tx`, `ap_frag_tx`, `ap_amsdu_tx`, `ap_mlme_mgmtq_tx`, `ap_mlme_dataq_tx`}

#### ap_fp_tx_pkt_allowed（ap_data.c:243）— Fast Path

快速路径版本，减少检查项以提升性能：

1. **组播/广播**：检查 `PortSecured`，使用 `wdev->tr_tb_idx` 作为 WCID
   - VLAN_GTK 支持：替换 WCID 为 VLAN 专用 BMC WCID
2. **单播**：`MacTableLookupForTx` 查找目标 STA
   - EAPOL 帧特殊处理：根据 PortSecured 决定是否清除 EAP frame
   - A4 代理查找：如果目标不在 MAC 表，查 A4 Proxy 表
   - CLIENT_WDS 代理查找
3. **StaRec 有效性检查**：如果 `sta_rec_valid == FALSE`，入 delay queue 等待
4. **Fragment 检查**：`get_frag_num` 决定分片数

#### ap_send_data_pkt（ap_data.c:887）

1. **WMM 流量检测**：`detect_wmm_traffic`
2. **IGMP Snooping**：组播包按 IGMP 组成员单播克隆
3. **省电处理**（`ap_ps_handle`）：
   - `PWR_ACTIVE`：直接入数据队列
   - `PWR_SAVE`：入 PS Queue，token 满时合并发送
4. **BA 会话触发**：`ba_ori_session_start` — 发起 Block ACK 协商

#### ap_tx_pkt_handle（ap_data.c:3372）

根据 `TxFrameType` 分发：
- `TX_LEGACY_FRAME` / `TX_BMC_FRAME` → `ap_legacy_tx`
- `TX_AMSDU_FRAME` → `ap_amsdu_tx`
- `TX_FRAG_FRAME` → `ap_frag_tx`
- `TX_MLME_MGMTQ_FRAME` → `ap_mlme_mgmtq_tx`
- `TX_MLME_DATAQ_FRAME` → `ap_mlme_dataq_tx`

**DFS 检查**：如果 `ChannelMode != CHAN_NORMAL_MODE`（CAC 期间），除 CSA Action 帧外全部丢弃。MLO 场景下可切换到其他 link 发送。

### 3.3 广播/组播

广播/组播处理要点：
1. **TX 方向**：使用 `wdev->tr_tb_idx`（BMC WCID），设置 `TX_BMC_FRAME` 类型
2. **IGMP Snooping**（`ap_send_data_pkt` 中）：启用时组播包按 IGMP 组成员单播克隆
3. **RX 方向**（`ap_rx_pkt_foward` 中）：STA>1 时同时送 OS 和空口回传
4. **HotSpot DGAF**：禁用 DGAF 时丢弃广播/组播 TX
5. **Countermeasure**：`BANClass3Data = TRUE` 时禁止所有 Class 3 数据

## 4. MLME 状态机

### 4.1 帧类型分发

`APMsgTypeSubst`（`ap_mlme.c:498`）将接收到的 802.11 帧映射到对应状态机：

| 帧子类型 | 状态机 | 消息类型 |
|----------|--------|----------|
| ASSOC_REQ | ASSOC_FSM | ASSOC_FSM_PEER_ASSOC_REQ |
| REASSOC_REQ | ASSOC_FSM | ASSOC_FSM_PEER_REASSOC_REQ |
| DISASSOC | ASSOC_FSM | ASSOC_FSM_PEER_DISASSOC_REQ |
| AUTH (Seq=1) | AUTH_FSM | AUTH_FSM_PEER_AUTH_REQ |
| AUTH (SAE Seq=2) | AUTH_FSM | AUTH_FSM_PEER_AUTH_REQ |
| AUTH (Seq=3) | AUTH_FSM | AUTH_FSM_PEER_AUTH_CONF |
| DEAUTH | AUTH_FSM | AUTH_FSM_PEER_DEAUTH |
| BEACON | SYNC_FSM | SYNC_FSM_PEER_BEACON |
| PROBE_REQ/RSP | SYNC_FSM | SYNC_FSM_PEER_PROBE_REQ/RSP |
| ACTION | ACTION_STATE_MACHINE | Category code |
| DATA (EAPOL) | WPA_STATE_MACHINE / WSC_STATE_MACHINE | WpaMsgTypeSubst / WscMsgTypeSubst |

### 4.2 认证→关联→连接→断开

**AUTH 状态机**（外部实现，在 `mlme/` 目录）：
- STA 发送 AUTH Seq=1 → AP 回复 AUTH Seq=2
- SAE 模式：STA 发送 AUTH Seq=1 (Commit) → AP 回复 AUTH Seq=2 (Commit) → STA 发送 Seq=3 (Confirm) → AP 回复 Seq=4
- 认证成功后 `Sst = SST_AUTH`

**ASSOC 状态机**：
- STA 发送 ASSOC_REQ/REASSOC_REQ → AP 验证 Capability/Rate/HT/VHT/HE IE → 回复 ASSOC_RSP
- 关联成功后 `Sst = SST_ASSOC`，调用 `MacTableInsertEntry`

**断开流程**：
- `MlmeDeAuthAction(pAd, pEntry, Reason, FALSE)` — 发送 DEAUTH 帧并删除 MAC 条目
- `APMlmeKickOutSta` — 公开接口，触发 DeAuth
- `mac_entry_delete` — 删除 MAC 条目，清理 WCID/TR Entry

### 4.3 周期维护

`APMlmePeriodicExec`（`ap_mlme.c:180`）每秒执行：
1. `MacTableMaintenance` — 老化无流量 STA（`NoDataIdleCount >= MAC_TABLE_AGEOUT_TIME`）
2. `WdsTableMaintenance` — WDS Entry 老化（Lazy 模式）
3. A4 Proxy 维护
4. `AutoChannelSelCheck` — 检查是否需要 ACS
5. `ApCliIfMonitor` / `ApCliIfUp` — APCLI 接口监控
6. DFS CAC 计数（`RDCount++`，超过 `cac_time` 后发 `DFS_CAC_END`）
7. DFS Non-Occupancy 倒计时
8. MBO BSS Termination 检查
9. FT R1KH 信息维护
10. Band Steering 心跳

### 4.4 BSS Transition Management

**MBO 支持**（`ap_mlme.c:462`）：`MboCheckBssTermination` 检查 BSS 终止定时器。

**EHT BSS Reconfig 状态机**（`ap_mbss.c:444`，Wi-Fi 7 Multi-Link）：

状态流转：
```
IDLE → COUNTDOWN → COUNTDOWN_END → BTM_DISASSOC → BTM_DISASSOC_END → BTM_TERMINATE → BTM_TERMINATE_END → IDLE
```

- `BTM_DISASSOC_STAGE`：发送 BTM Request（disassoc），标记为 TBD
- `BTM_TERMINATE_STAGE_END`：踢出所有 Legacy STA（非 MLO），`APMlmeKickOutSta`
- 通过 `RTEnqueueInternalCmd(CMDTHREAD_BSS_RECONF_SM)` 异步执行
- 支持 bypass bitmap，可跳过某些阶段

## 5. WPA3/SAE 认证

### 5.1 SAE Commit/Confirm 交换

**帧识别**（`ap_mlme.c:641`）：
- AUTH 帧的 `Alg = AUTH_MODE_SAE` 时，Seq=2 也作为 `AUTH_FSM_PEER_AUTH_REQ` 处理
- Seq=1: SAE Commit
- Seq=3: SAE Confirm

**SAE 初始化**（`ap_sec.c:408`）：
- `sae_derive_pt` — 从 PSK + SSID 派生 PT（Password Element）
- `sae_pk_init` — SAE-PK（Public Key）初始化，用于 SAE-PK 抗字典攻击
- `gen_pwe_method`：PWE（Password Element）生成方式
  - `PWE_HASH_ONLY`：H2E（Hunt-and-Peck only），6GHz 强制使用
  - `PWE_LOOP`：传统 Hunting-and-Pecking 循环

### 5.2 WPA3 与 WPA2 差异处理

**APSecInit（ap_sec.c:308）中的 6GHz 强制规则**：
- 6GHz 仅允许 OWE / WPA3PSK / WPA2 / WPA3-192BIT
- 6GHz 强制 `PWE_HASH_ONLY`（H2E）
- 6GHz 禁止 WPA3PSK Transition Mode（不混合 WPA2PSK）

**PMF 配置（APPMFInit, ap_sec.c:136）**：

| AKM 模式 | MFPC | MFPR | 说明 |
|----------|------|------|------|
| SAE only | 1 | 1 | PMF Required |
| SAE + WPA2PSK (mixed) | 1 | 0 | PMF Capable（兼容 WPA2） |
| WPA3-192BIT / OWE / DPP / WPA3 | 1 | 1 | PMF Required |
| WPA2 + CCMP + Desired_MFPC | 1 | Desired_MFPR | 可选 PMF |
| OCE enable | 1 | — | 强制 MFPC on |

**IGTK Cipher 选择**：
- WPA3-192BIT → BIP_GMAC256
- SAE + GCMP256 → BIP_GMAC256（Wi-Fi 7 workaround）
- 默认 → BIP_CMAC128

### 5.3 OWE（Opportunistic Wireless Encryption）

OWE 在 `APPMFInit` 中与 WPA3-192BIT 同等处理：MFPC=1, MFPR=1。

OWE 的 PMKID Cache 支持在 `ap_wpa.c:206` 中体现：
```c
IS_AKM_OWE(pSecConfig->AKMMap) && is_pmkid_cache_in_sec_config(pSecConfig)
```
有 PMKID Cache 时可直接跳过完整握手，重用 PMK。

### 5.4 Group Rekey

`GroupRekeyExec`（`ap_sec.c:661`）支持三种触发方式：
- `SEC_GROUP_REKEY_TIME`：定时触发（`GroupReKeyInterval` 秒）
- `SEC_GROUP_REKEY_PACKET`：包数触发（每 `GroupReKeyInterval * 1000` 包）
- `SEC_GROUP_REKEY_DISCONNECT`：STA 断开时触发

Rekey 流程：
1. 切换 `GroupKeyId`（1↔2）
2. 重新生成 GNonce → `WpaDeriveGTK`
3. PMF 模式下同时更新 IGTK（KeyIdx 4↔5）
4. BCN Protection 模式下更新 BIGTK（KeyIdx 6↔7）
5. 对每个 PTKINITDONE 的 STA 启动 2-Way Handshake（`StartFor2WayTimer`）
6. 无 STA 时直接安装 Group Key

### 5.5 MIC 错误与 Countermeasure

`HandleCounterMeasure`（`ap_wpa.c:64`）：
1. 第一次 MIC 错误：记录时间，启动 60 秒定时器
2. 60 秒内第二次 MIC 错误：
   - 更新 GTK（非 CFG80211 模式）
   - DeAuth 所有关联 STA
   - `BANClass3Data = TRUE`（禁止 Class 3 数据 60 秒）
3. 60 秒后 `CMTimerExec` 恢复正常

## 6. Multi-BSS (MBSSID)

### 6.1 虚拟接口创建

**MBSS_Init（ap_mbss.c:189）**：
1. 从 `FIRST_MBSSID=1` 开始（BSS0 是主接口）
2. 每个虚拟 BSS 调用 `mbss_create_vif`：
   - `RtmpOSNetDevCreate` 创建网络设备
   - `wdev_init` 初始化 wdev（类型 `WDEV_TYPE_AP`）
   - `wdev_ops_register` 注册 `ap_wdev_ops`
   - CFG80211 模式下创建 `wireless_dev`，设置 `NL80211_IFTYPE_AP`
   - MAP 模式下填充 Vendor IE
   - `RtmpOSNetDevAttach` 注册到 OS
3. 从主 wdev 继承 EHT/HE TX/RX stream 配置（取 min）
4. 设置 `FlgMbssInit = TRUE` 防止重复创建

### 6.2 BSSID 生成规则

- 主 BSS（BSS0）的 BSSID = `wdev->bssid` = 硬件 MAC 地址
- 虚拟 BSS 的 BSSID 在 `mbss_create_vif` 中通过 `NdisMoveMemory(&netDevHook.devAddr[0], &wdev->bssid[0], MAC_ADDR_LEN)` 设置
- EHT/MLD 模式下，每个 MBSS 生成唯一的 `multilink_mld_addr`：取 `if_addr`，设置 local bit（bit 1 of byte 0），翻转 bit 5

### 6.3 硬件 CR 控制

`ext_mbss_hw_cr_enable`（`ap_mbss.c:403`）：
- `AsicSetExtMbssEnableCR(pAd, BssId, TRUE)` — 使能 RMAC 0_1~0_15 bit
- `AsicSetMbssHwCRSetting(pAd, BssId, TRUE)` — 使能 LP timing 设置

### 6.4 每个虚拟 BSS 的独立配置

每个 `BSS_STRUCT` 包含独立的：
- `wdev.SecConfig` — 安全配置（AKM/Cipher/PMF/PSK）
- `Ssid` / `SsidLen` — SSID
- `wdev.PhyMode` — 物理模式
- `wdev.bWmmCapable` — WMM 能力
- `StaCount` — 关联 STA 数
- `IsolateInterStaTraffic` — STA 间隔离
- `HotSpotCtrl` — HotSpot 2.0 控制
- `WscControl` — WPS 控制
- `bHideSsid` — 隐藏 SSID

MBSS 数量支持 1/2/4/8/16（`MAX_MBSSID_NUM(pAd)` 取芯片能力）。

## 7. MU-MIMO/OFDMA 调度

### 7.1 架构概述

`ap_muru.c` 是 MURU（Multi-User Resource Unit）模块的**主机侧控制接口**。实际调度算法运行在 N9 FW（WiFi Offload 处理器）中，主机通过 Andes 命令下发参数。

### 7.2 命令通道

所有 MURU 命令通过 `AndesCmdMsg` 发往 N9：
```c
SET_CMD_ATTR_MCU_DEST(attr, HOST2N9);
SET_CMD_ATTR_TYPE(attr, EXT_CID);
SET_CMD_ATTR_EXT_TYPE(attr, EXT_CMD_ID_MURU_CTRL);
```

### 7.3 关键控制函数

| 函数 | 命令 | 功能 |
|------|------|------|
| `SetMuruHeSndCtrl` | `MURU_SET_HESND_CTRL` | HE Sounding 控制（触发流/间隔/RU分配/PPDU时长） |
| `SetMuruBsrpCtrl` | `MURU_SET_BSRP_CTRL` | BSRP（Buffer Status Report Poll）控制 |
| `SetMuruGlobalProtSecCtrl` | `MURU_SET_GLOBAL_PROT_SEC_CTRL` | 全局保护段参数（Exp/TxOp/Pdc/Prot/ProtRuAlloc/FixedRate/SuTx/TpPolicy） |
| `SetMuruTxDataSecCtrl` | `MURU_SET_TX_DATA_SEC_CTRL` | TX-Data 段控制（BW/MuPpduDur） |
| `SetMuruTrigDataSecCtrl` | `MURU_SET_TRIG_DATA_SEC_CTRL` | TRIG-Data 段控制（BaPolicy/GBABw/GBAMuPpduDur） |
| `SetMuruArbOpMode` | `wifi_test_muru_set_arb_op_mode` | ARB（Arbiter）操作模式 |
| `SetMuruAlgoDbgCtrl` | `MURU_SET_ALGO_DBG_CTRL` | 算法调试控制（OpMode/Enable/Period） |
| `SetMuruQoSCfg` | `MURU_SET_QOS_CFG` | DABS QoS 设置（WlanIdx/AC/DelayBound/Rate/BWReq） |
| `SetMuruSuTx` | `MURU_SET_SUTX` | 强制 SU TX |
| `SetMuru20MDynAlgo` | `MURU_SET_20M_DYN_ALGO` | 20MHz 动态算法开关 |
| `SetMuruProtFrameThr` | `MURU_SET_PROT_FRAME_THR` | 保护帧阈值 |

### 7.4 MDVT（Multi-User Device Test）参数

支持通过 iwpriv 设置 MU 调度测试参数：
- `mcs` — 固定 MCS
- `nsts` — 固定 NSTS
- `rualloc` — 固定 RU 分配
- `ullen` — UL 长度
- `startss` — 起始 SS
- `mumimospatial` — MU-MIMO 空间流数
- `fixband` — 固定频段
- `mloen` — MLO 使能控制
- `stacnt` — STA 数量
- `steprun` — 步进运行
- `recalbw` — 重新计算 BW

### 7.5 平台性能级别

```c
MURU_PLAT_PERF_LVL_0 = 0  // 低性能平台
MURU_PLAT_PERF_LVL_1 = 1  // MT7621 PCIe Gen1
MURU_PLAT_PERF_LVL_2 = 2  // MT7622 PCIe Gen2（默认）
```

## 8. IDS 入侵检测

### 8.1 检测机制

IDS（`ap_ids.c`）以 1 秒为周期（`IDS_EXEC_INTV = 1000ms`）运行 `RTMPIdsPeriodicExec`。

### 8.2 检测的攻击类型

#### 泛洪检测（Flood Detection）

7 种泛洪类型，每种有独立计数器和阈值：

| 类型 | 计数器 | 阈值字段 |
|------|--------|----------|
| Auth Flood | `RcvdAuthCount` | `AuthFloodThreshold` |
| AssocReq Flood | `RcvdAssocReqCount` | `AssocReqFloodThreshold` |
| ReassocReq Flood | `RcvdReassocReqCount` | `ReassocReqFloodThreshold` |
| ProbeReq Flood | `RcvdProbeReqCount` | `ProbeReqFloodThreshold` |
| Disassoc Flood | `RcvdDisassocCount` | `DisassocFloodThreshold` |
| Deauth Flood | `RcvdDeauthCount` | `DeauthFloodThreshold` |
| EAPReq Flood | `RcvdEapReqCount` | `EapReqFloodThreshold` |

触发条件：`FloodFrameCount > FloodFrameThreshold`（阈值 > 0 时启用）。

#### 伪造检测（Spoofed Management Detection）

`RTMPSpoofedMgmtDetection`（`ap_ids.c:200`）：
检测使用本 AP BSSID 发送管理帧的伪造行为。检测 8 种管理帧子类型：AssocRsp / ReassocRsp / ProbeRsp / Beacon / Disassoc / Auth / Deauth / Unknown。记录 RSSI 用于定位攻击源。

#### SSID 冲突检测

`RTMPConflictSsidDetection`（`ap_ids.c:271`）：检测其他 AP 使用相同 SSID 的情况。

#### 重放攻击检测

`RTMPReplayAttackDetection`（`ap_ids.c:301`）：检测 FrDs=1 的数据帧中使用本 AP BSSID 作为 Addr2 的重放攻击。

### 8.3 告警机制

- `RTMPSendWirelessEvent` 发送无线事件
- `ApLogEvent` 记录系统日志
- 每秒清除所有计数器（`RTMPClearAllIdsCounter`）
- 通过 `bWirelessEvent` 控制是否发送事件

## 9. 自动信道选择

### 9.1 状态机

`AutoChSelStateMachineInit`（`ap_autoChSel.c:3926`）定义两状态机：

```
IDLE ──(SCAN_REQ)──→ LISTEN ──(TIMEOUT)──→ LISTEN (next ch) / IDLE (done)
                         ──(RESTORE)──→ IDLE
```

支持 Partial Scan（部分扫描），扫描完一批信道后恢复到原信道继续服务。

### 9.2 扫描算法

`MTAPAutoSelectChannel`（`ap_autoChSel.c:2729`）：

1. `APAutoChannelInit` — 重置 BSS 表和信道信息
2. `AutoChSelBuildChannelList` — 根据 PhyMode/BW 构建扫描信道列表
3. 禁用所有 BSS 的 Beacon TX
4. 逐信道扫描：`wlan_operate_scan` → 等待 200ms（QLOAD 告警时 400ms） → `UpdateChannelInfo`
5. `SelectBestChannel` — 根据算法选择最佳信道
6. 恢复 Beacon TX

### 9.3 信道评分算法

`SelectBestChannel`（`ap_autoChSel.c:2612`）支持三种算法：

| 算法 | 函数 | 说明 |
|------|------|------|
| `ChannelAlgRandom` / `ChannelAlgApCnt` | `SelectClearChannelApCnt` | 基于 AP 数量 |
| `ChannelAlgCCA` / `ChannelAlgBusyTime` | `SelectClearChannelBusyTime` / `select_clear_channel_busy_time` | 基于 Busy Time |
| 默认 | 同上 | 默认使用 Busy Time |

### 9.4 Busy Time 评分详解

`SelectClearChannelBusyTime`（`ap_autoChSel.c:1844`）是核心算法：

1. **分组**：按 CentralChannel 将信道分组（同中心信道的 20MHz 子信道归为一组）
2. **组内选优**：每组中选 max_busy_time 最小的信道（优先考虑高 Priority 信道）
3. **组间排序**：按 Priority > MaxBusyTime > MinBusyTime 三级排序
4. **选择最优**：取排序后第一组的候选信道
5. **VHT80+80 特殊处理**：选择两个最优组，分别作为 Primary 和 Secondary 80MHz
6. **DFS V10 特殊处理**：记录每组最佳信道到 `DfsV10SortedACSList`
7. **回退**：如果无有效组，随机选择（跳过 SkipList 和 DFS 信道）

ACS_CTCC 模式下有额外的分组逻辑：
- 2G BW20：使用 `select_clear_channel_busy_time`
- 5G VHT80：使用 `select_clear_channel_busy_time`
- 5G VHT160：使用 `select_clear_channel_bw_160M`

### 9.5 DFS 信道处理

- `bAvoidDfsChannel = TRUE` 时跳过 DFS 信道
- DFS V10 自定义特性：支持 VHT80 ACS 列表排序，W56 AP 下电时间倒计时
- 6G PSC（Preferred Scanning Channel）支持：`SelectClearChannelForPSC6G` / `FindBestPSC6G`

### 9.6 自动触发

`AutoChannelSelCheck`（`ap_autoChSel.c:4345`）：
- 检查信道利用率阈值（`ch_util_over_thr_chk`）
- 检查 STA 数量阈值（`sta_num_over_thr_chk`）
- 满足条件时触发 ACS 重扫

## 10. WDS 和中继模式

### 10.1 WDS 模式

#### WDS 初始化

`WDS_Init`（`ap_wds.c:1361`）：
1. 从主 BSS wdev 继承 PhyMode/if_addr/bssid
2. 为每个 WDS Entry 创建网络设备
3. `wdev_init(WDEV_TYPE_WDS)` + `wdev_ops_register(&wds_wdev_ops)`
4. 继承主 wdev 的属性（`update_att_from_wdev`）
5. 设置 `PortSecured = WPA_802_1X_PORT_SECURED`

#### WDS 模式

5 种模式：Disabled / Restrict / Bridge / Repeater / Lazy

- **Lazy 模式**：自动学习，收到 4-addr 数据帧时自动创建 WDS Entry
- **非 Lazy 模式**：需要预配置 PeerWdsAddr

#### WDS Entry 管理

- `WdsEntryAlloc` — 分配空闲 WDS Entry
- `MacTableInsertWDSEntry` — 在 MAC 表中插入 WDS 条目，设置 PhyMode（支持 B/G/N/AC/AX）
- `WdsPeerBeaconProc` — 从对端 Beacon 协商 PhyMode/BW/MCS
- `WdsTableMaintenance` — 每秒老化检查（Lazy 模式，`MAC_TABLE_AGEOUT_TIME` 秒无数据则删除）
- `WDS_Remove` — 移除所有 WDS 接口

#### WDS 数据路径

TX：`wds_fp_tx_pkt_allowed` / `wds_tx_pkt_allowed` — 查找有效 WDS Entry，设置 WCID
RX：`wds_rx_foward_handle` — 直接返回 TRUE（WDS 数据直接送 OS，不再空口转发）

#### WDS 加密

`AsicUpdateWdsEncryption`（`ap_wds.c:759`）：
- 支持 WEP / TKIP / CCMP128 / CCMP256 / GCMP128 / GCMP256
- PMK 从 PSK + "Ralink" passphrase 派生
- TKIP 模式下 RxMic = TxMic（WDS 特殊处理）

### 10.2 中继模式（MAC Repeater）

#### 架构

MAC Repeater 允许 APCLI 后面的 STA 通过 APCLI 链路访问网络，使用代理 MAC 地址。

**核心数据结构**：
- `pRepeaterCliPool` — Repeater Client Entry 池
- `pRepeaterCliMapPool` — Real MAC ↔ Fake MAC 映射
- `MbssToCliLinkMap` — MBSS 到 APCLI 的链路映射

#### 初始化

`RepeaterCtrlInit`（`ap_repeater.c:278`）：
1. 分配 RepeaterCliPool 和 RepeaterCliMapPool
2. 初始化每个 Entry：`CliEnable=FALSE, CliValid=FALSE`
3. 设置 `bMACRepeaterEn = TRUE`

#### MAC 地址分配

`RepeaterAssignMacAddress`（`ap_repeater.c:826`）：
- `CASUALLY_DEFINE_MAC_ADDR` — 自定义模式
- `VENDOR_DEFINED_MAC_ADDR_OUI` — 使用预定义 OUI（0x02:0C:43 / 0x02:0C:E7 / 0x02:0A:00）
  - 选择未被 MBSS 使用的 OUI
  - 避免 Fake MAC 重复

#### TX 路径

`ReptTxPktCheckHandler`（`ap_repeater.c:568`）：
1. 查找 Real MAC → Repeater Entry
2. 如果 Entry 存在且有效：使用 `pMacEntry->wcid`
3. 如果不存在但 SA 有效：
   - 检查 APCLI 端口安全
   - 检查目标 STA 端口安全
   - `HW_ADD_REPT_ENTRY` 创建新 Repeater Entry
4. 返回值：`REPEATER_ENTRY_EXIST` / `INSERT_REPT_ENTRY` / `INSERT_REPT_ENTRY_AND_ALLOW` / `USE_CLI_LINK_INFO`

#### 链路监控

`RepeaterLinkMonitor`（`ap_repeater.c:1137`）：
- 10 秒内未 Link Up 的 Entry → 删除（SAE/OWE 30 秒）
- Link Up 后超时未断开 → 主动断开（`RepeaterDisconnectRootAP`）
- PMK Cache 更新和 SAE 实例清理

#### 链路同步

`RepeaterSyncWdevWithMainSta`（`ap_repeater.c:695`）：将主 STA wdev 的所有属性（SecConfig/PhyMode/rate/VLAN/HTPhyMode）同步到 Repeater wdev。

#### 自动重连

`RTMPRepeaterReconnectionCheck`（`ap_repeater.c:907`）：
- 23 秒间隔检查
- 如果关联 AP 丢失或 SSID 不匹配，触发 Active Scan

## 11. 信道负载监控

### 11.1 QBSS Load 测量

`QBSS_LoadInit`（`ap_qload.c:278`）：
- 检查是否有 BSS 启用 WMM 或 RRM
- `AsicSetChBusyStat(pAd, TRUE)` — 使能硬件信道忙统计
- 初始化 `QloadChanUtilBeaconInt = 5`（每 5 个 Beacon 间隔更新一次）

### 11.2 信道利用率计算

`QBSS_LoadUpdate`（`ap_qload.c:646`）：

```
ChanUtil = (QloadChanUtilTotalCcaNavTx * 255) / (BeaconInt * 1000000)
```

- `BusyTimeCcaNavTx` 来自 `OneSecMibBucket.ChannelBusyTimeCcaNavTx`
- 累计 `BeaconInt` 个周期后计算并重置
- 上限 255（饱和）

### 11.3 QBSS Load IE

`QBSS_LoadElementAppend`（`ap_qload.c:570`）生成 Element ID=11 的 IE：
- `StationCount` — 关联 STA 数
- `ChanUtil` — 信道利用率（0-255）
- `AvalAdmCap` — 可用准入容量（0x7a12 = 1 秒）

通过 `update_ap_qload_to_bcn` 定期更新 Beacon 中的 QBSS Load IE。

### 11.4 忙时告警

`QLOAD_FUNC_BUSY_TIME_ALARM` 模式：

当连续 `QloadAlarmBusyNumThreshold`（默认 10）个周期 Busy Time 超过阈值（默认 0 = 禁用）时触发告警：

`QBSS_LoadAlarm`（`ap_qload.c:114`）：
1. 如果 2.4G 且 HT_BW_40：降级到 20MHz，DeAuth 不支持 2040Coex 的 STA
2. 如果已经是 20MHz：触发信道重扫（`CMDTHREAD_CHAN_RESCAN`）
3. 告警冷却期 `QBSS_LOAD_ALARM_DURATION = 100` TBTT

### 11.5 与 ACS 的联动

ACS 扫描时如果 `QLOAD_DOES_ALARM_OCCUR(pAd)` 为真，每个信道等待时间从 200ms 增加到 400ms，以获得更准确的 Busy Time 测量。

## 12. 编译/运行时影响分析

### 12.1 编译宏依赖

| 宏 | 影响范围 | 说明 |
|----|----------|------|
| `MBSS_SUPPORT` | ap_mbss.c, ap_mbss_inf.c | Multi-BSS 功能 |
| `WDS_SUPPORT` | ap_wds.c, ap_wds_inf.c | WDS 功能 |
| `MAC_REPEATER_SUPPORT` | ap_repeater.c | MAC Repeater 功能 |
| `IDS_SUPPORT` | ap_ids.c | IDS 入侵检测 |
| `AP_QLOAD_SUPPORT` | ap_qload.c | QBSS Load 监控 |
| `DOT11_SAE_SUPPORT` | ap_sec.c, ap_wpa.c | WPA3/SAE 认证 |
| `DOT11W_PMF_SUPPORT` | ap_sec.c | PMF 保护管理帧 |
| `BCN_PROTECTION_SUPPORT` | ap_sec.c | Beacon 保护 |
| `DOT11_EHT_BE` | ap_mbss.c, ap.c, ap_data.c | Wi-Fi 7 (802.11be) |
| `DOT11_HE_AX` | ap_wds.c, ap.c | Wi-Fi 6/6E (802.11ax) |
| `CFG_SUPPORT_FALCON_MURU` | ap_muru.c | MU-MIMO/OFDMA |
| `ACS_CTCC_SUPPORT` | ap_autoChSel.c | CTCC ACS 算法 |
| `RT_CFG80211_SUPPORT` | 多文件 | CFG80211/hostapd 模式 |
| `A4_CONN` | ap_data.c, ap_repeater.c | 4 地址连接 |
| `DOT11R_FT_SUPPORT` | ap_sec.c, ap_mlme.c | Fast Transition |
| `CONFIG_MAP_SUPPORT` | 多文件 | MAP (Multi-AP) 协议 |
| `DOT11V_MBSSID_SUPPORT` | ap_data.c | 802.11v MBSSID |

### 12.2 对 TL-7DR7230 v2 的影响

- MT7988D 芯片使用 MT_MAC 和 HIF_MT 类型，MBSS HW CR 控制路径生效
- 支持 Wi-Fi 7 (BE) 模式，EHT/MLD 代码路径激活
- SAE/OWE 为 6GHz 强制要求，`APSecInit` 中的 6GHz 规则生效
- `ap_muru.c` 的 MURU 命令通过 HOST2N9 通道发送，依赖 N9 FW 支持
- DFS 相关代码（`MT_DFS_SUPPORT`）对 5GHz 信道生效

### 12.3 CFG80211 vs Legacy 模式

大量代码通过 `#ifndef RT_CFG80211_SUPPORT` 区分：
- **CFG80211 模式**：hostapd 负责 4-Way Handshake / GTK 安装 / SAE，驱动只做帧转发
- **Legacy 模式**：驱动内部完整实现 WPA 状态机 / Group Rekey / GTK 派生

## 13. 排障索引

| 症状 | 相关文件 | 关键函数/变量 | 排查建议 |
|------|----------|---------------|----------|
| STA 无法关联 | ap_mlme.c | `APMsgTypeSubst`, AUTH/ASSOC FSM | 检查 ACL (`ApCheckAccessControlList`)、BANClass3Data |
| 关联后无法通信 | ap_data.c | `ap_tx_pkt_allowed`, `tr_entry->PortSecured` | 检查 PortSecured 状态、StaRec valid |
| WPA3/SAE 认证失败 | ap_sec.c | `APSecInit`, `APPMFInit` | 检查 MFPC/MFPR 配置、PWE method、6GHz 强制规则 |
| Group Key 不更新 | ap_sec.c | `GroupRekeyExec` | 检查 `GroupReKeyMethod` / `GroupReKeyInterval` |
| MIC 错误频繁 | ap_wpa.c | `HandleCounterMeasure` | 60 秒内两次 MIC 错误会 DeAuth 所有 STA |
| WDS 链路不通 | ap_wds.c | `WdsEntryAlloc`, `MacTableInsertWDSEntry` | 检查 WDS Mode、PeerWdsAddr、PhyMode 协商 |
| Repeater Entry 无法创建 | ap_repeater.c | `ReptTxPktCheckHandler` | 检查 `RepeaterCliSize` 是否满、`RTMPRepeaterVaildMacEntry` |
| 信道质量差 | ap_autoChSel.c | `SelectClearChannelBusyTime` | 检查 chanbusytime 数据、SkipList、DFS 信道 |
| QBSS Load 值异常 | ap_qload.c | `QBSS_LoadUpdate` | 检查 `OneSecMibBucket.ChannelBusyTimeCcaNavTx`、WMM 是否启用 |
| IDS 误报 | ap_ids.c | `RTMPIdsPeriodicExec` | 检查各 FloodThreshold 设置、`bWirelessEvent` |
| MU-MIMO 不工作 | ap_muru.c | `SetMuruHeSndCtrl`, `SetMuruSuTx` | 检查 Sounding 是否启用、SuTx 是否被强制 |
| Beacon 不发送 | ap.c | `APStartUpForMbss`, `UpdateBeaconHandler` | 检查 `bAllowBeaconing`、`BCN_UPDATE_DISABLE_TX` |
| DFS CAC 超时 | ap_mlme.c | `APMlmePeriodicExec`, DFS CAC 计数 | 检查 `cac_time`、`ChannelMode`、`RDCount` |
| Channel Priority 冲突 | ap_ch_prio.c | `UpdateChannelPriority` | 检查 `CurChPrioOpOwner` 优先级比较 |
| EHT Reconfig 卡住 | ap_mbss.c | `MBSS_Reconfig_State_transition` | 检查 `reconfig_state`、`reconfig_state_bitmap_bypass` |

