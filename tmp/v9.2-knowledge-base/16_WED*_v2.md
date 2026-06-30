# WED（Wireless Ethernet Dispatcher）硬件架构

> 从 `wed_hw.h` (1MB)、`pcie_mac.h` (2.2MB)、`wdma_hw.h` (270KB)、`warp_hw.c` (127KB) 的寄存器定义逆向提取。
> 所有分析基于 MT7988D/MT7992 的 reg_v3_2 版本寄存器。

---

## 1. WED 在系统中的位置

WED 是介于 **WiFi WPDMA（通过 PCIe）** 和 **以太网 WDMA（Frame Engine）** 之间的硬件卸载引擎。

```
┌─────────┐    PCIe     ┌──────────────┐    WDMA     ┌──────────────┐
│  WiFi   │◄──────────►│     WED      │◄──────────►│ Frame Engine │
│ WPDMA   │            │  (0x15010000)│            │    WDMA      │
└─────────┘            └──────────────┘            │ (0x15104800) │
                                                    └──────┬───────┘
                                                           │
                                                    ┌──────▼───────┐
                                                    │  Ethernet    │
                                                    │  GMAC/PHY    │
                                                    └──────────────┘
```

**WED 解决的核心问题**：WiFi 使用 WPDMA 描述符格式，以太网使用 QDMA 描述符格式。两者格式不同，不能直接转发。WED 硬件自动完成描述符格式转换，实现 WiFi→Ethernet 的零拷贝转发——CPU 完全不参与数据路径。

---

## 2. 地址空间布局

| 硬件块 | 物理基地址 | 大小 | 说明 |
|--------|-----------|------|------|
| WED | `0x15010000` | ~4KB | WED 控制、中断、定时器寄存器 |
| WDMA | `0x15104800` | ~1KB | Frame Engine WDMA 寄存器（TX/RX rings） |
| PCIe MAC | `0x106D0000` | ~8KB | PCIe Root Complex/Endpoint MAC 寄存器 |

---

## 3. WED 内部模块架构

WED 内部包含以下硬件子模块（从 `WED_MOD_RST` 的 23 个独立复位域推导）：

### 3.1 数据路径模块

| 模块 | 复位位 | 功能 |
|------|--------|------|
| TX_BM | 0 | TX Buffer Manager — 管理 TX 方向的 DMA 描述符池 |
| RX_BM | 1 | RX Buffer Manager — 管理 RX 方向的 DMA 描述符池 |
| RX_PG_BM | 2 | RX Page Buffer Manager — 管理 RRO 分页 buffer |
| WPDMA_TX_DRV | 8 | WPDMA TX Driver — 处理 WiFi 侧的 TX 描述符 |
| WPDMA_RX_DRV | 9 | WPDMA RX Driver — 处理 WiFi 侧的 RX 控制路径 |
| WPDMA_RX_D_DRV | 10 | WPDMA RX Data Driver — 处理 WiFi 侧的 RX 数据路径 |
| WDMA_TX_DRV | 16 | WDMA TX Driver — 处理以太网侧的 TX 描述符 |
| WDMA_RX_DRV | 17 | WDMA RX Driver — 处理以太网侧的 RX 描述符 |
| WED_TX_DMA | 12 | WED TX DMA — WED 内部的 TX DMA 引擎 |
| WED_RX_DMA | 13 | WED RX DMA — WED 内部的 RX DMA 引擎 |
| TX_PAO | 22 | TX Packet Acceleration Offload |

### 3.2 资源管理模块

| 模块 | 复位位 | 功能 |
|------|--------|------|
| TX_TKID | — | TX Token ID 管理 — 追踪每个未完成的 TX 描述符 |
| RX_TKID | 6 | RX Token ID 管理 — 追踪每个未完成的 RX 描述符 |
| TX_TKID_ALI | 5 | TX TKID Aligner — TKID 对齐/匹配引擎 |
| TX_FREE_AGT | 4 | TX Free Agent — 负责 TX Token 的回收和释放 |

### 3.3 中断和队列管理模块

| 模块 | 复位位 | 功能 |
|------|--------|------|
| WPDMA_INT_AGT | 11 | WPDMA Interrupt Agent — 拦截 WiFi 侧中断 |
| WDMA_INT_AGT | 19 | WDMA Interrupt Agent 0 —拦截以太网侧中断 |
| WDMA_INT_AGT1 | 18 | WDMA Interrupt Agent 1 — 独立 TX/RX 模式下的第二个中断代理 |
| RX_RRO_QM | 20 | RX Reorder Queue Manager — 硬件数据包重排序 |
| RX_ROUTE_QM | 21 | RX Route Queue Manager — 数据包路由决策 |

### 3.4 RRO 相关模块

| 模块 | 复位位 | 功能 |
|------|--------|------|
| WPDMA_RRO3_1_RX_D_DRV | 7 | RRO 3.1 RX Data Driver |
| RRO_RX_TO_PG | 3 | IND_CMD → INFO_PAGE/PN_CHK 转换路径 |

---

## 4. 数据流路径

### 4.1 TX 路径（WiFi → Ethernet）

```
WiFi WPDMA TX Ring
    │
    ▼
WED_WPDMA_TX_DRV  ── 拦截 TX 描述符
    │
    ▼
WED_TX_BM  ── DMA 描述符格式转换
    │
    ▼
WED_WDMA_RX_DRV  ── 写入 WDMA RX Ring
    │
    ▼
WDMA → Frame Engine → GMAC → 以太网
```

### 4.2 RX 路径（Ethernet → WiFi → Host）

```
以太网 → GMAC → Frame Engine → WDMA TX
    │
    ▼
WED_WDMA_TX_DRV  ── 拦截 WDMA TX 描述符
    │
    ▼
WED_RX_ROUTE_QM  ── 路由决策（NETSYS 硬件 或 Host）
    │
    ├──► NETSYS（直接硬件转发，不经 CPU）
    │
    └──► WED_RX_BM
           │
           ├──► WED_WPDMA_RX_D_DRV → PCIe → Host（普通 RX）
           │
           └──► RRO（重排序路径）
                  │
                  ├──► IND_CMD → INFO_PAGE → PN_CHK（RRO 3.0）
                  │
                  └──► RRO_DATA_DRV → WFDMA_RRO → WiFi 芯片（RRO 3.1）
```

---

## 5. 模块使能架构（WED_CTRL）

每个主要功能块都有 **使能/繁忙 对**，支持优雅停止：

| 功能块 | 使能位 | 繁忙位 | 说明 |
|--------|--------|--------|------|
| WPDMA_INT_AGT | bit 0 | bit 1 | 禁止后需等待 busy=0 |
| WDMA_INT_AGT | bit 2 | bit 3 | 禁止后需等待 busy=0 |
| WED_TX_BM | bit 8 | bit 9 | TX Buffer Manager |
| WED_TX_FREE_AGT | bit 10 | bit 11 | TX Token 回收 |
| WED_RX_BM | bit 12 | bit 13 | RX Buffer Manager |
| WED_RX_RRO_QM | bit 14 | bit 15 | RRO Queue Manager |
| WED_RX_ROUTE_QM | bit 16 | bit 17 | Route Queue Manager |
| WED_TX_TKID_ALI | bit 20 | bit 21 | TX TKID Aligner |
| WED_TX_PAO | bit 22 | bit 23 | TX PAO |

**使能/禁止流程**：
```
// 使能
WED_CTRL |= (1 << enable_bit)
// 无需等待

// 禁止
WED_CTRL &= ~(1 << enable_bit)
while (WED_CTRL & (1 << busy_bit))  // 等待硬件完成当前操作
    udelay(CHK_DELAY_US)
```

---

## 6. Token ID 管理

Token ID 是 WED 的核心资源管理机制。

### 6.1 概念

每个通过 WED 转发的 WiFi 帧都携带一个 Token ID（TKID）。TKID 映射到一个 DMA 描述符（描述帧数据在内存中的位置），WED 硬件通过 TKID 追踪每个描述符的生命周期。

### 6.2 TX TKID 池

- **容量**：512 个 token
- **管理方式**：32 组 × 16-bit valid bitmap
- **关键寄存器**：
  - `VB_FREE_0_31` ~ `VB_FREE_480_511`：每 bit 对应一个 token 的空闲状态
  - `VB_USED_0_31` ~ `VB_USED_480_511`：每 bit 对应一个 token 的已使用状态
- **分配**：从空闲池中取一个 token，标记为已使用
- **释放**：WiFi 驱动通过 TX Free Ring 通知 WED 释放 token

### 6.3 RX TKID 池

- **容量**：128 个 token
- **用途**：追踪 RX 路径中未完成的 DMA 传输

### 6.4 Token 泄漏检测

WED 硬件有错误监控：
- `TX_TKID_FREE_ALREADY_FREE`：重复释放 token（double-free）
- `TF_TKID_FIFO_INVLD`：释放了无效的 token ID
- `TF_LEN_ERR`：TX free notify 的字节计数不匹配

---

## 7. 中断架构

### 7.1 中断事件（31 个）

| 位 | 事件 | 触发条件 |
|----|------|---------|
| 1 | RRO3_1_RX_DIDX_FIN | RRO 3.1 RX data ring DMAD 检查完成 |
| 2 | TX_DIDX_FIN0 | TX ring 0 DMAD DDONE 检查完成 |
| 3 | TX_DIDX_FIN1 | TX ring 1 DMAD DDONE 检查完成 |
| 4 | TX_DRV_2_TOPS_INT0 | TX driver ring 0 CIDX 增量 |
| 5 | TX_DRV_2_TOPS_INT1 | TX driver ring 1 CIDX 增量 |
| 8 | TX_BM_LTH | TX BM 低水位（需要更多 DMAD buffer） |
| 9 | TX_BM_HTH | TX BM 高水位（DMAD buffer 充足） |
| 10 | TX_TKID_LTH | TX TKID 低水位（可用 token 不足） |
| 11 | TX_TKID_HTH | TX TKID 高水位（可用 token 充足） |
| 12 | RX_PG_BM_L_BUF | RX page BM 低水位 |
| 13 | RX_PG_BM_H_BUF | RX page BM 高水位 |
| 14 | RX_BM_L_BUF | RX BM 低水位 |
| 15 | RX_BM_H_BUF | RX BM 高水位 |
| 16 | RX_DIDX_FIN0 | RX ring 0 DMAD DDONE 检查完成 |
| 17 | RX_DIDX_FIN1 | RX ring 1 DMAD DDONE 检查完成 |
| 18 | RX_DRV_COHERENT | RX driver 一致性错误（DDONE=0） |
| 20 | TX_FREE_DIDX_FIN0 | TX free ring 0 DDONE 完成 |
| 21 | TX_FREE_DIDX_FIN1 | TX free ring 1 DDONE 完成 |
| 24 | RX_DRV_DMAD_RECYCLE | RX driver 描述符回收 |
| 27 | MID_RDY | MID 就绪（通知 WOCPU） |
| 28 | BUS_MON | 总线监控命中 |
| 29 | RX_TOPS | RX 中断到 TOPS |
| 30 | ERR_MON | 错误事件记录 |
| 31 | FDBK_LEAVE_FULL | 反馈命令 ring 离开满状态 |

### 7.2 中断路由

31 个中断事件通过 4 个独立的 mask 寄存器（`WED_EX_INT_MSK[0..3]`）路由到 4 条物理 IRQ 输出线：

```
31 个中断事件 ──► WED_EX_INT_MSK[0] ──► IRQ0
                ──► WED_EX_INT_MSK[1] ──► IRQ1
                ──► WED_EX_INT_MSK[2] ──► IRQ2
                ──► WED_EX_INT_MSK[3] ──► IRQ3
```

每个 mask 寄存器可以独立选择哪些事件触发该 IRQ 线。

### 7.3 三个中断代理

| 代理 | 功能 | 拦截的中断 |
|------|------|-----------|
| WPDMA_INT_AGT | WiFi 侧中断拦截 | PCIe WPDMA TX ring 完成中断 |
| WDMA_INT_AGT | 以太网侧中断拦截 #0 | WDMA TX/RX ring 完成中断 |
| WDMA_INT_AGT1 | 以太网侧中断拦截 #1 | 独立 TX/RX 模式的第二个 WDMA 中断 |

### 7.4 IRQ 监控（WED_IRQ_MON）

实时显示各中断线的状态：

| 字段 | 位 | 来源 |
|------|-----|------|
| PCIE_IRQ | [3:0] | PCIe INTx 传统中断线 |
| PCIE_MSI_IRQ | [7:4] | PCIe MSI 消息信号中断 |
| WDMA_IRQ | [11:8] | Frame Engine WDMA 中断 |
| WDMA_IRQ1 | [15:12] | 独立 TX/RX 模式 WDMA 中断 |
| CONNSYS_IRQ | [19:16] | CONNSYS WFDMA 中断 |
| WED_IRQ | [31:28] | WED 内部中断 |

---

## 8. 错误监控（WED_ERR_MON）

20+ 个可独立 mask 的错误条件：

| 位 | 错误 | 含义 |
|----|------|------|
| 0 | TF_LEN_ERR | TX free notify 字节计数与 token 对应关系不匹配 |
| 1 | TX_TKID_TIMEOUT | TX TKID 超时未释放 |
| 2 | TX_TKID_FREE_ALREADY_FREE | Double-free：同一个 TKID 被释放两次 |
| 4 | TF_TKID_FIFO_INVLD | TX free FIFO 中的 TKID 无效 |
| 7 | TX_PAO_ERR | TX PAO 引擎错误 |
| 10 | TX_BM_FREE_AT_EMPTY | TX BM 在 FIFO 已空时尝试释放 DMAD |
| 11 | TX_BM_DMAD_RD_ERR | TX BM 读 DMAD 条件错误 |
| 12 | RX_BM_FREE_AT_EMPTY | RX BM 在 FIFO 空时释放 |
| 13 | RX_BM_DMAD_RD_ERR | RX BM 读 DMAD 条件错误 |
| 16 | RX_DRV_R_RESP_ERR | AXI 读响应错误 |
| 17 | RX_DRV_W_RESP_ERR | AXI 写响应错误 |
| 19 | RX_DRV_INTI_WDMA_ENABLED | 初始化时 WDMA RX 已被使能（重复初始化） |
| 20 | RX_DRV_BM_DMAD_COHERENT | 从 BM 获取的 DMAD 已经 DDONE=1（应为 0） |
| 21 | RX_DRV_BM_DMAD_ERROR | DMAD 格式错误 |
| 22 | TX_DMA_R_RESP_ERR | TX DMA AXI 读响应错误 |
| 23 | TX_DMA_W_RESP_ERR | TX DMA AXI 写响应错误 |
| 24 | WPDMA_RRO3_1_RX_D_DRV_ERR | RRO 3.1 data driver 错误 |
| 25 | RX_DRV_GET_BM_DMAD_SKIP | BM 无法提供 DMAD，达到跳过阈值 |
| 29 | RX_ROUTE_QM_ERR | Route QM 错误 |
| 30 | MID_TAKE_IDX_ERR | mid_take_idx 与 fdbk_cmd.mod_idx 不匹配 |

---

## 9. WED 初始化序列

### 9.1 全局初始化（warp_wed_init_hw）

```
1. 读 WED_WPDMA_GLO_CFG
2. 设置：
   - RX_DDONE2_WR：使能 RX DMA 描述符中的 DDONE2 写入
   - TX_DDONE_CHK：使能 TX DDONE 检查
   - TX_DDONE_CHK_LAST：只检查最后 DMAD 的 DDONE
   - RX_DRV_EVENT_PKT_FMT_CHK：自动检测事件包格式版本
   - RX_DRV_UNS_VER_FORCE_4：不支持的版本强制使用 ver 4
   - TXD_VER：使用 HIF TXD V0.1
   - TX_TKID_KEEP：清除（新 TXBM 不需要保留 token ID）
3. 回写 WED_WPDMA_GLO_CFG
```

### 9.2 WDMA 初始化（warp_wdma_init_hw）

```
1. 写 WED_WDMA_CFG_BASE_ADDR：WDMA 物理基地址
2. 写 BASE1：独立 TX/RX 模式
3. 配置 GLO_CFG 偏移 + INT_STA 偏移
4. 配置 RX0/TX0 偏移
5. WED_WDMA_GLO_CFG：
   - TX_DDONE_CHK：使能
   - DYNAMIC_SKIP_DMAD_PREPARE：清除（TXBM 无 buffer 时不能移动 DRV_IDX）
   - DYNAMIC_SKIP_DMAD_THRES_REACH_METHOD：使能
   - TX_RX_SEP：独立 TX/RX 中断路由
6. WED_WDMA_RX_PREF_CFG：
   - DDONE2_EN：使能
   - ENABLE：使能
7. CIDX_DLY_CNT_MAX：清除（禁止延迟 CIDX 写入）
```

### 9.3 Ring 初始化通用模式

所有 ring 遵循相同模式：

```
1. 写 BASE_PTR：描述符 ring 物理基地址（32-bit）
2. 写 MAX_CNT：ring 条目数量（16-bit）
3. 写 CIDX = 0：CPU 消费索引
4. 写 DIDX = 0：DMA 生产索引（仅 TX rings）
5. RST_IDX 寄存器：置位 → 清除 → 重置 ring 索引
6. 重置 prefetch 索引（置位 → 清除）
7. 清除 prefetch FIFO（置位 → 清除）
```

### 9.4 DMA 引擎使能（wed_dma_ctrl）

**TX 路径使能**：
```
WED_GLO_CFG_TX_DMA_EN
WED_WPDMA_GLO_CFG_TX_DRV_EN
WED_WDMA_GLO_CFG_RX_DRV_EN
```

**RX 路径使能**：
```
WED_GLO_CFG_RX_DMA_EN
COPY_DMA_CFG_enable
WED_WPDMA_GLO_CFG_RX_DRV_EN
WED_WDMA_GLO_CFG_TX_DRV_EN
```

**RRO 路径**：
```
RRO_RX_D_RING_CFG_ADDR_2_DRV_EN  (RRO 3.0/3.1)
```

---

## 10. RRO（Rx ReOrder）硬件架构

### 10.1 为什么需要 RRO

WiFi 数据包通过多个 TX 队列发送，不同的包可能经过不同的传输路径（不同天线、不同重传次数），到达接收端时顺序可能乱掉。802.11 协议要求接收端按序列号重新排序后才能递交给上层。

软件重排序需要 CPU 维护 per-STA 的序列号窗口，在 BE7200 满速下每秒处理几十万个包时开销极大。RRO 硬件自动完成重排序。

### 10.2 RRO 版本演进

| 版本 | 实现方式 | 特点 |
|------|---------|------|
| RRO 2.0 | WOCPU 固件执行 | 固件实现，灵活性高但吞吐受限 |
| RRO 3.0 | IND_CMD + PN_CHK | 硬件加速，IND_CMD 触发 → INFO_PAGE 查询 → PN_CHK 验证 |
| RRO 3.1 | 独立 data driver | 分离的数据路径驱动，更高吞吐 |

7230V2 使用 RRO 3.1。

### 10.3 RRO 3.0 初始化（特殊要求）

```
1. 初始化 IND_CMD ring（16 字节对齐）
2. 配置 ACK_SN CR 地址（写入 WFDMA 寄存器计算偏移）
3. 设置 Max Window Size（32/64/128/256/512/1024）
4. 设置 particular SE_ID
5. 初始化 address element 表（1024 SE groups，16 字节对齐）
6. 初始化 PN_CHK 表（1024 sessions，设置 IS_FIRST 标志）
7. 使能 IND_CMD（WED_CTRL）
```

### 10.4 RRO 窗口大小编码

| 编码值 | 窗口大小 |
|--------|---------|
| 0 | 32 |
| 1 | 64 |
| 2 | 128 |
| 3 | 256 |
| 4 | 512 |
| 5 | 1024 |

---

## 11. 复位架构

### 11.1 23 个独立复位域

`WED_MOD_RST` 有 23 个独立复位位（见第 3 节表）。额外：

- **bit 31**：WED 全局复位（复位所有模块）

### 11.2 复位顺序

**TX 流量复位顺序**：
```
1. WED TX DMA
2. WDMA RX DMA
3. WED WDMA RX driver
4. WED TXBM
5. WPDMA TX driver
6. (PAO，如果使能)
```

**RX RRO 流量复位顺序**：
```
1. RRO 3.1 driver
2. RRO 3.0 IND_CMD
3. RRO page driver
4. RRO page BM
5. RRO data driver
6. Route QM
7. WDMA TX driver
8. WDMA TX
9. WED RX DMA
10. WED RX BM
```

### 11.3 复位操作流程

每个模块复位：
```
1. 禁止模块使能（清除 WED_CTRL 对应 enable 位）
2. 轮询等待 busy 位清零（超时 = WED_POLL_MAX × CHK_DELAY_US）
3. 置位 WED_MOD_RST 复位位（硬件自动清零）
```

---

## 12. WDMA 硬件（0x15104800）

### 12.1 Ring 架构

| 资源 | 数量 | 索引宽度 |
|------|------|---------|
| TX rings | 4 | 最大 65535 条目（16-bit index） |
| RX rings | 4 | 最大 65535 条目（16-bit index） |

每个 ring 4 个寄存器：BASE_PTR（32-bit）、MAX_CNT（16-bit）、CTX/CRX（CPU 索引）、DTX/DRX（DMA 索引）。

### 12.2 AXI 配置

- 总线宽度：可配置 burst size（3-bit，0-7）
- 未完成传输：最多 15 个
- 跨 4KB 边界控制
- CDM guard band 保护：16B–240B
- 支持 write-back DDONE
- 支持字节序交换（大端/小端转换）

### 12.3 内部 FIFO 架构

**TX DMA FIFO 链**：
```
Parser FIFO → Command FIFO → DMAD FIFO → Arrange FIFO
```

**RX DMA FIFO 链**：
```
Parser FIFO → Command FIFO → DMAD FIFO → Arrange FIFO
  → Length FIFO → WID FIFO → BID FIFO
```

每个 FIFO 有 clear/empty/full 状态位供调试。

### 12.4 QoS 调度器

TX 调度器支持 per-queue 配置（Q0/Q1 和 Q2/Q3 分组），有全局调度配置寄存器。

### 12.5 Prefetch 引擎

TX 和 RX 都有 prefetch 引擎：
- 可独立使能/禁止
- 支持 DDONE/DONE2 检查
- 可配置 prefetch FIFO 深度
- SIDX（起始索引）可通过 toggle 位清除

---

## 13. PCIe MAC 硬件（0x106D0000）

### 13.1 总线配置

| 参数 | 值 | 说明 |
|------|-----|------|
| 数据路径宽度 | 256 bits | 内部总线位宽 |
| 未完成读请求 | 256 | 可同时处理的 PCIe 读请求 |
| 未完成写请求 | 256 | 可同时处理的 PCIe 写请求 |
| 最大 payload | 4096 字节 | PCIe TLP 最大载荷 |
| 最大读请求 | 4096 字节 | PCIe 最大读请求大小 |
| Product ID | 0x511 | 产品标识 |

### 13.2 PCIe 链路能力

| 参数 | 支持值 |
|------|--------|
| 链路宽度 | x1, x2, x4, x8, x16 |
| 速率 | 2.5, 5.0, 8.0, 16.0 GT/s（Gen1-4） |
| 功能数 | 最多 8 |
| 虚拟通道 | 1 |
| 核心类型 | Native Endpoint 或 Rootport |

### 13.3 DMA 引擎（8 通道）

每个 DMA 引擎（0x40 字节步长）包含：
- 源和目标 AXI 参数（ID, burst size）
- 64-bit 源/目标地址
- 传输长度
- 控制/状态/完成标志
- 已处理长度（只读）
- 共享访问控制

DMA 中断状态寄存器跟踪每个通道的中断。

### 13.4 地址转换（ATR）

- 2 个 PCIe 窗口（WIN0, WIN1），每个 8 个转换条目
- 2 个 AXI slave 窗口（SLV0, SLV1），每个 6 个转换条目
- 每个条目包含：源地址、转换地址、转换参数、地址 mask

### 13.5 中断基础设施

- 本地中断 mask（set/clear/status）
- Host 中断 mask/status
- 自动清除的软件触发
- DMA 逐通道中断状态
- ADT 中断状态
- 挂起中断寄存器

### 13.6 电源管理

- ASPM 控制
- L1 子状态支持
- LTR（Latency Tolerance Reporting）值
- 低功耗控制
- PM 控制/状态

---

## 14. 硬件能力总览

| 能力 | 规格 |
|------|------|
| **TX rings** | 2（WPDMA） |
| **RX rings** | 2 data + 最多 3 RRO page rings |
| **WDMA TX rings** | 1（RX 卸载路径） |
| **WDMA RX rings** | 2（TX 卸载路径） |
| **Ring 深度** | 最大 65535 条目 |
| **TX TKID 池** | 512 tokens |
| **RX TKID 池** | 128 tokens |
| **PCIe DMA 引擎** | 8 通道 |
| **PCIe 链路** | 最高 Gen4 x16（16 GT/s） |
| **内部总线** | 256-bit, 256 未完成 R/W, 4096B payload |
| **ATS 窗口** | 2 PCIe × 8 条目 + 2 AXI slave × 6 条目 |
| **路由规则** | 16 读 + 16 写 + 16 仲裁 + 16 优先级 |
| **IRQ 输出线** | 4 条物理线 |
| **中断代理** | 3 个（WPDMA, WDMA0, WDMA1） |
| **RRO 会话** | 最多 1024（PN check 表） |
| **RRO 窗口** | 32/64/128/256/512/1024 |
| **IGRS 源** | 4 个（RTQM_QUE, WO, RRO, DBG） |
| **IGRS 目标** | NETSYS 硬件, Host Ring0, Host Ring1 |
| **复位域** | 23 个独立 |
| **错误监控** | 20+ 错误类型 |

---

## 15. 核心设计模式

### 15.1 Read-Modify-Write

所有寄存器修改都遵循：读取 → 修改位 → 回写。无盲写。

### 15.2 Busy-Wait 轮询

所有停止/复位序列使用 `wed_busy_chk()`，超时 = `WED_POLL_MAX × CHK_DELAY_US`。

### 15.3 Toggle 复位

Ring 索引和 prefetch 使用 toggle 模式：写 1 置位 → 写 0 清除。

### 15.4 编译时特性开关

代码广泛使用编译宏控制：
- `WED_TX_SUPPORT` / `WED_RX_SUPPORT` — TX/RX 卸载
- `WED_RX_D_SUPPORT` — RX 数据路径
- `WED_RX_HW_RRO_2_0` / `3_0` / `3_1` — RRO 版本
- `WED_HW_TX_SUPPORT` / `WED_HW_RX_SUPPORT` — 硬件加速
- `WED_PAO_SUPPORT` — Packet Acceleration Offload
- `WED_BMU_SUPPORT` — Buffer Management Unit (TKID-based)
- `WED_DELAY_INT_SUPPORT` — 延迟中断
