# 全链追溯报告：MT7990/MT7992 SER 芯片级恢复函数

## 基本信息

| 字段 | 值 |
|------|-----|
| 追溯日期 | 2026-07-11 |
| 目标文件 | `mt7990_ser.c` (538行) / `mt7992_ser.c` (536行) |
| 物理路径 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mt799{0,2}/mt799{0,2}_ser.c` |
| 编译条件 | `#ifdef MT7990` / `#ifdef MT7992`，内部 `#ifdef ERR_RECOVERY` |
| 所属层级 | chip级SER恢复，被`ser_mngr.c`通过函数指针表`ser_tbl[]`间接调用 |

---

## 1. 文件结构总览

两个文件结构完全一致，仅芯片名不同。以下以`mt7990_ser.c`为例说明。

```
#ifdef MT7990
  #include "rt_config.h"
  #include "mt7990_ser.h"
  #include "mt7990_coda/wf_cr_sw_def.h"
  #include "chip/mt7990_cr.h"
  
  #ifdef ERR_RECOVERY
    函数1: mt7990_ser_1_0_v1()          // L1 SER主状态机
    函数2: mt7990_ser_10_0_v1()         // L10 SER触发（Ethernet handler恢复）
    函数3: mt7990_ser_0_5_v1()          // L0.5 SER（WF_RESET_SUPPORT）
    函数4: mt7990_ser_0_0_v1()          // L0 SER（仅日志）
    函数5: mt7990_dump_ser_stat()       // SER状态寄存器dump
    #ifdef MTK_FE_RESET_RECOVER
      函数6: mt7990_fe_reset()           // FE复位接口
      函数7: mt7990_fe_wdma_reset()      // FE WDMA复位接口
    #endif
  #endif /* ERR_RECOVERY */
#endif /* MT7990 */
```

---

## 2. 调用链详细追溯

### 调用链1：`mt7990_ser_1_0_v1()` — L1 SER 主状态机

**入口**：`ser_mngr.c` line 816 → `ser_tbl[i].ser_1_0` → `mt7990_ser_1_0_v1()`

**函数签名**：`void mt7990_ser_1_0_v1(struct ser_cb_t *ser_cb)` (line 27)

**局部变量**：
| 变量 | 类型 | 用途 |
|------|------|------|
| `chip_id` | UINT32 | 芯片ID，取自`ser_cb->chip_id` |
| `hw_id` | UINT32 | 硬件ID，取自`ser_cb->hw_id` |
| `level` | UINT8 | SER等级 |
| `state` | UINT8 | 当前状态 |
| `event` | UINT32 | 事件掩码 |
| `pAd_list[MAX_NUM_OF_INF]` | struct _RTMP_ADAPTER* | 适配器数组 |
| `main_pAd, pAd` | struct _RTMP_ADAPTER* | 主/当前适配器 |
| `device` | struct physical_device* | 物理设备 |
| `pErrRecoveryCtrl` | P_ERR_RECOVERY_CTRL_T | 错误恢复控制 |
| `pSerTimes` | UINT32* | 时间戳数组指针 |
| `wdev` | struct wifi_dev* | WiFi设备 |
| `i, pAd_num` | int | 循环/计数 |
| `ret` | INT8 | 返回值 |
| `Cancelled` | BOOLEAN | 定时器取消标记 |

#### 状态转移图：

```
SER_LV_1_0_STATE_STOP_IDLE (初始)
    │
    ├─(event & SER_LV_1_0_EVT_STOP_PDMA)──► STOP_IDLE_DONE (设置定时器, 停止tasklet/DMA, IO_SWITCH 0→1)
    │                                            │
    │                               MTK_FE_RESET_RECOVER? ──yes──► notify_fe? ──yes──► STOP_PDMA0_PRE
    │                                    │no                              │no
    │                                    ▼                                ▼
    │                              STOP_PDMA0                      STOP_PDMA0 (直跳)
    │                                    │
    │                                    ▼
    │                              RESET_PDMA0
    │                                    │
    │                                    ▼
    │                              WAIT_N9_NORMAL
    │                                    │
    │                         ┌──────────┴──────────┐
    │                         ▼                     ▼
    │                    EVT_STOP_PDMA          EVT_N9_NORMAL_STATE
    │                    (re-entry)             (正常完成)
    │                         │                     │
    │                         ▼                     ▼
    │                   EVENT_REENTRY          STOP_IDLE (释放定时器)
    │                         │                     │
    │                         └────→ 重新调用自身    └────→ 结束
    │
    └─(event 不匹配)──► 仅打印日志
```

#### 每步详细分析：

**STATE `STOP_IDLE` / `EVENT_REENTRY` (line 71-134)**

```
输入: state=SER_LV_1_0_STATE_STOP_IDLE 或 SER_LV_1_0_STATE_EVENT_REENTRY
```
1. `asic_ser_handler(main_pAd, SER_ACTION_L1_START_END, 1)` (line 74)
   - 调用 `arch_ops->ser_handler()` — 边界：函数指针，各芯片各自实现
   - 通知Hwifi SER开始
2. 检查 `event & SER_LV_1_0_EVT_STOP_PDMA` (line 76)
3. 若匹配：
   - `os_zero_mem(pSerTimes, ...)` — 清零时间戳数组 (line 77)
   - `pSerTimes[T0] = ser_get_time()` — 记录开始时间 (line 78)
   - `RTMPInitTimer()` + `RTMPSetTimer(ser_cb->ser_timer, SER_LV_1_0_TIMEOUT=5000ms)` — 5秒超时定时器 (line 81-86)
   - `ser_tans_ser_state(STOP_IDLE_DONE)` — 状态推进 (line 87)
   - 循环清除所有pAd的`fRTMP_ADAPTER_START_UP | fRTMP_ADAPTER_MCU_SEND_IN_BAND_CMD` (line 89-94)
   - 循环调用`tm_exit(pAd)` — 退出tasklet管理 (line 96-102)
   - `ser_ack_event(SER_LV_1_0_INT_PDMA0_STOP_DONE)` — 通知MCU PDMA0已停 (line 108)
   - 循环调用`asic_ser_handler(pAd, SER_ACTION_IO_SWITCH, 0)` — 禁用所有MMIO (line 111-115)
   - `RtmpusecDelay(100 * 1000)` — 等待100ms硬件复位 (line 117)
   - 循环调用`asic_ser_handler(pAd, SER_ACTION_IO_SWITCH, 1)` — 重新启用MMIO (line 119-123)
   - **递归调用自身** `mt7990_ser_1_0_v1(ser_cb)` (line 126)
   - `pSerTimes[T1] = ser_get_time()` (line 127)
4. 若不匹配：仅打印日志

**STATE `STOP_IDLE_DONE` (line 136-150)**

```
输入: state=SER_LV_1_0_STATE_STOP_IDLE_DONE
```
1. `#ifdef MTK_FE_RESET_RECOVER` (line 137)
   - 若 `atomic_read(&notify_fe)` 非零：
     - `atomic_set(&notify_fe, 0)`
     - `ser_ack_event(FE_WIFI_RESET_DONE)` — 通知FE (line 142)
     - `ser_get_fe_pAd_by_mainpAd(main_pAd)` — 获取FE适配器 (line 143)
     - `RTMP_SET_FLAG(fRTMP_ADAPTER_START_UP)` (line 144)
     - `ser_tans_ser_state(STOP_PDMA0_PRE)` (line 145)
   - 否则（或没有MTK_FE_RESET_RECOVER）：
     - `ser_tans_ser_state(STOP_PDMA0)` (line 148)

**STATE `STOP_PDMA0_PRE` (line 153-161) — 仅在 `#ifdef MTK_FE_RESET_RECOVER`**

```
输入: state=SER_LV_1_0_STATE_STOP_PDMA0_PRE
```
1. 检查 `event & SER_LV_1_0_EVT_STOP_PDMA_PRE`
2. 若匹配：
   - `ser_tans_ser_state(STOP_PDMA0)`
   - 强制设置 `ser_cb->ser_event = SER_LV_1_0_EVT_RESET_DONE`
   - **递归调用自身** `mt7990_ser_1_0_v1(ser_cb)`

**STATE `STOP_PDMA0` (line 163-212)**

```
输入: state=SER_LV_1_0_STATE_STOP_PDMA0
```
1. 检查 `event & SER_LV_1_0_EVT_RESET_DONE` (line 164)
2. 若匹配：
   - `pSerTimes[T2] = ser_get_time()` (line 166)
   - 循环调用 `qm_exit_perband(pAd)` — 退出队列管理 (line 168-173)
   - `ret = asic_ser_handler(SER_ACTION_SET_DMA_TK, 0)` — 关闭DMA通道 (line 175)
   - `#ifdef MTK_FE_RESET_RECOVER`：若ret非零，设置`notify_fe=1, need_reset=TRUE` (line 176-180)
   - `asic_ser_handler(SER_ACTION_SET_DMA_TK, 1)` — 重新打开DMA通道 (line 182)
   - 循环调用 `qm_init_perband(pAd)` — 重新初始化队列 (line 184-189)
   - 循环调用 `tm_init(pAd)` — 重新初始化tasklet (line 184-189)
   - 循环恢复`fRTMP_ADAPTER_START_UP | fRTMP_ADAPTER_MCU_SEND_IN_BAND_CMD` (line 192-198)
   - `ser_tans_ser_state(RESET_PDMA0)` (line 200)
   - `ser_ack_event(SER_LV_1_0_INT_PDMA0_INIT_DONE)` — 通知MCU (line 203)
   - `pSerTimes[T3] = ser_get_time()` (line 205)
3. 若不匹配：仅打印日志

**STATE `RESET_PDMA0` (line 214-227)**

```
输入: state=SER_LV_1_0_STATE_RESET_PDMA0
```
1. 检查 `event & SER_LV_1_0_EVT_RECOVERY_DONE` (line 215-216)
2. 若匹配：
   - `pSerTimes[T4] = ser_get_time()` (line 217)
   - `ser_tans_ser_state(WAIT_N9_NORMAL)` (line 218)
   - `ser_ack_event(SER_LV_1_0_INT_PDMA0_RECV_DONE)` — 通知MCU (line 219)
   - `pSerTimes[T5] = ser_get_time()` (line 220)
3. 若不匹配：仅打印日志

**STATE `WAIT_N9_NORMAL` (line 229-299)**

```
输入: state=SER_LV_1_0_STATE_WAIT_N9_NORMAL
```
1. **分支A**：`event & SER_LV_1_0_EVT_STOP_PDMA` (line 230-231) — 重入错误
   - 打印错误日志
   - 调用 `_ser_dump_timelog(ser_cb)` — 打印时间戳
   - `ser_tans_ser_state(EVENT_REENTRY)`
   - **递归调用自身** `mt7990_ser_1_0_v1(ser_cb)`

2. **分支B**：`event & SER_LV_1_0_EVT_N9_NORMAL_STATE` (line 245-246) — 正常完成
   - `pSerTimes[T6] = ser_get_time()`
   - `ser_tans_ser_state(STOP_IDLE)` — 回到空闲状态
   - `pSerTimes[T7] = ser_get_time()`
   - `_ser_dump_timelog(ser_cb)` — 打印时间戳
   - 循环遍历所有pAd：
     - `ba_refresh_bar_all(pAd)` — 向所有STA发送BAR (line 265)
     - 遍历所有wdev：若`HcIsRadioAcq(wdev) && wdev_type==WDEV_TYPE_AP`，则调用`UpdateBeaconHandler(wdev, BCN_UPDATE_ALL_AP_RENEW)` (line 267-276)
   - `RTMPReleaseTimer(&ser_cb->ser_timer, &Cancelled)` — 释放超时定时器 (line 281)
   
3. **分支C**：其他事件，仅打印日志

**WAIT_N9_NORMAL 公共结尾 (line 288-298)**：
- `asic_ser_handler(SER_ACTION_L1_START_END, 0)` — 通知Hwifi SER结束
- `#ifdef MTK_FE_RESET_RECOVER`：若`need_reset`为TRUE，通知FE复位失败 (line 290-297)

**default (line 301-305)**：仅打印日志

---

### 调用链2：`mt7990_ser_10_0_v1()` — L10 SER 触发

**入口**：`ser_mngr.c` line 819-820 → `ser_tbl[i].ser_10_0` → `mt7990_ser_10_0_v1()`

**函数签名**：`void mt7990_ser_10_0_v1(struct ser_cb_t *ser_cb)` (line 309)

**代码摘要**：
```c
pAd_num = ser_get_all_pAd_by_chipid_hwid(pAd_list, chip_id, hw_id);
pAd = pAd_list[0];
if (pAd_num == 0 || pAd == NULL) return;
UniCmdSER(pAd, UNI_SER_ACTION_SET_TRIGGER, SER_SET_ETH_HANDLER_RECOVER, DBDC_BAND0);
```

**调用链**：
1. `ser_get_all_pAd_by_chipid_hwid()` — 获取适配器列表
2. 空指针检查后快速返回
3. `UniCmdSER()` — 向MCU发送SER命令（`UM`命令），触发Ethernet handler恢复
   - `UNI_SER_ACTION_SET_TRIGGER = BIT(3)` — 见 `include/mcu/mt_cmd.h:6712`
   - `SER_SET_ETH_HANDLER_RECOVER = 8` — 见 `include/mcu/mt_cmd.h:6737`

**异常路径**：
- `pAd_num==0 || pAd==NULL` → 打印错误日志后直接return，不返回值给调用者（void函数）

---

### 调用链3：`mt7990_ser_0_5_v1()` — L0.5 SER（WiFi复位计数）

**入口**：`ser_mngr.c` line 808-814 → `ser_tbl[i].ser_0_5` → `mt7990_ser_0_5_v1()`

**函数签名**：`void mt7990_ser_0_5_v1(struct ser_cb_t *ser_cb)` (line 329)

**代码摘要**：
```c
#ifdef WF_RESET_SUPPORT
  pAd_num = ser_get_all_pAd_by_chipid_hwid(pAd_list, chip_id, hw_id);
  pAd = pAd_list[0];
  if (ser_cb->ser_event & MT_WA_WDT_INT)          // 0x80000000
    PD_SET_WF_RESET_WA_COUNT(++count);
  else if (ser_cb->ser_event & MT_WM_WDT_INT)     // 0x40000000
    PD_SET_WF_RESET_WM_COUNT(++count);
  else
    PD_SET_WF_RESET_WO_COUNT(++count);             // 其他WDT
  wf_reset_func(pAd->physical_dev);                 // 执行WiFi复位
#endif
  // 无条件打印日志
```

**调用链**：
1. `ser_get_all_pAd_by_chipid_hwid()` — 获取适配器列表
2. 根据event识别是WA/WM/WO WDT，递增相应复位计数
3. `wf_reset_func(device)` — 在`hw_ctrl.c:1128`定义
   - 遍历所有band的所有wdev
   - 关闭所有网络接口（main_virtual_if_close / mbss_virtual_if_close）
   - 最终调用物理设备复位

**关键变量**：
- `MT_WM_WDT_INT = 0x40000000` — WM watchdog
- `MT_WA_WDT_INT = 0x80000000` — WA watchdog
- 复位计数器存储在`physical_device->wf_reset_{wa,wm,wo}_count`

**注意**：即使 `WF_RESET_SUPPORT` 未定义，仍然会打印日志（line 355）

---

### 调用链4：`mt7990_ser_0_0_v1()` — L0 SER（空壳）

**入口**：`ser_mngr.c` line 806-807 → `ser_tbl[i].ser_0_0` → `mt7990_ser_0_0_v1()`

**函数签名**：`void mt7990_ser_0_0_v1(struct ser_cb_t *ser_cb)` (line 361)

**代码**：仅打印日志。无任何实际操作。保留级函数。

---

### 调用链5：`mt7990_dump_ser_stat()` — SER寄存器Dump

**入口**：`ser_mngr.c` line 598-600 → `ser_tbl[i].ser_dump_ser_stat` → `ser_dump_ser_stat()`

**函数签名**：`void mt7990_dump_ser_stat(struct _RTMP_ADAPTER *ad, UINT8 dump_all)` (line 375)

**寄存器列表**（通过`MAC_IO_READ32`读取）：

| 序号 | 名称 | 宏定义来源 |
|------|------|-----------|
| 1 | SER_STATUS | `WF_SW_DEF_CR_SER_STATUS_ADDR` — 边界，mt7990_coda |
| 2 | SER_PLE_ERR | `WF_SW_DEF_CR_PLE_STATUS_ADDR` — 边界 |
| 3 | SER_PLE_ERR_1 | `WF_SW_DEF_CR_PLE1_STATUS_ADDR` — 边界 |
| 4 | SER_PLE_ERR_AMSDU | `WF_SW_DEF_CR_PLE_AMSDU_STATUS_ADDR` — 边界 |
| 5 | SER_PSE_ERR | `WF_SW_DEF_CR_PSE_STATUS_ADDR` — 边界 |
| 6 | SER_PSE_ERR_1 | `WF_SW_DEF_CR_PSE1_STATUS_ADDR` — 边界 |
| 7 | SER_LMAC_WISR6_B0 | 边界 |
| 8 | SER_LMAC_WISR6_B1 | 边界 |
| 9 | SER_LMAC_WISR6_B2 | 边界 |
| 10 | SER_LMAC_WISR7_B0 | 边界 |
| 11 | SER_LMAC_WISR7_B1 | 边界 |
| 12 | SER_LMAC_WISR7_B2 | 边界 |
| 13 | SER_WFDMA_ERR | 边界 |

**DMA寄存器**（无条件dump，不检查是否为零）：

| 序号 | 名称 | 说明 |
|------|------|------|
| 1 | WF_MCU_WA_CIRQ_IRQ_MASK | WM→WA中断掩码 |
| 2 | WM2WA_ACTION | WM→WA动作 |
| 3 | WF_MCU_WA_CIRQ_IRQ_SOFT | WM→WA软中断 |
| 4 | WA_SER_STEP | WA SER步骤 |
| 5 | CONN_MCU_CIRQ_IRQ_MASK | WA→WM中断掩码 |
| 6 | WA2WM_ACTION_ADDR | WA→WM动作 |
| 7 | CONN_MCU_CIRQ_IRQ_SOFT | WA→WM软中断 |
| 8 | WF_WFDMA_MCU_DMA0_MCU_INT_ENA | Host→WM中断使能 |
| 9 | WF_WFDMA_MCU_DMA0_MCU_INT_STA | Host→WM中断状态 |
| 10 | WF_WFDMA_HOST_DMA0_MCU2HOST_SW_INT_ENA | WM→Host软件中断使能 |
| 11 | WF_WFDMA_HOST_DMA0_HOST_INT_ENA | WM→Host中断使能 |
| 12 | WF_WFDMA_HOST_DMA0_HOST_INT_STA | WM→Host中断状态 |
| 13 | WF_WFDMA_HOST_DMA0_MCU2HOST_SW_INT_STA | WM→Host软件中断状态 |

**条件编译分支**：
```c
if (MTK_REV_ET(ad, MT7990, MT7990E1)) {
    war_list = war_list_e1;  // 空数组
} else {
    war_list = war_list_e2;  // 空数组
}
```
`#define MTK_REV_ET(_pAd, _chip, _rev)` (rtmp_chip.h:166)
- 两个war_list都是空数组，dump_all时仅打印`en_mask`（未初始化，为0）
- TODO标记`WF_SW_DEF_HWITS_WAR_EN_MASK`未定义（line 454注释）

---

### 调用链6：`mt7990_fe_reset()` — FE复位 (仅 `#ifdef MTK_FE_RESET_RECOVER`)

**入口**：`ser_mngr.c` line 822-823 → `ser_tbl[i].fe_fe_reset` → `mt7990_fe_reset()`

**函数签名**：`void mt7990_fe_reset(struct ser_cb_t *ser_cb)` (line 477)

**状态机**：
```
event == SER_FE_STOP (0xffff0000) → asic_ser_handler(SER_ACTION_SET_TRAFFIC, 0)
    ├─成功 → ser_ack_event(FE_WIFI_TARFFIC_DONE)
    └─失败 → ser_ack_event(FE_WIFI_TARFFIC_DONE_FAIL)

event == SER_FE_START (0xffff0001) → asic_ser_handler(SER_ACTION_SET_TRAFFIC, 1)
    └─失败 → 仅打印错误日志（不通知FE）
```

**注意**：两个`if`没有`else if`，理论上两个都能执行，但`event`是单一值所以只会中一个。

---

### 调用链7：`mt7990_fe_wdma_reset()` — FE WDMA复位 (仅 `#ifdef MTK_FE_RESET_RECOVER`)

**入口**：`ser_mngr.c` line 824-825 → `ser_tbl[i].fe_fe_wdma_reset` → `mt7990_fe_wdma_reset()`

**函数签名**：`void mt7990_fe_wdma_reset(struct ser_cb_t *ser_cb)` (line 512)

**代码**：仅当 `event == SER_FE_STOP` 时调用`UniCmdSER()`触发Ethernet handler恢复。

---

## 3. 条件编译表

| 宏 | 影响范围 | 当前配置状态 |
|----|---------|------------|
| `MT7990` | 整个文件 | 编译开关 |
| `MT7992` | 整个文件 | 编译开关 |
| `ERR_RECOVERY` | 所有函数体 | 开启 |
| `CONFIG_ATE` | `ser_1_0_v1`中ATE检查 | 未知 |
| `MTK_FE_RESET_RECOVER` | `STOP_IDLE_DONE`/`STOP_PDMA0_PRE`/`STOP_PDMA0` 及 `fe_reset`/`fe_wdma_reset` | 开启 |
| `WF_RESET_SUPPORT` | `ser_0_5_v1`中实际复位逻辑 | 未知 |

---

## 4. 函数指针表

### `asic_ser_handler` — 关键ops指针

**定义**：`hw_ctrl/cmm_asic.c:4020`
```c
INT asic_ser_handler(struct _RTMP_ADAPTER *ad, u32 action, u32 status)
{
    RTMP_ARCH_OP *arch_ops = hc_get_arch_ops(ad->hdev_ctrl);
    if (arch_ops->ser_handler)
        return arch_ops->ser_handler(ad, action, status);
    AsicNotSupportFunc(ad, __func__);
    return NDIS_STATUS_FAILURE;
}
```
- `arch_ops->ser_handler` — 边界，各芯片具体实现
- 若为NULL，返回失败但不崩溃

### SER函数指针表 `ser_tbl[]`（定义在 `ser_mngr.c:33-76`）

```c
static struct ser_tbl_t ser_tbl[] = {
#ifdef MT7990
    {
        .chip_id = 0x7990,
        .ser_1_0 = mt7990_ser_1_0_v1,
        .ser_0_5 = mt7990_ser_0_5_v1,
        .ser_0_0 = mt7990_ser_0_0_v1,
        .ser_dump_ser_stat = mt7990_dump_ser_stat,
        .fe_fe_reset = mt7990_fe_reset,        // MTK_FE_RESET_RECOVER
        .fe_fe_wdma_reset = mt7990_fe_wdma_reset, // MTK_FE_RESET_RECOVER
        .ser_10_0 = mt7990_ser_10_0_v1,
    },
#endif
    // MT7992类似...
};
```

### `tm_init`/`tm_exit` — 间接调用

```c
// tm.c:174
INT tm_init(RTMP_ADAPTER *pAd) {
    tm_qm_ops = PD_GET_TM_QM_OPS(pAd->physical_dev);
    ret = tm_qm_ops->init(pAd);  // 边界：通过ops指针调用
}

// tm.c:189
INT tm_exit(RTMP_ADAPTER *pAd) {
    tm_qm_ops = PD_GET_TM_QM_OPS(pAd->physical_dev);
    ret = tm_qm_ops->exit(pAd);  // 边界：通过ops指针调用
}
```

---

## 5. 关键常量和宏定义位置

| 常量/宏 | 值 | 定义位置 |
|---------|-----|---------|
| `SER_LV_1_0_TIMEOUT` | 5000 (5s) | `ser_mngr.h:39` |
| `SER_LV_1_0_STATE_STOP_IDLE` | 0 | `ser_mngr.h:54` → `ERR_RECOV_STAGE_STOP_IDLE` → `hw_ctrl.h:908` |
| `SER_LV_1_0_EVT_STOP_PDMA` | `ERROR_DETECT_STOP_PDMA` | `ser_mngr.h:67` → 边界 |
| `SER_LV_1_0_EVT_RESET_DONE` | `ERROR_DETECT_RESET_DONE` | `ser_mngr.h:68` → 边界 |
| `SER_LV_1_0_EVT_RECOVERY_DONE` | `ERROR_DETECT_RECOVERY_DONE` | `ser_mngr.h:69` → 边界 |
| `SER_LV_1_0_EVT_N9_NORMAL_STATE` | `ERROR_DETECT_N9_NORMAL_STATE` | `ser_mngr.h:70` → 边界 |
| `MCU_INT_PDMA0_STOP_DONE` | `BIT(0)` | `mt_hif_pci.h:31` |
| `MCU_INT_PDMA0_INIT_DONE` | `BIT(1)` | `mt_hif_pci.h:32` |
| `MCU_INT_PDMA0_RECOVERY_DONE` | `BIT(3)` | `mt_hif_pci.h:34` |
| `FE_WIFI_RESET_DONE` | `BIT(11)` | `mt_hif_pci.h:35` |
| `FE_WIFI_TARFFIC_DONE` | `BIT(12)` | `mt_hif_pci.h:36` |
| `FE_WIFI_TARFFIC_DONE_FAIL` | `BIT(13)` | `mt_hif_pci.h:37` |
| `FE_WIFI_WDMA_FAIL_RESET` | `BIT(14)` | `mt_hif_pci.h:38` |
| `SER_ACTION_IO_SWITCH` | 0 | `ser_cmm.h:22` |
| `SER_ACTION_INT_TO_MCU` | 1 | `ser_cmm.h:23` |
| `SER_ACTION_SET_DMA_TK` | 2 | `ser_cmm.h:24` |
| `SER_ACTION_L1_START_END` | 6 | `ser_cmm.h:28` |
| `SER_ACTION_SET_TRAFFIC` | 7 | `ser_cmm.h:29` |
| `SER_TIME_ID_{T0..T7}` | 0-7 | `hw_ctrl.h:303-311` |
| `UNI_SER_ACTION_SET_TRIGGER` | `BIT(3)` | `mt_cmd.h:6712` |
| `SER_SET_ETH_HANDLER_RECOVER` | 8 | `mt_cmd.h:6737` |
| `SER_FE_STOP` | `0xffff0000` | `mt_cmd.h:6741` |
| `SER_FE_START` | `0xffff0001` | `mt_cmd.h:6742` |
| `fRTMP_ADAPTER_START_UP` | `0x10000000` | `rtmp_def.h:269` |
| `fRTMP_ADAPTER_MCU_SEND_IN_BAND_CMD` | `0x01000000` | `rtmp_def.h:264` |
| `MT_WM_WDT_INT` | `0x40000000` | 局部宏，ser_0_5函数内 |
| `MT_WA_WDT_INT` | `0x80000000` | 局部宏，ser_0_5函数内 |
| `HAS_SER_LV_1_0_EVT(event)` | 事件掩码验证 | `ser_mngr.h:77-87` |

---

## 6. 边界标记表

| 函数/宏 | 文件 | 边界类型 |
|---------|------|---------|
| `WF_SW_DEF_CR_*` | `mt7990_coda/wf_cr_sw_def.h` | **有源码** — chip级CR定义 |
| `chip/mt7990_cr.h` | chip级头文件 | **有源码** — CR操作 |
| `ERROR_DETECT_*` | FW/MCU固件 | **有源码** — FW事件定义 |
| `arch_ops->ser_handler` | 各芯片具体实现 | **有源码** — 函数指针 |
| `tm_qm_ops->init/exit` | tasklet/qm模块 | **函数指针** — 间接调用 |
| `MAC_IO_READ32` | 硬件层 | **边界** — MMIO读写 |
| `RTMPInitTimer/RTMPSetTimer` | OS层 | **边界** — 内核定时器 |
| `RtmpusecDelay` | OS层 | **边界** — 延时 |
| `NdisGetSystemUpTime` | OS层 | **边界** — 系统时间 |
| `UniCmdSER` | FW命令接口 | **边界** — 通过HWCTRL发往MCU |
| `wf_reset_func` | `hw_ctrl.c:1128` | **边界** — 网络接口关闭+复位 |
| `call_netdevice_notifiers` | 内核 | **边界** — 网络事件通知 |
| `UpdateBeaconHandler` | AP管理 | **边界** — Beacon更新 |
| `ba_refresh_bar_all` | BA管理 | **边界** — BAR帧发送 |

---

## 7. 返回值处理情况

| 函数 | 返回值 | 是否检查 | 说明 |
|------|--------|---------|------|
| `ser_get_all_pAd_by_chipid_hwid()` | int (pAd_num) | [正确] | `pAd_num==0`时return |
| `asic_ser_handler(SER_ACTION_L1_START_END, 1)` | INT | [错误] 忽略 | line 74 — L1 START |
| `ser_get_time()` | UINT32 | [错误] 忽略 | 时间戳，可接受 |
| `RTMPInitTimer()` | 无 | N/A | void |
| `RTMPSetTimer()` | 无 | N/A | void |
| `tm_exit(pAd)` | INT | [错误] 忽略 | line 100 — tasklet退出 |
| `ser_ack_event()` | void | N/A | void |
| `asic_ser_handler(SER_ACTION_IO_SWITCH, 0/1)` | INT | [错误] 忽略 | lines 113/122 |
| `qm_exit_perband(pAd)` | INT | [错误] 忽略 | line 172 |
| `asic_ser_handler(SER_ACTION_SET_DMA_TK, 0)` | INT | [正确] | line 175 — ret检查 |
| `asic_ser_handler(SER_ACTION_SET_DMA_TK, 1)` | INT | [错误] 忽略 | line 182 |
| `qm_init_perband(pAd)` | INT | [错误] 忽略 | line 188 |
| `tm_init(pAd)` | INT | [错误] 忽略 | line 189 |
| `ser_ack_event(...)` | void | N/A | void |
| `_ser_dump_timelog()` | UINT8 | [正确] | 检查返回值打印错误 |
| `asic_ser_handler(SER_ACTION_L1_START_END, 0)` | INT | [错误] 忽略 | line 289 |
| `RTMPReleaseTimer()` | 无 | N/A | void |
| `UniCmdSER()` | INT32 | [错误] 忽略 | lines 325/530 |
| `asic_ser_handler(SER_ACTION_SET_TRAFFIC, 0/1)` | INT | [正确] | line 495/505 — fe_reset |

---

## 8. 静默错误和风险

| 行号 | 位置 | 风险 |
|------|------|------|
| 74 | `ser_1_0_v1` STOP_IDLE | `asic_ser_handler(L1_START_END,1)`返回值未检查，MMIO可能未生效 |
| 100 | `tm_exit()`返回值未检查 | tasklet可能未正常退出 |
| 113,122 | `asic_ser_handler(IO_SWITCH)`返回值未检查 | MMIO可能未正确开关 |
| 172 | `qm_exit_perband()`返回值未检查 | 队列可能未正常退出 |
| 182 | `asic_ser_handler(SET_DMA_TK,1)`返回值未检查 | DMA可能未重新打开 |
| 188-189 | `qm_init_perband/tm_init()`返回值未检查 | 队列/tasklet可能未正确初始化 |
| 289 | `asic_ser_handler(L1_START_END,0)`返回值未检查 | L1结束通知可能失败 |
| 325 | `UniCmdSER()`返回值未检查 | ETH handler恢复命令可能未送达 |
| 470 | `dump_ser_stat` DMA CR读取 | 所有寄存器读取均为无条件，不检查MAC_IO_READ32返回值 |
| 526-530 | `fe_wdma_reset` | 只有`SER_FE_STOP`处理，`SER_FE_START`不处理任何事 |

---

## 9. 锁分析

| 锁 | 类型 | 位置 | 说明 |
|----|------|------|------|
| `_ser_ctrl->ser_lock` | NDIS_SPIN_LOCK | `ser_mngr.c:99-101` | 保护`ser_func_state` |
| `_ser_ctrl->event_q_lock` | NDIS_SPIN_LOCK | `ser_mngr.c:112-118` | 保护事件队列 |
| `_ser_ctrl->cb_lsit_lock` | NDIS_SPIN_LOCK | `ser_mngr.c:180-196`保护ser_cb链表 |

**注意**：`ser_mngr.h:147` 拼写错误 `cb_lsit_lock` → 应为 `cb_list_lock`

**在chip级文件中**：
- 无显式锁操作。所有锁都在`ser_mngr.c`的公共SER管理器中
- `ser_tans_ser_state()` 内部使用`cb_lsit_lock`保护状态变更

---

## 10. 内存管理

| 操作 | 位置 | 类型 |
|------|------|------|
| `pAd_list[MAX_NUM_OF_INF]` | 所有函数 | 栈上数组，无动态分配 |
| `pSerTimes = &ser_cb->ser_times[0]` | `ser_1_0_v1` | 指向外部结构体成员 |
| `ser_cb->ser_timer` | `ser_1_0_v1` | 嵌入在`ser_cb_t`中的定时器 |
| `os_zero_mem(pSerTimes, ...)` | line 77 | 清零时间戳 |

---

## 11. 循环分析

| 位置 | 循环 | 说明 |
|------|------|------|
| lines 89-94 | `for (i=0; i<pAd_num; i++)` | 清除所有pAd标志 |
| lines 96-102 | `for (i=0; i<pAd_num; i++)` | 退出所有pAd的任务 |
| lines 111-115 | `for (i=0; i<pAd_num; i++)` | 禁用所有pAd的MMIO |
| lines 119-123 | `for (i=0; i<pAd_num; i++)` | 重新启用所有pAd的MMIO |
| lines 168-173 | `for (i=0; i<pAd_num; i++)` | 退出所有pAd的队列管理 |
| lines 184-191 | `for (i=0; i<pAd_num; i++)` | 重新初始化队列和tasklet |
| lines 192-198 | `for (i=0; i<pAd_num; i++)` | 恢复所有pAd标志 |
| lines 257-276 | `for (i=0; i<pAd_num; i++)` | 发送BAR，更新Beacon |

**注意**：`pAd_num` 由 `ser_get_all_pAd_by_chipid_hwid()` 返回，上限受`MAX_NUM_OF_INF`限制

---

## 12. `mt7990_ser.c` vs `mt7992_ser.c` 差异

两个文件除了芯片名外**完全一致**：
- 函数名：`mt7990_*` / `mt7992_*`
- `#ifdef MT7990` / `#ifdef MT7992`
- `MTK_REV_ET(ad, MT7990, MT7990E1)` / `MTK_REV_ET(ad, MT7992, MT7992E1)`
- include路径相同结构

---

## 13. 先前仓库记录关联点

| 之前记录 | 对应代码位置 |
|---------|------------|
| "复位路径被废弃" | 若`MTK_FE_RESET_RECOVER`未定义，`STOP_PDMA0`中`ret`非零时的notify_fe路径不生效 |
| "`#if 0`禁用" | 本次文件**未发现**`#if 0`块，但`dump_ser_stat`中line 454的`HWITS_WAR_EN_MASK`被注释掉 |
| "函数指针未初始化" | `ser_mngr.c:831-836`有`_ser_handler==NULL`检查，若ser_tbl中对应项为NULL会报错 |

---

## 14. 汇总统计

| 类别 | 数量 |
|------|------|
| **总调用链** | 7条（ser_1_0_v1的每个state视为子链） |
| **涉及文件** | 12+ 个 |
| `mt7990_ser.c` 行数 | 538行 |
| `mt7992_ser.c` 行数 | 536行 |
| **ser_mngr.c** | 959行 |
| **ser_mngr.h** | 210行 |
| **ser_cmm.h** | 33行 |
| **hw_ctrl.h** | 1024行 |
| **条件编译分支** | `MT7990` / `MT7992` / `ERR_RECOVERY` / `CONFIG_ATE` / `MTK_FE_RESET_RECOVER` / `WF_RESET_SUPPORT` |
| **函数指针** | `arch_ops->ser_handler`, `tm_qm_ops->init/exit`, `ser_tbl[i].*` |
| **未检查返回值** | 14处（详见第7节） |
| **静默错误** | 8处（详见第8节） |
| **外部边界** | ~15处（闭源CR定义、FW事件、内核API、物理设备操作） |
| **递归调用** | `ser_1_0_v1` 内部最多3级递归：STOP_IDLE→自身, STOP_PDMA0_PRE→自身, WAIT_N9_NORMAL→EVENT_REENTRY→自身 |

## 15. 附加文件：同一目录

存在同名副本于 `mt_hwifi` 目录：
- `package/mtk/drivers/mt_hwifi/src/mt_wifi/chip/mt7990/mt7990_ser.c`
- `package/mtk/drivers/mt_hwifi/src/mt_wifi/chip/mt7992/mt7992_ser.c`

这两个文件不在本次追溯范围内，但若 `HWIFI_SUPPORT` 定义启用，可能需要同步检查。
