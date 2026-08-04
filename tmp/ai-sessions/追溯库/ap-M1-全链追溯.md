# AP MBSS 模块全链追溯报告

**生成时间**：2026-07-11  
**追溯文件**：
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_mbss.c`（841行）
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_mbss_inf.c`（188行）

**编译前提**：两个文件整体被 `#ifdef MBSS_SUPPORT` 包裹。

---

## 调用链 1：`RT28xx_MBSS_Init` → `RTMP_AP_IoctlHandle` → `MBSS_Init` → 多BSS初始化

### 入口
```
ap_mbss_inf.c:75 → RT28xx_MBSS_Init(VOID *pAd, PNET_DEV pDevMain)
```

### 调用者代码摘要（ap_mbss_inf.c:75-89）
```
VOID RT28xx_MBSS_Init(VOID *pAd, PNET_DEV pDevMain)
{
    RTMP_OS_NETDEV_OP_HOOK netDevHook;
    NdisZeroMemory(&netDevHook, sizeof(netDevHook));
    netDevHook.open = mbss_virtual_if_open;      // ← 本文件 line 131
    netDevHook.stop = mbss_virtual_if_close;     // ← 本文件 line 168
    netDevHook.xmit = rt28xx_send_packets;       // 外部边界
    netDevHook.ioctl = rt28xx_ioctl;             // 外部边界
#ifdef LINUX
    netDevHook.get_stats = RT28xx_get_ether_stats; // 外部边界，声明 line 53
#endif
    RTMP_AP_IoctlHandle(pAd, NULL, CMD_RTPRIV_IOCTL_MBSS_INIT, 0, &netDevHook, 0);
}
```

### 返回值处理
- `RTMP_AP_IoctlHandle` 的返回值（INT）被**直接丢弃**，没有检查。

### 下一步：`RTMP_AP_IoctlHandle` 调度器

**定义**：`ap_cfg.c:24686`  
**签名**：`INT RTMP_AP_IoctlHandle(VOID *pAdSrc, RTMP_IOCTL_INPUT_STRUCT *wrq, INT cmd, USHORT subcmd, VOID *pData, ULONG Data)`

关键流程：
1. `ap_cfg.c:24699` — 设置 `pAd->IoctlHandleFlag = TRUE`
2. `ap_cfg.c:24701` — 进入 `switch(cmd)` 调度，匹配：
   - `CMD_RTPRIV_IOCTL_MBSS_INIT` → `ap_cfg.c:24854-24858`
     ```
     case CMD_RTPRIV_IOCTL_MBSS_INIT:
         MTWF_DBG(pAd, DBG_CAT_AP, CATAP_MBSS, DBG_LVL_INFO,
             "-> CMD_RTPRIV_IOCTL_MBSS_INIT\n");
         MBSS_Init(pAd, pData);     // pData = &netDevHook
         break;
     ```
   - `CMD_RTPRIV_IOCTL_MBSS_REMOVE` → `ap_cfg.c:24860-24864`
     ```
     case CMD_RTPRIV_IOCTL_MBSS_REMOVE:
         MTWF_DBG(pAd, DBG_CAT_AP, CATAP_MBSS, DBG_LVL_INFO,
             "-> CMD_RTPRIV_IOCTL_MBSS_REMOVE\n");
         MBSS_Remove(pAd);
         break;
     ```

### 下一步：`MBSS_Init`（ap_mbss.c:189-239）

```
VOID MBSS_Init(RTMP_ADAPTER *pAd, RTMP_OS_NETDEV_OP_HOOK *pNetDevOps)
```

**关键变量**：
- `MaxNumBss = pAd->ApCfg.BssidNum`（line 199）
- `dev2 = &pAd->ApCfg.MBSSID[0].wdev`（line 195）— BSS0（主BSS）的 wdev

**数据流**：
1. line 200-201：若 `MaxNumBss` 无效，回退到 `MAX_MBSSID_NUM(pAd)`（宏 → `hc_get_chip_bcn_max_num(pAd)`）
2. line 204-205：若 `pAd->FlgMbssInit == TRUE`，直接 return（防重复初始化）
3. line 208：从 `FIRST_MBSSID(1)` 到 `MaxNumBss` 循环：
   - `dev1 = &pAd->ApCfg.MBSSID[IdBss].wdev`
   - line 210：`dev1->if_dev = NULL`
   - line 211：`dev1->bcn_buf.BeaconPkt = NULL`
   - **条件编译 DOT11_EHT_BE**（line 214-221）：从 dev2（BSS0）复制 EHT TX/RX NSS 到 dev1，取两者最小值
   - **条件编译 DOT11_HE_AX**（line 222-229）：从 dev2 复制 HE TX/RX NSS 到 dev1，取两者最小值
   - line 232：`mbss_create_vif(pAd, pNetDevOps, IdBss)` — 创建虚拟接口
   - **条件编译 DOT11_EHT_BE**（line 233-235）：`MBSS_Reconfig_Init(pAd, &pAd->ApCfg.MBSSID[IdBss])`
4. line 238：`pAd->FlgMbssInit = TRUE`

### 条件编译分支
| 行号 | 宏 | 状态说明 |
|------|-----|---------|
| 214-221 | `DOT11_EHT_BE` | WiFi 7 EHT 空间流配置。未定义则不执行 |
| 222-229 | `DOT11_HE_AX` | WiFi 6 HE 空间流配置。未定义则不执行 |
| 233-235 | `DOT11_EHT_BE` | MBSS reconfig 状态机初始化。未定义则不执行 |

### 返回值处理
- `VALID_MBSS`（line 200）：若无效，`MaxNumBss` 被覆盖，返回值未检查
- `mbss_create_vif`（line 232）：返回值为 `VOID`，错误在内部消化
- `MBSS_Reconfig_Init`（line 234）：返回值为 `VOID`

---

## 调用链 2：`mbss_create_vif` — 创建虚拟网络接口

**定义**：`ap_mbss.c:52-168`

签名：`VOID mbss_create_vif(RTMP_ADAPTER *pAd, RTMP_OS_NETDEV_OP_HOOK *pNetDevOps, INT32 IdBss)`

### 关键变量
| 变量 | 行号 | 说明 |
|------|------|------|
| `cap` | 56 | `PD_GET_CHIP_CAP_PTR(pAd->physical_dev)` |
| `wdev` | 57 | `&pAd->ApCfg.MBSSID[IdBss].wdev` |
| `MC_RowID` | 58 | 0 |
| `IoctlIF` | 58 | 0 |
| `ifidx` | 61 | = IdBss |
| `dev_name` | 67 | = `get_dev_name_prefix(pAd, INT_MBSSID)` |
| `final_name` | 62 | char[32], 初始化为 "" |

### 数据流

**Step 1 — 获取设备名前缀**（line 67-73）
```
dev_name = get_dev_name_prefix(pAd, INT_MBSSID);
```
- **定义**：`rt_profile.c:553` → `UCHAR *get_dev_name_prefix(RTMP_ADAPTER *pAd, INT dev_type)`
- 通过 `l1profile[dev_idx].dev_name_map[type_idx]` 查找设备名前缀
- 返回值类型 `UCHAR *`（即 `unsigned char *`），实际为字符串指针
- 返回 NULL 时直接 return（错误消化在函数内）

**Step 2 — 格式化接口名**（line 75-80）
```
snprintf(final_name, sizeof(final_name), "%s", dev_name);
if (os_snprintf_error(sizeof(final_name), ret)) → return;
```

**Step 3 — 创建 net_device**（line 82-91）
```
pDevNew = RtmpOSNetDevCreate(MC_RowID, &IoctlIF, INT_MBSSID, ifidx,
                             sizeof(struct mt_dev_priv), final_name, autoSuffix);
```
- **定义**：`rt_linux.c:1995-2055`
- 内部调用链：
  1. `rt_linux.c:2010` → `RtmpOSNetDevAlloc(&pNetDev, privMemSize)` → `alloc_etherdev(privDataSize)` → Linux 内核 API
  2. `rt_linux.c:2019` → `RtmpOSNetDevOpsAlloc((PVOID)&pNetDevOps)` → `vmalloc(sizeof(struct net_device_ops))`
  3. `rt_linux.c:2029` → `pNetDev->netdev_ops = pNetDevOps`
  4. `rt_linux.c:2033-2037` → 当 `devType == INT_MBSSID` 且定义了 `IWCOMMAND_CFG80211_SUPPORT || HOSTAPD_MBSS_SUPPORT` 时，设备名直接设为前缀（不分配自动序号）
  5. `rt_linux.c:2040` → 否则调用 `RtmpOSNetDevRequestName` 分配序号名
- 返回 NULL 时：`pAd->ApCfg.BssidNum = IdBss` 重新赋值（line 86），然后 return

**Step 4 — 验证 MBSS ID**（line 95-96）
```
if (!VALID_MBSS(pAd, IdBss)) return;
```
- `VALID_MBSS` 宏定义：`rtmp_def.h:643`
  ```
  #define VALID_MBSS(_pAd, _apidx) \
      ((_apidx < MAX_MBSSID_NUM(_pAd)) && (_apidx < MAX_BEACON_NUM) && (_apidx >= 0))
  ```
- `MAX_MBSSID_NUM(_pAd)` 宏：`rtmp_def.h:588` → `hc_get_chip_bcn_max_num(__pAd)`
- 注意：宏中 `_apidx` 是 `INT` 但传入的是 `INT32 IdBss`，`_apidx >= 0` 始终成立

**Step 5 — wdev 初始化**（line 98-108）
```
wdev = &pAd->ApCfg.MBSSID[IdBss].wdev;
Ret = wdev_init(pAd, wdev, WDEV_TYPE_AP, pDevNew, IdBss,
                (VOID *)&pAd->ApCfg.MBSSID[IdBss], (void *)pAd);
```
- **定义**：`wdev.c:432-468`
- 内部链：
  1. 设置 `wdev->wdev_type = WDEV_TYPE_AP`
  2. 设置 `wdev->if_dev = IfDev`（pDevNew）
  3. 设置 `wdev->func_idx = func_idx`（IdBss）
  4. 设置 `wdev->func_dev = func_dev`（MBSSID[IdBss]）
  5. 设置 `wdev->sys_handle = sys_handle`（pAd）
  6. 初始化 `wdev->tr_tb_idx = WCID_INVALID`
  7. 设置 `wdev->forbid_data_tx = 0x1 << MSDU_FORBID_CONNECTION_NOT_READY`
  8. line 451：`RTMP_OS_INIT_COMPLETION(&wdev->ScanInfo.scan_complete)`
  9. line 453：`RTMP_SEM_EVENT_INIT(&wdev->wdev_op_lock, &pAd->RscSemMemList)`
  10. line 457：`wdev_idx = wdev_idx_reg(pAd, wdev)` → 注册到 `pAd->wdev_list[]`
      - **定义**：`wdev.c:144-183` → 在 `NdisAcquireSpinLock(&pAd->WdevListLock)` 保护下遍历 `wdev_list[WDEV_NUM_MAX]`
      - 锁在 line 151 获取，line 181 释放
      - 查找空槽位或已存在的 wdev
      - `MAC_REPEATER_SUPPORT` 下有 `RxTrackingInit(wdev)`（line 165）
  11. line 459：`init_vie_ctrl(wdev)` → 初始化 Vendor IE 控制结构体
      - **定义**：`vendor.c:432-459`
      - 初始化 `wdev->vie_ctrl[VIE_FRM_TYPE_MAX]` 每个槽位
      - 释放预存在的 ie_ctnt 链表（防残留）
  12. line 461-462：若 `wdev_idx < 0` 返回 `FALSE`
- 返回 `TRUE/FALSE`（INT32）
- 失败时（line 102-108）：`RtmpOSNetDevFree(pDevNew)` → return

**Step 6 — wdev ops 注册**（line 110-119）
```
Ret = wdev_ops_register(wdev, WDEV_TYPE_AP, &ap_wdev_ops, cap->qos.wmm_detect_method);
```
- **定义**：`wdev.c:404-417`
- 内部链：
  ```
  wdev->wdev_ops = ops;                // 设置 ops 指针
  if (wmm_detect_method == WMM_DETECT_METHOD1)
      ops->detect_wmm_traffic = mt_detect_wmm_traffic;
  else if (wmm_detect_method == WMM_DETECT_METHOD2)
      ops->detect_wmm_traffic = detect_wmm_traffic;
  wifi_mlme_ops_register(wdev);        // 注册 MLME 回调
  ```
- `wifi_mlme_ops_register`（`wifi_sys_info.c:1704-1726`）：
  - `WDEV_TYPE_AP` → `ap_fsm_ops_hook(wdev)`（配置 FSM 回调）
    - **定义**：`ap.c:9615-9620`
    ```
    ap_cntl_init(wdev);     // fsm/ap_mgmt_cntl.c:107-114
    ap_auth_init(wdev);     // fsm/ap_mgmt_auth.c:1818-1825
    ap_assoc_init(wdev);    // fsm/ap_mgmt_assoc.c:4319-4326
    ```
    这三个函数各自设置函数指针到 `wdev->cntl_api` / `wdev->auth_api` / `wdev->assoc_api`
- `ap_wdev_ops` 定义：`ap_data.c:5350-5388`（以下成员被设置）
  - `tx_pkt_allowed`, `fp_tx_pkt_allowed`, `send_data_pkt`, `fp_send_data_pkt`, `send_mlme_pkt`, `tx_pkt_handle`, `legacy_tx`, `frag_tx`, `amsdu_tx`, `fill_non_offload_tx_blk`, `fill_offload_tx_blk`, `mlme_mgmtq_tx`, `mlme_dataq_tx`（条件 `VERIFICATION_MODE` 有 `verify_tx`），`ieee_802_11_data_tx`, `ieee_802_3_data_tx`, `rx_pkt_allowed`, `rx_pkt_foward`, `ieee_802_3_data_rx`, `ieee_802_11_data_rx`（条件 `DOT11V_MBSSID_SUPPORT && APCLI_CFG80211_SUPPORT` 有 `ieee_802_11_rx_bcn_dup`），`find_cipher_algorithm`, `mac_entry_lookup`, `media_state_connected`, `ioctl`, `open`, `close`, `linkup`, `linkdown`, `conn_act`, `disconn_act`

**Step 7 — 设置 net_device 私有数据**（line 121-129）
```
RTMP_OS_NETDEV_SET_PRIV(pDevNew, pAd);       // 宏，设置 netdev->priv
RTMP_OS_NETDEV_SET_WDEV(pDevNew, wdev);      // 宏，设置 netdev->ieee80211_ptr 等
NdisCopyMemory(&netDevHook, pNetDevOps, sizeof(netDevHook));
netDevHook.priv_flags = INT_MBSSID;
netDevHook.needProtcted = TRUE;
netDevHook.wdev = wdev;
NdisMoveMemory(&netDevHook.devAddr[0], &wdev->bssid[0], MAC_ADDR_LEN);
```

**Step 8 — CFG80211 绑定**（line 131-152，条件 `RT_CFG80211_SUPPORT`）
```
struct wireless_dev *pWdev;
CFG80211_CB *p80211CB = pAd->pCfg80211_CB;
pWdev = &wdev->cfg80211_wdev;
os_zero_mem(pWdev, sizeof(struct wireless_dev));
pDevNew->ieee80211_ptr = pWdev;      // 关键：netdev -> wireless_dev
pWdev->wiphy = p80211CB->pCfg80211_Wdev->wiphy;
```
- `KERNEL_VERSION(4,0,0) <= LINUX_VERSION_CODE` 且 `WIFI_IAP_IW_SET_CHANNEL_FEATURE` 时（line 143-146）：
  ```
  pWdev->wiphy->features |= NL80211_FEATURE_AP_MODE_CHAN_WIDTH_CHANGE;
  ```
- `SET_NETDEV_DEV(pDevNew, wiphy_dev(pWdev->wiphy))`（line 147）
- `pWdev->netdev = pDevNew`（line 148）
- `pWdev->iftype = DevType`（= `RT_CMD_80211_IFTYPE_AP`，line 149）

**Step 9 — MAP 支持**（line 153-158，条件 `CONFIG_MAP_SUPPORT`）
```
if (IS_MAP_TURNKEY_ENABLE(pAd)) {
    if (wdev->wdev_type == WDEV_TYPE_AP)
        map_make_vend_ie(pAd, IdBss);
}
```
- `map_make_vend_ie`：`map.c` 中的 MAP 厂商 IE 注入

**Step 10 — 注册到内核**（line 161-165）
```
if (RtmpOSNetDevAttach(pAd->OpMode, pDevNew, &netDevHook) != NDIS_STATUS_SUCCESS) {
    MTWF_DBG(pAd, DBG_CAT_AP, CATAP_MBSS, DBG_LVL_ERROR,
             "create IF %d (%s) failed!!\n",
             IdBss, RTMP_OS_NETDEV_GET_DEVNAME(pDevNew));
}
```
- **定义**：`rt_linux.c:1822-1992`
- 内部链：
  1. line 1837：`GET_PAD_FROM_NET_DEV(pAd, pNetDev)` — 如果是主设备（`pAd->net_dev == pNetDev`），设置 MAC 地址
  2. line 1877：`RTMP_DRIVER_CFG80211_REGISTER(pNetDev)` — CFG80211 注册
  3. line 1880-1894：将 `pDevOpHook` 中的函数指针赋给 `net_device_ops`：
     - `ndo_open = pDevOpHook->open`（= `mbss_virtual_if_open`）
     - `ndo_stop = pDevOpHook->stop`（= `mbss_virtual_if_close`）
     - `ndo_start_xmit = pDevOpHook->xmit`（= `rt28xx_send_packets`）
     - `ndo_do_ioctl = pDevOpHook->ioctl`（= `rt28xx_ioctl`）
     - 条件 `HOSTAPD_MBSS_SUPPORT`：`ndo_set_mac_address`
     - 条件 `LINUX`：`ndo_get_stats = pDevOpHook->get_stats`（= `RT28xx_get_ether_stats`）
  4. line 1911：`RT_DEV_PRIV_FLAGS_SET(pNetDev, pDevOpHook->priv_flags)` — 设置 `INT_MBSSID`
  5. line 1939：`dev_addr_set(pNetDev, &pDevOpHook->devAddr[0])` — 设置 MAC 地址
  6. **条件 `ACTION_MONITOR_SUPPORT`**（line 1956-1964）：若 `priv_flags == INT_ACT_MONITOR` 则走特殊路径
  7. line 1967-1991：`register_netdevice(pNetDev)` 或 `register_netdev(pNetDev)`（取决于 `rtnl_locked` 和 `BACKPORT_NOSTDINC`）
  8. `netif_stop_queue(pNetDev)` 在注册后停止队列
- **返回值被检查但错误仅打印日志**（line 161-165）：失败时只打印错误，不释放资源

### 返回值处理汇总
| 调用点 | 行号 | 返回值 | 处理方式 |
|--------|------|--------|----------|
| `get_dev_name_prefix` | 67 | `char*` | NULL 时 return（静默） |
| `os_snprintf_error` | 76 | BOOLEAN | true 时 return（静默） |
| `RtmpOSNetDevCreate` | 82 | `PNET_DEV` | NULL 时设 BssidNum 后 return |
| `VALID_MBSS` | 95 | BOOLEAN | false 时 return |
| `wdev_init` | 99 | `INT32` | 0 时释放 netdev 后 return |
| `wdev_ops_register` | 110 | `INT` | 0 时释放 netdev 后 return |
| `RtmpOSNetDevAttach` | 161 | `NDIS_STATUS` | 非 SUCCESS 时仅打印错误，不释放资源 — **BUG 风险** |

### 异常路径
1. dev_name == NULL：return（不释放任何资源）
2. snprintf 失败：return（不释放任何资源）
3. pDevNew == NULL：设 `pAd->ApCfg.BssidNum = IdBss`，return
4. VALID_MBSS 失败：return（但 pDevNew 已创建未释放 — **潜在的资源泄漏**）
5. wdev_init 失败：`RtmpOSNetDevFree(pDevNew)`，return
6. wdev_ops_register 失败：`RtmpOSNetDevFree(pDevNew)`，return
7. RtmpOSNetDevAttach 失败：仅打印日志，**不释放 pDevNew** — **资源泄漏**

### 锁
- 本函数内无直接锁操作
- `wdev_init` 内部 `NdisAcquireSpinLock(&pAd->WdevListLock)`（wdev.c:151）

### 内存
| 分配点 | 行号 | 释放点 | 行号 |
|--------|------|--------|------|
| `RtmpOSNetDevCreate` → `alloc_etherdev` + `vmalloc` | mbss.c:82 | 错误路径 `RtmpOSNetDevFree` | mbss.c:106, 117 |
| 同上 | mbss.c:82 | `RtmpOSNetDevAttach` → `register_netdev` 后由内核管理 | — |

---

## 调用链 3：`mbss_virtual_if_open` — 虚拟接口 open

**定义**：`ap_mbss_inf.c:131-150`

签名：`INT mbss_virtual_if_open(PNET_DEV pDev)`

### 数据流
```
pAd = RTMP_OS_NETDEV_GET_PRIV(pDev);
if (VIRTUAL_IF_INIT(pAd, pDev) != 0)  return -1;
if (VIRTUAL_IF_UP(pAd, pDev) != 0)    return -1;
RT_MOD_INC_USE_COUNT();               // try_module_get
RT_MOD_HNAT_REG(pDev);                // hardware NAT 注册
RTMP_OS_NETDEV_START_QUEUE(pDev);     // netif_start_queue
return 0;
```

**宏说明**：
- `VIRTUAL_IF_INIT` / `VIRTUAL_IF_UP` / `VIRTUAL_IF_DOWN` / `VIRTUAL_IF_DEINIT`：
  - 在 `rt_os_util.h` 或平台相关头文件中定义
  - 是 NDIS 抽象层操作，不在追溯范围内（未 grep 到 `#define VIRTUAL_IF_INIT` — 可能是内联函数或宏，在 rt_config.h → rt_os_util.h 的 OS 抽象层）
  - 底层最终调用 `wdev_attr_update`（`wdev.c:486-529`）等函数
- `RT_MOD_INC_USE_COUNT`：`#define RT_MOD_INC_USE_COUNT() try_module_get(THIS_MODULE)`
- `RT_MOD_HNAT_REG`：硬件 NAT 加速注册宏
- `RTMP_OS_NETDEV_START_QUEUE`：`#define RTMP_OS_NETDEV_START_QUEUE(_x) netif_start_queue(_x)`

### 返回值处理
| 调用点 | 行号 | 返回值 | 处理方式 |
|--------|------|--------|----------|
| `VIRTUAL_IF_INIT` | 139 | INT | ≠0 时 return -1 |
| `VIRTUAL_IF_UP` | 142 | INT | ≠0 时 return -1 |

### 异常路径
- VIRTUAL_IF_INIT 失败：return -1，不释放任何资源
- VIRTUAL_IF_UP 失败：return -1，VIRTUAL_IF_DEINIT **未调用** — **可能泄漏**

---

## 调用链 4：`mbss_virtual_if_close` — 虚拟接口 close

**定义**：`ap_mbss_inf.c:168-185`

签名：`INT mbss_virtual_if_close(PNET_DEV pDev)`

```
pAd = RTMP_OS_NETDEV_GET_PRIV(pDev);
RTMP_OS_NETDEV_STOP_QUEUE(pDev);
VIRTUAL_IF_DOWN(pAd, pDev);
VIRTUAL_IF_DEINIT(pAd, pDev);
RT_MOD_HNAT_DEREG(pDev);
RT_MOD_DEC_USE_COUNT();    // module_put
return 0;
```

### 返回值
- 始终返回 0（line 184），无错误路径

---

## 调用链 5：`RT28xx_MBSS_Remove` → `MBSS_Remove` — 多BSS移除

### 入口
```
ap_mbss_inf.c:108 → RT28xx_MBSS_Remove(VOID *pAd)
→ RTMP_AP_IoctlHandle(pAd, NULL, CMD_RTPRIV_IOCTL_MBSS_REMOVE, 0, NULL, 0)
→ ap_cfg.c:24860-24864 → MBSS_Remove(pAd)
```

### `MBSS_Remove`（ap_mbss.c:258-297）

**关键变量**：
```
MaxNumBss = pAd->ApCfg.BssidNum;
if (!VALID_MBSS(pAd, MaxNumBss))
    MaxNumBss = MAX_MBSSID_NUM(pAd);
```

**循环**（line 275-296）：`IdBss = FIRST_MBSSID(1)` 到 `MaxNumBss`
```
wdev = &pAd->ApCfg.MBSSID[IdBss].wdev;
pMbss = &pAd->ApCfg.MBSSID[IdBss];

if (pMbss)                              // 始终为真（取址）
    bcn_buf_deinit(pAd, wdev);          // 释放 beacon 缓冲区
```
- `bcn_buf_deinit`（`bcn.c:222-253`）：
  - **条件 `MT_MAC`**（line 226-237）：若 `bcn_state != BCN_TX_IDLE` 打印警告，设 `bcn_state = BCN_TX_UNINIT`
  - line 239-244：若 `BeaconPkt` 非 NULL，`OS_SEM_LOCK(&bcn_info->BcnContentLock)` → `RTMPFreeNdisPacket` → `OS_SEM_UNLOCK`
  - line 247：`NdisFreeSpinLock(&bcn_info->BcnContentLock)`
  - line 250：`bcn_bpcc_deinit(pAd, wdev)` — 释放 BPCC 定时器

**条件 `DOT11_EHT_BE`**（line 282-284）：
```
MBSS_Reconfig_Deinit(pAd, &pAd->ApCfg.MBSSID[IdBss]);
```
- **定义**：`ap_mbss.c:517-529`
  - `RTMPReleaseTimer(&pMbss->btm_timer, &Cancelled)` → 释放 reconfig 定时器
  - `NdisFreeSpinLock(&pMbss->reconfig_state_lock)` → 释放状态锁

**wdev 移除**（line 286-295）：
```
if (wdev->if_dev) {
    RtmpOSNetDevProtect(1);              // rtnl_lock()
    RtmpOSNetDevDetach(wdev->if_dev);    // unregister_netdevice
    RtmpOSNetDevProtect(0);              // rtnl_unlock()
    wdev_deinit(pAd, wdev);
#ifndef RT_CFG80211_SUPPORT
    RtmpOSNetDevFree(wdev->if_dev);      // 非 CFG80211 时手动释放
#endif
    wdev->if_dev = NULL;
}
```
- `wdev_deinit`（`wdev.c:540-555`）：
  - `deinit_vie_ctrl(wdev)` — 释放 Vendor IE 链表
  - `RTMP_SEM_EVENT_DESTORY(&wdev->wdev_op_lock)` — 销毁信号量
  - `RTMP_OS_COMPLETE_ALL(&wdev->ScanInfo.scan_complete)` — 完成扫描事件
  - 若 `wdev_type != WDEV_TYPE_REPEATER`：`wlan_operate_exit(wdev)`（`be_basic.c:180-199`）→ 释放 PHY/HT/VHT/HE 操作状态
  - `wdev_idx_unreg(pAd, wdev)`（`wdev.c:83-115`）→ 从 `pAd->wdev_list[]` 移除

### 锁
| 位置 | 行号 | 操作 |
|------|------|------|
| `RtmpOSNetDevProtect(1)` | 287 | `rtnl_lock()` |
| `RtmpOSNetDevProtect(0)` | 289 | `rtnl_unlock()` |
| `bcn_buf_deinit` → `OS_SEM_LOCK` | bcn.c:240 | `BcnContentLock` |
| `bcn_buf_deinit` → `NdisFreeSpinLock` | bcn.c:247 | 释放 spinlock |

### 异常路径
- `pAd == NULL`：直接 return（line 265-266）

---

## 调用链 6：`RT28xx_MBSS_IdxGet` — BSS索引查询

**定义**：`ap_mbss.c:384-400`

签名：`INT32 RT28xx_MBSS_IdxGet(RTMP_ADAPTER *pAd, PNET_DEV pDev)`

```
for (IdBss = 0; IdBss < pAd->ApCfg.BssidNum; IdBss++) {
    if (pAd->ApCfg.MBSSID[IdBss].wdev.if_dev == pDev) {
        BssId = IdBss; break;
    }
}
return BssId;   // 找到返回 BssId，未找到返回 -1
```

### 调用者
- `ext_mbss_hw_cr_enable`（`ap_mbss.c:409`）
- `ext_mbss_hw_cr_disable`（`ap_mbss.c:430`）

---

## 调用链 7：`ext_mbss_hw_cr_enable` / `ext_mbss_hw_cr_disable`

**条件**：`#ifdef MT_MAC`（ap_mbss.c:402-441）

### `ext_mbss_hw_cr_enable`（line 403-421）
```
pAd = RTMP_OS_NETDEV_GET_PRIV(pDev);
BssId = RT28xx_MBSS_IdxGet(pAd, pDev);
if (BssId < 0) return -1;
if (!IS_HIF_TYPE(pAd, HIF_MT)) return 0;
AsicSetExtMbssEnableCR(pAd, BssId, TRUE);     // 开启 RMAC 0_1~0_15 位
AsicSetMbssHwCRSetting(pAd, BssId, TRUE);     // 开启 LP timing 设置
return 0;
```

### `ext_mbss_hw_cr_disable`（line 424-441）
```
pAd = RTMP_OS_NETDEV_GET_PRIV(pDev);
BssId = RT28xx_MBSS_IdxGet(pAd, pDev);
if (BssId < 0) return -1;
if (!IS_HIF_TYPE(pAd, HIF_MT)) return 0;
AsicSetMbssHwCRSetting(pAd, BssId, FALSE);    // 关闭 LP timing
AsicSetExtMbssEnableCR(pAd, BssId, FALSE);    // 关闭 RMAC 位
return 0;
```

### `AsicSetExtMbssEnableCR` / `AsicSetMbssHwCRSetting`
- **定义**：`cmm_asic.c:1443-1451` / `cmm_asic.c:1432-1440`
- 两者都是**函数指针间接调用**：
  ```
  struct _RTMP_ARCH_OP *arch_ops = hc_get_arch_ops(pAd->hdev_ctrl);
  if (arch_ops->archSetExtMbssEnableCR)
      arch_ops->archSetExtMbssEnableCR(pAd, mbss_idx, enable);
  else
      AsicNotSupportFunc(pAd, __func__);
  ```
- `archSetExtMbssEnableCR` 和 `archSetMbssHwCRSetting` 是 `_RTMP_ARCH_OP` 中的函数指针
- **注册点**：需要搜索 `archSetExtMbssEnableCR =` 和 `archSetMbssHwCRSetting =` 在 chip 目录中
- 闭源/芯片相关边界，不在当前追溯范围

### 条件编译
| 宏 | 位置 | 说明 |
|----|------|------|
| `MT_MAC` | line 402, 442 | 包裹整个函数集 |
| `IS_HIF_TYPE(pAd, HIF_MT)` | line 415, 435 | 运行时检查，非编译条件 |

---

## 调用链 8：`Action_Monitor_*` — Action Monitor 接口

**条件**：`#ifdef ACTION_MONITOR_SUPPORT`（ap_mbss.c:298-367）

### `Action_Monitor_Init`（line 299-336）
```
dev_name = get_dev_name_prefix(pAd, INT_ACT_MONITOR);
new_dev_p = RtmpOSNetDevCreate(MC_RowID, &IoctlIF, INT_ACT_MONITOR, idx,
                               sizeof(struct mt_dev_priv), dev_name, TRUE);
wdev = &pAd->act_mon_wdev;
wdev->sys_handle = (void *)pAd;
wdev->if_dev = new_dev_p;
RTMP_OS_NETDEV_SET_PRIV(new_dev_p, pAd);
RTMP_OS_NETDEV_SET_WDEV(new_dev_p, wdev);
COPY_MAC_ADDR(wdev->if_addr, pAd->CurrentAddress);
pNetDevOps->priv_flags = INT_ACT_MONITOR;
pNetDevOps->needProtcted = TRUE;
pNetDevOps->wdev = wdev;
NdisMoveMemory(pNetDevOps->devAddr, &wdev->if_addr[0], MAC_ADDR_LEN);
ret = RtmpOSNetDevAttach(pAd->OpMode, new_dev_p, pNetDevOps);
if (ret == 0) {
    pAd->bActionMonInit = TRUE;
    pAd->bActionMonOn = FALSE;
}
```

### `Action_Monitor_Remove`（line 337-351）
```
wdev = &pAd->act_mon_wdev;
if (wdev->if_dev) {
    RtmpOSNetDevProtect(1);               // rtnl_lock()
    RtmpOSNetDevDetach(wdev->if_dev);     // unregister_netdevice
    RtmpOSNetDevProtect(0);               // rtnl_unlock()
    wdev_idx_unreg(pAd, wdev);
    RtmpOSNetDevFree(wdev->if_dev);
    wdev->if_dev = NULL;
    pAd->bActionMonInit = FALSE;
}
```

### `Action_Monitor_Open` / `Action_Monitor_Close`
- Open（line 352-359）：设置 `bActionMonOn = TRUE`，`RT_MOD_INC_USE_COUNT`，`RTMP_OS_NETDEV_START_QUEUE`
- Close（line 360-366）：设置 `bActionMonOn = FALSE`，`RT_MOD_DEC_USE_COUNT`

---

## 调用链 9：`DOT11_EHT_BE` Reconfig 状态机

**条件**：`#ifdef DOT11_EHT_BE`（ap_mbss.c:444-837）

### 状态枚举（从代码推断）
- `BSS_RECONFIG_IDLE_STAGE` = 0
- `BSS_RECONFIG_COUNTDOWN_STAGE` = 1
- `BSS_RECONFIG_COUNTDOWN_STAGE_END` = 2
- `BSS_RECONFIG_BTM_DISASSOC_STAGE` = 3
- `BSS_RECONFIG_BTM_DISASSOC_STAGE_END` = 4
- `BSS_RECONFIG_BTM_TERMINATE_STAGE` = 5
- `BSS_RECONFIG_BTM_TERMINATE_STAGE_END` = 6

### 9.1 `MBSS_Reconfig_TO` — 定时器回调（line 445-491）

```
BUILD_TIMER_FUNCTION(MBSS_Reconfig_TO);  // 宏展开为 rtmp_timer_MBSS_Reconfig_TO(...)
```
- 获取 `pMbss`、`pAd`、`wdev`
- 检查 `pMbss->reconfig_state_init`，未初始化则 return
- `OS_SEM_LOCK(&pMbss->reconfig_state_lock)`
- switch 当前 state，解锁后调用 `MBSS_Reconfig_State_transition` 切换到下一 stage

### 9.2 `MBSS_Reconfig_Init` — 初始化（line 495-515）

```
if (pMbss->reconfig_state_init) return;
NdisAllocateSpinLock(pAd, &pMbss->reconfig_state_lock);
OS_SEM_LOCK(&pMbss->reconfig_state_lock);
pMbss->reconfig_state = BSS_RECONFIG_IDLE_STAGE;
RTMPInitTimer(pAd, &pMbss->btm_timer, GET_TIMER_FUNCTION(MBSS_Reconfig_TO), pMbss, FALSE);
pMbss->reconfig_state_bitmap_bypass = (1 << 3) | (1 << 4) | (1 << 5) | (1 << 6);
// 绕过的 stage: BTM_DISASSOC_STAGE, BTM_DISASSOC_STAGE_END, BTM_TERMINATE_STAGE, BTM_TERMINATE_STAGE_END
OS_SEM_UNLOCK(&pMbss->reconfig_state_lock);
pMbss->reconfig_state_init = TRUE;
```

### 9.3 `MBSS_Reconfig_Deinit` — 反初始化（line 517-529）

```
RTMPReleaseTimer(&pMbss->btm_timer, &Cancelled);
NdisFreeSpinLock(&pMbss->reconfig_state_lock);
pMbss->reconfig_state_init = FALSE;
```

### 9.4 `MBSS_Reconfig_Is_Idle` — 检查是否空闲（line 531-540）

```
OS_SEM_LOCK(&pMbss->reconfig_state_lock);
orig_reconfig_state = pMbss->reconfig_state;
OS_SEM_UNLOCK(&pMbss->reconfig_state_lock);
return (orig_reconfig_state == BSS_RECONFIG_IDLE_STAGE);
```

### 9.5 `MBSS_Reconfig_State_transition` — 状态转移（line 542-645）

**签名**：`VOID MBSS_Reconfig_State_transition(RTMP_ADAPTER *pAd, BSS_STRUCT *pMbss, enum bss_reconfig_state next_state, UINT timeout)`

**核心逻辑**：
1. 安全检查：`!pAd || !pMbss || !pMbss->reconfig_state_init` → return
2. `OS_SEM_LOCK(&pMbss->reconfig_state_lock)`（line 555）
3. `while (pMbss->reconfig_state_bitmap_bypass & (1 << next_state))` — 跳过被 bypass 标记的状态
4. switch 检查转移是否合法（每个 case 只允许特定 next_state）
   - 合法：更新 `pMbss->reconfig_state`，`RTMPCancelTimer`，`MBSS_Reconfig_SM()`，`RTMPSetTimer`
   - 非法：`goto fail_state`
5. line 636-638：`#ifdef RT_CFG80211_SUPPORT` → `mtk_cfg80211_event_reconf_sm(wdev->if_dev, next_state)`
   - **定义**：`cfg80211.c:7582-7611` → 通过 `cfg80211_vendor_event_alloc` 向用户空间发送 vendor event `MTK_NL80211_VENDOR_EVENT_MLO_RECONF`
   - line 7600：`cfg80211_vendor_event_alloc(wiphy, wdev, buflen, MTK_NL80211_VENDOR_EVENT_MLO_RECONF, GFP_KERNEL)`
   - line 7607：`nla_put(skb, MTK_NL80211_VENDOR_ATTR_EVENT_MLO_RECONF_SM, buflen, &reconfig_state)`
   - line 7611：`cfg80211_vendor_event(skb, GFP_KERNEL)`
   - **失败路径**：skb 分配失败（line 7601-7605）或 nla_put 失败（line 7607-7611），均 return -EINVAL 且不回调，错误被**静默丢弃**
6. `OS_SEM_UNLOCK`（line 635 或 line 644）

### 9.6 `MBSS_Reconfig_flow_proc` — 调试接口（line 647-681）

通过 `pAd->OS_Cookie->ioctl_if` 获取当前 BSS，根据 `arg`（0-3）调用 `MBSS_Reconfig_State_transition`

### 9.7 `MBSS_Reconfig_flow_info` — 调试接口（line 683-708）

打印当前 state 值

### 9.8 `MBSS_Reconfig_Process_BTM_STA` — BTM STA 处理（line 710-742）
- 空壳函数，仅打印调试信息，`BSS_RECONFIG_BTM_DISASSOC_STAGE` 和 `BSS_RECONFIG_BTM_TERMINATE_STAGE` 标注 `/*MTI*/`（待实现）

### 9.9 `MBSS_Reconfig_Disconnect_STA` — 断开 STA（line 744-786）
- `BSS_RECONFIG_BTM_TERMINATE_STAGE_END`（line 773-781）：遍历所有 STA，对绑定到当前 wdev 的非 MLO 客户端调用 `APMlmeKickOutSta`
  - **定义**：`ap_mgmt_assoc.c:4388-4427+`
  - 调用链：`MacTableLookup` → `RTMPSendWirelessEvent` → `ApLogEvent` → `MlmeAllocateMemory` → 发送 Disassoc 帧
  - `MlmeAllocateMemory` 失败（line 4419-4420）：return，**分配失败时静默跳过 STA**

### 9.10 `MBSS_Reconfig_SM` — 入队命令（line 788-800）

```
ret = RTEnqueueInternalCmd(pAd, CMDTHREAD_BSS_RECONF_SM, &rMtBssReconfSm, sizeof(struct MT_BSS_RECONF_SM));
```
- **定义**：`cmm_cmd.c:135-194+`
- 分配 `CmdQElmt`，拷贝 buffer，入队到 `pAd->CmdQ`
- 返回 `NDIS_STATUS_SUCCESS` / `NDIS_STATUS_RESOURCES` / `NDIS_STATUS_FAILURE`
- **`ret` 未检查**（line 798-799）

### 9.11 `MBSS_Reconfig_SM_Handler` — 命令处理（line 802-836）

由 cmd 线程调度执行，根据 state 调用：
- `BSS_RECONFIG_COUNTDOWN_STAGE`：仅日志
- `BSS_RECONFIG_COUNTDOWN_STAGE_END`：`MBSS_Reconfig_Disconnect_STA(pAd, (BSS_STRUCT *)wdev->func_dev, ...)` — **wdev->func_dev **类型转换为 BSS_STRUCT**
- `BSS_RECONFIG_BTM_DISASSOC_STAGE`：`MBSS_Reconfig_Process_BTM_STA`（空壳）
- `BSS_RECONFIG_BTM_DISASSOC_STAGE_END`：`MBSS_Reconfig_Disconnect_STA`
- `BSS_RECONFIG_BTM_TERMINATE_STAGE`：`MBSS_Reconfig_Process_BTM_STA`（空壳）
- `BSS_RECONFIG_BTM_TERMINATE_STAGE_END`：`MBSS_Reconfig_Disconnect_STA`

### Reconfig 状态机锁分析
| 位置 | 行号 | 锁类型 | 获取 | 释放 |
|------|------|--------|------|------|
| `MBSS_Reconfig_Init` | 502-512 | `reconfig_state_lock` (spinlock) | line 503 | line 512 |
| `MBSS_Reconfig_TO` | 460-489 | `reconfig_state_lock` | line 460 | line 463/467/471/475/479/483/487（每个 case 内解锁） |
| `MBSS_Reconfig_Is_Idle` | 535-537 | `reconfig_state_lock` | line 535 | line 537 |
| `MBSS_Reconfig_State_transition` | 555-635 | `reconfig_state_lock` | line 555 | line 635（normal）/ line 644（fail_state） |

---

## 汇编：`RtmpOSNetDevAttach` 内部完整流程（rt_linux.c:1822-1992）

```
GET_PAD_FROM_NET_DEV(pAd, pNetDev);
if (pAd->net_dev == pNetDev) {   // 仅主设备走此分支
    设置 MAC 地址（AdminAddress/AdminAddress1/AdminAddress2）
}
RTMP_DRIVER_CFG80211_REGISTER(pNetDev);          // CFG80211 注册

// 设置 net_device_ops：
pNetDevOps->ndo_open = pDevOpHook->open;          // mbss_virtual_if_open
pNetDevOps->ndo_stop = pDevOpHook->stop;          // mbss_virtual_if_close
pNetDevOps->ndo_start_xmit = pDevOpHook->xmit;    // rt28xx_send_packets
pNetDevOps->ndo_do_ioctl = pDevOpHook->ioctl;     // rt28xx_ioctl
pNetDevOps->ndo_set_mac_address = (条件 HOSTAPD_MBSS_SUPPORT)
pNetDevOps->ndo_get_stats = (条件 LINUX)           // RT28xx_get_ether_stats

RT_DEV_PRIV_FLAGS_SET(pNetDev, pDevOpHook->priv_flags); // INT_MBSSID
dev_addr_set(pNetDev, &pDevOpHook->devAddr[0]);          // 设置 MAC

(条件 ACTION_MONITOR_SUPPORT: 特殊路径)

if (RT_CFG80211_SUPPORT && BACKPORT_NOSTDINC)
    cfg80211_register_netdevice(pNetDev);
else
    register_netdevice(pNetDev) 或 register_netdev(pNetDev);  // 取决于 rtnl_locked

netif_stop_queue(pNetDev);
```

---

## 外部边界汇总

以下函数/宏在此仓库中无定义，或定义在 NDIS 抽象层/内核框架中：

| 符号 | 类型 | 边界类型 |
|------|------|----------|
| `NdisZeroMemory` | 函数 | NDIS 抽象层 |
| `NdisCopyMemory` | 函数 | NDIS 抽象层 |
| `NdisMoveMemory` | 函数 | NDIS 抽象层 |
| `NdisAllocateSpinLock` | 函数 | NDIS 抽象层 |
| `NdisFreeSpinLock` | 函数 | NDIS 抽象层 |
| `NdisAcquireSpinLock` | 函数 | NDIS 抽象层 |
| `NdisReleaseSpinLock` | 函数 | NDIS 抽象层 |
| `RTMPFreeNdisPacket` | 函数 | NDIS 抽象层 |
| `os_alloc_mem` / `os_free_mem` | 函数 | OS 抽象层 |
| `os_zero_mem` | 函数 | OS 抽象层 |
| `os_snprintf_error` | 函数 | OS 抽象层 |
| `alloc_etherdev` / `free_netdev` | 函数 | Linux 内核 API |
| `register_netdev` / `unregister_netdevice` | 函数 | Linux 内核 API |
| `rtnl_lock` / `rtnl_unlock` | 函数 | Linux 内核 API |
| `vmalloc` / `vfree` | 函数 | Linux 内核 API |
| `try_module_get` / `module_put` | 宏 | Linux 内核 API |
| `RTMP_OS_NETDEV_GET_PRIV` | 宏 | OS 抽象层 |
| `RTMP_OS_NETDEV_SET_PRIV` | 宏 | OS 抽象层 |
| `RTMP_OS_NETDEV_SET_WDEV` | 宏 | OS 抽象层 |
| `VIRTUAL_IF_INIT/UP/DOWN/DEINIT` | 宏/函数 | OS 抽象层（未 grep 到定义） |
| `archSetExtMbssEnableCR` | 函数指针 | 芯片架构层（chip/ 目录） |
| `archSetMbssHwCRSetting` | 函数指针 | 芯片架构层（chip/ 目录） |
| `cfg80211_vendor_event_alloc` | 函数 | Linux CFG80211 API |
| `cfg80211_vendor_event` | 函数 | Linux CFG80211 API |
| `nla_put` | 函数 | Linux netlink API |
| `rt28xx_send_packets` | 函数 | 外部模块（数据路径） |
| `rt28xx_ioctl` | 函数 | 外部模块（IOCTL 处理） |
| `RT28xx_get_ether_stats` | 函数 | 外部（声明在 ap_mbss_inf.c:53，定义在其他处） |
| `map_make_vend_ie` | 函数 | MAP feature 模块（map.c） |
| `APMlmeKickOutSta` | 函数 | AP MLME 模块（ap_mgmt_assoc.c:4388） |
| `bcn_bpcc_deinit` | 函数 | Beacon 模块（bcn.c 内） |
| `HcAcquireRadioForWdev` | 函数 | HW control 层 |
| `HcAcquireGroupKeyWcid` | 函数 | HW control 层 |
| `hc_get_chip_bcn_max_num` | 函数 | HW control 层 |
| `hc_get_arch_ops` | 函数 | HW control 层 |
| `wlan_config_get_eht_tx_nss` | 函数 | EHT 配置模块（config_eht.c） |
| `wlan_config_set_eht_tx_nss` | 函数 | EHT 配置模块 |
| `wlan_config_get_he_tx_nss` | 函数 | HE 配置模块 |
| `wlan_config_set_he_tx_nss` | 函数 | HE 配置模块 |
| `wlan_operate_exit` | 函数 | BE 协议层（be_basic.c:180） |
| `phy_oper_exit` | 函数 | PHY 操作层 |
| `ht_oper_exit` | 函数 | HT 操作层 |
| `he_oper_exit` | 函数 | HE 操作层 |
| `vht_oper_exit` | 函数 | VHT 操作层 |
| `init_vie_ctrl` | 函数 | vendor.c:432 |
| `deinit_vie_ctrl` | 函数 | vendor.c:461 |
| `RtmpOSNetDevRequestName` | 函数 | OS 抽象层（未 grep 到定义） |

---

## 报告末尾汇总

### 1. 调用链总条数

9 条主链（含子链）：

| 编号 | 入口 | 终点 | 层数 |
|------|------|------|------|
| 链1 | `RT28xx_MBSS_Init` → `MBSS_Init` | → 循环创建虚拟接口 | 4层（inf → ioctl → cfg → mbss.c） |
| 链2 | `mbss_create_vif` | → netdev 创建/注册/wdev 初始化 | 12层以上 |
| 链3 | `mbss_virtual_if_open` | → OS 接口 UP | 3层 |
| 链4 | `mbss_virtual_if_close` | → OS 接口 DOWN | 3层 |
| 链5 | `RT28xx_MBSS_Remove` → `MBSS_Remove` | → 释放所有 MBSS 资源 | 4层 |
| 链6 | `RT28xx_MBSS_IdxGet` | → 线性搜索 BSS | 2层 |
| 链7 | `ext_mbss_hw_cr_enable/disable` | → 架构层函数指针 | 3层 |
| 链8 | `Action_Monitor_*` | → Action Monitor 接口管理 | 3层 |
| 链9 | `MBSS_Reconfig_*` (DOT11_EHT_BE) | → 状态机/定时器/命令队列/Vendor Event | 7层 |

### 2. 涉及文件清单（含行号范围）

| 文件 | 行号范围 | 角色 |
|------|---------|------|
| `ap_mbss_inf.c` | 42-187 | 对外接口层 |
| `ap_mbss.c` | 42-839 | MBSS 核心逻辑 |
| `ap_cfg.c` | 24686-24949 | `RTMP_AP_IoctlHandle` 调度器 |
| `wdev.c` | 83-183, 404-468, 486-555 | wdev 注册/初始化/反初始化 |
| `wifi_sys_info.c` | 1704-1726 | `wifi_mlme_ops_register` |
| `ap_data.c` | 5350-5388 | `ap_wdev_ops` 定义 |
| `ap.c` | 9615-9620 | `ap_fsm_ops_hook` |
| `ap_mgmt_cntl.c` | 107-114 | `ap_cntl_init` |
| `ap_mgmt_auth.c` | 1818-1825 | `ap_auth_init` |
| `ap_mgmt_assoc.c` | 4319-4326, 4388-4427+ | `ap_assoc_init`, `APMlmeKickOutSta` |
| `rt_linux.c` | 1634-1668, 1687-1719, 1778-1799, 1822-2055 | OS 适配层（netdev 创建/销毁/注册/附加） |
| `bcn.c` | 222-253 | `bcn_buf_deinit` |
| `vendor.c` | 432-487 | `init/deinit_vie_ctrl` |
| `be_basic.c` | 180-199 | `wlan_operate_exit` |
| `cmm_asic.c` | 1432-1451 | `AsicSetExtMbssEnableCR` / `AsicSetMbssHwCRSetting` |
| `cmm_cmd.c` | 135-194+ | `RTEnqueueInternalCmd` |
| `cfg80211.c` | 7582-7611 | `mtk_cfg80211_event_reconf_sm` |
| `rt_profile.c` | 553-596 | `get_dev_name_prefix` |
| `rtmp_def.h` | 588-591, 643, 725, 2060 | `MAX_MBSSID_NUM`, `VALID_MBSS`, `VALID_UCAST_ENTRY_WCID`, `INT_MBSSID` |
| `rtmp_comm.h` | 158-159 | `MAIN_MBSSID`, `FIRST_MBSSID` |
| `rtmp_cmd.h` | 121-122 | `CMD_RTPRIV_IOCTL_MBSS_INIT/REMOVE` |
| `cmm_cmd.h` | 158 | `CMDTHREAD_BSS_RECONF_SM` |
| `rtmp_timer.h` | 51-52, 124+ | `GET_TIMER_FUNCTION`, `BUILD_TIMER_FUNCTION` |
| `rtmp.h` | 12337-12340 | `RTEnqueueInternalCmd` 声明 |

### 3. 有条件声明无定义的函数名

| 函数 | 宏条件 | 说明 |
|------|--------|------|
| `RtmpOSNetDevRequestName` | 无条件 | 在 `rt_linux.c:2040` 调用，但 `grep` 未找到 `^` 声明（可能在 OS 抽象头文件中） |
| `VIRTUAL_IF_INIT/UP/DOWN/DEINIT` | 无条件 | 在 `ap_mbss_inf.c` 调用，`grep #define VIRTUAL_IF_INIT` 无结果 — 可能为内联函数或宏在更深层头文件 |
| `bcn_bpcc_deinit` | 无条件 | 在 `bcn.c:250` 调用，未独立 grep 到声明 |
| `HC_STATUS_OK` | 无条件 | 在 `wdev.c:523` 引用 |
| `MTK_NL80211_VENDOR_EVENT_MLO_RECONF` | `RT_CFG80211_SUPPORT` | 在 `cfg80211.c:7600` 引用 |

### 4. 条件编译宏出现位置汇总

| 宏 | 文件:行号 | 作用 |
|----|-----------|------|
| `MBSS_SUPPORT` | `ap_mbss.c:42, 838` | 包裹整个文件 |
| `MBSS_SUPPORT` | `ap_mbss_inf.c:43, 187` | 包裹整个文件 |
| `MBSS_SUPPORT` | `ap_cfg.c:24844, 24881` | 包裹 MBSS 相关 case |
| `DOT11_EHT_BE` | `ap_mbss.c:214, 221, 233, 282, 444, 837` | EHT 空间流 + Reconfig 状态机 |
| `DOT11_HE_AX` | `ap_mbss.c:222, 229` | HE 空间流 |
| `RT_CFG80211_SUPPORT` | `ap_mbss.c:131, 152, 291, 292, 636` | CFG80211 绑定 + 资源释放逻辑 |
| `CONFIG_MAP_SUPPORT` | `ap_mbss.c:153, 158` | EasyMesh MAP 支持 |
| `WIFI_IAP_IW_SET_CHANNEL_FEATURE` | `ap_mbss.c:143, 145` | 信道宽度变更 feature flag |
| `ACTION_MONITOR_SUPPORT` | `ap_mbss.c:298, 367` | Action Monitor 接口 |
| `MT_MAC` | `ap_mbss.c:402, 442` | MTK MAC 硬件控制 |
| `LINUX` | `ap_mbss_inf.c:52, 84, 86` | Linux 特定代码 |
| `CCN34_SPLIT_MAC_SUPPORT` | `rt_linux.c:1780, 1781` | CCN34 分离 MAC 支持 |
| `BACKPORT_NOSTDINC` | `rt_linux.c:1785, 1967` | CFG80211 backport |
| `HOSTAPD_MBSS_SUPPORT` | `rt_linux.c:1885, 1886` | hostapd MBSS MAC 地址设置 |
| `IWCOMMAND_CFG80211_SUPPORT` | `rt_linux.c:2033` | MBSS 接口名分配策略 |
| `VERIFICATION_MODE` | `ap_data.c:5364` | TX 验证模式 |
| `DOT11V_MBSSID_SUPPORT` | `ap_data.c:5373` | 802.11v MBSSID |
| `MAC_REPEATER_SUPPORT` | `wdev.c:164, 117` | MAC 中继器 RxTracking |
| `CONFIG_AP_SUPPORT` | `wdev.c:491, 507` | AP 模式 wdev 属性更新 |
| `CONFIG_STA_SUPPORT` | `wdev.c:508, 518` | STA 模式 wdev 属性更新 |

### 5. 所有函数指针注册和调用位置

#### `ap_wdev_ops`（`wifi_dev_ops` 结构体实例）

注册点：`ap_data.c:5350-5388`
通过 `wdev_ops_register`（`wdev.c:404`）绑定到 wdev → 设置 `wdev->wdev_ops = ops`

| 成员 | 注册值 | 定义位置 | 调用位置 |
|------|--------|---------|---------|
| `tx_pkt_allowed` | `ap_tx_pkt_allowed` | ap_data.c | 数据路径 |
| `fp_tx_pkt_allowed` | `ap_fp_tx_pkt_allowed` | ap_data.c | 数据路径 |
| `send_data_pkt` | `ap_send_data_pkt` | ap_data.c | 数据路径 |
| `send_mlme_pkt` | `ap_send_mlme_pkt` | ap_data.c | MLME 路径 |
| `tx_pkt_handle` | `ap_tx_pkt_handle` | ap_data.c | 数据路径 |
| `open` | `ap_inf_open` | ap_data.c | 接口 UP |
| `close` | `ap_inf_close` | ap_data.c | 接口 DOWN |
| `conn_act` | `ap_conn_act` | ap_data.c | 连接动作 |
| `disconn_act` | `wifi_sys_disconn_act` | wifi_sys_info.c | 断开动作 |

#### `_RTMP_ARCH_OP` 函数指针（芯片架构层）

注册点：不在追溯范围内（在 `chip/mt7992/`、`chip/mt7990/` 等芯片目录内）

| 成员 | 调用位置 | 调用文件 |
|------|---------|---------|
| `archSetExtMbssEnableCR` | `cmm_asic.c:1447-1448` | cmm_asic.c |
| `archSetMbssHwCRSetting` | `cmm_asic.c:1436-1437` | cmm_asic.c |

#### FSM API 函数指针

| 结构体 | 初始化函数 | 位置 |
|--------|-----------|------|
| `wdev->cntl_api` | `ap_cntl_init` | fsm/ap_mgmt_cntl.c:107-114 |
| `wdev->auth_api` | `ap_auth_init` | fsm/ap_mgmt_auth.c:1818-1825 |
| `wdev->assoc_api` | `ap_assoc_init` | fsm/ap_mgmt_assoc.c:4319-4326 |

#### `net_device_ops` 函数指针

注册点：`RtmpOSNetDevAttach`（rt_linux.c:1880-1908）

| 成员 | 值 | 来源 |
|------|----|------|
| `ndo_open` | `pDevOpHook->open` = `mbss_virtual_if_open` | ap_mbss_inf.c:80 |
| `ndo_stop` | `pDevOpHook->stop` = `mbss_virtual_if_close` | ap_mbss_inf.c:81 |
| `ndo_start_xmit` | `pDevOpHook->xmit` = `rt28xx_send_packets` | 外部 |
| `ndo_do_ioctl` | `pDevOpHook->ioctl` = `rt28xx_ioctl` | 外部 |
| `ndo_get_stats` | `pDevOpHook->get_stats` = `RT28xx_get_ether_stats` | 外部 |
| `ndo_set_mac_address` | `pDevOpHook->set_mac_addr`（条件 HOSTAPD_MBSS_SUPPORT） | 外部 |

### 6. 所有返回值没被检查的地方

| 位置 | 行号 | 调用 | 返回值类型 | 说明 |
|------|------|------|-----------|------|
| `ap_mbss_inf.c` | 87 | `RTMP_AP_IoctlHandle(..., CMD_RTPRIV_IOCTL_MBSS_INIT, ...)` | `INT`（NDIS_STATUS） | 完全丢弃 |
| `ap_mbss_inf.c` | 110 | `RTMP_AP_IoctlHandle(..., CMD_RTPRIV_IOCTL_MBSS_REMOVE, ...)` | `INT`（NDIS_STATUS） | 完全丢弃 |
| `ap_mbss.c` | 161 | `RtmpOSNetDevAttach(...)` | `int`（NDIS_STATUS） | 检查了 ≠ SUCCESS 但仅打印日志，不释放资源 |
| `ap_mbss.c` | 799 | `RTEnqueueInternalCmd(...)` | `NDIS_STATUS`（NTSTATUS） | 赋值给 `ret` 但从未使用 |
| `ap_mbss.c` | 364 | `RT_MOD_DEC_USE_COUNT()` | 无 | 宏无返回值 |
| `RTMP_AP_IoctlHandle` 各 case | 24702+ | 所有子函数调用（如 `RTMPAPPrivIoctlSet` 等） | `INT` | 赋值给 `Status` 后最终被函数返回，但 `RT28xx_MBSS_Init` 等调用者丢弃了该返回值 |

### 7. 所有错误被静默消耗的地方

| 位置 | 行号 | 条件 | 错误处理 |
|------|------|------|---------|
| `mbss_create_vif` | 73 | `dev_name == NULL` | `return`，不设任何错误标记 |
| `mbss_create_vif` | 79 | `os_snprintf_error` 为真 | `return` |
| `mbss_create_vif` | 96 | `VALID_MBSS` 失败 | `return`，**不释放已创建的 pDevNew** |
| `mbss_create_vif` | 165 | `RtmpOSNetDevAttach` 失败 | 仅打印 "failed!!"，**不释放 pDevNew** |
| `ext_mbss_hw_cr_enable` | 415-419 | `!IS_HIF_TYPE(pAd, HIF_MT)` | `return 0`，静默跳过硬件操作 |
| `ext_mbss_hw_cr_disable` | 435-439 | 同上 | 同上 |
| `Action_Monitor_Init` | 335 | `RtmpOSNetDevAttach` 失败 | 仅打印 "net dev attach fail"，不释放资源 |
| `MBSS_Reconfig_State_transition` | 552 | `pAd/pMbss/reconfig_state_init` 任一不满足 | `return`，静默 |
| `MBSS_Reconfig_Process_BTM_STA` | 717 | `pAd/pMbss/reconfig_state_init` 任一不满足 | `return`，静默 |
| `MBSS_Reconfig_Disconnect_STA` | 753 | 同上 | `return`，静默 |
| `MBSS_Reconfig_SM` | 799 | `RTEnqueueInternalCmd` 失败 | `ret` 不检查，静默 |
| `mbss_virtual_if_open` | 142 | `VIRTUAL_IF_UP` 失败 | return -1，**VIRTUAL_IF_DEINIT 未调用** |
| `wdev_init` → `init_vie_ctrl` | vendor.c:446-456 | `os_free_mem`/遍历 | 释放残留链表，无错误返回 |

### 8. 涉及的其他模块名称

| 模块 | 用途 |
|------|------|
| **wdev 模块**（`common/wdev.c`） | wdev 注册/注销/初始化/属性更新 |
| **bcn 模块**（`common/bcn.c`） | Beacon 缓冲区管理 |
| **vendor IE 模块**（`common/vendor.c`） | Vendor IE 控制结构体初始化/清理 |
| **BE 协议层**（`protocol/be_basic.c`） | PHY/HT/VHT/HE 操作状态管理 |
| **cfg80211 模块**（`os/linux/cfg80211/`） | CFG80211 绑定、Vendor Event 上报 |
| **AP FSM 模块**（`common/fsm/`） | cntl/auth/assoc 状态机初始化 |
| **MAP 模块**（`feature/map/`） | EasyMesh 厂商 IE 注入 |
| **EHT/HE 配置模块**（`protocol/be/config_eht.c`） | 空间流配置 |
| **HW Control 层**（`hw_ctrl/`） | 芯片寄存器操作、架构 ops 调用 |
| **命令队列模块**（`common/cmm_cmd.c`） | `RTEnqueueInternalCmd` 内部命令调度 |
| **OS 适配层**（`os/linux/rt_linux.c`） | Linux net_device 生命周期管理 |
| **Profile 配置模块**（`os/linux/rt_profile.c`） | 设备名前缀获取 |
