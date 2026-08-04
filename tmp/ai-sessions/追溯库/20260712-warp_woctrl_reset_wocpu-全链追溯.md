# warp_woctrl_reset_wocpu 全链追溯报告

> 生成时间：2026-07-12
> 仓库根：`/home/rz/Openwrt Developer/0621V2-mt798x-6.6-mtwifi`
> HEAD：`ab83f212891e5c58f1907c8b45cd449fa30bc9cc` (branch: `tmp/v9.2-work`)
> 起点文件：`package/mtk/drivers/mt_wifi7/src/warp_driver/warp/mcu/warp_woctrl.c` 第226行
> 注意：用户指定的 `package/mtk/drivers/warp/src/mcu/mt_wifi7/warp_woctrl.c` 路径不存在（`warp/src/mcu/` 下无 `mt_wifi7/` 子目录），实际使用 mt_wifi7 版本

---

## 一、文件定位

`warp_woctrl.c` 在仓库中有 3 个副本：

| 路径 | 行数 | 特点 |
|------|------|------|
| `package/mtk/drivers/mt_wifi7/src/warp_driver/warp/mcu/warp_woctrl.c` | 492 | 有详细 rz 注释（第232-244行），当前分析目标 |
| `package/mtk/drivers/mt_hwifi/src/warp_driver/warp/mcu/warp_woctrl.c` | — | mt_hwifi 副本，代码相同但无 rz 注释 |
| `package/mtk/drivers/warp/src/mcu/warp_woctrl.c` | 480 | warp 旧版，无 rz 注释，内容有差异 |

---

## 二、起点函数：warp_woctrl_reset_wocpu

**文件**：`mt_wifi7/src/warp_driver/warp/mcu/warp_woctrl.c:226-275`
**签名**：`static int warp_woctrl_reset_wocpu(struct warp_entry *warp)`

### 源码逐行

```c
226: static int warp_woctrl_reset_wocpu(struct warp_entry *warp)
227: {
228:     int ret;
229:     struct device_node *node = of_find_compatible_node(NULL, NULL, WOCPU_DLM_DEV_NODE);
230:     struct reset_control *rst_warp = of_reset_control_get(node, "wocpu_rst");
231:
232:     if (IS_ERR(rst_warp)) {
233:         /* rz: v8.1 | log level fix | TL-7DR7230 v2
234:          * WARNING: fallback warp_wo_reset() only resets WOCPU core registers.
235:          * Does NOT clear WDMA/QDMA/PPE state. In QDMA hang scenarios this
236:          * fallback is INSUFFICIENT - QDMA hang continues after reset.
237:          * Root cause: repo DTS (files-6.6/ arch/arm64/.../mt7988a.dtsi)
238:          * replaces upstream wocpu_dlm node with wo_dlm0 that has NO resets
239:          * property. of_find_compatible_node(NULL,NULL,"mediatek,wocpu_dlm")
240:          * finds nothing. This is NOT a probe timing issue - it's permanent.
241:          * history: v5.2 改为 WARP_DBG_INF → 0621V2 回退 → v8.1 恢复
242:          * date: 2026-07-10
243:          * protect: merge=ours
244:          */
        warp_dbg(WARP_DBG_INF, "%s(): can't get reset control, rst_warp=%ld (using register reset instead)\
",
            __func__, PTR_ERR(rst_warp));
247:         return WARP_FAIL_STATUS;
248:     }
249:
250:     ret = reset_control_assert(rst_warp);
251:     if (ret) {
252:         warp_dbg(WARP_DBG_OFF, "%s(): unable to assert, ret:%d\n", __func__, ret);
253:         return WARP_FAIL_STATUS;
254:     }
255:
256:     warp_dbg(WARP_DBG_OFF, "%s(): wait for wocpu assert\n", __func__);
257:
258:     do {
259:         ret = reset_control_status(rst_warp);
260:     } while (ret <= 0);
261:
262:     warp_dbg(WARP_DBG_OFF, "%s(): wocpu is assert\n", __func__);
263:
264:     ret = reset_control_deassert(rst_warp);
265:     if (ret) {
266:         warp_dbg(WARP_DBG_OFF, "%s(): unable to deassert, ret:%d\n", __func__, ret);
267:         return WARP_FAIL_STATUS;
268:     }
269:
270:     /* clear fwdl parameter */
271:     warp_fwdl_clear(warp);
272:
273:     return WARP_OK_STATUS;
274: }
```

### 内部调用分析

| 调用 | 性质 | 展开/边界 |
|------|------|----------|
| `of_find_compatible_node(NULL, NULL, "mediatek,wocpu_dlm")` | 内核 OF API | 外部边界 |
| `of_reset_control_get(node, "wocpu_rst")` | 内核 reset control API | 外部边界 |
| `IS_ERR(rst_warp)` | 内核标准宏 | 外部边界 |
| `PTR_ERR(rst_warp)` | 内核标准宏 | 外部边界 |
| `reset_control_assert(rst_warp)` | 内核 reset control API | 外部边界 |
| `reset_control_status(rst_warp)` | 内核 reset control API | 外部边界 |
| `reset_control_deassert(rst_warp)` | 内核 reset control API | 外部边界 |
| `warp_fwdl_clear(warp)` | 同模块函数 | 展开追踪见下 |
| `warp_dbg(lev, fmt, args...)` | 调试打印宏 | 展开见 warp_utility.h:82-99 |

### 返回值分析（4个 return 点）

| 行号 | 返回值 | 含义 | 调用链上层处理 |
|------|--------|------|--------------|
| 247 | `WARP_FAIL_STATUS` (-1) | reset control 获取失败 | 传播到 warp_woctrl_enter_halt_state → 在 warp_woctrl_enter_state 中被静默检查 |
| 253 | `WARP_FAIL_STATUS` (-1) | assert 失败 | 同上 |
| 268 | `WARP_FAIL_STATUS` (-1) | deassert 失败 | 同上 |
| 273 | `WARP_OK_STATUS` (0) | 成功 | 状态机更新 |

---

## 三、宏展开

### WOCPU_DLM_DEV_NODE

**定义**：`mt_wifi7/src/warp_driver/warp/mcu/warp_woctrl.c:23`
```c
#define WOCPU_DLM_DEV_NODE "mediatek,wocpu_dlm"
```
同名宏定义在所有 `warp_woctrl.c` 副本及所有 regs 目录的 `warp_mt7988.c`、`warp_mt7986.c` 等文件中均有定义，值相同。

### WARP_FAIL_STATUS / WARP_OK_STATUS

**定义**：`mt_wifi7/src/warp_driver/warp/warp_utility.h:51-53`
```c
#define WARP_FAIL_STATUS (-1)
#define WARP_OK_STATUS (0)
#define WARP_ALREADY_DONE_STATUS (1)
```

### warp_dbg

**定义**：`mt_wifi7/src/warp_driver/warp/warp_utility.h:82-99`
```c
#ifdef CONFIG_WARP_DBG_SUPPORT
  #ifdef CONFIG_MULDF_HELPER
    #define warp_dbg(lev, fmt, args...) \
        do { if (lev <= warp_log_get()) { pr_info(fmt, ## args); muldf_print(...); } } while (0)
  #else
    #define warp_dbg(lev, fmt, args...) \
        do { if (lev <= warp_log_get()) pr_info(fmt, ## args); } while (0)
  #endif
#else
    #define warp_dbg(lev, fmt, args...)
#endif
```

### IS_WO_HOST_MODE

**定义**：`mt_wifi7/src/warp_driver/warp/mcu/warp_fwdl.h:24`
```c
#define IS_WO_HOST_MODE (wo_host_exist != NULL)
```
用于选择 host 模式或 mcu 模式的 fwdl ops。

### WED_HWRRO_MODE

**定义**：`mt_wifi7/src/warp_driver/warp/warp_cfg.h:128-131`
```c
#define WED_HWRRO_MODE_BYPASS 0
#define WED_HWRRO_MODE_KO 1
#define WED_HWRRO_MODE_WOCPU 2
#define WED_HWRRO_MODE 2
```

### WED_RX_HW_RRO_2_0

**定义**：`mt_wifi7/src/warp_driver/warp/warp_cfg.h:145-148`
```c
#if (defined(CONFIG_WARP_HW_RRO_WO) && defined(CFG_RX_HW_RRO_2_0) && CFG_RX_HW_RRO_2_0)
#define WED_RX_HW_RRO_2_0
#endif
```
控制 WOCPU HALT 路径。

---

## 四、被调用函数展开

### warp_fwdl_clear

**文件**：`mt_wifi7/src/warp_driver/warp/mcu/warp_fwdl.c:541-547`
```c
int warp_fwdl_clear(struct warp_entry *warp)
{
    struct woif_entry *woif = &warp->woif;
    struct warp_fwdl_ctrl *ctrl = &woif->fwdl_ctrl;
    return fwdl_ops->fwdl_clear(ctrl);
}
```
通过函数指针 `fwdl_ops->fwdl_clear` 调用。`fwdl_ops` 在 `warp_fwdl()` 中根据 `IS_WO_HOST_MODE` 选择。

**host 模式**：`warp_fwdl_clear_host_mode` (`warp_fwdl.c:463-466`)
```c
static int warp_fwdl_clear_host_mode(struct warp_fwdl_ctrl *ctrl) {
    ctrl->wo_host_exist = NULL;
    return 0;
}
```

**mcu 模式**：`warp_fwdl_clear_mcu_mode` (`warp_fwdl.c:454-459`)
```c
static int warp_fwdl_clear_mcu_mode(struct warp_fwdl_ctrl *ctrl) {
    if (ctrl->boot_setting.base_addr) {
        iounmap(ctrl->boot_setting.base_addr);
    }
    ctrl->boot_setting.base_addr = NULL;
    return 0;
}
```

**关键点**：`warp_fwdl_clear` 返回值始终为 0，但在 `warp_woctrl_reset_wocpu` 中**返回值未被检查**（第271行直接调用，忽略返回值）。

---

## 五、完整调用链

### 调用链编号-1：WiFi 驱动卸载/关闭路径（主要路径——触发 reset_wocpu）

```
RTMPDrvClose
  rtmp_init_inf.c:760
  -> rtmp_init_inf.c:991 hw_stop(pAd)
    -> hdev_ctrl.c:478 hw_stop(ad)
      -> hdev_ctrl.c:483 ctrl->hdev_ops->stop(ad)
        [函数指针] hwifi_ops.stop = hwifi_stop (hwifi_main.c:1730)
        -> hwifi_main.c:478 hwifi_stop(ad)
          -> hwifi_main.c:483 mac_dev->ops->stop(&mac_dev->hw)
            [函数指针] hw_ops.stop = connac_if_stop (connac_if.c:1283)
            -> connac_if.c:799 connac_if_stop(hw)
              -> connac_if.c:805 条件：mtk_idr_count > 0 则跳过
              -> connac_if.c:815 mtk_hdev_stop(hw_dev)
                [inline] mac_ops.h:132 mtk_hdev_stop(dev)
                  -> mac_ops.h:135 dev->dev_ops->stop(dev)
                    [函数指针] mac_ops.stop = mtk_ge_stop (mac_ops.c:376)
                    -> mac_ops.c:273 mtk_ge_stop(dev)
                      -> mac_ops.c:279 mtk_bus_stop_device(dev->bus_trans)
                        -> bus.c:291 mtk_bus_stop_device(trans)
                          -> bus.c:298 mtk_bus_dma_stop(trans)
                            [inline] bus.h:798 mtk_bus_dma_stop(trans)
                              -> bus.h:801 trans->dma_ops->stop(trans)
                                [函数指针] dma_ops.stop = wed_stop (mtk_wed.c:1375)
                                -> mtk_wed.c:1179 wed_stop(hw)
                                  条件分支：
                                    [A] !test_bit(HWIFI_STATE_RESET, &dev->state)
                                      -> mtk_wed.c:1186 warp_dma_handler(DISABLE)
                                      -> mtk_wed.c:1187 warp_ring_exit(hw)
                                        -> 跳转到调用链编号-2
                                    [B] test_bit(HWIFI_STATE_RESET, &dev->state)
                                      -> mtk_wed.c:1190 warp_reset_handler(hw, ...)
                                        -> 不触发 reset_wocpu（调用链编号-5）
```

### 调用链编号-2：warp_ring_exit 路径（触发 reset_wocpu）

```
warp_ring_exit  [EXPORT_SYMBOL — 符号边界，调用在外部模块]
  warp_main.c:1240/1285 warp_ring_exit(priv_data)
  -> warp_main.c:1258 warp_reset_hw(wed, WARP_RESET_INTERFACE)
    -> warp_hw.c:4465 warp_reset_hw(wed, reset_type)
      case WARP_RESET_INTERFACE:
        -> warp_hw.c:4495 cur_state = WO_STATE_WF_RESET  [直接覆写，绕过状态机]
        -> warp_hw.c:4496 reset_interface(wed, wdma)  [void 函数，返回值不传递]
          -> warp_hw.c:2253 reset_interface(wed, wdma)
            条件：WED_RX_HW_RRO_2_0 [当前配置：启用]
            [分支A] cur_state == WO_STATE_WF_RESET (第2273行):
              -> warp_hw.c:2275 warp_woctrl_enter_state(warp, WO_STATE_DISABLE)
              -> warp_hw.c:2276 warp_woctrl_enter_state(warp, WO_STATE_HALT)
                -> warp_woctrl.c:408 warp_woctrl_enter_state(warp, WO_STATE_HALT)
                  -> warp_woctrl.c:440 case WO_STATE_HALT:
                    -> warp_woctrl.c:440 warp_woctrl_enter_halt_state(warp)
                      -> warp_woctrl.c:350 warp_woctrl_reset_wocpu(warp)  [起点函数]
                      -> warp_woctrl.c:352 return ret
                  -> warp_woctrl.c:450-453
                    if (ret == WARP_OK_STATUS) 更新状态机
                    else 静默跳过（状态不更新，不打印错误）
              -> warp_hw.c:2279-2287 轮询 wo_heartbeat (5x10ms=50ms)
              -> warp_hw.c:2289-2292
                条件：heartbeat == 0 -> warp_wo_reset + warp_fwdl_clear
                条件：heartbeat != 0 -> 打印错误
            [分支B] else (第2297行):
              -> warp_hw.c:2299 warp_woctrl_enter_state(warp, WO_STATE_DISABLE)
              -> warp_hw.c:2301 warp_woctrl_enter_state(warp, WO_STATE_GATING)
```

### 调用链编号-3：warp_proxy HIF_EXIT 路径（触发 reset_wocpu）

```
client_handle(hook = WLAN_HOOK_HIF_EXIT)
  -> warp_proxy.c:698-699 (mt_wifi7 和 mt_hwifi 两副本相同)
    -> warp_ring_exit(ad) -> 调用链编号-2
```

### 调用链编号-4：SER 恢复路径（不触发 reset_wocpu）

```
warp_reset_handler(priv_data, ser_status)
  warp_main.c:1402
  case WIFI_ERR_RECOV_STOP_PDMA0:
    -> warp_main.c:1415 warp_reset_hw(wed, WARP_RESET_IDX_ONLY)
      -> warp_hw.c:4486 reset_rx_d_traffic(wed, reset_type)
        条件：WED_RX_HW_RRO_2_0
        -> warp_hw.c:2179 warp_woctrl_enter_state(warp, WO_STATE_SER_RESET)
          [SER_RESET 不调用 reset_wocpu]
        -> ... 各种 reset_* 调用 ...
        -> warp_hw.c:2243 warp_woctrl_exit_state(warp, WO_STATE_SER_RESET)
          -> warp_woctrl.c:466 warp_woctrl_exit_state(warp, state)
            state != WO_STATE_HALT
            -> warp_woctrl.c:490 warp_woctrl_enter_state(warp, prev_state)
              prev_state 是 ENABLE，回到 ENABLE
```

### 调用链编号-5：wed_stop SER 分支（不触发 reset_wocpu）

```
wed_stop(hw)
  mtk_wed.c:1179
  条件：test_bit(HWIFI_STATE_RESET, &dev->state)
    -> mtk_wed.c:1189-1190 (WARP_VERSION(3,0) <= 0x0301 = true)
      -> warp_reset_handler(hw, WIFI_ERR_RECOV_STOP_PDMA0)
        -> 调用链编号-4
```

---

## 六、所有返回值未被检查的点

| 位置 | 文件:行号 | 调用 | 影响 |
|------|----------|------|------|
| 状态机失败静默 | warp_woctrl.c:450-453 | if (ret == WARP_OK_STATUS) 更新状态 | 错误被静默消耗——不打印日志，不传播错误 |
| reset_interface HALT | warp_hw.c:2276 | warp_woctrl_enter_state(HALT) | 返回值完全忽略 |
| reset_interface DISABLE | warp_hw.c:2275 | warp_woctrl_enter_state(DISABLE) | 返回值完全忽略 |
| reset_interface 整体 | warp_hw.c:4496 | void 函数 | 返回值根本不返回 |
| warp_fwdl_clear | warp_woctrl.c:271 | warp_fwdl_clear(warp) | 返回值未检查（但当前实现始终返回0） |
| warp_reset_hw INTERFACE case | warp_hw.c:4493-4498 | 整个 case 不设置 ret | warp_reset_hw 返回初始值 0（成功） |

---

## 七、条件编译宏清单

| 宏名称 | 定义文件 | 出现位置 | 当前配置状态 |
|--------|---------|---------|-------------|
| `WED_RX_HW_RRO_2_0` | warp_cfg.h:147 | warp_woctrl.c:220/398, warp_hw.c:2178/2242/2272 | **启用** |
| `WED_HWRRO_MODE` | warp_cfg.h:131 | warp_woctrl.c:220-223/398-403 | **值=2(WOCPU)** |
| `WED_INTER_AGENT_SUPPORT` | warp_cfg.h:112 | warp_main.c:1242 | warp_ring_exit 整体控制 |
| `WED_HW_TX_SUPPORT` | warp_cfg.h:173 | warp_hw.c:2261 | 控制 wdma_pse_port_config_state |
| `WED_HW_RX_SUPPORT` | warp_cfg.h:177 | warp_hw.c:2304 | 控制 reset_wdma_tx |
| `WED_RX_D_SUPPORT` | warp_cfg.h:124 | warp_hw.c:4484 | 控制 reset_rx_d_traffic |
| `CONFIG_WARP_HW_RRO_WO` | — | warp_cfg.h:145 | WED_RX_HW_RRO_2_0 的前置条件 |
| `CONFIG_WARP_DBG_SUPPORT` | — | warp_utility.h:83 | 控制 warp_dbg 是否有效 |
| `CONFIG_MULDF_HELPER` | — | warp_utility.h:84 | 控制 muldf_print 调试输出 |

### warp_woctrl.c 内的条件编译分支

**第220-223行**（`warp_woctrl_send_msg_and_wait_cr` 内部消息发送方式）：
当前配置 WOCPU → `warp_woctrl_kickout` 分支编译。

**第398-403行**（sanity_check 中 GATING 状态检查）：
当前配置 WOCPU → 该块不编译，GATING 状态允许。

---

## 八、EXPORT_SYMBOL 符号边界

| 符号名 | 文件:行号 | 说明 |
|--------|----------|------|
| `warp_ring_exit` | warp_main.c:1285 | **符号边界**——被 mtk_pci/mt_wifi 等外部模块调用 |
| `warp_reset_handler` | warp.h:219（声明） | 被 mtk_wed.c 调用 |
| `wo_host_exist` | warp_fwdl.c:37 | 全局变量，控制 IS_WO_HOST_MODE |

---

## 九、锁/内存/循环边界

| 类型 | 位置 | 说明 |
|------|------|------|
| spinlock_t | warp_wo.h:39 | wo_ring_ctrl.lock |
| mutex_lock | mac_ops.c:218/253/275-276 | dev->mutex |
| do-while 循环 | warp_woctrl.c:258-260 | 等待 WOCPU assert |
| while 循环 | warp_hw.c:2279-2287 | 轮询 wo_heartbeat 5次/50ms |
| iounmap | warp_fwdl.c:456 | mcu 模式下清除 base_addr 映射 |

---

## 十、WO_STATE 状态枚举

定义在 `mt_wifi7/src/warp_driver/warp/mcu/warp_woif.h:73-81`：

| 值 | 名称 | 说明 |
|----|------|------|
| 0x0 | UNDEFINED | 未定义 |
| 0x1 | INIT | 初始化 |
| 0x2 | ENABLE | 启用（默认运行态） |
| 0x3 | DISABLE | 禁用 |
| 0x4 | HALT | **暂停——触发 reset_wocpu** |
| 0x5 | GATING | 门控（省电） |
| 0x6 | SER_RESET | SER 复位 |
| 0x7 | **WF_RESET** | **直接覆写使用，不在状态机中处理** |
| 0x8 | END | 结束 |

注意：WO_STATE_WF_RESET(0x7) 在 `warp_woctrl_state_to_string`（第25-49行）中无对应 case，也不会通过正常 `warp_woctrl_enter_state` 进入。它只在 warp_hw.c:4495 被直接覆写。

---

## 十一、状态机行为摘要

### warp_woctrl_enter_state 错误处理
```
switch(state):
    HALT -> enter_halt_state -> reset_wocpu
if (ret == WARP_OK_STATUS):
    prev_state = cur_state; cur_state = state;
// 失败时：状态不更新，错误不传播，无日志
```

### reset_interface 分支选择
- **分支A (WF_RESET)**：DISABLE → HALT → reset_wocpu → 轮询 heartbeat → warp_wo_reset
- **分支B (else)**：DISABLE → GATING

---

## 十二、关键发现摘要

1. **reset_wocpu 返回值在关键路径上被忽略**——warp_hw.c:2276 的 HALT 返回值未检查，且 reset_interface 是 void 函数
2. **DTS 问题导致 TL-7DR7230 v2 上 reset_wocpu 永久失败**——见 rz 注释 warp_woctrl.c:233-244
3. **错误使用 WARP_DBG_INF 级别打印**——可能在默认日志级别下不可见
4. **warp_wo_reset 寄存器 fallback 不完整**——不清除 WDMA/QDMA/PPE 状态
5. **WF_RESET 状态绕过状态机**——直接覆写 cur_state，不在 state_to_string 中处理
6. **涉及模块**：warp_driver / mt_wifi / wlan_hwifi / mt_hwifi / DTS / 内核 reset control
