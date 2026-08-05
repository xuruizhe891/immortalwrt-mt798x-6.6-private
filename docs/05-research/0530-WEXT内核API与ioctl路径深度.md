# WEXT 内核 API 与 ioctl 路径深度

> **核心事实：这个仓库的 WiFi 驱动配置接口是纯 WEXT（Wireless Extensions），不是 cfg80211/nl80211。所有 iwpriv 命令都走 WEXT 路径，不走 cfg80211 路径。**
>
> 本文档详细描述 WEXT 路径的内核 API、数据结构、调用链和文件索引。
>
> 源码验证日期：2026-07-11
> 驱动路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/`
> 内核 WE 版本：WIRELESS_EXT >= 12，`CONFIG_WEXT_PRIV` 已启用
> cfg80211：**未启用**（`CONFIG_MTK_WIFI7_CFG80211_SUPPORT` 未设置）

---

## 1. 架构总览

驱动中存在 **两套 ioctl 分发机制**，它们相互嵌套形成双分派（double-dispatch）模式：

| 层级 | 接口 | 注册位置 | 函数 |
|------|------|----------|------|
| **L1: net_device_ops** | `.ndo_do_ioctl` | `mt_data.c:586`, `rt_main_dev.c:580` | `rt28xx_ioctl()` |
| **L2: wireless_handlers** | `.standard[]` / `.private[]` | `rt_main_dev.c:290/298`（接口 open 时设置） | AP: `ap_iw_handler` / STA: `rt_handler[]` 中各独立函数 |
| **L3: wdev_ops** | `.ioctl` | `ap_data.c:5381` / `sta_data.c:2378` | AP: `rt28xx_ap_ioctl()` / STA: `rt28xx_sta_ioctl()` |
| **L4: 内部处理** | `RTMP_AP_IoctlHandle` / `RTMP_STA_IoctlHandle` / 直接调用 | `ap/ap_cfg.c:24686` / `sta_ioctl.c` | 参数解析、硬件操作 |

### 双分派的关键交互

```
kernel wext_ioctl_dispatch()
  │
  ├─ 如果 dev->wireless_handlers 存在（WE >= 12 时总是存在）
  │    └─→ wireless_handlers.standard[cmd] 或 .private[idx]
  │         └─→ (AP) ap_iw_handler()
  │              └─→ dev->netdev_ops->ndo_do_ioctl()  ──→ rt28xx_ioctl()
  │                                                          └─→ ops->ioctl()  ──→ rt28xx_ap_ioctl()
  │         └─→ (STA) rt_ioctl_xxx()  直接处理，不再回掉
  │
  └─ 否则（旧内核或 fallback）
       └─→ dev->netdev_ops->ndo_do_ioctl()  ──→ rt28xx_ioctl()
                                                    └─→ ops->ioctl()  ──→ rt28xx_ap_ioctl() / rt28xx_sta_ioctl()
```

> **AP 模式**的 WE handler（`ap_iw_handler`）**总是回掉** `ndo_do_ioctl`，因此 `rt28xx_ap_ioctl` 是实际上的唯一处理中心。  
> **STA 模式**的 WE handler（`rt_handler[]`）则为每个命令注册了独立处理函数，不回掉 ndo_do_ioctl，直接在 handlers 中完成处理。

---

## 2. 关键数据结构和注册位置

### 2.1 `struct iw_priv_args` — 用户态可见的私有命令描述表

该结构体将私有 ioctl 编号映射为人类可读的命令名，用户态 `iwpriv --all` 或 `iwpriv <iface>` 读取它。

**AP 模式**：`os/linux/ap_ioctl.c:526-607`

```c
struct iw_priv_args ap_priv_tab[] = {
    { RTPRIV_IOCTL_SET,   IW_PRIV_TYPE_CHAR | 1536, 0,                        "set" },
    { RTPRIV_IOCTL_SHOW,  IW_PRIV_TYPE_CHAR | 1024, 0,                        "show" },
    { RTPRIV_IOCTL_PHY_STATE, IW_PRIV_TYPE_CHAR | 1024, IW_PRIV_TYPE_CHAR | 1024, "phystate" },
    { RTPRIV_IOCTL_GSITESURVEY, ..., "get_site_survey" },
    { RTPRIV_IOCTL_SET_WSCOOB,   ..., "set_wsc_oob" },
    { RTPRIV_IOCTL_GET_DRIVER_INFO, ..., "get_driverinfo" },
    { RTPRIV_IOCTL_E2P,   ..., "e2p" },
    // ... 更多（mac, stat, rd, rx 等）
};
```

**STA 模式**：`os/linux/sta_ioctl.c:68-`（`privtab[]`）

```c
struct iw_priv_args privtab[] = {
    { RTPRIV_IOCTL_SET,      IW_PRIV_TYPE_CHAR | 1024, 0,                       "set" },
    { RTPRIV_IOCTL_STA_SHOW, IW_PRIV_TYPE_CHAR | 1024, 0,                       "show" },
    // 随后是大量子命令（sub-ioctls）：
    { SHOW_CONN_STATUS,      ..., "connStatus" },
    { SHOW_DRVIER_VERION,    ..., "driverVer" },
    { SHOW_BA_INFO,          ..., "bainfo" },
    { RAIO_OFF,              ..., "radio_off" },
    { RAIO_ON,               ..., "radio_on" },
    // ...
};
```

### 2.2 私有命令 handler 表 — 内核 dispatch 索引

**AP 模式**：`os/linux/ap_ioctl.c:485-518`

```c
static iw_handler ap_priv_handler[] = {
    ap_iw_handler,  /* SIOCIWFIRSTPRIV + 0x00 */
    ap_iw_handler,  /* RT_PRIV_IOCTL           0x01 */
    ap_iw_handler,  /* RTPRIV_IOCTL_SET        0x02 */
    NULL,           /*                          0x03 */
    ap_iw_handler,  /*                          0x04 */
    // ... 全部指向 ap_iw_handler
};
```

**STA 模式**：`os/linux/sta_ioctl.c:2785-2836`

```c
static const iw_handler rt_priv_handlers[] = {
    NULL,                                  /* + 0x00 */
    NULL,                                  /* + 0x01 */
    rt_ioctl_setparam,                     /* + 0x02 (RTPRIV_IOCTL_SET) */
    NULL,                                  /* + 0x03 */
    // ...
    rt_private_show,                       /* + 0x11 (RTPRIV_IOCTL_STA_SHOW) */
    rt_ioctl_showparam,                    /* + 0x12 */
    // ...
};
```

### 2.3 `struct iw_handler_def` — 注册到内核 WE 核心

**AP**：`os/linux/ap_ioctl.c:612-631`（`rt28xx_ap_iw_handler_def`）

```c
const struct iw_handler_def rt28xx_ap_iw_handler_def = {
    .standard       = ap_handler,          // 所有标准 WE 命令 → ap_iw_handler
    .num_standard   = ARRAY_SIZE(ap_handler),
    .private        = ap_priv_handler,     // 所有私有命令 → ap_iw_handler
    .num_private    = ARRAY_SIZE(ap_priv_handler),
    .private_args   = (struct iw_priv_args *) ap_priv_tab,  // 用户态查询
    .num_private_args = ARRAY_SIZE(ap_priv_tab),
    .get_wireless_stats = rt28xx_get_wireless_stats,
};
```

**STA**：`os/linux/sta_ioctl.c:2840-2855`（`rt28xx_iw_handler_def`）

```c
const struct iw_handler_def rt28xx_iw_handler_def = {
    .standard       = (iw_handler *) rt_handler,  // 每个命令有独立函数
    .num_standard   = sizeof(rt_handler) / sizeof(iw_handler),
    .private        = (iw_handler *) rt_priv_handlers,
    .num_private    = N(rt_priv_handlers),
    .private_args   = (struct iw_priv_args *) privtab,
    .num_private_args = N(privtab),
    .get_wireless_stats = rt28xx_get_wireless_stats,
};
```

### 2.4 注册到 net_device 的时机

在接口 open 时（`os/linux/rt_main_dev.c:286-300`）：

```c
if (OpMode == OPMODE_AP)
    net_dev->wireless_handlers = &rt28xx_ap_iw_handler_def;   // line 290
if (OpMode == OPMODE_STA)
    net_dev->wireless_handlers = &rt28xx_iw_handler_def;      // line 298
```

---

## 3. ioctl 入口函数

### 3.1 `rt28xx_ioctl()` — L1 入口

`os/linux/rt_main_dev.c:757-783`

```c
INT rt28xx_ioctl(PNET_DEV net_dev, struct ifreq *rq, INT cmd)
{
    GET_PAD_FROM_NET_DEV(pAd, net_dev);    // 获取适配器对象
    GET_WDEV_FROM_NET_DEV(wdev, net_dev);   // 获取 wifi_dev
    ops = wdev->wdev_ops;
    if (ops->ioctl)
        ret = ops->ioctl(net_dev, rq, cmd);  // 转发到 L3
    return ret;
}
```

### 3.2 `rt28xx_ap_ioctl()` — AP 模式的 L3 处理中心

`os/linux/ap_ioctl.c:633-`。这是一个巨大的 switch-case，直接处理各命令：

```c
INT rt28xx_ap_ioctl(void *net_dev_obj, void *data_obj, int cmd)
{
    switch (cmd) {
    case SIOCGIWNAME:  RTMP_COM_IoctlHandle(pAd, ..., CMD_RTPRIV_IOCTL_SIOCGIWNAME, ...); break;
    case SIOCGIWPRIV:  copy_to_user(..., ap_priv_tab, ...); break;   // 返回私有命令列表
    case RT_PRIV_IOCTL:
    case RT_PRIV_IOCTL_EXT:
        RTMP_AP_IoctlHandle(pAd, wrq, CMD_RT_PRIV_IOCTL, subcmd, ...); break;
    case RTPRIV_IOCTL_SET:
        RTMP_AP_IoctlHandle(pAd, wrq, CMD_RTPRIV_IOCTL_SET, ...); break;
    case RTPRIV_IOCTL_SHOW:
        RTMP_AP_IoctlHandle(pAd, wrq, CMD_RTPRIV_IOCTL_SHOW, ...); break;
    // ... RTPRIV_IOCTL_PHY_STATE, RTPRIV_IOCTL_GSITESURVEY, RTPRIV_IOCTL_E2P, ...
    }
}
```

### 3.3 `rt28xx_sta_ioctl()` — STA 模式的 L3 处理中心

`os/linux/sta_ioctl.c:2857-`。同样是一个 switch-case，但部分命令直接调用处理函数：

```c
INT rt28xx_sta_ioctl(void *net_dev_obj, void *rq, INT cmd)
{
    switch (cmd) {
    case SIOCGIWPRIV:  copy_to_user(..., privtab, ...); break;
    case RT_PRIV_IOCTL:
    case RT_PRIV_IOCTL_EXT:
        RTMP_STA_IoctlHandle(pAd, wrq, CMD_RT_PRIV_IOCTL, subcmd, ...); break;
    case RTPRIV_IOCTL_SET:
        return rt_ioctl_setparam(net_dev, NULL, NULL, wrqin->u.data.pointer);  // 直接调用
    case RTPRIV_IOCTL_STA_SHOW:
        return rt_ioctl_showparam(net_dev, NULL, NULL, wrqin->u.data.pointer); // 直接调用
    // ... SIOCGIWESSID, SIOCSIWESSID, SIOCGIWAP, SIOCSIWAP 等
    }
}
```

---

## 4. 完整调用链（按场景）

### 4.1 `iwpriv ra0 set <param>=<value>`（AP 模式）

```
用户态: iwpriv ra0 set ssid=MyWiFi
  │
  ├─→ socket(SOCK_IOCTL) → SIOCSIWPRIV + 0x02 (RTPRIV_IOCTL_SET)
  │
  ├─→ 内核 wext_handle_ioctl()
  │    │
  │    ├─ [Path A: kernel >= 4.12, dev->wireless_handlers 存在]
  │    │    └─→ rt28xx_ap_iw_handler_def.private[2] (= ap_iw_handler)
  │    │         └─→ ap_iw_handler(dev, info, wrqu, extra)
  │    │              └─→ dev->netdev_ops->ndo_do_ioctl(dev, wreq, SIOCIWFIRSTPRIV+0x02)
  │    │                   = rt28xx_ioctl()
  │    │
  │    └─ [Path B: 旧内核或无 wireless_handlers]
  │         └─→ dev->netdev_ops->ndo_do_ioctl(dev, rq, cmd)
  │              = rt28xx_ioctl()
  │
  ├─→ rt28xx_ioctl()                          [rt_main_dev.c:757]
  │    └─→ wdev->wdev_ops->ioctl(net_dev, rq, cmd)
  │         = rt28xx_ap_ioctl()               [ap_data.c:5381]
  │
  ├─→ rt28xx_ap_ioctl()                       [ap_ioctl.c:633]
  │    └─→ case RTPRIV_IOCTL_SET:             [ap_ioctl.c:950]
  │         └─→ RTMP_AP_IoctlHandle(pAd, wrq, CMD_RTPRIV_IOCTL_SET, 0, NULL, 0)
  │
  └─→ RTMP_AP_IoctlHandle()                   [ap/ap_cfg.c:24686]
       └─→ 解析 param=value → 调用对应硬件/软件配置函数
```

### 4.2 `iwpriv ra0 show`（AP 模式）

```
完全相同的链路，仅最后一步变为：
  └─→ rt28xx_ap_ioctl()
       └─→ case RTPRIV_IOCTL_SHOW:            [ap_ioctl.c:974]
            └─→ RTMP_AP_IoctlHandle(pAd, wrq, CMD_RTPRIV_IOCTL_SHOW, 0, NULL, 0)
```

### 4.3 `iwpriv ra0 set <param>=<value>`（STA 模式）

```
用户态: iwpriv ra0 set ssid=MyWiFi
  │
  ├─→ 内核 wext_handle_ioctl()
  │    │
  │    ├─ [Path A: kernel >= 4.12, wireless_handlers]
  │    │    └─→ rt28xx_iw_handler_def.private[2]
  │    │         └─→ rt_ioctl_setparam(dev, info, NULL, extra)    ← 直接处理，不入 rt28xx_ioctl
  │    │
  │    └─ [Path B: 旧内核]
  │         └─→ rt28xx_ioctl() → rt28xx_sta_ioctl()
  │              └─→ case RTPRIV_IOCTL_SET:   [sta_ioctl.c:3108]
  │                   └─→ rt_ioctl_setparam(net_dev, NULL, NULL, wrqin->u.data.pointer)
  │
  └─→ rt_ioctl_setparam()                     [sta_ioctl.c:1915]
       └─→ 解析 "ssid=MyWiFi" → 设置参数
```

### 4.4 `iwpriv --all` 或 `iwpriv ra0`（查询可用私有命令）

```
  └─→ SIOCGIWPRIV (0x8B2D)
       │
       ├─ [AP] rt28xx_ap_ioctl()
       │    └─→ case SIOCGIWPRIV:              [ap_ioctl.c:930]
       │         └─→ copy_to_user(..., ap_priv_tab, sizeof(ap_priv_tab))
       │
       └─ [STA] rt28xx_sta_ioctl()
            └─→ case SIOCGIWPRIV:              [sta_ioctl.c:3088]
                 └─→ copy_to_user(..., privtab, sizeof(privtab))
```

### 4.5 `iwpriv ra0 set_wsc_oob ...`（AP 私有命令经过 subcmd 路由）

本例展示带 subcmd 的扩展私有命令：

```
  └─→ RT_PRIV_IOCTL_EXT (SIOCIWFIRSTPRIV + 0x0E)
       │
       └─→ rt28xx_ap_ioctl()
            └─→ case RT_PRIV_IOCTL:
                 case RT_PRIV_IOCTL_EXT:       [ap_ioctl.c:906]
                      subcmd = wrqin->u.data.flags;
                      └─→ RTMP_AP_IoctlHandle(pAd, wrq, CMD_RT_PRIV_IOCTL, subcmd, ...)
```

### 4.6 `iwpriv ra0 e2p ...`（AP 直接私有命令）

```
  └─→ RTPRIV_IOCTL_E2P (SIOCIWFIRSTPRIV + 0x07)
       │
       └─→ rt28xx_ap_ioctl()
            └─→ case RTPRIV_IOCTL_E2P:         [ap_ioctl.c:999+]
                 └─→ RTMP_AP_IoctlHandle(pAd, wrq, CMD_RTPRIV_IOCTL_E2P, ...)
```

---

## 5. AP 模式双分派详解

AP 模式的 WE handler `ap_iw_handler()` 是理解整个路径的关键：

```c
// ap_ioctl.c:380
INT ap_iw_handler(struct net_device *dev, struct iw_request_info *info,
                  union iwreq_data *wrqu, char *extra)
{
    struct iwreq *wreq = CONTAINER_OF(wrqu, struct iwreq, u);

    if (dev->netdev_ops->ndo_do_ioctl) {
        // ★ 回掉 ndo_do_ioctl → rt28xx_ioctl → rt28xx_ap_ioctl
        ret = dev->netdev_ops->ndo_do_ioctl(dev, (struct ifreq *)wreq, info->cmd);
    }
    // 对于 GET 命令，再从用户态拷贝回 extra
    if (ret == NDIS_STATUS_SUCCESS && IW_IS_GET(info->cmd) && extra) {
        if (info->cmd < SIOCIWFIRSTPRIV) {
            // 标准 WE 命令：根据 ap_standard_ioctl[] 描述符拷贝
            data_len = wrqu->data.length * standard_descr->token_size;
            copy_from_user(extra, wrqu->data.pointer, data_len);
        } else {
            // 私有命令：根据 private_args 描述符拷贝
            extra_size = ap_get_priv_descr_and_size(dev, info->cmd, &private_descr);
            copy_from_user(extra, wrqu->data.pointer, extra_size);
        }
    }
    return ret;
}
```

> **设计意图**：`ap_iw_handler` 作为 WE handler 表与传统的 `rt28xx_ioctl` → `rt28xx_ap_ioctl` 路径之间的**适配层**。  
> 它让迁移到新 WE API（kernel >= 4.12）时无需重写 `rt28xx_ap_ioctl` 中庞大的 switch-case，同时又负责 GET 命令的 extra 数据拷贝（这是旧路径不处理的）。

---

## 6. 文件索引总表

| 文件路径 | 关键内容 |
|----------|----------|
| `os/linux/rt_main_dev.c:757` | `rt28xx_ioctl()` — L1 入口 |
| `os/linux/rt_main_dev.c:286-300` | 设置 `wireless_handlers`（AP/STA 判断） |
| `os/linux/rt_main_dev.c:580` | 注册 `net_device_ops.ioctl = rt28xx_ioctl` |
| `os/linux/mt_data.c:586,863` | 另一处注册 `net_device_ops.ioctl = rt28xx_ioctl` |
| `os/linux/ap_ioctl.c:380-422` | `ap_iw_handler()` — AP 模式双分派适配函数 |
| `os/linux/ap_ioctl.c:425-481` | `ap_handler[]` — AP 标准 WE handler 表（全指向 `ap_iw_handler`） |
| `os/linux/ap_ioctl.c:485-518` | `ap_priv_handler[]` — AP 私有 handler 表（全指向 `ap_iw_handler`） |
| `os/linux/ap_ioctl.c:526-607` | `ap_priv_tab[]` — AP 私有命令描述表（`struct iw_priv_args`） |
| `os/linux/ap_ioctl.c:612-631` | `rt28xx_ap_iw_handler_def` — AP `struct iw_handler_def` |
| `os/linux/ap_ioctl.c:633-` | `rt28xx_ap_ioctl()` — AP 模式 L3 实际处理中心 |
| `os/linux/sta_ioctl.c:68-` | `privtab[]` — STA 私有命令描述表 |
| `os/linux/sta_ioctl.c:1915-` | `rt_ioctl_setparam()` — STA `set` 参数解析 |
| `os/linux/sta_ioctl.c:2714-2781` | `rt_handler[]` — STA 标准 WE handler 表（独立函数） |
| `os/linux/sta_ioctl.c:2785-2836` | `rt_priv_handlers[]` — STA 私有 handler 表 |
| `os/linux/sta_ioctl.c:2840-2855` | `rt28xx_iw_handler_def` — STA `struct iw_handler_def` |
| `os/linux/sta_ioctl.c:2857-` | `rt28xx_sta_ioctl()` — STA 模式 L3 实际处理中心 |
| `ap/ap_data.c:5381` | AP `wdev_ops.ioctl = rt28xx_ap_ioctl` |
| `sta/sta_data.c:2378` | STA `wdev_ops.ioctl = rt28xx_sta_ioctl` |
| `ap/ap_cfg.c:24686` | `RTMP_AP_IoctlHandle()` — AP 模式最终参数处理 |
| `include/os/rt_os.h:44-` | `SIOCIWFIRSTPRIV`、`RTPRIV_IOCTL_SET` 等命令编号定义 |
| `include/wlanif/wireless.h:331` | `#define SIOCIWFIRSTPRIV 0x8BE0` |
| `include/rt_os_net.h:46-85` | `RTMP_COM_IoctlHandle`、`RTMP_AP_IoctlHandle`、`RTMP_STA_IoctlHandle` 声明 |

---

## 7. 命令编号速查

| 宏 | 值 | 用途 |
|----|-----|------|
| `SIOCIWFIRSTPRIV` | `0x8BE0` / `SIOCDEVPRIVATE` | 私有命令起始 |
| `RT_PRIV_IOCTL` | `SIOCIWFIRSTPRIV + 0x01` | 扩展私有命令（带 subcmd，wpa_supplicant/hostapd 使用） |
| `RTPRIV_IOCTL_SET` | `SIOCIWFIRSTPRIV + 0x02` | `iwpriv ra0 set ...` |
| `RTPRIV_IOCTL_ATE` | `SIOCIWFIRSTPRIV + 0x08` | ATE 产测模式 |
| `RTPRIV_IOCTL_STATISTICS` | `SIOCIWFIRSTPRIV + 0x09` | `iwpriv ra0 stat` |
| `RT_PRIV_IOCTL_EXT` | `SIOCIWFIRSTPRIV + 0x0E` | 扩展私有命令（带 subcmd） |
| `RTPRIV_IOCTL_SHOW` | `SIOCIWFIRSTPRIV + 0x11` | `iwpriv ra0 show`（AP） |
| `RTPRIV_IOCTL_E2P` | `SIOCIWFIRSTPRIV + 0x07` | `iwpriv ra0 e2p` |
| `MTPRIV_IOCTL_RD` | `SIOCIWFIRSTPRIV + 0x17` | `iwpriv ra0 rd` |
| `RTPRIV_IOCTL_SET_WSCOOB` | `SIOCIWFIRSTPRIV + 0x19` | `iwpriv ra0 set_wsc_oob` |

---

## 8. 内核 WEXT API 清单

WEXT 路径使用的内核 API（供 AI 排查问题时参考）：

| 内核 API | 用途 | 驱动中的使用位置 |
|----------|------|-----------------|
| `wext_handle_ioctl()` | 内核 WEXT 分发入口 | 内核 `net/core/wireless.c`，驱动不直接调用 |
| `struct iw_handler_def` | WEXT handler 定义 | `ap_ioctl.c:612`, `sta_ioctl.c:2840` |
| `struct iw_priv_args` | 私有命令描述 | `ap_ioctl.c:526`, `sta_ioctl.c:68` |
| `net_dev->wireless_handlers` | net_device 中的 WEXT handler 指针 | `rt_main_dev.c:290,298` |
| `ndo_do_ioctl` | net_device_ops 中的 ioctl 回调 | `rt_main_dev.c:580`, `mt_data.c:586` |
| `copy_from_user()` | 用户态 → 内核态数据拷贝 | `ap_ioctl.c:338,342`, `sta_ioctl.c` 各 handler |
| `copy_to_user()` | 内核态 → 用户态数据拷贝 | `ap_ioctl.c:930`, `sta_ioctl.c:3088` |
| `SIOCIWFIRSTPRIV` | 私有 ioctl 命令起始号 (0x8BE0) | `include/wlanif/wireless.h:331` |

**验证方法**：

```bash
# 搜索 wireless_handlers 的注册位置
grep -rn "wireless_handlers" package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/

# 搜索 ndo_do_ioctl 的注册位置
grep -rn "ndo_do_ioctl\|\.ioctl" package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/rt_main_dev.c

# 搜索 ap_iw_handler 的定义
grep -rn "ap_iw_handler" package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/ap_ioctl.c

# 搜索 RTMP_AP_IoctlHandle 的定义
grep -rn "RTMP_AP_IoctlHandle" package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_cfg.c
```

---

## 9. 备注

- **cfg80211 未启用**，所有无线管理操作都走 Wireless Extension 路径，没有 NL80211 介入。
- `ap_iw_handler` 中调用的 `dev->netdev_ops->ndo_do_ioctl` 实际指向 `rt28xx_ioctl`（因为 `.ndo_do_ioctl` 与 `.ioctl` 在该驱动中通过宏定义为同一字段）。
- `rt28xx_ap_ioctl` 和 `rt28xx_sta_ioctl` 都直接调用了 `copy_from_user` / `copy_to_user`，没有统一的数据拷贝层（AP 模式通过 `ap_iw_handler` 弥补了一部分，STA 模式在各 handler 函数中各自处理）。
- `RTMP_AP_IoctlHandle`（在 `ap/ap_cfg.c` 中约 24686 行）是 AP 模式所有配置命令的最终汇聚点，根据 `cmd` 参数分发到具体的硬件配置函数。

---

## 10. 交叉引用

| 相关文档 | 关联内容 |
|----------|----------|
| 03-知识文档使用指南 第一部分验证命令集第 2 条 / 第六部分事实确认表 | 确认 cfg80211 未启用（三处口径：包层 3186 =y / 驱动宏 5918 not set / 内核 1478 not set），纯 WEXT（2026-08-06 订正：旧引用 §2.6 节号已随 03 重写失效） |
| 0514-OS集成与协议深度 §4 | IOCTL / WEXT 无线扩展接口概述 |
| 0514-OS集成与协议深度 §5 | cfg80211 / nl80211（未启用，仅供参考） |
| 0525-iwpriv命令机制与调试手册 | iwpriv 命令语法和调试方法 |
| 0529-Ralink根基与MTK演进 | WEXT 接口的历史来源（Ralink 时代） |

---

## 修改记录

> **2026-07-14**：首次创建。整合追溯库 `20260711-iwpriv命令路径.md`（405行），补充内核 WEXT API 清单、验证方法和交叉引用。
