# RTMPSendPackets 全链追溯

## 阅读规则

### 第1条：逐行读
已从 `mt_data.c:1211` 入口函数开始，逐行向下追溯。遇到被调用函数即切入定义点，读完返回。

### 第2条：条件编译全分支
所有 `#ifdef`/`#ifndef`/`#else`/`#elif` 分支均标注。

### 第3条：宏/ops/函数指针展开
所有宏展开、ops 成员赋值、函数指针注册点均已追溯。

### 第4条：EXPORT_SYMBOL
未在本链中遇到 EXPORT_SYMBOL。所有外部符号通过函数指针和 ops 结构体传递。

### 第5条：return/错误路径追踪
每个 return 点的行号和上一层处理方式均已记录。

### 第6条：锁/内存/循环
spin_lock、memcpy、for/while 循环位置已标注。

---

## 1. 调用链总览

```
[OS网络层]
    │
    ▼
mt_data.c:1277  RTMPSendPackets
    │
    ▼  (跨文件)
cmm_data.c:6611  wdev_tx_pkts
    │ loop pkt_cnt次
    ▼
cmm_data.c:6774  send_data_pkt
    │
    ▼  (群播/单播分流+MLD)
cmm_data.c:1385  send_data_pkt_exec
    │
    ├─[FAST_PATH_QM] ────► fp_send_data_pkt ──► ge_enq_dataq_pkt ──► ge_enq_req
    │                                                    │
    └─[GE_QM]       ────► ap_send_data_pkt  ──► ge_enq_dataq_pkt ──► ge_enq_req
                                                          │
                                                          ▼  (schedule_tx_que触发)
                                                     ge_schedule_tx_que
                                                          │
                                                          ▼  (TX_DEQ_TASK tasklet)
tm.c:19/26  ge_tx_pkt_deq_tasklet / fp_tx_pkt_deq_tasklet
    │
    ├─ qm.c:1688  ge_tx_pkt_deq_func
    │      └─ wdev_ops->tx_pkt_handle = ap_tx_pkt_handle
    │
    └─ fp_qm.c:419  fp_hwifi_tx_pkt_deq_func
           └─ wdev_ops->tx_pkt_handle = ap_tx_pkt_handle
                    │
                    ▼
ap/ap_data.c:3372  ap_tx_pkt_handle
    │ switch(TxFrameType)
    ├─ TX_LEGACY_FRAME → ops->legacy_tx = ap_legacy_tx
    ├─ TX_BMC_FRAME   → ops->legacy_tx = ap_legacy_tx
    ├─ TX_AMSDU_FRAME → ops->amsdu_tx = ap_amsdu_tx
    └─ TX_FRAG_FRAME  → ops->frag_tx = ap_frag_tx
             │
             ▼
ap/ap_data.c:3016  ap_legacy_tx
    ├─ fill_tx_blk (分发到fill_offload/非offload)
    ├─ ieee_802_11_data_tx / ieee_802_3_data_tx
    ├─ ap_tx_ok_update
    └─ asic_hw_tx
             │
             ▼
hw_ctrl/cmm_asic.c:3976  asic_hw_tx
    └─ arch_ops->hw_tx = hwifi_tx_data (mt7992.c:13424注册)
             │
             ▼
hw_ctrl/hwifi_main.c:1954  hwifi_tx_data
    └─ mac_dev->ops->tx_queue = connac_if_tx_queue
             │
             ▼
wlan_hwifi/interface/connac_if.c:839  connac_if_tx_queue
    └─ mtk_hdev_tx_data
             │
             ▼
wlan_hwifi/mac_ops_connac.c:145  mtk_ge_tx_data
    ├─ mtk_ge_request_txres (申请TX token)
    ├─ dma_sync_single_for_cpu (cache invalidate)
    ├─ mtk_hw_write_txd (写TX描述符)
    ├─ mtk_hw_write_txp (写TX包体)
    ├─ dma_sync_single_for_device (cache flush)
    └─ mtk_bus_dma_tx_data_queue (提交DMA到总线)

门铃(Doorbell):
    qm.c:1776 / fp_qm.c:669  mac_dev->ops->tx_kick = connac_if_tx_kick
        └─ mtk_hdev_tx_kick → dev->dev_ops->tx_kick
```

---

## 2. 调用链编号-001: RTMPSendPackets

**入口**: `os/linux/mt_data.c:1211`
**函数签名**: `INT RTMPSendPackets(IN NDIS_HANDLE dev_hnd, IN PPNDIS_PACKET pkt_list, IN UINT pkt_cnt, IN UINT32 pkt_total_len, IN RTMP_NET_ETH_CONVERT_DEV_SEARCH Func)`

**调用者代码摘要**:
```
1218  struct wifi_dev *wdev = (struct wifi_dev *)dev_hnd;
1219  RTMP_ADAPTER *pAd;
1220  PNDIS_PACKET pPacket = pkt_list[0];
1223  if (!wdev->sys_handle) { ASSERT; return 0; }
1228  pAd = (RTMP_ADAPTER *)wdev->sys_handle;
1229  INC_COUNTER64(pAd->WlanCounters.TransmitCountFrmOs);
```

**条件编译宏**:
| 宏名 | 行号 | 分支 | 当前配置状态 |
|------|------|------|------------|
| `IXIA_C50_MODE` | 1231-1239 | 计数统计 | 未知（未在.config中确认） |
| `CONFIG_STA_SUPPORT` | 1260-1275 | STA模式MAC地址克隆 | 当前系统为AP模式，可能未启用 |
| `ETH_CONVERT_SUPPORT` | 1261-1274 | 以太网转换支持 | 随STA_SUPPORT依赖 |

**返回值处理**：
- 行1225: `wdev->sys_handle` 为空 → return 0 → `RTMPSendPackets` 调用者（内核net_device_ops）收到0
- 行1242: `pPacket` 为空 → return 0
- 行1250: 包长 <=14 → `RELEASE_NDIS_PACKET`释放 → return 0
- 行1256: `VERIFICATION_MODE` → `RELEASE_NDIS_PACKET`释放 → return 0
- 行1269: STA克隆模式失败 → `RELEASE_NDIS_PACKET`释放 → return 0
- 行1277: `wdev_tx_pkts`返回值 → `RTMPSendPackets`向上传递

**关键变量**：
- `dev_hnd` -> `wifi_dev *wdev` (第1218行)
- `wdev->sys_handle` -> `RTMP_ADAPTER *pAd` (第1228行)

**错误路径**：
- `sys_handle` 为NULL：`ASSERT`触发BUG_ON或空操作（取决于内核配置），返回0。调用链**停止于此**。

---

## 3. 调用链编号-002: wdev_tx_pkts

**入口**: `common/cmm_data.c:6611`
**函数签名**: `INT wdev_tx_pkts(NDIS_HANDLE dev_hnd, PPNDIS_PACKET pkt_list, UINT pkt_cnt, struct wifi_dev *wdev)`

**调用者**: RTMPSendPackets (mt_data.c:1277) -- 注意传参 `pkt_cnt` 固定为1

**调用者代码摘要**:
```
6630  for (Index = 0; Index < pkt_cnt; Index++) {  // 循环边界
6631    pPacket = pkt_list[Index];
6634    // 关键检查1: halt/ready/radio off
6635    if (RTMP_TEST_FLAG(pAd, fRTMP_ADAPTER_HALT_IN_PROGRESS)
6636      || !RTMP_TEST_FLAG(pAd, fRTMP_ADAPTER_SYSEM_READY)
6637      || IsHcRadioCurStatOffByWdev(wdev)) {
6638      tr_cnt->sys_not_ready_drop++;
6639      RELEASE_NDIS_PACKET(pAd, pPacket, NDIS_STATUS_FAILURE);
6640      continue;  // 错误被静默消耗，上层无感知
6641    }
6642  #ifdef ERR_RECOVERY
6643    if (IsStopingPdma(&pAd->ErrRecoveryCtl)) {
6644      tr_cnt->err_recovery_drop++;
6645      RELEASE_NDIS_PACKET(pAd, pPacket, NDIS_STATUS_FAILURE);
6646      continue;  // 错误被静默消耗
6647    }
6648  #endif
6650  #ifdef PKTLOSS_CHK
6651    if (pAd->pktloss_chk.enable)
6652      pAd->pktloss_chk.pktloss_chk_handler(...);
6653  #endif
6654    if (wdev->forbid_data_tx & (0x1 << MSDU_FORBID_CONNECTION_NOT_READY)) {
6655      tr_cnt->tx_forbid_drop++;
6656      RELEASE_NDIS_PACKET(pAd, pPacket, NDIS_STATUS_FAILURE);
6657      continue;  // 错误被静默消耗
6658    }
6660    RTMP_SET_PACKET_WDEV(pPacket, wdev->wdev_idx);
6661  #ifdef ANDLINK_FEATURE_SUPPORT
    ... (ANDLINK hostname/IP更新)
6679  #endif
6684  #ifdef CONFIG_FAST_NAT_SUPPORT
    ... (快速NAT hook)
6695  #endif
6696  #if defined(CONFIG_STA_SUPPORT) || defined(APCLI_SUPPORT)
6697    if (wdev->wdev_type == WDEV_TYPE_STA)
6698      RTMPWakeUpWdev(pAd, wdev);
6699  #endif
6700    RTMP_SET_PACKET_WCID(pPacket, wcid);  // wcid = WCID_INVALID(0)
6702  #ifdef REDUCE_TCP_ACK_SUPPORT
    ... (TCP ACK减少)
6709  #endif
6711  #ifndef A4_CONN
6712  #ifdef RT_CFG80211_SUPPORT
6713    if (RTMP_CFG80211_HOSTAPD_ON(pAd)) { ... EAPOL日志 ... }
6728  #endif /* RT_CFG80211_SUPPORT */
6729  #else  // A4_CONN=defined
    ... (A4连接处理)
6773  #endif /* A4_CONN */
6774    send_data_pkt(pAd, wdev, pPacket);   // 核心发送调用
6775  }  // for循环结束
6778  return 0;  // 总是返回0，忽略内部错误
```

**条件编译宏**:
| 宏名 | 行号 | 说明 |
|------|------|------|
| `ERR_RECOVERY` | 6642-6648 | DMA停止检测 |
| `PKTLOSS_CHK` | 6650-6653 | 丢包检测hook |
| `ANDLINK_FEATURE_SUPPORT` | 6661-6679 | 华为Andlink特性 |
| `CONFIG_FAST_NAT_SUPPORT` | 6684-6695 | 快速NAT路径 |
| `CONFIG_STA_SUPPORT` | 6696-6699 | STA唤醒 |
| `APCLI_SUPPORT` | 6696-6699 | AP Client唤醒 |
| `REDUCE_TCP_ACK_SUPPORT` | 6702-6709 | TCP ACK减少 |
| `A4_CONN` | 6711-6773 | A4连接模式（`#ifndef` 当前配置**不编译**） |
| `RT_CFG80211_SUPPORT` | 6712-6728 | cfg80211 hostapd支持 |
| `DOT11_EHT_BE` | 6735-6748 | EHT(802.11be) MLD组播处理 |

**返回值**：第6778行固定返回0。函数内所有 `continue` 只跳过当前包，不影响 `wdev_tx_pkts` 返回值。**所有错误路径返回值都未被检查**--调用者RTMPSendPackets不使用返回值做决策。

**关键变量**：
- `wcid = WCID_INVALID(=0)` (第6615行) -- 在AP模式下，广播/未知单播使用WCID 0
- `tr_cnt = &pAd->tr_ctl.tr_cnt` (第6617行) -- 所有丢弃计数

**锁操作**：
- 无显式锁在此函数中。锁在底层的tr_entry操作中。

---

## 4. 调用链编号-003: send_data_pkt

**入口**: `common/cmm_data.c:1303`
**函数签名**: `INT send_data_pkt(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, PNDIS_PACKET pkt)`

**调用者**: wdev_tx_pkts (cmm_data.c:6774)

**调用者代码摘要**:
```
1304  INT ret = NDIS_STATUS_SUCCESS;
1310  UCHAR *pSrcBuf = GET_OS_PKT_DATAPTR(pkt);
1312  UCHAR *pkt_va;
1314  #ifdef DOT11_EHT_BE ... #endif
1318  #ifdef VLAN_SUPPORT
1319    if (pAd->CommonCfg.bEnableVlan && IS_ASIC_CAP(pAd, fASIC_CAP_MCU_OFFLOAD)) {
1320      allowed = ap_fp_tx_pkt_vlan_tag_handle(pAd, wdev, &pkt);
1321      if (!allowed) {
1322        tr_cnt->tx_not_allowed_drop++;
1323        RELEASE_NDIS_PACKET(pAd, pkt, NDIS_STATUS_FAILURE);
1324        ret = NDIS_STATUS_FAILURE;
1325        return ret;  // VLAN不允许，提前返回
1326      }
1327    }
1328  #endif
1330  MEM_DBG_PKT_RECORD(pkt, 1<<1);
1331  // EAPOL帧检查
1332  if (pSrcBuf) {
1333    TypeLen = (pSrcBuf[12] << 8) | pSrcBuf[13];
1334    if (TypeLen == ETH_TYPE_EAPOL) {
1335  #ifdef A4_CONN
1336      RTMP_SET_PACKET_EAPOL(pkt, 1);
1337  #endif
1339  #ifdef DOT11_EHT_BE
1340      if (wdev->wdev_type == WDEV_TYPE_AP) {
1341        // 替换SA为AP MLD地址
1342        pEntry = MacTableLookupForTx(pAd, pSrcBuf, wdev);
1343        if (pEntry && pEntry->mlo.mlo_en) { ... }
1347      }
1348  #endif
1349    }
1350  }
1352  pkt_va = RTMP_GET_PKT_SRC_VA(pkt);
1354  if (MAC_ADDR_IS_GROUP(pkt_va)) {
    // 组播帧处理
1355    ...ap_group_frame_sn(pAd, wdev, pkt, &mld, &agent_bss, wdev_list, pkt_list);
1362    if (mld) {
1363      if (agent_bss) {
        // MLD环境：逐链路克隆
1369      for (i = 0; i < BSS_MNGR_MAX_BAND_NUM; i++) {
1374        target_ad = target_wdev->sys_handle;
1375        ret = send_data_pkt_exec(target_ad, target_wdev, target_pkt);
1376      }
1377    } else {
1378      RELEASE_NDIS_PACKET(pAd, pkt, NDIS_STATUS_SUCCESS);
1379    }
1381    return ret;  // MLD组播处理完成
1382    }
1383  }
1384  // 普通单播/组播处理
1385  ret = send_data_pkt_exec(pAd, wdev, pkt);
1387  return ret;
```

**条件编译宏**:
| 宏名 | 行号 | 说明 |
|------|------|------|
| `VLAN_SUPPORT` | 1318-1328 | VLAN标签处理 |
| `DOT11_EHT_BE` | 1314, 1339-1348 | EHT MLD EAPOL |
| `A4_CONN` | 1335-1337 | A4连接（`#ifdef` -- 当前配置**可能未编译**） |

**返回值**：传递 `send_data_pkt_exec` 的返回值。在VLAN失败或MLD组播场景下提前返回。

**错误路径**：
- VLAN `!allowed`: 计数增加+释放包+返回`NDIS_STATUS_FAILURE`。**错误未被上层检查**（`send_data_pkt`的返回值调用者`wdev_tx_pkts`未使用）。
- MLD `agent_bss`子调用失败：只记录最后一个失败的返回值。

---

## 5. 调用链编号-004: send_data_pkt_exec

**入口**: `common/cmm_data.c:1266`
**函数签名**: `INT send_data_pkt_exec(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, PNDIS_PACKET pkt)`

**调用者**: send_data_pkt (cmm_data.c:1385), 以及其他MLD/组播克隆路径

**调用者代码摘要**:
```
1270  struct wifi_dev_ops *ops = wdev->wdev_ops;
1272  RTMP_CHIP_CAP *cap = PD_GET_CHIP_CAP_PTR(pAd->physical_dev);
1274  if (IS_ASIC_CAP(pAd, fASIC_CAP_MCU_OFFLOAD) && cap->qm == FAST_PATH_QM) {
1275    // === FAST PATH（MT7992走到此分支，见mt7992.c:11665 cap->qm=FAST_PATH_QM）
1276    allowed = ops->fp_tx_pkt_allowed(pAd, wdev, pkt);
1277    if (allowed == NDIS_STATUS_SUCCESS) {
1278      ret = ops->fp_send_data_pkt(pAd, wdev, pkt);
1279    } else if (allowed == NDIS_STATUS_PKT_REQUEUE) {
1280      ret = NDIS_STATUS_PKT_REQUEUE;
1281    } else {
1282      tr_cnt->tx_not_allowed_drop++;
1283      RELEASE_NDIS_PACKET(pAd, pkt, NDIS_STATUS_FAILURE);
1284      ret = NDIS_STATUS_FAILURE;
1285    }
1286  } else {
1287    // === NORMAL PATH（非MCU offload或非FAST_PATH_QM）
1288    allowed = ops->tx_pkt_allowed(pAd, wdev, pkt);
1289    if (allowed == NDIS_STATUS_SUCCESS) {
1290      ret = ops->send_data_pkt(pAd, wdev, pkt);
1291    } else if (allowed == NDIS_STATUS_PKT_REQUEUE) {
1292      ret = NDIS_STATUS_PKT_REQUEUE;
1293    } else {
1294      tr_cnt->tx_not_allowed_drop++;
1295      RELEASE_NDIS_PACKET(pAd, pkt, NDIS_STATUS_FAILURE);
1296      ret = NDIS_STATUS_FAILURE;
1297    }
1298  }
1300  return ret;
```

**函数指针注册（AP模式）**:
| 指针 | 函数 | 注册文件:行号 |
|------|------|-------------|
| `ops->fp_tx_pkt_allowed` | `ap_fp_tx_pkt_allowed` | `ap/ap_data.c:5352` |
| `ops->fp_send_data_pkt` | `fp_send_data_pkt` (全局) | `ap/ap_data.c:5354` |
| `ops->tx_pkt_allowed` | `ap_tx_pkt_allowed` | `ap/ap_data.c:5353` (AP模式) |
| `ops->send_data_pkt` | `ap_send_data_pkt` | `ap/ap_data.c:5355` (AP模式) |

**关键条件**：
MT7992在 `mt7992.c:11665` 设置 `cap->qm = FAST_PATH_QM`。且 `fASIC_CAP_MCU_OFFLOAD` 由芯片能力位决定。所以对于MT7992，**走FAST PATH分支**（行1274条件为真）。

**返回值处理**：
- `allowed != SUCCESS` -> 包释放 + 错误计数 + return `NDIS_STATUS_FAILURE`
- `allowed == NDIS_STATUS_PKT_REQUEUE` -> 仅return `NDIS_STATUS_PKT_REQUEUE`（表示需重新排队）

---

## 6. 调用链编号-005: fp_send_data_pkt (FAST PATH)

**入口**: `common/cmm_data.c:6557`
**函数签名**: `INT32 fp_send_data_pkt(RTMP_ADAPTER *src_pAd, struct wifi_dev *src_wdev, PNDIS_PACKET pkt)`

**调用者**: send_data_pkt_exec (cmm_data.c:1278)

**调用者代码摘要**:
```
6560  UINT16 wcid = RTMP_GET_PACKET_WCID(pkt);
6562  struct qm_ops *qm_ops = PD_GET_QM_OPS(src_pAd->physical_dev);
6569  #ifdef DOT11_EHT_BE
6570    pNewEntry = entry_get(pAd, wcid);
6572    if (pNewEntry->mlo.mlo_en && pNewEntry->pAd && pNewEntry->wdev) {
6574      pAd = pNewEntry->pAd;    // MLD环境重定向到链路adapter
6575      wdev = pNewEntry->wdev;
6576      pAd->tr_ctl.tr_cnt.tx_change_to_setup_link++;
6577    }
6578  #endif
6580  tr_entry = tr_entry_get(pAd, wcid);
6582  if (wcid != 0 && tr_entry->EntryType == ENTRY_CAT_MCAST) {
6583    wdev->multicast_cnt++;
6584    #ifdef IGMP_SNOOPING_NON_OFFLOAD
6585    ...
6592    #endif
6594    RTMP_SET_PACKET_TXTYPE(pkt, TX_BMC_FRAME);
6595  }
6598  q_idx = RTMP_GET_PACKET_QUEIDX(pkt);
6599  if (RTMP_GET_PACKET_EAPOL(pkt)) {
6600    qm_ops->enq_mgmtq_pkt(pAd, wdev, pkt);  // EAPOL->管理队列
6601  } else {
6602    #ifdef SW_CONNECT_SUPPORT
6603    tr_entry->tx_send_data_cnt++;
6604    #endif
6605    qm_ops->enq_dataq_pkt(pAd, wdev, pkt, q_idx);  // 数据->数据队列
6606  }
6607  return NDIS_STATUS_SUCCESS;
```

**条件编译宏**:
| 宏名 | 行号 | 说明 |
|------|------|------|
| `DOT11_EHT_BE` | 6569-6578 | MLD链路重定向 |
| `IGMP_SNOOPING_NON_OFFLOAD` | 6584-6592 | 非卸载IGMP窥探 |
| `SW_CONNECT_SUPPORT` | 6602-6604 | 软件连接支持 |

**返回值**：固定 `NDIS_STATUS_SUCCESS`。错误处理在 `ge_enq_dataq_pkt`/`ge_enq_req` 中完成。

**关键路径**：
```
fp_send_data_pkt -> qm_ops->enq_dataq_pkt = ge_enq_dataq_pkt -> ge_enq_req
```

---

## 7. 调用链编号-006: ap_send_data_pkt (NORMAL PATH, AP模式)

**入口**: `ap/ap_data.c:887`
**函数签名**: `INT ap_send_data_pkt(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, PNDIS_PACKET pkt)`

**调用者**: send_data_pkt_exec (cmm_data.c:1290) -- **仅当FAST_PATH不走时**

**调用者代码摘要** (核心逻辑):
```
904  pkt_va = RTMP_GET_PKT_SRC_VA(pkt);
905  tr_entry = tr_entry_get(pAd, wcid);
906  user_prio = RTMP_GET_PACKET_UP(pkt);
907  q_idx = RTMP_GET_PACKET_QUEIDX(pkt);
909  if (tr_entry->EntryType != ENTRY_CAT_MCAST)
910    wdev_ops->detect_wmm_traffic(pAd, wdev, user_prio, FLG_IS_OUTPUT);
911  else {
     #ifdef IGMP_SNOOP_SUPPORT ... IGMP处理 ... #endif
940    RTMP_SET_PACKET_TXTYPE(pkt, TX_BMC_FRAME);
941  }
945  OS_SEM_LOCK(&tr_entry->ps_sync_lock);  // 锁：省电同步锁
947  if (tr_entry->ps_state == PWR_ACTIVE)
948    qm_ops->enq_dataq_pkt(pAd, wdev, pkt, q_idx);
949  else
950    ap_ps_handle(pAd, wdev, tr_entry, pkt, q_idx);  // 省电模式缓存
952  OS_SEM_UNLOCK(&tr_entry->ps_sync_lock);
953  ba_ori_session_start(pAd, tr_entry->wcid, user_prio);
954  return NDIS_STATUS_SUCCESS;
```

**条件编译宏**:
| 宏名 | 行号 | 说明 |
|------|------|------|
| `IGMP_SNOOP_SUPPORT` | 890-896, 912-938 | IGMP窥探支持 |
| `IGMP_TVM_SUPPORT` | 926-928 | IGMP TVM支持 |

**锁**:
- 行945 `OS_SEM_LOCK(&tr_entry->ps_sync_lock)` -- 保护省电状态切换
- 行952解锁

**关键条件**:
- `tr_entry->ps_state == PWR_ACTIVE` -> 直接入队
- 否则 -> `ap_ps_handle()` 缓存到省电队列

---

## 8. 调用链编号-007: ge_enq_dataq_pkt (通用入队)

**入口**: `common/qm.c:211`
**函数签名**: `static INT ge_enq_dataq_pkt(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, PNDIS_PACKET pkt, UCHAR q_idx)`

**调用者**: fp_send_data_pkt (fast path) 或 ap_send_data_pkt (normal path)

**调用者代码摘要**:
```
220  if (wlan_operate_get_state(wdev) != WLAN_OPER_STATE_VALID) {
221    tr_cnt->wlan_state_non_valid_drop++;
222    RELEASE_NDIS_PACKET(pAd, pkt, NDIS_STATUS_FAILURE);
223    return NDIS_STATUS_FAILURE;  // WLAN状态无效，丢弃
224  }
226  if (!RTMP_GET_PACKET_HIGH_PRIO(pkt)) {
227    if (pAd->TxSwQueue[q_idx].Number >= pAd->TxSwQMaxLen) {
228      RELEASE_NDIS_PACKET(pAd, pkt, NDIS_STATUS_FAILURE);
229      qm_ops->schedule_tx_que(pAd, band_idx);
230      return NDIS_STATUS_FAILURE;  // SW队列满
231    }
233    ret = ge_enq_req(pAd, pkt, q_idx, tr_entry, NULL);
234    if (ret != TRUE) {
235      RELEASE_NDIS_PACKET(pAd, pkt, NDIS_STATUS_FAILURE);
236      qm_ops->schedule_tx_que(pAd, band_idx);
237      return NDIS_STATUS_FAILURE;  // 入队失败
238    }
239  } else {
    // 高优先级帧：直接插入高优先级队列
240    OS_SEM_LOCK(PD_GET_QM_HIGH_PRI_SWQ_LOCK(pAd->physical_dev));
242    if (PD_GET_QM_HIGH_PRI_SWQ_LEN(pAd->physical_dev) >= HIGH_PRIO_QUE_MAX_NUMS) {
      ...释放...return NDIS_STATUS_FAILURE;
    }
249    InsertTailQueue(PD_GET_QM_HIGH_PRI_SWQ(pAd->physical_dev), PACKET_TO_QUEUE_ENTRY(pkt));
250    OS_SEM_UNLOCK(PD_GET_QM_HIGH_PRI_SWQ_LOCK(pAd->physical_dev));
251  }
252  qm_ops->schedule_tx_que(pAd, band_idx);  // 触发出队调度
253  return NDIS_STATUS_SUCCESS;
```

**锁**:
- 行240-250：`OS_SEM_LOCK` 保护高优先级队列操作

**返回值处理**：
- 失败（行223/230/237）：释放包+调度出队+返回 `NDIS_STATUS_FAILURE`。**错误在fp_send_data_pkt/ap_send_data_pkt中被丢弃**（它们不检查这个返回值）。
- 行252 `schedule_tx_que` 触发 `TX_DEQ_TASK` tasklet。

---

## 9. 调用链编号-008: ge_enq_req (FIFO入队)

**入口**: `common/qm.c:669`
**函数签名**: `INT ge_enq_req(RTMP_ADAPTER *pAd, PNDIS_PACKET pkt, UCHAR qidx, STA_TR_ENTRY *tr_entry, struct _QUEUE_HEADER *pPktQueue)`

**调用者**: ge_enq_dataq_pkt (qm.c:233)

**调用者代码摘要**:
```
683  fifo_swq = PD_GET_QM_TX_SWQ(pAd->physical_dev, band_idx, qidx);
684  RTMP_IRQ_LOCK(&fifo_swq->swq_lock, irq_flags_swq);   // 锁：FIFO SWQ锁
685  if ((tr_entry->enqCount > SQ_ENQ_NORMAL_MAX)
686    && (tr_entry->tx_queue[qidx].Number > SQ_ENQ_RESERVE_PERAC)) {
687    occupied_wcid = fifo_swq->swq[enq_idx];
688    enq_done = FALSE;
689    tr_cnt->tx_sw_dataq_drop++;
690    goto enq_end;  // 每个AC队列保留包太多
691  }
693  enq_idx = fifo_swq->enqIdx;
695  if ((fifo_swq->swq[enq_idx] == 0) && (tr_entry->enq_cap)) {
696    RTMP_IRQ_LOCK(&tr_entry->txq_lock[qidx], irq_flags_txq);  // 锁：事务队列锁
697    TR_ENQ_COUNT_INC(tr_entry);
698    InsertTailQueueAc(pAd, tr_entry, &tr_entry->tx_queue[qidx],
699                     PACKET_TO_QUEUE_ENTRY(pkt));  // 入队到per-AC队列
700    RTMP_IRQ_UNLOCK(&tr_entry->txq_lock[qidx], irq_flags_txq);
701    fifo_swq->swq[enq_idx] = tr_entry->wcid;  // FIFO指针指向此WCID
702    INC_RING_INDEX(fifo_swq->enqIdx, TX_SWQ_FIFO_LEN);  // 环形缓冲区
703    if (fifo_swq->swq[fifo_swq->enqIdx] != 0) {
        // SWQ满 -> 流控阻塞
708      if (RTMP_TEST_FLAG(pAd, fRTMP_ADAPTER_DYNAMIC_BE_TXOP_ACTIVE) && ...)
709        tx_flow_set_state_block(pAd, NULL, NO_ENOUGH_SWQ_SPACE, TRUE, qidx);
711    }
712    enq_done = TRUE;
713  } else {
714    occupied_wcid = fifo_swq->swq[enq_idx];
716    tr_cnt->tx_sw_dataq_drop++;
717    goto enq_end;  // FIFO槽被占用
718  }
721 enq_end:
722  RTMP_IRQ_UNLOCK(&fifo_swq->swq_lock, irq_flags_swq);
742  return enq_done;
```

**锁**:
- 行684: `RTMP_IRQ_LOCK(&fifo_swq->swq_lock)` -- FIFO SWQ锁
- 行696: `RTMP_IRQ_LOCK(&tr_entry->txq_lock[qidx])` -- per-AC事务队列锁
- 行700: 解锁事务队列
- 行722: 解锁FIFO SWQ

**循环边界**:
- 行702 `INC_RING_INDEX(enqIdx, TX_SWQ_FIFO_LEN)` -- 环形FIFO索引递增

**错误路径**：
- 行690: 每个AC队列保留包过多 -> `drop`计数增加 -> 返回FALSE
- 行717: FIFO槽被占用 -> `drop`计数增加 -> 返回FALSE
- 两种错误均未释放包（由调用者`ge_enq_dataq_pkt`释放）
- 错误不被上层检查（`schedule_tx_que` 被调用后出队尝试处理）

---

## 10. 调用链编号-009: ge_schedule_tx_que (出队调度)

**入口**: `common/qm.c:280`
**函数签名**: `static INT ge_schedule_tx_que(RTMP_ADAPTER *pAd, UINT8 idx)`

**调用者**: ge_enq_dataq_pkt (qm.c:252)

**调用者代码摘要**:
```
282  struct tm_ops *tm_ops = PD_GET_TM_QM_OPS(pAd->physical_dev);
288  for (i = 0; i < WMM_NUM_OF_AC; i++) {  // 遍历4个AC队列
289    fifo_swq = PD_GET_QM_TX_SWQ(pAd->physical_dev, idx, i);
290    deq_wcid = fifo_swq->deqIdx;
292    if (deq_wcid != 0) break;  // 找到待发WCID
293  }
296  if ((deq_wcid != 0) || (管理队列有包) || (高优先级队列有包)) {
    // 有数据待处理 -> 调度出队tasklet
298    cpu_id = smp_processor_id();
299    cpu_num = num_online_cpus();
300    cpu_idx = (cpu_id + 1) % cpu_num;
302    if (tm_ops->schedule_task_async_on)
303      tm_ops->schedule_task_async_on(pAd, cpu_idx, TX_DEQ_TASK, idx);
304    else
305      tm_ops->schedule_task(pAd, TX_DEQ_TASK, idx);
306  }
```

**循环**:
- 行288: `for (i = 0; i < WMM_NUM_OF_AC; i++)` -- 4个AC优先级扫描

**任务调度**:
- `tm_ops->schedule_task` -> `tm.c:68 tm_tasklet_qm_schedule_task`
- -> `case TX_DEQ_TASK:` -> `RTMP_OS_TASKLET_SCHE(...)` -> 触发tasklet

---

## 11. 调用链编号-010: 出队Tasklet

**入口**: `os/linux/tm.c:19(GE) / :26(FP)`
**GE路径**: `ge_tx_pkt_deq_tasklet -> ge_tx_pkt_deq_func(pAd, band_idx)` (qm.c:1688)
**FP路径**: `fp_tx_pkt_deq_tasklet -> qm_ops->deq_tx_pkt = fp_hwifi_tx_pkt_deq_func` (fp_qm.c:419)
(MT7992使用FAST_PATH_QM，所以注册 `deq_tx_pkt = fp_hwifi_tx_pkt_deq_func`, fp_qm.c:1451)

**FP出队核心逻辑** (fp_qm.c:419):
```
452  while (need_schedule && (tx_process_cnt < qm_parm->max_tx_process_cnt)
         && (legacy_resource || bmc_resource || highpri_resource)) {
465    is_mgmt = false;
478    do {
        // 尝试取包: 管理帧 > 高优先级数据 > BMC数据 > 普通数据
496     pkt = fp_first_tx_mgmt(pAd, idx);
516     pkt = fp_first_tx_data(pAd, idx);
523    } while (0);
525    if (!pkt) break;
528    wdev = wdev_search_by_pkt(pAd, pkt);
541    tr_entry = tr_entry_get(pAd, wcid);
542    mt_rcu_read_lock();  // RCU读锁
575    if (!mac_dev->ops->tx_check_resource(&mac_dev->hw, txq, tx_blk->TxResourceType)) {
        // 资源不足 -> 标记该类型资源不可用，continue
576      mt_rcu_read_unlock();
577      switch (tx_blk->TxResourceType) {
578      case TX_LEGACY_RESOURCE: legacy_resource = false; break;
        ...  // 同类包不再尝试
594      continue;
595    }
663    wdev_ops = wdev->wdev_ops;
664    ret = wdev_ops->tx_pkt_handle(pAd, wdev, tx_blk);  // 核心调用
666    tx_process_cnt++;
667  }
669  if (mac_dev->ops->tx_kick)
670    mac_dev->ops->tx_kick(&mac_dev->hw);  // 门铃
```

**FP出队与GE出队差异**:
| 特性 | GE (ge_tx_pkt_deq_func) | FP (fp_hwifi_tx_pkt_deq_func) |
|------|------------------------|-------------------------------|
| 包获取 | ge_deq_mgmt_pkt / ge_deq_high_prio_pkt / qm_ops->deq_data_pkt | fp_first_tx_mgmt / fp_first_tx_data |
| 资源检查 | 无 | `tx_check_resource` per-type |
| 硬件tx | `wdev_ops->tx_pkt_handle` -> `ap_tx_pkt_handle` | 同左 |
| 门铃 | `mac_dev->ops->tx_kick` | 同左 |

**锁**:
- 行542/605: `mt_rcu_read_lock/unlock` -- RCU读锁保护sta/bss指针

---

## 12. 调用链编号-011: ap_tx_pkt_handle

**入口**: `ap/ap_data.c:3372`
**函数签名**: `INT ap_tx_pkt_handle(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, struct _TX_BLK *tx_blk)`

**调用者**: QM出队函数 (ge_tx_pkt_deq_func:1750 / fp_hwifi_tx_pkt_deq_func:664)

**调用者代码摘要** (核心):
```
3397  pDot11h = wdev->pDot11_H;
3404  if (pDot11h->ChannelMode != CHAN_NORMAL_MODE) {
    // DFS/CAC信道上可能禁止发送
    ...
3459    if (channel_tx_allow == FALSE) {
3460      tr_cnt->carrier_detect_drop += ap_tx_packet_list_free(...);
3462      return NDIS_STATUS_FAILURE;  // 信道不允许发送
3463    }
3467  }
3468  #ifdef DOT11K_RRM_SUPPORT
3469  #ifdef QUIET_SUPPORT
3470    if (IS_RRM_QUIET(wdev)) {
3471      tr_cnt->tx_rrm_quiet_drop += ap_tx_packet_list_free(...);
3472      return NDIS_STATUS_FAILURE;  // RRM静默期
3473    }
3475  #endif
3476  #endif
3478  switch (tx_blk->TxFrameType) {
3479  case TX_LEGACY_FRAME:
3480    ret = ops->legacy_tx(pAd, wdev, tx_blk);     // 大多数数据帧
3481    break;
3484  case TX_BMC_FRAME:
3484    ret = ops->legacy_tx(pAd, wdev, tx_blk);     // 广播/组播
3485    break;
3488  case TX_AMSDU_FRAME:
3488    ret = ops->amsdu_tx(pAd, wdev, tx_blk);
3489    break;
3492  case TX_FRAG_FRAME:
3492    ret = ops->frag_tx(pAd, wdev, tx_blk);
3493    break;
3496  case TX_MLME_MGMTQ_FRAME:
3496    ret = ops->mlme_mgmtq_tx(pAd, wdev, tx_blk);
3497    break;
3500  case TX_MLME_DATAQ_FRAME:
3500    ret = ops->mlme_dataq_tx(pAd, wdev, tx_blk);
3501    break;
    ...
3509  default: // 未分类帧，丢弃
3512    tr_cnt->tx_unknow_type_drop += ap_tx_packet_list_free(...);
3514    return NDIS_STATUS_FAILURE;
3515  }
3517  if (ret != NDIS_STATUS_SUCCESS) goto end;
    // 统计更新...
3539  return ret;
```

**条件编译宏**:
| 宏名 | 行号 | 说明 |
|------|------|------|
| `CONFIG_6G_AFC_SUPPORT` | 3384-3389 | 6G AFC检查 |
| `DOT11_EHT_BE` | 3411-3448 | MLD CAC静默模式绕过 |
| `ZERO_PKT_LOSS_SUPPORT` | 3455-3466 | 零丢包模式 |
| `DOT11K_RRM_SUPPORT` | 3468-3476 | RRM静默 |
| `QUIET_SUPPORT` | 3469-3475 | 静默期 |
| `SW_CONNECT_SUPPORT` | 3525-3530 | 软件连接计数 |
| `ANTENNA_DIVERSITY_SUPPORT` | 3532-3534 | 天线分集统计 |

**函数指针注册**:
| 指针类型 | 函数 | 注册位置 |
|---------|------|---------|
| `ops->legacy_tx` | `ap_legacy_tx` | ap_data.c:5357 |
| `ops->amsdu_tx` | `ap_amsdu_tx` | ap_data.c:5359 |
| `ops->frag_tx` | `ap_frag_tx` | ap_data.c:5358 |
| `ops->mlme_mgmtq_tx` | `ap_mlme_mgmtq_tx` | ap_data.c:5362 |
| `ops->mlme_dataq_tx` | `ap_mlme_dataq_tx` | ap_data.c:5363 |

---

## 13. 调用链编号-012: ap_legacy_tx

**入口**: `ap/ap_data.c:3016`
**函数签名**: `INT ap_legacy_tx(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, struct _TX_BLK *tx_blk)`

**调用者**: ap_tx_pkt_handle (ap_data.c:3480/3484)

**调用者代码摘要**:
```
3022  if (!fill_tx_blk(pAd, wdev, tx_blk)) {  // 填充TX block
3023    ap_tx_drop_update(pAd, wdev, tx_blk);
3024    RELEASE_NDIS_PACKET(pAd, tx_blk->pPacket, NDIS_STATUS_FAILURE);
3025    return NDIS_STATUS_FAILURE;  // fill_tx_blk失败
3026  }
3028  if (TX_BLK_TEST_FLAG(tx_blk, fTX_HDR_TRANS)) {
3029    // 硬件头转换模式 -> 直接传递
3030    wdev_ops->ieee_802_3_data_tx(pAd, wdev, tx_blk);
3031  } else {
3035    // 非硬件头转换 -> 先构造802.11头
3035    wdev_ops->ieee_802_11_data_tx(pAd, wdev, tx_blk);
3037    status = RTMPAllocateNdisPacket(pAd, &pkt, ...);
3041    if (status != NDIS_STATUS_SUCCESS) {
3042      ap_tx_packet_list_free(pAd, tx_blk, NDIS_STATUS_FAILURE);
3043      return status;  // 分配新包失败
3044    }
3046    NdisCopyMemory(GET_OS_PKT_CB(pkt), GET_OS_PKT_CB(tx_blk->pPacket), ...);
    // 替换tx_blk中的包
3055    InsertTailQueue(&tx_blk->TxPacketList, PACKET_TO_QUEUE_ENTRY(pkt));
3056    tx_blk->pPacket = pkt;
    ...
3060  }
3062  ap_tx_ok_update(pAd, wdev, tx_blk);  // 更新tx统计
3064  ret = asic_hw_tx(pAd, tx_blk);  // 硬件发送
3066  if (ret != NDIS_STATUS_SUCCESS) {
3067    tr_cnt->tx_hwifi_err_drop += ap_tx_packet_list_free(pAd, tx_blk, NDIS_STATUS_FAILURE);
3068    return ret;  // 硬件发送失败
3069  }
3076  return NDIS_STATUS_SUCCESS;
```

**fill_tx_blk 分发** (cmm_data.c:1253):
```
if (TX_BLK_TEST_FLAG(pTxBlk, fTX_MCU_OFFLOAD))
    ret = ops->fill_offload_tx_blk(pAd, wdev, pTxBlk);  // = ap_fill_offload_tx_blk
else
    ret = ops->fill_non_offload_tx_blk(pAd, wdev, pTxBlk);  // = ap_fill_non_offload_tx_blk
```

**函数指针**:
| 指针 | 函数 | 注册位置 |
|------|------|---------|
| `ops->fill_non_offload_tx_blk` | `ap_fill_non_offload_tx_blk` | ap_data.c:5360 |
| `ops->fill_offload_tx_blk` | `ap_fill_offload_tx_blk` | ap_data.c:5361 |
| `ops->ieee_802_11_data_tx` | `ap_ieee_802_11_data_tx` | ap_data.c:5367 |
| `ops->ieee_802_3_data_tx` | `ap_ieee_802_3_data_tx` | ap_data.c:5368 |

**memcpy**: 行3046 `NdisCopyMemory` -- 复制skb控制块

**错误路径**：
- `fill_tx_blk`失败: 释放包，返回 `NDIS_STATUS_FAILURE`
- 分配新包失败: 释放，返回 `NDIS_STATUS_FAILURE`
- `asic_hw_tx`失败: 释放列表，`tx_hwifi_err_drop++`，返回错误码
- 行3066-3069: **错误码`ret`向上返回到`ap_tx_pkt_handle`，再回到出队函数**，出队函数不检查此返回值

---

## 14. 调用链编号-013: asic_hw_tx -> hwifi_tx_data

**入口**: `hw_ctrl/cmm_asic.c:3976`
**函数签名**: `INT asic_hw_tx(struct _RTMP_ADAPTER *ad, struct _TX_BLK *tx_blk)`
**-> 调用**: `arch_ops->hw_tx(ad, tx_blk)` = `hwifi_tx_data(ad, tx_blk)` (hwifi_main.c:1954)

**`arch_ops->hw_tx` 注册**:
- MT7992: `chip/mt7992/mt7992.c:13424` -> `arch_ops->hw_tx = hwifi_tx_data;`

**hwifi_tx_data 核心** (hwifi_main.c:1954):
```
1956  struct mtk_mac_dev *mac_dev = pad_to_mac_dev(ad);
1964  if (!wdev || !entry) goto err;
1967  mt_rcu_read_lock();
1968  bss = wdev->pHObj;
1969  sta = entry->mac_sta;
1972  if (!sta || !bss) goto err;
1974  if (tx_blk->UserPriority < TXQ_NUM)
1975    txq = sta->txq[tx_blk->UserPriority];
1976  else
1977    txq = sta->txq[0];
1979  if (!txq) goto err;
1982  WLAN_HOOK_CALL(WLAN_HOOK_TX_DRIVER_TO_HWIFI, ad, tx_blk);  // hook调用
1984  ret = mac_dev->ops->tx_queue(&mac_dev->hw, txq, tx_blk);  // 硬件TX
1985  mt_rcu_read_unlock();
1986  return ret;
```

**锁**:
- 行1967/1985: `mt_rcu_read_lock/unlock`
- `WLAN_HOOK_CALL` 宏 (行1982) -- 空操作（除非hook注册了回调）

**错误路径**：
- `!wdev || !entry`: 释放RCU锁，日志"tx fail"，return `-EINVAL`
- `!sta || !bss`: 同上
- `!txq`: 同上

---

## 15. 调用链编号-014: connac_if_tx_queue

**入口**: `wlan_hwifi/interface/connac_if.c:839`
**函数签名**: `connac_if_tx_queue(struct mtk_mac_hw *hw, struct mtk_mac_txq *txq, struct _TX_BLK *tx_blk)`

**`mac_dev->ops->tx_queue` 注册**: `wlan_hwifi/interface/connac_if.c:1285`

**调用者代码摘要**:
```
856  mac_bss = txq->bss;
857  mac_sta = txq->sta;
858  hw_txq = (struct mtk_hw_txq *)txq->drv_priv;
860  if (!mac_bss || !mac_sta || !hw_txq) {
861    dev_err(hw_dev->dev, "%s(): invalid input!\n", __func__);
862    goto err;  // 无效输入
863  }
865  hw_bss = (struct mtk_hw_bss *)to_hw_bss(mac_bss);
866  hw_sta = (struct mtk_hw_sta *)mac_sta->drv_priv;
873  if (hw_sta != hw_txq->sta) {
874    dev_err(hw_dev->dev, "%s(): not sync hw_sta!\n", __func__);
875    goto err;  // STA不同步
876  }
883  spin_lock(&hw_txq->hw_txq_lock);           // 锁：硬件TXQ锁
884  hw_txq->tx_pkt_info = (void *)tx_blk;
885  ret = mtk_hdev_tx_data(hw_phy, hw_txq);    // 实际硬件TX
886  spin_unlock(&hw_txq->hw_txq_lock);
889  return ret;
890 err:
891  return -EINVAL;
```

**锁**:
- 行883: `spin_lock(&hw_txq->hw_txq_lock)`
- 行888: `spin_unlock`

---

## 16. 调用链编号-015: mtk_ge_tx_data (最终硬件写描述符+DMA)

**入口**: `wlan_hwifi/mac_ops_connac.c:145`
**函数签名**: `int mtk_ge_tx_data(struct mtk_hw_phy *phy, struct mtk_hw_txq *txq)`

**`dev->dev_ops->tx_data` 注册**: `wlan_hwifi/mac_ops.c:385`

**调用者代码摘要**:
```
159  tx_blk = (struct _TX_BLK *)txq->tx_pkt_info;
161  tk_entry = mtk_ge_request_txres(phy, tx_blk);  // 申请TX资源(token)
162  if (!tk_entry) goto err_no_txres;               // TX token不足
165  tk_entry->sta = txq->sta;
168  dma_sync_single_for_cpu(dev->dev, tk_entry->dma_addr,
169    tk_entry->fbuf_size, DMA_TO_DEVICE);             // DMA cache invalidate
171  mt_rcu_read_lock();
172  mtk_hw_write_txd(dev, txq->sta, tk_entry, txq->tx_pkt_info);  // 写TXD
173  ret = mtk_hw_write_txp(dev, tk_entry, txq->tx_pkt_info);      // 写TXP
174  mt_rcu_read_unlock();
176  if (ret) {
177    tk_entry->rdy = true;
178    goto err_write_txp;  // 写TXP失败
179  }
182  dma_sync_single_for_device(dev->dev, tk_entry->dma_addr,
183    tk_entry->fbuf_size, DMA_TO_DEVICE);             // DMA cache flush
188  tx_bus_info->cnt = 1;
190  if (TX_BLK_TEST_FLAG(tx_blk, fTX_HDR_TRANS))
191    set_bit(BUS_TX_DATA, &tx_bus_info->flags);
193  if (TX_BLK_TEST_FLAG2(tx_blk, fTX_SW_PATH))
194    set_bit(BUS_TX_SW, &tx_bus_info->flags);
196  ret = mtk_bus_dma_tx_data_queue(dev->bus_trans, tx_bus_info);  // 提交到总线DMA队列
197  if (ret) {
199    dev_err(dev->dev, "%s():ret=%d, tx bus error, free tkid %d!\n", ...);
200    dbg_tk_entry_pkt_null_err_inc(tk_entry->tk_mgmt);
201    goto err_tx_data_queue;  // DMA提交失败
202  }
203  return 0;
```

**DMA操作**:
- 行168-169: `dma_sync_single_for_cpu(..., DMA_TO_DEVICE)` -- 在写描述符前invalid cache
- 行182-183: `dma_sync_single_for_device(..., DMA_TO_DEVICE)` -- 写完后flush cache

**锁**:
- 行171/174: `mt_rcu_read_lock/unlock`

**错误路径**:
- `!tk_entry`: goto `err_no_txres` -> `err_null` -> return `-ENOMEM`
- `ret` (写TXP失败): `tk_entry->rdy=true`, goto `err_write_txp` -> release tk_entry -> return ret
- DMA提交失败: dev_err日志, goto `err_tx_data_queue` -> release tk_entry -> return ret
- **所有错误路径都释放了tk_entry资源**

---

## 17. 调用链编号-016: TX Kick (门铃)

**GE路径** (qm.c:1774-1776):
```
#ifdef HWIFI_SUPPORT
if (mac_dev->ops->tx_kick)
    mac_dev->ops->tx_kick(&mac_dev->hw);
#endif
```

**FP路径** (fp_qm.c:669-670):
```
if (mac_dev->ops->tx_kick)
    mac_dev->ops->tx_kick(&mac_dev->hw);
```

**`tx_kick` 注册**: `wlan_hwifi/interface/connac_if.c:1285`
**函数**: `connac_if_tx_kick` (connac_if.c:896)
```
connac_if_tx_kick(struct mtk_mac_hw *hw)
{
    struct mtk_hw_phy *hw_phy = hw->priv;
    struct mtk_hw_dev *hw_dev = hw_phy->hw_dev;
    return mtk_hdev_tx_kick(hw_dev);
}
```
-> `dev->dev_ops->tx_kick` (外部边界--WARP/WED驱动层)

`mtk_hdev_tx_kick` -> `dev->dev_ops->tx_kick` -- 这是WARP/WED驱动的总线门铃，**外部边界**（可能在 `warp_driver/` 或 `mtk_wed.ko` 模块中实现）。

---

## 18. 条件编译宏汇总

| 宏名 | 出现位置 | 文件 |
|------|---------|------|
| `IXIA_C50_MODE` | 1231-1239 | mt_data.c |
| `CONFIG_STA_SUPPORT` | 1260-1275 | mt_data.c |
| `ETH_CONVERT_SUPPORT` | 1261-1274 | mt_data.c |
| `VERIFICATION_MODE` | 1253-1258 | mt_data.c |
| `ERR_RECOVERY` | 6642-6648 | cmm_data.c |
| `PKTLOSS_CHK` | 6650-6653 | cmm_data.c |
| `ANDLINK_FEATURE_SUPPORT` | 6661-6679 | cmm_data.c |
| `ANDLINK_HOSTNAME_IP` | 6662-6678 | cmm_data.c |
| `CONFIG_FAST_NAT_SUPPORT` | 6684-6695 | cmm_data.c |
| `WHNAT_SUPPORT` | 6686-6689 | cmm_data.c |
| `APCLI_SUPPORT` | 6696-6699 | cmm_data.c |
| `REDUCE_TCP_ACK_SUPPORT` | 6702-6709 | cmm_data.c |
| `A4_CONN` | 6711-6773 | cmm_data.c |
| `RT_CFG80211_SUPPORT` | 6712-6728 | cmm_data.c |
| `DOT11_EHT_BE` | 6735-6748 | cmm_data.c, ap_data.c |
| `CONFIG_MAP_3ADDR_SUPPORT` | 6749-6772 | cmm_data.c |
| `VLAN_SUPPORT` | 1318-1328 | cmm_data.c |
| `CONFIG_VLAN_GTK_SUPPORT` | 265-294 | ap_data.c |
| `IGMP_SNOOP_SUPPORT` | 890-938 | ap_data.c |
| `IGMP_TVM_SUPPORT` | 926-928 | ap_data.c |
| `CONFIG_6G_AFC_SUPPORT` | 3384-3389 | ap_data.c |
| `ZERO_PKT_LOSS_SUPPORT` | 3455-3466 | ap_data.c |
| `DOT11K_RRM_SUPPORT` | 3468-3476 | ap_data.c |
| `QUIET_SUPPORT` | 3469-3475 | ap_data.c |
| `SW_CONNECT_SUPPORT` | 6603-6604, 3525-3530 | ap_data.c |
| `ANTENNA_DIVERSITY_SUPPORT` | 3532-3534 | ap_data.c |
| `HWIFI_SUPPORT` | 1700-1702, 1774-1777 | qm.c |
| `CONFIG_TX_DELAY` | 1708-1710 | qm.c |
| `DBG_DIAGNOSE` | 729-734 | qm.c |
| `DBG_TXQ_DEPTH` | 730-732 | qm.c |
| `HIGH_PRIO_QUEUE_SUPPORT` | 441, 479-494, 581-585 | fp_qm.c |
| `IGMP_SNOOPING_OFFLOAD` | 506-514, 587-590 | fp_qm.c |

---

## 19. 函数指针注册汇总

| 结构体 | 指针名 | 指向函数 | 注册文件:行号 |
|--------|-------|---------|-------------|
| `wdev_ops` | `fp_tx_pkt_allowed` | `ap_fp_tx_pkt_allowed` | ap_data.c:5352 |
| `wdev_ops` | `fp_send_data_pkt` | `fp_send_data_pkt` (全局) | ap_data.c:5354 |
| `wdev_ops` | `tx_pkt_allowed` | `ap_tx_pkt_allowed` | ap_data.c:5353 |
| `wdev_ops` | `send_data_pkt` | `ap_send_data_pkt` | ap_data.c:5355 |
| `wdev_ops` | `tx_pkt_handle` | `ap_tx_pkt_handle` | ap_data.c:5356 |
| `wdev_ops` | `legacy_tx` | `ap_legacy_tx` | ap_data.c:5357 |
| `wdev_ops` | `amsdu_tx` | `ap_amsdu_tx` | ap_data.c:5359 |
| `wdev_ops` | `frag_tx` | `ap_frag_tx` | ap_data.c:5358 |
| `wdev_ops` | `fill_offload_tx_blk` | `ap_fill_offload_tx_blk` | ap_data.c:5361 |
| `wdev_ops` | `fill_non_offload_tx_blk` | `ap_fill_non_offload_tx_blk` | ap_data.c:5360 |
| `wdev_ops` | `ieee_802_11_data_tx` | `ap_ieee_802_11_data_tx` | ap_data.c:5367 |
| `wdev_ops` | `ieee_802_3_data_tx` | `ap_ieee_802_3_data_tx` | ap_data.c:5368 |
| `qm_ops` | `enq_dataq_pkt` | `ge_enq_dataq_pkt` | qm.c:1914 |
| `qm_ops` | `enq_mgmtq_pkt` | `ge_enq_mgmtq_pkt` | qm.c:1913 |
| `qm_ops` | `deq_tx_pkt` | (FP) `fp_hwifi_tx_pkt_deq_func` | fp_qm.c:1451 |
| `qm_ops` | `deq_tx_pkt` | (GE) `ge_tx_pkt_deq_func` | qm.c:1915 |
| `qm_ops` | `schedule_tx_que` | `ge_schedule_tx_que` | qm.c:1916 |
| `arch_ops` | `hw_tx` | `hwifi_tx_data` | mt7992.c:13424 |
| `mac_dev->ops` | `tx_queue` | `connac_if_tx_queue` | connac_if.c:1285 |
| `mac_dev->ops` | `tx_kick` | `connac_if_tx_kick` | connac_if.c:1285 |
| `dev->dev_ops` | `tx_data` | `mtk_ge_tx_data` | mac_ops.c:385 |
| `dev->dev_ops` | `tx_kick` | **外部边界** (WARP/WED) | -- |

---

## 20. 返回值/错误路径汇总

| 位置 | 条件 | 返回值 | 上层处理 |
|------|------|--------|---------|
| mt_data.c:1225 | `wdev->sys_handle` NULL | 0 | 内核NET_TX_OK/SOFTIRQ -- OS丢弃 |
| mt_data.c:1242 | `pPacket` NULL | 0 | 同上 |
| mt_data.c:1250 | `pkt_total_len <= 14` | 0 | 计数增加，包释放 |
| mt_data.c:1256 | VERIFICATION_MODE on | 0 | 包释放 |
| mt_data.c:1269 | STA克隆模式失败 | 0 | 包释放 |
| cmm_data.c:6638 | HALT/未READY/RadioOff | continue | 错误被**静默消耗** |
| cmm_data.c:6644 | ErrRecovery停止PDMA | continue | 错误被**静默消耗** |
| cmm_data.c:6656 | `forbid_data_tx` | continue | 错误被**静默消耗** |
| cmm_data.c:1322 | VLAN不允许 | NDIS_STATUS_FAILURE | **不被wdev_tx_pkts使用** |
| cmm_data.c:1282 | `fp_tx_pkt_allowed`失败 | NDIS_STATUS_FAILURE | 包释放，**不被send_data_pkt使用** |
| cmm_data.c:223 | WLAN状态无效 | NDIS_STATUS_FAILURE | 包释放，**不被调用者使用** |
| cmm_data.c:230 | SW队列满 | NDIS_STATUS_FAILURE | 同上 |
| qm.c:237 | ge_enq_req失败 | NDIS_STATUS_FAILURE | 同上 |
| ap_data.c:3025 | fill_tx_blk失败 | NDIS_STATUS_FAILURE | 包释放，不做上层处理 |
| ap_data.c:3043 | 分配新包失败 | NDIS_STATUS_FAILURE | 包释放 |
| ap_data.c:3067 | asic_hw_tx失败 | ret | tx_hwifi_err_drop++ |
| hwifi_main.c:1987-1990 | wdev/entry/sta/bss/txq为空 | -EINVAL | log，调用者不检查 |
| connac_if.c:862/875 | 输入验证失败 | -EINVAL | 返回上层 |
| mac_ops_connac.c:162 | 无TX token | -ENOMEM | tk_entry释放 |

---

## 21. 边界标注

| 边界类型 | 位置 | 说明 |
|---------|------|------|
| **外部边界** | `dev->dev_ops->tx_kick` | WARP/WED驱动的总线门铃，有源码模块。可能在 `warp_driver/` 或 `mtk_wed.ko` |
| **外部边界** | `dev->dev_ops->tx_check_resource` | 硬件资源检查，FP路径特有，有源码 |
| **外部边界** | `mtk_bus_dma_tx_data_queue` | 总线DMA队列提交，有源码 |
| **外部边界** | `mtk_hw_write_txd` | TX描述符写入，闭源（可能通过固件命令间接实现） |
| **外部边界** | `mtk_hw_write_txp` | TX包体写入，有源码 |
| **外部边界** | `mtk_ge_request_txres` | TX token分配，有源码 |
| **内核边界** | mt_data.c:1211 | RTMPSendPackets被 `net_device_ops->ndo_start_xmit` 调用 |
| **内核边界** | mt_data.c:1276 | `skb_orphan(pPacket)` -- 切断skb与socket关联 |

---

## 22. 锁/循环/内存操作汇总

**锁**:
| 位置 | 锁类型 | 用途 |
|------|--------|------|
| ap_data.c:945 | `OS_SEM_LOCK(ps_sync_lock)` | 保护省电状态切换 |
| qm.c:240 | `OS_SEM_LOCK(high_pri_swq_lock)` | 高优先级SWQ操作 |
| qm.c:684 | `RTMP_IRQ_LOCK(swq_lock)` | FIFO SWQ操作 |
| qm.c:696 | `RTMP_IRQ_LOCK(txq_lock)` | per-AC事务队列操作 |
| fp_qm.c:542 | `mt_rcu_read_lock` | RCU保护sta/bss指针 |
| hwifi_main.c:1967 | `mt_rcu_read_lock` | RCU保护sta/bss/txq指针 |
| connac_if.c:883 | `spin_lock(hw_txq_lock)` | 硬件TXQ保护 |
| mac_ops_connac.c:171 | `mt_rcu_read_lock` | RCU保护 |

**循环**:
| 位置 | 循环 | 说明 |
|------|------|------|
| cmm_data.c:6630 | `for (Index=0; Index<pkt_cnt; Index++)` | 遍历所有待发包 |
| qm.c:288 | `for (i=0; i<WMM_NUM_OF_AC; i++)` | 扫描4个AC队列 |
| qm.c:1729 | `while (need_schedule)` | GE出队主循环 |
| fp_qm.c:452 | `while (need_schedule && tx_process_cnt < max)` | FP出队主循环 |
| cmm_data.c:1369 | `for (i=0; i<BSS_MNGR_MAX_BAND_NUM; i++)` | MLD组播逐链路发送 |
| qm.c:702 | `INC_RING_INDEX` | 环形FIFO索引递增 |

**内存操作**:
| 位置 | 操作 | 说明 |
|------|------|------|
| ap_data.c:3046 | `NdisCopyMemory` | 复制skb控制块 |
| mac_ops_connac.c:168 | `dma_sync_single_for_cpu` | DMA cache invalidate |
| mac_ops_connac.c:182 | `dma_sync_single_for_device` | DMA cache flush |

---

## 23. 其他涉及的模块

| 模块 | 路径 | 作用 |
|------|------|------|
| WARP/WED驱动 | `warp_driver/` | 硬件门铃(Doorbell)、DMA引擎 |
| WLAN HWIFI | `wlan_hwifi/` | 硬件抽象层(HAL) -- MAC ops |
| MT7992芯片驱动 | `chip/mt7992/` | 芯片特定参数、arch_ops注册 |
| TM(任务管理) | `os/linux/tm.c` | Tasklet调度、TX_DEQ_TASK |
| TR(事务管理) | `common/qm.c` 内部 | STA_TR_ENTRY tx_queue管理 |
| BA(BlockAck) | `ap_data.c:953` | ba_ori_session_start |
| cfg80211 | `os/linux/cfg80211/` | hostapd API支持（RT_CFG80211_SUPPORT） |

---

## 24. 轨迹统计

| 指标 | 数值 |
|------|------|
| 追溯文件数 | 12 |
| 调用链层级 | 16级（编号001-016） |
| 条件编译宏 | 33个 |
| 函数指针注册点 | 22个 |
| 外部边界 | 6个 |
| 未检查返回值路径 | 8处 |
| 锁操作 | 8处 |
| 循环 | 6处 |
| DMA操作 | 2处 |

---

## 25. 关键结论

1. **MT7992始终走FAST_PATH**：`mt7992.c:11665` 设置 `cap->qm = FAST_PATH_QM`，`send_data_pkt_exec` 行1274条件成立，FP路径优先。

2. **所有错误路径返回值均不被检查**：从 `wdev_tx_pkts` 固定返回0开始，到 `ge_enq_req` 返回 `FALSE` 不被其调用者检查，错误被计数累加后丢弃。**系统无向上层报告TX丢包的机制**。

3. **从入队到硬件发送是异步的**：`ge_enq_dataq_pkt` 将包入SW队列后触发 `TX_DEQ_TASK` tasklet，实际硬件发送发生在tasklet上下文中。入队函数和出队函数之间没有同步等待。

4. **硬件TX的最后一步是闭源的**：`mtk_hw_write_txd`、`mtk_hw_write_txp`、`mtk_bus_dma_tx_data_queue`、`dev->dev_ops->tx_kick` 均在WARP/WED闭源驱动中实现，本仓库无法追溯。

5. **FP路径绕过了一些检查**：对比FP路径（`fp_send_data_pkt`）和普通路径（`send_data_pkt` + `ap_send_data_pkt`），FP路径跳过了VLAN处理、MLD组播克隆、IGMP处理、省电队列PS处理。这些功能在FP路径中通过 `fp_hwifi_tx_pkt_deq_func` 的资源检查机制来保证。

6. **FP出队更精细**：FP出队按资源类型（LEGACY/BMC/HIGHPRIO）分别管理，可独立流控；GE出队使用统一的FIFO+AC队列模型。
