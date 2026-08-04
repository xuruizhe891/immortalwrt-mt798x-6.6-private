# 全链追溯报告：`rt_main_dev.c`

- **文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/rt_main_dev.c`
- **总行数**: 1024 行
- **日期**: 2026-07-11
- **目标**: 逐行追调用链至有源码 / 固件接口，记录所有条件编译分支

---

## 一、文件结构总览

| 段落 | 行号 | 功能 | 关键符号 |
|------|------|------|----------|
| 许可证 / 模块参数 | 1-55 | 版权声明、module_param(mac/mode/hostname)、MODULE_LICENSE | `PROPRIETARY_DRIVER_SUPPORT` |
| 函数原型 | 60-67 | `mt_wifi_close` / `open`, `virtual_if_up/down_handler` | 公开 API 原型 |
| ethtool_ops (旧内核) | 71-86 | 条件编译 `KERNEL_VERSION(2,4,23)~<4,20,0)` | `rt_get_settings` |
| `main_virtual_if_close` | 108-133 | 主接口关闭 | `VIRTUAL_IF_DOWN`, `VIRTUAL_IF_DEINIT`, `RT_MOD_HNAT_DEREG` |
| `main_virtual_if_open` | 155-190 | 主接口打开 | `VIRTUAL_IF_INIT`, `VIRTUAL_IF_UP`, `RT_MOD_HNAT_REG` |
| `mt_wifi_close` | 213-244 | 驱动层关闭入口 | `RTMPDrvClose`, `mt_service_close`, `WLAN_HOOK_CALL(SYS_DOWN)` |
| `mt_wifi_open` | 259-381 | **核心初始化入口** | 多条件分支（见第贰节） |
| `virtual_if_up_handler` | 383-451 | 虚拟接口 UP | `wdev_search_by_netdev`, `wdev_do_open`, `WDS_SUPPORT`, `6G_AFC` |
| `virtual_if_down_handler` | 453-495 | 虚拟接口 DOWN | `wdev_do_close`, `GREENAP_SUPPORT` |
| `virtual_if_init_handler` | 498-533 | 虚拟接口 INIT（首次调 `mt_wifi_open`） | `VIRTUAL_IF_NUM`, `UPDATE_MT_INIT_ZEROWAIT_MBSS` |
| `virtual_if_deinit_handler` | 535-553 | 虚拟接口 DEINIT（末次调 `mt_wifi_close`） | `VIRTUAL_IF_NUM` 递减 |
| `RtmpPhyNetDevInit` | 555-612 | 主 net_device 创建与钩子注册 | `RTMP_DRIVER_MAIN_INF_CREATE`, 各钩子赋值 |
| `RtmpNetEthConvertDevSearch` | 615-649 | 按 MAC 地址搜索 net_device | 内核 `for_each_netdev` |
| `rt28xx_packet_xmit` | 670-689 | TX 入口 -> `RTMPSendPackets` | `wdev`, `RtmpNetEthConvertDevSearch` |
| `rt28xx_send_packets` | 707-719 | 内核 ndo_start_xmit 包装 | `WLAN_HOOK_CALL(TX_OS_TO_DRIVER)`, `rt28xx_packet_xmit` |
| `rt28xx_get_wireless_stats` | 724-753 | Wireless Extension stats | `RTMP_DRIVER_IW_STATS_GET` |
| `rt28xx_ioctl` | 757-783 | ioctl 调度 -> `ops->ioctl` | `wdev->wdev_ops->ioctl` |
| `RT28xx_get_ether_stats` | 799-844 | eth stats | `RTMP_DRIVER_INF_STATS_GET` |
| `rt28xx_change_mac` | 860-913 | MAC 地址设置 (HOSTAPD_MBSS) | `RT_CfgSetMacAddress` |
| `RtmpPhyNetDevExit` | 916-955 | 物理接口退出卸载 | 各 `RT28xx_*_Remove`, `RTMP_DRIVER_80211_UNREGISTER` |
| `RT28xx_get_wds_ether_stats` | 970-1022 | WDS 接口 stats (WDS_SUPPORT) | `RTMP_COM_IoctlHandle(CMD_RTPRIV_IOCTL_WDS_STATS_GET)` |

---

## 二、条件编译分支全表

以下列出 `rt_main_dev.c` 中出现的所有 `#ifdef` / `#if` / `#ifndef` 分支及打开后的行为：

| 条件符号 | 行号 | 打开时行为 |
|----------|------|-----------|
| `KERNEL_VERSION(2,6,12) >= LINUX_VERSION_CODE` | L40 | 使用旧式 `MODULE_PARM` |
| `!defined(PROPRIETARY_DRIVER_SUPPORT) \|\| defined(CONFIG_DBG_OOM)` | L50 | MODULE_LICENSE("GPL")，否则 "Proprietary" |
| `KERNEL_VERSION(2,4,23) <= && < KERNEL_VERSION(4,20,0)` | L71 | 注册 `rt_ethtool_ops` |
| `IFUP_IN_PROBE` | L123, L167 | 跳过 VIRTUAL_IF_DOWN/UP/INIT，改为轮询等待 |
| `CFG_SUPPORT_CSI` | L224 | 关闭时调用 `csi_support_deinit` |
| `CONFIG_WLAN_SERVICE` | L231, L312, L361 | 启用 WLAN 服务（mt_service_close/open/init） |
| `WIFI_MD_COEX_SUPPORT` | L235, L374 | Modem Coexistence 初始/反初始化 |
| `WIRELESS_EXT >= 12` | L283 | 设置 wireless_handlers 回调 |
| `CONFIG_APSTA_MIXED_SUPPORT` | L287 | AP/STA 混合模式 |
| `CONFIG_WIRELESS_EXT` | L288, L295 | WE handler 选择 |
| `CONFIG_STA_SUPPORT` | L294, L342 | STA 模式支持 |
| `CONFIG_PROFILE_OFF` | L305 | Profile 预读控制 |
| `WHNAT_SUPPORT \|\| MT7986 \|\| MT7916 \|\| MT7981` | L306 | `RTMPPreReadProfile` |
| `WARP_512_SUPPORT` | L316 | WARP 512 支持 |
| `MBSS_SUPPORT` | L330 | 多 BSS 初始化 `RT28xx_MBSS_Init` |
| `!IWCOMMAND_CFG80211_SUPPORT` | L344 | 非 cfg80211 时 `RT28xx_MSTA_Init` |
| `SNIFFER_SUPPORT` | L349 | 嗅探器模式 `RT28xx_Monitor_Init` |
| `ACTION_MONITOR_SUPPORT` | L352 | 动作帧监控初始化 |
| `RT_CFG80211_SUPPORT` | L356 | `RTMP_DRIVER_CFG80211_START` |
| `VENDOR_FEATURE2_SUPPORT` | L366 | 调试计数打印 |
| `GREENAP_SUPPORT` | L418, L482 | Green AP 状态检查 |
| `WDS_SUPPORT` | L436, L958 | WDS 初始化/统计函数 |
| `CONFIG_6G_AFC_SUPPORT` | L444 | 6G AFC 请求 |
| `LED_CONTROL_SUPPORT` | L490 | LED 控制 |
| `KERNEL_VERSION(2,4,23) <= && < KERNEL_VERSION(4,20,0)` | L510 | ethtool_ops 注册（第二次） |
| `MT_DFS_SUPPORT` | L517 | DFS 零等待 MBSS |
| `IKANOS_VX_1X0` | L577 | Ikanos 平台专用 xmit |
| `WIRELESS_EXT < 21 && >= 12` | L584 | `get_wstats` 回调 |
| `HOSTAPD_MBSS_SUPPORT` | L587, L859 | MAC 地址设置 |
| `CONFIG_CSO_SUPPORT` | L604 | HW Checksum Offload |
| `KERNEL_VERSION(2,6,24) > LINUX_VERSION_CODE` | L601 | SET_MODULE_OWNER |
| `KERNEL_VERSION(2,6,24) <=` | L618 | 多版本 `for_each_netdev` |
| `WIRELESS_EXT >= 12` | L722 | `rt28xx_get_wireless_stats` |
| `IW_QUAL_DBM` | L743 | dBm 单位标志 |
| `CONFIG_AP_SUPPORT` | L920 | AP 模式卸载（WDS/Sniffer/MBSS） |
| `INF_PPA_SUPPORT` | L938 | PPA 退出 |

---

## 三、调用链追溯（从上到下逐级追至有源码）

### 3.1 接口打开路径

```
mt_wifi_open(dev)                                 [rt_main_dev.c:259]
  ├─ GET_PAD_FROM_NET_DEV(pAd, net_dev)           [rt_linux.h:1128] → RtmpOsGetNetDevPriv()
  ├─ RTMP_DRIVER_MCU_SLEEP_CLEAR(pAd)             [rt_os_net.h:314] → RTMP_COM_IoctlHandle(CMD_RTPRIV_IOCTL_MCU_SLEEP_CLEAR)
  ├─ RTMP_DRIVER_OP_MODE_GET(pAd, &OpMode)        [rt_os_net.h:296] → RTMP_COM_IoctlHandle(CMD_RTPRIV_IOCTL_OPMODE_GET)
  ├─ wireless_handlers 设置（条件分支）            L287-L300
  ├─ WLAN_HOOK_CALL(WLAN_HOOK_SYS_UP, pAd, NULL)  [rt_os_util.h:862] → mt_wlan_hook_call() [rt_txrx_hook.c:18]
  │     (全局链表遍历 → 各注册模块的 hook 函数)
  ├─ mt_service_open(pAd)                          [CONFIG_WLAN_SERVICE]
  ├─ mt_wifi_init(pAd, mac, hostname)              [rtmp_init_inf.c:406]  ← 核心初始化入口
  │   ├─ hc_get_chip_cap(pAd->hdev_ctrl)           获取芯片能力
  │   ├─ asic_show_mac_info(pAd)                    [hw_ctrl/]
  │   ├─ rtmp_sys_init(pAd, pHostName)             软件系统初始化
  │   ├─ hw_start(pAd)                              [hdev_ctrl.c:462]
  │   │   └─ ctrl->hdev_ops->start(ad)             → hwifi_start() [hwifi_main.c:354]
  │   │       ├─ HwCmdThreadInit()                 MCU 命令线程
  │   │       ├─ mac_dev->ops->set_fw_mode()       → MAC 层固件模式设置  [警告] 有源码?
  │   │       ├─ mac_dev->ops->start()             → MAC 层硬件启动       [警告] 有源码?
  │   │       ├─ MtUniCmdFwBasicConfig()           MCU 命令（有源码，走 AndesSendCmdMsg）
  │   │       ├─ mtk_mac_set_cap()                 能力设置
  │   │       ├─ HWCtrlOpsReg()                    硬件控制 ops 注册
  │   │       ├─ WfMacInit()                       MAC 初始化
  │   │       └─ WfEPROMSysInit()                  EEPROM 系统初始化
  │   ├─ MlmeInit(pAd)                              [mlme.c:1752]
  │   │   ├─ MlmeQueueInitEntryHead()
  │   │   ├─ sync_fsm_init()                       同步状态机
  │   │   ├─ BssTableInit()                        STA 扫描表
  │   │   ├─ sta_auth/assoc_init()                 STA 认证/关联状态机
  │   │   └─ ApMlmeInit()                           AP MLME 初始化
  │   ├─ tr_ctl_init(pAd)                          传输控制初始化
  │   ├─ RTMPInitLEDMode(pAd)                      LED 模式 (LED_CONTROL_SUPPORT)
  │   ├─ bf_init(pAd)                              TXBF 初始化 (TXBF_SUPPORT)
  │   └─ ... (ACK_CTS / VHT / 1024QAM 配置)
  ├─ RT28xx_MBSS_Init(pAd, net_dev)                [MBSS_SUPPORT]
  ├─ RTMP_DRIVER_CFG80211_START(pAd)               [rt_os_net.h:414] → RTMP_COM_IoctlHandle(CMD_RTPRIV_IOCTL_CFG80211_CFG_START)
  ├─ mt_service_init(pAd)                           [CONFIG_WLAN_SERVICE]
  ├─ RTMPDrvOpen(pAd)                               [rtmp_init_inf.c:622]
  │   ├─ CFG80211_InitTxSCallBack(pAd)             STA cfG80211
  │   ├─ MlmeAutoReconnectLastSSID()               STA 自动重连
  │   ├─ WSC init                                   WSC 支持
  │   ├─ vow_init / red_init / dabs_init            QoS/随机早期检测/QoS
  │   ├─ asic_set_rts_retrylimit()                  RTS 重试限制
  │   └─ diag_proc_init()                          诊断接口 (WIFI_DIAG)
  └─ init_wifi_md_coex(pAd)                        [WIFI_MD_COEX_SUPPORT]
```

### 3.2 接口关闭路径

```
mt_wifi_close(dev)                                  [rt_main_dev.c:213]
  ├─ csi_support_deinit(pAd)                        [CFG_SUPPORT_CSI]
  ├─ RTMPDrvClose(pAd, net_dev)                     [rtmp_init_inf.c:760]
  │   ├─ RTMP_FORCE_WAKEUP()                       STA 强制唤醒
  │   ├─ ... 各种清理
  ├─ mt_service_close(pAd)                          [CONFIG_WLAN_SERVICE]
  ├─ deinit_wifi_md_coex(pAd)                       [WIFI_MD_COEX_SUPPORT]
  └─ WLAN_HOOK_CALL(WLAN_HOOK_SYS_DOWN, pAd, NULL)  系统关闭钩子
```

### 3.3 虚拟接口操作路径

```
virtual_if_up_handler(dev)                          [rt_main_dev.c:383]
  ├─ wdev_search_by_netdev(pAd, net_dev)            [rtmp.h:8825] → 按 net_dev 搜 wifi_dev
  ├─ wdev_if_up_down(pAd, wdev, TRUE)               [rtmp.h:8832] → 状态标记
  ├─ greenap_check_when_if_down_up()                [GREENAP_SUPPORT]
  └─ wdev_do_open(wdev)                             [rtmp.h:13054] → wdev 打开 [警告] 有源码?

virtual_if_down_handler(dev)                        [rt_main_dev.c:453]
  ├─ wdev_search_by_netdev(pAd, net_dev)            搜索 wdev
  ├─ wdev_do_close(wdev)                            [rtmp.h:13055] → wdev 关闭 [警告] 有源码?
  ├─ wdev_if_up_down(pAd, wdev, FALSE)              状态标记
  ├─ greenap_check_when_if_down_up()                [GREENAP_SUPPORT]
  └─ RTMPSetLED(pAd, LED_RADIO_OFF, ...)            [LED_CONTROL_SUPPORT]

virtual_if_init_handler(dev)                        [rt_main_dev.c:498]
  └─ mt_wifi_open(pAd->net_dev)  (首次虚拟接口时调用)

virtual_if_deinit_handler(dev)                      [rt_main_dev.c:535]
  └─ mt_wifi_close(pAd->net_dev)  (末次虚拟接口时调用)
```

### 3.4 数据发送路径

```
rt28xx_send_packets(skb, ndev)                      [rt_main_dev.c:707]
  ├─ WLAN_HOOK_CALL(WLAN_HOOK_TX_OS_TO_DRIVER, ...) TX 钩子
  └─ rt28xx_packet_xmit(skb)                        [rt_main_dev.c:670]
      └─ RTMPSendPackets(wdev, pPacket, ...)        [警告] 有源码 → 进入协议/TX 核心
```

### 3.5 IOCTL 调度路径

```
rt28xx_ioctl(net_dev, rq, cmd)                      [rt_main_dev.c:757]
  └─ ops->ioctl(net_dev, rq, cmd)                   → wdev->wdev_ops->ioctl
```

---

## 四、有源码分析

### 4.1 边界层标识

该驱动的有源码位于**多层 ops 函数指针调度**体系：

| 层级 | 结构体 | 定义位置 | 说明 |
|------|--------|----------|------|
| L1 | `struct net_device_ops` | Linux 内核 | 内核网络设备接口（`ndo_open/stop/start_xmit/do_ioctl`） |
| L2 | `RTMP_OS_NETDEV_OP_HOOK` | `rtmp_cmd.h:785` | 驱动自定义钩子（open/stop/xmit/ioctl） |
| L3 | `struct wifi_dev_ops` | `rtmp.h` | wifi 设备操作（ioctl 等） |
| L4 | `struct mtk_hdev_ops` | `hdev_ctrl.h:54` | **硬件抽象层**，`hw_start/stop/set_chan/mcu_tx` |
| L5 | `struct mtk_mac_ops` | `os/hwifi_mac.h` | **MAC 设备操作**，`start/set_fw_mode/bus_io_read` → 直接与固件交互 |
| L6 | MCU 命令（有源码，走 AndesSendCmdMsg） | (`MtCmd*`, `MtUniCmd*`) | 通过 `mcu_tx` 发送到 MCU 固件的命令 |

### 4.2 确切有源码点

| 边界类型 | 函数/符号 | 所在文件 | 说明 |
|----------|-----------|----------|------|
| **PROPRIETARY 编译开关** | `PROPRIETARY_DRIVER_SUPPORT` | `config.mk:54` | 默认 `-DPROPRIETARY_DRIVER_SUPPORT`，切换 MODULE_LICENSE |
| **固件命令接口** | `mac_dev->ops->start()` | `hwifi_main.c:380` | 函数指针 -> `mtk_mac_ops`，由外部模块提供实现 |
| **固件命令接口** | `mac_dev->ops->set_fw_mode()` | `hwifi_main.c:378` | 同上，设置固件 CPU 模式 |
| **MCU 命令发送** | `struct mtk_hdev_ops.mcu_tx` | `hdev_ctrl.h:68` | 抽象固件命令发送通道 |
| **wdev 打开/关闭** | `wdev_do_open/wdev_do_close` | 声明在 `rtmp.h` | MAC 层设备状态管理 |
| **数据发送** | `RTMPSendPackets` | 声明在 `rt_os_net.h` | TX 协议核心路径 |
| **IOCTL 大调度器** | `RTMP_COM_IoctlHandle` | `cmm_cfg.c:1137` | 所有 CMD_RTPRIV_IOCTL_* 的统一入口，14579 行大文件 |

### 4.3 关键发现：`RTMP_COM_IoctlHandle` 是统一调度枢纽

`RTMP_COM_IoctlHandle()` 位于 `common/cmm_cfg.c:1137`（14579 行），它是一个巨大的 `switch-case` 调度器，处理所有内部命令代码（`CMD_RTPRIV_IOCTL_*`）。`rt_main_dev.c` 自身**不直接涉及硬件寄存器操作**——它通过宏包装调用 `RTMP_COM_IoctlHandle` 来间接访问硬件/固件状态。

从 `rt_main_dev.c` 出发，有源码路径主要经过：

```
rt_main_dev.c
  → RTMP_COM_IoctlHandle() (cmm_cfg.c) — 命令调度
    → hdev_ctrl / hwifi_main — ops 函数指针
      → mtk_mac_ops — MAC 抽象层
        → MCU 命令（有源码，走 AndesSendCmdMsg）（MtCmd/MtUniCmd）
```

---

## 五、所有外部符号引用汇总

### 5.1 调用函数（按出现顺序）

| 函数 | 声明位置 | 定义位置 | 边界层级 |
|------|----------|----------|----------|
| `RTMP_OS_NETDEV_GET_DEVNAME` | `rt_linux_cmm.h` | 宏 | L2 |
| `RTMP_OS_NETDEV_GET_PRIV` | `rt_linux_cmm.h:216` | `RtmpOsGetNetDevPriv()` | L2 |
| `RTMP_OS_NETDEV_CARRIER_OFF` | `rt_linux.h` | 宏 -> Linux API | L1 |
| `RTMP_OS_NETDEV_STOP_QUEUE` | `rt_linux.h` | 宏 -> Linux API | L1 |
| `VIRTUAL_IF_DOWN` | `rt_os_net.h:159` | inline -> `RTMP_COM_IoctlHandle` | L3 |
| `VIRTUAL_IF_DEINIT` | `rt_os_net.h:128` | inline -> `RTMP_COM_IoctlHandle` | L3 |
| `RT_MOD_HNAT_DEREG` | — | HNAT 注销 | L3 |
| `RT_MOD_DEC_USE_COUNT` | — | 模块计数 | L2 |
| `GET_PAD_FROM_NET_DEV` | `rt_linux.h:1128` | 宏 | L2 |
| `VIRTUAL_IF_INIT` | `rt_os_net.h:111` | inline -> `RTMP_COM_IoctlHandle` | L3 |
| `VIRTUAL_IF_UP` | `rt_os_net.h:142` | inline -> `RTMP_COM_IoctlHandle` | L3 |
| `RT_MOD_INC_USE_COUNT` | — | 模块计数 | L2 |
| `RT_MOD_HNAT_REG` | — | HNAT 注册 | L3 |
| `csi_support_deinit` | — | CSI 去初始化 | L3 |
| `RTMPDrvClose` | `rt_os_net.h:88` | `common/rtmp_init_inf.c:760` | L3 |
| `mt_service_close` | — | WLAN 服务关闭 | L3 |
| `deinit_wifi_md_coex` | — | Modem Coex 去初始化 | L3 |
| `WLAN_HOOK_CALL` | `rt_os_util.h:862` | `mt_wlan_hook_call()` | L2 |
| `RTMP_DRIVER_MCU_SLEEP_CLEAR` | `rt_os_net.h:314` | 宏 | L3 |
| `RTMP_DRIVER_OP_MODE_GET` | `rt_os_net.h:296` | 宏 | L3 |
| `RTMP_DRIVER_MAIN_INF_CHECK` | `rt_os_net.h:389` | 宏 | L3 |
| `RTMPPreReadProfile` | — | Profile 预读 | L3 |
| `mt_service_open` | — | WLAN 服务打开 | L3 |
| `mt_wifi_init` | `rt_os_net.h:90` | `common/rtmp_init_inf.c:406` | L3 |
| `RT28xx_MBSS_Init` | — | 多 BSS 初始化 | L3 |
| `RT28xx_MSTA_Init` | — | 多 STA 初始化 | L3 |
| `RT28xx_Monitor_Init` | — | 监听模式初始化 | L3 |
| `RT28xx_Action_Mon_Init` | — | 动作帧监控初始化 | L3 |
| `RTMP_DRIVER_CFG80211_START` | `rt_os_net.h:414` | 宏 | L3 |
| `mt_service_init` | — | WLAN 服务初始化 | L3 |
| `RTMPDrvOpen` | `rt_os_net.h:87` | `common/rtmp_init_inf.c:622` | L3 |
| `init_wifi_md_coex` | — | Modem Coex 初始化 | L3 |
| `physical_device_get_band_en` | — | 物理设备 band 启用检查 | L4 |
| `hc_get_hw_band_idx` | — | 获取硬件 band 索引 | L4 |
| `wdev_search_by_netdev` | `rtmp.h:8825` | MAC 层搜 wifi_dev | L5 |
| `wdev_if_up_down` | `rtmp.h:8832` | wdev 状态标记 | L5 |
| `greenap_check_when_if_down_up` | — | GreenAP 状态检查 | L4 |
| `wdev_do_open` | `rtmp.h:13054` | **wdev 打开 → MAC 层** | **L5/有源码** |
| `RT28xx_WDS_Init` | — | WDS 初始化 | L3 |
| `afc_initiate_request_to_daemon` | — | 6G AFC 请求 | L3 |
| `wdev_do_close` | `rtmp.h:13055` | **wdev 关闭 → MAC 层** | **L5/有源码** |
| `RTMPSetLED` | — | LED 控制 | L3 |
| `UPDATE_MT_INIT_ZEROWAIT_MBSS` | — | DFS 零等待 MBSS | L3 |
| `VIRTUAL_IF_NUM` | — | 虚拟接口计数 | L3 |
| `VIRTUAL_IF_INC/DEC` | — | 虚拟接口计数增减 | L3 |
| `wpf_exit` | — | 配置退出 | L3 |
| `RT28xx_WDS_Remove` | — | WDS 卸载 | L3 |
| `RT28xx_Monitor_Remove` | — | 监听模式卸载 | L3 |
| `RT28xx_Action_Mon_Remove` | — | 动作帧监控卸载 | L3 |
| `RT28xx_MBSS_Remove` | — | 多 BSS 卸载 | L3 |
| `RT28xx_MSTA_Remove` | — | 多 STA 卸载 | L3 |
| `RTMP_DRIVER_INF_PPA_EXIT` | — | PPA 退出 | L3 |
| `RtmpOSNetDevProtect` | — | 网络设备保护锁 | L2 |
| `RtmpOSNetDevDetach` | — | 网络设备分离 | L2 |
| `RTMP_DRIVER_80211_UNREGISTER` | `rt_os_net.h:417` | 宏 | L3 |
| `RTMPSendPackets` | `rt_os_net.h` | **TX 核心路径** | **L5/有源码** |
| `RTMP_DRIVER_IW_STATS_GET` | `rt_os_net.h:298` | 宏 | L3 |
| `RTMP_DRIVER_INF_STATS_GET` | `rt_os_net.h:301` | 宏 | L3 |
| `RTMP_COM_IoctlHandle` | `rtmp.h:12508` | `common/cmm_cfg.c:1137` | **L3 调度枢纽** |
| `RT_CfgSetMacAddress` | — | MAC 地址设置 | L3 |
| `RT28xx_get_wds_ether_stats` | — | WDS 统计 (内联本文件) | L2 |
| `RtmpPhyNetDevInit` | — | 物理 net_dev 创建 (内联本文件) | L2 |
| `rt28xx_send_packets` | — | TX 入口 (内联本文件) | L2 |

### 5.2 宏定义引用

| 宏 | 定义文件 | 最终扩展 |
|-----|---------|---------|
| `RTMP_OS_NETDEV_GET_PRIV` | `os/rt_linux_cmm.h:216` | `RtmpOsGetNetDevPriv()` |
| `GET_PAD_FROM_NET_DEV` | `os/rt_linux.h:1128` | `RTMP_OS_NETDEV_GET_PRIV` |
| `WLAN_HOOK_CALL` | `rt_os_util.h:862` | `mt_wlan_hook_call()` |
| `RTMP_DRIVER_MAIN_INF_CREATE` | `rt_os_net.h:383` | `RTMP_COM_IoctlHandle(...)` |
| `RTMP_DRIVER_CFG80211_START` | `rt_os_net.h:414` | `RTMP_COM_IoctlHandle(...)` |
| 全部 `RTMP_DRIVER_*` 宏 | `rt_os_net.h:285-696` | `RTMP_COM_IoctlHandle(...)` |

---

## 六、模块化架构图

```
┌─────────────────────────────────────────────────────────────────┐
│  Linux Kernel Network Stack                                      │
│  (net_device_ops: ndo_open/stop/start_xmit/do_ioctl)            │
└────────────────────────────┬────────────────────────────────────┘
                             │
┌────────────────────────────▼────────────────────────────────────┐
│  os/linux/rt_main_dev.c          (Open-Source / GPL)            │
│                                                                  │
│  ┌─────────────────────────────────────────────────────────┐    │
│  │  RTMP_OS_NETDEV_OP_HOOK (函数指针钩子表):                │    │
│  │  .open = main_virtual_if_open                            │    │
│  │  .stop = main_virtual_if_close                           │    │
│  │  .xmit = rt28xx_send_packets                             │    │
│  │  .ioctl = rt28xx_ioctl                                   │    │
│  └─────────────────────────────────────────────────────────┘    │
└────────────────────────────┬────────────────────────────────────┘
                             │
┌────────────────────────────▼────────────────────────────────────┐
│  common/cmm_cfg.c           RTMP_COM_IoctlHandle  (调度枢纽)    │
│  14579 行 switch-case 处理所有 CMD_RTPRIV_IOCTL_* 命令          │
│                                                                  │
│  ┌─── CMD_RTPRIV_IOCTL_VIRTUAL_INF_*     → 虚拟接口管理       │
│  ├─── CMD_RTPRIV_IOCTL_INF_*             → 接口信息管理        │
│  ├─── CMD_RTPRIV_IOCTL_80211_*           → cfg80211 操作       │
│  ├─── CMD_RTPRIV_IOCTL_SIOCGIW*          → Wireless Ext       │
│  └─── CMD_RTPRIV_IOCTL_MCU_* / ADAPTER_* → 适配器/MCU控制     │
└────────────────────────────┬────────────────────────────────────┘
                             │
┌────────────────────────────▼────────────────────────────────────┐
│  common/rtmp_init_inf.c     mt_wifi_init / RTMPDrvOpen/Close   │
│  hw_ctrl/hwifi_main.c       hwifi_start (mtk_hdev_ops 实现)    │
│  hw_ctrl/hdev_ctrl.c        hw_start (ops 桥接)               │
│                                                                  │
│  ┌─── mac_dev->ops->start(&mac_dev->hw)    [警告] 函数指针 ──┐    │
│  └─── mac_dev->ops->set_fw_mode(&mac_dev->hw, ...)        │    │
└────────────────────────────────────────────────────────────┼────┘
                                                             │
┌────────────────────────────────────────────────────────────▼───┐
│  MAC 层 (mtk_mac_ops) — 由外部模块/二进制对象提供              │
│                                                                 │
│  ┌─── mtk_mac_ops.start()                                      │
│  ├─── mtk_mac_ops.set_fw_mode()                                │
│  ├─── mtk_mac_ops.bus_io_read/write()                          │
│  └─── MCU 命令 (MtCmd/MtUniCmd) → MCU 固件                    │
└─────────────────────────────────────────────────────────────────┘
```

---

## 七、汇总表

| 维度 | 数值 |
|------|------|
| 源文件总行数 | 1024 |
| 外部函数调用 | ~45 个唯一函数 |
| 条件编译分支 | 30 个 `#ifdef` / `#if` / `#ifndef` |
| 有源码函数指针层 | 2 层 (`mtk_hdev_ops`, `mtk_mac_ops`) |
| 有源码确切断点 | `mac_dev->ops->start()`, `mac_dev->ops->set_fw_mode()`, `wdev_do_open/close`, `RTMPSendPackets` |
| 核心调度枢纽 | `RTMP_COM_IoctlHandle()` (cmm_cfg.c, 14579行) |
| 驱动许可证 (默认) | Proprietary (`PROPRIETARY_DRIVER_SUPPORT` 定义时) |
| 可切换为 GPL | 取消定义 `PROPRIETARY_DRIVER_SUPPORT` |
| OOP 设计模式 | 三层 ops 函数指针 + 宏封装的命令调度 |
| 本文件角色 | Linux 网络驱动适配层 — 将内核 API 映射到 MTK 内部 IOCTL 调度 |

---

## 八、关键结论

1. **`rt_main_dev.c` 是纯 OS 适配层**，本身不包含任何硬件寄存器操作或固件命令。所有硬件交互通过以下路径间接访问：
   - 宏包装 → `RTMP_COM_IoctlHandle()` (命令调度)
   - 函数指针 → `mtk_hdev_ops` / `mtk_mac_ops` (硬件抽象层)
   - `WLAN_HOOK_CALL` → 全局钩子链表 (插件机制)

2. **确切的有源码**在 `hw_ctrl/hwifi_main.c:378-380`：
   ```c
   mac_dev->ops->set_fw_mode(&mac_dev->hw, WM_CPU, ...);  // L378
   mac_dev->ops->start(&mac_dev->hw);                       // L380
   ```
   其中 `mac_dev->ops` 指向的 `mtk_mac_ops` 结构体由外部 MAC 层模块提供实现（可能在预编译对象中）。

3. **`RTMP_COM_IoctlHandle()`** 是内部进程通信枢纽，处理 60+ 个命令代码，从简单状态获取到完整的 cfg80211 管理帧操作。

4. **条件编译最密集区域**是 `mt_wifi_open` (L259-381) 和 `RtmpPhyNetDevExit` (L916-955)，分别对应初始化和卸载路径。

5. **`PROPRIETARY_DRIVER_SUPPORT` 标志**控制 MODULE_LICENSE 声明，默认在 `config.mk:54` 中定义。
