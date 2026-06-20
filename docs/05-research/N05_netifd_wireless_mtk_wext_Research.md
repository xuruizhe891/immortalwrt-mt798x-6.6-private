# netifd wireless 驱动脚本与 MTK WEXT 适配研究

> **研究目标**：理清 OpenWrt `netifd` 的 wireless 驱动脚本 ABI，以及 MTK 闭源 `mt_wifi7` 方案如何通过 `mtwifi.sh` 注册为 netifd wireless 驱动、把 UCI 配置转换成 DAT profile 并启停接口，为标准 mac80211 路径的差异、DBDC 死锁风险和启动时序问题提供排查依据。
>
> **阅读前提**：本文聚焦于 `package/mtk/applications/mtwifi-cfg/files/netifd/mtwifi.sh`、`netifd-wireless.sh` 与 `mtwifi_cfg` 的交互；关于 DAT 转换、DBDC 死锁补丁和 LuCI 调用路径的更多细节，可参考 `docs/archive/MTK_mtwifi_cfg_Research.md`（文档编号 M05）。

---

## 1. 五句话摘要

1. MTK 闭源 `mt_wifi7` 不启动 `hostapd`，而是通过 `/lib/netifd/wireless/mtwifi.sh` 注册为 netifd wireless 驱动脚本，由 netifd 在 `/etc/config/wireless` 变化时调用 `drv_mtwifi_setup` / `drv_mtwifi_teardown`。
2. `netifd-wireless.sh` 提供 `add_driver`、`wireless_add_vif`、`wireless_set_up`、`wireless_set_data` 等 ABI，负责把 netifd 内部的 JSON 配置传递给驱动脚本，并把脚本生成的 VIF / 进程信息通过 `ubus call network.wireless notify` 回传 netifd。
3. `mtwifi.sh` 在 `drv_mtwifi_setup` 中先 `ubus -t 120 wait_for network.interface.lan`，再持有 `/tmp/mtwifi.lock`，用 `l1util get $dev ext_ifname/apcli_ifname` 为 AP / STA VIF 命名，最后把 JSON 经 `json_dump | /sbin/mtwifi_cfg setup` 写入 `.dat` 并启停接口。
4. 与标准 `mac80211.sh` 不同，MTK 路径不通过 nl80211 与 `hostapd` / `wpa_supplicant` 交互，而是让 `mtwifi_cfg` 直接写 DAT profile 并调用 `iwpriv <vif> set ...`（WEXT）下发运行时参数。
5. `/tmp/mtwifi.lock` 用于序列化 setup / teardown，避免多个 netifd 实例并发修改共享的 DAT 与模块状态；DBDC 场景下曾出现“在锁内同步调用 `/sbin/wifi up`”导致的死锁，当前主线已通过后台 `lock -w` 等待并延后拉起修复。

---

## 2. 核心文件

| 仓库路径 | 安装路径（运行时） | 职责 |
|----------|-------------------|------|
| `package/mtk/applications/mtwifi-cfg/files/netifd/mtwifi.sh` | `/lib/netifd/wireless/mtwifi.sh` | MTK wireless 驱动脚本，实现 `drv_mtwifi_setup/teardown`，负责 VIF 命名、加锁、调用 `mtwifi_cfg`。 |
| `package/network/config/wifi-scripts/files/lib/netifd/netifd-wireless.sh` | `/lib/netifd/netifd-wireless.sh` | netifd wireless ABI：封装 `add_driver`、`wireless_add_vif`、`wireless_set_up`、`wireless_set_data` 等，并通过 ubus notify 回传。 |
| `package/network/config/wifi-scripts/files/lib/netifd/wireless/mac80211.sh` | `/lib/netifd/wireless/mac80211.sh` | 标准 mac80211 驱动脚本，作为对比：使用 nl80211、启动 hostapd / wpa_supplicant。 |
| `package/network/config/netifd/files/etc/init.d/network` | `/etc/init.d/network` | procd init 脚本，负责启动 `/sbin/netifd` 并注册 `network`、`wireless` 配置重载触发器。 |
| `package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_cfg` | `/sbin/mtwifi_cfg` | Lua 主控脚本，把 netifd 传来的 JSON 转换为 DAT profile，执行 `mtwifi_up/down/reinstall` 与 `iwpriv` 运行时下发。 |
| `package/network/config/netifd/patches/001-mtk-wifi-compatiable.patch` | （已打入 netifd） | 关闭 netifd `wireless.c` 中对 `disabled` station/vlan/vif 的跳过逻辑，适配 MTK 脚本自行处理 disabled 的行为。 |

---

## 3. netifd 网络配置数据流

### 3.1 启动阶段

```
/etc/init.d/network start
    └─ procd_open_instance
        └─ /sbin/netifd
```

`package/network/config/netifd/files/etc/init.d/network` 中 `start_service()` 直接拉起 `/sbin/netifd`，并设置 `watch network.interface` 供 procd 看门。

### 3.2 配置重载阶段

```
/etc/config/wireless 变化
        │
        ▼
   /sbin/netifd
        │
        ├── 解析 UCI wireless
        ├── 为每个 radio 调用对应驱动脚本
        │   └─ /lib/netifd/wireless/mtwifi.sh
        │       ├─ init_wireless_driver "$@"
        │       ├─ drv_mtwifi_setup <dev> <json>
        │       │   └─ /sbin/mtwifi_cfg setup
        │       └─ wireless_set_up
        │
        ▼
   ubus notify → network.wireless
        │
        ▼
   更新 /sys/class/net 下 VIF 与 bridge 成员关系
```

netifd 在收到 `ubus call network reload` 或 procd reload 触发后，会遍历 `/lib/netifd/wireless/` 下的驱动脚本。每个脚本通过 `add_driver <name>` 注册自己；netifd 再通过 `init_wireless_driver` 传入 `setup` / `teardown` / `dump` 命令和 JSON 数据。

### 3.3 与 `/etc/config/network` 的关系

虽然无线配置主要在 `/etc/config/wireless`，但 `mtwifi.sh` 中显式等待 `network.interface.lan`（见第 6 节），说明 VIF 加入 bridge 前需要 LAN 接口已经存在。`netifd` 最终把 wireless VIF 作为 network device 挂到 `/etc/config/network` 定义的 bridge / VLAN 上。

---

## 4. `netifd-wireless.sh` ABI

`package/network/config/wifi-scripts/files/lib/netifd/netifd-wireless.sh` 是所有 wireless 驱动脚本的公共库。

### 4.1 `init_wireless_driver`

```sh
init_wireless_driver() {
    name="$1"; shift
    cmd="$1"; shift
    case "$cmd" in
        dump)
            add_driver() { ... json_dump ... }
        ;;
        setup|teardown)
            interface="$1"; shift
            data="$1"; shift
            export __netifd_device="$interface"
            add_driver() {
                [[ "$name" == "$1" ]] || return 0
                _wdev_handler "$1" "$cmd"
            }
        ;;
    esac
}
```

- `dump`：netifd 在启动时收集每个驱动支持的 UCI 配置项，`add_driver` 在这里输出 JSON schema。
- `setup|teardown`：`add_driver` 被重写成匹配当前设备名后调用 `_wdev_handler`，最终进入 `drv_<driver>_setup` 或 `drv_<driver>_teardown`。

### 4.2 `_wdev_handler` 与 JSON 数据

```sh
_wdev_handler() {
    json_load "$data"
    json_select config
    _wdev_prepare_channel
    json_select ..
    eval "drv_$1_$2 \"$interface\""
}
```

netifd 把当前 radio 与其所有 VIF 的配置打包成 JSON，`drv_mtwifi_setup` 接收到的就是这份 JSON。

### 4.3 通知回传函数

| 函数 | 命令字 | 作用 |
|------|--------|------|
| `wireless_add_vif <name> <ifname>` | `CMD_SET_DATA=1` | 把 VIF 名称回告 netifd，参数中包含 `interface=<name>`、`ifname=<ifname>`。 |
| `wireless_set_up` | `CMD_UP=0` | 通知 netifd 当前 radio 已完成 setup。 |
| `wireless_set_data <key=val>...` | `CMD_SET_DATA=1` | 设置 radio 级附加数据。 |
| `wireless_add_process <pid> <exe> [required] [keep]` | `CMD_PROCESS_ADD=2` | 注册需要 netifd 看护的进程（MTK 路径未使用）。 |
| `wireless_set_retry <retry>` | `CMD_SET_RETRY=4` | 在 setup 失败时要求 netifd 重试。 |

这些函数最终都通过 `_wdev_notify` 调用：

```sh
_wdev_notify() {
    local options="$1"
    json_close_object
    ubus $options call network.wireless notify "$(json_dump)"
}
```

---

## 5. `mtwifi.sh` 如何初始化驱动并下发配置

`package/mtk/applications/mtwifi-cfg/files/netifd/mtwifi.sh` 主体很短，但覆盖了完整的 setup / teardown 生命周期。

### 5.1 注册与配置 schema

```sh
. /lib/netifd/netifd-wireless.sh
init_wireless_driver "$@"

add_driver mtwifi
```

`init_wireless_driver "$@"` 根据 netifd 传入的命令进入不同分支；脚本末尾 `add_driver mtwifi` 在 `dump` 时输出 schema，在 `setup/teardown` 时触发实际处理。

设备级配置（`drv_mtwifi_init_device_config`）：

```sh
drv_mtwifi_init_device_config() {
    config_add_int txpower beacon_int
    config_add_boolean mu_beamformer dbdc_main whnat
    config_add_string country twt
}
```

接口级配置（`drv_mtwifi_init_iface_config`）：

```sh
drv_mtwifi_init_iface_config() {
    config_add_string 'ssid:string' macfilter bssid kicklow assocthres 'macaddr:macaddr'
    config_add_boolean mlo wmm hidden isolate ieee80211k bss_transition
    config_add_int wpa_group_rekey frag rts dtim_period
    config_add_array 'maclist:list(macaddr)'
    config_add_boolean mumimo_dl mumimo_ul ofdma_dl ofdma_ul amsdu autoba uapsd
}
```

### 5.2 `drv_mtwifi_setup` 完整流程

```sh
drv_mtwifi_setup() {
    ubus -t 120 wait_for network.interface.lan

    local dev="$1"

    json_add_string device "$dev"

    lock $LOCK_FILE

    logger -t "netifd-mtwifi" "up: $dev"

    MTWIFI_AP_IF_PREFIX="$(l1util get $dev ext_ifname)"
    MTWIFI_APCLI_IF_PREFIX="$(l1util get $dev apcli_ifname)"

    AP_IDX=0
    for_each_interface ap mtwifi_vif_ap_set_data

    APCLI_IDX=0
    for_each_interface sta mtwifi_vif_sta_set_data

    json_dump | /sbin/mtwifi_cfg setup

    for_each_interface ap mtwifi_vif_ap_config
    for_each_interface sta mtwifi_vif_sta_config

    wireless_set_up

    lock -u $LOCK_FILE
}
```

步骤说明：

1. `ubus -t 120 wait_for network.interface.lan`：确保 LAN 接口已注册到 ubus，避免后续把 VIF 加入 bridge 时找不到接口。
2. `json_add_string device "$dev"`：把 radio 名加入 JSON，供 `mtwifi_cfg` 通过 `l1dat.devname_ridx[devname]` 定位 DAT profile。
3. `lock $LOCK_FILE`：取得 `/tmp/mtwifi.lock`，序列化对 DAT / 模块状态的修改。
4. 通过 `l1util get $dev ext_ifname` / `apcli_ifname` 拿到 AP 与 APCLI 接口前缀。
5. `for_each_interface ap mtwifi_vif_ap_set_data`：为每个 AP VIF 分配 `mtwifi_ifname`（如 `ra0`, `ra1` ...）。
6. `for_each_interface sta mtwifi_vif_sta_set_data`：为每个 STA VIF 分配 `mtwifi_ifname`（如 `apcli0`）。
7. `json_dump | /sbin/mtwifi_cfg setup`：把完整 JSON 传给 Lua 控制面，完成 UCI → DAT 转换并启停接口。
8. `for_each_interface ap/sta mtwifi_vif_ap/sta_config`：对未 disabled 的 VIF 调用 `wireless_add_vif`，把 `<vif-name>` 回告 netifd。
9. `wireless_set_up`：通知 netifd 当前 radio setup 完成。
10. `lock -u $LOCK_FILE`：释放锁。

### 5.3 `drv_mtwifi_teardown`

```sh
drv_mtwifi_teardown() {
    local dev="$1"

    lock $LOCK_FILE

    logger -t "netifd-mtwifi" "down: $dev"

    /sbin/mtwifi_cfg down "$dev"

    lock -u $LOCK_FILE
}
```

Teardown 同样持锁，直接调用 `mtwifi_cfg down` 关闭该设备下所有 up 状态的 VIF。

---

## 6. 与标准 `mac80211.sh` 的差异

| 维度 | `mac80211.sh`（主线标准） | `mtwifi.sh`（MTK 闭源） |
|------|--------------------------|------------------------|
| 依赖协议栈 | nl80211 / cfg80211 | WEXT（`iwpriv`） |
| 用户态守护进程 | 启动 `hostapd`（AP）、`wpa_supplicant`（STA/Mesh） | 不启动 hostapd / wpa_supplicant |
| 配置载体 | 生成 `hostapd-*.conf`、`wpa_supplicant-*.conf` | 写 MTK DAT profile（`/etc/wireless/mt7981/*.dat` 等） |
| MAC / VIF 命名 | 通过 `wdev_tool` / `iw set name` 动态生成 | 通过 `l1util` 的固定前缀加索引 |
| 进程看护 | `wireless_add_process hostapd/wpa_supplicant` | 无进程注册，靠 `mtwifi_cfg` 直接 `ifconfig up/down` |
| 802.11be / MLO | 由 hostapd 配置 | 由 DAT 字段（`WirelessMode`、`MldGroup` 等）控制 |

`mac80211.sh` 中有大量 nl80211 相关的逻辑，例如：

```sh
hostapd_prepare_device_config "$hostapd_conf_file" nl80211
...
wpa_supplicant_prepare_interface "$ifname" nl80211
```

而 MTK 路径在 `mtwifi_cfg` 中通过 `__exec_iwpriv_cmd` 直接调用：

```lua
function __exec_iwpriv_cmd(ifname, key, val)
    local cmd = string.format("iwpriv %s set %s=%s", ifname, key, tostring(val))
    os.execute(cmd)
end
```

这正是 WEXT 适配层的核心特征。

---

## 7. VIF 命名与 `l1util` 的关系

### 7.1 `l1util` 输出

`package/mtk/applications/mtwifi-cfg/files/l1util/l1util` 从 `/etc/wireless/l1profile.dat` 解析设备属性：

```sh
l1util get <dev> ext_ifname
l1util get <dev> apcli_ifname
```

`get_dev_prop` 直接打印 `l1dat.devname_ridx[dev][prop]`。

### 7.2 `mtwifi.sh` 中的命名规则

```sh
MTWIFI_AP_IF_PREFIX="$(l1util get $dev ext_ifname)"
MTWIFI_APCLI_IF_PREFIX="$(l1util get $dev apcli_ifname)"
```

`mtwifi_vif_ap_set_data`：

```sh
if [ ! $AP_IDX -gt $MTWIFI_MAX_AP_IDX ]; then
    ifname="${MTWIFI_AP_IF_PREFIX}${AP_IDX}"
    AP_IDX=$((AP_IDX+1))
fi
json_add_string "$MTWIFI_CFG_IFNAME_KEY" "$ifname"
```

`MTWIFI_MAX_AP_IDX=15`，因此 AP VIF 命名为 `ra0` ... `ra15`（若前缀为 `ra`）。APCLI 则最多一个，形如 `apcli0`。

### 7.3 `mtwifi_cfg` 中的归属判断

```lua
function vif_in_dev(vif, dev)
    if (vif == dev.main_ifname
        or string.match(vif, utils.esc(dev.ext_ifname).."[0-9]+")
        or string.match(vif, utils.esc(dev.apcli_ifname).."[0-9]+")
        ... ) then
        return true
    end
end
```

`mtwifi_cfg` 同样依赖 `ext_ifname` / `apcli_ifname` 前缀判断接口属于哪个物理设备。

---

## 8. `ubus -t 120 wait_for network.interface.lan` 的原因

`drv_mtwifi_setup` 第一行就是：

```sh
ubus -t 120 wait_for network.interface.lan
```

原因有三：

1. **bridge 成员必须在 bridge 存在后才能加入**。netifd 在 wireless VIF setup 完成后会尝试把 VIF 挂到 `/etc/config/network` 中定义的 bridge（通常是 `lan`）。如果 `lan` 接口还没注册到 ubus，后续操作会失败。
2. **启动时序竞争**。`netifd` 启动后会并发处理 network 与 wireless 配置，wireless 脚本可能先于 `lan` 接口完成初始化。
3. **避免 DBDC / WHNAT 等需要 LAN 状态的场景出错**。部分 MTK 配置（如 `dbdc_main`）在 setup 时需要参考网络接口状态，等待 `lan` 可以显著降低竞态概率。

超时设置为 120 秒，基本覆盖大系统启动窗口；若 120 秒后仍无 `lan`，`ubus` 返回非零，`drv_mtwifi_setup` 会因 netifd 重试机制再次触发。

---

## 9. `/tmp/mtwifi.lock` 的语义与 DBDC 死锁

### 9.1 锁的语义

`/tmp/mtwifi.lock` 是一个 `lock` / `lock -u` 使用的文件锁：

```sh
LOCK_FILE="/tmp/mtwifi.lock"
...
lock $LOCK_FILE
...
lock -u $LOCK_FILE
```

它用于保证同一时刻只有一个 netifd wireless 流程在执行 `mtwifi_cfg setup/down`。因为 `mtwifi_cfg` 会：

- 读写共享的 DAT profile；
- 在 DBDC 场景下 `rmmod/modprobe` 影响多个逻辑设备的内核模块；
- 调用 `ifconfig` 启停同一块芯片上的多个 VIF。

没有这把锁，多个 radio 并发 setup 会导致配置覆盖或模块状态不一致。

### 9.2 DBDC 死锁历史（引用 M05）

`docs/archive/MTK_mtwifi_cfg_Research.md` 第 4 节详细描述了旧版 DBDC 死锁：

```
netifd: drv_mtwifi_setup("band0")
   ├─ lock /tmp/mtwifi.lock
   ├─ /sbin/mtwifi_cfg setup
   │   ├─ diff 命中 reinstall_cfgs
   │   ├─ mtwifi_down(全部设备)
   │   ├─ mtwifi_reinstall()
   │   ├─ mtwifi_up("band0")
   │   └─ os.execute("/sbin/wifi up band1")   <-- 同步等待
   │         └─ netifd: drv_mtwifi_setup("band1")
   │               └─ lock /tmp/mtwifi.lock   <-- 阻塞
   └─ 等待 os.execute 返回 ←──────────────────── 死锁
```

### 9.3 当前主线的修复

当前 `package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_cfg` 中已改为：

```lua
os.execute("( lock -w /tmp/mtwifi.lock && /sbin/wifi up " .. k .. " ) >/tmp/mtwifi-defer-" .. k .. ".log 2>&1 &")
```

要点：

- 不立即同步调用 `/sbin/wifi up`；
- 启动后台 shell，先 `lock -w /tmp/mtwifi.lock` 等待当前 setup 流程释放锁，再执行拉起；
- 输出重定向到 `/tmp/mtwifi-defer-<dev>.log`，便于排查延后流程是否失败。

因此当前主线已无该死锁，但在阅读旧版本或回滚时仍需注意此补丁。

---

## 10. `001-mtk-wifi-compatiable.patch` 的作用

`package/network/config/netifd/patches/001-mtk-wifi-compatiable.patch` 修改了 netifd `wireless.c` 中的三处代码：

- `wireless_station_add`
- `wireless_vlan_add`
- `wireless_interface_add`

原逻辑：

```c
cur = tb[STA_ATTR_DISABLED];   // 或 VLAN_ATTR_DISABLED / VIF_ATTR_DISABLED
if (cur && blobmsg_get_bool(cur))
    return;
```

补丁把这三处 `disabled` 提前返回注释掉了。也就是说，即使某个 VIF / station / vlan 被标记为 `disabled`，netifd 仍会创建对应的内部对象。

这与 `mtwifi.sh` 中的处理相呼应：`mtwifi_vif_ap_config` / `mtwifi_vif_sta_config` 自行判断 `disabled` 并决定是否调用 `wireless_add_vif`：

```sh
json_get_var disabled disabled
[ "$disabled" = "1" ] && return
```

如果不打这个补丁，netifd 会跳过 disabled VIF，`mtwifi_cfg` 收到的 JSON 中将缺少这些接口，导致 DAT profile 中对应槽位无法被显式清空，可能残留旧配置。

---

## 11. 排查命令

### 11.1 查看 wireless 状态

```sh
ubus call network.wireless status
ubus call network.interface.lan status
/sbin/wifi status
```

### 11.2 查看 netifd / mtwifi 日志

```sh
logread -f | grep -E 'netifd|mtwifi'
logread | grep -E 'netifd-mtwifi|mtwifi-cfg'
cat /tmp/mtwifi.log
cat /tmp/mtwifi-defer-*.log
```

### 11.3 查看锁与进程

```sh
ls -l /tmp/mtwifi.lock
ps w | grep mtwifi
pgrep -af 'mtwifi_cfg'
```

### 11.4 查看模块与接口

```sh
ls /sys/module/ | grep -E 'mt_wifi|mtk_warp'
ls /sys/class/net/ | grep -E '^(ra|rai|apcli|rax)'
iwpriv <vif> show DriverInfo
```

### 11.5 手动触发 setup / down

```sh
# 通过 netifd 标准入口
/sbin/wifi up <dev>
/sbin/wifi down <dev>

# 直接调用 mtwifi_cfg（需要手动构造 JSON，通常不推荐）
/sbin/mtwifi_cfg down <dev>
```

---

## 12. 待进一步研究

1. **netifd wireless ABI 版本兼容性**：当前 `netifd-wireless.sh` 中的命令字（`CMD_UP=0`、`CMD_SET_DATA=1` 等）与 netifd C 代码中的枚举是否一一对应？未来升级 netifd 时是否需要同步调整 `package/network/config/netifd/patches/001-mtk-wifi-compatiable.patch`？
2. **`wireless_add_vif` 的 ubus notify 机制**：netifd 收到 `CMD_SET_DATA` 后如何更新 `network.wireless` 状态、如何把 VIF 挂到 bridge、何时触发 `network.interface.lan` 的 device 成员变更，值得结合 netifd `wireless.c` 进一步跟踪。
3. **`mtwifi_cfg` 对 `disabled` VIF 的 DAT 清理是否彻底**：虽然 `mtwifi.sh` 跳过 disabled VIF 的 `wireless_add_vif`，但 `mtwifi_cfg` 在重置 vif 配置时仍以 `bssid_num` 为循环范围，需确认 disabled 接口对应的 DAT 槽位不会被遗留。
4. **多 SKU / 三频设备下的 `l1util` 前缀分配**：当设备存在多个 DBDC band 或三频时，`ext_ifname` / `apcli_ifname` 是否会冲突，`MTWIFI_MAX_AP_IDX=15` 是否在所有 SKU 下都足够。
5. **`ubus -t 120 wait_for network.interface.lan` 的失效场景**：如果用户把 `lan` 改名或删除，该等待会超时；是否应改为等待当前 VIF 实际依赖的 bridge，而不是硬编码 `lan`。

---

*文档编号：N05*
