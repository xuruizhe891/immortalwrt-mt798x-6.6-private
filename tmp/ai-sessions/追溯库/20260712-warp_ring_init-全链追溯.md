# `warp_ring_init` 全链追溯报告

> 日期：2026-07-12
> 起点：`package/mtk/drivers/warp/src/warp_main.c:1151`，函数 `warp_ring_init`
> 仓库根：`/home/rz/Openwrt Developer/0621V2-mt798x-6.6-mtwifi`
> 编译配置：WARP_VERSION=3（MT7988），`CONFIG_WARP_CHIPSET=mt7988`

---

## 0. 条件编译宏索引

| 宏名称 | 在 `warp_ring_init` 中出现位置 | 当前配置是否编译 | 备注 |
|---|---|---|---|
| `WED_INTER_AGENT_SUPPORT` | `warp_ring_init:1163` | 是（`#ifdef` 正文在） | 整个 `warp_ring_init` 的主体包在此宏内 |
| `WED_HW_TX_SUPPORT` | `warp_ring_init:1176` | 是 | TX BM 初始化、WPDMA 环配置 |
| `WED_BMU_SUPPORT` | `warp_ring_init:1177,1186` | 否（`#ifndef` 跳过 BMU） | BMU 不支持时使用独立 BM 初始化 |
| `WED_RX_D_SUPPORT` | `warp_ring_init:1184,1217` | 是 | RX 数据面支持、RRO 等功能 |
| `WED_RX_HW_RRO_3_0` | `warp_ring_init:1193` | 是 | RRO 3.0 硬件支持 |
| `WED_DYNAMIC_RXBM_SUPPORT` | `warp_ring_init:1201` | 是 | 动态 RX BM 支持 |
| `WED_RX_HW_RRO_2_0` | `warp_ring_init:1218` | 是 | RRO 2.0 硬件支持（WOCPU） |
| `WED_HIF_TXD_SUPPORT` | `warp_ring_init:1224` | 是 | HIF TXD 支持 |
| `WED_PAO_SUPPORT` | `warp_ring_init:1228` | 是 | PAO（Packet Aggregation Offload）支持 |

---

## 调用链编号-001

**入口**：`warp_main.c:1151` → `warp_main.c:1160`

### `check_and_update_warp`

**文件**：`warp_main.c:924-940`
**签名**：`inline bool check_and_update_warp(struct warp_entry **warp, struct wed_entry **wed, struct wdma_entry **wdma, struct wifi_entry **wifi, void *priv_data)`

**调用者代码摘要**（`warp_ring_init:1160`）：
```c
if (check_and_update_warp(&warp, &wed, &wdma, &wifi, priv_data) == false)
    goto end;
```

**函数体**（`warp_main.c:928-939`）：
```c
struct warp_entry *_warp = warp_entry_get_by_privdata(priv_data);
if (!_warp) {
    warp_dbg(WARP_DBG_ERR, "%s(): warp can't find for cookie:%p\n", __func__, priv_data);
    return false;
}
*wed = &_warp->wed;
*wdma = &_warp->wdma;
*wifi = &_warp->wifi;
*warp = _warp;
return true;
```

**内部调用**：`warp_entry_get_by_privdata`（`warp_main.c:218-232`）

**`warp_entry_get_by_privdata` 函数体**（`warp_main.c:218-232`）：
```c
unsigned char i;
struct warp_ctrl *warp_ctrl = warp_ctrl_get();  // global &sys_wc
for (i = 0; i < warp_ctrl->warp_num; i++) {
    if (warp_ctrl->entry[i].wifi.hw.priv &&
        warp_ctrl->entry[i].wifi.hw.priv == priv_data)
        return &warp_ctrl->entry[i];
}
return NULL;
```

**返回值处理**：
- `check_and_update_warp` 返回 `false` → `warp_ring_init` 跳转到 `end:` 标签，返回 `ret=0`（静默成功但什么也没做）
- 这个错误被**静默消耗**：只打印调试日志，不向调用者返回错误码

**异常路径**：
- `priv_data` 不在任何已注册的 `warp_entry` 中 → 返回 `false` → 跳过整个初始化
- `warp_ctrl->warp_num = 0`（无 WED 设备）→ `for` 循环不执行 → 返回 `NULL` → 返回 `false`

**关键变量**：
- `priv_data`：调用者传入的 WiFi 驱动私有数据指针（由 `warp_alloc_client`/`warp_register_client` 注册）
- `warp_ctrl`：全局静态变量 `sys_wc`（`warp_main.c:62`）
- 输出参数：`*warp`、`*wed`、`*wdma`、`*wifi`

---

## 调用链编号-002

**入口**：`warp_main.c:1151` → `warp_main.c:1170`
**条件**：`#ifdef WED_INTER_AGENT_SUPPORT`（已编译）

### `warp_wdma_ring_init_hw`

**文件**：`regs/reg_v3/warp_hw.c:3185-3280`
**签名**：`void warp_wdma_ring_init_hw(struct wed_entry *wed, struct wdma_entry *wdma)`

**调用者代码摘要**（`warp_main.c:1170`）：
```c
warp_wdma_ring_init_hw(wed, wdma);
```

**函数体概要**：
```
#ifdef WED_HW_TX_SUPPORT
    for (i = 0; i < rx_ring_ctrl->ring_num; i++) {
        // 向 WDMA 硬件写 ring base/cnt/cidx
        // 向 WED_WDMA 写 WED_WDMA_RX0_BASE/WED_WDMA_RX0_CNT
    }
    // 复位 Prefetch Index
    // 复位 Prefetch FIFO
#endif

#ifdef WED_HW_RX_SUPPORT
    for (i = 0; i < tx_ring_ctrl->ring_num; i++) {
        // 向 WDMA 和 WED_WDMA 写 ring base/cnt/cidx/didx
    }
#endif
```

**两个条件编译分支**：
1. **`WED_HW_TX_SUPPORT`**（当前编译）：配置 WDMA RX 环（数据从 WiFi → WED → WDMA → 内存）
2. **`WED_HW_RX_SUPPORT`**（当前编译）：配置 WDMA TX 环（数据从内存 → WDMA → WED → WiFi）

**`#ifdef WED_WDMA_DUAL_RX_RING` 子分支**：如果 DBDC 不使能且是 ring1，设 ring_len=WDMA_MIN_RING_LEN(6) 以禁用

**返回值处理**：无返回值（void），不产生错误路径

**关键变量**：
- `wdma->res_ctrl.rx_ctrl.rx_ring_ctrl`：RX 环控制结构体
- `wdma->res_ctrl.tx_ctrl.tx_ring_ctrl`：TX 环控制结构体
- `WDMA_RING_OFFSET = 0x10`：相邻环寄存器间距

---

## 调用链编号-003

**入口**：`warp_main.c:1151` → `warp_main.c:1172`

### `warp_wed_init_hw`

**文件**：`regs/reg_v3/warp_hw.c:3080-3098`
**签名**：`void warp_wed_init_hw(struct wed_entry *wed, struct wdma_entry *wdma)`

**调用者代码摘要**（`warp_main.c:1172`）：
```c
warp_wed_init_hw(wed, wdma);
```

**函数体**（`warp_hw.c:3082-3097`）：
```c
u32 wed_wdma_cfg;
warp_io_read32(wed, WED_WDMA_GLO_CFG, &wed_wdma_cfg);
// 清除 BT_SIZE(WDMA burst size)、IDLE_STATE、DYNAMIC SKIP/RECYCLE 位
wed_wdma_cfg &= ~(0x3 << WED_WDMA_GLO_CFG_FLD_WDMA_BT_SIZE);
wed_wdma_cfg &= ~(/* 多个动态特性位 */);
wed_wdma_cfg &= ~(1 << WED_WDMA_GLO_CFG_FLD_RXDRV_DISABLED_FSM_AUTO_IDLE);
// 设 WDMA burst size = 2 (16 DWORD = 64 bytes)
wed_wdma_cfg |= (0x2 << WED_WDMA_GLO_CFG_FLD_WDMA_BT_SIZE);
#ifdef WED_HW_TX_SUPPORT
    warp_io_write32(wed, WED_WDMA_GLO_CFG, wed_wdma_cfg);
#endif
```

**`WED_HW_TX_SUPPORT` 条件分支**：当前编译，写寄存器。`#else` 分支不存在。

**返回值处理**：无返回值，不产生错误路径

---

## 调用链编号-004

**入口**：`warp_main.c:1151` → `warp_main.c:1174`

### `warp_wdma_init_hw`

**文件**：`regs/reg_v3/warp_hw.c:3150-3180`
**签名**：`void warp_wdma_init_hw(struct wed_entry *wed, struct wdma_entry *wdma, int idx)`

**调用参数**（`warp_main.c:1174`）：`warp_wdma_init_hw(wed, wdma, warp->idx)`

**函数体**（`warp_hw.c:3152-3179`）：
1. 写 `WED_WDMA_CFG_BASE = wdma->base_phy_addr`（WDMA 物理基地址）
2. 设 `WED_CTRL` 的 `ETH_DMAD_FMT` 位为 1（以太网 DMAD 格式）
3. 写 `WED_WDMA_OFST0`：GLO_CFG 和 INTS 偏移量
4. 写 `WED_WDMA_OFST1`：RX0_CTRL 和 TX0_CTRL 偏移量
5. 禁用延迟写 CIDX（`WED_WDMA_RX_CIDX_WR_CFG`）

**关键寄存器偏移**：
- `WDMA_GLO_CFG0 - WDMA_TX_BASE_PTR_0` → GLO_CFG 偏移
- `WDMA_INT_STATUS - WDMA_TX_BASE_PTR_0` → INTS 偏移
- `WDMA_RX_BASE_PTR_0 - WDMA_TX_BASE_PTR_0` → RX0_CTRL 偏移

**返回值处理**：无返回值，不产生错误路径

---

## 调用链编号-005

**入口**：`warp_main.c:1151` → `warp_main.c:1178`
**条件**：`WED_HW_TX_SUPPORT`（已编译）且 `!WED_BMU_SUPPORT`（无 BMU，编译此路径）

### `wed_txbm_init`

**文件**：未在已读取范围内找到 `wed_txbm_init` 定义。
**推测位置**：`warp_tx_bm_v2.c` 或 `warp_tx_bm.c`
**符号边界**：有对应退出函数 `wed_txbm_exit(wed)` 在 `warp_main.c:1265`

**返回值处理**：非零 → `goto end` → `return ret`（错误码向上传递）

---

## 调用链编号-006

**入口**：`warp_main.c:1151` → `warp_main.c:1187`
**条件**：`WED_RX_D_SUPPORT`（已编译）且 `!WED_BMU_SUPPORT`（无 BMU，编译此路径）

### `wed_rx_bm_init`

**推测位置**：`warp_rx_bm.c`
**注意**：`warp_rx_bm_init_hw` 已确认在 `warp_hw.c:4065-4105`，但 `wed_rx_bm_init` 是不同的函数（sw 层 vs hw 层）

**返回值处理**：非零 → `goto end` → `return ret`（错误码向上传递）

---

## 调用链编号-007

**入口**：`warp_main.c:1151` → `warp_main.c:1195`
**条件**：`WED_RX_HW_RRO_3_0`（已编译）且运行时 `wifi->hw.hw_cap & BIT(WIFI_HW_CAP_RRO_3_0)`

### `wed_rx_page_bm_init`

**推测位置**：`warp_rx_page_bm.c`
**运行时分支**（`warp_main.c:1194-1198`）：
```c
if (wifi->hw.hw_cap & BIT(WIFI_HW_CAP_RRO_3_0)) {
    ret = wed_rx_page_bm_init(wed, &warp->wifi.hw);
    if (ret) goto end;
}
```

**返回值处理**：非零 → `goto end` → `return ret`

---

## 调用链编号-008

**入口**：`warp_main.c:1151` → `warp_main.c:1203`
**条件**：`WED_DYNAMIC_RXBM_SUPPORT`（已编译）且运行时 `IS_WED_HW_CAP(wed, WED_HW_CAP_DYN_RXBM)`

### `regist_ul_dybm_task`

**推测位置**：外部模块，未在已读源文件中定位
**运行时分支**（`warp_main.c:1202-1206`）：
```c
if (IS_WED_HW_CAP(wed, WED_HW_CAP_DYN_RXBM)) {
    ret = regist_ul_dybm_task(wed);
    if (ret) goto end;
}
```

**返回值处理**：非零 → `goto end` → `return ret`

---

## 调用链编号-009

**入口**：`warp_main.c:1151` → `warp_main.c:1209`

### `warp_wpdma_ring_init_hw`

**文件**：`warp_main.c:872-922`（static 函数，定义在 warp_main.c 内部）
**签名**：`static void warp_wpdma_ring_init_hw(struct wed_entry *wed, struct wifi_entry *wifi)`

**函数体内部调用链（多层条件分支）**：

| 条件宏 | 函数调用 | 实现位置 | 功能 |
|---|---|---|---|
| `WED_TX_SUPPORT` | `warp_tx_ring_init_hw(wed, wifi)` | `warp_hw.c:3287-3318` | 配置 TX 环到 WPDMA 和 WED_WPDMA |
| `WED_RX_SUPPORT` | `warp_rx_ring_init_hw(wed, wifi)` | `warp_hw.c:3325-3344` | 配置 RX 环到 WED_WPDMA |
| `WED_HW_TX_SUPPORT` | `warp_tx_bm_init_hw(wed, wifi)` | 待确认 | TX BM 硬件初始化 |
| `WED_RX_D_SUPPORT + WED_RX_HW_RRO_2_0` | `warp_rx_data_ring_init_hw` | `warp_hw.c:3348-3399` | WFDMA RX data 环配置 |
| `WED_RX_D_SUPPORT` 无条件 | `warp_rx_bm_init_hw(wed, wifi)` | `warp_hw.c:4065-4105` | RX BM 硬件初始化 |
| `WED_RX_HW_RRO_3_0` 或 `3_1`（运行时） | `warp_rx_rro_data_ring_init_hw` 等 | `warp_hw.c` 各自位置 | RRO 3.x 数据/页/指示命令环 |
| `WED_RX_HW_RRO_2_0` | `warp_rx_rro_init_hw` | `warp_hw.c:4107-4160` | RRO 2.0 MIOD/FDBK/Queue 配置 |
| `WED_RX_HW_RRO_2_0`（无条件调用） | `warp_rx_route_qm_init_hw` | `warp_hw.c:4353-4382` | RTQM 配置和使能 |

**返回值处理**：void 函数，内部子函数返回值不检查

---

## 调用链编号-010

**入口**：`warp_main.c:1151` → `warp_main.c:1211`

### `warp_int_ctrl_hw`

**文件**：`regs/reg_v3/warp_hw.c:2777-2878`
**签名**：`void warp_int_ctrl_hw(struct wed_entry *wed, struct wifi_entry *wifi, struct wdma_entry *wdma, u32 int_agent, u8 enable, u32 pcie_ints_offset, int idx)`

**调用参数**（`warp_main.c:1211-1212`）：
```c
warp_int_ctrl_hw(wed, wifi, wdma, ALL_INT_AGENT, true, bus->pcie_ints_offset, warp->idx);
```

**函数体内部调用序列**：

1. `wed_ctr_intr_set(wed, ALL_INT_AGENT, true)`（`warp_hw.c:2570-2613`）
   - `WPDMA_INT_AGENT`：设 `WED_CTRL` 的 `WPDMA_INT_AGT_EN` 位
   - `WDMA_INT_AGENT`（`WED_HW_TX_SUPPORT`）：设 `WDMA_INT_AGT_EN` 位
   - `ALL_INT_AGENT`：同时使能两者
   - `WED_DELAY_INT_SUPPORT`：设延迟中断配置

2. `wed_wpdma_inter_tx_init(wed, hw)`（`warp_hw.c:2638-2674`）
   - 根据 `hw->tx_ring_num`（1 或 2），配置 WPDMA TX 完成中断
   - `WED_RX_SUPPORT`：同时配置 TX_FREE（RX 侧释放通知）中断

3. `wed_wpdma_inter_rx_init(wed, hw)`（`warp_hw.c:2679-2706`）
   - 根据 `hw->rx_ring_num`（1 或 2），配置 WPDMA RX 完成中断

4. 如果 `hw_cap & RRO_3_0`：`wed_wpdma_inter_rx_rro_init(wed, hw)`（`warp_hw.c:2711-2766`）
   - 配置 RRO RX data 和 RRO MSDU page 完成中断

5. `WED_HW_TX_SUPPORT` 分支：配置 WDMA RX 完成中断
6. `WED_HW_RX_SUPPORT` 分支：配置 WDMA TX 完成中断

7. 设置 PDMA 中断屏蔽

**返回值处理**：无返回值

---

## 调用链编号-011

**入口**：`warp_main.c:1151` → `warp_main.c:1214`

### `warp_eint_init_hw`

**文件**：`regs/reg_v3/warp_hw.c:2883-2919`
**签名**：`void warp_eint_init_hw(struct wed_entry *wed)`

**函数体**：
- `WED_DYNAMIC_TXBM_SUPPORT`：使能 `TX_BM_HTH`、`TX_BM_LTH`、`TX_TKID_HTH`、`TX_TKID_LTH`
- `WED_DYNAMIC_RXBM_SUPPORT`：使能 `RX_BM_H_BUF`、`RX_BM_L_BUF`
- 无条件使能 `RX_DRV_COHERENT`
- `WED_HW_CAP_PASSIVE_INT`：使能 `RX_DIDX_FIN0/1`
- **`ERR_MON` 被注释掉**（注释说明会导致 IRQ storm，恢复机制实现后才能启用）
- 写入 `wed->ext_int_mask`
- `WED_RX_D_SUPPORT`：设 `ext_int_mask1/2/3` 的 `MID_RDY`

**注释陷阱**（`warp_hw.c:2907-2911`）：
```c
/* TODO:
 * Commented since irq storm occurs without recovery,
 * Uncomment if recovery has been implemented
 */
//value |= (1 << WED_EX_INT_STA_FLD_ERR_MON);
```

ERR_MON 外部中断被故意禁用——硬件错误检测的关键路径不可用。

**返回值处理**：无返回值

---

## 调用链编号-012

**入口**：`warp_main.c:1151` → `warp_main.c:1215`

### `warp_eint_ctrl_hw`

**声明**：`warp_hw.h:121`：`void warp_eint_ctrl_hw(struct wed_entry *wed, u8 enable)`
**调用参数**：`warp_eint_ctrl_hw(wed, true)`
**实现位置**：未在已读范围内定位，推测在 `reg_v3/warp_hw.c` 中（可能位于 4600-5000 行之间未读部分）

**返回值处理**：void

---

## 调用链编号-013

**入口**：`warp_main.c:1151` → `warp_main.c:1220`
**条件**：`WED_RX_D_SUPPORT` + `WED_RX_HW_RRO_2_0`（均已编译）

### `warp_set_rrocfg`

**文件**：`warp_main.c:286-321`
**签名**：`static int warp_set_rrocfg(struct wed_entry *wed, u8 wed_idx, struct wifi_hw *hw)`

**函数体**：
```c
struct wed_rro_ctrl *rro_ctrl = &wed->res_ctrl.rx_ctrl.rro_ctrl;
struct wo_cmd_wedcfg_para wedcfg_para = {0};
struct warp_msg_cmd cmd = {0};

// 填充 WO_MIOD_RING 和 WO_FBCMD_RING 参数
wedcfg_para.ring[WO_MIOD_RING].baseaddr = rro_ctrl->miod_desc_base_mcu_view;
wedcfg_para.ring[WO_MIOD_RING].maxcnt = rro_ctrl->miod_cnt;
wedcfg_para.ring[WO_MIOD_RING].unit_sz = rro_ctrl->miod_entry_size;
wedcfg_para.ring[WO_FBCMD_RING].baseaddr /* = miod_base + miod_cnt * miod_entry_size */;
wedcfg_para.ring[WO_FBCMD_RING].maxcnt = rro_ctrl->fdbk_cnt;
wedcfg_para.ring[WO_FBCMD_RING].unit_sz = 4;
wedcfg_para.wed_baseaddr = wed->base_addr;
wedcfg_para.mac_ver = hw->mac_ver;

// 构造 WO_CMD_WED_CFG 消息发送到 WOCPU
cmd.param.cmd_id = WO_CMD_WED_CFG;
cmd.param.to_id = MODULE_ID_WO;
cmd.param.wait_type = WARP_MSG_WAIT_TYPE_RSP_STATUS;
cmd.param.timeout = 3000;
cmd.msg = (u8 *)&wedcfg_para;
cmd.msg_len = sizeof(struct wo_cmd_wedcfg_para);

return warp_msg_send_cmd(wed_idx, &cmd);
```

**外部边界**：`warp_msg_send_cmd` 实现在 `mcu/warp_msg.c`（WOCPU 通信模块）

**返回值处理**：此函数返回值在 `warp_ring_init` 中**被静默消耗**——没有赋值给 `ret`，没有条件判断，任何错误都被忽略。

---

## 调用链编号-014

**入口**：`warp_main.c:1151` → `warp_main.c:1225-1226`
**条件**：`WED_HIF_TXD_SUPPORT`（已编译）

### `hif_txd_init` 和 `hif_txd_init_hw`

**`hif_txd_init`**：
- 声明于 `wed.h:470`：`int hif_txd_init(struct wed_entry *wed)`
- 调用 `warp_pao_hif_txd_init_base(wed)` 在 `pao_hw.c:34` 中

**`hif_txd_init_hw`**：
- 声明于 `warp_hw.h:247`：`int hif_txd_init_hw(struct wed_entry *wed, struct wifi_entry *wifi)`
- 实现在 `regs/reg_v3/pao_hw.c` 中

**返回值处理**：
- `hif_txd_init(wed)` 的返回值被**静默消耗**（不赋值给 `ret`）
- `hif_txd_init_hw(wed, wifi)` 返回值同上

---

## 调用链编号-015

**入口**：`warp_main.c:1151` → `warp_main.c:1229`
**条件**：`WED_PAO_SUPPORT`（已编译）

### `warp_pao_init_hw`

**文件**：`regs/reg_v3/pao_hw.c`
**声明于**：`warp_hw.h:250`：`void warp_pao_init_hw(struct wed_entry *wed, struct wifi_entry *wifi)`

**返回值处理**：无返回值（void）

---

## 调用链编号-016

**入口**：`warp_main.c:1151` → `warp_main.c:1231-1233`

### `end:` 标签和返回值路径

```c
end:
    return ret;
```

`ret` 在函数入口初始化为 0。只有以下路径可设置 `ret` 为非零：
- `wed_txbm_init()` 失败（`warp_main.c:1178-1180`）
- `wed_rx_bm_init()` 失败（`warp_main.c:1187-1189`）
- `wed_rx_page_bm_init()` 失败（`warp_main.c:1195-1197`）
- `regist_ul_dybm_task()` 失败（`warp_main.c:1203-1205`）

**导出符号**（`warp_main.c:1234`）：
```c
EXPORT_SYMBOL(warp_ring_init);
```
此符号被导出给外部模块（`mt_wifi.ko` / `mtk_hwifi.ko`）使用。

---

## 未在本仓库定位定义的函数列表

| 函数名 | 推测位置 | 依据 |
|---|---|---|
| `wed_txbm_init` | `warp_tx_bm_v2.c` 或外部模块 | 在 warp_main.c:1178 调用，非 static |
| `wed_rx_bm_init` | `warp_rx_bm.c` 或外部模块 | 在 warp_main.c:1187 调用，非 static |
| `wed_rx_page_bm_init` | `warp_rx_page_bm.c` 或外部模块 | 在 warp_main.c:1195 调用，非 static |
| `regist_ul_dybm_task` | 外部模块 | 在 warp_main.c:1203 调用 |
| `warp_eint_ctrl_hw` | `reg_v3/warp_hw.c` 未读部分（4600-5000 行） | warp_hw.h:121 声明 |
| `hif_txd_init` | `wed.c` 后部 | wed.h:470 声明 |
| `warp_tx_bm_init_hw` | `reg_v3/warp_hw.c` 或 `txbm_hw_v2.c` | warp_wpdma_ring_init_hw 内调用 |
| `warp_msg_send_cmd` | `mcu/warp_msg.c` | warp_set_rrocfg 调用 |

---

## 调用的其他模块

| 模块 | 交互方式 | 用途 |
|---|---|---|
| **WO/MCU**（`mcu/warp_msg.c`） | `warp_msg_send_cmd` | 向 WOCPU 发送 WED 配置命令 |
| **WiFi 驱动**（`mt_wifi.ko`） | `EXPORT_SYMBOL(warp_ring_init)` | WiFi 驱动调用此函数初始化 WED/WDMA 环 |
| **Linux DMA API** | `dma_map_single`、`warp_dma_buf_alloc` | DMA 缓冲分配和映射 |
| **Linux procfs** | `/proc/warp_ctrl/` | proc 接口 |

---

## 关键运行时条件判断摘要

| 条件 | 位置 | 真值分支 | 假值分支 |
|---|---|---|---|
| `check_and_update_warp` 返回 `false` | warp_main.c:1160 | 跳过整个初始化 | 继续后续流程 |
| `wifi->hw.hw_cap & BIT(WIFI_HW_CAP_RRO_3_0)` | warp_main.c:1194 | 调用 `wed_rx_page_bm_init` | 跳过 |
| `IS_WED_HW_CAP(wed, WED_HW_CAP_DYN_RXBM)` | warp_main.c:1202 | 调用 `regist_ul_dybm_task` | 跳过 |
| `ring->spare`（`warp_rx_data_ring_init_hw`） | warp_hw.c:3367 | 通过 VA 直接写寄存器 | 通过 WFDMA 写 WiFi CR |
| `hw->tx_free_done_ver <= 0x5`（`wed_dma_ctrl`） | warp_hw.c:471 | 设 CHK+UNSUPPORTED 版本 | 设 EVENT_PKT_FMT_VER=4 |

---

## 返回值路径总图

```
warp_ring_init(priv_data)
  │
  ├─ check_and_update_warp() == false → return 0 (静默跳过)
  │
  ├─ [WED_HW_TX_SUPPORT && !WED_BMU_SUPPORT]
  │   wed_txbm_init() != 0 → goto end → return ret
  │
  ├─ [WED_RX_D_SUPPORT && !WED_BMU_SUPPORT]
  │   wed_rx_bm_init() != 0 → goto end → return ret
  │
  ├─ [WED_RX_HW_RRO_3_0 && hw_cap] 
  │   wed_rx_page_bm_init() != 0 → goto end → return ret
  │
  ├─ [WED_DYNAMIC_RXBM_SUPPORT && hw_cap]
  │   regist_ul_dybm_task() != 0 → goto end → return ret
  │
  ├─ warp_wpdma_ring_init_hw() → void (内部多层)
  ├─ warp_int_ctrl_hw() → void
  ├─ warp_eint_init_hw() → void
  ├─ warp_eint_ctrl_hw() → void
  ├─ [WED_RX_D_SUPPORT + WED_RX_HW_RRO_2_0]
  │   warp_set_rrocfg() → 返回值被静默消耗
  ├─ [WED_HIF_TXD_SUPPORT]
  │   hif_txd_init() → 返回值被静默消耗
  │   hif_txd_init_hw() → void
  ├─ [WED_PAO_SUPPORT]
  │   warp_pao_init_hw() → void
  │
  └─ end: return ret (0=成功，或上述失败路径的错误码)
```

---

## 已在 `warp_hw.c` 中确认位置的函数索引

| 函数名 | 文件 | 行号 | 签名 |
|---|---|---|---|
| `warp_wed_init_hw` | `reg_v3/warp_hw.c` | 3080-3098 | void(wed, wdma) |
| `warp_wdma_init_hw` | `reg_v3/warp_hw.c` | 3150-3180 | void(wed, wdma, idx) |
| `warp_wdma_ring_init_hw` | `reg_v3/warp_hw.c` | 3185-3280 | void(wed, wdma) |
| `warp_int_ctrl_hw` | `reg_v3/warp_hw.c` | 2777-2878 | void(wed, wifi, wdma, int_agent, enable, offset, idx) |
| `warp_eint_init_hw` | `reg_v3/warp_hw.c` | 2883-2919 | void(wed) |
| `warp_tx_ring_init_hw` | `reg_v3/warp_hw.c` | 3287-3318 | int(wed, wifi) |
| `warp_rx_ring_init_hw` | `reg_v3/warp_hw.c` | 3325-3344 | int(wed, wifi) |
| `warp_rx_data_ring_init_hw` | `reg_v3/warp_hw.c` | 3348-3399 | int(wed, wifi) |
| `warp_rx_bm_init_hw` | `reg_v3/warp_hw.c` | 4065-4105 | int(wed, wifi) |
| `warp_rx_rro_init_hw` | `reg_v3/warp_hw.c` | 4107-4160 | int(wed, wifi) |
| `warp_rx_route_qm_init_hw` | `reg_v3/warp_hw.c` | 4353-4382 | int(wed, wifi) |
| `warp_rx_page_bm_init_hw` | `reg_v3/warp_hw.c` | 4410-4438 | int(wed, wifi) |
| `wed_dma_ctrl` | `reg_v3/warp_hw.c` | 394-622 | static void(wed, txrx) |
| `wed_ctr_intr_set` | `reg_v3/warp_hw.c` | 2570-2613 | static void(wed, int_agent, enable) |
| `warp_wpdma_ring_init_hw` | `warp_main.c` | 872-922 | static void(wed, wifi) |
| `check_and_update_warp` | `warp_main.c` | 924-940 | inline bool(...) |
| `warp_set_rrocfg` | `warp_main.c` | 286-321 | static int(wed, wed_idx, hw) |

---

## 锁/内存/循环边界行号记录

| 类型 | 位置 | 说明 |
|---|---|---|
| `spin_lock` | warp_main.c:136,149,820 | warp_ref / warp_ctrl 初始化 |
| 循环 - `for` | warp_main.c:165,200,265,859 | warp_entry 查找 |
| 循环 - `while` | warp_main.c:93,857 | warp_cap_support / warp_cr_search |
| DMA 分配 | warp_tx_bm_v2.c:97 | wed_tx_bm_ring_init dma_buf_alloc |
| DMA 分配 | wed.c:185 | tx_ring_init dma_buf_alloc |
| DMA 映射 | warp_tx_bm_v2.c:62 | dma_map_single (TO_DEVICE) |
| DMA 映射 | warp_rx_page_bm.c:70 | dma_map_single (FROM_DEVICE) |
| `memset` | warp_main.c:187,419,819 | 结构体清零 |

---

## EXPORT_SYMBOL 边界记录

| 符号名 | 文件:行号 | 外部调用者推测 |
|---|---|---|
| `warp_ring_init` | warp_main.c:1234 | `mt_wifi.ko` / `mtk_hwifi.ko` |
| `warp_ring_exit` | warp_main.c:1285 | 同上 |
| `warp_get_wed_idx` | warp_main.c:962 | WiFi 驱动 |
| `warp_proxy_read` | warp_main.c:994 | WiFi 驱动 |
| `warp_proxy_write` | warp_main.c:1026 | WiFi 驱动 |
| `warp_get_info` | warp_main.c:1049 | WiFi 驱动 |
| `warp_set_info` | warp_main.c:1058 | WiFi 驱动 |
| `warp_alloc_client` | warp_main.c:1081 | WiFi 驱动 |
| `warp_register_client` | warp_main.c:1124 | WiFi 驱动 |
| `warp_client_remove` | warp_main.c:1145 | WiFi 驱动 |
| `warp_wlan_tx` | warp_main.c:1315 | WiFi 驱动 TX 路径 |
| `warp_wlan_rx` | warp_main.c:1333 | WiFi 驱动 RX 路径 |
| `warp_isr_handler` | warp_main.c:1360 | 中断处理 |
| `warp_dma_handler` | warp_main.c:1380 | DMA 控制 |
| `warp_reset_handler` | warp_main.c:1457 | SER 恢复 |

---

## 注释陷阱记录

### `ERR_MON` 禁用（`warp_hw.c:2907-2911`）

```c
/* TODO:
 * Commented since irq storm occurs without recovery,
 * Uncomment if recovery has been implemented
 */
```
硬件错误检测外部中断被禁用，原因是缺少恢复机制会导致 IRQ storm。这意味着硬件错误事件（例如 `TX_DMA_W_RESP_ERR`、`RX_DRV_R_RESP_ERR`）只能通过轮询 `WED_ERR_MON` 寄存器检测，不会触发中断通知。

---

## 下一轮继续追踪的起点

1. 读取 `warp_rx_bm.c` 全文找到 `wed_rx_bm_init`
2. 读取 `warp_rx_page_bm.c` 全文找到 `wed_rx_page_bm_init`
3. 读取 `reg_v3/pao_hw.c` 全文确认 `warp_pao_init_hw` 和 `hif_txd_init_hw`
4. 读取 `wed.c` 全文找到 `hif_txd_init`
5. 在 `warp_hw.c` 4600-5000 行区域找到 `warp_eint_ctrl_hw`
6. 确认 `warp_tx_bm_init_hw` 定义位置
7. 如果需要，读取 `mcu/warp_msg.c` 确认 `warp_msg_send_cmd` 的 WO 通信细节
