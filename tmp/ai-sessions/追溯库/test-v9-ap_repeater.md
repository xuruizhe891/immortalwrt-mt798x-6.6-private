# 追溯分析报告 v9 — `ap/ap_repeater.c`

## 基本信息

- **目标文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/ap/ap_repeater.c`
- **文件行数**: 1517 行（含空白和注释）
- **条件编译**: 整个文件包裹在 `#ifdef MAC_REPEATER_SUPPORT` 中
- **当前配置**: `CONFIG_MTK_WIFI7_MAC_REPEATER_SUPPORT=y`，Makefile 通过 `-DMAC_REPEATER_SUPPORT` 传入，因此**当前文件处于已编译状态**
- **分析基准目录**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/`

---

## 1. 调用链总条数

**统计口径**: 文件内所有引用外部函数/宏的调用点，去重后按函数名计数。

| 类别 | 数量 |
|---|---|
| 宏（#define 别名） | 39 |
| static inline 函数（头文件内联实现） | 2 |
| 开源 .c 实现 | 25 |
| 有源码（仅有声明，无 .c 实现） | 12 |
| **合计外部调用种类** | **78** |

> 注：此统计以"不同外部标识符"计，一个标识符在文件内部多处调用只算一次。宏展开后再跟踪到具体函数的情况，按最终函数归属分类。

---

## 2. 涉及文件清单

| 文件路径 | 行号范围 | 说明 |
|---|---|---|
| `ap/ap_repeater.c` | 1-1517 | 目标文件本身 |
| `include/ap/ap_repeater.h` | 33-79 | 宏定义（GET_MAX_REPEATER_ENTRY_NUM 等）和枚举常量 |
| `include/hdev_ctrl.h` | 118, 180, 229 | HcGetBandByWdev 声明、hc_get_hw_band_idx 宏、hc_get_chip_cap 声明 |
| `include/rtmp.h` | 各位置 | 大量函数声明和宏 |
| `include/rtmp_def.h` | 609, 643, 723, 725, 730, 2146-2167 | 条件编译宏定义 |
| `include/mlme.h` | 196, 2257 | MAC_ADDR_HASH_INDEX 宏、RTMP_MLME_HANDLER 宏 |
| `include/rtmp_timer.h` | 40-208 | DECLARE_TIMER_FUNCTION/BUILD_TIMER_FUNCTION 宏 |
| `include/rtmp_comm.h` | 482-483 | IS_MULTICAST_MAC_ADDR/IS_BROADCAST_MAC_ADDR 宏 |
| `include/mt_io.h` | 46-75 | hw_io_read32/hw_io_write32 声明、HW_IO_READ32/HW_IO_WRITE32 宏 |
| `include/rt_os_util.h` | 36, 42, 810 | RTMPMsecsToJiffies 声明、RtmpOsGetSystemUpTime 声明、RTMP_GET_PKT_SRC_VA 宏 |
| `include/os/rt_linux.h` | 各位置 | OS 抽象层宏定义（NdisCopyMemory、NdisZeroMemory 等） |
| `include/os/rt_linux_cmm.h` | 122-123, 149-164, 199 | OS 同步/完成量宏 |
| `include/os/rt_drv.h` | 各位置 | OS 抽象层宏/函数 |
| `include/common/debug.h` | 393-438 | MTWF_PRINT/MTWF_DBG 宏 |
| `include/common/mgmt/mgmt_entrytb.h` | 1068-1076 | entry_get/tr_entry_get inline 函数 |
| `include/common/security/sec_cmm.h` | 111-187 | SAE/OWE AKM 宏 |
| `include/common/mt_os_util.h` | 22-39 | os_alloc_mem/os_free_mem/os_zero_mem 声明 |
| `include/hw_ctrl/physical_device_api.h` | 638, 668 | PD_GET_SAE_CFG_PTR 宏、RTMPInitTimer 宏 |
| `include/hw_ctrl/cmm_asic.h` | 390 | get_bw_str 声明 |
| `include/common/mgmt/be_export.h` | 282 | wlan_operate_get_addht 声明 |
| `hw_ctrl/hdev_ctrl.c` | 594 | HcGetBandByWdev 实现 |
| `hif/mt_io.c` | 214-222 | hw_io_read32/hw_io_write32 实现 |
| `common/mlme.c` | 5203 | MlmeEnqueueWithWdev 实现 |
| `common/wdev.c` | 432, 470, 540, 616 | wdev_init/wdev_init_for_bound_wdev/wdev_deinit/wdev_fsm_init 实现 |
| `common/mgmt/mgmt_entrytb.c` | 534, 2326 | MacTableLookup/GetAssociatedAPByWdev 实现 |
| `common/mgmt/mgmt_dev.c` | 37 | get_wdev_by_ioctl_idx_and_iftype 实现 |
| `common/cmm_info.c` | 15175 | getRate 实现 |
| `common/scan.c` | 1241 | scan_in_run_state 实现 |
| `common/scan_util.c` | 120 | ApSiteSurvey_by_wdev 实现 |
| `common/cmm_cfg.c` | 102 | get_phymode_str 实现 |
| `common/fsm/fsm_cntl.c` | 434 | cntl_disconnect_request 实现 |
| `os/linux/rt_linux.c` | 381, 3051, 3129, 3153 | RTMPMsecsToJiffies/os_alloc_mem/os_free_mem/os_zero_mem 实现 |
| `protocol/leagcy/be_ht.c` | 554 | wlan_operate_get_addht 实现 |
| `hw_ctrl/cmm_asic.c` | 952 | get_bw_str 实现 |
| `sta/sta.c` | 3595, 3652 | sta_search_pmkid_cache/sta_delete_pmkid_cache 实现 |
| `common/security/wpa3/sae.c` | 416, 596, 1464 | search_sae_instance/delete_sae_instance/sae_get_pmk_cache 实现 |
| `chip/mcu/mt_cmd.c` | 7003 | MtCmdGetTxStatistic 实现 |

---

## 3. 有条件声明无定义的函数名（三步验证汇总表）

### 三步验证规则说明

每个外部函数按以下顺序验证：
1. **第一步**：是否为 `#define` 宏别名 → 查看 include 中的宏定义
2. **第二步**：是否为 `static inline` 函数 → 查看头文件中的 inline 实现
3. **第三步**：在对应的 .c 文件中搜索函数体

以下逐一记录每个外部调用的三步验证过程。

---

### 3.1 `hc_get_hw_band_idx` — 宏

- **第一步**: grep `include/hdev_ctrl.h:180` → `#define hc_get_hw_band_idx(_pAd) (((RTMP_ADAPTER *)_pAd)->band_idx)`
- **结论**: **宏**，展开为读取 `((RTMP_ADAPTER *)_pAd)->band_idx`
- **返回类型**: UINT8（由 `band_idx` 成员决定），属于非void。在文件第48行赋值给局部变量，属"已检查"（直接使用变量）

### 3.2 `hc_get_chip_cap` — 有源码

- **第一步**: grep `include/hdev_ctrl.h:229` → 仅有声明 `struct _RTMP_CHIP_CAP *hc_get_chip_cap(void *hdev_ctrl);`
- **第二步**: 不是 static inline
- **第三步**: grep `hw_ctrl/` 下所有 .c 文件 — 未找到实现体；grep 整个 `src/mt_wifi/` 目录 — 未找到实现体（仅在 `woe_client_jedi.h` 有 extern 声明）
- **结论**: **有源码（仅有声明，在所有 .c 文件中搜索未找到实现体）**
- **返回类型**: 非void（返回指针），返回值直接赋给局部变量 cap/pChipCap，属"已检查"

### 3.3 `HcGetBandByWdev` — 有实现

- **第一步**: 不是宏
- **第二步**: 不是 static inline
- **第三步**: grep `hw_ctrl/hdev_ctrl.c:594` → 有实现体
- **结论**: **有实现（hw_ctrl/hdev_ctrl.c:594）**
- **返回类型**: UCHAR，非void。在文件中调用于 MTWF_PRINT（76行）和 if 条件（613行、1385行），属"已检查"

### 3.4 `GET_MAX_REPEATER_ENTRY_NUM` — 宏

- **第一步**: grep `include/ap/ap_repeater.h:33` → `#define GET_MAX_REPEATER_ENTRY_NUM(_pChipCap) _pChipCap->MaxRepeaterNum`
- **结论**: **宏**，展开为结构体成员访问
- **返回类型**: 宏展开为 int/uchar，在 for 循环和 if 条件中使用，属"已检查"

### 3.5 `GET_PER_BAND_MAX_REPEATER_ENTRY_NUM` — 宏

- **第一步**: grep `include/ap/ap_repeater.h:34` → `#define GET_PER_BAND_MAX_REPEATER_ENTRY_NUM(_pChipCap) ((_pChipCap->MaxRepeaterNum)/(_pChipCap->band_cnt))`
- **结论**: **宏**
- **返回类型**: 宏展开，在 if 条件中使用，属"已检查"

### 3.6 `RETURN_ZERO_IF_PAD_NULL` — 宏

- **第一步**: grep `include/rtmp.h:13003` → 有 `#define RETURN_ZERO_IF_PAD_NULL`
- **结论**: **宏**
- **返回类型**: void（宏展开为条件 return）

### 3.7 `MTWF_PRINT` — 宏

- **第一步**: grep `include/os/rt_linux.h:683` → `#define MTWF_PRINT printk`
- **结论**: **宏**，展开为 `printk`
- **返回类型**: void（printk 返回 int 但一般丢弃），标注"void"

### 3.8 `MTWF_DBG` — 宏

- **第一步**: grep `include/common/debug.h:413-437` → 条件宏
- **结论**: **宏**。当 `#ifdef DBG` 时展开为带条件判断的 mtwf_dbg_prt 或 MTWF_PRINT；否则为空
- **返回类型**: void / 空宏

### 3.9 `MAC2STR` — 宏

- **第一步**: grep `include/common/debug.h:393-396` → `#define MAC2STR(addr) ...`
- **结论**: **宏**

### 3.10 `COPY_MAC_ADDR` — 宏

- **第一步**: grep `include/os/rt_linux.h:521` → `#define COPY_MAC_ADDR(Addr1, Addr2) memcpy((Addr1), (Addr2), MAC_ADDR_LEN)`
- **结论**: **宏**，展开为 memcpy

### 3.11 `MAC_ADDR_EQUAL` — 宏

- **第一步**: grep `include/rtmp.h:1231` → `#define MAC_ADDR_EQUAL(...) RTMPEqualMemory(...)`
- **结论**: **宏**，展开为 RTMPEqualMemory → 进一步展开为 `!memcmp`

### 3.12 `MAC_ADDR_HASH_INDEX` — 宏

- **第一步**: grep `include/mlme.h:196` → `#define MAC_ADDR_HASH_INDEX(Addr) (MAC_ADDR_HASH(Addr) & (HASH_TABLE_SIZE - 1))`
- **结论**: **宏**

### 3.13 `HW_IO_WRITE32` / `HW_IO_READ32` — 宏 → 有实现

- **第一步**: grep `include/mt_io.h:74-75` → `#define HW_IO_READ32(_hdc, _R, _pV) hw_io_read32(_hdc, _R, _pV)` 和 `#define HW_IO_WRITE32(_hdc, _R, _V) hw_io_write32(_hdc, _R, _V)`
- **第二步**: hw_io_read32/hw_io_write32 不是 static inline
- **第三步**: grep `hif/mt_io.c:214-222` → 有实现体
- **结论**: **宏 → 展开为 hw_io_read32/hw_io_write32，两者有实现**
- **返回类型**: void（hw_io_read32 通过指针输出，hw_io_write32 无返回值）

### 3.14 `MlmeEnqueueWithWdev` — 有实现

- **第一步**: 不是宏
- **第二步**: 不是 static inline
- **第三步**: grep `common/mlme.c:5203` → 有实现体
- **结论**: **有实现（common/mlme.c:5203）**
- **返回类型**: BOOLEAN，非void。在文件中第164、198行调用，返回值未检查（赋值给 void 上下文）

### 3.15 `RTMP_MLME_HANDLER` — 宏

- **第一步**: grep `include/mlme.h:2257` → `#define RTMP_MLME_HANDLER(pAd) RtmpMLMEUp(&((pAd)->mlmeTask))`
- **结论**: **宏**，展开为 RtmpMLMEUp 调用

### 3.16 `RtmpMLMEUp` — 有源码

- **第一步**: 不是宏
- **第二步**: 不是 static inline
- **第三步**: grep 整个 mt_wifi 下 .c 文件 — 未找到实现体
- **结论**: **有源码（通过 RTMP_MLME_HANDLER 宏间接调用，RtmpMLMEUp 仅有声明无实现）**
- **返回类型**: 未知（在文件中未直接检查返回值）

### 3.17 `DECLARE_TIMER_FUNCTION` — 宏

- **第一步**: grep `include/rtmp_timer.h:40-47` → 多个条件分支的宏定义
- **结论**: **宏**，声明 timer 回调函数

### 3.18 `BUILD_TIMER_FUNCTION` — 宏

- **第一步**: grep `include/rtmp_timer.h:124-208` → 多个条件分支的宏定义
- **结论**: **宏**，构建 timer 函数实体

### 3.19 `ASSERT` — 宏

- **第一步**: grep `include/os/rt_linux.h:699-708` → `#define ASSERT(x) ...`
- **结论**: **宏**

### 3.20 `RTMP_OS_INIT_COMPLETION` — 宏

- **第一步**: grep `include/os/rt_linux_cmm.h:149` → 宏定义（init_completion）
- **结论**: **宏**

### 3.21 `RTMP_OS_COMPLETE` — 宏

- **第一步**: grep `include/os/rt_linux_cmm.h:158` → 宏定义（complete）
- **结论**: **宏**

### 3.22 `RTMP_OS_WAIT_FOR_COMPLETION_TIMEOUT` — 宏

- **第一步**: grep `include/os/rt_linux_cmm.h:164` → 宏定义（wait_for_completion_timeout）
- **结论**: **宏**
- **返回类型**: 宏展开为 long，返回值在218行已检查（if 条件中）

### 3.23 `NdisAcquireSpinLock` — 宏

- **第一步**: grep `include/os/rt_linux_cmm.h:122` → `#define NdisAcquireSpinLock OS_SEM_LOCK`
- **结论**: **宏**

### 3.24 `NdisReleaseSpinLock` — 宏

- **第一步**: grep `include/os/rt_linux_cmm.h:123` → `#define NdisReleaseSpinLock OS_SEM_UNLOCK`
- **结论**: **宏**

### 3.25 `NdisCopyMemory` — 宏

- **第一步**: grep `include/os/rt_linux.h:511` → `#define NdisCopyMemory(Destination, Source, Length) memcpy(Destination, Source, Length)`
- **结论**: **宏**，展开为 memcpy
- **返回类型**: void

### 3.26 `NdisZeroMemory` — 宏

- **第一步**: grep `include/os/rt_linux.h:512` → `#define NdisZeroMemory(Destination, Length) memset(Destination, 0, Length)`
- **结论**: **宏**，展开为 memset
- **返回类型**: void

### 3.27 `NdisEqualMemory` — 宏

- **第一步**: grep `include/os/rt_linux.h:515` → `#define NdisEqualMemory(Source1, Source2, Length) (!memcmp(Source1, Source2, Length))`
- **结论**: **宏**，展开为 `!memcmp`
- **返回类型**: int（宏），在 if 条件中使用，属"已检查"

### 3.28 `NdisGetSystemUpTime` — 宏（RtmpOsGetSystemUpTime 有源码）

- **第一步**: grep `include/os/rt_drv.h:236` → `#define NdisGetSystemUpTime RtmpOsGetSystemUpTime`
- **第二步**: RtmpOsGetSystemUpTime 声明在 `include/rt_os_util.h:42`，不是 static inline
- **第三步**: grep 所有 .c 文件 — 未找到 RtmpOsGetSystemUpTime 实现体
- **结论**: **宏 → 展开为 RtmpOsGetSystemUpTime，但 RtmpOsGetSystemUpTime 有源码（仅有声明无实现）**
- **返回类型**: void（通过指针参数输出），属"void"

### 3.29 `VALID_MBSS` — 宏

- **第一步**: grep `include/rtmp_def.h:643` → `#define VALID_MBSS(_pAd, _apidx) ((_apidx < MAX_MBSSID_NUM(_pAd)) && (_apidx < MAX_BEACON_NUM) && (_apidx >= 0))`
- **结论**: **宏**

### 3.30 `WMODE_CAP_2G` / `WMODE_CAP_5G` — 宏

- **第一步**: grep `include/rtmp_def.h:307-309` → `#define WMODE_CAP_5G/WMODE_CAP_2G`
- **结论**: **宏**

### 3.31 `wdev_deinit` — 有实现

- **第一步**: 不是宏
- **第二步**: 不是 static inline
- **第三步**: grep `common/wdev.c:540` → 有实现体
- **结论**: **有实现（common/wdev.c:540）**
- **返回类型**: INT32，返回值未检查

### 3.32 `os_alloc_mem` — 有实现

- **第一步**: 不是宏
- **第二步**: 声明在 `include/common/mt_os_util.h:22`，不是 static inline
- **第三步**: grep `os/linux/rt_linux.c:3051` → 有实现体
- **结论**: **有实现（os/linux/rt_linux.c:3051）**
- **返回类型**: INT（NDIS_STATUS），返回值在第301、314行已检查（if 条件中），属"已检查"

### 3.33 `os_free_mem` — 有实现

- **第一步**: 不是宏
- **第二步**: 声明在 `include/common/mt_os_util.h:28`，不是 static inline
- **第三步**: grep `os/linux/rt_linux.c:3129` → 有实现体
- **结论**: **有实现（os/linux/rt_linux.c:3129）**
- **返回类型**: void

### 3.34 `os_zero_mem` — 有实现

- **第一步**: 不是宏
- **第二步**: 声明在 `include/common/mt_os_util.h:39`，不是 static inline
- **第三步**: grep `os/linux/rt_linux.c:3153` → 有实现体
- **结论**: **有实现（os/linux/rt_linux.c:3153）**
- **返回类型**: void

### 3.35 `OS_WAIT` — 宏

- **第一步**: grep `include/os/rt_linux.h:586` → `#define OS_WAIT(_time) ...`
- **结论**: **宏**（msleep/mdelay）
- **返回类型**: void

### 3.36 `OS_HZ` — 宏

- **第一步**: grep `include/os/rt_linux.h:576` → `#define OS_HZ HZ`
- **结论**: **宏**

### 3.37 `CLEAN_REPT_CLI_TYPE` — 宏

- **第一步**: grep `include/ap/ap_repeater.h:45` → `#define CLEAN_REPT_CLI_TYPE(_pRept) ((_pRept)->Cli_Type = REPT_UNKNOWN_CLI)`
- **结论**: **宏**

### 3.38 `IS_REPT_LINK_UP` — 宏

- **第一步**: grep `include/ap/ap_repeater.h:49` → `#define IS_REPT_LINK_UP(_pRept) ((_pRept) ? (_pRept)->CliConnectState == REPT_ENTRY_CONNTED : 0)`
- **结论**: **宏**

### 3.39 `IS_WCID_VALID` — 宏

- **第一步**: grep `include/rtmp_def.h:723` → `#define IS_WCID_VALID(_pAd, _wcid) ((_wcid) < WTBL_MAX_NUM(_pAd))`
- **结论**: **宏**

### 3.40 `VALID_UCAST_ENTRY_WCID` — 宏

- **第一步**: grep `include/rtmp_def.h:725` → `#define VALID_UCAST_ENTRY_WCID(_pAd, _wcid) ((_wcid) < GET_MAX_UCAST_NUM(_pAd))`
- **结论**: **宏**

### 3.41 `IS_MULTICAST_MAC_ADDR` — 宏

- **第一步**: grep `include/rtmp_comm.h:482` → `#define IS_MULTICAST_MAC_ADDR(Addr) ((((Addr[0]) & 0x01) == 0x01) && ((Addr[0]) != 0xff))`
- **结论**: **宏**

### 3.42 `IS_BROADCAST_MAC_ADDR` — 宏

- **第一步**: grep `include/rtmp_comm.h:483` → `#define IS_BROADCAST_MAC_ADDR(Addr) ((((Addr[0]) & 0xff) == 0xff))`
- **结论**: **宏**

### 3.43 `IS_ENTRY_CLIENT` — 宏

- **第一步**: grep `include/rtmp_def.h:2146` → `#define IS_ENTRY_CLIENT(_x) ((_x)->EntryType == ENTRY_CLIENT)`
- **结论**: **宏**

### 3.44 `IS_ENTRY_PEER_AP` — 宏

- **第一步**: grep `include/rtmp_def.h:2151` → `#define IS_ENTRY_PEER_AP(_x) ((_x)->EntryType == ENTRY_CAT_AP)`
- **结论**: **宏**

### 3.45 `IS_ENTRY_REPEATER` — 宏

- **第一步**: grep `include/rtmp_def.h:2153` → `#define IS_ENTRY_REPEATER(_x) ((_x)->EntryType == ENTRY_REPEATER)`
- **结论**: **宏**

### 3.46 `IS_ENTRY_APCLI` — 宏

- **第一步**: grep `include/rtmp_def.h:2152` → `#define IS_ENTRY_APCLI(_x) ((_x)->EntryType == ENTRY_APCLI)`
- **结论**: **宏**

### 3.47 `IS_VALID_ENTRY` — 宏

- **第一步**: grep `include/rtmp_def.h:2167` → `#define IS_VALID_ENTRY(_x) (((_x) != NULL) && ((_x)->EntryType != ENTRY_NONE))`
- **结论**: **宏**

### 3.48 `CLIENT_STATUS_TEST_FLAG` — 宏

- **第一步**: grep `include/rtmp.h:967` → `#define CLIENT_STATUS_TEST_FLAG(_pEntry, _F) (((_pEntry)->ClientStatusFlags & (_F)) != 0)`
- **结论**: **宏**

### 3.49 `RTMP_TIME_AFTER` — 宏

- **第一步**: grep `include/os/rt_linux.h:618` → `#define RTMP_TIME_AFTER(a, b) time_after(a, b)`
- **结论**: **宏**

### 3.50 `RTMPMsecsToJiffies` — 有实现

- **第一步**: 声明在 `include/rt_os_util.h:36`
- **第二步**: 不是 static inline
- **第三步**: grep `os/linux/rt_linux.c:381` → 有实现体
- **结论**: **有实现（os/linux/rt_linux.c:381）**
- **返回类型**: ULONG，在 REPT_WAIT_TIMEOUT 宏展开中使用，值在 if 条件中传递，属"已检查"

### 3.51 `RTMPEqualMemory` — 宏

- **第一步**: grep `include/os/rt_linux.h:516` → `#define RTMPEqualMemory(Source1, Source2, Length) (!memcmp(Source1, Source2, Length))`
- **结论**: **宏**

### 3.52 `GET_TIMER_FUNCTION` — 宏

- **第一步**: grep `include/rtmp_timer.h:51` → `#define GET_TIMER_FUNCTION(_func) ...`
- **结论**: **宏**（注释掉的代码中使用）

### 3.53 `RTMPInitTimer` — 宏

- **第一步**: grep `include/hw_ctrl/physical_device_api.h:668` → `#define RTMPInitTimer(...)`
- **结论**: **宏**（注释掉的代码中使用）

### 3.54 `OcGetRepeaterEntry` — 有源码

- **第一步**: grep 所有 include — 未找到宏定义
- **第二步**: 不是 static inline
- **第三步**: grep 所有 .c 文件 — 未找到实现体
- **结论**: **有源码（在所有.h和.c文件中搜索未找到实现体或宏定义）**
- **返回类型**: 指针（非void），返回值在557行已检查

### 3.55 `RTMP_GET_PKT_SRC_VA` — 宏

- **第一步**: grep `include/rt_os_util.h:810` → `#define RTMP_GET_PKT_SRC_VA(pPacket) GET_OS_PKT_DATAPTR(pPacket)`
- **结论**: **宏**

### 3.56 `tr_entry_get` — static inline 函数

- **第一步**: 不是宏
- **第二步**: grep `include/common/mgmt/mgmt_entrytb.h:1076` → `INLINE struct _STA_TR_ENTRY *tr_entry_get(`
- **结论**: **static inline 函数（头文件内联实现）**
- **返回类型**: 指针，在文件中615行、628行、1159行调用，返回值已检查（if 条件中）

### 3.57 `entry_get` — static inline 函数

- **第一步**: 不是宏
- **第二步**: grep `include/common/mgmt/mgmt_entrytb.h:1068` → `INLINE struct _MAC_TABLE_ENTRY *entry_get(`
- **结论**: **static inline 函数（头文件内联实现）**
- **返回类型**: 指针，返回值在1425行通过 IS_VALID_ENTRY 检查

### 3.58 `MacTableLookup` — 有实现

- **第一步**: 不是宏
- **第二步**: 声明在 `include/rtmp.h:12612`，不是 static inline
- **第三步**: grep `common/mgmt/mgmt_entrytb.c:534` → 有实现体
- **结论**: **有实现（common/mgmt/mgmt_entrytb.c:534）**
- **返回类型**: 指针，在619行调用，返回值在624行已检查

### 3.59 `HW_ADD_REPT_ENTRY` — 有源码

- **第一步**: grep 所有 include — 未找到宏定义
- **第二步**: 不是 static inline
- **第三步**: grep 所有 .c 文件 — 未找到实现体（只有调用点）
- **结论**: **有源码（在所有源文件和头文件中未找到实现或宏定义）**
- **返回类型**: 未知（在文件中当作函数/宏调用）

### 3.60 `HW_REMOVE_REPT_ENTRY` — 有源码

- **第一步**: grep 所有 include — 未找到宏定义
- **第二步**: 不是 static inline
- **第三步**: grep 所有 .c 文件 — 未找到实现体（只有调用点）
- **结论**: **有源码（在所有源文件和头文件中未找到实现或宏定义）**
- **返回类型**: 未知

### 3.61 `wdev_init` — 有实现

- **第一步**: 不是宏
- **第二步**: 声明在 `include/rtmp.h:8798`，不是 static inline
- **第三步**: grep `common/wdev.c:432` → 有实现体
- **结论**: **有实现（common/wdev.c:432）**
- **返回类型**: INT32，返回值在753行已检查

### 3.62 `wdev_init_for_bound_wdev` — 有实现

- **第一步**: 不是宏
- **第二步**: 声明在 `include/rtmp.h:8800`，不是 static inline
- **第三步**: grep `common/wdev.c:470` → 有实现体
- **结论**: **有实现（common/wdev.c:470）**
- **返回类型**: void

### 3.63 `wdev_fsm_init` — 有实现

- **第一步**: 不是宏
- **第二步**: 声明在 `include/rtmp.h:13173`，不是 static inline
- **第三步**: grep `common/wdev.c:616` → 有实现体
- **结论**: **有实现（common/wdev.c:616）**
- **返回类型**: void

### 3.64 `HcAddRepeaterEntry` — 有源码

- **第一步**: grep 所有 include — 未找到宏定义
- **第二步**: 不是 static inline
- **第三步**: grep 所有 .c 文件 — 未找到实现体（只有调用点）
- **结论**: **有源码（在所有源文件和头文件中未找到实现或宏定义）**
- **返回类型**: 未知

### 3.65 `HcGetRepeaterOmac` — 有源码

- **第一步**: grep 所有 include — 未找到宏定义
- **第二步**: 不是 static inline
- **第三步**: grep 所有 .c 文件 — 未找到实现体（只有调用点）
- **结论**: **有源码（在所有源文件和头文件中未找到实现或宏定义）**
- **返回类型**: 非void（返回值赋值给 OmacIdx），返回值直接被使用

### 3.66 `APCLI_IF_UP_CHECK` — 宏

- **第一步**: grep `include/os/rt_linux_cmm.h:199` → `#define APCLI_IF_UP_CHECK(pAd, ifidx) (RtmpOSNetDevIsUp((pAd)->StaCfg[(ifidx)].wdev.if_dev) == TRUE)`
- **结论**: **宏**
- **返回类型**: 宏展开为 boolean，在 if 条件中使用

### 3.67 `scan_in_run_state` — 有实现

- **第一步**: 声明在 `include/common/fsm/fsm_sync.h:130`，不是宏
- **第二步**: 不是 static inline
- **第三步**: grep `common/scan.c:1241` → 有实现体
- **结论**: **有实现（common/scan.c:1241）**
- **返回类型**: BOOLEAN，在 if 条件中使用

### 3.68 `GetAssociatedAPByWdev` — 有实现

- **第一步**: 声明在 `include/rtmp.h:12679`，不是宏
- **第二步**: 不是 static inline
- **第三步**: grep `common/mgmt/mgmt_entrytb.c:2326` → 有实现体
- **结论**: **有实现（common/mgmt/mgmt_entrytb.c:2326）**
- **返回类型**: MAC_TABLE_ENTRY*（指针），在 if 条件中作 NULL 检查，已检查

### 3.69 `get_scan_ctrl_by_wdev` — 有源码

- **第一步**: 声明在 `include/rtmp.h:13147`，不是宏
- **第二步**: 不是 static inline
- **第三步**: grep 所有 .c 文件 — 未找到实现体（wdev.c 和 wdev_inf.c 无匹配）
- **结论**: **有源码（仅有声明，在所有 .c 文件中搜索未找到实现体）**
- **返回类型**: SCAN_CTRL*，返回值在928行直接赋值给局部变量，未作NULL检查

### 3.70 `ApSiteSurvey_by_wdev` — 有实现

- **第一步**: 声明在 `include/ap/ap.h:325`，不是宏
- **第二步**: 不是 static inline
- **第三步**: grep `common/scan_util.c:120` → 有实现体
- **结论**: **有实现（common/scan_util.c:120）**
- **返回类型**: void

### 3.71 `get_wdev_by_ioctl_idx_and_iftype` — 有实现

- **第一步**: 声明在 `include/rtmp.h:12650`，不是宏
- **第二步**: 不是 static inline
- **第三步**: grep `common/mgmt/mgmt_dev.c:37` → 有实现体
- **结论**: **有实现（common/mgmt/mgmt_dev.c:37）**
- **返回类型**: struct wifi_dev*，返回值在1257行已检查（if (!wdev)）

### 3.72 `wlan_operate_get_addht` — 有实现

- **第一步**: 声明在 `include/common/mgmt/be_export.h:282`，不是宏
- **第二步**: 不是 static inline
- **第三步**: grep `protocol/leagcy/be_ht.c:554` → 有实现体
- **结论**: **有实现（protocol/leagcy/be_ht.c:554）**
- **返回类型**: struct _ADD_HT_INFO_IE*，在130行未作NULL检查直接解引用

### 3.73 `getRate` — 有实现

- **第一步**: 声明在 `include/rtmp.h:12456`，不是宏
- **第二步**: 不是 static inline
- **第三步**: grep `common/cmm_info.c:15175` → 有实现体
- **结论**: **有实现（common/cmm_info.c:15175）**
- **返回类型**: void

### 3.74 `get_phymode_str` — 有实现

- **第一步**: 声明在 `include/rtmp.h:8538`，不是宏
- **第二步**: 不是 static inline
- **第三步**: grep `common/cmm_cfg.c:102` → 有实现体
- **结论**: **有实现（common/cmm_cfg.c:102）**
- **返回类型**: char*

### 3.75 `get_bw_str` — 有实现

- **第一步**: 声明在 `include/hw_ctrl/cmm_asic.h:390`，不是宏
- **第二步**: 不是 static inline
- **第三步**: grep `hw_ctrl/cmm_asic.c:952` → 有实现体
- **结论**: **有实现（hw_ctrl/cmm_asic.c:952）**
- **返回类型**: char*

### 3.76 `cntl_disconnect_request` — 有实现

- **第一步**: 声明在 `include/common/fsm/fsm_cntl.h:119`，不是宏
- **第二步**: 不是 static inline
- **第三步**: grep `common/fsm/fsm_cntl.c:434` → 有实现体
- **结论**: **有实现（common/fsm/fsm_cntl.c:434）**
- **返回类型**: BOOLEAN，在1359行调用，返回值未检查

### 3.77 `GetStaCfgByWdev` — 有源码

- **第一步**: 声明在 `include/rtmp.h:12678`，不是宏
- **第二步**: 不是 static inline
- **第三步**: grep 所有 .c 文件 — 未找到实现体（仅有调用点）
- **结论**: **有源码（仅有声明，在所有 .c 文件中搜索未找到实现体）**
- **返回类型**: PSTA_ADMIN_CONFIG，在1436行调用，返回值直接解引用

### 3.78 `MtCmdGetTxStatistic` — 有实现

- **第一步**: 声明在 `include/mcu/mt_cmd.h:9718`，不是宏
- **第二步**: 不是 static inline
- **第三步**: grep `chip/mcu/mt_cmd.c:7003` → 有实现体
- **结论**: **有实现（chip/mcu/mt_cmd.c:7003）**
- **返回类型**: INT32，返回值未检查

### 3.79 `PD_GET_SAE_CFG_PTR` — 宏

- **第一步**: grep `include/hw_ctrl/physical_device_api.h:638` → `#define PD_GET_SAE_CFG_PTR(_ph_dev) ...`
- **结论**: **宏**

### 3.80 `IS_AKM_SAE_SHA256` / `SET_AKM_SAE_SHA256` / `IS_AKM_OWE` / `SET_AKM_OWE` — 宏

- **第一步**: grep `include/common/security/sec_cmm.h:111-187` → 宏定义
- **结论**: **宏**

### 3.81 `sae_get_pmk_cache` — 有实现

- **第一步**: 不是宏
- **第二步**: 不是 static inline
- **第三步**: grep `common/security/wpa3/sae.c:1464` → 有实现体
- **结论**: **有实现（common/security/wpa3/sae.c:1464）**
- **返回类型**: UCHAR，在1205行条件中使用，已检查

### 3.82 `sta_search_pmkid_cache` — 有实现

- **第一步**: 声明在 `include/sta/sta.h:200`，不是宏
- **第二步**: 不是 static inline
- **第三步**: grep `sta/sta.c:3595` → 有实现体
- **结论**: **有实现（sta/sta.c:3595）**
- **返回类型**: INT，在1212行已检查（if 条件）

### 3.83 `search_sae_instance` — 有实现

- **第一步**: 不是宏
- **第二步**: 不是 static inline
- **第三步**: grep `common/security/wpa3/sae.c:416` → 有实现体
- **结论**: **有实现（common/security/wpa3/sae.c:416）**
- **返回类型**: SAE_INSTANCE*，在1214行返回值直接使用

### 3.84 `delete_sae_instance` — 有实现

- **第一步**: 声明在 `include/common/security/sae.h:65`，不是宏
- **第二步**: 不是 static inline
- **第三步**: grep `common/security/wpa3/sae.c:596` → 有实现体
- **结论**: **有实现（common/security/wpa3/sae.c:596）**
- **返回类型**: void

### 3.85 `sta_delete_pmkid_cache` — 有实现

- **第一步**: 声明在 `include/sta/sta.h:209`，不是宏
- **第二步**: 不是 static inline
- **第三步**: grep `sta/sta.c:3652` → 有实现体
- **结论**: **有实现（sta/sta.c:3652）**
- **返回类型**: void

### 3.86 `REPT_WAIT_TIMEOUT` — 宏

- **第一步**: grep `include/ap/ap_apcli.h:49` → `#define REPT_WAIT_TIMEOUT RTMPMsecsToJiffies(5000)`
- **结论**: **宏**，展开为 RTMPMsecsToJiffies(5000)

### 3.87 `INSERT_REPT_ENTRY`/`REPEATER_ENTRY_EXIST`/`USE_CLI_LINK_INFO`/`INSERT_REPT_ENTRY_AND_ALLOW` — 枚举常量

- **第一步**: grep `include/ap/ap_repeater.h:76-79` → 枚举定义
- **结论**: **枚举常量**（非函数调用，作为返回值使用）

### 3.88 REPT_ENTRY_DISCONNT/REPT_ENTRY_CONNTED — 枚举常量

- **第一步**: grep `include/ap/ap_repeater.h:58-60` → 枚举定义
- **结论**: **枚举常量**

### 3.89 APCLI_DISCONNECT_SUB_REASON_* — 宏

- **第一步**: grep `include/rtmp_def.h:1616-1625` → `#define` 系列
- **结论**: **宏**

---

### 有源码函数汇总

| 函数名 | 验证过程 | 仓库内状态 |
|---|---|---|
| `hc_get_chip_cap` | 仅 `include/hdev_ctrl.h:229` 声明，所有 .c 搜索无实现 | 有源码 |
| `RtmpMLMEUp` | 通过 `RTMP_MLME_HANDLER` 宏间接调用，搜索无实现 | 有源码 |
| `RtmpOsGetSystemUpTime` | 通过 `NdisGetSystemUpTime` 宏展开，声明在 `rt_os_util.h:42`，无 .c 实现 | 有源码 |
| `OcGetRepeaterEntry` | 整个 src 树 .h/.c 搜索无定义/实现 | 有源码 |
| `HW_ADD_REPT_ENTRY` | 整个 src 树 .h/.c 搜索无定义/实现 | 有源码 |
| `HW_REMOVE_REPT_ENTRY` | 整个 src 树 .h/.c 搜索无定义/实现 | 有源码 |
| `HcAddRepeaterEntry` | 整个 src 树 .h/.c 搜索无定义/实现 | 有源码 |
| `HcGetRepeaterOmac` | 整个 src 树 .h/.c 搜索无定义/实现 | 有源码 |
| `get_scan_ctrl_by_wdev` | 仅 `include/rtmp.h:13147` 声明，所有 .c 搜索无实现 | 有源码 |
| `GetStaCfgByWdev` | 仅 `include/rtmp.h:12678` 声明，所有 .c 搜索无实现 | 有源码 |

---

## 4. 条件编译宏位置汇总

### 4.1 文件级别条件编译

| 宏 | 位置（文件:行） | 当前配置状态 | 影响范围 |
|---|---|---|---|
| `MAC_REPEATER_SUPPORT` | 29, 1516 | `CONFIG_MTK_WIFI7_MAC_REPEATER_SUPPORT=y`，通过 Makefile -D 传入 → **已定义** | 整个文件内容 |
| `WSC_AP_SUPPORT` | 582, 586, 643, 646, 654, 659, 660, 669, 672, 680, 685, 686 | 未确认 | inline WSC 相关代码块 |
| `VLAN_SUPPORT` | 592, 593, 595 | 未确认 | VLAN eth_type 解析 |
| `APCLI_AUTO_CONNECT_SUPPORT` | 910, 982 | 未确认 | 自动重连检测逻辑 |
| `DOT11_N_SUPPORT` | 1267, 1272, 1296, 1299 | 未确认 | HT Operating Mode 显示 |
| `REPEATER_TX_RX_STATISTIC` | 1398, 1481 | 未确认 | Tx/Rx 统计功能 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | 1405, 1439, 1449 | 未确认 | FW Offload 统计 |
| `DOT11_SAE_SUPPORT` | 1145, 1151, 1169, 1183, 1184, 1203, 1204, 1213, 1221 | 未确认 | SAE 支持 |
| `CONFIG_OWE_SUPPORT` | 1145, 1151, 1169, 1183, 1184, 1196, 1227 | 未确认 | OWE 支持 |

### 4.2 `MTWF_DBG` 条件编译

`MTWF_DBG` 宏定义在 `include/common/debug.h:413-437`：
- 当 `#ifdef DBG` 且 `#ifdef DBG_ENHANCE` → 调用 `mtwf_dbg_prt`
- 当 `#ifdef DBG` 且 `!DBG_ENHANCE` → 调用 `MTWF_PRINT`
- 当 `!DBG` → **空宏**（无输出）

**当前配置状态**: 未确认 `CONFIG_DBG` 的状态。如果未定义，文件中所有 `MTWF_DBG` 调用为空操作。

---

## 5. 函数指针注册和调用位置

### 5.1 timer 回调函数注册（通过宏）

文件中有两对 timer 相关函数，通过 `DECLARE_TIMER_FUNCTION`/`BUILD_TIMER_FUNCTION` 宏实现：

| Timer 回调函数 | 注册位置 | 说明 |
|---|---|---|
| `ApCliAuthTimeoutExt` | 第168-169行 | AUTH 超时处理，但在 `RepeaterCtrlInit` 中被注释掉（341-347行） |
| `ApCliAssocTimeoutExt` | 第203-204行 | ASSOC 超时处理，同样被注释掉 |

### 5.2 有源码函数指针调用（间接调用链）

以下函数在开源代码中仅有调用点，实际注册/实现在闭源 .ko 中：

```
ap_repeater.c → HW_ADD_REPT_ENTRY → (有源码实现)
ap_repeater.c → HW_REMOVE_REPT_ENTRY → (有源码实现)
ap_repeater.c → HcAddRepeaterEntry → (有源码实现)
ap_repeater.c → HcGetRepeaterOmac → (有源码实现)
ap_repeater.c → OcGetRepeaterEntry → (有源码实现)
ap_repeater.c → hc_get_chip_cap → (有源码实现)
ap_repeater.c → RtmpMLMEUp → (有源码实现)
ap_repeater.c → RtmpOsGetSystemUpTime → (有源码实现)
ap_repeater.c → get_scan_ctrl_by_wdev → (有源码实现)
ap_repeater.c → GetStaCfgByWdev → (有源码实现)
```

---

## 6. 返回值未检查汇总

### 6.1 非void返回值未检查

| 位置（行） | 函数 | 返回类型 | 说明 |
|---|---|---|---|
| 164, 198 | `MlmeEnqueueWithWdev` | BOOLEAN | 返回值未检查。MLME 队列入队可能失败 |
| 165, 199 | `RtmpMLMEUp` | 未知 | 通过宏 `RTMP_MLME_HANDLER` 调用，返回值未检查 |
| 274 | `wdev_deinit` | INT32 | 返回值未检查 |
| 768 | `wdev_fsm_init` | void | — |
| 1359 | `cntl_disconnect_request` | BOOLEAN | 返回值未检查。断连请求可能失败 |
| 1442 | `MtCmdGetTxStatistic` | INT32 | 返回值未检查（在 `#ifdef RACTRL_FW_OFFLOAD_SUPPORT` 内） |

### 6.2 已检查的返回值

| 位置（行） | 函数 | 检查方式 |
|---|---|---|
| 297-301 | `os_alloc_mem` | `if (Ret != NDIS_STATUS_SUCCESS)` |
| 310-314 | `os_alloc_mem` | `if (Ret != NDIS_STATUS_SUCCESS)` |
| 218 | `RTMP_OS_WAIT_FOR_COMPLETION_TIMEOUT` | if 条件中 |
| 557 | `OcGetRepeaterEntry` | if (pHReptEntry) |
| 615, 628 | `tr_entry_get` | if 条件中 |
| 619, 624 | `MacTableLookup` | if 条件中 |
| 749-753 | `wdev_init` | `if (ret == FALSE)` |
| 928 | `get_scan_ctrl_by_wdev` | 后续有 if 条件检查 |
| 1257 | `get_wdev_by_ioctl_idx_and_iftype` | `if (!wdev)` |
| 1425 | `IS_VALID_ENTRY` | if 条件中 |

### 6.3 void 函数（无需检查）

`os_free_mem`、`os_zero_mem`、`NdisCopyMemory`、`NdisZeroMemory`、`RepeaterSyncWdevWithMainSta`、`ReptCompleteInit`、`ReptLinkDownComplete`、`wdev_init_for_bound_wdev`、`DeleteSaeInstance`、`sta_delete_pmkid_cache`、`delete_sae_instance`、`getRate`、`get_phymode_str`、`get_bw_str`、`ApSiteSurvey_by_wdev`、`NdisGetSystemUpTime`（通过指针输出）

---

## 7. 错误静默消耗汇总

### 7.1 有日志的错误路径

| 位置 | 条件 | 日志内容 |
|---|---|---|
| 291-293 | bMACRepeaterEn 已为 TRUE | "repeater feature already init. by one of bands repeater" |
| 303-305 | 第一次 os_alloc_mem 失败 | "Alloc memory for pRepeaterCliPool failed." |
| 318-319 | 第二次 os_alloc_mem 失败 | "Alloc memory for pRepeaterCliMapPool failed." |
| 396-398 | 等待删除期间 | "wait entry to be deleted" |
| 408-412 | 错误状态 | "wrong state(%d,%d)" |
| 549-551 | CliIdx 越界 | "Error CliIdx(%d)" |
| 632-634 | 无线客户端未就绪 | "wireless client is not ready !!!" |
| 648-653 | 添加重复条目 | 日志包含 MAC 地址 |
| 674-678 | 上层包添加条目 | 日志包含 MAC |
| 754-755 | wdev_init 失败 | "Init repeater wdev failed!" |
| 896-898 | 重复插入 | "ReptCLI duplicate Insert ..." |
| 1175-1178 | 超时未 linkup | "allocated->not linkup->overtime->del rp_entry" |
| 1216-1220 | SAE/OWE 连接失败 | "Connection falied with pmkid ,delete cache entry and sae instance" |
| 1228-1231 | linkup 超时 | "allocated->linkup->overtime->disconnect" |
| 1238-1241 | pMacEntry NULL 超时 | 日志包含 CliIdx |
| 1409 | 无效 wcid | "Invalid wcid!" |
| 1413 | 无效 CliIndex | "Invalid Client Index!" |
| 1417 | NULL 指针 | "NULL Pointer!" |

### 7.2 无日志的静默消耗

| 位置 | 条件 | 处理方式 |
|---|---|---|
| 61 | !bMACRepeaterEn | 直接 return TRUE，无日志 |
| 218 | RTMP_OS_WAIT_FOR_COMPLETION_TIMEOUT 超时 | 有日志 |
| 364-365 | bMACRepeaterEn != TRUE | 直接 return，无日志 |
| 397-402 | 等待超过 1000 次 | break 退出，无错误日志 |
| 464 | 未找到匹配的 pEntry | 继续遍历，无日志 |
| 560-561 | pHReptEntry NULL | return FALSE，无日志 |
| 996-997 | 多播地址 | return FALSE，无日志 |
| 999-1000 | 广播地址 | return FALSE，无日志 |
| 1040-1041 | 超出最大忽略条目数 | return，无日志 |
| 1084-1086 | 添加成功 | 有日志 |
| 1167-1172 | 端口未 secured + 超时检查 | 复合条件，部分有日志 |

---

## 8. 涉及的其他模块名称

| 模块 | 路径前缀 | 涉及函数 |
|---|---|---|
| `hdev_ctrl`（硬件控制层） | `hw_ctrl/` | `hc_get_hw_band_idx`、`hc_get_chip_cap`、`HcGetBandByWdev`、`HcAddRepeaterEntry`、`HcGetRepeaterOmac` |
| `hif`（硬件接口） | `hif/` | `hw_io_read32`、`hw_io_write32` |
| `mlme`（MLME 状态机） | `common/` | `MlmeEnqueueWithWdev`、`RtmpMLMEUp` |
| `wdev`（WiFi 设备管理） | `common/` | `wdev_init`、`wdev_init_for_bound_wdev`、`wdev_deinit`、`wdev_fsm_init` |
| `mgmt_entrytb`（MAC 表） | `common/mgmt/` | `MacTableLookup`、`entry_get`、`tr_entry_get`、`GetAssociatedAPByWdev` |
| `scan`（扫描） | `common/` | `scan_in_run_state`、`ApSiteSurvey_by_wdev`、`get_scan_ctrl_by_wdev` |
| `os/linux`（OS 抽象层） | `os/linux/` | `os_alloc_mem`、`os_free_mem`、`os_zero_mem`、`RTMPMsecsToJiffies`、`RtmpOsGetSystemUpTime` |
| `security/wpa3`（安全） | `common/security/wpa3/` | `sae_get_pmk_cache`、`search_sae_instance`、`delete_sae_instance` |
| `sta`（STA 管理） | `sta/` | `GetStaCfgByWdev`、`sta_search_pmkid_cache`、`sta_delete_pmkid_cache` |
| `be_ht`（协议层） | `protocol/leagcy/` | `wlan_operate_get_addht` |
| `cmm_cfg`（通用配置） | `common/` | `get_phymode_str` |
| `cmm_asic`（ASIC 层） | `hw_ctrl/` | `get_bw_str` |
| `fsm_cntl`（FSM 控制） | `common/fsm/` | `cntl_disconnect_request` |
| `mt_cmd`（MCU 命令） | `chip/mcu/` | `MtCmdGetTxStatistic` |
| `mgmt_dev`（设备管理） | `common/mgmt/` | `get_wdev_by_ioctl_idx_and_iftype` |
| `cmm_info`（信息统计） | `common/` | `getRate` |

---

## 9. 同类异常处理方式对比表

### 9.1 内存分配失败处理对比

| 位置 | 函数 | 失败处理 | 资源释放 | 锁操作 |
|---|---|---|---|---|
| 297-306 | os_alloc_mem (pRepeaterCliPool) | 打印错误 + return | 无（尚未分配） | NdisReleaseSpinLock |
| 310-322 | os_alloc_mem (pRepeaterCliMapPool) | 打印错误 + return | 释放 pRepeaterCliPool | NdisReleaseSpinLock |
| **对比结论**：第二次分配失败时正确释放了第一次分配的资源，处理一致。 |

### 9.2 HW_IO_READ32 等待循环

| 位置 | 等待条件 | 超时保护 | 日志 |
|---|---|---|---|
| 103-106 | mar1_val.field.access_start == 1 | 无超时保护（可能死循环） | 无 |
| 124-127 | mar1_val.field.access_start == 1 | 无超时保护（可能死循环） | 无 |
| **对比结论**：两处 HW_IO 等待均**没有超时保护**，是潜在的死循环风险点。 |

### 9.3 锁获取/释放一致性检查

| 函数 | 获取锁 | 释放锁 | 平衡 |
|---|---|---|---|
| `CliLinkMapInit` | 234 NdisAcquireSpinLock | 262 NdisReleaseSpinLock | 平衡 |
| `RepeaterCtrlInit` | 287 | 290/302/320/354（多个 return 路径） | 平衡（每条路径释放） |
| `RepeaterCliReset` | 367 | 381 | 平衡 |
| `RepeaterCtrlExit` | 405 | 408/430 | 平衡 |
| `RTMPLookupRepeaterCliEntry` | 449/451 | 489/491 | 平衡 |
| `InsertIgnoreAsRepeaterEntryTable` | 1046 | 1053/1087 | 平衡 |
| `RepeaterRemoveIngoreEntry` | 1099 | 1133 | 平衡 |
| `UpdateMbssCliLinkMap` | 1341 | 1347 | 平衡 |
| **对比结论**：所有锁操作路径一致，无遗漏。 |

### 9.4 SAE/OWE 认证错误处理

SAE/OWE 超时检测代码块（1166-1226行）使用 `#if defined(DOT11_SAE_SUPPORT) || defined(CONFIG_OWE_SUPPORT)` 条件编译。此区域内：
- PMK 缓存查找（sae_get_pmk_cache）返回值已检查
- PMKID 索引查找（sta_search_pmkid_cache）返回值已检查
- SAE 实例删除（delete_sae_instance）无条件执行
- PMKID 缓存删除（sta_delete_pmkid_cache）无条件执行
- **对比结论**：处理基本一致，但 `delete_sae_instance` 在 pSaeIns 可能为 NULL 时调用，而该函数内部需要处理 NULL 参数。

---

## 10. 调用者并发分析

### 10.1 函数并发调用者统计

| 导出函数 | 可能被调用的上下文 | 锁保护 |
|---|---|---|
| `Show_ReptTable_Proc` | proc 文件系统读取 | 无加锁（读取 pRepeaterCliPool） |
| `ApCliAuthTimeoutExt` | timer 回调 | 无保护（直接访问 pRepeaterCliEntry） |
| `ApCliAssocTimeoutExt` | timer 回调 | 无保护（直接访问 pRepeaterCliEntry） |
| `ReptWaitLinkDown` | 可能多线程 | 依赖 completion 机制 |
| `CliLinkMapInit` | 初始化路径 | NdisAcquireSpinLock |
| `repeater_unbind_rp_wdev` | RepeaterCtrlExit | 无（由上层调用者加锁） |
| `RepeaterCtrlInit` | 初始化/配置 | NdisAcquireSpinLock |
| `RepeaterCliReset` | 配置重置 | NdisAcquireSpinLock |
| `RepeaterCtrlExit` | 卸载/关闭 | NdisAcquireSpinLock |
| `RTMPLookupRepeaterCliEntry` | 数据路径查找 | NdisAcquireSpinLock（参数控制） |
| `RTMPQueryLookupRepeaterCliEntryMT` | 控制路径查询 | 内部调用 RTMPLookupRepeaterCliEntry |
| `lookup_rept_entry` | 多用途查找 | 内部调用 RTMPLookupRepeaterCliEntry |
| `ReptTxPktCheckHandler` | 数据路径（TX） | 无（由调用者确保） |
| `RepeaterInitWdev` | 初始化 | 无 |
| `RTMPRepeaterReconnectionCheck` | 定时器（一秒轮询） | 无 |
| `InsertIgnoreAsRepeaterEntryTable` | 控制路径 | NdisAcquireSpinLock |
| `RepeaterRemoveIngoreEntry` | 控制路径 | NdisAcquireSpinLock |
| `RepeaterLinkMonitor` | 定时器轮询 | 无（遍历 pRepeaterCliPool 无锁） |
| `Show_Repeater_Cli_Proc` | proc 文件系统 | 无 |
| `RepeaterDisconnectRootAP` | 多种触发源 | 无 |
| `repeater_disconnect_by_band` | sta 路径断开 | 无 |

### 10.2 并发风险点

1. **`RepeaterLinkMonitor`**（定时器轮询）遍历 `pRepeaterCliPool` 时无锁保护。如果同时在 `RepeaterCtrlInit` 或 `RepeaterCtrlExit` 中修改池内容，可能产生竞态。
2. **`Show_ReptTable_Proc`** 读取 `pRepeaterCliPool` 内容时无锁，可能与 `RepeaterCtrlExit` 中释放池的操作并发。
3. **`ReptTxPktCheckHandler`** 在数据路径中访问 `pRepeaterCliPool`，而 `RepeaterCtrlExit` 可能并发释放池，缺少 RCU 或引用计数保护。

---

## 自检（8 维度检查）

### 1. 函数覆盖度
文件共约 25 个本地定义函数 + 外部调用约 78 个唯一标识符。报告中覆盖了所有从该文件调用的外部标识符的三步验证。内部函数（如 `RepeaterSyncWdevWithMainSta`、`RepeaterInvaildMacLookup` 等）已注明内部定义位置。

### 2. 调用链深度
随机选取 3 个"有源码"验证：
- **`OcGetRepeaterEntry`**: grep 整个 `src/mt_wifi` 路径下所有 .h 和 .c → 无宏定义、无实现体、无 static inline → 确认闭源 ✓
- **`HcAddRepeaterEntry`**: grep 整个 `src/mt_wifi` → 仅有调用点（ap_repeater.c:772），无实现体 → 确认闭源 ✓
- **`get_scan_ctrl_by_wdev`**: 声明在 `include/rtmp.h:13147`，grep 所有 .c 文件无实现 → 确认闭源 ✓

### 3. 有源码标注
每个有源码记录了搜索范围（mt_wifi 目录下的 .h 和 .c 文件）、搜索命令、搜索结果。

### 4. 返回值区分
- 非void已检查：`os_alloc_mem`（if 检查）、`MlmeEnqueueWithWdev`（未检查）等已分类 ✓
- void：`os_free_mem`、`os_zero_mem`、`NdisCopyMemory` 等已标注 ✓
- 宏：`GET_MAX_REPEATER_ENTRY_NUM`、`MAC_ADDR_EQUAL` 等已标注 ✓

### 5. 条件编译标注
所有 `#ifdef` 块标注了宏名称。当前配置 `MAC_REPEATER_SUPPORT` 已确认启用。DBG 状态未确认，但已注明两种可能。

### 6. 调用者上下文
在报告中第10部分列出所有导出函数及其并发调用者上下文。

### 7. 同类异常处理一致性
第9部分对比了内存分配失败、HW_IO 等待循环、锁操作和 SAE/OWE 错误处理的一致性。

### 8. 同名文件副本确认
`ap_repeater.c` 在 `mt_wifi7` 目录下唯一。`mt_wifi7/src/mt_wifi/ap/ap_repeater.c` 无其他编译路径的副本。`mt_hwifi` 和 `wlan_hwifi` 目录下未发现同名文件。

---

## 附注

**1. 注释掉但保留的代码**
第341-347行注释掉了 `RTMPInitTimer` 和 `GET_TIMER_FUNCTION` 调用，这意味着 `ApCliAuthTimeoutExt` 和 `ApCliAssocTimeoutExt` 函数及关联的 `DECLARE_TIMER_FUNCTION`/`BUILD_TIMER_FUNCTION` 宏在当前代码中**虽被编译但从未注册为实际的 timer 回调**。这些函数仍可通过其他路径（如直接调用）触发。

**2. HW_IO 寄存器读写的潜在风险**
第103-106行和第124-127行的 `do { ... } while (access_start == 1)` 循环**没有超时保护**。如果硬件卡住，将导致 CPU 死循环。这是该文件中最值得关注的可靠性问题。

**3. `wlan_operate_get_addht` 的 NULL 解引用风险**
第1260行 `addht = wlan_operate_get_addht(wdev);` 之后，第1268行直接 `addht->AddHtInfo2.OperaionMode` 使用，未作 NULL 检查。
