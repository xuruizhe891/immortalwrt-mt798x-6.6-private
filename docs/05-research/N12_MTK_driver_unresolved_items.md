# N12: MTK 闭源驱动未理解项补齐阅读记录

> 2026-06-23 会话产物。
> 来源：6 个 explore 子 agent 并行阅读 MTK_CODE_REVIEW 中标记为"未读"或"未理解"的项。
> 目的：补齐 dbdc_main 写入路径、cipher bitmask 驱动侧、EHT_ApBw/WirelessMode/TWTSupport、MLO key 组、iwpriv 清单、SER 触发条件。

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

三层分发：内核 `ap_priv_handler[]` → `ap_priv_tab[]`（11 个用户可见子命令）→ `RTMP_AP_IoctlHandle()` 按 CMD 枚举分发。

### 用户可见子命令

| iwpriv 子命令 | 说明 |
|---|---|
| `set` | `iwpriv ra0 set <cmd>=<val>` |
| `show` | `iwpriv ra0 show <cmd>` |
| `e2p` | EEPROM 读写 |
| `mac` | MAC CR 读写（仅 DBG 编译） |
| `stat` | 统计计数器 |
| `get_site_survey` | 扫描结果 |
| `get_ba_table` | BA 表 |
| `rd` | RvR Debug |
| `rx` | RX 统计 |
| `phystate` | PHY 状态 |
| `get_driverinfo` | 驱动信息 |

### set 命令分类（约 500+ 条目，`ap_cfg.c:803-2533`）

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

### show 命令分类（约 200+ 条目，`ap_cfg.c:2592-3097`）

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

### cfg80211 模式下的行为

所有 iwpriv 路径会打印 WARNING（`ap_ioctl.c:917-921`）："iwpriv/ioctl will be phase out after 2022/4/E"，但命令仍会执行。

### 影响

不影响 v8.1 编译/刷机/实机验证。实机调试时可用 `iwpriv ra0 show stainfo`、`iwpriv ra0 show stat` 等只读命令。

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

| 命令 | 功能 |
|---|---|
| `iwpriv ra0 ser` | dump SER 状态 + CR + 时间日志 + N9 心跳值 |
| `iwpriv ra0 serinfo` | dump SER 状态 + CR + 时间日志 |

8 段时间戳计数器（T0-T7），13 个硬件状态寄存器 dump。

### 影响

不影响 v8.1 编译/刷机/实机验证。实机异常断流时可通过 `iwpriv ra0 ser` 检查是否触发了 SER 恢复。

---

## 总结

| 项 | 是否影响 v8.1 编译 | 是否影响刷机 | 是否影响实机验证 | 后续动作 |
|---|---|---|---|---|
| 1 dbdc_main 写入路径 | 否 | 否 | 否 | 无 |
| 2 cipher bitmask 驱动侧 | 否 | 否 | 否 | 无 |
| 3 EHT_ApBw/WirelessMode/TWTSupport | 否 | 否 | 否 | 无 |
| 4 MLO key 组接管 | 否 | 否 | 否 | 无 |
| 5 iwpriv 清单 | 否 | 否 | 否（调试接口） | 无 |
| 6 SER 触发条件 | 否 | 否 | 否（异常时排查） | 无 |

**当前结论**：6 项未理解项全部阅读完成，均不影响 v8.1 编译/刷机/实机验证。这些是驱动内部既有逻辑，代码完整且自洽。
