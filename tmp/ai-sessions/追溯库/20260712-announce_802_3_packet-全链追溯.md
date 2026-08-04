# announce_802_3_packet 全链追溯报告

**生成时间**: 2026-07-12  
**目标文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/mt_data.c:345-530`  
**仓库根**: `/home/rz/Openwrt Developer/0621V2-mt798x-6.6-mtwifi`  
**HEAD**: `ab83f212891e5c58f1907c8b45cd449fa30bc9cc` (branch: `tmp/v9.2-work`)

---

## 总览

`announce_802_3_packet` 是 MTK WiFi 驱动 RX 数据路径中将 802.3 格式报文向上递交到内核网络协议栈的入口函数。函数体覆盖第345至530行，包含多条条件编译路径。

### 函数签名

```c
void announce_802_3_packet(
    IN VOID *pAdSrc,
    IN PNDIS_PACKET pPacket,
    IN UCHAR OpMode)
```

### 入参

| 参数 | 类型 | 含义 |
|------|------|------|
| pAdSrc | VOID* | RTMP_ADAPTER 指针，驱动主控制块 |
| pPacket | PNDIS_PACKET | 实际为 `struct sk_buff*`，通过类型擦除隐藏 |
| OpMode | UCHAR | 操作模式（OPMODE_AP=1, OPMODE_STA=0） |

---

## 调用链编号-1: 函数入口与基本检查

**入口**: `mt_data.c:345-361`

### 代码摘要

```c
void announce_802_3_packet(IN VOID *pAdSrc, IN PNDIS_PACKET pPacket, IN UCHAR OpMode)
{
    RTMP_ADAPTER *pAd = NULL;
    PNDIS_PACKET pRxPkt = pPacket;
    VOID *napi = NULL;

    pAd = (RTMP_ADAPTER *)pAdSrc;
    napi = pAd->tr_ctl.napi;
    ASSERT(pAd);
    ASSERT(pPacket);

    if (pAd == NULL || pPacket == NULL)
        return;
    MEM_DBG_PKT_FREE_INC(pPacket);
```

### 关键变量

| 变量 | 类型 | 值来源 |
|------|------|--------|
| pAd | RTMP_ADAPTER* | 强制类型转换 pAdSrc |
| pRxPkt | PNDIS_PACKET | pPacket 的副本 |
| napi | VOID* | `pAd->tr_ctl.napi`（NAPI 结构体指针，GRO 递交用） |

### 异常路径

- **第356行** `ASSERT(pAd)` — 仅 `#ifdef DBG` 时编译，非 DBG 时空操作
- **第357行** `ASSERT(pPacket)` — 同上
- **第359-360行** `if (pAd == NULL || pPacket == NULL) return;` — 防御性检查，任一为空则静默返回

### 宏展开

**`MEM_DBG_PKT_FREE_INC(pPacket)`** (rtmp_comm.h:291-299):
- 当 `MEM_ALLOC_INFO_SUPPORT` 定义时：
  - 从 `PktInfoList` 双向链表中移除 `pPacket` 的记录
  - 若移除失败（记录不存在），打印错误日志并调用 `dump_stack()`
  - 递增 `OS_NumOfPktFree` 计数
- 当 `MEM_ALLOC_INFO_SUPPORT` **未定义**时：空操作
- **当前配置**：见 `.config` 中 `CONFIG_MEM_ALLOC_INFO` 编译设置，若不启用则为空操作

### 符号边界

此处无 EXPORT_SYMBOL。

---

## 调用链编号-2: CONFIG_WIFI_PREFETCH_RXDATA 预取路径

**入口**: `mt_data.c:363-365`

### 代码摘要

```c
#ifdef CONFIG_WIFI_PREFETCH_RXDATA
    prefetch(GET_OS_PKT_DATAPTR(pPacket));
#endif /* CONFIG_WIFI_PREFETCH_RXDATA */
```

### 条件编译

| 宏 | 定义位置 | 状态 |
|---|----------|------|
| CONFIG_WIFI_PREFETCH_RXDATA | rt_linux.h:772 (Kernel>=3.5 自动定义) | **当前配置启用** |

### 宏展开

**`GET_OS_PKT_DATAPTR(pPacket)`** (rt_linux.h:931-932):
```c
#define GET_OS_PKT_DATAPTR(_pkt) (RTPKT_TO_OSPKT(_pkt)->data)
#define RTPKT_TO_OSPKT(_p) ((struct sk_buff *)(_p))
```
展开为：`prefetch(((struct sk_buff *)pPacket)->data);`
功能：预取 skb 数据区到 CPU 缓存，优化后续数据访问。

---

## 调用链编号-3: AP 模式 MAT 转换路径

**入口**: `mt_data.c:367-379`

### 条件编译

| 宏 | 包含关系 | 当前配置 |
|---|---------|---------|
| CONFIG_AP_SUPPORT | 主开关 | AP 驱动需要 |
| APCLI_SUPPORT | AP 子功能 | 视配置 |
| MAT_SUPPORT | 子功能 | 视配置 |

### 代码摘要

```c
#ifdef CONFIG_AP_SUPPORT
#ifdef APCLI_SUPPORT
    IF_DEV_CONFIG_OPMODE_ON_AP(pAd)
    {
#ifdef MAT_SUPPORT
        if (RTMP_MATPktRxNeedConvert(pAd, RtmpOsPktNetDevGet(pRxPkt)))
            RTMP_MATEngineRxHandle(pAd, pRxPkt, 0);
#endif /* MAT_SUPPORT */
    }
#endif /* APCLI_SUPPORT */
#endif /* CONFIG_AP_SUPPORT */
```

### 宏展开链

**`IF_DEV_CONFIG_OPMODE_ON_AP(pAd)`** (rtmp_comm.h:357-371):
- 当 `CONFIG_AP_SUPPORT && CONFIG_STA_SUPPORT` 都定义时：`if (_pAd->OpMode == OPMODE_AP)`
- 当只有 `CONFIG_AP_SUPPORT` 时：`if (TRUE)` — 始终执行
- 当只有 `CONFIG_STA_SUPPORT` 时：`if (FALSE)` — 始终跳过

**`RtmpOsPktNetDevGet(pRxPkt)`** (rt_linux.c:2652-2655):
```c
PNET_DEV RtmpOsPktNetDevGet(VOID *pPkt)
{
    return GET_OS_PKT_NETDEV(pPkt);
}
```
展开为 `((struct sk_buff *)pRxPkt)->dev`，即获取 skb 的 net_device 指针。

**`RTMP_MATPktRxNeedConvert(pAd, pDev)`** (rtmp_os.h:126-127):
```c
#define RTMP_MATPktRxNeedConvert(__pAd, __pDev) MATPktRxNeedConvert(__pAd, __pDev)
```
展开为 `MATPktRxNeedConvert(pAd, pDev)`。

**`RTMP_MATEngineRxHandle(pAd, pRxPkt, 0)`** (rtmp_os.h:128-129):
```c
#define RTMP_MATEngineRxHandle(__pAd, __pPkt, __InfIdx) MATEngineRxHandle(__pAd, __pPkt, __InfIdx)
```
展开为 `MATEngineRxHandle(pAd, pRxPkt, 0)`。

### 函数指针/外部边界

- **`MATPktRxNeedConvert()`** — 声明在 `mat.h`，实现在闭源 MAT 模块。判断是否需要 MAC 地址翻译转换。
- **`MATEngineRxHandle()`** — 同上，执行 MAT 引擎 RX 处理。
- **两者均为 MAT (MediaTek Application Traffic) 模块的一部分**，属于有源码模块，本仓库中只声明无定义。

### 返回值处理

- `RTMP_MATPktRxNeedConvert` 返回 TRUE/FALSE，控制是否进入转换路径
- `RTMP_MATEngineRxHandle` 的返回值未检查，接收端静默消耗

### 关键变量

| 变量 | 含义 |
|------|------|
| RTMP_MATPktRxNeedConvert 返回值 | 是否需要进行 MAT 地址转换 |
| RtmpOsPktNetDevGet(pRxPkt) | skb 对应的网络设备 |

---

## 调用链编号-4: STA 模式 ETH_CONVERT 路径

**入口**: `mt_data.c:381-395`

### 代码摘要

```c
#ifdef CONFIG_STA_SUPPORT
#ifdef ETH_CONVERT_SUPPORT
    IF_DEV_CONFIG_OPMODE_ON_STA(pAd)
    {
#ifdef MAT_SUPPORT
        if (RTMP_MATPktRxNeedConvert(pAd, RtmpOsPktNetDevGet(pRxPkt)) &&
            (pAd->EthConvert.ECMode & ETH_CONVERT_MODE_DONGLE))
            RTMP_MATEngineRxHandle(pAd, pRxPkt, 0);
#endif /* MAT_SUPPORT */
    }
#endif /* ETH_CONVERT_SUPPORT */
#endif /* CONFIG_STA_SUPPORT */
```

### 条件编译

| 宏 | 当前配置 |
|---|---------|
| CONFIG_STA_SUPPORT | STA 模式支持 |
| ETH_CONVERT_SUPPORT | 以太网转换支持 |
| MAT_SUPPORT | MAT 支持 |

### 与 AP 路径的区别

多了 `ETH_CONVERT_MODE_DONGLE` 位检查：只有 ECMode 包含 DONGLE 模式时才进入 MAT 处理。

### 返回值处理

- `RTMP_MATPktRxNeedConvert` 返回值与 `ECMode & ETH_CONVERT_MODE_DONGLE` 共同决定是否进入
- `RTMP_MATEngineRxHandle` 返回值未检查

---

## 调用链编号-5: IKANOS VX 路径

**入口**: `mt_data.c:397-402`

### 代码摘要

```c
#ifdef IKANOS_VX_1X0
    {
        IKANOS_DataFrameRx(pAd, pRxPkt);
        return;
    }
#endif /* IKANOS_VX_1X0 */
```

### 条件编译

**`IKANOS_VX_1X0`** — Lantiq/Ikanos VDSL 芯片组支持宏
- **当前配置：未定义（不编译）**
- 此路径是废弃代码处理来自 Lantiq 平台的 VDSL 帧

### 函数边界

- `IKANOS_DataFrameRx()` — 该函数在本仓库无定义，属于外部平台支持
- 返回后被 `return` 截断，后续所有路径不执行

### 异常路径

- `return` 在此处直接返回，跳过所有后续处理。

---

## 调用链编号-6: INF_PPA_SUPPORT 路径（Infineon PPA 直接路径）

**入口**: `mt_data.c:403-434`

### 代码摘要

```c
#ifdef INF_PPA_SUPPORT
    {
        if (ppa_hook_directpath_send_fn && (pAd->PPAEnable == TRUE)) {
            INT retVal, ret = 0;
            UINT ppa_flags = 0;

            retVal = process_nbns_packet(pAd, pRxPkt);

            if (retVal > 0) {
                ret = ppa_hook_directpath_send_fn(pAd->g_if_id, pRxPkt, pRxPkt->len, ppa_flags);

                if (ret == 0) {
                    pRxPkt = NULL;
                    return;
                }

                RtmpOsPktRcvHandle(pRxPkt, napi);
            } else if (retVal == 0) {
                RtmpOsPktProtocolAssign(pRxPkt);
                RtmpOsPktRcvHandle(pRxPkt, napi);
            } else {
                dev_kfree_skb_any(pRxPkt);
                MEM_DBG_PKT_FREE_INC(pAd);
            }
        } else {
            RtmpOsPktProtocolAssign(pRxPkt);
            RtmpOsPktRcvHandle(pRxPkt, napi);
        }

        return;
    }
#endif /* INF_PPA_SUPPORT */
```

### 条件编译

**`INF_PPA_SUPPORT`** — Infineon/Lantiq PPA (Packet Processing Accelerator) 直接路径
- **当前配置：未定义（不编译）**
- 此路径属于 Infineon 平台专用，TL-7DR7230 v2 (MT7988D) 不使用此硬件

### 外部符号

| 符号 | 来源 | 状态 |
|------|------|------|
| `ppa_hook_directpath_send_fn` | `<net/ifx_ppa_hook.h>` | **外部边界** — Infineon 内核模块 |
| `process_nbns_packet()` | 同一文件？ | 仅此一处调用，定义可能在外部 PPA 头文件 |

### 返回值处理（此路径当前不编译）

- **process_nbns_packet() > 0**: 尝试 PPA 直接路径发送
  - ppa_hook 返回 0 表示成功，pRxPkt 置 NULL 后返回（skb 已被 PPA 消费）
  - ppa_hook 非零表示失败，fallback 到 RtmpOsPktRcvHandle
- **process_nbns_packet() == 0**: 非 NBNS 包，走标准路径
- **process_nbns_packet() < 0**: 错误，释放 skb

### 静默消耗

- `process_nbns_packet()` 返回值 < 0 时：`dev_kfree_skb_any` + `MEM_DBG_PKT_FREE_INC` 释放，无日志或错误上报
- `ppa_hook_directpath_send_fn()` 失败时：静默 fallback 到 `RtmpOsPktRcvHandle`，无错误日志

---

## 调用链编号-7: 主数据路径（无条件编译块）

**入口**: `mt_data.c:435-513`

这是所有条件编译路径都不命中时的默认路径，也是最核心的执行路径。

### 代码摘要

```c
    {
#ifdef CONFIG_RT2880_BRIDGING_ONLY
        PACKET_CB_ASSIGN(pRxPkt, 22) = 0xa8;
#endif
#if defined(CONFIG_RA_CLASSIFIER) || defined(CONFIG_RA_CLASSIFIER_MODULE)
        if (ra_classifier_hook_rx != NULL)
            ra_classifier_hook_rx(pRxPkt, classifier_cur_cycle);
#endif /* CONFIG_RA_CLASSIFIER */

#ifdef DYNAMIC_VLAN_SUPPORT
        {
            USHORT Wcid = RTMP_GET_PACKET_WCID(pPacket);

            if (VALID_UCAST_ENTRY_WCID(pAd, Wcid)) {
                MAC_TABLE_ENTRY *pMacEntry = entry_get(pAd, Wcid);

                if (pMacEntry->vlan_id) {
                    /* ... VLAN 标签插入处理 ... */
                }
            }
        }
#endif

#ifdef CONFIG_FAST_NAT_SUPPORT
        if (ra_sw_nat_hook_rx) {
#ifdef WHNAT_SUPPORT
            struct _RTMP_CHIP_CAP *cap = hc_get_chip_cap(pAd->hdev_ctrl);
            BOOLEAN whnat_rx_en = PD_GET_WHNAT_ENABLE(pAd->physical_dev) &&
                            (cap->tkn_info.feature & TOKEN_RX);
#else
            BOOLEAN whnat_rx_en = FALSE;
#endif
#ifdef PKTLOSS_CHK
            if (pAd->pktloss_chk.enable)
                pAd->pktloss_chk.pktloss_chk_handler(pAd, GET_OS_PKT_DATAPTR(pRxPkt), MAT_ETHER_HDR_LEN, 3, FALSE);
#endif
            RtmpOsPktProtocolAssign(pRxPkt);

            if (!whnat_rx_en) {
                RtmpOsPktNatMagicTag(pRxPkt);
                if (ra_sw_nat_hook_rx(pRxPkt))
                    RtmpOsPktRcvHandle(pRxPkt, napi);
            } else {
                if (RTMP_GET_PACKET_TYPE(pRxPkt) == RX_PPE_VALID)
                    ra_sw_nat_hook_rx(pRxPkt);
                RtmpOsPktRcvHandle(pRxPkt, napi);
            }

            return;
        }
#endif /* CONFIG_FAST_NAT_SUPPORT */
    }
```

---

### 调用链编号-7a: CONFIG_RT2880_BRIDGING_ONLY

**入口**: `mt_data.c:436-438`

**条件编译**: `CONFIG_RT2880_BRIDGING_ONLY`
- **当前配置**: 未知（Ralink 桥接专用模式宏）
- 设置 skb->cb[10+22] = 0xa8，给桥接代码做标记

**宏展开**:

**`PACKET_CB_ASSIGN(pRxPkt, 22)`** (os/rt_drv.h:517-519):
```c
#define PACKET_CB_ASSIGN(_p, _offset) \
    ((RTPKT_TO_OSPKT(_p)->cb[CB_OFF + (_offset)]))
```
展开为 `((struct sk_buff *)(pRxPkt)->cb[10 + 22]) = 0xa8;`

---

### 调用链编号-7b: CONFIG_RA_CLASSIFIER 硬件分类路径

**入口**: `mt_data.c:439-442`

**条件编译**: `CONFIG_RA_CLASSIFIER` 或 `CONFIG_RA_CLASSIFIER_MODULE`
- **当前配置**: 取决于 .config 中 Ralink 分类器设置

**外部符号**:

**`ra_classifier_hook_rx`** — Ralink 硬件分类器钩子
- 函数指针，类型：接收 skb 并处理的回调
- 如果非 NULL，调用 `ra_classifier_hook_rx(pRxPkt, classifier_cur_cycle)`
- **外部边界**: 由 Ralink/MTK 硬件分类器模块注册

**返回值处理**: 未检查返回值

---

### 调用链编号-7c: DYNAMIC_VLAN_SUPPORT VLAN 处理路径

**入口**: `mt_data.c:444-482`

**条件编译**: `DYNAMIC_VLAN_SUPPORT`
- **当前配置**: 取决于 AP VLAN 功能设置

**代码摘要**:

```c
USHORT Wcid = RTMP_GET_PACKET_WCID(pPacket);

if (VALID_UCAST_ENTRY_WCID(pAd, Wcid)) {
    MAC_TABLE_ENTRY *pMacEntry = entry_get(pAd, Wcid);

    if (pMacEntry->vlan_id) {
        /* VLAN 标签插入: 非 EAPOL 帧时插入 802.1Q VLAN 头 */
    }
}
```

**宏展开**:

**`RTMP_GET_PACKET_WCID(pPacket)`** (os/pkt_meta.h:315-316):
```c
#define RTMP_GET_PACKET_WCID(_p)    (*(UINT16 *)&PACKET_CB(_p, 24))
#define PACKET_CB(_p, _offset) ((RTPKT_TO_OSPKT(_p)->cb[CB_OFF + (_offset)]))
```
展开为：`*(UINT16 *)&((struct sk_buff *)pPacket)->cb[10+24]`
从 skb 控制块中读取无线客户端 ID（WCID）。

**`VALID_UCAST_ENTRY_WCID(pAd, Wcid)`** (rtmp_def.h:724-725):
```c
#define GET_MAX_UCAST_NUM(_pAd) PD_GET_HW_UCAST_WTBL_MAX(_pAd->physical_dev)
#define VALID_UCAST_ENTRY_WCID(_pAd, _wcid) ((_wcid) < GET_MAX_UCAST_NUM(_pAd))
```
检查 WCID 是否在单播无线表有效范围内（硬件能力上限）。

**`entry_get(pAd, Wcid)`** (mgmt_entrytb.c:4190-4194):
```c
INLINE struct _MAC_TABLE_ENTRY *entry_get(
    struct _RTMP_ADAPTER *mac_ad, UINT16 wcid)
{
    return &mac_ad->MacTab->Content[wcid];
}
```
直接从 MAC 表数组索引返回条目指针——无越界检查（依赖调用方 VALID_UCAST_ENTRY_WCID 已做检查）。

**关键变量**:
| 变量 | 含义 |
|------|------|
| Wcid | 无线客户端 ID，从 skb->cb 读取 |
| pMacEntry->vlan_id | 客户端 VLAN ID，非零时插入 VLAN 标签 |

**VLAN 标签插入逻辑**:
1. 检查协议类型是否为 `ETH_TYPE_EAPOL`（0x888E），EAPOL 帧跳过 VLAN
2. 非 EAPOL 时：`memmove` 数据偏移4字节，`skb_push` 扩展头部
3. 插入 TPID (0x8100) 和 TCI（含 VLAN_ID + 优先级）

**宏展开**:

**`RTPKT_TO_OSPKT(pPacket)`** (rt_linux.h:928):
```c
#define RTPKT_TO_OSPKT(_p) ((struct sk_buff *)(_p))
```

---

### 调用链编号-7d: CONFIG_FAST_NAT_SUPPORT 快速 NAT 路径

**入口**: `mt_data.c:484-512`

**条件编译**: `CONFIG_FAST_NAT_SUPPORT`
- **当前配置**: 取决于 .config 中 HW NAT / PPE 加速设置

**外部符号**:

**`ra_sw_nat_hook_rx`** (rt_linux.h:1054):
```c
extern int (*ra_sw_nat_hook_rx)(struct sk_buff *skb);
```
- 函数指针，由快速 NAT / PPE 模块注册
- 非 NULL 时进入快速 NAT 路径

**子路径 A —— WHNAT 未启用 (`whnat_rx_en = FALSE`)**:
```c
RtmpOsPktProtocolAssign(pRxPkt);      // 设置协议类型
RtmpOsPktNatMagicTag(pRxPkt);         // 标记 FOE_MAGIC_WLAN
if (ra_sw_nat_hook_rx(pRxPkt))         // 尝试快速 NAT 处理
    RtmpOsPktRcvHandle(pRxPkt, napi);  // 若 ra_sw_nat_hook 返回非零→递交协议栈
// 若 ra_sw_nat_hook_rx 返回 0→报文已被消费，不递交
```

**子路径 B —— WHNAT 启用 (`whnat_rx_en = TRUE`)**:
```c
if (RTMP_GET_PACKET_TYPE(pRxPkt) == RX_PPE_VALID)
    ra_sw_nat_hook_rx(pRxPkt);         // PPE 有效包才走加速
RtmpOsPktRcvHandle(pRxPkt, napi);     // 始终递交协议栈
```

**宏展开**:

**`RtmpOsPktProtocolAssign(pRxPkt)`** (rt_linux.c:2471-2476):
```c
VOID RtmpOsPktProtocolAssign(PNDIS_PACKET pNetPkt)
{
    struct sk_buff *pRxPkt = RTPKT_TO_OSPKT(pNetPkt);
    pRxPkt->protocol = eth_type_trans(pRxPkt, pRxPkt->dev);
}
```
调用内核 `eth_type_trans()` 从以太网头解析协议类型。

**`RtmpOsPktNatMagicTag(pRxPkt)`** (rt_linux.c:2714-2719):
```c
VOID RtmpOsPktNatMagicTag(PNDIS_PACKET pNetPkt)
{
    struct sk_buff *pRxPkt = RTPKT_TO_OSPKT(pNetPkt);
    FOE_MAGIC_TAG(pRxPkt) = FOE_MAGIC_WLAN;
}
```
在 skb 中标记"此包来自 WLAN"，供快速 NAT 引擎识别报文来源。

**`RTMP_GET_PACKET_TYPE(pRxPkt)`** (os/pkt_meta.h:456-457):
```c
#define RTMP_GET_PACKET_TYPE(_p)  (RTPKT_TO_OSPKT(_p)->cb[CB_OFF+37])
```
从 skb->cb[47] 读取报文类型（如 `RX_PPE_VALID`）。

**`PD_GET_WHNAT_ENABLE(pAd->physical_dev)`**:
- 宏：从 physical_dev 设备结构中读取 WHNAT 启用标志
- 属于 hardware control 层抽象

**`hc_get_chip_cap(pAd->hdev_ctrl)`**:
- 获取芯片能力结构体指针
- 检查 `cap->tkn_info.feature & TOKEN_RX` 判断是否支持 RX token

**返回值处理**:
- `RtmpOsPktProtocolAssign()` 无返回值
- `RtmpOsPktNatMagicTag()` 无返回值
- `ra_sw_nat_hook_rx(pRxPkt)` 返回值决定是否递交：
  - 非零：调用 `RtmpOsPktRcvHandle` 递交
  - 零：静默跳过（报文已被加速引擎消费）
- WHNAT 路径下 `ra_sw_nat_hook_rx` 返回值未检查

**异常路径**:
- `ra_sw_nat_hook_rx` 为空时整个 `if` 块跳过

---

### 调用链编号-7e: RtmpOsPktRcvHandle 最终递交

**入口**: `rt_linux.c:2533-2596`

**完整实现**:

```c
VOID RtmpOsPktRcvHandle(PNDIS_PACKET pNetPkt, VOID *napi)
{
    struct sk_buff *skb = RTPKT_TO_OSPKT(pNetPkt);
    PRTMP_ADAPTER pAd = NULL;
    struct tx_rx_ctl *tr_ctl;
    struct tr_counter *tr_cnt;

    GET_PAD_FROM_NET_DEV(pAd, GET_OS_PKT_NETDEV(pNetPkt));
    tr_ctl = &pAd->tr_ctl;
    tr_cnt = &tr_ctl->tr_cnt;

    WLAN_HOOK_CALL(WLAN_HOOK_RX_DRIVER_TO_OS, NULL, skb);

#ifdef CONFIG_CSO_SUPPORT
    if (pNetDev->features & NETIF_F_HW_CSUM) {
        if (RTMP_GET_TCP_CHKSUM_FAIL(pNetPkt))
            skb->ip_summed = CHECKSUM_NONE;
        else
            skb->ip_summed = CHECKSUM_UNNECESSARY;
    }
#endif

    tr_cnt->rx_to_os_cnt++;

    if (napi && in_serving_softirq())
        napi_gro_receive((struct napi_struct *)napi, skb);
    else
        netif_rx(skb);
}
```

**调用链**:
1. `WLAN_HOOK_CALL(WLAN_HOOK_RX_DRIVER_TO_OS, NULL, skb)` — 如果定义了 `RTMP_WLAN_HOOK_SUPPORT`，调用 `mt_wlan_hook_call` 外部钩子
2. `CONFIG_CSO_SUPPORT` — 若硬件支持校验和卸载，设置 `ip_summed`
3. `tr_cnt->rx_to_os_cnt++` — 统计计数器
4. `CONFIG_SPECIAL_RPS_SUPPORT` — 可选 RPS 哈希（负载均衡）
5. 最终递送：
   - NAPI 上下文中：`napi_gro_receive()`（支持 GRO 合并）
   - 非 NAPI 上下文：`netif_rx()`（标准接收）

**返回值处理**: 无返回值（void）

**内核边界**: `napi_gro_receive` 和 `netif_rx` 均为内核 API

---

## 调用链编号-8: 末段路径（无条件执行）

**入口**: `mt_data.c:514-530`

```c
#ifdef TRACELOG_TCP_PKT
    if (RTMPIsTcpAckPkt(pRxPkt))
        pAd->u4TcpRxAckCnt++;
#endif
#ifdef REDUCE_TCP_ACK_SUPPORT
    ReduceAckUpdateDataCnx(pAd, pRxPkt);
#endif
#ifdef PKTLOSS_CHK
    if (pAd->pktloss_chk.enable)
        pAd->pktloss_chk.pktloss_chk_handler(pAd, GET_OS_PKT_DATAPTR(pRxPkt),
                                              MAT_ETHER_HDR_LEN, 4, FALSE);
#endif
    RtmpOsPktProtocolAssign(pRxPkt);
    RtmpOsPktRcvHandle(pRxPkt, napi);
}
```

**此段仅在 CONFIG_FAST_NAT_SUPPORT 未定义或 ra_sw_nat_hook_rx 为 NULL 时执行**

### 无条件最终递送

最后两行（527-529）永远是最终出口：

```c
RtmpOsPktProtocolAssign(pRxPkt);   // eth_type_trans
RtmpOsPktRcvHandle(pRxPkt, napi);  // napi_gro_receive / netif_rx
```

### 条件编译尾处理

| 宏 | 函数/宏 | 作用 |
|---|---------|------|
| TRACELOG_TCP_PKT | `RTMPIsTcpAckPkt()` | 检测 TCP ACK 包 |
| REDUCE_TCP_ACK_SUPPORT | `ReduceAckUpdateDataCnx()` | TCP ACK 减少算法 |
| PKTLOSS_CHK | `pktloss_chk_handler` 函数指针 | 丢包检测回调 |

**外部边界**:
- `RTMPIsTcpAckPkt()` — 检测函数
- `ReduceAckUpdateDataCnx()` — TCP ACK 聚合
- `pktloss_chk.pktloss_chk_handler` — 函数指针

---

## 条件编译宏汇总

| 宏名称 | 位置 | 影响路径 | 当前配置 |
|--------|------|---------|---------|
| CONFIG_WIFI_PREFETCH_RXDATA | mt_data.c:363 | 预取数据 | 启用（Kernel≥3.5自动） |
| CONFIG_AP_SUPPORT | mt_data.c:367 | AP MAT 处理 | 启用 |
| APCLI_SUPPORT | mt_data.c:368 | AP Client | 视配置 |
| MAT_SUPPORT | mt_data.c:371,385 | MAT 引擎 | 视配置 |
| CONFIG_STA_SUPPORT | mt_data.c:381 | STA MAT 处理 | 视配置 |
| ETH_CONVERT_SUPPORT | mt_data.c:382 | 以太网转换 | 视配置 |
| IKANOS_VX_1X0 | mt_data.c:397 | Ikanos VDSL | **未定义（不编译）** |
| INF_PPA_SUPPORT | mt_data.c:403 | Infineon PPA | **未定义（不编译）** |
| CONFIG_RT2880_BRIDGING_ONLY | mt_data.c:436 | 桥接标记 | 视配置 |
| CONFIG_RA_CLASSIFIER | mt_data.c:439 | HW 分类器 | 视配置 |
| CONFIG_RA_CLASSIFIER_MODULE | mt_data.c:439 | HW 分类器模块 | 视配置 |
| DYNAMIC_VLAN_SUPPORT | mt_data.c:444 | VLAN 插入 | 视配置 |
| CONFIG_FAST_NAT_SUPPORT | mt_data.c:484 | 快速 NAT | **关键路径** |
| WHNAT_SUPPORT | mt_data.c:486 | WHNAT RX | 视配置 |
| PKTLOSS_CHK | mt_data.c:493,523 | 丢包检测 | 视配置 |
| TRACELOG_TCP_PKT | mt_data.c:514 | TCP 日志 | 视配置 |
| REDUCE_TCP_ACK_SUPPORT | mt_data.c:520 | TCP ACK 减少 | 视配置 |

---

## 数据流示意图

```
announce_802_3_packet (mt_data.c:345)
  │
  ├─ MEM_DBG_PKT_FREE_INC (rtmp_comm.h:291)
  │
  ├─ [CONFIG_WIFI_PREFETCH_RXDATA] prefetch(GET_OS_PKT_DATAPTR) (rt_linux.h:931)
  │
  ├─ [AP + APCLI + MAT] → MATPktRxNeedConvert + MATEngineRxHandle (有源码)
  │
  ├─ [STA + ETH_CONVERT + MAT] → MATPktRxNeedConvert + MATEngineRxHandle (有源码)
  │
  ├─ [IKANOS_VX_1X0] → IKANOS_DataFrameRx (不编译)
  │
  ├─ [INF_PPA_SUPPORT] → ppa_hook / process_nbns_packet (不编译)
  │
  └─ 主路径:
      ├─ [CONFIG_RT2880_BRIDGING_ONLY] PACKET_CB_ASSIGN (skb->cb[32]=0xa8)
      ├─ [RA_CLASSIFIER] ra_classifier_hook_rx
      ├─ [DYNAMIC_VLAN] 查找 WCID → entry_get → VLAN 标签插入
      ├─ [FAST_NAT] ra_sw_nat_hook_rx
      │   ├─ 子路径 A (非 WHNAT): RtmpOsPktNatMagicTag → ra_sw_nat_hook_rx
      │   └─ 子路径 B (WHNAT): RTMP_GET_PACKET_TYPE==RX_PPE_VALID
      └─ 最终递交:
          ├─ RtmpOsPktProtocolAssign (rt_linux.c:2471) → eth_type_trans()
          └─ RtmpOsPktRcvHandle (rt_linux.c:2533)
              ├─ WLAN_HOOK_CALL
              ├─ [CSO] ip_summed
              └─ napi_gro_receive / netif_rx
```

---

## 已追踪函数的实现位置总表

| 函数/宏 | 定义位置 | 类型 | 备注 |
|---------|---------|------|------|
| MEM_DBG_PKT_FREE_INC | rtmp_comm.h:291-299 | 宏 | MEM_ALLOC_INFO_SUPPORT 门控 |
| GET_OS_PKT_DATAPTR | rt_linux.h:931-932 | 宏 | skb->data |
| RTPKT_TO_OSPKT | rt_linux.h:928 | 宏 | 类型转换 |
| RtmpOsPktNetDevGet | rt_linux.c:2652 | 函数 | skb->dev |
| RTMP_MATPktRxNeedConvert | rtmp_os.h:126-127 | 宏→MAT函数 | **有源码** MAT 模块 |
| RTMP_MATEngineRxHandle | rtmp_os.h:128-129 | 宏→MAT函数 | **有源码** MAT 模块 |
| IKANOS_DataFrameRx | N/A | N/A | **外部边界** Ikanos 平台 |
| ppa_hook_directpath_send_fn | <net/ifx_ppa_hook.h> | 函数指针 | **外部边界** Infineon PPA |
| process_nbns_packet | N/A | N/A | **外部边界** |
| RtmpOsPktProtocolAssign | rt_linux.c:2471-2476 | 函数 | eth_type_trans() |
| RtmpOsPktRcvHandle | rt_linux.c:2533-2596 | 函数 | napi_gro_receive/netif_rx |
| RtmpOsPktNatMagicTag | rt_linux.c:2714-2719 | 函数 | FOE_MAGIC_WLAN |
| ra_classifier_hook_rx | rt_linux.h (extern) | 函数指针 | **外部边界** 分类器模块 |
| ra_sw_nat_hook_rx | rt_linux.h:1054 (extern) | 函数指针 | **外部边界** 快速 NAT 模块 |
| RTMP_GET_PACKET_WCID | pkt_meta.h:315-316 | 宏 | skb->cb[34] as UINT16 |
| RTMP_GET_PACKET_TYPE | pkt_meta.h:456-457 | 宏 | skb->cb[47] |
| VALID_UCAST_ENTRY_WCID | rtmp_def.h:724-725 | 宏 | WCID < 硬件上限 |
| entry_get | mgmt_entrytb.c:4190-4194 | INLINE 函数 | MacTab->Content[wcid] |
| PACKET_CB_ASSIGN | rt_drv.h:517-519 | 宏 | skb->cb[CB_OFF+offset] |
| GET_OS_PKT_NETDEV | rt_linux.h:959-960 | 宏 | skb->dev |
| IF_DEV_CONFIG_OPMODE_ON_AP | rtmp_comm.h:357 | 宏 | 检查 OpMode |
| IF_DEV_CONFIG_OPMODE_ON_STA | rtmp_comm.h:358 | 宏 | 检查 OpMode |

---

## 静默消耗点汇总

| 位置 | 消耗内容 | 风险 |
|------|---------|------|
| mt_data.c:360 | pAd/pPacket 为空时静默返回 | 误用时无日志 |
| mt_data.c:375 | MATEngineRxHandle 返回值未检查 | MAT 处理失败无感知 |
| mt_data.c:389 | MATEngineRxHandle 返回值未检查 | 同上 |
| mt_data.c:420-425 | process_nbns_packet <0 时 dev_kfree_skb_any 释放无日志 | PPA 错误静默丢弃 |
| mt_data.c:442 | ra_classifier_hook_rx 返回值未检查 | 分类失败无感知 |
| mt_data.c:506 | ra_sw_nat_hook_rx 返回值在 WHNAT 路径未检查 | PPE 处理失败无感知 |
| mt_data.c:508 | RtmpOsPktRcvHandle 始终被调用（即使 PPE 失败） | 重复递交风险 |

---

## 符号边界总表（EXPORT_SYMBOL 级别）

`announce_802_3_packet` 函数本身**未导出**（无 EXPORT_SYMBOL），是内部调用函数。它在驱动内的调用点可通过搜索 `announce_802_3_packet(` 找到。

相邻的 EXPORT_SYMBOL 参考：
- `mt_linux.c:54` — `mt_rcu_read_lock()` 导出
- `mt_linux.c:60` — `mt_rcu_read_unlock()` 导出
- `mt_linux.c:67` — `mt_pci_walk_bus()` 导出

---

## 未在本仓库实现的外部边界函数

| 函数名 | 推断所在模块 | 推断依据 |
|--------|------------|---------|
| MATPktRxNeedConvert | `mt_wifi` 闭源 MAT 模块 | mat.h 声明，仓库无定义 |
| MATEngineRxHandle | `mt_wifi` 闭源 MAT 模块 | mat.h 声明，仓库无定义 |
| IKANOS_DataFrameRx | Lantiq/Ikanos VDSL 平台驱动 | 名称前缀 IKANOS |
| ppa_hook_directpath_send_fn | Infineon PPA 内核模块 | INF_PPA_SUPPORT 路径 |
| process_nbns_packet | Infineon PPA 内核模块 | 同上 |
| ra_classifier_hook_rx | Ralink HW 分类器模块 | CONFIG_RA_CLASSIFIER |
| ra_sw_nat_hook_rx | MTK PPE 快速 NAT 模块 | CONFIG_FAST_NAT_SUPPORT |
| ReduceAckUpdateDataCnx | cmm_tcprack.h (REDUCE_TCP_ACK_SUPPORT) | include 路径 |
| RTMPIsTcpAckPkt | cmm_tcprack.h (TRACELOG_TCP_PKT) | include 路径 |
