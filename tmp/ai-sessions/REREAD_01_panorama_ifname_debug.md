# REREAD 01：MTK AP 数据通路全景报告·接口名映射与调试章节精读

> 来源：`docs/05-research/MTK_AP_Data_Path_Offload_Panorama.md`
> 精读范围：第 4.1 节（行 812-861）/ 第 4.2 节（行 861-868）/ 第 5.1 节～第 5.4 节（行 939-1018）
> 用途：v8.1 阶段编译完成后上设备验证 HNAT/WHNAT 数据通路时的调试储备
> 仓库：`tmp/v8.1-work` @ `0ec9a2e7`

---

## 1. 接口名映射事实表（来自 第 4.1 节）

### 1.1 名字生成链（确定唯一来源）

```
l1profile.dat（per-chip，本仓 mt7992 在 package/mtk/drivers/wifi-profile/files/mt7992/l1profile.dat）
    └── l1dat_parser.lua（package/mtk/applications/mtwifi-cfg/files/l1util/）
            └── mtwifi.sh（package/mtk/applications/mtwifi-cfg/files/netifd/）
                    └── netifd 创建 ra0/rai0/rax0/...
                            └── mt_wifi7 在 WLAN_HOOK_SYS_UP 后
                                    └── cmm_cfg.c::set_hnat_register()
                                            └── ppe_dev_register_hook(wdev->if_dev)
                                                    └── 内核 HNAT 模块 wifi_hook_if[] / ext_if[]
```

### 1.2 l1profile.dat 字段含义（INDEX0 示例）

| 字段 | 示例值 | 用途 |
|---|---|---|
| `INDEX0_main_ifname` | `ra0;rai0` | 主接口（per-band 第一个 VIF），分号分隔多 band |
| `INDEX0_ext_ifname`  | `ra;rai`   | 多 VIF 前缀，`l1util get $dev ext_ifname` 返回 |
| `INDEX0_wds_ifname`  | `wds;wdsi` | WDS 接口前缀 |
| `INDEX0_apcli_ifname`| `apcli;apclii` | STA/APCli 接口前缀 |
| `INDEX0_mesh_ifname` | `mesh;meshi` | Mesh 接口前缀 |

> **分号位置即 mainidx**：第 0 个 token 对应 band0，第 1 个对应 band1。报告未给 INDEX1 示例，但语法相同。

### 1.3 mtwifi.sh 生成 VIF 名规则

```sh
MTWIFI_AP_IF_PREFIX="$(l1util get $dev ext_ifname)"       # 如 "ra" 或 "rai"
MTWIFI_APCLI_IF_PREFIX="$(l1util get $dev apcli_ifname)"  # 如 "apcli" 或 "apclii"
ifname="${MTWIFI_AP_IF_PREFIX}${AP_IDX}"                  # ra0,ra1,...,rai0,rai1,...
```

### 1.4 接口名到 HNAT ext_if 注册路径表

| WiFi 接口（示例） | 用途 | 在 DTS `ext-devices` 静态列出？ | 走 `ext-devices-prefix` 通配？ | 实际注册路径 |
|---|---|---|---|---|
| `ra0`、`ra1`...     | band0 AP VIF        | 否 | 否（默认 prefix 集合见下）| **WHNAT 动态注册**：`ppe_dev_register_hook(if_dev)` |
| `rai0`、`rai1`...   | band1 AP VIF        | 否 | 否 | 同上 |
| `rax0`、`rax1`...   | band0 AP VIF（rax 命名变体） | 否 | 否 | 同上 |
| `apcli0` / `apclii0` | STA 模式            | 否 | 否 | 同上（前提：`wdev->if_dev` 已 up） |
| `apclix0`           | band1 STA           | 否 | 否 | 同上 |
| `mesh0` / `meshi0`  | Mesh                | 否 | 否 | 同上 |
| `wds0`              | WDS                 | 否 | 否 | 同上 |

> **默认 `ext-devices-prefix`**（来源 `9991-dsa-hnat.patch`）：`"usb","wwan","rmnet","eth3","eth4","phy"`——**不含 ra / rai / rax / apcli 任意前缀**。结论：WiFi 接口**只能**靠 WHNAT 动态注册进 HNAT，不能靠 DTS 通配。

### 1.5 ext_if 索引

报告 第 4.1 节 未给出 `wifi_hook_if[]` / `ext_if[]` 的固定索引号——索引由 `mtk_ppe_dev_register_hook` 在注册顺序中动态分配，**不是静态映射**。运行时由 `cat /sys/kernel/debug/hnat/whnat_interface` 输出真值。

---

## 2. wifi_hook_if[] 注册时序（来自 第 4.2 节）

```
[内核启动]
    │
    ▼
[mtkhnat.ko 加载]
    │  调用 hnat_enable_hook()
    │       将函数指针 ppe_dev_register_hook = mtk_ppe_dev_register_hook
    │       （此前指针为 NULL，任何调用方都是 no-op）
    ▼
[debugfs /sys/kernel/debug/hnat/ 节点出现]
    │
    ▼
[mt_wifi_cmn 到 mt_wifi 到 mtk_hwifi 到 connac_if 到 mtk_pci 到 mtk_wed 到 mt7992.ko 链式加载]
    │（顺序见 CODE_REVIEW 第 0.3 节）
    ▼
[netifd 按 uci wireless 调 mtwifi.sh]
    │  创建 ra0/rai0/...
    ▼
[mt_wifi7 触发 WLAN_HOOK_SYS_UP]
    │  调用 cmm_cfg.c::set_hnat_register()
    │       条件 1：profile WHNAT=1（否则 WARP 代理直接返回，不走下面）
    │       条件 2：ppe_dev_register_hook ≠ NULL（要求 HNAT 已加载）
    │  调用 ppe_dev_register_hook(wdev->if_dev)
    ▼
[HNAT 把 if_dev 写入 wifi_hook_if[] 与 ext_if[]，分配 ext_if 索引]
    │
    ▼
[此后该接口上的报文才会被 HNAT 走 BIND/UNBIND PPE 流程]
```

**两大失败短路条件**（必须先于注册成立才能 bind）：
1. HNAT ko 未加载 / `hnat_enable_hook()` 未执行，导致 `ppe_dev_register_hook == NULL`，导致 wifi 侧调用静默丢弃。
2. `WHNAT=0`（在 `/etc/wireless/mediatek/*.dat`）导致 WARP 代理在 `set_hnat_register()` 入口直接 return，不会触达 ppe_dev_register_hook。

---

## 3. 调试一键命令清单（来自 第 5.1 节～第 5.3 节，按"先 A 再 B"排查序排好）

### 3.1 第 0 步：环境前置

```sh
# 0-A 确认 HNAT ko 在
lsmod | grep mtkhnat
# 0-B 确认 debugfs 已挂载
mount | grep debugfs
ls /sys/kernel/debug/hnat/ 2>/dev/null
```

### 3.2 第 1 步：HNAT 总开关与接口注册

```sh
# 1-A HNAT hook 总开关
cat /sys/kernel/debug/hnat/hook_toggle              # 应为 1
# 1-B WiFi 接口是否注册进 HNAT
cat /sys/kernel/debug/hnat/whnat_interface
cat /sys/kernel/debug/hnat/external_interface
cat /sys/kernel/debug/hnat/hnat_ppd_if
# 1-C 实际 netdev 是否存在
ip link show | grep -E 'ra[ix]?[0-9]|apcli'
```

> 排查口径：1-B 列出的接口名必须与 1-C 一致；不一致即 第 4.2 节 的两大短路条件之一命中。

### 3.3 第 2 步：profile / 配置面

```sh
# 2-A WHNAT 是否启用
grep -RE '^WHNAT=' /etc/wireless/mediatek/
# 2-B turboacc / fullcone 等用户态开关
uci show turboacc 2>/dev/null
cat /proc/sys/net/netfilter/nf_conntrack_nat_mode 2>/dev/null
# 2-C l1profile 接口前缀（确认 mtwifi.sh 真用了哪套前缀）
grep -E '^INDEX[0-9]+_(main|ext|apcli|mesh|wds)_ifname=' \
    /etc/wireless/l1profile.dat 2>/dev/null \
    || grep -E '_ifname=' /tmp/l1profile.dat 2>/dev/null
```

### 3.4 第 3 步：PPE 表项实证

```sh
# 3-A 总览（含 BIND/UNBIND/INVALID 计数）
cat /sys/kernel/debug/hnat/hnat_stats
cat /sys/kernel/debug/hnat/all_entry
# 3-B BIND 表项明细
cat /sys/kernel/debug/hnat/hnat_entry | grep -i bind
# 3-C 流量计数是否在涨（连续两次对比）
cat /sys/kernel/debug/hnat/hnat_entry | grep -E 'bytes|packets'
```

### 3.5 第 4 步：CPU reason 跟踪（流量没被 offload 时）

```sh
# 4-A 打开详细 CPU reason 日志
echo 0 7 > /sys/kernel/debug/hnat/cpu_reason
# 4-B 实时观察
dmesg -wT &
cat /sys/kernel/debug/hnat/cpu_reason
# 4-C 关注 "FOE Un-hit" / "Hit unbind" 是否暴量
```

### 3.6 第 5 步：WED / WARP / WOCPU 固件链

```sh
# 5-A 加载日志
dmesg | grep -iE 'warp|wed|wdma|whnat|wo_cpu|wocpu'
# 5-B 固件文件
ls -l /lib/firmware/*WOCPU*.bin 2>/dev/null
ls -l /lib/firmware/mediatek/*.bin 2>/dev/null
# 5-C WARP proc 节点（如有）
cat /proc/whnat_ctrl/* 2>/dev/null
cat /proc/mtkhnat/mib 2>/dev/null
```

### 3.7 第 6 步：手动操作 PPE 表（应急）

```sh
# 删全部表项后观察是否能重新 BIND
echo 3 -1 > /sys/kernel/debug/hnat/hnat_entry
# 查看指定 idx 表项
echo 2 <idx> > /sys/kernel/debug/hnat/hnat_entry
```

### 3.8 第 7 步：判定是否真在 offload（第 5.4 节）

1. `hnat_entry` 至少有一条 `state=BIND` 且五元组与实测会话相符。
2. 高速 iperf3 时 CPU `top` 占用显著低于 hook_toggle=0 时。
3. `cpu_reason` 中 `FOE Un-hit` / `Hit unbind` 不暴涨。
4. `hnat_entry` 的 `bytes/packets` 在两次采样之间增长。

---

## 4. 常见症状与排查对应表

| 症状 | 触发位置 | 命令 | 根因方向 |
|---|---|---|---|
| `whnat_interface` 列表为空 | 第 1 步 1-B | `cat hook_toggle && cat whnat_interface` | HNAT 未加载，或 `set_hnat_register()` 还没跑（wifi 未 up）|
| wifi 已 up 但接口仍不在 ext_if | 第 1 步 + 第 2 步 2-A | `grep ^WHNAT= /etc/wireless/mediatek/*.dat` | `WHNAT=0`，WARP 代理直接 return（第 4.2 节 第 4 条）|
| HNAT 加载、接口注册，但 `hnat_entry` 永远 UNBIND | 第 4 步 | `echo 0 7 > cpu_reason; dmesg -w` | CPU reason 暴 FOE Un-hit，可能 turboacc 没启用 mediatek_hnat / fullcone 关 / IPv6 流未开 |
| `ra0` / `rai0` 接口名根本对不上（用户看到 `rax0`）| 第 2 步 2-C | `grep _ifname= l1profile.dat` | l1profile 的 `ext_ifname` 字段定义为 `rax` 而非 `ra`，mtwifi.sh 派生即变 `rax0` |
| `lsmod` 无 mtkhnat | 第 0 步 0-A | `dmesg \| grep -i hnat` | ko 未编译进固件或 `insmod` 失败；查 `.config` 的 `CONFIG_MTK_HNAT` 类项 |
| debugfs 节点全无 | 第 0 步 0-B | `mount \| grep debugfs` | debugfs 未挂载或 ko 加载早于 mount；`mount -t debugfs none /sys/kernel/debug` |
| WED ko 未加载 | 第 5 步 5-A | `dmesg \| grep -iE 'wed\|warp'` | 检查 `mt_wifi_cmn→mt_wifi→mtk_hwifi→connac_if→mtk_pci→mtk_wed→mt7992` 加载链是否断（CODE_REVIEW 第 0.3 节）|
| WOCPU 固件缺失 | 第 5 步 5-B | `ls /lib/firmware/*WOCPU*.bin` | 固件包未装到 rootfs |
| `hnat_entry` 有 BIND 但 bytes/packets 不涨 | 第 3 步 3-C 多次采样 | 重跑 3-A→3-C | 可能 PPE 老化把表项标记 BIND 但实际命中失败；删表项 `echo 3 -1` 重测 |
| iperf3 速率与 hook_toggle=0 时一致（offload 无效）| 第 7 步 判定 | hook_toggle=0/1 各测 | offload 链路其实没生效；按上述顺序回查 1→6 |
| APCli 模式接口 `apcli0` 不在 ext_if | 第 1 步 + 第 4.2 节 | 同 1-B/1-C | APCli `if_dev` 在 STA 关联前可能未实例化；先确认 `apcli0` 已 up 再查 |

---

## 5. 与原报告的指针索引（方便后续翻阅）

- 第 4.1 节 接口名映射 对应 行 812-861
- 第 4.2 节 注册时机 对应 行 861-868
- 第 5.1 节 debugfs 节点清单 对应 行 939-956
- 第 5.2 节 proc / dmesg 对应 行 957-972
- 第 5.3 节 常用排查命令（10 条）对应 行 974-1008
- 第 5.4 节 判断 offload 是否生效 对应 行 1010-1015

---
（本文件仅作 v8.1 调试储备，不入 main，不改 docs/）
