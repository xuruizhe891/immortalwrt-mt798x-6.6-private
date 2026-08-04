# common/dbg_txcmd — 全链追溯报告

追溯日期：2026-07-11  
目标文件：
- `dbg_txcmd.c`（417 行）
- `dbg_txcmd_framework.c`（205 行）
- 头文件：`include/dbg_txcmd.h`（245 行）、`include/dbg_txcmd_framework.h`（117 行）、`include/dbg_txcmd_export.h`（26 行）

---

## 整体架构

```
ioctl（iwpriv ra0 set dbg_txcmd=...）
  │
  ▼
sta_cfg.c / ap_cfg.c 的 ioctl 跳转表
  │  {"dbg_txcmd", dbg_txcmd_feature_search}
  ▼
dbg_txcmd_feature_search()         ← dbg_txcmd_framework.c
  │  lazy-init framework
  │  解析 arg → feature name, test_id, cur
  │  遍历 dbg_txcmd_head 链表匹配 feature_name
  │  调用 dbg_txcmd_table[test_id-1](ad, wdev, cur)
  ▼
txcmdsu_table[] (4个函数)           ← dbg_txcmd.c
  │  txcmdsu_dbg_manual_mode_tx  [test_id=1]
  │  txcmdsu_dbg_configure        [test_id=2]
  │  txcmdsu_dbg_state_get        [test_id=3]
  │  txcmdsu_dbg_txctrl_get       [test_id=4]
  ▼
dbg_ut_wmcu_send()                 ← dbg_txcmd_framework.c
  │  构造 CMD_DBG_TXCMD_CTRL_EXT_T
  │  AndesAllocCmdMsg → AndesInitCmdMsg → AndesAppendCmdMsg
  │  chip_cmd_tx → MCU (N9)
  ▼
chip_cmd_tx()                      ← cmm_chip.h（函数声明）
    有源码（芯片层实现）
```

---

## 调用链 1：入口 → `dbg_txcmd_feature_search`

### 入口注册点
- **`sta_cfg.c:525`**：`#ifdef CONFIG_WIFI_DBG_TXCMD` → `{"dbg_txcmd", dbg_txcmd_feature_search}`
- **`ap_cfg.c:2349`**：同上，AP 路径也注册了同一个处理函数
- 触发方式：`iwpriv ra0 set dbg_txcmd=txcmdsu-1-[Type]-[TxMode]-...`
- 对应的 Kconfig 编译开关：`CONFIG_WIFI_DBG_TXCMD`

### `dbg_txcmd_feature_search()` — `dbg_txcmd_framework.c:76-114`

```c
INT dbg_txcmd_feature_search(struct _RTMP_ADAPTER *ad, RTMP_STRING *arg)
```

**代码摘要：**
1. **L79-83**：声明局部变量：`dbg_txcmd_ctrl`、`entry`、`cur`、`feature`、`test_case`、`test_id`
2. **L84**：从 `ad->OS_Cookie` 拿到 `struct os_cookie *obj`
3. **L85**：调用 `get_wdev_by_ioctl_idx_and_iftype(ad, obj->ioctl_if, obj->ioctl_if_type)` 获取 `wifi_dev`
4. **L87-88**：**懒初始化** — 如果 `ad->dbg_txcmd_ctrl` 为空，调用 `dbg_txcmd_framework_init(ad)`
5. **L92-93**：二次判空，为空则直接返回 0
6. **L95-101**：`strsep` 按 `-` 分割 arg：第一部分 → `feature`（如 "txcmdsu"），第二部分 → `test_case`（数字），`cur` 指向剩余参数。`simple_strtol` 将 `test_case` 转为整数 `test_id`
   - **异常路径 L97-99**：`feature` 或 `test_case` 为 NULL → 打印错误，返回 0
7. **L103-112**：`DlListForEach` 遍历 `dbg_txcmd_head` 链表
   - **L104**：`strncmp(feature, entry->feature_name, strlen(feature))` 匹配
   - **L105**：`if (test_id > entry->dbg_txcmd_cnt) break;` — ID 超范围则跳出循环
   - **L108**：匹配成功 → `return entry->dbg_txcmd_table[test_id - 1](ad, wdev, cur);`
   - **L110**：匹配失败 → 只打日志"search,fail!"，继续循环
8. **L113**：未找到任何匹配 → 返回 0

**关键变量：**
| 变量 | 行号 | 说明 |
|---|---|---|
| `obj` | 84 | `struct os_cookie *`，含 `ioctl_if`、`ioctl_if_type` |
| `feature` | 95 | strsep 取第一个 `-` 之前的字符串 |
| `test_case` | 96 | strsep 取第二个 `-` 之前的字符串 |
| `test_id` | 101 | `simple_strtol(test_case)` 转整数，**1-indexed** |
| `cur` | 95/108 | 剩余参数字符串，传往 feature 函数 |
| `entry` | 103 | 链表迭代的 `dbg_txcmd_feature_entry` |

**异常路径：**
| 条件 | 行号 | 行为 |
|---|---|---|
| `ad->dbg_txcmd_ctrl == NULL` | 87-88 | 调用 `dbg_txcmd_framework_init`（可失败但**不检查返回值**） |
| `dbg_txcmd_ctrl` 仍为 NULL | 92-93 | 直接返回 0（静默失败） |
| `feature == NULL \|\| test_case == NULL` | 97-99 | 打日志后返回 0 |
| `test_id > entry->dbg_txcmd_cnt` | 105-106 | 跳出循环不调用任何函数 |
| 无 entry 匹配 | 110-113 | 只打日志"search,fail!"，返回 0 |

**返回值处理：**  
返回值为调用的 feature 函数的返回值，或 0（出错/未匹配）。**调用者（sta_cfg.c/ap_cfg.c 的 ioctl 处理）未检查此返回值。**

---

## 调用链 2：Framework 初始化

### `dbg_txcmd_framework_init()` — `dbg_txcmd_framework.c:40-60`

```c
static INT dbg_txcmd_framework_init(struct _RTMP_ADAPTER *ad)
```

**代码摘要：**
1. **L44**：`os_alloc_mem(ad, (UCHAR **)&ad->dbg_txcmd_ctrl, sizeof(struct dbg_txcmd_framework))` — 分配 framework 结构体内存
2. **L46-49**：分配失败 → `printk` 打印错误，返回 `DBG_TXCMD_STATUS_RESOUCE_ERROR`
3. **L51**：`dbg_txcmd_ctrl = ad->dbg_txcmd_ctrl`
4. **L52**：`os_zero_mem(dbg_txcmd_ctrl, sizeof(struct dbg_txcmd_framework))` — 清零
5. **L54**：`dbg_txcmd_ctrl->ad = ad` — 回指 adapter
6. **L55**：`DlListInit(&dbg_txcmd_ctrl->dbg_txcmd_head)` — 初始化双向链表头
7. **L57**：**`txcmdsu_dbg_init(dbg_txcmd_ctrl)`** — 注册 txcmdsu feature
8. **L59**：返回 0

**关键变量：**
| 变量 | 行号 | 说明 |
|---|---|---|
| `ad->dbg_txcmd_ctrl` | 44/69 | adapter 内的 framework 指针，初始为 NULL |
| `dbg_txcmd_ctrl` | 42 | 临时指针指向刚分配的结构体 |

**异常路径：**
| 条件 | 行号 | 行为 |
|---|---|---|
| `os_alloc_mem` 失败 | 46-49 | printk 错误，返回 `DBG_TXCMD_STATUS_RESOUCE_ERROR`（值为 2） |
| **caller 不检查返回值** | 87-88 | `dbg_txcmd_feature_search` 调用了 init 但**不检查返回值** |

**返回值处理：**  
返回 0 或 `DBG_TXCMD_STATUS_RESOUCE_ERROR`。但调用点 `dbg_txcmd_feature_search:88` **无视返回值**，之后通过 `ad->dbg_txcmd_ctrl` 判空来兜底。即：init 失败时框架表现为分配失败→指针仍 NULL→后续返回 0，不会崩溃。

---

## 调用链 3：Feature 注册

### `txcmdsu_dbg_init()` — `dbg_txcmd.c:412-416`

```c
VOID txcmdsu_dbg_init(struct dbg_txcmd_framework *dbg_txcmd_ctrl)
```

**代码摘要：**
1. **L413**：声明为 `VOID`，无参数检查
2. **L414**：`dbg_txcmd_feature_register(dbg_txcmd_ctrl, &txcmdsu_dbg)` — 注册 txcmdsu feature
3. **L415**：`DBG_TXCMD_LOG("ok, TX CMD SU init done, ok")` — 日志

### `txcmdsu_dbg` 静态结构体 — `dbg_txcmd.c:406-410`

```c
static struct dbg_txcmd_feature_entry txcmdsu_dbg = {
    .feature_name = "txcmdsu",              // 匹配 arg 中的 feature 名
    .dbg_txcmd_cnt = 4,                      // 4 个功能函数
    .dbg_txcmd_table = txcmdsu_table,        // 函数指针表
};
```

### `txcmdsu_table[]` 函数指针表 — `dbg_txcmd.c:399-404`

```c
static dbg_txcmd_fun txcmdsu_table[] = {
    txcmdsu_dbg_manual_mode_tx,     // test_id=1
    txcmdsu_dbg_configure,           // test_id=2
    txcmdsu_dbg_state_get,           // test_id=3
    txcmdsu_dbg_txctrl_get,          // test_id=4
};
```

### `dbg_txcmd_feature_register()` — `dbg_txcmd_framework.c:120-124`

```c
INT dbg_txcmd_feature_register(struct dbg_txcmd_framework *dbg_txcmd_ctrl,
                                struct dbg_txcmd_feature_entry *entry)
{
    DlListAdd(&dbg_txcmd_ctrl->dbg_txcmd_head, &entry->list);
    return 0;
}
```

- **L122**：`DlListAdd` 将 `entry->list` 节点插入链表头
- 总是返回 0，无错误路径

### `dbg_txcmd_feature_entry` 结构体定义 — `dbg_txcmd_framework.h:94-99`

```c
struct dbg_txcmd_feature_entry {
    struct _DL_LIST list;               // 链表节点
    CHAR feature_name[32];              // 特征名（如 "txcmdsu"）
    UINT dbg_txcmd_cnt;                // 表项数量
    dbg_txcmd_fun *dbg_txcmd_table;    // 函数指针表（二级指针！）
};
```

### `dbg_txcmd_fun` 函数指针类型 — `dbg_txcmd_framework.h:92`

```c
typedef INT (*dbg_txcmd_fun)(struct _RTMP_ADAPTER *ad,
                              struct wifi_dev *wdev, RTMP_STRING *arg);
```

**注意：** `dbg_txcmd_table` 的类型是 `dbg_txcmd_fun *`（指针的指针），而 `txcmdsu_table` 是 `dbg_txcmd_fun[]`（函数指针数组），函数名本身就是地址，所以赋值时 `txcmdsu_table` 衰变为 `dbg_txcmd_fun *`。调用处 `entry->dbg_txcmd_table[test_id - 1]` 取出的正好是 `dbg_txcmd_fun`。这种写法有效但隐晦。

---

## 调用链 4：Feature 函数分发 — 4 条子链

### 子链 4a：`txcmdsu_dbg_manual_mode_tx()` — `dbg_txcmd.c:43-96`

```
iwpriv ra0 set dbg_txcmd=txcmdsu-1-[Type]-[TxMode]-[Rate]-[BW]-[Nss]-[GI]-[HeLTF]-[ECC]-[STBC]
                                                                                          `── arg ──'
```

**代码摘要：**
1. **L54**：`sscanf(arg, "%d-%d-%d-%d-%d-%d-%d-%d-%d", ...)` 解析 9 个参数到局部变量
2. **L55-63**：填充 `sucmd`（`struct dbg_txcmdsu_cmd`）字段
3. **L65-78**：**异常路径** — `recv != 9` → 打印日志格式帮助，返回 `DBG_TXCMD_STATUS_FAIL`
4. **L80-82**：日志打印解析结果
5. **L84-90**：填充 `struct dbg_wmcu_request req`
   - `req.feature_id = ENUM_DBG_TXCMDSU`（100）
   - `req.type = ENUM_DBG_TXCMDSU_TXMODE`（100）
   - `req.len = sizeof(sucmd) + sizeof(wmtype)`（注意：多加了 sizeof(wmtype)=4，payload 却只指向 sucmd——**可能是个 bug，或者 wmtype 期望在 payload 前部？但 payload 指针只有 sucmd**）
   - `req.payload = (UCHAR *)&sucmd`
   - `req.resp_handle = NULL`
6. **L91-93**：`dbg_ut_wmcu_send(ad, &req)` → 成功与否都只打日志，**不处理失败**
7. **L95**：始终返回 `DBG_TXCMD_STATUS_OK`（**即使 sscanf 或 MCU 通信失败**）

**关键变量：**
| 变量 | 行号 | 说明 |
|---|---|---|
| `recv` | 48/54 | sscanf 成功匹配数，预期 9 |
| `sucmd` | 46/55-63 | `struct dbg_txcmdsu_cmd`，含 eType/ucTxMode/ucRate/... |

**[警告] 未检查返回值：** `dbg_ut_wmcu_send()` 的返回值只在 L91 比较，失败仅打日志，不沿 error 路径返回。

**[警告] 可疑问题：** L86 `req.len = sizeof(sucmd) + sizeof(wmtype)`，其中 `wmtype` 是 `UINT32`（4 字节），但 L87 `req.payload = (UCHAR *) &sucmd` 只指向 `sucmd`。MCU 端会读取 `req.len` 字节，这意味着 MCU 读取的内存可能超出了 `sucmd` 的范围（多读 4 字节栈垃圾）。

### 子链 4b：`txcmdsu_dbg_configure()` — `dbg_txcmd.c:98-155`

```
iwpriv ra0 set dbg_txcmd=txcmdsu-2-[Type]-[ValType]-[Val]
```

**代码摘要：**
1. **L109**：`sscanf(arg, "%d-%d-%d", ...)` 解析 3 个参数
2. **L111-113**：填充 `sucmd`（`struct _DBG_TXCMDSU_CMD_CFG`）
3. **L115-137**：**异常路径** — `recv != 3` → 打印详细的 ValType 帮助表（17 行日志），返回 `DBG_TXCMD_STATUS_FAIL`
4. **L139-140**：日志
5. **L142-148**：填充 request
   - `req.feature_id = ENUM_DBG_TXCMDSU`（100）
   - `req.type = ENUM_DBG_TXCMDSU_TRIG_CFG`（101）
   - `req.len = sizeof(sucmd)`
   - `req.resp_handle = NULL`
6. **L149-151**：`dbg_ut_wmcu_send()` — 失败只打日志
7. **L153**：始终返回 `DBG_TXCMD_STATUS_OK`

**关键变量：**
| 变量 | 行号 | 说明 |
|---|---|---|
| `type` | 104/109 | 对应 `ENUM_DBG_TXCMD_SU_CFG_TYPE` |
| `val_type` | 104/109 | 对应 `ENUM_DBG_TXCMD_SU_VAL_TYPE` |
| `sucmd` | 101/111-113 | `struct _DBG_TXCMDSU_CMD_CFG` |

**[警告] 未检查返回值：** 同上，`dbg_ut_wmcu_send` 失败无影响。

### 子链 4c：`txcmdsu_dbg_state_get()` — `dbg_txcmd.c:236-256`

```
iwpriv ra0 set dbg_txcmd=txcmdsu-3
```

**代码摘要：**
1. **L244-250**：填充 request
   - `req.len = 0; req.payload = NULL;`（无 payload）
   - `req.resp_len = sizeof(respon)` — 16 + 4*4 + 7*4 + 7*4 + 4*4 + 10*4 + 21*4 + 2 = approx 280 bytes
   - `req.resp = (UCHAR *) &respon` — 栈上缓冲区
   - `req.resp_handle = NULL`
2. **L251-253**：`dbg_ut_wmcu_send()` → 失败只打日志
3. **L254**：`txcmdsu_dbg_state_dump(&respon)` — **即使 MCU 通信失败也执行 dump，respion 内容是未初始化的栈数据**
4. **L255**：返回 `DBG_TXCMD_STATUS_OK`

**[警告] 安全性问题：** 若 `dbg_ut_wmcu_send` 失败，`respon` 的内容是栈上未初始化数据。`txcmdsu_dbg_state_dump` 会打印这些未初始化的值，可能泄露栈内存。

### 子链 4d：`txcmdsu_dbg_txctrl_get()` — `dbg_txcmd.c:325-397`

```
iwpriv ra0 set dbg_txcmd=txcmdsu-4-[Type]-[Addr]
```

**代码摘要：**
1. **L338**：`sscanf(arg, "%d-%x", &type, &addr)` — type 必选，addr 可选
2. **L340-344**：`recv < 1` → 打印用法，**不 return**（逻辑下沉，继续执行！可能是个 bug）
3. **L346**：`ctrl.eType = type`
4. **L348-352**：`os_alloc_mem_suspend(ad, &respon, 1600)` — 分配 1600 字节堆内存。失败则返回 `DBG_TXCMD_STATUS_FAIL`
5. **L353**：`os_zero_mem(respon, 1600)` — 清零
6. **L354-366**：`switch(type)` 设置 `resp_size`
   - `TXCMD_SU_CFG_TXDATA` (0) → `sizeof(struct _TXM_DBG_TXCMD_SU_TXDATA_REC)`
   - `TXCMD_SU_CFG_PROTECT` (1) → `sizeof(struct _TXM_DBG_TXCMD_SU_PROTECT_REC)`
   - `TXCMD_SU_CFG_TRIG` (2) → `sizeof(struct _TXM_DBG_TXCMD_SU_TRIG_REC)`
   - `TXCMD_SU_CFG_GLOBAL` (3) → `sizeof(struct _PFM_CTRL)` = 64 * sizeof(PFM_REC) = 64*20 = 1280
   - 其他值 → `resp_size = 0`（未初始化保留为 0！L332 虽初始化但 switch 无 default，可能保持 0）
7. **L369-375**：填充 request
   - `req.payload = (UCHAR *) &ctrl`
   - `req.resp_len = resp_size`
   - `req.resp = respon`
   - `req.resp_handle = NULL`
8. **L376-378**：`dbg_ut_wmcu_send()` → 失败只打日志
9. **L380-393**：`switch(type)` 调用对应的 dump 函数打印响应
   - type=0 → `txcmdsu_dbg_txdata_dump()`
   - type=1 → `txcmdsu_dbg_protect_dump()`
   - type=2 → `txcmdsu_dbg_trig_dump()`
   - type=3 → `txcmdsu_dbg_pfm_dump(respon, addr)`
10. **L394-395**：`if (respon) os_free_mem(respon)` — 释放内存
11. **L396**：返回 `DBG_TXCMD_STATUS_OK`

**关键变量：**
| 变量 | 行号 | 说明 |
|---|---|---|
| `respon` | 328 | 1600 字节堆缓冲区 |
| `resp_size` | 332 | switch 设置，无 default 分支时保持 0 |
| `ctrl` | 329 | `struct _DBG_TXCMDSU_CMD_GET_CTRL`，仅含 eType |

**[警告] 逻辑问题 L340-344：** `recv < 1` 时打印用法但不 return。这意味着 type 可能未被 sscanf 填充（栈垃圾值），然后 `ctrl.eType = type` 使用未初始化值往下执行。

**[警告] 未检查返回值：** `dbg_ut_wmcu_send` 失败后，resp 中的 dump 操作打印的是未初始化的堆内存。

---

## 调用链 5：MCU 命令发送 `dbg_ut_wmcu_send()` — `dbg_txcmd_framework.c:149-204`

这是整个模块到有源码的关键函数。

```c
INT32 dbg_ut_wmcu_send(struct _RTMP_ADAPTER *ad, struct dbg_wmcu_request *request)
```

### 类型定义

```c
// dbg_txcmd_framework.h:101-109
struct dbg_wmcu_request {
    UINT32 feature_id;
    UINT32 type;
    UINT32 len;
    UINT32 resp_len;
    UCHAR *payload;
    UCHAR *resp;
    void (*resp_handle)(struct cmd_msg *msg, char *data, UINT16 len);
};

// dbg_txcmd_framework.h:26-42
typedef struct GNU_PACKED _CMD_DBG_TXCMD_CTRL_EXT_T {
    UINT8  ucCmdVer;          // 0
    UINT8  aucPadding0[1];
    UINT16 u2CmdLen;          // cmd_len
    UINT32 u4FeatureIdx;      // request->feature_id
    UINT32 u4Type;            // request->type
    UINT32 u4Lth;             // request->len
    UINT8  u1cBuffer[0];      // flexible array member, payload 写入此
} CMD_DBG_TXCMD_CTRL_EXT_T;
```

### 代码摘要

1. **L155**：`cmd_len = sizeof(CMD_DBG_TXCMD_CTRL_EXT_T) + max(request->resp_len, request->len)` — 取 resp 和 len 较大的那个
2. **L161**：`os_alloc_mem(ad, &data, cmd_len)` — 分配线性的 tx 缓冲区
3. **L163-166**：**异常路径** — 分配失败 → `ret = NDIS_STATUS_RESOURCES; goto error;`
4. **L168**：`dbg_txcmd_req = (CMD_DBG_TXCMD_CTRL_EXT_T *)data`
5. **L169**：`msg = AndesAllocCmdMsg(ad, cmd_len)` — 分配 MCU 消息
6. **L171-174**：**异常路径** — msg 分配失败 → `ret = NDIS_STATUS_RESOURCES; goto error;`
7. **L176-186**：设置 CMD 属性
   - `SET_CMD_ATTR_MCU_DEST(attr, HOST2N9)` — 目标 N9 MCU
   - `SET_CMD_ATTR_TYPE(attr, EXT_CID)` — 扩展命令类型 (0xED)
   - `SET_CMD_ATTR_EXT_TYPE(attr, EXT_CMD_ID_DBG_TXCMD)` — 子类型 0xA2
   - `SET_CMD_ATTR_CTRL_FLAGS(attr, INIT_CMD_SET_AND_WAIT_RETRY_RSP)` — flags=0x0F
   - `SET_CMD_ATTR_RSP_WAIT_MS_TIME(attr, 10000)` — 10 秒超时
   - `SET_CMD_ATTR_RSP_EXPECT_SIZE(attr, request->resp_len + sizeof(CMD_DBG_TXCMD_CTRL_EXT_T))`
   - `SET_CMD_ATTR_RSP_WB_BUF_IN_CALBK(attr, request->resp)` — 响应写回此地址
   - **L183-186**：选择响应处理函数
     - `request->resp_handle != NULL` → 使用自定义处理函数
     - `request->resp_handle == NULL` → 使用**默认** `dbg_txcmd_ut_wmcu_resp`
8. **L187**：`AndesInitCmdMsg(msg, attr)` — 初始化 cmd_msg
9. **L188-193**：填充 `CMD_DBG_TXCMD_CTRL_EXT_T`
   - `u4FeatureIdx = cpu2le32(request->feature_id)`
   - `u4Type = cpu2le32(request->type)`
   - `u4Lth = cpu2le32(request->len)`
   - `u2CmdLen = cpu2le16(cmd_len)`
   - `ucCmdVer = 0`
   - `os_move_mem(dbg_txcmd_req->u1cBuffer, request->payload, request->len)` — 复制 payload
10. **L195**：`AndesAppendCmdMsg(msg, (char *)dbg_txcmd_req, cmd_len)` — 将数据附加到 msg
11. **L196**：`ret = chip_cmd_tx(ad, msg)` — **有源码**，发送到芯片 MCU
12. **L197-199**：`error` 标签：如果 `data` 非空，`os_free_mem(data)` — 释放 tx 缓冲区
13. **L200**：`DBG_TXCMD_LOG("ret,%d", ret)`
14. **L201-203**：返回值映射
    - `ret != NDIS_STATUS_SUCCESS` → `return DBG_TXCMD_STATUS_REQ_MCPU_FAIL`
    - 否则 → `return DBG_TXCMD_STATUS_OK`

### 关键变量

| 变量 | 行号 | 说明 |
|---|---|---|
| `data` | 153 | 分配的线性缓冲区 |
| `dbg_txcmd_req` | 154/168 | 指向 data，作为 CMD_DBG_TXCMD_CTRL_EXT_T 使用 |
| `msg` | 151/169 | Andes MCU 消息 |
| `attr` | 156 | 命令属性（栈上初始化为 {0}） |
| `cmd_len` | 155 | 总长度 = 头部 + max(len, resp_len) |

### 异常路径

| 条件 | 行号 | 行为 |
|---|---|---|
| `os_alloc_mem` 失败 | 163-166 | `ret = NDIS_STATUS_RESOURCES`，goto error |
| `AndesAllocCmdMsg` 失败 | 171-174 | `ret = NDIS_STATUS_RESOURCES`，goto error |
| chip_cmd_tx 失败 | 196/201 | 映射为 `DBG_TXCMD_STATUS_REQ_MCPU_FAIL` |
| 正常路径 | 202-203 | 返回 `DBG_TXCMD_STATUS_OK` |

**[警告] 注意 L197-199：** `error` 标签释放 `data` 但不释放 `msg`。当 `os_alloc_mem` 成功但 `AndesAllocCmdMsg` 失败时，`data` 被释放，但已分配的 `data` 在 `error` 处释放是正确的。但 `msg` 在 `AndesAllocCmdMsg` 后的失败路径（如 chip_cmd_tx 失败）中**不会在 error 标签释放**——`msg` 由 chip_cmd_tx 的调用者或 callee 负责释放，这部分在闭源侧。

---

## 调用链 6：默认 MCU 响应处理 `dbg_txcmd_ut_wmcu_resp()` — `dbg_txcmd_framework.c:137-144`

```c
static VOID dbg_txcmd_ut_wmcu_resp(struct cmd_msg *msg, char *data, UINT16 len)
```

**代码摘要：**
1. **L139**：`dbg_txcmd_res = (CMD_DBG_TXCMD_CTRL_EXT_T *) data` — 响应数据的起始地址
2. **L140**：`head_len = sizeof(CMD_DBG_TXCMD_CTRL_EXT_T)` — 头部大小
3. **L142**：`DBG_TXCMD_LOG("feature,%d&type,%d&len,%d", ...)` — 打印响应信息
4. **L143**：`os_move_mem(msg->attr.rsp.wb_buf_in_calbk, data + head_len, len - head_len)` — 将头部之后的 payload 复制到之前设置的回调缓冲区

**说明：**
- `msg->attr.rsp.wb_buf_in_calbk` 即 `SET_CMD_ATTR_RSP_WB_BUF_IN_CALBK` 设置的 `request->resp`
- 复制长度是 `len - head_len`，**如果 `len < head_len` 则下溢为巨大的无符号整数**，可能导致内存破坏

**[警告] 安全性问题 L143：** `len` 是 MCU 返回的实际数据长度。若 MCU 返回异常（`len < sizeof(CMD_DBG_TXCMD_CTRL_EXT_T)`），`len - head_len` 会下溢。这是一个潜在的**整数下溢漏洞**。

---

## 调用链 7：Framework 退出 `dbg_txcmd_framework_exit()` — `dbg_txcmd_framework.c:65-71`

```c
VOID dbg_txcmd_framework_exit(struct _RTMP_ADAPTER *ad,
                               struct dbg_txcmd_framework *dbg_txcmd_ctrl)
```

**代码摘要：**
1. **L67**：`DlListInit(&dbg_txcmd_ctrl->dbg_txcmd_head)` — 重置链表（不释放 entry！）
2. **L69**：`os_free_mem(dbg_txcmd_ctrl)` — 释放 framework 内存
3. **L70**：`ad->dbg_txcmd_ctrl = NULL` — 防止悬空指针

**[警告] 注意 L67：** `DlListInit` 只是将链表头指向自身。已注册的 feature entry（如 `txcmdsu_dbg`）的 list 节点**未被删除或清理**，只是从链表中脱离。因为这些 entry 是 `static` 变量，不被释放，所以不会造成内存泄漏。但若后续有动态注册的 entry，会造成**泄漏**。

---

## 辅助 Dump 函数（dbg_txcmd.c）

| 函数 | 行号 | 说明 |
|---|---|---|
| `txcmdsu_dbg_state_dump` | 158-234 | 打印状态统计，含 bit-field OMI 解析（L171: `le2cpu16` 转换） |
| `txcmdsu_dbg_rate_dump` | 258-263 | 打印速率信息（5 行） |
| `txcmdsu_dbg_txdata_dump` | 265-274 | 打印 TXDATA 记录，调用 rate_dump |
| `txcmdsu_dbg_trig_dump` | 276-291 | 打印 Trigger 记录（13 行），调用 rate_dump |
| `txcmdsu_dbg_protect_dump` | 319-323 | 打印 Protect 记录，调用 rate_dump |
| `txcmdsu_dbg_pfm_rec_dump` | 293-302 | 打印单个 PFM 记录（`printk` 而非 `DBG_TXCMD_LOG`！） |
| `txcmdsu_dbg_pfm_dump` | 304-317 | 遍历 PFM 记录，按 addr 过滤 |

**[警告] `txcmdsu_dbg_pfm_rec_dump` L293-302：** 使用 `printk` 而非模块的 `DBG_TXCMD_LOG` 宏，输出格式不一致（无 `[DBG_TXCMD]` 前缀）。另外 L297 `if (rec->fUse == TRUE)` 使用 `== TRUE` 而非 `if (rec->fUse)`——后者更安全。

---

## 外部依赖全表

### 头文件依赖

| 头文件 | 路径 | 提供内容 |
|---|---|---|
| `rt_config.h` | `include/rt_config.h` | 顶级配置头，包含所有 OS 抽象和类型定义 |
| `dbg_txcmd.h` | `common/dbg_txcmd/include/dbg_txcmd.h` | txcmdsu 特有枚举、结构体、统计结构 |
| `dbg_txcmd_framework.h` | `common/dbg_txcmd/include/dbg_txcmd_framework.h` | framework 结构体、`dbg_wmcu_request`、`CMD_DBG_TXCMD_CTRL_EXT_T`、`dbg_txcmd_fun` 类型、`DBG_TXCMD_LOG` 宏 |
| `dbg_txcmd_export.h` | `common/dbg_txcmd/include/dbg_txcmd_export.h` | `dbg_txcmd_feature_search`、`dbg_txcmd_framework_exit` 声明 |
| `andes_core.h` | `include/mcu/andes_core.h` | `AndesAllocCmdMsg`、`AndesInitCmdMsg`、`AndesAppendCmdMsg`、`MCU_CTRL` |
| `mt_cmd.h` | `include/mcu/mt_cmd.h` | `struct cmd_msg`、`CMD_ATTRIBUTE`、`SET_CMD_ATTR_*` 宏、`EXT_CID`、`EXT_CMD_ID_DBG_TXCMD`、`HOST2N9`、`INIT_CMD_SET_AND_WAIT_RETRY_RSP` |
| `link_list.h` | `include/common/link_list.h` | `DL_LIST` 双向链表、`DlListInit/Add/Del/ForEach` |
| `mt_os_util.h` | `include/common/mt_os_util.h` | `os_alloc_mem`、`os_free_mem`、`os_zero_mem`、`os_move_mem` |
| `rt_os_util.h` | `include/os/rt_os_util.h` | `os_alloc_mem_suspend` |
| `rtmp_comm.h` | `include/rtmp_comm.h` | `cpu2le32`、`le2cpu32`、`cpu2le16`、`le2cpu16`、`SWAP32`、`SWAP16` |
| `cmm_chip.h` | `include/hw_ctrl/cmm_chip.h` | `chip_cmd_tx` — **有源码** |
| `rt_none.h` | `include/os/rt_none.h` | `simple_strtol`、`strsep`、`NDIS_STATUS_SUCCESS` / `NDIS_STATUS_RESOURCES` |
| `rtmp.h` | `include/rtmp.h` | `get_wdev_by_ioctl_idx_and_iftype` |
| `rt_linux.h` | `include/os/rt_linux.h` | `struct os_cookie`（含 `ioctl_if`、`ioctl_if_type`） |

### 有源码标识

以下函数/宏在本模块只有**声明/调用**，实现在MCU 命令层（有源码）（未提供的二进制/源码）：

| 符号 | 声明位置 | 说明 |
|---|---|---|
| `chip_cmd_tx()` | `cmm_chip.h:1586` | 芯片层命令发送，直接与 N9 MCU 通信 |
| `AndesAllocCmdMsg()` | `andes_core.h:202` | 分配 Andes MCU 命令消息 |
| `AndesInitCmdMsg()` | `andes_core.h:203` | 初始化 cmd_msg |
| `AndesAppendCmdMsg()` | `andes_core.h:205` | 向 cmd_msg 追加数据 |
| `os_alloc_mem()` | `mt_os_util.h:22` | 内存分配（封装 `kmalloc`） |
| `os_alloc_mem_suspend()` | `rt_os_util.h:58` | 可睡眠的内存分配 |
| `os_free_mem()` | `mt_os_util.h:28` | 内存释放 |
| `os_zero_mem()` | `mt_os_util.h:39` | 内存清零（`memset`） |
| `os_move_mem()` | `mt_os_util.h:44` | 内存拷贝（`memcpy`） |
| `get_wdev_by_ioctl_idx_and_iftype()` | `rtmp.h:12650` | 根据 ioctl 索引获取 wifi_dev |
| `simple_strtol()` | `rt_none.h:172` | 字符串转 long（封装 `simple_strtol`） |
| `strsep()` | `rt_none.h:285` | 字符串分割 |

---

## 条件编译表

| 宏 | 位置 | 影响 | 未选分支 |
|---|---|---|---|
| `CONFIG_WIFI_DBG_TXCMD` | `sta_cfg.c:524` / `ap_cfg.c:2348` | 控制 ioctl 跳转表是否注册 `dbg_txcmd` | 未定义时整个模块不可达 |
| `CFG_BIG_ENDIAN` | `rtmp_comm.h:188-195` | 控制 `le2cpu`/`cpu2le` 宏定义：大端 → SWAP，小端 → 恒等 | 小端路径（`#else` L203-210），实际运行在 little-endian |
| `COMPOS_WIN` | `link_list.h:149` | 控制 `DlListEntry` 宏的 `FIELD_OFFSET` vs `offsetof` | Linux 走 `#else` |
| `WIFI_UNIFIED_COMMAND` | `mt_cmd.h:278-287` | `SET_CMD_ATTR_RSP_HANDLER` 是否额外设置 `to_handler` | 未定义时走简单路径 |
| `LED_CONTROL_SUPPORT` | `andes_core.h:162-190` | 定义 LED_ENHANCE union | 不影响本模块逻辑 |
| `WF_RESET_SUPPORT` | `andes_core.h:194-196` | AndesStatusCheck 声明 | 本模块未使用 |
| `LINUX` | `andes_core.h:32-36` | 选择 Linux 的 tasklet 类型 | 不影响本模块 |

---

## 函数指针表

| 指针定义位置 | 类型 | 赋值/使用 |
|---|---|---|
| `dbg_txcmd_framework.h:92` | `dbg_txcmd_fun` | `INT (*)(struct _RTMP_ADAPTER *, struct wifi_dev *, RTMP_STRING *)` |
| `dbg_txcmd.c:399-404` | `txcmdsu_table[]` | 4 个 feature 函数 |
| `dbg_txcmd.c:406-410` | `txcmdsu_dbg.dbg_txcmd_table` | 指向 `txcmdsu_table` |
| `dbg_txcmd_framework.c:108` | `entry->dbg_txcmd_table[test_id-1]` | 调用点 |
| `dbg_txcmd_framework.h:108` | `resp_handle` | `struct dbg_wmcu_request` 中的回调函数指针 |
| `mt_cmd.h:53` | `MSG_RSP_HANDLER` | `VOID (*)(struct cmd_msg *, char *, UINT16)` |
| `mt_cmd.h:423` | `RSP_PARAM.handler` | 在 `SET_CMD_ATTR_RSP_HANDLER` 中设置 |
| `mt_cmd.h:424` | `RSP_PARAM.to_handler` | 在 `WIFI_UNIFIED_COMMAND` 分支设置 |

---

## 未检查返回值表

| 调用点 | 行号 | 函数 | 返回值 | 后果 |
|---|---|---|---|---|
| `dbg_txcmd_feature_search` | 88 | `dbg_txcmd_framework_init` | `INT`（0 或 error code） | Init 失败后靠后文 NULL 判空兜底 |
| `dbg_txcmd.c` 4 个 feature 函数 | 91, 149, 251, 376 | `dbg_ut_wmcu_send` | `INT32` | 失败只打日志，函数继续执行返回 OK |
| `sta_cfg.c:525` / `ap_cfg.c:2349` | — | `dbg_txcmd_feature_search` | `INT` | ioctl 层不检查返回值 |
| `dbg_txcmd_feature_register` | 122 | `DlListAdd` | `void` | 无返回值，无错误 |
| `txcmdsu_dbg_pfm_dump` | 313 | `txcmdsu_dbg_pfm_rec_dump` | void | 无 |

---

## 静默错误表

| 场景 | 位置 | 行为 |
|---|---|---|
| `dbg_ut_wmcu_send` 内部 alloc 失败 | `163-166` | goto error 后打印 "ret,%d" 日志，返回 `DBG_TXCMD_STATUS_REQ_MCPU_FAIL` |
| 但 caller 不传播错误 | L91, 149, 251, 376 | 只打 "result,fail" 日志，继续执行 |
| `txcmdsu_dbg_state_get` MCU 失败后 dump | L251-254 | 在 MCU 通信失败后 dump 未初始化的栈数据 |
| `txcmdsu_dbg_manual_mode_tx` payload len 不一致 | L86-87 | `len` 包含 `sizeof(wmtype)` 但 payload 不包含，MCU 端可能读到垃圾 |
| `recv < 1` 不 return | L340-344 | `txcmdsu_dbg_txctrl_get` 中使用未初始化的 `type` 继续执行 |
| `switch` 无 default 分支 | L354-366, L380-393 | 非法 `type` 值导致 `resp_size` 保持 0 或未初始化 |
| MCU 响应 < header 大小 | L143 | `len - head_len` 整数下溢为巨大正数，`os_move_mem` 可能破坏内存 |

---

## 数据结构关系图

```
struct _RTMP_ADAPTER (ad)
├── OS_Cookie ─────────→ struct os_cookie { ioctl_if, ioctl_if_type, ... }
├── dbg_txcmd_ctrl ────→ struct dbg_txcmd_framework {
│                           dbg_txcmd_head (DL_LIST) ──→ entry.list ──→ entry.list ──→ ...
│                           ad ──────────────────────────────────────────→ 回指 ad
│                           notify_table[...]
│                       }
│
struct dbg_txcmd_feature_entry {
    .list (DL_LIST)           链表节点
    .feature_name[32]         "txcmdsu"
    .dbg_txcmd_cnt            4
    .dbg_txcmd_table ───────→ txcmdsu_table[] (dbg_txcmd_fun [])
                                ├── txcmdsu_dbg_manual_mode_tx
                                ├── txcmdsu_dbg_configure
                                ├── txcmdsu_dbg_state_get
                                └── txcmdsu_dbg_txctrl_get
}

struct dbg_wmcu_request (栈上临时构造)
    ├── feature_id           ENUM_DBG_TXCMDSU (=100)
    ├── type                 100/101/200/201
    ├── len
    ├── payload              → 指向 feature 专属结构体
    ├── resp_len
    ├── resp                 → 指向响应缓冲区
    └── resp_handle          NULL 或自定义

CMD_DBG_TXCMD_CTRL_EXT_T (线性的 on-wire 格式)
    ├── ucCmdVer             0
    ├── u2CmdLen             cmd_len
    ├── u4FeatureIdx         cpu2le32(feature_id)
    ├── u4Type               cpu2le32(type)
    ├── u4Lth                cpu2le32(len)
    └── u1cBuffer[0]         payload →
```

---

## 总结

### 调用链条数：7 条
1. `ioctl` → `dbg_txcmd_feature_search`（入口分发）
2. `dbg_txcmd_feature_search` → `dbg_txcmd_framework_init`（懒初始化）
3. `dbg_txcmd_framework_init` → `txcmdsu_dbg_init` → `dbg_txcmd_feature_register`（feature 注册）
4a-d. `dbg_txcmd_feature_search` → 四个 feature 函数（功能分发）
5. feature 函数 → `dbg_ut_wmcu_send` → `chip_cmd_tx`（MCU 通信，有源码）
6. MCU 响应 → `dbg_txcmd_ut_wmcu_resp`（默认响应处理）
7. `dbg_txcmd_framework_exit`（框架退出）

### 涉及文件：15 个
被测 2 个 + 头文件 12 个 + MCU 命令层（有源码）（声明可见，实现未提供）

### 数据库枚举常量
- `ENUM_DBG_TXCMDSU_TYPE_T`（feature_id=100）：`TXMODE=100`, `TRIG_CFG=101`, `STAT=200`, `TXCTRL=201`
- `ENUM_DBG_TXCMD_SU_CFG_TYPE`：`TXDATA=0`, `PROTECT=1`, `TRIG=2`, `GLOBAL=3`
- `ENUM_DBG_TXCMD_SU_VAL_TYPE`：`PROTECT_EN=0` 到 `TRIG_TX_INTERNAL=16`
- `ENUM_DBG_WH_TXCMD_TYPE_T`：`MU_TRIG_DATA=0` 到 `SW_PKT=6`
- `ENUM_DBG_CMDRPT_TYPE_T`：`SPL=0`, `TXDATA=1`, `TXTRIG=2`, `RXRPT=3`
- 等等（详见 `dbg_txcmd.h`）

### 边界标记
- `chip_cmd_tx()`：最终有源码，命令经 N9 MCU 到 Wi-Fi 固件
- `os_alloc_mem()` / `os_free_mem()` / `os_alloc_mem_suspend()`：OS 抽象层边界，封装 Linux kmalloc/kfree
- `AndesAllocCmdMsg()` / `AndesInitCmdMsg()` / `AndesAppendCmdMsg()`：Andes MCU 消息层边界

### 关键安全问题
1. **`dbg_txcmd_ut_wmcu_resp` 整数下溢**（L143）：MCU 响应 `len < head_len` 时 `os_move_mem` 复制巨大长度
2. **`txcmdsu_dbg_manual_mode_tx` payload len 不一致**（L86）：`req.len` 比 payload 多 4 字节
3. **`txcmdsu_dbg_txctrl_get` 输入验证不完整**（L340-344）：sscanf 失败后不 return
4. **`txcmdsu_dbg_state_get` MCU 失败后 dump 未初始化栈**（L251-254）
5. **MCU 错误被忽略**：所有 caller 对 `dbg_ut_wmcu_send` 返回值仅打日志，不终止处理

### 其他模块
- `sta_cfg.c` / `ap_cfg.c`：ioctl 入口注册
- `mcu/andes_core.h` / `mcu/mt_cmd.h`：Andes MCU 命令基础设施
- `hw_ctrl/cmm_chip.h`：`chip_cmd_tx` 声明
- `common/link_list.h`：双向链表操作
- `os/rt_linux.h` / `os/rt_none.h`：OS 抽象层
