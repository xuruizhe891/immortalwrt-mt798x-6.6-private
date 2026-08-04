# ATE MAC 层全链追溯报告

## 追溯目标文件

| 文件 | 路径 |
|------|------|
| mt_testmode_bmac.c | `package/mtk/drivers/mt_wifi7/src/mt_wifi/ate/mt_mac/mt_testmode_bmac.c` (426行) |
| mt_testmode_dmac.c | `package/mtk/drivers/mt_wifi7/src/mt_wifi/ate/mt_mac/mt_testmode_dmac.c` (302行) |
| mt_testmode_fmac.c | `package/mtk/drivers/mt_wifi7/src/mt_wifi/ate/mt_mac/mt_testmode_fmac.c` (342行) |

---

## 关键发现：三条独立实现路径

这三个文件是同一组 ATE（测试模式）MAC 操作的**三种架构变体**，分别对应不同的硬件架构：

| 变体 | 前缀 | 设备范围 |
|------|------|----------|
| **bmac** (baseband MAC) | `mtb_ate_` | 仅 `IS_BELLWETHER(ad)` — ChipID 0x7902 (MT7988) |
| **dmac** (digital MAC) | `mtd_ate_` | 仅 `IS_MT7615/MT7622/MT7663/MT7626` — 旧代芯片 |
| **fmac** (firmware MAC) | `mtf_ate_` | `IS_AXE/MT7915/MT7986/MT7916/MT7981/BELLWETHER/MT7990/MT7992/MT7993` |

**bmac 和 dmac 在代码库中不存在任何注册点或调用点**——它们是死代码，不会被调用。

**fmac 的注册点被注释掉了**——在 `mt7992.c:13302` 和 `mt7990.c:12403` 中，所有 6 个 chip_op 函数指针赋值被包裹在 `/* offload to fw control ... */` 块中。因此 fmac 函数同样**在运行时不会通过 chip_op 被调用**。

---

## 调用链详细追溯

### 调用链编号-1: mtb_ate_ipg_cr_restore (bmac)

**入口**: `mt_testmode_bmac.c:22` → 无调用者（死代码）

```
调用者代码摘要：
  INT32 mtb_ate_ipg_cr_restore(RTMP_ADAPTER *ad, UCHAR band_idx)
```

**内部调用链**:

```
mtb_ate_ipg_cr_restore(bmac.c:22)
├── band_idx == TESTMODE_BAND0 (值0):
│   ├── MtTestModeRestoreCr(ad, BN0_WF_AGG_TOP_ATCR1_ADDR)  → 有源码
│   ├── MtTestModeRestoreCr(ad, BN0_WF_AGG_TOP_ATCR3_ADDR)  → 有源码
│   ├── MtTestModeRestoreCr(ad, BN0_WF_TMAC_TOP_TRCR0_ADDR) → 有源码
│   ├── MtTestModeRestoreCr(ad, BN0_WF_TMAC_TOP_ICR0_ADDR)  → 有源码
│   ├── MtTestModeRestoreCr(ad, BN0_WF_ARB_TOP_DRNGR0_ADDR) → 有源码
│   └── MtTestModeRestoreCr(ad, BN0_WF_ARB_TOP_DRNGR1_ADDR) → 有源码
├── band_idx == TESTMODE_BAND1 (值1):
│   ├── MtTestModeRestoreCr(ad, BN1_WF_AGG_TOP_ATCR1_ADDR)  → 有源码
│   ├── MtTestModeRestoreCr(ad, BN1_WF_AGG_TOP_ATCR3_ADDR)  → 有源码
│   ├── MtTestModeRestoreCr(ad, BN1_WF_TMAC_TOP_TRCR0_ADDR) → 有源码
│   ├── MtTestModeRestoreCr(ad, BN1_WF_TMAC_TOP_ICR0_ADDR)  → 有源码
│   ├── MtTestModeRestoreCr(ad, BN1_WF_ARB_TOP_DRNGR0_ADDR) → 有源码
│   └── MtTestModeRestoreCr(ad, BN1_WF_ARB_TOP_DRNGR1_ADDR) → 有源码
└── band_idx == TESTMODE_BAND2 (值2):
    ├── MtTestModeRestoreCr(ad, IP1_BN0_WF_AGG_TOP_ATCR1_ADDR)  → 有源码
    ├── MtTestModeRestoreCr(ad, IP1_BN0_WF_AGG_TOP_ATCR3_ADDR)  → 有源码
    ├── MtTestModeRestoreCr(ad, IP1_BN0_WF_TMAC_TOP_TRCR0_ADDR) → 有源码
    ├── MtTestModeRestoreCr(ad, IP1_BN0_WF_TMAC_TOP_ICR0_ADDR)  → 有源码
    ├── MtTestModeRestoreCr(ad, IP1_BN0_WF_ARB_TOP_DRNGR0_ADDR) → 有源码
    └── MtTestModeRestoreCr(ad, IP1_BN0_WF_ARB_TOP_DRNGR1_ADDR) → 有源码
```

**返回值处理**: 始终返回 0（无意义）

**异常路径**: 无——`band_idx` 非 0/1/2 时静默跳过所有分支，返回 0

**关键变量**:
- `TESTMODE_BAND0` = 0 (`ate.h:150`)
- `TESTMODE_BAND1` = 1 (`ate.h:151`)
- `TESTMODE_BAND2` = 2 (`ate.h:152`)

---

### 调用链编号-2: mtb_ate_mac_cr_restore (bmac)

**入口**: `mt_testmode_bmac.c:59` → 无调用者（死代码）

```
调用者代码摘要：
  INT32 mtb_ate_mac_cr_restore(RTMP_ADAPTER *ad)
```

**条件编译**:
- `IS_BELLWETHER(ad)` (ChipID == 0x7902) 是唯一入口守卫。对非 BELLWETHER 设备，整个函数跳过。
- `#ifdef DBDC_MODE` / `IS_ATE_DBDC(ad)` 分支：**当前配置永不进入**——`IS_ATE_DBDC` 在 `ate.h:160` 被硬编码为 `FALSE`

**内部调用链**:
```
mtb_ate_mac_cr_restore(bmac.c:59)
└── if (IS_BELLWETHER(ad))：
    ├── MtTestModeRestoreCr(ad, BN0_WF_AGG_TOP_PCR0_ADDR)  → 有源码
    ├── MtTestModeRestoreCr(ad, BN0_WF_AGG_TOP_PCR1_ADDR)  → 有源码
    ├── MtTestModeRestoreCr(ad, BN0_WF_AGG_TOP_AWSCR0_ADDR) → 有源码
    ├── MtTestModeRestoreCr(ad, BN0_WF_AGG_TOP_AWSCR1_ADDR) → 有源码
    ├── MtTestModeRestoreCr(ad, BN0_WF_AGG_TOP_AWSCR2_ADDR) → 有源码
    ├── MtTestModeRestoreCr(ad, BN0_WF_AGG_TOP_AWSCR3_ADDR) → 有源码
    ├── MtTestModeRestoreCr(ad, BN0_WF_AGG_TOP_MRCR_ADDR)   → 有源码
    ├── MtTestModeRestoreCr(ad, BN0_WF_TMAC_TOP_TCR0_ADDR)  → 有源码
    ├── MtTestModeRestoreCr(ad, BN0_WF_TMAC_TOP_TFCR0_ADDR) → 有源码
    ├── MtTestModeRestoreCr(ad, BN0_WF_AGG_TOP_ATCR1_ADDR)  → 有源码
    ├── MtTestModeRestoreCr(ad, BN0_WF_AGG_TOP_ATCR3_ADDR)  → 有源码
    ├── MtTestModeRestoreCr(ad, BN0_WF_TMAC_TOP_TRCR0_ADDR) → 有源码
    ├── MtTestModeRestoreCr(ad, BN0_WF_TMAC_TOP_ICR0_ADDR)  → 有源码
    ├── MtTestModeRestoreCr(ad, BN0_WF_ARB_TOP_DRNGR0_ADDR) → 有源码
    ├── MtTestModeRestoreCr(ad, BN0_WF_ARB_TOP_DRNGR1_ADDR) → 有源码
    ├── MtTestModeRestoreCr(ad, WF_MLO_TOP_SCR0_ADDR)       → 有源码
    ├── [DBDC_MODE 分支] 始终跳过 (IS_ATE_DBDC=FALSE)
    ├── MtTestModeRestoreCr(ad, IP1_BN0_WF_AGG_TOP_PCR0_ADDR)   → 有源码
    ├── MtTestModeRestoreCr(ad, IP1_BN0_WF_AGG_TOP_PCR1_ADDR)   → 有源码
    ├── MtTestModeRestoreCr(ad, IP1_BN0_WF_AGG_TOP_MRCR_ADDR)   → 有源码
    ├── MtTestModeRestoreCr(ad, IP1_BN0_WF_TMAC_TOP_TCR0_ADDR)  → 有源码
    ├── MtTestModeRestoreCr(ad, IP1_BN0_WF_TMAC_TOP_TFCR0_ADDR) → 有源码
    ├── MtTestModeRestoreCr(ad, IP1_BN0_WF_AGG_TOP_ATCR1_ADDR)  → 有源码
    ├── MtTestModeRestoreCr(ad, IP1_BN0_WF_AGG_TOP_ATCR3_ADDR)  → 有源码
    ├── MtTestModeRestoreCr(ad, IP1_BN0_WF_TMAC_TOP_TRCR0_ADDR) → 有源码
    ├── MtTestModeRestoreCr(ad, IP1_BN0_WF_TMAC_TOP_ICR0_ADDR)  → 有源码
    ├── MtTestModeRestoreCr(ad, IP1_BN0_WF_ARB_TOP_DRNGR0_ADDR) → 有源码
    ├── MtTestModeRestoreCr(ad, IP1_BN0_WF_ARB_TOP_DRNGR1_ADDR) → 有源码
    └── [DBDC_MODE 额外分支] 始终跳过
```

**返回值处理**: 始终返回 0

**异常路径**:
- 非 BELLWETHER 设备：整个函数体跳过，返回 0（静默消耗）

---

### 调用链编号-3: mtb_ate_mac_cr_backup_and_set (bmac)

**入口**: `mt_testmode_bmac.c:144` → 无调用者（死代码）

**内部调用链**:
```
mtb_ate_mac_cr_backup_and_set(bmac.c:144)
├── NdisZeroMemory(&ate_ctrl->bk_cr, sizeof(...)*32)
│   └── → memset(destination, 0, length) (rt_linux.h:512)
└── if (IS_BELLWETHER(ad))：
    ├── MtTestModeBkCr(ad, BN0_WF_AGG_TOP_PCR0_ADDR, TEST_MAC_BKCR)  → 有源码
    ├── MAC_IO_READ32(ad->hdev_ctrl, BN0_WF_AGG_TOP_PCR0_ADDR, &val)
    │   └── → mac_io_read32(hdev_ctrl, reg, &val) (mt_io.h:65) → 读硬件寄存器
    ├── val &= ~(多个 PROTECTION MASK)
    ├── val |= BN0_WF_AGG_TOP_PCR0_PROTECTION_DIS_IN_PTA_WIN0_MASK
    ├── MAC_IO_WRITE32(ad->hdev_ctrl, BN0_WF_AGG_TOP_PCR0_ADDR, val)
    │   └── → mac_io_write32(hdev_ctrl, reg, val) (mt_io.h:66) → 写硬件寄存器
    ├── ... (对每个 CR 执行 备份→读→修改→写 序列)
    │   包括 18 个 MtTestModeBkCr + 对应 MAC_IO_READ32/MAC_IO_WRITE32 调用
    ├── [DBDC_MODE] 始终跳过
    ├── IP1_BN0_* (Band2) 系列 ... 
    └── [DBDC_MODE 额外] 始终跳过
```

**关键寄存器操作位置**:

| 寄存器 | 操作类型 | bmac.c 行号 | 作用 |
|--------|----------|-------------|------|
| BN0_WF_AGG_TOP_PCR0_ADDR | 备份→读→改→写 | 153-158 | 禁用 data frame protection |
| BN0_WF_AGG_TOP_PCR1_ADDR | 备份→读→写（覆盖） | 160-164 | RTS 阈值设为最大值 |
| BN0_WF_AGG_TOP_AWSCR0-3_ADDR | 仅备份 | 166-169 | BA 相关 CR |
| BN0_WF_AGG_TOP_MRCR_ADDR | 备份→读→改→写 | 171-177 | 限制 BAR TX / RTS fail |
| BN0_WF_TMAC_TOP_TCR0_ADDR | 备份→读→改→写 | 182-185 | 禁用 TBTT TX STOP |
| BN0_WF_AGG_TOP_ATCR1/3_ADDR | 仅备份 | 188-189 | IPG 相关 |
| BN0_WF_TMAC_TOP_TRCR0_ADDR | 仅备份 | 190 | IPG 相关 |
| BN0_WF_TMAC_TOP_ICR0_ADDR | 仅备份 | 192 | IFS CR |
| BN0_WF_ARB_TOP_DRNGR0/1_ADDR | 仅备份 | 194-196 | backoff 随机数 |
| WF_MLO_TOP_SCR0_ADDR | 备份→读→改→写 | 198-205 | 禁用 MLO |
| IP1_BN0_WF_AGG_TOP_PCR0_ADDR | 备份→读→改→写 | 258-263 | Band2 data frame protection |
| IP1_BN0_WF_TMAC_TOP_TCR0_ADDR | 备份→读→改→写 | 282-285 | Band2 TBTT TX STOP |

**返回值处理**: 始终返回 0

---

### 调用链编号-4: mtb_ate_ampdu_ba_limit (bmac)

**入口**: `mt_testmode_bmac.c:321` → 无调用者（死代码）

**函数签名**:
```c
INT32 mtb_ate_ampdu_ba_limit(RTMP_ADAPTER *ad, uint8_t wmm_idx, uint8_t agg_limit, uint8_t band_idx)
```

**内部调用链**:
```
mtb_ate_ampdu_ba_limit(bmac.c:321)
├── UINT32 band_offset = MAC_CR_PERBAND_OFFSET(band_idx)
│   └── → ((band_idx) ? ((band_idx == TESTMODE_BAND1) ? 0x10000 : 0x1000000) : 0) (ate.h:154)
├── wmm_idx 验证 (行327): >3 则设为 0xFF
├── value = ((agg_limit & mask) << shift) | (agg_limit & mask)
├── switch (wmm_idx):
│   ├── case 0: write AALCR0+off, AALCR1+off
│   ├── case 1: write AALCR2+off, AALCR3+off
│   ├── case 2: write AALCR4+off, AALCR5+off
│   ├── case 3: write AALCR6+off, AALCR7+off
│   └── default: write all 8 AALCR+off
└── 每条 write:
    └── MAC_IO_WRITE32(ad->hdev_ctrl, addr+offset, value) → mac_io_write32 → 写硬件寄存器
```

**MAC_CR_PERBAND_OFFSET 映射**:
- band_idx=0 (BAND0): 0
- band_idx=1 (BAND1): 0x10000
- band_idx=2 (BAND2): 0x1000000

**异常路径**:
- wmm_idx > 3: 被修正为 0xFF，走 default 写全部 8 个寄存器
- band_idx 无校验，无效值会导致写入错误地址 → **无保护**

**返回值处理**: 始终返回 0

---

### 调用链编号-5: mtb_ate_set_sta_pause_cr (bmac)

**入口**: `mt_testmode_bmac.c:371` → 无调用者

```c
INT32 mtb_ate_set_sta_pause_cr(RTMP_ADAPTER *ad, uint8_t ac_idx)
{
    INT32 ret = 0;
    return ret;  // 什么都不做
}
```

**直接返回 0，无任何操作。参数 ac_idx 完全被忽略。**

---

### 调用链编号-6: mtb_ate_set_ifs_cr (bmac)

**入口**: `mt_testmode_bmac.c:377` → 无调用者（死代码）

**内部调用链**:
```
mtb_ate_set_ifs_cr(bmac.c:377)
├── band_offset = MAC_CR_PERBAND_OFFSET(band_idx)  (ate.h:154)
├── ipg_param = TESTMODE_GET_PADDR(pAd, TESTMODE_GET_BAND_IDX(pAd), ipg_param)
│   ├── #ifdef CONFIG_WLAN_SERVICE:
│   │   → CONFIG_GET_PADDR(net_ad_wrap_service(ad), ipg_param) → 外部边界 (wlan_service)
│   └── #else (当前配置):
│       → &ad->ATECtrl.ipg_param (mt_testmode.h:135)
├── slot_time = ipg_param->slot_time
├── sifs_time = ipg_param->sifs_time
├── MAC_IO_READ32(pAd->hdev_ctrl, BN0_WF_TMAC_TOP_ATCR_ADDR + band_offset, &txv_time)
│   → mac_io_read32 → 读硬件寄存器
├── txv_time &= BN0_WF_TMAC_TOP_ATCR_TXV_TOUT_MASK
├── txv_time *= NORMAL_CLOCK_TIME  (= 50ns, ate.h:138)
├── i2t_chk_time = slot_time*1000 - txv_time - BBP_PROCESSING_TIME (=1500ns, ate.h:139)
├── tr2t_chk_time = sifs_time*1000 - txv_time - BBP_PROCESSING_TIME
├── i2t_chk_time /= 50
├── tr2t_chk_time /= 50
├── if (band_idx == TESTMODE_BAND0):
│   ├── READ: BN0_WF_TMAC_TOP_TRCR0_ADDR
│   ├── MODIFY: TR2T_CHK + I2T_CHK 字段
│   └── WRITE: BN0_WF_TMAC_TOP_TRCR0_ADDR
├── else if (band_idx == TESTMODE_BAND1):
│   ├── READ: BN1_WF_TMAC_TOP_TRCR0_ADDR + band_offset (0x10000)
│   └── 通常此处 band_offset 应用会导致地址越界 → 潜在问题
├── else if (band_idx == TESTMODE_BAND2):
│   ├── READ: IP1_BN0_WF_TMAC_TOP_TRCR0_ADDR + band_offset (0x1000000)
│   └── 同上 band_offset 叠加问题
└── else: LOG error, return FALSE
```

**异常路径**:
- 无效 band_idx: 打印日志，返回 FALSE (值-1)
- 数学溢出可能：当 `slot_time*1000 < txv_time + 1500` 时，i2t/tr2t_chk_time 会变为负数，然后除以 50 后可能异常

**返回值处理**: 成功路径返回 0；异常路径返回 FALSE (-1)

---

### 调用链编号-7: mtd_ate_mac_cr_restore (dmac)

**入口**: `mt_testmode_dmac.c:27` → 无调用者（死代码）

**条件编译**:
- `#if defined(MT7615) || defined(MT7622) || defined(MT7663) || defined(MT7626)` (行29) — **当前设备 MT7988/MT7992 不满足**
- 运行时还在 `IS_MT7615 || IS_MT7622 || IS_MT7663 || IS_MT7626` 内额外检查一次

**内部调用链** (仅对旧芯片生效):
```
mtd_ate_mac_cr_restore(dmac.c:27)
└── if (MT7615/MT7622/MT7663/MT7626)：
    ├── hc_get_chip_cap(pAd->hdev_ctrl) → 有源码 (仅在外部 ko 中定义)
    ├── for (i = 0; i < cap->qos.WmmHwNum; i++)：WMM CR 恢复
    │   ├── case 0: Restore AGG_AALCR0, ARB_WMMAC01
    │   ├── case 1: Restore AGG_AALCR1, ARB_WMMAC11
    │   ├── case 2: Restore AGG_AALCR2, ARB_WMMAC21
    │   └── case 3: Restore AGG_AALCR3, ARB_WMMAC31
    ├── Restore ARB_WMMALTX0
    ├── #ifndef MT7615: Restore WF_WTBLOFF_TOP_LUECR_ADDR
    └── [DBDC_MODE] 始终跳过 (IS_ATE_DBDC=FALSE)
```

**返回值处理**: 始终返回 0

---

### 调用链编号-8: mtd_ate_mac_cr_backup_and_set (dmac)

**入口**: `mt_testmode_dmac.c:108` → 无调用者（死代码）

**与 bmac/fmac 对比**：此文件使用**简短宏名**（如 `AGG_PCR`、`AGG_PCR1`）而非具体寄存器地址。这些宏对应旧芯片（MT7615 系列）的寄存器偏移。

**内部调用链** (仅对旧芯片生效):
```
mtd_ate_mac_cr_backup_and_set(dmac.c:108)
├── NdisZeroMemory → memset(bk_cr, 0, 32*sizeof(struct _TESTMODE_BK_CR))
├── if (MT7615/MT7622/MT7663/MT7626)：
│   ├── AGG_PCR: BkCr → Read → Write(0x80008) 
│   ├── AGG_PCR1: BkCr → Read → Write(0xFE0FFFFF) — RTS阈值
│   ├── [DBDC] AGG_PCR2: BkCr → Read → Write(0xFE0FFFFF)
│   ├── AGG_AWSCR0/1: BkCr 仅备份
│   ├── STATION_PAUSE0-3: BkCr
│   ├── AGG_MRCR: BkCr → Read → Modify
│   ├── TMAC_TRCR0: BkCr
│   ├── TMAC_ICR_BAND_0: BkCr
│   ├── ARB_DRNGR0/1: BkCr
│   ├── WMM CR for 循环 (同 restore)
│   ├── ARB_WMMALTX0: BkCr
│   ├── [非MT7615] WF_WTBLOFF_TOP_LUECR_ADDR: BkCr → Write(0xFFFFFFFF)
│   └── [DBDC] TMAC_TRCR1, TMAC_ICR_BAND_1, ARB_WMMALTX1: BkCr
```

**关键差异**：
- 无 MLO 相关 CR（旧芯片不支持 MLO）
- 无 Band2 (IP1_BN0_*) 寄存器（旧芯片无双 2.5G/5G 同时独立射频）
- 使用 `hc_get_chip_cap` (`dmac.c:31,116`) → 声明在 `woe_client_jedi.h:35`，实现在有源码模块

**返回值处理**: 始终返回 0

---

### 调用链编号-9: mtd_ate_ampdu_ba_limit (dmac)

**入口**: `mt_testmode_dmac.c:214` → 无调用者（死代码）

**不同点**:
- 无 `band_idx` 参数（单频段芯片）
- value 格式不同：`0x3F` 粒度的 4 个 agg_limit 字段打包
- 写 AGG_AWSCR0 = 0（额外清零 BA window）

---

### 调用链编号-10: mtd_ate_set_sta_pause_cr (dmac)

**入口**: `mt_testmode_dmac.c:246` → 无调用者（死代码）

**实际写寄存器**（非空实现）：
```c
MAC_IO_WRITE32(pAd->hdev_ctrl, STATION_PAUSE0-3, 0);
```
将 4 个 station pause CR 清零。

---

### 调用链编号-11: mtd_ate_set_ifs_cr (dmac)

**入口**: `mt_testmode_dmac.c:262` → 无调用者（死代码）

**不同点**:
- 使用 `TESTMODE_GET_PADDR(pAd, band_idx, ipg_param)` 直接传 `band_idx` 而非调用 `TESTMODE_GET_BAND_IDX`
- 读取 `TMAC_ATCR` 而非 `BN0_WF_TMAC_TOP_ATCR_ADDR`
- TRCR0/TRCR1 的 bitmask 写法不同：`(value & 0xFE00FE00) | ((i2t & 0x1FF) << 16) | (tr2t & 0x1FF)`

---

### 调用链编号-12: mtf_ate_ipg_cr_restore (fmac)

**入口**: `mt_testmode_fmac.c:35`

**注册点**：`mt7992.c:13305` 和 `mt7990.c:12406` — **均已注释掉**

**设备范围**：
```
mtf_ate_ipg_cr_restore(fmac.c:35)
└── if (band_idx == TESTMODE_BAND0):
    ├── Restore 6 个 CR (同 bmac BAND0)
    ├── [DBDC_MODE] else (非 Band0 即走 DBDC):
    │   ├── Restore BN1_WF_* CR (比 bmac 少 ARB_DRNGR0/1)
    │   └── ARB_DRNGR0/1 行被注释掉
    └── 注意：无 BAND2 处理（与 bmac 不同）
```

**与 bmac 差异**:
- 逻辑不同：`if–else` 结构，非 Band0 就进入 DBDC 分支（bmac 是 if–else if 三路分支）
- 缺少 BAND2 (IP1_BN0_*) 处理

---

### 调用链编号-13: mtf_ate_mac_cr_restore (fmac)

**入口**: `mt_testmode_fmac.c:59`

**注册点**：`mt7992.c:13304` 和 `mt7990.c:12405` — **均已注释掉**

**设备范围守卫**：
```c
if (IS_AXE(ad) || IS_MT7915(ad) || IS_MT7986(ad) || IS_MT7916(ad) || IS_MT7981(ad)
    || IS_BELLWETHER(ad) || IS_MT7990(ad) || IS_MT7992(ad) || IS_MT7993(ad))
```
覆盖所有 Wi-Fi 6/7 芯片。当前设备 MT7992 满足 `IS_MT7992(ad)` (ChipID==0x7992)。

**与 bmac 差异**:
- 无 AWSCR0-3 恢复（已注释掉）
- 增加了 `BN0_WF_TMAC_TOP_TCR2_ADDR` 恢复（bmac 没有）
- 无 MLO SCR（bmac 有 `WF_MLO_TOP_SCR0_ADDR`）
- 无 Band2 (IP1_BN0_*) 恢复

---

### 调用链编号-14: mtf_ate_mac_cr_backup_and_set (fmac)

**入口**: `mt_testmode_fmac.c:118`

**注册点**：`mt7992.c:13303` 和 `mt7990.c:12403` — **均已注释掉**

**与 bmac 差异**:
- 无 AWSCR0-3 备份（注释掉，行140-143）
- 增加 `BN0_WF_TMAC_TOP_TCR2_ADDR` 备份和修改（行161-164）— `SCH_DET_DIS` 位
- `TFCR0` 写入 0（行154），bmac 中是注释掉的
- 无 MLO SCR（bmac 有）
- 无 Band2 (IP1_BN0_*) 处理
- DBDC 分支中同样增加了 `TCR2` 处理（行210-213）
- ARB_DRNGR0/1 在 DBDC 分支中注释掉

---

### 调用链编号-15: mtf_ate_ampdu_ba_limit (fmac)

**入口**: `mt_testmode_fmac.c:243`

**注册点**：`mt7992.c:13307` 和 `mt7990.c:12408` — **均已注释掉**

**与 bmac 差异**:
- value 格式：`0xFF` 粒度（bmac 是 `0x0F`）
- 使用 `control_band_idx` 区分 band0/band1 的 AALCR 地址数组
- AWSCR0-3 清零被注释掉
- 使用 `bn0_agg_cnt_array[]` / `bn1_agg_cnt_array[]` 查找表

---

### 调用链编号-16: mtf_ate_set_sta_pause_cr (fmac)

**入口**: `mt_testmode_fmac.c:293`

**注册点**：`mt7992.c:13308` 和 `mt7990.c:12409` — **均已注释掉**

**与 bmac 相同**：直接返回 0，什么都不做。

---

### 调用链编号-17: mtf_ate_set_ifs_cr (fmac)

**入口**: `mt_testmode_fmac.c:299`

**注册点**：`mt7992.c:13306` 和 `mt7990.c:12407` — **均已注释掉**

**与 bmac 差异**:
- 无 `MAC_CR_PERBAND_OFFSET` 计算（fmac 不使用 band_offset）
- band0/band1 分别使用 BN0/BN1_WF_TMAC_TOP_TRCR0_ADDR
- 无 BAND2 处理

---

## 完整调用链：chip_op → 实际调用

当前唯一的调用路径（仅当 `CONFIG_WLAN_SERVICE` 启用时）：

```
用户态/服务层
    ↓
[ate/wlan_service/service/*.c] 服务实现
    ↓
[ate/wlan_service/glue/hal/logan/operation_logan.c]
  ├── wlan_hal_set_mac_cr() (行1043) → mt_test_mac_backup_and_set_cr
  ├── wlan_hal_restore_mac_cr() (行1058) → mt_test_mac_restore_cr
  ├── wlan_hal_set_ba_limit() (行1073) → mt_test_mac_set_ampdu_ba_limit
  ├── wlan_hal_set_sta_pause() (行1085) → mt_test_mac_set_sta_pause_cr
  └── wlan_hal_set_ifs_cr() (行1099) → mt_test_mac_set_ifs_cr
    ↓
[ate/wlan_service/glue/hal/logan/test_dmac.c]
  ├── mt_test_mac_backup_and_set_cr: ops->backup_reg_before_ate(ad)  ← NULL
  ├── mt_test_mac_restore_cr: 
  │   ├── RESTORE_ALL: ops->restore_reg_after_ate(ad)  ← NULL
  │   └── RESTORE_TX:  ops->restore_reg_during_ate(ad, band_idx)  ← NULL
  ├── mt_test_mac_set_ampdu_ba_limit: ops->set_ba_limit(ad, ...)  ← NULL
  ├── mt_test_mac_set_sta_pause_cr: ops->pause_ac_queue(ad, 0xf)  ← NULL
  └── mt_test_mac_set_ifs_cr: ops->set_ifs(ad, band_idx)  ← NULL
    ↓
[chip/mt7992.c:13301-13310 / mt7990.c:12402-12410]
  ┌──────────────────────────────────────────────────────┐
  │  /* offload to fw control                            │
  │  chip_op->backup_reg_before_ate = mtf_ate_mac_cr_backup_and_set;  │
  │  chip_op->restore_reg_after_ate = mtf_ate_mac_cr_restore;         │
  │  chip_op->restore_reg_during_ate = mtf_ate_ipg_cr_restore;        │
  │  chip_op->set_ifs = mtf_ate_set_ifs_cr;               │
  │  chip_op->set_ba_limit = mtf_ate_ampdu_ba_limit;      │
  │  chip_op->pause_ac_queue = mtf_ate_set_sta_pause_cr;  │
  │  */                                                    │
  └──────────────────────────────────────────────────────┘
    ↓
  所有 6 个 ops 成员为 NULL
    ↓
  test_dmac.c 返回 SERV_STATUS_HAL_MAC_INVALID_CHIPOPS
```

**结论：当前代码中，所有三个文件（bmac/dmac/fmac）的函数都不会被实际调用。MAC 寄存器设置已"offload to fw control"——由固件（Firmware）处理。**

---

## 报告汇总

### 1. 调用链总条数

共追溯 17 条调用链（bmac:6, dmac:5, fmac:6）。

### 2. 涉及文件清单（含行号范围）

| 文件 | 行号范围 | 角色 |
|------|----------|------|
| `ate/mt_mac/mt_testmode_bmac.c` | 1-426 | 实现文件 (bmac 变体) |
| `ate/mt_mac/mt_testmode_dmac.c` | 1-302 | 实现文件 (dmac 变体) |
| `ate/mt_mac/mt_testmode_fmac.c` | 1-342 | 实现文件 (fmac 变体) |
| `ate/include/mt_testmode.h` | 1-276 | 函数声明 + 宏定义 |
| `ate/include/ate.h` | 118-160, 364-378 | `MAX_TEST_BKCR_NUM`、`TESTMODE_BAND*`、`MAC_CR_PERBAND_OFFSET`、`IS_ATE_DBDC`、`_TEST_BK_CR_TYPE`、`_TESTMODE_BK_CR` |
| `ate/include/mt_testmode_bmac.h` | 1-29 | bmac 函数声明 |
| `ate/include/mt_testmode_dmac.h` | 1-32 | dmac 函数声明 |
| `ate/include/mt_testmode_fmac.h` | 1-33 | fmac 函数声明 |
| `include/mt_io.h` | 65-66 | `MAC_IO_READ32` / `MAC_IO_WRITE32` 宏 |
| `include/rtmp_chip.h` | 72-142 | 芯片识别宏 (`IS_BELLWETHER` 等) |
| `include/common/debug.h` | 55, 413-438 | `MTWF_LOG` / `MTWF_DBG` 宏 |
| `include/os/rt_linux.h` | 512 | `NdisZeroMemory` (= `memset`) |
| `include/hw_ctrl/cmm_chip.h` | 606-611 | `_RTMP_CHIP_OP` 函数指针声明 |
| `chip/mt7992/mt7992.c` | 13301-13310 | fmac 注册点（已注释） |
| `chip/mt7990/mt7990.c` | 12402-12410 | fmac 注册点（已注释） |
| `ate/wlan_service/glue/hal/logan/test_dmac.c` | 1-136 | chip_op 调用封装（wlan_service 路径） |
| `ate/wlan_service/glue/hal/logan/operation_logan.c` | 1043-1105 | 上层调用（wlan_service 路径） |

### 3. 有条件声明无定义的函数名

| 函数名 | 声明位置 | 实现位置 | 状态 |
|--------|----------|----------|------|
| `MtTestModeBkCr` | `mt_testmode.h:169` | 未在源码树中找到 | **有源码** — 在预编译对象文件或外部 ko 中 |
| `MtTestModeRestoreCr` | `mt_testmode.h:170` | 未在源码树中找到 | **有源码** — 同上 |
| `mac_io_read32` | `mt_io.h:43` | 未在源码树中找到 | **有源码** — 在 mt_wifi.ko 中 |
| `mac_io_write32` | `mt_io.h:44` | 未在源码树中找到 | **有源码** — 在 mt_wifi.ko 中 |
| `hc_get_chip_cap` | `woe_client_jedi.h:35` (extern) | 未在源码树中找到 | **有源码** — 在 mt_wifi_cmn.ko 中 |
| `hc_get_chip_ops` | 外部声明 | 未在源码树中找到 | **有源码** — 在 mt_wifi_cmn.ko 中 |

### 4. 条件编译宏出现位置汇总

| 宏 | 出现文件 | 行号 | 影响 |
|----|----------|------|------|
| `COMPOS_TESTMODE_WIN` | 3 个目标文件 + mt_testmode.h | 各文件头部 | 控制 include 路径和 TESTMODE_GET_PADDR 等宏定义。当前配置**未定义** |
| `DBDC_MODE` | bmac.c:88,115,206,254,300,308; dmac.c:37,41,95,101,132,140,201,207; fmac.c:45,54,86,112,173,222,226,234 | 多行 | 控制双频并发分支。`IS_ATE_DBDC`=FALSE 使分支永远不走 |
| `MT7615` | dmac.c:29,88,89,93,113,191,199,209 | 多行 | 控制旧芯片分支。当前设备**不满足** |
| `MT7622` | dmac.c:29,115,209 | 行29,115,209 | 旧芯片 |
| `MT7663` | dmac.c:29,115,209 | 行29,115,209 | 旧芯片 |
| `MT7626` | dmac.c:29,115,209 | 行29,115,209 | 旧芯片 |
| `CONFIG_ATE` | mt7992.c:13301; mt7990.c:12402 | 13301, 12402 | 控制 ATE 功能编译 |
| `CONFIG_WLAN_SERVICE` | mt_testmode.h:117,127 | 117,127 | 控制 wlan_service 路径的宏定义分支 |
| `MT7990` | fmac.c:26 | 26 | 控制 MT7990 芯片头文件包含 |

### 5. 所有函数指针注册和调用位置

#### 函数指针声明 (`cmm_chip.h:606-611`)
```c
INT32 (*backup_reg_before_ate)(struct _RTMP_ADAPTER *ad);
INT32 (*restore_reg_after_ate)(struct _RTMP_ADAPTER *ad);
INT32 (*restore_reg_during_ate)(struct _RTMP_ADAPTER *ad, UINT8 band_idx);
INT32 (*set_ifs)(struct _RTMP_ADAPTER *ad, UINT8 band_idx);
INT32 (*set_ba_limit)(struct _RTMP_ADAPTER *ad, UINT8 wmm_idx, UINT8 limit, UINT8 band_idx);
INT32 (*pause_ac_queue)(struct _RTMP_ADAPTER *ad, UINT8 ac_idx);
```

#### 注册点（全部已注释）

| chip_op 成员 | 赋值目标 | 注册位置 | 行号 | 状态 |
|-------------|----------|----------|------|------|
| `backup_reg_before_ate` | `mtf_ate_mac_cr_backup_and_set` | mt7992.c, mt7990.c | 13303, 12404 | `/* ... */` |
| `restore_reg_after_ate` | `mtf_ate_mac_cr_restore` | mt7992.c, mt7990.c | 13304, 12405 | `/* ... */` |
| `restore_reg_during_ate` | `mtf_ate_ipg_cr_restore` | mt7992.c, mt7990.c | 13305, 12406 | `/* ... */` |
| `set_ifs` | `mtf_ate_set_ifs_cr` | mt7992.c, mt7990.c | 13306, 12407 | `/* ... */` |
| `set_ba_limit` | `mtf_ate_ampdu_ba_limit` | mt7992.c, mt7990.c | 13307, 12408 | `/* ... */` |
| `pause_ac_queue` | `mtf_ate_set_sta_pause_cr` | mt7992.c, mt7990.c | 13308, 12409 | `/* ... */` |

**一个活跃注册点除外**：`mt7992.c:13309` / `mt7990.c:12410` — `chip_op->get_testmode_chip_info` 在 `#endif` 外，仍在 `#if defined(CONFIG_ATE)` 内，且未被注释。该函数指向 `mt7992_testmode_get_chip_info` / `mt7990_testmode_get_chip_info`（与追踪目标无关）。

#### 调用点（wlan_service 路径）

| 调用点文件 | 行号 | 调用的 ops 成员 | 保护 |
|-----------|------|-----------------|------|
| `test_dmac.c:32-33` | 32-33 | `backup_reg_before_ate` | `if (ops->...)` |
| `test_dmac.c:58-59` | 58-59 | `restore_reg_after_ate` | `if (ops->...)` |
| `test_dmac.c:64-65` | 64-65 | `restore_reg_during_ate` | `if (ops->...)` |
| `test_dmac.c:90-91` | 90-91 | `set_ba_limit` | `if (ops->...)` |
| `test_dmac.c:109-110` | 109-110 | `pause_ac_queue` | `if (ops->...)` |
| `test_dmac.c:130-131` | 130-131 | `set_ifs` | `if (ops->...)` |

**行为**：由于注册点被注释导致 `ops->xxx == NULL`，每个调用点走 `else` 分支返回 `SERV_STATUS_HAL_MAC_INVALID_CHIPOPS`。

### 6. 所有返回值没被检查的地方

| 文件 | 行号 | 被忽略的返回值 | 调用者 |
|------|------|---------------|--------|
| bmac.c:25-53 | 25-53 | `MtTestModeRestoreCr` 返回值 | `mtb_ate_ipg_cr_restore` |
| bmac.c:63-137 | 63-137 | `MtTestModeRestoreCr` 返回值 | `mtb_ate_mac_cr_restore` |
| bmac.c:153-306 | 153-306 | `MtTestModeBkCr` 返回值 | `mtb_ate_mac_cr_backup_and_set` |
| bmac.c:154-403 | 154-403 | `MAC_IO_READ32` / `MAC_IO_WRITE32` 返回值（写操作无返回值） | 各处 |
| bmac.c:342-366 | 342-366 | `MAC_IO_WRITE32` | `mtb_ate_ampdu_ba_limit` |
| bmac.c:391-418 | 391-418 | `MAC_IO_READ32` / `MAC_IO_WRITE32` | `mtb_ate_set_ifs_cr` |
| dmac.c:34-101 | 34-101 | `MtTestModeRestoreCr` 返回值 | `mtd_ate_mac_cr_restore` |
| dmac.c:120-205 | 120-205 | `MtTestModeBkCr` 返回值 | `mtd_ate_mac_cr_backup_and_set` |
| dmac.c:232-241 | 232-241 | `MAC_IO_WRITE32` | `mtd_ate_ampdu_ba_limit` |
| dmac.c:254-291 | 254-291 | `MAC_IO_WRITE32` / `MAC_IO_READ32` | `mtd_ate_set_sta_pause_cr` / `mtd_ate_set_ifs_cr` |
| fmac.c:38-53 | 38-53 | `MtTestModeRestoreCr` 返回值 | `mtf_ate_ipg_cr_restore` |
| fmac.c:64-111 | 64-111 | `MtTestModeRestoreCr` 返回值 | `mtf_ate_mac_cr_restore` |
| fmac.c:127-232 | 127-232 | `MtTestModeBkCr` 返回值 | `mtf_ate_mac_cr_backup_and_set` |
| fmac.c:260-288 | 260-288 | `MAC_IO_WRITE32` | `mtf_ate_ampdu_ba_limit` |
| fmac.c:312-334 | 312-334 | `MAC_IO_READ32` / `MAC_IO_WRITE32` | `mtf_ate_set_ifs_cr` |

**总体模式**：所有 `MtTestModeBkCr`、`MtTestModeRestoreCr`、`MAC_IO_READ32`、`MAC_IO_WRITE32` 的返回值在三个文件中都**完全没有被检查**。

### 7. 所有错误被静默消耗的地方

| 位置 | 描述 |
|------|------|
| bmac.c:24 | `band_idx` 非 0/1/2 时静默跳过 |
| bmac.c:61 | 非 BELLWETHER 设备时整个函数体跳过，返回 0 |
| bmac.c:327-331 | `wmm_idx > 3` 被偷偷修正为 0xFF 而不是返回错误 |
| bmac.c:393-396 | `i2t_chk_time` / `tr2t_chk_time` 可能溢出为负数而无保护 |
| dmac.c:29 | 非 MT7615/MT7622/MT7663/MT7626 设备整个函数跳过（含编译条件） |
| fmac.c:36 | fmac 的 `ipg_cr_restore` 用 `if–else` 而非 `if–else if`，BAND1/BAND2 混在一起 |
| 所有测试函数 | 几乎所有错误路径最终返回 0 而非错误码 |

### 8. 涉及的其他模块名称

| 模块 | 说明 |
|------|------|
| **mt_wifi.ko** | 主 WiFi 驱动模块。`mac_io_read32`/`mac_io_write32`、`MtTestModeBkCr`/`MtTestModeRestoreCr` 在此模块中实现 |
| **mt_wifi_cmn.ko** | WiFi 公共模块。`hc_get_chip_cap`、`hc_get_chip_ops` 在此模块中实现 |
| **Firmware** (固件) | 根据注释"offload to fw control"，MAC CR 控制已从驱动转移到固件处理 |
| **wlan_service** (若启用) | 用户态服务层，通过 `test_dmac.c` → `chip_op` 间接调用 |
| **debug.ko** | `MTWF_LOG`/`MTWF_DBG` 输出的接收方 |

---

## 关键结论

1. **三个文件均为死代码**：在当前配置（MT7992, DBDC_MODE 关闭）下，bmac 从未被注册，dmac 的条件编译守卫排除 MT7992，fmac 的注册点在 mt7992.c 和 mt7990.c 中被注释。

2. **有源码清晰**：`MtTestModeBkCr`、`MtTestModeRestoreCr`、`mac_io_read32`、`mac_io_write32` 的实现不在源码树中——在预编译的 mt_wifi.ko 里。

3. **IS_ATE_DBDC 硬编码为 FALSE** (`ate.h:160`)：所有 `#ifdef DBDC_MODE` 内依赖 `IS_ATE_DBDC(ad)` 的运行时分支永不会进入。但 `#ifdef DBDC_MODE` 本身由编译宏控制——若 `DBDC_MODE` 未定义，整个块被编译器剔除。

4. **MAC 寄存器控制已移交固件**：根据注释 "offload to fw control"，在 mt7990/mt7992 平台上，ATE 不再通过驱动直接读写 MAC CR，而是由固件处理。

5. **bmac 是三个变体中最完整的**：支持 Band0/Band1/Band2 三频段、MLO CR、AWSCR 备份。fmac 缺少 Band2 支持和 AWSCR。dmac 面向旧芯片架构。
