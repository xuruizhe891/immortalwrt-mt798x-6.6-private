# 全链追溯报告：`wlan_event.c`

> 追溯日期：2026-07-11
> 目标文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/wlanif/wlan_event.c`
> 代码性质：MediaTek SDK（Ralink NDIS 架构，源自 TP-LINK TPWD，有 VxWorks 痕迹）

---

## 一、文件概况

- **行数**：177 行
- **函数数**：2 个（`_checksum` 静态、`wlan_eventIndicate` 导出）
- **作者/时间**：zhengxinggu (2011/01/14)，yangyang (2014/07/25) 移植到 MTK
- **功能**：将 wifi 事件（WPS/EAP/ProbeReq 等）封装为 UDP 报文，通过内核网络栈注入到本机用户空间守护进程（wlanApp）

---

## 二、逐行追溯（0–177）

### 第 1–17 行：文件头注释

- TP-LINK 版权，2011 年创建，2014 年移植到 MTK 驱动。
- 原始来源是 **TPWD**（TP-LINK Wireless Daemon）项目，后适配到 Ralink/MediaTek 平台。

### 第 18–19 行：头文件包含

| 头文件 | 路径 | 说明 |
|--------|------|------|
| `wlanif/wlan_headers.h` | `include/wlanif/wlan_headers.h` | wlanif 层统一头文件聚合器 |
| `rt_config.h` | `include/rt_config.h` | Ralink OS 抽象层，460 行，聚合所有驱动头文件 |

**wlan_headers.h 递归包含链**：
```
wlan_headers.h
├── wlan_common.h      → 基础类型、字节序、UNIT 枚举、MAC 地址长度
├── wlan_exdep.h       → OS 抽象（malloc/free/memcpy → VxWorks/BSD 函数）
├── wlan_opts.h        → 配置常量（OS_EVENT_PORT=1060 等）
├── wlan_debug.h       → DBG_ERR/DBG_INFO/ASSERT 调试宏
├── wlan_event.h       → struct wlan_event_msg, MAGIC_HI/LO
├── wlan_if.h          → 接口声明（os_wlanIoctlEx 等）
├── wlan_8023.h        → ethernet/IP/UDP 头结构体
└── wlan_ioctl.h       → ioctl 命令定义
```

---

### 第 21–40 行：`_checksum()` — 静态 IP 校验和函数

```
static UINT16 _checksum(UINT16 *buf, UINT32 len)
```

- **位置**：本文件，静态函数，不导出
- **算法**：标准 Internet checksum（RFC 1071）
  1. 按 16-bit 字累加（大端）
  2. 若剩余 1 字节，用 `LE16_TO_CPU` 转换后累加
  3. 将高 16 位折叠到低 16 位（`cksum = (cksum>>16) + (cksum & 0xffff)`）
  4. 再折叠一次进位
  5. 返回 `~cksum`（取反）
- **调用方**：第 121 行，计算 IP 头校验和
- **依赖**：
  - `LE16_TO_CPU` → `wlan_common.h:192`（小端序时恒等，大端序时 SWAP16）

---

### 第 42–43 行：`wlan_eventIndicate()` 函数声明

```c
STATUS wlan_eventIndicate(void *pAdSrc, void *wdevSrc, UINT8 *macaddr,
                          UINT32 msg, UINT8 *data, UINT32 len)
```

- **STATUS** → `int`（Ralink NDIS 标准返回类型）
- **参数**：
  - `pAdSrc`：`RTMP_ADAPTER *` 驱动全局适配器对象
  - `wdevSrc`：`struct wifi_dev *` 无线虚拟设备
  - `macaddr`：源 MAC 地址（事件来源 STA）
  - `msg`：事件类型（WLAN_MSG_EAP=0 … WLAN_MSG_NEWSTA 等）
  - `data`/`len`：事件负载数据
- **声明位置**：`include/wlanif/wlan_event.h:94`

---

### 第 44–59 行：局部变量定义

| 变量 | 类型 | 用途 |
|------|------|------|
| `pAd` | `RTMP_ADAPTER *` | 强制转换 pAdSrc |
| `wdev` | `struct wifi_dev *` | 强制转换 wdevSrc |
| `tmpBuf` | `UINT8 *` | 报文构造缓冲区 |
| `pPacket` | `PNDIS_PACKET` | NDIS 网络报文（void *） |
| `eth` | `struct ethernet_header *` | 以太头指针 |
| `ip` | `struct ip_header *` | IP 头指针 |
| `udp` | `struct udp_header *` | UDP 头指针 |
| `event` | `struct wlan_event_msg *` | 事件消息体指针 |
| `ulen` | `UINT16` | 总报文长度 = len + UDP头 + event头 + 以太头 + IP头 |
| `lanMac` | `UINT8[6]` | 静态变量，缓存本机 LAN MAC |
| `lanMacValid` | `BOOL` | 静态变量，lanMac 是否已获取 |
| `devno` | `UINT32` | 物理设备号（2G/5G） |
| `unit` | `UINT32` | VAP 单元号 |
| `vapUnit` | `UINT32` | VAP 单元复合值 |

**核心结构体定义位置**：

- `struct wifi_dev` → `include/rtmp.h:2459`（13505 行的大文件）
  - 关键字段：`if_dev`(PNET_DEV), `func_idx`(CHAR), `PhyMode`(USHORT), `wdev_type`(UINT32)
- `struct ethernet_header` → `include/wlanif/wlan_8023.h:34`
- `struct ip_header` → `include/wlanif/wlan_8023.h:44`
- `struct udp_header` → `include/wlanif/wlan_8023.h:62`
- `struct wlan_event_msg` → `include/wlanif/wlan_event.h:81`
- `PNDIS_PACKET` → `include/os/rt_none.h:350`（`typedef void *`）

**`struct wlan_event_msg` 布局**（24 字节 packed）：
```
Offset  Field     Size  Description
0       magicHi   4     0x7F54502D
4       magicLo   4     0x4C494E4B
8       devno     1     物理设备号
9       unit      1     VAP 单元索引
10      type      1     消息类型
11      val8      1     预留 8-bit 值
12      val32     4     预留 32-bit 值
16      val16     2     预留 16-bit 值
18      macaddr   6     源 MAC 地址
```

---

### 第 61–86 行：频段判断 & VAP 定位

```c
if (WMODE_CAP_2G(wdev->PhyMode))
    devno = WLAN_2G_PHY_DEV;
    for (unit = UNIT_2G_MAIN; unit <= UNIT_2G_MAX; unit++) { ... }
else
    devno = WLAN_5G_PHY_DEV;
    for (unit = UNIT_5G_MAIN; unit <= UNIT_5G_MAX; unit++) { ... }
```

**关键宏/枚举追溯**：

| 标识符 | 定义位置 | 值/含义 |
|--------|---------|---------|
| `WMODE_CAP_2G(x)` | `include/rtmp_def.h:309` | `(x) & (WMODE_B\|WMODE_G\|WMODE_GN\|WMODE_AX_24G\|WMODE_BE_24G)` |
| `WMODE_B` | `rtmp_def.h:286` | `1 << 1` |
| `WMODE_G` | `rtmp_def.h:287` | `1 << 2` |
| `WMODE_GN` | `rtmp_def.h:288` | `1 << 3` |
| `WMODE_AX_24G` | `rtmp_def.h:291` | `1 << 6` |
| `WMODE_BE_24G` | `rtmp_def.h:294` | `1 << 9` |
| `WLAN_2G_PHY_DEV` | **SDK 外部**（VxWorks NDIS） | 未在源码中定义，推测为 0 |
| `WLAN_5G_PHY_DEV` | **SDK 外部**（VxWorks NDIS） | 未在源码中定义，推测为 1 |
| `UNIT_2G_MAIN` | `include/wlanif/wlan_common.h:67` | `0` |
| `UNIT_2G_MAX` | `include/wlanif/wlan_common.h:71` | `= UNIT_2G_APC`（从上下文推测为 2，含 MAIN + GUESTNETWORK + APC） |
| `UNIT_5G_MAIN` | `include/wlanif/wlan_common.h:74` | `0` |
| `UNIT_5G_MAX` | `include/wlanif/wlan_common.h:77` | `= UNIT_5G_APC`（从上下文推测为 1，含 MAIN + APC） |
| `GET_VAP_UNIT(devno, unit)` | **SDK 外部** | 未在源码中定义，推测将(devno,unit)编码为复合 VAP ID |
| `IS_APVAP_UNIT(vapUnit)` | **SDK 外部** | 未在源码中定义，判断是否为 AP VAP |
| `IS_STAVAP_UNIT(vapUnit)` | **SDK 外部** | 未在源码中定义，判断是否为 STA VAP |
| `GET_VAP_IDX(vapUnit)` | **SDK 外部** | 未在源码中定义，从复合 VAP ID 提取索引 |
| `WDEV_WITH_BCN_ABILITY(wdev)` | `include/rtmp.h:2188` | `wdev->wdev_type ∈ {WDEV_TYPE_AP, WDEV_TYPE_GO, WDEV_TYPE_MESH, WDEV_TYPE_ADHOC}` |

**逻辑说明**：遍历所有 VAP 单元，找到跟当前 wdev 匹配的 unit：
- AP VAP + 有 beacon 能力 → 匹配
- STA VAP + 无 beacon 能力 → 匹配
- 匹配依据 `GET_VAP_IDX(vapUnit) == wdev->func_idx`

**分析结论**：这段循环是 **从 wdev 反向查找 VAP unit 编号**，因为后面 `event->unit = unit` 需要填入正确的 unit 值给用户空间守护进程识别。注意这个循环遍历范围很小（2G 最多 3 个，5G 最多 2 个）。

**注意**：所有这些 `WLAN_2G_PHY_DEV`/`GET_VAP_UNIT`/`IS_APVAP_UNIT` 等宏在源码树中**无定义**。它们来自 VxWorks NDIS SDK（`vxWorks.h`/`netBufLib.h`），属于外部预编译库接口。这是本文件追溯的唯一"断链"点。

---

### 第 88–96 行：获取 LAN MAC 地址

```c
if (!lanMacValid) {
    if (OK != macGet(lanMac, MAC_ADDR_SIZE, OS_LAN_UNIT)) {
        DBG_ERR("lan mac get failure\n");
        return ERROR;
    }
    lanMacValid = TRUE;
}
```

| 标识符 | 定义位置 | 值/含义 |
|--------|---------|---------|
| `macGet()` | **SDK 外部** | VxWorks/NDIS 函数，获取本机 MAC |
| `MAC_ADDR_SIZE` | `include/wlanif/wlan_exdep.h:12` | `6` |
| `OS_LAN_UNIT` | `include/wlanif/wlan_exdep.h:14` | `0` |
| `DBG_ERR()` | `include/wlanif/wlan_debug.h:68` | 调试输出宏（`TPWD_PRINT(WL_DBG_ERROR, ...)`） |
| `OK`/`ERROR` | Ralink NDIS 标准 | `0` / `-1`（典型值） |

**静态变量** `lanMac[6]` 和 `lanMacValid` 是函数级 static，**第一次调用时获取并缓存**，后续直接复用。

---

### 第 98–109 行：分配缓冲区 & 指针布局

```c
tmpBuf = OS_MALLOC(ulen);
eth = tmpBuf;
ip  = eth + 1;    // 跳过 sizeof(struct ethernet_header)
udp = ip + 1;     // 跳过 sizeof(struct ip_header)
event = udp + 1;  // 跳过 sizeof(struct udp_header)
```

- `OS_MALLOC` → `include/wlanif/wlan_exdep.h:43` → `malloc(size)`
- `ulen` 计算（第 53 行）：`len + sizeof(udp_header) + sizeof(wlan_event_msg) + sizeof(ethernet_header) + sizeof(ip_header)`

**报文内存布局**：
```
┌─────────────────────┐ ← tmpBuf
│ ethernet_header (14B)│ ← eth
├─────────────────────┤
│ ip_header (20B)      │ ← ip
├─────────────────────┤
│ udp_header (8B)      │ ← udp
├─────────────────────┤
│ wlan_event_msg (24B) │ ← event
├─────────────────────┤
│ event payload (len B)│ ← event + 1
└─────────────────────┘
```

---

### 第 111–113 行：填充以太头

```c
MAC_ADDR_COPY(eth->daddr, lanMac);     // 目的 MAC = 本机 LAN MAC
MAC_ADDR_COPY(eth->saddr, macaddr);    // 源 MAC = 事件源 STA MAC
eth->type = CPU_TO_BE16(ETHERTYPE_IP); // 类型 = IP (0x0800)
```

- `MAC_ADDR_COPY` → `wlan_exdep.h:54` → `memcpy(dst, src, 6)`
- `CPU_TO_BE16(x)` → `wlan_common.h:184`（小端 CPU 时 `SWAP16(x)`，大端时恒等）
- `ETHERTYPE_IP` → 内核标准定义（0x0800）

---

### 第 115–121 行：填充 IP 头

```c
OS_MEMZERO(ip, sizeof(struct ip_header));  // memset(ip, 0, 20)
ip->ver = 0x45;                             // IPv4 + IHL=5 (20字节)
ip->len = CPU_TO_BE16(ulen - sizeof(ethernet_header));
ip->ttl = 64;
ip->proto = IP_PROTO_UDP;                  // 0x11
ip->daddr = 0x00000000;                    // 目的 IP = 0.0.0.0 (未设置源IP)
ip->check = _checksum((UINT16 *)ip, sizeof(struct ip_header));
```

- `ip->ver = 0x45`：高 4bit 版本=4，低 4bit IHL=5（20 字节，无选项）
- `ip->saddr` 未显式设置（被 memset 清零）
- `ip->check` 调用本文件的 `_checksum()`

---

### 第 123–126 行：填充 UDP 头

```c
udp->sport = CPU_TO_BE16(OS_EVENT_PORT);   // 1060
udp->dport = CPU_TO_BE16(OS_EVENT_PORT);   // 1060
udp->ulen  = CPU_TO_BE16(IP总长 - IP头长); // UDP数据报长度
udp->sum   = 0;                             // 不校验
```

- `OS_EVENT_PORT` → `include/wlanif/wlan_opts.h:89` → **`1060`**

---

### 第 128–145 行：填充事件消息头

```c
event->magicHi = CPU_TO_BE32(MAGIC_HI);    // 0x7F54502D
event->magicLo = CPU_TO_BE32(MAGIC_LO);    // 0x4C494E4B
event->devno = devno;                       // 物理设备号（0=2G, 1=5G）
event->unit  = unit;                        // VAP 单元号
event->type  = msg;                         // 事件类型（WLAN_MSG_xxx）
event->val8  = 0;
event->val32 = 0;
MAC_ADDR_COPY(event->macaddr, macaddr);     // 源 MAC
if (data) OS_MEMCPY(event + 1, data, len);  // 事件负载
```

- `MAGIC_HI` → `include/wlanif/wlan_event.h:22` → **`0x7F54502D`**（ASCII: `~TP-`）
- `MAGIC_LO` → `include/wlanif/wlan_event.h:23` → **`0x4C494E4B`**（ASCII: `LINK`）
  - 合起来是 `~TP-LINK`，TP-LINK 协议魔数

**事件类型枚举**（`wlan_event.h:32-71`）：
```
WLAN_MSG_EAP=0, WLAN_MSG_EAPID=1, WLAN_MSG_WPS=2, WLAN_MSG_PROBREQ=3,
WLAN_MSG_START_MFG=0x80, WLAN_MSG_STOP_MFG, ..., WLAN_MSG_NEWSTA
```

---

### 第 147–153 行：分配 NDIS 报文 & 错误处理

```c
pPacket = (PNDIS_PACKET)RtmpVxNetTupleGet(
    pAd->net_dev->pNetPool, 1024, M_DONTWAIT, MT_DATA, 1);
if (NULL == pPacket) {
    DBG_ERR("can't get a mblk from net tuple!\n");
    OS_FREE(tmpBuf);
    return ERROR;
}
```

- `RtmpVxNetTupleGet()` → **SDK 外部**（VxWorks netBufLib）
  - 参数 1: `pAd->net_dev->pNetPool` — VxWorks 网络缓冲池
  - 参数 2: `1024` — 申请大小
  - 参数 3: `M_DONTWAIT` — 不等待标志
  - 参数 4: `MT_DATA` — 报文类型标志
  - 返回值: `M_BLK_ID`（VxWorks mBlk，强制转型为 `PNDIS_PACKET`）
- `OS_FREE` → `wlan_exdep.h:44` → `free(addr)`

---

### 第 155–159 行：报文数据操作

```c
NdisZeroMemory(GET_OS_PKT_DATAPTR(pPacket), 1024);
GET_OS_PKT_DATAPTR(pPacket) += 90;                 // 头部预留 90 字节
NdisMoveMemory(GET_OS_PKT_DATAPTR(pPacket), tmpBuf, ulen);
GET_OS_PKT_LEN(pPacket) = ulen;
```

**宏追溯**：

| 宏 | 定义位置 | 展开（rt_none.h 环境） |
|----|---------|----------------------|
| `NdisZeroMemory(dst, len)` | `rt_none.h:711` | `memset(dst, 0, len)` |
| `NdisMoveMemory(dst, src, len)` | `rt_none.h:707` | `memmove(dst, src, len)` |
| `GET_OS_PKT_DATAPTR(pkt)` | `rt_none.h:1075` | `((WF_PKT_T *)(pkt))->data` |
| `GET_OS_PKT_LEN(pkt)` | `rt_none.h:1080` | `((WF_PKT_T *)(pkt))->len` |

- **`WF_PKT_T`** = `struct net_pkt_blk`（定义在 `os/none_wfpkt.h:98`）
  - `data`：uint8_t * — 当前数据指针
  - `len`：uint16_t — 数据长度
  - `head`：uint8_t * — 缓冲区起始

**关键理解**：`GET_OS_PKT_DATAPTR(pPacket) += 90` 将 data 指针后移 90 字节，为更低层协议头（802.11 MAC 头等）预留空间。这是典型 NDIS 驱动做法——填充完整以太/IP/UDP/事件包后，从 data 指针处开始拷贝，data 指针前面留空给无线层填充 802.11 头。

**注意**：代码在 `rt_none.h` 环境中编译时，`GET_OS_PKT_DATAPTR(pPacket)` 是 `pPacket->data`（WF_PKT_T 的字段），这个赋值修改的是结构体成员，是合理的。

---

### 第 161–169 行：设置 M_BLK 标志

```c
((M_BLK_ID)pPacket)->mBlkPktHdr.len = ulen;
if (devno == WLAN_2G_PHY_DEV)
    ((M_BLK_ID)pPacket)->mBlkHdr.mFlags |= M_WIRELESS | M_PKTHDR;
else
    ((M_BLK_ID)pPacket)->mBlkHdr.mFlags |= M_WIRELESS_5G | M_PKTHDR;
```

- `M_BLK_ID` → **SDK 外部**（VxWorks `netBufLib.h`）— mBlk 结构体指针
- `mBlkPktHdr.len` — mBlk 的报文长度字段
- `mBlkHdr.mFlags` — mBlk 标志位
  - `M_WIRELESS` / `M_WIRELESS_5G` — 标识无线报文频段
  - `M_PKTHDR` — 标识为完整包（含协议头）
- 这些是 VxWorks mBlk 标准字段，在内核协议栈分发时用于识别

**两层抽象并存**：同一 `pPacket` 被同时当作 `PNDIS_PACKET`（= `void *` = `WF_PKT_T *`）和 `M_BLK_ID`（VxWorks mBlk）使用，说明 NDIS 报文底层实际上就是 VxWorks mBlk。

---

### 第 171–172 行：注入内核协议栈

```c
if ((wdev->func_idx >= 0) && (wdev->func_idx < MAX_BEACON_NUM))
    END_RCV_RTN_CALL(pAd->ApCfg.MBSSID[wdev->func_idx].wdev.if_dev, pPacket);
```

- `MAX_BEACON_NUM` → `include/rtmp_def.h:594` → `8`（未定义 `MBSS_SUPPORT` 时）或 `16`
- `END_RCV_RTN_CALL(dev, pkt)` → **SDK 外部**（VxWorks NDIS）
  - 功能：将报文注入到指定网络设备的接收路径
  - 相当于 Linux 的 `netif_rx()` 或 `dev_queue_xmit()` 的接收侧
- `pAd->ApCfg.MBSSID[wdev->func_idx].wdev.if_dev` 是目标 VAP 的网络设备结构体

**效果**：报文从无线驱动内部构造 → 伪装成从本机网络设备收到的包 → 注入内核协议栈 → 经 UDP 分发 → 到达监听 1060 端口的用户空间进程。

---

### 第 174–177 行：释放 & 返回

```c
OS_FREE(tmpBuf);
return OK;
```

---

## 三、被调函数汇总表

| 被调函数/宏 | 定义位置 | 在源码中可追溯？ | 说明 |
|------------|---------|:--------------:|------|
| `_checksum()` | **本文件**第 21 行 | ✔ | IP 校验和，RFC 1071 |
| `WMODE_CAP_2G()` | `include/rtmp_def.h:309` | ✔ | 判断是否为 2G 频段 |
| `WLAN_2G_PHY_DEV` | **SDK 外部** | ✘ | VxWorks NDIS，推测 0 |
| `WLAN_5G_PHY_DEV` | **SDK 外部** | ✘ | VxWorks NDIS，推测 1 |
| `UNIT_2G_MAIN/MAX` | `wlan_common.h:67-71` | ✔ | 2G VAP 单元枚举 |
| `UNIT_5G_MAIN/MAX` | `wlan_common.h:74-77` | ✔ | 5G VAP 单元枚举 |
| `GET_VAP_UNIT()` | **SDK 外部** | ✘ | 复合 VAP ID 编码 |
| `IS_APVAP_UNIT()` | **SDK 外部** | ✘ | AP VAP 判断 |
| `IS_STAVAP_UNIT()` | **SDK 外部** | ✘ | STA VAP 判断 |
| `GET_VAP_IDX()` | **SDK 外部** | ✘ | VAP 索引提取 |
| `WDEV_WITH_BCN_ABILITY()` | `include/rtmp.h:2188` | ✔ | 是否有 beacon 发送能力 |
| `macGet()` | **SDK 外部** | ✘ | VxWorks/NDIS 获取 MAC |
| `OS_MALLOC` | `wlan_exdep.h:43` | ✔ | `malloc()` |
| `OS_FREE` | `wlan_exdep.h:44` | ✔ | `free()` |
| `OS_MEMCPY` | `wlan_exdep.h:46` | ✔ | `memcpy()` |
| `OS_MEMZERO` | `wlan_exdep.h:47` | ✔ | `memset(,0,)` |
| `MAC_ADDR_COPY` | `wlan_exdep.h:54` | ✔ | `memcpy(dst,src,6)` |
| `CPU_TO_BE16/32` | `wlan_common.h:183-184` | ✔ | 主机序转大端序 |
| `LE16_TO_CPU` | `wlan_common.h:192` | ✔ | 小端序转主机序 |
| `NdisMoveMemory` | `os/rt_none.h:707` | ✔ | `memmove()` |
| `NdisZeroMemory` | `os/rt_none.h:711` | ✔ | `memset(,0,)` |
| `GET_OS_PKT_DATAPTR` | `os/rt_none.h:1075` | ✔ | `((WF_PKT_T *)p)->data` |
| `GET_OS_PKT_LEN` | `os/rt_none.h:1080` | ✔ | `((WF_PKT_T *)p)->len` |
| `DBG_ERR` | `wlan_debug.h:68` | ✔ | 调试错误输出 |
| `ASSERT` | `wlan_debug.h:88` | ✔ | `OS_ASSERT(x)` |
| `RtmpVxNetTupleGet()` | **SDK 外部** | ✘ | VxWorks 缓冲池分配 |
| `END_RCV_RTN_CALL()` | **SDK 外部** | ✘ | 报文注入内核协议栈 |
| `M_BLK_ID` | **SDK 外部** | ✘ | VxWorks mBlk 类型 |
| `M_WIRELESS` | **SDK 外部** | ✘ | mBlk 标志位 |
| `M_WIRELESS_5G` | **SDK 外部** | ✘ | mBlk 标志位 |
| `M_PKTHDR` | **SDK 外部** | ✘ | mBlk 标志位 |

---

## 四、数据结构依赖图

```
wlan_eventIndicate()
├── 参数: RTMP_ADAPTER, wifi_dev, macaddr, msg, data, len
│
├── [1] 频段判断
│   ├── wifi_dev.PhyMode → WMODE_CAP_2G() → 2G/5G
│   └── 循环遍历 UNIT_xx_MAIN..MAX, 匹配 wdev->func_idx
│
├── [2] MAC 获取
│   └── macGet(lanMac, 6, 0) [VxWorks SDK]
│
├── [3] 报文构造 (tmpBuf)
│   ├── OS_MALLOC(ulen) → malloc()
│   ├── struct ethernet_header (daddr=lanMac, saddr=macaddr, type=IP)
│   ├── struct ip_header (ver=0x45, len, ttl=64, proto=UDP, daddr=0)
│   │   └── _checksum() [本文件]
│   ├── struct udp_header (port=1060, sum=0)
│   └── struct wlan_event_msg (magic=~TP-LINK, devno, unit, type, macaddr)
│       └── OS_MEMCPY(event+1, data, len)  [如果data非空]
│
├── [4] NDIS 报文分配
│   └── RtmpVxNetTupleGet(pNetPool, 1024, ...) [VxWorks SDK]
│       → PNDIS_PACKET (= void* = WF_PKT_T* = M_BLK_ID)
│
├── [5] 报文数据搬运
│   ├── NdisZeroMemory(data, 1024) → memset()
│   ├── GET_OS_PKT_DATAPTR += 90  [预留无线头空间]
│   ├── NdisMoveMemory(data, tmpBuf, ulen) → memmove()
│   └── GET_OS_PKT_LEN = ulen
│
├── [6] M_BLK 标志设置
│   ├── mBlkPktHdr.len = ulen
│   └── mBlkHdr.mFlags |= M_WIRELESS[_5G] | M_PKTHDR
│
├── [7] 注入内核协议栈
│   └── END_RCV_RTN_CALL(if_dev, pPacket) [VxWorks SDK]
│
└── [8] OS_FREE(tmpBuf) → free()
```

---

## 五、总结

### 功能本质

`wlan_eventIndicate` 是一个**用户态事件通知机制**的内核侧实现。它将 Wi-Fi 事件（EAP 帧、WPS 按钮、ProbeReq 等）封装为 UDP 报文，目的端口 **1060**，目的 MAC 为本机 LAN MAC，通过 VxWorks NDIS 内核接口注入网络栈，最终被用户空间的 `wlanApp` 守护进程接收处理。

### 协议格式（UDP payload，端口 1060）

```
bytes 0-3:   magicHi = 0x7F54502D   "~TP-"
bytes 4-7:   magicLo = 0x4C494E4B   "LINK"
bytes 8:     devno  (0=2G, 1=5G)
bytes 9:     unit   (VAP 索引)
bytes 10:    type   (WLAN_MSG_xxx)
bytes 11:    val8   (保留)
bytes 12-15: val32  (保留)
bytes 16-17: val16  (保留)
bytes 18-23: macaddr (源 STA MAC)
bytes 24+:   payload (事件特定数据)
```

### 不可追溯的外部依赖（断链点）

| 外部接口 | 所属 SDK | 推测实现 |
|---------|---------|---------|
| `WLAN_2G_PHY_DEV` / `WLAN_5G_PHY_DEV` | VxWorks NDIS | 常量 0/1 |
| `GET_VAP_UNIT(devno, unit)` | TP-LINK/MTK 私有 | 位编码宏 |
| `IS_APVAP_UNIT()` / `IS_STAVAP_UNIT()` | TP-LINK/MTK 私有 | 位测试宏 |
| `GET_VAP_IDX()` | TP-LINK/MTK 私有 | 位提取宏 |
| `macGet()` | VxWorks NDIS | 获取本机 MAC |
| `RtmpVxNetTupleGet()` | VxWorks netBufLib | mBlk 分配 |
| `END_RCV_RTN_CALL()` | VxWorks NDIS | 报文注入 |
| `M_BLK_ID` / `M_BLK` / `mBlkPktHdr` / `mBlkHdr` | VxWorks netBufLib | mBlk 结构体 |
| `M_WIRELESS` / `M_WIRELESS_5G` / `M_PKTHDR` | VxWorks netBufLib | 标志位常量 |

这些外部接口来自 VxWorks NDIS SDK（`vxWorks.h` / `netBufLib.h`），MediaTek SDK 以预编译库形式提供，源码不在本仓库中。

### 架构特点

- **NDIS 隐含的双面性**：代码中 PNDIS_PACKET 同时被当作 `WF_PKT_T *`（none OS 层）和 `M_BLK_ID`（VxWorks mBlk）操作，说明不同编译目标下同一个指针指向不同结构体。MTK 用 `rt_none.h` 模拟了部分 VxWorks NDIS 接口。
- **TP-LINK 协议遗产**：`~TP-LINK` 魔数是 TP-LINK 专有协议，2011 年源自 TPWD 项目，2014 年移植到 MTK 平台后保留至今。
- **报文预留 90 字节**：第 156 行的 `data += 90` 是为 802.11 MAC/聚合头预留的空间，具体数值对应最大 802.11n/AC 头开销。
