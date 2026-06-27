# MTK mtwifi-cfg 控制面研究记录（MT798x / TL-7DR7230 v2）

> **研究目标**：理清 `mtwifi-cfg` 在 OpenWrt 网络栈中的位置、核心函数职责、DBDC 重载路径与死锁补丁状态，以及 `luci-app-mtwifi-cfg` 如何触发配置生效，为后续 Wi-Fi 启动失败、接口卡死、DBDC 切换异常等问题提供排障依据。
>
> **阅读前提**：本仓库 MTK 闭源 Wi-Fi 方案使用 `mtwifi-cfg` 作为 UCI 配置到 MTK DAT profile 的转换层，配合 `netifd` 的 `wireless` 驱动脚本完成接口生命周期管理。当前分析基于 `package/mtk/applications/mtwifi-cfg/` 与 `luci-app-mtwifi-cfg/` 源码。

---

## 1. 五句话摘要

1. `mtwifi-cfg` 是 MTK 闭源 Wi-Fi 在 OpenWrt 上的控制面适配层：netifd 通过 `/lib/netifd/wireless/mtwifi.sh` 调用 `/sbin/mtwifi_cfg`，把 UCI `/etc/config/wireless` 翻译成 MTK 驱动可识别的 DAT profile，并通过 `iwpriv` 下发运行时参数。
2. 核心入口为 `mtwifi_cfg_setup`（UCI → DAT → 驱动生效）、`mtwifi_up`/`mtwifi_down`（接口启停）、`mtwifi_reinstall`（rmmod/modprobe 重载 `mt_wifi`/`mtk_warp`/`mtk_warp_proxy`）；其中 `reinstall_cfgs` 列表决定哪些配置变更必须触发驱动重载。
3. DBDC 设备在 `mtwifi_cfg_setup` 中走特殊分支：当 `reinstall_cfgs` 中某一项发生变化时，会先把所有虚拟设备 down 掉，再 `mtwifi_reinstall()`，然后为当前设备 `mtwifi_up()`，其余设备通过 `/sbin/wifi up <dev>` 延后拉起。
4. 上述 DBDC 重载分支容易出现死锁：netifd 持有 `/tmp/mtwifi.lock` 时同步调用 `/sbin/wifi up` 会导致 netifd 再次尝试加锁而循环等待；当前仓库已合并补丁，改为 `lock -w /tmp/mtwifi.lock && /sbin/wifi up <dev>` 后台等待锁释放，并引入 `/sys/module` 与 `/sys/class/net` 轮询替代固定 sleep。
5. LuCI 面板 `wireless-mtk.js` 本质上是标准 LuCI 表单视图，用户点击“保存&应用”后由 `ui.changes.apply()` 把 UCI 变更提交给 netifd，而“重启”按钮则直接调用 `fs.exec('/sbin/wifi', ['up', section_id])` 触发驱动重配。

---

## 2. 模块定位：mtwifi-cfg 在 OpenWrt 网络栈中的位置

### 2.1 调用链

```
LuCI / CLI / netifd
        │
        ▼
   /sbin/wifi up|down <dev>
        │
        ▼
   /lib/netifd/wireless/mtwifi.sh
   （drv_mtwifi_setup / drv_mtwifi_teardown）
        │   lock /tmp/mtwifi.lock
        ▼
   /sbin/mtwifi_cfg setup|down <dev>
        │
        ▼
   UCI json ──► mtwifi_cfg_setup()
        │
        ├──► load_profile(dev.profile_path)   读旧 DAT
        ├──► 转换 UCI 字段为 DAT 字段
        ├──► save_profile()                   写回 DAT
        ├──► diff_cfg() 对比新旧 DAT
        ├──► 若 diff 命中 reinstall_cfgs：mtwifi_reinstall()
        ├──► mtwifi_up() / mtwifi_down()      ifconfig 启停接口
        └──► mtwifi_cfg_iwpriv_hook()         iwpriv <vif> set ...
        │
        ▼
   MTK 闭源驱动（mt_wifi / mtk_warp / mtk_warp_proxy）
        │
        ▼
   atenl / iwpriv / procfs 进一步调参
```

### 2.2 关键文件职责

| 文件 | 安装路径 | 职责 |
|------|----------|------|
| `files/netifd/mtwifi.sh` | `/lib/netifd/wireless/mtwifi.sh` | netifd wireless 驱动脚本，负责 UCI 解析、vif 命名、加锁并调用 `/sbin/mtwifi_cfg`。 |
| `files/mtwifi-cfg/mtwifi_cfg` | `/sbin/mtwifi_cfg` | 主控 Lua 脚本，`setup`/`down` 动作入口，完成 UCI → DAT 转换与接口/驱动生命周期控制。 |
| `files/mtwifi-cfg/mtwifi_utils.lua` | `/usr/lib/lua/mtwifi_utils.lua` | 工具库：文件存在性、管道读取、token 拼接、模块/接口状态轮询。 |
| `files/mtwifi-cfg/mtwifi_defs.lua` | `/usr/lib/lua/mtwifi_defs.lua` | 常量表：`vif_cfgs`、`reinstall_cfgs`、`enc2dat`、国家码区域等。 |
| `files/l1util/l1util` | `/sbin/l1util`（`/sbin/l1dat` 软链） | 解析 `/etc/wireless/l1profile.dat`，提供设备列表与属性查询。 |
| `files/mtwifi.sh` | `/lib/wifi/mtwifi.sh` | 设备探测脚本，在 `mt_wifi` 模块加载后生成默认 UCI 配置。 |
| `files/hotplug/10-mtwifi-detect` | `/etc/hotplug.d/net/10-mtwifi-detect` | 热插拔探测，辅助识别新 Wi-Fi 设备。 |

### 2.3 Makefile 要点

`package/mtk/applications/mtwifi-cfg/Makefile` 中：

- `DEPENDS:=+iwinfo +wifi-dats +wifi-scripts +lua-cjson +datconf-lua @!PACKAGE_luci-app-mtk @!PACKAGE_wifi-profile`
  - 依赖 `wifi-dats` 提供 DAT profile 模板；
  - 依赖 `datconf-lua` 读写 DAT；
  - 与旧版 `luci-app-mtk`、`wifi-profile` 互斥。
- 安装路径覆盖 `/sbin`、`/usr/lib/lua`、`/lib/netifd/wireless/`、`/lib/wifi/`、`/etc/hotplug.d/net/`。

---

## 3. 关键函数说明

### 3.1 `mtwifi_cfg_setup(argv)`

入口动作 `"setup"`，从标准输入读取 netifd 发来的 JSON 配置。

主要流程（`mtwifi_cfg:383-773`）：

1. 解析 JSON 得到 `cfg`，取出 `cfg.device`。
2. 通过 `l1dat.devname_ridx[devname]` 找到设备元数据，打开 `dev.profile_path` 加载旧 DAT。
3. `vif_count(cfg)` 校验 vif 数量、AP 数量、APCLI 数量合法性。
4. 根据 `cfg.config.band` + `cfg.config.htmode` 计算 `WirelessMode`（2g/5g/6g × N/AC/AX/BE）。
5. 根据 htmode 数字部分设置 `HT_BW`、`VHT_BW`、`HT_BSSCoexistence`。
6. 转换 channel、country、txpower、mu_beamformer、twt、MLO 等芯片级/接口级参数到 DAT 字段。
7. 重置并重新填充所有 vif 级字段：`SSID`、`WPAPSK`、`AuthMode`、`EncrypType`、`MacAddress`、`AccessPolicy`、`MldGroup` 等。
8. `diff_cfg(dats_orig, dats)` 得到变更集合。
9. `save_profile(dats, profile)` 写回 DAT。
10. 检查变更是否命中 `defs.reinstall_cfgs`，决定是否 `reinstall_wifidrv = true`。
11. 进入 DBDC 或非 DBDC 分支执行 `mtwifi_up`/`mtwifi_down`/`mtwifi_reinstall`。
12. 最后调用 `mtwifi_cfg_iwpriv_hook(cfg)` 下发 `KickStaRssiLow`、`AssocReqRssiThres` 以及 APCLI 自动连接。

### 3.2 `mtwifi_up(devname, cfg, restore_vifs, is_dbdc)`

负责把指定设备的虚拟接口拉起。

- 普通路径：遍历 `cfg.interfaces`，对所有未 disabled 的 AP/STA vif 执行 `ifconfig <vif> up`。
- DBDC 路径（`is_dbdc == true`）：
  - 先检查主设备（`INDEX_1_1`）是否已初始化（通过 `/sys/class/net/<main_ifname>/address` 判断）。
  - 若未初始化，先 `ifup(main_ifname)`，等待接口 up，再 `ifdown(main_ifname)` 完成芯片初始化。
  - 若传入 `restore_vifs`，则仅恢复这些已存在的 vif（先 AP 后 APCLI），避免重新生成整套配置。

### 3.3 `mtwifi_down(devname, cfg)`

负责把指定设备的 up 状态虚拟接口 down 掉。

- 遍历 `/sys/class/net` 中所有接口，用 `vif_in_dev(vif, dev)` 判断是否属于本设备。
- 对 up 状态的接口执行 `ifconfig <vif> down`。
- 若 `cfg` 存在且 `devname ~= cfg.device`（DBDC 场景下处理兄弟设备），把 down 掉的接口列表返回给上层，用于后续 `restore_vifs`。

### 3.4 `mtwifi_reinstall()`

在配置变更触及芯片级参数时，rmmod/modprobe 重新加载 MTK Wi-Fi 内核模块。

当前卸载顺序：

```lua
os.execute("rmmod mtk_warp_proxy")
os.execute("rmmod mtk_warp")
os.execute("rmmod mt_wifi")
```

加载顺序：

```lua
os.execute("modprobe mt_wifi")
os.execute("modprobe mtk_warp")
os.execute("modprobe mtk_warp_proxy")
```

注意：当前版本已通过 `mtwifi_utils.wait_for_module_loaded/unloaded()` 轮询 `/sys/module/<name>`，替代了早期固定 sleep，减少因等待时间不足或过长导致的重载失败。


**`mtwifi_utils` token 操作细节**：

- `token_set(str, n, v)`：向分号分隔字符串的第 n 个 token 写入 v。重要行为：如果当前 token 数不足 n，会用 v 填充间隙（例如 str="A" 时 `token_set(str, 3, "C")` 返回 `A;C;C`）。这就是 per-VIF dat 字段（如 `HT_GI`）支持多 VIF 独立值的机制——每个 VIF 占一个 token 位置，第 1 个 VIF 对应 token 1，以此类推。
- `token_get(str, n, v)`：读取第 n 个 token，不存在时返回默认值 v。
- `read_pipe(pipe)`：执行 shell 命令并读取 stdout，最多重试 10 次（应对 cat 文件瞬时不存在等竞争条件）。
- 等待函数族（`wait_for_condition` / `wait_for_module_loaded` / `wait_for_module_unloaded` / `wait_for_iface` / `wait_for_iface_state`）：基于 `nixio.nanosleep` 的高精度轮询，超时默认 10 秒，间隔 0.2 秒。替代了旧版固定 `sleep()`。

**`l1dat_parser` 设备索引结构**：

- 输入：`/etc/wireless/l1profile.dat`（L1 硬件 profile，格式为 `KEY=VALUE`，`INDEX0_*` 到 `INDEXN_*` 索引芯片实例）。
- 输出两套反向索引：`devname_ridx[devname]` 和 `ifname_ridx[ifname]`，均 O(1) 查询。
- DBDC 设备的 devname 格式：`INDEX_N_subidx`（例如 MT7992 DBDC 有 `MT7992_1_1` 和 `MT7992_1_2` 两个 devname），每个指向独立 band 的 `profile_path`（如 `mt7992.b0.dat` 和 `mt7992.b1.dat`）。
- 非 DBDC 设备的 devname 格式：`INDEX_N`（无 subidx 后缀）。
- `add_default_value()` 自动补齐接口名：`ext_ifname = main_ifname + "_"`、`apcli_ifname = "apcli" + N + "_"` 等。
- 全局最大限制：`MAX_NUM_APCLI=1`、`MAX_NUM_WDS=4`、`MAX_NUM_MESH=1`、`MAX_NUM_EXTIF=16`、`MAX_NUM_DBDC_BAND=2`。

**`datconf` 库**：

- 编译后的 C 二进制库（`datconf.so`），通过 `require "datconf"` 加载。
- 底层依赖 `libkvcutil`（Key-Value 配置 C 库）和 `kvcedit`（KV 编辑命令行工具）。
- 暴露给 Lua 的 API：`openfile(path)` 返回 dat 对象、`getall()` 读取全部 KV、`merge(cfgs)` 合并 KV、`close(true)` 保存并关闭（`true`=flush 到磁盘+sync）。

### 3.5 `reinstall_cfgs` 与配置生效方式的关系

`mtwifi_defs.lua` 中定义：

```lua
mtwifi_defs.reinstall_cfgs = {
    "BssidNum", "WHNAT", "E2pAccessMode",
    "HT_RxStream", "HT_TxStream", "WdsEnable"
}
```

含义：当 `diff_cfg` 中这些 DAT 键任意一个发生变化时，必须重载 Wi-Fi 驱动。

| 配置场景 | 是否命中 `reinstall_cfgs` | 实际动作 |
|----------|---------------------------|----------|
| 仅修改 SSID / 密码 / 隐藏 / 加密方式 | 否 | `mtwifi_down` → `mtwifi_up`，不重启驱动，仅重写 DAT 并 ifconfig 启停接口。 |
| 修改 WHNAT、BssidNum、E2pAccessMode、HT_RxStream、HT_TxStream、WdsEnable | 是 | 非 DBDC：`down` → `reinstall` → `up`；DBDC：所有设备 down → reinstall → 当前设备 up + 其余设备延后 `wifi up`。 |
| 修改 channel / country / htmode（带宽） | 部分会触发 DAT 重写并 down/up；htmode 变更可能同时改变 `WirelessMode`，通常走 down/up 而不一定命中 reinstall_cfgs。 |

> 实践中，WHNAT 开关常触发驱动重载，也会触发 DBDC 死锁问题。

---

## 4. DBDC 路径与死锁补丁位置

### 4.1 DBDC 识别

- `l1dat_parser` 从 `/etc/wireless/l1profile.dat` 解析出 `main_ifname`、`ext_ifname`、`apcli_ifname` 等；DBDC 设备通常形如 `ra0;rai0`。
- `mtwifi_cfg_setup` 通过 `string.find(profile, "dbdc")` 判断当前设备是否属于 DBDC profile。
  > ⚠️ 注意：当前 MT7992 的 `l1profile.dat` 中 `profile_path` 为 `mt7992.b0.dat;mt7992.b1.dat`，并不含 `dbdc` 子串；`string.find(profile, "dbdc")` 会失效。更可靠的 DBDC 判断应检查 `l1dat` 中 `main_ifname` 是否包含 `;`（如 `ra0;rai0`），或 `profile_path` 中是否包含多个分号分隔的 `.dat`。
- DBDC 下同一物理芯片被拆成多个逻辑设备（如 2.4G/5G 分离），因此配置变更常需要同步影响兄弟设备。

### 4.2 死锁风险点

详细分析请参考 `docs/archive/MTK_Wifi7_Closed_Stack_Research.md` 第 **11.4 节**。

简化路径：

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

### 4.3 当前仓库的补丁状态

当前 `mtwifi_cfg` 已合并修复（对应 git 历史中的 `fix/mtwifi-cfg-dbdc-deadlock` → `68802132bf`）：

```lua
os.execute("( lock -w /tmp/mtwifi.lock && /sbin/wifi up " .. k .. " ) >/tmp/mtwifi-defer-" .. k .. ".log 2>&1 &")
```

要点：

- 不立即同步调用 `wifi up`，而是启动一个后台 shell，先 `lock -w /tmp/mtwifi.lock` 等待当前 netifd 流程释放锁，再执行 `/sbin/wifi up`。
- 输出重定向到 `/tmp/mtwifi-defer-<dev>.log`，便于排查延后拉起是否失败。
- `mtwifi_reinstall()` 中引入 `wait_for_module_loaded/unloaded()`，避免固定 sleep 导致的时序问题。

因此，当前代码已不存在该死锁，但阅读旧版本或回滚时仍需注意此补丁。

---

## 5. luci-app-mtwifi-cfg 如何调用 UCI / ubus / mtwifi-cfg

### 5.1 入口文件

`package/mtk/applications/luci-app-mtwifi-cfg/root/usr/share/luci-app-mtwifi-cfg/wireless-mtk.js`

该文件在首次安装时通过 `root/etc/uci-defaults/luci-app-mtwifi-cfg.default` 覆盖到 `/www/luci-static/resources/view/network/wireless.js`。

### 5.2 调用方式

| 场景 | 调用路径 | 说明 |
|------|----------|------|
| 常规保存并应用 | `uci.set/uci.unset` → `map.save()` → `ui.changes.apply()` | 由 LuCI 核心把 UCI diff 通过 ubus 提交给 netifd，netifd 再调用 `mtwifi.sh` → `mtwifi_cfg setup`。 |
| 重启整个 radio | `fs.exec('/sbin/wifi', ['up', section_id])` | 在 `wireless-mtk.js:2498` 处直接调用 `/sbin/wifi up <dev>`，绕开 ubus 的批量 apply，等价于命令行手动重启。 |
| 启用/禁用单个网络 | `network_updown()` 中直接 `uci.set/unset disabled` → `map.save()` → `ui.changes.apply()` | 与常规保存路径一致。 |
| 扫描周围 AP | `handleScan` / `handleScanRefresh` | 通过 LuCI `network` 对象获取扫描结果，不直接调用 mtwifi-cfg。 |
| 状态轮询 | `poll_status` | 周期性通过 `network.getWifiDevices()`、`network.getWifiNetworks()`、`getAssocList()` 刷新界面。 |

### 5.3 关键观察

- `wireless-mtk.js` 本身**不直接读写 DAT profile**，所有操作都先落到 UCI `/etc/config/wireless`。
- 真正触发驱动重载的是 netifd 对 `/lib/netifd/wireless/mtwifi.sh` 的调用，而不是 LuCI。
- 由于“重启”按钮直接 `fs.exec('/sbin/wifi', ['up', ...])`，在 DBDC 场景下同样会经过 `/tmp/mtwifi.lock`，因此仍可能受锁等待影响（当前补丁已避免死锁，但可能出现短暂延迟）。

---

## 6. 常用排查命令

### 6.1 查看 mtwifi-cfg 日志

```sh
logread | grep -E 'mtwifi|netifd-mtwifi'
cat /tmp/mtwifi.log          # mtwifi_cfg 的详细 debug 输出
cat /tmp/mtwifi-defer-*.log  # DBDC 延后拉起的后台日志
```

### 6.2 查看网络与无线状态

```sh
ubus call network.wireless status
ubus call network.interface.lan status
/sbin/wifi status
```

### 6.3 检查锁与模块状态

```sh
ls -l /tmp/mtwifi.lock       # 锁是否被持有
pgrep -af 'mtwifi_cfg'       # 是否有 mtwifi_cfg 进程在跑
ls /sys/module/ | grep -E 'mt_wifi|mtk_warp|mtkwarp'
ls /sys/class/net/ | grep -E '^(ra|rai|apcli|rax)'
```

### 6.4 手动重载与调试

```sh
# 手动 down 单个设备
/sbin/mtwifi_cfg down <dev>

# 手动 setup（需要传入 netifd 风格的 JSON，通常直接 /sbin/wifi up 更方便）
/sbin/wifi up <dev>
/sbin/wifi down <dev>

# 查看 DAT profile 是否已按 UCI 更新
cat /etc/wireless/mt7981/<dev>.dat
```

### 6.5 iwpriv 运行时验证

```sh
iwpriv <vif> show DriverInfo
iwpriv <vif> set KickStaRssiLow=<val>
iwpriv <vif> set AssocReqRssiThres=<val>
```

---

## 7. 待进一步研究

1. **`mtwifi_cfg_iwpriv_hook` 的完整参数映射**：目前仅看到 `kicklow`、`assocthres` 两个运行时 iwpriv 配置，是否有更多需要在 setup 后动态下发的参数（如 DFS、TxBf、MU-MIMO 开关）待补齐。**2026-06-27 补充**：驱动侧暴露约 670 条 iwpriv 命令（~420 set + ~250 show，见 `ap_cfg.c:803-3099`），包括 BSS Color 独立 iwpriv 通道 `set_color_dbg`/`show_bsscolor_proc`（`cmm_info.c:4983/14900`），这些不经过 mtwifi_cfg 的 Lua 层。
2. **`l1dat_parser` 与多 SKU 兼容性**：`l1profile.dat` 的解析逻辑在 DBDC、三频、MT7988/MT799x 混用场景下如何确保设备索引正确，特别是 `subidx`/`mainidx` 与 UCI section name 的对应关系。
3. **`mtwifi_reinstall` 的可靠性**：虽然已引入 `/sys/module` 轮询，但 `mtk_warp_proxy` 依赖关系复杂，在系统负载高或固件加载慢时是否仍会出现模块未就绪就继续 `up` 的情况，需要在目标设备上通过压力测试验证。
4. **LuCI “保存&应用” 与 `/sbin/wifi up` 的竞态**：当用户快速连续点击“保存并应用”与“重启”时，netifd 与 LuCI 直接调用 `/sbin/wifi` 可能产生多次锁竞争，是否有队列化或去重机制。
5. **WHNAT 开关与 HNAT/WARP 的衔接**：WHNAT 作为 `reinstall_cfgs` 成员，其开关会触发驱动重载，与 `MTK_HNAT_Research.md` 中 WHNAT/WED 数据路径如何协同，仍需结合运行时调试。

---

## 勘误记录

| 时间 | 位置 | 修正内容 | 原错误原因 |
|------|------|----------|------------|
| 2026-06-15 | 第 4.1 节 | 补充说明 `string.find(profile, "dbdc")` 对当前 MT7992 `.dat` 路径会失效，建议用 `main_ifname` 是否含 `;` 判断 DBDC | 未核对当前 `l1profile.dat` 实际内容，直接沿用旧项目/旧芯片的 `dbdc` 命名假设 |

---

*文档编号：M05*
