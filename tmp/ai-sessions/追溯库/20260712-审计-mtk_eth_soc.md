# mtk_eth_soc 模块全函数风险审计报告

**审计时间**: 2026-07-12
**审计范围**: mtk_eth_soc.c / mtk_eth_reset.c / mtk_eth_dbg.c（排除 wed/hnat）
**审计重点**: 返回值丢弃、函数指针 NULL、寄存器操作容错、SER 路径错误传播
**模式**: 只读审计，不修改代码

---

## 一、文件清单与规模

| 文件 | 路径 | 行数 | 性质 |
|---|---|---|---|
| mtk_eth_soc.c | `ramips/files-6.6/drivers/net/ethernet/ralink/mtk_eth_soc.c` | 1669 | Ralink FE 主驱动 |
| mtk_eth_soc.h | 同目录 | 519 | 主驱动头文件 |
| mtk_eth_reset.c | `mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_eth_reset.c` | 88 | SER/Reset 事件处理 |
| mtk_eth_reset.h | 同目录 | 34 | Reset 头文件 |
| mtk_eth_dbg.c | `mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_eth_dbg.c` | 2509 | 调试/DebugFS/Proc 接口 |
| mtk_eth_dbg.h | 同目录 | 427 | Debug 头文件（含宏） |

---

## 二、风险评级定义

| 等级 | 含义 |
|---|---|
| **CRITICAL** | 可被用户态/外部事件触发导致内核崩溃或内存损坏 |
| **HIGH** | 特定条件下必崩，条件在正常使用中可能出现 |
| **MEDIUM** | 需要硬件异常或罕见时序触发，影响可控 |
| **LOW** | 影响轻微或需要极苛刻条件 |
| **INFO** | 代码风格问题，无实际风险 |

---

## 三、按风险类别汇总

### 3.1 函数指针空值风险

#### [HIGH] #1 — `mtk_check_wifi_busy` 函数指针未调用侧校验

- **文件**: `mtk_eth_reset.c:22`
- **代码**: `bool (*mtk_check_wifi_busy)(u32 wdma_idx) = NULL; EXPORT_SYMBOL(mtk_check_wifi_busy);`
- **风险**: 该指针初始化为 NULL 并全局导出，本模块内**没有任何调用方检查是否为 NULL**。若外部模块在设置回调前调用该指针，直接 NULL 解引用崩溃。
- **建议**: 在 `mtk_eth_reset.c` 内封装一层包装函数，内部检查指针非 NULL 再调用。

#### [HIGH] #2 — `soc->fwd_config` 假想非 NULL 但未校验

- **文件**: `mtk_eth_soc.c:1236`
- **代码**: `if (priv->soc->fwd_config(priv))`
- **风险**: `soc->fwd_config` 类型为 `int (*fwd_config)(struct fe_priv *priv)`，在 `fe_soc_data` 中定义。虽然所有现有 SoC 实现都提供了该回调，但代码中 **没有 NULL 检查**。若某 SoC 遗漏注册，此处直接调用 NULL 函数指针崩溃。
- **建议**: 增加 `if (priv->soc->fwd_config)` 守卫。

#### [INFO] #3 — 其余函数指针均已检查

以下函数指针在调用前均有 NULL 守卫，审计通过：

| 文件 | 行号 | 指针 | 检查方式 |
|---|---|---|---|
| mtk_eth_soc.c:173 | `priv->soc->set_mac` | `if (priv->soc->set_mac)` |
| mtk_eth_soc.c:383 | `priv->soc->tx_dma` | `if (priv->soc->tx_dma)` |
| mtk_eth_soc.c:670 | `priv->soc->tx_dma` | `if (priv->soc->tx_dma)` |
| mtk_eth_soc.c:1219 | `priv->soc->set_mac` | `if (priv->soc->set_mac)` |
| mtk_eth_soc.c:1270 | `priv->phy->start` | `if (priv->phy)` |
| mtk_eth_soc.c:1273 | `priv->soc->has_carrier` | `if (priv->soc->has_carrier)` |
| mtk_eth_soc.c:1293 | `priv->phy->stop` | `if (priv->phy)` |
| mtk_eth_soc.c:1355 | `priv->soc->switch_init` | `if (priv->soc->switch_init)` |
| mtk_eth_soc.c:1374 | `priv->soc->port_init` | `if (priv->soc->port_init)` |
| mtk_eth_soc.c:1380 | `priv->phy->connect` | `if (priv->phy)` |
| mtk_eth_soc.c:1391 | `priv->soc->switch_config` | `if (priv->soc->switch_config)` |
| mtk_eth_dbg.c:2082 | `lro_dbg_func[x]` | `lro_dbg_func[x] && (ARRAY_SIZE(lro_dbg_func) > x)` |

### 3.2 返回值丢弃风险

#### [MEDIUM] #4 — `device_reset` 失败被忽略

- **文件**: `mtk_eth_soc.c:1532-1534`
- **代码**:
  ```c
  err = device_reset(&pdev->dev);
  if (err)
      dev_err(&pdev->dev, "failed to reset device\n");
  ```
- **风险**: 设备复位失败仅打日志，probe 继续执行。硬件处于未知状态时继续操作后续寄存器，可能导致不可预期行为。
- **建议**: `device_reset` 失败应返回 `err`，终止 probe。

#### [LOW] #5 — `soc->switch_config` 返回值被丢弃

- **文件**: `mtk_eth_soc.c:1391`
- **代码**: `priv->soc->switch_config(priv);`
- **风险**: 函数返回 `int`，返回值未被检查。若 switch 配置失败，驱动无法感知。
- **建议**: 检查返回值，失败时回滚。

#### [MEDIUM] #6 — `SET_PDMA_LRO_BW_THRESHOLD` 宏内含 `return -EINVAL`，且返回值被丢弃

- **文件**: `mtk_eth_dbg.h:237-247`（宏定义），`mtk_eth_dbg.c:2009-2017`（调用方）
- **代码**:
  ```c
  // 宏定义 (dbg.h:241)
  if (MTK_HAS_CAPS(eth->soc->caps, MTK_GLO_MEM_ACCESS)) {
      return -EINVAL;  // ← 宏内部 return！
  }
  
  // 调用方 (dbg.c:2014)
  SET_PDMA_LRO_BW_THRESHOLD(eth, bandwidth);
  ```
- **风险**: 宏内的 `return` 语句从**包含该宏的函数**返回，对读者完全隐蔽。更关键的是，当 `MTK_GLO_MEM_ACCESS` 能力存在时，`hwlro_threshold_ctrl` 返回 -EINVAL，但该函数的 int 返回值在调用链上极有可能被忽略。
- **建议**: 将宏改为内联函数或语句表达式（gnu C），避免隐蔽的 `return`。

#### [INFO] #7 — 寄存器 MMIO 写操作无返回值可检查

`mtk_eth_soc.c` 和 `mtk_eth_dbg.c` 中所有 `fe_w32` / `fe_reg_w32` / `mtk_w32` / `mtk_r32` 调用均无错误返回值，这是 MMIO 访问器的固有设计。此外：

- `mtk_eth_soc.c:1055` — `fe_reg_w32(status_int, ...)` 中断状态清除
- `mtk_eth_soc.c:962` — `fe_reg_w32(rx_intr, ...)` NAPI 退出
- `mtk_eth_dbg.c` 全文件 — 大量调试寄存器读取

所有这些寄存器操作在内核 MMIO 框架下无法返回错误（除非 `ioremap` 失败，见 #8）。**设计上可接受。**

### 3.3 寄存器操作容错风险

#### [HIGH] #8 — `mtk_dbg_r32` 中 `ioremap` 失败导致 NULL 解引用

- **文件**: `mtk_eth_dbg.c:1470-1480`
- **代码**:
  ```c
  static inline u32 mtk_dbg_r32(u32 reg)
  {
      void __iomem *virt_reg;
      u32 val;
  
      virt_reg = ioremap(reg, 32);   // 可能返回 NULL
      val = __raw_readl(virt_reg);   // 若 NULL，崩溃
      iounmap(virt_reg);
  
      return val;
  }
  ```
- **风险**: `ioremap` 在物理地址无效时返回 NULL，接着 `__raw_readl(NULL)` 直接内核崩溃。该函数被 `dbg_regs_read` 用于读取 SGMII 和 WED 寄存器（`mtk_eth_dbg.c:1646-1652`），这些物理地址在内核中可能未正确映射。
- **建议**: 检查 `virt_reg` 是否为 NULL，如果为 NULL 则返回 0 或错误值。

#### [MEDIUM] #9 — `mt798x_iomap` 返回值在调用方被忽略

- **文件**: `mtk_eth_dbg.c:436-454`（定义），`mtk_eth_dbg.c:647`（调用）
- **代码**:
  ```c
  mt798x_iomap();  // dbg.c:647 — 返回值被丢弃
  // 若 iomap 失败，eth_debug.direct_access=0 且 eth_debug.base=NULL
  // 后续 mt7530_mdio_r32 走 MDIO 路径，不会直接崩...
  ```
- **风险**: 虽然 `mt798x_iomap` 失败后 `direct_access=0`，MDIO 路径可工作；但若 `mt7530_mdio_w32/r32` 中的 MDIO 操作也失败（如总线上无设备），`_mtk_mdio_write_c22`/`_mtk_mdio_read_c22` 的返回值被完全忽略（`mtk_eth_dbg.c:472-474` 的写操作和 `493-494` 的读操作），读取到 garbage data 并被使用。
- **建议**: `mt7530_mdio_w32/r32` 应检查 MDIO 操作返回值。

#### [MEDIUM] #10 — DMA 停止等待超时后继续释放

- **文件**: `mtk_eth_soc.c:1303-1313`（`fe_stop`）
- **代码**:
  ```c
  for (i = 0; i < 10; i++) {
      if (fe_reg_r32(FE_REG_PDMA_GLO_CFG) & (FE_TX_DMA_BUSY | FE_RX_DMA_BUSY)) {
          msleep(20);
          continue;
      }
      break;
  }
  // 超时后直接 fe_free_dma，DMA 可能仍在运行
  ```
- **风险**: 如果 DMA 硬件卡死，200ms 超时后驱动会释放 DMA buffer 和描述符内存。此时硬件若仍在运行，可能正在访问已释放的 DMA 内存，导致内存损坏或 IOMMU 错误。
- **建议**: 超时后记录警告并考虑硬件复位。

#### [INFO] #11 — `fe_m32` 锁定正确

- **文件**: `mtk_eth_soc.c:116-126`
- **分析**: `spin_lock` 在读寄存器之前获取，写之后释放。行为正确，无竟态窗口。

#### [INFO] #12 — 调试函数大量寄存器读取无容错

`dbg_regs_read`（`mtk_eth_dbg.c:1482-1660`）读取 50+ 个寄存器，所有 `mtk_r32` 调用均无错误检查。但这是调试功能的正常设计——寄存器读取出错属于调试场景可接受范围。

### 3.4 SER 路径错误传播

#### [MEDIUM] #13 — SER 事件计数器的竟态

- **文件**: `mtk_eth_reset.c:13-14, 40-87`
- **代码**:
  ```c
  static int mtk_rest_cnt;          // 静态变量，无原子保护
  int mtk_wifi_num;                 // 全局，无原子保护
  
  case MTK_WIFI_RESET_DONE:
  case MTK_FE_STOP_TRAFFIC_DONE:
      mtk_rest_cnt--;
      if (!mtk_rest_cnt) {
          complete(&wait_ser_done);  // 通知所有 Wi-Fi 芯片完成
          mtk_rest_cnt = mtk_wifi_num;
      }
      break;
  ```
- **风险**: 多个 Wi-Fi 芯片的 RESET_DONE 事件可能同时到达。`mtk_rest_cnt` 的减法和判断非原子，可能导致：
  1. 在 `mtk_rest_cnt` 到达 0 时过早 `complete(&wait_ser_done)`
  2. 多次 `complete` 调用
  3. 在 Wi-Fi 芯片热插拔事件（ONLINE/OFFLINE）与 RESET 事件交错时，`mtk_wifi_num` 和 `mtk_rest_cnt` 状态不一致
- **建议**: 使用 `atomic_t` 或 spinlock 保护计数器操作。

#### [MEDIUM] #14 — `mtk_stop_fail` 布尔变量无原子保护

- **文件**: `mtk_eth_reset.c:16, 66-67`
- **代码**: `bool mtk_stop_fail;` 被全局访问，在中断/进程上下文中可能同时读写。
- **建议**: 使用 `atomic_t` 或 `WRITE_ONCE`/`READ_ONCE`。

#### [HIGH] #15 — `g_eth` 全局指针在被设置前可被 proc 访问

- **文件**: `mtk_eth_dbg.c:62, 2407` 以及 `mtk_eth_reset.c:27`
- **代码**:
  ```c
  struct mtk_eth *g_eth;               // dbg.c:62，初始为 NULL
  // ...
  int debug_proc_init(struct mtk_eth *eth) {
      g_eth = eth;                     // dbg.c:2407
      // ... 创建 proc 文件
  }
  ```
- **风险**:
  1. Proc 文件在 `g_eth = eth` 之后创建，此路径安全。
  2. 但 `mtk_eth_dbg.c` 中的 `qdma_sched_show`（`g_eth->soc` 解引用）、`qdma_queue_show`、`dbg_regs_read` 等函数直接使用 `g_eth` **完全不做 NULL 检查**。如果 `debug_proc_init` 从未被调用，或 `g_eth` 被重置为 NULL，任何 proc 读操作都导致 NULL 解引用崩溃。
  3. `mtk_eth_reset.c:27` 的 `mtk_set_pse_drop` 有 NULL 检查，这是正确的做法。
- **建议**: 所有 `g_eth` 解引用前检查是否为 NULL。

### 3.5 其他风险

#### [LOW] #16 — `fe_probe` 中 `of_match_device` 返回值隐式信任

- **文件**: `mtk_eth_soc.c:1536-1537`
- **代码**:
  ```c
  match = of_match_device(of_fe_match, &pdev->dev);
  soc = (struct fe_soc_data *)match->data;
  ```
- **风险**: 如果设备和任何 of_match 条目都不匹配，`match` 可为 NULL。`match->data` 会崩溃。但在正常 probe 流程中，不会出现不匹配的设备调用此 probe。
- **建议**: 检查 `match != NULL`。

#### [LOW] #17 — `mii_mgr_read_combine`/`write_combine` 无 mii_bus NULL 检查

- **文件**: `mtk_eth_dbg.c:926-944`
- **风险**:
  ```c
  void mii_mgr_read_combine(struct mtk_eth *eth, u32 phy_addr, u32 phy_register,
                            u32 *read_data) {
      if (mt7530_exist(eth) && phy_addr == 31)
          *read_data = mt7530_mdio_r32(eth, phy_register);
      else
          *read_data = mdiobus_read(eth->mii_bus, phy_addr, phy_register);
      //              ^^^^^^^^^^^^^^^^^^ eth->mii_bus 可能为 NULL
  }
  ```
- 在 `mii_mgr_read_cl45`/`mii_mgr_write_cl45`（`dbg.c:946-953`）中同样问题。
- **建议**: 加 `if (!eth->mii_bus) return` 守卫。

#### [INFO] #18 — `debug_proc_init` 中 proc_create 失败仅打日志

- **文件**: `mtk_eth_dbg.c:2405-2471`
- 所有 `proc_create` 失败只打 `pr_notice`，不阻塞模块加载。这是合理的降级策略。

#### [INFO] #19 — `debug_proc_exit` 中重复的 `remove_proc_entry` 安全检查良好

- **文件**: `mtk_eth_dbg.c:2473-2509`
- 每个 `remove_proc_entry` 前都有 `if (变量)` 检查，安全。

#### [INFO] #20 — `fe_tx_map_dma` 错误路径的 DMA unwinding 正确

- **文件**: `mtk_eth_soc.c:757-769`
- DMA 映射失败后，从起始位置到当前已映射的 descriptor 全部 `fe_txd_unmap`，状态一致。

#### [INFO] #21 — GSO 路径的 `skb_cow_head` 检查正确

- **文件**: `mtk_eth_soc.c:694-698`
- TSO 路径中 `skb_cow_head` 失败会跳转到 `err_out`，不会继续修改 tcp header。

#### [INFO] #22 — `fe_hw_init` 错误消息语义不匹配

- **文件**: `mtk_eth_soc.c:1236-1237`
- **代码**: `if (priv->soc->fwd_config(priv)) netdev_err(dev, "unable to get clock\n")`
- `fwd_config` 是转发配置函数，错误消息却说是"无法获取时钟"，语义不匹配。但这是消息文本问题，非逻辑问题。

---

## 四、风险矩阵排序

| 优先级 | ID | 风险 | 等级 | 发现位置 |
|---|---|---|---|---|
| P0 | #1 | 导出的 NULL 函数指针可供外部模块解引用 | HIGH | mtk_eth_reset.c:22 |
| P0 | #2 | `soc->fwd_config` 无 NULL 检查 | HIGH | mtk_eth_soc.c:1236 |
| P0 | #8 | `ioremap` 失败后 `__raw_readl(NULL)` 崩溃 | HIGH | mtk_eth_dbg.c:1470-1476 |
| P0 | #15 | 多个 proc 函数直接使用 `g_eth` 不检查 NULL | HIGH | mtk_eth_dbg.c 多处 |
| P1 | #4 | `device_reset` 失败不阻止 probe | MEDIUM | mtk_eth_soc.c:1532 |
| P1 | #6 | 宏内含隐蔽 `return`，返回值被丢弃 | MEDIUM | mtk_eth_dbg.h:241 / dbg.c:2014 |
| P1 | #9 | `mt798x_iomap` 返回值被忽略 | MEDIUM | mtk_eth_dbg.c:647 |
| P1 | #10 | DMA 停止超时继续释放内存 | MEDIUM | mtk_eth_soc.c:1303 |
| P1 | #13 | SER 事件计数器竟态 | MEDIUM | mtk_eth_reset.c:51-55 |
| P1 | #14 | `mtk_stop_fail` 无原子保护 | MEDIUM | mtk_eth_reset.c:16 |
| P1 | #17 | `mii_mgr_read_combine` 无 mii_bus NULL 检查 | MEDIUM | mtk_eth_dbg.c:926-944 |
| P2 | #5 | `soc->switch_config` 返回值被丢弃 | LOW | mtk_eth_soc.c:1391 |
| P2 | #16 | `match` 可能 NULL 未检查 | LOW | mtk_eth_soc.c:1536 |
| P3 | #22 | `fwd_config` 错误消息语义不匹配 | INFO | mtk_eth_soc.c:1237 |

---

## 五、按文件风险总结

### `mtk_eth_soc.c` — 2 HIGH, 2 MEDIUM, 2 LOW

- **优点**: 函数指针检查覆盖率高（10/11 已检查），DMA 错误回滚路径正确，中断处理流程标准。
- **主要风险**: `soc->fwd_config` 未检查（#2），`device_reset` 失败未阻断 probe（#4），DMA 停止超时容错差（#10）。
- 这是一个成熟稳定的驱动层，核心路径质量较高，主要风险在初始化和错误传播。

### `mtk_eth_reset.c` — 1 HIGH, 2 MEDIUM

- **优点**: 代码精炼，`mtk_set_pse_drop` 做了 eth NULL 检查。
- **主要风险**: 导出的 `mtk_check_wifi_busy` 函数指针未校验（#1），事件计数器竟态（#13， #14）。
- SER 路径的计时器/计数器同步是最薄弱环节。

### `mtk_eth_dbg.c` — 2 HIGH, 2 MEDIUM

- **优点**: 函数指针数组有边界和 NULL 检查（#3），proc 创建失败做了降级处理（#18）。
- **主要风险**: `ioremap` 返回值未检查（#8），`g_eth` 全局指针无 NULL 守卫（#15），隐蔽宏 `return`（#6）。
- 调试代码质量相对较低，这是常见情况，但崩溃会拖垮整个系统，应优先加固。

---

## 六、建议修复优先级

### 第一梯队（崩溃风险，应立即修复）

1. **#1** — 封装备用函数指针或增加调用侧 NULL 检查
2. **#2** — 给 `soc->fwd_config` 加 NULL 守卫
3. **#8** — `mtk_dbg_r32` 中检查 `ioremap` 返回值
4. **#15** — 所有 `g_eth` 解引用前检查 NULL

### 第二梯队（硬件异常或竟态导致的数据损坏）

5. **#13** — 使用 `atomic_t` 保护 `mtk_rest_cnt`
6. **#14** — 使用 `WRITE_ONCE`/`READ_ONCE` 或 `atomic_t`
7. **#4** — `device_reset` 失败时 return err
8. **#10** — DMA 超时后记录警告+硬件复位
9. **#6** — 将 `SET_PDMA_LRO_BW_THRESHOLD` 改为内联函数
10. **#17** — 加 `eth->mii_bus` NULL 检查

### 第三梯队（防御性改进）

11. **#5** — 检查 `switch_config` 返回值
12. **#16** — 检查 `match != NULL`
13. **#9** — 检查 `mt798x_iomap` 返回值
14. **#22** — 修正错误消息文本

---

*审计结束。*
