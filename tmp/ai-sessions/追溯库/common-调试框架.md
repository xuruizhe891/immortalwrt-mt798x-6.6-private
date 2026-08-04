# common-调试框架 — 四个文件的角色与协作

> 四个文件：`dbg_ctrl.c`（968行）+ `dbg_txcmd.c`（417行）+ `dbg_txcmd_framework.c`（205行）+ `dump.c`（340行）  
> 路径：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/`  
> 头文件：`dbg_txcmd/include/dbg_txcmd_framework.h`（117行） / `dbg_txcmd/include/dbg_txcmd_export.h`（26行）

---

## 一、文件职责概览

| 文件 | 行数 | 核心角色 | 编译守卫 |
|---|---|---|---|
| `dump.c` | 340 | 内存 Hex Dump 工具集 | `#ifdef DBG`（部分函数） |
| `dbg_ctrl.c` | 968 | 调试控制中心：FW 日志数据通路 + 主机 DBG 打印框架 | `FW_LOG_DUMP` / `DBG` |
| `dbg_txcmd_framework.c` | 205 | TXCMD 调试框架核心：feature 注册/分发/MCU 通信 | 无条件编译 |
| `dbg_txcmd.c` | 417 | TXCMD SU（Single User）Feature 实现 | 无条件编译 |

---

## 二、分层架构

```
用户态 (iwpriv)
     │
     ▼
┌──────────────────────────────────────────────┐
│   dbg_txcmd_framework.c  — 框架核心           │
│   · feature 注册/搜索/分发                     │
│   · dbg_ut_wmcu_send() → MCU 命令通道          │
├──────────────────────────────────────────────┤
│   dbg_txcmd.c  — txcmdsu feature              │
│   · 手动发包 / 配置 / 状态查询 / TXCTRL 读取    │
├──────────────────────────────────────────────┤
│   dbg_ctrl.c  — 调试控制中心                   │
│   · FW_LOG_DUMP: 固件日志(文件/UDP)路径         │
│   · DBG: mtwf_dbg_prt() 格式化打印框架          │
├──────────────────────────────────────────────┤
│   dump.c  — 基础 hex dump 工具                 │
│   · hex_dump / hex_dump32 / hex_dump_always    │
└──────────────────────────────────────────────┘
     │
     ▼
MCU (N9 协处理器) / 内核日志 / 网络 / 文件系统
```

---

## 三、`dump.c` — 基础 Hex Dump 工具集

**路径**：`common/dump.c`

无条件编译，但大部分函数内部包 `#ifdef DBG`。

### 导出函数

| 函数 | 可见性 | 功能 |
|---|---|---|
| `hex_dump(str, buf, len)` | 仅在 DBG 下生效 | 字节级 dump，默认 `DBG_LVL_INFO` |
| `hex_dump_with_lvl(str, buf, len, lvl)` | DBG 下生效 | 带级别过滤，每行16字节 |
| `hex_dump_with_cat_and_lvl(...)` | DBG 下生效 | 增加 category + sub-category 过滤 |
| `hex_dump_always(str, buf, len)` | 无条件 | 总是打印，不受 DBG 控制 |
| `hex_dump32(str, addr32, len)` | 无条件 | 双字(4B)对齐 dump，处理非对齐起始地址，支持 1~15 字节的尾部 |

### 输出格式

- 字节系列（`hex_dump*`）：每行 `0x0000 : xx xx xx xx xx xx xx xx  xx xx xx xx xx xx xx xx`
- 双字系列（`hex_dump32`）：每行 `(addr) xxxxxxxx xxxxxxxx xxxxxxxx xxxxxxxx`

### 调用方式

最终通过 `MTWF_DBG_NP(DBG_CAT_CFG, CATCFG_DBGLOG, lvl, ...)` 宏输出到内核日志，不受 `mtwf_dbg_prt` 前缀格式控制。

---

## 四、`dbg_ctrl.c` — 调试控制中心

**路径**：`common/dbg_ctrl.c`

代码由两层编译守卫分割为两个独立的子系统。

### 4.1 `FW_LOG_DUMP` 区域（行 21–682）

固件日志的完整接收→缓存→输出数据通路。

#### 配置接口（iwpriv 可调用）

| 函数 | 用途 |
|---|---|
| `set_fw_log_dest_dir()` | 设置二进制日志落盘路径（默认追加 `fw_log.bin`） |
| `set_binary_log()` | 按模块索引设置二进制日志级别位掩码 |
| `set_fwlog_serverip()` | 设置 UDP 日志服务器 IP |
| `set_fwlog_servermac()` | 设置 UDP 日志服务器 MAC |

#### 数据通路的三种输出方式

```
FW 固件事件 / 日志数据
         │
         ▼
  dbg_log_wrapper()  ← 主入口（ICS / Trigger Frame 分派）
         │
         ├──→ FW_LOG_2_HOST_CTRL_2_HOST_STORAGE
         │       RTEnqueueInternalCmd() → 工作线程
         │         ├── fw_log_alloc_memory()   —— 分配 128KB 环形缓存
         │         ├── fw_log_write_memory()   —— 写入环形缓存
         │         └── fw_log_open_close_file() + fw_log_write_file() —— 刷入文件
         │
         └──→ FW_LOG_2_HOST_CTRL_2_HOST_ETHNET
                 fw_log_to_ethernet() —— 构造 802.3 + IP + UDP 帧
                    源端口 54321 → 目标端口 55688
                    通过内核协议栈 netif_receive_skb 发送
```

#### Host 日志注入

| 函数 | 用途 |
|---|---|
| `host_log_to_parser()` | 将 Host 侧文本日志加 FW_BIN_LOG_HDR_T 头后经 UDP 发出 |
| `host_dbg_prt()` | 类似 `printk` 的变参函数，内部调用 `host_log_to_parser()` |
| `host_dbg_hexdump()` | Host 侧 hex dump 后调用 `host_dbg_prt()` 输出 |

### 4.2 `DBG` 区域（行 684–967）

#### 调试等级与分类

```c
// 6 个级别
dbg_lvl_msg[] = { "OFF", "ERROR", "WARN", "NOTICE", "INFO", "DEBUG" };

// 28 个分类（含预留）
dbg_cat_msg[] = { "MISC", "INIT", "HW", "FW", "HIF", "FPGA", "TEST",
                   "RA", "AP", "CLIENT", "TX", "RX", "CFG", "MLME",
                   "PROTO", "SEC", "PS", "POWER", "COEX", "P2P", "TOKEN",
                   "CMW", "BF", "CFG80211", "MLO", ... };
```

#### `mtwf_dbg_prt()` — 核心打印函数

输出格式（可通过 `mtwf_dbg_option()` 开关控制）：

```
<chipID>@<Level>.<Category>,<interface>,<func>() <line>: <message>
// 示例：7915@ERROR.CFG,ra0,MacTableInsertEntry() 920: XXXX
```

可选控制项：
- `mtwf_dbg_prtCatLvl` — 打印类别.级别（默认开）
- `mtwf_dbg_prtIntfName` — 打印接口名（默认开）
- `mtwf_dbg_prtThreadId` — 打印线程名（默认关）
- `mtwf_dbg_prtFuncLine` — 打印函数名+行号（默认开）

最终按级别分发到对应的 `MTWF_PRINT_DBG_LVL_*` 宏输出。

#### Profile 持久化配置

`get_dbg_setting_by_profile()` 从 `L1_PROFILE_PATH` 读取 `INDEX0_debug_level` 和 `INDEX0_debug_option`，用于启动时加载。

---

## 五、`dbg_txcmd_framework.c` — TXCMD 调试框架核心

**路径**：`common/dbg_txcmd/dbg_txcmd_framework.c`

### 核心数据结构

```c
struct dbg_txcmd_framework {          // 每个 adapter 一个实例
    struct _DL_LIST dbg_txcmd_head;   // feature 链表头
    BOOLEAN dbg_txcmd_framework_state;
    struct _RTMP_ADAPTER *ad;
    struct dbg_txcmd_notify_event notify_table[DBG_TXCMD_NOTIFY_EVENT_MAX];
};

struct dbg_txcmd_feature_entry {      // 每个 feature 一个实例
    struct _DL_LIST list;
    CHAR feature_name[32];
    UINT dbg_txcmd_cnt;               // 函数表条目数
    dbg_txcmd_fun *dbg_txcmd_table;   // 函数指针数组
};

typedef INT (*dbg_txcmd_fun)(struct _RTMP_ADAPTER *ad,
                              struct wifi_dev *wdev, RTMP_STRING *arg);

// MCU 请求描述
struct dbg_wmcu_request {
    UINT32 feature_id;
    UINT32 type;
    UINT32 len;
    UINT32 resp_len;
    UCHAR *payload;
    UCHAR *resp;
    void (*resp_handle)(struct cmd_msg *msg, char *data, UINT16 len);
};
```

### 用户态入口

```
iwpriv ra0 set dbg_txcmd=<feature_name>-<test_id>-<arg...>
                         │              │          │
                         ▼              ▼          ▼
                   dbg_txcmd_feature_search() 传入 cur (剩余参数)
```

### 调用流程

```
iwpriv → dbg_txcmd_feature_search()
    │
    ├─ 若首次调用 → dbg_txcmd_framework_init()
    │      ├─ 分配 struct dbg_txcmd_framework
    │      └─ txcmdsu_dbg_init() 注册 feature
    │
    ├─ strsep 解析 "feature-test_id-args"
    ├─ 遍历 dbg_txcmd_head 链表匹配 feature_name
    │      └─ entry->dbg_txcmd_table[test_id - 1](ad, wdev, cur)
    │
    └─ 返回结果
```

### MCU 命令通信 — `dbg_ut_wmcu_send()`

构建 `CMD_DBG_TXCMD_CTRL_EXT_T` 命令帧：

```
CMD_DBG_TXCMD_CTRL_EXT_T
├── ucCmdVer / u2CmdLen    ← 命令头
├── u4FeatureIdx           ← Feature ID
├── u4Type                 ← 测试用例类型
├── u4Lth                  ← payload 长度
└── u1cBuffer[0]           ← payload（灵活数组）
```

发送路径：
1. `AndesAllocCmdMsg()` 分配 MCU 消息
2. 设置命令属性：目标 HOST2N9，EXT_CID=EXT_CMD_ID_DBG_TXCMD
3. 设置预期响应大小 + 回写缓冲区
4. `AndesAppendCmdMsg()` + `chip_cmd_tx()` 发送到 N9 协处理器

响应回调 `dbg_txcmd_ut_wmcu_resp()` 负责将 MCU 返回数据复制到请求者提供的 resp 缓冲区。

---

## 六、`dbg_txcmd.c` — TXCMD SU Feature 实现

**路径**：`common/dbg_txcmd/dbg_txcmd.c`

### Feature 注册

```c
static struct dbg_txcmd_feature_entry txcmdsu_dbg = {
    .feature_name = "txcmdsu",
    .dbg_txcmd_cnt = 4,
    .dbg_txcmd_table = txcmdsu_table,  // 函数表
};
```

### 四个测试用例

| test_id | 函数 | iwpriv 调用格式 | 功能 |
|---|---|---|---|
| 1 | `txcmdsu_dbg_manual_mode_tx` | `dbg_txcmd=txcmdsu-1-Type-TxMode-BW-RATE-Nss-GI-HeLTF-ECC-STBC` | 手动模式发包，构造 SUCMD 发往 MCU |
| 2 | `txcmdsu_dbg_configure` | `dbg_txcmd=txcmdsu-2-Type-ValType-Val` | 配置 SU 参数（保护/速率/时长/Trigger） |
| 3 | `txcmdsu_dbg_state_get` | `dbg_txcmd=txcmdsu-3` | 读取 TX/RX/SPL/OMI/ACQ 状态统计 |
| 4 | `txcmdsu_dbg_txctrl_get` | `dbg_txcmd=txcmdsu-4-Type-addr` | 读取 TXCTRL 详细配置（TXDATA/Protect/Trigger/Global PFM） |

### 状态 Dump 输出内容

`txcmdsu_dbg_state_dump()` 通过 `DBG_TXCMD_LOG` 打印的信息包括：

- **TXCMD 配置**：SPL 使能、各 WMM 的 TXCMD mode
- **TX CTRL 状态**：FreeQ/TxQ/TxDoneQ 长度、ACQ 各队列深度（4 WMM × 4）、ALTX/TF/TWT 队列
- **TX 统计**：MU/SU/NonHE TX-Data、MU/SU Trigger、HE Sounding、SW Pkt
- **TX 错误统计**：同上分类的出错计数
- **RX 统计**：RX-DATA/TX-DATA/TX-TRIG/SPL Report 计数
- **SPL 统计**：TX/RX/TWT DL/UL/IO/NonEmpty 模式计数
- **OMI 信息**：BW、NSS、UL MU Disable

---

## 七、文件间协作关系图

```
┌──────────────────────────────────────────────────────────────────┐
│                       用户态 (iwpriv)                              │
│  iwpriv ra0 set dbg_txcmd=txcmdsu-1-...                          │
│  iwpriv ra0 set fw_log_dest_dir=...                              │
│  iwpriv ra0 set fw_log_serverip=...                              │
└────────┬──────────────────────────┬───────────────────────────────┘
         │                          │
         ▼                          ▼
┌─────────────────┐    ┌──────────────────────────────┐
│ dbg_txcmd_      │    │ dbg_ctrl.c (FW_LOG_DUMP 区域)  │
│ framework.c     │    │  set_fw_log_dest_dir()         │
│  feature_search │    │  set_binary_log()              │
│  → 遍历 feature │    │  set_fwlog_serverip/mac()      │
│     链表分发     │    └──────────┬───────────────────┘
└────────┬────────┘               │
         │                        │
         ▼                        ▼
┌─────────────────┐    ┌──────────────────────────────┐
│ dbg_txcmd.c     │    │ dbg_log_wrapper()             │
│  txcmdsu 实现    │    │  ← 接收 FW 事件/日志数据包     │
│  dbg_ut_wmcu_   │    │    (ICS / Trigger Frame)      │
│  send() 发 MCU  │    │    │                          │
└────────┬────────┘    │    ├→ fw_log_* 写入文件        │
         │             │    └→ fw_log_to_ethernet()    │
         ▼             │        (UDP 输出)              │
┌─────────────────┐    │                               │
│ MCU N9 协处理器  │    │ dbg_ctrl.c (DBG 区域)         │
│  处理命令并返回   │    │  mtwf_dbg_prt() ← 各模块调用   │
└─────────────────┘    │  host_dbg_prt() → UDP 输出     │
                       └──────────────────────────────┘
                               ▲
                               │
                        ┌──────┴──────┐
                        │  dump.c     │
                        │ hex_dump*() │
                        └─────────────┘
```

---

## 八、关键设计要点

1. **编译时配置分级**：
   - `dump.c` 部分函数无需 DBG 宏，适合紧急排查
   - `dbg_ctrl.c` 的 FW log 通路依赖 `FW_LOG_DUMP`
   - `dbg_ctrl.c` 的 `mtwf_dbg_prt` 框架依赖 `DBG` + `DBG_ENHANCE`
   - `dbg_txcmd_framework.c` / `dbg_txcmd.c` 无条件编译

2. **FW 日志的两种输出模式**：可通过 `wmcpu_log_type` 位掩码独立使能文件落盘和 UDP 网络发送，两者可同时生效。

3. **环形缓存机制**：`fw_alloc_memory()` 分配 128KB 缓存，`fw_write_memory()` 写入时如果超出则回绕（`round++`），最终刷文件时先写新数据再写旧数据。

4. **TXCMD 框架的可扩展性**：通过 `dbg_txcmd_feature_register()` 注册新 feature（如 `txcmdsu`），每个 feature 可注册任意数量的测试用例函数。框架处理参数解析和 MCU 通信，feature 只需实现业务逻辑。

5. **MTWF_DBG 与 DBG_TXCMD_LOG 两条打印通路**：`MTWF_DBG` 走 `mtwf_dbg_prt()` 框架（带前缀格式），`DBG_TXCMD_LOG` 走独立的 `printk` 格式，前缀 `[DBG_TXCMD][MODNAME]: func@msg`。

6. **Host 日志注入**：`host_dbg_prt()` / `host_dbg_hexdump()` 可将 Host 侧文本日志经以太网帧发送到远端，与 FW 日志使用相同的 UDP 通道（端口 54321→55688）。
