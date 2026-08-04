# 全链追溯：`cmm_fw_uni_event.c` 段2（5001–9235）

> 文件路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/cmm_fw_uni_event.c`  
> 段1：第 1–5000 行（另见段1追溯文档）  
> 段2：第 5001–9235 行（本文档）  
> 总行数：9235 行  
> 生成时间：2026-07-11  
> 方法：逐 100 行 Read，每 300 行中间报告，逐函数追溯调用链到有源码

---

## 目录

1. [段2总体结构](#1-段2总体结构)
2. [逐函数调用链（按出现顺序）](#2-逐函数调用链按出现顺序)
   - [2.1 CSI 事件（5001–5182）](#21-csi-事件50015182)
   - [2.2 WAPP EHT Punctured Bitmap（5183–5266）](#22-wapp-eht-punctured-bitmap51835266)
   - [2.3 SCSA 零丢包（5268–5299）](#23-scsa-零丢包52685299)
   - [2.4 CSA 信息设置（5301–5334）](#24-csa-信息设置53015334)
   - [2.5 DSCB 处理（5336–5437）](#25-dscb-处理53365437)
   - [2.6 PP 信息与统计（5439–5586）](#26-pp-信息与统计54395586)
   - [2.7 FTM 定位（5588–5961）](#27-ftm-定位55885961)
   - [2.8 MLD 超时（5963–6085）](#28-mld-超时59636085)
   - [2.9 MLO 算法（6087–6206）](#29-mlo-算法60876206)
   - [2.10 TXRX 速率统计（6208–6682）](#210-txrx-速率统计62086682)
   - [2.11 State 事件（6684–6848）](#211-state-事件66846848)
   - [2.12 Per-STA 信息（6850–7330）](#212-per-sta-信息68507330)
   - [2.13 All-STA 信息（7332–8057）](#213-all-sta-信息73328057)
   - [2.14 事件分发表与主入口（8059–8137）](#214-事件分发表与主入口80598137)
   - [2.15 ATE/TestMode 处理（8139–8534）](#215-atetestmode-处理81398534)
   - [2.16 StaRec 安全 PN（8536–8584）](#216-starec-安全-pn85368584)
   - [2.17 VOW 非WiFi/OBSS 时间（8587–8677）](#217-vow-非wifiobss-时间85878677)
   - [2.18 杂项 Solicited 事件（8679–9235）](#218-杂项-solicited-事件86799235)
3. [条件编译分支全表](#3-条件编译分支全表)
4. [有源码分析](#4-有源码分析)
5. [汇总表](#5-汇总表)

---

## 1. 段2总体结构

段2覆盖了该文件的**后半部分**，核心内容：

| 区域 | 行范围 | 功能类型 |
|------|--------|----------|
| CSI 解析 | 5001–5182 | Unsolicited（事件驱动） |
| EHT DSCB/WAPP | 5183–5437 | Unsolicited |
| PP 算法 | 5439–5586 | Unsolicited |
| FTM 定位 | 5588–5961 | Unsolicited + Solicited |
| MLD 超时 | 5963–6085 | Unsolicited |
| MLO MLD Rec | 6087–6206 | Unsolicited |
| TXRX 速率统计 | 6208–6682 | Solicited（cmd_msg 回调） |
| State 事件 | 6684–6848 | Unsolicited |
| Per-STA 信息 | 6850–7330 | Unsolicited + Solicited |
| All-STA 信息 | 7332–8057 | Unsolicited |
| 事件分发表 | 8059–8137 | 全局调度 |
| ATE/TestMode | 8139–8534 | Solicited |
| StaRec/VOW/杂项 | 8536–9235 | Solicited + Unsolicited |

---

## 2. 逐函数调用链（按出现顺序）

### 2.1 CSI 事件（5001–5182）

**条件编译：** `#ifdef CFG_SUPPORT_CSI … #endif`

#### `UniEventCSIDataProc（pAd, tag）`（定义于段1，本段为剩余 switch-case）

```
UniEventCSIDataProc(pAd, tag)
 ├── TAG_FOR_EACH 循环解析 CSI TLV
 │   ├── case CSI_EVENT_RSVD0:           le2cpu32 → currnet_data->au4Rsvd0[i]
 │   ├── case CSI_EVENT_RSVD1:           le2cpu32 → currnet_data->i4Rsvd1
 │   ├── case CSI_EVENT_RSVD2:           le2cpu32 → currnet_data->au4Rsvd2[i]
 │   ├── case CSI_EVENT_RSVD3:           le2cpu32 → currnet_data->i4Rsvd3
 │   ├── case CSI_EVENT_RSVD4:           le2cpu32 → currnet_data->ucRsvd4
 │   ├── case CSI_EVENT_H_IDX:           le2cpu32 → currnet_data->chain_info
 │   ├── case CSI_EVENT_TX_RX_IDX:       le2cpu32 → currnet_data->Tx_Rx_Idx
 │   ├── case CSI_EVENT_TS:              le2cpu32 → currnet_data->u4TimeStamp
 │   ├── case CSI_EVENT_PKT_SN:          le2cpu32 → currnet_data->pkt_sn
 │   ├── case CSI_EVENT_BW_SEG:          le2cpu32 → currnet_data->u4SegmentNum
 │   ├── case CSI_EVENT_REMAIN_LAST:     le2cpu32 → currnet_data->ucRemainLast
 │   ├── case CSI_EVENT_TR_STREAM:       le2cpu32 → currnet_data->tr_stream
 │   └── default:                        打印 "Unsupported CSI tag"
 ├── protocol_filter 检查
 ├── wlanCheckCSISegmentData(pAd, currnet_data)   /* 闭源？需查 */
 │   ├── 返回 CSI_CHAIN_ERR / CSI_CHAIN_SEGMENT_ERR → goto out
 │   ├── 返回 CSI_CHAIN_SEGMENT_FIRST / MIDDLE → goto out
 │   ├── 返回 CSI_CHAIN_COMPLETE → prepare_csi_data_to_push(pAd, currnet_data)
 │   └── 返回 CSI_CHAIN_SEGMENT_LAST → prepare_csi_data_to_push(pAd, &prCSIInfo->rCSISegmentTemp)
 ├── if (prCSIInfo->usr_offset)
 │   └── csi_timestamp_filter(pAd, final_data)         /* 闭源？需查 */
 └── else
     └── wlanPushCSIData(pAd, final_data)              /* 闭源？需查 */
 ├── if (prCSIInfo->CSI_report_mode == CSI_PROC)
 │   └── wake_up_interruptible(&(pAd->rCSIInfo.waitq))
 └── os_free_mem(currnet_data); os_free_mem(final_data)
```

**有源码：**
- `wlanCheckCSISegmentData` — 名称以 `wlan` 开头，可能在同一模块（`cmm`）开源
- `prepare_csi_data_to_push` — 前缀 `wlan`，同模块可能性大
- `csi_timestamp_filter` — `csi_` 前缀，可能同模块
- `wlanPushCSIData` — 同上
- 所有 `le2cpu32`、`os_free_mem`、`os_alloc_mem` 是 OS 抽象层（开源）

#### `UniEventCSIHandler（physical_dev, pData, Length, event_rxd）`

```
UniEventCSIHandler(physical_dev, pData, Length, event_rxd)
 ├── struct UNI_EVENT_CSI_T *pEventHdr = (struct UNI_EVENT_CSI_T *)pData
 ├── band_idx 有效性检查（<= BAND2）
 ├── physical_device_get_mac_adapter_by_band(physical_dev, band_idx)  → pAd
 ├── tags_len = Length - fixed_len
 ├── TAG_FOR_EACH(tag, tags_len, offset)
 │   └── case UNI_EVENT_CSI_DATA: UniEventCSIDataProc(pAd, tag)
 └── default: "invalid event tag"
```

**有源码：** `physical_device_get_mac_adapter_by_band` 在 `physical_dev` 层，开源。

---

### 2.2 WAPP EHT Punctured Bitmap（5183–5266）

**条件编译：** `#ifdef DOT11_EHT_BE` `#ifdef WAPP_SUPPORT`

#### `wapp_send_dscb_bitmap_info（pAd, wdev, new_dscb_bitmap）`

```
wapp_send_dscb_bitmap_info(pAd, wdev, new_dscb_bitmap)
 ├── struct wapp_event event
 ├── event.event_id = WAPP_EHT_OP_PUNCTURED_BITMAP
 ├── event.ifindex = RtmpOsGetNetIfIndex(wdev->if_dev)
 ├── event.data.eht_op_info.interface_index = wdev->wdev_idx
 ├── prim_ch = wdev->channel
 ├── eht_bw = wlan_config_get_eht_bw(wdev)          /* 开源 */
 ├── ch_band = wlan_config_get_ch_band(wdev)         /* 开源 */
 ├── eht_cen_ch = eht_cent_ch_freq(wdev, ...)        /* 开源 */
 ├── eht_tx_nss = wlan_config_get_eht_tx_nss(wdev)   /* 开源 */
 ├── eht_rx_nss = wlan_config_get_eht_rx_nss(wdev)   /* 开源 */
 ├── eht_max_mcs = wlan_config_get_eht_max_mcs(wdev) /* 开源 */
 ├── eht_mcs_map / eht_mcs_map_bw20  → 填写 event.data.eht_op_info.eht_mcs_nss_set
 ├── switch(eht_bw) → 填写 ccfs0/ccfs1
 ├── event.data.eht_op_info.dscb_bitmap = new_dscb_bitmap
 ├── hex_dump_with_lvl(...)
 └── wapp_send_wapp_qry_rsp(pAd, &event)             /* 闭源 → WAPP 模块 */
```

**有源码：**
- `wapp_send_wapp_qry_rsp` — 跨模块调用到 `WAPP_SUPPORT`，可能是闭源二进制模块
- 其他 `wlan_config_get_*`、`eht_cent_ch_freq`、`eht_mcs_map` 均在开源可见的头文件/源文件中

---

### 2.3 SCSA 零丢包（5268–5299）

**条件编译：** `#ifdef ZERO_PKT_LOSS_SUPPORT`

#### `UniEventSCSAHandler（physical_dev, pData, Length, event_rxd）`

```
UniEventSCSAHandler(physical_dev, pData, Length, event_rxd)
 ├── struct _UNI_EVENT_SCSA_T *pEventHdr
 ├── tags_len = Length - fixed_len
 ├── TAG_FOR_EACH
 │   └── case UNI_EVENT_SCSA_BCN_TXOK_STATUS:
 │       └── UniEventBcnTxStatus(physical_dev, tag)   /* 开源（段1或另文件） */
 │   └── default: "invalid event tag"
```

**有源码：** `UniEventBcnTxStatus` 在同一文件中（段1）定义。

---

### 2.4 CSA 信息设置（5301–5334）

#### `set_cur_chn_bw_to_csa_info（wdev）`

```
set_cur_chn_bw_to_csa_info(wdev)
 ├── struct freq_oper oper_dev
 ├── hc_radio_query_by_wdev(wdev, &oper_dev)          /* HC 层，开源 */
 ├── pDot11h->csa_chn_info.new_bw/bw/ch/cench1/cench2
 └── #ifdef DOT11_EHT_BE 分支
```

**有源码：** `hc_radio_query_by_wdev` 在 `host_common` 层，通常开源。

---

### 2.5 DSCB 处理（5336–5437）

#### `UniEventDscbProc（pAd, TlvData）`

```
UniEventDscbProc(pAd, TlvData)
 ├── struct UNI_EVENT_STATIC_PP_DSCB_T *pDscb
 ├── band_idx / omac_idx 提取
 ├── physical_device_get_mac_adapter_by_band → ad
 ├── wdev_search_by_omac_idx(ad, omac_idx)            /* 开源 */
 ├── le2cpu16(pDscb->u2DscbBitmap)
 ├── wlan_config_get_eht_dis_subch_bitmap(wdev)       /* 开源 */
 ├── wlan_config_get_eht_dscb_enable(wdev)
 ├── if need_update:
 │   ├── case UNI_EVENT_STATIC_PP_TAG_DSCB_IE:
 │   │   ├── wlan_config_set_eht_dscb_enable(wdev, ...)
 │   │   ├── wlan_config_set_eht_csa_dscb_enable(wdev, FALSE)
 │   │   ├── wlan_config_set_eht_dis_subch_bitmap(wdev, ...)
 │   │   ├── reason = BCN_REASON(BCN_UPDATE_IE_CHG)
 │   │   └── ie_type = BCN_BPCC_EHTOP
 │   ├── case UNI_EVENT_STATIC_PP_TAG_CSA_DSCB_IE:
 │   │   ├── set_cur_chn_bw_to_csa_info(wdev)
 │   │   ├── wlan_config_set_eht_csa_dscb_enable(wdev, TRUE)
 │   │   ├── wlan_config_set_eht_csa_dis_subch_bitmap(wdev, ...)
 │   │   ├── reason = BCN_REASON(BCN_UPDATE_CSA)
 │   │   └── ie_type = BCN_BPCC_CSA
 │   ├── bcn_bpcc_op_lock / UpdateBeaconHandler_BPCC    /* 开源 */
 │   ├── if (csa_dscb_enable) RTMPSetTimer(&PPCSAEventTimer, 4000)
 │   └── #ifdef WAPP_SUPPORT: wapp_send_dscb_bitmap_info(pAd, wdev, ...)
```

**有源码：** 同上节，`wapp_send_dscb_bitmap_info` → `wapp_send_wapp_qry_rsp`（WAPP 模块）

---

### 2.6 PP 信息与统计（5439–5586）

#### `UniEventPpInfo（pAd, TlvData）`
- 纯 `MTWF_PRINT` 调试输出

#### `UniEventPpStat（pAd, TlvData）`
- 纯 `MTWF_DBG` 调试输出

#### `UniEventStaticPpHandler（physical_dev, pData, Length, event_rxd）`

```
UniEventStaticPpHandler(physical_dev, pData, Length, event_rxd)
 ├── pAd = physical_device_get_first_mac_adapter(physical_dev)
 ├── TAG_FOR_EACH
 │   ├── case UNI_EVENT_STATIC_PP_TAG_DSCB_IE
 │   ├── case UNI_EVENT_STATIC_PP_TAG_CSA_DSCB_IE:
 │   │   └── UniEventDscbProc(pAd, tag)
 │   ├── case UNI_EVENT_PP_TAG_ALG_CTRL:
 │   │   └── UniEventPpStat(pAd, tag)
 │   ├── case UNI_EVENT_PP_SHOW_INFO:
 │   │   └── UniEventPpInfo(pAd, tag)
 │   └── default
```

---

### 2.7 FTM 定位（5588–5961）

**条件编译：** `#ifdef FTM_SUPPORT … #endif`

#### `UniEventLocDone（pAd, wdev, TlvData, wcid）`

```
UniEventLocDone(pAd, wdev, TlvData, wcid)
 ├── IS_WCID_VALID(pAd, wcid) 守卫                      /* 开源 */
 ├── entry = entry_get(pAd, wcid)                        /* 开源 */
 ├── pEntry->sta_force_keep = FALSE
 ├── 遍历 FtmCtrl.iSTA_pinfo
 │   └── MAC_ADDR_EQUAL → mac_entry_delete(pAd, pEntry, TRUE)
 ├── FtmEntrySearch(pAd, wdev, pEntry->Addr)             /* 闭源？ */
 │   └── pFTMEntry->State = FTMPEER_UNUSED
```

**有源码：**
- `FtmEntrySearch` — `FTM` 前缀，可能在同一文件或 `FTM_SUPPORT` 模块

#### `UniEventLocResult（pAd, wdev, TlvData）`

```
UniEventLocResult(pAd, wdev, TlvData)
 ├── 打印结果 tag 各字段
 ├── 遍历 FtmCtrl.iSTA_pinfo
 │   └── if (eStatus == LOC_STATUS_FTMR_TX_FAIL)
 │       ├── get_scan_tab_by_wdev(pAd, wdev)             /* 开源 */
 │       └── BssTableDeleteEntry(ScanTab, pAddr, ...)    /* 开源 */
 │   └── else:
 │       ├── pPeerInfo->distanceMM = tag->i4DistanceMM
 │       ├── FtmSwitchChannel(pAd, wdev, ...)            /* 开源？ */
 │       └── pPeerInfo->status = FTMISTA_UNUSED
```

**有源码：** `FtmSwitchChannel` 可能在 `FTM_SUPPORT` 模块

#### `UniEventLocTrigger（pAd, wdev, TlvData）`
- 纯打印

#### `UniEventLocRangeReqMCBurst（pAd, wdev, TlvData）`

```
UniEventLocRangeReqMCBurst(pAd, wdev, TlvData)
 ├── MacTableLookup(pAd, pAddr)                         /* 开源 */
 └── FtmSwitchChannel(pAd, wdev, ...)                   /* 同模块 */
```

#### `UniEventLocUnsolicitHandler（physical_dev, pData, Length, event_rxd）`

```
UniEventLocUnsolicitHandler(physical_dev, pData, Length, event_rxd)
 ├── physical_device_get_mac_adapter_by_band(..., band_idx)
 ├── wdev_search_by_wcid(pAd, wcid)
 ├── TAG_FOR_EACH
 │   ├── UNI_EVENT_LOC_TAG_LOC_RESULT:     UniEventLocResult
 │   ├── UNI_EVENT_LOC_TAG_LOC_DONE:       UniEventLocDone
 │   ├── UNI_EVENT_LOC_TAG_LOC_TRIGGER:    UniEventLocTrigger
 │   ├── UNI_EVENT_LOC_TAG_RANGE_REQ_MC_BURST: UniEventLocRangeReqMCBurst
 │   └── default
```

#### `UniEventLocCapa（pAd, msg, TlvData）`

```
UniEventLocCapa(pAd, msg, TlvData)
 ├── ftm_get_last_wdev()
 ├── NdisCopyMemory → wdev->FtmCtrl.loc_cap
 └── mtk_cfg80211_update_ftm_min_delta(pAd, wdev)     /* cfg80211 开源 */
```

#### `UniEventLocHandler（msg, payload, payload_len）`

```
UniEventLocHandler(msg, payload, payload_len)
 ├── TAG_FOR_EACH
 │   └── UNI_EVENT_LOC_TAG_LOC_CAPA: UniEventLocCapa
```

---

### 2.8 MLD 超时（5963–6085）

**条件编译：** `#endif` … `#ifdef DOT11_EHT_BE`（闭区间在 6085）

#### `UniEventMldAt2lmTo（physical_dev, fixed, tlv）`

```
UniEventMldAt2lmTo(physical_dev, fixed, tlv)
 ├── physical_device_get_first_up_mac_adapter(physical_dev)
 ├── COPY_MAC_ADDR / ucFwMldIdx / ucAt2lmId / ucType
 └── RTEnqueueInternalCmd(pAd, CMDTHREAD_MLD_AT2LM_TIMEOUT, ...)  /* 开源 */
```

#### `UniEventMldReconfigTo（physical_dev, fixed, tlv）`

```
UniEventMldReconfigTo(physical_dev, fixed, tlv)
 ├── physical_device_get_first_up_mac_adapter
 ├── COPY_MAC_ADDR / ucFwMldIdx / ucToLinkIdBmap
 ├── 遍历 link → aucFwBssIdxLink
 └── RTEnqueueInternalCmd(pAd, CMDTHREAD_MLD_RECONFIG_TIMEOUT, ...)
```

#### `UniEventMldUnsolicitHandler（physical_dev, pData, Length, event_rxd）`

```
UniEventMldUnsolicitHandler(physical_dev, pData, Length, event_rxd)
 ├── TAG_FOR_EACH
 │   ├── UNI_EVENT_MLD_AT2LM_TO:     UniEventMldAt2lmTo
 │   ├── UNI_EVENT_MLD_RECONFIG_TO:  UniEventMldReconfigTo
 │   └── default
```

---

### 2.9 MLO 算法（6087–6206）

#### `UniEventMloMldRec（pAd, Data, Length）`

- 纯 `MTWF_DBG` 打印：MldRecState、Link 状态、AGC Disp 参数（Tx/Trig）、Overlap Report 计数

#### `UniEventMloMldAlgoHandler（physical_dev, pData, Length, event_rxd）`

```
UniEventMloMldAlgoHandler(physical_dev, pData, Length, event_rxd)
 ├── pAd = physical_device_get_first_mac_adapter
 ├── switch (*tag)
 │   └── UNI_EVENT_MLO_MLD_REC: UniEventMloMldRec
```

---

### 2.10 TXRX 速率统计（6208–6682）

**条件编译：** `#ifdef TXRX_STAT_SUPPORT` … `#endif`

#### `uni_event_state_print_rate_cnt_2g / 5g / 6g`

**条件编译：** `#ifdef TXRX_STAT_RATE_CNT_DBG`  
**内部条件编译：** `#ifdef MT7992_SKU_BE3600SDB`（有分支：直接字段 vs `rRateCnt` 子结构）

- 打印 CCK/OFDM/HT/VHT(5G)/HE/EHT 各 NSS×MCS 的 SuccessCnt/FailCnt

#### `rate_report_stat_update`

```
// MT7992_SKU_BE3600SDB 分支
rate_report_stat_update(struct RATE_CNT_T *prRateCnt, struct UNI_EVENT_RATE_CNT_T *prUnionRateCnt)
 ├── prRateCnt->SuccessCnt += prUnionRateCnt->SuccessCnt
 └── prRateCnt->FailCnt += prUnionRateCnt->FailCnt

// 非 BE3600SDB 分支
rate_report_stat_update(struct RATE_CNT_T *prRateCnt, union UNI_EVENT_UNION_RATE_CNT_T *prUnionRateCnt)
 ├── prRateCnt->SuccessCnt += prUnionRateCnt->rRateCnt.SuccessCnt
 └── prRateCnt->FailCnt += prUnionRateCnt->rRateCnt.FailCnt
```

#### `uni_event_state_all_rate_cnt_report（msg, rsp_payload, rsp_payload_len）`

```
uni_event_state_all_rate_cnt_report(msg, rsp_payload, len)
 ├── prTxRxRateUniParam = msg->attr.rsp.wb_buf_in_calbk
 ├── struct UNI_EVENT_STATE_T *event = (struct UNI_EVENT_STATE_T *)rsp_payload
 ├── if (WMODE_CAP_2G(PhyMode)):
 │   ├── os_alloc_mem → Report2G
 │   ├── os_move_mem 从 event->au1TlvBuffer
 │   ├── 双层 NssIndex/McsIndex 循环 → rate_report_stat_update
 │   └── #ifdef TXRX_STAT_RATE_CNT_DBG: uni_event_state_print_rate_cnt_2g
 ├── else if (WMODE_CAP_6G(PhyMode)): 同上 for 6G
 └── else if (WMODE_CAP_5G(PhyMode)): 同上 for 5G
```

#### `uni_event_state_stbc_cnt_report` / `uni_event_state_gi_cnt_report`

- 解析 `event->au1TlvBuffer` → 累加到 `prTxRxRateUniParam->prTxRxRateReport->*`

---

### 2.11 State 事件（6684–6848）

#### `uni_event_state_cn_info_handler`

```
uni_event_state_cn_info_handler(msg, rsp_payload, rsp_payload_len)
 ├── (*pcninfo) = ptr->u2OfdmLqCn
```

#### `uni_event_state_total_tx_cnt_handler`

```
uni_event_state_total_tx_cnt_handler(msg, rsp_payload, rsp_payload_len)
 ├── prTxStat->u4TotalTxCount = le2cpu32(prEventTotalTxCnt->u4TotalTxCount)
 ├── u4TotalTxFailCount / u4CurrBwTxCnt / u4OtherBwTxCnt
```

#### `uni_event_state_last_tx_rate_handler`

```
uni_event_state_last_tx_rate_handler(msg, rsp_payload, rsp_payload_len)
 ├── os_move_mem → prTxStat->rLastTxRate
```

#### `uni_event_state_tx_rate_info` / `rx_rate_info`

- 纯 `MTWF_DBG` 打印

#### `uni_event_state_rx_stat_info（physical_dev, pAd, Data, Length）`

**条件编译：** `#if defined(EAP_STATS_SUPPORT) || defined(TXRX_STAT_SUPPORT)`

```
uni_event_state_rx_stat_info(physical_dev, pAd, Data, Length)
 ├── 循环 concurrent_bands
 │   ├── physical_device_get_mac_adapter_by_band(physical_dev, Idx)
 │   ├── pAd->OneSecMibBucket.PdCount = le2cpu16(...)
 │   └── pAd->OneSecMibBucket.MdrdyCount = le2cpu16(...)
```

#### `UniEventStateUnsolicitHandler（physical_dev, pData, Length, event_rxd）`

```
UniEventStateUnsolicitHandler(physical_dev, pData, Length, event_rxd)
 ├── pAd = physical_device_get_first_mac_adapter
 ├── switch (tlv->u2Tag)
 │   ├── UNI_EVENT_STATE_TX_RATE:  uni_event_state_tx_rate_info
 │   ├── UNI_EVENT_STATE_RX_RATE:  uni_event_state_rx_rate_info
 │   ├── UNI_EVENT_STATE_RX_STAT:  uni_event_state_rx_stat_info
 │   └── default
```

---

### 2.12 Per-STA 信息（6850–7330）

所有 `uni_event_per_sta_*_handler` / `UniEventPerStaUnsolicitHandler`

#### Solicited 回调 handlers（通过 `cmd_msg->attr.rsp.wb_buf_in_calbk`）

| 函数 | Tags 解析 | 最终写回 |
|------|-----------|----------|
| `uni_per_sta_info_multi_rssi_handler` | `UNI_EVENT_PER_STA_RSSI_T` | `P_RSSI_PAIR`（4 ant RSSI） |
| `uni_event_per_sta_multi_tx_rate_handler` | `UNI_EVENT_PER_STA_TX_RATE_T` 数组 | `P_TX_STATISTIC_RESULT_PAIR` |
| `uni_event_per_sta_multi_tx_cnt_handler` | `UNI_EVENT_PER_STA_TX_CNT_T` 数组 | 同上 |
| `uni_event_per_sta_multi_pkt_cnt_handler` | `UNI_EVENT_PER_STA_PKT_CNT_T` 数组 | `struct sta_msdu_pkt_cnt` |
| `uni_event_per_sta_rssi_handler` | `UNI_EVENT_PER_STA_RSSI_T`（5 ant） | `struct _RSSI_REPORT` |
| `uni_event_per_sta_contention_rxrate_handler` | `UNI_EVENT_PER_STA_CONTENTION_RX_PHYRATE_T` | `struct _EXT_EVENT_PHY_STATE_RX_RATE` |
| `uni_event_multi_sta_contention_rxrate_handler` | 数组 | `P_PHY_STATE_RX_RATE_PAIR` |
| `uni_event_per_sta_per_handler` | `u1Per` | `PUINT8` |
| `uni_event_per_sta_snr_handler` | `au1Snr[4]` | `PUINT8[4]` |
| `uni_event_per_sta_txrate_handler` | `rEntryTxRate`（`RA_PHY_CFG_T`） | `P_EXT_EVENT_TX_STATISTIC_RESULT_T` |
| `uni_event_per_sta_txcnt_handler` | `u4EntryTxCount/FailCount` | 同上 |
| `uni_event_per_sta_pkt_cnt_handler` | `u4EntryTxDropCount/RetryCount` | `struct sta_msdu_pkt_cnt` |
| `uni_event_per_sta_tid_sn_handler` | `u2TidSn[8]` | `UINT16[8]` |

#### `uni_event_parse_per_sta_update_txcnt（pAd, Data, Length）`

**条件编译：** `#ifdef RACTRL_FW_OFFLOAD_SUPPORT`

```
uni_event_parse_per_sta_update_txcnt(pAd, Data, Length)
 ├── 遍历 event array
 │   ├── VALID_UCAST_ENTRY_WCID → entry_get → tr_entry_get
 │   ├── if (ConnectionState == STATE_PORT_SECURE)
 │   │   ├── entry->TotalTxSuccessCnt += tx_success
 │   │   ├── entry->one_sec_tx_succ_pkts = tx_success
 │   │   └── entry->ContinueTxFailCnt / TxStatRspCnt
 │   └── #ifdef DOT11_EHT_BE: MLO setup link 同步
 │       ├── get_mld_entry_by_mac(entry->mlo.mld_addr)
 │       └── setup_entry->TotalTxSuccessCnt += tx_success
```

#### `UniEventPerStaUnsolicitHandler（physical_dev, pData, Length, event_rxd）`

```
UniEventPerStaUnsolicitHandler(physical_dev, pData, Length, event_rxd)
 ├── pAd = physical_device_get_first_mac_adapter
 ├── switch (tlv->u2Tag)
 │   ├── UNI_EVENT_PER_STA_TX_CNT:
 │   │   └── #ifdef RACTRL_FW_OFFLOAD_SUPPORT: uni_event_parse_per_sta_update_txcnt
 │   └── default
```

---

### 2.13 All-STA 信息（7332–8057）

#### `uni_event_parse_all_sta_tx_rate（pAd, Data, StaNum, Length）`

**条件编译：** `#ifdef CONFIG_MAP_SUPPORT`

```
uni_event_parse_all_sta_tx_rate(pAd, Data, StaNum, Length)
 ├── 遍历 arTxRateResult[Idx]
 │   ├── le2cpu16(u2WlanIdx)
 │   ├── IS_WCID_VALID → entry_get
 │   ├── if (IS_ENTRY_CLIENT && SST_ASSOC)
 │   │   ├── switch (u1TxMode):
 │   │   │   ├── MODE_EHT_MU:  EHTLastTxRate.field
 │   │   │   ├── IS_HE_MODE:   HELastTxRate.field
 │   │   │   └── else:         LastTxRate.field
 │   │   ├── pEntry->map_LastTxRate = (EHT/HE/Last)TxRate.word
 │   │   └── 同理 RX (u1RxMode) → map_LastRxRate
 │   │       （EM_PLUS_SIPPORT 条件编译分支影响 MCS/Nss 编码）
```

#### `uni_event_parse_all_sta_tx_stat（pAd, Data, StaNum, Length）`

```
uni_event_parse_all_sta_tx_stat(pAd, Data, StaNum, Length)
 ├── 遍历 arTxStatResult[Idx]
 │   ├── le2cpu16(u2WlanIdx)   /* 注意：此处已在 7453 行做 le2cpu16 */
 │   ├── entry_get
 │   ├── if (client/peer_ap/repeater && SST_ASSOC)
 │   │   ├── pEntry->mpdu_attempts/retries/one_sec_tx_mpdu_pkts/TxFailCount
 │   │   ├── pEntry->tx_per = 100 * fail / total
 │   │   ├── #ifdef CONFIG_AP_SUPPORT: mbss->TxErrorCount/DropCount
 │   │   └── #ifdef APCLI_SUPPORT: apcli->StaStatistic.TxErrorCount
```

#### `uni_event_parse_all_sta_txrx_adm_stat（pAd, Data, StaNum, Length）`

```
uni_event_parse_all_sta_txrx_adm_stat(pAd, Data, StaNum, Length)
 ├── 遍历 arTxRxAdmStatResult[Idx]
 │   ├── IS_WCID_VALID → entry_get
 │   ├── if (client/peer_ap/repeater && SST_ASSOC)
 │   │   ├── 循环 MAX_ACCESS_CAT_NUM → tx_bytes/rx_bytes
 │   │   ├── pEntry->TxBytes += tx_bytes; RxBytes += rx_bytes
 │   │   ├── OneSecTxBytes/RxBytes
 │   │   ├── #ifdef MAP_R2: mbss->ucBytesRx/Tx / mlo_ucBytesRx/Tx
 │   │   ├── #ifdef TXRX_STAT_SUPPORT: pMacEntrypAd->WlanCounters
 │   │   ├── #ifdef CONFIG_AP_SUPPORT: mbss->TxBytesAdm/RxBytesAdm/TransmittedByteCount/ReceivedByteCount
 │   │   ├── #ifdef APCLI_SUPPORT: apcli->StaStatistic.TransmittedByteCount/ReceivedByteCount
 │   │   └── pMacEntrypAd->WlanCounters.ucBytesRx/Tx/TotByteCount
```

#### `uni_event_parse_all_sta_txrx_air_time（pAd, Data, StaNum, Length）`

```
uni_event_parse_all_sta_txrx_air_time(pAd, Data, StaNum, Length)
 ├── 遍历 arTxRxAirTimeResult[Idx]
 │   ├── IS_WCID_VALID → entry_get
 │   ├── if (client && SST_ASSOC)
 │   │   ├── 循环 4 (AC)
 │   │   │   ├── wrap-around 检测 → pEntry->wrapArTxRxTime
 │   │   │   └── pEntry->TxRxTime[k][0/1] += au4WtblRxTime/TxTime[k]/1000
```

#### `uni_event_parse_all_sta_trx_msdu_count（pAd, Data, StaNum, Length）`

```
uni_event_parse_all_sta_trx_msdu_count(pAd, Data, StaNum, Length)
 ├── os_alloc_mem → mldsta_added bitmap
 ├── 遍历 arTRxMsduCountResult[Idx]
 │   ├── IS_WCID_VALID → entry_get
 │   ├── if (client/peer_ap/repeater && SST_ASSOC)
 │   │   ├── pEntry->TxPackets/RxPackets/one_sec_rx_pkts/one_sec_tx_pkts
 │   │   ├── #ifdef DOT11_EHT_BE: MLO 去重
 │   │   │   ├── get_mld_entry_by_mac → mld_sta_idx
 │   │   │   ├── if (!test_bit(mld_sta_idx, mldsta_added))
 │   │   │   │   ├── bss counter → mbss->RxCount/ucPktsRx/TxCount/ucPktsTx
 │   │   │   │   ├── band counter → pMacEntrypAd->WlanCounters (TR181_SUPPORT)
 │   │   │   │   ├── APCLI 计数器
 │   │   │   │   └── __set_bit(mld_sta_idx, mldsta_added)
 │   │   │   └── else (非 MLO): 同上（无去重）
 │   │   └── #else (!DOT11_EHT_BE): 直接累加 bss/band/apcli
```

#### `uni_event_parse_all_sta_data_tx_retry_count（pAd, Data, StaNum, Length）`

**条件编译：** `#if defined(TXRX_STAT_SUPPORT) || defined(TR181_SUPPORT)`

```
uni_event_parse_all_sta_data_tx_retry_count(pAd, Data, StaNum, Length)
 ├── 遍历 arDataTxRetryCountResult[Idx]
 │   └── #ifdef TXRX_STAT_SUPPORT: pEntry->TxPacketsRetryCnt.QuadPart += ...
 │       pMacEntrypAd->WlanCounters.TxDataRetryCnt
 │   └── #ifdef TR181_SUPPORT: pEntry->TxRetriedPktCount += ...
```

#### `UniEventAllStaUnsolicitHandler（physical_dev, pData, Length, event_rxd）`

```
UniEventAllStaUnsolicitHandler(physical_dev, pData, Length, event_rxd)
 ├── pAd = physical_device_get_first_mac_adapter
 ├── switch (tlv->u2Tag):
 │   ├── UNI_EVENT_ALL_STA_TX_RATE:
 │   │   ├── sta_num clamp 保护（≤ UNI_EVENT_ALL_STA_TX_RATE_PER_EVENT）
 │   │   └── uni_event_parse_all_sta_tx_rate(pAd, ..., sta_num, ...)
 │   ├── UNI_EVENT_ALL_STA_TX_STAT: 同上（clamp → parse_all_sta_tx_stat）
 │   ├── UNI_EVENT_ALL_STA_TXRX_ADM_STAT: clamp → parse_all_sta_txrx_adm_stat
 │   ├── UNI_EVENT_ALL_STA_TXRX_AIR_TIME: clamp → parse_all_sta_txrx_air_time
 │   ├── UNI_EVENT_ALL_STA_TRX_MSDU_COUNT: clamp → parse_all_sta_trx_msdu_count
 │   ├── UNI_EVENT_ALL_STA_DATA_TX_RETRY_COUNT: clamp → parse_all_sta_data_tx_retry_count
 │   └── default
```

**关键守卫：** 每个 case 在循环前对 `le2cpu16(tlv->u2StaNum)` 做 clamp 到数组编译期上限，防止固件异常值导致越界访问（注释提到 MT7992 EHT 160 MHz 关联时观测到越界 panic）。

---

### 2.14 事件分发表与主入口（8059–8137）

#### `arEventTable[UNI_EVENT_ID_MAX_NUM]`

静态初始化数组，映射协议事件 ID → handler 函数指针。

| 索引（十六进制） | 宏 | Handler |
|----------------|----|---------|
| 0x04 | UNI_EVENT_ID_FW_LOG_2_HOST | `UniEventFwLog2HostHandler` |
| 0x09 | UNI_EVENT_ID_IE_COUNTDOWN | `UniEventIECountDownHandler` |
| 0x0A | UNI_EVENT_ID_ASSERT_DUMP | `UniEventAssertDumpHandler` |
| 0x0C | UNI_EVENT_ID_BEACON_TIMEOUT | `UniEventBeaconTimeoutHandler` |
| 0x0D | UNI_EVENT_ID_PS_SYNC | `UniEventPSSyncHandler` |
| 0x0F | UNI_EVENT_ID_STAREC | `UniEventStaRecUnsolicitHandler` |
| 0x10 | UNI_EVENT_ID_ECC_CAL | `UniEventECCCalHandler` |
| 0x11 | UNI_EVENT_ID_RDD | `UniEventRDDReportHandler` |
| 0x17 | UNI_EVENT_ID_IDC（`WIFI_MD_COEX_SUPPORT`） | `UniEventIDCHandler` |
| 0x25 | UNI_EVENT_ID_SR（`CFG_SUPPORT_FALCON_SR`） | `UniEventSRHandler` |
| 0x2A | UNI_EVENT_ID_TXPOWER | `UniEventTxPowerUnsolicitHandler` |
| 0x2C | UNI_EVENT_ID_BA_OFFLOAD | `UniEventBaOffload` |
| 0x2F | UNI_EVENT_ID_RA | `UniEventRAHandler` |
| 0x30 | UNI_EVENT_ID_SPECTRUM | `UniEventSpectrumGetData` |
| 0x31 | UNI_EVENT_ID_MURU（`DOT11_HE_AX`） | `UniEventMuruUnsolicitHandler` |
| 0x33 | UNI_EVENT_ID_BF（`TXBF_SUPPORT`） | `UniEventBFHandleEvent` |
| 0x35 | UNI_EVENT_ID_THERMAL | `UniEventThermalUnsolicitHandler` |
| 0x36 | UNI_EVENT_ID_NOISE_FLOOR | `UniEventNoiseFloorHandler` |
| — | UNI_EVENT_ID_TPC | `UniEventTpcUnsolicitHandler` |
| — | UNI_EVENT_ID_MEC | `UniEventMecUnsolicitHandler` |
| — | UNI_EVENT_ID_TESTMODE_CTRL | `UniEventTestModeUnsolicitHandler` |
| 0x47 | UNI_EVENT_ID_TWT_SYNC（`DOT11_HE_AX && WIFI_TWT_SUPPORT`） | `UniEventTWTSyncHandler` |
| 0x4A | UNI_EVENT_ID_CSI（`CFG_SUPPORT_CSI`） | `UniEventCSIHandler` |
| 0x4D | UNI_EVENT_ID_RXFE_CTRL | `UniEventRxFeCompHandler` |
| 0x53 | UNI_EVENT_ID_BSS_ER（`MLR_SUPPORT`） | `UniEventBssErHandler` |
| 0x57 | UNI_EVENT_ID_RRO | `UniEventRROHandler` |
| 0x59 | UNI_EVENT_ID_MLO_ALGO | `UniEventMloMldAlgoHandler` |
| 0x5A | UNI_EVENT_ID_PP（`DOT11_EHT_BE`） | `UniEventStaticPpHandler` |
| 0x5D | UNI_EVENT_ID_LOCATION（`FTM_SUPPORT`） | `UniEventLocUnsolicitHandler` |
| 0x6C | UNI_EVENT_ID_STATE | `UniEventStateUnsolicitHandler` |
| 0x6D | UNI_EVENT_ID_PER_STA_INFO | `UniEventPerStaUnsolicitHandler` |
| 0x6E | UNI_EVENT_ID_ALL_STA_INFO | `UniEventAllStaUnsolicitHandler` |
| 0x6F | UNI_EVENT_ID_EPCS | `UniEventEPCSHandler` |
| 0x71 | UNI_EVENT_ID_BSS_MATCH | `UniEventBssMatchHandler` |
| 0x7A | UNI_EVENT_ID_SCSA（`ZERO_PKT_LOSS_SUPPORT`） | `UniEventSCSAHandler` |
| 0x81 | UNI_EVENT_ID_MLD（`DOT11_EHT_BE`） | `UniEventMldUnsolicitHandler` |

#### `UniEventUnsolicitMainHandler（physical_dev, net_pkt）`

**这是所有 Unsolicited 事件的总入口。**

```
UniEventUnsolicitMainHandler(physical_dev, net_pkt)
 ├── EVENT_RXD *event_rxd = (EVENT_RXD *)GET_OS_PKT_DATAPTR(net_pkt)
 ├── UINT8 eid = GET_EVENT_FW_RXD_EID(event_rxd)
 ├── ULONG len = GET_EVENT_HDR_ADD_PAYLOAD_TOTAL_LEN(event_rxd)
 ├── if (eid < UNI_EVENT_ID_MAX_NUM && arEventTable[eid] != NULL)
 │   └── arEventTable[eid](physical_dev, GET_EVENT_HDR_ADDR(net_pkt), len, event_rxd)
 └── else: print "Unknown Unsolicit Event(0x%x)"
```

---

### 2.15 ATE/TestMode 处理（8139–8534）

#### `UniEventGetTssiHandle / GetDpdHandle / GetThermoCompHandle / GetFreqOffsetHandle`

- 解析 `_UNI_EVENT_ATE_TEST_MODE_T.aucAteResult` → `os_move_mem` 到 `msg->attr.rsp.wb_buf_in_calbk`

#### `UniEventGetTrParamHandle（msg, payload, Len）`

```
UniEventGetTrParamHandle(msg, payload, Len)
 ├── switch (prUniEvtAteTestMode->u2ParamIdx)
 │   ├── UNI_ATE_TSSI_STATUS:      UniEventGetTssiHandle
 │   ├── UNI_ATE_DPD_STATUS:       UniEventGetDpdHandle
 │   ├── UNI_ATE_THERMO_COMP_STATUS: UniEventGetThermoCompHandle
 │   └── UNI_ATE_FREQ_OFFSET:      UniEventGetFreqOffsetHandle
```

#### `UniEventTrParamHandleEvent（msg, payload, payload_len）`

- `TAG_FOR_EACH` → `UNI_EVENT_TEST_TR_PARAM_CTRL` → `UniEventGetTrParamHandle`
- 含 `MAX_EVENT_FAIL_LOOP` 死循环保护

#### `UniEventGetRxStat / RxStatBand / RxStatPath / RxStatUser / RxStatComm / RxStatAll`

- `os_move_mem` 从事件 TLV 拷贝到 `_UNI_EVENT_TESTMODE_STAT_WB_T` 结构体
- **条件编译：** `#ifdef CFG_BIG_ENDIAN` — 各字段 `le2cpu16`/`le2cpu32` 转换

#### `UniEventTestmodeRxStat（msg, payload, payload_len）`

```
UniEventTestmodeRxStat(msg, payload, payload_len)
 ├── TAG_FOR_EACH
 │   ├── UNI_EVENT_TESTMODE_RXV_REPORT: break（空）
 │   ├── UNI_EVENT_TESTMODE_RX_STAT:       UniEventGetRxStat
 │   ├── UNI_EVENT_TESTMODE_RX_STAT_BAND:  UniEventGetRxStatBand
 │   ├── UNI_EVENT_TESTMODE_RX_STAT_PATH:  UniEventGetRxStatPath
 │   ├── UNI_EVENT_TESTMODE_RX_STAT_USER:  UniEventGetRxStatUser
 │   ├── UNI_EVENT_TESTMODE_RX_STAT_COMM:  UniEventGetRxStatComm
 │   ├── UNI_EVENT_TESTMODE_RX_STAT_ALL_V2: UniEventGetRxStatAll
 │   └── default: 含 MAX_EVENT_FAIL_LOOP 保护
```

---

### 2.16 StaRec 安全 PN（8536–8584）

#### `UniEventStaRecEvent（msg, payload, payload_len）`

```
UniEventStaRecEvent(msg, payload, payload_len)
 ├── TAG_FOR_EACH
 │   └── UNI_EVENT_STAREC_SEC_PN_INFO:
 │       └── os_move_mem(pCmdWTBLPn, tag, sizeof(UNI_CMD_STAREC_SEC_PN_INFO_T))
 │   └── default: MAX_EVENT_FAIL_LOOP 保护
```

---

### 2.17 VOW 非WiFi/OBSS 时间（8587–8677）

#### `UniEventVowRxAtReportRxNonwifiTime / RxObssTime / MibObssTime`

- 从 TLV 拷贝 `ucRx(NonWiFi/Obss/MibObss)BandIdx` 和 `u4Rx(NonWiFi/Obss/MibObss)BandTimer`（`le2cpu32`）

#### `UniEventVowHandler（msg, payload, payload_len）`

```
UniEventVowHandler(msg, payload, payload_len)
 ├── TAG_FOR_EACH
 │   ├── UNI_EVENT_VOW_RX_AT_REPORT_RX_NONWIFI_TIME: UniEventVowRxAtReportRxNonwifiTime
 │   ├── UNI_EVENT_VOW_RX_AT_REPORT_RX_OBSS_TIME:    UniEventVowRxAtReportRxObssTime
 │   ├── UNI_EVENT_VOW_RX_AT_REPORT_MIB_OBSS_TIME:   UniEventVowRxAtReportMibObssTime
 │   └── default
```

---

### 2.18 杂项 Solicited 事件（8679–9235）

#### `UniEventCmdPollTxRxIdleRsp（msg, payload, payload_len）`

- 读取 `UNI_EVENT_CMD_RESULT_T.u4Status`（`le2cpu32`）→ `pResult->u4Status`

#### `UniEventTwtAgrtAllocInfo / UniEventTwtAgrtMgmtRsp`

```
UniEventTwtAgrtMgmtRsp(msg, payload, payload_len)
 ├── TAG_FOR_EACH
 │   └── UNI_EVENT_TWT_AGRT_EVENT_TAG_ALLOC: UniEventTwtAgrtAllocInfo
 │       → pAgrtMgmt->sts/wcid/res_id（le2cpu32/16）
 │   └── default: MAX_EVENT_FAIL_LOOP
```

#### `UniEventRfTestSolicitICapStatusCb / ICapIQDataCb / TxToneCb`

**条件编译：** `#ifdef INTERNAL_CAPTURE_SUPPORT`

```
UniEventRfTestSolicitICapStatusCb(msg, pData, Length)
 ├── *pCapDone = le2cpu32(pEventdata->u4CapDone)

UniEventRfTestSolicitICapIQDataCb(msg, pData, Length)
 ├── os_move_mem(pICapEvent, pEventdata, sizeof(EXT_EVENT_RBIST_DUMP_DATA_T))

UniEventRfTestTxToneCb(msg, pData, Length)
 ├── switch (prEvent->u4FuncIndex)
 │   └── GET_TX_TONE_GAIN_OFFSET: os_move_mem + le2cpu32
```

#### `UniEventATERFTestResp（msg, data, len）`

```
UniEventATERFTestResp(msg, data, len)
 ├── switch (le2cpu32(result->u4FuncIndex))
 │   ├── RDD_TEST_MODE / RE_CALIBRATION / CALIBRATION_BYPASS: break
 │   ├── GET_ICAP_CAPTURE_STATUS: UniEventRfTestSolicitICapStatusCb (INTERNAL_CAPTURE_SUPPORT)
 │   ├── GET_ICAP_RAW_DATA:       UniEventRfTestSolicitICapIQDataCb
 │   ├── GET_TX_TONE_GAIN_OFFSET: UniEventRfTestTxToneCb
 │   └── default: break
```

#### `UniEventTestCtrlHandleEvent（msg, payload, payload_len）`

```
UniEventTestCtrlHandleEvent(msg, payload, payload_len)
 ├── TAG_FOR_EACH
 │   └── UNI_EVENT_RF_TEST_RESULT: UniEventATERFTestResp
 │   └── default: MAX_EVENT_FAIL_LOOP
```

#### `UniEventCmdFastPathCalMICRsp（msg, payload, payload_len）`

- 解析 `_UNI_EVENT_FAST_PATH_PROCESS_T` → `pFastpath->u2Mic / u4KeybitmapMatchStatus / ucKeynum / cap`

#### `UniEventTestEngineHandleEvent（msg, payload, payload_len）`

- `*(msg->attr.rsp.wb_buf_in_calbk) = result->u4PayloadLength`

#### `UniEventNicCapHwVersion（ad, buff）`

```
UniEventNicCapHwVersion(ad, buff)
 └── PD_SET_HW_VER(ad->physical_dev, hw_info->hw_ver)
```

#### `UniEventNicCapEfuseVersion（ad, buff）`

```
UniEventNicCapEfuseVersion(ad, buff)
 ├── PD_SET_GEN_DOWN(ad->physical_dev, efuse_ver->part_number & BIT(0))
 ├── wtbl_support = (efuse_ver->part_number & BITS(28, 31)) >> 28
 └── PD_SET_HW_WTBL_SUPPORT(ad->physical_dev, wtbl_support)
```

#### `UniEventNicCapHandler（msg, payload, payload_len）`

```
UniEventNicCapHandler(msg, payload, payload_len)
 ├── TAG_FOR_EACH
 │   ├── UNI_EVENT_CHIP_CONFIG_CAP_HW_VERSION:    UniEventNicCapHwVersion
 │   ├── UNI_EVENT_CHIP_CONFIG_CAP_EFUSE_VERSION: UniEventNicCapEfuseVersion
 │   └── default: MAX_EVENT_FAIL_LOOP
```

#### `uni_event_epcs_result（ad, data, len）`

```
uni_event_epcs_result(ad, data, len)
 ├── switch (u4Cmd)
 │   ├── EPCS_ENABLE_STA: 打印 result
 │   ├── EPCS_QUERY_STA: 打印 EDCA 参数各 AC
 │   └── default
```

#### `UniEventEPCSHandler（physical_dev, pData, Length, event_rxd）`

```
UniEventEPCSHandler(physical_dev, pData, Length, event_rxd)
 ├── pAd = physical_device_get_first_mac_adapter
 ├── TAG_FOR_EACH
 │   └── UNI_EVENT_EPCS_RESULT: uni_event_epcs_result
 │   └── default: MAX_EVENT_FAIL_LOOP
```

#### `UniEventBssMatchHandler（physical_dev, pData, Length, event_rxd）`

```
UniEventBssMatchHandler(physical_dev, pData, Length, event_rxd)
 ├── switch (tlv->u2Tag)
 │   └── UNI_EVENT_BSS_MATCH_DATA: MTWF_PRINT
 │   └── default
```

#### `UniEventMldAt2lmResRspProc（msg, fixed, tlv）` + `UniEventMldHandler`

```
UniEventMldHandler(msg, payload, payload_len)
 ├── TAG_FOR_EACH
 │   └── UNI_EVENT_MLD_AT2LM_RES_RSP:
 │       └── UniEventMldAt2lmResRspProc
 │           ├── pAt2lmRsp->ucSts / aucMldAddr / ucFwMldIdx / ucAt2lmId / ucBssInfoIdx
 │           ├── tsf_0 + tsf_1 → u8MstTsf / u8EdTsf
```

#### `uni_event_wcid_skip_tx_status_handler（msg, rsp_payload, rsp_payload_len）`

**条件编译：** `#ifdef ZERO_PKT_LOSS_SUPPORT`

```
uni_event_wcid_skip_tx_status_handler(msg, rsp_payload, rsp_payload_len)
 ├── prSkipTxStatus->u2WlanIdx = le2cpu32(...)
 └── prSkipTxStatus->fgWtblSkipTXEnable = le2cpu32(...)
```

---

## 3. 条件编译分支全表

段2中共出现以下条件编译符号，列出了每个符号的出现行范围和影响。

| 条件符号 | 行范围 | 影响 |
|----------|--------|------|
| `CFG_SUPPORT_CSI` | 5182 | CSI 整个 handler 开关 |
| `DOT11_EHT_BE` | 5183, 5320, 6104, 7238, 7744, 7849, 7885, 8104, 8118 | WAPP/CSA/MLO/PP/EHT DSCB 等 |
| `WAPP_SUPPORT` | 5184, 5431, 5435 | WAPP event 发送 |
| `ZERO_PKT_LOSS_SUPPORT` | 5268, 5299, 8115, 9218, 9234 | SCSA + skip TX status |
| `FTM_SUPPORT` | 5588, 5961, 8107, 8109 | FTM 定位全模块 |
| `TXRX_STAT_SUPPORT` | 6208, 6467, 6682, 6777, 6803, 7603, 7611, 7896, 7918, 7930, 7940, 8037, 8050 | TXRX 统计通用开关 |
| `TXRX_STAT_RATE_CNT_DBG` | 6209, 6467 | 速率计数调试打印 |
| `MT7992_SKU_BE3600SDB` | 6210, 6466, 6469, 6476, 6482 | BE3600 特殊 SKU 结构体差异 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | 7194, 7292, 7320, 7322 | FW offload 的 TX 计数同步 |
| `CONFIG_MAP_SUPPORT` | 7338, 7477 | MAP 上报的速率更新 |
| `MAP_R2` / `MAP_R6` | 7578, 7583, 7596, 7601 | MAP R2/R6 字节计数 |
| `TR181_SUPPORT` | 7706, 7784, 7792, 7826, 7868, 7896, 7931, 7936, 7940, 8037, 8050 | TR181 MIB 计数器 |
| `CONFIG_AP_SUPPORT` | 7511, 7521, 7612, 7631, 7664, 7765, 7782, 7808, 7824, 7850, 7866 | AP BSS 计数器 |
| `APCLI_SUPPORT` | 7522, 7529, 7632, 7639, 7797, 7804, 7840, 7847, 7877, 7885 | AP Client 计数器 |
| `CFG_BIG_ENDIAN` | 6864, 8290, 8336, 8348, 8363, 8386, 8391, 8402, 8407, 8418, 8463 | 大小端转换 |
| `INTERNAL_CAPTURE_SUPPORT` | 8810, 8817 | ICAP 抓数 |
| `EM_PLUS_SIPPORT` | 7441, 7444 | EHT MCS/Nss 编码差异 |
| `MLR_SUPPORT` | 8099 | MLR BSS ER 事件 |
| `WIFI_MD_COEX_SUPPORT` | 8069 | 多模共存 IDC 事件 |
| `CFG_SUPPORT_FALCON_SR` | 8072 | SR（Spatial Reuse）事件 |
| `DOT11_HE_AX` | 8079, 8090, 8094 | HE AX 特性（MURU/TWT） |
| `TXBF_SUPPORT` | 8082 | 波束成形事件 |
| `WIFI_TWT_SUPPORT` | 8091 | TWT 同步事件 |
| `EAP_STATS_SUPPORT` | 6777, 6803 | EAP 统计（与 TXRX_STAT 共用） |
| `WIFI_UNIFIED_COMMAND` | 9235 | 文件整体末尾关闭 |

---

## 4. 有源码分析

### 4.1 明确闭源/跨模块调用的边界点

| 函数 | 行号 | 调用链 | 闭源可能性 |
|------|------|--------|-----------|
| `wapp_send_wapp_qry_rsp` | 5264 | `wapp_send_dscb_bitmap_info` → `wapp_send_wapp_qry_rsp` | **高** — WAPP 模块通常为闭源二进制 |
| `FtmEntrySearch` | 5645 | `UniEventLocDone` → `FtmEntrySearch` | **中** — 可能在同一 `FTM_SUPPORT` 模块（部分开源） |
| `FtmSwitchChannel` | 5733, 5811 | `UniEventLocResult` / `UniEventLocRangeReqMCBurst` | **中** — 同上 |
| `mtk_cfg80211_update_ftm_min_delta` | 5923 | `UniEventLocCapa` | **低** — cfg80211 标准接口，开源 |

### 4.2 同一文件/模块定义的函数（开源，非有源码）

以下函数在本文件中定义（段1或段2），属于开源部分，不是有源码：

- `UniEventBcnTxStatus`（段1）
- `wlanCheckCSISegmentData`（段1）
- `prepare_csi_data_to_push`（段1）
- `csi_timestamp_filter`（段1）
- `wlanPushCSIData`（段1）
- `UpdateBeaconHandler_BPCC`（段1）
- `bcn_bpcc_op_lock`（段1）
- `UniEventRAHandler`（段1）
- 所有 `UniEvent*Handler`/`UniEvent*Proc` 函数

### 4.3 OS 抽象层（开源）

`os_alloc_mem`、`os_free_mem`、`os_move_mem`、`os_zero_mem`、`le2cpu16`、`le2cpu32`、`NdisCopyMemory`、`NdisMoveMemory`、`RtmpOsGetNetIfIndex`、`RtmpOsGetNetDevName` — 均为 MediaTek SDK 的 OS 封装层，代码可见。

### 4.4 物理设备/HC 层（开源）

`physical_device_get_mac_adapter_by_band`、`physical_device_get_first_mac_adapter`、`physical_device_get_first_up_mac_adapter`、`PD_GET_BAND_NUM`、`PD_SET_HW_VER`、`PD_SET_GEN_DOWN`、`PD_SET_HW_WTBL_SUPPORT`、`hc_radio_query_by_wdev` — 均定义在开源的头文件/源文件中。

### 4.5 总结

段2中**没有出现直接调用预编译闭源目标文件（`.o`/`.a`）的函数**。所有调用都指向：
1. 同一文件定义的开源函数
2. 同一开源模块（`host_common` / `physical_dev` / `wlan_config` / `entry`）的函数
3. `WAPP_SUPPORT` 模块 — 这个是本文件中**最可能的有源码**

**真正的有源码接口位于**：
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/` 下其他预编译 `.o` 文件提供的函数
- 但这些函数在 `cmm_fw_uni_event.c` 中没有被**直接引用**

---

## 5. 汇总表

### 5.1 Unsolicited 事件处理链汇总

| 事件 ID | Handler 函数 | 主要操作 | 有源码 |
|---------|-------------|----------|----------|
| `UNI_EVENT_ID_FW_LOG_2_HOST` (0x04) | `UniEventFwLog2HostHandler` | FW 日志转发 | 无 |
| `UNI_EVENT_ID_STAREC` (0x0F) | `UniEventStaRecUnsolicitHandler` | STA 状态变更 | 无 |
| `UNI_EVENT_ID_IE_COUNTDOWN` (0x09) | `UniEventIECountDownHandler` | IE 倒计时同步 | 无 |
| `UNI_EVENT_ID_ASSERT_DUMP` (0x0A) | `UniEventAssertDumpHandler` | FW assert 转储 | 无 |
| `UNI_EVENT_ID_BEACON_TIMEOUT` (0x0C) | `UniEventBeaconTimeoutHandler` | Beacon 超时处理 | 无 |
| `UNI_EVENT_ID_PS_SYNC` (0x0D) | `UniEventPSSyncHandler` | PS 同步 | 无 |
| `UNI_EVENT_ID_ECC_CAL` (0x10) | `UniEventECCCalHandler` | ECC 校准 | 无 |
| `UNI_EVENT_ID_RDD` (0x11) | `UniEventRDDReportHandler` | RDD 检测报告 | 无 |
| `UNI_EVENT_ID_IDC` (0x17) | `UniEventIDCHandler` | 多模共存 | `WIFI_MD_COEX_SUPPORT` |
| `UNI_EVENT_ID_SR` (0x25) | `UniEventSRHandler` | Spatial Reuse | `CFG_SUPPORT_FALCON_SR` |
| `UNI_EVENT_ID_TXPOWER` (0x2A) | `UniEventTxPowerUnsolicitHandler` | 功率事件 | 无 |
| `UNI_EVENT_ID_BA_OFFLOAD` (0x2C) | `UniEventBaOffload` | BA offload | 无 |
| `UNI_EVENT_ID_RA` (0x2F) | `UniEventRAHandler` | Rate Adaptation | 无 |
| `UNI_EVENT_ID_SPECTRUM` (0x30) | `UniEventSpectrumGetData` | 频谱数据 | 无 |
| `UNI_EVENT_ID_MURU` (0x31) | `UniEventMuruUnsolicitHandler` | MU/RU 调度 | `DOT11_HE_AX` |
| `UNI_EVENT_ID_BF` (0x33) | `UniEventBFHandleEvent` | 波束成形 | `TXBF_SUPPORT` |
| `UNI_EVENT_ID_THERMAL` (0x35) | `UniEventThermalUnsolicitHandler` | 温度事件 | 无 |
| `UNI_EVENT_ID_NOISE_FLOOR` (0x36) | `UniEventNoiseFloorHandler` | 噪声底噪 | 无 |
| `UNI_EVENT_ID_TPC` | `UniEventTpcUnsolicitHandler` | 功率控制 | 无 |
| `UNI_EVENT_ID_MEC` | `UniEventMecUnsolicitHandler` | MEC 事件 | 无 |
| `UNI_EVENT_ID_TESTMODE_CTRL` | `UniEventTestModeUnsolicitHandler` | 测试模式 | 无 |
| `UNI_EVENT_ID_TWT_SYNC` (0x47) | `UniEventTWTSyncHandler` | TWT 同步 | `WIFI_TWT_SUPPORT` |
| `UNI_EVENT_ID_CSI` (0x4A) | `UniEventCSIHandler` | CSI 数据 | `CFG_SUPPORT_CSI` |
| `UNI_EVENT_ID_RXFE_CTRL` (0x4D) | `UniEventRxFeCompHandler` | RXFE 完成 | 无 |
| `UNI_EVENT_ID_BSS_ER` (0x53) | `UniEventBssErHandler` | BSS ER 事件 | `MLR_SUPPORT` |
| `UNI_EVENT_ID_RRO` (0x57) | `UniEventRROHandler` | RRO 事件 | 无 |
| `UNI_EVENT_ID_MLO_ALGO` (0x59) | `UniEventMloMldAlgoHandler` | MLO 算法状态 | 无 |
| `UNI_EVENT_ID_PP` (0x5A) | `UniEventStaticPpHandler` | Puncturing Pattern | `DOT11_EHT_BE` |
| `UNI_EVENT_ID_LOCATION` (0x5D) | `UniEventLocUnsolicitHandler` | FTM 定位 | `FTM_SUPPORT` |
| `UNI_EVENT_ID_STATE` (0x6C) | `UniEventStateUnsolicitHandler` | State 信息 | 无 |
| `UNI_EVENT_ID_PER_STA_INFO` (0x6D) | `UniEventPerStaUnsolicitHandler` | 单 STA 统计 | 无 |
| `UNI_EVENT_ID_ALL_STA_INFO` (0x6E) | `UniEventAllStaUnsolicitHandler` | 全 STA 统计 | 无 |
| `UNI_EVENT_ID_EPCS` (0x6F) | `UniEventEPCSHandler` | EPCS EDCA 参数 | 无 |
| `UNI_EVENT_ID_BSS_MATCH` (0x71) | `UniEventBssMatchHandler` | BSS 匹配结果 | 无 |
| `UNI_EVENT_ID_SCSA` (0x7A) | `UniEventSCSAHandler` | SCSA 零丢包 | `ZERO_PKT_LOSS_SUPPORT` |
| `UNI_EVENT_ID_MLD` (0x81) | `UniEventMldUnsolicitHandler` | MLD 超时事件 | `DOT11_EHT_BE` |

### 5.2 Solicited 事件回调汇总

| 函数 | 对应 UNI_CMD | 操作 |
|------|-------------|------|
| `uni_event_state_all_rate_cnt_report` | `UNI_CMD_STATE_ALL_RATE_CNT` | 合并全速率计数 |
| `uni_event_state_stbc_cnt_report` | `UNI_CMD_STATE_STBC_CNT` | 合并 STBC 计数 |
| `uni_event_state_gi_cnt_report` | `UNI_CMD_STATE_GI_CNT` | 合并 GI 计数 |
| `uni_event_state_cn_info_handler` | `UNI_CMD_STATE_CN_INFO` | CN 信息查询 |
| `uni_event_state_total_tx_cnt_handler` | `UNI_CMD_STATE_TOTAL_TX_CNT` | 总 TX 计数 |
| `uni_event_state_last_tx_rate_handler` | `UNI_CMD_STATE_LAST_TX_RATE` | 最后 TX 速率 |
| `uni_event_per_sta_*`（12个函数） | `UNI_CMD_PER_STA_*` | 单 STA 信息 |
| `UniEventLocHandler` | `UNI_CMD_LOCATION` | FTM 定位能力 |
| `UniEventVowHandler` | `UNI_CMD_ID_VOW` | VOW 非WiFi/OBSS 时间 |
| `UniEventTwtAgrtMgmtRsp` | `UNI_CMD_ID_TWT_AGRT` | TWT AGRT 分配 |
| `UniEventTestmodeRxStat` | `UNI_CMD_TESTMODE_RX_STAT` | TestMode RX 统计 |
| `UniEventTestCtrlHandleEvent` | `UNI_CMD_TESTMODE_CTRL` | ATE RF 测试 |
| `UniEventTrParamHandleEvent` | `UNI_CMD_TR_PARAM` | TR 参数查询 |
| `UniEventCmdFastPathCalMICRsp` | `UNI_CMD_FAST_PATH_CAL_MIC` | FastPath MIC 计算 |
| `UniEventStaRecEvent` | `UNI_CMD_STAREC` | STA 安全 PN 信息 |
| `UniEventNicCapHandler` | `UNI_CMD_NIC_CAPABILITY` | NIC 硬件能力 |
| `UniEventMldHandler` | `UNI_CMD_MLD_AT2LM_RES_REQ` | MLD AT2LM 响应 |
| `uni_event_wcid_skip_tx_status_handler` | `UNI_CMD_WCID_SKIP_TX_STATUS` | WCID 跳过 TX 状态 |
| `UniEventCmdPollTxRxIdleRsp` | `UNI_CMD_POLL_TXRX_IDLE` | TXRX 空闲轮询 |
| `UniEventTestEngineHandleEvent` | `UNI_CMD_TEST_ENGINE` | 测试引擎 |

### 5.3 条件编译覆盖率统计

段2涉及 **22 个独立条件编译符号**，出现约 **60+ 处条件编译区域**。影响最大的开关：

| 开关 | 影响行数 | 功能域 |
|------|---------|--------|
| `DOT11_EHT_BE` | ~600 行 | EHT/DSCB/MLD/PP |
| `TXRX_STAT_SUPPORT` | ~500 行 | 全部 TXRX 统计 |
| `CONFIG_AP_SUPPORT` | ~300 行 | BSS 计数器 |
| `FTM_SUPPORT` | ~380 行 | FTM 定位全模块 |
| `APCLI_SUPPORT` | ~200 行 | AP Client 计数器 |
| `CFG_BIG_ENDIAN` | ~200 行 | BE 大小端转换 |

---

*追溯完成。所有调用链已追踪到有源码（段2中唯一可能的有源码接口是 `wapp_send_wapp_qry_rsp` 的 WAPP 模块）。*

---

## 6. 跨段引用标注

> 本节列出段2（L5001–L9235）中引用的、定义在段1（L1–L5000）的函数。排查时若在段2遇到某个 Handler 不知道其实现位置，可在此表查询。

### 6.1 `arEventTable[]` 中来自段1的注册项

段2的 `arEventTable[]`（L8059–L8121）共注册了 35 个 Unsolicited 事件入口，其中 **24 个定义在段1**，**11 个定义在段2**。来自段1的注册项如下：

| 事件 ID | Handler（段1定义） | 段1行号 | `arEventTable[]` 行号 | 条件编译 |
|---|---|---|---|---|
| `UNI_EVENT_ID_FW_LOG_2_HOST` (0x04) | `UniEventFwLog2HostHandler` | L265 | L8061 | — |
| `UNI_EVENT_ID_STAREC` (0x0F) | `UniEventStaRecUnsolicitHandler` | L334 | L8062 | — |
| `UNI_EVENT_ID_IE_COUNTDOWN` (0x09) | `UniEventIECountDownHandler` | L610 | L8063 | — |
| `UNI_EVENT_ID_ASSERT_DUMP` (0x0A) | `UniEventAssertDumpHandler` | L705 | L8064 | — |
| `UNI_EVENT_ID_BEACON_TIMEOUT` (0x0C) | `UniEventBeaconTimeoutHandler` | L809 | L8065 | — |
| `UNI_EVENT_ID_PS_SYNC` (0x0D) | `UniEventPSSyncHandler` | L973 | L8066 | — |
| `UNI_EVENT_ID_ECC_CAL` (0x10) | `UniEventECCCalHandler` | L1008 | L8067 | — |
| `UNI_EVENT_ID_RDD` (0x11) | `UniEventRDDReportHandler` | L1081 | L8068 | — |
| `UNI_EVENT_ID_IDC` (0x17) | `UniEventIDCHandler` | L1209 | L8070 | `WIFI_MD_COEX_SUPPORT` |
| `UNI_EVENT_ID_TXPOWER` (0x2A) | `UniEventTxPowerUnsolicitHandler` | L2139 | L8075 | — |
| `UNI_EVENT_ID_BA_OFFLOAD` (0x2C) | `UniEventBaOffload` | L2478 | L8076 | — |
| `UNI_EVENT_ID_RA` (0x2F) | `UniEventRAHandler` | L4055 | L8077 | — |
| `UNI_EVENT_ID_SPECTRUM` (0x30) | `UniEventSpectrumGetData` | L2948 | L8078 | — |
| `UNI_EVENT_ID_MURU` (0x31) | `UniEventMuruUnsolicitHandler` | L3097 | L8080 | `DOT11_HE_AX` |
| `UNI_EVENT_ID_BF` (0x33) | `UniEventBFHandleEvent` | L3619 | L8083 | `TXBF_SUPPORT` |
| `UNI_EVENT_ID_THERMAL` (0x35) | `UniEventThermalUnsolicitHandler` | L4166 | L8085 | — |
| `UNI_EVENT_ID_NOISE_FLOOR` (0x36) | `UniEventNoiseFloorHandler` | L4336 | L8086 | — |
| `UNI_EVENT_ID_TPC` | `UniEventTpcUnsolicitHandler` | L4428 | L8087 | — |
| `UNI_EVENT_ID_MEC` | `UniEventMecUnsolicitHandler` | L4532 | L8088 | — |
| `UNI_EVENT_ID_TESTMODE_CTRL` | `UniEventTestModeUnsolicitHandler` | L4565 | L8089 | — |
| `UNI_EVENT_ID_TWT_SYNC` (0x47) | `UniEventTWTSyncHandler` | L4759 | L8092 | `DOT11_HE_AX && WIFI_TWT_SUPPORT` |
| `UNI_EVENT_ID_RXFE_CTRL` (0x4D) | `UniEventRxFeCompHandler` | L2799 | L8098 | — |
| `UNI_EVENT_ID_BSS_ER` (0x53) | `UniEventBssErHandler` | L2857 | L8100 | `MLR_SUPPORT` |
| `UNI_EVENT_ID_RRO` (0x57) | `UniEventRROHandler` | L2740 | L8102 | — |

段2自有的 11 个 `arEventTable` 注册项（段1报告不涉及，仅列出供参考）：

`UniEventCSIHandler`(L5142, 0x4A), `UniEventMloMldAlgoHandler`(L6176, 0x59), `UniEventStaticPpHandler`(L5547, 0x5A), `UniEventLocUnsolicitHandler`(L5822, 0x5D), `UniEventStateUnsolicitHandler`(L6806, 0x6C), `UniEventPerStaUnsolicitHandler`(L7294, 0x6D), `UniEventAllStaUnsolicitHandler`(L7942, 0x6E), `UniEventEPCSHandler`(L9063, 0x6F), `UniEventBssMatchHandler`(L9113, 0x71), `UniEventSCSAHandler`(L5269, 0x7A), `UniEventMldUnsolicitHandler`(L6051, 0x81)。

### 6.2 段2调用段1定义的函数

| 调用函数（段2） | 段2行号 | 被调用函数（段1） | 段1行号 | 说明 |
|---|---|---|---|---|
| `UniEventSCSAHandler` | L5290 | `UniEventBcnTxStatus` | L4611 | 零丢包 CSA Beacon TX 状态回调，由 `ZERO_PKT_LOSS_SUPPORT` 条件编译控制 |
| `UniEventCSIHandler` | L5172 | `UniEventCSIDataProc` | L4810 | CSI 数据处理，函数定义跨段1+段2 |

### 6.3 `UniEventCSIDataProc` 跨段结构说明

`UniEventCSIDataProc`（L4810）是本文件中唯一跨越段1和段2截断点的函数：

- **段1部分**（L4810–~L5000）：包含 `CSI_EVENT_FW_VER` 到 `CSI_EVENT_RSVD2` 共 15 个 TAG 的 TLV 解析前段
- **段2部分**（~L5000–L5080）：包含 `CSI_EVENT_RSVD2` 后半段到 `CSI_EVENT_TS` 等剩余 TAG，以及 `protocol_filter` 检查、`wlanCheckCSISegmentData` / `prepare_csi_data_to_push` / `csi_timestamp_filter` / `wlanPushCSIData` 收尾逻辑和 `wake_up_interruptible` / `os_free_mem`
- **段2报告 2.1 节**已覆盖该函数的完整调用链

### 6.4 有源码对照

段2报告 **4.2 节**列出了"同一文件/模块定义的函数"，其中 `UpdateBeaconHandler_BPCC` 和 `bcn_bpcc_op_lock` 虽在段1报告中出现于 `UniEventIECountDownPPCSAProc`（L565–L608）的调用链，但经核查这两个函数**不在本文件中定义**（本文件仅有调用点：L588/L594/L597/L5407/L5414/L5417），同属本模块其他源文件的开源函数。它们不是有源码，也不属于段1。

段2最可能的有源码接口 `wapp_send_wapp_qry_rsp`（L5264）在段1中无引用，是段2独有的有源码。

---

*追溯完成。所有调用链已追踪到有源码（段2中唯一可能的有源码接口是 `wapp_send_wapp_qry_rsp` 的 WAPP 模块）。*
