# 全链追溯报告：common/M10

> 追溯时间：2026-07-11
> 目标路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/`
> 文件清单：`config_phy.c` (373L) · `fd.c` (186L) · `fpga.c` (34L) · `log_time.c` (201L)

---

## 文件 1: `config_phy.c` (373行)

### 概述

PHY 配置层的 init/set/get 函数的集合。设计模式为**对象封装**（`struct phy_cfg` 作数据存储，若干全局函数作方法），属于 Ralink 风格的"伪 OOP"。

### 类型定义追溯

#### `struct phy_cfg` → `include/common/config_export.h:34`
```
ch_band, ap_bw, ap_cen_ch, tx_stream, rx_stream, cen_ch_2, ack_policy[WMM_NUM_OF_AC=4],
TXBF_SUPPORT → ETxBfEnCond, ITxBfEn
mu_dl_ofdma, mu_ul_ofdma, mu_dl_mimo, mu_ul_mimo, fixed_mcs, ul_mu_data_disable_rx, er_su_rx_disable
DOT11_EHT_BE → pp_dl_ofdma, pp_ul_ofdma, pp_dl_mu_mimo, pp_ul_mu_mimo, pp_mu_ctrl_valid[PP_MU_OP_MAX_NUM]
```

#### `struct wlan_config` → `include/common/mgmt/be_internal.h:29`
```
{ struct phy_cfg phy_conf; struct ht_cfg ht_conf; struct vht_cfg vht_conf; struct he_cfg he_conf;
  DOT11_EHT_BE → struct eht_cfg eht_conf; }
```

#### `struct wpf_ctrl` → `include/common/config_export.h:30`
```
{ struct wpf_data pf[WDEV_NUM_MAX]; }
```
`struct wpf_data` → `config_export.h:23`：`{ UCHAR idx; void *dev; void *conf; void *oper; }`

`wdev->wpf_cfg` 指针类型为 `void *`，被强制转换为 `struct wlan_config *`。无类型安全检查。

#### `MCS_NSS_CAP(_pAd)` → `include/rtmp.h:1126`
```
#define MCS_NSS_CAP(_pAd)  (&_pAd->mcs_nss)
```

#### `struct mcs_nss_caps` → `include/hw_ctrl/cmm_chip.h:797`
```
{ BOOLEAN g_band_256_qam; UINT8 max_nss; UINT8 max_path[2]; UINT8 max_vht_mcs;
  UINT8 bw160_max_nss; UINT8 max_24g_ru_num; UINT8 max_5g_ru_num; UINT8 ext_bw_nss; }
```

### 条件编译分支表

| 宏 | 行号 | 围堵内容 |
|---|---|---|
| `TXBF_SUPPORT` | 30-33, 42-45, 226-252, 329-353 | ETxBfEn/ITxBfEn 的 init/set/get |
| `DOT11_HE_AX` | 138-162 | `wlan_config_set_ap_bw`, `wlan_config_set_ap_cen` |

### 调用链

#### 链 1: `phy_cfg_init` (L28-41)
- **入口**: `VOID phy_cfg_init(struct phy_cfg *obj)`
- **代码摘要**: 初始化 phy_cfg 对象的成员为默认值
- **条件编译**: `TXBF_SUPPORT` → ETxBfEnCond=SUBF_OFF(0), ITxBfEn=SUBF_OFF(0)
- **赋值**:
  - `mu_dl_ofdma=0`, `mu_ul_ofdma=0`, `mu_dl_mimo=0`, `mu_ul_mimo=0`
  - `fixed_mcs=0xff`（0xff = 未设置）
  - `ul_mu_data_disable_rx=1`（默认禁止上行 MU 数据 RX）
  - `er_su_rx_disable=0`
- **返回值**: VOID，无检查
- **异常路径**: 无（接收 struct 指针，假设非 NULL）
- **关键变量**: `SUBF_OFF` → `include/feature/txbf/mt_txbf.h:147` enum = 0

#### 链 2: `phy_cfg_exit` (L43-46)
- **入口**: `VOID phy_cfg_exit(struct phy_cfg *obj)`
- **代码摘要**: `os_zero_mem(obj, sizeof(struct phy_cfg))`
- **os_zero_mem** → `include/common/mt_os_util.h:39`（声明），实现在 `os/linux/rt_linux.c`（通常 `memset(ptr, 0, length)`）
- **返回值**: VOID
- **异常路径**: 若 obj=NULL 则 os_zero_mem 产生 NULL 解引用

#### 链 3: `chip_get_max_nss` (L52-57)
- **入口**: `UCHAR chip_get_max_nss(struct _RTMP_ADAPTER *ad, UINT8 bandIdx)`
- **调用**: `MCS_NSS_CAP(ad)` → `&ad->mcs_nss` → `return nss_cap->max_nss`
- **bandIdx 参数未使用**
- **返回值**: UCHAR，直接返回结构体字段
- **异常路径**: `ad` 为 NULL 则产生 NULL 解引用
- **EXPORT_SYMBOL**: 在 `config_export.h:189` 有声明，但本文件无 `EXPORT_SYMBOL`

#### 链 4: `wlan_config_set_ch_band` (L65-83)
- **入口**: `VOID wlan_config_set_ch_band(struct wifi_dev *wdev, USHORT wmode)`
- **代码摘要**: 根据 wmode 计算 `ch_band`（CMD_CH_BAND_24G/5G/6G），写入 `cfg->phy_conf.ch_band`
- **调用外部函数**: `WMODE_CAP_6G(wmode)`, `WMODE_CAP_5G(wmode)`
- **NULL检查**: `cfg=(struct wlan_config*)wdev->wpf_cfg`，若 NULL 则 MTWF_DBG 并 return
- **返回值**: VOID，无错误返回
- **异常路径**: cfg=NULL → 打印错误并返回，不修改状态
- **静默错误**: 无（但有 MTWF_DBG ERROR 输出可查看）

#### 链 5: `wlan_config_set_ch_band_all` (L85-107)
- **入口**: `VOID wlan_config_set_ch_band_all(struct wpf_ctrl *ctrl, USHORT wmode)`
- **循环**: `for (i = 0; i < WDEV_NUM_MAX; i++)`
- **NULL检查**: 对每个 i 检查 cfg，若为 NULL 则**直接 return**（提前退出，剩余 wdev 未设置）
- **问题**: 一旦某个 wdev 的 conf 为 NULL，后续所有 wdev 都不会被设置，但前序已设置的不回滚
- **WDEV_NUM_MAX**: `include/rtmp_def.h:600` — 复合值（BEACON+WDS+STA+P2P+MESH+REPT+SERV+ATE+MONITOR）

> 以下 Set/Get 函数模式高度雷同，每类写一条代表链，不再重复。

#### 链 6(set 系列): `wlan_config_set_*` 通用模式
- **L109 `wlan_config_set_cen_ch_2`** / **L139 `wlan_config_set_ap_bw`** / **L151 `wlan_config_set_ap_cen`** / **L167 `wlan_config_set_ack_policy`** / **L201 `wlan_config_set_tx_stream`** / **L214 `wlan_config_set_rx_stream`** / **L227 `wlan_config_set_etxbf`** / **L240 `wlan_config_set_itxbf`** / **L254 `wlan_config_set_fixed_mcs`**
- **模式**: 取 `wdev->wpf_cfg` → 强转 `struct wlan_config *` → NULL 检查 → 赋值到 `cfg->phy_conf.*`
- **返回值**: VOID
- **潜在问题**: 所有函数都有 NULL 检查，但返回 VOID，调用方无法感知失败

#### 链 7(get 系列): `wlan_config_get_*` 通用模式
- **L269 `wlan_config_get_ch_band`** / **L281 `wlan_config_get_cen_ch_2`** / **L293 `wlan_config_get_ack_policy`** / **L305 `wlan_config_get_tx_stream`** / **L317 `wlan_config_get_rx_stream`** / **L330 `wlan_config_get_etxbf`** / **L342 `wlan_config_get_itxbf`** / **L355 `wlan_config_get_fixed_mcs`**
- **模式**: 取 `wdev->wpf_cfg` → 强转 → NULL 检查 → 返回 `cfg->phy_conf.*`
- **NULL路径返回值**: `return 0`（或 `return 0xff` for fixed_mcs → wait, actually it also returns 0）
- **问题**: 当 cfg=NULL 时返回 0，调用方无法区分"合法值0"和"错误"

#### 链 8(set `*_all` 系列): 批量设置模式
- **L121 `wlan_config_set_cen_ch_2_all`** / **L182 `wlan_config_set_ack_policy_all`**
- **模式**: `for (i = 0; i < WDEV_NUM_MAX; i++)` → 取 `ctrl->pf[i].conf` → 强转 → NULL 检查 → 赋值
- **提前退出问题**: 同链 5，一旦遇到 NULL 的 cfg，整个循环提前终止，后续 wdev 未设置

#### 链 9: `wlan_cofig_get_phy_caps` (L367-373) [注意：函数名拼写错误，"cofig" 应为 "config"]
- **入口**: `enum PHY_CAP wlan_cofig_get_phy_caps(struct wifi_dev *wdev)`
- **调用链**:
  1. `hc_get_hdev_ctrl(wdev)` → `hw_ctrl/hdev_ctrl.c:1621`
     - `ad = wdev->sys_handle; if (!ad) return ad; h_ctrl = ad->hdev_ctrl; return h_ctrl;`
     - **无 NULL 检查**: `wdev->sys_handle` 若为 NULL 则直接返回 NULL，然后传给 `hc_get_chip_cap`
  2. `hc_get_chip_cap(hdev_ctrl)` → `hdev_ctrl.c:1636`
     - `ctrl = hdev_ctrl; ad = hc_get_hdev_privdata(ctrl); ph_dev = ad->physical_dev; return &ph_dev->chip_cap;`
     - **隐含 NULL 解引用**: hdev_ctrl=NULL 时 ctrl=NULL，访问 `hc_get_hdev_privdata(ctrl)` 时 crash
  3. `chip_cap->phy_caps` → enum PHY_CAP
- **返回值**: `enum PHY_CAP`
- **异常路径**: 没有任何 NULL 保护。若 wdev/wdev->sys_handle/hdev_ctrl 任一为 NULL → 内核 panic
- **EXPORT_SYMBOL**: `hc_get_chip_cap` 有 `EXPORT_SYMBOL(hc_get_chip_cap)` (hdev_ctrl.c:1644)

---

## 文件 2: `fd.c` (186行)

### 概述

FILS Discovery（FD）帧构建逻辑。整体在 `#ifdef CONFIG_6G_SUPPORT` 内（L5-L185）。6GHz 频段使用的发现帧。

### 条件编译

| 宏 | 行号 | 说明 |
|---|---|---|
| `CONFIG_6G_SUPPORT` | 5-185 | 全文包在内部 |

### 调用链

#### 链 1: `add_fd_capability` (L7-52)
- **入口**: `static UCHAR *add_fd_capability(UCHAR *frm_buf, struct wifi_dev *wdev)`
- **内部调用**:
  - `wlan_operate_get_ht_bw(wdev)` → `include/common/mgmt/be_export.h:284` 声明，实现在 `protocol/be_phy.c` 或类似位置（边界）
  - `wlan_operate_get_vht_bw(wdev)` → 同上模式
  - `wlan_config_get_tx_stream(wdev)` → 当前文件 config_phy.c:305
  - `IS_MBSSID_IE_NEEDED(&bss->mbss_11v)` → `include/feature/mbss_11v/mbss_11v.h:79`
- **带宽映射**: ht_bw=BW_40 + vht_bw 分支 → `bss_op_width`（BW20/40/80/160/8080）
- **PHY Index**: `WMODE_CAP_AX → HE, WMODE_CAP_AC → VHT, WMODE_CAP_N → HT, WMODE_CAP(W, WMODE_B) → HR_DSSS, else → ERP_OFDM`
- **NSS**: 来自 `wlan_config_get_tx_stream` 的返回值
- **内存操作**: `NdisMoveMemory(pos, &fd_cap, sizeof(fd_cap))` → Linux 上 = `memmove`
- **返回值**: 指向数据末尾的 `UCHAR *pos`
- **异常路径**: 假设 `frm_buf` 有足够空间，无边界检查

#### 链 2: `add_fd_ssid_or_short_ssid` (L54-70)
- **入口**: `static UCHAR *add_fd_ssid_or_short_ssid(UCHAR *frm_buf, struct wifi_dev *wdev, UINT8 use_short_ssid)`
- **逻辑**: `use_short_ssid` 决定使用 `bss->ShortSSID`（4 字节）还是 `bss->Ssid`（变长，`bss->SsidLen` 长的字符串）
- **当前传入值**: `use_s_ssid = 0`（L110），所以此文件内永远只用长 SSID
- **内存操作**: `NdisMoveMemory(pos, ssid, ssid_len); pos += ssid_len;`
- **异常路径**: 无溢出保护

#### 链 3: `add_fd_ccfs1` (L72-77)
- **入口**: `static UCHAR *add_fd_ccfs1(UCHAR *frm_buf, struct wifi_dev *wdev)`
- **代码摘要**: 直接返回 `frm_buf`（**空函数**，未实现）
- **关键变量**: `wdev` 未使用

#### 链 4: `add_fd_prim_ch` (L79-88)
- **入口**: `static UCHAR *add_fd_prim_ch(UCHAR *frm_buf, struct wifi_dev *wdev)`
- **调用**: `wlan_operate_get_prim_ch(wdev)` → 声明在 `be_export.h`（边界）
- **内存操作**: 写 1 字节 primary channel

#### 链 5: `add_fd_op_class` (L90-101)
- **入口**: `static UCHAR *add_fd_op_class(UCHAR *frm_buf, struct wifi_dev *wdev)`
- **调用**: `get_regulatory_class(ad, prim_ch, wdev->PhyMode, wdev)` → `common/op_class.c`（边界）
  - `ad = (struct _RTMP_ADAPTER *)wdev->sys_handle`
- **内存操作**: 写 1 字节 operating class

#### 链 6: `add_fd_info_field` (L103-155)
- **入口**: `static ULONG add_fd_info_field(UCHAR *frm_buf, struct wifi_dev *wdev)`
- **局部变量**: `struct fils_discovery_info fd_disc_info = {0}` (L106)
- **帧控制字**(frm_ctrl):
  - 固定设置 `CAP_PRESENCE | PRIM_CH_PRESENCE`
  - SSID 长度掩码 `ssid_len & DOT11AI_FD_FRM_CTRL_SSID_LEN_MASK` → `bss->SsidLen - 1`
- **调用子函数**:
  - `add_fd_ssid_or_short_ssid(pos, wdev, 0)` — 写 SSID
  - `add_fd_capability(pos, wdev)` — 条件，依赖 frm_ctrl 的 CAP_PRESENCE
  - `add_fd_op_class(pos, wdev)` + `add_fd_prim_ch(pos, wdev)` — 条件，依赖 PRIM_CH_PRESENCE
  - `add_fd_ccfs1(pos, wdev)` — 条件，但 frm_ctrl 未设 CCFS1_PRESENCE 位，所以永不执行
- **内存操作**: `NdisMoveMemory(pos, &fd_disc_info, sizeof(fd_disc_info))` — 写 10 字节的 `fils_discovery_info` 结构
- **返回值**: `len = pos - frm_buf`

#### 链 7: `build_fils_discovery_action` (L157-183)
- **入口**: `ULONG build_fils_discovery_action(struct wifi_dev *wdev, UCHAR *frm_buf)`（非 static，外部可调用）
- **处理流程**:
  1. `ActHeaderInit(ad, &act_frm.Hdr, BROADCAST_ADDR, wdev->if_addr, wdev->bssid)` — 初始化 Action 帧头
     - `ActHeaderInit` → `include/rtmp.h:8639` 声明，实现在 `common/action.c`（边界）
     - `BROADCAST_ADDR` → 在 `include/mlme.h` 中定义，为 `"\xff\xff\xff\xff\xff\xff"`
  2. `act_frm.Category = CATEGORY_PUBLIC; act_frm.Action = ACTION_FILS_DISCOVERY;`
  3. `add_fd_info_field(pos, wdev)` — 写 FD 信息字段
  4. `bss_mngr_query_rnr_ie(wdev, frm_buf + frm_len)` — `include/bss_mngr.h` 声明，实现在 `common/bss_mngr/bss_mngr_main.c`（边界）
  5. `add_fils_tpe_ie(wdev, frm_buf, frm_len)` — `include/he.h` 声明（边界）
- **帧长度累加**: `frm_len` 初始为 `sizeof(act_frm)`，每次调用子函数后累加返回值
- **返回值**: `ULONG frm_len`（总帧长度）
- **异常路径**: 假设 `frm_buf` 空间充足，无边界检查
- **关键变量**: `FRAME_ACTION_HDR act_frm` → `include/mlme.h`（边界）

### FILS Discovery 能力宏来源

全部定义在 `include/protocol/dot11ai_fd.h`：
- `DOT11AI_FD_FRM_CTRL_*` (L7-16) — 帧控制位
- `DOT11AI_FD_CAP_SET_BSS_OP_CH_WIDTH` (L31) — 带宽编码
- `DOT11AI_FD_CAP_SET_MAX_NSS` (L33) — NSS 编码
- `DOT11AI_FD_CAP_SET_PHY_IDX` (L35) — PHY 索引编码
- `DOT11AI_FD_CAP_SET_MIN_RATE` (L37) — 最小速率编码
- `FD_CAP_BSS_OP_CH_BW20/40/80/160/8080` (L40-46) — 带宽枚举
- `FD_CAP_PHY_IDX_HR_DSSS/ERP_OFDM/HT/VHT/HE` (L48-54) — PHY 类型枚举

---

## 文件 3: `fpga.c` (34行)

### 概述

纯硬件控制函数 — FPGA 模式下 MAC 的 TX/RX 启停。34 行，**不是纯数据表**，包含一个完整的带 switch-case 的 IO 操作函数。

### 调用链

#### 链 1: `fpga_tr_stop` (L6-32)
- **入口**: `VOID fpga_tr_stop(RTMP_ADAPTER *pAd, UCHAR stop)`
- **代码摘要**:
  1. `RTMP_IO_READ32(pAd->hdev_ctrl, MAC_SYS_CTRL, &mac_val)` — 读 MAC 系统控制寄存器
  2. switch(stop):
     - `case 3`: 停 TX+RX → `mac_val &= (~0xc)`（清除 bit2[TX] 和 bit3[RX]）
     - `case 2`: 停 RX → `mac_val &= (~0x8)`（清除 bit3）
     - `case 1`: 停 TX → `mac_val &= (~0x4)`（清除 bit2）
     - `case 4` / `default`: 启用 TX+RX → `mac_val |= 0x0c`（置位 bit2+bit3）
  3. `RTMP_IO_WRITE32(pAd->hdev_ctrl, MAC_SYS_CTRL, mac_val)` — 写回
- **宏链**:
  - `RTMP_IO_READ32` → `include/mt_io.h:80` → `mac_io_read32(hdc, R, pV)`
  - `RTMP_IO_WRITE32` → `include/mt_io.h:81` → `mac_io_write32(hdc, R, V)`
  - `mac_io_read32/mac_io_write32` → 函数声明 `include/mt_io.h:43-44`，实现在 hif 层（边界）
- **MAC_SYS_CTRL**: 硬件寄存器地址，未在仓库源码中定义为宏/常量。
  - 只在 `fpga.c:10` 和 `fpga.c:31` 直接使用。
  - **边界标记**: 属于芯片 TR（技术参考手册）定义的寄存器地址，由 DTS 或 board 级文件提供，或通过编译时路径映射。不在本仓库内定义。
- **返回值**: VOID
- **异常路径**: 无。RTMP_IO_READ32/WRITE32 是 void 函数，假设硬件可访问。
- **关键变量**: `stop` 参数值域为 1-4，`default` 处理了意外值。

---

## 文件 4: `log_time.c` (201行)

### 概述

时间日志工具。提供 `log_time_begin/log_time_end/store_time_log_by_tag/print_time_log/dump_time_log/sae_dump_time_log/show_time_log_info`，是内核模块内的性能/事件计时基础设施。

### 全局变量

| 变量名 | 类型 | 行号 | 说明 |
|---|---|---|---|
| `all_tl[ALL_TL_SIZE]` | `static struct time_log[40]` | L6 | 通用时间日志环形缓冲 |
| `all_tl_idx` | `static UCHAR` | L7 | 缓冲写入索引 |
| `sae_tl[SAE_TL_SIZE]` | `static struct sae_time_log[6]` | L8 | SAE 专用时间日志 |
| `sae_tl_idx` | `static UCHAR` | L9 | SAE 缓冲索引 |

### 类型追溯

#### `struct time_log` → `include/log_time.h:17`
```
{ LINUX → (KERNEL >= 5.0 → struct timespec64 t; else struct timeval t;)
  ULONG time;        // 计时结果（usec 或 jiffies）
  RTMP_STRING *name; // 日志名称字符串指针
  UINT8 tag;         // 标签（MISC/SAE/CONNECTION）
  UINT8 unit;        // 单位（MS/US）
}
```

#### `struct sae_time_log` → `include/log_time.h:31`
```
{ struct time_log derive_pwe_time;
  struct time_log parse_commit_scalar_time;
  struct time_log parse_commit_element_time;
  struct time_log derive_commit_scalar_time;
  struct time_log derive_commit_element_time;
  struct time_log derive_k_time;
  struct time_log derive_pmk_time;
}  // 共 7 个 time_log 子字段
```

### 条件编译

| 宏/表达式 | 行号 | 说明 |
|---|---|---|
| `LINUX` | L2-4, L21-30, L40-57, L74-76, L115-117 | Linux 特有: #include <linux/time.h>、usec 级计时、jiffies_to_msecs |
| `KERNEL_VERSION(5,0,0) <= LINUX_VERSION_CODE` | L23, L27, L41, L45, L50, L54 | 区分 `ktime_get_real_ts64` (>=5.0) 和 `do_gettimeofday` (<5.0) |

### 调用链

#### 链 1: `log_time_begin` (L12-31)
- **入口**: `VOID log_time_begin(IN UINT8 unit, INOUT struct time_log *tl)`
- **代码摘要**:
  - `tl->unit = unit`
  - `LOG_TIME_UNIT_MS` → `NdisGetSystemUpTime(&tl->time)` → Linux: `RtmpOsGetSystemUpTime` → 使用 `jiffies`
  - `LOG_TIME_UNIT_US` (LINUX only):
    - KERNEL >= 5.0: `ktime_get_real_ts64(&tl->t)` — 写入 struct timespec64
    - KERNEL < 5.0: `do_gettimeofday(&tl->t)` — 写入 struct timeval
- **返回值**: VOID
- **异常路径**: 假设 `tl` 非 NULL
- **NdisGetSystemUpTime** → `include/os/rt_drv.h:236` → `RtmpOsGetSystemUpTime` → 实现在 `os/linux/rt_linux.c`（边界，通常调 `jiffies`）

#### 链 2: `log_time_end` (L33-79)
- **入口**: `VOID log_time_end(IN UINT8 tag, IN UCHAR *str, IN INT dbg_lvl, INOUT struct time_log *tl)`
- **代码摘要**:
  1. 根据 `tl->unit` 计算耗时差：
     - `LOG_TIME_UNIT_US` (LINUX):
       - KERNEL >= 5.0: `ktime_get_real_ts64(&t)` → `tl->time = (t.tv_sec - tl->t.tv_sec)*1e9 + t.tv_nsec - tl->t.tv_nsec)/1000`
       - KERNEL < 5.0: `do_gettimeofday(&t)` → `tl->time = (t.tv_sec - tl->t.tv_sec)*1e6 + t.tv_usec - tl->t.tv_usec`
     - `LOG_TIME_UNIT_MS`: `NdisGetSystemUpTime(&temp)` → `tl->time = temp - tl->time`（jiffies 差值）
  2. `tl->tag = tag; tl->name = str;`
  3. `NdisCopyMemory(&all_tl[all_tl_idx], tl, sizeof(struct time_log))` → 写入环形缓冲
  4. `all_tl_idx++; all_tl_idx %= ALL_TL_SIZE` → 索引自增+绕回
  5. 调试输出（条件 `dbg_lvl <= DebugLevel && dbg_lvl >= 0`）
- **NdisCopyMemory** → `include/os/rt_linux.h:511` → `memcpy`
- **DebugLevel** → `include/common/debug.h:399` → `extern int DebugLevel` (全局)
- **环形缓冲溢出**: 自动覆盖最旧记录（模运算）
- **返回值**: VOID
- **异常路径**: LINUX 未定义时 `LOG_TIME_UNIT_US` 分支无计时代码，`tl->time` 不变

#### 链 3: `store_time_log_by_tag` (L82-108)
- **入口**: `VOID store_time_log_by_tag(IN UINT8 tag, IN void *tl)`
- **switch(tag)**:
  - `LOG_TIME_SAE` → `tl_array = &sae_tl[*idx]`，`size = sizeof(struct sae_time_log)`，`array_size = SAE_TL_SIZE`
  - `default` → `tl_array = NULL`（跳过写入）
- **写入**: `NdisCopyMemory(tl_array, tl, size)` → 索引自增+绕回
- **返回值**: VOID
- **问题**: `tag` 只能为 `LOG_TIME_SAE`，其他值静默丢弃

#### 链 4: `print_time_log` (L110-120) [static]
- **入口**: `static VOID print_time_log(IN struct time_log *tl)`
- **代码摘要**: 使用 `MTWF_PRINT` 打印时间日志条目
  - `LOG_TIME_UNIT_MS` → 打印 jiffies + Linux 转 msec
  - `LOG_TIME_UNIT_US` → 打印 usec
- **MTWF_PRINT** → Linux: `printk` / `pr_cont`（`include/os/rt_linux.h:683-689`）

#### 链 5: `dump_time_log` (L124-146) [static]
- **入口**: `static VOID dump_time_log(IN UINT8 dump_cnt, IN UINT8 tag)`
- **逻辑**: 从 `all_tl_idx` 倒序遍历 `all_tl[]`，匹配 tag，最多 `dump_cnt` 条
- **边界处理**: `i == 0 → i = ALL_TL_SIZE; i--`（倒序环形缓冲的标准手法）
- **tag 过滤**: 当 `tag != LOG_TIME_MISC && all_tl[i].tag != tag` 时跳过
- **终止条件**: `j < bound && i != all_tl_idx`（避免无限循环）

#### 链 6: `sae_dump_time_log` (L148-171) [static]
- **入口**: `static VOID sae_dump_time_log(IN UINT8 dump_cnt)`
- **逻辑**: 从 `sae_tl_idx` 倒序遍历 `sae_tl[]`，打印每个 `sae_time_log` 的 7 个 time_log 子字段
- **边界处理**: 同链 5，但无 tag 过滤，永远打印全部子字段

#### 链 7: `show_time_log_info` (L173-200)
- **入口**: `INT show_time_log_info(IN struct _RTMP_ADAPTER *ad, IN RTMP_STRING *arg)`
- **参数解析**:
  - `fp = strsep(&arg, ":")` → 取 tag 字符串
  - `tag = os_str_toul(fp, 0, 10)` → 转十进制数字
  - `arg != NULL → dump_cnt = os_str_toul(arg, 0, 10)` → 转第二个数字
- **os_str_toul** → `include/common/mt_os_util.h:103` 声明，实现在 `os/linux/rt_linux.c:3213` → `simple_strtoul(str, &endptr, base)`
- **switch(tag)**:
  - `LOG_TIME_SAE` → `sae_dump_time_log(dump_cnt)`
  - `LOG_TIME_MISC` / `default` → `dump_time_log(dump_cnt, tag)`
- **返回值**: `return TRUE`（固定返回 1，从不返回失败）
- **异常路径**: `strsep` 操作 `arg` 指针，`arg` 初始为传入参数，被 `strsep` 修改。若原 `arg` 不可写可能出问题（但 ioctl 路径通常可写）

---

## 函数指针表

本代码组中没有直接的 ops/函数指针赋值。函数指针表属于外部调用的间接引用：

| 函数指针/回调 | 定义位置 | 赋值位置（追踪） |
|---|---|---|
| 本组文件无直接 ops 表 | — | — |
| 但 `config_phy.c` 中的 set/get 函数被 `config_export.h` 导出，可能被装入 `wlan_config` 的 ops 分包 | 边界推测 | 需追溯 `be_export.h` / `config_internal.h` |
| `show_time_log_info` 被调试接口调用 | 边界推测 | 通常挂到 debugfs/proc 的 iwpriv 处理表 |

---

## 未检查返回值表

| 函数 | 行号 | 调用 | 返回值类型 | 状态 |
|---|---|---|---|---|
| `wlan_config_get_phy_caps` | L369-370 | `hc_get_hdev_ctrl`, `hc_get_chip_cap` | `VOID*`, `struct*` | **未检查**。可能返回 NULL，后续直接解引用 |
| `wlan_config_set_ch_band_all` | L97-106 | 循环内 cfg NULL 检查后 return | — | 提前退出但无返回值通知调用方 |
| `show_time_log_info` | L180 | `strsep` | `char*` | 检查了 fp != NULL |
| `show_time_log_info` | L183 | `os_str_toul` | LONG | 未检查转换成功性 |

---

## 静默错误表

| 位置 | 问题 | 影响 |
|---|---|---|
| `config_phy.c` get 系列 (L269-365) | cfg=NULL 时返回 0，与合法值 0 无法区分 | 调用方可能误用默认值 |
| `config_phy.c` set `*_all` 系列 | 中途退出不通知，部分 wdev 已设、部分未设 | 状态不一致 |
| `fd.c:add_fd_ccfs1` | 空函数，永远不写入数据 | CCFS1 字段永久缺失（但 frm_ctrl 也未置位 CCFS1_PRESENCE，所以暂不影响） |
| `fd.c:build_fils_discovery_action` | 无缓冲区溢出保护 | 帧构建假设 buffer 够大 |
| `log_time.c:store_time_log_by_tag` | default 分支静默丢弃 | 非 SAE tag 无错误提示 |
| `fpga.c` | VOID 函数，硬件写操作无成功/失败检查 | 写失败无法感知 |

---

## 调用链条数总汇

| 文件 | 内部链 | 外部调用链 | 边界标记 |
|---|---|---|---|
| `config_phy.c` | 9 条 | `os_zero_mem`, `hc_get_hdev_ctrl`, `hc_get_chip_cap` | `hc_get_chip_cap` 有 EXPORT_SYMBOL |
| `fd.c` | 7 条 | `wlan_operate_get_ht_bw/vht_bw/prim_ch`, `wlan_config_get_tx_stream`, `get_regulatory_class`, `ActHeaderInit`, `bss_mngr_query_rnr_ie`, `add_fils_tpe_ie` | 全部函数声明在 include 头文件，实现在其他编译单元 |
| `fpga.c` | 1 条 | `mac_io_read32`, `mac_io_write32` | `MAC_SYS_CTRL` 为硬件寄存器地址，不在仓库内定义 |
| `log_time.c` | 7 条 | `NdisGetSystemUpTime`, `ktime_get_real_ts64`, `do_gettimeofday`, `NdisCopyMemory`, `strsep`, `os_str_toul`, `jiffies_to_msecs` | Kernel API 边界 (`ktime_get_real_ts64`)，OS 抽象层边界 (`Ndis*`) |

**合计: 24 条调用链**

---

## 涉及文件

### 本组（4 文件）
1. `common/config_phy.c`
2. `common/fd.c`
3. `common/fpga.c`
4. `common/log_time.c`

### 同仓库内被追溯的头文件（12 文件）
5. `include/common/config_export.h` — struct phy_cfg, wpf_ctrl, wpf_data, 函数声明
6. `include/common/mgmt/be_internal.h` — struct wlan_config, struct wlan_operate
7. `include/hw_ctrl/cmm_chip.h` — struct _RTMP_CHIP_CAP, struct mcs_nss_caps, RTMP_CHIP_OP, PHY_CAP enum
8. `include/hdev_ctrl.h` — hc_get_hdev_ctrl, hc_get_chip_cap 声明
9. `include/mt_io.h` — RTMP_IO_READ32/WRITE32 宏 → mac_io_read32/write32
10. `include/log_time.h` — ALL_TL_SIZE=40, SAE_TL_SIZE=6, struct time_log, struct sae_time_log, enum
11. `include/protocol/dot11ai_fd.h` — FILS Discovery 帧常量/宏
12. `include/common/debug.h` — MTWF_DBG, MTWF_PRINT, DebugLevel, CATCFG_DBGLOG, DBG_LVL_*
13. `include/common/mt_os_util.h` — os_zero_mem, os_str_toul 声明
14. `include/rtmp_def.h` — WDEV_NUM_MAX, WMM_NUM_OF_AC, WMODE_CAP_* 宏
15. `include/rtmp.h` — MCS_NSS_CAP 宏, ActHeaderInit 声明
16. `include/feature/txbf/mt_txbf.h` — enum ENUM_SUBF_CAP_T { SUBF_OFF=0, ... }

### 被追溯的同仓库源文件（1 文件）
17. `hw_ctrl/hdev_ctrl.c` — hc_get_hdev_ctrl, hc_get_chip_cap（含 EXPORT_SYMBOL）

### 边界（仓库外/外部 API）
- `mac_io_read32/mac_io_write32` — HIF 层实现，在 `hif/` 或 `os/linux/`
- `ActHeaderInit` — 实现在 `common/action.c`
- `wlan_operate_get_ht_bw/vht_bw/prim_ch` — 实现在 `protocol/` 相关文件
- `get_regulatory_class` — 实现在 `common/op_class.c`
- `bss_mngr_query_rnr_ie` — 实现在 `common/bss_mngr/bss_mngr_main.c`
- `add_fils_tpe_ie` — 实现在 `protocol/ax/mgmt_he.c`
- `ktime_get_real_ts64` / `do_gettimeofday` / `jiffies_to_msecs` — Linux Kernel API
- `simple_strtoul` (os_str_toul) — Kernel lib function
- `MAC_SYS_CTRL` — 硬件寄存器地址，在芯片 TRM 中定义

---

## 关键发现

1. **config_phy.c 的 `wlan_cofig_get_phy_caps`（L367）存在 NULL 指针风险**：`hc_get_hdev_ctrl` 返回 NULL 时不检查，直接传给 `hc_get_chip_cap` 导致解引用 panic。

2. **`*_all` 批量设置函数存在"部分更新"语义**：循环中遇到 NULL cfg 就提前 return，前序已设置的值不回滚，导致状态不一致。

3. **`add_fd_ccfs1` 为空函数**：FILS Discovery 的 CCFS1 字段未实现，但帧控制字也未声明 CCFS1_PRESENCE 位，所以功能上未被触发。

4. **`fpga.c` 是最纯粹的硬件接触层**：只有 34 行，直接操作 MAC_SYS_CTRL 寄存器的 bit2/bit3。switch-case 的 default 分支"case 4"用于恢复 TX+RX。

5. **`log_time.c` 使用环形缓冲但无锁保护**：`all_tl` 和 `sae_tl` 是 static 全局变量，在 SMP 系统上多线程调用 `log_time_end` 可能导致数据竞争。

6. **时基精度取决于内核版本**：KERNEL >= 5.0 使用 `ktime_get_real_ts64`（ns 级）÷1000 → usec；<5.0 使用 `do_gettimeofday`（us 级）

7. **所有 set 函数都是 `VOID` 返回**：调用方无法知道操作是否成功（虽然 NULL 检查已做，静默失败）
