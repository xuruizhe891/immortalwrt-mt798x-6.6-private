# ap_muru.c 段2 (第3217-6443行) 全链追溯报告

> 追溯日期：2026-07-11
> 文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_muru.c`（共6443行）
> 段2范围：第3217行～第6443行（3227行）
> 入口条件：`#endif /* CFG_SUPPORT_FALCON_MURU */` 包裹全文段2

---

## 一、段2定义函数总表（43个）

| # | 函数名 | 行号 | 行数 | 类别 |
|---|---|---|---|---|
| 1 | `hqa_muru_parse_cmd_param_ultx` | 3218-3444 | 226 | UL参数解析 |
| 2 | `muru_parse_cmd_param_muru_manual_config` | 3446-4359 | 913 | DL+UL综合参数解析（巨型函数） |
| 3 | `hqa_muru_set_dl_tx_muru_config` | 4361-4448 | 87 | DL手动配置入口 |
| 4 | `hqa_muru_set_ul_tx_muru_config` | 4450-4546 | 96 | UL手动配置入口 |
| 5 | `hqa_muru_set_ul_tx_trigger` | 4548-4570 | 22 | UL触发使能 |
| 6 | `hqa_muru_reset_ul_tx_cnt` | 4572-4625 | 53 | UL TX计数复位 |
| 7 | `hqa_muru_get_ul_tx_cnt` | 4627-4682 | 55 | UL TX计数读取 |
| 8 | `hqa_muru_set_mu_tx_pkt_en` | 4684-4710 | 26 | MU TX包使能 |
| 9 | `hqa_muru_set_mu_tx_pkt_cnt` | 4712-4742 | 30 | MU TX包计数 |
| 10 | `set_muru_mu_tx_pkt_en` | 4744-4784 | 40 | MCU命令：MU TX使能 |
| 11 | `set_muru_mu_tx_pkt_cnt` | 4786-4830 | 44 | MCU命令：MU TX计数 |
| 12 | `set_muru_mudl_ack_policy` | 4832-4870 | 38 | MCU命令：DL ACK策略 |
| 13 | `set_muru_trig_type` | 4872-4910 | 38 | MCU命令：Trigger类型 |
| 14 | `set_muru_trig_variant` | 4912-4924 | 12 | MCU命令：Trigger变体 |
| 15 | `set_muru_cert_muedca_override` | 4926-4966 | 40 | MCU命令：MU EDCA覆盖 |
| 16 | `set_muru_manual_config` | 4968-5087 | 119 | 手动配置总入口 |
| 17 | `set_pqs_manual_scs` | 5089-5100 | 11 | PQS手动SCS |
| 18 | `set_muru_bf_in_acq` | 5102-5111 | 9 | BF in ACQ配置 |
| 19 | `set_muru_debug_info` | 5113-5215 | 102 | 调试信息转储+FW dump |
| 20 | `set_disable_contention_tx` | 5218-5254 | 36 | MCU命令：禁止竞争TX |
| 21 | `set_test_mode_tbrx_config` | 5257-5367 | 110 | TBRX测试配置（仅UNI_CMD） |
| 22 | `wifi_test_muru_set_manual_config` | 5369-5486 | 117 | MCU命令：设置手动配置 |
| 23 | `wifi_test_muru_ul_tx_trigger` | 5489-5539 | 50 | MCU命令：UL触发 |
| 24 | `wifi_test_muru_set_arb_op_mode` | 5541-5587 | 46 | MCU命令：ARB操作模式 |
| 25 | `muru_tam_arb_op_mode` | 5590-5602 | 12 | TAM ARB模式封装 |
| 26 | `muru_update_he_cfg` | 5604-5667 | 63 | HE配置更新 |
| 27 | `muru_cfg_dlul_limits` | 5669-5720 | 51 | MCU命令：DL/UL限制 |
| 28 | `MtCmdSetMuruCfgDlUlVal` | 5722-5785 | 63 | MCU命令：DL/UL使能 |
| 29 | `SetMuruCfgDlUlVal` | 5787-5869 | 82 | DL/UL值设置入口 |
| 30 | `mtk_cfg80211_Set_MuOfdma_Dl_Enable` | 5872-5906 | 34 | cfg80211：DL OFDMA |
| 31 | `mtk_cfg80211_Set_MuOfdma_Ul_Enable` | 5908-5942 | 34 | cfg80211：UL OFDMA |
| 32 | `mtk_cfg80211_Set_MuMimo_Dl_Enable` | 5944-5980 | 36 | cfg80211：DL MIMO |
| 33 | `mtk_cfg80211_Set_MuMimo_Ul_Enable` | 5982-6017 | 35 | cfg80211：UL MIMO |
| 34 | `set_muru_debug_flow_info` | 6021-6102 | 81 | MCU命令：调试流信息 |
| 35 | `set_muru_mdvt_flow_info` | 6104-6118 | 14 | MDVT流信息 |
| 36 | `set_muru_mdvt_param_info` | 6120-6156 | 36 | MDVT参数信息 |
| 37 | `wifi_test_agg_policy` | 6158-6214 | 56 | MCU命令：聚合策略 |
| 38 | `hqa_muru_set_agg_policy` | 6216-6240 | 24 | 聚合策略入口 |
| 39 | `ShowMuruLastSplByQid` | 6242-6280 | 38 | 显示最后SPL By QID |
| 40 | `wifi_muru_get_fw_black_list_ctrl` | 6282-6326 | 44 | 获取FW黑名单控制 |
| 41 | `wifi_muru_set_drv_black_list_ctrl` | 6328-6370 | 42 | 设置驱动黑名单控制 |
| 42 | `get_muru_fw_black_list_ctrl` | 6372-6395 | 23 | 获取FW黑名单入口 |
| 43 | `set_muru_drv_black_list_ctrl` | 6397-6440 | 43 | 设置驱动黑名单入口 |

---

## 二、调用链详细追溯

### 调用链1：hqa_muru_parse_cmd_param_ultx（入口函数）

```
入口：hqa_muru_parse_cmd_param_ultx (3218)
  ├─ strcmp(type, "comm_cfg")  → C标准库
  ├─ strsep(&val, ":")  → C标准库
  ├─ os_str_tol(pch, 0, 10) → simple_strtol 内核函数  [定义: rt_linux.c:3208]
  ├─ HcGetWmmIdx(pAd, wdev) → 宏 #define HcGetWmmIdx(_pAd, _pwdev) ((_pwdev)->WmmIdx)  [定义: hdev_ctrl.h:161]
  ├─ strcmp(type, "comm_ta") → C标准库
  ├─ strcmp(type, "ul_trig_cfg") → C标准库
  ├─ strcmp(type, "user") → C标准库
  ├─ MTWF_PRINT → printk / pr_cont  [定义: rt_linux.h:683/685]
  ├─ MTWF_DBG(...) → 条件调试宏  [定义: debug.h:413]
  └─ MURU_MANUAL_CFG_CHK → 宏 #define MURU_MANUAL_CFG_CHK(_value, _mask) (((_value & (_mask)) == _mask) ? TRUE : FALSE)  [定义: ap_muru.h:776]
```

**调用者**：被 `hqa_muru_set_ul_tx_muru_config` (4534行) 注册为参数解析回调。

**返回值处理**：
- 返回 `INT32`，`TRUE`(1) 表示成功，`FALSE`(0) 表示失败
- 调用点 (4536行)：`if (Ret == FALSE) goto error`
- 所有错误路径统一跳转到 `error:` 标签 (3439行)，打印调试日志后 `return status`

**异常路径**：
- 每个 `strsep` 返回 NULL 时：`status = FALSE; goto error` (共10处)
- `user_idx >= MAX_NUM_TXCMD_USER_INFO`：直接 `goto error`（status保持FALSE）
- 通过 `pu4ManCfgBmpUl/Cmm` 位图标记已设置的字段

**条件编译**：
- `#if defined(CONFIG_WLAN_SERVICE)` ... `#endif`：包裹全部处理体，关闭时直接 `return FALSE`

---

### 调用链2：muru_parse_cmd_param_muru_manual_config（巨型函数，913行）

```
入口：muru_parse_cmd_param_muru_manual_config (3446)
  ├── Common字段组：
  │   ├─ strcmp("global_comm_band", type)  → C标准库
  │   ├─ strcmp("global_comm_wmm", type)   → C标准库
  │   ├─ strcmp("global_comm_proc_type", type) → C标准库
  │   ├─ strsep, os_str_tol, MTWF_PRINT, *pCfgBmpCmm |= MURU_FIXED_CMM_*
  │   └─ status = TRUE / goto error
  │
  ├── DL字段组：
  │   ├─ "dl_comm_bw" (3527), "dl_comm_gi" (3544), "dl_comm_txmode" (3561)
  │   ├─ "dl_comm_user_cnt" (3578) → pAd->CommonCfg.HE_OfdmaUserNum 检查
  │   ├─ "dl_comm_ack_ply" (3601), "dl_comm_txpwr" (3618)
  │   ├─ "dl_user_wlan_idx" (3635) → 循环 loop_cnt = pCfgDl->u1UserCnt
  │   ├─ "dl_user_cod" (3663), "dl_user_mcs" (3691), "dl_user_nss" (3719)
  │   ├─ "dl_comm_toneplan" (3747) → switch(pCfgDl->u1Bw) 分20/40/80/160MHz
  │   ├─ "dl_comm_ltf" (3806), "dl_user_ack_policy" (3823)
  │   └─ "dl_user_ru_alloc" (3850) → 双层 strsep [RBN]:[RU alloc]
  │
  ├── UL字段组：
  │   ├─ "ul_comm_user_cnt" (3888) → pAd->CommonCfg.HE_OfdmaUserNum 检查
  │   ├─ "ul_comm_ack_type" (3911), "ul_comm_trig_intv" (3928)
  │   ├─ "ul_comm_trig_cnt" (3946), "ul_comm_trig_type" (3964)
  │   ├─ "ul_comm_ta" (3981) → MAC地址6字节
  │   ├─ "ul_comm_bw" (4002), "ul_comm_gi_ltf" (4019)
  │   ├─ "ul_comm_length" (4036), "ul_comm_tf_pad" (4053)
  │   ├─ "ul_comm_rx_hetb_cfg1" (4079), "ul_comm_rx_hetb_cfg2" (4096)
  │   ├─ "ul_user_wlan_idx" (4113), "ul_user_cod" (4139)
  │   ├─ "ul_user_mcs" (4165), "ul_user_ssAlloc_raru" (4192)
  │   ├─ "ul_user_rssi" (4219)
  │   ├─ "ul_comm_toneplan" (4246) → switch(u1UlBw) 分20/40/80/160MHz
  │   ├─ "ul_user_ru_alloc" (4305)
  │   └─ "ul_user_rx_nonsf_en_bitmap" (4341)
  │
  └── 异常路径：
      ├─ 每个 strsep 返回 NULL → status=FALSE; goto error
      ├─ DL/UL user配置前检查 MURU_MANUAL_CFG_CHK(user_cnt)
      ├─ toneplan配置前检查 MURU_MANUAL_CFG_CHK(bw)
      └─ error: → MTWF_DBG + return status
```

**调用者**：被 `set_muru_manual_config` (5075行) 注册为参数解析回调。

**关键变量**：
- `pCfgDl`, `pCfgUl`, `pCfgCmm` → 指向 `pMuruManCfg->rCfg*`
- `pCfgBmpDl/Ul/Cmm` → 指向 `pMuruManCfg->u4ManCfgBmp*`
- `pUsrLstDl/Ul` → `&gu4MuruManCfgUsrListDl/Ul`
- `arUserInfoDl[]/arUserInfoUl[]` → 用户信息数组

---

### 调用链3：hqa_muru_set_dl_tx_muru_config（DL配置入口）

```
入口：hqa_muru_set_dl_tx_muru_config (4361)
  ├── #ifdef WIFI_UNIFIED_COMMAND
  │   ├── hc_get_chip_cap(pAd->hdev_ctrl) → RTMP_CHIP_CAP*  [声明: hdev_ctrl.h:229]
  │   └── if (cap->uni_cmd_support) return uni_hqa_muru_set_dl_tx_muru_config(pAd, arg)  [有源码: UNI_CMD路径]
  │
  ├── strcmp("init", param_type):
  │   ├── os_zero_mem(pCfgDl, sizeof(...))  [声明: mt_os_util.h:39]
  │   └── pAd->CommonCfg.HE_OfdmaUserNum / HE_PpduFmt / HE_OfdmaSchType 检查
  │
  ├── strcmp("update", param_type):
  │   └── if (*pu4UsrList == 0) → wifi_test_muru_set_manual_config(pAd, &grCmdMuruManCfgInf)  [段2: 5369]
  │
  └── else分支：
      ├── rtstrchr(param_type, sep_val) → char *rtstrchr(char *s, int c)  [声明: rt_os_util.h:560]
      └── hqa_muru_parse_cmd_param_dltx(pAd, param_type, param_val, &grCmdMuruManCfgInf)
          → 定义在段1 (2861行)
```

---

### 调用链4：hqa_muru_set_ul_tx_muru_config（UL配置入口）

```
入口：hqa_muru_set_ul_tx_muru_config (4450)
  ├── #ifdef WIFI_UNIFIED_COMMAND
  │   └── uni_hqa_muru_set_ul_tx_muru_config(pAd, arg)  [有源码: UNI_CMD路径]
  │
  ├── "init" → os_zero_mem(pCfgUl, sizeof(...)) + pAd->CommonCfg 检查
  ├── "update" → wifi_test_muru_set_manual_config(pAd, &grCmdMuruManCfgInf)
  └── else → hqa_muru_parse_cmd_param_ultx(pAd, ...)  [段2: 3218]
```

---

### 调用链5：MCU命令发送函数（标准模式）

所有发送MCU命令的函数遵循完全相同的模式，以 `wifi_test_muru_set_manual_config` 为代表：

```
wifi_test_muru_set_manual_config (5369)
  ├── cpu2le32(pMuruManCfg->u4ManCfgBmp*) → 大端转换 [rtmp_comm.h:192/207]
  ├── cpu2le16(u2WlanIdx/u2TxPwrAlpha)  → 大端转换 [rtmp_comm.h:194/209]
  │
  ├── AndesAllocCmdMsg(pAd, sizeof(cmd) + sizeof(param))
  │   └── hif_mcu_alloc_msg(ad, length, TRUE) [andes_core.c:97]
  │       └── if ops->mcu_alloc_msg 存在则调用，否则 AndesAllocCmdMsgGe [hdev_ctrl.c:2390]
  │           → 有源码：mcu_alloc_msg 是 HIF ops 函数指针
  │
  ├── SET_CMD_ATTR_MCU_DEST(attr, HOST2N9)  → HOST2N9 = 0  [mt_cmd.h:101/264]
  ├── SET_CMD_ATTR_TYPE(attr, EXT_CID)       → EXT_CID = 0xED  [mt_cmd.h:586/266]
  ├── SET_CMD_ATTR_EXT_TYPE(attr, EXT_CMD_ID_MURU_CTRL) → 0x9F  [mt_cmd.h:761/268]
  ├── SET_CMD_ATTR_CTRL_FLAGS(attr, INIT_CMD_SET_AND_RETRY) → 0x0A  [mt_cmd.h:221/270]
  ├── SET_CMD_ATTR_RSP_WAIT_MS_TIME(attr, 0)
  ├── SET_CMD_ATTR_RSP_EXPECT_SIZE(attr, 0)
  ├── SET_CMD_ATTR_RSP_WB_BUF_IN_CALBK(attr, NULL)
  ├── SET_CMD_ATTR_RSP_HANDLER(attr, NULL)
  │
  ├── AndesInitCmdMsg(msg, attr) → 从attr填充cmd_msg  [andes_core.c:107]
  ├── AndesAppendCmdMsg(msg, &cmd, sizeof(cmd)) → 拷贝命令ID  [andes_core.c:138]
  ├── AndesAppendCmdMsg(msg, &param/&data, sizeof(...)) → 拷贝参数
  └── AndesSendCmdMsg(pAd, msg) → 最终发送到MCU  [decl: andes_core.h:197]
      → 有源码：内部实现涉及MCU队列/DMA/Pcie通信
```

**所有遵循此模式的函数（13个）：**

| 函数 | 行号 | MCU命令ID | 额外参数 |
|---|---|---|---|
| `wifi_test_muru_set_manual_config` | 5369 | MURU_SET_MANUAL_CONFIG=100 | CMD_MURU_MANCFG_INTERFACER |
| `wifi_test_muru_ul_tx_trigger` | 5489 | MURU_SET_ULTX_TRIGGER=101 | BOOLEAN |
| `hqa_muru_reset_ul_tx_cnt` | 4572 | MURU_SET_ULTX_CNT_RESET=102 | BOOLEAN |
| `hqa_muru_get_ul_tx_cnt` | 4627 | MURU_GET_ULTX_CNT=103 | UINT32 index + EVENT result (查询模式) |
| `wifi_test_agg_policy` | 6158 | MURU_SET_AGGPOLICY=104 | UINT8[2] |
| `set_muru_mu_tx_pkt_cnt` | 4786 | MURU_SET_MU_TX_PKT_CNT=105 | CMD_MURU_SET_MU_TX_PKT_CNT |
| `set_muru_mu_tx_pkt_en` | 4744 | MURU_SET_MU_TX_PKT_EN=106 | CMD_MURU_SET_MU_TX_PKT_CNT |
| `set_muru_mudl_ack_policy` | 4832 | MURU_SET_MUDL_ACK_POLICY=200 | UINT8 |
| `set_muru_trig_type` | 4872 | MURU_SET_TRIG_TYPE=201 | UINT8 |
| `set_disable_contention_tx` | 5218 | MURU_SET_DIS_CNT_TX=203 | UINT8 |
| `set_muru_cert_muedca_override` | 4926 | MURU_SET_CERT_MU_EDCA_OVERRIDE=205 | UINT8 |
| `wifi_test_muru_set_arb_op_mode` | 5541 | MURU_SET_ARB_OP_MODE | UINT8 |
| `set_muru_debug_flow_info` | 6021 | MURU_SET_DBG_INFO | CMD_MURU_SET_DBG_INFO |
| `muru_cfg_dlul_limits` | 5669 | MURU_CFG_DLUL_LIMIT=80 | CMD_MURU_CMM_DLUL_CFG |
| `MtCmdSetMuruCfgDlUlVal` | 5722 | MURU_SET_DLUL_EN=81 | CMD_MURU_SET_DLUL_VAL |
| `ShowMuruLastSplByQid` | 6242 | MURU_GET_LAST_SPL | UINT8 |
| `wifi_muru_set_drv_black_list_ctrl` | 6328 | MURU_SET_DRV_BLACKLIST_CTRL=207 | CMD_SET_MURU_DRV_BLACKLIST_CTRL |
| `set_muru_debug_info`（FW dump部分） | 5113 | MURU_SET_FW_DUMP_MANCFG=208 | UINT8 |
| `wifi_muru_get_fw_black_list_ctrl` | 6282 | MURU_GET_FW_BLACKLIST_CTRL=206 | UINT16 + EVENT result (查询模式) |

**查询模式 vs 设置模式的区别**：
- 设置模式（`INIT_CMD_SET_AND_RETRY`）：`RSP_WAIT_MS_TIME=0`, `RSP_EXPECT_SIZE=0`, `RSP_HANDLER=NULL`
- 查询模式（`INIT_CMD_QUERY_AND_WAIT_RSP`）：`RSP_WAIT_MS_TIME=0`, `RSP_EXPECT_SIZE=sizeof(result)`, `RSP_HANDLER=muruEventDispatcher`, `RSP_WB_BUF_IN_CALBK=&result`
  - 使用查询模式的函数：`hqa_muru_get_ul_tx_cnt` (4627), `wifi_muru_get_fw_black_list_ctrl` (6282)

---

### 调用链6：WIFI_UNIFIED_COMMAND 分支（并行路径）

所有 `#ifdef WIFI_UNIFIED_COMMAND` 块中，根据 `cap->uni_cmd_support` 标志，可选择走 UNI_CMD 路径：

```
hc_get_chip_cap(pAd->hdev_ctrl) → 获取芯片能力结构体
  └── 声明: hdev_ctrl.h:229
  └── hc_get_chip_cap() 实现 → 从 hdev_ctrl 提取 cap 指针
      → 有源码：hdev_ctrl 由芯片初始化代码填充

if (cap->uni_cmd_support)
    return UniCmdMuruParameterSet(pAd, arg, UNI_CMD_MURU_XXX);
    → 定义: cmm_fw_uni_cmd.c:19733（源文件 19733 行）
    → 有源码：UNI_CMD 使用 TLV 协议封装，内部分片发送
```

**UNI_CMD 命令表：**

| 函数中使用的枚举 | 对应 UNI_CMD 宏 |
|---|---|
| `hqa_muru_reset_ul_tx_cnt` | UNI_CMD_MURU_SET_ULTX_CNT_RESET |
| `hqa_muru_get_ul_tx_cnt` | UNI_CMD_MURU_GET_ULTX_CNT |
| `set_muru_mudl_ack_policy` | UNI_CMD_MURU_SET_MUDL_ACK_POLICY |
| `set_muru_trig_type` | UNI_CMD_MURU_SET_TRIG_TYPE |
| `set_muru_trig_variant` | UNI_CMD_MURU_SET_TRIG_VARIANT |
| `set_muru_cert_muedca_override` | UNI_CMD_MURU_SET_CERT_MU_EDCA_OVERRIDE |
| `wifi_test_muru_ul_tx_trigger` | UNI_CMD_MURU_SET_ULTX_TRIGGER |
| `wifi_test_muru_set_arb_op_mode` | UNI_CMD_MURU_SET_ARB_OP_MODE |
| `muru_cfg_dlul_limits` | UNI_CMD_MURU_CFG_DLUL_LIMIT |
| `MtCmdSetMuruCfgDlUlVal` | UNI_CMD_MURU_SET_DLUL_EN |
| `set_muru_debug_flow_info` | UNI_CMD_MURU_DBG_INFO |
| `set_muru_mdvt_flow_info` | UNI_CMD_MURU_MDVT_INFO |
| `wifi_test_agg_policy` | UNI_CMD_MURU_SET_AGGPOLICY |
| `wifi_muru_get_fw_black_list_ctrl` | UNI_CMD_MURU_GET_FW_BLACKLIST_CTRL |
| `set_test_mode_tbrx_config` | UNI_CMD_TEST_MODE_TBRX_CONFIG |
| `set_muru_manual_config` (设置) | UNI_CMD_MURU_SET_MANUAL_CONFIG (通过 uni_set_muru_manual_config) |
| `set_muru_bf_in_acq` | UNI_CMD_MURU_SET_BF_IN_AC01 |

---

### 调用链7：set_muru_manual_config（手动配置总入口）

```
入口：set_muru_manual_config (4968)
  ├── uni_cmd_support → uni_set_muru_manual_config(pAd, arg)  [有源码]
  │
  ├── "dl_init" (4999): os_zero_mem(pCfgDl) + CommonCfg 初始化
  ├── "ul_init" (5025): os_zero_mem(pCfgUl) + CommonCfg 初始化
  ├── "update"  (5062): wifi_test_muru_set_manual_config(pAd, &grCmdMuruManCfgInf)
  └── else (5067):
      ├── rtstrchr 分割 "type:val"
      └── muru_parse_cmd_param_muru_manual_config(pAd, type, val, &grCmdMuruManCfgInf)  [段2: 3446]
```

---

### 调用链8：cfg80211 接口函数

```
mtk_cfg80211_Set_MuOfdma_Dl_Enable (5872)  [guarded by RT_CFG80211_SUPPORT]
  ├── hc_get_bssidx(wdev) → ops->get_bssidx(wdev)  [hdev_ctrl.c:61]
  │   → 有源码：get_bssidx 为 hdev_ops 函数指针
  ├── wlan_config_set_mu_dl_ofdma(wdev, enable)  [config_he.c:203]
  │   → 设置 wpf_cfg 中的 mu_dl_ofdma 标志
  └── MtCmdSetMuruCfgDlUlVal(pAd, MURU_SET_DLUL_BY_BSS, IfIdx, BIT(MURU_CFG_DL_OFDMA), enable<<MURU_CFG_DL_OFDMA)

mtk_cfg80211_Set_MuOfdma_Ul_Enable (5908)
  ├── hc_get_bssidx(wdev)
  ├── wlan_config_set_mu_ul_ofdma(wdev, enable)
  └── MtCmdSetMuruCfgDlUlVal(... BIT(MURU_CFG_UL_OFDMA) ...)

mtk_cfg80211_Set_MuMimo_Dl_Enable (5944)
  ├── hc_get_bssidx(wdev)
  ├── wlan_config_set_mu_dl_mimo(wdev, enable)
  ├── wlan_config_set_vht_bfer_cap_mu(wdev, enable)
  ├── MtCmdSetMuruCfgDlUlVal(... BIT(MURU_CFG_DL_MIMO) ...)
  └── UpdateBeaconHandler(wdev->sys_handle, wdev, BCN_REASON(BCN_UPDATE_IE_CHG))
      → 定义: bcn.c:1556 [有源码：beacon更新涉及FW通信]

mtk_cfg80211_Set_MuMimo_Ul_Enable (5982)
  ├── hc_get_bssidx(wdev)
  ├── wlan_config_set_mu_ul_mimo(wdev, enable)
  ├── MtCmdSetMuruCfgDlUlVal(... BIT(MURU_CFG_UL_MIMO) ...)
  └── UpdateBeaconHandler(...)
```

**注意**: 4个cfg80211函数共享相同模式：
1. 检查 `pObj->ioctl_if_type` 为 `INT_MBSSID` 或 `INT_MAIN`
2. 通过 `hc_get_bssidx` 获取 IfIdx
3. 设置 `wlan_config` 层标志
4. 通过 `MtCmdSetMuruCfgDlUlVal` 发送MCU命令
5. MIMO函数额外调用 `UpdateBeaconHandler` 触发beacon更新

---

### 调用链9：MDVT 调试功能

```
set_muru_mdvt_flow_info (6104)
  ├── uni_cmd_support → UniCmdMuruParameterSet(pAd, arg, UNI_CMD_MURU_MDVT_INFO)  [有源码]
  └── 非UNI路径: 直接 return TRUE（空操作）

set_muru_mdvt_param_info (6120)
  ├── 遍历 arMuruMdvtParamUpdateTbl[] (段1:38行定义)
  │   └── strcmp(pch, param_field) 匹配参数字符串名
  ├── *pu2Item = arMuruMdvtParamUpdateTbl[i].eItemId
  └── 循环提取 u4Val[j] = os_str_tol(strsep(&arg, "-"), 0, 10)
```

---

### 调用链10：黑名单控制

```
set_muru_drv_black_list_ctrl (6397)
  ├── uni_cmd_support → uni_muru_set_drv_black_list_ctrl(pAd, arg)  [有源码]
  └── 非UNI路径:
      ├── strsep 解析 u2WlanId 和 temp 标志位
      ├── 从 temp 提取 DL_OFDMA_DISABLE / UL_OFDMA_DISABLE 位
      └── wifi_muru_set_drv_black_list_ctrl(pAd, &rMuruDrvBlackCtrl)
          → 标准MCU命令模式，cmd=MURU_SET_DRV_BLACKLIST_CTRL=207

get_muru_fw_black_list_ctrl (6372)
  ├── strsep 解析 u2Wcid
  └── wifi_muru_get_fw_black_list_ctrl(pAd, u2Wcid)
      → 查询模式MCU命令，cmd=MURU_GET_FW_BLACKLIST_CTRL=206
      → RSP_HANDLER=muruEventDispatcher (定义在段1:2791)
```

---

### 调用链11：调试信息转储（set_muru_debug_info）

```
set_muru_debug_info (5113)
  ├── os_alloc_mem(pAd, &param, sizeof(...)) → kmalloc  [rt_linux.c:388]
  ├── os_move_mem(param, &grCmdMuruManCfgInf, sizeof(...)) → memcpy
  ├── MTWF_PRINT 打印 CMM/DL/UL 全部配置字段
  ├── os_free_mem(param) → kfree  [rt_linux.c:3129]
  └── if (arg 存在):
      ├── os_str_tol(arg, 0, 10) → 解析FW dump使能标志
      └── 发送 MCU 命令 MURU_SET_FW_DUMP_MANCFG=208
```

---

## 三、条件编译分支表

| 条件宏 | 影响范围 | 分支行为 |
|---|---|---|
| `CONFIG_WLAN_SERVICE` | hqa_muru_parse_cmd_param_ultx (3227) | 未定义时直接 return FALSE |
| `WIFI_UNIFIED_COMMAND` | 多个函数 | 启用时优先检查 cap->uni_cmd_support，走 UNI_CMD 路径 |
| `CFG_BIG_ENDIAN` | 所有 MCU 命令发送函数 | 启用时对 cmd 和参数执行 cpu2le32/16 转换 |
| `RT_CFG80211_SUPPORT` | mtk_cfg80211_* 系列 (5871-6019) | 未定义时整个函数块被跳过 |
| `CFG_SUPPORT_FALCON_MURU` | 整个文件（段2最后一行6443有#endif） | 未定义时整个文件被跳过 |

---

## 四、有源码汇总

| 边界类型 | 具体位置 | 说明 |
|---|---|---|
| **HIF ops 函数指针** | `hif_mcu_alloc_msg` → `ops->mcu_alloc_msg` | [hdev_ctrl.c:2395] 通信层函数指针，由芯片驱动注册 |
| **hdev_ops 函数指针** | `hc_get_bssidx` → `ops->get_bssidx` | [hdev_ctrl.c:65] 硬件抽象层函数指针 |
| **hdev_ops 函数指针** | `hc_get_mac_dev_by_bssidx` → `ops->get_mac_dev_by_bss` | [hdev_ctrl.c:98] |
| **hdev_ctrl 内部结构** | `hc_get_chip_cap` | [hdev_ctrl.h:229] cap结构体由芯片初始化填充 |
| **UNI_CMD TLV协议** | `UniCmdMuruParameterSet` 实现 | [cmm_fw_uni_cmd.c:19733] 内部使用TLV封装，包含分片逻辑 |
| **UNI_CMD uni_*函数** | uni_hqa_muru_set_* / uni_set_muru_* / uni_muru_* | 完整实现位于 cmm_fw_uni_cmd.c，源码19733+行 |
| **AndesSendCmdMsg** | 最终MCU命令发送 | [andes_core.h:197] 涉及到MCU队列/DMA/Pcie硬件通信 |
| **MCU固件端处理** | EXT_CMD_ID_MURU_CTRL = 0x9F | MCU 命令处理 MURU 命令的代码（有源码） |
| **UpdateBeaconHandler** | beacon更新 | [bcn.c:1556] 涉及FW通信 |
| **wlan_config_set_*系列** | config_he.c | 协议层配置更新 |
| **muruEventDispatcher** | 段1:2791定义 | 响应分发器，调用的 muru_get_*_handler 可能涉及有源码 |

---

## 五、函数指针表

| 函数指针 | 位置 | 设置点 | 在段2中的使用 |
|---|---|---|---|
| `ops->mcu_alloc_msg` | hdev_ctrl.c:2395 | 芯片驱动初始化时注册 | AndesAllocCmdMsg → hif_mcu_alloc_msg 调用 |
| `ops->get_bssidx` | hdev_ctrl.c:65 | 芯片驱动初始化时注册 | mtk_cfg80211_* 系列中 hc_get_bssidx 调用 |
| `attr.rsp.handler` | mt_cmd.h:279/284 | SET_CMD_ATTR_RSP_HANDLER 宏 | 查询模式命令设为 muruEventDispatcher |
| `hc_get_chip_ops()` | hdev_ctrl.h:230 | 芯片驱动初始化 | 段2未直接使用 |

---

## 六、全局变量表（段1定义，段2使用）

| 变量名 | 类型 | 定义位置(段1) | 在段2中被使用的位置 |
|---|---|---|---|
| `gu4MuruManCfgUsrListDl` | static UINT32 | 2853 | 3239, 3469, 4382, 4994, 5127 |
| `gu4MuruManCfgUsrListUl` | static UINT32 | 2854 | 3239, 3470, 4471, 4995, 5128 |
| `grCmdMuruManCfgInf` | static CMD_MURU_MANCFG_INTERFACER | 2856 | 4383-4386, 4424, 4472-4475, 4988-4993, 5064, 5075, 5119, 5124, 5610-5615, 5660 |
| `grUniCmdTBRXCfgInf` | static UNI_CMD_TBRX_CFG_INTERFACER | 2858(WIFI_UNIFIED_COMMAND) | 5265, 5273 |
| `arMuruMdvtParamUpdateTbl[]` | const struct | 38 | 6138-6142 |
| `u4MuruMdvtParamUpdateTblSize` | size_t | 62 | 6138 |
| `muruEventDispatcher` | static VOID | 2791 | 4671, 6315（作为RSP_HANDLER回调） |

---

## 七、未检查返回值表

以下函数的返回值在调用点未作检查（或仅赋值未使用）：

| 调用位置 | 被调函数 | 说明 |
|---|---|---|
| 3250, 3255, 3269, ... | `os_str_tol` | 返回值作为参数赋值，未检查转换是否成功 |
| 4424, 4522, 5064, 5660 | `wifi_test_muru_set_manual_config` | Ret 在 caller 中检查，但 `hqa_muru_set_dl_tx_muru_config` 的 init 路径(4416)的 TRUE 赋值在调用前 |
| 4671, 6315 | `muruEventDispatcher` | 作为回调注册，返回值 void |
| 5889, 5925, 5961, 5999 | `hc_get_bssidx` | 返回值赋值给 IfIdx，未检查 -1 失败情况 |
| 5119 | `os_alloc_mem` | 返回值INT未检查（仅检查 param==NULL） |
| 5273 | `UniCmdMuruParameterSet` | 返回值 Ret 直接赋值，error 标签后无返回检查 |

---

## 八、静默错误表

以下错误路径仅在调试等级打印日志而不返回错误码：

| 位置 | 条件 | 行为 |
|---|---|---|
| 3257-3258 | `pCfgCmm->u1Band >= TESTMODE_BAND_NUM` | status = FALSE; goto error（但HcGetWmmIdx已调用不受影响） |
| 3361-3362 | `user_idx >= MAX_NUM_TXCMD_USER_INFO` | 直接 goto error，status 仍为 FALSE |
| 4355-4358 | error 标签 | MTWF_DBG 打印 status，未向上传递错误上下文 |
| 4445-4448 | error 标签 | 打印 Ret，return Ret |
| 5113-5215 | `os_alloc_mem` 失败 | Ret = FALSE; return Ret 直接返回，不goto error |
| 5263-5366 | `set_test_mode_tbrx_config` | 初始化时 os_zero_mem 但未检查后续解析错误 |

---

## 九、与其他模块/文件的接口

| 接口 | 方向 | 目标文件/模块 |
|---|---|---|
| `cmm_fw_uni_cmd.c` 中 `UniCmdMuruParameterSet/Get` | 调用→ | cmm_fw_uni_cmd.c (约19733行) |
| `uni_hqa_muru_set_*` 等函数 | 调用→ | cmm_fw_uni_cmd.c |
| `hif_mcu_alloc_msg` / `AndesSendCmdMsg` | 调用→ | hdev_ctrl.c / andes_core.c → MCU固件 |
| `wlan_config_set_mu_*` | 调用→ | protocol/ax/config_he.c |
| `UpdateBeaconHandler` | 调用→ | common/bcn.c |
| `hc_get_*` 函数族 | 调用→ | hw_ctrl/hdev_ctrl.c |
| `os_*` 函数族 | 调用→ | os/linux/rt_linux.c |
| `arMuruMdvtParamUpdateTbl[]` | 内部数据 | ap_muru.c 段1 (38行) → 段2使用 |
| `grCmdMuruManCfgInf` 等全局变量 | 内部数据 | ap_muru.c 段1 (2853行) → 段2使用 |

---

## 十、段1定义的函数在段2中的使用

| 段1函数 | 段2调用位置 |
|---|---|
| `hqa_muru_parse_cmd_param_dltx` (2861) | hqa_muru_set_dl_tx_muru_config (4436行) |
| `muruEventDispatcher` (2791) | hqa_muru_get_ul_tx_cnt (4671行), wifi_muru_get_fw_black_list_ctrl (6315行) |

---

## 十一、涉及的文件清单

| 文件 | 路径（相对于 package/mtk/drivers/mt_wifi7/src/mt_wifi） |
|---|---|
| 被追溯文件 | `ap/ap_muru.c`（6443行，段2:3217-6443） |
| MURU 头文件 | `include/ap/ap_muru.h`（1301行） |
| HDEV 控制层 | `include/hdev_ctrl.h` / `hw_ctrl/hdev_ctrl.c` |
| Andes MCU 核心 | `include/mcu/andes_core.h` / `chip/mcu/andes_core.c` |
| MCU 命令定义 | `include/mcu/mt_cmd.h` |
| UNI_CMD 接口 | `include/hw_ctrl/cmm_fw_uni_cmd.h` / `chip/mcu/cmm_fw_uni_cmd.c` |
| OS 工具层 | `include/common/mt_os_util.h` / `os/linux/rt_linux.c` |
| OS 字符串工具 | `include/rt_os_util.h` |
| 调试宏 | `include/common/debug.h` |
| 打印宏 | `include/os/rt_linux.h` / `include/os/rt_drv.h` |
| 字节序转换 | `include/rtmp_comm.h` |
| HE 配置 | `protocol/ax/config_he.c` |
| Beacon 更新 | `common/bcn.c` |
| 调试/打印宏头 | `include/os/rt_linux.h` |

---

## 十二、汇总统计

| 项目 | 数值 |
|---|---|
| **调用链条数（独立入口函数）** | 43条（每个段2定义的函数为1条调用链入口） |
| **涉及文件（头文件+源文件）** | 17个 |
| **MCU命令（enum值）** | 19个不同的MURU_SET/GET/CFG命令 |
| **AndesSendCmdMsg ← 有源码：hdev_ctrl.c:147 → 12层到 writel、MCU固件、UpdateBeaconHandler） |
| **条件编译分支** | 5个（CONFIG_WLAN_SERVICE、WIFI_UNIFIED_COMMAND、CFG_BIG_ENDIAN、RT_CFG80211_SUPPORT、CFG_SUPPORT_FALCON_MURU） |
| **函数指针表条目** | 4个（mcu_alloc_msg、get_bssidx、rsp.handler、chip_ops） |
| **全局变量（段1定义段2使用）** | 6个 |
| **未检查返回值** | 5处 |
| **静默错误路径** | 5处 |
| **跨模块接口** | 10个不同的外部模块/文件 |
| **EXPORT_SYMBOL边界标记** | 本文件内无 EXPORT_SYMBOL，函数均为 static 或文件内部 INT32 定义 |
| **UNI_CMD 替代路径** | 18个函数有 UNI_CMD 替代实现 |
| **巨型函数** | `muru_parse_cmd_param_muru_manual_config`（913行）处理约30个命令字 |
