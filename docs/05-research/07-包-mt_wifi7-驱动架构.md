# MTK mt_wifi7 闭源驱动架构研究记录

> **研究时间**：2026-06-13 ~ 2026-06-27
> **研究分支**：`tmp/v9.2-work`（HEAD: 3a2b18c7a6）
> **研究目标**：系统梳理 TL-7DR7230 v2 上 MTK 闭源 WiFi7 栈（`mt_wifi7` + `warp` + `mtwifi-cfg`）的组成、芯片层、OS适配、硬件控制、协议栈、Feature子系统、加密实现、内核兼容性和调试接口，为后续排障和包选择提供依据。

> **版本：V2（2026-06-30 重组）** — 按仓库代码路径重新分块，合并 `tmp/ai-sessions/` 精读/深读笔记。上一版本：V1（原 03-14 旧编号文档）。
---

## 1. 驱动全景

### 1.1 组件清单

| 组件 | 仓库路径 | 说明 |
|------|---------|------|
| 闭源 AP 驱动 | `package/mtk/drivers/mt_wifi7/` | 主驱动模块（`mt_wifi.ko`），约 250K+ 行 |
| GPL 兼容层 | `package/mtk/drivers/mt_wifi_cmn/` | 提供 `mt_ktime_get` 等 GPL 符号包装 |
| WED/WOCPU 卸载驱动 | `package/mtk/drivers/warp/` | WED 硬件加速、WOCPU 固件加载（`mtk_warp.ko`） |
| UCI ↔ 驱动配置转换 | `package/mtk/applications/mtwifi-cfg/` | Lua 程序，netifd → dat 配置下发 |
| LuCI 无线页面 | `package/mtk/applications/luci-app-mtwifi-cfg/` | Web UI |
| e2p 提取与补丁 | `target/linux/mediatek/filogic_a73/base-files/` | `85_wifi_e2p` (preinit) + `10-mt7992-e2p` (hotplug) |

### 1.2 Makefile 关键信息

`package/mtk/drivers/mt_wifi7/Makefile`：

- `PKG_KCONFIG` 列表：`WIRELESS_EXT`、`WEXT_SPY`、`WEXT_PRIV`、`CFG80211_SUPPORT`、`WPA3_SUPPORT`、`OWE_SUPPORT` 等
- `KernelPackage/mt_wifi7` 依赖：
  ```makefile
  DEPENDS:=... +MTK_WIFI7_CFG80211_SUPPORT:kmod-cfg80211 +kmod-mt_wifi_cmn
  ```
- 当 `CONFIG_MTK_WIFI7_CFG80211_SUPPORT=y` 时：加入 mac80211-backport 头路径，定义 `-DNO_MTK_WEXT_PRIV`（禁用 iwpriv）
- 当 `CONFIG_MTK_WIFI7_FAST_NAT_SUPPORT=y` 且 `CONFIG_MTK_WIFI7_WHNAT_SUPPORT=m` 时：依赖 `kmod-mediatek_hnat`
- 安装阶段将多个 fallback EEPROM BIN 安装到 `/lib/firmware/`：
  - `MT7992_EEPROM.bin`
  - `MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin`
  - `MT7992_MT7978_MT7979_EEPROM_BE6500_iPAiLNA.bin`

### 1.3 config.in 配置开关

- `MTK_WIFI7_BASIC_FUNC` 默认选中 `WIRELESS_EXT`、`WEXT_SPY`、`WEXT_PRIV`
- `MTK_WIFI7_CFG80211_SUPPORT` 默认 `n`，且 `HOSTAPD_MBSS_SUPPORT`、`APCLI_SUPPLICANT_SUPPORT`、`WDS_STA_SUPPORT` 等依赖它
- `MTK_WIFI7_WPA3_SUPPORT` 和 `MTK_WIFI7_OWE_SUPPORT` 默认 `n`，当前 `.config` 中已显式启用

当前 `.config` 确认：

```
# CONFIG_MTK_WIFI7_CFG80211_SUPPORT is not set
CONFIG_MTK_WIFI7_DOT11_BE_SUPPORT=y
CONFIG_MTK_WIFI7_FAST_NAT_SUPPORT=y
CONFIG_MTK_WIFI7_OWE_SUPPORT=y
CONFIG_MTK_WIFI7_UNIFIED_COMMAND=y
CONFIG_MTK_WIFI7_WHNAT_SUPPORT=m
CONFIG_MTK_WIFI7_WPA3_SUPPORT=y
```

### 1.4 接口概述：WEXT vs cfg80211

当前构建（`CFG80211_SUPPORT=n`）：

- **控制面**：`mtwifi-cfg`（Lua 用户态）→ dat 文件 → `iwpriv`（WEXT private ioctl）→ 驱动
- **iwpriv 完全可用**：`ap_ioctl.c` 注册 14 个顶层 ioctl，`set` 约 1181 个命令、`show` 约 330 个命令
- **不使用 hostapd**：AP 模式 WPA3/OWE 加密在驱动内完成，无需 `hostapd-openssl`
- **mt_wifi_cmn → mt_wifi7 → mt_hwifi 分层依赖**：三个包不是互斥的，而是三层依赖关系：
  - `mt_wifi_cmn`（AutoLoad 60）：最底层共享层，420 行 C 代码，通过 `mt_` 前缀包装内核 API（RCU、时间、debugfs、IDR、AEAD crypto 等），解决跨模块符号依赖和内核版本兼容
  - `mt_wifi7`（AutoLoad 61）：核心 WiFi 驱动，编译 `mt_wifi_ap/` 目录产出 `mt_wifi.ko`，依赖 `mt_wifi_cmn`
  - `mt_hwifi`（AutoLoad 62）：HW 抽象层，编译 `wlan_hwifi/` 目录产出 `mtk_hwifi.ko` + 各芯片独立 .ko（如 `mt7992.ko`），依赖 `mt_wifi7` + `mt_wifi_cmn`
  - 两个包的 `src/` 目录结构完全相同，但 Makefile 编译不同子目录；它们共存而非互斥

若启用 `CFG80211_SUPPORT=y`：

- `-DNO_MTK_WEXT_PRIV` 使 `ap_priv_tab[]` 整体不编译，iwpriv 完全不可用
- 源码有 3 处 WARNING 打印："iwpriv/ioctl will be phase out after 2022/4/E"（但仅 cfg80211 模式下编译）
- 会切换整个控制面，与 `mtwifi-cfg` + LuCI 不兼容

### 1.5 mtwifi-cfg 核心流程

`mtwifi_cfg_setup()`：
1. 读取 JSON 配置（来自 netifd）
2. 通过 `l1dat_parser` 定位 `.dat` 文件
3. 根据 `band` 和 `htmode` 计算 `WirelessMode`、`HT_BW`、`VHT_BW`
4. 根据加密配置查 `enc2dat` 表得到 `AuthMode` / `EncrypType`
5. 自动设置 PMF 参数（`PMFMFPC` / `PMFMFPR` / `PMFSHA256`）
6. 写入 `.dat` 后 down/up VIF；若触及 `reinstall_cfgs` 则 rmmod/modprobe 重新加载驱动

加密映射（`mtwifi_defs.lua` 中 `enc2dat` 表）：

| UCI 加密 | 驱动 AuthMode/EncrypType |
|---------|------------------------|
| `psk2` | `WPA2PSK,AES` |
| `sae` | `WPA3PSK,AES` |
| `sae-mixed` | `WPA2PSKWPA3PSK,AES` |
| `owe` | `OWE,AES` |
| `sae+gcmp256` | `WPA3PSK,GCMP256` |

模块加载顺序（`mtwifi_reinstall()`）：

```lua
os.execute("rmmod mtk_warp_proxy")
os.execute("rmmod mtk_warp")
os.execute("rmmod mt_wifi")
-- wait_for_module_unloaded("mt_wifi")
os.execute("modprobe mt_wifi")
os.execute("modprobe mtk_warp")
os.execute("modprobe mtk_warp_proxy")
```

---

## 2. 芯片层（mt7992）

### 2.1 文件结构

| 文件 | 大小 | 用途 |
|------|------|------|
| `chip/mt7992/mt7992.c` | 466 KB (13528 行) | 芯片主代码：chip_op/arch_op 注册、SKU、calibration、TXBF、MuRumo、RX 路径 |
| `chip/mt7992/mt7992_dbg.c` | 209 KB | 芯片调试接口 |
| `chip/mt7992/mt7992_ser.c` | 16 KB (536 行) | System Error Recovery（L0.0/L0.5/L1.0/L10.0） |
| `include/chip/mt7992.h` | 326 行 | 芯片头文件 |
| `chip/mac_mt/` | — | 芯片共享 BMAC/FMAC 层 |
| `chip/mcu/` | — | 芯片共享 MCU 层（Andes 命令核心） |

### 2.2 SKU 硬编码（v8.1）

`mt7992_get_sku_decision()` 硬编码：

```c
/* rz: v8.1 | SKU hardcoded BE7200 | TL-7DR7230 v2 | CRITICAL
 * reason: strap 寄存器读取不稳定，导致 BE6500/BE7200 双值
 * protect: merge=ours
 */
static UINT32 mt7992_get_sku_decision(RTMP_ADAPTER *ad)
{
    return MT7992_SKU_BE7200_MT7975_MT7979;  // 0x1
}
```

SKU 类型定义：

| SKU ID | 值 | 组合 |
|--------|---|------|
| `MT7992_SKU_BE7200_MT7975_MT7979` | 0x1 | BE7200, MT7975+MT7979, iPAiLNA |
| `MT7992_SKU_BE6500_MT7978_MT7979` | 0x2 | BE6500, MT7978+MT7979 |
| `MT7992_SKU_BE7200_MT7976G_MT7977` | 0x4 | BE7200, MT7976G+MT7977 |
| `MT7992_SKU_BE7200_MT7975_MT7977` | 0x5 | BE7200, MT7975+MT7977 |
| `MT7992_SKU_BE5040_MT7976C` | 0x6 | BE5040, MT7976C |
| `MT7992_SKU_BE5040_MT7976DA` | 0x8 | BE5040, MT7976DA |

SKU 硬编码的影响：

| 模块 | 固定结果 |
|------|----------|
| 默认 EEPROM 文件 | `MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin` |
| DFS `BW80DedicatedZW` | 固定为 TRUE（160 MHz DFS Zero-Wait 使用 80 MHz 专用通道 ch 52） |
| TX power / EEPROM size | 使用 `sizeof(MT7992_E2PImage_iPAiLNA)` |
| iCal merge | 固定使用 `adie_def_7975` + `adie_def_7979` |
| Cal-Free IC 检查 | 仅检查 MT7975 + MT7979 的 ADIE efuse 有效性 |

**已确认无 strap 残留代码**：搜索 `MT7992_CBTOP_GPIO_ADIE_STRAP_ADDR` 仅出现在注释中。

### 2.3 芯片能力声明

`mt7992_chipCap_init()` 关键能力设置：

| 字段 | 值 | 说明 |
|------|-----|------|
| `asic_caps` | PMF_ENC\|MCS_LUT\|CT\|HW_DAMSDU\|MCU_OFFLOAD\|DBDC\|SEPARATE_DBDC\|TWO_PCIE\|TXCMD\|FW_RESTART_POLLING\|ADV_SECURITY\|HW_ADMISSION_CTRL\|WHNAT |
| `phy_caps` | 24G\|5G\|6G\|HT\|VHT\|HE\|TXBF\|LDPC\|BW40\|BW80\|BW160C\|BW160NC\|DL_MUMIMO\|UL_MUMIMO\|HE_DL_MUOFDMA\|HE_UL_MUOFDMA\|HE_ER_SU |
| `EHT` | `fPHY_CAP_EHT \| fPHY_CAP_BW320` |
| `need_load_fw` | `BIT(WM_CPU) \| BIT(WA_CPU)` |
| `fw_format` | `FW_FORMAT_V3` |
| `uni_cmd_support` | `TRUE` |
| `MCUType` | `ANDES \| CR4` |
| `hif_type` | `HIF_MT` |
| `rx_hw_hdr_len` | 0x60 |
| `tx_ring_size` | 1024 |
| `tkn_info.token_tx_cnt` | 8192 |
| `tkn_info.hw_tx_token_cnt` | 7168 |
| `tkn_info.token_rx_cnt` | 7168 |
| `pfmu_num_max` | 84（TXBF profile 最大数） |
| `APPSMode` | `APPS_MODE2`（高级省电模式 2） |

### 2.4 BBPInit——未完成的 stub

`BBPInit()`（mt7992.c:1110-1156）只打印 debug 信息，不写入任何硬件寄存器。第 1155 行有 `"todo"` 注释。在 DBDC 模式下仅设置内存变量 `band_vld[1]=TRUE, band[1]=BAND_5G, cent_ch[1]=36`，但**不写入硬件**。MAC CR 初始化（`init_mac_cr()`）同样是空函数。MAC/BBP 的实际初始化由 WM/WA 固件完成，驱动仅负责发送 MCU 命令。

### 2.5 WED/RSSI TODO

- **WED 集成**：通过 `hdev_ops` 回调 `set_wed_rmvl_per_sta` / `set_wed_pn_check` 支持
- **WARP512 支持**：`pAd->Warp512Support` 标志影响 WCID 匹配类型（`WCID_MATCH_SHIFT` vs `WCID_MATCH_NORMAL`）
- **RSSI 获取**：`mt7992_rssi_get()` 通过 WCID 获取 RSSI

### 2.6 三个空函数与 module_param 死代码

| 函数 | 行号 | 说明 |
|------|------|------|
| `init_mac_cr()` | mt7992.c:1105-1108 | 仅一行 debug print |
| `hif_ctrl_init()` | mt7992.c:13474 | HIF 控制寄存器初始化不在此实现 |
| `chipOp_post_init()` | mt7992.c:13470 | 无任何操作 |

`module_param mac`（rt_main_dev.c:36）：声明但从未被使用。MAC 地址完全来自 dat 文件→profile→RtmpOSNetDevAttach 管道。

---

## 3. OS 适配层

### 3.1 文件结构

| 文件 | 大小 | 用途 |
|------|------|------|
| `os/linux/rt_main_dev.c` | 28 KB | net_device 注册/注销、open/close、TX 入口、ioctl 分发 |
| `os/linux/pci_main_dev.c` | 18 KB | PCI 驱动注册、probe/remove、模块加载/卸载 |
| `os/linux/rt_linux.c` | 103 KB | OS 适配主体：timer、内存、netdev ops、tasklet、文件 I/O |
| `os/linux/mt_data.c` | 39 KB | 数据路径：monitor 模式、RTMPSendPackets、ioctl prepare |
| `os/linux/rt_profile.c` | 25 KB | L1/L2 profile 配置解析 |
| `os/linux/rt_proc.c` | 18 KB | procfs 接口（CSI 数据） |
| `os/linux/rt_pci_rbus.c` | 4 KB | 中断处理入口（rt2860_interrupt） |
| `os/linux/rt_rbus_pci_util.c` | 11 KB | DMA 操作、寄存器 I/O、PCI 配置空间访问 |
| `os/linux/mt_linux.c` | 10 KB | 内核 API 封装层（debugfs、workqueue、crypto AEAD、firmware request） |
| `os/linux/ap_ioctl.c` | 34 KB | AP 模式 ioctl/iwpriv 命令分发 |
| `os/linux/cfg80211/` | 1.1 MB (11 文件) | cfg80211 实现 |

### 3.2 PCI 驱动注册与 probe

```
module_init(rt_pci_init_module)
  → pci_register_driver(&rt_pci_driver)
    probe: rt_pci_probe
      → mt_pci_dev_set()       # pci_enable_device, set_dma_mask(32-bit), ioremap
      → RTMPAllocAdapterBlock() # 调用 mt7992_init_default() 设置 chip_cap
      → RtmpPhyNetDevInit()     # 创建 net_device, 设置 ndo_ops
      → RtmpOSNetDevAttach()    # 注册 net_device
```

### 3.3 net_device open/close

**Open（`mt_wifi_open`）**：
1. 固件加载（WM + WA + ROM patch）
2. EEPROM/eFuse 读取
3. MCU 初始化
4. HIF 初始化（PCI DMA ring）
5. `mt7992_init(pAd)` — 芯片初始化
6. MBSS 虚拟接口创建
7. `RTMPDrvOpen()` — 注册中断、启动 tasklet

**Close（`mt_wifi_close`）**：
1. `RTMPDrvClose()` — 注销中断、停止 tasklet
2. `deinit_wifi_md_coex()`

### 3.4 ioctl/iwpriv 分发

ioctl 入口 `rt28xx_ioctl()` → `wdev_ops->ioctl` → AP 模式分发到 `ap_ioctl.c`。

`ap_ioctl.c` 注册表：
- `ap_priv_tab[]`（第 526-607 行）：14 个顶层 ioctl
- `RTMP_PRIVATE_AP_SUPPORT_PROC[]`（约 1181 个 set 命令）
- `RTMP_PRIVATE_AP_SHOW_SUPPORT_PROC[]`（约 330 个 show 命令）

### 3.5 procfs/debugfs

| 路径 | 来源 | 用途 |
|------|------|------|
| `/proc/net/wlan/csi_data` | `rt_proc.c` | CSI 数据 |
| `/proc/net/wlan/csi_debug` | `rt_proc.c` | CSI debug |
| `/proc/whnat_ctrl/whnat*/wed` | `woe_proc.c`（WARP） | WED ring/token/BM |
| `/proc/whnat_ctrl/whnat*/ctrl` | WARP | HW_TX_EN / CR_MIRROR |
| `/proc/whnat_ctrl/whnat*/cr` | WARP | 直接读写 CR |
| `/proc/whnat_ctrl/whnat*/stat` | WARP | 状态/SER |
| `/proc/mtkhnat/mib` | HNAT | PPE 命中/未命中 |
| `/proc/mtkhnat/foe_dump` | HNAT | 流表 entry |

### 3.6 模块加载顺序

autoload 编号决定实际顺序：
- `mt_wifi` = 61
- `mtk_warp` = 60
- `mediatek_hnat` 由 target 决定

### 3.7 DMA 描述符

- `RtmpAllocDescBuf()`：使用 `dma_zalloc_coherent()` 分配一致性 DMA 内存
- `linux_pci_map_single()`：TX mgmt packets (sd_idx=0)、data packets (sd_idx=1)
- Token-based TX：`token_tx_cnt = 8192`，Cut-Through 模式，`low_water_mark = 5`
- PCI 寄存器 I/O：`writel/readl`，支持 L1/L2 两级地址重映射

---

## 4. 硬件控制层（hw_ctrl）

### 4.1 文件结构

hw_ctrl 目录共 41,426 行，核心文件：

| 文件 | 行数 | 职责 |
|------|------|------|
| `sr_cmd.c` | 13,376 | Spatial Reuse 命令处理 |
| `cmm_asic.c` | 4,267 | ASIC 抽象层 |
| `hwifi_main.c` | 2,745 | hwifi 主入口（MAC 层适配） |
| `hdev_ctrl.c` | 2,507 | 硬件设备控制器 |
| `hw_ctrl.c` | 2,433 | 硬件控制命令处理器 |
| `cmm_asic_mt_fw.c` | 2,209 | 通过固件命令实现 ASIC 操作 |
| `eeprom.c` | 1,924 | EEPROM 读取与参数解析 |
| `ee_efuse.c` | 1,369 | eFuse 读写 |
| `hw_ctrl_cmd.c` | 1,500 | 命令 API 封装 |
| `physical_device.c` | 1,284 | 物理设备管理 |

子目录：`ser_mngr/`（SER 管理器，959 行）、`phy/`（PHY）、`phy/rate_ctrl/`、`phy/txpwr/`

### 4.2 命令下发机制（HOST2N9 → N9 固件）

使用**命令队列 + 专用线程**的异步执行模型：

```
调用者 → HwCtrlEnqueueCmd() → HwCtrlQ (链表) → HwCtrlTask (内核线程)
       → HwCtrlCmdHandler() → HwCtrlValidCmd() → Handler()
```

关键数据结构：
- `HW_CTRL_TXD`：命令描述符（CmdType、CmdId、buffer、NeedWait、RspBuffer）
- `HwCmdQElmt`：队列元素，`os_kref` 引用计数，支持 `NeedWait` 同步等待
- `HwCmdTable[]`：全局分发表，按 `HWCMD_TYPE_*` → `HWCMD_ID_*` 查找 handler

命令类型（10 类）：RADIO、SECURITY、PERIPHERAL、HT_CAP、PS、WIFISYS、WMM、PROTECT、WA、WA_MCAST

同步等待机制：默认超时 `HWCTRL_CMD_TIMEOUT`，WIFISYS 操作 3000ms，WF_RESET 期间 LINKDOWN 延至 20s

线程调度：`HwCtrlTask_<device_idx>`，每 16 条命令主动 `OS_SCHEDULE()` 避免 RCU stall

### 4.3 v1 vs v2 ops 差异

MT7992 使用 `HWCTRL_OP_TYPE_V2`：

| 差异 | V1 | V2 |
|------|----|----|
| 操作锁 | 无 | `wifi_sys_op_unlock()` 防止并发 |
| BMC StaRec | 单路 | 双路（WlanIdx + WlanIdx2） |
| 6G 支持 | 无 | 6G iob RA 初始化 |
| wifi_cert 模式 | 无 | connt_act 时直接 StaRecUpdate |
| TxBurst 控制 | 简单 | 检查同 PhyMode 活跃 AP 数 |
| RA 更新顺序 | COMMON→FEATURE | FEATURE→COMMON |

### 4.4 硬件初始化序列

```
power on → physical_device_add_main_device()
  → physical_device_init_device()  # wifi_sys_init, chip_cap_init, qm_init, profile
  → wf_reset_init()                # WF Reset 线程

接口启动 (hwifi_start)
  → HwCmdThreadInit()              # 启动命令线程
  → mac_dev->ops->start()          # MAC 硬件启动 + FW 加载
  → HWCtrlOpsReg()                 # V2 ops 注册
  → WfMacInit()：
      AsicDMASchedulerInit() → mac_init() → asic_init_wtbl()
      → AsicRxHeaderTransCtl() → AsicAutoBATrigger()
      → uni_cmd_set_nic_cap_query() → chip_init_hw_ring_setting()
  → WfEPROMSysInit()               # EEPROM/Efuse: MAC, RSSI, TX power, Pre-Cal
  → hwifi_init_radio()             # Radio 状态初始化
  → RTMPSetSkuParam()              # SKU 功率参数
  → WfPhyInit()                    # BBP 初始化
  → physical_device_proc_handle_init()  # PD 线程/工作队列
```

### 4.5 SER 恢复机制

#### 编译开关

| 宏 | 状态 | 说明 |
|----|------|------|
| `ERR_RECOVERY` | 启用 | 主 SER 恢复路径（config.mk L11 硬编码 y） |
| `MTK_FE_RESET_RECOVER` | 启用 | 以太网前端 hang 联动恢复 |
| `WF_RESET_SUPPORT` | **关闭** | 心跳看门狗路径不编译 |

#### SER 级别

| 级别 | 值 | 说明 | 处理函数 |
|------|-----|------|---------|
| LV0.0 | 0 | 仅打印日志 | `mt7992_ser_0_0_v1` |
| LV0.5 | 5 | WF 子系统重置 | `mt7992_ser_0_5_v1` → `wf_reset_func()` |
| LV1.0 | 10 | 完整 PDMA0 停止-重置-恢复 | `mt7992_ser_1_0_v1` |
| FE_RESET | 50 | 以太网前端 reset | `mt7992_fe_reset` |
| FE_WDMA_RESET | 51 | WDMA 重置 | `mt7992_fe_wdma_reset` |
| LV10.0 | 100 | ETH handler 恢复 | `mt7992_ser_10_0_v1` |

#### 触发条件

主触发源：MCU 固件检测到硬件错误后通过 `mtk_rx_ser_event()` 事件：

| Bit | 宏 | 含义 |
|-----|-----|------|
| 24 | `ERROR_DETECT_LMAC_ERROR` | LMAC 硬件错误 |
| 25 | `ERROR_DETECT_PSE_ERROR` | PSE 错误 |
| 26 | `ERROR_DETECT_PLE_ERROR` | PLE 错误 |
| 27 | `ERROR_DETECT_PDMA_ERROR` | PDMA 错误 |
| 28 | `ERROR_DETECT_PCIE_ERROR` | PCIe 总线错误 |

附加触发：以太网前端 hang 通过 `mtk_fe_event()` notifier 触发

#### LV1.0 恢复状态机（7 状态 + T0~T7 时间戳）

```
STOP_IDLE → STOP_IDLE_DONE → STOP_PDMA0 → RESET_PDMA0 → WAIT_N9_NORMAL → STOP_IDLE
```

- 5 秒超时看门狗（`SER_LV_1_0_TIMEOUT = 5000ms`）
- 恢复完成：对全部 STA 发送 BAR 刷新 BlockAck，更新所有 AP Beacon
- SER 期间 `IsStopingPdma()` 返回 TRUE，所有 MCU 命令被拒绝

#### SER 与 WARP/WED 联动

- WED 集成（`hdev_ctrl.c`）：`hc_set_wed_rmvl_per_sta()`、`hc_set_wed_pn_check()`
- FE Reset 联动（`hw_ctrl_basic.c:337`）：通过 `register_netdevice_notifier()` 注册，FE 重置时先停止 WiFi 流量
- WARP WED SER 线程（`warp_ser.c:277`）：每 100ms 检测，触发条件包括 `wpdma_idle_cnt`、`tx_dma_err_cnt`、`wdma_err_cnt`、`tx_bm_err_cnt` 超阈值。默认只 dump 不自动恢复

#### 调试接口

| 命令 | 功能 |
|------|------|
| `iwpriv ra0 show ser` | dump SER 状态 + CR + 时间日志 + N9 心跳值 |
| `iwpriv ra0 show serinfo` | dump SER 状态 + CR + 时间日志 |
| `iwpriv ra0 set ser=X` | 手动触发 SER |

---

## 5. 协议层（802.11ax/be）

### 5.1 文件结构

```
protocol/
├── be_basic.c / config_basic.c / mgmt_phy.c / protection.c   # 顶层
├── be/      — 802.11be (WiFi 7): be_eht.c, config_eht.c (1101行), mgmt_eht.c (2677行)
├── ax/      — 802.11ax (WiFi 6): be_he.c, bss_color.c (1115行), bss_ops.c (1928行), config_he.c, mgmt_he.c
├── ac/      — 802.11ac (WiFi 5): be_vht.c, config_vht.c, mgmt_vht.c (2185行)
└── leagcy/  — 802.11a/b/g/n: be_ht.c, config_ht.c, mgmt_ht.c (1591行)
```

三层架构模式：`config_*.c`（配置存储）→ `be_*.c`（操作层）→ `mgmt_*.c`（IE 构建/解析）

### 5.2 PhyMode / WirelessMode 枚举

| 值 | 枚举名 | 含义 |
|----|--------|------|
| 0 | PHY_11BG_MIXED | B/G 混合 |
| 6 | PHY_11N_2_4G | N 2.4G |
| 11 | PHY_11N_5G | N 5G |
| 12-15 | PHY_11VHT_* | AC 系列 |
| 16 | PHY_11AX_24G | AX 2.4G |
| 17 | PHY_11AX_5G | AX 5G |
| 22 | PHY_11BE_24G | BE 2.4G |
| 23 | PHY_11BE_5G | BE 5G |
| 24 | PHY_11BE_6G | BE 6G |

MT7992 默认：2.4G=22，5G=23。

### 5.3 EHT 能力

**EHT_ApBw**（带宽枚举）：

| 值 | 含义 |
|----|------|
| 0 | 20 MHz |
| 1 | 20/40 MHz（2.4G 默认） |
| 2 | 80 MHz |
| 3 | 160 MHz（5G 默认） |
| 4 | 320 MHz（仅 6G） |

**320MHz 限制**：
- 非 6GHz 模式降级为 160MHz
- 6GHz 信道布局：6 组 320MHz（中心频率 31/63/95/127/159/191）
- 非法值（≥5）回退为 20/40 MHz

**EHT PHY Cap 构建**：320MHz 6G、MU Beamformer（≤80/160/320MHz）、Non-OFDMA UL MU-MIMO、4096-QAM、MCS-15 in MRU、Codebook（4×2/7×5/NG16）

### 5.4 HE IE 构造

- **HE Capability IE**：`build_he_mac_cap()` + `build_he_phy_cap()` → MAC cap（TWT/BTWT/BSR/OM Control） + PHY cap（MU Beamformer/Sounding Dims/DCM/Full BW UL MU-MIMO）
- **HE Operation IE**：`build_he_op_params()` → BSS Color、TXOP Duration RTS Threshold、TWT Required
- **BSS Color Change Announcement**：BPCC 锁保护，中断上下文失败时延迟到 workqueue
- **Broadcast TWT IE**：`build_btwt_ie()`，支持 restricted TWT（EHT 扩展）

### 5.5 MLO（Multi-Link Operation）

#### MLD 地址管理

`be_eht.c`：`wlan_operate_get/set_mld_addr()` 管理 MLD MAC 地址

#### MLO 全局配置（`config_eht.c`）

```c
ph_dev->mlo.mlo_config_op_set = FALSE;          // MLO 操作默认禁用
ph_dev->mlo.str_bitmap = DEFAULT_STR_BITMAP;     // 0x7 = 3 strands
ph_dev->mlo.sync_tx_enable = FALSE;
PD_MTK_MLO_V1_DISABLE(ph_dev);                   // MLO V1 默认禁用
```

#### Multi-Link IE 构建（`mgmt_eht.c`）

Beacon IE 顺序：Basic ML IE → Reconfig ML IE → EHT Cap → EHT Op → ML Traffic IE → AT2LM

#### EMLSR/EMLMR 参数

`emlsr_bitmap`、`emlsr_antnum`、`emlsr_trans_delay`、`emlmr_delay`、`nstr_bitmap`、`eml_omn_enable`——MLO 子特性完整框架

#### T2LM（TID-to-Link Mapping）

t2lm.c（4007 行）：AT2LM（AP 侧）和 non-T2LM（STA 侧）两条路径，合约管理、TSF 过期处理

### 5.6 协议选择/降级逻辑

**EHT 模式降级**（`eht_mode_adjust()`）：
1. 2.4GHz：PeerMaxBw 从 peer HE cap 获取（最大 40MHz）
2. 5GHz：PeerMaxBw = BW_160
3. 6GHz：PeerMaxBw = BW_160，peer 支持 `EHT_320M_6G` 时 AP 侧允许 BW_320，STA 侧仍 BW_160
4. `peer->MaxHTPhyMode.field.MODE = MODE_EHT`
5. 取 `min(PeerMaxBw, wlan_operate_get_eht_bw(wdev))`

**BW 层级关系**：320MHz (EHT 6G) > 160MHz > 80MHz > 40MHz > 20MHz

### 5.7 BSS Color

核心实现在 `protocol/ax/bss_color.c`（1115 行），不在 ap.c/bcn.c 中。

全路径：dat → `bss_color_profile_enable()` → `bss_color_init()` → `deliver_bss_color()` → `HW_UPDATE_BSSINFO` → 碰撞检测 → `trigger_timer_callback()` → `bss_color_acquire()` 换色 → `UpdateBeaconHandler_BPCC`

BSS Color 两种操作模式：
- `BSS_COLOR_OPMODE_BAND`：per-band 同步
- `BSS_COLOR_OPMODE_SINGLE`：per-device 独立

注意：`iwpriv ra0 set BSSColorValue=X` 不存在，只能通过 dat 或 `iwpriv ra0 show colorinfo` 查看。

### 5.8 BSS Color 底层表操作

`bcolor_ctrl.c`（177 行）：bitmap 占用表（32 个 slot，颜色值 1-63，6-bit），`bcolor_acquire_entry` 随机起点遍历，`bcolor_release_entry` 清除，`bcolor_entry_ageout` 老化。

### 5.9 注意点

- Legacy 目录名拼写为 `leagcy`（应为 `legacy`），全仓一致
- HE BW 从 HT+VHT BW 推导（`wlan_operate_get_he_bw()`），不独立设置
- `wlan_operate_get_frag_thld` 被 EXPORT_SYMBOL 导出
- EHT 5GHz 最大 160MHz，不支持 320MHz

---

## 6. Feature 子系统

### 6.1 TWT（Target Wake Time）

- **编译**：`DOT11_HE_AX` + `WIFI_TWT_SUPPORT`
- **dat 参数**：`TWTSupport`（0=禁用, 1=iTWT, 2=bTWT, 3=两者）、`TWTInfoFrame`
- **核心**：`twt_core.c`，`TWT_CTRL_T` 全局控制器，`twt_link[SCH_LINK_NUM]` 链表
- **MCU**：`HWCMD_ID_TWT_AGRT_UPDATE(61)`、`HWCMD_ID_TWT_AGRT_MGMT(62)`、`EXT_CMD_ID_TWT_AGRT_UPDATE(0x94)`
- **rTWT**（Restricted TWT，EHT 特性）：启用时自动补 bTWT 位

### 6.2 TXBF（发送波束成形）

- **编译**：`TXBF_SUPPORT`
- **dat 参数**：`ITxBfEn`、`ETxBfEnCond`、`BfSmthIntlBypass`、`ETxBfNoncompress`、`BfNDPARate`
- **MT7992 专门适配**：NDPA 速率默认 75（OFDM 6M），I-TxBF 超时 0xff，`MAX_IBF_NC=2`
- **MU-MIMO 依赖 TXBF**：BF 关闭时 DL MU-MIMO 应同时关闭

### 6.3 MU-MIMO / OFDMA

- **HE 层**：`mu_dl_ofdma` / `mu_ul_ofdma`、`mu_dl_mimo` / `mu_ul_mimo`（`config_he.c`）
- **EHT 层**：Per-Profile MU 控制（`pp_dl_ofdma`、`pp_ul_ofdma`、`pp_dl_mu_mimo`、`pp_ul_mu_mimo`）
- **16-strand MU-MIMO**：通过 Sound Dimension Number（≤80/160/320MHz 三级）、Partial BW DL MU-MIMO、Non-OFDMA UL MU-MIMO 支持

### 6.4 RED（丢弃管理）

- **编译**：`CFG_RED_SUPPORT`
- **子模式**：`CFG_RED_HOST_RED`（主机侧 bad node 检测）、`CFG_RED_RAAC_TAIL_DROP`（RAAC 尾部丢弃）、`CFG_RED_HW_ACM`（硬件 ACM）
- **与 VOW 耦合**：RED bad node 检测直接读取 `pAd->vow_cfg.en_bw_ctrl` 和 `en_airtime_fairness`
- **MCU offload**：由 `PD_GET_RED_MCU_OFFLOAD()` 运行时判断

### 6.5 VOW（Video over WiFi QoS）

- **编译**：`VOW_SUPPORT`
- **dat 参数**：20+ 个 `VOW_*` 参数，覆盖 ATC（Air Time Control）、ATF（Air Time Fairness）、BWCG（Bandwidth Control）、DWRR 调度
- **子特性**：`VOW_FEATURE_ATF`、`VOW_FEATURE_BWCTRL`、`VOW_FEATURE_BWCG`
- **MCU**：`EXT_CMD_ID_DRR_CTRL(0x36)`、`EXT_CMD_ID_BSSGROUP_CTRL(0x37)`、`EXT_CMD_ID_VOW_FEATURE_CTRL(0x38)`
- **默认**：ATC 禁用，ATF 使能

### 6.6 Band Steering（频段引导）

- **编译**：`BAND_STEERING`
- **dat 参数**：`BandSteering`、`BndStrgBssIdx`
- **核心**：通过 `BndStrgSendMsg()` 与用户态 daemon 通信，在 ProbeReq/AuthReq/AssocReq 阶段插入引导检查
- **心跳监控**：daemon 20 次心跳未变化后自动恢复

### 6.7 FT（Fast Transition / 802.11r）

- **编译**：`DOT11R_FT_SUPPORT`
- **dat 参数**：`Dot11rFtEnable`、`Dot11rFtRic`、`Dot11rFtOtd`、`FtMdId`
- **核心**：通过 IAPP KDP daemon 传递 R0KH/R1KH 安全块

### 6.8 FTM（Fine Timing Measurement / 802.11mc）

- **编译**：`FTM_SUPPORT`
- **核心**：创建 fake mac entry，支持 Multi-Carrier burst，测量期间切换信道

### 6.9 IGMP Snooping

- **编译**：`IGMP_SNOOP_SUPPORT`
- **dat 参数**：`IgmpSnEnable`
- **使用预分配成员池**：`FREE_MEMBER_POOL_SIZE`，避免频繁内存分配

### 6.10 MAP（Multi-AP）

- **编译**：`CONFIG_MAP_SUPPORT`，支持 R2/R3/R4/R5 版本
- **使能后改变多个子系统行为**：关闭 RCSA、禁用 ApCli、修改 UniCmd 逻辑

### 6.11 MLO Feature 子系统（下半部分）

#### MBSS 11v（多 BSS + 11v BSS Transition）
- **编译**：`DOT11V_MBSSID_SUPPORT`
- 多 BSS beacon 共享传输 BSS，`mbss_11v_set_if_addr_gen3()` 基于 LSB 位掩码生成非 TX BSSID

#### MBO / OCE
- 共享 `mbo.c` 文件（`MBO_SUPPORT || OCE_SUPPORT`），OUI `{0x50, 0x6f, 0x9a, 0x16}`
- MBO：AP 引导 STA 漫游，BTM 配合，Neighbor Report
- OCE：连接优化（RSSI 拒绝、FILS Discovery、Probe Suppression、Reduced Neighbor Report）

#### RRM（Radio Resource Measurement / 802.11k）
- **编译**：`DOT11K_RRM_SUPPORT`，dat: `RRMEnable`
- Quiet Period、Beacon Request/Report、Neighbor Report

#### WAPP（WiFi App 通知框架）
- **编译**：`WAPP_SUPPORT`，事件通知枢纽，被 MBO/RRM/MAP/WNM/T2LM 调用

#### HS R2（Hotspot 2.0 Release 2）
- 三个独立协议：GAS/ANQP（`CONFIG_DOT11U_INTERWORKING`）、Hotspot（`CONFIG_HOTSPOT`）、WNM/BTM/Proxy ARP（`CONFIG_DOT11V_WNM`）

#### WPS（Wi-Fi Protected Setup）
- **编译**：`WSC_INCLUDED` / `WSC_V2_SUPPORT`
- PBC/PIN 模式，WPS 完成后通过 `CMDTHREAD_AP_RESTART` 异步重启 AP

#### 省电（PS/UAPSD）
- `APPS_MODE2` 模式简化 AP 侧 PS 处理（PS-Poll 直接返回）

#### WHC（Event Notifier）
- **编译**：`WH_EVENT_NOTIFIER`，信道负载检测、STA 活动监控

#### MLR（MLD Level Registration）
- MediaTek 私有特性，V1/V2 两版本，通过 Vendor IE 协商

#### CoSR（Co-located Spatial Reuse）
- 空壳模块（15 行），功能尚未实现

### 6.12 Feature 汇总

| 特性 | 编译宏 | MT7992 兼容 | 对 AP 影响 |
|------|--------|-------------|-----------|
| TWT | `DOT11_HE_AX` + `WIFI_TWT_SUPPORT` | ✅ | STA 功耗管理 |
| TXBF | `TXBF_SUPPORT` | ✅ 专门适配 | 吞吐提升，MU-MIMO 前提 |
| RED | `CFG_RED_SUPPORT` | ✅ | 防止 buffer bloat |
| VOW | `VOW_SUPPORT` | ✅ | 空时公平，QoS 保障 |
| Band Steering | `BAND_STEERING` | ✅ | 频段负载均衡 |
| FT | `DOT11R_FT_SUPPORT` | ✅ | 快速漫游 |
| FTM | `FTM_SUPPORT` | ✅ | 高精度测距 |
| IGMP Snooping | `IGMP_SNOOP_SUPPORT` | ✅ | 减少组播空口开销 |
| MAP | `CONFIG_MAP_SUPPORT` | ✅ | 多 AP 网络 |
| MBSS 11v | `DOT11V_MBSSID_SUPPORT` | ✅ | 减少多 BSS beacon 开销 |
| MBO/OCE | `MBO_SUPPORT`/`OCE_SUPPORT` | ✅ | 连接优化 |
| RRM | `DOT11K_RRM_SUPPORT` | ✅ | 无线资源测量 |
| WAPP | `WAPP_SUPPORT` | ✅ | 事件通知 |
| T2LM | `DOT11_EHT_BE` | ✅ | MLO TID 映射 |
| PS/UAPSD | 无/`UAPSD_SUPPORT` | ✅ | STA 省电管理 |

所有 rules.mk 均无条件编译 .o 文件，编译控制完全由源文件内 `#ifdef` 宏实现。

---

## 7. AP 加密实现

### 7.1 驱动内完成加密，不调 hostapd

在当前构建（`CFG80211_SUPPORT=n`）下，WPA2/WPA3/OWE 的加密握手在驱动内完成：

- **WPA2-PSK**：4-way handshake 在 `cmm_sec.c` 中实现
- **WPA3-SAE**：`sae.c`（5084 行，含完整 SAE 状态机和椭圆曲线运算）仅在 `CFG80211=n` 时编译
- **OWE**：`OWE_SUPPORT=y` 时驱动内完成
- **不依赖 hostapd-openssl**：`wpad-openssl` 主要用于 STA/AP-Client/WDS 模式

### 7.2 cipher bitmask 驱动侧

两套 cipher 枚举：

| dat 字面值 | 内部 bitmask | 固件命令 ID |
|-----------|-------------|------------|
| `NONE` | 0x01 (bit 0) | 0 |
| `WEP` | 0x0E (bit 1\|2\|3) | — |
| `TKIP` | 0x10 (bit 4) | 1 |
| `AES` / `CCMP128` | 0x20 (bit 5) | 2 |
| `CCMP256` | 0x40 (bit 6) | 3 |
| `GCMP128` | 0x80 (bit 7) | 4 |
| `GCMP256` | 0x100 (bit 8) | 5 |
| `TKIPAES` | 0x30 (bit 4\|5) | — |

消费路径：dat `EncrypType` → `SetWdevEncrypMode()` → bitmask → `fill_wtbl_key_info_struc_v2()` → `SEC_CIPHER_ID_*` → WTBL SECURITY_KEY V2 命令下发 MCU

v8.1 dat 默认 `EncrypType=AES` 走 CCMP128 路径。

### 7.3 MLO Key 组接管

MldGroup 索引语义：

| grp 值 | 含义 |
|--------|------|
| 0 | 非 MLO 或 single-link MLO |
| 1 ~ 16 | multi-link MLD |
| 17 ~ 64 | single-link MLD |

Key 组接管核心（`bss_mngr_sec.c`）：
- PTK 安装：遍历所有 link entry，同一 PTK 安装到所有 link 的硬件 key table
- GTK 安装：每个 link 可有独立 GTK（通过 MLO GTK KDE 分发）
- Port Security：遍历所有 link entry 更新端口安全状态

### 7.4 SAE 编译门控与 BN 库

- `sae.c`（5084 行）：仅在 `CFG80211=n` 时编译（行 1：`#ifndef RT_CFG80211_SUPPORT`）
- `bn_lib.c`（6978 行，源自 OpenSSL）：纯软件实现，无硬件加密引擎调用
- 当 `CFG80211=y` 时，`sae.c` 和 `ecc.c` 完全排除，SAE 由用户态 hostapd 通过 `NL80211_CMD_EXTERNAL_AUTH` 处理

### 7.5 NL80211_CMD_SET_PMK 不存在

`cfg80211.c` 中不存在标准 `NL80211_CMD_SET_PMK` 回调。WPA-Enterprise 的 PMK 写入通过 MTK vendor 私有扩展（`MTK_NL80211_VENDOR_SUBCMD_SET_PMKID`），非标准 netlink 路径。

### 7.6 WDS 加密

WDS 模式下的数据加密在 `ap_wds.c:759` 的 `AsicUpdateWdsEncryption()` 中配置：
- 支持 WEP / TKIP / CCMP128 / CCMP256 / GCMP128 / GCMP256
- **PMK 从 PSK + 固定 passphrase "Ralink" 派生**，安全性较弱

### 7.7 MIC 错误与 Countermeasure

`ap_wpa.c:64` 的 `HandleCounterMeasure()`：
1. 第一次 MIC 错误：记录时间，启动 60 秒定时器
2. 60 秒内第二次 MIC 错误：更新 GTK，DeAuth 所有关联 STA，设置 `BANClass3Data = TRUE`（禁止 Class 3 数据 60 秒）
3. 60 秒后 `CMTimerExec` 恢复正常

---

## 8. 兼容性补丁

### 8.1 `970-fix-linux-6.6-fortify-warnings.patch`

- 把 `memset(p_cap, 0, 8)` 改成按字段循环清零
- 把 `memcpy(p_cap, &(pEntry->RrmEnCap), sizeof(...))` 改成逐字节复制
- 把多处通过 `.Octet` 灵活数组成员访问的 `memcpy` 改成 `offsetof` 计算地址

### 8.2 `971-fix-gpl-symbol-ktime-get.patch`

- 从 `mt_wifi.ko` 中删除 `mt_ktime_get`、`mt_ktime_get_with_offset`、`mt_ktime_get_boottime_ns` 的 EXPORT_SYMBOL
- 在 `mt_wifi_cmn.ko` 中提供这些包装函数
- 把所有调用点从 `ktime_get()` 改为 `mt_ktime_get()`

### 8.3 `972-fix-PeerProbeReqSanity.patch`

- 原代码假设 Probe Request 中 SSID IE 一定是第一个 IE，某些客户端在前面加 vendor IE 导致拒绝
- 补丁改为扫描整个 IE 列表寻找 SSID IE

---

## 9. 调试接口

### 9.1 iwpriv set 命令（调试相关）

| 命令 | 说明 |
|------|------|
| `Debug=<lvl>` | 全局 debug level（0=OFF, 1=ERROR, 2=WARN, 3=INFO, 4=DEBUG, 5=TRACE, 6=MAX） |
| `Debug=<lvl>:<cat>` | 某 category 的 debug level |
| `Debug=<lvl>:<cat>:<sub>` | 某 category + subcategory |
| `DebugCat=<hex>` | 全局 DebugCategory 掩码 |
| `ResetCounter` | 重置统计 |
| `DisConnectSta=<MAC>` | 踢掉指定 STA |
| `RadioOn=0/1` | 关闭/开启射频 |
| `Channel=<ch>` | 临时切信道 |
| `KickStaRssiLow=<rssi>` | 弱信号踢出门限 |
| `ser=X` | 手动触发 SER（仅 `ERR_RECOVERY` 编译时注册） |

### 9.2 Debug Category 列表

```
0=MISC, 1=INIT, 2=HW, 3=FW, 4=HIF, 5=FPGA, 6=TEST, 7=RA, 8=AP, 9=CLIENT,
10=TX, 11=RX, 12=CFG, 13=MLME, 14=PROTO, 15=SEC, 16=PS, 17=POWER, 18=COEX,
19=P2P, 20=TOKEN, 21=CMW, 22=BF, 23=CHN, 24=MLO, 25=CCN34, 26=INTF,
27=ANDLINK, 28=CFG80211
```

### 9.3 iwpriv show 命令（常用）

| 命令 | 说明 |
|------|------|
| `stainfo` | 已连接 STA 列表、RSSI、速率、PSM |
| `peerinfo` | 单个 STA 的详细能力/速率 |
| `wtbl` / `wtbltlv` | WTBL 内容 |
| `mibinfo` | MIB 计数 |
| `channelinfo` | 当前信道、带宽、DFS 状态 |
| `secinfo` | 当前接口安全参数 |
| `driverinfo` / `devinfo` / `sysinfo` | 驱动/设备/系统信息 |
| `trinfo` / `tpinfo` | TX/RX 流量统计 |
| `mlmeinfo` | MLME 状态机 |
| `scaninfo` / `scan_table` | 扫描结果 |
| `serinfo` / `ser` | SER 状态 |
| `eht_config` / `mldinfo` | WiFi7 EHT / MLO 信息 |
| `colorinfo` | BSS Color 信息（非 `bss_color`） |

### 9.4 实机验证已知问题

- `iwpriv ra0 show bss_color` → `Invalid argument`（正确命令是 `show colorinfo`）
- `iwpriv ra0 set BSSColorValue=24` → `Invalid argument`（全源码不存在此命令）
- `show ser` / `show serinfo` 在源码中存在（`ERR_RECOVERY` 守卫），但尚未实机验证

### 9.5 procfs / debugfs 入口

| 路径 | 用途 |
|------|------|
| `/proc/net/wlan/csi_data` | CSI 数据 |
| `/proc/whnat_ctrl/whnat0/wed` | WED ring/token/BM 状态 |
| `/proc/whnat_ctrl/whnat0/ctrl` | `echo "0 1" > ctrl` 开启 HW_TX_EN |
| `/proc/whnat_ctrl/whnat0/cr` | 直接读写 WED/WDMA/WIFI CR |
| `/proc/whnat_ctrl/whnat0/stat` | 状态/日志级别/SER 触发（`echo 10 > stat` 触发 SER） |
| `/proc/mtkhnat/mib` | HNAT PPE 命中/未命中统计 |
| `/proc/mtkhnat/foe_dump` | 流表 entry dump |
| `/sys/kernel/debug/wed/*` | WED debugfs（如启用） |

### 9.6 调试 checklist

| 问题 | 命令 |
|------|------|
| 接口是否加载 | `lsmod \| grep -E "mt_wifi\|warp\|hnat"` |
| STA 是否关联 | `iwpriv ra0 show stainfo` |
| 当前信道/BW | `iwpriv ra0 show channelinfo` |
| 安全参数 | `iwpriv ra0 show secinfo` |
| 硬件表 | `iwpriv ra0 show wtbl` |
| WED 是否工作 | `cat /proc/whnat_ctrl/whnat0/wed` |
| HNAT 是否绑定 | `cat /proc/mtkhnat/foe_dump` |
| 提高日志 | `iwpriv ra0 set Debug=4` |
| 关闭硬件卸载 | `echo "0 0" > /proc/whnat_ctrl/whnat0/ctrl` |
| SER 状态 | `iwpriv ra0 show ser` |

---

## 10. TX/RX 数据路径完整分析

> 本节从 `os/linux/rt_main_dev.c`、`os/linux/mt_data.c`、`os/linux/rt_pci_rbus.c`、`os/linux/rt_rbus_pci_util.c` 以及 `chip/mt7992/mt7992.c` 等核心文件逐行提取，覆盖从 Linux net_device 到 WiFi 硬件的完整数据流。

### 10.1 关键数据结构关系

**RTMP_ADAPTER ↔ net_device 绑定**（`rt_main_dev.c:592`）：

```c
RTMP_OS_NETDEV_SET_PRIV(net_dev, pAd);  // net_device->priv = pAd
```

- `pAd->net_dev` 指向主物理 `net_device`
- 每个虚拟接口（ra0/ra1/apcli0）有自己的 `wdev`，通过 `RTMP_OS_NETDEV_GET_WDEV()` 反查
- `pAd->physical_dev`：物理设备能力（含 WED 使能标志 `PD_GET_WHNAT_ENABLE`）
- `pAd->hdev_ctrl`：硬件设备控制器（HIF、chip_ops、chip_cap）
- `pAd->tr_ctl`：TX/RX 控制结构（napi、流量统计）

**net_device_ops 注册**（`rt_main_dev.c:574-583`）：
```c
pNetDevHook->open  = main_virtual_if_open;   // ndo_open
pNetDevHook->stop  = main_virtual_if_close;  // ndo_stop
pNetDevHook->xmit  = rt28xx_send_packets;    // ndo_start_xmit
pNetDevHook->ioctl = rt28xx_ioctl;            // ndo_do_ioctl
```

### 10.2 TX 路径完整调用链

```
Linux net_device->ndo_start_xmit
  │
  ▼
rt28xx_send_packets()                          [rt_main_dev.c:707]
  ├─ os_zero_mem(&skb->cb, CB_LEN)             // 清除 skb 控制块
  ├─ WLAN_HOOK_CALL(TX_OS_TO_DRIVER)           // 钩子：OS→驱动
  └─ rt28xx_packet_xmit(skb)                   [rt_main_dev.c:670]
       └─ RTMPSendPackets(wdev, &pPacket, 1, len) [mt_data.c:1211]
            ├─ skb_orphan(pPacket)             [mt_data.c:1276]
            └─ wdev_tx_pkts(pAd, &pkt, 1, wdev)  [cmm_data.c:6611]
                 ├─ 检查 fRTMP_ADAPTER_HALT_IN_PROGRESS
                 ├─ 检查 wdev->forbid_data_tx
                 ├─ RTMP_SET_PACKET_WCID()       // WCID 设置
                 ├─ ra_sw_nat_hook_tx()          // WHNAT 第二阶段绑定
                 └─ send_data_pkt(pAd, wdev, pkt)[cmm_data.c:1303]
                      └─ send_data_pkt_exec()    [cmm_data.c:1266]
                           │
    ┌──────────────────────┤
    ▼                      ▼
【Fast Path / WED】    【Normal Path / WPDMA】
MCU_OFFLOAD &&        传统路径
FAST_PATH_QM
    │                      │
    ▼                      ▼
fp_send_data_pkt()    ops->send_data_pkt()
 [cmm_data.c:6557]    → sta/ap_send_data_pkt
    │                      │
    ▼                      ▼
qm_ops->enq_dataq_pkt()   WPDMA TX ring 写入
    │
    ▼
fp_enq_dataq_pkt()    [fp_qm.c:748]
  ├─ 获取 band_idx
  ├─ 插入软件队列（SWQ）
  └─ tm_ops->schedule_task(TX_DEQ_TASK)
       └─ TM（Traffic Manager）调度 DEQ
            └─ 从 SWQ 出队 → 组装 DMA descriptor
                 ├─ WHNAT_ENABLE → WED TX ring (WIFI_TX_RING0/1)
                 └─ 否则 → WPDMA TX ring
```

**Fast Path vs Normal Path 分流点**（`cmm_data.c:1269-1298`）：
```c
if (IS_ASIC_CAP(pAd, fASIC_CAP_MCU_OFFLOAD) && cap->qm == FAST_PATH_QM)
    ops->fp_send_data_pkt(pAd, wdev, pkt);   // WED Fast Path
else
    ops->send_data_pkt(pAd, wdev, pkt);       // 传统 WPDMA
```

### 10.3 RX 路径完整调用链

```
硬件 WiFi 收到帧 → WFDMA 将数据 DMA 到 host 内存
  │
  ▼
rt2860_interrupt(irq, dev_instance)            [rt_pci_rbus.c:43]
  ├─ MSI 模式: pci_handle_msi_irq(irq, hif_chip) [hif_pci.c:64]
  └─ INTx 模式: pci_handle_irq(hif_chip)        [hif_pci.c:119]
       └─ pci_hif_chip->isr(hif_chip)           // 芯片级 ISR
            ├─ 读取 HOST_DMA0_HOST_INT_STA 寄存器
            ├─ 判断中断源:
            │   ├─ rx_done_int_sts_4|5  → RX 数据帧
            │   ├─ rx_done_int_sts_0~3  → RX 事件/管理帧
            │   └─ tx_done_int_sts_*    → TX 完成
            │
            ├─ RX 数据路径:
            │   └─ NAPI poll → hif_rx_process()
            │        └─ 遍历 WPDMA_RX_RING0/1
            │             ├─ 读取 RXD（RX Descriptor）:
            │             │   ├─ RXD_0: PktType(3b)|EthTypeOffset(7b)|RxByteCnt(16b)
            │             │   ├─ RXD_1: HTC|MacHdrLen(6b)|ChFreq(8b)|KeyId(2b)
            │             │   └─ RXD_2: 帧类型（NonAmpdu/NonData/Null/Frag）
            │             ├─ token_rx_dmad_lookup() → 查 token 获取 skb
            │             ├─ mtf_trans_rxd_into_rxblk() → 解析 RXD
            │             └─ indicate_802_3_pkt(pAd, rx_blk, wdev_idx)
            │                  ├─ check_rx_pkt_pn_allowed()   // PN 重放检查
            │                  ├─ MacTableLookup → STA 查找
            │                  ├─ 802.11→802.3 转换
            │                  └─ announce_802_3_packet(pAd, pPkt, op_mode)
            │                       ├─ AP 模式: MAT 引擎处理
            │                       ├─ PPA 直接路径（如果启用）
            │                       ├─ ra_sw_nat_hook_rx()     // WHNAT RX 加速
            │                       │   ├─ whnat_rx_en=TRUE  → 部分包走 SW NAT
            │                       │   └─ whnat_rx_en=FALSE → 全部走 SW NAT
            │                       └─ RtmpOsPktRcvHandle(pRxPkt, napi)
            │                            ├─ WLAN_HOOK_CALL(RX_DRIVER_TO_OS)
            │                            ├─ CSO 校验卸载处理
            │                            ├─ RPS 特殊哈希
            │                            └─ napi_gro_receive(napi, skb)  / netif_rx(skb)
            │
            └─ TX 完成路径:
                 └─ 遍历 WPDMA_TX_RING → 释放已完成 TX 的 skb
```

### 10.4 WED 集成判定点

WED 是否启用决定数据走 Fast Path（硬件卸载）还是传统路径（CPU 处理）：

| 判定点 | 条件 | 影响 |
|--------|------|------|
| `mt_data.c:486-491` | `PD_GET_WHNAT_ENABLE(physical_dev) && cap->tkn_info.feature & TOKEN_RX` | RX 侧：决定是否走 whnat_rx 加速 |
| `cmm_data.c:6687` | `!PD_GET_WHNAT_ENABLE(physical_dev)` | TX 侧：非 WED 模式走 SW NAT |
| `cmm_data.c:1274` | `IS_ASIC_CAP(MCU_OFFLOAD) && cap->qm == FAST_PATH_QM` | Fast Path QM 判断 |
| `woe_hw.c:252-254` | `WED_CTRL_FLD_WED_TX_BM_EN` / `WED_TX_FREE_AGT_EN` | 硬件 Buffer Manager 使能 |

**WED TX 完整路径**：TX SWQ → TM DEQ → 组装 `whnat_txdmad` descriptor → 写入 WED TX Ring（WIFI_TX_RING0/1）→ WED 硬件读取 descriptor → DMA 到 WiFi 芯片 → 更新 WED TX BM token bitmap。

**WED RX 完整路径**：WiFi 芯片 DMA → WED RX Ring → WED 硬件预处理 → 触发 `rx_done_int_sts_4|5` → NAPI poll → 与传统路径汇合。

### 10.5 Token 管理机制

Token 是 WED/WPDMA 用于跟踪数据包 DMA buffer 的索引。每个数据包分配一个 token_id，硬件通过它查找 DMA buffer 地址。

**TX Token（WED Buffer Manager）**（`wed.h:100-112`）：

```c
struct wed_buf_res {
    unsigned int token_num;      // token 总数
    unsigned int token_start;    // 起始 ID
    unsigned int wed_token_cnt;  // 当前可用计数
    unsigned int dmad_len;       // DMA desc 长度
    unsigned int pkt_num;        // 包 buffer 数量
    struct whnat_dma_buf fbuf;   // free desc buffer
    struct whnat_dma_buf des_buf;// DMA desc buffer
};

struct wed_token_info {
    unsigned int token_id;
    struct sk_buff *pkt;         // skb 指针
    dma_addr_t pkt_pa;           // data 物理地址
    dma_addr_t desc_pa;          // DMA desc 物理地址
};
```

**关键 WED Token 寄存器**：
| 寄存器 | 说明 |
|--------|------|
| `WED_TX_BM_CTRL` | PAUSE / VLD_GRP_NUM / RSV_GRP_NUM |
| `WED_TX_BM_BASE` | Buffer Manager 基地址 |
| `WED_TX_BM_TKID` | Token ID 范围（START_ID / END_ID） |
| `WED_TX_BM_BLEN` | 包 buffer 长度 |
| `WED_TX_BM_DYN_TH` | 动态阈值（LOW_GRP / HI_GRP） |
| `WED_TX_BM_VB_FREE_0_31` | 空闲 token bitmap（低 32 位） |
| `WED_TX_BM_VB_USED_0_31` | 已用 token bitmap（低 32 位） |

Token 分配通过 `wed_token_buf_init()` 初始化，硬件自动回收已完成的 token（更新 `WED_TX_BM_VB_FREE_*`），驱动通过 `WED_TX_BM_INTF` 获取释放的 token_id。Token 粒度：`WED_TOKEN_UNIT = 128` 字节。

**RX Token**（`token.c:625-638`）：RX token 维护在 `token_rx_pkt_queue` 中，`cur_free_idx`（原子变量）作为 token_id 递增。硬件通过 RX descriptor 中的 token_id 字段查找对应 buffer。

**传统 TX Ring 空闲槽位计算**（`hif_pci.c:171-183`）：
```c
// TxSwFreeIdx：软件已释放位置  TxCpuIdx：CPU 写入位置
free_num = TxSwFreeIdx > TxCpuIdx ?
    TxSwFreeIdx - TxCpuIdx - 1 :
    TxSwFreeIdx + ring_size - TxCpuIdx - 1;
```

### 10.6 DMA 描述符格式

**TX DMA Descriptor（WED 路径）**（`wed.h:48-82`，`struct whnat_txdmad`，小端序）：

| Word | 位 | 字段 | 说明 |
|------|-----|------|------|
| 0 | [31:0] | sdp0 | Segment Data Pointer 0 |
| 1 | [31] | ddone | Descriptor Done（硬件标记） |
| 1 | [30] | last0 | Last Segment 0 |
| 1 | [29] | burst | Burst 模式 |
| 1 | [28:15] | sdl0 | Segment Data Length 0（14-bit） |
| 1 | [14] | last1 | Last Segment 1 |
| 1 | [13:0] | sdlen1 | Segment Data Length 1（14-bit） |
| 2 | [31:0] | sdp1 | Segment Data Pointer 1 |
| 3 | [15:0] | winfo | Wireless Info（WCID 等） |

两个数据段（SD0 + SD1）支持 scatter-gather。

**RX DMA Descriptor（RXD）**（`mt_dmac.h:669-719`）：

RXD_0：
| 位 | 字段 | 说明 |
|-----|------|------|
| [15:0] | RxByteCnt | 接收字节数 |
| [22:16] | EthTypeOffset | 以太类型偏移 |
| [23] | IpChkSumOffload | IP 校验卸载 |
| [24] | UdpTcpChkSum | TCP/UDP 校验卸载 |
| [31:29] | PktType | 包类型 |

RXD_1：
| 位 | 字段 | 说明 |
|-----|------|------|
| [7:6] | KeyId | 密钥 ID（2-bit） |
| [15:8] | ChFreq | 信道频率 |
| [21:16] | MacHdrLen | MAC 头长度（6-bit） |
| [23] | HdrTranslation | 头转换标志 |
| [25:24] | PayloadFmt | 负载格式 |
| [31:26] | RxDBssidIdx | 接收 BSSID 索引（6-bit） |

### 10.7 中断处理详情

**多中断模式**（`rt_pci_rbus.c:60-140`，`MULTI_INTR_SUPPORT`）：
- `rt2860_multi_interrupt` → `pci_hif_chip->multi_isr()`
- `rt2860_multi_interrupt_2nd` → `multi_isr_2nd()`
- `rt2860_multi_interrupt_3rd` → `multi_isr_3rd()`
- `rt2860_multi_interrupt_4th` → `multi_isr_4th()`

**MSI 中断分发**（`hif_pci.c:64-112`）：
- `msi_message == MSI_IRQ2` → `msi_isr_message3()`（特殊消息）
- 其他 → `pci_hif_chip->isr()`（主 ISR）
- 从芯片（PCIE1）：`msi_message == MSI_IRQ2` → `msi_isr_message2_pcie1()`

**芯片级 ISR 中断源**（MT7992）：
| 宏 | 位掩码 | 说明 |
|-----|--------|------|
| TX_DONE | `tx_done_int_sts_0~4|16|17` | TX 完成 |
| RX_DATA_DONE | `rx_done_int_sts_4|5` | RX 数据帧完成 |
| RX_EVENT_DONE | `rx_done_int_sts_0~3` | RX 事件/管理帧完成 |

**WED 专用中断**（`WED_INT_STA`，地址 `WED_REG_BASE+0x200`）：
- `TX_DONE_INT0~15`：WED TX 完成
- `RX_DONE_INT0~3`：WED RX 完成
- `TX_COHERENT` / `RX_COHERENT`：缓存一致性中断

### 10.8 TX 资源管理与反压

`hif_pci.c:171-229` 提供 TX ring 空闲槽位计算和低水位检测：

```c
// 低水位判断
#define TX_RING_LOW_THRESHOLD  (TX_RING_SIZE / 4)
if (free_num < TX_RING_LOW_THRESHOLD)
    pci_set_resource_state(..., TX_RING_LOW);
```

- `pci_get_tx_resource_free_num_nolock()`：原子读取空闲槽位数
- `pci_inc_resource_full_cnt()` / `pci_dec_resource_full_cnt()`：TX ring 满计数
- 低水位时暂停上层提交，避免 DMA ring 溢出

### 10.9 DMA 和寄存器 I/O 基元

`rt_rbus_pci_util.c` 提供的基础设施：

| 函数 | 行号 | 说明 |
|------|------|------|
| `RtmpAllocDescBuf` | 30-46 | 分配 TX/RX/Mgmt descriptor（`dma_zalloc_coherent`） |
| `RtmpFreeDescBuf` | 50-60 | 释放 descriptor（`dma_free_coherent`） |
| `linux_pci_map_single` | 110-141 | DMA 映射：sd_idx=0→mgmt, 1→data, -1→RX |
| `linux_pci_unmap_single` | 143-156 | DMA 解映射 |
| `RTMP_PCI_Writel/Readl` | 211-276 | 32-bit 寄存器 I/O（`writel`/`readl`） |
| `RtmpOsPciConfigRead/Write` | 334-418 | PCI 配置空间访问 |

### 10.10 数据路径关键坑点

1. **WED vs 传统路径分流时机**：`send_data_pkt_exec()` 在 `MCU_OFFLOAD && FAST_PATH_QM` 都满足时才走 WED。如果某条路径不满足（如 MCU 未初始化），静默回退到传统 WPDMA，吞吐骤降但不会报错。

2. **WHNAT RX 不完整卸载**：`ra_sw_nat_hook_rx()` 在 `whnat_rx_en=FALSE` 时所有包都走 SW NAT（过 CPU），`whnat_rx_en=TRUE` 时仅部分包走 SW NAT。这意味着 WED RX 并非 100% 硬件卸载。

3. **TX ring 低水位死锁风险**：如果 TX 完成中断丢失（如 MSI 丢失或中断合并参数不当），`TxCpuIdx` 不更新 → `free_num` 持续为 0 → 所有后续 TX 被阻塞。表现为 WiFi 突然"静默"，无 tx_timeout 日志（因为 `pci_hif_chip->isr()` 没检测到异常）。排查：`cat /proc/warp_ctrl/warp0/wed` 看 TX ring CIDX/DIDX。

4. **Token 耗尽**：高并发小包场景下 WED token 消耗速度超过硬件回收速度，`wed_token_cnt` 归零，WED TX 路径阻塞。`token_tx_record_free_notify()` 的分层统计用于监控此问题。

5. **skb_orphan 后不可追溯**：`mt_data.c:1276` 调用 `skb_orphan(pPacket)` 断绝 skb 与 socket 的关联。之后 skb 的所有权完全转移给驱动，socket buffer 记账（`sk_wmem_alloc`）不再追踪。这意味着 WiFi 驱动的 buffer 积压不会反映在 `ss` 命令的 Send-Q 中。

---

## 11. 常见误区与决策建议（原第 10 节）

| 误区 | 事实 |
|------|------|
| 可以用 `hostapd_cli` 控制 `ra0` | ❌ MTK 闭源驱动不运行 hostapd，控制面是 `mtwifi-cfg` + `iwpriv` |
| 启用 `CFG80211_SUPPORT` 就能用 `iw` / `hostapd` | ⚠️ 会切换整个控制面，与 `mtwifi-cfg` + LuCI 不兼容，且 iwpriv 将完全不可用 |
| AP 模式 WPA3 需要 `hostapd-openssl` | ❌ 驱动内部完成（`sae.c` 5084 行），`wpad-openssl` 用于 STA/AP-Client/WDS |
| 可以用 `linux-firmware` 的 `mt7988_wo_*.bin` | ❌ 必须与 `warp/src/bin/7988_WOCPU*_RAM_CODE_release.bin` 匹配，格式/接口不同 |
| MT7992 SKU 由 strap 硬件决定 | ❌ v8.1 硬编码为 BE7200（strap 读取不稳定），更换硬件需修改代码 |
| DBDC 模式下 2.4G 和 5G 各由独立的 hostapd 控制 | ❌ 驱动内完成，DBDC 重载由 `mtwifi-cfg` 的 `lock -w` 后台异步 + 模块轮询处理 |
| `iwpriv ra0 show bss_color` 可查看 BSS Color | ❌ 正确命令是 `show colorinfo`（实机已验证） |
| BeaconPeriod 可各频段独立设置 | ❌ 当前为全局变量 `pAd->CommonCfg.BeaconPeriod`，2.4G 和 5G 共用一个值 |
| MLD Group key 由上层 hostapd 管理 | ❌ 驱动 `bss_mngr_sec.c` 内完成，`mlo_install_group_key()` 遍历所有 link |

---

## 12. 待进一步研究（原第 11 节）

### 11.1 已解决/已有文档

1. **DBDC 重载死锁** ✅ 已解决——后台 `lock -w` + 模块轮询（见 `docs/archive/MTK_mtwifi_cfg_Research.md` 4.3 节）
2. **WARP/WED 与 HNAT 交互** ✅ 已研究——WHNAT hook 函数指针约定、预填充与 BIND 两阶段、循环依赖问题（本文第 11 节原始记录已合并到相关章节）
3. **WOCPU 固件加载** ✅ 已整理到 `docs/archive/MTK_Wifi_Firmware_Research.md`
4. **MT7992 SKU 硬编码对 DFS 影响** ✅ 已分析——`BW80DedicatedZW=TRUE`，160 MHz DFS Zero-Wait 使用 80 MHz 专用 out-band

### 11.2 未完成方向

1. **e2p 加载时序与 fallback 问题**（部分解决）：
   - 驱动在接口 up 时一次性请求 firmware，若 e2p 未生成则静默 fallback
   - 三级提取（preinit 85_wifi_e2p → hotplug 10-mt7992-e2p → procd wifi_e2p.init）
   - hotplug 可能错过最早一次请求
   - 彻底修复：静态放置 e2p 或驱动支持 retry/defer

2. **6G 国家码与信道支持**：当前 `.config` 未启用 `CONFIG_MTK_WIFI7_6G_SUPPORT`，非当前重点

3. **WED/WHNAT 已知风险**（待验证）：
   - 模块加载顺序：HNAT 后加载会导致 WHNAT hook 为 NULL
   - 接口热插拔残留：`unregister` 不清 `ext_if[]` entry
   - `IS_WHNAT()` 误判：未注册接口被误判为普通 ext 设备

4. **mt7992.c BBPInit 的 "todo"**——BBP 实际初始化路径待确认

5. **DBDC MAC 回退副作用**——dat 缺少 `MacAddress1` 时 `AdminAddress[0] |= 0x8`，可能污染原值

6. **WFA 规范违规**（3 处）：WEP/TKIP 允许关联、WEP 跳过 4-way 握手、AKMMap=0 回落 Open——不影响家用场景

7. **PCIe 两级重映射非原子操作**——竞态概率极低

8. **CoSR 空壳模块**——功能尚未实现

### 11.3 参考文档

- `docs/02-工程管理规则.md` 第 10 节"MTK 闭源 WiFi 包选择规则"
- `docs/archive/MTK_Wifi_Firmware_Research.md`：MTK WiFi 固件/EEPROM/WOCPU 单独研究文档
- `docs/archive/MTK_HNAT_Research.md`：HNAT 专题研究
- `docs/archive/MTK_mtwifi_cfg_Research.md`：mtwifi-cfg 研究文档（含 DBDC 死锁修复）

---

## 勘误记录

| 时间 | 来源 | 修正内容 | 原错误原因 |
|------|------|----------|------------|
| 2026-06-15 | 05-WiFi-闭源栈架构 | DBDC 死锁问题标记为已解决 | 该补丁已合并，但方向列表仍按待研究状态保留 |
| 2026-06-15 | 05-WiFi-闭源栈架构 | `devname_ridx` 格式修正为 `<芯片名>_<mainidx>_<subidx>` | 未核对 `l1dat_parser.lua` |
| 2026-06-15 | 05-WiFi-闭源栈架构 | 说明 `plug_in/whnat/` 旧代码仅作历史参考 | 未核对当前 Makefile 已注释掉旧 WHNAT 插件 |
| 2026-06-15 | 05-WiFi-闭源栈架构 | 11.4 节改写为当前已合并的实现 | 补丁合并后未及时重写 |
| 2026-06-15 | 05-WiFi-闭源栈架构 | 结论改为"DBDC 死锁已通过后台异步 + 模块轮询修复" | 结论未随补丁合并更新 |
| 2026-06-22 | 07-WiFi-驱动深度阅读 | `show bss_color`/`show heinfo` 命令名错误修正 | 未核对源码 `ap_cfg.c` show 表 |
| 2026-06-22 | 07-WiFi-驱动深度阅读 | `iwpriv set BSSColorValue=X` 不存在 | 全源码 grep 零结果 |
| 2026-06-22 | 07-WiFi-驱动深度阅读 | SAE `bn_lib.c` 无硬件加速确认为纯软件 | 未阅读 `bn_lib.c` 源码 |
| 2026-06-27 | 07-WiFi-驱动深度阅读 | `module_param mac` 为死代码确认 | 全驱动阅读新发现 |
| 2026-06-27 | 07-WiFi-驱动深度阅读 | `init_mac_cr()`、`hif_ctrl_init()`、`chipOp_post_init()` 空函数确认 | 全驱动阅读新发现 |
| 2026-06-27 | 07-WiFi-驱动深度阅读 | BeaconPeriod 为全局变量（双频架构缺陷） | 全驱动阅读新发现 |
| 2026-06-27 | 07-WiFi-驱动深度阅读 | CoSR 模块为空壳 | 全驱动阅读新发现 |
