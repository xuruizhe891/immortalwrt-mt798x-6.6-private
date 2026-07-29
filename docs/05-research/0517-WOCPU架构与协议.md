# WOCPU（WiFi Offload CPU）架构与协议

> **版本**: v9.2 | **日期**: 2026-06-30 | **设备**: TL-7DR7230 v2 (MT7988D + MT7992)
> **阅读范围**: `warp_wo.h/c`, `warp_ccif.h/c`, `warp_fwdl.c`, `warp_woctrl.h`, `warp_woif.h` 共 7 个源文件
> **ISA 修正**: 早期版推测为 RISC-V（RV32IMC）。固件二进制 strings 提取到 FreeRTOS `portable/GCC/NDS32/port.c` 路径，证实 ISA 为 Andes NDS32（AndeStar V3）。

---

## 1. WOCPU 是什么

WOCPU（WiFi Offload CPU）是 MT7988D SoC 中专门用于 WiFi 卸载处理的 **Andes NDS32 处理器**。它不是主 CPU（ARM A73），而是一个独立的协处理器，运行 MediaTek 闭源固件（FreeRTOS v10.0.0），负责加速 WiFi 数据路径中的计算密集任务。

MT7988D 有 **3 个 WOCPU**，每个对应一个 WED（Wireless Ethernet Dispatcher）实例，分别处理不同 WiFi band 的卸载任务。

**为什么需要 WOCPU：**
- 纯硬件（WED/WDMA）只能做简单的 DMA 转发，无法处理需要状态管理的任务
- RRO（Rx ReOrder）：WiFi 数据包可能乱序到达，需要重新排序后才能递交——这需要维护 per-STA 的序列号状态，在 RRO 2.0 模式下由 WOCPU 固件完成（RRO 3.x 已卸载到 WED 硬件）
- Token 池监控：WED 硬件通过 BM v2 FREE_FORMAT 机制自动管理 Token 分配/回收（TX_BM、TX_TKID_ALI、TX_FREE_AGT 等硬件模块），WOCPU 仅做异常兜底与统计
- STA/BSS/DEV 信息管理：维护 WiFi 客户端的状态表，供硬件卸载引擎查询
- 异常处理：收集崩溃信息、触发恢复流程

**与主 CPU 的关系：**
- 主 CPU 通过 **CCIF（Cross-Core Interface）** 硬件总线与 WOCPU 通信
- 通信方式是 **DMA ring buffer**：主 CPU 写入 TX ring，WOCPU 写入 RX ring
- WOCPU 不直接访问 DDR——固件运行在内部 ILM（Internal Local Memory），数据缓冲区在 EMI（External Memory Interface）区域

### 1.1 与 Andes WM/WA MCU 的关系

WOCPU 与 WM/WA 使用**同一种 ISA 家族**（均为 Andes NDS32 / AndeStar V3），但：

- **通信方式不同**：WOCPU 使用 CCIF 硬件总线（DMA ring buffer），WM/WA 使用共享内存+中断（传统 MCU 通道）
- **寄存器空间不同**：WOCPU 占用 V3 寄存器空间（`reg_v3/`，前缀 `WOX`），WM/WA 占用 V2 寄存器空间（`reg_v2/`），硬件寄存器块完全隔离
- **不在同一枚举**：WOCPU 不在 `fwdl.h` 的 `enum target_cpu`（WM_CPU=0, WA_CPU=2）中——它不走 MCU 固件加载框架
- **OS 不同**：WOCPU 运行 FreeRTOS v10.0.0，WM/WA 运行其他 RTOS 或裸机代码

由于 WOCPU 与 WM/WA 的通信协议和寄存器空间完全不同，即使 ISA 相同，也不存在代码复用或 ABI 共享。

---

## 2. 整体架构

```
┌──────────────────────────────────────────────────────────────────┐
│                     Linux Host (ARM A73)                         │
│                                                                  │
│  ┌─────────────┐   ┌──────────────┐   ┌──────────────────────┐  │
│  │ WiFi Driver  │   │ WARP/WED Core│   │  WOCPU Manager       │  │
│  │ (mt_wifi7)   │◄──┤              │◄──┤  (warp_wo.c)         │  │
│  │             │   │              │   │                      │  │
│  └─────────────┘   └──────────────┘   │  ┌────────────────┐  │  │
│                                       │  │ CCIF Driver    │  │  │
│                                       │  │ (warp_ccif.c)  │  │  │
│                                       │  └───────┬────────┘  │  │
│                                       └──────────┼───────────┘  │
│                                                  │              │
│                          CCIF 硬件总线            │              │
│                          ┌───────────────────────┼──────┐       │
│                          │ TX Ring (channel 0)   │      │       │
│                          │ RX Ring (channel 1)   │      │       │
│                          │ Exception (channel 7) │      │       │
│                          └───────────────────────┼──────┘       │
└──────────────────────────────────────────────────┼──────────────┘
                                                   │
                         ┌─────────────────────────┼──────┐
                         │         WOCPU                  │
                         │  (Andes NDS32 协处理器)         │
                         │                                │
                         │  ┌──────────────────────────┐  │
                         │  │ 闭源固件 (RTOS)           │  │
                         │  │ - WED/WiFi 卸载          │  │
                         │  │ - RRO (Rx ReOrder)       │  │
                         │  │ - STA/BSS/DEV 状态管理   │  │
                         │  │ - 性能剖析 (Profiling)    │  │
                         │  │ - 异常日志 (Exception)    │  │
                         │  └──────────────────────────┘  │
                         └────────────────────────────────┘
```

---

## 3. CCIF 总线通信协议

### 3.1 CCIF 是什么

CCIF（Cross-Core Interface）是 MediaTek 设计的跨处理器通信硬件总线。在 MT7988D 中，它连接 ARM A73（Host AP）和 Andes NDS32 WOCPU。

**为什么用 CCIF 而不是共享内存：**
- 共享内存需要软件轮询或额外的中断线，延迟不确定
- CCIF 硬件自动管理生产者/消费者索引（DIDX/CIDX），CPU 只需写寄存器即可通知对端
- CCIF 有专用的中断线，延迟可预测（单次寄存器写入延迟约 <100ns；端到端中断通知延迟包含总线仲裁、跨时钟域和 WOCPU 中断响应，具体数值未测量，标注为不确定）

### 3.2 通道分配

CCIF 有 8 个逻辑通道（channel 0-7），本仓库使用其中 3 个：

| 通道 | 常量 | 方向 | 用途 |
|------|------|------|------|
| 0 | `AP2WO_TXCH_NUM` | Host → WOCPU | 命令/数据发送 |
| 1 | `AP2WO_RXCH_NUM` | WOCPU → Host | 事件/数据接收 |
| 7 | `AP2WO_RXCH_NUM_WO_EXCEPTION` | WOCPU → Host | WOCPU 异常通知 |

通道 7 与通道 1 共享同一个 IRQ。ISR 通过读取 CCIF RX 通道号寄存器区分：bit 1 置位=数据到达，bit 7 置位=异常。

### 3.3 DMA Ring 寄存器布局

每个 ring 由 4 个 MMIO 寄存器描述，以 dword-number 偏移索引：

**TX Ring（channel 0）：**
| 寄存器 | dnum | 偏移 | 内容 |
|--------|------|------|------|
| base_addr | 0 | +0x00 | Ring descriptor 物理基地址 |
| cnt | 1 | +0x04 | Ring 条目数量 |
| cidx | 2 | +0x08 | Consumer index（WOCPU 写，Host 读）|
| didix | 3 | +0x0C | Device index（Host 写，WOCPU 读）|

**RX Ring（channel 1）：**
| 寄存器 | dnum | 偏移 | 内容 |
|--------|------|------|------|
| base_addr | 4 | +0x10 | Ring descriptor 物理基地址 |
| cnt | 5 | +0x14 | Ring 条目数量 |
| cidx | 6 | +0x18 | Consumer index（Host 写）|
| didix | 7 | +0x1C | Device index（WOCPU 写）|

寄存器在 CCIF MMIO 空间的地址 = `base_addr + dnum * 4`。

### 3.4 DMA Descriptor 格式（bus_dmad）

每个 ring 条目是一个 32 字节的 DMA 描述符：

```
Offset  Size  Field        说明
─────────────────────────────────────
0x00    4     sdp0         源/目标物理地址（payload buffer）
0x04    4     ctrl         控制字：SD_LEN0(长度) | LAST_SEC0 | DMA_DONE
0x08    4     sdp1         第二指针（未使用）
0x0C    4     info         信息字段（未使用）
0x10    16    reserved[4]  保留（填充到 32 字节对齐）
```

**ctrl 字段位定义：**
- **SD_LEN0**：payload 数据长度（bits [15:0]），实际占用由 `WED_CTL_SD_LEN0` 和 `WED_CTL_SD_LEN0_SHIFT` 决定
- **LAST_SEC0**：标记为最后一个数据段（单段传输中始终为 1）
- **DMA_DONE**：生产者置 1 表示数据就绪，消费者处理后清 0

**为什么 32 字节对齐：** 匹配 ARM Cortex-A73 的 cache line 大小，避免 false sharing 和 cache line bouncing。

### 3.5 通信流程

**Host → WOCPU（TX）**：
```
woif_bus_tx(idx, msg, msg_len)
  1. spin_lock(&tx_ring.lock)
  2. 读取 CCIF HW 的 DIDX/CIDX，计算下一个可用空位
     若 ring 满 → 返回 -1（调用者需重试）
  3. dma_sync_single_for_cpu() → 确保 CPU 可见
  4. memcpy(msg → pkt_va) → 拷贝消息到 DMA buffer
  5. dma_sync_single_for_device() → 刷新到设备可见
  6. 写 descriptor ctrl = SD_LEN0 | LAST_SEC0 | DMA_DONE
     使用 WRITE_ONCE() 确保原子性
  7. 更新 CCIF HW DIDX 指针（通知硬件有新数据）
  8. ccif_kickout → warp_ccif_kickout → 触发 WOCPU 中断
  9. spin_unlock()
```

**WOCPU → Host（RX）**：
```
CCIF IRQ → woif_bus_isr()
  1. ccif_pre_rx → 禁用 CCIF ISR（避免重入）
  2. tasklet_hi_schedule(&bus->rx_task) → 调度 tasklet
  3. 返回 IRQ_HANDLED（ISR 保持极短）

bus_rx_task() [tasklet 上下文]
  1. check_exception() → 如果 WOCPU 异常：
     a. dma_unmap 异常 log buffer
     b. dump 32KB 崩溃日志到 kernel log
     c. 调用 AEE（Android Exception Engine，如果配置了）
     d. 设置状态 = WO_STATE_WF_RESET
     e. 触发 WiFi chip reset
  2. spin_lock(&rx_ring.lock)
  3. 循环读取 CCIF HW DIDX/CIDX
     每次迭代：
     a. 检查描述符 DMA_DONE 位
     b. 如果就绪：dma_unmap → 提取 payload → 
        warp_cmd_process_wo_ring() 分发到注册的事件处理器
     c. 如果未就绪：dbg_ddone_check++
        - <10 次：reschedule tasklet（等待 WOCPU 完成写入）
        - ≥10 次：dump CCIF ring 状态，发送 WO_CMD_CCIF_RING_DUMP
     d. 更新 CCIF HW CIDX
     e. re-read DIDX/CIDX
  4. 如果还有待处理数据：reschedule tasklet
  5. spin_unlock()
  6. ccif_post_rx → 发送 ACK 到 CCIF HW，重新使能 ISR
```

**设计要点：**
- ISR 尽量短（只禁用中断 + 调度 tasklet），所有实际工作在 tasklet 中完成
- "10 次重试"机制：防止 WOCPU 偶尔慢导致的误报，但 10 次连续失败说明硬件或固件已经卡死
- tasklet 使用 `tasklet_hi_schedule` 而非 `tasklet_schedule`，获得更高优先级

---

## 4. WOCPU 固件加载

### 4.1 固件镜像来源

**MCU 模式（本仓库使用）**：
- 固件文件名格式：`<CHIP>_WOCPU<N>_RAM_CODE_release.bin`
- 例如：`MT7992_WOCPU0_RAM_CODE_release.bin`
- 路径：`/lib/firmware/`
- 通过 Linux `request_firmware_direct()` API 加载
- 备选：如果 `CONFIG_WARP_WO_EMBEDDED_LOAD=y`，使用编译时内嵌的固件

**Host 模式（.ko 独立加载）**：
- WOCPU 固件由独立的 kernel module 加载
- 主驱动通过 `complete()`/`wait_for_completion()` 同步

### 4.2 固件镜像格式（V3 Trailer）

固件二进制尾部包含元数据（trailer），格式版本为 V3：

```
固件二进制末尾：
├── Common Trailer (FW_V3_COMMON_TAILER_SIZE 字节)
│   ├── chip_id:      1 byte   (芯片 ID，如 0x7992)
│   ├── eco_ver:      1 byte   (芯片版本)
│   ├── num_of_region: 1 byte  (内存区域数量)
│   ├── format_ver:   1 byte   (格式版本 = 3)
│   ├── format_flag:  1 byte   (格式标志)
│   ├── reserved:     2 bytes
│   ├── ram_ver:      16 bytes (固件版本字符串，如 "1.0.0")
│   ├── ram_built_date: 16 bytes (编译日期，如 "20240101")
│   └── crc:          4 bytes  (整个固件的 CRC32)
│
├── Region N Trailer (FW_V3_REGION_TAILER_SIZE 字节)
│   ├── decomp_crc:       4 bytes  (解压后 CRC)
│   ├── decomp_len:       4 bytes  (解压后大小)
│   ├── decomp_block_size: 4 bytes (解压块大小)
│   ├── reserved:         4 bytes
│   ├── dl_addr:          4 bytes  (目标物理地址)
│   ├── dl_len:           4 bytes  (压缩/原始数据长度)
│   └── dl_feature_set:   1 byte   (特性集标志)
│
├── Region N-1 Trailer
├── ...
└── Region 0 Trailer
```

**解析顺序**：从文件末尾反向遍历。先读 Common Trailer（固定偏移），获取 `num_of_region`，然后逐个读 Region Trailer。

### 4.3 完整内存布局

| 区域 | WOCPU0 | WOCPU1 | WOCPU2 | 大小 | 用途 |
|------|--------|--------|--------|------|------|
| EMI (固件) | 0x4f600000 | 0x4f640000 | 0x4f680000 | 256KB | 固件代码+数据 (DDR) |
| ILM (指令 SRAM) | 0x151e0000 | 0x152e0000 | 0x153e0000 | 32KB | 指令本地内存 |
| DLM (数据 SRAM) | 0x151e8000 | 0x152e8000 | 0x153e8000 | 8KB | 数据本地内存 |
| CPUBOOT | 0x15194000 | 0x15294000 | 0x15394000 | 4KB | MCU 配置寄存器块 |
| MCUSYS_HS | 0x15195000 | 0x15295000 | 0x15395000 | 4KB | MCU 高速控制 (时钟/电源) |
| CCIF | 0x151a5000 | 0x152a5000 | 0x153a5000 | 4KB | 跨核通信接口 |
| MCUSYS_RESET | 0x15194050 | 0x15294050 | 0x15394050 | 4B | CPU 子系统复位寄存器 |
| wo_data (共享) | 0x4f700000 | -- | -- | 8MB | 三个 WOCPU 共享数据区 |

DTS reserved-memory 定义 (`mt7988a.dtsi` L204-224):
```dts
wo_emi0:  wo-emi@4f600000  { reg = <0 0x4f600000 0 0x40000>;  no-map; };
wo_emi1:  wo-emi@4f640000  { reg = <0 0x4f640000 0 0x40000>;  no-map; };
wo_emi2:  wo-emi@4f680000  { reg = <0 0x4f680000 0 0x40000>;  no-map; };
wo_data:  wo-data@4f700000 { reg = <0 0x4f700000 0 0x800000>;
                              no-map; shared = <1>; };
wo_ilm0: syscon@151e0000 { compatible = "mediatek,mt7988-wo-ilm", "syscon";
    reg = <0 0x151e0000 0 0x8000>; };
wo_dlm0: syscon@151e8000 { compatible = "mediatek,mt7988-wo-dlm", "syscon";
    reg = <0 0x151e8000 0 0x2000>; };
wo_cpuboot0: syscon@15194000 { compatible = "mediatek,mt7988-wo-cpuboot", "syscon";
    reg = <0 0x15194000 0 0x1000>; };
wo_ccif0: syscon@151a5000 { compatible = "mediatek,mt7988-wo-ccif", "syscon";
    reg = <0 0x151a5000 0 0x1000>; interrupts = <GIC_SPI 211 IRQ_TYPE_LEVEL_HIGH>; };
```

WOCPU 地址偏移规律：核心间偏移为 `WOCPU_MCUSYS_OFFSET = 0x100000`（`warp_mt7988.c` L42）。

MCUSYS 高速控制寄存器 (`wox_mcu_cfg_hs.h`):
- `WOX_APSRC` (offset 0x070): 电源控制 — IDLE/REQ/POWOFF/DDREN
- `WOX_MCU_CG` (offset 0x29C): 时钟门控
  - WO0CPU_GT_CKEN[0] — WO0 CPU 时钟
  - WO1CPU_GT_CKEN[16] — WO1 CPU 时钟
  - AXI_CLK_EN[3] — AXI 总线时钟
  - MCUSYS_CLK_EN[11] — MCU 系统时钟

### 4.4 加载流程（MCU 模式）

```
warp_fwdl(warp)
  │
  ├── 1. done_check → 如果 BOOT 区域已初始化 → 返回 WARP_ALREADY_DONE_STATUS
  │
  ├── 2. init → 映射 4 个内存区域
  │
  ├── 3. write_wed_idx → 向 BOOT 寄存器写入 WED 实例编号
  │
  ├── 4. do_fwdl → 下载固件
  │     ├── warp_fw_init() → request_firmware_direct() 加载 .bin 文件
  │     ├── 解析 V3 Trailer（chip_id, num_of_region, 各 region 信息）
  │     ├── 对每个 region：
  │     │   ├── 匹配 dl_addr 与 ioremap'd 区域的物理地址
  │     │   ├── memcpy 固件数据到 ioremap'd 地址
  │     │   └── 如果 shared 且已下载 → 跳过
  │     ├── warp_fwdl_write_start_address() → 写启动地址到 BOOT 寄存器
  │     └── warp_fwdl_reset() → 复位 WOCPU 使其开始执行
  │
  ├── 5. ready_check → 轮询 BOOT 寄存器
  │     超时 = 3 秒 (FW_DL_TIMEOUT)
  │     WOCPU 启动成功后会将 BOOT 寄存器清零
  │     超时未清零 → 返回 -1（加载失败）
  │
  └── 6. 成功：free firmware buffer，iounmap 所有区域
```

**为什么加载完后要 iounmap：** 固件已经拷贝到 WOCPU 的内部 RAM（ILM），不再需要 Host 侧的内存映射。保留映射只会浪费内核虚拟地址空间。

---

## 5. WOCPU 命令协议

### 5.1 命令模型

Host 通过 `warp_msg_send_cmd()` 向 WOCPU 发送命令。命令结构包含：

| 字段 | 说明 |
|------|------|
| `cmd_id` | 命令 ID（`enum wo_cmd_id`） |
| `to_id` | 目标模块 = `MODULE_ID_WO` |
| `wait_type` | `WARP_MSG_WAIT_TYPE_NONE`（发送即忘）或等待响应 |
| `timeout` | 响应超时，例如 3000ms |
| `rsp_hdlr` | 响应处理函数（fire-and-forget 时为空） |
| `msg` | 命令 payload 指针 |
| `msg_len` | payload 长度 |

### 5.2 命令列表

| 命令 | ID | 用途 | Payload |
|------|-----|------|---------|
| `WO_CMD_WED_CFG` | 0x0000 | 配置 WED ring 参数 | `wo_cmd_wedcfg_para` |
| `WO_CMD_WED_RX_STAT` | 0x0001 | 请求/更新 WED RX 统计 | `wo_cmd_rxstat_para` |
| `WO_CMD_RRO_SER` | 0x0002 | Rx ReOrder 服务命令 | — |
| `WO_CMD_DBG_INFO` | 0x0003 | 调试信息查询 | — |
| `WO_CMD_DEV_INFO` | 0x0004 | 设备信息更新 | `_CMD_DEVINFO_UPDATE_T` + TLV |
| `WO_CMD_BSS_INFO` | 0x0005 | BSS 信息更新 | `_CMD_BSSINFO_UPDATE_T` + TLV |
| `WO_CMD_STA_REC` | 0x0006 | STA 记录更新 | `_CMD_STAREC_UPDATE_T` + TLV |
| `WO_CMD_DEV_INFO_DUMP` | 0x0007 | Dump 设备信息（调试） | — |
| `WO_CMD_BSS_INFO_DUMP` | 0x0008 | Dump BSS 信息（调试） | — |
| `WO_CMD_STA_REC_DUMP` | 0x0009 | Dump STA 记录（调试） | — |
| `WO_CMD_BA_INFO_DUMP` | 0x000A | Dump Block Ack 信息（调试） | — |
| `WO_CMD_FBCMD_Q_DUMP` | 0x000B | Dump 固件命令队列 | — |
| `WO_CMD_FW_LOG_CTRL` | 0x000C | 控制固件日志 | — |
| `WO_CMD_LOG_FLUSH` | 0x000D | 刷新固件日志 | — |
| `WO_CMD_CHANGE_STATE` | 0x000E | 切换 WOCPU 状态 | — |
| `WO_CMD_CPU_STATS_ENABLE` | 0x000F | 使能 CPU 统计 | — |
| `WO_CMD_CPU_STATS_DUMP` | 0x0010 | Dump CPU 统计 | — |
| `WO_CMD_EXCEPTION_INIT` | 0x0011 | 初始化异常处理 | `wo_cmd_query`（arg0=DMA物理地址, arg1=大小） |
| `WO_CMD_PROF_CTRL` | 0x0012 | 性能剖析控制 | — |
| `WO_CMD_STA_BA_DUMP` | 0x0013 | Dump STA BA 状态 | — |
| `WO_CMD_BA_CTRL_DUMP` | 0x0014 | Dump BA 控制 | — |
| `WO_CMD_RXCNT_CTRL` | 0x0015 | RX 计数控制 | — |
| `WO_CMD_RXCNT_INFO` | 0x0016 | RX 计数信息 | — |
| `WO_CMD_SET_CAP` | 0x0017 | 设置能力标志 | — |
| `WO_CMD_CCIF_RING_DUMP` | 0x0018 | Dump CCIF ring 状态 | — |

### 5.3 事件列表

WOCPU 通过 RX ring 向 Host 发送事件：

| 事件 | ID | 用途 | Payload |
|------|-----|------|---------|
| `WO_EVT_LOG_DUMP` | 0x0001 | WOCPU 日志输出 | 日志文本 |
| `WO_EVT_PROFILING` | 0x0002 | 性能剖析数据 | `latency_record_t[]` 数组 |
| `WO_EVT_RXCNT_INFO` | 0x0003 | RX 包计数信息 | `u32 count` + `wo_cmd_rxcnt_t[]` |

事件通过 `register_wo_event_handler(idx, event_id, handler, user_data)` 注册处理器：
- `WO_EVT_LOG_DUMP` → `wo_log_handle`：直接打印到 kernel log
- `WO_EVT_PROFILING` → `wo_profiling_handle`：更新延迟直方图

**WO Profiling 三维度 6 级别**（来源：`warp_cmd.h:76-81` + `warp_wo.c:45-70`）：

WO profiling 按三维度统计延迟，每维度 6 个级别：

| 维度 | 级别 0 | 级别 1 | 级别 2 | 级别 3 | 级别 4 | 级别 5 |
|------|--------|--------|--------|--------|--------|--------|
| 命令处理延迟 | <1ms | 1-2ms | 2-4ms | 4-8ms | 8-16ms | >16ms |
| 消息队列延迟 | <1ms | 1-2ms | 2-4ms | 4-8ms | 8-16ms | >16ms |
| CCIF 传输延迟 | <100μs | 100-200μs | 200-500μs | 500μs-1ms | 1-2ms | >2ms |

通过 `cat /proc/warp_ctrl/warp0/wo` 查看 profiling 计数器。
- `WO_EVT_RXCNT_INFO` → `wo_rxcnt_update_handle`：转发到 WiFi 驱动

### 5.4 TLV 编码（BSS/STA/DEV 信息）

BSS、STA、DEV 信息更新使用 **TLV（Type-Length-Value）编码**：

```
命令信封：
  struct _CMD_XXX_UPDATE_T {
      u8  identifier;        // BSS index 或 STA index
      u16 u2TotalElementNum; // TLV 元素数量
      u8  ucAppendCmdTLV;    // 追加(1)还是替换(0)
      u8  aucBuffer[];       // 可变长度 TLV 缓冲区
  }

TLV 元素：
  struct tlv_element {
      u16 u2Tag;     // 类型标签
      u16 u2Length;  // 数据长度
      u8  data[];    // 载荷数据
  }
```

**设计优势**：多个 TLV 元素可以打包到一个 DMA 传输中，减少 CCIF ring 操作次数。

**BSS_INFO TLV 标签：**
| Tag | 名称 | 说明 |
|-----|------|------|
| 0 | BSS_INFO_OWN_MAC | 关联的本机 MAC |
| 1 | BSS_INFO_BASIC | 基本 BSS 参数（BSSID, 加密, PHY mode, DTIM 等） |
| 2 | BSS_INFO_RF_CH | RF 信道信息 |
| 3 | BSS_INFO_PM | 电源管理 |
| 4 | BSS_INFO_UAPSD | U-APSD 配置 |
| 5 | BSS_INFO_ROAM_DETECTION | 漫游检测 |
| 6 | BSS_INFO_LQ_RM | 链路质量/无线测量 |
| 7 | BSS_INFO_EXT_BSS | 扩展 BSS |
| 8 | BSS_INFO_BROADCAST_INFO | 广播信息 |
| 9 | BSS_INFO_SYNC_MODE | 同步模式 |
| 10 | BSS_INFO_RA | 速率自适应 |
| 11 | BSS_INFO_HW_AMSDU | 硬件 A-MSDU |
| 12 | BSS_INFO_BSS_COLOR | BSS 颜色 (802.11ax) |
| 13 | BSS_INFO_HE_BASIC | HE 基本参数 (802.11ax) |
| 14 | BSS_INFO_PROTECT_INFO | 保护信息 |
| 15 | BSS_INFO_BCN_OFFLOAD | Beacon 卸载 |
| 16 | BSS_INFO_11V_MBSSID | 多 BSSID (802.11v) |

**STA_REC TLV 标签：**
| Tag | 名称 | 说明 |
|-----|------|------|
| 0 | STA_REC_BASIC | 基本 STA 信息（MAC, AID, 连接类型/状态） |
| 1 | STA_REC_RA | 速率自适应 |
| 6 | STA_REC_BA | Block Ack 会话参数（TID, 方向, 窗口大小, 起始序列号） |
| 9 | STA_REC_BASIC_HT_INFO | HT 能力 |
| 10 | STA_REC_BASIC_VHT_INFO | VHT 能力 |
| 12 | STA_REC_INSTALL_KEY | 安装密钥 |
| 13 | STA_REC_WTBL | WiFi 表项 |
| 14 | STA_REC_BASIC_HE_INFO | HE 能力 (802.11ax) |
| 17 | STA_REC_INSTALL_KEY_V2 | 安装密钥 V2 |
| 18 | STA_REC_MURU | 多用户 RU |

**`_CMD_STAREC_UPDATE_T.u2ExtraInfo` 位标志：**
- Bit 0 → "新 STA 记录"（全新关联，不是更新）
- Bit 1 → "新更新方式"（N9 风格更新路径）
- 两位都不置 → 原始（legacy）更新路径

---

## 6. WOCPU 状态机

```
                ┌─────────┐
                │UNDEFINED│ (初始状态)
                └────┬────┘
                     │ 固件下载成功
                     ▼
                ┌─────────┐
                │  INIT   │ (初始化中)
                └────┬────┘
                     │ 配置完成
                     ▼
     ┌──────────┐ ┌──────────┐ ┌──────────┐
     │ DISABLE  │◄│  ENABLE  │►│  GATING  │
     └──────────┘ └────┬─────┘ └──────────┘
                       │
            ┌──────────┼──────────┐
            ▼          ▼          ▼
       ┌─────────┐ ┌─────────┐ ┌──────────┐
       │  HALT   │ │SER_RESET│ │ WF_RESET │
       └─────────┘ └─────────┘ └──────────┘
```

| 状态 | 值 | 含义 |
|------|-----|------|
| `WO_STATE_UNDEFINED` | 0x0 | 未初始化 |
| `WO_STATE_INIT` | 0x1 | 固件已下载，等待配置 |
| `WO_STATE_ENABLE` | 0x2 | 正常运行 |
| `WO_STATE_DISABLE` | 0x3 | 已禁用 |
| `WO_STATE_HALT` | 0x4 | 暂停/挂起 |
| `WO_STATE_GATING` | 0x5 | 时钟/电源门控中 |
| `WO_STATE_SER_RESET` | 0x6 | SER 恢复中 |
| `WO_STATE_WF_RESET` | 0x7 | WiFi 复位中（异常触发） |

状态迁移通过 `warp_woctrl_enter_state(warp, state)` 执行：
- 保存 `prev_state = cur_state`
- 设置 `cur_state = state`
- 发送 `WO_CMD_CHANGE_STATE` 通知 WOCPU

---

## 7. WOCPU 异常处理

### 7.1 异常检测

WOCPU 异常通过 CCIF channel 7 上报。检测路径：

```
CCIF IRQ → woif_bus_isr() → tasklet → bus_rx_task()
  → ccif_wo_exception(bus)
      → warp_ccif_get_rxchnum(bus->hw)   // 读 CCIF RX 通道寄存器
      → if (value & (1 << 7)) return true // bit 7 = 异常
```

### 7.2 异常日志（32KB DMA Buffer）

初始化时通过 `WO_CMD_EXCEPTION_INIT` 向 WOCPU 传递一个 32KB 的 DMA buffer：

```
wo_exception_init(woif):
  1. dma_alloc_coherent(dev, 32*1024, &phys, GFP_KERNEL)
  2. 构建 wo_cmd_query:
     - arg0 = phys (DMA buffer 物理地址)
     - arg1 = 32768 (buffer 大小)
  3. warp_msg_send_cmd(WO_CMD_EXCEPTION_INIT, &query)
```

当 WOCPU 崩溃时，固件将 crash dump 写入此 32KB buffer。Host 检测到异常后：
1. `dma_unmap_single()` → 确保 CPU 可见
2. 打印 buffer 内容到 kernel log
3. 如果 `CONFIG_MTK_AEE_FEATURE=y`：调用 `aee_kernel_exception("wed_wo", ...)` 上报 Android Exception Engine
4. 设置状态 = `WO_STATE_WF_RESET`
5. 调用 `wifi_chip_reset()` 通知 WiFi 驱动复位

### 7.3 心跳监控算法

`warp_ser.c` L36-58:
```
wed_wo_heartbeat_check(wed):
  1. 读 COM_REG0 → cur_heartbeat
  2. 若 cur == prev:
       若第一次相同: prev = ~cur (取反标记)
       若 ~cur == prev (连续两次相同): return STOP (WOCPU 挂死)
  3. 否则: prev = cur (正常递增)
  4. return NORMAL
```

心跳值是一个 32-bit 计数器，WOCPU 固件周期性写入 `COM_REG0`。驱动两次读取（间隔约2ms），值不变 → 确认挂死。

检测到心跳停止后触发 WF_RESET 流程：
1. 状态切换 DISABLE → HALT
2. 等待心跳归零（5×10ms 超时）
3. 硬件复位 WOCPU（pulse WOX_CPU_RSTB）
4. 清空 fwdl 参数

---

## 8. 错误恢复层次

```
Level 1: 瞬时错误（自动恢复）
  - RX DDONE 未就绪 → reschedule tasklet（最多重试 10 次）
  
Level 2: 诊断 dump（不中断服务）
  - 连续 10 次 DDONE 失败 → 发送 WO_CMD_CCIF_RING_DUMP
  - 打印 CCIF ring 状态到 kernel log
  - 重置 dbg_ddone_check 计数器

Level 3: 异常恢复（中断服务）
  - WOCPU 异常（ch7 IRQ） → dump 异常日志 → AEE → WiFi chip reset
  - 设置 WO_STATE_WF_RESET
  - WiFi 驱动需要重新初始化

Level 4: 初始化失败
  - 固件下载失败 → WO_FWDL_FAIL 状态
  - 固件启动超时（3秒） → 返回 -1
  - 需要外部干预重新加载
```

---

## 9. 关键常量速查

| 常量 | 值 | 来源 | 说明 |
|------|-----|------|------|
| `CMD_BUFFER_LEN` | 1504 | `warp_wo.c` | DMA ring payload 大小（1500+4 对齐） |
| `CCIF_PAGE_ALLOC` | 1 | `warp_wo.h` | 使用 page-frag 分配 RX buffer |
| `FW_DL_TIMEOUT` | 3 秒 | `warp_fwdl.c` | 固件启动超时 |
| `WOCPU_TIMEOUT` | 1 秒 | `warp_woif.h` | 通用 WOCPU 超时 |
| `MAX_WO_PROF_LVL` | 10 | `warp_woif.h` | 性能剖析桶数 |
| 异常日志大小 | 32 KB | `warp_wo.c` | WOCPU crash dump buffer |
| DDONE 重试上限 | 10 | `warp_wo.c` | RX stall 检测阈值 |

---

## 10. 设计模式总结

1. **策略模式**：`warp_fwdl_ops` 在运行时选择 MCU 模式或 Host 模式固件加载
2. **抽象总线层**：`woif_bus` 通过函数指针实现可替换的通信层（当前仅有 CCIF 实现）
3. **TLV 编码**：BSS/STA/DEV 信息使用 TLV 打包，减少 DMA 传输次数
4. **Tasklet 下半部**：ISR 保持极短，所有实际工作在 tasklet 中完成
5. **原子写保护**：`WRITE_ONCE()` + `cpu_to_le32()` 确保 DMA descriptor 写入的原子性和字节序正确
6. **Page-frag 分配**：使用 `page_frag_alloc` 替代 kmalloc，减少内存碎片，提高分配效率

---

## 11. 固件下载关键细节

### 11.1 固件加载 API

驱动通过 `request_firmware_direct("7988_WOCPU{N}_RAM_CODE_release.bin")` 从 `/lib/firmware/` 加载固件（来源：精读-WARP驱动.md 第 5.1 节 / 第 10.2 节）。

文件命名规则：
- V2.0：`{full_chip_name}_WOCPU{idx}_RAM_CODE_release.bin`（如 `MT7992_WOCPU0_...`）
- V3+：`{chip_name[2:]}_WOCPU{idx}_RAM_CODE_release.bin`（如 `7988_WOCPU0_...`，去掉 "mt" 前缀）
- 备选：`CONFIG_WARP_WO_EMBEDDED_LOAD=y` 时使用编译时内嵌固件

### 11.2 固件 Trailer 格式（V3）

```
固件二进制末尾：
├── Common Trailer（36 字节）
│   ├── chip_id         1 byte
│   ├── eco_ver         1 byte
│   ├── num_of_region   1 byte
│   ├── format_ver      1 byte
│   ├── format_flag     1 byte
│   ├── reserved        2 bytes
│   ├── ram_ver         16 bytes（固件版本字符串）
│   ├── ram_built_date  16 bytes（编译日期）
│   └── crc             4 bytes（整个固件的 CRC32）
│
└── Region Trailer × N（40 字节/region）
    ├── decomp_crc        4 bytes
    ├── decomp_len        4 bytes
    ├── decomp_block_size 4 bytes
    ├── reserved          4 bytes
    ├── dl_addr           4 bytes（目标物理地址）
    ├── dl_len            4 bytes（数据长度）
    └── dl_feature_set    1 byte（特性集标志）
```

### 11.3 V3 加载路由

解析顺序：从文件末尾反向遍历。先读 Common Trailer（固定偏移）获取 `num_of_region`，然后逐个读 Region Trailer。

V3 按 `dl_addr` 路由 region 到对应内存区域（ILM/EMI/DATA），通过 DTS 节点获取区域的物理地址范围进行匹配。匹配后 `memcpy` 固件数据到 `ioremap`'d 区域。若 region 标记为 `shared`（多 WOCPU 共享），通过 `shared_dl_flag[]` 数组避免重复写入。

加载完成后进行 CRC 校验，随后写启动地址到 BOOT 寄存器并复位 WOCPU，轮询等待 WOCPU 将 BOOT 寄存器清零（超时 3 秒 = `FW_DL_TIMEOUT`）。

---

## 12. WOCPU 命令 ID 速查（固件下载层）

以下为固件下载协议的 12 个核心命令 ID（精确数值来源于 `warp_fwdl.c`，KB17 第 5.2 节 所列的 `WO_CMD_*` 是上层 WOCPU 运维命令，不在本节范围）：

| 命令 | ID | 方向 | 说明 |
|------|-----|------|------|
| FWDL_START | 0x00 | Host → WO | 启动固件下载流程 |
| FWDL_WRITE | 0x01 | Host → WO | 写入固件数据块 |
| FWDL_COMMIT | 0x02 | Host → WO | 提交固件，触发 CRC 校验 |
| — | 0x03 | — | 保留 |
| — | 0x04 | — | 保留 |
| RFTEST_WRITE | 0x05 | Host → WO | RF 测试寄存器写入 |
| RFTEST_READ | 0x06 | Host → WO | RF 测试寄存器读取 |
| — | 0x07–0x0F | — | 保留 |
| MEM_DUMP | 0x10 | Host → WO | 请求 WO 内存 dump |
| — | 0x11–0xFE | — | 保留 |
| RESET | 0xFF | Host → WO | 软复位 WOCPU |

---

## 13. 已知风险

### 13.1 WOCPU 固件版本检查缺失

`warp_fwdl.c:286-298` 在解析固件 trailer 时提取了以下 7 个字段：

| 字段 | 来源 | 作用 |
|------|------|------|
| `chip_id` | Common Trailer | 芯片 ID（如 0x7992） |
| `eco_ver` | Common Trailer | 芯片 ECO 版本 |
| `format_ver` | Common Trailer | 格式版本（应为 3） |
| `ram_ver` | Common Trailer | 固件版本字符串 |
| `ram_built_date` | Common Trailer | 固件编译日期 |
| `format_flag` | Common Trailer | 格式标志 |
| `crc` | Common Trailer | 固件 CRC32 |

**问题**：驱动仅通过 `warp_dbg()` 将这 7 个字段打印到 kernel log，**不比较、不校验 CRC**。如果运维人员误放了错误版本（如 MT7987 的固件放到 MT7988 设备上），驱动不会拒绝加载。WOCPU 可能运行异常固件，表现为随机崩溃、RRO 错误或吞吐下降，且无明确日志指向根因。

> **建议**：部署前在用户空间用 `md5sum` 或 `sha256sum` 校验固件文件；或在上层管理脚本中加入 chip_id 与当前 SoC 的交叉比对。

---

## 14. MCU 子系统关键寄存器

### 14.1 CCIF 数据寄存器

CCIF（Cross-Core Interface）硬件提供 8 个数据寄存器，以 dnum（data word number）0–7 索引。每个寄存器 4 字节，在 CCIF MMIO 空间中的地址 = `base_addr + dnum × 4`。

| dnum | 寄存器 | 用途 |
|------|--------|------|
| 0 | TX base_addr | TX ring 描述符物理基地址 |
| 1 | TX cnt | TX ring 条目数量 |
| 2 | TX cidx | Consumer index（WOCPU 写，Host 读） |
| 3 | TX didix | Device index（Host 写，WOCPU 读） |
| 4 | RX base_addr | RX ring 描述符物理基地址 |
| 5 | RX cnt | RX ring 条目数量 |
| 6 | RX cidx | Consumer index（Host 写） |
| 7 | RX didix | Device index（WOCPU 写） |

### 14.2 命令分发

Host 侧接收 WOCPU 消息后，通过 `warp_cmd_process_msg()` 解析消息头中的 `cmd_id` 字段，分发到注册的响应处理器。

命令通过 `warp_msg_send_cmd()` 发送到 WOCPU，包含：
- `cmd_id`：命令标识（`enum wo_cmd_id`）
- `to_id`：目标模块 = `MODULE_ID_WO`
- `wait_type`：等待类型（`WARP_MSG_WAIT_TYPE_NONE` = fire-and-forget）
- `timeout`：响应超时（如 3000ms）
- `rsp_hdlr`：响应处理函数指针

### 14.3 事件处理

事件处理器通过以下函数注册/注销：
- `register_wo_event_handler(idx, event_id, handler, user_data)` — 注册事件处理器到 handler 队列
- `unregister_wo_event_handler(idx, event_id)` — 从队列中移除指定事件的处理器

当前已注册的事件：
- `WO_EVT_LOG_DUMP` → `wo_log_handle`：直接打印到 kernel log
- `WO_EVT_PROFILING` → `wo_profiling_handle`：更新延迟直方图
- `WO_EVT_RXCNT_INFO` → `wo_rxcnt_update_handle`：转发到 WiFi 驱动

> 来源：`warp_ccif.c` 寄存器定义 + `warp_cmd.c` 消息分发

---

## 15. 固件下载完整序列（寄存器级）

以下为 WOCPU 固件下载的精确 5 步寄存器序列（来源：`warp_fwdl.c` + `warp_mt7988.c` `warp_fwdl_reset()`）：

| 步骤 | 操作 | 寄存器 | 说明 |
|------|------|--------|------|
| 1 | **确认 WOCPU 已停止** | 读 `WOX_COM_REG0`（心跳寄存器） | 确认心跳值，确保 WOCPU 处于停止状态 |
| 2 | **设置固件加载地址** | 写 `WOX_BOOT_ADDR` | 将固件入口地址右移 16 位后写入（地址对齐要求） |
| 3 | **分块写固件到 ILM/DLM** | `memcpy` 到 `ioremap`'d 地址 | 按 trailer 中每个 region 的 `dl_addr` 路由到对应内存区域（ILM/EMI/DATA），若 region 标记 `shared` 且已下载则跳过 |
| 4 | **释放复位启动 WOCPU** | 写 `WOX_RESET` | 写 `WOX_WO_MCUSYS_RESET_MASK`（`0x20`）释放 WOCPU 复位，开始执行固件 |
| 5 | **轮询心跳确认启动** | 读 `WOX_COM_REG0` | 轮询直到心跳值变为非零，超时 3 秒（`FW_DL_TIMEOUT`）。若超时返回 -1（加载失败） |

**补充步骤**（固件下载前）：
- 清除 `UART_DBG_STOP`：写 `WOX_MCCR_CLR` 寄存器值 `0xc00`，确保 WOCPU 不会停在调试断点
- 读 `WOX_MCU_CFG_WO0_WO1`，设置/清除 `WOX_CPU_RSTB` 位以控制 WOCPU 复位状态

**BOOT 寄存器位置**：四个内存区域（ILM/EMI/DATA/BOOT）的物理地址从 Device Tree 节点获取：
- ILM：`warp_get_wo_ilm_node(idx)` → `"mediatek,wocpu{N}_ilm"`
- EMI：`warp_get_wo_emi_node(idx)` → `"mediatek,wocpu{N}_emi"`
- DATA：`"mediatek,wocpu_data"`（共享）
- BOOT：`"mediatek,wocpu_boot"`（启动配置寄存器）

**验证成功的标志**：WOCPU 启动后将 `WOX_COM_REG0` 心跳值设为非零，同时将 BOOT 寄存器清零。

> 来源：`warp_mt7988.c` 第 1.6 节 固件下载序列 + `warp_fwdl.c` 第 4.4 节 加载流程

### 15.1 CPUBOOT 寄存器块详情

CPUBOOT 寄存器块 (4KB) 的偏移常量 (`wox_mcu_cfg_ls.h`):

| 偏移 | 寄存器名 | 用途 |
|------|---------|------|
| 0x050 | `WOX_MCU_CFG_WO0_WO1` | CPU 复位控制：bit 5 = WOX_CPU_RSTB (低有效) |
| 0x060 | `WOX_BOOT_ADDR` | 启动地址：[15:0] = 物理地址 >> 16 |
| 0x06C | `WOX_CFG_CTL2` | 启动配置：bit 0 = ILM_BOOT (从 ILM 启动) |
| 0x200 | `WOX_COM_REG0` | 心跳寄存器：WOCPU 固件周期性递增写入 |
| — | `WOX_MCCR_CLR` | UART 调试控制：写 0xc00 清除 UART_DBG_STOP |

`MCUSYS_RESET` 寄存器 (CPUBOOT + 0x050):
- `WOCPU_MCUSYS_RESET_MASK = 0x20` (bit 5): WO CPU 子系统复位
- `WOCPU_WHOLE_MCUSYS_RESET_MASK = 0x7` (bits [2:0]): 全芯片 MCUSYS 复位

Andes NDS32 复位向量: BOOT_ADDR << 16。例如 EMI 基址 0x4f600000 → 写入 0x4f60。

---

## 16. DBDC 死锁 TODO 修复勘误

**结论：已修复，现行实现比原始报告描述更稳。**

### 16.1 原始问题

旧版 `mtwifi_cfg`（WiFi 配置管理脚本）中 DBDC（Dual Band Dual Concurrent）重载其他 band 时使用同步调用：

```sh
os.execute("/sbin/wifi up band1")
```

同步 `os.execute()` 在 `lock -w` 持锁场景下会导致死锁——band1 的 wifi up 也试图获取同一把锁 `mtwifi.lock`。

### 16.2 现行修复（源码核对）

源码路径：`package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_cfg`

- 全文 grep `may cause deadlock`：**无匹配**（TODO 已删）
- L309–331：`mtwifi_reinstall()` 已用 `utils.wait_for_module_{loaded,unloaded}("mt_wifi"/"mtk_warp"/"mtk_warp_proxy", 10, 0.2)` 替换固定 sleep，并对每个模块独立 warn
- L773–775：DBDC 重载其他 band 的后台命令演进为：

```sh
( timeout 30 lock -w /tmp/mtwifi.lock \
  && /sbin/wifi up <k> \
  && rm -f /tmp/mtwifi-defer-<k>.failed ) \
  > /tmp/mtwifi-defer-<k>.log 2>&1 \
  || touch /tmp/mtwifi-defer-<k>.failed &
```

比旧版新增两层保护：
1. **`timeout 30`**：防止 `lock -w` 永远卡死
2. **`|| touch ...failed`**：标记失败，便于上层巡检发现"延后 up 未完成"

此外 L774 还额外 `rm -f .log .failed` 清理上一轮残留，避免误判。

**判定**：本仓 HEAD 已无需担心该死锁。建议上层监控脚本定期检查 `/tmp/mtwifi-defer-*.failed` 文件是否存在。

> 来源：REREAD_03 第 9 节（DBDC 死锁 TODO 修复勘误）

## 17. 关键源文件索引

| # | 文件 | 关键行 | 内容 |
|---|------|-------|------|
| 1 | `warp/mcu/warp_fwdl.h` | L30-39, L80-81 | `fw_info_t` 结构体，trailer 尺寸 (36/40) |
| 2 | `warp/mcu/warp_fwdl.c` | L259-366 | 固件下载核心：trailer 解析→memcpy→启动 |
| 3 | `warp/mcu/warp_ccif.c` | L35-55, L61-187 | CCIF ring 通道分配, ISR/kickout/异常检测 |
| 4 | `warp/mcu/warp_ccif.h` | L20-34 | `ccif_ring_ctrl` 数据结构 |
| 5 | `warp/regs/reg_v3/wox_ap2wo_mcu_ccif4.h` | L11-232 | CCIF 硬件寄存器完整定义 (含 bitfield) |
| 6 | `warp/regs/reg_v3/warp_hw_ccif.c` | L24-124 | CCIF kickout/ACK/ISR/ring 映射 |
| 7 | `warp/regs/reg_v3/wox_mcu_cfg_ls.h` | L109, L602-924 | CPUBOOT 寄存器：BOOT_ADDR, CPU_RSTB, COM_REG0 |
| 8 | `warp/regs/reg_v3/wox_mcu_cfg_hs.h` | L43-65, L132-173 | MCUSYS HS：APSRC, MCU_CG 时钟门控 |
| 9 | `warp/regs/reg_v3/warp_mt7988.c` | L37-44, L79-108, L278-308 | 地址常量, 复位, 启动地址写入, 心跳读取 |
| 10 | `warp/mcu/warp_woctrl.c` | L23-483 | 状态机：DISABLE/ENABLE/GATING/HALT |
| 11 | `warp/mcu/warp_woif.h` | L24-82 | Dummy CR 值, timeout, 命令/状态枚举 |
| 12 | `warp/warp_ser.c` | L36-58 | 心跳检查算法 |
| 13 | `warp/warp_hw.c` | L2272-2302 | WF_RESET 处理 |
| 14 | `warp/warp.h` | L104-109 | WARP_WED0/1/2 枚举 |
| 15 | `target/.../dts/mediatek/mt7988a.dtsi` | L188-224, L1263-1667 | reserved-memory, WED, CCIF, ILM, DLM DTS 节点 |
| 16 | `warp/warp_utility.h` | L74-78 | `fwdl_io_write32/read32` 宏 |
| 17 | `warp/Makefile` | L19 | WARP_CHIP_SET 编译参数 |

---

## 附录：ISA 修正记录（2026-07-03）

**修正前**：本文档将 WOCPU 推测为 RISC-V（RV32IMC），依据为间接证据（ILM 32KB、reg_v3 新前缀、固件命名裸机、全仓搜索无 riscv 字符串）。

**修正后**：WOCPU ISA 确认为 **Andes NDS32（AndeStar V3）**。

**关键证据**：WOCPU 固件二进制文件 `package/mtk/drivers/mt_wifi7/src/warp_driver/warp/bin/7988_WOCPU0_RAM_CODE_release.bin` 的 strings 输出中包含 FreeRTOS 编译路径：

```
coe/kernel/FreeRTOSv10.0.0/queue.c
coe/kernel/FreeRTOSv10.0.0/tasks.c
coe/kernel/FreeRTOSv10.0.0/timers.c
coe/kernel/FreeRTOSv10.0.0/portable/GCC/NDS32/port.c
```

FreeRTOS 的 `portable/GCC/NDS32` 端口专门为 Andes NDS32（AndeStar V3）架构编译，使用 Andes 自定义的 GCC 工具链（`nds32le-elf-gcc`）。这不是 RISC-V 的 `portable/GCC/RISC-V` 端口。

**同时确认**：
- WOCPU OS：FreeRTOS v10.0.0（非裸机）
- 固件编译时间戳：`20240523183007`（trailer 内）
- WOCPU 与 WM/WA 同属 Andes NDS32 ISA 家族，但通信协议（CCIF vs 共享内存+中断）和寄存器空间（reg_v3 vs reg_v2）完全隔离

**受影响文档**：本文档第 1 节（WOCPU 定义）、第 1.1 节（与 Andes 区别）、第 1.2 节（ISA 推测）、第 3.1 节（CCIF 描述）、第 15 节（复位向量说明）、ASCII 架构图。同步修正 `0515-卸载架构深度科普.md`、`0526-MCU固件通信深度科普.md`、`03-知识文档使用指南.md` 中的 WOCPU ISA 描述。

---

## 修改记录

> （本文档创建以来暂无修改）
