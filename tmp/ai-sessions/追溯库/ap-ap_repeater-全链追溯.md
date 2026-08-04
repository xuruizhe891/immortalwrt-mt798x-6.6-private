# 全链追溯报告：`ap_repeater.c` (1517行)

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_repeater.c`
**SDK**: MediaTek mt_wifi7 (MT798x)
**编译守卫**: `#ifdef MAC_REPEATER_SUPPORT` (整文件)

---

## 一、文件结构 (逐段 100/300 行报告)

```
| 行号范围  | 函数/段                | 角色                                     |
|-----------|------------------------|------------------------------------------|
| 1–28      | License + 头文件       | MediaTek 闭源许可；include: rt_config.h, hdev/hdev_basic.h, hdev/hdev.h |
| 29        | `#ifdef MAC_REPEATER_SUPPORT` | 整文件编译守卫                         |
| 30–44     | 全局数据               | VENDOR_DEFINED_OUI_ADDR 表 (3个OUI)，rept_vendor_def_oui_table_size |
| 45–142    | `Show_ReptTable_Proc`  | IOCTL: 打印 Repeater Client Pool 表格，含 MAR0/MAR1 硬件寄存器读 |
| 143–144   | IOCTL 结束注释         |                                                  |
| 146–169   | `ApCliAuthTimeoutExt`  | 认证超时 timer callback → MlmeEnqueueWithWdev(AUTH_FSM) |
| 170–204   | `ApCliAssocTimeoutExt` | 关联超时 timer callback → MlmeEnqueueWithWdev(ASSOC_FSM) |
| 206–222   | `ReptCompleteInit` / `ReptLinkDownComplete` / `ReptWaitLinkDown` | Completion 初始化/通知/等待 |
| 226–263   | `CliLinkMapInit`       | 初始化 MBSS→apcli 链路映射，考虑 dbdc_mode 分 2G/5G |
| 265–276   | `repeater_unbind_rp_wdev` | 遍历 pool 解绑 wdev                          |
| 278–355   | `RepeaterCtrlInit`     | 分配 pRepeaterCliPool + pRepeaterCliMapPool 内存，初始化所有 entry，设 bMACRepeaterEn=TRUE |
| 357–382   | `RepeaterCliReset`     | Reset: 清 enable/ReptControl/hash              |
| 385–431   | `RepeaterCtrlExit`     | Disconnect → 等待释放 → 释放内存，设 bMACRepeaterEn=FALSE |
| 433–494   | `RTMPLookupRepeaterCliEntry` | 根据真实 MAC / 当前 MAC 查哈希表 (支持 pAd / REPEATER_ADAPTER_DATA_TABLE) |
| 496–516   | `RTMPQueryLookupRepeaterCliEntryMT` | 封装 RTMPLookupRepeaterCliEntry，只判断是否存在 |
| 518–539   | `lookup_rept_entry`    | 先查 Current MAC，再查 Original MAC             |
| 541–566   | `ReptGetMuarIdxByCliIdx` | 通过 OcGetRepeaterEntry 获取 OMAC idx → 计算 MUAR idx |
| 568–692   | `ReptTxPktCheckHandler` | **核心数据路径**: 从 TX 包 SA 查询 rept entry，若不存在则创建 (WSC/VLAN 条件分支) |
| 695–737   | `RepeaterSyncWdevWithMainSta` | 同步 rept_wdev ← main_wdev: ops/SecConfig/bssid/PhyMode/rate/vlan 等 |
| 739–776   | `RepeaterInitWdev`     | wdev_init → SyncWdevWithMainSta → fsm_init → HcAddRepeaterEntry → HcGetRepeaterOmac |
| 778–825   | `RTMPLookupRepeaterCliEntry_NoLock` | 不加锁版 lookup                                   |
| 826–904   | `RepeaterAssignMacAddress` | MAC 地址分配: VENDOR_DEFINED / CASUALLY_DEFINE 模式，含 OUI 表匹配与碰撞检测 |
| 907–983   | `RTMPRepeaterReconnectionCheck` | **APCLI_AUTO_CONNECT_SUPPORT**: 定时扫描重连检查 |
| 985–1008  | `RTMPRepeaterVaildMacEntry` | 验证 MAC 是否可加入 repeater (容量/多播/广播/黑名单) |
| 1010–1030 | `RepeaterInvaildMacLookup` | 从 IgnoreAsRepeaterHash 查找黑名单 MAC           |
| 1032–1088 | `InsertIgnoreAsRepeaterEntryTable` | 插入黑名单 entry (线性表+哈希)                 |
| 1090–1135 | `RepeaterRemoveIngoreEntry` | 移除黑名单 entry                                |
| 1137–1247 | `RepeaterLinkMonitor`   | 周期性链路监控: SAE/OWE PMK 缓存处理、超时断连/删除入口 |
| 1249–1331 | `Show_Repeater_Cli_Proc` | IOCTL: 打印已连接 repeater 客户端状态表 (RSSI/MCS/BW/速率) |
| 1333–1348 | `UpdateMbssCliLinkMap`  | 更新单条 MBSS→cli 链路映射                       |
| 1350–1365 | `RepeaterDisconnectRootAP` | 回调 cntl_disconnect_request 断开根 AP          |
| 1367–1395 | `repeater_disconnect_by_band` | 按 band 遍历断开 repeater entry              |
| 1398–1481 | `MtRepeaterGetTxRxInfo` | **REPEATER_TX_RX_STATISTIC**: 统计 TX/RX 字节/包/丢包 (含 FW offload TX 统计) |
| 1483–1491 | `repeater_enable_by_any_band` / `repeater_get_enable` | 简单 getter |
| 1493–1514 | `repeater_get_apcli_ifdev` | 通过 MAC_TABLE_ENTRY 查找对应的 apcli net_device |
| 1516      | `#endif /* MAC_REPEATER_SUPPORT */` | 编译守卫结束                                |
```

---

## 二、条件编译分支全扫描

| #ifdef 符号              | 行号         | 影响范围                                                         |
|-------------------------|--------------|------------------------------------------------------------------|
| `MAC_REPEATER_SUPPORT`  | 29–1516      | **整个文件**                                                     |
| `WSC_AP_SUPPORT`        | 582–586, 643–660, 669–686 | `ReptTxPktCheckHandler` 中 WPS 触发时阻止 entry 创建        |
| `VLAN_SUPPORT`          | 592–595      | `ReptTxPktCheckHandler` 中 VLAN 标记包取 ETH_TYPE_VLAN 之后 2 字节 |
| `APCLI_AUTO_CONNECT_SUPPORT` | 910–982 | `RTMPRepeaterReconnectionCheck` 整个函数块 |
| `DOT11_SAE_SUPPORT`     | 1145–1156, 1168–1171, 1183–1227 | `RepeaterLinkMonitor` 中 SAE/OWE PMK 缓存处理 |
| `CONFIG_OWE_SUPPORT`    | 1145–1156, 1168–1171, 1183–1227 | 同上（与 SAE 共用） |
| `DOT11_N_SUPPORT`       | 1267–1272, 1296–1299 | `Show_Repeater_Cli_Proc` 中 HT MIMOPS/模式显示 |
| `REPEATER_TX_RX_STATISTIC` | 1398–1481 | `MtRepeaterGetTxRxInfo` 整个函数块 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | 1405–1449 | `MtRepeaterGetTxRxInfo` 中 FW offload TX 统计 |

---

## 三、调用链追踪 → 有源码

### 3.1 本文件定义函数 (开源侧)

```
ap_repeater.c 内定义的函数:
├── Show_ReptTable_Proc()
├── ApCliAuthTimeoutExt()
├── ApCliAssocTimeoutExt()
├── ReptCompleteInit()
├── ReptLinkDownComplete()
├── ReptWaitLinkDown()
├── CliLinkMapInit()
├── repeater_unbind_rp_wdev()
├── RepeaterCtrlInit()
├── RepeaterCliReset()
├── RepeaterCtrlExit()
├── RTMPLookupRepeaterCliEntry()
├── RTMPQueryLookupRepeaterCliEntryMT()
├── lookup_rept_entry()
├── ReptGetMuarIdxByCliIdx()
├── ReptTxPktCheckHandler()
├── RepeaterSyncWdevWithMainSta()
├── RepeaterInitWdev()
├── RTMPLookupRepeaterCliEntry_NoLock()
├── RepeaterAssignMacAddress()
├── RTMPRepeaterReconnectionCheck()
├── RTMPRepeaterVaildMacEntry()
├── RepeaterInvaildMacLookup()
├── InsertIgnoreAsRepeaterEntryTable()
├── RepeaterRemoveIngoreEntry()
├── RepeaterLinkMonitor()
├── Show_Repeater_Cli_Proc()
├── UpdateMbssCliLinkMap()
├── RepeaterDisconnectRootAP()
├── repeater_disconnect_by_band()
├── MtRepeaterGetTxRxInfo()          [ifdef REPEATER_TX_RX_STATISTIC]
├── repeater_enable_by_any_band()
├── repeater_get_enable()
└── repeater_get_apcli_ifdev()
```

### 3.2 开源侧内部引用函数 (同 C 代码目录)

| 被调用函数                          | 调用点                     | 定义文件                        |
|------------------------------------|----------------------------|----------------------------------|
| `wdev_init()`                      | RepeaterInitWdev:749       | `common/wdev.c`                  |
| `wdev_init_for_bound_wdev()`       | RepeaterInitWdev:760       | `common/wdev.c`                  |
| `wdev_deinit()`                    | repeater_unbind_rp_wdev:274| `common/wdev.c`                  |
| `wdev_fsm_init()`                  | RepeaterInitWdev:768       | `common/wdev.c`                  |
| `MlmeEnqueueWithWdev()`            | ApCliAuthTimeoutExt:164, ApCliAssocTimeoutExt:198 | `common/mlme.c` |
| `RTMP_MLME_HANDLER()`              | ApCliAuthTimeoutExt:165, ApCliAssocTimeoutExt:199 | 宏 → `common/mlme.c` |
| `MacTableLookup()`                 | ReptTxPktCheckHandler:619  | `common/mgmt/mgmt_entrytb.c`     |
| `tr_entry_get()`                   | ReptTxPktCheckHandler:615,628, RepeaterLinkMonitor:1159 | `common/security/cmm_sec.c` |
| `cntl_disconnect_request()`        | RepeaterDisconnectRootAP:1359| `common/fsm/sta_mgmt_cntl.c`     |
| `getRate()`                        | Show_Repeater_Cli_Proc:1285| `common/cmm_info.c`              |
| `entry_get()`                      | Show_Repeater_Cli_Proc:1279, MtRepeaterGetTxRxInfo:1424,1462 | `common/mgmt/mgmt_entrytb.c` |
| `get_scan_ctrl_by_wdev()`          | RTMPRepeaterReconnectionCheck:927 | `common/scan.c` |
| `scan_in_run_state()`              | RTMPRepeaterReconnectionCheck:938,944 | `common/scan.c` |
| `ApSiteSurvey_by_wdev()`           | RTMPRepeaterReconnectionCheck:977 | `common/scan.c` |
| `GetAssociatedAPByWdev()`          | RTMPRepeaterReconnectionCheck:954,967 | `sta/sta_data.c` |
| `get_phymode_str()`                | Show_Repeater_Cli_Proc:1309| `common/scan.c`                  |
| `get_bw_str()`                     | Show_Repeater_Cli_Proc:1311| `common/scan.c`                  |
| `sta_search_pmkid_cache()`         | RepeaterLinkMonitor:1209   | `common/security/cmm_sec.c`      |
| `sta_delete_pmkid_cache()`         | RepeaterLinkMonitor:1222   | `common/security/cmm_sec.c`      |
| `GetStaCfgByWdev()`                | MtRepeaterGetTxRxInfo:1436 | `sta/sta_cfg.c`                  |
| `wlan_operate_get_addht()`         | Show_Repeater_Cli_Proc:1260| `common/cmm_cfg.c`               |
| `sae_get_pmk_cache()`              | RepeaterLinkMonitor:1205   | 闭源预编译                        |
| `search_sae_instance()`            | RepeaterLinkMonitor:1214   | 闭源预编译                        |
| `delete_sae_instance()`            | RepeaterLinkMonitor:1219   | 闭源预编译                        |
| `MtCmdGetTxStatistic()`            | MtRepeaterGetTxRxInfo:1442 | `chip/mcu/mt_cmd.c`              |

### 3.3 外部开源接口 (hw_ctrl/ 目录)

| 函数/宏                            | 定义位置                     |
|------------------------------------|------------------------------|
| `hc_get_chip_cap()`                | `hw_ctrl/hdev_ctrl.c`        |
| `HcGetBandByWdev()`                | `hw_ctrl/hdev_ctrl.c`        |
| `hc_get_hw_band_idx()`             | `include/hdev_ctrl.h` 宏     |
| `GET_MAX_REPEATER_ENTRY_NUM()`     | `include/ap/ap_repeater.h` 宏|
| `GET_PER_BAND_MAX_REPEATER_ENTRY_NUM()` | 同上                     |

### 3.4 有源码函数 ([警告] 无源代码定义，仅使用)

这些函数/宏**在当前仓库无 `.c` 或 `.h` 定义**，来自 MediaTek SDK 预编译 HAL (hw_ctrl 层或 chip 层 prebuilt object)：

| 函数/宏                            | 调用位置                     | 疑似所属层          |
|------------------------------------|------------------------------|---------------------|
| `HcAddRepeaterEntry()`             | RepeaterInitWdev:772         | hw_ctrl / chip HAL  |
| `HcGetRepeaterOmac()`              | RepeaterInitWdev:773         | hw_ctrl / chip HAL  |
| `OcGetRepeaterEntry()`             | ReptGetMuarIdxByCliIdx:557   | chip 层 (OC = Object Cache) |
| `HW_ADD_REPT_ENTRY()`              | ReptTxPktCheckHandler:647,673| chip HW 接口宏      |
| `HW_REMOVE_REPT_ENTRY()`           | RepeaterLinkMonitor:1178,1241| chip HW 接口宏      |
| `sae_get_pmk_cache()`              | RepeaterLinkMonitor:1205     | chip/sae 预编译     |
| `search_sae_instance()`            | RepeaterLinkMonitor:1214     | chip/sae 预编译     |
| `delete_sae_instance()`            | RepeaterLinkMonitor:1219     | chip/sae 预编译     |

**确认方式**: `Grep` 搜索全部 `.h` + `.c`，上述符号只在 `ap_repeater.c` 和 `sta_mgmt_cntl.c` 中**被调用**，没有任何 `.h` 文件声明或 `.c` 文件定义。它们是链接阶段从预编译 `.o` 或归档 `.a` 中解析的。

### 3.5 硬件寄存器直接访问 (有源码)

| 寄存器操作                          | 行号 | 封装宏               | 实现层          |
|-------------------------------------|------|-----------------------|-----------------|
| `HW_IO_READ32(hdev_ctrl, RMAC_MAR1, ...)` | 104,108,125,129 | `include/mt_io.h:74` | `hif/mt_io.c` (开源) |
| `HW_IO_WRITE32(...)`                | 100,121 | `include/mt_io.h:75` | 同上             |

`RMAC_MAR0` / `RMAC_MAR1` 寄存器定义在闭源 chip 层头文件（可能来自预编译）。

---

## 四、有源码汇总表

| 层级            | 接口/符号                              | 数量 | 穿透方式                          |
|----------------|----------------------------------------|------|-----------------------------------|
| **HAL 函数**   | `HcAddRepeaterEntry`, `HcGetRepeaterOmac` | 2 | 链接预编译 object                  |
| **Chip 函数**  | `OcGetRepeaterEntry`                   | 1    | 链接预编译 object                  |
| **HW 宏**      | `HW_ADD_REPT_ENTRY`, `HW_REMOVE_REPT_ENTRY` | 2 | 宏 → 闭源 HAL 头 / 预编译          |
| **SAE 函数**   | `sae_get_pmk_cache`, `search_sae_instance`, `delete_sae_instance` | 3 | 链接预编译 object (chip/sae 层)     |
| **寄存器定义** | `RMAC_MAR0`, `RMAC_MAR1`, `RMAC_MAR1_STRUC` 等 | ≥3 | 预编译头/object                    |
| **硬件访问**   | `hw_io_read32`, `hw_io_write32`        | 2    | 开源 (`hif/mt_io.c`) [正确]            |

**有源码接口总计**: **≥8 个函数/宏**跨过开源 → 有源码。

---

## 五、调用链图 (简化)

```
IOCTL (iwpriv)
  └─ Show_ReptTable_Proc ──┬── hc_get_chip_cap [开源 hw_ctrl]
                           └── HW_IO_READ32(RMAC_MAR0/1) ── hw_io_read32 [开源 hif/mt_io.c]

Timer Callbacks
  ├─ ApCliAuthTimeoutExt  ── MlmeEnqueueWithWdev(AUTH_FSM) [开源 mlme.c]
  └─ ApCliAssocTimeoutExt ── MlmeEnqueueWithWdev(ASSOC_FSM) [开源 mlme.c]

初始化/退出
  RepeaterCtrlInit ── hc_get_chip_cap, os_alloc_mem/os_zero_mem
  RepeaterCtrlExit ── repeater_disconnect_by_band → RepeaterDisconnectRootAP
     └─ cntl_disconnect_request [开源 sta_mgmt_cntl.c]

数据路径 TX
  ReptTxPktCheckHandler ─┬── RTMPLookupRepeaterCliEntry (开源)
                         ├── tr_entry_get [开源]
                         ├── MacTableLookup [开源]
                         └── HW_ADD_REPT_ENTRY [警告] [有源码]

wdev 绑定
  RepeaterInitWdev ─┬── wdev_init [开源 wdev.c]
                    ├── RepeaterSyncWdevWithMainSta (开源)
                    ├── HcAddRepeaterEntry [警告] [有源码]
                    └── HcGetRepeaterOmac [警告] [有源码]

链路监控
  RepeaterLinkMonitor ─┬── tr_entry_get [开源]
                       ├── sae_get_pmk_cache [警告] [有源码]
                       ├── sta_search_pmkid_cache [开源]
                       ├── sta_delete_pmkid_cache [开源]
                       └── HW_REMOVE_REPT_ENTRY [警告] [有源码]

统计
  MtRepeaterGetTxRxInfo ─┬── entry_get [开源]
                         ├── MtCmdGetTxStatistic [开源 chip/mcu/mt_cmd.c]
                         └── [RACTRL_FW_OFFLOAD] ── FW 命令 (闭源 FW)
```

---

## 六、有源码穿透统计

| 调用路径                        | 穿透点                      | 闭源位置        |
|--------------------------------|-----------------------------|-----------------|
| Init → wdev → OMAC 分配        | `HcAddRepeaterEntry`        | hw_ctrl HAL     |
| Init → wdev → OMAC idx         | `HcGetRepeaterOmac`         | hw_ctrl HAL     |
| MUAR idx 查询                  | `OcGetRepeaterEntry`        | chip OC 层      |
| TX 包 → HW entry 创建          | `HW_ADD_REPT_ENTRY`         | chip HW 宏      |
| 链路监控 → HW entry 删除       | `HW_REMOVE_REPT_ENTRY`      | chip HW 宏      |
| SAE/OWE PMK 缓存查询           | `sae_get_pmk_cache`         | chip/sae        |
| SAE instance 查询/删除         | `search_sae_instance` / `delete_sae_instance` | chip/sae |

**总计: 8 个有源码接口穿透点**, 分布在:
- **HAL (hw_ctrl)**: 2
- **Chip (OC)**: 1
- **Chip HW 宏**: 2
- **Chip SAE**: 3

---

## 七、架构层级关系

```
┌──────────────────────────────────────────────────────────────┐
│                    ap_repeater.c (开源)                       │
│  IOCTL / Timer / Init / DataPath / Monitor / Stat            │
└────────┬─────────────┬─────────────────┬─────────────────────┘
         │             │                 │
         ▼             ▼                 ▼
┌─────────────────┐ ┌───────────┐ ┌──────────────────────────┐
│  common/*.c      │ │ hw_ctrl/  │ │  Chip Prebuilt (有源码)    │
│  wdev.c           │ │ hdev_ctrl │ │  HcAddRepeaterEntry     │
│  mlme.c           │ │ .c        │ │  HcGetRepeaterOmac      │
│  mgmt_entrytb.c   │ │ (开源)    │ │  OcGetRepeaterEntry     │
│  sta_mgmt_cntl.c  │ │ hc_get_   │ │  HW_ADD/REMOVE_REPT_    │
│  scan.c            │ │ chip_cap │ │  ENTRY                  │
│  .................. │ │ HcGetBand │ │  sae_get_pmk_cache     │
└─────────────────┘ │ ByWdev    │ │  search/delete_sae_      │
                    └───────────┘ │  instance                │
                                  └──────────────────────────┘
                                            │
                                            ▼
                                  ┌──────────────────┐
                                  │  HW Reg / FW     │
                                  │  (完全有源码)       │
                                  └──────────────────┘
```

---

**追溯方法**: 逐行 Read (每 100 行一次 + 每 300 行中断报告)，Grep 全库搜索每个外部符号的声明与定义位置，确认开源/有源码。条件编译分支逐一列明。
**生成时间**: 2026-07-11
