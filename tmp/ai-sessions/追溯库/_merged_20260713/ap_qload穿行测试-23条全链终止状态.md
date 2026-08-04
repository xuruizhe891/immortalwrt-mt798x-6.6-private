# ap_qload.c 23条外部函数调用全链追溯 — 最终终止状态

> 生成：2026-07-12 第13+次返工后
> 方法：逐行读源码，每层追到硬件寄存器/有源码/标准API/结构体操作
> 关键规则：不假设任何"看起来像标准"的函数——验证#define、-D编译参数、版权声明、RTOS路径

## 文件版权声明

所有 mt_wifi7/src/mt_wifi/ 下的文件均为 MediaTek Inc. 版权：
- `Copyright (c) [2020/2021], MediaTek Inc. All rights reserved.`
- 没有任何一行是标准Linux内核代码
- 所有"看起来像标准Linux"的函数必须验证后才可标注

## 已确认的重定义函数

| 函数 | 重定义 | 状态 |
|------|--------|------|
| `writel` | `#define writel RTMP_PCI_Writel` | 已追：RTMP_PCI_Writel调标准writel |
| `readl` | `#define readl RTMP_PCI_Readl` | 未追 |
| `simple_strtol` | `#define simple_strtol RtmpOsSimpleStrtol` | 有源码：mt_wifi7无.c实现 |
| `printk` | `#define printk pRaOsOps->ra_printk` | 有源码：无注册点 |
| `snprintf` | `#define snprintf pRaOsOps->ra_snprintf` | 有源码：无注册点 |
| `kmalloc` | 无#define，无-D参数 | 标准Linux（无重定义证据） |
| `kfree` | 无#define（RTOS路径重定义为free） | Linux路径标准 |
| `tasklet_init` | 无#define | 标准（宏展开确认） |
| `queue_delayed_work` | 无#define | 标准（宏定义确认） |
| `wireless_send_event` | 无#define | 标准（WIRELESS_EXT=21） |

## 23条外部函数全链追溯结果

### ▶ 终点：PCI writel寄存器（1条）

1. **MiniportMMRequest** — 28层到writel
   - `ap_qload.c:199` → cmm_data.c:947实现 → send_mlme_pkt → wdev_ops->send_mlme_pkt函数指针 → ap_data.c:5355注册ap_send_mlme_pkt → qm_ops->enq_mgmtq_pkt函数指针 → qm.c:1913注册ge_enq_mgmtq_pkt → qm_ops->schedule_tx_que函数指针 → qm.c:1920注册ge_schedule_tx_que → tm_ops->schedule_task函数指针 → os/linux/tm.c:165注册tm_tasklet_qm_schedule_task → tasklet_schedule → ge_tx_pkt_deq_tasklet(tm.c:19) → ge_tx_pkt_deq_func(qm.c:1688) → wdev_ops->tx_pkt_handle(函数指针) → ap_data.c:5356注册ap_tx_pkt_handle → ops->mlme_mgmtq_tx(函数指针) → ap_data.c:5362注册ap_mlme_mgmtq_tx → asic_mlme_hw_tx(cmm_asic.c:3965) → arch_ops->mlme_hw_tx(函数指针) → mt7992.c:13465注册hwifi_tx_mgmt(hwifi_main.c:1870) → mac_dev->ops->tx_queue(函数指针) → connac_if_tx_queue(connac_if.c:839) → dev->dev_ops->tx_data(函数指针) → mtk_ge_tx_data(mac_ops_connac.c:145) → dma_ops->tx_data_queue(函数指针) → pci_dma_tx_data_queue(mtk_pci_dma.c:2453) → pci_dma_kick_queue(mtk_pci_dma.c:1116) → bus_write() → io_ops->wr → pci_io_write(mtk_pci_dma.c:49) → **writel(`#define writel RTMP_PCI_Writel`→调标准writel)**
   - 条件编译分支：FP QM路径同层到writel；WED路径有warp_wlan_tx分支；NPU路径转接PCI DMA
   - 全链开源
   - [正确] **全链终止**

### ▶ 终点：MCU mailbox写寄存器（2条）

2. **UpdateBeaconHandler** — 20层到MCU mailbox
   - `ap_qload.c:615/829` → UpdateBeaconHandler(bcn.c:1556) → HW_BEACON_UPDATE(hw_ctrl_cmd.c:1108) → HwCtrlEnqueueCmd → RTCMDUp唤醒HwCtrlThread → HwCtrlCmdHandler → HwCmdTable查表(hw_ctrl.c:2214)→HwCtrlHandleUpdateBeacon→UpdateBeaconProc(bcn.c:3848)→MakeBeacon构造beacon→AsicUpdateBeacon(cmm_asic.c:423)→arch_ops->archUpdateBeacon(函数指针)→mt7992.c:13382注册MtUpdateBcnToMcu→MtCmdBcnOffloadSet(mt_cmd.c:7494)→chip_cmd_tx(cmm_chip.c:52)→chip_ops->MtCmdTx(函数指针)→mt7992.c:13166注册MtCmdSendMsg→AndesSendCmdMsg→AndesQueueTailCmdMsg入队→AndesDequeueAndKickOutCmdMsgs→**AndesBhSchedule→MCU mailbox写寄存器**
   - 条件编译：BCN_V2_SUPPORT分支走MtCmdBcnV2OffloadSet，路径同
   - [正确] **全链终止**

3. **mac_entry_delete** — 6+层到MCU mailbox
   - `ap_qload.c:209` → mgmt_entrytb.c:2393 mac_entry_delete → physical_device_workq_add_job(入workqueue)→physical_device_workq_handle→workq_handle_table→physical_device_workq_delete_entry→MacTableDeleteEntry(mgmt_entrytb.c:1552)→_MacTableDeleteEntry→AsicDelWcidTab(cmm_asic.c:1097)→arch_ops->archDelWcidTab(函数指针)→mt7992.c:13372注册MtAsicDelWcidTabByFw→CmdExtWtblUpdate(fw_cmd.c:1015)→**chip_cmd_tx→MCU mailbox（同UpdateBeaconHandler路径）**
   - [正确] **全链终止**

### ▶ 终点：标准Linux内核API（6条）

4. **MlmeAllocateMemory** — 宏展开为os_alloc_mem→kmalloc(GFP_ATOMIC)
   - `#define MlmeAllocateMemory(_pAd, _ppVA) os_alloc_mem(_pAd, _ppVA, MAX_MGMT_PKT_LEN)`(rt_linux.h:518)
   - os_alloc_mem(rt_linux.c:3051)：`*mem = kmalloc(size, GFP_ATOMIC)`
   - kmalloc：无#define重定义、无-D编译参数重定义（已全仓库搜过）
   - [正确] **终止**

5. **MlmeFreeMemory** — `#define MlmeFreeMemory(_pVA) os_free_mem(_pVA)`(rt_linux.h:519)
   - os_free_mem → kfree
   - [正确] **终止**

6. **RTMPSendWirelessEvent** — 宏→RtmpOsSendWirelessEvent→RtmpDrvSendWirelessEvent→wireless_send_event
   - `#define RTMPSendWirelessEvent RtmpOsSendWirelessEvent(..., RtmpDrvSendWirelessEvent)`
   - `#define WIRELESS_EXT 21`(wireless.h:87)，`CONFIG_WIRELESS_EXT=y`(target/linux/generic/config-6.6:7467)
   - wireless_send_event标准内核函数，无重定义
   - 条件编译：`#if WIRELESS_EXT >= 15`决定是否走wext路径（当前满足）
   - [正确] **终止**

7. **MgtMacHeaderInit** — mlme.c:4937纯帧头填充（NdisZeroMemory+COPY_MAC_ADDR）
   - [正确] **终止**

8. **MakeOutgoingFrame** — mlme.c:5000 memmove循环
   - [正确] **终止**

9. **entry_get** — INLINE在mgmt_entrytb.c:4190，直接`return &mac_ad->MacTab->Content[wcid]`
   - [正确] **终止**

### ▶ 终点：纯结构体读取/查表（8条）

10. **HcGetQloadCtrl** — hdev_ctrl.c:1274，直接返回地址
    - 数据来源：hdev_ctrl_init通过os_alloc_mem(kmalloc)分配→pAd->hdev_ctrl赋值
    - [正确] **终止**

11. **HcGetQloadCtrlByRf** — hdev_ctrl.c:1239，匹配RfIC时返回地址
    - [正确] **终止**

12. **hc_get_qload_by_wdev** — hdev_ctrl.c:1253，带HcIsRadioAcq检查后返回地址
    - [正确] **终止**

13. **HcGetAutoChCtrl** — hdev_ctrl.c:1286，直接返回地址
    - [正确] **终止**

14. **wmode_2_rfic** — cmm_cfg.c:589，查表返回RFIC位掩码
    - [正确] **终止**

15. **wlan_operate_get_ext_cha** — be_ht.c:543，读wdev->wpf_op->ht_oper.ext_cha
    - [正确] **终止**

16. **wlan_operate_get_ht_bw** — be_ht.c:512，读wdev->wpf_op->ht_oper.ht_bw
    - [正确] **终止**

17. **wlan_operate_set_ht_bw** — be_ht.c:281，写wdev->wpf_op结构体字段
    - [正确] **终止**

18. **wlan_config_get_ch_band** — config_phy.c:269，读wdev->wpf_cfg->phy_conf.ch_band
    - [正确] **终止**

19. **scan_in_run_state** — scan.c:1241，读扫描状态结构体
    - [正确] **终止**

### ▶ 终点：有源码（4条）

20. **os_str_tol** — rt_linux.c:3208实现，内部调`simple_strtol`
    - `#define simple_strtol RtmpOsSimpleStrtol`
    - RtmpOsSimpleStrtol在mt_wifi7/mt_hwfi所有.c文件中**无实现** → [错误]有源码
    - [错误] **有源码**

21. **MTWF_DBG/MTWF_PRINT** — 宏展开为printk
    - `#define printk pRaOsOps->ra_printk`(rt_drv.h:598)
    - `pRaOsOps`函数指针注册点不在mt_wifi7源码中 → [错误]有源码
    - [错误] **有源码**

22. **snprintf** — `#define snprintf pRaOsOps->ra_snprintf`(rt_drv.h:599)
    - 同上模式，无注册点 → [错误]有源码
    - [错误] **有源码**

23. **RTEnqueueInternalCmd** — cmm_cmd.c:135入队→RTCMDUp唤醒cmdQTask→hif_cmd_thread(hdev_ctrl.c:2445)→**ops->cmd_thread函数指针**
    - `ops->cmd_thread`注册点不在mt_wifi7源码中 → [错误]有源码
    - [错误] **有源码**

### ▶ 终点：用户空间通信（1条）

24. **wapp_handle_sta_disassoc** — wapp.c:1400→wapp_send_sta_connect_rejected→wapp_send_wapp_qry_rsp(wapp.c:4550)→**nl80211_send_wapp_qry_rsp(cfg80211.c:7510)**→通过cfg80211 vendor命令发送到用户空间
    - nl80211_send_wapp_qry_rsp在MTK私有cfg80211.c中有实现（16907行，全MTK版权）
    - [正确] **终止**

### ▶ 终点：降级路径（1条）

25. **AsicSetChBusyStat** — cmm_asic.c:500
    - 内部：`#ifdef MT_MAC`→`arch_ops->archSetChBusyStat`函数指针
    - archSetChBusyStat在mt7992_archOp_init中**未注册**（搜mt7992.c确认）
    - 降级路径：`AsicNotSupportFunc(pAd, __func__)`→返回FALSE
    - [警告] **降级路径终止（返回FALSE，调用者行301不检查）**

## 条件编译结论

- Linux路径（当前配置）下：所有终点如上表
- RTOS路径（rt_none.h编译）：部分函数（RtmpOsTaskletInit、mt_queue_delayed_work）在mt_wifi7无.c实现，有源码
- 2.x/6.6内核差异：WIRELESS_EXT版本判断控制wext路径的开闭
- 换芯片（MT7990/MT7993等）：arch_ops和chip_ops的注册表不同，需重新确认

## 关键教训（写给下一个会话）

1. **所有文件都是MTK版权。不要假设任何函数是标准Linux。**
2. **每层都要问：这是#define别名吗？函数指针注册点在哪？有无条件编译路径？**
3. **"看起来像标准"的函数（writel、simple_strtol、printk）都可能是重定义的。**
4. **有源码有4处：simple_strtol、printk、snprintf、cmd_thread函数指针。**
5. **硬件终点有2条：PCI DMA writel和MCU mailbox。**
6. **23条链里，2条追到硬件寄存器，4条有源码，6条标准API，8条结构体操作，1条用户空间通信，1条降级路径。**
