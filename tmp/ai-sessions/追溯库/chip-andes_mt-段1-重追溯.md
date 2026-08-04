# chip/mcu/andes_mt.c 段1（第1-2847行）全链追溯报告

**追溯日期：** 2026-07-11
**源文件：** `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/andes_mt.c`
**文件总行数：** 5670
**段1范围：** 第1-2847行（事件处理器、WiFi Spectrum/ICAP、RA/Assert/PS/BF、Beacon/Thermal、EDCCA）

---

## 前置条件定义

### 包含头文件
| 头文件 | 第几行 | 说明 |
|--------|--------|------|
| `rt_config.h` | L21 | OpenWRT NDIS 框架主配置头 |
| `hdev/hdev_basic.h` | L23 | `#ifdef TXRX_STAT_SUPPORT` — HW设备抽象层基础结构 |
| `phy/rlm_cal_cache.h` | L27 | `#if defined(RLM_CAL_CACHE_SUPPORT) \|\| defined(PRE_CAL_TRX_SET2_SUPPORT)` |

### 本地宏定义 (L30-53)
```c
PHY_MODE_CCK~HEMU_REMAPPING      // PHY模式枚举
TX_NSS_SHITF=6, TX_NSS_MASK=0x7   // TX NSS移位掩码
TX_HT_MCS_MASK=0x3F, TX_NON_HT_MCS_MASK=0xF
TX_MODE_SHIFT=9, TX_MODE_MASK=0xF
DCM_SHITF=4, DCM_EN=(1<<4)
TX_BW_SHIFT=13, TX_BW_MASK=0x3
```

---

## 调用链1：EventExtCmdResult（L55-66）

```
EventExtCmdResult(cmd_msg *msg, char *Data, UINT16 Len)
```

**入口：** 由 MCU 事件分发器回调（`cmd_msg` 机制，在 `fw_cmd.c` 中 `EventExtCmdResult` 被注册为事件处理函数）

**代码摘要：**
- L57-58: 将 `Data` 强制转换为 `struct _EVENT_EXT_CMD_RESULT_T *`
- L59-61: 打印 `ucExTenCID`
- L62: `le2cpu32()` — 小端转CPU字节序（宏，见 `rt_config.h` → 取 `le32_to_cpu`）
- L63-65: 打印 `u4Status`

**返回值处理：** VOID，不返回值

**异常路径：** 无检查，直接强转 `Data`，若 `Data == NULL` 则触发空指针访问

**关键变量：**
- `EventExtCmdResult` (L57): `struct _EVENT_EXT_CMD_RESULT_T *`
  - 定义查找：`_EVENT_EXT_CMD_RESULT_T` — **闭源（FW协议结构体，在MTK闭源头中）**

**边界标记：** `le2cpu32` — 宏，在 `rt_config.h` 中定义为 Linux 的 `le32_to_cpu()`，属于内核 API

---

## 调用链2：EventChPrivilegeHandler（L68-71）

```
EventChPrivilegeHandler(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**入口：** MCU 事件分发器回调

**代码摘要：**
- L70: 仅打印调试消息 `"do nothing now\n"`，实际不处理

**返回值处理：** VOID

**异常路径：** 无

---

## 调用链3：ExtEventRoamingDetectionHandler（L75-86）
**条件编译：** `#ifdef CONFIG_STA_SUPPORT` (L73)

```
ExtEventRoamingDetectionHandler(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**入口：** MCU 事件分发器回调（STA模式）

**代码摘要：**
- L78-79: 强制转换 `Data` → `struct _EXT_EVENT_ROAMING_DETECT_RESULT_T *`
- L80: `pAd->StaCfg[0].PwrMgmt.bTriggerRoaming = TRUE;` — 设置触发漫游标志
- L81: `le2cpu32(pExtEventRoaming->u4RoamReason);` — 字节序转换
- L82-85: 打印日志

**返回值处理：** VOID

**关键变量：**
- `pExtEventRoaming` (L78): `struct _EXT_EVENT_ROAMING_DETECT_RESULT_T *` — **闭源（FW协议结构体）**

---

## 调用链4：ExtEventBeaconLostHandler（L89-178）

```
ExtEventBeaconLostHandler(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**入口：** MCU 事件分发器回调

**内部调用：**
- L120: `wdev_search_by_address(pAd, pExtEventBeaconLoss->aucBssid)`
  - **定义：** `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/wdev.c` — 遍历 `pAd->wdev_list` 按 MAC 地址搜索 wdev
  - **返回值：** `struct wifi_dev *`（NULL 表示未找到）
- L134: `get_default_wdev(pAd)` — 宏/函数，获取默认 wdev，定义在 `wdev.h`
- L134: `UpdateBeaconHandler(pAd, wdev, BCN_UPDATE_ALL_AP_RENEW)`
  - **定义：** `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/bcn.c:1556`
  - **路径：** 更新Beacon → 可能调用 `MtCmdBcnOffloadSet` / `AsicBssInfoUpdate`
- L150-151: 遍历 `pAd->StaCfg[i]`
- L155: `NdisEqualMemory()` — 内核 `memcmp` 的包装
- L164: `ASSERT(0)` — 调试断言（触发 kernel panic 或 BUG_ON）

**条件编译分支：**
| 分支 | 代码 | 行号 |
|------|------|------|
| `#ifdef CONFIG_AP_SUPPORT` | AP模式beacon丢失处理（`wdev_search_by_address` + `UpdateBeaconHandler`） | L104-140 |
| `#ifdef CONFIG_STA_SUPPORT` | STA模式beacon丢失处理（遍历`StaCfg` + `ASSERT`） | L141-173 |

**返回值处理：** VOID

**异常路径：**
- L121-126: `wdev == NULL` → 打印错误并 `break`
- L129-130: `pDot11h == NULL` → `break`（静默跳过）
- L133-138: CSA进行中的分支仅打印信息
- L163-166: 遍历完所有STA未找到 → `ASSERT(0)` + `return`

**关键变量：**
- `pExtEventBeaconLoss` (L96): `struct _EXT_EVENT_BEACON_LOSS_T *`
- `wdev` (L94): `struct wifi_dev *`
- `pDot11h` (L93): `struct DOT11_H *`

---

## 调用链5：ExtEventRddReportHandler（L180-207）
**条件编译：** `#ifdef MT_DFS_SUPPORT` (L180)

```
ExtEventRddReportHandler(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**入口：** MCU 事件分发器回调（DFS雷达检测报告）

**内部调用：**
- L194: `dfs_update_radar_info(pExtEventRddReport)`
  - **定义搜索：** `common/cmm_radar.c` 或 `mt_rdm.c` — DFS雷达脉冲信息更新
  - **状态：** 开源自定义函数（同文件内）
- L197: `dfs_dump_radar_sw_pls_info(pAd, pExtEventRddReport)` — 调试打印
- L200: `dfs_dump_radar_hw_pls_info(pAd, pExtEventRddReport)` — 调试打印
- L206: `WrapDfsRddReportHandle(pAd, rddidx)`
  - **定义：** `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_rdm_mt.c:5565`
  - **路径：** DFS radar report 处理 → 可能触发通道切换

**返回值处理：** VOID

**异常路径：**
- L188-189: `pExtEventRddReport == NULL` → `return`（静默返回）

**关键变量：**
- `rddidx` (L186): `UCHAR = HW_RDD0`
- `pExtEventRddReport` (L184): `struct _EXT_EVENT_RDD_REPORT_T *` — **闭源（FW协议）**

---

## 调用链6：ExtEventIdlePwrReportHandler（L211-224）

```
ExtEventIdlePwrReportHandler(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**入口：** MCU 事件分发器回调

**代码摘要：**
- L214-215: 转换 `Data` → `struct _EXT_EVENT_IDLE_PWR_GET_T *`
- L217-218: NULL检查后返回
- L220-223: 打印 `band_idx`, `obss_percent`, `ipi_percent`

**返回值处理：** VOID

**异常路径：** L217-218: `!pExtEventIdlePwrReport` → 静默返回

---

## 调用链7：ExtEventWifiSpectrumHandler（L235-258）
**条件编译：** `#ifdef WIFI_SPECTRUM_SUPPORT` (L227)

```
ExtEventWifiSpectrumHandler(RTMP_ADAPTER *pAd, UINT8 *pData, UINT32 Length)
```

**入口：** MCU 事件分发器回调

**内部调用：**
- L247: `le2cpu32(pResult->u4FuncIndex)`
- L250: `RTEnqueueInternalCmd(pAd, CMDTHRED_WIFISPECTRUM_DUMP_RAW_DATA, ...)`
  - **定义：** `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_cmd.c:135`
  - **路径：** 内部命令队列 → 延迟处理 → `WifiSpectrumRawDataHandler`

**返回值处理：** VOID

**条件编译分支：** switch内仅处理 `SPECTRUM_CTRL_FUNCID_DUMP_RAW_DATA`，其他值忽略

---

## 调用链8：WifiSpectrumRawDataHandler（L267-281）
**条件编译：** `#ifdef WIFI_SPECTRUM_SUPPORT`

```
NTSTATUS WifiSpectrumRawDataHandler(RTMP_ADAPTER *pAd, PCmdQElmt CMDQelmt)
```

**入口：** 内部命令队列回调（由 `CMDTHRED_WIFISPECTRUM_DUMP_RAW_DATA` 触发）

**内部调用：**
- L272: `hc_get_chip_ops(pAd->hdev_ctrl)`
  - **定义：** `package/mtk/drivers/mt_wifi7/src/mt_wifi/hw_ctrl/hdev_ctrl.c:1649`
  - **返回值：** `struct _RTMP_CHIP_OP *` — 直接返回 `&ctrl->chip_ops`
  - **边界标记：** 此函数 **未导出符号**，`chip_ops` 中的函数指针在芯片层注册
- L274-277: `ops->SpectrumEventRawDataHandler(pAd, CMDQelmt->buffer, ...)`
  - **函数指针注册点：** 在芯片初始化文件（如 `mt7992.c` 等）中 `hc_register_chip_ops()` 注册
  - **边界：** **有源码**（芯片私有实现）

**返回值处理：** L277: `ret = NDIS_STATUS_SUCCESS`（成功时），L271: 默认 `NDIS_STATUS_FAILURE`

**异常路径：**
- L274: `if (ops && ops->SpectrumEventRawDataHandler)` — 空指针保护

---

## 调用链9：ExtEventWifiSpectrumUnSolicitRawDataHandler（L290-459）
**条件编译：** `#ifdef WIFI_SPECTRUM_SUPPORT`

```
VOID ExtEventWifiSpectrumUnSolicitRawDataHandler(RTMP_ADAPTER *pAd, UINT8 *pData, UINT32 Length)
```

**入口：** MCU 主动上报（unsolicited event）回调

**内部调用：**
- L298: `RTMP_OS_FS_INFO osFSInfo` — 局部栈变量
- L299: `hc_get_chip_cap(pAd->hdev_ctrl)`
  - **定义：** `hdev_ctrl.c:1636` → `ph_dev->chip_cap`
  - `EXPORT_SYMBOL(hc_get_chip_cap)` — **导出符号边界**
- L301: `pChipCap->SpectrumBankNum` — chip_cap 字段（芯片初始化时设置）
- L311-312: `le2cpu32()` ×2
- L330: `RtmpOSFSInfoChange(&osFSInfo, TRUE)` — 提升文件系统权限（写文件需要）
  - **定义：** OS层适配函数（`os/linux/rt_linux.c`）
- L335-413: 循环 `SPECTRUM_EVENT_DATA_SAMPLE` 次
  - L338: `Get_System_CapNode_Info(pAd)` — 获取系统能力节点
  - L355: `snprintf()` — 标准C库
  - L356: `os_snprintf_error()` — 检查 snprintf 截断
  - L361: `RtmpOSFileWrite(pAd->pSrcf_IQ, ...)` — 写I/Q数据文件
  - L371: `RtmpOSFileWrite(pAd->pSrcf_Gain, ...)` — 写增益数据文件
- L416: `RtmpOSFSInfoChange(&osFSInfo, FALSE)` — 恢复文件系统权限
- L447: `RTMP_OS_COMPLETE(&pAd->SpectrumDumpDataDone)` — 完成通知（唤醒等待队列）

**返回值处理：** VOID

**异常路径：**
- L315-319: `(pSrcf_IQ == NULL) \|\| (pSrcf_Gain == NULL)` → 文件已关闭 → return（数据丢弃）
- L322-327: `u4PktNum > SpectrumEventCnt` → 乱序 → return（数据丢弃）
- L356-360: snprintf错误 → `break`（跳出循环，部分数据丢失）
- L366-370: snprintf错误 → `break`

**条件编译分支：**
```c
if (CapNode == pChipCap->SpectrumWF0ADC 等) {  // 1-way RXADC 分支 (L340)
    if (pSpectrumDesc->ucADCRes == 10)  // L344: ADC分辨率10bit
} else if (CapNode == pChipCap->SpectrumWF0FIIQ 等) {  // 1-way RXIQC 分支 (L373)
    if (pSpectrumDesc->ucIQCRes == 12)  // L380: IQC分辨率12bit
}  // 无else → 静默跳过未知CapNode类型
```

**关键变量：**
- `pChipCap` (L299): `RTMP_CHIP_CAP *`
- `pSpectrumDesc` (L302): `RBIST_DESC_T *`
- `pSpectrumEvent` (L303): `EXT_EVENT_RBIST_DUMP_DATA_T *`
- `BankNum` (L301): `UINT8 = pChipCap->SpectrumBankNum`
- `pAd->SpectrumEventCnt` (L418): 事件计数
- `pAd->SpectrumStatus` (L441/451): 状态 = `CAP_SUCCESS`

---

## 调用链10：ExtEventWifiSpectrumUnSolicitIQDataHandler（L469-606）
**条件编译：** `#ifdef WIFI_SPECTRUM_SUPPORT`

```
VOID ExtEventWifiSpectrumUnSolicitIQDataHandler(PRTMP_ADAPTER pAd, UINT8 *pData, UINT32 Length)
```

**入口：** MCU 主动上报（IQ数据类型）

**内部调用：**
- L480-484: 条件编译 `WIFI_UNIFIED_COMMAND` 分支选择不同解析结构体
- L490-498: `le2cpu32()` ×3/×2
- L518: `RtmpOSFSInfoChange(&osFSInfo, TRUE)`
- L520: `pAd->SpectrumCapNode & WF_COMM_CR_CAP_NODE_TYPE_MASK` — CapNode类型解析
- L525-570: 循环解析
  - L537: `RtmpOSFileWrite(pAd->pSrcf_InPhySniffer, ...)` — InPhySniffer 文件
  - L557: `RtmpOSFileWrite(pAd->pSrcf_IQ, ...)`
  - L565: `RtmpOSFileWrite(pAd->pSrcf_Gain, ...)`
- L573: `RtmpOSFSInfoChange(&osFSInfo, FALSE)`
- L591: `RTMP_OS_COMPLETE(&pAd->SpectrumDumpDataDone)` — 完成通知

**条件编译分支：**
```c
#ifdef WIFI_UNIFIED_COMMAND
    // L489-493: UNI_EVENT_ID_SPECTRUM_DATA_T 解析
#else
    // L495-498: EXT_EVENT_RBIST_DUMP_DATA_T 解析
#endif
```

**异常路径：**
- L502-505: 任意文件句柄为 NULL → return（数据丢弃）
- L509-513: 乱序 → return
- L532-535: snprintf错误 → break
- L552-555: snprintf错误 → break
- L560-563: snprintf错误 → break

**关键变量：**
- `Type` (L520): 捕获类型（`CAP_INPHYSNIFFER_TYPE` 或其他）
- `pSpectrumEvent` (L481/483): 联合体指针

---

## 调用链11：ICapRawDataHandler（L617-631）
**条件编译：** `#ifdef INTERNAL_CAPTURE_SUPPORT` (L609)

```
NTSTATUS ICapRawDataHandler(RTMP_ADAPTER *pAd, PCmdQElmt CMDQelmt)
```

**入口：** 内部命令队列回调

**内部调用：**
- L622: `hc_get_chip_ops(pAd->hdev_ctrl)` → **有源码**
- L625-627: `ops->ICapEventRawDataHandler(pAd, CMDQelmt->buffer, CMDQelmt->bufferlength)` — **有源码函数指针**

**返回值处理：** L627: `ret = NDIS_STATUS_SUCCESS` / L621: 默认 `NDIS_STATUS_FAILURE`

**异常路径：** L624: `if (ops && ops->ICapEventRawDataHandler)` — 空指针保护

---

## 调用链12：ExtEventICap96BitDataParser（L640-874）
**条件编译：** `#ifdef INTERNAL_CAPTURE_SUPPORT`

```
VOID ExtEventICap96BitDataParser(RTMP_ADAPTER *pAd)
```

**入口：** `ExtEventICapUnSolicit96BitRawDataHandler` 内部调用（L989）

**内部调用：**
- L649: `hc_get_chip_cap(pAd->hdev_ctrl)` → `ph_dev->chip_cap`（**EXPORT_SYMBOL 边界**）
- L658-665: 
  - `os_zero_mem(&RegStartAddr, sizeof(RegStartAddr))`
  - `RegStartAddr.Register = RBISTCR2`
  - **条件分支：** `#ifdef WIFI_UNIFIED_COMMAND` + `pChipCap->uni_cmd_support`
    - 真：`UniCmdMultipleMacRegAccessRead(pAd, &RegStartAddr, 1)`
    - 假：`MtCmdMultipleMacRegAccessRead(pAd, &RegStartAddr, 1)`
      - **定义：** `chip/mcu/mt_cmd.c:2842`
      - **路径：** `MtAndesAllocCmdMsg → AndesSendCmdMsg → 发MCU命令`
- L667-674: 读取 `RBISTCR9`（停止地址）— 同上条件分支
- L678-685: 读取 `RBISTCR0`（wrap标志）— 同上条件分支
- L691-743: 重排缓冲区（根据 wrap/stop 地址）
  - L705-726: `os_alloc_mem(pAd, ..., Len)` ×3 动态分配临时缓冲区
  - L729-733: `os_zero_mem` / `os_move_mem` — 零化并复制
  - L736-742: 重排循环
- L746: `Get_System_CapNode_Info(pAd)` — 查询能力节点类型
- L747-836: I/Q数据解析
  - L747-791: `CapNode == pChipCap->ICapPackedADC` → 4-way ADC 解析
    - L754-789: 双层循环：位运算提取 I/Q（分辨率 `ucADCRes==4`），偏置二进制转十进制
  - L792-836: else → 4-way IQC 解析
    - L799-833: 双层循环：位运算提取 I/Q（分辨率 `ucIQCRes==12`），补码转十进制
- L839-851: 计算总大小并打印完成日志
- L853: `pAd->ICapStatus = CAP_SUCCESS`
- L856-863: 释放临时缓冲区

**返回值处理：** VOID，通过 `error` label 清理

**条件编译分支：**
```c
#ifdef WIFI_UNIFIED_COMMAND          // L660
    if (pChipCap->uni_cmd_support)    // L661: UniCmdMultipleMacRegAccessRead
    else                               // L663: MtCmdMultipleMacRegAccessRead
#endif                                 // L664

// 读取RBISTCR9 (L669-674) 和 RBISTCR0 (L680-685) 同样结构
```

**异常路径：**
- L706-710: `os_alloc_mem` 失败 → `goto error`（跳转到清理代码）
- L714-718: 第二次分配失败 → `goto error`
- L722-726: 第三次分配失败 → `goto error`
- L856-863(error): 清理临时内存（NULL检查后 `os_free_mem`）

**锁：** 无显式锁操作

**关键变量：**
- `pIQ_Array` (L648): `P_RBIST_IQ_DATA_T = pAd->pIQ_Array`
- `pChipCap` (L649): `RTMP_CHIP_CAP *`
- `pICapDesc` (L650): `RBIST_DESC_T *`
- `BankNum` (L651): `pChipCap->ICapBankNum`
- `BankSmplCnt` (L652): `pChipCap->ICapBankSmplCnt`
- `StopPoint` (L676): `(RegStopAddr.Value - RegStartAddr.Value) / 4`
- `pAd->pL32Bit/pM32Bit/pH32Bit` (L697-742): 96-bit 数据缓冲区

---

## 调用链13：ExtEventICapUnSolicit96BitRawDataHandler（L883-1007）
**条件编译：** `#ifdef INTERNAL_CAPTURE_SUPPORT`

```
VOID ExtEventICapUnSolicit96BitRawDataHandler(RTMP_ADAPTER *pAd, UINT8 *pData, UINT32 Length)
```

**入口：** MCU 主动上报（96-bit raw data 类型）

**内部调用：**
- L890: `hc_get_chip_cap(pAd->hdev_ctrl)` → 边界
- L901-903: `le2cpu32()` ×3
- L919-943: 动态分配 `pL32Bit/pM32Bit/pH32Bit`（若尚未分配）
  - `os_alloc_mem` ×3 → `goto error` 任意失败
- L946-951: 首次接收时零化缓冲区
- L955-972: 按 bank 分配存储到 L/M/H 32bit 缓冲区
  - 循环 `(BankNum/3)` 次，判断 `pICapDesc->pLBank/pMBank/pHBank[j]`
- L975-978: 调试打印每个 sample
- L981: `pAd->ICapEventCnt++`
- L983: `pICapDesc = &pChipCap->pICapDesc[pAd->ICapIdx]`
- L986-994: 最后事件判断
  - L988: `if ((pAd->ICapIdx + 1) == BankNum)` → 调用 `ExtEventICap96BitDataParser(pAd)`（L989）
  - L992: `pAd->ICapEventCnt = 0`（重置）
  - L994: `RTMP_OS_COMPLETE(&pAd->ICapDumpDataDone)`（完成通知）

**返回值处理：** VOID

**异常路径：**
- L906-911: 乱序包 → return（数据丢弃）
- L920-924: `os_alloc_mem` 失败 → `goto error`
- L929-933: 失败 → `goto error`
- L936-942: 失败 → `goto error`

**关键变量：**
- `pICapEvent` (L894): `EXT_EVENT_RBIST_DUMP_DATA_T *`
- `pAd->ICapEventCnt` (L906/981): 事件计数
- `pAd->ICapL32Cnt/pM32Cnt/pH32Cnt` (L958-970): 各通道计数

---

## 调用链14：ExtEventICapUnSolicitIQDataHandler（L1017-1096）
**条件编译：** `#ifdef INTERNAL_CAPTURE_SUPPORT`

```
VOID ExtEventICapUnSolicitIQDataHandler(PRTMP_ADAPTER pAd, UINT8 *pData, UINT32 Length)
```

**入口：** MCU 主动上报（IQ数据类型）

**内部调用：**
- L1032-1036: `le2cpu32()` ×5
- L1046-1064: 数据非空时解析
  - L1048-1053: 双层循环填充 `pIQ_Array[Idxi].IQ_Array[Idxj][I/Q]`
  - L1054: `pAd->ICapDataCnt = Idxi`
  - L1057-1060: 调试打印
  - L1063: `pAd->ICapEventCnt++`
- L1067-1085: 最后事件判断
  - L1075: `pAd->ICapEventCnt = 0`
  - L1078: `pAd->ICapDataCnt = 0`
  - L1081: `pAd->ICapStatus = CAP_SUCCESS`
  - L1084: `RTMP_OS_COMPLETE(&pAd->ICapDumpDataDone)`

**异常路径：**
- L1039-1043: 乱序 → return

---

## 调用链15：ExtEventICapUnSolicitStatusHandler（L1105-1135）
**条件编译：** `#ifdef INTERNAL_CAPTURE_SUPPORT`

```
VOID ExtEventICapUnSolicitStatusHandler(RTMP_ADAPTER *pAd, UINT8 *pData, UINT32 Length)
```

**内部调用：**
- L1115-1116: 循环8次 `le2cpu32(*p)`
- L1118: `NdisMoveMemory`（`CONFIG_ATE` 时将结果拷贝到 `ATECtrl.icap_info`）
- L1120-1131: 打印 StartAddr1/2/3, EndAddr, StopAddr, Wrap
- L1133: `RTMP_OS_COMPLETE(&(pAd->ATECtrl.cmd_done))`（**ATE模式**完成通知）

**条件编译分支：**
```c
#ifdef CONFIG_ATE   // L1117: 如果ATE使能，保存icap_info
    // L1118
#endif
#ifdef CONFIG_ATE   // L1132: 完成通知
    // L1133
#endif
```

---

## 调用链16：PhyIcsRawDataHandler（L1146-1157）
**条件编译：** `#ifdef PHY_ICS_SUPPORT` (L1138)

```
NTSTATUS PhyIcsRawDataHandler(RTMP_ADAPTER *pAd, PCmdQElmt CMDQelmt)
```

**内部调用：**
- L1150: `hc_get_chip_ops(pAd->hdev_ctrl)` → 边界
- L1152-1153: `ops->PhyIcsEventRawDataHandler(pAd, CMDQelmt->buffer, ...)` — **有源码函数指针**

**返回值：** `NDIS_STATUS_SUCCESS` (L1154) / `NDIS_STATUS_FAILURE` (L1156)

**异常路径：** L1152: 检查 `ops->PhyIcsEventRawDataHandler != NULL`

---

## 调用链17：ExtEventPhyIcsUnSolicitDataHandler（L1167-1259）
**条件编译：** `#ifdef PHY_ICS_SUPPORT`

```
VOID ExtEventPhyIcsUnSolicitDataHandler(PRTMP_ADAPTER pAd, UINT8 *pData, UINT32 Length)
```

**入口：** MCU 主动上报

**内部调用：**
- L1172: `hc_get_chip_dbg(pAd->hdev_ctrl)`
  - **定义查找：** `hdev_ctrl.c` 中有定义（未在此段行号范围显示）
- L1194-1198: 条件编译 `WIFI_UNIFIED_COMMAND` 选择 `UNI_EVENT_ID_PHY_ICS_DUMP_DATA_T` / `EXT_EVENT_PHY_ICS_DUMP_DATA_T`
- L1199-1204: `le2cpu32()` / `SWAP32()` — 时间戳字节序处理
- L1214-1216: 循环 SWAP32 每个数据元素
- L1227: `os_alloc_mem(pAd, &buffer, msg_len)` — 分配消息缓冲区
- L1232-1243: `#ifdef FW_LOG_DUMP` — 填充 FW_BIN_LOG_HDR_T 头部
  - L1237-1238: `chip_dbg->get_lpon_frcr(pAd)` — **有源码函数指针**（或使用时间戳）
- L1246: `NdisCopyMemory(...)` — 拷贝数据
- L1248-1253:
  - L1249: `if (pAd->PhyIcsFlag)` → `RTEnqueueInternalCmd(pAd, CMDTHRED_FW_LOG_TO_FILE, ...)` — 写入文件
  - L1252: `os_free_mem(buffer)`

**条件编译分支：**
```c
#ifdef FW_LOG_DUMP           // L1173: FW日志转储使能
    // L1174-1175: 获取FwLogCtrl和serialID
    // L1232-1243: 填充log header
#endif
#ifdef WIFI_UNIFIED_COMMAND  // L1180
    // L1181: UNI_EVENT_ID_PHY_ICS_DUMP_DATA_T
#else                        // L1182
    // L1183: EXT_EVENT_PHY_ICS_DUMP_DATA_T
#endif
```

**异常路径：**
- L1227: `os_alloc_mem` 失败 → `return`（静默丢弃数据）

---

## 调用链18：ExtEventThroughputBurst（L1263-1304）
**条件编译：** `#ifdef RACTRL_FW_OFFLOAD_SUPPORT` (L1262)

```
VOID ExtEventThroughputBurst(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**入口：** MCU 事件回调

**内部调用：**
- L1266: `(POS_COOKIE)pAd->OS_Cookie` — 获取 OS Cookie
- L1272-1282: 根据接口类型选择 wdev
  - `INT_APCLI` + `CONFIG_STA_SUPPORT` → `pAd->StaCfg[...].wdev`
  - else + `CONFIG_AP_SUPPORT` → `pAd->ApCfg.MBSSID[...].wdev`
- L1297: `wlan_operate_get_rts_pkt_thld(wdev)` — 获取RTS包阈值
- L1298: `wlan_operate_get_rts_len_thld(wdev)` — 获取RTS长度阈值
- L1301: `HW_SET_RTS_THLD(pAd, wdev, pkt_num, length)` — 设置RTS阈值（硬件寄存器设置）

**返回值处理：** VOID

**异常路径：**
- L1284-1288: `!Data \|\| !wdev` → return（静默丢弃）

---

## 调用链19：ExtEventGBand256QamProbeResule（L1307-1334）
**条件编译：** `#ifdef RACTRL_FW_OFFLOAD_SUPPORT`

```
VOID ExtEventGBand256QamProbeResule(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**内部调用：**
- L1316: `WCID_GET_H_L(pResult->ucWlanIdxHnVer, pResult->ucWlanIdxL)` — 合并WCID
- L1317: `entry_get(pAd, u2WlanIdx)` — 获取MAC表项
- L1325-1326: 成功时设置 `pEntry->fgGband256QAMSupport = TRUE`

**异常路径：**
- L1319-1322: `!pEntry \|\| IS_ENTRY_NONE(pEntry)` → return（静默）
- L1330-1332: `Data == NULL` → 仅打印错误

---

## 调用链20：ExtEventAssertDumpHandler（L1339-1387）

```
VOID ExtEventAssertDumpHandler(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length, EVENT_RXD *event_rxd)
```

**入口：** MCU 断言信息上报

**全局变量：** `UINT max_line = 130` (L1337) — 断言日志行数限制

**条件编译分支：**
```c
#ifdef FW_DUMP_SUPPORT     // L1356
    // L1358-1384: FW dump 缓存处理
    // L1359: os_alloc_mem — 分配fw_dump_buffer
    // L1364-1369: 根据s2d_index创建proc文件
    // L1377-1383: 拷贝数据到dump缓冲区
#endif
```

**内部调用：**
- L1359: `os_alloc_mem(pAd, &pAd->fw_dump_buffer, pAd->fw_dump_max_size)` — 分配FW dump缓冲区
- L1364-1369: `RTMP_OS_FWDUMP_PROCCREATE(pAd, "_N9"/"_CR4"/"\0")` — 创建proc文件
- L1378: `os_move_mem(pAd->fw_dump_buffer + pAd->fw_dump_size, Data, Length)` — 拷贝dump数据

**异常路径：**
- L1359-1373: 分配失败 → 打印错误但不影响主流程

---

## 调用链21：ExtEventPsSyncHandler（L1389-1428）

```
VOID ExtEventPsSyncHandler(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**入口：** MCU STA Power Save 同步事件

**内部调用：**
- L1394: `WCID_GET_H_L` — 合并WCID
- L1395-1396: `PD_GET_QM_CTL(qm_ctl)` / `PD_GET_QM_OPS(qm_ops)` — 获取队列管理控制和操作指针
- L1404: `tr_entry_get(pAd, wcid)` — 获取传输条目
- L1405: `OS_SEM_LOCK(&tr_entry->ps_sync_lock)` — **加锁**（行号1405）
- L1410-1423: `do { ... } while (pkt)` 循环获取PS队列包
  - L1411: `qm_ops->get_psq_pkt(pAd, tr_entry)` — **有源码函数指针**
  - L1421: `qm_ops->enq_dataq_pkt(pAd, wdev, pkt, q_idx)` — **有源码函数指针**
- L1425: `OS_SEM_UNLOCK(&tr_entry->ps_sync_lock)` — **释放锁**（行号1425）

**异常路径：**
- L1403: `IS_WCID_VALID(pAd, wcid)` 不成立 → L1427: 打印错误（不return，跳过处理）
- 锁保护区间：L1405-L1425

---

## 调用链22：ExtEventBfStatusRead（L1431-1527）
**条件编译：** `#if defined(MT_MAC) && defined(TXBF_SUPPORT)` (L1430)

```
VOID ExtEventBfStatusRead(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**入口：** MCU TXBF 状态上报

**内部调用：**
- L1435: `hc_get_chip_ops(pAd->hdev_ctrl)` → **边界**
- L1455: `#if defined(CONFIG_ATE)` + `ATE_ON(pAd)` → 
  - `#ifdef DOT11_HE_AX`: `TxBf_Status_Update(pAd, Data, Length)`
    - **定义：** `feature/txbf/cmm_txbf_mt.c:2887`
  - `#else`: `HQA_BF_INFO_CB(pAd, Data, Length)`
- L1461-1526: switch on `ucBfDataFormatID`
  - `BF_PFMU_TAG` (L1462): `ops->dump_pfmu_tag` — **有源码函数指针**
  - `BF_PFMU_DATA` (L1469): `ops->dump_pfmu_data` — **有源码函数指针**
  - `BF_PFMU_PN` (L1476): `TxBfProfilePnPrint(ucBw, aucBuffer)`
    - **定义：** `feature/txbf/cmm_txbf_mt.c:2070`
  - `BF_PFMU_MEM_ALLOC_MAP` (L1481): `TxBfProfileMemAllocMap(aucBuffer)`
  - `BF_STAREC` (L1485): `StaRecBfRead(pAd, aucBuffer)`
  - `BF_CAL_PHASE` (L1489): `ops->iBFPhaseCalReport(...)` — **有源码函数指针**
  - `BF_FBRPT_DBG_INFO` (L1500): `TxBfFbRptDbgInfoPrint(pAd, ...)`
  - `BF_EVT_TXSND_INFO` (L1504): `TxBfTxSndInfoPrint(pAd, ...)`
  - `BF_EVT_PLY_INFO` (L1508): `TxBfPlyInfoPrint(pAd, ...)`
  - `BF_EVT_METRIC_INFO` (L1512): `HeRaMuMetricInfoPrint(pAd, ...)`
  - `BF_EVT_TXCMD_CFG_INFO` (L1516): `TxBfTxCmdCfgInfoPrint(pAd, ...)`
  - `BF_EVT_SND_CNT_INFO` (L1520): `TxBfSndCntInfoPrint(pAd, ...)`
  - `default` (L1524): break

**条件编译分支（ATE）：**
```c
#if defined(CONFIG_ATE)              // L1451
    if (ATE_ON(pAd))
    #ifdef DOT11_HE_AX               // L1454
        TxBf_Status_Update(pAd, ...)
    #else
        HQA_BF_INFO_CB(pAd, ...)
    #endif
#endif
```

**异常路径：**
- L1437-1443: `Data/NULL` 任一为 NULL → return
- L1445-1449: `ops == NULL` → return

**返回值处理：** VOID

---

## 调用链23：MecInfoAmsduEnPrint（L1530-1567）

```
VOID MecInfoAmsduEnPrint(PRTMP_ADAPTER pAd, PUINT32 pu4Buf)
```

**入口：** `ExtEventMecInfoRead` 调用

**内部调用：**
- L1537: `hc_get_chip_wtbl_max_num(pAd)`
- L1551: `VALID_UCAST_ENTRY_WCID(pAd, u2WlanIdx)` — 宏，遍历有效WCID
- L1552: `entry_get(pAd, u2WlanIdx)` — 获取MAC表项
- L1559: `#ifdef SW_CONNECT_SUPPORT`: `IS_SW_STA(tr_entry)` → `continue`

**条件编译分支：**
```c
#ifdef SW_CONNECT_SUPPORT   // L1538
    // 跳过 SW STA
#endif
```

---

## 调用链24-25：MecInfoAmsduThrPrint + ExtEventMecInfoRead（L1569-1630）

```
VOID MecInfoAmsduThrPrint(PRTMP_ADAPTER pAd, PUINT32 pu4Buf)
VOID ExtEventMecInfoRead(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**ExtEventMecInfoRead 分发逻辑：**
- L1603-1608: 按 `u2ReadType` 分发
  - `MEC_EVENT_READ_TYPE_ALL \| MEC_EVENT_READ_TYPE_ALGO_EN` → `MecInfoAmsduEnPrint`
  - `MEC_EVENT_READ_TYPE_ALL \| MEC_EVENT_READ_TYPE_AMSDU_THR` → `MecInfoAmsduThrPrint`
  - `MEC_EVENT_READ_TYPE_AMSDU_ERROR_NOTIFY` → 错误通知处理（L1610-1628）

**异常路径：**
- L1616-1618: `SW_CONNECT_SUPPORT` + `IS_SW_STA` → return（静默）
- L1622: `IS_ENTRY_CLIENT && SST_ASSOC` 才设置 `agg_err_flag`

---

## 调用链26：ExtEventFwLog2HostHandler（L1632-1673）

```
VOID ExtEventFwLog2HostHandler(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length, EVENT_RXD *event_rxd)
```

**入口：** MCU FW日志上报

**内部调用：**
- L1645: `RtmpOsGetNetDevName(pAd->net_dev)` — 获取网络设备名
- L1650-1672: 按 `s2d_index` 分发
  - `N92HOST` (L1650): 
    - `#ifdef FW_LOG_DUMP`: 检查Magic Number → `RTEnqueueInternalCmd(pAd, CMDTHRED_FW_LOG_TO_FILE, ...)` 或 `fw_log_to_ethernet(pAd, Data, Length)`
    - `#ifdef PRE_CAL_TRX_SET1_SUPPORT`: 条件打印
    - `else`: `MTWF_PRINT("N9 LOG(%s): %s\n", ...)`
  - `CR42HOST` (L1667): `MTWF_PRINT("CR4 LOG(%s): %s\n", ...)`
  - else (L1669-1671): 打印未知MCU LOG

**条件编译分支：**
```c
#ifdef FW_LOG_DUMP              // L1637
    // 获取FwLogCtrl, serialID
    // L1652-1658: Bin log 处理
#endif
#ifdef PRE_CAL_TRX_SET1_SUPPORT // L1661
    // KtoFlashDebug条件打印
#endif
```

---

## 调用链27：ExtEventBTCoexHandler（L1675-1777）
**条件编译：** `#ifdef COEX_SUPPORT`

```
VOID ExtEventBTCoexHandler(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**入口：** MCU BT共存事件

**SubOpCode 分发：**
| SubOpCode | 处理 | 行号 |
|-----------|------|------|
| 0x01 | `_EVENT_COEX_CMD_RESPONSE_T` → 打印响应状态 | L1688-1693 |
| 0x02 | `_EVENT_COEX_REPORT_COEX_MODE_T` → 更新 `pAd->BtCoexSupportMode/Mode` | L1694-1704 |
| 0x03 | `_EVENT_COEX_MASK_OFF_TX_RATE_T` → 打印 | L1705-1709 |
| 0x04 | `_EVENT_COEX_CHANGE_RX_BA_SIZE_T` → BA窗口大小调整 | L1710-1763 |
| 0x05 | `_EVENT_COEX_LIMIT_BEACON_SIZE_T` → 设置 `pAd->BtCoexBeaconLimit` | L1764-1769 |
| 0x06 | `_EVENT_COEX_EXTEND_BTO_ROAMING_T` → 打印 | L1770-1776 |

**SubOpCode 0x04 详细路径 (L1710-1763)：**
- L1719: `entry_get(pAd, BSSID_WCID)`
- L1724: `ba_get_default_max_ba_wsize(pEntry->wdev, pAd)`
- L1727-1739: `#ifdef DOT11_EHT_BE` — MLO处理（`mt_rcu_read_lock` / `rcu_dereference` / `mt_rcu_read_unlock`）
  - L1731: `mt_rcu_read_lock()`
  - L1732: `rcu_dereference(pEntry->mld_entry)`
  - L1733-1735: NULL检查 → `mt_rcu_read_unlock` + return
- L1744: `wlan_config_get_ba_tx_wsize(wdev)`
- L1745: `wlan_config_get_ba_rx_wsize(wdev)`
- L1757: `wlan_config_set_ba_txrx_wsize(wdev, ba_tx_wsize, ba_rx_wsize, max_ba_wsize)`
- L1758: `ba_ori_session_tear_down(pAd, BSSID_WCID, 0, FALSE)`
- L1759: `ba_rec_session_tear_down(pAd, BSSID_WCID, 0, FALSE)`

**锁：**
- L1731-1738: RCU锁（DOT11_EHT_BE条件内）

---

## 调用链28：MtUpdateBcnToMcuV2（L1781-1800）
**条件编译：** `#ifdef DOT11V_MBSSID_SUPPORT` (L1780)

```
BOOLEAN MtUpdateBcnToMcuV2(RTMP_ADAPTER *pAd, VOID *wdev_void, BOOLEAN BcnSntReq, UCHAR UpdateReason)
```

**入口：** Beacon更新请求

**内部调用：**
- L1797: `AsicBssInfoUpdate(pAd, &bss)` — 更新BSS信息到硬件
  - **定义：** ASIC层函数（通过 `hc_get_chip_ops` 或直接硬件操作）

**返回值：** `TRUE` 固定

---

## 调用链29：MtUpdateBcnToMcu（L1802-1950）
**条件编译：** `#else`（即 `!DOT11V_MBSSID_SUPPORT`）

```
BOOLEAN MtUpdateBcnToMcu(RTMP_ADAPTER *pAd, VOID *wdev_void, BOOLEAN BcnSntReq, UCHAR UpdateReason)
```

**入口：** Beacon 更新（非 MBSSID 路径）

**内部调用：**
- L1826: `hc_get_chip_cap(pAd->hdev_ctrl)` → `cap->tx_hw_hdr_len`
- L1832: `os_alloc_mem(NULL, &bcn_offload_v2, sizeof(*bcn_offload_v2))`（`BCN_V2_SUPPORT`）
- L1899: `MtCmdBcnV2OffloadSet(pAd, bcn_offload_v2)`（V2路径）
  - **定义：** `chip/mcu/mt_cmd.c`
- L1914/1936: `MtCmdBcnOffloadSet(pAd, &bcn_offload)`（V1路径）
  - **定义：** `chip/mcu/mt_cmd.c:7494`
- L1882: `GET_OS_PKT_DATAPTR(pkt)` — 获取skb数据指针
- L1918-1937: BCN_V2_SUPPORT未使能时的处理

**条件编译分支：**
```c
#ifdef BCN_V2_SUPPORT          // L1817
    // L1831-1915: PKT_V2_BCN 路径
#else                          // L1916
    // L1917-1937: PKT_V1_BCN 路径
#endif

#ifdef CONFIG_AP_SUPPORT       // L1808
    // L1893-1897/1908-1911/1925-1933: TIM/CSA/BCC IE位置设置
#endif

#ifdef DOT11_HE_AX             // L1809/1823
    // BCC IE 位置
#endif
```

**异常路径：**
- L1833-1836: `bcn_offload_v2` 分配失败 → return FALSE
- L1845-1852: `!wdev` → return FALSE（释放v2后）
- L1857-1865: `!bcn_buf` → return FALSE（释放v2后）
- L1940-1947: `pkt == NULL` → return FALSE（释放v2后）

**返回值：** BOOLEAN（TRUE=成功，FALSE=失败）

**内存泄漏风险：** 
- L1944: 仅在 `UpdatePktType == PKT_V2_BCN` 时释放 `bcn_offload_v2`
- L1849: 同上
- L1861: 同上

---

## 调用链30：ExtEventPretbttIntHandler（L1953-1962）

```
VOID ExtEventPretbttIntHandler(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**入口：** MCU Pre-TBTT 中断

**内部调用：**
- L1956-1959: 检查设备状态标志（BULKOUT_RESET / HALT_IN_PROGRESS / START_UP / NIC_NOT_EXIST）
- L1961: `RTMP_HANDLE_PRETBTT_INT_EVENT(pAd)` — 宏，处理 Pre-TBTT 事件

---

## 调用链31-37：Thermal 事件处理（L1964-2136）

全部入口：MCU thermal 事件回调，由 `EventThermalProtectHandler` 统一分发

### EventThermalProtectHandler（L2061-2097）
switch `ucEventCategoryID`:
| CategoryID | Handler | 行 |
|-----------|---------|----|
| `THERMAL_PROTECT_EVENT_REASON_NOTIFY` | `EventThermalProtectReasonNotify` | L2071 |
| `TXPOWER_EVENT_THERMAL_PROT_SHOW_INFO` | `EventThermalProtectInfo` | L2075 |
| `THERMAL_PROTECT_EVENT_DUTY_NOTIFY` | `EventThermalProtDutyNotify` | L2079 |
| `THERMAL_PROTECT_EVENT_RADIO_NOTIFY` | `EventThermalRadioNotify` | L2083 |
| `THERMAL_PROTECT_EVENT_MECH_INFO` | `EventThermalProtInfo` | L2087 |
| `THERMAL_PROTECT_EVENT_DUTY_INFO` | `EventThermalProtDutyInfo` | L2091 |

**EventThermalProtectReasonNotify（L2099-2115）：**
- L2111-2113: `Reason == THERAML_PROTECTION_REASON_RADIO` → `RTMP_SET_THERMAL_RADIO_OFF(pAd)` — 关断射频

**所有 Thermal 处理器特征：**
- 均检查 `event_buf == NULL` 后静默返回
- 均为 `VOID`，无返回值
- 均只做日志打印或状态设置，无后续硬件交互在此函数内

---

## 调用链38：ExtEventMaxAmsduLengthUpdate（L2138-2175）

```
VOID ExtEventMaxAmsduLengthUpdate(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**入口：** FW更新AMSDU最大长度

**内部调用：**
- L2152-2153: `amsdu_len == 0` → 修正为 `MAX_MSDU_SIZE`
- L2169: `entry_get(pAd, wcid)`

**条件编译分支：**
```c
#ifdef SW_CONNECT_SUPPORT   // L2147
    // tr_entry_get + IS_SW_STA → return
#endif
```

**异常路径：**
- L2160-2161: `!VALID_UCAST_ENTRY_WCID` → return（静默）
- L2164-2166: IS_SW_STA → return（静默）
- L2171: `mac_entry->amsdu_limit_len == 0` → 不更新

---

## 调用链39：ExtEventBaTriggerHandler（L2177-2206）

```
VOID ExtEventBaTriggerHandler(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**入口：** FW触发BA会话建立

**内部调用：**
- L2181: `WCID_GET_H_L`
- L2186: `hc_get_chip_wtbl_max_num(pAd)`
- L2192: `entry_get(pAd, u2WlanIdx)`
- L2200: `tr_entry_get(pAd, u2WlanIdx)`
- L2205: `ba_ori_session_start(mac_ad, tr_entry->wcid, prEventExtBaTrigger->ucTid)` — 发起BA会话

**异常路径：**
- L2186-2191: `u2WlanIdx >= wtbl_max_num` → return（静默）
- L2194-2198: `!entry \|\| !IS_VALID_ENTRY` → return（静默）

---

## 调用链40：ExtEventTmrCalcuInfoHandler（L2208-2221）

```
VOID ExtEventTmrCalcuInfoHandler(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**入口：** FW TMR（Timing Measurement Report）计算结果

**内部调用：**
- L2217: `#ifdef CFG_BIG_ENDIAN`: `RTMPEndianChange(...)`
- L2220: `TmrReportParser(pAd, p_tmr_frm, TRUE, le2cpu32(ptmr_calcu_info->u4TOAECalibrationResult))`
  - **定义：** TMR报告解析函数

---

## 调用链41：ExtEventCswNotifyHandler（L2223-2270）

```
VOID ExtEventCswNotifyHandler(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**入口：** FW CSA（Channel Switch Announcement）通知

**内部调用：**
- L2234-2236: `wdev_search_by_band_omac_idx(pAd, ...)`
  - **定义：** `common/wdev.c:694`
- L2259: `HcGetBandByWdev(wdevEach)` — 获取band索引
- L2265-2268: `#ifdef CONFIG_AP_SUPPORT`
  - L2266: `pDot11h->CSCount = pDot11h->CSPeriod`
  - L2267: `ChannelSwitchingCountDownProc(pAd, wdev)`
    - **定义：** `common/cmm_radar.c:614`

**异常路径：**
- L2238-2239: `!wdev` → return（静默）
- L2240-2244: 设备状态不合法 → return
- L2247-2248: `pDot11h == NULL` → return（静默）

**锁：** `pAd->WdevListLock` 在 `wdev_search_by_band_omac_idx` 内部获取释放

---

## 调用链42：ExtEventBccNotifyHandler（L2273-2285）
**条件编译：** `#ifdef DOT11_HE_AX`

```
VOID ExtEventBccNotifyHandler(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**入口：** FW BSS Color Change 通知

**内部调用：**
- L2279: `wdev_search_by_band_omac_idx(pAd, ...)`
- L2284: `bcn_bpcc_ct_switch(pAd, wdev, BCN_BPCC_HEOP, BCN_BPCC_HEOP_BSS_COLOR)` — BSS Color切换

**异常路径：**
- L2281-2282: `!wdev` → return（静默）

---

## 调用链43：ExtEventMuruHandler（L2287-2332）
**条件编译：** `#ifdef DOT11_HE_AX`

```
VOID ExtEventMuruHandler(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**入口：** FW MURU（MU-MIMO/MU-RU）事件

**条件编译：**
```c
#if defined(CFG_SUPPORT_FALCON_MURU) && defined(CONFIG_AP_SUPPORT)  // L2290
    // 实际处理代码
#endif
```

**事件ID分发（L2300-2331）：**
| u4EventId | Handler | 行 |
|-----------|---------|----|
| `MURU_EVENT_TUNE_AP_MUEDCA` | `muru_tune_ap_muedca_handler(pAd, Data, Length)` | L2305 |
| `MURU_EVENT_GET_MURU_STATS_MODE_A` | `muru_statistic_handler(pAd, Data, Length)` | L2312 |
| `MURU_EVENT_GET_MUMIMO_STATS_MODE_B` | `muru_mimo_stat_handler(pAd, Data, Length)` | L2319 |
| `MURU_EVENT_GET_DBG_STATS_MODE_C` | `muru_dbg_stat_handler(pAd, Data, Length)` | L2325 |

**所有 handler 定义：** **有源码**（feature/muru/ 目录）

---

## 调用链44：ExtEventBssAcQPktNumHandler（L2336-2378）

```
VOID ExtEventBssAcQPktNumHandler(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**入口：** FW BSS AC队列包计数上报

**内部调用：**
- L2368-2370: 阈值选择（wifi_cert 或默认）
- L2374: `pAd->tx_one_second_ac_counter++` — 超过阈值时递增
- L2377: `mt_dynamic_wmm_be_tx_op(pAd, ONE_SECOND_NON_BE_PACKETS_THRESHOLD)` — 动态WMM调整

**条件编译分支：**
```c
#ifdef CFG_BIG_ENDIAN  // L2346
    // le2cpu32(x4)
#endif
```

---

## 调用链45-46：Hotspot R2 事件（L2380-2477）
**条件编译：** `#ifdef CONFIG_HOTSPOT_R2`

### ExtEventReprocessPktHandler（L2380-2447）
**内部调用：**
- L2389: `hc_get_ct_cb(pAd->hdev_ctrl)` — 获取Token CB
- L2396: `le2cpu16` 转换Token ID
- L2402: `token_tx_get_queue_by_token_id(cb, reprocessToken)` — 获取Token队列
- L2403: `token_tx_deq(pAd, que, reprocessToken, &Type)` — 出队
- L2420: `hotspot_check_dhcp_arp(pAd, pPacket)` — DHCP/ARP检查
- L2437: `send_data_pkt(pAd, wdev, pPacket)` — 直接发送
- L2440/2444: `RELEASE_NDIS_PACKET_IRQ(pAd, pPacket, NDIS_STATUS_SUCCESS)` — 释放包

**异常路径：**
- L2393-2394: `cb == NULL` → return
- L2405-2410: `pPacket == NULL` → return
- L2428-2433: `!pMacEntry \|\| !wdev` → RELEASE_NDIS_PACKET + return
- L2441-2444: 非数据包类型 → 释放+错误日志

### ExtEventGetHotspotCapabilityHandler（L2449-2477）
仅打印调试信息，对比 FW CR4 和 DRIVER 的Hotspot能力标志

---

## 调用链47：ext_event_get_cr4_multi_tx_statistics（L2480-2509）

```
VOID ext_event_get_cr4_multi_tx_statistics(RTMP_ADAPTER *pAd, UINT8 *data, UINT32 len)
```

**入口：** FW CR4多站TX统计上报

**内部调用：**
- L2488: `entry_get(pAd, sta->wlan_index)` — 获取MAC表项
- L2496-2507: 更新 `one_sec_M2U_TxBytes/TxPackets` 或 `OneSecTxBytes/one_sec_tx_pkts/AvgTxBytes/avg_tx_pkts`

**条件编译分支：**
```c
#if defined(IGMP_SNOOP_SUPPORT) && defined(IGMP_SNOOPING_OFFLOAD)  // L2495
    // M2U统计路径（IGMP offload）
#else
    // 普通统计路径
#endif
```

**异常路径：**
- L2490-2493: `!entry` → `continue`（静默跳过）

---

## 调用链48：ext_event_get_igmp_multicast_table（L2512-2534）
**条件编译：** `#ifdef IGMP_TVM_SUPPORT`

```
VOID ext_event_get_igmp_multicast_table(RTMP_ADAPTER *pAd, UINT8 *data, UINT32 len)
```

**入口：** FW IGMP组播表查询结果

**内部调用：**
- L2526: `IgmpSnoopingGetMulticastTable(pAd, ...)` — IGMP snooping 获取组播表

**异常路径：**
- L2517-2522: `len < sizeof(EXT_EVENT_ID_IGMP_MULTICAST_SET_GET)` → return（长度检查）

---

## 调用链49：ExtEventEDCCA（L2536-2565）

```
VOID ExtEventEDCCA(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**入口：** FW EDCCA（Enhanced Dynamic Clear Channel Assessment）结果

**内部调用：**
- L2540-2564: switch `u1CmdIdx`
  - `GET_EDCCA_CTRL_EN` (L2541): 打印 `i1CrVal[0]`
  - `GET_EDCCA_CTRL_THRES` (L2545-2563):
    - L2549-2561: 循环3次（BW20/40/80）
    - L2555-2556: 如果是初始值 `0x7f` → 更新 `pAd->CommonCfg.u1EDCCAThreshold[i]`

---

## 调用链50：ExtEventNFAvgPwr（L2567-2661）

```
VOID ExtEventNFAvgPwr(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**入口：** FW 噪声底噪（Noise Floor）平均功率上报

**内部调用：**
- L2596-2639: 按 `u1mode` 区分
  - `mode == 0` (L2597-2616): Idle Power（4路天线dBm计算）
  - `else` (L2617-2638): IPI（每天线直方图→dBm）
- L2641-2643: 计算 `band0_nf_total`
- L2650-2658: 条件编译更新 `pAd->Avg_NF` 或 `pAd->ChannelInfo.AvgNF`

**条件编译分支：**
```c
#ifdef OFFCHANNEL_SCAN_FEATURE  // L2646
    if (OffChScan_Ongoing == FALSE)
        #ifdef NF_SUPPORT_V2    // L2650
            pAd->Avg_NF = ...
        #endif
    if (OffChScan_Ongoing == TRUE)
        pAd->ChannelInfo.AvgNF = ...
#else
    #ifdef NF_SUPPORT_V2
        pAd->Avg_NF = ...
    #endif
#endif
```

**异常路径：**
- L2585-2589: `band0_ipi_ant == 0 \|\| > 4` → 使用默认值2（静默修正）
- L2610-2613: `snprintf` 错误 → return（数据丢弃）
- L2632-2635: `snprintf` 错误 → return

---

## 调用链51：ExtEventGetAllStaStats（L2663-2845）

```
VOID ExtEventGetAllStaStats(RTMP_ADAPTER *pAd, UINT8 *Data, UINT32 Length)
```

**入口：** FW 全站统计上报

**事件类型分发（L2670-2844）：**
| event_type | 条件 | 行号 |
|-----------|------|------|
| `EVENT_PHY_ALL_TX_RX_RATE` | `#ifdef CONFIG_MAP_SUPPORT` | L2671-2763 |
| `EVENT_PHY_TX_STAT_PER_WCID` | `#ifdef EAP_STATS_SUPPORT` | L2765-2790 |
| `EVENT_PHY_RX_STAT` | `#ifdef EAP_STATS_SUPPORT` | L2792-2808 |
| `EVENT_PHY_TXRX_AIR_TIME` | 无条件 | L2809-2841 |
| `default` | 无条件 | L2842-2843 |

### EVENT_PHY_ALL_TX_RX_RATE 详细路径（L2671-2763）
- L2679-2761: 遍历所有STA
- L2687-2721: TX速率解析（HE/VHT/OFDM/legacy）
- L2723-2757: RX速率解析（同样4种模式）
- L2706/2712/2717/2721: 更新 `pEntry->map_LastTxRate`
- L2742/2748/2753/2757: 更新 `pEntry->map_LastRxRate`

### EVENT_PHY_TXRX_AIR_TIME 详细路径（L2809-2841）
- L2814-2840: 遍历所有STA，更新 `pEntry->TxRxTime[k][0/1]`
- L2819-2837: **FW wrap处理** — 检测wrap-around并修复累加值

**条件编译分支：**
```c
#ifdef CONFIG_MAP_SUPPORT           // L2673
    // TX/RX速率处理
#endif
#ifdef EAP_STATS_SUPPORT            // L2767
    // TX统计/RX统计
#endif
#ifdef WIFI_IAP_STA_DUMP_FEATURE    // L2776
    // 包含IS_ENTRY_PEER_AP判断
#endif
```

---

## 汇总

### 1. 调用链总条数

| 编号 | 函数名 | 行号范围 | 类型 |
|------|--------|---------|------|
| 1 | EventExtCmdResult | L55-66 | 事件处理 |
| 2 | EventChPrivilegeHandler | L68-71 | 事件处理（空） |
| 3 | ExtEventRoamingDetectionHandler | L75-86 | 事件处理 |
| 4 | ExtEventBeaconLostHandler | L89-178 | 事件处理 |
| 5 | ExtEventRddReportHandler | L180-207 | 事件处理 |
| 6 | ExtEventIdlePwrReportHandler | L211-224 | 事件处理 |
| 7 | ExtEventWifiSpectrumHandler | L235-258 | 事件处理 |
| 8 | WifiSpectrumRawDataHandler | L267-281 | CMD队列处理 |
| 9 | ExtEventWifiSpectrumUnSolicitRawDataHandler | L290-459 | 主动上报处理 |
| 10 | ExtEventWifiSpectrumUnSolicitIQDataHandler | L469-606 | 主动上报处理 |
| 11 | ICapRawDataHandler | L617-631 | CMD队列处理 |
| 12 | ExtEventICap96BitDataParser | L640-874 | 数据解析 |
| 13 | ExtEventICapUnSolicit96BitRawDataHandler | L883-1007 | 主动上报处理 |
| 14 | ExtEventICapUnSolicitIQDataHandler | L1017-1096 | 主动上报处理 |
| 15 | ExtEventICapUnSolicitStatusHandler | L1105-1135 | 主动上报处理 |
| 16 | PhyIcsRawDataHandler | L1146-1157 | CMD队列处理 |
| 17 | ExtEventPhyIcsUnSolicitDataHandler | L1167-1259 | 主动上报处理 |
| 18 | ExtEventThroughputBurst | L1263-1304 | 事件处理 |
| 19 | ExtEventGBand256QamProbeResule | L1307-1334 | 事件处理 |
| 20 | ExtEventAssertDumpHandler | L1339-1387 | 事件处理 |
| 21 | ExtEventPsSyncHandler | L1389-1428 | 事件处理 |
| 22 | ExtEventBfStatusRead | L1431-1527 | 事件处理 |
| 23 | MecInfoAmsduEnPrint | L1530-1567 | 打印辅助 |
| 24 | MecInfoAmsduThrPrint | L1569-1589 | 打印辅助 |
| 25 | ExtEventMecInfoRead | L1591-1630 | 事件处理 |
| 26 | ExtEventFwLog2HostHandler | L1632-1673 | 事件处理 |
| 27 | ExtEventBTCoexHandler | L1675-1777 | 事件处理 |
| 28 | MtUpdateBcnToMcuV2 | L1781-1800 | Beacon下发 |
| 29 | MtUpdateBcnToMcu | L1802-1950 | Beacon下发 |
| 30 | ExtEventPretbttIntHandler | L1953-1962 | 事件处理 |
| 31 | EventThermalProtDutyNotify | L1964-1988 | Thermal事件 |
| 32 | EventThermalRadioNotify | L1990-2009 | Thermal事件 |
| 33 | EventThermalProtInfo | L2011-2042 | Thermal事件 |
| 34 | EventThermalProtDutyInfo | L2043-2059 | Thermal事件 |
| 35 | EventThermalProtectHandler | L2061-2097 | Thermal分发 |
| 36 | EventThermalProtectReasonNotify | L2099-2115 | Thermal事件 |
| 37 | EventThermalProtectInfo | L2117-2136 | Thermal事件 |
| 38 | ExtEventMaxAmsduLengthUpdate | L2138-2175 | 事件处理 |
| 39 | ExtEventBaTriggerHandler | L2177-2206 | 事件处理 |
| 40 | ExtEventTmrCalcuInfoHandler | L2208-2221 | 事件处理 |
| 41 | ExtEventCswNotifyHandler | L2223-2270 | 事件处理 |
| 42 | ExtEventBccNotifyHandler | L2273-2285 | 事件处理 |
| 43 | ExtEventMuruHandler | L2287-2332 | 事件处理 |
| 44 | ExtEventBssAcQPktNumHandler | L2336-2378 | 事件处理 |
| 45 | ExtEventReprocessPktHandler | L2380-2447 | 事件处理 |
| 46 | ExtEventGetHotspotCapabilityHandler | L2449-2477 | 事件处理 |
| 47 | ext_event_get_cr4_multi_tx_statistics | L2480-2509 | 事件处理 |
| 48 | ext_event_get_igmp_multicast_table | L2512-2534 | 事件处理 |
| 49 | ExtEventEDCCA | L2536-2565 | 事件处理 |
| 50 | ExtEventNFAvgPwr | L2567-2661 | 事件处理 |
| 51 | ExtEventGetAllStaStats | L2663-2845 | 事件处理 |

**合计：51条调用链**

---

### 2. 涉及文件清单

| 文件 | 角色 |
|------|------|
| `chip/mcu/andes_mt.c` | **本文件** — MCU事件主处理入口 |
| `chip/mcu/mt_cmd.c` | 命令构造（`MtCmdMultipleMacRegAccessRead`, `MtCmdBcnOffloadSet` 等） |
| `chip/mcu/fw_cmd.c` | 命令事件框架 |
| `hw_ctrl/hdev_ctrl.c` | 硬件抽象层（`hc_get_chip_ops`, `hc_get_chip_cap`, `hc_get_chip_dbg`） |
| `common/cmm_cmd.c` | 内部命令队列（`RTEnqueueInternalCmd`） |
| `common/cmm_rdm_mt.c` | DFS雷达处理（`WrapDfsRddReportHandle`） |
| `common/bcn.c` | Beacon处理（`UpdateBeaconHandler`） |
| `common/wdev.c` | WiFi设备管理（`wdev_search_by_band_omac_idx`, `wdev_search_by_address`） |
| `common/cmm_radar.c` | CSA/DFS通道切换（`ChannelSwitchingCountDownProc`） |
| `feature/txbf/cmm_txbf_mt.c` | TXBF功能（`TxBf_Status_Update`, `TxBfProfilePnPrint` 等） |
| `include/bcn.h` | Beacon接口声明 |
| `include/mt_rdm.h` | DFS/RDD接口声明 |
| `hw_ctrl/phy/mt_phy.c` | PHY层（`hc_get_chip_ops` 使用） |

---

### 3. 有条件声明无定义的函数

| 函数名 | 引用位置 | 说明 |
|--------|---------|------|
| `ops->SpectrumEventRawDataHandler` | L275 | **有源码函数指针**，在芯片层注册 |
| `ops->ICapEventRawDataHandler` | L625 | **有源码函数指针** |
| `ops->PhyIcsEventRawDataHandler` | L1152 | **有源码函数指针** |
| `ops->dump_pfmu_tag` | L1463 | **有源码函数指针**（TXBF） |
| `ops->dump_pfmu_data` | L1470 | **有源码函数指针** |
| `ops->iBFPhaseCalReport` | L1491 | **有源码函数指针** |
| `ops->get_psq_pkt` | L1411 | **有源码函数指针**（QM） |
| `ops->enq_dataq_pkt` | L1421 | **有源码函数指针**（QM） |
| `chip_dbg->get_lpon_frcr` | L1237 | **有源码函数指针** |
| `muru_tune_ap_muedca_handler` | L2305 | **有源码**（muru 模块） |
| `muru_statistic_handler` | L2312 | **有源码** |
| `muru_mimo_stat_handler` | L2319 | **有源码** |
| `muru_dbg_stat_handler` | L2325 | **有源码** |
| `TmrReportParser` | L2220 | 外部函数（TMR模块） |
| `IgmpSnoopingGetMulticastTable` | L2526 | 外部函数（IGMP模块） |
| `ba_ori_session_start` | L2205 | 外部函数（BA模块） |
| `bcn_bpcc_ct_switch` | L2284 | 外部函数（BSS Color模块） |

---

### 4. 条件编译宏位置汇总

| 宏 | 位置（行） | 作用域 |
|----|-----------|--------|
| `CONFIG_STA_SUPPORT` | L73 | ExtEventRoamingDetectionHandler + BeaconLost的STA分支 |
| `CONFIG_AP_SUPPORT` | L92,104,1808,1893,2265,2290 | AP模式分支 |
| `MT_DFS_SUPPORT` | L180 | ExtEventRddReportHandler |
| `WIFI_SPECTRUM_SUPPORT` | L227,607 | Spectrum事件处理 |
| `INTERNAL_CAPTURE_SUPPORT` | L609,1136 | ICAP事件处理 |
| `PHY_ICS_SUPPORT` | L1138,1260 | PHY ICS事件处理 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | L1262,1335 | Throughput Burst + G-Band 256QAM |
| `MT_MAC` | L1430,1528 | TXBF |
| `TXBF_SUPPORT` | L1430,1528 | TXBF |
| `CONFIG_ATE` | L1117,1132,1451 | ATE模式 |
| `DOT11_HE_AX` | L1454,1809,1876,2272,2334 | HE分支 |
| `WIFI_UNIFIED_COMMAND` | L480,489,660,669,1180,1194 | 统一命令框架 |
| `COEX_SUPPORT` | L1675,1778 | BT共存 |
| `DOT11V_MBSSID_SUPPORT` | L1780,1801 | MBSSID |
| `BCN_V2_SUPPORT` | L1817,1830,1860,1884,1938 | Beacon V2 |
| `FW_LOG_DUMP` | L1173,1232,1356,1637,1651,1655 | FW日志转储 |
| `PRE_CAL_TRX_SET1_SUPPORT` | L1661 | 预校准 |
| `DOT11_EHT_BE` | L1727 | EHT/MLO |
| `SW_CONNECT_SUPPORT` | L1538,1596,1615,2147,2163 | 软件连接 |
| `CFG_BIG_ENDIAN` | L2216,2296,2346,2355 | 大端平台 |
| `CFG_SUPPORT_FALCON_MURU` | L2290,2331 | MURU |
| `CONFIG_HOTSPOT_R2` | L2380,2448,2478 | Hotspot R2 |
| `IGMP_TVM_SUPPORT` | L2511,2534 | IGMP TVM |
| `CONFIG_MAP_SUPPORT` | L2673 | MAP/WiFi EasyMesh |
| `EAP_STATS_SUPPORT` | L2767,2794 | EAP统计 |
| `IGMP_SNOOP_SUPPORT && IGMP_SNOOPING_OFFLOAD` | L2495 | IGMP侦听卸载 |
| `WIFI_IAP_STA_DUMP_FEATURE` | L2776 | IAP STA dump |
| `NF_SUPPORT_V2` | L2650 | Noise Floor V2 |
| `OFFCHANNEL_SCAN_FEATURE` | L2646,2655 | 离线扫描 |
| `RLM_CAL_CACHE_SUPPORT \|\| PRE_CAL_TRX_SET2_SUPPORT` | L26 | 校准缓存 |
| `TXRX_STAT_SUPPORT` | L22,2847 | TX/RX统计 |

---

### 5. 函数指针注册和调用位置

| 函数指针 | 调用位置（本文件） | 注册位置 |
|----------|------------------|---------|
| `ops->SpectrumEventRawDataHandler` | L275 | 芯片init文件（如mt7992.c） |
| `ops->ICapEventRawDataHandler` | L625 | 芯片init文件 |
| `ops->PhyIcsEventRawDataHandler` | L1152 | 芯片init文件 |
| `ops->dump_pfmu_tag` | L1463 | 芯片init文件 |
| `ops->dump_pfmu_data` | L1470 | 芯片init文件 |
| `ops->iBFPhaseCalReport` | L1491 | 芯片init文件 |
| `qm_ops->get_psq_pkt` | L1411 | QM模块初始化 |
| `qm_ops->enq_dataq_pkt` | L1421 | QM模块初始化 |
| `chip_dbg->get_lpon_frcr` | L1237 | 芯片debug初始化 |

**注册机制：**
```c
// hdev_ctrl.c:1660
void hc_register_chip_ops(void *hdev_ctrl, struct _RTMP_CHIP_OP *ops)
{
    struct hdev_ctrl *ctrl = hdev_ctrl;
    os_move_mem(&ctrl->chip_ops, ops, sizeof(*ops));
}
```
在芯片初始化代码（如 `mt7992.c:xxx`）中填充 `struct _RTMP_CHIP_OP` 结构体后调用 `hc_register_chip_ops()` 注册。

---

### 6. 返回值未检查位置

| 位置（行） | 函数 | 返回值类型 | 未检查说明 |
|-----------|------|-----------|-----------|
| L62 | `le2cpu32` | `UINT32` | 宏，返回值未使用 |
| L81 | `le2cpu32` | `UINT32` | 宏，返回值未使用 |
| L247 | `le2cpu32` | `UINT32` | 同上 |
| L355 | `snprintf` | `int` | 检查了 `os_snprintf_error` |
| L361 | `RtmpOSFileWrite` | `INT32` | **未检查**（`retval` 赋值但不使用） |
| L371 | `RtmpOSFileWrite` | `INT32` | **未检查** |
| L531-537 | `snprintf` + `RtmpOSFileWrite` | 同上 | snprintf检查但文件写结果未检查 |
| L551-565 | `snprintf` + `RtmpOSFileWrite` | 同上 | 同上 |
| L1115-1116 | `le2cpu32` | 循环中，返回值用于字节序转换 | 正常用法 |
| L1445-1449 | `ops == NULL` | 指针 | 检查了 |
| L1491-1497 | `ops->iBFPhaseCalReport` | VOID | 函数指针检查但返回值无 |
| L1832 | `os_alloc_mem` | `INT32` | **未检查**（但对应NULL检查） |
| L2186 | `hc_get_chip_wtbl_max_num` | `UINT16` | 未检查合法性 |
| L2267 | `ChannelSwitchingCountDownProc` | VOID | 无返回值 |

**关键未检查：** `RtmpOSFileWrite` 返回值在多个位置未检查（L361, L371, L537, L557, L565），文件写入失败不会被发现。

---

### 7. 静默错误位置

| 位置（行） | 条件 | 错误类型 | 影响 |
|-----------|------|---------|------|
| L217-218 | `!pExtEventIdlePwrReport` | NULL入参 | 数据丢失 |
| L315-319 | 文件句柄NULL | 文件未打开 | 频谱数据丢弃 |
| L322-327 | 包乱序 | FW/驱动不同步 | 数据丢弃 |
| L510-513 | 包乱序 | 同上 | IQ数据丢弃 |
| L906-911 | ICAP包乱序 | 同上 | ICAP数据丢弃 |
| L1039-1043 | ICAP IQ乱序 | 同上 | ICAP IQ数据丢弃 |
| L1227 | `os_alloc_mem` 失败 | 内存不足 | ICS数据丢弃 |
| L1284-1288 | `!Data \|\| !wdev` | NULL入参 | Throughput Burst丢弃 |
| L1319-1322 | `!pEntry \|\| IS_ENTRY_NONE` | MAC表项无效 | Probe结果丢弃 |
| L1330-1332 | Data == NULL | NULL入参 | 仅打印错误 |
| L2160-2161 | `!VALID_UCAST_ENTRY_WCID` | WCID无效 | AMSDU更新丢弃 |
| L2164-2166 | `IS_SW_STA` | 软件STA跳过 | AMSDU更新跳过 |
| L2186-2191 | `u2WlanIdx >= wtbl_max_num` | WCID越界 | BA触发丢弃 |
| L2194-2198 | `!entry \|\| !IS_VALID_ENTRY` | 表项无效 | BA触发丢弃 |
| L2238-2239 | `!wdev` | 设备未找到 | CSA通知丢弃 |
| L2247-2248 | `pDot11h == NULL` | 11h未初始化 | CSA通知丢弃 |
| L2281-2282 | `!wdev` | 设备未找到 | BCC通知丢弃 |
| L2383-2384 | `cb == NULL` | Token CB未初始化 | 包重处理丢弃 |
| L2405-2410 | `pPacket == NULL` | Token错误 | 包重处理丢弃 |
| L2490-2493 | `!entry` | 表项无效 | 统计跳过 |
| L2517-2522 | 长度不足 | 报文异常 | IGMP处理丢弃 |

**最严重：** 所有乱序包检测静默丢弃（L322, L510, L906, L1039）——无重传机制。

---

### 8. 涉及的其他模块

| 模块 | 涉及函数 | 本文件行 |
|------|---------|---------|
| **hw_ctrl（硬件抽象层）** | `hc_get_chip_ops`, `hc_get_chip_cap`, `hc_get_chip_dbg` | 多处 |
| **mt_cmd（MCU命令）** | `MtCmdMultipleMacRegAccessRead`, `MtCmdBcnOffloadSet`, `MtCmdBcnV2OffloadSet` | L665+, L1914+ |
| **cmm_cmd（内部命令队列）** | `RTEnqueueInternalCmd` | L250, L1656 |
| **cmm_rdm（DFS雷达）** | `WrapDfsRddReportHandle`, `dfs_update_radar_info` | L194, L206 |
| **bcn（Beacon管理）** | `UpdateBeaconHandler`, `MtUpdateBcnToMcu/V2` | L134, L1781+ |
| **wdev（WiFi设备）** | `wdev_search_by_address`, `wdev_search_by_band_omac_idx` | L120, L2234 |
| **txbf（波束赋形）** | `TxBf_Status_Update`, `TxBfProfilePnPrint`, 多组ops函数 | L1455-1522 |
| **thermal（热保护）** | 6个EventThermal*函数 | L1964-2136 |
| **coex（BT共存）** | `ExtEventBTCoexHandler` | L1675 |
| **muru（MU-MIMO/RU）** | `muru_*_handler` 4个 | L2301-2326 |
| **hotspot R2** | `ExtEventReprocessPktHandler` 等 | L2380-2477 |
| **IGMP** | `IgmpSnoopingGetMulticastTable` | L2526 |
| **EDCCA** | `ExtEventEDCCA` | L2536 |
| **NF（Noise Floor）** | `ExtEventNFAvgPwr` | L2567 |
| **stats（统计）** | `ExtEventGetAllStaStats` | L2663 |
| **BA（Block ACK）** | `ba_ori_session_start`, `ba_ori_session_tear_down` | L2205, L1758-1759 |
| **QM（队列管理）** | `qm_ops->get_psq_pkt`, `qm_ops->enq_dataq_pkt` | L1411, L1421 |
| **PS（Power Save）** | `ExtEventPsSyncHandler` | L1389 |
| **TMR（时间测量）** | `TmrReportParser` | L2220 |
| **CSA（通道切换）** | `ChannelSwitchingCountDownProc` | L2267 |
| **BSS Color** | `bcn_bpcc_ct_switch` | L2284 |

---

## 有源码清单

```
hw_ctrl/hdev_ctrl.c  ── EXPORT_SYMBOL 边界 ──> hc_get_chip_cap()   L1636
                                              hc_get_chip_ops()   L1649
                                              hc_get_chip_dbg()   (同文件)
                                              hc_register_chip_ops() L1660

chip_ops 函数指针         ── 闭源 ──> SpectrumEventRawDataHandler
                                      ICapEventRawDataHandler
                                      PhyIcsEventRawDataHandler
                                      dump_pfmu_tag / dump_pfmu_data
                                      iBFPhaseCalReport
                                      get_psq_pkt / enq_dataq_pkt
                                      get_lpon_frcr

feature/muru/*.c          ── 闭源 ──> muru_tune_ap_muedca_handler
                                      muru_statistic_handler
                                      muru_mimo_stat_handler
                                      muru_dbg_stat_handler

FW协议结构体              ── 闭源 ──> _EXT_EVENT_*_T / EXT_EVENT_*_T
                                      _EVENT_*_T / UNI_EVENT_*_T
                                      RBIST_DESC_T / EXT_EVENT_RBIST_DUMP_DATA_T

chip/mcu/mt_cmd.c         ── 开源 ──> MtCmdMultipleMacRegAccessRead (L2842)
                                      MtCmdBcnOffloadSet (L7494)
```
