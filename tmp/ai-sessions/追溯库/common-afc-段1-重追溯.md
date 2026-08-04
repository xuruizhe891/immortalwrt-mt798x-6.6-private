# common/afc.c 段1（第1-2224行）全链追溯报告

> **追溯范围**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/afc.c` 第1-2224行
> **配置守卫**：`#ifdef CONFIG_6G_AFC_SUPPORT`（第24行～文件尾）
> **编译条件**：需 `.config` 中定义 `CONFIG_6G_AFC_SUPPORT` 才编译
> **有源码**：本模块未使用 `EXPORT_SYMBOL`，边界为 RTMP OS 抽象层 + 内核 API
> **日期**：2026-07-11

---

## 一、文件结构总览

```
段1（1-2224行）包含：
├── 宏定义（24-176行）
│   ├── 功率表路径/AFC通道常量
│   ├── UNII-5/6/7 各带宽的行列索引常量
│   ├── RU偏移常量
│   ├── 状态机检查宏（IS_AFC_*）
│   └── 最大值常量（AFC_MAX_PSD/EIRP等）
├── 类型定义（180-232行）
│   ├── enum AFC_BW（180-188）
│   ├── enum AFC_SET_PARAM_REF（190-203）
│   ├── enum AFC_TEST_MODE_TYPE（205-212）
│   ├── 全局数组 max_afc_chan_idx（214-221）
│   ├── 全局变量 g_afc_channel_pwr / g_afc_Freq_range_tbl / g_afc_opclass_skip_channel（224-226）
│   └── struct afc_channel_switch_params + _afc_switch_chan_params（227-234）
├── 局部函数前向声明（242-246行）
├── afc_table 算子私有函数（252-1158行）
├── afc_update_pwr_limit_table（1160-1245行）
├── afc_cmd_set_eirp_from_index（1247-1331行）
├── afc_cmd_set_psd_from_index（1333-1367行）
├── afc_cmd_set_afc_params 配置命令（1369-1648行）
├── afc_show_afc_params / afc_cmd_show_afc_params（1650-1760行）
├── afc_cmd_show_skip_channel（1762-1798行）
├── afc_save_switch_channel_params（1800-1835行）
├── afc_set_beacon_bw（1837-1871行）
├── set_afc_event（1873-1902行）
├── set_afc_device_type（1904-1925行）
├── set_afc_spectrum_type（1926-1933行）
├── set_afc_freq_range（1935-1969行）
├── set_afc_op_class131～137（1971-2191行）
├── afc_get_psd（2193-2222行）
└── afc_get_6g_wdev（2224行开始）
```

---

## 二、关键结构体字段路径追溯

### 2.1 `struct _RTMP_ADAPTER` 相关字段

| 字段路径 | 定义位置 | 用于位置 |
|---|---|---|
| `pAd->afc_ctrl` | `include/rtmp.h:7653` (struct AFC_CTRL) | 全局 |
| `pAd->afc_ctrl.AfcStateMachine.CurrState` | `include/afc.h:313-314` (STATE_MACHINE) | L1379, L1656, L1739, L1770, L1877 |
| `pAd->afc_ctrl.u1FlagEirp20` | `include/afc.h:320` | L489, L685-704, L716-752 |
| `pAd->afc_response_data` | `include/rtmp.h:7654` (struct AFC_RESPONSE_DATA) | L291-310 |
| `pAd->afc_response_data.afc_txpwr_info[]` | `include/afc.h:307` (struct AFC_TX_PWR_INFO) | L291, L476-668, L862-891 |
| `pAd->afc_response_data.expiry_time` | `include/afc.h:308` | L1505, L1705 |
| `pAd->afc_response_data.response_code` | `include/afc.h:309` | L1175, L1514, L1629, L1708, L3960 |
| `pAd->CommonCfg.AfcSpectrumType` | 在 `rtmp.h` | L475, L516, L574, L1928 |
| `pAd->CommonCfg.AfcDeviceType` | 在 `rtmp.h` | L1655, L1920, L3918, L3965 |
| `pAd->CommonCfg.CountryFlag` | 在 `rtmp.h` | L774, L792-793, L810-811, L828-829, L846-847, L872, L973 |
| `pAd->ApCfg.AutoChannelSkipListNum6G` | 在 `rtmp.h` | L899 |
| `pAd->ApCfg.AutoChannelSkipList6G[]` | 在 `rtmp.h` | L900 |
| `pAd->ApCfg.MBSSID[].wdev` | 在 `rtmp.h` | L1847, L2230, L3954 |
| `pAd->ApCfg.BssidNum` | 在 `rtmp.h` | L2229 |
| `pAd->OS_Cookie` (POS_COOKIE) | `include/rtmp.h` | L1372, L1734 |

### 2.2 `struct AFC_CTRL`（afc.h:312-321）

```c
struct AFC_CTRL {
    STATE_MACHINE_FUNC AfcFunc[AFC_FUNC_SIZE];  // 状态机函数表
    STATE_MACHINE AfcStateMachine;               // 状态机
    UCHAR AfcAutoChannelSkipListNum6G;           // 6G拒绝信道计数
    UCHAR AfcAutoChannelSkipList6G[...];         // 6G拒绝信道列表
    BOOLEAN bAfcBeaconInit;
    BOOLEAN bAfcTimer;
    UINT8 u1AfcTimeCnt;
    UINT8 u1FlagEirp20;                          // EIRP标志
};
```

### 2.3 `struct AFC_TX_PWR_INFO`（afc.h:297-304）

```c
struct AFC_TX_PWR_INFO {
    INT8 max_psd_bw20[MAX_20MHZ_CHANNEL_IN_6G_UNII5];   // 24
    INT8 max_eirp_bw20[MAX_20MHZ_CHANNEL_IN_6G_UNII5];   // 24
    INT8 max_eirp_bw40[MAX_40MHZ_CHANNEL_IN_6G_UNII5];   // 12
    INT8 max_eirp_bw80[MAX_80MHZ_CHANNEL_IN_6G_UNII5];   // 6
    INT8 max_eirp_bw160[MAX_160MHZ_CHANNEL_IN_6G_UNII5]; // 3
    INT8 max_eirp_bw320[MAX_320MHZ_CHANNEL_IN_6G_UNII5]; // 2
};
```

### 2.4 `struct freq_oper`（include/common/mgmt/be_export.h:42-58）

```c
struct freq_oper {
    UCHAR ch_band, ht_bw, vht_bw, bw, ext_cha, prim_ch;
    UCHAR cen_ch_1, cen_ch_2, rx_stream, ap_bw, ap_cen_ch;
#ifdef DOT11_EHT_BE
    UCHAR eht_bw, eht_cen_ch;
#endif
};
```

### 2.5 `struct afcSkipChannelOpClass`（afc.h:272-282）

```c
struct afcSkipChannelOpClass {
    UINT8 OPClassEnable[AFC_OP_CLASS_NUM];          // 7个OP Class启用标志
    UINT8 OPClassNumOfChannel[AFC_OP_CLASS_NUM];    // 各Class信道计数
    UINT8 OPClass131[59];  // 各Class的信道列表
    UINT8 OPClass132[29];
    // ... 各Class信道数组
};
```

---

## 三、调用链详细追溯

### 链1：`afc_get_num20MHz_in_bw`（第252-285行）

**源码位置**：`common/afc.c:252`
**属性**：`static` 局部函数

**入口** → `afc_bw`（UINT_8）
- 边界检查：`afc_bw > AFC_TXPWR_TBL_BW320` → return 0（第256-257行）
- switch-case 按带宽返回 20MHz 子载波数量常量
  - `AFC_TXPWR_TBL_BW20` → `AFC_NUM_20MHZ_IN_20MHZ`（=1）
  - `AFC_TXPWR_TBL_BW40` → `AFC_NUM_20MHZ_IN_40MHZ`（=2）
  - `AFC_TXPWR_TBL_BW80` → `AFC_NUM_20MHZ_IN_80MHZ`（=4）
  - `AFC_TXPWR_TBL_BW160` → `AFC_NUM_20MHZ_IN_160MHZ`（=8）
  - `AFC_TXPWR_TBL_BW320` → `AFC_NUM_20MHZ_IN_320MHZ`（=16）
  - `default` → break，`num20` 保持 0

**返回值**：`UINT_8 num20`
**异常路径**：入参 > AFC_TXPWR_TBL_BW320 返回 0（静默）
**被调用位置**：
1. `afc_table_check_min_txpwr` 第938行
2. `afc_table_assign_txpwr_by_index` 第960行

---

### 链2：`afc_get_eirp_val_per_bw`（第287-318行）

**源码位置**：`common/afc.c:287`
**属性**：`static VOID`

**入口** → `pAd, subband, afc_bw, **eirp`
- 获取 `pwr_info = &pAd->afc_response_data.afc_txpwr_info[subband]`
- switch-case 按 `afc_bw` 取值：
  - `AFC_TXPWR_TBL_BW20` → `pwr_info->max_eirp_bw20`
  - `AFC_TXPWR_TBL_BW40` → `pwr_info->max_eirp_bw40`
  - `AFC_TXPWR_TBL_BW80` → `pwr_info->max_eirp_bw80`
  - `AFC_TXPWR_TBL_BW160` → `pwr_info->max_eirp_bw160`
  - `AFC_TXPWR_TBL_BW320` → `pwr_info->max_eirp_bw320`
  - `default` → break（`*eirp` 不赋值，指向未定义 → **返回值未初始化风险**）

**异常路径**：default 分支不写 `*eirp`，调用者可能使用未初始化指针→**静默错误 L981**
**被调用位置**：`afc_table_update_txpwr_with_eirp` 第981行

---

### 链3：`afc_table_get_offset_params`（第320-398行）

**源码位置**：`common/afc.c:320`
**属性**：`static VOID`

**入口** → `subband, afc_bw, *row_offset, *psd_max, *bw_offset`

按 `afc_bw` 和 `subband` 组合选择对应的行列偏移、PSD最大值和带宽偏移。

**switch-case 树**（5个带宽 × 2-3个子带）：
- `AFC_TXPWR_TBL_BW20/40/80/160` → 3个子带全分支
- `AFC_TXPWR_TBL_BW320` → 只有 UNII-5 和 UNII-6 分支（UNII-7 无，通过）
  - **有条件声明无定义**：`AFC_UNII_7_320MHZ_*` 宏未定义
- `default` → 不写任何输出参数→**静默错误**

**异常路径**：
- `BAND_6G_UNII_7 + AFC_TXPWR_TBL_BW320` → 落入 `if (subband == BAND_6G_UNII_6)` 的 else 也走不到→进入 `default` 不赋值→**调用者 `afc_table_update_txpwr_with_eirp` L984 处 `break` 跳出，但 `afc_table_update_unallowed_afc_channels` L1062 中 PsdMax 为 0，循环不执行**

**被调用位置**：
1. `afc_table_update_txpwr_with_eirp` 第980行
2. `afc_table_update_unallowed_afc_channels` 第1060行

---

### 链4：`afc_table_get_ru_txpwr_offset`（第400-454行）

**源码位置**：`common/afc.c:400`
**属性**：`static INT8`

**入口** → `ColIndex`

switch-case 按 RU 类型返回偏移值（参见宏定义 L140-159）：
- RU26~132 → 基于20MHz
- RU726 → 基于80MHz
- RU1480~1772 → 基于160MHz
- RU2476~3472 → 基于320MHz
- `default` → offset=0

**关键变量**：`INT8 offset` 初始化为0
**异常路径**：default 分支返回 0（静默，可能影响 RU 功率计算精度）
**被调用位置**：
1. `afc_table_update_ru_txpwr` 第1010行/第1021行/第1031行/第1042行

---

### 链5：`afc_check_non_overlap_channel_freq`（第456-467行）

**源码位置**：`common/afc.c:456`
**属性**：`static UINT8`

**入口** → `pwr_info, PsdIndex`

判断逻辑：
- `max_psd_bw20[PsdIndex] != 127` 且 `max_eirp_bw20[PsdIndex] == 127` → TRUE（只有 PSD 没有 EIRP）
- `max_psd_bw20[PsdIndex] == 127` 且 `max_eirp_bw20[PsdIndex] != 127` → TRUE（只有 EIRP 没有 PSD）
- 其他 → FALSE

**异常路径**：若两者均为 127（无效）或均有效，返回 FALSE
**被调用位置**：
1. `afc_fill_void_params` 第492/500/508/578/612/643行
2. `afc_check_params_valid_channels` 不使用此函数（直接比较）

---

### 链6：`afc_fill_void_params`（第469-670行）

**源码位置**：`common/afc.c:469`
**属性**：`static VOID`

**入口** → `pAd`

**逻辑流程**（3种频谱类型）：

1. **`AFC_SPEC_OP_CLASS_ONLY`**（L475-514）
   - 仅用 PSD：将 UNII-5/6/7 所有 20MHz PSD 设为 `AFC_MAX_PSD`（46）
   - 若 `u1FlagEirp20 == TRUE`：对非重叠信道用 `max_psd + 26` 补 EIRP

2. **`AFC_SPEC_FREQ_ONLY`**（L516-572）
   - 仅用 EIRP：将 UNII-5/6/7 所有带宽 EIRP 设为 `AFC_MAX_EIRP`（72）
   - 注意：L568-572 对 UNII-7 只循环到 160MHz（缺少 320MHz 的 EIRP 设置→**可能有遗漏？**）

3. **`AFC_SPEC_OP_CLASS_THEN_FREQ`**（L574-669）
   - UNII-5/6/7 分别处理非重叠信道
   - 若 PSD 有效 → EIRP = PSD + 26（`AFC_TXPWR_20MHZ_DELTA_PSD`）
   - 若 PSD 无效但 EIRP 有效 → PSD = EIRP - 26
   - 当 `IsEirpUpdate` 为 TRUE 时，级联填充40/80/160/320MHz的EIRP：
     - EIRP_40 = EIRP_20 + 6
     - EIRP_80 = EIRP_40 + 6
     - EIRP_160 = EIRP_80 + 6
     - EIRP_320 = EIRP_160 + 6

**返回值**：VOID（所有分支都修改 `pAd->afc_response_data`）
**异常路径**：`AfcSpectrumType` 不匹配任何 if → 函数无操作（静默）

**被调用位置**：不在段1中被调用；从段2入口进入（相关函数参考）

---

### 链7：`afc_check_params_valid_channels`（第673-758行）

**源码位置**：`common/afc.c:673`
**属性**：`static UINT8`

**入口** → `pAd`

检查 UNII-5/6/7 各带宽是否有有效值：
- 对每个子带检查 20MHz PSD/EIRP、40/80/160/320MHz EIRP
- 若发现有效值（`< AFC_TXPWR_VAL_INVALID`）→ 返回 TRUE
- 对 40/80/160/320MHz 有效时设置 `pAd->afc_ctrl.u1FlagEirp20 = TRUE`

**返回值**：TRUE（有有效参数） / FALSE（全无效）
**异常路径**：无显式异常路径
**被调用位置**：不在段1中调用，在段2中被调用（函数指针注册相关）

---

### 链8：`afc_table_update_non_afc_channels`（第760-854行）

**源码位置**：`common/afc.c:760`
**属性**：`static VOID`

**入口** → `pAd`

将非 AFC 信道标记为 `NON_AFC_CHANNEL`（=126）：
- 对 BW20/40/80/160/320 分别遍历 `AFC_6G_PWR_LIMIT_TBL_ROW`（=59）行
- 计算 `Index1 = RowIndex * 4 + 1`
- 跳过在 UNII-5/UNII-7 范围内的信道
- 若 `CountryFlag == CANADA_COUNTRY`，还跳过 UNII-6 范围
- 不在上述范围内的 → `g_afc_channel_pwr[BW][RowIndex] = NON_AFC_CHANNEL`

**条件编译分支**：
- `CANADA_COUNTRY = 6`：加拿大国家码时保留 UNII-6
- 其他国家：UNII-6 信道也被标记为 NON_AFC

**关键变量**：全局数组 `g_afc_channel_pwr[16][59]`（第224行）
**被调用位置**：`afc_table_update_tx_pwr_limits` 第1123行

---

### 链9：`afc_table_update_bw20_txpwr_with_psd`（第856-904行）

**源码位置**：`common/afc.c:856`
**属性**：`static VOID`

**入口** → `pAd`

1. **UNII-5 PSD 转 EIRP**（L862-870）：将 PSD 值 + 26 写入 `g_afc_channel_pwr[BW20]`
2. **UNII-6（加拿大专用）**（L872-881）：同上，`CountryFlag == CANADA_COUNTRY` 时才执行
3. **UNII-7**（L883-891）：同上
4. **跳过列去除**（L896-903）：对 `AutoChannelSkipList6G` 中列出的信道标记为 `AFC_TXPWR_VAL_INVALID`

**外部函数调用**：
- `afc_table_txpwr_print(pAd)` → 第894行（打印调试信息）

**被调用位置**：`afc_table_update_txpwr_with_psd` 第910行

---

### 链10：`afc_table_update_txpwr_with_psd`（第906-927行）

**源码位置**：`common/afc.c:906`
**属性**：`static VOID`

**入口** → `pAd`

1. 调用 `afc_table_update_bw20_txpwr_with_psd(pAd)`（L910）
2. 调用 `afc_table_txpwr_print(pAd)` 打印调试（L913）
3. 对 BW40/80/160/320 逐行计算（L915-925）：
   - 跳过 `NON_AFC_CHANNEL` 行
   - 若 BW20 行有效 → `g_afc_channel_pwr[Col][Row] = g_afc_channel_pwr[BW20][Row] + (6 * ColIndex)`
   - 否则 → 赋值为 `AFC_TXPWR_VAL_INVALID`

**关键计算**：`AFC_TXPWR_DOUBLE_IN_DB = 6`，乘 `ColIndex`（BW40=1, BW80=2, BW160=3, BW320=4）+6dB/倍频

**异常路径**：无 goto；循环不执行任何复杂检查
**被调用位置**：`afc_table_update_tx_pwr_limits` 第1130行

---

### 链11：`afc_table_check_min_txpwr`（第929-950行）

**源码位置**：`common/afc.c:929`
**属性**：`static INT8`

**入口** → `start_index, afc_bw, uniband`

1. 边界检查：`afc_bw > AFC_TXPWR_TBL_BW320` → 返回 `AFC_TXPWR_VAL_INVALID`（L935-936）
2. `MaxIndex = start_index + afc_get_num20MHz_in_bw(afc_bw) - 1`
3. 遍历 `start_index` 到 `MaxIndex`：
   - 若 `g_afc_channel_pwr[afc_bw][RowIndex] == AFC_TXPWR_VAL_INVALID` → `min_txpwr = 127; break`
   - 否则 `min_txpwr = min(min_txpwr, g_afc_channel_pwr[afc_bw][RowIndex])`

**返回值**：找到的最小有效值，或 `AFC_TXPWR_VAL_INVALID`（127）
**异常路径**：若 `start_index` 超出 `afc_get_num20MHz_in_bw` 返回0的范围，`MaxIndex = start_index - 1`，for循环不进入，返回 `AFC_TXPWR_VAL_INVALID`
**被调用位置**：
1. `afc_table_update_txpwr_with_eirp` 第990行
2. `afc_table_update_unallowed_afc_channels` 第1064/1066行

---

### 链12：`afc_table_assign_txpwr_by_index`（第952-964行）

**源码位置**：`common/afc.c:952`
**属性**：`static VOID`

**入口** → `pAd, start_index, afc_bw, txpwr`

1. 边界检查：`afc_bw > AFC_TXPWR_TBL_BW320` → return
2. `MaxIndex = start_index + afc_get_num20MHz_in_bw(afc_bw) - 1`
3. 遍历赋值：`g_afc_channel_pwr[afc_bw][RowIndex] = txpwr`

**被调用位置**：
1. `afc_table_update_txpwr_with_eirp` 第997行
2. `afc_table_update_unallowed_afc_channels` 第1070行

---

### 链13：`afc_table_update_txpwr_with_eirp`（第966-1001行）

**源码位置**：`common/afc.c:966`
**属性**：`static VOID`

**入口** → `pAd`

1. 三层循环：`subband` × `BwIndex` × `PsdIndex`
2. 对每个子带+带宽组合：
   - 调用 `afc_table_get_offset_params` 获取 `RowOffset, PsdMax, BwOffset`
   - 调用 `afc_get_eirp_val_per_bw` 获取 eirp 指针
   - UNII-7 + BW320 → break（该组合不存在）
   - 对每个 PSD 索引：
     - BW320 + PsdIndex==1 → `BwOffset >>= 1`（半偏移）
     - `RowIndex = PsdIndex * BwOffset + RowOffset`
     - `txpwr = afc_table_check_min_txpwr(RowIndex, BwIndex, subband)`
     - 若 `txpwr != INVALID && eirp[PsdIndex] != INVALID` → `txpwr = min(txpwr, eirp[PsdIndex])`
     - 否则 → `txpwr = AFC_TXPWR_VAL_INVALID`
     - `afc_table_assign_txpwr_by_index(pAd, RowIndex, BwIndex, txpwr)`

**异常路径**：
- `afc_get_eirp_val_per_bw` 的 default 分支不初始化 `*eirp`（L316），导致 `*(eirp + PsdIndex)` 读未初始化指针→**静默错误**（边界：afc_bw 超出有效范围）
- UNII-6 + 非加拿大国家码 → `subband` 从 UNII-5 直接跳到 UNII-7（L973-974）

**被调用位置**：`afc_table_update_tx_pwr_limits` 第1137行

---

### 链14：`afc_table_update_ru_txpwr`（第1003-1051行）

**源码位置**：`common/afc.c:1003`
**属性**：`static VOID`

**入口** → `pAd`

1. RU26~RU132（4个）：`txpwr = g_afc_channel_pwr[BW20][Row] - offset`（L1009-1017）
2. RU726：基于 BW80（L1020-1027）
3. RU1480~RU1772：基于 BW160（L1030-1038）
4. RU2476~RU3472：基于 BW320（L1041-1049）

每个 RU 类型调用 `afc_table_get_ru_txpwr_offset` 获取偏移。

**被调用位置**：`afc_table_update_tx_pwr_limits` 第1146行

---

### 链15：`afc_table_update_unallowed_afc_channels`（第1053-1074行）

**源码位置**：`common/afc.c:1053`
**属性**：`static VOID`

**入口** → `pAd`

1. 子带循环 × 带宽循环（BW40~BW320）
2. 对每个组合：
   - `afc_table_get_offset_params` 获取偏移参数
   - 对每个 PSD 索引：
     - 检查低一半带宽的 min_txpwr
     - 检查高一半带宽的 min_txpwr
     - 若任一无效 → `afc_table_assign_txpwr_by_index(RowIndex, BwIndex, AFC_TXPWR_VAL_INVALID)`

**异常路径**：`afc_table_get_offset_params` 对 BW320+UNII-7 不赋值→ PsdMax=0，循环跳过
**被调用位置**：`afc_table_update_tx_pwr_limits` 第1153行

---

### 链16：`afc_table_txpwr_print`（第1076-1114行）

**源码位置**：`common/afc.c:1076`
**属性**：`static VOID`

仅调试打印函数，遍历 59 行 × 16 列打印 `g_afc_channel_pwr` 表。

**被调用位置**：
1. `afc_table_update_bw20_txpwr_with_psd` 第894行
2. `afc_table_update_txpwr_with_psd` 第913行
3. `afc_table_update_tx_pwr_limits` 第1127/1134/1141/1150/1157行

---

### 链17：`afc_table_update_tx_pwr_limits`（第1116-1158行）

**源码位置**：`common/afc.c:1116`
**属性**：`static VOID`

**入口** → `pAd`

**7步功率表管线**（核心流程）：
1. `memset` 清零 `g_afc_channel_pwr`
2. `afc_table_update_non_afc_channels` 标记非AFC信道
3. `afc_table_update_txpwr_with_psd` 按PSD更新（含skip channel处理）
4. `afc_table_update_txpwr_with_eirp` 按EIRP取最小并分配
5. `afc_table_update_ru_txpwr` 更新RU功率
6. `afc_table_update_unallowed_afc_channels` 标记不可用信道
7. 每步间 `afc_table_txpwr_print` 打印调试

**被调用位置**：`afc_update_pwr_limit_table` 第1217行

---

### 链18：`afc_update_pwr_limit_table`（第1160-1245行）

**源码位置**：`common/afc.c:1160`
**属性**：`static void`

**入口** → `pAd`

1. **检查响应码**：`pAd->afc_response_data.response_code` 非0 → 返回（L1175-1180）
2. **打开文件**（L1182-1197）：
   - 路径：`/etc/wireless/mediatek/AFCPwrLimitTbl.dat`
   - 调用 `RtmpOSFSInfoChange(&osFSInfo, TRUE)` → OS抽象层。函数定义在 `include/rt_os_util.h:267`。实现：Ralink NDIS 封装，在 Linux 下调用 `set_fs(KERNEL_DS)`。
   - 调用 `RtmpOSFileOpen(fname, O_WRONLY|O_CREAT, 0)` → OS抽象层，定义 `include/rt_os_util.h:259`。Linux 实现调用 `filp_open`。
   - `IS_FILE_OPEN_ERR(fd)` → 宏，定义在 `os/rt_linux.h:351`：`((fd == NULL) || IS_ERR((fd)))`。若出错则恢复 FS 并返回。
3. **分配内存**（L1198-1204）：
   - `os_alloc_mem(pAd, &buf, buf_size)` → OS抽象层分配 2048 字节
   - 失败则恢复 FS 并返回
4. **写文件头**：`snprintf` 写入 "Band:6G\tBW20\tBW40..."（L1206-1216）
5. **调用 `afc_table_update_tx_pwr_limits(pAd)`**（L1217）
6. **写数据行**（L1219-1236）：逐行写入功率表
7. **`RtmpOSFileWrite(fd, buf, write_size)`** → OS抽象层（L1239）
8. **`os_free_mem(buf)`** → OS抽象层释放
9. **`RtmpOSFileClose(fd)`** → OS抽象层关闭
10. **`RtmpOSFSInfoChange(&osFSInfo, FALSE)`** 恢复 FS 许可

**外部函数/宏调用链**：
```
RtmpOSFSInfoChange    → include/rt_os_util.h:267 → Linux: set_fs()
RtmpOSFileOpen        → include/rt_os_util.h:259 → Linux: filp_open()
IS_FILE_OPEN_ERR      → os/rt_linux.h:351 → ((fd==NULL)||IS_ERR(fd))
os_alloc_mem          → OS抽象层 → Linux: kmalloc()
os_free_mem           → OS抽象层 → Linux: kfree()
snprintf              → 内核 API
memset                → 内核 API
RtmpOSFileWrite       → include/rt_os_util.h:263 → Linux: kernel_write()
RtmpOSFileClose       → include/rt_os_util.h:260 → Linux: filp_close()
```

**异常路径**：
1. `response_code != 0` → 返回（L1175-1180），外存文件不更新
2. `fname` 为 NULL（实际不可能，因为用的是常量字符串，L1184-1188）
3. 文件打开失败（L1192-1197）
4. `os_alloc_mem` 失败（L1199-1203）
5. 这三处失败都不关闭文件（因为 `os_alloc_mem` 失败时文件尚未打开或已关闭），但 L1192-1197 的路径关闭了已打开的文件。

**被调用位置**：`afc_cmd_set_afc_params` 第1600行（`paramref == AFC_CFG_PWR_LMT_TBL`）

---

### 链19：`afc_cmd_set_eirp_from_index`（第1247-1331行）

**源码位置**：`common/afc.c:1247`
**属性**：`static VOID`

**入口** → `pAd, unii, bw, index1, index2, value`

1. **边界检查**：
   - `unii >= BAND_6G_UNII_NUM` → 返回（L1258-1262）
   - `bw >= AFC_BW_NUM` → 返回（L1264-1268）
   - `index1 >= max_index` → 返回（L1272-1276）
   - `index2 >= max_index` → 截断为 `max_index - 1`（L1278-1283）
2. 按 bw 选择对应数组（BW20~BW320），若 `index2` 非0则批量赋值 index1~index2，否则单点赋值

**异常路径**：
- 边界检查全部返回但不报错给调用者
- `default` 分支无操作
- `index2 < index1` 时在调用处（L1494-1495）被清0

**被调用位置**：`afc_cmd_set_afc_params` 第1498行

---

### 链20：`afc_cmd_set_psd_from_index`（第1333-1367行）

**源码位置**：`common/afc.c:1333`
**属性**：`static VOID`

**入口** → `pAd, unii, index1, index2, value`

与 EIRP 设置类似，但只操作 `max_psd_bw20`：
1. 边界检查 `unii`
2. `max_index = max_afc_chan_idx[unii][AFC_BW_20]`
3. `index2` 越界时截断
4. 批量/单点赋值 PSD

**异常路径**：与 `afc_cmd_set_eirp_from_index` 相同
**被调用位置**：`afc_cmd_set_afc_params` 第1500行

---

### 链21：`afc_cmd_set_afc_params`（第1369-1648行）[星] 主入口

**源码位置**：`common/afc.c:1369`
**属性**：非 static，`INT afc_cmd_set_afc_params()`
**声明位置**：`include/afc.h:332`

**入口** → `pAd, arg`（参数字符串）

**前置检查**（L1379-1399）：
1. `IS_AFC_ENABLED(pAd)` 检查是否 HOLD 或 RUN 状态（L1379）
   - 否则 → `Ret = FALSE; goto error`
2. `get_wdev_by_ioctl_idx_and_iftype(pAd, pObj->ioctl_if, pObj->ioctl_if_type)` 获取 wdev
   - 声明：`include/rtmp.h:12650`（非 static）
   - 若 `wdev == NULL` → goto error（L1394）
   - 若 `WMODE_CAP_6G(wdev->PhyMode)` 为假 → goto error（L1388）
   - `WMODE_CAP_6G` 宏：`include/rtmp_def.h:305`

**命令解析**（`paramref` via `strsep`）：
- `AFC_RESET_AFC_PARAMS`（0）：`os_zero_mem` 清零 afc_response_data
- `AFC_SET_EIRP_PARAM`（1）：解析 band:bw:value:index1:index2 → `afc_cmd_set_eirp_from_index`
- `AFC_SET_PSD_PARAM`（2）：解析 band:value:index1:index2 → `afc_cmd_set_psd_from_index`
- `AFC_SET_EXPIRY_PARAM`（3）：`pAd->afc_response_data.expiry_time = arg`
- `AFC_SET_RESP_PARAM`（4）：`pAd->afc_response_data.response_code = arg`
- `AFC_UPD_CHANNEL_PARAMS`（5）：解析 bw:cen_ch_1:cen_ch_2:ext_cha:prim_ch → 更新 `_afc_switch_chan_params`
  - 进一步调用 `rf_bw_2_vht_bw()`（声名 `include/vht.h:118`）转换 BW
- `AFC_CFG_PWR_LMT_TBL`（6）：调用 `afc_update_pwr_limit_table(pAd)` → 核心功率计算+写文件
- `AFC_UPD_FW_TX_PWR`（7）：调用 `afc_update_channel_params(pAd, ifIndex)` → **到段2（第3555行）**
  - 还调用 `wlan_operate_get_ht_bw` / `wlan_operate_get_vht_bw`（声明 `include/common/mgmt/be_export.h`）
- `AFC_SET_TX_ENABLE`（8）：解析 enable → `afc_set_wdev_to_hold` / `afc_enable_tx`
- `AFC_SET_AFC_DISABLE`（9）：RUN 状态时清数据并 `afc_set_wdev_to_hold`
- `AFC_SET_LOCK`（10）：设置全局 `_afc_daemon_lock` 互斥锁

**锁机制**（L1430-1435）：
- 全局 `_afc_daemon_lock`（第236行），初始化为 TRUE
- 非 lock 命令且 `_afc_daemon_lock == TRUE` → 拒绝执行
- 不涉及内核 spinlock/mutex，只是全局变量标志

**返回值处理**：
- 全程变量 `Ret = TRUE`（初始 L1371）
- 所有错误路径 → `Ret = FALSE; goto error`
- error 标签（L1644-1647）：打印 Ret 并 return

**异常路径汇总**：
| 位置 | 条件 | 行为 |
|---|---|---|
| L1379 | AFC 未启用 | `Ret=FALSE; goto error` |
| L1388 | 非6G接口 | `Ret=FALSE; goto error` |
| L1394 | wdev 为 NULL | `Ret=FALSE; goto error` |
| L1414 | paramref 为 NULL | `Ret=FALSE; goto error` |
| L1424 | paramref 越界 | `Ret=FALSE; goto error` |
| L1430 | daemon_lock 锁定 | `Ret=FALSE; goto error` |
| L1446/L1458/L1470/L1482/... | 解析字段为 NULL | `Ret=FALSE; goto error` |

**外部函数调用清单**：
| 函数 | 定义位置 | 边界类型 |
|---|---|---|
| `get_wdev_by_ioctl_idx_and_iftype` | `include/rtmp.h:12650` | 同模块非static |
| `strsep` | 内核 lib | 内核 API |
| `os_str_toul` | `include/common/mt_os_util.h:103` | OS抽象层，Linux: `simple_strtoul` |
| `os_str_tol` | `include/common/mt_os_util.h:102` | OS抽象层，Linux: `simple_strtol` |
| `os_zero_mem` | OS抽象层 | Linux: `memset` |
| `rf_bw_2_vht_bw` | `include/vht.h:118` | 同模块非static |
| `wlan_operate_get_ht_bw` | `include/common/mgmt/be_export.h` | 同模块非static |
| `wlan_operate_get_vht_bw` | `include/common/mgmt/be_export.h` | 同模块非static |
| `afc_update_channel_params` | `afc.c:3555` | 同模块（段2） |
| `afc_set_wdev_to_hold` | `afc.c:3903`（段2末尾） | 同模块static |
| `afc_enable_tx` | `afc.c:3951`（段2末尾） | 同模块非static |
| `MTWF_DBG` | `include/common/debug.h:413` | 调试宏 |

---

### 链22：`afc_show_afc_params`（第1650-1730行）

**源码位置**：`common/afc.c:1650`
**属性**：`static INT`

**入口** → `pAd`

打印所有 AFC 参数到内核日志：
- 设备类型、状态机状态
- UNII-5/6/7 各带宽 EIRP/PSD 值
- expiry_time、response_code
- `_afc_switch_chan_params` 全部字段

**返回值**：`TRUE`（始终）
**被调用位置**：`afc_cmd_show_afc_params` 第1757行

---

### 链23：`afc_cmd_show_afc_params`（第1732-1760行）

**源码位置**：`common/afc.c:1732`
**属性**：非 static
**声明位置**：`include/afc.h:335`

**入口** → `pAd, arg`

前置检查（与 set 命令相同）→ 通过后调用 `afc_show_afc_params(pAd)` → 返回 TRUE

**异常路径**：AFC未启用/非6G/wdev NULL → 返回 FALSE

---

### 链24：`afc_cmd_show_skip_channel`（第1762-1798行）

**源码位置**：`common/afc.c:1762`
**属性**：非 static
**声明位置**：`include/afc.h:336`

**入口** → `pAd, arg`

前置检查后，解析 `sscanf(arg, "%d", &value)`：
- `value == 0` → `afc_dump_original_skip_channel_list(pAd)`（保留跳道列）
- `value != 0` → `afc_dump_skip_channel_list(pAd)`（当前跳道列）

**外部函数**：
- `sscanf` → 内核 API
- `afc_dump_skip_channel_list` → 定义在 `afc.c:4081+`（段2末尾），声明在 `afc.h:370`
- `afc_dump_original_skip_channel_list` → 定义在 `afc.c` 段2，声明在 `afc.h:371`

---

### 链25：`afc_save_switch_channel_params`（第1800-1835行）

**源码位置**：`common/afc.c:1800`
**属性**：非 static
**声明位置**：`include/afc.h:338-339`

**入口** → `pAd, band_idx, *oper, bScan`

1. `oper->ch_band != CMD_CH_BAND_6G` → return（L1803）
2. AFC 未启用或 MAP 启用 → return（L1806-1811）
3. 复制 `_afc_switch_chan_params` 全部字段（L1818-1834）
   - 条件编译 `#ifdef DOT11_EHT_BE` 时多复制 eht_bw / eht_cen_ch

**异常路径**：非6G 或 AFC未启用 → 静默返回
**被调用位置**：外部通过 `.c` 调用（non-static），在 `cfg80211` 切换信道时保存参数

---

### 链26：`afc_set_beacon_bw`（第1837-1871行）

**源码位置**：`common/afc.c:1837`
**属性**：非 static
**声明位置**：`include/afc.h:351`

**入口** → `pAd, arg`

`iwpriv rax0 set AFCBeaonBW=[BW]` 命令处理：
1. 解析 BW 值 → 检查 `Value > 4` → 返回错误提示
2. `GET_GroupKey_WCID(wdev, Wcid)` → 宏，获取 WCID
3. `snprintf` 构造命令字符串
4. `UniCmdRAFixedRateProc(pAd, final_cmd_str)` → 固件命令，声明 `include/hw_ctrl/cmm_fw_uni_cmd.h:9065`

**异常路径**：`snprintf` 失败（L1857-1861）→ 返回 TRUE（不阻断）

---

### 链27：`set_afc_event`（第1873-1902行）

**源码位置**：`common/afc.c:1873`
**属性**：非 static
**声明位置**：`include/afc.h:353`

**入口** → `pAd, arg`

`iwpriv ra0 set afcevents=N`：
- `Value == 0` → `RtmpOSWrielessEventSend(pAd->net_dev, RT_WLAN_EVENT_CUSTOM, AFC_INQ_EVENT, ...)` 
  - 定义：`include/rt_os_util.h:500`
  - → Linux: `cfg80211_vendor_event` / 内核 `nl80211` 事件
- `Value == 1` → 同上但 `AFC_STOP_EVENT`

**异常路径**：AFC未启用 → 返回 FALSE
**边界**：事件发送进 cfg80211/Netlink → 用户态 daemon 接收

---

### 链28：`set_afc_device_type`（第1904-1925行）

**源码位置**：`common/afc.c:1904`
**属性**：非 static
**声明位置**：`include/afc.h:354`

**入口** → `pAd, arg`

`rstrtok(arg, ";")` → `kstrtol(ptr, 10, &DeviceType)` → 验证 `DeviceType < AFC_MAX_DEVICE_TYPE` → 写入 `pAd->CommonCfg.AfcDeviceType`

**外部函数**：
- `rstrtok` → `include/rtmp.h:11403`（Ralink字符串tokenizer）
- `kstrtol` → 内核 API

---

### 链29：`set_afc_spectrum_type`（第1926-1933行）

**源码位置**：`common/afc.c:1926`
**属性**：非 static

**入口** → `pAd, arg`

直接：`pAd->CommonCfg.AfcSpectrumType = os_str_tol(arg, 0, 10)`
**无验证** → 可设为无效值（静默错误）

---

### 链30：`set_afc_freq_range`（第1935-1969行）

**源码位置**：`common/afc.c:1935`
**属性**：非 static

**入口** → `pAd, arg`

`rstrtok` 按 `:` 分割：
1. 首个 token → `kstrtol` → `afc_update_freq_num(pAd, NumOfFreqRange)`
2. 后续 token → 成对作为 lowFrequency/highFrequency → `afc_update_freq_range()`

**外部函数**：
- `afc_update_freq_num` → `afc.c:3996`（段2）：分配 `g_afc_Freq_range_tbl`
- `afc_update_freq_range` → `afc.c:4006`（段2）：填入 `g_afc_Freq_range_tbl.freqRange[]`
- 均声明在 `include/afc.h:388-389`

**异常路径**：`kstrtol` 失败 → 返回 FALSE（L1949/1959）

---

### 链31-36：`set_afc_op_class131~137`（第1971-2191行）

**共性模式**（以 `set_afc_op_class131` 为例，第1971-2006行）：

**入口** → `pAd, arg`

`rstrtok` 按 `;` 分割：
1. 首个 token → Enable flag → `afc_update_op_class_en(OP_CLASS, Enable)`
2. 后续 token → 信道号 → `afc_update_op_class_channel(OP_CLASS, count, Channel)` → count++
3. 结束后 → `afc_update_op_class_channel_count(OP_CLASS, count)`

**被调用的段2函数**（均在 `afc.c:4020-4062`）：
- `afc_update_op_class_en` → L4020：设置 `g_afc_opclass_skip_channel.OPClassEnable[OpClass]`
- `afc_update_op_class_channel` → L4026：按 OpClass 填入对应信道数组
- `afc_update_op_class_channel_count` → L4058：设置 `OPClassNumOfChannel[OpClass]`

**各函数差异**：仅 `OpClass` 枚举值不同（131~137）

---

### 链37：`afc_get_psd`（第2193-2222行）

**源码位置**：`common/afc.c:2193`
**属性**：`INT8`

**入口** → `*strPsd`

从形如 "X.Y" 的字符串解析 PSD 值：
1. `strsep` 按 `.` 分割整数和小数部分
2. 整数部分 → `os_str_tol`，超限截断到 `AFC_MAX_TXPWR_LIMIT`（36）×2=72
3. 小数部分 → 四舍五入（>=5 进1）
4. 负值特殊处理

**返回值**：`INT8 val_psd`（线性标度×2）
**异常路径**：
- `os_str_tol` 传入 NULL（若 `strPsd` 初始为 NULL，`strsep` 返回 NULL）
- 小数部分处理中 `strPsd[0]` 可能访问越界（若 `strPsd` 指向空串）

---

### 链38：`afc_get_6g_wdev`（第2224行开始）

**源码位置**：`common/afc.c:2224`
**属性**：`INT`

**入口** → `pAd`

遍历 `pAd->ApCfg.BssidNum`，查 `WMODE_CAP_6G(pwdev->PhyMode)` 的第一个BSS → 返回 `wdev_idx`
未找到 → 返回什么？（函数体在段1只读了8行，超出段1，需后续分析）

---

## 四、条件编译分支汇总

| 宏 | 类型 | 影响范围 | 当前配置状态 |
|---|---|---|---|
| `CONFIG_6G_AFC_SUPPORT` | Kconfig | 整个文件编译开关 | **需确认** |
| `DOT11_EHT_BE` | Kconfig | `struct freq_oper` 增加 eht_bw/eht_cen_ch 字段（L1831-1834） | 分支已标注 |
| `SINGLE_SKU_V2` | Kconfig | `afc_set_wdev_to_hold` 中调 `MtPwrLimitTblChProc`（L3924-3929） | 不在段1中 |

---

## 五、全局变量清单

| 变量名 | 类型 | 行号 | 用途 | 初始值 |
|---|---|---|---|---|
| `max_afc_chan_idx[][]` | `UINT8[3][5]` | L214-221 | 各子带×带宽的最大信道索引 | 编译期初始化 |
| `g_afc_channel_pwr[][]` | `INT8[16][59]` | L224 | 全局AFC功率限制表 | 未显式初始化 |
| `g_afc_Freq_range_tbl` | `struct afc_inquiredFrequencyRange` | L225 | 频率范围表 | 未初始化 |
| `g_afc_opclass_skip_channel` | `struct afcSkipChannelOpClass` | L226 | OP Class跳过信道 | 未初始化 |
| `_afc_switch_chan_params` | `struct afc_channel_switch_params` | L234 | 信道切换参数暂存 | 栈/全局零初始化 |
| `_afc_daemon_lock` | `UINT` | L236 | daemon 互斥锁 | TRUE |
| `_is_afc_stop` | `static UINT` | L237 | 停止标志 | FALSE |

---

## 六、有源码追溯总结

### 6.1 内核 API 边界

| API | 使用位置 | 说明 |
|---|---|---|
| `strsep` | L1409, L1441, L1453, L1465, L1476, L1487, L1521, L1532, L1543, L1554, L1565, L1633, L2199 | 内核 lib |
| `sscanf` | L1785 | 内核 API |
| `snprintf` | L1207, L1223, L1856 | 内核 API |
| `memset` | L1121, L1204, L1240 | 内核 API |
| `kstrtol` | L1911, L1945, L1955, L1981, L1991, ... | 内核 API（2.6.39+） |
| `min` | L946, L993 | 内核宏 |

### 6.2 OS 抽象层边界（Ralink NDIS → Linux 封装）

| 函数 | 使用位置 | Linux 实现 |
|---|---|---|
| `os_str_toul` | L1412, L1444, L1456, L1479, L1490, L1505, L1514, L1524, L1535, L1546, L1557, L1568, L1614, L1635 | `simple_strtoul` / `kstrtoul` |
| `os_str_tol` | L1468, L1524, L1546, L1840, L1875, L1928, L2200, L2206 | `simple_strtol` |
| `os_zero_mem` | L1439, L1628 | `memset(..., 0, ...)` |
| `os_alloc_mem` | L1198, L3999 | `kmalloc` |
| `os_free_mem` | L1241 | `kfree` |
| `RtmpOSFSInfoChange` | L1190, L1193, L1244 | `set_fs(KERNEL_DS)` / `set_fs(USER_DS)` |
| `RtmpOSFileOpen` | L1191 | `filp_open` |
| `RtmpOSFileWrite` | L1239 | `kernel_write` |
| `RtmpOSFileClose` | L1243 | `filp_close` |
| `RtmpOSWrielessEventSend` | L1888, L1895 | `cfg80211_vendor_event` / nl80211 |
| `rstrtok` | L1909, L1943, L1979, L2016, L2053, L2090, L2127, L2164 | 同模块 Ralink 实现 |

### 6.3 同模块非 static 函数边界

| 函数 | 声明位置 | 定义位置 |
|---|---|---|
| `get_wdev_by_ioctl_idx_and_iftype` | `include/rtmp.h:12650` | 同模块（但在其他 `.c` 文件） |
| `rf_bw_2_vht_bw` | `include/vht.h:118` | 同模块 |
| `wlan_operate_get_ht_bw/vht_bw` | `include/common/mgmt/be_export.h` | 同模块 |
| `afc_update_channel_params` | `include/afc.h:344-345` | `afc.c:3555`（段2） |
| `afc_set_wdev_to_hold` | 同文件 `static` | `afc.c:3903` |
| `afc_enable_tx` | `include/afc.h:396` | `afc.c:3951` |
| `UniCmdRAFixedRateProc` | `include/hw_ctrl/cmm_fw_uni_cmd.h:9065` | `common` 目录 |    
| `afc_update_freq_num` | `include/afc.h:388` | `afc.c:3996`（段2） |
| `afc_update_freq_range` | `include/afc.h:389` | `afc.c:4006`（段2） |
| `afc_update_op_class_en` | `include/afc.h:390` | `afc.c:4020`（段2） |
| `afc_update_op_class_channel` | `include/afc.h:391` | `afc.c:4026`（段2） |
| `afc_update_op_class_channel_count` | `include/afc.h:392` | `afc.c:4058`（段2） |
| `afc_dump_skip_channel_list` | `include/afc.h:370` | `afc.c` 段2 |
| `afc_dump_original_skip_channel_list` | `include/afc.h:371` | `afc.c` 段2 |

### 6.4 固件接口边界

| 接口 | 位置 | 说明 |
|---|---|---|
| `UniCmdRAFixedRateProc` | L1868 | 通过 FW 命令设置 BMC WTBL 固定速率和 BW |
| `afc_update_channel_params` | L1604 | 更新 FW TX Power → 在段2中进一步追 |

---

## 七、返回值未检查位置

| 位置 | 函数/表达式 | 问题 |
|---|---|---|
| L1121 | `memset` 返回值 (void) | 正常 |
| L1191 | `RtmpOSFileOpen` 返回值不直接检查，用宏 `IS_FILE_OPEN_ERR` | 已检查 |
| L1207 | `snprintf` 返回值 `ag` 覆盖写后仅在 L1213 检查 | `=` 运算符不是 `==` → **L1207 的 `ag = snprintf` 后 L1213 `if (!ag)` 检查的是 snprintf 返回值**→ 若返回0才打印错误，但实际返回写缓冲区的字节数，不会为0除非 buf 满了→ 逻辑正确但令人困惑 |
| L1223 | 同上模式 | 同上 |
| L1239 | `RtmpOSFileWrite` 返回值未检查 | **静默丢失错误：写入失败不通知** |
| L1888/L1895 | `RtmpOSWrielessEventSend` 返回值未检查 | **静默丢失事件发送状态** |
| L2200/L2206 | `os_str_tol`/`strsep` 返回值未全面检查 | 可能传入 NULL |

---

## 八、静默错误位置

| 位置 | 条件 | 后果 |
|---|---|---|
| L316（`afc_get_eirp_val_per_bw` default） | afc_bw 超出枚举范围 | `*eirp` 不赋值，调用者读未初始化指针 |
| L396（`afc_table_get_offset_params` default） | 带宽/子带组合不合法 | 输出参数不赋值→调用者使用栈上未初始化值 |
| L1175（`afc_update_pwr_limit_table`） | response_code != 0 提前 return | 正确，但调用者（L1600）不检查返回值 |
| L1491-1492 | `index2` 解析失败默认0 | 可能误将 index1 单点赋值视为范围赋值 |
| L1430-1435 | daemon_lock 锁定 | 打印错误但继续执行到相应分支？→ 不，goto error |
| L1928 | `set_afc_spectrum_type` 无验证直接赋值 | 可设置任意值（≥ AFC_MAX_SPECTRUM_TYPE 时在 afc_fill_void_params 中全部消失） |

---

## 九、涉及的其他模块

| 模块 | 文件路径 | 关联内容 |
|---|---|---|
| OS 抽象层 | `include/os/rt_linux.h` / `rt_none.h` / `rt_drv.h` | 文件操作、内存操作宏（`IS_FILE_OPEN_ERR`） |
| OS 工具层 | `include/common/mt_os_util.h` | `os_str_toul`, `os_str_tol` |
| OS 事件层 | `include/rt_os_util.h` | `RtmpOSFileOpen/Write/Close`, `RtmpOSWrielessEventSend`, `RtmpOSFSInfoChange` |
| Debug 系统 | `include/common/debug.h` | `MTWF_DBG`, `MTWF_DBG_NP`, `MTWF_PRINT` |
| 调试分类 | `include/common/debug.h` | `DBG_CAT_PROTO`, `CATPROTO_AFC`, `DBG_LVL_*` |
| 内核 API | 标准内核 | `strsep`, `snprintf`, `sscanf`, `kstrtol`, `memset` |
| Firmware 命令 | `include/hw_ctrl/cmm_fw_uni_cmd.h` | `UniCmdRAFixedRateProc` |
| cfg80211 | `include/os/cfg80211/` | 无线事件发送路径 |
| VHT 带宽转换 | `include/vht.h` | `rf_bw_2_vht_bw` |
| PhyMode 宏 | `include/rtmp_def.h` | `WMODE_CAP_6G`, `WMODE_AX_6G`, `WMODE_BE_6G` |
| MBSS 结构 | `include/rtmp.h` | `wifi_dev`, `BCN_BUF_STRUCT`, `APCfg` |

---

## 十、汇总8项

### 1. 调用链总条数
**38条**（链1~链38），其中跨越到段2的链号：21（`afc_update_channel_params`）、31~36（`afc_update_op_class_*`）

### 2. 涉及文件清单
```
package/mtk/drivers/mt_wifi7/src/mt_wifi/common/afc.c    ← 主文件
package/mtk/drivers/mt_wifi7/src/mt_wifi/include/afc.h    ← 头文件
package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h   ← 主数据结构
package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp_def.h ← 宏定义
package/mtk/drivers/mt_wifi7/src/mt_wifi/include/vht.h    ← rf_bw_2_vht_bw
package/mtk/drivers/mt_wifi7/src/mt_wifi/include/common/debug.h ← MTWF_DBG
package/mtk/drivers/mt_wifi7/src/mt_wifi/include/common/mt_os_util.h ← os_str_toul/tol
package/mtk/drivers/mt_wifi7/src/mt_wifi/include/common/mgmt/be_export.h ← freq_oper, wlan_operate_*
package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rt_os_util.h ← RtmpOSFile*/RtmpOSWrielessEventSend
package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/rt_linux.h ← IS_FILE_OPEN_ERR(Linux)
package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/rt_none.h  ← IS_FILE_OPEN_ERR(None)
package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/rt_drv.h   ← IS_FILE_OPEN_ERR(Driver)
package/mtk/drivers/mt_wifi7/src/mt_wifi/include/hw_ctrl/cmm_fw_uni_cmd.h ← UniCmdRAFixedRateProc
package/mtk/drivers/mt_wifi7/src/mt_wifi/include/hw_ctrl/hdev/hdev_basic.h ← freq_oper fwd
```

### 3. 有条件声明无定义的函数/宏
- 宏 `AFC_UNII_7_320MHZ_FIRST_CHAN_IDX` / `AFC_UNII_7_320MHZ_LAST_CHAN_IDX`：未定义。段1中 `afc_table_get_offset_params` 第383-393行的 BW320 分支中没有 UNII-7 的 case。`afc_table_update_txpwr_with_eirp` 第983-984行显式 `break` 跳过了该组合。

### 4. 条件编译宏位置汇总
| 宏 | 位置 |
|---|---|
| `CONFIG_6G_AFC_SUPPORT` | 整文件 L24 |
| `DOT11_EHT_BE` | L1831-1834 |

### 5. 函数指针注册和调用位置
段1中**没有函数指针注册或通过函数指针调用**。状态机 `AfcFunc[]`（`struct AFC_CTRL.AfcFunc`）在段1中仅声明于 `afc.h:313`，未在段1中注册或调用。注册在段2的 `afc_state_machine_init`（`afc.c:4064`）中。

### 6. 返回值未检查位置
| 行号 | 调用 | 风险 |
|---|---|---|
| L1239 | `RtmpOSFileWrite` 返回值 | 静默忽略写入失败 |
| L1888/L1895 | `RtmpOSWrielessEventSend` 返回值 | 静默忽略事件发送失败 |
| L1198 | `os_alloc_mem` 返回值 → 检查了 `buf == NULL` | [正确] 已检查 |

### 7. 静默错误位置
| 行号 | 条件 | 级别 |
|---|---|---|
| L316 | `afc_get_eirp_val_per_bw` default 分支 | **高危**：`*eirp` 未初始化 |
| L396 | `afc_table_get_offset_params` default 分支 | 中危：输出参数未初始化 |
| L1928 | `set_afc_spectrum_type` 无验证赋值 | 低危：不合法的值被后续忽略 |

### 8. 涉及的其他模块
见上述第九节。

---

## 附：段1文件末结构衔接图

```
段1结束于 L2224 (afc_get_6g_wdev 函数体开始)
                    ↓
段2(2224-4275)包含:
  - afc_get_6g_wdev (L2224-?)    → 6G wifi_dev 查找
  - afc_update_channel_params... → 固件功率更新
  - afc_update_freq_num/range    → 频率范围管理
  - afc_update_op_class_*        → OP Class管理
  - afc_state_machine_init       → 状态机注册
  - afc_set_wdev_to_hold         → 状态切换
  - afc_enable_tx                → 启用发送
  - afc_dump_skip_channel_list   → 调试打印
  ...
```
