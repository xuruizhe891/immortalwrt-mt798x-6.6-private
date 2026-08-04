# 安全模块全链追溯报告

## 目标：WpaStateMachineInit (cmm_wpa.c:135)

---

## 调用链编号-1
入口：`cmm_wpa.c:135` → `mlme.c:6224`
**函数：StateMachineInit**

### 调用者代码摘要
```c
// cmm_wpa.c:140
StateMachineInit(S, (STATE_MACHINE_FUNC *)Trans, MAX_WPA_PTK_STATE, MAX_WPA_MSG, 
    (STATE_MACHINE_FUNC)Drop, WPA_PTK, WPA_MACHINE_BASE);
```
将 `S->NrState` 设为 `MAX_WPA_PTK_STATE`，`S->NrMsg` 设为 `MAX_WPA_MSG`，`S->Base` 设为 `WPA_MACHINE_BASE`。用 `for` 嵌套循环将所有 `State × Msg` 的 Transition 数组条目初始化为 `Drop` 函数指针。将 `S->CurrState` 设为 `WPA_PTK`。

### 返回值处理
`VOID` 函数，无返回值。调用者不检查结果。

### 异常路径
- 无参数校验。若 `S`、`Trans` 为 NULL，写 `S->NrState`/`NrMsg`/`Base`/`TransFunc`/`CurrState` 会触发 NULL 解引用。
- 双层 `for` 循环：`i < StNr`，`j < MsgNr`，若 StNr 或 MsgNr 为 0，循环不执行。

### 关键变量
- `S->NrState`, `S->NrMsg`, `S->Base`, `S->TransFunc`, `S->CurrState`
- `i`, `j`（循环计数器）

### 锁/内存/循环/延迟
- 循环行号：mlme.c:6241-6243（双层 `for`，边界 `StNr × MsgNr`）

---

## 调用链编号-2
入口：`cmm_wpa.c:141` → `mlme.c:6262`
**函数：StateMachineSetAction**（共调用 7 次，参数不同）

### 调用者代码摘要
```c
// cmm_wpa.c:141-147
StateMachineSetAction(S, WPA_PTK, MT2_EAPPacket, (STATE_MACHINE_FUNC)WpaEAPPacketAction);
StateMachineSetAction(S, WPA_PTK, MT2_EAPOLStart, (STATE_MACHINE_FUNC)WpaEAPOLStartAction);
StateMachineSetAction(S, WPA_PTK, MT2_EAPOLLogoff, (STATE_MACHINE_FUNC)WpaEAPOLLogoffAction);
StateMachineSetAction(S, WPA_PTK, MT2_EAPOLKey, (STATE_MACHINE_FUNC)WpaEAPOLKeyAction);
StateMachineSetAction(S, WPA_PTK, MT2_EAPOLASFAlert, (STATE_MACHINE_FUNC)WpaEAPOLASFAlertAction);
StateMachineSetAction(S, WPA_PTK, MT2_EAPOLRetry, (STATE_MACHINE_FUNC)WpaEAPOLRetryAction);
StateMachineSetAction(S, WPA_PTK, MT2_EAPOL2way, (STATE_MACHINE_FUNC)wpa_2way_action);
```

### 实现逻辑
```c
VOID StateMachineSetAction(STATE_MACHINE *S, ULONG St, ULONG Msg, STATE_MACHINE_FUNC Func)
{
    ULONG MsgIdx = Msg - S->Base;
    if (St < S->NrState && MsgIdx < S->NrMsg)
        S->TransFunc[St * S->NrMsg + MsgIdx] = Func;
}
```
计算 `MsgIdx = Msg - S->Base`，做边界检查后写入 `TransFunc` 表。

### 返回值处理
`VOID` 函数，无返回值。调用者不检查结果。

### 异常路径
- 若 `St >= S->NrState` 或 `MsgIdx >= S->NrMsg`，`if` 条件不成立，静默丢弃（不设置该条目，保持 `Drop` 默认值）。
- 若 `S` 或 `S->TransFunc` 为 NULL，解引用崩溃。

### 关键变量
- `MsgIdx = Msg - S->Base`

### 锁/内存/循环/延迟
- 无

---

## 调用链编号-3
入口：`cmm_wpa.c:140` → `mlme.c:6312`
**函数：Drop**（默认状态机函数）

### 调用者代码摘要
```c
// cmm_wpa.c:140
StateMachineInit(S, ..., (STATE_MACHINE_FUNC)Drop, ...);
// 所有未显式注册的 (State,Msg) 组合默认指向 Drop
```

### 实现
```c
VOID Drop(RTMP_ADAPTER *pAd, MLME_QUEUE_ELEM *Elem) { }
```
空函数。所有未匹配的消息被默默丢弃。

### 返回值处理
`VOID`，无返回值，不产生任何反馈。

### 异常路径
无。

---

## 调用链编号-4
入口：`cmm_wpa.c:141` → `cmm_wpa.c:159`
**函数：WpaEAPPacketAction**

### 调用者代码摘要
```c
StateMachineSetAction(S, WPA_PTK, MT2_EAPPacket, (STATE_MACHINE_FUNC)WpaEAPPacketAction);
```

### 实现
```c
VOID WpaEAPPacketAction(IN PRTMP_ADAPTER pAd, IN MLME_QUEUE_ELEM *Elem) { }
```
空函数。收到 EAP 包时的动作——在 PSK 场景不使用。

### 条件编译上下文
位于 `#ifndef RT_CFG80211_SUPPORT` 内部（cmm_wpa.c:91-176）。若 `RT_CFG80211_SUPPORT` 已定义，整个 `WpaStateMachineInit` 及相关函数不编译。

---

## 调用链编号-5
入口：`cmm_wpa.c:145` → `cmm_wpa.c:165`
**函数：WpaEAPOLASFAlertAction**

### 调用者代码摘要
```c
StateMachineSetAction(S, WPA_PTK, MT2_EAPOLASFAlert, (STATE_MACHINE_FUNC)WpaEAPOLASFAlertAction);
```

### 实现
```c
VOID WpaEAPOLASFAlertAction(IN PRTMP_ADAPTER pAd, IN MLME_QUEUE_ELEM *Elem) { }
```
空函数。ASF Alert 消息被忽略。

---

## 调用链编号-6
入口：`cmm_wpa.c:143` → `cmm_wpa.c:171`
**函数：WpaEAPOLLogoffAction**

### 调用者代码摘要
```c
StateMachineSetAction(S, WPA_PTK, MT2_EAPOLLogoff, (STATE_MACHINE_FUNC)WpaEAPOLLogoffAction);
```

### 实现
```c
VOID WpaEAPOLLogoffAction(IN PRTMP_ADAPTER pAd, IN MLME_QUEUE_ELEM *Elem) { }
```
空函数。EAPOL Logoff 消息被忽略。

---

## 调用链编号-7
入口：`cmm_wpa.c:142` → `cmm_wpa.c:7349`
**函数：WpaEAPOLStartAction**

### 调用者代码摘要
```c
StateMachineSetAction(S, WPA_PTK, MT2_EAPOLStart, (STATE_MACHINE_FUNC)WpaEAPOLStartAction);
```

### 实现摘要（7349-7427行）
1. 获取 `wdev`/`ops`/`pHeader`
2. 根据 `Elem->MsgLen` 判断：=6则按 `ops->mac_entry_lookup(pAd, Elem->Msg, ...)`，否则按 `pHeader->Addr2` 查
3. **WSC_AP_SUPPORT** 分支：若 WSC 启用且为 PSK 认证且支持 WSC，直接 `return`（静默忽略）
4. 若 `pEntry == NULL`，打印错误日志并 `return`
5. 取 `tr_entry`，检查端口状态/WPA状态/AKM 类型：
   - 条件：端口未安全 AND WpaState < AS_PTKSTART AND (PSK 或 PMKID 缓存)
   - 满足条件时：设置 `PrivacyFilter`、`ReplayCounter` 清零、`MsgRetryCounter=0`
   - **#ifndef RT_CFG80211_SUPPORT**：调用 `WPABuildPairMsg1` 构建并发送消息1
6. 日志记录结束时间

### 返回值处理
`VOID`。所有错误路径直接 `return`，无错误码返回给调用者。

### 异常路径
- **WSC** 分支：静默忽略（line 7389）
- **pEntry == NULL**：仅打印日志（line 7397-7399）
- 条件不满足时：函数无操作退出

### 关键变量
- `pEntry`：MAC 表条目查找结果
- `tr_entry->PortSecured`：端口安全状态
- `pSecConfig->Handshake.WpaState`：WPA 状态机状态

### 被调用函数（待进一步追踪）
- `ops->mac_entry_lookup`：函数指针（wdev_ops 成员，rtmp.h:2315）
- `tr_entry_get`：获取 STA 传输条目
- `NdisZeroMemory`：OS 抽象层内存清零
- `is_pmkid_cache_in_sec_config`：检查 PMKID 缓存
- `WPABuildPairMsg1`：构建并发送 EAPOL Pairwise Msg1
- `log_time_begin/log_time_end`：性能日志

### 条件编译
- `#ifdef WSC_AP_SUPPORT`：lines 7376-7392
- `#ifndef RT_CFG80211_SUPPORT`：lines 7421-7423

### 锁/内存/循环/延迟
- `NdisZeroMemory`：line 7419

---

## 调用链编号-8
入口：`cmm_wpa.c:144` → `cmm_wpa.c:7443`
**函数：WpaEAPOLKeyAction**

### 调用者代码摘要
```c
StateMachineSetAction(S, WPA_PTK, MT2_EAPOLKey, (STATE_MACHINE_FUNC)WpaEAPOLKeyAction);
```

### 实现摘要（7443-7662行）
1. 解析 `pHeader` 计算 `hdr_len`（含 4addr/HT_Control/QoS 变长）
2. 提取 `pEapol_packet` 和 `eapol_len`
3. **长度校验**：`eapol_len > Elem->MsgLen - hdr_len - LENGTH_802_1_H` → `return`
4. 读取 `peerKeyInfo`（Key Info 字段，转小端序）
5. **版本校验**：协议版本不是 EAPOL_VER/EAPOL_VER2 或 KeyDesc 类型不是 WPA1/WPA2/EXT → `return`
6. **MAC_REPEATER_SUPPORT** 分支：通过中继查找 pEntry
7. 若 `pEntry == NULL`：按 wdev_type 分 AP/STA/ADHOC 查找；找不到则 `return`
8. `IS_ENTRY_NONE` 检查 → `return`
9. **Key Descriptor Version 校验**：
   - TKIP 使用非 KEY_DESC_TKIP → `return`
   - **DOT11W_PMF_SUPPORT** 分支：仅警告，不 return
   - KEY_DESC_AES 但 Cipher 不匹配 → `return`
10. **主逻辑**（SST_ASSOC && WpaState >= AS_INITPSK）：
    - **KeyAck==1**（Authenticator 端）：
      - Request==0, Secure==0(或FAST_EAPOL_WAR), Error==0, KeyType==PAIRWISEKEY：
        - KeyMic==0 → MSG1：`PeerPairMsg1Action` 或重入 MLME 队列重试
        - KeyMic==1 → MSG3：`PeerPairMsg3Action`
      - Secure==1, KeyMic==1, Request==0, Error==0：
        - KeyType==PAIRWISEKEY → `PeerPairMsg3Action`
        - KeyType==GROUPKEY → `PeerGroupMsg1Action`
    - **KeyAck==0**（Supplicant 端）：
      - Error==1,Request==1 → MIC Failure Report → `RTMP_HANDLE_COUNTER_MEASURE`（AP only）
      - KeyMic==1, Request==0, Error==0：
        - Secure==0, PAIRWISEKEY：key_data_len==0 → `PeerPairMsg4Action`，否则 `PeerPairMsg2Action`
        - Secure==1, PAIRWISEKEY → `PeerPairMsg4Action`
        - Secure==1, GROUPKEY → `PeerGroupMsg2Action`

### 返回值处理
`VOID`。所有失效路径用 `return` 静默结束，无返回值上报。

### 异常路径
- 长度校验失败：line 7470-7473（return）
- 版本/类型不匹配：line 7478-7482（return）
- pEntry 为 NULL：line 7512-7515（return，仅打印错误）
- IS_ENTRY_NONE：line 7520-7525（return）
- TKIP KeyDesc 版本不匹配：line 7533-7536（return）
- PMF KeyDesc 版本不匹配：line 7539-7542（仅警告，不 return）
- AES KeyDesc 版本不匹配：line 7547-7556（return）

### 关键变量
- `peerKeyInfo`：Key Information 字段解码
- `pEntry`：MAC 表条目
- `pSecConfig` / `pHandshake4Way`
- `eapol_len`：校验后的 EAPOL 有效负载长度

### 被调用函数（待进一步追踪）
- `entry_get` / `MacTableLookup2`：MAC 表查找
- `tr_entry_get`：STA 传输条目获取
- `NdisMoveMemory`：内存拷贝
- `MlmeEnqueueWithWdev`：将消息插入 MLME 队列（mlme.c:5203）
- `PeerPairMsg1Action`：处理 4-way MSG1（cmm_wpa.c:6052）
- `PeerPairMsg2Action`：处理 4-way MSG2（cmm_wpa.c:6224）
- `PeerPairMsg3Action`：处理 4-way MSG3
- `PeerPairMsg4Action`：处理 4-way MSG4
- `PeerGroupMsg1Action`：处理 2-way MSG1
- `PeerGroupMsg2Action`：处理 2-way MSG2
- `RTMP_HANDLE_COUNTER_MEASURE`：PMF 反制措施处理

### 条件编译
- `#ifdef MAC_REPEATER_SUPPORT`：lines 7484-7496
- `#ifdef CONFIG_AP_SUPPORT`：lines 7501-7506, 7608-7619
- `#ifdef CONFIG_STA_SUPPORT`：lines 7507-7510
- `#ifdef DOT11W_PMF_SUPPORT`：lines 7538-7544
- `#ifndef FAST_EAPOL_WAR`：lines 7571-7573
- `#ifdef OCE_FILS_SUPPORT`：lines 7624-7627

### 锁/内存/循环/延迟
- `NdisMoveMemory`：line 7475

---

## 调用链编号-9
入口：`cmm_wpa.c:147` → `cmm_wpa.c:7711`
**函数：wpa_2way_action**

### 调用者代码摘要
```c
StateMachineSetAction(S, WPA_PTK, MT2_EAPOL2way, (STATE_MACHINE_FUNC)wpa_2way_action);
```

### 实现摘要（7711-7748行）
1. 获取 `wdev`，若 NULL → return（打印错误）
2. `ops->mac_entry_lookup` 查 `pEntry`，若 NULL → return
3. 获取 `tr_entry`
4. 若 `PortSecured != WPA_802_1X_PORT_SECURED` → return
5. 若 `GTKState == REKEY_NEGOTIATING` → return（防止重复协商）
6. 设置 `MsgRetryCounter=0`、`GTKState=REKEY_NEGOTIATING`
7. 调用 `WPABuildGroupMsg1(ad, sec_config, pEntry)` 构建并发送 2-way 消息1

### 返回值处理
`VOID`。所有错误条件 return 不返回错误码。

### 异常路径
- wdev 为 NULL（line 7722-7726）
- pEntry 为 NULL（line 7730-7734）
- PortSecured 不为 SECURED（line 7739-7740）
- GTKState 已是 REKEY_NEGOTIATING（line 7742-7743）

### 关键变量
- `pEntry`, `sec_config`, `tr_entry`
- `tr_entry->PortSecured`
- `sec_config->Handshake.GTKState`

### 被调用函数（待进一步追踪）
- `ops->mac_entry_lookup`（函数指针）
- `tr_entry_get`
- `WPABuildGroupMsg1`

---

## 调用链编号-10
入口：`cmm_wpa.c:146` → `cmm_wpa.c:7767`
**函数：WpaEAPOLRetryAction**

### 调用者代码摘要
```c
StateMachineSetAction(S, WPA_PTK, MT2_EAPOLRetry, (STATE_MACHINE_FUNC)WpaEAPOLRetryAction);
```

### 实现摘要（7767-7864行）
1. `ops->mac_entry_lookup` 查 `pEntry`
2. 仅处理 `IS_ENTRY_CLIENT(pEntry)` 的情况
3. 若 MsgType=MSG1且WpaState>=AS_PTKINIT_NEGOTIATING，或 MSG3且WpaState>=AS_PTKINITDONE → return（已前进）
4. `MsgRetryCounter++`
5. 按 `MsgType` 分支：
   - **MSG1**（EAPOL_PAIR_MSG_1）：超限则重置 WpaState/GTKState，发 `IW_PAIRWISE_HS_TIMEOUT_EVENT_FLAG`，`MlmeDeAuthAction`；否则 `WPABuildPairMsg1`
   - **MSG3**（EAPOL_PAIR_MSG_3）：超限则重置并 `MlmeDeAuthAction`；否则 `WPABuildPairMsg3`
   - **GROUP_MSG1**（EAPOL_GROUP_MSG_1）：超限则 GTKState=REKEY_FAILURE；否则 `WPABuildGroupMsg1`

### 重试超限后果
- MSG1 超限：状态重置 AS_INITIALIZE，deauth 客户端，发超时无线事件
- MSG3 超限：状态重置 AS_INITIALIZE，deauth 客户端
- GROUP_MSG1 超限：仅 GTKState=REKEY_FAILURE（不 deauth）

### 被调用函数（待进一步追踪）
- `ops->mac_entry_lookup`
- `RTMPSendWirelessEvent`
- `MlmeDeAuthAction`
- `WPABuildPairMsg1` / `WPABuildPairMsg3` / `WPABuildGroupMsg1`
- `wapp_send_sta_connect_rejected`（MAP_R2）

### 条件编译
- `#ifdef CONFIG_MAP_SUPPORT`：lines 7801-7809
- `#ifndef RT_CFG80211_SUPPORT`：lines 7829-7831
- `#ifdef MAP_R2`：lines 7820-7827, 7842-7848

---

## 调用链编号-11
入口：`cmm_wpa.c:7422` → `cmm_wpa.c:5134`（通过 WpaEAPOLStartAction）
**函数：WPABuildPairMsg1**（构建并发送 EAPOL-Key Pairwise Msg1）

### 实现摘要（5134-5352行）
1. 若 `fRTMP_ADAPTER_HALT_IN_PROGRESS` → return
2. 若 `(!pEntry) || IS_ENTRY_NONE(pEntry)` → return
3. **CONFIG_AP_SUPPORT** 分支：检查 wdev 到 BSS 绑定
4. 若 `WpaState > AS_PTKSTART || WpaState < AS_INITPMK` → return（状态不期望）
5. **WSC_AP_SUPPORT** 分支：WSC 注册中则不发送
6. `ADD_ONE_To_64BIT_VAR` 自增 ReplayCounter
7. `GenRandom` 生成 ANonce
8. `os_alloc_mem` 分配 TX_EAPOL_BUFFER 内存；失败则 return
9. `NdisZeroMemory` 清零、`WPAConstructEapolMsg` 填充 EAPOL 帧结构
10. **CONFIG_AP_SUPPORT**：若 PMKID 匹配则填充 Key Data（含 PMKID KDE）
11. **DOT11W_PMF_SUPPORT**：WPA3/OWE 分支——若 PMKID 未缓存则计算 PMKID（SAE/OWE 分支），否则从缓存取
12. `MAKE_802_3_HEADER` 宏构造 802.3 头
13. `tr_entry_get` 获取传输条目
14. 长度校验（GroupMsg1Len 范围检查）→ 失败则 `os_free_mem` + return
15. `RTMPToWirelessSta` 发送无线帧
16. `RTMPModTimer` 启动重试定时器（PEER_MSG1_RETRY_EXEC_INTV）
17. 更新 `WpaState = AS_PTKSTART`、`GTKState = REKEY_NEGOTIATING`
18. `os_free_mem` 释放内存

### 异常路径
- HALT 状态：line 5149-5153
- 空条目：line 5155-5159
- wdev 绑定错误：line 5166-5169
- 状态不期望：line 5179-5183
- WSC 冲突：line 5191-5195
- 内存分配失败：line 5205-5208
- 长度错误：line 5333-5340
- **所有异常路径都 os_free_mem(mpool)**

### 内存操作
- `os_alloc_mem`：line 5203
- `os_free_mem`：line 5301, 5338, 5350
- `NdisZeroMemory`：line 5211
- `NdisMoveMemory`：lines 5248-5249, 5282-5285, 5310, 5313, 5315-5316

### 锁/循环/延迟
- `RTMPModTimer`：line 5346（重试定时器）

---

## 调用链编号-12
入口：`cmm_wpa.c:7590` → `cmm_wpa.c:6052`（通过 WpaEAPOLKeyAction 的 KeyAck==1/KeyMic==0 分支）
**函数：PeerPairMsg1Action**（处理收到的 EAPOL-Key Pairwise Msg1）

### 实现摘要（6052-6221行）
1. **MAP_R3** 分支：若状态已是 AS_PTKINIT_NEGOTIATING 则设 ReconfigTrigger
2. 解析帧 header 计算 hdr_len
3. 最小长度检查：若 `MsgLen < hdr_len + LENGTH_802_1_H + LENGTH_EAPOL_H + MIN_LEN_OF_EAPOL_KEY_MSG` → return
4. 提取 `pReceiveEapol` 和 `MsgLen`
5. `WpaMessageSanity` 全面验证（Replay Counter、MIC、RSNIE 等）
6. 存储 ReplayCounter、ANonce；生成 SNonce
7. 若 PMKID 缓存存在，复制 PMK
8. 按 AKM 类型选择 PTK 推导算法：
   - SHA384 → `WpaDerivePTK_KDF_384`
   - OWE → `WpaDerivePTK_KDF_256_w_pmk_len`
   - SAE → `WpaDerivePTK_KDF_256`（动态 PTK 长度）
   - SHA256（PMF）→ `WpaDerivePTK_KDF_256`
   - 默认（WPA1/WPA2）→ `WpaDerivePTK`
9. 更新 `WpaState = AS_PTKINIT_NEGOTIATING`
10. `WPABuildPairMsg2` 构建并发送 MSG2

### 返回值处理
`VOID`。校验失败时 `WpaMessageSanity` 返回 FALSE 则直接 return。

### 异常路径
- 长度不足：return
- `WpaMessageSanity` 失败：return
- 所有异常路径不修改 WpaState

### 被调用函数（待进一步追踪）
- `WpaMessageSanity`：EAPOL 消息全面验证（cmm_wpa.c:4870）
- `WpaDerivePTK` / `WpaDerivePTK_KDF_384` / `WpaDerivePTK_KDF_256` / `WpaDerivePTK_KDF_256_w_pmk_len`
- `WPABuildPairMsg2`：构建并发送 MSG2（cmm_wpa.c:5354）

---

## 调用链编号-13
入口：`cmm_wpa.c:4870`（从 PeerPairMsg1Action 调用）
**函数：WpaMessageSanity**（EAPOL-Key 消息完整性校验）

### 实现摘要（4870-5100+行）
1. MsgType 范围校验（EAPOL_PAIR_MSG_1 到 EAPOL_GROUP_MSG_2）
2. 分配 KEYDATA 内存
3. 读取并转换 EapolKeyInfo
4. **Replay Counter 校验**：
   - Supplicant 侧（MSG1/MSG3/GROUP_MSG_1）：接受 >= 当前值或全零
   - Authenticator 侧（MSG2/MSG4/GROUP_MSG_2）：必须完全匹配
   - 不匹配：发 `IW_REPLAY_COUNTER_DIFF_EVENT_FLAG` 事件 → goto LabelErr
5. MIC 长度确定（SHA384 → 24 字节；FILS → 0 字节）
6. MIC 验证（MSG1 除外）：计算本地 MIC 并比较
7. Key Data 解密/验证（加密时调用 `WPA_KEY_Data_Decrypt_And_Fill`）
8. RSN/WPA IE 校验
9. GTK/IGTK/BIGTK 提取
10. OCI KDE 校验
11. MLO（EHT）相关 KDE 提取验证

### 返回值处理
返回 `BOOLEAN`。调用方（PeerPairMsg1Action 等）检查返回值并据此决定是否继续。

### 异常路径（返回值 FALSE 的场景）
- MsgType 越界：line 4891-4894
- KEYDATA 分配失败：line 4899-4902
- Replay Counter 不匹配：line 4933-4945（goto LabelErr）
- MIC 验证失败
- Key Data 解包失败
- RSNIE 解析失败
- GTK 长度无效
- OCI 校验失败
- **所有错误都 goto LabelErr（含 os_free_mem + return FALSE）**

### 内存操作
- `os_alloc_mem`：line 4897
- `NdisZeroMemory`：lines 4904-4907
- `NdisMoveMemory`：line 4908

---

## 调用链编号-14
入口：`cmm_wpa.c:1442` → `mlme.c:6289`（MLME 线程调度入口）
**函数：StateMachinePerformAction**（状态机消息分发）

### 调用者代码摘要
```c
// mlme.c:1441-1443
case WPA_STATE_MACHINE:
    StateMachinePerformAction(pAd, &pAd->Mlme.WpaMachine, Elem, pAd->Mlme.WpaMachine.CurrState);
    break;
```

### 实现
```c
VOID StateMachinePerformAction(RTMP_ADAPTER *pAd, STATE_MACHINE *S, 
    MLME_QUEUE_ELEM *Elem, ULONG CurrState)
{
    if ((S->MsgChecker != NULL) && (S->MsgChecker(pAd, Elem) == TRUE))
        return;
    if (S->TransFunc && S->TransFunc[(CurrState)*S->NrMsg + Elem->MsgType - S->Base])
        (*(S->TransFunc[(CurrState)*S->NrMsg + Elem->MsgType - S->Base]))(pAd, Elem);
}
```

### 返回值处理
`VOID`。无错误码。

### 异常路径
- 若 `MsgChecker` 存在且返回 TRUE，消息被直接丢弃
- 若 `TransFunc` 为 NULL 或对应条目为 NULL，不执行任何动作（无检查机制）
- 无显式边界检查保护 `(CurrState)*S->NrMsg + Elem->MsgType - S->Base` 越界

---

## 调用链编号-15
入口：`mlme.c:1817`（MLME Init 阶段）
**函数入口：WpaStateMachineInit 的调用者**

### 调用上下文
```c
// mlme.c:1816-1818
#ifndef RT_CFG80211_SUPPORT
WpaStateMachineInit(pAd, &pAd->Mlme.WpaMachine, pAd->Mlme.WpaFunc);
#endif
```
- `pAd->Mlme.WpaMachine`：WPA 状态机实例
- `pAd->Mlme.WpaFunc`：Transition 函数表数组
- 仅在 `#ifndef RT_CFG80211_SUPPORT` 下编译

---

## 调用链编号-16
入口：`mlme.c:5203`
**函数：MlmeEnqueueWithWdev**（MLME 消息入队）

### 实现摘要（5203-5282行）
1. 若 `!wdev` → return FALSE
2. 若 HALT/NIC_NOT_EXIST → return FALSE
3. 若 `!wdev->if_up_down_state` → return FALSE
4. 若 `MsgLen > MAX_MGMT_PKT_LEN` → return FALSE
5. 若队列满（`MlmeQueueFull`）→ return FALSE
6. 获取自旋锁、取空闲元素、释放锁
7. 填充 `elem->Machine`、`MsgType`、`MsgLen`、`Priv`、`wdev`
8. 若需要等待则初始化 completion
9. `NdisMoveMemory` 拷贝消息内容
10. 获取自旋锁、加入 inuse 链表、释放锁
11. return TRUE

### 返回值处理
返回 `BOOLEAN`。调用方（各状态机函数）**基本不检查返回值**：
- WpaEAPOLKeyAction line 7586：不检查
- WPAStartFor4WayExec line 7694：不检查
- WPAStartFor2WayExec line 7760：不检查
- WPAHandshakeMsgRetryExec line 7876：不检查

### 锁操作
- `NdisAcquireSpinLock`：lines 5248, 5276
- `NdisReleaseSpinLock`：lines 5250, 5279

---

## 调用链编号-17
入口：`cmm_wpa.c:4064`（从 WPABuildPairMsg1/WPABuildPairMsg2 等调用）
**函数：WPAConstructEapolMsg**（EAPOL-Key 消息帧构造）

### 实现摘要（4064-4200+行）
1. 确定 WPA1/WPA2
2. 设置协议版本为 EAPOL_VER，协议类型为 EAPOLKey
3. **FILS** 分支：Body_Len 减去 MIC 长度
4. 设置 Key Descriptor Type（WPA1_KEY_DESC / WPA2_KEY_DESC）
5. 确定 Key Descriptor Version（NOT_DEFINED / EXT / TKIP / AES）
6. 设置 KeyInfo 各字段（KeyType / KeyIndex / Install / KeyAck / KeyMic / Secure）
7. 根据消息类型填写 Replay Counter、Key Nonce、Key IV、Key RSC
8. 填写 Key Data（PMKID KDE、RSN IE 等）

---

### 区间 [1-700] 汇总

#### 条件编译宏出现位置

| 宏 | 出现行号范围 | 说明 |
|---|---|---|
| `#ifndef RT_CFG80211_SUPPORT` | cmm_wpa.c:91-176, 7421-7423, 7829-7831 | WPA 状态机不使用 cfg80211 路径 |
| `#ifdef WSC_AP_SUPPORT` | cmm_wpa.c:7376-7392, 5185-5197 | WSC AP 功能 |
| `#ifdef CONFIG_AP_SUPPORT` | cmm_wpa.c:7501-7506, 7608-7619, 5161-5172, 5220-5253 | AP 模式 |
| `#ifdef CONFIG_STA_SUPPORT` | cmm_wpa.c:7507-7510 | STA 模式 |
| `#ifdef DOT11W_PMF_SUPPORT` | cmm_wpa.c:7538-7544, 5255-5326, 6178-6192 | PMF 支持 |
| `#ifdef FAST_EAPOL_WAR` | cmm_wpa.c:7571-7573 | 快速 EAPOL 修复 |
| `#ifdef OCE_FILS_SUPPORT` | cmm_wpa.c:7624-7627, 4950-4954, 4961-4964, 4083-4086, 4147-4157 | FILS 支持 |
| `#ifdef MAC_REPEATER_SUPPORT` | cmm_wpa.c:7484-7496 | MAC 中继器 |
| `#ifdef CONFIG_MAP_SUPPORT` | cmm_wpa.c:7801-7809, 6072-6081, 6120-6130 | MAP 联盟支持 |
| `#ifdef MAP_R2` | cmm_wpa.c:7820-7827, 7842-7848 | MAP R2 |
| `#ifdef MAP_R3` | cmm_wpa.c:6074-6080, 6122-6129, 6205-6214 | MAP R3 |
| `#ifdef DOT11_SAE_SUPPORT` | cmm_wpa.c:5287-5305 | SAE 支持 |
| `#ifdef CONFIG_OWE_SUPPORT` | cmm_wpa.c:5306-5312 | OWE 支持 |
| `#ifdef DOT11_EHT_BE` | cmm_wpa.c:4754-4799, 7682-7684 | EHT/MLO 支持 |

#### 新发现函数名

**已在 cmm_wpa.c 内追踪（函数定义已读）**：
- `WpaEAPOLStartAction` (7349)
- `WpaEAPOLKeyAction` (7443)
- `wpa_2way_action` (7711)
- `WpaEAPOLRetryAction` (7767)
- `WPABuildPairMsg1` (5134)
- `WPABuildPairMsg2` (5354)
- `PeerPairMsg1Action` (6052)
- `PeerPairMsg2Action` (6224)
- `WpaMessageSanity` (4870)
- `WPAConstructEapolMsg` (4064)
- `inc_iv_byte` (281)
- `WpaMsgTypeSubst` (240)
- `GetEapolMsgType` (327)
- `RTMPExtractKeyIdxFromIVHdr` (346)
- `RTMPSoftDecryptionAction` (382)
- `WPAStartFor4WayExec` (7665)
- `WPAStartFor2WayExec` (7751)
- `WPAHandshakeMsgRetryExec` (7867)
- `group_key_install` (7882)
- `set_wpa3_test` (7954)
- `set_transition_disable` (7998)

**在 mlme.c 内的核心函数**：
- `StateMachineInit` (6224)
- `StateMachineSetAction` (6262)
- `StateMachinePerformAction` (6289)
- `Drop` (6312)
- `MlmeEnqueueWithWdev` (5203)

**需进一步追踪（外部文件）**：
- `PeerPairMsg3Action`, `PeerPairMsg4Action`, `PeerGroupMsg1Action`, `PeerGroupMsg2Action`
- `WpaDerivePTK`, `WpaDerivePTK_KDF_256`, `WpaDerivePTK_KDF_384`, `WpaDerivePTK_KDF_256_w_pmk_len`
- `WPABuildPairMsg3`, `WPABuildGroupMsg1`
- `RTMPToWirelessSta`, `RTMPModTimer`
- `MlmeDeAuthAction`, `RTMPSendWirelessEvent`
- `RTMP_HANDLE_COUNTER_MEASURE`
- `GenRandom`
- `WPAInstallKey`

#### 函数指针/ops调用

| 位置 | 代码 | 绑定来源 |
|---|---|---|
| cmm_wpa.c:7364 | `ops = wdev->wdev_ops` | wdev 初始化时绑定 |
| cmm_wpa.c:7372 | `ops->mac_entry_lookup(pAd, Elem->Msg, ...)` | wdev_ops 函数指针 |
| cmm_wpa.c:7414 | `ops->mac_entry_lookup(pAd, pHeader->Addr2, ...)` | wdev_ops 函数指针 |
| cmm_wpa.c:7728 | `ops->mac_entry_lookup(ad, Elem->Msg, ...)` | wdev_ops 函数指针 |
| cmm_wpa.c:7779 | `ops->mac_entry_lookup(pAd, Elem->Msg, ...)` | wdev_ops 函数指针 |
| rtmp.h:2315 | `VOID (*mac_entry_lookup)(...)` | 在 wdev_ops 中声明 |
| cmm_wpa.c:7505 | `entry_get(pAd, Elem->Wcid)` | 直接调用（AP 模式） |
| cmm_wpa.c:7509 | `MacTableLookup2(pAd, Addr, wdev)` | 直接调用（STA 模式） |

#### 锁操作行号
| 位置 | 类型 |
|---|---|
| mlme.c:5248 | `NdisAcquireSpinLock`（MlmeEnqueue 内部） |
| mlme.c:5250 | `NdisReleaseSpinLock` |
| mlme.c:5276 | `NdisAcquireSpinLock` |
| mlme.c:5279 | `NdisReleaseSpinLock` |

#### 内存操作行号
| 位置 | 操作 |
|---|---|
| cmm_wpa.c:7419 | `NdisZeroMemory` |
| cmm_wpa.c:7475 | `NdisMoveMemory` |
| cmm_wpa.c:5203 | `os_alloc_mem`（TX_EAPOL_BUFFER） |
| cmm_wpa.c:5211 | `NdisZeroMemory` |
| cmm_wpa.c:5248-5249 | `NdisMoveMemory`（PMKID 填充） |
| cmm_wpa.c:5282-5285 | `NdisMoveMemory`（PMK Name 计算） |
| cmm_wpa.c:5310-5316 | `NdisMoveMemory`（PMKID/PMK 拷贝） |
| cmm_wpa.c:5338, 5350 | `os_free_mem` |
| cmm_wpa.c:4897 | `os_alloc_mem`（KEYDATA） |
| cmm_wpa.c:4904-4907 | `NdisZeroMemory` |
| cmm_wpa.c:4908 | `NdisMoveMemory` |

#### 循环行号
| 位置 | 循环 | 边界 |
|---|---|---|
| mlme.c:6241-6243 | `for (i = 0; i < StNr; i++) for (j = 0; j < MsgNr; j++)` | StNr × MsgNr |

---

## 消息流汇总

### 完整数据流：初始化 → 状态机执行

```
MlmeInit (mlme.c:1817)
  └─ WpaStateMachineInit (cmm_wpa.c:135)
       ├─ StateMachineInit (mlme.c:6224) — 初始化转发表为 Drop
       ├─ StateMachineSetAction × 7 (mlme.c:6262) — 注册消息处理函数
       ├─ WpaEAPOLStartAction (cmm_wpa.c:7349)
       │    └─ WPABuildPairMsg1 (cmm_wpa.c:5134)
       │         ├─ WPAConstructEapolMsg (cmm_wpa.c:4064)
       │         ├─ RTMPToWirelessSta — 发送至无线站
       │         └─ RTMPModTimer — 启动重试定时器
       ├─ WpaEAPOLKeyAction (cmm_wpa.c:7443)
       │    ├─ PeerPairMsg1Action (cmm_wpa.c:6052)
       │    │    ├─ WpaMessageSanity (cmm_wpa.c:4870) — 完整校验
       │    │    ├─ WpaDerivePTK / KDF 变体 — PTK 推导
       │    │    └─ WPABuildPairMsg2 (cmm_wpa.c:5354) — 回复 MSG2
       │    ├─ PeerPairMsg3Action
       │    ├─ PeerGroupMsg1Action
       │    ├─ PeerPairMsg4Action / PeerPairMsg2Action / PeerGroupMsg2Action
       │    └─ RTMP_HANDLE_COUNTER_MEASURE
       ├─ wpa_2way_action (cmm_wpa.c:7711)
       │    └─ WPABuildGroupMsg1
       └─ WpaEAPOLRetryAction (cmm_wpa.c:7767)
            ├─ WPABuildPairMsg1 / WPABuildPairMsg3 / WPABuildGroupMsg1 — 重试
            └─ MlmeDeAuthAction — 超限时去认证

消息入队与调度：
  MlmeEnqueueWithWdev (mlme.c:5203) → MLME 队列
  MLME 线程 (mlme.c:1368-1443) → 按 Elem->Machine 分发
  StateMachinePerformAction (mlme.c:6289) → 查找转发表并执行
```

---

## 最终汇总

### 1. 调用链总条数
**17 条主调用链**，覆盖：
- WpaStateMachineInit → 框架函数（1-3）
- 已注册的空操作函数（4-6）
- 实际动作函数（7-10）
- EAPOL 消息构建/验证函数（11-13）
- 状态机分发/调度函数（14-16）
- EAPOL 帧构造函数（17）

### 2. 涉及文件清单
| 文件 | 路径 |
|---|---|
| `cmm_wpa.c` | `common/security/cmm_wpa.c`（目标文件，8033 行） |
| `mlme.c` | `common/mlme.c`（核心 MLME 框架，7069 行） |
| `mlme.h` | `include/mlme.h`（状态/消息定义） |
| `rtmp.h` | `include/rtmp.h`（StateMachine 声明、STATE_MACHINE 类型、wifi_dev_ops）（13505 行） |
| `rt_config.h` | `include/rt_config.h`（中央头文件） |
| `wpa.h` | `include/common/security/wpa.h`（WPA 函数声明） |
| `rtmp_def.h` | `include/rtmp_def.h`（STATE_MACHINE 编号定义） |

### 3. 有条件声明无定义的函数名
以下函数在 `cmm_wpa.c` 中有声明/调用但定义可能在条件编译外部或有源码模块：
- `PeerPairMsg3Action` — 在 `cmm_wpa.c` 中用 `PeerPairMsg3Action` 调用，定义可能存在但未读到
- `PeerPairMsg4Action` — 同上
- `PeerGroupMsg1Action` — 同上
- `PeerGroupMsg2Action` — 同上
- `RTMP_HANDLE_COUNTER_MEASURE` — 宏，定义可能在 `pmf.h` 中
- `MAKE_802_3_HEADER` — 宏
- `ADD_ONE_To_64BIT_VAR` — 宏（wpa.h:55）
- `INC_UINT16_TO_ARRARY` — 宏（wpa.h:42）
- `CONV_ARRARY_TO_UINT16` — 宏（wpa.h:53）
- `SET_UINT16_TO_ARRARY` — 宏（wpa.h:36）

### 4. 条件编译宏出现位置汇总
总计 15+ 处条件编译出现在调用链中（详见上方区间汇总表 `条件编译宏出现位置`）。

### 5. 所有函数指针注册位置和调用位置

**注册位置**（函数指针赋值到转发表）：
- `cmm_wpa.c:141-147` — `StateMachineSetAction` 向 `WPA_PTK` 状态的转发表注册 7 个动作函数

**执行位置**（函数指针从转发表取出并调用）：
- `mlme.c:6298-6300` — `StateMachinePerformAction` 从 `S->TransFunc` 查表并调用

**ops 函数指针**：
- 声明：`rtmp.h:2274-2320`（`struct wifi_dev_ops`）
- 调用点：`cmm_wpa.c:7364, 7372, 7374, 7414, 7728, 7779` — 全部是 `ops->mac_entry_lookup`

### 6. 所有返回值没被检查的地方
- `MlmeEnqueueWithWdev` 的返回值在调用方**从未被检查**（cmm_wpa.c:7586, 7694, 7760, 7876）。消息入队失败时，不会触发重试或错误恢复。
- `StateMachineInit` 的返回值无概念（VOID），调用方不检查。
- `StateMachineSetAction` 的返回值无概念（VOID），调用方不检查。
- `StateMachinePerformAction` 的返回值无概念（VOID），调用方不检查。
- `os_alloc_mem`（内存分配）在部分函数中返回值被检查（如 cmm_wpa.c:5205, 4899），但在少数路径不检查。

### 7. 所有错误被静默消耗的地方
- **`Drop`**（mlme.c:6312）— 空函数，所有未匹配的 (State, Msg) 组合静默丢弃消息，无日志、无统计
- **`WpaEAPPacketAction`**、**`WpaEAPOLASFAlertAction`**、**`WpaEAPOLLogoffAction`** — 空函数，三个消息类型被完全忽略
- **边界检查失败后静默跳过**：`StateMachineSetAction` 中 `St >= NrState || MsgIdx >= NrMsg` 时，不设置条目（保持 Drop），无日志
- **`WpaEAPOLStartAction`** 中 WSC 分支 return 时无日志（line 7389）
- **`WpaEAPOLKeyAction`** 中 PMF KeyDesc 版本警告不阻止流程（line 7539-7542）
- **`WpaMessageSanity`** 中 replay counter 不匹配时仅发无线事件 + goto LabelErr，但上层仅 return，不触发重传
- **`MlmeEnqueueWithWdev`** 返回值被忽略时，消息丢失无恢复机制
- **`WPABuildPairMsg1`** 中 `if (pHandshake4Way->WpaState > AS_PTKSTART)` 时 return，无日志说明被调用的上下文错误

### 8. 当前调用链涉及的其他模块名称
| 模块 | 文件/目录 | 关联方式 |
|---|---|---|
| MLME 框架 | `common/mlme.c` | 状态机初始化和消息调度 |
| PMF | `security/pmf/*`（DOT11W_PMF_SUPPORT） | PMF/IGTK/BIGTK 处理、反制措施 |
| SAE | `security/wpa3/sae.c`（DOT11_SAE_SUPPORT） | PMKID 推导 |
| OWE | `security/owe_cmm.h`（CONFIG_OWE_SUPPORT） | PMKID 缓存 |
| WSC | WSC 模块（WSC_AP_SUPPORT） | WSC 注册者 EAPOL-Start 屏蔽 |
| MAC 表管理 | `common/` | `entry_get`、`MacTableLookup2`（MAC 条目查找） |
| 硬件加密引擎 | ASIC 接口 | `WPAInstallKey`（写入硬件 Key Table） |
| 无线事件 | 内核接口 | `RTMPSendWirelessEvent`（发送到用户空间） |
| MAP | MAP 联盟模块（CONFIG_MAP_SUPPORT） | MAP R2/R3 行为变更 |
| MLO/EHT | mlo 相关（DOT11_EHT_BE） | MLD 链接/GTK KDE 解析 |
| cfg80211 | OS 无线子系统（RT_CFG80211_SUPPORT） | 当 RT_CFG80211_SUPPORT 定义时，整个 WPA 状态机切换到 cfg80211 路径 |
| FILS | OCE_FILS_SUPPORT | FILS 认证的 EAPOL 处理 |
