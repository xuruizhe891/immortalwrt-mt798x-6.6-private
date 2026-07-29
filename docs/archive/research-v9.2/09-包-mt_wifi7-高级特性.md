# Wi-Fi 6/7 高级特性代码实现与 LuCI/uci 映射研究报告

> 2026-06-23 会话产物。
> 范围：TL-7DR7230 v2（MT7992 BE7200）mt_wifi7 驱动 + mtwifi-cfg + luci-app-mtwifi-cfg。
> 目的：为 Spatial Reuse、OFDMA、MU-MIMO、MLO 四项高级特性的后续 LuCI/uci 扩展提供代码依据。

> **版本：V2（2026-06-30 重组）** — 按仓库代码路径重新编号，内容保持 V1 不变。上一版本：V1（原编号文档）。
---

## 0. 通用背景

本研究中涉及的技术缩写先给出中文解释：

| 缩写 | 英文全称 | 中文含义 |
|---|---|---|
| OFDMA | Orthogonal Frequency Division Multiple Access | 正交频分多址接入 |
| MU-MIMO | Multi-User Multiple-Input Multiple-Output | 多用户多入多出 |
| MLO | Multi-Link Operation | 多链路操作（Wi-Fi 7） |
| SR | Spatial Reuse | 空间复用（Wi-Fi 6） |
| BSS Color | Basic Service Set Color | 基础服务集颜色 |
| EHT | Extremely High Throughput | 极高吞吐量（802.11be / Wi-Fi 7） |
| HE | High Efficiency | 高效率（802.11ax / Wi-Fi 6） |
| MLR | MTK Multi-Link Repeater/Recovery | 联发科多链路中继/恢复 |
| T2LM | TID-to-Link Mapping | 业务标识到链路映射 |
| EMLSR | Enhanced Multi-Link Single Radio | 增强型多链路单射频 |

---

## 1. Spatial Reuse（空间复用）

### 1.1 技术简介

Spatial Reuse 是 802.11ax 引入的机制。当 AP 听到同频其他 BSS 的帧时，如果对方的 BSS Color 不同且信号强度低于阈值，AP 可以选择不退避，直接并发传输，从而提升密集部署下的吞吐。

### 1.2 dat 字段

| dat 字段 | 含义 | 取值范围 | mt7992 默认值 | 是否被驱动消费 | 当前 UI/UCI 映射 |
|---|---|---|---|---|---|
| `SREnable` | Spatial Reuse 总开关 | 0 / 1 | 1 | 是 | 无 |
| `SRMode` | SR 模式，控制 EasyMesh/MAP 场景 | 0 / 1 / 2 | 0 | 是 | 无 |
| `SRSDEnable` | SR Signal Detection 开关 | 0 / 1 | 1 | 是 | 无 |
| `SRDPDEnable` | SR Dynamic Packet Detection 开关 | 0 / 1 | 0 | 是 | 无 |

### 1.3 关键代码路径

| 文件 | 行号 | 说明 |
|---|---|---|
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/cmm_profile.c` | 7985–7992 | 读取 4 个 SR 字段 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/sr_cmd.c` | 364–430 | `SrProfileSREnable` 等解析函数 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/sr_cmd.c` | 433–530 | `SrMbssInit`：通过 `UNI_CMD_SR_CFG_*` 下发固件 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/protocol/ax/mgmt_he.c` | 969–995 | `build_spatial_reuse_param_set_ie` 构造 HE SR IE |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/rtmp.h` | 3667–3670 | `CommonCfg.SREnable` 等定义 |

### 1.4 当前 LuCI/uci 状态

- `BSSColorValue` 的 uci→dat 链路已实现：`he_bss_color` → `BSSColorValue`。
- Spatial Reuse 的 4 个字段**完全没有** uci/LuCI 映射。
- 旧版 `luci-app-mtk` 曾暴露 `SREnable` 单个开关。

### 1.5 未来改造清单

参考 BSS Color 链路，新增以下映射：

1. **`wireless-mtk.js`**：在 Advanced Settings 页签新增：
   - `spatial_reuse`（Flag）→ `SREnable`
   - `spatial_reuse_mode`（ListValue: 0/1/2）→ `SRMode`
   - `spatial_reuse_sd`（Flag）→ `SRSDEnable`
   - `spatial_reuse_dpd`（Flag）→ `SRDPDEnable`
   - 依赖 HE/BE 模式（`add_dep_he_feature` / `add_dep_be_feature`）

2. **`netifd/mtwifi.sh`**：
   ```sh
   config_add_boolean spatial_reuse spatial_reuse_sd spatial_reuse_dpd
   config_add_int spatial_reuse_mode
   ```

3. **`mtwifi_cfg`**：在 BSS Color 处理块后新增：
   ```lua
   if cfg.config.spatial_reuse ~= nil then dats.SREnable = cfg.config.spatial_reuse end
   if cfg.config.spatial_reuse_mode ~= nil then dats.SRMode = cfg.config.spatial_reuse_mode end
   if cfg.config.spatial_reuse_sd ~= nil then dats.SRSDEnable = cfg.config.spatial_reuse_sd end
   if cfg.config.spatial_reuse_dpd ~= nil then dats.SRDPDEnable = cfg.config.spatial_reuse_dpd end
   ```

4. **`mtwifi_defs.lua`**：把 `SREnable`、`SRMode`、`SRSDEnable`、`SRDPDEnable` 加入 `reinstall_cfgs`，确保重装时保留。

### 1.6 注意事项

- `SRMode` 与 EasyMesh/MAP 强相关，普通 AP 场景保持 0 即可。
- HE SR IE 的构建不直接读取这 4 个字段，而是由固件根据下发命令决定是否执行 SR。

---

## 2. OFDMA

### 2.1 技术简介

OFDMA 把信道划分为多个资源单元（RU），同时服务多个用户，降低延迟、提升多用户场景下的效率。Wi-Fi 6 为 HE OFDMA，Wi-Fi 7 在 EHT 模式下继续使用并扩展。

### 2.2 dat 字段

| dat 字段 | 含义 | 取值范围 | 当前默认值 | 是否被驱动消费 | 当前 UI/UCI 映射 |
|---|---|---|---|---|---|
| `MuOfdmaDlEnable` | AX 下行 MU-OFDMA | 0 / 1 | 1 | 是 | ✅ `ofdma_dl`（AX 模式） |
| `MuOfdmaUlEnable` | AX 上行 MU-OFDMA | 0 / 1 | 1 | 是 | ✅ `ofdma_ul`（AX 模式） |
| `PpOfdmaDlEnable` | BE 下行 OFDMA | 0 / 1 | 1 | 是 | ✅ `ofdma_dl`（BE 模式） |
| `PpOfdmaUlEnable` | BE 上行 OFDMA | 0 / 1 | 1 | 是 | ✅ `ofdma_ul`（BE 模式） |
| `ApCliMuOfdmaDlEnable` | STA 下行 MU-OFDMA | 0 / 1 | 1 | 是 | 无 |
| `ApCliMuOfdmaUlEnable` | STA 上行 MU-OFDMA | 0 / 1 | 0 | 是 | 无 |
| `HE_OfdmaUserNum` | HE OFDMA 单 PPDU 最大用户数 | 1..N | 由芯片能力决定 | 是 | 无 |
| `ofdma_timeout` | OFDMA ACK timeout | 微秒 | 内部默认值 | 是 | 无 |

### 2.3 关键代码路径

| 文件 | 行号 | 说明 |
|---|---|---|
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/cmm_profile.c` | 3155–3180 | 解析 `MuOfdmaDlEnable` |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/cmm_profile.c` | 3214–3240 | 解析 `PpOfdmaDlEnable` |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/cmm_profile.c` | 3268–3295 | 解析 `MuOfdmaUlEnable` |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/cmm_profile.c` | 3327–3350 | 解析 `PpOfdmaUlEnable` |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/protocol/ax/config_he.c` | 203–215 | `wlan_config_set_mu_dl_ofdma` |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/protocol/be/config_eht.c` | 945–958 | `wlan_config_set_pp_dl_ofdma` |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/fw_cmd.c` | 2293–2296 | `fgDlOfdmaEn` / `fgUlOfdmaEn` 下发 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/pp_cmd.c` | 290–296 | PP OFDMA 控制 |

### 2.4 当前 LuCI/uci 状态

- AP 模式下 `ofdma_dl` / `ofdma_ul` 已实现，并根据模式自动分流：
  - AX 模式写入 `MuOfdma*Enable`
  - BE 模式写入 `PpOfdma*Enable`
- STA/APCLI 模式无映射。
- 当前 UI 没有 HE/EHT 模式依赖，导致 n/ac 模式下也显示开关，但后端不会写入 dat。

### 2.5 未来改造清单

1. **`wireless-mtk.js`**：
   - 给 `ofdma_dl` / `ofdma_ul` 增加 HE/EHT 依赖，避免在 n/ac 模式显示。
   - 可选：新增 `apcli_ofdma_dl` / `apcli_ofdma_ul` 支持 STA 模式。

2. **`netifd/mtwifi.sh`**：如新增 STA 字段：
   ```sh
   config_add_boolean apcli_ofdma_dl apcli_ofdma_ul
   ```

3. **`mtwifi_cfg`**：在 STA 分支增加：
   ```lua
   set_dat(dats, apidx, "ApCliMuOfdmaDlEnable", v.config.apcli_ofdma_dl)
   set_dat(dats, apidx, "ApCliMuOfdmaUlEnable", v.config.apcli_ofdma_ul)
   ```

4. **`mtwifi_defs.lua`**：补充默认值：
   ```lua
   ["ApCliMuOfdmaDlEnable"] = "1",
   ["ApCliMuOfdmaUlEnable"] = "0",
   ```

### 2.6 注意事项

- `mu_beamformer` 与 OFDMA 独立，OFDMA 不依赖 beamformer。
- 当前"一个开关、后端自动分流"的方式已足够简单，不建议把 AX/BE 拆成两个 UI 开关。

---

## 3. MU-MIMO

### 3.1 技术简介

MU-MIMO 允许 AP 在同一时频资源上同时向多个用户传输（DL）或从多个用户接收（UL）。Wi-Fi 6 支持 DL/UL MU-MIMO，Wi-Fi 7 继续增强。

### 3.2 dat 字段

| dat 字段 | 含义 | 取值范围 | 当前默认值 | 是否被驱动消费 | 当前 UI/UCI 映射 |
|---|---|---|---|---|---|
| `MuMimoDlEnable` | AX 下行 MU-MIMO | 0 / 1 | `mtwifi_defs.lua`: 0；dat: 1 | 是 | ✅ `mumimo_dl` |
| `MuMimoUlEnable` | AX 上行 MU-MIMO | 0 / 1 | `mtwifi_defs.lua`: 0；dat: 1 | 是 | ✅ `mumimo_ul` |
| `PpMuMimoDlEnable` | BE 下行 MU-MIMO | 0 / 1 | `mtwifi_defs.lua`: 0；dat: 1 | 是 | ✅ 经 `mumimo_dl` 映射 |
| `PpMuMimoUlEnable` | BE 上行 MU-MIMO | 0 / 1 | `mtwifi_defs.lua`: 0；dat: 1 | 是 | ✅ 经 `mumimo_ul` 映射 |
| `ApCliMuMimoDlEnable` | STA 下行 MU-MIMO | 0 / 1 | 0 | 是 | 无 |
| `ApCliMuMimoUlEnable` | STA 上行 MU-MIMO | 0 / 1 | 0 | 是 | 无 |
| `ETxBfEnCond` | 显式 TxBf 条件使能 | 0 / 1 | 0 | 是 | ✅ `mu_beamformer` |
| `MUTxRxEnable` | MU Tx/Rx 使能 | 0 / 1 / 3 | 0 | 是 | ✅ 随 `mu_beamformer` 联动 |
| `ITxBfEn` | 隐式 TxBf 使能 | 0 / 1 | 0 | 是 | ✅ 随 `mu_beamformer` 联动 |

### 3.3 关键代码路径

| 文件 | 行号 | 说明 |
|---|---|---|
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/cmm_profile.c` | 3389–3444 | 解析 `MuMimoDlEnable` |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/cmm_profile.c` | 3447–3503 | 解析 `PpMuMimoDlEnable` |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/cmm_profile.c` | 3514–3564 | 解析 `MuMimoUlEnable` |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/cmm_profile.c` | 3567–3618 | 解析 `PpMuMimoUlEnable` |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/protocol/ax/config_he.c` | 227–249 | `wlan_config_set_mu_dl_mimo` |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/protocol/be/config_eht.c` | 971–995 | `wlan_config_set_pp_dl_mu_mimo` |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/protocol/ax/mgmt_he.c` | 237–284 | HE 能力 IE 中 MU-MIMO 位 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/protocol/be/mgmt_eht.c` | 245–272 | EHT 能力 IE 中 MU-MIMO 位 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/fw_cmd.c` | 2293–2296 | `fgDlMimoEn` / `fgUlMimoEn` 下发 |

### 3.4 当前 LuCI/uci 状态

- `mu_beamformer`（radio 级）已实现，控制 `ETxBfEnCond` / `MUTxRxEnable` / `ITxBfEn`。
- `mumimo_dl` / `mumimo_ul`（interface 级）已实现。
- **DL MU-MIMO 强依赖 beamformer**：若 `ETxBfEnCond=0`，驱动会强制把 `MuMimoDlEnable` / `PpMuMimoDlEnable` 改为 0。
- `mu_beamformer` 标签为"MU-MIMO"，容易与 `mumimo_dl`/`mumimo_ul` 混淆。

### 3.5 未来改造清单

1. **`wireless-mtk.js`**：
   - 将 `mu_beamformer` 标签改为 "MU-MIMO Beamformer" 或 "MU-MIMO (TxBf)"，避免混淆。
   - 为 `mumimo_dl` 增加 help text："Requires MU-MIMO Beamformer to be enabled for DL direction."
   - 可选：为 `mumimo_dl` 增加 `depends('mu_beamformer', '1')`。

2. **`mtwifi_defs.lua`**：
   - 如希望默认开启，可把 `MuMimoDlEnable` / `MuMimoUlEnable` / `PpMuMimo*` 默认值从 `"0"` 改为 `"1"`。

3. **`mtwifi_cfg`**：
   - 可选：写入 `mumimo_dl` 前检查 `mu_beamformer`，若未开启可打印 warning。

### 3.6 注意事项

- `mu_beamformer` 是 DL MU-MIMO 的前置条件，UL MU-MIMO 无此强制依赖。
- 当前 `mtwifi_defs.lua` 中 MU-MIMO 默认值为 0，因此 UCI 未配置时实际关闭。

---

## 4. MLO（Multi-Link Operation）

### 4.1 技术简介

MLO 是 Wi-Fi 7 的核心特性，允许一个 STA 同时通过多条链路（如 2.4G + 5G）与 AP 通信，实现负载均衡、低延迟和冗余。需要驱动、固件、客户端三方支持。

### 4.2 dat 字段

| dat 字段 | 含义 | 取值范围 | mt7992 默认值 | 是否被驱动消费 | 当前 UI/UCI 映射 |
|---|---|---|---|---|---|
| `MldGroup` | MLD group ID | 0..64，0 表示不参与 | b0: `1;0`，b1: `1` | 是 | ✅ `mlo`（布尔） |
| `ApcliMloDisable` | STA 侧禁用 MLO | 0 / 1 | 1 | 是 | 无 |
| `MLREnable` | MTK MLR 开关 | 0 / 1 | 1 | 是 | 无 |
| `MLRVersion` | MLR 版本 | 1 / 2 | 2 | 是 | 无 |
| `TidMapping` | TID 映射值 | 0..255 | 255 | 是 | 无 |
| `Single_RNR` | 单一 RNR | 0 / 1 | 1 | 是 | 无 |
| `EHT_ApEmlsr_mr` | EMLSR mode request | 0 / 1 | 1 | 是 | 无 |
| `EHT_ApEmlsr_mr_OMN` | EMLSR via OMN | 0 / 1 | 0 | 是 | 无 |
| `EHT_ApEmlsr_mr_trans_to` | EMLSR transition timeout | 0 / 1 | 0 | 是 | 无 |
| `EHT_ApT2lmNegoSupport` | T2LM 协商支持 | 0 / 1 | 1 | 是 | 无 |
| `EHT_ApcliT2lmNegoSupport` | ApCli T2LM 支持 | 0 / 1 | 1 | 是 | 无 |
| `MldAddr` | MLD MAC 地址 | MAC 字符串 | 空 | 是 | 注释中 |

### 4.3 关键代码路径

| 文件 | 行号 | 说明 |
|---|---|---|
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/ap_profile.c` | 990–1027 | 解析 `MldGroup` |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/ap_profile.c` | 1048–1090 | 解析 `MldAddr` |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/ap_profile.c` | 1133–1584 | 解析 EHT/MLO 全字段 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/cmm_profile.c` | 8070–8085 | 解析 `MLREnable` / `MLRVersion` |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/cmm_profile.c` | 8116–8122 | 解析 `Single_RNR` |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/protocol/be/mgmt_eht.c` | 30–96 | 构造/解析 Multi-Link IE |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/mld_link_mgr.c` | 16–90 | MLD link manager |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/mlr/mlr.c` | 30–88 | MLR 版本选择 |
| `package/mtk/drivers/mt_wifi7/src/mt_wifi/mk/config/config.mk` | 174 | `DOT11_EHT_BE` 编译开关 |

### 4.4 当前 LuCI/uci 状态

- 只有一个 `mlo` 布尔开关，映射到 `MldGroup=1`（开启）或 `0`（关闭）。
- 没有按 BSS 配置不同 MLD group 的能力。
- `MLREnable`、`MLRVersion`、EMLSR、T2LM 等均未映射。

### 4.5 未来改造清单

1. **`wireless-mtk.js`**：
   - 将 `mlo` 移到 Advanced 或新增 "MLO" tab。
   - 增加依赖：仅在 `mode='ap'` 且 `htmode` 以 `EHT` 开头时显示。
   - 新增字段：
     - `mlr_enable`（Flag）→ `MLREnable`
     - `mlr_version`（ListValue: 1/2）→ `MLRVersion`
     - `apcli_mlo_disable`（Flag）→ `ApcliMloDisable`
     - `eht_ap_emlsr`（Flag）→ `EHT_ApEmlsr_mr`
     - `eht_ap_t2lm`（Flag）→ `EHT_ApT2lmNegoSupport`
     - `tid_mapping`（Value: 0..255）→ `TidMapping`
     - `single_rnr`（Flag）→ `Single_RNR`
   - 如需要按 BSS 配置 `MldGroup`，把 `mlo` 从 Flag 改为 Value。

2. **`netifd/mtwifi.sh`**：
   ```sh
   config_add_boolean mlr_enable apcli_mlo_disable single_rnr eht_ap_emlsr eht_ap_t2lm
   config_add_int mlr_version tid_mapping
   ```

3. **`mtwifi_cfg`**：在 `MldGroup` 映射区新增：
   ```lua
   set_dat(dats, apidx, "MLREnable", v.config.mlr_enable)
   set_dat(dats, apidx, "MLRVersion", v.config.mlr_version)
   set_dat(dats, apidx, "ApcliMloDisable", v.config.apcli_mlo_disable)
   set_dat(dats, apidx, "EHT_ApEmlsr_mr", v.config.eht_ap_emlsr)
   set_dat(dats, apidx, "EHT_ApT2lmNegoSupport", v.config.eht_ap_t2lm)
   set_dat(dats, apidx, "TidMapping", v.config.tid_mapping)
   set_dat(dats, apidx, "Single_RNR", v.config.single_rnr)
   ```

4. **`mtwifi_defs.lua`**：补充默认值：
   ```lua
   ["MLREnable"] = "1",
   ["MLRVersion"] = "2",
   ["ApcliMloDisable"] = "1",
   ["Single_RNR"] = "1",
   ["EHT_ApEmlsr_mr"] = "1",
   ["EHT_ApT2lmNegoSupport"] = "1",
   ```

5. **翻译文件**：`package/mtk/applications/luci-app-mtwifi-cfg/po/zh_Hans/mtwifi-cfg.po` 新增 `msgid`/`msgstr`。

### 4.6 注意事项

- `MLREnable` 是 MTK 私有 MLR 功能，不等同于 MLO 总开关。
- 当前 UI 把 `MldGroup` 简化为布尔，多 MBSSID 场景下可能需要改为按 BSS 值输入。
- `mtwifi_cfg` 只有 cfg→dat 方向，没有 dat→cfg 回读；新增字段同样受此限制。
- MLO 需要客户端支持；即使 UI 暴露字段，终端不支持也不会生效。

---

## 5. 四项特性当前实现总览

| 特性 | dat 字段 | 驱动支持 | 当前 LuCI/uci | 改造复杂度 |
|---|---|---|---|---|
| BSS Color | `BSSColorValue` | 完整 | ✅ 已实现 | — |
| Spatial Reuse | `SREnable` / `SRMode` / `SRSDEnable` / `SRDPDEnable` | 完整 | ❌ 无 | 中 |
| OFDMA | `MuOfdma*` / `PpOfdma*` / `ApCliMuOfdma*` | 完整 | ⚠️ AP 已有，STA/APCLI 缺失 | 低 |
| MU-MIMO | `MuMimo*` / `PpMuMimo*` / `ApCliMuMimo*` / beamformer | 完整 | ⚠️ 已有，但标签易混淆 | 低 |
| MLO | `MldGroup` / `MLREnable` / `MLRVersion` / EMLSR / T2LM 等 | 较完整 | ⚠️ 仅 `MldGroup` 布尔 | 高 |

---

## 6. 推荐优先级

1. **最高：MU-MIMO 标签优化** — 改动最小，收益明显，消除用户混淆。
2. **高：OFDMA 增加 HE/EHT 依赖** — 避免 n/ac 模式下显示无效开关。
3. **中：Spatial Reuse 完整映射** — 有 BSS Color 样板，改动可控。
4. **低：MLO 高级字段映射** — 涉及面大，且需客户端配合，建议稳定后再做。
