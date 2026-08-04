# mtk_pending_work 全链追溯报告

> 起始文件：`target/linux/mediatek/patches-6.6/9999-reset.patch`
> 
> 基础内核版本：Linux v6.6
> 
> 目标平台：MT7988D + MT7992 (TL-7DR7230 v2)

---

## 调用链追溯说明

本报告从 `mtk_pending_work` 函数定义出发，逐行阅读函数体，遇被调用函数则追踪进入，记录：
- 调用链编号与入口
- 代码摘要与返回值处理
- 异常路径与关键变量
- 条件编译宏
- 函数指针/ops 展开
- EXPORT_SYMBOL 边界
- 锁/内存/循环边界行号

---

## 起点函数：mtk_pending_work

**文件**：`drivers/net/ethernet/mediatek/mtk_eth_soc.c`
**上游行号**：4107-4169（v6.6 上游内核）
**补丁文件**：`target/linux/mediatek/patches-6.6/9999-reset.patch`

### 函数原型

```c
static void mtk_pending_work(struct work_struct *work)
{
	struct mtk_eth *eth = container_of(work, struct mtk_eth, pending_work);
	unsigned long restart = 0;
	u32 val;
	int i;
```

### 初始化注册点

**文件**：`mtk_eth_soc.c` 第 4895 行（v6.6 上游）
```c
INIT_WORK(&eth->pending_work, mtk_pending_work);
```
在 `mtk_probe()` 函数中注册。

### 调度点（哪些路径会调用 schedule_work(&eth->pending_work)）

| 调度位置 | 文件 | 行号 | 触发条件 |
|---------|------|------|---------|
| `mtk_tx_timeout()` | `mtk_eth_soc.c:3410` | v6.6 | `eth->reset.force` 非零时（patch 999-2706 添加的判断） |
| `mtk_hw_reset_monitor_work()` - DMA hang 检测 | `mtk_eth_soc.c:4099` | v6.6 | DMA hang 检测 + `eth->reset.force` 非零时（patch 999-2706） |
| debugfs reset 命令 echo 1 或 3 | `mtk_eth_dbg.c:800-828` | patch 9999-reset | 用户手动触发 |


---

## 调用链编号-001

### mtk_pending_work → rtnl_lock()

**入口**：`mtk_eth_soc.c:4112` (upstream v6.6) → Linux 内核 RTNL 锁

**调用者代码摘要**：
```c
rtnl_lock();
```

**返回值处理**：无返回值（void 函数）。`rtnl_lock()` 获取 RTNL（Routing Netlink）互斥锁，如果锁被其他线程持有则睡眠等待。

**异常路径**：无——`rtnl_lock()` 不返回错误，总是获取锁后才返回。

**关键变量**：无

**符号边界**：内核 GPL 导出函数（`kernel/rtnetlink.c`）

**说明**：标准内核 API，不在此仓库中实现。跨模块边界。

---

## 调用链编号-002

### mtk_pending_work → set_bit(MTK_RESETTING, &eth->state)

**入口**：`mtk_eth_soc.c:4113` → Linux 内核 bitops API

**调用者代码摘要**：
```c
set_bit(MTK_RESETTING, &eth->state);
```

**返回值处理**：无

**异常路径**：无

**关键变量**：
- `MTK_RESETTING`: 枚举值，定义在 `mtk_eth_soc.h` 中
- `eth->state`: `unsigned long` 位图，跟踪以太网设备状态

**说明**：标准内核 API。设置 `MTK_RESETTING` 位表示设备正在重置中。
`mtk_start_xmit()` 中检查此位：`if (unlikely(test_bit(MTK_RESETTING, &eth->state))) goto drop;`——重置期间丢弃所有 TX 包。

**锁/内存**：第 4113 行——`set_bit` 是原子的。

---

## 调用链编号-003

### mtk_pending_work → mtk_prepare_for_reset(eth) [第一次调用]

**入口**：`mtk_eth_soc.c:4117` → `mtk_eth_soc.c:4076` (upstream v6.6)

**完整函数代码**（upstream v6.6, 4076-4105）：
```c
static void mtk_prepare_for_reset(struct mtk_eth *eth)
{
	u32 val;
	int i;

	/* set FE PPE ports link down */
	for (i = MTK_GMAC1_ID;
	     i <= (mtk_is_netsys_v3_or_greater(eth) ? MTK_GMAC3_ID : MTK_GMAC2_ID);
	     i += 2) {
		val = mtk_r32(eth, MTK_FE_GLO_CFG(i)) | MTK_FE_LINK_DOWN_P(PSE_PPE0_PORT);
		if (MTK_HAS_CAPS(eth->soc->caps, MTK_RSTCTRL_PPE1))
			val |= MTK_FE_LINK_DOWN_P(PSE_PPE1_PORT);
		if (MTK_HAS_CAPS(eth->soc->caps, MTK_RSTCTRL_PPE2))
			val |= MTK_FE_LINK_DOWN_P(PSE_PPE2_PORT);
		mtk_w32(eth, val, MTK_FE_GLO_CFG(i));
	}

	/* adjust PPE configurations to prepare for reset */
	for (i = 0; i < ARRAY_SIZE(eth->ppe); i++)
		mtk_ppe_prepare_reset(eth->ppe[i]);

	/* disable NETSYS interrupts */
	mtk_w32(eth, 0, MTK_FE_INT_ENABLE);

	/* force link down GMAC */
	for (i = 0; i < 2; i++) {
		val = mtk_r32(eth, MTK_MAC_MCR(i)) & ~MAC_MCR_FORCE_LINK;
		mtk_w32(eth, val, MTK_MAC_MCR(i));
	}
}
```

**返回值处理**：`void` 函数，无返回值。调用者不检查返回值（无返回值可检查）。

**异常路径**：无显式异常路径。寄存器写入不返回错误（硬件寄存器操作）。

**内部调用链 - mtk_prepare_for_reset 内的循环**：

**循环1（4090-4094）**：`mtk_is_netsys_v3_or_greater(eth)` 条件
- 如果 NETSYS v3（MT7988 等）→ 循环遍历 MTK_GMAC1_ID 到 MTK_GMAC3_ID，步长 2
- 否则 → 循环遍历 MTK_GMAC1_ID 到 MTK_GMAC2_ID，步长 2
- 对不同 PPE 端口（PPE0/PPE1/PPE2）设置 LINK_DOWN
- `MTK_HAS_CAPS` 宏检查能力位

**循环2（4096-4097）**：调用 `mtk_ppe_prepare_reset()` 对每个 PPE

**循环3（4102-4104）**：对两个 GMAC，清除 FORCE_LINK 位

---

## 调用链编号-003a

### mtk_prepare_for_reset → mtk_ppe_prepare_reset()

**入口**：`mtk_eth_soc.c:4095` → `mtk_ppe.c:822` (upstream v6.6)

**完整函数代码**（upstream v6.6）：
```c
int mtk_ppe_prepare_reset(struct mtk_ppe *ppe)
{
	if (!ppe)
		return -EINVAL;

	/* disable KA */
	ppe_clear(ppe, MTK_PPE_TB_CFG, MTK_PPE_TB_CFG_KEEPALIVE);
	ppe_clear(ppe, MTK_PPE_BIND_LMT1, MTK_PPE_NTU_KEEPALIVE);
	ppe_w32(ppe, MTK_PPE_KEEPALIVE, 0);
	usleep_range(10000, 11000);

	/* set KA timer to maximum */
	ppe_set(ppe, MTK_PPE_BIND_LMT1, MTK_PPE_NTU_KEEPALIVE);
	ppe_w32(ppe, MTK_PPE_KEEPALIVE, 0xffffffff);

	/* set KA tick select */
	ppe_set(ppe, MTK_PPE_TB_CFG, MTK_PPE_TB_TICK_SEL);
	ppe_set(ppe, MTK_PPE_TB_CFG, MTK_PPE_TB_CFG_KEEPALIVE);
	usleep_range(10000, 11000);

	/* disable scan mode */
	ppe_clear(ppe, MTK_PPE_TB_CFG, MTK_PPE_TB_CFG_SCAN_MODE);
	usleep_range(10000, 11000);

	return mtk_ppe_wait_busy(ppe);
}
```

**返回值处理**：调用者（`mtk_prepare_for_reset`）**未检查返回值**！
- `mtk_ppe_prepare_reset()` 返回 `mtk_ppe_wait_busy(ppe)` 的结果（0 或负错误码）
- 但如果 ppe 为 NULL，返回 `-EINVAL`
- `mtk_prepare_for_reset` 中 `mtk_ppe_prepare_reset(eth->ppe[i])` **丢弃了返回值**
- 如果 `eth->ppe[i]` 为 NULL → 错误被静默消耗

**关键变量**：
- `MTK_PPE_TB_CFG`, `MTK_PPE_TB_CFG_KEEPALIVE`, `MTK_PPE_BIND_LMT1`, `MTK_PPE_NTU_KEEPALIVE`, `MTK_PPE_TB_TICK_SEL`, `MTK_PPE_TB_CFG_SCAN_MODE`：PPE 寄存器定义

**锁/内存/循环边界**：
- 第 822 行：NULL 检查
- 第 826 行：`usleep_range(10000, 11000)` —— 10ms 睡眠
- 第 835 行：`usleep_range(10000, 11000)` —— 10ms 睡眠
- 第 840 行：`usleep_range(10000, 11000)` —— 10ms 睡眠


---

## 调用链编号-004

### mtk_pending_work → [patch 修改区] 事件通知 + 等待 WiFi 响应

> **补丁修改说明**：在 upstream v6.6 中，此位置是 `mtk_wed_fe_reset()` 单次调用。  
> 9999-reset.patch 将其替换为以下事件通知序列，并在后续添加了第二个通知序列（见调用链编号-010）。

**补丁文件**：`target/linux/mediatek/patches-6.6/9999-reset.patch`
**补丁位置**：`mtk_eth_soc.c @@ -5478,7 +5485,38 @@`（patched 文件）
**上游原代码**：
```c
-	mtk_wed_fe_reset();
```
**补丁新增代码**：
```c
+	for (i = 0; i < MTK_MAX_DEVS; i++) {
+		if (!eth->netdev[i])
+			continue;
+
+		pr_info("send event:%x !\n", eth->reset.event);
+		if (eth->reset.event == MTK_FE_STOP_TRAFFIC)
+			call_netdevice_notifiers(MTK_FE_STOP_TRAFFIC,
+						 eth->netdev[i]);
+		else
+			call_netdevice_notifiers(MTK_FE_START_RESET,
+						 eth->netdev[i]);
+
+		rtnl_unlock();
+		if (mtk_wifi_num > 0) {
+			pr_info("waiting event from wifi\n");
+			wait_for_completion(&wait_ser_done);
+			if (mtk_is_netsys_v3_or_greater(eth) && mtk_stop_fail) {
+				rtnl_lock();
+				call_netdevice_notifiers(MTK_FE_START_RESET,
+							 eth->netdev[i]);
+				rtnl_unlock();
+				pr_info("waiting event when stop fail\n");
+				wait_for_completion(&wait_ser_done);
+				mtk_stop_fail = 0;
+			}
+		}
+		if (!try_wait_for_completion(&wait_tops_done))
+			pr_warn("wait for TOPS response timeout !\n");
+		rtnl_lock();
+		break;
+	}
+	//mtk_wed_fe_reset();
```

### 关键变量

| 变量 | 来源 | 说明 |
|------|------|------|
| `eth->reset.event` | `mtk_eth_soc.h`（patch 9999-reset 新增字段） | 重置事件类型：`MTK_FE_START_RESET` 或 `MTK_FE_STOP_TRAFFIC`。 |
| `wait_ser_done` | `struct completion`（patch 新增全局变量？） | WiFi 侧序列化完成信号量。WiFi 驱动完成重置后 complete()。 |
| `wait_tops_done` | `struct completion`（patch 新增全局变量？） | TOPS（可能指 T-Post 或其他硬件模块）完成信号量。 |
| `mtk_wifi_num` | 全局变量 | WiFi 设备数量。为 0 时跳过 WiFi 等待。 |
| `mtk_stop_fail` | 全局变量（`mtk_eth_reset.h`） | WiFi stop 失败标志。首次等待超时后，如果 `mtk_is_netsys_v3_or_greater` 且 stop 失败，第二次发送 `MTK_FE_START_RESET` 并再次等待。 |

### 控制流分析

```
if (eth->reset.event == MTK_FE_STOP_TRAFFIC)
     → call_netdevice_notifiers(MTK_FE_STOP_TRAFFIC, ...)
else
     → call_netdevice_notifiers(MTK_FE_START_RESET, ...)

rtnl_unlock()   <-- 在等待期间释放 RTNL 锁！

if (mtk_wifi_num > 0) {
    wait_for_completion(&wait_ser_done);
    if (mtk_is_netsys_v3_or_greater(eth) && mtk_stop_fail) {
        // 重试路径：第二次发送 MTK_FE_START_RESET
        rtnl_lock();
        call_netdevice_notifiers(MTK_FE_START_RESET, ...);
        rtnl_unlock();
        wait_for_completion(&wait_ser_done);
        mtk_stop_fail = 0;
    }
}

try_wait_for_completion(&wait_tops_done)
    → 如果 TOPS 未完成 → pr_warn("wait for TOPS response timeout !")
    → 返回值未检查（只是打印警告）

rtnl_lock()   <-- 重新获取 RTNL 锁
break         <-- 跳出循环，只处理第一个 netdev
```

### 异常路径

| 条件 | 行为 | 返回值检查 |
|------|------|-----------|
| `mtk_wifi_num == 0` | 跳过 WiFi 等待，直接等待 TOPS | 无 |
| `mtk_stop_fail` 首次等待后为真 | 发送第二次 `MTK_FE_START_RESET` 并再次等待 | `mtk_stop_fail` 被清零 |
| `try_wait_for_completion` 返回假 | 仅打印警告，继续执行 | 返回值**未检查**（`!try_wait_for_completion` 判断后只打印警告） |
| `eth->netdev[i] == NULL` | `continue` | N/A |

### 条件编译

此段代码在 patch 中无条件引入，无 `#ifdef` 保护，**总是编译**。

### 边界标注

- `call_netdevice_notifiers()` —— 内核标准 API，`net/core/dev.c`。通过通知链将事件广播给所有注册的 notifier。WiFi 驱动注册了对 `MTK_FE_STOP_TRAFFIC`、`MTK_FE_START_RESET` 等事件的处理函数。
- `wait_for_completion()` —— 内核标准 API，`kernel/sched/completion.c`。
- `try_wait_for_completion()` —— 内核标准 API，非阻塞尝试。
- `mtk_wifi_num` —— **未在本仓库代码中定义**，推断在 `mtk_eth_reset.h` 或其他 MTK 头文件中作为 extern 全局变量。
- `wait_ser_done`, `wait_tops_done`, `mtk_stop_fail` —— 同上，**外部模块边界**。

---

## 调用链编号-004a

### [patch 修改区] 重要：mtk_wed_fe_reset() 被注释掉

```c
+	//mtk_wed_fe_reset();
```

**含义**：上游原有的 `mtk_wed_fe_reset()` 调用被注释。`mtk_wed_fe_reset()` 原本遍历 WED 设备列表，调用每个设备的 `dev->wlan.reset()` 函数指针。patch 将此调用替换为通过 netdevice notifier 链通知 WiFi 驱动，使用 `wait_for_completion` 同步等待 WiFi 完成。

上游 `mtk_wed_fe_reset()` 代码位于 `mtk_wed.c:217-242`：
```c
void mtk_wed_fe_reset(void)
{
	int i;
	mutex_lock(&hw_lock);
	for (i = 0; i < ARRAY_SIZE(hw_list); i++) {
		struct mtk_wed_hw *hw = hw_list[i];
		struct mtk_wed_device *dev;
		if (!hw)
			break;
		dev = hw->wed_dev;
		if (!dev || !dev->wlan.reset)
			continue;
		err = dev->wlan.reset(dev);
		if (err)
			dev_err(dev->dev, "wlan reset failed: %d\n", err);
	}
	mutex_unlock(&hw_lock);
}
```

**函数指针** `dev->wlan.reset()`：
- 注册位置：WiFi 驱动（如 mt7992/mt7915）在注册 WED 设备时赋值
- 上游注册代码在 `mt7915/mmio.c:wlan_reset()` 或类似位置
- **此仓库中未实现**——WiFi 驱动闭源或不在本仓库范围

**返回值处理**（原版）：
- `dev->wlan.reset(dev)` 返回值被检查，`err != 0` 时打印错误
- 但迭代继续，不因单个设备失败而停止

---

## 调用链编号-005

### mtk_pending_work → mtk_prepare_for_reset(eth) [第二次调用]

**入口**：`mtk_eth_soc.c:4122` (upstream v6.6) → `mtk_eth_soc.c:4076`（同函数，见 003）

**调用者代码摘要**：
```c
	/* Run again reset preliminary configuration in order to avoid any
	 * possible race during FE reset since it can run releasing RTNL lock.
	 */
	mtk_prepare_for_reset(eth);
```

**返回值处理**：void，无返回值检查。

**说明**：注释说明这是第二次运行重置准备配置，因为 FE 重置可能在释放 RTNL 锁后运行，存在竞态条件。第二次调用确保所有配置状态一致。


---

## 调用链编号-006

### mtk_pending_work → 停止所有 net_device（mtk_stop 循环）

**入口**：`mtk_eth_soc.c:4125-4131` (upstream v6.6)

**调用者代码摘要**：
```c
	/* stop all devices to make sure that dma is properly shut down */
	for (i = 0; i < MTK_MAX_DEVS; i++) {
		if (!eth->netdev[i] || !netif_running(eth->netdev[i]))
			continue;

		mtk_stop(eth->netdev[i]);
		__set_bit(i, &restart);
	}
```

**循环边界**：第 4125-4131 行（upstream v6.6）
- `MTK_MAX_DEVS`：最大设备数（定义在 `mtk_eth_soc.h`）
- 只停止正在运行的（`netif_running`）net_device
- 用 `restart` 位图记录哪些设备需要重启
- `mtk_stop()` 返回值被**丢弃**（`mtk_stop` 返回 `int`）

### 返回值问题

`mtk_stop()` 定义为 `static int mtk_stop(struct net_device *dev)`，其返回值未在调用处被检查。如果 `mtk_stop()` 失败，`__set_bit(i, &restart)` 仍然执行，设备会被标记为需要重启。

---

## 调用链编号-006a

### mtk_pending_work → mtk_stop()

**入口**：`mtk_eth_soc.c:3452` → `mtk_eth_soc.c:3452-3495` (upstream v6.6)

**完整函数代码**：
```c
static int mtk_stop(struct net_device *dev)
{
	struct mtk_mac *mac = netdev_priv(dev);
	struct mtk_eth *eth = mac->hw;
	int i;

	phylink_stop(mac->phylink);

	netif_tx_disable(dev);

	phylink_disconnect_phy(mac->phylink);

	/* only shutdown DMA if this is the last user */
	if (!refcount_dec_and_test(&eth->dma_refcnt))
		return 0;

	mtk_gdm_config(eth, MTK_GDMA_DROP_ALL);

	mtk_tx_irq_disable(eth, MTK_TX_DONE_INT);
	mtk_rx_irq_disable(eth, eth->soc->txrx.rx_irq_done_mask);
	napi_disable(&eth->tx_napi);
	napi_disable(&eth->rx_napi);

	cancel_work_sync(&eth->rx_dim.work);
	cancel_work_sync(&eth->tx_dim.work);

	if (MTK_HAS_CAPS(eth->soc->caps, MTK_QDMA))
		mtk_stop_dma(eth, eth->soc->reg_map->qdma.glo_cfg);
	mtk_stop_dma(eth, eth->soc->reg_map->pdma.glo_cfg);

	mtk_dma_free(eth);

	for (i = 0; i < ARRAY_SIZE(eth->ppe); i++)
		mtk_ppe_stop(eth->ppe[i]);

	return 0;
}
```

### 内部调用链

| 子调用 | 行号 | 说明 |
|--------|------|------|
| `phylink_stop()` | 3458 | 内核 PHYLINK API，停止 PHY 状态机 |
| `netif_tx_disable()` | 3460 | 内核 API，禁用网络设备 TX |
| `phylink_disconnect_phy()` | 3462 | 内核 API，断开 PHY 连接 |
| `refcount_dec_and_test(&eth->dma_refcnt)` | 3465 | 只对最后一个用户关闭 DMA |
| `mtk_gdm_config(eth, MTK_GDMA_DROP_ALL)` | 3468 | 配置 GDM 丢弃所有包 |
| `mtk_tx_irq_disable()` | 3470 | 关闭 TX 中断 |
| `mtk_rx_irq_disable()` | 3471 | 关闭 RX 中断 |
| `napi_disable()` x2 | 3473-3474 | 关闭 NAPI 轮询 |
| `cancel_work_sync()` x2 | 3476-3477 | 等待并取消 DIM 工作 |
| `mtk_stop_dma()` (QDMA) | 3479-3480 | 停止 QDMA 引擎（条件编译） |
| `mtk_stop_dma()` (PDMA) | 3481 | 停止 PDMA 引擎 |
| `mtk_dma_free()` | 3483 | 释放 DMA 资源 |
| `mtk_ppe_stop()` | 3485-3486 | 停止所有 PPE 引擎 |

### 关键逻辑

- **DMA 引用计数**：`dma_refcnt` 确保多个 net_device 共享同一 DMA 引擎时，只在最后一个设备关闭时才关闭 DMA
- **条件编译**：`MTK_HAS_CAPS(eth->soc->caps, MTK_QDMA)` —— 当芯片支持 QDMA 时才调用 QDMA stop
- **返回值**：总是返回 0

### 锁/内存边界

| 类型 | 行号 | 说明 |
|------|------|------|
| `lock` | 3476-3477 | `cancel_work_sync` —— 等待工作队列完成 |
| `memory` | 3483 | `mtk_dma_free()` —— 释放 DMA 内存 |

---

## 调用链编号-007

### mtk_pending_work → usleep_range(15000, 16000)

**入口**：`mtk_eth_soc.c:4133` (upstream v6.6)

```c
	usleep_range(15000, 16000);
```

**说明**：15-16ms 的睡眠等待。确保 DMA 完全停止、硬件状态稳定。

**异常路径**：无——`usleep_range` 不可中断（可被信号打断版本是 `usleep_range_idle`）。

---

## 调用链编号-008

### mtk_pending_work → pinctrl_select_state()

**入口**：`mtk_eth_soc.c:4135-4137` (upstream v6.6)

**调用者代码摘要**：
```c
	if (eth->dev->pins)
		pinctrl_select_state(eth->dev->pins->p,
				     eth->dev->pins->default_state);
```

**返回值处理**：`pinctrl_select_state()` 返回 `int`，但此处**未检查返回值**。仅通过 `eth->dev->pins` 非 NULL 判断后直接调用。

**异常路径**：如果 `pinctrl_select_state()` 失败，错误被静默忽略。

**说明**：将 SoC 引脚恢复到默认状态。内核 pin control API。

---

## 调用链编号-009

### mtk_pending_work → mtk_hw_init(eth, true)

**入口**：`mtk_eth_soc.c:4138` → `mtk_eth_soc.c:3845-4028` (upstream v6.6)

**调用者代码摘要**：
```c
	mtk_hw_init(eth, true);
```

**参数**：`reset = true` —— 表示硬件重置初始化，非首次启动。

**函数签名**：`static int mtk_hw_init(struct mtk_eth *eth, bool reset)`

**返回值处理**：返回值（`int`）**被丢弃**。`mtk_hw_init` 如果失败返回负错误码，但 `mtk_pending_work` 不检查它。这意味着硬件初始化失败后，函数继续执行重启 DMA 和打开设备等后续步骤。

### 函数内部路径分析（`reset=true` 时的关键路径）

```c
static int mtk_hw_init(struct mtk_eth *eth, bool reset)
{
	...
	/* reset=true → 跳过 pm_runtime 和 mtk_clk_enable */
	if (!reset && test_and_set_bit(MTK_HW_INIT, &eth->state))
		return 0;
	if (!reset) {
		pm_runtime_enable(eth->dev);
		pm_runtime_get_sync(eth->dev);
		ret = mtk_clk_enable(eth);
		if (ret)
			goto err_disable_pm;
	}

	/* 设置 DMA 一致性映射 */
	if (eth->ethsys)
		regmap_update_bits(...);

	/* MT7628 特殊路径 */
	if (MTK_HAS_CAPS(eth->soc->caps, MTK_SOC_MT7628)) {
		device_reset(eth->dev);
		mtk_dim_rx(&eth->rx_dim.work);
		mtk_dim_tx(&eth->tx_dim.work);
		mtk_tx_irq_disable(eth, ~0);
		mtk_rx_irq_disable(eth, ~0);
		return 0;
	}

	msleep(100);

	/* reset=true → 走 mtk_hw_warm_reset 路径 */
	if (reset)
		mtk_hw_warm_reset(eth);          ← 见 009a
	else
		mtk_hw_reset(eth);

	/* netsys v2+：设置 FE→PDMAv2 */
	if (mtk_is_netsys_v2_or_greater(eth)) {
		val = mtk_r32(eth, MTK_FE_GLO_MISC);
		mtk_w32(eth, val | BIT(4), MTK_FE_GLO_MISC);
	}

	/* 引脚驱动设置 */
	if (eth->pctl) {
		regmap_write(eth->pctl, GPIO_DRV_SEL10, 0xa00);
		regmap_write(eth->pctl, GPIO_OD33_CTRL8, 0x5);
		regmap_write(eth->pctl, GPIO_BIAS_CTRL, 0x0);
	}

	/* 设置所有 GMAC 的 MCR */
	for (i = 0; i < MTK_MAX_DEVS; i++) {
		if (!eth->netdev[i])
			continue;
		mtk_w32(eth, MAC_MCR_FORCE_LINK_DOWN, MTK_MAC_MCR(i));
		mtk_set_mcr_max_rx(netdev_priv(dev), dev->mtu + MTK_RX_ETH_HLEN);
	}

	/* CDM/MTK tag 配置 */
	val = mtk_r32(eth, MTK_CDMQ_IG_CTRL);
	mtk_w32(eth, val | MTK_CDMQ_STAG_EN, MTK_CDMQ_IG_CTRL);
	...

	/* 中断延迟配置 */
	mtk_dim_rx(&eth->rx_dim.work);
	mtk_dim_tx(&eth->tx_dim.work);

	/* 关闭所有中断 */
	mtk_tx_irq_disable(eth, ~0);
	mtk_rx_irq_disable(eth, ~0);

	/* FE 中断分组 */
	mtk_w32(eth, MTK_TX_DONE_INT, reg_map->pdma.int_grp);
	...

	/* NETSYS v3 特殊配置 */
	if (mtk_is_netsys_v3_or_greater(eth)) {
		mtk_w32(eth, 0x00000302, PSE_DROP_CFG);
		mtk_w32(eth, 0x00000707, MTK_CDMW0_THRES);
		...
	} else if (!mtk_is_netsys_v1(eth)) {
		/* 非 v1 非 v3 的 netsys v2 配置 */
		mtk_w32(eth, 0x00000300, PSE_DROP_CFG);
		...
	}

	return 0;

err_disable_pm:
	/* reset=true 时不会到达这里 */
	if (!reset) {
		pm_runtime_put_sync(eth->dev);
		pm_runtime_disable(eth->dev);
	}
	return ret;
}
```

### 条件编译分支

| 宏 | 位置 | 当前配置状态 | 是否编译 |
|----|------|-------------|---------|
| `MTK_HAS_CAPS(MTK_SOC_MT7628)` | 第 3862 行 | MT7988D — 非 MT7628 | **不编译** |
| `mtk_is_netsys_v3_or_greater(eth)` | 第 3876 行 | MT7988D 是 NETSYS V3 | **编译** |
| `mtk_is_netsys_v2_or_greater(eth)` | 第 3876 行 | 同上，真 | **编译** |
| `mtk_is_netsys_v1(eth)` | 第 3935 行 | MT7988D NETSYS V3 → 假 | **不编译** |
| `MTK_HAS_CAPS(MTK_SOC_MT7628)` | 第 3862 行 | 假 | **不编译** |

### 异常路径

- `reset=true` 路径：如果 `mtk_hw_warm_reset()` 内部失败（打印错误但继续执行），`mtk_hw_init` 继续执行其余初始化
- 所有 `mtk_w32/mtk_r32` 是硬件寄存器操作，不返回错误
- `return 0` 始终返回成功，即使 `mtk_hw_warm_reset` 内部失败


---

## 调用链编号-009a

### mtk_hw_init → mtk_hw_warm_reset(eth)

**入口**：`mtk_eth_soc.c:3889` → `mtk_eth_soc.c:3702-3741` (upstream v6.6)

**完整函数代码**（upstream v6.6）：
```c
static void mtk_hw_warm_reset(struct mtk_eth *eth)
{
	u32 rst_mask, val;

	regmap_update_bits(eth->ethsys, ETHSYS_RSTCTRL, RSTCTRL_FE,
			   RSTCTRL_FE);
	if (readx_poll_timeout_atomic(mtk_hw_reset_read, eth, val,
				      val & RSTCTRL_FE, 1, 1000)) {
		dev_err(eth->dev, "warm reset failed\n");
		mtk_hw_reset(eth);
		return;
	}

	if (mtk_is_netsys_v3_or_greater(eth)) {
		rst_mask = RSTCTRL_ETH | RSTCTRL_PPE0_V3;
		if (MTK_HAS_CAPS(eth->soc->caps, MTK_RSTCTRL_PPE1))
			rst_mask |= RSTCTRL_PPE1_V3;
		if (MTK_HAS_CAPS(eth->soc->caps, MTK_RSTCTRL_PPE2))
			rst_mask |= RSTCTRL_PPE2;

		rst_mask |= RSTCTRL_WDMA0 | RSTCTRL_WDMA1 | RSTCTRL_WDMA2;
	} else if (mtk_is_netsys_v2_or_greater(eth)) {
		rst_mask = RSTCTRL_ETH | RSTCTRL_PPE0_V2;
		if (MTK_HAS_CAPS(eth->soc->caps, MTK_RSTCTRL_PPE1))
			rst_mask |= RSTCTRL_PPE1;
	} else {
		rst_mask = RSTCTRL_ETH | RSTCTRL_PPE0;
	}

	regmap_update_bits(eth->ethsys, ETHSYS_RSTCTRL, rst_mask, rst_mask);

	udelay(1);
	val = mtk_hw_reset_read(eth);
	if (!(val & rst_mask))
		dev_err(eth->dev, "warm reset stage0 failed %08x (%08x)\n",
			val, rst_mask);

	rst_mask |= RSTCTRL_FE;
	regmap_update_bits(eth->ethsys, ETHSYS_RSTCTRL, rst_mask, ~rst_mask);

	udelay(1);
	val = mtk_hw_reset_read(eth);
	if (val & rst_mask)
		dev_err(eth->dev, "warm reset stage1 failed %08x (%08x)\n",
			val, rst_mask);
}
```

### patch 9999-reset 的修改

9999-reset.patch 在第 4749 行（patched 文件）添加了条件：
```c
+		if (eth->reset.event == MTK_FE_START_RESET)
 		rst_mask |= RSTCTRL_WDMA0 | RSTCTRL_WDMA1 | RSTCTRL_WDMA2;
```

**修改效果**：在 NETSYS v3 分支中（`mtk_is_netsys_v3_or_greater` 为真时），
- **原版**：总是添加 `RSTCTRL_WDMA0 | RSTCTRL_WDMA1 | RSTCTRL_WDMA2` 到 `rst_mask`
- **patch 后**：只在 `eth->reset.event == MTK_FE_START_RESET` 时添加 WDMA 复位

**影响**：当 `eth->reset.event == MTK_FE_STOP_TRAFFIC` 时，WDMA 不被复位。这意味着 QDMA hang 恢复路径（STOP_TRAFFIC 事件）不清除 WDMA 状态——这与 docs/03 第 7.6 节描述的 QDMA hang 死锁一致。

### 返回值和异常路径

| 条件 | 处理 | 返回值检查 |
|------|------|-----------|
| `readx_poll_timeout_atomic` 超时（FE RST 未就绪） | `dev_err` 打印错误 + 调用 `mtk_hw_reset()`（冷重置） | `mtk_hw_reset()` 返回 void |
| stage0：复位后 `val` 不包含 `rst_mask` | `dev_err` 打印错误 | 仅打印，不退出 |
| stage1：清除后 `val` 仍包含 `rst_mask` | `dev_err` 打印错误 | 仅打印，不退出 |

**注意**：`mtk_hw_warm_reset()` 是 `void` 函数，所有错误都只打印而不终止流程。调用者 `mtk_hw_init()` 也不检查返回值。

### 条件编译

| 宏 | 行号 | 当前配置（MT7988D） |
|----|------|-------------------|
| `mtk_is_netsys_v3_or_greater(eth)` | 3712 | 真 → 进入该分支 |
| `MTK_HAS_CAPS(MTK_RSTCTRL_PPE1)` | 3714 | 取决于 `eth->soc->caps` |
| `MTK_HAS_CAPS(MTK_RSTCTRL_PPE2)` | 3716 | 取决于 `eth->soc->caps` |
| `mtk_is_netsys_v2_or_greater(eth)` | 3720 | 真（v3 ≥ v2）但在 else-if 中不会到达 |

---

## 调用链编号-010

### mtk_pending_work → 重启 DMA 和 IRQ（mtk_open 循环）

**入口**：`mtk_eth_soc.c:4140-4147` (upstream v6.6)

**调用者代码摘要**：
```c
	/* restart DMA and enable IRQs */
	for (i = 0; i < MTK_MAX_DEVS; i++) {
		if (!eth->netdev[i] || !test_bit(i, &restart))
			continue;

		if (mtk_open(eth->netdev[i])) {
			netif_alert(eth, ifup, eth->netdev[i],
				    "Driver up/down cycle failed\n");
			dev_close(eth->netdev[i]);
		}
	}
```

**循环边界**：第 4140-4147 行
- 只重启之前被停止（在 `restart` 位图中标记）的设备
- `mtk_open()` 返回非零（失败）时，调用 `dev_close()` 关闭设备

**异常路径**：
```
mtk_open() != 0  → 打印 "Driver up/down cycle failed"
                 → dev_close(eth->netdev[i])
                 → 设备留在关闭状态
```

---

## 调用链编号-010a

### mtk_pending_work → mtk_open(dev)

**入口**：`mtk_eth_soc.c:4144` → `mtk_eth_soc.c:3352-3420` (upstream v6.6)

**完整函数代码**（upstream v6.6）：
```c
static int mtk_open(struct net_device *dev)
{
	struct mtk_mac *mac = netdev_priv(dev);
	struct mtk_eth *eth = mac->hw;
	int i, err;

	err = phylink_of_phy_connect(mac->phylink, mac->of_node, 0);
	if (err) {
		netdev_err(dev, "%s: could not attach PHY: %d\n", __func__, err);
		return err;
	}

	if (!refcount_read(&eth->dma_refcnt)) {
		const struct mtk_soc_data *soc = eth->soc;
		u32 gdm_config;

		err = mtk_start_dma(eth);
		if (err) {
			phylink_disconnect_phy(mac->phylink);
			return err;
		}

		for (i = 0; i < ARRAY_SIZE(eth->ppe); i++)
			mtk_ppe_start(eth->ppe[i]);

		gdm_config = soc->offload_version ? soc->reg_map->gdma_to_ppe
						  : MTK_GDMA_TO_PDMA;
		mtk_gdm_config(eth, gdm_config);

		napi_enable(&eth->tx_napi);
		napi_enable(&eth->rx_napi);
		mtk_tx_irq_enable(eth, MTK_TX_DONE_INT);
		mtk_rx_irq_enable(eth, soc->txrx.rx_irq_done_mask);
		refcount_set(&eth->dma_refcnt, 1);
	} else
		refcount_inc(&eth->dma_refcnt);

	phylink_start(mac->phylink);
	netif_tx_start_all_queues(dev);

	if (mtk_is_netsys_v2_or_greater(eth))
		return 0;

	/* v1 设备：配置 DSA metadata */
	if (mtk_uses_dsa(dev) && !eth->prog) {
		...
	} else {
		/* 非 DSA 模式：关闭硬件 DSA untagging */
	}
	return 0;
}
```

### 关键路径（MT7988D → NETSYS v3 + DSA）

MT7988D 是 NETSYS v3，所以 `mtk_is_netsys_v2_or_greater(eth)` 为真，`mtk_open` 在启用 TX 队列后直接 `return 0`，跳过 DSA metadata 分配。

### 返回值传递

```
mtk_open() 返回 0（成功）或 err（失败）
  → mtk_pending_work 检查返回值
  → 失败时: netif_alert + dev_close()
  → 失败时: 设备处于关闭状态，系统继续其他设备
```

### 异常路径

| 错误 | 处理 | 错误恢复 |
|------|------|---------|
| `phylink_of_phy_connect()` 失败 | 打印错误，返回 err | 设备无法上线 |
| `mtk_start_dma()` 失败 | 断开 PHY，返回 err | DMA 引擎未启动，设备无法工作 |


---

## 调用链编号-011

### mtk_pending_work → 设置 FE PPE 端口 Link Up

**入口**：`mtk_eth_soc.c:4149-4160` (upstream v6.6)

**调用者代码摘要**：
```c
	/* set FE PPE ports link up */
	for (i = MTK_GMAC1_ID;
	     i <= (mtk_is_netsys_v3_or_greater(eth) ? MTK_GMAC3_ID : MTK_GMAC2_ID);
	     i += 2) {
		val = mtk_r32(eth, MTK_FE_GLO_CFG(i)) & ~MTK_FE_LINK_DOWN_P(PSE_PPE0_PORT);
		if (MTK_HAS_CAPS(eth->soc->caps, MTK_RSTCTRL_PPE1))
			val &= ~MTK_FE_LINK_DOWN_P(PSE_PPE1_PORT);
		if (MTK_HAS_CAPS(eth->soc->caps, MTK_RSTCTRL_PPE2))
			val &= ~MTK_FE_LINK_DOWN_P(PSE_PPE2_PORT);
		mtk_w32(eth, val, MTK_FE_GLO_CFG(i));
	}
```

**说明**：这是 `mtk_prepare_for_reset()` 中 "set link down" 的对偶操作——在硬件重置后重新设置所有 PPE 端口 Link Up。

**循环边界**：第 4149-4160 行
- NETSYS v3（MT7988）：从 `MTK_GMAC1_ID` 到 `MTK_GMAC3_ID`，步长 2 → 只处理奇数编号的 GMAC
- 否则：从 `MTK_GMAC1_ID` 到 `MTK_GMAC2_ID`，步长 2

**条件编译**：
- `MTK_HAS_CAPS(eth->soc->caps, MTK_RSTCTRL_PPE1)` —— 如果芯片支持 PPE1，解除 LINK_DOWN
- `MTK_HAS_CAPS(eth->soc->caps, MTK_RSTCTRL_PPE2)` —— 同上，PPE2

**返回值**：无（寄存器写操作）。

---

## 调用链编号-012

### mtk_pending_work → clear_bit(MTK_RESETTING, &eth->state)

**入口**：`mtk_eth_soc.c:4162` (upstream v6.6)

```c
	clear_bit(MTK_RESETTING, &eth->state);
```

**说明**：清除 `MTK_RESETTING` 位，标记重置完成。之后 `mtk_start_xmit()` 不再丢弃包。

**锁/内存**：第 4162 行——原子操作。

---

## 调用链编号-013

### mtk_pending_work → [patch 第二个修改区] 事件通知完成/开始流量

> **补丁文件**：`target/linux/mediatek/patches-6.6/9999-reset.patch`  
> **位置**：`@@ -5517,6 +5555,30 @@`（patched 文件）

**上游原代码**（见调用链编号-014）：
```c
	mtk_wed_fe_reset_complete();
```
**补丁新增代码**（在 `mtk_wed_fe_reset_complete()` 之前插入）：
```c
+	for (i = 0; i < MTK_MAX_DEVS; i++) {
+		if (!eth->netdev[i])
+			continue;
+
+		if (eth->reset.event == MTK_FE_STOP_TRAFFIC) {
+			pr_info("send MTK_FE_START_TRAFFIC event !\n");
+			call_netdevice_notifiers(MTK_FE_START_TRAFFIC,
+						 eth->netdev[i]);
+		} else {
+			pr_info("send MTK_FE_RESET_DONE event !\n");
+			call_netdevice_notifiers(MTK_FE_RESET_DONE,
+						 eth->netdev[i]);
+
+			if (mtk_is_netsys_v3_or_greater(eth)) {
+				pr_info("waiting done ack from wifi\n");
+				rtnl_unlock();
+				wait_for_completion(&wait_ack_done);
+				rtnl_lock();
+			}
+		}
+		call_netdevice_notifiers(MTK_FE_RESET_NAT_DONE,
+					 eth->netdev[i]);
+		break;
+	}
```

### 控制流分析

```
for (i = 0; i < MTK_MAX_DEVS; i++) {
    if (!eth->netdev[i]) continue;

    if (eth->reset.event == MTK_FE_STOP_TRAFFIC)
        → call_netdevice_notifiers(MTK_FE_START_TRAFFIC, ...)
        → 通知 WiFi：可以重新开始流量
    else
        → call_netdevice_notifiers(MTK_FE_RESET_DONE, ...)
        → 通知 WiFi：FE 重置完成
        
        if (mtk_is_netsys_v3_or_greater(eth))
            → rtnl_unlock()
            → wait_for_completion(&wait_ack_done)
            → 等待 WiFi 确认
            → rtnl_lock()
    
    → call_netdevice_notifiers(MTK_FE_RESET_NAT_DONE, ...)
    → 通知 WiFi：NAT 重置完成
    break;
}
```

### 关键变量

| 变量 | 说明 |
|------|------|
| `wait_ack_done` | `struct completion` —— WiFi 驱动发送的确认信号量。NETSYS v3 时等待。 |
| `eth->reset.event` | 判断应该发 `START_TRAFFIC` 还是 `RESET_DONE` |

### 异常路径

| 条件 | 行为 | 返回值检查 |
|------|------|-----------|
| `wait_for_completion` 被中断 | 内核 `wait_for_completion` 不可中断，总在收到 complete() 后返回 | 不适用 |
| `eth->netdev[i] == NULL` | `continue` | N/A |

### 条件编译

| 宏 | 行号 | 当前配置（MT7988D） |
|----|------|-------------------|
| `mtk_is_netsys_v3_or_greater(eth)` | patch 新增 | MT7988D = NETSYS v3 → 真 → **编译/执行** |


---

## 调用链编号-014

### mtk_pending_work → mtk_wed_fe_reset_complete()

**入口**：`mtk_eth_soc.c:4168` → `mtk_wed.c:244-264` (upstream v6.6)

**完整函数代码**：
```c
void mtk_wed_fe_reset_complete(void)
{
	int i;

	mutex_lock(&hw_lock);

	for (i = 0; i < ARRAY_SIZE(hw_list); i++) {
		struct mtk_wed_hw *hw = hw_list[i];
		struct mtk_wed_device *dev;

		if (!hw)
			break;

		dev = hw->wed_dev;
		if (!dev || !dev->wlan.reset_complete)
			continue;

		dev->wlan.reset_complete(dev);
	}

	mutex_unlock(&hw_lock);
}
```

### 函数指针 `dev->wlan.reset_complete()`

- 注册位置：WiFi 驱动的 WED 设备注册
- **此仓库中未实现**——闭源/外部模块边界
- 与 `mtk_wed_fe_reset()` 中的 `dev->wlan.reset()` 对应的完成回调

### EXPORT_SYMBOL

```c
EXPORT_SYMBOL(mtk_wed_fe_reset);           // mtk_wed.c
EXPORT_SYMBOL(mtk_wed_fe_reset_complete);  // mtk_wed.c
```

**符号边界标注**：`mtk_wed_fe_reset` 和 `mtk_wed_fe_reset_complete` 是 GPL 导出的符号，在 `mtk_wed.ko` 中定义，供其他模块（如 WiFi 驱动）调用。本仓库中的调用侧在 `mtk_eth_soc.c` 中。

### 锁/内存

| 类型 | 行号 | 说明 |
|------|------|------|
| `mutex_lock` | 247 (mtk_wed.c) | `hw_lock` 互斥锁保护 `hw_list` 遍历 |
| `mutex_unlock` | 263 (mtk_wed.c) | 释放互斥锁 |

---

## 调用链编号-015

### mtk_pending_work → rtnl_unlock()

**入口**：`mtk_eth_soc.c:4169` (upstream v6.6)

```c
	rtnl_unlock();
```

**说明**：释放 `rtnl_lock()`。与函数开头获取的 RTNL 锁配对。

**返回值**：无。

**异常路径**：无——`rtnl_unlock()` 总是成功。

---

## 完整函数流程图

```
mtk_pending_work()
│
├─ rtnl_lock()                                    [001]
├─ set_bit(MTK_RESETTING)                         [002]
├─ mtk_prepare_for_reset(eth)                     [003]
│   ├─ Loop: set FE PPE link down (NETSYS v3: GMAC1/GMAC3)
│   ├─ Loop: mtk_ppe_prepare_reset()              [003a]
│   ├─ mtk_w32(0, MTK_FE_INT_ENABLE) — 关中断
│   └─ Loop: force GMAC link down
│
├─ [patch 替换区] 事件通知 + 等待 WiFi             [004]
│   ├─ call_netdevice_notifiers(EVENT, eth->netdev)
│   ├─ rtnl_unlock()
│   ├─ wait_for_completion(&wait_ser_done)
│   ├─ └─ [重试] mtk_stop_fail → 第二次通知+等待
│   ├─ try_wait_for_completion(&wait_tops_done)
│   └─ rtnl_lock()
│
├─ mtk_prepare_for_reset(eth) — 第二次             [005]
│
├─ Loop: mtk_stop(dev) + __set_bit(restart)       [006]
│   └─ mtk_stop()                                 [006a]
│       ├─ phylink_stop / netif_tx_disable
│       ├─ refcount_dec_and_test(&dma_refcnt)
│       ├─ mtk_gdm_config(MTK_GDMA_DROP_ALL)
│       ├─ 关 IRQ / 关 NAPI / cancel_work_sync
│       ├─ mtk_stop_dma() — QDMA + PDMA
│       ├─ mtk_dma_free()
│       └─ mtk_ppe_stop()
│
├─ usleep_range(15000, 16000)                     [007]
├─ pinctrl_select_state(default_state)             [008]
├─ mtk_hw_init(eth, true)                         [009]
│   └─ mtk_hw_warm_reset(eth)                     [009a]
│       ├─ FE RST → 超则冷重置
│       ├─ NETSYS v3: rst_mask = ETH+PPE0+PPE1+PPE2
│       │              + [patch: if START_RESET] WDMA0-2
│       ├─ stage0: set rst_mask
│       └─ stage1: clear rst_mask (with FE)
│   ├─ NETSYS v3 特殊配置 (PSE/GDM/CDM)
│   └─ return 0 (不检查 warm_reset 内部错误)
│
├─ Loop: mtk_open(dev)                            [010]
│   └─ mtk_open()                                 [010a]
│       ├─ phylink_of_phy_connect
│       ├─ mtk_start_dma() / mtk_ppe_start()
│       ├─ 开 IRQ / 开 NAPI
│       └─ phylink_start / netif_tx_start
│   └─ [失败] dev_close() + error log
│
├─ Loop: set FE PPE link up                       [011]
├─ clear_bit(MTK_RESETTING)                       [012]
│
├─ [patch 插入区] 事件通知完成/开始流量            [013]
│   ├─ call_netdevice_notifiers(START_TRAFFIC / RESET_DONE)
│   ├─ [v3] rtnl_unlock() → wait_ack_done → rtnl_lock()
│   └─ call_netdevice_notifiers(RESET_NAT_DONE)
│
├─ mtk_wed_fe_reset_complete()                    [014]
│   └─ Loop: dev->wlan.reset_complete(dev)
│
└─ rtnl_unlock()                                  [015]
```

---

## 关键发现汇总

### 1. 返回值未检查的地方
| 位置 | 函数 | 行号（upstream v6.6） | 问题 |
|------|------|---------------------|------|
| `mtk_prepare_for_reset` 内 | `mtk_ppe_prepare_reset()` | 4095 | 返回值被丢弃，`ppe[i]` 为 NULL 时 -EINVAL 被静默 |
| `mtk_pending_work` | `mtk_stop()` | 4129 | 返回值被丢弃 |
| `mtk_pending_work` | `mtk_hw_init(eth, true)` | 4138 | 返回值被丢弃 |
| `mtk_pending_work` | `pinctrl_select_state()` | 4136 | 返回值被丢弃 |

### 2. 错误被静默消耗的地方
| 位置 | 错误场景 | 处理 |
|------|---------|------|
| `mtk_hw_warm_reset` | FE RST 超时 | 打印错误后调用 `mtk_hw_reset()`，不传播错误 |
| `mtk_hw_warm_reset` | stage0/stage1 验证失败 | 仅 `dev_err`，函数继续 |
| `mtk_pending_work` | `mtk_hw_init` 失败 | 继续执行后续重启，错误丢失 |
| patch 代码 | `try_wait_for_completion` 超时 | 仅 `pr_warn`，继续执行 |

### 3. 函数指针（外部边界）
| 函数指针 | 注册方 | 本仓库中是否实现 |
|---------|--------|----------------|
| `dev->wlan.reset()` | WiFi 驱动（mt7992 等） | **闭源/未在本仓库实现** |
| `dev->wlan.reset_complete()` | WiFi 驱动 | **闭源/未在本仓库实现** |
| mtk_eth_netdevice_event notifier | mtk_eth_reset.c | patch 9999-reset + 上游 mtk_eth_reset.c |

### 4. 条件编译宏汇总
| 宏 | 出现位置 | 当前配置（MT7988D） |
|----|---------|-------------------|
| `MTK_HAS_CAPS(MTK_SOC_MT7628)` | mtk_hw_init | **不编译** |
| `MTK_HAS_CAPS(MTK_QDMA)` | mtk_stop | 取决于 soc caps |
| `MTK_HAS_CAPS(MTK_RSTCTRL_PPE1/2)` | mtk_hw_warm_reset, mtk_prepare_for_reset | 取决于 soc caps |
| `mtk_is_netsys_v3_or_greater(eth)` | 多处 | **编译/执行** |
| `mtk_is_netsys_v2_or_greater(eth)` | 多处 | **编译/执行** |
| `CONFIG_NET_MEDIATEK_HNAT` | mtk_probe | 取决于 `.config` |

### 5. 锁的行号
| 锁操作 | 行号（upstream v6.6） | 说明 |
|--------|---------------------|------|
| `rtnl_lock()` | 4112 | mtk_pending_work 获取 |
| `rtnl_unlock()` | 4169 | mtk_pending_work 释放 |
| `rtnl_unlock()` | patch 新增 | 事件等待期间释放 |
| `rtnl_lock()` | patch 新增 | 事件等待后重新获取 |
| `mutex_lock(&hw_lock)` | mtk_wed.c:247 | wedge reset |
| `mutex_unlock(&hw_lock)` | mtk_wed.c:263 | wedge reset complete |

### 6. 涉及的外部模块
| 模块 | 关系 | 备注 |
|------|------|------|
| `mtk_wed.ko` | WED DMA 引擎 | 本仓库中有源码（`mtk_wed.c`） |
| `mt_wifi.ko` | 核心 AP 驱动，有源码 | 接收 netdevice notifier 事件 |
| `mt7992.ko` | MT7992 芯片驱动，有源码 | 注册 `dev->wlan.reset/reset_complete` |
| 内核 `net/core` | RTNL / notifier / completion | 标准内核 API |

---

## 文件定稿信息

- **起始文件**：`target/linux/mediatek/patches-6.6/9999-reset.patch`
- **函数定义**：`drivers/net/ethernet/mediatek/mtk_eth_soc.c`（upstream v6.6 第 4107 行）
- **补丁修改行号**（patched 文件）：~5478-5560 区域
- **上游源码来源**：git.kernel.org v6.6 tag
- **追溯完成时间**：2026-07-10

