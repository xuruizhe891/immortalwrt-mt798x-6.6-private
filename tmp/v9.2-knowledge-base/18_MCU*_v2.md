# MCU 固件命令协议

> 从 `cmm_fw_uni_cmd.c` (1.1MB)、`cmm_fw_uni_event.c`、`fw_cmd.c`、`mt7992.c` (466KB) 逆向提取。
> 这是 MT7992 WiFi 7 驱动与 N9/WACPU 固件之间的完整通信协议。

---

## 1. 协议概述

MT7992 驱动通过两个并行的命令系统与固件通信：

1. **Unified Commands（统一命令）**：新的命令格式，约 60 个命令 ID
2. **Legacy EXT_CMD（扩展命令）**：旧的命令格式，约 100 个子类型

驱动根据固件的 `uni_cmd_support` 能力标志和 `WIFI_UNIFIED_COMMAND` 预处理器符号选择使用哪个路径。

---

## 2. 命令传输机制

### 2.1 发送流程

```
1. AndesAllocUniCmdMsg()          分配 cmd_msg + payload buffer
2. 设置 CMD_ATTRIBUTE             类型、标志、响应回调
3. AndesAppendCmdMsg()            序列化 TLV payload
4. AndesSendCmdMsg()              入队 MCU TX 队列，触发 DMA
5. [同步模式] AndesWaitForCompleteTimeout()  阻塞等待响应（默认 2000ms）
6. [异步模式] 立即返回，固件通过事件 ring 回调
```

### 2.2 命令属性结构

```c
typedef struct _CMD_ATTRIBUTE {
    UINT16     mcu_dest;      // HOST2N9 (0) = MCU 目标
    UINT8      type;          // UNI_CMD_ID 或 EXT_CID 或 INIT_CMD
    UINT8      ext_type;      // EXT_CMD_* 子类型
    CTRL_PARAM ctrl;          // 控制标志位
    RSP_PARAM  rsp;           // 响应回调
} CMD_ATTRIBUTE;
```

### 2.3 控制标志位（ctrl 字段）

| 位 | 标志 | 含义 |
|----|------|------|
| 0 | NEED_FW_RSP | 需要固件响应 |
| 1 | NEED_RETRY | 超时后重试 |
| 2 | NEED_SYNC_WITH_FW | 阻塞等待响应 |
| 3 | SET_QUERY | 1=设置, 0=查询 |
| 4 | CMD_NA | 跳过响应（no-ack） |
| 5 | CMD_LEN_VAR | 可变长度 payload |
| 6 | UNI_CMD | 使用统一命令格式 |

### 2.4 常用标志组合

| 组合 | 值 | 用途 |
|------|-----|------|
| `INIT_CMD_SET` | 0x08 | 发送即忘的设置命令 |
| `INIT_CMD_QUERY_AND_WAIT_RETRY_RSP` | 0x07 | 带重试的查询 |
| `INIT_CMD_SET_AND_WAIT_RETRY_RSP` | 0x0F | 带重试+响应的设置 |
| `INIT_LEN_VAR_UNI_CMD_SET_AND_WAIT_RETRY_RSP` | 0x6F | 可变长度+重试+响应 |

### 2.5 统一命令头（UNI_CMD_HEADER，16 字节）

```
Header_0: [length:16][cid:16]          // payload 长度 + 命令 ID
Header_1: [seq_num:8][frag_num:8][pkt_type_id:8][reserved:8]
Header_2: [checksum:16][s2d_index:8][option:8]
Header_3: [reserved:32]

option 位：
  bit0 = ACK（需要确认）
  bit1 = UNI_CMD（统一命令格式）
  bit2 = SET/QUERY（1=设置, 0=查询）
```

### 2.6 分片机制

如果 payload 超过 `u4MaxInBandCmdLen`（通常 ~1572 字节），命令会自动分片。第一个分片携带总 TLV 长度，后续分片按序编号。

---

## 3. 完整命令列表

### 3.1 统一命令（UNI_CMD）

| ID | 名称 | 类别 | 使用时机 |
|----|------|------|---------|
| 0x01 | `DEVINFO` | 设备 | 初始化、设备生命周期 |
| 0x02 | `BSSINFO` | BSS | 初始化、关联、信道切换 |
| 0x03 | `STAREC_INFO` | STA | 关联/断开关联 |
| 0x04 | `EDCA_SET` | QoS | 初始化、QoS 配置 |
| 0x08 | `BAND_CONFIG` | 射频 | 任何 band 重配置 |
| 0x09 | `REPT_MUAR` | MAC | 中继模式 MUAR 配置 |
| 0x0A | `NORM_MUAR` | MAC | 正常模式 MUAR 配置 |
| 0x0B | `WSYS_CONFIG` | 系统 | 调试/初始化 |
| 0x0D | `ACCESS_REG` | 调试 | 寄存器直接读写 |
| 0x0E | `CHIP_CONFIG` | 芯片 | 芯片特定配置 |
| 0x0F | `POWER_CTRL` | 电源 | NIC 电源控制 |
| 0x10 | `CFG_SMESH` | Mesh | Smart Mesh 配置 |
| 0x12 | `RX_HDR_TRAN` | MAC | Rx 头转换 |
| 0x13 | `SER` | 可靠性 | 系统错误恢复 |
| 0x14 | `TWT` | 802.11ax | Target Wake Time |
| 0x17 | `IDC` | 系统 | 跨设备通信 |
| 0x18 | `ECC_OPER` | 校准 | ECC 内存测试（初始化） |
| 0x19 | `RDD_ON_OFF_CTRL` | DFS | 雷达检测开关 |
| 0x1A | `GET_MAC_INFO` | 查询 | MAC 信息查询 |
| 0x1D | `TXCMD_CTRL` | Tx | Tx 命令控制 |
| 0x22 | `MIB` | 统计 | 获取 MIB 计数器 |
| 0x23 | `STATISTICS` | 统计 | 获取统计信息 |
| 0x24 | `SNIFFER_MODE` | 调试 | 嗅探器模式 |
| 0x25 | `SR` | 802.11ax | Spatial Reuse |
| 0x26 | `SCS` | QoS | Smart Carrier Sense |
| 0x29 | `DVT` | 测试 | 设计验证测试 |
| 0x2A | `GPIO` | 外设 | GPIO 设置 |
| 0x2B | `TXPOWER` | RF | Tx 功率控制 |
| 0x2D | `EFUSE_CONTROL` | EEPROM | EFUSE 读写 |
| 0x2F | `RA` | 速率 | 速率自适应控制 |
| 0x30 | `SPECTRUM` | 调试 | 频谱分析 |
| 0x31 | `MURU` | 802.11ax | MU-RU (OFDMA) 控制 |
| 0x32 | `TESTMODE_RX_STAT` | 测试 | 测试模式 Rx 统计 |
| 0x33 | `BF` | 11n/ac/ax | 波束赋形控制 |
| 0x34 | `CHAN_SWITCH` | 信道 | 信道切换 |
| 0x35 | `THERMAL` | 电源 | 热控制 |
| 0x36 | `NOISE_FLOOR` | RF | 噪声基底校准（初始化/信道切换） |
| 0x37 | `VOW` | QoS | Voice over WiFi |
| 0x38 | `PP` | Tx | 包处理器 |
| 0x39 | `TPC` | 电源 | 传输功率控制 |
| 0x3A | `MEC` | MAC | MAC 增强控制 |
| 0x40 | `FR_TABLE` | 速率 | 固定速率表 |
| 0x42 | `TEST_TR_PARAM` | 测试 | 测试 Tx/Rx 参数（ATE 模式） |
| 0x46 | `TESTMODE_CTRL` | 测试 | 测试模式控制 |
| 0x47 | `HANDLE_PRECAL_RESULT` | 校准 | 预校准结果处理 |
| 0x4A | `CSI` | 调试 | 信道状态信息捕获 |
| 0x4B | `VLAN_CFG` | MAC | VLAN 配置 |
| 0x4C | `CAL` | 校准 | 校准控制 |
| 0x4E | `HWCFG_CTRL` | 硬件 | 硬件配置控制 |
| 0x4F | `SWACI_CTRL` | 电源 | 邻道干扰（ACI）控制 |
| 0x50 | `DYN_WMM_CTRL` | QoS | 动态 WMM 控制 |
| 0x51 | `EAP_CTRL` | 安全 | EAP 控制 |
| 0x53 | `LED` | 外设 | LED 控制 |
| 0x54 | `FAST_PATH` | 性能 | 快速路径使能 |
| 0x57 | `RRO` | 802.11be | 接收速率覆写 |
| 0x58 | `OFF_CH_SCAN_CTRL` | 扫描 | 离信道扫描控制 |
| 0x59 | `MLO` | 802.11be | 多链路操作 |
| 0x5D | `LOCATION` | FTM | 精确时间测量（条件编译） |
| 0x6C | `STATE` | 查询 | 每 STA 状态查询 |
| 0x6D | `PER_STA_INFO` | 查询 | 每 STA 信息查询 |
| 0x6E | `ALL_STA_INFO` | 查询 | 所有 STA 信息查询 |
| 0x6F | `TRIG_ASSERT` | 调试 | 触发固件 core dump |
| 0x73 | `SANDBOX_CTRL` | 调试 | 沙箱环境控制 |
| 0x74 | `EEPROM_CONTROL` | EEPROM | EEPROM 读写 |
| 0x78 | `3WIRE_EXT` | 调试 | 3 线调试接口 |
| 0x79 | `EPCS` | 电源 | 增强电源控制系统 |
| 0x7A | `SCSA` | 信道 | Smart CSA |
| 0x82 | `MLD` | 802.11be | MLD 设置/控制 |
| 0x83 | `PEER_MLD` | 802.11be | 对端 MLD 管理 |
| 0x88 | `SDO` | 802.11be | 空间域操作 |

---

## 4. 关键命令详解

### 4.1 BSSINFO（0x02）— BSS 参数配置

这是最复杂的命令之一，包含 20+ 个子标签：

| 子标签 | 编号 | 内容 |
|--------|------|------|
| `BASIC` | 0x00 | 活动状态、BSSID、PHY mode、DTIM 周期 |
| `RA` | 0x01 | 短前导码、短 GI、HT mode、最大速率、强制流数 |
| `RLM` | 0x02 | 主/中心信道、BW、Tx/Rx 流数 |
| `PROTECT` | 0x03 | 保护模式 |
| `BSS_COLOR` | 0x04 | BSS 着色（802.11ax） |
| `HE` | 0x05 | HE 参数（TxOP RTS、PE duration、Nss/MCS） |
| `11V_MBSSID` | 0x06 | 802.11v 多 BSSID |
| `BCN_CONTENT` | 0x07 | Beacon 模板/Probe Response（硬件卸载发送） |
| `BCN_CSA` | 0x08 | 信道切换通告倒计时 |
| `BCN_BCC` | 0x09 | BSS 颜色变更倒计时 |
| `BCN_MBSSID` | 0x0A | Beacon 中的 MBSSID IE |
| `RATE` | 0x0B | 操作/基本速率集、广播/组播固定速率 |
| `SEC` | 0x10 | 认证模式、加密方式、密码套件 |
| `BCN_PROT` | 0x11 | Beacon 保护（BIGTK） |
| `TXCMD` | 0x12 | 使用 TxCMD 模式 |
| `MLD` | 0x1A | BSS 的 MLD 参数 |
| `BCN_BTWT` | 0x1C | Beacon 中的广播 TWT |
| `BCN_MLT` | 0x1F | Beacon 中的多链路元素 |
| `BCN_CRIT_UPD` | 0x20 | Beacon 中的关键更新 |
| `MLD_LINK_OP` | 0x24 | MLD 链路操作 |
| `BCN_MLO_CSA` | 0x25 | Beacon 中的 MLO CSA |
| `BCN_RECONFIG_ML` | 0x26 | Beacon 中的重配置 ML |
| `BCN_AT2LM` | 0x27 | Beacon 中的 AT2LM |

### 4.2 STAREC_INFO（0x03）— STA 记录管理

关联/断开时使用的命令，30+ 个子标签：

| 子标签 | 编号 | 内容 |
|--------|------|------|
| `BASIC` | 0x00 | 连接状态、MAC 地址、WCID |
| `RA` | 0x01 | 速率自适应信息 |
| `BF` | 0x04 | 波束赋形信息 |
| `BA` | 0x06 | Block Ack 设置 |
| `TX_PROC` | 0x08 | TX 处理参数 |
| `HT_BASIC` | 0x09 | HT 能力 |
| `VHT_BASIC` | 0x0A | VHT 能力 |
| `AP_PS` | 0x0B | AP 省电模式 |
| `INSTALL_KEY` / `INSTALL_KEY_V2` | 0x0C/0x11 | 安全密钥（GTK/PTK/IGTK/BIGTK） |
| `HW_AMSDU` | 0x0F | 硬件 A-MSDU 聚合 |
| `MURU` | 0x12 | MU-RU 信息 |
| `BA_OFFLOAD` | 0x16 | BA 硬件卸载使能 |
| `HE_BASIC` | 0x19 | HE 能力 (802.11ax) |
| `MLD_SETUP` | 0x20 | MLD 建立 |
| `EHT_MLD` | 0x21 | EHT MLD 能力 |
| `EHT_BASIC` | 0x22 | EHT 能力 (WiFi 7) |
| `MLD_TEARDOWN` | 0x23 | MLD 销毁 |
| `EML_OP` | 0x29 | EML 操作模式 |
| `MLR_INFO` | 0x2D | ML 重配置信息 |
| `TX_CAP` | 0x2F | TX 能力 |
| `TX_PWR` | 0x3A | 每 STA TX 功率 |
| `DUAL_CTS` | 0x3B | 双 CTS |

### 4.3 BAND_CONFIG（0x08）— 射频配置

| 子标签 | 编号 | 内容 |
|--------|------|------|
| `RADIO_ONOFF` | 0x00 | 射频开关 |
| `SET_RX_FILTER` | 0x02 | Rx 过滤器 |
| `AGG_AC_LIMIT` | 0x04 | 聚合 AC 限制 |
| `EDCCA_ENABLE` | 0x05 | EDCCA 使能 |
| `EDCCA_THRESHOLD` | 0x06 | EDCCA 阈值 |
| `ACK_CTS_TIMEOUT` | 0x07 | ACK/CTS 超时 |
| `RTS_THRESHOLD` | 0x08 | RTS 阈值 |
| `MAC_ENABLE_CTRL` | 0x0C | MAC 使能控制 |
| `LPI_CTRL` | 0x0D | 低功耗指示控制 |
| `RX_ACK_TO_HOST` | 0x0E | Rx ACK 上报到 Host |
| `BAR_RETRY_LIMIT` | 0x0F | BlockAck Request 重试限制 |

### 4.4 WSYS_CONFIG（0x0B）— 系统/调试配置

| 子标签 | 编号 | 内容 |
|--------|------|------|
| `FW_LOG_CTRL` | 0x00 | 固件日志到 Host/UART/EMI |
| `FW_DBG_CTRL` | 0x01 | 按模块的调试级别 |
| `FW_LOG_UI_CTRL` | 0x02 | 日志 UI 详细程度 |
| `FW_BASIC_CONFIG` | 0x03 | 固件基本配置 |
| `HOSTREPORT_TX_LATENCY_CONFIG` | 0x04 | TX 延迟报告 |
| `FW_LOG_BUFFER_CTRL` | 0x05 | 日志缓冲区控制 |
| `CERT_CFG` | 0x06 | 认证测试配置 |
| `FW_TIME_SYNC` | 0x07 | Host 与固件时间同步 |

---

## 5. 固件事件

固件通过事件 ring 向驱动发送异步通知。以下是完整事件列表：

| ID | 名称 | 触发条件 |
|----|------|---------|
| 0x01 | `CMD_RESULT` | 任何命令的通用响应 |
| 0x04 | `FW_LOG_2_HOST` | 固件 printf/日志输出 |
| 0x06 | `ACCESS_REG` | 寄存器读响应 |
| 0x07 | `CHIP_CONFIG` | 芯片配置响应（含 HW/EFUSE 版本） |
| 0x08 | `SMESH_INFO` | Smart Mesh 信息 |
| 0x09 | `IE_COUNTDOWN` | IE 倒计时（CSA/BCC 触发） |
| 0x0A | `ASSERT_DUMP` | 固件断言/coredump |
| 0x0B | `SLEEP_NOTIFY` | 睡眠状态变化 |
| 0x0C | `BEACON_TIMEOUT` | Beacon 丢失 |
| 0x0D | `PS_SYNC` | 省电同步（per STA） |
| 0x0E | `SCAN_DONE` | 扫描完成 |
| 0x0F | `STAREC` | STA 记录更新确认 |
| 0x10 | `ECC_CAL` | ECC 校准结果 |
| 0x11 | `RDD` | 雷达检测事件 |
| 0x12 | `ADD_KEY_DONE` | 密钥安装完成 |
| 0x13 | `OBSS_UPDATE` | OBSS 扫描更新 |
| 0x14 | `SER` | 系统错误恢复事件 |
| 0x21 | `BAND_CONFIG` | Band 配置确认 |
| 0x22 | `MIB` | MIB 计数器响应 |
| 0x23 | `STATISTICS` | 统计信息响应 |
| 0x25 | `SR` | Spatial Reuse 事件 |
| 0x29 | `BSS_IS_ABSENCE` | BSS 缺席 |
| 0x2A | `TXPOWER` | Tx 功率响应 |
| 0x2C | `BA_OFFLOAD` | BA 卸载事件 |
| 0x31 | `MURU` | MU-RU 事件 |
| 0x33 | `BF` | 波束赋形事件 |
| 0x35 | `THERMAL` | 热事件 |
| 0x36 | `NOISE_FLOOR` | 噪声基底结果 |
| 0x43 | `CHIP_CAPABILITY` | 芯片/HW 版本信息 |
| 0x47 | `TWT_SYNC` | TWT 同步 |
| 0x4C | `CAL` | 校准结果 |
| 0x59 | `MLO_ALGO` | MLO 算法事件 |
| 0x6C | `STATE` | 每 STA 状态信息 |
| 0x6D | `PER_STA_INFO` | 每 STA 信息 |
| 0x6E | `ALL_STA_INFO` | 所有 STA 信息 |
| 0x81 | `MLD` | MLD 事件 |

### 事件分发模式

```
1. Rx 路径接收事件（DMA ring）
2. 匹配事件 ID → 处理器函数
3. 解析固定头：struct UNI_EVENT_xxx_T
4. TAG_FOR_EACH() 宏遍历 TLV 元素
   - 每个 TLV: [u2Tag:16][u2Length:16]
5. 通过 TAG_ID() switch 处理每个 TLV
6. 最多 32 个失败标签匹配（防止无限循环）
```

---

## 6. MT7992 芯片初始化流程

从 `mt7992.c` 提取的完整初始化序列：

### 6.1 早期初始化（mt7992_init_default）

```
调用时机：adapter 创建之前
1. mt7992_chipCap_init()     — 初始化能力表
2. EDCCA region = NONE
3. 使能所有 3 个 band：BAND0 | BAND1 | BAND2
```

### 6.2 主初始化（mt7992_init）

```
调用时机：per adapter
1. mt7992_mcs_nss_cap_init()    — MCS/NSS 能力表
2. mt7992_chipOp_init()          — 芯片操作函数表
3. hc_register_chip_ops()        — 注册到 hdev_ctrl
4. mt7992_archOp_init()          — 架构操作（MAC, PHY, DMA）
5. mt7992_chip_dbg_init()        — 调试支持
6. mt7992_hif_ctrl_init()        — HIF（Host Interface）控制
7. mt_phy_probe()                — PHY 层探测
8. mt7992_chipCap_post_init()    — 初始化后能力调整
9. mt7992_chipOp_post_init()     — 初始化后芯片操作
10. RTMP_DRS_ALG_INIT(RATE_ALG_AGBS) — 速率算法（自适应贪心波束搜索）
11. mt7992_get_sku_decision()     — 确定 SKU（如 BE7200）
```

### 6.3 硬件寄存器布局

```
Band 0 (MAC):  0x820e0000 → 本地偏移 0x20000-0x26000
Band 1 (MAC):  0x820f0000 → 本地偏移 0xa0000-0xae000
共享: WFDMA (0x54000000), PCIe MAC (0x74030000),
      UMAC PLE/PSE/PP, CONN_INFRA, WF_TOP
MCU SRAM:      0x00400000 (8xxx) + 0x00410000 (9xxx)
               → 本地偏移 0x80000, 0x90000
```

### 6.4 PCIe DMA 中断源

```
TX_COHERENT, RX_COHERENT      — 一致性 DMA 完成
TX_DONE                        — Tx 完成 rings（5-7 个 ring）
RX_DATA_DONE                   — Rx 数据 rings（ring 4, 5）
RX_EVENT_DONE                  — Rx 事件/命令响应 rings（ring 0-3 或 0,6,7）
SUBSYS                         — 子系统中断
MCU2HOST_SW                    — MCU→Host 软件中断
```

### 6.5 固件所有权机制

```
HOST_SET_FW_OWN      — 脉冲：将所有权交给固件
HOST_CLR_FW_OWN      — 脉冲：从固件取回所有权
HOST_FW_OWN_SYNC     — 检查当前所有者
HOST_FW_OWN_CLR_STAT — 清除所有权 IRQ 状态
```

### 6.6 校准流程

```
信道切换时：
  switch_channel()
    ├─ UniCmdChannelSwitch() 或 MtCmdChannelSwitch()
    ├─ UniCmdSetTxRxPath() 或 MtCmdSetTxRxPath()
    ├─ EDCCAInit()（非扫描模式）
    └─ mt7992_apply_dpd_flatness_data()  — DPD/平坦度校准

预校准表：
  - DNL 校准：3 个 G-band BW20 频率, 16 个 A-band BW20 频率
  - Pre-cal (PRE_CAL_MT7992)：每信道 A5(5G) 和 A6(6G) 频率
    按 BW20/BW80/BW160 分类
```

---

## 7. 传统命令（EXT_CMD）— 主要子类型

与统一命令并行存在的传统命令系统。如果在不支持统一命令的旧固件上运行，驱动回退到此路径。

| ID | 名称 | 功能 |
|----|------|------|
| 0x01 | `EFUSE_ACCESS` | EFUSE 读写 |
| 0x04 | `RF_TEST` | RF 测试模式 |
| 0x08 | `CHANNEL_SWITCH` | 传统信道切换 |
| 0x09 | `NIC_CAPABILITY` | 查询 HW/EFUSE 版本 |
| 0x0A | `PWR_SAVING` | 省电模式 |
| 0x10 | `SEC_ADDREMOVE_KEY` | 安全密钥管理 |
| 0x11 | `SET_TX_POWER_CTRL` | TX 功率 |
| 0x25 | `STAREC_UPDATE` | STA 记录更新（传统） |
| 0x26 | `BSSINFO_UPDATE` | BSS 信息更新（传统） |
| 0x27 | `EDCA_SET` | EDCA 参数（传统） |
| 0x32 | `WTBL_UPDATE` | WTBL 更新 |
| 0x44 | `TMR_CTRL` | 定时器控制 |
| 0x47 | `RX_HDR_TRANS` | RX 头转换 |
| 0x49 | `BCN_OFFLOAD` | Beacon 卸载 |
| 0x4e | `SET_RX_PATH` | 设置 RX 路径 |
| 0x58 | `TX_POWER_FEATURE_CTRL` | TX 功率特性 |
| 0x94 | `TWT_AGRT_UPDATE` | TWT 协商更新 |
| 0x9C | `ECC_OPER` | ECC 操作 |
| 0x9E | `CAL_CTRL` | 校准控制 |
| 0xA1 | `TPC_CTRL` | TPC 控制 |
| 0xB9 | `RA_CTRL` | 速率自适应控制 |
| 0xBA | `EDCCA` | EDCCA |
| 0xBE | `HWCFG` | 硬件配置 |
| 0xBF | `VLAN_UPDATE` | VLAN |
| 0xC6 | `RTS_THEN_CTS` | RTS/CTS 控制 |

---

## 8. NSS/天线映射（mt7992_spe_map）

Space Expansion map 将 TX 流数映射到天线配置：

```
1 天线 → 索引 0-3
2 天线 → 索引 4-7
3 天线 → 索引 8-11
4 天线 → 索引 12-15
```

每个条目包含 TX stream bitmask 映射。

---

## 9. IBF（隐式波束赋形）相位输出

```
MT7992_IBF_PHASE_OUT:
  5 个系数 × 5 个功率级别 = 25 字节/路径
  功率级别: L, M, MH, H, UH

扩展组 (MT7992_IBF_PHASE_G0_T / Gx_T):
  4-5 个接收路径 × 6 个功率级别 = 24-30 字节
```

---

## 10. 总结

| 指标 | 数值 |
|------|------|
| 统一命令数量 | ~60 |
| 传统命令子类型 | ~100 |
| BSSINFO 子标签 | 20+ |
| STAREC 子标签 | 30+ |
| BAND_CONFIG 子标签 | 15+ |
| 固件事件类型 | 50+ |
| 最大 payload（不分片） | ~1572 字节 |
| 默认命令超时 | 2000ms |
| 同步/异步 | 两模式均支持 |
| 分片支持 | 是（自动） |

---

## 11. 命令 ID 三层体系

MT7992 的 MCU 命令使用三层嵌套 ID：

### 11.1 Layer 0：MT_CMD_TYPE（8-bit，FW_TXD 的 cid 字段，总入口）

| ID | 名称 | 说明 |
|----|------|------|
| `0xED` | `EXT_CID` | 扩展命令入口 |
| `0xC2` | `CMD_ACCESS_REG` | 寄存器访问 |
| `0xEE` | `MT_FW_SCATTER` | 固件散列数据 |
| `0xC4` | `INIT_CMD_ID_CR4` | CR4 初始化 |

### 11.2 Layer 1：EXT_CMD_TYPE（8-bit，`ext_cid` 字段，仅 type==EXT_CID 时有效，~90 个命令）

**安全类：**

| ID | 名称 |
|----|------|
| `0x01` | `EXT_CMD_EFUSE_ACCESS` |
| `0x02` | `EXT_CMD_RF_REG_ACCESS` |
| `0x04` | `EXT_CMD_RF_TEST` |

**信道/功率类：**

| ID | 名称 |
|----|------|
| `0x08` | `EXT_CMD_ID_CHANNEL_SWITCH` |
| `0x11` | `EXT_CMD_ID_SET_TX_POWER_CTRL` |

**STA/BSS 类：**

| ID | 名称 |
|----|------|
| `0x25` | `EXT_CMD_ID_STAREC_UPDATE` |
| `0x26` | `EXT_CMD_ID_BSSINFO_UPDATE` |
| `0x2A` | `EXT_CMD_ID_DEVINFO_UPDATE` |

**WTBL 类：**

| ID | 名称 |
|----|------|
| `0x32` | `EXT_CMD_ID_WTBL_UPDATE` |
| `0x51` | `AUTO_BA` |

**多播类：**

| ID | 名称 |
|----|------|
| `0x52` | `MCAST_CLONE` |
| `0x53`-`0x54` | `MULTICAST_ENTRY` |

**共存类（IDC/MD COEX）：**

| ID | 名称 |
|----|------|
| `0xFA`-`0xFE` | IDC/MD COEX |

**调试类：**

| ID | 名称 |
|----|------|
| `0x13` | `FW_LOG` |
| `0x95` | `FW_DBG_CTRL` |
| `0x57` | `DUMP_MEM` |

**信标类：**

| ID | 名称 |
|----|------|
| `0x49` | `BCN_OFFLOAD` |

### 11.3 Layer 2：UNI_CMD_TYPE（16-bit，UNI_CMD_HEADER.header_0.cid，~55 个命令，用于统一格式）

**BSS/STA 类：**

| ID | 名称 |
|----|------|
| `0x01` | `DEVINFO` |
| `0x02` | `BSSINFO` |
| `0x03` | `STAREC_INFO` |
| `0x04` | `EDCA_SET` |

**硬件配置类：**

| ID | 名称 |
|----|------|
| `0x08` | `BAND_CONFIG` |
| `0x0B` | `WSYS_CONFIG` |
| `0x0E` | `CHIP_CONFIG` |

**MAC/PHY 类：**

| ID | 名称 |
|----|------|
| `0x09`/`0x0A` | `MUAR` |
| `0x12` | `RX_HDR_TRAN` |

**WiFi 特性类：**

| ID | 名称 |
|----|------|
| `0x14` | `TWT` |
| `0x25` | `SR` |
| `0x26` | `SCS` |
| `0x37` | `VOW` |
| `0x31` | `MURU` |

**RF/校准类：**

| ID | 名称 |
|----|------|
| `0x33` | `BF` |
| `0x34` | `CHAN_SWITCH` |
| `0x35` | `THERMAL` |
| `0x4C` | `CAL` |

**统计类：**

| ID | 名称 |
|----|------|
| `0x22` | `MIB` |
| `0x23` | `STATISTICS` |
| `0x30` | `SPECTRUM` |

**安全/电源类：**

| ID | 名称 |
|----|------|
| `0x0F` | `POWER_CTRL` |
| `0x2D` | `EFUSE_CONTROL` |

**MLD/WiFi7 类：**

| ID | 名称 |
|----|------|
| `0x82` | `MLD` |
| `0x83` | `PEER_MLD` |
| `0x59` | `MLO` |
| `0x88` | `SDO` |

---

## 12. MCU 类型和路由

### 12.1 4 种 MCU 类型

| MCU | 核心 | 职责 |
|-----|------|------|
| **WM** | Andes N9 | WiFi MAC 处理 |
| **WA** | CR4 | TXD 加速 |
| **WO** | — | RX 重排序 |
| **DSP** | — | PHY 校准 |

### 12.2 路由方式（MCU_SRC_TO_DEST_INDEX_TYPE）

| 值 | 名称 | 含义 |
|----|------|------|
| 0 | `HOST2N9` | Host → WM (N9) |
| 1 | `CR42N9` | CR4 → N9 |
| 2 | `HOST2CR4` | Host → WA (CR4) |
| 4 | `HOST2WO` | Host → WO |
| 5 | `HOST2ALL` | 广播到所有 MCU |

---

## 13. 巨型 FW 命令/事件文件

### 13.1 cmm_fw_uni_cmd.c（36689 行，1.1MB）

按 UNI_CMD_ID_* 分组的独立函数集，每个命令一个 `UniCmd*()` 函数，内嵌：
- TLV handler 表
- CMD_ATTRIBUTE 填充
- `chip_cmd_tx()` 调用

### 13.2 cmm_fw_uni_event.c（9223 行，305KB）

事件分发引擎：
- 全局 dispatch table：`arEventTable[UNI_EVENT_ID_MAX_NUM]`
- ~35 个注册的 Handler
- 统一分发入口：`UniEventUnsolicitDispatch(eid)`

### 13.3 mt_cmd.c（18080 行，572KB）

遗留 `MtCmd*()` 命令函数。内部通过 `#ifdef WIFI_UNIFIED_COMMAND` 条件编译委托到 `UniCmd*()`：
- `WIFI_UNIFIED_COMMAND` 定义时 → 委托给 UniCmd 路径
- 未定义时 → 使用传统 EXT_CMD 路径

### 13.4 mt_cmd.h（10334 行）

全部枚举和结构体定义：
- `MT_CMD_TYPE` — Layer 0 命令类型枚举
- `EXT_CMD_TYPE` — Layer 1 扩展命令枚举
- `EXT_EVENT_TYPE` — 扩展事件枚举
- `WO_CMD_ID` — WO MCU 命令 ID
- `CMD_ATTRIBUTE` — 命令属性结构体
- `cmd_msg` — 命令消息结构体
- `FW_TXD` — 固件 TX 描述符
- `EVENT_RXD` — 事件 RX 描述符

### 13.5 cmm_fw_uni_cmd.h（10015 行）

统一命令头文件：
- `UNI_CMD_TYPE` 完整枚举
- `UNI_CMD_HEADER` 结构体（16 字节）
- 每个 TLV 子结构体定义（BSS_INFO_BASIC、STAREC_BASIC 等）

---

## 14. 核心结构体

### 14.1 cmd_msg — 主机与 MCU 通信载体

```
cmd_msg
├─ CMD_ATTRIBUTE attr
│   ├─ mcu_dest:16     — 路由目标 (HOST2N9/CR42N9/HOST2CR4/HOST2WO/HOST2ALL)
│   ├─ type:8          — Layer 0 命令类型 (EXT_CID/CMD_ACCESS_REG/INIT_CMD_ID_CR4)
│   ├─ ext_type:8      — Layer 1 扩展类型 (EXT_CMD_*)
│   ├─ ctrl:           — 控制标志 (flags/expect_size/wait_ms_time)
│   └─ rsp:            — 响应回调 (wb_buf/handler/to_handler)
├─ seq:4               — 序列号 (0-15, 0 表示不需响应)
├─ retry_times         — 已重试次数
└─ state               — 状态机：illegal → tx_start → ... → rx_done
```

### 14.2 CMD_ATTRIBUTE 详解

```c
CMD_ATTRIBUTE {
    mcu_dest:16       // MCU 目标路由
    type:8            // MT_CMD_TYPE (cid)
    ext_type:8        // EXT_CMD_TYPE (ext_cid)
    ctrl: {
        flags         // NEED_FW_RSP | NEED_RETRY | NEED_SYNC_WITH_FW | SET_QUERY | CMD_NA | CMD_LEN_VAR | UNI_CMD
        expect_size   // 期望响应大小
        wait_ms_time  // 等待超时 (ms)
    }
    rsp: {
        wb_buf        // 回写缓冲区
        handler       // 回调函数
        to_handler    // 回调上下文
    }
}
```

### 14.3 FW_TXD — 固件 TX 描述符（12 字节）

```
FW_TXD {
    length:16          // payload 长度
    pq_id:8            // 优先级队列 ID
    cid:8              // Layer 0 命令类型 (MT_CMD_TYPE)
    pkt_type_id:8      // 包类型 ID
    set_query:1        // 1=设置, 0=查询
    seq_num:7          // 序列号
    ext_cid:8          // Layer 1 扩展命令 (EXT_CMD_TYPE)
    s2d_index:8        // 源到目标路由索引
    ext_cid_option:8   // 扩展选项 (ACK/UNI_CMD/SET_QUERY 等)
}
```

### 14.4 UNI_CMD_HEADER — 统一命令头部（16 字节）

```
UNI_CMD_HEADER {
    header_0: {
        length:16      // payload 总长度
        cid:16         // Layer 2 命令 ID (UNI_CMD_TYPE)
    }
    header_1: {
        seq_num:8      // 序列号
        frag_num:8     // 分片编号
        pkt_type_id:8  // 包类型 ID
        reserved:8
    }
    header_2: {
        checksum:16    // 校验和
        s2d_index:8    // 源到目标路由
        option:8       // 选项 (ACK/UNI_CMD/SET_QUERY)
    }
    header_3: {
        reserved:32
    }
}
```

---

## 15. 命令执行流程

### 15.1 发送路径

```
上层调用 MtCmdSendMsg()
  │
  ├─ AndesAllocCmdMsgGe()             ← 分配 cmd_msg + net_pkt
  │
  ├─ AndesInitCmdMsg()                ← 设置 attr (type/ext_type/dest)
  │
  ├─ AndesQueueTailCmdMsg(&ctl->txq)  ← 入队 TX 队列
  │
  └─ AndesDequeueAndKickOutCmdMsgs()  ← 出队并发送
       │
       ├─ IS_CMD_MSG_UNI_CMD_FLAG_SET?
       │   ├─ YES → fill_uni_cmd_header()   ← 添加 16 字节统一头
       │   └─ NO  → fill_cmd_header()       ← 添加 12 字节 FW_TXD
       │
       └─ chip_ops->MtCmdTx() → HIF → DMA → MCU 邮箱
```

### 15.2 等待响应

```
AndesWaitForCompleteTimeout()
  │
  ├─ 超时 → 重传 (最多 3 次) → tx_doneq
  │
  └─ 成功 → tx_doneq → AndesCmdMsgBh(tasklet) → 释放
```

### 15.3 事件接收

```
bus 中断 → mtk_mcu_rx_event()
  │
  ├─ 非请求事件 → ops->rx() → 分发到上层状态机
  │
  └─ 请求事件 → res_q → wake_up → mcu_parse_response()
```

---

## 16. 固件下载（mcu_wa.c）

### 16.1 WA MCU 固件下载流程

```
1. request_firmware()               ← 加载 .bin 文件 / 内嵌头
      │
2. mcu_wa_init_download()           ← MCU_CMD_TARGET_ADDRESS_LEN_REQ
      │                               写入 addr / len / mode
      │
3. mcu_wa_send_firmware()           ← MCU_CMD_FW_SCATTER
      │                               每片 ≤ (4096 - mcu_txd 头大小)
      │
4. mcu_wa_start_firmware()          ← MCU_CMD_FW_START_REQ
      │
5. 轮询 FW_STATE_WACPU_RDY(7)      ← 等待就绪
```

### 16.2 固件下载模式标志

| 位 | 标志 | 含义 |
|----|------|------|
| BIT0 | `AES_ENCRYPT` | AES 加密传输 |
| BIT3 | `RESET_IV` | 重置加密 IV |
| BIT6 | `SCRAMBLE` | 数据加扰 |
| BIT31 | `NEED_RESPONSE` | 需要响应 |

### 16.3 ROM 补丁地址

```
MCU_PATCH_ADDRESS = 0x200000
```

---

## 17. andes_mt.c 事件分发（5670 行）

MT 平台特定事件处理，~80 个事件 Handler。

### 17.1 频谱类

- `WifiSpectrumRawDataHandler` — 频谱原始数据
- `ExtEventWifiSpectrumUnSolicit*` 系列 — 频谱非请求事件

### 17.2 iCap 类

- `ICapRawDataHandler` — iCap 原始数据
- `ExtEventICap*` 系列 — iCap 事件

### 17.3 波束成形类

- `ExtEventBfStatusRead` — 波束赋形状态读取

### 17.4 热保护类

```
EventThermalProtectHandler()           ← 总入口
  ├─ EventThermalProtDutyNotify()      ← 占空比通知
  ├─ EventThermalProtRadioNotify()     ← 射频状态通知
  └─ EventThermalProtReasonNotify()    ← 触发原因通知
```

### 17.5 Beacon 类

- `MtUpdateBcnToMcu` / `MtUpdateBcnToMcuV2` — Beacon 模板更新到 MCU

### 17.6 CSI 类

- `AndesCSICtrl` — CSI 控制
- `ExtEventCSICtrl` — CSI 事件

### 17.7 预校准类

- `PreCalTxLPF` — TX LPF 预校准
- `PreCalTxIQ` — TX IQ 预校准
- `PreCalTxDC` — TX DC 预校准
- `PreCalRxFI` — RX FI 预校准
- `PreCalRxFDStoreProcHandler` — RX FD 存储处理

---

## 18. fw_cmd.c 命令实现（5788 行）

~70 个命令构建函数，每个命令一个函数，统一使用以下模式：

```
AndesAllocCmdMsg()
  → SET_CMD_ATTR_*()
  → AndesInitCmdMsg()
  → 填充数据
  → AndesAppendCmdMsg()
  → AndesSendCmdMsg()
```

### 18.1 按类别分组

**寄存器访问：**
- `CmdAccessRegWrite` / `CmdAccessRegRead`

**信道控制：**
- `CmdChPrivilege`

**WTBL 操作：**
- `CmdExtWtblUpdate` — 总入口
- `WtblDwQuery` / `WtblDwSet` — 双字查询/设置

**STA 记录：**
- `CmdExtStaRecUpdate` — 总入口
- 20+ 内部 `StaRecUpdate*` 子函数：
  - 密钥安装 (`StaRecUpdateKey*` 系列)
  - 速率控制 (`StaRecUpdateRate*` 系列)
  - HE/EHT 能力 (`StaRecUpdateHe*`, `StaRecUpdateEht*` 系列)
  - MLD 操作 (`StaRecUpdateMld*` 系列)

**BSS 信息：**
- `CmdExtBssInfoUpdate` — 总入口
- 18+ 内部 `bssUpdate*` 子函数：
  - 基础参数 (`bssUpdateBasic`)
  - 速率/保护 (`bssUpdateRate`, `bssUpdateProtect`)
  - Beacon 管理 (`bssUpdateBeacon*` 系列)
  - MLD BSS (`bssUpdateMld*` 系列)

**密钥安装：**
- `fill_key_install_cmd` — 传统密钥安装
- `fill_key_install_cmd_v2` — V2 密钥安装

**多播：**
- 7 个 `CmdMcast*` 函数

**测试：**
- `CmdExtGeneralTest*` 系列

**SER：**
- `CmdExtSER`

---

## 19. 补充总结

| 新增指标 | 数值 |
|---------|------|
| 命令层级 | 3 层 (MT_CMD_TYPE → EXT_CMD_TYPE → UNI_CMD_TYPE) |
| Layer 2 UNI_CMD 命令数 | ~55 |
| MCU 类型数 | 4 (WM/WA/WO/DSP) |
| 路由方式数 | 5 (HOST2N9/CR42N9/HOST2CR4/HOST2WO/HOST2ALL) |
| FW_TXD 大小 | 12 字节 |
| UNI_CMD_HEADER 大小 | 16 字节 |
| cmd_msg 状态机阶段 | 6 (illegal→tx_start→…→rx_done) |
| cmm_fw_uni_cmd.c 规模 | 36689 行 / 1.1MB |
| cmm_fw_uni_event.c 规模 | 9223 行 / 305KB |
| mt_cmd.c 规模 | 18080 行 / 572KB |
| mt_cmd.h 规模 | 10334 行 |
| cmm_fw_uni_cmd.h 规模 | 10015 行 |
| fw_cmd.c 规模 | 5788 行 (~70 个命令构建函数) |
| andes_mt.c 规模 | 5670 行 (~80 个事件 Handler) |
| 固件下载数据片上限 | 4096 - mcu_txd 头 |
| WA MCU 就绪状态 | FW_STATE_WACPU_RDY(7) |
| ROM 补丁基地址 | 0x200000 |
| cmd_msg seq 范围 | 0-15 (0=不需响应) |
| 重传最大次数 | 3 |
