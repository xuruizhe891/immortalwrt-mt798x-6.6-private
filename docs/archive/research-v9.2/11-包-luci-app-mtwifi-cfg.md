# MTK LuCI mtwifi 配置接口研究记录

> **研究目标**：说明 `luci-app-mtwifi-cfg` + `mtwifi-cfg` 这套配置体系的结构、UCI 到 MTK `.dat` 配置文件的转换逻辑、以及常见问题与注意事项。MTK 闭源 `mt_wifi7` 不使用标准 `mac80211` + `hostapd`，而是有自己的 `l1profile.dat`、`.dat` 配置文件、`iwpriv` 接口，LuCI 层也需要专门适配。
>
> **阅读前提**：本仓库使用 MTK 闭源 `mt_wifi7` 驱动，WiFi 类型为 `mtwifi`，不是 `mac80211`。

> **版本：V2（2026-06-30 重组）** — 按仓库代码路径重新编号，内容保持 V1 不变。上一版本：V1（原编号文档）。
---

## 1. 整体架构

```
LuCI (wireless-mtk.js)
        ↓ 读写 UCI /wireless
mtwifi-cfg (mtwifi_cfg)
        ↓ 解析 l1profile.dat, 转换 UCI → .dat
/etc/wireless/xxx/xxx.dat
        ↓ 驱动加载时读取
mt_wifi7 (mt_wifi.ko)
```

关键包：

| 包 | 作用 |
|----|------|
| `luci-app-mtwifi-cfg` | LuCI 前端，替换默认的 `wireless.js` 中 mtwifi 部分 |
| `mtwifi-cfg` | 守护进程/工具，负责 UCI ↔ `.dat` 转换、netifd 驱动 |
| `mt_wifi7` / `mt_hwifi` | 闭源 WiFi 驱动 |

---

## 2. 包结构与关键文件

### 2.1 `luci-app-mtwifi-cfg`

```
package/mtk/applications/luci-app-mtwifi-cfg/
├── Makefile
├── po/zh_Hans/mtwifi-cfg.po          # 翻译
└── root/
    ├── etc/uci-defaults/luci-app-mtwifi-cfg.default
    └── usr/share/luci-app-mtwifi-cfg/
        ├── wireless-mtk.js            # 核心 LuCI 视图（2566 行）
        └── luci-mod-status.json
```

`wireless-mtk.js` 基于 LuCI 的 `form`/`network`/`rpc` 框架，自定义了：

- `CBIWifiFrequencyValue`：频段/信道/带宽选择
- `CBIWifiTxPowerValue`：发射功率（百分比）
- `CBIWifiCountryValue`：国家码

### 2.2 `mtwifi-cfg`

```
package/mtk/applications/mtwifi-cfg/files/
├── mtwifi.sh                          # 自动检测 mtwifi 设备，生成默认 UCI
├── netifd/mtwifi.sh                   # netifd wireless 驱动
├── hotplug/10-mtwifi-detect           # 热插拔检测
├── l1util/l1util                      # l1profile 查询工具
├── l1util/l1dat_parser.lua            # l1profile 解析库
└── mtwifi-cfg/
    ├── mtwifi_cfg                     # UCI → .dat 转换主程序（785 行 Lua）
    ├── mtwifi_defs.lua                # 配置映射表/默认值
    ├── mtwifi_utils.lua               # 工具函数
    └── inspect.lua                    # 调试用 table 序列化
```

---

## 3. `l1profile.dat` 与设备命名

### 3.1 文件位置

```
/etc/wireless/l1profile.dat
```

示例内容（MT7992 DBDC）：

```text
Default
INDEX0=MT7992
INDEX0_init_path=/etc/wireless/mediatek/mt7992.1.dat
INDEX0_profile_path=/etc/wireless/mediatek/mt7992.b0.dat;/etc/wireless/mediatek/mt7992.b1.dat
INDEX0_init_script=/lib/wifi/mtwifi.lua
INDEX0_init_compatible=mtwifi
INDEX0_EEPROM_offset=0x0
INDEX0_EEPROM_size=0x15c800
INDEX0_EEPROM_name=e2p
INDEX0_EEPROM_def_bin_path=/lib/firmware/MT7992_EEPROM.bin
INDEX0_main_ifname=ra0;rai0
INDEX0_ext_ifname=ra;rai
INDEX0_wds_ifname=wds;wdsi
INDEX0_apcli_ifname=apcli;apclii
INDEX0_mesh_ifname=mesh;meshi
INDEX0_nvram_zone=dev00;dev01
INDEX0_single_sku_path=/etc/wireless/mediatek/mt7992-sku.dat
INDEX0_bf_sku_path=/etc/wireless/mediatek/mt7992-sku-bf.dat
```

### 3.2 `l1dat_parser.lua` 解析逻辑

```lua
l1dat_parser.L1_DAT_PATH = "/etc/wireless/l1profile.dat"
l1dat_parser.IF_RINDEX = "ifname_ridx"
l1dat_parser.DEV_RINDEX = "devname_ridx"
l1dat_parser.MAX_NUM_DBDC_BAND = 2
```

解析结果：

- `devs[1]`：INDEX0 的所有键值。
- `devs.ifname_ridx["ra0"]`：通过接口名反查设备配置。
- `devs.devname_ridx["MT7988_1_1"]`：通过 `INDEX_mainidx_subidx` 反查设备配置。

DBDC 场景下，`main_ifname` 可能用 `;` 分隔，例如 `ra0;rai0`，解析后会拆成两个 band。

### 3.3 `l1util` 用法

```bash
l1util list                           # 列出所有设备
l1util get <dev> main_ifname        # 查询主接口名
l1util get <dev> ext_ifname         # 查询 AP 接口前缀
l1util get <dev> apcli_ifname       # 查询 APCLI 接口前缀
l1util get <dev> wds_ifname         # 查询 WDS 接口前缀
l1util get <dev> mesh_ifname        # 查询 Mesh 接口前缀
l1util get <dev> subidx             # 查询 DBDC sub index
l1util get <dev> profile_path       # 查询 .dat 路径
l1util get <dev> nvram_zone         # 查询 nvram zone
l1util idx2if <idx>                 # 按设备索引反查主接口名
l1util if2dat <ifname>              # 按接口名反查 .dat 路径
l1util if2zone <ifname>             # 按接口名反查 nvram zone
l1util if2dbdcidx <ifname>          # 按接口名反查 DBDC sub index
```

`netifd/mtwifi.sh` 中用它获取接口前缀：

```sh
MTWIFI_AP_IF_PREFIX="$(l1util get $dev ext_ifname)"
MTWIFI_APCLI_IF_PREFIX="$(l1util get $dev apcli_ifname)"
```

---

## 4. UCI ↔ `.dat` 转换逻辑

### 4.1 `mtwifi_cfg` 入口

```bash
# netifd 调用
json_dump | /sbin/mtwifi_cfg setup

# 或手动
/sbin/mtwifi_cfg down <devname>
```

`mtwifi_cfg` 读取 netifd 通过 stdin 传入的 JSON（由 `netifd/mtwifi.sh` 生成），然后：

1. `cjson.decode(argv)` 解析配置。
2. 通过 `l1dat.devname_ridx[devname]` 找到设备。
3. `load_profile(profile)` 读取现有 `.dat`。
4. 把 UCI 配置逐项写入 `.dat`。
5. `save_profile(dats, profile)` 保存。
6. 根据变更决定是 `ifup/ifdown` 还是重装驱动。

### 4.2 设备级配置（wifi-device）映射

| UCI 选项 | `.dat` 键 | 说明 |
|----------|----------|------|
| `band` + `htmode` | `WirelessMode` | 2g/5g/6g + HE/EHT 决定 PHY 模式 |
| `htmode` | `HT_BW`, `VHT_BW` | 40/80/160/320 MHz |
| `channel` | `Channel`, `AutoChannelSelect` | auto → `ACS=3` |
| `txpower` | `PERCENTAGEenable`, `TxPower` | 百分比 |
| `country` | `CountryCode`, `CountryRegion`, `CountryRegionABand` | 国家码 |
| `mu_beamformer` | `ETxBfEnCond`, `MUTxRxEnable`, `ITxBfEn` | MU-MIMO / Beamforming |
| `twt` | `TWTSupport` | Target Wake Time |
| `beacon_int` | `BeaconPeriod` | Beacon 间隔 |
| `whnat` | `WHNAT` | 无线硬件 NAT |
| `noscan` | `HT_BSSCoexistence` | 强制 40MHz |

`mtwifi_defs.lua` 中的 `chip_cfgs`：

```lua
mtwifi_defs.chip_cfgs = {
    ["beacon_int"] = { "BeaconPeriod", "100" },
    ["whnat"]      = { "WHNAT", "1" },
}
```

`set_chip_cfg()` 会确保同一个 DBDC 设备的两个 band 共享这些芯片级配置。

### 4.3 VIF 级配置（wifi-iface）映射

UCI 中每个 `wifi-iface` 对应 `.dat` 中以 `;` 分隔的 token。例如 `SSID1`、`SSID2`。

| UCI 选项 | `.dat` 键 | 说明 |
|----------|----------|------|
| `ssid` | `SSID1`, `SSID2`, ... | 用 `set_idx_dat()` |
| `key` | `WPAPSK1`, ... | 密码 |
| `encryption` | `AuthMode`, `EncrypType` | 见 `defs.enc2dat` |
| `hidden` | `HideSSID` | 隐藏 SSID |
| `mlo` | `MldGroup` | WiFi 7 MLO |
| `wmm` | `WmmCapable` | WMM |
| `ieee80211k` | `RRMEnable` | 802.11k |
| `bss_transition` | `WNMEnable` | 802.11v |
| `isolate` | `NoForwarding` | AP 隔离 |
| `macfilter` / `maclist` | `AccessPolicy`, `AccessControlList` | MAC 过滤 |
| `mumimo_dl/ul` | `PpMuMimoDlEnable` / `PpMuMimoUlEnable` | BE 模式 |
| `ofdma_dl/ul` | `PpOfdmaDlEnable` / `PpOfdmaUlEnable` | BE 模式 |
| `amsdu` | `HT_AMSDU` | A-MSDU |
| `autoba` | `HT_AutoBA` | Auto Block ACK |
| `uapsd` | `APSDCapable` | U-APSD |
| `kicklow` | `KickStaRssiLow` | iwpriv |
| `assocthres` | `AssocReqRssiThres` | iwpriv |

### 4.4 加密映射

`mtwifi_defs.lua` 中的 `enc2dat`：

| UCI encryption | AuthMode | EncrypType |
|----------------|----------|------------|
| `none` | `OPEN` | `NONE` |
| `psk2+ccmp` | `WPA2PSK` | `AES` |
| `psk2+tkip+ccmp` | `WPA2PSK` | `TKIPAES` |
| `psk+ccmp` | `WPA1PSK` | `AES` |
| `psk-mixed+ccmp` | `WPA1PSKWPA2PSK` | `AES` |
| `sae` | `WPA3PSK` | `AES` |
| `sae+ccmp` | `WPA3PSK` | `AES` |
| `sae-mixed` | `WPA2PSKWPA3PSK` | `AES` |
| `sae-mixed+ccmp` | `WPA2PSKWPA3PSK` | `AES` |
| `owe` | `OWE` | `AES` |

> 注：驱动侧 `Get_ScanSecurityMode`（`cmm_cfg.c:14241-14278`）是 10 值条件链（None/WEP/WPA/WPA2/WPA-WPA2/WPA-ENT/WPA2-ENT/WPA-WPA2-ENT/WPA3-SAE/WPA2+WPA3/WPA3-ENT），**不含 OWE 分类**。即使 dat 写 `AuthMode=OWE` 且驱动按 OWE 运行，扫描阶段不会将对端识别为 OWE，此处为已知限制。

WPA3/OWE 会自动设置 `PMFMFPC=1`、`PMFMFPR=1`。

### 4.5 驱动重装判断

```lua
mtwifi_defs.reinstall_cfgs = {
    "BssidNum", "WHNAT", "E2pAccessMode",
    "HT_RxStream", "HT_TxStream", "WdsEnable"
}
```

如果上述 `.dat` 键发生变化，`mtwifi_cfg` 会：

1. `mtwifi_down()` 所有接口。
2. `mtwifi_reinstall()`：rmmod / modprobe `mt_wifi`、`mtk_warp`、`mtk_warp_proxy`。
3. `mtwifi_up()` 恢复接口。

---

## 5. `wireless-mtk.js` 关键 UI 逻辑

### 5.1 设备配置页

`wireless-mtk.js` 中，当 `hwtype == 'mtwifi'` 时显示：

- **General**: 状态、启用/禁用、频段信道（`CBIWifiFrequencyValue`）。
- **Advanced**:
  - `country`：国家码
  - `noscan`：强制 40MHz
  - `mu_beamformer`：MU-MIMO
  - `twt`：Target Wake Time（HE/BE 模式才显示）
  - `whnat`：无线硬件 NAT
  - `beacon_int`：Beacon 间隔（仅 dbdc_main）
  - `txpower`：发射功率百分比

### 5.2 `whnat` 显示修复

原代码中 `whnat` 只在 `is_dbdc_main` 分支显示，5GHz 面板看不到。v7.2 修改：

```js
var is_dbdc_main = uci.get('wireless', radioNet.getWifiDeviceName(), 'dbdc_main') == '1';

// Always show Wireless HWNAT so 5GHz panel displays hardware acceleration status
o = ss.taboption('advanced', form.Flag, 'whnat', _('Wireless HWNAT'));
o.default = o.enabled;

if (is_dbdc_main) {
    o = ss.taboption('advanced', form.Value, 'beacon_int', _('Beacon Interval'));
    ...
}
```

### 5.3 接口配置页

当 `hwtype == 'mtwifi'` 时：

- `mode`：只支持 `ap` / `sta`（不像 mac80211 支持 adhoc/mesh）。
- `ssid`, `bssid`, `network`
- `mlo`：Enable MLO（WiFi 7 Multi-Link Operation）
- `hidden`, `wmm`, `isolate`
- `ieee80211k`, `bss_transition`
- `macfilter` / `maclist`
- `mumimo_dl/ul`, `ofdma_dl/ul`, `amsdu`, `autoba`, `uapsd`
- `kicklow`, `assocthres`
- `frag`, `rts`, `dtim_period`
- `wpa_group_rekey`

### 5.4 频段/带宽/模式

`CBIWifiFrequencyValue` 根据 `iwinfo freqlist` 返回的信道决定可用频段，根据 `hwmodelist` 决定 11n/ac/ax/be。

`is_be_mode()` / `is_ax_mode()` 在 `mtwifi_cfg` 中通过 `htmode` 前缀判断：

```lua
function is_be_mode(cfg)
    if string.sub(cfg.config.htmode,1,3) == "EHT" then
        return true
    end
    return false
end
```

---

## 6. `netifd/mtwifi.sh` 与启动流程

### 6.1 netifd 驱动注册

```sh
. /lib/netifd/netifd-wireless.sh
init_wireless_driver "$@"

add_driver mtwifi
```

### 6.2 设备配置支持

```sh
drv_mtwifi_init_device_config() {
    config_add_int txpower beacon_int
    config_add_boolean mu_beamformer dbdc_main whnat
    config_add_string country twt
}
```

### 6.3 接口配置支持

```sh
drv_mtwifi_init_iface_config() {
    config_add_string 'ssid:string' macfilter bssid kicklow assocthres 'macaddr:macaddr'
    config_add_boolean mlo wmm hidden isolate ieee80211k bss_transition
    config_add_int wpa_group_rekey frag rts dtim_period
    config_add_array 'maclist:list(macaddr)'
    config_add_boolean mumimo_dl mumimo_ul ofdma_dl ofdma_ul amsdu autoba uapsd
}
```

### 6.4 setup/teardown

```sh
drv_mtwifi_setup() {
    ubus -t 120 wait_for network.interface.lan
    ...
    json_dump | /sbin/mtwifi_cfg setup
    ...
    wireless_set_up
}

drv_mtwifi_teardown() {
    /sbin/mtwifi_cfg down "$dev"
}
```

### 6.5 自动检测

`mtwifi.sh`（`/lib/wifi/mtwifi.sh`）在 `wifi detect` 时运行：

```sh
detect_mtwifi() {
    if [ -d "/sys/module/mt_wifi" ]; then
        dev_list="$(l1util list)"
        for dev in $dev_list; do
            # 生成默认 wireless UCI 配置
            ...
        done
    fi
}
```

默认配置：

- 2.4G：`htmode=EHT40`、`ssid=ImmortalWrt-2.4G`、`channel=auto`
- 5G：`htmode=EHT160`、`ssid=ImmortalWrt-5G`、`channel=36`
- 6G：`htmode=EHT160`、`ssid=ImmortalWrt-6G`
- `txpower=100`、`country=US`、`mu_beamformer=1`

---

## 7. 常见问题与注意事项

### 7.1 修改配置后 WiFi 没变化

- 检查 `.dat` 是否已更新：
  ```bash
  cat /etc/wireless/mt7988/mt7988.dat | grep -E "SSID|Channel|WHNAT"
  ```
- 检查 `mtwifi_cfg` 是否被调用：
  ```bash
  cat /tmp/mtwifi.log
  ```
- 某些配置变更（如 `WHNAT`、`BssidNum`）会触发驱动重装，需要等待几秒。

### 7.2 `whnat` 开关不生效

- `whnat` 是芯片级配置，写入 `.dat` 的 `WHNAT`。
- 修改 `whnat` 会触发 `reinstall_cfgs` 中的 `"WHNAT"`，即驱动重装。
- WiFi 接口（`ra0`/`rai0` 等）由 WHNAT/WARP 在运行时通过 `ppe_dev_register_hook` 动态注册到 HNAT，不需要也不应该在 DTS `ext-devices` 中静态列出；`ext-devices-prefix` 只用于 USB/WWAN/额外以太网等外部网卡。

### 7.3 MLO 配置

- `mlo` 在接口级（`wifi-iface`）开启，写入 `MldGroup`。
- 当前 `mtwifi_cfg` 中，`mlo` 开启时 `MldGroup=1`，否则为 `0`。
- MLO 需要驱动、固件、客户端同时支持。

### 7.4 国家码不生效

- `country` 映射到 `CountryCode`，并根据 `mtwifi_defs.countryRegions` 写入 `CountryRegion` / `CountryRegionABand`。
- 如果国家码不在 `countryRegions` 表中，可能只写 `CountryCode` 而 region 为空。

### 7.5 发射功率百分比

```lua
if cfg.config.txpower and cfg.config.txpower < 100 then
    dats.PERCENTAGEenable = 1
    dats.TxPower = cfg.config.txpower
else
    dats.PERCENTAGEenable = 0
    dats.TxPower = 100
end
```

- 100 等价于不限制（`PERCENTAGEenable=0`）。
- 小于 100 才启用百分比限制。

### 7.6 APCLI / WDS / Mesh 接口

- APCLI 只支持 1 个：
  ```lua
  if apcli_num > 1 then
      nixio.syslog("err", "mtwifi-cfg: only support one apcli vif!")
  end
  ```
- WDS/Mesh 接口名由 `l1profile.dat` 中的 `wds_ifname` / `mesh_ifname` 决定。

### 7.7 DBDC 重启逻辑

修改 DBDC 配置时，如果变更了 `reinstall_cfgs` 中的键，会：

1. `mtwifi_down()` 所有 DBDC 接口。
2. `rmmod mt_wifi mtk_warp mtk_warp_proxy`。
3. `modprobe mt_wifi mtk_warp mtk_warp_proxy`。
4. 逐个恢复接口。

如果这一步卡住，检查：

```bash
dmesg | tail -50
lsmod | grep -E "mt_wifi|mtk_warp"
```

---

## 8. 调试命令

### 8.1 查看 UCI 配置

```bash
uci show wireless
uci show wireless.@wifi-device[0]
uci show wireless.@wifi-iface[0]
```

### 8.2 查看 `.dat` 配置

```bash
cat /etc/wireless/mt7988/mt7988.dat
cat /etc/wireless/mt7988/mt7988.dat | grep -E "SSID|Channel|WHNAT|Country|TxPower"
```

### 8.3 查看 mtwifi-cfg 日志

```bash
cat /tmp/mtwifi.log
tail -f /tmp/mtwifi.log
```

### 8.4 手动触发 setup/down

```bash
#  down 所有 mtwifi
/sbin/mtwifi_cfg down

#  down 指定设备
/sbin/mtwifi_cfg down mt7988.1.1

# setup 需要通过 stdin 传入 JSON，一般由 netifd 调用
```

### 8.5 查看 netifd 调用

```bash
logread -f | grep mtwifi
ubus call network.wireless status
```

### 8.6 使用 iwpriv 直接操作

```bash
iwpriv ra0 set SSID1=MySSID
iwpriv ra0 set Channel=36
iwpriv ra0 set WHNAT=1
iwpriv ra0 show
```

---

## 9. 关键结论

1. **MTK 闭源 WiFi 的配置路径是：LuCI → UCI → `mtwifi_cfg` → `.dat` → 驱动。** 不是标准 hostapd / mac80211。
2. **`l1profile.dat` 是核心索引**，决定设备名、接口名、EEPROM 路径、`.dat` 路径。`l1util` 和 `l1dat_parser.lua` 都依赖它。
3. **`mtwifi_cfg` 同时负责配置转换和接口生命周期管理**。`reinstall_cfgs` 中的键变更会触发驱动重装。
4. **`wireless-mtk.js` 是定制 UI**，对 `mtwifi` 类型隐藏了 mac80211 的选项，增加了 MTK 专属选项（`whnat`、`mlo`、`twt`、`mu_beamformer` 等）。
5. **`whnat` 开关与 HNAT 直接相关**：UI 层写 `WHNAT` 到 `.dat`，驱动层 WHNAT 插件再把接口注册到 HNAT。两者都必须启用。
6. **调试时要同时看 UCI、`.dat`、`mtwifi.log`、dmesg**，因为转换逻辑在 Lua 层，驱动行为在内核层。

---

## 10. 参考

- `package/mtk/applications/luci-app-mtwifi-cfg/root/usr/share/luci-app-mtwifi-cfg/wireless-mtk.js`
- `package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_cfg`
- `package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_defs.lua`
- `package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_utils.lua`
- `package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/l1dat_parser.lua`
- `package/mtk/applications/mtwifi-cfg/files/netifd/mtwifi.sh`
- `package/mtk/applications/mtwifi-cfg/files/mtwifi.sh`
- `package/mtk/applications/mtwifi-cfg/files/l1util/l1util`
- `/etc/wireless/l1profile.dat`
- `/etc/wireless/mediatek/mt7992.b0.dat`

---

## 勘误记录

| 时间 | 位置 | 修正内容 | 原错误原因 |
|------|------|----------|------------|
| 2026-06-15 | 第 3.1 节 | `l1profile.dat` 示例从单频 MT7988 模板替换为 `package/mtk/drivers/wifi-profile/files/mt7992/l1profile.dat` 的真实 DBDC 内容 | 早期整理时直接复制了旧项目/单频模板的示例，未按当前仓库 MT7992 实际文件核对 |
| 2026-06-15 | 第 3.3 节 | 删除 `l1util get <dev> band` 等不存在字段，补充 `subidx`、`profile_path`、`nvram_zone` 及 `idx2if`/`if2dat`/`if2zone`/`if2dbdcidx` 等实际可用命令 | 未核对 `package/mtk/applications/mtwifi-cfg/files/l1util/l1util` 源码，复制了错误字段 |
| 2026-06-15 | 第 7.2 节 | 说明 WiFi 接口由 WHNAT/WARP 运行时动态注册，DTS `ext-devices-prefix` 不用于 WiFi | 混淆了静态 `ext-devices`/`ext-devices-prefix` 与 WHNAT 动态 hook 的注册机制，未核对 `hnat.c` / `hnat_nf_hook.c` 实际逻辑 |

---

## 11. 补充说明

### 11.1 mt_hwifi vs mt_wifi7 的分层依赖关系

`mt_wifi7` 和 `mt_hwifi` 不是冗余的两套驱动，而是**分层依赖**关系：

```
mt_wifi_cmn  (AutoLoad 55)  ← 符号导出层
  └── mt_wifi7  → 产出 mt_wifi.ko  (AutoLoad 60)  ← 核心 WiFi 驱动
        └── mt_hwifi  → 产出 mtk_hwifi.ko + 芯片 .ko  (AutoLoad 60)  ← HW 抽象层
```

**mt_wifi_cmn — 符号导出层**（`package/mtk/drivers/mt_wifi_cmn/`）

仅 3 个源文件（420 行 C + 151 行头文件），提供 `mt_` 前缀的内核 API 包装函数，包括：

- RCU：`mt_rcu_read_lock/unlock`、`mt_call_rcu`、`mt_synchronize_rcu`
- 时间：`mt_ktime_get`、`mt_ktime_get_with_offset`、`mt_ktime_get_boottime_ns`
- 固件：`mt_firmware_request_nowarn`
- 工作队列、debugfs、IDR、crypto AEAD 等

设计意图：通过 `mt_` 前缀将内核内部 API 间接化，解决跨模块符号依赖和内核版本兼容问题（如 `kallsyms_lookup_name` 在 kernel > 5.7 后不可用）。

**mt_wifi7 — 核心驱动**（`package/mtk/drivers/mt_wifi7/`）

编译 `mt_wifi_ap/` 目录，产出单一 `mt_wifi.ko`。`config.in`（1304 行）控制 WiFi 功能特性（802.11ax/be、AP/STA、WPA3、MBSSID、APCLI 等 290+ 个 KCONFIG 选项），以及选择第一/第二/第三接口的芯片型号。

**mt_hwifi — HW 抽象层**（`package/mtk/drivers/mt_hwifi/`）

编译 `wlan_hwifi/` 目录，产出 `mtk_hwifi.ko` + 各芯片独立模块（`mt7992.ko`、`mt7990.ko` 等）。`config.in`（216 行）控制 HW 抽象层特性（PCIe/WED/NPU 支持）、固件版本选择（按 SKU+日期版本），以及选择哪些芯片 .ko 被编译。

两套包的 `src/` 目录源码完全相同，但 Makefile 编译不同的子目录：`mt_wifi7` 编译 `mt_wifi_ap/`，`mt_hwifi` 编译 `wlan_hwifi/`。二者**共存**：`mt_hwifi` 的 DEPENDS 声明了 `+kmod-mt_wifi7 +kmod-mt_wifi_cmn`。

### 11.2 驱动 ko 加载链

AutoLoad 顺序（数字越小越先加载）：

```
mt_wifi_cmn(55) → mt_wifi(60) → mtk_hwifi(60) → connac_if → mtk_pci
→ mtk_wed(60) → mt7992(66) → mtk_warp(60)
```

- `mt_wifi_cmn`：最底层共享层，先加载
- `mt_wifi`（来自 mt_wifi7）：核心 WiFi 驱动，依赖 `mt_wifi_cmn`
- `mtk_hwifi`（来自 mt_hwifi）：HW 抽象层，依赖 `mt_wifi7` 和 `mt_wifi_cmn`
- `connac_if` / `mtk_pci`：CONNAC 接口和 PCIe 驱动
- `mtk_wed`：WiFi Ethernet Dispatcher
- `mt7992`：MT7992 芯片驱动（AutoLoad 66，最后加载）
- `mtk_warp`：WARP 硬件加速代理

**两套驱动的 patches 差异**：

| 包 | 补丁数 | 内容 |
|---|---|---|
| `mt_wifi_cmn` | 1 | `001-add-ktime-get-real-ts64-wrapper.patch` |
| `mt_wifi7` | 3 | `970-fix-linux-6.6-fortify-warnings.patch`、`971-fix-gpl-symbol-ktime-get.patch`、`972-fix-PeerProbeReqSanity.patch` |
| `mt_hwifi` | 1 | `010-fix-fortify-mcu-wm-restart.patch` |

`mt_wifi7` 补丁最多，主要修复 Linux 6.6 内核兼容性问题（fortify 警告、GPL 符号导出）。

### 11.3 OWE 扫描限制

驱动侧 `Get_ScanSecurityMode` 函数（`cmm_cfg.c:14241-14278`）是 10 值条件链：

```
None → WEP → WPA → WPA2 → WPA-WPA2 → WPA-ENT → WPA2-ENT
→ WPA-WPA2-ENT → WPA3-SAE → WPA2+WPA3 → WPA3-ENT
```

该函数**不包含 OWE 分类**。即使 `.dat` 写 `AuthMode=OWE` 且驱动按 OWE 运行，扫描阶段无法将对端 OWE AP 识别为 Enhanced Open 类型，导致 OWE AP 在扫描结果中显示不正确。此为驱动层已知限制，与 LuCI 或 `mtwifi-cfg` 无关。

### 11.4 5g-modem 路径纠正

5g-modem 实际位于 `package/mtk/applications/5g-modem/`，而非 `package/mtk/drivers/5g-modem/`。这是一个包含 21 个子目录的大型 5G 模组支持包：

**内核模块（6 个）**：

| 模块 | .ko | 硬件 |
|------|-----|------|
| `quectel_Gobinet` | `GobiNet.ko` | Quectel USB Gobinet |
| `quectel_QMI_WWAN` | `qmi_wwan_q.ko` | Quectel USB QMI WWAN |
| `quectel_MHI` | `pcie_mhi.ko` | Quectel PCIe MHI |
| `quectel_SRPD_PCIE` | `sprd_pcie.ko` | 展讯(SPRD) PCIe |
| `fibocom_MHI` | `pcie_mhi_fb.ko` | Fibocom PCIe MHI |
| `fibocom_QMI_WWAN` | `qmi_wwan_f.ko` | Fibocom USB QMI WWAN |

**拨号工具（4 个）**：`quectel-cm-5G`、`fibocom-dial`、`meig-cm`、`ndisc`

**LuCI 应用（8 个）**：`luci-app-modem`、`luci-app-cpe`、`luci-app-hypermodem`、`luci-app-usbmodem`、`luci-app-pcimodem`、`luci-app-gobinetmodem`、`luci-app-spdmodem`、`luci-app-sms-tool`

**当前 .config 状态**：所有 5g-modem 相关包均未选中（`not set`），不参与编译。5g-modem 是独立可选的 USB/PCIe WWAN 模组支持，与 MT7988 SoC 编译完全无关。
