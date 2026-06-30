# WiFi 驱动编译参数影响分析

> 基于 `package/mtk/drivers/mt_wifi7/config.in`（1304 行）和 `configs/tl-7dr7230-v2.config`，逐参数分析对 TL-7DR7230 v2（MT7988D + MT7992 BE7200 iPAiLNA）稳定性/性能/功能的影响。
> 分析日期：2026-06-27；扩展：2026-06-30。

> **版本：V2（2026-06-30 重组）→ V2.1（2026-06-30 深度扩展）** — 从 87 行扩展到覆盖 config.in 全部关键参数。
---

## 1. 当前 .config 已启用参数（核心功能）

> 来源：`configs/tl-7dr7230-v2.config`，这些参数构成设备基本功能基线。

| 参数 | 作用 | 影响范围 |
|------|------|----------|
| `MTK_WIFI7_FIRST_IF_MT7992=y` | 选择 MT7992 (Kite) 为主 WiFi 芯片 | 芯片驱动编译、SKU 决策 |
| `MTK_WIFI7_FIRST_IF_IPAILNA=y` | PA/LNA 类型：内置 PA + 内置 LNA | TX power 校准表选择 |
| `MTK_WIFI7_MODE_AP=m` | AP 模式（非 STA/APSTA） | 编译 AP 相关代码 |
| `MTK_WIFI7_DBDC_MODE=y` | 双频双并发（2.4G + 5G） | 多 profile 管理、频段切换 |
| `MTK_WIFI7_DOT11_BE_SUPPORT=y` | 802.11be (WiFi 7) | EHT 协议栈、MLO 框架 |
| `MTK_WIFI7_DOT11_AX_SUPPORT=y` | 802.11ax (WiFi 6) | HE 协议栈 |
| `MTK_WIFI7_DOT11_VHT_AC=y` | 802.11ac (WiFi 5) | VHT 协议栈 |
| `MTK_WIFI7_DOT11_N_SUPPORT=y` | 802.11n | HT 协议栈 |
| `MTK_WIFI7_DOT11_HE_AX=y` | HE/AX 编译开关 | AX 特性（OFDMA/MU-MIMO/TWT） |
| `MTK_WIFI7_DOT11_EHT_BE=y` | EHT/BE 编译开关 | BE 特性（MLO/320MHz/Puncturing） |
| `MTK_WIFI7_UNIFIED_COMMAND=y` | 统一命令接口 | MCU 命令格式 V2 |
| `MTK_WIFI7_WPA3_SUPPORT=y` | WPA3-SAE 加密 | sae.c（5084 行）、驱动内 4-way handshake |
| `MTK_WIFI7_OWE_SUPPORT=y` | Enhanced Open (OWE) | OWE 加密支持 |
| `MTK_WIFI7_FAST_NAT_SUPPORT=y` | 快速 NAT 框架 | WHNAT 前置条件 |
| `MTK_WIFI7_WHNAT_SUPPORT=m` | WiFi 硬件 NAT | WED/WDMA 与 PPE 的 WiFi 加速绑定 |
| `MTK_WIFI7_VOW_SUPPORT=y` | MediaAir (VOW) QoS | 空时公平、BW 控制、ATF |
| `MTK_WIFI7_RED_SUPPORT=y` | Random Early Drop | 防止 buffer bloat |
| `MTK_WIFI7_TXBF_SUPPORT=y` | 发送波束成形 | DL MU-MIMO 前提 |
| `MTK_WIFI7_MUMIMO_SUPPORT=y` | MU-MIMO | DL/UL 多用户 MIMO |
| `MTK_WIFI7_MBSS_SUPPORT=y` | 多 BSSID | 多个 VAP 共享 Beacon |
| `MTK_WIFI7_WDS_SUPPORT=y` | WDS 桥接 | 无线分布式系统 |
| `MTK_WIFI7_APCLI_SUPPORT=y` | AP-Client 模式 | AP 同时作为 STA 连接上游 |
| `MTK_WIFI7_MAC_REPEATER_SUPPORT=y` | MAC 层中继 | AP+STA 中继模式 |
| `MTK_WIFI7_WSC_INCLUDED=y` | WPS (WiFi Simple Config) | PBC/PIN 配对 |
| `MTK_WIFI7_WSC_V2_SUPPORT=y` | WPS V2 | WPS 2.0 |
| `MTK_WIFI7_DOT11W_PMF_SUPPORT=y` | Protected Management Frames | 802.11w 管理帧保护 |
| `MTK_WIFI7_MT_DFS_SUPPORT=y` | 动态频率选择 | 5GHz DFS 信道支持 |
| `MTK_WIFI7_OCE_SUPPORT=y` | 优化连接体验 | Beacon 自适应、RRM 优化 |
| `MTK_WIFI7_LINUX_NET_TXQ_SUPPORT=y` | NET TX Queue | Linux TX 队列深度 1000 |
| `MTK_WIFI7_GREENAP_SUPPORT=y` | Green AP | AP 省电 |
| `MTK_WIFI7_PCIE_ASPM_DYM_CTRL_SUPPORT=y` | PCIe ASPM 动态控制 | PCIe 链路省电 |
| `MTK_WIFI7_UNIFIED_COUNTRY_CONFIG_SUPPORT=y` | 统一国家码配置 | 国家码管理 |
| `MTK_WIFI7_IGMP_SNOOP_SUPPORT=y` | IGMP Snooping | 组播优化 |
| `MTK_WIFI7_EAP_FEATURE=y` | EAP 特性框架 | 扩展 AP 功能框架 |
| `MTK_WIFI7_DATA_TXPWR_CTRL=y` | 数据帧发射功率控制 | 逐 STA 功率调整 |
| `MTK_WIFI7_UAPSD=y` | UAPSD | STA 省电（WMM Power Save） |
| `MTK_WIFI7_MCAST_RATE_SPECIFIC=y` | 组播速率指定 | 组播速率优化 |
| `MTK_WIFI7_BAND_STEERING=y` | 频段引导 | 2.4G/5G 负载均衡 |
| `MTK_WIFI7_HDR_TRANS_TX_SUPPORT=y` | TX Header Translation | 硬件 header 转换 |
| `MTK_WIFI7_HDR_TRANS_RX_SUPPORT=y` | RX Header Translation | 硬件 header 转换 |

---

## 2. 稳定性/性能关键参数

### `CONFIG_MTK_HWIFI_RX_PROCESS_WORKQUEUE`（已关闭）

- **作用**：将 RX 数据包处理从 NAPI 软中断改为内核 workqueue 线程
- **影响范围**：56 处条件编译，覆盖 `mtk_pci_dma.c` 的整个 PCI DMA 收发路径
- **工作方式**：
  - 关闭时：WiFi DMA 完成 → NAPI poll（高优先级软中断）→ 立即交给网络栈
  - 开启时：WiFi DMA 完成 → kfifo 缓冲入队 → workqueue 延迟出队 → 交给网络栈
- **风险评估**：极高。在 WED 硬件加速路径上，RX completion 的 workqueue 延迟处理与 WED 直通 eth 的时序不匹配，硬件 DMA 描述符不能及时回收，可能导致 QDMA 队列溢出和 NETDEV WATCHDOG 超时
- **建议**：**关闭**。日常使用不需要这个参数

### `CONFIG_MTK_WIFI7_DBDC_MODE`（已开启）

- **作用**：双频双并发（Dual Band Dual Concurrent），让一个 MT7992 同时运行 2.4G + 5G
- **依赖**：自动 select `MULTI_PROFILE_SUPPORT` + `DEFAULT_5G_PROFILE`
- **影响**：驱动维护两套 BBP/MAC/profile，命令线程需要处理 per-band 上下文
- **风险**：DBDC 模式下重载（reload）逻辑较复杂，需 `mtwifi-cfg` 的 `lock -w` 后台异步 + 模块轮询
- **建议**：**保持开启**。本设备标配双频

### `CONFIG_MTK_WIFI7_CFG80211_SUPPORT`（已关闭）

- **作用**：切换到 cfg80211/mac80211 栈，使用 `iw`/`hostapd`/`wpa_supplicant` 标准接口
- **影响**：
  - 开启后：`-DNO_MTK_WEXT_PRIV` 使 `ap_priv_tab[]` 整体不编译，iwpriv 完全不可用
  - 整个控制面切换：`mtwifi-cfg` + LuCI 将不可用
  - 需要 `hostapd-openssl` 处理 WPA3/OWE
- **风险**：极高。切换整个控制面，与现有 LuCI/uci 生态不兼容
- **建议**：**保持关闭**。当前 WEXT 栈工作正常

### `CONFIG_MTK_WIFI7_LINUX_NET_TXQ_SUPPORT`（已开启）

- **作用**：`#define LINUX_DEF_TX_QUEUE_LENGTH 1000`（`rtmp.h:252-254`）
- **影响范围**：仅一行宏定义，不涉及 DMA/WED 硬件路径
- **风险评估**：低。队列深度过大可能增加内存占用，但不影响稳定性
- **建议**：保留开启。日常使用无副作用

### `CONFIG_MTK_WIFI7_FAST_NAT_SUPPORT` + `CONFIG_MTK_WIFI7_WHNAT_SUPPORT`（已开启）

- **作用**：WiFi 硬件 NAT 加速，让 WiFi 流量通过 WED/WDMA 直接注入 PPE
- **依赖链**：FAST_NAT → WHNAT → WLAN_HOOK → `kmod-mediatek_hnat`
- **影响**：WHNAT 两阶段绑定、`hnat_winfo` 写入、WDMA 端口映射
- **风险**：模块加载顺序（HNAT→WARP→WiFi）必须正确；WHNAT hook 为 NULL 时 WiFi 接口注册为 no-op
- **建议**：**保持开启**。关闭会导致 WiFi 流量走 CPU，吞吐大幅下降

### `CONFIG_MTK_WIFI7_RED_SUPPORT`（已开启）

- **作用**：Random Early Drop（随机早期丢包），防止 buffer bloat
- **与 VOW 耦合**：RED bad node 检测直接读取 `pAd->vow_cfg.en_bw_ctrl` 和 `en_airtime_fairness`
- **子模式**：`CFG_RED_HOST_RED`（主机侧 bad node 检测）、`CFG_RED_RAAC_TAIL_DROP`（RAAC 尾部丢弃）、`CFG_RED_HW_ACM`（硬件 ACM）
- **建议**：**保持开启**。防止高负载下 buffer 积压

---

## 3. WiFi 协议与功能参数

### `CONFIG_MTK_WIFI7_WPA3_SUPPORT` + `CONFIG_MTK_WIFI7_OWE_SUPPORT`（已开启）

- **WPA3**：驱动内 `sae.c`（5084 行）完成 SAE 握手和椭圆曲线运算，`bn_lib.c`（6978 行，纯软件 BN 库）。仅在 `CFG80211=n` 时编译
- **OWE**：Enhanced Open，机会性加密
- **建议**：**保持开启**。WPA3 是当前安全标准

### `CONFIG_MTK_WIFI7_DOT11W_PMF_SUPPORT`（已开启）

- **作用**：802.11w Protected Management Frames，保护管理帧不被伪造（防止 deauth 攻击）
- **依赖**：WPA3 需要 PMF，`mtwifi_cfg` 会自动设置 PMF 参数（`PMFMFPC`/`PMFMFPR`/`PMFSHA256`）
- **建议**：**保持开启**

### `CONFIG_MTK_WIFI7_MT_DFS_SUPPORT`（已开启）

- **作用**：5GHz DFS（动态频率选择），检测雷达信号并自动切换信道
- **MT7992 SKU 硬编码影响**：`BW80DedicatedZW=TRUE`，160MHz DFS Zero-Wait 使用 80MHz 专用 out-band（ch 52）
- **建议**：**保持开启**。关闭后 5GHz 只能使用非 DFS 信道（36-48, 149-165）

### `CONFIG_MTK_WIFI7_6G_SUPPORT`（已关闭）

- **作用**：6GHz 频段支持
- **说明**：TL-7DR7230 v2 的 MT7975+MT7979 不支持 6GHz，开启无效
- **建议**：**保持关闭**

### `CONFIG_MTK_WIFI7_ZERO_PKT_LOSS_SUPPORT`（已关闭）

- **作用**：WiFi 漫游切换时暂存数据包避免丢包
- **建议**：固定 AP 不需要，**保持关闭**

### `CONFIG_MTK_WIFI7_TXBF_SUPPORT`（已开启）

- **作用**：发送波束成形，提升下行吞吐
- **依赖**：DL MU-MIMO 的前置条件（etxBfEnCond=0 时 MU-MIMO DL 被强制关闭）
- **建议**：**保持开启**

### `CONFIG_MTK_WIFI7_MUMIMO_SUPPORT`（已开启）

- **作用**：DL/UL 多用户 MIMO
- **子选项**：`MU_RA_SUPPORT`（MU Rate Adaptation）
- **注意**：DL MU-MIMO 依赖 `TXBF_SUPPORT`（beamformer）
- **建议**：**保持开启**

### `CONFIG_MTK_WIFI7_VOW_SUPPORT`（已开启）

- **作用**：MediaAir QoS，含 ATC（Air Time Control）、ATF（Air Time Fairness）、BWCG（Bandwidth Control）、DWRR 调度
- **dat 参数**：20+ 个 `VOW_*` 参数
- **与 RED 耦合**：RED 读取 VOW 配置，两模块必须同步开关
- **建议**：**保持开启**。提供空时公平和 QoS

### `CONFIG_MTK_WIFI7_OCE_SUPPORT`（已开启）

- **作用**：WiFi 联盟优化连接体验认证功能
- **具体功能**：Beacon 间隔自适应、RRM 邻居报告优化、客户端引导（steering）
- **依赖**：需要 `MBO_SUPPORT`（自动 select）
- **建议**：日常使用不需要，可关闭

---

## 4. 调试与诊断参数

> 这些参数在诊断版 config 中开启（`tl-7dr7230-v2-diag.config`），纯净版关闭。

| 参数 | 作用 | 风险 |
|------|------|------|
| `MTK_WIFI7_DEBUGGER_SUPPORT` | 驱动 TX/RX debugger | 增大模块体积，轻微性能影响 |
| `MTK_WIFI7_LINK_TEST_SUPPORT` | 链路测试 | 仅 QA 用 |
| `MTK_WIFI7_ATE_SUPPORT` | ATE/QA 产测 | 增大模块体积 |
| `MTK_WIFI7_FPGA_MODE` | FPGA 仿真模式 | 正常设备不应开启 |
| `MTK_WIFI7_ICVERR_RESET_RRO` | ICV 错误时重置 RRO | 调试用 |

**诊断版额外开启项**（来自 `tl-7dr7230-v2-diag.config`）：13 个 WiFi 调试宏 + 内核追踪（`CONFIG_FTRACE` 系列）。

---

## 5. 不推荐开启的参数

| 参数 | 原因 |
|------|------|
| `MTK_WIFI7_CFG80211_SUPPORT` | 切换整个控制面，与 mtwifi-cfg + LuCI 不兼容 |
| `MTK_WIFI7_MODE_STA` / `MTK_WIFI7_MODE_BOTH` | 设备定位为 AP，STA 模式不需要 |
| `MTK_HWIFI_RX_PROCESS_WORKQUEUE` | 高概率导致 QDMA Tx Hang |
| `MTK_WIFI7_6G_SUPPORT` | 硬件不支持 6GHz |
| `MTK_WIFI7_WARP_V2` | 本仓使用 WARP V3 |
| `MTK_WIFI7_ENTERPRISE_AP_SUPPORT` | 家用场景不需要 802.1X |
| `MTK_WIFI7_PRE_CAL_TRX_SET1/2_SUPPORT` | Pre-calibration 到 Flash，日常不需要 |
| `MTK_WIFI7_RLM_CAL_CACHE_SUPPORT` | RLM 校准缓存，调试用 |
| `MTK_WIFI7_RF_LOCKDOWN_SUPPORT` | RF 锁定，量产用 |
| `MTK_WIFI7_FPGA_MODE` | FPGA 模式，实机不应开启 |
| `MTK_WIFI7_MEMORY_SLIM_SUPPORT` | 内存精简模式，会关闭功能 |
| `MTK_WIFI7_COEX_SUPPORT` | 共存支持（WiFi+BT），本设备无 BT |
| `MTK_WIFI7_AIR_MONITOR` | 空口监控，占用信道时间 |
| `MTK_WIFI7_CSI_SUPPORT` | CSI 数据采集，仅调试用 |
| `MTK_WIFI7_MAP_SUPPORT` | Multi-AP，家用不需要 mesh 框架 |
| `MTK_WIFI7_FTM_SUPPORT` | 精细时间测量，非必需 |
| `MTK_WIFI7_EVENT_NOTIFIER_SUPPORT` | Whole Home Coverage 事件通知，非必需 |
| `MTK_WIFI7_ANDLINK_SUPPORT` | Andlink 协议，非必需 |
| `MTK_WIFI7_FW_BIN_LOAD` | 固件 bin 加载模式，非必需 |
| `MTK_WIFI7_FW_CASAN_SUPPORT` | FW CASAN，调试用 |
| `MTK_WIFI7_PROFILING_SUPPORT` | WiFi profiling，调试用 |
| `MTK_WIFI7_MGMT_TXPWR_CTRL` | 管理帧发射功率控制，非必需 |
| `MTK_WIFI7_CHUTIL_SUPPORT` | 信道利用率，调试用 |
| `MTK_WIFI7_NF_SUPPORT` | 噪声基底，调试用 |
| `MTK_WIFI7_SNIFFER_SUPPORT` | 抓包模式，调试用 |

---

## 6. QDMA Tx Hang 排查记录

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

## 7. 双固件策略

| 文件 | 用途 | RX_PROCESS_WORKQUEUE |
|------|------|---------------------|
| `configs/tl-7dr7230-v2.config` | 纯净版（日常使用） | 已关闭 |
| `configs/tl-7dr7230-v2-diag.config` | 诊断版（调试用） | 已关闭 |

两个版本唯一差异：诊断版额外开启 13 个 WiFi 调试宏和内核追踪。

---

## 8. 参数功能速查总表

| 参数前缀 | 分类 | 本设备状态 | 风险等级 |
|----------|------|-----------|----------|
| `FIRST_IF_MT7992` | 芯片选择 | ✅ 开启 | — |
| `FIRST_IF_IPAILNA` | PA/LNA 类型 | ✅ 开启 | — |
| `MODE_AP` | 工作模式 | ✅ 开启 | — |
| `DBDC_MODE` | 双频双并发 | ✅ 开启 | 中（重载复杂） |
| `DOT11_BE/AX/VHT_AC/N_SUPPORT` | 协议栈 | ✅ 全部开启 | — |
| `HE_AX/EHT_BE` | HE/EHT 编译 | ✅ 开启 | — |
| `UNIFIED_COMMAND` | MCU 命令 | ✅ 开启 | — |
| `WPA3/OWE_SUPPORT` | 加密 | ✅ 开启 | — |
| `FAST_NAT/WHNAT` | WiFi NAT 加速 | ✅ 开启 | 高（加载顺序） |
| `VOW/RED_SUPPORT` | QoS | ✅ 开启 | 中（耦合） |
| `TXBF/MUMIMO` | 波束成形 | ✅ 开启 | 低 |
| `MBSS/WDS/APCLI` | 多 BSS/桥接 | ✅ 开启 | 低 |
| `WSC/WSC_V2` | WPS | ✅ 开启 | 低 |
| `PMF_SUPPORT` | 管理帧保护 | ✅ 开启 | — |
| `DFS_SUPPORT` | DFS | ✅ 开启 | — |
| `OCE_SUPPORT` | 连接优化 | ✅ 开启 | 低 |
| `LINUX_NET_TXQ` | TX 队列 | ✅ 开启 | 低 |
| `GREENAP` | AP 省电 | ✅ 开启 | 低 |
| `PCIE_ASPM_DYM_CTRL` | PCIe 省电 | ✅ 开启 | 低（可能影响延迟） |
| `RX_PROCESS_WORKQUEUE` | RX 处理方式 | ❌ 关闭 | **极高** |
| `CFG80211_SUPPORT` | cfg80211 栈 | ❌ 关闭 | 极高（控制面切换） |
| `6G_SUPPORT` | 6GHz | ❌ 关闭 | —（硬件不支持） |
| `ZERO_PKT_LOSS` | 零丢包 | ❌ 关闭 | 中 |
| `MODE_STA/BOTH` | STA/混合模式 | ❌ 关闭 | — |
| `ENTERPRISE_AP` | 企业 AP | ❌ 关闭 | — |
| `MAP_SUPPORT` | Multi-AP mesh | ❌ 关闭 | — |
| `LED_CONTROL` | LED 控制 | 可选 | 无 |
| `DEBUGGER/ATE/LINK_TEST` | 调试 | ❌ 关闭（纯净版） | 低 |
