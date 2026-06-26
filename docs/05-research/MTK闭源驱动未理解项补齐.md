# MTK 闭源驱动未理解项补齐阅读记录

> 2026-06-23 会话产物，2026-06-27 新增第 7-14 节（全驱动逐行阅读发现）。
> 来源：6 个 explore 子 agent 并行阅读 MTK_CODE_REVIEW 中标记为"未读"或"未理解"的项；第 5、6 节用 2026-06-22 实机日志和源码复核修正。第 7-14 节为 2026-06-27 7 批 12 个子 agent 逐行阅读全部驱动核心模块（约 250K+ 行）后的新发现。
> 目的：补齐 dbdc_main 写入路径、cipher bitmask 驱动侧、EHT_ApBw/WirelessMode/TWTSupport、MLO key 组、iwpriv 清单、SER 触发条件，以及全驱动阅读中发现的空函数/死代码/架构细节。

---

## 1. `dbdc_main` 字段写入路径

### 关键路径

| 文件 | 行号 | 作用 |
|---|---|---|
| `wifi-profile/files/mt7992/l1profile.dat` | 4, 11 | `main_ifname=ra0;rai0` 定义双 band |
| `mtwifi-cfg/files/l1util/l1dat_parser.lua` | 209-227 | 按 `;` 拆分，分配 subidx |
| `mtwifi-cfg/files/mtwifi.sh` | 18-19, 47 | `subidx=1 → dbdc_main=1`，写入 UCI |
| `mtwifi-cfg/files/mtwifi-cfg/mtwifi_cfg` | 227-246 | DBDC 初始化：先 up main band |
| `mtwifi-cfg/files/mtwifi-cfg/mtwifi_cfg` | 361-366 | `set_chip_cfg` 守卫：非 main band 跳过 |
| `luci-app-mtwifi-cfg/.../wireless-mtk.js` | 1069, 1078 | `is_dbdc_main` 控制 UI 面板 |

### 关键事实

1. `dbdc_main` 是纯用户态 UCI 字段，由 `mtwifi.sh` 根据 `l1profile.dat` 中 `main_ifname` 的 `;` 分隔顺序决定。
2. `subidx=1`（第一个列出的 band，即 ra0/2.4G）→ `dbdc_main=1`；`subidx=2`（rai0/5G）→ `dbdc_main=0`。
3. `dbdc_main` **不写入 dat 文件的 `DBDC_MODE`**。`chip_cfgs` 表只含 `beacon_int` 和 `whnat`。
4. dat 中的 `DBDC_MODE=0/1` 是模板标记，**驱动内核不解析此字段**（全源码无 `RTMPGetKeyParameter("DBDC_MODE", ...)`）。
5. `DBDC_MODE` 在 Makefile 中是编译时宏（`#ifdef DBDC_MODE`），启用 DBDC 相关代码路径。
6. 驱动运行时 `CommonCfg.dbdc_mode` 从未被显式赋值，默认为 0，MT7992 每个 band 独立运行。
7. **2.4G 是 main band**：由 `l1profile.dat` 中 `INDEX0_main_ifname=ra0;rai0` 的排列顺序决定。

### 影响

不影响 v8.1 编译/刷机/实机验证。

---

## 2. cipher bitmask 驱动侧

### 两套 cipher 枚举

**内部 bitmask**（`sec_cmm.h:237-253`）：`SEC_CIPHER_NONE`(0) 到 `SEC_CIPHER_WPI_SMS4`(13)，用 `1 << enum` 存储为 bitmask。

**固件命令 ID**（`mt_cmd.h:3490-3509`）：`SEC_CIPHER_ID_NONE`(0) 到 `SEC_CIPHER_ID_BIP_GMAC_256`(17)，前 9 个与 bitmask 一致，之后分叉。

### dat 字面值 → bitmask 映射

| dat 字面值 | bitmask | 说明 |
|---|---|---|
| `NONE` | 0x01 (bit 0) | 开放 |
| `WEP` | 0x0E (bit 1\|2\|3) | WEP40+WEP104+WEP128 |
| `TKIP` | 0x10 (bit 4) | TKIP |
| `AES` / `CCMP128` | 0x20 (bit 5) | CCMP-128 |
| `CCMP256` | 0x40 (bit 6) | CCMP-256 |
| `GCMP128` | 0x80 (bit 7) | GCMP-128 |
| `GCMP256` | 0x100 (bit 8) | GCMP-256 |
| `TKIPAES` | 0x30 (bit 4\|5) | TKIP+CCMP128 混合 |

### 消费路径

1. `sec_profile.c:1800-1824`：dat `EncrypType` 按 `;` 分割 → `SetWdevEncrypMode()` 转 bitmask → 存入 `pSecConfig->PairwiseCipher`。
2. `cmm_sec.c:1677-1731`：`fill_wtbl_key_info_struc_v2()` 用 `IS_CIPHER_*` 检测 bitmask，映射为 `SEC_CIPHER_ID_*`，通过 WTBL SECURITY_KEY V2 命令下发 MCU。
3. GroupCipher 默认等于 PairwiseCipher（WPA+TKIP 混合模式除外，强制降为 TKIP）。
4. `TKIPAES` 因 if-else 优先级会先匹配 TKIP，组密钥降为 TKIP——这是 WPA 规范要求。

### 影响

不影响 v8.1 编译/刷机/实机验证。v8.1 dat 默认 `EncrypType=AES` 走 CCMP128 路径。

---

## 3. `EHT_ApBw` 取值表 + `WirelessMode` 枚举 + `TWTSupport` 位含义

### EHT_ApBw

| 值 | 含义 | 说明 |
|---|---|---|
| 0 | 20 MHz | |
| 1 | 20/40 MHz | 2.4G 默认 |
| 2 | 80 MHz | |
| 3 | 160 MHz | 5G 默认 |
| 4 | 320 MHz | 仅 6G |

- 非法值（>=5）回退为 20/40 MHz。
- 320MHz 非 6G 时降级为 160MHz。
- 定义在 `include/eht.h:156-163`，解析在 `ap_profile.c:1421`，实现在 `config_eht.c:380-404`。

### WirelessMode 完整枚举

| 值 | 枚举名 | 含义 | WMODE bitmask |
|---|---|---|---|
| 0 | PHY_11BG_MIXED | B/G 混合 | 0x006 |
| 1 | PHY_11B | 仅 B | 0x002 |
| 2 | PHY_11A | 仅 A | 0x001 |
| 6 | PHY_11N_2_4G | N 2.4G | 0x00A |
| 11 | PHY_11N_5G | N 5G | 0x011 |
| 12-15 | PHY_11VHT_* | AC 系列 | |
| 16 | PHY_11AX_24G | AX 2.4G | 0x04A |
| 17 | PHY_11AX_5G | AX 5G | 0x091 |
| 18 | PHY_11AX_6G | AX 6G | 0x120 |
| 22 | PHY_11BE_24G | BE 2.4G | 0x24A |
| 23 | PHY_11BE_5G | BE 5G | 0x4B1 |
| 24 | PHY_11BE_6G | BE 6G | 0x9B0 |

- 定义在 `include/oid.h:1162-1192`。
- 通过 `cfgmode_2_wmode()`（`cmm_cfg.c:516-524`）映射为 WMODE bitmask。
- MT7992 默认 2.4G=22，5G=23。

### TWTSupport 位含义

| 值 | bit0 (iTWT) | bit1 (bTWT) | 含义 |
|---|---|---|---|
| 0 | 否 | 否 | 禁用 |
| 1 | 是 | 否 | 仅 Individual TWT |
| 2 | 否 | 是 | 仅 Broadcast TWT |
| 3 | 是 | 是 | iTWT + bTWT |

- 定义在 `include/feature/twt/twt.h:35-39`。
- rTWT（Restricted TWT，EHT 特性）启用时会自动补 bTWT 位（`cmm_profile.c:2662-2676`）。
- MT7992 默认 `TWTSupport=3`（5G/6G），`TWTSupport=1`（SLT/MAP 场景降级）。

### 影响

不影响 v8.1 编译/刷机/实机验证。

---

## 4. MLO key 组接管逻辑

### MldGroup 索引语义

| grp 值范围 | 含义 | MLD 类型 |
|---|---|---|
| 0 | 非 MLO 或 single-link MLO | SINGLE |
| 1 ~ 16 | multi-link MLD | MULTI |
| 17 ~ 64 | single-link MLD | SINGLE |
| 65 | INVALID | 无效 |

- `grp=1` → `wdev->ap_mlo_disable = FALSE`（启用 MLO）。
- `grp=0` 或未配置 → `wdev->ap_mlo_disable = TRUE`（禁用 MLO）。

### Key 组接管核心

1. **PTK 安装**（`bss_mngr_sec.c:224-309`）：`mlo_install_key()` 通过 `get_mld_entry_by_mac()` 获取所有 link entry，遍历安装同一 PTK 到所有 link 的硬件 key table，每个 link 使用自己的 wcid 和 BssIndex。
2. **GTK 安装**（`bss_mngr_sec.c:363-428`）：`mlo_install_group_key()` 遍历 MLD entry 的所有 link，将各自的 GTK 安装到对应 BSS。每个 link 可以有不同的 GTK（通过 MLO GTK KDE 独立分发）。
3. **Port Security**（`bss_mngr_sec.c:311-359`）：遍历所有 link entry 依次更新端口安全状态。
4. **MLO GTK KDE**（`bss_mngr_sec.c:20-95`）：4-way handshake 中构建各 link 的 GTK KDE，包含 `link_id` 字段。

### dat 模板配置

- `mt7992.b0.dat`（2.4G）：`MldGroup=1;0`（BSS0 参与多链路，BSS1 不参与）
- `mt7992.b1.dat`（5G）：`MldGroup=1`（BSS0 参与多链路）
- DBDC 模板中 `MldGroup` 被注释掉（DBDC 模式不使用 MLO）

### 影响

不影响 v8.1 编译/刷机/实机验证。

---

## 5. iwpriv ioctl 完整清单

### 架构

三层分发：内核 `ap_priv_handler[]` → `ap_priv_tab[]`（用户可见 ioctl）→ `RTMP_AP_IoctlHandle()` 按 CMD 枚举分发。

### 实机验证的顶层 ioctl

实机 `iwpriv ra0` 输出 14 个顶层 ioctl（2026-06-22 实机日志）：

| iwpriv 子命令 | ioctl 号 | 说明 |
|---|---|---|
| `set` | 8BE2 | `iwpriv ra0 set <cmd>=<val>`，子命令在 `RTMP_PRIVATE_AP_SUPPORT_PROC[]` 表中线性查找 |
| `show` | 8BF1 | `iwpriv ra0 show <cmd>`，子命令在 `RTMP_PRIVATE_AP_SHOW_SUPPORT_PROC[]` 表中线性查找 |
| `phystate` | 8C01 | PHY 状态 |
| `get_site_survey` | 8BED | 扫描结果 |
| `set_wsc_oob` | 8BF9 | WSC OOB |
| `get_driverinfo` | 8BFD | 驱动信息 |
| `e2p` | 8BE7 | EEPROM 读写 |
| `mac` | 8BE5 | MAC CR 读写（仅 `DBG` 宏编译时注册） |
| `get_wsc_profile` | 8BF2 | WSC profile（仅 `WSC_AP_SUPPORT` 时注册） |
| `get_ba_table` | 8BF6 | BA 表 |
| `stat` | 8BE9 | 统计计数器 |
| `rd` | 8BF7 | RvR Debug |
| `rx` | 8BFB | RX 统计 |
| `testengine` | 8BEB | 测试引擎（仅 `CONFIG_WLAN_SERVICE` 时注册） |

`ap_priv_tab[]` 定义在 `package/mtk/drivers/mt_hwifi/src/mt_wifi/os/linux/ap_ioctl.c` 第 526-607 行。实机出现 14 个 ioctl 说明 `DBG`、`WSC_AP_SUPPORT`、`CONFIG_WLAN_SERVICE` 三个宏均已定义。

### set 命令分类（源码约 1181 个条目含条件编译，`ap_cfg.c:803-2590`）

| 分类 | 代表命令 |
|---|---|
| WiFi 基本配置 | `SSID`、`Channel`、`TxPower`、`BeaconPeriod`、`WirelessMode` |
| HT/VHT/HE/EHT | `HtBw`、`VhtBw`、`twtsupport`、`MuEdcaTimer` |
| 安全 | `AuthMode`、`EncrypType`、`WPAPSK`、`PMFMFPC`、`wpa3_test` |
| ACL | `AccessPolicy`、`ACLAddEntry`、`ACLDelEntry` |
| BSS/MBSS | `MbssMaxStaNum`、`NoForwarding`、`VLANEn` |
| 扫描/ACS/DFS | `SiteSurvey`、`AutoChannelSel`、`RadarDetectStart` |
| APCLI/Repeater | `ApCliEnable`、`ApCliSsid`、`MACRepeaterEn` |
| 调试/日志 | `Debug`、`ResetCounter`、`fwlog`、`trig_core_dump`、`ser` |
| TxBF/MU-MIMO | `TxBfProfileTag*`、`hqa_mu_*`、`set_muru_*` |
| 功率/热保护 | `tpc`、`tpc_duty`、`TxPwrManualSet`、`SKUCtrl` |
| VOW | `vow_*` 系列 |
| EHT/MLO | `apmld`、`mloagctx`、`mlooption`、`eml_oper_trig` |
| ATE | `ATE*` 系列 |

### show 命令分类（源码约 330 个条目含条件编译，`ap_cfg.c:2592-3099`）

| 分类 | 代表命令 |
|---|---|
| STA/连接 | `stainfo`、`peerinfo`、`stacountinfo`、`connStatus` |
| MIB/寄存器 | `mibinfo`、`wtbl`、`devinfo`、`sysinfo`、`bandinfo` |
| 调度/队列 | `dschinfo`、`agginfo`、`txqinfo`、`swqinfo` |
| 安全 | `secinfo`、`saeinfo` |
| 统计/性能 | `stat`、`tpinfo`、`radio_info`、`wfintcnt` |
| EEPROM | `e2pinfo`、`efuseinfo` |
| DFS/ACS | `DfsProvideChList`、`DfsNOP`、`AcsInfo` |
| SER | `serinfo`、`ser` |
| EHT/MLO | `eht_config`、`mldinfo`、`bssmngr`、`mldrec` |

### cfg80211 模式下的行为（本构建未启用）

源码中有 3 处 WARNING 打印（`ap_ioctl.c` 第 917、964、988 行），均在 `#ifdef RT_CFG80211_SUPPORT` 守卫下。WARNING 文本为 "iwpriv/ioctl will be phase out after 2022/4/E"。

但本仓库 `.config` 中 `CONFIG_MTK_WIFI7_CFG80211_SUPPORT is not set`，config.mk 第 540 行 `ifeq ($(CONFIG_CFG80211_SUPPORT),y)` 不成立，`RT_CFG80211_SUPPORT` 宏未定义。因此 WARNING 代码不会编译进驱动，iwpriv 路径不会打印任何 WARNING。

如果将来启用 CFG80211_SUPPORT，Makefile 第 362-365 行会定义 `-DNO_MTK_WEXT_PRIV`，导致 `ap_priv_tab[]` 整体不编译，iwpriv 将完全不可用。

### 实机验证结果（2026-06-22 实机日志）

实机测试暴露了多个命令名错误。以下命令在 show 表中**不存在**，返回 `Invalid argument`：

| 尝试的命令 | show 表中实际存在的命令 | 说明 |
|---|---|---|
| `show bss_color` | `show colorinfo` | BSS Color 信息，命令名是 `colorinfo` 不是 `bss_color` |
| `show heinfo` | 无 | 没有对应的 HE 信息命令 |
| `show bsscolorinfo` | `show colorinfo` | 同上 |
| `show he_bss_color` | `show colorinfo` | 同上 |

`set BSSColorValue=24` 返回 `Invalid argument`——`BSSColorValue` 在 set 表中**完全不存在**（全源码 grep 零结果）。BSS Color 只能通过 dat 文件配置，不能通过 iwpriv set 动态修改。

`set EncrypType=GCMP256` 静默成功——`EncrypType` 在 set 表第 1010 行存在，`GCMP256` 在 `cmm_sec.c:419-420` 被接受。

以下命令在 show 表中存在且无 `#ifdef` 守卫，实机可用：
- `show stainfo`（`ap_cfg.c:2597`）——无关联站点时不输出任何内容，但不报错
- `show stat`（`ap_cfg.c:2708`）
- `show colorinfo`（`ap_cfg.c:2850`，`#ifdef DOT11_HE_AX` 守卫，本构建已启用）

### 影响

不影响 v8.1 编译/刷机/实机验证。实机调试时可用 `iwpriv ra0 show stainfo`、`iwpriv ra0 show stat`、`iwpriv ra0 show colorinfo` 等只读命令，但需注意命令名必须与源码表中的字面一致。

---

## 6. SER（System Error Recovery）触发条件

### 编译开关

| 宏 | 状态 | 说明 |
|---|---|---|
| `ERR_RECOVERY` | 启用 | 主 SER 恢复路径 |
| `MTK_FE_RESET_RECOVER` | 启用 | 以太网前端 hang 联动恢复 |
| `WF_RESET_SUPPORT` | **关闭** | 心跳看门狗路径不编译 |

### SER 级别

| 级别 | 值 | 说明 | 状态 |
|---|---|---|---|
| LV0.0 | 0 | 仅打印日志 | 可用 |
| LV0.5 | 5 | WF 子系统重置 | **关闭**（`WF_RESET_SUPPORT=n`） |
| LV1.0 | 10 | 完整 PDMA0 停止-重置-恢复 | **主恢复路径** |
| FE_RESET | 50 | 以太网前端 reset | 可用 |
| FE_WDMA_RESET | 51 | WDMA 重置 | 可用 |
| LV10.0 | 100 | ETH handler 恢复 | 可用 |

### 触发条件

**主触发源**：MCU 固件检测到以下硬件错误后通过 connsys 事件回调 `mtk_rx_ser_event()` → `ser_event_enq()` 入队：

| Bit | 宏 | 含义 |
|---|---|---|
| 24 | `ERROR_DETECT_LMAC_ERROR` | LMAC 硬件错误 |
| 25 | `ERROR_DETECT_PSE_ERROR` | PSE 错误 |
| 26 | `ERROR_DETECT_PLE_ERROR` | PLE 错误 |
| 27 | `ERROR_DETECT_PDMA_ERROR` | PDMA 错误 |
| 28 | `ERROR_DETECT_PCIE_ERROR` | PCIe 总线错误 |

**附加触发源**：以太网前端 hang 通过 `mtk_fe_event()` notifier 触发 `FE_RESET` / `FE_WDMA_RESET`。

### LV1.0 恢复状态机

```
STOP_IDLE → STOP_IDLE_DONE → STOP_PDMA0 → RESET_PDMA0 → WAIT_N9_NORMAL → STOP_IDLE
```

6 个阶段，5 秒超时看门狗。恢复完成时：
- 对所有 STA 发送 BAR 刷新 BlockAck
- 更新所有 AP Beacon

### 调试接口

`show` 表中 SER 相关命令（`ap_cfg.c:2900-2903`，`#ifdef ERR_RECOVERY` 守卫）：

| 命令 | 功能 | handler 函数 |
|---|---|---|
| `iwpriv ra0 show ser` | dump SER 状态 + CR + 时间日志 + N9 心跳值 | `ShowSerProc2` |
| `iwpriv ra0 show serinfo` | dump SER 状态 + CR + 时间日志 | `ShowSerProc` |

`set` 表中也有 `ser` 命令（`ap_cfg.c:2185`），handler 为 `set_ser`，用于手动触发 SER。

注意：`show ser` 和 `set ser` 是不同的 handler 函数。`ERR_RECOVERY` 宏在 config.mk 第 11 行硬编码为 `y`，本构建已启用，这些命令在实机上应该可用，但尚未在实机上验证。

8 段时间戳计数器（T0-T7），13 个硬件状态寄存器 dump。

### 影响

不影响 v8.1 编译/刷机/实机验证。`ERR_RECOVERY` 已启用，`iwpriv ra0 show ser` / `show serinfo` 在实机上应该可用，但需要在下次实机测试时验证。

---

---

## 7. mt7992.c 编译时发现的空函数与 stub

### 三个空函数

| 函数 | 行号 | 说明 |
|------|------|------|
| `init_mac_cr()` | mt7992.c:1105-1108 | 仅一行 debug print，MAC 硬件寄存器初始化走其他路径 |
| `hif_ctrl_init()` | mt7992.c:13474 | HIF 控制寄存器初始化不在此实现 |
| `chipOp_post_init()` | mt7992.c:13470 | 芯片操作后初始化无任何操作 |

### BBPInit 仅为 stub

`BBPInit()`（mt7992.c:1110-1156）只打印 debug 信息，不写入任何硬件寄存器。行 1155 有 `"todo"` 注释。在 DBDC 模式下设置内存变量 `band_vld[1]=TRUE, band[1]=BAND_5G, cent_ch[1]=36`，但**不写入硬件**。BBP 的实际初始化路径待确认（可能在 `hwifi_init_hw_ring_setting` 或其他初始化函数中）。

### module_param mac 为死代码

`module_param mac`（rt_main_dev.c:36）声明的内核模块参数 `mac`，在 `mt_wifi_init`（`rtmp_init_inf.c:406-599`）中**从未被使用**。MAC 地址完全来自 dat 文件→profile→RtmpOSNetDevAttach 管道，回退到 EEPROM 仅当 AdminAddress 保持全零时发生。

### 影响

不影响编译/刷机/实机验证。这些是占位符代码，MTK 可能计划在未来版本中实现。

---

## 8. DBDC MAC 回退副作用

### 现象

`rt_linux.c:1853-1858` 中 BAND1 回退逻辑：当 dat 文件中只有 `MacAddress`（无 `MacAddress1`）时，驱动将 `AdminAddress[0] |= 0x8` 作为 BAND1 的 MAC。例如 base MAC 结尾为 `0x97`，`0x97 | 0x08 = 0x9F`（原地修改，**会污染 AdminAddress 原值**）。

BAND2 同理：`AdminAddress[0] |= 0xc`（rt_linux.c:1868）。

### 影响

在 TL-7DR7230 v2 上，如果 `02_network` 为 rai0 正确写入了 `MacAddress_Default`，此回退不会触发。但如果 dat 文件中缺少 `MacAddress1` 字段，rai0 将使用 `base | 0x8` 而非预期的 `base + 3`。

---

## 9. SAE 编译门控与 BN 库无硬件加速

### SAE 双路径架构

`sae.c`（5084 行，含完整 SAE 状态机和椭圆曲线运算）仅在 **`CFG80211=n`** 时编译（行 1：`#ifndef RT_CFG80211_SUPPORT`）。

当 `CFG80211=y` 时，`sae.c` 和 `ecc.c` 完全排除在编译外，SAE 握手由用户态 hostapd/wpa_supplicant 通过 `NL80211_CMD_EXTERNAL_AUTH` 处理。cfg80211 模式下 SAE 的 `external_auth` 回调仅支持 STA 模式（APCLI），不支持 AP 模式。

本仓库 `config.mk` 中 `CFG80211=n`，因此驱动内 SAE 实现编译进内核。

### BN 大整数库无硬件加速

`bn_lib.c`（6978 行，源自 OpenSSL）为纯软件实现，不包含任何硬件加密引擎（CE/RNG）调用。所有 Montgomery 模幂、模逆、椭圆曲线点乘均为 CPU 运算。SAE 握手的 PWE 推导（H2E 或 Hunting-and-Pecking）性能取决于 CPU 大整数运算速度。

### 影响

不影响编译/刷机/实机验证。

---

## 10. NL80211_CMD_SET_PMK 不存在

### 现象

`cfg80211.c` 中不存在标准 `NL80211_CMD_SET_PMK` 回调。WPA-Enterprise 的 PMK 写入完全通过 MTK vendor 私有扩展（`MTK_NL80211_VENDOR_SUBCMD_SET_PMKID`、`MTK_NL80211_VENDOR_ATTR_EASYMESH_SET_PMK`），而非标准 netlink 路径。`WIPHY_FLAG_STRICT_REGULATORY` 也被注释禁用（cfg80211.c:16572）。

### 影响

不影响家用场景（PSK/SAE 路径不需要外部 PMK）。

---

## 11. BeaconPeriod 为全局变量（双频架构缺陷）

### 现象

`Set_BeaconPeriod_Proc`（ap_cfg.c:11989）的注释明确指出："新芯片有能力支持 2G/5G 分离 Beacon Period"。但当前实现中 BeaconPeriod 仍是全局变量 `pAd->CommonCfg.BeaconPeriod`，2.4G 和 5G 共用一个值。对 TL-7DR7230 v2（MT7988D 双频）而言，无法为 2.4G 和 5G 分别设置不同的 Beacon 间隔。

### 影响

不影响编译/刷机/实机验证。仅当需要为不同频段设置不同 Beacon 间隔时成为限制。

---

## 12. WFA 规范违规

`ap_mgmt_assoc.c` 中 3 处违反 Wi-Fi Alliance 规范：

| 行号 | 行为 | 说明 |
|------|------|------|
| 206-221 | WEP/TKIP 在 HT 模式下允许关联 | 仅降速到 Non-HT，不拒绝关联 |
| 519 | WEP 关联跳过 4-way 握手 | 直接认为关联成功并安装密钥，无 EAPOL 交互 |
| 827-831 | AKMMap=0 时回落为 Open/None | 不返回错误拒绝 |

### 影响

不影响家用场景（dat 模板默认 AES/WPA2-PSK，不触发这些路径）。

---

## 13. PCIe 两级重映射为非原子操作

### 现象

mt7992.c:6211-6299 实现两级重映射窗口（L1 物理/CONN_INFRA 地址，L2 WFSYS 地址）。每次读写流程为：备份当前 remap 值→设置新 remap→访问目标→恢复 remap。这四个步骤不是原子操作，在极端情况下存在竞态可能。

### 影响

不影响编译/刷机/实机验证。竞态概率极低。

---

## 14. BSS Color 完整实现路径

### 发现

BSS Color 核心实现在 `protocol/ax/bss_color.c`（1115 行），不在 ap.c/bcn.c/cmm_cfg.c 中。全路径：

1. dat 文件→`bss_color_profile_enable()`（bss_color.c:1088）解析值（0=禁用/255=自动/254=全MBSS自动/1-63=手动）
2. BSS 启动→`bss_color_init()`（bss_color.c:559）根据配置获取颜色
3. `deliver_bss_color()`（bss_color.c:38）→`HW_UPDATE_BSSINFO` 写入硬件
4. 碰撞检测→`bss_color_trigger_collision()`→定时器→`trigger_timer_callback()`→`bss_color_acquire()` 换色
5. 新颜色生效→`bss_color_event_handler()`→`deliver_bss_color`→`UpdateBeaconHandler_BPCC`

`bss_color_acquire()` 实现一个 bitmap 占用表（32 个 slot，颜色值 1-63，6-bit），通过 `bcolor_acquire_entry`/`bcolor_occupy_entry`/`bcolor_release_entry` 管理。碰撞检测后 AP 周期 50TU 重新检测。

### 影响

ECR #9 已确认：BSS Color 只能通过 dat 或 iwpriv `color_dbg`（8 种 debug action）修改，不存在 `iwpriv set BSSColorValue=X` 命令。

---

## 总结

| 项 | 是否影响编译 | 是否影响刷机 | 是否影响实机验证 | 后续动作 |
|---|---|---|---|---|
| 1 dbdc_main 写入路径 | 否 | 否 | 否 | 无 |
| 2 cipher bitmask 驱动侧 | 否 | 否 | 否 | 无 |
| 3 EHT_ApBw/WirelessMode/TWTSupport | 否 | 否 | 否 | 无 |
| 4 MLO key 组接管 | 否 | 否 | 否 | 无 |
| 5 iwpriv 清单 | 否 | 否 | 否（调试接口） | 下次实机测试验证 `show ser` / `show serinfo` |
| 6 SER 触发条件 | 否 | 否 | 否（异常时排查） | 同上 |
| 7 mt7992.c 空函数与 stub | 否 | 否 | 否 | 无（占位符代码） |
| 8 DBDC MAC 回退副作用 | 否 | 否 | 否（dat 有独立 MAC 时） | 无 |
| 9 SAE 编译门控 | 否 | 否 | 否 | 无 |
| 10 NL80211_CMD_SET_PMK | 否 | 否 | 否 | 无 |
| 11 BeaconPeriod 全局共享 | 否 | 否 | 否 | 无 |
| 12 WFA 规范违规 | 否 | 否 | 否 | 无 |
| 13 PCIe 重映射非原子 | 否 | 否 | 否 | 无 |
| 14 BSS Color 完整路径 | 否 | 否 | 否 | 无 |

**当前结论**：14 项全部阅读完成，均不影响编译/刷机/实机验证。本次新增的第 7-14 项是 2026-06-27 全驱动逐行阅读中发现的新细节。
