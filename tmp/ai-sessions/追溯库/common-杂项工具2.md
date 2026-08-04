# common/ 杂项工具第二组

> 生成日期：2026-07-11
> 路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/`
> 涵盖文件：routing_tab.c、rt_os_util.c、scan_util.c、wifi_sys_notify.c、rt_led.c、rtmp_timer.c、sniffer_prism.c

---

## 目录

1. [routing_tab.c — 4-地址路由表管理](#1-routing_tabc--4-地址路由表管理)
2. [rt_os_util.c — 通用 OS 工具函数](#2-rt_os_utilc--通用-os-工具函数)
3. [scan_util.c — 扫描触发工具](#3-scan_utilc--扫描触发工具)
4. [wifi_sys_notify.c — 系统通知链](#4-wifi_sys_notifyc--系统通知链)
5. [rt_led.c — LED 控制](#5-rt_ledc--led-控制)
6. [rtmp_timer.c — 定时器任务框架](#6-rtmp_timerc--定时器任务框架)
7. [sniffer_prism.c — Prism/11n 嗅探封装](#7-sniffer_prismc--prism11n-嗅探封装)

---

## 1. routing_tab.c — 4-地址路由表管理

**文件**：`common/routing_tab.c`，共 634 行。

**功能概述**：为支持 4-address（WDS/AP-Client 桥接）转发场景，维护一个基于 MAC 地址哈希的路由条目表。记录关联的 STA/PC 背后的终端设备（第 3 层地址和无线站点 ID），并提供老化检测、ARP 保活、条目回收等全生命周期管理。整体由条件宏 `#ifdef ROUTING_TAB_SUPPORT` 控制。

### 核心数据结构

| 符号 | 类型/定义 | 说明 |
|---|---|---|
| `ROUTING_ENTRY` | struct | 路由条目：MAC、WCID、IP 地址、老化时间、重试计数、Flags、链表指针 |
| `ROUTING_HASH_TAB_SIZE` | 宏常量 | 哈希表桶数 |
| `ROUTING_POOL_SIZE` | 宏常量 | 路由条目池容量 |
| `ROUTING_ENTRY_AGEOUT` | 宏常量 | 老化超时（用于 `KeepAliveTime`） |
| `ROUTING_ENTRY_MAX_RETRY` | 宏常量 | ARP 保活最大重试次数 |
| `ROUTING_ENTRY_RETRY_TIME` | 宏常量 | ARP 重试间隔 |
| `pMbss->RoutingTab[]` | 链表数组 | 哈希桶，按 MAC 地址末 5bit 索引 |
| `pMbss->RoutingEntryFreeList` | 链表 | 空闲条目池（SLAB 分配器模式） |
| `pMbss->RoutingTabFlag` | 位图 | 标识哪些功能模块在使用该表 |
| `pMbss->bRoutingTabInit` | BOOLEAN | 表是否已初始化 |

### 对外函数接口

| 函数 | 行号 | 功能简述 |
|---|---|---|
| `RoutingTabInit()` | 34 | 初始化哈希桶 + 条目池 + 自旋锁，按 Flag 标记归属 |
| `RoutingTabDestory()` | 73 | 清除指定 Flag 的所有条目，若所有 Flag 都释放则销毁整个表 |
| `RoutingTabClear()` | 102 | 遍历全表，清除指定 Flag 的条目，回收至空闲池 |
| `RoutingTabGetFree()` | 136 | 从空闲池取出一个空条目 |
| `RoutingTabSetAllFree()` | 157 | 释放所有绑定某 WCID 的条目 |
| `RoutingTabSetOneFree()` | 199 | 释放指定 MAC 的单条条目 |
| `RoutingEntryRefresh()` | 243 | 刷新条目的 `KeepAliveTime` |
| `RoutingEntrySet()` | 263 | 设置条目：填入 MAC、WCID、计算哈希并挂入桶中 |
| `GetHashID()` | 298 | MAC 末字节的低位取模，得哈希索引 |
| `GetRoutingTabHead()` | 309 | 获取指定桶的链表头 |
| `GetRoutingEntryAll()` | 330 | 收集所有符合 WCID + Flag 条件的条目到缓冲区 |
| `RoutingTabGetEntryCount()` | 379 | 返回当前在用的条目数 |
| `RoutingTabLookup()` | 397 | 按 MAC 查找条目，可选择是否刷新存活时间 |
| `RoutingTabARPLookupUpdate()` | 442 | 用 ARP 报文中的 IP 更新条目的 IP 地址 |
| `RoutingHardTransmit()` | 454 | 通过 `wdev_ops` 发送数据包（MCU offload 或直接） |
| `RoutingEntrySendAliveCheck()` | 471 | 构造 ARP Request 探测保活 |
| `RoutingTabMaintain()` | 514 | 主维护函数：遍历所有条目，检查超时并发送 ARP 保活，超多重试则删除 |

### 关键逻辑与典型流程

**初始化与使用模式（引用计数的 Flag 机制）**：
```
RoutingTabInit(pAd, ifIndex, fROUTING_FLAG_A);
// 不同模块（如 AP-Client 和 4-Address Forwarding）
// 可通过不同 Flag 共享同一个路由表
RoutingTabDestory(pAd, ifIndex, fROUTING_FLAG_A);
// 只有所有 Flag 都释放后才会销毁表
```

**路由表维护流程**（`RoutingTabMaintain` 在定时器中周期调用）：
```
1. 获取桥接设备（br-lan）的 MAC 和 IP
2. 遍历所有哈希桶
3. 对每条有效条目：
   a. 若已超时且 IP 不为 0 → 检查是否需 ARP 保活
   b. 若重试次数 ≥ ROUTING_ENTRY_MAX_RETRY → 删除条目
   c. 否则发送 ARP Request，递增 Retry
4. 若有 ARP 发送 → 触发 TX 调度
```

**查找链路**：`RoutingTabLookup → GetHashID → GetRoutingTabHead → 遍历链表 MAC_ADDR_EQUAL → IS_WCID_VALID → 返回 pRoutingEntry`

### 宏依赖

- `ROUTING_TAB_SUPPORT` — 文件整体开关
- `A4_CONN` — 附加第 4 地址连接优化标记（`NeedRefresh` 字段）
- `MAC_REPEATER_SUPPORT` — 桥接 MAC 来源，优先取 `pAd->ApCfg.BridgeAddress`
- `LINUX` — 遍历 net_device 查找网桥接口

### 跨模块调用

| 调用目标 | 用途 |
|---|---|
| `entry_get(pAd, Wcid)` | 通过 WCID 获取站点表条目 `PMAC_TABLE_ENTRY` |
| `arp_create()` | Linux 内核 ARP 包构造 |
| `qm_ops->schedule_tx_que()` | 触发 TX 队列调度 |
| `wdev_ops->fp_send_data_pkt / send_data_pkt` | 实际数据包发送 |

---

## 2. rt_os_util.c — 通用 OS 工具函数

**文件**：`common/rt_os_util.c`，共 330 行。

**功能概述**：提供 O S 无关的通用工具函数，包括物理速率计算、随机数生成、文件 I/O 封装、延时、内核引用计数（非 Linux 平台）等。

### 核心数据

**速率映射表 `RalinkRate[256]`（行 25-45）**：
包含 256 个速录条目（单位：500kbps），涵盖：
- CCK (0-3)：1, 2, 5.5, 11 Mbps
- OFDM (4-11)：6, 9, 12, 18, 24, 36, 48, 54 Mbps
- HT20/HT40 × 800ns/400ns GI × MCS 0-7（行 12-17）
- HT20/HT40 × 800ns/400ns GI × MCS 0-23（3SS，行 18-34）
- VHT20/40/80/160 × 800ns/400ns GI × MCS 0-8/9（行 35-42）
- 最后 38 个条目为 HE/EHT 原始 MCS 索引占位

### 对外函数接口

| 函数 | 行号 | 功能简述 |
|---|---|---|
| `RtmpDrvMaxRateGet()` | 47 | 根据 MODE/BW/ShortGI/MCS/Antenna 计算最大速率（单位 bps） |
| `rtstrchr()` | 141 | 自定义字符串查找字符（类似 `strchr`） |
| `RtmpMeshDown()` | 151 | Mesh 关闭操作，当前为空实现（stub） |
| `RtmpOsNetPrivGet()` | 159 | 获取网络设备私有标志（`ETH_CONVERT_SUPPORT` 下） |
| `RtmpOsCmdDisplayLenCheck()` | 168 | 检查命令显示缓冲区是否足够 |
| `RtPrivIoctlSetVal()` | 178 | 返回 `RTPRIV_IOCTL_SET` 常量 |
| `MtRandom8()` | 183 | 8bit 伪随机数（LFSR 移位寄存器） |
| `MtRandom32()` | 209 | 32bit 随机数（调用 `os_random32()`） |
| `os_file_open()` | 216 | 封装打开文件，记录文件大小 |
| `os_file_close()` | 238 | 封装关闭文件，更新文件系统信息 |
| `os_file_seek()` | 251 | 封装文件定位 |
| `os_file_write()` | 258 | 封装文件写入 |
| `os_file_read()` | 266 | 封装文件读取 |
| `os_msec_delay()` | 275 | 毫秒级延时 |
| `os_usec_delay()` | 280 | 微秒级延时 |
| `os_kref_set()` | 287 | （非 Linux）设置引用计数值 |
| `os_kref_init()` | 294 | （非 Linux）初始化引用计数为 1 |
| `os_kref_get()` | 300 | （非 Linux）递增引用计数 |
| `os_kref_put()` | 311 | （非 Linux）递减引用计数，到 0 时调用 release |

### 速率计算逻辑（`RtmpDrvMaxRateGet`）

```
Input: MODE, ShortGI, BW, MCS, Antenna
1. 根据 MODE 计算 rate_index：
   - MODE_EHT (>= 6) → get_rate_eht()
   - MODE_HE (>= 5)  → get_rate_he()
   - MODE_VHT (>= 4) → 根据 BW 映射到 RalinkRate 表中 VHT 区域
   - MODE_HTMIX (2-3) → 映射到 HT 区域（MCS %= 8，rate_index += BW×24 + ShortGI×48）
   - MODE_OFDM (1) → getLegacyOFDMMCSIndex + 4
   - 其他 → 直接 MCS
2. Rate = RalinkRate[rate_index] × 500000
3. HT/VHT 段 × Antenna 天线数
4. HE 段 → 修正 GI 16μs(×967/1024) 或 32μs(×870/1024)
5. EHT 段 → 直接 get_rate_eht 返回 Mbps
```

### 宏依赖

- `DOT11_VHT_AC` — VHT 速率计算
- `DOT11_N_SUPPORT` — HT 速率计算
- `DOT11_HE_AX` — HE 速率计算（含 GI 修正）
- `DOT11_EHT_BE` — EHT 速率计算
- `ETH_CONVERT_SUPPORT` — `RtmpOsNetPrivGet`
- `LINUX` — `os_file_open` 中的文件大小获取

---

## 3. scan_util.c — 扫描触发工具

**文件**：`common/scan_util.c`，共 380 行。

**功能概述**：提供统一的高层扫描触发 API，供 STA 和 AP 模式调用。内部构造 `MLME_SCAN_REQ_STRUCT` 并委托给 `cntl_scan_request`。附带 20/40MHz 共存的事件触发表（`DOT11N_DRAFT3`）管理。

### 对外函数接口

| 函数 | 行号 | 功能简述 |
|---|---|---|
| `StaSiteSurvey()` | 29 | STA 模式站点扫描入口，检查是否已有扫描在执行 |
| `ApSiteSurvey()` | 78 | AP 模式站点扫描入口（无 `ChannelSel` 参数） |
| `ApSiteSurvey_by_wdev()` | 119 | AP 模式完整扫描入口，带 DFS 静默检查、WiFi Simple Config、信道占用仲裁、局部扫描判断 |
| `Channel2Index()` | 201 | 信道号 → 信道列表索引 |
| `ApSiteSurveyNew_by_wdev()` | 216 | AP 模式新扫描接口（`OFFCHANNEL_SCAN_FEATURE`），指定单信道 + 超时时间 |
| `TriEventInit()` | 275 | 初始化 20/40MHz 共存事件触发表 |
| `TriEventTableSetEntry()` | 286 | 向事件触发表添加条目：Event A = 传统 AP 存在，Event B = Intolerant40 |
| `build_trigger_event_table()` | 340 | 处理扫描到的 Beacon/ProbeResp，为受影响信道构建触发事件表 |

### 典型流程

**AP 扫描流程**（`ApSiteSurvey_by_wdev`）：
```
1. 检查 bIEEE80211H DFS CAC 静默状态 → 静默中则返回
2. 检查 scan_in_run_state → 扫描中则返回
3. TakeChannelOpCharge → 获取信道操作权
4. 判断是否部分扫描 → 按需初始化 BSS 表
5. 设置 bAutoChannelAtBootup
6. 填充 ScanReq.Ssid / ScanType / BssType
7. cntl_scan_request() → 下层扫描
```

**扫描中重复调用保护**：
- `fRTMP_ADAPTER_BSS_SCAN_IN_PROGRESS` 标志位检查
- `scan_in_run_state` 运行状态检查
- `TakeChannelOpCharge` 二次仲裁

### 宏依赖

- `CONFIG_STA_SUPPORT` — `StaSiteSurvey`
- `CONFIG_AP_SUPPORT` — `ApSiteSurvey_by_wdev`, `ApSiteSurveyNew_by_wdev`
- `OFFCHANNEL_SCAN_FEATURE` — 单信道快速扫描
- `SCAN_SUPPORT` — `scan_in_run_state` 检查
- `CON_WPS` / `WSC_STA_SUPPORT` — WPS 扫描类型变换
- `DOT11_N_SUPPORT` / `DOT11N_DRAFT3` — 20/40 共存触发事件表
- `CONFIG_MAP_SUPPORT` — MAP 控制器拓扑
- `APCLI_SUPPORT` — Event Table 条件

### 跨模块调用

| 调用目标 | 用途 |
|---|---|
| `cntl_scan_request()` | 核心扫描请求 |
| `TakeChannelOpCharge()` | 信道占用仲裁 |
| `ReleaseChannelOpChargeByBand()` | 释放信道占用 |
| `BssTableInit()` | 初始化 BSS 扫描结果表 |
| `get_scan_ctrl_by_wdev()` | 获取扫描控制块 |
| `get_scan_tab_by_wdev()` | 获取扫描结果表 |
| `ChannelInfoResetNew()` | 重置信道信息 |
| `HcGetBandByWdev()` | 获取 wdev 所属频段 |
| `hc_get_channel_ctrl()` | 获取信道控制块 |
| `HcIsRfSupport()` | RF 能力检查 |

---

## 4. wifi_sys_notify.c — 系统通知链

**文件**：`common/wifi_sys_notify.c`，共 118 行。

**功能概述**：实现一个简易的基于优先级的通知链（notify chain），与 Linux 内核的 `atomic_notifier_chain` / `raw_notifier_chain` 类似但更轻量。条目按优先级降序排列，支持注册、注销、通知遍历。

### 数据结构

```c
struct notify_entry {
    struct notify_entry *next;
    int priority;
    int (*notify_call)(struct notify_entry *n, int val, void *v);
};

struct notify_head {
    struct notify_entry *head;
    spinlock_t lock;
};
```

### 内部函数（static）

| 函数 | 行号 | 功能简述 |
|---|---|---|
| `raw_notify_chain_register()` | 26 | 按优先级插入链表（等优先级时新条目在旧之后） |
| `raw_notify_chain_unregister()` | 46 | 从链表中移除匹配条目 |
| `raw_notify_call_chain()` | 62 | 遍历链表调用通知回调，若返回 `NOTIFY_STAT_STOP` 则停止 |

### 对外函数接口

| 函数 | 行号 | 功能简述 |
|---|---|---|
| `mt_notify_chain_register()` | 85 | 加锁后注册通知条目 |
| `mt_notify_chain_unregister()` | 98 | 加锁后注销通知条目 |
| `mt_notify_call_chain()` | 111 | 调用通知链（不加锁，调用者保证同步） |

### 返回值说明

- `NOTIFY_STAT_DONE` — 正常处理完毕
- `NOTIFY_STAT_STOP` — 停止后续通知

### 使用场景推测

通知链约定 `nh->head` 为链表头指针，`mt_notify_call_chain` 外部不加锁，意味着调用者需在适当的上下文（如 RCU 或互斥锁保护）中使用。

---

## 5. rt_led.c — LED 控制

**文件**：`common/rt_led.c`，共 942 行。

**功能概述**：完整的无线 LED 控制框架，支持多芯片（MT7915/MT7990/MT7992/MT7993）、多频段（2G/5G/6G）的 LED 初始化、状态切换、信号强度指示、WPS 复杂时序指示。大条件宏 `#ifdef LED_CONTROL_SUPPORT` 包裹。

### 芯片级 LED 初始化表

每个芯片定义 `LED_INIT_TABLE` 数组，包含 GPIO 映射、频段关联、WPS 标识。

| 芯片 | 行号 | LED 数 | GPIO 引脚 |
|---|---|---|---|
| MT7990 | 31-36 | 3 (2G/5G/6G) | GPIO(20/21/22) |
| MT7992 | 39-44 | 2 (2G/5G) | GPIO(6/7) |
| MT7993 | 47-52 | 2 (2G/5G+6G) | GPIO(6/7) |

### LED 模式映射表 `LED_Array[16][16]`（行 56-73）

二维数组，行 = LED Mode（0~15），列 = Status，值为对应 LED 命令。有效行：
- 行 1（Mode 1）：tx_blinking / solid_on / solid_off / 170ms_blink / WPS 序列
- 行 10（Mode 10）：复杂 WPS 多步序列
- 行 14（Mode 14）：短时序
- 行 15（Mode 15）：其他组合

### 对外函数接口

| 函数 | 行号 | 功能简述 |
|---|---|---|
| `RTMPSetLEDStatus()` | 95 | 核心 LED 状态设置：根据 Status + BandIdx 解析 LinkStatus 并调用 Andes 增强 LED 操作 |
| `RTMPSetSignalLED()` | 430 | 设置信号强度 LED（RSSI 分段：≤-90~>-57 对应 0~31 级） |
| `LEDConnectionStart()` | 465 | （WPS STA）连接开始时 LED 指示 |
| `LEDConnectionCompletion()` | 491 | （WPS STA）连接完成时 LED 指示 |
| `rtmp_read_led_setting_from_eeprom()` | 518 | 从 EEPROM 读取 LED 配置（Mode/AG/ACT/Polarity） |
| `RTMPStartLEDMode()` | 535 | 启动 LED 模式（当前为空实现） |
| `RTMPInitLEDMode()` | 540 | LED 初始化：选择芯片对应 init_table，下发 AG/ACT/Polarity/Signal 配置，调用 GPIO 初始化函数 |
| `RTMPExitLEDMode()` | 643 | 退出 LED 模式：设置 RADIO_OFF |
| `wps_led_control()` | 661 | WPS LED 硬件控制（委托 chip_ops） |
| `RTMPSetLED()` | 671 | PCI/RBUS 接口的 LED 状态设置封装 |
| `rtmp_control_led_cmd()` | 686 | 完整的 LED 控制命令处理，含 WPS 时序定时的复杂逻辑 |
| `LEDControlTimer()` | 846 | LED 控制定时器回调：管理 WPS 多步时序（模式 16/17/18 和闪烁） |
| `LED_WLAN_2G_init()` | 904 | 2G LED GPIO 初始化 |
| `LED_WLAN_5G_init()` | 913 | 5G LED GPIO 初始化 |
| `LED_WLAN_6G_init()` | 922 | 6G LED GPIO 初始化 |
| `LED_WLAN_WPS_init()` | 931 | WPS LED GPIO 初始化（委托 chip_ops） |

### LED 状态枚举

| 状态常量 | 说明 |
|---|---|
| `LED_LINK_DOWN` | 链路断开 |
| `LED_LINK_UP` | 链路建立（自动识别 2G/5G/6G） |
| `LED_RADIO_ON` | 射频开启 |
| `LED_RADIO_OFF` | 射频关闭 |
| `LED_HALT` | 驱动停止（fallthrough 到 RADIO_OFF，强制 LedMode=0） |
| `LED_WPS` | WPS 激活 |
| `LED_ON_SITE_SURVEY` | 扫描中 |
| `LED_POWER_UP` | 上电 |
| `LED_WPS_IN_PROCESS` ~ `LED_WPS_MODE10_TURN_OFF` | WPS 各种状态 |

### 关键时序逻辑（`rtmp_control_led_cmd` + `LEDControlTimer`）

**WPS LED 模式 17**（LED_WPS_5S_ON_3S_OFF_THEN_BLINKING）：
```
LEDControlTimer START → 5s 后触发
  → ACTION_1: SOLID_OFF，再设 3s 定时器
  → ACTION_2: TX_BLINKING（成功态）
```

**WPS LED 闪烁控制**（500/1000/2000ms 周期）：
```
LEDControlTimer START → wps_led_control(REVERSE) → 再设定时器
→ 循环翻转 WPS_LED
```

### 宏依赖

- `LED_CONTROL_SUPPORT` — 文件大开关
- `MT7915` / `MT7990` / `MT7992` / `MT7993` — 芯片型号
- `WSC_INCLUDED` / `WSC_LED_SUPPORT` — WPS LED 扩展
- `WSC_STA_SUPPORT` — STA WPS LED 连接指示
- `CONFIG_ATE` — ATE 模式屏蔽
- `RTMP_MAC_PCI` — PCI 接口默认 LED 极性
- `CONFIG_CPE_SUPPORT` — CPE 模式 WPS LED 控制

---

## 6. rtmp_timer.c — 定时器任务框架

**文件**：`common/rtmp_timer.c`，共 397 行。

**功能概述**：定时器事件的任务队列处理框架。通过 `BUILD_TIMER_FUNCTION` 宏批量注册各模块超时处理函数，并在内核线程（`RTMP_TIMER_TASK_SUPPORT`）中统一分派。文件前 150 行为各模块的定时器函数注册，后 250 行为队列管理和线程逻辑。

### 注册的定时器函数（`BUILD_TIMER_FUNCTION`）

| 分组 | 定时器函数 | 所属模块 |
|---|---|---|
| 核心 | `MlmePeriodicExecTimer` | MLME 周期执行 |
| 核心 | `AsicRxAntEvalTimeout` | 接收天线评估超时 |
| PMF (802.11w) | `PMF_SAQueryTimeOut`, `PMF_SAQueryConfirmTimeOut` | SA Query 超时 |
| AP | `APDetectOverlappingExec` | 重叠 BSS 检测 |
| AP (11n D3) | `Bss2040CoexistTimeOut` | 20/40 共存超时 |
| AP | `CMTimerExec` | 信道管理 |
| AP | `APQuickResponeForRateUpExec` | AP 速率提升快速响应 |
| AP (IDS) | `RTMPIdsPeriodicExec` | 入侵检测 |
| AP (FT) | `FT_KDP_InfoBroadcast` | 快速 BSS 切换 KDP |
| AP | `CSAEventTimeout`, `PPCSAEventTimeout` | 信道切换通告 |
| AP (ZPL) | `CSALastBcnTxEventTimeout`, `ChnlSwitchStaNullAckWaitTimeout`, `ChnlSwitchStaNullDataTxTimeout` | 零丢包 CSA |
| STA | `StaQuickResponeForRateUpExec` | STA 速率提升 |
| STA | `WpaDisassocApAndBlockAssoc` | WPA 去关联 |
| WSC | `WscEAPOLTimeOutAction`, `Wsc2MinsTimeOutAction`, `WscUPnPMsgTimeOutAction`, `WscM2DTimeOutAction`, `WscPBCTimeOutAction`, `WscScanDoneCheckTimeOutAction`, `WscPINTimeOutAction`, `WscScanTimeOutAction`, `WscProfileRetryTimeout`, `WscLEDTimer`, `WscSkipTurnOffLEDTimer`, `WscUpdatePortCfgTimeout`, `WscSetupLockTimeout` | WPS 各阶段超时 |
| LED | `LEDControlTimer` | LED 控制（从 rt_led.c 注册） |
| 后台扫描 | `BackgroundScanTimeout`, `dedicated_rx_hist_scan_timeout`, `mainRadio_rx_hist_scan_timeout`, `dfs_zero_wait_ch_init_timeout` | 周期扫描/DFS |
| 自动信道 | `AutoChSelScanTimeout`, `AutoChSelRestoreTimeout` | ACS 超时 |
| 错误恢复 | `ser_l1_timeout` | SER L1 超时 |
| 信道切换监控 | `ch_switch_monitor_timeout` | 信道切换监控 |
| 信道操作 | `ChOpTimeout` | 信道操作超时 |
| HE (AX) | `trigger_timer_callback`, `notify_timer_callback` | HE 触发/通知 |
| CSI | `csi_report_timer_handle` | CSI 报告 |

### 队列管理函数（`RTMP_TIMER_TASK_SUPPORT`）

| 函数 | 行号 | 功能简述 |
|---|---|---|
| `RtmpTimerQHandle()` | 158 | 定时器队列主循环：等待 Task 唤醒，取出队列条目，执行回调，重复定时器重新注册 |
| `RtmpTimerQThread()` | 217 | 内核线程入口：调用 `RtmpOSTaskCustomize` 后进入 `RtmpTimerQHandle` |
| `RtmpTimerQInsert()` | 254 | 向队列插入一个定时器条目（从 freeList 获取节点），唤醒任务线程 |
| `RtmpTimerQRemove()` | 291 | 从队列移除匹配的定时器条目，归还到 freeList |
| `RtmpTimerQExit()` | 333 | 队列清理：释放所有条目和内存池 |
| `RtmpTimerQInit()` | 365 | 队列初始化：分配 `TIMER_QUEUE_SIZE_MAX` 个条目池，建立 freeList |

### 定时器工作流

```
RtmpTimerQInit() → 分配条目池
  ↓
RTMP_OS_Add_Timer() → RtmpTimerQInsert() → 唤醒 RTMP_TIMER_TASK 内核线程
  ↓
RtmpTimerQHandle() 循环：
  ├─ 取出 pQHead 条目
  ├─ 调用 pTimer->handle() 回调
  └─ 若 Repeat && State==FALSE → 重新添加定时器

RTMP_Cancel_Timer() → RtmpTimerQRemove()
```

### 关键细节

- **suspend 保护**：`if (!pAd->PM_FlgSuspend)` 挂起期间不执行回调
- **重复定时器**：回调执行后检查 `pTimer->Repeat`，若需要则重新 `RTMP_OS_Add_Timer`
- **线程终止**：`RtmpOSTaskWait` 返回 FALSE 或 `status != 0` 时置 `HALT_IN_PROGRESS` 退出

### 宏依赖

- `RTMP_TIMER_TASK_SUPPORT` — 任务队列方式处理定时器 vs 直接使用内核 timer_list
- `DOT11W_PMF_SUPPORT` / `CONFIG_AP_SUPPORT` / `CONFIG_STA_SUPPORT` / `WSC_INCLUDED` / `LED_CONTROL_SUPPORT` / `BACKGROUND_SCAN_SUPPORT` / `ERR_RECOVERY` / `DOT11_HE_AX` / `CFG_SUPPORT_CSI` 等 — 各组条件编译定时器注册

---

## 7. sniffer_prism.c — Prism/11n 嗅探封装

**文件**：`common/sniffer_prism.c`，共 251 行。

**功能概述**：在 monitor 模式下，将收到的无线帧封装为 Prism2 Header（AVS/linux-wlan-ng 格式）或增强型 11n `ETHEREAL_RADIO` 头部，注入到网络协议栈供 tcpdump/Wireshark 解析。

### 对外接口

此文件仅对外提供一个函数：

| 函数 | 行号 | 功能简述 |
|---|---|---|
| `send_prism_monitor_packets()` | 25 | 将 Rx 包重新封装后通过 `netif_rx` 送给协议栈 |

### 函数参数说明

| 参数 | 含义 |
|---|---|
| `pNetDev` | 目标网络设备 |
| `pRxPacket` | 原始接收包（NDIS 格式） |
| `fc_field` | 802.11 Frame Control 字段 |
| `pData` / `DataSize` | 帧数据指针和长度 |
| `L2PAD` | HW padding 标记 |
| `PHYMODE` / `BW` / `ShortGI` / `MCS` | 物理层参数 |
| `AMPDU` / `STBC` | A-MPDU/STBC 标志 |
| `RSSI1` / `MaxRssi` | 信号强度 |
| `BssMonitorFlag11n` | 11n 增强嗅探格式切换 |
| `Channel` / `CentralChannel` | 信道信息 |

### 封装逻辑

**Data 帧处理**：
```
1. DataSize 减去 802.11 头长
2. 判断 ToDs/FrDs → 含或不含 Addr4
3. 检查 QoS (SubType bit3) → +2 字节
4. 检查 Order 位 (HT-Control) → +4 字节
5. 复制 802.11 头到 temp_header
6. 跳过 HW padding（L2PAD 时 +2）
7. 调整 skb 长度（skb_trim/skb_put）
8. 将 802.11 头 push 回 skb
```

**Prism2 Header 封装**（`BssMonitorFlag11n == 0`）：
```
skb_push(sizeof(wlan_ng_prism2_header))
填充：msgcode, hosttime, mactime, channel, rssi, signal, noise
rate_index 转换 → ralinkrate[rate_index]
```

**11n 增强封装**（`BssMonitorFlag11n != 0`）：
```
skb_put(sizeof(ETHEREAL_RADIO))
填充：HT flags (3x3/GF/BW40/SGI/AMPDU/STBC)、signal_level、data_rate、channel
data_rate 按 MCS/BW/ShortGI 编码为 Wireshark 速率索引
```

### 速率索引计算

| 场景 | 公式 |
|---|---|
| MODE_HTMIX, MCS=32 | ShortGI ? 16 : 4 |
| MODE_HTMIX, MCS>15 | 16×4 + BW×16 + ShortGI×32 + MCS |
| MODE_HTMIX, MCS≤15 | 16 + BW×16 + ShortGI×32 + MCS |
| MODE_OFDM | MCS + 4 |
| 其他 | MCS |

### 宏依赖

- `NONE` — 文件外层 `#ifndef NONE`，实际只要不定义 NONE 就编译
- `MONITOR_FLAG_11N_SNIFFER_SUPPORT` — 启用 Wireshark 11n 扩展头部
- `DOT11_N_SUPPORT` — Prism Header 中的 HT 速率映射
- `CFG_BIG_ENDIAN` — 大端字节序转换

---

## 文件间交叉引用关系图

```
┌─────────────────────────────────────────────────────────┐
│                     scan_util.c                         │
│  StaSiteSurvey / ApSiteSurvey / ApSiteSurvey_by_wdev   │
│         │                                               │
│         ▼                                               │
│  cntl_scan_request (核心扫描引擎)                        │
└─────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────┐
│                    routing_tab.c                        │
│  RoutingTabMaintain (定时器回调)                        │
│         │                                               │
│         ├── entry_get() → PMAC_TABLE_ENTRY              │
│         ├── arp_create() → Linux 内核 ARP               │
│         └── qm_ops->schedule_tx_que() → TX 调度         │
└─────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────┐
│                   rtmp_timer.c                          │
│  RtmpTimerQHandle (定时器分派线程)                      │
│         │                                               │
│         ├── 注册 MlmePeriodicExecTimer                   │
│         ├── 注册 APDetectOverlappingExec                 │
│         ├── 注册 LEDControlTimer (来自 rt_led.c)         │
│         ├── 注册 ser_l1_timeout                          │
│         └── 注册 ... (所有 BUILD_TIMER_FUNCTION)         │
└─────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────┐
│                     rt_led.c                            │
│  RTMPInitLEDMode → AndesLedEnhanceOP → MCU 命令         │
│  rtmp_control_led_cmd → LEDControlTimer 联动             │
│  WPS LED 模式通过 LED_Array[][] + LEDControlTimer 实现   │
└─────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────┐
│                 wifi_sys_notify.c                       │
│  mt_notify_chain_register / call_chain                  │
│  供其他模块注册/触发事件通知                             │
└─────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────┐
│                   rt_os_util.c                          │
│  基础工具：速率计算 / 随机数 / 文件IO / 延时 / kref     │
│  被所有模块间接引用                                      │
└─────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────┐
│                sniffer_prism.c                          │
│  send_prism_monitor_packets → netif_rx                  │
│  仅 monitor 模式启用                                     │
└─────────────────────────────────────────────────────────┘
```

---

## 总体说明

这 7 个文件覆盖了 MediaTek mt_wifi 驱动的以下**杂项工具层**：

1. **数据面路由辅助**（routing_tab.c）：4-address 转发场景下的终端 MAC/IP 跟踪与保活
2. **OS 抽象层工具函数**（rt_os_util.c）：速率计算、随机数、文件 I/O、延时、引用计数
3. **扫描触发工具**（scan_util.c）：统一扫描入口，STA/AP 模式复用
4. **通知链机制**（wifi_sys_notify.c）：轻量级优先级通知链，用于模块间事件通信
5. **LED 指示框架**（rt_led.c）：多芯片、多频段、WPS、信号强度的完整 LED 驱动
6. **定时器任务框架**（rtmp_timer.c）：集中式定时器队列 + 内核线程分派
7. **嗅探封装**（sniffer_prism.c）：monitor 模式 Prism2/11n 头部注入

它们不直接实现无线协议核心（如 802.11 MAC/MLME），而是提供驱动中**各模块共同依赖的基础设施**——定时器调度、LED 状态机、速率映射、扫描触发、嗅探注入、路由表维护和通知机制。
