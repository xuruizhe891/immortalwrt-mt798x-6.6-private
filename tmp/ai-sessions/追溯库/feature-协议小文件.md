# feature 层协议小文件 — 追溯分析

> 路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/`
> 读取时间：2026-07-11
> 来源：mt_wifi 驱动，WiFi7（mt798x）分支
> 编译开关：各模块由独立宏控制，独立编译单元

---

## 总览

| 文件名 | 路径 | 行数 | 编译宏 | 核心职责 |
|---|---|---|---|---|
| `mbss_11v.c` | `feature/mbss_11v/` | 955 | `DOT11V_MBSSID_SUPPORT` | 802.11v 多 BSSID（Tx/Non-Tx/Co-Host） |
| `mlr.c` | `feature/mlr/` | 127 | `MLR_SUPPORT` | MTK 私有 MLR（Multi-Link Reconciliation）版本协商 |
| `mwds.c` | `feature/mwds/` | 479 | `MWDS` | 4-address MWDS 桥接（AP/APClient） |
| `oce_fils.c` | `feature/oce/` | 974 | `OCE_FILS_SUPPORT` | OCE FILS Discovery + FILS 认证关联 |
| `ps.c` | `feature/ps/` | 200 | 无（默认编译） | 省电模式管理（PS-Poll / Power Save） |

这五个模块处于**同一软件层**——feature 层，每个都是一个独立的协议功能，不直接互相依赖，全部通过 `rt_config.h` 接入驱动主框架。它们与驱动核心的数据交互主要通过 `wifi_dev`、`BSS_STRUCT`、`MAC_TABLE_ENTRY` 等公共结构体完成。

---

## 1. mlr.c（127行）— MTK 私有 MLR

### 编译宏
```c
#ifdef MLR_SUPPORT
```

### 核心数据结构
- `pAd->CommonCfg.bMLREnable` — 全局开关
- `pAd->CommonCfg.MLRVersion` — MLR 版本：`MLR_MODE_MLR_V1` / `MLR_MODE_MLR_V2`
- `vendor_ie->mtk_mlr_cap` — 从 vendor IE 解析到的对端能力
- `pEntry->MlrMode` — 每个 STA 的 MLR 模式
- `MAC_TABLE_ENTRY` 中的 `MlrMode` 字段

### 功能函数

| 函数 | 作用 |
|---|---|
| `mlr_determine_version()` | 根据 AP 配置和对端 vendor IE，确定最终的 MLR 能力值，同时判断 `LOWRCPI` 状态 |
| `set_mlr_ctl()` | iwpriv 接口：设置 `bMLREnable` 0/1 |
| `set_mlr_ver()` | iwpriv 接口：设置 MLR 版本 V1 或 V2 |
| `set_mlr_force_state()` | iwpriv 调试接口：强制指定 wcid 的 MLR 状态（仅 V2 下生效），通过 `UniCmdStaRecForceMlrState()` 下发到固件 |

### 关键逻辑
- MLR 是 MediaTek 私有协议扩展，通过 vendor specific IE 协商
- V1 匹配 `MEDIATEK_TLV1_TYPE1_MLR1`，V2 匹配 `MLR1 | MLR2`
- 若 `MEDIATEK_TLV1_TYPE1_LOWRCPI` 置位，将 `*state` 置 1，表明对端处于低 RSSI 场景
- `set_mlr_force_state()` 仅当 `pEntry->Sst == SST_ASSOC` 且 `MlrMode == MLR_V2` 时有效

### 外部依赖
- `UniCmdStaRecForceMlrState()` — 驱动→固件命令
- `entry_get()` — 按 wcid 取 MAC_TABLE_ENTRY

### 层间接口
- iwpriv → `set_mlr_ctl()` / `set_mlr_ver()` / `set_mlr_force_state()`
- 关联流程 → `mlr_determine_version()`（被 vendor IE 解析流程调用）

---

## 2. ps.c（200行）— 省电管理

### 编译宏
无（无条件编译），但 `CONFIG_STA_SUPPORT` 包裹了 STA 侧代码。

### 核心数据结构
- `entry->PsMode` — `PWR_ACTIVE` / `PWR_SAVE`
- `tr_entry->PsMode` — 硬件传输表中对应的 PS 状态
- `pAd->StaCfg[0].WindowsPowerMode` — STA 端省电模式枚举
- `cap->APPSMode` — 芯片 APPS 模式（`APPS_MODE2` 表示硬件省电）

### 功能函数

| 函数 | 作用 |
|---|---|
| `RtmpCleanupPsQueue()` | 清理指定 PS 队列中的所有包，用于 STA 删除时释放缓存帧 |
| `RtmpHandleRxPsPoll()` | 处理收到的 PS-Poll 帧 — 在 `APPS_MODE2` 下直接返回（硬件处理） |
| `RtmpPsIndicate()` | STA 端更新 PS 状态：记录睡眠时间、重置 NoDataIdleCount、同步 `PsMode` |
| `RtmpPktPmBitCheck()` | 检查 STA 当前是否为省电模式（`Psm == PWR_SAVE`） |
| `RtmpPsModeChange()` | STA 端切换省电策略：CAM / Fast_PSP / Legacy_PSP / MAX_PSP，发送 Null 帧通知 AP |
| `EnqueuePsPoll()` | 发送 PS-Poll 帧（Legacy_PSP 模式下设置 PwrMgmt 位） |

### 关键逻辑
- `APPS_MODE2` 是硬件加速省电模式，此时软件侧 PS 处理直接跳过
- `RtmpPsIndicate()` 记录 `sleep_from` 时间戳用于后续统计
- STA 侧支持 4 种省电等级：CAM（持续唤醒）、Fast_PSP、Legacy_PSP、MAX_PSP
- 在 Fast/MAX/Legacy 模式下不立即设 PSM 位，而是等待 `MlmeCheckForPsmChange()` 调度
- CAM 模式下立即设 `PWR_ACTIVE`

### 外部依赖
- `RTMP_SET_PSM_BIT()` — 硬件寄存器操作
- `RTMPSendNullFrame()` — 发送 Null 帧通知 AP 省电状态变化
- `MiniportMMRequest()` — 发送管理帧

### 层间接口
- 管理帧处理 → `RtmpHandleRxPsPoll()`（收到 PS-Poll 时）
- 关联/去关联 → `RtmpCleanupPsQueue()`
- STA 省电配置 → `RtmpPsModeChange()`（iwpriv / 用户态切换时）
- 固件指示 → `RtmpPsIndicate()`（固件上报 PS 状态变化时）

---

## 3. mbss_11v.c（955行）— 802.11v Multi-BSS

### 编译宏
```c
#ifdef DOT11V_MBSSID_SUPPORT
```

### 核心概念
802.11v Multi-BSSID 将一个物理 AP 虚拟为多个 BSS，其中：
- **Tx BSS**（`MBSS_11V_T`）：Transmitted BSSID，信标帧的发送者
- **NT BSS**（`MBSS_11V_NT`）：Non-Transmitted BSSID，不单独发信标，其信息嵌入在 Tx BSS 的 Multiple BSSID IE 中
- **Co-Host BSS**（`MBSS_11V_CH`）：共存 BSS，同样作为 non-transmitted

### 核心数据结构
```c
struct mbss_11v_ctrl {
    enum mbss_11v_mode mbss_11v_enable;   // T / NT / CH / NONE
    u8 mbss_11v_t_bss_idx;                // 所属 Tx BSS 的索引
    u8 mbss_11v_grp_idx;                  // Tx 分组索引
    u8 mbss_11v_nt_idx;                   // 本 BSS 在 Multiple BSSID IE 中的 Index
    u8 mbss_11v_max_bssid_indicator;      // MaxBSSID Indicator（2^n - 1 关系）
    struct _BSS_STRUCT *mbss_11v_t_bss;   // 指向所属 Tx BSS
    LIST_HEADER mbss_11v_member;          // 该 Tx BSS 下挂的 NT/CH BSS 链表
    u8 mbss_11v_nt_bss_num;               // NT 成员计数
    u8 mbss_11v_ch_bss_num;               // CH 成员计数
    OS_SEM mbss_11v_ctrl_lock;            // 链表操作锁
};
```

### 功能函数

| 函数 | 作用 |
|---|---|
| `mbss_11v_init()` / `mbss_11v_exit()` | 初始化/销毁 11v 控制块（链表、锁、计数器） |
| `mbss_11v_add_member_bss()` / `mbss_11v_remove_member_bss()` | Tx BSS 链表管理：挂入/摘除 NT/CH BSS，更新计数器 |
| `mbss_11v_find_bss()` | 在 Tx BSS 的成员链表中查找指定 BSS |
| `mbss_11v_bssid_num_to_max_indicator()` | 将 BSS 数量转为 MaxBSSID Indicator（向上取 2 的幂减 1） |
| `mbss_11v_group_add()` / `mbss_11v_group_remove()` | BSS 加入/离开 11v 组：注册到 Tx BSS，分配 NT Index，更新 MaxBSSID Indicator |
| `mbss_11v_group_information()` | 打印所有 11v BSS 信息（调试用） |
| `mbss_11v_get_tx_wdev()` | 若当前 wdev 是 NT BSS，返回 Tx BSS 的 wdev（用于 Beacon/ProbeResp 发送） |
| `mbss_11v_tim_ie_handle()` | 在 Beacon 中嵌入 Multiple BSSID IE 后，更新每个 NT BSS 的 TIM/CAP/MLT IE 偏移 |
| `mbss_11v_set_if_addr_gen3()` | 为 Gen3（MT7915 后）芯片分配 11v MAC 地址（基于 Tx BSSID + Mask 映射） |
| `parse_mbssid_data()` / `ap_ieee_802_11_rx_bcn_dup()` | 扫描端解析 Multiple BSSID IE，为每个 NT BSS 构造虚拟 Beacon/ProbeResp 帧 |
| `gen_new_bssid()` / `gen_new_ie()` / `merge_profile()` | cfg80211 移植：IE 合并、BSSID 生成、Profile 拼接 |

### 关键逻辑

#### Tx 侧
1. `mbss_11v_group_add()` 在 BSS 启动时调用，根据 `mbss_11v_enable` 值决定角色
2. NT BSS 的 Beacon 不单独发送，而是通过 `mbss_11v_get_tx_wdev()` 获取 Tx BSS 的 wdev
3. `mbss_11v_tim_ie_handle()` 在 Beacon 构造流程中注入 Multiple BSSID IE，并回填每个 NT BSS 的 TIM/CAP 偏移，供硬件填充
4. MAC 地址分配：`mbss_11v_set_if_addr_gen3()` 对 Tx BSSID 的低 n 位（由 MaxBSSID Indicator 决定）做 `(base + idx) mod 2^n` 映射

#### Rx 侧（扫描）
5. `parse_mbssid_data()`（仅 `APCLI_CFG80211_SUPPORT` 下编译）接收 Beacon/ProbeResp，解析 Multiple BSSID IE
6. 对每个 Subelement 中的 NT BSS profile，调用 `merge_profile()` 合并跨 IE 的 profile
7. 通过 `gen_new_bssid()` 计算 NT BSS 的虚拟 BSSID，`gen_new_ie()` 合成该 BSS 的 IE
8. 最后通过 `REPORT_MGMT_FRAME_TO_MLME()` 上报伪帧，使扫描逻辑能"看到" NT BSS

### 外部依赖
- `bss_mngr_query_mbssid_ie()` — 查询硬件所需的 Multiple BSSID IE 内容
- `a4_ap_peer_enable()` / `a4_apcli_peer_enable()` — 4-地址模式接口（与 MWDS 共享）
- `MtAsicSetMbssWdevIfAddrGen2()` / `MtAsicSetMbssWdevIfAddrGen3()` — 硬件 MAC 地址设置
- cfg80211 移植的函数群：`cfg80211_find_ie()` / `cfg80211_find_elem()` / `for_each_element()` 等

### 层间接口
- AP 启动流程 → `mbss_11v_group_add()` → `mbss_11v_set_if_addr_gen3()`
- Beacon 构造流程 → `mbss_11v_get_tx_wdev()` → `mbss_11v_tim_ie_handle()`
- 扫描/MGMT Rx → `ap_ieee_802_11_rx_bcn_dup()` → `parse_mbssid_data()`
- 调试 → `mbss_11v_group_information()`（iwpriv dump）

---

## 4. mwds.c（479行）— 4-Address MWDS 桥接

### 编译宏
```c
#ifdef MWDS
```

### 核心概念
MWDS（MediaTek Wireless Distribution System）使用 4-address 帧格式在 AP 和 APClient（或 STA）之间建立桥接。AP 侧和 APClient 侧各有独立的 enable/disable 接口。

4-address 帧结构：
- A1 = 接收端
- A2 = 发送端
- A3 = 目标地址（最终目的地）
- A4 = 源地址（最终来源）

### 核心数据结构
- `wdev->bSupportMWDS` — 每个 VAP/STA 接口的 MWDS 使能标志
- `wdev->bDefaultMwdsStatus` — 默认 MWDS 状态（ioctl 设置）
- `pEntry->bSupportMWDS` — 每个对端 STA 的 MWDS 支持标志
- `pApCliEntry->MlmeAux.bSupportMWDS` — APClient 侧的 MWDS 标志

### 功能函数

| 函数 | 作用 |
|---|---|
| `MWDSEnable()` / `MWDSDisable()` | 在指定接口使能/关闭 MWDS，调用 `a4_interface_init/deinit`，触发 Beacon 更新 |
| `MWDSAPPeerEnable()` / `MWDSAPPeerDisable()` | AP 侧：为关联 STA 启用/停用 4-address 转发 |
| `MWDSAPCliPeerEnable()` / `MWDSAPCliPeerDisable()` | APClient 侧：为关联 STA 启用/停用 4-address 转发 |
| `mlo_mwds_ap_sync()` / `mlo_mwds_apcli_sync()` | MLO 场景下，将 MWDS 标志同步到所有 link entries |
| `mtk_cfg80211_set_mwds_cap()` | cfg80211 接口：设置 MWDS 能力 |
| `Set_Enable_MWDS_Proc()` / `Set_Ap_MWDS_Proc()` / `Set_ApCli_MWDS_Proc()` | iwpriv 接口 |

### 关键逻辑
1. MWDS 使能的条件：**双方都支持** — `pEntry->bSupportMWDS` 和 `wdev->bSupportMWDS` 同时为 TRUE
2. MAP 优先级高于 MWDS：若 MAP 已启用且对端是 Backhaul STA，强制关闭 MWDS
3. APClient 侧额外检查 `wps_ie_flag`：WPS 握手期间禁止 MWDS
4. MLO 场景（`DOT11_EHT_BE`）下，MWDS 状态通过 RCU 保护的 `mld_entry` 同步到所有 link
5. 底层依赖 `a4_ap_peer_enable/disable()` 和 `a4_apcli_peer_enable/disable()` 完成硬件 4-address 表项配置

### 外部依赖
- `a4_interface_init()` / `a4_interface_deinit()` — 初始化/去初始化 4-address 接口
- `a4_ap_peer_enable()` / `a4_ap_peer_disable()` — AP 侧对端 4-address 使能
- `a4_apcli_peer_enable()` / `a4_apcli_peer_disable()` — APClient 侧对端 4-address 使能
- `UpdateBeaconHandler()` — MWDS 状态变化时更新 Beacon
- `bss_mngr_mld_mwds_enable()` — MLO 场景下多 link 同步

### 层间接口
- cfg80211 → `mtk_cfg80211_set_mwds_cap()`
- iwpriv → `Set_Ap_MWDS_Proc()` / `Set_ApCli_MWDS_Proc()`
- 关联完成 → `MWDSAPPeerEnable()` / `MWDSAPCliPeerEnable()`
- 去关联 → `MWDSAPPeerDisable()` / `MWDSAPCliPeerDisable()`
- MLO link 建立 → `mlo_mwds_ap_sync()` / `mlo_mwds_apcli_sync()`

---

## 5. oce_fils.c（974行）— OCE FILS Discovery + FILS 认证

### 编译宏
```c
#ifdef OCE_FILS_SUPPORT
```

### 核心概念
- **OCE**（Optimized Connectivity Experience）：Wi-Fi Alliance 优化连接体验标准
- **FILS**（Fast Initial Link Setup）：802.11ai 快速初始链路建立
- **FILS Discovery**：AP 定期发送 FD 帧（`ACTION_FILS_DISCOVERY`），携带精简信息，帮助 STA 快速发现网络
- **FILS Authentication**：在 Auth 阶段完成密钥协商，减少握手往返次数

### 核心数据结构
- `wdev->OceCtrl` — `OCE_CTRL` 结构体，包含 FILS 相关配置
  - `FilsCacheId` — FILS Cache Identifier
  - `FilsRealmsHash` — Realm 哈希值
  - `FilsDhcpServerIp` — DHCP 服务器 IP
  - `ShortSSIDEnabled` — 是否使用 Short SSID
  - `OceCapIndication` — OCE 能力指示位图
- `pEntry->filsInfo` — `struct fils_info`，记录每个 STA 的 FILS 认证状态
  - `is_pending_auth / assoc / encrypt / decrypt` — 各阶段挂起标志
  - `pending_ie / pending_ie_len` — 挂起的 IE 数据
  - `pending_action / pending_decrypt` — 挂起的回调函数
  - `extra_ie / extra_ie_len` — 额外 IE（由用户态注入）

### 功能函数

#### FILS Discovery（Beacon/ProbeResp FD 帧构造）
| 函数 | 作用 |
|---|---|
| `build_fils_indication_element()` | 构造 FILS Indication IE（FILS 信息元素）：Cache ID、Realm Hash、FILS SK Auth 等 |
| `build_fils_discovery_rsn_info()` | 构造 FD RSN Info 子字段：Group/ Pairwise/ Mgmt 密码、AKM 套件 |
| `build_fils_discovery_info_field()` | 构造完整的 FILS Discovery Info field（短 SSID、时间戳、信标间隔、信道、RSN 等） |
| `OceSendFilsDiscoveryAction()` | 发送 FILS Discovery Action 帧（硬件卸载或软件发送） |
| `oce_build_ies()` | 在 Beacon/ProbeResp/AssocResp/ReassocResp 中注入 OCE/FILS IE |

#### FILS 认证/关联流程（用户态握手）
| 函数 | 作用 |
|---|---|
| `ap_auth_reply_at_pending_action()` | 用户态 FILS Auth 响应下发，发送 Auth 帧回复 |
| `ap_assoc_reply_at_pending_action()` | 用户态 FILS Assoc 响应下发 + post-assoc action + PTK 安装 |
| `ap_assoc_extra_ie_at_pending_action()` | 用户态注入额外 Assoc IE 回传 |
| `ap_eapol_pairwise_2_process_at_pending_action()` | 用户态 EAPOL-Key msg2 解密结果回传，拼接解密前半段 |
| `ap_eapol_pairwise_3_send_at_pending_action()` | 用户态 EAPOL-Key msg3 加密结果回传，发送 msg3 |
| `RTMPIoctlStaMlmeEvent()` | 统一 ioctl 入口：根据 `mgmt_subtype` 分发到上述函数 |
| `RTMPIoctlRsneSyncEvent()` | ioctl：RSNE 同步（hostapd → 驱动） |
| `RTMPIoctlKeyEvent()` | ioctl：FILS PTK 安装 / TSC 查询 |
| `RTMPIoctlPmkCacheEvent()` | ioctl：PMK Cache 查询/同步 |

### 关键逻辑

#### FD 帧发送
1. Beacon 构造时调用 `oce_build_ies()` → 嵌入 FILS Indication IE + Reduced Neighbor Report + ESP Element
2. `OceSendFilsDiscoveryAction()` 单独发送 FILS Discovery Action 帧（周期发送）
3. 若芯片支持帧卸载（`IS_FD_FRAME_FW_MODE`），通过 `HW_SET_FRAME_OFFLOAD()` 下发给固件定期发送；否则由软件 `MiniportMMRequest()` 发送

#### FILS 认证流程
FILS 认证是**用户态驱动的流程**（hostapd / wpa_supplicant）：
1. STA 发送 FILS Auth → 驱动挂起（`filsInfo->is_pending_auth = TRUE`）
2. 驱动将 Auth 帧通过 netlink 上传到 hostapd
3. hostapd 完成密钥计算后，通过 `RTMPIoctlStaMlmeEvent()` 下发 Auth 响应
4. 驱动调用 `ap_auth_reply_at_pending_action()` 发送 Auth 帧回复 STA
5. 关联阶段类似：AssocReq 上传 → hostapd 处理 → ioctl 下发 → `ap_assoc_reply_at_pending_action()` 发送 AssocResp + 安装 PTK

#### FILS Key 安装
- `RTMPIoctlKeyEvent()` 处理 `FILS_KEY_INSTALL_PTK` 和 `FILS_KEY_GET_TSC` 两种操作
- PTK 安装时写入 `pSecConfig->PTK`，同步 Portal 状态为 Secured

### 外部依赖
- `HW_SET_FRAME_OFFLOAD()` — 固件帧卸载
- `MiniportMMRequest()` — 管理帧发送
- `MlmeAllocateMemory()` / `MlmeFreeMemory()` — MLME 内存管理
- `ActHeaderInit()` / `MgtMacHeaderInit()` — 帧头构造
- `RTMPSearchPMKIDCacheByPmkId()` — PMK Cache 查找
- `WifiSysUpdatePortSecur()` — 安全端口状态更新

### 层间接口
- 硬件→驱动：Beacon 构造 → `oce_build_ies()` → FD IE 嵌入
- 用户态→驱动（ioctl）：
  - `RTMPIoctlStaMlmeEvent()` — Auth/Assoc/EAPOL 事件下发
  - `RTMPIoctlRsneSyncEvent()` — RSNE 同步
  - `RTMPIoctlKeyEvent()` — PTK 安装/TSC 查询
  - `RTMPIoctlPmkCacheEvent()` — PMK Cache 操作
- 驱动→固件：`HW_SET_FRAME_OFFLOAD()` 卸载 FD 帧
- 驱动→网桥：`MiniportMMRequest()` 发送管理帧

---

## 模块间关系

```
                    用户态（hostapd / wpa_supplicant）
                           │
                    ┌──────┴──────┐
                    │  rtnetlink  │
                    │   / ioctl   │
                    └──────┬──────┘
                           │
               ┌───────────┼───────────┐
               │           │           │
          oce_fils.c   mbss_11v.c   mlr.c
          (ioctl 事件)  (扫描/信标)  (vendor IE)
               │           │           │
               └───────────┼───────────┘
                           │
                    ┌──────┴──────┐
                    │  feature 层  │
                    │  公共依赖：   │
                    │ rt_config.h │
                    │ wifi_dev    │
                    │ BSS_STRUCT  │
                    │ MAC_TABLE_  │
                    │   ENTRY     │
                    └──────┬──────┘
                           │
               ┌───────────┼───────────┐
               │           │           │
            mwds.c      ps.c      公共基础设施
          (4-addr 帧)  (省电管理)  (MiniportMMRequest
                           │       a4_interface_*)
                           │
                    ┌──────┴──────┐
                    │  芯片/固件   │
                    │ (HW_SET_FRAME_OFFLOAD
                    │  UniCmdStaRecForceMlrState) │
                    └─────────────┘
```

### 直接的函数调用关系
- `mwds.c` → `mbss_11v.c`：无直接调用，但都使用 `a4_ap_peer_enable/disable()` 族
- `oce_fils.c` → `ps.c`：无直接调用
- `mlr.c` → 其他：无直接调用
- 所有模块通过 `rt_config.h` 共享 `wifi_dev` / `BSS_STRUCT` / `MAC_TABLE_ENTRY` 等公共类型

### 共享的外部模块/接口
| 公共基础设施 | 被哪些模块使用 |
|---|---|
| `MiniportMMRequest()` | `oce_fils.c`, `ps.c` |
| `a4_ap_peer_enable/disable()` | `mwds.c`, `mbss_11v.c`（被引用） |
| `UpdateBeaconHandler()` | `mwds.c`, `mbss_11v.c` |
| `MacTableLookup()` | `oce_fils.c`, `mbss_11v.c` |
| `MlmeAllocateMemory()` | `oce_fils.c` |

---

## 编译控制总结

| 宏 | 模块 | 启用方式 |
|---|---|---|
| `DOT11V_MBSSID_SUPPORT` | mbss_11v.c | kernel config |
| `MLR_SUPPORT` | mlr.c | kernel config |
| `MWDS` | mwds.c | kernel config |
| `OCE_FILS_SUPPORT` | oce_fils.c | kernel config |
| 无（默认） | ps.c | 始终编译 |
| `CONFIG_STA_SUPPORT` | ps.c（部分函数） | kernel config |
| `APCLI_CFG80211_SUPPORT` | mbss_11v.c（解析函数群） | kernel config |
| `DOT11_EHT_BE` | mwds.c + mbss_11v.c（MLO 扩展） | kernel config |
| `RT_CFG80211_SUPPORT` | mwds.c | kernel config |

---

## 各模块典型调用链路

### MBSS-11v Beacon 构造
```
UpdateBeaconHandler()
  → mbss_11v_get_tx_wdev()         // NT BSS 转向 Tx BSS 的 wdev
  → mbss_11v_tim_ie_handle()       // 注入 Multiple BSSID IE
    → bss_mngr_query_mbssid_ie()   // 查询硬件所需 IE 内容
    → 回填每个 NT BSS 的 TIM/CAP/MLT 偏移
```

### FILS Discovery 帧发送
```
OceSendFilsDiscoveryAction()
  → ActHeaderInit()                 // 构造 Action 帧头
  → build_fils_discovery_info_field()  // FD Info
    → build_fils_discovery_rsn_info()  // RSN Info 子字段
  → build_fils_indication_element()    // FILS Indication IE
  → HW_SET_FRAME_OFFLOAD() 或 MiniportMMRequest()
```

### FILS 认证（用户态驱动）
```
STA Auth 帧上传
  → netlink → hostapd 计算密钥
  → ioctl RTMPIoctlStaMlmeEvent()
    → ap_auth_reply_at_pending_action()
      → MgtMacHeaderInit() + MiniportMMRequest()  // 回复 Auth 帧
```

### MWDS AP 使能
```
关联完成
  → MWDSAPPeerEnable()
    → a4_ap_peer_enable(pAd, pEntry, A4_TYPE_MWDS)
    → 若失败，MWDSAPPeerDisable() 回滚
```

### 省电状态变化
```
固件/帧指示
  → RtmpPsIndicate()
    → 更新 entry->PsMode / sleep_from / NoDataIdleCount
  → MlmeCheckForPsmChange() 定时调度
    → RTMP_SET_PSM_BIT() / RTMPSendNullFrame()
```
