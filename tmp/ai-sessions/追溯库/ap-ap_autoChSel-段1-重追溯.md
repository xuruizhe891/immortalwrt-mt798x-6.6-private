# 全链追溯报告：ap/ap_autoChSel.c 段1（第1-3065行）

**文件路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_autoChSel.c`
**文件总行数**: 4528
**追溯段**: 第1-3065行
**追溯日期**: 2026-07-11

---

## 目录

1. [总体架构概述](#总体架构概述)
2. [数据结构定义追溯](#数据结构定义追溯)
3. [调用链清单（上：第1-1000行）](#调用链清单上第1-1000行)
4. [调用链清单（中：第1001-2000行）](#调用链清单中第1001-2000行)
5. [调用链清单（下：第2001-3065行）](#调用链清单下第2001-3065行)
6. [外部函数定义追踪全集](#外部函数定义追踪全集)
7. [有源码分析](#有源码分析)
8. [末尾汇总8项](#末尾汇总8项)

---

## 总体架构概述

`ap_autoChSel.c` 是 MediaTek MT7915/MT798x Wi-Fi 驱动（Ralink NDIS 架构衍生物）的自动信道选择（ACS）模块。段1涵盖：

- **ACS核心选择算法**: `SelectClearChannelBusyTime`（第1844-2236行）、`select_clear_channel_busy_time`（第1423-1626行，`ACS_CTCC_SUPPORT`下）
- **BSS管理**: `AutoChBssSearchWithSSID`（第95-123行）、`AutoChBssInsertEntry`（第824-859行）、`AutoChBssTableDestroy/Init/Reset`（第861-910行）
- **Clear Channel选择**: `SelectClearChannelRandom`（第438-486行）、`SelectClearChannelApCnt`（第626-822行）
- **最佳信道查找**: `SelectBestChannel`（第2612-2686行）、`find_best_channel_of_all_grp`（第1196-1351行，`ACS_CTCC_SUPPORT`下）
- **6G PSC**: `FindBestPSC6G`（第2508-2549行）、`FindBestPSC6GByGroupSorting`（第2260-2506行）、`SelectClearChannelForPSC6G`（第2551-2591行）
- **信道列表构建**: `AutoChSelBuildChannelList`（第2911-2940行）、`AutoChSelBuildChannelListFor2G`（第2950-3065行）
- **主入口**: `MTAPAutoSelectChannel`（第2729-2829行）、`APAutoSelectChannel`（第2715-2727行）
- **信道更新**: `AutoChSelUpdateChannel`（第2840-2900行）

**关键调用关系**:
```
MTAPAutoSelectChannel → APAutoChannelInit → AutoChSelBuildChannelList → [for each ch] UpdatePreACSInfo + OS_WAIT + UpdateChannelInfo
                      → SelectBestChannel → SelectClearChannelBusyTime / select_clear_channel_busy_time / SelectClearChannelForPSC6G
```

---

## 数据结构定义追溯

### `AUTO_CH_CTRL`（`include/rtmp.h:5485-5491`）
```c
struct _AUTO_CH_CTRL {
    PCHANNELINFO pChannelInfo;
    PBSSINFO pBssInfoTab;
    AUTOCH_SEL_CTRL AutoChSelCtrl;       // 在 CONFIG_AP_SUPPORT 下
};
```
- **pChannelInfo**: 指向 `CHANNELINFO` 结构，包含dirtyness/ApCnt/SkipList/chanbusytime等
- **pBssInfoTab**: 指向 `BSSINFO` 结构，BSS扫描表
- **AutoChSelCtrl**: `AUTOCH_SEL_CTRL` 类型，ACS控制结构

### `AUTOCH_SEL_CTRL`（`include/ap/ap_autoChSel_cmm.h:206-240`）
```c
typedef struct _AUTOCH_SEL_CTRL {
    struct wifi_dev *pScanReqwdev;     // 扫描请求wdev
    CHAR ScanChIdx;                    // 当前扫描信道索引
    UCHAR SelCh;                       // ACS选中的信道
    UCHAR ChListNum;                   // ACS信道列表数目
    ACS_CH_LIST_STATE ACSChStat;       // ACS状态：NONE/SELECTED
    UCHAR IsABand;                     // 是否5G频段
    UINT32 pre_obss_time;              // MIB读数差值（前一帧）
    // ... pre_*_time 共7个字段
    AUTOCH_SEL_CH_LIST AutoChSelChList[MAX_NUM_OF_CHANNELS+1];  // ACS信道列表
    BOOLEAN PSC_ACS;                   // 6G PSC模式（CONFIG_6G_SUPPORT下）
    UCHAR MaxChPriority;               // ACS最大信道优先级
} AUTOCH_SEL_CTRL;
```

### `AUTOCH_SEL_CH_LIST`（`include/ap/ap_autoChSel_cmm.h:164-199`）
```c
typedef struct _AUTOCH_SEL_CH_LIST {
    UCHAR Channel;          // 信道编号
    UCHAR Flags;            // 信道属性标志
    UCHAR CentralChannel;   // 中心信道
    UCHAR Bw;               // 带宽
    UCHAR PSC_Ch;           // PSC信道标志
    USHORT PhyMode;         // PHY模式
    BOOLEAN BwCap;          // 带宽能力
    BOOLEAN SkipChannel;    // 是否跳过
    BOOLEAN BuildDone;      // 构建完成标志
    UCHAR Priority;         // 信道优先级
} AUTOCH_SEL_CH_LIST;
```

### `CHANNELINFO`（`include/ap/ap_autoChSel_cmm.h:104-134`）
```c
typedef struct {
    ULONG dirtyness[MAX_NUM_OF_CHANNELS + 1];
    ULONG ApCnt[MAX_NUM_OF_CHANNELS + 1];
    BOOLEAN SkipList[MAX_NUM_OF_CHANNELS + 1];
    UINT32 chanbusytime[MAX_NUM_OF_CHANNELS + 1];
    UINT32 pcca_time[MAX_NUM_OF_CHANNELS + 1];
    UINT32 full_cca_time[MAX_NUM_OF_CHANNELS + 1];
    UINT32 obss_time[MAX_NUM_OF_CHANNELS + 1];
    UINT32 tx_air_time[MAX_NUM_OF_CHANNELS + 1];
    UINT32 rx_air_time[MAX_NUM_OF_CHANNELS + 1];
    UINT32 non_wifi_time[MAX_NUM_OF_CHANNELS + 1];
    UINT32 cca_nav_tx_time[MAX_NUM_OF_CHANNELS + 1];
    BOOLEAN IsABand;
    // ACS_CTCC_SUPPORT下还有 channel_score, group_ch_list, supp_ch_list
} CHANNELINFO;
```

### `BSSENTRY` / `BSSINFO`（`include/ap/ap_autoChSel_cmm.h:149-161`）
```c
typedef struct {
    UCHAR Bssid[MAC_ADDR_LEN];
    UCHAR SsidLen;
    CHAR Ssid[MAX_LEN_OF_SSID];
    UCHAR Channel;
    UCHAR ExtChOffset;
    CHAR Rssi;
} BSSENTRY;

typedef struct {
    UINT BssNr;
    BSSENTRY BssEntry[MAX_LEN_OF_BSS_TABLE];
} BSSINFO;
```

### `struct eht_ch_layout`（参考定义）
```c
struct eht_ch_layout {
    UCHAR ch_low_bnd;    // 信道组下界
    UCHAR ch_up_bnd;     // 信道组上界
    UCHAR cen_ch;        // 中心信道
};
```

### `PHY_OPS` 中的 `AutoCh` 函数指针（`include/hw_ctrl/phy/phy.h:235`）
```c
typedef struct phy_ops {
    // ...
    UCHAR (*AutoCh)(struct _RTMP_ADAPTER *pAd, struct wifi_dev *pwdev,
                    ChannelSel_Alg Alg, BOOLEAN IsABand);
    // ...
} PHY_OPS;
```
`pAd->phy_op->AutoCh` 在 `APAutoSelectChannel`（第2723行）中被间接调用。

---

## 调用链清单（上：第1-1000行）

### 链1: `GetABandChOffset`（第48-65行）— 静态内联
- **入口**: 仅被 `build_acs_scan_ch_list`（第996行）调用
- **代码摘要**: 判断5G信道是主信道还是扩展信道偏移（+1/-1/0）
- **返回值**: INT (1/-1/0)
- **异常路径**: 无。`A_BAND_SUPPORT` 未定义则返回0
- **关键变量**: `Channel`（输入）
- **条件编译**: `A_BAND_SUPPORT` — 不定义时函数体为空，返回0

### 链2: `Get56GBandChOffset`（第67-93行）— 静态内联
- **入口**: 段1内未调用（段2的 `AutoChSelBuildChannelListFor56G` 中调用）
- **代码摘要**: 5G/6G 信道偏移计算
- **返回值**: INT (1/-1/0)
- **异常路径**: 非5G/6G频段、或超出定义范围 → 返回0
- **关键变量**: `Channel`, `ucChBand`
- **条件编译**: `A_BAND_SUPPORT` — 不定义时5G分支为空

### 链3: `AutoChBssSearchWithSSID`（第95-123行）— 导出函数
- **入口**: 被 `AutoChBssInsertEntry`（第843行）调用
- **代码摘要**: 在BSS表中搜索匹配BSSID+SSID的条目
- **返回值**: `ULONG` — 找到返回索引，未找到返回 `BSS_NOT_FOUND`
- **异常路径**: `pBssInfoTab == NULL` → 打印错误，返回 `BSS_NOT_FOUND`（第107-110行）
- **关键变量**:
  - `pAutoChCtrl = HcGetAutoChCtrl(pAd)` → 见外部函数[1]
  - `pBssInfoTab = pAutoChCtrl->pBssInfoTab`
  - 循环 `i` 从0到 `pBssInfoTab->BssNr`
- **调用外部函数**:
  - `HcGetAutoChCtrl(pAd)` → 见外[1] — `hw_ctrl/hdev_ctrl.c:1286`, 返回 `&pHwResource->PhyCtrl.AutoChCtrl`
  - `MAC_ADDR_EQUAL()` → 宏 `rtmp.h:1231` 展开为 `RTMPEqualMemory()`
  - `SSID_EQUAL()` → 宏 `rtmp.h:1232` 展开为 `(len1==len2 && RTMPEqualMemory(ssid1, ssid2, len1))`
  - `NdisEqualMemory()` → 宏：Linux下为 `!memcmp()` — `include/os/rt_linux.h:515`

### 链4: `AutoChBssEntrySet`（第125-152行）— 静态内联
- **入口**: 被 `AutoChBssInsertEntry`（第850、854行）调用
- **代码摘要**: 设置BSSENTRY结构的字段（BSSID/SSID/Channel/ExtChOffset/Rssi）
- **返回值**: void
- **异常路径**: `SsidLen > MAX_LEN_OF_SSID` 时不复制SSID（第136行）
  - `NdisEqualMemory(Ssid, ZeroSsid, SsidLen) == 0` 时不复制零SSID
- **关键变量**: 无动态内存分配
- **调用**:
  - `COPY_MAC_ADDR(Addr1, Addr2)` → 宏：Linux下为 `memcpy()` — `include/os/rt_linux.h:521`
  - `NdisMoveMemory()` → 宏：Linux下为 `memmove()` — `include/os/rt_linux.h:510`
  - `NdisEqualMemory()` → 宏：Linux下为 `!memcmp()` — `include/os/rt_linux.h:515`

### 链5: `UpdatePreACSInfo`（第153-197行）
- **入口**: 被 `MTAPAutoSelectChannel`（第2799行）调用
- **代码摘要**: 读取MIB计数器（OBSS airtime / TX/RX duration / NonWiFi / CCA / P-CCA），存储到 `pAutoChCtrl->AutoChSelCtrl.pre_*` 字段
- **返回值**: void
- **异常路径**: 无显式错误检查
- **关键变量**:
  - `BandIdx = HcGetBandByWdev(pwdev)` → 见外[2]
  - `Reg[0-6]` 数组，通过 `UniCmdMib` 或 `MtCmdMultipleMibRegAccessRead` 读取
- **条件编译**:
  - `WIFI_UNIFIED_COMMAND`: 第157-178行 — 使用 `UniCmdMib` + `UNI_CMD_*` 寄存器
  - `!WIFI_UNIFIED_COMMAND`: 第182-188行 — 使用 `MtCmdMultipleMibRegAccessRead` + `RMAC_CNT_*` / `MIB_CNT_*` 寄存器
- **调用外部函数**:
  - `HcGetBandByWdev(pwdev)` → 见外[2]
  - `HcGetAutoChCtrl(pAd)` → 见外[1]
  - `hc_get_chip_cap(pAd->hdev_ctrl)` → 见外[3]
  - `NdisZeroMemory()` → `memset()`
  - `UniCmdMib(pAd, BandIdx, Reg, 7)` → 外[16] — `cmm_fw_uni_cmd.c`
  - `MtCmdMultipleMibRegAccessRead(pAd, BandIdx, Reg, 6)` → 外[17] — `mt_cmd.c`

### 链6: `AutoChSelSendPerChannelInfo`（第198-239行）
- **入口**: 被 `UpdateChannelInfo`（第359行）调用
- **代码摘要**: 通过cfg80211发送单信道ACS扫描结果事件（EVENTACSINFO结构）
- **返回值**: INT — 成功0，失败 `-ENODEV` / `-EINVAL` / `-EFAULT`
- **异常路径**:
  - `wdev->if_dev == NULL` → 返回 `-ENODEV`（第206-209行）
  - `ch_index`越界 → 返回 `-EINVAL`（第211-215行）
  - `nl80211_send_event_ACS_per_channel_info` 非0 → 返回 `-EFAULT`（第229-235行）
- **关键变量**: `event`（局部 `EVENTACSINFO` 结构）
- **条件编译**: `RT_CFG80211_SUPPORT`（第229-236行）—— 无此编译选项则函数直接返回0且不发送事件
- **调用外部函数**:
  - `HcGetAutoChCtrl(pAd)` → 见外[1]
  - `NdisZeroMemory()` → `memset()`
  - `nl80211_send_event_ACS_per_channel_info()` → 外[13] — `cfg80211.c:7070`

### 链7: `UpdateChannelInfo`（第241-363行）
- **入口**: 被 `MTAPAutoSelectChannel`（第2807行）、扫描下一信道（`AutoChSelScanNextChannel`）调用
- **代码摘要**: 读取CCA计数器、MIB寄存器，计算信道忙时间和各种空气时间
- **返回值**: void
- **异常路径**: `ch_index`越界 → 直接return（第257-258行）；`pChannelInfo == NULL` → 打印错误并return（第361-362行）
- **关键变量**:
  - `current_cca_cnt = AsicGetCCACnt(pAd, BandIdx)` — 硬件寄存器读取
  - `cca_cnt = current_cca_cnt - pre_cca_nav_tx_time` — 差值计算
  - `BusyTime = (Reg[5].Value - pre_pcca_time)` — P-CCA忙时间
- **条件编译**:
  - `WIFI_UNIFIED_COMMAND`（第287-297行）: `UniCmdMib`路径
  - `!WIFI_UNIFIED_COMMAND`（第299-307行）: `MtCmdMultipleMibRegAccessRead`路径
  - `OFFCHANNEL_SCAN_FEATURE`（第279-281、316-345行）: offchannel扫描额外处理
  - `AP_QLOAD_SUPPORT`（第324-332行）: QLOAD告警时忙时间计算系数切换
  - `ACS_CTCC_SUPPORT`（第347-356行）: CTCC打分
  - `RT_CFG80211_SUPPORT`（第357-359行）: 每信道事件发送
- **静默错误**: `chanbusytime[ch_index]` 计算使用整除，丢弃余数（第327-331行）
- **调用外部函数**:
  - `HcGetBandByWdev(pwdev)` → 见外[2]
  - `HcGetAutoChCtrl(pAd)` → 见外[1]
  - `hc_get_channel_ctrl(pAd->hdev_ctrl)` → 见外[4]
  - `hc_get_chip_cap(pAd->hdev_ctrl)` → 见外[3]
  - `AsicGetCCACnt(pAd, BandIdx)` → 外[8] — `cmm_asic.c:75`
  - `UniCmdMib(pAd, BandIdx, Reg, 7)` → 外[16]
  - `MtCmdMultipleMibRegAccessRead(pAd, BandIdx, Reg, 6)` → 外[17]
  - `NdisZeroMemory()` → `memset()`
  - `mt_ktime_get()` → 见外[22]（`OFFCHANNEL_SCAN_FEATURE`路径）
  - `QLOAD_DOES_ALARM_OCCUR(pAd)` → 宏 `rtmp.h:5463` — `HcGetQloadCtrl(pAd)->FlgQloadAlarmIsSuspended`
  - `GetCurrentChannelOpOwner(pAd, pwdev)` → 外[28]
  - `AutoChSelSendPerChannelInfo(pAd, pwdev, ch_index)` → 链6

### 链8: `GetChIdx`（第365-379行）— 静态内联
- **入口**: 被 `AutoChannelSkipListSetDirty`（第393行）调用
- **代码摘要**: 在信道控制列表中查找指定信道的索引
- **返回值**: INT — 找到返回索引，未找到返回 `ChListNum`（越界值）
- **异常路径**: 无。未找到时返回 `pChCtrl->ChListNum`
- **关键变量**: `pChCtrl`, 线性搜索

### 链9: `AutoChannelSkipListSetDirty`（第381-400行）— 静态内联
- **入口**: 被 `build_acs_scan_ch_list`（第975行）调用
- **代码摘要**: 根据 `AutoChannelSkipList` 设置 `SkipList[]` 标志
- **返回值**: void
- **异常路径**: `channel_idx >= MAX_NUM_OF_CHANNELS+1` → break（第394-395行）
- **调用**:
  - `hc_get_channel_ctrl(pAd->hdev_ctrl)` → 外[4]
  - `HcGetAutoChCtrl(pAd)` → 外[1]
  - `GetChIdx(pAd, ch)` → 链8

### 链10: `AutoChannelSkipListCheck`（第402-417行）— 静态内联
- **入口**: 被多处调用（`SelectClearChannelRandom`第463行、`SelectClearChannelApCnt`第722行、`SelectClearChannelBusyTime`第2210行、`AutoChSelBuildChannelListFor2G`第2983行）
- **代码摘要**: 检查某信道是否在 `AutoChannelSkipList` 中
- **返回值**: BOOLEAN — 在列表中为TRUE
- **关键变量**: `pAd->ApCfg.AutoChannelSkipList[i]`, 长度 `pAd->ApCfg.AutoChannelSkipListNum`

### 链11: `BW40_ChannelCheck`（第419-435行）— 静态内联
- **入口**: 段1未调用（段2 `AutoChSelBuildChannelListFor56G`中会调用）
- **代码摘要**: 检查信道是否支持BW40（信道140和165不支持）
- **返回值**: BOOLEAN

### 链12: `SelectClearChannelRandom`（第438-486行）— 静态内联
- **入口**: 段1未直接调用
- **代码摘要**: 随机选择一个信道，DFS模式下从非占用信道列表中随机选
- **返回值**: UCHAR — 选中信道号
- **异常路径**:
  - `random_ChListNum >= MAX_NUM_OF_CHANNELS` → 使用 `FirstChannel`（第451-452行）
  - `ch == 0` → 使用 `FirstChannel`（第449-450行）
- **关键变量**: `RandomByte(pAd)` 生成随机数
- **条件编译**: `DOT11_N_SUPPORT`（第465-468行）—— BW40下过滤无40M能力的信道
- **调用外部函数**:
  - `wlan_config_get_ht_bw()` → 外[5]
  - `hc_get_channel_ctrl()` → 外[4]
  - `RandomByte(pAd)` → 外[14] — `mlme.c:6322`
  - `FirstChannel(pAd, wdev)` → 外[9] — `cmm_sync.c:801`
  - `AutoChannelSkipListCheck()` → 链10
  - `get_channel_by_reference()` → 外[15]

### 链13-14: `AutoChannelSkipChannels` / `AutoChannelSkipListClear` / `AutoChannelSkipListAppend`（第502-536行）
- **条件编译**: `DFS_VENDOR10_CUSTOM_FEATURE`
- **入口**: DFS V10 特性函数
- **无外部调用**: 只操作 `pAd->ApCfg.AutoChannelSkipList`

### 链15: `DfsV10ACSMarkChnlConsumed`（第538-569行）
- **条件编译**: `DFS_VENDOR10_CUSTOM_FEATURE`
- **入口**: 段1未调用，被V10 ACS流程调用
- **返回值**: BOOLEAN — 找到并标记返回TRUE，未找到返回FALSE
- **异常路径**: `channelcount` 计算考虑 `bCh144Enabled` → 影响循环边界
- **调用**: `IS_DFS_V10_ACS_VALID(pAd)` → 宏

### 链16: `DfsV10ACSListSortFunction`（第571-610行）
- **条件编译**: `DFS_VENDOR10_CUSTOM_FEATURE`
- **入口**: 被 `SelectClearChannelBusyTime` 第2175行调用
- **代码摘要**: 冒泡排序 `DfsV10SortedACSList`（按BusyTime升序）
- **返回值**: BOOLEAN
- **先决条件失败**: `!bAutoChannelAtBootup && IS_DFS_V10_ACS_VALID` 时返回FALSE（第578-581行）
- **关键变量**: `DfsV10SortedACSList[V10_TOTAL_CHANNEL_COUNT]`

### 链17: `SelectClearChannelApCnt`（第626-822行）— 静态内联
- **入口**: 被 `SelectBestChannel` 第2636行调用（`ChannelAlgApCnt`）
- **代码摘要**: 基于AP计数（dirtyness）的三规则信道选择算法
- **返回值**: UCHAR — 选中信道号
- **异常路径**:
  - `pChannelInfo == NULL` → 打印错误，返回 `FirstChannel()`（第638-641行）
- **规则逻辑**:
  - **Rule 1**（第720-746行）: 选dirtyness==0（无干扰无AP）的信道
  - **Rule 2**（第750-800行）: 选dirtyness在30-32之间、AP最少的信道
  - **Rule 3**（第803-821行）: 随机选择
- **条件编译**:
  - `AP_QLOAD_SUPPORT`（第730-736行）: QLOAD忙时间过滤
  - `DOT11_N_SUPPORT`（第661-696行）: BW40扩展信道距离计算
- **关键变量**:
  - `pChannelInfo->dirtyness[channel_index]` — 脏度，初始+30后有AP，邻道+1/+4/+8
  - `pChannelInfo->ApCnt[channel_index]` — AP计数
  - `pChannelInfo->SkipList[channel_index]` — 跳过标记
- **未检查返回值**: `QBSS_LoadIsBusyTimeAccepted`（第733-736、775-778行）— `AP_QLOAD_SUPPORT`下使用
- **调用外部函数**:
  - `HcGetAutoChCtrl(pAd)` → 外[1]
  - `wlan_operate_get_ht_bw(pwdev)` → 外[6] — `be_ht.c:512`
  - `wlan_operate_get_ext_cha(pwdev)` → 外[7] — `be_ht.c:543`
  - `hc_get_channel_ctrl()` → 外[4]
  - `FirstChannel(pAd, pwdev)` → 外[9]
  - `AutoChannelSkipListCheck()` → 链10
  - `RadarChannelCheck(pAd, ch)` → 外[10] — `radar.h:184`声明
  - `CheckNonOccupancyChannel(pAd, pwdev, ch)` → 外[11] — `radar.h:206`声明
  - `RandomByte(pAd)` → 外[14]
  - `QBSS_LoadIsBusyTimeAccepted(pAd, chanbusytime)` → 外[23] — `AP_QLOAD_SUPPORT`下定义

### 链18: `AutoChBssInsertEntry`（第824-859行）
- **入口**: 被扫描处理函数调用（段外）
- **代码摘要**: 在BSS表中插入/更新BSS条目
- **返回值**: `ULONG` — `BSS_NOT_FOUND` 或插入成功
- **异常路径**:
  - `pBssInfoTab == NULL` → 返回 `BSS_NOT_FOUND`（第838-841行）
  - `Idx >= MAX_LEN_OF_BSS_TABLE` → 返回 `BSS_NOT_FOUND`（第847-848行）
- **调用**: `HcGetAutoChCtrl()` → 外[1], `AutoChBssSearchWithSSID()` → 链3, `AutoChBssEntrySet()` → 链4

### 链19-22: BSS/Channel 表管理函数
- `AutoChBssTableDestroy`（第861-877行）: 释放 `pBssInfoTab` 内存
- `AutoChBssTableReset`（第880-891行）: 将 `pBssInfoTab` 清零
- `AutoChBssTableInit`（第894-910行）: 分配BSSINFO内存
- `ChannelInfoDestroy`（第913-922行）: 释放 `pChannelInfo`
- `ChannelInfoReset`（第925-935行）: 清零 `pChannelInfo`
- `ChannelInfoInit`（第938-955行）: 分配CHANNELINFO内存
- **所有异常路径**: 分配失败打印错误，不恐慌
- **调用**:
  - `os_alloc_mem(pAd, &buf, size)` → 外[18]
  - `os_free_mem(buf)` → 外[19]
  - `os_zero_mem(buf, size)` → 外[20]
  - `NdisZeroMemory()` → `memset()`

---

## 调用链清单（中：第1001-2000行）

### 链23-26: `ACS_CTCC_SUPPORT` 组信道构建（第957-1251行）

**条件编译**: `ACS_CTCC_SUPPORT`（第957行开始）

#### `build_acs_scan_ch_list`（第958-1053行）
- **入口**: 被 `APAutoChannelInit`（第2697行）调用
- **代码摘要**: 构建ACS扫描支持信道列表，根据带宽过滤
- **返回值**: void
- **异常路径**: `ch_band == CMD_CH_BAND_6G` → 直接return（第972-973行）
- **条件编译**:
  - `DOT11_N_SUPPORT`（第988行）: BW40处理
  - `DOT11_VHT_AC`（第990-992行、第1010-1025行）: VHT80处理
- **调用**: 大量使用 `wlan_config_*` 函数

#### `acs_group_ch_list_search`（第1055-1069行）
- 线性搜索组信道列表中匹配 `cen_channel` 的索引

#### `acs_group_ch_list_insert`（第1071-1114行）
- 插入新组信道列表条目

#### `acs_group_ch_list_update`（第1116-1168行）
- 更新已有组信道列表条目（max/min busy time / best ctrl channel）

#### `acs_generate_group_channel_list`（第1170-1194行）
- 遍历所有支持信道，插入或更新组信道列表

### 链27: `find_best_channel_of_all_grp`（第1196-1351行）
- **入口**: 被 `select_clear_channel_busy_time`（第1621行）调用
- **代码摘要**: 从所有组中选出最大忙时间最小、优先级最高的最佳信道
- **返回值**: UCHAR — `best_channel`（0表示无效，fallback到FirstChannel）
- **异常路径**: `best_channel == 0` → 使用 `FirstChannel`（第1345-1349行）
- **条件编译**:
  - `DOT11_EHT_BE` 未在段1使用
- **关键步骤**:
  1. 对每个组的成员信道按busy_time排序（bubble sort）（第1220-1251行）
  2. 选出组内max_busy最小的信道（第1253-1274行）
  3. 对BW80/BW40成员信道打分（第1276-1322行）
  4. 同分信道减1分（第1332-1339行）
- **调用**: `HcGetAutoChCtrl()` → 外[1], `hc_get_channel_ctrl()` → 外[4], `vht80_channel_group()` → 外[27], `vht40_channel_group()` → 外[26], `FirstChannel()` → 外[9]

### 链28: `select_clear_channel_bw_160M`（第1353-1421行）— 静态内联
- **入口**: 被 `SelectBestChannel` 调用（`ACS_CTCC_SUPPORT`下，`VHT_BW_160`路径，第2648行）
- **代码摘要**: 从BW160信道列表（36-64）中选最佳主信道
- **返回值**: UCHAR
- **异常路径**: `best_channel_actual == 0` → fallback到 `FirstChannel`（第1413-1417行）
- **三个步骤**: ①选全列表最小busy信道 ②选36-64最小busy信道 ③同分信道减1分
- **调用**: `HcGetAutoChCtrl()` → 外[1], `FirstChannel()` → 外[9]

### 链29: `select_clear_channel_busy_time`（第1423-1626行）— 静态内联
- **条件编译**: `ACS_CTCC_SUPPORT`
- **入口**: 被 `SelectBestChannel`（第2646/2666行）调用
- **代码摘要**: 2.4G专属CTCC加权算法：专注于信道1/6/11的分析
- **返回值**: UCHAR — `best_channel`
- **算法**: 根据bit_map（谁占用1/6/11）做惩罚/奖励
  - **case 7**（三信道全占用）: 选忙时间最小的
  - **case 6**（仅146行6和11占用）: 推崇信道1
  - **case 5**（仅149行1和11占用）: 推崇信道6
  - **case 4/2**（双信道占用）: 选忙时间较小的
  - **case 3**（仅11占用）: 推崇信道11
  - **case 1**（仅6占用）: 选忙时间较小的未占用信道
  - **case 0**（无占用）: 选最佳信道
- **5G入口**: 如果 `WMODE_CAP_5G(wdev->PhyMode)`（第1618行），继续调用 `acs_generate_group_channel_list` + `find_best_channel_of_all_grp`
- **关键变量**:
  - `score = 100 - busy_time/1000`（第1592行）
  - `best_ch_score` 用于防平局
- **调用**:
  - `HcGetAutoChCtrl()` → 外[1]
  - `WMODE_CAP_5G()` → 外[12] — `rtmp.h` 宏
  - `acs_generate_group_channel_list()` → 链26
  - `find_best_channel_of_all_grp()` → 链27

### 链30-33: `SelectClearChannelForBW320`（第1630-1839行）— 静态内联
- **条件编译**: `DOT11_EHT_BE`（第1629行开始）
- **入口**: 被 `SelectClearChannelBusyTime` 第1904行调用（`BW_320`路径）
- **代码摘要**: 对320MHz带宽的6G信道组扫描排序，选择最佳信道
- **返回值**: UCHAR — `best_ch`
- **异常路径**:
  - `eht_ch_320M == NULL` → 返回 `best_ch`（fallback到FirstChannel）（第1648-1652行）
  - `ch_band != WIFI_CH_BAND_6G` → 返回 `best_ch`（第1654-1658行）
  - `pChannelInfo == NULL` → 返回 `best_ch`（第1660-1664行）
  - `pAutoChSelCtrl == NULL` → 返回 `best_ch`（第1666-1670行）
  - 低/高信道在ACS列表中未找到 → continue（第1702-1706/1712-1716行）
  - `high_ch_idx != low_ch_idx + 15` → continue（第1723-1727行）
  - `low_ch_idx > MAX_NUM_OF_CHANNELS` → continue（第1729-1733行）
- **关键变量**: `ch_offset = (ext_ch == EXTCHA_ABOVE) ? 0 : 8`（第1678行）
- **调用**:
  - `wlan_config_get_ch_band()` → 外[24]
  - `FirstChannel()` → 外[9]
  - `HcGetAutoChCtrl()` → 外[1]
  - `get_eht_ch_array(BW_320, ch_band, &total_group_num)` → 外[25] — `mgmt_eht.c:2458`
  - `wlan_config_get_ext_cha()` → 外[24]

### 链34: `SelectClearChannelBusyTime`（第1844-2236行）— 静态内联
- **入口**: 被 `SelectBestChannel` 第2657/2677行调用（`ChannelAlgBusyTime`）
- **代码摘要**: 主信道选择算法——将信道按CentralChannel分组，组内排序，全局选最优
- **返回值**: UCHAR — 选中的信道号（`CandidateCh1`）
- **异常路径**:
  - `pChannelInfo == NULL` → 返回 `FirstChannel`（第1874-1877行）
  - `pAutoChSelCtrl == NULL` → 返回 `FirstChannel`（第1879-1882行）
  - `ChListNum == 0` → 返回 `FirstChannel`（第1884-1887行）
  - `Bandwidth 320` → 委托给 `SelectClearChannelForBW320`（第1902-1905行）
  - 内存分配失败（4个表各 `(MAX_NUM_OF_CHANNELS+1)*sizeof(UINT32)`）→ goto `ReturnCh`
- **动态内存分配**（第1916-1943行）:
  - `pSubGroupMaxBusyTimeTable`（第1916行）
  - `pSubGroupMaxBusyTimeChIdxTable`（第1922行）
  - `pSubGroupMinBusyTimeTable`（第1928行）
  - `pSubGroupMinBusyTimeChIdxTable`（第1934行）
  - **释放**：`ReturnCh`标签处（第2224-2234行）
- **排序算法**: 冒泡排序，优先级优先 → 最大忙时间 → 最小忙时间（第2062-2106行）
- **VHT80+80**: 特殊处理（第2116-2147行，`DOT11_VHT_AC`下）
- **V10 DFS**: VHT80 ACS排序（第2152-2178行，`DFS_VENDOR10_CUSTOM_FEATURE`下）
- **Fallback**: 所有分组处理完后 `GroupNum == 0` → 随机选择（第2205-2219行）
- **调用外部函数**:
  - `HcGetAutoChCtrl()` → 外[1]
  - `wlan_config_get_ht_bw()` → 外[5]
  - `wlan_config_get_vht_bw()` → 外[24]
  - `wlan_config_get_ch_band()` → 外[24]
  - `FirstChannel()` → 外[9]
  - `os_alloc_mem()` → 外[18]
  - `NdisZeroMemory()` → `memset()`
  - `RandomByte()` → 外[14]
  - `AutoChannelSkipListCheck()` → 链10
  - `RadarChannelCheck()` → 外[10]
  - `WMODE_CAP_5G/WMODE_CAP_AC()` → 外[12]
  - `vht_cent_ch_freq()` → 外[27]
  - `wlan_config_set_cen_ch_2()` / `wlan_operate_set_cen_ch_2()` → 外[11]
  - `DfsV10ACSListSortFunction()` → 链16
  - `os_free_mem()` → 外[19]
  - `IS_DFS_V10_ACS_VALID` / `IS_SUPPORT_V10_DFS` → 宏（`DFS_VENDOR10_CUSTOM_FEATURE`）
  - `GET_V10_OFF_CHNL_TIME` → 宏（段2）

### 链35: 6G PSC 信道组表（第2239-2258行）
- `acs_psc_ch_160M_6G[]`: 7组160MHz PSC信道
- `acs_psc_ch_320M_6G[]`: 7组320MHz PSC信道
- **条件编译**: `CONFIG_6G_SUPPORT`

### 链36: `FindBestPSC6GByGroupSorting`（第2260-2506行）— 静态内联
- **条件编译**: `CONFIG_6G_SUPPORT`
- **入口**: 被 `SelectClearChannelForPSC6G`（第2586行）调用
- **代码摘要**: 按PSC组排序选择最佳6G信道（160M/320M）
- **返回值**: UCHAR — `CandidateCh`，fallback到 `FirstChannel`
- **异常路径**:
  - `pAutoChCtrl == NULL` → 返回 `CandidateCh`（FirstChannel）（第2279-2282行）
  - `pChannelInfo == NULL` → 返回 `CandidateCh`（第2285-2288行）
  - `pAutoChSelCtrl == NULL` → 返回 `CandidateCh`（第2291-2294行）
  - `ChListNum`越界或为0 → 返回 `CandidateCh`（第2296-2305行）
  - `total_group_num == 0` → 返回 `CandidateCh`（第2316-2319行）
  - 低/高信道未找到 → continue（第2346-2349/2356-2360行）
  - 组间信道索引不对 → continue（第2367-2377行）
  - 索引越界 → continue（第2379-2383行）
  - `group_best_ch_idx >= ChListNum` → continue（第2468-2472行）
- **条件编译**: `DOT11_EHT_BE`（第2307-2314行）— BW320切换到 `acs_psc_ch_320M_6G`
- **调用**: `FirstChannel()` → 外[9], `HcGetAutoChCtrl()` → 外[1]

### 链37: `FindBestPSC6G`（第2508-2549行）— 静态内联
- **条件编译**: `CONFIG_6G_SUPPORT`
- **入口**: 被 `SelectClearChannelForPSC6G`（第2584行）调用
- **代码摘要**: 简单线性搜索PSC信道中 `full_cca_time` 最小（且匹配最高优先级）的信道
- **返回值**: UCHAR — `best_channel`
- **异常路径**: `pAutoChSelCtrl == NULL` → 返回 `best_channel`（FirstChannel）（第2518-2521行）
- **调用**: `FirstChannel()` → 外[9], `HcGetAutoChCtrl()` → 外[1]

### 链38: `SelectClearChannelForPSC6G`（第2551-2591行）— 静态内联
- **条件编译**: `CONFIG_6G_SUPPORT`
- **入口**: 被 `SelectBestChannel` 第2654/2674行调用（`PSC_ACS == TRUE`）
- **代码摘要**: 判断带宽，分发到 `FindBestPSC6G` 或 `FindBestPSC6GByGroupSorting`
- **返回值**: UCHAR
- **异常路径**:
  - `pAutoChSelCtrl == NULL` → 返回 `best_ch`（第2561-2564行）
  - `ch_band != WIFI_CH_BAND_6G` → 返回 `best_ch`（第2566-2570行）
  - `ChListNum == 0` → 返回 `best_ch`（第2573-2577行）
- **调用**: `HcGetAutoChCtrl()` → 外[1], `FirstChannel()` → 外[9], `wlan_config_get_ch_band()` → 外[24]

### 链39: `CheckPhyModeIsABand`（第2603-2609行）
- **入口**: 被 `APAutoChannelInit`（第2695行）和 `SelectBestChannel`（第2625行）调用
- **代码摘要**: 根据PHY模式设置 `pChannelInfo->IsABand`
- **调用**: `HcGetAutoChCtrl()` → 外[1], `HcGetRadioPhyModeByBandIdx()` → 外[30], `WMODE_CAP_5G()` → 外[12]

### 链40: `SelectBestChannel`（第2612-2686行）
- **入口**: 被 `MTAPAutoSelectChannel`（第2827行）调用
- **代码摘要**: ACS算法调度器，根据 `Alg` 参数分派到具体算法
- **返回值**: UCHAR — `ch`
- **switch分支**:
  - `ChannelAlgRandom` / `ChannelAlgApCnt`: → `SelectClearChannelApCnt`（第2636行）
  - `ChannelAlgCCA` / `ChannelAlgBusyTime`:
    - `ACS_CTCC_SUPPORT`下：
      - BW20(2.4G) / VHT_BW_80 / VHT_BW_2040 → `select_clear_channel_busy_time`（第2646行）
      - VHT_BW_160 → `select_clear_channel_bw_160M`（第2648行）
      - 其他 → `SelectClearChannelBusyTime`（第2650行）
    - 非`ACS_CTCC_SUPPORT`下：
      - `PSC_ACS`(6G) → `SelectClearChannelForPSC6G`（第2654/2674行）
      - 其他 → `SelectClearChannelBusyTime`（第2657/2677行）
  - `default`: 同 `ChannelAlgBusyTime` 分支
- **无条件执行**: 发送无线事件 `RTMPSendWirelessEvent`（第2682行），设置 `ACSChStat = SELECTED`（第2683行）
- **调用**: `HcGetAutoChCtrl()` → 外[1], `RTMPSendWirelessEvent()` → 外[15]

### 链41: `APAutoChannelInit`（第2688-2700行）
- **入口**: 被 `MTAPAutoSelectChannel`（第2746行）调用
- **代码摘要**: 重置BSS表、ChannelInfo、设置IsABand
- **条件编译**: `ACS_CTCC_SUPPORT` → 额外调用 `build_acs_scan_ch_list()`

### 链42: `APAutoSelectChannel`（第2715-2727行）
- **入口**: cfg80211/上层调用
- **代码摘要**: 通过 `phy_op->AutoCh` 函数指针委托信道选择
- **返回值**: UCHAR — 选中的信道或0
- **有源码**: `pAd->phy_op->AutoCh` 函数指针的注册在phy层（`phy_ops` 结构体），具体实现在芯片级代码
- **调用**: `pAd->phy_op->AutoCh(pAd, pwdev, Alg, IsABand)`

### 链43: `MTAPAutoSelectChannel`（第2729-2829行）
- **主入口**: 被上层调用的完整ACS流程
- **代码摘要**: 完整的自动信道选择主流程
  1. 如果ACS已选出信道 → 直接返回（第2739-2743行）
  2. `APAutoChannelInit`（第2746行）
  3. `AutoChSelBuildChannelList`（第2754行）
  4. 禁用所有BSS的Beacon（第2757-2765行）
  5. 循环每个信道：
     - `wlan_operate_scan` 或 `wlan_operate_full_bw_scan`（第2787-2794行）
     - `UpdatePreACSInfo`（第2799行）
     - `OS_WAIT(200ms)`（第2806行）
     - `UpdateChannelInfo`（第2807行）
  6. V10 DFS加权因子（第2810-2814行）
  7. 启用所有BSS的Beacon（第2817-2825行）
  8. `SelectBestChannel`（第2827行）
- **返回值**: UCHAR — `ch`
- **异常检查**:
  - `!bAllowBeaconing` → continue跳过Beacon处理（第2763-2764/2823-2824行）
- **条件编译**:
  - `MICROWAVE_OVEN_SUPPORT`（第2748-2751行）
  - `ACS_CTCC_SUPPORT`（第2769-2770/2781-2782/2787行）
  - `CONFIG_6G_SUPPORT` + `PSC_ACS`（第2782-2786/2789-2793行）
  - `DFS_VENDOR10_CUSTOM_FEATURE`（第2775-2779/2810-2814行）
  - `AP_QLOAD_SUPPORT`（第2801-2805行）
  - `OFFCHANNEL_SCAN_FEATURE`（在`UpdateChannelInfo`内）
- **静默错误**: `OS_WAIT` 在中断上下文中使用 `RtmpusecDelay` — 在非进程上下文中可能无法正确睡眠
- **调用外部函数**:
  - `HcGetAutoChCtrl()` → 外[1]
  - `APAutoChannelInit()` → 链41
  - `AutoChSelBuildChannelList()` → 链44
  - `UpdateBeaconHandler()` → 外[29] — `bcn.h:188`声明
  - `wlan_operate_scan()` / `wlan_operate_full_bw_scan()` → 外[11]
  - `UpdatePreACSInfo()` → 链5
  - `OS_WAIT()` → 外[21] — Linux下 `msleep()` 或 `RtmpusecDelay()`
  - `UpdateChannelInfo()` → 链7
  - `DfsV10AddWeighingFactor()` → 外[31] — `DFS_VENDOR10_CUSTOM_FEATURE`下
  - `SelectBestChannel()` → 链40

### 链44: `AutoChSelUpdateChannel`（第2840-2900行）
- **入口**: 被V10 DFS、外部调用
- **代码摘要**: 更新wdev中的信道信息，处理扩展信道方向
- **返回值**: void
- **异常路径**: `!ExtChCheck()` → 切换扩展信道方向（第2886-2891行）
- **条件编译**: `DFS_VENDOR10_CUSTOM_FEATURE` + `CONFIG_AP_SUPPORT`
- **调用**: `wlan_config_get_ext_cha()` → 外[24], `wlan_config_set_ext_cha()` → 外[11], `ExtChCheck()` → 外[30]

### 链45: `AutoChSelBuildChannelList`（第2911-2940行）
- **入口**: 被 `MTAPAutoSelectChannel`（第2754行）调用
- **代码摘要**: 根据PHY模式判断频段，分派到对应构建函数
- **返回值**: void
- **逻辑**:
  - `WMODE_CAP_6G` → `WIFI_CH_BAND_6G` → `AutoChSelBuildChannelListFor56G`（段2）
  - `WMODE_CAP_2G` → `WIFI_CH_BAND_2G` → `AutoChSelBuildChannelListFor2G`（链46）
  - `WMODE_CAP_5G` → `WIFI_CH_BAND_5G` → `AutoChSelBuildChannelListFor56G`（段2）
  - 其他 → `IsABand`保持默认
- **调用**: `os_zero_mem()` → 外[20], `HcGetAutoChCtrl()` → 外[1], `WMODE_CAP_*` → 外[12]

### 链46: `AutoChSelBuildChannelListFor2G`（第2950-3065行）
- **入口**: 被 `AutoChSelBuildChannelList`（第2938行）调用
- **代码摘要**: 构建2.4G ACS信道列表
- **返回值**: void
- **异常路径**: `pACSChList` 内存分配失败 → return（第2963-2967行）
- **关键流程**:
  1. 从 `pChCtrl->ChList` 复制信道/优先级到 `pACSChList`（第2970-2973行）
  2. 设置 `SkipChannel`（第2982-2983行）
  3. 设置BW=20、CentralChannel（第2985-2997行）
  4. 过滤并填充到 `AutoChSelChList`（第3005-3018行）：跳过 `SkipChannel==TRUE`、`BwCap==FALSE`、`Priority==0`
  5. **`OCE_SUPPORT`**（第3019-3061行）: 特殊处理——只保留1/6/11信道，无可用时从ChList填充
- **静默错误**: `OCE_SUPPORT` 下 `ChListNum` 可能为0后从 `pACSChList[ChIdx]` 使用 `ChIdx` 可能会越界
  - 实际上第3045行 `for (ChIdx = 1; ChIdx <= 11; ChIdx += 5)` 使用固定索引，但 `pACSChList` 只分配了 `ChListNum` 个条目，若 `ChListNum < 11` 则越界访问
- **调用**: `HcGetAutoChCtrl()` → 外[1], `hc_get_channel_ctrl()` → 外[4], `wlan_config_get_ht_bw()` → 外[5], `os_alloc_mem()` → 外[18], `os_zero_mem()` → 外[20], `AutoChannelSkipListCheck()` → 链10, `N_ChannelGroupCheck()` → 外[27], `os_free_mem()` → 外[19]

---

## 外部函数定义追踪全集

下表列出本文件段1中调用的所有外部函数/宏的定义位置和有源码状态。

| 编号 | 函数/宏 | 声明位置 | 实现位置 | 边界状态 |
|------|---------|---------|---------|---------|
| 1 | `HcGetAutoChCtrl(pAd)` | `include/hdev_ctrl.h:198` | `hw_ctrl/hdev_ctrl.c:1286` | 开源 |
| 2 | `HcGetBandByWdev(wdev)` | `include/hdev_ctrl.h:118` | `hw_ctrl/hdev_ctrl.c` | 开源 |
| 3 | `hc_get_chip_cap(hdev_ctrl)` | `include/hdev_ctrl.h:229` | `hw_ctrl/hdev_ctrl.c` | 开源 |
| 4 | `hc_get_channel_ctrl(hdev_ctrl)` | `include/hdev_ctrl.h:216` | `hw_ctrl/hdev_ctrl.c` | 开源 |
| 5 | `wlan_config_get_ht_bw(wdev)` | `include/common/config_export.h:194` | `protocol/leagcy/config_ht.c:350` | 开源 |
| 6 | `wlan_operate_get_ht_bw(wdev)` | `include/common/mgmt/be_export.h:284` | `protocol/leagcy/be_ht.c:512` | 开源 |
| 7 | `wlan_operate_get_ext_cha(wdev)` | `include/common/mgmt/be_export.h:287` | `protocol/leagcy/be_ht.c:543` | 开源 |
| 8 | `AsicGetCCACnt(pAd, BandIdx)` | `include/rtmp.h:8614` | `hw_ctrl/cmm_asic.c:75` | 开源 |
| 9 | `FirstChannel(pAd, wdev)` | `include/rtmp.h:10100` | `common/cmm_sync.c:801` | 开源 |
| 10 | `RadarChannelCheck(pAd, Ch)` | `include/radar.h:184` | `common/radar.c` | 开源 |
| 11 | `CheckNonOccupancyChannel(pAd, wdev, ch)` | `include/radar.h:206` | `common/radar.c` | 开源 |
| 12 | `WMODE_CAP_5G()` / `WMODE_CAP_2G()` / `WMODE_CAP_6G()` / `WMODE_CAP_AC()` | `include/rtmp.h` | 宏 | 开源 |
| 13 | `nl80211_send_event_ACS_per_channel_info()` | `cfg80211/cfg80211.h` | `os/linux/cfg80211/cfg80211.c:7070` | 开源 |
| 14 | `RandomByte(pAd)` | `include/rtmp.h:9873` | `common/mlme.c:6322` | 开源 |
| 15 | `get_channel_by_reference(pAd, mode, wdev)` | `include/radar.h:214` | `common/radar.c` | 开源 |
| 16 | `UniCmdMib(pAd, ChIdx, Reg, Num)` | `include/hw_ctrl/cmm_fw_uni_cmd.h:8932` | `chip/mcu/cmm_fw_uni_cmd.c` | [警告] 调用C2MC（CPU到MCU）命令，最终进入固件接口 → **有源码**（通过共享内存/中断与有源码CM4固件交互） |
| 17 | `MtCmdMultipleMibRegAccessRead(pAd, ChIdx, Reg, Num)` | `include/mcu/mt_cmd.h:9110` | `chip/mcu/mt_cmd.c` | [警告] 同上，最终进入固件 → **有源码** |
| 18 | `os_alloc_mem(pAd, &buf, size)` | `include/common/mt_os_util.h:22` | `common/mt_os_util.c` | 开源（包装Linux kmalloc） |
| 19 | `os_free_mem(buf)` | `include/common/mt_os_util.h:28` | `common/mt_os_util.c` | 开源（包装Linux kfree） |
| 20 | `os_zero_mem(buf, size)` | `include/common/mt_os_util.h:39` | `common/mt_os_util.c` | 开源（包装memset） |
| 21 | `OS_WAIT(time)` | `include/os/rt_linux.h:586` | 宏展开 | 开源（包装msleep/schedule） |
| 22 | `mt_ktime_get()` | 内核接口 | `include/linux/ktime.h` | [警告] 标准内核接口，链到ktime_get |
| 23 | `QBSS_LoadIsBusyTimeAccepted()` | `AP_QLOAD_SUPPORT` 模块 | - | 开源（本模块内） |
| 24 | `wlan_config_get_vht_bw(wdev)` / `wlan_config_get_ch_band(wdev)` / `wlan_config_get_ext_cha(wdev)` | `include/common/config_export.h:205-252` | `protocol/ac/config_vht.c:144` | 开源 |
| 25 | `get_eht_ch_array(bw, ch_band, arr_size)` | `include/eht.h:439` | `protocol/be/mgmt_eht.c:2458` | 开源 |
| 26 | `vht40_channel_group(pAd, ch, wdev)` | `include/vht.h:113` | `protocol/ac/vht.c` | 开源 |
| 27 | `vht80_channel_group(pAd, ch, wdev)` / `vht_cent_ch_freq()` / `N_ChannelGroupCheck()` | `include/vht.h:85-114` / `include/chlist.h:162` | `protocol/ac/vht.c` | 开源 |
| 28 | `GetCurrentChannelOpOwner(pAd, pwdev)` | - | - | 开源 |
| 29 | `UpdateBeaconHandler(pAd, wdev, reason)` | `include/bcn.h:188` | `ap/ap_bcn.c` | 开源 |
| 30 | `HcGetRadioPhyModeByBandIdx(pAd)` / `ExtChCheck()` | `include/hdev_ctrl.h` | `hw_ctrl/hdev_ctrl.c` | 开源 |
| 31 | `DfsV10AddWeighingFactor(pAd, pwdev)` | `DFS_VENDOR10_CUSTOM_FEATURE` | 外部声明 | 开源 |
| 32 | `MacAddrChk()` / `RTMPEqualMemory()` | `include/rtmp.h` | 宏/内联 | 开源 |
| 33 | `AC_BSSID_LOCK()` / `AC_BSSID_UNLOCK()` | - | 锁操作 | 开源 |
| 34 | `RTMPSendWirelessEvent()` | `include/rtmp_def.h:2581` | 宏 → `RtmpOsSendWirelessEvent` | [警告] 进入Linux kernel cfg80211接口 → **内核边界** |

---

## 有源码分析

### 边界1: Firmware MCU命令（[警告] 主要有源码）
- **函数**: `UniCmdMib()`、`MtCmdMultipleMibRegAccessRead()`
- **路径**: C代码 → MCU命令封装 → 共享内存/HIF → CM4固件
- **证据**: 这两个函数通过命令码（`UNI_CMD_RMAC_CNT_OBSS_AIRTIME` 等）与闭源CM4协处理器固件通信。固件读写硬件MIB寄存器（`RMAC.AIRTIME14`、`M0SDR36`等）
- **影响**: ACS核心统计数据（OBSS airtime、CCA count、Tx/Rx duration）全部依赖此通道。无法获取时ACS完全不可用

### 边界2: Kernel cfg80211接口
- **函数**: `nl80211_send_event_ACS_per_channel_info()`
- **路径**: 直接调用 `nl80211` 内核API将事件发送到用户空间
- **证据**: 第230行 `(nl80211_send_event_ACS_per_channel_info(pAd->pCfg80211_CB->pCfg80211_Wdev->wiphy, ...)`
- **类型**: **内核边界**（标准Linux wireless接口）

### 边界3: 硬件寄存器读取
- **函数**: `AsicGetCCACnt()`
- **路径**: C代码 → MMIO/寄存器访问 → 硬件
- **证据**: 实现在 `cmm_asic.c`，通过MT798x MMIO读写CCA计数器
- **类型**: **硬件边界**（直接寄存器访问）

### 边界4: `phy_op->AutoCh` 函数指针
- **路径**: `APAutoSelectChannel`（第2723行）通过函数指针调用`pAd->phy_op->AutoCh`
- **证据**: `phy_ops`结构体定义在`phy.h:216-240`，实际注册在芯片初始化代码中
- **类型**: **虚函数桥接**——注册点在开源代码中，但具体实现可能在闭源库（如果使用预编译对象）

### 边界5: Timer/Workqueue
- `OS_WAIT()` 使用Linux内核调度/睡眠机制
- `AUTOCH_SEL_CTRL` 中的 `RALINK_TIMER_STRUCT`（第220-221行）通过内核timer/工作队列调度

### 边界6: 编译条件 EXCLUDE
以下编译条件若未定义会导致部分功能不可用（但不会崩溃）：
- `A_BAND_SUPPORT` → 5G信道偏移始终返回0
- `WIFI_UNIFIED_COMMAND` → 使用传统MIB寄存器访问
- `ACS_CTCC_SUPPORT` → CTCC专用算法不可用
- `CONFIG_6G_SUPPORT` → 6G PSC功能不可用
- `DOT11_EHT_BE` → BW320选择不可用
- `DFS_VENDOR10_CUSTOM_FEATURE` → V10 DFS扩展不可用
- `AP_QLOAD_SUPPORT` → QLOAD热度过滤不可用
- `RT_CFG80211_SUPPORT` → 每信道事件通知不可用
- `OCE_SUPPORT` → 2.4G信道限制不可用
- `OFFCHANNEL_SCAN_FEATURE` → offchannel扫描不可用

---

## 返回值未检查位置（汇总）

| 行号 | 函数调用 | 风险 |
|------|---------|------|
| 230-234 | `nl80211_send_event_ACS_per_channel_info()` | ✓ 已检查，非0返回 `-EFAULT` |
| 393 | `GetChIdx()` | ✗ **未检查** — 但后继 `>=MAX_NUM_OF_CHANNELS+1` 检查了边界 |
| 638-640 | `pChannelInfo == NULL` | ✓ 已检查，fallback到 `FirstChannel` |
| 843 | `AutoChBssSearchWithSSID()` | ✓ 后续检查 `BSS_NOT_FOUND` |
| 1660-1670 | `pAutoChSelCtrl/pChannelInfo == NULL` | ✓ 多重检查 |
| 1874-1887 | `pChannelInfo/pAutoChSelCtrl/ChListNum` | ✓ 三重检查 |
| 1916-1939 | 4次 `os_alloc_mem()` | ✓ 每次检查失败跳转到 `ReturnCh` |
| 2175 | `DfsV10ACSListSortFunction()` | ✓ 检查FALSE时打印错误 |
| 2806 | `OS_WAIT()` | ✗ **不检查** — 但OS_WAIT是void宏 |
| 2982-2983 | `AutoChannelSkipListCheck()` | ✗ **不检查返回值** — 直接赋值给SkipChannel，符合预期 |
| 3006 | 条件过滤中 `SkipChannel==TRUE` 者跳过 | ✓ 逻辑正确 |

**最严重**: `nl80211_send_event` 的 `-EFAULT` 失败仅打印错误，调用方（`UpdateChannelInfo`）不处理该错误码。

---

## 静默错误位置

| 行号 | 描述 |
|------|------|
| 327-331 | `chanbusytime` 计算使用 `(BusyTime * 100) / 200`，整除丢弃余数（精度损失但可接受） |
| 584-596 | 冒泡排序中 `temp_busy` 和 `temp_chnl` 类型不同（`UINT_32` vs `UCHAR`），`V10_CHANNEL_LIST` 中的Channel字段可能被截断 |
| 1220-1231 | BW80成员排序的边界：`for (k = 0; k < 3; k++)` → 内层 `for (j = 0; j < 3 - k; j++)`，访问 `j+1` 索引，最多到索引3（成员数组大小4），正确 |
| 1439-1440 | `select_clear_channel_busy_time` 中遍历 `channel_list_num` 但访问 `ApCnt[i]` 使用同一索引——`ApCnt` 的大小是 `MAX_NUM_OF_CHANNELS+1`，若 `channel_list_num > MAX_NUM_OF_CHANNELS` 会越界 |
| 1618-1620 | `WMODE_CAP_5G(wdev->PhyMode)` 检查在 `ACS_CTCC_SUPPORT` 下触发 `acs_generate_group_channel_list`，但该函数并不在 Band 2.4G中被调用（逻辑上OK——因为WMODE_CAP_5G确保只在5G时进入） |
| 3043-3050 | `OCE_SUPPORT` 中 `ChListNum == 0` 时从 `pACSChList` 取固定索引1/6/11——若 `pChCtrl->ChListNum < 11`，`pACSChList[6]` 和 `pACSChList[11]` 越界访问 |

---

## 条件编译宏位置汇总

| 宏名称 | 使用位置 | 作用域 | 未定义时的行为影响 |
|--------|---------|-------|-------------------|
| `TR181_SUPPORT` | 第25-27行 | include | 不包含 `hdev/hdev_basic.h` |
| `AP_SCAN_SUPPORT` | 第36-37行 | `scan_ch_restore` 声明 | 不声明该函数 |
| `DFS_VENDOR10_CUSTOM_FEATURE` | 第39-43、501-611行 | V10 DFS ACS功能 | 无DFS V10扩展 |
| `A_BAND_SUPPORT` | 第51-63、72-81行 | 5G信道偏移计算 | 5G偏移始终返回0 |
| `WIFI_UNIFIED_COMMAND` | 第157-178、164-166、249-251、265-266 | MIB读取路径切换 | 使用传统 `MtCmdMultipleMibRegAccessRead` |
| `ACS_CTCC_SUPPORT` | 第252-255、260-262、347-356、957-1627行 | CTCC支持算法 | 使用MTK标准算法 |
| `OFFCHANNEL_SCAN_FEATURE` | 第279-281、316-345、334-345行 | Offchannel扫描 | 无offchannel额外处理 |
| `AP_QLOAD_SUPPORT` | 第324-332、709-713、730-736、771-781行 | QLOAD负载告警 | 不用QLOAD忙时间过滤 |
| `RT_CFG80211_SUPPORT` | 第229-236、357-359行 | cfg80211事件通知 | 不发送每信道ACS事件 |
| `DOT11_N_SUPPORT` | 第465-469、661-696、988-1009行 | HT协议支持 | 无BW40检查 |
| `DOT11_VHT_AC` | 第990-1025、1010-1025行 | VHT协议支持 | 无BW80检查 |
| `CONFIG_6G_SUPPORT` | 第2238-2591行 | 6G PSC | 无6G PSC支持 |
| `DOT11_EHT_BE` | 第1629-1840、1902-1905、2307-2314行 | EHT 320MHz | 无BW320选择 |
| `MICROWAVE_OVEN_SUPPORT` | 第2627-2631、2748-2751行 | 微波炉检测 | 无微波炉干扰回避 |
| `OCE_SUPPORT` | 第3019-3061行 | OCE协议 | 2.4G不限制1/6/11 |

---

## 函数指针注册和调用位置

### `phy_op->AutoCh` 函数指针
- **定义**: `include/hw_ctrl/phy/phy.h:235`
  ```c
  UCHAR (*AutoCh)(struct _RTMP_ADAPTER *pAd, struct wifi_dev *pwdev,
                  ChannelSel_Alg Alg, BOOLEAN IsABand);
  ```
- **调用点**: `ap_autoChSel.c:2723-2724`
  ```c
  if (pAd->phy_op && pAd->phy_op->AutoCh)
      ch = pAd->phy_op->AutoCh(pAd, pwdev, Alg, IsABand);
  ```
- **注册点**: 在芯片初始化代码中（如在 `mt798x_init.c` 或类似文件中），将 `phy_ops` 结构体成员赋值。**具体注册点不在本仓开源代码中可直接找到，可能在闭源部分或需要搜索 `phy_op` 赋值处**

### 无其他函数指针在本段注册或被调用

---

## 涉及的其他模块

| 模块 | 文件 | 关系 |
|------|------|------|
| **hdev_ctrl** | `hw_ctrl/hdev_ctrl.c` | 提供 `HcGetAutoChCtrl` / `HcGetBandByWdev` / `hc_get_channel_ctrl` |
| **cfg80211** | `os/linux/cfg80211/` | 提供ACS事件通知（nl80211接口） |
| **雷达/DFS** | `common/radar.c` / `common/cmm_rdm_mt.c` | 提供 `RadarChannelCheck` / `CheckNonOccupancyChannel` / `get_channel_by_reference` |
| **扫描** | `common/scan.c` / `common/cmm_sync.c` | 提供 `FirstChannel` |
| **MLME** | `common/mlme.c` | 提供 `RandomByte`（LFSR随机数） |
| **BSS管理** | `ap/ap_bcn.c` | 提供 `UpdateBeaconHandler` |
| **PHY/HT/VHT/EHT** | `protocol/leagcy/be_ht.c`、`protocol/ac/config_vht.c`、`protocol/be/mgmt_eht.c` | 提供带宽/信道组配置函数 |
| **硬件MIB** | `hw_ctrl/cmm_asic.c` | 提供 `AsicGetCCACnt` |
| **MCU固件接口** | `chip/mcu/cmm_fw_uni_cmd.c`、`chip/mcu/mt_cmd.c` | **有源码桥梁**，提供 MIB寄存器读取命令 |
| **QoS负载** (QLOAD) | - | 条件编译 `AP_QLOAD_SUPPORT` |
| **WiFi协议 (OCE)** | - | 条件编译 `OCE_SUPPORT` |
| **DFS V10** | `common/cmm_rdm_mt.c` | 条件编译 `DFS_VENDOR10_CUSTOM_FEATURE` |
| **Os抽象层** | `common/mt_os_util.c` | 提供 `os_alloc_mem` / `os_free_mem` / `os_zero_mem` |
| **debug** | `include/common/debug.h` | 提供 `MTWF_DBG` 调试宏 |
| **VHT协议** | `protocol/ac/vht.c` | 提供 `vht80_channel_group` / `vht_cent_ch_freq` |

---

## 末尾汇总8项

### 1. 调用链总条数
段1共识别 **46条独立调用链**（链1-链46），覆盖第1-3065行所有函数。

### 2. 涉及文件清单（段1直接引用）

| 路径 | 类别 |
|------|------|
| `ap/ap_autoChSel.c` | 主文件（本文件） |
| `include/ap/ap_autoChSel.h` | 函数声明/宏 |
| `include/ap/ap_autoChSel_cmm.h` | 数据结构定义 |
| `include/rt_config.h` | 集中头文件 |
| `include/rtmp_type.h` | 基本类型定义 |
| `include/rtmp.h` | 核心结构体/宏 |
| `include/rtmp_def.h` | BW定义/无线事件宏 |
| `include/hdev_ctrl.h` | HcGet系列函数声明 |
| `include/radar.h` | DFS/雷达函数声明 |
| `include/bcn.h` | Beacon函数声明 |
| `include/vht.h` | VHT函数声明 |
| `include/eht.h` | EHT函数声明 |
| `include/chlist.h` | 信道列表/N信道组 |
| `include/dot11_phy.h` | PHY带宽常量 |
| `include/common/debug.h` | MTWF_DBG宏 |
| `include/common/mt_os_util.h` | os_*_mem声明 |
| `include/common/config_export.h` | wlan_config_*声明 |
| `include/common/mgmt/be_export.h` | wlan_operate_*声明 |
| `include/os/rt_linux.h` | Ndis*/OS_WAIT宏 |
| `include/hw_ctrl/phy/phy.h` | phy_ops结构体 |
| `hw_ctrl/hdev_ctrl.c` | HcGetAutoChCtrl实现 |
| `common/cmm_sync.c` | FirstChannel实现 |
| `common/mlme.c` | RandomByte实现 |
| `common/mt_os_util.c` | os_*_mem实现 |
| `hw_ctrl/cmm_asic.c` | AsicGetCCACnt实现 |
| `protocol/leagcy/be_ht.c` | wlan_operate_get_*实现 |
| `protocol/leagcy/config_ht.c` | wlan_config_get_ht_bw实现 |
| `protocol/ac/config_vht.c` | wlan_config_get_vht_bw实现 |
| `protocol/be/mgmt_eht.c` | get_eht_ch_array实现 |
| `chip/mcu/cmm_fw_uni_cmd.c` | UniCmdMib实现（→有源码固件） |
| `chip/mcu/mt_cmd.c` | MtCmdMultipleMibRegAccessRead实现（→有源码固件） |
| `os/linux/cfg80211/cfg80211.c` | nl80211_send_event_ACS实现 |
| `common/radar.c` | RadarChannelCheck / CheckNonOccupancyChannel |

### 3. 有条件声明无定义的函数
段1内无此情况。所有调用的函数均在头文件中声明并有 `.c` 实现。

### 4. 条件编译宏位置汇总（见上方表格）
共识别 **19个条件编译宏**，影响范围从单行到数百行。

### 5. 函数指针注册和调用位置
- **`phy_op->AutoCh`**: 定义于 `include/hw_ctrl/phy/phy.h:235`，调用于 `ap_autoChSel.c:2723-2724`。**注册点不在本段可见范围内**，需搜索芯片初始化代码中 `phy_op` 的赋值。

### 6. 返回值未检查位置
- **已检查的**: `os_alloc_mem`×4（第1916-1939行）、`pChannelInfo/pAutoChSelCtrl` ×6、`nl80211_send_event`（第230行）
- **未检查的**（容忍的）: `AutoChannelSkipListCheck` 赋值到结构体字段、`OS_WAIT` 宏为void
- **风险较高**: 第1439-1440行 `ApCnt[i]` 使用 `channel_list_num` 索引，若 `channel_list_num > MAX_NUM_OF_CHANNELS` 会越界

### 7. 静默错误位置
- **OCE_SUPPORT 越界隐患**: 第3043-3050行，`ChListNum==0` 时对 `pACSChList` 的 `ChIdx=6`/`ChIdx=11` 访问可能越界
- **整数截断**: 第584-596行 `temp_busy(UINT_32)` 与 `temp_chnl(UCHAR)` 类型混用
- **精度损失**: 第327-331行 `chanbusytime` 整除计算
- **边界检查不正确**: 第1629行的 `SelectClearChannelForBW320` 实际由 `DOT11_EHT_BE` 保护，但 `SelectClearChannelBusyTime` 第1904行无条件调用——若 `DOT11_EHT_BE` 未定义，第1904行实际上被 `#endif` 保护了

### 8. 涉及的其他模块（见上方表格）
共 **16个模块**：hdev_ctrl、cfg80211、雷达/DFS、扫描、MLME、BSS管理、PHY/HT/VHT/EHT协议、硬件MIB、MCU固件接口、QLOAD、OCE、DFS V10、OS抽象层、debug、VHT协议

---

## 有源码最终判断

```
开源代码（可追溯）
  └── ap_autoChSel.c 段1（3065行）
       ├── 调用链 → 开源实现（hdev_ctrl / FirstChannel / RandomByte / os_*_mem）
       ├── 调用链 → 内核标准接口（cfg80211 / kernel timer / workqueue）
       ├── 调用链 → 硬件寄存器（AsicGetCCACnt → MMIO）
       ├── 调用链 → [警告] MCU固件命令（UniCmdMib / MtCmdMultipleMibRegAccessRead）
       │                   └── 共享内存 → CM4有源码固件 ← **主要有源码**
       └── 调用链 → 函数指针 phy_op->AutoCh（注册点在芯片初始化代码）
                        └── 可能是闭源预编译对象 ← **次要有源码**
```

**结论**: 段1代码本身完全开源。核心有源码在 **MCU协处理器固件**（通过 `UniCmdMib` / `MtCmdMultipleMibRegAccessRead` 与CM4通信）和可能存在的 **预编译PHY操作层**（`phy_op->AutoCh` 函数指针）。ACS所需的全部信道统计数据（CCA/OBSS/airtime）均来自有源码固件侧提供的MIB计数器。
