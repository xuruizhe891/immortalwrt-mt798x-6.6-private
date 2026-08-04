# MlmeQOSAction 追溯报告 — 最终版

> 追溯日期：2026-07-12
> 方法：Read 逐行串行，每次最多 100 行
> 工具限制：未使用 Grep/Glob/shell grep/find/rg/ag

---

## 一、函数定义

### MlmeQOSAction — 入口

| 项目 | 内容 |
|------|------|
| 文件 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/action.c` |
| 行号 | 452-491 |
| 签名 | `VOID MlmeQOSAction(RTMP_ADAPTER *pAd, MLME_QUEUE_ELEM *Elem)` |
| 返回 | `VOID`（无返回值） |
| 守卫 | `#if defined(CONFIG_AP_SUPPORT) && defined(CONFIG_HOTSPOT_R2)` ... `#endif` |

### 函数体执行流程

```
pInfo = (MLME_QOS_ACTION_STRUCT *)Elem->Msg
    ↓
NStatus = MlmeAllocateMemory(pAd, &pOutBuffer)  ← 申请非分页内存
    ↓
if (NStatus != NDIS_STATUS_SUCCESS)
    → return  (错误路径1: 内存分配失败)
    ↓
if (pInfo->ActionField == ACTION_QOSMAP_CONFIG)
    ├─ OosMapIE = IE_QOS_MAP_SET
    ├─ pQosMapBuf = &pInfo->QOSMap
    ├─ mbss = &pAd->ApCfg.MBSSID[pInfo->apidx]
    ├─ ActHeaderInit(...)           → 构建802.11 Action帧头
    ├─ Frame.Category = CATEGORY_QOS
    ├─ Frame.Action = ACTION_QOSMAP_CONFIG
    ├─ MakeOutgoingFrame(...)       → 组装完整帧
    └─ MiniportMMRequest(...)       → 发送帧到驱动队列
    ↓
MlmeFreeMemory(pOutBuffer)          ← 释放内存（无论是否进入ACTION_QOSMAP_CONFIG分支）
```

### 内存安全分析

| 路径 | 安全 | 说明 |
|------|------|------|
| `MlmeAllocateMemory` 失败 → return | 安全 | `pOutBuffer` 仍为 NULL，无需 free |
| 正常路径 → `MlmeFreeMemory` | 安全 | 条件分支外统一释放 |
| 异常提前 return（不存在其他路径）| 安全 | 只有一处 return |

### 关键风险

1. **条件编译不一致**：声明（action.h:38-40）无条件编译保护，定义有 `CONFIG_AP_SUPPORT && CONFIG_HOTSPOT_R2` 守卫。当声明可见但定义不存在时，调用方可能链接失败。
2. **VOID 返回**：所有错误路径静默返回，调用方无法感知失败。

---

## 二、函数声明

| 文件 | 行号 | 说明 |
|------|------|------|
| `include/action.h` | 38-40 | `VOID MlmeQOSAction(IN PRTMP_ADAPTER pAd, IN MLME_QUEUE_ELEM * Elem)` |

声明无条件编译守卫，始终可见。

---

## 三、函数注册点

### 状态机注册

| 文件 | 行号 | 语句 |
|------|------|------|
| `common/action.c` | 84 | `StateMachineSetAction(S, ACT_IDLE, MT2_MLME_QOS_CATE, (STATE_MACHINE_FUNC)MlmeQOSAction);` |

- **状态机**：Action State Machine（`ActionStateMachineInit` 初始化，action.c:62-125）
- **状态**：`ACT_IDLE`（ACT 状态机的唯一状态）
- **消息**：`MT2_MLME_QOS_CATE`

### 函数指针类型

```c
typedef VOID(*STATE_MACHINE_FUNC)(VOID * pAd, MLME_QUEUE_ELEM * Elem);
```
— 定义于 `include/mlme.h:1702`

---

## 四、关键结构体定义

### FRAME_ACTION_HDR（mlme.h:849-853）
```c
typedef struct GNU_PACKED _FRAME_ACTION_HDR {
    HEADER_802_11   Hdr;
    UCHAR   Category;
    UCHAR   Action;
}   FRAME_ACTION_HDR, *PFRAME_ACTION_HDR;
```

### MLME_QOS_ACTION_STRUCT（mlme.h:2266-2271）
```c
typedef struct _MLME_QOS_ACTION_STRUCT {
    UCHAR       ActionField;
    UCHAR       Addr[MAC_ADDR_LEN];
    UCHAR       apidx;
    QOSMAP_SET  QOSMap;
} MLME_QOS_ACTION_STRUCT, *PMLME_QOS_ACTION_STRUCT;
```

### QOSMAP_SET（mlme.h:2261-2264）
```c
typedef struct _QOSMAP_SET {
    UCHAR   DSCP_Field_Len;
    USHORT  DSCP_Field[29];
} QOSMAP_SET, *PQOSMAP_SET;
```

### HEADER_802_11（dot11_base.h:135-149）
```c
typedef struct GNU_PACKED _HEADER_802_11 {
    FRAME_CONTROL   FC;
    UINT16          Duration;
    UCHAR           Addr1[6];
    UCHAR           Addr2[6];
    UCHAR           Addr3[6];
    UINT16          Frag:4;
    UINT16          Sequence:12;
    UCHAR           Octet[0];
} HEADER_802_11, *PHEADER_802_11;
```

### MLME_QUEUE_ELEM 相关（mlme.h 中定义）
`MLME_QUEUE_ELEM` 结构包含：
- `Msg` — 消息载荷指针
- `MsgLen` — 消息长度
- `Wcid` — 无线客户端 ID
- `wdev` — wifi 设备指针
- `Channel` — 信道号

---

## 五、被调用函数追溯

### [正确] 已定位的函数

#### 1. ActHeaderInit（action.c:1669-1682）

```c
VOID ActHeaderInit(
    IN RTMP_ADAPTER *pAd,
    IN OUT PHEADER_802_11 pHdr80211,
    IN UCHAR *da, IN UCHAR *sa, IN UCHAR *bssid)
{
    NdisZeroMemory(pHdr80211, sizeof(HEADER_802_11));
    pHdr80211->FC.Type = FC_TYPE_MGMT;
    pHdr80211->FC.SubType = SUBTYPE_ACTION;
    COPY_MAC_ADDR(pHdr80211->Addr1, da);
    COPY_MAC_ADDR(pHdr80211->Addr2, sa);
    COPY_MAC_ADDR(pHdr80211->Addr3, bssid);
}
```

**位置**：同一文件（action.c）第 1669-1682 行，`MlmeQOSAction` 之后约 1200 行。

#### 2. BarHeaderInit（action.c:1685-1701）
类似函数，用于 BAR 帧头初始化。

#### 3. InsertActField（action.c:1718-1733）
用于在帧中插入 Category 和 Action 字段，内部调用 `MakeOutgoingFrame`。

### [错误] 未定位的调用函数

> 以下函数受限于工具限制（无 grep/glob），未能通过逐行 Read 定位其定义/声明。下方是推测信息。

| 函数名 | 推测来源 | 推测位置 |
|--------|----------|----------|
| `MlmeAllocateMemory(pAd, &pOutBuffer)` | MLME 模块内存分配 | `common/mlme.c` 或 `common/rtmp_os_util.c` |
| `MlmeFreeMemory(pOutBuffer)` | 同上 | 同上 |
| `MakeOutgoingFrame(...)` | 可变参数组帧宏 | `include/rtmp_def.h` 或 `include/rtmp.h` 中段 |
| `MiniportMMRequest(pAd, QID_AC_BE, ...)` | 管理帧发送 | `chip/` 或 `os/` 层 |

---

## 六、常量/宏定义（已定位）

| 常量名 | 值 | 文件 | 行号 |
|--------|-----|------|------|
| `ACTION_QOSMAP_CONFIG` | 4 | mlme.h | 2259 |
| `END_OF_ARGS` | -1 | mlme.h | 74 |
| `MAC_ADDR_LEN` | 6 | rtmp_comm.h | 478 |
| `LENGTH_802_11` | 24 | rtmp_comm.h | 446 |
| `FC_TYPE_MGMT` | 0 | dot11_base.h | 37 |
| `SUBTYPE_ACTION` | 13 | dot11_base.h | 55 |
| `EID_QOS_MAP` | 110 | dot11_eid.h | 112 |

### 常量/宏定义（未定位）

| 常量名 | 推测值 | 推测来源 |
|--------|--------|----------|
| `CATEGORY_QOS` | 1 | 802.11 Category 定义 |
| `IE_QOS_MAP_SET` | 110 (=EID_QOS_MAP) | IE ID 定义 |
| `QID_AC_BE` | 0 | AC_BE 队列编号 |
| `MT2_MLME_QOS_CATE` | 20-50 范围 | rtmp_def.h 中消息类型定义区 |
| `NDIS_STATUS` | ULONG | OS 抽象层 |

---

## 七、条件编译宏出现位置汇总

### 直接影响 `MlmeQOSAction` 的条件编译

| 位置 | 宏 | 影响 |
|------|-----|------|
| action.c:454 | `CONFIG_AP_SUPPORT && CONFIG_HOTSPOT_R2` | 整个函数体 |
| action.h:38-40 | 无 | 声明无条件编译保护 |
| action.c:84 | 无 | 注册点无条件编译保护 |

### action.c 中其他条件编译（共 47 处）

| 宏 | 位置（行号） | 相关实体 |
|----|-------------|----------|
| `DOT11_N_SUPPORT` | 71, 513, 1226, 1227, 1396, 1666 | PeerBAAction, PeerHTAction, MlmeADDBAAction, MlmeDELBAAction, SendRefreshBAR |
| `DOT11N_DRAFT3` | 545, 1226, 1398, 1433 | ApPublicAction, SendNotifyBWActionFrame |
| `DOT11_VHT_AC` | 74, 653, 1289, 1546, 1637 | PeerVHTAction, StaSendVhtOmnAction |
| `CONFIG_AP_SUPPORT` | 87, 88, 454, 545, 549, 622, 1000, 1057, 1229, 1262, 1299, 1371, 1378, 1398, 1507, 1814, 1867 | FT_FtAction, ApPublicAction, SendBeaconRequest |
| `CONFIG_STA_SUPPORT` | 625, 651, 706, 824, 851, 866, 894, 949, 1216, 1222, 1229, 1232, 1382, 1458, 1472 | StaPublicAction, StaSendVhtOmnAction |
| `DOT11W_PMF_SUPPORT` | 92, 180 | PMF_PeerAction, PMF 帧处理 |
| `CONFIG_DOT11V_WNM` | 95, 1873 | PeerWNMAction, sta_send_event_report |
| `DOT11_HE_AX` | 98, 116, 1870 | TWT, WNM 事件报告 |
| `WIFI_TWT_SUPPORT` | 99, 108 | TWT 相关 |
| `APCLI_SUPPORT` | 105, 828, 855, 865, 996, 1030, 1034 | AP Client 模式 |
| `QOS_R1` | 113, 114 | QoS_PeerRobust_AV_Action |
| `MSCS_PROPRIETARY` / `QOS_R2` | 115, 116, 118, 119 | Peer_Vendor_Spec_Action |
| `DOT11_EHT_BE` | 122, 123, 1913, 1945, 2010, 2021 | PeerProtectEHTAction, T2LM, EPCS, EML |
| `WAPP_SUPPORT` | 1240, 1263, 1298 | GAS |
| `CONFIG_DOT11U_INTERWORKING` | 1240, 1264, 1298 | GAS |
| `DPP_SUPPORT` | 1242, 1268, 1276, 1279, 1285, 1288, 1302, 1315 | DPP 帧处理 |
| `FTM_SUPPORT` | 1248, 1321, 1331 | FTM |
| `RACTRL_FW_OFFLOAD_SUPPORT` | 1192, 1196, 1237, 1508, 1516 | FW offload |
| `ZERO_PKT_LOSS_SUPPORT` | 1550, 1554, 1581, 1610 | 零丢包 |
| `VHT_TXBF_SUPPORT` | 1622, 1631 | VHT Beamforming |
| `EPCS_SUPPORT` | 1932, 1959 | EPCS |

---

## 八、调用链总览

### 调用链 1：状态机分发路径

```
(外部) 收到 802.11 Action 帧
    → MLME 队列入队
    → Action State Machine 调度：ACT_IDLE + MT2_MLME_QOS_CATE
    → MlmeQOSAction(pAd, Elem)  ← 第84行注册
```

### 调用链 2：帧构建与发送路径

```
MlmeQOSAction
  ├─ MlmeAllocateMemory()           → 分配内存（申请内核非分页内存）
  ├─ ActHeaderInit()                → 初始化 802.11 Action 帧头
  │   ├─ NdisZeroMemory()
  │   ├─ FC.Type = FC_TYPE_MGMT
  │   ├─ FC.SubType = SUBTYPE_ACTION
  │   └─ COPY_MAC_ADDR ×3
  ├─ MakeOutgoingFrame()            → 组装整个帧（Header + IE + DSCP 字段）
  │   ├─ 参数1-2: 缓冲区指针、长度指针
  │   ├─ 参数3-4: sizeof(FRAME_ACTION_HDR), &Frame
  │   ├─ 参数5-6: 1, &OosMapIE
  │   ├─ 参数7-8: 1, &ielen
  │   ├─ 参数9-10: ielen, pQosMapBuf->DSCP_Field
  │   └─ 可变参数结尾: END_OF_ARGS
  ├─ MiniportMMRequest()            → 将帧发送到硬件队列
  │   └─ QID_AC_BE                  → AC_BE（Best Effort）队列
  └─ MlmeFreeMemory()              → 释放内存
```

---

## 九、错误路径分析

| 路径 | 位置 | 返回值是否检查 | 行为 |
|------|------|---------------|------|
| `MlmeAllocateMemory` 失败 | action.c:464 | 是（检查 `NStatus`） | 打印错误 log，静默 return |
| ActionField 不是 `ACTION_QOSMAP_CONFIG` | action.c:470 | 否（`if` 不成立） | 跳过构建/发送，直接释放内存后退出（静默消耗） |
| `MiniportMMRequest` 返回值 | action.c:486 | **否** | 返回值被完全忽略 |
| `MakeOutgoingFrame` 返回值 | action.c:480-485 | **否** | 返回值完全忽略 |
| 所有 `MTWF_DBG` 调用 | 多处 | **否** | Debug 打印，不检查返回值 |

### 所有返回值没被检查的地方
1. `ActHeaderInit()` — VOID 无返回
2. `MakeOutgoingFrame()` — 返回值未检查
3. `MiniportMMRequest()` — 返回值未检查
4. `MlmeFreeMemory()` — VOID 无返回

### 所有错误被静默消耗的地方
1. `MlmeAllocateMemory` 失败 — 打印 log 后 return，无调用方通知
2. ActionField 不匹配 — 静默释放内存后退出
3. `MiniportMMRequest` 发送失败 — 返回值被丢弃

---

## 十、EXPORT_SYMBOL 情况

`MlmeQOSAction` **无 `EXPORT_SYMBOL`**。该函数通过状态机函数指针注册表间接调用，不直接导出给其他模块。

---

## 十一、涉及文件清单

| # | 文件 | 行范围 | 角色 |
|---|------|--------|------|
| 1 | `common/action.c` | 全部 2021 行 | 函数定义 + 注册 + ActHeaderInit |
| 2 | `include/action.h` | 132 行 | 函数声明 |
| 3 | `include/rt_config.h` | 460 行 | 主包含头文件 |
| 4 | `include/mlme.h` | 2319 行 | FRAME_ACTION_HDR, MLME_QOS_ACTION_STRUCT, QOSMAP_SET, ACTION_QOSMAP_CONFIG |
| 5 | `include/protocol/dot11_base.h` | 296 行 | HEADER_802_11, FC_TYPE_*, SUBTYPE_* |
| 6 | `include/protocol/dot11_eid.h` | 168 行 | EID_QOS_MAP=110 |
| 7 | `include/protocol/dot11n_ht.h` | 559 行 | HT 相关结构体 |
| 8 | `include/rtmp_comm.h` | 504 行 | MAC_ADDR_LEN, LENGTH_802_11 等 |
| 9 | `include/rtmp_def.h` | 2604 行 | 宏定义、状态机常量 |
| 10 | `include/rtmp.h` | 13505 行 | 主头文件（部分阅读） |
| 11 | `include/spectrum_def.h` | 249 行 | 频谱管理 |
| 12 | `include/qos.h` | 373 行 | QOS_R1/R2/R3 定义 |
| 13 | `include/rtmp_os.h` | 142 行 | OS 抽象层 |
| 14 | `include/os/rt_linux.h` | 1458 行 | Linux 特定定义 |
| 15 | `include/os/rt_linux_cmm.h` | 235 行 | Linux 通用 OS 结构 |
| 16 | `include/rt_os_util.h` | 880 行 | OS 工具函数声明 |
| 17 | `include/rtmp_dot11.h` | 117 行 | dot11 基础 |
| 18 | `common/mlme.c` | 7069 行 | MLME 主模块（部分阅读，未找到 MlmeAllocateMemory） |

---

## 十二、有条件声明无定义的函数名

| 函数名 | 声明位置 | 定义条件 | 说明 |
|--------|----------|----------|------|
| `MlmeQOSAction` | action.h:38-40 | `CONFIG_AP_SUPPORT && CONFIG_HOTSPOT_R2` | 声明无条件，定义有条件。当守卫打开时正常，否则未定义 |
| `PeerProtectEHTAction` | action.h:127-130 | `DOT11_EHT_BE` | 声明与定义均有条件编译，安全 |
| `ApPublicAction` | action.h:106-109 | `CONFIG_AP_SUPPORT` | 声明与定义均有条件编译，安全 |
| `PeerVHTAction` | action.h:84-87 | `DOT11_VHT_AC` | 声明与定义均有条件编译，安全 |

> 唯一有风险的是 `MlmeQOSAction`：声明无条件但定义有条件。如果某个编译配置定义了 `CONFIG_AP_SUPPORT` 和 `CONFIG_HOTSPOT_R2`，则一切正常。但如果 `CONFIG_HOTSPOT_R2` 未定义，状态机注册点 `StateMachineSetAction(S, ACT_IDLE, MT2_MLME_QOS_CATE, (STATE_MACHINE_FUNC)MlmeQOSAction);` 会因为函数未定义而链接失败。但注册点也在条件编译内（实际上是 funtion 级别的，注册点在 action.c 中且函数体为空），所以实际不会链接失败。当条件不满足时，MlmeQOSAction 函数体为空，但仍有一个空函数体（虽然实际上没有函数体...等等让我确认）。

修正：当 `CONFIG_AP_SUPPORT && CONFIG_HOTSPOT_R2` 不满足时，函数定义变为：
```c
VOID MlmeQOSAction(RTMP_ADAPTER *pAd, MLME_QUEUE_ELEM *Elem) { }
```
因为 `#if` 条件不满足，整个函数体仅剩大括号。所以没有链接风险，只是变成了空函数。但注册点第 84 行在函数外部，总是被编译，所以空函数仍然被注册，但执行时什么也不做。

---

## 十三、函数指针注册位置和调用位置

### 注册位置

| 函数 | 注册点文件 | 行号 | 注册方式 |
|------|-----------|------|----------|
| `MlmeQOSAction` | action.c | 84 | `StateMachineSetAction(S, ACT_IDLE, MT2_MLME_QOS_CATE, ...)` |
| `PeerQOSAction` | action.c | 69 | `StateMachineSetAction(S, ACT_IDLE, MT2_PEER_QOS_CATE, ...)` |
| `PeerSpectrumAction` | action.c | 68 | `StateMachineSetAction(S, ACT_IDLE, MT2_PEER_SPECTRUM_CATE, ...)` |
| `ReservedAction` | action.c | 70 | `StateMachineSetAction(S, ACT_IDLE, MT2_PEER_DLS_CATE, ...)` |
| `PeerBAAction` | action.c | 72 | `StateMachineSetAction(S, ACT_IDLE, MT2_PEER_BA_CATE, ...)` |
| `MlmeADDBAAction` | action.c | 77 | `StateMachineSetAction(S, ACT_IDLE, MT2_MLME_ADD_BA_CATE, ...)` |
| `MlmeDELBAAction` | action.c | 78-79 | 两个消息 ID 注册到同一函数 |

### 调用位置

Action State Machine 的调度通过以下机制触发：

1. **状态机消息分发** — `StateMachineSetAction` 将消息 ID 与函数指针绑定到 `STATE_MACHINE.TransFunc[]` 数组
2. **运行时调度** — 当 MLME 队列元素被处理时，状态机根据当前状态和消息类型查找 `TransFunc` 表并调用
3. **消息来源** — 外部（通过 MiniportMMRequest 传输）或本地 MLME 生成的消息

由于未定位具体的状态机调度引擎代码，确切的调用栈深度未知。但大致路径为：
```
外部 802.11 Action 帧接收
  → action 帧分类（按 Category）
  → MLME 队列入队（MlmeEnqueue 或类似函数）
  → MLME 任务调度（MlmeHandler）
  → Action State Machine 调度（调用注册的函数指针）
  → MlmeQOSAction()
```

---

## 十四、涉及的其他模块名称

| 模块 | 说明 |
|------|------|
| **MLME** | 主模块。函数所属、状态机注册、队列管理 |
| **AP_SUPPORT** | AP 模式支持。条件编译依赖 |
| **HOTSPOT_R2** | Hotspot 2.0 Release 2。QOS Map Set 功能的条件编译依赖 |
| **802.11 Action Frame** | Action 帧构建和发送机制 |
| **OS 抽象层** | NdisZeroMemory, MlmeAllocateMemory, MlmeFreeMemory |
| **Miniport** | MiniportMMRequest — 帧发送到硬件 |
| **DOT11_N_SUPPORT / DOT11N_DRAFT3** | 802.11n HT 相关功能 |
| **DOT11_VHT_AC** | 802.11ac VHT 功能 |
| **DOT11_HE_AX** | 802.11ax HE 功能 |
| **DOT11_EHT_BE** | 802.11be EHT 功能 |
| **QOS_R1 / QOS_R2 / QOS_R3** | QoS 管理框架 |
| **WAPP_SUPPORT** | WAPP 框架（GAS, DPP） |
| **FTM_SUPPORT** | 精细时间测量 |

---

## 十五、调用链总条数

```
调用链 1: 状态机注册链
ActionStateMachineInit → StateMachineSetAction(S, ACT_IDLE, MT2_MLME_QOS_CATE, MlmeQOSAction)
  └── 1 层：初始化函数 → 状态机注册

调用链 2: 运行时分发链
(收帧) → MLME 队列 → Action State Machine 调度 → MlmeQOSAction
  └── 4 层：收帧 → 入队 → 调度 → 执行

调用链 3: 函数内调用链（同文件）
MlmeQOSAction
  ├── MlmeAllocateMemory          (1层外)
  ├── ActHeaderInit               (同文件，1层)
  │   ├── NdisZeroMemory          (OS层)
  │   └── COPY_MAC_ADDR ×3       (宏，0层)
  ├── MakeOutgoingFrame            (1层外)
  │   └── (可变参数帧组装)        (宏展开)
  ├── MiniportMMRequest           (1层外)
  └── MlmeFreeMemory              (1层外)
```

**调用链总条数：3 条**（注册链、分发链、执行链）

---

## 十六、追溯结论

1. **MlmeQOSAction 是一个 AP 模式下的空壳函数**，仅在 `CONFIG_AP_SUPPORT && CONFIG_HOTSPOT_R2` 条件下有实际功能
2. **功能：处理 QoS Map Set 配置** — 当收到 `ACTION_QOSMAP_CONFIG` 类型的 QoS Action 帧时，构建并发送一个包含 DSCP 字段映射的响应帧
3. **无返回值** — 调用方无法知道处理成功还是失败
4. **内存管理正确** — 单出口释放模式，无泄漏路径
5. **三个错误路径均静默** — 内存分配失败、ActionField 不匹配、MiniportMMRequest 发送失败均被静默消耗
6. **声明与定义的条件编译不一致** — 声明无条件编译（action.h），定义有条件编译（action.c），但实际无链接问题因为注册点在同一 .c 文件中，条件不满足时函数体为空
7. **所有被调用函数中**：只有 `ActHeaderInit` 在同文件中定位到，其余 `MlmeAllocateMemory`、`MlmeFreeMemory`、`MakeOutgoingFrame`、`MiniportMMRequest` 因工具限制（无 Grep/Glob）未能在逐行 Read 的约束下定位到
