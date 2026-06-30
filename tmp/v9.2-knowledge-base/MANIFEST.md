# 7230V2 知识库清单

> 逐文件阅读 MTK WiFi 7 驱动源码产出的深度知识库
> 22 篇文档，按硬件底层→软件上层逻辑排序

## 文档目录

### 硬件层

| # | 文档 | 内容 |
|---|------|------|
| 01 | MT7992芯片驱动深度 | MT7992 整体架构: 初始化序列/中断/DMA/固件/EEPROM/TX Power/WTBL/SER/调试 |
| 02 | MT7992寄存器速查 | WTBL基址(0x820D8000)/TX命令9种/TxBF硬件格式/MUAR/EEPROM偏移 |
| 03 | MT7531AE交换驱动深度 | MT7531AE/BE寄存器/SGMII/PLL/PHY校准/初始化序列/线路驱动/EEE |

### 数据路径层

| # | 文档 | 内容 |
|---|------|------|
| 04 | HNAT有线侧深度架构 | PPE 3实例66寄存器/FOE 8种条目格式/NETSYS v2↔v3差别/数据路径4场景/Netfilter 11 hooks/DebugFS 20接口 |
| 05 | WHNAT无线侧深度架构 | WED 100+寄存器/WDMA描述符/Token管理/SER 5级引擎/WPDMA/WDMA错误/procfs 6入口 |
| 06 | 内核补丁深度分析 | 67个补丁逐分析: FOE IB1增量BIND(3002)/MT7992双RX Ring(3056)/DSA/2.5G PHY/EIP97/EEE |

### WiFi 驱动层

| # | 文档 | 内容 |
|---|------|------|
| 07 | wlan_hwifi层深度架构 | PCIe DMA引擎/RRO重排序/WED at hwifi层/BMAC&FMAC/MT7992/四核MCU通信/connac_if/BESRA描述符 |
| 08 | HwCtrl硬件控制深度 | 七层分层/ASIC寄存器读写/EEPROM→EFUSE→FW数据流/速率控制(RA vs FW offload)/TX Power 32种调制/SER四级恢复 |
| 09 | Common核心模块深度 | cmm_info(ChOp锁/MCS表/频率计)/cmm_cfg(wmode映射/信道/统计)/cmm_data(VLAN/以太帧分类)/mlme(MIB/EDCA/消息队列) |
| 10 | 安全与状态机深度 | 34种AKM映射/WPA3 SAE完整握手/FSM四层状态机/BSS Manager Beacon构建/加密硬件加速 |

### WiFi 功能层

| # | 文档 | 内容 |
|---|------|------|
| 11 | AP模块深度 | AP 18个.c文件: 数据路径/MU-MIMO/MURU/ACS/MBSS/APCLI/WDS |
| 12 | STA模块深度 | STA 9个.c文件: 连接管理/APCLI复用/802.11r FT/WPA/OWE |
| 13 | Feature模块深度 | 20个功能: Band Steering/FT/FTM/Hotspot2.0/IGMP/MAP/MBO/OCE/TWT/TxBF/VoW/WPS |
| 14 | OS集成与协议深度 | OS抽象/PCIe驱动/cfg80211/WARP Proxy/WHNAT/协议(EHT/HE/VHT/HT) |

### 系统架构层

| # | 文档 | 内容 |
|---|------|------|
| 15 | 卸载架构深度科普 | WED/WDMA/WARP/WOCPU/HNAT/PPE/FOE/WHNAT 概念入门 |
| 16 | WED硬件架构 | 模块架构/中断/Token/RRO/复位/初始化 |
| 17 | WOCPU架构与协议 | CCIF/DMA ring/固件格式/命令协议/异常处理 |
| 18 | MCU固件命令协议 | 60+统一命令/50+事件/MT7992初始化/TLV编码 |
| 19 | 以太网与交换架构 | QDMA/PDMA/MT7531AE/PHY校准/强制复位 |
| 20 | 配置面全链路 | UI→UCI→dat→驱动→硬件 完整路径 |

### 诊断层

| # | 文档 | 内容 |
|---|------|------|
| 21 | 7230V2-DTS深度 | v1/v2差异/MAC分配/factory/PMIC/LED/拓扑 |
| 22 | 跨模块故障传播链 | 9条故障传播链/诊断命令/恢复步骤/决策树 |

## 统计

- **总计**: 22 篇深度文档
- **总大小**: ~450 KB
- **覆盖源码**: ~1100 文件, ~40 万行代码
- **产出方式**: 7 个子 agent + 用户手动逐行阅读
