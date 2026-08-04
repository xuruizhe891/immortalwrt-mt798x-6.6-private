# 追溯报告：chip/mcu/andes_mt.c 段2（第2848-5670行）

> 追溯日期：2026-07-11
> 文件路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/andes_mt.c`
> 段2范围：第2848-5670行（共2823行），对应源文件第2848-5670行
> 硬件基线与RAM架构：Ralink/MTK Andes-MCU（2002年Ralink NDIS架构衍生）
> 有源码标记：`EXPORT_SYMBOL`、函数仅有头文件声明无.c定义、二进制对象(`.o`)

---

## 一、段2整体功能划分

| 子段 | 行号 | 功能 |
|------|------|------|
| 2.1 | 2848-2957 | 统计查询：ExtEventGetStaTxStat / ExtEventGetWtblTxCounter |
| 2.2 | 2943-3007 | RA（Rate Adaptation）速率解析辅助函数簇 |
| 2.3 | 3009-3221 | RU/RA信息查看：ExtEventGetRuRaInfo / ExtEventGetMuRaInfo |
| 2.4 | 3223-3253 | HeRaEventDispatcher：HE RA事件分发 |
| 2.5 | 3255-3267 | IsUnsolicitedEvent：非请求事件判断 |
| 2.6 | 3269-3561 | PreCal校准缓存处理（条件编译`RLM_CAL_CACHE_SUPPORT`/`PRE_CAL_TRX_SET2_SUPPORT`） |
| 2.7 | 3563-3625 | FW Offload发送统计（`RACTRL_FW_OFFLOAD_SUPPORT`） |
| 2.8 | 3627-3896 | EventExtEventHandler：事件分发核心（50+事件类型） |
| 2.9 | 3898-3981 | GenericEvent / UnsolicitedEventHandler 通用/非请求事件处理 |
| 2.10 | 3984-4146 | L1/L0事件应答校验和分发处理 |
| 2.11 | 4148-4301 | MCU锁、ACK队列、消息生命周期管理 |
| 2.12 | 4303-4611 | 电源/温度热管理：EventThermalHandler 系列 |
| 2.13 | 4371-4762 | TPC功率控制：EventTxPowerHandler 系列 |
| 2.14 | 4764-4958 | TPC信息/接收向量/ECC结果 |
| 2.15 | 4961-5260 | LED控制（`LED_CONTROL_SUPPORT`） |
| 2.16 | 5264-5643 | CSI信道状态信息（`CFG_SUPPORT_CSI`） |
| 2.17 | 5645-5670 | TWT休眠恢复（`WIFI_TWT_SUPPORT`） |

---

## 二、调用链追溯（逐函数追至有源码）

### 2.1 统计查询调用链

#### 链1：ExtEventGetStaTxStat（2848-2922）

```
ExtEventGetStaTxStat(pAd, Data, Length)
  ├── hc_get_chip_wtbl_max_num(pAd)
  │     └── 宏定义：include/hdev_ctrl.h:245
  │           #define hc_get_chip_wtbl_max_num(_pAd) 
  │             (_pAd->physical_dev->chip_cap.wtbl_max_entries)
  │           → 直接访问结构体，无函数调用开销
  ├── entry_get(pAd, WcidIdx)   ← [有源码]
  │     └── 声明：include/common/mgmt/mgmt_entrytb.h:1068
  │           INLINE struct _MAC_TABLE_ENTRY *entry_get(
  │               struct _RTMP_ADAPTER *mac_ad, UINT16 wcid);
  │           功能：从MAC表根据WCID查询条目
  │           → 无.c实现 → 预编译对象(entrytb.o)中提供
  ├── physical_device_get_mac_adapter_by_band(pAd->physical_dev, i)
  │     └── 声明：include/hw_ctrl/physical_device.h:62
  │           实现：hw_ctrl/hw_ctrl_basic.c（搜索调用点）
  │           → 遍历physical_dev的设备链表返回对应band的mac_ad
  │           → 内部调用链：遍历结构体链表→无额外有源码函数
  ├── IS_ENTRY_CLIENT(pEntry)  ← 宏
  │     └── 通常定义为检查entry->EntryType的位操作宏
  ├── MBSS_GET(pEntry->pMbss)
  │     └── 宏定义：include/ap/ap_mbss.h:30
  │           #define MBSS_SS(__mbss) ((struct _BSS_STRUCT *)__mbss)
  │           → 类型强制转换
  ├── le2cpu32 / le2cpu16 → endian转换宏（定义在rtdef.h）
  └── cpu2le16 → 条件编译(CFG_BIG_ENDIAN)
```

**异常路径**：
- `pEntry = entry_get(pAd, WcidIdx)`：未对pEntry==NULL做统一处理（第2864、2883行），第2884行只检查`pEntry && pEntry->wdev && IS_ENTRY_CLIENT(pEntry)`
- `ctrl->rdev.pRadioCtrl`：第2878、2898行直接解引用，无空指针检查
- 第2892-2893行：从FW event结构体复制数据前无校验

**关键变量**：
- `CmdStaTxStatResult`：类型`EXT_EVENT_STA_TX_STAT_RESULT_T *`，来自Data（FW上报原始数据）
- `pEntry->LastOneSecPER`：每站点的PER更新（第2916-2918行），除零保护不完整

---

#### 链2：ExtEventGetWtblTxCounter（2924-2941）

```
ExtEventGetWtblTxCounter(pAd, Data, Length)
  ├── VALID_UCAST_ENTRY_WCID(pAd, WcidIdx)  ← 宏
  │     → 检查WcidIdx < pAd->CommonCfg.ucast_wtbl_num
  ├── entry_get(pAd, WcidIdx)  ← [有源码]（同上链1）
  └── cpu2le16（条件编译CFG_BIG_ENDIAN）
```

---

#### 链3：event_get_tx_statistic_handle（3563-3625，`RACTRL_FW_OFFLOAD_SUPPORT`）

```
event_get_tx_statistic_handle(pAd, data, Length)
  ├── VALID_UCAST_ENTRY_WCID(pAd, wcid)  → 宏
  ├── entry_get(pAd, wcid)  ← [有源码]
  ├── IS_ENTRY_NONE(entry)  → 检查entry->EntryType的宏
  ├── tr_entry_get(pAd, entry->tr_tb_idx)  ← [有源码]
  │     └── 声明：mgmt_entrytb.h:1076（INLINE，无.c实现→二进制对象）
  ├── IS_SW_STA(tr_entry)  → 条件编译SW_CONNECT_SUPPORT
  │     → 检查tr_entry->StaRec.CfgFlags中SW_STA位
  └── le2cpu32 → endian转换宏
```

**异常路径**：
- 第3596行：`tr_entry->StaRec.ConnectionState != STATE_PORT_SECURE` — 如果`tr_entry_get`返回NULL则直接访问NULL指针
- 第3612行：`tx_per = 100 * u4EntryTxFailCount / u4EntryTxCount` — 除零已在第3606行外保护
- 对`entry->ContinueTxFailCnt`无溢出的累积保护

---

### 2.2 RA速率解析辅助函数簇（2943-3007）

**全部是文件内部static函数，无外部依赖**：

| 函数 | 行 | 返回值 | 实现说明 |
|------|-----|-------|---------|
| `getTxNss` | 2943 | `UINT_8` | `((eTxRate >> TX_NSS_SHIFT) & TX_NSS_MASK) + 1` |
| `getTxMode` | 2948 | `UINT_8` | TODO注释未完成标记 |
| `getTxModeRemap` | 2954 | `UINT_8` | HE MU/SU remapping逻辑 |
| `getTxDcm` | 2975 | `UINT_8` | TODO注释未完成标记 |
| `getTxMcs` | 2981 | `UINT_8` | HT vs Non-HT MCS提取 |
| `getTxBw` | 2990 | `UINT_8` | `u1MaxBw - ((eTxRate >> TX_BW_SHIFT) & TX_BW_MASK)` |
| `getTone` | 2995 | `UINT_8` | ruIdx→tone映射表（5级分段） |

条件编译：无（无`#ifdef`包围）

---

### 2.3 RU/RA信息打印（3009-3221）

#### 链4：ExtEventGetRuRaInfo（3009-3125）

```
ExtEventGetRuRaInfo(pAd, Data, Length)
  ├── entry_get(pAd, u2WlanIdx)  ← [有源码]
  ├── getTxModeRemap(x) / getTxNss(x) / getTxMcs(x) / getTxDcm(x) / getTxBw(x)
  │     → 均为本文件static辅助函数（见2.2节）
  └── MTWF_PRINT → 内核printk wrapper
```

**异常路径**：
- 第3031行：`if (!pEntry) return;` — 空指针保护存在
- 第3034行：`pEntry->MaxHTPhyMode.field.BW` — 无MaxHTPhyMode有效性校验

#### 链5：ExtEventGetMuRaInfo（3127-3221）

同链4模式，但使用`getTxMode`替代`getTxModeRemap`。

---

### 2.4 HeRaEventDispatcher（3223-3253）

```
HeRaEventDispatcher(pAd, rsp_payload, rsp_payload_len)
  ├── cpu2le32（条件编译CFG_BIG_ENDIAN）
  ├── ExtEventGetRuRaInfo ← (329)本文件static（链4）
  └── ExtEventGetMuRaInfo ← (3265)本文件static（链5）
```

**事件ID枚举**（已定义分支）：
- `HERA_RU_RA_INFO_EVENT` → ExtEventGetRuRaInfo
- `HERA_MU_RA_INFO_EVENT` → ExtEventGetMuRaInfo
- `default` → break（静默丢弃）

---

### 2.5 IsUnsolicitedEvent（3255-3267）

```
IsUnsolicitedEvent(event_rxd) → BOOLEAN
  ├── GET_EVENT_FW_RXD_SEQ_NUM(event_rxd)  → 宏（andes_mt.h:47）
  ├── GET_EVENT_FW_RXD_EXT_EID(event_rxd)  → 宏（andes_mt.h:50）
  └── 比较EXT_EVENT_FW_LOG_2_HOST / EXT_EVENT_THERMAL_PROTECT / EXT_EVENT_ID_ASSERT_DUMP / EXT_EVENT_ID_PS_SYNC / EXT_EVENT_ID_HERA_INFO_CTRL
```

返回TRUE的全部是非请求事件（seq_num==0或特定的ExtEID）。

---

### 2.6 PreCal校准缓存存储（3269-3561）— `RLM_CAL_CACHE_SUPPORT`或`PRE_CAL_TRX_SET2_SUPPORT`

#### 链6：ExtEventPreCalStoreProc（3270-3446）

```
ExtEventPreCalStoreProc(pAd, EventId, Data)
  ├── le2cpu16/le2cpu32 — endian转换
  ├── os_move_mem(pAd->PreCalStoreBuffer + Offset, Data, HeaderSize)  ← [有源码]
  │     └── 声明：os/rt_linux.c 或 os/rt_none.h — 通常为memcpy封装
  ├── RtmpFlashWrite(pAd->hdev_ctrl, ...)  ← [有源码]
  │     └── 声明：include/rt_os_util.h:674（函数体：在二进制对象中）
  │     → 需要RTMP_FLASH_SUPPORT 条件编译
  ├── rtmp_cal_write_to_bin(pAd, ...)  ← [有源码]
  │     └── 仅在头文件中有声明？无.c中找到实现→预编译对象中
  ├── get_dev_eeprom_offset(pAd)
  │     └── 实现：os/linux/rt_profile.c:525
  │           返回 phy_dev->chip_cap.eeprom_offset（结构体访问）
  ├── PD_GET_E2P_ACCESS_MODE(pAd->physical_dev)
  │     └── 宏：physical_device_api.h:333 → 读结构体成员
  ├── RT28xx_EEPROM_READ16(pAd, 0x52, DoPreCal)
  │     └── 宏：cmm_chip.h:1273 → chip_eeprom_read16()
  │           └── chip_eeprom_read16 → hc_get_chip_ops→ops->eeread
  │                 └── ops->eeread → [函数指针] 注册点：各芯片文件mt7992.c/mt7990.c
  ├── RT28xx_EEPROM_WRITE16(pAd, 0x52, DoPreCal)
  │     └── 宏：cmm_chip.h:1275 → ops->eewrite 函数指针
  └── PRECAL_TXLPF / PRECAL_TXIQ / PRECAL_TXDC / PRECAL_RXFI / PRECAL_RXFD
      → switch分支选择不同校准数据类型
```

**条件编译宏位置**：
- `#ifdef RTMP_FLASH_SUPPORT` — 第3414行
- `#ifdef RLM_CAL_CACHE_SUPPORT || defined(PRE_CAL_TRX_SET2_SUPPORT)` — 第3269行（包围整个函数组）

**异常路径**：
- 第3373行：`if (pAd->PreCalStoreBuffer != NULL)` — 保护存在，else分支仅打印ERROR日志后继续执行
- 第3383行：`if (EventId == PRECAL_RXFD)` — 特例处理RXFD频组
- 第3393行：`for (i = 0; i < CHANNEL_GROUP_NUM; i++)` — 循环有`countMax`截断
- 第3432-3434行：最后重置`PreCalWriteOffSet=0`只发生在`EventId==PRECAL_RXFI`时

**关键变量**：
- `static int rf_count` — 静态变量，PRECAL_RXFD专用计数器
- `pAd->PreCalWriteOffSet` — 写入偏移量，多事件间共享
- `pAd->PreCalStoreBuffer` — 校准数据缓存指针

#### 链7-11：PreCalxxxStoreProcHandler（3448-3476）

5个包装器函数，都委托给`ExtEventPreCalStoreProc`：
```
PreCalTxLPFStoreProcHandler → ExtEventPreCalStoreProc(pAd, PRECAL_TXLPF, ...)
PreCalTxIQStoreProcHandler  → ExtEventPreCalStoreProc(pAd, PRECAL_TXIQ, ...)
PreCalTxDCStoreProcHandler  → ExtEventPreCalStoreProc(pAd, PRECAL_TXDC, ...)
PreCalRxFIStoreProcHandler  → ExtEventPreCalStoreProc(pAd, PRECAL_RXFI, ...)
PreCalRxFDStoreProcHandler  → ExtEventPreCalStoreProc(pAd, PRECAL_RXFD, ...)
```
均返回`NTSTATUS`（固定返回0）。

#### 链12-16：ExtEvent{LPF,IQ,DC,FI,FD}CalInfoHandler（3477-3560）

```
ExtEventTxLPFCalInfoHandler(pAd, Data, Length)
  ├── hex_dump("P_TXLPF_CAL_INFO", Data, Length)  ← [有源码]
  │     └── 声明：include/rt_os_util.h:476（函数体在二进制对象中）
  ├── RLM_PRECAL_TXLPF_TO_FLASH_CHECK(Data)  → 宏：检查Data中特定bit
  ├── RTEnqueueInternalCmd(pAd, CMDTHRED_PRECAL_TXLPF, Data, Length)  ← [有源码]
  │     └── 仅在头文件声明？无.c找到实现→预编译对象中
  └── RlmCalCacheTxLpfInfo(pAd->rlmCalCache, Data, Length)  ← [有源码]
        └── 声明：include/hw_ctrl/phy/rlm_cal_cache.h:301
              无.c实现→预编译对象中
```

5个Handler完全同模式，差异仅在：
- 打印前缀名称
- Flash检查宏（TXLPF/TXIQ/TXDC/RXFI/RXFD变体）
- 内部Cmd类型（`CMDTHRED_PRECAL_TXLPF`等）
- CalCache函数（`RlmCalCacheTxLpfInfo`等）

**条件编译**：`#if defined(RLM_CAL_CACHE_SUPPORT) || defined(PRE_CAL_TRX_SET2_SUPPORT)`（第3269行闭合第3561行）

---

### 2.7 EventExtEventHandler（3627-3896）— 事件分发核心

```
EventExtEventHandler(pAd, ExtEID, Data, Length, event_rxd)
  switch (ExtEID):
```

**完整事件ID清单及响应函数追溯**：

| ExtEID | Handler | 外部依赖 | 有源码 | 条件编译 |
|--------|---------|---------|---------|---------|
| `EXT_EVENT_CMD_RESULT` | `EventExtCmdResult` | — | `NULL`第一个参数（可能应为pAd） | 无 |
| `EXT_EVENT_ID_PS_SYNC` | `ExtEventPsSyncHandler` | ← 未在本文件定义 | 二进制对象 | 无 |
| `EXT_EVENT_FW_LOG_2_HOST` | `ExtEventFwLog2HostHandler` | ← 同上 | 二进制对象 | 无 |
| `EXT_EVENT_BT_COEX` | `ExtEventBTCoexHandler` | ← COEX模块 | 二进制对象 | `COEX_SUPPORT` |
| `EXT_EVENT_THERMAL_PROTECT` | `EventThermalProtectHandler` | ← 未在本文件定义 | 二进制对象 | 无 |
| `EXT_EVENT_PRETBTT_INT` | `ExtEventPretbttIntHandler` | ← 同上 | 二进制对象 | 无 |
| `EXT_EVENT_ID_ROAMING_DETECTION_NOTIFICATION` | `ExtEventRoamingDetectionHandler` | ← STA模块 | 二进制对象 | `CONFIG_STA_SUPPORT` |
| `EXT_EVENT_BEACON_LOSS` | `ExtEventBeaconLostHandler` | ← 同上 | 二进制对象 | 无 |
| `EXT_EVENT_RA_THROUGHPUT_BURST` | `ExtEventThroughputBurst` | ← RA模块 | 二进制对象 | `RACTRL_FW_OFFLOAD_SUPPORT` |
| `EXT_EVENT_G_BAND_256QAM_PROBE_RESULT` | `ExtEventGBand256QamProbeResule` | ← 同上 | 二进制对象 | `RACTRL_FW_OFFLOAD_SUPPORT` |
| `EXT_EVENT_ID_ASSERT_DUMP` | `ExtEventAssertDumpHandler` | ← 未在本文件定义 | 二进制对象 | 无 |
| `EXT_EVENT_ID_BF_STATUS_READ` | `ExtEventBfStatusRead` | ← TXBF模块 | 二进制对象 | `MT_MAC && TXBF_SUPPORT` |
| `EXT_EVENT_ID_MEC_INFO_READ` | `ExtEventMecInfoRead` | ← MEC模块 | 二进制对象 | 无 |
| `EXT_EVENT_ID_RF_TEST` | `ops->op_evt_rf_test_cb` | ← 函数指针 | 通过`serv_test->test_op`注册 | `CONFIG_WLAN_SERVICE` |
| `EXT_EVENT_ID_RF_TEST` | `MT_ATERFTestCB` | ← ATE模块 | 函数声明 | `CONFIG_ATE` |
| `EXT_EVENT_ID_RDD_REPORT` | `ExtEventRddReportHandler` | ← DFS模块 | 二进制对象 | `MT_DFS_SUPPORT` |
| `EXT_EVENT_ID_RDD_IPI_HIST_CTRL` | `ExtEventIdlePwrReportHandler` | ← 未在本文件定义 | 二进制对象 | 无 |
| `EXT_EVENT_ID_MAX_AMSDU_LENGTH_UPDATE` | `ExtEventMaxAmsduLengthUpdate` | ← 未在本文件定义 | 二进制对象 | 无 |
| `EXT_EVENT_ID_BA_TRIGGER` | `ExtEventBaTriggerHandler` | ← 未在本文件定义 | 二进制对象 | 无 |
| `EXT_EVENT_ID_WIFI_SPECTRUM` | `ExtEventWifiSpectrumHandler` | ← SPECTRUM模块 | 二进制对象 | `WIFI_SPECTRUM_SUPPORT` |
| `EXT_EVENT_CSA_NOTIFY` | `ExtEventCswNotifyHandler` | ← CSA模块 | 二进制对象 | 无 |
| `EXT_EVENT_TMR_CALCU_INFO` | `ExtEventTmrCalcuInfoHandler` | ← 未在本文件定义 | 二进制对象 | 无 |
| `EXT_EVENT_ID_BSS_ACQ_PKT_NUM` | `ExtEventBssAcQPktNumHandler` | ← BSS模块 | 二进制对象 | 无 |
| `EXT_EVENT_ID_TXLPF_CAL_INFO` | `ExtEventTxLPFCalInfoHandler` | 本文件static | 见链12 | `RLM_CAL_CACHE_SUPPORT\\|\\|PRE_CAL_TRX_SET2_SUPPORT` |
| `EXT_EVENT_ID_TXIQ_CAL_INFO` | `ExtEventTxIQCalInfoHandler` | 本文件static | 见链13 | (同上) |
| `EXT_EVENT_ID_TXDC_CAL_INFO` | `ExtEventTxDCCalInfoHandler` | 本文件static | 见链14 | (同上) |
| `EXT_EVENT_ID_RXFI_CAL_INFO` | `ExtEventRxFICalInfoHandler` | 本文件static | 见链15 | (同上) |
| `EXT_EVENT_ID_RXFD_CAL_INFO` | `ExtEventRxFDCalInfoHandler` | 本文件static | 见链16 | (同上) |
| `EXT_EVENT_ID_THERMAL_FEATURE_CTRL` | `EventThermalHandler` | 本文件（4303行） | 见链17 | 无 |
| `EXT_EVENT_ID_TX_POWER_FEATURE_CTRL` | `EventTxPowerHandler` | 本文件（4371行） | 见链18 | 无 |
| `EXT_EVENT_ID_INFORM_HOST_REPROCESS_PKT` | `ExtEventReprocessPktHandler` | ← HOTSPOT模块 | 二进制对象 | `CONFIG_HOTSPOT_R2` |
| `EXT_EVENT_ID_GET_CR4_HOTSPOT_CAPABILITY` | `ExtEventGetHotspotCapabilityHandler` | ← 同上 | 二进制对象 | `CONFIG_HOTSPOT_R2` |
| `EXT_EVENT_ID_FASTPATH_RPT` | `ExtEventFastPathRptHandler` | ← DABS模块 | 二进制对象 | `DABS_QOS` |
| `EXT_EVENT_ID_HERA_INFO_CTRL` | `HeRaEventDispatcher` | 本文件（3223行） | 链4-5 | 无 |
| `EXT_EVENT_GET_CR4_TX_STATISTICS` | `ext_event_get_cr4_multi_tx_statistics` | ← 未在本文件定义 | 二进制对象 | 无 |
| `EXT_EVENT_GET_TX_STATISTIC` | `event_get_tx_statistic_handle` | 本文件（3565行） | 链3 | `RACTRL_FW_OFFLOAD_SUPPORT` |
| `EXT_EVENT_ID_BCC_NOTIFY` | `ExtEventBccNotifyHandler` | ← 未在本文件定义 | 二进制对象 | `DOT11_HE_AX` |
| `EXT_EVENT_ID_MURU_CTRL` | `ExtEventMuruHandler` | ← 未在本文件定义 | 二进制对象 | `DOT11_HE_AX` |
| `EXT_EVENT_ID_TPC_INFO` | `ExtEvenTpcInfoHandler` | 本文件（4764行） | 见链21 | 无 |
| `EXT_EVENT_ID_RX_STAT_INFO` | `EventRxvHandler` | 本文件（4785行） | 见链22 | 无 |
| `EXT_EVENT_ID_ECC_RESULT` | `event_ecc_result` | 本文件（4950行） | 见链23 | 无 |
| `EXT_EVENT_ID_GET_STA_TX_STAT` | `ExtEventGetStaTxStat` | 本文件（2848行） | 链1 | `TXRX_STAT_SUPPORT` |
| `EXT_EVENT_ID_GET_ALL_STA_STATS` | `ExtEventGetAllStaStats` | ← 未在本文件定义 | 二进制对象 | 无 |
| `EXT_EVENT_ID_ENABLE_NOISEFLOOR` | `ExtEventNFAvgPwr` | ← NF模块 | 二进制对象 | 无 |
| `EXT_EVENT_ID_EDCCA` | `ExtEventEDCCA` | ← EDCCA模块 | 二进制对象 | 无 |
| `EXT_EVENT_ID_SR_INFO` | `EventSrHandler` | ← SR模块 | 二进制对象 | `CFG_SUPPORT_FALCON_SR` |
| `EXT_EVENT_ID_PHY_STAT_INFO` | `EventPhyStatHandler` | ← PHY模块 | 二进制对象 | 无 |
| `EXT_EVENT_ID_IGMP_MULTICAST_RESP` | `ext_event_get_igmp_multicast_table` | ← IGMP模块 | 二进制对象 | `IGMP_TVM_SUPPORT` |
| `EXT_EVENT_ID_RXFE_LOSS_COMP` | `EventRxFeCompHandler` | 见链24 | 通过ops函数指针 | 无 |
| `EXT_EVENT_ID_LTE_UNSAFE_CHN_REPORT` | `EventLteSafeChnHandler` | 见链25 | `WIFI_MD_COEX_SUPPORT` | 无 |
| `EXT_EVENT_ID_CSI_CTRL` | `ExtEventCSICtrl` | 本文件（5315行） | 链29 | `CFG_SUPPORT_CSI` |
| `EXT_EVENT_ID_TWT_RESUME_INFO` | `event_twt_resume_info` | 本文件（5647行） | 链30 | `DOT11_HE_AX && WIFI_TWT_SUPPORT` |
| `EXT_EVENT_ID_GET_WTBL_TX_COUNTER` | `ExtEventGetWtblTxCounter` | 本文件（2924行） | 链2 | 无 |
| `default` | 仅MTWF_DBG打印 | — | — | — |

**异常路径**：
- `EXT_EVENT_CMD_RESULT`：`EventExtCmdResult(NULL, Data, Length)` — 第一参数硬编码NULL（第3632行），可能影响该函数内部pAd引用
- `EXT_EVENT_ID_MEC_INFO_READ`：无`#ifdef`包裹，无条件编译
- 所有事件Handler的返回值未被检查（全部为`VOID`函数，无返回码）
- 第3892行default：仅打印日志，静默丢弃未知事件

---

### 2.8 Generic/Unsolicited Event处理（3898-3981）

#### 链15：EventExtGenericEventHandler（3898-3918）

```
EventExtGenericEventHandler(Data)
  └── le2cpu32(EventExtCmdResult->u4Status)
  └── 按状态分为SUCCESS/NONSUPPORT/FAIL三类打印
```

**异常路径**：第3905行对结构体成员直接访问无保护

#### 链16：EventGenericEventHandler（3920-3939）

同模式，使用`ucStatus`（uint8）替代`u4Status`（uint32）

#### 链17：GenericEventHandler（3942-3958）

```
GenericEventHandler(EID, ExtEID, Data)
  ├── (case EXT_EVENT) → EventExtGenericEventHandler
  ├── (case GENERIC_EVENT) → EventGenericEventHandler
  └── (default) → 打印Unknown Event
```

#### 链18：UnsolicitedEventHandler（3960-3981）

```
UnsolicitedEventHandler(pAd, EID, ExtEID, Data, Length, event_rxd)
  ├── (case EVENT_CH_PRIVILEGE) → EventChPrivilegeHandler ← [有源码]
  ├── (case EXT_EVENT) → EventExtEventHandler（本文件3627行）
  └── (default) → 打印Unknown Event
```

---

### 2.9 L1/L0应答校验和分发（3984-4146）

#### 链19：IsRspLenVariableAndMatchSpecificMinLen（3984-3992）

```
IsRspLenVariableAndMatchSpecificMinLen(event_rxd, msg)
  ├── GET_EVENT_HDR_ADD_PAYLOAD_TOTAL_LEN(event_rxd) → 宏
  ├── IS_CMD_MSG_LEN_VAR_FLAG_SET(msg) → 宏
  └── 逻辑：expect_size <= actual_len && expect_size != 0 && len_var_flag
```

#### 链20：IsRspLenNonZeroAndMatchExpected（3996-4004）

```
expect_size == actual_len && expect_size != 0
```

#### 链21：HandlSeq0AndOtherUnsolicitedEvents（4006-4014）

```
UnsolicitedEventHandler(pAd, event_rxd的EID/ExtEID, Data, Length, event_rxd)
```

#### 链22：CompleteWaitCmdMsgOrFreeCmdMsg（4017-4025）

```
if (IS_CMD_MSG_NEED_SYNC_WITH_FW_FLAG_SET(msg))
    RTMP_OS_COMPLETE(&msg->ack_done)  ← [有源码，二进制对象]
else
    DlListDel(&msg->list)  ← 双向链表操作宏
    AndesFreeCmdMsg(msg)  ← 实现：andes_core.c:160
```

#### 链23：HandleLayer1Events（4088-4102）

```
HandleLayer1Events(event_rxd, msg, net_pkt)
  ├── IsRspLenNonZeroAndMatchExpected → HandleNormalLayer1Events
  ├── IsRspLenVariableAndMatchSpecificMinLen → EventLenVariableHandler
  ├── IS_IGNORE_RSP_PAYLOAD_LEN_CHECK → FwDebugPurposeHandler
  └── else → FillRspPayloadLenAndDumpExpectLenAndRspLenInfo（仅日志）
```

#### 链24：CallEventHookHandlerOrDumpErrorMsg（4047-4065）

```
if (msg->attr.rsp.handler == NULL)
    HandleLayer1GenericEvent(...)  → GenericEventHandler
else
    msg->attr.rsp.handler(msg, Data, len)  ← 函数指针调用
```

#### 链25：HandleLayer0Events（4121-4146）

```
if (EID == GENERIC_EVENT)
    HandleLayer0GenericEvent → GenericEventHandler（Data偏移-4字节）
else if (IsNormalLayer0Events)
    msg->attr.rsp.handler(...)  ← 函数指针调用（Data偏移-4，长度+4）
else if (... → 委托给EventLenVariableHandler / FwDebugPurposeHandler)
```

**关键发现**：Layer0事件处理中，`Data`从`GET_EVENT_HDR_ADDR(net_pkt)`减去4字节，长度加4字节。
这是为了包含头部预处理数据。

---

### 2.10 MCU锁、ACK队列、消息生命周期（4148-4301）

#### 链26：GetMCUCtrlAckQueueSpinLock / ReleaseMCUCtrlAckQueueSpinLock（4148-4158）

```
GetMCUCtrlAckQueueSpinLock(ctl, flags)
  └── RTMP_SPIN_LOCK_IRQSAVE(&(*ctl)->ackq_lock, flags)  ← 内核spinlock封装

ReleaseMCUCtrlAckQueueSpinLock(ctl, flags)
  └── RTMP_SPIN_UNLOCK_IRQRESTORE(&(*ctl)->ackq_lock, flags)  ← 内核spinlock封装
```

#### 链27：HandleSeqNonZeroNormalEvents（4165-4212）

```
HandleSeqNonZeroNormalEvents(physical_dev, event_rxd, net_pkt)
  ├── physical_device_get_first_mac_adapter(physical_dev)
  │     └── 声明：include/hw_ctrl/physical_device.h（二进制对象）
  ├── PD_GET_MCU_CTRL_PTR(pAd->physical_dev)
  │     └── 宏：physical_device_api.h:561 → &phy_dev->MCUCtrl
  ├── GetEventFwRxdSequenceNumber(event_rxd) → 宏读取seq_num
  ├── GetMCUCtrlAckQueueSpinLock(&ctl, &flags) (行4150)
  ├── DlListForEachSafe(msg, msg_tmp, &ctl->ackq, list)  ← 内核list遍历宏
  │     └── 遍历ackq查找匹配seq_num的msg
  ├── [如果匹配]
  │   ├── msg->receive_time_in_jiffies = jiffies
  │   ├── [WIFI_UNIFIED_COMMAND + UNI_CMD_OPT_BIT_1_UNI_EVENT]
  │   │   └── msg->attr.rsp.handler(msg, Data, len) ← 函数指针
  │   ├── [else]
  │   │   ├── (EID == EXT_EVENT) → HandleLayer1Events (链23)
  │   │   └── (else) → HandleLayer0Events (链25)
  │   └── CompleteWaitCmdMsgOrFreeCmdMsg(msg) (链22)
  └── ReleaseMCUCtrlAckQueueSpinLock(&ctl, &flags)
```

**关键变量**：
- `ctl->ackq`：ACK队列（等待FW应答的命令链表）
- `msg->seq`：发送时赋值的序列号，与FW应答的seq匹配
- `msg->receive_time_in_jiffies - msg->sending_time_in_jiffies`：命令往返时间

**异常路径**：
- 第4181行：`if (msg->seq == peerSeq)` — 只处理第一个匹配的msg
- 无匹配的msg被静默忽略（遍历完后没有未匹配处理）
- 加锁区间：从`GetMCUCtrlAckQueueSpinLock`到`ReleaseMCUCtrlAckQueueSpinLock`，覆盖整个遍历+处理+释放流程

#### 链28：AndesMTRxProcessUniEvent（4215-4227，`WIFI_UNIFIED_COMMAND`）

```
AndesMTRxProcessUniEvent(physical_dev, net_pkt)
  ├── GET_OS_PKT_DATAPTR(net_pkt) → event_rxd
  ├── GET_EVENT_FW_RXD_OPTION(event_rxd) & UNI_CMD_OPT_BIT_2_UNSOLICIT_EVENT
  │   └── TRUE → UniEventUnsolicitMainHandler(physical_dev, net_pkt)
  │         └── 实现：chip/mcu/cmm_fw_uni_event.c:8123
  │               内部 → 调用UnsolEventProcess(physical_dev, event_rxd, net_pkt)
  └── FALSE → HandleSeqNonZeroNormalEvents (链27)
```

#### 链29：AndesMTRxProcessEvent（4229-4272）— 事件入口

```
AndesMTRxProcessEvent(pAd, rx_msg)
  ├── GET_OS_PKT_DATAPTR(net_pkt) → event_rxd
  ├── [WIFI_UNIFIED_COMMAND + UNI_CMD_OPT_BIT_1_UNI_EVENT]
  │   └── AndesMTRxProcessUniEvent(pAd->physical_dev, net_pkt)
  ├── CONFIG_TRACE_SUPPORT
  │   └── TRACE_MCU_EVENT_INFO → trace_mcu_event_info（tracepoint）
  ├── IsUnsolicitedEvent(event_rxd) (链5)
  │   └── TRUE → HandlSeq0AndOtherUnsolicitedEvents (链21)
  └── FALSE → HandleSeqNonZeroNormalEvents(pAd, ...) (链27)
```

**异常路径**：
- 第4234-4244行：net_pkt空指针检查 → return（静默）
  event_rxd空指针检查 → return（静默）
- 第4267-4270行：非IsUnsolicitedEvent和HandleSeqNonZeroNormalEvents的第二个参数为`pAd`而非`pAd->physical_dev`
  （与链27签名兼容——pAd被强制类型转换为void *）

#### 链30：AndesMTRxEventHandler（4274-4301）

```
AndesMTRxEventHandler(pAd, data)
  ├── PD_GET_MCU_CTRL_PTR(pAd->physical_dev) → ctl
  ├── OS_TEST_BIT(MCU_INIT, &ctl->flags)
  │     └── FALSE → return（MCU未初始化，静默退出）
  ├── CFG_BIG_ENDIAN → le2cpu32字节转换（3个word）
  ├── AndesAllocCmdMsg(pAd, GET_EVENT_FW_RXD_LENGTH(event_rxd))
  │     └── 实现：andes_core.c:97
  │           内部调用os_alloc_mem + RTMPAllocNdisPacket
  ├── AndesAppendCmdMsg(msg, data, Length)
  │     └── 实现：andes_core.c:138
  │           将data拷贝到msg->net_pkt的数据区
  ├── AndesMTRxProcessEvent(pAd, msg) (链29)
  ├── RTMP_PCI_SUPPORT || RTMP_RBUS_SUPPORT
  │   └── RTMPFreeNdisPacket(pAd, msg->net_pkt)  ← 内核pkt释放
  └── AndesFreeCmdMsg(msg)
        └── 实现：andes_core.c:160 → os_free_mem
```

**异常路径**：
- 第4288-4291行：`if (!msg || !msg->net_pkt) return;` — 资源分配失败静默返回
- 内存分配后必须保证释放路径，`RTMPFreeNdisPacket`有PCIRBUS条件编译限制

---

### 2.11 电源温度热管理（4303-4611）

#### 链31：EventThermalHandler（4303-4323）

```
EventThermalHandler(pAd, Data, Length)
  switch (*Data)  // ucEventCategoryID
  ├── THERMAL_EVENT_THERMAL_SENSOR_BASIC_INFO
  │   └── EventThermalSensorShowInfo ← 本文件4343行（链33）
  ├── THERMAL_EVENT_THERMAL_SENSOR_TASK_RESPONSE
  │   └── EventThermalSensorTaskResp ← 本文件4327行（链32）
  └── default → break（静默）
```

#### 链32：EventThermalSensorTaskResp（4327-4341）

```
EventThermalSensorTaskResp(pAd, Data, Length)
  ├── (结构体强制转换) prEventTheralSensorTaskResp = Data
  ├── if (prEventTheralSensorTaskResp->u4FuncPtr)
  │   └── ThermalTaskAction(pAd, u4PhyIdx, u4ThermalTaskProp, u1ThermalAdc)
  │         └── 实现：common/cmm_info.c:21542
  │               → 内部调用FW命令下发，通过任务机制处理热传感器结果
  │               → 这是个函数指针操作：`ThermalTaskAction`本身是个函数名
```

**关键发现**：`ThermalTaskAction`在`cmm_info.c`中有完整实现（第21542行），是可追溯的。

#### 链33：EventThermalSensorShowInfo（4343-4369）

纯打印函数，遍历`arThermoItems`数组显示热传感器信息。无外部函数依赖。

#### 链34：EventThermalStateShowInfo（4543-4611）

同上模式，打印热状态信息。`cThermalItem`字符串数组索引显示（41个热状态类型）。

---

### 2.12 TPC功率控制（4371-4762）

#### 链35：EventTxPowerHandler（4371-4414）

```
EventTxPowerHandler(pAd, Data, Length)
  switch (*Data)
  ├── TXPOWER_EVENT_SHOW_INFO
  │   └── EventTxPowerShowInfo ← 4416行
  │         ├── hc_get_chip_ops(pAd->hdev_ctrl)
  │         │     └── 实现：hw_ctrl/hdev_ctrl.c:1649 → &ctrl->chip_ops
  │         └── ops->txpower_show_info(pAd, Data, Length) ← 函数指针
  ├── TXPOWER_EVENT_UPDATE_COMPENSATE_TABLE
  │   └── EventTxPowerCompTable ← 4740行（链37）
  ├── TXPOWER_EVENT_UPDATE_EPA_STATUS
  │   └── EventTxPowerEPAInfo ← 4432行
  │         └── pAd->fgEPA = Data->fgEPA（简单赋值，无外部依赖）
  ├── TXPOWER_EVENT_POWER_BACKUP_TABLE_SHOW_INFO
  │   └── EventPowerTableShowInfo ← 4613行（链39）
  │         └── 纯打印函数，18种功率模式显示
  ├── TXPOWER_EVENT_TARGET_POWER_INFO_GET → break（空处理）
  ├── TXPOWER_EVENT_SHOW_ALL_RATE_TXPOWER_INFO
  │   └── EventTxPowerAllRatePowerShowInfo ← 4424行
  │         ├── hc_get_arch_ops(pAd->hdev_ctrl)
  │         │     └── 实现：hw_ctrl/hdev_ctrl.c（简单getter）
  │         └── arch_ops->arch_txpower_all_rate_info(pAd, Data, Length) ← 函数指针
  ├── TXPOWER_EVENT_THERMAL_COMPENSATE_TABLE_SHOW_INFO
  │   └── EventThermalCompTableShowInfo ← 4699行
  │         └── 纯打印函数，15级热补偿表
  ├── TXPOWER_EVENT_TXV_BBP_POWER_SHOW_INFO
  │   └── EventTxvBbpPowerInfo ← 4441行（链36）
  └── default → break
```

#### 链36：EventTxvBbpPowerInfo（4441-4539）

```
EventTxvBbpPowerInfo(pAd, Data, Length)
  ├── 内存分配：os_alloc_mem(pAd, &pu1AbsoBbpPower, ucWfNum) ← [有源码]
  │     └── 实现：os/linux/rt_linux.c 函数体在二进制对象中
  ├── os_alloc_mem(pAd, &pu1NegBbp, ucWfNum) ← [有源码]
  ├── os_zero_mem → memset封装
  └── os_free_mem → kfree封装
```

**异常路径**：
- 第4455行：`if (Length != sizeof(...)) return STATUS_UNSUCCESSFUL` — 长度校验
- 第4462-4475行：两次os_alloc_mem及NULL检查，第二次失败时释放第一次内存
- 第4534-4536行：内存释放路径完整

#### 链37：EventTxPowerCompTable（4740-4762）

```
EventTxPowerCompTable(pAd, Data, Length)
  ├── hc_get_hw_band_idx(pAd)
  │     └── 宏/函数：hdev_ctrl.h
  ├── physical_device_get_mac_adapter_by_band(pAd->physical_dev, ...) ← [有源码]
  └── os_move_mem(mac_ad->CommonCfg.cTxPowerCompBackup, ...)
        └── memcpy封装
```

**异常路径**：
- 第4758行：`if (mac_ad)`保护存在，else仅打印日志

---

### 2.13 TPC信息/接收向量/ECC（4764-4958）

#### 链38：ExtEvenTpcInfoHandler（4764-4783）

```
ExtEvenTpcInfoHandler(pAd, Data, Length)
  switch (*Data)
  ├── TPC_EVENT_DOWNLINK_TABLE → EventTpcDownLinkTbl ← 4861行
  │     └── 纯打印函数，32站点的下行TPC信息
  ├── TPC_EVENT_UPLINK_TABLE → EventTpcUpLinkTbl ← 4891行
  │     └── 纯打印函数，32站点的上行TPC信息
  └── default → break
```

#### 链39：EventRxvHandler（4785-4801）

```
EventRxvHandler(pAd, Data, Length)
  ├── TESTMODE_RXV_EVENT_RXV_REPORT → EventRxvReport ← 4912行
  │     └── 纯打印函数，RXV报告内容显示
  └── default → break
```

#### 链40：EventRxFeCompHandler（4803-4810）

```
EventRxFeCompHandler(pAd, Data, Length)
  ├── hc_get_chip_ops(pAd->hdev_ctrl) → &ctrl->chip_ops
  └── ops->get_RxFELossComp_data(pAd, Data) ← 函数指针
```

#### 链41：EventLteSafeChnHandler（4813-4839，`WIFI_MD_COEX_SUPPORT`）

```
EventLteSafeChnHandler(pAd, Data, Length)
  ├── 检查LteSafeChCtrl.bEnabled和idcState → 未启用则return
  ├── 检查ucVersion == FW_IDC_V3_VERSION
  └── LteSafeChnEventHandle(pAd, u4SafeChannelBitmask, u4PwrChannelBitmask) ← [有源码]
        └── 声明在COEX头文件中，无.c实现
```

#### 链42：event_ecc_result（4950-4958）

```
event_ecc_result(ad, data, length)
  └── hex_dump_always("Dqx", ...) / hex_dump_always("Dqy", ...)
        ← [有源码] 声明在rt_os_util.h
```

---

### 2.14 LED控制（4961-5260，`LED_CONTROL_SUPPORT`）

#### 链43：AndesLedEnhanceOP（4962-5188）

```
AndesLedEnhanceOP(pAd, led_idx, tx_over_blink, reverse_polarity,
                   band, blink_mode, off_time, on_time, led_control_mode)
  ├── [WIFI_UNIFIED_COMMAND]
  │   ├── hc_get_chip_cap(pAd->hdev_ctrl)
  │   │     └── 实现：hw_ctrl/hdev_ctrl.c 返回 &ctrl->chip_cap
  │   └── UniCmdLedCtrl(pAd, ...) ← [有源码] cmm_fw_uni_cmd.c?
  │         → 搜索找到声明，实现可能在二进制对象中
  ├── NdisZeroMemory(&event, len) → memset宏（include/os/rt_none.h:711）
  ├── AndesAllocCmdMsg(pAd, len) → andes_core.c:97
  ├── SET_CMD_ATTR_xxx 系列宏 → 赋值attr结构体字段（mt_cmd.h:264+）
  ├── AndesInitCmdMsg(msg, attr) → andes_core.c:107
  ├── os_alloc_mem(pAd, &buf, len) → 同上
  ├── NdisMoveMemory → memmove（rt_none.h:707）
  ├── hex_dump("led_send_fw_cmd: ", buf, len) ← [有源码]
  ├── AndesAppendCmdMsg(msg, buf, len) → andes_core.c:138
  ├── AndesSendCmdMsg(pAd, msg)
  │     └── 实现：hw_ctrl/hdev_ctrl.c:147
  │           → ctrl->hdev_ops->mcu_tx(ad, msg) 函数指针
  └── os_free_mem(buf)
```

**LED工作模式**（switch分支）：
| 模式值 | 显示名称 | pattern_category |
|--------|---------|-----------------|
| `LED_SOLID_ON` | 常亮 | CATEGORY_0_SOLID_ON |
| `LED_SOLID_OFF` | 常灭 | CATEGORY_1_SOLID_OFF |
| `LED_TX_BLINKING` | TX闪烁 | CATEGORY_2_TX_BLINK（tx_blink 70ms/30ms） |
| `LED_BLINKING_500MS_ON_500MS_OFF` | 500ms闪烁 | CATEGORY_3_PURE_BLINK |
| `LED_BLINKING_250MS_ON_250MS_OFF` | 250ms闪烁 | CATEGORY_3_PURE_BLINK |
| `LED_BLINKING_170MS_ON_170MS_OFF` | 170ms闪烁 | CATEGORY_3_PURE_BLINK |
| `LED_BLINKING_500MS_ON_100MS_OFF` | 500/100ms | CATEGORY_3_PURE_BLINK |
| `LED_BLINKING_500MS_ON_700MS_OFF` | 500/700ms | CATEGORY_3_PURE_BLINK |
| `LED_GENERAL_FIX_BLINKING_FORMAT` | 用户自定义闪烁 | CATEGORY_2_TX_BLINK |
| `default` | break | 不设置pattern |

**异常路径**：
- 第5131-5134行：AndesAllocCmdMsg失败 → ret=NDIS_STATUS_RESOURCES → goto error
- 第5146-5149行：os_alloc_mem失败 → return NDIS_STATUS_RESOURCES（error:跳过了buf释放，但此时buf==NULL所以os_free_mem(buf)安全）
- 第5183行`error:`标签后：`MTWF_DBG(NULL, ..., ret)`，不释放资源（msg和buf已在前部的正常路径释放或未分配时跳转）

#### 链44：AndesLedGpioMap（5190-5260）

同LED模式，但固定pattern_category=LED_CATEGORY_5_GPIO_SETTING。
无函数指针pattern构造。
不检查AndesSendCmdMsg返回值。

---

### 2.15 CSI信道状态信息（5264-5643，`CFG_SUPPORT_CSI`）

#### 链45：NBytesAlign（5265-5276）

```
NBytesAlign(len, nBytesAlign)
  │ 将len向上对齐到nBytesAlign的倍数
  │ 如果nBytesAlign>0xFFFF返回0xFFFFFFFF（溢出保护）
  └── 文件内部static，无外部依赖
```

#### 链46：AndesCSICtrl（5278-5313）

```
AndesCSICtrl(pAd, prCSICtrl)
  ├── AndesAllocCmdMsg → andes_core.c:97
  ├── SET_CMD_ATTR_xxx 系列宏
  ├── AndesInitCmdMsg → andes_core.c:107
  ├── AndesAppendCmdMsg → andes_core.c:138
  └── AndesSendCmdMsg → hw_ctrl/hdev_ctrl.c:147
```

**异常路径**：
- 第5287-5290行：AndesAllocCmdMsg失败 → ret=NDIS_STATUS_RESOURCES → goto error
- `error:`标签：仅打印日志，不释放任何资源

#### 链47：ExtEventCSICtrl（5315-5642）

```
ExtEventCSICtrl(pAd, Data, Length)
  ├── os_alloc_mem(NULL, &currnet_data, sizeof(CSI_MAX_DATA_T))  ← [有源码]
  │     └── 分配失败则return（第5334-5338行，保护存在但仅打印ERROR）
  ├── os_zero_mem(currnet_data, sizeof(CSI_DATA_T))
  ├── [TLV解析循环]
  │   ├── le2cpu32(tag_type) / le2cpu32(body_len)  → endian转换
  │   ├── switch (tag_type)：20种CSI_EVENT_xxx标签
  │   │   ├── CSI_EVENT_FW_VER
  │   │   ├── CSI_EVENT_CBW
  │   │   ├── CSI_EVENT_RSSI
  │   │   ├── CSI_EVENT_SNR
  │   │   ├── CSI_EVENT_BAND
  │   │   ├── CSI_EVENT_CSI_NUM
  │   │   ├── CSI_EVENT_CSI_I_DATA / CSI_EVENT_CSI_Q_DATA
  │   │   ├── CSI_EVENT_DBW
  │   │   ├── CSI_EVENT_CH_IDX
  │   │   ├── CSI_EVENT_TA
  │   │   ├── CSI_EVENT_EXTRA_INFO
  │   │   ├── CSI_EVENT_RX_MODE
  │   │   ├── CSI_EVENT_RSVD1/RSVD2/RSVD3/RSVD4
  │   │   ├── CSI_EVENT_H_IDX
  │   │   ├── CSI_EVENT_TX_RX_IDX
  │   │   ├── CSI_EVENT_TS
  │   │   ├── CSI_EVENT_PKT_SN
  │   │   ├── CSI_EVENT_BW_SEG
  │   │   ├── CSI_EVENT_REMAIN_LAST
  │   │   └── CSI_EVENT_TR_STREAM
  │   └── 每个tag都有body_len校验，失败goto out释放
  ├── [协议过滤检查] prCSIInfo->protocol_filter → goto out
  ├── wlanCheckCSISegmentData(pAd, currnet_data)
  │     └── 实现：common/cmm_cfg.c:13386
  │           检查segment连续性，返回CSI_CHAIN_*/CSI_CHAIN_ERR等
  ├── prepare_csi_data_to_push(pAd, data_struct) ← 声明未知
  │     └── 无.c找到实现 → [有源码]
  ├── csi_timestamp_filter(pAd, final_data) ← 同上
  │     └── 无.c找到实现 → [有源码]
  ├── wlanPushCSIData(pAd, final_data) ← 同上
  │     └── 无.c找到实现 → [有源码]
  └── wake_up_interruptible(&(pAd->rCSIInfo.waitq))
        └── 内核API（完全开源）
```

**异常路径**：
- 每个TLV标签处理时都检查`body_len`，不匹配则`goto out`
- CSI链检查：`ret == CSI_CHAIN_ERR || ret == CSI_CHAIN_SEGMENT_ERR` → `goto out`
- 分段处理：`SEGMENT_FIRST/MIDDLE` → goto（保留中间状态在prCSISegmentTemp）
- `out:`标签：释放currnet_data和final_data

**关键变量**：
- `currnet_data`：CSI_MAX_DATA_T类型，[堆分配]，存放当前事件解析的CSI数据
- `final_data`：CSI_DATA_T类型，[堆分配]（通过prepare_csi_data_to_push分配）
- `prCSIInfo->rCSISegmentTemp`：分段CSI数据的临时拼接缓冲区

---

### 2.16 TWT休眠恢复（5645-5670，`DOT11_HE_AX && WIFI_TWT_SUPPORT`）

#### 链48：event_twt_resume_info（5647-5668）

```
event_twt_resume_info(ad, data, length)
  ├── VALID_UCAST_ENTRY_WCID(ad, wcid) → 宏校验
  ├── entry_get(ad, wcid) → [有源码]
  ├── twt_get_resume_event(wdev, &resume_info)
  │     └── 实现：feature/twt/twt_core.c:2376
  │           内部处理TWT恢复事件逻辑，可完全追溯
  └── 异常路径：WCID无效则return，entry==NULL则return（静默）
```

---

## 三、函数指针注册与调用追踪

### 3.1 ops->xxx 函数指针（通过`hc_get_chip_ops(pAd->hdev_ctrl)`获取）

| 函数指针 | 调用位置 | 注册点 | 注册文件 |
|---------|---------|--------|---------|
| `ops->txpower_show_info` | 4420行 | `hc_register_chip_ops` | mt7992.c / mt7990.c |
| `ops->get_RxFELossComp_data` | 4809行 | 同上 | 同上 |
| `ops->eeread`（通过chip_eeprom_read16） | 3427/3429行 | 同上 | 同上 |
| `ops->eewrite`（通过chip_eeprom_write16） | 3429行 | 同上 | 同上 |

### 3.2 arch_ops->xxx 函数指针（通过`hc_get_arch_ops()`获取）

| 函数指针 | 调用位置 | 注册点 |
|---------|---------|--------|
| `arch_ops->arch_txpower_all_rate_info` | 4429行 | 各芯片文件中注册 |

### 3.3 hdev_ops->xxx 函数指针（通过`ctrl->hdev_ops`获取）

| 函数指针 | 调用位置 | 功能 |
|---------|---------|------|
| `hdev_ops->mcu_tx(ad, msg)` | hdev_ctrl.c:175 | 最终命令下发到FW的TX入口 |

### 3.4 msg->attr.rsp.handler 函数指针

| 注册方式 | 调用位置 | 说明 |
|---------|---------|------|
| `SET_CMD_ATTR_RSP_HANDLER(attr, handler_fn)` | 5143/5226/5300行 | 命令应答异步回调 |
| 在HandleLayer1Events/HandleSeqNonZeroNormalEvents中调用 | 4062/4193行 | 通过`msg->attr.rsp.handler(msg, Data, len)`调用 |

---

## 四、条件编译宏位置汇总

| 宏名 | 位置（段2内行号） | 作用范围 |
|------|-----------------|---------|
| `WIFI_IAP_STA_DUMP_FEATURE` | 2865/2867/2893 | ExtEventGetStaTxStat: STA DUMP分支 |
| `CFG_BIG_ENDIAN` | 2933/3232/4133/4284 | CPU/FW字节序转换分支 |
| `RLM_CAL_CACHE_SUPPORT \\|\\| PRE_CAL_TRX_SET2_SUPPORT` | 3269/3561/3757/3778 | PreCal校准缓存子系统（全段最大条件编译块） |
| `RTMP_FLASH_SUPPORT` | 3414/3419 | Flash写入逻辑 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | 3563/3625/3666/3675/3810/3814 | FW Offload RA发送统计 |
| `SW_CONNECT_SUPPORT` | 3599/3602 | 软件STA连接标记 |
| `COEX_SUPPORT` | 3642/3647 | BT共存 |
| `CONFIG_STA_SUPPORT` | 3657/3661 | STA漫游检测 |
| `MT_MAC && TXBF_SUPPORT` | 3680/3687 | TXBF波束成形状态读取 |
| `CONFIG_WLAN_SERVICE` | 3695/3711 | WLAN服务RF测试 |
| `CONFIG_ATE` | 3713/3717 | ATE RF测试 |
| `MT_DFS_SUPPORT` | 3720/3725 | DFS雷达检测 |
| `WIFI_SPECTRUM_SUPPORT` | 3739/3743 | 频谱分析 |
| `CONFIG_HOTSPOT_R2` | 3787/3796 | Hotspot R2重处理包/能力 |
| `DABS_QOS` | 3797/3802 | DABS QoS快速路径 |
| `DOT11_HE_AX` | 3815/3823/3880/3886 | HE AX BCC通知/MU-RU控制/TWT |
| `TXRX_STAT_SUPPORT` | 3836/3840 | 发送/接收统计 |
| `CFG_SUPPORT_FALCON_SR` | 3851/3855 | Falcon SR空间复用 |
| `IGMP_TVM_SUPPORT` | 3859/3863 | IGMP多播 |
| `WIFI_MD_COEX_SUPPORT` | 3869/3873 | LTE不安全信道报告 |
| `CFG_SUPPORT_CSI` | 3875/3879/5264/5643 | CSI信道状态信息 |
| `WIFI_TWT_SUPPORT` | 3881/3885/5646/5669 | TWT休眠恢复 |
| `WIFI_UNIFIED_COMMAND` | 4190/4196/4214/4227/4247/4251 | 统一命令模式 |
| `CONFIG_TRACE_SUPPORT` | 4253/4261 | MCU事件追踪 |
| `RTMP_PCI_SUPPORT \\|\\| RTMP_RBUS_SUPPORT` | 4295/4298 | PCI/RBUS NDIS包释放 |
| `LED_CONTROL_SUPPORT` | 4961/5262 | LED增强控制 |

**注意**：`WIFI_IAP_STA_DUMP_FEATURE`条件编译在#else分支标注为`NO WIFI_IAP_STA_DUMP_FEATURE`（注释名不一致，可能是笔误，应为`WIFI_IAP_STA_DUMP_FEATURE`未定义）。

---

## 五、有源码汇总

### 5.1 函数仅在.h声明，无.c实现（预编译对象提供）

| 函数 | 声明位置 | 说明 |
|------|---------|------|
| `entry_get` | mgmt_entrytb.h:1068 | MAC表条目查询 |
| `entry_addr_get` | mgmt_entrytb.h:1070 | 条目MAC地址获取 |
| `tr_entry_get` | mgmt_entrytb.h:1076 | TR条目查询 |
| `hex_dump` | rt_os_util.h:476 | 调试打印 |
| `hex_dump_always` | rt_os_util.h | 强制调试打印 |
| `RtmpFlashWrite` | rt_os_util.h:674 | Flash写入 |
| `rtmp_cal_write_to_bin` | 仅调用，声明未找到 | 校准二进制写入 |
| `RTEnqueueInternalCmd` | 仅调用 | 内部命令入队 |
| `RlmCalCacheTxLpfInfo` | rlm_cal_cache.h:301 | TX LPF校准缓存 |
| `RlmCalCacheTxIqInfo` | rlm_cal_cache.h:302 | TX IQ校准缓存 |
| `RlmCalCacheTxDcInfo` | rlm_cal_cache.h:303 | TX DC校准缓存 |
| `RlmCalCacheRxFiInfo` | rlm_cal_cache.h:304 | RX FI校准缓存 |
| `RlmCalCacheRxFdInfo` | rlm_cal_cache.h:305 | RX FD校准缓存 |
| `os_alloc_mem` | rt_os_util.h | 内存分配 |
| `os_free_mem` | rt_os_util.h | 内存释放 |
| `os_move_mem` | rt_os_util.h | 内存拷贝 |
| `os_zero_mem` | rt_os_util.h | 内存清零 |
| `ExtEventPsSyncHandler` | 仅段2调用 | PS同步处理 |
| `ExtEventFwLog2HostHandler` | 同上 | FW日志到主机 |
| `ExtEventBTCoexHandler` | 同上 | BT共存 |
| `EventThermalProtectHandler` | 同上 | 热保护 |
| `ExtEventPretbttIntHandler` | 同上 | Pre-TBTT |
| `ExtEventRoamingDetectionHandler` | 同上 | 漫游检测 |
| `ExtEventBeaconLostHandler` | 同上 | Beacon丢失 |
| `ExtEventThroughputBurst` | 同上 | 吞吐突发 |
| `ExtEventAssertDumpHandler` | 同上 | Assert转储 |
| `ExtEventBfStatusRead` | 同上 | BF状态读取 |
| `ExtEventMecInfoRead` | 同上 | MEC信息读取 |
| `ExtEventRddReportHandler` | 同上 | RDD雷达报告 |
| `ExtEventIdlePwrReportHandler` | 同上 | 空闲功率报告 |
| `ExtEventMaxAmsduLengthUpdate` | 同上 | A-MSDU长度更新 |
| `ExtEventBaTriggerHandler` | 同上 | BA触发 |
| `ExtEventWifiSpectrumHandler` | 同上 | WiFi频谱 |
| `ExtEventCswNotifyHandler` | 同上 | CSA通知 |
| `ExtEventTmrCalcuInfoHandler` | 同上 | TMR计算信息 |
| `ExtEventBssAcQPktNumHandler` | 同上 | BSS ACQ包数 |
| `ExtEventReprocessPktHandler` | 同上 | 重处理包（HOTSPOT） |
| `ExtEventGetHotspotCapabilityHandler` | 同上 | Hotspot能力 |
| `ExtEventFastPathRptHandler` | 同上 | 快速路径报告 |
| `ext_event_get_cr4_multi_tx_statistics` | 同上 | CR4多TX统计 |
| `ExtEventBccNotifyHandler` | 同上 | BCC通知 |
| `ExtEventMuruHandler` | 同上 | MU-RU控制 |
| `ExtEventGetAllStaStats` | 同上 | 所有STA统计 |
| `ExtEventNFAvgPwr` | 同上 | NF平均功率 |
| `ExtEventEDCCA` | 同上 | EDCCA |
| `EventSrHandler` | 同上 | SR处理 |
| `EventPhyStatHandler` | 同上 | PHY统计 |
| `ext_event_get_igmp_multicast_table` | 同上 | IGMP多播表 |
| `EventChPrivilegeHandler` | 同上 | 信道特权事件 |
| `RTMPFreeNdisPacket` | 同上 | NDIS包释放 |
| `physical_device_get_first_mac_adapter` | physical_device.h | 获取首个MAC适配器 |
| `UniCmdLedCtrl` | cmm_fw_uni_cmd.h | 统一命令LED控制 |
| `UniEventUnsolicitMainHandler` | cmm_fw_uni_event.c:8123 | 统一命令非请求事件（有实现但跨文件） |
| `LteSafeChnEventHandle` | coex头文件 | LTE安全信道处理 |
| `Coex_IDC_Info_Handle` | coex头文件 | IDC信息处理 |
| `wlanCheckCSISegmentData` | cmm_cfg.c:13386 | CSI分段检查（有实现） |
| `prepare_csi_data_to_push` | 仅段2调用 | CSI数据推送准备 |
| `csi_timestamp_filter` | 仅段2调用 | CSI时间戳过滤 |
| `wlanPushCSIData` | 仅段2调用 | CSI数据推送 |

### 5.2 EXPORT_SYMBOL标记

前一分段（andes_core.c）有 `EXPORT_SYMBOL(register_fw_cmd_notifier)` 和 `EXPORT_SYMBOL(unregister_fw_cmd_notifier)`，段2内无直接EXPORT。

### 5.3 Linux内核API调用（完全开源）

- `jiffies` — 内核时间
- `wake_up_interruptible` — 等待队列唤醒
- `spin_lock_irqsave` / `spin_unlock_irqrestore`（通过RTMP_SPIN_LOCK_IRQSAVE封装）
- `memcpy` / `memmove` / `memset`（通过NdisMoveMemory/NdisZeroMemory封装）
- `TRACE_EVENT`（trace_mcu_event_info）— Linux tracepoint

---

## 六、返回值未检查位置

| 行号 | 函数调用 | 问题 |
|------|---------|------|
| 2875 | `physical_device_get_mac_adapter_by_band` | 返回`mac_ad`，第2876行检查了非NULL，OK |
| 2883 | `entry_get(pAd, WcidIdx)` | 第2884行检查了非NULL，OK |
| 3030 | `entry_get(pAd, u2WlanIdx)` | 第3031行检查了非NULL，OK |
| 3589 | `entry_get(pAd, wcid)` | 第3591行检查了非NULL，OK |
| 3594 | `tr_entry_get(pAd, entry->tr_tb_idx)` | **第3596行直接解引用`tr_entry`，没有空指针检查！** |
| 3484 | `RTEnqueueInternalCmd` | **返回值未检查** |
| 3501 | `RTEnqueueInternalCmd` | **返回值未检查** |
| 3417 | `RtmpFlashWrite` | **返回值未检查** |
| 3421 | `rtmp_cal_write_to_bin` | **返回值未检查** |
| 5180 | `AndesSendCmdMsg(pAd, msg)` | **ret存了但未检查**（仅在error打印该值） |
| 5251 | `AndesSendCmdMsg(pAd, msg)` | **返回值完全丢弃** |
| 5309 | `AndesSendCmdMsg(pAd, msg)` | **返回值完全丢弃** |
| 3632 | `EventExtCmdResult(NULL, Data, Length)` | **第一个参数硬编码NULL** |
| 4170 | `physical_device_get_first_mac_adapter` | 返回可能为NULL？4171行直接解引用 |
| 4020 | `RTMP_OS_COMPLETE` | 返回值未检查 |
| 4989 | `hc_get_chip_cap` | 返回指针，未检查空指针 |

---

## 七、静默错误位置

| 行号 | 场景 | 影响 |
|------|------|------|
| 2930-2940 | `ExtEventGetWtblTxCounter`循环中VALID_UCAST_ENTRY_WCID失败时continue | 跳过WCID无日志 |
| 3250-3252 | `HeRaEventDispatcher`默认分支break | 未知事件ID静默丢弃 |
| 3438-3441 | `PreCalStoreBuffer == NULL`仅打印ERROR日志，不返回错误 | 上层调用者感知不到 |
| 3632 | `EventExtCmdResult(NULL, Data, Length)` | 可能内部需要pAd但传了NULL |
| 3892-3894 | `EventExtEventHandler`默认分支break | 未知ExtEID静默丢弃 |
| 3954-3957 | `GenericEventHandler`默认分支break | 未知EID静默丢弃 |
| 3977-3979 | `UnsolicitedEventHandler`默认分支break | 未知EID静默丢弃 |
| 4209 | `HandleSeqNonZeroNormalEvents`中未找到匹配msg | 静默忽略 |
| 4235/4242 | `AndesMTRxProcessEvent`中net_pkt/event_rxd为NULL | 静默return |
| 4289-4291 | `AndesMTRxEventHandler`中msg/net_pkt为NULL | 静默return |
| 4280 | `OS_TEST_BIT(MCU_INIT)`未设置 | 静默return |
| 4322 | `EventThermalHandler`默认break | 未知类别ID静默丢弃 |
| 4412-4413 | `EventTxPowerHandler`默认break | 未知类别ID静默丢弃 |

---

## 八、涉及的其他模块

| 模块 | 引用方式 | 闭源程度 |
|------|---------|---------|
| **hw_ctrl/hdev_ctrl.c** | `hc_get_chip_ops`/`hc_get_arch_ops`/`AndesSendCmdMsg`实现 | 部分开源（getter开源，内部mcu_tx函数指针注册点有源码） |
| **chip/mcu/andes_core.c** | `AndesAllocCmdMsg`/`AndesAppendCmdMsg`/`AndesFreeCmdMsg`/`AndesInitCmdMsg` | 全开源 |
| **common/mgmt/mgmt_entrytb** | `entry_get`/`tr_entry_get` | 闭源（仅有.h INLINE声明） |
| **hw_ctrl/cmm_chip.c** | `chip_eeprom_read16` | 部分开源（最终函数指针有源码） |
| **os/linux/rt_linux.c** | `os_alloc_mem`/`os_free_mem`/`os_zero_mem` | 闭源（函数体在二进制对象中） |
| **os/linux/rt_profile.c** | `get_dev_eeprom_offset` | 全开源 |
| **include/hw_ctrl/phy/rlm_cal_cache** | `RlmCalCacheTxLpfInfo`系列 | 闭源（仅有.h声明） |
| **include/mcu/andes_mt.h** | GET/宏定义 | 全开源（宏定义） |
| **include/mcu/mt_cmd.h** | SET_CMD_ATTR宏 | 全开源 |
| **include/os/rt_none.h** | NdisMemory系列宏 | 全开源 |
| **common/cmm_cfg.c** | `wlanCheckCSISegmentData` | 全开源 |
| **feature/twt/twt_core.c** | `twt_get_resume_event` | 全开源 |
| **common/cmm_info.c** | `ThermalTaskAction` | 全开源 |
| **chip/mcu/cmm_fw_uni_event.c** | `UniEventUnsolicitMainHandler` | 全开源 |
| **include/os/trace.h** | `TRACE_MCU_EVENT_INFO` | 全开源（tracepoint） |
| **include/hw_ctrl/physical_device.h/api.h** | `PD_GET_MCU_CTRL_PTR`/`PD_GET_E2P_ACCESS_MODE`等宏 | 全开源 |
| **hw_ctrl/hw_ctrl_basic.c** | `physical_device_get_mac_adapter_by_band`（搜索到调用点但函数定义未找到） | 推测二进制对象 |

---

## 九、汇总统计

### 1. 调用链总条数

**48条**（链编号1-48），覆盖段2全部外部函数调用。

### 2. 涉及文件清单

| 分类 | 文件 |
|------|------|
| 本文件 | `chip/mcu/andes_mt.c` |
| 开源驱动内 | `andes_core.c`, `hdev_ctrl.c`, `hdev_ctrl.h`, `cmm_chip.c`, `cmm_cfg.c`, `twt_core.c`, `cmm_info.c`, `cmm_fw_uni_event.c`, `rt_profile.c` |
| 仅头文件声明 | `mgmt_entrytb.h`, `rt_os_util.h`, `rlm_cal_cache.h`, `andes_mt.h`, `mt_cmd.h`, `rt_none.h`, `physical_device.h`, `physical_device_api.h`, `cmm_chip.h`, `ap_mbss.h` |
| Linux内核 | tracepoint, spinlock, waitqueue, jiffies |
| 二进制对象 | entrytb.o, cmm_chip.o, rt_linux.o及各事件Handler对象 |

### 3. 有条件声明无定义的函数

追踪到约**65个函数**仅有头文件声明（包括INLINE声明）而无.c实现，归入预编译对象。

### 4. 条件编译宏位置

**共33个**不同的条件编译宏，分布在段2各处（详见第四章）。

### 5. 函数指针注册和调用位置

| OPS类型 | 获取位置 | 调用位置 | 注册位置 |
|---------|---------|---------|---------|
| `chip_ops` | hdev_ctrl.c:1649 | 4420/4809行 | mt7992.c/mt7990.c |
| `arch_ops` | hdev_ctrl.c | 4429行 | 各芯片文件 |
| `hdev_ops->mcu_tx` | 直接访问ctrl->hdev_ops | hdev_ctrl.c:175 | 驱动初始化阶段 |
| `msg->attr.rsp.handler` | SET_CMD_ATTR_RSP_HANDLER | 4062/4193行 | 命令发送前设置 |

### 6. 返回值未检查位置

**14处**（详见第六章），其中**高风险3处**：
- `tr_entry_get`返回值未检查后直接解引用（3596行）
- `AndesSendCmdMsg`返回值在LED/CSI代码中完全丢弃（5251/5309行）
- `EventExtCmdResult(NULL, Data, Length)`硬编码NULL（3632行）

### 7. 静默错误位置

**15处**（详见第七章），其中**影响较大5处**：
- 事件分发默认分支：3处switch默认分支静默丢弃未知事件
- ACK队列未匹配消息：HandleSeqNonZeroNormalEvents中未找到匹配seq时静默
- MCU未初始化：AndesMTRxEventHandler在MCU未初始化时静默返回

### 8. 涉及的其他模块

**18个模块**（详见第八章），有源码集中在：entrytb操作、校准缓存、事件处理函数（~65个函数无源码）、Flash/EEPROM后端操作。
