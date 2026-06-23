# WARP MT7988 专用代码深度精读

> 日期：2026-06-23
> 来源：用户要求深读 HNAT/WED/MT7988/MT7992 交互代码
> 文件：package/mtk/drivers/warp/src/regs/reg_v3/ + 核心文件
> 仓库：/mnt/sda2/home/rz/immortalwrt-mt798x-6.6-mtwifi-0621V2
> 分支：tmp/v8.1-work，HEAD: 9d1202fe

---

## 1. MT7988 平台注册（warp_mt7988.c）

### 1.1 设备树 compatible 匹配

warp_mt7988.c 是 MT7988 平台专用的 HAL 层文件。它不直接做 platform driver 注册（那在 warp_main.c 中），而是提供平台特定回调函数。

**DTS 节点定义**（通过 `#define` 常量）：
- `WOCPU0_EMI_DEV_NODE = "mediatek,wocpu0_emi"` — WOCPU0 EMI 内存
- `WOCPU1_EMI_DEV_NODE = "mediatek,wocpu1_emi"` — WOCPU1 EMI 内存
- `WOCPU2_EMI_DEV_NODE = "mediatek,wocpu2_emi"` — WOCPU2 EMI 内存
- `WOCPU0_ILM_DEV_NODE = "mediatek,wocpu0_ilm"` — WOCPU0 ILM（指令本地内存）
- `WOCPU1_ILM_DEV_NODE = "mediatek,wocpu1_ilm"` — WOCPU1 ILM
- `WOCPU2_ILM_DEV_NODE = "mediatek,wocpu2_ilm"` — WOCPU2 ILM
- `WOCPU_DLM_DEV_NODE = "mediatek,wocpu_dlm"` — WOCPU DLM（数据本地内存，共享）

**MT7988 支持 3 个 WOCPU**（WARP_WED0/WED1/WED2），每个有独立的 EMI 和 ILM，DLM 共享。

### 1.2 关键地址映射

```
WOCPU_MCU_VIEW_MIOD_BASE_ADDR  = 0x8000     // MCU 视角 MIOD 基地址
WOCPU_MCUSYS_HS_BASE_ADDR      = 0x15195000  // MCU 系统 HS 配置
WOCPU0_MCUSYS_RESET_ADDR       = 0x15194050  // WOCPU0 复位地址
WOCPU1_MCUSYS_RESET_ADDR       = 0x15294050  // WOCPU1 复位地址
WOCPU2_MCUSYS_RESET_ADDR       = 0x15394050  // WOCPU2 复位地址
WOCPU_MCUSYS_OFFSET            = 0x100000    // MCUSYS 间隔
WOCPU_WHOLE_MCUSYS_RESET_MASK  = 0x7         // 全部 WOCPU 复位
WOCPU_WO_MCUSYS_RESET_MASK     = 0x20        // 单个 WO 复位
WOCPU_MCU_PERIPHERAL_RESET_ADDR = 0x1503100C // 外设复位
```

**PCIE 基地址**（3 个 PCIE 槽位）：
- `PCIE_BASE_ADDR0 = 0x11300000`
- `PCIE_BASE_ADDR1 = 0x11310000`
- `PCIE_BASE_ADDR2 = 0x11290000`

### 1.3 平台回调函数清单

| 函数 | 功能 |
|---|---|
| `warp_whole_chip_wo_reset()` | MT7990 不需要整片复位，空函数 |
| `warp_wo_pc_lr_cr_dump()` | PC/LR dump，空函数（未实现） |
| `warp_bus_msi_set()` | MSI 设置，返回 0（空实现） |
| `warp_wo_reset(wed_idx)` | 通过 ioremap 复位单个 WOCPU |
| `warp_wo_set_apsrc_idle()` | APSRC idle 设置，空函数 |
| `warp_wdma_int_sel()` | WDMA 中断源选择 |
| `warp_get_min_rx_data_ring_num()` | 返回 2（最小 RX data ring 数） |
| `warp_get_min_rx_rro_data_ring_num()` | 返回 2（RRO 3.0 最小 data ring） |
| `warp_get_min_rx_rro_page_ring_num()` | 返回 3（RRO 3.0 最小 page ring） |
| `warp_wed_rro_init()` | RRO 初始化（MIOD/FDBK/RRO queue） |
| `warp_get_wo_bin_ptr/size()` | 获取 WO 固件（embedded 模式） |
| `warp_get_dts_idx()` | DTS 索引（始终返回 WARP_WED0） |
| `warp_get_wo_emi/ilm_node()` | 获取 WOCPU EMI/ILM DTS 节点名 |
| `warp_fwdl_reset()` | 固件下载复位序列 |
| `warp_fwdl_write_start_address()` | 写启动地址 |
| `warp_fwdl_get_wo_heartbeat()` | 读 WO 心跳值 |
| `warp_get_pcie_slot()` | 获取 PCIE 槽位号（bus->domain_nr） |
| `warp_bus_set_cpu_mask()` | 设置 APMCU IRQ mask |
| `warp_bus_set_hw()` | PCIE 中断配置 |
| `warp_bus_reset_hw()` | 总线复位（清除 CPU mask） |
| `bus_setup()` | 初始化 PCIE 基地址和 WPDMA 基地址 |
| `warp_eint_ctrl_hw()` | 扩展中断控制 |
| `warp_get_wdma_port()` | WDMA 端口映射 |

### 1.4 WDMA 端口映射（关键）

| WED idx | WDMA TX Port | WDMA RX Port |
|---|---|---|
| WARP_WED0 | WDMA_PORT3 | WDMA_PORT8 |
| WARP_WED1 | WDMA_PORT3 | WDMA_PORT9 |
| WARP_WED2 | WDMA_PORT3 | WDMA_PORT13 |

TX 端口共享 PORT3，RX 端口各不同——因为 TX 是 WiFi → WED → eth 共用通道，RX 是 eth → WED → WiFi 需要区分目标 WOCPU。

### 1.5 RRO 初始化参数

```c
rro_ctrl->miod_cnt = MIOD_CNT;          // 16
rro_ctrl->mod_size = 16;
rro_ctrl->mid_size = mod_size + hw->max_rxd_size;  // MOD + MID
rro_ctrl->miod_entry_size = 128;
rro_ctrl->fdbk_cnt = FB_CMD_CNT;        // 1024
rro_ctrl->rro_que_cnt = RRO_QUE_CNT;    // 8192
rro_ctrl->miod_desc_base_mcu_view = 0x8000;
```

MIOD/FDBK 基地址从 DTS `mediatek,wocpu_dlm` 节点获取，FDBK 紧跟 MIOD 之后。

### 1.6 固件下载序列

1. 清除 `UART_DBG_STOP`（写 `WOX_MCCR_CLR` 0xc00）
2. 读 `WOX_MCU_CFG_WO0_WO1`，设置/清除 `WOX_CPU_RSTB` 位
3. 写 `WOX_BOOT_ADDR`（地址右移 16 位）
4. 检查 `WOX_COM_REG0` 获取心跳值

---

## 2. V3 硬件初始化（warp_hw.c reg_v3/）

### 2.1 初始化序列

V3 硬件初始化由 `warp_ring_init()`（warp_main.c）驱动，调用顺序：

```
warp_ring_init()
  ├── warp_wdma_ring_init_hw(wed, wdma)      // WDMA ring 配置
  ├── warp_wed_init_hw(wed, wdma)             // WED 基础配置
  ├── warp_wdma_init_hw(wed, wdma, idx)       // WDMA 偏移配置
  ├── wed_txbm_init(wed, hw)                  // TX BM 软件初始化
  ├── wed_rx_bm_init(wed, hw)                 // RX BM 软件初始化
  ├── [DYN_RXBM] regist_ul_dybm_task(wed)     // 动态 RXBM tasklet
  ├── warp_wpdma_ring_init_hw(wed, wifi)      // WPDMA ring 初始化
  │     ├── warp_tx_ring_init_hw()             //   TX ring
  │     ├── warp_rx_ring_init_hw()             //   RX ring
  │     ├── warp_tx_bm_init_hw()               //   TX BM 硬件
  │     ├── warp_rx_data_ring_init_hw()        //   RX data ring
  │     ├── [RRO_3.0] warp_rx_rro_data_ring_init_hw()
  │     ├── [RRO_3.0] warp_rx_rro_page_ring_init_hw()
  │     ├── [RRO_3.0] warp_rx_ind_cmd_init_hw()
  │     ├── [RRO_3.0] warp_rx_page_bm_init_hw()
  │     ├── [RRO_3.1] warp_rx_rro_3_1_ring_init_hw()
  │     ├── [RRO_3.1] warp_rx_rro_3_1_init_hw()
  │     ├── warp_rx_rro_init_hw()              //   RRO 硬件
  │     └── warp_rx_route_qm_init_hw()         //   Route QM
  ├── warp_int_ctrl_hw(ALL_INT_AGENT, true)   // 中断使能
  ├── warp_eint_init_hw(wed)                  // 扩展中断初始化
  ├── warp_eint_ctrl_hw(wed, true)            // 扩展中断使能
  ├── [RRO_2.0] warp_set_rrocfg(wed, idx, hw) // 发送 RRO 配置到 WO
  ├── [HIF_TXD] hif_txd_init_hw()             // HIF TXD
  └── [PAO] warp_pao_init_hw(wed, wifi)       // PAO 初始化
```

### 2.2 与 V1/V2 的架构差异

| 特性 | V1 (MT7615/7915) | V2 (MT7986) | V3 (MT7988) |
|---|---|---|---|
| WED 版本 | ver=1 | ver=2 | ver=3 |
| WOCPU 数 | 0 | 1 | 3 (WED0/1/2) |
| RRO | 无 | HW_RRO_2.0 | HW_RRO_2.0 + 3.0/3.1 |
| TX BM | Legacy (page-based) | New BM (ring-based) | New BM v2 |
| 32K TXBUF | 否 | 是 | 是 |
| RX Offload | 否 | 是 | 是 |
| RX WOCPU | 否 | 是 | 是 |
| TXD Padding | 否 | sub_ver>0 | sub_ver>0 |
| PAO | 否 | 否 | 是 |
| RX Page BM | 否 | 否 | 是 (RRO 3.0) |
| PN Check | 否 | 否 | 是 (RRO 3.0) |
| Dynamic BM | 否 | 是 (TX) | 是 (TX+RX) |

### 2.3 PAO 初始化（pao_hw.c）

PAO（Packet Aggregation Offload）在 WED CTRL 寄存器的 bit 22 使能。

**初始化序列**：
1. `warp_pao_all_sta_info_init()` — 初始化所有 STA 的 AMSDU 参数
   - 设置 `WED_PAO_STA_INFO_INIT`：max_amsdu_nums, max_amsdu_len, remove_vlan, hdrt_mode
   - 写 `WED_PAO_STA_INFO.DO_INIT=1` 触发初始化
   - 轮询 `WED_PAO_STA_INFO.DO_INIT` 直到清除（最多 WED_POLL_MAX=100 次）
2. `warp_pao_set_hiftxd_src()` — 设置 HIF_TXD 源
3. `warp_pao_qmem_init()` — PSE QMEM 复位
   - 写 `WED_PAO_PSE.RESET=1`
   - 轮询 `WED_PAO_MON_QMEM_STS1` bit 29 直到清除
4. **MT7991 特殊处理**：PCIE1 TxRing22 流控问题
   - 清除 `WED_PAO_AMSDU_FIFO.IS_PRIOR0_RING`
5. 使能 PAO：`WED_CTRL.WED_TX_PAO_EN=1`

**PAO 退出**：
1. 清除 `WED_CTRL.WED_TX_PAO_EN`
2. 复位 `WED_MOD_RST.TX_PAO=1`

**PAO per-STA 配置**（`warp_pao_set_sta_info`）：
- 按 WCID 设置每 STA 的 AMSDU 参数
- 支持 skip/default 模式
- 通过 `WED_PAO_STA_INFO_SET` + `DO_SET` 触发
- 轮询 `WED_PAO_STA_INFO_STS.SET_BUSY` 确认完成

**PAO 监控**：9 个 AMSDU 引擎各自有 dmad_cnt, qfpl_cnt, qeni_cnt, qeno_cnt, merge_cnt, max_search, max_entry, cur_entry, max_buf, max_msdu 计数器。QMEM 有 free_q + 8 个 TID 队列的 head/tail/pre 计数。

### 2.4 TX/RX BM 参数

#### TX BM v2（txbm_hw_v2.c，V3 专用）

```c
// 软件参数（warp_tx_bm_v2.c wed_txbm_init）
res->tkn_grp_sz = 0x80;        // 128 token/group
res->token_num = hw->tx_token_nums - hw->sw_tx_token_nums;
res->tkn_rsv_grp = token_num / tkn_grp_sz;
res->tkn_vld_grp = token_num / tkn_grp_sz;
res->token_start = 0;
res->token_end = token_start + token_num - 1;

bm->ring_len = 65536;           // TX BM ring 长度
bm->txd_len = sizeof(struct warp_bm_txdmad);
bm->pkt_num = hw->tx_buf_nums;
bm->pkt_size = hw->tx_pkt_size;
```

**硬件初始化序列**（`warp_tx_bm_init_hw` in txbm_hw_v2.c）：
1. `warp_txm_tkid_init_hw()` — 设置 TKID
   - PAUSE TKID BM
   - 设置 `WED_TX_TKID_CTRL`: PAUSE|RSV_GRP|VLD_GRP
   - 使能 `FREE_FORMAT`（返回 SKBID+SDP 到 BM）
   - 设置 `WED_TX_TKID_TKID`: START_ID|END_ID
2. 设置 `WED_MOD_RST.TX_BM=1`（复位 TX BM 模块）
3. 设置 `WED_TX_BM_BLEN`: BYTE_LEN = hw->tx_pkt_size
4. 设置 `WED_TX_BM_BASE`: PTR = ring 首 cell PA
5. 设置 `WED_TX_BM_INIT_PTR`: SW_TAIL_IDX|INIT_SW_TAIL_IDX
6. **清除 LEGACY_EN**（使用 new BM 模式）
7. 再次 `warp_txm_tkid_init_hw()`（重新设置 token）
8. 使能 `WED_CTRL`: TX_BM_EN|TX_FREE_AGT_EN|TX_TKID_ALI_EN
9. 清除 `WED_TX_TKID_CTRL.PAUSE`

#### TX BM v1（txbm_hw.c，V2 兼容）

**关键差异**：v1 使用 page-based BM（VLD_GRP/RSV_GRP），v2 使用 ring-based BM。v1 使能 `LEGACY_EN`，v2 清除。

#### RX BM（warp_rx_bm.c）

```c
res->ring_num = 1;
res->ring_len = 65536;
res->rxd_len = sizeof(struct warp_bm_rxdmad);
res->pkt_num = hw->hw_rx_token_num;  // 硬件 RX token 数
res->pkt_len = hw->rx_pkt_size;
res->hif_dev = hw->hif_dev;          // PCIE 设备用于 DMA map
```

**动态 RXBM**（`WED_DYNAMIC_RXBM_SUPPORT`）：
- 初始 `vld_group=26`（26*128=3328 packets）
- `buf_high=26`, `alt_quota=WED_DYNBM_LOW_GRP`
- `budget_limit = alt_quota*4`
- `max_group=96`（96*128=12288 packets）
- 通过 tasklet 异步扩展/收缩 RX BM

**RX Token 管理**：
- `wed_acquire_rx_token()` — 调用 WiFi 驱动 `ops->token_rx_dmad_init()` 获取 token
- `wed_release_rx_token()` — 释放 token（当前返回 -1，未实现）

### 2.5 WED 寄存器配置序列

**`warp_wed_init_hw()`**：
1. 配置 `WED_WDMA_GLO_CFG`：
   - 清除 `WDMA_BT_SIZE`（设为 0x2 = 16 DWORD = 64 bytes）
   - 禁用 `IDLE_STATE_DMAD_SUPPLY_EN`, `DYNAMIC_SKIP_DMAD_PREPARE`, `DYNAMIC_DMAD_RECYCLE`
   - 禁用 `RXDRV_DISABLED_FSM_AUTO_IDLE`

**`warp_wdma_init_hw()`**：
1. 写 `WED_WDMA_CFG_BASE` = wdma->base_phy_addr
2. 设置 `WED_CTRL.ETH_DMAD_FMT=1`
3. 配置 `WED_WDMA_OFST0`：GLO_CFG 偏移 + INTS 偏移
4. 配置 `WED_WDMA_OFST1`：RX0_CTRL 偏移 + TX0_CTRL 偏移
5. 清除 `WED_WDMA_RX_CIDX_WR_CFG.CIDX_DLY_CNT_MAX`（禁用延迟写 CIDX）

**`warp_wdma_ring_init_hw()`**：
1. 对每个 WDMA RX ring：
   - 写 WDMA TX_BASE_PTR/CNT_COUNT/CIDX
   - 写 WED_WDMA_RX0_BASE/CNT
2. 对每个 WDMA TX ring：
   - 写 WDMA RX_BASE_PTR/CNT_COUNT/CIDX
   - 写 WED_WDMA_TX0_BASE/CNT

### 2.6 DMA 控制序列

**`warp_dma_ctrl_hw()`** 调用 `wed_dma_ctrl()` + `wdma_pref_ctrl()` + `wdma_dma_ctrl()` + `wdma_wrbk_ctrl()`

**wed_dma_ctrl() TX 使能序列**：
1. `WED_GLO_CFG.TX_DMA_EN=1`
2. `WED_WPDMA_GLO_CFG`: TX_DDONE_CHK|TX_DDONE_CHK_LAST|TX_DRV_EN|RX_DDONE2_WR
3. 清除 `TX_TKID_KEEP`（new BM 不需要保留 token id）
4. `WED_WDMA_RX_PREF_CFG`: LOW_THRES=8, BURST_SIZE=16, ENABLE
5. `WED_WDMA_GLO_CFG.RX_DRV_EN=1`
6. 写回 `WED_GLO_CFG`, `WED_WDMA_RX_PREF_CFG`, `WED_WDMA_GLO_CFG`, `WED_WPDMA_GLO_CFG`

**wed_dma_ctrl() RX 使能序列**：
1. `WED_GLO_CFG.RX_DMA_EN=1`
2. `WED_WPDMA_GLO_CFG`: RX_DRV_EN|RX_DRV_RING0_PKT_PROC|RX_DRV_RING0_CRX_SYNC
3. 根据 `tx_free_done_ver` 设置 event packet format
4. `WED_WPDMA_RX_D_PREF_CFG`: LOW_THRES=8, BURST_SIZE=16, ENABLE
5. `WED_WPDMA_RX_D_GLO_CFG`: INIT_PHASE_RXEN_SEL=0x2, RXD_READ_LEN=max_rxd_size>>2, RX_DRV_EN
6. [RRO_3.0] `RRO_RX_D_RING_CFG_ADDR_2.DRV_EN=1`
7. 设置 `sign_base_cr`
8. 检查 WiFi legacy RX ring ready

**WDMA DMA 控制**（`wdma_dma_ctrl()`）：
- 通过 `WDMA_GLO_CFG0` 的 `TX_DMA_EN`/`RX_DMA_EN` 位控制
- 注意：WDMA 的 TX_DMA 对应 WiFi RX 方向，RX_DMA 对应 WiFi TX 方向

---

## 3. WED 寄存器定义（wed_hw.h V3）

### 3.1 寄存器地址映射（关键寄存器）

| 偏移 | 寄存器名 | 说明 |
|---|---|---|
| 0x000 | WED_ID | WED ID |
| 0x004 | WED_REV_ID | 版本（MAJOR[31:28], MINOR[27:16], BRANCH[15:8], ECO[7:0]） |
| 0x008 | WED_MOD_RST | 模块复位 |
| 0x00C | WED_CTRL | WED 控制 |
| 0x010 | WED_AXI_CTRL | AXI 总线控制 |
| 0x01C | WED_CTRL2 | 控制2 |
| 0x020 | WED_EX_INT_STA | 扩展中断状态 |
| 0x028 | WED_EX_INT_MSK | 扩展中断 mask |
| 0x02C | WED_EX_INT_MSK1 | 扩展中断 mask 1 |
| 0x030 | WED_EX_INT_MSK2 | 扩展中断 mask 2 |
| 0x034 | WED_EX_INT_MSK3 | 扩展中断 mask 3 |
| 0x054 | WED_ERR_MON | 错误监控 |
| 0x060 | WED_ST | WED 状态（RX_ST[7:0], TX_ST[15:8]） |
| 0x064 | WED_WPDMA_ST | WPDMA 状态 |
| 0x068 | WED_WDMA_ST | WDMA 状态 |
| 0x06C | WED_BM_ST | BM 状态 |
| 0x070 | WED_QM_ST | QM 状态 |
| 0x074 | WED_WPDMA_D_ST | WPDMA_D 状态 |

#### TX BM 寄存器

| 偏移 | 寄存器名 | 说明 |
|---|---|---|
| 0x080 | WED_TX_BM_CTRL | TX BM 控制（VLD_GRP, RSV_GRP, LEGACY_EN, PAUSE） |
| 0x084 | WED_TX_BM_BASE | TX BM 基地址 |
| 0x088 | WED_TX_BM_INIT_PTR | TX BM 初始化指针 |
| 0x08C | WED_TX_BM_BLEN | TX BM 字节长度（BYTE_LEN[13:0], BASE_PTR_H[22:16]） |
| 0x090 | WED_TX_BM_STS | TX BM 状态（FREE_NUM, DMAD_NUM） |
| 0x0A0 | WED_TX_BM_DYN_TH | 动态 TX BM 阈值（LOW_GRP, HI_GRP） |
| 0x0A8 | WED_TX_BM_RECYC | TX BM 回收组索引 |

#### TX TKID 寄存器

| 偏移 | 寄存器名 | 说明 |
|---|---|---|
| 0x0C0 | WED_TX_TKID_CTRL | TKID 控制（VLD_GRP, RSV_GRP, PAUSE, FREE_FORMAT） |
| 0x0C8 | WED_TX_TKID_TKID | TKID 范围（START_ID, END_ID） |
| 0x0E0 | WED_TX_TKID_DYN_TH | 动态 TKID 阈值 |
| 0x0E4 | WED_TX_TKID_STS | TKID 状态（V3 新增，free count） |
| 0x0EC | WED_TX_TKID_ALI | TKID 别名 |

#### DMA/中断寄存器

| 偏移 | 寄存器名 | 说明 |
|---|---|---|
| 0x200 | WED_INT_STA | 中断状态 |
| 0x204 | WED_INT_MSK | 中断 mask |
| 0x208 | WED_GLO_CFG | 全局配置（TX_DMA_EN, RX_DMA_EN, TX_DMA_BUSY, RX_DMA_BUSY） |
| 0x20C | WED_RST_IDX | 索引复位（DTX_IDX0/1） |

#### WPDMA 寄存器

| 偏移 | 寄存器名 | 说明 |
|---|---|---|
| 0x508 | WED_WPDMA_GLO_CFG | WPDMA 全局配置 |
| 0x520 | WED_WPDMA_INT_CTRL | WPDMA 中断控制 |
| 0x57C | WED_PCIE_INT_CTRL | PCIE 中断控制 |

#### PCIE 配置寄存器

| 偏移 | 寄存器名 | 说明 |
|---|---|---|
| 0x560 | WED_PCIE_CFG_ADDR_INTS | PCIE INTS 地址 |
| 0x564 | WED_PCIE_CFG_ADDR_INTM | PCIE INTM 地址 |
| 0x570 | WED_PCIE_INTS_TRIG | PCIE INTS 触发 |

### 3.2 关键 CTRL/STATUS 寄存器位定义

**WED_MOD_RST**（0x008）— 模块复位，写1复位：
| Bit | 字段 | 说明 |
|---|---|---|
| 0 | TX_BM | TX Buffer Manager |
| 1 | RX_BM | RX Buffer Manager |
| 2 | RX_PG_BM | RX Page Buffer Manager |
| 3 | RRO_RX_TO_PG | RRO RX to Page |
| 4 | TX_FREE_AGT | TX Free Agent |
| 5 | TX_TKID_ALI | TX TKID Alias |
| 8 | WPDMA_TX_DRV | WPDMA TX 驱动 |
| 9 | WPDMA_RX_DRV | WPDMA RX 驱动 |
| 10 | WPDMA_RX_D_DRV | WPDMA RX_D 驱动 |
| 11 | WPDMA_INT_AGT | WPDMA 中断代理 |
| 12 | WED_TX_DMA | WED TX DMA |
| 13 | WED_RX_DMA | WED RX DMA |
| 16 | WDMA_TX_DRV | WDMA TX 驱动 |
| 17 | WDMA_RX_DRV | WDMA RX 驱动 |
| 19 | WDMA_INT_AGT | WDMA 中断代理 |
| 20 | RX_RRO_QM | RX RRO QM |
| 21 | RX_ROUTE_QM | RX Route QM |
| 22 | TX_PAO | TX PAO |
| 31 | WED | 整个 WED |

**WED_CTRL**（0x00C）— WED 控制，使能/忙碌状态：
| Bit | 字段 | 说明 |
|---|---|---|
| 0 | WPDMA_INT_AGT_EN | WPDMA 中断代理使能 |
| 2 | WDMA_INT_AGT_EN | WDMA 中断代理使能 |
| 5 | WED_RX_IND_CMD_EN | RX Ind Cmd 使能 |
| 6 | WED_RX_PG_BM_EN | RX Page BM 使能 |
| 8 | WED_TX_BM_EN | TX BM 使能 |
| 10 | WED_TX_FREE_AGT_EN | TX Free Agent 使能 |
| 12 | WED_RX_BM_EN | RX BM 使能 |
| 14 | WED_RX_RRO_QM_EN | RX RRO QM 使能 |
| 16 | WED_RX_ROUTE_QM_EN | RX Route QM 使能 |
| 20 | WED_TX_TKID_ALI_EN | TX TKID Alias 使能 |
| 22 | WED_TX_PAO_EN | TX PAO 使能 |
| 25 | ETH_DMAD_FMT | ETH DMAD 格式 |
| 28 | MIB_RD_CLR | MIB 读清除 |

**WED_ST**（0x060）— 状态：
- `RX_ST[7:0]` — RX 状态
- `TX_ST[15:8]` — TX 状态

**WED_EX_INT_STA**（0x020）— 扩展中断状态：
| Bit | 字段 | 说明 |
|---|---|---|
| 2 | TX_DIDX_FIN0 | TX DIDX 完成 0 |
| 3 | TX_DIDX_FIN1 | TX DIDX 完成 1 |
| 8 | TX_BM_LTH | TX BM 低阈值 |
| 9 | TX_BM_HTH | TX BM 高阈值 |
| 10 | TX_TKID_LTH | TX TKID 低阈值 |
| 11 | TX_TKID_HTH | TX TKID 高阈值 |
| 12 | RX_PG_BM_L_BUF | RX Page BM 低缓冲 |
| 13 | RX_PG_BM_H_BUF | RX Page BM 高缓冲 |
| 14 | RX_BM_L_BUF | RX BM 低缓冲 |
| 15 | RX_BM_H_BUF | RX BM 高缓冲 |
| 16 | RX_DIDX_FIN0 | RX DIDX 完成 0 |
| 17 | RX_DIDX_FIN1 | RX DIDX 完成 1 |
| 18 | RX_DRV_COHERENT | RX DRV 一致性 |
| 24 | RX_DRV_DMAD_RECYCLE | RX DRV DMAD 回收 |
| 27 | MID_RDY | MID Ready |
| 28 | BUS_MON | 总线监控 |
| 30 | ERR_MON | 错误监控 |

### 3.3 DMA 寄存器

**WED_GLO_CFG**（0x208）：
- `TX_DMA_EN` — TX DMA 使能
- `RX_DMA_EN` — RX DMA 使能
- `TX_DMA_BUSY` — TX DMA 忙碌
- `RX_DMA_BUSY` — RX DMA 忙碌

**WED_WPDMA_GLO_CFG**（0x508）：
- `TX_DRV_EN` — TX 驱动使能
- `RX_DRV_EN` — RX 驱动使能
- `TX_DDONE_CHK` — TX DDONE 检查
- `TX_DDONE_CHK_LAST` — TX LAST DMAD 检查
- `RX_DDONE2_WR` — RX DDONE2 写
- `TX_TKID_KEEP` — TX TKID 保留
- `RX_DRV_RING0_PKT_PROC` — RX Ring0 包处理
- `RX_DRV_RING0_CRX_SYNC` — RX Ring0 CRX 同步
- `RX_DRV_EVENT_PKT_FMT_CHK` — RX event packet 格式检查
- `RX_DRV_EVENT_PKT_FMT_VER` — RX event packet 格式版本

### 3.4 BM 寄存器

**WED_TX_BM_CTRL**（0x080）：
- `VLD_GRP_NUM[8:0]` — 有效组数
- `RSV_GRP_NUM[24:16]` — 保留组数
- `LEGACY_EN[26]` — Legacy 模式使能
- `PAUSE[28]` — 暂停
- `SCAN[29]` — 扫描

**WED_TX_TKID_CTRL**（0x0C0）：
- 同 TX_BM_CTRL 结构
- `FREE_FORMAT` — V2/V3 新增，返回 SKBID+SDP

### 3.5 中断寄存器

MT7988 V3 有 4 组扩展中断 mask（MSK/MSK1/MSK2/MSK3），支持多个 WOCPU 的 MID_RDY 中断分别 mask。

中断处理流程：
1. `warp_isr_handler()` → 读 `WED_EX_INT_STA` → 写1清除 → `warp_eint_work_hw()` 处理
2. 动态 BM 中断通过 `dybm_eint_ctrl()` 独立控制
3. SER 通过独立 kthread 轮询，不依赖中断

---

## 4. WDMA 寄存器定义（wdma_hw.h V3）

WDMA 寄存器通过 `WED_WDMA_OFST0/OFST1` 间接寻址，基地址由 `WED_WDMA_CFG_BASE` 指定。

**关键偏移**（相对于 WDMA TX_BASE_PTR_0）：
- `WDMA_GLO_CFG0` — 全局配置（TX_DMA_EN, RX_DMA_EN, TX_DMA_BUSY, RX_DMA_BUSY）
- `WDMA_INT_STATUS` — 中断状态
- `WDMA_TX_BASE_PTR_0/1` — TX ring 基地址
- `WDMA_RX_BASE_PTR_0/1` — RX ring 基地址
- `WDMA_PREF_TX_CFG` — TX 预取配置
- `WDMA_PREF_RX_CFG` — RX 预取配置
- `WDMA_WRBK_TX_CFG` — TX 回写配置
- `WDMA_WRBK_RX_CFG` — RX 回写配置

**WDMA 版本差异**：
- V1: TXD/RXD 大小 = sizeof(WDMA_TXD/RXD)，ring 深度 = WDMA_TX/RX_BM_RING_SIZE
- V2+: TXD/RXD 大小 = sizeof * 2（128-bit），ring 深度 = sw_conf->tx/rx_wdma_ring_depth

**CONFIG_WARP_V3 特殊处理**：
- TXD 初始化填充 2 个 DW（DW1+DW2），设置 DMA_DONE 标志
- `WDMA_TXD0_CTL_DMA_DONE`, `WDMA_TXD0_TX_INFO_DMA_DONE_DW1`
- `WDMA_TXD1_CTL_DMA_DONE_DW2`, `WDMA_TXD1_TX_INFO_DMA_DONE2`

---

## 5. WED 核心（wed.c）

### 5.1 DMA Ring 管理

**TX Ring**（WiFi → WED → eth 方向）：
- `wed_tx_ring_init()` — 分配 TX ring，从 WiFi hw->tx[idx] 获取 ring 参数
- 每个 ring cell 大小 = hw->txd_size
- 初始化时设置 `WED_CTL_DMA_DONE`

**RX Ring**（eth → WED → WiFi 方向）：
- `wed_rx_ring_init()` — 分配 RX ring，从 WiFi hw->rx[idx] 获取参数
- 当 idx >= hw->rx_ring_num 时，创建 spare ring（用于 RRO 3.0 额外 ring）
- Spare ring 使用 `dma_alloc_coherent` 分配 HW CR 空间

**RRO Data Ring**（RRO 3.0/3.1）：
- `wed_rx_rro_data_ring_init()` — 从 hw->rx_rro[] 获取参数
- `wed_rx_rro_page_ring_init()` — 从 hw->rx_rro_pg[] 获取参数
- `wed_rx_rro_ind_cmd_ring_init()` — 从 hw->rx_rro_ind_cmd 获取参数

### 5.2 TX Path（WiFi TX → WED → eth）

1. WiFi 驱动调用 `warp_wlan_tx(priv_data, tx_info)`
2. 检查 `wifi_hw_tx_allow()` 确认允许硬件 TX
3. 调用 `wifi_tx_tuple_add()` 添加 TX tuple 到 WED 硬件路径
4. WED 硬件接管：WiFi WPDMA TX ring → WED TX DMA → WDMA TX → PPE → eth

**DMA 使能**：`warp_dma_handler(priv_data, WARP_DMA_TX)` → `warp_dma_ctrl_hw(wed, WARP_DMA_TX)`

### 5.3 RX Path（eth RX → WED → WiFi）

1. 以太网包到达 → PPE → WDMA RX → WED → WiFi WPDMA RX ring
2. WiFi 驱动调用 `warp_wlan_rx(priv_data, rx_info)` 注册 RX tuple
3. 调用 `wifi_rx_tuple_add()` 添加到硬件路径

**RX BM 工作流**：
1. RX BM 预分配 `pkt_num` 个 packet buffer + DMAD
2. 每个 DMAD 关联一个 RX token（通过 `wed_acquire_rx_token` 从 WiFi 驱动获取）
3. WED 硬件从 RX BM 取 DMAD → 填充数据 → 送往 WPDMA RX ring
4. WiFi 处理完后 DMAD 回收到 RX BM

### 5.4 中断处理

```
WiFi PCI IRQ → warp_isr_handler()
  → warp_eint_ctrl_hw(wed, false)     // 禁用中断
  → warp_eint_get_stat_hw(wed, &status, &err_state)
    → 读 WED_EX_INT_STA
    → 写1清除
    → 如果 ERR_MON：读/清 WED_ERR_MON
  → warp_eint_work_hw(wed, status, err_state)
    → 处理动态 BM 中断（dybm_dl_int_disp / dybm_ul_int_disp）
    → 处理 MID_RDY 等
  → warp_eint_ctrl_hw(wed, true)      // 重新使能
```

### 5.5 Reset 流程

**`warp_reset_handler(priv_data, ser_status)`**：

| ser_status | 操作 |
|---|---|
| WIFI_ERR_RECOV_STOP_PDMA0 | 复位 WED 索引/模块，复位 TX ring，退出 TXBM/RXBM，复位 WDMA TX ring |
| WIFI_ETH_ERR_STOP_WED_RX_TRAFFIC | `warp_stop_hw(wed, wdma, WARP_STOP_RX_TRAFFIC)` |
| WIFI_ETH_ERR_START_WED_RX_TRAFFIC | `warp_restore_hw(wed, wdma, WARP_RESTORE_RX_TRAFFIC)` |

**`warp_stop_hw()`**：禁用 WED/WDMA DMA + prefetch + writeback
**`warp_restore_hw()`**：重新使能 DMA + prefetch + writeback

**Reset 类型**：
- `WARP_RESET_IDX_ONLY` — 仅复位 ring 索引
- `WARP_RESET_IDX_MODULE` — 复位索引，失败则复位整个模块
- `WARP_RESET_INTERFACE` — 复位整个接口（TX+RX DMA + BM）
- `WARP_RESET_ALL` — 全部复位

---

## 6. WARP 模块入口（warp_main.c）

### 6.1 module_init 序列

```
warp_module_init()
  ├── memset(&sys_wc, 0, ...)           // 清零全局 warp_ctrl
  ├── spin_lock_init(&warp_ctrl->warp_lock)
  ├── warp_ctrl_proc_init(warp_ctrl)    // 创建 /proc/warp_ctrl/
  ├── warp_ctrl_init(warp_ctrl)
  │     ├── warp_ctrl->warp_num = wed_get_entry_num()  // 从 DTS 获取 WED 数量
  │     ├── 分配 warp_ctrl->entry[] 数组
  │     └── 对每个 entry: warp_entry_init()
  │           ├── warp->idx = idx
  │           ├── warp->slot_id = wed_get_slot_map(idx)
  │           ├── 初始化 sw_conf（默认值）
  │           └── warp_get_swconf_from_dts()  // 从 DTS 覆盖
  ├── bus_config_init(&warp_ctrl->bus)  // PCIE CR mirror 配置
  └── [RRO_2.0] 对每个 entry: warp_wo_set_apsrc_idle()
```

### 6.2 platform driver probe

WiFi 驱动注册时调用 `warp_alloc_client()` + `warp_register_client()`：

```
warp_alloc_client(chip_id, bus_type, wed_id, slot_id, dev)
  ├── warp_cap_support(chip_id)  // 检查 chip_id 在支持列表中
  ├── [PCIE] slot_id = warp_get_pcie_slot(pdev)
  └── warp_entry_acquire(slot_id)  // 按 slot_id 匹配 warp entry

warp_register_client(hw, ops)
  ├── wifi->ops = ops  // 保存 WiFi 回调
  ├── 创建 platform_driver（name = "warp_dev%d"）
  ├── pdriver->probe = warp_probe
  ├── pdriver->of_match_table = warp_of_ids[warp->idx]
  └── platform_driver_register(pdriver)
```

**warp_probe()** 序列：
1. `warp_entry_assign_by_pdev(pdev)` — 绑定 pdev 到 warp entry
2. `warp_msg_init(warp->idx)` — 初始化消息系统
3. `warp_set_dma_mask(pdev, hw)` — 设置 DMA mask（支持 64-bit）
4. `warp_mtable_build_hw(warp)` — 构建 CR 映射表
5. `wed_init(pdev, warp->idx, wed)` — WED 初始化（读版本、ioremap、申请 IRQ）
6. `wdma_init(pdev, warp->idx, wdma, wed->ver)` — WDMA 初始化
7. `wifi_chip_set_irq(wifi, WIFI_REQUEST_IRQ, wed->irq)` — 请求 IRQ
8. `warp_bus_msi_set()` — MSI 设置
9. `wifi_chip_probe()` — WiFi 芯片探测
10. `warp_pdma_mask_set_hw()` — WPDMA mask 设置
11. `warp_bus_set_hw()` — 总线硬件配置
12. `warp_wifi_set_hw()` — WiFi 硬件配置
13. `woif_init(warp, bus)` — WO 接口初始化（固件下载）
14. `wifi->ops->set_attach(true)` — 通知 WiFi 已绑定

### 6.3 多 WED 实例

MT7988 支持 **3 个 WED 实例**（WARP_WED0=0, WARP_WED1=1, WARP_WED2=2）。

- `warp_ctrl->warp_num = wed_get_entry_num()` 从 DTS 获取实际数量
- 每个 warp_entry 有独立的 idx, pdev, wed, wdma, wifi
- 通过 slot_id（PCIE domain_nr）匹配 WiFi 设备到 warp entry
- 每个 WED 对应一个 WOCPU（WO0/WO1/WO2）

**支持芯片列表**：
```c
0x6639, 0x7615, 0x7915, 0x7986, 0x7981, 0x7906, 0x7902, // Bellwether
0x7990, // Eagle
0x7991, 0x7992, // Kite
0x799a, 0x7993, // Griffin NIC
0x799b, 0x80f0, // Blackhawk A0
0x80f1
```

### 6.4 WiFi 驱动绑定

WiFi 驱动通过以下 EXPORT_SYMBOL 函数与 WARP 交互：

| 函数 | 用途 |
|---|---|
| `warp_alloc_client()` | 分配 wifi_hw 结构 |
| `warp_register_client()` | 注册 wifi_ops + 创建 platform driver |
| `warp_client_remove()` | 移除绑定 |
| `warp_ring_init()` | 初始化所有 ring + BM + 中断 |
| `warp_ring_exit()` | 释放所有资源 |
| `warp_wlan_tx()` | TX 路径入口 |
| `warp_wlan_rx()` | RX 路径入口 |
| `warp_isr_handler()` | 中断处理入口 |
| `warp_dma_handler()` | DMA 控制入口 |
| `warp_reset_handler()` | SER/reset 入口 |
| `warp_proxy_read/write()` | CR 代理读写 |
| `warp_get_wed_idx()` | 获取 WED 索引 |
| `warp_get_info()` | 获取 WARP 信息 |
| `warp_set_pao_sta_info()` | 设置 PAO STA 信息 |
| `warp_set_pn_check()` | 设置 PN 检查 |
| `warp_set_particular_to_host()` | 设置 particular to host |
| `warp_msg_send_cmd_handler()` | 发送消息到 WO |
| `warp_hb_chk_handler()` | 心跳检查 |
| `warp_suspend/resume_handler()` | 挂起/恢复 |
| `warp_get_ring_status()` | 获取 ring 状态 |

---

## 7. SER 处理（warp_ser.c）

### 7.1 SER 检测

SER 通过独立 kthread（`wed_task%d`）轮询检测，周期 100ms（`WED_THREAD_PERIOD`）。

**检测逻辑**（`wed_ser_check()`）：
1. **WPDMA TX DRV 停滞**：`wpdma_idle_cnt > 10` && `tx_dma_err_cnt > 10` && `wdma_err_cnt > 10` → 触发 SER
2. **TX BM 错误**：`tx_bm_err_cnt > 10` → 触发 SER
3. **WO 心跳停止**（RRO_2.0）：每 10 个周期检查一次心跳，连续 2 次相同 → WO 无响应

**错误计数器更新**：
- `wed_ser_err_cnt_wpdma_update()` — 检查 WPDMA TX mib 是否停滞
- `wed_ser_err_cnt_txdma_update()` — 检查 TX DMA 状态（0xF=异常 或 0=停滞+cidx!=didx）
- `wed_ser_err_cnt_wdma_update()` — 检查 WDMA 状态（0x8 或 0x5=异常）
- `wed_ser_err_cnt_bm_update()` — 检查 BM 状态（0x9=停滞 + mib 不变 + bm_tx_stat=0）

### 7.2 恢复流程

```
wed_ser_detect()
  ├── warp_ser_update_hw(wed, &state)  // 读取硬件状态
  ├── wed_ser_error_cnt_update()       // 更新错误计数
  ├── wed_ser_check()                  // 检查是否触发 SER
  │     └── 如果 recovery=true:
  │           warp_ser_trigger_hw(&warp->wifi)  // 触发 WiFi SER
  │     └── 如果 recovery=false (默认):
  │           wed_ser_dump(wed)         // 仅 dump 信息
  │           period_time = 3000        // 放慢到 3 秒一次
  └── msleep_interruptible(period_time)
```

**默认 recovery=false**（`WED_SER_RECOVERY_DEFAULT`）——仅检测和记录，不自动恢复。

### 7.3 与 WiFi/HNAT/WED 联动

- **WO 心跳停止** → `wifi_hb_check_notify()` 通知 WiFi 驱动 → WiFi 设置 `WO_STATE_WF_RESET`
- **WiFi SER** → 调用 `warp_reset_handler(WIFI_ERR_RECOV_STOP_PDMA0)` → 复位 WED ring + BM
- **WiFi eth error** → `warp_reset_handler(WIFI_ETH_ERR_STOP/START_WED_RX_TRAFFIC)` → 停止/恢复 RX 流量

---

## 8. WiFi 接口（warp_wifi.c）

### 8.1 wifi_ops 回调清单

warp_wifi.c 是 WiFi 回调的封装层，通过 `wifi->ops->xxx()` 调用 WiFi 驱动注册的回调：

| 回调函数 | 用途 |
|---|---|
| `hw_tx_allow` | 检查是否允许硬件 TX |
| `tx_ring_info_dump` | TX ring 信息 dump |
| `config_atc` | 地址翻译控制（ATC）配置 |
| `do_wifi_reset` | WiFi 芯片复位 |
| `update_wo_rxcnt` | 更新 WO RX 计数 |
| `hb_check_notify` | 心跳检查通知 |
| `warp_ver_notify` | WARP 版本通知 |
| `request_irq` | 请求 IRQ（新接口） |
| `free_irq` | 释放 IRQ（新接口） |
| `swap_irq` | 交换 IRQ（旧接口） |
| `set_attach` | 绑定/解绑通知 |
| `token_rx_dmad_init` | RX DMAD token 初始化 |

### 8.2 MT7992 特定配置

MT7992（chip_id=0x7992，代号 Kite）在支持列表中。MT7991（Eagle）有特殊 PAO 流控 workaround（`hw->chip_id == 0x7991` 时清除 `WED_PAO_AMSDU_FIFO.IS_PRIOR0_RING`）。

WiFi 探测时通过 `wifi_chip_probe()` 传入 WARP 版本信息：
```c
wifi->ops->warp_ver_notify(wifi->hw.priv, warp_ver, warp_sub_ver, 
                           warp_branch, warp_hw_caps);
```

WiFi 硬件能力通过 `hw->hw_cap` bitmap 传递：
- `WIFI_HW_CAP_RRO_3_0` — 支持 RRO 3.0
- `WIFI_HW_CAP_RRO_3_1` — 支持 RRO 3.1

---

## 9. procfs 接口（warp_proc.c）

### 9.1 目录结构

```
/proc/warp_ctrl/
  ├── tracer          // CPU tracer
  ├── conf            // SW 配置（所有 warp 的 TXBM/RXBM 参数）
  ├── warp0/
  │   ├── stat        // 状态 + log level 控制
  │   ├── cfg         // H/W 配置 dump
  │   ├── cr          // CR 读写（echo type rw addr value > cr）
  │   ├── ctrl        // HW_TX_EN 开关
  │   ├── tx          // TX 信息 dump
  │   ├── rx          // RX 信息 dump
  │   ├── wed         // WED 信息 + 命令
  │   ├── wdma        // WDMA 信息 + 命令
  │   ├── rxbm        // RX BM 信息
  │   ├── wo          // WO 固件信息
  │   ├── wo_aee      // WO 异常日志
  │   ├── pao         // PAO 信息
  │   ├── rtqm        // Route QM 信息
  │   └── rro         // RRO 信息
  ├── warp1/ (同上)
  └── warp2/ (同上)
```

### 9.2 命令完整列表

**WED proc 命令**（`echo N > wed`）：

| 命令 | 说明 |
|---|---|
| 0 | TX ring 基本信息 |
| 1 | TX buffer 基本信息 |
| 2 [tkid] | TX buffer 详细信息 |
| 3 [ringid] [idx] | TX ring cell |
| 4 [ringid] [idx] | TX ring raw |
| 5 | Debug 信息 |
| 6 | TX 动态释放 |
| 7 | TX 动态分配 |
| 8 | TX free count |
| 9 | TX reset |
| 10 | RX reset |
| 11 | TX DDR profile |
| 12 | RX DDR profile |
| 13 | Off DDR profile |
| 14 | TXBM 统计 |
| 15 | RXBM 统计 |
| 16 | RX 动态回收 |
| 17 | RX 动态分配 |
| 18 | SER 错误计数 |
| 19 [wcid] | PAO WCID 状态 |
| 20 [wcid] [amsdu_num] [amsdu_len] [vlan] [hdrt] | PAO 设置 WCID |
| 21 | 内存泄漏信息 |
| 22 [se_id] | RRO SE PN 获取 |

**WDMA proc 命令**：
| 0 | 基本信息 |
| 1 [ringid] [idx] | RX ring cell |

**stat 命令**（`echo N > stat`）：
| 0-5 | Log level（OFF/ERR/WAR/INF/LOU/ALL） |
| 10 | 触发 SER |
| 11 | SER dump |

**cr 命令**（`echo type rw addr value > cr`）：
- type: 0=WED, 1=WDMA, 2=WIFI, 3=WOCPU
- rw: 0=READ, 1=WRITE

**conf 命令**（`echo warp_idx:bm:option=value > conf`）：
- bm: 0=TXBM, 1=RXBM
- option: 0=enable, 1=rx_wdma_ring_depth, 2=tx_wdma_ring_depth, 3=alt_quota, 4=budget_limit, 5=refill_watermark, 6=low_threshold, 7=high_threshold, 8=initial_group, 9=max_group, 10=recycle_postponed

---

## 10. Buffer Manager

### 10.1 TX BM v2（warp_tx_bm_v2.c + txbm_hw_v2.c）

**V3 新架构**：ring-based BM，使用 `warp_bm_txdmad` 描述符

**初始化**：
1. 分配 ring（65536 entries）
2. 对每个 entry：
   - 分配 packet buffer（`page_frag_alloc`）
   - DMA map（`dma_map_single` TO_DEVICE）
   - 填充 TXDMAD：SDP0 = pkt_pa, TOKEN = skb_id
   - 通过 `idr_alloc` 管理 skb_id → pkt 映射
3. 硬件配置：token 设置 → MOD_RST → BLEN → BASE → INIT_PTR → 清除 LEGACY → 使能

**与 v1 的关键差异**：
- v1: page-based（VLD_GRP/RSV_GRP），每组 128 packet，最多 64 组（8192 packet）
- v2: ring-based（65536 entries），使用 `idr` 管理 skb_id
- v1: 使能 `LEGACY_EN`
- v2: 清除 `LEGACY_EN`，使能 `TX_TKID_ALI_EN`
- v2 新增 `FREE_FORMAT`：返回 SKBID+SDP 到 BM

### 10.2 RX BM（warp_rx_bm.c）

**结构**：
- 1 个主 ring（65536 entries）
- 每个 entry 关联 1 个 RX token
- packet buffer 通过 `page_frag_alloc` 分配（2 个 page cache 交替使用）
- DMA map FROM_DEVICE

**RX Token 生命周期**：
1. `wed_rx_bm_token_init()` — 初始化时为每个 packet 获取 token
   - 调用 `wed_acquire_rx_token()` → `wifi->ops->token_rx_dmad_init()`
   - 将 token_id 写入 DMAD DW2
2. `wed_rx_bm_token_deinit()` — 释放 token
   - 调用 `wed_release_rx_token()`（当前未实现，返回 -1）

### 10.3 RX TKID

RX TKID 在 V3 中通过 WiFi 驱动管理：
- `wed_acquire_rx_token()` 调用 `ops->token_rx_dmad_init(priv, pkt, pkt_size, pkt_va, pkt_pa)`
- WiFi 驱动返回 token_id，写入 DMAD 的 TOKEN 字段
- 释放时调用 `wed_release_rx_token()`（当前 stub）

### 10.4 水位线机制

**动态 TX BM**（`WED_DYNAMIC_TXBM_SUPPORT`）：

通过 `WED_TX_BM_DYN_TH` 和 `WED_TX_TKID_DYN_TH` 寄存器设置高低水位线。

中断驱动：
- `WED_EX_INT_STA_FLD_TX_BM_HTH` — TX BM 高阈值中断 → `buf_free_task`（收缩 BM）
- `WED_EX_INT_STA_FLD_TX_BM_LTH` — TX BM 低阈值中断 → `buf_alloc_task`（扩展 BM）
- `WED_EX_INT_STA_FLD_TX_TKID_HTH/LTH` — TKID 水位线中断

Tasklet 处理：
- `buf_alloc_task` — 从 budget pool 取 group 扩展 BM + token
- `buf_free_task` — 回收 group 到 budget pool
- `token_alloc_task` — 独立 token 扩展
- `tbudge_refill_handler` — 补充 budget pool
- `tbudge_release_handler` — 释放多余 budget

**动态 RX BM**（`WED_DYNAMIC_RXBM_SUPPORT`）：

通过 `WED_RX_BM_*` 寄存器的水位线中断驱动：
- `WED_EX_INT_STA_FLD_RX_BM_H_BUF` — RX BM 高水位 → `rxbm_recycle_handler`（回收 DMAD）
- `WED_EX_INT_STA_FLD_RX_BM_L_BUF` — RX BM 低水位 → `rxbm_alloc_handler`（扩展 BM）

扩展/回收通过 WED 硬件 FIFO 操作：
- `warp_rx_dybm_w_cache()` — 写 cache（提交新 DMAD 地址）
- `warp_rx_dybm_r_fifo()` — 读 FIFO（回收 DMAD 内容）
- `warp_rx_dybm_mod_thrd()` — 修改阈值
- `warp_rx_dybm_addsub_acked()` — 检查 add/sub 操作是否完成

---

## 11. MT7992 + MT7988 WARP 完整数据通路

### 11.1 TX 加速路径（WiFi TX → WED → PPE → eth）

```
WiFi Driver                    WED Hardware                    PPE/Eth
─────────────────────────────────────────────────────────────────────────
1. warp_wlan_tx(tx_info)
   └→ wifi_tx_tuple_add()
      (写入 WED TX tuple 表)

2. WiFi WPDMA TX Ring          WED WPDMA TX DRV
   ← WED 从 ring 取 TXDMAD     (fetch TXDMAD from WPDMA ring)
                                ↓
                                WED TX DMA
                                (处理 TXDMAD, 添加 WED TXD/TXP)
                                ↓
                                WED TX BM
                                (管理 packet buffer, token)
                                ↓
                                WED WDMA TX DRV
                                (转换格式, 送往 WDMA)
                                ↓
                                WDMA TX → PPE → eth
```

**关键寄存器配置**：
- `WED_GLO_CFG.TX_DMA_EN=1`
- `WED_WPDMA_GLO_CFG.TX_DRV_EN|TX_DDONE_CHK|TX_DDONE_CHK_LAST`
- `WED_WDMA_GLO_CFG.RX_DRV_EN`（WDMA RX 方向用于 TX 路径）
- `WED_CTRL.TX_BM_EN|TX_FREE_AGT_EN|TX_TKID_ALI_EN|TX_PAO_EN`

**PAO 在 TX 路径中的作用**：在 WED TX BM 和 WDMA 之间执行 AMSDU 聚合，9 个聚合引擎并行处理，按 TID 分队列调度。

### 11.2 RX 加速路径（eth RX → PPE → WED → WiFi）

```
PPE/Eth                       WED Hardware                    WiFi Driver
─────────────────────────────────────────────────────────────────────────
1. eth RX → PPE              WDMA RX DRV
   → WDMA RX Ring             (从 PPE 接收包)
                              ↓
                              WED WDMA RX PREF
                              (预取 DMAD)
                              ↓
                              WED RX BM
                              (预分配 RX buffer + token)
                              ↓
                              WED WPDMA RX DRV
                              (填充 RXDMAD, 送往 WiFi)
                              ↓
                              WED WPDMA RX_D DRV (RRO)
                              (RRO 路径, 硬件重排序)
                              ↓
                              WiFi WPDMA RX Ring            2. warp_wlan_rx(rx_info)
                                 (WED 写入 RXDMAD)            └→ wifi_rx_tuple_add()

                              [RRO 3.0 额外路径]
                              RRO RX_D Ring → WiFi
                              RRO MSDU Page Ring → WiFi
                              RRO Ind Cmd Ring → WiFi
```

**关键寄存器配置**：
- `WED_GLO_CFG.RX_DMA_EN=1`
- `WED_WPDMA_GLO_CFG.RX_DRV_EN|RX_DRV_RING0_PKT_PROC|RX_DRV_RING0_CRX_SYNC`
- `WED_WPDMA_RX_D_GLO_CFG.RX_DRV_EN` + RXD_READ_LEN
- `WED_CTRL.RX_BM_EN|RX_RRO_QM_EN|RX_ROUTE_QM_EN`
- [RRO_3.0] `RRO_RX_D_RING_CFG_ADDR_2.DRV_EN=1`

**RRO 3.0 RX 路径**：
1. WDMA RX → WED RX BM（分配 buffer）
2. WED RRO QM（硬件重排序，消除乱序）
3. WED Route QM（路由到正确的 WPDMA ring）
4. RRO RX_D Ring（重排序后的数据 ring）
5. RRO MSDU Page Ring（页面的 MSDU）
6. RRO Ind Cmd Ring（指示命令）

### 11.3 与 HNAT 的交互点

WARP 与 HNAT（PPE）的交互通过 WDMA 端口进行：
- TX 方向：WED → WDMA TX → PSE → PPE → eth netdev（使用 `WDMA_PORT3`）
- RX 方向：eth netdev → PPE → PSE → WDMA RX → WED（使用 `WDMA_PORT8/9/13`）

PPE 转发到 WDMA 的包不走 Linux 网络栈，直接由 WED 硬件加速到 WiFi。WiFi 驱动通过 `warp_wlan_rx()` 注册的 tuple 告诉 WED 哪些流需要硬件加速。

**SER 协调**：
- WiFi SER → `warp_reset_handler(WIFI_ERR_RECOV_STOP_PDMA0)` → 停止 WED + 释放 BM
- eth 错误 → `warp_reset_handler(WIFI_ETH_ERR_STOP_WED_RX_TRAFFIC)` → 停止 WED RX
- WO 崩溃 → 心跳检测 → `wifi_hb_check_notify()` → WiFi 驱动决定是否全复位

---

## 12. 排障索引

### 12.1 关键 procfs 命令

```bash
# 查看 WARP 状态
cat /proc/warp_ctrl/warp0/stat

# 查看 WED 版本
cat /proc/warp_ctrl/warp0/wed

# 设置 log level（0=OFF, 1=ERR, 5=ALL）
echo 5 > /proc/warp_ctrl/warp0/stat

# 触发 SER
echo 10 > /proc/warp_ctrl/warp0/stat

# SER dump
echo 11 > /proc/warp_ctrl/warp0/stat

# 读写 WED 寄存器（type=0, rw=0/1）
echo "0 0 0x208" > /proc/warp_ctrl/warp0/cr       # 读 WED_GLO_CFG
echo "0 1 0x208 0x10" > /proc/warp_ctrl/warp0/cr  # 写 WED_GLO_CFG

# 查看 TX/RX 信息
cat /proc/warp_ctrl/warp0/tx
cat /proc/warp_ctrl/warp0/rx

# 查看/设置 PAO STA 信息
echo 19 1 > /proc/warp_ctrl/warp0/wed  # 查看WCID 1的PAO状态
echo 20 1 13 16384 1 1 > /proc/warp_ctrl/warp0/wed  # 设置WCID 1

# 查看动态 BM 统计
echo 14 > /proc/warp_ctrl/warp0/wed  # TXBM
echo 15 > /proc/warp_ctrl/warp0/wed  # RXBM

# 查看配置
cat /proc/warp_ctrl/conf
```

### 12.2 常见问题排查

| 症状 | 检查项 | 相关寄存器/文件 |
|---|---|---|
| TX 吞吐低 | TX BM free count, PAO 统计 | `echo 8 > wed`, `cat pao` |
| RX 吞吐低 | RX BM 水位, RRO 状态 | `echo 15 > wed`, `cat rro` |
| WO 无响应 | 心跳, WO 固件 | `cat wo`, `echo 11 > stat` |
| SER 频发 | SER 错误计数 | `echo 18 > wed`, `echo 11 > stat` |
| DMA 停滞 | WED/WDMA 状态 | `echo 5 > wed`, `echo "0 0 0x60" > cr` |
| BM 泄漏 | BM 统计, token count | `echo 1 > wed`, `echo 8 > wed` |
| PAO 异常 | PAO QMEM, AMSDU 引擎 | `cat pao` |
| RRO 异常 | RRO ring 状态 | `cat rro`, `cat rtqm` |

### 12.3 关键宏定义索引

| 宏 | 值 | 说明 |
|---|---|---|
| WED_POLL_MAX | 100 | 轮询最大次数 |
| MIOD_CNT | 16 | MIOD 条目数 |
| FB_CMD_CNT | 1024 | Feedback 命令数 |
| RRO_QUE_CNT | 8192 | RRO 队列数 |
| WPDMA_D_PREFETCH_LOW_THRES | 8 | WPDMA 预取低阈值 |
| WPDMA_D_PREFETCH_BURST_SIZE | 16 | WPDMA 预取突发大小 |
| WDMA_RX_PREFETCH_LOW_THRES | 8 | WDMA RX 预取低阈值 |
| WDMA_RX_PREFETCH_BURST_SIZE | 16 | WDMA RX 预取突发大小 |
| WED_THREAD_PERIOD | 100 | SER 轮询周期(ms) |
| WED_MAX_ERR_CNT | 10 | SER 最大错误计数 |
| WED_SER_RECOVERY_DEFAULT | false | SER 恢复默认关闭 |
| MAX_GROUP_SIZE | 256 | 最大 BM 组数(32768 packet) |
| WARP_WED0/1/2 | 0/1/2 | WED 索引 |

### 12.4 值得注意的发现

1. **SER 恢复默认关闭**（`WED_SER_RECOVERY_DEFAULT = false`）：SER 检测到错误后仅 dump 日志和放慢轮询频率，不自动触发恢复。需要手动 `echo 10 > stat` 或设置 `recovery=true`。

2. **RX token 释放未实现**：`wed_release_rx_token()` 直接返回 -1，说明 RX token 一旦分配不会回收。

3. **MT7991 PAO workaround**：`hw->chip_id == 0x7991` 时有 PCIE1 TxRing22 流控问题的 workaround，MT7992 不受影响。

4. **WDMA 双 RX ring**：`WED_WDMA_DUAL_RX_RING` 支持下，非 DBDC 模式时 WDMA ring1 设为最小长度（WDMA_MIN_RING_LEN=6）。

5. **RRO 3.0 page ring 驱动延迟使能**：`RRO_MSDU_PG_RING2_CFG1_FLD_DRV_EN` 必须在 WM 固件下载完成后才能使能，否则 ring 可能损坏。

6. **3 个 WOCPU 架构**：MT7988 有 3 个独立的 WOCPU（WO0/WO1/WO2），每个有独立的 EMI/ILM 和复位地址，但共享 DLM。PCIE 有 3 个 slot（0x11300000/0x11310000/0x11290000）。

7. **TX BM v2 使用 idr 管理 skb_id**：不同于 v1 的 page-based group 管理，v2 使用 Linux `idr` 机制将 skb_id 映射到 packet buffer 指针。

8. **动态 BM 双向**：V3 同时支持动态 TX BM 和动态 RX BM，各自有独立的 tasklet 和中断处理。TX BM 使用 `dybm_dl_int_disp`，RX BM 使用 `dybm_ul_int_disp`。

9. **WED_CTRL2 支持 AXI Ultra 配置**：`GLO_AWULTRA`/`GLO_ARULTRA` 位可以强制 AXI 总线 ultra 模式，用于性能调优。

10. **`warp_whole_chip_wo_reset()` 是空函数**：MT7990+ 不需要整片 WO 复位，注释明确说 "don't need whole chip reset in mt7990"。

11. **CCIF4 通信**：AP MCU 和 WO MCU 之间通过 CCIF4（`WOX_AP2WO_MCU_CCIF4`）通信，基地址 `0x153A5000`，支持 8 个通道，使用 DUMMY/SHADOW 寄存器对传递数据。

12. **WO 固件支持 embedded 和 bin 两种模式**：`CONFIG_WARP_WO_EMBEDDED_LOAD` 编译时内嵌固件（WO0/WO1/WO2_firmware.h），否则运行时加载。
