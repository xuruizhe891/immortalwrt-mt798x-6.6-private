# MTK WiFi7 闭源栈研究记录

> **研究时间**：2026-06-13  
> **研究分支**：`dev/mtk-wifi-research-doc`  
> **研究目标**：系统梳理 TL-7DR7230 v2 上 MTK 闭源 WiFi7 栈（`mt_wifi7` + `warp` + `mtwifi-cfg`）的组成、控制面、加密实现、固件来源和内核兼容性，为后续排障和包选择提供依据。

---

## 1. 研究范围

| 组件 | 仓库路径 |
|------|---------|
| 闭源 AP 驱动 | `package/mtk/drivers/mt_wifi7/` |
| GPL 兼容层 | `package/mtk/drivers/mt_wifi_cmn/` |
| WED/WOCPU 卸载驱动 | `package/mtk/drivers/warp/` |
| UCI ↔ 驱动配置转换 | `package/mtk/applications/mtwifi-cfg/` |
| LuCI 无线页面 | `package/mtk/applications/luci-app-mtwifi-cfg/` |
| e2p 提取与补丁 | `target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p`、`target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p` |

---

## 2. 核心结论（5 行摘要）

1. **接口是 WEXT**：`CONFIG_MTK_WIFI7_CFG80211_SUPPORT` 未启用，依赖 `WIRELESS_EXT` / `WEXT_PRIV`；接口名为 `ra0`/`rai0`。
2. **AP 加密在驱动内完成**：UCI 加密字符串通过 `mtwifi_defs.lua` 映射为 `AuthMode`/`EncrypType` 写入 `.dat`，由闭源驱动内部实现 WPA2/WPA3/OWE，不调用 `hostapd`。
3. **WOCPU 固件来自 warp 包**：`/lib/firmware/7988_WOCPU*_RAM_CODE_release.bin` 由 `package/mtk/drivers/warp/src/bin/` 安装，不可用 `linux-firmware` 替换。
4. **GPL 符号通过 `mt_wifi_cmn` 包装**：补丁 `971-fix-gpl-symbol-ktime-get.patch` 避免闭源 `mt_wifi.ko` 直接导出 GPL-only 符号。
5. **当前配置已启用 WPA3/OWE**：`.config` 中 `CONFIG_MTK_WIFI7_WPA3_SUPPORT=y`、`CONFIG_MTK_WIFI7_OWE_SUPPORT=y`。

---

## 3. 阅读的文件与关键发现

### 3.1 `package/mtk/drivers/mt_wifi7/Makefile`

- `PKG_KCONFIG` 列表中包含 `WIRELESS_EXT`、`WEXT_SPY`、`WEXT_PRIV`、`CFG80211_SUPPORT`、`WPA3_SUPPORT`、`OWE_SUPPORT` 等。
- `KernelPackage/mt_wifi7` 的 `DEPENDS` 有条件地依赖 `kmod-cfg80211`：
  ```makefile
  DEPENDS:=... +MTK_WIFI7_CFG80211_SUPPORT:kmod-cfg80211 +kmod-mt_wifi_cmn
  ```
- 当 `CONFIG_MTK_WIFI7_CFG80211_SUPPORT=y` 时，会加入 mac80211-backport 头路径，并定义 `-DNO_MTK_WEXT_PRIV`。
- 安装阶段把多个 fallback EEPROM BIN 安装到 `/lib/firmware/`，包括：
  - `MT7992_EEPROM.bin`
  - `MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin`
  - `MT7992_MT7978_MT7979_EEPROM_BE6500_iPAiLNA.bin`

### 3.2 `package/mtk/drivers/mt_wifi7/config.in`

- `MTK_WIFI7_BASIC_FUNC` 默认选中：
  ```kconfig
  select MTK_WIFI7_WIRELESS_EXT
  select MTK_WIFI7_WEXT_SPY
  select MTK_WIFI7_WEXT_PRIV
  ```
- `MTK_WIFI7_CFG80211_SUPPORT` 默认 `n`，且 `HOSTAPD_MBSS_SUPPORT`、`CUSTOMISED_HOSTAPD_SUPPORT`、`APCLI_SUPPLICANT_SUPPORT`、`WDS_STA_SUPPORT`、`VLAN_GTK_SUPPORT`、`RADIUS_MAC_AUTH_SUPPORT` 都依赖它。
- `MTK_WIFI7_WPA3_SUPPORT` 和 `MTK_WIFI7_OWE_SUPPORT` 默认 `n`，但在当前 `.config` 中已显式启用。

### 3.3 `package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_defs.lua`

- 定义了 `vif_cfgs` 默认值，如 `AuthMode=OPEN`、`EncrypType=NONE`、`PMFMFPC=0` 等。
- `enc2dat` 表是 UCI 加密到驱动 `AuthMode`/`EncrypType` 的核心映射：
  - `psk2` → `WPA2PSK,AES`
  - `sae` → `WPA3PSK,AES`
  - `sae-mixed` → `WPA2PSKWPA3PSK,AES`
  - `owe` → `OWE,AES`
  - `sae+gcmp256` → `WPA3PSK,GCMP256`
- `chip_cfgs` 中只有 `beacon_int` / `WHNAT` 两项跨 band 共享配置。
- `iwpriv_ap_cfgs` 包含 `kicklow`（`KickStaRssiLow`）和 `assocthres`（`AssocReqRssiThres`）。

### 3.4 `package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_cfg`

- `mtwifi_cfg_setup()` 是核心控制函数：
  1. 读取 JSON 配置（来自 netifd）。
  2. 通过 `l1dat_parser` 定位 `.dat` 文件。
  3. 根据 `band` 和 `htmode` 计算 `WirelessMode`、`HT_BW`、`VHT_BW`。
  4. 根据 `cfg.config.encryption` 查 `defs.enc2dat` 得到 `AuthMode` / `EncrypType`。
  5. 自动设置 PMF 参数（`PMFMFPC` / `PMFMFPR` / `PMFSHA256`）。
  6. 写入 `.dat` 后 down/up VIF；若触及 `reinstall_cfgs` 则 rmmod/modprobe 重新加载驱动。
- `mtwifi_reinstall()` 按顺序卸载/加载：
  ```lua
  os.execute("rmmod mtk_warp_proxy")
  os.execute("rmmod mtk_warp")
  os.execute("rmmod mt_wifi")
  -- ...
  os.execute("modprobe mt_wifi")
  os.execute("modprobe mtk_warp")
  os.execute("modprobe mtk_warp_proxy")
  ```
- `__exec_iwpriv_cmd()` 通过 `iwpriv` 下发私有 ioctl。

### 3.5 `package/mtk/applications/mtwifi-cfg/files/netifd/mtwifi.sh`

- netifd wireless driver 脚本。
- `drv_mtwifi_setup()`：
  - `ubus -t 120 wait_for network.interface.lan`
  - 用 `l1util get $dev ext_ifname` / `apcli_ifname` 取接口前缀。
  - 为每个 `wifi-iface` 分配 `mtwifi_ifname`（`ra0`、`ra1` ... `rai0` ...）。
  - `json_dump | /sbin/mtwifi_cfg setup` 触发配置下发。
- `drv_mtwifi_teardown()`：调用 `/sbin/mtwifi_cfg down $dev`。

### 3.6 `package/mtk/applications/mtwifi-cfg/files/l1util/l1dat_parser.lua`

- 运行时解析 `/etc/wireless/l1profile.dat`。
- 生成两张反向索引：
  - `ifname_ridx[ifname]`
  - `devname_ridx[devname]`（格式 `<芯片名>_<mainidx>_<subidx>`，例如 `MT7992_1_1`）
- DBDC 场景下，一个 `main_ifname=ra0;rai0` 会被拆成两个虚拟设备。

### 3.7 `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c`

- 硬编码 SKU：
  ```c
  static UINT32 mt7992_get_sku_decision(RTMP_ADAPTER *ad)
  {
      UINT32 sku_type = MT7992_SKU_BE7200_MT7975_MT7979;
      MTWF_PRINT("...SKU: #%d.MT7992-BE7200-7975-7979 (forced for TL-7DR7230)...");
      return sku_type;
  }
  ```
- 该 SKU 决定：
  - A-Die 初始化路径（adie0=MT7975，adie1=MT7979）。
  - TX power table、天线映射。
  - `BW80DedicatedZWSupport = TRUE`。
  - fallback EEPROM BIN 路径：`MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin`。

### 3.8 `package/mtk/drivers/warp/Makefile`

- 目标为 MT7988 时 `WARP_VERSION=3`。
- `KernelPackage/warp/install` 仅在 `CONFIG_WED_HW_RRO_SUPPORT=y` 时复制固件：
  ```makefile
  cp $(PKG_BUILD_DIR)/bin/*WOCPU*_RAM_CODE_release.bin $(1)/lib/firmware/;
  ```
- 固件源路径为 `package/mtk/drivers/warp/src/bin/7988_WOCPU{0,1,2}_RAM_CODE_release.bin`。

### 3.9 `package/mtk/drivers/mt_wifi_cmn/Makefile`

- 提供 `mt_ktime_get`、`mt_ktime_get_with_offset`、`mt_ktime_get_boottime_ns`、`mt_ktime_get_real_ts64` 等符号。
- 当 `CFG80211_SUPPORT` 未启用时，不会依赖 `kmod-cfg80211`。

### 3.10 兼容性补丁

#### `970-fix-linux-6.6-fortify-warnings.patch`
- 把 `memset(p_cap, 0, 8)` 改成按字段循环清零。
- 把 `memcpy(p_cap, &(pEntry->RrmEnCap), sizeof(...))` 改成逐字节复制。
- 把多处通过 `.Octet` 灵活数组成员访问的 `memcpy` 改成 `offsetof` 计算地址。

#### `971-fix-gpl-symbol-ktime-get.patch`
- 从 `mt_wifi.ko` 中删除 `mt_ktime_get`、`mt_ktime_get_with_offset`、`mt_ktime_get_boottime_ns` 的 EXPORT_SYMBOL。
- 在 `mt_wifi_cmn.ko` 中提供这些包装函数。
- 把所有调用点从 `ktime_get()` 改为 `mt_ktime_get()`。

#### `972-fix-PeerProbeReqSanity.patch`
- 原代码假设 Probe Request 中 SSID IE 一定是第一个 IE，某些客户端会在前面加 vendor IE 导致拒绝。
- 补丁改为扫描整个 IE 列表寻找 SSID IE。

### 3.11 `package/mtk/drivers/mt_wifi7/files/wifi_e2p.init`

- procd boot 阶段（START=07）检查并生成 `/lib/firmware/e2p`。
- 读取 `/etc/wireless/l1profile.dat` 得到 `EEPROM_offset` / `EEPROM_size`。
- 用 `head -c` 精确提取；非零 offset 时用 `dd skip + tail + head` fallback。
- Patch 真实 MAC（TP-Link factory 偏移 `0x1e001c`）到 e2p 和 fallback BIN。

### 3.12 `.config` 确认

执行：
```bash
grep -E "CONFIG_MTK_WIFI7_(CFG80211|WIRELESS_EXT|WEXT_PRIV|WPA3|OWE|WHNAT|FAST_NAT|MT7992|DOT11_BE|UNIFIED_COMMAND)" .config
```

结果：
```
# CONFIG_MTK_WIFI7_CFG80211_SUPPORT is not set
CONFIG_MTK_WIFI7_DOT11_BE_SUPPORT=y
CONFIG_MTK_WIFI7_FAST_NAT_SUPPORT=y
CONFIG_MTK_WIFI7_OWE_SUPPORT=y
CONFIG_MTK_WIFI7_UNIFIED_COMMAND=y
CONFIG_MTK_WIFI7_WHNAT_SUPPORT=m
CONFIG_MTK_WIFI7_WPA3_SUPPORT=y
```

`WIRELESS_EXT` / `WEXT_SPY` / `WEXT_PRIV` 由 `BASIC_FUNC` 默认选中，未在 `.config` 中直接出现，但在 `config.in` 中可确认。

---

## 4. 常见误区与决策建议

| 误区 | 事实 |
|------|------|
| 可以用 `hostapd_cli` 控制 `ra0` | ❌ MTK 闭源驱动不运行 hostapd，控制面是 `mtwifi-cfg` + `iwpriv` |
| 启用 `CFG80211_SUPPORT` 就能用 `iw` / `hostapd` | ⚠️ 会切换整个控制面，与 `mtwifi-cfg` + LuCI 不兼容 |
| AP 模式 WPA3 需要 `hostapd-openssl` | ❌ 驱动内部完成，`wpad-openssl` 主要用于 STA/AP-Client/WDS |
| 可以用 `linux-firmware` 的 `mt7988_wo_*.bin` | ❌ 必须与 `warp/src/bin/7988_WOCPU*_RAM_CODE_release.bin` 匹配 |

---

## 5. 后续可深入研究的方向

> **更新**：以下方向已在本文件后续章节中继续深入研究。6G 国家码与信道支持因当前 `.config` 未启用 `CONFIG_MTK_WIFI7_6G_SUPPORT` 且非当前重点，暂不展开。

1. **`mtwifi-cfg` 中 DBDC 重载逻辑的死锁问题已解决**：当前实现改为后台 `lock -w /tmp/mtwifi.lock` 异步触发 `/sbin/wifi up`，并配合 `/sys/module` 与 `/sys/class/net` 轮询；详细补丁状态见 [`docs/archive/MTK_mtwifi_cfg_Research.md` 第 4.3 节](MTK_mtwifi_cfg_Research.md#43-当前仓库的补丁状态)。第 11.4 节保留历史分析。
2. WARP/WED 卸载与 HNAT 的交互（`WHNAT=1` 时数据路径） → 见第 11.2、11.3 节。
3. `mt7992.c` 中 SKU 硬编码对 DFS / `BW80DedicatedZW` 的具体影响 → 见第 11.5 节。
4. `mt_wifi7` e2p 加载时序与 fallback 问题 → 见第 11.6 节。

---

## 7. HNAT / WED / WHNAT 耦合详细研究

> 研究动机：固件中的性能与稳定性问题多与数据路径卸载有关。WHNAT（WiFi Hardware NAT）依赖 HNAT PPE、WED/WARP 硬件引擎、WiFi 驱动三者协同工作，任一环节初始化失败或状态不一致都会引起吞吐下降或 panic。

### 7.1 相关文件

| 组件 | 文件 |
|------|------|
| HNAT PPE hook | `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat.c` |
| HNAT 数据路径 | `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_nf_hook.c` |
| HNAT 结构/标记 | `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat.h` |
| WHNAT 主入口 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/woe_main.c` |
| WED 数据路径 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/wed.c` |
| WDMA 映射 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/wdma.c` |
| WARP WiFi 接口 | `package/mtk/drivers/warp/src/warp_wifi.c` |

### 7.2 HNAT 向 WHNAT 导出的 hook

`hnat.c` 中 `hnat_enable_hook()`：

```c
if (hnat_priv->data->whnat) {
    ra_sw_nat_hook_rx =
        (hnat_priv->data->version == MTK_HNAT_V2 ||
         hnat_priv->data->version == MTK_HNAT_V3) ?
         mtk_sw_nat_hook_rx : NULL;
    ra_sw_nat_hook_tx = mtk_sw_nat_hook_tx;
    ppe_dev_register_hook = mtk_ppe_dev_register_hook;
    ppe_dev_unregister_hook = mtk_ppe_dev_unregister_hook;
    ra_sw_nat_clear_bind_entries = foe_clear_all_bind_entries;
    hnat_get_wdma_tx_port = mtk_get_wdma_tx_port;
    hnat_get_wdma_rx_port = mtk_get_wdma_rx_port;
    hnat_set_wdma_pse_port_state = mtk_set_wdma_pse_port_state;
}
```

这些函数指针是 HNAT 与 WHNAT 之间的“约定”。`mt_wifi7` 的 WHNAT 插件通过它们把 WiFi 接口注册进 HNAT，并在收发路径上更新 PPE entry。

### 7.3 WiFi 接口注册流程

`mtk_ppe_dev_register_hook(struct net_device *dev)`（`hnat_nf_hook.c`）：

1. 跳过非 WHNAT 接口（`IS_WHNAT(dev)` 为 false 时返回）。
2. 如果 `ext_if` 表中还没有该设备名，分配 `extdev_entry` 并加入 `ext_if[]`。
3. `dev_hold(dev)` 并把 `dev` 指针存入 `hnat_priv->wifi_hook_if[i]`。

`IS_WHNAT(dev)` 的定义（`hnat.h`）：

```c
#define IS_WHNAT(dev)                           \
    ((hnat_priv->data->whnat &&                 \
     (get_wifi_hook_if_index_from_dev(dev) != 0)) ? 1 : 0)
```

这是一个循环依赖判据：接口需要先被注册到 `wifi_hook_if[]`，`IS_WHNAT` 才为 true；而 `mtk_ppe_dev_register_hook` 内部又会检查 `find_extif_from_devname(dev->name)`。实际执行顺序由 `mt_wifi7` WHNAT 插件在接口 up 时调用 `ppe_dev_register_hook` 完成。

### 7.4 MT7988 的 HNAT 版本

`hnat.c` 末尾定义了多个 `mtk_hnat_data`：

```c
static const struct mtk_hnat_data hnat_data_v5 = {
    .num_of_sch = 4,
    .whnat = true,
    .per_flow_accounting = true,
    .mcast = false,
    .version = MTK_HNAT_V3,
    ...
};
```

MT7988 使用 `hnat_data_v5`，因此 `whnat = true`、`version = MTK_HNAT_V3`。这对应 `hnat_enable_hook()` 中 `ra_sw_nat_hook_rx = mtk_sw_nat_hook_rx` 的分支。

### 7.5 PPE entry 中的 WED 标记

`hnat.h`：

```c
#define FOE_MAGIC_WED0 0x78
#define FOE_MAGIC_WED1 0x79
#define FOE_MAGIC_WED2 0x7A
#define FROM_WED(skb) ((skb_hnat_iface(skb) == FOE_MAGIC_WED0) || \
                       (skb_hnat_iface(skb) == FOE_MAGIC_WED1) || \
                       (skb_hnat_iface(skb) == FOE_MAGIC_WED2))
```

- 当 skb 从 WED 方向上来时，`skb_hnat_iface(skb)` 会被设置为 `FOE_MAGIC_WED*`。
- `hnat_nf_hook.c` 在多处判断 `FROM_WED(skb)`，跳过 GMAC 专用的 VLAN/DSA 处理。
- `mtk_sw_nat_hook_tx()` 负责把发往 WiFi 的 PPE entry 的 `INFO2.dp`、端口管理、2nd VLAN 等字段更新为 WED 所需值，并把 entry 置为 `BIND`。

### 7.6 g_ppdev NULL 指针问题

`ppd_dev_setting()` 逻辑：

1. 尝试找到 `br-lan`，遍历其 lower dev，取第一个 UP + carrier ok 的设备赋给 `g_ppdev`。
2. 如果失败，依次尝试 `eth2`、`hnat`、`eth1`、`eth0`。
3. 最后打印当前 rx/tx 设备名；若任一为空则打印 `g_ppdev or ppd_dev is NULL`。

触发点：每次网络设备 UP/CHANGE/GOING_DOWN/REGISTER/UNREGISTER 以及 `MTK_FE_RESET_NAT_DONE` 都会调用 `ppd_dev_setting()`。

脆弱函数：

- `do_hnat_ext_to_ge()`：原代码 `skb->dev = hnat_priv->g_ppdev; dev_queue_xmit(skb);`
- `do_hnat_mape_w2l_fast()`：原代码也有类似逻辑。

修复：v7.0 增加 NULL 检查，若 `g_ppdev` 为 NULL 则直接返回失败，不发送 skb。启动早期看到 NULL 提示是正常状态，稳定后应出现具体设备名。

### 7.7 WARP 与 mt_wifi7 WHNAT 的分工

| 功能 | WARP (`kmod-warp`) | mt_wifi7 WHNAT 插件 |
|------|-------------------|---------------------|
| WED 硬件初始化 | ✅ `wed.c` | ❌ |
| WOCPU 固件加载 | ✅ `warp_wo.c` / `warp_fwdl.c` | ❌ |
| RX page/token buffer | ✅ `warp_rx_page_bm.c` | ❌ |
| WiFi chip TX/RX ring 绑定 | ❌ | ✅ `woe_wifi.h/.c` |
| 调用 HNAT hook | ❌ | ✅ `woe_main.c` / `wed.c` |
| WDMA 端口映射 | ✅（独立 WDMA） | ✅ `wdma.c` |

> **说明**：上表中“mt_wifi7 WHNAT 插件”指 `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/` 目录下的旧实现。当前 MT7988/WARP_V2 的 Makefile 已将该目录注释掉，旧代码仅作历史参考；WHNAT hook（调用 HNAT、注册 WiFi 接口、WED TX/RX 元数据写入）实际由 `package/mtk/drivers/warp/` 驱动实现。

实际启动顺序（推测）：

1. `kmod-mediatek_hnat` 先加载，初始化 PPE，`hnat_enable_hook()` 注册 WHNAT hook 函数指针。
2. `kmod-warp` 加载，probe WED platform device，加载 WOCPU 固件。
3. `kmod-mt_wifi7` 加载，WARP 驱动（`kmod-warp`）中的 WED/WHNAT 接口绑定到 `mediatek,wed` platform device，调用 HNAT hook 注册 WiFi 接口。
4. WiFi 接口 up 后，PPE 学习流表，WHNAT/WED 开始卸载数据路径。

### 7.8 关键配置开关

```
CONFIG_MTK_WIFI7_WHNAT_SUPPORT=m
CONFIG_MTK_WIFI7_FAST_NAT_SUPPORT=y
```

`mt_wifi7/Makefile`：

```makefile
ifneq ($(CONFIG_MTK_WIFI7_FAST_NAT_SUPPORT), )
ifneq ($(CONFIG_MTK_WIFI7_WHNAT_SUPPORT), )
  DEPENDS+=+kmod-mediatek_hnat
endif
endif
```

因此：

- 若关闭 `WHNAT_SUPPORT` 或 `FAST_NAT_SUPPORT`，`mt_wifi7` 不再依赖 HNAT，但 WED/WOCPU 仍可能工作（只做 WiFi 侧卸载，不走 PPE）。
- 若两者都开但 HNAT 加载失败，WiFi 数据路径会回退到 CPU 转发，吞吐大幅下降。

### 7.9 调试命令

| 命令 | 用途 |
|------|------|
| `lsmod \| grep -E "mt_wifi\|warp\|hnat"` | 确认三个核心模块都加载 |
| `cat /proc/mtkhnat/mib` | 查看 HNAT 命中/未命中统计 |
| `cat /proc/mtkhnat/foe_dump` | 查看 PPE entry |
| `cat /sys/kernel/debug/wed/*` | WED debugfs（如存在） |
| `dmesg \| grep -E "whnat\|wed\|warp\|hnat"` | 查看初始化日志 |
| `iwpriv ra0 set WHNAT=0/1` | 临时关闭/开启 WHNAT（若驱动支持） |

### 7.10 已知风险点

1. **模块加载顺序**：如果 HNAT 后加载，WHNAT hook 函数指针为 NULL，`mt_wifi7` 调用时会崩溃。实际 `mt_wifi7` Makefile 的 DEPENDS 保证了包依赖，但运行时 modprobe 顺序仍由 autoload 编号决定（`mt_wifi`=61，`mtk_warp`=60，`mediatek_hnat` 由 target 决定）。
2. **接口热插拔**：WiFi 接口反复 up/down 会导致 `mtk_ppe_dev_register/unregister_hook` 频繁调用，若 `hnat_priv` 已释放会 use-after-free。
3. **br-lan 重建**：每次 `br-lan` 重建都会触发 `ppd_dev_setting()`，若期间有流量经过 `do_hnat_mape_w2l_fast`，NULL 检查可避免空指针发送 skb。
4. **WED ring 配置与射频模式不匹配**：例如 4T4R + 160MHz 下 token 数量不足，会导致 WED TX 阻塞，表现为 ping 正常但吞吐极低。

---

## 8. WED 数据路径深度研究

> 研究动机：WED/WARP 是 MT7988 上 WiFi 吞吐的主要卸载路径。理解 ring、token、buffer manager 的初始化与交互，有助于定位“ping 通但吞吐低”“高并发 panic”“WOCPU 加载失败”等问题。

### 8.1 关键文件

| 组件 | 文件 |
|------|------|
| WED 主逻辑 | `package/mtk/drivers/warp/src/wed.c` |
| TX Buffer Manager v2 | `package/mtk/drivers/warp/src/warp_tx_bm_v2.c` |
| RX Token / Buffer | `package/mtk/drivers/warp/src/warp_rx_tkid.c`、`warp_rx_bm.c`、`warp_rx_page_bm.c` |
| WED v3 硬件初始化 | `package/mtk/drivers/warp/src/regs/reg_v3/warp_hw.c` |
| WHNAT proc 入口 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/woe_proc.c` |
| WARP proc 入口 | `package/mtk/drivers/warp/src/warp_proc.c` |

### 8.2 WED 版本与能力

MT7988 使用 `WARP_VERSION=3`，对应 `regs/reg_v3/`。`warp_conf_hwcap()` 中设置的能力位（`wed.h`）：

```c
WED_HW_CAP_32K_TXBUF      = BIT(0),   // 32K TX buffer 描述符
WED_HW_CAP_RX_OFFLOAD     = BIT(1),   // RX 卸载到 WED
WED_HW_CAP_RX_BYPASS      = BIT(2),
WED_HW_CAP_RX_KO          = BIT(3),
WED_HW_CAP_RX_WOCPU       = BIT(4),   // RX 路径由 WOCPU 处理
WED_HW_CAP_TXD_PADDING    = BIT(5),
WED_HW_CAP_DYN_TXBM       = BIT(6),   // 动态 TX buffer manager
WED_HW_CAP_DYN_RXBM       = BIT(7),   // 动态 RX buffer manager
WED_HW_CAP_PASSIVE_INT    = BIT(8),
WED_HW_CAP_RRO_DBG_MODE   = BIT(9),
WED_HW_CAP_RRO_DBG_MEMCPY_MODE = BIT(10),
```

MT7988 实际启用（`warp_conf_hwcap()`）：

```c
wed->hw_cap |= WED_HW_CAP_32K_TXBUF;
wed->hw_cap |= WED_HW_CAP_RX_OFFLOAD;
wed->hw_cap |= WED_HW_CAP_RX_WOCPU;
if (wed->sub_ver)
    wed->hw_cap |= WED_HW_CAP_TXD_PADDING;
```

### 8.3 TX 数据路径

#### 8.3.1 TX Buffer Manager（v2）

`warp_tx_bm_v2.c` 中的 `wed_txbm_init()`：

```c
res->tkn_grp_sz = 0x80;    // 128 token 一组
res->token_num = hw->tx_token_nums - hw->sw_tx_token_nums;
res->tkn_vld_grp = res->token_num / res->tkn_grp_sz;
res->token_start = 0;
res->token_end = res->token_start + res->token_num - 1;

bm->ring_len = 65536;
bm->txd_len = sizeof(struct warp_bm_txdmad);
bm->pkt_num = hw->tx_buf_nums;
bm->pkt_size = hw->tx_pkt_size;
bm->hif_dev = hw->hif_dev;
```

- `token_num`：WOCPU/WED 硬件可见的 token 总数。
- `pkt_num`：预先分配的 DMA packet buffer 数量。
- `ring_len`：BM ring 长度固定 65536，但有效条目由 `pkt_num` 决定。

每个 TX descriptor（`warp_bm_txdmad`）包含：

```c
struct warp_bm_txdmad {
    __le32 sdp0;    // buffer DMA 地址低 32 位
    __le32 token;   // token_id + sdp0 高 4 位（64bit 地址时）
};
```

`wed_tx_bm_dma_cb_init()` 用 `idr_alloc()` 把 token id 映射到 packet buffer，并把 `pkt_pa` 写入 descriptor。这样 WED 硬件可以用 token id 反查 buffer，无需遍历 skb。

#### 8.3.2 WED TX Ring

`wed.c` 中的 `wed_tx_ring_init()` 按 WiFi chip 的 TX ring 数量（`hw->tx_ring_num`）分配 `warp_txdmad` descriptor ring：

```c
ring_ctrl->ring_num = hw->tx_ring_num;
ring_ctrl->txd_len = hw->txd_size;
```

每个 descriptor 初始标记为 `WED_CTL_DMA_DONE`（`tx_dma_cb_init()`）。WiFi 驱动把要发送的帧填入 ring 后，WED 读取 descriptor 并通过 WDMA 送往 HNAT / GMAC。

#### 8.3.3 从协议栈到 WED 的简要流程

1. 协议栈通过 `ra0`/`rai0` 调用 `ndo_start_xmit()`。
2. WHNAT 插件判断 `hw_tx_en` 和 `wifi_hw_tx_allow()`；若允许硬件卸载，skb 进入 WED。
3. WED 从 TX BM 取一个 token，把 skb 映射到预分配 buffer，构造 `warp_bm_txdmad`。
4. 把 descriptor 写入对应 TX ring，更新 producer index。
5. WED/WDMA 把帧送到 PPE / GMAC；HNAT 若已绑定，直接根据 PPE entry 转发，不再经过 CPU。
6. TX done 中断时，WED 根据 token id 回收 buffer。

> 关键点：token 耗尽或 BM ring 溢出时，WED 会阻塞新包，表现为“ping 正常但 iperf 吞吐极低”。

### 8.4 RX 数据路径

#### 8.4.1 RX Token

`warp_rx_tkid.c` 中的 `wed_rx_tkid_init()`：

```c
rx_tkid->tkn_grp_sz = 0x80;              // 128 token 一组
rx_tkid->token_num = hw->hw_rx_token_num;
rx_tkid->tkn_vld_grp = rx_tkid->token_num / rx_tkid->tkn_grp_sz;
rx_tkid->ring_len = rx_tkid->token_num;
rx_tkid->rxd_len = sizeof(struct warp_tkid_rxdmad);
```

RX 方向同样用 token 机制：硬件收到帧后返回 token，驱动用 token 找到对应的 skb buffer。

#### 8.4.2 WED RX Ring

`wed.c` 中的 `wed_rx_ring_init()`：

```c
ring_ctrl->ring_num = hw->rx_ring_num > min_ring_num ?
    hw->rx_ring_num : min_ring_num;
ring_ctrl->rxd_len = hw->rxd_size;
```

对于索引 `>= hw->rx_ring_num` 的 ring，标记为 `spare=true`，长度固定 `WED_MIN_RX_RING_SIZE=4`，作为硬件保留环。

`rx_dma_cb_init()` 设置 `rxd->sdl0 |= (1 << TO_HOST_SHIFT)`，表示收到后上送主机。

#### 8.4.3 RX 到 HNAT 的标记

WED 收到帧后，会在 skb 上设置 HNAT tag：`FOE_MAGIC_WED0`/`WED1`/`WED2`（`hnat.h` 中定义）。HNAT 收到这类 skb 后，通过 `FROM_WED(skb)` 判断来源，并跳过 GMAC 专用处理。

### 8.5 WED 调试 proc

WHNAT 在 `/proc/whnat_ctrl/whnatX/` 下创建多个 proc 节点：

| 节点 | 用途 |
|------|------|
| `wed` | WED TX/RX ring、token、dynamic BM 状态 |
| `wdma` | WDMA ring 状态 |
| `ctrl` | `HW_TX_EN`、`CR_MIRROR_EN` 开关 |
| `cr` | 直接读写 WED/WDMA/WIFI CR |
| `stat` | 全局状态、日志级别、SER 触发 |
| `tx`/`rx` | TX/RX 顶层统计 |
| `tracer` | CPU tracer 配置 |

`wed` 节点的常用命令（`woe_proc.c`）：

```
echo 0 > wed        # WED_PROC_TX_RING_BASIC
echo 1 > wed        # WED_PROC_TX_BUF_BASIC
echo 2 [tkid] > wed # WED_PROC_TX_BUF_INFO
echo 3 [ringid] [idx] > wed  # WED_PROC_TX_RING_CELL
echo 4 [ringid] [idx] > wed  # WED_PROC_TX_RING_RAW
echo 5 > wed        # WED_PROC_DBG_INFO
echo 6 > wed        # WED_PROC_TX_DYNAMIC_FREE
echo 7 > wed        # WED_PROC_TX_DYNAMIC_ALLOC
echo 8 > wed        # WED_PROC_TX_FREE_CNT
```

`ctrl` 节点：

```
echo 0 1 > ctrl     # TYPE_HW_TX_EN = 1
echo 0 0 > ctrl     # TYPE_HW_TX_EN = 0（关闭硬件 TX 卸载）
echo 1 1 > ctrl     # TYPE_CR_MIRROR_EN = 1
```

`stat` 节点：

```
echo 0 > stat       # WHNAT_DBG_OFF
echo 1 > stat       # WHNAT_DBG_ERR
echo 2 > stat       # WHNAT_DBG_INF
echo 10 > stat      # 触发 SER
echo 11 > stat      # dump WED SER 计数
```

`cr` 节点用法：

```
echo [0:WED|1:WDMA|2:WIFI] [0:READ|1:WRITE] [ADDR] {VALUE} > cr
```

> 注意：这些 proc 节点需要 root；错误地写 CR 可能导致 WED 死锁或 panic。

### 8.6 WED 常见问题排查思路

| 现象 | 优先检查 |
|------|---------|
| ping 通但吞吐极低 | `/proc/whnat_ctrl/whnat0/wed` 的 token/budget；`dmesg` 是否有 WED TX busy |
| 高并发 panic | WED ring 溢出、dynamic BM 失败、`g_ppdev` NULL |
| WOCPU 加载失败 | `/lib/firmware/7988_WOCPU*_RAM_CODE_release.bin` 是否存在；`dmesg` 中 `warp` probe |
| RX 丢包严重 | RX BM ring 是否耗尽；`WED_RX_HW_RRO_*` 配置 |
| 关闭 WHNAT 后正常 | 尝试 `echo 0 0 > /proc/whnat_ctrl/whnat0/ctrl` 关闭 HW_TX_EN 确认是 WED 路径问题 |

---

## 9. WOCPU 固件加载机制

> **说明**：MTK 固件/EEPROM/WOCPU 的完整研究与说明文档已单独整理到 `docs/archive/MTK_Wifi_Firmware_Research.md`。本章保留简要记录，细节请参见该文档。

### 9.1 固件来源与命名

WOCPU 固件来自 `package/mtk/drivers/warp/src/bin/`，不是 `linux-firmware`：

```
7988_WOCPU0_RAM_CODE_release.bin
7988_WOCPU1_RAM_CODE_release.bin
7988_WOCPU2_RAM_CODE_release.bin
```

`package/mtk/drivers/warp/src/Makefile`：

```makefile
ifeq ($(CONFIG_WARP_CHIPSET), mt7988)
    ...
endif
```

安装阶段：

```makefile
cp $(PKG_BUILD_DIR)/bin/*WOCPU*_RAM_CODE_release.bin $(1)/lib/firmware/;
```

### 9.2 运行时加载逻辑

`package/mtk/drivers/warp/src/mcu/warp_fwdl.c` 中 `warp_fw_init()`：

```c
print_ret = snprintf(chip_name, strlen(WARP_CHIP_SET)+1, "%s", WARP_CHIP_SET);
if (warp->wed.ver == 2 && warp->wed.sub_ver == 0) {
    snprintf(bin_name, sizeof(bin_name),
        "%s_WOCPU%d_RAM_CODE_release.bin", chip_name, warp->idx);
} else {
    // 去掉 chip_name 前两位，例如 mt7988 -> 7988
    memcpy(bin_name, &chip_name[2], strlen(WARP_CHIP_SET)-2);
    snprintf(&bin_name[(strlen(WARP_CHIP_SET)-2)], ...,
        "_WOCPU%d_RAM_CODE_release.bin", warp->idx);
}

if (request_firmware_direct(&fw_entry, bin_name, &pdev->dev) != 0) {
#ifdef CONFIG_WARP_WO_EMBEDDED_LOAD
    // fallback 到 build 时内嵌的 WO*_firmware.h
#else
    goto err_out;
#endif
}
```

因此 MT7988 实际请求的文件名是：

```
/lib/firmware/7988_WOCPU0_RAM_CODE_release.bin
/lib/firmware/7988_WOCPU1_RAM_CODE_release.bin
/lib/firmware/7988_WOCPU2_RAM_CODE_release.bin
```

### 9.3 固件格式与加载流程

`warp_fwdl_mcu_mode()` 从固件尾部解析 common tailer 和 region tailers：

```c
img_ptr = img_ptr_tail - FW_V3_COMMON_TAILER_SIZE;
img_get_8bit(&fw_info->chip_id, &img_ptr, sizeof(fw_info->chip_id));
img_get_8bit(&fw_info->eco_ver, &img_ptr, sizeof(fw_info->eco_ver));
img_get_8bit(&fw_info->num_of_region, &img_ptr, sizeof(fw_info->num_of_region));
img_get_8bit(&fw_info->format_ver, &img_ptr, sizeof(fw_info->format_ver));
...
img_get_32bit(&fw_info->crc, &img_ptr, 1);
```

每个 region tailer 包含：

```
Decomp crc
Decomp size
Decomp block size
Target address
Download size
Feature set
```

加载步骤：

1. `request_firmware_direct()` 或 fallback 到内嵌数组。
2. 按 region 把固件拷贝到 device tree 预留的内存（EMI/ILM/DLM）。
3. `warp_fwdl_write_start_address(ctrl, ctrl->region[0].base_addr_pa, wed_idx)`。
4. `warp_fwdl_reset(ctrl, 1, wed_idx)` 释放 WOCPU reset。
5. `warp_fwdl_ready_check_mcu_mode()` 轮询 `WED_DUMMY_CR_FWDL`，值为 0 表示 WOCPU ready。

### 9.4 Device Tree 节点

MT7988 相关节点（`warp_mt7988.c`）：

```c
#define WOCPU0_EMI_DEV_NODE "mediatek,wocpu0_emi"
#define WOCPU1_EMI_DEV_NODE "mediatek,wocpu1_emi"
#define WOCPU2_EMI_DEV_NODE "mediatek,wocpu2_emi"
#define WOCPU0_ILM_DEV_NODE "mediatek,wocpu0_ilm"
#define WOCPU1_ILM_DEV_NODE "mediatek,wocpu1_ilm"
#define WOCPU2_ILM_DEV_NODE "mediatek,wocpu2_ilm"
#define WOCPU_DLM_DEV_NODE  "mediatek,wocpu_dlm"

#define WOCPU0_MCUSYS_RESET_ADDR 0x15194050
#define WOCPU1_MCUSYS_RESET_ADDR 0x15294050
```

### 9.5 为什么不能用 linux-firmware 的 mt7988_wo_*.bin

1. **接口版本不同**：WARP 驱动按 `FW_V3_COMMON_TAILER_SIZE` / `FW_V3_REGION_TAILER_SIZE` 解析尾部，linux-firmware 的 bin 没有该 tailer。
2. **WOCPU 启动地址约定不同**：`warp_fwdl_write_start_address()` 写入的 reset 向量地址与 MTK SDK 固件匹配。
3. **运行时请求文件名不同**：驱动请求 `7988_WOCPU*_RAM_CODE_release.bin`，linux-firmware 通常是 `mt7988_wo_*.bin`。
4. **region 布局/解压格式不同**：即使重命名，region 地址和 feature set 也可能不一致，导致 WOCPU 无法启动。

---

## 10. WiFi 调试接口

### 10.1 iwpriv 私有 ioctl 入口

`package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/ap_ioctl.c` 注册 WEXT private ioctl：

```c
ap_iw_handler,    /* SIOCIWFIRSTPRIV + 0x00 */
ap_iw_handler,    /* RT_PRIV_IOCTL = SIOCIWFIRSTPRIV + 0x01 */
ap_iw_handler,    /* RTPRIV_IOCTL_SET = SIOCIWFIRSTPRIV + 0x02 */
...
ap_iw_handler,    /* RTPRIV_IOCTL_SHOW = SIOCIWFIRSTPRIV + 0x11 */
```

用户常用：

```bash
iwpriv ra0 set <Key>=<Value>   # RTPRIV_IOCTL_SET
iwpriv ra0 show <Cmd>          # RTPRIV_IOCTL_SHOW
```

命令分发在 `ap_cfg.c`：

- `RTMP_PRIVATE_AP_SUPPORT_PROC[]`：set 命令表。
- `RTMP_PRIVATE_AP_SHOW_SUPPORT_PROC[]`：show 命令表。

### 10.2 常用 show 命令

来自 `ap_cfg.c` 中 `RTMP_PRIVATE_AP_SHOW_SUPPORT_PROC[]`，节选最常用：

| 命令 | 说明 |
|------|------|
| `stainfo` | 已连接 STA 列表、RSSI、速率、PSM 状态 |
| `peerinfo` | 单个 STA 的详细能力/速率信息 |
| `wtbl` / `wtbltlv` | WTBL（硬件 station table）内容 |
| `mibinfo` | MIB 计数 |
| `channelinfo` | 当前信道、带宽、DFS 状态 |
| `secinfo` | 当前接口安全参数 |
| `driverinfo` / `devinfo` / `sysinfo` | 驱动/设备/系统信息 |
| `trinfo` / `tpinfo` | TX/RX 流量统计 |
| `mlmeinfo` | MLME 状态机 |
| `scaninfo` / `scan_table` | 扫描结果 |
| `stat` / `stat_reset` | 软件统计 |
| `wfdma_dump` | WFDMA ring 状态 |
| `fw_dbg_info` | 固件 debug 信息 |
| `serinfo` / `ser` | SER（Sub-system Error Recovery）状态 |
| `eht_config` / `mldinfo` | WiFi7 EHT / MLO 信息 |
| `device_list` | 物理设备列表 |
| `assoc_dump` | 最近 assoc 帧内容 |

示例：

```bash
iwpriv ra0 show stainfo
iwpriv ra0 show wtbl
iwpriv ra0 show channelinfo
iwpriv ra0 show wfdma_dump
```

### 10.3 常用 set 命令

来自 `RTMP_PRIVATE_AP_SUPPORT_PROC[]`，节选调试相关：

| 命令 | 说明 |
|------|------|
| `Debug=<lvl>` | 设置全局 debug level（0~6） |
| `Debug=<lvl>:<cat>` | 设置某个 category 的 debug level |
| `Debug=<lvl>:<cat>:<sub>` | 设置某个 category + subcategory |
| `DebugCat=<hex>` | 设置全局 DebugCategory 掩码 |
| `DebugOption=<mask>` | 开启增强打印（category/接口/线程/函数行号） |
| `ResetCounter` | 重置统计 |
| `DisConnectSta=<MAC>` | 踢掉指定 STA |
| `DisConnectAllSta` | 踢掉所有 STA |
| `RadioOn=0/1` | 关闭/开启射频 |
| `Channel=<ch>` | 临时切信道 |
| `KickStaRssiLow=<rssi>` | 弱信号踢出门限 |

### 10.4 Debug 级别与 Category

`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_info.c` 中定义：

```c
static PCHAR cat_str[32] = {
    "MISC",     /* 0 */
    "INIT",     /* 1 */
    "HW",       /* 2 */
    "FW",       /* 3 */
    "HIF",      /* 4 */
    "FPGA",     /* 5 */
    "TEST",     /* 6 */
    "RA",       /* 7 */
    "AP",       /* 8 */
    "CLIENT",   /* 9 */
    "TX",       /* 10 */
    "RX",       /* 11 */
    "CFG",      /* 12 */
    "MLME",     /* 13 */
    "PROTO",    /* 14 */
    "SEC",      /* 15 */
    "PS",       /* 16 */
    "POWER",    /* 17 */
    "COEX",     /* 18 */
    "P2P",      /* 19 */
    "TOKEN",    /* 20 */
    "CMW",      /* 21 */
    "BF",       /* 22 */
    "CHN",      /* 23 */
    "MLO",      /* 24 */
    "CCN34",    /* 25 */
    "INTF",     /* 26 */
    "ANDLINK",  /* 27 */
    "CFG80211", /* 28 */
};
```

Debug level 范围 `0~6`：`OFF`/`ERROR`/`WARN`/`INFO`/`DEBUG`/`TRACE`/`MAX`（具体定义见 `rt_linux.c`）。

常用示例：

```bash
# 全局开到 INFO
iwpriv ra0 set Debug=3

# 只开 TX category 的 DEBUG
iwpriv ra0 set Debug=4:10

# 只开 RX 的 AMPDU subcategory（cat=11, sub=5）
iwpriv ra0 set Debug=4:11:5

# 查看当前 category 列表
iwpriv ra0 set Debug=?

# 查看 TX category 下所有 subcategory 状态
iwpriv ra0 set Debug=3:10:?
```

subcategory 示例（节选）：

| Category | Sub | 名称 |
|----------|-----|------|
| TX (10) | 1 | TMAC |
| TX (10) | 2 | TXOP |
| TX (10) | 6 | DATA |
| TX (10) | 8 | WMM |
| RX (11) | 1 | FRAG_RX |
| RX (11) | 4 | AMPDU |
| RX (11) | 9 | RXINFO |
| MLME (13) | 1 | WTBL |
| MLME (13) | 6 | AUTH |
| MLME (13) | 7 | ASSOC |
| SEC (15) | 5 | SAE |
| SEC (15) | 16 | WPA |
| FW (3) | 11 | DBGINFO |
| TOKEN (20) | 1 | INFO |

完整 subcategory 列表见 `cmm_info.c` 中 `sub_cat_str[32][32]`。

### 10.5 procfs / debugfs 入口

| 路径 | 来源 | 用途 |
|------|------|------|
| `/proc/net/wlan/csi_data` | `rt_proc.c` | CSI 数据（需 `CFG_SUPPORT_CSI`） |
| `/proc/net/wlan/csi_debug` | `rt_proc.c` | CSI debug 信息 |
| `/proc/whnat_ctrl/whnat*/wed` | `woe_proc.c` | WED ring/token/BM |
| `/proc/whnat_ctrl/whnat*/ctrl` | `woe_proc.c` | HW_TX_EN / CR_MIRROR |
| `/proc/whnat_ctrl/whnat*/cr` | `woe_proc.c` | 直接读写 CR |
| `/proc/whnat_ctrl/whnat*/stat` | `woe_proc.c` | 状态/SER |
| `/proc/whnat_ctrl/whnat*/tx` / `rx` | `woe_proc.c` | 顶层统计 |
| `/proc/mtkhnat/mib` | HNAT | PPE 命中/未命中 |
| `/proc/mtkhnat/foe_dump` | HNAT | 流表 entry |
| `/sys/kernel/debug/wed/*` | WARP debugfs | WED 调试（若启用） |

### 10.6 调试 checklist

| 问题 | 命令 |
|------|------|
| 接口是否加载 | `lsmod \| grep -E "mt_wifi\|warp\|hnat"` |
| 接口名是否正确 | `iwpriv ra0 show driverinfo` |
| STA 是否关联 | `iwpriv ra0 show stainfo` |
| 当前信道/BW | `iwpriv ra0 show channelinfo` |
| 安全参数 | `iwpriv ra0 show secinfo` |
| 硬件表 | `iwpriv ra0 show wtbl` |
| WED 是否工作 | `cat /proc/whnat_ctrl/whnat0/wed` |
| HNAT 是否绑定 | `cat /proc/mtkhnat/foe_dump` |
| 提高日志 | `iwpriv ra0 set Debug=4` |
| 关闭硬件卸载排查 | `echo 0 0 > /proc/whnat_ctrl/whnat0/ctrl` |

---

## 11. 进阶研究方向（续）

> 本章继续完成第 5 节列出的未完成方向，重点深入 HNAT ↔ WHNAT/WARP 接口约定、WED 硬件数据路径与 SER、mtwifi-cfg DBDC 死锁、MT7992 SKU 硬编码对 DFS 的影响，以及 mt_wifi7 e2p 加载时序问题。本章内容基于源码静态分析，为后续排障和优化提供依据。

### 11.1 核心阅读文件

| 组件 | 路径 |
|------|------|
| HNAT PPE hook | `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat.c` |
| HNAT 数据路径 | `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_nf_hook.c` |
| HNAT 结构/标记 | `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat.h` |
| WARP WED 主逻辑 | `package/mtk/drivers/warp/src/wed.c` |
| WARP TX Buffer Manager v2 | `package/mtk/drivers/warp/src/warp_tx_bm_v2.c` |
| WARP RX Token | `package/mtk/drivers/warp/src/warp_rx_tkid.c` |
| WARP RX Buffer Manager | `package/mtk/drivers/warp/src/warp_rx_bm.c` |
| WARP WiFi 接口 | `package/mtk/drivers/warp/src/warp_wifi.c` |
| WHNAT 主入口（旧插件） | `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/woe_main.c` |
| WHNAT WED/WDMA（旧插件） | `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/wed.c`、`wdma.c` |
| mtwifi-cfg 主程序 | `package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_cfg` |
| mtwifi-cfg 映射表 | `package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_defs.lua` |
| netifd mtwifi 驱动 | `package/mtk/applications/mtwifi-cfg/files/netifd/mtwifi.sh` |
| MT7992 芯片代码 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c` |
| MT7992 头文件 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/chip/mt7992.h` |
| 信道表 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/rt_channel.c` |

---

### 11.2 HNAT ↔ WHNAT 接口约定深度分析

> **说明**：本章引用的 `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/` 代码在当前 MT7988/WARP_V2 分支中已被注释掉，仅作为历史实现参考；当前 WHNAT hook（`ppe_dev_register_hook`、`ra_sw_nat_hook_tx/rx` 等）实际由 `package/mtk/drivers/warp/` 驱动实现。

### 1.1 HNAT 向 WHNAT 导出的函数指针

导出点在 `hnat.c:651-676`，把 HNAT 内部实现赋值给一组全局函数指针；这些指针在 `hnat.c:33-51` 声明并 `EXPORT_SYMBOL`。

```c
/* hnat.c:33-51 */
int (*ra_sw_nat_hook_rx)(struct sk_buff *skb) = NULL;
EXPORT_SYMBOL(ra_sw_nat_hook_rx);
int (*ra_sw_nat_hook_tx)(struct sk_buff *skb, int gmac_no) = NULL;
EXPORT_SYMBOL(ra_sw_nat_hook_tx);
void (*ra_sw_nat_clear_bind_entries)(void) = NULL;
EXPORT_SYMBOL(ra_sw_nat_clear_bind_entries);

int (*hnat_get_wdma_tx_port)(u32 wdma_idx) = NULL;
EXPORT_SYMBOL(hnat_get_wdma_tx_port);
int (*hnat_get_wdma_rx_port)(u32 wdma_idx) = NULL;
EXPORT_SYMBOL(hnat_get_wdma_rx_port);

void (*ppe_dev_register_hook)(struct net_device *dev) = NULL;
EXPORT_SYMBOL(ppe_dev_register_hook);
void (*ppe_dev_unregister_hook)(struct net_device *dev) = NULL;
EXPORT_SYMBOL(ppe_dev_unregister_hook);

int (*hnat_set_wdma_pse_port_state)(u32 wdma_idx, bool up) = NULL;
EXPORT_SYMBOL(hnat_set_wdma_pse_port_state);
```

`hnat_enable_hook()` 赋值逻辑（`hnat.c:651-676`）：

```c
int hnat_enable_hook(void)
{
    if (hnat_priv->data->whnat) {
        ra_sw_nat_hook_rx =
            (hnat_priv->data->version == MTK_HNAT_V2 ||
             hnat_priv->data->version == MTK_HNAT_V3) ?
             mtk_sw_nat_hook_rx : NULL;
        ra_sw_nat_hook_tx = mtk_sw_nat_hook_tx;
        ppe_dev_register_hook = mtk_ppe_dev_register_hook;
        ppe_dev_unregister_hook = mtk_ppe_dev_unregister_hook;
        ra_sw_nat_clear_bind_entries = foe_clear_all_bind_entries;
        hnat_get_wdma_tx_port = mtk_get_wdma_tx_port;
        hnat_get_wdma_rx_port = mtk_get_wdma_rx_port;
        hnat_set_wdma_pse_port_state = mtk_set_wdma_pse_port_state;
    }
    ...
}
```

| 导出的函数指针 | 签名 | 作用 |
|---|---|---|
| `ra_sw_nat_hook_rx` | `int (*)(struct sk_buff *skb)` | WHNAT/WED RX 方向：把从 WED 收到的 skb 标记转换为 HNAT 识别的 `sport`（WDMA 端口号）。 |
| `ra_sw_nat_hook_tx` | `int (*)(struct sk_buff *skb, int gmac_no)` | WHNAT/WED TX 方向：在 PPE entry 已预填充且满足条件时，写入 `INFO2.dp`、winfo，并把 entry 置为 `BIND`。 |
| `ppe_dev_register_hook` | `void (*)(struct net_device *dev)` | WiFi 接口 up/open 时调用，把接口加入 `wifi_hook_if[]` 与 `ext_if[]`。 |
| `ppe_dev_unregister_hook` | `void (*)(struct net_device *dev)` | 接口 down/remove 时从 `wifi_hook_if[]` 中清除，并 `extif_put_dev()`。 |
| `ra_sw_nat_clear_bind_entries` | `void (*)(void)` | SER/错误恢复时把所有 `BIND` entry 失效。 |
| `hnat_get_wdma_tx_port` / `hnat_get_wdma_rx_port` | `int (*)(u32 wdma_idx)` | 返回对应 WDMA 的 PSE TX/RX 端口号。 |
| `hnat_set_wdma_pse_port_state` | `int (*)(u32 wdma_idx, bool up)` | 设置 WDMA 对应 PSE 端口的 link up/down。 |

### 1.2 `mtk_ppe_dev_register_hook()` / `unregister` 与 `IS_WHNAT()` 的“循环依赖”问题

`hnat.h` 中定义的数据结构：

```c
#define MAX_EXT_DEVS        (0x3fU)
#define MAX_IF_NUM          64
#define MAX_EXT_PREFIX_NUM  8

struct mtk_hnat {
    ...
    struct net_device *wifi_hook_if[MAX_IF_NUM];
    struct extdev_entry *ext_if[MAX_EXT_DEVS];
    const char *ext_if_prefix[MAX_EXT_PREFIX_NUM];
    ...
};
```

`mtk_ppe_dev_register_hook()`（`hnat_nf_hook.c:2595-2644`）逻辑：

```c
void mtk_ppe_dev_register_hook(struct net_device *dev)
{
    int i, number = 0;
    struct extdev_entry *ext_entry;

    if (!hnat_priv->guest_en) {
        if (!strcmp(dev->name, "ra1") || !strcmp(dev->name, "rax1"))
            return;
    }
    for (i = 1; i < MAX_IF_NUM; i++) {
        if (hnat_priv->wifi_hook_if[i] == dev) {
            pr_info("%s : %s has been registered ...\n", ...);
            return;
        }
    }

    for (i = 1; i < MAX_IF_NUM; i++) {
        if (!hnat_priv->wifi_hook_if[i]) {
            if (find_extif_from_devname(dev->name)) {
                extif_set_dev(dev, 0);
                goto add_wifi_hook_if;
            }

            number = get_ext_device_number();
            if (number >= MAX_DEVS) {
                pr_info("%s : extdev array is full...\n", ...);
                return;
            }

            ext_entry = kzalloc(sizeof(*ext_entry), GFP_KERNEL);
            ...
            strncpy(ext_entry->name, dev->name, IFNAMSIZ - 1);
            dev_hold(dev);
            ext_entry->dev = dev;
            ext_if_add(ext_entry);

add_wifi_hook_if:
            dev_hold(dev);
            hnat_priv->wifi_hook_if[i] = dev;
            break;
        }
    }
    pr_info("%s : ineterface %s register (%d)\n", __func__, dev->name, i);
}
```

`mtk_ppe_dev_unregister_hook()`（`hnat_nf_hook.c:2646-2661`）只清 `wifi_hook_if[]` 并 `dev_put`；对应 `ext_if[]` entry 并未移除，仅把 `dev` 置 `NULL`。

`IS_WHNAT()` 定义：

```c
/* hnat.h:1182-1184 */
#define IS_WHNAT(dev)                           \
    ((hnat_priv->data->whnat &&                 \
     (get_wifi_hook_if_index_from_dev(dev) != 0)) ? 1 : 0)
```

`get_wifi_hook_if_index_from_dev()` 只看 `wifi_hook_if[]` 表。

**“循环依赖”问题**：HNAT 判断一个设备是否 WHNAT，取决于它是否已在 `wifi_hook_if[]` 里；而 `wifi_hook_if[]` 由 WHNAT 通过 `ppe_dev_register_hook()` 填充。因此，在接口调用注册前，`IS_WHNAT(dev)` 永远返回 false。

### 1.3 TX hook 与 RX hook 的调用链

#### TX hook

WHNAT 通过 WLAN hook 框架接收 TX 事件（`woe_main.c:447-463`）：

```c
static void whnat_wlan_tx(void *cookie, UCHAR *tx_info)
{
    struct whnat_entry *whnat;
    ...
    whnat = whnat_entry_search(cookie);
    if (!whnat)
        return;
    if (wifi_hw_tx_allow(cookie, tx_info) == FALSE)
        return;
#ifdef WED_HW_TX_SUPPORT
    wifi_tx_tuple_add(whnat, tx_info);
#endif
}
```

真正的 `wifi_tx_tuple_add()` 在 WARP 平台层（`warp_platform/warp_mtk.c:133-212`）：

```c
int wifi_tx_tuple_add(struct wifi_entry *wifi, u8 idx, u8 *tx_info, u32 wdma_rx_port)
{
    ...
    if (ra_sw_nat_hook_tx) {
        struct sk_buff *skb = (struct sk_buff *)info->pkt;
        ...
        if ((FOE_AI(skb) == HIT_UNBIND_RATE_REACH) ||
            (FOE_AI_TAIL(skb) == HIT_UNBIND_RATE_REACH)) {
            FOE_WDMA_ID(skb) = idx;
            FOE_RX_ID(skb)   = info->ringidx;
            FOE_WC_ID(skb)   = info->wcid;
            FOE_BSS_ID(skb)  = info->bssidx;
            ...
        }
        if (ra_sw_nat_hook_tx(skb, wdma_rx_port) != 1)
            wifi->ops->txinfo_set_drop(tx_info);
    }
    return 0;
}
```

`mtk_sw_nat_hook_tx()`（`hnat_nf_hook.c:2244-2573`）核心逻辑：

```c
spin_lock(&hnat_priv->entry_lock);
/* 1. 更新 smac */
entry.ipv4_hnapt.smac_hi = swab32(*((u32 *)eth->h_source));
entry.ipv4_hnapt.smac_lo = swab16(*((u16 *)&eth->h_source[4]));

/* 2. 写入 winfo / dp / rxid / PAO */
entry.ipv4_hnapt.winfo.bssid = skb_hnat_bss_id(skb);
entry.ipv4_hnapt.winfo.wcid  = skb_hnat_wc_id(skb);
entry.ipv4_hnapt.iblk2.dp    = gmac_no;
...

/* 3. TTL=1, state=BIND, 清除预填充标记 */
entry.bfib1.ttl = 1;
entry.bfib1.state = BIND;
if (IS_IPV4_GRP(&entry))
    entry.ipv4_hnapt.act_dp &= ~UDF_HNAT_PRE_FILLED;
else
    entry.ipv6_5t_route.act_dp &= ~UDF_HNAT_PRE_FILLED;

wmb();
memcpy(hw_entry, &entry, sizeof(struct foe_entry));
spin_unlock(&hnat_priv->entry_lock);
```

#### RX hook

`mtk_sw_nat_hook_rx()`（`hnat_nf_hook.c:2575-2593`）：

```c
int mtk_sw_nat_hook_rx(struct sk_buff *skb)
{
    if (!IS_SPACE_AVAILABLE_HEAD(skb) || !FROM_WED(skb)) {
        skb_hnat_magic_tag(skb) = 0;
        return NF_ACCEPT;
    }

    skb_hnat_alg(skb) = 0;
    skb_hnat_magic_tag(skb) = HNAT_MAGIC_TAG;

    if (skb_hnat_iface(skb) == FOE_MAGIC_WED0)
        skb_hnat_sport(skb) = NR_WDMA0_PORT;
    else if (skb_hnat_iface(skb) == FOE_MAGIC_WED1)
        skb_hnat_sport(skb) = NR_WDMA1_PORT;
    else if (skb_hnat_iface(skb) == FOE_MAGIC_WED2)
        skb_hnat_sport(skb) = NR_WDMA2_PORT;

    return NF_ACCEPT;
}
```

### 1.4 预填充与 BIND 的两阶段约定

在 `skb_to_hnat_info()` 中（`hnat_nf_hook.c:1549-1557`）：

```c
int whnat = IS_WHNAT(dev);
...
if (whnat && is_hnat_pre_filled(foe))
    return 0;

entry.bfib1.state = foe->udib1.state;
if (unlikely(entry.bfib1.state != UNBIND))
    return 0;
```

构造 entry 时：

```c
if (!whnat) {
    entry.bfib1.ttl = 1;
    entry.bfib1.state = BIND;
} else {
    if (IS_IPV4_GRP(foe))
        entry.ipv4_hnapt.act_dp |= UDF_HNAT_PRE_FILLED;
    else
        entry.ipv6_5t_route.act_dp |= UDF_HNAT_PRE_FILLED;
}
```

- 普通路径：HNAT nfhook 直接写 BIND。
- WHNAT 路径：HNAT nfhook 只写 5 tuple 和预填充标记；真正的 `dp` / `winfo` / `BIND` 由 WHNAT 在发包时通过 `ra_sw_nat_hook_tx()` 补齐。

### 1.5 已知风险

1. **NULL hook 风险**：`hnat_disable_hook()` 会直接把这些全局指针置 `NULL`，但 WiFi/WHNAT 不会收到通知；若调用者未判空会触发空指针解引用。
2. **接口热插拔残留**：`unregister` 不清 `ext_if[]` 中的 entry，只把 `dev` 置 NULL。重新 up 时可能复用旧 entry，`dev_hold`/`dev_put` 必须严格配对。
3. **模块加载顺序**：HNAT probe 末尾才执行 `hnat_enable_hook()`；若 WiFi 接口在 HNAT 加载前已 up，`RT_MOD_HNAT_REG()` 因 hook 为 NULL 而 no-op，必须手动 `iwpriv ra0 set hw_nat_register=1`。
4. **`IS_WHNAT()` 误判**：接口未注册时 `IS_WHNAT()` 为 false，`skb_to_hnat_info()` 会直接把 entry 置 BIND。之后即使 WHNAT 发包路径调用 `ra_sw_nat_hook_tx()`，也可能因 state 已 BIND 而直接返回，WDMA 元数据永远不会写入 PPE。

---

### 11.3 WED 硬件数据路径深度分析

### 2.1 TX 路径：从 `ndo_start_xmit` 到 WED ring

数据流总览：

```
WiFi ndo_start_xmit
  -> warp_wlan_tx()         (warp_main.c:1291)
  -> wifi_hw_tx_allow()     (warp_wifi.c:24)
  -> wifi_tx_tuple_add()    (warp_platform/warp_mtk.c:133)
       -> 写 HNAT 元数据 (wcid/bssid/ringidx/wdma_id)
       -> ra_sw_nat_hook_tx(skb, wdma_rx_port)
  -> WiFi WFDMA TX ring
  -> WED TX DMA
  -> WED TX BM (token/buffer)
  -> WDMA -> Ethernet
```

### 2.2 TX Buffer Manager v2

MT7988 使用 `warp_tx_bm_v2.c`。初始化（`wed_txbm_init()`）：

```c
res->tkn_grp_sz = 0x80;                         /* 128 token/组 */
res->token_num = hw->tx_token_nums - hw->sw_tx_token_nums;
res->tkn_vld_grp = res->token_num / res->tkn_grp_sz;
res->token_start = 0;
res->token_end = res->token_start + res->token_num - 1;

bm->ring_len = 65536;                           /* 描述符环深度 */
bm->txd_len = sizeof(struct warp_bm_txdmad);
bm->pkt_num = hw->tx_buf_nums;                  /* 实际预分配 buffer 数 */
bm->pkt_size = hw->tx_pkt_size;
```

每个 BM 描述符构造（`wed_tx_bm_dma_cb_init()`）：

```c
pkt = page_frag_alloc(&bm->tx_page, dma_cb->pkt_size, GFP_ATOMIC);
skb_id = idr_alloc(&bm->id, pkt, 0, bm->pkt_num, GFP_ATOMIC);
dma_cb->pkt_va = pkt;
dma_cb->pkt_pa = dma_map_single(&wdev->dev, pkt, dma_cb->pkt_size, DMA_TO_DEVICE);

txd = (struct warp_bm_txdmad *)dma_cb->alloc_va;
WRITE_ONCE(txd->sdp0, dma_cb->pkt_pa & PARTIAL_TXDMAD_SDP0_L_MASK);
value = (skb_id << PARTIAL_TXDMAD_TOKEN_ID_SHIFT) & PARTIAL_TXDMAD_TOKEN_ID_MASK;
#ifdef CONFIG_WARP_64BIT_SUPPORT
value |= (dma_cb->pkt_pa >> WARP_DMA_ADDR_H_SHIFT) & PARTIAL_TXDMAD_SDP0_H_MASK;
#endif
WRITE_ONCE(txd->token, value);
```

| 字段 | 含义 |
|------|------|
| `tkn_grp_sz` | Token 分组大小，固定 128。 |
| `token_num` | 硬件 TX token 总数。 |
| `ring_len` | BM 描述符环总槽位数，固定 65536。 |
| `pkt_num` | 实际预分配的 DMA buffer 数，必须 `<= ring_len`。 |

### 2.3 RX 路径

RX Token 表（`warp_rx_tkid.c`）：

```c
rx_tkid->tkn_grp_sz = 0x80;
rx_tkid->token_num = hw->hw_rx_token_num;
rx_tkid->tkn_vld_grp = rx_tkid->token_num / rx_tkid->tkn_grp_sz;
rx_tkid->ring_len = rx_tkid->token_num;
```

实际 RX buffer 分配在 `warp_rx_bm.c`：

```c
res->ring_len = 65536;
res->pkt_num = hw->hw_rx_token_num;
res->pkt_len = hw->rx_pkt_size;
...
pkt = page_frag_alloc(&res->rx_page[i], ..., GFP_ATOMIC);
dma_cb->pkt_va = pkt + SKB_BUF_HEADROOM_RSV;
dma_cb->pkt_pa = dma_map_single(&wdev->dev, dma_cb->pkt_va, dma_cb->pkt_size, DMA_FROM_DEVICE);

rxd = (struct warp_bm_rxdmad *)dma_cb->alloc_va;
WRITE_ONCE(rxd->sdp0, dma_cb->pkt_pa & PARTIAL_RXDMAD_SDP0_L_MASK);
WRITE_ONCE(rxd->token, ...);
```

WED 收到包后，通过 `wifi_rx_tuple_add()` 给 skb 打 HNAT 标记：

```c
void wifi_rx_tuple_add(struct wifi_entry *wifi, u8 idx, unsigned char *rx_info)
{
    ...
    skb = (struct sk_buff *)info->pkt;
    if (IS_SPACE_AVAILABLE_HEAD(skb)) {
        if (idx == 2)
            FOE_MAGIC_TAG(skb) = FOE_MAGIC_WED2;
        else if (idx == 1)
            FOE_MAGIC_TAG(skb) = FOE_MAGIC_WED1;
        else
            FOE_MAGIC_TAG(skb) = FOE_MAGIC_WED0;

        FOE_ENTRY_NUM(skb) = info->ppe_entry;
        FOE_AI(skb) = info->csrn;
    }
}
```

### 2.4 WARP WED 与旧 WHNAT 插件的关系

旧 WHNAT 插件目录 `plug_in/whnat/` 在当前 Makefile 中已被注释掉：

```makefile
#ifdef CONFIG_WHNAT_SUPPORT
#obj-$(CONFIG_WHNAT_SUPPORT)+= warp_proxy/
#obj-$(CONFIG_WHNAT_SUPPORT)+= whnat/
#endif
```

因此当前实际生效的是 `package/mtk/drivers/warp` 中的 WARP WED，而不是旧 WHNAT 插件。旧插件代码仅作为历史实现参考。

WARP 初始化流程：

1. `wed_init()`（`wed.c:1230`）：ioremap、设置 `hw_cap`、分配 ring、SER init。
2. `warp_register_client()`：WiFi 驱动把回调注册到 WARP。
3. `warp_ring_init()`：配置 WDMA/WED 硬件、TX BM、RX BM、WPDMA ring、中断。

### 2.5 HW_TX_EN、CR Mirror、SER

#### HW_TX_EN

默认值（`warp_main.c:748`）：

```c
cfg->hw_tx_en = CFG_HW_TX_SUPPORT;  /* 默认 1 */
```

proc 控制（`warp_proc.c`）：

```bash
echo "0 1" > /proc/warp_ctrl/warp0/ctrl   # 打开 HW_TX_EN
echo "0 0" > /proc/warp_ctrl/warp0/ctrl   # 关闭
```

注意：`HW_TX_EN=0` 只是让 `warp_wlan_tx()` 不再调用 `wifi_tx_tuple_add()`，不再插入 HNAT tuple，但 WED 硬件本身不会真正关闭。

#### CR Mirror（ATC）

由 `wifi_chip_atc_set()` 控制：

```c
void wifi_chip_atc_set(struct wifi_entry *wifi, bool enable)
{
    wifi->ops->config_atc(wifi->hw.priv, enable);
}
```

probe 时关闭（让 WED 能访问 WiFi CR），remove 时打开。proc 中虽然定义了 `TYPE_CR_MIRROR_EN = 1`，但 `warp_proc_ctrl_handle()` 未实现该 case。

#### SER

SER 线程（`warp_ser.c:277`）每 100ms 检测一次。触发条件包括：

- `wpdma_idle_cnt`、`tx_dma_err_cnt`、`wdma_err_cnt` 超过阈值。
- `tx_bm_err_cnt` 超过阈值。

`recovery` 默认 `false`，默认只 dump 不自动恢复。常用 proc 命令：

```bash
echo 8 > /proc/warp_ctrl/warp0/wed   # TX free token 计数
echo 14 > /proc/warp_ctrl/warp0/wed  # TXBM 统计
echo 15 > /proc/warp_ctrl/warp0/wed  # RXBM 统计
echo 18 > /proc/warp_ctrl/warp0/wed  # SER 错误/reset 计数
```

### 2.6 常见故障点

| 现象 | 优先检查 |
|------|---------|
| ping 通但吞吐极低 | `/proc/warp_ctrl/whnat0/wed` 的 token/budget；`dmesg` WED TX busy。 |
| 高并发 panic | WED ring 溢出、dynamic BM 失败、`g_ppdev` NULL。 |
| WOCPU 加载失败 | `/lib/firmware/7988_WOCPU*.bin` 是否存在；`dmesg` warp probe。 |
| RX 丢包严重 | RX BM ring 是否耗尽。 |
| 关闭 WHNAT 后正常 | `echo 0 0 > /proc/warp_ctrl/warp0/ctrl` 确认是 WED 路径问题。 |

---

### 11.4 mtwifi-cfg DBDC 重载死锁与当前修复

> **状态**：已合并修复。当前实现不再同步调用 `/sbin/wifi up`，而是在后台通过 `lock -w /tmp/mtwifi.lock` 等待锁释放后再触发；同时用 `/sys/module` 与 `/sys/class/net` 轮询替换了固定 sleep。

#### 11.4.1 当前实现要点

`mtwifi_cfg_setup()` 的 DBDC 驱动重载分支：

```lua
if string.find(profile, "dbdc") then
    if reinstall_wifidrv then
        for k, _ in pairs(l1dat.devname_ridx) do
            mtwifi_down(k)
        end

        mtwifi_reinstall()

        for k, _ in pairs(l1dat.devname_ridx) do
            if k == devname then
                mtwifi_up(k, cfg, nil, true)
            else
                nixio.syslog("info", "mtwifi-cfg: defer wifi up for " .. k)
                os.execute("( lock -w /tmp/mtwifi.lock && /sbin/wifi up " .. k ..
                            " ) >/tmp/mtwifi-defer-" .. k .. ".log 2>&1 &")
            end
        end
    else
        ...
    end
end
```

关键点：

- 当前设备 `devname` 在本流程内直接 `mtwifi_up(...)` 拉起。
- 其余 DBDC 设备通过后台 shell 延迟执行：先 `lock -w /tmp/mtwifi.lock` 等待 netifd 释放锁，再 `/sbin/wifi up <dev>`。这样 netifd 不会重入 `drv_mtwifi_setup()` 等待同一把锁。
- 输出重定向到 `/tmp/mtwifi-defer-<dev>.log`，便于排查延后拉起是否失败。

`mtwifi_reinstall()` 已改为模块状态轮询：

```lua
function mtwifi_reinstall()
    nixio.syslog("info", "mtwifi-cfg: unload mtwifi module...")

    os.execute("rmmod mtk_warp_proxy")
    os.execute("rmmod mtk_warp")
    os.execute("rmmod mt_wifi")

    if not utils.wait_for_module_unloaded("mt_wifi", 10, 0.2) then
        nixio.syslog("warn", "mtwifi-cfg: mt_wifi module still loaded after rmmod")
    end

    nixio.syslog("info", "mtwifi-cfg: reload mtwifi module...")

    os.execute("modprobe mt_wifi")
    os.execute("modprobe mtk_warp")
    os.execute("modprobe mtk_warp_proxy")

    if not utils.wait_for_module_loaded("mt_wifi", 10, 0.2) then
        nixio.syslog("warn", "mtwifi-cfg: mt_wifi module not loaded after modprobe")
    end
    if not utils.wait_for_module_loaded("mtk_warp", 10, 0.2) then
        nixio.syslog("warn", "mtwifi-cfg: mtk_warp module not loaded after modprobe")
    end
    if not utils.wait_for_module_loaded("mtk_warp_proxy", 10, 0.2) then
        nixio.syslog("warn", "mtwifi-cfg: mtk_warp_proxy module not loaded after modprobe")
    end
end
```

- rmmod 后的固定 2s sleep 改为 `wait_for_module_unloaded("mt_wifi")`。
- modprobe 后的固定 1s sleep 改为 `wait_for_module_loaded("mt_wifi" / "mtk_warp" / "mtk_warp_proxy")`。
- 超时失败时通过 syslog 记录 warn，避免 WED/WOCPU 未就绪就继续 up 接口。

DBDC 主接口初始化也改为状态轮询：

```lua
if is_dbdc then
    local dbdc_main_dev = dev.INDEX .. "_1_1"
    local dbdc_main = l1dat.devname_ridx[dbdc_main_dev]
    if not dbdc_main then
        nixio.syslog("err", "mtwifi-cfg: dbdc main dev " .. dbdc_main_dev .. " not found")
        return
    end
    local dbdc_main_ifname = dbdc_main.main_ifname

    if not is_dbdc_inited(dbdc_main_ifname) then
        nixio.syslog("info", "mtwifi-cfg: dbdc card init...")
        ifup(dbdc_main_ifname)
        utils.wait_for_iface_state(dbdc_main_ifname, true, 3, 0.2)
        ifdown(dbdc_main_ifname)
    end
    ...
end
```

`mtwifi_utils.lua` 提供轮询辅助函数：`wait_for_module_loaded`、`wait_for_module_unloaded`、`wait_for_iface_state`。`wait_for_iface_state` 直接读取 `/sys/class/net/<ifname>/flags`，不再通过 `cat` fork shell。

#### 11.4.2 为什么能避免死锁

netifd 执行 `drv_mtwifi_setup("band0")` 时持有 `/tmp/mtwifi.lock`。如果 `mtwifi_cfg` 同步调用 `/sbin/wifi up band1`，netifd 会尝试再次获取同一把锁而阻塞，同时 band0 流程等待 `wifi up band1` 返回，形成循环等待。

当前修复让 `wifi up band1` 在后台先 `lock -w` 等待锁释放后再执行，netifd 可以先完成 band0 流程并释放锁，随后 band1 的延后 setup 正常获得锁并执行，从而消除死锁。

#### 11.4.3 补丁前代码（历史参考）

> 以下内容为修复前的代码与当时推荐的补丁，仅用于理解问题背景。当前主线已采用第 11.4.1 节的实现。

原 `mtwifi_reinstall()` 使用固定 sleep：

```lua
function mtwifi_reinstall()
    os.execute("rmmod mtk_warp_proxy")
    os.execute("rmmod mtk_warp")
    os.execute("rmmod mt_wifi")
    utils.sleep(2)

    os.execute("modprobe mt_wifi")
    os.execute("modprobe mtk_warp")
    os.execute("modprobe mtk_warp_proxy")
    utils.sleep(1)
end
```

原 DBDC 重载分支同步调用 `/sbin/wifi up`：

```lua
if string.find(profile, "dbdc") then
    if reinstall_wifidrv then
        for k, _ in pairs(l1dat.devname_ridx) do
            mtwifi_down(k)
        end

        mtwifi_reinstall()

        for k, _ in pairs(l1dat.devname_ridx) do
            if k == devname then
                mtwifi_up(k, cfg, nil, true)
            else
                os.execute("/sbin/wifi up " .. k) -- TODO: may cause deadlock
            end
        end
    end
end
```

死锁路径：netifd 持锁调用 `mtwifi_cfg setup` → Lua 同步 `wifi up band1` → netifd 再次 `lock $LOCK_FILE` 阻塞 → Lua 等待 `wifi up` 返回 → 循环等待。

当时推荐的补丁（已合并）：

```diff
diff --git a/package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_cfg b/package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_cfg
index 61558953d0..b9218da74d 100755
--- a/package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_cfg
+++ b/package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_cfg
@@ -223,7 +223,7 @@ function mtwifi_up(devname, cfg, restore_vifs, is_dbdc)
         if not is_dbdc_inited(dbdc_main_ifname) then
             nixio.syslog("info", "mtwifi-cfg: dbdc card init...")
             ifup(dbdc_main_ifname)
-            utils.sleep(1)
+            utils.wait_for_iface_state(dbdc_main_ifname, true, 3, 0.2)
             ifdown(dbdc_main_ifname)
         end
 
@@ -288,7 +288,9 @@ function mtwifi_reinstall()
     --os.execute("rmmod mt7915_mt_wifi")
     os.execute("rmmod mt_wifi")
 
-    utils.sleep(2)
+    if not utils.wait_for_module_unloaded("mt_wifi", 10, 0.2) then
+        nixio.syslog("warn", "mtwifi-cfg: mt_wifi module still loaded after rmmod")
+    end
 
     nixio.syslog("info", "mtwifi-cfg: reload mtwifi module...")
 
@@ -299,7 +301,9 @@ function mtwifi_reinstall()
     --os.execute("modprobe mtfwd")
     --os.execute("modprobe mt_whnat")
 
-    utils.sleep(1)
+    if not utils.wait_for_module_loaded("mt_wifi", 10, 0.2) then
+        nixio.syslog("warn", "mtwifi-cfg: mt_wifi module not loaded after modprobe")
+    end
 end
 
 function __exec_iwpriv_cmd(ifname, key, val)
@@ -709,7 +713,11 @@ function mtwifi_cfg_setup(argv)
                 if k == devname then
                     mtwifi_up(k, cfg, nil, true)
                 else
-                    os.execute("/sbin/wifi up " .. k) -- TODO: may cause deadlock
+                    -- Defer /sbin/wifi up until /tmp/mtwifi.lock is released,
+                    -- otherwise netifd re-enters drv_mtwifi_setup() while the
+                    -- same lock is held and deadlocks.
+                    nixio.syslog("info", "mtwifi-cfg: defer wifi up for " .. k)
+                    os.execute("( lock -w /tmp/mtwifi.lock && /sbin/wifi up " .. k .. " >/dev/null 2>&1 ) &")
                 end
             end
         else
```

验证方法：

1. 触发驱动重载（修改 `BssidNum`/`WHNAT`/`HT_RxStream` 等 `reinstall_cfgs` 项）。
2. 执行 `wifi` 或 `ubus call network reload`，确认命令在 10~30 秒内返回，不 120s 超时。
3. 查看日志 `logread | grep -E 'defer wifi up|mtwifi-cfg'`。
4. `ip link` / `ubus call network.wireless status` 显示所有 band up。
5. 连续执行 3 次 `wifi` 无死锁、无重复 VIF。
6. 检查 `/tmp/mtwifi-defer-{dev}.log` 无错误输出。


### 11.5 MT7992 SKU 硬编码对 DFS / BW80DedicatedZW 的影响

### 4.1 硬编码位置

`package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt7992/mt7992.c:820-838`：

```c
static UINT32 mt7992_get_sku_decision(RTMP_ADAPTER *ad)
{
    UINT32 sku_type = MT7992_SKU_BE7200_MT7975_MT7979;
    MTWF_PRINT("\033[1;33mSKU: #%d.MT7992-BE7200-7975-7979 (forced for TL-7DR7230)\033[0m\n",
        sku_type);
    return sku_type;
}
```

### 4.2 `BW80DedicatedZWSupport` 路径

`mt7992.c:13514-13519`：

```c
sku = mt7992_get_sku_decision(pAd);
if ((sku == MT7992_SKU_BE7200_MT7975_MT7979) ||
    (sku == MT7992_SKU_BE7200_MT7975_MT7977))
    pAd->CommonCfg.DfsParameter.BW80DedicatedZWSupport = TRUE;
else
    pAd->CommonCfg.DfsParameter.BW80DedicatedZWSupport = FALSE;
```

由于硬编码为 BE7200，`BW80DedicatedZWSupport` 固定为 TRUE。后续 DFS 代码（`common/cmm_rdm_mt.c`）中：

- 当 `band_bw == BW_160` 且 in-band 信道在 36-64 时，out-band 信道固定为 **52**，带宽限制为 **BW_80**。
- 当 `BW80DedicatedZWSupport == TRUE && band_bw == BW_160` 时，强制 `phy_bw_outband = BW_80`。
- 选信道时优先选择 100-128 区间的 80 MHz 信道。

**结论**：硬编码 BE7200 后，DFS Zero-Wait 在 160 MHz 场景下会强制 out-band 使用 80 MHz 专用通道（典型 ch 52），实现 UNII-1/UNII-2 的 160 MHz DFS 快速切换。

### 4.3 被固定的路径

| 模块 | 固定结果 |
|------|----------|
| 默认 EEPROM 文件 | 固定加载 `MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin` |
| 默认 BIN image | 返回 `MT7992_E2PImage_iPAiLNA` |
| TX power / EEPROM size | 使用 `sizeof(MT7992_E2PImage_iPAiLNA)` |
| iCal merge | 固定使用 `adie_def_7975` + `adie_def_7979` |
| DFS BW80DedicatedZW | 固定为 TRUE |
| Testmode chip info | 双 A-Die、band_used_num=2 |

### 4.4 是否还有 strap 残留代码

**没有。** 在 `mt7992.c` 中搜索 `MT7992_CBTOP_GPIO_ADIE_STRAP_ADDR` 等 strap 寄存器宏，仅出现在注释中。没有调用 `RTMP_IO_READ32(..., MT7992_CBTOP_GPIO_ADIE_STRAP_ADDR, ...)`。

---


### 11.6 mt_wifi7 e2p 加载时序与 fallback 问题

> 背景：`docs/04-工程变更记录.md` 记录“WiFi MAC 恢复为设备真实 MAC，但驱动仍可能拒绝 e2p 文件（时序问题未解决）”。本节给出根本原因分析与修复方向。

#### 11.6.1 驱动请求 e2p 的时机

e2p 不是在 module `_init` 或 `probe` 时请求，而是在网卡接口 `ndo_open` 时：

```
mt_wifi_open()
  -> mt_wifi_init()
    -> hw_start() / hwifi_start()
      -> WfEPROMSysInit()
        -> RtmpChipOpsEepromHook()
          -> NICReadEEPROMParameters() / ops->eeinit()
            -> rtmp_nv_init() / rtmp_ee_flash_init()
              -> flash_bin_read()
                -> os_load_code_from_bin()
                  -> request_firmware("e2p", dev)
```

`bin_name` 来自 `l1profile.dat` 的 `INDEX0_EEPROM_name=e2p`。

#### 11.6.2 校验失败路径

`ee_flash.c` 中 `rtmp_ee_flash_init()` 调用 `validFlashEepromID()`，读取 EEPROM 偏移 0 的 chip ID：

```c
static BOOLEAN validFlashEepromID(RTMP_ADAPTER *pAd)
{
    USHORT eeFlashId;
    rtmp_ee_flash_read(pAd, 0, &eeFlashId);

    if ((pAd->ChipID & 0x0000ffff) == eeFlashId)
        return TRUE;

    if (IS_MT7992(pAd)) {
        if ((eeFlashId == 0x7991))
            return TRUE;
    }
    return FALSE;
}
```

如果 `/lib/firmware/e2p` 不存在或内容全 0，`eeFlashId == 0x0000`，校验失败，驱动打印：

```
The EEPROM in Flash is wrong, use default
```

随后进入 `rtmp_ee_flash_reset()`，按 SKU 选择 fallback BIN。

#### 11.6.3 三级提取阶段

| 级别 | 文件 | 触发阶段 | 作用 |
|------|------|----------|------|
| L1 | `target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p` | `preinit_main` hook | 最早生成 `/lib/firmware/e2p` 并 patch fallback BIN |
| L2 | `target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p` | 内核 `request_firmware("e2p")` 失败触发 uevent | 运行时补救 |
| L3 | `package/mtk/drivers/mt_wifi7/files/wifi_e2p.init` | procd boot START=07 | 最终补救 |

#### 11.6.4 为什么 hotplug 可能错过最早一次请求

1. 驱动在接口 up 时**一次性**请求 firmware，失败即 fallback，不会重试。
2. 若 `mt_wifi` 加载过早或接口提前 up（恢复模式、early net），procd/hotplug 尚未就绪。
3. `request_firmware` 阻塞期间，仅靠脚本写文件无法让阻塞中的调用返回成功。

#### 11.6.5 修复方向

1. **延迟 `mt_wifi` 加载**：在 `wifi_e2p.init` 之后显式 `modprobe mt_wifi`，或增加 module parameter 在 `flash_bin_read()` 内失败时 retry 若干次。
2. **initramfs 静态放置 e2p**：构建时把 factory 分区前 `0x15c800` 字节打包进 `/lib/firmware/e2p`，启动时只需 patch MAC。
3. **驱动中加入 retry / defer probe**：让 `flash_bin_read()` 失败后 `msleep()` 重试；或让 `rtmp_ee_flash_init()` 在 firmware 缺失时返回失败，由 netifd 重试 `ifup`。
4. **统一 firmware 路径**：确保 `wifi_fw_path.init` 不会意外屏蔽 `/lib/firmware/e2p`。



### 11.7 本章结论

1. **WED/HNAT 耦合是性能关键**：HNAT 与 WHNAT/WARP 通过 EXPORT_SYMBOL 回调协作，核心约定是“WHNAT 注册 → HNAT 预填充 → WHNAT 发包补齐 BIND”。最大风险是 `IS_WHNAT()` 与 `ppe_dev_register_hook()` 的循环依赖，容易导致 WHNAT 接口被误判为普通 ext 设备。
2. **WED 数据路径由 WARP v3 实现**：TX BM v2 的 `token_num`、`pkt_num`、`ring_len` 共同决定并发能力；SER 默认只 dump 不自动恢复，需要手动触发 reset。
3. **DBDC 死锁已通过后台异步 + 模块轮询修复**：当前 `mtwifi_cfg` 在 DBDC 驱动重载时，用 `lock -w /tmp/mtwifi.lock` 后台等待锁释放后再执行 `/sbin/wifi up <other_band>`，并用 `/sys/module` 与 `/sys/class/net` 轮询替换固定 sleep，已不存在该死锁。
4. **MT7992 SKU 硬编码固定了 DFS/BW80DedicatedZW**：BE7200 SKU 强制 `BW80DedicatedZWSupport = TRUE`，160 MHz DFS Zero-Wait 使用 80 MHz 专用 out-band。要支持完整 160 MHz DFS，需要解除该硬编码并扩展相关策略函数。
5. **e2p 时序问题仍未完全解决**：驱动在接口 up 时一次性请求 firmware，若 e2p 尚未生成则 fallback 到默认 BIN。彻底修复需要静态放置 e2p 或让驱动支持 retry/defer。


---

## 12. 参考文档

- `docs/02-工程管理规则.md` 第 10 节“MTK 闭源 WiFi 包选择规则”
- `docs/08-关键代码理解.md` 第 6 章“MTK 闭源 WiFi7 栈”
- `docs/archive/MTK_Wifi_Firmware_Research.md`：MTK WiFi 固件/EEPROM/WOCPU 单独研究文档
- `docs/archive/MTK_HNAT_Research.md`：HNAT 专题研究
- `docs/09-当前进程记录.md`

---

## 勘误记录

| 时间 | 位置 | 修正内容 | 原错误原因 |
|------|------|----------|------------|
| 2026-06-15 | 第 5 节 | DBDC 死锁问题标记为**已解决**，并链接到 `MTK_mtwifi_cfg_Research.md` 第 4.3 节 | 该补丁已合并，但方向列表仍按待研究状态保留 |
| 2026-06-15 | 第 3.6 节 | `devname_ridx` 格式修正为 `<芯片名>_<mainidx>_<subidx>`，示例 `MT7992_1_1` | 未核对 `l1dat_parser.lua` 中 `dev.INDEX` 实际为芯片名而非 `INDEX#` |
| 2026-06-15 | 第 7.7、11.2 节 | 说明 `plug_in/whnat/` 旧代码仅作历史参考，当前 MT7988/WARP_V2 的 WHNAT hook 由 WARP 驱动实现 | 未核对 `mt_wifi7` 当前 Makefile 已注释掉旧 WHNAT 插件目录，仍按旧插件逻辑描述 |
| 2026-06-15 | 第 11.4 节 | 改为描述当前已合并的实现（后台 `lock -w` + 模块状态轮询），旧 diff 移入“补丁前代码”小节 | 补丁合并后未及时重写该节，仍按修复前风险分析呈现 |
| 2026-06-15 | 第 11.7 节结论 3 | 改为“DBDC 死锁已通过后台异步 + 模块轮询修复” | 与第 11.4 节同步，结论未随补丁合并更新 |
