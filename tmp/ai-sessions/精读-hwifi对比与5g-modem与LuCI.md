# mt_hwifi vs mt_wifi7 对比 + 5g-modem + 其他 LuCI 应用

> 仓库：`/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2`
> 分支：`tmp/v8.1-work`，HEAD：`9d1202fe`
> 日期：2026-06-22
> 性质：只读分析，未修改任何文件

---

## 模块 1：mt_hwifi vs mt_wifi7 对比（4.7）

### 1.1 三个包概览

| 包 | 路径 | Makefile 行数 | .config 状态 | 产出 .ko |
|---|---|---|---|---|
| `mt_wifi_cmn` | `package/mtk/drivers/mt_wifi_cmn/` | 48 行 | `CONFIG_PACKAGE_kmod-mt_wifi_cmn=y` | `mt_wifi_cmn.ko` |
| `mt_wifi7` | `package/mtk/drivers/mt_wifi7/` | 518 行 | `CONFIG_PACKAGE_kmod-mt_wifi7=y` | `mt_wifi.ko` (+ `debugger_wifi.ko`) |
| `mt_hwifi` | `package/mtk/drivers/mt_hwifi/` | 747 行 | `CONFIG_PACKAGE_kmod-mt_hwifi=y` | `mtk_hwifi.ko` + 各芯片 .ko (`mt7992.ko` 等) |

### 1.2 依赖关系（关键发现）

三个包**不是互斥的**，而是**分层依赖**：

```
mt_wifi_cmn  (AutoLoad 60)
  └── mt_wifi7  (AutoLoad 61)  DEPENDS: +kmod-mt_wifi_cmn
        └── mt_hwifi  (AutoLoad 62)  DEPENDS: +kmod-mt_wifi7 +kmod-mt_wifi_cmn
              ├── mtk_pci    (AutoLoad 63)  DEPENDS: kmod-mt_hwifi @MTK_HWIFI_PCI_SUPPORT
              ├── connac_if  (AutoLoad 63)  DEPENDS: kmod-mt_hwifi @MTK_HWIFI_CONNAC_IF_SUPPORT
              ├── mtk_wed    (AutoLoad 64)  DEPENDS: kmod-mt_hwifi kmod-warp kmod-mtk_pci
              ├── en_npu     (AutoLoad 65)  DEPENDS: kmod-mt_hwifi kmod-warp kmod-mtk_pci kmod-mtk_wed
              └── 芯片驱动   (AutoLoad 66)  如 mt7992.ko, mt7990.ko 等
```

- `mt_wifi_cmn`：最底层共享层，先加载。
- `mt_wifi7`：核心 WiFi 驱动，依赖 `mt_wifi_cmn`。
- `mt_hwifi`：HW 抽象层，依赖 `mt_wifi7` 和 `mt_wifi_cmn`，在其之上提供各芯片的独立 .ko 模块。

### 1.3 为什么存在两套驱动包

**mt_wifi7** 和 **mt_hwifi** 不是冗余的两套驱动，而是 **同一套驱动源码的两个编译目标**：

1. **源码完全相同**：`mt_hwifi/src/` 和 `mt_wifi7/src/` 的目录结构完全一致（`diff` 结果仅路径名不同），均包含 `bin/`、`mt_wifi/`、`mt_wifi_ap/`、`warp_driver/`、`wlan_hwifi/` 五个子目录。

2. **Makefile 编译目标不同**：
   - `mt_wifi7` 的 `Build/Compile` 编译 `mt_wifi_ap/` 目录，产出 `mt_wifi.ko`（单一核心驱动模块）。
   - `mt_hwifi` 的 `Build/Compile` 编译 `wlan_hwifi/` 目录，产出 `mtk_hwifi.ko`（HW 抽象层）+ 各芯片独立 .ko（`mt7992.ko`、`mt7990.ko` 等）。

3. **config.in 分工不同**：
   - `mt_wifi7/config.in`（1304 行）：控制 WiFi 功能特性（802.11ax/be、AP/STA、WPA3、MBSSID、APCLI 等 290+ 个 KCONFIG 选项），以及选择第一/第二/第三接口的芯片型号。
   - `mt_hwifi/config.in`（216 行）：控制 HW 抽象层特性（PCIe/WED/NPU 支持）、固件版本选择（BE3600/BE5040/BE7200/BE14000/BE19000 各有日期版本）、以及选择哪些芯片 .ko 被编译。

4. **功能定位**：
   - `mt_wifi7`：MTK 私有 WiFi 驱动的核心协议栈和 AP 功能。
   - `mt_hwifi`：为 CONNAC3/5 接口提供 HW 抽象层，将核心驱动与具体芯片解耦。

### 1.4 MT7992 在当前 .config 中的配置

```
CONFIG_MTK_HWIFI_MT7992=y          # mt_hwifi 启用 MT7992 芯片 .ko
CONFIG_MTK_HWIFI_MT7992_RRO_MODE=4
CONFIG_MTK_HWIFI_MT7992_OPTION_TYPE=0
CONFIG_MTK_HWIFI_MT7992_INTR_OPTION_SET=0
CONFIG_MTK_WIFI7_CHIP_MT7992=y      # mt_wifi7 选择 MT7992 芯片
CONFIG_MTK_WIFI7_FIRST_IF_MT7992=y  # 第一接口 = MT7992
CONFIG_MTK_WIFI7_SECOND_IF_MT7992=y # 第二接口 = MT7992
CONFIG_MTK_WIFI7_SKU_TYPE="BE7200"  # SKU = BE7200
# CONFIG_MTK_WIFI7_CFG80211_SUPPORT is not set  # 未使用 cfg80211（使用私有 iwpriv 接口）
```

**两套包都参与 MT7992 编译**：`mt_wifi7` 编译核心 `mt_wifi.ko`，`mt_hwifi` 编译 `mtk_hwifi.ko` + `mt7992.ko` + `mt7992_dbg.ko`。

### 1.5 mt_wifi_cmn 共享代码范围

`mt_wifi_cmn` 是一个**极薄的内核模块包装层**（`src/` 仅 3 个文件）：

| 文件 | 行数 | 内容 |
|---|---|---|
| `src/Makefile` | 3 行 | `obj-m := mt_wifi_cmn.o` + `mt_wifi_cmn-objs := mt_linux.o` |
| `src/mt_linux.c` | 420 行 | 导出内核 API 的 `mt_` 前缀包装函数 |
| `src/mt_linux.h` | 151 行 | 对应头文件，含 `#ifdef MT_WIFI_COMMON_SUPPORT` 条件编译 |

**导出的共享符号**：
- RCU：`mt_rcu_read_lock/unlock`、`mt_call_rcu`、`mt_synchronize_rcu`
- 时间：`mt_ktime_get`、`mt_ktime_get_with_offset`、`mt_ktime_get_boottime_ns`
- debugfs：`mt_debugfs_create_file/dir/lookup/remove` 等
- IDR：`mt_idr_find/remove/alloc`
- 内存：`mt_devm_kmalloc/kzalloc`
- 工作队列：`mt_alloc_workqueue`、`mt_init_delayed_work`、`mt_queue_delayed_work` 等
- 固件：`mt_firmware_request_nowarn`
- CPU：`mt_get/put_online_cpus`（含 kernel 5.15 版本兼容）
- cfg80211：`mt_cfg80211_vendor_cmd_reply`（条件编译）
- crypto AEAD：`mt_aead_key_setup_encrypt/free/encrypt/decrypt`（**始终导出**，不受 `MT_WIFI_COMMON_SUPPORT` 控制）

**设计意图**：通过 `mt_` 前缀包装函数，将内核内部 API 的调用间接化。当 `MT_WIFI_COMMON_SUPPORT` 未定义时，头文件中这些 `mt_` 函数被 `#define` 为直接调用内核原生函数（零开销宏）。当定义时，则通过 `mt_wifi_cmn.ko` 模块导出，解决跨模块符号依赖和内核版本兼容问题（如 `kallsyms_lookup_name` 在 kernel > 5.7 后不可用）。

**patches**：`001-add-ktime-get-real-ts64-wrapper.patch`（1 个补丁）

### 1.6 两套包的 patches 对比

| 包 | 补丁数 | 补丁内容 |
|---|---|---|
| `mt_wifi_cmn` | 1 | `001-add-ktime-get-real-ts64-wrapper.patch` |
| `mt_wifi7` | 3 | `970-fix-linux-6.6-fortify-warnings.patch`（27KB）、`971-fix-gpl-symbol-ktime-get.patch`、`972-fix-PeerProbeReqSanity.patch` |
| `mt_hwifi` | 1 | `010-fix-fortify-mcu-wm-restart.patch` |

`mt_wifi7` 的补丁最多，主要修复 Linux 6.6 内核兼容性问题（fortify 警告、GPL 符号导出）。

### 1.7 固件文件管理

- `mt_hwifi/files/`：存放预编译固件二进制文件，按 SKU + 日期版本组织目录（如 `BE7200-20260310/`、`BE19000-20260311/` 等）。可通过 `config.in` 中的 `MTK_HWIFI_FW_BE*` 选项选择使用自定义固件。
- `mt_wifi7/files/`：存放 init 脚本和工具脚本（`wifi_e2p.init`、`wifi_testmode.init`、`wifi_fw_path.init`、`wifi_msp.init`、`wifi-testmode.sh`、`wifi-select_sku.sh` 等）。
- 两个包的 `src/bin/` 目录都包含 MT7990 和 MT7992 的 EEPROM 和固件二进制文件。

### 1.8 mt_wifi7 的 auto_build 脚本

`auto_build_kernel_5.x.sh` 是一个辅助脚本，用于从 `wifi_driver/` 目录构建各种芯片的工具和固件头文件，支持 MT7915、Bellwether、MT7990（含 2ADIE TRIBAND）、MT7992（含 CCN34）、MT7993、Blackhawk。

---

## 模块 2：5g-modem（4.8）

### 2.1 目录位置纠正

5g-modem **不在** `package/mtk/drivers/5g-modem/`，而在 `package/mtk/applications/5g-modem/`。这是一个包含 21 个子目录的大型 5G 模组支持包。

### 2.2 子包分类

#### 5G 驱动内核模块（6 个）

| 包名 | 内核模块 | 依赖 | 支持硬件 |
|---|---|---|---|
| `quectel_Gobinet` | `GobiNet.ko` | `+kmod-usb-net` | Quectel USB Gobinet 驱动 |
| `quectel_QMI_WWAN` | `qmi_wwan_q.ko` | `+kmod-usb-net +kmod-usb-wdm` | Quectel USB QMI WWAN 驱动 |
| `quectel_MHI` | `pcie_mhi.ko` | `+pciids +pciutils +quectel-CM-5G` | Quectel PCIe MHI 驱动 |
| `quectel_SRPD_PCIE` | `sprd_pcie.ko` | 无额外依赖 | 展讯(SPRD) PCIe 驱动 |
| `fibocom_MHI` | `pcie_mhi_fb.ko` | `+pciids +pciutils +fibocom-dial` | Fibocom PCIe MHI 驱动 |
| `fibocom_QMI_WWAN` | `qmi_wwan_f.ko` | `+kmod-usb-net +kmod-usb-wdm` | Fibocom USB QMI WWAN 驱动（含 Linux 6.6 补丁） |

#### 拨号工具（4 个）

| 包名 | 安装路径 | 说明 |
|---|---|---|
| `quectel_cm_5G` | `/usr/bin/quectel-CM` | Quectel 拨号管理器 v1.6.4，含 netifd proto 脚本 |
| `fibocom-dial` | `/usr/bin/fibocom-dial` 等 | Fibocom 拨号工具，含 `fibo_qmimsg_server` 和 `multi-pdn-manager` |
| `meig-cm` | `/usr/bin/meig-cm` | Meig 拨号工具 v1.2.1 |
| `ndisc` | `/usr/bin/ndisc6` 等 | IPv6 邻居发现工具（ndisc6、rdisc6、traceroute6、rdnssd） |

#### LuCI 应用（8 个）

| 应用 | 功能 | 依赖 |
|---|---|---|
| `luci-app-modem` (v1.4.5) | 主拨号管理界面 | 大量 USB/PCIe kmod + quectel-CM-5G + sms-tool + ndisc6 |
| `luci-app-cpe` (v5.0.1) | 简化版 CPE 信息插件 | sendat + USB kmod + quectel-CM-5G |
| `luci-app-hypermodem` | Hyper Modem 拨号 | — |
| `luci-app-usbmodem` | USB Modem 拨号 | — |
| `luci-app-pcimodem` | PCIe Modem 拨号 | — |
| `luci-app-gobinetmodem` | Gobinet Modem 拨号 | — |
| `luci-app-spdmodem` | SPRD Modem 拨号 | — |
| `luci-app-sms-tool` (v1.9.6) | 短信/USSD/AT 命令工具 | sms-tool + USB serial kmod + comgt |

#### 其他

- `rooter/`：Rooter 信息插件框架（含 `ext-rooter-basic` 子包）
- `README.md`：中文说明文档，列出源码来源

### 2.3 支持的 5G 硬件品牌

- **Quectel**：USB（Gobinet/QMI_WWAN）+ PCIe（MHI）
- **Fibocom**：USB（QMI_WWAN）+ PCIe（MHI）
- **Meig**：USB 拨号
- **展讯(SPRD)**：PCIe

### 2.4 .config 中的选择状态

**所有 5g-modem 相关包均未选中**：

```
# CONFIG_PACKAGE_kmod-usb-net-qmi-wwan-fibocom is not set
# CONFIG_PACKAGE_kmod-usb-net-qmi-wwan-quectel is not set
# CONFIG_PACKAGE_kmod-gobinet is not set
# CONFIG_PACKAGE_kmod-pcie_mhi is not set
# CONFIG_PACKAGE_kmod-pcie_mhi_fb is not set
# CONFIG_PACKAGE_kmod-qmi_wwan_f is not set
# CONFIG_PACKAGE_kmod-qmi_wwan_m is not set
# CONFIG_PACKAGE_kmod-qmi_wwan_q is not set
# CONFIG_PACKAGE_kmod-sprd_pcie is not set
# CONFIG_PACKAGE_fibocom-dial is not set
# CONFIG_PACKAGE_meig-cm is not set
# CONFIG_PACKAGE_quectel-CM-5G is not set
# CONFIG_PACKAGE_sendat is not set
# CONFIG_PACKAGE_sms-tool is not set
```

### 2.5 对 MT7988 编译的影响

**无影响**。5g-modem 包是独立可选的 USB/PCIe WWAN 模组支持，与 MT7988 SoC 本身的编译完全无关。所有包默认未选中，不参与编译流程。

### 2.6 是否默认安装

**否**。所有 5g-modem 子包在当前 .config 中均为 `not set`，不会编译进固件。

---

## 模块 3：其他 LuCI 应用（4.9）

### 3.1 luci-app-Airpifanctrl（风扇控制）

| 属性 | 值 |
|---|---|
| 路径 | `package/mtk/applications/luci-app-Airpifanctrl/` |
| 版本 | 1.2 |
| 标题 | `LuCI for Airpifanctrl` |
| 架构 | `all`（纯 Lua） |
| 依赖 | 无额外依赖 |
| .config 状态 | **未出现在 .config 中**（未选中） |

**功能**：PWM 风扇控制器，针对 "Airpi" 硬件平台。通过 LuCI Web 界面控制 `/sys/devices/platform/pwm-fan/hwmon/hwmon2/pwm1` 来调节风扇转速。

**工作模式**：
- **手动**：直接设置 PWM 值（64/128/192/255 四档，或任意值）
- **智能**：通过 `fancts.sh` 脚本根据温度自动调节
- **无极**：手动设置任意 PWM 值

**温度源**：支持 CPU 温度（`/sys/class/thermal/thermal_zone0/temp`）和 5G 模组温度（通过 `sendat` AT 命令 `AT^CHIPTEMP?` 查询 MT5700M-CN 模组）。

**特殊行为**：
- init 脚本 `START=99`，启动时复制 `footer.htm` 到 argon 主题目录、复制 `wps` 到 `/etc/rc.button/wps`
- 部分路由（`fanst3`、`fanst4`、`msg`）设置 `sysauth=false`（免认证访问）——**安全隐患**

**对核心功能的影响**：无。纯辅助功能，不影响 WiFi/网络核心。

### 3.2 luci-app-mtk（MTK WiFi 配置）

| 属性 | 值 |
|---|---|
| 路径 | `package/mtk/applications/luci-app-mtk/` |
| 标题 | `MediaTek Proprietary Configuration.` |
| 架构 | `all` |
| 依赖 | `+datconf-lua` |
| .config 状态 | **未直接出现在 .config 中**，但其依赖 `datconf=y`、`datconf-lua=y` 已选中 |

**功能**：MTK 私有 WiFi 驱动的 Web 配置界面。绕过 OpenWrt 标准 UCI，直接编辑 MTK 的 `.dat` 配置文件（如 `mt7992.dat`）。

**主要功能页面**：
- WiFi 总览（`mtk_wifi_overview.htm`）
- 芯片配置（`mtk_wifi_chip_cfg.htm`）
- 设备配置（`mtk_wifi_dev_cfg.htm`）
- 虚拟接口配置（`mtk_wifi_vif_cfg.htm`）
- APCLI（客户端模式）配置（`mtk_wifi_apcli.htm`）
- 应用重启页面（`mtk_wifi_apply_reboot.htm`）
- 加载等待页面（`mtk_wifi_loading.htm`）

**支持的安全模式**：Disable、OPEN、SHARED、WEPAUTO、Enhanced Open (OWE)、WPAPSK、WPA2PSK、WPA3PSK、WPA1WPA2、IEEE8021X、WPA2/WPA3 (RADIUS)、WPA3-192-bit、WAICERT、WAIPSK。

**附带 C 语言工具**（`src/` 目录）：
- `ioctl_helper.c`：ioctl 辅助工具
- `rate_calc.c`：速率计算
- `security.c`：安全相关
- `mtwifi.h`：头文件

**Lua 库**（`root/usr/lib/lua/`）：
- `mtkwifi.lua`：核心 WiFi 管理库
- `l1dat_parser.lua`：L1 profile 解析器
- `inspect.lua`：调试工具
- `shuci.lua`：shell UCI 包装

**对核心功能的影响**：这是 MTK 私有驱动的配套 UI。如果使用 MTK 私有驱动（当前 .config 选中了 `mt_wifi7` + `mt_hwifi`），此应用提供 WiFi 配置能力。但其依赖 `datconf-lua` 已选中，说明 **luci-app-mtk 很可能被选中**（只是 .config 中可能以不同方式记录或被默认包含）。

### 3.3 luci-app-mwan3helper-chinaroute（中国路由分流助手）

| 属性 | 值 |
|---|---|
| 路径 | `package/mtk/applications/luci-app-mwan3helper-chinaroute/` |
| 版本 | 1-3 |
| 标题 | `LuCI support for MWAN3 Helper chinaroute` |
| 架构 | `all` |
| 依赖 | `dnsmasq-full +ipset` |
| .config 状态 | **未出现在 .config 中**（未选中） |

**功能**：基于 ipset 的中国 IP 分流助手。生成多个 ipset 列表（中国全量、电信、联通、移动、教育网、广电、长城宽带、其他），配合 dnsmasq 和 iptables mangle 规则实现国内外流量分流。

**工作原理**：
1. `genipset.sh` 将预置的 IP 列表文件（`all_cn.txt`、`chinatelecom.txt` 等）转换为 ipset
2. 通过 iptables mangle 表标记国内流量（mark 0）和国外流量（mark 200）
3. 配合 ip rule + 策略路由表 200 实现分流
4. 支持自定义 DNS 服务器和 GFW 列表
5. 默认配置 `enabled='0'`（默认关闭）

**预置 IP 列表**：`all_cn.txt`、`chinatelecom.txt`、`unicom_cnc.txt`、`cmcc.txt`、`crtc.txt`、`cernet.txt`、`gwbn.txt`、`othernet.txt`、`gfw.txt`、`tg.txt`（Telegram IP）

**对核心功能的影响**：无。纯网络策略辅助工具，不影响 WiFi 驱动或基础网络功能。

### 3.4 luci-app-wrtbwmon（带宽监控）

| 属性 | 值 |
|---|---|
| 路径 | `package/mtk/applications/luci-app-wrtbwmon/` |
| 版本 | 2.0.13 |
| 标题 | `A Luci module that uses wrtbwmon to track bandwidth usage` |
| 架构 | `all` |
| 依赖 | `+wrtbwmon` |
| .config 状态 | **依赖 `wrtbwmon` 未选中**（`# CONFIG_PACKAGE_wrtbwmon is not set`） |

**功能**：基于 `wrtbwmon` 工具的带宽使用监控 LuCI 界面。支持 IPv4/IPv6 流量统计、按客户端显示流量、自定义用户名、速率单位配置。

**界面结构**（JSON menu，现代 LuCI 客户端渲染）：
- `admin/network/usage/details`：流量详情
- `admin/network/usage/config`：配置页面
- `admin/network/usage/custom`：用户自定义文件

**rpcd 接口**（`/usr/libexec/rpcd/luci.wrtbwmon`）：
- `get_db_path`：获取数据库路径（支持 IPv4/IPv6/合并三种）
- `get_db_raw`：获取原始数据库内容
- `remove_db`：删除数据库
- `change_db_path`：更改数据库路径

**配置默认值**：IPv4、5 秒刷新间隔、显示零流量主机、使用 bits 单位、上下行带宽 100Mbps。

**前端技术**：使用现代 JS 视图（`htdocs/luci-static/resources/view/wrtbwmon/`），含 `config.js`、`custom.js`、`details.js`、`wrtbwmon.css`。支持简体中文（zh_Hans）和繁体中文（zh_Hant）。

**对核心功能的影响**：无。纯监控工具，不影响网络或 WiFi 功能。

---

## 值得注意的发现

### 发现 1：mt_hwifi 和 mt_wifi7 不是冗余而是分层

两个包的 `src/` 目录完全相同，但 Makefile 编译不同的子目录：
- `mt_wifi7` → 编译 `mt_wifi_ap/` → 产出 `mt_wifi.ko`（核心驱动）
- `mt_hwifi` → 编译 `wlan_hwifi/` → 产出 `mtk_hwifi.ko` + 芯片 .ko（HW 抽象层）

它们**共存**而非互斥，`mt_hwifi` 依赖 `mt_wifi7`。

### 发现 2：mt_wifi_cmn 是极薄的符号导出层

仅 3 个源文件（420 行 C 代码），作用是将内核内部 API 包装为 `mt_` 前缀的导出符号，解决跨模块依赖和内核版本兼容（特别是 kernel 5.7+ 的 `kallsyms_lookup_name` 限制和 5.15+ 的 CPU API 变更）。AEAD crypto 函数始终导出，其余函数受 `MT_WIFI_COMMON_SUPPORT` 控制。

### 发现 3：5g-modem 位于 applications 而非 drivers

路径是 `package/mtk/applications/5g-modem/`，而非预期的 `package/mtk/drivers/5g-modem/`。该包包含 21 个子目录，覆盖驱动、拨号工具和 LuCI 应用的完整 5G 生态。当前 .config 中全部未选中。

### 发现 4：luci-app-Airpifanctrl 有安全隐患

该应用的 `fanst3`、`fanst4`、`msg` 三个路由设置了 `sysauth=false`（免认证），意味着未经登录即可调用这些接口执行系统命令（如 `os.execute("kill -9 ...")`、`os.execute("echo ... > /sys/...")`）。在当前 .config 中未选中，但如果启用需注意安全风险。

### 发现 5：luci-app-mtk 的依赖已被选中但应用本身未在 .config 中显式出现

`datconf=y` 和 `datconf-lua=y` 已在 .config 中选中，这是 `luci-app-mtk` 的唯一显式依赖。但 `luci-app-mtk` 本身未在 .config 中找到（可能被默认包含或以其他方式引用）。鉴于当前使用 MTK 私有 WiFi 驱动，此应用大概率实际安装。

### 发现 6：mt_hwifi 固件版本管理精细

`mt_hwifi/files/` 下按 SKU + 日期版本组织了多套预编译固件（如 `BE19000-20251226/` 和 `BE19000-20260311/`），可通过 `config.in` 中的 `MTK_HWIFI_FW_BE*` 选项选择。当前 .config 未启用自定义固件路径（`MTK_HWIFI_FW_HDR_SUPPORT` 等均未选中），使用 `src/bin/` 中的默认固件。

### 发现 7：当前 .config 未启用 cfg80211

`# CONFIG_MTK_WIFI7_CFG80211_SUPPORT is not set`，意味着 WiFi 驱动使用 MTK 私有 `iwpriv` 接口而非标准 cfg80211/nl80211。这与 `luci-app-mtk` 通过 `.dat` 文件配置（而非标准 UCI wireless）的设计一致。
