# chip/MAC 小文件 — 全链追溯报告

**追溯对象**：

| 文件 | 路径 | 总行数 | 追溯范围 |
|---|---|---|---|
| `mt_bmac.c` | `chip/mac_mt/mt_bmac.c` | 236 | 1-236（全文） |
| `mt_cmm_mac.c` | `chip/mt_cmm_mac.c` | 347 | 1-347（全文） |

**追溯规则**：从第 1 行起按顺序逐块追，标注条件编译边界、外部符号定义点、TODO 标记、返回值处理、错误路径。

---

## 文件 A：`mt_bmac.c`（236 行）

**模块归属**：Basic-MAC（bmac）层——MAC 层实现的最基础部分：WMM 队列映射 + 调试 dump + TX 功率提升 v2。

---

### A-01：文件头 + 条件编译守卫（1-18）

**入口**：`mt_bmac.c:1-18`

```
1-12: MediaTek 版权声明（2021）
14:   #ifdef MT_BMAC         ← 条件编译守卫：仅当定义了 MT_BMAC 时编译全文
16:   #include "rt_config.h"  ← Ralink/MTK 统一配置头
17:   #include "mac_mt/fmac/mt_fmac.h"   ← FMAC 层头文件
18:   #include "mac_mt/bmac/mt_bmac.h"   ← BMAC 层本家头文件
```

**条件编译**：`MT_BMAC` —— 当前配置：已定义（否则全文为空）。

---

### A-02：WMM 软件队列 → 硬件 AC 队列映射表（20-45）

**入口**：`mt_bmac.c:20-45`

```c
static const UCHAR bmac_wmm_swq_2_hw_ac_que[4][4]
```

**用途**：4 组（每组 4 个 AC）的静态映射表，将软件 WMM 队列索引映射到硬件 AC 队列 ID：

| 组 | 映射目标 |
|---|---|
| [0]（AC0 组） | `TxQ_IDX_AC0`（BE）→ `TxQ_IDX_AC3`（VO） |
| [1]（AC1 组） | `TxQ_IDX_AC10` → `TxQ_IDX_AC13` |
| [2]（AC2 组） | `TxQ_IDX_AC20` → `TxQ_IDX_AC23` |
| [3]（AC3 组） | `TxQ_IDX_AC30` → `TxQ_IDX_AC33` |

**外部依赖**：
- `TxQ_IDX_AC0`（0x00）定义于 `include/chip/mac_mt/dmac/mt_dmac.h:107`
- `TxQ_IDX_AC1`~`TxQ_IDX_AC33` 在同一头文件的连续定义

**返回值处理**：静态数据表，无返回。

---

### A-03：`mtb_dump_rmac_info()` — RMAC 信息 dump（47-78）

**入口**：`mt_bmac.c:47-78`

```c
VOID mtb_dump_rmac_info(RTMP_ADAPTER *pAd, UCHAR *rmac_info)
```

**调用者代码摘要**：
```c
rxd_0 = (union _RMAC_RXD_0_UNION *)rmac_info;
pkt_type = RMAC_RX_PKT_TYPE(rxd_0->word);
hex_dump_always("RawData", rmac_info, 50);
MTWF_DBG(..., "RMAC_RXD Header Format :%s\n", rxd_pkt_type_str(pkt_type));
/* TODO #1: switch (pkt_type) {
 *   case RMAC_RX_PKT_TYPE_RX_TXS:    dump_rmac_info_txs();    break;
 *   case RMAC_RX_PKT_TYPE_RX_TXRXV:  dump_rmac_info_rxv();    break;
 *   case RMAC_RX_PKT_TYPE_RX_NORMAL:                          break;
 *   case RMAC_RX_PKT_TYPE_RX_DUP_RFB: dump_rmac_info_rfb();   break;
 *   case RMAC_RX_PKT_TYPE_RX_TMR:    dump_rmac_info_tmr();    break;
 *   default:                                                   break;
 * }
 */
```

**返回值处理**：`VOID`，无返回值。

**异常路径**：注释掉的 `TODO #1` —— switch-case 全部被注释，当前函数仅打印 RAW dump + 头部格式字符串，不按包类型分派解析。`TODO #1` 称为**未完成路径**。

**外部依赖**：
- `union _RMAC_RXD_0_UNION` — 定义于 `include/chip/mac_mt/dmac/mt_dmac.h`（或相近位置）
- `RMAC_RX_PKT_TYPE()` — 宏，提取 RXD word 中的包类型
- `rxd_pkt_type_str()` — 定义于 `mt_cmm_mac.c:134-140`（本追溯文件 B-10）
- `hex_dump_always` — 调试打印宏

---

### A-04：`mtb_dump_rxinfo()` — RxInfo 结构体 dump（80-129）

**入口**：`mt_bmac.c:80-129`

```c
VOID mtb_dump_rxinfo(RTMP_ADAPTER *pAd, UCHAR *rxinfo)
```

**调用者代码摘要**：将 `rxinfo` 强转为 `struct _RXINFO_STRUC *`，逐字段打印：

| 字段 | 含义 | 行号 |
|---|---|---|
| `BA` | Block ACK 标志 | 88 |
| `DATA` | 数据帧标志 | 90 |
| `NULLDATA` | 空数据帧标志 | 92 |
| `FRAG` | 分片帧标志 | 94 |
| `U2M` | 用户→AP 方向 | 96 |
| `Mcast` | 多播 | 98 |
| `Bcast` | 广播 | 100 |
| `MyBss` | 本 BSS 帧 | 102 |
| `Crc` | CRC 错误 | 104 |
| `CipherErr` | 加密错误 | 106 |
| `AMSDU` | A-MSDU 聚合 | 108 |
| `HTC` | HT 控制字段 | 110 |
| `RSSI` | 信号强度 | 112 |
| `L2PAD` | L2 Padding | 114 |
| `AMPDU` | A-MPDU 聚合 | 116 |
| `Decrypted` | 已解密 | 118 |
| `BssIdx3` | BSS 索引 3 | 120 |
| `wapi_kidx` | WAPI 密钥索引 | 122 |
| `pn_len` | PN 长度 | 124 |
| `sw_fc_type0` | 软件帧控制类型 0 | 126 |
| `sw_fc_type1` | 软件帧控制类型 1 | 128 |

**返回值处理**：`VOID`，纯 print，无返回值。

**外部依赖**：
- `struct _RXINFO_STRUC` — 定义于 `include/` 相关头文件
- `hex_dump` — 标准 hex dump 宏

---

### A-05：`mtb_dump_rmac_info_for_ICVERR()` — ICV 错误 RMAC dump（131-155）

**入口**：`mt_bmac.c:131-155`

```c
VOID mtb_dump_rmac_info_for_ICVERR(RTMP_ADAPTER *pAd, UCHAR *rmac_info)
```

**调用者代码摘要**：RXD 解析，专门用于 ICV（Integrity Check Value）错误时的调试 dump。

**TODO #2**：整个函数体被注释，当前不可用。注释中的内容包括：
```c
struct rxd_grp_0 *rxd_grp0 = (struct rxd_grp_0 *)(rmac_info);
// 打印: HTC/UC2ME/MC/BC, WlanIndex, SEC Mode
// 打印: FCS Error(FC), CM, CLM, I(ICV_ERR), T(TKIPMIC_ERR)
// 打印: Fragment Frame(FRAG)
```

**返回值处理**：`VOID`，当前函数体为空。

**异常路径**：
- `TODO #2` — 整个函数被注释
- `IS_HIF_TYPE(pAd, HIF_MT)` 早期 return 的条件被注释

---

### A-06：`mtb_txpower_boost_v2()` — TX 功率提升 v2（157-173）

**入口**：`mt_bmac.c:157-173`

**条件编译守卫**：`TX_POWER_CONTROL_SUPPORT_V2`（行 157）

```c
VOID mtb_txpower_boost_v2(struct _RTMP_ADAPTER *pAd, UCHAR ucBandIdx)
```

**调用逻辑**：
```c
if (ucBandIdx >= CFG_WIFI_RAM_BAND_NUM) {
    MTWF_DBG(..., "ucBandIdx incorrect!!!\n");
    return;
}
for (i = POWER_UP_CATE_V2_CCK; i < POWER_UP_CATE_V2_NUM; i++)
    TxPwrUpCtrl(pAd, ucBandIdx, i,
                pwrBst[i].pwrUpCatRateVal,
                pwrBst[i].catSize);
```

**返回值处理**：`VOID`，错误分支 early return。

**异常路径**：
- `ucBandIdx >= CFG_WIFI_RAM_BAND_NUM` → 打印错误 + return（跳过功率设置）

**关键变量**：
- `pwrBst` = `pAd->CommonCfg.PowerBoostParamV2`（`struct POWER_BOOST_PARA_V2 *`）
- `TxPwrUpCtrl()` — 有源码：实际写入硬件寄存器的函数

**外部依赖**：
- `POWER_BOOST_PARA_V2` 定义于 `include/hw_ctrl/phy/txpwr/txpwr.h:339` — 包含 `pwrUpCatRateVal[ ]`（CHAR 数组）和 `catSize`
- `POWER_UP_CATE_V2_CCK`（0）和 `POWER_UP_CATE_V2_NUM` 定义于同一头文件 303/334 行
- `TxPwrUpCtrl` — 定义边界待查（可能为 `MtCmdTxPwrUpCtrl` 的 wrapper）

---

### A-07：`mtb_txpower_boost_ctrl_v2()` — 功率提升控制（175-186）

**入口**：`mt_bmac.c:175-186`

```c
VOID mtb_txpower_boost_ctrl_v2(
    struct _RTMP_ADAPTER *pAd, CHAR cPwrUpCat, PUCHAR pcPwrUpValue)
```

**调用逻辑**：
```c
if (cPwrUpCat >= POWER_UP_CATE_V2_CCK && cPwrUpCat < POWER_UP_CATE_V2_NUM) {
    os_move_mem(pwrBst[cPwrUpCat].pwrUpCatRateVal,
                pcPwrUpValue, sizeof(CHAR) * pwrBst[cPwrUpCat].catSize);
} else {
    MTWF_DBG(..., "set wrong parameters\n");
}
```

**返回值处理**：`VOID`，错误分支仅打印日志。

**异常路径**：`cPwrUpCat` 越界 → 静默消耗（仅打印日志，不返回错误码给调用者）。

---

### A-08：`mtb_txpower_boost_info_v2()` — 功率提升信息查询（188-211）

**入口**：`mt_bmac.c:188-211`

```c
BOOLEAN mtb_txpower_boost_info_v2(
    struct _RTMP_ADAPTER *pAd, enum POWER_BOOST_TABLE_CATEGORY_V2 ePowerBoostRateType)
```

**调用逻辑**：遍历 `POWER_UP_CATE_V2_CCK ~ POWER_UP_CATE_V2_NUM`，按类别打印 MCS 索引和对应功率值。

**返回值处理**：`return TRUE;` — 固定返回 `TRUE`，忽略函数参数 `ePowerBoostRateType`（未使用）。

**异常路径**：
- `snprintf` 错误检测（行 200-201）：
  ```c
  sRet = snprintf(mcsStr, MCS_STRLEN, "M%d", j);
  if (os_snprintf_error(MCS_STRLEN, sRet))
      MTWF_DBG(..., "snprintf error!\n");
  ```
  但执行 `os_snprintf_error` 检查后**未改变控制流**，继续执行后续打印。

**关键变量**：
- `MCS_STRLEN = 16` — 局部 `#define`
- `gPwrBstString[i]` — 外部全局字符串数组，定义于 `txpwr.h:337`（`extern CHAR *gPwrBstString[POWER_UP_CATE_V2_NUM]`）

---

### A-09：`mtb_txpower_boost_profile_v2()` — 功率提升配置文件解析（213-233）

**入口**：`mt_bmac.c:213-233`

```c
VOID mtb_txpower_boost_profile_v2(
    struct _RTMP_ADAPTER *pAd, RTMP_STRING *tmpbuf, RTMP_STRING *pBuffer)
```

**调用逻辑**：
```c
for (i = POWER_UP_CATE_V2_CCK; i < POWER_UP_CATE_V2_NUM; i++) {
    if (RTMPGetKeyParameter(gPwrBstString[i], tmpbuf, 32, pBuffer, TRUE)) {
        for (j = 0, value = rstrtok(tmpbuf, ":");
             (value) && (j < pwrBst[i].catSize);
             value = rstrtok(NULL, ":"), j++) {
            PwrBoostReg = os_str_tol(value, 0, 10);
            pwrBst[i].pwrUpCatRateVal[j] = PwrBoostReg;
        }
        if (value != NULL && j >= pwrBst[i].catSize)
            MTWF_DBG(..., "[%s] Input %d parameters are more then needed %d !!\n",
                     gPwrBstString[i], j, pwrBst[i].catSize);
    }
}
```

**返回值处理**：`VOID`，不返回错误码。

**异常路径**：
- `RTMPGetKeyParameter` 未找到 key → 跳过，静默
- 传入参数多于 `catSize`（`value != NULL && j >= catSize` 时触发）→ 仅打印错误日志，多余的参数被丢弃，**不截断也不回滚**
- `rstrtok` 或 `os_str_tol` 失败 → 无检查

---

### A-10：文件尾条件编译结束（234-236）

**入口**：`mt_bmac.c:234-236`

```
234: #endif /* TX_POWER_CONTROL_SUPPORT_V2 */
236: #endif /* MT_BMAC */
```

---

## 文件 B：`mt_cmm_mac.c`（347 行）

**模块归属**：chip 层公共 MAC 工具——速率映射表、帧类型字符串、ALTX 过滤、PS-Poll 组帧、TMAC offload 写、WCID 类型判断。

---

### B-01：文件头 + 包含（1-18）

**入口**：`mt_cmm_mac.c:1-18`

```
1-12:  MediaTek 版权声明（2020）
13-16: Doxygen 注释块
18:   #include "rt_config.h"  ← 统一配置头
```

---

### B-02：CCK Long Preamble 速率映射表（20-27）

**入口**：`mt_cmm_mac.c:20-27`

```c
UCHAR tmi_rate_map_cck_lp[] = {
    TMI_TX_RATE_CCK_1M_LP,
    TMI_TX_RATE_CCK_2M_LP,
    TMI_TX_RATE_CCK_5M_LP,
    TMI_TX_RATE_CCK_11M_LP,
};
UCHAR tmi_rate_map_cck_lp_size = ARRAY_SIZE(tmi_rate_map_cck_lp);
```

**外部依赖**：
- `TMI_TX_RATE_CCK_*_LP` — TMI（Test Mode Interface）速率枚举值
- `ARRAY_SIZE` — 标准数组大小宏

---

### B-03：CCK Short Preamble 速率映射表（29-35）

```c
UCHAR tmi_rate_map_cck_sp[] = {
    TMI_TX_RATE_CCK_2M_SP,
    TMI_TX_RATE_CCK_5M_SP,
    TMI_TX_RATE_CCK_11M_SP,
};
UCHAR tmi_rate_map_cck_sp_size = ARRAY_SIZE(tmi_rate_map_cck_sp);
```

注意：短前导码没有 1M 速率。

---

### B-04：OFDM 速率映射表（37-48）

```c
UCHAR tmi_rate_map_ofdm[] = {
    TMI_TX_RATE_OFDM_6M,  TMI_TX_RATE_OFDM_9M,
    TMI_TX_RATE_OFDM_12M, TMI_TX_RATE_OFDM_18M,
    TMI_TX_RATE_OFDM_24M, TMI_TX_RATE_OFDM_36M,
    TMI_TX_RATE_OFDM_48M, TMI_TX_RATE_OFDM_54M,
};
UCHAR tmi_rate_map_ofdm_size = ARRAY_SIZE(tmi_rate_map_ofdm);
```

---

### B-05：CCK 固件速率索引映射表（50-61）

```c
UCHAR cck_fr_rate_idx_map[] = {
/* 0-3: CCK Long Preamble */
    FR_CCK_SPE0x18_1M,    FR_CCK_SPE0x18_2M,
    FR_CCK_SPE0x18_5_5M,  FR_CCK_SPE0x18_11M,
    0,
/* 5-7: CCK Short Preamble */
    FR_CCKS_SPE0x18_2M,   FR_CCKS_SPE0x18_5_5M,
    FR_CCKS_SPE0x18_11M,
};
```

**格式说明**`FR_CCK_SPE0x18_*` / `FR_CCKS_SPE0x18_*` — 固件速率索引。

**注意**：`cck_fr_rate_idx_map[4] = 0` 是一个**空洞**（gap），因为 `mcs=4` 在 CCK 中无定义（CCK MCS 范围：LP 0-3, SP 5-7）。

---

### B-06：OFDM 固件速率索引映射表（63-73）

```c
UCHAR ofdm_fr_rate_idx_map[] = {
/* 0-7: OFDM */
    FR_OFDM_SPE0x18_6M,   FR_OFDM_SPE0x18_9M,
    FR_OFDM_SPE0x18_12M,  FR_OFDM_SPE0x18_18M,
    FR_OFDM_SPE0x18_24M,  FR_OFDM_SPE0x18_36M,
    FR_OFDM_SPE0x18_48_5M, FR_OFDM_SPE0x18_54M
};
```

---

### B-07：`transmit_to_fr_idx()` — 传输设置 → 固件速率索引转换（75-102）

**入口**：`mt_cmm_mac.c:75-102`

```c
UCHAR transmit_to_fr_idx(UINT32 transmit)
```

**调用逻辑**：
```c
tmpTransmit.word = transmit;    // 将 UINT32 解释为 HTTRANSMIT_SETTING union
phymode = tmpTransmit.field.MODE;
mcs = tmpTransmit.field.MCS;

switch (phymode) {
case MODE_CCK:
    tmpfrIdx = cck_fr_rate_idx_map[mcs];   // 使用 B-05 映射表
    break;
case MODE_OFDM:
    tmpfrIdx = ofdm_fr_rate_idx_map[mcs];  // 使用 B-06 映射表
    break;
default:
    MTWF_DBG(..., "unknown PhyMode/Mcs %d/%d.\n", phymode, mcs);
    break;
}
return tmpfrIdx;
```

**返回值处理**：
- MODE_CCK / MODE_OFDM：返回对应固件速率索引
- default：打印错误日志，返回初始值 `FR_OFDM_6M`（0 行初始化的默认值）

**异常路径**：
- `phymode` 不是 CCK 也不是 OFDM → 返回 `FR_OFDM_6M`，**静默 fallback**（外部调用者不知道发生了 fallback）
- MCS 越界访问数组（如 `mcs > 7` 对 `ofdm_fr_rate_idx_map`）→ **无边界检查**，可能访问越界

**外部依赖**：
- `union _HTTRANSMIT_SETTING` — HTRANSMIT_SETTING union，包含 `MODE`（2bit）和 `MCS`（7bit）字段
- `MODE_CCK`, `MODE_OFDM` — phymode 枚举值
- `FR_OFDM_6M` — 默认 fallback 速率

---

### B-08：ALTX 过滤器列表（104-115）

```c
const UCHAR altx_filter_list[] = {
    SUBTYPE_ASSOC_REQ,    SUBTYPE_ASSOC_RSP,
    SUBTYPE_REASSOC_REQ,  SUBTYPE_REASSOC_RSP,
    SUBTYPE_PROBE_REQ,    SUBTYPE_PROBE_RSP,
    SUBTYPE_ATIM,         SUBTYPE_DISASSOC,
    SUBTYPE_AUTH,         SUBTYPE_DEAUTH,
};
```

**用途**：定义需要通过 ALTX（Alternate TX）队列发送的管理帧子类型列表。列表包含 10 个 802.11 管理帧子类型。

---

### B-09：字符串表（117-123）

```c
char *pkt_ft_str[] = {"cut_through", "store_forward", "cmd", "PDA_FW_Download"};
char *hdr_fmt_str[] = {"Non-80211-Frame", "Command-Frame", "Normal-80211-Frame", "enhanced-80211-Frame"};
```

**用途**：
- `pkt_ft_str` — 包格式类型 → 可读字符串
- `hdr_fmt_str` — 头格式类型 → 可读字符串

---

### B-10：RMAC 信息类型字符串表 + 转换函数（125-140）

```c
char *rmac_info_type_str[] = {
    "TXS", "RXV", "RxNormal", "DupRFB", "TMR", "Unknown",
};

char *rxd_pkt_type_str(INT pkt_type)
{
    if (pkt_type >= 0 && pkt_type <= 0x04)
        return rmac_info_type_str[pkt_type];
    else
        return rmac_info_type_str[5];  // "Unknown"
}
```

**类型枚举**：0=TXS, 1=RXV, 2=RxNormal, 3=DupRFB, 4=TMR, 其他=Unknown

**异常路径**：`pkt_type` 超出 0..4 范围时返回 `rmac_info_type_str[5]`（"Unknown"），有边界保护。

---

### B-11：`in_altx_filter_list()` — ALTX 过滤器检查（142-163）

**入口**：`mt_cmm_mac.c:142-163`

```c
BOOLEAN in_altx_filter_list(HEADER_802_11 *pHeader)
```

**调用逻辑**：
```c
sub_type = pHeader->FC.SubType;
for (i = 0; i < ARRAY_SIZE(altx_filter_list); i++) {
    if (sub_type == altx_filter_list[i])
        return TRUE;
}
// 对 SUBTYPE_ACTION 做特殊深度检查
if (sub_type == SUBTYPE_ACTION) {
    ptr += sizeof(HEADER_802_11);  // 跳过 802.11 头
    if (*ptr == CATEGORY_PUBLIC ||
        ((*ptr == CATEGORY_BA) && (*(ptr+1) == ADDBA_RESP)) ||
        ((*ptr == CATEGORY_SPECTRUM) && (*(ptr+1) == SPEC_CHANNEL_SWITCH)))
        return TRUE;
}
return FALSE;
```

**返回值处理**：
- `TRUE` — 帧应在 ALTX 队列发送
- `FALSE` — 不需要 ALTX 处理

**异常路径**：
- `pHeader` 为 `NULL` → **无检查**，直接解引用 `pHeader->FC.SubType`，触发段错误
- Action 帧的 Category 不是 PUBLIC/BA/SPECTRUM → return FALSE（正常路径）

**外部依赖**：
- `HEADER_802_11` — 802.11 帧头结构体
- `FC.SubType` — 帧控制字段的子类型
- `SUBTYPE_ACTION`, `CATEGORY_PUBLIC`, `CATEGORY_BA`, `ADDBA_RESP`, `CATEGORY_SPECTRUM`, `SPEC_CHANNEL_SWITCH` — 802.11 协议常量

---

### B-12：`valid_broadcast_mgmt_in_acq()` — 广播管理帧 ACQ 合法性检查（165-181）

**入口**：`mt_cmm_mac.c:165-181`

```c
BOOLEAN valid_broadcast_mgmt_in_acq(HEADER_802_11 *pHeader)
```

**调用逻辑**：
```c
if (!MAC_ADDR_EQUAL(pHeader->Addr1, BROADCAST_ADDR))
    return FALSE;
if (sub_type == SUBTYPE_ACTION_NO_ACK) {
    ptr += sizeof(HEADER_802_11);
    if ((*ptr == CATEGORY_PROTECTED_EHT)
        && (*(ptr+1) == EHT_PROT_ACT_LINK_RECOMM))
        return TRUE;
}
return FALSE;
```

**返回值处理**：`TRUE`（合法广播管理帧）/ `FALSE`（不合法）。

**异常路径**：
- `pHeader` 为 `NULL` → **无检查**
- 广播 HET 管理帧：仅 `CATEGORY_PROTECTED_EHT` + `EHT_PROT_ACT_LINK_RECOMM` 组合会返回 TRUE，其他组合返回 FALSE

---

### B-13：`mt_ct_get_hw_resource_free_num()` — CUT_THROUGH 硬件资源查询（183-223）

**入口**：`mt_cmm_mac.c:183-223`

**条件编译守卫**：`CUT_THROUGH`（行 183）

```c
INT mt_ct_get_hw_resource_free_num(
    RTMP_ADAPTER *pAd, struct wifi_dev *wdev,
    UCHAR resource_idx, UINT32 *free_num, UINT32 *free_token)
```

**调用逻辑**：
```c
hif = hc_get_hif_ctrl(pAd->hdev_ctrl);
tx_ring = pci_get_tx_ring_by_ridx(hif, resource_idx);
cb = hif->PktTokenCb;

if (wdev)  band_idx = HcGetBandByWdev(wdev);
else       band_idx = 0;

que = token_tx_get_queue_by_band(cb, band_idx);

free_ring_num = pci_get_tx_resource_free_num_nolock(pAd, resource_idx);

// Ring 水位线检查
if (free_ring_num < tx_ring->tx_ring_low_water_mark) {
    pci_inc_resource_full_cnt(pAd, resource_idx);
    pci_set_resource_state(pAd, resource_idx, TX_RING_LOW);
    return NDIS_STATUS_RESOURCES;
}
free_ring_num = free_ring_num - tx_ring->tx_ring_low_water_mark + 1;

// Token 水位线检查
free_token_num = token_tx_get_free_cnt(que);
if (free_token_num < token_tx_get_lwmark(que)) {
    token_tx_inc_full_cnt(que);
    token_tx_set_state(que, TX_TOKEN_LOW);
    return NDIS_STATUS_FAILURE;
}
free_token_num = free_token_num - token_tx_get_lwmark(que) + 1;

*free_num  = MIN(free_ring_num, free_token_num);
*free_token = free_token_num;
return NDIS_STATUS_SUCCESS;
```

**返回值处理**：
- `NDIS_STATUS_SUCCESS` — 正常，通过 `*free_num` 和 `*free_token` 返回可用资源数
- `NDIS_STATUS_RESOURCES` — Ring 低于水位线
- `NDIS_STATUS_FAILURE` — Token 低于水位线

**异常路径**：
- Ring 低水位 → full 计数 + 设置 `TX_RING_LOW` 状态
- Token 低水位 → full 计数 + 设置 `TX_TOKEN_LOW` 状态
- `wdev == NULL` → band_idx = 0 作为 fallback

**关键变量**：
- `tx_ring_low_water_mark` — Ring 低水位阈值（从 `tx_ring` 读取）
- `token_tx_lwmark` — Token 低水位阈值（从 `que` 读取）

**外部依赖**：
- `hc_get_hif_ctrl()` — 获取 HIF 控制块
- `struct _PCI_HIF_T`, `struct hif_pci_tx_ring`, `PKT_TOKEN_CB` — HIF 层结构体
- `HcGetBandByWdev()` — 从 wdev 获取 band 索引
- `token_tx_get_queue_by_band()` — 按 band 获取 token 队列
- `pci_get_tx_resource_free_num_nolock()` — **无锁查询** ring 空闲量
- `pci_inc_resource_full_cnt()` / `pci_set_resource_state()` — 资源状态追踪

---

### B-14：`ComposePsPoll()` — PS-Poll 帧组装（225-241）

**入口**：`mt_cmm_mac.c:225-241`

```c
VOID ComposePsPoll(
    IN RTMP_ADAPTER *pAd,
    IN PPSPOLL_FRAME pPsPollFrame,
    IN USHORT Aid,
    IN UCHAR *pBssid,
    IN UCHAR *pTa)
```

**调用逻辑**：
```c
NdisZeroMemory(pPsPollFrame, sizeof(PSPOLL_FRAME));
pPsPollFrame->FC.Type = FC_TYPE_CNTL;
pPsPollFrame->FC.SubType = SUBTYPE_PS_POLL;
pPsPollFrame->Aid = Aid | 0xC000;   // AID 高 2 位必须置 1（802.11 规范）
COPY_MAC_ADDR(pPsPollFrame->Bssid, pBssid);
COPY_MAC_ADDR(pPsPollFrame->Ta, pTa);
```

**返回值处理**：`VOID`。

**异常路径**：
- `pPsPollFrame` 为 `NULL` → **无检查**，`NdisZeroMemory` 直接写入 NULL 指针

**关键细节**：
- `Aid | 0xC000` — 802.11-2016 规范要求 PS-Poll 帧的 AID 字段 bit 14-15 必须为 1

---

### B-15：`write_tmac_info_offload_pkt()` — TMAC 信息写入（243-305）

**入口**：`mt_cmm_mac.c:243-305`

```c
VOID write_tmac_info_offload_pkt(
    RTMP_ADAPTER *pAd,
    struct wifi_dev *wdev,
    UCHAR type, UCHAR sub_type,
    UCHAR *tmac_buf,
    union _HTTRANSMIT_SETTING *TransmitSet,
    ULONG frmLen)
```

**调用逻辑**——填充 `MAC_TX_INFO` 结构体并写入 TMAC 缓冲区：
```c
// 基本帧类型
mac_info.Type = type;
mac_info.SubType = sub_type;
mac_info.FRAG = FALSE;
mac_info.CFACK = FALSE;
mac_info.InsTimestamp = TRUE;
mac_info.AMPDU = FALSE;
mac_info.BM = 1;                // 广播/多播
mac_info.Ack = FALSE;
mac_info.BASize = 0;

// WCID / 速率
mac_info.WCID = wdev->bss_info_argument.bmc_wlan_idx;
mac_info.SW_WCID = wdev->tr_tb_idx;       // 用于 SW_CONNECT_SUPPORT
mac_info.Length = frmLen;
mac_info.TID = 0;
mac_info.TxRate = 0;
mac_info.Txopmode = IFS_HTTXOP;
mac_info.hdr_len = 24;                     // 标准 802.11 头长度

// 索引
mac_info.bss_idx = wdev->func_idx;
mac_info.SpeEn = 1;
mac_info.TxSPriv = wdev->func_idx;
mac_info.OmacIdx = wdev->OmacIdx;
mac_info.txpwr_offset = wdev->mgmt_txd_txpwr_offset;

// Beacon vs 非 Beacon
if ((type == FC_TYPE_MGMT) && (sub_type == SUBTYPE_BEACON)) {
    mac_info.NSeq = TRUE;                  // 硬件生成序列号
    mac_info.q_idx = MAC_TXQ_IDX_BCN;     // Beacon 队列
    #ifdef BCN_PROTECTION_SUPPORT
    if (chip_cap->bcn_prot_sup == BCN_PROT_EN_HW_MODE)
        mac_info.prot = 2;                 // HW 保护模式
    #endif
} else {
    mac_info.NSeq = FALSE;                 // 软件管理序列号
    mac_info.q_idx = MAC_TXQ_IDX_ALTX0;   // ALTX 队列
}

mac_info.IsOffloadPkt = TRUE;
mac_info.Preamble = LONG_PREAMBLE;
mac_info.IsAutoRate = FALSE;

NdisZeroMemory(tmac_buf, sizeof(TMAC_TXD_L));
asic_write_tmac_info_fixed_rate(pAd, wdev, tmac_buf, &mac_info, TransmitSet);

#ifdef CFG_BIG_ENDIAN
if (IS_HIF_TYPE(pAd, HIF_MT))
    MTMacInfoEndianChange(pAd, tmac_buf, TYPE_TXWI, sizeof(TMAC_TXD_L));
#endif
```

**返回值处理**：`VOID`。

**异常路径**：
- `wdev` 关联的 `bss_info_argument.bmc_wlan_idx` 或 `tr_tb_idx` 无效 → **无检查**
- `chip_cap->bcn_prot_sup` 读取 → 受 `BCN_PROTECTION_SUPPORT` 条件编译保护
- 大端转换（`CFG_BIG_ENDIAN` + `HIF_MT`）→ 条件编译路径
- `asic_write_tmac_info_fixed_rate()` — **外部边界**：写入硬件 TMAC 信息

**关键变量**：
- `MAC_TX_INFO mac_info` — 局部结构体，零初始化后逐字段赋值
- `TMAC_TXD_L` — TMAC TXD 长格式的结构体大小

**外部依赖**：
- `MAC_TXQ_IDX_BCN = 0x12` 定义于 `include/chip/mac_mt/mt_mac.h:128`
- `MAC_TXQ_IDX_ALTX0` — ALTX0 队列索引
- `BCN_PROT_EN_HW_MODE`, `BCN_PROTECTION_SUPPORT` — Beacon protection 枚举 + 条件编译
- `asic_write_tmac_info_fixed_rate()` — 有源码实现（可能位于 `chip/` 层具体芯片实现中）
- `CFG_BIG_ENDIAN` — 大端平台条件编译

---

### B-16：`check_entry_wcid_type()` — Entry WCID 类型判断（307-347）

**入口**：`mt_cmm_mac.c:307-347`

```c
enum entry_wcid_type check_entry_wcid_type(
    RTMP_ADAPTER *pAd, MAC_TABLE_ENTRY *entry)
```

**调用逻辑**——多级条件判断链：

```c
// 1. APCLI / STA 模式的 Peer AP
#if defined(APCLI_SUPPORT) || defined(CONFIG_STA_SUPPORT)
    if (entry && IS_ENTRY_PEER_AP(entry))
        return WARP_512 ? WCID_MATCH_SHIFT : WCID_MATCH_NORMAL;
#endif

// 2. MAC_REPEATER 模式的 Repeater
#ifdef MAC_REPEATER_SUPPORT
    if (entry && IS_ENTRY_REPEATER(entry))
        return WCID_MATCH_NORMAL;
#endif

// 3. MWDS / A4_CONN 模式的 A4 转发
#if defined(MWDS) || defined(A4_CONN)
    if (entry && IS_ENTRY_A4(entry))
        return WARP_512 ? WCID_MATCH_SHIFT : WCID_MATCH_NORMAL;
#endif

// 4. MBSS_AS_WDS_AP + CLIENT_WDS
#ifdef MBSS_AS_WDS_AP_SUPPORT
    #ifdef CLIENT_WDS
    if (entry && IS_ENTRY_CLIWDS(entry))
        return WCID_MATCH_NORMAL;
    #endif
#endif

// 5. WDS
#ifdef WDS_SUPPORT
    if (entry && IS_ENTRY_WDS(entry))
        return WCID_MATCH_NORMAL;
#endif

// 6. 默认
return WCID_NO_MATCH;
```

**返回值处理**：
- `WCID_MATCH_SHIFT`（0x02）— WARP512 模式下偏移匹配
- `WCID_MATCH_NORMAL`（0x01）— 普通匹配
- `WCID_NO_MATCH`（0x00）— 不匹配（默认）

**异常路径**：
- `entry == NULL` → 每个条件都检查了 `entry &&`，安全返回 `WCID_NO_MATCH`
- 多个条件同时满足 → `return` 立即退出，按**代码顺序**（1→5）决定优先级

**条件编译交叉矩阵**：该函数同时依赖 6 个条件编译宏 + 1 个运行时 flag（`pAd->Warp512Support`），共产生 2^6 × 2 = 128 种组合路径。

| 宏 | 行号 | 影响 |
|---|---|---|
| `APCLI_SUPPORT` | 311 | STA 模式 Peer AP 检测 |
| `CONFIG_STA_SUPPORT` | 311 | 同上 |
| `WARP_512_SUPPORT` | 313, 327 | 二级分支：WCID_SHIFT vs NORMAL |
| `MAC_REPEATER_SUPPORT` | 320 | Repeater 模式 |
| `MWDS` | 324 | A4 转发（Wireless Distribution System） |
| `A4_CONN` | 324 | A4 连接 |
| `MBSS_AS_WDS_AP_SUPPORT` | 334 | 多 BSS WDS AP |
| `CLIENT_WDS` | 335 | 客户端 WDS |
| `WDS_SUPPORT` | 340 | 标准 WDS |

**外部依赖**：
- `enum entry_wcid_type` 定义于 `include/chip/mac_mt/mt_mac.h:136-138`：
  ```c
  WCID_NO_MATCH = 0x00,
  WCID_MATCH_NORMAL = 0x01,
  WCID_MATCH_SHIFT = 0x02
  ```
- `IS_ENTRY_PEER_AP()`, `IS_ENTRY_REPEATER()`, `IS_ENTRY_A4()`, `IS_ENTRY_CLIWDS()`, `IS_ENTRY_WDS()` — entry 类型判断宏

---

## 汇总

### 1. 调用链总条数

| 编号 | 入口 | 类型 | 行范围 |
|---|---|---|---|
| A-01 | 文件头 + 守卫 | 条件编译 | 1-18 |
| A-02 | `bmac_wmm_swq_2_hw_ac_que` | 静态数据表 | 20-45 |
| A-03 | `mtb_dump_rmac_info` | 函数（带 TODO） | 47-78 |
| A-04 | `mtb_dump_rxinfo` | 函数 | 80-129 |
| A-05 | `mtb_dump_rmac_info_for_ICVERR` | 函数（被注释） | 131-155 |
| A-06 | `mtb_txpower_boost_v2` | 函数 | 157-173 |
| A-07 | `mtb_txpower_boost_ctrl_v2` | 函数 | 175-186 |
| A-08 | `mtb_txpower_boost_info_v2` | 函数 | 188-211 |
| A-09 | `mtb_txpower_boost_profile_v2` | 函数 | 213-233 |
| A-10 | 文件尾 | 条件编译 | 234-236 |
| B-01 | 文件头 + 包含 | 条件编译 | 1-18 |
| B-02 | `tmi_rate_map_cck_lp` | 静态数据表 | 20-27 |
| B-03 | `tmi_rate_map_cck_sp` | 静态数据表 | 29-35 |
| B-04 | `tmi_rate_map_ofdm` | 静态数据表 | 37-48 |
| B-05 | `cck_fr_rate_idx_map` | 静态数据表 | 50-61 |
| B-06 | `ofdm_fr_rate_idx_map` | 静态数据表 | 63-73 |
| B-07 | `transmit_to_fr_idx` | 函数 | 75-102 |
| B-08 | `altx_filter_list` | 静态数据表 | 104-115 |
| B-09 | `pkt_ft_str` / `hdr_fmt_str` | 静态字符串表 | 117-123 |
| B-10 | `rmac_info_type_str` / `rxd_pkt_type_str` | 静态表 + 函数 | 125-140 |
| B-11 | `in_altx_filter_list` | 函数 | 142-163 |
| B-12 | `valid_broadcast_mgmt_in_acq` | 函数 | 165-181 |
| B-13 | `mt_ct_get_hw_resource_free_num` | 函数（条件编译） | 183-223 |
| B-14 | `ComposePsPoll` | 函数 | 225-241 |
| B-15 | `write_tmac_info_offload_pkt` | 函数 | 243-305 |
| B-16 | `check_entry_wcid_type` | 函数 | 307-347 |

总计：**26 条调用链**

### 2. 涉及文件清单（含行号范围）

| 文件 | 行范围 | 角色 |
|---|---|---|
| `chip/mac_mt/mt_bmac.c` | 1-236 | 追溯主体 A |
| `chip/mt_cmm_mac.c` | 1-347 | 追溯主体 B |
| `include/chip/mac_mt/dmac/mt_dmac.h` | 107, 142 | `TxQ_IDX_AC0` 定义 |
| `include/chip/mac_mt/mt_mac.h` | 128, 136-138 | `MAC_TXQ_IDX_BCN`, `wcrid_type` 枚举 |
| `include/hw_ctrl/phy/txpwr/txpwr.h` | 303, 334, 337, 339 | `POWER_*` 枚举、`gPwrBstString` 声明、`POWER_BOOST_PARA_V2` 结构体 |
| `hw_ctrl/phy/txpwr/txpwr.c` | — | `gPwrBstString` 定义 |
| `common/cmm_cfg.c` | — | `gPwrBstString` 引用 |
| `include/rtmp_def.h` | 735 | `WCID_NO_MATCHED` 宏 |

### 3. 有条件声明无定义的函数

| 函数 | 文件 | 行号 | 状态 |
|---|---|---|---|
| `dump_rmac_info_txs()` | `mt_bmac.c` | 61 | TODO #1，声明被注释 |
| `dump_rmac_info_rxv()` | `mt_bmac.c` | 63 | TODO #1，声明被注释 |
| `dump_rmac_info_rfb()` | `mt_bmac.c` | 69 | TODO #1，声明被注释 |
| `dump_rmac_info_tmr()` | `mt_bmac.c` | 72 | TODO #1，声明被注释 |
| `asic_write_tmac_info_fixed_rate()` | `mt_cmm_mac.c` | 299 | 有源码——未在本仓找到实现 |

### 4. 条件编译宏出现位置汇总

| 宏 | 文件 | 行号 | 影响范围 |
|---|---|---|---|
| `MT_BMAC` | `mt_bmac.c` | 14, 236 | 全文守卫 |
| `TX_POWER_CONTROL_SUPPORT_V2` | `mt_bmac.c` | 157, 234 | A-06 ~ A-09 全部 TX power v2 功能 |
| `CUT_THROUGH` | `mt_cmm_mac.c` | 183, 223 | B-13 `mt_ct_get_hw_resource_free_num` |
| `BCN_PROTECTION_SUPPORT` | `mt_cmm_mac.c` | 285, 288 | B-15 Beacon protection 子分支 |
| `CFG_BIG_ENDIAN` | `mt_cmm_mac.c` | 301 | B-15 大端转换 |
| `APCLI_SUPPORT` | `mt_cmm_mac.c` | 311 | B-16 |
| `CONFIG_STA_SUPPORT` | `mt_cmm_mac.c` | 311 | B-16 |
| `WARP_512_SUPPORT` | `mt_cmm_mac.c` | 313, 327 | B-16 WCID_SHIFT 二级分支 |
| `MAC_REPEATER_SUPPORT` | `mt_cmm_mac.c` | 320 | B-16 |
| `MWDS` | `mt_cmm_mac.c` | 324 | B-16 |
| `A4_CONN` | `mt_cmm_mac.c` | 324 | B-16 |
| `MBSS_AS_WDS_AP_SUPPORT` | `mt_cmm_mac.c` | 334 | B-16 |
| `CLIENT_WDS` | `mt_cmm_mac.c` | 335 | B-16 |
| `WDS_SUPPORT` | `mt_cmm_mac.c` | 340 | B-16 |

### 5. 所有函数指针注册和调用位置

本追溯覆盖的两个文件中**没有**函数指针（函数指针变量或 ops 成员调用）的直接注册或调用。所有跨模块调用使用**直接函数调用**：

| 调用 | 所属文件 | 行号 | 目标 |
|---|---|---|---|
| `TxPwrUpCtrl()` | `mt_bmac.c` | 170 | 可能为函数指针，待确认 |
| `asic_write_tmac_info_fixed_rate()` | `mt_cmm_mac.c` | 299 | 可能为函数指针，待确认 |

### 6. 所有返回值没被检查的地方

| 位置 | 文件 | 行号 | 调用 | 问题 |
|---|---|---|---|---|
| `snprintf` 错误仅打印，不改变控制流 | `mt_bmac.c` | 199-201 | `snprintf → os_snprintf_error` | 不截断、不终止 |
| `transmit_to_fr_idx` 越界访问 | `mt_cmm_mac.c` | 86, 91 | `cck_fr_rate_idx_map[mcs]` / `ofdm_fr_rate_idx_map[mcs]` | 无数组边界检查 |
| `in_altx_filter_list` NULL 指针 | `mt_cmm_mac.c` | 145, 153-156 | `pHeader->FC.SubType`, `*ptr` | 无 NULL 检查 |
| `valid_broadcast_mgmt_in_acq` NULL 指针 | `mt_cmm_mac.c` | 169, 174 | `pHeader->FC.SubType`, `*ptr` | 无 NULL 检查 |
| `ComposePsPoll` NULL 指针 | `mt_cmm_mac.c` | 235-240 | `NdisZeroMemory`, `pPsPollFrame->FC.Type` 等 | 无 NULL 检查 |

### 7. 所有错误被静默消耗的地方

| 位置 | 文件 | 行号 | 行为 |
|---|---|---|---|
| `mtb_txpower_boost_ctrl_v2` 参数越界 | `mt_bmac.c` | 184 | 仅打印错误日志，**不返回错误码** |
| `mtb_txpower_boost_profile_v2` key 未找到 | `mt_bmac.c` | 221 | 跳过迭代，**无日志** |
| `mtb_txpower_boost_profile_v2` 参数过多 | `mt_bmac.c` | 229-230 | 打印日志但**不截断、不回滚** |
| `transmit_to_fr_idx` 未知 phymode | `mt_cmm_mac.c` | 96-97 | 打印日志 + 返回 `FR_OFDM_6M` fallback |
| `mt_ct_get_hw_resource_free_num` wdev 为 NULL | `mt_cmm_mac.c` | 196 | `band_idx = 0` fallback，**无日志** |

### 8. 涉及的其他模块名称

| 模块 | 说明 |
|---|---|
| **hw_ctrl/phy/txpwr** | TX 功率控制——`POWER_BOOST_PARA_V2`, `gPwrBstString`, `TxPwrUpCtrl()` |
| **hif/pci** | PCIe HIF 层——`mt_ct_get_hw_resource_free_num` 中的 ring/token 管理 |
| **chip/mac_mt/dmac** | DMAC 层——`TxQ_IDX_AC*` 和 `RMAC_RXD_0_UNION` 定义 |
| **chip/mac_mt (mt_mac.h)** | MAC 公共定义——`WCID_*` 枚举、`MAC_TXQ_IDX_*` |
| **common** | 公共配置——`cmm_cfg.c` 中引用 `gPwrBstString` |

---

## TODO 清单

1. **`TODO #1`**（`mt_bmac.c:58-77`）：RMAC RXD 类型分支 switch-case 全部被注释，`mtb_dump_rmac_info` 当前仅打印 raw dump，不按类型分派解析。
2. **`TODO #2`**（`mt_bmac.c:134-154`）：`mtb_dump_rmac_info_for_ICVERR` 整个函数体被注释，ICV 错误调试路径不可用。
3. **`transmit_to_fr_idx` 数组越界风险**（`mt_cmm_mac.c:86, 91`）：CCK MCS 范围 0-7 但 `cck_fr_rate_idx_map` 大小仅 8（且有空洞），外部传入 `mcs > 7` 导致越界读取；OFDM 同理。
4. **NULL 指针解引用**（`mt_cmm_mac.c`）：`in_altx_filter_list`、`valid_broadcast_mgmt_in_acq`、`ComposePsPoll` 均未检查入参是否为 NULL。
5. **`mtb_txpower_boost_info_v2` 参数 `ePowerBoostRateType` 未使用**（`mt_bmac.c:188`）：函数签名声明参数但函数体完全忽略，固定遍历全部类别。
