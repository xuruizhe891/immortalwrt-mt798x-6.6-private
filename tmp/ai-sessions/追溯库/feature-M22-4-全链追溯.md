# 全链追溯：oce_fils.c — MediaTek SDK FILS（快速初始链路建立）实现

## 追溯元信息

| 项目 | 值 |
|---|---|
| **文件** | `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/oce/oce_fils.c` |
| **源路径** | `package/mtk/drivers/mt_hwifi/src/mt_wifi/feature/oce/oce_fils.c` (完全一致, diff 无差异) |
| **总行数** | 974 |
| **编译守卫** | `#ifdef OCE_FILS_SUPPORT ... #endif` (第 2–974 行) |
| **构建注册** | `feature/oce/rules.mk`: `obj_feature += .../oce.o .../oce_fils.o` |
| **上游 OID 范围** | `0x0552`–`0x0555` (自定义) |
| **Kconfig 开关** | `CONFIG_MTK_WIFI7_OCE_SUPPORT` → `select` → `WFLAGS += -DOCE_SUPPORT -DOCE_FILS_SUPPORT` |

---

## 1. 条件编译分支全读

本文件使用 4 个条件编译标志，构成 **1 个文件级守卫 × 3 个函数内分支**：

### 1.1 `OCE_FILS_SUPPORT` — 文件级总闸

- **定义源**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/mk/config/config.mk:454`
  ```makefile
  ifeq ($(CONFIG_OCE_SUPPORT),y)
  WFLAGS += -DOCE_SUPPORT -DOCE_FILS_SUPPORT
  endif
  ```
- **Kconfig**: `package/mtk/drivers/mt_wifi7/config.in:546`
  ```
  config MTK_WIFI7_OCE_SUPPORT
      bool "Optimized Connectivity Experience Support"
      depends on MTK_WIFI7_MT_AP_SUPPORT
      depends on MTK_WIFI7_MBO_SUPPORT
      default y
  ```
- **当前构建**: `.config:5836` → `CONFIG_MTK_WIFI7_OCE_SUPPORT=y` → 文件**已启用**

### 1.2 `DOT1X_SUPPORT && !RT_CFG80211_SUPPORT` — 行 62

```c
#if defined(DOT1X_SUPPORT) && !defined(RT_CFG80211_SUPPORT)
    pRSN_Cap->field.PreAuth = (pSecConfig->PreAuth == TRUE) ? 1 : 0;
#endif
```
- 影响函数: `build_fils_discovery_rsn_info`
- 当前: `WFLAGS += -DRT_CFG80211_SUPPORT` (config.mk:552) → **此分支关闭** (PreAuth 字段保持 0)

### 1.3 `DOT11W_PMF_SUPPORT` — 行 65-71, 102-106

```c
#ifdef DOT11W_PMF_SUPPORT
    pRSN_Cap->field.MFPC = (pSecConfig->PmfCfg.MFPC) ? 1 : 0;
    pRSN_Cap->field.MFPR = (pSecConfig->PmfCfg.MFPR) ? 1 : 0;
#endif
```
```c
#ifdef DOT11W_PMF_SUPPORT
    FdRsnInfo.GroupMgmtCipher = FD_CIPHER_BIPCMAC128;
#else
    FdRsnInfo.GroupMgmtCipher = FD_CIPHER_NO_SELECTED;
#endif
```
- 当前: `CONFIG_DOT11W_PMF_SUPPORT=y` 由 `CONFIG_WPA3_SUPPORT` 间接使能 → **已启用**

| 条件编译标志 | 影响行 | 当前状态 | 效果 |
|---|---|---|---|
| `OCE_FILS_SUPPORT` | 1–974 | **ON** | 文件全部内容生效 |
| `DOT1X_SUPPORT && !RT_CFG80211_SUPPORT` | 62–64 | **OFF** | PreAuth 字段保持 0 |
| `DOT11W_PMF_SUPPORT` | 65–71, 102–106 | **ON** | MFPC/MFPR 写入 RSN Cap, GroupMgmtCipher=BIP |

---

## 2. 函数清单与分层

### 2.1 静态函数 (本文件内调用, 不对外暴露)

| # | 函数名 | 行号 | 角色 | 被调用者 |
|---|---|---|---|---|
| F1 | `build_fils_indication_element` | 5–49 | 构建 FILS Indication IE (ID 239) | 被 OceSendFilsDiscoveryAction、oce_build_ies 调用 |
| F2 | `build_fils_discovery_rsn_info` | 51–122 | 构建 FD RSN Info 子字段 | 被 build_fils_discovery_info_field 调用 |
| F3 | `build_fils_discovery_info_field` | 124–223 | 构建 FD Frame 主体信息字段 | 被 OceSendFilsDiscoveryAction 调用 |
| F4 | `OceSendFilsDiscoveryAction` | 225–274 | 构建并发送/卸载 FILS Discovery 管理帧 | 被 oce.c(3处)、ap.c、cmm_sanity.c 调用 |
| F5 | `oce_build_ies` | 276–297 | 组装 FILS Indication + RNR + ESP IE 到 Beacon/ProbeResp/AssocResp | 被 bcn.c、ap_mgmt_assoc.c、ap_mgmt_sync.c 调用 |
| F6 | `ap_eapol_pairwise_3_send_at_pending_action` | 300–334 | 延迟发送 EAPOL Msg3 (FILS HLP) | 被 RTMPIoctlStaMlmeEvent 调用 |
| F7 | `ap_eapol_pairwise_2_process_at_pending_action` | 336–407 | 延迟处理 EAPOL Msg2 解密结果 | 被 RTMPIoctlStaMlmeEvent 调用 |
| F8 | `ap_assoc_extra_ie_at_pending_action` | 409–439 | 返回 FILS 额外 IE 到 userspace | 被 RTMPIoctlStaMlmeEvent 调用 |
| F9 | `ap_assoc_reply_at_pending_action` | 441–554 | 延迟发送 Association Response + 安装 PTK | 被 RTMPIoctlStaMlmeEvent 调用 |
| F10 | `ap_auth_reply_at_pending_action` | 556–625 | 延迟发送 Authentication Response | 被 RTMPIoctlStaMlmeEvent 调用 |

### 2.2 非静态函数 (跨文件导出, 函数指针回调)

| # | 函数名 | 行号 | 角色 | 对外调用者 |
|---|---|---|---|---|
| F11 | `RTMPIoctlStaMlmeEvent` | 627–701 | hostapd → 内核 IOCTL 分发器 (OID 0x0552) | `ap_cfg.c:4966` |
| F12 | `RTMPIoctlRsneSyncEvent` | 703–811 | 同步 RSNE 信息到 userspace (OID 0x0554) | `ap_cfg.c:4971` |
| F13 | `RTMPIoctlKeyEvent` | 812–912 | FILS PTK 安装 / TSC 查询 (OID 0x0553) | `ap_cfg.c:4976` |
| F14 | `RTMPIoctlPmkCacheEvent` | 914–972 | PMK 缓存查询 (OID 0x0555) | `ap_cfg.c:4981` |

---

## 3. 调用链追踪

### 3.1 调用链 A: FILS Discovery 管理帧发送 (Unsolicited TX)

```
[ap.c:1306]         — AP BSS 启动时
[oce.c:57]          — OCE Non-OCE/11b 能力变化回调
[oce.c:111]         — FD 帧定时器到期
[oce.c:909]         — FD 帧 enable 命令
[cmm_sanity.c:1665] — Probe 解析时 Non-OCE 判定变化
    │
    ▼
OceSendFilsDiscoveryAction [oce_fils.c:225]
    ├── RadarChannelCheck() — DFS 信道保护 (返回则不发送)
    ├── hc_get_chip_cap() — 查询芯片能力 (有源码)
    ├── MlmeAllocateMemory() — 分配 MLME 帧缓冲区 (有源码)
    ├── ActHeaderInit() — 802.11 帧头填充 (有源码)
    ├── MakeOutgoingFrame() — 帧打包 (有源码)
    │
    ├─┬ build_fils_discovery_info_field [oce_fils.c:124] (行 258)
    │   ├── wlan_operate_get_vht_bw() / get_regulatory_class() / ...
    │   ├── MAKE_IE_TO_BUF 宏填充: ShortSSID, Timestamp, BcnInterval...
    │   ├── build_fils_discovery_rsn_info [oce_fils.c:51] (行 215)
    │   │   ├── IS_CIPHER_* / IS_AKM_* 系列宏判定
    │   │   └── MAKE_IE_TO_BUF → FD_RSN_INFO
    │   └── 条件编译: DOT11W_PMF_SUPPORT → MFPC/MFPR; DOT1X → PreAuth
    │
    ├─┬ build_fils_indication_element [oce_fils.c:5] (行 263)
    │   ├── oceCtrl->FilsRealmsHash / oceCtrl->FilsCacheId
    │   └── MAKE_IE_TO_BUF → FILS Indication IE
    │
    ├─┬ IS_FD_FRAME_FW_MODE(cap) ?            [行 265]
    │   ┌── YES ──→ HW_SET_FRAME_OFFLOAD(pAd, wdev_idx, ..., TxType=BSSINFO_UNSOLICIT_TX_FILS_DISC)
    │   │               └── hw_ctrl.h:785 声明 → 硬件控制层 → **闭源 obj**
    │   │
    │   └── NO ───→ MiniportMMRequest(pAd, QID_AC_BE, pOutBuffer, FrameLen, NULL)
    │                   └── 核心 MLME TX → **闭源 obj**
    │
    └── MlmeFreeMemory() — 释放 (有源码)
```

### 3.2 调用链 B: Beacon / ProbeResp / AssocResp IE 注入

```
[bcn.c:1391]          — Beacon 构建
[ap_mgmt_assoc.c:3156] — AssocResp 构建
[ap_mgmt_sync.c:1199]  — ProbeResp 构建
    │
    ▼
oce_build_ies [oce_fils.c:276]
    ├── build_fils_indication_element [行 284] — FILS Indication IE
    ├── build_rnr_element  [行 288-290]         — RNR IE (实现在 oce.c, 同模块)
    └── build_esp_element  [行 293]             — ESP IE (实现在 oce.c, 同模块)
```

### 3.3 调用链 C: hostapd → 内核 FILS 握手 (IOCTL 下行)

```
hostapd userspace
    │ 通过 /proc/net/wireless 或 nl80211 IOCTL 下发
    ▼
ap_cfg.c 内部 IOCTL 调度 (switch-case, 函数 ap_ioctl)
    │
    ├── OID 0x0552 → RTMPIoctlStaMlmeEvent [oce_fils.c:627]
    │   ├── copy_from_user() — 从 userspace 拷贝事件
    │   ├── MacTableLookup() — 查找 STA (有源码)
    │   │
    │   ├── SUBTYPE_AUTH ─────────→ ap_auth_reply_at_pending_action [F10]
    │   │   ├── MgtMacHeaderInit() / MakeOutgoingFrame() — 构造 Auth 帧
    │   │   └── MiniportMMRequest() — 发送 (有源码)
    │   │
    │   ├── SUBTYPE_ASSOC_REQ/REASSOC_REQ ──→ ap_assoc_reply_at_pending_action [F9]
    │   │   ├── MiniportMMRequest() — 发送 AssocResp
    │   │   ├── ap_assoc_extra_ie_at_pending_action? — 额外 IE 返回 userspace
    │   │   │   └── copy_to_user()
    │   │   ├── → filsInfo->pending_action() [函数指针回调]
    │   │   └── PTK 安装: WifiSysUpdatePortSecur() (有源码)
    │   │
    │   ├── SUBTYPE_ACTION + AUTH_OPEN ──→ ap_eapol_pairwise_2_process [F7]
    │   │   ├── 解密结果处理 / 拼接 pending_ie
    │   │   └── → filsInfo->pending_decrypt() [函数指针回调]
    │   │
    │   ├── SUBTYPE_ACTION + AUTH_KEY ──→ ap_eapol_pairwise_3_send [F6]
    │   │   └── RTMPToWirelessSta() — 发送 EAPOL Msg3 (有源码)
    │   │
    │   └── SUBTYPE_ASSOC_RSP/REASSOC_RSP ──→ ap_assoc_extra_ie_at_pending_action [F8]
    │       └── copy_to_user()
    │
    ├── OID 0x0554 → RTMPIoctlRsneSyncEvent [oce_fils.c:703]
    │   ├── copy_from_user()
    │   ├── 填充: AKMMap, CapabilityInfo, GTK, IGTK, CacheId, RSNE
    │   └── copy_to_user() — 返回同步信息给 hostapd
    │
    ├── OID 0x0553 → RTMPIoctlKeyEvent [oce_fils.c:812]
    │   ├── copy_from_user()
    │   ├── FILS_KEY_INSTALL_PTK: 拷贝 key 到 pSecConfig->PTK, 调 WpaState=PTKDONE
    │   └── FILS_KEY_GET_TSC: AsicGetTxTsc() — 读取硬件 TSC (有源码)
    │       └── copy_to_user()
    │
    └── OID 0x0555 → RTMPIoctlPmkCacheEvent [oce_fils.c:914]
        ├── copy_from_user()
        ├── RTMPSearchPMKIDCacheByPmkId() — PMKID 缓存查询 (安全层, 部分有源码)
        └── copy_to_user()
```

---

## 4. 有源码分析

### 4.1 有源码定义

MediaTek SDK 采用 **混合 C 源码 + 预编译对象** 的模式。`oce_fils.c` 本身是完全开源的 C 代码，但调用了大量在 `.h` 头文件中声明、但实现在预编译 `.o` / `.obj` 文件中的函数。

**闭源判定标准**: 函数在 `.h` 中有声明、该 `.h` 不含 inline 实现、且对应 `.c` 不在 `rules.mk` 中以源码形式编译。

### 4.2 有源码函数清单 (从本文件出发的外部调用)

| 外部函数/宏 | 头文件声明位置 | 有源码 | 说明 |
|---|---|---|---|
| `hc_get_chip_cap()` | `cmm_chip.h` | **是** | 芯片能力查询，底层 HAL |
| `HW_SET_FRAME_OFFLOAD()` | `hw_ctrl.h:785` | **是** | 帧卸载到硬件 FSM |
| `MiniportMMRequest()` | MLME 核心 | **是** | 管理帧发送 |
| `MlmeAllocateMemory()` / `MlmeFreeMemory()` | MLME 核心 | **是** | MLME 内存管理 |
| `ActHeaderInit()` / `MgtMacHeaderInit()` | 帧构建 | **是** | 802.11 帧头填充 |
| `MakeOutgoingFrame()` | 帧构建 | **是** | 帧打包工具 |
| `RTMPToWirelessSta()` | 数据路径 | **是** | 通过无线口发送数据帧 |
| `AsicGetTxTsc()` | `hw_ctrl.h` | **是** | 硬件 TK IP 序列号读取 |
| `WifiSysUpdatePortSecur()` | 安全层 | **是** | ASIC 安全信息更新 |
| `MacTableLookup()` | 管理表 | **是** | MAC 地址查表 |
| `RTMPSearchPMKIDCacheByPmkId()` | 安全层 | **是** | PMKID 缓存搜索 |
| `tr_entry_get()` | 速率/TR 表 | **是** | TR 表项获取 |
| `RTMPCancelTimer()` / `RTMPSetTimer()` | 定时器 | **是** | 内核定时器封装 |
| `os_alloc_mem()` / `os_alloc_mem_suspend()` / `os_free_mem()` | OS 抽象 | **是** | 内存分配抽象 |
| `NdisMoveMemory()` / `NdisZeroMemory()` | 工具 | **是** | 内存操作 |
| `get_regulatory_class()` | 法规 | **是** | 频谱法规查询 |
| `sec_get_cipher_key_len()` | `sec_cmm.h:691` | **部分** | 有声明，实现在安全模块 |
| `RadarChannelCheck()` | DFS | **是** | 雷达信道检测 |

### 4.3 开源边界内的唯一依赖关系

本模块 (`feature/oce/`) 内,call depth 1 的开源共模块:

| 被调用函数 | 同模块文件 | 行号 |
|---|---|---|
| `build_rnr_element()` | `oce.c` | — |
| `build_esp_element()` | `oce.c` | — |

### 4.4 架构层级示意图

```
┌─────────────────────────────────────────────────────────────────┐
│                      hostapd userspace                          │
│  (FILS Authentication, Association, EAPOL, PMK cache mgmt)     │
└──────────────────────┬──────────────────────────────────────────┘
                       │ IOCTL (OID 0x0552-0x0555)
                       ▼
┌─────────────────────────────────────────────────────────────────┐
│  ap_cfg.c — IOCTL 调度层 (开源)                                 │
└──────────────────────┬──────────────────────────────────────────┘
                       ▼
┌─────────────────────────────────────────────────────────────────┐
│  oce_fils.c — FILS 协议实现 (开源, 本文件)                       │
│                                                                 │
│  ┌─────────────┐  ┌────────────────┐  ┌──────────────────────┐  │
│  │ FD 帧构建    │  │ Beacon IE 注入  │  │ FILS 握手 IOCTL 处理  │  │
│  │ (F4, F1-3)  │  │ (F5)           │  │ (F6-F14)              │  │
│  └──────┬──────┘  └───────┬────────┘  └──────────┬───────────┘  │
└─────────┼─────────────────┼───────────────────────┼──────────────┘
          │         ┌───────┘                       │
          ▼         ▼                               ▼
┌──────────────────────┐  ┌────────────────────────────────────────┐
│  oce.c 共模块 (开源)  │  │  hw_ctrl / MLME / security 闭源层      │
│  build_rnr_element    │  │  (预编译 .obj)                        │
│  build_esp_element    │  │  HW_SET_FRAME_OFFLOAD                 │
└───────────────────────┘  │  MiniportMMRequest                   │
                           │  WifiSysUpdatePortSecur               │
                           │  AsicGetTxTsc                         │
                           │  ...                                  │
                           └────────────────────────────────────────┘
```

---

## 5. 汇总表

| 维度 | 内容 |
|---|---|
| **文件** | `oce_fils.c` (974 行) |
| **模块归属** | MediaTek OCE (Optimized Connectivity Experience) 子系统的 FILS 协议部分 |
| **核心职责** | (1) 构建 FILS Discovery 帧并卸载到硬件 / 软件发送; (2) 往 Beacon/ProbeResp/AssocResp 注入 FILS Indication + RNR + ESP IE; (3) 处理 hostapd 通过 IOCTL 下发的 FILS 握手事件(Auth/Assoc/EAPOL/Key/PMK) |
| **对外 API** (4 个) | `RTMPIoctlStaMlmeEvent`, `RTMPIoctlRsneSyncEvent`, `RTMPIoctlKeyEvent`, `RTMPIoctlPmkCacheEvent` |
| **内部静态函数** | 10 个 (F1–F10) |
| **条件编译分支** | `OCE_FILS_SUPPORT`(总闸), `DOT1X_SUPPORT`(PreAuth), `DOT11W_PMF_SUPPORT`(MFPC/MFPR) |
| **开源内容** | 全部 974 行 C 源码开放 (含 Makefile 中作为 `obj_feature` 源码编译) |
| **有源码调用** | ~15 个函数 — 硬件控制层(HW_SET_FRAME_OFFLOAD)、MLME 帧发送(MiniportMMRequest)、安全层(WifiSysUpdatePortSecur)、OS 抽象层 |
| **同模块依赖** | `oce.c` 中的 `build_rnr_element()` 和 `build_esp_element()` |
| **上游 IOCTL 接口** | `OID_802_DOT1X_MLME_EVENT`(0x0552), `OID_802_DOT1X_KEY_EVENT`(0x0553), `OID_802_DOT1X_RSNE_SYNC`(0x0554), `OID_802_DOT1X_PMK_CACHE_EVENT`(0x0555) |
| **Kconfig 开关** | `CONFIG_MTK_WIFI7_OCE_SUPPORT` (依赖 `MT_AP_SUPPORT` + `MBO_SUPPORT`) |
| **编译使能** | `.config:5836` → `y` → `WFLAGS += -DOCE_SUPPORT -DOCE_FILS_SUPPORT` |
| **数据传输模式** | FW 卸载模式 (`IS_FD_FRAME_FW_MODE`) → `HW_SET_FRAME_OFFLOAD`; SW 模式 → `MiniportMMRequest` |
| **mt_hwifi 版本** | 与 mt_wifi7 版本完全一致 (diff 无差异) |
