# MTK AP 二层硬件数据路径卸载全景研究（MT7988 / TL-7DR7230 v2）

> **研究目标**：把 TL-7DR7230 v2 在 AP 模式下“WiFi 空口 ⇄ 有线口”的完整二层硬件卸载链路串起来，明确 `mt_wifi7` → `WARP/WHNAT` → `WED/WDMA` → `HNAT/PPE` → `DSA/GMAC/QDMA` 各层如何耦合、如何注册、如何排障。
>
> **阅读前提**：本仓库使用 Linux 6.6，MTK 闭源 `mt_wifi7` + `WARP` + `WHNAT` 插件，`kmod-mediatek_hnat` 对应 HNAT V3（`CONFIG_MEDIATEK_NETSYS_V3`）。平台为 MT7988D。

---

## 5 行摘要

- AP 模式下，二层转发/ NAT 流量可通过 WED/WDMA 直接注入 PPE，绕过大部分 CPU 协议栈。
- `mt_wifi7` 通过 WEXT 暴露无线控制面，并在 `WLAN_HOOK_SYS_UP` 时触发 `warp_proxy.c` / WHNAT 的初始化。
- WARP 代理负责把 WiFi 接口注册到 HNAT（`ppe_dev_register_hook`），并在 TX 路径填充 `hnat_winfo`（`wcid/bssid/ringidx`）。
- HNAT/PPE 维护 FOE 转发表，命中 BIND 后直接把包从 WDMA 送回到 WED/WPDMA，或反向送到 GMAC/QDMA 出有线口。
- 任何一环的接口命名、DTS `ext-devices`、WED ring 初始化、`turboacc` 开关不一致，都会导致 fallback 到 CPU 或流量中断。

---

## 1. 术语表

| 术语 | 说明 |
|------|------|
| **WED** | WiFi Ethernet Dispatch。把 WPDMA ring 映射到 WDMA，实现 WiFi ↔ 以太网方向的数据包直接转发。 |
| **WDMA** | WiFi DMA。PPE 与 WED 之间的 DMA 通道，负责把包注入或抽出 PPE。 |
| **WOCPU** | WiFi Offload CPU。WARP 子系统里的独立 MCU，负责 WED 卸载的辅助控制/中断聚合。 |
| **WARP** | WiFi Accelerator Resource Pool。MTK WiFi offload 的总称，包含 WED/WDMA/WOCPU 等模块。 |
| **WHNAT** | WiFi HNAT。`mt_wifi7` 的插件，负责把 WiFi 接口注册到 HNAT，协调 WED/WDMA ring。 |
| **HNAT** | Hardware NAT。即 PPE 硬件转发，负责 NAT/NAPT/路由/VLAN/PPPoE 等二层/三层修改。 |
| **PPE** | Packet Processing Engine。HNAT 的核心硬件，维护 FOE 转发表并执行转发决策。 |
| **FOE** | Forwarding Operation Entry。PPE 转发表项，包含五元组、NAT 转换、目的端口、`hnat_winfo` 等。 |
| **DSA** | Distributed Switch Architecture。Linux 对 MT7988 内置 switch 的抽象，`lan1`~`lan4` 为 slave 接口。 |
| **GMAC** | Gigabit MAC。以太网 MAC 控制器，`gmac0` 接 DSA switch，`gmac1` 接内置 2.5G PHY（WAN）。 |
| **QDMA** | Queue DMA。CPU 路径的 TX 队列调度引擎。 |
| **PDMA** | Packet DMA。CPU 路径的 RX/TX DMA，处理非卸载流量。 |
| **WEXT** | Wireless Extensions。`mt_wifi7` 通过 `wireless_handlers` 暴露 `iwpriv`/`iwconfig` 等用户态接口。 |
| **VIF** | Virtual Interface。如 `ra0/rai0/rax0`（AP）、`apcli0`（STA）、`wds0`、`mesh0` 等虚拟网口。 |

---

## 2. 数据路径全景图

### 2.1 下行（WAN / LAN → WiFi 空口）

```
外部 RJ45
   │
   ▼
┌─────────────┐
│  int_2p5g   │   WAN 口（gmac1 + 内置 2.5G PHY）
│   PHY       │   或 DSA slave lan1~lan4（内置 GSW PHY）
└──────┬──────┘
       │
       ▼
┌─────────────┐     ┌─────────────────────────────────────┐
│   GMAC      │────►│  PPE（Packet Processing Engine）    │
│  gmac0/1    │     │  查 FOE 表：                        │
└─────────────┘     │  - BIND 命中 → 按 dp 转发           │
                    │  - 未命中      → 上送 CPU（QDMA/PDMA）│
                    └─────────────┬───────────────────────┘
                                  │
                                  ▼
                    ┌─────────────────────────────┐
                    │  WDMA（WiFi DMA）            │
                    │  注入/取出 PPE，送往 WED     │
                    └─────────────┬───────────────┘
                                  │
                                  ▼
                    ┌─────────────────────────────┐
                    │  WED（WiFi Ethernet Dispatch）│
                    │  维护 WPDMA ring 映射         │
                    │  填充 hnat_winfo（wcid/bssid）│
                    └─────────────┬───────────────┘
                                  │
                                  ▼
                    ┌─────────────────────────────┐
                    │  PCIe WPDMA TX ring          │
                    │  mt_wifi7 TX DMA             │
                    └─────────────┬───────────────┘
                                  │
                                  ▼
                    ┌─────────────────────────────┐
                    │  MT7992 WiFi 基带/射频        │
                    │  空口 TX                      │
                    └─────────────────────────────┘
```

### 2.2 上行（WiFi 空口 → WAN / LAN）

```
WiFi 空口 RX
   │
   ▼
┌─────────────────────────────┐
│  MT7992 WiFi 基带/射频        │
│  空口 RX                      │
└─────────────┬───────────────┘
              │
              ▼
┌─────────────────────────────┐
│  PCIe WPDMA RX ring          │
│  mt_wifi7 RX DMA             │
└─────────────┬───────────────┘
              │
              ▼
┌─────────────────────────────┐
│  WED（WiFi Ethernet Dispatch）│
│  把 RX 包送 WDMA              │
│  提取/携带 hnat_winfo         │
└─────────────┬───────────────┘
              │
              ▼
┌─────────────────────────────┐
│  WDMA（WiFi DMA）            │
│  注入 PPE                     │
└─────────────┬───────────────┘
              │
              ▼
┌─────────────────────────────────────┐
│  PPE（Packet Processing Engine）    │
│  查反向 FOE 表：                    │
│  - BIND 命中 → 反向 NAT、改目的 MAC │
│                VLAN/PPPoE，送 GMAC  │
│  - 未命中      → 上送 CPU           │
└─────────────┬───────────────────────┘
              │
              ▼
┌─────────────────────────────┐
│  GMAC + DSA switch          │
│  gmac0 → lan1~lan4          │
│  gmac1 → wan                │
└─────────────────────────────┘
```

### 2.3 控制面（Netfilter / Flow Offload）

- 首个未命中包上 CPU 后，经过 `NF_INET_PRE_ROUTING` / `FORWARD` / `POST_ROUTING`。
- `hnat_nf_hook.c` 在 `POST_ROUTING` 调用 `skb_to_hnat_info()`，把 conntrack + route + neighbor 信息写入 FOE。
- 对 WHNAT 路径，WARP 代理在 WiFi TX 时调用 `mtk_sw_nat_hook_tx()`，把 `hnat_winfo` 写入 FOE，最终把表项置为 `BIND`。

---

## 3. 组件解剖

### 3.1 `mt_wifi7` 驱动：WEXT 接口、WLAN hook、`warp_proxy.c`

#### 3.1.1 WEXT 接口注册

文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/rt_main_dev.c`

```c
#if WIRELESS_EXT >= 12
if (RTMP_DRIVER_MAIN_INF_CHECK(pAd, RT_DEV_PRIV_FLAGS_GET(net_dev)) == NDIS_STATUS_SUCCESS) {
#ifdef CONFIG_APSTA_MIXED_SUPPORT
#ifdef CONFIG_WIRELESS_EXT
    if (OpMode == OPMODE_AP)
        net_dev->wireless_handlers = (struct iw_handler_def *) &rt28xx_ap_iw_handler_def;
#endif
#endif
}
#endif
```

- `rt28xx_ap_iw_handler_def` 提供 WEXT（Wireless Extensions）handler，用户态通过 `iwpriv` / `iwconfig` 与驱动交互。
- 该接口也用于 `luci-app-mtk`、脚本、profile 生成等控制面路径。

#### 3.1.2 WLAN hook 框架

文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/include/os/rt_linux_txrx_hook.h`

```c
enum wlan_hook_point {
    WLAN_HOOK_HIF_INIT,
    WLAN_HOOK_HIF_EXIT,
    WLAN_HOOK_TX,
    WLAN_HOOK_RX,
    WLAN_HOOK_SYS_UP,
    WLAN_HOOK_SYS_DOWN,
    ...
};

struct mt_wlan_hook_ops {
    const char *name;
    unsigned int hooks;
    unsigned int (*fun)(unsigned short hook, void *ad, void *priv);
    unsigned int priority;
};
```

- `WLAN_HOOK_SYS_UP` 在 `rt_main_dev.c` 中调用：

```c
WLAN_HOOK_CALL(WLAN_HOOK_SYS_UP, pAd, NULL);
```

- 该 hook 触发 WARP 代理与 WHNAT 的初始化。

#### 3.1.3 `warp_proxy.c` 注册

文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/warp_proxy/warp_proxy.c`

```c
static struct mt_wlan_hook_ops  warp_ops = {
    .name = "WARP",
    .hooks = (1 << WLAN_HOOK_HIF_INIT) |
             (1 << WLAN_HOOK_HIF_EXIT) |
             (1 << WLAN_HOOK_DMA_SET) |
             (1 << WLAN_HOOK_SYS_UP) |
             (1 << WLAN_HOOK_SYS_DOWN) |
             (1 << WLAN_HOOK_ISR) |
             (1 << WLAN_HOOK_TX) |
             (1 << WLAN_HOOK_RX) |
             ...,
    .fun = client_handle,
    .priority = WLAN_HOOK_PRI_WOE
};

static int __init warp_proxy_init(void)
{
    mt_wlan_hook_register(&warp_ops);
    return 0;
}
```

- `client_handle()` 在 `WLAN_HOOK_SYS_UP` 分支调用 `client_driver_probe(ad)`，进入 WARP 客户端注册流程。

---

### 3.2 WARP/WHNAT 代理

#### 3.2.1 `warp_proxy.c` 的 SYS_UP 处理

文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/warp_proxy/warp_proxy.c`

```c
static u32 client_handle(u16 hook, void *ad, void *priv)
{
    if (!client_whnat_en_get(ad))
        return 0;

    switch (hook) {
    case WLAN_HOOK_HIF_INIT:
        warp_ring_init(ad);
        break;
    case WLAN_HOOK_TX:
        warp_wlan_tx(ad, priv);
        break;
    case WLAN_HOOK_RX:
        warp_wlan_rx(ad, priv);
        break;
    case WLAN_HOOK_SYS_UP:
        client_driver_probe(ad);
        break;
    case WLAN_HOOK_SYS_DOWN:
        client_driver_remove(ad);
        break;
    ...
    }
}
```

```c
static void client_driver_probe(void *ad)
{
    struct wifi_hw *hw;
    u32 bus_type = client_get_bus_type(ad);
    u32 chip_id = client_get_chip_id(ad);

    if (!client_whnat_en_get(ad)) {
        proxy_print("%s(): chip not enable wifi hardware nat feature!\n", __func__);
        return;
    }

    hw = warp_alloc_client(chip_id, bus_type, slot_id, client_get_hif_dev(ad));
    if (!hw)
        goto err;

    client_cap_get(hw, ad);
    client_register(hw);
    register_fw_cmd_notifier(ad, &fw_cmd_ne);
}
```

- `client_whnat_en_get()` 读取 `physical_dev->whnat_en`，即 profile 中 `WHNAT=1` 是否开启。
- `client_cap_get()` 收集 tx/rx ring 数量、token、irq、DMA 地址等硬件能力。
- `warp_alloc_client()` 把该 WiFi 卡注册为 WARP 的一个 client。

#### 3.2.2 WHNAT 的 `whnat_handle()`

文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/woe_main.c`

```c
static unsigned int whnat_handle(unsigned short hook, void *ad, void *priv)
{
    switch (hook) {
    case WLAN_HOOK_HIF_INIT:
        whnat_ring_init(ad);
        break;
    case WLAN_HOOK_HIF_EXIT:
        whnat_ring_exit(ad);
        break;
    case WLAN_HOOK_TX:
        whnat_wlan_tx(ad, priv);
        break;
    case WLAN_HOOK_SYS_UP:
        whnat_driver_init(ad);
        break;
    case WLAN_HOOK_SYS_DOWN:
        whnat_driver_exit(ad);
        break;
    ...
    }
}
```

```c
static struct mt_wlan_hook_ops whnat_ops = {
    .name = "WHNAT",
    .hooks = (1 << WLAN_HOOK_HIF_INIT) |
             (1 << WLAN_HOOK_HIF_EXIT) |
             (1 << WLAN_HOOK_DMA_SET) |
             (1 << WLAN_HOOK_SYS_UP) |
             (1 << WLAN_HOOK_SYS_DOWN) |
             (1 << WLAN_HOOK_ISR) |
             (1 << WLAN_HOOK_TX) |
             (1 << WLAN_HOOK_SER),
    .fun = whnat_handle,
    .priority = WLAN_HOOK_PRI_WOE
};
```

- `whnat_driver_init()` 完成 WED/WDMA/WPDMA ring 初始化。
- `whnat_ring_init()` 调用 `whnat_hal_wed_init()`、`whnat_hal_wdma_init()`、`whnat_hal_wdma_ring_init()`、`whnat_hal_wpdma_ring_init()`，最后使能 WED 中断。

#### 3.2.3 WiFi 接口注册到 HNAT 的调用链

文件：
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/woe_main.c`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_cfg.c`
- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat.c`
- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_nf_hook.c`

调用链：

```
rt28xx_open() / MBSS up
    └── WLAN_HOOK_CALL(WLAN_HOOK_SYS_UP, pAd, NULL)
            ├── warp_proxy.c: client_handle() → client_driver_probe()
            └── whnat/woe_main.c: whnat_handle() → whnat_driver_init()
                    └── (vdev up 后)
                        cmm_cfg.c: set_hnat_register()
                            └── if (ppe_dev_register_hook != NULL)
                                ppe_dev_register_hook(wdev->if_dev);
                                    └── hnat_nf_hook.c: mtk_ppe_dev_register_hook(dev)
                                            ├── extif_set_dev(dev, 0) / ext_if_add()
                                            └── hnat_priv->wifi_hook_if[i] = dev
```

`cmm_cfg.c` 中的显式注册代码：

```c
INT set_hnat_register(RTMP_ADAPTER *pAd, RTMP_STRING *arg)
{
    ...
    if (ppe_dev_unregister_hook != NULL && ppe_dev_register_hook != NULL) {
        if (reg_en)
            ppe_dev_register_hook(wdev->if_dev);
        else
            ppe_dev_unregister_hook(wdev->if_dev);
    }
    ...
}
```

---

### 3.3 WED/WDMA/WOCPU

#### 3.3.1 WED TX/RX ring 初始化

文件：`package/mtk/drivers/warp/src/wed.c`

```c
static int wed_tx_ring_init(struct wed_entry *entry, struct wed_tx_ctrl *tx_ctrl)
{
    struct wed_tx_ring_ctrl *ring_ctrl = &tx_ctrl->ring_ctrl;
    struct warp_entry *warp = (struct warp_entry *)entry->warp;
    struct wifi_entry *wifi = &warp->wifi;
    struct wifi_hw *hw = &wifi->hw;

    ring_ctrl->ring_num = hw->tx_ring_num;
    ring_ctrl->txd_len = hw->txd_size;
    ...
    for (i = 0; i < ring_ctrl->ring_num; i++) {
        if (tx_ring_init(entry, i, ring_ctrl) < 0)
            goto err;
    }
}
```

- `wed_tx_ring_init()` 根据 WiFi 硬件能力（`hw->tx_ring_num`、`hw->txd_size`）分配 WED TX ring descriptor。
- `tx_ring_init()` 调用 `warp_tx_ring_get_hw()` 获取 WiFi CR 基址，建立 WED 与 WPDMA TX ring 的映射。
- `wed_acquire_rx_token()` 与 WARP RX token 池交互，实现 WED RX 缓冲管理。

#### 3.3.2 WDMA 结构与端口

文件：`package/mtk/drivers/warp/src/wdma.h`

```c
#define WDMA_TX_BM_RING_SIZE 4095
#define WDMA_RX_BM_RING_SIZE 512
#define WDMA_TX_RING_NUM 1
#define WDMA_RX_RING_NUM 1  /* 或 2，取决于 WED_WDMA_DUAL_RX_RING */

#define WDMA_PORT3 0x3
#define WDMA_PORT4 0x4
#define WDMA_PORT8 0x8
#define WDMA_PORT9 0x9
#define WDMA_PORT12 0xc
#define WDMA_PORT13 0xd

struct wdma_entry {
    struct platform_device *pdev;
    unsigned long base_phy_addr;
    unsigned long base_addr;
    struct wdma_res_ctrl res_ctrl;
    struct sw_conf_t *sw_conf;
    void *proc;
    void *warp;
    u8 ver;
    u32 wdma_tx_port;
    u32 wdma_rx_port;
};
```

- WDMA 是 PPE 与 WED 之间的物理 DMA 通道。
- `wdma_tx_port` / `wdma_rx_port` 决定包进出 PPE 的端口编号，需要与 HNAT 的 `NR_WDMAx_PORT` 一致。

#### 3.3.3 WOCPU 固件加载

文件：`package/mtk/drivers/warp/src/mcu/warp_fwdl.c`

```c
#define WOCPU_DATA_DEV_NODE "mediatek,wocpu_data"
#define WOCPU_BOOT_DEV_NODE "mediatek,wocpu_boot"

static int warp_fw_init(struct warp_entry *warp)
{
    const struct firmware *fw_entry;
    struct warp_fwdl_ctrl *ctrl = &warp->woif.fwdl_ctrl;
    char bin_name[100] = {0}, chip_name[7] = {0};

    snprintf(bin_name, sizeof(bin_name), "%s_WOCPU%d_RAM_CODE_release.bin",
             chip_name, warp->idx);

    if (request_firmware_direct(&fw_entry, bin_name, &pdev->dev) != 0) {
#ifdef CONFIG_WARP_WO_EMBEDDED_LOAD
        ctrl->bin_size = warp_get_wo_bin_size(warp->idx);
        ctrl->bin_mode = WO_FW_EMBEDDED;
#else
        goto err_out;
#endif
    }
    ...
}
```

- WOCPU 固件位于 `/lib/firmware/<CHIP>_WOCPU%d_RAM_CODE_release.bin`。
- `warp_fwdl_mcu_mode()` 解析固件 tailer，把各 region 下载到 EMI/ILM/DATA 区域，然后启动 MCU。
- 若固件缺失且未启用 embedded load，WED/WOCPU 初始化失败，WHNAT 无法工作。

#### 3.3.4 WOCPU 交互

文件：`package/mtk/drivers/warp/src/mcu/warp_wo.c`、`warp_woif.c`

```c
/* warp_woif.c */
static struct wo_entry wo;

void wed_wo_ops_register(struct wo_ops *ops)
{
    struct wo_ops *obj = &wo.ops;
    obj->mid_mod_schedule = ops->mid_mod_schedule;
}
EXPORT_SYMBOL(wed_wo_ops_register);

void wed_wo_init(struct wo_entry **_wo_entry)
{
    *_wo_entry = &wo;
}
```

```c
/* warp_wo.c */
static int tx_dma_cb_init(struct woif_bus *bus, ...)
{
    ...
    dma_cb->pkt = page_frag_alloc(&bus->woif_tx_page, dma_cb->pkt_size, GFP_ATOMIC|GFP_DMA32);
    ...
    txd = (struct bus_dmad *) dma_cb->alloc_va;
    ctrl = (bus->tx_ring.pkt_len << WED_CTL_SD_LEN0_SHIFT) & WED_CTL_SD_LEN0;
    ctrl |= WED_CTL_LAST_SEC0;
    WRITE_ONCE(txd->sdp0, cpu_to_le32(dma_cb->pkt_pa));
    WRITE_ONCE(txd->ctrl, cpu_to_le32(ctrl));
}
```

- `warp_woif.c` 维护一个全局 `wo_entry`，提供 `wo_ops` 注册入口。
- `warp_wo.c` 初始化 WOIF（WO CPU Interface）bus 的 TX/RX ring，用于 Host 与 WOCPU 之间的命令/响应通信。
- `fw_cmd_notify_traffic_handler()` 在 `warp_proxy.c` 中把 WiFi 侧统计命令通过 `warp_msg_send_cmd()` 发送给 WOCPU。

---

### 3.4 HNAT/PPE

#### 3.4.1 `hnat.c` 初始化

文件：`target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat.c`

```c
static int hnat_probe(struct platform_device *pdev)
{
    ...
    of_property_read_string(np, "mtketh-wan", &name);
    strncpy(hnat_priv->wan, name, IFNAMSIZ - 1);

    of_property_read_string(np, "mtketh-lan", &name);
    strncpy(hnat_priv->lan, name, IFNAMSIZ - 1);

    of_property_read_string(np, "mtketh-lan2", &name);
    strncpy(hnat_priv->lan2, name, IFNAMSIZ - 1);

    of_property_read_string(np, "mtketh-ppd", &name);
    strncpy(hnat_priv->ppd, name, IFNAMSIZ - 1);

    of_property_read_u32_index(np, "mtketh-max-gmac", 0, &val);
    hnat_priv->gmac_num = val;

    of_property_read_u32_index(np, "mtketh-ppe-num", 0, &val);
    hnat_priv->ppe_num = val;

    hnat_priv->ppe_base[0] = hnat_priv->fe_base + 0x2200;
    if (CFG_PPE_NUM > 1)
        hnat_priv->ppe_base[1] = hnat_priv->fe_base + 0x2600;
    if (CFG_PPE_NUM > 2)
        hnat_priv->ppe_base[2] = hnat_priv->fe_base + 0x2e00;

    /* ext-devices */
    prop = of_find_property(np, "ext-devices", NULL);
    for (name = of_prop_next_string(prop, NULL); name;
         name = of_prop_next_string(prop, name), index++) {
        ext_entry = kzalloc(sizeof(*ext_entry), GFP_KERNEL);
        strncpy(ext_entry->name, name, IFNAMSIZ - 1);
        ext_if_add(ext_entry);
    }

    /* ext-devices-prefix */
    prop = of_find_property(np, "ext-devices-prefix", NULL);
    for (name = of_prop_next_string(prop, NULL); name;
         name = of_prop_next_string(prop, name), index++) {
        if (index < MAX_EXT_PREFIX_NUM)
            hnat_priv->ext_if_prefix[index] = name;
    }
    ...
}
```

```c
int hnat_enable_hook(void)
{
    if (hnat_priv->data->whnat) {
        ra_sw_nat_hook_rx = mtk_sw_nat_hook_rx;
        ra_sw_nat_hook_tx = mtk_sw_nat_hook_tx;
        ppe_dev_register_hook = mtk_ppe_dev_register_hook;
        ppe_dev_unregister_hook = mtk_ppe_dev_unregister_hook;
        ra_sw_nat_clear_bind_entries = foe_clear_all_bind_entries;
        hnat_get_wdma_tx_port = mtk_get_wdma_tx_port;
        hnat_get_wdma_rx_port = mtk_get_wdma_rx_port;
        hnat_set_wdma_pse_port_state = mtk_set_wdma_pse_port_state;
    }
    ...
}
```

- `hnat_probe()` 从 DTS 读取 WAN/LAN/PPD 名、GMAC 数、PPE 数、外部设备列表。
- `hnat_enable_hook()` 把 WHNAT 需要的函数指针导出给 WARP/WHNAT 模块使用。

#### 3.4.2 `hnat_nf_hook.c`：接口注册与 `wifi_hook_if[]`

文件：`target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_nf_hook.c`

```c
void mtk_ppe_dev_register_hook(struct net_device *dev)
{
    int i, number = 0;
    struct extdev_entry *ext_entry;

    if (!hnat_priv->guest_en) {
        if (!strcmp(dev->name, "ra1") || !strcmp(dev->name, "rax1"))
            return;
    }

    for (i = 1; i < MAX_IF_NUM; i++) {
        if (hnat_priv->wifi_hook_if[i] == dev) {
            pr_info("%s : %s has been registered in wifi_hook_if table[%d]\n",
                    __func__, dev->name, i);
            return;
        }
    }

    for (i = 1; i < MAX_IF_NUM; i++) {
        if (!hnat_priv->wifi_hook_if[i]) {
            if (find_extif_from_devname(dev->name)) {
                extif_set_dev(dev, 0);
                goto add_wifi_hook_if;
            }

            number = get_ext_device_number();
            if (number >= MAX_EXT_DEVS) {
                pr_info("%s : extdev array is full. %s is not registered\n",
                        __func__, dev->name);
                return;
            }

            ext_entry = kzalloc(sizeof(*ext_entry), GFP_KERNEL);
            strncpy(ext_entry->name, dev->name, IFNAMSIZ - 1);
            dev_hold(dev);
            ext_entry->dev = dev;
            ext_if_add(ext_entry);

add_wifi_hook_if:
            dev_hold(dev);
            hnat_priv->wifi_hook_if[i] = dev;
            break;
        }
    }
    pr_info("%s : ineterface %s register (%d)\n", __func__, dev->name, i);
}
```

- `wifi_hook_if[]` 保存已注册的 WiFi 接口（如 `ra0`、`rai0`、`rax0`）。
- 若接口名已在 DTS `ext-devices` 中，直接绑定 `ext_if[]`；否则按 `ext-devices-prefix` 前缀匹配动态添加。
- `guest_en` 为 false 时，`ra1` / `rax1` 等 guest VIF 不会被注册。

#### 3.4.3 PPE entry 绑定与 `hnat_winfo`

文件：`target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_nf_hook.c`

```c
int mtk_sw_nat_hook_tx(struct sk_buff *skb, int gmac_no)
{
    struct foe_entry *hw_entry, entry;

    if (skb_hnat_alg(skb) ||
        !is_magic_tag_valid(skb) || !IS_SPACE_AVAILABLE_HEAD(skb))
        return NF_ACCEPT;

    if ((gmac_no != NR_WDMA0_PORT) && (gmac_no != NR_WDMA1_PORT) &&
        (gmac_no != NR_WDMA2_PORT) && (gmac_no != NR_WHNAT_WDMA_PORT))
        return NF_ACCEPT;

    hw_entry = &hnat_priv->foe_table_cpu[skb_hnat_ppe(skb)][skb_hnat_entry(skb)];
    memcpy(&entry, hw_entry, sizeof(entry));
    if (entry.bfib1.state == BIND)
        return NF_ACCEPT;

    if (skb_hnat_reason(skb) != HIT_UNBIND_RATE_REACH)
        return NF_ACCEPT;

    if (!is_hnat_pre_filled(&entry))
        return NF_ACCEPT;

    /* 写入二层信息 */
    switch ((int)entry.bfib1.pkt_type) {
    case IPV4_HNAPT:
    case IPV4_HNAT:
        entry.ipv4_hnapt.smac_hi = swab32(*((u32 *)eth->h_source));
        entry.ipv4_hnapt.smac_lo = swab16(*((u16 *)&eth->h_source[4]));
        break;
    ...
    }

    /* 写入 hnat_winfo */
    if (IS_IPV4_GRP(&entry)) {
        entry.ipv4_hnapt.winfo.wcid = skb_hnat_wc_id(skb);
        entry.ipv4_hnapt.winfo.bssid = skb_hnat_bss_id(skb);
        entry.ipv4_hnapt.winfo_pao.tid = skb_hnat_tid(skb);
        entry.ipv4_hnapt.winfo_pao.is_fixedrate = ...;
        ...
    }

    /* 写回 FOE，置为 BIND */
    memcpy(...);
}
```

- `mtk_sw_nat_hook_tx()` 是 WARP/WHNAT 在 WiFi TX 路径调用的回调。
- 只有 `gmac_no` 为 WDMA 端口时才处理，确保只处理 offload 路径。
- 表项需要处于 `HIT_UNBIND_RATE_REACH` 且已 `PRE_FILLED`。
- 最终把 `wcid`、`bssid`、`ringidx`、PAO（Per-AC Options）等元数据写入 FOE，表项转为 `BIND`。

#### 3.4.4 PPE 表项结构（HNAT V3）

文件：`target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat.h`

```c
#if defined(CONFIG_MEDIATEK_NETSYS_V3)
struct hnat_winfo {
    u32 wcid : 16;   /* WiFi wtable Idx */
    u32 bssid : 8;   /* WiFi Bssidx */
    u32 resv : 8;
} __packed;

struct hnat_winfo_pao {
    u32 usr_info : 16;
    u32 tid : 4;
    u32 is_fixedrate : 1;
    u32 is_prior : 1;
    u32 is_sp : 1;
    u32 hf : 1;
    u32 amsdu : 1;
    u32 resv : 7;
} __packed;
#endif
```

- `wcid`：无线客户端在 WiFi WTBL 中的索引，决定包发给哪个 STA。
- `bssid`：BSS 索引，决定从哪个 VAP（`ra0`/`rai0`/`rax0`）发出。
- `tid` / `is_fixedrate` / `amsdu` 等：WiFi TX descriptor 的 QoS/聚合选项。

---

### 3.5 DSA/Switch/GMAC/QDMA

#### 3.5.1 MT7988 内置 switch 与 DSA

文件：
- `target/linux/mediatek/files-6.6/arch/arm64/boot/dts/mediatek/mt7988a.dtsi`
- `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v1.dts`

```dts
switch: switch@15020000 {
    compatible = "mediatek,mt7988-switch";
    reg = <0 0x15020000 0 0x8000>;
    ...
    ports {
        gsw_port0: port@0 { reg = <0>; label = "lan0"; phy-mode = "internal"; phy-handle = <&gsw_phy0>; };
        gsw_port1: port@1 { reg = <1>; label = "lan1"; phy-handle = <&gsw_phy1>; };
        gsw_port2: port@2 { reg = <2>; label = "lan2"; phy-handle = <&gsw_phy2>; };
        gsw_port3: port@3 { reg = <3>; label = "lan3"; phy-handle = <&gsw_phy3>; };

        port@6 {
            reg = <6>;
            ethernet = <&gmac0>;
            fixed-link { speed = <10000>; full-duplex; pause; };
        };
    };
};
```

TL-7DR7230 v2 重命名：

```dts
&gsw_port0 { label = "lan4"; };
&gsw_port1 { label = "lan3"; };
&gsw_port2 { label = "lan2"; };
&gsw_port3 { label = "lan1"; };
```

- `gmac0` 作为 DSA master，通过 10G fixed-link 接 switch CPU port（port@6）。
- DSA 框架把 `lan1`~`lan4` 作为 slave net_device 暴露给用户态。

#### 3.5.2 WAN 路径：gmac1 + 内置 2.5G PHY

```dts
&gmac1 {
    phy-mode = "internal";
    phy-connection-type = "internal";
    phy = <&int_2p5g_phy>;
    nvmem-cells = <&macaddr_factory_1e001c 1>;
    nvmem-cell-names = "mac-address";
    openwrt,netdev-name = "wan";
    status = "okay";
};
```

- WAN 口不经过 DSA switch，而是 `gmac1` 直连内置 2.5G PHY。
- `openwrt,netdev-name = "wan"` 决定 net_device 名为 `wan`，必须与 HNAT DTS 中 `mtketh-wan = "wan"` 一致。

#### 3.5.3 GMAC 与 HNAT 的转发关系

文件：`target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat.c`

```c
set_gmac_ppe_fwd(NR_GMAC1_PORT, 1);
set_gmac_ppe_fwd(NR_GMAC2_PORT, 1);
set_gmac_ppe_fwd(NR_GMAC3_PORT, 1);
```

- GMAC 收到包后，根据 `GDMAx_FWD_CFG` 强制转发到 PPE。
- 从 PPE 出来的包，根据 FOE `info_blk2.dp` 选择目的 GMAC/WDMA/QDMA 端口。

#### 3.5.4 QDMA / PDMA 的 fallback 角色

- **QDMA**：CPU 发包路径的队列调度。当 PPE 未命中、需要协议栈处理、或包被强制上 CPU 时使用。
- **PDMA**：CPU 收包路径。`whnat_hal_pdma_mask_set()` 会把 WiFi 中断 mask 写入 WED，控制哪些中断由 CPU 处理、哪些由 WOCPU/WED 直接处理。
- `mtketh-ppd`（Per-Packet Dispatch）用于把 PPE 处理后的包重定向到外部设备或 CPU；`g_ppdev` 在 `NETDEV_REGISTER` 事件中设置，错误时会出现 `g_ppdev or ppd_dev is NULL`。

---

## 4. 关键耦合点

### 4.1 WiFi 接口名 → HNAT `ext_if` 映射

链路：

```
l1profile.dat
    └── l1dat_parser.lua
            └── mtwifi.sh
                    └── netifd 创建 ra0/rai0/rax0...
                            └── mt_wifi7 在 SYS_UP 时
                                    └── ppe_dev_register_hook()
                                            └── wifi_hook_if[] / ext_if[]
```

文件：
- `package/mtk/drivers/wifi-profile/files/mt7992/l1profile.dat`
- `package/mtk/applications/mtwifi-cfg/files/l1util/l1dat_parser.lua`
- `package/mtk/applications/mtwifi-cfg/files/netifd/mtwifi.sh`

`l1profile.dat` 示例：

```ini
INDEX0_main_ifname=ra0;rai0
INDEX0_ext_ifname=ra;rai
INDEX0_wds_ifname=wds;wdsi
INDEX0_apcli_ifname=apcli;apclii
INDEX0_mesh_ifname=mesh;meshi
```

`mtwifi.sh` 关键逻辑：

```sh
MTWIFI_AP_IF_PREFIX="$(l1util get $dev ext_ifname)"
MTWIFI_APCLI_IF_PREFIX="$(l1util get $dev apcli_ifname)"

mtwifi_vif_ap_set_data() {
    if [ ! $AP_IDX -gt $MTWIFI_MAX_AP_IDX ]; then
        ifname="${MTWIFI_AP_IF_PREFIX}${AP_IDX}"
        AP_IDX=$((AP_IDX+1))
    fi
    json_add_string "$MTWIFI_CFG_IFNAME_KEY" "$ifname"
}
```

- `l1dat_parser.lua` 解析 `l1profile.dat`，`l1util get $dev ext_ifname` 返回 `ra;rai`。
- `mtwifi.sh` 按 AP 索引生成 `ra0`、`ra1`、...、`rai0`、`rai1`、... 等 VIF 名。
- 这些名字必须被 HNAT 识别：要么在 DTS `ext-devices` 中静态列出，要么匹配 `ext-devices-prefix`。
- 当前 `9991-dsa-hnat.patch` 默认 `ext-devices-prefix = "usb","wwan","rmnet","eth3","eth4","phy"`，**未包含 `ra`/`rai`/`rax`**，因此 WiFi 接口实际依赖 WHNAT 通过 `ppe_dev_register_hook()` 动态注册。

### 4.2 `wifi_hook_if[]` 注册时机

- `hnat_enable_hook()` 在 HNAT 初始化时把 `ppe_dev_register_hook` 赋值为 `mtk_ppe_dev_register_hook`。
- `mt_wifi7` 在 `WLAN_HOOK_SYS_UP` 后，由 `cmm_cfg.c` 的 `set_hnat_register()` 调用 `ppe_dev_register_hook(wdev->if_dev)`。
- 若 HNAT 模块尚未加载或 `hnat_enable_hook()` 未执行，`ppe_dev_register_hook` 为 NULL，接口不会注册。
- 若 `whnat_en` 未开启（profile 中 `WHNAT=0`），WARP 代理直接返回，不会触发后续注册。

### 4.3 WED TX/RX ring 与 PPE entry 配合

- WED TX ring 保存指向 WPDMA TX descriptor 的 shadow descriptor。
- 当 PPE 命中 BIND 且 `dp = NR_WDMAx_PORT` 时，包直接到达 WDMA，WDMA 把包交给 WED。
- WED 根据 FOE 中的 `winfo`（`wcid`、`bssid`、`ringidx`）选择正确的 WPDMA TX ring，并把元数据写入 WiFi TX descriptor。
- 反向：WiFi RX 包经 WPDMA RX ring 到 WED，WED 提取/生成 `hnat_winfo` 后送 WDMA 注入 PPE。

### 4.4 WOCPU 固件加载与交互

- WED 卸载需要 WOCPU 固件配合，固件路径为 `/lib/firmware/<CHIP>_WOCPU0_RAM_CODE_release.bin`。
- `warp_fwdl.c` 的 `warp_fw_init()` 加载固件，`warp_fwdl_mcu_mode()` 解析 tailer 并下载到 EMI/ILM/DATA region。
- `warp_wo.c` 初始化 Host ↔ WOCPU 的 command ring；`warp_proxy.c` 通过 `fw_cmd_notify_traffic_handler()` 向 WOCPU 发送统计/控制命令。
- 若固件缺失或加载失败，`WED` 无法初始化，`WHNAT` 不会工作，WiFi 流量完全走 CPU 路径。

### 4.5 `turboacc` 开关影响

文件：`package/mtk/applications/luci-app-turboacc-mtk/root/etc/init.d/turboacc`

```sh
start_service() {
    config_load "turboacc"
    config_get fastpath "config" "fastpath"

    echo 0 > /sys/kernel/debug/hnat/hook_toggle
    echo 1 > /sys/kernel/debug/hnat/hook_toggle

    if [ "$fastpath" != "mediatek_hnat" ] && lsmod | grep -q "mtkhnat"; then
        echo "0" > "/sys/kernel/debug/hnat/hook_toggle" 2>"/dev/null"
    fi

    case "$fastpath" in
    "mediatek_hnat")
        config_get_bool "fastpath_mh_eth_hnat" "config" "fastpath_mh_eth_hnat" "1"
        echo "$fastpath_mh_eth_hnat" > "$hnat_path/hook_toggle"

        if [ "$fastpath_mh_eth_hnat" -eq "1" ]; then
            config_get_bool "fastpath_mh_eth_hnat_v6" "config" "fastpath_mh_eth_hnat_v6" "1"
            echo "8 $fastpath_mh_eth_hnat_v6" > "$hnat_path/hnat_setting"

            config_get "fastpath_mh_eth_hnat_bind_rate" "config" "fastpath_mh_eth_hnat_bind_rate" "30"
            echo "7 $fastpath_mh_eth_hnat_bind_rate" > "$hnat_path/hnat_setting"
        fi
        ;;
    esac

    config_get "fullcone" "config" "fullcone" "2"
    echo "$fullcone" > /proc/sys/net/netfilter/nf_conntrack_nat_mode
}
```

影响点：

| 开关/参数 | 作用 | 风险 |
|-----------|------|------|
| `/sys/kernel/debug/hnat/hook_toggle` | HNAT netfilter hook 总开关。`0` 关闭所有硬件加速；`1` 开启。 | 随意关闭会导致所有流量 fallback 到 CPU，CPU 占用飙升。 |
| `hnat_setting` type 8 | IPv6 HNAT 使能。`echo 8 1 > hnat_setting` 开启 IPv6 offload。 | 关闭后 IPv6 流量全走 CPU；部分 IPv6 特殊封装可能本身不支持硬件 offload。 |
| `hnat_setting` type 7 | PPE BIND 速率阈值（pps），默认 30。 | 阈值过高会导致低带宽流无法绑定；过低会频繁触发绑定/解绑，增加抖动。 |
| `/proc/sys/net/netfilter/nf_conntrack_nat_mode` | Full cone NAT 模式。`2` 为 Boardcom fullcone 风格。 | 与 HNAT conntrack 状态强相关，修改后需重启防火墙；与某些游戏/VoIP/P2P 兼容性有关。 |

**为何不能随意改动 `luci-app-turboacc-mtk`**：

1. `start_service()` 一上来就 `echo 0 > hook_toggle && echo 1 > hook_toggle`，在切换 fastpath 时会短暂关闭 HNAT，网络可能出现抖动。
2. 当 `fastpath` 不是 `mediatek_hnat` 时，脚本会强制关闭 `hook_toggle`，导致 MTK HNAT 完全失效。
3. `fastpath_mh_eth_hnat_ap` 分支会粗暴修改 `network.wan`、`network.wwan`、`network.wan6`，并修改 `network.@device[0].ports` 和 `network.lan.ipaddr`，容易引起网络拓扑混乱。
4. `stop_service()` 会把 `ra0`、`rai0` down 掉并关闭 HNAT，这会导致 WiFi 中断。
5. 该脚本还会写入 `/etc/wgetrc` 的 `prefer-family = IPv4`、调整 `min_free_kbytes`、`drop_caches`，这些副作用与 HNAT 数据路径无直接关系，但会影响系统行为。

---

## 5. 调试与验证

### 5.1 debugfs 节点清单

挂载路径：`/sys/kernel/debug/hnat/`

| 节点 | 功能 |
|------|------|
| `all_entry` | 显示所有 PPE 表项概览与计数 |
| `hnat_entry` | 显示/操作指定状态表项；`echo 2 <idx>` 查看，`echo 3 <idx>` 删除，`echo 3 -1` 删除全部 |
| `hnat_stats` | 各 PPE BIND/UNBIND/INVALID 数量 |
| `cpu_reason` | CPU reason 计数；`echo 0 7 > cpu_reason` 打开详细跟踪 |
| `hnat_setting` | 读写寄存器/参数：bind rate、IPv6 开关、TCP/UDP lifetime 等 |
| `hook_toggle` | HNAT 总开关；`echo 0/1 > hook_toggle` |
| `mape_toggle` | MAP-E / DS-Lite 切换 |
| `qos_toggle` | HQOS 开关 |
| `whnat_interface` | 查看/注册 WiFi 接口到 HNAT |
| `external_interface` | 外部设备接口管理 |
| `hnat_ppd_if` | PPD 接口配置 |

### 5.2 proc 节点与 dmesg

```bash
# 查看 HNAT 统计
cat /proc/mtkhnat/mib 2>/dev/null

# 查看 WHNAT/WARP 相关 proc
cat /proc/whnat_ctrl/* 2>/dev/null

# 实时跟踪 HNAT CPU reason
echo 0 7 > /sys/kernel/debug/hnat/cpu_reason
dmesg -w

# 查看 WARP/WED 加载日志
dmesg | grep -iE "warp|wed|wdma|whnat|wo_cpu|wocpu"
```

### 5.3 常用排查命令

```bash
# 1. 确认 HNAT 模块加载
lsmod | grep mtkhnat

# 2. 确认 HNAT hook 已开启
cat /sys/kernel/debug/hnat/hook_toggle

# 3. 查看 WiFi 接口是否注册到 HNAT
cat /sys/kernel/debug/hnat/whnat_interface
cat /sys/kernel/debug/hnat/external_interface

# 4. 查看 PPE 表项
cat /sys/kernel/debug/hnat/hnat_entry | grep BIND

# 5. 查看统计
cat /sys/kernel/debug/hnat/hnat_stats

# 6. 查看接口名与 HNAT 预期是否一致
uci show network
ip link show

# 7. 查看 WOCPU 固件是否存在
ls -l /lib/firmware/*WOCPU*.bin

# 8. 查看 WHNAT 是否启用
grep -r "WHNAT" /etc/wireless/mediatek/*.dat

# 9. 查看当前 fullcone 模式
cat /proc/sys/net/netfilter/nf_conntrack_nat_mode

# 10. 查看 turboacc 配置
uci show turboacc
```

### 5.4 判断是否生效

1. `cat hnat_entry` 能看到 `state=BIND` 且五元组正确。
2. 高速转发时 CPU 占用显著低于纯软件转发。
3. `cat cpu_reason` 无大量 `FOE Un-hit` / `Hit unbind`。
4. `hnat_entry` 中 `bytes=...|packets=...` 在增长。

---

## 6. 风险与变更清单

| 风险点 | 影响 | 建议 |
|--------|------|------|
| 修改 `luci-app-turboacc-mtk` 默认 fastpath | 可能关闭 HNAT 或切换为 fast_classifier/shortcut_fe，导致 CPU 占用高、WiFi 吞吐下降 | 除非明确需要其他 fastpath，否则保持 `mediatek_hnat` |
| 修改 `hnat_setting` bind rate | 过低导致频繁绑定/解绑；过高导致低带宽流不绑定 | 默认 30 pps 通常足够，变更前需测试 |
| 关闭 IPv6 HNAT | IPv6 流量全走 CPU | 如环境以 IPv4 为主可关闭，否则保持开启 |
| 修改 `nf_conntrack_nat_mode` | 影响 fullcone 行为，可能与 HNAT conntrack 状态冲突 | 修改后重启防火墙并验证连接性 |
| 修改 `l1profile.dat` / `mtwifi.sh` 接口名 | 若新名字不在 `ext-devices`/`ext-devices-prefix` 中，HNAT 不会注册该接口 | 同步更新 DTS 或 HNAT debugfs 动态注册 |
| 修改 `02_network` 网口命名 | `mtketh-wan`、`mtketh-lan` 与实际 netdev 名不一致会导致 PPE 无法绑定 | 同步更新 HNAT DTS 节点 |
| 升级 WOCPU 固件 | 版本不匹配可能导致 WED 初始化失败或 TX/RX 异常 | 保留原固件备份，升级后验证 `dmesg` |
| 修改 WED/WDMA ring size | 内存/性能权衡，过大浪费内存，过小丢包 | 参考 MTK 推荐值，变更后跑 iperf3 验证 |
| 关闭 `whnat_en` | WiFi 不走 HNAT，AP 模式下高吞吐 CPU 占用极高 | 除非调试需要，否则保持开启 |
| 桥接/PPPoE/VLAN 配置变更 | PPE 表项缓存旧封装，会导致流量中断 | 变更后执行 `echo 3 -1 > /sys/kernel/debug/hnat/hnat_entry` 清除表项 |

---

## 7. 待进一步研究

1. **WED 中断与 WOCPU 的精确分工**：WED 中断哪些由 Host CPU 处理、哪些由 WOCPU 直接响应，以及 SER（State Error Recovery）时如何同步。
2. **WPDMA ring 与 WED ring 的 descriptor 映射细节**：特别是 multi-BSS / MLO 场景下 `ringidx` 如何选择。
3. **`hnat_winfo_pao` 各字段的实际生效条件**：`is_fixedrate`、`is_prior`、`amsdu` 等在 WED 中如何影响 TX descriptor。
4. **PPD 路径在 DSA 场景下的完整流程**：`g_ppdev` 的选择逻辑，以及 `mtketh-ppd` 未显式配置时的默认行为。
5. **MT7988 三个 PPE 的负载均衡/分流策略**：`mtketh-ppe-num = <3>` 时，流如何 hash 到不同 PPE。
6. **IPv6 HNAT 在 AP 模式下的具体限制**：哪些 IPv6 封装/扩展头会导致 fallback 到 CPU。
7. **`luci-app-turboacc-mtk` 中 `fastpath_mh_eth_hnat_ap` 的用途与风险**：该分支会修改 WAN/LAN bridge 拓扑，需进一步确认其设计意图。
8. **MLO（Multi-Link Operation）与 HNAT 的兼容性**：MLO 接口名是否会被 HNAT 正确识别为 `ext_if`。

---

## 8. 参考文件

- `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/rt_main_dev.c`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/rt_txrx_hook.c`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/warp_proxy/warp_proxy.c`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in/whnat/woe_main.c`
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_cfg.c`
- `package/mtk/drivers/warp/src/wed.c`
- `package/mtk/drivers/warp/src/wdma.h`
- `package/mtk/drivers/warp/src/mcu/warp_fwdl.c`
- `package/mtk/drivers/warp/src/mcu/warp_wo.c`
- `package/mtk/drivers/warp/src/mcu/warp_woif.c`
- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat.c`
- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat.h`
- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_nf_hook.c`
- `target/linux/mediatek/files-6.6/drivers/net/ethernet/mediatek/mtk_hnat/hnat_debugfs.c`
- `package/mtk/applications/mtwifi-cfg/files/l1util/l1dat_parser.lua`
- `package/mtk/applications/mtwifi-cfg/files/netifd/mtwifi.sh`
- `package/mtk/drivers/wifi-profile/files/mt7992/l1profile.dat`
- `package/mtk/applications/luci-app-turboacc-mtk/root/etc/init.d/turboacc`
- `target/linux/mediatek/patches-6.6/9991-dsa-hnat.patch`
- `target/linux/mediatek/dts/mt7988d-tplink-tl-7dr7230-v1.dts`
