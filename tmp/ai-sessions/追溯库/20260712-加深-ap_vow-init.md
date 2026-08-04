# 全链追溯报告：ap_vow.c vow_init

> 追溯日期：2026-07-12
> 入口：`ap_vow.c:1309`
> 目标：完整追踪 `vow_init` 所有调用链

---

## 调用链编号-01
入口：`ap_vow.c:1309` → `ap_vow.c:1140`
函数名：`vow_init_feature_by_chip`（static void）
调用者代码摘要：
```c
// ap_vow.c:1321
vow_init_feature_by_chip(pad);
```
被调用函数实现（ap_vow.c:1140-1156）：
```c
static void vow_init_feature_by_chip(PRTMP_ADAPTER pAd)
{
    pAd->vow_gen.VOW_FEATURE = 0;
    pAd->vow_gen.VOW_FEATURE |= VOW_FEATURE_ATF;
    pAd->vow_gen.VOW_FEATURE |= VOW_FEATURE_BWCTRL;
    if ((!(IS_MT7915(pAd) || IS_MT7915_6E(pAd))) && (pAd->vow_gen.VOW_GEN >= VOW_GEN_FALCON))
        pAd->vow_gen.VOW_FEATURE |= VOW_FEATURE_BWCG;
    pAd->vow_gen.VOW_BWC_GROUP_MIN = UMAC_BWC_GROUP_MIN;
    pAd->vow_gen.VOW_BWC_GROUP_MAX = UMAC_BWC_GROUP_MAX;
    if (pAd->vow_gen.VOW_GEN == VOW_GEN_FALCON) {
        pAd->vow_gen.VOW_BWC_GROUP_MIN = UMAC_FALCON_BWC_GROUP_MIN;
        pAd->vow_gen.VOW_BWC_GROUP_MAX = UMAC_FALCON_BWC_GROUP_MAX;
    }
}
```
返回值处理：static void，无返回值
异常路径：无
关键变量：`pAd->vow_gen.VOW_FEATURE` 按位或 VOW_FEATURE_ATF | VOW_FEATURE_BWCTRL [| VOW_FEATURE_BWCG]

## 调用链编号-02
入口：`ap_vow.c:1309` → `ap_vow.c:1387`
函数名：`vow_init_CR_offset`（VOID）
调用者代码摘要：
```c
// ap_vow.c:1325
vow_init_CR_offset(pad);
```
被调用函数实现（ap_vow.c:1387-1440）：设置 CR 偏移量寄存器定义值
- VOW_GEN_1 分支（line 1389-1404）：STABEGIN=0, BITMAPBEGIN=0, BSS_OFFSET=32, FACTOR=3
- VOW_GEN_2 分支（line 1405-1420）：STABEGIN=68, BITMAPBEGIN=52, BSS_OFFSET=0, FACTOR=2
- VOW_GEN_TALOS 分支（line 1421-1439）：STABEGIN=28, BITMAPBEGIN=12, BSS_OFFSET=0, FACTOR=2
返回值处理：VOID，无返回值
异常路径：无
关键变量：`pad->vow_gen.VOW_GEN` 决定分支

## 调用链编号-03
入口：`ap_vow.c:1309` → `ap_vow.c:1442`
函数名：`vow_init_sta`（VOID）
调用者代码摘要：
```c
// ap_vow.c:1328
vow_init_sta(pad);
```
被调用函数实现（ap_vow.c:1442-1500）：
- WIFI_UNIFIED_COMMAND 条件编译限定（line 1449-1451）
- ATF 禁用时设置 sta_max_wait_time = 1（256us）（line 1454-1455）
- 调用 vow_set_sta_DWRR_max_time / uni_cmd_vow_set_sta_DWRR_max_time（line 1458-1463）
- 若 TestModeEn 则直接 return（line 1466-1467）
- 若 VOW 禁用则直接 return（line 1470-1471）
- 设置 station DWRR quantum（line 1474-1479）
- 若 VOW_GEN < VOW_GEN_BESRA，逐 station 循环配置（line 1481-1498）
返回值处理：VOID，无返回值
异常路径：TestModeEn 跳过/ VOW 禁用跳过（line 1466-1471）

## 调用链编号-04
入口：`vow_init_sta:1442` → `ap_vow.c:263`
函数名：`vow_set_sta_DWRR_max_time`（INT）
调用链：`vow_init_sta` line 1463 → `vow_set_sta_DWRR_max_time`
调用者代码摘要：
```c
// ap_vow.c:1458-1463
#ifdef WIFI_UNIFIED_COMMAND
    if (pChipCap->uni_cmd_support)
        ret = uni_cmd_vow_set_sta_DWRR_max_time(pad);  // 条件编译分支
    else
#endif
        ret = vow_set_sta_DWRR_max_time(pad);
```
被调用函数实现（ap_vow.c:263-280）：
```c
INT vow_set_sta_DWRR_max_time(PRTMP_ADAPTER pad)
{
    EXT_CMD_VOW_DRR_CTRL_T sta_ctrl;
    INT32 ret;
    NdisZeroMemory(&sta_ctrl, sizeof(sta_ctrl));
    sta_ctrl.u4CtrlFieldID = ENUM_VOW_DRR_CTRL_FIELD_AIRTIME_DEFICIT_BOUND;
    sta_ctrl.rAirTimeCtrlValue.u4ComValue = pad->vow_cfg.sta_max_wait_time;
    // 宏：CFG_BIG_ENDIAN 条件字节序转换
    ret = MtCmdSetVoWDRRCtrl(pad, &sta_ctrl);
    return ret;
}
```
返回值处理：INT ret 赋值给 `vow_init_sta` 的局部变量 `ret`，未检查
异常路径：ret 未检查
关键变量：`pad->vow_cfg.sta_max_wait_time` → 写入 MCU 命令
外部边界调用：`MtCmdSetVoWDRRCtrl`（在 `mcu/mt_cmd.h` 中声明）

## 调用链编号-05
入口：`vow_init_sta:1442` → `ap_vow.c:121`
函数名：`vow_set_sta`（INT32）
调用链：`vow_init_sta` line 1479 → `vow_set_sta(pad, VOW_ALL_STA, ENUM_VOW_DRR_CTRL_FIELD_AIRTIME_QUANTUM_ALL)`
调用者代码摘要：
```c
// ap_vow.c:1474-1479
#ifdef WIFI_UNIFIED_COMMAND
    if (pChipCap->uni_cmd_support) {
        ret = uni_cmd_vow_set_sta(pad, VOW_ALL_STA, ENUM_VOW_DRR_CTRL_FIELD_AIRTIME_QUANTUM_ALL);
    } else
#endif
        ret = vow_set_sta(pad, VOW_ALL_STA, ENUM_VOW_DRR_CTRL_FIELD_AIRTIME_QUANTUM_ALL);
```
被调用函数实现（ap_vow.c:121-260）：复杂的 switch case
- subcmd=ENUM_VOW_DRR_CTRL_FIELD_AIRTIME_QUANTUM_ALL 的处理（line 224-237）：循环 VOW_MAX_STA_DWRR_NUM 次填充 quantum 数组
- 最终调用：`MtCmdSetVoWDRRCtrl(pad, &sta_ctrl)`（line 256）
返回值处理：INT32 ret 返回，赋值给局部变量 ret，未检查
异常路径：ret 未检查
循环：line 228 VOW_MAX_STA_DWRR_NUM 次填充
外部边界：`MtCmdSetVoWDRRCtrl`

## 调用链编号-06
入口：`vow_init_sta:1442` → `ap_vow.c:121`
函数名：`vow_set_sta`（重复调用，见调用链编号-05）
调用链：`vow_init_sta` line 1486-1496 → `vow_set_sta(pad, i, ENUM_VOW_DRR_CTRL_FIELD_STA_BSS_GROUP)` 等
（仅在 VOW_GEN < VOW_GEN_BESRA 时进入循环）
被调用函数实现：同上（line 121-260）
- subcmd=ENUM_VOW_DRR_CTRL_FIELD_STA_BSS_GROUP: 设置 station group（line 148-153）
- subcmd=ENUM_VOW_DRR_CTRL_FIELD_STA_PAUSE_SETTING: 设置 paused 状态（line 240-248）
- subcmd=ENUM_VOW_DRR_CTRL_FIELD_STA_ALL: 完整配置（line 132-146）
循环：line 1483 `for (i = 0; i < wtbl_max_num; i++)`
外部边界：`MtCmdSetVoWDRRCtrl`

---

### 区间 [1309-1608] 汇总
条件编译宏出现位置：
- `WIFI_UNIFIED_COMMAND`：1313, 1336, 1449, 1458, 1474, 1484
- `CFG_BIG_ENDIAN`：150-152, 157-159, 163-165, 169-171, 176-178, 183-185, 190-192, 197-199, 219-221, 242-244, 271-273, 470-472

新发现函数名：
- `vow_init_feature_by_chip`（ap_vow.c:1140）
- `vow_init_CR_offset`（ap_vow.c:1387）
- `vow_init_sta`（ap_vow.c:1442）
- `vow_init_group`（ap_vow.c:1502，待读）
- `vow_set_sta`（ap_vow.c:121）
- `vow_set_sta_DWRR_max_time`（ap_vow.c:263）
- `vow_set_feature_all`（ap_vow.c:485）
- `MtCmdSetVoWDRRCtrl`（外部，mcu/mt_cmd.h）

函数指针/ops调用：无

锁操作行号：无

内存操作行号：
- NdisZeroMemory：127, 268, 334, 467, 492, 638

循环行号：
- 228（VOW_MAX_STA_DWRR_NUM）
- 407（VOW_MAX_GROUP_NUM）
- 438（VOW_MAX_GROUP_NUM）
- 532（VOW_MAX_GROUP_NUM）
- 535（VOW_MAX_GROUP_NUM）
- 540（CFG_WIFI_RAM_BAND_NUM）
- 543（CFG_WIFI_RAM_BAND_NUM）
- 547（VOW_MAX_GROUP_NUM）
- 551（VOW_MAX_GROUP_NUM）
- 1483（wtbl_max_num）

---

## 调用链编号-07
入口：`vow_init_sta:1442`（内部检查点）→ `ap_vow.c:1470`
函数名：`vow_is_enabled(pad)`（BOOLEAN）
实现（ap_vow.c:1112-1119）：
```c
BOOLEAN vow_is_enabled(PRTMP_ADAPTER pad)
{
#ifdef VOW_SUPPORT
    return (pad->vow_cfg.en_bw_ctrl || pad->vow_cfg.en_airtime_fairness);
#else
    return FALSE;
#endif
}
```
返回值处理：if FALSE → 直接 return，跳过所有后续配置（line 1470-1471、1510-1511、1634-1643、1678-1679）
异常路径：`VOW_SUPPORT` 未定义时恒返回 FALSE，所有 VOW 配置被跳过

## 调用链编号-08
入口：`vow_init:1309` → `ap_vow.c:1103`
函数名：`vow_is_supported(pad)`（BOOLEAN）
调用链：`vow_variable_reset:1205` → `vow_is_supported`
实现（ap_vow.c:1103-1110）：
```c
BOOLEAN vow_is_supported(PRTMP_ADAPTER pad)
{
#ifdef VOW_SUPPORT
    return TRUE;
#else
    return FALSE;
#endif
}
```
返回值处理：if FALSE → return，跳过所有配置初始化（line 1205-1206）
异常路径：VOW_SUPPORT 未定义时全部跳过

## 调用链编号-09
入口：`vow_init:1309` → `ap_vow.c:329`
函数名：`vow_set_group(PRTMP_ADAPTER pad, UINT8 group_id, UINT32 subcmd)`（INT）
调用链：`vow_init_group:1522/1530` → `vow_set_group`
调用者代码摘要：
```c
// ap_vow.c:1517-1530
ret = vow_set_group(pad, VOW_ALL_GROUP, ENUM_BSSGROUP_CTRL_BW_GROUP_QUANTUM_ALL);
ret = vow_set_group(pad, VOW_ALL_GROUP, ENUM_BSSGROUP_CTRL_ALL_ITEM_FOR_ALL_GROUP);
```
被调用函数实现（ap_vow.c:329-456）：填充 `EXT_CMD_BSS_CTRL_T`，调用 `vow_fill_group_all`（line 341），最终调用 `MtCmdSetVoWGroupCtrl(pad, &group_ctrl)`（line 452）
返回值处理：INT ret 被赋值后未检查
循环：line 407 VOW_MAX_GROUP_NUM 次（ALL_ITEM_FOR_ALL_GROUP），line 438 VOW_MAX_GROUP_NUM 次（BW_GROUP_QUANTUM_ALL）
外部边界：`MtCmdSetVoWGroupCtrl`

## 调用链编号-10
入口：`vow_init:1309` → `ap_vow.c:459`
函数名：`vow_set_group_DWRR_max_time(PRTMP_ADAPTER pad)`（INT）
调用链：`vow_init_group:1539` → `vow_set_group_DWRR_max_time`
实现（ap_vow.c:459-479）：
- 检查 `VOW_FEATURE & VOW_FEATURE_BWCTRL`，不满足则返回0（line 464-465）
- 填充 `ENUM_VOW_DRR_CTRL_FIELD_BW_DEFICIT_BOUND` 命令，调用 `MtCmdSetVoWDRRCtrl`
返回值处理：INT ret 未检查
异常路径：`VOW_FEATURE_BWCTRL` 未设置时直接返回 0（静默消耗）

## 调用链编号-11
入口：`vow_init:1309` → `ap_vow.c:944`
函数名：`vow_set_at_estimator(PRTMP_ADAPTER pad, UINT32 subcmd)`（INT）
调用链：`vow_init_group:1552` → `vow_set_at_estimator`
调用者代码摘要：
```c
// ap_vow.c:1547-1552
vow_set_at_estimator(pad, ENUM_AT_PROC_EST_FEATURE_CTRL);
```
实现（ap_vow.c:944-983）：填充 `EXT_CMD_AT_PROC_MODULE_CTRL_T`，调用 `MtCmdSetVoWModuleCtrl`
返回值处理：INT ret 被忽略
异常路径：无

## 调用链编号-12
入口：`vow_init:1309` → `ap_vow.c:633`
函数名：`vow_set_rx_airtime(PRTMP_ADAPTER pad, UINT8 cmd, UINT32 subcmd)`（INT）
调用链：`vow_init_rx:1591-1597`（多次调用）→ `vow_set_rx_airtime`
调用者代码摘要：
```c
// ap_vow.c:1591-1597
ret = vow_set_rx_airtime(pad, ENUM_RX_AT_BITWISE_CTRL, ENUM_RX_AT_BITWISE_SUB_TYPE_AIRTIME_CLR);
ret = vow_set_rx_airtime(pad, ENUM_RX_AT_FEATURE_CTRL, ENUM_RX_AT_FEATURE_SUB_TYPE_AIRTIME_EN);
ret = vow_set_rx_airtime(pad, ENUM_RX_AT_FEATURE_CTRL, ENUM_RX_AT_FEATURE_SUB_TYPE_EARLYEND_EN);
ret = vow_set_rx_airtime(pad, ENUM_RX_AT_TIMER_VALUE_CTRL, ENUM_RX_AT_TIME_VALUE_SUB_TYPE_ED_OFFSET_CTRL);
```
实现（ap_vow.c:633-731）：填充 `EXT_CMD_RX_AT_CTRL_T`，调用 `MtCmdSetVoWRxAirtimeCtrl`
返回值处理：所有 ret 赋值后未检查，直到 line 1657-1659 才统一检查 `ret != NDIS_STATUS_SUCCESS` 打印失败日志
异常路径：众多 subcmd 分支中有多个 "Not implemented yet"（line 656, 684）和 "No such sub command"（line 668, 690, 706, 717, 723）的默认分支

## 调用链编号-13
入口：`ap_vow.c:633` → `ap_vow.c:779`
函数名：`vow_set_backoff_time(PRTMP_ADAPTER pad, UINT8 target)`（INT）
调用链：`vow_init_rx:1600-1610`（多次调用）→ `vow_set_backoff_time`
调用者代码摘要：
```c
// ap_vow.c:1599-1610
ret = vow_set_backoff_time(pad, ENUM_RX_AT_OBSS);
ret = vow_set_backoff_time(pad, ENUM_RX_AT_NON_QOS);
ret = vow_set_backoff_time(pad, ENUM_RX_AT_WMM_GROUP_PEPEATER);
ret = vow_set_backoff_time(pad, ENUM_RX_AT_WMM_GROUP_STA);
for (i = 0; i < VOW_MAX_WMM_SET_NUM; i++)
    ret = vow_set_backoff_time(pad, i);
```
实现（ap_vow.c:779-888）：switch(target) 填充不同的 backoff time 值，调用 `MtCmdSetVoWRxAirtimeCtrl`
返回值处理：所有 ret 被覆盖赋值，从未逐次检查
循环：line 1609 VOW_MAX_WMM_SET_NUM=4 次

## 调用链编号-14
入口：`vow_init:1309` → `ap_vow.c:734`
函数名：`vow_set_wmm_selection(PRTMP_ADAPTER pad, UINT8 om)`（INT）
调用链：`vow_init_rx:1630` → `vow_set_wmm_selection`（循环内）
实现（ap_vow.c:734-754）：调用 `MtCmdSetVoWRxAirtimeCtrl`
循环：line 1624 VOW_MAX_WMM_SET_NUM=4 次
返回值处理：未检查

## 调用链编号-15
入口：`vow_init:1309` → `ap_vow.c:757`
函数名：`vow_set_mbss2wmm_map(PRTMP_ADAPTER pad, UINT8 bss_idx)`（INT）
调用链：`vow_init_rx:1620` → `vow_set_mbss2wmm_map`（循环内）
实现（ap_vow.c:757-776）：调用 `MtCmdSetVoWRxAirtimeCtrl`
循环：line 1614 VOW_MAX_GROUP_NUM=16 次
返回值处理：未检查

## 调用链编号-16
入口：`vow_init:1309` → `ap_vow.c:632-731`
函数名：`vow_set_rx_airtime`（early_end_en disable）
调用链：`vow_init_rx:1638-1641` → `vow_set_rx_airtime`（disable early end when VOW disabled）
实现：当 vow_is_enabled=FALSE 时，`pad->vow_rx_time_cfg.rx_early_end_en = FALSE`，然后调用 `vow_set_rx_airtime` 写入硬件

## 调用链编号-17
入口：`vow_init:1309` → `ap_vow.c:985`
函数名：`vow_set_at_estimator_group(PRTMP_ADAPTER pad, UINT32 subcmd, UINT8 group_id)`（INT）
调用链：`vow_init_rx:1653` → `vow_set_at_estimator_group`（循环内，受 `VOW_FEATURE_BWCTRL` 条件控制）
实现（ap_vow.c:985-1034）：填充 group ratio，调用 `MtCmdSetVoWModuleCtrl`
循环：line 1647 VOW_MAX_GROUP_NUM=16 次

## 调用链编号-18
入口：`vow_init:1309` → `ap_vow.c:1663`
函数名：`vow_init_misc(PRTMP_ADAPTER pad)`（VOID）
完整实现（ap_vow.c:1663-1719）：
```c
VOID vow_init_misc(PRTMP_ADAPTER pad)
{
    UINT32 reg32 = 0, i;
    // WIFI_UNIFIED_COMMAND: pChipCap = hc_get_chip_cap(pad->hdev_ctrl);
    if (pad->vow_gen.VOW_GEN == VOW_GEN_1) {
        // 写硬件寄存器 AGG_SCR | RTS_FAIL_CHARGE_DIS
        HW_IO_READ32(pad->hdev_ctrl, AGG_SCR, &reg32);
        reg32 |= RTS_FAIL_CHARGE_DIS;
        HW_IO_WRITE32(pad->hdev_ctrl, AGG_SCR, reg32);
    }
    if (vow_is_enabled(pad) == FALSE) return;
    if (pad->vow_gen.VOW_GEN == VOW_GEN_1) {
        // 写多个硬件寄存器: TMAC_TCR, RMAC_RSVD0, VOW_CONTROL
    }
    if (vow_watf_is_enabled(pad))
        // 设置 WATF quantum
    else
        // 设置默认 quantum
    for (i = 0; i < VOW_WATF_LEVEL_NUM; i++)
        vow_set_sta(pad, VOW_ALL_STA, ENUM_VOW_DRR_CTRL_FIELD_AIRTIME_QUANTUM_L0 + i);
}
```
关键操作：
- 直接硬件寄存器读写：AGG_SCR（line 1672-1674）、TMAC_TCR（line 1684-1686）、RMAC_RSVD0（line 1689-1691）、VOW_CONTROL（line 1694-1696）
- 循环：line 1711 VOW_WATF_LEVEL_NUM=4 次
- 条件编译分支：WIFI_UNIFIED_COMMAND（line 1712-1716）
异常路径：vow_is_enabled=FALSE → return（line 1678-1679）

## 调用链编号-19
入口：`vow_init_misc:1699` → `ap_vow.c:1130`
函数名：`vow_watf_is_enabled(PRTMP_ADAPTER pad)`（BOOLEAN）
实现（ap_vow.c:1130-1138）：
```c
BOOLEAN vow_watf_is_enabled(PRTMP_ADAPTER pad)
{
#ifdef VOW_SUPPORT
    return pad->vow_watf_en;
#else
    return FALSE;
#endif
}
```
返回值处理：决定分支（line 1699-1709），选择 WATF quantum 或默认 quantum

## 调用链编号-20
入口：`vow_init:1309` → `ap_vow.c:485`
函数名：`vow_set_feature_all(PRTMP_ADAPTER pad)`（INT）
完整实现（ap_vow.c:485-627）：最复杂的子函数之一
- 填充 `EXT_CMD_VOW_FEATURE_CTRL_T`：flags + values
- 调用 `hc_get_hw_band_idx(pad)`（宏，读 `pad->band_idx`）
- 操作 `ph_dev->bw_group_at_on_mask` 和 `bw_group_bw_on_mask`（line 529-536）
- 条件分支：VOW_GEN_2/TALOS/FALCON 的 misc 配置（line 554-583）
- 条件分支：VOW_GEN_FALCON 额外配置（line 592-597）
- 最终调用 `MtCmdSetVoWFeatureCtrl(pad, &feature_ctrl)`（line 623）
- 返回值 ret 在 `vow_init` 中赋值给了局部变量，但从未被检查

## 调用链编号-21
入口：`vow_init:1309` → `include/hdev_ctrl.h:180`
函数名：`hc_get_hw_band_idx(pad)`（宏）
定义（hdev_ctrl.h:180）：
```c
#define hc_get_hw_band_idx(_pAd) (((RTMP_ADAPTER *)_pAd)->band_idx)
```
调用者代码摘要：
```c
// ap_vow.c:1343
idx = hc_get_hw_band_idx(pad);
// ap_vow.c:1345-1350
if (idx < CFG_WIFI_RAM_BAND_NUM) {
    if (pad->vow_cfg.en_bw_ctrl)
        ph_dev->bw_en_mask |= (1 << idx);
    else
        ph_dev->bw_en_mask &= ~(1 << idx);
}
```
展开结果：直接读 `pad->band_idx`。这是一个简单的结构体成员读取。
返回值处理：idx 用于判断（line 1345）

## 调用链编号-22
入口：`vow_init:1309` → `include/hdev_ctrl.h:245`
函数名：`hc_get_chip_wtbl_max_num(pad)`（宏）
定义（hdev_ctrl.h:245）：
```c
#define hc_get_chip_wtbl_max_num(_pAd) (_pAd->physical_dev->chip_cap.wtbl_max_entries)
```
调用者：`vow_init_sta:1446` → `hc_get_chip_wtbl_max_num(pad)` 和 `vow_variable_reset:1161`
展开结果：读 `pad->physical_dev->chip_cap.wtbl_max_entries`

## 调用链编号-23
入口：`vow_init:1309` → `include/hdev_ctrl.h:229`
函数名：`hc_get_chip_cap(void *hdev_ctrl)`（函数，外部边界）
声明（hdev_ctrl.h:229）：`struct _RTMP_CHIP_CAP *hc_get_chip_cap(void *hdev_ctrl);`
调用者：
- `vow_init:1314`（WIFI_UNIFIED_COMMAND 下定义）
- `vow_init_sta:1450`, `vow_init_group:1506`, `vow_init_rx:1560`, `vow_init_misc:1667`
使用方式：`pChipCap = hc_get_chip_cap(pad->hdev_ctrl)`，然后检查 `pChipCap->uni_cmd_support`
边界：实现在闭源/外部模块中，只通过函数声明访问
说明：这是一个简单的 getter 函数，返回指向 `struct _RTMP_CHIP_CAP` 的指针

---

### 区间 [1101-1800] 汇总

条件编译宏出现位置：
- `VOW_SUPPORT`：1105, 1114, 1123, 1133（vow_is_supported/vow_is_enabled/vow_atf_is_enabled/vow_watf_is_enabled 都依赖此宏决定编译行为）
- `WIFI_UNIFIED_COMMAND`：1449, 1458, 1474, 1484, 1517, 1524, 1534, 1547, 1563, 1587, 1615, 1625, 1637, 1648, 1712, 1808, 1820, 1833, 1846
- `CFG_BIG_ENDIAN`：955-957, 996-999, 1006-1009

新发现函数名：
- `vow_is_supported`（ap_vow.c:1103）
- `vow_is_enabled`（ap_vow.c:1112）
- `vow_atf_is_enabled`（ap_vow.c:1121）
- `vow_watf_is_enabled`（ap_vow.c:1130）
- `vow_variable_reset`（ap_vow.c:1158）
- `vow_init_group`（ap_vow.c:1502）
- `vow_init_rx`（ap_vow.c:1555）
- `vow_init_misc`（ap_vow.c:1663）
- `vow_set_group`（ap_vow.c:329）
- `vow_set_group_DWRR_max_time`（ap_vow.c:459）
- `vow_set_at_estimator`（ap_vow.c:944）
- `vow_set_at_estimator_group`（ap_vow.c:985）
- `vow_set_bad_node`（ap_vow.c:1037）
- `vow_set_rx_airtime`（ap_vow.c:633）
- `vow_set_backoff_time`（ap_vow.c:779）
- `vow_set_wmm_selection`（ap_vow.c:734）
- `vow_set_mbss2wmm_map`（ap_vow.c:757）
- `vow_get_rx_time_counter`（ap_vow.c:891）
- `vow_fill_group_all`（ap_vow.c:284）
- `vow_convert_rate_token`（ap_vow.c:1861）
- `vow_convert_airtime_token`（ap_vow.c:1881）
- `vow_dump_umac_CRs`（ap_vow.c:1091）
- `vow_update_om_wmm`（ap_vow.c:1721）
- `vow_mbss_init`（ap_vow.c:1765）
- `vow_group_band_map`（ap_vow.c:1789）
- `vow_mbss_grp_band_map`（ap_vow.c:1803）
- `vow_mbss_wmm_map`（ap_vow.c:1830）
- `hc_get_chip_cap`（hdev_ctrl.h:229，声明；实现在某外部文件）
- `hc_get_hw_band_idx`（hdev_ctrl.h:180，宏）
- `hc_get_chip_wtbl_max_num`（hdev_ctrl.h:245，宏）
- `MtCmdSetVoWGroupCtrl`（外部，mcu/mt_cmd.h）
- `MtCmdSetVoWFeatureCtrl`（外部，mcu/mt_cmd.h）
- `MtCmdSetVoWRxAirtimeCtrl`（外部，mcu/mt_cmd.h）
- `MtCmdSetVoWModuleCtrl`（外部，mcu/mt_cmd.h）
- `MtCmdGetVoWRxAirtimeCtrl`（外部，mcu/mt_cmd.h）

函数指针/ops调用：
- `hc_get_chip_cap()` 返回的 `RTMP_CHIP_CAP *pChipCap` 的 `pChipCap->uni_cmd_support` 成员访问（外部边界）

锁操作行号：无

内存操作行号：
- NdisZeroMemory：638, 739, 762, 784, 896, 950, 991, 1043
- os_zero_mem：1170
- os_alloc_mem：hdev_ctrl.c:29

循环行号：
- 1095（CR dump 循环：0x8340-0x83c0）
- 1172（VOW_GROUP_TABLE_MAX）
- 1177（VOW_GROUP_TABLE_MAX）
- 1182（VOW_MAX_WMM_SET_NUM）
- 1202（VOW_MAX_GROUP_NUM）
- 1222（VOW_MAX_GROUP_NUM）
- 1244（wtbl_max_num）
- 1584（VOW_MAX_WMM_SET_NUM）
- 1609（VOW_MAX_WMM_SET_NUM）
- 1614（VOW_MAX_GROUP_NUM）
- 1624（VOW_MAX_WMM_SET_NUM）
- 1647（VOW_MAX_GROUP_NUM）
- 1711（VOW_WATF_LEVEL_NUM）
- 1748（WMM_NUM_OF_AC）

---

# 最终汇总

## 1. 调用链总条数

总计 **23 条独立调用链/入口**，涵盖 `vow_init` 直接和间接调用的所有子函数。

## 2. 涉及文件清单

| 文件 | 路径 | 行数范围 |
|---|---|---|
| `ap_vow.c` | `feature/vow/ap_vow.c` | 1-6276 |
| `ap_vow.h` | `include/ap/ap_vow.h` | 1-830 |
| `hdev_ctrl.h` | `include/hdev_ctrl.h` | 1-293 |
| `hdev_ctrl.c` | `hw_ctrl/hdev_ctrl.c` | 1-2507 |
| `rt_config.h` | `include/rt_config.h` | 1-460 |
| `rtmp_def.h` | `include/rtmp_def.h` | 1-2604 |
| `hw_ctrl_basic.h` | `include/hw_ctrl_basic.h` | 1-22 |
| `hdev.h` | `include/hw_ctrl/hdev/hdev.h` | 1-45 |
| `hw_ctrl_cmd.c` | `hw_ctrl/hw_ctrl_cmd.c` | 1-1500 |
| `hw_ctrl.c` | `hw_ctrl/hw_ctrl.c` | 1-2433 |
| `hw_ctrl_basic.c` | `hw_ctrl/hw_ctrl_basic.c` | 1-844 |
| `cmm_chip_mt.c` | `hw_ctrl/cmm_chip_mt.c` | 1-621 |

## 3. 有条件声明无定义的函数名

| 函数名 | 声明位置 | 实现 | 说明 |
|---|---|---|---|
| `hc_get_chip_cap` | hdev_ctrl.h:229 | 未在 `hw_ctrl/` 中找到 | 外部边界，应定义在闭源芯片模块中 |
| `MtCmdSetVoWDRRCtrl` | mcu/mt_cmd.h | 未阅读 | MCU 命令接口，进入固件边界 |
| `MtCmdSetVoWGroupCtrl` | mcu/mt_cmd.h | 未阅读 | MCU 命令接口 |
| `MtCmdSetVoWFeatureCtrl` | mcu/mt_cmd.h | 未阅读 | MCU 命令接口 |
| `MtCmdSetVoWRxAirtimeCtrl` | mcu/mt_cmd.h | 未阅读 | MCU 命令接口 |
| `MtCmdSetVoWModuleCtrl` | mcu/mt_cmd.h | 未阅读 | MCU 命令接口 |
| `MtCmdGetVoWRxAirtimeCtrl` | mcu/mt_cmd.h | 未阅读 | MCU 命令接口 |
| `uni_cmd_vow_set_feature_all` | 未读 | 未读 | `WIFI_UNIFIED_COMMAND` 条件编译分支 |
| `uni_cmd_vow_set_sta_DWRR_max_time` | 未读 | 未读 | `WIFI_UNIFIED_COMMAND` 条件编译分支 |
| `uni_cmd_vow_set_sta` | 未读 | 未读 | `WIFI_UNIFIED_COMMAND` 条件编译分支 |
| `uni_cmd_vow_set_group` | 未读 | 未读 | `WIFI_UNIFIED_COMMAND` 条件编译分支 |
| `uni_cmd_vow_set_group_DWRR_max_time` | 未读 | 未读 | `WIFI_UNIFIED_COMMAND` 条件编译分支 |
| `uni_cmd_vow_set_at_estimator` | 未读 | 未读 | `WIFI_UNIFIED_COMMAND` 条件编译分支 |
| `uni_cmd_vow_set_rx_airtime` | 未读 | 未读 | `WIFI_UNIFIED_COMMAND` 条件编译分支 |
| `uni_cmd_vow_set_backoff_time` | 未读 | 未读 | `WIFI_UNIFIED_COMMAND` 条件编译分支 |
| `uni_cmd_vow_set_mbss2wmm_map` | 未读 | 未读 | `WIFI_UNIFIED_COMMAND` 条件编译分支 |
| `uni_cmd_vow_set_wmm_selection` | 未读 | 未读 | `WIFI_UNIFIED_COMMAND` 条件编译分支 |
| `uni_cmd_vow_set_at_estimator_group` | 未读 | 未读 | `WIFI_UNIFIED_COMMAND` 条件编译分支 |

## 4. 条件编译宏出现位置汇总

| 宏 | 出现文件 | 行号 | 含义 |
|---|---|---|---|
| `WIFI_UNIFIED_COMMAND` | ap_vow.c | 1313, 1336, 1449, 1458, 1474, 1484, 1517, 1524, 1534, 1547, 1563, 1587, 1615, 1625, 1637, 1648, 1712, 1808, 1820, 1833, 1846 | 统一命令框架，启用时走 `uni_cmd_*` 路径，否则走直接 `vow_*` 路径 |
| `CFG_BIG_ENDIAN` | ap_vow.c | 150-152, 157-159, 163-165, 169-171, 176-178, 183-185, 190-192, 197-199, 219-221, 242-244, 271-273, 470-472, 955-957, 996-999, 1006-1009 | 大端模式字节序转换 |
| `VOW_SUPPORT` | ap_vow.c | 1105, 1108, 1114, 1117, 1123, 1126, 1133, 1136 | VOW 功能总开关 |
| `HWIFI_SUPPORT` | hdev_ctrl.h | 102-104, hdev_ctrl.c 2482, 2498 | HWIFI 框架支持 |
| `ERR_RECOVERY` | hdev_ctrl.c | 154-162 | 错误恢复 |
| `WF_RESET_SUPPORT` | hdev_ctrl.c | 108-111 | WF 复位支持 |

## 5. 所有函数指针注册位置和调用位置

在当前追溯范围内，**未发现函数指针调用**。`vow_init` 及其调用链全部使用直接函数调用。

在外部层（`hdev_ctrl.c`）中有函数指针回调：
- `ctrl->hdev_ops->get_bssidx`（hdev_ctrl.c:65-66）
- `ctrl->hdev_ops->get_mac_dev`（hdev_ctrl.c:83-84）
- `ctrl->hdev_ops->set_chan`（hdev_ctrl.c:327-328）
- 等等（不直接属于 vow 模块）

## 6. 所有返回值没被检查的地方

| 位置 | 函数调用 | 返回值类型 | 处理方式 |
|---|---|---|---|
| ap_vow.c:1322 | `pad->max_bssgroup_num = VOW_MAX_GROUP_NUM` | 赋值 | 静态宏赋值，不检查 |
| ap_vow.c:1338/1341 | `ret = uni_cmd_vow_set_feature_all/vow_set_feature_all` | INT | ret 定义在 1311 行，赋值后从未检查 |
| ap_vow.c:1460/1463 | `ret = uni_cmd_vow_set_sta_DWRR_max_time/vow_set_sta_DWRR_max_time` | BOOLEAN | 赋值后未检查 |
| ap_vow.c:1476-1479 | `ret = uni_cmd_vow_set_sta/vow_set_sta` | INT32 | 赋值后未检查 |
| ap_vow.c:1486-1496 | 循环内多个 `ret = uni_cmd_vow_set_sta/vow_set_sta` | INT32 | 每次循环覆盖，从未检查 |
| ap_vow.c:1519-1522 | `ret = vow_set_group` | INT | 赋值后未检查 |
| ap_vow.c:1526-1530 | `ret = vow_set_group` | INT | 赋值后未检查 |
| ap_vow.c:1536-1539 | `uni_cmd_vow_set_group_DWRR_max_time/vow_set_group_DWRR_max_time` | INT/INT32 | 返回值被忽略 |
| ap_vow.c:1549-1552 | `vow_set_at_estimator` | INT | 返回值被忽略 |
| ap_vow.c:1566-1610 | 循环内多个 `ret = uni_cmd_vow_set_rx_airtime/vow_set_rx_airtime/vow_set_backoff_time` | BOOLEAN/INT | 每次赋值覆盖，循环结束后仅在 1657 行统一检查最后一次 ret |
| ap_vow.c:1617-1620 | `ret = uni_cmd_vow_set_mbss2wmm_map/vow_set_mbss2wmm_map` | INT | 循环内覆盖，仅检查最后一次 |
| ap_vow.c:1627-1630 | `ret = uni_cmd_vow_set_wmm_selection/vow_set_wmm_selection` | INT | 循环内覆盖，仅检查最后一次 |
| ap_vow.c:1638-1641 | `vow_set_rx_airtime`（early_end_en disable） | INT | 返回值被忽略 |
| ap_vow.c:1650-1653 | `ret = uni_cmd_vow_set_at_estimator_group/vow_set_at_estimator_group` | INT | 循环内覆盖，仅检查最后一次 |
| ap_vow.c:1714-1717 | `vow_set_sta` | INT32 | 返回值被忽略 |

## 7. 所有错误被静默消耗的地方

| 位置 | 调用 | 错误处理 |
|---|---|---|
| ap_vow.c:1458-1463 | `vow_set_sta_DWRR_max_time` | ret 从未使用 |
| ap_vow.c:1474-1498 | 多个 `vow_set_sta` 调用 | ret 被覆盖但从不检查中间值 |
| ap_vow.c:1514-1515 | `vow_init_group` 中 `VOW_FEATURE_BWCTRL` 检查 | return 但不是错误，是条件跳过 |
| ap_vow.c:1536-1539 | `vow_set_group_DWRR_max_time` | 返回值被忽略 |
| ap_vow.c:1549-1552 | `vow_set_at_estimator` | 返回值被忽略 |
| ap_vow.c:1600-1610 | `vow_set_backoff_time` 连续调用 | 每次 ret 被下一行覆盖，从未检查 |
| ap_vow.c:1638-1641 | VOW 禁用时的 `vow_set_rx_airtime` | 返回值被忽略 |
| ap_vow.c:1657-1659 | `vow_init_rx` 中所有调用的最后检查 | 仅打印日志，不阻止流程继续 |
| ap_vow.c:1714-1717 | `vow_init_misc` 中 `vow_set_sta` | 返回值被忽略 |
| ap_vow.c:1338/1341 | `vow_set_feature_all` | ret 赋值后从未检查 |

总结：**没有任何一处错误返回值会导致函数提前 return 或错误恢复——所有错误都被静默消耗**。

## 8. 当前调用链涉及的其他模块名称

| 模块 | 说明 | 接口函数 |
|---|---|---|
| **MCU 命令（有源码，走 AndesSendCmdMsg）** | 通过 `mcu/mt_cmd.h` 下发给 MCU 协处理器 | `MtCmdSetVoWDRRCtrl`, `MtCmdSetVoWGroupCtrl`, `MtCmdSetVoWFeatureCtrl`, `MtCmdSetVoWRxAirtimeCtrl`, `MtCmdSetVoWModuleCtrl`, `MtCmdGetVoWRxAirtimeCtrl` |
| **硬件控制层(HAL)** | `hw_ctrl/` 目录，硬件寄存器访问 | `HW_IO_READ32`, `HW_IO_WRITE32`, `hc_get_chip_cap` |
| **物理设备层** | `physical_device` 数据结构 | `pad->physical_dev` 的 `bw_en_mask`, `bw_group_*_on_mask`, `TestModeEn` 等成员 |
| **统一命令框架** | `WIFI_UNIFIED_COMMAND` 宏控制 | `uni_cmd_vow_*` 函数族（条件编译分支） |
| **CR 寄存器元数据** | 通过 `vow_gen` 结构体的偏移量字段 | 直接寄存器地址读写 |

## 9. 宏定义取值速查

| 宏名 | 值 | 定义位置 |
|---|---|---|
| `VOW_MAX_GROUP_NUM` | 16 | ap_vow.h:42 |
| `VOW_MAX_STA_DWRR_NUM` | 8 | ap_vow.h:43 |
| `VOW_MAX_WMM_SET_NUM` | 4 | ap_vow.h:44 |
| `VOW_GEN_1` | 0 | ap_vow.h:29 |
| `VOW_GEN_2` | 1 | ap_vow.h:30 |
| `VOW_GEN_TALOS` | 2 | ap_vow.h:31 |
| `VOW_GEN_FALCON` | 3 | ap_vow.h:32 |
| `VOW_GEN_BESRA` | 4 | ap_vow.h:33 |
| `VOW_FEATURE_ATF` | 1<<0 | ap_vow.h:36 |
| `VOW_FEATURE_BWCTRL` | 1<<1 | ap_vow.h:37 |
| `VOW_FEATURE_SPL` | 1<<2 | ap_vow.h:38 |
| `VOW_FEATURE_BWCG` | 1<<3 | ap_vow.h:39 |
| `UMAC_BWC_GROUP_MIN` | 0 | ap_vow.h:50 |
| `UMAC_BWC_GROUP_MAX` | 16 | ap_vow.h:51 |
| `UMAC_FALCON_BWC_GROUP_MIN` | 40 | ap_vow.h:48 |
| `UMAC_FALCON_BWC_GROUP_MAX` | 56 | ap_vow.h:49 |
| `VOW_GROUP_TABLE_MAX` | EXTEND_MBSS_MAC_MAX + HW_BSSID_MAX | rtmp.h:5894 |
| `VOW_WATF_LEVEL_NUM` | 4 | ap_vow.h:87 |
| `VOW_DEF_STA_MAX_WAIT_TIME` | 64 | ap_vow.h:61 |
| `VOW_DEF_BSS_MAX_WAIT_TIME` | 64 | ap_vow.h:62 |
| `VOW_DEF_AVA_AIRTIME` | 1000000 (us) | ap_vow.c:89 |

## 10. 关键控制流图

```
vow_init (1309)
  ├── hc_get_chip_cap (1314, WIFI_UNIFIED_COMMAND only)
  ├── vow_init_feature_by_chip (1321)
  ├── VOW_MAX_GROUP_NUM = 16 (1322)
  ├── vow_init_CR_offset (1325)
  │     └── VOW_GEN_1 / VOW_GEN_2 / VOW_GEN_TALOS 三分支
  ├── vow_init_sta (1328)
  │     ├── hc_get_chip_wtbl_max_num（宏，读 chip_cap）
  │     ├── hc_get_chip_cap (WIFI_UNIFIED_COMMAND only)
  │     ├── vow_set_sta_DWRR_max_time / uni_cmd → MtCmdSetVoWDRRCtrl
  │     ├── [TestModeEn? return]
  │     ├── [vow_is_enabled?=FALSE return]
  │     ├── vow_set_sta(VOW_ALL_STA, AIRTIME_QUANTUM_ALL) → MtCmdSetVoWDRRCtrl
  │     └── [if VOW_GEN < BESRA] for each sta: vow_set_sta × 3 → MtCmdSetVoWDRRCtrl
  ├── vow_init_group (1330)
  │     ├── [vow_is_enabled?=FALSE return]
  │     ├── [VOW_FEATURE_BWCTRL?=FALSE return]
  │     ├── vow_set_group(VOW_ALL_GROUP, BW_GROUP_QUANTUM_ALL) → MtCmdSetVoWGroupCtrl
  │     ├── vow_set_group(VOW_ALL_GROUP, ALL_ITEM_FOR_ALL_GROUP) → MtCmdSetVoWGroupCtrl
  │     ├── vow_set_group_DWRR_max_time → MtCmdSetVoWDRRCtrl
  │     └── vow_set_at_estimator → MtCmdSetVoWModuleCtrl
  ├── vow_init_rx (1332)
  │     ├── hc_get_chip_cap (WIFI_UNIFIED_COMMAND only)
  │     ├── [WIFI_UNIFIED_COMMAND? uni_cmd / direct] vow_set_rx_airtime × 4 → MtCmdSetVoWRxAirtimeCtrl
  │     ├── [WIFI_UNIFIED_COMMAND? uni_cmd / direct] vow_set_backoff_time × (4 + VOW_MAX_WMM_SET_NUM)
  │     ├── for each group: vow_set_mbss2wmm_map → MtCmdSetVoWRxAirtimeCtrl
  │     ├── for each wmm: vow_set_wmm_selection → MtCmdSetVoWRxAirtimeCtrl
  │     ├── [vow_is_enabled?=FALSE] disable early_end_en + return
  │     └── [VOW_FEATURE_BWCTRL] for each group: vow_set_at_estimator_group → MtCmdSetVoWModuleCtrl
  ├── vow_init_misc (1334)
  │     ├── [VOW_GEN_1] HW_IO_WRITE32(AGG_SCR, RTS_FAIL_CHARGE_DIS)
  │     ├── [vow_is_enabled?=FALSE return]
  │     ├── [VOW_GEN_1] HW_IO_WRITE32(TMAC_TCR, RMAC_RSVD0, VOW_CONTROL)
  │     ├── [vow_watf_is_enabled?] set WATF quantum / else default quantum
  │     └── for each level: vow_set_sta → MtCmdSetVoWDRRCtrl
  ├── vow_set_feature_all / uni_cmd (1338/1341)
  │     ├── 填充 EXT_CMD_VOW_FEATURE_CTRL_T
  │     ├── hc_get_hw_band_idx（读 pad->band_idx）
  │     ├── 操作 ph_dev->bw_en_mask / bw_group_*_on_mask
  │     ├── [VOW_GEN>=FALCON] 额外配置
  │     └── MtCmdSetVoWFeatureCtrl
  └── hc_get_hw_band_idx (1343) + bw_en_mask 更新
```


