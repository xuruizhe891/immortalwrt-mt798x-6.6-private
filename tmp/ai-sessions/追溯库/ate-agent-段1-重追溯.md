# ATE Agent 段1 全链追溯报告

## 基本信息
- **文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ate/wlan_service/agent/agent.c`
- **追溯范围**: 第1-3261行
- **段1主题**: CMD_SET0-4 操作函数、寄存器I/O、EEPROM、efuse、DBDC连续TX
- **SDK架构**: MediaTek MT798x WiFi7, Logan/Jedi ATE 架构
- **日期**: 2026-07-11

---

## 一、文件概览

段1共计 3261 行，包含以下功能模块：

| 行号范围 | 模块 | 说明 |
|---------|------|------|
| 1-45 | agent_trtok | Token解析工具函数 |
| 51-176 | agent_cfg_find_next_token | HQA配置解析状态机 |
| 178-217 | set_param_and_shift_buf | 参数写入+字节序转换+缓冲区偏移 |
| 219-335 | get_param_and_shift_buf | 参数读取+字符串/HQA帧解析+字节序转换 |
| 336-438 | show_rx_statistics | RX统计信息打印（band/path/user/comm 四种类型） |
| 440-451 | update_hqa_frame | HQA响应帧长度+状态更新 |
| 453-518 | hqa_open_adapter / hqa_serv_start | 打开适配器/启动服务 |
| 545-598 | hqa_close_adapter / hqa_serv_stop | 关闭适配器/停止服务 |
| 601-627 | hqa_get_chip_info | 获取芯片信息 |
| 629-703 | hqa_set_tx_path | 设置TX路径 |
| 706-773 | hqa_set_rx_path | 设置RX路径 |
| 775-834 | hqa_set_tx_power_ext | 设置TX功率扩展 |
| 836-861 | hqa_get_test_engine | 获取Test Engine |
| 863-886 | hqa_set_test_engine | 设置Test Engine |
| 888-909 | **CMD_SET0** 注册表 | 19个命令，cmd_id起始0x1000 |
| 911-991 | hqa_set_preamble / hqa_set_rate / hqa_set_nss | 前导码/速率/NSS设置 |
| 994-1044 | hqa_set_system_bw / hqa_set_per_pkt_bw | 系统带宽/每包带宽设置 |
| 1046-1115 | hqa_set_freq_offset / hqa_set_freq_offset_c2 | 频率偏移设置(C1/C2) |
| 1117-1141 | hqa_low_power | 低功耗模式 |
| 1143-1183 | hqa_get_antswap_capability / hqa_set_antswap | 天线交换能力获取/设置 |
| 1185-1199 | hqa_set_eeprom_to_fw | EEPROM推送FW |
| 1201-1220 | **CMD_SET1** 注册表 | 12个命令(+1条件编译)，cmd_id起始0x1100 |
| 1222-1336 | hqa_reset_txrx_counter / hqa_cal_bypass / hqa_set_rx_vector_idx / hqa_set_fagc_rssi_path | 计数器/校准/向量/FAGC |
| 1338-1346 | **CMD_SET2** 注册表 | 5个命令，cmd_id起始0x1200 |
| 1348-1646 | hqa_mac_bbp_reg_read/write/bulk_read / hqa_rf_reg_bulk_read/write | MAC/BBP/RF寄存器读写 |
| 1648-1805 | hqa_read/write_eeprom / hqa_read_bulk_eeprom | EEPROM单次/批量读写 |
| 1807-1939 | hqa_read/write_bulk_eeprom_v1/v2 | EEPROM批量读写v1/v2封装 |
| 1941-2029 | hqa_check_efuse_mode / hqa_get_free_efuse_block | efuse模式检查/空闲块查询 |
| 2031-2095 | hqa_get_tx_power | 获取TX功率 |
| 2097-2140 | hqa_set_cfg_on_off | 配置开关 |
| 2142-2217 | hqa_get_freq_offset / hqa_get_freq_offset_c2 | 获取频率偏移 |
| 2219-2306 | hqa_dbdc_tx_tone | DBDC单音TX |
| 2308-2383 | hqa_dbdc_continuous_tx | DBDC连续TX |
| 2385-2425 | hqa_set_rx_filter_pkt_len | RX滤波包长设置 |
| 2427-2512 | hqa_get_tx_info / hqa_get_cfg_on_off | 获取TX信息/配置状态 |
| 2514-2627 | hqa_ca53_reg_read/write / hqa_get_tx_tone_pwr | CA53寄存器读写/TX单音功率 |
| 2629-2659 | **CMD_SET3** 注册表 | 22个命令，cmd_id起始0x1300 |
| 2661-2746 | hqa_get_thermal_val | 获取热敏值 |
| 2743-2746 | **CMD_SET4** 注册表 | 1个命令，cmd_id起始0x1400 |
| 2748-2819 | hqa_get_fw_info | 获取固件信息 |
| 2821-2991 | hqa_set_stbc / hqa_set_short_gi / hqa_set_tx_pe / hqa_set_fixed_payload | STBC/SGI/PE/载荷设置 |
| 2993-3062 | hqa_set_dpd / hqa_set_tssi_onoff | DPD/TSSI开关 |
| 3064-3261 | hqa_get_rx_statistics_all | 获取全部RX统计(含show_rx_statistics调用) |

---

## 二、调用链全追溯

### 2.1 CMD_SET0 命令注册表 (第888-909行)

```c
static struct hqa_cmd_entry CMD_SET0[] = {
    {0x0,  hqa_open_adapter,        "OpenAdapter"},
    {0x1,  hqa_close_adapter,       "CloseAdapter"},
    {0x2,  hqa_get_chip_info,       "GetChipInfo"},
    {0x3,  legacy_function,         "TODO"},
    {0x4,  legacy_function,         "TODO"},
    {0x6,  legacy_function,         "TODO"},
    {0x7,  legacy_function,         "TODO"},
    {0x8,  legacy_function,         "TODO"},
    {0xa,  legacy_function,         "TODO"},
    {0xb,  hqa_set_tx_path,        "SetTxPath"},
    {0xc,  hqa_set_rx_path,        "SetRxPath"},
    {0xd,  legacy_function,         "TODO"},
    {0xe,  legacy_function,         "TODO"},
    {0xf,  legacy_function,         "TODO"},
    {0x10, legacy_function,         "TODO"},
    {0x11, hqa_set_tx_power_ext,    "SetTxPwrExt"},
    {0x14, legacy_function,         "TODO"},
    {0x15, todo_function,           "TODO"},
    {0x18, legacy_function,         "TODO"},
};
```
- cmd_id 起始偏移: `0x1000`
- 有效实现: 7个 (0x0, 0x1, 0x2, 0xb, 0xc, 0x11 + hqa_get_test_engine/hqa_set_test_engine另有用途)
- Stub函数: 12个 (legacy_function/todo_function/deprecated_function)

### 2.2 调用链: hqa_open_adapter → hqa_serv_start

```
┌─ agent.c:521 hqa_serv_start()  [非static，外部入口]
│   521: ret = SERV_STATUS_SUCCESS
│   526: sys_ad_zero_mem(&hqa_cmd, sizeof(hqa_cmd))
│       └─ sys_adaption_logan.c:51 → memset()
│   528: sys_ad_alloc_mem(&hqa_cmd.hqa_frame_eth, sizeof(struct hqa_frame))
│       └─ sys_adaption_logan.c:35 → kmalloc(GFP_ATOMIC)
│         返回值: SERV_STATUS_SUCCESS / SERV_STATUS_OSAL_SYS_FAIL
│   530-534: 失败路径 → return ret (不释放任何内存——注意: 分配失败时直接返回)
│   536: sys_ad_zero_mem(hqa_cmd.hqa_frame_eth, sizeof(struct hqa_frame))
│       └─ memset()
│   538: ret = hqa_open_adapter(serv_test, &hqa_cmd)
│       ┌────────────────────────────────────────────┐
│       │ agent.c:485 hqa_open_adapter()              │
│       │   494: mt_serv_get_chip_info(serv_test, &chip_info)       │
│       │       └─ service_test.c:4286 → net_ad_get_chip_info()    │
│       │          → 有源码(glue层，待追踪)                       │
│       │   502: mt_serv_get_serv_test_by_band(&serv, band_idx)    │
│       │       └─ service_test.c:4324 → net_ad_multi_inf_get_pAd_by_Band()│
│       │          → net_ad_wrap_service() → 返回serv_test*       │
│       │   504-509: 失败路径 → ret=SERV_STATUS_SUCCESS(continue)  │
│       │   512: mt_serv_start(serv)                                │
│       │       └─ service_test.c:587 → test_op->op_start()        │
│       │          → 有源码(operations ops函数指针)               │
│       │   516: update_hqa_frame(hqa_frame_ctrl, 2, ret)           │
│       │       └─ agent.c:440 → sys_ad_move_mem()                 │
│       │          → SERV_OS_HTONS()                                │
│       └────────────────────────────────────────────┘
│   540: sys_ad_free_mem(hqa_cmd.hqa_frame_eth)
│       └─ sys_adaption_logan.c:45 → ASSERT() + kfree()
│   542: return ret
```

**关键变量**:
- `hqa_cmd.hqa_frame_eth` (第525行): 堆分配, sizeof=sizeof(struct hqa_frame)
- `chip_info.u1chip_band_num` (第495行): 芯片支持的band数量
- `band_idx` (第492行): 循环计数器，上限由chip_info决定

**异常路径**: 如果中间band的`mt_serv_get_serv_test_by_band`失败，跳过该band继续（第507-509行强制置SERV_STATUS_SUCCESS）。这意味着开适配器时某个band失败不会导致整体失败——这个行为是为qatool兼容。

**内存**:
- 第528行: alloc
- 第536行: zero
- 第540行: free
- 行号标记: 分配→使用→释放完整

---

### 2.3 调用链: hqa_close_adapter → hqa_serv_stop

```
┌─ agent.c:577 hqa_serv_stop()  [非static]
│   582-596: 同hqa_serv_start 分配/零化/释放hqa_frame
│   594: hqa_close_adapter(serv_test, &hqa_cmd)
│       ┌────────────────────────────────────────────┐
│       │ agent.c:545 hqa_close_adapter()             │
│       │   554: mt_serv_get_chip_info(serv_test, &chip_info)    │
│       │   559: mt_serv_get_serv_test_by_band(&serv, band_idx)  │
│       │   565: 失败路径 → ret=SERV_STATUS_SUCCESS, continue   │
│       │   568: mt_serv_stop(serv)                               │
│       │       └─ service_test.c:609 → (待追踪)                 │
│       │   572: update_hqa_frame(...)                            │
│       └────────────────────────────────────────────┘
```

与`hqa_open_adapter`相同的"跳过失败band"模式（第564-565行）。

---

### 2.4 调用链: hqa_set_tx_path (第629-704行)

```
┌─ agent.c:629 hqa_set_tx_path()
│   633: SERV_GET_PARAM(serv_test, ctrl_band_idx)  → 宏(service_test.h:24)
│   641: length = hqa_frame_ctrl->hqa_frame_eth->length
│   644: if (length >= 2) → 新格式(含band_idx)
│   │   649-654: get_param_and_shift_buf(TRUE, 4, &value, ...) × 2
│   │       └─ agent.c:219 → 解析 HQA 帧数据
│   │       → 字节序转换(SERV_OS_HTONL→ntohl)
│   │       → sys_ad_move_mem(memmove)
│   │       → 非HQA字符串(hqa_frame->type==0)直接memmove
│   │   657-661: TEST_ANT_USER_DEF位检测 → 天线选择修正
│   └─ else → 旧格式(2字节数据)
│   681: band_idx >= TEST_BAND_NUM → 错误返回
│   688: mt_serv_get_serv_test_by_band(&serv_test, band_idx)
│   696: CONFIG_SET_PARAM(serv_test, tx_ant, tx_ant)  → 宏
│   698: mt_serv_set_tx_path(serv_test)
│       └─ service_test.c:857 → test_op->op_set_tx_path()
│          → 有源码(LMAC/HAL层)
│   701: update_hqa_frame(hqa_frame_ctrl, 2, ret)
```

**错误路径**: 
- 第681-686行: band_idx越界，`SERV_STATUS_AGENT_INVALID_BANDIDX`
- 第689-693行: `mt_serv_get_serv_test_by_band`失败，返回其错误码

**与hqa_set_rx_path(第706-773行)完全对称**:
- 使用`rx_ant`而非`tx_ant`
- 相同的band_idx校验/查找/参数设置/回调模式

---

### 2.5 调用链: 寄存器I/O (第1348-1646行)

#### 2.5.1 hqa_mac_bbp_reg_read (第1348-1391行)

```
┌─ agent.c:1348 hqa_mac_bbp_reg_read()
│   1357: get_param_and_shift_buf(TRUE, 4, &cr_addr, hqa_frame_ctrl)
│   1360: test_regs->cr_num = 1
│   1363: sys_ad_alloc_mem(&test_regs->cr_val, sizeof(u_int32))
│       └─ 失败路径 → ret=SERV_STATUS_AGENT_INVALID_NULL_POINTER
│          1370: update_hqa_frame → return (内存泄露? 不, 因为cr_val==NULL)
│   1374: sys_ad_zero_mem(test_regs->cr_val, sizeof(u_int32))
│   1376: mt_serv_reg_eprm_operation(serv_test, SERV_TEST_REG_MAC_READ)
│       └─ service_test.c:2361 ↓
│          case SERV_TEST_REG_MAC_READ:
│              → net_ad_read_mac_bbp_reg(winfos, &regs)
│              → 有源码(RTMP_IO_READ32等)
│   1381: cr_val = SERV_OS_HTONL(*test_regs->cr_val)
│   1384: sys_ad_move_mem(data+2, &cr_val, 4)
│   1385: update_hqa_frame(hqa_frame_ctrl, 6, ret)
│   1388: sys_ad_free_mem(test_regs->cr_val)
```

**关键**:
- cr_val堆分配→使用→释放完整
- 响应格式: [status(2)] + [cr_val(4)] = 6字节

#### 2.5.2 hqa_mac_bbp_reg_write (第1393-1433行)

```
┌─ agent.c:1393 hqa_mac_bbp_reg_write()
│   1402: get_param(addr)
│   1404: get_param(val)
│   1408: alloc cr_val(4)
│   1419: memmove cr_val
│   1421: mt_serv_reg_eprm_operation(serv_test, SERV_TEST_REG_MAC_WRITE)
│       → service_test.c:2375 → net_ad_write_mac_bbp_reg() / ops->op_write_mac_bbp_reg()
│   1427: update_hqa_frame(2)
│   1430: free cr_val
```

#### 2.5.3 hqa_mac_bbp_reg_bulk_read (第1435-1499行)

```
┌─ agent.c:1435 hqa_mac_bbp_reg_bulk_read()
│   1445: get_param(cr_addr)
│   1447: get_param(cr_num)
│   1451: cr_total_len = cr_num << 2
│   1452: alloc cr_total_len  →  失败路径(1454-1462)
│   1463: zero cr_total_len
│   1465: cr_num > 371 → SERV_STATUS_AGENT_INVALID_LEN
│       （371*4=1484字节，防止过大内存操作）
│   1476: mt_serv_reg_eprm_operation(..., SERV_TEST_REG_MAC_READ_BULK)
│       → service_test.c:2387 → net_ad_read_bulk_mac_bbp_reg()
│       → 有源码
│   1483-1486: 逐元素字节序转换(HTONL)
│   1492: memmove(data+2, cr_val, cr_total_len)
│   1493: update_hqa_frame(2+cr_total_len, ret)
│   1496: free cr_val
```

**重要**: 第1465行hard limit `371`——若cr_num>371则在调用底层驱动前提前返回，避免驱动接口传入过大值。此值来源：371*4=1484 < 2048(SERV_IOCTLBUFF)-2。

#### 2.5.4 hqa_rf_reg_bulk_read (第1501-1571行)

```
┌─ agent.c:1501 hqa_rf_reg_bulk_read()
│   1511: get_param(wf_sel)
│   1513: get_param(cr_addr)
│   1515: get_param(cr_num)
│   1518: cr_num==0 || cr_num>1000 → INVALID_LEN
│   1530: cr_total_len = cr_num << 2
│   1532: 2+cr_total_len > sizeof(hqa_frame->data) → INVALID_LEN
│       (保护: 避免超过SERV_IOCTLBUFF=2048)
│   1543: alloc cr_val → 失败路径(1544-1553)
│   1556: mt_serv_reg_eprm_operation(..., SERV_TEST_REG_RF_READ_BULK)
│       → service_test.c:2394 → net_ad_read_bulk_rf_reg()
│       → 有源码
│   1559-1562: 逐元素HTONL
│   1564: memmove(data+2, cr_val, cr_total_len)
│   1565: update_hqa_frame(2+cr_total_len, ret)
│   1568: free cr_val
```

#### 2.5.5 hqa_rf_reg_bulk_write (第1573-1646行)

对称：额外在循环中逐个`get_param_and_shift_buf`读取写入值。

**关键**: 第1604行再次检查`2+cr_total_len > sizeof(data)`以防缓冲区溢出。

---

### 2.6 调用链: EEPROM操作 (第1648-1939行)

#### 2.6.1 hqa_read_eeprom (第1648-1690行)

```
┌─ agent.c:1648 hqa_read_eeprom()
│   1657: get_param(offset)
│   1661: alloc test_eprms->value (sizeof(u_int16))
│   1672: zero
│   1674: mt_serv_reg_eprm_operation(serv_test, SERV_TEST_EEPROM_READ)
│       → service_test.c:2409 → (待追踪)
│   1680: value = HTONS(*test_eprms->value)
│   1683: memmove(data+2, &value, 2)
│   1684: update_hqa_frame(4, ret)
│   1687: free → return
```

#### 2.6.2 hqa_write_bulk_eeprom (第1843-1889行) — 注意：此函数签名为(data)而非(hqa_frame_ctrl)

```c
static s_int32 hqa_write_bulk_eeprom(
    struct service_test *serv_test, u_char *data)
```
- 直接传递数据指针
- 第1858-1862行: alloc失败 → goto err_out (不update_hqa_frame)
- 第1882-1886行: err_out释放value
- 调用者(hqa_write_bulk_eeprom_v1/v2)负责update_hqa_frame

#### 2.6.3 memcpy_eeprom (第1735-1753行)

```
┌─ agent.c:1735 memcpy_eeprom()
│   自定义函数，不是标准memcpy
│   按u_short逐元素复制+SERV_OS_NTOHS网络序转主机序
│   处理奇数长度情况
```

---

### 2.7 调用链: efuse操作 (第1941-2029行)

#### hqa_check_efuse_mode (第1941-1964行)
```
┌─ agent.c:1941 hqa_check_efuse_mode()
│   1949: WINFO_GET_PARAM(serv_test, use_efuse) → 宏
│   1954: efuse_mode = HTONL(efuse_mode)
│   1960: memmove(data+2, &efuse_mode, 4)
│   1961: update_hqa_frame(6, ret)
│   注意: 此函数不调用任何mt_serv函数——纯本地查询
```

#### hqa_get_free_efuse_block (第1966-2029行)
```
┌─ agent.c:1966 hqa_get_free_efuse_block()
│   1976: get_param(version)
│   1979: get_param(die_index)
│   1985: EEPROM_SET_PARAM(serv_test, efuse_free_block, die_index)
│   1987: mt_serv_reg_eprm_operation(EepromGetFreeEfuseBlock)
│       → service_test.c:2435 → net_ad_get_free_efuse_block()
│       → 有源码
│   1997-2026: format_ver==2 与 其他格式的分支
│       v2: 返回total_bank + n×12字节(每bank: free_block, total_block, efuse_num)
│       其他: 返回free_block(4字节)
```

**条件编译分支**:
- CMD_SET1第0xf: `#ifdef SEC_EFUSE_FILE_SUPPORT` → 启用`hqa_set_sec_efuse_content`
  - 此函数只有CMD_SET1表项，函数体**未在agent.c内定义**
  - 搜索确认函数体不在ate/wlan_service目录——见汇总4

---

### 2.8 调用链: DBDC TX (第2219-2383行)

#### hqa_dbdc_tx_tone (第2219-2306行)

```
┌─ agent.c:2219 hqa_dbdc_tx_tone()
│   2225: memset(&param, 0, sizeof(param))
│   2229-2248: 10次get_param_and_shift_buf
│       band_idx, tx_tone_en, ant_idx, tone_type, tone_freq,
│       dc_offset_I, dc_offset_Q, band, rf_pwr, digi_pwr
│   2250-2254: band_idx校验
│   2256: mt_serv_get_serv_test_by_band()
│   2264-2281: 10次CONFIG_SET_PARAM
│   2283: mt_serv_dbdc_tx_tone(serv_test)
│       → 有源码(ops函数指针)
│   2284: 失败→goto error
│   2287: mt_serv_dbdc_tx_tone_pwr(serv_test)
│       → 有源码
│   2289: error标签 → 记录日志 → update_hqa_frame(2)
```

**返回值未检查**: 第2287行`mt_serv_dbdc_tx_tone_pwr`的返回值未检查，即使功率设置失败也返回前一调用的ret。见汇总6。

#### hqa_dbdc_continuous_tx (第2308-2383行)

```
┌─ agent.c:2308 hqa_dbdc_continuous_tx()
│   2314: memset(&param, 0, sizeof(param))
│   2317-2334: 8次get_param_and_shift_buf
│   2336-2340: band_idx校验
│   2342: mt_serv_get_serv_test_by_band()
│   2350-2365: 8次CONFIG_SET_PARAM
│   2367: mt_serv_dbdc_continuous_tx(serv_test)
│       → 有源码
│   2380: update_hqa_frame(2)
```

---

### 2.9 调用链: 热敏 (第2661-2741行)

#### hqa_get_thermal_val (第2661-2741行)

**较复杂的内存管理函数**:

```
┌─ agent.c:2661 hqa_get_thermal_val()
│   2676: get_param(sensorType)
│   2678: get_param(band_idx)
│   2681: ddie_num = chip_cap.ddie_lvts_num
│   2683: alloc pu4SensorResult (1 + sizeof(get_temp_adc) * ddie_num)
│   2686-2690: 失败→goto err0(update_hqa_frame(length=0, ret))
│       ↑ 注意：此时length=0，update_hqa_frame会写0长度
│   2692: mt_serv_get_thermal_val(serv, sensorType, band_idx, pu4SensorResult)
│   2694-2698: 失败→goto err1(释放后update)
│   2700: sensorCount = *pu4SensorResult
│   2705: temp_adc = (struct get_temp_adc *)(pu4SensorResult + 1)
│   2713-2718: sensorCount > ddie_num → INVALID_PARAM → goto err1
│   2720-2733: 循环逐元素复制adc+temp到响应缓冲区
│   2735-2737: err1释放pu4SensorResult
│   2739: update_hqa_frame(length, ret)
```

**两个错误退出标签**:
- `err0` (第2738行): 不释放直接update（因为alloc失败时pu4SensorResult==NULL）
- `err1` (第2735行): 先释放再update

---

### 2.10 调用链: RX统计 (第3064-3261行)

#### hqa_get_rx_statistics_all (第3064-3261行)

```
┌─ agent.c:3064 hqa_get_rx_statistics_all()
│   3094: get_param(type_mask)
│   3096: get_param(band_idx)
│   3099-3103: band_idx校验
│   3105: mt_serv_get_serv_test_by_band()
│   3115-3120: band_idx>=3 → 额外校验
│   3123-3124: type_mask BIT(8) → need_show=1
│   3126-3134: mt_serv_get_wf_path_comb() → 失败→goto error2
│   3146-3160: 构造st_form结构(item_mask, blk_cnt)
│   3170: alloc rx_stat (sizeof test_rx_stat_u)
│   3172-3173: 失败→goto error1
│   3175-3236: 遍历4种type(SERV_RX_STAT_TYPE_NUM=4)
│       → 对每种type下每个block:
│          mt_serv_get_rx_stat(serv_test, band_idx, blk_idx, type_idx, rx_stat)
│          → 有源码
│          → 复制数据并字节序转换
│   3239: free rx_stat
│   3242-3246: 填充type_num → update_hqa_frame
│   返回
│
│   3250-3254: error1 → update_hqa_frame(2, ret) → return
│   3256-3261: error2 → update_hqa_frame(2, ret) → return
```

**关键**:
- 响应格式: [type_num(4)] + [type×N块] 每个块包含: type(4)+version(4)+item_mask(4)+length(4)+data(var)
- 每次迭代调用`show_rx_statistics(type_idx, blk_idx, rx_stat)` (第3217行, 仅need_show时)
- 两次错误退出标签:`error1`(内存分配失败)和`error2`(band索引无效)

---

### 2.11 辅助函数调用链

#### get_param_and_shift_buf (第219-335行)

```
入口: get_param_and_shift_buf(convert, size, out, hqa_frame)
│
├─ [NULL检查] 第230-240行: hqa_frame或out为NULL → 返回错误
│
├─ [HQA类型1-字符串模式] type==1 (第242-293行)
│   │ 242: state.ptr = hqa_frame->hqa_frame_string + pars_idx
│   │ 250: agent_cfg_find_next_token(&state)
│   │   └─ 解析字符串, 返回EOF/NEWLINE/TEXT
│   │ 259: size==SERV_MAC_ADDR_LEN(6) → sscanf MAC地址
│   │ 278-286: 按size调用kstrtou32/u16/u8
│   │ 293: pars_idx偏移更新
│
├─ [HQA类型0-二进制模式] (第295-297行)
│   │ sys_ad_move_mem(out, data[pars_idx], size)
│   │ pars_idx += size
│
├─ [不转换或字符串模式] 第299-303行: 直接返回SUCCESS
│
└─ [转换路径] 第305-334行
    │ 305-330: 按size执行SERV_OS_NTOHL/NTOHS
    │ 无转换操作: u_int8直接返回
    │ 不支持size: 返回NOT_SUPPORTED
```

**关键变量**: `hqa_frame->pars_idx` — 解析位置游标，在函数中递增
**异常路径**: 字符串sscanf失败(第269行)→ `SERV_STATUS_AGENT_INVALID_PARAM`; 不支持size→ `NOT_SUPPORTED`

#### set_param_and_shift_buf (第178-217行)

```
入口: set_param_and_shift_buf(convert, size, in, &out)
│
├─ NULL检查: out或in为NULL → 返回错误
├─ [转换] convert==TRUE:
│   size==4 → SERV_OS_HTONL
│   size==2 → SERV_OS_HTONS
│   其他 → 返回NOT_SUPPORTED
└─ sys_ad_move_mem(*out, in, size); *out += size
```

#### update_hqa_frame (第440-451行)

```
入口: update_hqa_frame(hqa_frame_ctrl, length, status)
│ type==0:
│   hqa_frame_eth->length = HTONS(length)
│   status = HTONS(status)
│ type!=0: length直接赋值
│ sys_ad_move_mem(data, &status, 2)
```

---

## 三、条件编译全分支标注

### 3.1 CMD_SET1 条件编译

**文件**: `agent.c:1216-1218`
```c
#ifdef SEC_EFUSE_FILE_SUPPORT
    {0xf,  hqa_set_sec_efuse_content, "SetSecEfuseContent"},
#endif
```

- **条件**: `SEC_EFUSE_FILE_SUPPORT` 宏定义
- **当前状态**: 未在ate目录下找到该宏定义——**不编译**
- **函数体**: `hqa_set_sec_efuse_content` 未在agent.c中定义，也未在ate/wlan_service其他文件中定义(仅agent.c:1217有引用)。如果启用此条件，将导致链接错误——除非在闭源部分实现。
- **影响**: CMD_SET1第0xf在默认编译下为空

### 3.2 TXBF_SUPPORT 条件编译

**文件**: `agent.h:425-446`
```c
#ifdef TXBF_SUPPORT
    s_int32 mt_agent_set_txbf_dut_init_proc(...);
    // ... 12个函数声明
#endif
```

- 段1范围内未直接使用TXBF函数的调用——这些函数在agent.c更后面(段2+)实现
- 段1的`hqa_get_rx_statistics_all`等不涉及TXBF

### 3.3 CFG_BIG_ENDIAN 条件编译

**文件**: `net_adaption.h:601-625`
```c
#ifdef CFG_BIG_ENDIAN
    union _test_eeprom_antenna { ... };
#else
    union _test_eeprom_antenna { ... };
#endif
```

- 段1未直接使用此联合体

### 3.4 DBG_ENHANCE 条件（MTWF_DBG宏）

**文件**: `debug.h:412-426`
```c
#ifdef DBG_ENHANCE
    #define MTWF_DBG(...) → mtwf_dbg_prt(...)
#else
    #define MTWF_DBG(...) → MTWF_PRINT(...) // printk
#endif
```

- `mtwf_dbg_prt` → 有源码函数，仅在DBG_ENHANCE下编译
- 无DBG_ENHANCE时退化到`printk`
- 两种路径最终都受`DebugCategory`和`DebugSubCategory`全局变量控制——会抑制打印

### 3.5 DOT11_HE_AX 条件编译

**文件**: `net_adaption.h:161-165`
```c
#if defined(DOT11_HE_AX)
    #define MAX_MULTI_TX_STA 16
#else
    #define MAX_MULTI_TX_STA 2
#endif
```
- 段1未直接使用此宏

### 3.6 engine_offload 运行时分支

**文件**: `service_test.c:2376-2384`
```c
if (!serv_test->engine_offload)
    ret = net_ad_write_mac_bbp_reg(...);  // 非offload路径
else
    ret = ops->op_write_mac_bbp_reg(...); // offload路径(ops函数指针)
```
- 运行时分支，在`mt_serv_reg_eprm_operation`中
- `SERV_TEST_REG_MAC_WRITE`和`SERV_TEST_REG_MAC_READ_BULK`有此分支

---

## 四、宏/ops/函数指针定义点

### 4.1 宏定义

| 宏名 | 文件 | 行号 | 展开 |
|-----|------|------|------|
| `SERV_GET_PARAM` | service_test.h | 24-25 | `_struct->_member` |
| `SERV_SET_PARAM` | service_test.h | 28-29 | `_struct->_member = _val` |
| `CONFIG_GET_PARAM` | service_test.h | 40-41 | `_struct->test_config._member` |
| `CONFIG_SET_PARAM` | service_test.h | 44-45 | `_struct->test_config._member = _val` |
| `WINFO_GET_PARAM` | service_test.h | 30-31 | `_struct->test_winfo->_member` |
| `EEPROM_GET_PARAM` | service_test.h | 51-52 | `_struct->test_eprm._member` |
| `EEPROM_SET_PARAM` | service_test.h | 53-54 | `_struct->test_eprm._member = _val` |
| `SERV_OS_HTONL` | sys_adaption.h | 323 | `htonl(_val)` |
| `SERV_OS_HTONS` | sys_adaption.h | 321 | `htons(_val)` |
| `SERV_OS_NTOHL` | sys_adaption.h | 322 | `ntohl(_val)` |
| `SERV_OS_NTOHS` | sys_adaption.h | 320 | `ntohs(_val)` |
| `AGENT_STATE_EOF/TEXT/NEWLINE` | agent.h | 52-54 | `0/1/2` |
| `SERV_STATUS_AGENT_*` | sys_adaption.h | 106-116 | 错误码0x0100-0x0105 |
| `TEST_ANT_USER_DEF` | agent.h | 41 | `0x80000000` |
| `SERV_MAC_ADDR_LEN` | agent.h | 39 | `6` |
| `MTWF_DBG` | debug.h | 413/420/437 | 条件打印宏 |

### 4.2 函数指针(ops)结构

**定义**: `service_test.h:177` — `struct test_operation *test_op`
**类型**: `struct test_operation`（定义于`operation.h`的关联头文件中）

段1中通过service_test间接调用的ops函数指针:

| 调用点 | ops函数 | 调用位置 |
|-------|---------|---------|
| mt_serv_start (service_test.c:587) | `ops->op_start` | service_test.c:601 |
| mt_serv_stop (service_test.c:609) | `ops->op_stop` | service_test.c:623 |
| mt_serv_set_tx_path (service_test.c:857) | `ops->op_set_tx_path` | service_test.c:871 |
| mt_serv_set_rx_path (service_test.c:877) | `ops->op_set_rx_path` | service_test.c:891 |
| mt_serv_dbdc_tx_tone | `ops->op_dbdc_tx_tone` | 待查 |
| mt_serv_dbdc_continuous_tx | `ops->op_dbdc_continuous_tx` | 待查 |
| mt_serv_reg_eprm_operation | `ops->op_write_mac_bbp_reg`等 | 分支路径 |

**ops注册边界**: `test_operation`结构体的实现和注册在闭源glue层。这是ATE层与HAL/驱动层的**关键边界**。

---

## 五、有源码标记

### 5.1 EXPORT_SYMBOL 边界

ate/wlan_service **不包含** EXPORT_SYMBOL。这意味着atoe/wlan_service的所有函数都是内部Module使用的，对外不导出符号。

### 5.2 关键有源码点

| 边界函数 | 所在文件 | 声明位置 | 实现位置 |
|---------|---------|---------|---------|
| `MtCmdSetTestEngine` | (有源码) | mt_cmd.h:9013 | 未找到源码→闭源二进制 |
| `MtCmdGetTestEngine` | (有源码) | mt_cmd.h:9014 | 同上 |
| `mtwf_dbg_prt` | (有源码) | debug.h:413调用 | 未找到源码 |
| `net_ad_*` 底层实现 | (有源码) | operation.h | glue层调用驱动API |
| `ops->op_*` 全表 | (有源码) | test_op指针 | 驱动初始化时注册 |
| `GET_PAD_FROM_NET_DEV` | (有源码) | 驱动头文件 | 底层驱动宏 |
| `dev_kfree_skb_any` | Linux内核 | Linux API | 内核导出 |
| `kstrtou32/u16/u8` | Linux内核 | Linux API | 内核导出 |

### 5.3 调用链闭源深度

以最简单的`hqa_mac_bbp_reg_read`为例：
```
agent.c:hqa_mac_bbp_reg_read
  → service_test.c:mt_serv_reg_eprm_operation(REG_MAC_READ)
    → service_test.c:->net_ad_read_mac_bbp_reg(winfos, &regs)
      → net_adaption_logan.c:net_ad_read_mac_bbp_reg  ← 边界(源代码缺失)
        → ? (推测: MT7990/MT7988 IO读写,底层使用RTMP_IO_READ32)
          → 最终调用: ioread32 / MTK专用IO函数
```

**注意**: `net_adaption_logan.c`中`net_ad_read_mac_bbp_reg`函数不在已读取的源码范围内。从service_test.c:2371的调用看，它接受winfos和test_register指针。

---

## 六、错误路径汇总

### 6.1 返回值未检查位置

| 行号 | 函数调用 | 位置 |
|-----|---------|------|
| 2287 | `mt_serv_dbdc_tx_tone_pwr` | hqa_dbdc_tx_tone — 功率设置失败被忽略 |
| 2439 | `mt_serv_get_tx_info` | hqa_get_tx_info — 返回值未检查 |
| 2441 | `mt_serv_get_chip_info` | hqa_get_tx_info — 返回值未检查 |
| 2448 | `mt_serv_get_serv_test_by_band` | hqa_get_tx_info — 返回值检查后未传播错误(第2448行检查但不处理) |
| 851 | `net_ad_get` | hqa_get_test_engine — 返回值传递给update_hqa_frame，但调用者继续执行 |
| 878 | `net_ad_set` | hqa_set_test_engine — 返回值完全未用 |
| 1135 | `mt_serv_set_low_power` | hqa_low_power — 返回值传递给update_hqa_frame |
| 1151 | `mt_serv_get_antswap_capability` | hqa_get_antswap_capability — 返回值传递给update_hqa_frame |

### 6.2 静默错误位置

| 行号 | 场景 | 说明 |
|-----|------|------|
| 507-509 | `hqa_open_adapter`中`mt_serv_get_serv_test_by_band`失败 | ret被强制置SERV_STATUS_SUCCESS并continue——错误被抹除 |
| 564-566 | `hqa_close_adapter`同上 | 同模式——错误被抹除 |
| 2496 | `hqa_get_cfg_on_off`中`mt_serv_get_serv_test_by_band`失败 | ret = SERV_STATUS_SUCCESS 后goto err |

---

## 七、汇总8项

### 1. 调用链总条数

段1共识别 **22条主要调用链**：
1. agent_trtok (局部工具函数)
2. agent_cfg_find_next_token (配置解析状态机)
3. set_param_and_shift_buf (参数写入+转换)
4. get_param_and_shift_buf (参数读取+字符串+HQA帧解析)
5. show_rx_statistics (RX统计显示，4种类型)
6. update_hqa_frame (响应帧更新)
7. hqa_open_adapter → hqa_serv_start
8. hqa_close_adapter → hqa_serv_stop
9. hqa_get_chip_info
10. hqa_set_tx_path / hqa_set_rx_path
11. hqa_set_tx_power_ext / hqa_get_tx_power
12. hqa_get_test_engine / hqa_set_test_engine
13. hqa_set_preamble / hqa_set_rate / hqa_set_nss
14. hqa_set_system_bw / hqa_set_per_pkt_bw
15. hqa_set_freq_offset / hqa_set_freq_offset_c2
16. hqa_low_power / hqa_get_antswap_capability / hqa_set_antswap / hqa_set_eeprom_to_fw
17. hqa_mac_bbp_reg_read/write/bulk_read / hqa_rf_reg_bulk_read/write (5条)
18. hqa_read_eeprom / hqa_write_eeprom / hqa_read_bulk_eeprom / hqa_write_bulk_eeprom (5条)
19. hqa_check_efuse_mode / hqa_get_free_efuse_block
20. hqa_dbdc_tx_tone / hqa_dbdc_continuous_tx
21. hqa_set_rx_filter_pkt_len / hqa_get_tx_info / hqa_get_cfg_on_off
22. hqa_get_rx_statistics_all (含show_rx_statistics调用)

### 2. 涉及文件清单

| 文件路径 | 角色 |
|---------|------|
| `ate/wlan_service/agent/agent.c` | 主分析对象 |
| `ate/wlan_service/include/agent.h` | 头文件：结构体、宏、函数声明 |
| `ate/wlan_service/service/include/service_test.h` | 宏定义(CONFIG_SET_PARAM等)、函数声明 |
| `ate/wlan_service/glue/hal/include/operation.h` | ops函数声明、RF_AT_FUNCID枚举 |
| `ate/wlan_service/glue/hal/include/test_mac.h` | 测试MAC层函数声明 |
| `ate/wlan_service/glue/osal/include/sys_adaption.h` | 基本类型、内存函数声明、状态码 |
| `ate/wlan_service/glue/osal/include/net_adaption.h` | 网络适配常量、结构体 |
| `ate/wlan_service/glue/osal/logan/sys_adaption_logan.c` | sys_ad_*族函数实现(kmalloc/memset/memmove) |
| `ate/wlan_service/glue/osal/logan/net_adaption_logan.c` | net_ad_*族函数(含net_ad_set/get) |
| `ate/wlan_service/service/service_test.c` | mt_serv_*族函数实现(ops调度层) |
| `include/common/debug.h` | MTWF_DBG宏定义 |

### 3. 有条件声明无定义的函数

| 函数名 | 声明位置 | 定义 | 说明 |
|-------|---------|------|------|
| `hqa_set_sec_efuse_content` | agent.c:1217 (CMD_SET1表项) | **无** | 仅在`SEC_EFUSE_FILE_SUPPORT`下启用，函数体未实现 |
| `mtwf_dbg_prt` | debug.h:413 (被MTWF_DBG调用) | 未找到源码 | `DBG_ENHANCE`路径，有源码实现 |

### 4. 条件编译宏位置汇总

| 宏 | 文件 | 行号 | 影响范围 |
|----|------|------|---------|
| `SEC_EFUSE_FILE_SUPPORT` | agent.c | 1216-1218 | 控制CMD_SET1第0xf |
| `TXBF_SUPPORT` | agent.h | 425-446 | 12个函数声明(段1未直接使用) |
| `CFG_BIG_ENDIAN` | net_adaption.h | 601-625 | eeprom_antenna联合体位域 |
| `DBG_ENHANCE` | debug.h | 412-426 | MTWF_DBG实现路径 |
| `DOT11_HE_AX` | net_adaption.h | 161-165 | MAX_MULTI_TX_STA |
| `WHNAT_SUPPORT` | net_adaption_logan.c | 455 | WHNAT路径(段1外使用) |

### 5. 函数指针注册和调用位置

| 操作 | 注册(初始化)位置 | 调用位置(段1) |
|------|----------------|--------------|
| `ops->op_start` | 闭源(驱动初始化) | service_test.c:601 (被mt_serv_start调用) |
| `ops->op_stop` | 有源码 | service_test.c:623 (被mt_serv_stop调用) |
| `ops->op_set_tx_path` | 有源码 | service_test.c:871 |
| `ops->op_set_rx_path` | 有源码 | service_test.c:891 |
| `ops->op_write_mac_bbp_reg` | 有源码 | service_test.c:2382 (engine_offload分支) |
| `ops->op_dbdc_tx_tone` | 有源码 | service_test.c (待确认行号) |
| `ops->op_dbdc_continuous_tx` | 有源码 | service_test.c (待确认行号) |
| `ops->op_get_rx_sw_count` | 有源码 | service_test.c:4311 |

### 6. 返回值未检查位置

已在上方"错误路径汇总"中列出。关键位置：
- `hqa_dbdc_tx_tone`第2287行: `mt_serv_dbdc_tx_tone_pwr`返回值未检查
- `hqa_get_tx_info`第2439/2441行: `mt_serv_get_tx_info`和`mt_serv_get_chip_info`返回值未检查
- `hqa_set_test_engine`第878行: `net_ad_set`返回值未检查

### 7. 静默错误位置

| 行号 | 函数 | 说明 |
|-----|------|------|
| 509 | hqa_open_adapter | band失败→继续循环(为qatool兼容) |
| 566 | hqa_close_adapter | band失败→继续循环(同上) |
| 2496 | hqa_get_cfg_on_off | get_serv_test_by_band失败→SERV_STATUS_SUCCESS强制跳转 |

### 8. 涉及的其他模块

| 模块 | 涉及组件 | 边界类型 |
|------|---------|---------|
| Linux内核 | `kmalloc/kfree/memset/memmove/printk/sscanf/kstrtou32/dev_kfree_skb_any/ntohs/ntohl/htonl/htons` | 系统调用 |
| 驱动HAL层 | `ops->op_*` 函数指针表 | 抽象边界(函数指针) |
| 驱动MCU层 | `MtCmdSetTestEngine / MtCmdGetTestEngine` | 有源码边界（走 AndesSendCmdMsg） |
| 协议层 | `net_ad_* / GET_PAD_FROM_NET_DEV` | 闭源(未提供实现) |
| debug子系统 | `mtwf_dbg_prt / DebugCategory / DebugSubCategory` | 闭源(仅在DBG_ENHANCE) |

---

## 八、架构图（文本）

```
┌─────────────────────────────────────────────────────────────────────┐
│  agent.c 段1 (本追溯范围)                                            │
│  CMD_SET0~4 命令表 → hqa_* 处理函数                                   │
│      ↓ 调用 mt_serv_* 接口                                           │
├─────────────────────────────────────────────────────────────────────┤
│  service/service_test.c                                              │
│  mt_serv_* 适配层：参数检查 + ops函数指针调用                           │
│  mt_serv_reg_eprm_operation 含 engine_offload 运行时分支               │
│      ↓ 调用 net_ad_* 或 ops->op_*                                    │
├─────────────────────────────────────────────────────────────────────┤
│  glue/osal/logan/ (OS适配层)                                         │
│  sys_adaption_logan.c: kmalloc/kfree/memset/memmove (开源)            │
│  net_adaption_logan.c: net_ad_set/get → MtCmdSetTestEngine (有源码)   │
│      ↓ 调用 MtCmd* / 驱动内部API                                     │
├─────────────────────────────────────────────────────────────────────┤
│  有源码边界（走 AndesSendCmdMsg） ★★★                                                  │
│  - MtCmdSetTestEngine / MtCmdGetTestEngine                          │
│  - ops->op_* 全表实现和注册                                          │
│  - net_ad_read_mac_bbp_reg 等底层IO                                 │
│  - mtwf_dbg_prt 调试打印                                            │
│  - GET_PAD_FROM_NET_DEV / RTMP_IO_READ32 等底层宏                    │
└─────────────────────────────────────────────────────────────────────┘
```

---

## 九、待补充（本次段1未覆盖）

以下内容在agent.c第3262行之后（段2+），需要后续追溯：
- `hqa_start_tx` / `hqa_stop_tx` / `hqa_start_rx` / `hqa_stop_rx`
- `hqa_set_channel` / `hqa_set_tx_content` / `hqa_submit_tx`
- TXBF相关函数（条件编译TXBF_SUPPORT）
- CLI处理和相关回调注册
- `mt_agent_hqa_cmd_handler` 主入口调度函数
- agent_cli 动作/显示/设置处理器表
- DPD、CAL、ICAP、RDD 等复杂功能
