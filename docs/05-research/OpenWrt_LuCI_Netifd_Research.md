# OpenWrt 网络配置面研究记录（LuCI / netifd / firewall4）

> **研究目标**：梳理 OpenWrt 上 UCI 网络配置 → netifd → 内核/驱动脚本的数据流，理解 `02_network` 默认端口分配、`netifd` 的 proto/device/interface 模型、LuCI 网络接口页的渲染逻辑、firewall4/nftables 与 fullcone NAT 补丁，以及 MTK 闭源 `mtwifi` 驱动作为 netifd wireless 驱动脚本的特殊性。
>
> **阅读前提**：仓库为 `immortalwrt-mt798x-6.6-mtwifi`，平台 MT7988/MT7987/MT7986，DSA 与 GSW 两种交换机形态并存，WiFi 使用 MTK 闭源 `mt_wifi7` 而非标准 `mac80211`。
>
> **5 行摘要**：
> 1. `/etc/config/network` 由 netifd 解析，netifd 通过 ubus 暴露 `network.interface.*`、`network.device` 等对象，并调用 `/lib/netifd/proto/*.sh` 配置接口。
> 2. `02_network` 根据设备树判断 DSA/GSW 与 `mt7531` P5 端口，为 TL-7DR7230 v1/v2 默认分配 `lan1-4` + `wan`，并从 Factory 分区读取 LAN/WAN MAC。
> 3. `netifd` 区分 interface（L3 逻辑接口）、device（L2 网络设备/bridge/VLAN）和 proto（协议处理脚本）；`ubus call network reload` 会重载网络，`/sbin/wifi reload_legacy` 同步重载无线。
> 4. MTK `mtwifi.sh` 是 netifd 的 wireless 驱动脚本，不运行 `hostapd`，而是把 UCI 序列化为 JSON 传给 `/sbin/mtwifi_cfg` 写入 `.dat` 并加载闭源驱动。
> 5. firewall4 基于 ucode/nftables，`001-firewall4-add-support-for-fullcone-nat.patch` 在运行时检测 nftables `fullcone` 表达式并生成 fullcone NAT 规则；`002-forbid-using-flow-offload.patch` 禁用 firewall4 自身的 flow offload，硬件加速由 HNAT/WHNAT 处理。

---

## 1. OpenWrt 网络配置数据流

```
/etc/config/network          UCI 配置（interface / device / route / rule）
        ↓
netifd (/sbin/netifd)        主守护进程，监听 ubus / UCI 变更
        ↓
/lib/netifd/proto/*.sh       协议处理脚本（dhcp / static / pppoe / ...）
        ↓
内核 netlink / 驱动脚本      创建 bridge / VLAN / 设置 IP / 路由 / 调用无线驱动
        ↓
网络接口 up                  ubus network.interface.* 发布状态
```

### 1.1 netifd 的职责

- 读取 `/etc/config/network`，维护 **interface**、**device**、**route**、**rule** 四类对象。
- 通过 ubus 提供 `network.interface`、`network.device`、`network.wireless` 等 RPC。
- 根据配置生成 netlink 消息，创建 bridge、VLAN、MAC-VLAN、 bonding 等二层设备。
- 为每个 L3 interface 调用对应的 proto handler，例如 DHCP 会启动 `udhcpc`，PPPoE 会启动 `pppd`。

### 1.2 proto handler 示例：`dhcp.sh`

`package/network/config/netifd/files/lib/netifd/proto/dhcp.sh`

```sh
init_proto "$@"

proto_dhcp_init_config() {
    proto_config_add_string 'ipaddr:ipaddr'
    proto_config_add_string 'hostname:hostname'
    proto_config_add_string clientid
    ...
}

proto_dhcp_setup() {
    local config="$1"
    local iface="$2"
    json_get_vars ipaddr hostname clientid ...
    ...
    proto_export "INTERFACE=$config"
    proto_run_command "$config" udhcpc \
        -p /var/run/udhcpc-$iface.pid \
        -s /lib/netifd/dhcp.script \
        -f -t 0 -i "$iface" ...
}

proto_dhcp_renew() {
    # SIGUSR1 触发 udhcpc 续租
    local sigusr1="$(kill -l SIGUSR1)"
    proto_kill_command "$interface" $sigusr1
}

proto_dhcp_teardown() {
    proto_kill_command "$interface"
}

add_protocol dhcp
```

- `proto_config_add_*` 声明该协议支持的 UCI 选项。
- `proto_run_command` 在 interface 的命名空间下启动外部进程；netifd 会追踪 PID，interface down 时自动清理。
- `add_protocol dhcp` 把脚本注册为 `proto 'dhcp'` 的处理者。

---

## 2. `02_network` 默认 LAN/WAN 分配

文件：`target/linux/mediatek/filogic_a73/base-files/etc/board.d/02_network`

### 2.1 交换机形态探测

脚本通过读取 `/proc/device-tree` 判断当前是 **DSA** 还是 **GSW（传统 swconfig）**：

```sh
mediatek_get_switch_type()
```

- DSA：compatible 为 `mediatek,mt7531`、`airoha,an8855-mfd`、`mediatek,mt7988-switch` 且 `status = "okay"`。
- GSW：compatible 为 `mediatek,mt753x`、`airoha,an8855`。
- 若同时存在，优先按 DSA 处理。

同时探测 `mt7531` 的 P5 端口是否存在：

```sh
mediatek_check_mt7531_P5()   # 返回 p5_exist / p5_not_exist
```

### 2.2 TL-7DR7230 系列默认配置

```sh
tplink,tl-7dr7230-v1|\
tplink,tl-7dr7230-v2)
    ucidef_set_interfaces_lan_wan "lan1 lan2 lan3 lan4" "wan"
    ;;
```

- LAN：`lan1 lan2 lan3 lan4` 组成 bridge（运行时生成 `br-lan`）。
- WAN：独立接口 `wan`。
- 协议：根据 `ucidef_set_interface_lan/wan` 默认约定，`lan` 为 `static`，`wan` 为 `dhcp`。

### 2.3 MT7988 参考板的动态分配

```sh
mediatek,mt7988*)
    local sys_switch=$(mediatek_get_switch_type)
    local sys_mt7531_p5=$(mediatek_check_mt7531_P5)
    if [ "$sys_switch" = "sw_is_dsa" ]; then
        if [ "$sys_mt7531_p5" = "p5_exist" ]; then
            ucidef_set_interfaces_lan_wan "lan0 lan1 lan2 lan3 lan5 eth2" eth1
        else
            ucidef_set_interfaces_lan_wan "lan0 lan1 lan2 lan3 eth2" eth1
        fi
    else
        ucidef_set_interfaces_lan_wan "eth0 eth2" eth1
        ucidef_add_switch "switch0" \
            "0:lan" "1:lan" "2:lan" "3:lan" "5:lan" "6u@eth0"
    fi
    ;;
```

- DSA 形态：直接使用 DSA slave 端口列表。
- GSW 形态：使用 `ucidef_add_switch` 定义 VLAN 端口角色，CPU 端口 `6u@eth0` 表示 untagged。

### 2.4 WAN/LAN MAC 设置

```sh
mediatek,mt7988*)
    lan_mac=$(mtd_get_mac_binary "Factory" "0xFFFF4")
    wan_mac=$(mtd_get_mac_binary "Factory" "0xFFFFA")
    ;;
```

然后通过 `ucidef_set_interface_macaddr` 写入 `/etc/board.json`，最终由 `/bin/config_generate` 转成 `/etc/config/network`：

```sh
[ -n "$lan_mac" ] && ucidef_set_interface_macaddr "lan" $lan_mac
[ -n "$wan_mac" ] && ucidef_set_interface_macaddr "wan" $wan_mac
```

---

## 3. netifd 的 proto / device / interface 概念

### 3.1 三个概念

| 概念 | 含义 | UCI 类型 | 例子 |
|------|------|----------|------|
| **interface** | L3 逻辑接口，含 IP、路由、协议 | `config interface` | `lan`、`wan` |
| **device** | L2 网络设备，可桥接/VLAN/MAC-VLAN | `config device` | `br-lan`、`wan.100` |
| **proto** | 协议处理脚本 | `/lib/netifd/proto/*.sh` | `dhcp.sh`、`pppoe.sh` |

### 3.2 典型映射关系

```
config device
    option name 'br-lan'
    option type 'bridge'
    list ports   'lan1'
    list ports   'lan2'
    list ports   'lan3'
    list ports   'lan4'

config interface 'lan'
    option device 'br-lan'
    option proto  'static'
    option ipaddr '192.168.1.1'
    option netmask '255.255.255.0'
```

- `device` 把物理端口聚合为二层桥。
- `interface 'lan'` 在 `br-lan` 上配置三层地址。

### 3.3 `ubus call network reload` 与 `/sbin/wifi`

`package/network/config/netifd/files/etc/init.d/network`：

```sh
reload_service() {
    local rv=0
    init_switch
    ubus call network reload || rv=1
    [ -x /sbin/wifi ] && /sbin/wifi reload_legacy
    return $rv
}
```

- `ubus call network reload` 使 netifd 重新读取 `/etc/config/network`，比较差异后启用或停用接口。
- `/sbin/wifi reload_legacy` 使无线后端（mtwifi/mac80211）重新应用 `/etc/config/wireless`。
- 在 MTK 闭源路径上，`/sbin/wifi` 会调用 `mtwifi.sh` 的 `drv_mtwifi_setup` / `drv_mtwifi_teardown`。

---

## 4. MTK 闭源驱动的 netifd 接入：`mtwifi.sh`

文件：`package/mtk/applications/mtwifi-cfg/files/netifd/mtwifi.sh`

### 4.1 与标准 mac80211 的区别

| 项目 | 标准 mac80211 | MTK `mtwifi` |
|------|---------------|--------------|
| 配置文件 | hostapd / wpa_supplicant | `l1profile.dat` + `/etc/wireless/xxx/xxx.dat` |
| 协议栈 | cfg80211 + mac80211 | 闭源 `mt_wifi7` 私有路径 |
| netifd 角色 | 启动/停止 hostapd | 调用 `/sbin/mtwifi_cfg` 写 `.dat` 并加载驱动 |
| VIF 命名 | wlan0、wlan1... | ra0-ra15、rai0-rai15、apcli0... |

### 4.2 `mtwifi.sh` 流程

```sh
. /lib/netifd/netifd-wireless.sh
init_wireless_driver "$@"

add_driver mtwifi
```

`drv_mtwifi_setup()`：

```sh
ubus -t 120 wait_for network.interface.lan

# 从 l1profile 读取接口前缀
MTWIFI_AP_IF_PREFIX="$(l1util get $dev ext_ifname)"      # ra
MTWIFI_APCLI_IF_PREFIX="$(l1util get $dev apcli_ifname)" # apcli

# 为每个 AP/STA VIF 分配接口名
for_each_interface ap mtwifi_vif_ap_set_data
for_each_interface sta mtwifi_vif_sta_set_data

# 把完整 JSON 配置交给 mtwifi_cfg
json_dump | /sbin/mtwifi_cfg setup

# 向 netifd 注册生成的 VIF
for_each_interface ap mtwifi_vif_ap_config
for_each_interface sta mtwifi_vif_sta_config

wireless_set_up
```

- `ubus -t 120 wait_for network.interface.lan`：确保 LAN bridge 已 up，避免 `.dat` 中依赖 LAN 的项提前写入失败。
- `mtwifi_vif_ap_set_data` 按 `AP_IDX` 生成 `ra0`、`ra1`…`ra15`。
- `wireless_add_vif "$name" "$ifname"` 把 VIF 注册到 netifd，之后这些接口才能被 `/etc/config/network` 引用。
- `drv_mtwifi_teardown()` 调用 `/sbin/mtwifi_cfg down "$dev"`。

### 4.3 配置变更时的驱动重装

`mtwifi_cfg` 内部维护一份 `.dat` 配置。当 `BssidNum`、`WHNAT`、`E2pAccessMode`、`HT_RxStream`、`HT_TxStream`、`WdsEnable` 等项变化时，会执行 rmmod/modprobe `mt_wifi`、`mtk_warp`、`mtk_warp_proxy` 并恢复接口。详细逻辑参见 `docs/archive/MTK_LuCI_mtwifi_Research.md`。

---

## 5. LuCI 网络接口页面

文件：`feeds/luci/modules/luci-mod-network/htdocs/luci-static/resources/view/network/interfaces.js`

### 5.1 页面结构

```js
m = new form.Map('network');
m.tabbed = true;
m.chain('dhcp');

s = m.section(form.GridSection, 'interface', _('Interfaces'));
s.tab('general',   _('General Settings'));
s.tab('advanced',  _('Advanced Settings'));
s.tab('physical',  _('Physical Settings'));
s.tab('brport',    _('Bridge port specific options'));
s.tab('bridgevlan',_('Bridge VLAN filtering'));
s.tab('firewall',  _('Firewall Settings'));
s.tab('dhcp',      _('DHCP Server'));
```

- `form.Map('network')` 绑定到 `/etc/config/network`。
- `form.GridSection` 以表格形式列出所有 `config interface`。
- `m.chain('dhcp')` 允许在同一页面间接操作 `/etc/config/dhcp`。

### 5.2 数据加载

```js
load: function() {
    return Promise.all([
        network.getDSLModemType(),
        network.getDevices(),
        fs.lines('/etc/iproute2/rt_tables'),
        uci.changes()
    ]);
},

s.load = function() {
    return Promise.all([
        network.getNetworks(),
        firewall.getZones(),
        uci.load('system')
    ]).then(...);
};
```

- `network.getNetworks()` 通过 ubus 获取 `network.interface.*` 状态。
- `firewall.getZones()` 获取防火墙区域，用于接口与 zone 的关联。
- 页面每几秒 poll 一次，更新接口 up/down、RX/TX、IP 地址。

### 5.3 状态渲染

`render_status()` 展示：

- Protocol（协议描述）
- Device（L3 设备或底层设备）
- Uptime
- MAC
- RX / TX 字节与包数
- IPv4 / IPv6 地址
- IPv6-PD 前缀
- 错误信息
- pending changes 提示

`render_ifacebox_status()` 把接口图标颜色映射到所属 firewall zone 的颜色，tooltip 显示 zone 名称。

### 5.4 防火墙 zone 分配

```js
if (L.hasSystemFeature('firewall')) {
    o = s.taboption('firewall', widgets.ZoneSelect, '_zone', ...);
    o.cfgvalue = function(section_id) {
        return firewall.getZoneByNetwork(ifc.getName()).then(...);
    };
    o.write = o.remove = function(section_id, value) {
        // 删除旧 zone 的网络，加入新 zone，必要时新建 zone
    };
}
```

- LuCI 不直接写 `/etc/config/firewall` 的 `list network`，而是通过 `firewall.getZoneByNetwork` / `zone.addNetwork` 等高层 API 操作。

### 5.5 DHCP 服务器页

```js
o = s.taboption('dhcp', form.SectionValue, '_dhcp', form.TypedSection, 'dhcp');
ss = o.subsection;
ss.uciconfig = 'dhcp';
ss.filter = function(section_id) {
    return (uci.get('dhcp', section_id, 'interface') == ifc.getName());
};
```

- 点击 “Set up DHCP Server” 时，若 proto 为 `static` 默认写入 `start 100`、`limit 150`、`leasetime 12h`。
- 包含 IPv4 DHCP、DHCPv6、RA、NDP-Proxy 等配置。

### 5.6 旧配置迁移

页面加载时会检查：

- `interfaceBridgeWithIfnameSections()`：把 `type == 'bridge'` 且带 `ifname` 的旧接口拆成独立的 `config device` + `config interface`。
- `interfaceWithIfnameSections()`：把没有 `device` 而只有 `ifname` 的接口迁移为 `device` 选项。

这是 OpenWrt 21.02+ 引入 DSA / device 抽象后的向前兼容逻辑。

---

## 6. firewall4 与 nftables

### 6.1 架构

```
/etc/config/firewall
        ↓
/usr/share/ucode/fw4.uc            解析 UCI，生成内部结构
        ↓
/usr/share/firewall4/templates/*.uc 渲染 nftables 规则集
        ↓
nftables (table inet fw4)          实际报文过滤 / NAT
```

`package/network/config/firewall4/Makefile` 显示依赖：

```make
DEPENDS:= \
    +kmod-nft-core +kmod-nft-fib \
    +kmod-nft-nat \
    +nftables-json \
    +ucode +ucode-mod-fs +ucode-mod-ubus +ucode-mod-uci
```

- firewall4 是 OpenWrt 第四代防火墙，基于 **nftables** 与 **ucode**。
- 启动脚本 `/etc/init.d/firewall`（在上游源码 `root/etc/init.d/firewall`）通常调用 `fw4 reload` 生成并加载规则。
- 用户自定义可放在 `/etc/nftables.d/`。

### 6.2 规则集模型

firewall4 读取 `/etc/config/firewall` 后，生成 `table inet fw4`：

| 链 | 用途 |
|----|------|
| `input` | 进入本机的流量 |
| `forward` | 转发的流量 |
| `output` | 本机发出的流量 |
| `dstnat_*` | 按 zone 的目的 NAT（端口转发） |
| `srcnat_*` | 按 zone 的源 NAT（masquerade / fullcone） |
| `forward_to_*` / `input_*` | zone 间转发策略 |

### 6.3 fullcone NAT 补丁

文件：`package/network/config/firewall4/patches/001-firewall4-add-support-for-fullcone-nat.patch`

补丁内容要点：

1. 在 `/etc/config/firewall` 的 `config defaults` 中新增：

```uci
option flow_offloading   0
option flow_offloading_hw 0
option fullcone          1
option fullcone6         0
```

2. 新增模板 `zone-fullcone.uc`：

```
meta nfproto {{ fw4.nfproto(family) }} fullcone comment "..."
```

3. `fw4.uc` 运行时检测：

```js
function nft_try_fullcone() {
    let nft_test =
        'add table inet fw4-fullcone-test; ' +
        'add chain inet fw4-fullcone-test dstnat { ' +
            'type nat hook prerouting priority -100; policy accept; ' +
            'fullcone; ' +
        '}; ' +
        'add chain inet fw4-fullcone-test srcnat { ' +
            'type nat hook postrouting priority -100; policy accept; ' +
            'fullcone; ' +
        '}; ';
    let cmd = sprintf("/usr/sbin/nft -c '%s' 2>/dev/null", ...);
    return system(cmd) == 0;
}
```

- 先用 `nft -c` 测试当前内核/用户态是否支持 `fullcone` 表达式。
- 不支持则全局禁用 fullcone，避免生成无效规则。
- 支持时，在 `srcnat_*` / `dstnat_*` 链中插入 `fullcone` 规则，替代默认的 `masquerade`。

> **依赖**：`fullcone` 需要 `package/network/utils/nftables` 与 `package/libs/libnftnl` 的对应补丁（`002-nftables-add-fullcone-expression-support.patch`、`001-libnftnl-add-fullcone-expression-support.patch`），以及内核模块 `kmod-nft-nat`。

### 6.4 flow offload 禁用补丁

文件：`package/network/config/firewall4/patches/002-forbid-using-flow-offload.patch`

该补丁：

- 删除 flowtable 模板中的 `flags offload`。
- 在 `fw4.uc` 的 `resolve_offload_devices()` 中直接 `return []`，不再解析 offload 设备。

原因：MTK 平台使用 HNAT/WHNAT 做硬件加速，若 firewall4 同时启用 flowtable offload，可能与 PPE/WED 冲突。因此本分支禁用 firewall4 的 flow offload，由 HNAT 控制面管理硬件加速；firewall4 只生成 nftables 的 filter/NAT 规则。

---

## 7. 常用排查命令

```bash
# 查看完整网络 UCI 配置
uci show network

# 查看接口状态（等价于 LuCI 状态）
ubus call network.interface.lan status
ubus call network.interface.wan status

# 查看设备与 bridge 信息
ubus call network.device status

# 实时跟踪 netifd 日志
logread -f | grep netifd

# 查看 nftables 规则集
nft list ruleset

# 查看 HNAT / WHNAT 注册的 WiFi 接口
cat /sys/kernel/debug/hnat/whnat_interface

# 查看 HNAT 绑定表项
cat /sys/kernel/debug/hnat/hnat_entry

# 无线配置状态
uci show wireless
/sbin/wifi status

# 重启网络与无线
/etc/init.d/network reload
# 或
ubus call network reload
/sbin/wifi reload_legacy
```

---

## 8. 结论

1. **UCI 是配置入口，netifd 是控制面中枢**。`/etc/config/network` 不直接等于内核配置，netifd 把 UCI 转换为 interface/device/route 并维护生命周期。
2. **`02_network` 是板级默认模板**。它依据设备树决定 DSA/GSW、端口角色和 MAC，最终写入 `/etc/board.json`，再由 `/bin/config_generate` 转成 UCI。
3. **netifd 的三层抽象**（interface / device / proto）把 bridge/VLAN/PPPoE/DHCP 统一建模，也是 LuCI 页面渲染的基础。
4. **MTK 闭源 WiFi 不走 hostapd**。`mtwifi.sh` 作为 netifd wireless 驱动，把 JSON 配置转给 `mtwifi_cfg`，由 `mtwifi_cfg` 写 `.dat` 并控制 `mt_wifi7` 驱动加载/重装。
5. **firewall4 是 nftables 的规则生成器**。fullcone NAT 需要 nftables/libnftnl 补丁支持，并由运行时探测决定是否启用；flow offload 在本分支被禁用以配合 HNAT/WHNAT。

---

## 9. 待进一步研究

- `netifd` 内部事件循环与 ubus 消息队列：接口 up/down 的顺序、依赖等待（如 `mtwifi.sh` 等待 `network.interface.lan`）在高并发启动时是否稳定。
- DSA 与 GSW 同时存在时的 `02_network` 行为，特别是 `mt7531 P5` 端口的动态检测是否覆盖所有实际硬件变体。
- firewall4 生成规则的模板集合（`ruleset.uc`、`zone-*.uc`、`redirect.uc`）以及自定义 `includes` 钩子 `/usr/share/firewall4/main.uc` 的用法。
- fullcone NAT 与 HNAT 的协同：当 `fullcone` 与 PPE 硬件 NAT 同时命中时，conntrack 与 FOE 表项的建立顺序和一致性。
- LuCI `network.getNetworks()` 与 netifd ubus 对象之间的缓存/刷新机制，尤其是桥接 VLAN 过滤页面与底层 `bridge vlan` 命令的同步。
- `mtwifi.sh` 与 `netifd-wireless.sh` 的 ABI：`wireless_add_vif`、`wireless_set_up`、`for_each_interface` 等函数在不同 netifd 版本中的兼容性。

---

## 10. 参考文件

- `target/linux/mediatek/filogic_a73/base-files/etc/board.d/02_network`
- `package/base-files/files/lib/functions/uci-defaults.sh`
- `package/network/config/netifd/files/etc/init.d/network`
- `package/network/config/netifd/files/lib/netifd/proto/dhcp.sh`
- `package/network/config/netifd/files/lib/network/config.sh`
- `feeds/luci/modules/luci-mod-network/htdocs/luci-static/resources/view/network/interfaces.js`
- `package/network/config/firewall4/Makefile`
- `package/network/config/firewall4/patches/001-firewall4-add-support-for-fullcone-nat.patch`
- `package/network/config/firewall4/patches/002-forbid-using-flow-offload.patch`
- `package/mtk/applications/mtwifi-cfg/files/netifd/mtwifi.sh`
- `package/network/utils/nftables/patches/002-nftables-add-fullcone-expression-support.patch`
- `package/libs/libnftnl/patches/001-libnftnl-add-fullcone-expression-support.patch`
- `docs/archive/MTK_LuCI_mtwifi_Research.md`
