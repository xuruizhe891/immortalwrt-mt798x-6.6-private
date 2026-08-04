# common/bcn.c 段2（第1925-4306行）全链追溯报告

> 追溯日期: 2026-07-11  
> 目标文件: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/bcn.c`（4306行）  
> 段2范围: 第1925-4306行  
> 子系统: BPCC（Beacon Protection Congestion Control）、Beacon生命周期  
> 前置入口: `CONFIG_AP_SUPPORT`（第29行 `#ifdef CONFIG_AP_SUPPORT` 包裹全文件）

---

## 调用链总览

本段共识别 **12条主调用链**，按功能分组如下：

1. **BPCC调试接口链**（L1925-2249）
2. **BPCC定时器回拨链**（L2251-2358）
3. **UpdateBeaconHandler_BPCC链**（L2360-2570）
4. **BPCC op_lock 获取链**（L2572-2811）
5. **BPCC op_lock 定时器管理链**（L2813-2862）
6. **BPCC op_unlock 释放链**（L2864-3045）
7. **BPCC命令处理链（ct_switch_handler）**（L3060-3290）
8. **BPCC命令入队列链（ct_switch）**（L3292-3410）
9. **BPCC初始化/反初始化链**（L3412-3514）
10. **BPCC内部命令队列链**（L3516-3846）
11. **Beacon生命周期（UpdateBeaconProc/BcnCheck/BcnStopHandle）**（L3848-4258）
12. **Beacon扩展能力设置链**（L4259-4305）

---

## 调用链1：BPCC调试接口（bcn_bpcc_dbg）

### 入口
```
bcn_bpcc_dbg()        // L1967, 非static, 声明于 bcn.h:193
  RTMP_ADAPTER *pAd, RTMP_STRING *arg
```

### 内部流程

#### 1a. 参数解析路径
- `bcn_bpcc_dbg` → L1975: `arg == NULL / strlen(arg)==0` → `goto err`（L2228）
- → L1978: `!pAd` → `goto err`
- → L1981-1983: `obj = (POS_COOKIE)pAd->OS_Cookie`; 检查 `ioctl_if` 越界 → `goto err`
- → L1987: `rtstrchr(arg, ':')` 分割操作和属性
- → L1995: `os_alloc_mem(NULL, &tmpbuf, MAX_PARAM_BUFFER_SIZE)` — 分配参数暂存缓冲区，失败→`goto err`
- → L2001: `strcmp("protect", ...)` / `"info"` / `"ie"` / `"bcn"` / `"mlo"` 之一

#### 1b. "protect" 操作路径（L2001-2079）
```
bcn_bpcc_dbg → _bcn_bpcc_get_value_by_key("en", ...) // L2002
```
子路径：
- **en=0**: L2007-2012 — 单BSS设 `BcnBPCC_protect_disable=TRUE`, `BcnBPCC_protect_manual=TRUE`
- **en=1**: （同上逻辑，protect_en判<=1）
- **en=100**: L2013-2029 — 遍历所有BSS：`RTMPCancelTimer`（L2021）+ 置位 + `RTMP_SEM_EVENT_UP(&BcnBPCC_op_lock)`（L2028）强制解锁
- **en=200**: L2030-2046 — 遍历所有BSS：`BcnBPCC_protect_disable=FALSE`，强制解锁
- **en=255**: L2047-2058 — `BcnBPCC_protect_manual=FALSE`，恢复自动
- **oplock=0**: L2069 — `RTMP_SEM_EVENT_UP` 信号量升
- **oplock=1**: L2071-2072 — `RTMP_SEM_EVENT_TIMEOUT`（超时等待）
- **oplock=2**: L2074 — `RTMP_SEM_EVENT_TRYLOCK`（尝试获取）

#### 1c. "info" 操作路径（L2080-2150）
```
bcn_bpcc_dbg → _bcn_bpcc_get_value_by_key("dump", ...) // L2081
            → _bcn_bpcc_info_dump(wdev, detail, reset, ignore_hist) // L1768定义
```
- **dump=0**: 遍历所有BSS，`_bcn_bpcc_info_dump(wdev, FALSE, FALSE, TRUE)` — 简要摘要
- **dump=1**: 单BSS，`_bcn_bpcc_info_dump(wdev, TRUE, FALSE, FALSE)` — 详细信息
- **dump=2**: 遍历所有BSS，`_bcn_bpcc_info_dump(wdev, TRUE, FALSE, TRUE)`
- **dump=3**: 遍历所有BSS，`_bcn_bpcc_info_dump(wdev, TRUE, TRUE, TRUE)` — 详细信息+重置计数

另：`"logoff"` 分支（L2113-2149）
- 遍历/单BSS 设置 `BcnBPCC_log_on` 并调用 `_bcn_bpcc_mld_log()`

#### 1d. "ie" 操作路径（L2151-2186）
```
bcn_bpcc_dbg → bcn_bpcc_ct_switch(pAd, wdev, BCN_BPCC_EHTOP, reason)
```
- **type<=32**: 单BSS单次发送 IE更新
- **type<=64**: 单BSS 16次发送
- **type<=96**: 遍历所有AP wdev发送
- **type<=128**: 遍历所有AP wdev各发送16次

#### 1e. "bcn" 操作路径（L2187-2204）
```
bcn_bpcc_dbg → UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_DISABLE_TX))
            → UpdateBeaconHandler(pAd, wdev, BCN_REASON(BCN_UPDATE_ENABLE_TX))
```
- **no_bcn=0**: 启用Beacon TX
- **no_bcn=1**: 禁用Beacon TX

#### 1f. "mlo" 操作路径（L2205-2219）
```
bcn_bpcc_dbg → mtk_cfg80211_event_reconf_sm(wdev->if_dev, BSS_RECONFIG_COUNTDOWN_STAGE_END)
```
- **reconf=1**: 触发cfg80211重新配置事件（`#ifdef RT_CFG80211_SUPPORT`条件编译）

#### 错误路径（L2228-2248）
所有 `goto err` 输出用法信息后 `os_free_mem(tmpbuf)`，返回 `FALSE`。

#### 关键变量
- `tmpbuf`: 堆分配参数缓冲区（L1995, 释放L2225/L2247）
- `wdev`: 从 `pAd->ApCfg.MBSSID[obj->ioctl_if].wdev` 获取
- `obj->ioctl_if`: ioctl接口索引，范围 `[0, MAX_BEACON_NUM)`

---

## 调用链2：BPCC定时器回拨链

### 2a. _bcn_bpcc_trigger（L2251-2296）
BPCC Trigger定时器回拨函数，在延迟后触发MLD critical update。

```
BUILD_TIMER_FUNCTION(_bcn_bpcc_trigger)  // L2296, 注册为Timer回调
```
**流程**：
1. L2257: `wdev = (struct wifi_dev *)FunctionContext` — 取出wdev
2. L2264: `pAd = (RTMP_ADAPTER *)wdev->sys_handle`
3. L2266-2276: `OS_SEM_LOCK(&BcnBPCCLock)` 下读取 `trigger_flag`, `trigger_wdev`, `UpdScope`, `UpdOriReason`
4. L2278: **条件**: `trigger_flag == TRUE` 才执行
5. L2279-2280: `#ifdef DOT11_EHT_BE` → `bss_mngr_mld_critical_update_trigger(trigger_wdev, UpdScope, UpdOriReason)`
   - → `bss_mngr_main.c:2532` → `bmgr_ops.bmgr_mld_critical_update_trigger(if_dev, upd_scope, bcn_reason)`
   - → `bss_mngr.c:6557` `bss_mngr_con_mld_critical_update()`
     - 更新 `bss_chg_cnt`
     - 调用 `bss_mngr_con_sync_ie()` 同步IE
     - 调用 `event_ops->bmgr_event_mld_critical_update_bcn()` — **有源码**
6. L2282-2292: 清除trigger状态，记录历史bitmap和时刻到环形缓冲区
7. L2284: `RTMP_GetCurrentSystemTick(&BcnBPCCIeType_bitmap_hist_TT[hist_idx])`
8. L2286: `hist_idx = (hist_idx + 1) % 20` — 环形缓冲区，20个槽

### 2b. _bcn_bpcc_op_lock_to（L2298-2358）
操作锁超时处理定时器回拨。

```
BUILD_TIMER_FUNCTION(_bcn_bpcc_op_lock_to)  // L2358, 注册为Timer回调
```
**流程**：
1. L2309: `wdev = (struct wifi_dev *)FunctionContext`
2. L2310: `pAd = (RTMP_ADAPTER *)wdev->sys_handle`
3. L2312-2329: 锁下记录超时信息，统计 `BcnBPCC_TO_cnt` 和 `BcnBPCC_TO_cnt_per_IE[ie_idx]`
4. L2331-2353: 检查 `HwCtrl` 队列状态，记录 `BcnBPCC_hwcmd_max`
   - `NdisAcquireSpinLock(&pHwCtrl->HwCtrlQLock)` — 获取硬件控制队列锁
   - `pHwCtrl->HwCtrlQ.size` — 当前硬件命令队列深度
5. **L2355**: `bcn_bpcc_op_unlock(pAd, wdev, FALSE)` — 超时后强制解锁

---

## 调用链3：UpdateBeaconHandler_BPCC（L2360-2570）

### 入口
```c
VOID UpdateBeaconHandler_BPCC(           // L2367
    struct _RTMP_ADAPTER *pAd,
    struct wifi_dev *wdev,
    BCN_UPDATE_REASON reason,
    enum BCN_BPCC_IE_TYPE ie_type,
    BOOLEAN ie_update)
```

### 核心流程

**Step 1 - wdev检查**（L2386-2401）
- L2387: `reason = BCN_CLEAR_CRIT_UPD(reason)` — 清除高比特位
- L2389: `is_in_interrupt = in_interrupt()`
- L2390: `wdev = _bcn_bpcc_available_tx_wdev(pAd, wdev)`
  - → bcn.c:1896: 若`CONFIG_AP_SUPPORT && DOT11V_MBSSID_SUPPORT`，调用 `mbss_11v_get_tx_wdev()` 获取11v转发wdev
  - → L1916: 检查 `wdev->BcnBPCC_Init`，未初始化返回NULL
- L2391-2401: 若wdev NULL且原wdev未初始化 → 直接调用 `UpdateBeaconHandler(orig_wdev, reason)`

**Step 2 - IE类型→更新范围映射**（L2403-2449）
| IE类型 | upd_scope | 说明 |
|--------|-----------|------|
| CSA/ECSA | ALL | 所有BSS |
| EDCA | SINGLE | 可延迟 |
| QUIET/DSSS/HTOP/.../HEOP | SINGLE | |
| BTWT/BTWTSET/BSSCCA/SR/UORA | SINGLE | |
| MUEDCA/EHTOP | SINGLE | |
| CH_CHANGED | ALL | |
| RECONFIG/ADD_LINK/AT2LM | MLD_CUF | |
| LEGACY_BCN | (notify_crit_upd=FALSE) | 直接硬件更新 |

**Step 3 - EHT条件编译**（L2451-2457）
```c
#ifdef DOT11_EHT_BE
if (!WMODE_CAP_BE(wdev->PhyMode)) notify_crit_upd = FALSE;
if (!bss_mngr_is_wdev_in_mlo_group(orig_wdev)) notify_crit_upd = FALSE;
#endif
```
- `bss_mngr_is_wdev_in_mlo_group` → `bss_mngr_main.c:1996` → `bmgr_ops.bmgr_query_is_mld_wdev(if_dev)` — **有源码**

**Step 4 - 等待触发完成**（L2459-2481）
- 循环最多10次，每次等待 `BeaconPeriod+10` ms
- 条件：`trigger_flag==TRUE` 且当前iel类型不在延迟bitmap中

**Step 5 - op_lock获取尝试**（L2483-2505）
- L2485: `RTMP_SEM_EVENT_TRYLOCK(&BcnBPCC_op_lock, ret)`
- 若失败（ret==0）：记录到 `op_lock_refine_NG_per_IE_bitmap`
- 若成功：`is_bpcc_op_locked = TRUE`

**Step 6 - 调试信息（L2507-2516）**
- 周期性打印（每dump_freq次）

**Step 7 - Critical Update路径**（L2518-2569）
**分支A: defer_crit_upd==TRUE**（L2519-2541）
- 启动 `BcnBPCC_Trigger_Timer`（延迟 `BeaconPeriod+10` ms）
- 累加 `BcnBPCCIeType_bitmap`
- 定时器触发 → `_bcn_bpcc_trigger` → `bss_mngr_mld_critical_update_trigger`

**分支B: notify_crit_upd==TRUE && 非defer**（L2542-2553）
- 记录历史bitmap和时刻
- 立即调用：`bss_mngr_mld_critical_update_trigger(orig_wdev, upd_scope, reason)`

**分支C: LEGACY_BCN**（L2554-2562）
- L2561: `HW_BEACON_UPDATE(pAd, wdev, reason)`
  - → `hw_ctrl_cmd.c:1108` → `HW_CTRL_BASIC_ENQ(HWCMD_ID_UPDATE_BEACON)` — **有源码**

**分支D: 其他（notify_crit_upd==FALSE && ie_type < LEGACY_BCN）**（L2562-2568）
- 释放op_lock → `UpdateBeaconHandler(pAd, orig_wdev, reason)`

#### 返回值处理
- VOID函数，无返回值
- 异常路径（wdev NULL且BPCC未初始化）→ 直接调用 `UpdateBeaconHandler` 后return

#### 锁/内存
- `BcnBPCCLock` — 信号量锁，保护BPCC状态
- `BcnBPCC_op_lock` — 操作锁，信号量，防并发beacon更新
- **L2485**: 使用 `RTMP_SEM_EVENT_TRYLOCK`（trylock方式）
- **L2470-2476**: 等待循环中，中断上下文中直接continue不等待

---

## 调用链4：BPCC op_lock 获取

### 4a. _bcn_bpcc_op_lock（L2572-2670）— 内部（legacy/bssmngr共享）

```
static BOOLEAN _bcn_bpcc_op_lock(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, BOOLEAN legacy)
```
**流程**：
1. L2580: `wdev = _bcn_bpcc_available_tx_wdev(pAd, wdev)` — 获取有效wdev
   - 若NULL且原wdev未初始化 → 返回TRUE（允许继续）
   - 若NULL且已初始化 → 返回FALSE（错误）
2. L2591-2596: 检查 `BcnBPCC_protect_disable` → 直接返回TRUE（保护禁用时不需锁）
3. L2598: `is_in_interrupt = in_interrupt()`
4. **分支: 中断上下文**（L2600-2606）
   - L2606: `RTMP_SEM_EVENT_TRYLOCK(&BcnBPCC_op_lock, ret)` — trylock
5. **分支: 进程上下文**（L2607-2619）
   - L2613: `RTMP_SEM_EVENT_TIMEOUT(&BcnBPCC_op_lock, bpcc_op_lock_max_time_adjust, ret)` — 超时等待
6. **获取成功路径**（ret非零）（L2620-2637）
   - L2622: `snprintf(dbg_caller, ..., "%pS", OS_TRACE)` — 记录调用者
   - L2632: `BcnBPCC_op_lock_flag = TRUE`
   - L2633: `RTMP_GetCurrentSystemTick(&BcnBPCC_OP_Timer_TT_start)` — 记录起始时刻
   - L2636: `RTMPSetTimer(&BcnBPCC_OP_Timer, bpcc_op_lock_max_to_adjust)` — 启动超时定时器
   - 返回 TRUE
7. **获取失败路径**（L2638-2666）
   - L2640-2643: 统计 `op_lock_by_legacy_fail_cnt` 或 `op_lock_by_bssmngr_fail_cnt`
   - **中断上下文**: 仅记录日志（L2647-2652）
   - **进程上下文**（L2653-2665）:
     - 强制解锁：`op_lock_flag=FALSE`, `ZeroMemory(dbg_caller)`
     - L2663: `RTMPCancelTimer(&BcnBPCC_OP_Timer)`
     - L2664: `RTMP_SEM_EVENT_UP(&BcnBPCC_op_lock)` — 信号量提升

#### 返回值处理
- TRUE = 锁获取成功
- FALSE = 锁获取失败
- 特殊：未初始化返回TRUE（允许beacon更新继续）

#### 超时配置
- `bpcc_op_lock_max_time_adjust` — 初始值 `BCN_BPCC_OP_LOCK_MAX_TIME = 3 * OS_HZ`（3秒）
- `bpcc_op_lock_max_to_adjust` — 初始值 `BCN_BPCC_OP_TO_MAX_TIME = 3000`（3秒）
- BSS数量≥8时双倍（L3471-3478）

### 4b. _bcn_bpcc_op_lock_statistic_update（L2672-2733）
统计锁获取时间（基于jiffies差值计算ms），更新max/avg统计量。
- 区分MLD和Legacy统计（由 `query_bssmngr` 参数控制）
- 失败情况：记录到 `fail_cnt_per_IE_INT/CT[ie_type]`

### 4c. bcn_bpcc_op_lock（L2735-2806）— 对外出口
```c
BOOLEAN bcn_bpcc_op_lock(RTMP_ADAPTER *pAd, struct wifi_dev *wdev,
    BOOLEAN query_bssmngr, enum BCN_BPCC_IE_TYPE ie_type)
```
**双路径分支**：
1. **query_bssmngr==TRUE 且 EHT BE+MLO**（L2757-2790）
   - CSA/ECSA/CH_CHANGED → `bss_mngr_mld_critical_update_op_lock(BMGR_BPCC_OP_GET_LOCK_ALL)`
   - 其他 → `bss_mngr_mld_critical_update_op_lock(BMGR_BPCC_OP_GET_LOCK)`
   - → `bss_mngr_main.c:2543` → `bmgr_ops.bmgr_mld_critical_update_op_lock(if_dev, lock_flag)`
   - → `bss_mngr.c:6738` `bss_mngr_con_mld_critical_update_op_lock()` → 遍历MLD各link，调用 `event_ops->bmgr_event_mld_critical_update_op_lock()` — **有源码**
2. **query_bssmngr==FALSE**（L2792-2796）
   - 调用 `_bcn_bpcc_op_lock(pAd, orig_wdev, TRUE)` — legacy路径

### 4d. bcn_bpcc_op_lock_by_bssmngr（L2808-2811）
```c
return _bcn_bpcc_op_lock(pAd, wdev, FALSE);  // legacy=FALSE
```

---

## 调用链5：BPCC op_lock 定时器管理

### bcn_bpcc_op_lock_set_timer_by_bssmngr（L2813-2862）
MLD触发后重设定时器。

**流程**：
1. L2817: `wdev = _bcn_bpcc_available_tx_wdev(pAd, orig_wdev)` — NULL则返回
2. L2825-2843: `BcnBPCC_protect_disable` → 强制清除锁（L2828-2839）
   - `RTMPCancelTimer(&BcnBPCC_OP_Timer, &Cancelled)`
   - `RTMP_SEM_EVENT_UP(&BcnBPCC_op_lock)`
3. L2846-2861: 若 `op_lock_flag==TRUE` → `RTMPModTimer()` 修改定时器
   - 否则：BUG路径，`RTMPSetTimer()` 重设

---

## 调用链6：BPCC op_unlock 释放

### 6a. _bcn_bpcc_op_unlock（L2864-2952）— 内部实现
```c
static BOOLEAN _bcn_bpcc_op_unlock(RTMP_ADAPTER *pAd, struct wifi_dev *wdev)
```
**流程**：
1. L2870: `wdev = _bcn_bpcc_available_tx_wdev(pAd, wdev)`
   - 若NULL且未初始化 → 返回TRUE
2. L2881-2899: `BcnBPCC_protect_disable` → 强制清除锁状态后返回TRUE
3. L2901-2949: 正式解锁
   - L2906: `RTMP_GetCurrentSystemTick(&BcnBPCC_OP_Timer_TT_cancel)`
   - L2908: `lock_time_period = jiffies_to_msecs(abs(end-start))` — 计算持有时间
   - L2909-2929: 更新 `op_lock_max/avg` 和 `op_lock_mld_max/avg` 统计
   - L2936-2938: 清零标志位
   - L2940: `RTMPCancelTimer(&BcnBPCC_OP_Timer, &Cancelled)`
   - L2941: **关键**: `RTMP_SEM_EVENT_UP(&BcnBPCC_op_lock)` — 信号量升
4. 若 `op_lock_flag==FALSE`（重复解锁/L2942-2949）：记录BUG日志，返回FALSE

### 6b. bcn_bpcc_op_unlock（L2954-2987）— 对外出口
- `query_bssmngr==TRUE` 且 EHT BE+MLO → `bss_mngr_mld_critical_update_op_lock(BMGR_BPCC_OP_RELEASE_LOCK)` — 委托给MLD
- 否则 → `_bcn_bpcc_op_unlock(pAd, orig_wdev)`

### 6c. bcn_bpcc_op_unlock_by_hwctrl（L2989-3020）
- 与 `bcn_bpcc_op_unlock` 相同逻辑，多加 `UpdateReason` 参数用于日志

### 6d. bcn_bpcc_op_unlock_by_bssmngr（L3022-3045）
- 始终调用 `_bcn_bpcc_op_unlock(pAd, orig_wdev)` — 无query_bssmngr分支

---

## 调用链7：BPCC命令处理链（ct_switch_handler）

### _bcn_bpcc_ct_switch_handler（L3060-3290）
命令队列处理函数，通过 `_bcn_bpcc_CMDHdlrTable` 函数指针表注册（L107-110）。

```
static struct MT_BCN_BPCC_CMD_TABL_T _bcn_bpcc_CMDHdlrTable[] = {
    {BPCC_CMDTHREAD_BPCC_CT_SWITCH, _bcn_bpcc_ct_switch_handler},
    {BPCC_CMDTHREAD_END_CMD_ID, NULL}
};
```

**各switch_type处理路径**：

#### 7a. BCN_BPCC_HEOP（L3069-3078）
```
_bcn_bpcc_ct_switch_handler
  → bss_color_event_handler(wdev)           // protocol/ax/bss_color.c
    [UpdateReason == BCN_BPCC_HEOP_BSS_COLOR]
```

#### 7b. BCN_BPCC_BTWT / BTWTSET（L3079-3084）
```
_bcn_bpcc_ct_switch_handler
  → bcn_bpcc_op_lock(pAd, wdev, TRUE, switch_type)  // 获取锁
  → twt_build_btwt_ie(wdev, switch_type)             // feature/twt/twt_core.c
```
**返回值检查**：`bcn_bpcc_op_lock` 失败仅打印日志，不阻止后续操作。

#### 7c. BCN_BPCC_MUEDCA（L3085-3157）
```
_bcn_bpcc_ct_switch_handler
  → memcpy(&update_param, ...)            // 解包参数
  → bcn_bpcc_op_lock(...)                 // 获取锁
  → wlan_config_get_he_mu_edca(wdev)      // 获取HE MU EDCA配置
  → wlan_config_get_ht_edca(wdev)         // 获取HT EDCA配置
  → UpdateBeaconHandler_BPCC(pAd, wdev, BCN_REASON(BCN_UPDATE_IE_CHG), BCN_BPCC_MUEDCA, TRUE)
```
子路径：
- `RSN_AP_MUEDCA`（L3101-3124）：更新mu_edca_timer所有4个AC
- `RSN_RFEATURE_DIS_MUEDCA`（L3125-3131）：修改chip_cap phy_caps位
- `RSN_CFG_SET`（L3133-3153）：更新单ACI的ECW min/max/AIFSN/timer

**返回值检查**：L3106-L3123多处检查锁获取状态，若失败跳过unlock（不会死锁）。

#### 7d. BCN_BPCC_BSSCCA（L3159-3236）
```
_bcn_bpcc_ct_switch_handler
  → bcn_bpcc_op_lock(pAd, wdev, TRUE, BCN_BPCC_BSSCCA)
  → deliver_bss_color(pAd, bssinfo, bss_color)        // 通知固件bss color
  → wlan_operate_set_he_bss_color(wdev, color, TRUE)   // 更新操作层
  → bss_color_acquire(wdev, &next_color)               // 获取新color
  → wlan_operate_set_he_bss_next_color(...)            // 设置next color
  → UpdateBeaconHandler_BPCC(pAd, wdev, ..., BCN_BPCC_BSSCCA, TRUE)
  → bss_mngr_mld_sync_ml_probe_rsp(wdev)               // #ifdef DOT11_EHT_BE
  → SrMeshSelfSrgBMChangeEvent(...)                    // #ifdef CONFIG_MAP_SUPPORT && MAP_R3
```

#### 7e. BCN_BPCC_VHTOP（L3237-3248）
```
_bcn_bpcc_ct_switch_handler
  → bcn_bpcc_op_lock(pAd, wdev, TRUE, switch_type)
  → OS_SEM_LOCK(&vht_opinfo_bpcc_lock) → set status = VHTOP_INFO_UPDATE_SUC → unlock
  → UpdateBeaconHandler_BPCC(pAd, wdev, ..., BCN_BPCC_VHTOP, TRUE)
```

#### 7f. BCN_BPCC_LEGACY_BCN / EHTOP（L3249-3266）
```
_bcn_bpcc_ct_switch_handler
  → bcn_bpcc_op_lock(pAd, wdev, TRUE/FALSE, switch_type)
  → UpdateBeaconHandler_BPCC(pAd, wdev, BCN_REASON(reason), switch_type, TRUE)
```

#### 7g. BCN_BPCC_CSA（L3268-3281）
```
_bcn_bpcc_ct_switch_handler
  → bcn_bpcc_op_lock(pAd, wdev, TRUE, BCN_BPCC_CSA)
    └─成功→ prepare_bpcc_csa(pAd)         // hw_ctrl/hdev_ctrl.c:852
             └─→ [内部] 准备CSA切换
    └─失败→ prepare_bpcc_csa(pAd)         // 无锁保护
```

#### 返回值
始终返回 `NDIS_STATUS_SUCCESS`。

---

## 调用链8：BPCC命令入队列（bcn_bpcc_ct_switch）

### bcn_bpcc_ct_switch（L3292-3410）— 变参函数
```c
VOID bcn_bpcc_ct_switch(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, UINT32 ie_type, ...)
```
**流程**：
1. L3298: `!wdev` → 直接返回
2. L3303-3404: 根据 `ie_type` 从变参中提取参数，填充 `struct BPCC_BEACON_CT_SWITCH`
   - 每个case处理参数复制到 `rMtUpdateBeacon.content[]`
3. **L3405-3406**: `_bcn_bpcc_RTEnqueueInternalCmd(pAd, BPCC_CMDTHREAD_BPCC_CT_SWITCH, &rMtUpdateBeacon, sizeof(...))`
   → 入队到 `pAd->BPCC_CmdQ`

#### 各IE类型参数布局
| IE类型 | content[0] | content[1...] |
|--------|-----------|---------------|
| EDCA | (无) | |
| HEOP | UINT32 UpdateReason | |
| BTWT/BTWTSET | (无) | |
| MUEDCA | UINT8 UpdateReason | struct _BCN_MUEDCA_UPDATE_PARAM |
| BSSCCA | UINT8 UpdateReason | struct _BCN_BSSCCA_UPDATE_PARAM |
| VHTOP/LEGACY/EHTOP | UINT32 reason | |
| CSA | UINT32 reason | |

---

## 调用链9：BPCC初始化/反初始化

### 9a. bcn_bpcc_init（L3412-3488）
```c
INT bcn_bpcc_init(RTMP_ADAPTER *pAd, struct wifi_dev *wdev)
```
**初始化内容**（按顺序）：
1. L3420: 检查 `BcnBPCC_Init` — 已初始化则跳过
2. L3425: `NdisAllocateSpinLock(&BcnBPCCLock)` — 分配自旋锁
3. L3427-3466: 零初始化所有BPCC状态变量
4. L3468: `RTMPInitTimer(&BcnBPCC_OP_Timer, GET_TIMER_FUNCTION(_bcn_bpcc_op_lock_to), wdev, FALSE)`
5. L3469: `RTMPInitTimer(&BcnBPCC_Trigger_Timer, GET_TIMER_FUNCTION(_bcn_bpcc_trigger), wdev, FALSE)`
6. L3470: `RTMP_SEM_EVENT_INIT(&BcnBPCC_op_lock, &RscSemMemList)` — 信号量初始化
7. L3471-3479: BSS≥8时超时时间双倍
8. L3480: `NdisAllocateSpinLock(&vht_opinfo_bpcc_lock)`
9. L3485: `BcnBPCC_Init = TRUE`

#### 返回值
- 正常：`NDIS_STATUS_SUCCESS`
- 已初始化：`NDIS_STATUS_SUCCESS`（跳过）

### 9b. bcn_bpcc_deinit（L3490-3514）
```c
INT bcn_bpcc_deinit(RTMP_ADAPTER *pAd, struct wifi_dev *wdev)
```
**反初始化**：
1. L3499-3501: 清 `trigger_wdev = NULL`
2. L3502: `RTMPReleaseTimer(&BcnBPCC_Trigger_Timer, &Cancelled)`
3. L3503: `RTMPReleaseTimer(&BcnBPCC_OP_Timer, &Cancelled)`
4. **L3504**: `RTMP_SEM_EVENT_DESTORY(&wifi_dev->BcnBPCC_op_lock)` — **注意：参数用 `wifi_dev` 而非 `wdev`，这可能是bug**
5. L3505: `NdisFreeSpinLock(&BcnBPCCLock)`
6. L3506: `NdisFreeSpinLock(&vht_opinfo_bpcc_lock)`
7. L3507: `BcnBPCC_Init = FALSE`

### 9c. _bcn_bpcc_deinit_all（L3047-3058）
遍历 `wdev_list[WDEV_NUM_MAX]`，对每个非空wdev调用 `bcn_bpcc_deinit`。

---

## 调用链10：BPCC内部命令队列

### 10a. _bcn_bpcc_RTEnqueueInternalCmd（L3516-3582）
```c
static NDIS_STATUS _bcn_bpcc_RTEnqueueInternalCmd(
    PRTMP_ADAPTER pAd, NDIS_OID Oid,
    PVOID pInformationBuffer, UINT32 InformationBufferLength)
```
**流程**：
1. L3526-3530: `RTMP_TEST_FLAG(fRTMP_ADAPTER_NIC_NOT_EXIST)` → 返回失败
2. L3532-3535: `os_alloc_mem(&cmdqelmt, sizeof(CmdQElmt))` — 分配命令元素
3. L3539-3551: `os_alloc_mem(&buffer, length)` + `NdisMoveMemory` — 复制数据
4. L3553-3554: 填充 `command` 和 `CmdFromNdis=FALSE`
5. L3557-3579: `RTMP_SPIN_LOCK_IRQSAVE(&BPCC_CmdQLock)` 下入队
   - 检查队列未满且可插入 → `EnqueueCmd`
   - 成功后 `RTCMDUp(&BPCC_cmdQTask)` — 唤醒命令处理线程
   - 入队失败 → 释放内存

#### 返回值
- `NDIS_STATUS_SUCCESS` — 成功入队
- `NDIS_STATUS_FAILURE` — NIC不存在/队列满
- `NDIS_STATUS_RESOURCES` — 内存分配失败

### 10b. _bcn_bpcc_ValidCMD（L3584-3609）
查找 `_bcn_bpcc_CMDHdlrTable` 中CMD对应的处理函数。
- `CMDIndex > BPCC_CMDTHREAD_END_CMD_ID` → 越界返回NULL
- 未找到 → 返回NULL

### 10c. _bcn_bpcc_CMDHandler（L3611-3674）
命令主处理器，在线程上下文中调用。

**流程**：
1. L3619-3623: NULL检查
2. L3624-3626: 获取队列size
3. L3627-3673: `while (cmdq_size > 0)` 循环
   - L3629-3635: 检查HALT标志 → break
   - L3638-3642: 每16条 `OS_SCHEDULE()` — 防RCU stall
   - L3644-3647: 出队
   - L3653-3656: `Handler = _bcn_bpcc_ValidCMD(cmdqelmt)`; `ntStatus = Handler(pAd, cmdqelmt)`
   - L3662-3672: 释放cmdqelmt和buffer内存
   - **`ntStatus` 未被使用**（静默丢弃）

### 10d. _bcn_bpcc_cmd_thread（L3698-3779）
BPCC命令处理内核线程。

**流程**：
1. L3700-3707: 从context取得pAd和pTask
2. L3709-3712: 设置 `CmdQState = RTMP_TASK_STAT_RUNNING`
3. L3715-3731: 主循环：`RtmpOSTaskWait`（阻塞等待命令）→ `_bcn_bpcc_CMDHandler`
4. L3733-3759: 退出时清空剩余队列
5. L3776: `RtmpOSTaskNotifyToExit(pTask)`

### 10e. bcn_bpcc_TaskInit（L3810-3846）
```c
NDIS_STATUS bcn_bpcc_TaskInit(RTMP_ADAPTER *pAd)
```
1. L3817: `band_idx = hc_get_hw_band_idx(pAd)` — 获取band索引
2. L3819-3823: band有效性检查
3. L3826: `_bcn_bpcc_CmdQInit(pAd)` — 初始化命令队列
4. L3830-3831: 线程名称 `"BPCCCmdQTask_%d%d"`
5. L3837: `RtmpOSTaskAttach(pTask, _bcn_bpcc_cmd_thread, (ULONG)pTask)` — 创建内核线程

### 10f. bcn_bpcc_TaskExit（L3781-3808）
1. L3789: `_bcn_bpcc_CmdQExit(pAd)`
2. L3796: `RtmpOSTaskKill(pTask)` — 终止线程
3. L3807: `_bcn_bpcc_deinit_all(pAd)` — 清理所有BPCC

### 10g. _bcn_bpcc_CmdQInit（L3683-3693）
```c
NdisAllocateSpinLock(&pAd->BPCC_CmdQLock);
RTInitializeCmdQ(&pAd->BPCC_CmdQ);
```

### 10h. _bcn_bpcc_CmdQExit（L3676-3681）
```c
#ifdef DBG_STARVATION
    unregister_starv_block(&pAd->BPCC_CmdQ.block);
#endif
```

---

## 调用链11：Beacon生命周期

### 11a. UpdateBeaconProc（L3848-3906）
```c
BOOLEAN UpdateBeaconProc(RTMP_ADAPTER *pAd, struct wifi_dev *wdev,
    BOOLEAN UpdateRoutine, UCHAR UpdatePktType,
    BOOLEAN bMakeBeacon, UCHAR UpdateReason)
```
**流程**：
1. L3861-3865: wdev NULL → 返回FALSE
2. L3867-3871: `#ifdef CONFIG_AP_SUPPORT && DOT11V_MBSSID_SUPPORT`
   - `mbss_11v_get_tx_wdev(pAd, wdev, &MBSSID[...], &bMakeBeacon)` — 11v转发
3. L3873-3878: `WDEV_BSS_STATE(wdev) < BSS_READY` 或 无BCN能力 → FALSE
4. L3882-3889: `BeaconTransmitRequired(pAd, wdev)` == FALSE → `AsicUpdateBeacon(..., FALSE, reason)` 后返回FALSE
5. L3891-3892: 若 `bMakeBeacon` → `MakeBeacon(pAd, wdev, UpdateRoutine)` 构造beacon帧
6. L3894-3899: `#ifdef CONFIG_6G_SUPPORT` → `ap_6g_build_discovery_frame` + `ap_6g_set_frame_offload`
7. **L3903**: `AsicUpdateBeacon(pAd, wdev, TRUE, UpdateReason)` — 最终写入硬件/固件

#### MakeBeacon内部（L264）
```
MakeBeacon
  → ComposeBcnPktHead(pAd, wdev, pBeaconFrame)     // L3934 构造802.11头
    → MgtMacHeaderInit()                            // 填充MAC头
    → MakeOutgoingFrame()                            // 填充Timestamp/BeaconPeriod/Capability/SSID
    → build_support_rate_ie()                        // 填充速率IE
  → BcnTimAdd(pAd, wdev, ptr)                       // L3908 填充TIM IE
  → ComposeBcnPktTail(pAd, wdev, &UpdatePos, ...)   // 填充剩余IE
  → write_tmac_info_offload_pkt()                    // 写入HW描述符
```

### 11b. BcnTimAdd（L3908-3932）
```c
INT BcnTimAdd(RTMP_ADAPTER *pAd, struct wifi_dev *wdev, UCHAR *ptr)
```
- 填充TIM IE：DTIM Count/Period（`#ifdef MBSS_DTIM_SUPPORT` 分支）
- TODO: TimFirst/TimLast 始终为0（实际未扫描PS STA位图，仅占位）

### 11c. BcnCheck（L4133-4239）
```c
VOID BcnCheck(RTMP_ADAPTER *pAd)
```
Beacon丢失检测，每50ms（`BCN_CHECK_PERIOD` * 100ms）在MLME定时器中调用。

**流程**：
1. L4142-4148: `#ifdef DFS_SLAVE_SUPPORT` — Slave模式下跳过
2. L4150: 每 `PRE_BCN_CHECK_PERIOD`（25轮=2.5s）执行一次
3. L4157: `bandidx = hc_get_hw_band_idx(pAd)`
4. L4158-4159: `is_beacon_active(pAd, bandidx)` == FALSE → 返回
   - → L4062: 检查各wdev是否有活跃beacon（bBcnSntReq && BSS_READY && 非stop_tx && 非DFS模式...）
5. L4162-4168: 启动后延迟5s（`BCN_CHECK_PERIOD`）才开始检测，防误报
6. L4174-4176: `asic_get_bcn_tx_cnt(pAd, bandidx)` — 获取硬件TX计数
7. L4182-4188: 每 `BCN_CHECK_PERIOD`（50轮=5s）累积计数
8. L4191-4221: **Beacon丢失检测逻辑**
   - `bcn_cnt == 0` → `nobcncnt++`
     - `nobcncnt >= 5`（5*5s=25s）→ 每30s打印警告
     - `nobcncnt == 5`（首次超时）→ `RTMP_FWLog2Host()` 触发固件日志转储
     - 返回（不再继续）
   - `nobcncnt != 0` 且 `bcn_cnt > 0` → `recoverext=1`, `nobcncnt=0`
   - 否则 → `nobcncnt=0` 返回
9. L4223-4237: 打印nobcn恢复/持续日志

#### 条件编译路径
| 宏 | 位置 | 未定义时行为 |
|----|------|-------------|
| `DFS_SLAVE_SUPPORT` | L4142-4148 | 跳过（直接不编译） |
| `ERR_RECOVERY` | L4072-4075 | 跳过（L4063直接继续） |
| `DOT11_N_SUPPORT && DOT11N_DRAFT3` | L4077-4082 | 跳过 |
| `CONFIG_ATE` | L4084-4095 | 跳过ATE检查 |
| `MT_DFS_SUPPORT` | L4097-4100 | 跳过DFS模式检查 |
| `WDS_SUPPORT` | L4102-4109 | 跳过WDS桥模式检查 |
| `WIFI_UNIFIED_COMMAND` | L4137-4138 | 使用传统 `RTMP_FWLog2Host(pAd, 0, 0)` |

### 11d. BcnStopHandle（L4241-4258）
```c
VOID BcnStopHandle(struct _RTMP_ADAPTER *pAd, struct wifi_dev *wdev, BOOLEAN stop)
```
**流程**：
- L4245-4248: `stop==TRUE` → `stop_tx |= STOP_BCN_TX_NO_BCN`
  - L4251-4252: `bBcnSntReq = FALSE` + `UpdateBeaconHandler(pAd, wdev, DISABLE_TX)`
- L4246-4247: `stop==FALSE` → `stop_tx &= ~STOP_BCN_TX_NO_BCN`
  - L4254-4256: `bBcnSntReq = TRUE` + `UpdateBeaconHandler(DISABLE_TX)` + `UpdateBeaconHandler(ENABLE_TX)`

---

## 调用链12：Beacon扩展能力设置

### set_BeaconExtCapLength_proc（L4259-4305）
```c
#ifdef BCN_EXTCAP_VAR_LEN
INT32 set_BeaconExtCapLength_proc(RTMP_ADAPTER *pAd, RTMP_STRING *arg)
```
- 获取 `ioctl_if` 索引并验证
- 设置 `wdev->BcnExtCapLen = Length`
- 验证：Length∈[0, sizeof(EXT_CAP_INFO_ELEMENT)]，否则返回FALSE

---

## 文件末尾

L4306: `#endif /* CONFIG_AP_SUPPORT */` — 关闭文件级条件编译

---

## 边界标记汇总

### EXPORT_SYMBOL 边界
本文件内函数均通过 `bcn.h` 头文件声明对外提供，但**无 `EXPORT_SYMBOL` 宏**。边界判断依据：
- `static` 函数：模块内部
- 非 `static` 函数：通过头文件对驱动内部其他模块开放
- 真正的有源码在：`bmgr_ops` 函数指针表 → `event_ops` 函数指针表 → 固件接口

### 有源码点汇总
| 边界点 | 所在文件 | 描述 |
|--------|---------|------|
| `bmgr_ops.bmgr_mld_critical_update_trigger()` | bss_mngr.c:7363 | 指向 `bss_mngr_con_mld_critical_update` |
| `bmgr_ops.bmgr_mld_critical_update_op_lock()` | bss_mngr.c:7364 | 指向 `bss_mngr_con_mld_critical_update_op_lock` |
| `event_ops->bmgr_event_mld_critical_update_bcn()` | bss_mngr.c:6704 | 写入固件BCN更新 — **有源码** |
| `event_ops->bmgr_event_mld_critical_update_op_lock()` | bss_mngr.c:6850 | 固件侧锁操作 — **有源码** |
| `HW_CTRL_BASIC_ENQ()` | hw_ctrl_cmd.c:1119 | 硬件命令入队 — **有源码** |
| `asic_get_bcn_tx_cnt()` | BcnCheck:4175 | 硬件beacon TX计数 — **有源码** |
| `RTMP_FWLog2Host()` | BcnCheck:4207/4210 | 固件日志读取 — **有源码** |

---

## 条件编译宏位置汇总

| 宏 | 位置（段2） | 是否编译默认 |
|----|------------|-------------|
| `CONFIG_AP_SUPPORT` | L29（包裹全文件），L4306 | **是**（否则整个文件跳过） |
| `DOT11_EHT_BE` | L2279, L2451, L3224 | 取决于EHT BE支持 |
| `RT_CFG80211_SUPPORT` | L2212 | 取决于cfg80211 |
| `DOT11V_MBSSID_SUPPORT` | L1899（段1），L3868 | 取决于11v支持 |
| `CONFIG_6G_SUPPORT` | L3894 | 取决于6G支持 |
| `CONFIG_6G_AFC_SUPPORT` | L1593 | 取决于AFC |
| `DFS_SLAVE_SUPPORT` | L4142 | 取决于DFS Slave |
| `CONFIG_ATE` | L4084 | ATE测试模式 |
| `MT_DFS_SUPPORT` | L4097 | DFS支持 |
| `WDS_SUPPORT` | L4102 | WDS支持 |
| `CONFIG_MAP_SUPPORT && MAP_R3` | L3228-3234 | MAP R3支持 |
| `WIFI_UNIFIED_COMMAND` | L4137, L4205 | 统一命令接口 |
| `BCN_EXTCAP_VAR_LEN` | L4259-4305 | 扩展能力可变长 |
| `ERR_RECOVERY` | L4072 | 错误恢复 |
| `DOT11N_DRAFT3` | L4077-4082 | 802.11n draft3 |
| `DBG_STARVATION` | L3561-3563, L3678-3680, L3690-3692 | 饥饿调试 |
| `MBSS_DTIM_SUPPORT` | L3914 | MBSS DTIM支持 |
| `CONFIG_STA_SUPPORT` | L3948, L3984 | STA模式支持 |
| `CONFIG_RA_PHY_RATE_SUPPORT` | L362 | RA PHY速率 |
| `OCE_SUPPORT` | L350 | OCE支持 |
| `GN_MIXMODE_SUPPORT` | L341 | GN混合模式 |
| `IGMP_TVM_SUPPORT` | L328 | IGMP TVM |
| `WIFI_DIAG` | L404 | Wi-Fi诊断 |
| `CFG_BIG_ENDIAN` | L310, L399 | 大端序 |
| `CONVERTER_MODE_SWITCH_SUPPORT` | L1685 | 转换模式 |

---

## 函数指针注册和调用位置

### 命令处理函数指针表
| 函数 | 注册位置 | 调用位置 |
|------|---------|---------|
| `_bcn_bpcc_ct_switch_handler` | L108: `_bcn_bpcc_CMDHdlrTable[]` | L3653-3656: `_bcn_bpcc_CMDHandler` |
| `BCN_BPCC_CMDHdlr` 类型 | L34: `typedef NTSTATUS (*)(RTMP_ADAPTER*, PCmdQElmt)` | 同上 |

### 定时器函数指针
| 回调函数 | 注册位置 | Timer对象 | 触发机制 |
|---------|---------|-----------|---------|
| `_bcn_bpcc_trigger` | L2296: `BUILD_TIMER_FUNCTION` | `BcnBPCC_Trigger_Timer` | L3469: `RTMPInitTimer`; L2527/L2860: `RTMPSetTimer` |
| `_bcn_bpcc_op_lock_to` | L2358: `BUILD_TIMER_FUNCTION` | `BcnBPCC_OP_Timer` | L3468: `RTMPInitTimer`; L2636: `RTMPSetTimer` |

### bmgr_ops 函数指针（bss_mngr层）
| 字段 | 实现函数 | 调用位置（段2） |
|------|---------|----------------|
| `bmgr_mld_critical_update_trigger` | `bss_mngr_con_mld_critical_update` | L2280(L2552(L_DOT11_EHT_BE)) |
| `bmgr_mld_critical_update_op_lock` | `bss_mngr_con_mld_critical_update_op_lock` | L1962, L2768, L2770, L2962, L2997 |
| `bmgr_query_is_mld_wdev` | (有源码) | 通过 `bss_mngr_is_wdev_in_mlo_group` 间接调用 |

### event_ops 函数指针（有源码）
| 字段 | 调用位置 | 
|------|---------|
| `bmgr_event_mld_critical_update_bcn` | bss_mngr.c:6704, 6729 |
| `bmgr_event_mld_critical_update_op_lock` | bss_mngr.c:6850, 6909 |

---

## 返回值未检查位置

| 位置 | 函数 | 问题描述 |
|------|------|---------|
| L3656 | `Handler(pAd, cmdqelmt)` | `ntStatus` 被赋值但从未使用（静默丢弃） |
| L3081, L3091, L3170, L3239, L3256, L3261 | `bcn_bpcc_op_lock()` | 返回值仅打印日志，不影响后续执行 |
| L3106-3107, L3122 | `bcn_bpcc_op_unlock()` | 锁失败仍尝试解锁（已检查isLockSuccess） |
| L2090-2108 | `_bcn_bpcc_info_dump()` | VOID函数返回值不相关 |
| L3405-3406 | `_bcn_bpcc_RTEnqueueInternalCmd()` | 返回ret仅用于调试打印（L3408-3409） |

---

## 静默错误位置

| 位置 | 描述 |
|------|------|
| L3656 | CMDHandler中ntStatus被静默丢弃，不影响出队和内存释放 |
| L3052-3056 | `_bcn_bpcc_deinit_all` 中遍历wdev_list，若某个wdev < WDEV_NUM_MAX不存在（NULL）跳过 |
| L3638-3642 | 每16条命令 `OS_SCHEDULE()`，若被调度出去可能丢失后续命令 |
| L2882-2897 | `protect_disable` 路径直接返回TRUE，不检查锁实际状态 |
| L2942-2949 | 重复解锁记录BUG日志但继续返回FALSE |
| L3894-3899 | 6G帧构造/卸载失败不影响beacon更新主流程 |
| L4162-4168 | BcnCheck中首次5s跳过计数，可能漏掉启动期的beacon丢失 |

---

## 涉及的其他模块

| 模块 | 路径 | 交互方式 |
|------|------|---------|
| **BSS Manager (bss_mngr)** | `common/bss_mngr/bss_mngr_main.c`, `bss_mngr.c` | 函数调用/bmgr_ops函数指针 |
| **硬件控制 (hw_ctrl)** | `hw_ctrl/hw_ctrl_cmd.c`, `hw_ctrl/hdev_ctrl.c` | `HW_BEACON_UPDATE`, `prepare_bpcc_csa`, `HW_CTRL_BASIC_ENQ` |
| **BSS Color** | `protocol/ax/bss_color.c` | `bss_color_event_handler`, `bss_color_acquire`, `deliver_bss_color` |
| **TWT** | `feature/twt/twt_core.c` | `twt_build_btwt_ie` |
| **cfg80211** | `os/linux/cfg80211/` | `mtk_cfg80211_event_reconf_sm` |
| **WLAN配置** | `common/cmm_info.c`, `common/wifi_sys_info.c` | `wlan_config_get_he_mu_edca`, `wlan_config_get_ht_edca`, `wlan_operate_set_he_bss_color` |
| **11v MBSSID** | (模块内部) | `mbss_11v_get_tx_wdev` |
| **MAP R3 SR** | (模块内部) | `SrMeshSelfSrgBMChangeEvent` |
| **AFC** | (模块内部) | `afc_beacon_init_handler` (L1594) |
| **MAC层 (ASIC)** | `hw_ctrl/cmm_asic.c` | `AsicUpdateBeacon`, `asic_get_bcn_tx_cnt` |

---

## 汇总

1. **调用链总条数**: 12条主链 + 20+子分支
2. **涉及文件清单**:
   - `common/bcn.c`（主文件，4306行）
   - `include/bcn.h`（声明，227行）
   - `common/bss_mngr/bss_mngr_main.c`（bss_mngr包装层）
   - `common/bss_mngr/bss_mngr.c`（bss_mngr实现层）
   - `include/bss_mngr.h`（bss_mngr头文件）
   - `hw_ctrl/hw_ctrl_cmd.c`（硬件命令封装）
   - `hw_ctrl/hdev_ctrl.c`（prepare_bpcc_csa）
   - `include/hw_ctrl.h`（硬件控制头文件）
   - `protocol/ax/bss_color.c`（BSS Color）
   - `feature/twt/twt_core.c`（TWT）
   - `include/feature/twt/twt_core.h`
3. **有条件声明无定义的函数**: 所有被调函数均有定义（在bcn.c内或外部模块）。无函数的声明找不到定义。
4. **条件编译宏位置**: 见上表（第IV节），共30+条件编译点。
5. **函数指针注册和调用位置**: 见第V节。
6. **返回值未检查位置**: 见第VI节，主要问题在 `CMDHandler` 中 `ntStatus` 丢弃。
7. **静默错误位置**: 见第VII节，CMDHandler等4处。
8. **涉及的其他模块**: 见第VIII节，涉及BSS Manager、HW Ctrl、BSS Color、TWT、cfg80211、WLAN配置、11v MBSSID、MAP R3、AFC、ASIC共10个模块/子系统。
