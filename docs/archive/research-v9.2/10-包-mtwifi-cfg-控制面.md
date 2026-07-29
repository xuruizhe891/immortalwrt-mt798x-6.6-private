# MTK mtwifi-cfg 控制面研究记录

> **研究目标**：理清 `mtwifi-cfg` 在 OpenWrt 网络栈中的位置、核心函数职责、datconf 库 API、l1dat 索引结构、DBDC 重载路径与死锁补丁状态，为后续 Wi-Fi 启动失败、接口卡死、DBDC 切换异常等问题提供排障依据。
>
> **代码路径**：`package/mtk/applications/mtwifi-cfg/`
>
> **阅读前提**：本仓库 MTK 闭源 Wi-Fi 方案使用 `mtwifi-cfg` 作为 UCI 配置到 MTK DAT profile 的转换层，配合 `netifd` 的 `wireless` 驱动脚本完成接口生命周期管理。

> **版本：V2（2026-06-30 重组）** — 按仓库代码路径重新分块，合并 `tmp/ai-sessions/` 精读/深读笔记。上一版本：V1（原 03-14 旧编号文档）。
---

## 1. 模块定位与调用链

### 1.1 调用链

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

### 1.2 关键文件职责

| 文件 | 安装路径 | 职责 |
|------|----------|------|
| `files/netifd/mtwifi.sh` | `/lib/netifd/wireless/mtwifi.sh` | netifd wireless 驱动脚本，负责 UCI 解析、vif 命名、加锁并调用 `/sbin/mtwifi_cfg`。 |
| `files/mtwifi-cfg/mtwifi_cfg` | `/sbin/mtwifi_cfg` | 主控 Lua 脚本，`setup`/`down` 动作入口，完成 UCI → DAT 转换与接口/驱动生命周期控制。 |
| `files/mtwifi-cfg/mtwifi_utils.lua` | `/usr/lib/lua/mtwifi_utils.lua` | 工具库：文件存在性、管道读取、token 拼接、模块/接口状态轮询。 |
| `files/mtwifi-cfg/mtwifi_defs.lua` | `/usr/lib/lua/mtwifi_defs.lua` | 常量表：`vif_cfgs`、`reinstall_cfgs`、`enc2dat`、国家码区域等。 |
| `files/l1util/l1util` | `/sbin/l1util`（`/sbin/l1dat` 软链） | 解析 `/etc/wireless/l1profile.dat`，提供设备列表与属性查询。 |
| `files/mtwifi.sh` | `/lib/wifi/mtwifi.sh` | 设备探测脚本，在 `mt_wifi` 模块加载后生成默认 UCI 配置。 |
| `files/hotplug/10-mtwifi-detect` | `/etc/hotplug.d/net/10-mtwifi-detect` | 热插拔探测，辅助识别新 Wi-Fi 设备。 |

### 1.3 Makefile 要点

`package/mtk/applications/mtwifi-cfg/Makefile` 中：

- `DEPENDS:=+iwinfo +wifi-dats +wifi-scripts +lua-cjson +datconf-lua @!PACKAGE_luci-app-mtk @!PACKAGE_wifi-profile`
  - 依赖 `wifi-dats` 提供 DAT profile 模板；
  - 依赖 `datconf-lua` 读写 DAT；
  - 与旧版 `luci-app-mtk`、`wifi-profile` 互斥。
- 安装路径覆盖 `/sbin`、`/usr/lib/lua`、`/lib/netifd/wireless/`、`/lib/wifi/`、`/etc/hotplug.d/net/`。

### 1.4 安装路径映射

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

### 1.5 依赖包关系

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

---

## 2. 关键函数说明

### 2.1 `mtwifi_cfg_setup(argv)`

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

### 2.2 `mtwifi_up(devname, cfg, restore_vifs, is_dbdc)`

负责把指定设备的虚拟接口拉起。

- 普通路径：遍历 `cfg.interfaces`，对所有未 disabled 的 AP/STA vif 执行 `ifconfig <vif> up`。
- DBDC 路径（`is_dbdc == true`）：
  - 先检查主设备（`INDEX_1_1`）是否已初始化（通过 `/sys/class/net/<main_ifname>/address` 判断）。
  - 若未初始化，先 `ifup(main_ifname)`，等待接口 up，再 `ifdown(main_ifname)` 完成芯片初始化。
  - 若传入 `restore_vifs`，则仅恢复这些已存在的 vif（先 AP 后 APCLI），避免重新生成整套配置。

### 2.3 `mtwifi_down(devname, cfg)`

负责把指定设备的 up 状态虚拟接口 down 掉。

- 遍历 `/sys/class/net` 中所有接口，用 `vif_in_dev(vif, dev)` 判断是否属于本设备。
- 对 up 状态的接口执行 `ifconfig <vif> down`。
- 若 `cfg` 存在且 `devname ~= cfg.device`（DBDC 场景下处理兄弟设备），把 down 掉的接口列表返回给上层，用于后续 `restore_vifs`。

### 2.4 `mtwifi_reinstall()`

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

### 2.5 `reinstall_cfgs` 与配置生效方式的关系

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

### 2.6 `mtwifi_cfg` 中的配置验证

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
| encryption 不在 enc2dat 表中 | 回退到 OPEN, 写日志告警 |

---

## 3. datconf 库

### 3.1 包概述

`datconf` 位于 `package/mtk/applications/datconf/`，构建系统为 CMake，源码通过 tarball 下载（`PKG_REVISION=757f9679`），不在仓库中。

产出 4 个包：

| 包名 | 类型 | 安装内容 | 说明 |
|------|------|----------|------|
| `libkvcutil` | Libraries | `/lib/libkvcutil.so*` | 键值对配置文件的 C 库 |
| `kvcedit` | Utilities | `/usr/bin/kvcedit` | 键值对配置文件编辑命令行工具 |
| `datconf` | MTK Properties > Applications | `/usr/bin/datconf` | 编辑 MediaTek WiFi 驱动 dat 文件的命令行工具 |
| `datconf-lua` | MTK Properties > Applications | `/usr/lib/lua/datconf.so` | datconf 的 Lua 绑定（供 mtwifi_cfg 调用） |

依赖关系：`kvcedit` → `libkvcutil`；`datconf` → `kvcedit`；`datconf-lua` → `datconf` + `liblua`。

### 3.2 datconf Lua API

编译后的 C 二进制库（`datconf.so`），通过 `require "datconf"` 加载。底层依赖 `libkvcutil`（Key-Value 配置 C 库）和 `kvcedit`（KV 编辑命令行工具）。

暴露给 Lua 的 API：

```lua
-- 打开 dat 文件，返回 config 对象
cfgobj = datconf.openfile(path)

-- 读取所有键值对为 Lua table
cfgs = cfgobj:getall()

-- 合并配置（将 table 中的键值写入 dat 对象）
cfgobj:merge(cfgs)

-- 关闭并提交（true = 写入文件 + sync）
cfgobj:close(true)

-- 直接解析原始文本
cfgs = datconf.parse(raw_text)
```

### 3.3 dat 文件格式

- 第一行必须是 `Default`（驱动解析要求）
- 后续行为 `Key=Value` 格式
- `;` 分隔多个值（如 `ra0;rai0` 表示 DBDC 双 band / 多 BSS 参数）
- `#` 开头为注释
- `[Bb]and:` 行定义 SKU 表的频段头

### 3.4 mtwifi_cfg 中的 dat 文件读写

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

### 3.5 dat 模板文件结构（MT7992 为例）

| 文件 | 路径 | 说明 |
|------|------|------|
| l1profile.dat | `/etc/wireless/l1profile.dat` | L1 profile，定义设备→dat 文件映射 |
| 初始化 dat | `/etc/wireless/mediatek/mt7992.1.dat` | 含 `WHNAT=1`, `E2pAccessMode=2` 等芯片级参数 |
| 2.4G band dat | `/etc/wireless/mediatek/mt7992.b0.dat` | 2.4G band 全参数模板 |
| 5G band dat | `/etc/wireless/mediatek/mt7992.b1.dat` | 5G band 全参数模板 |

---

## 4. l1dat_parser 设备索引

### 4.1 输入与输出

- 输入：`/etc/wireless/l1profile.dat`（L1 硬件 profile，格式为 `KEY=VALUE`，`INDEX0_*` 到 `INDEXN_*` 索引芯片实例）。
- 输出两套反向索引：`devname_ridx[devname]` 和 `ifname_ridx[ifname]`，均 O(1) 查询。

### 4.2 设备名格式

| 类型 | 格式 | 示例 | 说明 |
|------|------|------|------|
| 非 DBDC | `INDEX_N` | `MT7992_1` | 无 subidx 后缀 |
| DBDC | `INDEX_N_subidx` | `MT7992_1_1` / `MT7992_1_2` | 每个指向独立 band 的 `profile_path` |

### 4.3 l1profile.dat 关键字段（MT7992 DBDC 示例）

```ini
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

关键字段说明：

| 字段 | 说明 |
|------|------|
| `INDEX#` | 芯片型号名（MT7992） |
| `INDEX#_init_path` | init dat 路径（band 级配置：WHNAT、EEPROM 等） |
| `INDEX#_profile_path` | band dat 路径，`;` 分隔多 band（b0=2.4G, b1=5G） |
| `INDEX#_init_compatible` | 兼容名（用于函数名拼接：`mtwifi_up`） |
| `INDEX#_main_ifname` | 主接口名，`;` 分隔 DBDC（ra0;rai0） |
| `INDEX#_ext_ifname` | 扩展接口前缀（ra;rai → ra1, rai1...） |
| `INDEX#_nvram_zone` | NVRAM 区域（dev00;dev01） |

### 4.4 解析逻辑

1. 读取 `/etc/wireless/l1profile.dat`
2. 按 `INDEX<n>_<key>=<value>` 格式解析为 Lua table
3. `INDEX<n>` 值作为芯片名，`mainidx` 递增计数同名芯片
4. 对 DBDC 卡（main_ifname 含 `;`），拆分为 subidx=1/2，分别建立反向索引
5. 建立两种反向索引：
   - `ifname_ridx`：按接口名查找（ra0, rai0, ra1, apcli0...）
   - `devname_ridx`：按设备名查找（MT7992.1, MT7992.1.1, MT7992.1.2）
6. `add_default_value()` 自动补充接口名：`ext_ifname = main_ifname + "_"`、`apcli_ifname = "apcli" + N + "_"` 等。
7. `creat_link_for_nvram()`：为每个 dev 创建 nvram 符号链接

### 4.5 全局限制

`MAX_NUM_APCLI=1`、`MAX_NUM_WDS=4`、`MAX_NUM_MESH=1`、`MAX_NUM_EXTIF=16`、`MAX_NUM_DBDC_BAND=2`。

### 4.6 l1util 命令行工具

| 命令 | 功能 |
|---|---|
| `l1util list` | 列出所有设备名 |
| `l1util get <dev> <prop>` | 获取设备属性（main_ifname, ext_ifname, band, profile_path 等） |
| `l1util if2zone <ifname>` | 接口名 → nvram zone |
| `l1util if2dat <ifname>` | 接口名 → dat 文件路径 |
| `l1util zone2if <zone>` | zone → 接口名集合 |
| `l1util idx2if <idx>` | 序号 → 接口名 |
| `l1util if2dbdcidx <ifname>` | 接口名 → DBDC 子序号 |

---

## 5. mtwifi_utils 工具库

安装路径：`/usr/lib/lua/mtwifi_utils.lua`。

### 5.1 token_set / token_get

`token_set(str, n, v)`：向分号分隔字符串的第 n 个 token 写入 v。

重要行为：如果当前 token 数不足 n，会用 v 填充间隙（例如 `str="A"` 时 `token_set(str, 3, "C")` 返回 `A;C;C`）。这就是 per-VIF dat 字段（如 `HT_GI`）支持多 VIF 独立值的机制——每个 VIF 占一个 token 位置，第 1 个 VIF 对应 token 1，以此类推。

`token_get(str, n, v)`：读取第 n 个 token，不存在时返回默认值 v。

### 5.2 read_pipe

`read_pipe(pipe)`：执行 shell 命令并读取 stdout，最多重试 10 次（应对 cat 文件瞬时不存在等竞争条件）。

### 5.3 等待函数族

基于 `nixio.nanosleep` 的高精度轮询，超时默认 10 秒，间隔 0.2 秒。替代了旧版固定 `sleep()`。

| 函数 | 功能 |
|------|------|
| `wait_for_condition(cond, timeout, interval)` | 通用条件轮询 |
| `wait_for_module_loaded(name)` | 轮询 `/sys/module/<name>` 直到存在 |
| `wait_for_module_unloaded(name)` | 轮询 `/sys/module/<name>` 直到不存在 |
| `wait_for_iface(ifname)` | 轮询 `/sys/class/net/<ifname>` 直到出现 |
| `wait_for_iface_state(ifname, state)` | 轮询接口状态直到匹配 |

### 5.4 日志

`utils.log2file(msg)` — 写入 `/tmp/mtwifi.log`，用于 mtwifi_cfg 的 input JSON、diff、异常告警。

`nixio.syslog()` — 写入系统日志，用于 netifd-mtwifi 的 up/down 日志、mtwifi_cfg 的 info/err。

---

## 6. DBDC 路径与死锁补丁

### 6.1 DBDC 识别

- `l1dat_parser` 从 `/etc/wireless/l1profile.dat` 解析出 `main_ifname`、`ext_ifname`、`apcli_ifname` 等；DBDC 设备通常形如 `ra0;rai0`。
- `mtwifi_cfg_setup` 通过 `string.find(profile, "dbdc")` 判断当前设备是否属于 DBDC profile。
  > ⚠️ 注意：当前 MT7992 的 `l1profile.dat` 中 `profile_path` 为 `mt7992.b0.dat;mt7992.b1.dat`，并不含 `dbdc` 子串；`string.find(profile, "dbdc")` 会失效。更可靠的 DBDC 判断应检查 `l1dat` 中 `main_ifname` 是否包含 `;`（如 `ra0;rai0`），或 `profile_path` 中是否包含多个分号分隔的 `.dat`。
- DBDC 下同一物理芯片被拆成多个逻辑设备（如 2.4G/5G 分离），因此配置变更常需要同步影响兄弟设备。

### 6.2 死锁风险点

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

### 6.3 当前仓库的补丁状态

当前 `mtwifi_cfg` 已合并修复（对应 git 历史中的 `fix/mtwifi-cfg-dbdc-deadlock` → `68802132bf`）：

```lua
os.execute("( lock -w /tmp/mtwifi.lock && /sbin/wifi up " .. k .. " ) >/tmp/mtwifi-defer-" .. k .. ".log 2>&1 &")
```

要点：

- 不立即同步调用 `wifi up`，而是启动一个后台 shell，先 `lock -w /tmp/mtwifi.lock` 等待当前 netifd 流程释放锁，再执行 `/sbin/wifi up`。
- 输出重定向到 `/tmp/mtwifi-defer-<dev>.log`，便于排查延后拉起是否失败。
- `mtwifi_reinstall()` 中引入 `wait_for_module_loaded/unloaded()`，避免固定 sleep 导致的时序问题。

因此，当前代码已不存在该死锁，但阅读旧版本或回滚时仍需注意此补丁。

### 6.4 DBDC 恢复日志

| 文件 | 内容 |
|------|------|
| `/tmp/mtwifi-defer-*.log` | DBDC 异步恢复的 wifi up 输出 |
| `/tmp/mtwifi-defer-*.failed` | 异步恢复失败的标记文件 |

---

## 7. 调试命令

### 7.1 查看 mtwifi-cfg 日志

```sh
logread | grep -E 'mtwifi|netifd-mtwifi'
cat /tmp/mtwifi.log             # mtwifi_cfg 的详细 debug 输出
cat /tmp/mtwifi-defer-*.log     # DBDC 延后拉起的后台日志
cat /tmp/mtwifi-defer-*.failed  # DBDC 异步恢复失败标记
```

### 7.2 查看网络与无线状态

```sh
ubus call network.wireless status
ubus call network.interface.lan status
/sbin/wifi status
```

### 7.3 检查锁与模块状态

```sh
ls -l /tmp/mtwifi.lock          # 锁是否被持有
pgrep -af 'mtwifi_cfg'          # 是否有 mtwifi_cfg 进程在跑
ls /sys/module/ | grep -E 'mt_wifi|mtk_warp|mtkwarp'
ls /sys/class/net/ | grep -E '^(ra|rai|apcli|rax)'
```

### 7.4 手动重载与调试

```sh
# 手动 down 单个设备
/sbin/mtwifi_cfg down <dev>

# 手动 setup（需要传入 netifd 风格的 JSON，通常直接 /sbin/wifi up 更方便）
/sbin/wifi up <dev>
/sbin/wifi down <dev>

# 查看 DAT profile 是否已按 UCI 更新
cat /etc/wireless/mediatek/<dev>.dat

# 查看 L1 profile 解析结果
l1util list
l1util get <dev> main_ifname

# 查看 l1profile.dat
cat /etc/wireless/l1profile.dat
```

### 7.5 iwpriv 运行时验证

```sh
iwpriv <vif> show DriverInfo
iwpriv <vif> set KickStaRssiLow=<val>
iwpriv <vif> set AssocReqRssiThres=<val>
```

### 7.6 排障索引

| 症状 | 检查命令/文件 | 可能原因 |
|---|---|---|
| WiFi 页面打不开 | `ls /www/luci-static/resources/view/network/wireless.js` | uci-defaults 脚本未执行或路径不存在 |
| 接口名不识别 | `grep 'ra\[xiyez\]' /www/luci-static/resources/network.js` | network.js 补丁未应用 |
| 无 /etc/config/wireless | `ls /sys/module/mt_wifi`, `l1util list` | 驱动未加载或 L1 profile 缺失 |
| WiFi 不启动 | `logread \| grep mtwifi`, `cat /tmp/mtwifi.log` | mtwifi_cfg setup 失败 |
| dat 文件未更新 | `cat /etc/wireless/mediatek/mt7992.b0.dat` | mtwifi_cfg save_profile 失败 |
| 驱动重装失败 | `ls /sys/module/mt_wifi` (检查是否内置) | mt_wifi 编译为 built-in 无法 rmmod |
| DBDC 另一 band 不恢复 | `ls /tmp/mtwifi-defer-*.failed` | 异步恢复超时（30s 锁等待） |
| 加密配置异常 | `cat /tmp/mtwifi.log \| grep "unknown encryption"` | enc2dat 表未覆盖的 encryption 组合 |
| ApCli 不连接 | `iwpriv apcli0 stat` | ApCliAutoConnect 未触发或密码错误 |
| BSS Color 不生效 | `uci get wireless.@wifi-device[0].he_bss_color` | 值不在 1-63 范围或 reinstall 触发问题 |
| L1 profile 解析失败 | `l1util list` (无输出) | `/etc/wireless/l1profile.dat` 不存在或格式错误 |
| datconf 加载失败 | `lua -e "require('datconf')"` | datconf.so 缺失或依赖库未安装 |

---

## 8. 待进一步研究

1. **`mtwifi_cfg_iwpriv_hook` 的完整参数映射**：目前仅看到 `kicklow`、`assocthres` 两个运行时 iwpriv 配置，是否有更多需要在 setup 后动态下发的参数（如 DFS、TxBf、MU-MIMO 开关）待补充。驱动侧暴露约 670 条 iwpriv 命令（~420 set + ~250 show），包括 BSS Color 独立 iwpriv 通道 `set_color_dbg`/`show_bsscolor_proc`，这些不经过 mtwifi_cfg 的 Lua 层。

2. **`l1dat_parser` 与多 SKU 兼容性**：`l1profile.dat` 的解析逻辑在 DBDC、三频、MT7988/MT799x 混用场景下如何确保设备索引正确，特别是 `subidx`/`mainidx` 与 UCI section name 的对应关系。

3. **`mtwifi_reinstall` 的可靠性**：虽然已引入 `/sys/module` 轮询，但 `mtk_warp_proxy` 依赖关系复杂，在系统负载高或固件加载慢时是否仍会出现模块未就绪就继续 `up` 的情况，需要在目标设备上通过压力测试验证。

4. **LuCI "保存&应用" 与 `/sbin/wifi up` 的竞态**：当用户快速连续点击"保存并应用"与"重启"时，netifd 与 LuCI 直接调用 `/sbin/wifi` 可能产生多次锁竞争，是否有队列化或去重机制。

5. **WHNAT 开关与 HNAT/WARP 的衔接**：WHNAT 作为 `reinstall_cfgs` 成员，其开关会触发驱动重载，与 HNAT/WED 数据路径如何协同，仍需结合运行时调试。

6. **BssidNum 硬编码为 4**：即使用户只配了 1 个 BSS，dat 中仍写 BssidNum=4。多余的 BSS slot 为空。需确认此行为是否影响驱动资源分配。

7. **Datconf 源码不在仓库中**：通过 tarball 下载（`PKG_REVISION=757f9679`），无法在仓库内审计 C 源码。若出现 datconf 相关问题（如内存泄漏、并发竞态），需从上游获取源码调试。

---

## 勘误记录

| 时间 | 位置 | 修正内容 | 原错误原因 |
|------|------|----------|------------|
| 2026-06-15 | 第 6.1 节 | 补充说明 `string.find(profile, "dbdc")` 对当前 MT7992 `.dat` 路径会失效，建议用 `main_ifname` 是否含 `;` 判断 DBDC | 未核对当前 `l1profile.dat` 实际内容，直接沿用旧项目/旧芯片的 `dbdc` 命名假设 |

---

## 9. 配置参考速查

> 本表综合 `wireless-mtk.js`（LuCI UI 定义）、`netifd/mtwifi.sh`（netifd `config_add_*` 声明）、`mtwifi_defs.lua`（dat 映射表）三方信息。

### 9.1 UCI 设备级（wifi-device）完整配置项

netifd 声明：`config_add_int txpower beacon_int he_bss_color gi` / `config_add_boolean mu_beamformer dbdc_main whnat ldpc stbc igmp sr_enable` / `config_add_string country twt legacy_rates`。

| UCI 选项 | 类型 | UI 控件 | 简要说明 |
|----------|------|---------|----------|
| `txpower` | int | Value, range(1,100) | 最大发射功率百分比，默认 100（detect 生成） |
| `beacon_int` | int | Value, range(20,999) | Beacon 帧发送间隔，仅 `dbdc_main=1` 时生效，默认 100 TU |
| `he_bss_color` | int | Value, range(0,63) | BSS Color（802.11ax/be），留空或 0 时保持 dat 模板默认 255（驱动自动选择） |
| `gi` | int | ListValue（UI 下拉选 Guard Interval 组合） | 保护间隔（Guard Interval），netifd 声明为 int |
| `mu_beamformer` | boolean | Flag, default=disabled | MU-MIMO 波束成形发射，依赖 HE/VHT/EHT 模式 |
| `dbdc_main` | boolean | —（detect 脚本设定，UI 不暴露） | 是否 DBDC 主 band。subidx=1 设为 1，subidx=2 设为 0 |
| `whnat` | boolean | Flag, default=enabled | 无线硬件 NAT 加速，写 `WHNAT` dat 字段（芯片级），变更触发驱动重装 |
| `ldpc` | boolean | Flag（UI: LDPC 编码） | LDPC 低密度奇偶校验编码 |
| `stbc` | boolean | Flag（UI: 空时块编码） | 空时块编码（Space-Time Block Coding） |
| `igmp` | boolean | Flag（UI: IGMP 侦听） | IGMP Snooping 组播侦听 |
| ~~`force_ax`~~ | — | **已删除（v9.1）** | 原用于强制启用 AX 模式，后改为通过 `htmode` 直接选择 AX/BE。替代项：`sr_enable`（空间复用，Spatial Reuse） |
| `country` | string | CBIWifiCountryValue，验证 `^[A-Z0-9][A-Z0-9]$` | 国家码，默认 `US`（detect 生成） |
| `twt` | string | ListValue：`''` / `'1'` / `'2'` | Target Wake Time 省电模式，依赖 HE/EHT |

> **注意**：原 `force_ax` 选项已在 v9.1 commit `68390adaea` 中删除，同时新增 `sr_enable`（Flag，空间复用）和 `legacy_rates`（ListValue，最低支持速率）。netifd 声明的 device 级选项共 14 项（含 `sr_enable` 和 `legacy_rates`）；本表按用户指定列 13 项原列表。

### 9.2 UCI 接口级（wifi-iface）完整配置项

netifd 声明：`config_add_string ssid macfilter bssid kicklow assocthres macaddr` / `config_add_boolean mlo wmm hidden isolate ieee80211k bss_transition` / `config_add_int wpa_group_rekey frag rts dtim_period pmf` / `config_add_array maclist` / `config_add_boolean mumimo_dl mumimo_ul ofdma_dl ofdma_ul amsdu autoba uapsd`。

| UCI 选项 | 类型 | UI 控件 | 简要说明 |
|----------|------|---------|----------|
| `ssid` | string | Value, maxlength(32) | 网络名，ap/sta 模式均适用 |
| `macfilter` | string | ListValue：`''` / `allow` / `deny` | MAC 地址过滤策略，仅 ap 模式 |
| `bssid` | string | Value(macaddr) | 目标 BSSID，仅 sta 模式，写入 dat `ApCliBssid` |
| `kicklow` | int | Value, range(-100,0) | 弱信号剔除阈值(dBm)，通过 iwpriv `KickStaRssiLow` 下发 |
| `assocthres` | int | Value, range(-100,0) | 弱信号接入阈值(dBm)，通过 iwpriv `AssocReqRssiThres` 下发 |
| `macaddr` | string | Value(macaddr) | 覆盖 BSS 的 MAC 地址 |
| `mlo` | boolean | Flag, default=disabled | 启用 MLO（Multi-Link Operation，Wi-Fi 7），仅 ap 模式 |
| `wmm` | boolean | Flag, default=enabled | WMM QoS 模式，仅 ap 模式 |
| `hidden` | boolean | Flag | 隐藏 SSID，仅 ap 模式 |
| `isolate` | boolean | Flag | 客户端隔离（禁止 BSS 内客户端互通），仅 ap 模式 |
| `ieee80211k` | boolean | Flag, default=enabled | 802.11k 无线资源测量，仅 ap 模式 |
| `bss_transition` | boolean | Flag | 802.11v BSS Transition 漫游引导，仅 ap 模式 |
| `wpa_group_rekey` | int | Value(uinteger), placeholder=3600 | GTK 组密钥更新间隔（秒），仅 ap 模式 |
| `frag` | int | Value, min(256), placeholder=2346 | 分片阈值 |
| `rts` | int | Value(uinteger), placeholder=2347 | RTS/CTS 阈值 |
| `dtim_period` | int | Value, range(1,255), placeholder=1 | DTIM 间隔（Beacon 周期的倍数） |
| `pmf` | int | （netifd 声明为 int，UI 通过 encryption 联动设置） | Protected Management Frame（802.11w），实际由 encryption 选择联动写入 dat `PMFMFPC`/`PMFMFSHA256` |
| `maclist` | array | DynamicList(macaddr) | MAC 地址列表，配合 `macfilter` 使用 |
| `mumimo_dl` | boolean | Flag, default=disabled | 下行 MU-MIMO（BE: `PpMuMimoDlEnable`，AX: `MuMimoDlEnable`） |
| `mumimo_ul` | boolean | Flag, default=disabled | 上行 MU-MIMO（BE: `PpMuMimoUlEnable`，AX: `MuMimoUlEnable`） |
| `ofdma_dl` | boolean | Flag, default=enabled | 下行 OFDMA（BE: `PpOfdmaDlEnable`，AX: `MuOfdmaDlEnable`） |
| `ofdma_ul` | boolean | Flag, default=enabled | 上行 OFDMA（BE: `PpOfdmaUlEnable`，AX: `MuOfdmaUlEnable`） |
| `amsdu` | boolean | Flag, default=enabled | A-MSDU 帧聚合 |
| `autoba` | boolean | Flag, default=enabled | 自动 Block ACK 协商 |
| `uapsd` | boolean | Flag, default=enabled | U-APSD 省电模式 |
| `encryption` | string | ListValue（7 种模式） | 加密模式：`none` / `psk` / `psk2` / `psk-mixed` / `sae` / `sae-mixed` / `owe` |
| `key` | string | Value(wpakey) | WPA 预共享密钥（LuCI 控件 `_wpa_key`，写入 uci `key`） |
| `cipher` | string | ListValue（auto/ccmp/gcmp256，**不含 TKIP**） | 加密套件。mtwifi 分支不提供 TKIP 选项；仅 mac80211 分支保留 `tkip` / `tkip+ccmp` |

> **说明**：`pmf` 在 netifd 声明为 `config_add_int`，但在 `wireless-mtk.js` 中不暴露为独立控件——其值由 `encryption` 选择联动决定：sae / sae-mixed 自动启用 PMF 并写入 dat 字段 `PMFMFPC=2`、`PMFMFSHA256=2`。`encryption` 和 `cipher` 的值通过 `mtwifi_defs.lua` 的 `enc2dat` 表映射为 dat 的 `AuthMode` + `EncrypType`。

### 9.3 mtwifi vs mac80211 关键差异

以下限制来自 MTK 闭源驱动，**非** LuCI 设计选择：

| 特性 | mtwifi | mac80211 | 说明 |
|------|--------|----------|------|
| TKIP 加密 | ❌ 不支持 | ✅ 支持 | 代码注释："闭源驱动对 TKIP 支持不稳定"。`wireless-mtk.js` 加密套件下拉只显示 `auto`/`ccmp`/`gcmp256`，TKIP 选项仅在 `if (hwtype != 'mtwifi')` 分支存在 |
| WEP | ❌ 不支持 | ✅ 支持 | 不提供 WEP 加密选项 |
| WPA-EAP / 802.1X | ❌ 不支持 | ✅ 支持 | 无 RADIUS 配置项（v9.1 已删除 9 个 RADIUS 空壳控件） |
| 802.11r FT over DS | ❌ 不支持 | ✅ 支持 | 快速漫游（Fast Transition over DS）不可用 |
| 802.11w（PMF 独立配置） | ❌ 无独立控件 | ✅ 支持 | PMF 由 encryption 选择自动联动（sae/sae-mixed 自动启用） |
| WDS | ❌ 不支持 | ✅ 支持 | WDS 模式不可用 |
| Mesh / Ad-Hoc / Monitor | ❌ 不支持 | ✅ 支持 | 仅 ap / sta 两种模式 |
| MLO（Multi-Link Op） | ✅ 支持 | ❌ 不支持 | Wi-Fi 7 MLO，通过 `mlo` Flag 控制 |
| MBSSID 上限 | 最多 16 | 无硬限制 | BSS 数上限 16 |
| AP 最少保留 | 至少 1 | 无硬限制 | 每个 radio 必须保留至少 1 个 AP BSS |
| signal 显示 | 固定 100% | 实际获取 | 不获取实际信号强度 |
| noise 显示 | 不显示 | 显示 | — |
| channel_analysis | 移除 | 支持 | `luci-mod-status.json` 中移除该菜单项（依赖 mac80211） |

**TKIP 在 mac80211 分支保留的证据**（`wireless-mtk.js`）：
```javascript
// mtwifi 分支：仅 auto / ccmp / gcmp256
if (hwtype != 'mtwifi') {
    // mac80211 分支额外提供 tkip / tkip+ccmp
}
```

**enc2dat 映射表仍保留 TKIP 组合**（`mtwifi_defs.lua`），但 LuCI 对 mtwifi 设备不暴露这些选项，因此用户无法通过 UI 选择。若通过 CLI 直接设 uci `encryption='psk2+tkip'`，`mtwifi_cfg` 会正常转换 dat，但闭源驱动运行时行为未经验证。

### 9.4 关键配置文件路径速查

| 路径 | 用途 | 写入者/来源 |
|------|------|------------|
| `/etc/config/wireless` | UCI 无线配置（wifi-device + wifi-iface） | `detect_mtwifi()` 首次生成；LuCI/CLI `uci commit` |
| `/etc/wireless/l1profile.dat` | L1 硬件 profile：设备→dat 文件映射、接口名定义 | `wifi-dats` 包安装 |
| `/etc/wireless/mediatek/mt7992.b0.dat` | band0（2.4G）DAT 模板/运行时配置 | `wifi-dats` 包安装模板；`mtwifi_cfg` save_profile 更新 |
| `/etc/wireless/mediatek/mt7992.b1.dat` | band1（5G）DAT 模板/运行时配置 | `wifi-dats` 包安装模板；`mtwifi_cfg` save_profile 更新 |
| `/etc/wireless/mediatek/mt7992.1.dat` | 初始化 dat（芯片级：WHNAT=1, E2pAccessMode=2） | `wifi-dats` 包安装 |
| `/tmp/mtwifi.lock` | 配置锁文件，串行化 mtwifi setup/teardown | `netifd/mtwifi.sh`（lock 命令） |
| `/tmp/mtwifi.log` | mtwifi_cfg 运行日志（input JSON、diff、异常告警） | `mtwifi_utils.log2file()` |
| `/tmp/mtwifi-defer-*.log` | DBDC 异步恢复日志（后台 `wifi up` 输出） | DBDC 异步恢复 shell |
| `/tmp/mtwifi-defer-*.failed` | DBDC 异步恢复失败标记文件 | DBDC 异步恢复 shell |
| `/tmp/mtwifi-defer-*.pid` | DBDC 异步恢复的 PID 文件 | DBDC 异步恢复 shell |
