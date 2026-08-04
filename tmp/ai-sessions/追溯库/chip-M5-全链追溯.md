# 全链追溯报告：chip/M5 层 — mt_bmac.c + mt_cmm_mac.c

> 追溯时间：2026-07-11
> 代码源：MediaTek SDK mt_wifi7 (Ralink NDIS 架构)
> 内核版本：Linux 6.6 (WiFi 7)
> 追溯深度：到有源码/硬件寄存器/函数指针分发

---

## 一、文件总览

| 文件 | 路径 | 行数 | 编译条件 |
|------|------|------|----------|
| F1 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mac_mt/mt_bmac.c` | 236 | `#ifdef MT_BMAC` |
| F2 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt_cmm_mac.c` | 347 | 无条件（始终编译） |

**F1 条件编译门**：整个文件被 `#ifdef MT_BMAC ... #endif` 包裹。若 `MT_BMAC` 未定义，全部代码被跳过。  
**F2 无文件级条件编译门**：仅内部函数有条件编译块。

---

## 二、调用链详细追溯

---

### 调用链编号-01：`mtb_dump_rmac_info` — RMAC 信息转储

**入口**：`mt_bmac.c:47` — `VOID mtb_dump_rmac_info(RTMP_ADAPTER *pAd, UCHAR *rmac_info)`

**注册点（函数指针赋值）**：
- `mt7992.c:13458` → `arch_ops->dump_rmac_info = mtb_dump_rmac_info;`
- `mt7990.c:12552` → `arch_ops->dump_rmac_info = mtb_dump_rmac_info;`

**调用者（通过 arch_ops 函数指针转发）**：
- `hw_ctrl/cmm_asic.c:3937-3938` → `asic_dump_rmac_info()` 包装函数
  ```c
  if (arch_ops->dump_rmac_info)
      return arch_ops->dump_rmac_info(pAd, rmac_info);
  ```
- `asic_dump_rmac_info` 的调用者待追溯（外部）

**调用链**：
```
[调用者] → asic_dump_rmac_info(cmm_asic.c:3933)
    → [arch_ops->dump_rmac_info] → mtb_dump_rmac_info(mt_bmac.c:47)
        → RMAC_RX_PKT_TYPE(rxd_0->word) [宏，mt_fmac.h:249]
            - 展开: (((_x) & RMAC_RXD_0_PKT_TYPE_MASK) >> 27)
            - 掩码: RMAC_RXD_0_PKT_TYPE_MASK = 0x1f << 27 (5位)
            - 注意: mt_dmac.h:630 有同名宏但 shift=29 (3位)，当前文件走 fmac 版本
        → hex_dump_always("RawData", rmac_info, 50) [debug.h:446 声明，外部边界]
        → MTWF_DBG(pAd, DBG_CAT_RX, CATRX_RXINFO, DBG_LVL_DEBUG, ...) [debug.h 宏]
            - 有 DBG_ENHANCE → mtwf_dbg_prt() (有源码)
            - 仅 DBG → MTWF_PRINT (printk/pr_cont)
            - 无 DBG → 空操作
        → rxd_pkt_type_str(pkt_type) [mt_cmm_mac.c:134]
    → 返回 void
```

**返回值处理**：VOID，无返回值

**异常路径**：
- 函数体内无安全检查
- 入参 `rmac_info` 为裸指针，未做 NULL 校验
- `RMAC_RX_PKT_TYPE` 宏对输入做位运算，不校验输入有效性
- `rxd_pkt_type_str` 内部：`pkt_type >= 0 && pkt_type <= 0x04` 则查表，否则返回 `rmac_info_type_str[5]`（"Unknown"）

**关键变量**：
- `rxd_0` (line 52): 从 `rmac_info` 强制转换的 `union _RMAC_RXD_0_UNION *`
  - 定义在 `mt_dmac.h:831`：包含 `TxSD0`、`RxD0`、`RxvD0`、`TmrD0` 子结构 + `word`（UINT32）
- `pkt_type` (line 50): UINT32，从 rxd_0->word 提取的包类型

**函数指针注册结构体**：`struct _RTMP_ARCH_OP` 定义在 `include/hw_ctrl/cmm_asic.h:620-666`

**TODO 块**：第58-77行是一个完整注释掉的 `switch(pkt_type)`，对应 5 种包类型的 dispatch 被废弃。TODO #1 标注。

---

### 调用链编号-02：`mtb_dump_rxinfo` — RxInfo 结构体字段打印

**入口**：`mt_bmac.c:80` — `VOID mtb_dump_rxinfo(RTMP_ADAPTER *pAd, UCHAR *rxinfo)`

**注册点**：
- `mt7992.c:13459` → `arch_ops->dump_rx_info = mtb_dump_rxinfo;`
- `mt7990.c:12553` → `arch_ops->dump_rx_info = mtb_dump_rxinfo;`

**调用者**：
- `hw_ctrl/cmm_asic.c:3945-3946` → `asic_dump_rxinfo()` 包装函数
  ```c
  if (arch_ops->dump_rx_info)
      return arch_ops->dump_rx_info(pAd, rmac_info);
  ```

**调用链**：
```
[调用者] → asic_dump_rxinfo(cmm_asic.c:3941)
    → [arch_ops->dump_rx_info] → mtb_dump_rxinfo(mt_bmac.c:80)
        → hex_dump("RxInfo Raw Data", (UCHAR *)pRxInfo, sizeof(struct _RXINFO_STRUC))
            [debug.h:443 声明，外部边界]
        → MTWF_DBG(...) × 26行，逐字段打印 RxInfo 结构体
    → 返回 void
```

**返回值处理**：VOID

**异常路径**：
- 入参 `rxinfo` 未做 NULL 校验
- 强制转换 `(struct _RXINFO_STRUC *)rxinfo` 无对齐/有效性检查

**关键变量**：
- `pRxInfo` (line 82)：`struct _RXINFO_STRUC *`
  - 定义在 `include/hw_ctrl/wlan_tr.h:301`
  - 位域结构：BA, DATA, NULLDATA, FRAG, U2M, Mcast, Bcast, MyBss, Crc, CipherErr(2bit), AMSDU, HTC, RSSI, L2PAD, AMPDU, Decrypted, BssIdx3, wapi_kidx, pn_len(3bit), sw_fc_type0/1, probe_rsp, beacon 等

---

### 调用链编号-03：`mtb_dump_rmac_info_for_ICVERR` — ICVERR 专用转储（死代码）

**入口**：`mt_bmac.c:131` — `VOID mtb_dump_rmac_info_for_ICVERR(RTMP_ADAPTER *pAd, UCHAR *rmac_info)`

**注册点**（但函数体为空）：
- `mt7992.c:13460` → `arch_ops->dump_rmac_info_for_icverr = mtb_dump_rmac_info_for_ICVERR;`
- `mt7990.c:12554` → `arch_ops->dump_rmac_info_for_icverr = mtb_dump_rmac_info_for_ICVERR;`

**调用者**：
- `hw_ctrl/cmm_asic.c:3961-3962` → `asic_dump_rmac_info_for_ICVERR()` 包装函数

**状态**：**整个函数体被 `/* TODO #2 */` 注释块包裹**（第134-154行）。实际执行时函数体为空，仅返回。

**关键发现**：
- 注释块中引用了 `IS_HIF_TYPE(pAd, HIF_MT)` — 说明该函数原本只对 HIF_MT 类型设备生效
- 注释块中访问 `rxd_grp_0` 结构的 rxd_1/rxd_2/rxd_3 字段，解析 HTC/UC2ME/MC/BC/WlanIndex/SEC Mode/FCS Error 等

---

### 调用链编号-04：`mtb_txpower_boost_v2` — V2 功率提升表批量配置

**入口**：`mt_bmac.c:158` — `VOID mtb_txpower_boost_v2(struct _RTMP_ADAPTER *pAd, UCHAR ucBandIdx)`

**编译条件**：`#ifdef TX_POWER_CONTROL_SUPPORT_V2`（第157行）

**注册点**：
- `mt7992.c:13477` → `arch_ops->arch_txpower_boost = mtb_txpower_boost_v2;`
- `mt7990.c:12572` → `arch_ops->arch_txpower_boost = mtb_txpower_boost_v2;`

**调用者**：
- `ap/ap.c:1256-1257`：
  ```c
  if (arch_ops && arch_ops->arch_txpower_boost)
      arch_ops->arch_txpower_boost(pAd, ucBandIdx);
  ```
  该调用发生在 AP 初始化流程中。

**调用链**：
```
[ap/ap.c:1256] → [arch_ops->arch_txpower_boost] → mtb_txpower_boost_v2(mt_bmac.c:158)
    → 参数校验: ucBandIdx >= CFG_WIFI_RAM_BAND_NUM (3, rtmp_def.h:1988)
        → 越界则 LOG 错误并 return (第163-166行)
    → for 循环 i = POWER_UP_CATE_V2_CCK(0) .. POWER_UP_CATE_V2_NUM-1:
        → TxPwrUpCtrl(pAd, ucBandIdx, i, pwrBst[i].pwrUpCatRateVal, pwrBst[i].catSize)
            [声明: rtmp.h:12978]
            [实现: cmm_info.c:21568-21583]
                → MtCmdTxPwrUpCtrl(pAd, ucBandIdx, cPwrUpCat, cPwrUpValue, cPwrUpValLen)
                    [声明: txpwr.h:357]
                    [实现: hw_ctrl/phy/txpwr/txpwr.c:166-186]
                        #ifdef WIFI_UNIFIED_COMMAND
                        → UniCmdTxPwrUpCtrl(pAd, ...) [cmm_fw_uni_cmd.c:26520, 闭源FW命令边界]
                        #else
                        → 构造 CMD_POWER_BOOST_TABLE_CTRL_T 结构体
                        → 通过 cmd_msg 发送固件命令 (外部边界)
                        #endif
                → 返回: MtCmdTxPwrUpCtrl 结果 == RETURN_STATUS_TRUE(0) 则 fgStatus=TRUE
            → TxPwrUpCtrl 返回值未被 mtb_txpower_boost_v2 检查
    → 返回 void
```

**返回值处理**：VOID——调用者不检查 `TxPwrUpCtrl` 的返回值，静默丢弃。

**异常路径**：
- Line 163-166：`ucBandIdx >= CFG_WIFI_RAM_BAND_NUM(3)` 则直接 return，不执行任何功率配置
- 没有带内错误传播机制

**关键变量**：
- `pwrBst` (line 161)：`struct POWER_BOOST_PARA_V2 *`，指向 `pAd->CommonCfg.PowerBoostParamV2`
- `POWER_BOOST_PARA_V2` 定义在 `txpwr.h:339-343`：含 `pwrUpCatRateVal[POWER_UP_CATEGORY_RATE_NUM_V2]` 和 `catSize`
- `POWER_UP_CATE_V2_NUM`：enum 中最后一项，值约 31（从 EHT996X3_484 = 30 递增而来）
- `POWER_UP_CATE_V2_CCK` = 0

**调用链编号-04 相关常量**：
- `CFG_WIFI_RAM_BAND_NUM = 3`（`rtmp_def.h:1988`）

---

### 调用链编号-05：`mtb_txpower_boost_ctrl_v2` — 单类别功率提升控制

**入口**：`mt_bmac.c:175` — `VOID mtb_txpower_boost_ctrl_v2(struct _RTMP_ADAPTER *pAd, CHAR cPwrUpCat, PUCHAR pcPwrUpValue)`

**编译条件**：`#ifdef TX_POWER_CONTROL_SUPPORT_V2`

**注册点**：
- `mt7992.c:13478` → `arch_ops->arch_txpower_boost_ctrl = mtb_txpower_boost_ctrl_v2;`
- `mt7990.c:12573` → `arch_ops->arch_txpower_boost_ctrl = mtb_txpower_boost_ctrl_v2;`

**调用者**：
- `common/cmm_cfg.c:10049-10050`：
  ```c
  if (arch_ops && arch_ops->arch_txpower_boost_ctrl)
      arch_ops->arch_txpower_boost_ctrl(pAd, u1PwrUpCat, cPwrUpValue);
  ```
- `common/cmm_cfg.c:10122-10123`：同上，不同调用路径

**调用链**：
```
[cmm_cfg.c:10049] → [arch_ops->arch_txpower_boost_ctrl] → mtb_txpower_boost_ctrl_v2(mt_bmac.c:175)
    → 参数检查: cPwrUpCat ∈ [POWER_UP_CATE_V2_CCK, POWER_UP_CATE_V2_NUM)
        → 合法: os_move_mem(pwrBst[cPwrUpCat].pwrUpCatRateVal, pcPwrUpValue, sizeof(CHAR)*catSize)
            [声明: mt_os_util.h:44]
            [实现: 常见于 os/linux/ 下, 最终 memcpy]
        → 非法: MTWF_DBG 错误日志
    → 返回 void
```

**返回值处理**：VOID

**异常路径**：
- Line 180：`cPwrUpCat` 超出合法范围 → 仅打印错误日志，不做任何操作
- 日志使用 `DBG_LVL_ERROR` 级别

---

### 调用链编号-06：`mtb_txpower_boost_info_v2` — 功率提升信息打印

**入口**：`mt_bmac.c:188` — `BOOLEAN mtb_txpower_boost_info_v2(struct _RTMP_ADAPTER *pAd, enum POWER_BOOST_TABLE_CATEGORY_V2 ePowerBoostRateType)`

**编译条件**：`#ifdef TX_POWER_CONTROL_SUPPORT_V2`

**注册点**：
- `mt7992.c:13479` → `arch_ops->arch_txpower_boost_info_V2 = mtb_txpower_boost_info_v2;`
- `mt7990.c:12574` → `arch_ops->arch_txpower_boost_info_V2 = mtb_txpower_boost_info_v2;`

**调用者**：
- `common/cmm_info.c:22033-22034`：
  ```c
  if (arch_ops && arch_ops->arch_txpower_boost_info_V2) {
      if (!arch_ops->arch_txpower_boost_info_V2(pAd, 0))
  ```

**调用链**：
```
[cmm_info.c:22033] → [arch_ops->arch_txpower_boost_info_V2] → mtb_txpower_boost_info_v2(mt_bmac.c:188)
    → for i = POWER_UP_CATE_V2_CCK(0) .. POWER_UP_CATE_V2_NUM-1:
        → MTWF_PRINT("%s:\n", gPwrBstString[i])  — 打印类别名称字符串
        → 内层 for j = 0 .. pwrBst[i].catSize-1:
            → snprintf(mcsStr, MCS_STRLEN, "M%d", j)
            → os_snprintf_error(MCS_STRLEN, sRet)
                [rtmp.h:13461] 内联: return res < 0 || (unsigned int)res >= size;
                → 若 snprintf 失败则 MTWF_DBG 错误日志，但继续执行
            → MTWF_PRINT("%4s", mcsStr)
        → MTWF_PRINT("\n")
        → 内层 for j: MTWF_PRINT("%4d", pwrBst[i].pwrUpCatRateVal[j])
        → MTWF_PRINT("\n")
    → return TRUE
```

**返回值处理**：始终返回 `TRUE`（line 210）。`ePowerBoostRateType` 入参**未被使用**。

**异常路径**：
- `snprintf` 错误仅记录日志，不改变返回值
- 函数永远返回 TRUE，调用者的 `!arch_ops->arch_txpower_boost_info_V2(...)` 条件**永远不会触发**错误处理路径

**关键变量**：
- `MCS_STRLEN = 16`（line 190，局部宏）
- `gPwrBstString`：`extern CHAR *gPwrBstString[POWER_UP_CATE_V2_NUM]`（`txpwr.h:337`）

---

### 调用链编号-07：`mtb_txpower_boost_profile_v2` — 从 profile 解析功率提升参数

**入口**：`mt_bmac.c:213` — `VOID mtb_txpower_boost_profile_v2(struct _RTMP_ADAPTER *pAd, RTMP_STRING *tmpbuf, RTMP_STRING *pBuffer)`

**编译条件**：`#ifdef TX_POWER_CONTROL_SUPPORT_V2`

**注册点**：
- `mt7992.c:13480` → `arch_ops->arch_txpower_boost_profile = mtb_txpower_boost_profile_v2;`
- `mt7990.c:12575` → `arch_ops->arch_txpower_boost_profile = mtb_txpower_boost_profile_v2;`

**调用者**：
- `profiles/cmm_profile.c:5845-5846`：
  ```c
  if (arch_ops && arch_ops->arch_txpower_boost_profile)
      arch_ops->arch_txpower_boost_profile(pAd, tmpbuf, pBuffer);
  ```

**调用链**：
```
[cmm_profile.c:5845] → [arch_ops->arch_txpower_boost_profile] → mtb_txpower_boost_profile_v2(mt_bmac.c:213)
    → for i = POWER_UP_CATE_V2_CCK(0) .. POWER_UP_CATE_V2_NUM-1:
        → RTMPGetKeyParameter(gPwrBstString[i], tmpbuf, 32, pBuffer, TRUE)
            [mt_profile.h:30 声明]
            → 从 profile 缓冲区提取 key 对应的 value
            → 若 key 存在:
                → rstrtok(tmpbuf, ":") 分割 token
                    [rtmp.h:11403 声明]
                → os_str_tol(value, 0, 10) 转十进制整数
                    [mt_os_util.h:102 声明]
                → 写入 pwrBst[i].pwrUpCatRateVal[j]
            → 若 token 数量超过 catSize: 打印错误日志但继续
    → 返回 void
```

**返回值处理**：VOID

**异常路径**：
- Line 229-230：若解析出的 token 数超过 `pwrBst[i].catSize`，打印错误日志提示参数过多，但不截断也不停止
- `RTMPGetKeyParameter` 返回值未被检查（key 不存在就跳过该类别，静默忽略）

---

### 调用链编号-08：`bmac_wmm_swq_2_hw_ac_que` — WMM 软件队列到硬件 AC 映射表

**类型**：`static const UCHAR [4][4]`（数据表，非函数）

**定义**：`mt_bmac.c:20-45`

**使用情况**：**本文件内未被引用**。在仓库中全局搜索仅发现定义处一处命中。可能通过某个未追踪的间接引用方式使用，或属于未使用的预留数据。

**映射关系**：
```
QID_AC_BK(0) → TxQ_IDX_AC0
QID_AC_BE(1) → TxQ_IDX_AC1
QID_AC_VI(2) → TxQ_IDX_AC2
QID_AC_VO(3) → TxQ_IDX_AC3
... 共4组（AC0-AC3, AC10-AC13, AC20-AC23, AC30-AC33）
```

---

### 调用链编号-09：`rxd_pkt_type_str` — RMAC 包类型编号转字符串

**入口**：`mt_cmm_mac.c:134` — `char *rxd_pkt_type_str(INT pkt_type)`

**调用者**（2个文件内，2个文件外）：
- `mt_bmac.c:57`（注释掉的 TODO #1 中也会调用）
- `mt_fmac.c:478`
- `mt_fmac.c:767`
- `mt7992.c:12438`
- `mt7990.c:11579`

**调用链**：
```
[调用者] → rxd_pkt_type_str(mt_cmm_mac.c:134)
    → 若 pkt_type ∈ [0, 4]: 查 rmac_info_type_str[] 表
    → 否则: 返回 rmac_info_type_str[5] = "Unknown" (越界保护)
```

**返回值处理**：返回 `char *` 字符串指针，调用者直接用于 MTWF_DBG 格式化

**异常路径**：
- 入参 pkt_type < 0 或 > 4 时返回 "Unknown"（安全 fallback）

**数据表**（`mt_cmm_mac.c:125-132`）：
```
[0] = "TXS"
[1] = "RXV"
[2] = "RxNormal"
[3] = "DupRFB"
[4] = "TMR"
[5] = "Unknown"
```

---

### 调用链编号-10：`transmit_to_fr_idx` — 传输设置转频率索引

**入口**：`mt_cmm_mac.c:75` — `UCHAR transmit_to_fr_idx(UINT32 transmit)`

**调用者**：
- `ap/ap_data.c:2017`：
  ```c
  tx_blk->fr_tbl_idx = transmit_to_fr_idx(transmit->word);
  ```
- `ap/ap_data.c:2592`、`ap/ap_data.c:2667`
- `mt7990.c:10453`、`mt7990.c:10460`
- `mt7992.c:11403`、`mt7992.c:11410`
- `cmm_fw_uni_cmd.c:332`、`:333`、`:341`

**调用链**：
```
[调用者] → transmit_to_fr_idx(mt_cmm_mac.c:75)
    → union _HTTRANSMIT_SETTING tmpTransmit = {0}; tmpTransmit.word = transmit;
    → phymode = tmpTransmit.field.MODE;
    → mcs = tmpTransmit.field.MCS;
    → switch(phymode):
        case MODE_CCK:   tmpfrIdx = cck_fr_rate_idx_map[mcs]; break;
        case MODE_OFDM:  tmpfrIdx = ofdm_fr_rate_idx_map[mcs]; break;
        default:         MTWF_DBG(..., "unknown PhyMode/Mcs %d/%d"); break;
    → return tmpfrIdx;
```

**返回值处理**：
- CCK 模式：查 `cck_fr_rate_idx_map[]`（8元素），mcs 0-3 = CCK LP，mcs 5-7 = CCK SP，mcs=4 返回 0
- OFDM 模式：查 `ofdm_fr_rate_idx_map[]`（8元素），mcs 0-7 映射
- 默认：tmpfrIdx 初始化为 `FR_OFDM_6M`，打印错误日志

**异常路径**：
- `phymode` 非 CCK/OOFDM → 使用初始值 `FR_OFDM_6M`，打印 `DBG_LVL_ERROR` 日志
- `mcs` 越界：CCK 查表访问越界（无边界检查，数组 `cck_fr_rate_idx_map[8]` 但 mcs 可能 >7），导致**潜在的数组越界读**

**关键常量表**：
- `cck_fr_rate_idx_map[]`（line 50-61）：8元素，index 0-3 CCK LP，5-7 CCK SP，4=0
- `ofdm_fr_rate_idx_map[]`（line 63-73）：8元素，index 0-7 OFDM

---

### 调用链编号-11：`in_altx_filter_list` — 管理帧 ALT-X 过滤检查

**入口**：`mt_cmm_mac.c:142` — `BOOLEAN in_altx_filter_list(HEADER_802_11 *pHeader)`

**调用者**：
- `sta/sta_data.c:145`
- `ap/ap_data.c:730`

**调用链**：
```
[调用者] → in_altx_filter_list(mt_cmm_mac.c:142)
    → 遍历 altx_filter_list[] (10种管理帧子类型)
    → 若 FC.SubType 匹配: return TRUE
    → 若 SUBTYPE_ACTION:
        → 取 header 后第一个字节 = Category
        → 若 CATEGORY_PUBLIC ||
          (CATEGORY_BA && ADDBA_RESP) ||
          (CATEGORY_SPECTRUM && SPEC_CHANNEL_SWITCH)
          → return TRUE
    → return FALSE
```

**返回值处理**：调用者在 `sta_data.c:145` 和 `ap_data.c:730` 中检查返回值，为 TRUE 时认为是可过滤的管理帧类型

**异常路径**：
- `pHeader` 无 NULL 校验（调用者保证？）
- SUBTYPE_ACTION 分支：`ptr += sizeof(HEADER_802_11)` 后若帧长度不足，`*ptr` 为越界读

**数据表**（`altx_filter_list[]`，line 104-115）：
```
SUBTYPE_ASSOC_REQ, SUBTYPE_ASSOC_RSP, SUBTYPE_REASSOC_REQ,
SUBTYPE_REASSOC_RSP, SUBTYPE_PROBE_REQ, SUBTYPE_PROBE_RSP,
SUBTYPE_ATIM, SUBTYPE_DISASSOC, SUBTYPE_AUTH, SUBTYPE_DEAUTH
```

---

### 调用链编号-12：`valid_broadcast_mgmt_in_acq` — 广播管理帧合法性检查

**入口**：`mt_cmm_mac.c:165` — `BOOLEAN valid_broadcast_mgmt_in_acq(HEADER_802_11 *pHeader)`

**调用者**：
- `ap/ap_data.c:775`：
  ```c
  if (... && !valid_broadcast_mgmt_in_acq(pHeader_802_11)) {
      // 非法的广播管理帧处理
  }
  ```

**调用链**：
```
[ap/ap_data.c:775] → valid_broadcast_mgmt_in_acq(mt_cmm_mac.c:165)
    → MAC_ADDR_EQUAL(pHeader->Addr1, BROADCAST_ADDR)
        [宏: rtmp.h:1231 → RTMPEqualMemory → !memcmp(...)]
    → 若非广播地址: return FALSE
    → 若 SUBTYPE_ACTION_NO_ACK:
        → ptr 指向帧体
        → 若 (*ptr == CATEGORY_PROTECTED_EHT) && (*(ptr+1) == EHT_PROT_ACT_LINK_RECOMM)
            → return TRUE
    → return FALSE
```

**返回值处理**：TRUE 表示该广播管理帧在 ACQ 中是合法的（EHT link recommendation），不应被丢弃

**异常路径**：
- `pHeader` 无 NULL 校验
- `MAC_ADDR_EQUAL` 内部调用 `memcmp`，入参无效时行为未定义
- `SUBTYPE_ACTION_NO_ACK` 分支：`ptr += sizeof(HEADER_802_11)` 后无长度校验

---

### 调用链编号-13：`mt_ct_get_hw_resource_free_num` — Cut-Through 硬件资源查询

**入口**：`mt_cmm_mac.c:184` — `INT mt_ct_get_hw_resource_free_num(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, UCHAR resource_idx, UINT32 *free_num, UINT32 *free_token)`

**编译条件**：`#ifdef CUT_THROUGH`（line 183）

**调用者**：
- `common/qm.c:1574`、`qm.c:1579`

**调用链**：
```
[qm.c:1574/1579] → mt_ct_get_hw_resource_free_num(mt_cmm_mac.c:184)
    → hif = hc_get_hif_ctrl(pAd->hdev_ctrl)
        [hdev_ctrl.c:2191] → 返回 &ctrl->hif.cfg (struct _PCI_HIF_T *)
        [EXPORT_SYMBOL(hc_get_hif_ctrl)] — 外部边界
    → tx_ring = pci_get_tx_ring_by_ridx(hif, resource_idx)
        [mt_hif_pci.h:606] 内联: return pci_hif->tx_ring[resource_idx];
        → 无边界检查，resource_idx 越界导致非法地址访问
    → band_idx = (wdev ? HcGetBandByWdev(wdev) : 0)
        [hdev_ctrl.h:118 声明]
    → que = token_tx_get_queue_by_band(cb, band_idx)
        [token.h:185 声明]
    → free_ring_num = pci_get_tx_resource_free_num_nolock(pAd, resource_idx)
        [hif_pci.c:171-183] 内联:
            → tx_ring_size = tx_ring->ring_size
            → free_num = (TxSwFreeIdx > TxCpuIdx)
                ? TxSwFreeIdx - TxCpuIdx - 1
                : TxSwFreeIdx + tx_ring_size - TxCpuIdx - 1
            → 环形缓冲区的可用槽位计算
    → 若 free_ring_num < tx_ring->tx_ring_low_water_mark:
        → pci_inc_resource_full_cnt(pAd, resource_idx)
            [hif_pci.c:188-194]: tx_ring->tx_ring_full_cnt++
        → pci_set_resource_state(pAd, resource_idx, TX_RING_LOW)
            [hif_pci.c:218-229]:
                → 若 state == TX_RING_LOW: set_bit(0, &tx_ring->tx_ring_state)
                → 否则: clear_bit(0, &tx_ring->tx_ring_state)
                → return NDIS_STATUS_SUCCESS
        → return NDIS_STATUS_RESOURCES
    → free_ring_num = free_ring_num - tx_ring->tx_ring_low_water_mark + 1
    → free_token_num = token_tx_get_free_cnt(que)
        [token.h:188 声明]
    → 若 free_token_num < token_tx_get_lwmark(que):
        → token_tx_inc_full_cnt(que)
        → token_tx_set_state(que, TX_TOKEN_LOW)
        → return NDIS_STATUS_FAILURE
    → free_token_num = free_token_num - token_tx_get_lwmark(que) + 1
    → *free_num = MIN(free_ring_num, free_token_num)
    → *free_token = free_token_num
    → return NDIS_STATUS_SUCCESS
```

**返回值处理**（3条路径）：
| 返回值 | 条件 | 含义 |
|--------|------|------|
| `NDIS_STATUS_SUCCESS` | 资源充足 | 正常，*free_num/*free_token 有效 |
| `NDIS_STATUS_RESOURCES` | ring 低水位 | ring 资源不足，调用者应退避 |
| `NDIS_STATUS_FAILURE` | token 低水位 | token 资源不足，调用者应退避 |

**异常路径**：
- `resource_idx` 越界：`pci_get_tx_ring_by_ridx` 不做校验，直接访问 `pci_hif->tx_ring[resource_idx]`
- `wdev` 为 NULL 时使用 `band_idx = 0`（line 196），安全
- 无锁访问：函数名含 `nolock`，调用者需保证持有适当锁

**调用者使用的返回值检查**（`qm.c:1574-1579`）：
```c
ret = mt_ct_get_hw_resource_free_num(pAd, NULL, resource_idx, &free_num, &free_token);
if (ret == NDIS_STATUS_SUCCESS)
    ...
if (ret != NDIS_STATUS_SUCCESS) {
    // 重试或失败处理
    ret = mt_ct_get_hw_resource_free_num(pAd, NULL, resource_idx, &free_num, &free_token);
}
```
返回值被检查 — **正确使用模式**。

---

### 调用链编号-14：`ComposePsPoll` — 构造 PS-Poll 帧

**入口**：`mt_cmm_mac.c:228` — `VOID ComposePsPoll(IN RTMP_ADAPTER *pAd, IN PPSPOLL_FRAME pPsPollFrame, IN USHORT Aid, IN UCHAR *pBssid, IN UCHAR *pTa)`

**调用者**：
- `common/fsm/sta_mgmt_cntl.c:2549`
- `common/fsm/sta_mgmt_sync.c:671`
- `dvt/verification_mode.c:164`

**调用链**：
```
[sta_mgmt_cntl.c:2549] → ComposePsPoll(mt_cmm_mac.c:228)
    → NdisZeroMemory(pPsPollFrame, sizeof(PSPOLL_FRAME))
        [rt_linux.h:512]: memset(Destination, 0, Length) — 内核标准函数
    → pPsPollFrame->FC.Type = FC_TYPE_CNTL;
    → pPsPollFrame->FC.SubType = SUBTYPE_PS_POLL;
    → pPsPollFrame->Aid = Aid | 0xC000;
    → COPY_MAC_ADDR(pPsPollFrame->Bssid, pBssid)
        [rt_linux.h:521]: memcpy((Addr1), (Addr2), MAC_ADDR_LEN)
    → COPY_MAC_ADDR(pPsPollFrame->Ta, pTa)
    → 返回 void
```

**返回值处理**：VOID

**异常路径**：
- `pPsPollFrame`、`pBssid`、`pTa` 无 NULL 校验（调用者保证）
- `NdisZeroMemory` 对 NULL 指针调用 `memset` 导致内核 panic

---

### 调用链编号-15：`write_tmac_info_offload_pkt` — 构造 Offload 包 TMAC 信息

**入口**：`mt_cmm_mac.c:243` — `VOID write_tmac_info_offload_pkt(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, UCHAR type, UCHAR sub_type, UCHAR *tmac_buf, union _HTTRANSMIT_SETTING *TransmitSet, ULONG frmLen)`

**调用者**：
- `ap/ap.c:989`（AP offload 包路径）
- `common/bcn.c:397`（Beacon 帧路径）

**调用链**：
```
[ap/ap.c:989 或 bcn.c:397] → write_tmac_info_offload_pkt(mt_cmm_mac.c:243)
    → chip_cap = hc_get_chip_cap(pAd->hdev_ctrl)
        [hdev_ctrl.h:229 声明]
    → NdisZeroMemory(&mac_info, sizeof(mac_info))
    → 填充 mac_info 的各个字段 (Type, SubType, FRAG, ...)
    → 若 type==FC_TYPE_MGMT && sub_type==SUBTYPE_BEACON:
        mac_info.NSeq = TRUE;
        mac_info.q_idx = MAC_TXQ_IDX_BCN;
        #ifdef BCN_PROTECTION_SUPPORT
        → if chip_cap->bcn_prot_sup == BCN_PROT_EN_HW_MODE
            mac_info.prot = 2; (BEACON_PROTECTION_SUPPORT 条件编译)
        #endif
    → 否则: (非 Beacon)
        mac_info.NSeq = FALSE;
        mac_info.q_idx = MAC_TXQ_IDX_ALTX0;
    → mac_info.IsOffloadPkt = TRUE;
    → NdisZeroMemory(tmac_buf, sizeof(TMAC_TXD_L))
    → asic_write_tmac_info_fixed_rate(pAd, wdev, tmac_buf, &mac_info, TransmitSet)
        [cmm_asic.c:3844-3859]:
            → arch_ops = hc_get_arch_ops(pAd->hdev_ctrl)
            → if arch_ops->write_tmac_info_fixed_rate:
                arch_ops->write_tmac_info_fixed_rate(pAd, wdev, tmac_info, info, pTransmit)
                → 函数指针调用 → 芯片特定实现 (mt7992/mt7990)
            → else: AsicNotSupportFunc(pAd, __func__)
            → if arch_ops->txd_post_process:
                arch_ops->txd_post_process(pAd, tmac_info, info, pTransmit)
                → 函数指针调用 → TXD 后处理
    → #ifdef CFG_BIG_ENDIAN
        → if IS_HIF_TYPE(pAd, HIF_MT):
            [宏: rtmp.h:984] hc_get_hif_type(pAd->hdev_ctrl) == HIF_MT(0x2)
            → MTMacInfoEndianChange(pAd, tmac_buf, TYPE_TXWI, sizeof(TMAC_TXD_L))
                [rtmp.h:8220-8235]:
                → for i=0; i<Length/4; i++: SWAP32(*(((UINT32*)pData)+i))
        → 大小端转换
    → 返回 void
```

**返回值处理**：VOID

**异常路径**：
- `asic_write_tmac_info_fixed_rate` 中的 `write_tmac_info_fixed_rate` 函数指针为 NULL → 调 `AsicNotSupportFunc`（打印告警返回）
- `txd_post_process` 函数指针为 NULL → 静默跳过（line 3855 的 `if` 检查）
- `wdev`、`tmac_buf` 等指针无 NULL 校验
- `chip_cap->bcn_prot_sup` 的值：`#ifdef BCN_PROTECTION_SUPPORT` 条件编译，若未定义则该分支不编译

**条件编译分支**：
1. `#ifdef BCN_PROTECTION_SUPPORT`（line 285-288）：Beacon 硬件保护模式
2. `#ifdef CFG_BIG_ENDIAN`（line 301-304）：大端平台字节序转换

---

### 调用链编号-16：`check_entry_wcid_type` — WCID 类型检查（未使用函数）

**入口**：`mt_cmm_mac.c:307` — `enum entry_wcid_type check_entry_wcid_type(RTMP_ADAPTER *pAd, MAC_TABLE_ENTRY *entry)`

**状态**：**定义但未被任何 .c 文件调用**。仅在 `include/chip/mac_mt/mt_mac.h:431` 有声明。

**内部逻辑**：
```
→ #if defined(APCLI_SUPPORT) || defined(CONFIG_STA_SUPPORT)
    → IS_ENTRY_PEER_AP(entry) → WCID_MATCH_SHIFT 或 WCID_MATCH_NORMAL (取决于 WARP_512_SUPPORT)
→ #ifdef MAC_REPEATER_SUPPORT
    → IS_ENTRY_REPEATER(entry) → WCID_MATCH_NORMAL
→ #if (defined(MWDS)) || (defined(A4_CONN))
    → IS_ENTRY_A4(entry) → WCID_MATCH_SHIFT 或 WCID_MATCH_NORMAL (取决于 WARP_512_SUPPORT)
→ #ifdef MBSS_AS_WDS_AP_SUPPORT && CLIENT_WDS
    → IS_ENTRY_CLIWDS(entry) → WCID_MATCH_NORMAL
→ #ifdef WDS_SUPPORT
    → IS_ENTRY_WDS(entry) → WCID_MATCH_NORMAL
→ return WCID_NO_MATCH
```

**条件编译分支数量**：6 个条件编译块嵌套组合，展开后有 2×2×2×2×2 = 32 种可能的编译路径组合。

---

## 三、报告汇总

### 1. 调用链总条数

**16 条**（编号 01-16），其中：
- 有效调用链：10 条（函数级调用链编号 01-07, 09-10, 13-15）
- 数据表格：1 条（编号 08）
- 工具函数：3 条（编号 11-12, 16）
- 死代码/未使用：2 条（编号 03 TODO 注释块，编号 16 定义未调用）

### 2. 涉及文件清单（含行号范围）

| 文件 | 行号范围 | 角色 |
|------|---------|------|
| `chip/mac_mt/mt_bmac.c` | 20-233 | 源文件 F1（全部） |
| `chip/mt_cmm_mac.c` | 75-346 | 源文件 F2（全部） |
| `include/chip/mac_mt/fmac/mt_fmac.h` | 246-249 | `RMAC_RX_PKT_TYPE` 宏 + `#undef/#define` |
| `include/chip/mac_mt/dmac/mt_dmac.h` | 629-630, 831-837 | 另一定义的 `RMAC_RX_PKT_TYPE` + `_RMAC_RXD_0_UNION` |
| `include/common/debug.h` | 39-484 | `MTWF_DBG` 宏体系、`DBG_LVL_*`、`hex_dump*` 声明 |
| `include/rtmp.h` | 984, 1231, 8220-8235, 8951, 8953, 9399, 11403, 12978, 13461-13464 | `IS_HIF_TYPE`、`MAC_ADDR_EQUAL`、`MTMacInfoEndianChange`、函数声明 |
| `include/hw_ctrl/cmm_asic.h` | 620-666, 882-893 | `RTMP_ARCH_OP` 结构体、`asic_*` 包装函数声明 |
| `include/hw_ctrl/wlan_tr.h` | 301-324 | `_RXINFO_STRUC` 结构体 |
| `include/hw_ctrl/phy/txpwr/txpwr.h` | 302-344, 357 | `POWER_UP_CATE_V2_*` enum、`POWER_BOOST_PARA_V2`、`MtCmdTxPwrUpCtrl` |
| `include/hdev_ctrl.h` | 118, 229, 235, 273 | `HcGetBandByWdev`、`hc_get_chip_cap`、`hc_get_hif_type`、`hc_get_hif_ctrl` |
| `include/os/rt_linux.h` | 512, 516, 521, 683-694 | `NdisZeroMemory`、`RTMPEqualMemory`、`COPY_MAC_ADDR`、`MTWF_PRINT` |
| `include/os/rt_drv.h` | 174, 179, 304 | `RTMPEqualMemory`、`COPY_MAC_ADDR`、`MTWF_PRINT` |
| `include/common/mt_os_util.h` | 44-48, 102 | `os_move_mem`、`os_str_tol` 声明 |
| `include/mt_profile.h` | 30-35 | `RTMPGetKeyParameter` 声明 |
| `include/token.h` | 183-189 | `token_tx_*` 函数声明 |
| `include/hif/mt_hif_pci.h` | 606-609 | `pci_get_tx_ring_by_ridx` 内联实现 |
| `include/chip/mac_mt/mt_mac_pci.h` | 70-78 | `pci_*` 函数声明 |
| `include/chip/mac_mt/bmac/mt_bmac.h` | 236-252 | `mtb_*` 函数声明 |
| `include/chip/mac_mt/mt_mac.h` | 421, 423, 431 | `rxd_pkt_type_str`、`mt_ct_get_hw_resource_free_num`、`check_entry_wcid_type` 声明 |
| `include/rtmp_def.h` | 1988 | `CFG_WIFI_RAM_BAND_NUM` |
| `hw_ctrl/cmm_asic.c` | 3844-3859, 3933-3962 | `asic_write_tmac_info_fixed_rate`、dump 包装函数 |
| `hw_ctrl/hdev_ctrl.c` | 2191-2197 | `hc_get_hif_ctrl` + `EXPORT_SYMBOL` |
| `hw_ctrl/phy/txpwr/txpwr.c` | 166-186 | `MtCmdTxPwrUpCtrl` |
| `common/cmm_info.c` | 21568-21583, 22033-22034 | `TxPwrUpCtrl`、`arch_txpower_boost_info_V2` 调用者 |
| `common/cmm_cfg.c` | 10049-10050, 10122-10123 | `arch_txpower_boost_ctrl` 调用者 |
| `common/qm.c` | 1574-1579 | `mt_ct_get_hw_resource_free_num` 调用者 |
| `common/bcn.c` | 397 | `write_tmac_info_offload_pkt` 调用者（Beacon） |
| `common/fsm/sta_mgmt_cntl.c` | 2549 | `ComposePsPoll` 调用者 |
| `common/fsm/sta_mgmt_sync.c` | 671 | `ComposePsPoll` 调用者 |
| `ap/ap.c` | 989, 1256-1257 | `write_tmac_info_offload_pkt`、`arch_txpower_boost` 调用者 |
| `ap/ap_data.c` | 730, 775, 2017, 2592, 2667 | `in_altx_filter_list`、`valid_broadcast_mgmt_in_acq`、`transmit_to_fr_idx` |
| `sta/sta_data.c` | 145 | `in_altx_filter_list` 调用者 |
| `chip/mt7992/mt7992.c` | 13458-13460, 13477-13480, 11403-11410, 12438 | `arch_ops` 注册 + `transmit_to_fr_idx` 调用者 |
| `chip/mt7990/mt7990.c` | 12552-12554, 12572-12575, 10453-10460, 11579 | `arch_ops` 注册 + `transmit_to_fr_idx` 调用者 |
| `chip/mac_mt/mt_fmac.c` | 478, 767 | `rxd_pkt_type_str` 调用者 |
| `chip/mcu/cmm_fw_uni_cmd.c` | 332-341 | `transmit_to_fr_idx` 调用者 |
| `profiles/cmm_profile.c` | 5845-5846 | `arch_txpower_boost_profile` 调用者 |
| `dvt/verification_mode.c` | 164 | `ComposePsPoll` 调用者 |
| `hif/hif_pci.c` | 171-183, 188-194, 218-229 | `pci_get_tx_resource_free_num_nolock`、`pci_inc_resource_full_cnt`、`pci_set_resource_state` |

**涉及文件总计：38 个**

### 3. 有条件声明无定义的函数名

以下函数在头文件中声明了，但在追溯范围内未找到实现（外部边界）：

| 函数 | 声明位置 | 状态 |
|------|---------|------|
| `hc_get_chip_cap` | `hdev_ctrl.h:229` | 实现在 `hw_ctrl/hdev_ctrl.c`，`EXPORT_SYMBOL` 已标记 |
| `hc_get_hif_type` | `hdev_ctrl.h:235` | 同上，已追溯 |
| `hc_get_arch_ops` | `hdev_ctrl.h:232` | 同上 |
| `HcGetBandByWdev` | `hdev_ctrl.h:118` | 外部边界 |
| `hex_dump` | `debug.h:443` | 实现在 os 层，外部边界 |
| `hex_dump_always` | `debug.h:446` | 实现在 os 层，外部边界 |
| `mtwf_dbg_prt` | 隐式在 debug.h | `DBG_ENHANCE` 分支，有源码 |
| `token_tx_get_queue_by_band` | `token.h:185` | 实现在 token 模块，外部边界 |
| `token_tx_get_free_cnt` | `token.h:188` | 同上 |
| `token_tx_get_lwmark` | `token.h:189` | 同上 |
| `token_tx_inc_full_cnt` | `token.h:184` | 同上 |
| `token_tx_set_state` | `token.h:183` | 同上 |
| `RTMPGetKeyParameter` | `mt_profile.h:30` | 实现在 profile 模块 |
| `rstrtok` | `rtmp.h:11403` | 实现在 lib 层 |
| `os_str_tol` | `mt_os_util.h:102` | 实现在 os 层 |
| `os_move_mem` | `mt_os_util.h:44` | 实现在 os 层 |
| `UniCmdTxPwrUpCtrl` | `cmm_fw_uni_cmd.h:9471` | **固件命令边界**，通过命令通道发送到 MCU |
| `asic_write_tmac_info_fixed_rate` 内的 `write_tmac_info_fixed_rate` 函数指针 | `cmm_asic.h` | 芯片特定实现（mt7992.c / mt7990.c） |

### 4. 条件编译宏出现位置汇总

| 宏 | 所在文件 | 行号 | 影响范围 |
|----|---------|------|---------|
| `MT_BMAC` | `mt_bmac.c` | 14, 236 | **整个 F1 文件**的编译开关 |
| `TX_POWER_CONTROL_SUPPORT_V2` | `mt_bmac.c` | 157, 234 | F1 中 4 个功率提升函数 |
| `DBG` | `debug.h` | 403-441 | `MTWF_DBG` 是否生效 |
| `DBG_ENHANCE` | `debug.h` | 412-418, `rt_linux.h` | 增强日志格式（`mtwf_dbg_prt` vs `printk`） |
| `MASK_PARTIAL_MACADDR` | `debug.h` | 391-396 | MAC 地址打印格式 |
| `CUT_THROUGH` | `mt_cmm_mac.c` | 183, 223 | `mt_ct_get_hw_resource_free_num` |
| `CFG_BIG_ENDIAN` | `mt_cmm_mac.c` | 301-304 | `MTMacInfoEndianChange` 字节序转换 |
| `BCN_PROTECTION_SUPPORT` | `mt_cmm_mac.c` | 285-288 | Beacon 硬件保护模式 |
| `APCLI_SUPPORT` / `CONFIG_STA_SUPPORT` | `mt_cmm_mac.c` | 310 | `check_entry_wcid_type` 的一个分支 |
| `WARP_512_SUPPORT` | `mt_cmm_mac.c` | 312, 326 | WCID 匹配模式选择 |
| `MAC_REPEATER_SUPPORT` | `mt_cmm_mac.c` | 320 | Repeater WCID 匹配 |
| `MWDS` / `A4_CONN` | `mt_cmm_mac.c` | 324 | A4 WCID 匹配 |
| `MBSS_AS_WDS_AP_SUPPORT` / `CLIENT_WDS` | `mt_cmm_mac.c` | 334-338 | Client WDS WCID 匹配 |
| `WDS_SUPPORT` | `mt_cmm_mac.c` | 340 | WDS WCID 匹配 |
| `WIFI_UNIFIED_COMMAND` | `txpwr.c` | 174 | 固件命令接口选择 |
| `EVENT_TRACING` | `debug.h` | 46 | 调试分类的默认定义 |
| `FW_LOG_DUMP` | `debug.h` | 404-406 | FW 日志转储 |
| `KERNEL_VERSION(4, 10, 0)` | `rt_linux.h` | 682 | `MTWF_PRINT` 选择 printk vs pr_cont |

### 5. 所有函数指针注册和调用位置

#### `struct _RTMP_ARCH_OP` 函数指针（定义在 `cmm_asic.h:620-666`）

| 函数指针成员 | 注册点（赋值） | 调用点（通过包装函数） |
|-------------|--------------|----------------------|
| `dump_rmac_info` | `mt7992.c:13458`, `mt7990.c:12552` | `cmm_asic.c:3937` → `asic_dump_rmac_info()` |
| `dump_rx_info` | `mt7992.c:13459`, `mt7990.c:12553` | `cmm_asic.c:3945` → `asic_dump_rxinfo()` |
| `dump_rmac_info_for_icverr` | `mt7992.c:13460`, `mt7990.c:12554` | `cmm_asic.c:3961` → `asic_dump_rmac_info_for_ICVERR()` |
| `arch_txpower_boost` | `mt7992.c:13477`, `mt7990.c:12572` | `ap/ap.c:1256-1257` |
| `arch_txpower_boost_ctrl` | `mt7992.c:13478`, `mt7990.c:12573` | `cmm_cfg.c:10049-10050`, `cmm_cfg.c:10122-10123` |
| `arch_txpower_boost_info_V2` | `mt7992.c:13479`, `mt7990.c:12574` | `cmm_info.c:22033-22034` |
| `arch_txpower_boost_profile` | `mt7992.c:13480`, `mt7990.c:12575` | `cmm_profile.c:5845-5846` |
| `write_tmac_info_fixed_rate` | 芯片特定实现 | `cmm_asic.c:3850`（通过 `asic_write_tmac_info_fixed_rate`） |
| `txd_post_process` | 芯片特定实现 | `cmm_asic.c:3855` |

所有函数指针被调用前都有 `if (arch_ops->xxx)` NULL 检查（除了 `dump_rmac_info_for_icverr` 路径 — 见下方备注）。

**备注**：`cmm_asic.c:3937-3938` 的 `asic_dump_rmac_info()` 和 `cmm_asic.c:3961-3962` 的 `asic_dump_rmac_info_for_ICVERR()` 都有 NULL 检查，安全。

### 6. 所有返回值没被检查的地方

| 行号 | 文件 | 调用者 | 被调用函数/宏 | 返回值类型 | 未检查后果 |
|------|------|--------|-------------|-----------|-----------|
| `mt_bmac.c:170` | `mt_bmac.c:170` | `mtb_txpower_boost_v2` | `TxPwrUpCtrl` | `INT`（BOOLEAN） | 功率提升命令失败静默忽略 |
| `mt_bmac.c:199` | `mt_bmac.c:199` | `mtb_txpower_boost_info_v2` | `snprintf` | `int` | 格式化错误不影响后续输出 |
| `mt_bmac.c:221` | `mt_bmac.c:221` | `mtb_txpower_boost_profile_v2` | `RTMPGetKeyParameter` | `INT` | key 不存在时该类别被静默跳过 |
| `mt_bmac.c:223` | `mt_bmac.c:223` | `mtb_txpower_boost_profile_v2` | `rstrtok` | `RTMP_STRING *` | NULL 指针时循环终止（安全） |
| `mt_cmm_mac.c:170` | `mt_cmm_mac.c:170` | `valid_broadcast_mgmt_in_acq` | `MAC_ADDR_EQUAL`（→ `memcmp`） | `int`（宏展开） | `pHeader->Addr1` 越界会导致 panic |
| `mt_cmm_mac.c:200` | `mt_cmm_mac.c:200` | `mt_ct_get_hw_resource_free_num` | `pci_get_tx_resource_free_num_nolock` | `UINT32` | 返回值被检查 [正确] |
| `mt_cmm_mac.c:203-204` | `mt_cmm_mac.c:203-204` | `mt_ct_get_hw_resource_free_num` | `pci_inc_resource_full_cnt` / `pci_set_resource_state` | `VOID` / `INT` | 无返回值可检查 [警告] `pci_set_resource_state` 的 `INT` 返回值被丢弃 |

### 7. 所有错误被静默消耗的地方

| 位置 | 错误条件 | 处理方式 | 风险级别 |
|------|---------|---------|---------|
| `mtb_txpower_boost_v2` 第170行 | `TxPwrUpCtrl` 返回失败（`FALSE`） | 丢弃返回值，不传播。函数自身是 VOID | **高**—功率提升失败无法被 AP 初始化流程感知 |
| `mtb_txpower_boost_ctrl_v2` 第184行 | `cPwrUpCat` 超出范围 | 仅打印错误日志，返回 VOID | 低—参数已在调用侧校验 |
| `mtb_txpower_boost_info_v2` 第200行 | `snprintf` 出错 | 打印错误日志，继续执行 | 低—仅影响展示 |
| `mtb_txpower_boost_info_v2` 第210行 | 无错误路径 | 永远返回 TRUE | **中**—调用者 (`cmm_info.c:22033`) 的反向检查 `!arch_ops->...` 条件永远不触发 |
| `mtb_txpower_boost_profile_v2` 第229行 | token 数超过 `catSize` | 打印错误日志，不截断写入 | **中**—已读入的数据已部分写入 `pwrUpCatRateVal`，超出的 token 被忽略但无回滚 |
| `write_tmac_info_offload_pkt` 整体 | 函数指针为 NULL → `AsicNotSupportFunc` | 打印告警，继续执行 | 中—该条件下 offload 包的 TMAC 信息未被正确写入 |
| `asic_write_tmac_info_fixed_rate` 第3856行 | `txd_post_process` 函数指针为 NULL | NULL 检查后跳过 | 低 |
| `transmit_to_fr_idx` 第96行 | 未知 phymode | 使用初始值 `FR_OFDM_6M` + 错误日志 | **中**—静默 fallback 到 OFDM 6M，可能造成速率错误 |
| `mt_ct_get_hw_resource_free_num` 第204行 | `pci_set_resource_state` 返回值 | `INT` 返回值被丢弃 | 低 |

### 8. 涉及的其他模块名称

| 模块 | 关联函数/结构 | 交互方式 |
|------|-------------|---------|
| **PCI HIF**（Host Interface） | `hc_get_hif_ctrl`、`pci_get_tx_ring_by_ridx`、`pci_*_resource_*` | 函数调用（跨模块头文件） |
| **Token 管理** | `token_tx_get_queue_by_band`、`token_tx_*` | 函数调用（token.h 接口） |
| **固件命令（MCU）** | `UniCmdTxPwrUpCtrl`、`cmd_msg` 构造 | 固件命令边界（通过 `WIFI_UNIFIED_COMMAND` 或直接命令消息） |
| **Chip 特定层（mt7992 / mt7990）** | `arch_ops` 注册、`write_tmac_info_fixed_rate`、`txd_post_process` | 函数指针注册 + 回调 |
| **AP 管理** | beacon 构造、offload 包发送、功率控制 | 调用 `write_tmac_info_offload_pkt`、`arch_txpower_boost` |
| **STA 管理** | PS-Poll 帧构造、altx 过滤 | 调用 `ComposePsPoll`、`in_altx_filter_list` |
| **Profile 配置** | RTMPGetKeyParameter、arch_txpower_boost_profile | 配置解析回调 |
| **调试/日志** | `MTWF_DBG`、`hex_dump_always`、`MTWF_PRINT` | 宏体系散布在所有模块 |
| **HDEV CTRL（硬件设备控制）** | `hc_get_*` 系列函数 | 通过 `pAd->hdev_ctrl` 句柄访问 |

---

## 四、边界标注

### 函数指针边界（需芯片层实现）
| 包装函数 | 指针成员 | 仓库内实现 |
|----------|---------|-----------|
| `asic_dump_rmac_info` | `arch_ops->dump_rmac_info` | [正确] `mt7992.c` / `mt7990.c` 已注册 |
| `asic_dump_rxinfo` | `arch_ops->dump_rx_info` | [正确] 同上 |
| `asic_dump_rmac_info_for_ICVERR` | `arch_ops->dump_rmac_info_for_icverr` | [正确] 同上（但函数体为空） |
| `asic_write_tmac_info_fixed_rate` 内 | `arch_ops->write_tmac_info_fixed_rate` | [正确] 芯片层 |
| `asic_write_tmac_info_fixed_rate` 内 | `arch_ops->txd_post_process` | [正确] 芯片层 |

### 固件命令边界
| 函数 | 目标 | 通道 |
|------|------|------|
| `UniCmdTxPwrUpCtrl` | MCU 固件 | 统一命令接口（`WIFI_UNIFIED_COMMAND`） |
| 非 `WIFI_UNIFIED_COMMAND` 路径的 `cmd_msg` 发送 | MCU 固件 | 传统命令消息通道 |

### EXPORT_SYMBOL 边界
- `hc_get_hif_ctrl`（`hdev_ctrl.c:2197`）— 导出给其他内核模块使用

### 内核框架边界
- `printk` / `pr_cont` / `pr_err` 等（`MTWF_PRINT` 展开）— Linux 内核日志框架
- `memset`（`NdisZeroMemory` 展开）— 标准内核 API
- `memcmp`（`RTMPEqualMemory` 展开）— 标准内核 API
- `memcpy`（`COPY_MAC_ADDR` 展开）— 标准内核 API
- `snprintf` — 标准内核 API

---

## 五、关键风险摘要

1. **`mtb_txpower_boost_v2` 的返回值丢弃**：`TxPwrUpCtrl` 的 `INT` 返回值未被检查，功率提升失败无反馈路径
2. **`transmit_to_fr_idx` 的 CCK 数组越界**：`cck_fr_rate_idx_map[mcs]` 对 mcs > 7 无边界检查
3. **`check_entry_wcid_type` 死代码**：定义在头文件中声明，但没有任何调用者，增加维护负担
4. **`mtb_dump_rmac_info_for_ICVERR` 死代码**：注册了函数指针但函数体被 TODO 注释掉
5. **`mtb_txpower_boost_info_v2` 恒为 TRUE**：入参 `ePowerBoostRateType` 被忽略，返回值恒 TRUE，调用者的错误处理路径不可达
6. **`bmac_wmm_swq_2_hw_ac_que` 数据表未被引用**：可能是预留/废弃
7. **`mt_ct_get_hw_resource_free_num` 中 `pci_set_resource_state` 的返回值被丢弃**
