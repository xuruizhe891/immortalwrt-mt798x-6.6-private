# luci-app-mtwifi-cfg 与 mtwifi-cfg 精读

> 日期：2026-06-23
> 来源：代码阅读计划-24模块总览 第三层 3.4
> 文件：
> - `package/mtk/applications/luci-app-mtwifi-cfg/Makefile`
> - `package/mtk/applications/luci-app-mtwifi-cfg/root/etc/uci-defaults/luci-app-mtwifi-cfg.default`
> - `package/mtk/applications/luci-app-mtwifi-cfg/root/usr/share/luci-app-mtwifi-cfg/wireless-mtk.js` (2578 行)
> - `package/mtk/applications/luci-app-mtwifi-cfg/root/usr/share/luci-app-mtwifi-cfg/luci-mod-status.json`
> - `package/mtk/applications/luci-app-mtwifi-cfg/po/zh_Hans/mtwifi-cfg.po`
> - `package/mtk/applications/mtwifi-cfg/Makefile`
> - `package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_cfg` (848 行 Lua)
> - `package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_defs.lua` (254 行)
> - `package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_utils.lua` (149 行)
> - `package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/inspect.lua` (337 行, 第三方库)
> - `package/mtk/applications/mtwifi-cfg/files/l1util/l1util` (144 行 Lua)
> - `package/mtk/applications/mtwifi-cfg/files/l1util/l1dat_parser.lua` (293 行)
> - `package/mtk/applications/mtwifi-cfg/files/mtwifi.sh` (67 行, wifi detect 脚本)
> - `package/mtk/applications/mtwifi-cfg/files/netifd/mtwifi.sh` (136 行, netifd 驱动脚本)
> - `package/mtk/applications/mtwifi-cfg/files/hotplug/10-mtwifi-detect` (9 行)
> - `package/mtk/applications/datconf/Makefile` (datconf-lua 包定义)
> - `package/mtk/drivers/wifi-profile/Makefile` (wifi-dats + wifi-profile 包定义)
> - `package/mtk/drivers/wifi-profile/files/mt7992/l1profile.dat`
> - `package/mtk/drivers/wifi-profile/files/mt7992/mt7992.b0.dat` (2.4G band dat 模板, 459 行)
> - `package/mtk/drivers/wifi-profile/files/mt7992/mt7992.b1.dat` (5G band dat 模板, 462 行)
> - `package/mtk/drivers/wifi-profile/files/mt7992/mt7992.1.dat` (init dat, 11 行)
> - `package/network/config/wifi-scripts/files/sbin/wifi` (标准 /sbin/wifi 脚本)

## 1. 目录结构概览

### 1.1 luci-app-mtwifi-cfg

```
package/mtk/applications/luci-app-mtwifi-cfg/
├── Makefile                          # LUCI_TITLE:=LuCI support for mtwifi-cfg
├── po/zh_Hans/mtwifi-cfg.po          # 中文本地化翻译
└── root/
    ├── etc/uci-defaults/
    │   └── luci-app-mtwifi-cfg.default  # 安装后覆盖 wireless.js + network.js + status 菜单
    └── usr/share/luci-app-mtwifi-cfg/
        ├── luci-mod-status.json      # 替换 luci-mod-status 菜单 (移除 mac80211 专属的 channel_analysis)
        └── wireless-mtk.js           # 核心：2578 行 JS，替换标准 LuCI wireless 页面
```

**关键发现：luci-app-mtwifi-cfg 不是传统 LuCI 应用**。它没有 `luasrc/`（无 controller/CBI model），没有 `root/etc/config/`，没有 `root/etc/init.d/`。它的唯一作用是通过 uci-defaults 脚本：
1. **覆盖** `www/luci-static/resources/view/network/wireless.js`（用 `wireless-mtk.js` 替换标准 LuCI 无线页面）
2. **修补** `www/luci-static/resources/network.js`（正则添加 `ra[xiyez]` 和 `apcli[xiyez]` 接口名识别）
3. **替换** `luci-mod-status.json` 菜单定义（移除 channel_analysis，该功能依赖 mac80211）

### 1.2 mtwifi-cfg

```
package/mtk/applications/mtwifi-cfg/
├── Makefile                          # 依赖: +iwinfo +wifi-dats +wifi-scripts +lua-cjson +datconf-lua
└── files/
    ├── hotplug/
    │   └── 10-mtwifi-detect          # 网卡热插拔检测，触发 wifi config
    ├── l1util/
    │   ├── l1dat_parser.lua          # L1 profile 解析库 (/usr/lib/lua/)
    │   └── l1util                    # L1 profile 工具 (/sbin/l1util, 软链接 /sbin/l1dat)
    ├── mtwifi-cfg/
    │   ├── inspect.lua               # 第三方 table dump 库 (/usr/lib/lua/)
    │   ├── mtwifi_cfg                # 核心配置脚本 (/sbin/mtwifi_cfg)
    │   ├── mtwifi_defs.lua           # 定义表：dat 默认值/enc2dat 映射/国家码映射 (/usr/lib/lua/)
    │   └── mtwifi_utils.lua          # 工具函数 (/usr/lib/lua/)
    ├── mtwifi.sh                     # WiFi detect 脚本 (/lib/wifi/mtwifi.sh)
    └── netifd/
        └── mtwifi.sh                 # netifd 无线驱动脚本 (/lib/netifd/wireless/mtwifi.sh)
```

**安装路径映射（Makefile → 目标系统）：**
| 源文件 | 目标路径 |
|---|---|
| `files/netifd/mtwifi.sh` | `/lib/netifd/wireless/mtwifi.sh` |
| `files/mtwifi.sh` | `/lib/wifi/mtwifi.sh` |
| `files/mtwifi-cfg/mtwifi_cfg` | `/sbin/mtwifi_cfg` |
| `files/mtwifi-cfg/inspect.lua` | `/usr/lib/lua/inspect.lua` |
| `files/mtwifi-cfg/mtwifi_defs.lua` | `/usr/lib/lua/mtwifi_defs.lua` |
| `files/mtwifi-cfg/mtwifi_utils.lua` | `/usr/lib/lua/mtwifi_utils.lua` |
| `files/l1util/l1util` | `/sbin/l1util` |
| (符号链接) | `/sbin/l1dat → l1util` |
| `files/l1util/l1dat_parser.lua` | `/usr/lib/lua/l1dat_parser.lua` |
| `files/hotplug/10-mtwifi-detect` | `/etc/hotplug.d/net/10-mtwifi-detect` |

### 1.3 依赖包关系

```
luci-app-mtwifi-cfg
  └── mtwifi-cfg
        ├── iwinfo           (iwinfo 工具/rpcd-mod-iwinfo)
        ├── wifi-dats         (L1/L2 dat 模板文件, 来自 wifi-profile 包)
        ├── wifi-scripts      (标准 /sbin/wifi 脚本 + netifd 框架)
        ├── lua-cjson         (JSON 解析)
        └── datconf-lua       (dat 文件读写 Lua 绑定, 依赖 datconf C 库)
              └── datconf
                    └── kvcedit (key-value config 编辑器)
                          └── libkvcutil (C 库)
```

**互斥关系：** `mtwifi-cfg` 的 DEPENDS 包含 `@!PACKAGE_luci-app-mtk @!PACKAGE_wifi-profile`，即与旧的 `luci-app-mtk` + `wifi-profile` 方案互斥。

## 2. LuCI CBI 模型分析

### 2.1 控制器（controller）

**此包没有 Lua controller。** 它通过 uci-defaults 覆盖标准 LuCI 的 `view/network/wireless.js` 视图文件，直接劫持系统 → 无线（Wireless）页面。

### 2.2 CBI 模型（model/cbi）

**此包没有 Lua CBI 模型。** 所有配置 UI 在 `wireless-mtk.js` 中用 JavaScript 实现，基于 LuCI client-side `form` 框架。

#### wireless-mtk.js 结构分析（2578 行 JS）

该文件是 OpenWrt 原版 `wireless.js` 的修改版，核心改动是增加 `hwtype == 'mtwifi'` 分支。

**整体架构：**
- `renderOverview()` — 主渲染函数，创建 `form.Map('wireless')`，链式关联 `network` 和 `firewall`
- `form.GridSection('wifi-device')` — 无线概览表格，radio 设备和 wifi-iface 混合显示
- `s.addModalOptions()` — 编辑模态框，根据 `hwtype` 分为 `mac80211` / `mtwifi` 两条路径

**自定义表单控件：**

| 控件类 | 功能 | 说明 |
|---|---|---|
| `CBIWifiFrequencyValue` | Mode/Band/Channel/Width 联动选择器 | 通过 rpc `iwinfo.freqlist` 获取频率列表，根据 hwmode（a/b/g/n/ac/ax/be）动态切换 Band 和 Channel 选项 |
| `CBIWifiTxPowerValue` | 发射功率选择器 | rpc `iwinfo.txpowerlist` 获取功率列表 |
| `CBIWifiCountryValue` | 国家码选择器 | rpc `iwinfo.countrylist` 获取国家列表，验证 ISO 3166 alpha2 格式 |

#### 设备级（wifi-device）配置项 — mtwifi 分支

| Tab | uci 选项 | 类型 | 约束/默认值 | 说明 |
|---|---|---|---|---|
| General | `_wifistat_modal` | DummyValue | — | 状态显示（信号/SSID/BSSID/Channel/TxPower） |
| General | `_toggle` | Button | — | 启用/禁用无线 |
| General | `_freq` | CBIWifiFrequencyValue | — | 频率/模式/带宽联动选择器（写入 htmode + channel） |
| Advanced | `country` | CBIWifiCountryValue | 验证 `^[A-Z0-9][A-Z0-9]$` | 国家码 |
| Advanced | `noscan` | Flag | default=disabled, depends: `_freq` 含 `2g` | 强制 40MHz 模式 |
| Advanced | `mu_beamformer` | Flag | default=disabled, depends: HE/VHT/EHT | MU-MIMO |
| Advanced | `twt` | ListValue | `''`/`'1'`/`'2'`, depends: HE/EHT | Target Wake Time |
| Advanced | `whnat` | Flag | default=enabled | 无线硬件 NAT 加速 |
| Advanced | `beacon_int` | Value | range(20,999), placeholder=100, depends: `dbdc_main==1` | Beacon 间隔 |
| Advanced | `txpower` | Value | range(1,100), placeholder=100 | 最大发射功率 |
| Advanced | `he_bss_color` | Value | `or("",range(0,63))`, rmempty=true | BSS Color (v8.1 新增) |

#### 接口级（wifi-iface）配置项 — mtwifi 分支

| Tab | uci 选项 | 类型 | 约束/默认值 | 说明 |
|---|---|---|---|---|
| General | `mode` | ListValue | `ap` 或 `sta`（根据当前 ifmode） | 工作模式 |
| General | `ssid` | Value | maxlength(32), depends: ap/sta | ESSID |
| General | `network` | NetworkSelect | multiple, novirtual | 关联的网络接口 |
| General | `bssid` | Value | macaddr, depends: sta | BSSID |
| General | `hidden` | Flag | depends: ap | 隐藏 SSID |
| General | `mlo` | Flag | default=disabled, depends: ap | 启用 MLO (Multi-Link Operation) |
| General | `wmm` | Flag | default=enabled, depends: ap | WMM 模式 |
| Encryption | `encryption` | ListValue | depends: ap/sta | 加密模式（见下表） |
| Encryption | `cipher` | ListValue | depends: encryption | 加密套件（auto/ccmp/gcmp256, **不含 TKIP**） |
| Encryption | `_wpa_key` | Value(密码) | wpakey, depends: psk/sae | WPA 密钥 |
| MAC-Filter | `macfilter` | ListValue | `''`/`allow`/`deny`, depends: ap | MAC 地址过滤 |
| MAC-Filter | `maclist` | DynamicList | macaddr, depends: macfilter | MAC 列表 |
| Advanced | `isolate` | Flag | depends: ap | 隔离客户端 |
| Advanced | `macaddr` | Value | macaddr, depends: ap/sta | 覆盖 MAC 地址 |
| Advanced | `ieee80211k` | Flag | default=enabled, depends: ap | 802.11k |
| Advanced | `bss_transition` | Flag | depends: ap | BSS Transition (802.11v) |
| Advanced | `wpa_group_rekey` | Value | uinteger, placeholder=3600, depends: ap | GTK 重密钥间隔 |
| Advanced | `kicklow` | Value | range(-100,0), placeholder=0, depends: ap | 弱信号剔除阈值 |
| Advanced | `assocthres` | Value | range(-100,0), placeholder=0, depends: ap | 弱信号接入阈值 |
| Advanced | `frag` | Value | min(256), placeholder=2346, depends: ap | 分片阈值 |
| Advanced | `rts` | Value | uinteger, placeholder=2347, depends: ap | RTS/CTS 阈值 |
| Advanced | `dtim_period` | Value | range(1,255), placeholder=1, depends: ap | DTIM 间隔 |
| Advanced | `mumimo_dl` | Flag | default=disabled, depends: ap | 下行 MU-MIMO |
| Advanced | `mumimo_ul` | Flag | default=disabled, depends: ap | 上行 MU-MIMO |
| Advanced | `ofdma_dl` | Flag | default=enabled, depends: ap | 下行 OFDMA |
| Advanced | `ofdma_ul` | Flag | default=enabled, depends: ap | 上行 OFDMA |
| Advanced | `amsdu` | Flag | default=enabled, depends: ap | A-MSDU 聚合 |
| Advanced | `autoba` | Flag | default=enabled, depends: ap | 自动 Block ACK |
| Advanced | `uapsd` | Flag | default=enabled, depends: ap | U-APSD 省电 |

#### mtwifi 加密模式选项

| uci encryption 值 | 显示名 | 安全级别 | 适用条件 |
|---|---|---|---|
| `sae` | WPA3-SAE | strong | 所有 band |
| `owe` | OWE | open | 所有 band |
| `psk2` | WPA2-PSK | strong | 非 6g band |
| `psk` | WPA-PSK | weak | 非 6g band |
| `psk-mixed` | WPA-PSK/WPA2-PSK Mixed | medium | 非 6g band, 仅 ap 模式 |
| `sae-mixed` | WPA2-PSK/WPA3-SAE Mixed | strong | 非 6g band, 仅 ap 模式 |
| `none` | No Encryption | open | 所有 band |

**关键差异（mtwifi vs mac80211）：**
- mtwifi **不支持** WEP、WPA-EAP、802.11r、802.11w、mesh、adhoc、monitor、WDS 等高级模式
- mtwifi **不支持** TKIP 加密套件（代码注释说明闭源驱动对 TKIP 支持不稳定）
- mtwifi **支持** MLO（Multi-Link Operation，Wi-Fi 7 特性）
- mtwifi **支持** mumimo_dl/ul, ofdma_dl/ul, amsdu, autoba, uapsd 等 BE 专属特性
- mtwifi **限制** 每个 radio 至少保留 1 个 AP BSS，最多 16 个 MBSSID
- mtwifi 的 signal 显示固定 100%（不获取实际信号强度），noise 不显示

### 2.3 视图模板（view）

无独立视图模板。`wireless-mtk.js` 本身就是 view 文件（`view/network/wireless.js`），使用 LuCI client-side `form` / `dom` / `poll` / `rpc` / `uci` / `network` / `firewall` 等 JS 模块。

## 3. uci → dat 转换链路

### 3.1 uci 配置项清单

#### wifi-device section（设备级）

| uci 选项 | 类型 | 说明 | 对应 dat 参数 |
|---|---|---|---|
| `type` | string | 固定 `mtwifi` | — |
| `phy` | string | 主接口名 (如 `ra0`) | — |
| `band` | string | `2g`/`5g`/`6g` | `WirelessMode` |
| `dbdc_main` | boolean | 是否 DBDC 主 band | 芯片级配置控制 |
| `channel` | string | `auto` 或数字 | `Channel`, `AutoChannelSelect` |
| `txpower` | int | 1-100 | `TxPower`, `PERCENTAGEenable` |
| `htmode` | string | `EHT20`/`EHT40`/`EHT80`/`EHT160`/`EHT320`/`HE*`/`VHT*`/`HT*` | `WirelessMode`, `HT_BW`, `VHT_BW` |
| `country` | string | 2 字母国家码 | `CountryCode`, `CountryRegion`, `CountryRegionABand` |
| `mu_beamformer` | boolean | MU-MIMO | `ETxBfEnCond`, `MUTxRxEnable`, `ITxBfEn` |
| `noscan` | boolean | 强制 40MHz | `HT_BSSCoexistence` |
| `serialize` | boolean | 串行化（detect 脚本设） | — |
| `twt` | string | `''`/`'1'`/`'2'` | `TWTSupport` |
| `whnat` | boolean | 硬件 NAT | `WHNAT` (芯片级) |
| `beacon_int` | int | Beacon 间隔 | `BeaconPeriod` (芯片级) |
| `he_bss_color` | int | 0-63 | `BSSColorValue` |
| `disabled` | boolean | 禁用设备 | — |

#### wifi-iface section（接口级）

| uci 选项 | 类型 | 说明 | 对应 dat 参数 |
|---|---|---|---|
| `device` | string | 关联的 wifi-device | — |
| `mode` | string | `ap`/`sta` | `ApCliEnable` (sta), BSSID 计数 (ap) |
| `ssid` | string | SSID | `SSID{idx}` |
| `key` | string | WPA 密钥 | `WPAPSK{idx}` (ap) / `ApCliWPAPSK` (sta) |
| `encryption` | string | 加密模式[+cipher] | `AuthMode`, `EncrypType` (via enc2dat) |
| `hidden` | boolean | 隐藏 SSID | `HideSSID` |
| `mlo` | boolean | MLO | `MldGroup` |
| `wmm` | boolean | WMM | `WmmCapable` |
| `isolate` | boolean | 客户端隔离 | `NoForwarding` |
| `macaddr` | string | 覆盖 MAC | `MacAddress` / `MacAddress{idx}` |
| `ieee80211k` | boolean | 802.11k | `RRMEnable` |
| `bss_transition` | boolean | 802.11v BSS Transition | `WNMEnable` |
| `wpa_group_rekey` | int | GTK 重密钥间隔 | `RekeyInterval` |
| `macfilter` | string | `''`/`allow`/`deny` | `AccessPolicy{idx-1}` |
| `maclist` | list | MAC 列表 | `AccessControlList{idx-1}` |
| `frag` | int | 分片阈值 | `FragThreshold` |
| `rts` | int | RTS 阈值 | `RTSThreshold` |
| `dtim_period` | int | DTIM 间隔 | `DtimPeriod` |
| `mumimo_dl` | boolean | 下行 MU-MIMO | `PpMuMimoDlEnable` (BE) / `MuMimoDlEnable` (AX) |
| `mumimo_ul` | boolean | 上行 MU-MIMO | `PpMuMimoUlEnable` (BE) / `MuMimoUlEnable` (AX) |
| `ofdma_dl` | boolean | 下行 OFDMA | `PpOfdmaDlEnable` (BE) / `MuOfdmaDlEnable` (AX) |
| `ofdma_ul` | boolean | 上行 OFDMA | `PpOfdmaUlEnable` (BE) / `MuOfdmaUlEnable` (AX) |
| `amsdu` | boolean | A-MSDU | `HT_AMSDU` |
| `autoba` | boolean | 自动 Block ACK | `HT_AutoBA` |
| `uapsd` | boolean | U-APSD | `APSDCapable` |
| `kicklow` | int | 弱信号剔除阈值 | iwpriv `KickStaRssiLow` |
| `assocthres` | int | 弱信号接入阈值 | iwpriv `AssocReqRssiThres` |
| `disabled` | boolean | 禁用接口 | — |
| `bssid` | string | 目标 BSSID (sta) | `ApCliBssid` |
| `network` | string | 关联网络 | — |

### 3.2 dat 参数映射表

#### enc2dat 加密映射表（mtwifi_defs.lua）

| uci encryption | dat AuthMode | dat EncrypType |
|---|---|---|
| `none` | `OPEN` | `NONE` |
| `sae` / `sae+ccmp` | `WPA3PSK` | `AES` |
| `sae+gcmp256` | `WPA3PSK` | `GCMP256` |
| `sae-mixed` / `sae-mixed+ccmp` | `WPA2PSKWPA3PSK` | `AES` |
| `sae-mixed+gcmp256` | `WPA2PSKWPA3PSK` | `GCMP256` |
| `psk2` / `psk2+ccmp` / `psk2+aes` | `WPA2PSK` | `AES` |
| `psk2+tkip` | `WPA2PSK` | `TKIP` |
| `psk2+tkip+ccmp` / `psk2+tkip+aes` | `WPA2PSK` | `TKIPAES` |
| `psk2+gcmp256` | `WPA2PSK` | `GCMP256` |
| `psk` / `psk+ccmp` / `psk+aes` | `WPAPSK` | `AES` |
| `psk+tkip` | `WPAPSK` | `TKIP` |
| `psk+tkip+ccmp` / `psk+tkip+aes` | `WPAPSK` | `TKIPAES` |
| `psk-mixed` / `psk-mixed+ccmp` / `psk-mixed+aes` | `WPAPSKWPA2PSK` | `AES` |
| `psk-mixed+tkip` | `WPAPSKWPA2PSK` | `TKIP` |
| `psk-mixed+tkip+ccmp` / `psk-mixed+tkip+aes` | `WPAPSKWPA2PSK` | `TKIPAES` |
| `psk-mixed+gcmp256` | `WPAPSKWPA2PSK` | `GCMP256` |
| `owe` | `OWE` | `AES` |
| `owe+gcmp256` | `OWE` | `GCMP256` |

#### WirelessMode 映射表

| band | htmode 前缀 | WirelessMode | 含义 |
|---|---|---|---|
| 2g | (默认) | 9 | PHY_11BGN_MIXED |
| 2g | HE | 16 | PHY_11AX_24G |
| 2g | EHT | 22 | PHY_11BE_24G |
| 5g | (默认) | 15 | PHY_11VHT_N_MIXED |
| 5g | HE | 17 | PHY_11AX_5G |
| 5g | EHT | 23 | PHY_11BE_5G |
| 6g | HE | 18 | PHY_11AX_6G |
| 6g | EHT | 24 | PHY_11BE_6G |

#### 带宽映射表

| htmode 带宽 | HT_BW | VHT_BW | HT_BSSCoexistence |
|---|---|---|---|
| 20 | 0 | 0 | — |
| 40 | 1 | 0 | noscan=1→0, 否则→1 |
| 80 | 1 | 1 | — |
| 160 | 1 | 2 | — |

#### 芯片级 dat 参数（defs.chip_cfgs）

| uci 选项 | dat 参数 | 默认值 | 说明 |
|---|---|---|---|
| `beacon_int` | `BeaconPeriod` | 100 | 仅 dbdc_main 设备写入 |
| `whnat` | `WHNAT` | 1 | 写入当前设备 + DBDC 配对设备的 dat |

#### 重装驱动触发条件（defs.reinstall_cfgs）

以下 dat 参数变化时需要 rmmod + modprobe 重新加载驱动：
- `BssidNum`, `WHNAT`, `E2pAccessMode`, `BSSColorValue`
- `HT_RxStream`, `HT_TxStream`, `WdsEnable`

### 3.3 dat 生成/更新触发逻辑

**完整触发链路：**

```
LuCI Save & Apply
  → uci commit wireless
  → ubus call network reload
  → netifd 调用 /lib/netifd/wireless/mtwifi.sh drv_mtwifi_setup()
  → drv_mtwifi_setup() 构建 JSON, pipe 到 /sbin/mtwifi_cfg setup
  → mtwifi_cfg setup 从 stdin 读 JSON
  → 加载 L1 profile (l1dat_parser.load_l1_profile)
  → 根据 devname 找到 profile_path (如 /etc/wireless/mediatek/mt7992.b0.dat)
  → load_profile() 用 datconf.openfile 读取当前 dat 全部键值
  → 按顺序写入 dat 参数:
      1. BssidNum = 4 (硬编码!)
      2. WirelessMode (根据 band + htmode)
      3. HT_BW / VHT_BW / HT_BSSCoexistence (根据 htmode 带宽)
      4. ApCli* 参数 (sta 模式)
      5. 芯片级参数 (beacon_int, whnat)
      6. CountryCode / CountryRegion / CountryRegionABand
      7. Channel / AutoChannelSelect
      8. TxPower / PERCENTAGEenable
      9. ETxBfEnCond / MUTxRxEnable / ITxBfEn (mu_beamformer)
      10. TWTSupport
      11. BSSColorValue (v8.1 新增)
      12. 重置所有 vif_cfgs 到默认值 (token_set 方式)
      13. 遍历 wifi-iface, 逐 BSS 写入: SSID/WPAPSK/NoForwarding/HideSSID/MldGroup/
          MacAddress/WmmCapable/RRMEnable/RekeyInterval/HT_AMSDU/HT_AutoBA/APSDCapable/
          RTSThreshold/FragThreshold/DtimPeriod/WirelessMode/WNMEnable/
          MU-MIMO/OFDMA 参数 (BE vs AX 不同键)/HT_BAWinSize/
          AccessPolicy/AccessControlList/
          AuthMode/EncrypType/PMF 参数/RekeyMethod
  → diff_cfg() 对比修改前后 dat
  → save_profile() 用 datconf 保存 dat 文件 + sync
  → 判断是否需要 reinstall (reinstall_cfgs 中的键变化)
  → mtwifi_down() (ifconfig down 所有相关 vif)
  → mtwifi_reinstall() 如果需要 (rmmod mt_wifi + modprobe)
  → mtwifi_up() (ifconfig up 所有相关 vif)
  → mtwifi_cfg_iwpriv_hook() (iwpriv 设置 kicklow/assocthres/apcli auto-connect)
```

## 4. init 脚本分析

### 4.1 start/stop/restart 逻辑

**此包没有独立的 init.d 脚本。** WiFi 的启动/停止完全由标准 OpenWrt `/sbin/wifi` 脚本和 netifd 驱动。

#### /sbin/wifi 脚本关键路径（wifi-scripts 包提供）

| 命令 | 调用链 | 说明 |
|---|---|---|
| `wifi up [dev]` | `wifi_updown enable` → `ubus_wifi_cmd down` → `ubus call network reload` → `scan_wifi` → `ubus_wifi_cmd up` | 先 down 再 up |
| `wifi down [dev]` | `wifi_updown disable` → `ubus_wifi_cmd down` | 仅 down |
| `wifi reconf [dev]` | `wifi_updown reconf` → `ubus call network reload` → `ubus_wifi_cmd reconf` | 重新配置 |
| `wifi reload [dev]` | `ubus call network reload` → `wifi_reload_legacy` | 重新加载 |
| `wifi config` | `ucode wifi-detect.uc` → `ucode mac80211.uc` → `detect_mtwifi()` | 硬件检测生成 /etc/config/wireless |

#### detect_mtwifi() 逻辑（/lib/wifi/mtwifi.sh）

1. 检查 `/sys/module/mt_wifi` 是否存在
2. 调用 `l1util list` 获取设备列表
3. 对每个未配置的设备：
   - 用 `l1util get` 获取 main_ifname, subidx, band
   - 根据 band 设置默认 htmode（2g: EHT40, 5g: EHT160, 6g: EHT160）
   - 设置默认 SSID（ImmortalWrt-2.4G/5G/6G）
   - uci batch 写入 wifi-device + 默认 wifi-iface
   - uci commit wireless

#### netifd 驱动脚本 (/lib/netifd/wireless/mtwifi.sh)

```
drv_mtwifi_setup(dev):
  1. ubus wait_for network.interface.lan
  2. lock /tmp/mtwifi.lock
  3. l1util get $dev ext_ifname → AP 接口前缀 (如 ra)
  4. l1util get $dev apcli_ifname → APCLI 接口前缀 (如 apcli)
  5. 为每个 AP interface 分配 ifname (ra0, ra1, ... ra15)
  6. 为每个 STA interface 分配 ifname (apcli0)
  7. json_dump | /sbin/mtwifi_cfg setup   ← 核心调用
  8. for_each_interface: wireless_add_vif 注册到 netifd
  9. wireless_set_up
  10. lock -u

drv_mtwifi_teardown(dev):
  1. lock /tmp/mtwifi.lock
  2. /sbin/mtwifi_cfg down "$dev"
  3. lock -u
```

**netifd 配置声明：**
```c
drv_mtwifi_init_device_config():
  config_add_int txpower beacon_int he_bss_color
  config_add_boolean mu_beamformer dbdc_main whnat
  config_add_string country twt

drv_mtwifi_init_iface_config():
  config_add_string ssid macfilter bssid kicklow assocthres macaddr
  config_add_boolean mlo wmm hidden isolate ieee80211k bss_transition
  config_add_int wpa_group_rekey frag rts dtim_period
  config_add_array maclist
  config_add_boolean mumimo_dl mumimo_ul ofdma_dl ofdma_ul amsdu autoba uapsd
```

### 4.2 WiFi 重启链路

**hotplug 自动检测链路：**

```
内核加载 mt_wifi 模块 → 产生 ra* 网卡
  → /etc/hotplug.d/net/10-mtwifi-detect 触发
  → 检查 ACTION=add && INTERFACE 以 ra 开头
  → 如果 /etc/config/wireless 不存在: need_up=1
  → /sbin/wifi config (调用 detect_mtwifi 生成 uci 配置)
  → 如果 need_up: /sbin/wifi up
```

## 5. mtwifi-cfg 核心功能

### 5.1 dat 文件解析/生成

**L1 Profile 解析（l1dat_parser.lua）：**
- 文件路径：`/etc/wireless/l1profile.dat`
- 解析 `INDEX0=MT7992`, `INDEX0_main_ifname=ra0;rai0` 等键值对
- 支持 DBDC：`main_ifname=ra0;rai0` 分号分隔两个 band 的接口
- 构建三层索引：
  - `devs[数字]` — 按序号的设备列表
  - `devs.ifname_ridx[ifname]` — 按接口名快速查找（含 ext/apcli/wds/mesh 变体）
  - `devs.devname_ridx[devname]` — 按设备名查找（如 `MT7992_1_1`）
- 每个设备包含：`profile_path`（dat 文件路径）、`main_ifname`、`ext_ifname`、`apcli_ifname`、`wds_ifname`、`mesh_ifname`、`nvram_zone`、`INDEX`、`mainidx`、`subidx` 等

**dat 文件读写（通过 datconf Lua 绑定）：**
```lua
-- 读取
cfgobj = datconf.openfile(path)
cfgs = cfgobj:getall()
cfgobj:close()

-- 写入
datobj = datconf.openfile(path)
datobj:merge(cfgs)   -- 合并键值
datobj:close(true)   -- true = 保存
os.execute("sync")
```

**dat 模板文件结构（MT7992 为例）：**
- `/etc/wireless/l1profile.dat` — L1 profile，定义设备→dat 文件映射
- `/etc/wireless/mediatek/mt7992.1.dat` — 初始化 dat（含 `WHNAT=1`, `E2pAccessMode=2` 等芯片级参数）
- `/etc/wireless/mediatek/mt7992.b0.dat` — 2.4G band dat 模板（459 行，含所有 BSS 参数）
- `/etc/wireless/mediatek/mt7992.b1.dat` — 5G band dat 模板（462 行）

**DBDC 模式下的 dat 文件映射（l1profile.dat）：**
```
INDEX0=MT7992
INDEX0_profile_path=mt7992.b0.dat;mt7992.b1.dat   ← 分号分隔两个 band
INDEX0_main_ifname=ra0;rai0                         ← ra0=2.4G, rai0=5G
INDEX0_ext_ifname=ra;rai
INDEX0_apcli_ifname=apcli;apclii
INDEX0_nvram_zone=dev00;dev01
```

### 5.2 profile 选择

**设备名格式：** `INDEX_mainidx_subidx`
- `MT7992_1_1` — MT7992 芯片，第 1 张卡，第 1 个 band（2.4G）
- `MT7992_1_2` — MT7992 芯片，第 1 张卡，第 2 个 band（5G）

**l1util 工具命令：**
| 命令 | 功能 |
|---|---|
| `l1util list` | 列出所有设备名 |
| `l1util get <dev> <prop>` | 获取设备属性（main_ifname, ext_ifname, band, profile_path 等） |
| `l1util if2zone <ifname>` | 接口名 → nvram zone |
| `l1util if2dat <ifname>` | 接口名 → dat 文件路径 |
| `l1util zone2if <zone>` | zone → 接口名集合 |
| `l1util idx2if <idx>` | 序号 → 接口名 |
| `l1util if2dbdcidx <ifname>` | 接口名 → DBDC 子序号 |

### 5.3 配置验证

**mtwifi_cfg setup 中的验证：**

| 检查项 | 失败处理 |
|---|---|
| `l1dat.devname_ridx[devname]` 不存在 | 直接 return |
| dat profile 打开失败 | syslog err, return |
| vif_num == 0 | syslog err "not valid vif found", return |
| bssid_num > 16 (max_mbssid) | syslog err "too many vifs", return |
| apcli_num > 1 | syslog err "only support one apcli"（继续执行） |
| htmode 不是 string | syslog err "invalid htmode", return |
| 无法解析带宽 | syslog err "invalid bandwidth", return |
| WirelessMode 为 nil | syslog err "invalid wireless mode", return |
| encryption 不在 enc2dat 表中 | **v8.1 nil-guard**：回退到 OPEN, 写日志告警 |

**LuCI 端验证（wireless-mtk.js）：**
- 至少保留 1 个 AP BSS（handleRemove 检查）
- 最多 16 个 MBSSID（handleAdd 检查）
- ssid maxlength(32)
- txpower range(1,100)
- he_bss_color range(0,63)
- country 验证 `^[A-Z0-9][A-Z0-9]$`
- kicklow range(-100,0)
- assocthres range(-100,0)

### 5.4 多 BSS 管理

**BSS 编号机制：**
- dat 文件中 BSS 相关参数使用分号分隔的多值格式（如 `AuthMode=WPA2PSK;OPEN`）
- 或使用后缀编号（如 `SSID1=xxx`, `SSID2=yyy`, `WPAPSK1=xxx`）
- `set_dat(dats, apidx, dat, cfg)` — 使用 `token_set` 写入分号分隔的第 N 个值
- `set_idx_dat(dats, apidx, dat, cfg)` — 写入带后缀编号的键（apidx=0 时无后缀）

**BSS 参数写入流程：**
1. 先重置所有 vif_cfgs 到默认值（为每个 BSS 填充默认值）
2. 重置 vif_cfgs_idx（SSID, WPAPSK, RADIUS_Key）为空
3. 重置 vif_mac 和 vif_acl
4. 遍历 wifi-iface，按 ap 模式顺序分配 apidx（1 开始）
5. 每个 AP BSS 写入：SSID, WPAPSK, NoForwarding, HideSSID, MldGroup, MacAddress, WmmCapable, RRMEnable, RekeyInterval, HT_AMSDU, HT_AutoBA, APSDCapable, RTSThreshold, FragThreshold, DtimPeriod, WirelessMode, WNMEnable, MU-MIMO/OFDMA, HT_BAWinSize, ACL, AuthMode/EncrypType/PMF

**BssidNum 硬编码为 4**（第 429 行 `dats.BssidNum = 4`），不随实际 BSS 数量变化。

**STA（ApCli）管理：**
- 最多 1 个 ApCli（`MTWIFI_MAX_APCLI_IDX=0`）
- ApCli 参数写入 dat 的 `ApCli*` 前缀字段（非分号分隔）
- ApCli MAC Repeater 在指定 BSSID 时启用

## 6. WiFi 重启完整链路

```
┌─────────────────────────────────────────────────────────────────────┐
│                        LuCI Web 界面                                 │
│  wireless-mtk.js → form.Map('wireless').save()                      │
│  → uci.set('wireless', ...) 写入配置                                 │
│  → uci.commit('wireless') 提交到 /etc/config/wireless                │
│  → ui.changes.apply() → ubus call network reload                    │
└──────────────────────────┬──────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────────────┐
│                     netifd (网络守护进程)                             │
│  收到 network.reload → 重新加载 wireless 配置                        │
│  → 调用 /lib/netifd/wireless/mtwifi.sh drv_mtwifi_setup(dev)        │
└──────────────────────────┬──────────────────────────────────────────┘
                           │
                           ▼
┌─────────────────────────────────────────────────────────────────────┐
│              /lib/netifd/wireless/mtwifi.sh                         │
│  1. ubus wait_for network.interface.lan                             │
│  2. lock /tmp/mtwifi.lock                                           │
│  3. l1util get $dev ext_ifname → 接口前缀                           │
│  4. 为每个 AP/STA interface 分配 ifname (ra0/ra1/.../apcli0)        │
│  5. json_dump | /sbin/mtwifi_cfg setup   ←─── 核心调用 ──────────┐  │
│  6. wireless_add_vif 注册接口到 netifd                            │  │
│  7. wireless_set_up                                               │  │
│  8. lock -u                                                       │  │
└────────────────────────────────────────────────────────────────────┼──┘
                           │                                           │
                           ▼                                           ▼
┌──────────────────────────────────────────────────────────┐  ┌─────────────────────────────────────────┐
│              /sbin/mtwifi_cfg setup                      │  │  (并行) /sbin/mtwifi_cfg down          │
│  1. 从 stdin 读 JSON (cjson.decode)                      │  │  遍历 /sys/class/net/ 下所有接口        │
│  2. l1dat_parser.load_l1_profile("/etc/wireless/         │  │  对属于该设备的 UP 接口 ifconfig down   │
│     l1profile.dat")                                      │  │  返回被 down 的接口列表                  │
│  3. dev = l1dat.devname_ridx[devname]                    │  └─────────────────────────────────────────┘
│  4. profile = dev.profile_path (如 mt7992.b0.dat)        │
│  5. dats = load_profile(profile) — 读取当前 dat           │
│  6. dats_orig = load_profile(profile) — 保存原始副本      │
│                                                          │
│  7. === uci → dat 转换 ===                               │
│     7a. BssidNum = 4 (硬编码)                            │
│     7b. WirelessMode (band + htmode → 9/15/16/17/22/23/24)│
│     7c. HT_BW / VHT_BW (htmode 带宽)                     │
│     7d. ApCli* 参数 (sta 模式)                           │
│     7e. set_chip_cfg (beacon_int, whnat — 芯片级)        │
│     7f. CountryCode / CountryRegion                      │
│     7g. Channel / AutoChannelSelect                      │
│     7h. TxPower / PERCENTAGEenable                       │
│     7i. ETxBfEnCond / MUTxRxEnable (mu_beamformer)       │
│     7j. TWTSupport                                       │
│     7k. BSSColorValue (v8.1 he_bss_color)                │
│     7l. 重置 vif_cfgs 到默认值                           │
│     7m. 遍历 wifi-iface, 逐 BSS 写入所有参数              │
│                                                          │
│  8. cfg_diff = diff_cfg(dats_orig, dats)                 │
│  9. save_profile(dats, profile) — 保存 dat + sync        │
│                                                          │
│  10. === 驱动重载决策 ===                                │
│      如果 reinstall_cfgs 中的键变化:                     │
│        → mtwifi_reinstall() (rmmod + modprobe mt_wifi)   │
│      否则:                                               │
│        → mtwifi_down() + mtwifi_up() (ifconfig)          │
│                                                          │
│  11. mtwifi_cfg_iwpriv_hook()                            │
│      → iwpriv set KickStaRssiLow (kicklow)               │
│      → iwpriv set AssocReqRssiThres (assocthres)         │
│      → iwpriv set ApCliEnable=1 + ApCliAutoConnect=3     │
└──────────────────────────────────────────────────────────┘
```

### DBDC 特殊处理

当设备为 DBDC（双 band 共享一个芯片）时：
1. `set_chip_cfg()` 将芯片级参数（WHNAT, BeaconPeriod）同时写入两个 band 的 dat 文件
2. 重装驱动时：先 down 所有 DBDC 设备 → reinstall → up 当前设备 → 异步 up 其他设备（`/sbin/wifi up <dev>`，带 30s 锁等待超时）
3. 非重装但有配置变化时：down 所有 DBDC band 的 vif → up 所有 DBDC band（通过 `restore_vifs` 恢复）

### 重装驱动判断（reinstall_cfgs）

以下 dat 参数变化时需要完整 rmmod + modprobe：
- `BssidNum` — BSS 数量变化
- `WHNAT` — 硬件 NAT 开关
- `E2pAccessMode` — EEPROM 访问模式
- `BSSColorValue` — BSS Color
- `HT_RxStream` / `HT_TxStream` — MIMO 流数
- `WdsEnable` — WDS 开关

如果 `mt_wifi` 模块是内置的（非模块化），无法 rmmod，打印错误日志要求重启设备。

## 7. 默认 uci 配置

### detect_mtwifi() 生成的默认值

| band | htmode | channel | ssid | noscan (htbsscoex) |
|---|---|---|---|---|
| 2g | EHT40 | auto | ImmortalWrt-2.4G | 1 (允许共存) |
| 5g | EHT160 | 36 | ImmortalWrt-5G | 0 |
| 6g | EHT160 | (未设) | ImmortalWrt-6G | 0 |

**所有 band 共用默认值：**
- `type=mtwifi`
- `txpower=100`
- `country=US`
- `mu_beamformer=1`
- `serialize=1`
- `dbdc_main=1` (subidx=1) 或 `0` (subidx=2)
- 默认 wifi-iface: `network=lan`, `mode=ap`, `encryption=none`

### dat 模板默认值（mt7992.b0.dat / b1.dat）

| dat 参数 | b0 (2.4G) | b1 (5G) | 说明 |
|---|---|---|---|
| `WirelessMode` | 22 (BE_24G) | 23 (BE_5G) | 默认 BE 模式 |
| `Channel` | 6 | 36 | |
| `HT_BW` | 1 | 1 | 40MHz |
| `VHT_BW` | 0 | 2 | 2.4G: 20MHz, 5G: 160MHz |
| `BssidNum` | 4 | 4 | |
| `AuthMode` | `WPA2PSKWPA3PSK;OPEN` | `WPA2PSK` | b0: BSS1=WPA2/3混合, BSS2=开放 |
| `EncrypType` | `AES;NONE` | `AES` | |
| `CountryCode` | US | US | |
| `CountryRegion` | 0 | 0 | |
| `CountryRegionABand` | 9 | 9 | |
| `HT_BAWinSize` | 1024;1024 | 1024 | BE 模式下 |
| `BSSColorValue` | 255 | 255 | 255 = 驱动自动选择 |
| `TWTSupport` | 3 | 3 | |
| `MldGroup` | 1;0 | 1 | BSS1 启用 MLO |
| `WHNAT` | (在 mt7992.1.dat 中 = 1) | (同左) | 芯片级 |
| `E2pAccessMode` | 2 | 2 | |
| `SSID1` | AP_MTK_MT7992_5040_2G | AP_MTK_MT7992_5040_5G | 模板默认 SSID |
| `WPAPSK1` | 12345678 | 12345678 | 模板默认密码 |

## 8. 编译/运行时影响分析

### 编译时

1. **luci-app-mtwifi-cfg** — 纯架构无关包（`LUCI_PKGARCH:=all`），依赖 `mtwifi-cfg` 和 `rpcd-mod-iwinfo`。编译产物为 JS/JSON/po 文件，无二进制。
2. **mtwifi-cfg** — 纯脚本包，无编译步骤（`Build/Compile` 为空）。依赖 `datconf-lua`（提供 `datconf.so` Lua 模块）、`lua-cjson`（JSON 解析）、`wifi-dats`（dat 模板文件）、`wifi-scripts`（标准 /sbin/wifi）。
3. **datconf-lua** — C 库 `datconf.so`，通过 CMake 编译，安装到 `/usr/lib/lua/datconf.so`。
4. **wifi-dats** — 根据编译配置选择 MT7990/MT7992/MT7993 的 dat 模板，安装到 `/etc/wireless/`。

### 运行时

1. **首次启动**：`/etc/hotplug.d/net/10-mtwifi-detect` 在 `ra*` 网卡出现时触发 `wifi config`，调用 `detect_mtwifi()` 生成 `/etc/config/wireless`。
2. **LuCI 界面**：用户通过 `wireless-mtk.js` 修改配置 → uci commit → netifd reload → `mtwifi_cfg setup` → dat 更新 → 驱动重载。
3. **/tmp/mtwifi.lock**：串行化同一设备的 setup/teardown 操作，防止并发冲突。
4. **/tmp/mtwifi.log**：mtwifi_cfg 的调试日志（通过 `utils.log2file` 写入）。
5. **/tmp/mtwifi-defer-*.log** 和 **/tmp/mtwifi-defer-*.failed**：DBDC 模式下异步恢复其他 band 的日志和失败标记。

### 潜在问题

1. **BssidNum 硬编码为 4**（mtwifi_cfg 第 429 行）——即使用户只配了 1 个 BSS，dat 中仍写 BssidNum=4。这是有意行为：保持与 dat 模板一致，多余的 BSS slot 为空。
2. **serialize=1**（detect 脚本设置）——在 uci 中设置但 mtwifi_cfg 未读取使用，可能由驱动直接读取或遗留。
3. **v8.1 新增 he_bss_color**：UCI 字段名与闭源固件和 netifd `config_add_int` 一致，取值 1-63 覆盖 dat，留空/0 时保持 dat 模板默认 255（驱动自动选择）。
4. **enc2dat nil-guard**（v8.1 新增）：当用户选了 enc2dat 表未覆盖的 encryption+cipher 组合（如 sae+tkip），回退到 OPEN 并写日志告警，避免 Lua nil index 崩溃。

## 9. 排障索引

| 症状 | 检查文件/命令 | 可能原因 |
|---|---|---|
| WiFi 页面打不开 | `ls /www/luci-static/resources/view/network/wireless.js` | uci-defaults 脚本未执行或路径不存在 |
| 接口名不识别 | `grep 'ra\[xiyez\]' /www/luci-static/resources/network.js` | network.js 补丁未应用 |
| 无 /etc/config/wireless | `ls /sys/module/mt_wifi`, `l1util list` | 驱动未加载或 L1 profile 缺失 |
| WiFi 不启动 | `logread | grep mtwifi`, `cat /tmp/mtwifi.log` | mtwifi_cfg setup 失败 |
| dat 文件未更新 | `cat /etc/wireless/mediatek/mt7992.b0.dat` | mtwifi_cfg save_profile 失败 |
| 驱动重装失败 | `ls /sys/module/mt_wifi` (检查是否内置) | mt_wifi 编译为 built-in 无法 rmmod |
| DBDC 另一 band 不恢复 | `ls /tmp/mtwifi-defer-*.failed` | 异步恢复超时（30s 锁等待） |
| 加密配置异常 | `cat /tmp/mtwifi.log \| grep "unknown encryption"` | enc2dat 表未覆盖的 encryption 组合 |
| ApCli 不连接 | `iwpriv apcli0 stat` | ApCliAutoConnect 未触发或密码错误 |
| BSS Color 不生效 | `uci get wireless.@wifi-device[0].he_bss_color` | 值不在 1-63 范围或 reinstall 触发问题 |
| L1 profile 解析失败 | `l1util list` (无输出) | `/etc/wireless/l1profile.dat` 不存在或格式错误 |
| datconf 加载失败 | `lua -e "require('datconf')"` | datconf.so 缺失或依赖库未安装 |
| /sbin/wifi config 无效 | `type detect_mtwifi` | /lib/wifi/mtwifi.sh 未加载到 DRIVERS |

### 关键日志位置

| 文件 | 写入者 | 内容 |
|---|---|---|
| `/tmp/mtwifi.log` | `mtwifi_utils.log2file()` | mtwifi_cfg 的 input JSON、diff、异常告警 |
| syslog (logread) | `nixio.syslog()` | netifd-mtwifi 的 up/down 日志、mtwifi_cfg 的 info/err |
| `/tmp/mtwifi-defer-*.log` | DBDC 异步恢复 | 异步 wifi up 的输出 |
| `/tmp/mtwifi-defer-*.failed` | DBDC 异步恢复 | 异步恢复失败的标记文件 |

### 关键锁文件

| 文件 | 用途 |
|---|---|
| `/tmp/mtwifi.lock` | 串行化 mtwifi setup/teardown，防止并发 |
| `/tmp/.config_pending` | wifi config 的防重入标记 |
