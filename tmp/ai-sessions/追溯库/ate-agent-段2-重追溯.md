# ATE Agent 段2 全链追溯报告

## 基本信息
- **文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ate/wlan_service/agent/agent.c`
- **追溯范围**: 第3262-6608行（段2）
- **涵盖内容**: CMD_SET5扩展操作、MPS系列、ICAP、RU设置、dump函数
- **基础设施**: MediaTek SDK 基于 Ralink NDIS 架构（2002年起）

---

## 1 函数清单与入口总览

段2共包含 **43个 static s_int32 函数** + 1个命令表(`CMD_SET5[]`) + 1个内联helper(`hqa_translate_ru_allocation`)。

### 按功能域分组

| 功能域 | 函数名 | 行号 |
|--------|--------|------|
| **能力查询** | `hqa_get_chip_capability` | 3263-3312 |
| | `hqa_get_rf_type_capability` | 3314-3362 |
| | `hqa_get_chipid` | 3680-3702 |
| | `hqa_get_sub_chipid` | 3704-3720 |
| | `hqa_check_efuse_mode_type` | 4264-4285 |
| | `hqa_check_efuse_nativemode_type` | 4287-4308 |
| **RXV Dump** | `hqa_get_rxv_dump` | 3364-3547 |
| **校准** | `hqa_calibration_test_mode` | 3549-3595 |
| | `hqa_do_cal_item` | 3597-3634 |
| | `hqa_tmr_setting` | 3636-3678 |
| | `hqa_w_cali` | 5699-5715 |
| **MPS系列** | `hqa_mps_set_seq_data` | 3722-3840 |
| | `hqa_mps_set_payload_length` | 3842-3962 |
| | `hqa_mps_set_packet_count` | 3964-4077 |
| | `hqa_mps_set_power_gain` | 4079-4193 |
| | `hqa_mps_start` | 4195-4226 |
| | `hqa_mps_stop` | 4228-4262 |
| | `hqa_mps_set_nss` | 4469-4582 |
| | `hqa_mps_set_per_packet_bw` | 4584-4732 |
| **频段模式** | `hqa_set_band_mode` | 4310-4339 |
| | `hqa_get_band_mode` | 4341-4377 |
| **RDD** | `hqa_rdd_start` | 4379-4403 |
| | `hqa_rdd_stop` | 4405-4429 |
| **日志** | `hqa_log_on_off` | 4431-4467 |
| **ICAP** | `hqa_icap_ctrl` | 4734-4959 |
| **Dump** | `hqa_get_dump_recal` | 4961-5040 |
| | `hqa_get_dump_rxv_legacy` | 5042-5123 |
| | `hqa_get_dump_rdd` | 5125-5217 |
| **HETB** | `hqa_get_hetb_info` | 5219-5296 |
| **RU设置** | `hqa_set_ru_info` | 5314-5486 |
| | `hqa_set_ru_info_v2` | 5488-5696 |
| **功率** | `hqa_set_txpwr_drop` | 5717-5742 |
| | `hqa_set_txpwr_percentage` | 5744-5769 |
| **扩展通道** | `hqa_set_channel_ext` | 5837-5925 |
| **扩展TX内容** | `hqa_set_txcontent_ext` | 5927-6095 |
| **扩展TX/RX** | `hqa_start_tx_ext` | 6097-6246 |
| | `hqa_start_rx_ext` | 6248-6326 |
| | `hqa_stop_tx_ext` | 6328-6400 |
| | `hqa_stop_rx_ext` | 6402-6446 |
| **TX时间** | `hqa_set_tx_time` | 6449-6501 |
| **离道扫描** | `hqa_off_ch_scan` | 6503-6608 |
| **命令表** | `CMD_SET5[]` | 5772-5835 |
| **Helper** | `hqa_translate_ru_allocation` | 5298-5311 |

---

## 2 完整调用链追溯（每条链追到有源码）

### 2.1 `hqa_get_chip_capability`（3263-3312）

```
入口参数: serv_test, hqa_frame_ctrl
代码摘要:
  3269: os_alloc_mem(NULL, &chip_cap, sizeof(test_capability))
        → 定义: rt_linux.c (os_alloc_mem → kmalloc(GFP_KERNEL))
  3273: os_zero_mem(chip_cap, sizeof(test_capability))
        → 定义: rt_linux.c (os_zero_mem → memset)
  3274: mt_serv_get_chip_capability(serv_test, chip_cap)
        → 定义: service_test.c:1520
        → 内部: GET_PAD_FROM_NET_DEV → net_ad_get_chip_capability()
          → net_adaption_logan.c:5091 → 最终调 tm_Get(tm_IDs...) → FIRMWARE命令(有源码)
  3279-3295: SERV_OS_HTONL() × 15次
        → 宏定义: sys_adaption.h:323 → htonl()
  3305: sys_ad_move_mem(..., chip_cap, sizeof(test_capability))
        → 定义: sys_adaption_logan.c:61 → memmove()
  3306: update_hqa_frame(hqa_frame_ctrl, 2+sizeof(test_capability), ret)
        → 定义: agent.c:440-451
        → 内部: SERV_OS_HTONS → htons() + sys_ad_move_mem
  3309: os_free_mem(chip_cap)
        → 定义: rt_linux.c → kfree()

返回值处理:
  - 成功: SERV_STATUS_SUCCESS (0x0000)
  - chip_cap==NULL: SERV_STATUS_AGENT_NOT_SUPPORTED (0x0105)
  - mt_serv_get_chip_capability失败: 转换为SERV_STATUS_AGENT_NOT_SUPPORTED

异常路径:
  - 3270: chip_cap为NULL → 直接return，不执行update_hqa_frame → 无响应帧 → ⚠ 上层调用者可能无反馈
      → 内存泄漏风险: 不成立，3270的return在alloc失败，无内存可释放
  - 3275-3276: mt_serv调用失败 → 将失败转化为NOT_SUPPORTED → 继续执行响应组装

关键变量:
  - chip_cap: 堆分配，3269行alloc，3309行free，生命周期在函数内完整
  - ret: 初始SERV_STATUS_SUCCESS，两个点可能修改(3274, 3276)

内存/锁:
  - 堆分配L3269，释放L3309 → ✓ 配对
  - 无锁操作
```

### 2.2 `hqa_get_rf_type_capability`（3314-3362）

```
入口参数: serv_test, hqa_frame_ctrl
代码摘要:
  3319: band_idx = SERV_GET_PARAM(serv_test, ctrl_band_idx)
        → 宏: service_test.h:24 → serv_test->ctrl_band_idx
  3325: get_param_and_shift_buf(TRUE, sizeof(band_idx), &band_idx, hqa_frame_ctrl)
        → 定义: agent.c:219-334
        → type==0: sys_ad_move_mem + SERV_OS_NTOHL(网络序转主机序)
        → type==1: sscanf/kstrtou32解析字符串 + 迭代指针
  3328-3332: band_idx >= TEST_BAND_NUM 校验 → 失败返SERV_STATUS_AGENT_INVALID_BANDIDX
  3334: mt_serv_get_serv_test_by_band(&serv_test, band_idx)
        → 定义: service_test.c:4324
        → 内部遍历serv_test链表匹配band_idx
  3341: mt_serv_get_rf_type_capability(serv_test, band_idx, &tx_ant, &rx_ant)
        → 定义: service_test.c:1534
        → → GET_PAD_FROM_NET_DEV → net_ad_get_rf_type_capability()
          → → net_adaption_logan.c:5113 → FIRMWARE命令(有源码)
  3350-3351: SERV_OS_HTONL(tx_ant/rx_ant) → htonl()
  3353-3356: sys_ad_move_mem() × 2 → memmove()
  3358-3359: update_hqa_frame(...)

返回值处理:
  - 成功: SERV_STATUS_SUCCESS
  - band_idx越界: SERV_STATUS_AGENT_INVALID_BANDIDX (0x0102) 不带响应帧直接return
  - mt_serv_get_band失败: 原样返回
  - mt_serv_get_rf_type_capability失败: 转化为SERV_STATUS_AGENT_NOT_SUPPORTED (0x0105)

异常路径:
  - 3328-3332: band_idx越界 → 直接return，不update_hqa_frame → 无响应帧
  - 3334-3339: mt_serv_get_serv_test_by_band失败 → 直接return，不update_hqa_frame

关键变量:
  - tx_ant, rx_ant: 栈变量，由mt_serv_get_rf_type_capability写入
```

### 2.3 `hqa_get_rxv_dump`（3364-3547）[复杂函数]

```
入口参数: serv_test, hqa_frame_ctrl
代码摘要:
  3386-3389: get_param_and_shift_buf × 2 (version, action)
  3391-3404: switch(action) 四种分支
    case TEST_RXV_DUMP_START:   读type_mask → goto start
    case TEST_RXV_DUMP_STOP:    空
    case TEST_RXV_DUMP_REPORT:  空
    case TEST_RXV_DUMP_CLEAR_BUFFER: default: goto error4

  3406-3409: START/STOP分支
    3407: mt_serv_rxv_dump_action(serv_test, action, type_mask)
          → 定义: service_test.c:1923
          → → GET_PAD_FROM_NET_DEV → tm_Set(RF_AT_FUNCID_*)
          → → FIRMWARE命令(有源码)
    3408-3409: 失败goto error5

  3410-3503: REPORT分支 (复杂)
    3412-3415: version填充到响应帧
    3418: mt_serv_get_rxv_dump_ring_attr(serv_test, &ring_attr)
          → service_test.c:1943
          → → net_ad_get_rxv_dump_ring_attr() → FIRMWARE(有源码)
    3423-3430: 遍历rxv_type计算mem_buf_len
      3426: mt_serv_get_rxv_content_len(serv_test, rxv_type, 1, &len)
            → service_test.c:1981 → FIRMWARE(有源码)
    3433: sys_ad_alloc_mem(&ptr2, mem_buf_len)
          → kmalloc(GFP_ATOMIC)
    3437: sys_ad_zero_mem(ptr2, mem_buf_len) → memset
    3448-3482: 遍历ring attr有效条目
      3455: mt_serv_get_rxv_dump_content(serv_test, entry_idx, ptr2, &len)
            → service_test.c:1961 → FIRMWARE(有源码)
      3461-3462: rxv_content_len > rxv_content_len_max → goto error3
      3464-3471: 字节序转换+SERV_OS_HTONL+sys_ad_move_mem填充
    3487: sys_ad_free_mem(ptr2) → kfree
    3492-3498: 更新rxv_cnt和rxv_content_len到响应帧
    3501-3502: mt_serv_rxv_dump_action(serv_test, TEST_RXV_DUMP_CLEAR_BUFFER, 0)

  3505: update_hqa_frame(...)

异常标签(6个):
  error1(3508): 内存分配失败 → update_hqa_frame + return
  error2(3514): rxv内容查询失败 → sys_ad_free_mem(ptr2) + update_hqa_frame + return
  error3(3522): rxv长度超限 → sys_ad_free_mem(ptr2) + update_hqa_frame + SERV_STATUS_AGENT_NOT_SUPPORTED
  error4(3530): 无效action → update_hqa_frame + SERV_STATUS_AGENT_NOT_SUPPORTED
  error5(3536): dump action失败 → update_hqa_frame + SERV_STATUS_AGENT_FAIL
  error6(3542): ring attr失败 → update_hqa_frame + SERV_STATUS_AGENT_FAIL

返回值处理:
  各分支不同错误码，REPORT分支路径复杂: error2中ptr2释放后置位NULL? → ⚠ 3587行free后未置NULL

关键变量:
  - ring_attr: 栈结构体(L3381), 由mt_serv_get_rxv_dump_ring_attr填写
  - ptr2: 堆指针(L3433), error2释放(L3518) → ⚠ 如果先error2后继续使用ptr2会Use-After-Free, 但目前goto跳出
  - rxv_content_len: 累计值, 检查L3461, ⚠ 第一次迭代时rxv_content_len为0不会触发

内存/锁:
  - alloc L3433, free L3487(正常) / L3518(error2) / L3526(error3) → ✓ 配对
  - ⚠ error2(L3518): ptr2释放后程序goto error2标签→执行update_hqa_frame后return, 无后续使用问题
```

### 2.4 `hqa_calibration_test_mode`（3549-3595）

```
入口参数: serv_test, hqa_frame_ctrl
代码摘要:
  3556-3557: get_param_and_shift_buf(TRUE, 4, &mode, ...) → 读mode
  3562: test_config = &serv_test->test_config
  3564-3589: switch(mode) 三路
    fTEST_OPER_NORMAL_MODE(0): bypass=1 → 跳过, DONT_SUPPORT日志
    fTEST_OPER_RFTEST_MODE(1): test_config->op_mode |= fTEST_IN_RFTEST
    fTEST_OPER_ICAP_MODE(2):   test_config->op_mode |= fTEST_IN_RFTEST
    default: 打印错误日志
  3589: 非bypass时: mt_serv_calibration_test_mode(serv_test, mode)
        → service_test.c:2113 → GET_PAD → net_ad_set_test_mode_dnlk()
        → → net_adaption_logan.c:5139 → 最终: iwmed_set_wifi_test_mode() → FIRMWARE(有源码)
  3592: update_hqa_frame(...)

异常路径:
  - 3575-3577: mode非0/1/2 → 仅打印日志，ret保持SUCCESS，无错误返回

返回值处理:
  - 正常路径: 始终SERV_STATUS_SUCCESS (仅bypass路径)
  - mt_serv_calibration_test_mode的返回值

关键变量:
  - mode: 从帧读取的校准模式
  - bypass: 仅在mode=0时置1
```

### 2.5 `hqa_do_cal_item`（3597-3634）

```
入口参数: serv_test, hqa_frame_ctrl
代码摘要:
  3605-3608: get_param_and_shift_buf × 2 (item, band_idx)
  3610-3614: band_idx >= TEST_BAND_NUM → 直接return
  3616-3621: mt_serv_get_serv_test_by_band(&serv_test, band_idx)
  → 失败直接return
  3623: serv_test->ctrl_band_idx = band_idx
  3625: mt_serv_do_cal_item(serv_test, item)
        → service_test.c:2129 → net_ad_set(mode = 1/2/3) → FIRMWARE(有源码)
  3631: update_hqa_frame(...)

异常路径:
  - 3610-3614: band_idx越界 → 直接return，无响应帧
  - 3616-3621: 获取serv_test失败 → 直接return

关键变量:
  - item: 校准项ID
  - band_idx: 频段索引
```

### 2.6 `hqa_tmr_setting`（3636-3678）

```
入口参数: serv_test, hqa_frame_ctrl
代码摘要:
  3643: sys_ad_zero_mem(&tmr_info, sizeof(test_tmr_info)) → memset
  3645-3656: get_param_and_shift_buf × 6 (setting, version, through_hold, iter, toae_cal, band_idx)
  3658-3663: mt_serv_get_serv_test_by_band(&serv_test, band_idx) → 失败直接return
  3665: sys_ad_move_mem(&serv_test->test_tmr, ptmr, sizeof(test_tmr_info)) → 复制到test_tmr
  3672: mt_serv_set_tmr(serv_test)
        → service_test.c:2688 → net_ad_set_tmr() → net_adaption_logan.c:4413 → FIRMWARE(有源码)
  3675: update_hqa_frame(...)

异常路径:
  - 3658-3663: band获取失败→直接return

关键变量:
  - tmr_info: 栈结构体, 用指针ptmr操作
```

### 2.7 `hqa_get_chipid`（3680-3702）

```
入口参数: serv_test, hqa_frame_ctrl
代码摘要:
  3688: mt_serv_get_chipid(serv_test)
        → service_test.c:2507 → net_ad_get_chip_info() → FIRMWARE(有源码)
  3690: chip_id = WINFO_GET_PARAM(serv_test, chip_id)
        → 宏展开: serv_test->test_winfo->chip_id
  3695: chip_id = SERV_OS_HTONL(chip_id) → htonl()
  3698: sys_ad_move_mem(..., &chip_id, 4) → memmove
  3699: update_hqa_frame(...)

异常路径: 无直接错误检查; mt_serv_get_chipid返回值存入ret但未校验
  ⚠ L3688的ret未校验（3690行芯片ID仍被读取），若失败则chip_id可能为无效值

返回值处理: ret原样返回，未检查mt_serv_get_chipid结果
```

### 2.8 `hqa_get_sub_chipid`（3704-3720）

```
入口参数: serv_test, hqa_frame_ctrl
代码摘要:
  3710: mt_serv_get_sub_chipid(serv_test, &sub_chip_id)
        → service_test.c:2522 → FIRMWARE(有源码)
  3712: SERV_OS_HTONL(sub_chip_id) → htonl
  3716-3717: sys_ad_move_mem + update_hqa_frame

异常路径:
  - ⚠ L3710的ret未检查，失败时sub_chip_id可能为随机值
```

### 2.9 MPS系列函数（3722-4193）

MPS = Multi-Packet Sequence，多包序列测试。所有MPS设置函数遵循相同的模式：

**通用模式**:
1. `get_param_and_shift_buf` 读band_idx
2. 计算len = frame->length / 4 - 1
3. 校验len范围
4. `sys_ad_alloc_mem` 分配param数组
5. 循环读参数值到param[]
6. 校验band_idx
7. `mt_serv_get_serv_test_by_band` 获取serv_test
8. 获取test_config→mps_cb
9. 检查op_mode&fTEST_MPS → 如已运行则拒绝
10. 如需首次分配mps_setting（惰性分配）
11. 循环解析param到mps_setting[].tx_mode/tx_ant/mcs等
12. 调用mt_serv_mps_set_xxx(serv_test)
13. error标签: 打印日志 + update_hqa_frame + 释放param

#### 2.9.1 `hqa_mps_set_seq_data`（3722-3840）

关键调用:
  - 3820: mt_serv_mps_set_seq_data(serv_test)
    → service_test.c:2660 → 配置MPS序列数据的tx_mode/tx_ant/mcs位域
    → 内部循环调用net_ad_set(wcid, tx_mode/ant/mcs) → FIRMWARE(有源码)

异常路径:
  - 3740: len>TEST_MPS_ITEM_LEN或len==0 → goto err(不释放param? param还未alloc → ✓ 安全)
  - 3745-3748: alloc失败 → goto err(此时param为NULL, 3836检查free前已跳过)
  - 3770-3773: mt_serv_get失败 → 直接return前释放param
  - ⚠ 3770-3773和3836-3837: param释放重复检查但互斥路径，✓ 安全

#### 2.9.2 `hqa_mps_set_payload_length`（3842-3962）

关键调用:
  - 3942: mt_serv_mps_set_payload_length(serv_test)
    → service_test.c:2611 → 设置pkt_len，钳制在TEST_MIN_PKT_LEN~TEST_MAX_PKT_LEN
    → FIRMWARE(有源码)

#### 2.9.3 `hqa_mps_set_packet_count`（3964-4077）

关键调用:
  - 4057: mt_serv_mps_set_packet_count(serv_test)
    → service_test.c:2586 → FIRMWARE(有源码)

#### 2.9.4 `hqa_mps_set_power_gain`（4079-4193）

关键调用:
  - 4173: mt_serv_mps_set_power_gain(serv_test)
    → service_test.c:2636 → FIRMWARE(有源码)

#### 2.9.5 `hqa_mps_start`（4195-4226）

```
代码摘要:
  4203-4204: get_param( band_idx)
  4207-4211: band_idx校验
  4213-4218: mt_serv_get_serv_test_by_band
  4220: mt_serv_mps_operation(serv_test, SERV_TEST_MPS_START_TX)
        → service_test.c:2477 → 启动MPS TX
        → → 配HW序列、start tx → FIRMWARE(有源码)
  4223: update_hqa_frame

异常路径:
  - 4207-4211: band_idx越界→直接return无响应
  - 4213-4218: serv_test获取失败→直接return
```

#### 2.9.6 `hqa_mps_stop`（4228-4262）

```
代码摘要:
  4236-4237: get_param(band_idx)
  4239-4243: band_idx校验
  4245-4250: mt_serv_get_serv_test_by_band
  4253: SERV_SET_PARAM(serv_test, ctrl_band_idx, band_idx)
  4256: mt_serv_mps_operation(serv_test, SERV_TEST_MPS_STOP_TX)
        → service_test.c:2477 → 停止MPS TX → FIRMWARE(有源码)
  4259: update_hqa_frame
```

### 2.10 efuse查询函数（4264-4308）

#### 2.10.1 `hqa_check_efuse_mode_type`（4264-4285）

```
代码摘要:
  4272: e2p_cur_mode = WINFO_GET_PARAM(serv_test, e2p_cur_mode)
        → serv_test->test_winfo->e2p_cur_mode
  4277: SERV_OS_HTONL → htonl
  4280-4282: sys_ad_move_mem + update_hqa_frame

⚠ 无错误检查路径，直接读winfo成员
```

#### 2.10.2 `hqa_check_efuse_nativemode_type`（4287-4308）

```
代码摘要:
  4295: e2p_access_mode = WINFO_GET_PARAM(serv_test, e2p_access_mode)
  4300: SERV_OS_HTONL
  4303-4305: sys_ad_move_mem + update_hqa_frame

⚠ 无错误检查路径
```

### 2.11 频段模式函数（4310-4377）

#### 2.11.1 `hqa_set_band_mode`（4310-4339）

```
代码摘要:
  4319-4322: get_param × 2 (band_mode, band_type)
  4326: BSTATE_SET_PARAM(serv_test, band_mode, band_mode)
        → serv_test->test_bstat.band_mode = band_mode
  4327: BSTATE_SET_PARAM(serv_test, band_type, band_type)
  4329: mt_serv_set_band_mode(serv_test)
        → service_test.c:2146 → net_ad_set_band_mode() → FIRMWARE(有源码)
  4336: update_hqa_frame
```

#### 2.11.2 `hqa_get_band_mode`（4341-4377）

```
代码摘要:
  4350-4351: get_param(band_idx)
  4353-4357: band_idx校验 → goto err(继续执行但返回错误状态)
  ⚠ err标签: 在4367之后更新响应帧，即使出错也会返回数据
  4359: band_state = SERV_GET_PADDR(serv_test, test_bstat)
        → &serv_test->test_bstat
  4360: mt_serv_get_band_mode(serv_test, band_idx)
        → service_test.c:2161 → FIRMWARE(有源码)
  4365: band_type = SERV_OS_HTONL(band_state->band_type)
  4373-4374: sys_ad_move_mem + update_hqa_frame
```

### 2.12 RDD函数（4379-4429）

#### 2.12.1 `hqa_rdd_start`（4379-4403）

```
代码摘要:
  4388-4391: get_param × 2 (rdd_num, rdd_sel)
  4393: mt_serv_set_rdd_on_off(serv_test, rdd_num, rdd_sel, TRUE)
        → service_test.c:1558 → FIRMWARE(有源码)
  4400: update_hqa_frame
```

#### 2.12.2 `hqa_rdd_stop`（4405-4429）

```
代码摘要:
  4414-4417: get_param × 2
  4419: mt_serv_set_rdd_on_off(..., FALSE)
  4426: update_hqa_frame
```

### 2.13 `hqa_log_on_off`（4431-4467）

```
代码摘要:
  4439-4446: get_param × 4 (band_idx, log_type, log_ctrl, log_size)
  4448-4452: band_idx校验 → 直接return
  4454-4459: mt_serv_get_serv_test_by_band
  4461: mt_serv_log_on_off(serv_test, log_type, log_ctrl, log_size)
        → service_test.c:2179 → FIRMWARE(有源码)
  4464: update_hqa_frame
```

### 2.14 `hqa_mps_set_nss`（4469-4582）

```
与2.9模式相同
关键调用:
  4562: mt_serv_mps_set_nss(serv_test)
        → service_test.c:2538 → FIRMWARE(有源码)
  4560: 循环mps_setting[idx+1].nss = param[idx]
```

### 2.15 `hqa_mps_set_per_packet_bw`（4584-4732）

```
关键特点: 带宽值转换switch（L4617-4648）
  0→TEST_BW_20, 1→TEST_BW_40, 2→TEST_BW_80, 3→TEST_BW_10,
  4→TEST_BW_5, 5→TEST_BW_160C, 6→TEST_BW_160NC, default→TEST_BW_20
关键调用:
  4712: mt_serv_mps_set_per_packet_bw(serv_test)
        → service_test.c:2562 → FIRMWARE(有源码)
```

### 2.16 `hqa_icap_ctrl`（4734-4959）[最复杂函数]

```
入口参数: serv_test, hqa_frame_ctrl
代码结构: switch(control) 三路

case 1 (ICAP START, L4755-4853):
  4757: sys_ad_zero_mem(&icap_info, sizeof(icap_info))
  4759-4793: get_param_and_shift_buf × 11 (trig, ring_cap_en, trig_event, cap_node, cap_len,
            cap_stop_cycle, bw, mac_trig_event, src_addr[6], band_idx, phy_idx, cap_src)
  4796-4801: 组装src_addr_lsb/src_addr_msb（MAC地址位重组）
  4805: icap_info.cap_src = 0 → 硬编码选择ICAP0_data
  4834-4838: band_idx校验
  4840-4845: mt_serv_get_serv_test_by_band
  4847: mt_serv_set_icap_start(serv_test, &icap_info)
        → service_test.c:1623 → FIRMWARE命令(有源码)
  4848-4852: 失败goto error1

case 2 (ICAP STATUS, L4855-4866):
  4856: mt_serv_get_icap_status(serv_test, &icap_stat)
        → service_test.c:1643 → FIRMWARE(有源码)
  4862: ret = icap_stat (⚠ 覆盖了mt_serv返回值)
  4863: update_hqa_frame → return SERV_STATUS_SUCCESS (⚠ 即使mt_serv_get_icap_status失败也返回成功)

case 3 (ICAP READ DATA, L4868-4939):
  4869-4877: get_param(wf_num, iq_type)
  4879-4885: sys_ad_alloc_mem(&icap_data_cnt, 4) → ⚠ sizeof(s_int32)=4
  4886: sys_ad_zero_mem(icap_data_cnt, 4)
  4888: mt_serv_get_icap_max_data_len(serv_test, &max_data_len)
        → service_test.c:1663 → FIRMWARE(有源码)
  4895: sys_ad_alloc_mem(&icap_data, max_data_len)
  4901: sys_ad_zero_mem(icap_data, max_data_len)
  4903: mt_serv_get_icap_data(serv_test, icap_data_cnt, icap_data, wf_num, iq_type)
        → service_test.c:1683 → FIRMWARE(有源码)
  4911-4938: 组装响应帧
    g_hqa_frame_ctrl==1 → 简短格式
    else → 完整格式(control + wf_num + iq_type + cnt + data[])
  4942-4944: default → break

error1(4946):
  4947-4948: if(ret) ret = SERV_STATUS_AGENT_NOT_SUPPORTED
  4950: update_hqa_frame(...)
  4952-4956: sys_ad_free_mem(icap_data_cnt); sys_ad_free_mem(icap_data)

异常路径:
  - L4834-4838: band_idx校验失败→直接return无响应
  - L4840: serv_test获取失败→直接return
  - L4848: icap_start失败→goto error1→NOT_SUPPORTED+释放(icap_data_cnt/icap_data在case1中为NULL→kfree(NULL)安全)
  - L4856-4864: case2中即使失败也返回SERV_STATUS_SUCCESS ⚠
  - L4881-4884: alloc失败→goto error1
  - L4889-4892: max_data_len获取失败→goto error1
  - L4896-4899: icap_data alloc失败→goto error1
  - L4905-4908: get_icap_data失败→goto error1

内存/锁:
  - icap_data_cnt: L4879 alloc, L4952 free → ✓
  - icap_data: L4895 alloc, L4955 free → ✓
  - ⚠ 初始态指针为NULL, error1中kfree(NULL)安全

关键变量:
  - icap_info: 栈结构体, 多个get_param填入
  - g_hqa_frame_ctrl: 全局变量(agent.c:19), 控制响应格式
```

### 2.17 dump函数簇（4961-5217）

#### 2.17.1 `hqa_get_dump_recal`（4961-5040）

```
代码摘要:
  4973-4974: get_param(band_idx)
  4976-4980: band_idx校验→直接return
  4982-4987: mt_serv_get_serv_test_by_band
  4989: serv_test->ctrl_band_idx = band_idx
  4991-4992: mt_serv_get_recal_cnt(serv_test, &recal_cnt, &recal_dw_num)
        → service_test.c:1707 → FIRMWARE(有源码) ⚠ 返回值未检查
  4998: dw_cnt = recal_cnt * recal_dw_num
  5000-5003: sys_ad_alloc_mem(&content, sizeof(*content)*dw_cnt) → 失败goto error1
  5005: mt_serv_get_recal_content(serv_test, content)
        → service_test.c:1725 → FIRMWARE(有源码)
  5008-5021: 填充响应帧(recal_cnt + content[])
  5024: sys_ad_free_mem(content)
  5026: update_hqa_frame

异常路径:
  error1(5031): alloc失败→print+free(content可能是NULL, kfree安全)+update_hqa_frame

⚠ L4991-4992: mt_serv_get_recal_cnt返回值未检查, 即使失败也继续execute
⚠ L4998: recal_cnt * recal_dw_num可能溢出(两个u_int32相乘)
```

#### 2.17.2 `hqa_get_dump_rxv_legacy`（5042-5123）

```
代码摘要:
  5054-5055: get_param(band_idx)
  5057-5061: band_idx校验
  5063-5068: mt_serv_get_serv_test_by_band
  5070: ctrl_band_idx = band_idx
  5072: mt_serv_get_rxv_cnt(serv_test, &rxv_cnt, &rxv_dw_num)
        → service_test.c:1741 → FIRMWARE(有源码)
  5073-5077: 失败→直接return
  5083: dw_cnt = rxv_cnt * rxv_dw_num
  5084-5087: alloc content → 失败goto error1
  5089: mt_serv_get_rxv_content(serv_test, dw_cnt, content)
        → service_test.c:1772 → FIRMWARE(有源码)
  5092-5103: 填充响应
  5109: sys_ad_free_mem(content)
  5111: update_hqa_frame

error1(5114): alloc失败→释放content(可能NULL)+update_hqa_frame
```

#### 2.17.3 `hqa_get_dump_rdd`（5125-5217）

```
代码摘要:
  5137-5138: get_param(band_idx)
  5140-5144: band_idx校验
  5146-5151: mt_serv_get_serv_test_by_band
  5153: ctrl_band_idx = band_idx
  5155: mt_serv_get_rdd_cnt(serv_test, &rdd_cnt, &rdd_dw_num)
        → service_test.c:1797 → FIRMWARE(有源码) ⚠ 返回值未检查
  5161-5164: alloc content (大小rdd_dw_num)
  5166: mt_serv_get_rdd_content(serv_test, content, &total_cnt)
        → service_test.c:1814 → FIRMWARE(有源码)
  5168-5199: total_cnt>0 → 填充完整响应; else → 仅填充total_cnt
  5202: sys_ad_free_mem(content)
  5204: update_hqa_frame

⚠ L5155: mt_serv_get_rdd_cnt返回值未检查
⚠ L5166: 未检查mt_serv_get_rdd_content返回值→直接使用content
```

### 2.18 `hqa_get_hetb_info`（5219-5296）

```
代码摘要:
  5230-5231: get_param(band_idx)
  5233-5237: band_idx校验
  5239-5244: mt_serv_get_serv_test_by_band
  5246: dmnt_ru_idx = CONFIG_GET_PARAM(serv_test, dmnt_ru_idx)
        → serv_test->test_config.dmnt_ru_idx
  5247-5248: ru_info = CONFIG_GET_PADDR(..., ru_info_list[dmnt_ru_idx])
        → &serv_test->test_config.ru_info_list[dmnt_ru_idx]
  5250-5253: serv_test->test_op->op_get_hetb_info(serv_test->test_winfo, band_idx, ru_info)
        → 函数指针, 注册于service_test.c:124
        → 实际指向: operation_logan.c:3463 mt_op_get_hetb_info
        → → tm_Set(DBDC_BAND_IDX) + tm_Get × 5 (A_FACTOR, LDPC_STR_SYM, PE_DISAMB, TXPE, L_SIG_LENGTH)
        → → → FIRMWARE命令(有源码)
  5255-5259: 从ru_info读取结果(afactor, ldpc_str_sym, pe_disamb, tx_pe, l_sig_len)
  5277-5291: 5个值填充响应帧（逐个SERV_OS_HTONL）
  5293: update_hqa_frame

⚠ 无返回值检查: op_get_hetb_info的返回值存入ret, 但结果通过ru_info结构体传递
  即使HAL失败, ret仍然可能是SERV_STATUS_SUCCESS
```

### 2.19 `hqa_translate_ru_allocation`（5298-5311）

```
Helper函数, 将user提供的RU allocation(每4bit压缩)转换为内部格式(每1bit展开)
算法: 循环sizeof(u_int32)*2=8次, 每次取user_ru_allocation最低位→allocation[i], 右移4位

返回值: 始终SERV_STATUS_SUCCESS
```

### 2.20 `hqa_set_ru_info`（5314-5486）

```
入口参数: serv_test, hqa_frame_ctrl
代码摘要:
  5325: len = frame->length
  5326-5334: get_param × 3 (band_idx, seg_sta_cnt[0], seg_sta_cnt[1])
  5336-5340: seg_sta_cnt>SEG_STA_CNT(16) → goto err_out
  5342-5346: seg_sta_cnt[0]+seg_sta_cnt[1]==0 → goto err_out
  5348-5349: len /= sum; param_cnt = len/4
  5356-5361: band_idx校验→goto err_out
  5363-5368: mt_serv_get_serv_test_by_band
  5370: ru_allocation = CONFIG_GET_PADDR(serv_test, ru_alloc)
  5371: ru_info = CONFIG_GET_PADDR(serv_test, ru_info_list[0])
  5372: sys_ad_zero_mem(ru_info, sizeof(test_ru_info)*MAX_MULTI_TX_STA)
  5373: sys_ad_set_mem(ru_allocation, sizeof(test_ru_allocatoin), UNUSED_RU)
  5376-5475: 遍历每个STA读取RU参数(最多32个STA)
    get_param × 11 ~ 13:
      ru_category, ru_allocation(→translate), aid, ru_index, rate, ldpc, nss,
      start_sp_st, mpdu_length, [alpha], [ru_mu_nss]
  5477-5480: serv_test->test_op->op_set_ru_info(winfos, band_idx, ru_info)
        → 函数指针→operation_logan.c:3577 mt_op_set_ru_info
        → → tm_Set(DBDC_BAND_IDX, STA_CNT) + 循环tm_Set(各STA的地址/RU参数)
        → → → FIRMWARE命令(有源码)
  5483: update_hqa_frame

异常路径:
  err_out(5482): 统一update_hqa_frame→return
```

### 2.21 `hqa_set_ru_info_v2`（5488-5696）

```
V2版本: 支持4个segment(SEG_CNT=4), 使用test_ru_info_host结构体
  5505-5507: get_param(band_idx)
  5510-5512: get_param(seg_count)
  5528: param_cnt = sizeof(test_ru_info_host)/4 (固定参数个数)
  5529-5534: 初始化ru_allocation/sub20
  5546-5683: 4层嵌套循环(cnt1/segment → cnt2/sta)
    读取: ru_category, allocation(直接赋值非translate), aid, ru_index, rate, ldpc,
          nss, start_sp_st, mpdu_length, [alpha], [ru_mu_nss]
    处理b0: cnt1%2==0→segment0, ps160: cnt1<2→0/≥2→1
  5686-5689: op_set_ru_info(...) → 同2.20

⚠ seg_sta_cnt[0]~[3]边界检查在L5557-5561, 但循环seg_sta_cnt[2][3]在L5546中才读取
  但L5546在读取seg_sta_cnt之前就进入循环→⚠ 第一次迭代时seg_sta_cnt[1][2][3]可能未初始化
  实际上seg_sta_cnt[cnt1]在L5549才读取, 所以第一轮seg_sta_cnt[0]从get_param读取,
  后续轮次才读seg_sta_cnt[1][2][3]. 边界检查L5557在每轮都有.
```

### 2.22 `hqa_w_cali`（5699-5715）

```
代码摘要:
  5707-5709: get_param(storage)
  5711: mt_serv_store_cali(serv_test, storage, data+4)
        → service_test.c:4175 → FIRMWARE(有源码)
  5712: update_hqa_frame

⚠ 极简函数: 6行有效代码, 无任何错误检查
```

### 2.23 `hqa_set_txpwr_drop`（5717-5742）

```
代码摘要:
  5726-5729: get_param(band_idx, cPowerDropLevel)
  5735: mt_serv_set_txpwr_drop(serv_test, (s_int8)cPowerDropLevel, (u_char)band_idx)
        → service_test.c:3028 → FIRMWARE(有源码)
  5739: update_hqa_frame
```

### 2.24 `hqa_set_txpwr_percentage`（5744-5769）

```
代码摘要:
  5753-5756: get_param(band_idx, enable)
  5762: mt_serv_set_txpwr_percentage(serv_test, (boolean)enable, (u_char)band_idx)
        → service_test.c:3048 → FIRMWARE(有源码)
  5766: update_hqa_frame
```

### 2.25 `CMD_SET5[]`命令表（5772-5835）

```
static struct hqa_cmd_entry CMD_SET5[] = {...}
格式: {cmd_id, handler, "name"}
cmd_id范围为0x0~0xf2:
  0x0:  hqa_get_fw_info
  0x1:  legacy_function (TODO)
  0x2:  hqa_set_stbc
  0x3:  hqa_set_short_gi
  0x4:  hqa_set_dpd
  0x5:  hqa_set_tssi_onoff
  0x6-0x8: legacy_function (TODO)
  0x9:  hqa_calibration_test_mode
  0xa:  hqa_do_cal_item
  0xf:  hqa_tmr_setting
  0x10: legacy_function (TODO)
  0x11: hqa_w_cali
  0x12-0x13: legacy_function (TODO)
  0x14: hqa_get_chipid
  0x15: hqa_mps_set_seq_data
  0x16: hqa_mps_set_payload_length
  0x17: hqa_mps_set_packet_count
  0x18: hqa_mps_set_power_gain
  0x19: hqa_mps_start
  0x1a: hqa_mps_stop
  0x1b: hqa_get_sub_chipid
  0x1c: hqa_get_rx_statistics_all
  0x1d: hqa_get_chip_capability
  0x1e: hqa_get_rf_type_capability
  0x21-0x29: legacy_function (TODO) [含间隙]
  0x2c: hqa_set_band_mode
  0x2d: hqa_get_band_mode
  0x2e: hqa_rdd_start
  0x2f: hqa_rdd_stop
  0x31-0x32: legacy_function (TODO)
  0x33: hqa_log_on_off
  0x34-0x35: legacy_function (TODO)
  0x36: hqa_mps_set_nss
  0x37: hqa_mps_set_per_packet_bw
  0x80: hqa_icap_ctrl
  0x81: hqa_get_dump_recal
  0x82: hqa_get_dump_rxv_legacy
  0x83: hqa_get_dump_rdd
  0x84: hqa_get_rxv_dump
  0x90: hqa_set_tx_pe
  0x91: hqa_get_hetb_info
  0x94: hqa_set_ru_info
  0x96: hqa_set_ru_info_v2
  0x9e: hqa_set_txpwr_percentage
  0x9f: hqa_set_txpwr_drop
  0xf0: hqa_calibration_test_mode (SetModeEng)
  0xf1: hqa_get_test_engine
  0xf2: hqa_set_test_engine

⚠ TODO handler(legacy_function)有11个, 它们实际返回SERV_STATUS_AGENT_NOT_SUPPORTED
  且不调用任何硬件逻辑
```

### 2.26 `hqa_set_channel_ext`（5837-5925）

```
代码摘要:
  5843: memset(&param, 0, sizeof(hqa_set_ch))
  5846-5867: get_param × 11 (ext_id, num_param, band_idx, central_ch0/1, sys_bw,
             perpkt_bw, pri_sel, reason, ch_band, out_band_freq)
  5869-5875: 条件: num_param>=10或length>=48 → 读indication_specific
  5877-5882: band_idx校验→goto err_out(响应帧仍会发送ext_id)
  5884-5889: mt_serv_get_serv_test_by_band
  5892-5907: CONFIG_SET_PARAM × 8 (channel, channel_2nd, per_pkt_bw, bw, pri_sel, ch_band, out_band_freq, indication_specific)
  5909: mt_serv_set_channel(serv_test)
        → service_test.c:626 → net_ad_set_channel → FIRMWARE(有源码)
  5921: sys_ad_move_mem(..., &ext_id, 4)
  5922: update_hqa_frame

err_out: 即使出错也设置ext_id到响应帧
```

### 2.27 `hqa_set_txcontent_ext`（5927-6095）

```
代码摘要:
  5940: memset(&param, 0)
  5943-5966: get_param × 12
  5969-5970: payload_len > TEST_MAX_PATTERN_SIZE → 截断
  5972-5976: band_idx校验
  5978-5983: mt_serv_get_serv_test_by_band
  5986-6012: MAC地址处理
    fixed_payload & CUSTOMIZED_MAC_ADDR(0x80): 使用指定MAC+UserIdx
    else: 自动生成MAC (addr1[5]递增)
  6013: param.fixed_payload &= ~CUSTOMIZED_MAC_ADDR
  6016-6025: CONFIG_SET_PARAM × 5
  6027-6032: payload和802.11帧头填充
  6037-6042: txlen/payload_len零校验
  6045-6065: tx_time功能检查(pkt_tx_time_en?)
  6067-6068: 循环get_param读取payload
  6087: mt_serv_set_tx_content(serv_test)
        → service_test.c:837 → FIRMWARE(有源码)
  6090-6092: sys_ad_move_mem(ext_id) + update_hqa_frame
```

### 2.28 `hqa_start_tx_ext`（6097-6246）

```
代码摘要:
  6104: memset(&param, 0)
  6107-6144: get_param × 17 (ext_id, num_param, band_idx, pkt_cnt, tx_mode, rate, pwr,
             stbc, ldpc, ibf, ebf, wlan_id, aifs, gi, tx_path, nss, hw_tx_enable, preampunc, wlan_id_offset)
  6146-6147: pkt_cnt==0 → 0x8fffffff (约2.4亿包)
  6149-6153: band_idx校验
  6155-6160: mt_serv_get_serv_test_by_band
  6164-6197: CONFIG_SET_PARAM × 12 + WINFO_SET_PARAM
  6199-6204: hw_tx_enable & TX_CFG_SUBMIT_SKIP(0x40)? → 跳过mt_serv_submit_tx
  6200: mt_serv_submit_tx(serv_test) → service_test.c:897 → FIRMWARE(有源码)
  6206-6207: 失败goto err_out
  6209-6214: hw_tx_enable & TX_CFG_FRAME_SKIP(0x80)? → 跳过mt_serv_start_tx
  6210: mt_serv_start_tx(serv_test) → service_test.c:907 → FIRMWARE(有源码)
  6216: 清除skip标记位

err_out(6239): ext_id填充+update_hqa_frame
```

### 2.29 `hqa_start_rx_ext`（6248-6326）

```
代码摘要:
  6258: sys_ad_zero_mem(own_mac, 6)
  6259-6268: get_param × 5 (ext_id, param_num, band_idx, own_mac[6], rx_path)
  6270-6274: band_idx校验
  6275-6276: get_param(mu_rx_aid)
  6277-6290: param_num>3 → 额外读tx_mode, ltf_gi, user_idx
  6292-6297: mt_serv_get_serv_test_by_band
  6300-6305: CONFIG_SET_PADDR(own_mac) + CONFIG_SET_PARAM × 3
  6307: mt_serv_start_rx(serv_test)
        → service_test.c:972 → FIRMWARE(有源码)
  6309-6310: 失败直接return ⚠ 无响应帧
  6320-6323: ext_id填充+update_hqa_frame
```

### 2.30 `hqa_stop_tx_ext`（6328-6400）

```
代码摘要:
  6337-6342: get_param × 3 (ext_id, param_num, band_idx)
  6344-6347: param_num>=2 → 读txconfig
  6349-6353: band_idx校验
  6355-6360: mt_serv_get_serv_test_by_band
  6363: SERV_SET_PARAM(ctrl_band_idx, band_idx)
  6365-6373: txconfig & TX_CFG_FRAME_SKIP? → 跳过mt_serv_stop_tx
  6366: mt_serv_stop_tx(serv_test) → service_test.c:954 → FIRMWARE(有源码)
  6375-6376: 失败goto err_out
  6378-6386: txconfig & TX_CFG_SUBMIT_SKIP? → 跳过mt_serv_revert_tx
  6379: mt_serv_revert_tx(serv_test) → service_test.c:902 → FIRMWARE(有源码)

err_out(6391): ext_id填充+update_hqa_frame
```

### 2.31 `hqa_stop_rx_ext`（6402-6446）

```
代码摘要:
  6410-6415: get_param × 3 (ext_id, param_num, band_idx)
  6418-6422: band_idx校验→goto err_out(仍会发响应)
  6424-6429: mt_serv_get_serv_test_by_band
  6431: SERV_SET_PARAM(ctrl_band_idx, band_idx)
  6433: mt_serv_stop_rx(serv_test) → service_test.c:1002 → FIRMWARE(有源码)
  6434-6435: 失败goto err_out
err_out(6437): ext_id填充+update_hqa_frame
```

### 2.32 `hqa_set_tx_time`（6449-6501）

```
代码摘要:
  6457-6462: get_param × 3 (ext_id, band_idx, is_tx_time)
  6464-6468: band_idx校验
  6470-6475: mt_serv_get_serv_test_by_band
  6480-6488: is_tx_time==1? → 启用tx_time模式; else → 禁用并复位pkt_tx_time为0
  6496-6498: ext_id填充+update_hqa_frame
```

### 2.33 `hqa_off_ch_scan`（6503-6608）

```
代码摘要:
  6519-6532: get_param × 7 (ext_id, band_idx, mntr_ch, is_aband, mntr_bw, mntr_tx_rx_pth, scan_mode)
  6534-6568: mntr_bw转换switch
    HQA_BAND_WIDTH_20/40/80/10/5/160/8080 → SYS_BW_20/40/80/TEST_BW_10/5/SYS_BW_160/TEST_BW_160NC
  6570-6574: band_idx校验
  6576-6581: mt_serv_get_serv_test_by_band
  6584-6597: CONFIG_SET_PARAM × 7 (off_ch_param.*)
  6599: mt_serv_set_off_ch_scan(serv_test)
        → service_test.c:1594 → FIRMWARE(有源码)
  6602-6604: ext_id填充+update_hqa_frame
```

---

## 3 架构分层与有源码

```
agent.c (段2)                   → HQA命令分发层(static函数)
  │
  ├── helper: get_param_and_shift_buf    → 帧参数解析(agent.c:219)
  ├── helper: update_hqa_frame           → 帧响应组装(agent.c:440)
  ├── helper: legacy_function            → TODO桩(agent.c:453)
  │
  ├── mt_serv_*()                       → 服务抽象层(service_test.c)
  │     │
  │     ├── GET_PAD_FROM_NET_DEV         → 获取adapter
  │     ├── net_ad_get/set_*()           → 网络适配层(net_adaption_logan.c)
  │     │     │
  │     │     ├── tm_Get/tm_Set          → 测试模式寄存器操作(operation.h)
  │     │     │     └── FIRMWARE CMD     → ★ 有源码 ★
  │     │     └── iwmed_set_wifi_test_mode → 内核接口
  │     └── ...其他服务函数
  │
  ├── serv_test->test_op->op_*()        → 函数指针(操作抽象层)
  │     └── mt_op_*()                   → operation_logan.c
  │           └── tm_Get/tm_Set         → FIRMWARE(★ 有源码 ★)
  │
  ├── os_alloc_mem/free_mem/zero_mem    → OS抽象(rt_linux.c)
  ├── sys_ad_alloc_mem/free_mem/...     → OS适配层(sys_adaption_logan.c)
  │     └── kmalloc/kfree/memset/memmove → Linux内核API
  │
  └── SERV_OS_HTONL/HTONS/NTOHL        → htonl/htons/ntohl (Linux内核API)

★ 有源码标识:
  - tm_Get/RF_AT_FUNCID_* → 通过testmode网桥发往WiFi固件的命令
  - tm_Set/RF_AT_FUNCID_* → 同上
  - MtCmdATETest / UniCmdATETest → 固件ATE测试命令
  - iwmed_set_wifi_test_mode → 设置WiFi测试模式的内核接口
```

---

## 4 关键宏展开

| 宏 | 展开 | 定义位置 |
|----|------|----------|
| `SERV_OS_HTONL(x)` | `htonl(x)` | sys_adaption.h:323 |
| `SERV_OS_HTONS(x)` | `htons(x)` | sys_adaption.h:322 |
| `SERV_OS_NTOHL(x)` | `ntohl(x)` | sys_adaption.h:321 |
| `SERV_GET_PARAM(s,m)` | `s->m` | service_test.h:24 |
| `SERV_SET_PARAM(s,m,v)` | `s->m = v` | service_test.h:28 |
| `SERV_GET_PADDR(s,m)` | `&s->m` | service_test.h:26 |
| `WINFO_GET_PARAM(s,m)` | `s->test_winfo->m` | service_test.h:30 |
| `WINFO_SET_PARAM(s,m,v)` | `s->test_winfo->m = v` | service_test.h:34 |
| `BSTATE_SET_PARAM(s,m,v)` | `s->test_bstat.m = v` | service_test.h:38 |
| `CONFIG_GET_PARAM(s,m)` | `s->test_config.m` | service_test.h:40 |
| `CONFIG_SET_PARAM(s,m,v)` | `s->test_config.m = v` | service_test.h:44 |
| `CONFIG_GET_PADDR(s,m)` | `&s->test_config.m` | service_test.h:42 |
| `CONFIG_SET_PADDR(s,m,v,sz)` | `sys_ad_move_mem(configs->m, v, sz)` | service_test.h:46 |
| `TX_CFG_FRAME_SKIP` | `0x80` | agent.h:44 |
| `TX_CFG_SUBMIT_SKIP` | `0x40` | agent.h:45 |
| `fTEST_MPS` | `(1 << 6)` | sys_adaption.h:217 |
| `fTEST_IN_RFTEST` | `(1 << 9)` | sys_adaption.h:220 |
| `fTEST_IN_BF` | `(1 << 10)` | sys_adaption.h:221 |
| `SERV_PRINT_MAC(addr)` | `addr[0],...,addr[5]` (作为printk参数) | sys_adaption.h:281 |
| `SERV_STATUS_SUCCESS` | `0x0000` | sys_adaption.h:103 |
| `SERV_STATUS_AGENT_NOT_SUPPORTED` | `0x0105` | sys_adaption.h:116 |

---

## 5 函数指针注册点

| 指针 | 注册位置 | 实际指向 | 调用点(段2内) |
|------|----------|----------|--------------|
| `test_op->op_get_hetb_info` | service_test.c:124 | operation_logan.c:3463 `mt_op_get_hetb_info` | agent.c:5250 |
| `test_op->op_set_ru_info` | service_test.c:126 | operation_logan.c:3577 `mt_op_set_ru_info` | agent.c:5477, 5686 |

---

## 6 条件编译汇总

段2内无直接的 `#ifdef` / `#if` 条件编译指令。条件分支主要通过运行时switch/if实现：

| 条件 | 位置 | 说明 |
|------|------|------|
| `hqa_frame_ctrl->type == 1` | get_param_and_shift_buf:242 | 字符串协议解析 |
| `hqa_frame_ctrl->type == 0` | update_hqa_frame:443 | 二进制协议响应 |
| `action == TEST_RXV_DUMP_START/STOP/REPORT/CLEAR_BUFFER` | hqa_get_rxv_dump:3391 | RXV Dump模式选择 |
| `mode == fTEST_OPER_NORMAL/RFTEST/ICAP_MODE` | hqa_calibration_test_mode:3565 | 校准测试模式 |
| `control == 1/2/3` | hqa_icap_ctrl:4754 | ICAP控制选择 |
| `g_hqa_frame_ctrl == 1` | hqa_icap_ctrl:4911 | 响应格式选择 |
| `param.num_param >= 10` | hqa_set_channel_ext:5869 | 扩展参数条件 |
| `param.num_param >= 11` | hqa_set_txcontent_ext:5988 | MAC地址类型条件 |
| `param_num > 3` | hqa_start_rx_ext:6277 | RX扩展参数 |
| `param_num >= 2` | hqa_stop_tx_ext:6344 | TX停止扩展参数 |
| `HQA_BAND_WIDTH_*` switch | hqa_off_ch_scan:6534 | 带宽枚举转换 |

---

## 7 返回值未检查位置（潜在Bug）

| 位置(行号) | 函数 | 说明 |
|------------|------|------|
| 3688 | `mt_serv_get_chipid` | 返回值存入ret但未校验，3690行仍读chip_id |
| 3710 | `mt_serv_get_sub_chipid` | 返回值未校验 |
| 4272 | `WINFO_GET_PARAM(..., e2p_cur_mode)` | 宏展开为读成员，非函数调用 **不适用** |
| 4856-4864 | `mt_serv_get_icap_status` | case2中即使失败，L4862`ret=icap_stat`覆盖实际返回值，L4863返回SUCCESS |
| 4991 | `mt_serv_get_recal_cnt` | 返回值未检查，后续使用recal_cnt/recal_dw_num |
| 5155 | `mt_serv_get_rdd_cnt` | 返回值未检查，后续使用rdd_cnt/rdd_dw_num |
| 5166 | `mt_serv_get_rdd_content` | 返回值未检查，直接使用total_cnt |
| 5250 | `op_get_hetb_info` (函数指针) | 返回值存入ret但未校验，结果通过ru_info结构体获取 |

---

## 8 静默错误位置（失败但不返回/不报告）

| 位置(行号) | 函数 | 说明 |
|------------|------|------|
| 3575-3577 | `hqa_calibration_test_mode` | mode非0/1/2 → 仅打印日志，ret保持SUCCESS |
| 4862-4864 | `hqa_icap_ctrl` case2 | mt_serv_get_icap_status失败后, ret被icap_stat覆盖, 返回SERV_STATUS_SUCCESS |
| 6309-6310 | `hqa_start_rx_ext` | mt_serv_start_rx失败→直接return，无响应帧(上层无反馈) |
| 6139-6200 | `hqa_start_tx_ext` | hw_tx_enable&TX_CFG_SUBMIT_SKIP→跳过submit_tx，无错误检查 |

---

## 9 内存/锁/循环危险点

### 9.1 内存分配
| 函数 | alloc位置 | free位置 | 状态 |
|------|-----------|----------|------|
| `hqa_get_chip_capability` | 3269(os_alloc_mem) | 3309(os_free_mem) | ✓ |
| `hqa_get_rxv_dump` | 3433(sys_ad_alloc_mem) | 3487/3518/3526 | ✓(多路径) |
| `hqa_mps_set_seq_data` | 3745(sys_ad_alloc_mem) | 3771/3836 | ✓(多路径) |
| `hqa_icap_ctrl` | 4879/4895(sys_ad_alloc_mem×2) | 4952/4955 | ✓(error1统一释放) |
| `hqa_get_dump_recal` | 5000(sys_ad_alloc_mem) | 5024/5035 | ✓ |
| `hqa_get_dump_rxv_legacy` | 5084(sys_ad_alloc_mem) | 5109/5117 | ✓ |
| `hqa_get_dump_rdd` | 5161(sys_ad_alloc_mem) | 5202/5211 | ✓ |

### 9.2 循环
| 位置(行号) | 循环类型 | 说明 |
|------------|----------|------|
| 3423-3430 | for(rxv_type=0; <TEST_RXV_CONTENT_NUM) | 计算缓冲区大小 |
| 3448-3482 | for(idx=ring_attr.ring_idx-valid_entry_num; <ring_idx) | 遍历RXV dump条目 |
| 3464-3471 | for(dw_idx=0; <dw_cnt) | 数据处理+指针偏移 |
| 3751-3755 | for(idx=0; idx<len) | MPS参数读取 |
| 3814-3818 | for(idx=0; idx<len) | MPS解析tx_mode/ant/mcs |
| 5376-5475 | for(sta_seq=0; <seg_sta_cnt[0]+seg_sta_cnt[1]) | RU信息解析 |
| 5546-5683 | for(cnt1=0; cnt1<u4SegCount) for(cnt2=0; cnt2<seg_sta_cnt[cnt1]) | RU v2 4层嵌套 |

### 9.3 ⚠ `hqa_set_ru_info_v2` 潜在问题
- L5546: `cnt1<u4SegCount`, 但seg_sta_cnt[2]和seg_sta_cnt[3]的值在L5549循环体内才从get_param读取
- L5557: 边界检查 `seg_sta_cnt[0..3] > SEG_STA_CNT` 在每次循环迭代中都执行，但第一轮L5546进入循环时seg_sta_cnt[0]已读, seg_sta_cnt[1..3]为零(初始化值)
- 当u4SegCount=3或4时, L5557检查的是上一次迭代中读入的值

### 9.4 `hqa_get_dump_recal` 溢出风险
- L4998: `dw_cnt = recal_cnt * recal_dw_num` — 两个u_int32相乘可能溢出（由firmware返回值决定）

---

## 10 涉及的其他模块

| 模块 | 文件名 | 角色 |
|------|--------|------|
| agent.c | (本文件) | HQA命令处理器 |
| service_test.h | service/include/service_test.h | 宏定义、函数声明 |
| service_test.c | service/service_test.c | mt_serv_*服务层实现 |
| sys_adaption.h | glue/osal/include/sys_adaption.h | OS抽象类型和宏 |
| sys_adaption_logan.c | glue/osal/logan/sys_adaption_logan.c | OS适配实现(kmalloc/kfree/memcpy) |
| net_adaption.h | glue/osal/include/net_adaption.h | 网络适配类型/函数声明/函数指针 |
| net_adaption_logan.c | glue/osal/logan/net_adaption_logan.c | 网络适配实现(tm_Get/tm_Set网桥) |
| operation.h | glue/hal/include/operation.h | 操作层函数声明 |
| operation_logan.c | glue/hal/logan/operation_logan.c | 操作层实现 |
| test_engine.h | service/include/test_engine.h | TX_CFG_*定义 |
| agent.h | include/agent.h | HQA代理头文件 |
| rt_linux.c | (OS层) | os_alloc_mem/os_free_mem实现 |
| mt_testmode.h | ate/include/mt_testmode.h | 测试模式定义 |

---

## 11 汇总8项

### 1. 调用链总条数
**43条主调用链**（每个static函数一条）+ 1条helper链（`hqa_translate_ru_allocation`）+ 6条异常子链

### 2. 涉及文件清单
```
agent/agent.c                                (本文件)
service/service_test.c                       (mt_serv_*服务层)
service/include/service_test.h               (宏定义+声明)
glue/osal/include/sys_adaption.h             (OS抽象)
glue/osal/logan/sys_adaption_logan.c         (OS适配实现)
glue/osal/include/net_adaption.h             (网络适配)
glue/osal/logan/net_adaption_logan.c         (网络适配实现)
glue/hal/include/operation.h                 (操作层声明)
glue/hal/logan/operation_logan.c             (操作层实现)
service/include/test_engine.h                (TX_CFG_*定义)
include/agent.h                              (HQA头文件)
ate/include/mt_testmode.h                    (测试模式定义)
os/linux/rt_linux.c                          (os_alloc/free/zero_mem)
```

### 3. 有条件声明无定义的函数
所有在段2中调用的函数均有定义：
- `mt_serv_*` → service_test.c ✓
- `sys_ad_*` → sys_adaption_logan.c ✓
- `os_alloc_mem/os_free_mem/os_zero_mem` → rt_linux.c ✓
- `net_ad_get/net_ad_set` → net_adaption_logan.c ✓
- `mt_op_*` → operation_logan.c ✓
- `hqa_*` (本文件内部helper) → agent.c ✓

**无未定义函数。**

### 4. 条件编译宏位置汇总
段2内**无预处理器条件编译**。

### 5. 函数指针注册和调用位置
| 指针 | 注册 | 调用(段2内) |
|------|------|-------------|
| `test_op->op_get_hetb_info` | service_test.c:124 | agent.c:5250 |
| `test_op->op_set_ru_info` | service_test.c:126 | agent.c:5477, 5686 |

### 6. 返回值未检查位置
共7处（详见第7节）:
- L3688(`mt_serv_get_chipid`), L3710(`mt_serv_get_sub_chipid`)
- L4862(`icap_stat覆盖`), L4991(`mt_serv_get_recal_cnt`)
- L5155(`mt_serv_get_rdd_cnt`), L5166(`mt_serv_get_rdd_content`)
- L5250(`op_get_hetb_info`)

### 7. 静默错误位置
共4处（详见第8节）:
- L3575-3577, L4862-4864, L6309-6310, L6199-6200

### 8. 涉及的其他模块
共12个外部模块（详见第10节）

---

## 12 有源码总结

段2中所有调用链的**最终有源码**在以下接口：

1. **tm_Get / tm_Set** — `RF_AT_FUNCID_*` 系列命令。通过 testmode framework 发往 WiFi 固件。定义于 `operation.h`，但固件侧的响应处理是**闭源二进制**。

2. **MtCmdATETest / UniCmdATETest** — 直接发往固件的 ATE 测试命令。固件侧处理**有源码**。

3. **iwmed_set_wifi_test_mode** — 通过内核 netlink 设置 WiFi 测试模式。内核与固件接口**有源码**。

4. **os_alloc_mem 系列** — 虽在 rt_linux.c 有实现（kmalloc/kfree封装），但引用链依赖的外部模块(如 `RTMP_ADAPTER` 结构体)在闭源部分定义。

⚠ 注意：`service_test.c:4324` 的 `mt_serv_get_serv_test_by_band` **有完整源代码**，不属于有源码。
