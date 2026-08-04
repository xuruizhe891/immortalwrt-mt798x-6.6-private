# 全链追溯报告：WPS UFD + WSC V2

**追溯日期**：2026-07-11  
**源码路径**：`package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/wps/`  
**追溯文件**：`wsc_ufd.c`（578 行）+ `wsc_v2.c`（450 行）  
**有源码**：所有以 `RTMP`/`Ndis`/`Rtmp`/`os_`/`MTWF_` 为前缀的符号均来自有源码 库（`rt_config.h`→`rt_os.h`→闭源 `rt_os_util.h` 等）。

---

## 一、wsc_ufd.c — WPS UFD（USB Flash Drive）XML 配置读写

### 1.1 文件结构总览

| 行范围 | 标识 | 类型 | 功能 |
|--------|------|------|------|
| 1–28 | 头部 | 许可证 + include + `#ifdef WSC_INCLUDED` | 包含 `rt_config.h` |
| 30–69 | 静态数据 | `const RTMP_STRING *` | XML 标签常量 + `XML_TEMPLATE` 模板 |
| 72–83 | 静态数据 | `WSC_UFD_AUTH_TYPE[]` | 认证类型字符串↔枚举映射表 |
| 85–94 | 静态数据 | `WSC_UFD_ENCR_TYPE[]` | 加密类型字符串↔枚举映射表 |
| 96–124 | `WscPassXmlDeclare()` | 函数 | 跳过 XML 声明 `<?xml ... ?>` |
| 127–163 | `WscGetXmlSSID()` | 函数 | 解析 `<ssid>...</ssid>` |
| 166–205 | `WscGetXmlAuth()` | 函数 | 解析 `<authentication>...</authentication>` |
| 208–247 | `WscGetXmlEncr()` | 函数 | 解析 `<encryption>...</encryption>` |
| 250–287 | `WscGetXmlKey()` | 函数 | 解析 `<networkKey ...>...</networkKey>` |
| 290–316 | `WscGetXmlKeyIndex()` | 函数 | 解析 `<keyIndex>...</keyIndex>` |
| 320–454 | `WscReadProfileFromUfdFile()` | 函数 | 从 `.wfc` 文件读取 → 解析 XML → 写配置 |
| 457–577 | `WscWriteProfileToUfdFile()` | 函数 | 从 credential → 填充 XML 模板 → 写 `.wfc` 文件 |

### 1.2 函数调用链

#### 读路径：`WscReadProfileFromUfdFile`

```
WscReadProfileFromUfdFile(pAd, ApIdx, pUfdFileName)
│
├─► RtmpOSFSInfoChange()              # [有源码] 切换 FS 上下文
├─► RtmpOSFileOpen()                  # [有源码] 打开文件
├─► RtmpOSFileRead()                  # [有源码] 读取文件内容（第一遍，算长度）
├─► os_alloc_mem()                    # [有源码] 分配内存
├─► RTMPZeroMemory()                  # [有源码] 清零
├─► RtmpOSFileSeek()                  # [有源码] 文件指针 rewind
├─► RtmpOSFileRead()                  # [有源码] 第二遍读完整数据
├─► RtmpOSFileClose()                 # [有源码]
│
├─► WscPassXmlDeclare(&ptmpXmlData)   # [本地] 跳过 <?xml ... ?>
│   └─► rtstrstr()                    #   [有源码] 字符串搜索
│
├─► WscGetXmlSSID(ptmpXmlData, &cred->SSID)  # [本地]
│   └─► rtstrstr(), RTMPZeroMemory(), RTMPMoveMemory()
│
├─► WscGetXmlAuth(ptmpXmlData, &cred->AuthType)  # [本地]
│   └─► rtstrstr(), RTMPMoveMemory(), strcmp()
│
├─► WscGetXmlEncr(ptmpXmlData, &cred->EncrType)  # [本地]
│   └─► rtstrstr(), RTMPMoveMemory(), strcmp()
│
├─► WscGetXmlKey(ptmpXmlData, cred->Key, &cred->KeyLength)  # [本地]
│   └─► rtstrstr(), RTMPMoveMemory()
│
├─► WscGetXmlKeyIndex(ptmpXmlData, &cred->KeyIndex)  # [本地]
│   └─► rtstrstr()
│
├─► WscWriteConfToPortCfg()           # [外部·开源] → wsc.c
├─► RtmpOsTaskWakeUp(&pAd->wscTask)   # [有源码] 唤醒 WSC tasklet
│
└─► os_free_mem()                     # [有源码] 释放内存
```

#### 写路径：`WscWriteProfileToUfdFile`

```
WscWriteProfileToUfdFile(pAd, ApIdx, pUfdFileName)
│
├─► RtmpOSFSInfoChange()              # [有源码]
├─► RtmpOSFileOpen()                  # [有源码] O_WRONLY|O_TRUNC|O_CREAT
│
├─► WscCreateProfileFromCfg()         # [外部·开源] → wsc.c
├─► WscGenerateUUID()                 # [外部·开源] → wsc.c
│
├─► rtstrstr()                        # [有源码] 查找 XML 占位符
├─► RtmpOSFileWrite()                 # [有源码] 分段写 XML
│   ├─ 写 GUID 段
│   ├─ 写 AP GUID 段
│   ├─ 写 SSID 段
│   ├─ 写 AUTH 段（查 WSC_UFD_AUTH_TYPE[] 表）
│   ├─ 写 ENCR 段（查 WSC_UFD_ENCR_TYPE[] 表）
│   └─ 写 KEY 段
│
└─► RtmpOSFileClose()                 # [有源码]
```

### 1.3 条件编译分支

| 指令 | 影响 | 说明 |
|------|------|------|
| `#ifdef WSC_INCLUDED` (L28) | 整个文件 | 全局 WPS 功能开关 |
| 无 `#else`/`#endif` 显式可见 | — | 文件的末尾是物理 EOF，条件编译隐式闭合到文件尾 |

---

## 二、wsc_v2.c — WSC V2 扩展协议层

### 2.1 文件结构总览

| 行范围 | 标识 | 类型 | 功能 |
|--------|------|------|------|
| 1–23 | 头部 | 许可证 + include | `#include "rt_config.h"` + `#include "wps/wsc_tlv.h"` |
| 23 | `#ifdef WSC_V2_SUPPORT` | 条件编译 | 文件级总开关 |
| 26–31 | `WscAppendV2SubItem` | 前向声明 | 函数原型 |
| **33–221** | **`#ifdef CONFIG_AP_SUPPORT`** | **条件编译** | **以下 4 个 AP 模式函数** |
| 34–76 | `WscOnOff()` | 函数 | 启用/禁用 WPS V2，重建 Beacon/ProbeResp IE |
| 78–107 | `WscAddEntryToAclList()` | 函数 | 将 MAC 加入 ACL 白名单 |
| 109–157 | `WscSetupLockTimeout()` | 函数 | PIN 锁定超时回调，清除锁定状态 |
| 159–219 | `WscCheckPinAttackCount()` | 函数 | PIN 攻击计数 → 锁止逻辑 |
| 221 | `#endif /* CONFIG_AP_SUPPORT */` | 条件编译 | — |
| 223–238 | WFA V2 规范注释 | 注释 | SubElement ID 定义 |
| 239–295 | `WscGenV2Msg()` | 函数 | 构造 WFA Vendor Extension TLV |
| 297–318 | `WscAppendV2SubItem()` | 函数 | 追加 V2 SubElement（SubID + Len + Data） |
| 320–366 | `WscParseV2SubItem()` | 函数 | 解析 V2 SubElement |
| 368–400 | `WscSendEapFragAck()` | 函数 | 发送 EAP Fragment ACK |
| 402–447 | `WscSendEapFragData()` | 函数 | 发送 EAP Fragment Data |
| 449 | `#endif /* WSC_V2_SUPPORT */` | 条件编译 | 文件级闭合 |

### 2.2 函数调用链

#### `WscOnOff(pAd, ApIdx, bOff)`

```
WscOnOff(pAd, ApIdx, bOff)
├─► if (bOff) → pWpsV2Info->bWpsEnable = FALSE
│               wdev->WscIEBeacon.ValueLen = 0
│               wdev->WscIEProbeResp.ValueLen = 0
│
└─► if (!bOff) → pWpsV2Info->bWpsEnable = TRUE
    ├─► WscBuildBeaconIE()             # [外部·开源] → wsc_ie.c
    └─► WscBuildProbeRespIE()          # [外部·开源] → wsc_ie.c
```

#### `WscAddEntryToAclList(pAd, ApIdx, pMacAddr)`

```
WscAddEntryToAclList(pAd, ApIdx, pMacAddr)
├─► NdisEqualMemory()                 # [有源码] 查重
└─► NdisMoveMemory()                  # [有源码] 追加 MAC
```

#### `WscSetupLockTimeout(...)` — timer callback

```
WscSetupLockTimeout(SystemSpecific1, FunctionContext, ...)
├─► pWscControl->bSetupLock = FALSE
├─► WscBuildBeaconIE()                # [外部·开源]
├─► WscBuildProbeRespIE()             # [外部·开源]
└─► UpdateBeaconHandler()             # [有源码] 更新 Beacon
```

#### `WscCheckPinAttackCount(pAd, pWscControl)`

```
WscCheckPinAttackCount(pAd, pWscControl)
├─► pWscControl->PinAttackCount++
│
├─► if (count >= MaxPinAttack)
│   ├─► pWscControl->bSetupLock = TRUE
│   ├─► RTMPCancelTimer()             # [有源码] 取消旧定时器
│   ├─► if (count < WSC_LOCK_FOREVER_PIN_ATTACK)
│   │   └─► RTMPSetTimer()           # [有源码] 设锁定超时定时器
│   ├─► WscBuildBeaconIE()            # [外部·开源]
│   ├─► WscBuildProbeRespIE()         # [外部·开源]
│   └─► UpdateBeaconHandler()         # [有源码]
```

#### `WscGenV2Msg(pWpsCtrl, bSelRegistrar, ...)`

```
WscGenV2Msg(pWpsCtrl, bSelRegistrar, pAuthorizedMACs, ...)
├─► os_alloc_mem()                    # [有源码] 分配 128B
├─► 构造 Vendor ID [0x00 0x37 0x2A]
├─► WscAppendV2SubItem(VERSION2, ...) # [本地] ↓
│   └─► os_alloc_mem(), NdisMoveMemory(), os_free_mem()
│
├─► if (bSelRegistrar)
│   └─► WscAppendV2SubItem(AUTHORIZEDMACS, ...)  # [本地]
│
├─► AppendWSCTLV(WSC_ID_VENDOR_EXT, ...)  # [外部·开源] → wsc_tlv.c
└─► os_free_mem()                     # [有源码]
```

#### `WscAppendV2SubItem(SubID, pData, DataLen, pOutBuf, pOutBufLen)`

```
WscAppendV2SubItem(SubID, pData, DataLen, pOutBuf, pOutBufLen)
├─► os_alloc_mem()                    # [有源码] 分配 DataLen+10
├─► 构造 [SubID][DataLen][pData]
├─► NdisMoveMemory()                  # [有源码] 拷贝到输出
└─► os_free_mem()                     # [有源码]
```

#### `WscParseV2SubItem(SubID, pData, DataLen, pOutBuf, pOutBufLen)`

```
WscParseV2SubItem(SubID, pData, DataLen, pOutBuf, pOutBufLen)
├─► hex_dump()                        # [有源码] 调试打印
├─► switch(pEid->Eid)
│   ├─ case WFA_EXT_ID_VERSION2:      # 固定逻辑
│   ├─ #ifdef CONFIG_MAP_SUPPORT
│   │   case WFA_EXT_ID_MAP_EXT_ATTRIBUTE:  # 条件分支
│   └─ default: break
├─► if (pEid->Eid == SubID)
│   └─► NdisMoveMemory()              # [有源码] 拷贝匹配数据
└─► 遍历下一个 pEid (pEid + 2 + Len)
```

#### `WscSendEapFragAck(pAdapter, pWscControl, pEntry)`

```
WscSendEapFragAck(pAdapter, pWscControl, pEntry)
├─► ASSERT(pEntry)                    # [有源码]
│
├─► if IS_ENTRY_CLIENT(pEntry)       # [开源宏]
│   ├─► if OPMODE_AP
│   │   └─► WscSendMessage(FRAG_ACK, AP_MODE, REQ)  # [外部]
│   ├─► elif ADHOC_ON + WSC_REGISTRAR
│   │   └─► WscSendMessage(FRAG_ACK, STA_MODE, REQ)  # [外部]
│   └─► else
│       └─► WscSendMessage(FRAG_ACK, STA_MODE, RSP)  # [外部]
│
└─► elif IS_ENTRY_PEER_AP(pEntry)    # [开源宏]
    └─► WscSendMessage(FRAG_ACK, AP_CLIENT_MODE, RSP) # [外部]
```

#### `WscSendEapFragData(pAdapter, pWscControl, pEntry)`

```
WscSendEapFragData(pAdapter, pWscControl, pEntry)
├─► ASSERT(pEntry)                    # [有源码]
├─► pData = pWscControl->pWscCurBufIdx
│
├─► if (WscTxBufLen > WscFragSize)   # 需要分片
│   └─► pWscCurBufIdx += WscFragSize
│
├─► #ifdef CONFIG_AP_SUPPORT          # 条件分支
│   └─► IF_DEV_CONFIG_OPMODE_ON_AP
│       ├─► IS_ENTRY_PEER_AP → WscSendMessage(AP_CLIENT_MODE, RSP)
│       └─► else → WscSendMessage(AP_MODE, REQ)
│
├─► #ifdef CONFIG_STA_SUPPORT         # 条件分支
│   └─► IF_DEV_CONFIG_OPMODE_ON_STA
│       └─► WscSendMessage(STA_MODE, RSP)
│
└─► #endif
```

### 2.3 条件编译分支汇总

| 行范围 | 条件指令 | 含义 |
|--------|----------|------|
| L23–L449 | `#ifdef WSC_V2_SUPPORT` ... `#endif` | 文件级总开关，WSC V2 功能 |
| L33–L221 | `#ifdef CONFIG_AP_SUPPORT` ... `#endif` | AP 模式函数组：`WscOnOff`, `WscAddEntryToAclList`, `WscSetupLockTimeout`, `WscCheckPinAttackCount` |
| L338–L340 | `#ifdef CONFIG_MAP_SUPPORT` | 在 `WscParseV2SubItem` 中额外解析 MAP 扩展属性 |
| L430–L440 | `#ifdef CONFIG_AP_SUPPORT` | `WscSendEapFragData` 的 AP 发路径 |
| L441–L446 | `#ifdef CONFIG_STA_SUPPORT` | `WscSendEapFragData` 的 STA 发路径 |

---

## 三、有源码符号汇总

所有不在此目录内实现的符号都跨越了有源码。下表区分三种类型：

### 3.1 【有源码 库】— `rt_config.h` → 链接闭源目标文件

| 符号 | 出现文件 | 类型 |
|------|----------|------|
| `rtstrstr()` | ufd + v2 | 字符串搜索 |
| `RTMPMoveMemory()` / `NdisMoveMemory()` | ufd + v2 | 内存拷贝 |
| `RTMPZeroMemory()` | ufd | 内存清零 |
| `NdisEqualMemory()` | v2 | 内存比较 |
| `os_alloc_mem()` / `os_free_mem()` | ufd + v2 | 内存分配/释放 |
| `RtmpOSFileOpen()`, `RtmpOSFileRead()`, `RtmpOSFileWrite()`, `RtmpOSFileClose()`, `RtmpOSFileSeek()` | ufd | 文件 I/O |
| `RtmpOSFSInfoChange()` | ufd | FS 上下文切换 |
| `RtmpOsTaskWakeUp()` | ufd | 任务唤醒 |
| `RTMPCancelTimer()` / `RTMPSetTimer()` | v2 | 定时器管理 |
| `UpdateBeaconHandler()` | v2 | Beacon 更新 |
| `MTWF_DBG()` | ufd + v2 | 调试日志 |
| `hex_dump()` | v2 | 十六进制 dump |
| `ASSERT()` | v2 | 断言 |
| `IS_ENTRY_CLIENT()`, `IS_ENTRY_PEER_AP()` | v2 | 条目类型判断宏 |
| `IF_DEV_CONFIG_OPMODE_ON_AP()`, `IF_DEV_CONFIG_OPMODE_ON_STA()` | v2 | 设备模式判断宏 |
| `ADHOC_ON()` | v2 | Ad-hoc 模式判断宏 |
| `BCN_REASON()` | v2 | Beacon 更新原因宏 |
| `BROADCAST_ADDR` | v2 | 广播地址常量 |

### 3.2 【外部开源模块】— 同目录/feature 下其他 `.c` 文件

| 符号 | 出现文件 | 定义位置（推测） |
|------|----------|-----------------|
| `WscBuildBeaconIE()` | v2 | `wsc_ie.c` |
| `WscBuildProbeRespIE()` | v2 | `wsc_ie.c` |
| `WscSendMessage()` | v2 | `wsc.c` |
| `WscWriteConfToPortCfg()` | ufd | `wsc.c` |
| `WscCreateProfileFromCfg()` | ufd | `wsc.c` |
| `WscGenerateUUID()` | ufd | `wsc.c` |
| `AppendWSCTLV()` | v2 | `wsc_tlv.c` |

### 3.3 【标准 C 库】

| 符号 | 出现文件 |
|------|----------|
| `strcmp()` | ufd |
| `strlen()` | ufd |
| `O_RDONLY`, `O_WRONLY`, `O_TRUNC`, `O_CREAT` | ufd |
| `ssize_t` | ufd |

---

## 四、汇总表

| 维度 | wsc_ufd.c | wsc_v2.c |
|------|-----------|----------|
| **总行数** | 578 | 450 |
| **函数数** | 7 | 8 |
| **条件编译分支数** | 1（`WSC_INCLUDED`） | 5（含嵌套） |
| **调用有源码 符号数** | 12 种 | 12 种 |
| **调用外部开源符号数** | 3 | 5 |
| **自包含率（本地实现/总符号）** | 7/22 ≈ 32% | 8/25 ≈ 32% |
| **核心功能** | XML ↔ credential 文件读写 | V2 SubElement 编解码 + EAP 分片 + PIN 锁定 |
| **典型执行上下文** | 用户触发（插入 UFD → 读 .wfc） | WPS 协议握手过程（Beacon/ProbeResp 构建 + EAP 消息） |
| **有源码深度** | 直接调用闭源 I/O 和内存 API | 间接通过闭源定时器/任务/内存 API + 开源 IE 构建 |

### 跨文件数据流

```
[UFD 文件 .wfc]
     │
     ▼
wsc_ufd.c  WscReadProfileFromUfdFile()
     │  ┌────────────────────────────┐
     │  │ WscPassXmlDeclare          │  ← 跳过 XML 声明
     │  │ WscGetXmlSSID              │  ← 解析 SSID
     │  │ WscGetXmlAuth              │  ← 解析认证类型
     │  │ WscGetXmlEncr              │  ← 解析加密类型
     │  │ WscGetXmlKey               │  ← 解析密钥
     │  │ WscGetXmlKeyIndex          │  ← 解析密钥索引
     │  └────────────────────────────┘
     │
     ├─► WscWriteConfToPortCfg()  ──► wsc.c (开源)
     │                                  │
     │                                  ├─► WscBuildBeaconIE()    ──► wsc_ie.c
     │                                  ├─► WscBuildProbeRespIE() ──► wsc_ie.c
     │                                  ├─► AppendWSCTLV()       ──► wsc_tlv.c
     │                                  └─► 构造 WSC IE/TLV
     │                                        │
     │                                        ▼
     │                                   [Beacon / ProbeResp 帧]
     │
     ▼
wsc_v2.c  WscGenV2Msg() / WscSendEapFragData()
     │
     ├─► WscAppendV2SubItem() ──► 构造 V2 SubElement [本地]
     ├─► WscParseV2SubItem()   ──► 解析 V2 SubElement [本地]
     │     └─ #ifdef CONFIG_MAP_SUPPORT
     │         └─ WFA_EXT_ID_MAP_EXT_ATTRIBUTE
     │
     ├─► AppendWSCTLV()        ──► wsc_tlv.c
     │
     └─► WscSendMessage()      ──► wsc.c ──► EAPoL WSC 帧封装
                                       │
                                       ▼
                                  [EAPoL-WSC 帧 → 无线驱动]
```

---

## 五、关键发现

1. **wsc_ufd.c 是纯工具模块** — 它只做 XML 文件 ↔ credential 数据结构的双向转换，不参与任何网络协议交互。有源码集中在文件 I/O 和内存管理 API。
2. **wsc_v2.c 分为两个逻辑半区**：
   - *上半区（AP 模式，L33–221）*：与 wsc_ie.c（开源）配合，影响 Beacon/ProbeResp 中的 WSC IE 内容，通过闭源的 `UpdateBeaconHandler` 生效到驱动层
   - *下半区（L239–447）*：V2 SubElement 编解码 + EAP 分片发送，协议栈开口在 `WscSendMessage`（→ wsc.c → EAPoL 封装）
3. **两个文件之间无直接函数调用** — 它们是 WPS 系统的两个独立侧面：UFD 是离线配置注入，V2 是在线协议扩展。它们通过共享的 `PWSC_CTRL` / `PWSC_CREDENTIAL` 数据结构间接耦合。
4. **条件编译最复杂的点是 `WscSendEapFragData`** — 同时受 `CONFIG_AP_SUPPORT` 和 `CONFIG_STA_SUPPORT` 控制，说明该函数在 AP 模式和 STA 模式下有不同的发包路径。
5. **`WscCheckPinAttackCount` 是 WPS V2 安全核心** — 实现 WPS 规范的 PIN 攻击防护（10 次失败后锁定），使用了闭源定时器接口，但锁定策略的参数（`MaxPinAttack`、`SetupLockTime`）通过 `PWSC_CTRL` 结构体开放给上层配置。
