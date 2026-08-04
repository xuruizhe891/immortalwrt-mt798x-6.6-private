# hw_ctrl M27 全链追溯报告

> 追溯日期: 2026-07-11  
> 目标文件: `greenap.c` (923 行) + `hw_ctrl_basic.c` (844 行)  
> 路径: `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/`  
> 有源码: 芯片级函数指针 (RTMP_CHIP_OP.EnableAPMIMOPS / DisableAPMIMOPS)、固件命令 (FW cmd via MCU)、BBP 寄存器映射

---

## 目录

1. [文件信息摘要](#1-文件信息摘要)
2. [greenap.c 调用链逐行追溯](#2-greenapc-调用链逐行追溯)
3. [hw_ctrl_basic.c 调用链逐行追溯](#3-hw_ctrlbassicc-调用链逐行追溯)
4. [条件编译全分支清单](#4-条件编译全分支清单)
5. [有源码识别](#5-有源码识别)
6. [调用链汇总表](#6-调用链汇总表)
7. [关键架构观察](#7-关键架构观察)

---

## 1. 文件信息摘要

| 文件 | 总行数 | 函数数 | 条件编译分支 | 闭源依赖项数 |
|------|--------|--------|-------------|-------------|
| greenap.c | 923 | 22 | 6 种 | 12 |
| hw_ctrl_basic.c | 844 | 19 | 6 种 | 18 |

---

## 2. greenap.c 调用链逐行追溯

### 2.1 L1-L100: 初始化 + GreenAP 开关更新

**greenap_init()** (L34-46):
```
greenap_init(ad)
  ├── ad->ApCfg.greenap           (struct greenap_ctrl)
  ├── RTMP_SPIN_LOCK/UNLOCK       → OS抽象层 (rtmp_os.h, 闭源对齐)
  └── 设置 cap=FALSE, allow=FALSE, suspend=0
```

**greenap_update() 核心** (L51-75):
```
greenap_update(ad, previous_greenap_active, greenap_enter)
  ├── hc_get_hw_band_idx(ad)                         → hdev_ctrl.c (开源)
  ├── [分支: previous_greenap_active &&  greenap_enter] → 无操作
  ├── [分支: previous_greenap_active && !greenap_enter] → Exit GreenAP
  │     └── RTMP_CHIP_DISABLE_GREENAP(ad, &greenap_on_off)
  │           → 宏展开: hc_get_chip_ops()->DisableAPMIMOPS()
  │           → 有源码: 芯片级函数指针
  ├── [分支: !previous_greenap_active &&  greenap_enter] → Enter GreenAP
  │     └── RTMP_CHIP_ENABLE_GREENAP(ad, &greenap_on_off)
  │           → 宏展开: hc_get_chip_ops()->EnableAPMIMOPS()
  │           → 有源码: 芯片级函数指针
  └── [分支: !previous_greenap_active && !greenap_enter] → 无操作
```

**greenap_ap_ebf_cap()** (L91-94): `ad->CommonCfg.ETxBfEnCond` 状态查询
**greenap_ap_ibf_cap()** (L99-101): `ad->CommonCfg.RegTransmitSetting.field.ITxBfEn` 状态查询

### 2.2 L100-L400: 规则引擎 (rule_1 ~ rule_5)

**greenap_sta_ebf_cap()** (L107-110): `IS_ETXBF_SUP(entry->rStaRecBf.u1TxBfCap)` → MAC 表条目
**greenap_bf_check()** (L115-128): TXBF_SUPPORT 下的 BF 状态联合判断

**greenap_rule_1() - B/G 模式** (L135-167):
```
条件: MODE_CCK || MODE_OFDM
  ├── [TXBF_SUPPORT] → greenap_bf_check()
  └── [else] → TRUE
```

**greenap_rule_2() - HT 模式** (L173-209):
```
条件: MODE_HTMIX || MODE_HTGREENFIELD
  ├── SupportHTMCS <= MCS8-1  (单流)
  │     ├── [TXBF_SUPPORT] → greenap_bf_check()
  │     └── [else] → TRUE
  └── else → FALSE
```

**greenap_rule_3() - VHT 模式** (L215-270):
```
条件: MODE_VHT [DOT11_VHT_AC]
  ├── SupportVHTMCS1SS != 0 且 2/3/4SS == 0    (单流)
  │     ├── [TXBF_SUPPORT] → greenap_bf_check()
  │     └── [else] → TRUE
  │     └── ch_width 1或2 → FALSE
  └── else → FALSE
[DOT11_VHT_AC not set] → FALSE
```

**greenap_rule_4() - HE 模式** (L276-332):
```
条件: MODE_HE [DOT11_HE_AX]
  ├── he80_tx_nss_mcs[0]!=3 且 [1/2/3]==3     (1SS)
  │     └── !wlan_config_get_mu_ul_mimo() || !HE_FULL_BW_UL_MU_MIMO
  │     ├── [TXBF_SUPPORT] → greenap_bf_check()
  │     └── [else] → TRUE
  └── else → FALSE
[DOT11_HE_AX not set] → FALSE
```

**greenap_rule_5() - EHT 模式** (L339-391, DOT11_EHT_BE 保护):
```
条件: MODE_EHT
  ├── 2.4GHz && 不支持 40MHz → u1PeerBw = EHT_NSS_MCS_20
  ├── [TXBF_SUPPORT] → greenap_bf_check()
  └── [else] → TRUE
  └── NSS/MCS 带宽校验 (取决于 BW20 or BW80)
```

### 2.3 L396-L699: 状态管理

**greenap_rule_check()** (L396-413): 规则的 OR 组合入口
```
  └── rule_1 || rule_2 || rule_3 || rule_4 || [DOT11_EHT_BE] rule_5
```

**greenap_set_capability()** (L418-426): 设置能力位
**greenap_get_capability()** (L431-439): 读取能力位

**greenap_get_allow_status()** (L444-498):
```
扫描 wdev_list:
  ├── 至少一个 WDEV_TYPE_AP 且 if_up_down_state=1
  └── 没有任何非AP接口处于 up 状态
  └── (HOSTAPD_11R_SUPPORT || HOSTAPD_WPA3_SUPPORT) 时对外导出
```

**greenap_check_peer_connection_status()** (L503-537):
```
遍历所有有效 UCAST 条目:
  ├── IS_ENTRY_CLIENT() + CONNECTION_INFRA_STA + 同band
  │     └── greenap_rule_check() → 有任何条目不符合 → greenap_enter=FALSE
  └── greenap_update(ad, previous, allow & enter)
```

**greenap_suspend()** (L550-571):
```
  ├── greenap_get_capability()
  ├── suspend |= reason
  └── greenap_update(ad, IsHcGreenAPActive(ad), FALSE)  // 强制退出
```

**greenap_resume()** (L576-601):
```
  ├── greenap_check_peer_connection_status(ad, band, current, allow)
  └── suspend &= ~reason  // 清除对应位
```

**greenap_check_for_all_bands()** (L606-632):
```
  ├── [suspend中] → 直接返回
  └── greenap_check_peer_connection_status(ad, band, current, allow)
```

**greenap_check_when_if_down_up()** (L637-643) / **greenap_check_when_ap_bss_change()** (L648-654): 事件触发入口

### 2.4 L699-L923: 硬件控制 + 版本兼容

**greenap_proc()** (L699-728):
```
  ├── greenap_cap_on=FALSE → 关能力 + 关 GreenAP
  └── greenap_cap_on=TRUE  → 开能力 + 重新检查连接
```

**enable_greenap()** (L733-744):
```
  ├── HcSetGreenAPActive(ad, TRUE)           → hdev_ctrl.c (开源)
  ├── RTMP_GREENAP_ON_OFF_CTRL(ad, band, TRUE) → hw_ctrl_cmd.c → 入队 -> HwCtrlGreenAPOnOff
  │     └── AsicGreenAPOnOffCtrl() → cmm_asic.c
  │           ├── [WIFI_UNIFIED_COMMAND] UniCmdGreenAPOnOffCtrl() → chip/mcu/cmm_fw_uni_cmd.c
  │           └── MtCmdExtGreenAPOnOffCtrl() → chip/mcu/mt_cmd.c → FW 命令 (有源码: MCU 固件)
  └── [PCIE_ASPM_DYM_CTRL_SUPPORT] mt_asic_pcie_aspm_dym_ctrl() → 入队 → asic_pcie_aspm_dym_ctrl()
```

**disable_greenap()** (L749-760):
```
  ├── HcSetGreenAPActive(ad, FALSE)
  ├── [PCIE_ASPM_DYM_CTRL_SUPPORT] mt_asic_pcie_aspm_dym_ctrl(..., FALSE, FALSE)
  └── RTMP_GREENAP_ON_OFF_CTRL(ad, band, FALSE) → 同上链路
```

**greenap_show()** (L765-803): 调试输出 / 寄存器读取
```
  └── MAC_IO_READ32(ad->hdev_ctrl, RMAC_RMCR/RMAC_RMCR_BAND_1, &value)
        → 有源码: MAC 寄存器空间直接访问
```

**EnableAPMIMOPSv2()** (L805-813) / **DisableAPMIMOPSv2()** (L815-821):
```
  ├── bbp_set_mmps(ad, reduce_core_power)    → phy/phy.c (开源 BBP 配置)
  └── HcSetGreenAPActive()
  → 这是 RTMP_CHIP_OP.EnableAPMIMOPS 钩子的 v2 实现候选
```

**EnableAPMIMOPSv1()** (L823-868) / **DisableAPMIMOPSv1()** (L870-922):
```
  ├── bbp_set_txdac() / bbp_set_rxpath()     → phy/phy.c
  ├── wlan_operate_set_ht_bw()               → WiFi 操作层
  ├── wlan_operate_set_prim_ch()
  ├── wlan_operate_get_ext_cha()
  └── [ANTENNA_CONTROL_SUPPORT] 天线控制
  → 这是 v1 实现，通过 BBP 寄存器 + 带宽限制实现省电
```

---

## 3. hw_ctrl_basic.c 调用链逐行追溯

### 3.1 L1-L100: 命令验证与入队核心

**HwCtrlValidCmd()** (L28-78):
```
HwCtrlValidCmd(CmdQElmt)
  ├── type >= HWCMD_TYPE_END   → return NULL
  ├── command >= HWCMD_ID_END  → return NULL
  ├── HwCmdTable[type] == NULL → return NULL
  └── 遍历 pHwTargetTable[CurIndex]
        ├── CmdID 匹配 → 返回 Handler, RfCnt++
        └── 到达 NULL 终止 → return NULL
HwCmdTable → extern, 定义于 hw_ctrl.c (开源), 包含 10 个子表
```

**HwCtrlDequeueCmd()** (L80-91): 简单链表出队

**free_hwcmd()** (L93-111):
```
  ├── [NeedWait] RTMP_OS_EXIT_COMPLETION()  → OS 抽象
  ├── os_free_mem(cmd->buffer)
  ├── os_free_mem(cmd->RspBuffer)
  └── os_free_mem(cmd)
```

### 3.2 L113-L253: 命令处理 + 线程主循环

**HwCtrlCmdHandler()** (L113-179):
```
HwCtrlCmdHandler(ph_dev)
  ├── pHwCtrl = &ph_dev->HwCtrl
  ├── 获取 qlen
  ├── while (qlen > 0):
  │     ├── [process_cnt >= HWCTRL_QUE_SCH] → OS_SCHEDULE()  (避免 RCU stall)
  │     ├── [NIC_NOT_EXIST || !START_UP] → break
  │     ├── HwCtrlDequeueCmd() → 出队
  │     ├── HwCtrlValidCmd() → 查命令表
  │     ├── Handler(pAd, cmdqelmt) → 执行命令 (如 HwCtrlGreenAPOnOff)
  │     ├── [CallbackFun] → 回调
  │     ├── [NeedWait] → RTMP_OS_COMPLETE()
  │     └── os_kref_put(&refcnt, free_hwcmd)
  └── // end while
```

**HwCtrlThread()** (L181-253):
```
HwCtrlThread(Context)
  ├── 获取 ph_dev / pHwCtrl
  ├── 设置 CmdQState = RUNNING
  ├── while (RUNNING):
  │     ├── RtmpOSTaskWait() → 等待任务信号
  │     ├── Halt-In-Progress 检查
  │     ├── [STOPED] → break
  │     └── HwCtrlCmdHandler(ph_dev) → 处理命令
  │     └── pHwCtrl->TotalCnt++
  ├── 清理阶段:
  │     ├── CmdQState = STOPED
  │     └── 逐一出队并 complete/free 剩余元素
  └── RtmpOSTaskNotifyToExit()
```

### 3.3 L256-L486: 错误恢复 (SER) + WF_RESET

**ser_ctrl_task()** (L257-288, ERR_RECOVERY 保护):
```
ser_ctrl_task(context)
  └── RtmpOSTaskWait() → HwRecoveryFromError(pAd)
        → [HWIFI_SUPPORT] 空宏
        → [else] hwifi层有源码函数 (NTSTATUS HwRecoveryFromError)
```

**ser_init()** (L291-324, ERR_RECOVERY):
```
  ├── hc_get_hw_band_idx() → band 有效性检查
  ├── spinlock / task init
  ├── RtmpOSTaskAttach(task, ser_ctrl_task, ...)
  └── 闭源依赖: RTMP_OS_TASK_INIT / RtmpOSTaskAttach  (OS 抽象)
```

**ser_exit()** (L327-335): `RtmpOSTaskKill() + NdisFreeSpinLock()`

**mtk_fe_event()** (L337-380, MTK_FE_RESET_RECOVER):
```
  ├── [MTK_FE_START_RESET]  → ser_event_enq(FE_WDMA_RESET)
  ├── [MTK_FE_RESET_DONE]   → ser_event_enq(SER_LV_1_0)
  ├── [MTK_FE_STOP_TRAFFIC] → ser_event_enq(FE_RESET, SER_FE_STOP)
  ├── [MTK_FE_START_TRAFFIC]→ ser_event_enq(FE_RESET, SER_FE_START)
  └── 有源码: ser_event_enq()  (SER 事件队列)
```

**mtk_fe_reset_notifier_init()** (L382-403):
```
  ├── register_netdevice_notifier(&mtk_nb->nb)  → Linux 内核
  ├── rtnl_lock()
  └── call_netdevice_notifiers(MTK_WIFI_CHIP_ONLINE, ...)
```

**wf_reset_ctrl_task()** (L424-449, WF_RESET_SUPPORT 保护):
```
  ├── RtmpOSTaskWait() → wf_reset_func(device)
  └── 有源码: wf_reset_func()  (硬件复位函数)
```

**wf_reset_init()** (L451-472): task 初始化
**wf_reset_exit()** (L474-485): task 销毁

### 3.4 L488-L614: 调试 (STARVATION) + 初始化

**hwctrl_starv_timeout_handle()** (L489-501, DBG_STARVATION):
```
  ├── starvation 检测: 命令在队列中超时未处理
  └── 记录 qsize, id 到 starv_log
```

**hwctrl_starv_block_init()** (L503-514):
```
  └── register_starv_block(block)  → 闭源: starvation 注册子系统
```

**HwCtrlInit()** (L533-543):
```
  ├── [DBG_STARVATION] → hwctrl_starv_block_init()
  └── [ERR_RECOVERY]   → ser_init(pAd)
```

**HwCmdThreadInit()** (L545-577):
```
  ├── spin_lock_init() → Linux 内核
  ├── 队列 head/tail/size 清零
  ├── RtmpOSTaskInit() + RtmpOSTaskAttach(task, HwCtrlThread, ...)
  └── 闭源依赖: RTMP_OS_TASK 抽象
```

**HwCmdThreadExit()** (L579-589):
```
  ├── HwCtrlCmdHandler(ph_dev)  // 刷新剩余命令
  ├── RtmpOSTaskKill()
  └── NdisFreeSpinLock()
```

**HwCtrlExit()** (L591-614):
```
  ├── 清空 hwctrl_ops 函数指针
  ├── [ERR_RECOVERY]     → ser_exit(pAd)
  ├── [DBG_STARVATION]   → unregister_starv_block()
  ├── [hwifi_get_inf_num == 0] → physical_device_proc_handle_exit() + HwCmdThreadExit()
  └── 闭源依赖: physical_device_proc_handle_exit()  (物理设备抽象)
```

### 3.5 L616-L751: 命令入队 (HwCtrlEnqueueCmd)

**HwCtrlEnqueueCmd()** (L616-751):
```
HwCtrlEnqueueCmd(pAd, HwCtrlTxd)
  ├── [NIC_NOT_EXIST] → FAILURE
  ├── os_alloc_mem(HwCmdQElmt)
  ├── [NeedWait] → RTMP_OS_INIT_COMPLETION()
  ├── [InformationBufferLength>0] → os_alloc_mem(buffer) + os_move_mem()
  ├── 设置 command/type/RspBuffer/CallbackFun/pAd
  ├── [RespBufferLength>0] → os_alloc_mem(RspBuffer)
  ├── os_kref_init(&refcnt)
  ├── [CmdQState不可插入 || size>=MAX_LEN] → FAILURE
  ├── 入队 → 链表尾部
  ├── os_kref_get(&refcnt)  // 线程引用
  ├── starv_dbg_get()
  ├── RTCMDUp(&HwCtrlTask)  → 唤醒命令处理线程
  ├── [!NeedWait] → goto end
  ├── [WF_RESET_SUPPORT && reset中 && WIFISYS_LINKDOWN] → wait_time=20000ms
  ├── RTMP_OS_WAIT_FOR_COMPLETION_TIMEOUT(ack_done, wait_time)
  │     └── [超时] → NDIS_STATUS_TIMEOUT
  ├── os_move_mem(RespBuffer, RspBuffer, ...)
  └── os_kref_put(&refcnt, free_hwcmd)
```

### 3.6 L756-L844: 统计 & ops 注册

**Show_HwCtrlStatistic_Proc()** (L756-798):
```
  └── 遍历 HwCmdTable[] 每个子表 → 打印 CmdID/Handler/RfCnt
  └── 打印当前队列中的待处理命令
```

**HWCtrlOpsReg()** (L800-824):
```
HWCtrlOpsReg(pAd)
  ├── 获取 chip_cap->hw_ops_ver
  ├── [WIFI_SYS_FW_V2 && HWCTRL_OP_TYPE_V2] → hw_ctrl_ops_v2_register(hwctrl_ops)
  │     → 定义于 hw_ctrl_ops_v2.c (开源)
  ├── [WIFI_SYS_FW_V1 && HWCTRL_OP_TYPE_V1] → hw_ctrl_ops_v1_register(hwctrl_ops)
  │     → 定义于 hw_ctrl_ops_v1.c (开源)
  └── 注册 wifi_sys_open/close/link_up/link_down/connt_act/disconnt_act/peer_update
```

**hwctrl_queue_len()** (L827-844): 当前队列长度

---

## 4. 条件编译全分支清单

### 4.1 greenap.c 条件编译

| 宏 | 作用域 | 效果 |
|----|--------|------|
| `GREENAP_SUPPORT` | 全文件 (L30,L923) | 整个文件的编译开关 |
| `TXBF_SUPPORT` | L87-L129, L143-L147, L154-L165, L182-L186, L193-L203, L227-L231, L247-L255, L289-L293, L305-L313, L353-L357, L371-L379 | Beamforming 检查使能；不定义时直接返回 TRUE |
| `DOT11_VHT_AC` | L221-L269 | VHT 规则 (rule_3) 编译 |
| `DOT11_HE_AX` | L282-L300, L315-L330 | HE 规则 (rule_4) 编译 |
| `DOT11_EHT_BE` | L339-L391, L409-L411 | EHT 规则 (rule_5) 编译 |
| `HOSTAPD_11R_SUPPORT` / `HOSTAPD_WPA3_SUPPORT` | L444-L448 | greenap_get_allow_status 导出性 |
| `ANTENNA_CONTROL_SUPPORT` | L838-L845, L888-L895 | 天线控制配置覆盖 |
| `PCIE_ASPM_DYM_CTRL_SUPPORT` | L741-L743, L756-L758 | PCIe ASPM 动态控制 |

### 4.2 hw_ctrl_basic.c 条件编译

| 宏 | 作用域 | 效果 |
|----|--------|------|
| `ERR_RECOVERY` | L256-L421, L539-L541, L604-L606 | 错误恢复 (SER) 编译块 |
| `MTK_FE_RESET_RECOVER` | L336-L419 | FE 复位通知器 |
| `WF_RESET_SUPPORT` | L423-L486, L645-L648, L728-L735 | WiFi 复位任务 |
| `DBG_STARVATION` | L169-L172, L238-L240, L488-L516, L536-L538, L607-L609, L647-L649, L718-L720 | 命令饥饿调试 |
| `WIFI_SYS_FW_V2` | L808-L813 | v2 ops 注册 |
| `WIFI_SYS_FW_V1` | L814-L820 | v1 ops 注册 (默认) |
| `SW_CONNECT_SUPPORT` | hw_ctrl.h L59-L63 | 队列容量放大 4x vs 2x |
| `NR_CPUS > 1` | hw_ctrl.h L65-L69 | 调度批次 16 vs 32 |

---

## 5. 有源码识别

### 5.1 一级有源码 (芯片级函数指针)

通过 `RTMP_CHIP_OP` 结构体 (`cmm_chip.h:289`) 间接调用:

```
宏/调用                    有源码函数指针              文件
──────────────────────────  ───────────────────────  ─────────────
RTMP_CHIP_ENABLE_GREENAP →  ops->EnableAPMIMOPS     cmm_chip.h:1294
RTMP_CHIP_DISABLE_GREENAP → ops->DisableAPMIMOPS    cmm_chip.h:1301
```

这些函数指针由芯片初始化代码注册 (通常在 `chips/` 目录下的有源码对象文件中)。

### 5.2 二级有源码 (固件命令)

`enable_greenap()` → `AsicGreenAPOnOffCtrl()`:
```
AsicGreenAPOnOffCtrl()
  ├── UniCmdGreenAPOnOffCtrl()   → chip/mcu/cmm_fw_uni_cmd.c  (统一命令, 开源)
  └── MtCmdExtGreenAPOnOffCtrl() → chip/mcu/mt_cmd.c          (扩展命令, 开源)
  → 最终通过 MCU 接口向固件发送命令 → **MCU 固件二进制 (dl/mt798x-*.tar.xz)**
```

### 5.3 三级有源码 (寄存器级访问)

| 函数/宏 | 访问目标 | 闭源性质 |
|---------|---------|---------|
| `MAC_IO_READ32(hdev_ctrl, RMAC_RMCR, &value)` | MAC 寄存器 | 寄存器地址空间 (芯片手册依赖) |
| `bbp_set_*()` (mmps/txdac/rxpath) | BBP 寄存器 | phy.c 中有开源实现但依赖寄存器偏移 |
| `wlan_config_get_*() / wlan_operate_set_*()` | WiFi 配置层 | 高层封装 (部分开源) |

### 5.4 OS 抽象层有源码

| 抽象调用 | 底层实现 |
|---------|---------|
| `RTMP_SPIN_LOCK/UNLOCK` | Linux spinlock 包装 |
| `RtmpOSTaskWait/Kill/Init/Attach` | Linux kthread 包装 |
| `RTMP_OS_COMPLETE/WAIT_FOR_COMPLETION` | Linux completion 包装 |
| `os_alloc_mem/os_free_mem` | Linux kmalloc/kfree 包装 |
| `os_kref_init/get/put` | Linux kref 包装 |
| `NdisAcquireSpinLock` | spin_lock 包装 (NDIS 兼容层) |

### 5.5 外部模块有源码

| 调用 | 定义文件位置 | 性质 |
|------|-------------|------|
| `HwRecoveryFromError()` | cmm_chip.h:935 (宏为空) / 非HWIFI时为有源码 | SER 恢复 |
| `wf_reset_func()` | cmm_chip.h:943 (extern) | WiFi 复位 |
| `ser_event_enq()` | SER 子系统 | 事件队列 |
| `register_starv_block()` | 调试子系统 | 饥饿检测 |
| `physical_device_*()` | 物理设备抽象 | 设备管理 |
| `hwifi_get_inf_num()` | hwifi 接口 | 接口计数 |

---

## 6. 调用链汇总表

### 6.1 greenap.c 完整调用链

```
用户/上层事件触发
├── greenap_proc()              (L699)
│     ├── hc_get_hw_band_idx()      (开源)
│     ├── greenap_set_capability()  (本文件)
│     ├── IsHcGreenAPActive()       (hdev_ctrl.c, 开源)
│     ├── greenap_get_allow_status()(本文件)
│     └── greenap_check_peer_connection_status() (本文件)
│
├── greenap_check_when_if_down_up() / _ap_bss_change() / _at_link_up_down()
│     └── greenap_check_for_all_bands()
│           ├── greenap_get_suspend_status()
│           └── greenap_check_peer_connection_status()
│                 ├── entry_get() → MAC 表遍历
│                 ├── greenap_rule_check()
│                 │     ├── greenap_rule_1() [B/G]
│                 │     ├── greenap_rule_2() [HT]
│                 │     ├── greenap_rule_3() [VHT, DOT11_VHT_AC]
│                 │     ├── greenap_rule_4() [HE, DOT11_HE_AX]
│                 │     └── greenap_rule_5() [EHT, DOT11_EHT_BE]
│                 │           └── greenap_bf_check()
│                 │                 ├── greenap_ap_ebf_cap()
│                 │                 ├── greenap_ap_ibf_cap()
│                 │                 └── greenap_sta_ebf_cap() → IS_ETXBF_SUP
│                 └── greenap_update()
│                       ├── hc_get_hw_band_idx()
│                       └── RTMP_CHIP_ENABLE/DISABLE_GREENAP (宏)
│                             → RTMP_CHIP_OP.EnableAPMIMOPS / DisableAPMIMOPS
│                             → 【闭源: 芯片级函数指针】
│
├── greenap_suspend() / greenap_resume()
│     ├── greenap_get_capability()
│     ├── greenap_get_suspend_status()
│     ├── IsHcGreenAPActive()
│     └── greenap_check_peer_connection_status()
│
├── greenap_show()               (L765)
│     └── MAC_IO_READ32(hdev_ctrl, RMAC_RMCR, &value) → 【闭源: 寄存器映射】
│
├── greenap_init()              (L34)
│     └── greenap_ctrl 结构体清零
│
├── enable_greenap()             (L733)
│     ├── HcSetGreenAPActive(ad, TRUE)        (开源)
│     ├── RTMP_GREENAP_ON_OFF_CTRL(ad, band, TRUE)
│     │     → hw_ctrl_cmd.c → HwCtrlEnqueueCmd()
│     │     → HwCtrlCmdHandler() → HwCtrlGreenAPOnOff()
│     │     → AsicGreenAPOnOffCtrl()
│     │           ├── UniCmdGreenAPOnOffCtrl() → MCU 统一命令
│     │           └── MtCmdExtGreenAPOnOffCtrl() → MCU 扩展命令
│     │                 → 【有源码: MCU 命令（走 AndesSendCmdMsg → 13层到 writel）】
│     └── [PCIE_ASPM] mt_asic_pcie_aspm_dym_ctrl() → 同模式入队
│
├── disable_greenap()            (L749)
│     └── 同上, 参数为 FALSE
│
├── EnableAPMIMOPSv1/v2         (L805, L823)     [芯片Ops注册候选]
│     ├── bbp_set_mmps/txdac/rxpath → phy/phy.c
│     ├── wlan_operate_set_ht_bw/prim_ch → WiFi 配置层
│     └── [ANTENNA_CONTROL] ad->bAntennaSetAPEnable
│
└── DisableAPMIMOPSv1/v2        (L815, L870)
      └── 同上逆向
```

### 6.2 hw_ctrl_basic.c 完整调用链

```
初始化阶段
├── HwCmdThreadInit(ph_dev)
│     ├── spin_lock_init() → Linux 内核
│     ├── RtmpOSTaskInit(task, "HwCtrlTask_%d", ...) → OS 抽象
│     └── RtmpOSTaskAttach(task, HwCtrlThread, ...)  → OS 抽象
│
├── HwCtrlInit(pAd)
│     ├── [DBG_STARVATION]   hwctrl_starv_block_init() → register_starv_block()【有源码】
│     └── [ERR_RECOVERY]     ser_init() → ser_ctrl_task() → HwRecoveryFromError()【有源码】
│
├── HWCtrlOpsReg(pAd)
│     ├── [WIFI_SYS_FW_V2]   hw_ctrl_ops_v2_register()    (开源)
│     └── [WIFI_SYS_FW_V1]   hw_ctrl_ops_v1_register()    (开源)
│
└── [WF_RESET_SUPPORT] wf_reset_init() → wf_reset_ctrl_task() → wf_reset_func()【有源码】

运行阶段
├── HwCtrlThread()              (L181)
│     └── HwCtrlCmdHandler()    (L113)
│           ├── HwCtrlValidCmd() → HwCmdTable[type] 查表
│           │     └── HwCmdTable (hw_ctrl.c, 开源) 含 10 子表
│           └── Handler(pAd, cmdqelmt) 执行
│
├── HwCtrlEnqueueCmd(pAd, HwCtrlTxd)  (L616)
│     ├── os_alloc_mem / os_move_mem / os_kref_init
│     ├── 入队链表 + RTCMDUp() 唤醒线程
│     ├── [NeedWait] → RTMP_OS_WAIT_FOR_COMPLETION_TIMEOUT()
│     └── os_kref_put(&refcnt, free_hwcmd)
│
└── [ERR_RECOVERY] mtk_fe_event() → ser_event_enq()【有源码】

销毁阶段
├── HwCtrlExit(pAd)
│     ├── [ERR_RECOVERY]     ser_exit()
│     ├── [DBG_STARVATION]   unregister_starv_block()
│     └── HwCmdThreadExit(ph_dev)
│           ├── HwCtrlCmdHandler()  // 刷新
│           └── RtmpOSTaskKill()
│
└── [WF_RESET_SUPPORT] wf_reset_exit()
```

### 6.3 GreenAP 命令完整数据流

```
上层调用 (greenap.c)
  enable_greenap() / disable_greenap()
  │
  ▼
RTMP_GREENAP_ON_OFF_CTRL(ad, ucDbdcIdx, ucGreenAP)
  hw_ctrl_cmd.c:309-318
  │
  ├── 构造 GREENAP_ON_OFF_T 结构
  │
  ▼
HW_CTRL_BASIC_ENQ(pAd, HWCMD_TYPE_RADIO, HWCMD_ID_GREENAP_ON_OFF, ...)
  │
  ├── HwCtrlEnqueueCmd()  ──────────────────────────────────────────┐
  │   hw_ctrl_basic.c:616                                           │
  │   ├── os_alloc_mem(HwCmdQElmt)                                  │
  │   ├── 填充 command=buffer=RspBuffer=CallbackFun                 │
  │   ├── 入队到 pHwCtrl->HwCtrlQ 链表                              │
  │   ├── RTCMDUp() ─────┐                                          │
  │   └── [NeedWait]     │  唤醒 HwCtrlThread()                     │
  │      等待 completion │      │                                    │
  │      超时 100ms      │   HwCtrlCmdHandler()                     │
  │                      │      │                                    │
  │                      │   HwCtrlDequeueCmd()  ← 出队             │
  │                      │      │                                    │
  │                      │   HwCtrlValidCmd()                        │
  │                      │      │                                    │
  │                      │   查找 HwCmdRadioTable                    │
  │                      │      │                                    │
  │                      │   Handler = HwCtrlGreenAPOnOff            │
  │                      │      │                                    │
  │                      │   HwCtrlGreenAPOnOff()                    │
  │                      │   hw_ctrl.c:1768                          │
  │                      │      │                                    │
  │                      │   AsicGreenAPOnOffCtrl(pAd, idx, on)      │
  │                      │   cmm_asic.c:1866                         │
  │                      │      │                                    │
  │                      │   ├── [WIFI_UNIFIED_COMMAND]              │
  │                      │   │   UniCmdGreenAPOnOffCtrl()            │
  │                      │   │   chip/mcu/cmm_fw_uni_cmd.c          │
  │                      │   │      │                                │
  │                      │   │   MCU 统一命令发送                    │
  │                      │   │      │                                │
  │                      │   │   【有源码: MCU 固件二进制】        │
  │                      │   │                                        │
  │                      │   └── MtCmdExtGreenAPOnOffCtrl()           │
  │                      │       chip/mcu/mt_cmd.c                   │
  │                      │          │                                │
  │                      │       MCU 扩展命令发送                    │
  │                      │          │                                │
  │                      │       【有源码: MCU 固件二进制】        │
  │                      │                                            │
  │                      │   RTMP_OS_COMPLETE(&ack_done)             │
  │                      │                                            │
  │  ◄───────────────────┘   os_kref_put(&refcnt, free_hwcmd)       │
  │                                                                  │
  ▼
[PCIE_ASPM_DYM_CTRL_SUPPORT]
  mt_asic_pcie_aspm_dym_ctrl() → 同模式入队 → asic_pcie_aspm_dym_ctrl()
```

---

## 7. 关键架构观察

### 7.1 分层结构

```
应用/MLME 层
    │  greenap_check_when_* / greenap_proc / greenap_suspend / greenap_resume
    ▼
策略层 (greenap.c)
    │  greenap_rule_1~5 / greenap_bf_check / greenap_get_allow_status
    │  → 纯策略判断, 无硬件依赖
    ▼
硬件抽象层 (hw_ctrl)
    │  RTMP_CHIP_ENABLE_GREENAP → RTMP_CHIP_OP 函数指针
    │  RTMP_GREENAP_ON_OFF_CTRL → HwCtrlEnqueueCmd → 命令队列
    │  → 通过命令队列解耦
    ▼
芯片层 (cmm_asic.c → chip/mcu/)
    │  AsicGreenAPOnOffCtrl → MtCmdExtGreenAPOnOffCtrl
    │  → MCU 接口包装
    ▼
固件层 (MCU 二进制)
    │  【闭源: dl/mt798x-*.tar.xz / mt79xx_*.tar.xz】
```

### 7.2 命令队列模式

`hw_ctrl_basic.c` 实现了生产者-消费者模式：

- **生产者**: `HwCtrlEnqueueCmd()` - 任何子系统（包括 GreenAP）将命令打包入队
- **消费者**: `HwCtrlThread()` + `HwCtrlCmdHandler()` - 独立内核线程处理
- **同步**: `NeedWait` + `RTMP_OS_COMPLETE` + 超时机制（默认 100ms）
- **保护**: 队列长度限流 + starvation 检测 + RCU stall 预防

### 7.3 GreenAP 准入规则汇总

| 规则 | 模式 | 1SS 条件 | BF 检查 | 带宽限制 |
|------|------|---------|---------|---------|
| rule_1 | B/G(CCK/OFDM) | 总是 | TXBF_SUPPORT | 无 |
| rule_2 | HT(HTMIX/GF) | MCS ≤ 7 | TXBF_SUPPORT | 无 |
| rule_3 | VHT | 1SS 非零 2/3/4SS 零 | TXBF_SUPPORT | ch_width 1/2 时禁止 |
| rule_4 | HE | he80[0]!=3, [1/2/3]==3 | TXBF_SUPPORT | UL-MU-MIMO 时禁止 |
| rule_5 | EHT | 20M: mcs0_7≤1 && mcs8_9≤1; 80M: mcs0_9≤1 && mcs10_13≤1 | TXBF_SUPPORT | 2G 无 40MHz 时只能 20M |

最终准入 = `greenap_allow` (纯AP模式) && `!suspend` && `(rule_1 || rule_2 || rule_3 || rule_4 || [EHT]rule_5)`

### 7.4 闭源依赖评级

| 级别 | 描述 | 影响范围 |
|------|------|---------|
| **Blocking** | MCU 固件二进制 | GreenAP 硬件控制最终执行 |
| **Blocking** | RTMP_CHIP_OP.EnableAPMIMOPS | 芯片级省电操作（MIMO省电/天线控制） |
| **Config** | MAC 寄存器地址 (RMAC_RMCR) | greenap_show 调试读取 |
| **Optional** | PCIe ASPM 控制 | ASPM 电源优化 |
| **Config** | BBP 寄存器偏移 | v1/v2 天线路径控制 |
| **Abstracted** | OS 任务/锁/同步 | Linux 内核包装（可替换） |
| **Abstracted** | SER/WiFi Reset | 错误恢复（非核心功能） |

---

*追溯结束。生成于 2026-07-11，基于 media_tek Wi-Fi 7 SDK 开源部分 (mt_wifi7/src/mt_wifi)。*
