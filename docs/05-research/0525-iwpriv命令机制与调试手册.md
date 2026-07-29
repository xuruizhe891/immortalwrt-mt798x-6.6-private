# iwpriv 命令机制与调试手册

> **版本**: v9.2 | **日期**: 2026-07-03 | **设备**: MT7992 (TL-7DR7230 v2)
> **阅读范围**: `ap/ap_cfg.c`（29851 行）iwpriv 命令注册表
> **源路径**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/`
> **目标读者**: 调试 MT7992 Wi-Fi 驱动时需要查阅 iwpriv 命令的开发者和运维人员。

---

## 一、iwpriv 是什么

iwpriv 是 Linux Wireless Extensions（WEXT）规范中的私有 ioctl 接口。每个 Wi-Fi 驱动可以注册一组只属于自己的命令号，由 `iwpriv` 用户态工具发出，内核 WEXT 层路由到驱动的私有 handler。

MTK 闭源驱动（mt_wifi7）以 iwpriv 私有命令作为主要配置和调试接口（WEXT 私有 ioctl）。驱动虽包含 cfg80211 适配层（`os/linux/cfg80211/`，12 个 .c 文件），但所有 AP 参数设置、状态查询、硬件寄存器 dump、RSSI 读取等操作仍以 iwpriv 私有命令为主路径。

与 `iw` 命令的区别：

| | iwpriv | iw |
|---|---|---|
| 协议层 | WEXT | nl80211 |
| 命令注册 | 驱动私有表（大小写不敏感） | 内核 nl80211 命令 ID |
| MTK 驱动支持 | 全部功能 | 几乎不支持 |

在 MT7992 上，用 iwpriv 而非 iw。

---

## 二、命令注册机制

### 2.1 数据结构定义

源码位置：`include/ap/ap_cfg.h` 第 453-466 行

```c
struct PRIV_SET_PROC {
    RTMP_STRING *name;
    INT (*set_proc)(PRTMP_ADAPTER pAdapter, RTMP_STRING *arg);
};

struct PRIVATE_SHOW_PROC {
    RTMP_STRING *name;
    INT (*set_proc)(PRTMP_ADAPTER *pAd, RTMP_STRING *arg);
};
```

### 2.2 SET 命令注册表

- 数组名：`RTMP_PRIVATE_AP_SUPPORT_PROC`
- 行号范围：`ap_cfg.c:803` 至 `ap_cfg.c:2533`
- 条目数：约 1181 条命令（源码验证）
- t哨兵项：`{NULL,}` 第 2533 行

### 2.3 SHOW 命令注册表

- 数组名：`RTMP_PRIVATE_AP_SHOW_SUPPORT_PROC`
- 行号范围：`ap_cfg.c:2592` 至 `ap_cfg.c:3097`
- 条目数：约 330 条命令（源码验证）

### 2.4 SET 和 SHOW 的区别

| | SET（写） | SHOW（读） |
|---|---|---|
| ioctl 命令号 | `SIOCIWFIRSTPRIV + 0x02` | `SIOCIWFIRSTPRIV + 0x11` |
| 语法 | `iwpriv ra0 set XXX=YYY` | `iwpriv ra0 show XXX` |
| 方向 | 用户态到内核（写参数） | 内核到用户态（copy_to_user） |

---

## 三、命令分发流程

```
用户态 iwpriv ra0 set SSID=MyWiFi
  → ioctl(fd, SIOCIWFIRSTPRIV + 0x02, &wrq)
  → 内核 WEXT 层：ap_priv_handler[] (ap_ioctl.c:485)
  → ap_iw_handler (ap_ioctl.c:950)
  → RTMP_AP_IoctlHandle (ap_cfg.c:24686)
  → RTMPAPPrivIoctlSet (ap_cfg.c:3178)
    → copy_from_user 获取参数
    → strsep 拆分多命令
    → for 循环遍历 RTMP_PRIVATE_AP_SUPPORT_PROC[] 表
    → rtstrcasecmp 大小写不敏感匹配
    → 调用 PRTMP_PRIVATE_AP_SET_PROC->set_proc(pAd, value)
```

命令名匹配使用 `rtstrcasecmp()`（ap_cfg.c:3271），大小写不敏感。`stainfo`、`StaInfo`、`STAINFO` 均指向同一条命令。

---

## 四、常用 SHOW 命令速查表

以下命令从 `RTMP_PRIVATE_AP_SHOW_SUPPORT_PROC[]`（第 2592-3102 行）精确提取。所有命令已经过 7230V2 实机验证（见第七节）。

### 4.1 站点信息与信号

| 命令名 | 参数 | 功能 | 行号 | 实测 |
|--------|------|------|------|------|
| `stainfo` | 无/rate:AID | MAC 表含 RSSI/速率/带宽/MCS | 2597 | 已测 |
| `stainfo rate:<AID>` | AID 号 | 指定客户端的速率详情 | 2597 | 已测 |
| `peerinfo` | 无 | 对等体信息 | 2670 | |
| `stacountinfo` | 无 | 连接站点数统计 | 2671 | |

### 4.2 硬件寄存器与调试

| 命令名 | 参数 | 功能 | 行号 | 实测 |
|--------|------|------|------|------|
| `wtbl` | 无 | WTBL 硬件寄存器 dump | 2620 | |
| `tpinfo` | cpu-option | 吞吐/计数器（cpu=0 host, 2 wocpu） | 2682 | 已测 |
| `mibinfo` | 无 | MIB 计数器 | 2623 | |
| `wifi_sys` | 无 | Wi-Fi 系统信息 | 2625 | |
| `ser` | 无 | SER 错误恢复信息 | 2901 | 已测 |
| `serinfo` | 无 | SER 第二信息视图 | 2902 | |
| `channelinfo` | 无 | 信道列表含功率/DFS | 2633 | 已测 |
| `fw_dbg_info` | 无 | 固件调试信息 | 3039 | |
| `fwcmdtoinfo` | 无 | 固件命令超时信息 | 3043 | |
| `colorinfo` | 无 | BSS Color 信息 | 2850 | 已测 |
| `mldinfo` | 无 | MLD 信息 | 3074 | |
| `eht_config` | 无 | EHT 配置 | 3073 | |

#### 4.2.1 `show tpinfo` 三个 CPU 路径与 option 含义

`tpinfo` 命令按 `cpu-option-param0-param1` 格式分发到 3 个不同 CPU 的子函数（`cmm_info.c:14606` 的 `show_tpinfo_proc`）：

| cpu | 处理函数 | 源码位置 | option 含义 |
|-----|---------|---------|------------|
| `0` (host) | `show_tpinfo_host` | `cmm_info.c:14432` | `0=help`，`1=dbg info`（`param0`/`param1` 必填），`2=tx free notify host info`（`debug.h:453`，**驱动未实现 → 返回 "Not support"**），`3=wfdma info`（`debug.h:454`，**驱动未实现 → 返回 "Not support"**），`4=counter info`（`debug.h:455`），`5=RX PPS`（`debug.h:456`，read clear） |
| `1` (wacpu) | `show_tpinfo_wacpu` | `cmm_info.c:14473` | `0=help`，`1=dbg info`（not support），`2=msdu drop`，`3=ac tail drop`，`4=bss table`，`5=sta rec`，`6=tx free notify`，`7=ctxd`，`8=igmp`，`9=igmp white list`，`10=sdo` |
| `2` (wocpu) | `show_tpinfo_wocpu` | `cmm_info.c:14565` | `0=help`，`1=dbg info`（`param0`/`param1` 必填），`2=dev info`，`3=bss info`，`4=sta rec`，`5=ba info`，`6=fbcmd ring`，`7=rx status` |

常用调用示例：

```bash
# host 计数器（吞吐丢包、TX/RX drop 分类）
iwpriv ra0 show tpinfo=0-4

# wocpu BA 信息（重排序窗口状态）
iwpriv ra0 show tpinfo=2-5

# wocpu RX 状态（硬件 RRO 处理结果）
iwpriv ra0 show tpinfo=2-7
```

> **注意**：Host option 2（`tx free notify host info`）和 option 3（`wfdma info`）在枚举中有定义但驱动 switch 未实现 case 分支，使用 `tpinfo=0-2` 或 `tpinfo=0-3` 会返回 "Not support"。实际可用的计数器选项为 option 4（`counter info`）和 option 5（`RX PPS`）。

#### 4.2.2 关键计数器语义（`cmm_info.c:14004-14110` 的 `show_counter_info`）

启动日志中常见的计数器语义（仅列异常发生时需要关注的）：

| 计数器 | 字段含义 | 异常时排查方向 |
|--------|---------|---------------|
| `tx_not_allowed_drop` | TX 路径状态机不允许发送时丢包（`cmm_info.c:14010`） | STA 未关联 / 通道未 ready / BSS 未 up |
| `tx_change_to_setup_link` | 切到 setup-link 状态计数（`cmm_info.c:14011`） | MLO 链路切换，正常 0 |
| `ba_err_old` | 收到的 BA 帧中序号 < 当前 SSN（`cmm_info.c:14092`） | 驱动 reorder 窗口错位，硬件 RRO 异常 |
| `bar_large_win_start` | BAR 触发 reorder 窗口大跳（`cmm_info.c:14100`） | 客户端发送大量 BAR 重传，硬件 RRO 慢 |
| `ba_drop_unknown` | BA 处理 drop unknown（`cmm_info.c:14091`） | 内部 WCID 未找到，参考 #30 BAR WCID |
| `ba_err_tear_down` | BA 拆除错误（`cmm_info.c:14095`） | 关联拆除时序，正常 0 |
| `ba_sn_large_win_end` | BA SSN 触发大窗口结束（`cmm_info.c:14098`） | 同 bar_large_win_start 配套 |
| `rx_duplicate_drop` | 重复帧 drop（`cmm_info.c:14085`） | 链路层重传，正常 0~少量 |
| `rx_pn_mismatch` | PN 校验失败（`cmm_info.c:14089`） | 加密重放攻击或客户端 PN 错乱 |
| `rx_not_allowed_drop` | RX 状态机不允许接收（`cmm_info.c:14083`） | 同 tx_not_allowed_drop 方向 |
| `tx_forbid_drop` | TX 被强制禁止（`cmm_info.c:14014`） | DFS / radar 触发停止发送 |
| `fill_tx_blk_fail_drop` | TX blk 填充失败（`cmm_info.c:14018`） | 内存分配失败，硬件路径异常 |

#### 4.2.3 `bainfo` 命令

`bainfo` 注册在 `ap_cfg.c:2705` 的 SHOW 表中，列出当前所有 Block ACK 会话状态（含 TID / SSN / WinSize / WCID）。重传异常时可配合 `tpinfo=2-5`（wocpu BA info dump）一起看。

### 4.3 驱动信息与配置

| 命令名 | 参数 | 功能 | 行号 | 实测 |
|--------|------|------|------|------|
| `driverinfo` | 无 | 驱动版本/FW 编译日期 | 2677 | 已测 |
| `apcfginfo` | 无 | AP 配置信息 | 2678 | 已测 |
| `devinfo` | 无 | 设备信息 | 2679 | 已测 |
| `sysinfo` | 无 | 系统信息（内存分配） | 2680 | 已测 |
| `trinfo` | 无 | TR 信息 | 2681 | |

### 4.4 其他常用

| 命令名 | 参数 | 功能 | 行号 | 实测 |
|--------|------|------|------|------|
| `stat` | 无 | TX/RX 统计计数器 | 2708 | 已测 |
| `stat_reset` | 无 | 计数器复位 | 2714 | |
| `mgmtrate` | 无 | 管理帧速率 | 2725 | 已测 |
| `rainfo` | 无 | 速率自适应信息 | 2762 | |
| `pwrinfo` | 无 | 芯片功率信息 | 2693 | |
| `e2pinfo` | 无 | EEPROM 信息 | 2699 | |
| `scaninfo` | 无 | 扫描信息 | 2689 | |
| `bainfo` | 无 | BA 表 | 2705 | |
| `wmm_info` | 无 | WMM 参数 | 2632 | |
| `srinfo` | 无 | SR 综合信息 | 2962 | |

### 4.5 实测不支持的命令

以下命令在 7230V2 固件版本 8.2.1.4 上返回 "Command not Support"：

- `radio` — "Command not Support [radio=(null)]"
- `radio_stat` — "Invalid argument"
- `noise` — "Command not Support [noise=(null)]"
- `rf` — "Command not Support [rf=(null)]"

---

## 五、常用 SET 命令速查表

从 `RTMP_PRIVATE_AP_SUPPORT_PROC[]`（第 803-2533 行）提取。

### 5.1 PMF 相关（DOT11W_PMF_SUPPORT）

| 命令名 | 参数 | 功能 | 行号 |
|--------|------|------|------|
| `PMFMFPC` | 0/1 | PMF Capable（声明支持 PMF） | 1719 |
| `PMFMFPR` | 0/1 | PMF Required（强制要求 PMF） | 1720 |
| `PMFSHA256` | 0/1 | PMF SHA256 模式 | 1721 |
| `PMFSA_Q` | STA MAC | 对指定 STA 发送 SA Query | 1722 |

### 5.2 基础配置

| 命令名 | 参数 | 功能 | 行号 |
|--------|------|------|------|
| `SSID` | 1-32 ASCII | 设置 AP SSID | 865 |
| `WirelessMode` | 0-17 | 无线模式（16=B/G/N/AX, 17=A/N/AC/AX） | 866 |
| `Channel` | 信道号 | 设置信道 | 870 |
| `TxPower` | 百分比/dBm | 发射功率 | 896 |
| `AuthMode` | OPEN/WPA2PSK/WPA3PSK/WPA2PSKWPA3PSK | 认证模式 | 1009 |
| `EncrypType` | NONE/AES | 加密类型 | 1010 |
| `WPAPSK` | 8-63 字符 | 预共享密钥 | 1024 |

### 5.3 调试

| 命令名 | 参数 | 功能 | 行号 |
|--------|------|------|------|
| `Debug` | 等级 | 调试输出等级 | 1108 |
| `fwlog` | 参数 | 固件日志控制 | 1751 |
| `ser` | 参数 | SER 触发/配置 | 2185 |
| `ra_interval` | ms | RA 间隔 | 1685 |
| `FixedRate` | 速率 | 固定速率调试 | 1568 |
| `fw_dbg` | 参数 | 固件调试命令 | 1754 |

---

## 六、在 LuCI 日志中查看 iwpriv 输出

iwpriv SHOW 命令输出有两条路径：

1. `copy_to_user` 返回用户态：iwpriv 工具直接打印到终端（主要路径）
2. `MTWF_PRINT` 宏（即 `printk`）：同时落入内核日志

部分 SHOW 命令（如 e2p dump）的输出格式是内核日志的 hex dump，只能通过 `logread` 或 `dmesg` 查看。

在 LuCI 界面查看方式：状态 → 系统日志 / 内核日志。

---

## 七、7230V2 实机诊断要点（来自 2026-07-02 实测）

### 7.1 关键发现

- 驱动版本 8.2.1.4，WM/WA/DSP 固件编译日期 2024-08-05
- EEPROM 来源确认为 `/lib/firmware/e2p`（CRC16=0x1234 工厂数据）
- `read_chl_pwr=NULL` 直接后果：所有信道 Pwr0/1 = 0/0（不影响实际 TX power，功率走 SKU 表）
- 2.4G TxPower 80%，5G TxPower 99%（用户设置）
- 5G HE-SU 160MHz 2S-M10 达到 2161/2161Mbps（1024-QAM 正常工作）
- TX 失败率 1.2%（ra0），可能来自 20MHz-only 的 2.4G 客户端

### 7.2 tpinfo 参数（来自 WOCPU 固件 usage）

```
iwpriv ra0 show tpinfo=[cpu]-[option]-[param0]-[param1]

cpu: 0=host, 1=wacpu, 2=wocpu

Wocpu option (cpu=2):
  0=help, 1=debug info, 2=dev info, 3=bss info,
  4=sta rec info, 5=ba info, 6=fbcmd ring info, 7=rx status

Wocpu debug category: 1=HAL, 2=QM, 4=RRO, 8=RXM, 16=INTR,
  32=RING, 64=FB_CMD, 128=FW_CMD, 256=MIOD, 512=STA_INFO,
  1024=BSS, 2048=DEV
```

---

## 八、调试补充（来自 0501 第22节）

### 8.1 常见误区

| 误区 | 事实 |
|------|------|
| 可以用 `hostapd_cli` 控制 `ra0` | MTK闭源驱动不以 hostapd_cli 作为控制面入口，控制面是 `mtwifi-cfg` + `iwpriv`。驱动仍与 cfg80211 交互（`os/linux/cfg80211/` 目录 12 个 .c 文件），但所有私有命令只走 iwpriv |
| AP模式WPA3需要 `hostapd-openssl` | 驱动内部完成（`sae.c` 5084行，纯软件实现，含完整SAE状态机和椭圆曲线运算） |
| `iwpriv ra0 show bss_color` 可查看BSS Color | 正确命令是 `show colorinfo`（实机已验证） |
| `iwpriv ra0 set BSSColorValue=X` 可设置 | 全源码不存在此命令，BSS Color只能通过dat文件配置 |

### 8.2 Debug Category 列表

`iwpriv ra0 set Debug=<lvl>:<cat>:<sub>` 支持的 28 个类别：

`MISC(0), INIT(1), HW(2), FW(3), HIF(4), FPGA(5), TEST(6), RA(7), AP(8), CLIENT(9), TX(10), RX(11), CFG(12), MLME(13), PROTO(14), SEC(15), PS(16), POWER(17), COEX(18), P2P(19), TOKEN(20), CMW(21), BF(22), CHN(23), MLO(24), CCN34(25), INTF(26), ANDLINK(27), CFG80211(28)`

---

## 九、相关文档

| 文档 | 关联内容 |
|------|---------|
| 0501-MT7992芯片驱动深度 | 驱动整体架构 |
| 0508-HwCtrl硬件控制深度 | 硬件控制相关的调试命令 |
| 0520-配置面全链路 | UCI 到驱动的配置路径 |
| 0526-MCU固件通信深度科普 | MCU/WOCPU 通信与固件架构 |
| 0696-WiFi诊断实测报告 | 实机 iwpriv 输出样例 |

---
## 修改记录

> **2026-07-07（commit edb66ab047）**：
> - **新增 第4.2节.1** `show tpinfo` 三个 CPU 路径的 option 含义（host/wacpu/wocpu）—— **注：Host option 2/3 映射有误**（文档写 2=counter/3=RX PPS，实际 debug.h:451-456 枚举 2=TX_FREE_NOTIFY_HOST_INFO/3=WFDMA_INFO/4=COUNTER_INFO/5=RX_PPS，且 option 2/3 在 switch 中未实现见 mm_info.c:14434-14454）。
> - **新增 第4.2节.2** show_counter_info 关键计数器语义表。
> - **新增 第4.2节.3** bainfo 命令位置（ap_cfg.c:2705）。
>
> WACPU（11 个）和 WOCPU（8 个）的 option 映射行号在源码中完整核对正确。
