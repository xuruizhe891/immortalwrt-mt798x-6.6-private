# ap_muru.c 段1（1-3216行）全链追溯报告

## 基本信息

- **文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_muru.c`
- **段1范围**: 第1行～第3216行（共6443行）
- **编译守卫**: `#ifdef CFG_SUPPORT_FALCON_MURU`（第19行）
- **唯一包含头文件**: `#include "rt_config.h"`（第18行）→ 展开后引入所有MTK WiFi框架头文件
- **前向声明**: `static VOID muruEventDispatcher(...)`（第64行）
- **输出时间**: 2026-07-11

---

## 第1次进度报告（读完300行）

**已读范围**: 1-300行

**函数名/定义/结构**: 读完以下函数和定义：
- `SetMuruHeSndCtrl`（第76行）— IOCTL：设置HE Sounding控制参数
- `SetMuruBsrpCtrl`（第171行）— IOCTL：设置BSRP控制参数
- `SetMuruGlobalProtSecCtrl`（第289行）开始

**关键变量/类型**:
- `MURU_PLAT_PERF_LVL_0/1/2`（第22-24行）— 平台性能级别枚举
- `_MURU_MDVT_PARAM_INFO_T`（第27行）— MDVT调试参数表项
- `arMuruMdvtParamUpdateTbl[]`（第38行）— MDVT参数名映射表
- `u4MuruMdvtParamUpdateTblSize`（第62行）

**条件编译宏已出现**:
- `CFG_SUPPORT_FALCON_MURU`（第19行）— 条件为真时编译整个文件；假分支：跳过整个文件
- `CFG_MUMIMO_PLATFORM_PERFORMANCE_LEVEL`（第32行）— 如果定义则用其值；否则用默认值`MURU_PLAT_PERF_LVL_2`
- `CFG_BIG_ENDIAN`（第110/122/150行）— 大端时执行字节序转换

**调用函数追溯（1200行后统一汇总）**

---

## 第2次进度报告（读完600行）

**已读范围**: 300-600行

**函数名**: 
- `SetMuruGlobalProtSecCtrl`（第289行）完成 → IOCTL：全局保护段控制（解析exp/txop/pdc/prot等12个参数）
- `SetMuruTxDataSecCtrl`（第409行）— IOCTL：TX数据段控制
- `SetMuruTrigDataSecCtrl`（第471行）— IOCTL：TRIG数据段控制
- `SetMuruArbOpMode`（第541行）— IOCTL：ARB操作模式（调用 `wifi_test_muru_set_arb_op_mode`）
- `SetMuruAlgoDbgCtrl`（第566行）— IOCTL：算法调试控制
- `MtCmdCr4QoSSet`（第638行）— `#ifdef DABS_QOS` 编译，CR4 QoS设置命令
- `SendQoSCmd`（第678行）— `#ifdef DABS_QOS`，发送QoS命令

**模式识别**: 除`SetMuruArbOpMode`和`SetMuruData`外，所有SetMuru*函数使用相同的Andes消息传递模式：
1. `strsep`解析参数
2. `AndesAllocCmdMsg`分配消息
3. `SET_CMD_ATTR_*`宏设置属性（目标=N9，类型=EXT_CID，扩展类型=EXT_CMD_ID_MURU_CTRL）
4. `AndesInitCmdMsg`初始化
5. `AndesAppendCmdMsg`追加cmd+param
6. `AndesSendCmdMsg`发送

**跳出点**: `wifi_test_muru_set_arb_op_mode` — 定义在段2第5541行（段内调用）

---

## 第3次进度报告（读完900行）

**已读范围**: 600-900行

**函数名**:
- `SetMuruAlgoDbgCtrl`（第566行）完成
- `MtCmdCr4QoSSet`（第638行）完成
- `SendQoSCmd`（第678行）完成（`#ifdef DABS_QOS`）
- `SetMuruQoSCfg`（第754行）完成（`#ifdef DABS_QOS`）
- `SetMuruSuTx`（第806行）— IOCTL：强制SU TX
- `SetMuruTxcTxStats`（第859行）— IOCTL：TX命令TX统计使能
- `SetMuru20MDynAlgo`（第909行）
- `SetMuruProtFrameThr`（第962行）

**新出现的条件编译宏**:
- `DABS_QOS`（第636行）— 控制MtCmdCr4QoSSet/SendQoSCmd/SetMuruQoSCfg
- `WIFI_UNIFIED_COMMAND`（多处）— 如果定义，则跳转到`UniCmdMuruParameterSet/Get`统一命令路径

**关键调用追踪:**
- `chip_cmd_tx(pAd, msg)`（第673行）— `MtCmdCr4QoSSet`中发送到CR4的路径
  - 声明: `include/hw_ctrl/cmm_chip.h:1586`
  - 定义: 在`package/mtk/drivers/...`中 — `EXPORT_SYMBOL`边界（芯片级实现）
- `UniCmdMuruParameterSet` — 声名在 `include/hw_ctrl/cmm_fw_uni_cmd.h:9085`，统一命令路径
- `UniCmdSetSdo` — 声名在 `include/hw_ctrl/cmm_fw_uni_cmd.h:10007`，SDO模式命令路径

---

## 第4次进度报告（读完1200行）

**已读范围**: 900-1200行

**函数名（续）**:
- `SetMuruProtFrameThr`（第962行）完成
- `SetMuruPlatformTypeProc`（第1019行）— 无参数，发送平台类型到FW
- `SetMuruStatisticConfig`（第1060行）— 统计配置（支持MODE_A/B/C）
- `SetMuruTxopOnOff`（第1145行）
- `SetMuruUlOnOff`（第1199行）开始

**条件编译宏**:
- `MODE_A/B/C/DISABLE`（枚举在mt_cmd.h:8907-8912）— 统计模式定义

**关键发现**: `SetMuruPlatformTypeProc`使用`CFG_MURU_PLAT_PERF_LVL`宏（第1035行），如果`CFG_MUMIMO_PLATFORM_PERFORMANCE_LEVEL`未定义则默认为`MURU_PLAT_PERF_LVL_2`

---

## 第5次进度报告（读完1500行）

**已读范围**: 1200-1500行

**函数名**:
- `SetMuruUlOnOff`（第1199行）完成
- `SetMuruTypeSelect`（第1266行）— MU类型选择
- `set_muru_cert_bsrp_per_txop`（第1314行）— 每个TXOP的BSRP（非IOCTL，被其他函数调用）
- `set_muru_ignore_nav`（第1354行）— 忽略NAV（非IOCTL）
- `set_muru_cert_send_frame_ctrl`（第1393行）— 发送帧控制（非IOCTL）
- `SetMuruDbdcEnCtrlWorkaround`（第1448行）— DBDC使能控制workaround
- `ShowMuruHeSndCtrl`（第1494行）— 查询并显示HE SND控制参数
- `ShowMuruBsrpCtrl`（第1548行）开始

**模式对比**: ShowMuru*函数与SetMuru*函数的差异：
- ShowMuru: `INIT_CMD_QUERY_AND_WAIT_RSP` 控制标志（有响应等待）
- ShowMuru: 设置了`RSP_EXPECT_SIZE`, `RSP_WB_BUF_IN_CALBK`, `RSP_HANDLER=muruEventDispatcher`
- SetMuru: `INIT_CMD_SET_AND_RETRY` 控制标志（无响应等待）
- SetMuru: `RSP_EXPECT_SIZE=0`, `RSP_WB_BUF_IN_CALBK=NULL`, `RSP_HANDLER=NULL`

**事件分发路径**: ShowMuru → AndesSendCmdMsg → FW处理 → 响应事件 → muruEventDispatcher → 对应handler

---

## 第6次进度报告（读完1800行）

**已读范围**: 1500-1800行

**函数名**:
- `ShowMuruBsrpCtrl`（第1548行）完成
- `ShowMuruGlobalProtSecCtrl`（第1603行）
- `ShowMuruTxDataSecCtrl`（第1654行）
- `ShowMuruTxcTxStats`（第1705行）— 带`WIFI_UNIFIED_COMMAND`分支（UniCmdMuruParameterGet路径）
- `ShowMuruTrigDataSecCtrl`（第1757行）

**事件结构类型**（全部在`include/ap/ap_muru.h`中定义）:
- `EVENT_SHOW_MURU_HESND_CTRL`（第373行）
- `EVENT_SHOW_MURU_BSRP_CTRL`（第390行）
- `EVENT_SHOW_MURU_GLOBAL_PROT_SEC_CTRL`（第408行）
- `EVENT_SHOW_MURU_TX_DATA_SEC_CTRL`（第434行）
- `EVENT_SHOW_MURU_TRIG_DATA_SEC_CTRL`（第448行）

---

## 第7次进度报告（读完2100行）

**已读范围**: 1800-2100行

**函数名**:
- `ShowMuruMumCtrl`（第1817行）— 支持子类型: grouptbl/profile/clustertbl/dlac/ultid
- `ShowMuruSplCnt`（第1894行）— SPL计数
- `ShowMuruGloAddr`（第1936行）— 获取全局地址
- `ShowMuruUlRuStatus`（第1974行）— UL RU状态
- `ShowMuruLocalData`（第2018行）— 通过ops->show_muru_local_data调用芯片层
- `ShowMuruTxInfo`（第2030行）— 通过ops->show_muru_tx_info调用芯片层
- `ShowMuruSharedData`（第2042行）— 通过ops->show_muru_shared_data调用芯片层
- `ShowMuruManCfgData`（第2054行）— 通过ops->show_muru_mancfg_data调用芯片层
- `ShowMuruStaCapInfo`（第2066行）— 通过ops->show_muru_stacap_info调用芯片层
- `ShowMuruMuEdcaParam`（第2078行）— 简单设置bShowMuEdcaParam标志
- `SetMuruData`（第2090行）— 通过ops->set_muru_data调用芯片层

**关键追踪 — ops->xxx 函数指针**:
| ops成员 | 调用位置 | 定义位置 |
|---|---|---|
| `show_muru_local_data` | 第2023:2022行 | `include/hw_ctrl/cmm_chip.h:583` — 函数指针声明 |
| `show_muru_tx_info` | 第2035:2034行 | `include/hw_ctrl/cmm_chip.h:584` |
| `show_muru_shared_data` | 第2047:2046行 | `include/hw_ctrl/cmm_chip.h:585` |
| `show_muru_mancfg_data` | 第2059:2058行 | `include/hw_ctrl/cmm_chip.h:586` |
| `set_muru_data` | 第2095:2094行 | `include/hw_ctrl/cmm_chip.h:587` |
| `show_muru_stacap_info` | 第2071:2070行 | `include/hw_ctrl/cmm_chip.h:588` |
| `show_muru_txc_tx_stats` | 第2146:2145行 | `include/hw_ctrl/cmm_chip.h:589` |
| `check_muru_glo` | 第2351:2350行 | `include/hw_ctrl/cmm_chip.h:582` |

**注册点**: `hc_register_chip_ops(hdev_ctrl, ops)` 在 `include/hdev_ctrl.h:231` — **有源码**，ops在芯片驱动中赋值（MT7990/MT7992等）

---

## 第8次进度报告（读完2400行）

**已读范围**: 2100-2400行

**函数名**:
- `muru_get_fw_blacklist_ctrl_handler`（第2104行）— 打印FW黑名单计数
- `muru_get_txc_tx_stats_handler`（第2128行）— 通过ops->show_muru_txc_tx_stats转发到芯片层
- `muru_get_hesnd_ctrl_handler`（第2149行, static）— 打印HE SND控制参数
- `muru_get_bsrp_ctrl_handler`（第2184行, static）— 打印BSRP控制参数
- `muru_get_global_prot_sec_ctrl_handler`（第2218行, static）— 打印全局保护段控制参数
- `muru_get_tx_data_sec_ctrl_handler`（第2254行, static）— 打印TX数据段控制参数
- `muru_get_trig_data_sec_ctrl_handler`（第2284行, static）— 打印TRIG数据段控制参数
- `muru_get_ul_tx_cnt_handler`（第2314行）— 打印UL TX计数
- `muru_get_glo_addr_handler`（第2336行, static）— 通过ops->check_muru_glo转发到芯片层
- `muru_get_mum_handler`（第2354行, static）— MU-MIMO处理（当前为空switch）
- `muru_get_spl_cnt_handler`（第2393行, static）— 打印SPL计数

**handler模式**:
1. 所有handler从`rsp_payload`中强转事件结构指针
2. 检查`rsp_payload==NULL`/`msg==NULL`/`msg->attr.rsp.wb_buf_in_calbk==NULL`
3. 打印`u4EventId`和参数
4. 有些通过ops->xxx转发到芯片层

---

## 第9次进度报告（读完2700行）

**已读范围**: 2400-2700行

**函数名**:
- `muru_tune_ap_muedca_handler`（第2415行, `#ifdef DOT11_HE_AX`）— MU-EDCA调整处理器
- `set_muedca_proc`（第2495行, `#ifdef DOT11_HE_AX`）— 设置MU-EDCA定时器值
- `ShowRateStatToString`（第2507行, `#ifdef DOT11_HE_AX`）— 速率统计显示
- `muru_statistic_handler`（第2557行）— 统计模式A处理器
- `muru_mimo_stat_handler`（第2637行）— 统计模式B处理器（当前为TBD）
- `muru_dbg_stat_handler`（第2650行）— 统计模式C处理器

**muru_tune_ap_muedca_handler调用链**:
- `physical_device_get_mac_adapter_by_band`（第2427行）→ 声明在`include/hw_ctrl/physical_device.h:62`
- `wlan_config_get_he_mu_edca(wdev)`（第2450行）→ 获取HE MU-EDCA配置
- `wlan_config_get_ht_edca(wdev)`（第2451行）→ 获取HT EDCA配置
- `bcn_bpcc_op_lock`（第2460行）→ 信标BPCC操作锁
- `bcn_bpcc_ct_switch`（第2467行）→ BPCC上下文切换
- `UpdateBeaconHandler_BPCC`（第2487行）→ 更新信标
- `bcn_bpcc_op_unlock`（第2490行）→ 信标BPCC操作解锁
- `HcGetBandByWdev(wdev)`（第2449行）→ **有源码**
- `in_interrupt()`（第2461行）→ Linux内核`<linux/interrupt.h>`

**muru_statistic_handler/muru_dbg_stat_handler结构类型**（全部在`include/mcu/mt_cmd.h`中）:
- `EVENT_MURU_STAT_MODE_A`（mt_cmd.h:8892）
- `EVENT_MURU_STAT_MODE_B`（mt_cmd.h:8897）
- `EVENT_MURU_STAT_MODE_C`（mt_cmd.h:8902）
- `MURU_STAT_PER_WCID_RECORD`（mt_cmd.h:8795）
- `MURU_STAT_DBG_RECORD`（mt_cmd.h:8885）
- `MURU_STAT_CH_BUSY_PERCENTAGE`（mt_cmd.h:8865）
- `MURU_STAT_TXBW_PERCENTAGE`（mt_cmd.h:8876）

`#endif /*DOT11_HE_AX*/` 在第2790行关闭DOT11_HE_AX区域

---

## 第10次进度报告（读完3000行）

**已读范围**: 2700-3000行

**函数名**:
- `muru_show_group_tbl_entry`（第2752行, `#ifdef DOT11_HE_AX`内）
- `muruEventDispatcher`（第2791行, static）— MURU事件分发器
- `hqa_muru_parse_cmd_param_dltx`（第2861行）开始

**muruEventDispatcher（第2791-2851行）— 核心分发器**:
```c
static VOID muruEventDispatcher(struct cmd_msg *msg, char *rsp_payload,
                                UINT16 rsp_payload_len)
```
switch/case分发表:
| Case值 | Handler函数 | 源文件 |
|---|---|---|
| MURU_EVENT_GET_BSRP_CTRL (14) | muru_get_bsrp_ctrl_handler | 本文件第2184行 |
| MURU_EVENT_GET_GLOBAL_PROT_SEC_CTRL (15) | muru_get_global_prot_sec_ctrl_handler | 本文件第2218行 |
| MURU_EVENT_GET_TX_DATA_SEC_CTRL (16) | muru_get_tx_data_sec_ctrl_handler | 本文件第2254行 |
| MURU_EVENT_GET_TRIG_DATA_SEC_CTRL (17) | muru_get_trig_data_sec_ctrl_handler | 本文件第2284行 |
| MURU_EVENT_GET_HESND_CTRL (19) | muru_get_hesnd_ctrl_handler | 本文件第2149行 |
| MURU_EVENT_GET_MUM_CTRL (20) | muru_get_mum_handler | 本文件第2354行 |
| MURU_EVENT_GET_ULTX_CNT (21) | muru_get_ul_tx_cnt_handler | 本文件第2314行 |
| MURU_EVENT_GET_SPL_CNT (22) | muru_get_spl_cnt_handler | 本文件第2393行 |
| MURU_EVENT_GET_GLO_ADDR (23) | muru_get_glo_addr_handler | 本文件第2336行 |
| MURU_EVENT_GET_TXC_TX_STATS (25) | muru_get_txc_tx_stats_handler | 本文件第2128行 |
| MURU_EVENT_GET_FW_BLACKLIST_CTRL (26) | muru_get_fw_blacklist_ctrl_handler | 本文件第2104行 |

**注意**: MURU_EVENT_TUNE_AP_MUEDCA (24) 和 MURU_EVENT_GET_MURU_STATS_MODE_A/B/C (27-29) 不在分发器中注册——它们通过其他路径（`muru_tune_ap_muedca_handler`/`muru_statistic_handler`等直接由接收路径调用）

**静态全局变量**:
- `gu4MuruManCfgUsrListDl`（第2853行, static UINT32）
- `gu4MuruManCfgUsrListUl`（第2854行, static UINT32）
- `grCmdMuruManCfgInf`（第2856行, static CMD_MURU_MANCFG_INTERFACER）
- `grUniCmdTBRXCfgInf`（第2858行, `#ifdef WIFI_UNIFIED_COMMAND`, static）

---

## 第11/最终进度报告（读完3216行）

**已读范围**: 3000-3216行

**函数名**:
- `hqa_muru_parse_cmd_param_dltx`（第2861行）完成

**hqa_muru_parse_cmd_param_dltx** - 参数解析函数:
- 整体在`#if defined(CONFIG_WLAN_SERVICE)`内（第2869行）
- 解析三个子命令类型:
  1. `"comm_cfg"`（第2890行）— 公共配置：[Band]:[BW]:[GI]:[LTF]:[total User#]:[VHT/HE]:[SPE]
  2. `"comm_sigb_cfg"`（第2982行）— SIGB配置：[sigb MCS]:[sigb DCM]:[sigb Compression]
  3. `"comm_toneplan"`（第3026行）— 音调规划：[RU1]:[RU2]:[RU3]:[RU4]:[D26]:[RU5]:[RU6]:[RU7]:[RU8]:[U26]
  4. `"user"`（第3079行）— 用户配置：[user #]:[WLAN_ID]:[RBN]:[RU allocation]:[LDPC]:[Nsts]:[MCS]:[MU group]:[GID]:[UP]:[StartStream]:[MuMimoSpatial]:[AckPol]

**调用来源段2**: `hqa_muru_parse_cmd_param_dltx`被段2中的`set_muru_manual_config`等函数调用（段2范围）

---

## 调用链详细追溯

注意：以下"有源码"表示代码在仓库中只有声明没有定义（实现在有源码对象文件中）或Linux内核API。

### 调用链1: SetMuruHeSndCtrl → Andes消息路径

**入口**: `[ap_muru.c:76] SetMuruHeSndCtrl(RTMP_ADAPTER *pAd, RTMP_STRING *arg)`

**调用链**:
```
SetMuruHeSndCtrl:76
  ├── strsep(&arg, "-") :87       ← 标准libc（有源码/glibc）
  ├── os_str_tol(pch, 0, 10) :90  ← 声明在 include/common/mt_os_util.h:102，实现在有源码
  ├── cpu2le32() :123              ← 宏定义在 include/rtmp_comm.h:192/207
  │   └── CFG_BIG_ENDIAN时: SWAP32(x); 否则: (UINT32)(x)
  ├── AndesAllocCmdMsg(pAd, size) :134 ← 声明在 include/mcu/andes_core.h:202，实现在有源码
  ├── SET_CMD_ATTR_MCU_DEST(attr, HOST2N9) :141
  │   └── 宏展开: ((attr).mcu_dest = HOST2N9)  [HOST2N9=0, mt_cmd.h:101]
  ├── SET_CMD_ATTR_TYPE(attr, EXT_CID) :142
  │   └── 宏展开: ((attr).type = EXT_CID)  [EXT_CID=0xED, mt_cmd.h:586]
  ├── SET_CMD_ATTR_EXT_TYPE(attr, EXT_CMD_ID_MURU_CTRL) :143
  │   └── 宏展开: ((attr).ext_type = EXT_CMD_ID_MURU_CTRL)  [0x9F, mt_cmd.h:761]
  ├── SET_CMD_ATTR_CTRL_FLAGS(attr, INIT_CMD_SET_AND_RETRY) :144
  │   └── 宏展开: ((attr).ctrl.flags = INIT_CMD_SET_AND_RETRY)  [0x0A, mt_cmd.h:221]
  ├── SET_CMD_ATTR_RSP_WAIT_MS_TIME(attr, 0) :145 → ((attr).ctrl.wait_ms_time = 0)
  ├── SET_CMD_ATTR_RSP_EXPECT_SIZE(attr, 0) :146 → ((attr).ctrl.expect_size = 0)
  ├── SET_CMD_ATTR_RSP_WB_BUF_IN_CALBK(attr, NULL) :147 → ((attr).rsp.wb_buf_in_calbk = NULL)
  ├── SET_CMD_ATTR_RSP_HANDLER(attr, NULL) :148
  │   └── 宏展开(WIFI_UNIFIED_COMMAND时): ({ (attr).rsp.handler = NULL; (attr).rsp.to_handler = UniCmdResultToRsp; })
  │   └── 宏展开(非WIFI_UNIFIED_COMMAND): ({ (attr).rsp.handler = NULL; })
  ├── AndesInitCmdMsg(msg, attr) :149 ← 声明在 andes_core.h:203，有源码
  ├── AndesAppendCmdMsg(msg, &cmd, sizeof(cmd)) :153 ← 声明在 andes_core.h:205，有源码
  ├── AndesAppendCmdMsg(msg, &param, sizeof(param)) :154 ← 同上
  ├── AndesSendCmdMsg(pAd, msg) :155 ← 声明在 andes_core.h:197，有源码
  └── MTWF_DBG(...) :157 ← 宏定义在 include/common/debug.h:413/420/437
```

**返回值处理**: `INT32 Ret = TRUE`（第79行）; 解析失败→`Ret=0/goto error`; 分配失败→`Ret=FALSE/goto error`
**异常路径**: 6个`goto error`点（第94/103/116/129/137/155）
**关键变量**: `cmd=MURU_SET_HESND_CTRL(12)`, `param={ucTriggerFlow, ucInterval, ucBrRuAlloc, ucPpduDur}`
**边界**: Andes系列函数（AndesAllocCmdMsg/InitCmdMsg/AppendCmdMsg/SendCmdMsg）全部在有源码中

---

### 调用链2: SetMuruBsrpCtrl → ANDES + WIFI_UNIFIED_COMMAND双路径

**入口**: `[ap_muru.c:171] SetMuruBsrpCtrl(RTMP_ADAPTER *pAd, RTMP_STRING *arg)`

**特殊**: 有`WIFI_UNIFIED_COMMAND`路径:
```
#ifdef WIFI_UNIFIED_COMMAND
  if (cap->uni_cmd_support)
    return UniCmdMuruParameterSet(pAd, arg, UNI_CMD_MURU_BSRP_CTRL);
#endif
```
- `hc_get_chip_cap(pAd->hdev_ctrl)` → 声明在 `include/hdev_ctrl.h:229`，有源码
- `cap->uni_cmd_support` → 芯片能力标志位
- `UniCmdMuruParameterSet` → 声明在 `include/hw_ctrl/cmm_fw_uni_cmd.h:9085`，有源码

**非WIFI_UNIFIED_COMMAND路径**: 与SetMuruHeSndCtrl相同的Andes消息模式
**异常路径**: 6个`goto error`点（第198/208/220/236/249/255）

---

### 调用链3: SetMuruGlobalProtSecCtrl — 12参数解析

**入口**: `[ap_muru.c:289] SetMuruGlobalProtSecCtrl`

**参数解析**: 通过`strsep(&arg, "-")`连续解析12个参数:
`ucExp → ucTxOp → ucPdc → ucProt → ucProtRuAlloc → ucFixedRate → ucSuTx → ucTpPolicy → ucTriggerFlow`

**参数结构**: `CMD_MURU_GLBOAL_PROT_SEC_CTRL`（定义在`ap_muru.h:193`）— 位域结构，大端/小端布局不同

---

### 调用链4: SetMuruArbOpMode — 非Andes路径

**入口**: `[ap_muru.c:541] SetMuruArbOpMode`

**特殊**: 不通过Andes消息，直接调用:
```
wifi_test_muru_set_arb_op_mode(pAd, (UINT8)OpMode)
```
- `wifi_test_muru_set_arb_op_mode`声明在`ap_muru.h:1276`
- 定义在本文件第5541行（段2）
- **边界**: 段2中的定义——调用了芯片层的`ops->set_arb_op_mode`

---

### 调用链5: SetMuruAlgoDbgCtrl — 双路径

**入口**: `[ap_muru.c:566] SetMuruAlgoDbgCtrl`

**WIFI_UNIFIED_COMMAND路径**: `UniCmdMuruParameterSet(pAd, arg, UNI_CMD_MURU_SET_ALGO_DBG_CTRL)`
**非UNI路径**: Andes消息模式
**参数**: `u1OpMode`, `u1Enable`, `u2Period`

---

### 调用链6: SetMuruSuTx — 强制SU TX

**入口**: `[ap_muru.c:806] SetMuruSuTx`

**WIFI_UNIFIED_COMMAND**: `UniCmdMuruParameterSet(pAd, arg, UNI_CMD_MURU_SUTX_CTRL)`
**非UNI**: Andes消息, 数据载荷=UINT8 forceSuTx

---

### 调用链7: SetMuruTxcTxStats

**入口**: `[ap_muru.c:859]`

**特殊**: `arg != NULL`检查后用`os_str_tol`（无strsep）
**WIFI_UNIFIED_COMMAND**: `UniCmdMuruParameterSet(pAd, &u1TxcTxEnable, UNI_CMD_MURU_SET_TXC_TX_STATS_EN)`

---

### 调用链8: MtCmdCr4QoSSet（#ifdef DABS_QOS）

**入口**: `[ap_muru.c:638] MtCmdCr4QoSSet(RTMP_ADAPTER *pAd, UINT32 arg0, UINT32 u4ExtSize, PUINT8 pExtData)`

**不同点**: 
- 目标=HOST2CR4（不是HOST2N9）
- type=INIT_CMD_ID_CR4（不是EXT_CID）
- ext_type=EXT_CMD_ID_CR4_SET
- 使用`chip_cmd_tx(pAd, msg)`（第673行）发送而非`AndesSendCmdMsg`
- `chip_cmd_tx`声明在`include/hw_ctrl/cmm_chip.h:1586`，有源码
- `IS_ASIC_CAP(pAd, fASIC_CAP_MCU_SDO_ONLY)` → 宏定义在`include/rtmp.h:982`，如果SDO则走`UniCmdSetSdo`

---

### 调用链9: SendQoSCmd（#ifdef DABS_QOS）

**入口**: `[ap_muru.c:678] SendQoSCmd(RTMP_ADAPTER *pAd, UINT32 op_flag, MURU_QOS_SETTING *pqos_setting)`

**WIFI_UNIFIED_COMMAND路径**: `UniCmdMuruParameterSet(pAd, &rQosCfg, UNI_CMD_MURU_SET_QOS_CFG)`
**非UNI路径**:
1. 构造`CMD_MURU_QOS_CFG`和`param`
2. 调用`MtCmdCr4QoSSet(pAd, WA_SET_OPTION_DABS_QOS_CMD, sizeof(CMD_MURU_QOS_CFG), &param)`
3. 再通过Andes消息发送一份到N9

**注意**: 非UNI路径中，先通过CR4通道发送（MtCmdCr4QoSSet），再通过N9通道发送（AndesSendCmdMsg）——双通道

---

### 调用链10: 使用ops->xxx函数指针的Show函数族

**入口**: `ShowMuruLocalData:2018`, `ShowMuruTxInfo:2030`, `ShowMuruSharedData:2042`, `ShowMuruManCfgData:2054`, `ShowMuruStaCapInfo:2066`, `ShowMuruMuEdcaParam:2078`, `SetMuruData:2090`

**模式**:
```c
struct _RTMP_CHIP_OP *ops = hc_get_chip_ops(pAd->hdev_ctrl);
if (ops->xxx)
    ops->xxx(pAd, arg);
else
    return FALSE;
```

**hc_get_chip_ops**: 声明在`include/hdev_ctrl.h:230`，有源码
**ops结构**: `struct _RTMP_CHIP_OP`定义在`include/hw_ctrl/cmm_chip.h`

**注册点**: `hc_register_chip_ops(hdev_ctrl, ops)`（hdev_ctrl.h:231）— **有源码**
- 实际赋值在芯片驱动（如mt7990/main.c, mt7992/main.c）中

---

### 调用链11: ShowMuruMumCtrl — 子命令分发

**入口**: `[ap_muru.c:1817] ShowMuruMumCtrl`

**子类型解析**:
```
grouptbl → cmd=MU_MIMO_GET_GROUP_TBL_ENTRY
profile  → cmd=MU_MIMO_GET_PROFILE_ENTRY
clustertbl → cmd=MU_MIMO_GET_CLUSTER_TBL_ENTRY
dlac     → cmd=MU_MIMO_GET_DL_AC_TABLE
ultid    → cmd=MU_MIMO_GET_UL_TID_TABLE
```

**WIFI_UNIFIED_COMMAND路径**: 仅对grouptbl支持：`UniCmdMuruParameterGet(pAd, &index, UNI_CMD_MURU_GET_GROUP_TBL_ENTRY)`
**非UNI路径**: Andes Query + muruEventDispatcher → muru_get_mum_handler

---

### 调用链12: ShowMuruSplCnt — 动态内存分配

**入口**: `[ap_muru.c:1894] ShowMuruSplCnt`

**特殊**: 使用`os_alloc_mem`（声明在mt_os_util.h:22，有源码）分配response buffer
`os_free_mem(presult)`在error标签处释放
**应答结构**: `EVENT_MURU_GET_SPL_CNT`（定义在ap_muru.h:368, 包含`u2SplCnt[MAX_LEN_OF_MAC_TABLE]`）

---

### 调用链13: set_muru_cert_bsrp_per_txop/set_muru_ignore_nav/set_muru_cert_send_frame_ctrl

**入口**: 第1314/1354/1393行

这些是内部辅助函数（非IOCTL入口），与其他SetMuru*函数共享相同的Andes消息模式。
- 都支持`WIFI_UNIFIED_COMMAND`路径
- 都被段2中的函数调用（如`set_muru_cert_muedca_override`等）

---

### 调用链14: muruEventDispatcher + Event Handlers

**入口**: `[ap_muru.c:2791] muruEventDispatcher(struct cmd_msg *msg, char *rsp_payload, UINT16 rsp_payload_len)`

**数据流**: ShowMuru → AndesSendCmdMsg → MCU FW处理 → 事件返回 → muruEventDispatcher → 对应handler

**所有handler的共性**:
1. 从`rsp_payload`强转事件结构指针
2. NULL检查`rsp_payload`, `msg`, `msg->attr.rsp.wb_buf_in_calbk`
3. 打印`u4EventId`和具体参数字段
4. 不修改pAd数据结构（纯"show"操作）
5. 部分使用`cpu2le32()`转换打印值（全局prot sec handler第2243-2251行）

**ops->xxx转发handler**:
- `muru_get_txc_tx_stats_handler`:2128 → `ops->show_muru_txc_tx_stats(pAd, pEntry)` → **有源码**
- `muru_get_glo_addr_handler`:2336 → `ops->check_muru_glo(pAd, pFwGlo)` → **有源码**

---

### 调用链15: muru_tune_ap_muedca_handler（#ifdef DOT11_HE_AX）

**入口**: `[ap_muru.c:2415] muru_tune_ap_muedca_handler`

**完整调用链**:
```
muru_tune_ap_muedca_handler
  ├── physical_device_get_mac_adapter_by_band(pAd->physical_dev, bandIdx) :2427
  │   └── 声明在 include/hw_ctrl/physical_device.h:62，有源码
  ├── if (mac_ad->CommonCfg.bShowMuEdcaParam) ... :2437 ← ShowMuruMuEdcaParam设置
  ├── for (BssIdx=0; BssIdx<mac_ad->ApCfg.BssidNum; BssIdx++) :2447
  │   ├── wdev = &mac_ad->ApCfg.MBSSID[BssIdx].wdev :2448
  │   ├── HcGetBandByWdev(wdev) :2449 → 有源码
  │   ├── wlan_config_get_he_mu_edca(wdev) :2450 → 有源码
  │   ├── wlan_config_get_ht_edca(wdev) :2451 → 有源码
  │   ├── bcn_bpcc_op_lock(mac_ad, wdev, TRUE, BCN_BPCC_MUEDCA) :2460 → 有源码
  │   ├── in_interrupt() :2461 → Linux内核API `<linux/interrupt.h>`
  │   ├── bcn_bpcc_ct_switch(...) :2467 → 有源码
  │   ├── mu_edca->mu_ac_rec[ACI_AC_BE/BK/VI/VO] :2474-2486 ← MU-EDCA参数更新
  │   ├── UpdateBeaconHandler_BPCC(mac_ad, wdev, ..., BCN_BPCC_MUEDCA, TRUE) :2487 → 有源码
  │   └── bcn_bpcc_op_unlock(mac_ad, wdev, TRUE) :2490 → 有源码
```

---

### 调用链16: muru_statistic_handler/muru_dbg_stat_handler — 统计处理器

**入口**: `[ap_muru.c:2557] muru_statistic_handler` / `[2650] muru_dbg_stat_handler`

**模式**: 
1. 从`rsp_payload`强转事件结构
2. 遍历`arRuStatPerWcid[MURU_MAX_STA_CNT_PER_EVENT]`（最大8个STA）
3. 当`u2Wcid==0`时break
4. 调用`ShowRateStatToString`（第2507行）打印速率统计

**ShowRateStatToString调用链**:
- 纯打印函数（无外部调用）
- 支持phy_mode: CCK/OFDM/HTMIX/HTGREENFIELD/VHT/HE
- 使用的常量: `MODE_HE_MU`, `MODE_CCK`, `MODE_OFDM`, `MODE_HTMIX`, `MODE_HTGREENFIELD`, `MODE_VHT`, `MODE_HE`

---

### 调用链17: hqa_muru_parse_cmd_param_dltx

**入口**: `[ap_muru.c:2861] hqa_muru_parse_cmd_param_dltx`

**```#if defined(CONFIG_WLAN_SERVICE)`内部**（第2869行）
**调用来源段2**: 被`set_muru_manual_config`等函数调用

**子命令**:
1. `"comm_cfg"`（第2890行）→ 设置u1Band, u1Bw, u1GI, u1Ltf, u1UserCnt, u1TxMode(VHT/HE), u1SpeIdx
2. `"comm_sigb_cfg"`（第2982行）→ 设置u1SigBMcs, u1SigBDcm, u1SigBCmprs
3. `"comm_toneplan"`（第3026行）→ 设置au1RU[], au1C26[]
4. `"user"`（第3079行）→ 设置arUserInfoDl[]各个字段

**关键变量**: `pu4ManCfgBmpDl`, `pu4ManCfgBmpCmm`位图跟踪已设置的字段
**边界函数**: `HcGetWmmIdx(pAd, wdev)`（第2899行）→ 有源码

---

## 条件编译宏汇总

| 宏名 | 出现位置 | 分支状态 |
|---|---|---|
| `CFG_SUPPORT_FALCON_MURU` | 第19行 | True：编译整个文件；False：跳过 |
| `CFG_MUMIMO_PLATFORM_PERFORMANCE_LEVEL` | 第32行 | 定义→作为性能级别；未定义→默认MURU_PLAT_PERF_LVL_2 |
| `CFG_BIG_ENDIAN` | 多处(110,122,150,213,228,242,268,387,451,521,601,625,742,847,897,950,1007,1048,1133,1187,1254,1302,1342,1382,1437,1482,1536,1591,1643,1694,1745,1797,1883,1924,1964,2006,2243-2279,2799,2800) | 定义：执行字节序转换(`cpu2le16/32`)；未定义：跳过 |
| `WIFI_UNIFIED_COMMAND` | 第174,184,575,645,681,815,867,918,971,1069,1070,1154,1208,1320,1354,1360,1403,1714,1828,1859,1981,2857,2858 | 定义：使用统一命令路径(UniCmdMuruParameterSet/Get)；未定义：使用传统Andes路径 |
| `DABS_QOS` | 第636,804 | 定义：编译MtCmdCr4QoSSet/SendQoSCmd/SetMuruQoSCfg；未定义：跳过第636-804行 |
| `DOT11_HE_AX` | 第2414,2790 | 定义：编译muru_tune_ap_muedca_handler/set_muedca_proc/ShowRateStatToString/muru_show_group_tbl_entry；未定义：跳过第2414-2790行 |
| `CONFIG_WLAN_SERVICE` | 第2869 | 定义：hqa_muru_parse_cmd_param_dltx内部逻辑有效；未定义：只有error标签和MTWF_DBG |
| `CFG_BIG_ENDIAN`（在宏展开中） | mt_cmd.h中多个定义 | 大端时CMD_MURU_*结构体成员顺序不同 |

---

## 外部函数边界清单（声明有但定义在有源码中）

| 函数名 | 声明位置 | 用途 |
|---|---|---|
| `AndesAllocCmdMsg` | `include/mcu/andes_core.h:202` | 分配命令消息 |
| `AndesInitCmdMsg` | `include/mcu/andes_core.h:203` | 初始化命令消息 |
| `AndesAppendCmdMsg` | `include/mcu/andes_core.h:205` | 追加数据到命令 |
| `AndesSendCmdMsg` | `include/mcu/andes_core.h:197` | 发送命令到MCU |
| `chip_cmd_tx` | `include/hw_ctrl/cmm_chip.h:1586` | 芯片级命令发送 |
| `hc_get_chip_cap` | `include/hdev_ctrl.h:229` | 获取芯片能力指针 |
| `hc_get_chip_ops` | `include/hdev_ctrl.h:230` | 获取芯片操作函数表 |
| `hc_register_chip_ops` | `include/hdev_ctrl.h:231` | 注册芯片操作函数表 |
| `UniCmdMuruParameterSet` | `include/hw_ctrl/cmm_fw_uni_cmd.h:9085` | 统一命令设置路径 |
| `UniCmdMuruParameterGet` | `include/hw_ctrl/cmm_fw_uni_cmd.h:9090` | 统一命令查询路径 |
| `UniCmdSetSdo` | `include/hw_ctrl/cmm_fw_uni_cmd.h:10007` | SDO模式命令路径 |
| `os_str_tol` | `include/common/mt_os_util.h:102` | 字符串转长整型 |
| `os_alloc_mem` | `include/common/mt_os_util.h:22` | 内存分配 |
| `os_free_mem` | `include/common/mt_os_util.h:28` | 内存释放 |
| `os_zero_mem` | `include/common/mt_os_util.h` | 内存清零 |
| `wifi_test_muru_set_arb_op_mode` | `include/ap/ap_muru.h:1276` | 设置ARB模式（定义在段2） |
| `physical_device_get_mac_adapter_by_band` | `include/hw_ctrl/physical_device.h:62` | 通过band获取MAC适配器 |
| `bcn_bpcc_op_lock` | 有源码 | 信标BPCC操作锁 |
| `bcn_bpcc_ct_switch` | 有源码 | BPCC上下文切换 |
| `bcn_bpcc_op_unlock` | 有源码 | 信标BPCC解锁 |
| `UpdateBeaconHandler_BPCC` | 有源码 | 更新信标处理 |
| `wlan_config_get_he_mu_edca` | 有源码 | 获取HE MU-EDCA配置 |
| `wlan_config_get_ht_edca` | 有源码 | 获取HT EDCA配置 |
| `HcGetBandByWdev` | 有源码 | 通过wdev获取band |
| `HcGetWmmIdx` | 有源码 | 获取WMM索引 |
| `UniCmdResultToRsp` | `include/hw_ctrl/cmm_fw_uni_event.h:4006` | 统一命令结果转响应 |

---

## 函数指针注册与调用位置

| ops成员 | 调用位置（段1） | 注册位置（有源码） |
|---|---|---|
| `show_muru_local_data` | `ap_muru.c:2022-2023` | 芯片驱动中通过hc_register_chip_ops注册 |
| `show_muru_tx_info` | `ap_muru.c:2034-2035` | 同上 |
| `show_muru_shared_data` | `ap_muru.c:2046-2047` | 同上 |
| `show_muru_mancfg_data` | `ap_muru.c:2058-2059` | 同上 |
| `show_muru_stacap_info` | `ap_muru.c:2070-2071` | 同上 |
| `set_muru_data` | `ap_muru.c:2094-2095` | 同上 |
| `show_muru_txc_tx_stats` | `ap_muru.c:2145-2146` | 同上 |
| `check_muru_glo` | `ap_muru.c:2350-2351` | 同上 |

**所有ops函数指针调用前都检查了NULL**，NULL时返回FALSE。

---

## 返回值未检查的位置

段1中所有`AndesSendCmdMsg`的返回值都被忽略：
- 第155行（SetMuruHeSndCtrl）
- 第272行（SetMuruBsrpCtrl）
- 第392行（SetMuruGlobalProtSecCtrl）
- 第456行（SetMuruTxDataSecCtrl）
- 第526行（SetMuruTrigDataSecCtrl）
- 第630行（SetMuruAlgoDbgCtrl）
- 第747行（SendQoSCmd，非UNI路径）
- 第852行（SetMuruSuTx）
- 第902行（SetMuruTxcTxStats）
- 第955行（SetMuru20MDynAlgo）
- 第1012行（SetMuruProtFrameThr）
- 第1053行（SetMuruPlatformTypeProc）
- 第1138行（SetMuruStatisticConfig）
- 第1192行（SetMuruTxopOnOff）
- 第1259行（SetMuruUlOnOff）
- 第1307行（SetMuruTypeSelect）
- 第1347行（set_muru_cert_bsrp_per_txop）
- 第1387行（set_muru_ignore_nav）
- 第1442行（set_muru_cert_send_frame_ctrl）
- 第1487行（SetMuruDbdcEnCtrlWorkaround）
- 第1541行（ShowMuruHeSndCtrl）
- 第1596行（ShowMuruBsrpCtrl）
- ...所有ShowMuru*函数亦然

**影响**: `AndesSendCmdMsg`返回`INT32`类型，错误时可能返回负值。但代码在所有位置都忽略了返回值，依赖`msg`的异步状态来检测失败（`msg`为NULL时在分配时已被捕获）。

---

## 错误被静默消耗的位置

所有handler中的错误处理模式：
1. `rsp_payload == NULL` → MTWF_DBG打印错误后return（无错误码返回）
2. `msg == NULL` → 同上
3. `msg->attr.rsp.wb_buf_in_calbk == NULL` → 同上

这3种错误路径在以下handler中都只打印日志不返回错误码：
- `muru_get_hesnd_ctrl_handler`（第2155-2170行）
- `muru_get_bsrp_ctrl_handler`（第2190-2204行）
- `muru_get_global_prot_sec_ctrl_handler`（第2223-2238行）
- `muru_get_tx_data_sec_ctrl_handler`（第2259-2274行）
- `muru_get_trig_data_sec_ctrl_handler`（第2289-2304行）
- `muru_get_mum_handler`（第2359-2374行）

---

## 涉及的其他模块

| 模块 | 文件路径 | 调用方式 |
|---|---|---|
| Andes消息框架 | `include/mcu/andes_core.h`, `include/mcu/mt_cmd.h` | 函数调用+宏 |
| 芯片能力/操作抽象层 | `include/hdev_ctrl.h`, `include/hw_ctrl/cmm_chip.h` | hc_get_chip_cap/ops |
| 统一命令框架 | `include/hw_ctrl/cmm_fw_uni_cmd.h` | UniCmdMuruParameterSet/Get |
| 物理设备层 | `include/hw_ctrl/physical_device.h` | physical_device_get_mac_adapter_by_band |
| 信标管理 | 有源码 | bcn_bpcc_op_lock/unlock/ct_switch/UpdateBeaconHandler_BPCC |
| WLAN配置 | 有源码 | wlan_config_get_he_mu_edca/wlan_config_get_ht_edca |
| Hc抽象 | 有源码 | HcGetBandByWdev/HcGetWmmIdx |
| CR4/WCPU通信 | `include/mcu/mt_cmd.h` | EXT_CMD_ID_CR4_SET, chip_cmd_tx |
| Linux内核 | `<linux/interrupt.h>`等 | in_interrupt() |

---

## 汇总统计

### 1. 调用链总条数
**17条**完整调用链（包含所有子调用分支）

### 2. 涉及文件清单（含行号范围）

| 文件 | 行号范围 | 用途 |
|---|---|---|
| `ap/ap_muru.c` | 1-3216 | 段1全部函数定义 |
| `include/ap/ap_muru.h` | 1-1301 | MURU命令常量、CMD/EVENT结构体、函数声明 |
| `include/mcu/mt_cmd.h` | 100-761, 427-487, 8780-8912 | CMD_ATTRIBUTE、cmd_msg、MURU统计结构、命令常量 |
| `include/mcu/andes_core.h` | 192-227 | Andes消息API声明 |
| `include/hdev_ctrl.h` | 229-245 | hc_get_chip_cap/ops声明、hc_get_chip_wtbl_max_num宏 |
| `include/hw_ctrl/cmm_chip.h` | 582-589, 1586 | ops函数指针成员、chip_cmd_tx声明 |
| `include/common/mt_os_util.h` | 22-102 | os_alloc_mem/os_free_mem/os_str_tol声明 |
| `include/common/debug.h` | 413-441 | MTWF_DBG宏定义 |
| `include/rtmp_comm.h` | 192-209 | cpu2le16/cpu2le32宏定义 |
| `include/rtmp.h` | 982 | IS_ASIC_CAP宏定义 |
| `include/hw_ctrl/cmm_fw_uni_cmd.h` | 9085-9090, 10007 | UniCmdMuruParameterSet/Get声明 |
| `include/hw_ctrl/physical_device.h` | 62 | physical_device_get_mac_adapter_by_band声明 |

### 3. 有条件声明无定义的函数名
（都在有源码中）

### 4. 条件编译宏出现位置汇总
见上方"条件编译宏汇总"表格

### 5. 所有函数指针注册和调用位置
见上方"函数指针注册与调用位置"表格——所有`ops->xxx`成员

### 6. 返回值没被检查的地方
`AndesSendCmdMsg`的返回值在所有调用处都被忽略（约24处）

### 7. 错误被静默消耗的地方
handler中的`rsp_payload==NULL`/`msg==NULL`/`wb_buf_in_calbk==NULL`检查只打印日志不返回错误（6个handler）

### 8. 涉及的其他模块名称
见上方"涉及的其他模块"表格

---

## 段1函数清单（按类型分组）

### SetMuru* IOCTL（18个）
| 函数 | 行号 | 说明 |
|---|---|---|
| SetMuruHeSndCtrl | 76 | HE Sounding控制 |
| SetMuruBsrpCtrl | 171 | BSRP控制 |
| SetMuruGlobalProtSecCtrl | 289 | 全局保护段控制（12参数） |
| SetMuruTxDataSecCtrl | 409 | TX数据段控制 |
| SetMuruTrigDataSecCtrl | 471 | TRIG数据段控制 |
| SetMuruArbOpMode | 541 | ARB操作模式 |
| SetMuruAlgoDbgCtrl | 566 | 算法调试控制 |
| SetMuruSuTx | 806 | 强制SU TX |
| SetMuruTxcTxStats | 859 | TXC TX统计使能 |
| SetMuru20MDynAlgo | 909 | 20M动态算法 |
| SetMuruProtFrameThr | 962 | 保护帧阈值 |
| SetMuruPlatformTypeProc | 1019 | 平台类型设置 |
| SetMuruStatisticConfig | 1060 | 统计配置 |
| SetMuruTxopOnOff | 1145 | TXOP开关 |
| SetMuruUlOnOff | 1199 | UL开关 |
| SetMuruTypeSelect | 1266 | MU类型选择 |
| SetMuruDbdcEnCtrlWorkaround | 1448 | DBDC使能Workaround |
| SetMuruData | 2090 | 通过ops->set_muru_data调用芯片层 |

### SetMuru* DABS_QOS（2个）
| 函数 | 行号 | 说明 |
|---|---|---|
| MtCmdCr4QoSSet | 638 | CR4 QoS设置命令 |
| SetMuruQoSCfg | 754 | QoS配置 |

### ShowMuru* IOCTL（16个）
| 函数 | 行号 | 说明 |
|---|---|---|
| ShowMuruHeSndCtrl | 1494 | 显示HE Sounding控制 |
| ShowMuruBsrpCtrl | 1548 | 显示BSRP控制 |
| ShowMuruGlobalProtSecCtrl | 1603 | 显示全局保护段 |
| ShowMuruTxDataSecCtrl | 1654 | 显示TX数据段 |
| ShowMuruTxcTxStats | 1705 | 显示TXC TX统计 |
| ShowMuruTrigDataSecCtrl | 1757 | 显示TRIG数据段 |
| ShowMuruMumCtrl | 1817 | 显示MU-MIMO控制 |
| ShowMuruSplCnt | 1894 | 显示SPL计数 |
| ShowMuruGloAddr | 1936 | 显示全局地址 |
| ShowMuruUlRuStatus | 1974 | 显示UL RU状态 |
| ShowMuruLocalData | 2018 | 通过ops显示本地数据 |
| ShowMuruTxInfo | 2030 | 通过ops显示TX信息 |
| ShowMuruSharedData | 2042 | 通过ops显示共享数据 |
| ShowMuruManCfgData | 2054 | 通过ops显示手动配置数据 |
| ShowMuruStaCapInfo | 2066 | 通过ops显示STA能力信息 |
| ShowMuruMuEdcaParam | 2078 | MU-EDCA参数显示开关 |

### muru_get_*_handler事件回调（11个）
| 函数 | 行号 | static? | 说明 |
|---|---|---|---|
| muru_get_fw_blacklist_ctrl_handler | 2104 | 否 | FW黑名单 |
| muru_get_txc_tx_stats_handler | 2128 | 否 | TXC TX统计 |
| muru_get_hesnd_ctrl_handler | 2149 | static | HE SND控制 |
| muru_get_bsrp_ctrl_handler | 2184 | static | BSRP控制 |
| muru_get_global_prot_sec_ctrl_handler | 2218 | static | 全局保护段 |
| muru_get_tx_data_sec_ctrl_handler | 2254 | static | TX数据段 |
| muru_get_trig_data_sec_ctrl_handler | 2284 | static | TRIG数据段 |
| muru_get_ul_tx_cnt_handler | 2314 | 否 | UL TX计数 |
| muru_get_glo_addr_handler | 2336 | static | 全局地址 |
| muru_get_mum_handler | 2354 | static | MU-MIMO |
| muru_get_spl_cnt_handler | 2393 | static | SPL计数 |

### DOT11_HE_AX内函数（3个）
| 函数 | 行号 | 说明 |
|---|---|---|
| muru_tune_ap_muedca_handler | 2415 | MU-EDCA调整 |
| set_muedca_proc | 2495 | 设置MU-EDCA定时器 |
| ShowRateStatToString | 2507 | 速率统计显示 |

### 统计处理器（3个）
| 函数 | 行号 | 说明 |
|---|---|---|
| muru_statistic_handler | 2557 | 统计模式A |
| muru_mimo_stat_handler | 2637 | 统计模式B（TBD） |
| muru_dbg_stat_handler | 2650 | 统计模式C |

### 其他处理器/分发器
| 函数 | 行号 | 说明 |
|---|---|---|
| muru_show_group_tbl_entry | 2752 | 组表显示（DOT11_HE_AX内） |
| muruEventDispatcher | 2791 | 事件分发器（static） |
| hqa_muru_parse_cmd_param_dltx | 2861 | DL TX参数解析 |

### 内部辅助函数（3个，被段2调用）
| 函数 | 行号 | 说明 |
|---|---|---|
| set_muru_cert_bsrp_per_txop | 1314 | 每个TXOP的BSRP |
| set_muru_ignore_nav | 1354 | 忽略NAV |
| set_muru_cert_send_frame_ctrl | 1393 | 发送帧控制 |

### 辅助函数（static内部）
| 函数 | 行号 | 说明 |
|---|---|---|
| SendQoSCmd | 678 | 发送QoS命令（DABS_QOS） |

---

## 调用链编号索引

| 编号 | 入口函数 | 行号 | 类型 |
|---|---|---|---|
| 1 | SetMuruHeSndCtrl | 76 | Set IOCTL |
| 2 | SetMuruBsrpCtrl | 171 | Set IOCTL + UNI双路径 |
| 3 | SetMuruGlobalProtSecCtrl | 289 | Set IOCTL 12参数 |
| 4 | SetMuruArbOpMode | 541 | Set IOCTL 非Andes路径 |
| 5 | SetMuruAlgoDbgCtrl | 566 | Set IOCTL + UNI双路径 |
| 6 | SetMuruSuTx | 806 | Set IOCTL + UNI |
| 7 | SetMuruTxcTxStats | 859 | Set IOCTL + UNI |
| 8 | MtCmdCr4QoSSet | 638 | CR4命令路径 (DABS_QOS) |
| 9 | SendQoSCmd | 678 | 双通道QoS (DABS_QOS) |
| 10 | ops->xxx函数族 | 2018-2090 | 函数指针调用 |
| 11 | ShowMuruMumCtrl | 1817 | 子命令分发 |
| 12 | ShowMuruSplCnt | 1894 | 动态内存分配 |
| 13 | set_muru_cert_* | 1314-1393 | 内部辅助函数 |
| 14 | muruEventDispatcher | 2791 | 事件分发 + 11个handler |
| 15 | muru_tune_ap_muedca_handler | 2415 | MU-EDCA调整 (DOT11_HE_AX) |
| 16 | muru_statistic/dbg_stat_handler | 2557-2650 | 统计处理器 |
| 17 | hqa_muru_parse_cmd_param_dltx | 2861 | 参数解析 (CONFIG_WLAN_SERVICE) |
