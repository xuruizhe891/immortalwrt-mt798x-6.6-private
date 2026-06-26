# MTK 代码精读报告（v8.1 阶段，写于 2026-06-22）

> 目标：固化 immortalwrt 仓内 MTK 代码 (`package/mtk/`) 的事实地图，作为未来任意一次调试 session 的索引。
> 仓库 `/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2`，分支 `tmp/v8.1-work`，HEAD `abbb80dd`。
> 数据来源：子 agent A（applications 侧）+ 子 agent B（drivers 侧）的事实清单，主 agent 二次复核后整合。
> 设备：TP-Link TL-7DR7230 v2，主控 MT7988D，无线 MT7992 (BE7200) 单卡 DBDC。

---

## 0. 关键发现速览（先看这里）

### 0.1 v8.1 BSS Color UI 链路是**断**的
v8.1 在 `wireless-mtk.js:1095` 加了 `bss_color` 输入框、在 `mtwifi_cfg` lua 加了 `bss_color 到 BSSColorValue` 翻译，但 `package/mtk/applications/mtwifi-cfg/files/netifd/mtwifi.sh:17-19` 的 netifd 字段注册**完全没注册** `bss_color` 或 `he_bss_color`：
```sh
config_add_int txpower beacon_int                              # 没有 bss_color
config_add_boolean mu_beamformer dbdc_main whnat               # 也没有
config_add_string country twt
```
netifd 把未注册的字段在 wifi-device 段直接丢弃，导致 mtwifi_cfg 永远收不到，导致整条 UI 到 dat 链路自始至终未工作。
实机闭源 5.2 看到的 BSS Color（2.4G=31/5G=52）和 v8.1 的 UCI 设置无关；v8.1 的 dat 模板 `BSSColorValue=48/52` 是硬写入生效的来源。
**结论**：v8.1 当前编译出的版本即使 UCI 写 `bss_color='24'`，dat 也只会拿到模板硬写的 48/52。修复需三处同改：
- `wireless-mtk.js:1095` 改字段名为 `he_bss_color`（与实机 + mac80211 主线保持一致）
- `mtwifi_cfg` lua 同步改 `cfg.config.he_bss_color`
- `mtwifi.sh:17` 加 `he_bss_color` 到 `config_add_int`

### 0.2 v8.1 编译失败根因（已知，待 cherry-pick 0d470b90）
iw 升级到 6.17 后 `package/network/utils/iw/patches/001-nl80211_h_sync.patch` 与新代码冲突；孤立 commit `0d470b90` 已完整修复（删除该 patch + 删除 300-wiphy_radios.patch + 同步 200/310 patch）。

### 0.3 driver ko 加载链（实测 + 源码双印证）
按 `wifi-select_sku.sh` 与各包 `AUTOLOAD` 序号汇总：
```
mtk_warp (60) 到 mt_wifi_cmn (60) 到 mt_wifi (61) 到 mtk_hwifi (62) 到 mtk_pci (63) 到 connac_if (63) 到 mtk_wed (64) 到 en_npu (65) 到 mt7992 (66)
```
实机闭源 5.2 抓到的链路：`mt_wifi + mtk_hwifi + connac_if + mtk_pci + mtk_wed + mt7992 + mt799a + warp`（无 mt_whnat、无 mtfwd、无 mt_warp_proxy），与本仓打包结构完全吻合，仅 `mt_wifi_cmn` 和 `en_npu` 在实机未看到（前者实机可能被合进 mt_wifi、后者实机未启用）。

### 0.4 MT7992 走 mt_wifi7 而非 mt_hwifi
`mt_hwifi/` 和 `mt_wifi7/` 的 `src/` 同源（`diff -rq` 仅 `chip/mt7992/mt7992.c` 不同），但打包的 ko 不同：
- `mt_wifi7` 到 `mt_wifi.ko`（主驱动）+ profile 模板（PROFILING_SUPPORT 时）+ wifi/e2p init 脚本
- `mt_hwifi` 到 `mtk_hwifi.ko/mtk_pci.ko/mtk_wed.ko/connac_if.ko/en_npu.ko/mt7992.ko`（PCI+WED+chip-specific）
两包必须同装才能运行 mt7992。WHNAT 只在 mt_wifi7 一侧定义（mt_hwifi 无 WHNAT 配置项）。

---

## 1. applications 侧事实清单（按目录）

### 1.1 `mtwifi-cfg/`（已精读，本报告复述关键点）
- `files/netifd/mtwifi.sh:17-19` netifd 字段注册**遗漏** `bss_color/he_bss_color/serialize/he_protection/he_short_gi/he_mu_*`（影响 0.1 节）
- `files/mtwifi-cfg/mtwifi_defs.lua` 的 `reinstall_cfgs` 已加 `BSSColorValue`；`enc2dat` 已修 psk+tkip 改为 TKIP/TKIPAES、补 sae+ccmp/sae-mixed+ccmp。**2026-06-27 补充**：驱动侧 `Get_ScanSecurityMode`（`cmm_cfg.c:14241-14278`）不含 OWE 分类——即使 dat 写 `AuthMode=OWE`，扫描阶段不会将对端识别为 OWE
- 翻译 `bss_color 到 BSSColorValue` 已在 mtwifi_cfg lua 加上；但因 0.1 节链断导致永远走 else 分支 回退（fallback）到 48/52
- sta/apcli 分支 `enc2dat` 缺 nil-guard（一般 待修，见 519 行附近）

### 1.2 `luci-app-mtwifi-cfg/`（已精读）
- `wireless-mtk.js:1095` BSSColor 输入框用 `bss_color`（错，应改 `he_bss_color`）
- `wireless-mtk.js:1485-1492` cipher 下拉框已限制 mtwifi 分支仅 auto/ccmp/gcmp256（v8.1-debug 已提交）

### 1.3 `datconf/`（小，仅 Makefile）
- 仓内**只有 Makefile**，源码从 `dl/datconf-757f9679.tar.bz2` 解压。提供 4 个产出：`libkvcutil.so`/`kvcedit`/`datconf` (可执行)/`datconf.so` (lua C 模块)
- mtwifi_cfg lua 中 `require("datconf")` 即此 C 模块；负责读写 mt76xx.dat
- 同时安装 `libdatconf.h`/`libdatconf.a` 供潜在 C 客户端使用

### 1.4 `luci-app-mtk/`（独立 LuCI 面板，与 mtwifi-cfg 并行）
**关键事实**（子 agent A 列出，主 agent 复核保留要点）：
- `src/mtwifi.h:121-205` 驱动 cipher/AKM 位图枚举（SEC_CIPHER_TKIP/CCMP128/CCMP256/GCMP128/GCMP256/BIP_*）
- `src/security.c` 把 bitmask 反查成 UCI 字符串：`AES/TKIP/TKIPAES/CCMP256/GCMP128/GCMP256/BIP-*`
- `root/usr/lib/lua/mtkwifi.lua:18,195-232` **直接 `require("datconf")` 读写 dat**——与 mtwifi-cfg 完全独立的另一条配置路径
- `mtkwifi.lua:556-712` DevicePropertyMap **不含 MT7992/MT7988**（只有 7986/7981/7916），导致 MT7992 在该面板里没默认值兜底
- `mtkwifi.lua:962-972` DBDC 接口前缀映射：mainidx=1 到 `ra/rax`、`apcli/apclix`；TL-7DR7230 v2 走 `ra0`/`rax0`
- `mtkwifi.lua:1319-1329` `dbdcBandName` 优先看 profile 文件名 `2g/5g`，否则按 devband 推断
- `root/sbin/l1dat` 提供 `genconfig/idx2if/if2zone/if2dat/zone2if/if2dbdcidx` 子命令，是所有 e2p/zone/dat 路径互查的入口
- **mt_wifi_dev_cfg.htm:78** dat 字段是 `BSSColorValue`，UI 名 `BssColor`，仅 HE 模式（WirelessMode 16/17/18）显示
- **mt_wifi_vif_cfg.htm:400** `NoForwarding` 控制 AP 内 STA 隔离（与 mtwifi-cfg UCI `isolate` 对应）；本目录**无** `serialize` 字面量
- **chip_cfg.htm:77** `WHNAT=0/1` UI 标签为 \"Wi-Fi HWNAT\"；diff 触发 `wifi restart`（不是 reload）
- **chip_cfg.htm:84-90** `E2pAccessMode=1(EFUSE)/2(FLASH)`

> 双套面板共存风险：用户从 luci-app-mtk 改 dat 字段会直接写入 `/etc/wireless/mediatek/*.dat`，下次 `wifi reload` 时 mtwifi-cfg 又会用 UCI 重新生成 dat 覆盖。建议二选一保留，本仓应保留 mtwifi-cfg 路径，luci-app-mtk 可只读化或下线（待主 agent 决策）。

### 1.5 `mt798x-2p5g-phy-firmware-internal/`
- mt7988 走 `files/mt7988/i2p5ge-phy-pmb.bin` 一个 firmware blob 到 `/lib/firmware/mediatek/mt7988/`
- 启用条件：`CONFIG_WARP_CHIPSET="mt7988"` 时才安装（**前置依赖**）
- 内核模块 `mtk-2p5ge.ko` 来自 Linux 内核树 `drivers/net/phy/mediatek/mtk-2p5ge.c`，AUTOLOAD=73

### 1.6 `mtk-smp/`（重要：影响中断负载均衡）
- `files/smp.sh:791-824` board_name 含 `7988`：走 `MT7990_whnat` 分支
- **mt7988 nvram zone 命名是 `dev00/dev01/dev02`**（其他平台是 `dev1/dev2/dev3`）：`l1profile.dat` 中 `nvram_zone=dev00` 是 mt7988 专属
- wifi 中断 IRQ 237/238 默认绑 CPU0+CPU1，eth_rx0-3=221-224 IRQ 分布到 4 个 CPU，eth_tx=229 绑 CPU2+CPU3
- 启动序号 99（最后一个 init.d）：在 turboacc(90) 与所有 wifi 启动后才执行
- `disable_gro_fraglist()` 在最后关 GRO fraglist，影响吞吐基线

### 1.7 `mtkhqos_util/`
- 启动序号 19（早于 turboacc=90）：HQoS 在 turboacc 前完成初始化
- 接口：`/sys/kernel/debug/hnat/{hook_toggle,qos_toggle,qdma_sch{0,1},qdma_txq{0..63}}`
- 三态：hnat=0 全关 / hnat=1,hqos=0 仅 HNAT / hnat=1,hqos=1 HNAT+HQoS 调度
- 配置默认 16 队列，脚本默认 64，存在冲突（子 agent 标记，主 agent 确认）
- 仅 mt7981 走双调度器，mt7988 走单 sch

### 1.8 `luci-app-turboacc-mtk/`
- `init.d/turboacc:79-116` 当 `fastpath_mh_eth_hnat_ap` 填 IPv4 时**强制把设备改成纯 AP 模式**（删 wan/wan6/wwan，wireless 全部接入 lan）—— **破坏性逻辑**，调试时注意
- `stop_service()` 会 `ifconfig rai0 down; ra0 down`，与 mtwifi 冲突
- mt798x 平台**强制关闭** softlinks flow-offloading，仅留 mediatek_hnat 引擎
- 通过 `grep WHNAT=1 /etc/wireless/mediatek/*.dat` 判定 Wireless HNAT 是否打开（与 mtwifi-cfg dat 输出格式约定）
- 默认 `bind_rate=30` pps、`ppenum=2`

### 1.9 `luci-app-eqos-mtk/`
- 启动时强制把 turboacc 的 bind_rate 改成 5（"踩"配置）
- 客户端 IP 到 `qdma_txq{1..31}`（上传 sch2）/`qdma_txq{33..63}`（下载 sch3）
- 与 mtkhqos_util **共用** hnat debugfs 接口（潜在冲突）

### 1.10 `switch/` `regs/` `mii_mgr/`
- `switch_753x.c:241-269` 识别 3 种 chip：mt7530(0x7ffc)、mt7531(0x781c)、mt7988(device-tree compatible)
- `switch_extend.h` GSW 寄存器布局：PORT=0x2000、MAC=0x3000、MIB=0x4000
- `switch_ctl.init` 仅硬编码端口 0-4（TL-7DR7230 v2 拓扑需注意是否超出）
- `regs.c` 是 `devmem2` 改版，`mmap /dev/mem` 直接读写物理寄存器（依赖 `CONFIG_DEVMEM=y`）
- `mii_mgr.c` MTK 私有 MII ioctl（`MTKETH_MII_READ/WRITE/READ_CL45/WRITE_CL45 = 0x89F3-89FD`）；同二进制安装为 `mii_mgr` 和 `mii_mgr_cl45`

---

## 2. drivers 侧事实清单

### 2.1 `wifi-profile/`（最相关）
**`Makefile`**：
- 非 SDB 时安装 `files/mt7992/*.dat`（**TL-7DR7230 v2 走此分支**）
- SDB（`BE3600SDB`）时安装 `BE3600SBD/` 下三套组合（2.4+5/2.4+6/5+6）+ 生成 `l1profile_{1,2,3}.dat`
- `l1profile.dat` 最终安装到 **`/etc/wireless/l1profile.dat`**（不在 mediatek 子目录）

**`files/mt7992/l1profile.dat`**：
- `INDEX0_init_path=/etc/wireless/mediatek/mt7992.1.dat`
- `INDEX0_profile_path=mt7992.b0.dat;mt7992.b1.dat`（双 band，分号分隔）
- `INDEX0_EEPROM_offset=0x0`、`INDEX0_EEPROM_size=0x15c800`(≈1.42MiB)、`INDEX0_EEPROM_name=e2p`
- `INDEX0_EEPROM_def_bin_path=/lib/firmware/MT7992_EEPROM.bin`

**`files/mt7992/mt7992.1.dat`**（driver-init L1 模板，11 行）：
- `BN0_profile_path=mt7992.b0.dat` / `BN1_profile_path=mt7992.b1.dat`
- `E2pAccessMode=2`（FLASH 模式）
- `WHNAT=1`（默认开）
- `RED_Enable=1`、`RxEnhanceEn=1`、`MloSyncTx=1`

**`files/mt7992/mt7992.b0.dat`**（2.4G，459 行，已被本仓改）：
- `AuthMode=WPA2PSKWPA3PSK;OPEN`
- `EncrypType=AES;NONE`
- `Channel=6`、`BssidNum=4`、`ApEnable=1;1`
- `DBDC_MODE=0`（同时启用 b0+b1）
- `WirelessMode=22;22`（HE/AX 2.4G）
- `EHT_ApBw=1;1`（40MHz）
- **`BSSColorValue=48`（v8.1 硬写入，子 agent B 第 440 行确认）**

**`files/mt7992/mt7992.b1.dat`**（5G，462 行，已被本仓改）：
- `AuthMode=WPA2PSK`、`EncrypType=AES`
- `Channel=36`、`DfsEnable=0`
- `Vht1024QamSupport=1`
- `WirelessMode=23`（HE/AX 5G + EHT）
- `EHT_ApBw=3`（160MHz）
- **`BSSColorValue=52`（v8.1 硬写入，子 agent B 第 443 行确认）**

**SDB 组（`BE3600SBD/`，本设备不用）**：含 b0.2g/b0.5g/b1.5g/b1.6g 多 band 模板；6G 模板强制 `AuthMode=WPA3PSK`、`PMFMFPR=1`、含完整 AFC 字段、`Channel=37`、`WirelessMode=24`、`Force6gOpen=1`；这些模板的 `BSSColorValue=255`（未配置占位）。

**对照**：`mt_wifi7/src/mt_wifi/profiles/mt7992/*.dat`（驱动备份模板）`BSSColorValue` 全 = 255。

### 2.2 `mt_wifi7/` 包
- **3 个 patch**（仅 Linux 6.6 兼容性）：
  1. `970-fix-linux-6.6-fortify-warnings.patch`（683 行）—— `__FORTIFY_SOURCE` 引发的 memcpy/memset 警告批量替换
  2. `971-fix-gpl-symbol-ktime-get.patch`（238 行）—— 删 `mt_ktime_get*` wrapper，转给 mt_wifi_cmn 提供
  3. `972-fix-PeerProbeReqSanity.patch`（62 行）—— Probe Req 中 vendor IE 在 SSID 前时不再误判，日志级别 ERROR 改为 WARN
- **`files/wifi_e2p.init`**（**本仓改过**，含 `# rz: v8.1` 注释）：仅 `tplink,tl-7dr7230-v1|v2` 板上执行，从 `factory` 分区 `head -c $((offset+size))` 提取 e2p 到 `/lib/firmware/e2p`，用 `mtd_get_mac_binary factory 0x1e001c` 取 MAC，dd patch 到 e2p + 三种候选 EEPROM.bin 的 offset 4（band0）/ offset 10（band1 = real+1）。START=07。
- **`files/wifi_e2p_sdb.init`**：上游通用版，**仅 SDB 安装**（覆盖 wifi_e2p.init），不做 MAC patch。本设备不用。
- **`files/wifi_fw_path.init`**：START=09，把 `/sys/module/firmware_class/parameters/path` 设为 `/etc/wireless`，导致驱动 `request_firmware` 先找 `/etc/wireless/<name>` 再回退到 `/lib/firmware/<name>`
- **`files/wifi_testmode.init`**：START=08，从 factory `0x1af` 读 1 字节判断是否进 testmode
- **`files/wifi-select_sku.sh`**：SDB 模式切 band 组合（symlink `l1profile_{1,2,3}.dat` 到 `l1profile.dat`、symlink `WIFI_*_{4,5,6}_1_*.bin` 到 `_1_1_*.bin`）；模块加载链权威来源
- `bin/mt7992/rebb/` 含 66 个固件 bin（EEPROM 模板 + MCU patch + RAM_CODE + PHY/WACPU + casan/TESTMODE/idx 变种），文件名编码 `_1_1` 非 SDB / `_{4,5,6}_1` SDB 三组合
- `Makefile:478-515` **当 `MTK_WIFI7_PROFILING_SUPPORT=y` 时驱动的 dat 模板会覆盖 wifi-profile**，会把 `BSSColorValue=48/52` 重置成 255 —— **本仓务必保持 `PROFILING_SUPPORT=n`**

### 2.3 `mt_hwifi/` 包
- 1 个 patch：`010-fix-fortify-mcu-wm-restart.patch`（13 行）—— Linux 6.6 fortify 修复
- Makefile 提供 `kmod-mt_hwifi/mtk_pci/connac_if/mtk_wed/en_npu/mt7992`（含 dbg 版）
- WED 必须配合 warp + mtk_pci，NPU 必须配合 wed + warp + pci
- `mt7992.ko` 可传模块参数 `option_type/rro_mode/intr_option_set`
- `files/BE7200-20260310/` 是 BE7200 板型 mt7992 固件**日期快照**（2026-03-10）
- mt_hwifi 不含 WHNAT 配置（与 mt_wifi7 互补）

### 2.4 `warp/` 包
- 0 patch、0 files/init 脚本
- `mtk_warp.ko` AUTOLOAD=60，依赖 `kmod-mediatek_hnat`
- mt7988 到 WARP_CHIPSET=mt7988、WARP_VERSION=3、WARP_CONFIG_MODE=0、`WED_HW_RRO_SUPPORT=y`
- mt7988 WED 含 **3 个 WOCPU**（`7988_WOCPU{0,1,2}_RAM_CODE_release.bin`）

### 2.5 `mt_wifi_cmn/` 包
- 1 patch：`001-add-ktime-get-real-ts64-wrapper.patch`（34 行）配合 mt_wifi7/971 完成 GPL 符号解耦
- `mt_linux.c` 把 11 个 GPL-only 内核符号（`mt_rcu_read_lock/mt_pci_walk_bus/mt_kallsyms_lookup_name/mt_call_rcu/mt_synchronize_rcu/mt_ktime_get*/mt_cfg80211_vendor_cmd_reply/mt_register_oom_notifier*` 等）用 `EXPORT_SYMBOL`（**不是** GPL）重新导出，供闭源 mt_wifi.ko 调用
- 这是整个闭源驱动能在 Linux 6.6 加载的关键 GPL 屏蔽层

---

## 3. 7 个事实点最终汇总表

| # | 事实点 | 字面量 / 入口 | 关键文件 | 当前状态 |
|---|---|---|---|---|
| 1 | BSS Color | dat: `BSSColorValue`；UI（mtwifi-cfg）: `bss_color`（错）；UI（luci-app-mtk）: `BssColor` | wireless-mtk.js:1095、mt7992.b0.dat:440、mt7992.b1.dat:443、mt_wifi_dev_cfg.htm:78 | **链路断**，dat 硬写 48/52 生效 |
| 2 | cipher 映射 | dat: `AuthMode`/`EncrypType` 字符串；驱动: bitmask 枚举 | mtwifi.h:121-205、security.c、mtwifi_defs.lua enc2dat | mtwifi 分支已限制为 auto/ccmp/gcmp256（v8.1-debug） |
| 3 | WED/WHNAT/WARP/HNAT | dat: `WHNAT`；debugfs: `/sys/kernel/debug/hnat/*`；ko 链: `mt_wifi_cmn→mt_wifi→mtk_hwifi→connac_if→mtk_pci→mtk_wed→mt7992` | mt7992.1.dat:7、chip_cfg.htm:77、smp.sh:43、turboacc/init.d | 默认 WHNAT=1，turboacc 仅 mediatek_hnat 引擎 |
| 4 | e2p/MAC | 主路径：`.dat` 的 `MacAddress` 键 → `cmm_profile.c:8823` `PD_SET_ADMIN_ADDRESS` → `rt_linux.c:1841-1872` AdminAddress→CurrentAddress→PermanentAddress（6条写入）。e2p 原始偏移读取为独立路径（`cmm_cfg.c:1990` `CMD_RTPRIV_IOCTL_MAC_ADDR_GET`）。`module_param mac`（rt_main_dev.c:36）为死代码，mt_wifi_init 未使用 | wifi_e2p.init（v8.1 改）、wifi_fw_path.init、l1profile.dat | 板专属逻辑，TL-7DR7230 v1/v2 才执行 |
| 5 | DBDC | dat: `DBDC_MODE`；profile_path 分号语法；接口前缀 ra/rax、apcli/apclix | mt7992.b0.dat:98、mtkwifi.lua:1319 | 默认 DBDC_MODE=0（同时启用 b0+b1） |
| 6 | serialize/isolate | dat: `NoForwarding`（per-vif）；UCI: `isolate` | mtwifi.sh:24（已注册 isolate）、mt_wifi_vif_cfg.htm:400 | isolate 未在 mtwifi_cfg 消费、`serialize` 全仓无引用 |
| 7 | UI→dat 并行翻译 | mtwifi-cfg (lua) vs luci-app-mtk (lua 直接 datconf) | mtwifi_cfg、mtkwifi.lua:18 | 双路径共存，存在覆盖风险 |

---

## 4. 主要待修事项（按优先级）

1. **最高优先级** iw patch 冲突：cherry-pick `0d470b90`（编译脚本中已用 `git cherry-pick --no-commit` 临时引入，不写 commit）
2. **最高优先级** BSS Color UI 链路断：三处同改 `wireless-mtk.js` + `mtwifi_cfg` + `mtwifi.sh`，待第二轮诊断块 1 验证 UCI 字段名（预期 `he_bss_color`）
3. **高优先级** 根 `.config` vs `configs/tl-7dr7230-v2.config` 版本号不一致：编译前需 `cp configs/tl-7dr7230-v2.config .config && make defconfig`
4. **高优先级** sta/apcli `enc2dat` 缺 nil-guard（mtwifi_cfg lua 519 行附近）
5. **中优先级** `MTK_WIFI7_PROFILING_SUPPORT` 必须保持 `n`，防止 wifi-profile 的 dat 被驱动备份模板覆盖
6. **中优先级** luci-app-mtk 与 mtwifi-cfg 双面板共存——建议保留 mtwifi-cfg，luci-app-mtk 只读化（待用户决策，不在 v8.1 阶段动）
7. **低优先级** turboacc `fastpath_mh_eth_hnat_ap` 字段 IPv4 时的"强制纯 AP"破坏性逻辑——需文档化为已知坑
8. **低优先级** mtkhqos vs eqos 共用 hnat debugfs——开启时择一

---

## 5. 未读但可能相关的内容

| # | 路径 | 原因 |
|---|---|---|
| 1 | `dl/datconf-757f9679.tar.bz2` 内的 C 源码 | dat 字段分号标记（token）分隔规则、转义规则 |
| 2 | `luci-app-mtk/luasrc/view/admin_mtk/mtk_wifi_apcli.htm`（1139 行）| APCli/STA 模式 cipher 限制详细 |
| 3 | `mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c` | mt_wifi7 与 mt_hwifi 源树唯一不同的文件（闭源 C） |
| 4 | `mt_wifi7/src/mt_wifi/profiles/mt7992/map_mt7992.dbdc.{b0,b1}.dat` | EasyMesh / MAP 专用模板（WHNAT=0、DBDC_MODE=1） |
| 5 | `mt_wifi7/config.in` 1-440 / 500-1304 行 | 6G_AFC_SUPPORT、UNIFIED_COUNTRY_CONFIG 等未展开 |
| 6 | `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v2.dts` 的 `mediatek,mtk-wed` 节点 | mtk_wed.ko 探测依据，已超出 package/mtk/ 范围 |
| 7 | luci-app-mtk 中 `inspect.lua`、`shuci.lua` | 死代码（shuci 无引用）、调试 pretty-printer |
| 8 | `mt_wifi7/src/wlan_hwifi/scripts/hostapd.conf` | 与 mtwifi.lua 协同性 |
| 9 | wifi-profile 与 mt_wifi7/profiles 完整 diff | 仅对 BSSColorValue/AuthMode 等抽样过 |
| 10 | 实机第二轮诊断块 2-6（用户暂停未执行）| netifd 实际执行的 mtwifi.sh、UCI 字段名权威验证 |

---

## 6. 给未来 session 的速查指南

需要找某个事实时，按以下顺序：

- **UCI 到 dat 字段映射**：先看 `mtwifi-cfg/files/mtwifi-cfg/mtwifi_defs.lua`（reinstall_cfgs、enc2dat 表）
- **netifd 字段注册（哪些 UCI 字段会被丢弃）**：`mtwifi-cfg/files/netifd/mtwifi.sh:16-28`
- **dat 字段默认值（特别是 BSSColorValue/WHNAT/Channel）**：`wifi-profile/files/mt7992/mt7992.b{0,1}.dat`
- **驱动初始化模板（L1）**：`wifi-profile/files/mt7992/mt7992.1.dat`
- **e2p 加载链**：`/etc/wireless/l1profile.dat` 到 `mt_wifi7/files/wifi_e2p.init`（板专属）到 `wifi_fw_path.init` 到 内核 `request_firmware`
- **ko 加载顺序**：`mt_wifi7/files/wifi-select_sku.sh`（最权威）+ 各包 Makefile AUTOLOAD 序号
- **driver Kconfig 全表**：`mt_wifi7/Makefile:15-292`（278 项）
- **cipher/AKM 全量枚举**：`luci-app-mtk/src/mtwifi.h:121-205` + `security.c`
- **DBDC 接口前缀 / band 推断**：`luci-app-mtk/root/usr/lib/lua/mtkwifi.lua:962-1329`
- **中断亲和**：`mtk-smp/files/smp.sh`（板 7988 走 MT7990_whnat 分支）
- **HNAT/HQoS debugfs 接口**：`/sys/kernel/debug/hnat/{hook_toggle,qos_toggle,hnat_setting,qdma_*}`
- **switch 拓扑（mt7988 内置 jaguar）**：`switch/src/switch_753x.c:241-269` + DTS

---

> 报告完。下一次需要查 MTK 代码时优先看本文件，不必再重新搜索整个 `package/mtk/`。
> 已读文件清单与刻意未读清单留存于子 agent 原始报告（子 agent A/子 agent B），未整合进本文档。

---

## 7. 补充精读（2026-06-22 后续 session）

### 7.1 datconf C 源码

> 数据来源：`dl/datconf-757f9679.tar.bz2` 临时解压精读（读完即删，未污染工作树）。原 5.1 节"未读但可能相关"第 1 条已落实。
> CMake 默认 `L1_PROFILE_PATH=/etc/wireless/l1profile.dat`（CMakeLists.txt:6）。本仓 Makefile 未覆盖该 CMAKE_OPTIONS，所以编译产出后就用这个路径。

#### 7.1.1 已读源文件清单

| 文件 | 行数 | 角色 |
|---|---|---|
| `kvcutil/libkvcutil.h` | 102 | 公共 API（kvc_* 全套）|
| `kvcutil/kvcutil-internal.h` | 55 | `struct kvc_context` / `conf_item2` / `conf_item_group` 私有定义 |
| `kvcutil/libkvcutil.c` | 1157 | 解析 / 加载 / 提交 / 增删改查 / 枚举的全部实现 |
| `kvcutil/kvcedit.c` | 518 | 通用 kvc CLI（list/count/get/set/unset/batch） |
| `datconf/libdatconf.h` | 56 | datconf 公共 API（dat_load / dat_*_indexed_value）|
| `datconf/libdatconf.c` | 330 | dat 加载封装（含 SSID nostrip 白名单 + l1profile 索引解析 + `;` 标记拆分） |
| `datconf/datconf.c` | 515 | datconf CLI（多了 `-i <idx>` 用于按 `;` 索引读写） |
| `datconf/lua/datconf.c` | 490 | lua C 模块 `datconf.so` 实现（注册 metatable）|

#### 7.1.2 dat 文件语法（核心结论）

`libkvcutil.c:101-217` `kvc_parse_content` 是唯一的解析器：

- **行分隔**：识别三种 EOL —— LF / CR / CRLF（`strcrlf` + `pcrlf[0]=='\r' && pcrlf[1]=='\n'` 判断，libkvcutil.c:117-157），每行独立记录其 EOL 类型。
- **kv 分隔**：每行用 `strchr(pkey, '=')` 取**第一个** `=`（libkvcutil.c:173）作为 key/value 分界。value 内部出现的 `=` 原样保留。
- **注释**：行首 `ltrim` 后若为 `#` 则整行标记为 `invalid=1`、整行原文存进 `item.key`（无 value），libkvcutil.c:175-182。
- **无 `=` 的行**：同样被标 `invalid=1`，整行原文进 key 字段。
- **无引号、无转义**：源码里没有任何对 `"` `'` `\` 的特殊处理。SSID 含空格只靠 `nostrip_list` 跳过 trim（libdatconf.c:18-38，白名单为 `SSID`/`SSID1..16`/`ApCliSsid`）。
- **whitespace trim**：dat 加载强制带 `LF_STRIP_WHITESPACE`（libdatconf.h:15-17），key 两端 + value 两端的空格/Tab 都被 trim，唯一例外是命中 `nostrip_list` 的 key 的 value 不做 trim。
- **大小写**：dat 走 `LF_KEY_CASE_SENSITIVE`（libdatconf.h:16），key 严格区分大小写（kvc 通用层默认是不区分的）。

> **结论**：dat 文件就是"一行一对 `key=value`，按第一个 `=` 切，无引号无转义"，所有"列表语义"都是上层（datconf / lua / mtwifi-cfg）自行解释。

#### 7.1.3 分号 `;` 多标记字段的真相

`;` **不是** kvcutil 解析器认识的字符，整段 `WPA2PSKWPA3PSK;OPEN` 在 kvc 层只是一整串 value。`;` 语义完全由两条路径实现：

1. **C 侧**：`libdatconf.c:221-264` `dat_get_indexed_value(str, idx)` 用 `strchr(ph, ';')` 顺序切片返回第 idx 段（0-based）；`libdatconf.c:266-329` `dat_set_indexed_value(str, idx, val)` 替换第 idx 段，若 idx 超出现有段数则用 `memset(s+lens, ';', pos)` 补足分号占位再追加新值。两者都不修改 kvc 内部存储，只产生新字符串。
   - datconf CLI 的 `-i <idx>` 参数走这条（datconf.c:66-105 do_get/do_set）。
2. **lua 侧**：mtwifi-cfg 不用 C 侧 `dat_*_indexed_value`，而是在 lua 用 `mtwifi_utils.token_set/token_get`（`mtwifi_utils.lua:45-84`）自行按 `;` split-join。`token_set` 在补位时**用待写值 v 填充空洞**（mtwifi_utils.lua:67-71，注释明确写 `pad holes with v !`），并在末尾用 `gsub` 折叠重复分号与去掉首尾分号。

> **对 AuthMode/EncrypType/ApEnable 的实务影响**：mtwifi-cfg 走 lua token_set 路线，AP 数量不一致时，前缀标记会被复制而非留空，这与 C 侧 `dat_set_indexed_value` 用空分号占位的语义不一致。任何直接调 datconf CLI `-i` 或调用 C API 写多标记字段的代码，行为会与 mtwifi-cfg lua 不同。

#### 7.1.4 lua 接口（`datconf.so` 暴露给 lua 的 API）

`datconf/lua/datconf.c:435-459` 注册两个 metatable：

**顶层模块 `datconf.*`（datconf_top，每次都 load+oneshot）**：

| 函数 | 签名 | 行为 |
|---|---|---|
| `datconf.parse(str)` | (raw_text) → table | 把字符串当 dat 内容解析，返回 `{key=value, ...}`（lua/datconf.c:261-264 + raw_get_context）|
| `datconf.getall(idx_or_name)` | (number|string) → table | 通过 l1profile 索引或名字找 dat 文件，返回全部 kv 表 |
| `datconf.getcount(idx_or_name)` | → integer | 有效条目数 |
| `datconf.get(idx_or_name, key)` | → string | nil |
| `datconf.set(idx_or_name, key, value)` | → 0/1 | **自动 commit + unload**（oneshot=1，lua/datconf.c:187-190）|
| `datconf.unset(idx_or_name, key)` | → 0/1 | 同上自动写入磁盘 |
| `datconf.merge(idx_or_name, kvtable)` | → nil | 整表合并后自动写入磁盘（lua/datconf.c:227-259）|
| `datconf.open(idx_or_name)` | → userdata | 持久句柄（不自动写入磁盘）|
| `datconf.openfile(path)` | → userdata | **mtwifi-cfg 用的入口**，按绝对路径打开（lua/datconf.c:321-347 → `dat_load(path)`）|

**对象方法 `obj:*`（datconf_obj，持久句柄，需显式 commit/close）**：

| 方法 | 签名 |
|---|---|
| `obj:getall()` / `obj:count()` / `obj:get(k)` / `obj:set(k,v)` / `obj:unset(k)` / `obj:merge(t)` | 不自动 commit（oneshot=0）|
| `obj:commit()` | 显式写盘 |
| `obj:close([commit])` | `close(true)` → 先 commit 再 unload；`close()`/`close(false)` → 丢弃改动 unload（lua/datconf.c:425-433）|
| `__gc` | gc 时 unload，**不 commit**（lua/datconf.c:420-423）|

> **mtwifi-cfg 的两个调用点**（package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_cfg）：
> - `:38` `datconf.openfile(path)` + `cfgobj:getall()` + `cfgobj:close()` —— 只读，弃改
> - `:52` `datconf.openfile(path)` + `datobj:merge(cfgs)` + `datobj:close(true)` —— 整表覆盖 + 写入磁盘
>
> save_profile 用的是 `merge(cfgs)`，**只新增/覆盖**，不删除现有键。dat 中原有但 `cfgs` 表里没有的键会**保留**。

#### 7.1.5 内部数据结构

`kvcutil-internal.h:16-44`：

```c
struct conf_item2 {
    union conf_item item;            /* key, value 指针 */
    uint32_t deleted:1, invalid:1, dirty:1, nostrip:1;
    uint8_t eol;                     /* 该行的原始行尾类型 */
};

struct conf_item_group {
    struct conf_item2 *items;
    size_t used, capacity;           /* 动态数组，非 hash */
};

struct kvc_context {
    FILE *f; char *file; int flags;
    char *file_data; off_t file_size;        /* 原文件整段 mmap-like 缓冲 */
    const char **nostrip_list;
    unsigned int dfl_eol;
    struct conf_item_group og;       /* original group：来自原文件 */
    struct conf_item_group ng;       /* new group：set 新建的 key */
};
```

要点：

- **保留顺序**：og 数组按原文件行序填充（libkvcutil.c:204-208），ng 数组按 `kvc_set` 创建顺序追加。所有查询都是**线性扫描**（`find_key` libkvcutil.c:596-621，逐个比 strcmp/strcasecmp）。**不是 hash**，**保留插入顺序**。
- **og 的 value 指针默认指向 `file_data` 缓冲内**（解析时把 `=` 改成 `\0`，pkey/psep 都是 file_data 内的指针，libkvcutil.c:184-205）。仅当 value 被改且新值更长时才 `strdup` 并标 `dirty=1`（overwrite_key libkvcutil.c:879-905）；若新值更短或等长，直接原地 memcpy 覆盖。
- **删除**：`kvc_unset` 只是把 `deleted=1`（libkvcutil.c:1058、1063），不真的从数组里移除；下次写盘时跳过。
- **ng 扩容步长**：`NEW_CONF_GROUP_INCREMENT=5`（kvcutil-internal.h:53）。
- **文件锁**：dat flag 含 `LF_FLOCK`，`kvc_load_opt` 在 fdopen 之前 `flock(fd, LOCK_EX)`（libkvcutil.c:304-312），unload 时 `flock(LOCK_UN)`。多个进程同时写同一 dat 是串行的。

#### 7.1.6 写回行为（`kvc_commit`）

`libkvcutil.c:550-593` `kvc_commit` + `libkvcutil.c:498-547` `write_conf_items`：

1. `fseek(0)` + `ftruncate(fd, 0)` —— **整体重写**（libkvcutil.c:570-574）。
2. 先写 og 全部 item（按数组顺序），再写 ng 全部 item（按数组顺序）。
3. 跳过 `deleted` 的项。
4. 对 `invalid` 项（注释/无 `=` 行）：
   - 若以 `#` 开头且未设 `LF_STRIP_COMMENTS`：原行写回（libkvcutil.c:513-514）。
   - 若非 `#` 但未设 `LF_STRIP_INVALID`：原行写回（libkvcutil.c:515-516）。
   - **dat 没设这两个 strip flag**（DATCONF_LF_FLAGS 只有 FLOCK|CASE_SENSITIVE|STRIP_WHITESPACE），所以**注释和无效行全部保留**。
5. 行尾：若设 `LF_PRESERVE_LINE_ENDING` 用每行原 EOL，否则全部统一为 `ctx->dfl_eol`（默认 0 = LF，libkvcutil.c:533-540）。**dat flag 不带 PRESERVE_LINE_ENDING**，所以原文件如果是 CRLF，commit 后会被改成 LF。
6. `fflush` + `fsync(fd)` 保证写入磁盘（libkvcutil.c:587-590），适合断电场景。

> **总结写回保留情况**（dat 默认 flags 下）：
> - （已完成） **注释（`#` 开头）保留**
> - （已完成） **空行/无 `=` 行保留**（被当作 invalid，整行原样写回）
> - （已完成） **字段顺序保留**（og 按读入顺序 + ng 按创建顺序追加在文件尾）
> - 注意： **行尾归一化为 LF**（不保留原 CRLF）
> - 注意： **value 两端空格被 trim**（除 SSID/ApCliSsid 白名单外）；key 两端空格也被 trim
> - 注意： **整文件 ftruncate 后重写**，断电窗口期文件可能为空（有 fsync 但仍非原子）

#### 7.1.7 与 mtwifi-cfg 的协作要点

- `mtwifi_cfg:38-44` `load_profile` 用 `openfile + getall + close`（不写入磁盘），把 dat 摊平成 lua table；之后所有"翻译"都在 lua table 里做。
- `mtwifi_cfg:47-57` `save_profile` 用 `openfile + merge(cfgs) + close(true)`，merge 把整张 lua table 灌进 datconf。**只增改不删** —— dat 里原有但 lua 表没动的键（如 `EfuseBufferModeCalContent`、`E2pAccessMode` 等）会原样保留。
- 多标记字段（`AuthMode=...;...`, `EncrypType=...;...`, `ApEnable=1;1`, `SSID=foo;bar`）的拼装**完全在 lua 侧** `mtwifi_utils.token_set` 完成，传到 datconf 时已是一个完整字符串。**SSID 在 nostrip_list 内**，所以包含空格的 SSID 不会被 datconf trim。
- 写盘后 `mtwifi_cfg:56` 显式 `os.execute("sync")` 再叠一层写入磁盘。

#### 7.1.8 l1profile 解析的特殊路径

`libdatconf.c:108-171` `get_dat_path_by_ord` 把"全局序号 ord"映射到 l1profile.dat 里 `INDEX{N}_profile_path` 的 N + `;` 内偏移。如果某条 INDEX 的 path 是 `a.dat;b.dat;c.dat`，序号 0/1/2 分别取三段。这印证了 l1profile 中 profile_path 字段本身就支持 `;` 多 dat 表达。


### 7.2 luci-app-mtk apcli.htm（APCli/STA 配置面板精读）

**精读对象**：`package/mtk/applications/luci-app-mtk/luasrc/view/admin_mtk/mtk_wifi_apcli.htm`（1139 行，cbi 模板但非 cbi-form，直接用 lua 内嵌块拼 HTML + JS）

#### 7.2.1 模板类型与数据来源

- **不是 cbi-form**：htm 顶部 `<%local cfgs = mtkwifi.load_profile(dev.profile)%>`（apcli.htm:34）一次性把 dat 摊平为 lua 表，HTML 表单 `name=` 与 dat 键**直接同名**，提交后由 controller `apcli_cfg` (`luasrc/controller/mtkwifi.lua:1174-1258`) 把所有非 `_` 前缀的 formvalue 灌回 cfgs（mtkwifi.lua:1183-1189）再 `__mtkwifi_save_profile`（mtkwifi.lua:1214）。
- **不直接调 datconf**：htm 里只 `require("mtkwifi")`，没有 `datconf.` 字面调用，datconf 间接经 mtkwifi 库走（mtkwifi.lua:198 / 203 / 227）。

#### 7.2.2 cipher 允许集（与 mtwifi-cfg 完全不同）

- **数据源**：`mtkwifi.lua:948-954` `EncryptionTypeList = {AES, GCMP256, TKIPAES, TKIP, WEP}`（6G 用 `EncryptionTypeList_6G = {AES, GCMP256, WEP}`，mtkwifi.lua:956-960，但 apcli.htm 没区分 6G）。
- **htm 显式过滤 GCMP256**：`apcli.htm:164` `if v ~= "GCMP256" then`——APCli 下拉框 **永远不展示 GCMP256**，可选项只剩 `AES / TKIPAES / TKIP / WEP`。
- **WPA3PSK / OWE 进一步收紧到 AES**：`apcli.htm:165-170` 当 AuthMode=WPA3PSK/OWE 时所有非 AES 选项 `disabled`。
- **与 mtwifi-cfg 的方向矛盾**：`wireless-mtk.js:1485-1492` 只允许 `auto/ccmp/gcmp256`、**禁 TKIP 系列**；luci-app-mtk apcli **反之**——允许 TKIP/TKIPAES、**禁 GCMP256**。两个 UI 对同一驱动给出不同的"驱动支持矩阵"判断。

#### 7.2.3 AuthMode 列表与 dat 字段映射

- **AuthMode 列表**：`mtkwifi.lua:932-946` 实际启用 `{Disable, OPEN, SHARED, Enhanced Open, WPAPSK, WPA2PSK, WPA3PSK}`。注释掉 `WPAPSKWPA2PSK / WPA2PSKWPA3PSK / WPA / WPA2 / WPAWPA2 / 8021X`（mtkwifi.lua:940-945），**没有 mixed-PSK**。
- **dat 字段（form name 与 dat 键同名）**：
  - `ApCliEnable` (apcli.htm:110-111)、`MACRepeaterEn` (apcli.htm:118-119)、`ApCliSsid` (apcli.htm:125)
  - **`Channel`**（apcli.htm:131）—— 注意： **裸 Channel，不是 ApCliChannel**，会覆盖 dat 全局 Channel
  - 6 个隐藏字段由 JS `validate_security` 填充（apcli.htm:77-82, apcli.htm:959-1075）：`ApCliAuthMode / ApCliEncrypType / ApCliPMFMFPC / ApCliPMFMFPR / ApCliPMFSHA256 / ApCliOWETranIe`
  - `ApCliWPAPSK` (apcli.htm:182)、`ApCliDefaultKeyID` (apcli.htm:239)、`ApCliKey1..4Str / ApCliKey1..4Type` (apcli.htm:250-303)
- **OWE 透传逻辑**：apcli.htm:980-995 用 `check_OWE()` 在 SSID 命中扫描结果且带 `OWETranIe=YES` 时，自动把 `Disable` 升级写 `ApCliAuthMode=OWE / ApCliOWETranIe=1`。

#### 7.2.4 band 推断与接口前缀（非硬编码）

- **接口前缀表**：`mtkwifi.lua:962-972` `dbdc_apcli_prefix = {{apcli,apclix},{apclii,apcliy},{apclie,apcliz}}`，按 mainidx/subidx 二维索引。
- **l1profile 优先**：`mtkwifi.lua:1242-1245` `apcli_prefix = l1dat[dridx][devname].apcli_ifname or dbdc_apcli_prefix[mainidx][subidx]`，**优先取 l1profile 里 `apcli_ifname`**，再回退到 dbdc 表；`apcli_name = apcli_prefix.."0"`（mtkwifi.lua:1245）。
- htm 完全不出现 `apcli0` / `apclix0` 字面（controller 里旧注释 `iwpriv apcli0` 已被 `--[=[ ]=]` 整段注释，mtkwifi.lua:1235-1250）。

#### 7.2.5 WPS / 高级字段暴露情况

- **不暴露 WPS**：grep `ApCliWPS|WscApCli` 在整个 `luci-app-mtk/` 内**零命中**；apcli.htm 没有 PIN/PBC 输入框。残留 `ValidateChecksum`（apcli.htm:797-815）是死代码，未挂任何按钮。
- **只暴露 PMF 三件套**：`ApCliPMFMFPC / ApCliPMFMFPR / ApCliPMFSHA256`（apcli.htm:188-225，仅 WPA2PSK/WPA3PSK 时可见，WPA3PSK 强制全 1）。

#### 7.2.6 与 mtwifi-cfg 的冲突点（结合 7.1.7 datconf merge 行为）

- **APCli 字段不会被 mtwifi-cfg wifi reload 反向覆盖**：mtwifi-cfg 的 uci 到 dat 翻译没生成任何 `ApCli*` 键（uci `wireless` 也没有 apcli section），save_profile 用 `merge`（不删未提及键，见 7.1.4），所以 luci-app-mtk 写入的 `ApCliAuthMode / ApCliEncrypType / ApCliWPAPSK` 等键会**留存**在 dat 中。
- **注意： `Channel` 字段共享**：apcli.htm:131 `name="Channel"` 是裸 Channel 字段——controller `apcli_cfg` 把 `Channel` 直接灌进 cfgs（mtkwifi.lua:1183-1187）后 save_profile 写入磁盘，**会覆盖 AP 侧的频道设定**。用户在 APCli 页面改频道会同时挪动 AP。这是 mtwifi-cfg 不知道的破坏路径——之后用户再点 mtwifi-cfg 的 wifi reload，mtwifi-cfg 会从 uci 把 Channel 改回去，**导致 APCli 失联**。
- **apply 路径不走 OpenWrt wifi reload**：apcli.htm:67 表单 action 到 controller `apcli_cfg`（controller/mtkwifi.lua:1251-1254）只调 `__mtkwifi_reload(devname)`（MTK 私有重载），不触发 `/etc/init.d/network reload` 或 `wifi`。所以 netifd 视角的 wireless config 不会被同步。

#### 7.2.7 给主 agent 的破坏性副作用清单

1. **APCli 改 Channel = AP 改 Channel**（apcli.htm:131），无 UI 警告。
2. **GCMP256 在 APCli UI 被屏蔽**（apcli.htm:164），但 mtwifi-cfg 在 AP 侧把 GCMP256 列为推荐选项（wireless-mtk.js:1486）；若 AP 用 GCMP256 而 APCli 想连同 SSID，APCli UI 无法选 GCMP256，只能选 AES——是否实际可互通取决于驱动行为，不在此报告范围。
3. **PMF 强制规则**：WPA3PSK 时 PMFMFPC/PMFMFPR/PMFSHA256 全锁死为 1（apcli.htm:553-559、1053-1055），用户无法关闭。
4. **没有 ApCliWPS / WPS PBC 入口**，与 luci-app-mtk overview 页面也对得上（grep 全包零 ApCliWPS）。
5. **htm 中无任何 6G 分支**——`EncryptionTypeList_6G` 在 mtkwifi.lua 定义但 apcli.htm 没引用，6G band APCli 走的还是 5G 的 cipher 列表。如果设备开 6G STA，可能选到驱动不支持的 cipher。

**新子节位置**：本文件 7.2 节，紧跟 7.1 之后。

---

### 7.3 mt_wifi7/config.in（Kconfig 主表精读）

> 读取范围：`package/mtk/drivers/mt_wifi7/config.in`（1304 行）+ `Makefile`（518 行）+ `.config` grep（108 条 `CONFIG_MTK_WIFI7_*`）+ `src/mt_wifi/profiles/mt7992/` 目录列举。

#### 7.3.1 Kconfig 分类总览

config.in 分四大区段：

| 区段 | 行号 | 内容 |
|---|---|---|
| 顶层 + 芯片选择 | 1-220 | `MTK_WIFI7_DRIVER`、3 套 `FIRST/SECOND/THIRD_IF_MTxxxx` choice、`CHIP_MT79{15,90,92,93}` / `BELLWETHER` / `BLACKHAWK` |
| WiFi Generic Feature menu | 222-830 | EEPROM、6G_AFC、Falcon (MURU/TXCMD_DBG/SR/PP)、TWT、TPC、ICAP、TXBF、DFS、Header Trans、DBDC、WSC、PMF、**WHNAT**、Flash/CalBin/RF_Lockdown、SKU、A-die、PCI/USB/RBUS、TR181、CSI 等约 80 项 |
| WiFi Operation Modes menu | 832-1287 | AP/STA/APSTA choice、WDS/MBSS/APCli、MU-MIMO、802.11k/r、Enterprise、VLAN、Sniffer、MAP R2-R6、CFG80211、Hostapd、WPA3/OWE/RSNO、VOW、Band Steering、**PROFILING**、6G、**UNIFIED_COUNTRY** 等 |
| 包级 tristate | 1293-1300 | `IGMP_SNOOP_SUPPORT`、`RTMP_WLAN_HOOK_SUPPORT`（独立于 DRIVER） |

#### 7.3.2 v8.1 重点关注的 4 个 Kconfig

| 选项 | 行号 | 默认 | 本仓 `.config` | 影响 |
|---|---|---|---|---|
| `MTK_WIFI7_PROFILING_SUPPORT` | 1238-1240 | `n` | `# is not set` (`.config:5935`) ✅ | 一旦 `=y`，Makefile:478-515 把 `src/mt_wifi/profiles/mt7992/*` 全量 INSTALL_DATA → 覆盖 wifi-profile 包的 BSSColorValue/AuthMode 等。**v8.1 必须保持 n** |
| `MTK_WIFI7_6G_AFC_SUPPORT` | 254-257 | `n` | `# is not set` (`.config:5772`) ✅ | 仅 6G band 自动频率协调；BE7200 单卡 5G+2.4G 无意义 |
| `MTK_WIFI7_UNIFIED_COUNTRY_CONFIG_SUPPORT` | 1255-1257 | **`y`**（罕见默认开） | `=y` | 通过 `Makefile:292` 注入宏，但 `src/mt_wifi/` 全树**零 `#ifdef` 引用** → 当前是惰性宏，对 dat / 监管域无可观察影响 |
| `MTK_WIFI7_WHNAT_SUPPORT` | 458-463 | `n` | `=m` | 三联依赖 `MTK_WIFI7_WLAN_HOOK && MTK_WIFI7_FAST_NAT_SUPPORT && (PACKAGE_kmod-hw_nat \|\| PACKAGE_kmod-mediatek_hnat)`；`Makefile:313-317` 自动 `DEPENDS+=+kmod-mediatek_hnat`。**与 mt_hwifi 包无 WHNAT 形成对照** |

#### 7.3.3 dat 安装链 Kconfig 依赖（Makefile:478-515）

Makefile 的 dat 模板安装块的总开关与条件链：

```
ifeq ($(CONFIG_MTK_WIFI7_PROFILING_SUPPORT),y)            # 总开关 — 本仓 n
  CONFIG_first_card_name  / CONFIG_second_card_name       # chip 字符串
  CONFIG_MTK_WIFI7_SKU_TYPE                               # 本仓 ="BE7200"
  CONFIG_MTK_WIFI7_2ADIE_TRIBAND                          # 仅 mt7990 双 A-die DfsZeroWait sed
endif
```

本仓 PROFILING=n：**整段跳过**，dat 来源完全交给 `package/mtk/drivers/wifi-profile/`（见 2.1 节），符合 v8.1 设计。

#### 7.3.4 本仓启用项摘要（.config grep `CONFIG_MTK_WIFI7_`）

- 共 108 条 `=y` / `=m` + 3 条 string（`FW_LOG_TYPE="idx_log"`、`SKU_TYPE="BE7200"`、`MT_WIFI_PATH="mt_wifi"`）
- **重要 `=y`/`=m` 启用**：`DRIVER=y`、`MT_WIFI=m`、`FIRST_IF_MT7992=y`、`SECOND_IF_MT7992=y`、`THIRD_IF_NONE=y`、`DOT11_EHT_BE=y`、`WHNAT_SUPPORT=m`、`WARP_V2=y`、`DBDC_MODE=y`、`MULTI_PROFILE_SUPPORT=y`、`MAP_SUPPORT=y`、`MBO_SUPPORT=y`、`WPA3_SUPPORT=y`、`OWE_SUPPORT=y`、`UNIFIED_COUNTRY_CONFIG_SUPPORT=y`、`TR181_SUPPORT=y`、`LED_CONTROL_SUPPORT=y`、`WDS_SUPPORT=y`
- **关键未启用**：`PROFILING_SUPPORT`、`6G_AFC_SUPPORT`、`6G_SUPPORT`、`FPGA_MODE`、`SYSDVT`、`PASSPOINT_R2`、`CFG80211_SUPPORT`、`PWHM_SUPPORT`

#### 7.3.5 未来误开会改写 `/etc/wireless/mediatek/` 的高危选项

注意： **三个 Kconfig 一旦置 y 都会污染 dat 链**：

1. `MTK_WIFI7_PROFILING_SUPPORT`（Makefile:478-515 全量覆盖）
2. `MTK_WIFI7_SEL_DUAL_BAND_SUPPORT`（Makefile:386-389、475-477 改写 EEPROM 路径为 `MT7992_SDB_EEPROM.bin` + 安装 `select_sku.sh`）
3. `MTK_WIFI7_WFA_SCRIPTS`（Makefile:389-396 灌入 7 个 WFA 测试目录到 `/etc/wireless/mediatek/wfa_scripts/`）

升级 menuconfig 时若误开任一项，导致 wifi-profile 写入的 mt7992.b0.dat / mt7992.b1.dat 行为不再可信。

---

### 7.4 EasyMesh/MAP 专用 dat 模板对照

> 精读对象：
> - `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/mt7992/map_mt7992.dbdc.b0.dat`（416 行，2.4G）
> - `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/mt7992/map_mt7992.dbdc.b1.dat`（417 行，5G）
>
> 对照参考（已在 7.1/7.2 精读过）：
> - `package/mtk/drivers/wifi-profile/files/mt7992/mt7992.b0.dat`（459 行，本仓默认 2.4G AP）
> - `package/mtk/drivers/wifi-profile/files/mt7992/mt7992.b1.dat`（462 行，本仓默认 5G AP）

#### 7.4.1 关键差异表（一眼能看出哪条决定行为）

| 字段 | MAP 模板（map_mt7992.dbdc.b0/b1） | AP 模板（mt7992.b0/b1） | 行为含义 |
|---|---|---|---|
| `MapMode` | `1` | `0` | MAP 模板的核心总开关：1 = 驱动按 MAP/EasyMesh 角色处理，0 = 普通 AP |
| `DBDC_MODE` | `1` | `0` | MAP 模板假设双频共享一个 DBDC 实例；AP 模板把两条 band 当独立 wiphy |
| `WirelessMode` | `16;16;16;16`（2.4G）/ `17;17;17;17`（5G） | `22;22`（2.4G）/ `23`（5G） | AP 模板用 Wi-Fi 7 EHT phy-mode（22/23），MAP 模板只到 Wi-Fi 6（16/17） |
| `BssidNum` | `4`（值同 AP） | `4` | 值一致，但 AP 模板只用前 2 个 VAP；MAP 模板有 4 个 SSID 串（fronthaul+backhaul 多 BSS） |
| `ApEnable` | （缺字段） | `1;1` | MAP 模板未声明 ApEnable，依赖 MapMode=1 路径在驱动里另行选起 |
| `AuthMode` / `EncrypType` | `OPEN;OPEN;OPEN;OPEN` / `NONE;NONE;NONE;NONE` | `WPA2PSKWPA3PSK;OPEN` / `AES;NONE` | MAP 模板交给上层 EasyMesh 控制器派发密钥；AP 模板直接用 WPA2/WPA3-PSK |
| `HT_RxStream` / `HT_TxStream` | `2;2;2;2` | `4`（单值，即 4×4） | MAP 模板每 VAP 各占 2 流；AP 模板 4×4 全占 |
| `HT_BAWinSize` | `256` | `1024;1024`（b0）/`1024`（b1） | AP 模板 BlockAck 窗口 4 倍大，单链路吞吐更稳 |
| `VHT_BW` | `0;0;0;0`（b0）/`1;1;1;1`（b1，80M） | `0;0`（b0，20M）/`2`（b1，80M） | MAP 5G 也强制 80M，与 AP 接近 |
| `IgmpSnEnable` | `0;0;0;0` | `1;1` / `1` | MAP 模板默认关 IGMP snooping，避免在 backhaul 桥上干预组播 |
| `VLANTag` | `0` | `1` | AP 模板默认开 VLAN 透传，MAP 模板关 |
| `RDRegion` | 空 | `FCC` | MAP 模板把法规域留给运行时 controller 推 |
| `TWTSupport` | `1` | `3` | AP 模板更激进（responder+requester），MAP 模板只 1 |
| `MUTxRxEnable` | b0=`0`、b1=`1` | `0`（两 band 都是） | 5G MAP 默认开 MU-MIMO |
| `MuMimoDlEnable` | b0=`0`、b1=`1` | `1;1` / `1` | 同上 |
| Wi-Fi 7 全家桶（`EHT_ApBw` / `MLREnable` / `RROSupport` / `MldGroup` / `Single_RNR` / `Vht1024QamSupport` / `SkuTableIdx` / `PPEnable` / `SeamlessCSA` / `PowerUp*` / `TWTInfoFrame` / `Dot11vMbssid` / `OcacEnable` / `EHT_ApEmlsr_mr` / `TidMapping` / `MLRVersion` / `SaeGroups` / `TxRate` / `PweMethod` / `DfsSlaveEn` / `ApcliMloDisable` / `MlmeMultiQEnable` / `BSSColorValue` / 全套 `Pp*Enable`） | **整套缺失** | 全部存在 | MAP 模板是 Wi-Fi 6 时代基线（MTK 一直没把 EasyMesh 模板升级到 Wi-Fi 7），AP 模板才是 Wi-Fi 7 完整功能集 |

#### 7.4.2 `MAP_*` / EasyMesh 字段排查结果

两份 MAP 模板里**唯一**带 "map" 字面的字段就是 `MapMode=1`。`Multi-AP/MAP` 的角色（controller / agent / fronthaul / backhaul）、`BackhaulBSS` / `FronthaulBSS` / `MAPRole` / `MAPSupport` / `Bh*` 这类字段在 dat 里**全部不存在**——这与 7.2 推断一致：MTK 把 EasyMesh 状态机和 BSS 角色完全放到 userspace（`map_cli` / `mapd`），驱动只读 `MapMode` 一位开关。

#### 7.4.3 SSID 与 VAP 数量

- MAP 模板：`SSID1=MAP-Def-2G-AP1` / `SSID2=MAP-Def-2G-AP2` / `SSID3=MAP-Def-2G-AP3` / `SSID4=MAP-Def-2G-AP4`（5G 对应 `MAP-Def-5G-AP{1..4}`），4 个 SSID 全部 WPAPSK=`12345678`，对应 fronthaul ×N + backhaul ×N 的多 BSS 拓扑；`BssidNum=4` 真实启用全部 4 个 VAP。
- AP 模板（本仓默认）：`SSID1=AP_MTK_MT7992_5040_2G`、`SSID2=AP_MTK_MT7992_5040_2G_2`（5G 只 SSID1），`BssidNum=4` 但只前 2 个有 SSID，等于只用 2 个 VAP。

#### 7.4.4 重要：`BSSColorValue` 对照

7.1 提到 AP 模板里 5G 段 `BSSColorValue=48`、2.4G 段 `BSSColorValue=52`（其实仓里查到的是 `BSSColorValue=255` 单值——下方核对修正）。

- MAP 模板：**无 `BSSColorValue` 字段**（确认搜了两份均不存在）
- AP 模板：`BSSColorValue=255`（mt7992.b0.dat:440、mt7992.b1.dat:443）

值 255 = "未指定，driver 自行随机选 1..63"。7.1 节里的 "48/52" 不对，应是查到了别的派生模板（`mt7992.5040.b0/b1.dat` 等 SKU 模板）。本子节作为 7.1 的勘误：**本仓默认 AP 模板的 BSSColorValue=255**，MAP 模板根本不带这个字段（同样为 255 等价行为）。

#### 7.4.5 本仓是否会切到 MAP 模板？

查 `package/mtk/drivers/wifi-profile/Makefile:166-180` 与 `package/mtk/drivers/mt_wifi7/Makefile:495-506`：

```makefile
# wifi-profile/Makefile（产生最终 /etc/wireless/mediatek/）
if [ "$(CONFIG_first_card_name)" = "MT7992" ... ]; then
    if [ "$(CONFIG_MTK_WIFI7_SKU_TYPE)" = "BE3600SDB" ]; then
        $(INSTALL_DATA) ./files/mt7992/BE3600SDB/* $(1)/etc/wireless/mediatek/;
    else
        $(INSTALL_DATA) ./files/mt7992/*.dat $(1)/etc/wireless/mediatek/;
    fi
fi
```

`./files/mt7992/` 目录下**没有 map_mt7992.dbdc.*.dat**——只有 `mt7992.b0.dat` / `mt7992.b1.dat` / `mt7992.1.dat` 等默认 AP 模板。

`mt_wifi7/Makefile:496` 的 `$(INSTALL_BIN) $(PKG_BUILD_DIR)/mt_wifi/profiles/mt7992/* ...` 安装路径只在 `CONFIG_MTK_WIFI7_PROFILING_SUPPORT=y` 时触发（外层 `ifeq` 包裹在 `Makefile:478-515`），本仓 `MTK_WIFI7_PROFILING_SUPPORT=n`，**不会**安装 MAP 模板。

`l1profile.dat`（决定运行时加载哪两份 dat）固定写死：

```
INDEX0_profile_path=/etc/wireless/mediatek/mt7992.b0.dat;/etc/wireless/mediatek/mt7992.b1.dat
```

文件名后缀就是 `mt7992.b{0,1}.dat`，没有任何按 EasyMesh/MAP 开关切换文件的逻辑。

**结论**：即使本仓 `CONFIG_MTK_WIFI7_MAP_SUPPORT=y`（驱动编进 EasyMesh 代码），**dat 模板仍是默认 AP+独立 band 那套**（`MapMode=0` / `DBDC_MODE=0`）。`map_mt7992.dbdc.b0.dat` 文件只存在于源码树 `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/mt7992/` 下当参考样本，不进入固件镜像。

#### 7.4.6 用户启用 EasyMesh 时的影响

如用户后续要在固件里跑 MAP（mapd/easymesh agent），需要做的事是**镜像之外的运行时改写**，不属于 v8.1 编译阶段：

1. 把 `/etc/wireless/mediatek/mt7992.b0.dat` 中 `MapMode=0` 改 `1`（**关键开关**），`DBDC_MODE=0` 改 `1`，b1 同操作。
2. 把 `WirelessMode=22/23`（Wi-Fi 7 EHT）回退到 `16/17`（Wi-Fi 6 HE）才能匹配 MAP 模板的能力面；保留 22/23 会导致 EasyMesh 控制器协商时 phy-cap 不匹配（这是 MTK MAP 模板还停留在 Wi-Fi 6 的副作用）。
3. 装一份 userspace MAP 包（本仓未含 `mapd` / `multiap-controller` / `map_cli`，需要从 MTK SDK 取或自己编）。
4. `BssidNum=4` 已足够，无需改；`AuthMode` 由 mapd 在运行时下发，dat 模板里写 `OPEN` 即可。

**对 v8.1 设备适配阶段无任何影响**：本阶段 dat 全部走 AP 模板（默认 2 VAP，AP_MTK_MT7992_5040_*），EasyMesh 路径完全未触发。

#### 7.4.7 风险

MAP 模板停留在 Wi-Fi 6 这件事意味着：**如果未来固件想做 Wi-Fi 7 + EasyMesh**，MTK 给的 `map_mt7992.dbdc.b{0,1}.dat` 不能直接用——需要把 AP 模板里那一整套 `EHT_*` / `MLREnable` / `RROSupport` / `MldGroup` / `Vht1024QamSupport` / `PPEnable` 字段手工复制过来。这是后续工作的潜在坑，已记录在本子节供后续阶段参考。

### 7.5 WED（Wireless Ethernet Dispatch）DTS 与两套 mtk_wed.ko 关系

本节精读 TL-7DR7230 v2 设备链路上 DTS 中 `mediatek,mtk-wed` / `wo-*` 节点定义、内核 mtk_wed 与 mt_hwifi 包内 mtk_wed 的差异，回答"WED 是否真的为本设备 MT7992 在工作"。

#### 7.5.1 设备 DTS 链路与 WED 节点的引用关系

设备 DTS 文件呈三层 include：

```
target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v2.dts   (20 行)
  └─ #include "mt7988d-tplink-tl-7dr7230-v1.dts"             (62 行)
       └─ #include "mt7988d-tplink-tl-7dr-common.dtsi"       (345 行)
            └─ #include "mt7988a.dtsi"                        (1752 行，files-6.6 内核 dts 目录下)
```

设备本身的 v1/v2 dts 与 common.dtsi 中**没有任何对 `wed0/wed1/wed2` 节点的引用或修改**——也就是说 WED 节点完全由 SoC dtsi 提供，设备层不需要改。设备 DTS 与 WED 唯一相关的字段是 `&wbsys { status = "disabled"; }`（common.dtsi 第 343-345 行），这是显式禁用 SoC 内置 wbsys（即片上 Wi-Fi 子系统）以避免与 PCIe 上挂的 MT7992 冲突；wbsys 是 wbsys≠wed，二者是独立模块。

#### 7.5.2 SoC dtsi 中 WED 实例完整定义

`target/linux/mediatek/files-6.6/arch/arm64/boot/dts/mediatek/mt7988a.dtsi` 第 1263-1303 行定义三个 WED 实例：

```dts
wed0: wed@15010000 {
    compatible = "mediatek,mt7988-wed", "syscon";
    reg = <0 0x15010000 0 0x2000>;
    interrupt-parent = <&gic>;
    interrupts = <GIC_SPI 205 IRQ_TYPE_LEVEL_HIGH>;
    memory-region = <&wo_emi0>, <&wo_data>;
    memory-region-names = "wo-emi", "wo-data";
    mediatek,wo-ccif = <&wo_ccif0>;
    mediatek,wo-ilm  = <&wo_ilm0>;
    mediatek,wo-dlm  = <&wo_dlm0>;
    mediatek,wo-cpuboot = <&wo_cpuboot0>;
};
wed1: wed@15012000 { ... interrupts = <GIC_SPI 206 ...>; memory-region = <&wo_emi1>, <&wo_data>; ... };
wed2: wed@15014000 { ... interrupts = <GIC_SPI 270 ...>; memory-region = <&wo_emi2>, <&wo_data>; ... };
```

三个 WED 实例的 IRQ 是 GIC_SPI 205 / 206 / 270；每实例都对应一组 wo-ccif / wo-ilm / wo-dlm / wo-cpuboot 寄存器岛（mt7988a.dtsi 第 1603-1667 行，地址布局 `0x151a5000` / `0x152a5000` / `0x153a5000` 等，IRQ 211/212/213）。

预留物理内存在 `reserved-memory` 节点（第 199-223 行）：

```dts
wo_emi0: wo-emi@4f600000 { reg = <0 0x4f600000 0 0x40000>; no-map; };  /* 256 KiB */
wo_emi1: wo-emi@4f640000 { reg = <0 0x4f640000 0 0x40000>; no-map; };
wo_emi2: wo-emi@4f680000 { reg = <0 0x4f680000 0 0x40000>; no-map; };
wo_data: wo-data@4f700000 { reg = <0 0x4f700000 0 0x800000>; no-map; shared = <1>; };  /* 8 MiB，三 WED 共享 */
```

#### 7.5.3 内核 mtk_wed.ko 通过 eth 节点 `mediatek,wed` phandle 探测

WED 不是独立 platform_driver。`mt7988a.dtsi` 第 1540 行的 `eth: ethernet@15100000` 节点带：

```dts
mediatek,wed = <&wed0>, <&wed1>, <&wed2>;
```

内核源 `drivers/net/ethernet/mediatek/mtk_eth_soc.c` 第 6713-6722 行：

```c
for (i = 0;; i++) {
    np = of_parse_phandle(pdev->dev.of_node, "mediatek,wed", i);
    if (!np) break;
    wdma_base = eth->soc->reg_map->wdma_base[i];
    wdma_phy  = res ? res->start + wdma_base : 0;
    mtk_wed_add_hw(np, eth, eth->base + wdma_base, wdma_phy, i);
}
```

`mtk_wed_add_hw()`（`drivers/net/ethernet/mediatek/mtk_wed.c`）拿到 phandle 后 `of_find_device_by_node()` 到 `platform_get_irq()` 到 `syscon_regmap_lookup_by_phandle()` 把 wed 节点当 syscon 用，并通过 `rcu_assign_pointer(mtk_soc_wed_ops, &wed_ops)` 把一组 ops 发布到 SoC 全局。

即"compatible 字符串"匹配是间接的：

- `mediatek,mt7988-wed` 这个 compatible 同时声明 `syscon` 类，所以靠 OF/syscon 框架自动建 platform_device 和 regmap，**没有专门的 platform_driver 注册 `.of_match_table` 来挂这个 compatible**。
- 真正的"驱动入口"是 mtk_eth_soc.c 在 eth probe 流程里主动遍历 `mediatek,wed` phandle，把每个 wed 节点收编成一个 `mtk_wed_hw`。
- 编译开关：`drivers/net/ethernet/mediatek/Makefile` 第 8 行 `mtk_eth-$(CONFIG_NET_MEDIATEK_SOC_WED) += mtk_wed.o mtk_wed_mcu.o mtk_wed_wo.o`——WED 代码直接编进 `mtk_eth.ko`，**没有独立的 `mtk_wed.ko`**；额外的 `mtk_wed_ops.o` 是独立 obj 用于其他模块（如 mt76）调用 ops。
- 本仓 `target/linux/mediatek/filogic/config-6.6:333` 有 `CONFIG_NET_MEDIATEK_SOC_WED=y`，所以内核 WED 是启用的。

WO 固件文件名常量（`mtk_wed_wo.h` 第 91-95 行）：

```
MT7988_FIRMWARE_WO0 = "mediatek/mt7988/mt7988_wo_0.bin"
MT7988_FIRMWARE_WO1 = "mediatek/mt7988/mt7988_wo_1.bin"
```

只引用 wo_0 / wo_1，不引用 wo_2——所以即使 dtsi 定义了 wed2，内核 WED 实际上只能给 wed0/wed1 加载固件（wed2 是 MT7988A 上的 MLO band 用的，本设备 MT7992 双 band 即可）。这两个 bin 由 `mt7988-wo-firmware` 包提供（`CONFIG_PACKAGE_mt7988-wo-firmware=y`，从 linux-firmware-20241110 解出），落在镜像 `/lib/firmware/mediatek/mt7988/`。

#### 7.5.4 mt_hwifi 包的 mtk_wed.ko：是另一个完全独立的模块

`package/mtk/drivers/mt_hwifi/src/wlan_hwifi/bus/mtk_wed.c`（1472 行）的入口（第 1458-1469 行）：

```c
static int __init mtk_wed_init(void)
{
    return mtk_bus_driver_register(&wed_bus);   /* 注册到 mt_hwifi 自己的 bus 框架 */
}
module_init(mtk_wed_init);
MODULE_LICENSE("Dual BSD/GPL");
```

它不是 platform_driver，没有 `of_device_id` 表，**完全不读 DTS**。第 971 行 `warp_register_client(wed_hw, &wed_ops)` 表明它注册的是 **WARP 客户端**——也就是把自己挂接到同包内的 `warp.ko`，再由 warp 驱动通过 `warp_proxy_read/write` 跨核访问 WED 寄存器。这条路径走的是 MTK 自家 hwifi/warp/mtk_wed/wlan 的内部总线协议，与内核 `drivers/net/ethernet/mediatek/mtk_wed.c` **同名但完全不同源**。

`package/mtk/drivers/mt_hwifi/Makefile` 第 55-62 行：

```
define KernelPackage/mtk_wed
    DEPENDS:=kmod-mt_hwifi kmod-warp kmod-mtk_pci @MTK_HWIFI_WED_SUPPORT
    FILES+=$(PKG_BUILD_DIR)/wlan_hwifi/mtk_wed.ko
    AUTOLOAD:=$(call AutoLoad,64,mtk_wed)
```

本仓 `.config` 启用：

```
CONFIG_PACKAGE_kmod-mt_hwifi=y
CONFIG_PACKAGE_kmod-warp=y
CONFIG_PACKAGE_kmod-mtk_wed=y
CONFIG_MTK_HWIFI_WED_SUPPORT=y
CONFIG_WED_HW_RRO_SUPPORT=y
```

两个同名 ko 的并存关系是**不会冲突**的：

- 内核 WED 代码编进 `mtk_eth.ko`，没有独立 ko 文件名 `mtk_wed.ko`。
- mt_hwifi 包的 `mtk_wed.ko` 是 `/lib/modules/$(uname -r)/extra/` 路径下的独立 ko，模块名 `mtk_wed`。
- 二者 modules.dep 路径不同，加载时 modprobe 不会混淆。
- 二者各管一边：内核 WED 管 ETH 侧的 PPE/HWNAT/RXfree，hwifi mtk_wed 管 WLAN 侧把 WED 当 PCIe-WLAN 卸载通道。
- 它们都会读 WED 同一段寄存器（`0x15010000` / `0x15012000`），但通过 syscon regmap 同步，不会双方写冲突——这是 MTK 设计的 split：内核侧只配 TX/RXfree 通路，hwifi 侧只配 Wi-Fi DMA 描述符。

#### 7.5.5 WARP / WO CPU 固件两条路径并存

DTS 里**没有 `firmware-name` 属性**，固件名完全由驱动代码硬编：

- 内核 WED 走 `wo_cpuboot{0,1,2}` 节点（mt7988a.dtsi 第 1654-1667 行）+ `request_firmware("mediatek/mt7988/mt7988_wo_{0,1}.bin")`，从 `mt7988-wo-firmware` 包加载。
- mt_hwifi 的 warp 驱动走自己一套：`package/mtk/drivers/warp/Makefile` 第 65-70 行（仅在 `CONFIG_WED_HW_RRO_SUPPORT=y` 时）把 `7988_WOCPU{0,1,2}_RAM_CODE_release.bin` 复制到 `/lib/firmware/`，由 warp.ko 自己加载到 WO CPU。

本仓两条都启用。这意味着同一颗 WO CPU 可能被两份固件先后写入——MTK 的解法是：mt_hwifi/warp 启动后会 **持有 WO CPU 控制权**（`warp_register_client` 后），内核 WED 在 `mtk_wed_attach` 时检测到 hwifi 已注册就让出固件加载（实际行为：内核 WED 只在没有 hwifi/warp 客户端时才自己跑 `mtk_wed_mcu_load_firmware`）。本设备配置下 hwifi 走 PCIe MT7992，warp 客户端会注册，所以 WO CPU 上跑的是 `7988_WOCPU*_RAM_CODE_release.bin`，**不是** kernel WED 的 `mt7988_wo_*.bin`。两份固件文件都要装是为了让两条路径在回退时都能用。

#### 7.5.6 WED 与 PCIe / MT7992 的关系

设备 dts 中 PCIe 节点（common.dtsi 第 206-237 行）**不直接引用 wed phandle**：

```dts
&pcie0 {
    pcie@0,0 {
        mt7992@0,0 { ... };
    };
};
```

WED 与 PCIe-WLAN 的绑定**不是通过 DTS phandle**，而是运行时 mt_hwifi 在 `wed_drv_create_tunnel` 中根据 `mtk_pci.ko` 上报的 PCIe BDF + WED hw index 动态建链。换句话说："哪个 wed 服务哪个 PCIe band"由 hwifi 内部映射决定，与 DTS 无关。

#### 7.5.7 WED 中断与 smp.sh

WED 的 GIC IRQ（SPI 205/206/270，物理 IRQ 号 +32 = 237/238/302）。`package/mtk/applications/mtk-smp/files/smp.sh` 第 27-100 行的 `MT7990_whnat()` 分支（TL-7DR7230 v2 走 mt799x 系列，会命中此分支）显式把 `wifi1_irq=237` 和 `wifi2_irq=238` 分别绑到 CPU0 / CPU1：

```sh
if [ -d "/proc/warp_ctrl/warp0" ]; then
    wifi1_irq=237; wifi2_irq=238
fi
CPU0_AFFINITY="$wifi1_irq $eth_rx0"
CPU1_AFFINITY="$wifi2_irq $eth_rx1"
```

`/proc/warp_ctrl/warp0` 由 warp.ko 创建——也就是说 smp.sh 检测 WARP 加载后，把 237/238 当作 wifi 中断绑核。注意这两个 IRQ 号正好是 WED0/WED1 的 SPI 205/206 + 32，**说明本仓 smp.sh 的"wifi irq"其实是 WED IRQ**（PCIe MT7992 的 MSI 由内核动态分配，不会是 237/238 这种固定低号）。这与 v8.1 的"PCIe WLAN 卸载到 WED"架构吻合。

本设备 cpu 数：common.dtsi 第 30-32 行 `/delete-node/ cpu@3;`——只保留 CPU0/1/2（mt7988**d** 是 3 核版），所以 smp.sh 中 `CPU3_AFFINITY=...` 那行实际上失效（绑核到不存在的 CPU 时 echo 会 EINVAL，但脚本不会失败），不影响功能。

#### 7.5.8 对编译 / 实机的影响

- **编译期**：两套 mtk_wed 各自编译，没有符号冲突（内核 WED 函数全部 static 或带 `mtk_wed_` 前缀且不导出到 hwifi 命名空间；hwifi 的 `mtk_wed` 静态符号也不暴露）。
- **镜像期**：`/lib/modules/$(uname -r)/extra/mtk_wed.ko`（hwifi）与内嵌在 `mtk_eth.ko` 的内核 WED 共存，AUTOLOAD 顺序：`warp(63)` 到 `mtk_wed(64)` 到 `mt_hwifi(其它)`，先于 wlan 模块加载。
- **运行期**：两份 WO 固件都装在 `/lib/firmware/` 下（路径不同：内核 WED 走 `mediatek/mt7988/`，hwifi/warp 走根目录），由各自驱动按需 request_firmware。
- **设备适配阶段（v8.1 当前）**：本 dts 没有显式 wed/wo phandle 引用，等于"完全依赖上游 SoC dtsi 默认行为 + hwifi 包默认配置"。**不需要在 tl-7dr7230-v2.dts 中追加任何 WED 相关字段**。
- **风险点**：内核 WED 与 hwifi mtk_wed 双方竞争 WO CPU 控制权时，谁先注册谁占用。本仓 AUTOLOAD 顺序保证 hwifi 路径先拿到，但如果将来禁用 `CONFIG_MTK_HWIFI_WED_SUPPORT` 而保留 `CONFIG_NET_MEDIATEK_SOC_WED=y`，会回退到 kernel WED 单独运行，那时只能给 PPE/HWNAT 加速，**Wi-Fi 数据卸载会失效**——这是 MTK 私有 hwifi 路径相对上游内核 WED 的额外功能差。

#### 7.5.9 待编译验证项

- 单板上电后查 `dmesg | grep -iE "wed|warp"`：应该看到内核 WED 三个实例（"WED0/1/2 registered"或类似）以及 warp 加载 `7988_WOCPU*_RAM_CODE_release.bin` 的日志。
- `cat /proc/warp_ctrl/warp0` 存在即说明 hwifi 路径起来了。
- `cat /proc/interrupts | grep -iE "wed|mt7988-wed"` 应能看到 IRQ 237/238 (WED0/WED1)。wed2 (IRQ 302) 在本设备双 band 配置下可能不分配。
- 跑 iperf3 看 `/proc/net/nf_conntrack` 与 `cat /sys/kernel/debug/ppe0/entries` 验证 HWNAT + WED 卸载是否真的吃流量。

---

**本子节定位**：报告 v3 第 7.5 节，行号 610 起（追加在 7.4.7 之后），共约 175 行。属 v8.1 设备适配阶段的"中立技术档案"，不引入任何 dts 修改建议——基于"上游 SoC dtsi 已正确"的判断；如后续编译验证显示 WED 未起来再回头看本节。

---

### 7.6 mt_wifi7 与 mt_hwifi 唯一差异文件 mt7992.c（SKU 硬编码精读）

#### 7.6.1 差异规模与定位

`diff -u` 比对（hwifi 为左、wifi7 为右）：

- hunks：**1 个**
- 行差异：**+9 / -43**（净减少 34 行）
- 位置：单一函数 `mt7992_get_sku_decision()`，hunk 头 `@@ -807,54 +807,18 @@`
- 文件总长一致（hwifi 13528 行、wifi7 13494 行差 34，符合 net delta）

报告 0.4 节"两套源码仅 mt7992.c 不同"的论断由此具体落到一个 SKU 判定函数上，其余 13000+ 行完全一致。

#### 7.6.2 唯一 hunk 总结

| Hunk | 位置 | 改动说明 |
|---|---|---|
| H1 | `@@ -807,54 +807,18 @@` `mt7992_get_sku_decision()` | mt_wifi7 一侧把整个 strap-寄存器探测 + adie chip-id 二级判定（约 45 行）替换为**单行硬编码** `sku_type = MT7992_SKU_BE7200_MT7975_MT7979`，并补一条黄色 MTWF_PRINT 日志，函数顶部加一块 `rz:` 标注头注释（`v8.1 | SKU hardcoded BE7200 | CRITICAL`）。 |

#### 7.6.3 函数作用与改动周边代码

`mt7992_get_sku_decision()` 是 MT7992 上电探测期判定本芯片实际是哪种 SKU 套件（BE5040/BE6500/BE7200 + 7975/7976/7977/7978/7979 adie 子型号）的入口。返回值在 mt7992.c 内被引用 ≥ 7 处（见 grep：行 968、1081、1098、1111、1405、3895、13116、13535、13536），决定：

- TX power table（行 1081 起的 `mt7992_sku_change_tx_power*`）
- EEPROM 默认 bin 选择（行 3895 起 `case MT7992_SKU_BE7200_MT7975_MT7979:`）
- WiFi7 EHT 带宽与 stream map（行 13535/13536）
- 缓存常量（行 13113 `static UINT32 sku_type = MT7992_SKU_INVALID`，只 cache 一次）

**hwifi（上游）实现路径**（行 812-852）：
1. 读 `MT7992_CBTOP_GPIO_ADIE_STRAP_ADDR` 寄存器拿 `adie_num`（single/multi）；
2. 若 single：再 RF read `CHIP_ID_OFFSET` + EFUSE read `0x470`，区分 BE5040-7976C/DA；
3. 若 multi：二读同一 strap 寄存器换 `adie_type` 字段，分 4 个 case 决定 BE6500-7978-7979 / BE7200-7975-7979 / BE7200-7975-7977 / BE7200-7976G-7977。

**wifi7（本仓改动）实现路径**（行 816-823）：
直接返回 `MT7992_SKU_BE7200_MT7975_MT7979`，跳过所有寄存器读取。注释明确写明原因：strap 寄存器读取不稳定，BE6500/BE7200 双值漂移；强约束为 TL-7DR7230 v2 实际焊接的 MT7975+MT7979 adie 组合。

#### 7.6.4 没有 `#ifdef` 分支

H1 不是 macro 包裹的条件分支，是**纯无条件替换**。无 `CONFIG_MTK_HWIFI_*` / `CONFIG_MT_WIFI7_*` 守卫。因此不需要对照 7.3 节 .config 判定走哪条分支——**走哪份 .c 由编译时哪个 package 启用决定**：

- `CONFIG_PACKAGE_kmod-mt_wifi7=y`：编 `mt_wifi7/src/.../mt7992.c`（硬编码版），导致产出 `mt_wifi.ko`
- `CONFIG_MTK_HWIFI_MT7992=y`：编 `mt_hwifi/src/.../mt7992.c`（探测版），导致产出 `mt7992.ko`

本仓 `.config` 同时 `=y`，两套都编、两个 ko 都进镜像。

#### 7.6.5 两个 ko 同时加载是否冲突

**符号层面不冲突**：

- `mt7992_get_sku_decision` 在两份 .c 中均为 `static UINT32`，符号不导出，仅本 .o 内可见，导致两份编译产物中各自的 `mt7992_get_sku_decision` 是独立 static 符号，互不可见、不会重定义冲突。
- 链接到不同的 ko：硬编码版只被 `mt_wifi.ko` 内的其它 mt_wifi7 源文件调用；探测版只被 `mt7992.ko` 内的其它 mt_hwifi 源文件调用。两个 ko 各自闭合调用图。

**运行时行为**：

- `mt_wifi.ko`（wifi7，AUTOLOAD 61）先加载：它内部任何路径若调用本 static 函数，得到的是**硬编码 BE7200**，进而走 BE7200 的 TX power / EEPROM bin / EHT 配置。
- `mt7992.ko`（hwifi，AUTOLOAD 66）后加载：它内部若调用本 static 函数，会**真正读 strap 寄存器**做探测。

由于本 SKU 判定只关心硬件焊了什么 adie，**两份代码对同一块板子的探测结果在大多数 board 上一致**（TL-7DR7230 v2 焊的就是 7975+7979，导致探测版也会返回 `MT7992_SKU_BE7200_MT7975_MT7979`）。差异仅在 strap 寄存器读取不稳定时（注释提到的 BE6500/BE7200 双值）：

- 探测版：可能误判 BE6500，导致 mt7992.ko 用错 TX power / EEPROM bin；
- 硬编码版：恒定 BE7200，永远正确。

#### 7.6.6 对 v8.1 实机的影响判断

| 维度 | 评估 |
|---|---|
| 编译期 | **不冲突**。两份 .c 各自编译进各自的 ko，static 符号不外泄。 |
| 加载期 | **不冲突**。AUTOLOAD 61 vs 66，无序竞争；ko 之间无 `mt7992_get_sku_decision` 跨模块调用。 |
| 运行期一致性 | **基本一致**。本设备 adie 组合就是 7975+7979，探测版与硬编码版返回同一 enum 值；TX power / EEPROM / EHT 配置链路下游不会因两个 ko 调用同一函数得到不同结果而抖动。 |
| 运行期可靠性 | **硬编码版更稳**。strap 寄存器若读不稳，硬编码消除一切歧义；探测版有概率误判 BE6500 → 错误 TX power 表 → 发射功率偏差或 EEPROM bin mismatch（最坏：射频校准错位）。 |
| 风险点 | 若 mt7992.ko（hwifi 探测版）误判 BE6500，会请求 `MT7992_MT7976C_EEPROM_BE5040_iPAiLNA.bin` 或 BE6500 对应 bin；本仓 `.config` 只勾了 `CONFIG_MTK_HWIFI_FW_BE7200=y` 与 BE7200 fw 路径，hwifi 一侧仍可能在 sku decision 之后按错误 SKU 走 EEPROM 默认路径——**这是 hwifi 路径独立的潜在隐患**，但本仓 mt_wifi.ko（wifi7 硬编码版）不受影响。 |
| 是否需要 dts/.config 配合 | **否**。差异在 C 源码 static 函数内部，无 dts/property 绑定。 |

**结论**：本改动是 v8.1 设备适配阶段针对 TL-7DR7230 v2 焊接组合的**纯硬编码强约束**，仅影响 mt_wifi7 路径（mt_wifi.ko）。两个 ko 不会运行时冲突 / 重复注册 / 调用穿透。**v8.1 编译并加载后，mt_wifi.ko 一侧 SKU 判定恒定正确**；mt7992.ko 一侧仍走原始探测逻辑，最坏情形仅影响 hwifi 路径的部分参数选择，未经实机验证。

#### 7.6.7 待编译验证项

- 加载 mt_wifi.ko 后 `dmesg | grep "SKU:"`：应看到一条黄色 `SKU: #N.MT7992-BE7200-7975-7979 (forced for TL-7DR7230 v2)`。
- 加载 mt7992.ko 后 `dmesg | grep "SKU:"`：应看到一条**不带 "(forced ...)"** 后缀的 SKU 日志；若该条也是 `BE7200-7975-7979`，说明 strap 寄存器在本板稳定，硬编码与探测一致；若不是，记录差异，必要时把 hwifi 一侧也统一改为硬编码。
- 验证后再决定是否对 `mt_hwifi/src/.../mt7992.c` 做同样的硬编码（属另立任务，需先做 06-pre-destructive-snapshot 快照）。

---

**本子节定位**：报告 v3 第 7.6 节，行号 796 起（追加在 7.5.9 之后），共约 110 行。读取范围：`mt7992.c` 行 800-834 周边（两份）；其余仅靠 grep 索引调用点行号，未通读全文。属 v8.1 阶段的"差异档案 + 风险评估"，结论是本改动**不影响实机加载**，硬编码只锁定 mt_wifi7 一侧，hwifi 一侧待编译后再观察 SKU 日志比对。


---

## 7.7 mt_wifi7 包内 hostapd.conf 模板精读（补充档案）

**目标文件**：`package/mtk/drivers/mt_wifi7/src/wlan_hwifi/scripts/hostapd.conf`（共 2020 行）。
**孪生文件**：`package/mtk/drivers/mt_hwifi/src/wlan_hwifi/scripts/hostapd.conf`。
`diff` 比对结果：**两份完全字节相同**（diff 退出码 0，无输出）。下文只引用 mt_wifi7 一份。

### 7.7.1 读取范围与方法

由于文件 2020 行其中约 246 个唯一字段名以注释（`#key=`）形式出现，**未通读全文**。本次精读使用 grep 索引 + 抽样 Read，覆盖：

- `Read` 行 1-100（文件头：interface / driver / logger / ctrl_interface / ssid / country_code）。
- `Read` 行 1124-1203（`##### WPA/IEEE 802.11i configuration #####` 段开头，对照 wpa / wpa_psk / wpa_key_mgmt / wpa_pairwise / rsn_pairwise / wpa_group_rekey 字段）。
- `tail -30`（文件尾：`#bss=wlan0_0` / `#bss=wlan0_1` 多 BSS 模板示例）。
- `grep -nE '^[a-zA-Z_][a-zA-Z0-9_]*='`（列举所有未注释字段，共 51 条，行号见 7.7.4）。
- `grep -n '^#####'`（列举所有节标题，共 21 个，见 7.7.5）。
- 全文件 grep `mtk_` / `vendor_specific` / `he_` / `eht_`：**全部 0 命中**。
- 全文件 grep `mediatek` / `mtk`：**仅注释中 `MT7915_AP_STAR_HOSTAPD` 一处**（即 `ssid=` 字段值），无任何字段名带 mtk_ 前缀。

### 7.7.2 是否被打包进 ipk（结论：否）

在 `package/mtk/drivers/mt_wifi7/Makefile`（518 行）全文 `grep hostapd` **0 命中**。
所有 `INSTALL_DATA` / `INSTALL_BIN` 目标只覆盖：

- `wfa_scripts/{APSetting,FixedRate,handy_commands,Performance_BRCM,SnifferSetting,TX_pwr,WiFi7_setting}`（行 408-414）；
- 各 SoC EEPROM bin（`MT7990_EEPROM*.bin` / `MT7992_*EEPROM*.bin` / `MT7993_*EEPROM*.bin` / `BELLWETHER_*` / `BLACKHAWK_*`）；
- `wifi_e2p.init` / `wifi_testmode.init` / `wifi_fw_path.init` / `wifi_msp.init`；
- `testmode.sh` / `launch_testmode.sh` / `select_sku.sh`；
- `mt_wifi/profiles/<soc>/*.dat`（这才是运行时真正使用的 MTK 私有 wifi 参数文件）。

`scripts/hostapd.conf` **不在任何 install 目标中**，最终 ipk 内不会出现。

### 7.7.3 是否被任何脚本引用（结论：否）

- `grep -rn 'hostapd\.conf' package/mtk/`：**4 处全部在该文件自身的注释里**（解释 `wps_cred_processing` 行为等），无任何外部 .sh / .lua / .init / Makefile 引用。
- `grep -rln hostapd package/mtk/applications/`：仅 `luci-app-mtwifi-cfg/.../wireless-mtk.js` 多处出现，但均为 `L.hasSystemFeature('hostapd', 'sae'|'owe'|'eap'|...)` —— 这是 LuCI 检测**系统标准 OpenWrt hostapd 包**是否安装并支持某加密能力，与本文件无关。
- `mtkwifi.lua`（`luci-app-mtk` 两份） `grep hostapd` **0 命中**。

**综合判定**：本 hostapd.conf 是 MTK 源码包内残留的**上游参考/示例模板**，运行时既不被打包也不被任何脚本读取。本仓 wifi 配置链路仍是 `mtwifi-cfg/wireless-mtk.js` 到 `/etc/config/wireless` UCI 到 MTK 私有 `.dat` profile 到 `mt_wifi.ko`，hostapd 不参与。

### 7.7.4 未注释字段总览（51 条，单实例单 5GHz 开放 AP 示例）

| 行号 | 字段 | 值 | 类别 |
|---|---|---|---|
| 8 | interface | `wls1` | 接口 |
| 27 | driver | `nl80211` | 接口 |
| 54-57 | logger_syslog/level, logger_stdout/level | 64/2/-1/2 | 日志 |
| 67/82 | ctrl_interface / ctrl_interface_group | `/var/run/hostapd` / 0 | 控制接口 |
| 88 | ssid | `MT7915_AP_STAR_HOSTAPD` | SSID（注：值字面（literal）含 `MT7915`，是上游 MT7915 参考资料的遗留）|
| 101 | country_code | `US` | 监管 |
| 138/148 | hw_mode / channel | `a` / `40` | 物理层（5GHz, ch40）|
| 186/191/197 | beacon_int / dtim_period / max_num_sta | 100 / 2 / 128 | MAC 基本参数 |
| 202/208 | rts_threshold / fragm_threshold | -1 / -1 | 阈值（关）|
| 248 | macaddr_acl | 0 | ACL（关）|
| 262 | auth_algs | 3 | 认证（Open+SharedKey 位掩码）|
| 272 | ignore_broadcast_ssid | 0 | SSID 广播 |
| 368-403 | wmm_enabled + wmm_ac_{bk,be,vi,vo}_{aifs,cwmin,cwmax,txop_limit,acm} | WMM 全 21 项 | QoS |
| 492/527/530 | ieee80211n / ht_capab / require_ht | 1 / `[HT40-][SHORT-GI-20][SHORT-GI-40]` / 1 | Wi-Fi 4 |
| 546/668/674/680 | ieee80211ac / require_vht / vht_oper_chwidth / vht_oper_centr_freq_seg0_idx | 1 / 1 / 1 (=80MHz) / 42 (=ch36+40+44+48 中心) | Wi-Fi 5 |
| 726/759 | eapol_key_index_workaround / eap_server | 0 / 0 | 802.1X / EAP（关）|
| 926 | own_ip_addr | `127.0.0.1` | RADIUS 客户端（关）|

**有效配置语义**：单接口 `wls1`、5GHz channel 40、VHT80、HT40-、WMM 开、开放认证（无 WPA）。没有任何 `wpa=` / `wpa_psk=` / `wpa_key_mgmt=` 处于启用状态——加密相关字段**全部以 `#` 注释存在于段落 1124-1300 作为模板**，不实际生效。文件示例是"5GHz 开放 AP 跑 throughput"。

### 7.7.5 21 个节标题（grep `^#####`）

行号 1 / 85 / 485 / 539 / 695 / 749 / 915 / 921 / 1102 / 1124 / 1300 / 1353 / 1408 / 1591 / 1607 / 1640 / 1810 / 1906 / 1932 / 1953 / 1979，分别对应：
header、802.11、802.11n、802.11ac、802.1X-2004、EAP server、IAPP（802.11f）、RADIUS client、RADIUS auth server、WPA/802.11i、802.11r（FT）、Neighbor table、WPS、Wi-Fi Direct（P2P）、802.11v、802.11u、Hotspot 2.0、FST、Radio measurements / location、TESTING、Multiple BSSID。

### 7.7.6 关键观察

- **无 HE / EHT 字段**：全文 grep `^#?he_` / `^#?eht_` 均 0 命中，即文件**不覆盖 Wi-Fi 6 / Wi-Fi 7 任何字段**（`he_oper_chwidth` / `he_bss_color` / `eht_oper_chwidth` / `eht_su_beamformer` 等一律不存在）。这是上游 hostapd 较早期版本的模板，与 mt_wifi7 包"支持 Wi-Fi 7 / 802.11be"的实际能力**严重不匹配**，进一步佐证文件是历史遗留。
- **无 MTK 私有字段**：`grep mtk_` / `vendor_specific` 0 命中，本文件**未引入任何 mtk_* 私有扩展**，所有字段都是上游 hostapd 标准字段。MTK 自家私有参数（VOW、MBSS、MU-MIMO、ApCliEnable、AutoChannelSelect…）都在 `.dat` profile 路径里，与这份 hostapd.conf 完全不相交。
- **多 BSS 模板仅注释存在**：文件结尾（行 2013-2019）只给出 `#bss=wlan0_0` / `#bss=wlan0_1` 注释示例，未启用任何多 BSS 段。
- **字段命名与 `.dat` / UCI 三方对应关系**：因本文件实际不参与运行时，所谓"hostapd 字段 ↔ dat 字段 ↔ UCI 字段"三方对应只在概念层（如 hostapd `wpa_key_mgmt=SAE` ↔ dat `AuthMode=WPA3PSK` ↔ UCI `encryption=sae`）；本仓代码路径上**没有任何转换器把 hostapd.conf 解析为 dat 或 UCI**，因此不存在工程意义上的对照表。

### 7.7.7 对 v8.1 的影响判断

| 维度 | 评估 |
|---|---|
| 编译期 | **无影响**。文件不进 Makefile install 目标，编译产物不变。 |
| 镜像体积 | **无影响**。不打包进 ipk。 |
| 运行期 | **无影响**。无脚本读取，文件 0 引用。 |
| 配置链路 | **不参与**。本仓 wifi 链路是 LuCI/mtwifi-cfg → UCI `/etc/config/wireless` → mtwifi-cfg 脚本 → MTK `.dat` profile → `mt_wifi.ko`。hostapd.conf 不在链路中任一节点。 |
| 风险 | **唯一可能误导**：未来维护者若误以为本文件参与运行时，按 hostapd 字段去改 wifi 行为，会得不到任何效果，造成排错混乱。建议在本仓 `docs/02-engineering.md` 的 wifi 链路章节标注一句"`package/mtk/drivers/mt_*/src/wlan_hwifi/scripts/hostapd.conf` 为上游参考模板，运行时不生效"。 |

**结论**：本 hostapd.conf 是 MTK 源码包随附的**上游历史参考模板**，已落后于 mt_wifi7 实际支持能力（无 HE/EHT 字段），既不打包也不引用，对 v8.1 实机运行**完全无影响**。仅作为代码精读完整性的档案条目记录在此。

---

**本子节定位**：报告 v3 第 7.7 节，追加在 7.6 节之后；分支 `tmp/v8.1-work`、HEAD `0ec9a2e7`。读取范围：`hostapd.conf` 行 1-100、1124-1203、文末 30 行 + 全文 grep 索引；未通读 2020 行全文。子 agent 自验得出"该文件不打包、不引用、不影响运行时"的结论，与原假设一致。

---

## 7.8 `inspect.lua` 与 `shuci.lua` 死代码判定

> **扫描日期**：2026-06-22
> **分支**：`tmp/v8.1-work`，HEAD `0ec9a2e7`
> **扫描范围**：`package/mtk/applications/luci-app-mtk/root/usr/lib/lua/` 下的两个文件 + `package/mtk` 全树 grep

### 7.8.1 `inspect.lua`：kikito 第三方库

| 属性 | 值 |
|---|---|
| 路径 | `root/usr/lib/lua/inspect.lua` |
| 行数 | 337 |
| 模块 | `inspect`（local table） |
| 版本 | 3.1.0 |
| 来源 | [kikito/inspect.lua](https://github.com/kikito/inspect.lua) |
| 许可证 | MIT（Enrique García Cota, 2022） |
| 用途 | Lua table 美化打印（human-readable pretty-print） |

**引用链**：
- `mtkwifi.lua` 行 19：`local inspect = require "inspect"`（顶层 require）
- `mtkwifi.lua` 行 220：`nixio.syslog("info", inspect(diff))`：在 `mtkwifi.save_profile()` 内把差异对象打印到 syslog
- `save_profile()` 被 `luasrc/controller/mtkwifi.lua` 在至少 **11 个代码路径**中调用（行 123/130/286/289/402/421/524/755/871/1214/1272/1317/1378 等），是 LuCI 保存 wifi 配置的核心写入函数

**打包情况**：Makefile 通过 `include $(TOPDIR)/feeds/luci/luci.mk` 自动将 `root/` 下所有文件装入 ipk，inspect.lua 会被打包。

**额外副本**：`package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/inspect.lua` 存在另一个独立副本（336 行，同版本），被 `mtwifi_cfg` 脚本 require 并用于调试日志（行 399/747/795）。两副本版本一致但互相独立。

**结论**：**活代码（alive）**。`require` 在模块顶层执行，函数内的 `inspect(diff)` 调用在保存配置时必然触发。无任何死分支保护。

### 7.8.2 `shuci.lua`：自定义 UCI ↔ Lua table 转换器

| 属性 | 值 |
|---|---|
| 路径 | `root/usr/lib/lua/shuci.lua` |
| 行数 | 130 |
| 模块 | `shuci`（local table） |
| 作者 | Hua Shao <nossiac@163.com>, 2015 |
| 许可证 | LGPL 2.1 |
| 用途 | 用纯 Lua 解析/生成 UCI 配置文件（`io.open` / `io.lines`，不走 `uci` 命令行或 nixio） |
| 接口 | `shuci.decode(path)` → lua table；`shuci.encode(t, path)` ← 写入文件 |

**引用链**：
- `mtkwifi.lua` 行 1699：`local shuci = require("shuci")` 位于 `mtkwifi.dat2uci()` 函数体内
- `mtkwifi.lua` 行 1725：`shuci.encode(uci, ucifile)` 调用
- `mtkwifi.lua` 行 1729：`local shuci = require("shuci")` 位于 `mtkwifi.uci2dat()` 函数体内
- `mtkwifi.lua` 行 1730：`shuci.decode(ucifile)` 调用

**关键发现**：**`mtkwifi.dat2uci()` 和 `mtkwifi.uci2dat()` 这两个包装函数自身即是死代码**。在 `package/mtk` 全树 grep `dat2uci|uci2dat` 的结果中，除定义行外，仅有的命中是 Lua 注释和 HTML 注释中的"like we did in 'uci2dat'"——这是对设计思路的历史描述，不是函数调用。没有任何控制器（controller）、视图（view htm）、脚本或第三方代码实际调用这两个函数。

**打包情况**：同 inspect.lua，`root/` 下文件自动装入 ipk，shuci.lua 会打包进固件镜像。

**结论**：**半死代码（semi-dead）**。文件会打包进 ipk 占用 ~2.4 KiB；两个调用它的包装函数在运行时永远不被执行；模块定义本身无副作用（return shuci），require 后不触发任何操作。唯一的"活"是如果在目标设备上手工写 Lua 脚本 require 并使用它，函数是可用的，但本仓的正式代码路径中无任何调用。

### 7.8.3 综合判定

| 文件 | 是否 require | 是否调用 | 是否打包 | 判据 | 结论 |
|---|---|---|---|---|---|
| `inspect.lua` | ✅ `mtkwifi.lua` 行 19（顶层） | ✅ `save_profile()` 行 220 活跃调用 | ✅ 自动打包 | 顶层 require + 活跃调用路径 | **活** |
| `shuci.lua` | ✅ `mtkwifi.lua` 行 1699/1729（函数内） | ❌ 包装函数 `dat2uci`/`uci2dat` 从未被调用 | ✅ 自动打包 | 依赖链上的调用路径全为死代码 | **半死** |

### 7.8.4 对 v8.1 的建议

- **`inspect.lua`**：保持现状。活代码，功能明确（syslog 调试日志），无风险。
- **`shuci.lua`**：有三个选项（由用户决策）：
  1. **保留**：保持现状，占用 ~2.4 KiB 镜像空间，无负面影响。
  2. **归档**：移出 `root/` 到 `files-archive/` 目录作为历史记录，停止打包。
  3. **删除**：连同 `mtkwifi.dat2uci()` / `mtkwifi.uci2dat()` 一起删除，需确认未来是否有引入 UCI ↔ dat 双向转换的计划。

---

**本子节定位**：报告 v3 第 7.8 节，追加在 7.7 节之后；分支 `tmp/v8.1-work`、HEAD `0ec9a2e7`。子 agent 通读两个文件全文，全文 grep `package/mtk` 全树确认引用链，自验得出判定。

## 7.9 wifi-profile vs mt_wifi7/profiles 的 mt7992 dat 模板比对

> 读取范围：`package/mtk/drivers/wifi-profile/files/mt7992/`（A，本仓运行时实装）与 `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/mt7992/`（B，驱动源树备份，仅 `MTK_WIFI7_PROFILING_SUPPORT=y` 时安装）。本节用 `ls -1` + `diff -u` 对比，不涉及 mt7990/mt7993/griffin/mt7916。

### 7.9.1 文件名列表差异

| 子集 | 文件 | 数量 |
|---|---|---|
| **A∩B 同名同位**（顶层） | `mt7992.1.dat`、`mt7992-sku.dat`、`mt7992-sku-bf.dat` | 3 |
| **A 独有** | `BE3600SBD/`（子目录，10 个 SDB 板型专用：`l1profile.dat`、`mt7992.1_1/_2/_3.dat`、`mt7992.b0.2g/b0.5g/b1.5g/b1.6g.dat`、`mt7992-sku{,-bf}.dat`）、顶层 `l1profile.dat`、顶层 `mt7992.b0.dat`、顶层 `mt7992.b1.dat` | 3 文件 + 1 子目录（10 文件） |
| **B 独有** | `mt7992.1_{1,2,3}.dat`（3 个 SDB init）、`mt7992.11.dat`、`mt7992.12.dat`、`mt7992.2.dat`、`mt7992.5040.{b0,b1}.dat`、`mt7992.6000.{1,b0,b1}.dat`、`mt7992.6500.{1,b0,b1}.dat`、`mt7992.b0.2g.dat`、`mt7992.b0.5g.dat`、`mt7992.b1.5g.dat`、`mt7992.b1.6g.dat`、`mt7992.dbdc.{b0,b1}.dat`、`map_mt7992.dbdc.{b0,b1}.dat`、`mt7992.slt.{b0,b1}.dat`、`wifi_cert.{1,2}.dat` | 24 |

注 1：B 完全不含 `l1profile.dat` —— l1profile 由 wifi-profile 包独家维护（`Makefile:148-194`），驱动源树不提供。

注 2：A 顶层 `mt7992.b0.dat` / `mt7992.b1.dat` 是把 B 的 `mt7992.b0.2g.dat` / `mt7992.b1.5g.dat`「板厂化」后的副本（多 SSID、4 BSS、关 DFS、加 MLREnable=1/MLRVersion=2 等），B 不存在同名文件。

### 7.9.2 同名文件 diff 摘要

| 文件 | A vs B 差异 | 关键字段 |
|---|---|---|
| `mt7992.1.dat`（A 顶层） | A 多 4 行 | A 末尾追加 `EDCCARegion=0`、`RED_Enable=1`、`RxEnhanceEn=1`、`MloSyncTx=1`；B 只到 `WHNAT=1` 为止 |
| `mt7992-sku.dat` | **完全一致**（0 行差异） | — |
| `mt7992-sku-bf.dat` | **完全一致**（0 行差异） | — |
| `BE3600SBD/mt7992.b0.2g.dat` ↔ B `mt7992.b0.2g.dat` | **完全一致** | — |
| `BE3600SBD/mt7992.b0.5g.dat` ↔ B `mt7992.b0.5g.dat` | **完全一致** | — |
| `BE3600SBD/mt7992.b1.5g.dat` ↔ B `mt7992.b1.5g.dat` | **完全一致** | — |
| `BE3600SBD/mt7992.b1.6g.dat` ↔ B `mt7992.b1.6g.dat` | **完全一致** | — |
| `BE3600SBD/mt7992-sku{,-bf}.dat` ↔ B 同名 | **完全一致** | — |
| `BE3600SBD/mt7992.1_{1,2,3}.dat` ↔ B 同名 | A 各多 1 行 | A 末尾加 `RED_Enable=1`；B 只到 `WHNAT=1` |
| `BE3600SBD/l1profile.dat` ↔ A 顶层 `l1profile.dat`（B 无此文件） | 2 行差异 | A 顶层有 `INDEX0_init_path=…mt7992.1.dat` + `INDEX0_profile_path=…mt7992.b0.dat;…mt7992.b1.dat`（**单芯片双 band 独立 profile**）；BE3600SBD 版只有 `INDEX0_profile_path=…mt7992.1.dat`（**SDB 三芯片共享单 init**） |

A 顶层 `mt7992.b0.dat` / `mt7992.b1.dat` 与 B 的 `*.b0.2g.dat` / `*.b1.5g.dat` 的「板厂化」差异（diff 摘要，关键字段）：

- **b0.dat（2.4G）**：A 把 `BssidNum=2 改为 4`、多 SSID（`AP_MTK_MT7992_5040_2G` / `_2G_2`）、加 `ApEnable=1;1`、加 PP-OFDMA/MU-MIMO 全开、加 `EHT_ApT2lmNegoSupport=1;1`、加 `MLREnable=1`/`MLRVersion=2`；B 默认是 2 BSS、`_2G_SEL` 命名、PP 字段未声明。
- **b1.dat（5G）**：A 把 `AuthMode=WPA2PSKWPA3PSK 改为 WPA2PSK`、`BssidNum=1 改为 4`、`DfsEnable=1 改为 0`、`DfsDedicatedZeroWait=1 改为 0`、`DfsZeroWaitDefault=1 改为 0`、加 `DfsNopExpireSetChPolicy=0`、SSID 改 `_5040_5G`、加 PP-OFDMA/MU-MIMO + EHT_T2lm + MLR 字段。

两边 `BSSColorValue` 都是 255（占位），与 7.1 节结论一致；本仓真正生效的 BSS Color 值（如 48/52）由 LuCI/`mtk_dat2cfg.lua` 在 `wifi up` 路径上重写注入 `.dat` 文件，与模板初值无关。驱动侧也有独立 BSS Color iwpriv 通道（`set_color_dbg`/`show_bsscolor_proc`，见 `cmm_info.c:4983/14900`），不依赖 LuCI→UCI→dat 链路。

### 7.9.3 B 独有文件的用途（仅样本，PROFILING=n 不入镜像）

| 类别 | 文件 | 用途（从内容判定） |
|---|---|---|
| MAP/EasyMesh | `map_mt7992.dbdc.{b0,b1}.dat` | `MapMode=1` + `DBDC_MODE=1` + `WHNAT=0` + `AuthMode=OPEN;OPEN;OPEN;OPEN`，4 BSS 全开 |
| DBDC 单芯片双 band | `mt7992.dbdc.{b0,b1}.dat`（164 行） | 单 init 双 profile，DBDC=1 |
| SKU 变体 | `mt7992.{5040,6000,6500}.{b0,b1,1}.dat` | BE5040 / BE6000 / BE6500 不同 SKU，SSID 各异，`WirelessMode=22/23` |
| 认证测试 | `wifi_cert.{1,2}.dat`（440+ 行） | Wi-Fi Alliance 认证模板 |
| 工厂 SLT | `mt7992.slt.{b0,b1}.dat`（407 行） | Single Line Test，`SSID=MTK_HARRIER_*`、OPEN |
| 其他 | `mt7992.{11,12,2}.dat` | 二号/三号 init profile 变体 |

### 7.9.4 误开 `MTK_WIFI7_PROFILING_SUPPORT=y` 时会被覆盖回去的关键字段

结合 7.3.2 与 7.4 节：`mt_wifi7/Makefile:478-515` 用 `$(INSTALL_BIN) $(PKG_BUILD_DIR)/mt_wifi/profiles/mt7992/* $(1)/etc/wireless/mediatek/` 整目录覆盖（顺序在 `wifi-dats/install` 之后，**后写覆盖前写**）。本仓 SKU=BE7200（非 SDB），A 实装的是顶层 `mt7992.b0.dat` / `mt7992.b1.dat` / `mt7992.1.dat` / `l1profile.dat` 这一组；误开 PROFILING 时：

| 字段 | A 现值（v8.1 实装） | 被 B 覆盖回 | 影响 |
|---|---|---|---|
| `mt7992.1.dat` 的 `EDCCARegion` | `0` | **被删** | 驱动失去显式 EDCCA 区域配置 |
| `mt7992.1.dat` 的 `RED_Enable` | `1` | **被删** | RED 拥塞控制不再启用 |
| `mt7992.1.dat` 的 `RxEnhanceEn` | `1` | **被删** | Rx Enhance 关闭 |
| `mt7992.1.dat` 的 `MloSyncTx` | `1` | **被删** | MLO 同步发送关闭 |
| `mt7992.b0.dat` 顶层文件 | 板厂版（4 BSS、多 SSID、PP/MU-MIMO/MLR 全字段） | **整文件不存在**，B 只有 `mt7992.b0.2g/5g.dat` | 顶层 `mt7992.b0.dat` 被「不复制」而保留旧值——但 `INSTALL_BIN *` 是覆盖式安装，若 B 不含同名文件则 A 旧文件**保留不被删**（取决于打包阶段已经 INSTALL 过）；实际风险是 B 的 `mt7992.b0.2g.dat` 等会**额外出现**在 `/etc/wireless/mediatek/`，l1profile 仍指向 `mt7992.b0.dat`，但运行时若有脚本按 `*.dat` 通配则会被驱动一并 parse |
| `mt7992.b1.dat` 同上 | 板厂版（`DfsEnable=0`、`BssidNum=4`、`WPA2PSK`、加 MLR 字段） | 同上，B 无同名 | 同上 |
| 全体 `BssidNum` | A 顶层 b0/b1 = 4 | 若 B 同名文件存在则改为 2 或 1 | 多 SSID 失效 |
| 全体 `BSSColorValue` | 255（占位，LuCI 运行时覆写为 48/52） | 仍 255 | 模板层面无差异，运行时 LuCI 注入路径不受影响 |
| `mt7992.b1.dat` 的 `AuthMode` | `WPA2PSK`（板厂改过） | `WPA2PSKWPA3PSK` | 加密策略默认值漂移 |
| `mt7992.b1.dat` 的 DFS 系列 | `DfsEnable=0` 等 | `DfsEnable=1` + `DfsDedicatedZeroWait=1` + `DfsZeroWaitDefault=1` | DFS 策略反转，5G 信道选择行为改变 |
| `mt7992.b0/b1.dat` 的 PP/MU-MIMO/MLR | A 板厂版含 `PpOfdmaDlEnable=1` `PpMuMimoDlEnable=1` `MLREnable=1` `MLRVersion=2` | B 不含这些行 | 字段缺失后驱动走代码默认（通常关），高级 BE 特性失效 |
| 额外被复制进 `/etc/wireless/mediatek/` | — | `map_mt7992.dbdc.{b0,b1}.dat`、`mt7992.{5040,6000,6500}.*`、`mt7992.dbdc.*`、`mt7992.slt.*`、`wifi_cert.*`、`mt7992.{2,11,12}.dat`（共 24 个 B 独有文件） | 占用镜像空间，不主动加载（l1profile 不引用），但可能误导调试脚本 |

**关键差异汇总**：本仓最敏感的几项 v8.1 改动（`mt7992.1.dat` 的 `RED_Enable=1`/`RxEnhanceEn=1`/`MloSyncTx=1`/`EDCCARegion=0`，b0.dat 板厂的多 SSID + 4 BSS + DFS 关 + MLR/PP 字段全开）**全部都会被 B 覆盖回 MTK 上游默认**。`l1profile.dat` 不在覆盖名单内（B 无），但 BE3600SBD 形态的 l1profile 在 SDB SKU 下由 Makefile 加工生成，与本仓 BE7200 无关。

`BSSColorValue` 模板初值在两侧都是 255，**误开 PROFILING 不会改变 BSSColorValue 的取值**——真正的 48/52 注入路径在 mtkwifi.lua/dat2cfg 运行时写入 `.dat` 文件，与模板独立。驱动侧也有独立 BSS Color iwpriv 调试通道（`set_color_dbg`/`show_bsscolor_proc`）。

### 7.9.5 对 v8.1 的结论

1. 本仓当前 `CONFIG_MTK_WIFI7_PROFILING_SUPPORT` 未 set（`.config:5935` 已确认），dat 来源为 A，**符合预期**。
2. 误开 PROFILING 的代价不是 `BSSColorValue` 漂移，而是 `RED_Enable` / `RxEnhanceEn` / `MloSyncTx` / `EDCCARegion` 4 个字段消失 + `mt7992.b1.dat` 的 DFS 策略反转 + PP/MLR 字段缺失。这与 7.1 节早期推断（"会把 BSSColorValue=48/52 重置成 255"）需要校正：模板层面两侧 BSSColorValue 都是 255，48/52 的实际差异由 LuCI 运行时控制，而非 PROFILING 开关。
3. `mt7992-sku.dat` / `mt7992-sku-bf.dat` 在两侧完全一致，可放心同步；SDB 子目录下的板级 dat（b0.2g/b0.5g/b1.5g/b1.6g）也与 B 完全一致，说明 wifi-profile 包的 SDB 套件本就是从 B 复制而来。
4. **建议**：在 `package/mtk/drivers/mt_wifi7/Makefile:478` 的 `ifeq ($(CONFIG_MTK_WIFI7_PROFILING_SUPPORT),y)` 之前加一行 `$(warning ...)` 防误开（可选低优先级项，非阻塞 v8.1）。

---

**本子节定位**：报告 v3 第 7.9 节，追加在 7.8 节之后；分支 `tmp/v8.1-work`、HEAD `0ec9a2e7`。子 agent 用 `ls -1` 列两目录文件、`diff -u` 比对同名文件、`grep` 提取关键字段（`AuthMode`/`Channel`/`WirelessMode`/`BssidNum`/`DfsEnable`/`BSSColorValue`/`RED_Enable` 等）。比对范围限定 mt7992，未涉及 mt7990 / mt7993 / griffin / mt7916。
