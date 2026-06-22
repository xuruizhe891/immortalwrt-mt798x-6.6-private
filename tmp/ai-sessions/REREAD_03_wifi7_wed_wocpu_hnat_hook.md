# REREAD_03：WiFi7 闭源栈 WED / WOCPU / HNAT hook 精读笔记（v8.1 调试储备）

- 分支：`tmp/v8.1-work`
- HEAD：`0ec9a2e7`
- 报告：`docs/05-research/MTK_Wifi7_Closed_Stack_Research.md`（共 1754 行）
- 已读区间：第 8 节 行 376–575、第 9 节 行 576–695、第 10 节 行 696–885、第 11.2 节 行 912–1196、第 11.3 节 行 1196–1383、第 11.4 节 行 1384–1593、第 11.6 节 行 1650–1725、勘误段 行 1740–1754
- 已对照：CODE_REVIEW 第 7.5 节（WED DTS + mtk_wed.ko 双源）、REREAD_01（接口名/调试手册）、REREAD_02（HNAT debugfs + 状态机）。本文只补**这三份没写或写得粗的细节**，不复读。

---

## 1. WED 数据路径全链路 hop 表

记 wifi rx→eth tx 的“硬件加速直通”链（CPU 不参与转发，仅参与首包 BIND）。

| Hop | 模块/函数 | 关键动作 | 主要 proc / debugfs |
|---|---|---|---|
| H1 | WiFi MAC → WFDMA RX | 硬件帧 → WFDMA RX ring | `iwpriv ra0 show wfdma_dump` |
| H2 | WED RX DMA → RX BM | `warp_rx_bm.c`：拿 token → 找 buffer | `echo 15 > /proc/warp_ctrl/warp0/wed`（RXBM） |
| H3 | WOCPU（RRO/Reorder） | `WED_HW_CAP_RX_WOCPU` 置位，RX 由 WOCPU 处理 | `dmesg | grep -E 'warp|wocpu'` |
| H4 | `wifi_rx_tuple_add()` 打 HNAT magic | 给 skb 写 `FOE_MAGIC_WED{0,1,2}` / `FOE_ENTRY_NUM` / `FOE_AI` | — |
| H5 | `mtk_sw_nat_hook_rx()` | `FROM_WED(skb)` 通过后把 `iface` 翻译成 `NR_WDMA{0,1,2}_PORT` 写入 `sport` | `/proc/mtkhnat/mib`（命中/未命中） |
| H6 | PPE 查表 | `HIT_UNBIND_RATE_REACH` 命中阈值，启动学习 | `/proc/mtkhnat/foe_dump` |
| H7 | 首包返回协议栈 → `mtk_sw_nat_hook_tx()` | 写 `dp` / `winfo` / `BIND` 并清 `UDF_HNAT_PRE_FILLED` | `echo 1 > /proc/mtkhnat/hook_toggle` 旁路 |
| H8 | 后续包 WED→WDMA→GMAC 直通 | PPE entry 命中，CPU 完全不参与 | `echo 0 > /proc/whnat_ctrl/whnat0/wed`（TX ring 基本信息） |
| H9 | TX done | WED 用 token id 回收 buffer；token 耗尽 → 表现“ping 通吞吐低” | `echo 8 > /proc/warp_ctrl/warp0/wed`（free token） |

> 与 REREAD_02 的差异：REREAD_02 写的是 **HNAT 内部状态机（UNBIND→BIND）**，本表给的是 **wifi 帧从硬件 ring 到 PPE 表项的物理 hop 链**，两者正交、互补。

---

## 2. WED proc 节点字段表

WHNAT 与 WARP 各自挂一套 proc。报告 第 8.5 节 给 `whnat_ctrl`，第 11.3 节 给 `warp_ctrl`；当前生效路径是 **`/proc/warp_ctrl/warp*/`**（旧 `whnat/` 插件 Makefile 已注释，第 11.3 节 第 2.4 节）。

| 路径 | 子节点 | 命令 / 字段 | 用途 |
|---|---|---|---|
| `/proc/warp_ctrl/warp{0,1,2}/` | `wed` | `echo 0` TX_RING_BASIC / `1` TX_BUF_BASIC / `2 [tkid]` TX_BUF_INFO / `3 [ring] [idx]` TX_RING_CELL / `4 [ring] [idx]` TX_RING_RAW / `5` DBG_INFO / `6` TX_DYN_FREE / `7` TX_DYN_ALLOC / `8` TX_FREE_CNT / `14` TXBM 统计 / `15` RXBM 统计 / `18` SER 错误+reset 计数 | 主体调试入口 |
| 同上 | `wdma` | （直读） | WDMA ring 状态 |
| 同上 | `ctrl` | `echo 0 1` HW_TX_EN=1 / `0 0`=0 / `1 1` CR_MIRROR_EN=1（第 11.3 节 第 2.5 节：CR_MIRROR case **未实现** handler，写了不生效） | 全局开关 |
| 同上 | `cr` | `echo [0:WED|1:WDMA|2:WIFI] [0:R|1:W] [ADDR] {VAL}` | 直读写 CR（**误写可 panic**） |
| 同上 | `stat` | `0` OFF / `1` ERR / `2` INF / `10` 触发 SER / `11` dump WED SER 计数 | 日志/SER 触发 |
| 同上 | `tx`、`rx`、`tracer` | — | 顶层统计 / CPU tracer |

token / pkt / ring 关键字段（第 11.3 节 第 2.2 节）：
- `tkn_grp_sz = 0x80`（128/组，固定）
- `token_num = hw->tx_token_nums − hw->sw_tx_token_nums`
- `ring_len = 65536`（描述符环深度固定）
- `pkt_num = hw->tx_buf_nums`（实际预分配 buffer，须 ≤ ring_len）
- `pkt_size = hw->tx_pkt_size`
- TX 描述符 `warp_bm_txdmad`：`sdp0`（DMA 低 32 位）+ `token`（token_id 移位 + sdp0 高 4 位用于 64bit 地址）

判故口诀：**ping 通吞吐低 → 看 token/budget（节点 8）；高并发 panic → 看 dynamic BM + ring 溢出 + `g_ppdev`；RX 丢包 → 看 RXBM（节点 15）**。

---

## 3. WOCPU 固件加载机制与决策树

两条文件来源并存，但**当前驱动只走 hwifi 一条路径**：

| 来源 | 文件名样式 | 是否被本仓驱动请求 |
|---|---|---|
| MTK hwifi（`package/mtk/drivers/warp/src/bin/`） | `7988_WOCPU{0,1,2}_RAM_CODE_release.bin` | ✅ `warp_fw_init()` 实际请求 |
| linux-firmware（外部 upstream） | `mt7988_wo_*.bin` | ❌ **从不请求**（详见 第 9.5 节 四点不兼容） |

决策树（第 9.2 节 `warp_fw_init()`）：

```
if (wed.ver == 2 && wed.sub_ver == 0):
    bin = "<chip_name>_WOCPU<idx>_RAM_CODE_release.bin"   // 例如 mt7988_WOCPU0_...
else:                                                     // MT7988 走这支（v3）
    bin = "<chip去前2字符>_WOCPU<idx>_RAM_CODE_release.bin" // → "7988_WOCPU0_RAM_CODE_release.bin"

request_firmware_direct(&fw, bin, &pdev->dev):
    OK   → warp_fwdl_mcu_mode() 解析 tailer → 按 region 拷 EMI/ILM/DLM → 写 start addr → 释放 reset → 轮询 WED_DUMMY_CR_FWDL == 0
    FAIL ↘
         if CONFIG_WARP_WO_EMBEDDED_LOAD: fallback 到 build-time 内嵌的 WO*_firmware.h
         else:                          goto err_out（直接失败，无重试）
```

调用栈（自上而下）：
```
warp probe (mtk_warp.ko)
  → warp_register_client()
    → warp_ring_init()
      → warp_fw_init()
        → warp_fwdl_mcu_mode()
          → request_firmware_direct("7988_WOCPU<idx>_RAM_CODE_release.bin", dev)
          → 解析 FW_V3_COMMON_TAILER + N×FW_V3_REGION_TAILER
          → 按 region.target_address 拷贝到 of_reserved_mem (`mediatek,wocpu{0,1,2}_emi/ilm` + `wocpu_dlm`)
          → warp_fwdl_write_start_address()
          → warp_fwdl_reset(ctrl, 1, wed_idx)
          → warp_fwdl_ready_check_mcu_mode()  // 轮询 WED_DUMMY_CR_FWDL
```

不兼容点（第 9.5 节）：
1. **tailer 格式**：v3 有 common+region tailer，linux-firmware 无；
2. **start address 约定**：与 SDK 镜像内 reset 向量绑定；
3. **请求文件名**：驱动写死 `7988_WOCPU*_RAM_CODE_release.bin`，linux-firmware 是 `mt7988_wo_*.bin`；
4. **region 布局/解压格式**：feature set 不一致，重命名也跑不起来。

> 与 CODE_REVIEW 第 7.5 节 的差异：第 7.5 节 强调的是 **DTS 中 `mediatek,wocpu*_emi/ilm` 节点与两套 `mtk_wed.ko` 共存**；本节补 **`request_firmware_direct` 调用栈 + fallback 决策树 + 不兼容四点**。

---

## 4. HNAT ↔ WHNAT hook 接口约定

### 4.1 函数指针挂载点（hnat.c:33–51 声明 + EXPORT_SYMBOL；hnat.c:651–676 赋值）

| 全局指针 | 签名 | 由谁赋值 | 由谁调用 |
|---|---|---|---|
| `ra_sw_nat_hook_rx` | `int (*)(struct sk_buff *)` | `hnat_enable_hook()` → `mtk_sw_nat_hook_rx`（V2/V3） | mtk_eth_soc rx path / WED RX 注入点 |
| `ra_sw_nat_hook_tx` | `int (*)(struct sk_buff *, int gmac_no)` | → `mtk_sw_nat_hook_tx` | `wifi_tx_tuple_add()`（`warp_platform/warp_mtk.c:133`） |
| `ppe_dev_register_hook` | `void (*)(struct net_device *)` | → `mtk_ppe_dev_register_hook` | WiFi 接口 up（如 `RT_MOD_HNAT_REG()`） |
| `ppe_dev_unregister_hook` | 同上签名 | → `mtk_ppe_dev_unregister_hook` | 接口 down |
| `ra_sw_nat_clear_bind_entries` | `void (*)(void)` | → `foe_clear_all_bind_entries` | SER / 错误恢复 |
| `hnat_get_wdma_tx_port` / `_rx_port` | `int (*)(u32 wdma_idx)` | → `mtk_get_wdma_{tx,rx}_port` | WARP 平台层取 PSE 端口号 |
| `hnat_set_wdma_pse_port_state` | `int (*)(u32 wdma_idx, bool up)` | → `mtk_set_wdma_pse_port_state` | WARP up/down WDMA 时 |

### 4.2 IS_WHNAT 循环依赖

```
#define IS_WHNAT(dev) (hnat_priv->data->whnat &&
                       get_wifi_hook_if_index_from_dev(dev) != 0)
```
`get_wifi_hook_if_index_from_dev()` 只看 `wifi_hook_if[]`；该表由 `ppe_dev_register_hook()` 填。**未注册前 `IS_WHNAT()==false`** → `skb_to_hnat_info()` 把 entry 直接置 BIND（不走预填充分支）→ 之后 `wifi_tx_tuple_add()` 即使再调 `ra_sw_nat_hook_tx()`，因 state 已 BIND 会直接返回，WDMA 元数据（wcid/bssid/ringidx/wdma_id）**永远不会写入 PPE**，表现为“HNAT 命中但 WiFi 收不到正确帧 / 转发到错 STA”。

### 4.3 BIND 两阶段（普通 vs WHNAT）

```
skb_to_hnat_info() / hnat_nf_hook.c:1549
  whnat = IS_WHNAT(dev)
  if (whnat && is_hnat_pre_filled(foe)) return 0          // 第二次进入直接放行，等 wifi 发包补齐
  if (foe->state != UNBIND) return 0

  填 5-tuple / smac / dmac ...
  if (!whnat):
      bfib1.ttl = 1
      bfib1.state = BIND                                   // 一阶段直接 BIND
  else:
      ipv4_hnapt.act_dp |= UDF_HNAT_PRE_FILLED             // 阶段 A：只标“预填充”
      // 或 ipv6_5t_route.act_dp |= UDF_HNAT_PRE_FILLED
```

阶段 B（WHNAT 发包时，`mtk_sw_nat_hook_tx()`，`hnat_nf_hook.c:2244–2573`）：
```
spin_lock(&hnat_priv->entry_lock);
entry.smac_{hi,lo} = swab(eth->h_source);                  // 1. 更新 smac
entry.winfo.bssid = skb_hnat_bss_id(skb);                  // 2. 写 winfo / dp / rxid / PAO
entry.winfo.wcid  = skb_hnat_wc_id(skb);
entry.iblk2.dp    = gmac_no;
entry.bfib1.ttl   = 1;
entry.bfib1.state = BIND;                                  // 3. TTL=1 + BIND
act_dp &= ~UDF_HNAT_PRE_FILLED;                            //    清预填充标记
wmb();
memcpy(hw_entry, &entry, sizeof(...));                     // 4. 一次性写回 PPE 表项
spin_unlock(...);
```

### 4.4 已知风险（第 11.2 节 第 1.5 节）

1. **NULL hook 风险**：`hnat_disable_hook()` 把指针置 NULL 不通知 WiFi，调用者未判空 → 空指针解引用。
2. **接口热插拔残留**：`unregister` 不清 `ext_if[]` 条目，只置 `dev=NULL`；再次 up 复用旧 entry，`dev_hold/_put` 须严格配对。
3. **模块加载顺序**：HNAT probe 末尾才 `hnat_enable_hook()`；若 WiFi 已先 up，`RT_MOD_HNAT_REG()` 因 hook 为 NULL 而 no-op，必须 `iwpriv ra0 set hw_nat_register=1` 手动补注册。
4. **`IS_WHNAT` 误判**：见 第 4.2 节，最阴的 bug，定位线索 = `cat /proc/mtkhnat/foe_dump` 看 entry.winfo 是否全 0。

> 与 REREAD_02 差异：REREAD_02 写的是 HNAT 内部状态机（UNBIND→BIND→DEAD）+ debugfs 字段表；本节写的是 **HNAT 对外 EXPORT_SYMBOL 接口、IS_WHNAT 闭环、WHNAT 路径的“预填充 vs BIND”两阶段时序**。

---

## 5. GPL 屏蔽源头与 EXPORT 表

第 11.2 节 第 1.1 节 列出的 HNAT 全部 8 个 hook 指针 **统一使用 `EXPORT_SYMBOL`**（**非** `_GPL`），这是 MTK 闭源 WiFi 栈能加载的根本：

```c
EXPORT_SYMBOL(ra_sw_nat_hook_rx);       // 非 GPL
EXPORT_SYMBOL(ra_sw_nat_hook_tx);
EXPORT_SYMBOL(ra_sw_nat_clear_bind_entries);
EXPORT_SYMBOL(hnat_get_wdma_tx_port);
EXPORT_SYMBOL(hnat_get_wdma_rx_port);
EXPORT_SYMBOL(ppe_dev_register_hook);
EXPORT_SYMBOL(ppe_dev_unregister_hook);
EXPORT_SYMBOL(hnat_set_wdma_pse_port_state);
```

调用方：`package/mtk/drivers/warp/src/warp_platform/warp_mtk.c` 内 `wifi_tx_tuple_add()` 直接引用 `ra_sw_nat_hook_tx`。换言之：
- 若 upstream HNAT 任何 commit 把这批 EXPORT 改成 `_GPL`，闭源 `mt_wifi_cmn` / `mtk_warp` 立刻 modpost taint，加载会被拒绝；
- 反过来：本仓 HNAT 必须保持 `EXPORT_SYMBOL`（非 GPL），是“拉上游 patch 时优先核对”的强约束。

> 报告未在 第 11.2 节 直接列出 `mt_wifi_cmn` 与这些指针的具体对应表；CODE_REVIEW 第 7.5 节 已记 `mt_wifi_cmn.ko` 必须与 `mtk_warp.ko` 同源，本节补 **EXPORT_SYMBOL（非 _GPL）名单**作为 GPL 屏蔽源头的事实依据。

---

## 6. WiFi 调试入口（iwpriv + Debug 级别）

### 6.1 iwpriv 私有 ioctl 表（`ap_ioctl.c`）

```
SIOCIWFIRSTPRIV+0x00 / +0x01 RT_PRIV_IOCTL
+0x02 RTPRIV_IOCTL_SET     ← iwpriv ra0 set <Key>=<Value>
+0x11 RTPRIV_IOCTL_SHOW    ← iwpriv ra0 show <Cmd>
```
表入口 `ap_cfg.c`：`RTMP_PRIVATE_AP_SUPPORT_PROC[]`（set）、`RTMP_PRIVATE_AP_SHOW_SUPPORT_PROC[]`（show）。

### 6.2 Debug 级别 + Category（`cmm_info.c`）

- Level 0–6：OFF / ERROR / WARN / INFO / DEBUG / TRACE / MAX（`rt_linux.c`）
- 32 个 Category（节选）：0 MISC / 1 INIT / 2 HW / 3 FW / 4 HIF / 7 RA / 8 AP / 9 CLIENT / 10 TX / 11 RX / 12 CFG / 13 MLME / 14 PROTO / 15 SEC / 16 PS / 20 TOKEN / 22 BF / 24 MLO / 28 CFG80211
- 用法：
  ```
  iwpriv ra0 set Debug=3                # 全局 INFO
  iwpriv ra0 set Debug=4:10             # 只开 TX cat=10 到 DEBUG
  iwpriv ra0 set Debug=4:11:5           # 只开 RX cat=11 sub=5（AMPDU 邻近）
  iwpriv ra0 set Debug=?                # 查 cat 列表
  iwpriv ra0 set Debug=3:10:?           # 查 TX 下所有 sub
  iwpriv ra0 set DebugCat=<hex>         # 全局掩码
  iwpriv ra0 set DebugOption=<mask>     # 增强打印（cat/iface/thread/func+line）
  ```
- 常用 sub（节选）：TX/1 TMAC、TX/2 TXOP、TX/6 DATA、TX/8 WMM；RX/1 FRAG_RX、RX/4 AMPDU、RX/9 RXINFO；MLME/1 WTBL、MLME/6 AUTH、MLME/7 ASSOC；SEC/5 SAE、SEC/16 WPA；FW/11 DBGINFO；TOKEN/1 INFO。

### 6.3 调试 checklist（v8.1 现场用）

| 问题 | 命令 |
|---|---|
| 模块是否加载 | `lsmod \| grep -E 'mt_wifi|warp|hnat'` |
| 接口/驱动信息 | `iwpriv ra0 show driverinfo` |
| STA 关联 / RSSI | `iwpriv ra0 show stainfo` |
| 当前信道/BW/DFS | `iwpriv ra0 show channelinfo` |
| 安全参数 | `iwpriv ra0 show secinfo` |
| 硬件 STA 表 | `iwpriv ra0 show wtbl` |
| WFDMA ring | `iwpriv ra0 show wfdma_dump` |
| WED 工作 | `cat /proc/warp_ctrl/warp0/wed`（注意：报告 第 8.5 节 写 `whnat_ctrl`，第 11.3 节 第 2.6 节 写 `warp_ctrl`，当前实际路径以 `warp_ctrl` 为准） |
| HNAT 流表 | `cat /proc/mtkhnat/foe_dump` |
| 提高日志 | `iwpriv ra0 set Debug=4` |
| 关 HW 卸载排查 | `echo 0 0 > /proc/warp_ctrl/warp0/ctrl`（关 HW_TX_EN） |

> 与 REREAD_01 差异：REREAD_01 给的是接口名映射（ra0/rai0/apcli0…）与 panorama；本节补 **iwpriv ioctl ID + Debug 三段语法 + sub_cat 列表**。

---

## 7. SER 触发条件与 HW_TX_EN / CR Mirror

### 7.1 HW_TX_EN（第 11.3 节 第 2.5 节）

- 默认 `cfg->hw_tx_en = CFG_HW_TX_SUPPORT = 1`（`warp_main.c:748`）。
- 关闭命令 `echo "0 0" > /proc/warp_ctrl/warp0/ctrl`。
- 语义陷阱：**关闭只是让 `warp_wlan_tx()` 不再调 `wifi_tx_tuple_add()`、不再插入 HNAT tuple**；WED 硬件本身仍开。要彻底排除 WED → 还需要 hnat 侧 `echo 0 > /sys/kernel/debug/hnat/hook_toggle`（参考 REREAD_02）。

### 7.2 CR Mirror（ATC）

- `wifi_chip_atc_set()` → `wifi->ops->config_atc(priv, enable)`；
- probe 时关闭（让 WED 能直接访问 WiFi CR），remove 时打开；
- proc `TYPE_CR_MIRROR_EN=1` **case 未实现**（`warp_proc_ctrl_handle()` 内无此分支），写了不生效。

### 7.3 SER（`warp_ser.c:277`）

- SER 线程 100ms 轮询一次；
- 触发计数器：`wpdma_idle_cnt`、`tx_dma_err_cnt`、`wdma_err_cnt`、`tx_bm_err_cnt`；
- 默认 `recovery=false` → 只 dump 不自动恢复；
- 手动触发：`echo 10 > /proc/whnat_ctrl/whnat0/stat`（旧路径）或 `echo 18 > /proc/warp_ctrl/warp0/wed` 看错误/reset 计数；
- 一旦触发：`ra_sw_nat_clear_bind_entries()` 应被调用清 BIND，否则 PPE 残留指向死 WCID，恢复后会乱转发。

---

## 8. e2p 三级提取时序与 fallback（第 11.6 节）

### 8.1 驱动请求 e2p 的时机

**不是** module init 也**不是** probe，而是 **`ndo_open` 时一次性同步请求**：

```
mt_wifi_open()
  → mt_wifi_init() → hw_start()/hwifi_start()
    → WfEPROMSysInit() → RtmpChipOpsEepromHook()
      → NICReadEEPROMParameters() / ops->eeinit()
        → rtmp_nv_init() / rtmp_ee_flash_init()
          → flash_bin_read()
            → os_load_code_from_bin()
              → request_firmware("e2p", dev)        // 文件名来自 l1profile.dat INDEX0_EEPROM_name
```

校验：`validFlashEepromID()` 读 offset 0 的 chip ID 对比 `pAd->ChipID & 0xffff`，对 MT7992 还接受 `0x7991`。失败打 “The EEPROM in Flash is wrong, use default”，落入 `rtmp_ee_flash_reset()` 走 SKU 默认 BIN（导致 MAC / 校准全错）。

### 8.2 三级提取链

| 级 | 文件 | 触发阶段 |
|---|---|---|
| L1 | `target/linux/mediatek/filogic_a73/base-files/lib/preinit/85_wifi_e2p` | preinit_main hook（最早）|
| L2 | `target/linux/mediatek/filogic_a73/base-files/etc/hotplug.d/firmware/10-mt7992-e2p` | 内核 `request_firmware` 失败触发 uevent |
| L3 | `package/mtk/drivers/mt_wifi7/files/wifi_e2p.init` | procd boot `START=07`（最迟）|

### 8.3 hotplug 错过最早请求的失败模式

1. 驱动**只请求一次**、失败立刻 fallback、**不重试**；
2. `mt_wifi` 若被早期 modprobe（恢复模式 / early netifd），procd hotplug 此刻尚未起；
3. `request_firmware` 阻塞期间，**用户态写入文件**无法让阻塞中的内核调用拿到内容（内核 udev cache 已锁）；
4. 结果：MAC 落回 fallback BIN，表面看 `ip link` 有合理 MAC（但是 SKU 默认值），其实校准也错。

### 8.4 修复方向（第 11.6.5 节）

1. 延后 `mt_wifi` 加载（先跑 `wifi_e2p.init` 再 modprobe）；
2. 把 factory 前 `0x15c800` 字节静态打包进 `/lib/firmware/e2p`，启动只 patch MAC；
3. 驱动侧 `flash_bin_read()` 失败 `msleep` 重试，或 defer probe；
4. 确保 `wifi_fw_path.init` 不意外屏蔽 `/lib/firmware/e2p`。

---

## 9. 勘误更新（第 11.4 节 DBDC 死锁 TODO 是否已修复）

**结论：已修复，且现行实现比报告 第 11.4.1 节 描述更稳。**

源码核对（`package/mtk/applications/mtwifi-cfg/files/mtwifi-cfg/mtwifi_cfg`）：

- 全文 grep `may cause deadlock` → **无匹配**（TODO 已删）；
- L309–331：`mtwifi_reinstall()` 已用 `utils.wait_for_module_{loaded,unloaded}("mt_wifi"/"mtk_warp"/"mtk_warp_proxy", 10, 0.2)` 替换固定 sleep，并对每个模块独立 warn；
- L773–775：DBDC 重载其他 band 的后台命令已演进为
  ```sh
  ( timeout 30 lock -w /tmp/mtwifi.lock \
    && /sbin/wifi up <k> \
    && rm -f /tmp/mtwifi-defer-<k>.failed ) \
    > /tmp/mtwifi-defer-<k>.log 2>&1 \
    || touch /tmp/mtwifi-defer-<k>.failed &
  ```
  比报告 第 11.4.1 节 的 `( lock -w /tmp/mtwifi.lock && /sbin/wifi up k ) >/tmp/...log 2>&1 &` **额外加了两层**：
  1. `timeout 30` 防止 `lock -w` 永远卡死；
  2. `|| touch ...failed` 标记失败，便于上层巡检发现“延后 up 未完成”。
- L774 还额外 `rm -f .log .failed` 清理上一轮残留，避免误判。

**判定**：报告 第 11.4 节「TODO: may cause deadlock」对应代码片段在 v8.1 已经**完全消失**，是历史代码引用，本仓 HEAD `0ec9a2e7` 无须再担心该死锁。建议下次更新报告时把 第 11.4.1 节 的 shell 行同步成 `timeout 30 … || touch …failed` 的当前版本。

---

## 摘要（≤ 12 行）

1. 报告 第 8 节、第 9 节、第 10 节、第 11.2/11.3/11.4/11.6 节 + 勘误段已读完，未复读 CODE_REVIEW 第 7.5 节 / REREAD_01 / REREAD_02。
2. 产出 `tmp/ai-sessions/REREAD_03_wifi7_wed_wocpu_hnat_hook.md`，共 9 节。
3. WED 数据路径整理出 9 个 hop + 对应 proc 节点；当前路径用 `/proc/warp_ctrl/warp*/`，旧 `whnat_ctrl/` 插件已注释。
4. WED proc 字段表覆盖 wed/wdma/ctrl/cr/stat/tx/rx/tracer 全套命令码，含 token/ring/pkt 关键字段含义。
5. WOCPU 走 hwifi `7988_WOCPU<idx>_RAM_CODE_release.bin`，给出决策树 + `request_firmware_direct` 调用栈 + 4 点不兼容（解释为何不能用 linux-firmware `mt7988_wo_*.bin`）。
6. HNAT 8 个 EXPORT_SYMBOL（非 _GPL）指针 = GPL 屏蔽源头；列出 IS_WHNAT 循环依赖 + 预填充/BIND 两阶段时序 + 4 类已知风险。
7. iwpriv 调试给出 ioctl ID、32 个 Category 表、Debug 三段语法、关键 sub_cat、v8.1 现场 checklist。
8. SER 触发四计数器 + recovery 默认 dump-only；HW_TX_EN 关闭只断 hook 不停 WED；CR_MIRROR proc case 未实现。
9. e2p 在 `ndo_open` 一次性请求、失败 fallback 默认 BIN；三级提取链 L1 preinit / L2 hotplug / L3 procd，hotplug 错过最早请求会落 fallback。
10. 第 11.4 节 DBDC 死锁 TODO 在 `mtwifi_cfg` 源码已**完全消失**：当前用 `timeout 30 lock -w + 后台 wifi up + .failed 标记`，比报告 第 11.4.1 节 描述还多 timeout + 失败标记两层。
11. 与 CODE_REVIEW 第 7.5 节 差异：补 WOCPU 调用栈 + EXPORT_SYMBOL 表；与 REREAD_01 差异：补 iwpriv ioctl + sub_cat；与 REREAD_02 差异：补 9 hop 链 + HNAT↔WHNAT EXPORT 接口 + 两阶段 BIND。
12. 全部为只读分析，未改源码、未 git 任何动作。
