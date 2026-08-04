# 全链追溯报告：op_class.c + he_cfg.c

> 追溯日期：2026-07-11
> 文件路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/`
> 读取方式：逐行Read，每100～150行/次，每300行中间报告
> 行数总计：op_class.c = 3061行，he_cfg.c = 1871行

---

## 目录

1. [op_class.c 结构分析](#1-op_classc-结构分析)
2. [he_cfg.c 结构分析](#2-he_cfgc-结构分析)
3. [条件编译全分支覆盖](#3-条件编译全分支覆盖)
4. [调用链追查](#4-调用链追查)
5. [有源码标识表](#5-有源码标识表)
6. [汇总表](#6-汇总表)

---

## 1. op_class.c 结构分析

### 1.1 整体组织

| 区间 | 内容 | 行数 |
|------|------|------|
| L1-L90 | 类型定义/宏/外部符号 | 90 |
| L91-L142 | `wfa_ht_ch_ext[]` / `wfa_ht_ch_ext_6G[]` 静态表 | 52 |
| L143-L656 | 管制等级数据表（3个世代 × 5个区域 = 15张表） | 514 |
| L659-L798 | 辅助函数：表选择、channel set 操作 | 140 |
| L800-L974 | 查询函数：reg_class → channelset/spacing | 175 |
| L977-L1314 | DFS/CAC 能力查询（`#ifdef DFS_CAC_R2`） | 338 |
| L1316-L1779 | Regulatory Class 查找：`get_regulatory_class*` | 464 |
| L1781-L1975 | 调试 proc 接口（`Show_ChannelSet_Proc`） | 195 |
| L1977-L2001 | 6G 频段 reg class 列表 | 25 |
| L2003-L3029 | MAP 支持（`#ifdef CONFIG_MAP_SUPPORT`） | 1027 |
| L3031-L3061 | HE RU26 禁用检测 | 31 |

### 1.2 数据表：管制等级表（15张）

每个世代 × 5个区域，结构体类型随世代演进：

| 世代 | 结构体 | FCC | CE | CE+ch144 | JP | CN |
|------|--------|-----|-----|----------|-----|-----|
| 11N (HT) | `REG_CLASS` | `reg_class_fcc` | `reg_class_ce` | `reg_class_ce_support_ch144` | `reg_class_jp` | `reg_class_cn` |
| 11AC (VHT) | `REG_CLASS_VHT` | `reg_class_vht_fcc` | `reg_class_vht_ce` | `reg_class_vht_ce_support_ch144` | `reg_class_vht_jp` | `reg_class_vht_cn` |
| 11AX/BE (HE/EHT) | `REG_CLASS_HE_EHT` | `reg_class_he_fcc` | `reg_class_he_ce` | `reg_class_he_ce_support_ch144` | `reg_class_he_jp` | `reg_class_he_cn` |

> 注：`#ifdef DOT11_EHT_BE` 内嵌于 HE 表中，追加第 137 号 op class（320MHz）行。

### 1.3 关键函数分类

#### 表选择调度
```
get_reg_table_by_country(CountryCode, PhyMode)
  └── GetCountryRegionFromCountryCode()  [有源码]
  └── switch (reg_region): CE / JAP / CHN / FCC
  └── switch (PhyMode cap): BE → AX → AC → Legacy
  └── 返回 PVOID → 15 张表之一
```

#### Reg Class → 信息 查询
```
get_reg_class_tab_by_reg_class(pAd, RegulatoryClass, PhyMode)  →  returns PVOID entry
get_channelset_by_reg_class(pAd, RegulatoryClass, PhyMode)      →  returns PUCHAR
get_spacing_by_reg_class(pAd, RegulatoryClass, PhyMode, spacing)→  BOOLEAN
is_channel_in_channelset_by_reg_class(...)                      →  BOOLEAN
```

#### Regulatory Class 反向查找（Channel → Op Class）
```
get_regulatory_class(pAd, Channel, PhyMode, wdev)        →  UCHAR regclass
get_regulatory_class_for_newCh(pAd, NewCh, PhyMode, wdev) →  UCHAR regclass
```
两者结构相同：
1. 根据 `PhyMode` + `wdev` 带宽配置计算目标 `bw`
2. `get_reg_table_by_country()` 选择表
3. 遍历表，匹配 `spacing >= bw` 且 channel_set/center_freq 含目标channel
4. 返回 `reg_class` 或 `global_class`（根据 reg_domain）

#### MAP OpClass Info 构建
```
map_set_op_class_info(pAd, wdev, op_class)   →  #ifdef CONFIG_MAP_SUPPORT
map_set_op_class_info_6g(pAd, wdev, op_class) →  #ifdef MAP_6E_SUPPORT
```
两层变体：
- `#ifdef MAP_VENDOR_SUPPORT`（L2387-2754）：含 channel priority、40M disable 逻辑
- `#else`（L2756-3026）：基本版本

#### DFS/CAC
```
wapp_get_cac_cap(pAd, wdev, cac_cap)
  └── get_reg_table_by_country()
  └── wapp_CACAbandCheck_central_channel()
  └── RadarChannelCheck() / RadarChannelCheckWrapper160()  [有源码]
  └── DfsCacRestrictBandForCentralCh()                     [有源码]
  └── hc_get_channel_ctrl()                                [有源码]
```

### 1.4 辅助/调试
- `is_channel_in_channelset()` / `get_channel_set_num()` — channel set 遍历
- `ChannelPreferredSanity()` — 信道可用性检查（含 80M/160M/6G 变体）
- `Show_ChannelSet_Proc()` — procfs 调试接口
- `Set_Reg_Domain_Proc()` — reg_domain 切换（LOCAL/GLOBAL）
- `get_operating_class_list()` — 支持的 op class 固定列表
- `is_ru26_disable_channel()` — RU26 禁用检测（DFS channel限制）
- `get_cac_mode()` — CAC 模式选择（DEDICATED/REDUCED/CONTINUOUS/DISABLE）

---

## 2. he_cfg.c 结构分析

### 2.1 整体组织

| 区间 | 内容 | 行数 |
|------|------|------|
| L1-L50 | 版权声明 + `#include "rt_config.h"` | 50 |
| L52-L350 | TXCMD 核心框架（`#ifdef CFG_SUPPORT_FALCON_TXCMD_DBG`） | 299 |
| L352-L1215 | `set_txcmd_*` 设置函数（20个） | 864 |
| L1217-L1553 | 通用 DW 位域操作（`set_txcmd_sxn_dw/user_dw`） | 337 |
| L1555-L1869 | `show_txcmd_*` 查询函数（9个） | 315 |
| L1871 | 文件结尾 `#endif` | 1 |

### 2.2 内部 `#ifdef WIFI_UNIFIED_COMMAND` 分支

两套并行接口：

| 原始接口 | Unified Command 接口 |
|----------|---------------------|
| `display_sxn_all()` | `UniEventDisplaySxnAll()` |
| `display_dbg_status()` | `UniEventDisplayDbgStatus()` |
| `eventExtCmdTxcmdShow()` | `UniEventTxCmdShow()` |
| `send_cmd_msg()` | `UniCmdSendTxCmdDbg()` |

### 2.3 设置函数模板（set_txcmd_*）

全部 20 个函数遵循统一模式：

```
INT set_txcmd_xxx(RTMP_ADAPTER *pAd, RTMP_STRING *arg)
{
    1. os_alloc_mem(pAd, &ptr, cmd_len + val_len * 2)
    2. cmd_ctrl->cmd_id = SET_XXX
    3. cmd_ctrl->data_len = val_len * 2
    4. val = (struct TYPE *)(ptr + cmd_len)
    5. mask = (struct TYPE *)(ptr + cmd_len + val_len)
    6. strsep(&arg, "-") 解析参数
    7. send_cmd_msg(pAd, ptr, NULL)
    8. os_free_mem(ptr)
}
```

完整列表：

| 函数 | cmd_id | 结构体类型 |
|------|--------|-----------|
| `set_txcmd_dbg_enable` | SET_TXCMD_DBG_CTRL | TXCMD_DBG_CMD_STATUS |
| `set_txcmd_dbg_clear` | SET_TXCMD_DBG_CLEAR | - |
| `set_txcmd_dbg_muru_algo_disable` | SET_TXCMD_DBG_CTRL | TXCMD_DBG_CMD_STATUS |
| `set_txcmd_dbg_ra_algo_enable` | SET_TXCMD_DBG_CTRL | TXCMD_DBG_CMD_STATUS |
| `set_txcmd_dbg_dl_ul_tp` | SET_TXCMD_DBG_CTRL | TXCMD_DBG_CMD_STATUS |
| `set_txcmd_dbg_send_trig` | SET_TXCMD_DBG_CTRL | TXCMD_DBG_CMD_STATUS |
| `set_txcmd_sxn_global` | SET_TXCMD_DBG_SXN_GLOBAL | TXCMD_SXN_GLOBAL |
| `set_txcmd_sxn_protect` | SET_TXCMD_DBG_SXN_PROTECT | TXCMD_SXN_PROTECT |
| `set_txcmd_sxn_protect_ruinfo` | SET_TXCMD_DBG_SXN_PROTECT_RUINFO | TXCMD_RU_INFO |
| `set_txcmd_sxn_txdata` | SET_TXCMD_DBG_SXN_TXDATA | TXCMD_SXN_TX_DATA |
| `set_txcmd_sxn_txdata_rualloc` | SET_TXCMD_DBG_SXN_TXDATA | TXCMD_SXN_TX_DATA (ruAlloc[index]) |
| `set_txcmd_sxn_txdata_userinfo` | SET_TXCMD_DBG_SXN_TXDATA_USER_INFO | TXCMD_USER_INFO |
| `set_txcmd_sxn_trigdata` | SET_TXCMD_DBG_SXN_TRIGDATA | TXCMD_SXN_TRIG_DATA |
| `set_txcmd_sxn_trigdata_rualloc` | SET_TXCMD_DBG_SXN_TRIGDATA | TXCMD_SXN_TRIG_DATA (ruAlloc[index]) |
| `set_txcmd_sxn_trigdata_user_ackinfo` | SET_TXCMD_DBG_SXN_TRIGDATA_USER_ACK_INFO | TXCMD_USER_ACK_INFO |
| `set_txcmd_tf_txd` | SET_TXCMD_DBG_TF_TXD | TXCMD_TXD |
| `set_txcmd_tf_basic` | SET_TXCMD_DBG_TF_BASIC | TF_BASIC |
| `set_txcmd_tf_basic_user` | SET_TXCMD_DBG_TF_BASIC_USER | TF_BASIC_USER |
| `set_txcmd_sxn_dw` | (动态选择) | union txcmd_sxn_all |
| `set_txcmd_sxn_user_dw` | (动态选择) | union txcmd_sxn_all + user index |

### 2.4 DW 位域通用操作

`set_txcmd_sxn_dw()` / `set_txcmd_sxn_user_dw()` 实现了 **任意 SXN 任意 DW 任意 bit 的位域操作**：
1. 解析参数：sxn#-dw#-start_bit-bit_num-value-dl_ul_idx
2. sxn_idx → union txcmd_sxn_all 选择结构体
3. 计算 val_len，按 dw_idx 计算 val_ptr/mask_ptr 偏移
4. `(*val_ptr) |= rdata << s_bit` 设置值
5. `(*mask_ptr) |= ((1<<bit_num)-1) << s_bit` 设置掩码

### 2.5 查询函数模板（show_txcmd_*）

```
INT show_txcmd_xxx(RTMP_ADAPTER *pAd, RTMP_STRING *arg)
{
    1. cmd_ctrl.cmd_id = GET_XXX
    2. set_txcmd_entry_idx(&cmd_ctrl, arg)
    3. os_alloc_mem(qurry_data, sizeof(EXT_CMD_TXCMD_DBG_CTRL) + sizeof(response_struct))
    4. rsp_cmd->cmd_id = GET_XXX
    5. rsp_cmd->data_len = sizeof(response_struct)
    6. send_cmd_msg(pAd, &cmd_ctrl, qurry_data)
}
```

完整列表：

| 函数 | GET cmd_id | 响应结构体 |
|------|-----------|-----------|
| `show_txcmd_dbg_status` | GET_TXCMD_DBG_STATUS | TXCMD_DBG_CMD_STATUS |
| `show_txcmd_sxn_global` | GET_TXCMD_DBG_SXN_GLOBAL | TXCMD_SXN_GLOBAL |
| `show_txcmd_sxn_protect` | GET_TXCMD_DBG_SXN_PROTECT | TXCMD_SXN_PROTECT |
| `show_txcmd_sxn_txdata` | GET_TXCMD_DBG_SXN_TXDATA | TXCMD_SXN_TX_DATA |
| `show_txcmd_sxn_trigdata` | GET_TXCMD_DBG_SXN_TRIGDATA | TXCMD_SXN_TRIG_DATA |
| `show_txcmd_sw_fid` | GET_TXCMD_DBG_SXN_SW_FID | TXCMD_SXN_SW_FID |
| `show_txcmd_sw_fid_txd` | GET_TXCMD_DBG_SW_FID_TXD | TXCMD_TXD × MAX_NUM_TXCMD_SW_FID_INFO |
| `show_txcmd_tf_txd` | GET_TXCMD_DBG_TF_TXD | TXCMD_TXD |
| `show_txcmd_tf_basic` | GET_TXCMD_DBG_TF_BASIC | TF_BASIC |

---

## 3. 条件编译全分支覆盖

### 3.1 op_class.c 条件编译表

| 宏 | 影响区间 | 影响内容 |
|-----|---------|---------|
| `DOT11_N_SUPPORT` | L1-L3059（全文件） | 整个文件守卫 |
| `MAP_R2` | L82-L85 | TX_MAX_STREAM=4, RX_MAX_STREAM=4 |
| `MAP_6E_SUPPORT` | L87-L89 | Country_Region_ChDesc_6GHZ extern |
| `IAP_VENDOR1_FEATURE_SUPPORT` | L104-L107 | wfa_ht_ch_ext 裁剪（channel 165/169/173/177） |
| `DOT11_VHT_AC` | L278-L431, L743-L769, L839-L855, L907-L916 | VHT reg_class 定义 + VHT 分支 |
| `DOT11_HE_AX` | L432-L656, L718-L742, L823-L838, L897-L906 | HE reg_class 定义 + HE 分支 |
| `DOT11_EHT_BE` | L485-L487, L526-L528, L564-L566, L616-L618, L650-L652 | 320MHz op class 137 行 |
| `DOT11_EHT_BE` | L693-L717, L807-L822, L887-L896 | EHT 分支函数选择 |
| `DOT11_EHT_BE` | L1329-L1331, L1392-L1417, L1422-L1451 | EHT BW 解析 + regulatory class 查找 |
| `DOT11_EHT_BE` | L1672-L1674, L1680-L1707 | `get_regulatory_class_for_newCh` EHT 分支 |
| `DOT11_EHT_BE` | L1914-L1940 | Show_ChannelSet_Proc EHT 分支 |
| `DOT11_EHT_BE` | L1993-L1996 | 6G 320MHz range check |
| `DFS_CAC_R2` | L977-L1314 | 全套 CAC 能力函数 |
| `CONFIG_MAP_SUPPORT` | L2003-L3029 | MAP 全量支持（含6G/VENDOR子分支） |
| `MAP_6E_SUPPORT` | L2086-L2138, L2204-L2334 | 6G ChannelPreferredSanity + map_set_op_class_info_6g |
| `MAP_VENDOR_SUPPORT` | L2295+, L2317+, L2336-L2385 | channel priority、40M disable |
| `MAP_VENDOR_SUPPORT` | L2405+, L2427+, L2489+, L2551+, L2609+, L2650+, L2703+ | `map_set_op_class_info` MAP_VENDOR 分支 |
| `DOT11_HE_AX`（末尾） | L1046-L1151, L3031-L3058 | CAC HE 模式分支 + `is_ru26_disable_channel` |

### 3.2 he_cfg.c 条件编译表

| 宏 | 影响区间 | 影响内容 |
|-----|---------|---------|
| `CFG_SUPPORT_FALCON_TXCMD_DBG` | L52-L1871 | 全文件守卫 |
| `WIFI_UNIFIED_COMMAND` | L85-L113, L167-L214, L289-L350 | UniEvent 对应版函数 |
| `CFG_BIG_ENDIAN` | L955-L958 | trigdata lSigLen 大小端转换 |

### 3.3 分支组合分析

op_class.c 中 `get_reg_table_by_country` 和所有 `get_regulatory_class*` 函数使用**条件编译链优先级**：

```
PhyMode cap 检测顺序（if-else 链，匹配即止）：
  1. DOT11_EHT_BE  →  WMODE_CAP_BE()   →  REG_CLASS_HE_EHT 表
  2. DOT11_HE_AX   →  WMODE_CAP_AX()   →  REG_CLASS_HE_EHT 表（相同类型）
  3. DOT11_VHT_AC  →  WMODE_CAP_AC()   →  REG_CLASS_VHT 表
  4. (fallback)    →  WMODE_CAP_N/2G/5G →  REG_CLASS 表
```

每个等级内部又按区域选择子表：
```
reg_region switch:
  CE  →  (CountryCode=="GB"||"AU") ? *_support_ch144 : *_ce
  JAP →  *_jp
  CHN →  *_cn
  FCC →  *_fcc (default)
```

**关键差异**：
- FCC/CE/JP/CN 的 VHT 表 vs HE 表：HE 表多了 op class 131-137（6GHz 频段）且 spacing 含 BW_320
- CE 与 CE+ch144 的区别：CE+ch144 包含 channel 144 及相关 40M/80M center freq
- VHT vs HE behavior_limit_set：HE 表新增 `USEEIRPFORVHTTXPOWENV` 用于部分区域

---

## 4. 调用链追查

### 4.1 op_class.c 调用图

#### 链 A: 应用层 → Regulatory Class 查询
```
用户态 (iwpriv/iw) → 内核 IOCTL
  → [调用位置不确定，在 wifi_dev 初始化/信道切换路径]
  → get_regulatory_class(pAd, Channel, PhyMode, wdev)         [L1317]
      ├→ wlan_operate_get_ht_bw(wdev)                          [有源码]
      ├→ wlan_operate_get_vht_bw(wdev)                         [有源码]
      ├→ wlan_operate_get_he_bw(wdev)                          [有源码]
      ├→ wlan_operate_get_eht_bw(wdev)                         [有源码]
      ├→ get_reg_table_by_country(CountryCode, PhyMode)        [L687]
      │    ├→ GetCountryRegionFromCountryCode(CountryCode)      [有源码]
      │    └→ 返回 PVOID 指向 1/15 张 reg_class 表
      ├→ wlan_config_get_ch_band(wdev)                         [有源码]
      ├→ is_channel_in_channelset(channel_set, Channel)        [L659]
      └→ 返回 reg_class 或 global_class（按 reg_domain）
```

#### 链 B: MAP 驱动 → Channel List 构建
```
MAP 用户空间守护进程 → 内核 MAP 模块
  → map_set_op_class_info(pAd, wdev, op_class)                 [L2387/2756]
      ├→ get_reg_table_by_country()
      ├→ wlan_config_get_vht_bw / ht_bw / eht_bw               [有源码]
      ├→ 循环遍历 reg_class 表
      │    ├→ 跳过重复条目（seen 检测）
      │    ├→ 跳过带宽不匹配条目
      │    ├→ 遍历 channel_set[j] / center_freq[j]
      │    │    └→ ChannelPreferredSanity(pAd, wdev, ch, op_class)  [L2141]
      │    │         ├→ wfa_ht_ch_ext[]（5G）/ wfa_ht_ch_ext_6G[]（6G）
      │    │         ├→ GetExtCh() / IsValidChannel()            [有源码]
      │    │         ├→ ChannelPreferredSanity_80M() / _160M()   [L2055/2004]
      │    │         │    └→ get_channelset_by_reg_class()
      │    │         │    └→ hc_get_channel_ctrl()               [有源码]
      │    │         │    └→ ABS(diff) + ChList 匹配
      │    │         └→ hc_get_channel_ctrl()                    [有源码]
      │    ├→ #[if MAP_VENDOR_SUPPORT] get_max_prio_channel_list()
      │    │    └→ hc_get_channel_ctrl().ChList[].Priority       [有源码]
      │    └→ 填充 op_class->opClassInfoExt[op_index]
      └→ return op_index
```

#### 链 C: DFS/CAC 路径
```
DFS 内核线程/事件 → wapp_get_cac_cap(pAd, wdev, cac_cap)        [L1036]
  ├→ get_reg_table_by_country()
  ├→ hc_get_hw_band_idx(pAd)                                     [有源码]
  ├→ 遍历 reg_class[i] 中 FREQ_5G00 项
  │    ├→ 根据 spacing 选择 center_freq 或 channel_set
  │    ├→ RadarChannelCheck() / RadarChannelCheckWrapper160()    [有源码]
  │    ├→ wapp_CACAbandCheck_central_channel()                  [L1002]
  │    │    └→ ChannelPreferredSanity()
  │    │    └→ Country_Region_ChDesc_5GHZ[]                      [外部全局]
  │    └→ DfsCacRestrictBandForCentralCh()                      [有源码]
  │    └→ hc_get_channel_ctrl()                                 [有源码]
  └→ 填充 cac_cap 结构
```

#### 链 D: Channel Availability Check
```
信道选择路径 → ChannelPreferredSanity(pAd, wdev, channel, op_class)  [L2141]
  ├→ ch_band == CMD_CH_BAND_5G → wfa_ht_ch_ext[]
  ├→ op_class 128 → ChannelPreferredSanity_80M()
  ├→ op_class 129 → ChannelPreferredSanity_160M()
  ├→ IS_40M(op_class) + 5G → wfa_ht_ch_ext 遍历 + IsValidChannel(GetExtCh())
  └→ 其它 → hc_get_channel_ctrl().ChList[i].Channel 遍历
```

### 4.2 he_cfg.c 调用图

#### 链 E: TXCMD 调试 → MCU Firmware
```
用户态 (iwpriv ra0 set txcmd_xxx=...) → kernel IOCTL
  → set_txcmd_*(pAd, arg)                                  [L352-L1215]
      ├→ os_alloc_mem / os_zero_mem                          [有源码]
      ├→ 填充 struct EXT_CMD_TXCMD_DBG_CTRL
      │    ├→ cmd_id = SET_TXCMD_DBG_XXX
      │    └→ data_len = val_len * 2
      ├→ strsep(&arg, "-") 解析参数
      │    └→ os_str_tol(pch, 0, 10/16)                     [有源码]
      ├→ send_cmd_msg(pAd, cmd_data, NULL)                  [L216]
      │    ├→ AndesAllocCmdMsg(pAd, len)                     [有源码 → AndesSendCmdMsg → 13层]
      │    ├→ SET_CMD_ATTR_MCU_DEST(attr, HOST2N9)           [开源宏]
      │    ├→ SET_CMD_ATTR_TYPE(attr, EXT_CID)               [开源宏]
      │    ├→ SET_CMD_ATTR_EXT_TYPE(attr, EXT_CMD_ID_TXCMD_CTRL)
      │    ├→ AndesInitCmdMsg(msg, attr)                     [有源码 → AndesSendCmdMsg → 13层]
      │    ├→ AndesAppendCmdMsg(msg, data, len)              [有源码 → AndesSendCmdMsg → 13层]
      │    └→ AndesSendCmdMsg(pAd, msg)                      [有源码 → AndesSendCmdMsg → 13层]
      └→ os_free_mem                                          [有源码]
```

#### 链 F: TXCMD 查询 → MCU → 响应显示
```
用户态 (iwpriv ra0 show txcmd_xxx=...) → kernel IOCTL
  → show_txcmd_*(pAd, arg)                                 [L1555-L1869]
      ├→ cmd_ctrl.cmd_id = GET_TXCMD_DBG_XXX
      ├→ set_txcmd_entry_idx()
      ├→ os_alloc_mem(qurry_data, sizeof(cmd)+sizeof(rsp))
      ├→ rsp_cmd->cmd_id = GET_TXCMD_DBG_XXX
      ├→ rsp_cmd->data_len = sizeof(response)
      ├→ send_cmd_msg(pAd, &cmd_ctrl, qurry_data)          [L216]
      │    └→ (同上 Andes* 链)
      │    └→ ctrl_flag = INIT_CMD_QUERY_AND_WAIT_RSP
      │    └→ rsp_func = eventExtCmdTxcmdShow               [L115]
      │         └→ display_sxn_all() / display_dbg_status()  [L54/66]
      │              └→ MTWF_PRINT()                        [有源码]
      └→ wait for MCU response → callback called
```

#### 链 G: DW 位域操作（通用路径）
```
iwpriv ra0 set txcmd_sxn_dw=[SXN#]-[DW#]-[START_BIT]-[BIT_NUM]-[VALUE]-[DL_UL_IDX]
  → set_txcmd_sxn_dw(pAd, arg)                             [L1241]
      ├→ 解析 6 个 `-` 分隔参数
      ├→ switch (sxn_idx):
      │     TF_BASIC_ID  → SET_TXCMD_DBG_TF_BASIC
      │     TF_TXD_ID    → SET_TXCMD_DBG_TF_TXD
      │     SXN_SW_FID_ID → SET_TXCMD_DBG_SXN_SW_FID
      │     SXN_TRIG_DATA_ID → SET_TXCMD_DBG_SXN_TRIGDATA
      │     SXN_TX_DATA_ID → SET_TXCMD_DBG_SXN_TXDATA
      │     SXN_PROTECT_ID → SET_TXCMD_DBG_SXN_PROTECT
      │     SXN_GLOBAL_ID → SET_TXCMD_DBG_SXN_GLOBAL
      ├→ val_ptr = (UINT32*)(ptr + cmd_len) + dw_idx
      ├→ mask_ptr = (UINT32*)(ptr + cmd_len + val_len) + dw_idx
      ├→ (*val_ptr) |= rdata << s_bit
      ├→ (*mask_ptr) |= ((1<<bit_num)-1) << s_bit
      └→ send_cmd_msg(pAd, ptr, NULL) → MCU
```

---

## 5. 有源码标识表

### 5.1 op_class.c 调用的闭源符号

| 符号 | 类型 | 用途 | 出现位置 |
|------|------|------|---------|
| `GetCountryRegionFromCountryCode()` | 函数 | CountryCode → reg_region | L691 |
| `RadarChannelCheck()` | 函数 | 信道雷达检测 | L1063, L1076-1088, 等 |
| `RadarChannelCheckWrapper160()` | 函数 | 160MHz 雷达检测 | L1070, L1174 |
| `DfsCacRestrictBandForCentralCh()` | 函数 | DFS CAC 频段限制 | L1105, L1208, L1282 |
| `hc_get_channel_ctrl()` | 函数 | 获取信道控制结构体 | L1112, L1214, L1287, 等 |
| `hc_get_hw_band_idx()` | 函数 | 获取硬件band索引 | L982, L985 |
| `wlan_operate_get_*_bw()` | 函数族 | 带宽配置读取 | L1322-L1330, 等 |
| `wlan_config_get_*_bw()` | 函数族 | 带宽配置获取 | L1548-L1558, 等 |
| `wlan_config_get_ch_band()` | 函数 | 频段查询 | L1427, L1458, 等 |
| `eht_cent_ch_freq()` | 函数 | EHT 中心频点计算 | L1441, L1699 |
| `he_cent_ch_freq()` | 函数 | HE 中心频点计算 | L1472, L1728 |
| `vht_cent_ch_freq()` | 函数 | VHT 中心频点计算 | L1495, L1749 |
| `IsValidChannel()` | 函数 | 信道有效性 | L2118, L2182 |
| `GetExtCh()` | 函数 | 扩展信道获取 | L2118, L2182 |
| `UNII4BandSupport()` | 函数 | UNII-4频段支持检测 | L2484, L2546, L2868 |
| `simple_strtol()` | 函数 | 字符串转整数 | L1971 |
| `os_str_tol()` | 函数 | 字符串转整数（带base） | L359, 等 |
| `os_alloc_mem()` | 函数 | 内存分配 | L381, 等 |
| `os_free_mem()` | 宏 | 内存释放 | 多处 |
| `os_zero_mem()` | 宏 | 内存清零 | 多处 |
| `Country_Region_ChDesc_5GHZ[]` | 外部数据 | 5GHz区域信道描述 | L1009, 等 |
| `Country_Region_ChDesc_6GHZ[]` | 外部数据 | 6GHz区域信道描述 | L2304 (#ifdef MAP_6E_SUPPORT) |
| `wlan_operate_get_ext_cha()` | 函数 | 扩展信道方向 | L2099 |
| `rf_bw_2_eht_bw()` | 函数 | 射频带宽→EHT带宽 | L1673, L2824 |
| `wlan_config_get_rx_stream()` | 函数 | RX流数获取 | L987 |
| `wlan_config_get_tx_stream()` | 函数 | TX流数获取 | L988 |
| `PREG_CLASS`/`PREG_CLASS_VHT`/`PREG_CLASS_HE_EHT` | 类型 | reg_class 指针类型 | 多处 |
| `WMODE_CAP_*()` | 宏族 | PhyMode 能力检测 | 多处 |
| `RTMP_ADAPTER` / `wifi_dev` / `CHANNEL_CTRL` | 结构体 | 驱动核心数据结构 | 全部 |

### 5.2 he_cfg.c 调用的闭源符号

| 符号 | 类型 | 用途 | 出现位置 |
|------|------|------|---------|
| `AndesAllocCmdMsg()` | 函数 | 分配 MCU 消息 | L265 |
| `AndesInitCmdMsg()` | 函数 | 初始化 MCU 消息 | L278 |
| `AndesAppendCmdMsg()` | 函数 | 追加 MCU 消息数据 | L279 |
| `AndesSendCmdMsg()` | 函数 | 发送 MCU 消息 | L281 |
| `SET_CMD_ATTR_MCU_DEST()` | 宏 | 设置MCU目标 | L270 |
| `SET_CMD_ATTR_TYPE()` | 宏 | 设置命令类型 | L271 |
| `SET_CMD_ATTR_EXT_TYPE()` | 宏 | 设置扩展类型 | L272 |
| `SET_CMD_ATTR_CTRL_FLAGS()` | 宏 | 设置控制标志 | L273 |
| `SET_CMD_ATTR_RSP_WAIT_MS_TIME()` | 宏 | 设置响应超时 | L274 |
| `SET_CMD_ATTR_RSP_EXPECT_SIZE()` | 宏 | 设置期望响应大小 | L275 |
| `SET_CMD_ATTR_RSP_WB_BUF_IN_CALBK()` | 宏 | 设置响应缓冲区 | L276 |
| `SET_CMD_ATTR_RSP_HANDLER()` | 宏 | 设置响应处理回调 | L277 |
| `os_alloc_mem()` | 函数 | 内存分配 | 多处 |
| `os_free_mem()` | 宏 | 内存释放 | L164, L283, 等 |
| `os_zero_mem()` | 宏 | 内存清零 | L297, 等 |
| `strsep()` | 函数 | 字符串分割 | 多处（C库） |
| `os_str_tol()` | 函数 | 字符串转长整型 | 多处 |
| `MTWF_PRINT()` | 宏 | 日志打印 | 多处 |
| `MTWF_DBG()` | 宏 | 调试日志 | 多处 |
| `struct EXT_CMD_TXCMD_DBG_CTRL` | 结构体 | TXCMD 调试命令控制块 | 多处（闭源头文件） |
| `struct TXCMD_DBG_CMD_STATUS` | 结构体 | TXCMD 调试状态 | 多处 |
| `struct TXCMD_SXN_GLOBAL` | 结构体 | SXN 全局控制 | L595 |
| `struct TXCMD_SXN_PROTECT` | 结构体 | SXN 保护控制 | L644 |
| `struct TXCMD_RU_INFO` | 结构体 | RU 信息 | L697 |
| `struct TXCMD_SXN_TX_DATA` | 结构体 | SXN TX 数据 | L745 |
| `struct TXCMD_SXN_TRIG_DATA` | 结构体 | SXN 触发数据 | L929 |
| `struct TXCMD_USER_INFO` | 结构体 | 用户信息 | L841 |
| `struct TXCMD_USER_ACK_INFO` | 结构体 | 用户 ACK 信息 | L1032 |
| `struct TXCMD_TXD` | 结构体 | TX 描述符 | L1095 |
| `struct TF_BASIC` | 结构体 | TF 基本控制 | L1133 |
| `struct TF_BASIC_USER` | 结构体 | TF 基本用户控制 | L1171 |
| `struct TXCMD_SXN_SW_FID` | 结构体 | SW FID | (show_sw_fid) |
| `union txcmd_sxn_all` | 联合体 | SXN 所有结构体的union | L1248 |
| `struct cmd_msg` | 结构体 | Andes 命令消息 | L219 |
| `struct _CMD_ATTRIBUTE` | 结构体 | 命令属性 | L220 |
| `HOST2N9` | 常量 | MCU 目标：Host→N9 | L270 |
| `EXT_CID` | 常量 | 扩展命令 ID 类型 | L271 |
| `EXT_CMD_ID_TXCMD_CTRL` | 常量 | TXCMD 控制扩展命令 ID | L272 |
| `INIT_CMD_SET_AND_RETRY` | 常量 | 设置命令（无响应） | L244 |
| `INIT_CMD_QUERY_AND_WAIT_RSP` | 常量 | 查询命令（等待响应） | L258 |
| `RTMP_ADAPTER` | 结构体 | 驱动适配器 | 全部函数参数 |
| `STATUS_SUCCESS` / `STATUS_UNSUCCESSFUL` | 常量 | 返回状态 | 多处 |
| `NDIS_STATUS_SUCCESS` / `NDIS_STATUS_INVALID_DATA` | 常量 | NDIS 返回状态 | 多处 |

### 5.3 有源码关键路径

```
[开源边界]                              [有源码: SDK / MCU]
                                        
he_cfg.c:                               MTK SDK (mt_wifi):
  set_txcmd_*()                           
    ↓                                              ↓
  send_cmd_msg()  ───────────────→  AndesAllocCmdMsg()
                                    AndesInitCmdMsg()
                                    AndesAppendCmdMsg()
                                    AndesSendCmdMsg()
                                          ↓
                                      MCU Firmware (N9 core)
                                          ↓  (硬件执行)
                                      HW TxCmd Engine

op_class.c:                             MTK SDK (mt_wifi):
  get_reg_table_by_country()
    ↓                                              ↓
  GetCountryRegionFromCountryCode()  ──→  [闭源国家码→区域映射]
                                        
  ChannelPreferredSanity()                        ↓
    ↓                                              ↓
  hc_get_channel_ctrl()  ────────────→  [闭源信道管理]
  RadarChannelCheck()   ────────────→  [闭源雷达检测]
  IsValidChannel()      ────────────→  [闭源信道验证]
```

---

## 6. 汇总表

### 6.1 文件基本统计

| 指标 | op_class.c | he_cfg.c |
|------|-----------|---------|
| 总行数 | 3061 | 1871 |
| 数据表行数 | ~514 (17%) | 0 |
| 函数代码行数 | ~2547 (83%) | ~1821 (97%) |
| 条件编译标签数 | 35+ | 3 |
| 内部函数数 | 22 | 32 |
| 闭源符号引用数 | 30+ | 40+ |
| 直接MCU命令发送函数 | 0 | 2 (send_cmd_msg / UniCmdSendTxCmdDbg) |

### 6.2 函数汇总

#### op_class.c 函数清单

| 函数 | 行号 | 行数 | 访问量 | 说明 |
|------|------|------|--------|------|
| `is_channel_in_channelset` | L659 | 14 | 高 | channel set 包含性检查 |
| `get_channel_set_num` | L674 | 12 | 中 | channel set 元素计数 |
| `get_reg_table_by_country` | L687 | 112 | **极高** | 核心调度器：15表选择 |
| `get_reg_class_tab_by_reg_class` | L800 | 73 | 高 | reg_class → entry |
| `get_channelset_by_reg_class` | L874 | 51 | 高 | reg_class → channelset |
| `get_spacing_by_reg_class` | L926 | 32 | 中 | reg_class → spacing |
| `is_channel_in_channelset_by_reg_class` | L960 | 15 | 中 | 包装函数 |
| `get_cac_mode` | L978 | 16 | 低(#ifdef) | CAC 模式选择 |
| `wapp_CACAbandCheck_central_channel` | L1002 | 33 | 低 | CAC 中心频段检查 |
| `wapp_get_cac_cap` | L1036 | 279 | 低 | CAC 能力填充 |
| `get_regulatory_class` | L1317 | 213 | **极高** | Channel→Op Class 主路径 |
| `get_operating_class_list` | L1531 | 11 | 中 | 固定支持列表 |
| `get_regulatory_class_for_newCh` | L1543 | 237 | 高 | NewCh→Op Class |
| `Show_ChannelSet_Proc` | L1781 | 185 | 低(调试) | 调试 proc 接口 |
| `Set_Reg_Domain_Proc` | L1967 | 9 | 低(调试) | reg_domain 切换 |
| `get_reg_class_list_for_6g` | L1977 | 25 | 中 | 6G reg class 列表 |
| `ChannelPreferredSanity_160M` | L2004 | 50 | 中(#ifdef) | 160MHz信道可用性 |
| `ChannelPreferredSanity_80M` | L2055 | 31 | 中(#ifdef) | 80MHz信道可用性 |
| `ChannelPreferredSanity6g` | L2087 | 52 | 中(#ifdef) | 6G信道可用性 |
| `ChannelPreferredSanity` | L2141 | 62 | **极高** | 信道可用性主函数 |
| `map_set_op_class_info_6g` | L2205 | 130 | 中(#ifdef) | MAP 6G op class 构建 |
| `get_max_prio_channel_list` | L2337 | 29 | 低(#ifdef) | 最大优先信道 |
| `is_40M_bw_disable` | L2367 | 18 | 低(#ifdef) | 40MHz禁用检测 |
| `map_set_op_class_info` (VENDOR) | L2387 | 368 | 低(#ifdef) | MAP op class 构建（含优先） |
| `map_set_op_class_info` (basic) | L2756 | 271 | 低(#ifdef) | MAP op class 构建（基础） |
| `is_ru26_disable_channel` | L3032 | 27 | 低(#ifdef) | RU26 禁用检测 |

#### he_cfg.c 函数清单

| 函数 | 行号 | 行数 | 说明 |
|------|------|------|------|
| `display_sxn_all` | L54 | 11 | SXN 全部显示 |
| `display_dbg_status` | L66 | 18 | 调试状态显示 |
| `UniEventDisplaySxnAll` | L86 | 10 | UniEvent 版 SXN 显示 |
| `UniEventDisplayDbgStatus` | L97 | 15 | UniEvent 版状态显示 |
| `eventExtCmdTxcmdShow` | L115 | 51 | MCU 响应回调显示 |
| `UniEventTxCmdShow` | L168 | 47 | UniEvent 版回调显示 |
| `send_cmd_msg` | L216 | 72 | **核心发送函数** |
| `UniCmdSendTxCmdDbg` | L290 | 61 | UniEvent 版发送 |
| `set_txcmd_entry_idx` | L352 | 17 | entry index 设置 |
| `set_txcmd_dbg_enable` | L370 | 37 | 调试启用 |
| `set_txcmd_dbg_clear` | L408 | 31 | 调试清除 |
| `set_txcmd_dbg_muru_algo_disable` | L440 | 36 | MU-RU 算法禁用 |
| `set_txcmd_dbg_ra_algo_enable` | L477 | 36 | RA 算法启用 |
| `set_txcmd_dbg_dl_ul_tp` | L514 | 36 | DL/UL 吞吐量设置 |
| `set_txcmd_dbg_send_trig` | L551 | 36 | Trigger 发送设置 |
| `set_txcmd_sxn_global` | L588 | 48 | SXN Global 设置 |
| `set_txcmd_sxn_protect` | L637 | 52 | SXN Protect 设置 |
| `set_txcmd_sxn_protect_ruinfo` | L690 | 47 | SXN Protect RU Info |
| `set_txcmd_sxn_txdata` | L738 | 47 | SXN TX Data |
| `set_txcmd_sxn_txdata_rualloc` | L786 | 47 | SXN TX Data RU Alloc |
| `set_txcmd_sxn_txdata_userinfo` | L834 | 87 | SXN TX Data User Info |
| `set_txcmd_sxn_trigdata` | L922 | 54 | SXN Trig Data |
| `set_txcmd_sxn_trigdata_rualloc` | L977 | 47 | SXN Trig Data RU Alloc |
| `set_txcmd_sxn_trigdata_user_ackinfo` | L1025 | 62 | SXN Trig Data User ACK |
| `set_txcmd_tf_txd` | L1088 | 37 | TF TXD 设置 |
| `set_txcmd_tf_basic` | L1126 | 37 | TF Basic 设置 |
| `set_txcmd_tf_basic_user` | L1164 | 52 | TF Basic User 设置 |
| `set_dw_usage` | L1217 | 23 | DW 使用帮助 |
| `set_txcmd_sxn_dw` | L1241 | 133 | **通用 SXN DW 设值** |
| `set_txcmd_sxn_user_dw` | L1375 | 179 | **通用 SXN User DW 设值** |
| `show_txcmd_dbg_status` | L1555 | 27 | 查询调试状态 |
| `show_txcmd_sxn_global` | L1583 | 35 | 查询 SXN Global |
| `show_txcmd_sxn_protect` | L1619 | 35 | 查询 SXN Protect |
| `show_txcmd_sxn_txdata` | L1655 | 35 | 查询 SXN TX Data |
| `show_txcmd_sxn_trigdata` | L1691 | 35 | 查询 SXN Trig Data |
| `show_txcmd_sw_fid` | L1727 | 35 | 查询 SW FID |
| `show_txcmd_sw_fid_txd` | L1763 | 35 | 查询 SW FID TXD |
| `show_txcmd_tf_txd` | L1799 | 35 | 查询 TF TXD |
| `show_txcmd_tf_basic` | L1835 | 35 | 查询 TF Basic |

### 6.3 条件编译覆盖统计

| 宏 | op_class.c | he_cfg.c | 总出现次数 |
|-----|-----------|---------|-----------|
| `DOT11_N_SUPPORT` | 1 | 0 | 1 |
| `DOT11_VHT_AC` | 9 | 0 | 9 |
| `DOT11_HE_AX` | 12 | 0 | 12 |
| `DOT11_EHT_BE` | 13 | 0 | 13 |
| `DFS_CAC_R2` | 1 | 0 | 1 |
| `CONFIG_MAP_SUPPORT` | 1 | 0 | 1 |
| `MAP_6E_SUPPORT` | 2 | 0 | 2 |
| `MAP_VENDOR_SUPPORT` | 11 | 0 | 11 |
| `MAP_R2` | 1 | 0 | 1 |
| `IAP_VENDOR1_FEATURE_SUPPORT` | 1 | 0 | 1 |
| `CFG_SUPPORT_FALCON_TXCMD_DBG` | 0 | 1 | 1 |
| `WIFI_UNIFIED_COMMAND` | 0 | 3 | 3 |
| `CFG_BIG_ENDIAN` | 0 | 1 | 1 |

### 6.4 调用频率评估（推测）

| 调用路径 | 频率 | 触发条件 |
|---------|------|---------|
| `get_reg_table_by_country()` | 每次信道/带宽变化 | 被所有 reg class 函数调用 |
| `get_regulatory_class()` | 信道选择/切换 | 每次 ACS 或手动设信道 |
| `get_channelset_by_reg_class()` | MAP/DFS/CAC | 信道列表构建 |
| `ChannelPreferredSanity()` | MAP/DFS/CAC | 每个信道验证 |
| `send_cmd_msg()` | 每次 TXCMD 调试命令 | 仅调试时 |
| `set_txcmd_sxn_dw()` | 调试/ATE 测试 | 低频率调试操作 |
| `wapp_get_cac_cap()` | DFS 初始化/重启 | DFS 启动时 |

---

## 附录：关键数据结构布局

### REG_CLASS (11N)
```
offset 0: UCHAR reg_class
offset 1: UCHAR global_class
offset 2: START_FREQ start_freq  (enum, 4 bytes)
offset 6: UCHAR spacing
offset 7: UCHAR channel_set[16]
offset 23: BEHAVIOR_LIMITS_SET behavior_limit_set (4 bytes)
Total: ~27 bytes
```

### REG_CLASS_VHT (11AC)
```
offset 0: UCHAR reg_class
offset 1: UCHAR global_class
offset 2: START_FREQ start_freq  (4 bytes)
offset 6: UCHAR spacing
offset 7: UCHAR channel_set[16]
offset 23: UCHAR center_freq[16]
offset 39: BEHAVIOR_LIMITS_SET behavior_limit_set (4 bytes)
Total: ~43 bytes
```

### REG_CLASS_HE_EHT (11AX/BE)
```
offset 0: UCHAR reg_class
offset 1: UCHAR global_class
offset 2: START_FREQ start_freq  (4 bytes)
offset 6: UCHAR spacing
offset 7: UCHAR channel_set[60]
offset 67: UCHAR center_freq[60]
offset 127: BEHAVIOR_LIMITS_SET behavior_limit_set (4 bytes)
Total: ~131 bytes
```

### EXT_CMD_TXCMD_DBG_CTRL
```
UINT8 cmd_id
UINT8 index
UINT8 txcmd_entry_idx
UINT16 data_len
UINT8 data[]   ← 结构体后的变长数据
```
> 具体定义在闭源头文件中，此处为逆向推断的布局。

---

*追溯完成。op_class.c 3061行 + he_cfg.c 1871行 = 4932行全部读取覆盖。*
