# mt_wifi7 hw_ctrl 层与 SER 精读

> 日期：2026-06-23
> 来源：代码阅读计划-24模块总览 第二层 2.4（上）
> 文件：package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/

## 1. 文件结构概览

hw_ctrl 目录是 mt_wifi7 驱动的硬件控制核心层，共 41,426 行代码，包含以下子模块：

### 核心文件（按行数排序）
| 文件 | 行数 | 职责 |
|------|------|------|
| `sr_cmd.c` | 13,376 | Spatial Reuse (SR) 命令处理 |
| `cmm_asic.c` | 4,267 | ASIC 抽象层（通用接口） |
| `hwifi_main.c` | 2,745 | hwifi 主入口（MAC 层适配） |
| `hdev_ctrl.c` | 2,507 | 硬件设备控制器（hdev_ctrl） |
| `hw_ctrl.c` | 2,433 | 硬件控制命令处理器 + 命令表 |
| `cmm_asic_mt_fw.c` | 2,209 | 通过固件命令实现 ASIC 操作 |
| `eeprom.c` | 1,924 | EEPROM 读取与参数解析 |
| `ee_efuse.c` | 1,369 | eFuse 读写实现 |
| `physical_device.c` | 1,284 | 物理设备管理 |
| `cmm_asic_mt_fmac.c` | 1,202 | FMAC 路径 ASIC 操作 |
| `hw_ctrl_cmd.c` | 1,500 | 硬件控制命令 API 封装 |
| `greenap.c` | 923 | GreenAP 节能机制 |
| `cmm_chip.c` | 858 | 芯片操作抽象（chip_op wrapper） |
| `hw_ctrl_basic.c` | 844 | 硬件控制基础（线程/队列/SER 初始化） |
| `pp_cmd.c` | 705 | Packet Puncture (PP) 命令 |
| `cmm_chip_mt.c` | 621 | MT 芯片级操作 |
| `ee_flash.c` | 608 | Flash EEPROM 读写 |
| `physical_device_thread.c` | 489 | 物理设备线程 |
| `hw_ctrl_ops_v2.c` | 369 | V2 ops（WIFI_SYS_FW_V2） |
| `physical_device_workq.c` | 344 | 物理设备工作队列 |
| `hw_ctrl_ops_v1.c` | 282 | V1 ops（WIFI_SYS_FW_V1） |
| `hw_init.c` | 179 | 硬件初始化序列 |
| `coex.c` | 25 | 空文件（共存逻辑移至其他位置） |

### 子目录
- `ser_mngr/ser_mngr.c` (959行)：SER 恢复管理器核心
- `phy/phy.c` (209行)：PHY 抽象层
- `phy/mt_phy.c` (69行)：MT PHY 操作注册
- `phy/phystate/`：PHY 状态管理
- `phy/rate_ctrl/`：速率控制
- `phy/txpwr/`：发射功率控制

---

## 2. hw_ctrl 架构

### 2.1 v1 vs v2 ops 差异

hw_ctrl 通过 `HWCTRL_OP` 结构体提供可插拔的 WiFi 系统操作集。版本选择在 `HWCtrlOpsReg()` 中完成：

```c
// hw_ctrl_basic.c:800
UINT32 HWCtrlOpsReg(RTMP_ADAPTER *pAd) {
    switch (cap->hw_ops_ver) {
    case HWCTRL_OP_TYPE_V2:
        hw_ctrl_ops_v2_register(hwctrl_ops);  // WIFI_SYS_FW_V2
        break;
    case HWCTRL_OP_TYPE_V1:
    default:
        hw_ctrl_ops_v1_register(hwctrl_ops);  // WIFI_SYS_FW_V1
        break;
    }
}
```

两个版本注册相同的 7 个回调函数，但实现不同：

| 回调 | V1 (hw_ctrl_ops_v1.c) | V2 (hw_ctrl_ops_v2.c) |
|------|----------------------|----------------------|
| `wifi_sys_open` | 仅更新 DevInfo | 更新 DevInfo + `wifi_sys_op_unlock()` |
| `wifi_sys_close` | 仅更新 DevInfo | 更新 DevInfo + `wifi_sys_op_unlock()` |
| `wifi_sys_link_up` | BssInfo → StaRec → TxBurst → Beacon | BssInfo → **BMC StaRec 双路** → 6G iob → TxBurst → Beacon + op_unlock |
| `wifi_sys_link_down` | StaRec → DelWcid → TxBurst → BssInfo | **BMC StaRec 双路** → StaRec → **多 wdev ActBssid 检查** → TxBurst → BssInfo + op_unlock |
| `wifi_sys_connt_act` | 检查已存在 starec → StaRec → Key → TxBurst | **wifi_cert 检查** → Psm reset → StaRec → TxBurst + op_unlock |
| `wifi_sys_disconnt_act` | StaRec → DelWcid → TxBurst → Prot reset | StaRec → TxBurst → Prot reset + op_unlock |
| `wifi_sys_peer_update` | RA common → RA → Key → normal update | RA → **6G iob RA** → normal update |

**关键差异总结**：
1. **V2 增加 `wifi_sys_op_unlock()`**：每个操作结束时解锁 wdev 操作锁，防止并发问题
2. **V2 支持 BMC StaRec 双路**：link_up/link_down 时同时处理 BMC (WlanIdx) 和 BMC2 (WlanIdx2) 两条 StaRec
3. **V2 支持 6G**：link_up 时检查 6G 模式并初始化 iob (unsolicit tx mode) RA
4. **V2 支持 wifi_cert 模式**：connt_act 时在认证模式下直接做 StaRecUpdate
5. **V2 link_down 更智能的 TxBurst 控制**：检查同 PhyMode 的活跃 AP 数量，仅当最后一个 AP down 时才清 TxBurst
6. **V2 RA 更新顺序不同**：先 RA_FEATURE 再 RA_COMMON_INFO（V1 是先 COMMON 再 FEATURE）

### 2.2 命令发送机制

hw_ctrl 使用**命令队列 + 专用线程**的异步执行模型：

#### 命令队列架构
```
调用者 → HwCtrlEnqueueCmd() → HwCtrlQ (链表队列) → HwCtrlTask (内核线程) → HwCtrlCmdHandler() → HwCtrlValidCmd() → Handler()
```

#### 关键数据结构
- `HW_CTRL_TXD`：命令传输描述符，包含 CmdType、CmdId、buffer、NeedWait、wait_time、RspBuffer 等
- `HwCmdQElmt`：队列元素，使用 `os_kref` 引用计数管理生命周期，支持 `NeedWait` 同步等待
- `HwCmdTable[]`：全局命令分发表，按 `HWCMD_TYPE_*` 索引到对应表，再按 `HWCMD_ID_*` 查找 handler

#### 命令类型（10 类）
1. `HWCMD_TYPE_RADIO`：无线参数（频率、功率、Beacon、BA、BSS info 等）
2. `HWCMD_TYPE_SECURITY`：密钥管理
3. `HWCMD_TYPE_PERIPHERAL`：外设（LED、GPIO）
4. `HWCMD_TYPE_HT_CAP`：HT 能力（WCID 删除、AAD-OM）
5. `HWCMD_TYPE_PS`：省电（PSM、wake/sleep、ASPM、TWT）
6. `HWCMD_TYPE_WIFISYS`：WiFi 系统操作（open/close/linkup/linkdown/peer_update）
7. `HWCMD_TYPE_WMM`：WMM 参数、PBC、QoS
8. `HWCMD_TYPE_PROTECT`：保护机制（RTS 阈值、HT 保护）
9. `HWCMD_TYPE_WA`：WA 查询
10. `HWCMD_TYPE_WA_MCAST`：WA 多播管理

#### 同步等待机制
- `HW_CTRL_TXD_BASIC` 宏设置基本参数（NeedWait=FALSE）
- `HW_CTRL_TXD_RSP` 宏设置同步等待（NeedWait=TRUE + RspBuffer）
- 默认超时 `HWCTRL_CMD_TIMEOUT`，WIFISYS 操作使用 3000ms
- WF_RESET 期间 LINKDOWN 命令超时延长到 20s

#### 线程调度
- `HwCtrlThread` 线程名 `HwCtrlTask_<device_idx>`
- 每 16 条命令（`HWCTRL_QUE_SCH`）主动 `OS_SCHEDULE()` 避免 RCU stall
- NIC 不存在或未启动时跳出处理循环
- 使用 `RTCMDUp()` 唤醒线程

#### 命令 API 层 (hw_ctrl_cmd.c)
提供两类 API：
1. **异步 API**（`HW_CTRL_BASIC_ENQ`）：不等待结果，如 `HW_SET_BCN_OFFLOAD`、`HW_ADDREMOVE_KEYTABLE`
2. **同步 API**（带 RSP）：如 `RTMP_GET_TEMPERATURE`、`HW_GET_TSF`、`HW_WIFISYS_OPEN` 等
3. **WiFi Sys 专用**（`wifi_sys_queue_work`）：3s 超时，禁止在中断上下文调用

### 2.3 硬件初始化序列

`hwifi_main.c:hwifi_start()` 展示了完整的硬件启动序列：

```
1. HwCmdThreadInit()           — 启动 HwCtrl 命令线程（仅第一个接口时）
2. mac_dev->ops->set_fw_mode() — 设置 FW 模式（WM_CPU）
3. mac_dev->ops->start()       — MAC 硬件启动
4. MtUniCmdFwBasicConfig()     — FW 基础配置
5. mtk_mac_set_cap()           — 更新 HW 能力（RRO、BA offload、SW AMSDU 等）
6. HWCtrlOpsReg()              — 注册 V1/V2 ops
7. WfMacInit()                 — MAC 初始化序列：
   a. AsicDMASchedulerInit()   — DMA 调度器初始化
   b. mac_init()               — MAC 寄存器初始化 + AutoFallback + MaxLen
   c. asic_init_wtbl()         — WTBL 表初始化
   d. AsicRxHeaderTransCtl()   — RX Header Translation 控制
   e. AsicAutoBATrigger()      — 自动 BA 触发（MCU offload 时）
   f. uni_cmd_set_nic_cap_query() — 查询 NIC 能力（仅一次）
   g. uni_cmd_fr_table_add()   — Fallback Rate 表
   h. chip_do_extra_action()   — Profile 纠正
   i. chip_set_rro_timeout()   — RRO 超时
   j. chip_set_rro_rss_map()   — RRO RSS 映射
   k. chip_init_hw_ring_setting() — HW Ring 设置
8. WfEPROMSysInit()            — EEPROM/Efuse 系统初始化
9. hwifi_init_radio()          — Radio 初始化（chan/bw/state 清零）
10. RTMPSetSkuParam()          — SKU 功率参数
11. physical_device_proc_handle_init() — 启动 PD 线程/工作队列/定时器（仅一次）
```

`hw_init.c` 定义了分层初始化：
- `WfSysPreInit()`：芯片特定 init（mt7992_init）+ wifi_sup_list_register（CHIP/SEC/FEATURE）
- `WfMacInit()`：MAC 层初始化
- `WfEPROMInit()`：EEPROM 系统（`WfEPROMSysInit` + `NICInitAsicFromEEPROM`）
- `WfPhyInit()`：PHY/BBP 初始化（`NICInitBBP`）

### 2.4 hdev_ctrl 设备控制

`hdev_ctrl.c` 实现了 `struct hdev_ctrl` 控制器，作为 RTMP_ADAPTER 与底层硬件之间的抽象层：

#### 核心结构
```c
struct hdev_ctrl {
    VOID *priv;              // 指向 RTMP_ADAPTER
    struct hdev_ops *hdev_ops;  // 硬件操作函数指针集
    struct radio_dev rdev;   // Radio 设备
    struct HwResourceCfg HwResourceCfg; // 硬件资源（PhyCtrl 等）
    // ... 更多资源
};
```

#### 操作集（hdev_ops）
通过 `hif_core_ops_register()` 注册，包含：
- `get_bssidx` / `get_mac_dev` / `get_mac_dev_by_bss`
- `set_chan` / `radio_info` / `radio_state` / `set_radio_state`
- `add_interface` / `remove_interface` / `start` / `stop`
- `add_bmc_sta` / `init_rro_addr_elem_by_seid`
- `set_wed_rmvl_per_sta` / `set_wed_pn_check` — **WED 集成**
- `mcu_tx` — MCU 命令发送
- MLD 相关：`add_mld` / `remove_mld` / `mld_add_link` / `mld_remove_link`

#### 关键 API
- `HcAcquireRadioForWdev()` / `HcReleaseRadioForWdev()`：为 wdev 获取/释放 Radio 资源
- `hc_radio_res_request()`：请求 Radio 资源（频道切换），通过 `rc_radio_equal()` 判断是否需要实际切换
- `HcGetBandByWdev()`：获取 wdev 所在 band
- `HcSetRadioCurStatByWdev()`：设置 Radio 状态
- `AndesSendCmdMsg()`：MCU 命令发送入口（检查 SER 状态，SER 期间拒绝命令）

#### SER 期间的命令阻塞
```c
// hdev_ctrl.c:147
NDIS_STATUS AndesSendCmdMsg(PRTMP_ADAPTER ad, struct cmd_msg *msg) {
    if (IsStopingPdma(&ad->ErrRecoveryCtl)) {
        // SER 期间，直接释放命令并返回失败
        AndesForceFreeCmdMsg(msg);
        return NDIS_STATUS_FAILURE;
    }
    // ...
}
```

---

## 3. ASIC 抽象层

### 3.1 cmm_asic.c — 通用 ASIC 接口

cmm_asic.c 是 ASIC 操作的**抽象分发层**，所有 Asic* 函数都通过 `hc_get_arch_ops()` 获取底层操作集然后调用：

```c
// 典型模式
VOID AsicSwitchChannel(RTMP_ADAPTER *pAd, UCHAR band_idx, ...) {
    RTMP_ARCH_OP *arch_ops = hc_get_arch_ops(pAd->hdev_ctrl);
    if (arch_ops->archSwitchChannel)
        arch_ops->archSwitchChannel(pAd, SwChCfg);
}
```

#### 提供的抽象接口类别
1. **统计**：`AsicGetCrcErrCnt`、`AsicGetCCACnt`、`AsicGetChBusyCnt`
2. **信道**：`AsicSwitchChannel`（含 6G PSD 限制、AFC 支持）
3. **保护**：`AsicUpdateProtect`（V1/V2 两种更新方式）、`AsicUpdateRtsThld`
4. **WMM**：`AsicSetWmmParam`、`AsicSetEdcaParm`（统一/非统一命令路径）
5. **时序**：`AsicSetSlotTime`、`AsicSetPreTbtt`、`AsicSetGPTimer`、`AsicGetTsfTime`
6. **密钥**：`AsicAddSharedKeyEntry`
7. **电源**：`AsicSleepAutoWakeup`、`AsicWakeup`
8. **WTBL**：通过 `arch_ops` 操作 WCID 表
9. **MAC 地址**：`MtAsicSetMbssWdevIfAddrGen2`（多 BSSID 地址生成，含 band 间冲突避免）
10. **TWT**：`mt_asic_twt_agrt_update`（HE/AX TWT 协商）

### 3.2 cmm_asic_mt_fmac.c — FMAC 路径 ASIC 操作

直接操作 MAC/PHY 寄存器的 ASIC 实现（不走 FW 命令）：

- `MtfAsicSwitchChannel`：通过 `ops->ChipSwitchChannel` 切换信道
- `MtfAsicSetRxFilter`：直接写 `RMAC_RFCR_BAND_0/1` 寄存器
- `MtfAsicGetRxStat`：直接读 MIB/PHY 寄存器获取 RX 统计
- `MtfAsicSetMbssLPOffset`：多 BSSID LPON 偏移设置（TBTT/Pre-TBTT 中断）
- `MtfAsicSetExtTTTTLPOffset`：扩展 TTTT 偏移
- `mtf_asic_rts_on_off` / `mtf_asic_set_agglimit`：RTS/聚合限制
- Air Monitor 支持（SMESH 配置、MUAR 表管理）
- TSSI/DPD 控制（ATE 模式）

### 3.3 cmm_asic_mt_fw.c — 固件命令 ASIC 操作

通过 MCU 固件命令实现 ASIC 操作，支持统一命令（UNI_CMD）和扩展命令（EXT_CMD）双路径：

- `MtAsicSetDevMacByFw`：DevInfo 更新（UniCmdDevInfoUpdate / CmdExtDevInfoUpdate）
- `MtAsicSetBssidByFw`：BSS Info 更新
- `MtAsicSetStaRecByFw`：StaRec 更新
- `MtAsicUpdateRxWCIDTableByFw`：WTBL 更新（TLV 格式，含 Generic/Rx/HT/VHT/TxPs/HdrTrans/SecurityKey/RDG/SMPS/BF/SPE 等 tag）
- `MtAsicUpdateBASessionByFw`：BA 会话管理
- `MtAsicAddRemoveKeyTabByFw`：密钥安装（统一命令时通过 StaRec INSTALL_KEY_FEATURE）
- `MtAsicGetTxTscByFw`：获取 TX TSC（GTK/IGTK/BIGTK PN）

**统一命令选择逻辑**：所有函数都检查 `pChipCap->uni_cmd_support`，为 TRUE 走 UniCmd 路径，否则走 ExtCmd 路径。

### 3.4 cmm_chip.c / cmm_chip_mt.c — 芯片级抽象

**cmm_chip.c** 是 `RTMP_CHIP_OP` 操作集的 wrapper 层：
- `chip_cmd_tx`：MCU 命令发送
- `chip_fw_init`：固件初始化
- `chip_eeprom_read16` / `chip_eeprom_read_with_range`：EEPROM 读取
- `chip_ra_init`：RA 初始化
- `chip_tx_bf_init`：TXBF 初始化
- `chip_dump_ser_stat`：SER 状态 dump
- `chip_do_extra_action`：芯片特定额外操作
- `chip_fill_key_install_cmd`：密钥安装命令填充
- `chip_set_rro_timeout` / `chip_set_rro_rss_map`：RRO 配置
- `chip_determine_mlo_type` / `chip_determine_hmlo_support`：MLO 类型判定

**cmm_chip_mt.c** 包含 MT 芯片特定的 ASIC 实现（与 cmm_asic.c 的关系：cmm_asic.c 是 arch_ops wrapper，cmm_chip_mt.c 通过 FW 命令实现）。

---

## 4. SER 恢复管理器

### 4.1 SER 检测

SER 检测由固件触发，通过中断通知主机：

1. **触发入口**：`RTMP_MAC_REcovery()`（hw_ctrl_cmd.c:759）
   - 固件通过中断报告错误状态（`Status & ERROR_DETECT_MASK`）
   - 检查 `ser_func_state` 是否为 `RTMP_TASK_STAT_RUNNING`
   - 若新状态与当前 `ser_status` 不同，更新状态并唤醒 `ser_task`

2. **PDMA 停止检测**：`IsStopingPdma()`（hw_ctrl_cmd.c:792）
   - HWIFI_SUPPORT 时通过 `ser_is_idle_state()` 判断
   - 非 IDLE 状态时所有 MCU 命令被拒绝（`AndesSendCmdMsg` 中检查）

3. **FE（Front-End）错误检测**（MTK_FE_RESET_RECOVER）：
   - `mtk_fe_event()` notifier 监听 4 种 FE 事件：
     - `MTK_FE_START_RESET`：触发 `FE_WDMA_RESET` / `SER_FE_STOP`
     - `MTK_FE_RESET_DONE`：触发 `SER_LV_1_0` 恢复
     - `MTK_FE_STOP_TRAFFIC` / `MTK_FE_START_TRAFFIC`：流量控制

### 4.2 SER 分级恢复

SER 定义 4 个恢复级别（`ser_mngr.h`）：

| 级别 | 值 | 含义 | 处理函数（MT7992） |
|------|-----|------|-------------------|
| `SER_LV_0_0` | 0 | 最低级恢复（仅日志） | `mt7992_ser_0_0_v1` — 仅打印日志 |
| `SER_LV_0_5` | 5 | WiFi 子系统重置 | `mt7992_ser_0_5_v1` — 调用 `wf_reset_func()` |
| `SER_LV_1_0` | 10 | L1 SER（PDMA 重置） | `mt7992_ser_1_0_v1` — 完整 L1 恢复流程 |
| `SER_LV_10_0` | 100 | ETH handler 恢复 | `mt7992_ser_10_0_v1` — `SER_SET_ETH_HANDLER_RECOVER` |

**FE Reset**（`FE_RESET=50, FE_WDMA_RESET=51`）：
- `mt7992_fe_reset`：停止/启动 WiFi 流量
- `mt7992_fe_wdma_reset`：WDMA 重置

### 4.3 SER 恢复流程（L1.0 详细）

`mt7992_ser_1_0_v1` 实现了完整的状态机（7 个状态 + T0~T7 时间戳）：

```
SER_LV_1_0_STATE_STOP_IDLE (初始)
  │ 事件: SER_LV_1_0_EVT_STOP_PDMA
  ├─ 清除 fRTMP_ADAPTER_START_UP | fRTMP_ADAPTER_MCU_SEND_IN_BAND_CMD
  ├─ tm_exit() — 退出 tasklet 管理
  ├─ ser_ack_event(PDMA0_STOP_DONE) — 通知 N9 PDMA0 已停止
  ├─ asic_ser_handler(IO_SWITCH, 0/1) — 暂停/恢复 MMIO
  ├─ 延时 100ms 等待 HW reset
  └─ 递归调用自身进入下一状态
     ↓
SER_LV_1_0_STATE_STOP_IDLE_DONE
  │ (FE_RESET 时先走 STOP_PDMA0_PRE 等待 FE reset done)
  └─ 转换到 STOP_PDMA0
     ↓
SER_LV_1_0_STATE_STOP_PDMA0
  │ 事件: SER_LV_1_0_EVT_RESET_DONE
  ├─ qm_exit_perband() — 退出队列管理
  ├─ asic_ser_handler(SET_DMA_TK, 0/1) — DMA token 重置
  │  └─ 失败时设置 need_reset + notify_fe（触发 FE WDMA 重置）
  ├─ qm_init_perband() — 重新初始化队列
  ├─ tm_init() — 重新初始化 tasklet
  ├─ 恢复 fRTMP_ADAPTER_START_UP | fRTMP_ADAPTER_MCU_SEND_IN_BAND_CMD
  ├─ ser_ack_event(PDMA0_INIT_DONE) — 通知 N9 PDMA0 已重新初始化
  └─ 转换到 RESET_PDMA0
     ↓
SER_LV_1_0_STATE_RESET_PDMA0
  │ 事件: SER_LV_1_0_EVT_RECOVERY_DONE
  ├─ ser_ack_event(PDMA0_RECV_DONE) — 通知 N9 恢复完成
  └─ 转换到 WAIT_N9_NORMAL
     ↓
SER_LV_1_0_STATE_WAIT_N9_NORMAL
  │ 事件: SER_LV_1_0_EVT_N9_NORMAL_STATE
  ├─ ba_refresh_bar_all() — 向所有 STA 发送 BAR
  ├─ UpdateBeaconHandler(ALL_AP_RENEW) — 更新所有 AP 的 Beacon
  ├─ 释放 SER 超时定时器
  ├─ asic_ser_handler(L1_START_END, 0) — 结束 L1 SER
  └─ 转换回 STOP_IDLE（恢复完成）
  
  │ 事件: SER_LV_1_0_EVT_STOP_PDMA (异常重入)
  └─ 转换到 EVENT_REENTRY → 重新开始 SER
```

**SER 超时监控**：
- 启动时设置 5s 超时定时器（`SER_LV_1_0_TIMEOUT = 5000ms`）
- `ser_l1_timeout()` 检查 SER 是否卡住，若非 IDLE 状态则调用 `ShowSerProc2()` 打印调试信息

### 4.4 SER 与 WARP/WED 联动

1. **WED 集成**（hdev_ctrl.c）：
   - `hc_set_wed_rmvl_per_sta()`：设置 WED per-sta VLAN remove
   - `hc_set_wed_pn_check()`：设置 WED PN 检查
   - 这些通过 `hdev_ops` 回调实现，由底层 MAC 驱动注册

2. **FE Reset 联动**（hw_ctrl_basic.c:337）：
   - `mtk_fe_event()` 通过 `register_netdevice_notifier()` 注册
   - FE 重置时先停止 WiFi 流量，再通过 SER L1.0 恢复
   - `ser_ack_event()` 中 FE 相关事件（>BIT(10)）通过 `call_netdevice_notifiers()` 通知 FE 子系统
   - 事件包括：`FE_WIFI_RESET_DONE`、`FE_WIFI_TARFFIC_DONE`、`FE_WIFI_TARFFIC_DONE_FAIL`、`FE_WIFI_WDMA_FAIL_RESET`

3. **WF Reset**（`WF_RESET_SUPPORT`）：
   - `wf_reset_func()`：关闭所有 netdev → conninfra power off/on → `asic_wf_subsys_reset()` → 重新打开 netdev
   - 由 `SER_LV_0_5` 触发，是比 L1.0 更重的恢复
   - 统计 WM/WA/WO 三种 WDT 超时计数

### 4.5 SER 调试接口

1. **状态查询**：
   - `ser_get_curr_state(ad)`：获取当前 SER 状态
   - `ser_is_idle_state(ad)`：判断是否在 IDLE 状态
   - `ErrRecoveryCurStage()`：获取恢复阶段

2. **时间日志**：
   - T0~T7 共 8 个时间戳，记录 SER 各阶段耗时
   - `_ser_dump_timelog()` / `ser_dump_timelog()`：打印时间日志
   - `SerTimeLogDump()`（hw_ctrl.c:1074）：打印 us 级时间差

3. **状态 dump**：
   - `ser_dump_ser_stat()`：通过芯片特定函数 dump SER 相关寄存器
   - MT7992 dump 的寄存器包括：SER_STATUS、PLE_ERR、PSE_ERR、WFDMA_ERR、WISR6/7 等
   - DMA CR 包括：WM↔WA CIRQ、Host↔WM WFDMA 中断状态

4. **统计**：
   - `Show_HwCtrlStatistic_Proc()`：打印 HwCtrl 命令统计（每条命令的 RfCnt）
   - `hwctrl_queue_len()`：获取命令队列长度
   - `hwctrl_cmd_q_empty()`：等待命令队列和 TX 命令队列清空（100ms × 100 超时）

5. **系统重置**：
   - `ser_sys_reset()`：在 `SDK_TIMER_WDG` 支持时触发 `panic()` 重启系统

---

## 5. 硬件初始化序列

### 5.1 power on → firmware → calibration

完整启动序列（综合 hwifi_main.c + hw_init.c）：

```
物理设备注册
  └─ physical_device_add_main_device()
      ├─ physical_device_init_device()
      │   ├─ wifi_sys_init()
      │   ├─ physical_device_chip_init() — 芯片 cap 初始化
      │   ├─ hwifi_update_hw_cap() — 更新 HW 能力
      │   ├─ qm_init() — 队列管理初始化
      │   ├─ load_dev_l1profile() — 加载 L1 profile
      │   └─ load_physical_device_profile() — 加载设备 profile
      └─ wf_reset_init() — WF Reset 线程初始化

MAC 适配器注册
  └─ physical_device_add_mac_adapter()
      └─ ad->physical_dev = device; ad->MacTab = &device->mac_table;

接口启动 (hwifi_start)
  ├─ HwCmdThreadInit() — 命令线程
  ├─ mac_dev->ops->start() — MAC 硬件启动 + FW 加载
  ├─ HWCtrlOpsReg() — 注册 V1/V2 ops
  ├─ WfMacInit() — MAC 寄存器初始化
  │   ├─ AsicDMASchedulerInit()
  │   ├─ mac_init() → ops->AsicMacInit() + AsicAutoFallbackInit() + AsicSetMacMaxLen()
  │   ├─ asic_init_wtbl(TRUE)
  │   ├─ AsicRxHeaderTransCtl() — RX Header Translation
  │   ├─ AsicAutoBATrigger() — BA 自动触发
  │   ├─ uni_cmd_set_nic_cap_query() — NIC 能力查询
  │   ├─ chip_do_extra_action(PROFILE_CORRECT)
  │   ├─ chip_set_rro_timeout() / chip_set_rro_rss_map()
  │   └─ chip_init_hw_ring_setting()
  ├─ WfEPROMSysInit() — EEPROM/Efuse 读取
  │   └─ NICReadEEPROMParameters()
  │       ├─ ops->eeinit() — EEPROM 初始化
  │       ├─ RTMP_CAL_FREE_IC_CHECK / RTMP_CAL_FREE_DATA_GET
  │       ├─ ops->merge_RF_lock_parameter()
  │       ├─ Pre-Cal 数据加载（Group/DPD）
  │       ├─ chip_pa_lna_set() / chip_tssi_set()
  │       ├─ MtCmdEfusBufferModeSet() — 发送 Efuse 到 FW
  │       ├─ MAC 地址读取（按 band 分区）
  │       ├─ RSSI/LNA 增益读取
  │       ├─ 频率偏移读取
  │       ├─ TX 功率读取
  │       └─ Band info 读取
  ├─ hwifi_init_radio() — Radio 状态初始化
  ├─ RTMPSetSkuParam() / RTMPSetBackOffParam() — SKU/Backoff 表
  └─ physical_device_proc_handle_init() — PD 线程/工作队列/定时器

PHY 初始化
  └─ WfPhyInit() → NICInitBBP() → pAd->phy_op->bbp_init()
      └─ MTBbpInit() → ops->AsicBbpInit()
```

### 5.2 EEPROM/efuse 读取

**eFuse 读取机制**（ee_efuse.c）：
1. **寄存器级读取**：`eFuseReadRegisters()` / `EfusePhysicalReadRegisters()`
   - 通过 `MT_EFUSE_CTRL` 寄存器控制：写地址 → KICK=1 → 轮询 KICK=0 → 读 `MT_EFUSE_RDATA0~3`
   - 逻辑视图（MODE=0）和物理视图（MODE=1）两种读取模式
   - 16 字节对齐，4 字节粒度

2. **FW 命令读取**（新芯片）：`rtmp_ee_efuse_read16()` / `rtmp_ee_efuse_write16()`
   - 通过 `MtCmdEfuseAccessRead/Write` FW 命令操作

3. **eFuse 写入**：`eFuseWriteRegisters()`
   - 逻辑地址映射表管理
   - 块分配与回收（`EFUSE_USAGE_MAP_START` ~ `EFUSE_USAGE_MAP_END`）
   - 写入后验证，失败时重新分配块

4. **EEPROM 参数解析**（eeprom.c）：
   - `NICReadEEPROMParameters()`：主入口
   - 读取内容：MAC 地址（按 band 分区：BAND0/BAND1/BAND2 各 6 字节）、RSSI 偏移、LNA 增益、频率偏移、TX 功率、Country Region、Band Select、Antenna 信息、LED 配置
   - Pre-Cal 数据加载：Group Pre-Cal、DPD 2G/5G/6G Pre-Cal
   - CONNAC EFUSE 格式：`rtmp_eeprom_info_extract()` 提取结构化 efuse 信息（Sys/WfCmm/WfPath/TxPwr/IBf/DelayComp 各类参数）

5. **E2PAccessMode** 支持多种访问模式：
   - `E2P_FLASH_MODE`：Flash 存储
   - `E2P_BIN_MODE`：BIN 文件
   - eFuse 模式：直接读硬件

### 5.3 GreenAP

GreenAP 是 MIMO PS（MIMO Power Save）节能机制，当所有连接的 STA 都只需要单流时，AP 可以关闭多余的 RF 链路以节能。

#### 判定规则（greenap_rule_1~5）
- **B/G 模式**（rule_1）：CCK/OFDM → 检查 BF → 允许 GreenAP
- **HT 模式**（rule_2）：HTMIX/GreenField + MCS≤8（单流）→ 检查 BF → 允许
- **VHT 模式**（rule_3）：VHT + 1SS + 无 160/80+80 → 检查 BF → 允许
- **HE 模式**（rule_4）：HE + 1SS + 无 MU-UL-MIMO → 检查 BF → 允许
- **EHT 模式**（rule_5）：EHT + 1SS（20M 或 80M）→ 检查 BF → 允许

#### BF 检查（TXBF_SUPPORT 时）
- AP eBF + STA eBF → 不允许 GreenAP（需要多链路做 BF）
- AP iBF → 不允许 GreenAP
- 其他情况 → 允许 GreenAP

#### 启用/禁用
- `enable_greenap()`：设置 `HcSetGreenAPActive(TRUE)` + `RTMP_GREENAP_ON_OFF_CTRL` + PCIe ASPM L1 enable
- `disable_greenap()`：设置 `HcSetGreenAPActive(FALSE)` + PCIe ASPM L1 disable + `RTMP_GREENAP_ON_OFF_CTRL(FALSE)`
- 通过 `RTMP_GREENAP_ON_OFF_CTRL` 命令经 HwCtrl 队列发送

#### 触发时机
- 接口 up/down：`greenap_check_when_if_down_up()`
- AP BSS 变化：`greenap_check_when_ap_bss_change()`
- Peer 连接/断开：`greenap_check_peer_connection_at_link_up_down()`
- 扫描 suspend/resume：`greenap_suspend()` / `greenap_resume()`

---

## 6. Spatial Reuse (sr_cmd.c)

sr_cmd.c (13,376 行) 是 802.11ax Spatial Reuse 功能的完整实现：

### SR 版本
- **SR V1**：MT7915
- **SR V2**：MT7986/Bellwether/MT7990/MT7992/MT7993（本设备使用 V2）

### 主要功能
1. **SR Enable/Mode/SD 控制**：
   - `SrMbssInit()`：从 profile 读取 SREnable/SRMode/SRSDEnable/SRDPDEnable 并通过 UniSrCmd 发送到 FW
   - `SrDisSrBfrConnected()`：STA 连接前临时禁用 SR，连接后恢复

2. **SR 参数配置**：
   - PD threshold（-62 ~ -110 dBm）
   - PD min（-127 ~ 0 dBm）
   - Period offset（0 ~ 63）
   - OBSS TX power reference（0 ~ 30 dBm）
   - SR condition period limit（0 ~ 255）
   - RCPI threshold

3. **SR Scene Detection**：
   - 500ms 周期检测
   - OBSS 响应时间 100us
   - OBSS airtime 阈值 50.0%
   - 拥塞阈值 80.0%

4. **SRG Bitmap 管理**：
   - SRG（Spatial Reuse Group）位图设置
   - Self SRG info / Mesh SRG bitmap
   - MAP topology 支持

5. **BSS Color 关系**：
   - SR 与 802.11ax BSS Color 密切相关
   - SR 通过 BSS Color 区分重叠 BSS
   - `ENUM_WH_SR_SIGA_FLAG_T`：PSR_DISALLOW、SR_RESTRICTED、SR_DELAYED、PSR_AND_NON_SRG_OBSS_PD_PROHIBITED

6. **APCLI 模式**：
   - `SrSwitchToApCliMode()`：APCLI 模式下禁用 SR

### 命令路径
- 统一命令：`UniSrCmd()`（WIFI_UNIFIED_COMMAND 时）
- 扩展命令：`SrCmd()`（非统一命令时）

---

## 7. 共存 (coex.c)

coex.c 是一个**空文件**（仅 25 行，只有版权头），实际的共存逻辑已移至其他位置：
- WiFi/MD 共存：在 hw_ctrl_cmd.c 中通过 `HW_WIFI_COEX_APCCCI2FW` / `HW_QUERY_LTE_SAFE_CHANNEL` 命令处理
- 蓝牙/WiFi 共存：MT7992 无集成蓝牙，此功能不影响设备运行
- 共存相关的 APCCCI 消息通过 `SendApccci2fwMsg()` 发送到 FW

---

## 8. 物理设备管理

### 8.1 physical_device.c — 设备管理

`struct physical_device` 是整个 WiFi 子系统的顶层容器：

```c
struct physical_device {
    void *hw_dev;           // 硬件设备指针
    u32 chip_id;            // 芯片 ID (0x7992)
    u32 hw_id;              // 硬件实例 ID
    u8 device_idx;          // 设备序号
    u8 band_num;            // band 数量
    LIST_HEADER mac_ad_list; // MAC 适配器链表
    struct _RTMP_CHIP_CAP chip_cap; // 芯片能力
    struct mac_table mac_table; // 共享 MAC 表
    struct wifi_sys_info wifi_sys_info; // WiFi 系统信息
    struct ErrRecoveryCtl;  // SER 恢复控制
    RTMP_OS_TASK pd_thread_task; // PD 线程
    struct workqueue_struct *ph_dev_wq; // PD 工作队列
    RTMP_TIMER pd_main_timer; // PD 主定时器
    // ... 更多资源
};
```

#### 设备生命周期
1. `physical_device_init()`：初始化设备链表
2. `physical_device_add_main_device()`：创建物理设备节点
   - 分配 `physical_device_node`
   - `physical_device_init_device()`：初始化所有子模块（wifi_sys、QM、MAT、RED、profile、ba_ctl、entry_table）
3. `physical_device_add_mac_adapter()`：添加 MAC 适配器到设备
4. `physical_device_proc_handle_init()`：启动线程/工作队列/定时器
5. `physical_device_remove_mac_adapter()` / `physical_device_remove_main_device()`：清理

#### MAC 适配器查找
- `physical_device_get_mac_adapter_by_band()`：按 band 查找
- `physical_device_get_mac_adapter_by_dev_idx()`：按设备序号查找
- `physical_device_get_first_mac_adapter()`：获取第一个适配器
- `physical_device_get_first_up_mac_adapter()`：获取第一个活跃适配器
- `physical_device_get_mac_list_by_chip_hw_id()`：按 chip_id + hw_id 查找所有适配器

### 8.2 physical_device_thread.c — 设备线程

PD 线程处理低优先级周期性任务：

- 线程名：`DeviceTask_<device_idx>`
- 唤醒源：`physical_device_main_timer`（周期性，`TIMER_EXEC_INTV`）
- 每次最多处理 5 个数据项（`MAX_HANDLE_COUNT`）

#### 处理内容
1. **线程数据项**（tag-based dispatch）：
   - `MAIN_THREAD_SHOW_BCN_INFO_TAG`：显示 Beacon 信息

2. **周期性任务**（每 10 秒）：
   - FW 时间同步（`physical_device_trigger_fw_time_sync`）
   - WF Reset 心跳检查（`arch_ops->heart_beat_check`）
   - PMKID Cache 维护（`RTMPMaintainPMKIDCache`）
   - BSS ACQ 包数量查询（PBC 支持时）

3. **TxsCallback**：
   - `TxsCbListInit()` / `WaitTxsTOPeriodicHandler()`：TX 状态回调管理

### 8.3 physical_device_workq.c — 工作队列

PD 工作队列处理异步工作项（使用 Linux `workqueue` 机制）：

- 工作队列名：`ph_dev_wq`
- 延迟工作：`ph_dev_work`（`struct delayed_work`）
- 每次最多处理 10 个工作项（`MAX_HANDLE_COUNT`）

#### 工作项
- `MAIN_WORKQ_DEL_MAC_ENTRY_TAG`：异步删除 MAC 表条目（`MacTableDeleteEntry`）
- 通过 `physical_device_workq_add_job()` 添加工作项，支持立即调度或延迟调度

### 8.4 pp_cmd.c — Packet Puncture 命令

Packet Puncture (PP) 是 802.11be (Wi-Fi 7) 的前导码穿孔功能：

- `pp_mbss_init()`：从 profile 初始化 PP（`pp_enable`：0=禁用, 1=启用, 2=FBW 模式）
- `pp_black_list_init()`：PP 黑名单初始化（EHT 支持）
- `set_pp_cap_ctrl()`：设置 PP 能力控制（band/auto_mode/ctrl/bitmap/mgmt/csa）
- `set_pp_mu_ctrl_proc()`：PP MU 控制（DL-MUMIMO/UL-MUMIMO/DL-OFDMA/UL-OFDMA）
- `pp_mu_ctrl_init()`：从 wdev 配置初始化 PP MU 控制
- `change_pp_cap_proc()`：修改 PP 能力
- `set_pp_alg_ctrl()`：PP 算法控制（定时器间隔、阈值 X2~X8）

#### 命令路径
- 统一命令：`UniCmdPPCapCtrl()` / `UniCmdPPAlgCtrl()`
- 扩展命令：`pp_cmd_cap_ctrl()`（通过 `EXT_CMD_ID_PP_CTRL`）

---

## 9. 编译/运行时影响分析

### 对 MT7992 设备的影响

1. **SER 恢复**：MT7992 使用 `mt7992_ser_1_0_v1` 等 SER 函数，支持 L0.0/L0.5/L1.0/L10.0 四级恢复
2. **WF Reset**：支持 WiFi 子系统重置（conninfra power cycle + asic_wf_subsys_reset）
3. **FE Reset**：支持 MTK FE（Front-End）重置联动（需要 `MTK_FE_RESET_RECOVER`）
4. **SR V2**：MT7992 使用 SR V2 实现，支持完整的 Spatial Reuse 功能
5. **PP**：支持 Packet Puncture（Wi-Fi 7 前导码穿孔）
6. **WED**：通过 `hdev_ops` 支持 WED（Wireless Ethernet Dispatch）集成
7. **RRO**：支持 HW RRO（Rx Reorder Offload），通过 `chip_set_rro_timeout` / `chip_set_rro_rss_map` 配置
8. **Pre-Cal**：支持 Group Pre-Cal 和 DPD 2G/5G Pre-Cal 数据加载
9. **V2 Ops**：MT7992 使用 `HWCTRL_OP_TYPE_V2`，支持 BMC 双路 StaRec、6G、wifi_cert 模式

### 关键编译宏
- `MT7992`：芯片特定代码路径
- `ERR_RECOVERY`：SER 支持
- `WF_RESET_SUPPORT`：WF Reset 支持
- `MTK_FE_RESET_RECOVER`：FE Reset 联动
- `WIFI_SYS_FW_V2`：V2 ops
- `WIFI_UNIFIED_COMMAND`：统一命令支持
- `CFG_SUPPORT_FALCON_SR`：SR 支持
- `CFG_SUPPORT_FALCON_PP`：PP 支持
- `GREENAP_SUPPORT`：GreenAP 支持
- `DOT11_EHT_BE`：Wi-Fi 7 (EHT) 支持
- `HWIFI_SUPPORT`：hwifi MAC 层适配

---

## 10. 排障索引

### SER 相关
| 症状 | 检查点 | 相关函数/文件 |
|------|--------|-------------|
| WiFi 卡死无响应 | SER 状态是否非 IDLE | `ser_get_curr_state()`, `ShowSerProc()` |
| SER 恢复失败 | T0~T7 时间戳，哪个阶段超时 | `ser_dump_timelog()`, `SerTimeLogDump()` |
| SER 频繁触发 | SER 状态寄存器 | `ser_dump_ser_stat()`, mt7992_dump_ser_stat |
| MCU 命令失败 | 是否在 SER 期间 | `IsStopingPdma()`, `AndesSendCmdMsg()` |
| SER 后 STA 断连 | BAR 是否发送 | `ba_refresh_bar_all()` |
| SER 后 Beacon 异常 | Beacon 是否更新 | `UpdateBeaconHandler(BCN_UPDATE_ALL_AP_RENEW)` |
| SER 卡在 WAIT_N9_NORMAL | N9 是否恢复正常 | `SER_LV_1_0_EVT_N9_NORMAL_STATE` 事件 |
| FE Reset 联动失败 | notify_fe 标志 | `atomic_read(&pErrRecoveryCtrl->notify_fe)` |
| WF Reset 后接口不恢复 | wdev_list_backup 状态 | `wf_reset_func()`, `PD_SET_WF_RESET_IN_PROGRESS` |

### HwCtrl 命令相关
| 症状 | 检查点 | 相关函数 |
|------|--------|---------|
| 命令超时 | HwCtrlQ 队列长度 | `Show_HwCtrlStatistic_Proc()`, `hwctrl_queue_len()` |
| 命令未执行 | 线程状态 | `HwCtrlQ.CmdQState` |
| 接口无法 up | WIFISYS_OPEN 返回值 | `HW_WIFISYS_OPEN()`, `wifi_sys_queue_work()` |
| RCU stall | 命令处理过多 | `HWCTRL_QUE_SCH` (16 条后 schedule) |

### 硬件初始化相关
| 症状 | 检查点 | 相关函数 |
|------|--------|---------|
| MAC 地址错误 | EEPROM MAC 读取 | `NICReadEEPROMParameters()`, band 分区 |
| 功率异常 | EEPROM TX 功率/SKU | `rtmp_read_txpwr_from_eeprom()`, `RTMPSetSkuParam()` |
| EEPROM 读取失败 | E2PAccessMode | `PD_GET_E2P_ACCESS_MODE()` |
| eFuse 块耗尽 | eFuse 空闲块数 | `set_eFuseGetFreeBlockCount_Proc()` |
| Pre-Cal 加载失败 | DoPreCal 位 | `PRECAL_INDICATION_BYTE` |
| RF Lock Down | RF lock down 标志 | `chip_check_rf_lock_down()` |

### GreenAP 相关
| 症状 | 检查点 | 相关函数 |
|------|--------|---------|
| GreenAP 不生效 | cap/allow/suspend 状态 | `greenap_show()`, `greenap_get_capability()` |
| GreenAP 频繁切换 | STA BF 能力 | `greenap_bf_check()` |
| 性能下降 | GreenAP 是否误启用 | `IsHcGreenAPActive()` |

### SR 相关
| 症状 | 检查点 | 相关函数 |
|------|--------|---------|
| SR 不生效 | SREnable profile 设置 | `SrMbssInit()`, `pAd->CommonCfg.SREnable` |
| SR 连接问题 | DisSrBfrConnected 状态 | `SrDisSrBfrConnected()` |
| SR 场景检测 | 检测定时器/阈值 | `SR_SCENE_DETECTION_*` 宏 |
