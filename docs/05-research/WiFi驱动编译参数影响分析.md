# WiFi 驱动编译参数影响分析

> 基于 immutablewrt MT7992 闭源驱动（mt_wifi7），逐参数分析对稳定性/性能/功能的影响。
> 分析日期：2026-06-27。

---

## 参数列表与结论

### `CONFIG_MTK_WIFI7_LINUX_NET_TXQ_SUPPORT`

- **作用**：将 Linux netdev 默认 TX 队列深度设为 1000（`rtmp.h:252-254`）
- **影响范围**：仅一行 `#define LINUX_DEF_TX_QUEUE_LENGTH 1000`，不涉及 DMA/WED 硬件路径
- **风险评估**：低。队列深度过大可能增加内存占用，但不影响稳定性
- **建议**：保留开启。日常使用无副作用，不需要关闭

### `CONFIG_MTK_HWIFI_RX_PROCESS_WORKQUEUE`

- **作用**：将 RX 数据包处理从 NAPI 软中断改为内核 workqueue 线程
- **影响范围**：56 处条件编译，覆盖 `mtk_pci_dma.c` 的整个 PCI DMA 收发路径
- **工作方式**：
  - 关闭时：WiFi DMA 完成 → NAPI poll（高优先级软中断）→ 立即交给网络栈
  - 开启时：WiFi DMA 完成 → kfifo 缓冲入队 → workqueue 延迟出队 → 交给网络栈
- **风险评估**：极高。在 WED 硬件加速路径上，RX completion 的 workqueue 延迟处理与 WED 直通 eth 的时序不匹配，硬件 DMA 描述符不能及时回收，可能导致 QDMA 队列溢出和 NETDEV WATCHDOG 超时
- **建议**：关闭。日常使用不需要这个参数

### `CONFIG_MTK_WIFI7_OCE_SUPPORT`

- **作用**：WiFi 联盟优化连接体验（Optimized Connectivity Experience）认证功能
- **具体功能**：Beacon 间隔自适应、RRM 邻居报告优化、客户端引导（steering）
- **影响范围**：纯协议层（802.11 管理帧），不涉及 DMA 或硬件加速
- **建议**：日常使用不需要，可关闭

### `CONFIG_MTK_WIFI7_VOW_SUPPORT`

- **作用**：语音优先（Voice over WiFi）QoS，为 VoIP 流量提供更高的 WMM 队列优先级
- **影响范围**：WMM 队列权重参数，纯协议层
- **建议**：无 VoIP 需求可关闭

### `CONFIG_MTK_WIFI7_ZERO_PKT_LOSS_SUPPORT`

- **作用**：零丢包模式。WiFi 漫游切换时暂存数据包，切换完成后重新发送，避免丢包
- **影响范围**：驱动层数据包缓冲逻辑
- **建议**：移动场景有用，固定 AP 不需要，可关闭

---

## QDMA Tx Hang 排查记录

### 现象
- V5.3 固件：0 次
- V9.1 固件：启动阶段 9 次，运行阶段 12 次

### 排查过程
1. 排除诊断宏（13 个调试宏在 V9.1 编译后才加入，不是原因）
2. 排除 mtwifi_cfg DBDC 修正（V5.3 日志同样有 MAC 地址错误，不是新增问题）
3. 确定编译参数差异来自仓库初始导入（commit `4cab5978`，首次提交 `.config` 4008 行）
4. 最可疑参数：`RX_PROCESS_WORKQUEUE`（56 处条件编译改 PCI DMA 路径）

### 验证方案
关闭 `CONFIG_MTK_HWIFI_RX_PROCESS_WORKQUEUE` 重新编译，实机对比 QDMA 挂起次数。

---

## 双固件策略

| 文件 | 用途 | RX_PROCESS_WORKQUEUE |
|------|------|---------------------|
| `configs/tl-7dr7230-v2.config` | 纯净版（日常使用） | 已关闭 |
| `configs/tl-7dr7230-v2-diag.config` | 诊断版（调试用） | 已关闭 |

两个版本唯一差异：诊断版额外开启 13 个 WiFi 调试宏和内核追踪。

---

## 参数功能速查

| 参数 | 分类 | 日常需要 | 风险 |
|------|------|---------|------|
| `LINUX_NET_TXQ_SUPPORT` | 网络栈 | 否 | 低 |
| `RX_PROCESS_WORKQUEUE` | DMA 路径 | 否 | 高 |
| `OCE_SUPPORT` | 协议层 | 否 | 低 |
| `VOW_SUPPORT` | QoS | 需要 VoIP 时 | 低 |
| `ZERO_PKT_LOSS_SUPPORT` | 移动性 | 移动场景 | 中 |
| `LED_CONTROL_SUPPORT` | 功能 | 是 | 无 |
| `MODE_BOTH` / `MODE_STA` | 功能 | AP 模式不需要 | 低 |
