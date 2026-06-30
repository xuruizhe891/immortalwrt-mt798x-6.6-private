# HwCtrl 硬件控制层深度技术文档

> 基于 MediaTek WiFi 7 (MT7992) 驱动源码逐行阅读分析
>
> 源路径: `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/`
>
> 文档版本: v1.0 | 生成日期: 2026-06-30

---

## 目录

1. [架构总览](#1-架构总览)
2. [ASIC 寄存器读写封装层次](#2-asic-寄存器读写封装层次)
3. [EEPROM/EFUSE 完整读取流程](#3-eepromefuse-完整读取流程)
4. [芯片初始化与能力查询（MT7992）](#4-芯片初始化与能力查询)
5. [HwCtrl 命令队列与线程模型](#5-hwctrl-命令队列与线程模型)
6. [物理设备生命周期管理](#6-物理设备生命周期管理)
7. [速率控制（RA）算法决策树](#7-速率控制算法决策树)
8. [发射功率控制链路](#8-发射功率控制链路)
9. [SER 系统错误恢复](#9-ser-系统错误恢复)
10. [蓝牙共存与 GreenAP 节能](#10-蓝牙共存与-greenap-节能)
11. [PHY 层与 PHY 状态机](#11-phy-层与-phy-状态机)
12. [HWIFI 核心抽象层](#12-hwifi-核心抽象层)
13. [关键数据结构附录](#13-关键数据结构附录)

---

## 1. 架构总览

### 1.1 分层架构

```
用户态配置接口 (iwpriv/iw)
    |
┌───────────────────────────────────────┐
│  hw_ctrl_cmd.c                        │  ← 对外命令封装 (RTMP_SET_LED_STATUS 等)
│  pp_cmd.c / sr_cmd.c                  │  ← 包处理器命令 / SR 命令
└───────────────┬───────────────────────┘
                │ HwCtrlEnqueueCmd()
┌───────────────▼───────────────────────┐
│  hw_ctrl.c / hw_ctrl_basic.c          │  ← 命令队列与分发线程 (HwCtrlThread)
│  HwCtrlCmdHandler → HwCtrlValidCmd    │
└───────────────┬───────────────────────┘
                │ Handler() 分发
┌───────────────▼───────────────────────┐
│  hdev_ctrl.c                          │  ← 硬件设备控制抽象层
│  hdev/hdev_basic.c / radio_ctrl.c     │
│  hdev/wmm_ctrl.c                      │
└───────────────┬───────────────────────┘
                │ hdev_ops→
┌───────────────▼───────────────────────┐
│  hw_ctrl_ops_v1.c / hw_ctrl_ops_v2.c  │  ← WiFi 系统操作接口版本
│  wifi_sys_open / link_up / peer_update│
└───────────────┬───────────────────────┘
                │ ops→
┌───────────────▼───────────────────────┐
│  cmm_asic.c (通用 ASIC 操作层)         │  ← 寄存器操作 (arch_ops)
│  cmm_asic_mt_fmac.c (MT FMAC 操作)    │
│  cmm_chip.c (芯片抽象层, chip_ops)     │
│  cmm_chip_mt.c (MT SoC 特定实现)       │
└───────────────┬───────────────────────┘
                │ MAC_IO_WRITE32 / PHY_IO_READ32
┌───────────────▼───────────────────────┐
│  MT7992 硬件寄存器 (MMIO 空间)          │
│  BN0_WF_xxx / BN1_WF_xxx              │
│  RO_BAND0_PHYCTRL_xxx                 │
│  LPON_TT0TPCR / RMAC_RFCR_BAND_0      │
└───────────────────────────────────────┘
```

### 1.2 核心运作流程

```
驱动加载
  → WfSysPreInit() → mt7992_init()
  → physical_device_create() → physical_device_chip_init()
  → WfMacInit() → mac_init() → AsicMacInit / AsicAutoFallbackInit
  → WfEPROMInit() → WfEPROMSysInit()
     → NICReadEEPROMParameters() → ops->eeinit()
     → MtCmdEfusBufferModeSet() (发送 EEPROM 到固件)
     → NICInitAsicFromEEPROM()
  → hwifi_start()
     → mac_dev→ops→set_fw_mode(WM_CPU)
     → mac_dev→ops→start() (启动硬件)
     → MtUniCmdFwBasicConfig()
     → HWCtrlOpsReg() → hw_ctrl_ops_v1/v2_register()
     → WfMacInit() (再次初始化 MAC)
     → WfEPROMSysInit() (再次初始化 EEPROM)
     → RTMPSetSkuParam() (加载 SKU 功率表)
```

---

## 2. ASIC 寄存器读写封装层次

### 2.1 三层调用链

```
cmm_asic.c (通用层)           → arch_ops→arch*()
    │                              │
    ├── AsicSwitchChannel()    → arch_ops→archSwitchChannel()
    ├── AsicSetWmmParam()      → arch_ops→archSetWmmParam() 或 archUniCmdSetWmmParam()
    ├── AsicUpdateProtect()    → arch_ops→archUpdateProtect()
    ├── AsicSetEdcaParm()      → arch_ops→archSetEdcaParm() 或 archUniCmdSetEdcaParm()
    ├── AsicSetSlotTime()      → arch_ops→archSetSlotTime() 或 archUniCmdSetSlotTime()
    ├── AsicAddSharedKeyEntry()→ arch_ops→archAddSharedKeyEntry()
    └── AsicGetTsfTime()       → arch_ops→archGetTsfTime()

cmm_asic_mt_fmac.c (MT 特定层)  → 直接 RW 寄存器
    │
    ├── MtfAsicSwitchChannel() → MAC_IO_WRITE32(RMAC_xxx)
    ├── MtfAsicSetRxFilter()   → MAC_IO_WRITE32(RMAC_RFCR_BAND_0/1)
    ├── mtf_asic_rts_on_off()  → BNx_WF_AGG_TOP_PCR1
    ├── mtf_asic_set_agglimit()→ BNx_WF_AGG_TOP_AALCR0 + (wmm_set << 2)
    ├── mtf_asic_set_rts_retrylimit() → BNx_WF_AGG_TOP_MRCR
    └── mtf_asic_set_rts_signal_ta()  → BNx_WF_TMAC_TOP_TCR0 / DUCR0
```

### 2.2 关键寄存器地址

在 `cmm_asic_mt_fmac.c` 中直接操作的寄存器：

| 寄存器宏 | 用途 | 位宽 |
|----------|------|------|
| `RMAC_RFCR_BAND_0` / `BAND_1` | RX 过滤器控制 | 32bit |
| `BN0_WF_AGG_TOP_PCR1` | RTS 阈值（包数+长度） | 32bit |
| `BN0_WF_AGG_TOP_AALCR0` + wmm_set | Aggregation 限制（每 AC 8bit） | 32bit |
| `BN0_WF_AGG_TOP_MRCR` | RTS 重试限制 (bit[12:8]) | 32bit |
| `BN0_WF_TMAC_TOP_TCR0` | TMAC 控制（RTS SIGTA 使能） | 32bit |
| `BN0_WF_TMAC_TOP_DUCR0` | Duration 控制（OPT_DUR_RTS_DATA） | 32bit |
| `BN0_WF_LPON_TOP_T0CR` | TSF 定时器控制 | 32bit |
| `BN0_WF_LPON_TOP_UTTR0/1` | TSF 时间低/高 32bit | 32bit |
| `LPON_TT0SBOR_CR_MAPPING_TABLE[]` | 多 BSSID TBTT 偏移（16个槽） | 32bit |
| `LPON_TT0TPCR` | TBTT 周期 | 32bit |
| `LPON_SBTOR1` | 子 BSSID TBTT 控制 | 32bit |
| `TMAC_B0BRR0` | BSSID 响应控制 (SPE_EN) | 32bit |
| `MIB_M0SDR3` / `MIB_M1SDR3` | FCS 错误计数 | [15:0] |
| `MIB_M0SDR10` / `MIB_M1SDR10` | MAC MDRDY 计数 | [25:0] |
| `MIB_M0SDR11` / `MIB_M1SDR11` | RX 长度不匹配计数 | [15:0] |
| `RO_BAND0_PHYCTRL_STS{0-5}` | PHY 统计（PD, SIG, FCS, MDRDY） | 32bit |
| `RO_BAND0_AGC_DEBUG_{2,4}` | AGC/RSSI/ACI 调试 | 32bit |

### 2.3 FMAC 寄存器读写封装

```c
// 宏封装
MAC_IO_WRITE32(hdev_ctrl, reg, value)  // 写 MAC 域寄存器
MAC_IO_READ32(hdev_ctrl, reg, &value)  // 读 MAC 域寄存器
PHY_IO_WRITE32(hdev_ctrl, reg, value)  // 写 PHY 域寄存器
PHY_IO_READ32(hdev_ctrl, reg, &value)  // 读 PHY 域寄存器
```

带外基址选择 (Band 0 vs Band 1):
```c
// 以 BN0/BN1 前缀区分
cr = (band_idx == BAND1)
    ? BN1_WF_AGG_TOP_PCR1_RTS0_PKT_NUM_THRESHOLD_ADDR
    : BN0_WF_AGG_TOP_PCR1_RTS0_PKT_NUM_THRESHOLD_ADDR;
```

### 2.4 HQA 统计寄存器查询表

`MtfAsicGetRxStat()` 函数提供了一个 `type` 索引的查找表，涵盖 `HQA_RX_STAT_*` 枚举值（24+ 项），分别读取 MIB 和 PHY 寄存器，支持双 Band (BAND0/BAND1) 独立查询。

---

## 3. EEPROM/EFUSE 完整读取流程

### 3.1 整体数据流

```
Flash 分区 (factory)
    │
    ▼ (kernel mtd_read / bin 文件)
physical_device→EEPROMImage[]  (完整 EEPROM 镜像, ≤64KB)
    │
    ├── ee_efuse.c: eFuseReadRegisters()  (逻辑→物理地址翻译, 16B 块对齐)
    │   │  通过 EFUSE_CTRL (0x580) 寄存器:
    │   │    EFSROM_AIN[25:16] = 逻辑地址 & 0xfff0
    │   │    EFSROM_MODE[7:6]  = 0 (逻辑模式)
    │   │    EFSROM_KICK[30]   = 1 (触发读取)
    │   │   Poll EFSROM_KICK == 0 (超时 500 次 × 2μs)
    │   │   读 EFUSE_DATA0-3 (0x590-0x59C) 或 MT_EFUSE_RDATA0
    │   │   偏移量对齐 → 小端移位提取目标 2 字节
    │   │
    │   └── 写流程 (EFSROM_MODE=3):
    │       读现有块 → 修改目标 2B → 写回 → KICK write
    │       逻辑地址不存在时: 从 USAGE_MAP 尾部向前搜索空槽
    │
    ├── ee_flash.c: RtmpFlashRead() / 二进制文件读取
    │
    ├── ee_prom.c: RT28xx_EEPROM_READ16()  → chip_eeprom_read16()
    │
    ├── ee_i2cprom.c: I2C EEPROM 访问（旧平台）
    │
    └── eeprom.c (高层解析):
        NICReadEEPROMParameters()
        ├── ops→eeinit(pAd)           // 芯片特定 EEPROM 初始化
        ├── ops→merge_RF_lock_parameter()  // 合并 EFUSE RF 锁定参数
        ├── ops→Config_Effuse_Country()    // 替换国家码
        ├── 读取 MAC 地址
        │   BAND0: EEPROM_BAND0_MAC0/1/2 (0x04-0x08)
        │   BAND1: EEPROM_BAND1_MAC0/1/2
        │   BAND2: EEPROM_BAND2_MAC0/1/2
        ├── 读取 EEPROM 版本号
        ├── 读取天线配置 (RxPath/TxPath/RfIcType)
        ├── rtmp_read_txpwr_from_eeprom()
        │   ├── ops→read_chl_pwr()      // 芯片特定信道功率读取
        │   ├── SINGLE_SKU_V2: InitSkuRateDiffTable()
        │   └── SINGLE_SKU: 读取 DefineMaxTxPwr, bSKUMode 判断
        ├── rtmp_read_bandinfo_from_eeprom()
        │   BAND_SELECT_BAND (bit位域: BAND0[0:1], BAND1[2:3], BAND2[4:5])
        └── rtmp_read_country_region_from_eeporm()
```

### 3.2 EFUSE 控制器寄存器 (EfuseReadRegisters)

EFUSE_CTRL 寄存器 (0x580):
```
[30]    EFSROM_KICK    = 1 触发操作, 硬件完成后清 0
[25:16] EFSROM_AIN     = 10-bit 物理地址 (16B 块对齐)
[7:6]   EFSROM_MODE    = 0 逻辑读, 1 物理读, 3 写
[5:0]   EFSROM_AOUT    = 逻辑→物理映射结果 (0x3f = 不存在)
```

EFUSE 物理读 (EfusePhysicalReadRegisters):
- MODE=1: 直接按物理地址读取, 不做逻辑映射
- 用于读取 Usage Map (块 45-47) 和物理数据验证

数据读取对齐 (16B 块, 4 个 32-bit 寄存器):
```
MT MAC 架构:       传统架构:
EFUSE_RDATA0  ← 低    EFUSE_DATA3 ← 低
EFUSE_RDATA1         EFUSE_DATA2
EFUSE_RDATA2         EFUSE_DATA1
EFUSE_RDATA3  ← 高    EFUSE_DATA0 ← 高
```

偏移计算: `efuseDataOffset = MT_EFUSE_RDATA0 + (Offset & 0xC)` 
字节提取: Little-endian `data >> (8 * (Offset & 0x3))`

### 3.3 CONNAC EFUSE 格式提取

`rtmp_eeprom_info_extract()` 调用芯片特定的 `eeprom_extract()` 操作，从 EEPROM raw image 中解析 CONNAC 格式的字段：

```
EfuseInfoAll {
    prSys:           系统级别参数 (Country 等)
    pr2G4Cmm/pr5GCmm: 2.4G/5G 公共参数
        - TEMP_TSSI (温度补偿 TSSI, 5G: 8 组/通道)
        - DYNAMIC_IPA_SWITCH
        - ELNA (外部 LNA 配置, 5G: 3 组)
        - THERMO_COMP (热补偿)
        - EPA_DPD
    pr2G4WFPath[]/pr5GWFPath[]: 每 WiFi 路径
        - FE_LOSS (前端损耗, 5G: 3 组/路径)
        - TSSI (发射信号强度指示, 5G: 8 组/路径)
        - PHY_POWER (PHY 功率)
        - TX_POWER_OFFSET (TX 功率偏移, 5G: 8 组)
        - DPD_G0 (DPD G0 参数, 4 组)
        - LNA_GAIN (LNA 增益, 8 组)
    prNTxPowerOffset: N-TX 功率偏移
    pr2G4TxPower/pr5GTxPower: 速率级 TX 功率
    pr2G4IBfParam/pr5GIBfParam: IBF 参数 (每频段多通道组)
    prDelayCompCtrl: 延迟补偿控制
    pr2G4RxLatency/pr5GRxLatency: RX 延迟值
}
```

### 3.4 MT7992 Pre-Cal 流程

```
EEPROM 0x52 → DoPreCal bits:
  Bit 2: GROUP_PRECAL_INDN_BIT (组预校准完成)
  Bit 4: DPD5G_PRECAL_INDN_BIT
  Bit 3: DPD2G_PRECAL_INDN_BIT

Flash/Bin 模式下:
  if (DoPreCal & GROUP_PRECAL_INDN_BIT):
    setPreCalTotal = cap→prek_ee_info.pre_cal_total_size
    循环:
      sendLength = min(剩余, PRE_CAL_SET_MAX_LENGTH)
      MtCmdSetGroupPreCal_7992(pAd, setPreCalIdx, sendLength)
      setPreCalIdx++, setPreCalTotal -= sendLength
```

### 3.5 EEPROM → 固件交付

```c
// hw_init.c: WfEPROMHwInit()
NICInitAsicFromEEPROM(pAd);

// eeprom.c: NICReadEEPROMParameters()
chip_pa_lna_set(pAd, ph_dev→EEPROMImage);  // 配置 PA/LNA
chip_tssi_set(pAd, ph_dev→EEPROMImage);    // 配置 TSSI
if (is_cal)
    MtCmdEfusBufferModeSet(pAd, PD_GET_EEPROM_TYPE(ph_dev));  // 发送 EEPROM 到固件
```

---

## 4. 芯片初始化与能力查询

### 4.1 芯片 ID 匹配

```c
// physical_device.c
struct chip_handle chip_handle_proc[] = {
    {NIC7990_PCIe_DEVICE_ID, mt7990_init_default},
    {NIC7992_PCIe_DEVICE_ID, mt7992_init_default},
    {NIC7993_PCIe_DEVICE_ID, mt7993_init_default},
    {0, NULL}
};

physical_device_chip_init(ph_dev):
    for (handle = chip_handle_proc; handle→chip_cap_init; handle++)
        if (ph_dev→chip_id == handle→chip_id)
            handle→chip_cap_init(ph_dev);  // 初始化芯片能力
```

### 4.2 系统预初始化 (hw_init.c)

```c
WfSysPreInit(pAd):
    if (IS_MT7990(pAd))  mt7990_init(pAd);
    if (IS_MT7992(pAd))  mt7992_init(pAd);
    if (IS_MT7993(pAd))  mt7993_init(pAd);
    wifi_sup_list_register(pAd, WIFI_CAP_CHIP);    // 注册芯片能力
    wifi_sup_list_register(pAd, WIFI_CAP_SEC);     // 注册安全能力
    wifi_sup_list_register(pAd, WIFI_CAP_FEATURE); // 注册特性能力
```

### 4.3 芯片操作回调表 (cmm_chip.c)

`cmm_chip.c` 是典型的门面模式 (Facade)，所有操作通过 `hc_get_chip_ops(hdev_ctrl)` 获取 `RTMP_CHIP_OP` 结构体后回调：

```c
// 操作类型及对应的 RTMP_CHIP_OP 字段:
芯片操作     → ops→eeread / ops→eeread_range       // EEPROM 读取
固件操作     → ops→FwInit                             // 固件初始化
速率控制     → ops→ra_init                            // RA 初始化
RSSI 获取    → ops→rssi_get                           // RSSI 读取
信道功率     → ops→read_chl_pwr                       // 信道功率表
PER 获取     → ops→sta_per_get                        // 每 STA PER
BF 初始化    → ops→TxBFInit                           // 波束成形初始化
命令发送     → ops→MtCmdTx / ops→ChipSwitchChannel   // 命令/信道切换
密钥填充     → ops→fill_key_install_cmd               // 密钥安装命令
MLO 类型     → ops→determine_mlo_type                 // MLO 类型判定
TWT 更新     → ops→twt_agrt_update                    // TWT 协议
Pre-Cal     → 芯片特定 Pre-Cal 加载 (MtCmdSetGroupPreCal_7992)
```

### 4.4 MT MAC 通用操作 (cmm_chip_mt.c)

- `MTRadioOn/Off()`: 通过 `RTMP_RADIO_ON_OFF_CTRL()` 发送 Radio 开关命令
- `MTMlmeLpEnter/Exit()`: PCIe 低功耗进入/退出
  - 进入: 停止队列 → 断开 STA → 关闭 Radio → 轮询 TX/RX 路径清空
  - 退出: 初始化 MCU → 打开 Radio → 恢复队列
- `MtAsicSetMbssWdevIfAddrGen2()`: 多 BSSID MAC 地址生成
  - `if_addr[0] |= 0x2` (本地管理位)
  - `if_addr[3] = (if_addr[3] & MacMask) | ((idx % 16) << 4)` (BSS 索引编码)
- `avoid_mac_addr_conflict()`: 多频段 MAC 地址冲突避免

---

## 5. HwCtrl 命令队列与线程模型

### 5.1 核心数据结构

```c
// hw_ctrl_basic.c
HwCmdQElmt {
    type:           HWCMD_TYPE_* (RADIO/PS/PERIPHERAL/SECURITY/HT_CAP)
    command:        HWCMD_ID_*
    buffer:         入参缓冲区指针
    bufferlength:   入参长度
    RspBuffer:      响应缓冲区指针
    RspBufferLen:   响应长度
    NeedWait:       是否同步等待
    ack_done:       Completion (等待用)
    CallbackFun:    异步回调函数
    CallbackArgs:   回调参数
    refcnt:         引用计数 (kref)
    pAd:            发起者 Adapter
    next:           队列链接
}

HwCmdQ {
    head:   队首
    tail:   队尾
    size:   当前长度
    CmdQState: RTMP_TASK_STAT_*
}

HW_CTRL_T {
    HwCtrlQ:        HwCmdQ
    HwCtrlQLock:    SpinLock
    HwCtrlTask:     RTMP_OS_TASK (线程句柄)
    TotalCnt:       总处理计数
    hwctrl_ops:     注册的 WiFi 系统操作 (wifi_sys_open/close/...)
    ser_task:       SER 任务 (ERR_RECOVERY)
    ser_lock:       SER 锁
    ser_times[]:    SER 时间戳数组
    block:          Starvation 调试块
}
```

### 5.2 线程主循环

```c
HwCtrlThread():
    while (CmdQState == RTMP_TASK_STAT_RUNNING):
        RtmpOSTaskWait(task)           // 等待唤醒
        HwCtrlCmdHandler(ph_dev)       // 批量处理

HwCtrlCmdHandler(ph_dev):
    qlen = pHwCtrl→HwCtrlQ.size
    while (qlen > 0):
        // 每处理 16 个命令主动调度一次 (防 RCU stall)
        if (process_cnt >= HWCTRL_QUE_SCH)
            OS_SCHEDULE()
        // 出队
        HwCtrlDequeueCmd(cmdq, &cmdqelmt)
        // 查找 handler
        Handler = HwCtrlValidCmd(cmdqelmt)  // 查 HwCmdTable[type][index]
        // 执行
        ntStatus = Handler(pAd, cmdqelmt)
        // 回调
        if (cmdqelmt→CallbackFun)
            cmdqelmt→CallbackFun(pAd, cmdqelmt→CallbackArgs)
        // 完成通知
        if (cmdqelmt→NeedWait)
            RTMP_OS_COMPLETE(&cmdqelmt→ack_done)
        os_kref_put(&cmdqelmt→refcnt, free_hwcmd)
```

### 5.3 命令入队

```c
HwCtrlEnqueueCmd(pAd, &HwCtrlTxd):
    os_alloc_mem(cmdqelmt)           // 分配命令元素
    cmdqelmt→NeedWait = txd.NeedWait
    RTMP_OS_INIT_COMPLETION(&ack_done) // 初始化完成量 (如果需等待)
    拷贝 txd.pInformationBuffer → cmdqelmt→buffer
    设置 command / type / callback
    入队: cmdq→tail→next = cmdqelmt; cmdq→size++
    RTCMDUp(HwCtrlTask)             // 唤醒线程

    if (NeedWait):
        RTMP_OS_WAIT_FOR_COMPLETION_TIMEOUT(&ack_done, wait_time)
        超时 = NDIS_STATUS_TIMEOUT
        成功 → 拷贝 RspBuffer 到调用者
```

### 5.4 命令表注册

```c
// hw_ctrl_basic.c: HWCtrlOpsReg()
switch (cap→hw_ops_ver) {
    case HWCTRL_OP_TYPE_V2:
        hw_ctrl_ops_v2_register(hwctrl_ops);  // WiFi 系统 V2 接口
        break;
    case HWCTRL_OP_TYPE_V1:
    default:
        hw_ctrl_ops_v1_register(hwctrl_ops);  // WiFi 系统 V1 接口
        break;
}
```

### 5.5 同步/异步命令分派示例

```c
// 同步等待 (需要响应数据): HW_GET_TSF()
HW_CTRL_TXD_BASIC(ad, HWCMD_TYPE_RADIO, HWCMD_ID_GET_TSF, sizeof(tsf_arg), &tsf_arg, HwCtrlTxd);
HW_CTRL_TXD_RSP(ad, sizeof(UINT32)*2, current_tsf, 0, HwCtrlTxd);
HwCtrlEnqueueCmd(ad, HwCtrlTxd);  // 阻塞等待 HwCtrlThread 处理完

// 异步 (fire-and-forget): RTMP_SET_LED_STATUS()
HW_CTRL_BASIC_ENQ(ad, HWCMD_TYPE_PERIPHERAL, HWCMD_ID_SET_LED_STATUS, sizeof(MT_SET_LED_STS), &led_sts);
```

---

## 6. 物理设备生命周期管理

### 6.1 设备列表管理

```c
// physical_device.c
static LIST_HEADER physical_device_list;  // 全局物理设备链表
DEFINE_SPINLOCK(physical_device_list_lock);

struct physical_device_node {
    struct physical_device_node *pNext;
    struct physical_device device_entry;
};

struct mac_ad_node {
    struct mac_ad_node *pNext;
    struct _RTMP_ADAPTER *ad;
};
```

每个 `physical_device` 内部维护 `mac_ad_list`，将同一 SoC 上的多个 Band Adapter (BAND0/BAND1/BAND2) 链接起来。

### 6.2 设备创建与加载默认值

```c
physical_device_load_default_setting(ph_dev):
    // TX Power 默认值
    txpwr→local_max_txpwr_bw20 = DEFAULT_LOCAL_MAX_TXPWR
    txpwr→local_max_txpwr_bw40 = DEFAULT_LOCAL_MAX_TXPWR
    txpwr→local_max_txpwr_bw80 = DEFAULT_LOCAL_MAX_TXPWR
    txpwr→local_max_txpwr_bw160 = DEFAULT_LOCAL_MAX_TXPWR
    txpwr→local_max_txpwr_bw320 = DEFAULT_LOCAL_MAX_TXPWR
    max_txpwr_psd[MAX_TXPWR_PSD_SIZE] = DEFAULT_MAX_TXPWR_PSD
    // EEPROM 访问模式
    ph_dev→E2pAccessMode = E2P_FLASH_MODE
    // PMKID 缓存
    NdisZeroMemory(&ph_dev→pmkid_cache, sizeof(NDIS_AP_802_11_PMKID))
    OS_NdisAllocateSpinLock(&ph_dev→pmkid_cache.pmkid_lock)
    // 默认 Host 复制 Beacon
    PD_SET_11V_BCN_DUP(ph_dev, TRUE)
```

### 6.3 主定时器 (500ms 周期)

```c
physical_device_main_timer():
    ph_dev→periodic_round++
    // 提交延迟工作
    if (ph_dev→ph_dev_work_list.size)
        mt_queue_delayed_work(ph_dev→ph_dev_wq, &ph_dev→ph_dev_work, 500ms)
    // 唤醒设备线程
    RTCMDUp(PD_GET_DEVICE_TASK_PTR(ph_dev))
    // TXS 超时处理
    WaitTxsTOPeriodicHandler(ph_dev)
```

### 6.4 HWIFI 层 STA/BSS/MLD 生命周期

```c
// hwifi_main.c
hwifi_start() → mac_dev→ops→start()
hwifi_add_interface() → kzalloc(mac_bss) → ops→add_interface(hw, mac_bss)
hwifi_add_sta() → kzalloc(mac_sta) → hwifi_txq_init() → ops→add_sta(hw, mac_bss, mac_sta)
hwifi_add_bmc_sta() → kzalloc(bmc_sta) → ops→add_sta(hw, mac_bss, bmc_sta)
hwifi_add_mld() → ops→add_mld(hw, mld_type, mld_group_idx, mld_addr)
hwifi_mld_add_link() → ops→mld_add_link(hw, mac_bss, mld_group_idx)

// SW_CONNECT_SUPPORT: 软件 STA 管理
// 当硬件 WTBL 池耗尽时，使用 SW WTBL (sw_uwtbl_mgmt IDR) 扩展连接数
```

---

## 7. 速率控制算法决策树

### 7.1 总体分叉

```
                      ┌── RA_PARAM_FIXED_RATE ──→ FixedRateCfg (mode/MCS/Nss/BW/SGI)
RAParamUpdate() ──────┤
                      ├── RA_PARAM_FIXED_RATE_FALLBACK
                      │    └── 驱动层: ra_cfg.c 查静态 Fallback 表
                      │         HwFallbackTable11B/G/BG/NxSS/VhtxSS[]
                      │
                      └── RA_PARAM_AUTO_RATE ──→ 自动速率选择
                            │
             ┌──────────────┴──────────────┐
             │                             │
     cap→fgRateAdaptFWOffload       cap→fgRateAdaptFWOffload
          == TRUE                         == FALSE
             │                             │
             ▼                             ▼
      FW Offload RA                  驱动 RA (AGBS)
      (固件决策)                     (ra_ctrl_mt.c)
```

### 7.2 FW Offload RA 分支

```c
// 当 cap→fgRateAdaptFWOffload == TRUE
if (RACTRL_FW_OFFLOAD_SUPPORT):
    CMD_STAREC_AUTO_RATE_UPDATE_T rRaParam;
    rRaParam.FixedRateCfg.MODE = u4Mode;
    rRaParam.FixedRateCfg.MCS = u4Mcs;
    rRaParam.FixedRateCfg.VhtNss = u4VhtNss;
    rRaParam.FixedRateCfg.BW = u4Bw;
    rRaParam.FixedRateCfg.ShortGI = u4SGI;
    rRaParam.FixedRateCfg.ldpc = TxPhyCfg.ldpc;
    rRaParam.u4Field = RA_PARAM_FIXED_RATE;  // 或 FIXED_RATE_FALLBACK
    RAParamUpdate(pAd, pEntry, &rRaParam);   // 发送到固件 CR4
```

特点:
- 固定速率: 直接在驱动侧构造命令, 发送给 FW CR4 (N9 processor)
- 自动速率/Fallback: FW 内部维护 PER 统计, 自主决策升降速
- 驱动不维护状态机, 仅下发参数

### 7.3 驱动 RA (AGBS) 分支

核心文件: `ra_ctrl_mt.c` → `SetTxRateMtCoreAGBS()`

**RA 入口**:
```c
// ra_wrapper_embedded.c: raWrapperEntrySet()
// 从 MAC_TABLE_ENTRY 填充 RA_ENTRY_INFO_T:
pRaEntry→ucPhyMode        = pEntry→wdev→PhyMode
pRaEntry→ucChannel        = pEntry→wdev→channel
pRaEntry→ucBBPCurrentBW   = HcGetBw(pAd, pEntry→wdev)
pRaEntry→MaxPhyCfg.MODE   = pEntry→MaxHTPhyMode.field.MODE
pRaEntry→MaxPhyCfg.BW     = pEntry→MaxHTPhyMode.field.BW
pRaEntry→MaxPhyCfg.MCS    = ...
pRaEntry→TxPhyCfg           (当前实际 TX PHY 配置)
pRaEntry→SupportRateMode    (支持的模式掩码)
pRaEntry→u4SupportHTMCS     (HT MCS 支持)
pRaEntry→u2SupportVHTMCS1SS-4SS  (VHT MCS 支持)
pRaEntry→AvgRssiSample[0-2] (RSSI 采样)
```

**AGBS 选速核心** (`SetTxRateMtCoreAGBS()`):

```
1. 获取当前速率索引 → pTxRate = RA_AGBS_ENTRY(pTable, ucCurrTxRateIndex)
2. 设置 STBC:
   - HT: pTxRate→STBC && MaxPhyCfg.STBC → STBC_USE
   - VHT: pTxRate→STBC && fCLIENT_STATUS_VHT_RXSTBC_CAPABLE → STBC_USE
3. 设置 ShortGI (动态 GI 状态机):
   - 条件: (ucCERMSD > RA_RMDS_THRD) || pTxRate→ShortGI
           || ucDynamicSGIState == RA_DYNAMIC_SGI_TRY_SUCCESS_STATE
   - HT: SGI_20 + SGI_40 (若客户端支持)
   - VHT: SGI_20 + SGI_40 + SGI_80 + SGI_160
4. 设置 LDPC:
   - fCLIENT_STATUS_HT_RX_LDPC_CAPABLE → HT_LDPC
   - fCLIENT_STATUS_VHT_RX_LDPC_CAPABLE → VHT_LDPC
5. 设置 MODE/BW:
   - BW: 从 ucBBPCurrentBW 和 MaxPhyCfg 推导 (20→40→80→160)
   - VHT Op Mode 检查 (vhtOpModeChWidth)
6. 设置 VHT Nss (ucMcsGroup)
7. 最大 PhyRate 限制 (pRaCfg→u2MaxPhyRate)
```

**动态 BW 状态机**:
```c
if (pRaInternal→ucDynamicBWState != RA_DYNAMIC_BW_UNCHANGED_STATE)
    pRaEntry→TxPhyCfg.BW = pRaInternal→ucDynamicBW;
```

**速率选择结果写入硬件**:
```c
// ra_cfg.c: AsicTxCapAndRateTableUpdate()
AsicTxCapAndRateTableUpdate(pAd, u2Wcid, &TxPhyCfg, rate, fgSpeEn)
    → arch_ops→archTxCapAndRateTableUpdate()
    → 写入 WTBL 条目
```

### 7.4 HERA (Heavy-duty Rate Adaptation) STBC 优先级

```c
// ra_wrapper_embedded.c
HeraConfigStbcPriority(pAd, band_idx, HERA_STBC_PRIORITY_OP_SET, stbc_priority)
    → AsicHeraStbcPriorityCtrl(pAd, &rHeraStbcPriority)
    → 发送到 FW: CMD_HERA_STBC_PRIORITY_T
        u1StbcPriority:
            0: STBC < IBF (内波束成形优先)
            1: STBC > IBF
            2: STBC > EBF (外波束成形优先)
```

### 7.5 速率转换链

```c
asic_tx_rate_to_tmi_rate()  // 用户速率 → TMI (Transmit Mode Index)
    ↓
raGetPhyRate()              // TMI → PHY Rate (Mbps)
    ↓
asic_get_nsts_by_mcs()     // MCS/Mode/STBC/Nss → NSTS
    ↓
asic_dump_wtbl_info()      // 调试: 打印 WTBL 条目信息
```

---

## 8. 发射功率控制链路

### 8.1 总体链路

```
EEPROM (功率限值数据)
    │
    ▼
factory 分区 (EFUSE/FW 加载)
    │
    ▼
驱动 SKU 表 (PowerLimit_sku.h)
    │
    ├── SINGLE_SKU_V2:
    │   pcptrSkuTbl[21]   (21 个 SKU 表索引)
    │   pcptrBackoffTbl[21] (21 个 Backoff 表索引)
    │   powerLimitDataRowNum[32]  (每解析类型的行数: CCK~EHT996X3_484)
    │   backOffDataRowNum[36]     (BF Backoff 行数: CCK~EHT320)
    │
    ▼
MtPwrLimitParse()  → 解析用户空间 TX power 配置
    │   根据 u1ChBand (CCK/OFDM/VHT20/.../EHT996X4) 解析空格分隔值
    │
    ▼
MtPwrFillLimitParam()  → 填充 CMD_POWER_LIMIT_TABLE_CTRL_T
    │
    ▼
MtCmdPwrLimitTblUpdate()  → 发送到固件 (UniCmd 或 Andes 命令)
    │   rPwrLimitTblCtrl:
    │     u1PowerCtrlFormatId = POWER_LIMIT_TABLE_CTRL
    │     u1PwrLimitType       = u1Type
    │     u1BandIdx            = u1BandIdx
    │     uPwrLimitTbl         (填充后的限值表)
    │
    ▼
FW N9 处理器应用功率限制到 BBP/RF 寄存器
```

### 8.2 TX Power 命令分发

```c
// txpwr.c: MtCmdPwrLimitTblUpdate()
// Unified Command 路径:
UniCmdPwrLimitTblUpdate(pAd, &rPwrLimitTblCtrl)

// 传统 Andes 命令路径:
AndesAllocCmdMsg(pAd, sizeof(CMD_POWER_LIMIT_TABLE_CTRL_T))
AndesAppendCmdMsg(msg, &rPwrLimitTblCtrl, sizeof(...))
SET_CMD_ATTR_MCU_DEST(attr, HOST2N9)
SET_CMD_ATTR_EXT_TYPE(attr, EXT_CMD_ID_TX_POWER_FEATURE_CTRL)
chip_cmd_tx(pAd, msg)  // → AndesSendCmdMsg → ctrl→hdev_ops→mcu_tx
```

### 8.3 TX Power Boost (功率提升)

```c
// TX_POWER_CONTROL_SUPPORT_V2
MtCmdTxPwrUpCtrl(pAd, ucBandIdx, cPwrUpCat, cPwrUpValue, cPwrUpValLen)
    → UniCmdTxPwrUpCtrl() 或 Andes 命令
    支持 32 种 PowerBoost 类别:
    PowerBoostCCK, OFDM, HT20, HT40, VHT20...VHT160,
    HE26...HE996X2, EHT26...EHT996X3_484
```

### 8.4 SKU 表选择

```c
// single_sku.c
chip_get_sku_tbl_idx(pAd, &sku_tbl_idx)
    → ops→get_sku_tbl_idx(pAd, sku_tbl_idx)  // 从 EEPROM 读取
    #ifdef CONFIG_6G_AFC_SUPPORT:
        if (afc_ctrl.AfcStateMachine.CurrState == AFC_RUN)
            sku_tbl_idx = AFC_STD_PWR_SKUTABLE_IDX  // 6G 标准功率 SKU
    // 选择对应的 SKU 表:
    pTbl = pcptrSkuTbl[sku_tbl_idx]  // SKU 功率限制表
    pTbl = pcptrBackoffTbl[sku_tbl_idx]  // Backoff 表 (BF 场景)
```

### 8.5 功率表结构

```c
struct pwr_table_list {
    unsigned short channel;       // 信道号
    char chBand;                  // 信道带宽
    char pwrLimit[76];           // 功率限制值 (可变长)
    // CCK(4) + OFDM(8) + HT20(4) + HT40(4) + VHTx5(20) + HEx8(32) + EHTx16(约数百)
};

SkuParseTypeName[]:
    "CCK" "OFDM" "HT20" "HT40" "VHT20"..."VHT160"
    "HERU26"..."HERU996X2"
    "EHTRU26"..."EHTRU996X3_484"
```

---

## 9. SER 系统错误恢复

### 9.1 SER 状态机架构

```
ser_event_enq(chip_id, ser_level, ser_event, hw_id)
    │
    ▼
ser_ctrl (全局单例)
    ├── event_q:       SerEventCb 队列
    ├── ser_cb_list:   SerCb 列表 (活跃的恢复控制块)
    ├── ser_task:       SER 主任务 (ser_mngr_main)
    └── ser_func_state: RUNNING / STOPPED

ser_mngr_main():
    while (!RTMP_OS_TASK_IS_KILLED):
        RtmpOSTaskWait()
        // 出队所有事件
        while (event_cb = ser_event_deq()):
            ser_create_ser_cb(event_cb)     // 创建/查找 SER 控制块
            // 状态机驱动: 查 ser_tbl[] 获取对应芯片的处理函数
            ser_cb→ser_state → 执行对应状态的恢复操作
            状态转换: ser_tans_ser_state()
            事件确认: ser_ack_event(ser_cb, ack_event)
        // 清理已完成的 ser_cb
```

### 9.2 MT7992 SER 处理表

```c
ser_tbl[] = {
    { .chip_id = 0x7992,
      .ser_1_0 = mt7992_ser_1_0_v1,   // L1.0: 完整恢复 (FW reload)
      .ser_0_5 = mt7992_ser_0_5_v1,   // L0.5: 子系统复位
      .ser_0_0 = mt7992_ser_0_0_v1,   // L0.0: 轻量恢复
      .ser_10_0 = mt7992_ser_10_0_v1, // L10.0: 紧急恢复
      .ser_dump_ser_stat = mt7992_dump_ser_stat,
      .fe_fe_reset = mt7992_fe_reset,          // FE 复位
      .fe_fe_wdma_reset = mt7992_fe_wdma_reset,// FE WDMA 复位
    },
};
```

### 9.3 SER 恢复级别

| 级别 | 操作 | 触发条件 |
|------|------|----------|
| L0.0 | 轻量恢复 (复位部分模块) | FW 内部看门狗, MAC 状态异常 |
| L0.5 | 子系统复位 (wifi chip reset) | WF_RESET, conninfra 电源循环 |
| L1.0 | 完整 SER (FW reload, 状态恢复) | Host 检测的严重错误 |
| L10.0 | 紧急恢复 (全系统复位) | 极端故障 |

### 9.4 FE (Front-End) 复位集成

```c
// hw_ctrl_basic.c: mtk_fe_event()
case MTK_FE_START_RESET:
    atomic_set(&notify_fe, 1)
    ser_event_enq(chip_id, FE_WDMA_RESET, SER_FE_STOP, hw_id)
    
case MTK_FE_RESET_DONE:
    ser_event_enq(chip_id, SER_LV_1_0, SER_LV_1_0_EVT_STOP_PDMA_PRE, hw_id)

case MTK_FE_STOP_TRAFFIC / MTK_FE_START_TRAFFIC:
    ser_event_enq(chip_id, FE_RESET, SER_FE_STOP/START, hw_id)
```

### 9.5 SER 事件确认

```c
ser_ack_event(ser_cb, ack_event):
    if (ack_event > BIT(10)):  // FE 事件
        rtnl_lock()
        call_netdevice_notifiers(MTK_WIFI_RESET_DONE / MTK_FE_STOP_TRAFFIC_DONE)
        rtnl_unlock()
    else:  // MCU 事件
        asic_ser_handler(pAd, SER_ACTION_INT_TO_MCU, ack_event)
```

### 9.6 WiFi Reset (WF_RESET) 流程

```c
// hw_ctrl.c: wf_reset_func()
1. PD_SET_WF_RESET_IN_PROGRESS(TRUE)
2. 遍历所有 Band 的所有 wdev:
   - 备份 if_up_down_state
   - 根据 INT_MAIN/MBSSID/WDS/APCLI 调用对应的 virtual_if_close()
   - dev_change_flags(net_dev, ~IFF_UP)
   - NETDEV_GOING_DOWN / NETDEV_CHANGE notifier
3. conninfra_pwr_off(CONNDRV_TYPE_WIFI)  // 关闭连通基础设施
   mdelay(15)
   conninfra_pwr_on(CONNDRV_TYPE_WIFI)   // 重新上电
4. asic_wf_subsys_reset(pAd)             // 硬件子系统复位
5. 恢复所有之前 up 的 wdev (virtual_if_open + IFF_UP)
6. PD_SET_WF_RESET_IN_PROGRESS(FALSE)
```

---

## 10. 蓝牙共存与 GreenAP 节能

### 10.1 GreenAP 工作机制

`greenap.c`: 基于 WDEV 操作的 GreenAP 节能管理

```c
greenap_suspend(ad, GREENAP_REASON_ACQUIRE_RADIO_FOR_WDEV)
greenap_resume(ad, GREENAP_REASON_ACQUIRE_RADIO_FOR_WDEV)
```

触发点 (hwifi_main.c):
```c
hwifi_update_wdev():
    greenap_suspend(ad, GREENAP_REASON_ACQUIRE_RADIO_FOR_WDEV)
    BuildChannelList(ad, wdev)
    UpdateDot11hForWdev(ad, wdev)
    Set_Zwdfs_Proc(ad, wdev)
    wlan_operate_init(wdev)
    greenap_resume(ad, GREENAP_REASON_ACQUIRE_RADIO_FOR_WDEV)
```

### 10.2 蓝牙共存 (coex.c)

`coex.c` 处理 WiFi-BT 共存策略（BT 使用 2.4GHz 时的发射协调）。

`pp_cmd.c` / `sr_cmd.c`:
- `pp_cmd.c`: Packet Processor 命令 (数据面处理)
- `sr_cmd.c`: Spatial Reuse 命令 (802.11ax/be SR)

---

## 11. PHY 层与 PHY 状态机

### 11.1 BBP 操作接口 (phy.c)

```c
NICInitBBP(pAd)          // BBP 初始化 → phy_op→bbp_init()
bbp_get_temp()           // 读取温度
bbp_tx_comp_init()       // TX 补偿初始化 (ADC 输入选择, TSSI 模式)
bbp_set_txdac()          // 设置 TX DAC
bbp_set_rxpath()         // 设置 RX 路径数
bbp_set_ctrlch()         // 设置控制信道 (EXTCHA_ABOVE/BELOW)
bbp_set_mmps()           // MMPS 省电 (ReduceCorePower)
bbp_get_agc() / bbp_set_agc()  // AGC 读取/设置
filter_coefficient_ctrl()       // 滤波器系数控制
get_random_seed_by_phy()       // 从 PHY 获取随机种子
```

### 11.2 PHY 状态查询 (phystate.c)

```c
PhyStatGetRssi(ad, band_idx, rssi, &len)
    → 测试模式: 直接从 pAd→rx_stat_rxv.RSSI[] 读取
    → 正常模式: 遍历 MacTable 找第一个已连接的 STA
                → chip_get_rssi(ad, wcid, rssi_tmp)

PhyStatGetCnInfo(ad, band_idx, pCnInfo)
    → chip_get_cninfo()

ShowLastRxPhyRate(ad, band_idx, wcid, &rx_rate)
    → MtCmdPhyGetRxRate(CMD_PHY_STATE_CONTENTION_RX_PHYRATE, ...)
    → 解析 rx_rate: [19:16]Mode [15:14]GI [13:8]Rate [7:5]BW [4]STBC [3]Coding [2:0]Nsts

ShowTxPhyRate() / ShowRxPhyRate():
    → MtCmdPhyShowInfo(CMD_PHY_STATE_TX/RX_PHYRATE, band_idx)
```

### 11.3 射频控制 (hdev/radio_ctrl.c)

```c
// 信道切换主路径
AsicSwitchChannel(pAd, band_idx, oper, bScan)
    → arch_ops→archSwitchChannel(pAd, SwChCfg)
    → MtfAsicSwitchChannel(pAd, SwChCfg)
    → ops→ChipSwitchChannel(pAd, SwChCfg)

// 6GHz LPI (Low Power Indoor) 处理
if (WMODE_CAP_6G(wdev→PhyMode) && !LpiEn && !is_afc_in_run_state())
    PsdLimit = 0
    MtAsicSetLpi(pAd, 0, PsdLimit, band_idx)
```

MT_SWITCH_CHANNEL_CFG:
```c
{
    bScan,
    CentralChannel (cen_ch_1),
    ap_central_channel, ap_bw,    // AP 实际带宽中心频点
    BandIdx,
    RxStream, TxStream,            // 天线流数
    Bw,                            // 带宽 (BW_20~BW_320)
    Channel_Band,                  // 5G=1, 2.4G=0
    ControlChannel (prim_ch),
    ControlChannel2 (cen_ch_2),    // 80+80 第二中心频点
    OutBandFreq,
    bDfsCheck,                     // DFS 检查标志
    eht_cen_ch,                    // EHT 320MHz 中心频点
}
```

---

## 12. HWIFI 核心抽象层

### 12.1 层次定义

```c
// hwifi_main.c 定义了 HWIFI 层的核心操作:
struct mtk_mac_hw {          // 硬件抽象 (per Band)
    band_idx, flags, cap_info
    txq_priv_size, sta_priv_size, bss_priv_size
}

struct mtk_mac_dev {         // 硬件设备
    hw:   mtk_mac_hw
    ops:  mtk_ops (操作函数表)
    mac_phy: mtk_mac_phy     // PHY 状态 (channel, bw, state)
}

struct mtk_mac_bss {         // BSS 抽象
    if_cfg (if_addr, if_type, mld_*)
    mac_phy, bmc_sta
    omac_idx, wmm_idx, bss_idx
}

struct mtk_mac_sta {         // STA 抽象
    link_wcid, txq[TXQ_NUM]
    sta_type, mld_sta_idx
    sw_dummy_sta_ref_cnt
    is_dummy_role
    rcu
}
```

### 12.2 hdev_ctrl 设备控制层

```c
// hdev_ctrl.c: 硬件设备抽象接口
struct hdev_ctrl {
    priv:        → RTMP_ADAPTER
    hdev_ops:    → hdev_basic_ops (每个平台实现)
    HwResourceCfg, HwResource
}

// hdev_ops 典型接口:
start()                    → hw_start
add_interface()            → HcAcquireRadioForWdev
add_sta() / remove_sta()   → STA 管理
add_bmc_sta()              → 组播 STA
set_chan()                 → hc_radio_res_request
radio_state() / radio_info()
get_mac_dev() / get_mac_dev_by_bss()
mcu_tx()                   → AndesSendCmdMsg
set_hw_ops() / clear_hw_ops()
```

### 12.3 WiFi 系统操作注册

```c
// hw_ctrl_ops_v1.c / hw_ctrl_ops_v2.c
hw_ctrl_ops_v1_register(hwctrl_ops):
    hwctrl_ops→wifi_sys_open       = wifi_sys_open_v1
    hwctrl_ops→wifi_sys_close      = wifi_sys_close_v1
    hwctrl_ops→wifi_sys_link_up    = wifi_sys_link_up_v1
    hwctrl_ops→wifi_sys_link_down  = wifi_sys_link_down_v1
    hwctrl_ops→wifi_sys_connt_act  = wifi_sys_connected_act_v1
    hwctrl_ops→wifi_sys_disconnt_act = wifi_sys_disconnected_act_v1
    hwctrl_ops→wifi_sys_peer_update = wifi_sys_peer_update_v1
```

这些操作由 HwCtrlThread 中的命令处理函数调用：
```c
HwCtrlWifiSysOpen()    → pAd→HwCtrl.hwctrl_ops.wifi_sys_open(wsys)
HwCtrlWifiSysLinkUp()  → pAd→HwCtrl.hwctrl_ops.wifi_sys_link_up(wsys)
HwCtrlWifiSysPeerLinkUp() → pAd→HwCtrl.hwctrl_ops.wifi_sys_connt_act(wsys)
```

### 12.4 多 Band 索引体系

```c
// hdev/wmm_ctrl.c
HcGetWmmIdx(pAd, wdev)     // 获取 WMM 索引 (WMM Set 编号)
HcGetBandByWdev(wdev)      // 获取 Band 索引 (BAND0/BAND1/BAND2)
HcGetBandByChannel(pAd, ch)// 按信道获取 Band
hc_get_hw_band_idx(pAd)    // 获取当前 Adapter 的 HW Band 索引

// hw_ctrl.c
tx_burst_arbiter():
    band_idx = HcGetBandByWdev(curr_wdev)
    wmm_idx = HcGetWmmIdx(pAd, curr_wdev)
    按 BSS 汇总所有 wdev 的 prio_bitmap 和 txop_level
    AsicSetWmmParam(pAd, curr_wdev, wmm_idx, ac_queue[WMM_AC_BE], 
                    WMM_PARAM_TXOP, txop_level)
```

---

## 13. 关键数据结构附录

### 13.1 RTMP_ADAPTER 中 HwCtrl 相关字段

```c
struct _RTMP_ADAPTER {
    hdev_ctrl:          硬件设备控制块 (hdev_ctrl)
    physical_dev:       所属物理设备 (physical_device)
    HwCtrl:             HW_CTRL_T {HwCtrlQ, HwCtrlTask, ser_*, hwctrl_ops}
    infType:            接口类型 (RTMP_PCI/USB/RBUS)
    Antenna:            天线配置 {RxPath, TxPath, RfIcType}
    CommonCfg:          通用配置 {
        BeaconPeriod, SlotTime,
        APEdcaParm[], DefineMaxTxPwr,
        CountryRegion, CountryRegionForABand,
        BandSelBand, bSKUMode,
        SKUBandIdx, SKUChannelBand, SKUControlChannel, SKUCentralChannel,
        bEnableTxBurst, HeraStbcPriority
    }
    MacTab:             MAC 表
    StaCfg[]:           STA 配置
    ApCfg:              AP 配置 {MBSSID[], BssidNum}
    ErrRecoveryCtl:     错误恢复控制 (ERR_RECOVERY_CTRL_T)
    ChannelStats:       信道统计 (空气时间等)
    ZeroLossSta[]:      零丢包 STA 信息
    rateAlg:            速率算法选择
    chipCap:            芯片能力
    phy_op:             PHY 操作函数表
    PreCalReStoreBuffer: Pre-Cal 数据缓冲
    rlmCalCache:        RLM 校准缓存
    rx_stat_rxv:        RX 统计 (RXV)
    PwrLimitSkuList:    SKU 功率限制链表
    PwrLimitBackoffList: Backoff 功率限制链表
    u1SkuParamLen/TransOffset/FillParamLen/ChBandNeedParse[]
    u1BackoffParamLen/TransOffset/FillParamLen/ChBandNeedParse[]
    fgPwrLimitRead[]:   功率限制表加载标志
}
```

### 13.2 关键枚举

```c
// 命令类型
HWCMD_TYPE_RADIO, HWCMD_TYPE_PS, HWCMD_TYPE_PERIPHERAL,
HWCMD_TYPE_SECURITY, HWCMD_TYPE_HT_CAP

// PHY 模式
MODE_CCK=0, MODE_OFDM=1, MODE_HTMIX=2, MODE_HTGREENFIELD=3,
MODE_VHT=4, HW_HE_SU_MODE=8, HW_HE_EXT_SU=9, HW_HE_TRIG=10

// 带宽
BW_20=0, BW_40=1, BW_80=2, BW_160=3, BW_8080=4, BW_320=5

// E2P 访问模式
E2P_EFUSE_MODE, E2P_FLASH_MODE, E2P_BIN_MODE, E2P_I2C_MODE

// SER 恢复级别
SER_LV_0_0, SER_LV_0_5, SER_LV_1_0, SER_LV_10_0

// 速率算法
RATE_ALG_MAX_NUM

// TX Power 控制
TX_POWER_TYPE_V0, TX_POWER_TYPE_V1
TX_POWER_CONTROL_SUPPORT / V2
```

### 13.3 命令类型与 ID 映射 (hw_ctrl_cmd.c 封装)

```c
// 命令封装函数 → (TYPE, ID) → Handler
RTMP_SET_LED_STATUS    → (PERIPHERAL, SET_LED_STATUS)    → HwCtrlSetLEDStatus
RTMP_LED_GPIO_MAP      → (PERIPHERAL, LED_GPIO_MAP)      → HwCtrlLedGpioMap
RTMP_PWR_MGT_BIT_WIFI  → (PS, PWR_MGT_BIT_WIFI)          → HwCtrlPwrMgtBitWifi
HW_ENTER_PS_NULL       → (PS, ENTER_PS_NULL)              → HwEnterPsNull
RTMP_FORCE_WAKEUP      → (PS, FORCE_WAKE_UP)              → HwCtrlWakeUp
RTMP_SLEEP_FORCE_AUTO_WAKEUP → (PS, FORCE_SLEEP_AUTO_WAKEUP) → HwCtrlSleepAutoWakeup
RTMP_GET_TEMPERATURE   → (RADIO, GET_TEMPERATURE)         → HwCtrlGetTemperature
RTMP_RADIO_ON_OFF_CTRL → (RADIO, RADIO_ON_OFF)            → HwCtrlRadioOnOff
HW_GET_TSF             → (RADIO, GET_TSF)                 → HwCtrlGetTsf
HW_GET_TSF_DIFF        → (RADIO, GET_TSF_DIFF)            → HwCtrlGetTsfDiff
RTMP_UPDATE_RAW_COUNTER → (RADIO, UPDATE_DAW_COUNTER)     → HwCtrlUpdateRawCounters
RTMP_UPDATE_CHANNEL_STATS→ (RADIO, UPDATE_CHANNEL_STATS)  → HwCtrlUpdateChannelStats
HW_SET_BA_REC          → (RADIO, SET_BA_REC)              → HwCtrlSetBaRec
HW_ADDREMOVE_KEYTABLE  → (SECURITY, ADDREMOVE_ASIC_KEY)   → HwCtrlAddRemoveKeyTab
HW_SET_BCN_OFFLOAD     → (RADIO, SET_BCN_OFFLOAD)         → HwCtrlSetBcnOffload
HW_SET_FRAME_OFFLOAD   → (RADIO, SET_FRAME_OFFLOAD)       → HwCtrlSetFrameOffload
HW_UPDATE_BSSINFO      → (RADIO, UPDATE_BSSINFO)           → HwCtrlUpdateBssInfo
RTMP_SET_STA_DWRR      → (RADIO, SET_STA_DWRR)             → HwCtrlSetStaDWRR
RTMP_SET_THERMAL_RADIO_OFF → (RADIO, THERMAL_PROTECTION_RADIOOFF) → HwCtrlThermalProtRadioOff
RTMP_SET_UPDATE_RSSI   → (RADIO, UPDATE_RSSI)              → HwCtrlUpdateRssi
RTMP_SET_UPDATE_PER    → (RADIO, UPDATE_TX_PER)            → HwCtrlUpdateTxPer
HW_SET_SLOTTIME        → (RADIO, SET_SLOTTIME)             → HwCtrlSetSlotTime
RTMP_AP_ADJUST_EXP_ACK_TIME → (RADIO, AP_ADJUST_EXP_ACK_TIME)
HW_SET_RECONFIG_TMR    → (RADIO, RECONFIG_TMR)             → HwCtrlSetReconfigTmr
```

---

## 附录A: 文件映射表

| 文件 | 行数 | 核心职责 |
|------|------|----------|
| hwifi_main.c | 2745 | HWIFI 抽象层主逻辑 (add_sta/remove_sta/start/stop) |
| hw_ctrl.c | 2433 | 命令处理分发 (30+ Handler) + TxBurst + 信道统计 + SER |
| hw_ctrl_basic.c | 844 | 命令队列 + HwCtrlThread + SER/WF_RESET 线程 + 入队/出队 |
| hw_ctrl_cmd.c | 1500 | 对外命令封装 API (RTMP_SET_LED_STATUS 等) |
| cmm_asic.c | 4267 | 通用 ASIC 操作 (SwitchChannel/Protect/EDCA/SlotTime) |
| cmm_asic_mt_fmac.c | 1202 | MT FMAC 寄存器操作 (RxFilter/RTS/AGG/TSF/PHY统计) |
| cmm_chip.c | 858 | 芯片操作门面 (chip_eeprom_read/chip_ra_init/chip_get_rssi 等) |
| cmm_chip_mt.c | 621 | MT 芯片特定操作 (RadioOnOff/LpEnter/Exit/MAC地址) |
| eeprom.c | 1924 | EEPROM 高层解析 (NICReadEEPROMParameters/CONNAC格式) |
| ee_efuse.c | 1369 | EFUSE 底层读写 (逻辑/物理地址映射/写流程) |
| ee_prom.c | - | EEPROM Read16 封装 |
| physical_device.c | 1284 | 物理设备全局链表/创建/MAC适配器查询/主定时器 |
| hdev_ctrl.c | 2507 | hdev 控制抽象 (radio/channel/sta 请求) |
| ra_cfg.c | 2018 | 速率控制配置 (SetFixedRate/Fallback 表选择) |
| ra_ctrl_mt.c | 1036 | AGBS 选速核心 (SetTxRateMtCoreAGBS) |
| ra_wrapper_embedded.c | 1295 | RA 入口 (raWrapperEntrySet/HERA STBC 优先级) |
| ser_mngr.c | 959 | SER 状态机 (事件队列/控制块/恢复级别) |
| txpwr.c | 231 | TX Power 命令 (MtCmdPwrLimitTblUpdate/PowerBoost) |
| single_sku.c | 973 | SKU 功率表管理 (21 个表/解析/选择) |
| phy.c | 209 | PHY 操作接口 (BBP init/txdac/agc/rxpath) |
| phystate.c | 1235 | PHY 状态查询 (RSSI/CNInfo/RxRate/TxRate) |
| mt_phy.c | 69 | PHY 操作函数表注册 |
| greenap.c | - | GreenAP 节能 |
| coex.c | - | BT 共存 |
| hw_init.c | 179 | 初始化流程 (WfMacInit/WfPhyInit/WfSysPreInit) |
| pp_cmd.c | - | 包处理器命令 |
| sr_cmd.c | - | Spatial Reuse 命令 |

---

> **文档说明**: 本文档基于逐行阅读 36 个 .c 源文件 ~23000 行代码后产出。覆盖了 HwCtrl 层的完整分层架构、ASIC 寄存器操作层次、EEPROM 解析链路、芯片初始化流程、HwCtrl 命令队列与线程模型、物理设备管理、速率控制算法决策、TX Power 控制链路、SER 错误恢复、以及 PHY 层状态机。每个关键函数的数据流和调用链均有详细描述。

