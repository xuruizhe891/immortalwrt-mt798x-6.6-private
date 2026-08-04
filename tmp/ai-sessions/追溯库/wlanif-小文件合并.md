# `wlan_event.c` 小文件合并分析

## 基本信息

| 项目 | 内容 |
|---|---|
| 文件路径 | `package/mtk/drivers/mt_wifi7/src/mt_wifi/wlanif/wlan_event.c` |
| 行数 | 177 行 |
| 函数数 | 2（`_checksum` 静态辅助 + `wlan_eventIndicate` 导出） |
| License | TP-LINK Technologies (2011) + MTK 调整 (2014) |
| 原始来源 | TPWD (TP-LINK Wireless Driver)，后移植到 MTK 驱动框架 |

## 文件内容分析

### 代码结构

```c
static UINT16 _checksum(UINT16 *buf, UINT32 len)
```
- 标准 IP 校验和计算（RFC 1071），32 位累加 → 回卷 → 取反
- 函数级：局部 `static`，仅在 `wlan_eventIndicate` 内使用
- 候选状态：**可内联或移至公共 util 函数**

```c
STATUS wlan_eventIndicate(void *pAdSrc, void *wdevSrc, UINT8 *macaddr,
                          UINT32 msg, UINT8 *data, UINT32 len)
```
- 功能：将驱动内部事件打包成 Ethernet/IP/UDP 帧，通过 Rx 路径投递到 `wlanApp`
- 封包结构：`eth_hdr | ip_hdr | udp_hdr | wlan_event_msg | [data]`
- 关键逻辑：
  1. 根据 `wdev->PhyMode`（2G/5G）遍历 VAP 单元查找匹配 `func_idx`
  2. 缓存 `lanMac`（通过 `macGet(OS_LAN_UNIT)` 获取一次）
  3. 构造各层头 + 事件消息体
  4. 通过 `RtmpVxNetTupleGet` 申请 NetBuf，`END_RCV_RTN_CALL` 递交给对应 VAP 的 `if_dev`
- 导出符号：通过 `wlan_headers.h` / `rt_config.h` 对外暴露

### 依赖关系

| 依赖类型 | 具体符号 / 头文件 | 归属 |
|---|---|---|
| 直接包含 | `wlanif/wlan_headers.h` | wlanif 自身统一头 |
| 直接包含 | `rt_config.h` | mt_wifi 主配置头 |
| 类型使用 | `RTMP_ADAPTER`, `wifi_dev` | mt_wifi 核心类型 |
| 类型使用 | `NDIS_PACKET`, `M_BLK_ID` | NetBuf 抽象层 |
| 类型使用 | `ethernet_header`, `ip_header`, `udp_header` | 协议头定义 |
| 宏/常量 | `MAGIC_HI`, `MAGIC_LO`, `OS_EVENT_PORT` | 事件协议常量 |
| 功能调用 | `RtmpVxNetTupleGet`, `END_RCV_RTN_CALL` | NetBuf/分发体系 |
| 功能调用 | `macGet(OS_LAN_UNIT)` | MAC 地址获取 |
| 分配/拷贝 | `OS_MALLOC`, `OS_FREE`, `OS_MEMCPY`, `OS_MEMZERO` | OS 抽象层 |

### 耦合度分析

- **内聚性**：高。文件只做「构造事件帧并发送」这一件事，功能边界清晰。
- **外部依赖**：深。`RTMP_ADAPTER`, `wifi_dev`, `NET_DEV` 等都是 mt_wifi 核心结构，依赖链很长，无法独立抽取。
- **对 wlanif 内其它文件的引用**：无。只通过 `wlanif/wlan_headers.h` 间接引用其他 wlanif 头。
- **调用方**：预期由 wlanif 上层或 mt_wifi 事件处理逻辑调用，非 wlanif 内部自用。

## 合并建议

### 方案 A：合并到 `wlan_util.c` 或 `wlan_util_common.c`（推荐）

**理由**：
- `_checksum` 是通用函数，若当前 wlanif 已有 checksum 实现则直接删除，否则可并入公共 util。
- `wlan_eventIndicate` 是「构造 + 发送」类函数，语义上属于工具性导出，与 util 层定位一致。
- 已有 `wlan_util.c` / `wlan_util_common.c` 等文件承载相似角色的函数（单文件多函数，小函数集合）。

**影响**：
- 移除 `#include "rt_config.h"` 的间接包含 → 需要确认目标文件已包含。
- 需要在 `wlan_headers.h` 或对应头文件补充函数声明（如已存在则免）。

### 方案 B：合并到 `wlan_app.c` 或 `wlan_ioctl.c`

**理由**：
- `wlan_eventIndicate` 的调用者若集中在 APP/IOCTL 层，则直接合并到调用方可以减少一次跨文件符号引用。
- 风险：`wlan_app.c` 或 `wlan_ioctl.c` 通常体量较大（>500 行），合并后进一步膨胀。

### 方案 C：保持独立

**理由**：
- 函数功能独立且边界清晰，作为一个单独文件方便追踪原始 TP-LINK 版权。
- 177 行规模本身在可接受范围内（低于常见 300 行阈值）。
- 合并并不能减少依赖或消除符号暴露，实质收益有限。

## 建议优先级

1. **首选方案 A**（合并到 `wlan_util.c`）—— 减少文件数的同时功能归类合理，版权声明可保留在合并后的文件头部。
2. 次选方案 C —— 如果项目已有 30+ 文件且合并优先级更低，保持独立不增加出错风险。
3. 不推荐方案 B —— 会导致目标文件膨胀，且语义归类混乱。

## 操作步骤（按方案 A）

1. 确认目标文件：`ls package/mtk/drivers/mt_wifi7/src/mt_wifi/wlanif/wlan_util*.c`
2. 将 `_checksum` 挪至文件静态区；若已有 checksum 函数则删除本文件定义
3. 将 `wlan_eventIndicate` 函数体追加到目标文件
4. 在 `wlan_headers.h` 补充 `extern STATUS wlan_eventIndicate(...)` 声明
5. 删除 `wlan_event.c` 源文件
6. 检查 `Makefile` 或 `Kbuild` 移除 `wlan_event.o` 编译项
7. 编译验证

## 备注

- `wlan_event.c` 是 TP-LINK 原始代码移植，版权声明为 GPL（根据 Linux 内核驱动惯例），合并时需保留版权头。
- `_checksum` 函数与 Linux 内核标准 `ip_compute_csum` / `ip_fast_csum` 功能重叠，可以考虑直接替换为内核 API，以消除自定义实现。
- 事件帧中的 `MAGIC_HI` / `MAGIC_LO` / `OS_EVENT_PORT` 定义为外部头文件，合并不影响。
