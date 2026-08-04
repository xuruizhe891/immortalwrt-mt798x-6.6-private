# DVT 四文件追溯：框架结构 + 模块合并分析

> 追溯日期：2026-07-11  
> 文件清单：
> 1. `package/mtk/drivers/mt_wifi7/src/mt_wifi/dvt/mdvt.c`（442行）
> 2. `package/mtk/drivers/mt_wifi7/src/mt_wifi/dvt/mucop_dvt.c`（368行）
> 3. `package/mtk/drivers/mt_wifi7/src/mt_wifi/dvt/sdo_admctrl_dvt.c`（850行）
> 4. `package/mtk/drivers/mt_wifi7/src/mt_wifi/dvt/sdo_admctrl_dvt_setting.c`（432行）

---

## 1. 总体架构

这四个文件都位于 mt_wifi 驱动的 `dvt/` 目录下，但它们**并不都属于同一个 DVT 框架**。实际存在**两套并列的 DVT 机制**：

| 机制 | 宏开关 | 入口命令 | 适用文件 |
|---|---|---|---|
| **MDVT**（模块级 DVT） | `WIFI_MODULE_DVT` | `iwpriv ra0 set mdvt=...` | `mdvt.c` |
| **framework_dvt**（统一 DVT 框架） | `WIFI_UNIFIED_COMMAND` | `iwpriv ra0 set dvt=...` | `mucop_dvt.c` + `framework_dvt.c/.h` |
| **adm_dvt**（独立 admission control DVT） | `WIFI_UNIFIED_COMMAND` | `iwpriv ra0 set adm_dvt=...` | `sdo_admctrl_dvt.c` + `sdo_admctrl_dvt_setting.c` |

其中 mucop_dvt 是 **framework_dvt 的标准 feature**，而 sdo_admctrl_dvt 虽然也依赖 `WIFI_UNIFIED_COMMAND` 和 framework_dvt 的部分工具函数（伪 STA 创建等），但**使用自己独立的命令入口和生命周期管理**，不注册为 framework_dvt 的 feature。

---

## 2. framework_dvt 核心框架（基准框架）

**头文件**：`dvt/include/framework_dvt.h`（117行，见下方 2.1 节）  
**实现**：`dvt/framework_dvt.c`（800行，见下方 2.2 节）

### 2.1 核心数据结构

```c
// framework_dvt.h 核心类型

// 框架控制块，挂载在 ad->dvt_ctrl
struct dvt_framework {
    struct _DL_LIST dvt_head;              // feature 链表头
    BOOLEAN dvt_framework_state;
    struct _RTMP_ADAPTER *ad;
    struct dvt_notify_event notify_table[DVT_NOTIFY_EVENT_MAX];
};

// 每个 feature 的注册条目
struct dvt_feature_entry {
    struct _DL_LIST list;
    CHAR feature_name[32];    // "mucop" 等
    UINT dvt_cnt;             // 测试函数数量
    dvt_fun *dvt_table;       // 函数指针数组
};

// 测试函数签名
typedef INT (*dvt_fun)(struct _RTMP_ADAPTER *ad,
                       struct wifi_dev *wdev,
                       RTMP_STRING *arg);

// 伪 STA（模拟客户端）
struct dvt_seudo_sta {
    struct wifi_dev *wdev;
    UINT32 cap_flag;
    USHORT phy_mode;
    UCHAR addr[MAC_ADDR_LEN];
    struct _MAC_TABLE_ENTRY *mac_entry;
};

// WMCU 请求（发往 N9 MCU 的 DVT 命令）
struct dvt_wmcu_request {
    UINT32 feature_id;        // 如 ENUM_SYSDVT_MURU
    UINT32 type;              // feature 内子类型
    UINT32 len;
    UINT32 resp_len;
    UCHAR *payload;
    UCHAR *resp;
    void (*resp_handle)(...);
};
```

### 2.2 框架提供的公共服务

| 函数 | 功能 |
|---|---|
| `dvt_feature_register()` | 将 feature 注册到框架链表 |
| `dvt_feature_unregister()` | 从链表移除 feature |
| `dvt_feature_search()` | 解析 `dvt=<feature>-<test_id>-<args>` 字符串，派发到对应 feature 的测试函数 |
| `dvt_ut_wmcu_send()` | 通过 Andes MCU 命令通道向 N9 发送 DVT 请求（`EXT_CMD_ID_SYSDVT_TEST`） |
| `dvt_txcmd_wmcu_send()` | 通过 TXCMD 通道向 N9 发送 DVT 请求（`EXT_CMD_ID_DBG_TXCMD`） |
| `dvt_ut_seudo_sta_connect()` | 创建伪 STA：分配 MAC entry，配置 HT/VHT/HE/EHT 能力，执行关联动作 |
| `dvt_ut_seudo_sta_disconnect()` | 断开伪 STA |
| `dvt_ut_seudo_sta_template_get()` | 填充伪 STA 模板（默认 MAC 00:0C:43:15:13:14） |
| `dvt_ut_seudo_sta_security_set()` | 设置伪 STA 的安全密钥 |
| `dvt_ut_notify_wait()` | 等待 DVT 通知事件（超时 100s） |
| `dvt_ut_notify_wait_threshold()` | 带吞吐量阈值的等待通知 |

### 2.3 已注册的 framework_dvt feature

从 `framework_dvt.c` 的 `dvt_framework_init()` 可见当前注册了 5 个 feature：

```c
static INT dvt_framework_init(struct _RTMP_ADAPTER *ad)
{
    // ...
    wrap_dvt_init(dvt_ctrl);
    apps_dvt_init(dvt_ctrl);
    lp_dvt_init(dvt_ctrl);
    txcmdsu_dvt_init(dvt_ctrl);
    mucop_dvt_init(dvt_ctrl);
}
```

各 feature 文件位置：

| Feature | 文件 | 用途 |
|---|---|---|
| `wrap` | `dvt/wrap_dvt.c` | Wrapper DVT |
| `apps` | `dvt/apps_dvt.c` | Applications DVT |
| `lp` | `dvt/lp_dvt.c` | Low-power DVT |
| `txcmdsu` | `dvt/txcmdsu_dvt.c` | TX command SU DVT |
| `mucop` | `dvt/mucop_dvt.c` | **本追溯涉及** |

---

## 3. 文件逐项追溯

### 3.1 `mdvt.c` — 模块级 DVT（独立于 framework_dvt）

**编译开关**：`#ifdef WIFI_MODULE_DVT`  
**命令入口**：`iwpriv ra0 set mdvt=<module>-<value>-<capId>`  
**控制数据结构**：`MDVT_CTRL_T`（仅含 `init` 和 `enable` 两个 BOOLEAN），保存在 `ad->mdvt`

**核心机制**：

**a. 命令旁路表（Bypass Table）**：
```c
const MDVT_BYPASS_CMD_T arMdvtBypassCmdTable[] = {
    {EXT_CID, EXT_CMD_ID_MDVT},
    {MT_TARGET_ADDRESS_LEN_REQ, 0},
    {MT_FW_START_REQ, 0},
    {CMD_ID_NIC_POWER_CTRL, 0},
    // ... 共 10 条
};
```
当 MDVT 启用时，只有表中列出的命令才能通过 `mdvt_block_command()` 的检查；其他命令被拦截（return TRUE）。

**b. 模块更新表**：`arMdvtModuleUpdateTable` 将字符串名称映射到 `ENUM_MDVT_MODULE_T` 枚举值，共约 80 个模块。包括：
- 基础模块：arb, agg, dma, mimo, ctrl, txbf, cfg, hif, off/on, pf, rmac
- UMAC 子模块：ple, pse, pp, amsdu
- 安全：sec
- TX/RX 路径：txpwr, txcr, tmac, int, syson, lpon
- PHY 相关：phyrx/phyrx 系列（rdd, csi, cmm, toae, bf 等）
- 特性模块：mucop, mdp, wtbl, twt, drr, ruofdma, mlo, ser, cert, sr, beamform, rlmcmm 等
- LIT 系列：litwtbl, litmib, litwfrmac
- PTA/IDC 共存：ptaidccoex
- mumimo, prmbpunc, arbcoex 等

**c. 生命周期**：
- `mdvt_init()`：分配并初始化 `MDVT_CTRL_T`；在 ad 初始化时调用
- `mdvt_exit()`：清理释放
- `mdvt_enable()`：停止 TX 发包（stop queue + APStop + disable deque），设 enable=TRUE
- `mdvt_disable()`：设 enable=FALSE，恢复 TX 发包
- `SetMdvtModuleParameterProc()`：核心处理函数，解析参数，支持两种路径：
  - **统一命令路径**（`uni_cmd_support`）：调用 `UniCmdMDVT()`
  - **传统路径**：构造 `CMD_MDVT_TEST_T` → Andes MCU 消息 → 发送到 N9

**d. 数据流**：
```
iwpriv ra0 set mdvt=agg-1-0
  → SetMdvtModuleParameterProc()
    → mdvt_enable() [如尚未启用]
    → 匹配 arMdvtModuleUpdateTable[i].pucParserStr == "agg"
    → 走 uni_cmd:
        UniCmdMDVT(ad, MDVT_MODULE_AGG, 1, 0)
    → 或走 legacy:
        构造 CMD_MDVT_TEST_T {ucTestMode=1, u2TestModule=MDVT_MODULE_AGG, u2TestCaseIdx=1}
        AndesInitCmdMsg → AndesSendCmdMsg → (EXT_CID + EXT_CMD_ID_MDVT → N9)
```

---

### 3.2 `mucop_dvt.c` — MUCOP DVT（framework_dvt 标准 feature）

**编译开关**：无额外开关（间接依赖 `rt_config.h` 包含的头文件）  
**命令入口**：`iwpriv ra0 set dvt=mucop-<test_id>-<sub_type>-<params>`  
**框架注册**：`mucop_dvt_init()` 调用 `dvt_feature_register(dvt_ctrl, &mucop_dvt)`

**feature 定义**：
```c
static struct dvt_feature_entry mucop_dvt = {
    .feature_name = "mucop",
    .dvt_cnt = 8,   // 8 个测试函数
    .dvt_table = mucop_dvt_table,
};
```

**8 个测试函数**：

| 索引 | 函数 | 子类型 | 功能 | 示例命令 |
|---|---|---|---|---|
| 1 | `mucop_dvt_0_get_dlacqlen` | `DVT_TYPE_DL_AC_LEN * 10 + sub_type` | 填 DL AC 队列长度 | `dvt=mucop-1-0-wlanIdx-AC1Len-AC2Len-AC3Len-AC4Len` |
| 2 | `mucop_dvt_1_get_ultidqlen` | `DVT_TYPE_UL_TID_LEN * 10 + sub_type` | 填 UL TID 队列长度 | `dvt=mucop-2-0-wlanIdx-...` |
| 3 | `mucop_dvt_2_pfid_table` | `DVT_TYPE_PFID_TABLE * 10 + sub_type` | 填 PFID 表 | `dvt=mucop-3-PFID-WlanIdx` |
| 4 | `mucop_dvt_3_group_table` | `DVT_TYPE_GROUP_TABLE * 10 + sub_type` | 填 Group 表 | `dvt=mucop-4-0/1/2/3-...` |
| 5 | `mucop_dvt_4_cluster_table` | `DVT_TYPE_CLUSTER_TABLE * 10 + sub_type` | 填 Cluster 表 | `dvt=mucop-5-PFID-GID-UP` |
| 6 | `mucop_dvt_5_group_select_control` | `DVT_TYPE_GROUP_SELECT_CONTROL * 10 + sub_type` | 填 Group Select Control | `dvt=mucop-6-0/1/2/3-...` |
| 7 | `mucop_dvt_6_trigger_table` | `DVT_TYPE_TRIGGER_TABLE * 10 + sub_type` | 填 Trigger 表 | `dvt=mucop-7-...` |
| 8 | `mucop_dvt_7_output_table` | `DVT_TYPE_OUTPUT_TABLE * 10 + sub_type` | 填 Output 表 | `dvt=mucop-8-...` |

**数据流**：
```
iwpriv ra0 set dvt=mucop-4-0-2-64-0-1-2-3-0-0
  → dvt_feature_search() [在 framework_dvt.c]
    → 匹配 feature_name="mucop"
    → 调用 mucop_dvt_table[4-1] = mucop_dvt_3_group_table()
      → 解析 sub_type=0
      → type = DVT_TYPE_GROUP_TABLE * 10 + 0 = 30
      → mucop_dvt_send(ad, "2-64-0-1-2-3-0-0", 30)
        → 解析参数到 dvt_apps_info 结构体
        → 构造 dvt_wmcu_request {feature_id=ENUM_SYSDVT_MURU, type=30, ...}
        → dvt_ut_wmcu_send(ad, &request)
          → 构造 CMD_SYSDVT_CTRL_EXT_T
          → Andes MCU 命令（HOST2N9, EXT_CMD_ID_SYSDVT_TEST）
```

MUCOP 测试类型映射（8 类 × 各子类型）：

| DVT_TYPE | 值 | 含义 |
|---|---|---|
| `DVT_TYPE_DL_AC_LEN` | 0 | DL AC 队列长度 |
| `DVT_TYPE_UL_TID_LEN` | 1 | UL TID 队列长度 |
| `DVT_TYPE_PFID_TABLE` | 2 | PFID 表 |
| `DVT_TYPE_GROUP_TABLE` | 3 | Group 表 |
| `DVT_TYPE_CLUSTER_TABLE` | 4 | Cluster 表 |
| `DVT_TYPE_GROUP_SELECT_CONTROL` | 5 | Group Select 控制 |
| `DVT_TYPE_TRIGGER_TABLE` | 6 | Trigger 表 |
| `DVT_TYPE_OUTPUT_TABLE` | 7 | Output 表 |

每个 type 的计算方式：`DVT_TYPE_xxx * 10 + sub_type`，sub_type 由命令参数的第一段指定。

---

### 3.3 `sdo_admctrl_dvt.c` — 独立 Admission Control DVT

**编译开关**：`#ifdef WIFI_UNIFIED_COMMAND`  
**命令入口**：`iwpriv ra0 set adm_dvt=<cmd>-<param0>-<param1>-<param2>-<param3>`  
**框架关系**：**不属于** framework_dvt 的 feature 链表，但依赖其部分工具函数（`dvt_ut_seudo_sta_connect()`、`dvt_ut_seudo_sta_disconnect()` 等）

**核心数据**：
- `struct adm_dvt_var_t adm_dvt_var`：全局状态变量，包含 128 个伪 STA（`adm_sta[128]`）、每个 band 的 adapter 指针、包计数、PLE 使用率统计等
- `adm_sta_packet_cnt[128][4]`：每个 STA 在每个 AC 上的发送完成计数
- `adm_sta_drop_cnt[128][4]`：每个 STA 在每个 AC 上的丢包计数

**命令解析（`set_adm_dvt_cmd()`）**：

| cmd | 功能 | 参数 |
|---|---|---|
| 0 | **初始化** | `band_idx(0~2), amsdu_en`；清零全局变量 |
| 1 | **测试用例初始化** | `tc_id, ple_pause, is_tcp, tcp_ctrl_flag`；调用 `adm_dvt_test_init(tc_id)` |
| 2 | **开始测试** | 创建内核线程 `adm_dvt_thread` 开始发包 |
| 3 | **开始采集** | `collect_data = 1` |
| 4 | **停止采集并 dump PLE** | 调用 `adm_dvt_ple_usage_dump()` |
| 5 | **定时器反初始化** | 停止 PLE 监测定时器 |
| 6 | **测试反初始化** | 停止线程、清理 STA、释放 skb |
| 11 | **调试信息** | 打印 wdev 列表和调试计数 |

**生命周期**：
```
cmd=0（初始化）→ cmd=1 tc_id=n（创建 STA + 配置 PHY/包）→ cmd=2（启动 kthread 发包）
  → 自动：adm_dvt_thread 循环轮询 128 个 STA → skb_clone → 设置包头 → tx_pkt_handle
  → 定时器每 10ms 监测 txdone
  → 超时(30分钟) 或 txdone 完成 → 停止采集
→ cmd=6（反初始化，释放资源）
```

**发包路径**：
`adm_dvt_thread()` → `fp_adm_dvt_tx_pkt()` → `wdev_ops->tx_pkt_handle()`

**TX 状态回调**：
`adm_dvt_tx_status()` 被外部注册为 TX 完成回调，统计 `adm_sta_packet_cnt` 和 `adm_sta_drop_cnt`，并唤醒等待线程。

### 3.4 `sdo_admctrl_dvt_setting.c` — ADM DVT 配置与辅助函数

**编译开关**：`#ifdef WIFI_UNIFIED_COMMAND`  
**框架关系**：sdo_admctrl_dvt.c 的配置/数据分离部分，包含所有测试用例定义和辅助工具函数

**三个主要数据表**：

**a. PHY 速率配置表**（8 种）：
```c
struct adm_dvt_phy_setting adm_dvt_phy[8] = {
    {VHT_HIGH_RATE,   MODE_VHT,  2, 9,  4},
    {VHT_LOW_RATE,    MODE_VHT,  1, 2,  1},
    {HT_HIGH_RATE,    MODE_HTMIX,1, 7,  4},
    {HT_LOW_RATE,     MODE_HTMIX,0, 2,  1},
    {HE_5G_HIGH_RATE, MODE_HE,   2, 11, 4},
    {HE_5G_LOW_RATE,  MODE_HE,   1, 2,  1},
    {EHT_5G_HIGH_RATE,MODE_EHT,  3, 13, 4},
    {EHT_5G_LOW_RATE, MODE_EHT,  0, 2,  1},
};
```

**b. 包配置表**（16 种）：
涵盖 VO/VI/BE/BK 四种 AC，每种有 short/long/heavy/light 变体，以及 DVT 专用配置（含 pri_packet_start 支持优先级包前导流）。
```c
// 字段：type, qid, wmm_set, ba_winsize, pktlen, pktcnt, pri_pkt_start
{VO_SHORT_HEAVY_PKT, QID_AC_VO, 0, 256, 512, 5000, 0},      // 短负载
{BE_LONG_DVT_PKT,    QID_AC_BE, 0, 64,  1510, 260, 0},      // 长负载
{BE_LONG_DVT_PRI_PKT,QID_AC_BE, 0, 64,  1510, 300, 260},    // 有优先级前导
```

**c. 20 个测试用例表**：

| 用例 | STA 数 | 描述 |
|---|---|---|
| TC0 | 1 STA × 1 group | 单 STA VO 短包基础测试 |
| TC1 | 2 STA × 1 group | 双 STA VO 长包 |
| TC2 | 2 STA × 1 group | 双 STA VO TC4.1 变体 |
| TC3 | 2 STA × 1 group | 双 STA VO 短包 HT 混合 |
| TC4 | 2 STA × 1 group | 双 STA VI 短包混合 |
| TC5 | 1 STA × 1 group | 单 STA BE 长包（4 AC） |
| TC6 | 1 STA × 1 group | 单 STA BE 短轻包（全 32 bit STA） |
| TC7 | 2 STA × 1 group | 双 STA VO HT 混合 |
| TC8 | 2 STA × 1 group | 双 STA VI 混合 |
| TC9 | 4 STA × 1 group（同一 band） | 四个 AC 同时发送 |
| TC10 | 1 STA × 1 group | 单 STA VI 长包 |
| TC11 | 1 STA × 1 group | 单 STA BE DVT 长包 |
| TC12 | 1 STA × 1 group | 单 STA BE DVT TC4.1 |
| TC13 | 2 STA × 1 group | 双 STA BE+VO TC4.1 混合 |
| TC14 | 2 STA × 1 group | 双 STA EHT 短包 |
| TC15 | 1 STA × 1 group | 单 STA BE 长包 + 优先级前导 |
| TC16 | 1 STA × 1 group | 单 STA BE 短包 |
| TC17 | 1 STA × 1 group | 单 STA VO 长包 |
| TC18 | 1 STA × 1 group | 单 STA VI 长包 |
| TC19 | 2 STA × 1 group | 双 STA EHT 长包（同一 band） |

**辅助函数**：

| 函数 | 功能 |
|---|---|
| `search_phy_setting(type)` | 按类型查找 PHY 配置 |
| `search_packet_setting(type)` | 按类型查找包配置 |
| `adm_dvt_phy_config(idx, phy_type)` | 为 STA idx 配置 PHY |
| `adm_dvt_packet_config(idx, packet_type)` | 为 STA idx 配置包参数 |
| `adm_dvt_create_sta(tc_id)` | 按测试用例创建所有 STA（遍历 bitmap） |
| `adm_dvt_test_init(tc_id)` | 创建一个测试用例的 STA |
| `adm_dvt_test_start()` | 启动内核线程发包 |
| `adm_dvt_test_deinit()` | 停止线程、清理 |
| `adm_dvt_check_result_tc(tc_id)` | 打印每个 STA 的收发统计 |

---

## 4. 模块间关系总结

### 4.1 编译开关与依赖

```
                    ┌─────────────────────────────────────────────────┐
                    │            framework_dvt (基础框架)             │
                    │  framework_dvt.h / framework_dvt.c             │
                    │  ┌─────────────────────────────────────────┐   │
                    │  │ 注册链  │ 伪STA工具 │ WMCU工具 │ 通知机制│   │
                    │  └─────────────────────────────────────────┘   │
                    └──────────────────────┬─────────────────────────┘
                                           │ 依赖
              ┌────────────────────────────┼────────────────────────────┐
              │                            │                            │
              ↓                            ↓                            ↓
     ┌──────────────────┐   ┌─────────────────────────┐   ┌─────────────────────────────┐
     │   framework_dvt   │   │   mucop_dvt.c            │   │  sdo_admctrl_dvt.c          │
     │   feature 注册     │   │   ★ framework feature    │   │  ★ 独立 DVT（非 framework   │
     │                   │   │                         │   │     feature）               │
     │ wrap_dvt_init    │   │  8 个 MUCOP 测试函数     │   │  命令入口：adm_dvt=         │
     │ apps_dvt_init    │   │  muCOP 寄存器/ACI 表操作 │   │  128 STA 并发测试           │
     │ lp_dvt_init      │   │  MCU 通道：MURU feature  │   │  20 个预定义测试用例        │
     │ txcmdsu_dvt_init │   │                         │   │  TX 路径：全栈 tx_pkt_handle│
     │ mucop_dvt_init   │   │                         │   │  PLE 使用率监测             │
     └──────────────────┘   └─────────────────────────┘   └─────────────────────────────┘
                                                                          │
                                                                          ↓
                                                               ┌──────────────────────────┐
                                                               │  sdo_admctrl_dvt_setting.c│
                                                               │  数据 + 辅助函数          │
                                                               │  PHY表 / 包表 / 用例表   │
                                                               └──────────────────────────┘

              ┌──────────────────────────────────────────────┐
              │              mdvt.c                           │
              │  ★ 独立 DVT（WIFI_MODULE_DVT 宏开关）         │
              │  命令入口：mdvt=                               │
              │  旁路表过滤 in-band 命令                       │
              │  模块更新表（~80 个模块）→ N9 MCU              │
              │  不依赖 framework_dvt，无伪 STA 功能           │
              └──────────────────────────────────────────────┘
```

### 4.2 关键差异对照

| 维度 | mdvt.c | mucop_dvt.c | sdo_admctrl (2 文件) |
|---|---|---|---|
| 宏开关 | `WIFI_MODULE_DVT` | 无独立开关 | `WIFI_UNIFIED_COMMAND` |
| 框架归属 | 无 | framework_dvt feature | 框架外部，借用工具 |
| 入口命令 | `iwpriv ra0 set mdvt=` | `iwpriv ra0 set dvt=mucop-` | `iwpriv ra0 set adm_dvt=` |
| 目标 | 模块级回归测试 | MUCOP 寄存器/ACI 表编程 | Admission Control 发包性能 |
| MCU 通道 | EXT_CID + EXT_CMD_ID_MDVT | EXT_CMD_ID_SYSDVT_TEST | 无（直接软件 TX） |
| 伪 STA | 无 | 无 | 有（完整模拟客户端） |
| 发包能力 | 无（仅阻塞命令） | 无 | 有（全栈发包） |
| 测试定义 | 由调用者指定 module + case idx | 参数直接传 | 预定义 20 个用例 |

---

## 5. 可能合并的方向分析

### 5.1 mdvt.c → framework_dvt 合并

**现状**：mdvt.c 完全独立，有自己的宏开关、命令入口、MCU 通道和数据路径。

**合并可能性**：**低**。原因是：
- mdvt 的 `mdvt_block_command()` 机制是在命令路径上做旁路过滤，与 framework_dvt 的测试框架职责不同
- mdvt 的 `SetMdvtModuleParameterProc()` 也可以走 `UniCmdMDVT()`，这已经是统一命令路径
- 如果要将 mdvt 注册为 framework_dvt 的一个 feature，需要：
  - 将其入口从 `iwpriv mdvt=` 改为 `iwpriv dvt=mdvt-...`
  - 将其测试函数签名改为 `dvt_fun` 类型 `(ad, wdev, arg)`
  - 在 `dvt_framework_init()` 中调用 `mdvt_dvt_init()` 注册

### 5.2 mucop_dvt → adm_dvt 合并

**现状**：两者都是 MU/Admission Control 相关测试，但 mucop_dvt 是寄存器/ACI 表编程（发命令到 N9 MCU），adm_dvt 是全栈数据面测试（真实发包）。

**合并可能性**：**低**。职责差异大：
- mucop_dvt：配置 N9 侧 MUCOP 硬件表（DL/UL AC、PFID、Group、Cluster、Trigger 等）
- adm_dvt：创建伪 STA、配置 PHY/包、全栈发包、收 TX 状态、检测 PLE 使用率

### 5.3 adm_dvt → framework_dvt feature 注册

**现状**：adm_dvt 已经使用了 framework_dvt 的伪 STA 创建工具，但自己维护完整的生命周期（全局变量 + 独立命令入口）。

**合并可能性**：**中**。如果要将 adm_dvt 改为 framework_dvt 的 feature，需要：
- 拆解 `set_adm_dvt_cmd()` 中的 7 个命令为独立的 dvt_fun 函数
- 将 TC0-TC19 的创建/启动/停止流程封装到各自测试函数中
- 将全局变量 `adm_dvt_var` 管理改为 per-adapter 方式
- 生命周期（init/deinit）改为通过 framework_dvt 的 notify 机制

### 5.4 推荐合并策略

**短期**（低风险）：
1. **mucop_dvt** 和 **adm_dvt** 共用 `framework_dvt.h` 中的伪 STA 工具和 `dvt_wmcu_request` 结构——已自然共享
2. 将 `sdo_admctrl_dvt.h` 中的测试用例定义（PHY 表、包表、用例表）与实现进一步解耦——已基本完成

**中期**（中等风险）：
3. 将 **adm_dvt** 注册为 framework_dvt 的一个 feature，使其能通过统一的 `iwpriv ra0 set dvt=admctrl-...` 调用
4. 具体做法：在 `sdo_admctrl_dvt.c` 中添加 `admctrl_dvt_init(dvt_ctrl)` 注册函数，在 `dvt_framework_init()` 中额外调用

**长期**（高风险）：
5. **mdvt.c** 的模块更新表（~80 个模块）与 framework_dvt 的 feature 注册思想相似。可考虑将 mdvt 的模块路径转换为统一命令路径下的标准 feature，前提是 `mdvt_block_command()` 的旁路功能找到新的归属

---

## 6. 代码复用统计

| 共享组件 | 使用者 |
|---|---|
| `dvt_ut_seudo_sta_connect()` | sdo_admctrl_dvt.c（`adm_dvt_create_starec()`） |
| `dvt_ut_seudo_sta_disconnect()` | sdo_admctrl_dvt.c（`adm_dvt_destroy_starec()`） |
| `dvt_ut_seudo_sta_template_get()` | sdo_admctrl_dvt.c（`adm_ut_pseudo_sta_template_get()`） |
| `dvt_feature_register()` | mucop_dvt.c（`mucop_dvt_init()`） |
| `dvt_feature_search()` | framework_dvt.c 内部使用 |
| `dvt_ut_wmcu_send()` | mucop_dvt.c（`mucop_dvt_send()`） |
| `dvt_wmcu_request` 结构体 | mucop_dvt.c（所有测试函数） |
| `dvt_seudo_sta` 结构体 | sdo_admctrl_dvt.c（嵌入 `adm_sta_t.pseudo_sta`） |

---

## 7. 备忘 / 未解决的问题

- `mucop_dvt.h` 引用自 `mucop_dvt.c`（第17行）但在 dvt/ 下未找到对应的头文件；该文件可能为空或只包含函数声明
- `sdo_admctrl_dvt.h` 在 `dvt/include/` 下，而 `framework_dvt.h` 也在 `dvt/include/` 下——头文件位置一致
- `mdvt.c` 的测试函数 `SetMdvtModuleParameterProc` 命名风格不统一（首字母大写驼峰，与框架的 snake_case 不同）
- `adm_dvt_timer_init()` 函数声明在头文件中但未被调用——注意可能是死代码
