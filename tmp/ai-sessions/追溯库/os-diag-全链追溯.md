# diag.c 全链追溯报告

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/diag.c`  
**行数**: 1837 (被 `#ifdef WIFI_DIAG` / `#endif` 包裹，整体条件编译)  
**兄弟副本**: `mt_hwifi/.../os/linux/diag.c` — 内容完全一致  
**编译注册**: `rules.mk` L6 — `$(LINUX_OS_PATH)/diag.o`

---

## 一、条件编译全景 (所有分支)

| 条件宏 | 位置 | 作用 |
|---|---|---|
| `#ifdef WIFI_DIAG` | L14, L1835 | 整个文件内容开关，未定义时编译结果为空的翻译单元 |
| `#if KERNEL_VERSION(3,10,0) <= LINUX_VERSION_CODE` | L28 | PDE_DATA API 适配 (linux ≥ 3.10) |
| `#else` | L31 | PDE->data 旧 API (linux < 3.10) |
| `#ifdef RACTRL_FW_OFFLOAD_SUPPORT` | L316, L559, L604 | FW 速率自适应卸载分支，从 FW 获取 TX 统计 |
| `#ifdef KTHREAD_SUPPORT` | L958, L1000 | 内核线程 PID 获取方式分支 |

### WIFI_DIAG 定义传播链

```
编译命令行 / Kernel config
  └─> -DWIFI_DIAG  (CFLAGS)
       ├─ rt_config.h:412  → #include "os/diag.h"      // 声明全部 diag_* API
       ├─ rtmp_def.h:887   → 额外 deauth reason code 定义
       ├─ rtmp_def.h:1185  → WIFI_DAIG_STATE_MACHINE (51)
       ├─ rtmp.h:7546      → void *pDiagCtrl 嵌入 RTMP_ADAPTER
       ├─ rtmp_cmd.h:148   → 私有 IOCTL 命令
       ├─ rt_os.h:122      → RTPRIV_IOCTL_GET_PROCESS_INFO
       ├─ oid.h:2323-2324  → 诊断 OID
       └─ 多处 .c 文件       → 调用 diag_* API 的调用点
```

---

## 二、文件内函数表 (1837 行全扫描)

| 行号 | 函数 | 性质 | 说明 |
|---|---|---|---|
| 79 | `diag_common_deauth_code_trans` | 文件内部辅助 | reason code → DIAG 错误码映射 |
| 112 | `diag_get_frame_info` | 文件内部辅助 | 解析 802.11 帧头，识别 Mgmt/Cntl 帧类型和 STA MAC |
| 224 | `diag_frame_cache` | 文件内部核心 | 帧信息封装为 `_DIAG_LOG_ENTRY`，写入环形缓冲区 |
| 291 | `diag_statistic_proc_show` | proc 文件 show | `/proc/ctcwifi/Stat{2G,5G}` — 显示 TX/RX/FAIL 统计 |
| 340 | `diag_statistic_proc_open` | proc 文件 open | `single_open` 封装 |
| 345 | `diag_duration_proc_show` | proc 文件 show | `/proc/ctcwifi/diag_duration_{2G,5G}` — 显示采样时长 |
| 358 | `diag_duration_proc_open` | proc 文件 open | |
| 363 | `diag_duration_proc_write` | proc 文件 write | 写入时长 (60-300s) |
| 396 | `diag_enable_proc_show` | proc 文件 show | `/proc/ctcwifi/diag_enable_{2G,5G}` — 显示启停状态 |
| 409 | `diag_enable_proc_open` | proc 文件 open | |
| 414 | `diag_enable_proc_write` | proc 文件 write | 0=停,1=启; 分配/释放环形缓冲区, 设置 HW 滤波 |
| 519 | `diag_ch_occ_proc_show` | proc 文件 show | `/proc/ctcwifi/channel_occupancy_{2G,5G}` — 信道占用率 |
| 549 | `diag_ch_occ_proc_open` | proc 文件 open | |
| 554 | `diag_sta_proc_show` | proc 文件 show | `/proc/ctcwifi/stats_{2G,5G}` — 每个 STA 的 SNR/RSSI/TX成功率 |
| 632 | `diag_sta_proc_open` | proc 文件 open | |
| 637-677 | `xxx_proc_fops` | static const | 5 组 `file_operations` 结构体 |
| 679 | `diag_create_directory` | 文件内部辅助 | 通过 VFS API 创建目录 |
| 698 | `diag_var_dir_mk` | 文件内部辅助 | 创建 `/var/ctcwifi/` 下的状态文件 |
| 718 | `diag_proc_dir_mk` | 文件内部辅助 | 创建 `/proc/ctcwifi/`, 写入 `mt_wifi_diag` 状态文件 |
| 787 | `diag_proc_dir_rm` | 文件内部辅助 | 移除 `/proc/ctcwifi/` 及相关文件 |
| 855 | `diag_proc_entry_init` | 文件内部辅助 | 注册 5 个 proc 文件条目 |
| 873 | `diag_proc_entry_deinit` | 文件内部辅助 | 注销 proc 文件条目 |
| 881 | `diag_ctrl_alloc` | **外部导出 API** | 分配 `_DIAG_CTRL`，挂到 `pAd->pDiagCtrl` |
| 895 | `diag_entry_free` | 文件内部辅助 | 释放环形缓冲区内存 |
| 918 | `diag_ctrl_free` | **外部导出 API** | 释放 `_DIAG_CTRL` |
| 927 | `diag_add_pid` | **外部导出 API** | 记录内核线程 PID/name |
| 972 | `diag_del_pid` | **外部导出 API** | 删除内核线程记录 |
| 1019 | `diag_get_process_info` | **外部导出 API** | 拷贝线程信息到用户态 (IOCTL) |
| 1053 | `diag_conn_error` | **外部导出 API** | 关联错误 → 环形缓冲区 |
| 1111 | `diag_conn_error_write` | **外部导出 API** | 关联错误缓冲区 → 文件持久化 |
| 1244 | `diag_log_file_write` | **外部导出 API** | 诊断日志缓冲区 → 文件持久化 |
| 1451 | `diag_miniport_mm_request` | **外部导出 API** | TX Mgmt 帧入口 → `diag_frame_cache` |
| 1521 | `diag_dev_rx_mgmt_frm` | **外部导出 API** | RX Mgmt 帧入口 → `diag_frame_cache` |
| 1611 | `diag_dev_rx_cntl_frm` | **外部导出 API** | RX Cntl 帧入口 → `diag_frame_cache` |
| 1690 | `diag_bcn_tx` | **外部导出 API** | TX Beacon 帧入口 → `diag_frame_cache` |
| 1727 | `diag_ap_mlme_one_sec_proc` | **外部导出 API** | 每秒定时器: 更新 busy_time, MLME 触发文件写入 |
| 1754 | `diag_proc_init` | **外部导出 API** | 初始化 `_DIAG_CTRL` 字段+锁+目录+proc |
| 1798 | `diag_proc_exit` | **外部导出 API** | 反初始化 |

---

## 三、调用链 (按功能域)

### 3.1 初始化/销毁链

```
pci_main_dev.c (probe)
  └─ diag_ctrl_alloc(pAd)                    # L881, 分配 pDiagCtrl

rtmp_init_inf.c / ap_mlme.c (interface init)
  └─ diag_proc_init(pAd)                     # L1754
       ├─ hc_get_hw_band_idx(pAd)            # 宏 → hdev_ctrl.h:180
       ├─ NdisAllocateSpinLock()              # 宏 → rt_linux_cmm.h:105 → OS_NdisAllocateSpinLock
       ├─ diag_var_dir_mk()                   # L698 → diag_create_directory() + RtmpOSFileOpen()
       ├─ diag_proc_dir_mk()                  # L718 → proc_mkdir + RtmpOSFileOpen/Write
       └─ diag_proc_entry_init()              # L855 → proc_create_data

rt_linux.c (task create)
  └─ diag_add_pid(pTask)                     # L927

pci_main_dev.c / mt_data.c (remove)
  ├─ diag_entry_free(pAd)                    # L895
  ├─ diag_proc_exit(pAd)                     # L1798
  └─ diag_ctrl_free(pAd)                     # L918

rt_linux.c (task delete)
  └─ diag_del_pid(pTask)                     # L972
```

### 3.2 数据流入口链 (HW/TX/RX → diag_frame_cache)

```
=== TX 管理帧 (Mgmt) ===
ap_mlme.c / ap_data.c
  └─ diag_miniport_mm_request(pAd, pData, Length)   # L1451
       ├─ hc_get_hw_band_idx(pAd)
       ├─ MacTableLookup(pAd, addr)
       ├─ WMODE_CAP_5G / WMODE_CAP_2G            # 宏 → rtmp_def.h
       └─ diag_frame_cache(&diag_info, pCtrl)     # L224

=== TX Beacon ===
bcn.c
  └─ diag_bcn_tx(pAd, pMbss, pBeaconFrame, FrameLen)  # L1690
       └─ diag_frame_cache(&diag_info, pCtrl)

=== RX 管理帧 ===
ap_mlme.c / mgmt_entrytb.c
  └─ diag_dev_rx_mgmt_frm(pAd, pRxBlk)           # L1521
       └─ diag_frame_cache(&diag_info, pCtrl)

=== RX 控制帧 ===
mt_fmac.c / cmm_asic_mt_fw.c
  └─ diag_dev_rx_cntl_frm(pAd, pRxBlk)           # L1611
       └─ diag_frame_cache(&diag_info, pCtrl)
```

### 3.3 diag_frame_cache 内部流程

```
diag_frame_cache(info, pCtrl)  # L224
  ├─ NdisGetSystemUpTime(&now)                   # 宏 → RtmpOsGetSystemUpTime
  ├─ DIAG_IN_TIME(now, pCtrl)                    # 宏 → 时间窗口检查
  ├─ diag_get_frame_info()                       # L112, 解析 802.11 FC
  ├─ os_alloc_mem(NULL, &entry, sizeof(log_entry))  # → rt_linux.c 或 mt_os_util.h
  ├─ ktime_get_real_ts64 / rtc_ktime_to_tm       # Linux 内核 API
  ├─ OS_SEM_LOCK → memcpy → OS_SEM_UNLOCK        # 环形缓冲区写入
  └─ os_free_mem(entry)
```

### 3.4 持久化链 (环形缓冲区 → 文件)

```
=== 关联错误写入 ===
diag_conn_error()  # L1053 → 写入 assoc_error_entry 环形缓冲区
  └─ [MlmeEnqueue WIFI_DAIG_STATE_MACHINE]
       └─ ap_mlme_one_sec_proc → diag_conn_error_write(pAd)  # L1111
            ├─ RtmpOSFileOpen / RtmpOSFileSeek
            ├─ OS_SEM_LOCK → NdisCopyMemory → OS_SEM_UNLOCK
            ├─ RtmpOSFileWrite
            └─ RtmpOSFileClose

=== 诊断日志写入 ===
diag_frame_cache()  # → 写入 diag_log_entry 环形缓冲区
  └─ [MlmeEnqueue WIFI_DAIG_STATE_MACHINE]
       └─ ap_mlme_one_sec_proc → diag_log_file_write(pAd)   # L1244
            ├─ RtmpOSFileOpen / RtmpOSFileSeek
            ├─ OS_SEM_LOCK → NdisCopyMemory → OS_SEM_UNLOCK
            ├─ snprintf 格式化时间/SSID/帧类型/MAC/HexDump
            ├─ RtmpOSFileWrite (1MB 循环覆盖)
            └─ RtmpOSFileClose
```

### 3.5 每秒定时器链

```
ap_mlme.c (mlme_one_sec_proc)
  └─ diag_ap_mlme_one_sec_proc(pAd)            # L1727
       ├─ RTMP_TEST_FLAG(SCAN_IN_PROGRESS)     # 宏 → rtmp.h:937
       ├─ pAd->WlanCounters.CcaNavTxTime       # 读取 CCA 时间
       └─ MlmeEnqueue(WIFI_DAIG_STATE_MACHINE) # 触发文件写入
```

### 3.6 proc 文件系统读取链

```
read /proc/ctcwifi/Stat{2G,5G}
  └─ diag_statistic_proc_show                  # L291
       ├─ hc_get_chip_cap(pAd->hdev_ctrl)      # → hdev_ctrl.h 声明, 实现可能在闭源
       ├─ hc_get_hw_band_idx(pAd)              # 宏
       ├─ [RACTRL_FW_OFFLOAD] MtCmdGetTxStatistic  # → FW 命令
       ├─ pAd->WlanCounters.*                  # 内核统计
       └─ seq_printf

read /proc/ctcwifi/channel_occupancy_{2G,5G}
  └─ diag_ch_occ_proc_show                    # L519
       ├─ HcGetRadioChannel(pAd)               # → hdev_ctrl.h 声明, 实现可能在闭源
       └─ pCtrl->busy_time 计算占用率

read /proc/ctcwifi/stats_{2G,5G}
  └─ diag_sta_proc_show                       # L554
       ├─ hc_get_chip_cap(pAd->hdev_ctrl)
       ├─ WTBL_MAX_NUM / entry_get
       ├─ HcGetBandByWdev(&wdev)
       ├─ HW_GET_STA_SNR(pAd, wcid, u1Snr)     # 有源码, MAC 硬件读取
       ├─ RTMPAvgRssi(pAd, &pEntry->RssiSample) # → mlme.c:6586, 开源
       └─ [RACTRL_FW_OFFLOAD] MtCmdGetTxStatistic
```

### 3.7 IOCTL 链

```
sta_ioctl.c / ap_ioctl.c
  └─ diag_get_process_info(pAd, wrq)              # L1019
       ├─ copy_to_user(wrq->u.data.pointer, ...)   # Linux 内核 API
```

---

## 四、外部依赖边界分类 (开源 vs 有源码)

### 4.1 宏/内联 — 开源, 在 include/ 头文件中有完整定义

| 符号 | 定义位置 | 替换为 |
|---|---|---|
| `hc_get_hw_band_idx(pAd)` | `hdev_ctrl.h:180` | `((RTMP_ADAPTER *)_pAd)->band_idx` |
| `hc_get_chip_cap(hdev_ctrl)` | `hdev_ctrl.h:229` | **仅声明, 实现待定** |
| `HcGetRadioChannel(pAd)` | `hdev_ctrl.h:187` | **仅声明, 实现待定** |
| `HcGetBandByWdev(wdev)` | `hdev_ctrl.h:118` | **仅声明, 实现待定** |
| `HW_RX_FILTER_CTRL(pAd, act)` | `hw_ctrl.h:1019` | 实现在 `hw_ctrl_cmd.c:1475` — **有源码** |
| `HW_GET_STA_SNR(pAd, wcid, snr)` | 待查 | 可能是直接寄存器读 |
| `MTWF_DBG` | `dbg_ctrl.c` | 开源调试基础设施 |
| `WMODE_CAP_5G / WMODE_CAP_2G` | `rtmp_def.h:307-309` | 内联位检查 |
| `IS_VALID_ENTRY` | `rtmp_def.h:2167` | 指针+EntryType 检查 |
| `IS_ENTRY_CLIENT` | `rtmp_def.h:2146` | EntryType 比较 |
| `IS_WCID_VALID` | `rtmp_def.h:723` | wcid < WTBL_MAX_NUM |
| `RTMPEqualMemory` | `rt_linux.h:516` | `!memcmp` |
| `RTMP_TEST_FLAG` | `rtmp.h:937` | `((_M)->Flags & (_F)) != 0` |
| `NdisGetSystemUpTime` | `rt_drv.h:236` | `RtmpOsGetSystemUpTime` 实现在 `rt_linux.c` |
| `NdisCopyMemory` | `rt_linux.h:511` | `memcpy` |
| `OS_SEM_LOCK / OS_SEM_UNLOCK` | `rt_linux.h:381-384` | `spin_lock_bh / spin_unlock_bh` |
| `NdisAllocateSpinLock` | `rt_linux_cmm.h:105` | `spin_lock_init` |
| `DIAG_IN_TIME` | `diag.c:36` | `RTMP_TIME_BEFORE` 宏 |

### 4.2 开源函数 — 在同一源码树中有 .c 实现

| 符号 | 文件 | 行号 |
|---|---|---|
| `os_alloc_mem` | `include/common/mt_os_util.h:22` (声明), `os/linux/rt_linux.c:388` (实现) |
| `os_free_mem` | `include/common/mt_os_util.h:28` (声明), `os/linux/rt_linux.c:3129` (实现) |
| `RtmpOSFileOpen` | `rt_linux.c:847` |
| `RtmpOSFileClose` | `rt_linux.c:872` |
| `RtmpOSFileSeek` | `rt_linux.c:879` |
| `RtmpOSFileRead` | `rt_linux.c:885` |
| `RtmpOSFileWrite` | `rt_linux.c:908` |
| `RtmpOSFSInfoChange` | `rt_linux.c:2905` |
| `RtmpOsGetSystemUpTime` | `rt_linux.c` |
| `RTMPAvgRssi` | `mlme.c:6586` |
| `RTMPGetKeyParameter` | `cmm_profile.c:79` |
| `MlmeEnqueue` | `mlme.c:5143` |
| `MacTableLookup` | `mgmt_entrytb.c:534` |
| `entry_get` | `mgmt_entrytb.c:4190` (INLINE → 展开为数组偏移) |
| `HW_RX_FILTER_CTRL` | `hw_ctrl_cmd.c:1475` |
| `MtCmdGetTxStatistic` | `chip/mcu/cmd/mt_cmd.c` 或 FW 命令封装 |

### 4.3 有源码 (可能的二进制 blob / 未释出源码)

| 符号 | 状态 | 原因 |
|---|---|---|
| `hc_get_chip_cap(hdev_ctrl)` | **仅声明**, 未见 `hdev_ctrl.c` 在源码树中 | 可能位于预编译 `.o` |
| `HcGetRadioChannel(pAd)` | **仅声明**, 无 `hdev_ctrl.c` | 同上 |
| `HcGetBandByWdev(wdev)` | **仅声明**, 无 `hdev_ctrl.c` | 同上 |
| `HW_GET_STA_SNR(pAd, wcid, u1Snr)` | 宏定义可能内联硬件读 | 可能需验证 |
| `MTWF_DBG` 底层函数族 (如 `dbg_ctrl.c` 中某些符号) | 开源但有闭源回调 | `g_int_callback` 风格 |
| `NdisAllocateSpinLock` / `NdisFreeSpinLock` | OS 层封装 | 但调用的 `OS_NdisAllocateSpinLock` 实现在 `rt_linux.c` 中 — 确认开源 |
| `kern_path_create` / `vfs_mkdir` / `done_path_create` / `proc_mkdir` / `proc_create_data` / `remove_proc_entry` | **Linux 内核标准 API** | 非 MTK 有源码 |
| `seq_printf` / `seq_read` / `seq_lseek` / `single_open` / `single_release` | **Linux 内核标准 API** | 非 MTK 有源码 |
| `copy_from_user` / `copy_to_user` | **Linux 内核标准 API** | 非 MTK 有源码 |
| `ktime_get_real_ts64` / `rtc_ktime_to_tm` | **Linux 内核标准 API** | 非 MTK 有源码 |
| `simple_strtol` | `rt_drv.h:586` → `RtmpOsSimpleStrtol` | 宏包装, 开源 |

### 4.4 Linux 内核标准 API (无依赖性约束)

`seq_file`, `proc_fs`, `vfs`, `memset`/`memcpy`, `spinlock`, `snprintf`, `sched`, `file_operations`, `inode`/`dentry`, `current->pid`

---

## 五、关键数据结构

### `struct _DIAG_CTRL` (diag.h:96-119)

```
pAd 绑定: pCtrl->pAd = PRTMP_ADAPTER
diag_band: DIAG_BAND_2G(0) / DIAG_BAND_5G(1)
diag_duration: 60-300 秒
diag_enable: 0/1 启停
diag_log_entry[200]: _DIAG_LOG_ENTRY 环形缓冲区
assoc_error_entry[100]: DIAG_ASSOC_ERROR_ENTRY 环形缓冲区
diag_log_lock / assoc_error_lock: spinlock
process_info: 内核线程 PID/name 追踪
```

### `struct _DIAG_LOG_ENTRY` (diag.h:67-77)
`rtc_time`, `isTX`, `ssid[33]`, `band`, `frame_type[32]`, `sta_addr[6]`, `data[2048]`, `data_len`

### `struct DIAG_ASSOC_ERROR_ENTRY` (diag.h:88-94)
`rtc_time`, `StaAddr[6]`, `Ssid[32]`, `errCode`, `reason`

### `struct _DIAG_FRAME_INFO` (diag.h:79-86)
`isTX`, `*ssid`, `ssid_len`, `band`, `*pData`, `dataLen`

---

## 六、环形缓冲区模型

```
DIAG_LOG 缓冲区: DIAG_LOG_BUFF_SIZE = 200
  ┌─────────────────────────────────────────────┐
  │ [0] [1] ... [read_idx] ... [write_idx] ...  │
  └─────────────────────────────────────────────┘
  diag_frame_cache:    write_idx 写入, 满时丢弃
  diag_log_file_write: read_idx 读出, 写入文件 (1MB 循环覆盖)
  每 50 条/秒限速 (DIAG_WRITE_FILE_PER_SECCOND)
  由 MlmeEnqueue(WIFI_DAIG_STATE_MACHINE) 触发

ASSOC_ERROR 缓冲区: DIAG_ASSOC_ERROR_BUFF_SIZE = 100
  同理, 由 diag_conn_error 写入, diag_conn_error_write 读出
```

---

## 七、汇总表

| 维度 | 值 |
|---|---|
| **总行数** | 1837 |
| **条件编译分支数** | 4 (WIFI_DIAG, KERNEL_VERSION, RACTRL_FW_OFFLOAD, KTHREAD_SUPPORT) |
| **开源函数** (本文件内) | 20 个带 `diag_` 前缀的函数 |
| **外部调用点** (其他文件调用 diag.c 函数) | ≥ 8 个文件 (pci_main_dev, mt_data, rt_linux, sta_ioctl, ap_mlme, ap_data, bcn, mgmt_entrytb) |
| **内部辅助函数** | 9 个 static |
| **外部导出 API** | 11 个非 static 函数 |
| **有源码函数** | ~3 个 (hc_get_chip_cap, HcGetRadioChannel, HcGetBandByWdev — 仅在 hdev_ctrl.h 声明) |
| **开源边界函数** | ~18 个 (rt_linux.c, mlme.c, mgmt_entrytb.c, hw_ctrl_cmd.c, cmm_profile.c 中) |
| **Linux 内核 API** | ~20 个 (seq_file, proc_fs, vfs, spinlock, time, mm) |
| **文件 proc 路径** | `/proc/ctcwifi/` 下 5 个文件 × 2 bands |
| **文件 var 路径** | `/var/ctcwifi/` 下 2 个文件 × 2 bands |
| **缓冲区大小** | log=200 entries, assoc_err=100 entries |

---

## 八、有源码聚焦

主要的 **4 个闭源高风险点** (函数在 `.h` 声明但 `.c` 实现不在当前源码树中):

```
1. hc_get_chip_cap(void *hdev_ctrl)        → hdev_ctrl.h:229 声明, 返回 _RTMP_CHIP_CAP*
   ├─ 调用于: diag_statistic_proc_show (L310), diag_sta_proc_show (L584)
   └─ 调用路径: pAd->hdev_ctrl → 需要通过 hdev_ctrl 指针访问 chip_cap

2. HcGetRadioChannel(struct _RTMP_ADAPTER *pAd)  → hdev_ctrl.h:187 声明
   ├─ 调用于: diag_ch_occ_proc_show (L535)
   └─ 返回当前射频信道号

3. HcGetBandByWdev(struct wifi_dev *wdev)  → hdev_ctrl.h:118 声明
   ├─ 调用于: diag_sta_proc_show (L586)
   └─ 返回 dbdc_idx

4. HW_GET_STA_SNR(pAd, wcid, u1Snr)       → 宏, 内联硬件寄存器读
   ├─ 调用于: diag_sta_proc_show (L599)
   └─ 直接读取 MAC 层 SNR 寄存器
```

这些函数极大概率位于 MTK 预编译的 `hdev_ctrl.o` 或类似二进制 blob 中, 构成 MTK SDK 闭源层的核心硬件抽象 (`hdev_ctrl` = hardware device control, 是 MT798x 硬件控制的核心层)。

**有源码传递性**: 调用链中任何触达 `hc_get_chip_cap()` 的路径, 都无法在开源侧完整静态分析。但 diag.c 仅通过返回值 (`fgRateAdaptFWOffload` 布尔值, 信道号, dbdc_idx) 使用这些函数, 逻辑上可以 stubbed/模拟。

---

## 九、数据流全链摘要图

```
┌─────────────────────────────────────────────────────────────────┐
│  HW/Driver RX/TX Path                                           │
│  ap_mlme.c / ap_data.c / bcn.c / mgmt_entrytb.c / mt_fmac.c    │
│    │                                                             │
│    ▼ (Mgmt/Cntl/Beacon frame + metadata)                        │
│  diag_miniport_mm_request / diag_dev_rx_mgmt_frm /              │
│  diag_dev_rx_cntl_frm / diag_bcn_tx                             │
│    │                                                             │
│    ▼                                                             │
│  diag_frame_cache  ◄── diag_get_frame_info (802.11 解析)        │
│    │                                                             │
│    ├──→ _DIAG_LOG_ENTRY 环形缓冲区 (200 slots)                  │
│    │      │                                                      │
│    │      ▼ [每秒定时器 MlmeEnqueue 触发]                        │
│    │   diag_log_file_write  →  /var/ctcwifi/diag_log_{2G,5G}    │
│    │       (1MB 循环覆盖, 50条/期限速)                           │
│    │                                                             │
│    └──→ /proc/ctcwifi/ 下的可读统计                             │
│         diag_statistic_proc_show → TX/RX/FAIL 计数              │
│         diag_ch_occ_proc_show   → 信道占用率 (busy_time)        │
│         diag_sta_proc_show      → 每个 STA 的 SNR/RSSI/TX成功率 │
│                                                                    │
│  diag_conn_error()  ◄── ap_mlme / ap_sec / fsm_auth ...         │
│    │                                                             │
│    └──→ DIAG_ASSOC_ERROR_ENTRY 环形缓冲区 (100 slots)            │
│           │                                                      │
│           ▼ [每秒定时器 MlmeEnqueue 触发]                        │
│         diag_conn_error_write → /var/ctcwifi/association_errors  │
│                                                                    │
│  用户控制路径:                                                   │
│    echo 60  > /proc/ctcwifi/diag_duration_{2G,5G}  ← 设置时长   │
│    echo 1   > /proc/ctcwifi/diag_enable_{2G,5G}    ← 启用诊断   │
│    echo 0   > /proc/ctcwifi/diag_enable_{2G,5G}    ← 停用诊断   │
│    cat      /proc/ctcwifi/Stat{2G,5G}              ← 查看统计   │
│    cat      /proc/ctcwifi/channel_occupancy_{2G,5G}← 查看占用   │
│    cat      /proc/ctcwifi/stats_{2G,5G}            ← 查看 STA   │
└─────────────────────────────────────────────────────────────────┘
```
