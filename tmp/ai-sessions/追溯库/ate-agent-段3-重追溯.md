# agent.c 段3 全链追溯报告（6609-9819行）

> 追溯日期：2026-07-11
> 目标文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ate/wlan_service/agent/agent.c`（9819行）
> 追溯段：6609-9819
> 体系架构：MediaTek SDK，源于2002 Ralink NDIS架构

---

## 一、段3整体结构概览

段3覆盖以下功能区域：

| 行号范围 | 功能区域 | 性质 |
|---|---|---|
| 6609-6645 | `hqa_testmode_at_cmd_get` - AT命令获取引擎 | static，HQA CMD_SET6 |
| 6647-6678 | `hqa_testmode_at_cmd_set` - AT命令设置引擎 | static，HQA CMD_SET6 |
| 6680-6742 | `hqa_set_ch_power_offset` - 信道功率偏移设置 | static，HQA CMD_SET6 |
| 6744-6806 | `hqa_set_cvt_power_offset` - CVT功率偏移设置 | static，HQA CMD_SET6 |
| 6809-8585 | TXBF系列函数（`#ifdef TXBF_SUPPORT`） | static + 非static导出 |
| 8588-8608 | `CMD_SET6` 命令表 | static数组 |
| 8610-8653 | `CMD_TABLES` 全局命令表 | static数组 |
| 8655-8710 | `mt_agent_hqa_cmd_string_parser` - HQA字符串命令解析器 | 导出 |
| 8712-8803 | `mt_agent_hqa_cmd_handler` - HQA命令总入口 | 导出（agent.h声明） |
| 8809-8845 | `cli_act_cmds[]` - CLI动作命令表 | static数组 |
| 8847-8884 | `mt_agent_cli_act` - CLI动作分发 | 导出（agent.h声明） |
| 8886-8940 | `mt_agent_show_TxDone` / `mt_agent_show_ru_info` | 导出 |
| 8942-8982 | `cli_show_cmds[]` + `mt_agent_cli_show` | static数组 + 导出 |
| 8984-9042 | `cli_set_w_cmds[]` + `mt_agent_cli_set_w` | static数组 + 导出 |
| 9044-9109 | `cli_set_dw_cmds[]` + `mt_agent_cli_set_dw` | static数组 + 导出 |
| 9111-9181 | `mt_agent_set_bw` / `mt_agent_set_ctrl_band` | 导出 |
| 9183-9349 | `mt_agent_set_pwr` / `mt_agent_set_channel` | 导出 |
| 9351-9553 | `mt_agent_set_ru_cli` / `mt_agent_set_txant` / `mt_agent_set_rxant` | 导出 |
| 9555-9723 | `mt_agent_set_payload` / `mt_set_pream_punc` / `mt_agent_set_ch_pwr_offset` / `mt_agent_set_cvt_pwr_offset` | 导出 |
| 9726-9770 | `cli_set_ext_cmds[]` + `mt_agent_cli_set_ext` | static数组 + 导出 |
| 9775-9819 | `mt_agent_init_service` / `mt_agent_exit_service` | 导出（agent.h声明） |

---

## 二、函数调用链逐条追溯

### 调用链1：hqa_testmode_at_cmd_get（6609-6645）

```
入口: hqa_testmode_at_cmd_get(serv_test, hqa_frame_ctrl)
  ├─ 6617 get_param_and_shift_buf(TRUE, sizeof(ext_id), &ext_id, hqa_frame_ctrl)
  │    定义: agent.c:219-318 (static)
  │    功能: 从HQA帧/字符串缓冲区解析参数
  │    实现: type==1走字符串token解析（agent_cfg_find_next_token）
  │          type==0走memcpy +字节序转换
  │    ret: SERV_STATUS_SUCCESS / AGENT_INVALID_NULL_POINTER / AGENT_NOT_SUPPORTED / AGENT_INVALID_PARAM
  │    异常: 返回时hqa_frame->pars_idx偏移增加
  ├─ 6620 get_param_and_shift_buf(TRUE, sizeof(funcId), &funcId, hqa_frame_ctrl)
  ├─ 6623 get_param_and_shift_buf(TRUE, sizeof(data), &data, hqa_frame_ctrl)
  ├─ 6626 MTWF_DBG(NULL, DBG_CAT_TEST, CATTEST_ATE, DBG_LVL_NOTICE, ...)
  │    定义: rt_linux.h -> #define MTWF_DBG (wrapper around printk)
  │    注意: 参数1 NULL意味着无adapter上下文, 仅分类/级别过滤
  ├─ 6629 net_ad_get(winfos, funcId, data, &ret_data)
  │    定义: glue/osal/logan/net_adaption_logan.c:5313-5330
  │    实现: GET_PAD_FROM_NET_DEV(ad, winfos->net_dev) → MtCmdGetTestEngine(ad, id, data, rsp_data)
  │    边界: → MtCmdGetTestEngine 在mt_wifi核心驱动中 → 经FW CMD下发到固件
  │          参考: include/oid.h RF_AT_FUNCID_* enum
  │    异常路径: ad==NULL → return SERV_STATUS_OSAL_NET_INVALID_PAD
  │              MtCmdGetTestEngine失败 → return (错误码)
  ├─ 6635 ret_data = SERV_OS_HTONL(ret_data)
  │    宏: 主机到网络字节序(32位)
  ├─ 6638 sys_ad_move_mem(..., sizeof(ext_id))
  │    定义: glue/osal/logan/sys_adaption_logan.c / sys_adaption.h
  │    实现: memcpy封装
  ├─ 6640 sys_ad_move_mem(..., sizeof(ret_data))
  ├─ 6642 update_hqa_frame(hqa_frame_ctrl, len, ret) ← 本地函数
  │    定义: agent.c:440-451 (static)
  │    功能: 设置hqa_frame长度和状态码
  │    实现: type==0走网络字节序, type==1直接赋值
  └─ 6644 return ret
```

### 调用链2：hqa_testmode_at_cmd_set（6647-6678）

```
入口: hqa_testmode_at_cmd_set(serv_test, hqa_frame_ctrl)
  流程与get基本一致，差异点：
  ├─ 6667 net_ad_set(winfos, funcId, data)  【而非net_ad_get】
  │    定义: glue/osal/logan/net_adaption_logan.c（临近net_ad_get位置）
  │    实现: GET_PAD_FROM_NET_DEV → MtCmdSetTestEngine(ad, id, data)
  │    边界: → MtCmdSetTestEngine 经FW CMD下发
  │    返回值: SERV_STATUS_SUCCESS / OSAL_NET_* 错误码
  │    注意: 返回值未检查！函数假设set永远成功
  └─ 6675 update_hqa_frame(hqa_frame_ctrl, 2+sizeof(ext_id), ret)
  └─ 返回 ret (恒为SERV_STATUS_SUCCESS, 因net_ad_set返回值被忽略)
```

### 调用链3：hqa_set_ch_power_offset（6680-6742）

```
入口: hqa_set_ch_power_offset(serv_test, hqa_frame_ctrl)
  ├─ 6690 get_param_and_shift_buf(... &band_idx ...)
  ├─ 6692 get_param_and_shift_buf(... &ant_idx ...)
  ├─ 6694 get_param_and_shift_buf(... &ch_pwr_offset ...)
  ├─ 6697 if (band_idx >= TEST_BAND_NUM) → return SERV_STATUS_AGENT_INVALID_BANDIDX
  ├─ 6703 mt_serv_get_serv_test_by_band(&serv_test, band_idx)
  │    定义: service/service_test.c:4324-4344
  │    实现: net_ad_multi_inf_get_pAd_by_Band → net_ad_wrap_service
  │    异常: ad==NULL → serv_test=NULL → ret=SERV_STATUS_SERV_TEST_INVALID_NULL_POINTER
  ├─ 6710 if (ant_idx >= TEST_ANT_NUM) → return SERV_STATUS_AGENT_INVALID_PARAM
  ├─ 6716 参数范围检查(ch_pwr_offset范围0x80-0x8f或0xc0-0xcf)
  │    超出 → ret赋值 goto err
  ├─ 6725-6729 CONFIG_SET_PARAM(serv_test, pwr_param.band_idx, ...) 等3次
  │    宏定义: service_test.h:44-45 → serv_test->test_config.pwr_param.band_idx = val
  ├─ 6732 mt_serv_tx_power_operation(serv_test, SERV_TEST_TXPWR_SET_CH_PWR_OFFSET)
  │    声明: service_test.h（函数声明）
  │    实现: service/service_test.c（搜索定位）
  │          内部通过 serv_test->test_op 函数指针调用底层HAL操作
  │    边界: → HAL层(glue/hal/logan/) → mt_op_set_ch_pwr_offset(winfos, configs, band_idx, pwr_param)
  ├─ 6739 update_hqa_frame(hqa_frame_ctrl, 2, ret)   ← err标签处
  └─ 返回 ret
```

### 调用链4：hqa_set_cvt_power_offset（6744-6806）

结构与调用链3高度相似:
- 参数检查范围: cvt_pwr_offset范围0x80-0xbc或0xc0-0xfc
- 操作类型: `SERV_TEST_TXPWR_SET_CVT_PWR_OFFSET`
- 底层: → mt_serv_tx_power_operation → mt_op_set_cvt_pwr_offset

### 调用链5~12：TXBF系列（#ifdef TXBF_SUPPORT 6809-8585）

#### 5. hqa_get_ibf_status_ext（6810-6862）
```
入口: hqa_get_ibf_status_ext(serv_test, hqa_frame_ctrl)
  ├─ 6821-6822 get_param_and_shift_buf(×2) 解析ext_id, band_idx
  ├─ 6824 mt_serv_get_serv_test_by_band(&serv_test, band_idx)
  ├─ 6831 CONFIG_GET_PARAM(serv_test, txbf_info)
  │    宏: serv_test->test_config.txbf_info
  ├─ 6835 CONFIG_GET_PARAM(serv_test, iBFCalStatus)
  ├─ 6838 CONFIG_GET_PARAM(serv_test, op_mode)
  ├─ 6840 CONFIG_SET_PARAM(serv_test, op_mode, oper_mode & ~fTEST_IN_BF)
  ├─ 6843-6845 if (txbf_info) sys_ad_free_mem(txbf_info); txbf_info = NULL
  ├─ 6849-6854 构造响应帧（ext_id + status）
  ├─ 6855 update_hqa_frame(hqa_frame_ctrl, hqa_len, ret)
  └─ 返回 ret
```

#### 6. hqa_set_ibf_value_ext（6865-7180）- 核心TXBF命令分发器

```
入口: hqa_set_ibf_value_ext(serv_test, hqa_frame_ctrl)
  ├─ 6886 sys_ad_alloc_mem(&cmd, HQA_BF_STR_SIZE)
  │    定义: glue/osal/logan/sys_adaption_logan.c:35-42
  │    实现: kmalloc(size, GFP_ATOMIC)
  │    异常: kmalloc失败 → ret=SERV_STATUS_OSAL_SYS_FAIL → goto HQA_IBF_CMD_FAIL
  ├─ 6898 sys_ad_zero_mem(cmd, HQA_BF_STR_SIZE) → memset(cmd, 0, size)
  ├─ 6900-6921 get_param_and_shift_buf(×10次) 解析ext_id, action, arg[0-7], ctrl_band_idx
  ├─ 6923 mt_serv_get_serv_test_by_band(&serv_test, ctrl_band_idx)
  │    异常→清cmd→返回
  ├─ 6934 CONFIG_GET_PARAM(serv_test, txbf_info)
  └─ switch(action) 分发 (以下为case详情):

  HQA_TXBF_INIT (6938):
    ├─ snprintf(cmd, HQA_BF_STR_SIZE, "%d", arg[0])
    ├─ os_snprintf_error(HQA_BF_STR_SIZE, sRet)  // 仅DBG
    └─ mt_agent_set_txbf_dut_init_proc(serv_test, cmd)
       定义: agent.c:8428-8584 (本文件)
       内部: GET_PAD_FROM_NET_DEV → SetATESa / SetATEBssid / SetATEDa
             → CONFIG_SET_PARAM 设置 tx_mode / mcs / sgi / ipg / ibf / ebf
             → 根据SERV_TX_PATH_* 调用 mt_agent_set_txant / mt_agent_set_rxant
             → op->op_set_tr_mac(...) ← 函数指针调用
             → mt_serv_set_ibf_inst_cal_init(serv_test)
       边界: SetATESa等 → os/linux/ap_ioctl.c (iwpriv handler)
             op_set_tr_mac → glue/hal/logan/operation_logan.c (mt_op_set_tr_mac)

  HQA_CHANNEL (6946):
    └─ mt_agent_set_channel(serv_test, cmd)
       定义: agent.c:9235-9349

  HQA_TX_MCS (6958):
    └─ CONFIG_SET_PARAM(serv_test, mcs, arg[0])

  HQA_TX_POW0 (6962):
    └─ mt_agent_set_pwr(serv_test, cmd)
       定义: agent.c:9183-9233

  HQA_TX_ANT (6970):
    └─ mt_agent_set_txant(serv_test, cmd)
       定义: agent.c:9441-9512

  HQA_RX_FRAME (6978):
    ├─ mt_serv_stop_tx(serv_test)   // service_test.c
    └─ mt_serv_start_rx(serv_test)  // service_test.c

  HQA_RX_ANT (6983):
    └─ mt_agent_set_rxant(serv_test, cmd)
       定义: agent.c:9514-9553

  HQA_TXBF_LNA_GAIN (6991):
    └─ mt_agent_set_txbf_lna_gain(serv_test, cmd)
       定义: agent.c:7398-7412

  HQA_IBF_PHASE_COMP (6999):
    ├─ snprintf(cmd, ..., "%02x:%02x:%02x:%02x:%02x", arg[0-4])
    └─ mt_agent_set_ibf_phase_comp(serv_test, cmd)
       定义: agent.c:7652-7704
       → mt_serv_set_ibf_phase_comp(...)  // 边界→HAL层

  HQA_IBF_TX (7016):
    ├─ snprintf(cmd, ..., "%02x:%02x:%02x", arg[0-3])
    └─ mt_agent_set_tx_pkt_with_ibf(serv_test, cmd)
       定义: agent.c:8190-8239
       → mt_serv_set_tx_pkt_with_ibf(serv_test, wlan_idx, tx_cnt, fg_bf, fg_tx_param_update)

  HQA_IBF_PROF_UPDATE (7035):
    ├─ mt_agent_set_ibf_profile_update(serv_test, cmd)
    │   定义: agent.c:8242-8282 → mt_serv_set_ibf_profile_update
    ├─ 二次cmd拼装: "01:00:01:00:01" (按band_idx)
    └─ mt_agent_set_txbf_tx_apply(serv_test, cmd)
       定义: agent.c:7612-7649 → mt_serv_set_txbf_tx_apply

  HQA_EBF_PROF_UPDATE (7079):
    └─ mt_agent_set_ebf_profile_update(serv_test, cmd)
       定义: agent.c:8285-8325 → mt_serv_set_ebf_profile_update

  HQA_IBF_INST_CAL (7095):
    ├─ CONFIG_GET/SET_PARAM(serv_test, op_mode) |= fTEST_IN_BF
    └─ mt_agent_set_ibf_inst_cal(serv_test, cmd)
       定义: agent.c:8328-8381 → mt_serv_set_ibf_inst_cal

  HQA_IBF_INST_VERIFY (7119):
    ├─ 同HQA_IBF_INST_CAL但强制phase_cal=4, lna_gain_level=1
    └─ mt_agent_set_ibf_inst_cal(serv_test, cmd)

  HQA_TXBF_GD_INIT (7143): break (空操作)

  HQA_IBF_PHASE_E2P_UPDATE (7146):
    └─ mt_agent_set_ibf_phase_cal_e2p_update(serv_test, cmd)
       定义: agent.c:7348-7395 → mt_serv_set_ibf_phase_cal_e2p_update
```

**关键变量:**
- `action` (line 6875): 决定TXBF子命令类型, 取值enum HQA_BF_CMD_ID
- `arg[8]` (line 6875): 子命令参数, 由hqa帧解析
- `cmd` (line 6877): snprintf构建的命令字符串指针, kmalloc分配, 函数末尾free
- `ctrl_band_idx` (line 6869): 控制band索引
- `txbf_info` (line 6869): TXBF信息指针, 来自CONFIG_GET_PARAM

**内存生命周期:**
- line 6886: `sys_ad_alloc_mem(&cmd, HQA_BF_STR_SIZE)` → line 7177: `sys_ad_free_mem(cmd)`
- 异常路径: line 6928-6929 (mt_serv_get_serv_test_by_band失败时提前free)
- line 7166 `HQA_IBF_CMD_FAIL`标签: fall-through到line 7176-7177的free

#### 7. hqa_update_ibf_chan_prof_update_ext（7183-7285）
```
├─ sys_ad_alloc_mem(&cmd, HQA_BF_STR_SIZE) → goto HQA_PROFILE_UPDATE_FAIL
├─ sys_ad_zero_mem(cmd, HQA_BF_STR_SIZE)
├─ get_param_and_shift_buf(×11~13次) 解析h11~angle_h51
├─ 7232 if (tx_ant > 4) 则额外读h51, angle_h51
├─ mt_serv_get_serv_test_by_band(&serv_test, band_idx)
├─ snprintf(cmd, ..., tx_ant<=4 ? 11个参数 : 13个参数)
├─ mt_agent_set_txbf_chan_profile_update(serv_test, cmd)
│  定义: agent.c:8384-8425 → mt_serv_set_txbf_chan_profile_update
└─ update_hqa_frame → free cmd → 返回
```

#### 8. hqa_update_ibf_chan_prof_update_all_ext（7288-7345）
```
├─ get_param_and_shift_buf(×6次) ext_id, pfmu_idx, band_idx, temp×3
├─ mt_serv_get_serv_test_by_band(&serv_test, band_idx)
├─ 7320 tx_ant<=4 → mt_serv_set_txbf_profile_data_Write_20m_all
│          否则 → mt_serv_set_txbf_profile_data_Write_20m_all_5x5
│  边界: → service_test.c → HAL层
└─ update_hqa_frame → 返回
```

#### 9. mt_agent_set_ibf_phase_cal_e2p_update（7348-7395）- 非static导出
```
├─ arg==NULL → INVALID_PARAM
├─ strlen(arg)!=8 → INVALID_PARAM
├─ agent_trtok(arg, ":") 循环解析3个16进制token (group_idx, fgSx2, update_type)
│  agent_trtok定义: agent.c:22-45 (string tokenizer, strspn/strpbrk基)
├─ mt_serv_set_ibf_phase_cal_e2p_update(serv_test, group_idx, fgSx2, update_type)
│  边界: → service_test.c → HAL层
└─ 返回 ret
```

#### 10-26. TXBF代理函数群（7398-8585）

以下函数均为桥接函数, 模式一致: `agent_trtok`参数解析 + `kstrtol`转换 + 调用`mt_serv_set_*`:

| 函数 | 行 | 解析格式 | 服务层调用 | 边界 |
|---|---|---|---|---|
| `mt_agent_set_txbf_lna_gain` | 7398 | 单个数字 | `mt_serv_set_txbf_lna_gain` | → HAL |
| `mt_agent_set_txbf_da` | 7415 | `[wcid-]MAC:格式` | 无(直接写addr1) | → CONFIG_GET_PADDR(addr1) |
| `mt_agent_set_txbf_sa` | 7478 | MAC:格式 | `mt_serv_set_txbf_sa` | → HAL |
| `mt_agent_set_txbf_bssid` | 7529 | MAC:格式 | 无(直接写addr2) | → CONFIG_GET_PADDR(addr2) |
| `mt_agent_set_bss_info` | 7577 | MAC:格式 | `mt_serv_set_bss_info` | → HAL |
| `mt_agent_set_txbf_tx_apply` | 7612 | 5个hex(:分隔) | `mt_serv_set_txbf_tx_apply` | → HAL |
| `mt_agent_set_ibf_phase_comp` | 7652 | 5~6个hex(:分隔) | `mt_serv_set_ibf_phase_comp` | → HAL |
| `mt_agent_set_txbf_profile_tag_read` | 7707 | 2个hex(:分隔) | `mt_serv_set_txbf_profile_tag_read` | → HAL |
| `mt_agent_set_txbf_profile_tag_write` | 7747 | 单个数字 | `mt_serv_set_txbf_profile_tag_write` | → HAL |
| `mt_agent_set_txbf_profile_tag_invalid` | 7762 | 单个数字 | `mt_serv_set_txbf_profile_tag_invalid` | → HAL |
| `mt_agent_set_txbf_profile_tag_idx` | 7777 | 单个数字 | `mt_serv_set_txbf_profile_tag_idx` | → HAL |
| `mt_agent_set_txbf_pfmu_tag_bf_type` | 7792 | 单个数字 | `mt_serv_set_txbf_pfmu_tag_bf_type` | → HAL |
| `mt_agent_set_txbf_pfmu_tag_dbw` | 7807 | 单个数字 | `mt_serv_set_txbf_pfmu_tag_dbw` | → HAL |
| `mt_agent_set_txbf_pfmu_tag_sumu` | 7822 | 单个数字 | `mt_serv_set_txbf_pfmu_tag_sumu` | → HAL |
| `mt_agent_set_txbf_pfmu_tag_mem` | 7837 | 8个hex(:分隔) | `mt_serv_set_txbf_pfmu_tag_mem` | → HAL |
| `mt_agent_set_txbf_pfmu_tag_matrix` | 7886 | 6个hex(:分隔) | `mt_serv_set_txbf_pfmu_tag_matrix` | → HAL |
| `mt_agent_set_txbf_pfmu_tag_snr` | 7937 | 8个hex(:分隔) | `mt_serv_set_txbf_pfmu_tag_snr` | → HAL |
| `mt_agent_set_txbf_pfmu_tag_smart_ant` | 7976 | 单个数字 | `mt_serv_set_txbf_pfmu_tag_smart_ant` | → HAL |
| `mt_agent_set_txbf_pfmu_tag_se_idx` | 7991 | 单个数字 | `mt_serv_set_txbf_pfmu_tag_se_idx` | → HAL |
| `mt_agent_set_txbf_pfmu_tag_rmsd_thrd` | 8006 | 单个数字 | `mt_serv_set_txbf_pfmu_tag_rmsd_thrd` | → HAL |
| `mt_agent_set_txbf_pfmu_tag_mcs_thrd` | 8021 | 6个hex(:分隔) | `mt_serv_set_txbf_pfmu_tag_mcs_thrd` | → HAL |
| `mt_agent_set_txbf_pfmu_tag_time_out` | 8067 | 单个数字 | `mt_serv_set_txbf_pfmu_tag_time_out` | → HAL |
| `mt_agent_set_txbf_pfmu_tag_desired_bw` | 8082 | 单个数字 | `mt_serv_set_txbf_pfmu_tag_desired_bw` | → HAL |
| `mt_agent_set_txbf_pfmu_tag_desired_nr` | 8097 | 单个数字 | `mt_serv_set_txbf_pfmu_tag_desired_nr` | → HAL |
| `mt_agent_set_txbf_pfmu_tag_desired_nc` | 8112 | 单个数字 | `mt_serv_set_txbf_pfmu_tag_desired_nc` | → HAL |
| `mt_agent_set_txbf_pfmu_data_write` | 8127 | 18个hex(:分隔) | `mt_serv_set_txbf_pfmu_data_write` | → HAL |
| `mt_agent_set_sta_rec_bf_update` | 8169 | 直通 | `mt_serv_set_sta_rec_bf_update` | → HAL |
| `mt_agent_set_sta_rec_bf_read` | 8176 | 直通 | `mt_serv_set_sta_rec_bf_read` | → HAL |
| `mt_agent_set_manual_assoc` | 8183 | 直通 | `mt_serv_set_manual_assoc` | → HAL |
| `mt_agent_set_tx_pkt_with_ibf` | 8190 | 4个hex(:分隔) | `mt_serv_set_tx_pkt_with_ibf` | → HAL |
| `mt_agent_set_ibf_profile_update` | 8242 | 3个hex(:分隔) | `mt_serv_set_ibf_profile_update` | → HAL |
| `mt_agent_set_ebf_profile_update` | 8285 | 3个hex(:分隔) | `mt_serv_set_ebf_profile_update` | → HAL |
| `mt_agent_set_ibf_inst_cal` | 8328 | 6个hex(:分隔) | `mt_serv_set_ibf_inst_cal` | → HAL |
| `mt_agent_set_txbf_chan_profile_update` | 8384 | 11个hex(:分隔) | `mt_serv_set_txbf_chan_profile_update` | → HAL |
| `mt_agent_set_txbf_dut_init_proc` | 8428 | 单个数字 | `SetATESa(ad, cmdStr)`等Linux iwpriv接口 | → os/linux/ap_ioctl.c |

**txbf_dut_init_proc特殊追溯（8428-8584）：**
```
入口: mt_agent_set_txbf_dut_init_proc(serv_test, arg)
  ├─ GET_PAD_FROM_NET_DEV(ad, winfos->net_dev)  // 从net_device获取RTMP_ADAPTER
  │  if ad==NULL → return SERV_STATUS_HAL_OP_INVALID_PAD
  ├─ kstrtol(arg, 10, &in_value) → INVALID_PARAM
  ├─ fg_dbdc = in_value & 1  // bit0: DBDC模式
  ├─ snprintf(cmdStr, ... "00:%.2x:...") // 构造ATESA MAC地址
  ├─ SetATESa(ad, cmdStr)  // iwpriv SET ATESA
  │  定义: os/linux/ap_ioctl.c (iwpriv handler)
  │  边界: → Linux Wireless Extension → AP/STA IOCTL
  ├─ SetATEBssid(ad, cmdStr)  // iwpriv SET ATEBSSID
  ├─ SetATEDa(ad, cmdStr)  // iwpriv SET ATEDA
  ├─ CONFIG_SET_PARAM(serv_test, tx_mode, 2)
  ├─ mt_serv_set_rate(serv_test)
  ├─ mt_agent_set_bw(serv_test, "0")
  ├─ CONFIG_SET_PARAM(serv_test, sgi, 0)
  ├─ CONFIG_SET_PARAM(serv_test, ipg_param.ipg, 100)
  ├─ CONFIG_SET_PARAM(serv_test, ibf, TRUE) / ebf, TRUE)
  ├─ CONFIG_GET_PARAM(serv_test, tx_ant) → switch(tx_path)
  │   SERV_TX_PATH_2: txant/rxant=3, mcs=15
  │   SERV_TX_PATH_3: txant/rxant=7, mcs=23
  │   SERV_TX_PATH_4: txant/rxant=15, mcs=31
  │   SERV_TX_PATH_5: txant=15, rxant=15, nss=4, mcs=7
  ├─ 8561 op->op_set_tr_mac(winfos, SERV_TEST_MAC_TX, TRUE, ctrl_band_idx)
  │   函数指针, 注册于mt_serv_init_op(service_test.c:33)
  │   实际指向: glue/hal/logan/operation_logan.c → mt_op_set_tr_mac
  │   异常: op_set_tr_mac==NULL → SERV_STATUS_SERV_TEST_NOT_SUPPORTED
  └─ 8576 if (!((in_value>>4)&1)) mt_serv_set_ibf_inst_cal_init(serv_test)
```

---

### 调用链13：CMD_SET6命令表（8588-8608）

```c
static struct hqa_cmd_entry CMD_SET6[] = {
    {0x1,  hqa_set_channel_ext,                   "DBDCSetChannel"},
    {0x2,  hqa_set_txcontent_ext,                  "DBDCSetTXContent"},
    {0x3,  hqa_start_tx_ext,                       "DBDCStartTX"},
    {0x4,  hqa_start_rx_ext,                       "DBDCStartRX"},
    {0x5,  hqa_stop_tx_ext,                        "DBDCStopTX"},
    {0x6,  hqa_stop_rx_ext,                        "DBDCStopRX"},
    {0x7,  legacy_function,                        "TODO"},
    // #ifdef TXBF_SUPPORT
    {0x8,  hqa_set_ibf_value_ext,                  "SetIbfValue"},
    {0x9,  hqa_get_ibf_status_ext,                 "GetIbfStatus"},
    {0xa,  hqa_update_ibf_chan_prof_update_ext,    "UpdateIbfChanProfUpdate"},
    {0xb,  legacy_function,                        "TODO"},
    {0xc,  hqa_update_ibf_chan_prof_update_all_ext, "UpdateIbfChanProfUpdateAll"},
    // #endif
    {0x26, hqa_set_tx_time,                        "SetTxTime"},
    {0x27, hqa_off_ch_scan,                        "OffChScan"},
    {0x2a, hqa_testmode_at_cmd_get,                "AtCmdGet"},
    {0x2b, hqa_testmode_at_cmd_set,                "AtCmdSet"},
};
```

表偏移: `0x1600`（在CMD_TABLES中）
命令ID计算: `table.cmd_offset | entry.index`
例如CMD_SET6[0x8] → cmd_id = 0x1600 | 0x08 = 0x1608

**条件编译标注:** TXBF_SUPPORT使能时0x8-0xc包含5个命令, 否则仅3个(0x7,0xb为legacy_function)

---

### 调用链14：CMD_TABLES全局命令表（8610-8653）

```c
static struct hqa_cmd_table CMD_TABLES[] = {
    {CMD_SET0, SERV_ARRAY_SIZE(CMD_SET0), 0x1000},
    {CMD_SET1, SERV_ARRAY_SIZE(CMD_SET1), 0x1100},
    {CMD_SET2, SERV_ARRAY_SIZE(CMD_SET2), 0x1200},
    {CMD_SET3, SERV_ARRAY_SIZE(CMD_SET3), 0x1300},
    {CMD_SET4, SERV_ARRAY_SIZE(CMD_SET4), 0x1400},
    {CMD_SET5, SERV_ARRAY_SIZE(CMD_SET5), 0x1500},
    {CMD_SET6, SERV_ARRAY_SIZE(CMD_SET6), 0x1600},
};
```

`CMD_SET0`~`CMD_SET5`定义在段1/段2（不在本段范围内）。

---

### 调用链15：mt_agent_hqa_cmd_string_parser（8655-8710）

```
入口: mt_agent_hqa_cmd_string_parser(hqa_frame_ctrl)
  ├─ 双重for循环遍历CMD_TABLES[i].cmd_set[j]
  │   strncasecmp匹配命令字符串
  ├─ 匹配成功:
  │   ├─ pattern_found=1
  │   ├─ pars_idx += strlen(cmd_str)
  │   ├─ strstr寻找"=" → this_para指向参数起始
  │   ├─ tmp_cmd_id = cmd_offset | index
  │   └─ break
  ├─ 计算参数数量（逗号计数 → 转换为u_int32参数数）
  ├─ 构建hqa_frame_eth: magic_no=TEST_CMD_MAGIC_NO, type=1, id=tmp_cmd_id
  └─ 返回 SUCCESS / AGENT_NOT_SUPPORTED
```

### 调用链16：mt_agent_hqa_cmd_handler（8712-8803）- HQA命令总入口

```
入口: mt_agent_hqa_cmd_handler(serv, hqa_frame_ctrl)
  ├─ 8719 serv==NULL → -SERV_STATUS_AGENT_INVALID_NULL_POINTER
  ├─ 8729 if type==1 → 调用mt_agent_hqa_cmd_string_parser
  │   解析失败 → 直接返回错误 (但注释说can return for debug)
  ├─ 8740-8747 区分type: 
  │   type==0 → hqa_frame字段网络字节序转换
  │   type==1 → 直接取值（已由parser处理）
  ├─ 8749 serv_test = (struct service_test *)serv->serv_handle
  ├─ 8751 magic_no != TEST_CMD_MAGIC_NO → INVALID_PARAM
  ├─ 8757-8793 遍历CMD_TABLES匹配cmd_id的高字节:
  │   ├─ 匹配到CMD_TABLE后:
  │   │   ├─ type==0 && offset==0x1600 → 额外读取ext_cmd_id扩展命令
  │   │   ├─ cmd_id &= 0xff 取低8位
  │   │   ├─ 遍历cmd_set匹配index
  │   │   └─ 调用 handler(serv_test, hqa_frame_ctrl) ← 函数指针
  │   └─ 不匹配 → table_idx++
  ├─ 8796 响应类型设置: cmd_id==TEST_CMD_REQ(0x0005)→RSP, 否则→CMDRSP
  └─ 返回 ret
```

**关键变量:**
- `cmd_id` (line 8742): 16位命令ID, 高字节=table offset, 低字节=entry index
- `table_idx` (line 8719): CMD_TABLES遍历索引
- `ext_cmd_id` (line 8766): CMD_SET6(type==0)的扩展命令ID
- `cmd_set` (line 8762): 当前table的cmd_set指针
- `magic_no` (line 8721): 魔数校验

### 调用链17：CLI动作命令（8809-8884）

```c
static struct agent_cli_act_handler cli_act_cmds[] = {
    {"ATESTART",   hqa_serv_start},
    {"APSTOP",     hqa_serv_start},      // APSTOP映射到hqa_serv_start! 设计如此?
    {"ATESTOP",    hqa_serv_stop},
    {"APSTART",    hqa_serv_stop},       // APSTART映射到hqa_serv_stop! 设计如此?
    {"TXCOMMIT",   mt_serv_submit_tx},
    {"TXREVERT",   mt_serv_revert_tx},
    // ... 共34个条目
    {"", NULL}  // 结束标记
};
```

**函数指针注册表:** `cli_act_cmds`的handler字段是函数指针 `s_int32 (*)(struct service_test *)`

```
入口: mt_agent_cli_act(name, serv)
  ├─ serv==NULL → -SERV_STATUS_AGENT_INVALID_NULL_POINTER
  ├─ 8859 serv_test = (struct service_test *)serv->serv_handle
  ├─ 8861 if (op_mode & OP_MODE_STOP && name!="ATESTART") → AGENT_FAIL
  ├─ 8869-8876 遍历entry匹配name → 调用entry->handler(serv_test)
  ├─ 8878 未匹配 → DBG "No support %s"
  └─ 返回 ret
```

### 调用链18：CLI显示命令（8886-8982）

```c
static struct agent_cli_show_handler cli_show_cmds[] = {
    {"ATETXDONE", mt_agent_show_TxDone},
    {"ATERUINFO", mt_agent_show_ru_info},
    {"", NULL}
};
```

```
mt_agent_show_TxDone(serv_test):
  ├─ mt_serv_get_tx_info(serv_test)
  ├─ mt_serv_get_chip_info(serv_test, &testmode_chip_info)
  └─ 遍历band → mt_serv_get_serv_test_by_band → CONFIG_GET_PARAM(tx_stat.tx_done_cnt)
```

```
mt_agent_show_ru_info(serv_test):
  └─ 遍历MAX_MULTI_TX_STA → CONFIG_GET_PADDR(ru_info_list) → DBG打印RU信息
```

### 调用链19：CLI set_w/set_dw/set_ext命令（8984-9770）

三种CLI设置模式:

1. **set_w** (16位值): `cli_set_w_cmds[]`当前为空({""， NULL}) 
2. **set_dw** (32位值): `cli_set_dw_cmds[]`含ATETXMCS/ATETXNSS等7个配置
3. **set_ext** (扩展): `cli_set_ext_cmds[]`含ATECTRLBANDIDX/ATETXPOW0等11个配置

**set_dw流程（mt_agent_cli_set_dw 9057-9109）:**
```
├─ serv==NULL → 返回
├─ op_mode & OP_MODE_STOP → AGENT_FAIL
├─ sys_ad_alloc_mem(hqa_frame_eth) → 失败返回
├─ kstrtol(param)转换 → SERV_OS_HTONL → memcpy到data
├─ 遍历entry匹配 → handler(serv_test, hqa_cmd)
└─ sys_ad_free_mem(hqa_frame_eth)
```

**set_ext流程（mt_agent_cli_set_ext 9741-9770）:**
```
与set_dw类似但不分配hqa_frame, 直接将arg传给handler
各handler定义见本文件9111-9723:
  mt_agent_set_ctrl_band → 仅DBG不实现
  mt_agent_set_pwr → 分配hqa_frame → hqa_set_tx_power_ext
  mt_agent_set_channel → 分配hqa_frame → hqa_set_channel_ext  
  mt_agent_set_bw → 分配hqa_frame → hqa_set_system_bw + hqa_set_per_pkt_bw
  mt_agent_set_ru_cli → 解析RU → op_set_ru_info函数指针
  mt_agent_set_txant → 分配hqa_frame → hqa_set_tx_path
  mt_agent_set_rxant → 分配hqa_frame → hqa_set_rx_path
  mt_agent_set_payload → net_ad_set(winfo, RF_AT_FUNCID_SET_PAYLOAD, ...)
  mt_set_pream_punc → 直接写serv_test->test_config.preampunc
  mt_agent_set_ch_pwr_offset → hqa_set_ch_power_offset
  mt_agent_set_cvt_pwr_offset → hqa_set_cvt_power_offset
```

### 调用链20：init/exit服务（9775-9819）

```
mt_agent_init_service(serv):
  ├─ serv==NULL → -SERV_STATUS_AGENT_INVALID_NULL_POINTER
  ├─ switch(serv->serv_id):
  │   SERV_HANDLE_TEST → mt_serv_init_test(serv_test)
  │   default → AGENT_FAIL
  └─ 返回 ret

mt_agent_exit_service(serv):
  ├─ serv==NULL → -SERV_STATUS_AGENT_INVALID_NULL_POINTER
  ├─ switch(serv->serv_id):
  │   SERV_HANDLE_TEST → mt_serv_exit_test(serv_test)
  │   default → AGENT_FAIL
  └─ 返回 ret
```

**mt_serv_init_test/mt_serv_exit_test**定义在 `service/service_test.c` - 这是到服务层的边界。

---

## 三、关键数据结构定义

### 3.1 service_test（service_test.h:153-194）
```c
struct service_test {
    struct test_wlan_info *test_winfo;     // WLAN信息
    struct test_bk_cr test_bkcr[TEST_MAX_BKCR_NUM]; // 备份CR
    struct test_rx_stat test_rx_statistic[TEST_MAX_BAND_NUM]; // RX统计
    struct test_band_state test_bstat;     // band状态
    u_char ctrl_band_idx;                  // 当前控制band
    struct test_backup_params test_backup; // 备份参数
    struct test_configuration test_config; // 测试配置（CONFIG_GET/SET_PARAM操作此字段）
    struct test_operation *test_op;        // HAL操作函数指针表
    struct test_register test_reg;         // 寄存器读写
    struct test_eeprom test_eprm;          // EEPROM
    struct test_tmr_info test_tmr;         // TMR配置
    boolean engine_offload;                // 引擎卸载标记
    u_int32 en_log;
    struct test_log_dump_cb test_log_dump[TEST_LOG_TYPE_NUM];
};
```

### 3.2 test_operation函数指针表（net_adaption.h:1388-1537+）
包含`op_set_tr_mac`, `op_set_tx_path`, `op_set_rx_path`, `op_start_tx`, `op_stop_tx`, `op_start_rx`, `op_stop_rx`, `op_set_channel`, `op_set_rate`, `op_set_ru_info`等约62个函数指针。

### 3.3 hqa_frame_ctrl（agent.h:182-187）
```c
struct hqa_frame_ctrl {
    u_int16 type;                           // 0=二进制帧, 1=字符串
    struct hqa_frame *hqa_frame_eth;        // 二进制帧结构
    int8_t *hqa_frame_string;               // 字符串命令
    u_int32 pars_idx;                       // 当前解析位置
};
```

### 3.4 hqa_frame（agent.h:164-171）
```c
struct hqa_frame {
    u_int32 magic_no;
    u_int16 type, id, length, sequence;
    u_int8 data[SERV_IOCTLBUFF];
};
```

### 3.5 hqa_cmd_entry / hqa_cmd_table（agent.h:339-350）
```c
struct hqa_cmd_entry {
    u_int8 index;
    s_int32 (*handler)(struct service_test*, struct hqa_frame_ctrl*);
    u_int8 *cmd_str;
};
struct hqa_cmd_table {
    struct hqa_cmd_entry *cmd_set;
    u_int32 cmd_set_size;
    u_int32 cmd_offset;
};
```

---

## 四、宏定义展开

### CONFIG_SET_PARAM / CONFIG_GET_PARAM / CONFIG_GET_PADDR
```c
// service_test.h:40-45
#define CONFIG_GET_PARAM(_struct, _member)    (_struct->test_config._member)
#define CONFIG_GET_PADDR(_struct, _member)    (&_struct->test_config._member)
#define CONFIG_SET_PARAM(_struct, _member, _val) (_struct->test_config._member = _val)
```

### SERV_GET_PARAM / SERV_GET_PADDR / SERV_SET_PARAM
```c
// service_test.h:24-29
#define SERV_GET_PARAM(_struct, _member)      (_struct->_member)
#define SERV_GET_PADDR(_struct, _member)      (&_struct->_member)
#define SERV_SET_PARAM(_struct, _member, _val) (_struct->_member = _val)
```

### GET_PAD_FROM_NET_DEV
```c
// os/linux/rt_linux.h:1128
// os/linux/rt_none.h:1217
#define GET_PAD_FROM_NET_DEV(_pAd, _net_dev)  \
    (_pAd = (RTMP_ADAPTER *)((_net_dev) ? ((struct _net_device_info *)netdev_priv(_net_dev))->pad : NULL))
```

### SERV_OS_HTONL / SERV_OS_HTONS / SERV_OS_NTOHL / SERV_OS_NTOHS
Linux内核字节序转换宏封装: cpu_to_be32 / cpu_to_be16 / be32_to_cpu / be16_to_cpu

### SERV_STATUS_* 错误码（sys_adaption.h:103-201）
| 宏 | 值 | 说明 |
|---|---|---|
| SERV_STATUS_SUCCESS | 0x0000 | 成功 |
| SERV_STATUS_AGENT_FAIL | 0x0100 | 代理通用失败 |
| SERV_STATUS_AGENT_INVALID_NULL_POINTER | 0x0101 | 空指针 |
| SERV_STATUS_AGENT_INVALID_BANDIDX | 0x0102 | 无效band索引 |
| SERV_STATUS_AGENT_INVALID_LEN | 0x0103 | 无效长度 |
| SERV_STATUS_AGENT_INVALID_PARAM | 0x0104 | 无效参数 |
| SERV_STATUS_AGENT_NOT_SUPPORTED | 0x0105 | 不支持 |
| SERV_STATUS_SERV_TEST_* | 0x02xx | 服务测试层 |
| SERV_STATUS_HAL_* | 0x04xx/0x05xx | HAL层 |
| SERV_STATUS_OSAL_* | 0x06xx/0x07xx | OS抽象层 |

---

## 五、条件编译汇总

### 5.1 TXBF_SUPPORT

| 位置 | 行号 | 包含内容 |
|---|---|---|
| agent.c | 6809 | `#ifdef TXBF_SUPPORT` 开始TXBF函数群 |
| agent.c | 8585 | `#endif /* TXBF_SUPPORT */` 结束 |
| agent.c | 8597-8603 | CMD_SET6中TXBF命令(0x8-0xc) |
| agent.h | 425-446 | TXBF函数声明 |

**定义来源:** `src/mt_wifi/mk/config/config.mk:140`
```makefile
ifeq ($(CONFIG_TXBF_SUPPORT),y)
WFLAGS += -DTXBF_SUPPORT -DVHT_TXBF_SUPPORT -DHE_TXBF_SUPPORT -DEHT_TXBF_SUPPORT
endif
```
**当前配置:** `.config:5818 CONFIG_MTK_WIFI7_TXBF_SUPPORT=y` → **当前已编译**

---

## 六、函数指针注册与调用

### 6.1 test_operation ops注册

`service_test.c:33` `mt_serv_init_op(struct test_operation *ops)` 进行注册，实际填充在 `glue/hal/logan/operation_logan.c`。

在本段中使用的ops成员:

| 函数指针 | 调用位置 | 注册实现 |
|---|---|---|
| `op->op_set_tr_mac` | agent.c:8562 | `mt_op_set_tr_mac` (operation_logan.c) |
| `op->op_set_ru_info` | agent.c:9431 | `mt_op_set_ru_info` (operation_logan.c) |

### 6.2 hqa_cmd_entry.handler 函数指针

CMD_TABLES中handler字段通过以下方式被调用:
```
mt_agent_hqa_cmd_handler (agent.c:8784)
  → cmd_set[cmd_loop].handler(serv_test, hqa_frame_ctrl)
```

### 6.3 CLI命令表函数指针

三种CLI命令表的handler字段通过以下方式被调用:
```
mt_agent_cli_act:     entry->handler(serv_test)          // agent.c:8871
mt_agent_cli_show:    entry->handler(serv_test)          // agent.c:8969
mt_agent_cli_set_w:   entry->handler(serv_test, hqa_cmd) // agent.c:9029
mt_agent_cli_set_dw:  entry->handler(serv_test, hqa_cmd) // agent.c:9098
mt_agent_cli_set_ext: entry->handler(serv_test, arg)     // agent.c:9762
```

---

## 七、返回值未检查位置

| 位置 | 行号 | 未检查的调用 | 风险 |
|---|---|---|---|
| hqa_testmode_at_cmd_set | 6667 | `net_ad_set(winfos, funcId, data)` | 无视set失败 |
| hqa_set_ch_power_offset | 6725-6729 | `CONFIG_SET_PARAM`（宏） | 低风险 |
| hqa_set_ibf_value_ext | 6939-6971 | `snprintf`返回值, `os_snprintf_error`仅DBG | buffer可能截断 |
| txbf_dut_init_proc | 8458-8485 | `SetATESa/SetATEBssid/SetATEDa` | 不检查iwpriv结果 |
| mt_agent_cli_set_ext | 9760-9766 | 遍历所有handler，不break | 可能执行多个handler |
| mt_agent_cli_set_w | 9027-9034 | 同上 | 同上 |
| mt_agent_cli_set_dw | 9096-9103 | 同上 | 同上 |

---

## 八、静默错误位置

| 位置 | 行号 | 现象 |
|---|---|---|
| hqa_testmode_at_cmd_set | 6667 | `net_ad_set`返回忽略, ret恒为SUCCESS |
| hqa_set_ibf_value_ext:snprintf | 6940, 6951, 6964... | `os_snprintf_error`仅打印, 不处理 |
| hqa_set_ibf_value_ext: HQA_TXBF_GD_INIT | 7143 | 空case, 静默忽略 |
| hqa_set_ibf_value_ext: default | 7162-7163 | switch default空break |
| mt_agent_set_ctrl_band | 9172-9181 | 仅DBG "not supported", ret=SUCCESS |
| CMD_TABLES循环未匹配 | 8791 | 直接table_idx++, ret保持默认NOT_SUPPORTED |
| cli_act/handler循环 | 8869-8876 | entry++到末端不重置, CLI不匹配时仅DBG |
| cli_set_w/handler循环 | 9027-9034 | 同上 |

---

## 九、涉及的其他模块

| 模块路径 | 关系 |
|---|---|
| `service/service_test.c` | mt_serv_* 函数实现体, 段3中约25个桥接函数依赖于此 |
| `service/include/service_test.h` | service_test结构体、宏、SERV_TEST_TXPWR_*枚举 |
| `glue/osal/logan/sys_adaption_logan.c` | sys_ad_alloc_mem/free_mem/zero_mem/move_mem实现 |
| `glue/osal/logan/net_adaption_logan.c` | net_ad_get/set实现 → MtCmdGetTestEngine/MtCmdSetTestEngine |
| `glue/osal/include/net_adaption.h` | test_operation结构体定义(TXBF必需字段) |
| `glue/osal/include/sys_adaption.h` | 类型定义(s_int32等)、SERV_STATUS_*错误码 |
| `glue/hal/logan/operation_logan.c` | op_set_tr_mac/op_set_ru_info等HAL函数指针实现 |
| `glue/hal/include/operation.h` | RF_AT_FUNCID_*枚举、mt_op_*声明 |
| `include/agent.h` | CLI命令表结构体、hqa_frame结构体(在ate/wlan_service/include/) |
| `os/linux/ap_ioctl.c` | SetATESa/SetATEBssid/SetATEDa iwpriv处理器 |
| `include/os/rt_linux.h` / `include/os/rt_none.h` | GET_PAD_FROM_NET_DEV宏 |
| `mk/config/config.mk` | TXBF_SUPPORT编译控制 |
| `mt_wifi核心驱动 + 固件` | MtCmdGetTestEngine/MtCmdSetTestEngine→fw cmd → **有源码** |

---

## 十、汇总

### 1. 调用链总条数
**20条主调用链**（段3区域入口函数级别），细分约**50+条子调用链**。

### 2. 涉及文件清单
本文件(agent.c 9819行) + 以下12个文件:
- `ate/wlan_service/include/agent.h`
- `ate/wlan_service/service/include/service_test.h`
- `ate/wlan_service/service/service_test.c`
- `ate/wlan_service/glue/osal/include/sys_adaption.h`
- `ate/wlan_service/glue/osal/include/net_adaption.h`
- `ate/wlan_service/glue/osal/logan/sys_adaption_logan.c`
- `ate/wlan_service/glue/osal/logan/net_adaption_logan.c`
- `ate/wlan_service/glue/hal/include/operation.h`
- `ate/wlan_service/glue/hal/logan/operation_logan.c`
- `os/linux/ap_ioctl.c`（SetATESa/SetATEBssid/SetATEDa）
- `include/os/rt_linux.h`（GET_PAD_FROM_NET_DEV）
- `include/os/rt_none.h`（GET_PAD_FROM_NET_DEV备选）

### 3. 有条件声明无定义的函数
无。所有在agent.h中声明的函数均在agent.c中有定义。

### 4. 条件编译宏位置汇总
| 宏 | 位置 | 当前状态 |
|---|---|---|
| `TXBF_SUPPORT` | agent.c:6809, 8585, 8597-8603; agent.h:425-446 | **已编译** (CONFIG_MTK_WIFI7_TXBF_SUPPORT=y) |

### 5. 函数指针注册和调用位置
| 函数指针 | 注册位置 | 调用位置 |
|---|---|---|
| `hqa_cmd_entry.handler` | agent.c:8588-8608 (CMD_SET6) | agent.c:8784 (mt_agent_hqa_cmd_handler) |
| `agent_cli_act_handler.handler` | agent.c:8811-8845 | agent.c:8871 (mt_agent_cli_act) |
| `agent_cli_show_handler.handler` | agent.c:8942-8946 | agent.c:8969 (mt_agent_cli_show) |
| `agent_cli_set_w_handler.handler` | agent.c:8984-8986 | agent.c:9029 (mt_agent_cli_set_w) |
| `agent_cli_set_dw_handler.handler` | agent.c:9044-9055 | agent.c:9098 (mt_agent_cli_set_dw) |
| `agent_cli_set_ext_handler.handler` | agent.c:9726-9739 | agent.c:9762 (mt_agent_cli_set_ext) |
| `op->op_set_tr_mac` | service_test.c:33 → operation_logan.c | agent.c:8562 |
| `op->op_set_ru_info` | service_test.c → operation_logan.c | agent.c:9431 |

### 6. 返回值未检查位置
见第七节。

### 7. 静默错误位置
见第八节。

### 8. 涉及的其他模块
见第九节。

---

## 边界总结

**有源码线:** 所有`mt_serv_set_*`和`mt_serv_*`函数调用 → `service/service_test.c` → 通过`test_operation`函数指针 → `glue/hal/logan/operation_logan.c` → 直接寄存器/固件CMD操作。真正的硬件操作由HAL层经固件接口下发。

`net_ad_get / net_ad_set` → 调用`MtCmdGetTestEngine/MtCmdSetTestEngine` → **涉及固件CMD交互，此为有源码**。

`SetATESa / SetATEBssid / SetATEDa` → `os/linux/ap_ioctl.c` → Linux Wireless Extension IOCTL → 最终到驱动核心，**也为有源码**。

**段3本身仅做命令解析、参数校验和桥接，不执行任何硬件操作。**
