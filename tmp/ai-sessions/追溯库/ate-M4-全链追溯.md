# ATE M4 全链追溯报告

> 追溯时间：2026-07-11
> 设备：TL-7DR7230 v2（MT7992 芯片组）
> 架构基线：immortalwrt MT798x OpenWrt 固件 v9.x
> 目标文件 4 个，追溯至闭源/硬件边界

---

## 第一部分：目标文件概要

### 文件1：`mt_testmode_dmac.c`

| 项目 | 内容 |
|------|------|
| 路径 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/ate/mt_mac/mt_testmode_dmac.c` |
| 总行数 | 302 |
| 性质 | 旧式 DMAC（Driver MAC）ATE 实现，面向 MT7615/MT7622/MT7663/MT7626 |
| 条件编译门 | `#if defined(MT7615) \|\| defined(MT7622) \|\| defined(MT7663) \|\| defined(MT7626)` |

**函数清单：**

| 函数名 | 行号 | 返回值 | 内核态入口？ |
|--------|------|--------|-------------|
| `mtd_ate_mac_cr_restore` | 27-106 | 始终 0 | 无外部调用者（死代码） |
| `mtd_ate_mac_cr_backup_and_set` | 108-211 | 始终 0 | 无外部调用者（死代码） |
| `mtd_ate_ampdu_ba_limit` | 214-244 | 始终 0 | 无外部调用者（死代码） |
| `mtd_ate_set_sta_pause_cr` | 246-260 | 始终 0 | 无外部调用者（死代码） |
| `mtd_ate_set_ifs_cr` | 262-302 | 0 或 FALSE | 无外部调用者（死代码） |

### 文件2：`test_dmac.c`

| 项目 | 内容 |
|------|------|
| 实际路径 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/ate/wlan_service/glue/hal/logan/test_dmac.c` |
| 总行数 | 136 |
| 性质 | Logan HAL DMAC 层——新服务框架的底层 MAC 操作代理 |
| 入口点（136行） | `mt_test_mac_set_ifs_cr` 函数结尾 |

**函数清单（全 5 个）：**

| 函数名 | 行号 | 调用的 chip_op | MT7992 状态 |
|--------|------|----------------|-------------|
| `mt_test_mac_backup_and_set_cr` | 19-39 | `ops->backup_reg_before_ate` | 注释掉 → NULL |
| `mt_test_mac_restore_cr` | 41-74 | `ops->restore_reg_after_ate` / `ops->restore_reg_during_ate` | 注释掉 → NULL |
| `mt_test_mac_set_ampdu_ba_limit` | 76-96 | `ops->set_ba_limit` | 注释掉 → NULL |
| `mt_test_mac_set_sta_pause_cr` | 98-115 | `ops->pause_ac_queue` | 注释掉 → NULL |
| `mt_test_mac_set_ifs_cr` | 117-136 | `ops->set_ifs` | 注释掉 → NULL |

### 文件3：`test_fmac.c`

| 项目 | 内容 |
|------|------|
| 实际路径 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/ate/wlan_service/glue/hal/logan/test_fmac.c` |
| 总行数 | 17 |
| 内容 | 仅包含 `#include "rt_config.h"`(L16) 和 `#include "test_mac.h"`(L17) |
| 结论 | 空壳文件，无函数定义。17行处是 `#include "test_mac.h"` 宏展开入口 |

### 文件4：`sys_adaption_logan.c`

| 项目 | 内容 |
|------|------|
| 实际路径 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/ate/wlan_service/glue/osal/logan/sys_adaption_logan.c` |
| 总行数 | 192 |
| 性质 | OS 适配层——将 Logan 服务框架的 OS 接口映射到 Linux 内核 |
| 192行处 | `sys_ad_wakeup_os_task` 函数定义（调用 `WAKE_UP` 宏） |

**函数清单：**

| 函数名 | 行号 | 内核对应 |
|--------|------|---------|
| `sys_ad_free_pkt` | 24 | `dev_kfree_skb_any` |
| `sys_ad_alloc_mem` | 35 | `kmalloc(GFP_ATOMIC)` |
| `sys_ad_free_mem` | 45 | `kfree` |
| `sys_ad_msleep` | 约 60-80 | `msleep` |
| `_sys_ad_kill_os_task` | 约 130 | `kthread_stop` / `kill_pid` |
| `_sys_ad_init_os_task` | 约 145 | `kthread_create` |
| `_sys_ad_wait_os_task` | 153-162 | `RTMP_WAIT_EVENT_INTERRUPTIBLE` → `wait_event_interruptible` |
| `sys_ad_kill_os_task` | 164-167 | 包装 `_sys_ad_kill_os_task` |
| `sys_ad_attach_os_task` | 169-173 | 包装 `_sys_ad_attach_os_task` |
| `sys_ad_init_os_task` | 175-181 | 包装 `_sys_ad_init_os_task` |
| `sys_ad_wait_os_task` | 183-187 | 包装 `_sys_ad_wait_os_task` |
| `sys_ad_wakeup_os_task` | 189-192 | `WAKE_UP` → `wake_up_interruptible` |

---

## 第二部分：调用链全追溯

### 调用链编号-01：ATE 寄存器备份（Logan → chip_op → 空）

```
入口：test_engine.c:2628 → operation_logan.c → test_dmac.c:19
```

```
test_engine.c (SERVICE 层)
  │ ops->op_backup_and_set_cr
  ▼
service_test.c:134 ops->op_backup_and_set_cr = mt_op_backup_and_set_cr
  │
  ▼
operation_logan.c:XXX  mt_op_backup_and_set_cr()
  │ ret = mt_test_mac_backup_and_set_cr(winfos)
  ▼
test_dmac.c:19  mt_test_mac_backup_and_set_cr()
  ├─ hc_get_chip_ops(winfos->hdev_ctrl)                   [L24]
  ├─ GET_PAD_FROM_NET_DEV(ad, winfos->net_dev)             [L28]
  │  └─ 若 ad==NULL → return SERV_STATUS_HAL_MAC_INVALID_PAD
  ├─ ops->backup_reg_before_ate                             [L32-33]
  │  ├─ MT7992: 此 ops 在 mt7992.c:13303 被注释掉           [关键]
  │  │  /* offload to fw control
  │  │     chip_op->backup_reg_before_ate = mtf_ate_mac_cr_backup_and_set; */
  │  └─ → ops->backup_reg_before_ate == NULL
  └─ return SERV_STATUS_HAL_MAC_INVALID_CHIPOPS             [L35]
```

**返回值处理：** `operation_logan.c` 将错误转为 `SERV_STATUS_HAL_OP_FAIL_SET_MAC`  
**异常路径：** `test_engine.c:2629 if (ret) goto err`  
**关键变量：** `ops = hc_get_chip_ops(winfos->hdev_ctrl)` → `struct hdev_ctrl.chip_ops`  

---

### 调用链编号-02：ATE 寄存器恢复全部（Logan → chip_op → 空）

```
入口：test_engine.c:2781 → operation_logan.c → test_dmac.c:41
```

```
test_engine.c:2781  ops->op_restore_cr(winfos, bks, band_idx, RESTORE_ALL)
  │
  ▼
service_test.c:135 ops->op_restore_cr = mt_op_restore_cr
  │
  ▼
operation_logan.c:XXX  mt_op_restore_cr(winfos, bks, band_idx, RSS...RESTORE_ALL)
  │ ret = mt_test_mac_restore_cr(winfos, bks, band_idx, RESTORE_ALL)
  ▼
test_dmac.c:41  mt_test_mac_restore_cr()
  ├─ hc_get_chip_ops(), GET_PAD_FROM_NET_DEV               [L48-52]
  ├─ switch(option) {                                       [L56]
  │   case RESTORE_ALL:
  │     ops->restore_reg_after_ate                           [L58-59]
  │     ├─ MT7992: mt7992.c:13304 被注释掉
  │     │  /* chip_op->restore_reg_after_ate = mtf_ate_mac_cr_restore; */
  │     └─ → NULL → return SERV_STATUS_HAL_MAC_INVALID_CHIPOPS [L61]
  │
  │   case RESTORE_TX:
  │     ops->restore_reg_during_ate                          [L64-65]
  │     ├─ MT7992: mt7992.c:13305 被注释掉
  │     │  /* chip_op->restore_reg_during_ate = mtf_ate_ipg_cr_restore; */
  │     └─ → NULL → return SERV_STATUS_HAL_MAC_INVALID_CHIPOPS [L67]
  │ }
```

**异常路径：** `test_engine.c:2782 if (ret) goto err`  
**注意：** `RESTORE_ALL` 和 `RESTORE_TX` 两个分支对 MT7992 都走不通  

---

### 调用链编号-03：ATE A-MPDU BA 限长设置（Logan → chip_op → 空）

```
入口：test_engine.c:2504 → operation_logan.c → test_dmac.c:76
```

```
test_engine.c:2504  ops->op_set_ampdu_ba_limit(winfos, wmm_idx, ampdu_count, ctrl_band_idx)
  │
  ▼
service_test.c:136 ops->op_set_ampdu_ba_limit = mt_op_set_ampdu_ba_limit
  │
  ▼
test_dmac.c:76  mt_test_mac_set_ampdu_ba_limit()
  ├─ ops->set_ba_limit                                       [L90-91]
  │  ├─ MT7992: mt7992.c:13307 被注释掉
  │  │  /* chip_op->set_ba_limit = mtf_ate_ampdu_ba_limit; */
  │  └─ → NULL → return SERV_STATUS_HAL_MAC_INVALID_CHIPOPS [L93]
```

**前条件检查：** `test_engine.c:2486 if (ops->op_set_ampdu_ba_limit)` — 这里的 `ops` 是 service ops，已经被注册（service_test.c:136），所以进入。但下层 chip_op 是 NULL。

---

### 调用链编号-04：ATE Station Pause（Logan → chip_op → 空）

```
入口：test_engine.c:2516-2517 → operation_logan.c → test_dmac.c:98
```

```
test_engine.c:2516  ops->op_set_sta_pause_cr(winfos)
  │
  ▼
service_test.c:137 ops->op_set_sta_pause_cr = mt_op_set_sta_pause_cr
  │
  ▼
test_dmac.c:98  mt_test_mac_set_sta_pause_cr()
  ├─ ops->pause_ac_queue                                     [L109-110]
  │  ├─ MT7992: mt7992.c:13308 被注释掉
  │  │  /* chip_op->pause_ac_queue = mtf_ate_set_sta_pause_cr; */
  │  └─ → NULL → return SERV_STATUS_HAL_MAC_INVALID_CHIPOPS [L112]
```

---

### 调用链编号-05：ATE IFS CR 设置（Logan → chip_op → 空）

```
入口：test_engine.c:1213 → operation_logan.c:1095-1107 → test_dmac.c:117（第136行为函数结尾）
```

```
test_engine.c:1213  ret = ops->op_set_ifs_cr(winfos, configs, band_idx)
  │
  ▼
service_test.c:138 ops->op_set_ifs_cr = mt_op_set_ifs_cr
  │
  ▼
operation_logan.c:1095  mt_op_set_ifs_cr()
  │ ret = mt_test_mac_set_ifs_cr(winfos, configs, band_idx)
  │ if (ret) ret = SERV_STATUS_HAL_OP_FAIL_SET_MAC
  ▼
test_dmac.c:117  mt_test_mac_set_ifs_cr()                   ← 入口第117行
  ├─ hc_get_chip_ops(winfos->hdev_ctrl)                     [L123]
  ├─ GET_PAD_FROM_NET_DEV(ad, winfos->net_dev)              [L126]
  │  └─ 若 ad==NULL → return SERV_STATUS_HAL_MAC_INVALID_PAD
  ├─ ops->set_ifs                                            [L130-131]
  │  ├─ MT7992: mt7992.c:13306 被注释掉
  │  │  /* chip_op->set_ifs = mtf_ate_set_ifs_cr; */
  │  └─ → NULL → return SERV_STATUS_HAL_MAC_INVALID_CHIPOPS [L133] ← 第136行函数结尾
```

**返回值处理：** `test_engine.c:1214 if (ret) goto err_out`  
**注意：** 此路径是用户指定的 `test_dmac.c:136` 行的完整调用链。该行属于 `mt_test_mac_set_ifs_cr` 的函数结尾 `}`。

---

### 调用链编号-06：FMAC 寄存器备份（mtf_ate 系列——对 MT7992 被注释掉）

这是如果 `mt7992.c:13301-13309` 的注释被移除时的路径。

```
mtf_ate_mac_cr_backup_and_set(ad)                           ← mt_testmode_fmac.c:118
  ├─ NdisZeroMemory(&ate_ctrl->bk_cr, ...)                  [L121]
  ├─ if (IS_MT7915 || IS_MT7986 || IS_MT7916 || IS_MT7981
  │           || IS_BELLWETHER || IS_MT7990 || IS_MT7992
  │           || IS_MT7993)                                  [L123-124]
  │  ├─ 对 MT7992: TRUE
  │  ├─ MtTestModeBkCr(ad, BN0_WF_AGG_TOP_PCR0_ADDR, TEST_MAC_BKCR) [L127]
  │  │  └─ 有源码：此函数无定义
  │  ├─ MAC_IO_READ32(ad->hdev_ctrl, ..., &val)             [L128]
  │  │  └─ mac_io_read32 → hwifi_map_io_read32
  │  │     └─ mt_mac_cr_range_mapping
  │  │        └─ mac_dev->ops->bus_io_read [PCI MMIO]        ← 硬件边界
  │  ├─ val 位操作                                            [L129-131]
  │  ├─ MAC_IO_WRITE32(ad->hdev_ctrl, ..., val)              [L132]
  │  │  └─ mac_io_write32 → hwifi_map_io_write32
  │  │     └─ mac_dev->ops->bus_io_write [PCI MMIO]          ← 硬件边界
  │  ├─ ...（后续多个寄存器同样模式）
  │  └─ DBDC_MODE 下 band1 的同样操作                        [L173-234]
  └─ return 0                                                [L237]
```

---

### 调用链编号-07：FMAC IPG 寄存器恢复（mtf_ate_ipg_cr_restore）

```
mtf_ate_ipg_cr_restore(ad, band_idx)                        ← mt_testmode_fmac.c:35
  ├─ if (band_idx == TESTMODE_BAND0):
  │  ├─ MtTestModeRestoreCr(ad, BN0_WF_AGG_TOP_ATCR1_ADDR)  [L38]
  │  ├─ MtTestModeRestoreCr(ad, BN0_WF_AGG_TOP_ATCR3_ADDR)  [L39]
  │  ├─ MtTestModeRestoreCr(ad, BN0_WF_TMAC_TOP_TRCR0_ADDR) [L40]
  │  ├─ MtTestModeRestoreCr(ad, BN0_WF_TMAC_TOP_ICR0_ADDR)  [L41]
  │  ├─ MtTestModeRestoreCr(ad, BN0_WF_ARB_TOP_DRNGR0_ADDR) [L42]
  │  └─ MtTestModeRestoreCr(ad, BN0_WF_ARB_TOP_DRNGR1_ADDR) [L43]
  │     └─ 全部：有源码
  ├─ DBDC_MODE: band1 同样操作                                [L46-53]
  └─ return 0                                                [L56]
```

---

### 调用链编号-08：FMAC IFS CR 设置（mtf_ate_set_ifs_cr）

```
mtf_ate_set_ifs_cr(pAd, band_idx)                           ← mt_testmode_fmac.c:299
  ├─ TESTMODE_GET_PADDR(pAd, TESTMODE_GET_BAND_IDX(pAd), ipg_param) [L307]
  │  └─ 宏展开（wlan_service 下）:
  │     CONFIG_GET_PADDR(net_ad_wrap_service(pAd), ipg_param)
  │     → &ad->ATECtrl.ipg_param
  ├─ slot_time = ipg_param->slot_time                        [L309]
  ├─ sifs_time = ipg_param->sifs_time                        [L310]
  ├─ MAC_IO_READ32(pAd->hdev_ctrl, BN0_WF_TMAC_TOP_ATCR_ADDR, &txv_time) [L312]
  │  └─ → PCI MMIO
  ├─ txv_time 计算 (NORMAL_CLOCK_TIME, BBP_PROCESSING_TIME)  [L313-323]
  ├─ if (band_idx == TESTMODE_BAND0):
  │  ├─ MAC_IO_READ32 → 读 TMAC_TRCR0                        [L326]
  │  ├─ 位操作写 TR2T_CHK 和 I2T_CHK                          [L327-328]
  │  └─ MAC_IO_WRITE32 → 写 TMAC_TRCR0                        [L329]
  ├─ else if (band_idx == TESTMODE_BAND1):                    [L330-334]
  │  └─ 同样操作，寄存器为 BN1_WF_TMAC_TOP_TRCR0_ADDR
  └─ else: return FALSE                                       [L336-338]
```

---

### 调用链编号-09：DMAC 旧式寄存器操作（mtd_ate 系列——死代码）

调用 `mtd_ate_mac_cr_backup_and_set` 的条件编译链：

```
mtd_ate_mac_cr_backup_and_set(pAd)                          ← mt_testmode_dmac.c:108
  ├─ #if defined(MT7615) || defined(MT7622)
  │     || defined(MT7663) || defined(MT7626)                [L113]
  │  └─ 对 MT7992: 条件为 FALSE → 直接跳至 return 0         [L210]
  ├─ 中间代码（约 L114-L208）全部不编译
  └─ return 0                                                [L210]
```

**结论：** 此文件对 MT7992 完全无用。五个函数都只对旧芯片有效。

---

### 调用链编号-10：BMAC 旧式寄存器操作（mtb_ate 系列——死代码）

同样分析：
```
mtb_ate_mac_cr_backup_and_set(ad)                           ← mt_testmode_bmac.c:144
  ├─ if (IS_BELLWETHER(ad))                                   [L150]
  │  └─ 对 MT7992: FALSE → 直接跳至 return 0
  └─ return 0                                                [L311]
```

**结论：** BMAC 层只面向 `IS_BELLWETHER`（MT7988），MT7992 不命中。

---

### 调用链编号-11：OS 任务等待（sys_adaption_logan → Linux 内核）

```
sys_ad_wait_os_task(reserved, task, status)                 ← sys_adaption_logan.c:153
  └─ RTMP_WAIT_EVENT_INTERRUPTIBLE((*status), task)          [L156]
     └─ 宏定义展开（rt_linux.h）:
        wait_event_interruptible(task->kthread_q, ...)
        → Linux 内核调度层                                    ← 内核边界
```

### 调用链编号-12：OS 任务唤醒（sys_adaption_logan → Linux 内核）

```
sys_ad_wakeup_os_task(task)                                 ← sys_adaption_logan.c:189
  └─ WAKE_UP(task)                                           [L191]
     └─ 宏定义展开（rt_linux.h:487）:
        if (task->kthread_task) {
            task->kthread_running = TRUE;
            wake_up_interruptible(&task->kthread_q);
        }
        → Linux 内核 waitqueue                                 ← 内核边界
```

---

## 第三部分：关键发现

### 发现1：MT7992 的所有 ATE MAC 层 ops 被注释掉

在 `mt7992.c:13301-13309` 和 `mt7990.c:12402-12409` 中：

```c
#if defined(CONFIG_ATE)
    /* offload to fw control
    chip_op->backup_reg_before_ate = mtf_ate_mac_cr_backup_and_set;
    chip_op->restore_reg_after_ate = mtf_ate_mac_cr_restore;
    chip_op->restore_reg_during_ate = mtf_ate_ipg_cr_restore;
    chip_op->set_ifs = mtf_ate_set_ifs_cr;
    chip_op->set_ba_limit = mtf_ate_ampdu_ba_limit;
    chip_op->pause_ac_queue = mtf_ate_set_sta_pause_cr; */
    chip_op->get_testmode_chip_info = mt7992_testmode_get_chip_info;
#endif
```

仅 `get_testmode_chip_info` 被赋值。注释明确说 "offload to fw control"——ATE MAC 寄存器操作被**下放给固件**处理，驱动层不做。

**影响：** 所有 `test_dmac.c` 中的函数对 MT7992 都返回 `SERV_STATUS_HAL_MAC_INVALID_CHIPOPS`。

### 发现2：`MtTestModeBkCr` 和 `MtTestModeRestoreCr` 有条件声明无定义

| 函数 | 声明位置 | 定义位置 |
|------|---------|---------|
| `MtTestModeBkCr` | `mt_testmode.h:169` | **未在源码中出现** |
| `MtTestModeRestoreCr` | `mt_testmode.h:170` | **未在源码中出现** |

这些函数属于有源码。它们原本应该在 MTK 闭源二进制中定义。

### 发现3：三个层级（DMAC / BMAC / FMAC）的分工

| 层级 | 文件 | 面向芯片 | MT7992 状态 |
|------|------|---------|------------|
| DMAC | `mt_testmode_dmac.c` | MT7615/MT7622/MT7663/MT7626 | 条件编译不命中，死代码 |
| BMAC | `mt_testmode_bmac.c` | BELLWETHER(MT7988) | `IS_BELLWETHER`=FALSE，死代码 |
| FMAC | `mt_testmode_fmac.c` | MT7915/MT7986/MT7916/MT7981/BELLWETHER/MT7990/MT7992/MT7993 | 函数被注释掉，不注册 |

### 发现4：`test_fmac.c` 是空壳

只有 17 行，仅包含头文件。真正的 FMAC 测试函数在 `mt_testmode_fmac.c` 中。

### 发现5：`sys_adaption_logan.c` 是干净的 OS 适配层

所有函数都是对 Linux 内核 API 的 1:1 包装，没有错误被静默消耗。`sys_ad_wakeup_os_task`（第192行）是有效的 `wake_up_interruptible` 包装。

### 发现6：硬件写入边界

```
MAC_IO_READ32 / MAC_IO_WRITE32 (mt_io.h:65-66)
  → mac_io_read32 / mac_io_write32 (mt_io.c:166-180)
    → hc_get_io_ops(hdev_ctrl) → mt_io_ops.mac_io_read32 / .mac_io_write32
      → hwifi_map_io_read32 / hwifi_map_io_write32 (hwifi_main.c:1790-1821)
        → mt_mac_cr_range_mapping(ad->physical_dev, &reg)
          → mac_dev->ops->bus_io_read / bus_io_write
            → [struct mtk_mac_ops function pointers]
              → Linux PCI MMIO (writel / readl)
```

`macro_dev->ops->bus_io_read`/`bus_io_write` 的赋值不在本仓库源码中（可能在内核模块/pci 驱动层）。

---

## 第四部分：异常路径汇总

### 空指针调用风险

所有 `test_dmac.c` 中的 `ops->xxx` 调用在 MT7992 上均为 NULL（因为被注释掉了），但每个调用前都有 `if (ops->xxx)` 保护。没有空指针解引用风险。

### 返回值未被检查的路径

| 位置 | 调用者 | 返回值 | 被检查？ |
|------|-------|--------|---------|
| `test_dmac.c:33` | `mt_test_mac_backup_and_set_cr` | `ops->backup_reg_before_ate(ad)` | 调用前 if 检查非 NULL，但返回值未被检查 |
| `test_dmac.c:59` | `mt_test_mac_restore_cr` | `ops->restore_reg_after_ate(ad)` | 同上 |
| `test_dmac.c:65` | `mt_test_mac_restore_cr` | `ops->restore_reg_during_ate(ad, band_idx)` | 同上 |
| `test_dmac.c:91` | `mt_test_mac_set_ampdu_ba_limit` | `ops->set_ba_limit(ad, ...)` | 同上 |
| `test_dmac.c:110` | `mt_test_mac_set_sta_pause_cr` | `ops->pause_ac_queue(ad, 0xf)` | 同上 |
| `test_dmac.c:131` | `mt_test_mac_set_ifs_cr` | `ops->set_ifs(ad, band_idx)` | 同上 |

**但注意：** 由于这些 ops 为 NULL，上述行不会被执行，走的是 `else return SERV_STATUS_...` 路径。

### 错误被静默消耗的地方

| 位置 | 文件名:行号 | 说明 |
|------|------------|------|
| 无 | — | 当前追溯范围内没有发现错误被静默消耗。所有错误都返回给上层 |

---

## 第五部分：涉及的条件编译宏

| 宏 | 出现位置 | 当前配置 |
|----|---------|---------|
| `COMPOS_TESTMODE_WIN` | `mt_testmode_dmac.c:21` | 未定义（Linux 编译） |
| `MT7615` | `mt_testmode_dmac.c:29` | 未定义（MT7992 芯片） |
| `MT7622` | `mt_testmode_dmac.c:29` | 未定义 |
| `MT7663` | `mt_testmode_dmac.c:29` | 未定义 |
| `MT7626` | `mt_testmode_dmac.c:29` | 未定义 |
| `DBDC_MODE` | `mt_testmode_dmac.c:37,95,132,201` | 取决于配置 |
| `CONFIG_ATE` | `mt7992.c:13301` | 应已定义（get_testmode_chip_info 被注册了） |
| `CONFIG_WLAN_SERVICE` | `mt_testmode.h:117` | 已定义（wlan_service 路径激活） |
| `MT7990` | `mt_testmode_fmac.c:26` | 未定义 |
| `KTHREAD_SUPPORT` | `rt_linux.h:486` | 假定已定义 |
| `PRE_CAL_*` | `mt_testmode.h:190-237` | 取决于配置（不影响本追溯） |

---

## 第六部分：所有函数指针注册和调用位置

### `_RTMP_CHIP_OP` 结构体中 ATE 相关成员

定义位置：`cmm_chip.h:605-616`

| 成员 | 类型 | 行号 |
|------|------|------|
| `backup_reg_before_ate` | `INT32 (*)(RTMP_ADAPTER*)` | 606 |
| `restore_reg_after_ate` | `INT32 (*)(RTMP_ADAPTER*)` | 607 |
| `restore_reg_during_ate` | `INT32 (*)(RTMP_ADAPTER*, UINT8)` | 608 |
| `set_ifs` | `INT32 (*)(RTMP_ADAPTER*, UINT8)` | 609 |
| `set_ba_limit` | `INT32 (*)(RTMP_ADAPTER*, UINT8, UINT8, UINT8)` | 610 |
| `pause_ac_queue` | `INT32 (*)(RTMP_ADAPTER*, UINT8)` | 611 |
| `get_testmode_chip_info` | `VOID (*)(RTMP_ADAPTER*, ...)` | 615 |
| `testmode_disable_mlo` | `VOID (*)(RTMP_ADAPTER*)` | 616 |

### 注册位置

| ops 成员 | mt7992.c | mt7990.c | 实际赋值函数 |
|----------|---------|---------|-------------|
| `backup_reg_before_ate` | 13303 (注释掉) | 12404 (注释掉) | `mtf_ate_mac_cr_backup_and_set` |
| `restore_reg_after_ate` | 13304 (注释掉) | 12405 (注释掉) | `mtf_ate_mac_cr_restore` |
| `restore_reg_during_ate` | 13305 (注释掉) | 12406 (注释掉) | `mtf_ate_ipg_cr_restore` |
| `set_ifs` | 13306 (注释掉) | 12407 (注释掉) | `mtf_ate_set_ifs_cr` |
| `set_ba_limit` | 13307 (注释掉) | 12408 (注释掉) | `mtf_ate_ampdu_ba_limit` |
| `pause_ac_queue` | 13308 (注释掉) | 12409 (注释掉) | `mtf_ate_set_sta_pause_cr` |
| `get_testmode_chip_info` | 13309 (激活) | — | `mt7992_testmode_get_chip_info` |

### 调用位置（Logan 层 `test_dmac.c`）

| ops 成员 | 所在函数 | 行号 |
|----------|---------|------|
| `backup_reg_before_ate` | `mt_test_mac_backup_and_set_cr` | 33 |
| `restore_reg_after_ate` | `mt_test_mac_restore_cr` | 59 |
| `restore_reg_during_ate` | `mt_test_mac_restore_cr` | 65 |
| `set_ba_limit` | `mt_test_mac_set_ampdu_ba_limit` | 91 |
| `pause_ac_queue` | `mt_test_mac_set_sta_pause_cr` | 110 |
| `set_ifs` | `mt_test_mac_set_ifs_cr` | 131 |

---

## 第七部分：涉及的其他模块

| 模块 | 文件路径 | 与本追溯关系 |
|------|---------|-------------|
| **Service 层** | `.../wlan_service/service/test_engine.c` | 调用 op ops 的发起者 |
| **Service 层** | `.../wlan_service/service/service_test.c` | 注册 op ops 函数指针 |
| **Operation 层** | `.../glue/hal/logan/operation_logan.c` | 中层操作实现，调用 test_dmac.c |
| **Chip 层** | `.../chip/mt7992/mt7992.c` | MT7992 chip_op 注册（注释掉 ATE ops） |
| **Chip 层** | `.../chip/mt7990/mt7990.c` | MT7990 chip_op 注册（注释掉 ATE ops） |
| **IO 层** | `.../hif/mt_io.c` | MAC_IO_READ32/WRITE32 桥接实现 |
| **HWIFI 层** | `.../hw_ctrl/hwifi_main.c` | IO ops 注册（hwifi_map_io_read32/write32） |
| **Chip ops 定义** | `.../include/hw_ctrl/cmm_chip.h` | `_RTMP_CHIP_OP` 结构体定义 |
| **HDEV 层** | `.../include/hw_ctrl/hdev/hdev_basic.h` | `hdev_ctrl` 结构体（含 chip_ops, io_ops） |
| **OS 适配** | `.../glue/osal/logan/sys_adaption_logan.c` | OS 任务/内存适配 |
| **OS 适配头** | `.../include/os/rt_linux.h` | WAKE_UP 等宏定义 |
| **ATECtrl 结构** | 未直接追溯 | `pAd->ATECtrl` 是 ATE 控制结构体 |

---

## 第八部分：文件影响范围清单

| 文件 | 行数 | 行号范围 |
|------|------|---------|
| `ate/mt_mac/mt_testmode_dmac.c` | 302 | 1-302 |
| `ate/mt_mac/mt_testmode_fmac.c` | 342 | 1-342 |
| `ate/mt_mac/mt_testmode_bmac.c` | 426 | 1-426 |
| `ate/include/mt_testmode.h` | 276 | 1-276 |
| `ate/include/mt_testmode_dmac.h` | 32 | 1-32 |
| `ate/include/mt_testmode_fmac.h` | 36 | 1-36 |
| `ate/include/mt_testmode_bmac.h` | 31 | 1-31 |
| `ate/wlan_service/glue/hal/logan/test_dmac.c` | 136 | 1-136 |
| `ate/wlan_service/glue/hal/logan/test_fmac.c` | 17 | 1-17 |
| `ate/wlan_service/glue/hal/logan/operation_logan.c` | 4748 | 1095-1107 |
| `ate/wlan_service/glue/osal/logan/sys_adaption_logan.c` | 192 | 1-192 |
| `ate/wlan_service/glue/hal/include/test_mac.h` | 51 | 1-51 |
| `ate/wlan_service/service/test_engine.c` | 3566 | 1213, 2486-2519, 2628, 2781, 3368 |
| `ate/wlan_service/service/service_test.c` | 4394 | 134-138 |
| `chip/mt7992/mt7992.c` | 13569 | 13301-13310 |
| `chip/mt7990/mt7990.c` | 12662 | 12402-12409 |
| `include/hw_ctrl/cmm_chip.h` | 1706 | 605-616, 820-830 |
| `include/hw_ctrl/hdev/hdev_basic.h` | 293 | 164-180 |
| `include/hdev_ctrl.h` | 293 | 229-233 |
| `include/mt_io.h` | ~120 | 65-66 |
| `hif/mt_io.c` | ~250 | 166-180 |
| `hw_ctrl/hwifi_main.c` | 2745 | 1790-1842 |

---

## 第九部分：汇总

### 调用链总条数
12 条（编号 01-12）

| 编号 | 起始点 | 终点 | 有效性 |
|------|-------|------|-------|
| 01 | test_engine.c → test_dmac.c → chip_op | NULL → 错误返回 | 对 MT7992 无效 |
| 02 | test_engine.c → test_dmac.c → chip_op | NULL → 错误返回 | 对 MT7992 无效 |
| 03 | test_engine.c → test_dmac.c → chip_op | NULL → 错误返回 | 对 MT7992 无效 |
| 04 | test_engine.c → test_dmac.c → chip_op | NULL → 错误返回 | 对 MT7992 无效 |
| 05 | test_engine.c → test_dmac.c:136 → chip_op | NULL → 错误返回 | 对 MT7992 无效 |
| 06 | mt_testmode_fmac.c → MtTestModeBkCr | 有源码 | 被注释掉 |
| 07 | mt_testmode_fmac.c → MtTestModeRestoreCr | 有源码 | 被注释掉 |
| 08 | mt_testmode_fmac.c → MAC_IO_READ32/WRITE32 | PCI MMIO 硬件 | 被注释掉 |
| 09 | mt_testmode_dmac.c | return 0 | 条件编译不命中 |
| 10 | mt_testmode_bmac.c | return 0 | 芯片类型不匹配 |
| 11 | sys_adaption_logan.c → wait_event_interruptible | Linux 内核 | 有效路径 |
| 12 | sys_adaption_logan.c → wake_up_interruptible | Linux 内核 | 有效路径 |

### 有条件声明无定义的函数名
1. `MtTestModeBkCr` — 声明于 `mt_testmode.h:169`，无定义
2. `MtTestModeRestoreCr` — 声明于 `mt_testmode.h:170`，无定义

### 条件编译宏出现位置汇总
见第五部分表格。最关键的宏是 `CONFIG_ATE`（在 mt7992.c 和 mt7990.c 中控制 ATE ops 注册）。

### 关键结论

**对于 TL-7DR7230 v2（MT7992）：**
- ATE MAC 寄存器的备份/恢复/设置操作全部由**固件（FW）处理**，驱动层不参与
- Logan 层的 `test_dmac.c` 五个函数全部返回 `SERV_STATUS_HAL_MAC_INVALID_CHIPOPS`
- `sys_adaption_logan.c` 的 OS 适配函数正常工作（Linux waitqueue/kthread 接口）
- `test_fmac.c` 是空壳
- `mt_testmode_dmac.c` 是面向旧芯片的死代码
- 硬件写入路径 `MAC_IO_READ32/WRITE32 → ... → bus_io_read/write → PCI MMIO` 存在但不会被 ATE MAC ops 触发
