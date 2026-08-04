# ATE 测试模式 — MAC 层三文件追溯

> 追溯日期：2026-07-11
> 文件路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ate/mt_mac/`
> 文件列表：
> 1. `mt_testmode_bmac.c`（426行）— Base MAC（底层MAC）
> 2. `mt_testmode_dmac.c`（302行）— Data-path MAC（数据路径MAC，旧芯片）
> 3. `mt_testmode_fmac.c`（342行）— Full MAC（全功能MAC，新芯片）

---

## 1. 概述

这三个文件是 MediaTek Wi-Fi 7 驱动 ATE（生产测试/校准）子系统中 **MAC 层控制寄存器** 的备份/恢复/配置模块。ATE 模式下 Wi-Fi 芯片不按正常协议栈运行，需要修改大量硬件寄存器——关闭保护帧、固定退避参数、调整帧间隔等——退出测试模式时再恢复。

三个文件实现同一套接口函数，各针对不同芯片代系：

| 前缀 | 文件 | 目标芯片 | 复杂度 |
|---|---|---|---|
| `mtb_ate_*` | bmac | **Bellwether (MT798x)** | 最高，3频段+DBDC+MLO |
| `mtd_ate_*` | dmac | **MT7615/MT7622/MT7663/MT7626** | 中等，旧芯片WMM控制 |
| `mtf_ate_*` | fmac | **MT7915/MT7986/MT7916/MT7981/Bellwether/MT7990/MT7992/MT7993** | 高，新芯片TCR2等 |

---

## 2. 公共函数接口

三个文件都实现了以下 6 个函数（签名略有差异）：

| 函数 | 作用 |
|---|---|
| `*_ipg_cr_restore()` | 恢复 IPG（帧间隔）相关控制寄存器 |
| `*_mac_cr_restore()` | 全面恢复 MAC 层控制寄存器（退出测试模式） |
| `*_mac_cr_backup_and_set()` | 备份并设置 MAC 寄存器为测试模式所需值 |
| `*_ampdu_ba_limit()` | 设置 A-MPDU 聚合 BA 限制值 |
| `*_set_sta_pause_cr()` | 设置 STA 暂停控制寄存器 |
| `*_set_ifs_cr()` | 根据 slot_time/sifs_time 计算并设置 IFS 时序寄存器 |

---

## 3. 文件详析

### 3.1 `mt_testmode_bmac.c` — Base MAC（426行）

**目标芯片判定**：`IS_BELLWETHER(ad)`— 即 MT798x 系列（MT7981/7986/7988等）。

**频段覆盖**：支持 BAND0 / BAND1 / BAND2（三频段），通过 `TESTMODE_BAND0/1/2` 枚举区分。

**核心操作**：

#### `mtb_ate_ipg_cr_restore()`（22-57行）
- 单频段恢复：按 band_idx 选择 BN0 / BN1 / `IP1_BN0`（第二个 die 的 band0）
- 恢复的寄存器：
  - `AGG_TOP_ATCR1/ATCR3` — AGG 时序控制
  - `TMAC_TOP_TRCR0` — TX/RX 时序控制
  - `TMAC_TOP_ICR0` — IFS 控制（SIFS/SLOT时间）
  - `ARB_TOP_DRNGR0/DRNGR1` — 退避随机数固定

#### `mtb_ate_mac_cr_restore()`（59-142行）
- 仅 `IS_BELLWETHER` 时执行
- Band0 恢复：数据帧保护（PCR0/PCR1）、BA相关（AWSCR0-3）、HW BAR（MRCR）、TCR/TFCR0、IPG、IFS、退避随机数
- **MLO 禁用恢复**：`WF_MLO_TOP_SCR0_ADDR`
- DBDC_MODE 下额外恢复 Band1 对应的相同寄存器
- 固定恢复 Band2（`IP1_BN0_*`）寄存器——不论 DBDC 与否

#### `mtb_ate_mac_cr_backup_and_set()`（144-312行）
这是三个文件中最长的函数（169行）。

**Band0 修改内容**：
1. **数据帧保护关闭**：PCR0 清除所有保护模式 mask（MM/GF/ERP/VHT/BW20/40/80/160），使能 PTA 窗口内保护禁用
2. **RTS 阈值设最大**：PCR1 填入 RTS 包数和长度 mask 最大值，避免测试模式下发 RTS
3. **BA 寄存器备份**（AWSCR0-3）：仅备份不修改值
4. **HW BAR 特征关闭**：MRCR 清 BAR_TX_CNT_LIMIT、LAST_RTS_AS_CTS_EN、RTS_FAIL_CNT_LIMIT，设 RTS 失败计数限制为 1
5. **TFCR0 备份**（写 0 被注释掉）
6. **TCR0 修改**：清除 TBTT_TX_STOP_CONTROL（TBTT 时不停发）
7. **IPG/IFS/退避寄存器备份**
8. **MLO 禁用**：`WF_MLO_TOP_SCR0` 清除 LINK0/1/2_MLO_EN、EMLSR_USR_RMV_EN、EMLSR_VLD_CHK_EN——测试模式下默认关闭 MLO

**Band1（DBDC）+ Band2 的修改与 Band0 完全相同模式**，只是寄存器地址偏移。

#### `mtb_ate_ampdu_ba_limit()`（321-369行）
- 参数：`wmm_idx`(0-3) + `agg_limit` + `band_idx`
- 通过 `MAC_CR_PERBAND_OFFSET(band_idx)` 计算频段偏移
- 对 AALCR0-7 写入聚合限制值（AC30/AC31 各占 16bit）
- 支持按 wmm_idx 选择具体的 AALCR 对，或 wmm_idx 越界时写入全部 8 个寄存器

#### `mtb_ate_set_sta_pause_cr()`（371-375行）
- **空实现**，直接返回 0

#### `mtb_ate_set_ifs_cr()`（377-426行）
- 从 `ipg_param` 读取 `slot_time` 和 `sifs_time`（单位 us）
- 计算过程：
  - 读取 `ATCR` 寄存器的 TXV_TOUT 值 → 乘以 `NORMAL_CLOCK_TIME` 转为 ns
  - `i2t_chk_time = slot_time * 1000 - txv_time - BBP_PROCESSING_TIME`
  - `tr2t_chk_time = sifs_time * 1000 - txv_time - BBP_PROCESSING_TIME`
  - 除以 `NORMAL_CLOCK_TIME` 转回时钟单位
- 按 band_idx 写入对应频段的 TRCR0 寄存器的 `I2T_CHK` 和 `TR2T_CHK` 字段

---

### 3.2 `mt_testmode_dmac.c` — Data-path MAC（302行）

**目标芯片判定**：`IS_MT7615 || IS_MT7622 || IS_MT7663 || IS_MT7626`
所有操作包裹在 `#if defined(MT7615) || defined(MT7622) || defined(MT7663) || defined(MT7626)` 条件编译中。

**与 bmac/fmac 的关键区别**：
- **无频段偏移机制**：直接用物理地址宏（如 `AGG_PCR`、`TMAC_TRCR0`），没有 `MAC_CR_PERBAND_OFFSET`
- **寄存器命名风格不同**：使用简短名称（`AGG_PCR`、`TMAC_TRCR0`），而非 `BN0_WF_AGG_TOP_PCR0_ADDR`
- **有 WMM 相关寄存器**：`ARB_WMMAC01/11/21/31`、`ARB_WMMALTX0/1`
- **有 STA 暂停控制**：`STATION_PAUSE0-3`——正常模式下当 STA 断开时暂停 TX，测试模式下清零
- **无 MLO 处理**
- **无 Band2（IP1_BN0）处理**

#### `mtd_ate_mac_cr_restore()`（27-106行）
- 恢复顺序：PCR → PCR1 → (DBDC:PCR2) → AWSCR0-1 → STATION_PAUSE0-3 → MRCR → TRCR0 → ICR_BAND_0 → DRNGR0-1
- WMM 恢复：按 `cap->qos.WmmHwNum` 循环恢复 AALCR0-3 和 ARB_WMMAC*
- 恢复 `ARB_WMMALTX0`（低优先级 TX 控制）
- 非 MT7615 芯片额外恢复 `WF_WTBLOFF_TOP_LUECR_ADDR`（LDPC 模式支持）
- DBDC 下恢复 Band1 的 TRCR1、ICR_BAND_1、ARB_WMMALTX1

#### `mtd_ate_mac_cr_backup_and_set()`（108-211行）
- **RTS 阈值特殊处理**：`0xFE0FFFFF` 硬编码（老芯片与 Bellwether 的 mask 风格不同）
- **数据帧保护使能而非禁用**：PCR 写 `0x80008`（与 bmac/fmac 禁用保护的模式相反——要注意：dmac 写的是 0x80008，注释写 "Enable data frame protection for test mode"）
- **BAR TX 计数限制**：`val &= ~BAR_TX_CNT_LIMIT_MASK; val |= BAR_TX_CNT_LIMIT(0)`（与 bmac 不同）
- **LDPC 模式设置**：非 MT7615 芯片将 `WF_WTBLOFF_TOP_LUECR_ADDR` 设为 `0xFFFFFFFF`
- **WMM 寄存器循环备份**：与 restore 对称

#### `mtd_ate_ampdu_ba_limit()`（214-244行）
- 无 `band_idx` 参数（无频段偏移）
- 使用 `agg_cnt_array[]` 数组直接索引 AALCR0-3
- BA limit 计算公式：`((agg_limit & 0x3F) << 24/16/8/0)`
- 额外写 `AGG_AWSCR0 = 0` 清除聚合窗口起始

#### `mtd_ate_set_sta_pause_cr()`（246-260行）
- **非空实现**：将 STATION_PAUSE0-3 全部写 0，确保 WTBL 复位后可以正常 TX

#### `mtd_ate_set_ifs_cr()`（262-302行）
- 与 bmac 算法相同但寄存器名不同（`TMAC_ATCR`、`TMAC_TRCR0/1`）
- TRCR0/1 的位域操作使用 `0xFE00FE00` mask + `(i2t_chk & 0x1FF) << 16` + `(tr2t_chk & 0x1FF)` 方式
- 只支持 TESTMODE_BAND0 和 TESTMODE_BAND1

---

### 3.3 `mt_testmode_fmac.c` — Full MAC（342行）

**目标芯片判定**：
```c
IS_AXE || IS_MT7915 || IS_MT7986 || IS_MT7916 || IS_MT7981
|| IS_BELLWETHER || IS_MT7990 || IS_MT7992 || IS_MT7993
```
覆盖从 AXE（Wi-Fi 6E）到 Bellwether/MT7990/92/93（Wi-Fi 7）的过渡芯片。

**特殊 include**（仅 MT7990）：
```c
#ifdef MT7990
#include "chip/mt7990_coda/bn0_wf_agg_top.h"
#include "chip/mt7990_coda/bn1_wf_agg_top.h"
#include "chip/mt7990_coda/bn0_wf_tmac_top.h"
#include "chip/mt7990_coda/bn1_wf_tmac_top.h"
#include "chip/mt7990_coda/bn0_wf_arb_top.h"
#include "chip/mt7990_coda/bn1_wf_arb_top.h"
#endif
```
MT7990 使用 CODA（不同寄存器版本）的头文件。

#### 与 bmac 的关系
fmac 与 bmac 非常相似，但有一些差异：

| 特性 | bmac | fmac |
|---|---|---|
| AWSCR 备份 | **有** | **注释掉了**（//） |
| ARB_DRNGR Band1 | **有** | **注释掉了** |
| TCR2 处理 | 无 | **有**（SCH_DET_DIS） |
| TFCR0 写 0 | 注释掉 | **有**（写 0） |
| MLO 禁用 | **有** | 无 |
| Band2 (IP1_BN0) | **有** | 无 |
| `set_sta_pause_cr` | 空实现 | 空实现 |

这暗示 fmac 是较新的开发分支——BA 窗口控制和 Band1 退避固定被标记为不需要（注释掉），增加了 TCR2 调度检测禁用（解决 TX 时间 BW 问题）。

#### `mtf_ate_ipg_cr_restore()`（35-57行）
- BAND0 恢复 AGG_ATCR1/3、TMAC_TRCR0、ICR0、DRNGR0/1
- DBDC 下 Band1：恢复 AGG_ATCR1/3、TMAC_TRCR0、ICR0，但 **DRNGR0/1 被注释掉**

#### `mtf_ate_mac_cr_restore()`（59-116行）
- AWSCR0-3 **全部注释掉**（不恢复 BA 窗口控制）
- 增加了 TCR2 恢复
- DBDC Band1 同模式，ARB_DRNGR 注释掉

#### `mtf_ate_mac_cr_backup_and_set()`（118-238行）
- AWSCR 备份全部注释掉
- TFCR0 **直接写 0**（bmac 注释掉了这一行）
- TCR2 备份并设置 `SCH_DET_DIS=1`（调度检测禁用）
- DBDC Band1：TFCR0 写 0、TCR2 设 SCH_DET_DIS
- MLO 相关处理不存在
- 结尾 DBDC 额外备份 TRCR0/ICR0（与 bmac 相同）

#### `mtf_ate_ampdu_ba_limit()`（243-291行）
- 增加 `control_band_idx` 参数（与 bmac 的 `band_idx` 不同）
- 支持切换 BN0/BN1 的聚合数组
- AWSCR 写 0 被注释掉
- BA limit 使用 `0xFF` mask（bmac 是 `0x3F`）——注意：fmac 的 agg_limit 是 8bit 而非 6bit

#### `mtf_ate_set_ifs_cr()`（299-342行）
- 与 bmac 算法相同，寄存器使用 BN0_/BN1_ 风格
- 只支持 TESTMODE_BAND0/BAND1，不支持 Band2

---

## 4. 芯片覆盖矩阵

| 芯片系列 | bmac | dmac | fmac |
|---|---|---|---|
| MT7615 | [错误] | [正确] | [错误] |
| MT7622 | [错误] | [正确] | [错误] |
| MT7663 | [错误] | [正确] | [错误] |
| MT7626 | [错误] | [正确] | [错误] |
| MT7915/7916 | [错误] | [错误] | [正确] |
| MT7981/7986 | [错误] | [错误] | [正确] |
| **MT7988 (Bellwether)** | [正确] | [错误] | [正确] |
| MT7990 | [错误] | [错误] | [正确] |
| MT7992/7993 | [错误] | [错误] | [正确] |

注意：**Bellwether（MT798x）被 bmac 和 fmac 同时覆盖**。bmac 有 MLO 禁用和 Band2 支持，fmac 有 TCR2 处理。这暗示两者可能用于不同上下文——bmac 更完整（ATE 全功能），fmac 可能用于 FMAC 分离架构（Full MAC offload 到 host）。

---

## 5. 关键硬件寄存器组分类

所有操作可归纳为以下几个硬件功能组：

| 功能组 | 寄存器 | 作用 |
|---|---|---|
| **数据帧保护** | PCR0/PCR1 | 关闭 MM/GF/ERP/VHT 保护、RTS 阈值设为最大 |
| **BA 会话控制** | AWSCR0-3 / MRCR | 关闭 HW BAR 自动重传、限制 BAR TX 计数 |
| **帧间隔时序** | ATCR1/3 / TRCR0 / ICR0 | IPG 和 IFS（SIFS/SLOT）时序控制 |
| **退避控制** | DRNGR0/1 | 固定退避随机数（消除随机性） |
| **发送控制** | TCR0/TCR2/TFCR0 | TBTT 停止控制、调度检测禁用、清零 TFCR |
| **聚合限制** | AALCR0-7 | 每 AC 的 A-MPDU 聚合上限 |
| **MLO** | WF_MLO_TOP_SCR0 | 测试模式下禁用 MLO（仅 bmac） |
| **STA 暂停** | STATION_PAUSE0-3 | 清零保证 WTBL 复位后可发（仅 dmac 实现） |
| **WMM** | ARB_WMMAC* / WMMALTX | 保留下 AC 仲裁配置（仅 dmac） |
| **LDPC** | LUECR | 全 1 强制 LDPC 支持（仅 dmac 非 MT7615） |

---

## 6. 代码质量观察

- **bmac** 最完整且注释最详细，但 `set_sta_pause_cr` 是空函数，DEAD CODE
- **dmac** 风格最老：硬编码值（`0xFE0FFFFF`、`0x80008`）、简短寄存器宏命名、带 WMM 处理——代表 MT7615 时代的 ATE 实现
- **fmac** 处于开发过渡状态：AWSCR 和 Band1 DRNGR 被注释掉但未清理，TCR2 是新加功能，带 MT7990 CODA 头文件条件编译
- **bmac 和 fmac 在 Bellwether 上功能重叠**——bmac 包含 MLO 禁用和 Band2，fmac 包含 TCR2 处理但缺少 MLO 禁用。可能通过不同的上层调用路径来区分使用哪个
- 多个地方存在 `//FIXME miller` 注释（bmac:318行）——标记了 Band2 聚合数组待确认
