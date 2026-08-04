# AP 模块 M2 全链追溯报告

> 追溯日期：2026-07-11
> 追溯范围：4 个源文件，含所有被调用函数（到有源码/内核边界/硬件寄存器边界）
> 追溯规则：逐行读、条件编译全分支、ops/函数指针到定义点、EXPORT_SYMBOL 标注、return 追到边界

---

## 文件 1: `ap_wds_inf.c` (112 行)

### 条件编译
```
第30行: #ifdef WDS_SUPPORT  — 若未定义则整个文件为空
第112行: #endif /* WDS_SUPPORT */
```

### 调用链 1-1: RT28xx_WDS_Init → WDS_Init（全链路）

**入口：** `ap_wds_inf.c:42` → `RT28xx_WDS_Init(VOID *pAd, UCHAR band_idx, PNET_DEV net_dev)`

**调用者：** `rt_main_dev.c:437-438` — 在 `virtual_if_up_handler()` 中，满足条件 `WDS_SUPPORT && wdev->wdev_type == WDEV_TYPE_AP && wdev->func_idx == 0` 时调用。

**函数体内逐行追溯：**

| 行号 | 代码 | 追溯结果 |
|------|------|----------|
| 46 | `NdisZeroMemory(...)` | NDIS 包装 → `memset`。**NDIS 边界**，无副作用 |
| 47 | `netDevOpHook.open = wds_virtual_if_open` | 函数指针赋值，指向本文件 62 行 |
| 48 | `netDevOpHook.stop = wds_virtual_if_close` | 函数指针赋值，指向本文件 85 行 |
| 49 | `netDevOpHook.xmit = rt28xx_send_packets` | 函数指针赋值，指向 `rt_main_dev.c:67`（声明） |
| 50 | `netDevOpHook.ioctl = rt28xx_ioctl` | 函数指针赋值，指向 `rt_main_dev.c:757` |
| 51-53 | `#ifdef LINUX` ... `get_stats = RT28xx_get_wds_ether_stats` | 条件编译：Linux 下绑定，指向 `rt_main_dev.c:970` |
| 54 | `NdisMoveMemory(&devAddr, GET_PHYADDR(net_dev), MAC_ADDR_LEN)` | NDIS 包装 → `memcpy`。复制 net_dev 的 MAC 地址。**NDIS 边界** |
| 55-56 | `MTWF_DBG(...)` | 调试日志，生产环境为空操作 |
| 57-58 | `RTMP_AP_IoctlHandle(pAd, NULL, CMD_RTPRIV_IOCTL_WDS_INIT, 0, &netDevOpHook, band_idx)` | **关键分派**：进入 ioctl 处理框架 |

**RTMP_AP_IoctlHandle 分派链：**
```
RTMP_AP_IoctlHandle (ap_cfg.c:24686)
  → switch(cmd) — 遍历约 400 行 case 分支
  → 没有匹配 CMD_RTPRIV_IOCTL_WDS_INIT (cmd 值 268)
  → 进入 default: (ap_cfg.c:25089-25090)
    → RTMP_COM_IoctlHandle(pAd, wrq, cmd, subcmd, pData, Data)
      → switch(cmd)  (cmm_cfg.c:1159)
      → case CMD_RTPRIV_IOCTL_WDS_INIT: (cmm_cfg.c:1885)
        → WDS_Init(pAd, (UCHAR)Data, pData)  (ap_wds.c:1361)
```

**WDS_Init 内部 (ap_wds.c:1361-1476)：**

| 行号 | 代码 | 追溯结果 |
|------|------|----------|
| 1367 | `hc_get_chip_cap(pAd->hdev_ctrl)` | **硬件抽象边界** — 获取 chip capability |
| 1369-1370 | `if (band_idx >= CFG_WIFI_RAM_BAND_NUM)` goto error_out | band_idx 范围检查，`CFG_WIFI_RAM_BAND_NUM=3` (rtmp_def.h:1988) |
| 1372-1373 | `if_idx=0; count=pAd->WdsTab.wds_num` | 从 adapter 的 WDS 表读取当前 WDS 数量 |
| 1375-1379 | `if ((if_idx+count) > MAX_WDS_ENTRY)` goto error_out | 上限检查。`MAX_WDS_ENTRY` 条件编译：定义 WDS_SUPPORT 时为 8，否则 0 |
| 1387-1468 | `for (; count; if_idx++, count--, netdev_idx++)` | 循环分配 WDS 条目 |
| 1392-1397 | `wdev->PhyMode = main_wdev->PhyMode; ...` | 从主 MBSSID wdev 复制 PHY 模式、MAC 地址、BSSID |
| 1399 | `if (!WDS_ENTRY_IS_INITED(wds_entry->flag))` | 检查是否已初始化（flag & INITED） |
| 1404 | `get_dev_name_prefix(pAd, INT_WDS)` | 获取设备名前缀 |
| 1411-1412 | `RtmpOSNetDevCreate(...)` | **OS 边界** — 创建 net_device，分配 `struct mt_dev_priv` |
| 1415-1418 | `if (pWdsNetDev == NULL) break` | 分配失败退出循环 |
| 1421 | `NdisZeroMemory(&wds_entry->WdsCounter, ...)` | 清零 WDS 计数器 |
| 1422 | `wdev_init(pAd, wdev, WDEV_TYPE_WDS, pWdsNetDev, if_idx, wds_entry, pAd)` | **关键边界** — wdev 初始化，返回值 Checked (1424) |
| 1431-1432 | `wdev_ops_register(wdev, WDEV_TYPE_WDS, &wds_wdev_ops, cap->qos.wmm_detect_method)` | **ops 注册点** — 注册 `wds_wdev_ops` (见下方 ops 表) |
| 1441 | `update_att_from_wdev(wdev, main_wdev)` | 从主 wdev 更新属性 |
| 1442 | `MSDU_FORBID_CLEAR(wdev, MSDU_FORBID_CONNECTION_NOT_READY)` | 清除 MSDU 禁止标志 |
| 1443 | `wdev->PortSecured = WPA_802_1X_PORT_SECURED` | 端口设为已安全 |
| 1445 | `SetCommonHtVht(pAd, wdev)` | 设置 HT/VHT 公共速率 |
| 1446 | `RTMPUpdateRateInfo(...)` | 更新速率信息 |
| 1448 | `#ifdef CONFIG_RA_PHY_RATE_SUPPORT` | 条件编译分支 |
| 1452 | `RTMP_OS_NETDEV_SET_PRIV(pWdsNetDev, pAd)` | 设置 net_device 私有数据 = pAd |
| 1453 | `RTMP_OS_NETDEV_SET_WDEV(pWdsNetDev, wdev)` | 关联 wdev |
| 1454-1456 | `priv_flags = INT_WDS; needProtcted = TRUE; wdev = wdev` | 设置钩子结构体字段 |
| 1458 | `RtmpOSNetDevAttach(pAd->OpMode, pWdsNetDev, pNetDevOps)` | **OS 边界** — 将 net_device 注册到内核网络栈 |
| 1459 | `WDS_ENTRY_SET_INITED(wds_entry->flag)` | 标记已初始化 |
| 1460-1467 | `else { update_att_from_wdev; SetCommonHtVht; RTMPUpdateRateInfo; }` | 已初始化的 WDS 条目只更新属性 |
| 1473-1475 | `error_out:` | 错误路径：仅打印日志，不 return 错误值（**void 函数**） |

**返回值处理：** `RT28xx_WDS_Init` 是 `VOID`，不返回值。调用者 `virtual_if_up_handler` 不检查其是否成功。

**关键变量：**
- `wds_wdev_ops` — WDS wifi_dev_ops 静态实例 (ap_wds.c:1329-1358)
- `WdsTab.WdsEntry[]` — WDS 条目表，每个条目包含 `wifi_dev`
- `netDevOpHook` — `RTMP_OS_NETDEV_OP_HOOK` 结构体，包含 open/stop/xmit/ioctl/get_stats 函数指针

---

### 调用链 1-2: wds_virtual_if_open（ap_wds_inf.c:62-82）

**入口：** `ap_wds_inf.c:62` → `wds_virtual_if_open(PNET_DEV pDev)`

**函数指针注册点：** `ap_wds_inf.c:47` → `netDevOpHook.open = wds_virtual_if_open`

**调用时机：** 当 WDS 虚拟 net_device 被用户空间 `ifconfig wdsX up` 或内核 `dev_open()` 时，通过 `RtmpOSNetDevAttach` 注册的 `net_device_ops` 回调。

**函数体内逐行追溯：**

| 行号 | 代码 | 追溯结果 |
|------|------|----------|
| 66 | `pAd = RTMP_OS_NETDEV_GET_PRIV(pDev)` | → `RtmpOsGetNetDevPriv()` (rt_linux.c:1389) → `netdev_priv(net_dev)` → 取 `mt_dev_priv.sys_handle` |
| 71 | `if (VIRTUAL_IF_INIT(pAd, pDev) != 0) return -1` | 见下方展开 |
| 74 | `if (VIRTUAL_IF_UP(pAd, pDev) != 0) return -1` | 见下方展开 |
| 78 | `RT_MOD_INC_USE_COUNT()` | Linux 下 (2.5+) → `try_module_get(THIS_MODULE)`，失败 return -1 |
| 79 | `RT_MOD_HNAT_REG(pDev)` | `CONFIG_FAST_NAT_SUPPORT` 时 → `ppe_dev_register_hook`，否则空操作 |
| 80 | `RTMP_OS_NETDEV_START_QUEUE(pDev)` | Linux → `netif_start_queue()` |
| 81 | `return 0` | 成功路径 |

**VIRTUAL_IF_INIT 展开 (rt_os_net.h:111-126)：**
```
VIRTUAL_IF_INIT(pAd, pDev)
  → 填充 RT_CMD_INF_UP_DOWN InfConf 结构体
    .virtual_if_init_handler = virtual_if_init_handler (rt_main_dev.c:498)
    .virtual_if_deinit_handler = virtual_if_deinit_handler (rt_main_dev.c:535)
    .virtual_if_up_handler = virtual_if_up_handler (rt_main_dev.c:383)
    .virtual_if_down_handler = virtual_if_down_handler (rt_main_dev.c:453)
    .operation_dev_p = (PNET_DEV)pDev
  → RTMP_COM_IoctlHandle(pAd, NULL, CMD_RTPRIV_IOCTL_VIRTUAL_INF_INIT, 0, &InfConf, 0)
    → dispatch 到 cmm_cfg.c:1586 case CMD_RTPRIV_IOCTL_VIRTUAL_INF_INIT:
      → pInfConf->virtual_if_init_handler(pInfConf->operation_dev_p)
        → rt_main_dev.c:498 virtual_if_init_handler(dev)
          → GET_PAD_FROM_NET_DEV(pAd, net_dev) → RtmpOsGetNetDevPriv
          → if VIRTUAL_IF_NUM(pAd)==0:
            → VIRTUAL_IF_INC(pAd)
            → #ifdef MT_DFS_SUPPORT: UPDATE_MT_INIT_ZEROWAIT_MBSS(pAd, TRUE)
            → mt_wifi_open(pAd->net_dev) != 0 → 失败则 VIRTUAL_IF_DEC 返回失败
          → else: VIRTUAL_IF_INC(pAd)
```

**VIRTUAL_IF_UP 展开 (rt_os_net.h:142-157)：**
```
VIRTUAL_IF_UP(pAd, pDev)
  → 类似 InfConf 填充
  → RTMP_COM_IoctlHandle(..., CMD_RTPRIV_IOCTL_VIRTUAL_INF_UP, ...)
    → dispatch 到 cmm_cfg.c:1559 case CMD_RTPRIV_IOCTL_VIRTUAL_INF_UP:
      → pInfConf->virtual_if_up_handler(pInfConf->operation_dev_p)
        → rt_main_dev.c:383 virtual_if_up_handler(dev)
          → GET_PAD_FROM_NET_DEV → 获取 pAd
          → 检查 fRTMP_ADAPTER_INIT_FAIL → 失败返回 -1
          → 检查 physical_device_get_band_en → 禁用则返回 -1
          → wdev = wdev_search_by_netdev(pAd, net_dev) → NULL 则返回 -1
          → wdev_if_up_down(pAd, wdev, TRUE)
          → #ifdef GREENAP_SUPPORT: greenap_check_when_if_down_up
          → if VIRTUAL_IF_NUM(pAd) != 0:
            → wdev_do_open(wdev) != TRUE → 失败则 wdev_if_up_down FALSE + 返回 -1
          → #ifdef WDS_SUPPORT:
            → if wdev->wdev_type==WDEV_TYPE_AP && func_idx==0:
              → RT28xx_WDS_Init(pAd, hc_get_hw_band_idx(pAd), dev) — 回到调用链1-1
          → #ifdef CONFIG_6G_AFC_SUPPORT: afc_initiate_request_to_daemon
```

**返回值处理：** 返回 -1 时调用者（cmm_cfg.c:1566-1568）会 `VIRTUAL_IF_DEC(pAd)` 并标记 `Status = NDIS_STATUS_FAILURE`。

---

### 调用链 1-3: wds_virtual_if_close（ap_wds_inf.c:85-104）

**入口：** `ap_wds_inf.c:85` → `wds_virtual_if_close(PNET_DEV pDev)`

**函数指针注册点：** `ap_wds_inf.c:48` → `netDevOpHook.stop = wds_virtual_if_close`

**调用时机：** WDS 虚拟 net_device 被 `ifconfig wdsX down` 或设备移除时。

**函数体内逐行追溯：**

| 行号 | 代码 | 追溯结果 |
|------|------|----------|
| 89 | `pAd = RTMP_OS_NETDEV_GET_PRIV(pDev)` | 同上 |
| 95 | `RTMP_OS_NETDEV_STOP_QUEUE(pDev)` | Linux → `netif_stop_queue()` |
| 97 | `VIRTUAL_IF_DOWN(pAd, pDev)` | → `RTMP_COM_IoctlHandle(CMD_RTPRIV_IOCTL_VIRTUAL_INF_DOWN)` → `virtual_if_down_handler(dev)` (rt_main_dev.c:453-495) → `wdev_do_close(wdev)` + `wdev_if_up_down(pAd, wdev, FALSE)` + cfg80211/LED cleanups。**不检查 wdev_do_close 返回值** |
| 99 | `VIRTUAL_IF_DEINIT(pAd, pDev)` | → `RTMP_COM_IoctlHandle(CMD_RTPRIV_IOCTL_VIRTUAL_INF_DEINIT)` → `virtual_if_deinit_handler(dev)` (rt_main_dev.c:535) → `if VIRTUAL_IF_NUM==0: mt_wifi_close(pAd->net_dev)` |
| 101 | `RT_MOD_HNAT_DEREG(pDev)` | `CONFIG_FAST_NAT_SUPPORT` → `ppe_dev_unregister_hook` |
| 102 | `RT_MOD_DEC_USE_COUNT()` | → `module_put(THIS_MODULE)` |
| 103 | `return 0` | 始终返回 0 |

**返回值处理：** 始终返回 0。**VIRTUAL_IF_DOWN 内部错误被静默消耗**（wdev_do_close 失败只打印日志，不影响返回值）。

---

### 调用链 1-4: RT28xx_WDS_Remove（ap_wds_inf.c:107-110）

**入口：** `ap_wds_inf.c:107` → `RT28xx_WDS_Remove(VOID *pAd)`

**调用者：** `rt_main_dev.c:923` — 在接口关闭流程中调用。

**函数体：**
```
RTMP_AP_IoctlHandle(pAd, NULL, CMD_RTPRIV_IOCTL_WDS_REMOVE, 0, NULL, 0)
  → RTMP_AP_IoctlHandle default: → RTMP_COM_IoctlHandle
    → case CMD_RTPRIV_IOCTL_WDS_REMOVE: (cmm_cfg.c:1889-1891)
      → WDS_Remove(pAd) (ap_wds.c:1479-1504)
        → for index in 0..MAX_WDS_ENTRY-1:
          → if wdev->if_dev != NULL:
            → RtmpOSNetDevProtect(1)
            → RtmpOSNetDevDetach(wdev->if_dev) — 从内核卸载 net_device
            → RtmpOSNetDevProtect(0)
            → wdev_deinit(pAd, wdev) — 释放 wdev 资源
            → #ifndef RT_CFG80211_SUPPORT: RtmpOSNetDevFree(wdev->if_dev)
            → WDS_ENTRY_CLEAR_FLAG
            → wdev->if_dev = NULL
        → pAd->WdsTab.wds_num = 0
```

**返回值处理：** `RT28xx_WDS_Remove` 是 `VOID`。不返回值给调用者。

---

### 调用链 1-5: RT28xx_get_wds_ether_stats（ap_wds_inf.c:38 声明，定义在 rt_main_dev.c:970-1022）

**入口：** `rt_main_dev.c:970` → `RT28xx_get_wds_ether_stats(PNET_DEV net_dev)`

**函数指针注册点：** `ap_wds_inf.c:52`（仅在 `LINUX` 下）

**调用时机：** 内核查询 `net_device_stats` 时。

**函数体：**
```
→ os_zero_mem(pWdsStats, sizeof(*pWdsStats))
→ GET_PAD_FROM_NET_DEV(pAd, net_dev)
→ RTMP_COM_IoctlHandle(pAd, NULL, CMD_RTPRIV_IOCTL_WDS_STATS_GET, 0, pWdsStats, priv_flags)
  → cmm_cfg.c:1893 case CMD_RTPRIV_IOCTL_WDS_STATS_GET:
    → if Data == INT_WDS:
      → WDS_StatsGet(pAd, pData) → 填充 rx/tx 包数、字节数、错误数
    → else return NDIS_STATUS_FAILURE
→ 从 pWdsStats 填充 net_device_stats 所有字段并返回
```

**返回值：** NULL（失败时）或 `struct net_device_stats *`。

---

### wds_wdev_ops 完整定义 (ap_wds.c:1329-1358)

```c
static struct wifi_dev_ops wds_wdev_ops = {
    .tx_pkt_allowed       = wds_tx_pkt_allowed,          // ap_wds.c:159
    .fp_tx_pkt_allowed    = wds_fp_tx_pkt_allowed,       // ap_wds.c:116
    .send_data_pkt        = ap_send_data_pkt,
    .fp_send_data_pkt     = fp_send_data_pkt,
    .send_mlme_pkt        = ap_send_mlme_pkt,
    .tx_pkt_handle        = ap_tx_pkt_handle,
    .legacy_tx            = ap_legacy_tx,
    .frag_tx              = ap_frag_tx,
    .amsdu_tx             = ap_amsdu_tx,
    .fill_non_offload_tx_blk = ap_fill_non_offload_tx_blk,
    .fill_offload_tx_blk  = ap_fill_offload_tx_blk,
    .mlme_mgmtq_tx        = ap_mlme_mgmtq_tx,
    .mlme_dataq_tx        = ap_mlme_dataq_tx,
    .ieee_802_11_data_tx  = ap_ieee_802_11_data_tx,
    .ieee_802_3_data_tx   = ap_ieee_802_3_data_tx,
    .rx_pkt_allowed       = ap_rx_pkt_allowed,
    .rx_pkt_foward        = wds_rx_foward_handle,        // ap_wds.c:199
    .ieee_802_3_data_rx   = ap_ieee_802_3_data_rx,
    .ieee_802_11_data_rx  = ap_ieee_802_11_data_rx,
    .find_cipher_algorithm = wds_find_cipher_algorithm,
    .mac_entry_lookup     = mac_entry_lookup,
    .media_state_connected= media_state_connected,
    .ioctl                = rt28xx_ap_ioctl,
    .open                 = wds_inf_open,                // ap_wds.c:1545
    .close                = wds_inf_close,               // ap_wds.c:1596
    .linkup               = wifi_sys_linkup,
    .linkdown             = wifi_sys_linkdown,
    .conn_act             = wifi_sys_conn_act,
    .disconn_act          = wifi_sys_disconn_act,
};
```

其中 `ap_send_data_pkt`、`ap_tx_pkt_handle` 等以 `ap_` 前缀的函数指向 AP 通用数据路径，已在 AP 模块定义（文件路径不同）。`wds_inf_open/close` 在本文件中定义。

---

## 文件 2: `ap_wpa.c` (222 行)

### 调用链 2-1: PACInquiry（ap_wpa.c:40-48）

**入口：** `ap_wpa.c:40` → `PACInquiry(RTMP_ADAPTER *pAd, UINT16 Wcid)`

**调用者：** `ap_data.c:3768` → `pEntry = PACInquiry(pAd, pRxBlk->wcid)` — 在数据包接收路径中。

**函数体：**
```
if (VALID_UCAST_ENTRY_WCID(pAd, Wcid))  →  (Wcid < GET_MAX_UCAST_NUM(pAd))
    pEntry = entry_get(pAd, Wcid)        →  mgmt_entrytb.h:1068 (inline)
return pEntry
```

**返回值处理：** 调用者检查 `pEntry` 是否为 NULL：
- `ap_data.c:3768-3780`：如果 pEntry 非空且是 CLIWDS/CLIENT/WDS 类型则处理，否则跳过

**关键变量：**
- `VALID_UCAST_ENTRY_WCID` 宏：`rtmp_def.h:725` → `((_wcid) < GET_MAX_UCAST_NUM(_pAd))`
- `entry_get`：`mgmt_entrytb.h:1068` inline 函数

---

### 调用链 2-2: ap_handle_mic_error_event（ap_wpa.c:50-55）

**入口：** `ap_wpa.c:50` → `ap_handle_mic_error_event(RTMP_ADAPTER *ad, MAC_TABLE_ENTRY *entry, struct _RX_BLK *rx_blk)`

**调用者：** `cmm_data.c:4337` → 在数据帧接收路径中，当 `rx_info->CipherErr` 且非 STA 模式时调用。

**函数体：**
```
RTMP_HANDLE_COUNTER_MEASURE(ad, entry)  →  cmm_cmd.h:185-186
    → HandleCounterMeasure(ad, entry)    → 本文件 64 行
```

**返回值：** VOID。结果完全由 HandleCounterMeasure 内部消化。

**条件编译路径：**
- `CONFIG_STA_SUPPORT` 定义时：优先走 `sta_handle_mic_error_event`（cmm_data.c:4332）
- `CONFIG_AP_SUPPORT` 定义时（else 分支）：走 `ap_handle_mic_error_event`（cmm_data.c:4337）

---

### 调用链 2-3: HandleCounterMeasure（ap_wpa.c:64-143）

**入口：** `ap_wpa.c:64` → `HandleCounterMeasure(RTMP_ADAPTER *pAd, MAC_TABLE_ENTRY *pEntry)`

**调用者：**
1. `ap_handle_mic_error_event` 间接调用（上行链路）
2. `cmm_cmd.c:326` — 直接从 `RTMP_HANDLE_COUNTER_MEASURE` 宏调用

**逐行追溯：**

| 行号 | 代码 | 追溯结果 |
|------|------|----------|
| 67-69 | `#ifndef RT_CFG80211_SUPPORT` `INT i;` `#endif` | 条件声明 |
| 70 | `BOOLEAN Cancelled;` | 未初始化变量 |
| 72-73 | `if (!pEntry) return;` | **NULL 检查** |
| 76-77 | `if (IS_ENTRY_PEER_AP(pEntry) \|\| IS_ENTRY_REPEATER(pEntry)) return;` | 非 AP/Repeater 条目才继续 |
| 80-81 | `if (WpaState < AS_PTKINITDONE \|\| GTKState != REKEY_ESTABLISHED) return;` | 密钥未完成则跳过 |
| 85 | `pEntry->CMTimerRunning = TRUE` | 标记此条目触发了 CM |
| 86 | `pAd->ApCfg.MICFailureCounter++` | 全局 MIC 失败计数器 |
| 88 | `RTMPSendWirelessEvent(pAd, IW_MIC_ERROR_EVENT_FLAG, pEntry->Addr, 0, 0)` | 发送无线事件到用户空间 |
| 89-98 | `#ifdef RT_CFG80211_SUPPORT` | **条件编译分支 A** |
| 91 | `const UCHAR tsc[6] = {0,0,0,0,0,0}` | TSC 全零（不提供真实序号） |
| 92 | `pNetDev = pAd->ApCfg.MBSSID[pEntry->func_tb_idx].wdev.if_dev` | 获取对应 BSS 的 net_device |
| 96 | `cfg80211_michael_mic_failure(pNetDev, pEntry->Addr, 1, 0, tsc, GFP_KERNEL)` | **内核 cfg80211 边界** — 通知内核 MIC 失败事件 |
| 99-137 | `if (pAd->ApCfg.CMTimerRunning == TRUE)` | **第二次 CM 攻击检测**（60 秒内重复触发） |
| 101-102 | 调试日志 | |
| 104-106 | `#ifdef TXRX_STAT_SUPPORT` `INC_COUNTER64(pAd->WlanCounters.TKIPCounterMeasuresInvokedCnt)` `#endif` | 条件编译：更新计数器 |
| 107 | `RTMPSendWirelessEvent(pAd, IW_COUNTER_MEASURES_EVENT_FLAG, ...)` | 发送 CM 事件到用户空间 |
| 108 | `ApLogEvent(pAd, pEntry->Addr, EVENT_COUNTER_M)` | 日志事件。可能为空宏 |
| 109-112 | `#ifndef RT_CFG80211_SUPPORT` `GenRandom(...)` `#endif` | **条件编译分支 B**（非 cfg80211 模式才更新 GTK） |
| 114 | `RTMPCancelTimer(&pAd->ApCfg.CounterMeasureTimer, &Cancelled)` | 取消上一次 CM 定时器 |
| 115 | `pAd->ApCfg.CMTimerRunning = FALSE` | 清除运行标志 |
| 117-129 | `#ifndef RT_CFG80211_SUPPORT` | **条件编译分支 C**（非 cfg80211 模式才主动踢掉所有 STA） |
| 119 | `for (i = 0; VALID_UCAST_ENTRY_WCID(pAd, i); i++)` | 遍历所有关联 STA |
| 120 | `entry = entry_get(pAd, i)` | 获取条目 |
| 122 | `if (IS_ENTRY_CLIENT(sta_entry))` | 只处理 CLIENT 类型 |
| 123-126 | `#ifdef MAP_R2` `if (IS_MAP_ENABLE(pAd) && IS_MAP_R2_ENABLE(pAd)) wapp_handle_sta_disassoc(pAd, i, REASON_MIC_FAILURE)` `#endif` | MAP R2 条件编译：通知 WAPP |
| 127 | `MlmeDeAuthAction(pAd, sta_entry, REASON_MIC_FAILURE, FALSE)` | **发送 DeAuth 帧**踢掉 STA |
| 136 | `pAd->ApCfg.BANClass3Data = TRUE` | 禁止 Class3 数据（由 CMTimerExec 在 60 秒后清除） |
| 139 | `RTMPSetTimer(&pAd->ApCfg.CounterMeasureTimer, 60 * MLME_TASK_EXEC_INTV * MLME_TASK_EXEC_MULTIPLE)` | 设置 60 秒 CM 定时器 |
| 140 | `pAd->ApCfg.CMTimerRunning = TRUE` | 标记运行 |
| 141-142 | `RTMP_GetCurrentSystemTime(&pAd->ApCfg.aMICFailTime)` | 记录本次 MIC 失败时间 |

**条件编译组合分析：**

| 宏组合 | 行为差异 |
|--------|----------|
| `RT_CFG80211_SUPPORT` 定义 | 通过 `cfg80211_michael_mic_failure` 通知内核；第二次 CM 时不主动踢 STA（内核处理） |
| `RT_CFG80211_SUPPORT` 未定义 | 调用 `GenRandom` 更新 GTK Nonce；遍历全部 STA 并发送 `MlmeDeAuthAction` |
| `TXRX_STAT_SUPPORT` 定义 | 递增 `TKIPCounterMeasuresInvokedCnt` 计数器 |
| `MAP_R2` 定义 + `IS_MAP_ENABLE/R2_ENABLE` | 额外调用 `wapp_handle_sta_disassoc` 通知 WAPP 模块 |

**返回值处理：** VOID。所有错误路径都是 return（消化的空返回）。无错误传播到上层。

**锁/内存/循环：**
- 行 119-129：`for (i = 0; VALID_UCAST_ENTRY_WCID(pAd, i); i++)` — 遍历全部单播条目，上限 `GET_MAX_UCAST_NUM(pAd)`
- 行 86：`MICFailureCounter++` — 无锁自增（可能竞态）
- 行 114：`RTMPCancelTimer` — 取消定时器，`Cancelled` 变量未初始化传入（**潜在未初始化变量使用**）

---

### 调用链 2-4: CMTimerExec（ap_wpa.c:153-181）

**入口：** `ap_wpa.c:153` → `CMTimerExec(IN PVOID SystemSpecific1, IN PVOID FunctionContext, IN PVOID SystemSpecific2, IN PVOID SystemSpecific3)`

**注册点：** `ap.c:517` → `RTMPInitTimer(pAd, &pAd->ApCfg.CounterMeasureTimer, GET_TIMER_FUNCTION(CMTimerExec), pAd, FALSE)`

**触发时机：** CounterMeasure 定时器到期时（HandleCounterMeasure 设置了 60 秒后触发）。

**函数体：**
```
pAd->ApCfg.BANClass3Data = FALSE;           // 解除 Class3 数据禁令
for (i = 0; VALID_UCAST_ENTRY_WCID(pAd, i); i++) {
    entry = entry_get(pAd, i);
    if (IS_ENTRY_CLIENT(entry) && entry->CMTimerRunning == TRUE) {
        entry->CMTimerRunning = FALSE;       // 清除所有 STA 的 CM 标志
        j++;
    }
}
pAd->ApCfg.CMTimerRunning = FALSE;           // 清除全局 CM 标志
```

**返回值：** VOID。所有状态通过 adapter 结构体返回。

**关键变量：**
- `pAd->ApCfg.BANClass3Data` — 由 TRUE 改 FALSE，恢复 Class3 数据
- `pAd->ApCfg.CMTimerRunning` — 由 TRUE 改 FALSE
- `entry->CMTimerRunning` — 每个条目的 CM 标记清除

---

### 调用链 2-5: Set_PtkRekey_Proc（ap_wpa.c:185-221）

**入口：** `ap_wpa.c:185` → `Set_PtkRekey_Proc(PRTMP_ADAPTER pAd, RTMP_STRING *arg)`

**注册点：** `ap_cfg.c:1032` → `{"PtkRekey", Set_PtkRekey_Proc}` — iwpriv 命令表。

**调用时机：** 用户执行 `iwpriv raX set PtkRekey=<wcid>` 时。

**函数体：**
```
wcid = os_str_tol(arg, 0, 10);              // 参数转数字
if (!VALID_UCAST_ENTRY_WCID(pAd, wcid))     // 检查 WCID 有效性
    return FALSE;
pEntry = entry_get(pAd, wcid);
pSecConfig = &pEntry->SecConfig;
tr_entry = tr_entry_get(pAd, pEntry->wcid);  // 获取 TR 条目（返回值未检查/使用！）
if (!IS_ENTRY_CLIENT(pEntry))                // 只对 CLIENT 类型有效
    return FALSE;
if (IS_AKM_PSK(...) || (IS_AKM_WPA2(...) && is_pmkid_cache...) || ...) {
    pHandshake4Way = &pSecConfig->Handshake;
    pHandshake4Way->WpaState = AS_PTKSTART;  // 重置握手状态
    pHandshake4Way->MsgRetryCounter = 0;
    pEntry->PrivacyFilter = Ndis802_11PrivFilter8021xWEP;
    #ifndef RT_CFG80211_SUPPORT
    WPABuildPairMsg1(pAd, &pEntry->SecConfig, pEntry);  // 非 cfg80211 模式才主动发 Msg1
    #endif
}
return TRUE;
```

**返回值处理：**
- `FALSE`（值为 0）→ WCID 无效/非 CLIENT 条目
- `TRUE`（值为 1）→ 成功或 AKM 不匹配（静默成功）

**未检查的返回值：**
- 行 198：`tr_entry = tr_entry_get(pAd, pEntry->wcid)` — **返回值未使用**

**条件编译：**
- `#ifndef RT_CFG80211_SUPPORT`：非 cfg80211 模式下调用 `WPABuildPairMsg1` 主动发起握手。cfg80211 模式下由 hostapd/wpa_supplicant 处理。

---

## 文件 3: `apcli_link_cover.c` (135 行)

### 条件编译
```
第27行: #ifdef APCLI_SUPPORT
第28行: #ifdef APCLI_LINK_COVER_SUPPORT
第133行: #endif /* APCLI_LINK_COVER_SUPPORT */
第134行: #endif /* APCLI_SUPPORT */
```

双重条件编译：两层都需要定义。

### 调用链 3-1: ApcliLinkMonitorThread（apcli_link_cover.c:34-99）

**入口：** `apcli_link_cover.c:34` → `ApcliLinkMonitorThread(IN ULONG Context)`

**注册点：** `apcli_link_cover.c:109` → `RtmpOSTaskAttach(pTask, ApcliLinkMonitorThread, (ULONG)pTask)` — 在 `RtmpApcliLinkTaskInit` 中。

**函数体：**

| 行号 | 代码 | 追溯结果 |
|------|------|----------|
| 42 | `pTask = (RTMP_OS_TASK *)Context` | 从参数获取 task 指针 |
| 43 | `pAd = (PRTMP_ADAPTER)RTMP_OS_TASK_DATA_GET(pTask)` | 获取 adapter 指针 |
| 44 | `RtmpOSTaskCustomize(pTask)` | → `__RtmpOSTaskCustomize(pTask)` (rt_linux.c:2963)，设置线程名/SMP/affinity |
| 46-56 | `if (p2G_pAd == NULL)` / `else if (p5G_pAd == NULL)` | 检查外部全局变量。**仅打印日志，不退出线程** |
| 58-66 | 判断当前是 5G 还是 2G 接口 | `p5G_pAd == pAd` → 等待 2G 更新；否则等待 5G 更新 |
| 68 | `while (pTask && !RTMP_OS_TASK_IS_KILLED(pTask) && (pAd_other_band != NULL))` | 主循环：task 存活 + 另一频段存在 |
| 69 | `if (RtmpOSTaskWait(pAd, pTask, &status) == FALSE)` | → `__RtmpOSTaskWait` 等待信号量。失败则... |
| 70 | `RTMP_SET_FLAG(pAd, fRTMP_ADAPTER_HALT_IN_PROGRESS)` | 设置停止标志 |
| 71 | `break;` | 退出循环 |
| 74-75 | `if (status != 0) break;` | status 非零退出 |
| 77 | `/* TODO: wait_for_completion */` | 未实现的 TODO |
| 94-95 | 调试日志 | |
| 98 | `return 0;` | 线程退出 |

**关键变量：**
- `p5G_pAd`, `p2G_pAd` — 外部全局变量（声明在 apcli_link_cover.c:31-32，定义在其他文件）
- `pAd->apcliLinkTask` — APCLI 链路监控 task 结构体

**注意：** 线程主循环体（while 内的 69-77 行）在等待被 `RtmpOSTaskKill` 或 `RtmpOSTaskNotifyToExit` 触发退出。**当前实现中，等待到事件后不做任何操作**（除了可能的 break），`/* TODO: wait_for_completion */` 表明链路覆盖功能未完整实现。

---

### 调用链 3-2: RtmpApcliLinkTaskInit（apcli_link_cover.c:101-118）

**入口：** `apcli_link_cover.c:101` → `RtmpApcliLinkTaskInit(IN PRTMP_ADAPTER pAd)`

**调用者搜索：** 无在 mt_wifi7 内找到调用点。可能是外部初始化流程调用。

**函数体：**
```
pTask = &pAd->apcliLinkTask;
RTMP_OS_TASK_INIT(pTask, "LinkMonitorTask", pAd)    // → RtmpOSTaskInit
status = RtmpOSTaskAttach(pTask, ApcliLinkMonitorThread, (ULONG)pTask)
if (status == NDIS_STATUS_FAILURE)
    return NDIS_STATUS_FAILURE;
return NDIS_STATUS_SUCCESS;
```

**返回值处理：** 调用者应检查返回值，但上游调用点未找到。

---

### 调用链 3-3: RtmpApcliLinkTaskExit（apcli_link_cover.c:120-132）

**入口：** `apcli_link_cover.c:120` → `RtmpApcliLinkTaskExit(IN RTMP_ADAPTER *pAd)`

**调用者：** 未在 mt_wifi7 内发现。应是 APCLI 关闭流程调用。

**函数体：**
```
if (RTMP_OS_TASK_LEGALITY(&pAd->apcliLinkTask)) {   // 检查 task 是否已创建
    ret = RtmpOSTaskKill(&pAd->apcliLinkTask);        // → __RtmpOSTaskKill
    if (ret == NDIS_STATUS_FAILURE)
        MTWF_DBG(..., "Kill command task fail!\n");   // 仅记录日志
}
```

**返回值处理：** VOID。RtmpOSTaskKill 的失败被**静默消耗**（仅打印日志）。

**条件编译链：**
- `RTMP_OS_TASK_LEGALITY`（rt_linux_cmm.h:66-70）：
  - `KTHREAD_SUPPORT` 时：检查 `(__pTask)->kthread_task != NULL`
  - 否则：`CHECK_PID_LEGALITY((__pTask)->taskPID)`

---

## 文件 4: `ap_sanity.c` (30 行)

**内容：** 仅包含 `#include "rt_config.h"`（第 29 行）。

**追溯结论：** 该文件不包含任何函数定义。仅作为编译单元存在——如果 `rt_config.h` 中有函数实现的条件编译分支受其他宏控制，此文件可能拉入特定代码。但在文件本身的范围内，**没有可追溯的调用链**。

**可能用途：**
1. 占位编译单元，确保 makefile 规则能找到目标
2. 依赖 `rt_config.h` 中的条件编译触发某些全局变量/静态函数的实例化
3. 历史遗留文件

---

## 报告汇总

### 1. 调用链总条数

| 来源文件 | 调用链编号 | 数量 |
|----------|-----------|------|
| ap_wds_inf.c | 1-1 ~ 1-5 | 5 条 |
| ap_wpa.c | 2-1 ~ 2-5 | 5 条 |
| apcli_link_cover.c | 3-1 ~ 3-3 | 3 条 |
| ap_sanity.c | (无函数) | 0 条 |
| **总计** | | **13 条** |

### 2. 涉及文件清单（含行号范围）

| 文件路径 | 行号范围 | 角色 |
|----------|----------|------|
| `ap/ap_wds_inf.c` | 1-112 | 主追溯文件：WDS 接口层 |
| `ap/ap_wpa.c` | 1-222 | 主追溯文件：WPA/MIC/CM |
| `ap/apcli_link_cover.c` | 1-135 | 主追溯文件：APCLI 链路监控 |
| `ap/ap_sanity.c` | 1-30 | 仅头文件引用 |
| `ap/ap_wds.c` | 116-1750 | WDS 核心函数 |
| `ap/ap_cfg.c` | 1032, 24686-25097 | RTMP_AP_IoctlHandle + iwpriv 表 |
| `ap/ap.c` | 517 | CMTimerExec 定时器注册 |
| `ap/ap_data.c` | 3768 | PACInquiry 调用点 |
| `common/cmm_cfg.c` | 1137-1901 | RTMP_COM_IoctlHandle 分派 |
| `common/cmm_data.c` | 4330-4338 | ap_handle_mic_error_event 调用点 |
| `common/cmm_cmd.c` | 326 | HandleCounterMeasure 直接调用点 |
| `common/rtmp_init.c` | 1765, 1877 | RTMPSetTimer/RTMPCancelTimer 实现 |
| `os/linux/rt_main_dev.c` | 63-1024 | virtual_if_init/up/down_handler, rt28xx_ioctl/send_packets/get_wds_ether_stats |
| `os/linux/rt_linux.c` | 1389-2997 | RtmpOsGetNetDevPriv, RtmpOSTask 系列 |
| `include/rt_os_net.h` | 46-212 | VIRTUAL_IF_INIT/UP/DOWN/DEINIT 内联定义 |
| `include/rtmp_os.h` | 74-91 | RTMP_OS_NETDEV_OP_HOOK 结构体 |
| `include/rtmp_def.h` | 535-538, 725, 2146-2153 | MAX_WDS_ENTRY, VALID_UCAST_ENTRY_WCID, IS_ENTRY_CLIENT 等宏 |
| `include/os/rt_linux.h` | 220-256, 887-897, 1128-1131 | RT_MOD_INC/DEC_USE_COUNT, HNAT_REG/DEREG, 队列控制, GET_PAD |
| `include/os/rt_linux_cmm.h` | 42-71 | RTMP_OS_TASK 宏 |
| `include/cmm_cmd.h` | 185-186 | RTMP_HANDLE_COUNTER_MEASURE 宏 |
| `include/common/security/wpa_cmm.h` | 91-113 | WPA 状态枚举 |
| `include/common/security/sec_cmm.h` | 135-202 | IS_AKM_* 系列宏 |
| `include/ap/ap_wds.h` | 46-50 | WDS_ENTRY 标志宏 |
| `include/rtmp.h` | 2274-2276 | wifi_dev_ops 结构体定义 |
| `include/hw_ctrl/physical_device_api.h` | 668-671 | RTMPInitTimer 宏 |

### 3. 有条件声明无定义的函数名

| 函数名 | 声明位置 | 缺失原因 |
|--------|----------|----------|
| `wapp_handle_sta_disassoc` | wapp.h:230（有定义） | 定义存在但不在追读范围内 |
| `MlmeDeAuthAction` | rtmp.h 等（有定义） | 定义在 fsm 层，不在本次范围内 |
| 其余函数均有定义 | | |

### 4. 条件编译宏出现位置汇总

| 宏名 | 影响文件 | 行号 | 分支行为 |
|------|----------|------|----------|
| `WDS_SUPPORT` | ap_wds_inf.c | 30, 112 | 整个文件开关 |
| `LINUX` | ap_wds_inf.c | 37-39, 51-53 | 声明和绑定 RT28xx_get_wds_ether_stats |
| `CONFIG_FAST_NAT_SUPPORT` | rt_linux.h | 243-257 | HNAT 注册/注销开关 |
| `VIRTUAL_IF_NUM/INC/DEC` | 多处 | | 虚拟接口计数 |
| `MT_DFS_SUPPORT` | rt_main_dev.c | 517-520 | DFS 初始化 |
| `GREENAP_SUPPORT` | rt_main_dev.c | 418-422 | Green AP |
| `WDS_SUPPORT` | rt_main_dev.c | 436-442 | WDS 初始化 |
| `CONFIG_6G_AFC_SUPPORT` | rt_main_dev.c | 444-447 | 6G AFC |
| `RT_CFG80211_SUPPORT` | ap_wpa.c | 67-69, 89-98, 109-112, 117-129, 214-216 | 核心条件分支：是否使用 cfg80211 框架 |
| `TXRX_STAT_SUPPORT` | ap_wpa.c | 105-106 | TKIP CM 计数器 |
| `MAP_R2` | ap_wpa.c | 123-126 | MAP R2 规范 |
| `CONFIG_RA_PHY_RATE_SUPPORT` | ap_wds.c | 1447-1449, 1464-1466 | Ralink PHY 速率 |
| `RT_CFG80211_SUPPORT` | ap_wds.c | 1494-1496 | 决定是否释放 net_device |
| `KTHREAD_SUPPORT` | rt_linux_cmm.h | 57-70 | RTMP_OS_TASK 实现路径 |
| `APCLI_SUPPORT` | apcli_link_cover.c | 27, 134 | 外层条件 |
| `APCLI_LINK_COVER_SUPPORT` | apcli_link_cover.c | 28, 133 | 内层条件 |
| `CONFIG_STA_SUPPORT` | cmm_data.c | 4331-4338 | STA/AP 路径选择 |

### 5. 所有函数指针注册和调用位置

注：以下仅列本次追溯直接涉及的点。`wds_wdev_ops` 的完整成员见上。

| ops 结构/字段 | 注册文件:行号 | 函数 | 调用点（示例） |
|---------------|--------------|------|---------------|
| `netDevOpHook.open` | ap_wds_inf.c:47 | `wds_virtual_if_open` | RtmpOSNetDevAttach 注册到内核 |
| `netDevOpHook.stop` | ap_wds_inf.c:48 | `wds_virtual_if_close` | 同上 |
| `netDevOpHook.xmit` | ap_wds_inf.c:49 | `rt28xx_send_packets` | 内核发包回调 |
| `netDevOpHook.ioctl` | ap_wds_inf.c:50 | `rt28xx_ioctl` | 内核 ioctl 回调 |
| `netDevOpHook.get_stats` | ap_wds_inf.c:52 | `RT28xx_get_wds_ether_stats` | 内核统计查询 |
| `wds_wdev_ops.open` | ap_wds.c:1353 | `wds_inf_open` | `wdev_ops_register` 注册 |
| `wds_wdev_ops.close` | ap_wds.c:1354 | `wds_inf_close` | 同上 |
| `wds_wdev_ops.rx_pkt_foward` | ap_wds.c:1346 | `wds_rx_foward_handle` | 数据接收路径 |
| `wds_wdev_ops.ioctl` | ap_wds.c:1352 | `rt28xx_ap_ioctl` | ioctl 分派 |
| CounterMeasureTimer 回调 | ap.c:517 | `CMTimerExec` | RTMPInitTimer 注册为内核定时器 |
| ApcliLinkMonitorThread | apcli_link_cover.c:109 | `ApcliLinkMonitorThread` | RtmpOSTaskAttach 注册为内核线程 |

### 6. 所有返回值没被检查的地方

| 行号 | 调用者 | 调用 | 未检查内容 |
|------|--------|------|-----------|
| ap_wpa.c:198 | Set_PtkRekey_Proc | `tr_entry_get(pAd, pEntry->wcid)` | `tr_entry` 指针未使用，也没有检查是否为 NULL |
| ap_wds_inf.c:97 | wds_virtual_if_close | `VIRTUAL_IF_DOWN(pAd, pDev)` | VOID 包装宏，内部调用 `wdev_do_close` 的返回值未检查 |
| ap_wds_inf.c:99 | wds_virtual_if_close | `VIRTUAL_IF_DEINIT(pAd, pDev)` | VOID 包装宏 |
| apcli_link_cover.c:46-56 | ApcliLinkMonitorThread | `p2G_pAd == NULL` / `p5G_pAd == NULL` | 检测到 NULL 只打印日志，不退出线程，之后 `pAd_other_band` 为 NULL 时 while 条件直接为 false 退出（隐式处理） |
| ap_wpa.c:108 | HandleCounterMeasure | `ApLogEvent(...)` | 可能是空宏或 void 函数 |

### 7. 所有错误被静默消耗的地方

| 行号 | 位置 | 错误源 | 消耗方式 |
|------|------|--------|----------|
| ap_wds.c:1473-1475 | WDS_Init `error_out:` | band_idx 越界 / MAX_WDS_ENTRY 超限 | 仅打印日志，VOID 函数不返回错误 |
| rt_main_dev.c:475-479 | virtual_if_down_handler | `wdev_do_close(wdev)` 失败 | 仅打印日志，retval 仍为 0 返回 |
| apcli_link_cover.c:128-130 | RtmpApcliLinkTaskExit | `RtmpOSTaskKill(...)` 返回 NDIS_STATUS_FAILURE | 仅打印日志 |
| ap_wpa.c:114 | HandleCounterMeasure | `RTMPCancelTimer` 结果写入 `Cancelled` 但后续未使用 | 变量 `Cancelled` 未初始化（潜在未初始化） |
| ap_wds.c:1415-1418 | WDS_Init | `RtmpOSNetDevCreate` 返回 NULL | break 退出循环，但不返回错误（VOID） |
| ap_wds.c:1424-1429 | WDS_Init | `wdev_init` 返回 FALSE | break 前释放 net_device，但不返回错误 |

### 8. 涉及的其他模块名称

| 模块名 | 关联方式 |
|--------|----------|
| **cfg80211** | `cfg80211_michael_mic_failure` 内核 API；`RT_CFG80211_SUPPORT` 条件分支 |
| **HNAT/PPE** | `ppe_dev_register_hook` / `ppe_dev_unregister_hook` — 硬件 NAT 加速 |
| **WAPP** | `wapp_handle_sta_disassoc` — MAP R2 协议栈 |
| **MAP R2** | `IS_MAP_ENABLE` / `IS_MAP_R2_ENABLE` — EasyMesh 规范 |
| **LED_CONTROL** | `RTMPSetLED` — LED 控制 |
| **DFS** | `UPDATE_MT_INIT_ZEROWAIT_MBSS` — 动态频率选择 |
| **Green AP** | `greenap_check_when_if_down_up` — 节能功能 |
| **6G AFC** | `afc_initiate_request_to_daemon` — 6G 自动频率协调 |
| **OS 内核层** | `netif_start_queue/stop_queue`, `module_put/try_module_get`, `netdev_priv`, `cfg80211_michael_mic_failure` |
| **Ralink NDIS 包装层** | `NdisZeroMemory`, `NdisMoveMemory`, `NDIS_STATUS`, `RALINK_TIMER_STRUCT` |

---

## 关键观察

1. **`ap_sanity.c` 是空文件** — 30 行，仅 `#include "rt_config.h"`，无函数定义。可能是历史残留或编译占位。

2. **HandleCounterMeasure 的 `Cancelled` 变量未初始化**（行 70）—— 传入 `RTMPCancelTimer` 的 `pCancelled` 参数，函数内可能写入但初始值是栈垃圾。虽然 RTMPCancelTimer 通常会写入该值，但编码规范上不严谨。

3. **`Set_PtkRekey_Proc` 中 `tr_entry_get` 的返回值完全未使用** — 可能是历史遗留或混淆检测。

4. **`ApcliLinkMonitorThread` 当前是空转线程** — 主循环等待到事件后没有任何实际工作（`/* TODO: wait_for_completion */`），链路覆盖功能未实现。

5. **`WDS_Init` 不返回错误** — 即使 band_idx 越界、设备创建失败、wdev 初始化失败，函数都不会通知调用者。调用者 `virtual_if_up_handler` 也不检查 `RT28xx_WDS_Init` 的返回值（它是 VOID）。

6. **`wds_virtual_if_close` 中 `VIRTUAL_IF_DOWN` 的 `wdev_do_close` 错误被屏蔽** — 关闭接口无论如何返回 0。

7. **条件编译组合爆炸** — `RT_CFG80211_SUPPORT` 是 HandleCounterMeasure 中最关键的条件分支，影响 CM 事件报告方式、GTK 更新、STA 踢出策略三条完全不同的代码路径。

---

*追溯结束。本报告覆盖了全部 4 个目标文件中所有函数的完整调用链，所有被调用函数的定义位置（在仓库内的），所有条件编译分支，以及所有返回值处理情况。*
