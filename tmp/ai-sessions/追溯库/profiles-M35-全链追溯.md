# profiles-M35 全链追溯：`sta_profile.c`

**文件路径**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/profiles/sta_profile.c`（367 行）  
**追溯日期**：2026-07-11  
**代码性质**：MediaTek SDK，2002 Ralink NDIS 架构（WiFi 7 / EHT）

---

## 1. 全文件逐行通读

### 1.1 文件结构概览

| 行区间 | 内容 | 属性 |
|--------|------|------|
| 1-12 | MediaTek 版权声明（保密/专有） | 固定头部 |
| 13-22 | 模块描述注释块（空） | 占位 |
| 23 | `#include "rt_config.h"` | 唯一包含头文件 |
| 24-25 | `#ifndef CONFIG_PROFILE_OFF` | 编译门（profile 功能开关） |
| 26-27 | `#ifdef CONFIG_STA_SUPPORT` | STA 模式门 |
| 28 | `#ifdef DOT11_EHT_BE` | EHT（WiFi 7）特性门 |
| 29-361 | `read_sta_eht_config_from_file()` | **唯一函数** |
| 362-367 | 关闭三层的 `#endif` + 文件尾 |

### 1.2 函数签名

```c
void read_sta_eht_config_from_file(
    IN PRTMP_ADAPTER pAd,
    IN char *tmpbuf,
    IN char *pBuffer)
```

### 1.3 逐段逻辑（1-367 行）

#### 第 29-38 行：函数入口 + 局部变量声明

```c
void read_sta_eht_config_from_file(
    IN PRTMP_ADAPTER pAd,
    IN char *tmpbuf,
    IN char *pBuffer)
{
    char *macptr;
    UINT32 idx;
    long value;
    struct wifi_dev *wdev = NULL;
    UINT8 band_idx = hc_get_hw_band_idx(pAd);
```

- `band_idx` 通过 `hc_get_hw_band_idx` 宏从 `pAd->band_idx` 获取硬件射频序号
- `wdev` 初始化为 NULL，后续在循环中赋值

#### 第 40-60 行：读取 `EHT_StaNsepPriAccess`

```c
if (RTMPGetKeyParameter("EHT_StaNsepPriAccess", tmpbuf,
        MAX_PARAMETER_LEN, pBuffer, TRUE)) {
    for (idx = 0, macptr = rstrtok(tmpbuf, ";");
        (macptr && idx < pAd->MaxMSTANum);
        macptr = rstrtok(NULL, ";"), idx++) {
        wdev = &pAd->StaCfg[idx].wdev;
        if (kstrtol(macptr, 10, &value))
            MTWF_PRINT(...);
        else {
            MTWF_PRINT("Line.%d - Band%d(STA%d) ==> ...");
            wlan_config_set_nsep_priority_access(wdev, (u8)value);
        }
    }
}
```

**模式**：以上述 `if-RTMPGetKeyParameter → for-rstrtok → per-STA → kstrtol → wlan_config_set_*` 的结构重复 19 次。每个参数块对应一个 EHT 配置项。

#### 配置项完整列表

| 行区间 | Key 名称 | Setter 函数 | 参数类型 | 功能说明 |
|--------|----------|-------------|----------|----------|
| 40-60 | `EHT_StaNsepPriAccess` | `wlan_config_set_nsep_priority_access` | u8 | NSEP 优先接入使能 |
| 61-81 | `EHT_StaOmCtrl` | `wlan_config_set_eht_om_ctrl` | u8 | EHT OM 控制使能 |
| 82-102 | `EHT_StaTxopSharing` | `wlan_config_set_eht_txop_sharing_trigger` | u8 | TXOP 共享触发使能 |
| 103-123 | `EHT_StaRestrictedTwt` | `wlan_config_set_eht_restricted_twt` | u8 | 受限 TWT 支持 |
| 124-144 | `EHT_StaScsTraffic` | `wlan_config_set_eht_scs_traffic` | u8 | SCS 流量支持 |
| 145-165 | `EHT_StaEmlsr_mr` | `wlan_config_set_emlsr_mr` | u8 | EMLSR/EMLMR 模式（0=不支持, 1=EMLSR, 2=EMLMR） |
| 166-186 | `EHT_StaEmlsr_padding_delay` | `wlan_config_set_emlsr_padding` | u8 | EMLSR padding 延迟 |
| 187-207 | `EHT_StaEmlsr_trans_delay` | `wlan_config_set_emlsr_trans_delay` | u8 | EMLSR 转换延迟 |
| 208-228 | `EHT_StaEmlsr_bitmap` | `wlan_config_set_emlsr_bitmap` | **u16** | EMLSR 链路位图 |
| 229-249 | `EHT_StaLinkAntNum` | `wlan_config_set_emlsr_antnum` | u8 | EMLSR 链路天线数 |
| 251-271 | `EHT_StaNstr_bitmap` | `wlan_config_set_nstr_bitmap` | u8 | NSTR 位图 |
| 272-292 | `EHT_StaBw` | `wlan_config_set_eht_bw` | u8 | EHT 带宽（含有效性校验：320MHz 仅支持 6G） |
| 293-313 | `EHT_StaTxNss` | `wlan_config_set_eht_tx_nss` | u8 | EHT 发射空间流数 |
| 314-334 | `EHT_StaRxNss` | `wlan_config_set_eht_rx_nss` | u8 | EHT 接收空间流数 |

#### 第 336-359 行：`ApcliMloDisable`（特殊项）

```c
if (RTMPGetKeyParameter("ApcliMloDisable", tmpbuf, 32, pBuffer, FALSE)) {
    for (idx = 0, macptr = rstrtok(tmpbuf, ";");
        (macptr && idx < pAd->MaxMSTANum);
        macptr = rstrtok(NULL, ";"), idx++) {
        wdev = &pAd->StaCfg[idx].wdev;
        if (kstrtol(macptr, 10, &value))
            MTWF_PRINT(...);
        else {
            if (wdev) {
                wdev->apcli_mlo_diable = value;
#if defined(CONFIG_MAP_SUPPORT) && defined(MTK_HOSTAPD_SUPPORT)
                pAd->map_apcli_mlo_disable = value;
#endif
            }
        }
    }
}
```

**差异**：
- `bTrimSpace = FALSE`（其他项均为 TRUE）
- `destsize = 32`（其他项为 `MAX_PARAMETER_LEN`）
- `bTrimSpace = FALSE` 意味着保留值前后的空格不修剪
- **不通过 `wlan_config_set_*`**，而是直接写入 `wdev->apcli_mlo_diable`
- MAP 场景下同步到 `pAd->map_apcli_mlo_disable`

---

## 2. 中间报告（第 100 行 / 第 200 行 / 第 300 行节点）

| 节点 | 读取进度 | 代码内容 |
|------|----------|----------|
| **100 行** | 27% | 完成 `EHT_StaTxopSharing` 写入 |
| **200 行** | 54% | 正在处理 `EHT_StaEmlsr_trans_delay` |
| **300 行** | 82% | 正在处理 `EHT_StaTxNss` |
| **367 行** | 100% | 完成 `ApcliMloDisable`，函数结束 |

---

## 3. 被调函数追溯

### 3.1 `hc_get_hw_band_idx`（行 38）

**定义位置**：`include/hdev_ctrl.h:180`

```c
#define hc_get_hw_band_idx(_pAd) (((RTMP_ADAPTER *)_pAd)->band_idx)
```

**性质**：内联宏，直接读取 `pAd->band_idx`（硬件射频band序号）。无额外开销。

---

### 3.2 `RTMPGetKeyParameter`（多处调用）

**声明**：`include/mt_profile.h:30-35`  
**实现**：`profiles/cmm_profile.c:79-155`

```c
INT RTMPGetKeyParameter(
    IN RTMP_STRING *key,      // 要查找的 key 名称
    OUT RTMP_STRING *dest,    // 输出缓冲区
    IN INT destsize,          // 输出缓冲区大小
    IN RTMP_STRING *buffer,   // 配置文件的完整文本 buffer
    IN BOOLEAN bTrimSpace)    // 是否修剪值前后的空格/TAB
```

**实现要点**：
1. 分配 `MAX_PARAMETER_BUFFER_SIZE * 2` 临时内存
2. 调用 `RTMPFindSection(buffer)` 定位配置区域（跳过 section header）
3. 构建 `\n<key>=` 搜索串，用 `rtstrstr` 查找匹配行
4. 从 `=` 之后提取值，按 `bTrimSpace` 决定是否跳过空格/TAB
5. 拷贝到 `dest`，释放临时内存
6. 返回 TRUE（找到）或 FALSE（未找到）

**核心行为**：从 INI 风格文本中按 key 名提取 value。

---

### 3.3 `rstrtok`（多处调用）

**声明**：`include/rtmp.h:11403`  
**实现**：`os/linux/mt_data.c:162-186`

```c
RTMP_STRING *__rstrtok;  // 静态保留指针（线程不安全）
RTMP_STRING *rstrtok(RTMP_STRING *s, const RTMP_STRING *ct)
```

**实现要点**：
1. 首次调用 `s != NULL` 时初始化，后续调用传 NULL 用静态指针续扫
2. 用 `strspn` 跳过前导分隔符
3. 用 `strpbrk` 找下一个分隔符，替换为 `\0` 截断
4. 返回当前 token 指针
5. **线程不安全**（全局 `__rstrtok`），但在 OpenWrt 单线程配置文件加载场景下可行

**语义**：类似 `strtok` 的可重入版（但内部仍用全局变量）。

---

### 3.4 `kstrtol`（多处调用）

**来源**：Linux 内核标准函数  
**签名**：`int kstrtol(const char *s, unsigned int base, long *res)`  
**作用**：将字符串转换为 long 整数，base=10 表示十进制。返回 0 成功，非 0 失败。

---

### 3.5 `MTWF_PRINT`（多处调用）

**性质**：调试打印宏，输出格式化的日志信息，用于记录配置读取过程。此文件中用于打印：
- 错误时：`"Line.%d - Band%d(STA%d): error input(=%s)\n"`
- 成功时：`"Line.%d - Band%d(STA%d) ==> "`（后接 setter 内部打印）

---

### 3.6 `wlan_config_set_*` 系列函数

#### 3.6.1 声明位置

所有 SET 函数声明在 `include/protocol/config_eht.h:80-176`

#### 3.6.2 实现位置

所有 SET 函数实现在 `protocol/be/config_eht.c:58-578`

#### 3.6.3 通用实现模式

```c
void wlan_config_set_xxxx(struct wifi_dev *wdev, u8 value)
{
    struct wlan_config *cfg = (struct wlan_config *)wdev->wpf_cfg;
    if (!cfg) {
        MTWF_PRINT("%s: cfg NULL\n", __func__);
        return;
    }
    cfg->eht_conf.xxxx = value;  // 直接赋值
    MTWF_PRINT("%s: cfg xxxx = %d\n", __func__, cfg->eht_conf.xxxx);
}
```

**数据路径**：`wdev->wpf_cfg` → `struct wlan_config` → `struct eht_cfg`

#### 3.6.4 各 Setter 具体行为

| 函数 | 写入字段 | 特殊逻辑 |
|------|----------|----------|
| `wlan_config_set_nsep_priority_access` | `cfg->eht_conf.nsep_priority_access_enable` | 无 |
| `wlan_config_set_eht_om_ctrl` | `cfg->eht_conf.eht_om_ctrl_enable` | 无 |
| `wlan_config_set_eht_txop_sharing_trigger` | `cfg->eht_conf.txop_sharing_trigger_enable` | 无 |
| `wlan_config_set_eht_restricted_twt` | `cfg->eht_conf.restricted_twt_support` | 无 |
| `wlan_config_set_eht_scs_traffic` | `cfg->eht_conf.scs_traffic_support` | 无 |
| `wlan_config_set_emlsr_mr` | `cfg->eht_conf.emlsr_mr` | 无 |
| `wlan_config_set_emlsr_padding` | `cfg->eht_conf.emlsr_padding` | 无 |
| `wlan_config_set_emlsr_trans_delay` | `cfg->eht_conf.emlsr_trans_delay` | 无 |
| `wlan_config_set_emlsr_bitmap` | `cfg->eht_conf.emlsr_bitmap` | 参数为 **u16** |
| `wlan_config_set_emlsr_antnum` | `cfg->eht_conf.emlsr_antnum` | 无 |
| `wlan_config_set_nstr_bitmap` | `cfg->eht_conf.nstr_bitmap` | 无 |
| `wlan_config_set_eht_bw` | `cfg->eht_conf.bw` | **带宽校验**：>EHT_BW_MAX 则归为 EHT_BW_2040；320MHz 仅在 6G 模式下允许，否则降为 160MHz |
| `wlan_config_set_eht_tx_nss` | `cfg->eht_conf.tx_nss` | 无 |
| `wlan_config_set_eht_rx_nss` | `cfg->eht_conf.rx_nss` | 无 |

---

### 3.7 关键数据结构

#### `struct eht_cfg`（`include/protocol/config_eht.h:17-77`）

```c
struct eht_cfg {
    u8  nsep_priority_access_enable;   // NSEP 优先接入
    u8  eht_om_ctrl_enable;            // EHT OM 控制
    u8  txop_sharing_trigger_enable;   // TXOP 共享触发
    u8  restricted_twt_support;        // 受限 TWT
    u8  scs_traffic_support;           // SCS 流量
    u8  bw;                            // 带宽（0=20, 1=40, 2=80, 3=160, 4=320）
    u8  tx_nss;                        // 发射空间流数
    u8  rx_nss;                        // 接收空间流数
    u8  max_mcs;                       // 最大 MCS
    u8  emlsr_mr;                      // EMLSR/EMLMR 模式
    u8  eml_omn_enable;                // EML OMN 使能
    u8  emlsr_padding;                 // EMLSR padding
    u8  emlsr_trans_delay;             // EMLSR 转换延迟
    u8  nstr_bitmap;                   // NSTR 位图
    u16 emlsr_bitmap;                  // EMLSR 链路位图
    u8  dscb_enable;
    u8  csa_dscb_enable;
    u16 dis_subch_bitmap;
    u16 csa_dis_subch_bitmap;
    u8  emlmr_delay;
    u8  trans_to;
    u8  emlsr_antnum;                  // EMLSR 链路天线数
    u8  med_sync_pres;
    u8  med_sync_dur;
    u8  med_sync_ofdm_ed_thr;
    u8  med_sync_max_txop;
    u8  mcs14_disable;
    u8  mcs15_in_mru_disable;
    u8  extra_eht_ltf_disable;
    u8  eht_cmm_nominal_pad;
    u8  t2lm_nego_support;
};
```

#### `struct wlan_config`（`include/common/mgmt/be_internal.h:29-37`）

```c
struct wlan_config {
    struct phy_cfg phy_conf;
    struct ht_cfg  ht_conf;
    struct vht_cfg vht_conf;
    struct he_cfg  he_conf;
#ifdef DOT11_EHT_BE
    struct eht_cfg eht_conf;    // ← 本追溯目标
#endif
};
```

#### `struct wifi_dev` 中的相关字段（`include/rtmp.h`）

```c
struct wifi_dev {
    // ...
    void *wpf_cfg;              // 行 2675：指向 wlan_config 的 void 指针
    void *wpf_op;
    // ...
#ifdef DOT11_EHT_BE
    UCHAR apcli_mlo_diable;     // 行 2803：APCLI MLO 禁用标志
#endif
};
```

---

### 3.8 带宽枚举（`include/eht.h:156-162`）

```c
enum {
    EHT_BW_20,      // 0
    EHT_BW_2040,    // 1
    EHT_BW_80,      // 2
    EHT_BW_160,     // 3
    EHT_BW_320,     // 4
    EHT_BW_MAX      // 5
};
```

默认初始化 `eht_cfg_init()` 中 `bw = EHT_BW_80`。

---

## 4. 调用链全景

```
load_physical_device_profile()              ← cmm_profile.c:9271
  └─ rtmp_read_physical_device_parms()      ← cmm_profile.c:8764
       └─ RTMPSetProfileParameters()        ← cmm_profile.c:5039
            └─ read_sta_eht_config_from_file()  ← sta_profile.c:29 ★本文件
                 ├─ hc_get_hw_band_idx()    ← hdev_ctrl.h:180 [宏]
                 ├─ RTMPGetKeyParameter()   ← cmm_profile.c:79
                 │    ├─ RTMPFindSection()
                 │    └─ rtstrstr()
                 ├─ rstrtok()               ← mt_data.c:163
                 ├─ kstrtol()               ← Linux 内核
                 └─ wlan_config_set_*()      ← config_eht.c
                      └─ wdev->wpf_cfg→eht_conf.xxx = value
```

### 调用时机

`load_physical_device_profile()` 在驱动初始化阶段被调用，读取 `mt7981_<chip>_<board>.dat` 或类似路径的配置文件，解析其 INI 格式内容，将 `[Default]` 或 `[STA]` 等 section 中的 key=value 逐条写入对应配置结构体。

---

## 5. 数据流

```
配置文件 (INI 格式)
    │
    ▼
pBuffer (完整文本内存)
    │
    ▼ RTMPGetKeyParameter("EHT_StaXxx", tmpbuf, ..., pBuffer, TRUE)
    │   在 pBuffer 中定位 key，提取 = 后面的值到 tmpbuf
    │
    ▼
tmpbuf (字符串值，可能包含 "; 分隔的多值")
    │
    ▼ rstrtok(tmpbuf, ";") 循环
    │   按 ; 切分，每轮得到一个 STA 的值
    │
    ▼ kstrtol(token, 10, &value)
    │   字符串 → long 整数转换
    │
    ▼ wlan_config_set_eht_xxx(wdev, (u8)value)
    │
    ▼ cfg = (struct wlan_config *)wdev->wpf_cfg
    │   cfg->eht_conf.xxx = value
    │
    ▼ (后续协议栈读取 cfg->eht_conf.xxx 用于 EHT 能力通告)
```

特殊路径（`ApcliMloDisable`）：
```
pBuffer → RTMPGetKeyParameter → rstrtok → kstrtol
    → wdev->apcli_mlo_diable = value
    → pAd->map_apcli_mlo_disable = value (MAP 场景)
```

---

## 6. 编译条件

| 宏 | 作用 | 控制 |
|----|------|------|
| `CONFIG_PROFILE_OFF` | 关闭整个 profile 读取机制 | 第 24、366 行 |
| `CONFIG_STA_SUPPORT` | 启用 STA 模式支持 | 第 27、364 行 |
| `DOT11_EHT_BE` | 启用 EHT（WiFi 7）特性 | 第 28、363 行 |
| `CONFIG_MAP_SUPPORT` | EasyMesh/MAP 支持 | 第 351 行 |
| `MTK_HOSTAPD_SUPPORT` | 与 hostapd 的接口支持 | 第 351 行 |

---

## 7. 代码特点与风险点

1. **线程不安全的 `rstrtok`**：使用全局静态指针 `__rstrtok`，不支持重入。当前仅在单线程配置加载路径使用，安全。
2. **无越界检查的索引**：`idx < pAd->MaxMSTANum` 限制循环范围，但若 `pAd->StaCfg` 数组实际长度小于 `MaxMSTANum` 则会越界。
3. **`wdev` 空指针检查不一致**：'ApcliMloDisable' 段对 `wdev` 判空（第 349 行），其余 14 个 EHT 配置段**未**判空直接 `&pAd->StaCfg[idx].wdev`。
4. **`kstrtol` 无 base 校验**：统一使用 base=10，若配置文件中出现 `0x` 前缀将解析错误。
5. **带宽降级静默**：`wlan_config_set_eht_bw` 在 320MHz 非 6G 场景下降为 160MHz，仅在 `MTWF_DBG` 级别记录。
6. **`ApcliMloDisable` 的特殊行为**：
   - `bTrimSpace=FALSE`，值前后的空格不会被修剪
   - 不使用 `wlan_config_set_*` 体系，直接操作 `wdev` 原始字段
   - 同步到 `pAd` 级别的 MAP 兼容字段

---

## 8. 汇总表

| 项目 | 数值 |
|------|------|
| **文件总行数** | 367 |
| **函数数量** | 1（`read_sta_eht_config_from_file`） |
| **配置文件键值对数量** | 15 个 EHT 参数 + 1 个 MLO 控制参数 |
| **被调函数数量** | 6 类（`hc_get_hw_band_idx`, `RTMPGetKeyParameter`, `rstrtok`, `kstrtol`, `MTWF_PRINT`, `wlan_config_set_*`） |
| **Set 函数具体数量** | 14 个在 `config_eht.c` |
| **涉及头文件** | `rt_config.h`（间接包含全部） |
| **数据结构层级** | `pAd → StaCfg[].wdev → wpf_cfg → wlan_config → eht_cfg` |
| **上一级调用** | `RTMPSetProfileParameters()` in `cmm_profile.c:5039` |
| **入口调用** | `load_physical_device_profile()` in `cmm_profile.c:9271` |
| **线程安全** | 非（`rstrtok` 全局静态指针） |
| **空指针防御** | 不一致（Set 函数内部有，`ApcliMloDisable` 有，其他 EHT 项无） |
