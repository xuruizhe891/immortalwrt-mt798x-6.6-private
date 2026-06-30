# Common 核心模块深度架构

> 阅读范围: `src/mt_wifi/common/` 目录核心文件
> 阅读方式: 逐行阅读关键函数和数据流
> 文件: cmm_info.c (24249行), cmm_cfg.c (14579行), cmm_data.c (7562行), mlme.c (7069行)

---

## 一、cmm_info.c — 信息查询与命令接口 (24249行)

### 1.1 MCS 速率映射表

文件开头包含各代 WiFi 标准的 MCS 物理速率映射表：

| 标准 | 带宽 | GI | 空间流 | 位置 |
|------|------|-----|--------|------|
| 11n | 20/40MHz | 800/400ns | 1-3 SS | 行44-105 |
| 11ac | 20/40/80/160MHz | 800/400ns | 1-4 SS | 行56-102 |
| 11ax/HE | 20/40/80/160MHz | — | 1-4 SS | 行152-420 |
| 11be/EHT | 20/40/80/160/320MHz | — | 1-4 SS | 行111-144 |

EHT 320MHz 4SS 最高速率: 11529 * 2 = 23058 Mbps (行142: `576, 1152, 1729, 2305, 3458, 4611, 5188, 5764, 6917, 7686, 8647, 9607, 10376, 11529`)

### 1.2 Channel Operation 锁机制 (ChOp)

三态互斥锁，基于 BitMask + Completion + Timer 实现：

```c
// 数据结构
struct ChOpCtrl {
    UINT32 ChOpOwnerBitMask;   // 当前持有者
    UINT32 ChOpWaitBitMask;    // 等待队列
    struct completion ChOpDone; // 完成同步
    struct timer_list ChOpTimer;
    BOOLEAN ChOpTimerRunning;
    spinlock_t ChOpLock;
};
```

**优先级规则**: 更高的 bit 位 = 更高优先级 owner。

**关键函数**:

1. `TakeChannelOpCharge(pAd, wdev, owner, wait)` — 获取信道操作权
   - owner 为空时检查 ChOpWaitBitMask 是否有更高优先级等待者
   - wait=TRUE 时阻塞等待，每10秒检查一次 Completion
   - 获取成功后启动 CH_OP_MAX_HOLD_TIME 超时定时器
   
2. `ReleaseChannelOpCharge(pAd, wdev, owner)` — 释放信道操作权
   - 清除 owner bit
   - 如果 owner bitmask 为空，触发 Completion 唤醒所有等待者
   - 取消超时定时器

3. `ChOpTimeout` — 超时回调
   - 强制清除所有 ChOpOwnerBitMask bits
   - 触发 `RTMP_OS_COMPLETE_ALL` 唤醒等待者
   - **这是防止 WiFi 信道操作卡死的最后防线**

4. `ReleaseChannelOpChargeForCurrentOwner` — 特殊保护
   - **PARTIAL_SCAN / SCAN owner 不允许被外部释放** (行1349-1354)
   - 只有非 SCAN owner 才能被强制释放

**诊断价值**: 如果 WiFi 信道切换卡住，查 `ChOpOwnerBitMask` 和 `ChOpWaitBitMask` 确定哪个 owner 死锁。

### 1.3 固件版本查询

```c
show_driverinfo_proc() {
    // AP模式: AP_DRIVER_VERSION
    // STA模式: STA_DRIVER_VERSION
    // FW ver, HW ver, CHIP ID
    
    // HWIFI模式: 3个CPU的固件版本
    hwifi_get_fw_info(pAd, WM_CPU, fw_ver, build_date, fw_ver_long);
    hwifi_get_fw_info(pAd, WA_CPU, fw_ver, build_date, fw_ver_long);
    hwifi_get_fw_info(pAd, DSP_CPU, fw_ver, build_date, fw_ver_long);
    
    // 写入 /tmp/log/FW_version.txt
    fw_ram_ver_to_file(fw_ver_long);
}
```

### 1.4 硬件频率计 (freq_meter)

直接操作芯片寄存器测量实际时钟频率：

```c
// 寄存器定义
#define WF_TOP_CFG_ADDR      0x80020100  // TOP配置
#define WF_CLKGEN_ON_TOP_ADDR 0x8002E01C // 时钟生成器

freq_meter_get(l1_clk, l2_clk) {
    // l1_clk=0: OSC_CLK (32*1000倍频)
    // l1_clk=1, l2_clk=2: EXPLL_CLK (32*1000*8倍频)
    // l1_clk=1, l2_clk=3: WFDMA_CLK (32*1000*8倍频)
    
    步骤:
    1. BIT[23]=0 禁频检测
    2. BIT[27]=0 禁时钟门控
    3. BIT[28:29]=l1_clk 选测量时钟
    4. BIT[17:19]=l2_clk 选高级时钟(l1=1时)
    5. BIT[20:22]=1 设分频
    6. BIT[27]=1 启时钟门控
    7. BIT[23]=1 启频检测
    8. 等待 BIT[16]==1 (检测完成, 超时1000ms)
    9. 读 BIT[0:15] 测量计数器
}
```

**诊断价值**: WiFi 时钟不稳导致掉线时，可用频率计验证 OSC/EXPLL/WFDMA 实际频率。

### 1.5 MLD Beacon 查询

`crit_upd` 命令支持 debug 模式查询 Beacon 中各 IE 的 bss_chg_cnt：
- MLD IE: offset 13 读 chg_cnt
- RNR IE: offset 19, 每23字节一跳, 最多64个
- MBSSID IE: offset 38, 每41字节一跳, 最多32个

---

## 二、cmm_cfg.c — 配置管理 (14579行)

### 2.1 物理模式映射 (CFG_WMODE_MAP)

25个配置编号到 wmode bitmask 的映射表：

| cfg_mode | 名称 | wmode bits |
|----------|------|-----------|
| 0 | B/G mixed | WMODE_B\|WMODE_G |
| 5 | A/B/G/N mixed | WMODE_B\|G\|GN\|A\|AN |
| 12 | VHT N ABG mixed | B\|G\|GN\|A\|AN\|AC |
| 16 | AX 2.4G | B\|G\|GN\|AX_24G |
| 17 | AX 5G | A\|AN\|AC\|AX_5G |
| 18 | AX 6G | AN\|AC\|AX_5G\|AX_6G |
| 23 | BE 2.4G | B\|G\|GN\|AX_24G\|BE_24G |
| 24 | BE 5G | A\|AN\|AC\|AX_5G\|BE_5G |
| 25 | BE 6G | AN\|AC\|AX_5G\|AX_6G\|BE_6G |
| 28 | BE 2.4G/5G/6G | 全频段 |

### 2.2 wmode 验证 (wmode_valid_and_correct)

根据芯片 cap 自动修正 wmode，裁减不支持的 band：

```c
BOOLEAN wmode_valid_and_correct(pAd, wmode) {
    if (wmode == WMODE_INVALID)
        *wmode = 全频段支持; // 默认值
    
    // 逐层裁减: 6G→5G→2G→N→AC→AX→BE
    if (WMODE_CAP_6G(*wmode) && !PHY_CAP_6G(cap->phy_caps))
        *wmode &= ~(WMODE_AX_6G | WMODE_BE_6G);
    // ... 依此类推
    
    if (*wmode == 0)
        *wmode = 全频段支持; // 保底
}
```

### 2.3 信道优先级解析 (ParseChPriority)

ACS 信道优先级格式: `"36-48:1,52-64:3,100-112:4,144:0"`
- start_ch-end_ch:priority 或 ch:priority
- priority 范围: CHAN_PRIO_UNAVAILABLE ~ CHAN_PRIO_MAXIMUM
- 最大 MAX_NUM_OF_CHANNELS 个段
- 设置后 chan_prio_valid = TRUE

### 2.4 带宽字符串映射

| BW值 | 字符串 | 含义 |
|------|--------|------|
| BW_5 | "5" | 5MHz |
| BW_10 | "10" | 10MHz |
| BW_20 | "20" | 20MHz |
| BW_40 | "20/40" | 40MHz |
| BW_80 | "20/40/80" | 80MHz |
| BW_8080 | "20/40/80/160NC" | 非连续160MHz |
| BW_160 | "20/40/80/160C" | 连续160MHz |
| BW_320 | "20/40/80/160C/320" | 320MHz (11be) |

### 2.5 无线统计 (Get_Radio_Statistics)

区分芯片类型的统计来源：

| 芯片 | TX计数 | RX计数 | 丢弃 | 错误 |
|------|--------|--------|------|------|
| MT7915/MT799x/MT798x/BELLWETHER | TransmittedFragmentCount | RxMpduCount | RxFifoFullCount | RxFcsErrorCount |
| 老芯片 | 同上 | ReceivedFragmentCount | Counters8023.RxNoBuffer | FCSErrorCount |

TR181 信道变更计数: Total = Manual + AutoStartup + AutoUser + AutoRefresh + AutoDFS

### 2.6 安全模式编号 (Get_ScanSecurityMode)

| 编号 | 模式 |
|------|------|
| 0 | OPEN |
| 1 | WEP |
| 2 | WPA-PSK |
| 3 | WPA2-PSK |
| 4 | WPA/WPA2-PSK |
| 5 | WPA-Enterprise |
| 6 | WPA2-Enterprise |
| 7 | WPA/WPA2-Enterprise |
| 8 | WPA3-SAE |
| 9 | WPA2-PSK+WPA3-SAE |
| 10 | WPA3-Enterprise |

---

## 三、cmm_data.c — 数据路径 (7562行)

### 3.1 User Priority 到 Access Category 映射

```c
// WMM_UP2AC_MAP: UP→AC
UCHAR WMM_UP2AC_MAP[8] = {
    QID_AC_BE,  // UP0
    QID_AC_BK,  // UP1
    QID_AC_BK,  // UP2
    QID_AC_BE,  // UP3
    QID_AC_VI,  // UP4
    QID_AC_VI,  // UP5
    QID_AC_VO,  // UP6
    QID_AC_VO   // UP7
};

// 反向: AC→UP
UCHAR ac_queue_to_up[4] = {
    1, // AC_BK→UP1
    0, // AC_BE→UP0
    5, // AC_VI→UP5
    7  // AC_VO→UP7
};
```

### 3.2 RX 包信息填充 (fill_rx_pkt_info)

HWIFI 模式下的 RX 包处理——关键区分 **硬件头转换** (fRX_HDR_TRANS) 模式：

**硬件头转换模式** (fRX_HDR_TRANS set):
- WCID→wdev 查找 (wdev_search_by_wcid)
- 备选: wdev_search_by_band_omac_idx
- BMC WCID2→WCID 切换检测
- 根据 ToDs/FrDs 标志提取四地址:
  - (0,0) IBSS: Addr1=data, Addr2=data+6, Addr3=wdev->bssid
  - (0,1) From AP: Addr1=data, Addr2=bssid, Addr3=data+6
  - (1,0) To AP: Addr1=bssid, Addr2=data+6, Addr3=data
  - (1,1) WDS: Addr1=if_addr, Addr2=FC+2, Addr3=data, Addr4=data+6
- AMSDU 地址特殊处理

**标准模式** (非 HDR_TRANS):
- 固定偏移: Addr1=data+4, Addr2=data+10, Addr3=data+16
- 4-address 帧: Addr4=data+24
- Sequence Number: FC[22:23] 解析 FN/SN

### 3.3 TX 以太帧分类 (RTMPCheckEtherType)

完整的 TX 侧数据包分类器：

```
以太帧
├── TypeLen <= 1500 (802.3 LLC)
│   ├── 0xAA 0xAA 0x03 → LLC/SNAP (跳过8字节)
│   └── 01:80:c2:00:00:00 + 0x42 0x42 0x03 → STP桥接 (放行)
├── TypeLen == 0x8100 (VLAN)
│   ├── 提取 PCP (3bit UP)
│   ├── CheckQosMapUP (QoS Map映射)
│   ├── DSCP→UP 映射 (MCU offload时CR4处理)
│   └── 跳过4字节VLAN标签
├── TypeLen == 0x0800 (IPv4)
│   ├── 提取 IP TOS DSCP (6bit)→UP
│   ├── DHCP (port 67/68): HIGH_PRIO + TX_LEGACY_FRAME
│   ├── ICMP: HIGH_PRIO + TX_LEGACY_FRAME
│   ├── TCP: 标记 TCP
│   └── UDP: WNM Proxy ARP 检查
├── TypeLen == 0x86DD (IPv6)
│   └── 提取 Traffic Class DSCP→UP
└── TypeLen == 0x0806 (ARP)
    └── Proxy ARP 处理
```

### 3.4 VLAN 标签处理 (ap_fp_tx_pkt_vlan_tag_handle)

五种 TX VLAN 策略：

| 策略 | 行为 |
|------|------|
| VLAN_TX_DROP | 丢弃 VID 不匹配的包 |
| VLAN_TX_ALLOW | 放行不匹配的 VID |
| VLAN_TX_KEEP_TAG | 保留原始标签 |
| VLAN_TX_REPLACE_VID | 替换 VID（保留PCP） |
| VLAN_TX_REPLACE_ALL | 替换 VID+PCP |

双层 VLAN 处理：驱动层 untag 第1层，MDP 硬件 untag 第2层。

skb_cloned 检测后被复制（skb_copy，非 skb_unshare以避免 double free）。

### 3.5 EAPoL 帧重构 (rebuild_802_11_eapol_frm)

将 802.3 格式的 EAPoL 帧重构为 802.11 格式：
- QoS 帧: +2字节 QoS Control + 6字节 SNAP
- 非 QoS 帧: +6字节 SNAP
- 使用 skb_push 在头部扩展

### 3.6 控制帧处理 (dev_rx_ctrl_frm)

| 子类型 | 处理 |
|--------|------|
| SUBTYPE_BLOCK_ACK_REQ | bar_process + BA session tear down |
| SUBTYPE_BLOCK_ACK | BA bitmap 解析 |
| SUBTYPE_PS_POLL | AID 验证 + RtmpHandleRxPsPoll |
| SUBTYPE_TRIGGER | FW log dump + 日志 |

---

## 四、mlme.c — MAC 层管理实体 (7069行)

### 4.1 速率与 RSSI 安全阈值

```c
// OFDM 速率到 RXWI MCS 映射
OfdmRateToRxwiMCS[12] = {0,0,0,0,0,1,2,3,4,5,6,7};
// RATE_6→MCS0, RATE_9→MCS1, ... RATE_54→MCS7

// RSSI 安全阈值 (dBm)
RssiSafeLevelForTxRate[] = {
    -92(1M), -91(2M), -90(5.5M), -87(11M),
    -88(6M), -86(9M), -85(12M), -83(18M),
    -81(24M), -78(36M), -72(48M), -71(54M),
    -40(72M), -40(100M)
};
```

### 4.2 默认 EDCA 参数

| AC | AP AIFSN | STA AIFSN | CWmin | CWmax(CW) | TXOP(AP) | TXOP(STA) |
|----|----------|-----------|-------|----------|----------|-----------|
| BK (0) | 3 | 3 | 4 | 6(63) / 10(1023) | 0 | 0 |
| BE (1) | 7 | 7 | 4 | 10(1023) | 0 | 0 |
| VI (2) | 1 | 2 | 3 | 4(15) | 94 | 94 |
| VO (3) | 1 | 2 | 2 | 3(7) | 47 | 47 |

### 4.3 每秒 MIB 统计更新 (Update_Mib_Bucket_One_Sec)

从每毫秒 MIB 桶 (MsMibBucket[2]) 聚合到每秒桶：
- ChannelBusyTimeCcaNavTx: 信道忙时间 (CCA+NAV+TX)
- OBSSAirtime: OBSS 空中占用时间
- MyTxAirtime / MyRxAirtime: 本 BSS 收发空中时间
- EDCCAtime / MdrdyCount / PdCount
- RxCckMdrdyTime / RxOfdmLgMixedMdrdyTime / RxOfdmGreenMdrdyTime
- MyMac2phyTxTime: MAC 到 PHY 的 TX 时间

**调整公式**:
```
AirTime = OBSSAirtime + MyRxAirtime
MdrdyTime = RxCckMdrdyTime + RxOfdmLgMixedMdrdyTime + RxOfdmGreenMdrdyTime
Percent = MdrdyTime * 100 / AirTime
OBSS_Data_Time = OBSSAirtime * Percent / 100
IBSS_RX_Data_Time = MyRxAirtime * Percent / 100
IBSS_TX_Data_Time = MyMac2phyTxTime - MibBss0CtrlFrameCntTime*30 - MibCntAmpduTime*(20+20+4+26)
```

上限 800000 (800ms/秒)，下限 150000-200000 时减去 50000。

### 4.4 MLME 周期执行 (MlmePeriodicExec)

```c
每秒执行一次:
1. VapEventNotifyPreHandler (vAP事件)
2. MlmeDynamicTxRateSwitching (动态速率切换)
3. AP模式: APMlmePeriodicExec → Show_QoSLoad_Proc
4. STA模式: STAMlmePeriodicExec (Beacon丢失检测+自动重连)
5. 混合模式: APCLI处理 (2040共存扫描+PSM变化检测)
6. RTMP_SECOND_CCA_DETECTION
7. MlmeResetRalinkCounters (重置计数器)
8. RTMP_MLME_HANDLER (MLME状态机调度)
9. scan_partial_trigger_checker
10. WSC_HDR_BTN_MR_HANDLE (WPS按钮)
11. 6GHz AFC定时器
```

### 4.5 低速率客户端踢出 (RATE_PRIOR)

```c
if (McsLowRateRxCount * 10 > LowRateRatioThreshold * McsTotalRxCount) {
    // 加入黑名单 (BlackList)
    // 发送 DEAUTH (REASON_UNSPECIFY)
    // BlackListTimeout 后自动移出
}
```

### 4.6 MLME 消息队列

双链表实现的消息队列：

```c
struct MLME_QUEUE {
    spinlock_t Lock;
    UINT32 Num;
    UINT32 MaxLen;
    struct list_head EntryFreeHead;  // 空闲元素链表
    struct list_head EntryInuseHead; // 在用元素链表
};
```

**入队流程 (MlmeEnqueue)**:
1. `MsgTypeSubst`: 根据 wdev 类型路由到对应状态机
   - AP: `APMsgTypeSubst` → `ap_rx_mgmt_drop` 检查
   - STA: `MsgTypeSubst`
   - WDS: `WdsMsgTypeSubst`
   - APCLI: `ApCliMsgTypeSubst`
2. EHT MLO: 非 setup_link_entry 的消息重路由到实际 link entry
3. wdev 状态检查: `if_up_down_state` 必须为 TRUE
4. DFS_SLAVE: Beacon 在 slave 停止时重定向到 apcli
5. 从 EntryFreeHead 取元素 → 零初始化 → 填充 → 加入 EntryInuseHead
6. **队列半满保护**: `Queue->Num >= Queue->MaxLen / 2` 时拒绝入队
7. `RTMP_MLME_HANDLER(pAd)` 立即触发调度

**MLME_QUEUE_ELEM 内容**:
- Machine (状态机类型), MsgType (消息类型), MsgLen
- wdev 指针, WCID, OpMode
- rssi_info (RSSI/SNR), Channel, RxPhyMode
- TimeStamp (TSF时间戳)
- Msg[] (管理帧数据)

### 4.7 STA 周期执行 (STAMlmePeriodicExec)

```
1. PSM 倒计时 (CountDowntoPsm)
2. MIC 错误 60秒阻塞
3. ETH_CONVERT_MODE_CLONE: MAC克隆切换触发断开重连
4. Beacon 丢失检测 (MlmeCalculateChannelQuality):
   - 扫描期间跳过检测 (bImprovedScan)
   - MT7636 PSM: 固件处理 Beacon 丢失
5. ASIC 温度补偿 (RTMP_CHIP_ASIC_TEMPERATURE_COMPENSATION)
6. Ad-Hoc Beacon 丢失: ADHOC_BEACON_LOST_TIME 后 DEAUTH
7. 自动重连: MlmeAutoReconnectLastSSID (每3秒一次)
```

### 4.8 QoS Null 帧注入

`build_qos_null_injector`: 构建 QoS Null 帧用于测试
- SubType=QOS_NULL, ToDs=0, FrDs=1
- EOSP=1, NO_ACK=1 (bit4+bit5 of QoS Control)
- Duration = Dsifs + RTMPCalcDuration(RATE_12, frm_len)
- 目标地址: BROADCAST_ADDR

`RtmpEnqueueNullFrame`: 发送空帧到特定客户端
- AP模式: ToDs=0, FrDs=1 (Addr1=Client, Addr2=if_addr, Addr3=bssid)
- QoS Null: +2字节 QoS Control (EOSP位 + User Priority)
- 通过 `MiniportMMRequest(MGMT_USE_QUEUE_FLAG | WMM_UP2AC_MAP[7])` 发送
- AC_VO 优先级

---

## 五、跨模块交互总结

### 5.1 数据路径总览

```
TX方向:
net_dev→RTMPCheckEtherType(分类)→VLAN处理→WMM UP映射
→HNAT?{PPE bypass}/Wireless→asic_hw_tx→WFDMA→WF MAC

RX方向:
WF MAC→WFDMA→RX_BLK填充→fill_rx_pkt_info(HDR_TRANS)
→VLAN处理→HNAT?{PPE bypass}/netif_rx
```

### 5.2 HNAT/PPE 交互点

- `RTMPCheckEtherType`: DHCP/ICMP 标记 LEGACY_FRAME 禁硬件加速
- `fTX_HDR_TRANS`: 硬件头转换模式下 TX 走快速路径
- DSCP→UP 映射: MCU offload 时由 CR4 处理

### 5.3 ChannelOp 锁的模块范围

所有需要互斥的信道操作:
- 信道切换 (AsicSwitchChannel)
- 扫描 (PARTIAL_SCAN/SCAN owner 受保护)
- DFS 检测
- ACS 信道选择

---

## 六、初始化链路（rtmp_init.c + rtmp_init_inf.c）

### 6.1 RTMP 适配器初始化完整调用链

1. `RTMPAllocAdapterBlock()`（rtmp_init.c L68）— 分配 RTMP_ADAPTER 内存，初始化资源链表、SpinLock、MlmeQueue、hdev_ctrl、wpf_config
2. `RtmpRaDevCtrlInit()`（L2004）— 驱动设备控制初始化（OpMode、infType、hdev_resource_init、HOOK）
3. `UserCfgInit()`（L625）— 大规模配置初始化：CommonCfg/ApCfg/StaCfg/wdev 全部默认值设置
4. `WfEPROMSysInit()`（L231）— EEPROM 读取→hc_radio_init→nickname
5. `NICInitializeAdapter()`（L274）— 硬件初始化：WfMacInit→WfPhyInit

### 6.2 基础设施（rtmp_init_inf.c）

- `mt_wifi_init()`（L406）— WiFi 驱动总入口：soft 初始化→hw_start→MlmeInit→tr_ctl_init→模式 init→mt_sys_ready
- `rtmp_sys_init()`（L135）— 系统初始化链：RtmpMgmtTask→bcn_bpcc→HwCtrl→rtmp_cfg_init→QM→TM
- `RTMPDrvOpen()`（L622）— 接口 up：设 START_UP、auto reconnect、安全策略

---

## 七、wdev WiFi 设备管理（wdev.c，1423行）

- `wdev_list[WDEV_NUM_MAX=32]`：RTMP_ADAPTER 统一管理所有 WiFi 设备的数组
- `wdev_init()`（L432）— 创建 wifi_dev → wdev_idx_reg() 注册到 wdev_list
- `wdev_deinit()`（L540）— 销毁并注销
- `wdev_phy_default_init()`（L1202）— 按 band_idx 设默认 PhyMode/channel：BAND0→2.4G ch6, BAND1→5G ch36, BAND2→6G ch37

---

## 八、队列管理（qm.c 2106行 + fp_qm.c 1463行）

双模式 QM 系统，通过芯片能力 `cap->qm` 选择：

- **通用 QM（ge_qm）**：per-band 的管理帧队列 + 高优先级队列 + 4 个 AC TX SWQ FIFO 环形队列；`ge_enq_req/ge_deq_req` 操作 per-AC FIFO
- **Fast Path QM（fp_qm）**：数据包绕过 per-STA 软件队列直通硬件；优先级：管理帧 > 高优先级 > BMC > 普通数据；`fp_hwifi_tx_pkt_deq_func` 是核心出队函数
- 流控：SWQ+POST_SWQ 超过阈值时 netif_stop_queue

---

## 九、QoS 管理（qos.c 1796行）

- DSCP→UP 默认映射表 `dft_dscp2up_tbl[64]`
- QoS Map IE 解析填充 `DscpException[]` + `DscpRange[]` → `dscp_pri_map[64]`
- MSCS/SCS 流分类：5-tuple (srcIP,dstIP,srcPort,dstPort,protocol) → `qos_param_table`
- WMM EDCA 参数：cwmin/cwmax/aifsn/txop，通过 `MtCmdEdcaParameterSet` 下发到 MCU

---

## 十、信道管理（rt_channel.c 4309行）

- `BuildChannelListEx()`（L2550）— 根据 CountryCode→GetChRegion()→CreateChList() 生成信道列表
- 三个频段的区域表：`Country_Region_ChDesc_2GHZ[]`（11 区域）、`Country_Region_ChDesc_5GHZ[]`（28 区域）、`Country_Region_ChDesc_6GHZ[]`（8 区域）
- `apply_chan_change()`（L3845）— 实际切信道：安全检查→获取信道权限→rtmp_set_channel
- `update_bw_config()`（L3950）— 联动 HT/VHT/EHT 三层带宽（320MHz 仅 6G+BE）
- MLO CSA 支持：`prepare_mlo_csa/remove_mlo_csa`

---

## 十一、MLD 链路管理（mld_link_mgr.c 3668行）

WiFi 7 MLO 核心实现，全局单例 `mld_device`：

- `mld_link_entry`：`used`, `is_setup_link`, `*wdev`, `ie mld`（带/不带 link info）
- `peer_mld_entry`：`mld_addr[6]`, `single_link[MLD_LINK_MAX]`, BA 状态
- `sta_mld_conn_req()`（L1140）— MLD 连接请求：解析 T2L IE+ML IE→为每个 peer link 调用 `sta_mld_insert_link`
- `sta_mld_link_up/down()`（L1976/2026）— 遍历激活 link 调 wdev_ops

---

## 十二、AFC 6GHz 协调（afc.c 4275行）

- 状态机：IDLE→HOLD（等待 AFC 响应，禁止 TX）→RUN（获得授权）
- `nl80211_afc_daemon_response()`（L2519）— 接收 daemon 响应，解析 PSD/EIRP，更新功率表
- `afc_pwr_calculation()`（L3005）— 查表获取指定信道/带宽的功率限制

---

## 十三、其他辅助模块

- **token.c**（734行）— TX token 环形缓冲管理：`token_tx_enq/deq`，DMA 物理地址绑定，free_id 数组
- **txs.c**（421行）— TX 状态回调分发：`TxsReceiveHandler`→MLME 消息→`mlme_wait_txs_action`→callback
- **cmm_tcprack.c**（1326行）— TCP ACK 缩减：`ReduceTcpAck` 主入口，5 状态（INIT→SS→REDUCTION→CONGESTION→TERMINATION），BIF 计算
- **cmm_sanity.c**（2718行）— 管理帧合法性检查：Beacon/Probe/Auth/Assoc/BA Action 的 IE 完整性和状态码验证
- **wifi_sys_info.c**（2089行）— WIFI_SYS_INFO 含 DevInfo/BssInfo/StaRec 双链表，`bssinfo_feature_decision/starec_feature_decision` 按 chip cap 决定 HW features 位图
- **he_cfg.c**（实际是 TXCMD 调试控制，非 HE 配置，由 `#ifdef CFG_SUPPORT_FALCON_TXCMD_DBG` 保护）
