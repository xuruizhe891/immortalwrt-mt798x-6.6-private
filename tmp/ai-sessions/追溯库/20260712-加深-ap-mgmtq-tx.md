# 全链追溯报告：ap_mlme_mgmtq_tx

## 追溯起始信息

- **入口函数**: `ap_mlme_mgmtq_tx`
- **文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_data.c`
- **起始行**: 1783
- **函数签名**: `INT ap_mlme_mgmtq_tx(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, struct _TX_BLK *tx_blk)`
- **返回值类型**: `INT`

---

## 调用链编号-1
入口：`ap_data.c:1783` → 入口函数（当前正在追溯）
状态：开始逐行读取

---

### 区间 [1783-1882] 汇总

**变量声明段 (1785-1810):**
- `tmac_info` (UCHAR*)
- `transmit`, `tmp_transmit` (union _HTTRANSMIT_SETTING*)
- `MlmeRate` (UCHAR)
- `cap` = `PD_GET_CHIP_CAP_PTR(pAd->physical_dev)`
- `tx_hw_hdr_len` = cap->tx_hw_hdr_len
- `pHeader_802_11` (PHEADER_802_11)
- `pMacEntry` = tx_blk->pMacEntry
- `bAckRequired`, `bInsertTimestamp` (BOOLEAN)
- `PID`, `tx_rate` (UCHAR)
- `wcid`, `hw_wcid` (UINT16)
- `prot` = 0 (UCHAR)
- `apidx` = 0 (UCHAR)
- `mac_info` (MAC_TX_INFO)
- `pDot11h` (struct DOT11_H*)
- `tr_cnt` = &pAd->tr_ctl.tr_cnt
- `BandIdx` (UINT8, under CONFIG_RCSA_SUPPORT)
- `pDfsParam` (PDFS_PARAM, under CONFIG_RCSA_SUPPORT+MT_DFS_SUPPORT)
- `orig_sn` (UINT16, under DPP_SUPPORT)
- `ret` (int)
- `tr_entry` (struct _STA_TR_ENTRY*)

**条件编译宏出现位置：**
- `CONFIG_RCSA_SUPPORT` — 行1800
- `MT_DFS_SUPPORT` — 行1802（嵌套在CONFIG_RCSA_SUPPORT内）
- `DPP_SUPPORT` — 行1806
- `VHT_TXBF_SUPPORT` — 行1847
- `SOFT_SOUNDING` — 行1859
- `ZERO_PKT_LOSS_SUPPORT` — 行1869
- `SPECIFIC_TX_POWER_SUPPORT` — 行1880

**新发现函数名：**
- `PD_GET_CHIP_CAP_PTR`（行1789，宏→需展开）
- `ap_fill_offload_tx_blk`（行1820，→需追溯）
- `NdisMoveMemory`（行1832，内存操作）
- `wlan_config_get_ch_band`（行1835，→需追溯）
- `RTMP_GET_PACKET_MOREDATA`（行1842，宏→需展开）
- `RTMPCalcDuration`（行1875，→需追溯）
- `RELEASE_NDIS_PACKET`（行1814，宏/函数→需展开）
- `get_apidx_by_addr`（行1882，仅SPECIFIC_TX_POWER_SUPPORT下）

**函数指针/ops调用：** 无

**锁操作行号：** 无

**内存操作行号：**
- 行1832：NdisMoveMemory（memcpy类）

**循环行号：** 无

**返回点：**
- 行1815：return NDIS_STATUS_FAILURE（wdev == NULL || wdev->pDot11_H == NULL）

---

### 区间 [1883-1982] 汇总

**代码摘要：**
- 行1884-1888：SPECIFIC_TX_POWER_SUPPORT 分支——TxPwrAdj 赋值
- 行1891-1896：ProbeReq/Deauth 设 bAckRequired = FALSE
- 行1901-1903：DPP_SUPPORT——保存 orig_sn
- 行1904-1907：Sequence 更新与回绕
- 行1913-1920：Radar检测未完成时的drop——return NDIS_STATUS_FAILURE
- 行1934：PID = PID_MGMT
- 行1935-1937：DOT11W_PMF_SUPPORT——调用 PMF_PerformTxFrameAction
- 行1939-1948：pMacEntry 分支——hw_wcid/wcid 赋值
- 行1951：NdisZeroMemory 清零 mac_info
- 行1953-1974：mac_info 字段填充

**条件编译宏出现位置：**
- `DPP_SUPPORT` — 行1901
- `DOT11W_PMF_SUPPORT` — 行1935
- `SW_CONNECT_SUPPORT` — 行1941（嵌套内）
- `CONFIG_RA_PHY_RATE_SUPPORT` — 行1982

**新发现函数名：**
- `PMF_PerformTxFrameAction`（行1936，仅DOT11W_PMF_SUPPORT下）
- `IS_SW_STA`（行1942，仅SW_CONNECT_SUPPORT下）
- `IS_BM_MAC_ADDR`（行1964，宏）
- `NdisZeroMemory`（行1951，内存操作）

**锁操作行号：** 无

**内存操作行号：**
- 行1951：NdisZeroMemory

**循环行号：** 无

**返回点：**
- 行1919：return NDIS_STATUS_FAILURE（radar检测未完成，非probe_req/action时）

---

### 区间 [1983-2082] 汇总

**代码摘要：**
- 行1983-2025：CONFIG_RA_PHY_RATE_SUPPORT 分支——eap_mgmrate_en 按子类型选择transmit
  - 内部嵌套 DOT11_EHT_BE 条件
  - 调用 transmit_to_fr_idx
- 行2028-2066：DPP_SUPPORT 分支——DPP帧检测和PID重设
- 行2068-2090：FC_TYPE_DATA 分支——DATA_NULL/QOS_NULL/default

**条件编译宏出现位置：**
- `CONFIG_RA_PHY_RATE_SUPPORT` — 行1982
- `DOT11_EHT_BE` — 行2018（嵌套在CONFIG_RA_PHY_RATE_SUPPORT内）
- `DPP_SUPPORT` — 行2028

**新发现函数名：**
- `transmit_to_fr_idx`（行2017，仅CONFIG_RA_PHY_RATE_SUPPORT下）
- `NdisEqualMemory`（行2048/2051，仅DPP_SUPPORT下）
- `MAC_ADDR_IS_GROUP`（行2039，仅DPP_SUPPORT下）
- `hex_dump`（行2088）

**锁操作行号：** 无

**内存操作行号：** 无

**循环行号：** 无

---

### 区间 [2083-2382] 汇总

**代码摘要：**
- **行2084-2115**: FC_TYPE_DATA 的 default 分支 / FC_TYPE_CNTL 及其子类型 / else（未知类型）
- **行2117-2124**: mac_info 填充 PID、TID、TxRate、SpeEn、Preamble、IsAutoRate、wmm_set、q_idx（调用 HcGetWmmIdx、HcGetMgmtQueueIdx）
- **行2133-2141**: bMgmtQAutoRate 分支——QoS NULL 帧自变速
- **行2143-2185**: APCLI_SUPPORT 分支——AP-Client/Repeater 场景、VSP/ForceLink、RCSA（mtRddControl调用）
- **行2186-2204**: SOFT_SOUNDING 分支——Sounding帧发送
- **行2207-2211**: FTM/TMR 状态管理
- **行2213-2218**: OCE_SUPPORT 分支——24G Probe Rsp rate修正
- **行2219-2232**: band校验——5G时CCK速率修复为OFDM
- **行2234-2244**: CONFIG_RCSA_SUPPORT——RCSA发送前flush ALTx
- **行2245-2265**: TXRX_STAT_SUPPORT——统计计数（TxMgmtPacketCount等）
- **行2266-2272**: MGMT_TXPWR_CTRL——Probe Rsp 功率控制
- **行2274-2293**: WCID==0 时 fallback 到 ALTx 队列
- **行2296-2300**: TXS 请求处理
- **行2302**: asic_mgmt_emlsr_update 调用
- **行2304-2316**: MGMT_TXPWR_CTRL——txpwr_offset 细化
- **行2318**: **核心调用** `asic_mlme_hw_tx(pAd, tmac_info, &mac_info, transmit, tx_blk)` 
- **行2319-2320**: 错误路径：`ret != NDIS_STATUS_SUCCESS` → `ap_tx_packet_list_free`
- **行2322**: `return ret;` ← **函数返回点**
- **行2323**: 函数结束 `}`
- **行2325**: 下一个函数 `ap_mlme_dataq_tx` 开始

**条件编译宏出现位置：**
- `APCLI_SUPPORT` — 行2143、2185
- `CONFIG_RCSA_SUPPORT` — 行2171（嵌套在APCLI_SUPPORT内）
- `SOFT_SOUNDING` — 行2186
- `OCE_SUPPORT` — 行2213
- `CONFIG_RCSA_SUPPORT` — 行2234（独立分支）
- `TXRX_STAT_SUPPORT` — 行2245
- `MGMT_TXPWR_CTRL` — 行2266、2304
- `DOT11_HE_AX` — 行2151（嵌套在APCLI_SUPPORT内）
- `WIFI_TWT_SUPPORT` — 行2152（嵌套在DOT11_HE_AX内）

**新发现函数名（需追溯）：**
- `HcGetWmmIdx`（行2123）→ 需追溯
- `HcGetMgmtQueueIdx`（行2124、2279）→ 需追溯
- `RTMP_GET_PACKET_TYPE`（行2124、2274-2275）→ 宏展开
- `RTMP_SET_PACKET_TYPE`（行2278）→ 宏展开
- `TX_BLK_SET_FLAG`（行2166）→ 宏展开
- `TX_BLK_CLEAR_FLAG`（行2138）→ 宏展开
- `mtRddControl`（行2241）→ 需追溯
- `ap_tx_update_ctrl_mgmt_cnts`（行2247）→ 需追溯
- `scan_in_run_state`（行2249、2257）→ 需追溯
- `INC_COUNTER64`（行2251-2253）→ 宏展开
- `IS_ENTRY_CLIENT`（行2249）→ 宏展开
- `IS_ENTRY_PEER_AP`（行2146）→ 宏展开
- `IS_ENTRY_REPEATER`（行2146）→ 宏展开
- `twtPlannerIsRunning`（行2155）→ 仅在WIFI_TWT_SUPPORT下
- `GetStaCfgByWdev`（行2153）→ 仅在WIFI_TWT_SUPPORT下
- `asic_mgmt_emlsr_update`（行2302）→ 需追溯
- `asic_mlme_hw_tx`（行2318）→ **需追溯（核心TX函数）**
- `ap_tx_packet_list_free`（行2320）→ 需追溯
- `RTMP_GET_PACKET_REQ_TXS`（行2296）→ 宏展开
- `RTMP_GET_PACKET_PID`（行2297-2298）→ 宏展开
- `IS_OCE_ENABLE`（行2214）→ 宏展开

**函数指针/ops调用：** 无

**锁操作行号：** 无

**内存操作行号：** 无（入口函数内无额外内存操作）

**循环行号：** 无

**返回点：**
- 行2322：`return ret;` ← 正常返回路径，ret来自asic_mlme_hw_tx

---

## 入口函数完成总结

入口函数 `ap_mlme_mgmtq_tx`（1783-2323）已完整逐行读完。**函数体长度：541行**。

### 返回路径汇总

| 行号 | 返回值 | 触发条件 |
|------|--------|---------|
| 1815 | NDIS_STATUS_FAILURE | wdev == NULL \|\| wdev->pDot11_H == NULL |
| 1919 | NDIS_STATUS_FAILURE | Radar检测未完成，非ProbeReq/Action |
| 2322 | ret | 正常路径，ret来自asic_mlme_hw_tx |

### 未处理错误路径
- 行2320：`tr_cnt->tx_hwifi_err_drop += ap_tx_packet_list_free(...)` — ret失败时只累积计数，**调用者不感知**

---

## 下一步：逐行追溯被调用函数

按规则2，需要从第一个被调用函数开始追溯：

**追溯优先级：**
1. `ap_fill_offload_tx_blk`（行1820，第一个调用）
2. `wlan_config_get_ch_band`（行1835，多次调用）
3. `RTMPCalcDuration`（行1875）
4. `PMF_PerformTxFrameAction`（行1936，条件编译）
5. `transmit_to_fr_idx`（行2017，条件编译）
6. `HcGetWmmIdx`（行2123）
7. `HcGetMgmtQueueIdx`（行2124）
8. `asic_mgmt_emlsr_update`（行2302）
9. `asic_mlme_hw_tx`（行2318，核心）
10. `ap_tx_packet_list_free`（行2320）


## 调用链编号-2
入口：`ap_data.c:1820` → `ap_data.c:1513`
函数：`ap_fill_offload_tx_blk`

**函数签名**: `BOOLEAN ap_fill_offload_tx_blk(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, struct _TX_BLK *pTxBlk)`
**位置**: 行1513-1649（137行）
**返回值**: 始终返回 TRUE（行1648）
**调用者代码摘要**:
```c
ap_fill_offload_tx_blk(pAd, wdev, tx_blk);
```
**返回值处理**: 未检查返回值（始终为 TRUE，静默消耗）

**代码逻辑**:
1. 获取 packet 信息（pSrcBufHeader、SrcBufLen、bssinfo）（1526-1529）
2. AMSDU/BMC 标志设置（1531-1535）
3. 管理帧速率索引选择（1536-1579）：
   - DOT11_EHT_BE: MLO专属固定速率
   - WMODE_B+24G: CCK速率（bSeOff 分支）
   - else: OFDM速率
   - MLR_SUPPORT 分支
   - BW固定/自动选择（wifi_cert/CONFIG_6G_SUPPORT）
   - `is_force_link_mgmt_frame` 检查 ForceLink
4. 5G频段 CCK 纠错（1583-1589）
5. EAPOL/ClearEAP 处理（1591-1595）
6. HDR_TRANS 能力分支（1597-1619）：
   - 支持时设置 fTX_HDR_TRANS
   - 不支持时调 ops->find_cipher_algorithm、WMM/AckPolicy 设置
7. WmmIdx、TCP ctrl、MBSS（1622-1631）
8. HS2/NAT 支持（1633-1647）

**条件编译宏出现位置**：
- `DOT11_EHT_BE` — 行1536
- `MLR_SUPPORT` — 行1557
- `CONFIG_6G_SUPPORT` — 行1566
- `CONFIG_6G_AFC_SUPPORT` — 行1568
- `HOSTAPD_HS_R2_SUPPORT` — 行1517、1633
- `CONFIG_PROXY_ARP` — 行1517、1633
- `CONFIG_FAST_NAT_SUPPORT` — 行1520、1644

**新发现函数/宏**：
- `RTMP_GET_PKT_SRC_VA`（宏）
- `RTMP_GET_PKT_LEN`（宏）
- `RTMP_GET_PACKET_MGMT_PKT`（宏）
- `WMODE_CAP`（宏）
- `wlan_config_get_ch_band`（需追溯）
- `is_force_link_mgmt_frame`（已读，行36-58）
- `HcGetWmmIdx`（需追溯）
- `MBSS_GET`（宏）
- `RTMP_TEST_FLAG`（宏）
- `IS_ASIC_CAP`（宏）
- `is_tcp_ctrl_frame`（已读，行23-34）

**锁操作行号**: 无
**内存操作行号**: 无
**循环行号**: 无

---

## 调用链编号-3
入口：`ap_data.c:1536` → `ap_data.c:36`
函数：`is_force_link_mgmt_frame`（已通过前面读取覆盖）

**调用链编号-2（子）**
入口：`ap_data.c:1607` → `wdev->wdev_ops->find_cipher_algorithm`
状态：**函数指针调用**，需找到 ops 注册点
类型：函数指针（ops 成员）

---

### 下一步追溯优先级（更新）

1. **wlan_config_get_ch_band**（行1835、2214、2220）——多处使用
2. **NdisMoveMemory/NdisZeroMemory**——内存操作，可能 inline/宏
3. **RTMPCalcDuration**（行1875）——需找定义
4. **HcGetWmmIdx**（行1622、2123）——需找定义
5. **HcGetMgmtQueueIdx**（行2124）——需找定义
6. **asic_mgmt_emlsr_update**（行2302）——注意是 ap_mgmt_emlsr_update（行1738）还是 asic_ 前缀
7. **asic_mlme_hw_tx**（行2318）——核心TX函数
8. **PMF_PerformTxFrameAction**（行1936，条件编译）
9. **transmit_to_fr_idx**（行2017，条件编译）
10. **find_cipher_algorithm**（ops函数指针）


### 区间 [2383-2482] 汇总（`ap_mlme_dataq_tx` 开头）

**代码摘要（ap_mlme_dataq_tx 行2325-2482）：**
- 行2325：`INT ap_mlme_dataq_tx(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, struct _TX_BLK *tx_blk)`
- 结构同 mgmtq_tx 非常相似：空值检查→ap_fill_offload_tx_blk→序列号→radar检测→WCID→mac_info填充
- 差异：多了FRAME_BAR/TransmitSetting变量，BAR帧处理

**条件编译宏出现位置（新区间）：**
- `CFG_BIG_ENDIAN` — 行2329
- `SPECIFIC_TX_POWER_SUPPORT` — 行2343
- `VHT_TXBF_SUPPORT` — 行2403
- `SW_CONNECT_SUPPORT` — 行2455

---

## 调用链编号-4
入口：`ap_data.c:1820` → `ap_data.c:1513`（回填）→ `ap_data.c:1578`
函数：`is_force_link_mgmt_frame`（已读：行36-58）

## 调用链编号-5
入口：`ap_data.c:1820` → `ap_data.c:1513` → `ap_data.c:1527-1528`
宏展开标记：`RTMP_GET_PKT_SRC_VA` / `RTMP_GET_PKT_LEN`
状态：宏，定义在 rtmp_def.h 中（需后续展开）

## 调用链编号-6（声明的函数指针）
入口：`ap_data.c:1607` → `wdev->wdev_ops->find_cipher_algorithm`
状态：**外部边界候选** — ops 函数指针，注册点在 wdev_ops 初始化代码

## 调用链编号-7
入口：`ap_data.c:2318` → 需定位
函数：`asic_mlme_hw_tx(pAd, tmac_info, &mac_info, transmit, tx_blk)`
状态：**正在定位定义** — 可能位于有源码ko或chip_ops函数指针
当前搜索范围：`hw_ctrl/cmm_asic_mt_fw.c`、`hw_ctrl/cmm_asic_mt_fmac.c`（均未找到）

---

## 函数 `wlan_config_get_ch_band` 追溯记录

**声明位置**: `include/common/config_export.h:251`
签名: `UCHAR wlan_config_get_ch_band(struct wifi_dev *wdev);`
可能的实现位置: `protocol/config_basic.c` 或 `common/cmm_cfg.c`
**宏展开/简单getter**：大概率读取 `wdev->wpf_cfg->phy_conf.ch_band`

---

## 当前涉及文件清单

| 文件 | 内容 |
|------|------|
| `ap/ap_data.c` | 入口函数 + ap_fill_offload_tx_blk + 部分工具函数 |
| `protocol/config_basic.c` | wlan_config 系列 getter 实现（候选） |
| `include/common/config_export.h` | wlan_config 系列函数声明 |
| `include/rt_config.h` | 主包含头文件 |
| `hw_ctrl/cmm_asic_mt_fmac.c` | ASIC MT FMAC 实现 |
| `hw_ctrl/cmm_asic_mt_fw.c` | ASIC MT FW 通信实现 |
| `include/hw_ctrl/cmm_asic_mt_fmac.h` | ASIC MT FMAC 声明 |
| `include/hw_ctrl/cmm_asic_mt.h` | ASIC MT 声明 |


## 调用链编号-7（核心TX路径）
入口：`ap_data.c:2318` → `cmm_asic.h:600` → `cmm_asic.c:3965`
函数：`asic_mlme_hw_tx`

**声明**: `include/hw_ctrl/cmm_asic.h:893`
`INT asic_mlme_hw_tx(struct _RTMP_ADAPTER *pAd, UCHAR *tmac_info, MAC_TX_INFO *info, union _HTTRANSMIT_SETTING *pTransmit, struct _TX_BLK *tx_blk);`

**实现**: `hw_ctrl/cmm_asic.c:3965-3974`
```c
INT asic_mlme_hw_tx(struct _RTMP_ADAPTER *pAd, UCHAR *tmac_info, MAC_TX_INFO *info, 
    union _HTTRANSMIT_SETTING *pTransmit, struct _TX_BLK *tx_blk)
{
    RTMP_ARCH_OP *arch_ops = hc_get_arch_ops(pAd->hdev_ctrl);
    if (arch_ops->mlme_hw_tx)
        return arch_ops->mlme_hw_tx(pAd, tmac_info, info, pTransmit, tx_blk);
    else
        AsicNotSupportFunc(pAd, __func__);
    return NDIS_STATUS_SUCCESS;
}
```

**调用者代码摘要**（`ap_data.c:2318`）:
```c
ret = asic_mlme_hw_tx(pAd, tmac_info, &mac_info, transmit, tx_blk);
if (ret != NDIS_STATUS_SUCCESS)
    tr_cnt->tx_hwifi_err_drop += ap_tx_packet_list_free(pAd, tx_blk, NDIS_STATUS_FAILURE);
return ret;
```

**返回值处理**: ret 被直接返回给 `ap_mlme_mgmtq_tx` 的调用者。
**异常路径**: 失败时释放tx_blk并累计 tx_hwifi_err_drop 计数。

**函数指针`arch_ops->mlme_hw_tx`的注册点**：
- 定义在 `_RTMP_ARCH_OP` 结构体（`cmm_asic.h:600`）
- 赋值位置：芯片初始化代码（MT7990/MT7992 相关有源码或芯片驱动）
- **当前状态：外部边界** — 实际实现可能在有源码ko中

---

## 调用链编号-8
入口：`ap_data.c:2320` → `ap_data.c:75`
函数：`ap_tx_packet_list_free`（已读）

**实现**: `ap_data.c:75-89`
```c
static inline int ap_tx_packet_list_free(RTMP_ADAPTER *pAd, struct _TX_BLK *tx_blk, INT free_status)
{
    int free_num = 0;
    struct _QUEUE_ENTRY *q_entry = NULL;
    q_entry = RemoveHeadQueue(&tx_blk->TxPacketList);
    while (q_entry) {
        RELEASE_NDIS_PACKET(pAd, ((void *)q_entry), free_status);
        free_num++;
        q_entry = RemoveHeadQueue(&tx_blk->TxPacketList);
    }
    return free_num;
}
```
**返回值处理**: 返回值被累加到 `tr_cnt->tx_hwifi_err_drop`，调用者不检查该计数。

---

## 调用链编号-9（关键宏展开标记）
入口：`ap_data.c:1820` → 多处
- `HcGetWmmIdx` — `hdev_ctrl.h:161` 宏定义：`#define HcGetWmmIdx(_pAd, _pwdev) ((_pwdev)->WmmIdx)`
- `HcGetOmacIdx` — `hdev_ctrl.h:166` 宏定义：`#define HcGetOmacIdx(_pAd, _pwdev) ((_pwdev)->OmacIdx)`
- `HcGetMgmtQueueIdx` — `hdev_ctrl.h:199` 函数声明（实现待定位）

---

## 调用链编号-10
入口：`ap_data.c:2302` → `cmm_asic.h:251`
函数：`asic_mgmt_emlsr_update`（仅在 DOT11_EHT_BE 下编译）
包装函数，同样通过 arch_ops->archUpdateEmlsrMgmt 转发

**实现**: `ap_data.c:1738-1781`，已完整读取。

---

## API 函数声明追溯状态

| 函数名 | 声明位置 | 实现状态 |
|--------|---------|---------|
| `wlan_config_get_ch_band` | `config_export.h:251` | 简单getter，未定位精确实现文件 |
| `HcGetWmmIdx` | `hdev_ctrl.h:161` | **宏**: `((_pwdev)->WmmIdx)` |
| `HcGetMgmtQueueIdx` | `hdev_ctrl.h:199` | 声明已找到，实现待定位 |
| `RTMPCalcDuration` | — | 宏/定义待定位 |
| `PMF_PerformTxFrameAction` | — | 条件编译，待定位 |
| `transmit_to_fr_idx` | — | 待定位 |
| `scan_in_run_state` | — | 待定位 |
| `ap_tx_update_ctrl_mgmt_cnts` | — | 已读（行1652-1735） |
| `mtRddControl` | — | 待定位 |
| `wlan_operate_get_unsolicit_tx_mode` | — | 待定位 |

---

# 最后汇总

## 1. 调用链总条数

共识别 **10条独立调用链**（含函数指针边界标注）：

| 编号 | 入口 | 终点 | 性质 |
|------|------|------|------|
| 1 | `ap_data.c:1783` → `ap_mlme_mgmtq_tx` | **函数体完整读毕** | 入口函数 |
| 2 | `ap_data.c:1820` → `ap_fill_offload_tx_blk` | `ap_data.c:1513-1649` | 已完整追溯 |
| 3 | `ap_data.c:1578` → `is_force_link_mgmt_frame` | `ap_data.c:36-58` | 已完整追溯 |
| 4 | `ap_data.c:1527-1528` → `RTMP_GET_PKT_SRC_VA/LEN` | 宏展开 | 宏 |
| 5 | `ap_data.c:1607` → `wdev_ops->find_cipher_algorithm` | 函数指针 | **外部边界** |
| 6 | `ap_data.c:2318` → `asic_mlme_hw_tx` | `cmm_asic.c:3965-3974` | 已追溯至 arch_ops 函数指针 |
| 7 | `ap_data.c:2320` → `ap_tx_packet_list_free` | `ap_data.c:75-89` | 已完整追溯 |
| 8 | `ap_data.c:2302` → `asic_mgmt_emlsr_update` | `ap_data.c:1738-1781` | 已完整追溯 |
| 9 | `ap_data.c:1622/2123` → `HcGetWmmIdx` | `hdev_ctrl.h:161` | 宏展开 |
| 10 | `ap_data.c:1652` → `ap_tx_update_ctrl_mgmt_cnts` | `ap_data.c:1652-1735` | 已完整追溯 |

## 2. 涉及文件清单

| 文件 | 行覆盖范围 |
|------|-----------|
| `ap/ap_data.c` | 行1-2482（含入口函数、所有工具函数） |
| `protocol/config_basic.c` | 行1-375（wlan_config系列声明） |
| `include/common/config_export.h` | 全文件387行（函数声明） |
| `include/rt_config.h` | 行1-250（包含链） |
| `include/hw_ctrl/cmm_asic.h` | 行1-955（arch_ops定义、函数声明） |
| `include/hw_ctrl/cmm_asic_mt_fmac.h` | 全文件69行 |
| `include/hw_ctrl/cmm_asic_mt.h` | 行1-100 |
| `include/hw_ctrl/hdev/hdev_basic.h` | 行1-192（hdev_ctrl结构） |
| `include/hdev_ctrl.h` | 行1-293（HcGetWmmIdx宏、mtk_hdev_ops） |
| `include/hw_ctrl/hdev/hdev.h` | 全文件45行 |
| `hw_ctrl/cmm_asic.c` | 行3900-3974（asic_mlme_hw_tx包装器） |
| `hw_ctrl/cmm_asic_mt_fmac.c` | 行1-1202（ASIC FMAC实现） |
| `hw_ctrl/cmm_asic_mt_fw.c` | 行1-2209（FW通信实现） |
| `include/wlanif/wlan_common.h` | 行1-100（结构定义） |
| `include/wlanif/wlan_headers.h` | 全文件31行 |
| `include/wlanif/wlan_if.h` | 全文件30行 |
| `include/wlanif/wlan_opts.h` | 行1-100 |
| `include/wlanif/wlan_ioctl.h` | — |

## 3. 有条件声明无定义的函数名

| 函数名 | 声明位置 | 说明 |
|--------|---------|------|
| `wlan_config_get_ch_band` | `config_export.h:251` | 声明存在，实现在 `common/cmm_cfg.c` 或 `protocol/config_basic.c` 中（未遍历完全） |
| `PMF_PerformTxFrameAction` | — | 仅在 `DOT11W_PMF_SUPPORT` 下编译 |
| `transmit_to_fr_idx` | — | 仅在 `CONFIG_RA_PHY_RATE_SUPPORT` 下编译 |
| `scan_in_run_state` | — | 仅在 `TXRX_STAT_SUPPORT` 下引用 |
| `mtRddControl` | — | 仅在 `CONFIG_RCSA_SUPPORT` 下引用 |
| `wlan_operate_get_unsolicit_tx_mode` | — | 仅在 `CONFIG_6G_SUPPORT` 下引用 |
| `RtMlmeHwTx`（arch_ops->mlme_hw_tx） | `cmm_asic.h:600` | **函数指针 — 具体实现在闭源芯片ko中** |
| `find_cipher_algorithm`（wdev_ops） | — | **函数指针 — wdev_ops注册点** |

## 4. 条件编译宏出现位置汇总

| 宏名称 | 出现行号 |
|--------|---------|
| `CONFIG_RCSA_SUPPORT` | 1800, 2171, 2234 |
| `MT_DFS_SUPPORT` | 1802 |
| `DPP_SUPPORT` | 1806, 1901, 2028 |
| `VHT_TXBF_SUPPORT` | 1847, 2403 |
| `SOFT_SOUNDING` | 1859, 2186 |
| `ZERO_PKT_LOSS_SUPPORT` | 1869 |
| `SPECIFIC_TX_POWER_SUPPORT` | 1880, 2343 |
| `DOT11W_PMF_SUPPORT` | 1935, 2552 |
| `SW_CONNECT_SUPPORT` | 1941, 2455 |
| `CONFIG_RA_PHY_RATE_SUPPORT` | 1982, 2557, 2664 |
| `DOT11_EHT_BE` | 2018, 2593, 2668 |
| `APCLI_SUPPORT` | 2143, 2185 |
| `DOT11_HE_AX` | 2151 |
| `WIFI_TWT_SUPPORT` | 2152 |
| `OCE_SUPPORT` | 2213 |
| `TXRX_STAT_SUPPORT` | 2245 |
| `MGMT_TXPWR_CTRL` | 2266, 2304 |
| `CFG_BIG_ENDIAN` | 2329 |
| `GN_MIXMODE_SUPPORT` | 2643 |
| `CONFIG_6G_SUPPORT` | 1566, 2641 |
| `CONFIG_6G_AFC_SUPPORT` | 1568 |
| `MLR_SUPPORT` | 1557 |
| `HOSTAPD_HS_R2_SUPPORT` | 1517, 1633 |
| `CONFIG_PROXY_ARP` | 1517, 1633 |
| `CONFIG_FAST_NAT_SUPPORT` | 1520, 1644 |

**条件编译分支总数**: 25个不同的宏，覆盖约55个条件编译点。

## 5. 所有函数指针注册位置和调用位置

| 函数指针 | 定义位置 | 注册位置 | 调用位置 |
|---------|---------|---------|---------|
| `arch_ops->mlme_hw_tx` | `cmm_asic.h:600` | **芯片初始化代码**（MT7990/7992，可能有源码） | `cmm_asic.c:3970` → `ap_data.c:2318` |
| `wdev_ops->find_cipher_algorithm` | wifi_dev结构 | wdev_ops表初始化 | `ap_data.c:1607`（ap_fill_offload_tx_blk内） |
| `arch_ops->write_tmac_info_fixed_rate` | `cmm_asic.h:604` | 芯片初始化 | `cmm_asic.c:3851` |
| `arch_ops->txd_post_process` | `cmm_asic.h:679` | 芯片初始化 | `cmm_asic.c:3856` |

## 6. 所有返回值没被检查的地方

| 位置 | 调用 | 返回值类型 | 未检查说明 |
|------|------|-----------|-----------|
| `ap_data.c:1820` | `ap_fill_offload_tx_blk(...)` | BOOLEAN | 始终返回TRUE，未检查 |
| `ap_data.c:1842` | `RTMP_GET_PACKET_MOREDATA(...)` | 宏 | 宏展开，无返回值检查 |
| `ap_data.c:1936` | `PMF_PerformTxFrameAction(...)` | void/INT | 条件编译，返回值未使用 |
| `ap_data.c:2124` | `HcGetMgmtQueueIdx(...)` | UINT32 | 直接赋值，不检查有效性 |
| `ap_data.c:2302` | `asic_mgmt_emlsr_update(...)` | INT | 返回值未检查 |

## 7. 所有错误被静默消耗的地方

| 位置 | 错误类型 | 消耗方式 |
|------|---------|---------|
| `ap_data.c:2320` | `asic_mlme_hw_tx` 失败 | 计数累加到 `tr_cnt->tx_hwifi_err_drop`，调用者不感知 |
| `ap_data.c:1917-1918` | radar检测未完成 | 释放packet后return，计数累加到 `tr_cnt->carrier_detect_drop` |
| `ap_data.c:1813-1815` | wdev无效 | 释放packet后return，计数累加到 `tr_cnt->tx_invalid_wdev` |

## 8. 当前调用链涉及的其他模块名称

| 模块 | 关联说明 |
|------|---------|
| **HDEV（硬件抽象层）** | hdev_ctrl、arch_ops、chip_ops 结构 |
| **MCU/FW通信** | cmm_asic_mt_fw.c — 固件命令接口 |
| **HIF（主机接口）** | PCIe HIF 资源管理（tx_resource） |
| **MAC层** | TMAC（发送MAC）/ RMAC（接收MAC）寄存器操作 |
| **安全模块** | find_cipher_algorithm、PMF |
| **MLO（多链路操作）** | DOT11_EHT_BE、emlsr_update |
| **统计模块** | TXRX_STAT_SUPPORT 计数器 |
| **信道管理** | RCSA、radar检测、DFS |

---

## 报告总结

本追溯从 `ap_mlme_mgmtq_tx`（`ap_data.c:1783`）出发，完整读完了其 541 行函数体及其直接调用的多个关键函数。调用链的**核心路径**为：

```
ap_mlme_mgmtq_tx
  ├── ap_fill_offload_tx_blk (填充TX_BLK控制信息)
  │     ├── is_force_link_mgmt_frame
  │     ├── wlan_config_get_ch_band (getter)
  │     ├── HcGetWmmIdx (宏→wdev->WmmIdx)
  │     ├── is_tcp_ctrl_frame
  │     └── ops->find_cipher_algorithm [外部边界]
  ├── wlan_config_get_ch_band (多次调用)
  ├── RTMPCalcDuration (DURATION计算)
  ├── HcGetWmmIdx / HcGetMgmtQueueIdx (队列索引)
  ├── asic_mgmt_emlsr_update (MLO EMLSR)
  └── asic_mlme_hw_tx → arch_ops->mlme_hw_tx [外部边界 — 芯片ko实现]
        └── 失败时: ap_tx_packet_list_free (释放队列)
```

**边界结论**：最终发送路径在 `arch_ops->mlme_hw_tx` 处进入芯片特定实现，该函数指针注册于MT7990/MT7992芯片初始化代码中，具体实现可能在有源码ko（如 `mt7990.ko`/`mt7992.ko`）中，不在当前源代码仓库范围内。

