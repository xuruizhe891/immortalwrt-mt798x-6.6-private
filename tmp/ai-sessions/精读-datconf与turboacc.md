# datconf/wifi-profile + luci-app-turboacc-mtk 精读

> 日期：2026-06-23
> 来源：代码阅读计划-24模块总览 第三层 3.5 + 3.6
> 仓库：/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2
> 分支：tmp/v8.1-work，HEAD：9d1202fe

---

# 第一部分：datconf / wifi-profile

## 1. 目录结构概览

### 1.1 datconf 包

```
package/mtk/applications/datconf/
└── Makefile          # CMake 构建，源码为下载的 tarball（PKG_REVISION=757f9679）
```

> 注意：datconf 不在 `drivers/` 下，而在 `applications/` 下。源码不在仓库中，构建时从远端下载 `datconf-757f9679.tar.bz2`。

### 1.2 wifi-profile 包

```
package/mtk/drivers/wifi-profile/
├── Makefile                      # 定义 wifi-dats + wifi-profile 两个包
└── files/
    ├── common/
    │   ├── wifi_jedi             # 安装为 /sbin/wifi（WiFi 管理入口脚本）
    │   ├── mtwifi.lua            # 安装为 /lib/wifi/mtwifi.lua（WiFi up/down/reload 逻辑）
    │   └── quick_setting.lua     # 安装为 /lib/wifi/quick_setting.lua（快速设置，iwpriv diff）
    ├── mt7990/
    │   ├── l1profile.dat
    │   ├── mt7990.1.dat          # init dat（band 级配置）
    │   ├── mt7990.b0.dat         # 2.4G band dat
    │   ├── mt7990.b1.dat         # 5G band dat
    │   ├── mt7990.b2.dat         # 6G band dat
    │   ├── mt7990.b1.5g.dat      # 5G 变体（SKU BE13000_255 用）
    │   ├── mt7990.b2.5g.dat      # 5G 变体
    │   ├── mt7990-sku.dat        # 单 SKU 功率表
    │   └── mt7990-sku-bf.dat     # BF SKU 功率表
    ├── mt7992/
    │   ├── l1profile.dat         # 标准 l1profile
    │   ├── mt7992.1.dat          # init dat
    │   ├── mt7992.b0.dat         # 2.4G band dat
    │   ├── mt7992.b1.dat         # 5G band dat
    │   ├── mt7992-sku.dat        # SKU 功率表
    │   ├── mt7992-sku-bf.dat     # BF SKU 功率表
    │   └── BE3600SBD/            # BE3600SDB SKU 变体（多芯片配置）
    │       ├── l1profile.dat
    │       ├── mt7992.1_1.dat    # 芯片1 init dat（2.4G+5G）
    │       ├── mt7992.1_2.dat    # 芯片2 init dat（2.4G+5G）
    │       ├── mt7992.1_3.dat    # 芯片3 init dat（2.4G+5G）
    │       ├── mt7992.b0.2g.dat  # 2.4G band dat
    │       ├── mt7992.b0.5g.dat  # 5G band dat（芯片0/1共用）
    │       ├── mt7992.b1.5g.dat  # 5G band dat（芯片1）
    │       ├── mt7992.b1.6g.dat  # 6G band dat
    │       ├── mt7992-sku.dat
    │       └── mt7992-sku-bf.dat
    └── mt7993/
        ├── l1profile.dat
        ├── mt7993.1.dat
        ├── mt7993.b0.dat
        ├── mt7993.b1.dat
        ├── mt7993.b2.dat
        ├── mt7993.slt.b0.dat     # SLT（产测）变体
        ├── mt7993.slt.b1.dat
        ├── mt7993-sku.dat
        └── mt7993-sku-bf.dat
```

## 2. datconf 包分析

### 2.1 Makefile

- **位置**：`package/mtk/applications/datconf/Makefile`
- **构建系统**：CMake（`include $(INCLUDE_DIR)/cmake.mk`）
- **源码来源**：下载 tarball `datconf-757f9679.tar.bz2`（源码不在仓库中）
- **维护者**：Weijie Gao <weijie.gao@mediatek.com>
- **CMake 选项**：`-DLUAPATH=/usr/lib/lua`

产出 4 个包：

| 包名 | 类型 | 安装内容 | 说明 |
|------|------|----------|------|
| `libkvcutil` | Libraries | `/lib/libkvcutil.so*` | 键值对配置文件的 C 库 |
| `kvcedit` | Utilities | `/usr/bin/kvcedit` | 键值对配置文件编辑命令行工具 |
| `datconf` | MTK Properties > Applications | `/usr/bin/datconf` | 编辑 MediaTek WiFi 驱动 dat 文件的命令行工具 |
| `datconf-lua` | MTK Properties > Applications | `/usr/lib/lua/datconf.so` | datconf 的 Lua 绑定（供 mtkwifi.lua 调用） |

依赖关系：`kvcedit` → `libkvcutil`；`datconf` → `kvcedit`；`datconf-lua` → `datconf` + `liblua`

`Build/InstallDev` 还安装头文件（`libkvcutil.h`、`libdatconf.h`）和静态库（`libdatconf.a`）到 staging_dir，供其他包编译时链接。

### 2.2 datconf Lua API

datconf.so 提供的 Lua API（从 mtkwifi.lua 用法推断）：

```lua
-- 打开 dat 文件，返回 config 对象
cfgobj = datconf.openfile(path)
cfgs = cfgobj:getall()    -- 读取所有键值对为 Lua table
cfgobj:merge(cfgs)        -- 合并配置
cfgobj:close(true)        -- 关闭并提交（true=写入文件）

-- 直接解析原始文本
cfgs = datconf.parse(raw_text)
```

**dat 文件格式**：
- 第一行必须是 `Default`（驱动解析要求）
- 后续行为 `Key=Value` 格式
- `;` 分隔多个值（如 `ra0;rai0` 表示 DBDC 双 band）
- `#` 开头为注释
- `[Bb]and:` 行定义 SKU 表的频段头

## 3. wifi-profile 包分析

### 3.1 Makefile

- **位置**：`package/mtk/drivers/wifi-profile/Makefile`
- 产出 2 个包：`wifi-dats`（数据文件）+ `wifi-profile`（脚本）
- `wifi-profile` 依赖 `wifi-dats`

#### wifi-profile 包配置选项

| 选项 | 默认值 | 说明 |
|------|--------|------|
| `WIFI_NORMAL_SETTING` | y | 正常设置：reload dat 文件，执行 `wifi down; wifi up` |
| `WIFI_QUICK_SETTING` | n | 快速设置：执行 iwpriv 命令，不 down/up |
| `first_card` | y | 第一张卡 |
| `first_card_name` | 由 Kconfig 决定 | MT7990 / MT7992 / MT7993 |
| `second_card` | n | 第二张卡 |
| `second_card_name` | 同上 | 同上 |
| `third_card` | n | 第三张卡（仅 MT7990） |
| `MTK_WIFI7_PROFILING_SUPPORT` | n | 安装 profiling dat 文件 |

#### Kconfig 依赖

```
PKG_KCONFIG += MTK_WIFI7_CHIP_MT7990 / MT7992 / MT7993
               MTK_WIFI7_SKU_TYPE
               MTK_WIFI7_PROFILING_SUPPORT
               MTK_WIFI7_2ADIE_TRIBAND
               MTK_WIFI7_UNIFIED_COMMAND
```

#### wifi-profile 安装内容

```
/sbin/wifi              ← files/common/wifi_jedi
/lib/wifi/mtwifi.lua    ← files/common/mtwifi.lua
/lib/wifi/quick_setting.lua  ← files/common/quick_setting.lua（仅 QUICK_SETTING=y 时）
```

#### wifi-dats 安装内容

安装到 `/etc/wireless/mediatek/`，最终 l1profile.dat 移到 `/etc/wireless/l1profile.dat`。

### 3.2 源码/脚本

#### 3.2.1 wifi_jedi（/sbin/wifi）

入口脚本，替代 OpenWrt 原生 `/sbin/wifi`。

**执行流程**：
1. 设置 `package.path` 加载 `/lib/wifi/*.lua`
2. `dofile` 加载 `/lib/wifi/` 下所有 `.lua` 文件（包括 mtwifi.lua、quick_setting.lua）
3. 解析命令行参数：`wifi <up|down|reset|reload|restart|status> [devname]`
4. 调用 `wifi(cmd, devname)` 函数

**wifi() 函数逻辑**：
1. 调用 `mtkwifi.__get_l1dat()` 获取 l1parser
2. 调用 `l1parser.creat_link_for_nvram()` 创建 nvram 符号链接
3. 如果 l1profile 存在：
   - 根据 devname 找到 `init_compatible`（如 "mtwifi"）
   - 调用 `_G[compatname.."_"..cmd](devname)`，即 `mtwifi_up(devname)` / `mtwifi_down(devname)` 等
4. 如果不存在，回退到 `wifi_orig()` 使用旧逻辑

**wifi_orig() 回退逻辑**：扫描 `/lib/wifi/` 目录，按 devname 前缀匹配 `.lua` 或 `.sh` 脚本。

#### 3.2.2 mtwifi.lua（/lib/wifi/mtwifi.lua）

核心 WiFi 管理库，提供以下函数：

| 函数 | 功能 |
|------|------|
| `mtwifi_up(devname)` | 启动 WiFi 设备：ifconfig up、加入 br-lan、启动 apcli、启动 8021xd |
| `mtwifi_down(devname)` | 停止 WiFi 设备：ifconfig down、从 br-lan 移除、停止 8021xd |
| `mtwifi_reload(devname)` | 重载配置：如果有 quick_setting.lua 则尝试快速设置，否则 down+up |
| `mtwifi_restart(devname)` | 重启驱动：rmmod 所有 WiFi/WARP 模块后 modprobe 重新加载 |
| `mtwifi_reset(devname)` | 恢复出厂：从 /rom 恢复 dat 文件后 reload |
| `mtwifi_status(devname)` | 状态查询 |
| `mtwifi_detect(devname)` | 设备探测，输出 OpenWrt wifi-device 配置 |
| `mtwifi_iwpriv_hook(devname)` | 启动后 iwpriv 钩子：设置 KickStaRssiLow、AssocReqRssiThres |

**mtwifi_up 关键逻辑**：
- DBDC 模式（profile_path 含 "dbdc"）：先 up ra0（创建所有 vif），再 up 其他接口
- 非 DBDC 模式：直接 up main_ifname
- 检查 `DevEnable=0` 则跳过启动
- 遍历 `/sys/class/net/` 匹配 ext/apcli/wds/mesh 接口前缀，逐一 up
- ApCliEnable=1 时自动连接（`ApCliAutoConnect=3` = Driver Trigger Scan Mode）
- ax7800 项目特殊处理：启动后关闭 ra0

**mtwifi_restart 模块加载顺序**：
```
rmmod: mt_whnat → mtfwd → mtk_warp_proxy → mtk_warp → mt7915_mt_wifi → mt_wifi
modprobe: mt_wifi → mt7915_mt_wifi → mtk_warp → mtk_warp_proxy → mtfwd → mt_whnat
```

#### 3.2.3 quick_setting.lua（/lib/wifi/quick_setting.lua）

**快速设置核心**：避免 wifi down/up，通过 diff 旧 dat 和新 dat，仅对变化参数发送 iwpriv 命令。

**quick_settings() 函数流程**：
1. 检查 `/tmp/mtk/wifi/<devname>.last` 是否存在（不存在=首次启动，需 down/up）
2. 检查 `/tmp/mtk/wifi/<devname>.applied` 是否存在
3. 计算 diff：`mtkwifi.diff_profile(path_last, path)`
4. 如果 diff 为空，返回 true（需 normal reload）
5. 检查 diff 中是否有 `need_downup_parms`（以下参数变更必须 down/up）：
   - `HT_LDPC`, `VHT_SGI`, `VHT_LDPC`, `E2pAccessMode`, `MUTxRxEnable`
   - `DLSCapable`, `VHT_Sec80_Channel`, `Wds`, `PowerUpenable`
   - `session_timeout_interval`, `MapMode`, `ChannelGrp`, `TxOP`
   - `idle_timeout_interval`
6. 如果不需要 down/up，执行快速设置：
   - `__set_wifi_apcli_security()` — ApCli 安全设置
   - `__set_wifi_misc()` — 通用参数（Channel、BW、SSID、ACL、功率等）
   - `__set_he_mu()` — HE OFDMA/MU-MIMO
   - `__set_wifi_security()` — AP 安全设置
   - 执行 `sh /tmp/mtk/wifi/<devname>_quick_setting_cmd.sh`
7. 返回 false（表示已快速完成，不需要 normal reload）

**dat→iwpriv 参数映射表**（quick_setting.lua 中定义）：

设备级参数（match_dev_parm）：
| dat 参数 | iwpriv 命令 |
|----------|-------------|
| CountryCode | CountryCode |
| CountryRegion | CountryRegion |
| BGProtection | BGProtection |
| PktAggregate | PktAggregate |
| HT_MCS | HtMcs |
| HT_BAWinSize | HtBaWinSize |
| DtimPeriod | DtimPeriod |
| IEEE80211H | IEEE80211H |
| ... | ... |

设备级参数（不需要 SSID，match_dev_parm_no_ssid）：
| BeaconPeriod | BeaconPeriod |
| TxPower | TxPower |

VIF 级参数（match_vif_parm）：
| APSDCapable | UAPSDCapable |
| FragThreshold | FragThreshold |
| HT_AMSDU | HtAmsdu |
| HT_BW | HtBw（联动 VhtBw + HtBssCoex） |
| VHT_BW | VhtBw（联动 HtBw + HtBssCoex） |
| WirelessMode | WirelessMode |
| HideSSID | HideSSID |
| WmmCapable | WmmCapable |
| PMFMFPC | PMFMFPC |
| ... | ... |

### 3.3 profile 选择逻辑

#### 3.3.1 l1profile.dat 结构

l1profile.dat 是 Level 1 profile，定义芯片到 dat 文件的映射。以 MT7992 标准版为例：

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

**关键字段说明**：

| 字段 | 说明 |
|------|------|
| `INDEX#` | 芯片型号名（MT7992） |
| `INDEX#_init_path` | init dat 路径（band 级配置：WHNAT、EEPROM 等） |
| `INDEX#_profile_path` | band dat 路径，`;` 分隔多 band（b0=2.4G, b1=5G） |
| `INDEX#_init_script` | 初始化脚本路径 |
| `INDEX#_init_compatible` | 兼容名（用于函数名拼接：`mtwifi_up`） |
| `INDEX#_EEPROM_offset` | EEPROM 偏移 |
| `INDEX#_EEPROM_size` | EEPROM 大小 |
| `INDEX#_main_ifname` | 主接口名，`;` 分隔 DBDC（ra0;rai0） |
| `INDEX#_ext_ifname` | 扩展接口前缀（ra;rai → ra1, rai1...） |
| `INDEX#_nvram_zone` | NVRAM 区域（dev00;dev01） |
| `INDEX#_single_sku_path` | SKU 功率表路径 |
| `INDEX#_bf_sku_path` | BF SKU 功率表路径 |
| `INDEX#_band` | 频段标识（仅 MT7990 INDEX1 有 `band=6g`） |

#### 3.3.2 l1dat_parser.lua 解析逻辑

1. 读取 `/etc/wireless/l1profile.dat`
2. 按 `INDEX<n>_<key>=<value>` 格式解析为 Lua table
3. `INDEX<n>` 值作为芯片名，`mainidx` 递增计数同名芯片
4. 对 DBDC 卡（main_ifname 含 `;`），拆分为 subidx=1/2，分别建立反向索引
5. 建立两种反向索引：
   - `ifname_ridx`：按接口名查找（ra0, rai0, ra1, apcli0...）
   - `devname_ridx`：按设备名查找（MT7992.1, MT7992.1.1, MT7992.1.2）
6. `creat_link_for_nvram()`：为每个 dev 创建 nvram 符号链接（/tmp/mtk/wifi/2860, rtdev, wifi3）

#### 3.3.3 search_dev_and_profile() 查找逻辑

```lua
function mtkwifi.search_dev_and_profile()
    return mtkwifi.search_dev_and_profile_l1() or mtkwifi.search_dev_and_profile_orig()
end
```

- **L1 方式（优先）**：从 l1profile.dat 解析，返回 `{devname = profile_path}` 映射
  - DBDC 卡：`MT7992.1.1` → b0.dat, `MT7992.1.2` → b1.dat
  - 非 DBDC：`MT7992.1` → profile_path
- **Orig 方式（回退）**：扫描 `/etc/wireless/` 下所有 `.dat` 文件
  - case 1: `mt76xx.dat`（最佳匹配）
  - case 2: `mt76xx.n.dat`（多卡同型号）
  - case 3: `mt76xx.n.nG.dat`（多卡+DBDC+多 profile）

#### 3.3.4 profile 加载与 diff

```lua
-- 加载 dat 文件为 key-value table
cfgs = mtkwifi.load_profile(path)
  → datconf.openfile(path):getall()

-- 保存 profile（diff + merge + commit）
mtkwifi.save_profile(cfgs, path)
  → datconf.openfile(path):merge(cfgs):close(true)

-- diff 两个 profile
mtkwifi.diff_profile(path1, path2)
  → 对比两个 dat 的所有 key，返回差异 table

-- profile 备份路径
__profile_previous_settings_path(path) → /tmp/mtk/wifi/<name>.last
__profile_applied_settings_path(path)  → /tmp/mtk/wifi/<name>.applied
```

## 4. dat 模板文件

### 4.1 MT7992 相关 dat 模板

#### 4.1.1 标准 MT7992（非 BE3600SDB）

**l1profile.dat**：双 band DBDC（ra0=2.4G, rai0=5G），EEPROM_offset=0x0, size=0x15c800

**mt7992.1.dat（init dat）**：
```ini
Default
BN0_profile_path=/etc/wireless/mediatek/mt7992.b0.dat
BN1_profile_path=/etc/wireless/mediatek/mt7992.b1.dat
E2pAccessMode=2
TestModeEn=0
WHNAT=1              ← 无线硬件 NAT 开关（turboacc rpcd 检查此项）
EDCCARegion=0
RED_Enable=1
RxEnhanceEn=1
MloSyncTx=1
```

**mt7992.b0.dat（2.4G band）关键参数**：

| 参数 | 值 | 说明 |
|------|-----|------|
| BssidNum | 4 | 虚拟 AP 数量 |
| Channel | 6 | 2.4G 信道 |
| WirelessMode | 22 | HE40 模式（Wi-Fi 6E 2.4G） |
| HT_BW | 1 | HT 带宽 40MHz |
| VHT_BW | 0 | VHT 带宽 20MHz（2.4G 不用 VHT80） |
| AuthMode | WPA2PSKWPA3PSK;OPEN | BSS1=WPA2/WPA3 混合, BSS2-4=OPEN |
| EncrypType | AES;NONE | BSS1=AES, BSS2-4=NONE |
| SSID1 | AP_MTK_MT7992_5040_2G | 默认 SSID |
| HT_TxStream | 4 | 4×4 MIMO |
| HT_RxStream | 4 | 4×4 MIMO |
| HT_LDPC | 1;1 | LDPC 编码 |
| VHT_LDPC | 1;1 | VHT LDPC |
| HT_STBC | 1;1 | STBC |
| VHT_STBC | 1;1 | VHT STBC |
| MuOfdmaDlEnable | 1;1 | DL OFDMA |
| MuOfdmaUlEnable | 1;1 | UL OFDMA |
| MuMimoDlEnable | 1;1 | DL MU-MIMO |
| MuMimoUlEnable | 1;1 | UL MU-MIMO |
| EHT_ApBw | 1;1 | EHT 带宽（1=20MHz?） |
| TWTSupport | 3 | Target Wake Time |
| CountryCode | US | 国家码 |
| CountryRegion | 0 | 2.4G 区域 |
| CountryRegionABand | 9 | 5G 区域 |
| PMFMFPC | 1;0 | PMF MFPC（BSS1 启用） |
| DfsEnable | 0 | 2.4G 无 DFS |
| WscConfMode | 0;7 | WPS 配置 |
| BandSteering | 0 | 频段引导 |
| VOW_Airtime_Fairness_En | 1 | 空时间公平调度 |
| IgmpSnEnable | 1;1 | IGMP Snooping |
| MldGroup | 1;0 | MLD 组（多链路） |
| MLREnable | 1 | MLR（多链路重传） |
| MLRVersion | 2 | MLR 版本 |
| RROSupport | 1 | RRO 支持 |
| MlmeMultiQEnable | 1 | MLME 多队列 |
| ApcliMloDisable | 1 | ApCli MLO 禁用 |
| BSSColorValue | 255 | BSS Coloring |
| SaeGroups | 19 | SAE 组（ECC P-256） |
| PpOfdmaDlEnable | 1;1 | Preamble Puncturing OFDMA DL |
| PpMuMimoDlEnable | 1;1 | PP MU-MIMO DL |

**mt7992.b1.dat（5G band）关键差异**：

| 参数 | 值 | 说明 |
|------|-----|------|
| Channel | 36 | 5G 信道 |
| WirelessMode | 23 | HE80 模式 |
| VHT_BW | 2 | VHT 带宽 160MHz |
| AuthMode | WPA2PSK | 仅 WPA2（无 WPA3） |
| BssidNum | 4 | 4 个虚拟 AP |
| SSID1 | AP_MTK_MT7992_5040_5G | 默认 SSID |
| DfsEnable | 0 | DFS 禁用 |
| DfsDedicatedZeroWait | 0 | |
| DfsZeroWaitDefault | 0 | |
| Band4DfsEnable | 0 | 4GHz DFS |
| EHT_ApBw | 3 | EHT 带宽（3=320MHz?） |
| Vht1024QamSupport | 1 | 1024-QAM 支持 |
| APSDCapable | 1 | （非分号，单值） |
| MldGroup | 1 | （单值） |
| MLREnable | 1 | |
| MLRVersion | 2 | |

#### 4.1.2 BE3600SDB 变体

BE3600SDB 是多芯片 SKU，使用独立的 l1profile 和 dat 文件集。

**BE3600SDB l1profile.dat**（注意：无 init_path，无 BN0/BN1）：
```ini
Default
INDEX0=MT7992
INDEX0_profile_path=/etc/wireless/mediatek/mt7992.1.dat
INDEX0_init_script=/lib/wifi/mtwifi.lua
INDEX0_init_compatible=mtwifi
INDEX0_EEPROM_offset=0x0
INDEX0_EEPROM_size=0x15c800
INDEX0_main_ifname=ra0;rai0
...
```

**Makefile 中的 BE3600SDB 处理逻辑**：
1. 安装 BE3600SBD/* 到 `/etc/wireless/mediatek/`
2. 复制 l1profile.dat 为 l1profile_1/2/3.dat
3. 对每个副本 sed 修改 init dat 名称和 EEPROM offset：
   - l1profile_1.dat: mt7992.1_1.dat, EEPROM_offset=0x0
   - l1profile_2.dat: mt7992.1_2.dat, EEPROM_offset=0x2000
   - l1profile_3.dat: mt7992.1_3.dat, EEPROM_offset=0x4000

**BE3600SDB init dat（mt7992.1_1.dat）**：
```ini
Default
BN0_profile_path=/etc/wireless/mediatek/mt7992.b0.2g.dat
BN1_profile_path=/etc/wireless/mediatek/mt7992.b1.5g.dat
E2pAccessMode=2
TestModeEn=0
WHNAT=1
RED_Enable=1
```

**BE3600SDB band dat 差异**：

| 文件 | Band | Channel | WirelessMode | VHT_BW | BssidNum | AuthMode | SSID1 |
|------|------|---------|--------------|--------|----------|----------|-------|
| mt7992.b0.2g.dat | 2.4G | 6 | 22 | 0 | 2 | WPA2PSKWPA3PSK;OPEN | AP_MTK_MT7992_2G_SEL |
| mt7992.b0.5g.dat | 5G | 36 | 23 | 0 | 1 | WPA2PSKWPA3PSK | AP_MTK_MT7992_5G_SEL |
| mt7992.b1.5g.dat | 5G | 36 | 23 | 2 | 1 | WPA2PSKWPA3PSK | AP_MTK_MT7992_5G_SEL |
| mt7992.b1.6g.dat | 6G | 37 | 24 | 2 | 1 | WPA3PSK | AP_MTK_MT7992_6G_SEL |

**6G band（mt7992.b1.6g.dat）特殊参数**：
- `WirelessMode=24`（6GHz HE80）
- `AuthMode=WPA3PSK`（6GHz 强制 WPA3）
- `PMFMFPR=1`（PMF 强制要求）
- `Force6gOpen=1`（6GHz 开放模式）
- `CountryRegion=5`, `CountryRegionABand=0`（6GHz 区域码）
- `Channel=37`（6GHz 信道）
- `HT_MpduDensity=5`（vs 2.4G/5G 的 3/4）
- 无 `PpOfdmaDlEnable` / `PpMuMimoDlEnable`（6G 不支持 PP）
- 无 `MLREnable` / `MLRVersion`
- 有 AFC 相关参数：`AfcDeviceType`, `AfcSpectrumType`, `ACSAfterAFC`, `AfcFreqrange`, `AfcOpClass131-134`
- `DfsZeroWaitBandidx=1`

**BE3600SDB 三个 l1profile 副本的用途**：
- 每个 l1profile 副本对应一个物理芯片实例
- 不同 EEPROM offset 允许从同一 EEPROM 芯片读取不同区域
- l1profile_3.dat 对应芯片3，使用 mt7992.1_3.dat，指向 b0.5g + b1.6g（5G+6G）
- l1profile_1.dat 对应芯片1，使用 mt7992.1_1.dat，指向 b0.2g + b1.5g（2.4G+5G）

### 4.2 参数清单

#### 4.2.1 init dat 参数（mt7992.1.dat）

| 参数名 | 默认值 | 说明 |
|--------|--------|------|
| BN0_profile_path | mt7992.b0.dat | Band 0（2.4G）dat 路径 |
| BN1_profile_path | mt7992.b1.dat | Band 1（5G）dat 路径 |
| E2pAccessMode | 2 | EEPROM 访问模式 |
| TestModeEn | 0 | 测试模式 |
| WHNAT | 1 | 无线硬件 NAT（联动 turboacc） |
| EDCCARegion | 0 | EDCCA 区域（仅标准版有） |
| RED_Enable | 1 | RED（随机早期检测） |
| RxEnhanceEn | 1 | 接收增强（仅标准版有） |
| MloSyncTx | 1 | MLO 同步发送（仅标准版有） |

#### 4.2.2 band dat 核心参数（完整清单见源文件）

| 参数名 | b0(2.4G)默认 | b1(5G)默认 | 说明 |
|--------|-------------|-----------|------|
| Channel | 6 | 36 | 信道号 |
| WirelessMode | 22 | 23 | 22=HE40(2.4G), 23=HE80(5G), 24=HE80(6G) |
| BssidNum | 4 | 4 | 虚拟 AP 数 |
| HT_BW | 1 | 1 | HT 带宽（1=40MHz） |
| VHT_BW | 0 | 2 | VHT 带宽（0=20, 1=40, 2=80, 3=160） |
| HT_TxStream | 4 | 4 | 发送空间流 |
| HT_RxStream | 4 | 4 | 接收空间流 |
| AuthMode | WPA2PSKWPA3PSK;OPEN | WPA2PSK | 认证模式 |
| EncrypType | AES;NONE | AES | 加密类型 |
| TxPower | 100 | 100 | 发射功率百分比 |
| CountryCode | US | US | 国家码 |
| CountryRegion | 0 | 0 | 2.4G 区域 |
| CountryRegionABand | 9 | 9 | 5G 区域 |
| HideSSID | 0;0 | 0 | 隐藏 SSID |
| WmmCapable | 1;1 | 1 | WMM |
| HT_LDPC | 1;1 | 1 | HT LDPC |
| VHT_LDPC | 1;1 | 1 | VHT LDPC |
| HT_STBC | 1;1 | 1 | HT STBC |
| VHT_STBC | 1;1 | 1 | VHT STBC |
| VHT_SGI | 1;1 | 1 | VHT Short GI |
| HT_GI | 1;1 | 1 | HT GI |
| HT_AMSDU | 1;1 | 1 | HT A-MSDU |
| AMSDU_NUM | 5;5 | 5 | A-MSDU 最大数量 |
| HT_BAWinSize | 1024;1024 | 1024 | BA 窗口大小 |
| HT_AutoBA | 1;1 | 1 | 自动 BA |
| HT_BSSCoexistence | 1 | 1 | BSS 共存（20/40） |
| MuOfdmaDlEnable | 1;1 | 1 | DL OFDMA |
| MuOfdmaUlEnable | 1;1 | 1 | UL OFDMA |
| MuMimoDlEnable | 1;1 | 1 | DL MU-MIMO |
| MuMimoUlEnable | 1;1 | 1 | UL MU-MIMO |
| TWTSupport | 3 | 3 | TWT 支持 |
| EHT_ApBw | 1;1 | 3 | EHT 带宽 |
| ETxBfEnCond | 1 | 1 | 发送 BF 条件 |
| IEEE80211H | 1 | 1 | 802.11h（DFS） |
| DfsEnable | 0 | 0 | DFS 使能 |
| IgmpSnEnable | 1;1 | 1 | IGMP Snooping |
| VOW_Airtime_Fairness_En | 1 | 1 | 空时间公平 |
| VOW_RX_En | 1 | 1 | VOW RX |
| RekeyInterval | 3600;3600 | 3600 | 密钥更新间隔 |
| RekeyMethod | DISABLE;DISABLE | DISABLE | 密钥更新方式 |
| FragThreshold | 2346;2346 | 2346 | 分片阈值 |
| RTSThreshold | 2347;2347 | 2347 | RTS 阈值 |
| BeaconPeriod | 100 | 100 | Beacon 间隔 |
| DtimPeriod | 1;1 | 1 | DTIM 间隔 |
| BSSColorValue | 255 | 255 | BSS Coloring |
| MldGroup | 1;0 | 1 | MLD 组 |
| MLREnable | 1 | 1 | MLR 使能 |
| MLRVersion | 2 | 2 | MLR 版本 |
| RROSupport | 1 | 1 | RRO 支持 |
| SkuTableIdx | 0 | 0 | SKU 表索引 |
| SKUenable | 0 | 0 | SKU 使能 |
| SREnable | 1 | 1 | SR 使能 |
| PPEnable | 1 | 1 | Preamble Puncturing |
| EDCCAEnable | 1 | 1 | EDCCA 使能 |
| ApEnable | 1;1 | — | AP 使能（仅 b0 有） |
| CCKTxStream | 4 | 4 | CCK 发送流 |
| PcieAspm | 0 | 0 | PCIe ASPM |
| VLANTag | 1 | 1 | VLAN 标签 |
| NoForwarding | 0;0 | 0 | 禁止转发 |
| BandSteering | 0 | 0 | 频段引导 |
| GreenAP | 0 | 0 | Green AP |
| CarrierDetect | 0 | 0 | 载波检测 |

#### 4.2.3 SKU 功率表（mt7992-sku.dat）

格式：每信道每调制方式的最大发射功率（单位 dBm）。

2.4G 频段列：CCK(1M/2M/5.5M/11M)、OFDM(6-54M)、VHT20(MCS0-9)、VHT40(MCS0-9)、Txstream_Delta(3T/2T/1T/1SS/2SS/3SS/4SS)

5G 频段列：OFDM(6-54M)、VHT20/40/80/160(MCS0-9)、Txstream_Delta

示例（Ch1 2.4G）：CCK=16/12/15/17, OFDM=18/11/10/15/15/15/18/15/10, VHT20=16/20/11/17/13/9/8/20/1/3, VHT40=6/6/3/1/0, Delta=1/3/6/6/3/1/0

#### 4.2.4 BF SKU 功率表（mt7992-sku-bf.dat）

格式：每信道的 BF 最大功率（4T/3T/2T），单位 dBm。

示例（Ch1 2.4G）：4T=14, 3T=14, 2T=13

## 5. dat 文件安装路径和命名规则

### 5.1 安装路径

| 文件类型 | 安装路径 | 说明 |
|----------|----------|------|
| l1profile.dat | `/etc/wireless/l1profile.dat` | 从 mediatek/ 移出到上层 |
| l1profile_1/2/3.dat | `/etc/wireless/l1profile_1.dat` 等 | BE3600SDB 多芯片副本 |
| band dat | `/etc/wireless/mediatek/mt7992.b0.dat` 等 | band 级配置 |
| init dat | `/etc/wireless/mediatek/mt7992.1.dat` 等 | 芯片级配置 |
| SKU dat | `/etc/wireless/mediatek/mt7992-sku.dat` | 功率限制表 |
| BF SKU dat | `/etc/wireless/mediatek/mt7992-sku-bf.dat` | BF 功率限制表 |
| EEPROM bin | `/lib/firmware/MT7992_EEPROM.bin` | 默认 EEPROM |

### 5.2 命名规则

| 命名模式 | 含义 | 示例 |
|----------|------|------|
| `l1profile.dat` | Level 1 profile | l1profile.dat |
| `<chip>.1.dat` | init dat（芯片级） | mt7992.1.dat |
| `<chip>.1_<n>.dat` | 多芯片 init dat | mt7992.1_1.dat |
| `<chip>.b<n>.dat` | band dat（b0=2.4G, b1=5G/6G） | mt7992.b0.dat |
| `<chip>.b<n>.<freq>g.dat` | band dat（带频段标识） | mt7992.b0.2g.dat |
| `<chip>-sku.dat` | SKU 功率表 | mt7992-sku.dat |
| `<chip>-sku-bf.dat` | BF SKU 功率表 | mt7992-sku-bf.dat |
| `<chip>.slt.b<n>.dat` | SLT（产测）band dat | mt7993.slt.b0.dat |

### 5.3 Makefile 安装逻辑详解

**MT7992 标准**：
```
install files/mt7992/*.dat → /etc/wireless/mediatek/
mv l1profile.dat → /etc/wireless/l1profile.dat
```

**MT7992 BE3600SDB**：
```
install BE3600SBD/* → /etc/wireless/mediatek/
cp l1profile.dat → l1profile_1.dat, sed: 1.dat→1_1.dat, offset=0x0
cp l1profile.dat → l1profile_2.dat, sed: 1.dat→1_2.dat, offset=0x2000
cp l1profile.dat → l1profile_3.dat, sed: 1.dat→1_3.dat, offset=0x4000
mv l1profile.dat → /etc/wireless/l1profile.dat
```

**MT7990 SKU 变体处理**：
- `BE19000`：sed 替换 EEPROM bin 名 `MT7990_EEPROM_iFEM233.bin` → `MT7990_EEPROM.bin`
- `BE13000_255`：sed 替换 EEPROM bin 名 + 用 b1.5g.dat 替换 b1.dat, b2.5g.dat 替换 b2.dat
- `2ADIE_TRIBAND=y`：修改 b1.dat 的 DFS 参数（DfsZeroWait=1, DfsDedicatedZeroWait=0, DfsZeroWaitDefault=0, 添加 DfsNopExpireSetChPolicy=0）

**MT7993 SKU 变体处理**：
- `BE3600_26`：sed 替换 .1.dat 中的 `mt7993.b1.dat` → `mt7993.b2.dat`（使用 b2 替代 b1）

**Profiling 支持**（`MTK_WIFI7_PROFILING_SUPPORT=y`）：跳过所有 dat 文件安装（仅安装脚本）。

## 6. datconf vs wifi-profile 职责分工

| 维度 | datconf | wifi-profile |
|------|---------|--------------|
| **角色** | 工具/库 | 数据 + 脚本 |
| **位置** | applications/datconf | drivers/wifi-profile |
| **产出包** | libkvcutil, kvcedit, datconf, datconf-lua | wifi-dats, wifi-profile |
| **职责** | 提供 dat 文件解析/编辑的 C 库和 Lua 绑定 | 提供 dat 数据文件 + WiFi 管理 Lua 脚本 |
| **运行时依赖** | datconf-lua 被 luci-app-mtk 的 mtkwifi.lua 依赖 | wifi-profile 依赖 wifi-dats；wifi-dats 无额外依赖 |
| **与驱动关系** | 无直接关系（纯用户态工具） | 脚本通过 iwpriv/ifconfig 与驱动交互 |
| **构建方式** | CMake（源码下载） | 无编译（纯文件安装） |

**数据流**：
```
wifi-dats 安装 dat 文件 → /etc/wireless/
                              ↓
wifi-profile 安装脚本 → /sbin/wifi + /lib/wifi/mtwifi.lua
                              ↓
luci-app-mtk 安装 mtkwifi.lua + l1dat_parser.lua → 使用 datconf-lua 解析 dat
                              ↓
/sbin/wifi up → mtwifi_up() → mtkwifi.load_profile() → datconf.openfile() → 驱动读取 dat
```

---

# 第二部分：luci-app-turboacc-mtk

## 7. 目录结构概览

```
package/mtk/applications/luci-app-turboacc-mtk/
├── Makefile                                      # LuCI 包定义
├── htdocs/luci-static/resources/view/
│   └── turboacc.js                               # LuCI 前端视图（现代 JS-based，非传统 Lua CBI）
├── po/
│   ├── templates/turboacc.pot                    # 翻译模板
│   └── zh_Hans/turboacc.po                       # 简体中文翻译
└── root/
    ├── etc/
    │   ├── config/turboacc                       # UCI 默认配置（空）
    │   ├── init.d/turboacc                       # init 脚本
    │   └── uci-defaults/turboacc                 # uci-defaults 自动检测脚本
    └── usr/
        ├── libexec/rpcd/luci.turboacc            # rpcd 后端（Lua）
        └── share/
            ├── luci/menu.d/luci-app-turboacc.json # 菜单注册
            └── rpcd/acl.d/luci-app-turboacc.json  # ACL 权限
```

**注意**：本包使用现代 LuCI 架构（JavaScript view + rpcd），不是传统的 Lua CBI（luasrc/controller/ + luasrc/model/cbi/）。任务描述中提到的 luasrc 目录在本包中不存在。

## 8. LuCI CBI 模型

### 8.1 控制器

本包无传统 Lua 控制器。菜单注册通过 JSON 文件：

**`root/usr/share/luci/menu.d/luci-app-turboacc.json`**：
```json
{
    "admin/network/turboacc": {
        "title": "TurboACC",
        "action": {
            "type": "view",
            "path": "turboacc"
        },
        "depends": {
            "acl": ["luci-app-turboacc"],
            "uci": {"turboacc": true}
        }
    }
}
```

- 菜单位置：Network → TurboACC（网络加速）
- 视图路径：`turboacc`（对应 `turboacc.js`）
- 依赖：ACL `luci-app-turboacc` + UCI 配置 `turboacc` 存在

### 8.2 CBI 模型（每个开关 | uci 选项 | 说明）

turboacc.js 中定义的表单选项（`form.NamedSection, 'config'`）：

| UI 开关 | UCI 选项 | 类型 | 默认值 | 可选值 | 依赖条件 | 说明 |
|---------|----------|------|--------|--------|----------|------|
| Fastpath engine | `fastpath` | ListValue | disabled | disabled, flow_offloading(1), fast_classifier(2), shortcut_fe_cm(3), mediatek_hnat(4) | 无 | 路由/NAT 分载引擎 |
| Hardware flow offloading | `fastpath_fo_hw` | Flag | 0 | 0/1 | fastpath=flow_offloading | 硬件流量分载 |
| Bridge Acceleration | `fastpath_fc_br` | Flag | 0 | 0/1 | fastpath=fast_classifier | 桥接加速 |
| IPv6 acceleration | `fastpath_fc_ipv6` | Flag | 0 | 0/1 | fastpath=fast_classifier + IPv6 可用 | IPv6 加速 |
| Enable ethernet HNAT | `fastpath_mh_eth_hnat` | Flag | 1 | 0/1 | fastpath=mediatek_hnat | 以太网 HNAT |
| Enable ethernet IPv6 HNAT | `fastpath_mh_eth_hnat_v6` | Flag | 1 | 0/1 | fastpath_mh_eth_hnat=1 | IPv6 HNAT |
| Enable AP Mode | `fastpath_mh_eth_hnat_ap` | Value | "" | IPv4 地址 | fastpath_mh_eth_hnat=1 | AP 模式（填 IP 启用） |
| HNAT bind rate threshold | `fastpath_mh_eth_hnat_bind_rate` | Value | 30 | 1-30 | fastpath_mh_eth_hnat=1 | 绑定速率阈值(pps) |
| Number of HNAT PPE | `fastpath_mh_eth_hnat_ppenum` | ListValue | 2 | 1/2 | fastpath_mh_eth_hnat=1 | HNAT PPE 数量 |
| Full cone NAT | `fullcone` | ListValue | 0 | 0(禁用), 2(Boardcom) | 无 | 全锥形 NAT |
| TCP CCA | `tcpcca` | ListValue | cubic | 动态检测 | 无 | TCP 拥塞控制算法 |

**注意**：
1. `flow_offloading` 选项在 mt798x 上被硬编码禁用（rpcd 中 `hasFLOWOFFLOADING = false`），UI 不会显示此选项。
2. `fastpath_mh_eth_hnat_macvlan` 选项在 uci-defaults 中设置（=0），但 UI 中没有对应开关。
3. `fastpath_mh_eth_hnat_ppenum` 在 init.d 脚本中未被使用（仅 uci-defaults 设置），UI 标注"重启后生效"。

**rpcd 后端提供的动态特性检测**：

| 方法 | 返回字段 | 检测方式 |
|------|----------|----------|
| getSystemFeatures | hasIPV6 | /proc/net/ipv6_route 存在 |
| | hasFLOWOFFLOADING | **硬编码 false**（mt798x 禁用） |
| | hasFASTCLASSIFIER | /lib/modules/\<kernel\>/fast-classifier.ko 存在 |
| | hasSHORTCUTFECM | /lib/modules/\<kernel\>/shortcut-fe-cm.ko 存在 |
| | hasMEDIATEKHNAT | /lib/modules/\<kernel\>/mtkhnat.ko 存在 |
| | hasXTFULLCONENAT | /lib/modules/\<kernel\>/xt_FULLCONENAT.ko 存在 |
| | hasTCPCCA | /proc/sys/net/ipv4/tcp_available_congestion_control |
| getFastPathStat | type | 检测当前活跃的 fastpath 类型 |
| getFullConeStat | type | 检测 fullcone NAT 类型 |
| getTCPCCAStat | type | 当前 TCP CCA 名称 |
| getMTKPPEStat | PPE_NUM, BIND_PPE#, ALL_PPE# | 读取 /sys/kernel/debug/hnat/hnat_stats |

**状态显示逻辑**：
- FastPath 状态：检测模块加载状态 + HNAT hook_toggle + dat 文件中 WHNAT=1
- 全锥形 NAT：检测 xt_FULLCONENAT 或 nf_conntrack_nat_mode
- PPE 绑定：进度条显示每个 PPE 的绑定连接数/总连接数

## 9. turboacc uci 配置项

### 9.1 默认配置文件

**`root/etc/config/turboacc`**：
```
config turboacc 'config'
```
（空配置，所有选项由 uci-defaults 脚本在首次启动时设置）

### 9.2 uci-defaults 自动检测

**`root/etc/uci-defaults/turboacc`** 执行逻辑：

1. 获取内核版本 `uname -r`
2. 按优先级检测 fastpath 模块：

| 检测条件 | 设置值 |
|----------|--------|
| mtkhnat.ko 存在 | fastpath=mediatek_hnat, fastpath_mh_eth_hnat=1, fastpath_mh_eth_hnat_v6=1, fastpath_mh_eth_hnat_macvlan=0, fastpath_mh_eth_hnat_bind_rate=30, fastpath_mh_eth_hnat_ppenum=2 |
| fast-classifier.ko 存在 | fastpath=fast_classifier, fastpath_fc_br=1, fastpath_fc_ipv6=1/0(取决于 IPv6) |
| shortcut-fe-cm.ko 存在 | fastpath=shortcut_fe_cm |
| 都不存在 | fastpath=none |

3. 始终设置 `fullcone=1`
4. 提交 turboacc 配置
5. 注册 ucitrack
6. 清除 LuCI 缓存

### 9.3 完整 UCI 选项表

| 选项 | 默认值(JS) | 默认值(uci-defaults) | 可选值 | 说明 |
|------|-----------|---------------------|--------|------|
| fastpath | disabled | 自动检测 | disabled/none/flow_offloading/fast_classifier/shortcut_fe_cm/mediatek_hnat | 分载引擎 |
| fastpath_fo_hw | 0 | — | 0/1 | 硬件流量分载 |
| fastpath_fc_br | 0 | 1(fc 时) | 0/1 | 桥接加速 |
| fastpath_fc_ipv6 | 0 | 1(fc+IPv6 时) | 0/1 | IPv6 加速 |
| fastpath_mh_eth_hnat | 1 | 1(hnat 时) | 0/1 | 以太网 HNAT |
| fastpath_mh_eth_hnat_v6 | 1 | 1(hnat 时) | 0/1 | IPv6 HNAT |
| fastpath_mh_eth_hnat_ap | "" | — | IPv4 地址 | AP 模式 IP |
| fastpath_mh_eth_hnat_bind_rate | 30 | 30(hnat 时) | 1-30 | 绑定阈值(pps) |
| fastpath_mh_eth_hnat_macvlan | — | 0(hnat 时) | 0/1 | MAC VLAN（UI 无开关） |
| fastpath_mh_eth_hnat_ppenum | 2 | 2(hnat 时) | 1/2 | PPE 数量 |
| fullcone | 0 | 1 | 0/2 | 全锥形 NAT（0=禁用, 2=Boardcom） |
| tcpcca | cubic | — | 动态 | TCP CCA |

**默认值不一致**：JS 中 `fullcone` 默认为 `0`，但 uci-defaults 设置为 `1`。首次启动后实际值为 `1`。

## 10. init.d 脚本（补全 LuCI 侧）

### 10.1 基本信息

- **START=90**，**STOP=10**
- **USE_PROCD=1**（procd 管理）
- **reload_service()** = start()（重载即重启）

### 10.2 start_service() 完整流程

```
1. config_load turboacc

2. 清理非选中的 fastpath 模块：
   - if fastpath != fast_classifier: rmmod fast_classifier, 清理 /dev/sfe_ipv6
   - if fastpath != shortcut_fe_cm: rmmod shortcut_fe_cm

3. HNAT hook 切换（先关后开）：
   echo 0 > /sys/kernel/debug/hnat/hook_toggle
   echo 1 > /sys/kernel/debug/hnat/hook_toggle
   if fastpath != mediatek_hnat: echo 0 > hook_toggle

4. 按 fastpath 类型加载模块：
   case fast_classifier:
     modprobe fast_classifier
     echo $fc_br > /sys/fast_classifier/skip_to_bridge_ingress
     if fc_ipv6==1: mknod /dev/sfe_ipv6
     else: rm /dev/sfe_ipv6

   case shortcut_fe_cm:
     modprobe shortcut_fe_cm

   case mediatek_hnat:
     echo $hnat > hook_toggle
     if hnat==1:
       echo "8 $v6" > hnat_setting      ← IPv6 HNAT
       echo "7 $bind_rate" > hnat_setting  ← 绑定速率
       读取 fastpath_mh_eth_hnat_ap

5. 设置全锥形 NAT：
   echo $fullcone > /proc/sys/net/netfilter/nf_conntrack_nat_mode

6. 设置 TCP CCA：
   sysctl -w net.ipv4.tcp_congestion_control=$tcpcca

7. 重启防火墙：
   uci commit firewall
   /etc/init.d/firewall restart

8. AP 模式陷阱（如果 fastpath_mh_eth_hnat_ap 是有效 IPv4）：
   ⚠️ 以下操作不可通过 UI 逆向：
   a. uci delete network.wan         ← 删除 WAN 接口
   b. uci delete network.wwan        ← 删除 WWAN 接口
   c. uci delete network.wan6        ← 删除 WAN6 接口
   d. 检测 eth0/eth1/wan 接口，添加到 br-lan 桥接端口
   e. uci set network.@device[0].ports="$new_ports"
   f. uci set dhcp.lan.ignore=1      ← 禁用 DHCP
   g. uci set network.lan.ipaddr="$ap_ip"  ← 设置 LAN IP
   h. uci set wireless.wifinet1.network='lan'
   i. uci set wireless.wifinet2.network='lan'
   j. uci commit                     ← 提交所有更改

9. 其他设置：
   sed -i '/prefer-family/d' /etc/wgetrc; echo "prefer-family = IPv4" >> /etc/wgetrc
   echo 4096 > /proc/sys/vm/min_free_kbytes
   echo 3 > /proc/sys/vm/drop_caches
```

### 10.3 stop_service()

```sh
ifconfig rai0 down    ← 关闭 5G WiFi 接口
ifconfig ra0 down     ← 关闭 2.4G WiFi 接口
echo 0 > /sys/kernel/debug/hnat/hook_toggle  ← 关闭 HNAT
stop                  ← procd stop
```

**注意**：stop_service 会关闭 WiFi 接口（rai0/ra0），这意味着停止 turboacc 服务也会中断无线连接。

### 10.4 service_triggers()

```sh
procd_add_reload_trigger "turboacc"
```
UCI 配置变更时自动 reload。

### 10.5 LuCI 侧联动

turboacc.js 前端通过 rpcd 获取实时状态：

1. **页面加载**：`uci.load('turboacc')` + `getSystemFeatures()` + `getMTKPPEStat()`
2. **定时轮询**（poll）：
   - `getServiceStatus()`：每默认间隔获取 FastPath/FullCone/TCPCCA 状态
   - `getMTKPPEStatus()`：每 3 秒获取 PPE 绑定统计
3. **状态显示**：
   - FastPath Engine：绿色=活跃，红色=Disabled，` / `分隔表示部分禁用
   - Full Cone NAT：绿色=活跃类型，红色=Disabled
   - TCP CCA：绿色=当前算法名（大写）
   - PPE 绑定：进度条（已绑定/总数）

4. **表单提交**：通过标准 UCI 机制保存，触发 `procd_add_reload_trigger` → reload_service() → start()

## 11. 与 HNAT/WARP/flow-offload 联动

### 11.1 HNAT（Hardware NAT）

**以太网 HNAT**（mtkhnat.ko）：
- 通过 `/sys/kernel/debug/hnat/` 接口控制
- `hook_toggle`：HNAT 钩子开关（0=禁用, 1=启用）
- `hnat_setting`：写入 `"8 <v6>"` 设置 IPv6，`"7 <rate>"` 设置绑定速率
- `hnat_stats`：PPE 绑定统计
- turboacc init.d 负责加载/卸载 mtkhnat 模块和配置

**无线 HNAT（WHNAT）**：
- 由 dat 文件中 `WHNAT=1` 控制（init dat / l1profile 中的 init_path dat）
- rpcd `getFastPathStat` 检查 dat 文件中 `WHNAT=1` 来判断无线 HNAT 状态：
  ```lua
  sys.call("grep -q 'WHNAT=1' '/etc/wireless/mediatek/'*.dat")
  ```
- mtwifi_restart() 中 rmmod/modprobe `mt_whnat` 模块

### 11.2 WARP（Wireless Acceleration）

WARP 模块在 mtwifi_restart() 中管理：
- `mtk_warp`：WARP 核心模块
- `mtk_warp_proxy`：WARP 代理模块
- `mtfwd`：转发模块
- `fwdd`：转发守护进程服务

加载/卸载顺序：
```
卸载：mt_whnat → fwdd stop → mtfwd → mtk_warp_proxy → mtk_warp → mt7915_mt_wifi → mt_wifi
加载：mt_wifi → mt7915_mt_wifi → mtk_warp → mtk_warp_proxy → mtfwd → fwdd start → mt_whnat
```

### 11.3 flow-offload

- 在 mt798x 平台上被**硬编码禁用**（rpcd 中 `hasFLOWOFFLOADING = false`）
- UI 中不显示 `flow_offloading` 选项
- `fastpath_fo_hw`（硬件流量分载）选项依赖 `flow_offloading`，因此也不会显示

### 11.4 turboacc 与 WiFi 的交互点

| 交互点 | 机制 | 说明 |
|--------|------|------|
| WHNAT 状态读取 | rpcd grep dat 文件 | 检查 WHNAT=1 判断无线 HNAT |
| stop_service 关闭 WiFi | ifconfig rai0/ra0 down | 停止 turboacc 会断开无线 |
| AP 模式修改 wireless UCI | uci set wireless.wifinet1/2.network='lan' | AP 模式将无线绑定到 lan |
| WiFi restart 管理 WARP | mtwifi_restart() rmmod/modprobe | WiFi 重启联动 WARP 模块 |

## 12. 编译/运行时影响分析

### 12.1 编译时影响

**datconf**：
- 无 Kconfig 选项，只要选中即编译
- 产出 libkvcutil.so（C 库）+ datconf.so（Lua 绑定）
- 被 luci-app-mtk 隐式依赖（mtkwifi.lua 调用 datconf.openfile）

**wifi-profile**：
- `first_card_name` / `second_card_name` / `third_card_name` 决定安装哪些芯片的 dat 文件
- `WIFI_NORMAL_SETTING` / `WIFI_QUICK_SETTING` 决定是否安装 quick_setting.lua
- `MTK_WIFI7_PROFILING_SUPPORT=y` 时跳过所有 dat 安装
- `MTK_WIFI7_SKU_TYPE` 影响 MT7990/MT7993 的 dat 文件选择和 sed 修改
- `MTK_WIFI7_2ADIE_TRIBAND=y` 修改 MT7990 b1.dat 的 DFS 参数

**luci-app-turboacc-mtk**：
- 依赖大量 kmod（tcp-bbr、nft-socket、nft-tproxy、nft-nat、inet-diag、ipt-nat6、ipt-nat、netlink-diag、ipt-physdev、nf-ipvs、veth、wireguard、ipt-fullconenat、fs-btrfs、luci-app-ttyd、bonding）
- 冲突：`@!PACKAGE_luci-app-turboacc`（与原版 turboacc 互斥）
- `LUCI_PKGARCH:=all`（架构无关）

### 12.2 运行时影响

**dat 参数影响**：
- **编译时**：无直接影响（dat 文件是运行时数据）
- **运行时**：驱动加载时读取 dat 文件配置 WiFi 行为
- `WHNAT=1`：启用无线硬件 NAT，联动 turboacc
- `WirelessMode`：决定 PHY 模式（22/23/24）
- `VHT_BW`：决定频宽（影响吞吐和信道占用）
- `BssidNum`：决定虚拟 AP 数量
- `AuthMode` / `EncrypType`：决定安全策略
- `Channel`：决定工作信道
- `HT_TxStream` / `HT_RxStream`：决定 MIMO 配置
- `MuOfdmaDlEnable` 等：决定 MU-OFDMA/MU-MIMO
- `EHT_ApBw`：决定 EHT（Wi-Fi 7）带宽
- `SKUenable` / `SkuTableIdx`：决定功率限制

**turboacc 运行时**：
- `fastpath=mediatek_hnat`：启用硬件 NAT 加速
- `fullcone=1/2`：全锥形 NAT（影响游戏体验）
- `tcpcca`：TCP 拥塞控制（影响网络性能）
- `fastpath_mh_eth_hnat_ap`：AP 模式（**不可逆操作**，会删除 WAN 配置）

## 13. 排障索引

### 13.1 datconf / wifi-profile 排障

| 症状 | 可能原因 | 排查方法 |
|------|----------|----------|
| WiFi 不启动 | l1profile.dat 缺失或格式错误 | 检查 `/etc/wireless/l1profile.dat`；`lua -e "require('l1dat_parser').load_l1_profile('/etc/wireless/l1profile.dat')"` |
| WiFi 不启动 | dat 文件缺失 | `ls /etc/wireless/mediatek/*.dat`；对比 Makefile 安装逻辑 |
| WiFi 不启动 | DevEnable=0 | 检查 band dat 中 `DevEnable` 参数 |
| WiFi 配置不生效 | quick_setting 失败回退 normal | 查看 `/tmp/mtk/wifi/<devname>_quick_setting_cmd.sh` 和 `quick_setting_cmds.log` |
| WiFi 配置不生效 | need_downup_parms 触发 | 检查 diff 中是否含 HT_LDPC/VHT_SGI/E2pAccessMode 等 |
| SSID 不正确 | BssidNum 与 SSID 编号不匹配 | 检查 dat 中 BssidNum 和 SSID1-16 的对应关系 |
| 多频段不工作 | DBDC ifname 配置错误 | 检查 l1profile 中 main_ifname 的 `;` 分隔（ra0;rai0） |
| BE3600SDB 多芯片不工作 | l1profile_1/2/3.dat EEPROM offset 错误 | 检查各 l1profile 副本的 EEPROM_offset（0x0/0x2000/0x4000） |
| 功率异常 | SKU 功率表错误 | 检查 `*-sku.dat` 和 `*-sku-bf.dat` 的信道功率值 |
| 6GHz 不工作 | CountryRegion/CountryRegionABand 错误 | 6G band dat 中 CountryRegion=5, CountryRegionABand=0 |
| 6GHz 不工作 | Force6gOpen 未设置 | 6G band dat 中 Force6gOpen=1 |
| WHNAT 不工作 | dat 中 WHNAT=0 | 检查 init dat（mt7992.1.dat）中 WHNAT=1 |
| dat 文件无法解析 | 缺少 "Default" 首行 | dat 文件第一行必须是 `Default` |
| WiFi restart 后不工作 | 模块加载失败 | `lsmod | grep -E 'mt_wifi|mtk_warp|mtfwd|mt_whnat'` |

### 13.2 luci-app-turboacc-mtk 排障

| 症状 | 可能原因 | 排查方法 |
|------|----------|----------|
| HNAT 不工作 | mtkhnat.ko 未加载 | `lsmod | grep mtkhnat`；`cat /sys/kernel/debug/hnat/hook_toggle` |
| HNAT 不工作 | hook_toggle=0 | `echo 1 > /sys/kernel/debug/hnat/hook_toggle` |
| 无线 HNAT 显示 Disabled | dat 中 WHNAT=0 | `grep WHNAT /etc/wireless/mediatek/*.dat` |
| UI 不显示 flow_offloading | mt798x 硬编码禁用 | 正常行为（rpcd hasFLOWOFFLOADING=false） |
| AP 模式启用后无法恢复 | WAN 被删除 | 需手动恢复 `uci set network.wan=...`，或重置路由器 |
| PPE 绑定数为 0 | 无流量或绑定阈值过高 | 降低 `fastpath_mh_eth_hnat_bind_rate` |
| stop turboacc 后 WiFi 断开 | stop_service 关闭 ra0/rai0 | 正常行为（上游 bf810f6a 有意为之）；restart 后 WiFi **不会自动恢复**——需手动 `ifconfig rai0 up; ifconfig ra0 up` |
| fullcone 不生效 | nf_conntrack_nat_mode=0 | `cat /proc/sys/net/netfilter/nf_conntrack_nat_mode` |
| TCP CCA 不生效 | 内核不支持 | `cat /proc/sys/net/ipv4/tcp_available_congestion_control` |
| uci-defaults 未执行 | 首次启动未触发 | 手动执行 `/etc/uci-defaults/turboacc` |
| AP 模式后无法上网 | WAN/WAN6 被删除 | 这是设计行为：AP 模式=纯无线 AP，无路由功能 |

---

## 附：值得注意的发现

1. **AP 模式是单向陷阱**：turboacc 的 `fastpath_mh_eth_hnat_ap` 一旦填入有效 IP 并保存，init.d 会删除 network.wan/wwan/wan6、禁用 DHCP、修改 LAN IP、修改 wireless 绑定。这些操作通过 `uci commit` 永久生效，无法通过 UI 逆向恢复。

2. **stop_service 会关闭 WiFi**：`ifconfig rai0 down; ifconfig ra0 down` — 停止 turboacc 服务会中断所有无线连接。这是上游 commit `bf810f6a` 有意为之的设计（原为 `wifi down`），用于 HNAT 关闭时重建 WiFi↔WED 硬件卸载数据路径。**重要**：stop 后 restart 时 `start_service` 不含 `ifconfig rai0/ra0 up`，WiFi 不会自动恢复。

2b. **reload 路径不会触发 WiFi down**（V9.1 补充分析）：`rc.common` procd 模式下 `reload()` 直接调用 `reload_service()` → `start` → `start_service`，不经过 `stop_service`。LuCI 配置变更触发 reload 不会踢 WiFi。只有显式 `stop` 或 `restart` 才会。

2c. **WiFi down 的上游演变**（V9.1 补充分析）：上游 commit `bf810f6a`（padavanonly, 2025-11-11）将 `stop_service()` 中原来的 `wifi down` 改为 `ifconfig rai0 down; ifconfig ra0 down; rmmod xhci-mtk-hcd`。当前版本中 `rmmod xhci-mtk-hcd` 已丢失（被 `echo 0 > /sys/kernel/debug/hnat/hook_toggle` 替代），但 WiFi down 逻辑保留。HNAT 关闭需要 bounce WiFi 接口以重建 WED DMA 路径——此逻辑不能删除。

3. **flow_offloading 在 mt798x 被硬编码禁用**：rpcd 中 `hasFLOWOFFLOADING = false`，UI 永远不显示此选项。

4. **fullcone 默认值不一致**：JS 前端默认 0，uci-defaults 设置 1。首次启动后实际值为 1。

5. **BE3600SDB 创建 3 个 l1profile 副本**：不同 EEPROM offset（0x0/0x2000/0x4000）支持从同一 EEPROM 芯片读取多区域，对应 3 个物理芯片实例。

6. **quick_setting.lua 是关键优化**：避免 wifi down/up，通过 diff 仅发送变化的 iwpriv 命令。但 11 个参数变更会强制 down/up。

7. **WHNAT 联动**：dat 文件中 `WHNAT=1` 同时影响 WiFi 驱动行为和 turboacc 状态显示。rpcd 通过 grep dat 文件检测无线 HNAT 状态。

8. **datconf 源码不在仓库中**：通过 tarball 下载（PKG_REVISION=757f9679），无法在仓库内审计 C 源码。

9. **WirelessMode 编码**：22=2.4G HE40, 23=5G HE80, 24=6G HE80。这些值决定 PHY 层行为。

10. **BssidNum 差异**：标准 MT7992=4，BE3600SDB 2.4G=2，BE3600SDB 5G/6G=1。影响多 SSID 功能。

11. **6GHz 强制 WPA3**：BE3600SDB 的 6G band dat 使用 `AuthMode=WPA3PSK`，`PMFMFPR=1`（PMF 强制），`Force6gOpen=1`。

12. **mt7990 支持 3 band**（2.4G+5G+6G）：l1profile 中有 INDEX0（三 band DBDC）和 INDEX1（6G 独立），main_ifname=ra0;rai0;rax0。

13. **Makefile 中的 SKU 处理**通过 sed 原地修改安装后的 dat 文件实现，不在源文件中维护变体。

14. **turboacc Makefile 依赖大量 kmod**：包括 wireguard、btrfs、ttyd、bonding 等，这些依赖可能并非严格必要，但会拉入大量包。

15. **uci-defaults 设置了 `fastpath_mh_eth_hnat_macvlan=0`**，但 UI 和 init.d 都没有使用此选项——它是遗留配置。
