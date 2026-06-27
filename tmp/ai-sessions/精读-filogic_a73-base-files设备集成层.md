# 精读：filogic_a73 base-files 设备集成层 + mtwifi_cfg 运行时

> 补充于 2026-06-27，V9.1 调试阶段。原 24 模块阅读遗漏了 `target/linux/mediatek/filogic_a73/base-files/` 整个目录和 `mtwifi_cfg` 运行时守护进程的深入分析。本文档覆盖 7 个文件共 ~2500 行。

---

## 1. 85_wifi_e2p：EEPROM 提取（preinit 阶段）

**路径**：`lib/preinit/85_wifi_e2p`（108 行）  
**作用**：启动早期（preinit_main 阶段），在 mt7992 驱动加载前从 factory MTD 分区提取 EEPROM 校准数据写入 `/lib/firmware/e2p`。

### 核心流程

```
boot_hook_add preinit_main preinit_wifi_e2p
  → board_name 匹配 tplink,tl-7dr7230-v1/v2
  → 从 /etc/wireless/l1profile.dat 读取 EEPROM offset/size
  → 默认值：offset=0x0, size=0x15c800 (1,427,456 字节)
  → 幂等检查：/lib/firmware/e2p 已存在则跳过
  → 设备发现：find_mtd_part factory → mtdblock→mtd 字符设备转换
  → 提取：head -c $final_size → 原子 mv；失败回退 dd+head 管道
```

### 关键设计

- **head -c 而非 dd**：dd bs=4096 会在块边界取整，导致固件大小不匹配，驱动拒绝加载
- **原子 mv**：先写 `.tmp` 再 mv 到最终位置，防止驱动读到半写文件
- **三道防线**：本脚本（preinit）→ `10-mt7992-e2p`（hotplug 兜底）→ `wifi_e2p.init`（未实现）

### 风险

- 备用 dd+head 路径直接写 `$FW` 而非 `.tmp`，无原子保护
- eMMC 路径（blkid PARTLABEL=factory）未在 NAND 设备上测试
- head -c 在 MTD 字符设备上可能因 lseek 失败而回退

---

## 2. 02_network：交换机检测 + MAC 分配

**路径**：`etc/board.d/02_network`（233 行）  
**作用**：首次启动时检测交换机拓扑（DSA vs GSW）、配置 LAN/WAN 接口映射、分配 MAC 地址。

### 交换机检测（`mediatek_get_switch_type`）

优先级：外置 DSA > 内置 MT7531 DSA > 传统 GSW。通过 `/proc/device-tree` 探测 compatible 和 status 属性。关键：若 DSA 和 GSW 同时检测到，DSA 胜出（line 117）。

### TL-7DR7230 v1/v2 接口配置（line 140-142）

```
LAN: "lan1 lan2 lan3 lan4"
WAN: "wan"（DSA 命名的接口，非原始 ethX）
```

### MAC 分配（line 207-219）

```
label_mac = mtd_get_mac_binary factory 0x1e001c
gmac0(eth0) = base+0    ← 不由此脚本写入（由 DTS 或别处处理）
gmac1(wan)  = base+1    ← 不由此脚本写入
band0(ra0)  = base+2    ← 写入 ra0 dat: MacAddress_Default
band1(rai0) = base+3    ← 写入 rai0 dat: MacAddress_Default
```

### 发现的问题

| 问题 | 位置 | 影响 |
|------|------|------|
| MTD 分区名大小写不一致 | line 194 `"Factory"` vs line 209 `"factory"` | 通用 MT7988 和 TP-Link 使用不同大小写，若实际分区名不匹配，MAC 静默丢失 |
| DT 路径硬编码地址 | `/ethernet@15100000/mdio-bus/switch@31` | 内核更新改变地址则检测静默失败 |
| l1dat if2dat 失败无保护 | line 200-201 | 返回空值导致 echo 写入空路径 |

---

## 3. 10-mt7992-e2p：hotplug 固件兜底

**路径**：`etc/hotplug.d/firmware/10-mt7992-e2p`（69 行）  
**作用**：当内核 `request_firmware("e2p")` 时，若 preinit 未成功提取，即时从 factory MTD 提取。

### 核心逻辑

```
FIRMWARE=="e2p" → board_name 白名单 → /lib/firmware/e2p 不存在 → 
find_mtd_part factory → head -c 1427456 → 回退 dd+head
```

### 与 preinit 脚本的差异

| 项目 | 85_wifi_e2p (preinit) | 10-mt7992-e2p (hotplug) |
|------|----------------------|------------------------|
| size 来源 | l1profile.dat 动态读取 | 硬编码 1427456 |
| 幂等保护 | 有（检查文件存在） | 有（检查文件存在） |
| 原子写入 | 有（.tmp 中间文件） | 无（直接写目标） |
| board 白名单 | tplink,tl-7dr7230-v1/v2 | tplink,tl-7dr7230-v1/v2 |

### 风险

- 硬编码 size 与 preinit 的 l1profile 动态读取不一致——若 l1profile 指定不同 size，hotplug 兜底会生成错误大小的文件
- 所有失败路径 `exit 0`，hotplug 系统无法区分"不需要处理"和"处理失败"

---

## 4. mtwifi.sh：netifd 无线驱动后端

**路径**：`package/mtk/applications/mtwifi-cfg/files/netifd/mtwifi.sh`（136 行）  
**作用**：OpenWrt netifd 与 MTK 专有 `mtwifi_cfg` 之间的桥梁。接收 netifd JSON 配置指令，转换为 `mtwifi_cfg` 调用。

### 初始化流程（`drv_mtwifi_setup`）

```
1. ubus -t 120 wait_for network.interface.lan  ← 阻塞 120 秒等 LAN 就绪
2. lock /tmp/mtwifi.lock                        ← 串行化硬件访问
3. l1util get $dev ext_ifname/apcli_ifname     ← 查询内核接口前缀
4. 遍历 AP VIF，分配 ifname（rax0..rax15）
5. 遍历 STA VIF，分配 ifname（apclix0）
6. json_dump | /sbin/mtwifi_cfg setup           ← 应用配置到硬件
7. wireless_add_vif + wireless_set_up           ← 注册到 netifd
8. unlock
```

### 声明参数

**设备级**：txpower, beacon_int, he_bss_color, gi, mu_beamformer, dbdc_main, whnat, ldpc, stbc, igmp, force_ax, country, twt

**VIF 级**：ssid, macfilter, bssid, kicklow, assocthres, macaddr, mlo, wmm, hidden, isolate, ieee80211k, bss_transition, wpa_group_rekey, frag, rts, dtim_period, pmf, maclist, mumimo_dl, mumimo_ul, ofdma_dl, ofdma_ul, amsdu, autoba, uapsd

### 发现的问题

| 问题 | 行号 | 影响 |
|------|------|------|
| 无限锁阻塞 | 101,127 | lock 无超时，若 mtwifi_cfg 挂起则永久阻塞 netifd |
| LAN 等待不保证网络可达 | 95 | 仅等 ubus 注册，不检查 DHCP/路由/物理链路 |
| 所有子进程 exit code 不检查 | 105-106,114,131 | l1util/mtwifi_cfg 失败静默继续 |
| AP 上限 16 超限静默失败 | 75 | 超限后 ifname 为空，无错误告警 |

---

## 5. platform.sh：sysupgrade 升级分派

**路径**：`lib/upgrade/platform.sh`（118 行）  
**作用**：固件升级时根据板卡型号选择正确的存储介质和升级方式。

### TL-7DR7230 升级路径

```
board_name = tplink,tl-7dr7230-v2
  → fit_do_upgrade "$1"
    → export_fitblk_bootdev（设置 CI_METHOD）
    → 根据 CI_METHOD 分派：emmc_do_upgrade / default_do_upgrade / nand_do_upgrade
```

### 镜像验证

FIT 魔数检查 `0xd00dfeed`——仅检查格式，不检查镜像是否针对当前设备。

### 发现的问题

| 问题 | 行号 | 影响 |
|------|------|------|
| mediatek,mt7988a-rfb 重复匹配 | 8 和 34 | 第二处死代码，永远不可达——两处使用不同的升级函数（mmc_do_upgrade vs fit_do_upgrade→emmc_do_upgrade） |
| CI_METHOD 未知且无 rootfs_data 时无声失败 | 24-28 | 不升级也不报错，设备维持旧固件 |
| platform_pre_upgrade 空壳 | 111-118 | 无板卡特定升级前准备（如备份 bootloader） |

---

## 6. 05-wifi-migrate：内核 6.6 DT 路径迁移

**路径**：`etc/hotplug.d/ieee80211/05-wifi-migrate`（63 行）  
**作用**：内核 6.6 升级后，将 UCI wireless 配置中 WiFi 设备树路径从 `platform/18000000.wifi` 迁移为 `platform/soc/18000000.wifi`。

### 迁移逻辑

```
wifi-device path: "platform/18000000.wifi" → "platform/soc/18000000.wifi"
wifi-device path: "platform/18000000.wifi+1" → "platform/soc/18000000.wifi+1"
```

幂等保护：若已有目标路径的配置节存在，跳过迁移。

### 关键依赖

- 文件名 `05-` 前缀确保在 `10-wifi-detect` 之前运行
- `18000000` 是 MT7988A 的 wbsys MMIO 基址（patch 9993 将 wbsys 移入 soc 节点）
- 对全部 filogic_a73 设备通配（board_name case `*`），无板卡过滤

---

## 7. mtwifi_cfg：WiFi 配置守护进程（Lua）

**路径**：`package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_cfg`（931 行）  
**语言**：Lua，依赖 `l1dat_parser`、`datconf`、`mtwifi_defs`、`mtwifi_utils` 四个模块

### 主入口

| 命令 | 作用 |
|------|------|
| `help` | 打印用法 |
| `down <devname>` | down 掉一个或全部 WiFi 设备 |
| `setup` | 从 stdin 读 JSON，解析配置并写入 dat 文件 |

### setup 核心流程

```
JSON → Lua 表
  → 校验（profile 存在、VIF 数量非零、bssid ≤ max_mbssid）
  → WirelessMode 数值映射（2G/5G/6G → 9/15/…，AX/BE 叠加 16-24）
  → 带宽解析（HT_BW/VHT_BW）
  → apcli 配置
  → set_chip_cfg：同步芯片级配置到 DBDC sibling
  → 国家码/信道/TxPower/Beamforming/TWT/BSSColor
  → 逐 VIF 写入 SSID/Key/MacAddress/MLO/加密/PMF/OFDMA
  → diff 计算 → 决定是否重装驱动
  → DBDC 分支：
    - 需重装 → 全部 down → mtwifi_reinstall() → 当前 up + sibling 异步恢复
    - 芯片级键变更 → 全部 down → 全部 up（restore vifs）
    - diff 为空且已 up → 跳过（避免踢客户端）
  → iwpriv hook
```

### DBDC 级联重启

芯片级配置（BeaconPeriod、WHNAT 等）必须在 DBDC 的两 band 间同步。只有 `dbdc_main` 设备调用 `set_chip_cfg`，将修改广播到同 INDEX 的所有 sibling dat 文件。Sibling 设备通过后台异步脚本拉起（30 秒超时，失败标记 `/tmp/mtwifi-defer-*.failed`）。

### BssidNum 逻辑（line 437-441，V9.1 修复后）

```lua
if bssid_num > 0 then
    dats.BssidNum = bssid_num
else
    dats.BssidNum = 1
end
```

动态计算：取所有 VIF 中非 disabled 的 AP 数量，≤1 时设为 1。

### 发现的问题

| 问题 | 行号 | 严重程度 |
|------|------|---------|
| 加密无法匹配时静默回退 OPEN | 742-751 | **高**——WPA3→OPEN 在用户不知情时发生，WiFi 无密码开放 |
| 模块加载失败只打 warning 不阻止 | 324-336 | 中——驱动未就绪但继续写配置，静默失败 |
| DBDC 异步恢复无成功确认 | 818-819 | 中——sibling 启动失败只能事后查 .failed 文件 |
| apcli 超限只告警不阻止 | 433-435 | 低——后续循环 break 取第一个，实际无害 |
| dats_orig 重新读文件而非 clone 表 | 416,421 | 低——语义令人困惑但实际正确 |
| io.read() 无长度限制 | 918 | 低——实际场景中 JSON 通常不超过 64KB |
| `PMFSHA256` 疑似 typo（应为 `PWFSHA256`） | 517,546 | 低——可能是 MTK 驱动实际使用的字段名 |

### 模块加载/卸载顺序

```
卸载：mtk_warp_proxy → mtk_warp → mt_wifi
加载：mt_wifi → mtk_warp → mtk_warp_proxy
```

`mt_whnat`、`mtfwd`、`mt7915_mt_wifi` 已被注释——目标硬件（MT7992/MT7988）不需要。

---

## 8. 汇总：设备集成层新增发现

基于本报告覆盖的 7 个文件，补充以下发现到 24 模块代码阅读汇总：

| 编号 | 发现 | 文件 | 影响 |
|------|------|------|------|
| D25 | MTD 分区名 Factory/factory 大小写不一致 | 02_network | MAC 可能静默丢失 |
| D26 | platform.sh mediatek,mt7988a-rfb 死代码 | platform.sh | 两处匹配使用不同升级函数 |
| D27 | mtwifi_cfg 加密回退 OPEN | mtwifi_cfg | **安全风险** |
| D28 | mtwifi.sh 所有子进程 exit code 不检查 | mtwifi.sh | 驱动加载失败静默继续 |
| D29 | preinit 和 hotplug 的 e2p size 不同源 | 85_wifi_e2p + 10-mt7992-e2p | hotplug 兜底可能生成错误大小 |
| D30 | mtwifi.sh 无限锁阻塞 | mtwifi.sh | WiFi 配置挂起则 netifd 永久卡死 |
| D31 | platform.sh CI_METHOD 未知时无声失败 | platform.sh | 不升级也不报错 |
| D32 | turboacc reload 路径不经过 stop_service | turboacc init.d | LuCI 配置变更不会踢 WiFi（与原先推断相反） |
| D33 | turboacc restart 后 WiFi 不恢复 | turboacc init.d | start_service 缺 ifconfig up，这是真正的 bug |
