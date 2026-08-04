# ap_muru.c 全链追溯报告

- **文件路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_muru.c`
- **总行数**: 6,443 行
- **编译守卫**: `#ifdef CFG_SUPPORT_FALCON_MURU`
- **SDK 来源**: MediaTek Falcon MT798x Wi-Fi 7 SDK
- **读取时间**: 2026-07-11

---

## 一、文件结构总览

```
┌─ 1. 全局数据 / 枚举 / 参数表          (L1-63)
├─ 2. SET 命令函数 (Host→MCU)           (L76-1492)
├─ 3. SHOW 查询命令函数 (Host→MCU+等待) (L1494-2100)
├─ 4. MCU 事件响应处理器                  (L2104-2790)
├─ 5. 中央事件分发器 muruEventDispatcher (L2791-2851)
├─ 6. 手工配置系统 (HQA/Test)             (L2853-5587)
│   ├─ 状态变量                          (L2853-2859)
│   ├─ DL TX 配置解析器                  (L2861-3216)
│   ├─ UL TX 配置解析器                  (L3218-3444)
│   ├─ 通用配置解析器 (40+参数)          (L3446-4359)
│   ├─ 配置命令分发器                    (L4361-4742)
│   ├─ 简单 MCU 封装函数                 (L4744-5111)
│   ├─ 调试信息输出                      (L5113-5254)
│   ├─ TBRX 配置 (UNI)                  (L5257-5367)
│   └─ 核心 MCU 命令构建器               (L5369-5587)
├─ 7. 运行时 / 初始化函数                (L5590-5869)
├─ 8. cfg80211 钩子                     (L5871-6017)
└─ 9. 调试 / MDVT / 杂项函数             (L6021-6440)
```

---

## 二、逐函数调用链追踪

### 2.1 SET 命令函数群（Host 下发参数 → MCU N9）

所有函数遵循统一模式：
```
参数解析 → AndesAllocCmdMsg → SET_CMD_ATTR_* (MURU_CTRL) → 
AndesInitCmdMsg → AndesAppendCmdMsg → AndesSendCmdMsg → [闭源: N9 firmware]
```

| # | 函数 | 行号 | MCU 命令 ID | UNI CMD 分支 | 参数个数 |
|---|---|---|---|---|---|
| 1 | `SetMuruHeSndCtrl` | 76-159 | `MURU_SET_HESND_CTRL` | 无 | 4 |
| 2 | `SetMuruBsrpCtrl` | 171-276 | `MURU_SET_BSRP_CTRL` | `UNI_CMD_MURU_BSRP_CTRL` | 5 |
| 3 | `SetMuruGlobalProtSecCtrl` | 289-396 | `MURU_SET_GLOBAL_PROT_SEC_CTRL` | 无 | 9 |
| 4 | `SetMuruTxDataSecCtrl` | 409-460 | `MURU_SET_TX_DATA_SEC_CTRL` | 无 | 2 |
| 5 | `SetMuruTrigDataSecCtrl` | 471-530 | `MURU_SET_TRIG_DATA_SEC_CTRL` | 无 | 3 |
| 6 | `SetMuruArbOpMode` | 541-564 | → `wifi_test_muru_set_arb_op_mode` | 无 | 1 |
| 7 | `SetMuruAlgoDbgCtrl` | 566-634 | `MURU_SET_ALGO_DBG_CTRL` | `UNI_CMD_MURU_SET_ALGO_DBG_CTRL` | 3 |
| 8 | `SetMuruSuTx` | 806-857 | `MURU_SET_SUTX` | `UNI_CMD_MURU_SUTX_CTRL` | 1 |
| 9 | `SetMuruTxcTxStats` | 859-907 | `MURU_SET_TXC_TX_STATS_EN` | `UNI_CMD_MURU_SET_TXC_TX_STATS_EN` | 1 |
| 10 | `SetMuru20MDynAlgo` | 909-960 | `MURU_SET_20M_DYN_ALGO` | `UNI_CMD_MURU_SET_20M_DYN_ALGO` | 1 |
| 11 | `SetMuruProtFrameThr` | 962-1017 | `MURU_SET_PROT_FRAME_THR` | `UNI_CMD_MURU_PROT_FRAME_THR` | 1 |
| 12 | `SetMuruPlatformTypeProc` | 1019-1057 | `MURU_SET_PLATFORM_TYPE` | 无 | 0 (读 CFG) |
| 13 | `SetMuruStatisticConfig` | 1060-1143 | `MURU_SET_STATISTIC_CONFIG` | `UNI_CMD_MURU_SET_STATISTIC_CONFIG` | 4 |
| 14 | `SetMuruTxopOnOff` | 1145-1197 | `MURU_SET_TXOP_ONOFF` | `UNI_CMD_MURU_SET_TXOP_ONOFF` | 1 |
| 15 | `SetMuruUlOnOff` | 1199-1264 | `MURU_SET_UL_ONOFF` | `UNI_CMD_MURU_UL_ONOFF` | 2 |
| 16 | `SetMuruTypeSelect` | 1266-1312 | `MURU_SET_MU_TYPE_SELECT` | 无 | 1 |
| 17 | `set_muru_cert_bsrp_per_txop` | 1314-1352 | `MURU_SET_BSRP_PER_TXOP` | `UNI_CMD_MURU_SET_BSRP_PER_TXOP` | 1 |
| 18 | `set_muru_ignore_nav` | 1354-1391 | `MURU_SET_IGNORE_NAV` | `UNI_CMD_MURU_SET_IGNORE_NAV` | 1 |
| 19 | `set_muru_cert_send_frame_ctrl` | 1393-1446 | `MURU_CERT_SEND_FRAME_CTRL` | `UNI_CMD_MURU_CERT_SEND_FRAME_CTRL` | 3 |
| 20 | `SetMuruDbdcEnCtrlWorkaround` | 1448-1492 | `MURU_DBDC_EN_CTRL_WORKAROUND` | 无 | 1 |

**通用调用链（SET 模式）**:
```
iwpriv/cmd → Set*Ctrl(pAd, arg) 
  ├─ [WIFI_UNIFIED_COMMAND] → UniCmdMuruParameterSet(pAd, ..., UNI_CMD_*) → [闭源 uni cmd 层]
  └─ 参数解析 (strsep) 
     → AndesAllocCmdMsg(pAd, size)
     → SET_CMD_ATTR_MCU_DEST(attr, HOST2N9)
     → SET_CMD_ATTR_TYPE(attr, EXT_CID)
     → SET_CMD_ATTR_EXT_TYPE(attr, EXT_CMD_ID_MURU_CTRL)
     → SET_CMD_ATTR_CTRL_FLAGS(attr, INIT_CMD_SET_AND_RETRY)
     → AndesInitCmdMsg(msg, attr)
     → [CFG_BIG_ENDIAN] cpu2le32(cmd)
     → AndesAppendCmdMsg(msg, &cmd, sizeof(cmd))
     → AndesAppendCmdMsg(msg, &param, sizeof(param))
     → AndesSendCmdMsg(pAd, msg)
     ──────────────────────────────→ [有源码 MCU（走 AndesSendCmdMsg 路径） N9 firmware]
```

### 2.2 DABS_QOS 特殊分支（L636-804）

条件编译 `#ifdef DABS_QOS`，增加 CR4 MCU 路径：

| 函数 | 行号 | 说明 |
|---|---|---|
| `MtCmdCr4QoSSet` | 638-676 | 直接发送到 **HOST2CR4**（非 N9） |
| `SendQoSCmd` | 678-752 | 两个路径：UNI 或 Andes cmd to N9 + 先调用 `MtCmdCr4QoSSet` |
| `SetMuruQoSCfg` | 754-803 | 命令行解析 → `SendQoSCmd` |

**DABS_QOS 特殊调用链**:
```
SendQoSCmd(pAd, op_flag, qos_setting)
  ├─ [WIFI_UNIFIED_COMMAND] → UniCmdMuruParameterSet → [有源码]
  └─ AndesAllocCmdMsg → AndesAppendCmdMsg 
     → MtCmdCr4QoSSet(pAd, WA_SET_OPTION_DABS_QOS_CMD, ...)
     │   └─ AndesAllocCmdMsg → SET_CMD_ATTR_MCU_DEST(HOST2CR4) → AndesSendCmdMsg
     │       ────────────────────────────→ [闭源 CR4 firmware]
     → 再建一条 HOST2N9 Andes cmd (EXT_CMD_ID_MURU_CTRL)
     ──────────────────────────────→ [闭源 N9 firmware]
```

### 2.3 SHOW 查询命令函数群（L1494-2100）

SET 变体：使用 `INIT_CMD_QUERY_AND_WAIT_RSP` + `muruEventDispatcher` 回调。

| 函数 | 行号 | Cmd ID | 响应处理器 |
|---|---|---|---|
| `ShowMuruHeSndCtrl` | 1494-1545 | `MURU_GET_HESND_CTRL` | `muru_get_hesnd_ctrl_handler` |
| `ShowMuruBsrpCtrl` | 1548-1600 | `MURU_GET_BSRP_CTRL` | `muru_get_bsrp_ctrl_handler` |
| `ShowMuruGlobalProtSecCtrl` | 1603-1652 | `MURU_GET_GLOBAL_PROT_SEC_CTRL` | `muru_get_global_prot_sec_ctrl_handler` |
| `ShowMuruTxDataSecCtrl` | 1654-1703 | `MURU_GET_TX_DATA_SEC_CTRL` | `muru_get_tx_data_sec_ctrl_handler` |
| `ShowMuruTxcTxStats` | 1705-1755 | `MURU_GET_TXC_TX_STATS` | `muru_get_txc_tx_stats_handler` |
| `ShowMuruTrigDataSecCtrl` | 1757-1806 | `MURU_GET_TRIG_DATA_SEC_CTRL` | `muru_get_trig_data_sec_ctrl_handler` |
| `ShowMuruMumCtrl` | 1817-1892 | `MU_MIMO_GET_*` (5 子类型) | `muru_get_mum_handler` |
| `ShowMuruSplCnt` | 1894-1934 | `MURU_GET_SPL_CNT` | `muru_get_spl_cnt_handler` |
| `ShowMuruGloAddr` | 1936-1972 | `MURU_GET_GLO_ADDR` | `muru_get_glo_addr_handler` |
| `ShowMuruUlRuStatus` | 1974-2016 | `MURU_SHOW_ULRU_STATUS` | 无 (`RSP_HANDLER = NULL`) |

**通过 chip_ops 回调的 SHOW 函数**（不经过 Andes cmd 层）：

| 函数 | 行号 | 回调 | 有源码 |
|---|---|---|---|
| `ShowMuruLocalData` | 2018-2028 | `ops->show_muru_local_data` | chip_ops vtable |
| `ShowMuruTxInfo` | 2030-2040 | `ops->show_muru_tx_info` | chip_ops vtable |
| `ShowMuruSharedData` | 2042-2052 | `ops->show_muru_shared_data` | chip_ops vtable |
| `ShowMuruManCfgData` | 2054-2064 | `ops->show_muru_mancfg_data` | chip_ops vtable |
| `ShowMuruStaCapInfo` | 2066-2076 | `ops->show_muru_stacap_info` | chip_ops vtable |
| `ShowMuruMuEdcaParam` | 2078-2088 | `pAd->CommonCfg` (本地) | 无 MCU 交互 |
| `SetMuruData` | 2090-2100 | `ops->set_muru_data` | chip_ops vtable |

**SHOW 通用调用链**:
```
Show*(pAd, arg)
  → AndesAllocCmdMsg(pAd, size)
  → SET_CMD_ATTR_CTRL_FLAGS(INIT_CMD_QUERY_AND_WAIT_RSP)
  → SET_CMD_ATTR_RSP_EXPECT_SIZE(sizeof(result))
  → SET_CMD_ATTR_RSP_WB_BUF_IN_CALBK(&result)
  → SET_CMD_ATTR_RSP_HANDLER(muruEventDispatcher)
  → AndesSendCmdMsg(pAd, msg)
  ──────────────────────────────→ [闭源 N9 firmware]
  ← [MCU 响应] → muruEventDispatcher → handler
```

### 2.4 中央事件分发器（L2791-2851）

```
muruEventDispatcher(msg, rsp_payload, len)
  ├─ MURU_EVENT_GET_BSRP_CTRL           → muru_get_bsrp_ctrl_handler
  ├─ MURU_EVENT_GET_GLOBAL_PROT_SEC_CTRL → muru_get_global_prot_sec_ctrl_handler
  ├─ MURU_EVENT_GET_TX_DATA_SEC_CTRL     → muru_get_tx_data_sec_ctrl_handler
  ├─ MURU_EVENT_GET_TRIG_DATA_SEC_CTRL   → muru_get_trig_data_sec_ctrl_handler
  ├─ MURU_EVENT_GET_HESND_CTRL           → muru_get_hesnd_ctrl_handler
  ├─ MURU_EVENT_GET_MUM_CTRL             → muru_get_mum_handler
  ├─ MURU_EVENT_GET_ULTX_CNT             → muru_get_ul_tx_cnt_handler
  ├─ MURU_EVENT_GET_SPL_CNT              → muru_get_spl_cnt_handler
  ├─ MURU_EVENT_GET_GLO_ADDR             → muru_get_glo_addr_handler
  ├─ MURU_EVENT_GET_TXC_TX_STATS         → muru_get_txc_tx_stats_handler
  └─ MURU_EVENT_GET_FW_BLACKLIST_CTRL     → muru_get_fw_blacklist_ctrl_handler
```

### 2.5 MCU 事件响应处理器（L2104-2790）

| 处理器 | 行号 | 有源码 | 行为 |
|---|---|---|---|
| `muru_get_fw_blacklist_ctrl_handler` | 2104-2126 | 无（仅打印） | 打印 fw blacklist 计数 |
| `muru_get_txc_tx_stats_handler` | 2128-2147 | `ops->show_muru_txc_tx_stats` | 回调 chip_ops |
| `muru_get_hesnd_ctrl_handler` | 2149-2181 | 无（仅打印） | 打印 HE-SND 参数 |
| `muru_get_bsrp_ctrl_handler` | 2184-2215 | 无（仅打印） | 打印 BSRP 参数 |
| `muru_get_global_prot_sec_ctrl_handler` | 2218-2252 | 无（仅打印） | 打印 Global Prot 参数 |
| `muru_get_tx_data_sec_ctrl_handler` | 2254-2282 | 无（仅打印） | 打印 TX Data 参数 |
| `muru_get_trig_data_sec_ctrl_handler` | 2284-2312 | 无（仅打印） | 打印 TRIG Data 参数 |
| `muru_get_ul_tx_cnt_handler` | 2314-2334 | 无（仅打印） | 循环打印 UL TX 计数 |
| `muru_get_glo_addr_handler` | 2336-2352 | `ops->check_muru_glo` | 回调 chip_ops 校验 |
| `muru_get_mum_handler` | 2354-2391 | 无（空 switch） | TBD（占位） |
| `muru_get_spl_cnt_handler` | 2393-2412 | 无（仅打印） | 循环打印 SPL 计数 |

**`#ifdef DOT11_HE_AX` 守卫的处理器**（L2414-2790）：

| 处理器 | 行号 | 有源码 | 行为 |
|---|---|---|---|
| `muru_tune_ap_muedca_handler` | 2414-2493 | `wlan_config_get_he_mu_edca` + `UpdateBeaconHandler` | **主动行为**：更新 beacon MU_EDCA timer |
| `muru_statistic_handler` | 2557-2635 | 无（仅打印） | Mode A 统计：per-WCID DL/Contention/Trigger/TX |
| `muru_mimo_stat_handler` | 2637-2648 | 无 | Mode B：TBD / 空函数体 |
| `muru_dbg_stat_handler` | 2650-2750 | 无（仅打印） | Mode C：增强统计 + 信道忙碌 + TxBW 百分比 |
| `muru_show_group_tbl_entry` | 2752-2788 | 无（仅打印） | MU-MIMO 组表条目打印 |

### 2.6 手工配置系统（HQA/Test Mode，L2853-5587）

**状态变量**:
```c
static UINT32 gu4MuruManCfgUsrListDl;           // L2853
static UINT32 gu4MuruManCfgUsrListUl;           // L2854
static CMD_MURU_MANCFG_INTERFACER grCmdMuruManCfgInf;  // L2856
static struct UNI_CMD_TBRX_CFG_INTERFACER grUniCmdTBRXCfgInf;  // L2858 [WIFI_UNIFIED_COMMAND]
```

**配置解析器**:

| 函数 | 行号 | 参数子命令 | 代码规模 |
|---|---|---|---|
| `hqa_muru_parse_cmd_param_dltx` | 2861-3216 | `comm_cfg`, `comm_sigb_cfg`, `comm_toneplan`, `user` | 355 行 |
| `hqa_muru_parse_cmd_param_ultx` | 3218-3444 | `comm_cfg`, `comm_ta`, `ul_trig_cfg`, `user` | 226 行 |
| `muru_parse_cmd_param_muru_manual_config` | 3446-4359 | ~40+ 子命令（global_comm_*, dl_comm_*, dl_user_*, ul_comm_*, ul_user_*） | 913 行 |

**配置命令分发**:

| 函数 | 行号 | 有源码 |
|---|---|---|
| `hqa_muru_set_dl_tx_muru_config` | 4361-4448 | `uni_*` or `wifi_test_muru_set_manual_config` → Andes cmd |
| `hqa_muru_set_ul_tx_muru_config` | 4450-4546 | `uni_*` or `wifi_test_muru_set_manual_config` → Andes cmd |
| `hqa_muru_set_ul_tx_trigger` | 4548-4570 | `wifi_test_muru_ul_tx_trigger` → Andes cmd |
| `hqa_muru_reset_ul_tx_cnt` | 4572-4625 | Andes cmd to HOST2N9 |
| `hqa_muru_get_ul_tx_cnt` | 4627-4682 | Andes query to HOST2N9 |
| `hqa_muru_set_mu_tx_pkt_en` | 4684-4710 | `uni_*` or `set_muru_mu_tx_pkt_en` → Andes cmd |
| `hqa_muru_set_mu_tx_pkt_cnt` | 4712-4742 | `uni_*` or `set_muru_mu_tx_pkt_cnt` → Andes cmd |

**简单 MCU 封装函数群**（L4744-5254）：

| 函数 | 行号 | Cmd ID | 说明 |
|---|---|---|---|
| `set_muru_mu_tx_pkt_en` | 4744-4784 | `MURU_SET_MU_TX_PKT_EN` | 标准 Andes cmd to HOST2N9 |
| `set_muru_mu_tx_pkt_cnt` | 4786-4830 | `MURU_SET_MU_TX_PKT_CNT` | 同上 |
| `set_muru_mudl_ack_policy` | 4832-4870 | `MURU_SET_MUDL_ACK_POLICY` | 同上 |
| `set_muru_trig_type` | 4872-4910 | `MURU_SET_TRIG_TYPE` | 同上 |
| `set_muru_trig_variant` | 4912-4924 | `MURU_SET_TRIG_VARIANT` | UniCmd only |
| `set_muru_cert_muedca_override` | 4926-4966 | `MURU_SET_CERT_MU_EDCA_OVERRIDE` | 标准 Andes cmd |
| `set_muru_manual_config` | 4968-5087 | `MURU_SET_MANUAL_CONFIG` | 综合 DL+UL 配置 |
| `set_pqs_manual_scs` | 5089-5100 | — | UniCmd only |
| `set_muru_bf_in_acq` | 5102-5111 | — | UniCmd only |
| `set_muru_debug_info` | 5113-5215 | `MURU_SET_FW_DUMP_MANCFG` | 打印+Andes cmd |
| `set_disable_contention_tx` | 5218-5254 | `MURU_SET_DIS_CNT_TX` | 标准 Andes cmd |

**核心 MCU 命令构建器**（L5369-5587）：

| 函数 | 行号 | 说明 |
|---|---|---|
| `wifi_test_muru_set_manual_config` | 5369-5486 | 构建完整 `CMD_MURU_MANCFG_INTERFACER` → Andes cmd to HOST2N9 |
| `wifi_test_muru_ul_tx_trigger` | 5489-5539 | Andes cmd to HOST2N9 |
| `wifi_test_muru_set_arb_op_mode` | 5541-5587 | Andes cmd to HOST2N9 |

### 2.7 运行时 / 初始化函数（L5590-5869）

| 函数 | 行号 | 有源码 | 说明 |
|---|---|---|---|
| `muru_tam_arb_op_mode` | 5590-5602 | `wifi_test_muru_set_arb_op_mode` | 启动时配置 ARB OP 模式 |
| `muru_update_he_cfg` | 5604-5667 | `uni_*` or `wifi_test_muru_set_manual_config` | 从 `pAd->CommonCfg.HE_*` 更新 MCU |
| `muru_cfg_dlul_limits` | 5669-5720 | Andes cmd to HOST2N9 | 配置 DL/UL 最大用户数 |
| `MtCmdSetMuruCfgDlUlVal` | 5722-5785 | Andes cmd to HOST2N9 | 设置 DL/UL 使能位 |
| `SetMuruCfgDlUlVal` | 5787-5869 | → `MtCmdSetMuruCfgDlUlVal` | 命令行解析 |

### 2.8 cfg80211 钩子（L5871-6017, `#ifdef RT_CFG80211_SUPPORT`）

| 函数 | 行号 | Linux 调用路径 | 有源码 |
|---|---|---|---|
| `mtk_cfg80211_Set_MuOfdma_Dl_Enable` | 5872-5906 | cfg80211 → 驱动 | `MtCmdSetMuruCfgDlUlVal` → Andes cmd |
| `mtk_cfg80211_Set_MuOfdma_Ul_Enable` | 5908-5942 | cfg80211 → 驱动 | `MtCmdSetMuruCfgDlUlVal` → Andes cmd |
| `mtk_cfg80211_Set_MuMimo_Dl_Enable` | 5944-5980 | cfg80211 → 驱动 | `MtCmdSetMuruCfgDlUlVal` + `UpdateBeaconHandler` |
| `mtk_cfg80211_Set_MuMimo_Ul_Enable` | 5982-6017 | cfg80211 → 驱动 | `MtCmdSetMuruCfgDlUlVal` + `UpdateBeaconHandler` |

### 2.9 调试 / MDVT / 杂项函数（L6021-6440）

| 函数 | 行号 | 有源码 |
|---|---|---|
| `set_muru_debug_flow_info` | 6021-6102 | Andes cmd to HOST2N9（MURU_SET_DBG_INFO） |
| `set_muru_mdvt_flow_info` | 6104-6118 | UniCmd only |
| `set_muru_mdvt_param_info` | 6120-6156 | 查表匹配（无 MCU 交互） |
| `wifi_test_agg_policy` | 6158-6214 | Andes cmd to HOST2N9（MURU_SET_AGGPOLICY） |
| `hqa_muru_set_agg_policy` | 6216-6240 | → `wifi_test_agg_policy` |
| `ShowMuruLastSplByQid` | 6242-6280 | Andes cmd to HOST2N9（MURU_GET_LAST_SPL） |
| `wifi_muru_get_fw_black_list_ctrl` | 6282-6326 | Andes query to HOST2N9 |
| `wifi_muru_set_drv_black_list_ctrl` | 6328-6370 | Andes cmd to HOST2N9 |
| `get_muru_fw_black_list_ctrl` | 6372-6395 | → `wifi_muru_get_fw_black_list_ctrl` |
| `set_muru_drv_black_list_ctrl` | 6397-6440 | `uni_*` or → `wifi_muru_set_drv_black_list_ctrl` |

---

## 三、条件编译分支全景

| 宏 | 覆盖范围 | 作用 |
|---|---|---|
| `CFG_SUPPORT_FALCON_MURU` | L19-L6443 | 整个文件的编译守卫 |
| `CFG_BIG_ENDIAN` | 散见于 ~40+ 处 | 大端字节序转换（cpu2le16/32） |
| `WIFI_UNIFIED_COMMAND` | ~30+ 函数中 | 统一命令接口替代 Andes cmd 路径 |
| `CFG_MUMIMO_PLATFORM_PERFORMANCE_LEVEL` | L32-L36 | 平台性能级别选择 |
| `DABS_QOS` | L636-L804 | QOS 相关函数块（CR4 路径） |
| `DOT11_HE_AX` | L2414-L2790 | HE AX 事件处理器块 |
| `RT_CFG80211_SUPPORT` | L5871-L6017 | cfg80211 内核接口钩子 |
| `CONFIG_WLAN_SERVICE` | 散见于 HQA 解析器中 | WLAN 服务编译守卫 |

---

## 四、有源码总结

### 边界 1：Andes MCU 命令接口（主要边界）

```
Host (开源)                                    MCU Firmware (有源码)
─────────────                                  ─────────────────
AndesAllocCmdMsg()                         
SET_CMD_ATTR_MCU_DEST(attr, HOST2N9)   ───→  N9 MCU firmware
  (或 HOST2CR4 for DABS_QOS)           ───→  CR4 MCU firmware
SET_CMD_ATTR_TYPE(attr, EXT_CID)        
SET_CMD_ATTR_EXT_TYPE(attr, EXT_CMD_ID_MURU_CTRL)
AndesInitCmdMsg(msg, attr)             
AndesAppendCmdMsg(msg, ...)             
AndesSendCmdMsg(pAd, msg)              ───→  [有源码]
```

- **MCU 目标**: 几乎全部 `HOST2N9`；仅 `DABS_QOS` 的 `MtCmdCr4QoSSet` 发往 `HOST2CR4`
- **命令 ID 空间**: `EXT_CMD_ID_MURU_CTRL`（扩展命令类）+ 具体 `MURU_*` 命令码
- **命令属性标志**: `INIT_CMD_SET_AND_RETRY`（SET）或 `INIT_CMD_QUERY_AND_WAIT_RSP`（SHOW）

### 边界 2：Chip Operations VTable

```c
struct _RTMP_CHIP_OP *ops = hc_get_chip_ops(pAd->hdev_ctrl);
ops->show_muru_local_data(pAd, arg);        // L2022
ops->show_muru_tx_info(pAd, arg);           // L2034
ops->show_muru_shared_data(pAd, arg);       // L2046
ops->show_muru_mancfg_data(pAd, arg);       // L2058
ops->show_muru_stacap_info(pAd, arg);       // L2070
ops->check_muru_glo(pAd, pFwGlo);           // L2351
ops->show_muru_txc_tx_stats(pAd, pEntry);   // L2146
ops->set_muru_data(pAd, arg);               // L2094
```

这些函数指针由闭源 chip-specific 层注册，属于**虚函数表**边界。

### 边界 3：Unified Command 接口

```c
UniCmdMuruParameterSet(pAd, arg, UNI_CMD_*);     // SET
UniCmdMuruParameterGet(pAd, arg, UNI_CMD_*);     // GET
uni_hqa_muru_set_dl_tx_muru_config(pAd, arg);
uni_hqa_muru_set_ul_tx_muru_config(pAd, arg);
uni_muru_set_drv_black_list_ctrl(pAd, arg);
uni_set_muru_manual_config(pAd, arg);
uni_muru_update_he_cfg(pAd);
```

`#ifdef WIFI_UNIFIED_COMMAND` 下的替代路径，最终也落地到闭源层的命令处理。

---

## 五、汇总表

| 类别 | 数量 | 行数 | 占比 |
|---|---|---|---|
| SET 命令函数 | 20 | ~1,400 | 21.7% |
| SHOW 查询函数 | 17 | ~600 | 9.3% |
| 响应处理器（含 DOT11_HE_AX） | 16 | ~680 | 10.6% |
| 中央分发器 | 1 | ~60 | 0.9% |
| 手工配置解析器 | 3 | ~1,500 | 23.3% |
| 配置命令分发 | 7 | ~380 | 5.9% |
| 核心 MCU 构建器 | 3 | ~220 | 3.4% |
| 运行时/初始化 | 5 | ~280 | 4.3% |
| cfg80211 钩子 | 4 | ~150 | 2.3% |
| 调试/杂项 | 10 | ~420 | 6.5% |
| 全局数据/表 | — | ~65 | 1.0% |
| 空行/注释 | — | ~700 | 10.9% |
| **总计** | **~86 个函数** | **6,443** | **100%** |

**有源码穿透统计**:
| 边界类型 | 穿透次数 |
|---|---|
| Andes cmd → N9 MCU | ~55+ 函数 |
| Andes cmd → CR4 MCU | 1 函数（DABS_QOS） |
| chip_ops vtable | 8 个回调 |
| UniCmd interface | ~15+ 函数（WIFI_UNIFIED_COMMAND） |

---

## 六、关键发现

1. **统一架构模式**：几乎所有 MURU 控制函数复用同一个 Andes MCU 命令模板，差异仅在于命令 ID 和参数结构体。

2. **双重路径设计**：当 `WIFI_UNIFIED_COMMAND` 启用且 `cap->uni_cmd_support` 为真时，绕过 Andes cmd 层走 UniCmd 路径；否则走传统 Andes cmd 路径。这是向后兼容设计。

3. **唯二主动调用核内 API 的处理器**：`muru_tune_ap_muedca_handler` 在 `#ifdef DOT11_HE_AX` 下通过 `wlan_config_get_he_mu_edca` → `UpdateBeaconHandler_BPCC` 更新 beacon MU_EDCA 参数。这是整个文件中唯一从 MCU 事件回调反向修改 Host 侧配置的地方。

4. **手工配置系统复杂度高**：三个解析器（DL TX / UL TX / 通用）总约 1,500 行，支持 ~40+ 子命令，覆盖 PPDU 格式、RU 分配、Tone Plan、MU-MIMO 分组等所有测试参数。

5. **chip_ops 边界**：8 个函数通过 `struct _RTMP_CHIP_OP` 虚函数表调用，这些函数的具体实现在 chip-specific 层（闭源 `.o` 或 `#ifdef` 分离的源码中）。

6. **cfg80211 集成点**：4 个 `mtk_cfg80211_*` 函数将内核 cfg80211 接口连接到 MURU DL/UL OFDMA/MIMO 控制，通过 `MtCmdSetMuruCfgDlUlVal` 下发 MCU 命令并更新 wdev 配置。

---

*追溯完毕。文件共 6,443 行，86+ 函数，3 种有源码穿透机制（Andes MCU cmd、chip_ops vtable、UniCmd interface）。*
