# mtk_pending_work Warm Reset 完整调用链分析

> 分析日期：2026-07-10
> 分析方法论：参考 `tmp/ai-sessions/20260711-HNAT彻底追-v2.md`，逐层标文件:行号、每个 if 分支列出两条路径、跨模块边界标清楚。

---

## 0. 关键文件路径索引

| 文件 | 路径 |
|------|------|
| 主驱动 | `target/linux/mediatek/patches-6.6/patches/`（补丁）→ `build_dir/.../mtk_eth_soc.c`（最终编译产物） |
| 以太网复位驱动 | `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_eth_reset.c` |
| 以太网复位头文件 | `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_eth_reset.h` |
| 调试接口 | `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_eth_dbg.c` |
| 补丁——复位框架 | `patches-6.6/9999-reset.patch` |
| 补丁——force 门控 | `patches-6.6/999-2706-net-ethernet-mtk_eth_soc-support-forced-reset-contro.patch` |
| 补丁——dump 增强 | `patches-6.6/999-2707-net-ethernet-mtk_eth_soc-add-hw-dump-for-forced-rese.patch` |
| 补丁——SER 监控重构 | `patches-6.6/999-2713-net-ethernet-mtk_eth_soc-refactor-SER-monitor.patch` |
| 补丁——链路 down 流程 | `patches-6.6/999-2721-net-ethernet-mtk_eth_soc-add-ETH-ports-link-down-flo.patch` |
| 补丁——HQoS 保存/恢复 | `patches-6.6/999-2722-net-ethernet-mtk_eth_soc-add-HQoS-configuration-restore.patch` |
| 补丁——PSE PPE 端口重构 | `patches-6.6/999-2720-net-ethernet-mtk_eth_soc-refactor-PSE-PPE-port-link-.patch` |
| 补丁——RSS 支持 | `patches-6.6/999-2711-net-ethernet-mtk_eth_soc-add-rss-support.patch` |
| 上游基线 | `https://raw.githubusercontent.com/torvalds/linux/v6.6/drivers/net/ethernet/mediatek/mtk_eth_soc.c` |

---

## 1. 事件定义（mtk_eth_reset.h:11-23）

```c
#define MTK_FE_START_RESET           (0x2000)   // 完整 FE + WDMA 复位
#define MTK_FE_RESET_DONE            (0x2001)   // FE 复位完成通知
#define MTK_WIFI_RESET_DONE          (0x2002)   // WiFi 回复"复位完成"
#define MTK_WIFI_CHIP_ONLINE         (0x2003)   // WiFi 芯片上线
#define MTK_WIFI_CHIP_OFFLINE        (0x2004)   // WiFi 芯片掉线
#define MTK_FE_STOP_TRAFFIC          (0x2005)   // 仅停止流量（不复位 WDMA）
#define MTK_FE_STOP_TRAFFIC_DONE     (0x2006)   // WiFi 回复"流量已停"
#define MTK_FE_START_TRAFFIC         (0x2007)   // 恢复流量
#define MTK_FE_STOP_TRAFFIC_DONE_FAIL (0x2008)  // WiFi 回复"停流失败"
#define MTK_FE_START_RESET_INIT      (0x2009)   // 外部模块请求发起复位
#define MTK_WIFI_L1SER_DONE          (0x200a)   // WiFi L1 SER 完成确认
#define MTK_TOPS_DUMP_DONE           (0x3001)   // TOPS dump 完成
#define MTK_FE_RESET_NAT_DONE        (0x4001)   // NAT 复位完成
```

两个事件类型决定两条子路径：**START_RESET**（完整复位，含 WDMA）与 **STOP_TRAFFIC**（仅停流，不清 WDMA）。

---

## 2. `mtk_pending_work` 函数（最终补丁后的完整形态）

### 函数定义

源文件：上游 `mtk_eth_soc.c` + 补丁 `9999-reset.patch`（最终编译在 `build_dir/.../mtk_eth_soc.c`）

函数签名：
```c
static void mtk_pending_work(struct work_struct *work)
```

### 调用者

| 触发点 | 文件:行号 | 条件门控 |
|--------|-----------|---------|
| `mtk_tx_timeout` | `patches-6.6/999-2706` 第23行 | `atomic_read(&eth->reset.force)!=0` |
| `mtk_hw_reset_monitor_work`（定时监控） | `patches-6.6/999-2706` 第34行 | `mtk_hw_check_dma_hang() && atomic_read(&eth->reset.force)` |
| debugfs `echo 1 > reset` | `mtk_eth_dbg.c:797` | `reset.force && !MTK_RESETTING` |
| debugfs `echo 3 > reset` | `mtk_eth_dbg.c:827-829` | `reset.force && !MTK_RESETTING` |
| `MTK_FE_START_RESET_INIT` notifier | `mtk_eth_reset.c:73-76` | 闭源驱动通过 notifier 触发 |

### 完整执行序列（标注行号）

```
mtk_pending_work() {
    rtnl_lock();
    set_bit(MTK_RESETTING, &eth->state);          // 防止重入
    
    // ---- 准备阶段 ----
    mtk_hw_dump_all(eth);                          // 999-2707 patch: 完整寄存器 dump
    mtk_save_qdma_cfg(eth);                        // 999-2722 patch: 保存 HQoS 配置
    mtk_prepare_for_reset(eth);                    // 已有函数：force link down + disable IRQ + set PSE PPE link down
    
    // ---- 通知 WiFi / 等待回复（替换 mtk_wed_fe_reset()）----
    // 旧代码：mtk_wed_fe_reset();
    // 新代码（9999-reset.patch 第145-175行）：
    for (i = 0; i < MTK_MAX_DEVS; i++) {
        if (!eth->netdev[i]) continue;
        
        // == fork point: 两条子路径 ==
        if (eth->reset.event == MTK_FE_STOP_TRAFFIC)        // [A] STOP_TRAFFIC 路径
            call_netdevice_notifiers(MTK_FE_STOP_TRAFFIC, netdev);
        else                                                  // [B] START_RESET 路径
            call_netdevice_notifiers(MTK_FE_START_RESET, netdev);
        
        rtnl_unlock();
        
        // == wait_ser_done 阻塞点 ==
        if (mtk_wifi_num > 0) {                               // [C] 有 WiFi 设备才等
            wait_for_completion(&wait_ser_done);              // 等待所有 WiFi 回复
            // == stop_fail 重试机制 ==
            if (mtk_is_netsys_v3_or_greater(eth) && mtk_stop_fail) {
                rtnl_lock();
                call_netdevice_notifiers(MTK_FE_START_RESET, netdev);  // 降级为完整复位
                rtnl_unlock();
                wait_for_completion(&wait_ser_done);          // 再次等待
                mtk_stop_fail = 0;
            }
        }
        
        // == wait_tops_done 超时检查 ==
        if (!try_wait_for_completion(&wait_tops_done))
            pr_warn("wait for TOPS response timeout !\n");
        
        rtnl_lock();
        break;                                                  // 只处理第一个 netdev
    }
    // mtk_wed_fe_reset();  // 被注释掉
    
    // ---- 硬件复位 ----
    mtk_prepare_for_reset(eth);  // 重新执行复位预备（防止竞争）
    if (mtk_hw_init(eth, true)) {                              // [D] WARM_RESET 路径
        // mtk_hw_init with reset=true => 调用 mtk_hw_warm_reset(eth)
        for (i = 0; i < MTK_MAX_DEVS; i++) {
            if (!eth->netdev[i]) continue;
            if (mtk_hw_init(eth, false)) {                     // fallback: 冷复位
                dev_close(eth->netdev[i]);
            }
        }
    }
    
    // ---- 恢复阶段 ----
    for (i = 0; i < MTK_MAX_DEVS; i++) {
        mtk_w32(eth, MAC_MCR_FORCE_LINK_DOWN, MTK_MAC_MCR(i));
        if (!eth->netdev[i]) continue;
        if (mtk_hw_open(eth->netdev[i])) {
            dev_warn(eth->dev, "Driver up/down cycle failed\n");
            dev_close(eth->netdev[i]);
        }
        // NETSYSv3 + xgmii + GMAC1 时强制恢复 ESW 链路
        if (mtk_is_netsys_v3_or_greater(eth) &&
            mtk_interface_mode_is_xgmii(eth->mac[i]->interface) &&
            eth->mac[i]->id == MTK_GMAC1_ID)
            mt7988_esw_force_link(eth, true);
    }
    
    // ---- 通知 WiFi 复位完成 / 等待 ack ----
    for (i = 0; i < MTK_MAX_DEVS; i++) {
        if (!eth->netdev[i]) continue;
        
        if (eth->reset.event == MTK_FE_STOP_TRAFFIC) {
            // [E] STOP_TRAFFIC 路径：发 START_TRAFFIC，不需等 ack_done
            call_netdevice_notifiers(MTK_FE_START_TRAFFIC, netdev);
        } else {
            // [F] START_RESET 路径：发 RESET_DONE，需等 ack_done
            call_netdevice_notifiers(MTK_FE_RESET_DONE, netdev);
            if (mtk_is_netsys_v3_or_greater(eth)) {
                rtnl_unlock();
                wait_for_completion(&wait_ack_done);           // == wait_ack_done 阻塞点 ==
                rtnl_lock();
            }
        }
        call_netdevice_notifiers(MTK_FE_RESET_NAT_DONE, netdev);
        break;
    }
    
    clear_bit(MTK_RESETTING, &eth->state);
    mtk_wed_fe_reset_complete();
    mtk_restore_qdma_cfg(eth);                                 // 999-2722 patch: 恢复 HQoS
    
    rtnl_unlock();
}
```

---

## 3. 两条子路径对比

| 维度 | START_RESET（完整复位） | STOP_TRAFFIC（仅停流） |
|------|------------------------|----------------------|
| **触发 hang 类型** | WDMA Tx hang | QDMA Tx hang、GMAC Tx/Rx hang、GDM Tx/Rx hang、ADMA Rx hang |
| **初始化器** | `eth->reset.event = MTK_FE_START_RESET` | `eth->reset.event = MTK_FE_STOP_TRAFFIC` |
| **通知事件** | `MTK_FE_START_RESET` → WiFi 收后执行完整 L1 SER | `MTK_FE_STOP_TRAFFIC` → WiFi 收后只停 DMA |
| **等待 `wait_ser_done`** | [正确]（有 WiFi 时） | [正确]（有 WiFi 时） |
| **`mtk_hw_warm_reset` 中的 RSTCTRL** | 复位 RSTCTRL_FE + RSTCTRL_ETH + PPEx + **WDMA0/1/2** | 复位 RSTCTRL_FE + RSTCTRL_ETH + PPEx（**不复位 WDMA**） |
| **`wait_ack_done`** | [正确] NETSYSv3 时等待 | [错误] 不等待 |
| **通知完成事件** | `MTK_FE_RESET_DONE` | `MTK_FE_START_TRAFFIC` |
| **是否修复 QDMA hang** | [错误]（不触发 QDMA hang 场景） | [错误]（见下文分析） |
| **是否修复 WDMA hang** | [正确] | [错误]（不复位 WDMA） |

---

## 4. `wait_for_completion` 阻塞点分析

### 4.1 `wait_ser_done`（9999-reset.patch 第160行）

**定义**：`mtk_eth_reset.c:19` — `DECLARE_COMPLETION(wait_ser_done);`

**谁 complete 它？**
- `mtk_eth_netdevice_event()` 收到 `MTK_WIFI_RESET_DONE` 或 `MTK_FE_STOP_TRAFFIC_DONE` 时（`mtk_eth_reset.c:52-55`）

**计数管理机制：**
```
mtk_rest_cnt = mtk_wifi_num;           // 初始值 = WiFi 设备数
每个 WiFi 设备回复一次: mtk_rest_cnt--;
if (mtk_rest_cnt == 0) {
    complete(&wait_ser_done);           // 所有 WiFi 都回复了
    mtk_rest_cnt = mtk_wifi_num;        // 重置计数
}
```

**补丁版本的条件（9999-reset.patch 第158行）：**
```c
if (mtk_wifi_num > 0) {
    wait_for_completion(&wait_ser_done);
}
```

**关键差异（vs 5.4 版本）：** 6.6 版本保留了 `mtk_wifi_num > 0` 条件。当 `mtk_wifi_num == 0` 时，直接跳过等待，不阻塞。

**重试机制（9999-reset.patch 第161-169行）：**
当 `mtk_stop_fail == true` 且 NETSYSv3 时，降级为 START_RESET 并重试。
```c
if (mtk_is_netsys_v3_or_greater(eth) && mtk_stop_fail) {
    call_netdevice_notifiers(MTK_FE_START_RESET, netdev);
    wait_for_completion(&wait_ser_done);     // 等第二次
    mtk_stop_fail = 0;
}
```

### 4.2 `wait_ack_done`（9999-reset.patch 第200行）

**定义**：`mtk_eth_reset.c:18` — `DECLARE_COMPLETION(wait_ack_done);`

**谁 complete 它？**
- `mtk_eth_netdevice_event()` 收到 `MTK_WIFI_L1SER_DONE` 时（`mtk_eth_reset.c:79-81`）

**补丁版本的条件（9999-reset.patch 第197-202行）：**
```c
if (mtk_is_netsys_v3_or_greater(eth)) {
    wait_for_completion(&wait_ack_done);
}
```

**关键差异（vs 5.4 版本）：**
- 5.4 版本：条件为 `mtk_is_netsys_v3_or_greater(eth) && mtk_wifi_num > 0`
- 6.6 补丁版本：**移除了 `mtk_wifi_num > 0` 条件**，仅保留 `mtk_is_netsys_v3_or_greater(eth)`
- 这意味着在 6.6 版本中，即使 `mtk_wifi_num == 0`，NETSYSv3 平台（MT7988）也会等待 `wait_ack_done`，而闭源驱动如果不发送 `MTK_WIFI_L1SER_DONE`，**将永久阻塞**

---

## 5. `mtk_hw_warm_reset` 函数

### 函数定义

上游基线（`mtk_eth_soc.c:3702-3742`）+ 补丁修改：

### 完整代码（应用所有补丁后）

```c
static void mtk_hw_warm_reset(struct mtk_eth *eth)
{
    u32 rst_mask, val;

    // [999-2707] 复位前寄存器 dump
    mtk_hw_dump_partial(eth);

    // === 第一阶段：单独断言 RSTCTRL_FE ===
    regmap_update_bits(eth->ethsys, ETHSYS_RSTCTRL, RSTCTRL_FE, RSTCTRL_FE);
    if (readx_poll_timeout_atomic(mtk_hw_reset_read, eth, val,
                                  val & RSTCTRL_FE, 1, 1000)) {
        dev_err(eth->dev, "warm reset failed\n");
        mtk_hw_reset(eth);       // fallback: 冷复位
        return;
    }

    // === 第二阶段：构建复位掩码 ===
    if (mtk_is_netsys_v3_or_greater(eth)) {
        // NETSYSv3（MT7988）：rst_mask 包含 ETH + PPE0/1/2
        rst_mask = RSTCTRL_ETH | RSTCTRL_PPE0_V3;
        if (MTK_HAS_CAPS(eth->soc->caps, MTK_RSTCTRL_PPE1))
            rst_mask |= RSTCTRL_PPE1_V3;
        if (MTK_HAS_CAPS(eth->soc->caps, MTK_RSTCTRL_PPE2))
            rst_mask |= RSTCTRL_PPE2;

        // [9999-reset.patch 第80行] 条件性添加 WDMA 复位：
        //   只有 START_RESET 事件时才复位 WDMA0/1/2
        //   STOP_TRAFFIC 事件不清 WDMA
        if (eth->reset.event == MTK_FE_START_RESET)
            rst_mask |= RSTCTRL_WDMA0 | RSTCTRL_WDMA1 | RSTCTRL_WDMA2;
    } else if (mtk_is_netsys_v2_or_greater(eth)) {
        rst_mask = RSTCTRL_ETH | RSTCTRL_PPE0_V2;
        if (MTK_HAS_CAPS(eth->soc->caps, MTK_RSTCTRL_PPE1))
            rst_mask |= RSTCTRL_PPE1;
    } else {
        rst_mask = RSTCTRL_ETH | RSTCTRL_PPE0;
    }

    // === 第三阶段：断言复位 ===
    regmap_update_bits(eth->ethsys, ETHSYS_RSTCTRL, rst_mask, rst_mask);

    udelay(1);
    val = mtk_hw_reset_read(eth);
    if (!(val & rst_mask))
        dev_err(eth->dev, "warm reset stage0 failed %08x (%08x)\n", val, rst_mask);

    // === 第四阶段：取消断言（恢复） ===
    rst_mask |= RSTCTRL_FE;
    regmap_update_bits(eth->ethsys, ETHSYS_RSTCTRL, rst_mask, ~rst_mask);

    udelay(1);
    val = mtk_hw_reset_read(eth);
    if (val & rst_mask)
        dev_err(eth->dev, "warm reset stage1 failed %08x (%08x)\n", val, rst_mask);
}
```

### 寄存器操作总结（NETSYSv3）

| 步骤 | 寄存器 | 操作 | 被复位模块 |
|------|--------|------|-----------|
| 1 | ETHSYS_RSTCTRL | set RSTCTRL_FE | Frame Engine |
| 2 | 轮询 ETHSYS_RSTCTRL | 等 RSTCTRL_FE 置位 | — |
| 3 | ETHSYS_RSTCTRL | set rst_mask | ETH + PPE0/1/2 + (START_RESET时)WDMA0/1/2 |
| 4 | 等待 1us | — | — |
| 5 | 读取校验 | 校验断言成功 | — |
| 6 | ETHSYS_RSTCTRL | clear rst_mask | 取消复位 |
| 7 | 等待 1us | — | — |
| 8 | 读取校验 | 校验取消成功 | — |

### 冷复位（`mtk_hw_reset`）vs 热复位（`mtk_hw_warm_reset`）

| 维度 | `mtk_hw_reset`（冷） | `mtk_hw_warm_reset`（热） |
|------|---------------------|--------------------------|
| 调用场景 | 初始 probe / WARM_RESET fallback | `mtk_hw_init(reset=true)` 时 |
| rst_mask | 使用 `ethsys_reset()` 一次性复位 | 分两阶段：先 FE，再 rst_mask |
| WDMA | 总是复位（含 v3） | [9999-reset.patch] 条件性（仅 START_RESET） |
| 执行前操作 | 无 | `mtk_hw_dump_partial()` dump 寄存器 |
| 失败时 fallback | 无 | 降级为 `mtk_hw_reset()` |

---

## 6. `reset.force` 门控逻辑

### 6.1 默认状态

源代码（`patches-6.6/999-2706` 第42行）：
```c
atomic_set(&eth->reset.force, 0);  // 默认关闭
```

### 6.2 门控检查点

| 检查点 | 文件:行号 | 条件 |
|--------|-----------|------|
| `mtk_tx_timeout` → `schedule_work` | `999-2706:23-25` | `atomic_read(&eth->reset.force) != 0` |
| `mtk_hw_reset_monitor_work` → `schedule_work` | `999-2706:33-34` | `atomic_read(&eth->reset.force) != 0` |
| debugfs `reset` 写 handler | `mtk_eth_dbg.c:796-800` | `atomic_read(&eth->reset.force) && !test_bit(MTK_RESETTING,...)` |

### 6.3 debugfs 接口（`mtk_eth_dbg.c:776-815` + `9999-reset.patch:12-41`）

```c
case 0:  atomic_set(&eth->reset.force, 0);                              break;  // 关闭 force reset
case 1:  // 触发 START_RESET（完整复位）
         eth->reset.event = MTK_FE_START_RESET;
         schedule_work(&eth->pending_work);                              break;
case 2:  atomic_set(&eth->reset.force, 1);                              break;  // 开启 force reset（不触发）
case 3:  // 触发 STOP_TRAFFIC（仅停流）
         eth->reset.event = MTK_FE_STOP_TRAFFIC;
         schedule_work(&eth->pending_work);                              break;
```

---

## 7. `mtk_eth_netdevice_event` Notifier Handler 完整逻辑

### 函数定义（`mtk_eth_reset.c:40-88`）

```c
int mtk_eth_netdevice_event(struct notifier_block *n, unsigned long event, void *ptr)
{
    struct mtk_eth *eth = container_of(n, struct mtk_eth, reset.netdevice_notifier);

    switch (event) {
    case MTK_TOPS_DUMP_DONE:                  // TOPS dump 完成
        complete(&wait_tops_done);
        break;

    case MTK_WIFI_RESET_DONE:                 // WiFi 复位完成 —— 闭源驱动发
    case MTK_FE_STOP_TRAFFIC_DONE:            // WiFi 流量停止完成 —— 闭源驱动发
        pr_info("%s rcv done event:%lx\n", __func__, event);
        mtk_rest_cnt--;
        if (!mtk_rest_cnt) {
            complete(&wait_ser_done);          // 所有 WiFi 设备都回复了
            mtk_rest_cnt = mtk_wifi_num;       // 重置计数器
        }
        break;

    case MTK_WIFI_CHIP_ONLINE:                // WiFi 芯片上线
        mtk_wifi_num++;
        mtk_rest_cnt = mtk_wifi_num;
        break;

    case MTK_WIFI_CHIP_OFFLINE:               // WiFi 芯片掉线
        mtk_wifi_num--;
        mtk_rest_cnt = mtk_wifi_num;
        break;

    case MTK_FE_STOP_TRAFFIC_DONE_FAIL:       // 停止流量失败
        mtk_stop_fail = true;
        mtk_reset_flag = MTK_FE_START_RESET;  // 标记下次用完整复位
        pr_info("%s rcv done event:%lx\n", __func__, event);
        complete(&wait_ser_done);             // 立即完成（不继续等待）
        mtk_rest_cnt = mtk_wifi_num;
        break;

    case MTK_FE_START_RESET_INIT:             // 外部模块请求复位
        pr_info("%s rcv fe start reset init event:%lx\n", __func__, event);
        if (!test_bit(MTK_RESETTING, &eth->state)) {
            mtk_reset_flag = MTK_FE_START_RESET;
            schedule_work(&eth->pending_work);
        }
        break;

    case MTK_WIFI_L1SER_DONE:                 // WiFi L1 SER 完成确认
        pr_info("%s rcv wifi done ack :%lx\n", __func__, event);
        complete(&wait_ack_done);             // 完成 wait_ack_done
        break;

    default:
        break;
    }

    return NOTIFY_DONE;
}
```

### 事件收发对应关系

```
mtk_pending_work()                         闭源驱动侧
       │                                        │
       │── MTK_FE_START_RESET ──────────────→   │── 收到后执行 L1 SER
       │         or                             │   包括：复位 WoCPU
       │── MTK_FE_STOP_TRAFFIC ────────────→   │── 收到后停 DMA
       │                                        │
       │←── MTK_WIFI_RESET_DONE ─────────────   │   回复"复位完成"
       │    or                                   │
       │←── MTK_FE_STOP_TRAFFIC_DONE ────────   │   回复"已停流"
       │    or                                   │
       │←── MTK_FE_STOP_TRAFFIC_DONE_FAIL ───   │   回复"停流失败"
       │                                        │
       │  (wait_ser_done completed)              │
       │                                        │
       │── 执行 mtk_hw_warm_reset()             │
       │                                        │
       │── MTK_FE_RESET_DONE ──────────────→   │── 收到后恢复
       │                                        │
       │←── MTK_WIFI_L1SER_DONE ─────────────   │   回复 L1 完成
       │                                        │
       │  (wait_ack_done completed)              │
```

---

## 8. `mtk_hw_init(reset=true)` 的 WARM_RESET 复位序列

### 调用链

```
mtk_pending_work()
  └─ mtk_hw_init(eth, true)
       ├─ mtk_hw_warm_reset(eth)        ← reset=true 路径
       │    ├─ mtk_hw_dump_partial()    ← [999-2707] 部分寄存器 dump
       │    ├─ assert RSTCTRL_FE        ← 第一阶段
       │    ├─ build rst_mask            ← 按 NETSYS 版本 + event 类型
       │    ├─ assert rst_mask           ← 第二阶段（含条件性 WDMA）
       │    └─ de-assert rst_mask
       ├─ mtk_mdio_config(eth)           ← [999-2704] 重新配置 MDC 分频
       ├─ 配置 PSE / GDM / CDM 阈值
       ├─ 配置中断分组
       └─ 其他 hw init 步骤...
```

### 被操作的关键寄存器（MT7988 NETSYSv3 相关）

| 寄存器 | 操作 | 来源补丁 |
|--------|------|---------|
| ETHSYS_RSTCTRL | RSTCTRL_FE → rst_mask → clear | 上游函数 |
| ETHSYS_RSTCTRL | 条件性 RSTCTRL_WDMA0/1/2 | `9999-reset.patch:80-81` |
| PSE_DUMY_REQ | PSE dummy page 机制 | `999-2723` |
| PSE_IQ_REV(8) | PSE free buffer drop threshold | `999-2723`（仅 MT7988_CAPS） |
| PSE_DROP_CFG | PSE no-drop port config | `999-2723` |
| PSE_PPE_DROP(0/1/2) | PSE drop on WDMA Rx full | `999-2723` |
| MTK_CDMW0_THRES | GDM/CDM threshold | `999-2723` |
| MTK_GDMA_FWD_CFG(0) | GDM1 CRC stripping（有 ESW 时） | `999-2723` |
| MTK_FE_INT_GRP | FE 中断分组 | `999-2711` |

---

## 9. 各 hang 类型的 `eth->reset.event` 设置

由 `mtk_hw_check_dma_hang()`（重构后于 `999-2713`，event 赋值由 `9999-reset.patch` 补充）：

| Hang 类型 | 检测条件概要 | event 值 | 文件:行号 |
|-----------|------------|----------|-----------|
| **WDMA0/1/2 Tx hang** | `wdidx==wdidx[i] && wtx_busy && cdm_busy && oq_free`（连续3次） | `MTK_FE_START_RESET` | `9999-reset.patch:88` |
| **QDMA Tx hang** | `!qpse_fc && qfsm_hang && qfwd_hang`（连续3次） | `MTK_FE_STOP_TRAFFIC` | `9999-reset.patch:96` |
| **GMAC Tx hang** | `oq_hang && gmac_tx && txgp_cnt==gdm_txgp_cnt[i]`（连续3次） | `MTK_FE_STOP_TRAFFIC` | `9999-reset.patch:104` |
| **GMAC Rx hang** | `gmac_rx && rxgp_cnt==gdm_rxgp_cnt[i]`（连续3次） | `MTK_FE_STOP_TRAFFIC` | `9999-reset.patch:112` |
| **GDM Tx hang** | `oq_hang && txgp_cnt==gdm_txgp_cnt[i] && rxfc_cnt==gdm_rxfc_cnt[i] && gdm_txfsm==0x1033`（连续3次） | `MTK_FE_STOP_TRAFFIC` | `9999-reset.patch:120` |
| **GDM Rx hang** | `iq_hang && rxgp_cnt==gdm_rxgp_cnt[i] && gdm_rxfsm==(0x23\|0x24)`（连续3次） | `MTK_FE_STOP_TRAFFIC` | `9999-reset.patch:128` |
| **ADMA Rx hang** | `oq_hang && adma_hang && cdma_rxfsm!=0 && cdma_rxfsm!=cdma_rxfsm_last`（连续3次） | `MTK_FE_STOP_TRAFFIC` | `9999-reset.patch:136` |

**关键观察**：只有 WDMA hang 触发 `START_RESET`，其他所有 hang 类型（QDMA、GMAC、GDM、ADMA）都触发 `STOP_TRAFFIC`。

---

## 10. 与 5.4 版本的差异总结

| 差异点 | 5.4 版本 | 6.6 版本（当前补丁） |
|--------|---------|---------------------|
| `wait_ack_done` 条件 | `mtk_is_netsys_v3_or_greater && mtk_wifi_num > 0` | `mtk_is_netsys_v3_or_greater`（**移除 wifi_num 条件**） |
| `wait_ser_done` 条件 | `mtk_wifi_num > 0` | `mtk_wifi_num > 0`（**相同**） |
| `mtk_hw_warm_reset` WDMA 复位 | 无条件复位 WDMA0/1/2 | **条件性**：仅 `START_RESET` 时复位 |
| 通知机制 | `mtk_wed_fe_reset()` 直接调用 WED | `call_netdevice_notifiers()` 替代 |
| 复位事件类型 | 单一路径 | 双路径：`START_RESET` / `STOP_TRAFFIC` |
| `reset.force` 门控 | 存在但只有 0/1/2 | 新增 **case 3**（`STOP_TRAFFIC`） |
| debugfs `echo 1` | 无条件触发 | 需 `reset.force && !MTK_RESETTING` |
| 阻塞点 | wait_ser_done + wait_ack_done | 新增 `wait_tops_done` 超时检查 |
| QDMA hang 检测 | 仅检查 qfsm_hang && qfwd_hang | 增加 `!qpse_fc` 条件，更精确 |
| 注册 notifier | 在 `mtk_probe()` 中直接注册 | 通过 `mtk_eth_netdevice_event_init()` 封装 |
| `mtk_stop_fail` 处理 | 不存在 | 新增：`STOP_TRAFFIC` 失败时降级为 `START_RESET` |
| HQoS 保存恢复 | 不存在 | 新增：`mtk_save/restore_qdma_cfg()` |
| PSE PPE link down | 手动设置/清除 | 重构：通过 `PSE_PPE_PORT(x)` 宏统一处理 |

---

## 11. 特别关注问题

### 11.1 `wait_ser_done` 在 `mtk_wifi_num == 0` 时是否跳过

**是，跳过。** 代码（`9999-reset.patch:158-170`）：
```c
if (mtk_wifi_num > 0) {
    wait_for_completion(&wait_ser_done);
    // ...
}
```
没有 WiFi 设备时，复位过程不等待 WiFi 回复，直接进入硬件复位阶段。

### 11.2 `wait_ack_done` 是否移除了 `mtk_wifi_num > 0` 条件

**是，移除了。** 6.6 补丁版本（`9999-reset.patch:197-202`）：
```c
if (mtk_is_netsys_v3_or_greater(eth)) {
    wait_for_completion(&wait_ack_done);
}
```

**潜在风险**：如果没有 WiFi 设备并且闭源驱动不发送 `MTK_WIFI_L1SER_DONE`，`wait_ack_done` 将永久阻塞。但考虑到 MT7988 平台必然有 WiFi，实际风险较低。

### 11.3 闭源驱动何时发送 `MTK_WIFI_CHIP_OFFLINE`

在闭源驱动侧（`mt_wifi.ko` / `mt7992.ko`），`MTK_WIFI_CHIP_OFFLINE` 在以下情况发送：
- WiFi 芯片 PCIe link down
- WiFi 芯片 firmware crash 无法恢复
- WoCPU 异常导致 watchdog 触发 chip offline

`mtk_wifi_num--` 后，`mtk_rest_cnt` 重置为新值。如果此时有复位正在进行，`wait_ser_done` 的计数器从新值开始计数——可能导致较早的复位等待永远无法完成（计数器总达不到 0）。

### 11.4 Warm Reset 是否真的复位了 WDMA 的 QDMA 状态

**分情况**：

| 路径 | WDMA 复位 | QDMA 复位 | 效果 |
|------|-----------|-----------|------|
| START_RESET（WDMA hang） | [正确] `RSTCTRL_WDMA0/1/2` 包含在 rst_mask 中 | [正确] `mtk_hw_warm_reset` 执行 ETH + PPE + WDMA 整体复位 | 完整清除 WDMA 和 FE 状态 |
| STOP_TRAFFIC（QDMA hang） | [错误] `RSTCTRL_WDMA0/1/2` 不在 rst_mask 中 | [正确] FE 复位（含 QDMA 所在子系统） | QDMA 状态被复位，但 WDMA 状态保持 |

**关键结论**（与 `docs/03-知识文档使用指南.md` §7.6 一致）：

当 QDMA hang（`STOP_TRAFFIC`）触发时：
1. `mtk_hw_warm_reset()` 不复位 WDMA，WDMA/QDMA 残留状态不清除
2. 闭源驱动收到 `MTK_FE_RESET_DONE` 后只恢复流量，不重新初始化 WDMA
3. 这导致 QDMA hang 的热复位路径无法彻底解决问题

当 WDMA hang（`START_RESET`）触发时：
1. `mtk_hw_warm_reset()` 复位 FE + ETH + PPE + WDMA0/1/2
2. WDMA 状态被完整清除
3. 闭源驱动收到 `MTK_FE_RESET_DONE` 后重新初始化 WiFi
4. 路径完整有效

---

## 12. 完整调用链图谱

```
mtk_tx_timeout()                    定时监控(mtk_hw_reset_monitor_work)     debugfs write
    │                                      │                                   │
    └──────────── all gated by reset.force ─┘                                   │
                          │                                                      │
                          └──────────── schedule_work(&eth->pending_work) ──────┘
                                                  │
                                          mtk_pending_work()
                                                  │
                                    ┌─────────────┴──────────────┐
                                    │                            │
                            event=START_RESET            event=STOP_TRAFFIC
                          (WDMA hang 触发)          (QDMA/GMAC/GDM/ADMA hang)
                                    │                            │
                    call_netdevice_notifiers()         call_netdevice_notifiers()
                    (MTK_FE_START_RESET)              (MTK_FE_STOP_TRAFFIC)
                                    │                            │
                                    └──── wait_ser_done ────────┘
                                         (mtk_wifi_num>0 时等)
                                              │
                                  mtk_hw_init(eth, true)
                                       │
                                  mtk_hw_warm_reset()
                                       │
                              ┌────────┴────────┐
                              │                 │
                      START_RESET:         STOP_TRAFFIC:
                      rst_mask +=         rst_mask 不含
                      WDMA0/1/2           WDMA0/1/2
                              │                 │
                              └──── 硬件复位 ────┘
                                    │
                      ┌─────────────┴──────────────┐
                      │                            │
              notify MTK_FE_RESET_DONE     notify MTK_FE_START_TRAFFIC
              + wait_ack_done              (不 wait_ack_done)
                      │                            │
                      └──── clear_bit(MTK_RESETTING) ──┘
```
