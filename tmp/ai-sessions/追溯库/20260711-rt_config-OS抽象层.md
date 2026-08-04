# rt_config.h 的 OS 抽象层分析

> 分析时间：2026-07-11
> 分析对象：`package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rt_config.h`
> 总行数：460 行

---

## 一、rt_config.h 是什么

这是 mt_wifi 驱动的**总入口头文件**（central header file）。文件注释写明其职责：

> Central header file to maintain all include files for all NDIS miniport driver routines.

所有 `.c` 文件都由此文件开始 include。它本身不做任何类型定义，只负责**聚合所有子模块头文件**，是整个驱动的头文件路由枢纽。

---

## 二、rt_config.h include 的头文件清单

### 2.1 无条件 include（始终加载）

| # | 头文件 | 模块 |
|---|---|---|
| 1 | `rtmp_comm.h` | 通用定义（BOOL/BIT/endian/IOCTL） |
| 2 | `rtmp_def.h` | 核心数据结构定义 |
| 3 | `rtmp_chip.h` | 芯片相关定义 |
| 4 | `rtmp_timer.h` | 定时器抽象 |
| 5 | `wlan_tr.h` | 无线收发（TR）模块 |
| 6 | `mlme.h` | MLME 协议栈 |
| 7 | `txs.h` | TX status 处理 |
| 8 | `fp_qm.h` | 帧处理 + 队列管理 |
| 9 | `qm.h` | 队列管理 |
| 10 | `peak_adjust.h` | 峰值调整 |
| 11 | `rtmp.h` | RTMP 核心 |
| 12 | `mt_profile.h` | MediaTek 配置 profile |
| 13 | `security/sec.h` | 安全模块 |
| 14 | `chlist.h` | 信道列表 |
| 15 | `spectrum.h` | 频谱管理 |
| 16 | `rt_os_util.h` | **OS 工具层** |
| 17 | `red/red.h` | RED（随机早期检测） |
| 18 | `physical_device_thread.h` | 物理设备线程 |
| 19 | `physical_device_workq.h` | 物理设备工作队列 |
| 20 | `physical_device_api.h` | 物理设备 API |
| 21 | `mgmt/mgmt_entrytb.h` | 管理帧 Entry 表 |
| 22 | `eeprom.h` | EEPROM 读写 |
| 23 | `rt_os_net.h` | **OS 网络层** |
| 24 | `tx_power.h` | 发射功率 |
| 25 | `txpwr/txpwr.h` | 功率控制 |
| 26 | `phystate/phystate.h` | 物理层状态 |
| 27 | `eht.h` | WiFi 7 (EHT) 协议 |
| 28 | `dot11_phy_api.h` | 802.11 PHY API |
| 29 | `tm.h` | 测试模式 |
| 30 | `hw_ctrl.h` | 硬件控制 |
| 31 | `hdev_ctrl.h` | 硬件设备控制 |
| 32 | `protocol/protection.h` | 协议保护机制 |
| 33 | `bcn.h` | Beacon 管理 |
| 34 | `config_export.h` | 配置导出 |
| 35 | `mgmt/be_export.h` | BE 导出 |
| 36 | `cmm_rvr_dbg.h` | 调试模块 |
| 37 | `fsm/fsm_sync.h` | FSM 同步 |
| 38 | `fsm/fsm_cntl.h` | FSM 控制 |
| 39 | `fsm/fsm_auth.h` | FSM 认证 |
| 40 | `fsm/fsm_assoc.h` | FSM 关联 |
| 41 | `multi_hif.h` | 多 HIF 接口 |
| 42 | `misc_app.h` | 杂项应用接口 |
| 43 | `log_time.h` | 时间日志 |
| 44 | `capi.h` | CAPI 接口 |
| 45 | `bss_mngr.h` | BSS 管理器 |
| 46 | `ser_mngr.h` | SER 管理器 |
| 47 | `mld_link_mgr.h` | MLD 链路管理器 |
| 48 | `t2lm/t2lm.h` | T2LM 模块 |
| 49 | `sniffer/sniffer.h` | 嗅探器 |
| 50 | `ap_ch_prio.h` | AP 信道优先级 |

### 2.2 条件编译 include（按功能开关）

| 条件宏 | 头文件 |
|---|---|
| `CONFIG_AP_SUPPORT` | `ap.h`, `ap_autoChSel.h`, `ap_ids.h`, `ap_cfg.h` |
| `CONFIG_AP_SUPPORT && BAND_STEERING` | `band_steering/band_steering_def.h` |
| `BAND_STEERING` | `band_steering/band_steering.h` |
| `CCN67_BS_SUPPORT` | `band_steering/ccn67_bs_def.h`, `band_steering/ccn67_bs.h` |
| `CONFIG_AP_SUPPORT` | `ap_vow.h` |
| `WAPP_SUPPORT` | `wapp/wapp_cmm_type.h`, `wapp/wapp.h` |
| `VERIFICATION_MODE` | `verification/veri_ctl.h` |
| `MT_MAC && CUT_THROUGH` | `token.h` |
| `DOT11V_MBSSID_SUPPORT` | `mbss_11v/mbss_11v.h` |
| `CONFIG_WIFI_SYSDVT` | `../dvt/include/sdo_admctrl_dvt.h` |
| `RTMP_PCI_SUPPORT \|\| RTMP_USB_SUPPORT` | `mcu/mcu.h` |
| `RTMP_EFUSE_SUPPORT` | `efuse.h` |
| `UAPSD_SUPPORT` | `uapsd.h` |
| `CONFIG_AP_SUPPORT && MBSS_SUPPORT` | `ap_mbss.h` |
| `CONFIG_AP_SUPPORT && WDS_SUPPORT` | `ap_wds.h` |
| `CONFIG_AP_SUPPORT && APCLI_SUPPORT` | `ap_apcli.h`, `sta.h` |
| `CONFIG_AP_SUPPORT && CLIENT_WDS` | `client_wds.h` |
| `CONFIG_AP_SUPPORT && ROUTING_TAB_SUPPORT` | `routing_tab.h` |
| `CONFIG_AP_SUPPORT && A4_CONN` | `a4_conn.h` |
| `CONFIG_AP_SUPPORT && MWDS` | `mwds.h` |
| `CONFIG_AP_SUPPORT && WH_EVENT_NOTIFIER` | `event_notifier.h` |
| `MAT_SUPPORT` | `mat.h` |
| `CONFIG_STA_SUPPORT` | `sta.h`, `sta_cfg.h` |
| `IGMP_SNOOP_SUPPORT` | `igmp/igmp_snoop.h` |
| `CONFIG_MAP_SUPPORT` | `map.h` |
| `CONFIG_ATE` | `ate_agent.h`, `ate.h`, `mt_testmode.h`, `testmode_common.h`, `<linux/utsname.h>`, `agent.h` |
| `WCX_SUPPORT` | `<mach/mt_boot.h>` |
| `CONFIG_AP_SUPPORT && APCLI_SUPPORT && MAC_REPEATER_SUPPORT` | `ap_repeater.h` |
| `DOT11K_RRM_SUPPORT` | `rrm.h`（两次） |
| `MBO_SUPPORT` | `mbo.h` |
| `OCE_SUPPORT` | `oce.h` |
| `WSC_INCLUDED` | `security/crypt_biginteger.h`, `security/crypt_dh.h`, `wps/wsc_tlv.h` |
| `DOT11R_FT_SUPPORT` | `ft/ft.h` |
| `DOT11W_PMF_SUPPORT` | `security/pmf.h` |
| `FTM_SUPPORT` | `ftm/ftm.h`, `ftm/loc.h` |
| `DOT11_N_SUPPORT` | `ht.h` |
| `DOT11_VHT_AC` | `vht.h` |
| `DOT11_HE_AX` | `he.h`, `bss_color.h` |
| `LINUX && WORKQUEUE_BH` | `<linux/workqueue.h>` |
| `MT_MAC && CFG_SUPPORT_MU_MIMO && CONFIG_AP_SUPPORT` | `ap_mumimo.h` |
| `MT_MAC && CFG_SUPPORT_FALCON_MURU && CONFIG_AP_SUPPORT` | `ap_muru.h` |
| `MT_MAC && CFG_SUPPORT_FALCON_TXCMD_DBG` | `he_cfg.h` |
| `TXBF_SUPPORT` | `bf.h` |
| `MT_MAC && TXBF_SUPPORT` | `feature/txbf/mt_txbf.h` |
| `INTERNAL_CAPTURE_SUPPORT \|\| WIFI_SPECTRUM_SUPPORT \|\| PHY_ICS_SUPPORT` | `icap.h` |
| `MT_MAC` | `mt_io.h`, `tmr.h` |
| `LINUX && RT_CFG80211_SUPPORT` | `cfg80211/cfg80211extr.h`, `cfg80211/cfg80211_cmm.h`, `cfg80211/cfg80211.h`, `cfg80211/cfg80211_vndr.h` |
| `CONFIG_DOT11U_INTERWORKING` | `dot11u_interworking.h`, `gas.h` |
| `CONFIG_DOT11V_WNM \|\| CONFIG_PROXY_ARP` | `wnm.h` |
| `CONFIG_HOTSPOT \|\| CONFIG_PROXY_ARP` | `hotspot.h` |
| `LINUX && CONFIG_TRACE_SUPPORT` | `os/trace.h` |
| `SINGLE_SKU_V2` | `hw_ctrl/phy/txpwr/single_sku.h` |
| `BACKGROUND_SCAN_SUPPORT` | `bgnd_scan.h` |
| `SMART_CARRIER_SENSE_SUPPORT` | `scs.h` |
| `REDUCE_TCP_ACK_SUPPORT` | `cmm_tcprack.h` |
| `RLM_CAL_CACHE_SUPPORT \|\| PRE_CAL_TRX_SET2_SUPPORT` | `phy/rlm_cal_cache.h` |
| `DABS_QOS` | `dabs_qos.h` |
| `RANDOM_PKT_GEN` | `mac_mt/dmac/dma_sch.h` |
| `CFG_SUPPORT_FALCON_SR && CONFIG_AP_SUPPORT` | `sr_cmd.h` |
| `CFG_SUPPORT_FALCON_PP && CONFIG_AP_SUPPORT` | `pp_cmd.h` |
| `WIFI_DIAG` | `os/diag.h` |
| `WIFI_MODULE_DVT` | `mdvt.h` |
| `CONFIG_6G_SUPPORT && CONFIG_6G_AFC_SUPPORT` | `afc.h` |
| `QOS_R1` | `qos.h` |
| `CFG_SUPPORT_CSI` | `<net/netlink.h>`, `<net/genetlink.h>`, `<linux/netlink.h>`, `<linux/socket.h>` |
| `PRE_CFG_SUPPORT` | `pre_cfg.h` |
| `LINUX`（结尾 fallthrough 宏） | `__attribute__((fallthrough))` / `do {} while (0)` |

---

## 三、OS 抽象层的架构

整个驱动使用**三层 OS 抽象**：

```
rt_config.h
  └── rtmp_comm.h
        ├── rtmp_type.h       ← 基础类型（UINT8, UINT32, BOOLEAN...）
        └── rtmp_os.h         ← OS 抽象总入口
              ├── os/rt_linux.h     ← Linux backend 具体类型映射
              │     └── os/rt_linux_cmm.h  ← Linux 通用宏封装
              └── os/rt_none.h      ← NONE backend（无 OS 环境，用于裸机测试）
              │     └── os/none_cmm.h      ← NONE 通用宏封装
              └── os/rt_drv.h       ← DRV backend（虚拟 OS 抽象层）
```

- **rtmp_type.h** — 基础 C 类型别名（`UINT32`、`INT`、`BOOLEAN`等），与 OS 无关
- **rtmp_os.h** — OS 抽象总入口，按 `LINUX`/`NONE` 条件选择后端
- **os/rt_linux.h** — Linux 内核原生类型映射（主力）
- **os/rt_none.h** — NONE OS 类型映射（用于模拟器/单元测试）
- **os/rt_drv.h** — 驱动层独立 OS 抽象（轻量虚拟化）
- **os/rt_linux_cmm.h** — Linux 通用宏封装层，对上提供统一接口

两层 `_cmm.h` 文件（`rt_linux_cmm.h` / `none_cmm.h`）**包装底层 `typedef` 为宏**，供驱动上层代码使用。

---

## 四、NDIS → Linux 类型映射完整清单

### 4.1 基础 C 类型（rtmp_type.h）

驱动不使用标准 C 类型（`int`、`unsigned long`），全部通过 `rtmp_type.h` 重定义。这些在 `LINUX` 和 `NONE` 下一致：

| NDIS/驱动类型 | 实际 C 类型 |
|---|---|
| `INT8` | `signed char` |
| `UINT8` | `unsigned char` |
| `INT16` | `signed short` |
| `UINT16` | `unsigned short` |
| `INT32` | `signed int` |
| `UINT32` | `unsigned int` |
| `INT64` | `signed long long` |
| `UINT64` | `unsigned long long` |
| `CHAR` | `signed char` |
| `UCHAR` | `unsigned char` |
| `SHORT` | `signed short` |
| `USHORT` | `unsigned short` |
| `INT` | `signed int` |
| `UINT` | `unsigned int` |
| `LONG` | `signed long` |
| `ULONG` | `unsigned long` |
| `VOID` | `void`（仅 Linux/NONE） |
| `BOOLEAN` | `unsigned char` |
| `NTSTATUS` | `int` |
| `NDIS_MEDIA_STATE` | `unsigned int` |

### 4.2 NDIS 类型映射

所有 OS 后端（Linux/NONE/DRV）都定义相同的 NDIS 名称，但映射到不同的实际类型：

#### （A）Linux 后端 — `os/rt_linux.h`

| NDIS 名称 | 实际映射 | Linux 原生等价 |
|---|---|---|
| `NDIS_STATUS` | `INT` | `signed int` |
| `NDIS_PACKET` | `char` | `char`（不使用，仅为占位） |
| `PNDIS_PACKET` | `void *` | 指向 `struct sk_buff` 的 void 指针 |
| `PPNDIS_PACKET` | `PNDIS_PACKET *` | `void **` |
| `NDIS_PHYSICAL_ADDRESS` | `ra_dma_addr_t` | `dma_addr_t` |
| `PNDIS_PHYSICAL_ADDRESS` | `ra_dma_addr_t *` | `dma_addr_t *` |
| `NDIS_HANDLE` | `void *` | 通用句柄 |
| `PNDIS_BUFFER` | `char *` | 缓冲区指针 |
| `NET_DEV_STATS` | `struct net_device_stats` | Linux 网络设备统计 |
| `PPCI_DEV` | `struct pci_dev *` | Linux PCI 设备 |
| `PNET_DEV` | `struct net_device *` | Linux 网络设备 |
| `PWIRELESS_DEV` | `struct wireless_dev *` | Linux 无线设备 |
| `NET_IOCTL` | `struct ifreq` | Linux 网络接口请求 |
| `OS_NDIS_SPIN_LOCK` | `spinlock_t` | **Linux 自旋锁** |
| `OS_NDIS_MINIPORT_TIMER` | `struct timer_list` | **Linux 内核定时器** |
| `OS_SEM` | `struct semaphore` | Linux 信号量 |
| `OS_EVENT` | `struct completion` | Linux completion |
| `OS_TIMER` | `struct timer_list` | Linux 内核定时器 |
| `OS_LOCK` | `struct os_lock { spinlock_t lock; unsigned long flags; }` | Linux 自旋锁 + flags 封装 |
| `OS_NET_TASK_STRUCT` | `struct work_struct` 或 `struct tasklet_struct` | 取决于 `WORKQUEUE_BH` |
| `OS_WORKQUEUE_STRUCT` | `struct workqueue_struct` | Linux 工作队列 |
| `OS_DELAYED_WORK` | `struct delayed_work` | Linux 延迟工作 |
| `OS_PACKET` | `NDIS_PACKET` (=`char`) | 别名传递 |
| `OS_PHYSICAL_ADDRESS` | `NDIS_PHYSICAL_ADDRESS` (=`dma_addr_t`) | alias |
| `OS_FS_INFO` | `struct _OS_FS_INFO_ { int fsuid; int fsgid; }` | 文件系统信息 |
| `RTMP_OS_FD` | `struct file *` | Linux 文件描述符 |
| `RTMP_OS_PID` | `struct pid *` 或 `pid_t` | 取决于内核版本 |
| `RTMP_OS_ATOMIC` | `atomic_t` | Linux 原子变量 |
| `RTMP_OS_COMPLETION` | `struct completion` | Linux completion |

#### （B）NONE 后端 — `os/rt_none.h`

| NDIS 名称 | 实际映射 |
|---|---|
| `NDIS_STATUS` | `INT` (=`signed int`) |
| `PNDIS_PACKET` | `void *` |
| `NDIS_PACKET` | `char` |
| `NDIS_HANDLE` | `void *` |
| `NDIS_PHYSICAL_ADDRESS` | `ra_dma_addr_t` |
| `PNDIS_BUFFER` | `char *` |
| `PPCI_DEV` | `struct none_pci_dev *` |
| `PNET_DEV` | `struct none_net_device *` |
| `OS_NDIS_SPIN_LOCK` | `OS_LOCK`（`struct os_lock`） |
| `NDIS_MUTEX` | `struct mutex`（NONE 自定义） |
| `OS_NDIS_MINIPORT_TIMER` | `struct RtmpNoneTimer` |
| `OS_SEM` | `struct none_semaphore` |

#### （C）DRV 后端 — `os/rt_drv.h`

| NDIS 名称 | 实际映射 |
|---|---|
| `NDIS_STATUS` | `INT` |
| `PNDIS_PACKET` | `void *` |
| `NDIS_PACKET` | `char` |
| `NDIS_HANDLE` | `void *` |
| `NDIS_PHYSICAL_ADDRESS` | `ra_dma_addr_t` |
| `PNDIS_BUFFER` | `char *` |
| `PPCI_DEV` | `void *` |
| `PNET_DEV` | `void *` |
| `PUSB_DEV` | `void *` |
| `purbb_t` | `void *` |

### 4.3 关键 spinlock 映射链（Linux 后端）

这是最常用的映射链，展示了完整的 NDIS→Linux 转换：

```
NDIS_SPIN_LOCK                       (rt_linux_cmm.h:104)
  └── OS_NDIS_SPIN_LOCK              (rt_linux.h:369)
        └── spinlock_t               (Linux <linux/spinlock.h>)

NdisAllocateSpinLock(p, lock)        (rt_linux_cmm.h:105)
  └── OS_NdisAllocateSpinLock(lock)  (rt_linux.h:374)
        └── spin_lock_init(lock)     (Linux spinlock API)

NdisAcquireSpinLock                  (rt_linux_cmm.h:122)
  └── OS_SEM_LOCK                    (rt_linux.h:381)
        └── spin_lock_bh(lock)       (Linux spinlock API)

NdisReleaseSpinLock                  (rt_linux_cmm.h:123)
  └── OS_SEM_UNLOCK                  (rt_linux.h:385)
        └── spin_unlock_bh(lock)     (Linux spinlock API)
```

### 4.4 NDIS 函数宏 → Linux 实现

| NDIS 宏 | Linux 实现 |
|---|---|
| `NdisMoveMemory(d,s,l)` | `memmove(d,s,l)` |
| `NdisCopyMemory(d,s,l)` | `memcpy(d,s,l)` |
| `NdisZeroMemory(d,l)` | `memset(d,0,l)` |
| `NdisFillMemory(d,l,f)` | `memset(d,f,l)` |
| `NdisCmpMemory(d,s,l)` | `memcmp(d,s,l)` |
| `NdisEqualMemory(s1,s2,l)` | `!memcmp(s1,s2,l)` |
| `NdisGetSystemUpTime(t)` | `*t = jiffies` |
| `NdisWriteErrorLogEntry(...)` | `do {} while (0)`（空） |
| `NDIS_SET_PACKET_STATUS(p,s)` | `do {} while (0)`（空） |
| `NdisMIndicateStatus(w,x,y,z)` | `do {} while (0)`（空） |

### 4.5 NDIS 状态码常量

| 符号 | 值 |
|---|---|
| `NDIS_STATUS_SUCCESS` | `0x00` |
| `NDIS_STATUS_FAILURE` | `0x01` |
| `NDIS_STATUS_INVALID_DATA` | `0x02` |
| `NDIS_STATUS_RESOURCES` | `0x03` |
| `NDIS_STATUS_PKT_REQUEUE` | `0x04` |
| `NDIS_STATUS_MORE_PROCESSING_REQUIRED` | `0x05` |
| `NDIS_STATUS_TIMEOUT` | `0x06` |

### 4.6 NDIS 网络设备类型枚举

| 符号 | 值 |
|---|---|
| `NDIS_PACKET_TYPE_DIRECTED` | 0 |
| `NDIS_PACKET_TYPE_MULTICAST` | 1 |
| `NDIS_PACKET_TYPE_BROADCAST` | 2 |
| `NDIS_PACKET_TYPE_ALL_MULTICAST` | 3 |
| `NDIS_PACKET_TYPE_PROMISCUOUS` | 4 |

### 4.7 数据结构映射

对应的 `struct`/`enum` 保留原名，直接用于驱动上层：

| NDIS 数据结构 | 定义位置 |
|---|---|
| `NDIS_802_11_NETWORK_INFRASTRUCTURE` | `rtmp_comm.h:249` — enum (IBSS/Infra/Auto/Monitor) |
| `NDIS_802_11_SSID` | `oid.h:647` |
| `NDIS_WLAN_BSSID` | `oid.h:653` |
| `NDIS_802_11_BSSID_LIST` | `oid.h:666` |
| `NDIS_WLAN_BSSID_EX` | `oid.h:679` |
| `NDIS_802_11_BSSID_LIST_EX` | `oid.h:696` |
| `NDIS_802_11_KEY` | `oid.h:589` |
| `NDIS_802_11_WEP` | `oid.h:613` |
| `NDIS_802_11_AUTHENTICATION_MODE` | `oid.h:623` — enum |
| `NDIS_802_11_WEP_STATUS` | `oid.h:726` — enum |
| `NDIS_802_11_CONFIGURATION` | `oid.h:436` |
| `NDIS_802_11_STATISTICS` | `oid.h:444` |
| `NDIS_802_11_PMKID` | `oid.h:856` |
| `NDIS_802_11_AUTHENTICATION_ENCRYPTION` | `oid.h:883` |
| `NDIS_802_11_CAPABILITY` | `oid.h:888` |

这些数据结构大多定义在 `oid.h` 中，沿用 NDIS 命名不加修改。

---

## 五、OS 抽象层的设计模式总结

1. **前缀约定**：
   - `NDIS_*` — 命名空间在 Windows NDIS 中的原始名称，驱动保持原名以维持可移植性
   - `OS_*` — 跨后端的统一类型别名（如 `OS_NDIS_SPIN_LOCK`）
   - `RTMP_OS_*` — 在 `_cmm.h` 层向上层暴露的宏接口

2. **三层映射**：
   ```
   NDIS_SPIN_LOCK  (NDIS 名称，代码中可见)
        ↓
   OS_NDIS_SPIN_LOCK  (OS 抽象层类型别名)
        ↓
   spinlock_t  (Linux 内核原生类型)
   ```

3. **多后端支持**：
   - 编译时通过 `#ifdef LINUX` / `#ifdef NONE` 切换
   - Linux 后端使用真实内核 API（`spin_lock_bh`、`struct timer_list`、`struct completion` 等）
   - NONE 后端用于裸机/模拟器环境，所有操作为 stub 或自定义实现
   - DRV 后端将一切指针化（`void *`），提供最低限度 OS 抽象

4. **内核版本兼容**：
   多处通过 `LINUX_VERSION_CODE >= KERNEL_VERSION(x,y,z)` 适配不同内核 API 变化（如 PID 类型、timer 回调函数签名、`net_device` 私有数据访问方式）。

5. **PNDIS_PACKET 的本质**：
   在 Linux 下 `PNDIS_PACKET` 实际上是 `void *`，但运行时指向 `struct sk_buff`。驱动通过 `RTPKT_TO_OSPKT()` / `OSPKT_TO_RTPKT()` 宏在两者间转换。
