# WOCPU（WiFi Offload CPU）架构与协议

> 从 `warp_wo.h/c`、`warp_ccif.h/c`、`warp_fwdl.c`、`warp_woctrl.h`、`warp_woif.h` 7 个源文件中逆向提取。
> 这些知识在互联网上不存在——WOCPU 是闭源 RISC-V 固件，其接口协议仅在本仓库代码中可推导。

---

## 1. WOCPU 是什么

WOCPU（WiFi Offload CPU）是 MT7988D SoC 中专门用于 WiFi 卸载处理的 **RISC-V 处理器**。它不是主 CPU（ARM A73），而是一个独立的协处理器，运行 MediaTek 闭源固件，负责加速 WiFi 数据路径中的计算密集任务。

MT7988D 有 **3 个 WOCPU**，每个对应一个 WED（Wireless Ethernet Dispatcher）实例，分别处理不同 WiFi band 的卸载任务。

**为什么需要 WOCPU：**
- 纯硬件（WED/WDMA）只能做简单的 DMA 转发，无法处理需要状态管理的任务
- RRO（Rx ReOrder）：WiFi 数据包可能乱序到达，需要重新排序后才能递交——这需要维护 per-STA 的序列号状态，硬件不能完成
- Token 管理：追踪每个未完成的 TX descriptor，管理 buffer 的分配和回收
- STA/BSS/DEV 信息管理：维护 WiFi 客户端的状态表，供硬件卸载引擎查询
- 异常处理：收集崩溃信息、触发恢复流程

**与主 CPU 的关系：**
- 主 CPU 通过 **CCIF（Cross-Core Interface）** 硬件总线与 WOCPU 通信
- 通信方式是 **DMA ring buffer**：主 CPU 写入 TX ring，WOCPU 写入 RX ring
- WOCPU 不直接访问 DDR——固件运行在内部 ILM（Internal Local Memory），数据缓冲区在 EMI（External Memory Interface）区域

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
                         │  (RISC-V 协处理器)              │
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

CCIF（Cross-Core Interface）是 MediaTek 设计的跨处理器通信硬件总线。在 MT7988D 中，它连接 ARM A73（Host AP）和 RISC-V WOCPU。

**为什么用 CCIF 而不是共享内存：**
- 共享内存需要软件轮询或额外的中断线，延迟不确定
- CCIF 硬件自动管理生产者/消费者索引（DIDX/CIDX），CPU 只需写寄存器即可通知对端
- CCIF 有专用的中断线，延迟可预测（通常 <100ns 的寄存器写入延迟）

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

### 4.3 WOCPU 内存区域

固件加载时需要映射 4 个内存区域，通过 Device Tree 节点获取：

| 区域 | DT compatible | 用途 |
|------|--------------|------|
| EMI | `warp_get_wo_emi_node(idx)` | WOCPU 外部内存接口 |
| ILM | `warp_get_wo_ilm_node(idx)` | WOCPU 内部本地内存 |
| DATA | `"mediatek,wocpu_data"` | 共享数据区域 |
| BOOT | `"mediatek,wocpu_boot"` | 启动配置寄存器 |

每个区域经过：
1. `of_find_compatible_node()` → 找到 DT 节点
2. `of_address_to_resource()` → 获取物理地址和大小
3. `ioremap()` → 映射到内核虚拟地址空间

如果某个区域的 DT 节点设置了 `shared` 属性，说明此区域被多个 WOCPU 共享。下载时通过 `shared_dl_flag[]` 数组避免重复写入。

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
