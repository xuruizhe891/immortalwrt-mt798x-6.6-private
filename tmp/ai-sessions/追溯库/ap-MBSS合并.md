# AP / MBSS 合并 — 源码追溯

> **文件版本**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_mbss.c`（841 行）  
> **接口版本**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_mbss_inf.c`（188 行）  
> **追溯日期**：2026-07-11  
> **上下文**：主 agent 在#派发方案-20260711 中提出"ap/MBSS合并"代码改造方向，本文档作为纯追溯记录，不包含改造建议。

---

## 1. 文件关系总览

两个文件构成了一个清晰的 **Infrastructure (接口层) → Core (实现层)** 两层结构：

```
外部调用者
     │
     ▼
ap_mbss_inf.c  ←── 薄接口层，3 个公开函数 + 2 个虚拟网卡钩子
     │                (通过 RTMP_AP_IoctlHandle 下发命令)
     ▼
ap_mbss.c      ←── 核心实现层，11+ 个函数，内部使用
     │
     ▼
硬件 / 驱动内核 (AsicSet*, wdev_*, RtmpOSNet*)
```

### 调用链示例

```
RT28xx_MBSS_Init()           [inf.c]
   └─ RTMP_AP_IoctlHandle(CMD_RTPRIV_IOCTL_MBSS_INIT)
         └─ MBSS_Init()     [core.c]
               └─ mbss_create_vif()  [core.c]
                     └─ wdev_init / RtmpOSNetDevAttach  [底层]
```

---

## 2. `ap_mbss_inf.c` — 接口层详细分析

**行数**：188 行（含空行/注释/宏闭合），实际有效代码量非常少。

### 2.1 公开函数一览

| 函数 | 行号 | 作用 | 说明 |
|---|---|---|---|
| `RT28xx_MBSS_Init()` | 75–89 | 初始化 MBSS | 构造 `netDevHook`，通过 `CMD_RTPRIV_IOCTL_MBSS_INIT` 下发给核心层 |
| `RT28xx_MBSS_Remove()` | 108–111 | 移除 MBSS | 通过 `CMD_RTPRIV_IOCTL_MBSS_REMOVE` 下发给核心层 |

两个函数都是**纯转发**：不下任何自己的逻辑，所有工作交给 `RTMP_AP_IoctlHandle`。

### 2.2 虚拟网卡操作钩子

| 函数 | 行号 | 作用 |
|---|---|---|
| `mbss_virtual_if_open()` | 131–150 | 虚拟接口的 open 回调：调用 `VIRTUAL_IF_INIT` → `VIRTUAL_IF_UP` → 增加模块引用计数 → HNAT 注册 → 启用队列 |
| `mbss_virtual_if_close()` | 168–185 | 虚拟接口的 close 回调：停止队列 → `VIRTUAL_IF_DOWN` → `VIRTUAL_IF_DEINIT` → HNAT 注销 → 减少模块引用计数 |

这两个函数被赋值到 `netDevHook.open` / `netDevHook.stop`，作为网卡操作结构体传入内核。

**关键观察**：`RT28xx_get_ether_stats` 在 inf.c 中声明了 extern 原型（第 53 行），但实现不在本文件。

---

## 3. `ap_mbss.c` — 核心层详细分析

**行数**：841 行，被 `#ifdef MBSS_SUPPORT` / `#endif` 包围，所有代码都受该编译开关控制。

### 3.1 公共入口 / 生命周期管理

| 函数 | 行号 | 作用 | 关键逻辑 |
|---|---|---|---|
| `MBSS_Init()` | 189–239 | 初始化所有 MBSS 虚拟接口 | 从 `IdBss = FIRST_MBSSID`（即 1）开始，到 `MaxNumBss` 结束，为每个 BSS 创建虚拟网卡；同时做 EHT/HE NSS 继承 |
| `MBSS_Remove()` | 258–297 | 移除所有 MBSS 虚拟接口 | 逆操作：释放 Beacon 缓冲 → 调用 `RtmpOSNetDevDetach` → `wdev_deinit` → 释放网卡对象 |
| `mbss_create_vif()` | 52–168 | 创建单个虚拟接口 | 核心构建函数，见 3.2 节 |

**初始化流程**：

```
MBSS_Init()
  1. 防重复保护（pAd->FlgMbssInit == TRUE 则跳过）
  2. 遍历 IdBss = FIRST_MBSSID (1) 到 MaxNumBss-1
     a. 将主 wdev(dev2) 的 EHT/HE TX/RX NSS 限幅到子 BSS
     b. 调用 mbss_create_vif()
     c. 调用 MBSS_Reconfig_Init()  [EHT 重配置定时器]
  3. 设置 FlgMbssInit = TRUE
```

**移除流程**：

```
MBSS_Remove()
  1. 遍历 IdBss = FIRST_MBSSID (1) 到 MaxNumBss-1
     a. bcn_buf_deinit() 释放 Beacon 缓冲
     b. MBSS_Reconfig_Deinit() 释放重配置定时器
     c. RtmpOSNetDevDetach / wdev_deinit
     d. 如果非 cfg80211 模式，RtmpOSNetDevFree
```

### 3.2 `mbss_create_vif()` 详细拆解

这是 BSS 虚拟接口创建的核心函数（行 52–168），执行顺序：

1. **获取接口名前缀**：`get_dev_name_prefix(pAd, INT_MBSSID)`
2. **创建 `PNET_DEV`**：`RtmpOSNetDevCreate()`，携带 `mt_dev_priv` 私有数据
3. **初始化 wdev**：`wdev_init(pAd, wdev, WDEV_TYPE_AP, ...)`，关联到 `pAd->ApCfg.MBSSID[IdBss]`
4. **注册 op**：`wdev_ops_register(wdev, WDEV_TYPE_AP, &ap_wdev_ops, ...)`
5. **设置网卡私有数据**：`RTMP_OS_NETDEV_SET_PRIV(pDevNew, pAd)`，`SET_WDEV`
6. **拷贝操作钩子**：`NdisCopyMemory(&netDevHook, pNetDevOps, ...)`，设 `priv_flags = INT_MBSSID`
7. **拷贝 MAC 地址**：从 `wdev->bssid` 到 `netDevHook.devAddr`
8. **cfg80211 初始化**（`#ifdef RT_CFG80211_SUPPORT`）：关联 `wireless_dev`，设置 `wiphy`、`iftype` 等
9. **MAP 支持**（`#ifdef CONFIG_MAP_SUPPORT`）：可选生成 vendor IE
10. **注册到 OS**：`RtmpOSNetDevAttach()`

### 3.3 BSS ID 查询

| 函数 | 行号 | 作用 |
|---|---|---|
| `RT28xx_MBSS_IdxGet()` | 384–400 | 根据 `PNET_DEV` 查找对应的 BSS ID（线性遍历 `ApCfg.MBSSID[]`） |
| `ext_mbss_hw_cr_enable()` | 402–421 | 使能外部 MBSS 硬件 CR 寄存器（RMAC 位 + LP 时序） |
| `ext_mbss_hw_cr_disable()` | 424–441 | 关闭外部 MBSS 硬件 CR 寄存器 |

后两个函数仅在 `#ifdef MT_MAC` 下编译。它们通过 `RT28xx_MBSS_IdxGet` 拿到 BSS ID，然后调用 `AsicSet*` 硬件操作函数。

### 3.4 Action Monitor 功能

置于 `#ifdef ACTION_MONITOR_SUPPORT`（行 298–367）：

| 函数 | 行号 | 作用 |
|---|---|---|
| `Action_Monitor_Init()` | 299–336 | 创建 action monitor 虚拟接口（`INT_ACT_MONITOR` 类型） |
| `Action_Monitor_Remove()` | 337–351 | 移除 action monitor 接口 |
| `Action_Monitor_Open()` | 352–359 | 打开（增加引用计数，启动队列） |
| `Action_Monitor_Close()` | 360–366 | 关闭（减少引用计数） |

Action Monitor 是一个特殊的单实例虚拟接口，不属于普通 MBSS 阵列，而是独立存储在 `pAd->act_mon_wdev`。

### 3.5 EHT Reconfiguration 状态机

置于 `#ifdef DOT11_EHT_BE`（行 444–836），这是 **MBSS 合并场景中体积最大、逻辑最复杂的模块**，涉及约 390 行代码。

**状态定义**（枚举 `bss_reconfig_state` 未在本文件中，应在头文件中定义）：

```
IDLE_STAGE (0)
    │
    ▼
COUNTDOWN_STAGE          ← 发送 Reconf 帧
    │
    ▼
COUNTDOWN_STAGE_END       ← 移除 Non-AP MLD STA
    │
    ▼
BTM_DISASSOC_STAGE        ← 发送 BTM Req (disassoc)
    │
    ▼
BTM_DISASSOC_STAGE_END    ← 移除 BTM STA
    │
    ▼
BTM_TERMINATE_STAGE       ← 发送 BTM Req (terminate)
    │
    ▼
BTM_TERMINATE_STAGE_END   ← 移除 Legacy STA
    │
    ▼
IDLE_STAGE (循环回到起点)
```

| 函数 | 行号 | 作用 |
|---|---|---|
| `MBSS_Reconfig_TO()` | 445–491 | 定时器回调：按状态机自动推进 (每阶段调用 `State_transition`) |
| `MBSS_Reconfig_Init()` | 495–515 | 初始化重配置状态机：分配锁、创建定时器、设置 bypass bitmap |
| `MBSS_Reconfig_Deinit()` | 517–529 | 反初始化：释放定时器、释放锁 |
| `MBSS_Reconfig_Is_Idle()` | 531–540 | 检查是否处于 IDLE 状态 |
| `MBSS_Reconfig_State_transition()` | 542–645 | **核心状态迁移函数**：校验合法性 → 应用 bypass → 取消旧定时器 → 调用 `MBSS_Reconfig_SM` 入队 → 设新定时器 |
| `MBSS_Reconfig_SM()` | 788–800 | 将 `(wdev, reconfig_state)` 打包为 `CMDTHREAD_BSS_RECONF_SM` 命令入队 |
| `MBSS_Reconfig_SM_Handler()` | 802–836 | 命令处理：按 state 分发到 `Process_BTM_STA` 或 `Disconnect_STA` |
| `MBSS_Reconfig_flow_proc()` | 647–681 | 调试 proc 接口：手工触发射 Reconfig 流程 |
| `MBSS_Reconfig_flow_info()` | 683–708 | 调试 proc 接口：查询当前 Reconfig state |
| `MBSS_Reconfig_Process_BTM_STA()` | 710–742 | BTM 阶段逻辑（目前仅打日志，标注 TBD） |
| `MBSS_Reconfig_Disconnect_STA()` | 744–786 | 断开 STA 逻辑（COUNTDOWN_END 打日志；TERMINATE_END 遍历所有 entry 踢出 Legacy STA） |

**关键细节**：

- **Bypass 机制**：`reconfig_state_bitmap_bypass` 允许跳过某些阶段（默认跳过 `BTM_DISASSOC` 和 `BTM_TERMINATE` 的全部子阶段），用于无法执行 BTM 的场景。
- **双线程模型**：状态机迁移在定时器上下文（`MBSS_Reconfig_TO`），实际动作通过 `RTEnqueueInternalCmd` 转移到命令线程（`MBSS_Reconfig_SM_Handler`），避免在定时器上下文中执行耗时操作。
- **状态机合法性**：只有特定的 (当前状态 → 下一状态) 跃迁被允许，非法跃迁会打印 `[Invalid transition]` 错误日志。

---

## 4. 两个文件的语义分割

`ap_mbss_inf.c` 的定位是一个**薄适配层**，承担以下职责：

1. **提供稳定的对外 API**（`RT28xx_MBSS_Init/Remove`），使调用者不依赖核心实现细节。
2. **集中构造 `netDevHook`**：将 open/close/xmit/ioctl/get_stats 五个回调打包，和 `CMD_RTPRIV_IOCTL_MBSS_INIT` 一起下发。
3. **实现虚拟网卡操作**：mbss_virtual_if_open/close 作为所有 MBSS 虚拟接口共享的操作函数。

`ap_mbss.c` 承担实际的 MBSS 管理逻辑：

1. 虚拟接口创建/销毁（`mbss_create_vif`, `MBSS_Init`, `MBSS_Remove`）
2. BSS ID 查询和硬件 CR 控制
3. Action Monitor（特殊管理接口）
4. EHT Reconfiguration 状态机（占文件近一半代码量）

---

## 5. 外部依赖

两个文件共同依赖以下外部模块：

| 依赖 | 说明 |
|---|---|
| `rt_config.h` / `rtmp_comm.h` | 驱动核心头文件，定义 `RTMP_ADAPTER`、`BSS_STRUCT`、`wifi_dev` 等 |
| `wdev_*` 系列 | `wdev_init`, `wdev_deinit`, `wdev_ops_register` — wifi device 抽象层 |
| `RtmpOSNetDev*` | OS 网络设备抽象（创建/注册/注销/释放） |
| `RTMP_AP_IoctlHandle` | IOCTL 命令分发中心 |
| `AsicSetExtMbssEnableCR` / `AsicSetMbssHwCRSetting` | 硬件寄存器操作 |
| `APMlmeKickOutSta` | 踢出 STA 的动作函数 |
| `RTEnqueueInternalCmd` / `CMDTHREAD_BSS_RECONF_SM` | 命令线程（cmd queue）机制 |

---

## 6. 代码风格观察

- 两个文件的头部注释块**几乎相同**（`ap_mbss_inf.c` 第 23–27 行的 Note 第 5 点在 `ap_mbss.c` 第 32 行为 `tx_pkt_handle()`，但 `ap_mbss_inf.c` 写的是 `ap_tx_pkt_handle()` — 存在微小差异）。
- `ap_mbss_inf.c` 注释第 3、4 点不完整（结尾无具体内容），`ap_mbss.c` 同样如此 — 两者使用了模板化的文件头。
- 错误处理统一使用 `goto` 跳转到 `fail_state` / `err` 标签。
- 调试日志大量使用 ANSI 颜色转义码（`\x1b[42m` 绿色背景、`\x1b[41m` 红色背景、`\x1b[43m` 黄色背景），可读性较好的区分不同阶段日志。

---

## 7. 关键数据流

```
用户空间 (iw/iwconfig/hostapd)
    │
    ▼
netDevHook.ioctl = rt28xx_ioctl      [由调用者提供，经 inf.c 传入]
    │
    ▼
CMD_RTPRIV_IOCTL_MBSS_INIT / _REMOVE
    │
    ▼
MBSS_Init() / MBSS_Remove()          [core.c]
    │
    ▼
mbss_create_vif() → wdev_init → RtmpOSNetDevCreate → RtmpOSNetDevAttach
    │
    ▼
内核网络栈 / cfg80211 / 硬件寄存器
```

---

## 8. 编译条件

| 条件宏 | 影响的代码块 |
|---|---|
| `MBSS_SUPPORT` | 整个文件（两个文件） |
| `RT_CFG80211_SUPPORT` | cfg80211 wdev 初始化（core.c:131–152） |
| `CONFIG_MAP_SUPPORT` | MAP vendor IE 生成（core.c:153–158） |
| `MT_MAC` | 硬件 CR 使能/禁用（core.c:402–442） |
| `ACTION_MONITOR_SUPPORT` | Action Monitor 管理接口（core.c:298–367） |
| `DOT11_EHT_BE` | EHT Reconfig 状态机（core.c:444–836） |
| `DOT11_HE_AX` | HE NSS 限幅（core.c:222–229） |
| `LINUX` | `get_stats` 钩子注册、extern 声明 |

---

*本文档为纯代码追溯记录，不包含任何改造方案或建议。*
