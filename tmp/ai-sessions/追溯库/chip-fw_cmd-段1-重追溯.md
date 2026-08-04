# fw_cmd.c 追溯报告 — 段1（第1–3016行）

> **文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/fw_cmd.c`
> **总行数**: 5788 | **段1覆盖**: 1–3016
> **追溯日期**: 2026-07-11
> **SDK**: MediaTek WiFi7 SDK (mt_wifi7), Ralink NDIS 架构继承

---

## 一、调用链全记录

每条调用链格式：`入口函数 → 被调函数(行号) → 返回值处理 → 异常路径 → 关键变量`

---

### 链1: `CmdInitAccessRegWrite` (L24–59)

**入口**: `CmdInitAccessRegWrite(RTMP_ADAPTER *ad, UINT32 address, UINT32 data)`

**代码摘要**:
- L33: `msg = AndesAllocCmdMsg(ad, sizeof(struct _INIT_CMD_ACCESS_REG))` — 分配命令消息
- L34-38: 若 msg == NULL → `ret = NDIS_STATUS_RESOURCES; goto error`
- L40-47: `SET_CMD_ATTR_*` 宏填充 `struct _CMD_ATTRIBUTE attr`
- L48: `AndesInitCmdMsg(msg, attr)` — 初始化命令消息
- L49: `os_zero_mem(&access_reg, sizeof(access_reg))`
- L50: `access_reg.ucSetQuery = 1`
- L51: `access_reg.u4Address = cpu2le32(address)`
- L52: `access_reg.u4Data = cpu2le32(data)`
- L53: `AndesAppendCmdMsg(msg, (char *)&access_reg, sizeof(access_reg))`
- L54: `ret = AndesSendCmdMsg(ad, msg)`
- L55-58: error标签: `MTWF_DBG(...)` → `return ret`

**被调函数追溯**:

| 被调函数/宏 | 定义位置 | 边界类型 |
|---|---|---|
| `AndesAllocCmdMsg` | `chip/mcu/andes_core.c:97` → 调 `hif_mcu_alloc_msg` | 开源(andes_core.c) |
| `AndesInitCmdMsg` | `chip/mcu/andes_core.c:107` | 开源 |
| `AndesAppendCmdMsg` | `chip/mcu/andes_core.c:138` | 开源 |
| `AndesSendCmdMsg` | `hw_ctrl/hdev_ctrl.c:147` → `ctrl->hdev_ops->mcu_tx()` | **边界**: 函数指针 `mcu_tx` 指向HW具体实现(芯片层mt7990/mt7992) |
| `SET_CMD_ATTR_MCU_DEST` | `include/mcu/mt_cmd.h:264` | 宏定义 |
| `SET_CMD_ATTR_TYPE` | `include/mcu/mt_cmd.h:266` | 宏定义 |
| `SET_CMD_ATTR_EXT_TYPE` | `include/mcu/mt_cmd.h:268` | 宏定义 |
| `SET_CMD_ATTR_CTRL_FLAGS` | `include/mcu/mt_cmd.h:270` | 宏定义 |
| `SET_CMD_ATTR_RSP_WAIT_MS_TIME` | `include/mcu/mt_cmd.h:274` | 宏定义 |
| `SET_CMD_ATTR_RSP_EXPECT_SIZE` | `include/mcu/mt_cmd.h:272` | 宏定义 |
| `SET_CMD_ATTR_RSP_WB_BUF_IN_CALBK` | `include/mcu/mt_cmd.h:276` | 宏定义 |
| `SET_CMD_ATTR_RSP_HANDLER` | `include/mcu/mt_cmd.h:279/284` | 宏定义，`WIFI_UNIFIED_COMMAND`分支 |
| `cpu2le32` | 平台宏 | 内联 |
| `os_zero_mem` | OS抽象层 | 开源封装 |

**返回值处理**: 所有失败路径返回 `NDIS_STATUS_RESOURCES`(分配失败) 或 `AndesSendCmdMsg` 返回值。
**异常路径**: L35–38 msg为空 → 跳error; L54 发送失败 → 经error返回。
**关键变量**: `access_reg.ucSetQuery = 1` (SET操作), `attr` 结构体全程栈上零初始化。

---

### 链2: `CmdInitAccessRegReadCb` (L62–69) + `CmdInitAccessRegRead` (L72–106)

**入口**: `CmdInitAccessRegRead(RTMP_ADAPTER *pAd, UINT32 address, UINT32 *data)`

**回调函数**: `CmdInitAccessRegReadCb` (L62–69) — 静态
- L66: `os_move_mem(msg->attr.rsp.wb_buf_in_calbk, &access_reg->u4Data, len - 4)`
- L67-68: `*((UINT32 *)(msg->attr.rsp.wb_buf_in_calbk)) = le2cpu32(...)` — 小端转主机序

**主函数流程**:
- L81: `msg = AndesAllocCmdMsg(pAd, sizeof(struct _INIT_CMD_ACCESS_REG))`
- L83-86: 空指针 → `NDIS_STATUS_RESOURCES; goto error`
- L88-95: `SET_CMD_ATTR_*` — 注意 `CTRL_FLAGS` = `INIT_CMD_QUERY_AND_WAIT_RETRY_RSP` (查询+等待重试)
- L95: `SET_CMD_ATTR_RSP_HANDLER(attr, CmdInitAccessRegReadCb)` — **注册回调**
- L96: `AndesInitCmdMsg`
- L97: `os_zero_mem(&access_reg, ...)`
- L98: `access_reg.ucSetQuery = 0` (QUERY)
- L99: `access_reg.u4Address = cpu2le32(address)`
- L100: `AndesAppendCmdMsg`
- L101: `ret = AndesSendCmdMsg(pAd, msg)`
- L102-106: error → 打印返回

**被调函数追溯**: 同链1，新增 `CmdInitAccessRegReadCb` 为静态回调(同文件L62-69)。

**返回值处理**: error路径仅打印不return，函数始终返回 `AndesSendCmdMsg` 值。
**异常路径**: L83-86; `wb_buf_in_calbk` 若为空 → 回调内os_move_mem仍执行(可能崩溃——**静默错误**)。
**关键变量**: `access_reg.ucSetQuery = 0`(QUERY), `attr.ctrl.flags` = `INIT_CMD_QUERY_AND_WAIT_RETRY_RSP`。

---

### 链3: `CmdHIFLoopbackRsp` (L109–127) + `CmdHIFLoopbackReq` (L130–163)

**入口**: `CmdHIFLoopbackReq(RTMP_ADAPTER *ad, UINT32 enable, UINT32 qidx)`

**回调**: `CmdHIFLoopbackRsp` (L109-127) — 静态，仅打印status。

**主流程**:
- L137: `msg = AndesAllocCmdMsg(ad, 4)`
- L139-142: 空 → `NDIS_STATUS_RESOURCES`
- L144-151: attr设置, RSP_HANDLER = `CmdHIFLoopbackRsp`
- L152: `AndesInitCmdMsg`
- L154: `enable = (qidx << 16) | (enable & 0xffff)` — 打包参数
- L155: `value = cpu2le32(enable)`
- L157: `AndesAppendCmdMsg(msg, (char *)&value, 4)`
- L158: `ret = AndesSendCmdMsg(ad, msg)`

**被调函数**: 同链1。
**返回值处理**: 同链1。
**异常路径**: L139-142。
**关键变量**: 参数打包 `(qidx << 16) | (enable & 0xffff)`, 命令类型 `MT_HIF_LOOPBACK`。

---

### 链4: `CmdChPrivilege` (L169–233)

**入口**: `CmdChPrivilege(ad, Action, control_chl, central_chl, BW, TXStream, RXStream)`

**前置检查**:
- L177-181: `if (central_chl == 0) return -1` — 直接返回，**不经过error标签**

**主流程**:
- L187: `msg = AndesAllocCmdMsg(ad, sizeof(struct _CMD_CH_PRIVILEGE_T))`
- L189-192: 空 → `NDIS_STATUS_RESOURCES; goto error`
- L194-201: attr设置, RSP_HANDLER = NULL
- L202: `AndesInitCmdMsg`
- L203: `os_zero_mem(&ch_privilege, ...)`
- L204-225: 频宽逻辑:
  - `BAND_WIDTH_20` → `CMD_CH_PRIV_SCO_SCN`
  - `BAND_WIDTH_40` → 根据 control/central 关系判断 SCA/SCB
  - 其他 → 打印unknown（**无错误返回**，继续执行）
  - central_chl > 14 → `CMD_CH_PRIV_BAND_A` else `CMD_CH_PRIV_BAND_G`
  - 固定 `ucRfChannelWidth = CMD_CH_PRIV_CH_WIDTH_20_40`
  - 固定 `ucReqType = CMD_CH_PRIV_REQ_JOIN`
- L226: `AndesAppendCmdMsg`
- L228: `ret = AndesSendCmdMsg(ad, msg)`

**被调函数**: 同链1。
**异常路径**: L177(central_chl=0)直接return -1; L189-192(msg空)跳error; L215-217(未知BW)只打印不return——**静默错误**。
**关键变量**: `_CMD_CH_PRIVILEGE_T` 各字段, `CMD_CH_PRIVILEGE` 命令类型。

---

### 链5: `CmdAccessRegWrite` (L236–270) + `CmdAccessRegRead` (L284–318)

**结构与链1/2相同的模式**:
- `CmdAccessRegWrite` (L236-270): SET操作，无回调，使用`CMD_ACCESS_REG`命令类型
- `CmdAccessRegReadCb` (L273-281): 静态回调，与`CmdInitAccessRegReadCb`逻辑相同
- `CmdAccessRegRead` (L284-318): QUERY操作，注册`CmdAccessRegReadCb`

**区别**: 命令类型为 `CMD_ACCESS_REG` (非 `INIT_CMD_ACCESS_REG`)。

**异常路径**: 同链1/2。

---

### 链6: `CmdIOWrite32` (L321–341) / `CmdIORead32` (L344–365)

**入口**: `CmdIOWrite32(void *hdev_ctrl, UINT32 Offset, UINT32 Value)`

**分支逻辑**:
- L330: `if (Ctl->fwdl_ctrl.stage == FWDL_STAGE_FW_RUNNING)`
  - **FW运行分支**:
    - `#ifdef WIFI_UNIFIED_COMMAND` (L333-337): `if (cap->uni_cmd_support)` → `UniCmdMultipleMacRegAccessWrite` else `MtCmdMultipleMacRegAccessWrite`
  - **FW未运行分支**: L340: `CmdInitAccessRegWrite(ad, Offset, Value)`

**被调函数追溯**:

| 函数 | 定义位置 | 边界 |
|---|---|---|
| `hc_get_mcu_ctrl` | `include/hdev_ctrl.h:275` | 内联/开源 |
| `hc_get_hdev_privdata` | `include/hdev_ctrl.h:281` | 内联/开源 |
| `hc_get_chip_cap` | `include/hdev_ctrl.h:229` | 内联/开源 |
| `UniCmdMultipleMacRegAccessWrite` | `chip/mcu/cmm_fw_uni_cmd.c:8737` | 开源(uni cmd层) |
| `MtCmdMultipleMacRegAccessWrite` | `chip/mcu/mt_cmd.c:2894` | 开源(mt_cmd.c) |
| `CmdInitAccessRegWrite` | 同文件L24 | 本文件 |

**`CmdIORead32` (L344–365)**: 对称结构，读路径使用 `MtCmdMultipleMacRegAccessRead`(mt_cmd.c:2842) / `UniCmdMultipleMacRegAccessRead`(cmm_fw_uni_cmd.c:8723)。

**异常路径**: 无显式错误检查——`hc_get_*` 系列假定hdev_ctrl有效。
**关键变量**: `Ctl->fwdl_ctrl.stage` 决定使用INIT还是RUNNING路径。

---

### 链7: `EventExtNicCapability` (L368–385) + `CmdNicCapability` (L431–458)

**入口**: `CmdNicCapability(RTMP_ADAPTER *pAd)`

**回调**: `EventExtNicCapability` (L368-385) — 静态，仅打印固件日期码和版本码。

**主流程**:
- L437: `msg = AndesAllocCmdMsg(pAd, 0)` — **0长度载荷**
- L439-442: 空 → `NDIS_STATUS_RESOURCES`
- L444-451: attr设置，`EXT_CMD_NIC_CAPABILITY`, `RSP_EXPECT_SIZE = 28`
- L452: `AndesInitCmdMsg`
- L453: `ret = AndesSendCmdMsg(pAd, msg)`

**异常路径**: L439-442。

---

### 链8: `CmdExtRtsThenCtsRetryCnt` (L387–429)

**入口**: `CmdExtRtsThenCtsRetryCnt(pAd, u2WlanIdx, u1Tid, u1RtsFailThenCtsRetryCnt)`

**主流程**:
- L398: `msg = AndesAllocCmdMsg(pAd, sizeof(struct EXT_CMD_SET_RTS_THEN_CTS_RETRY))`
- L400-403: 空 → `NDIS_STATUS_RESOURCES`
- L405-412: attr设置，`EXT_CID/EXT_CMD_ID_RTS_THEN_CTS`, SET操作
- L413: `AndesInitCmdMsg`
- L416-418: 填充rRtsThenCtsRetry结构
- L419: `AndesAppendCmdMsg`
- L425: `ret = AndesSendCmdMsg(pAd, msg)`

---

### 链9: `EventExtCmdResult` (L461–474) + `CmdTxContinous` (L476–605) — 条件编译 `#ifdef CONFIG_ATE`

**入口**: `CmdTxContinous(pAd, PhyMode, BW, PriCh, Mcs, WFSel, onoff)`

**回调**: `EventExtCmdResult` (L461-474) — 静态，`#ifdef CONFIG_ATE`内，打印扩展CID和状态。

**主流程**:
- L488: `msg = AndesAllocCmdMsg(pAd, sizeof(ContiTXParam))`
- L490-493: 空 → error
- L495-502: attr设置，`EXT_CID/EXT_CMD_RF_TEST`, `INIT_CMD_SET_AND_WAIT_RETRY_RSP`
- L503: `AndesInitCmdMsg`
- L504-598: 填充 `_CMD_TEST_CTRL_T`:
  - onoff=0 → `CONTINUOUS_TX_STOP`; else → `CONTINUOUS_TX_START`
  - 频宽逻辑(L515-518)
  - PhyMode分CCK/OFDM/HT/VHT编码(L522-591)
  - `u2RateCode = Mcs << 6 | TXDRate`(L593)
  - `CFG_BIG_ENDIAN` 条件转换(L594-598)
- L599: `AndesAppendCmdMsg`
- L600: `ret = AndesSendCmdMsg(pAd, msg)`

**异常路径**: L490-493(msg空), 频宽/PhyMode条件分支中部分缺else的隐含值。
**条件编译**: `#ifdef CONFIG_ATE` 包围L460-666，**当前配置不编译则跳过此链**。
**关键变量**: `_CMD_TEST_CTRL_T` 联合体, `CONTINUOUS_TX_START/STOP`。

---

### 链10: `CmdTxTonePower` (L607–665) — 条件编译 `#ifdef CONFIG_ATE`

**入口**: `CmdTxTonePower(pAd, type, dec)`

**模式**: 与链9相同的ATE测试框架，使用`EXT_CMD_RF_TEST`。
**新增依赖**: `pAd->ATECtrl`, `ATECtrl->tx_ant` antenna选择。

**异常**: L617-620 msg空。

---

### 链11: `AndesCoexOP` (L670–766) — 条件编译 `#ifdef COEX_SUPPORT`

**入口**: `AndesCoexOP(pAd, Status)`

**主流程**:
- L684: `msg = AndesAllocCmdMsg(pAd, sizeof(EXT_CMD_COEXISTENCE_T))`
- L686-689: 空 → error
- L691-698: attr设置，`EXT_CID/EXT_CMD_BT_COEX`, SET
- L699: `AndesInitCmdMsg`
- L700-743: switch(Status):
  - `STATUS_RADIO_ON/OFF` → 设置/清除 `COEX_STATUS_RADIO_ON`
  - `STATUS_SCAN_G_BAND/LINK_UP/LINK_DOWN/BT_OVER_WIFI` → 类似位操作
  - default: 空（**静默**）
- L745-748: `if (SetBtWlanStatus == pAd->BtWlanStatus) goto error` — **状态未变化时静默跳过**
- L752-754: `CFG_BIG_ENDIAN` 条件
- L755-756: `os_move_mem(coext_t.aucData, &coex_status, ...)`
- L757-758: `hex_dump`
- L759-760: `AndesAppendCmdMsg`
- L761: `ret = AndesSendCmdMsg(pAd, msg)`

**异常路径**: L686-689(msg空); L745-748(状态无变化→goto error); L741(default空)。
**关键变量**: `pAd->BtWlanStatus` 位域, `COEX_WIFI_STATUS_UPDATE_T`。

---

### 链12: `AndesCoexProtectionFrameOP` (L768–811) — `#ifdef COEX_SUPPORT`

**入口**: `AndesCoexProtectionFrameOP(pAd, Mode, Rate)`

**流程**: 与链11相同的Coex框架，`ucSubOpCode = COEX_SET_PROTECTION_FRAME`。

---

### 链13: `AndesCoexBSSInfo` (L814–863) — `#ifdef COEX_SUPPORT`

**入口**: `AndesCoexBSSInfo(pAd, Enable, bQoS)`

**流程**: Coex框架，`ucSubOpCode = COEX_UPDATE_BSS_INFO`。
**关键变量**: `coex_bss_info.u4BSSPresence[0]` / `u4IsQBSS[0]`。

---

### 链14: `WtblTlvBufferAlloc` (L868–883)

**入口**: `WtblTlvBufferAlloc(pAd, u4AllocateSize)`

- L872: `net_pkt = RTMP_AllocateFragPacketBuffer(pAd, u4AllocateSize)`
- L874-878: 空 → return NULL

**被调函数**: `RTMP_AllocateFragPacketBuffer` — NDIS封装层，开源。
**异常路径**: L874-878。

---

### 链15: `WtblTlvBufferAppend` (L885–903)

**入口**: `WtblTlvBufferAppend(pWtblTlvBuffer, u2Type, u2Length, pNextWtblTlvBuffer)`

- L888-898: 非空检查 → 填充 `P_CMD_WTBL_GENERIC_TLV_T` 头部 → `os_move_mem(OS_PKT_TAIL_BUF_EXTEND(...), ...)`
- L900-901: else → 打印错误（**静默**）

**被调函数**: `OS_PKT_TAIL_BUF_EXTEND` — 宏，开源。

---

### 链16: `WtblTlvBufferFree` (L906–916)

**入口**: `WtblTlvBufferFree(pAd, pWtblTlvBuffer)`

- L908-915: `RTMPFreeNdisPacket(pAd, pWtblTlvBuffer)`

---

### 链17: `pTlvAppend` (L918–939)

**入口**: `pTlvAppend(pTlvBuffer, u2Type, u2Length, pNextTlvBuffer, pu4TotalTlvLen, pucTotalTlvNumber)`

- L921-933: 非空 → 填充TLV头部(L922-925) → 更新总长度和数量(L926-927) → `os_move_mem`(L928) → 返回 `pTlvBuffer + u2Length`
- L934-938: else → 打印错误，return NULL

---

### 链18: `CmdExtTlvUpdateRsp` (L941–952) + `CmdExtTlvBufferSend` (L955–989)

**入口**: `CmdExtTlvBufferSend(pAd, ExtCmdType, pTlvBuffer, u4TlvLength)`

**回调**: `CmdExtTlvUpdateRsp` (L941-952) — 静态，打印结果。
**主流程**:
- L965: `msg = AndesAllocCmdMsg(pAd, sizeof(CMD_STAREC_COMMON_T))`
- L967-970: 空 → error
- L972-979: attr设置，`EXT_CID`, `INIT_CMD_SET_AND_WAIT_RETRY_RSP`, `RSP_EXPECT_SIZE=8`
- L980: `AndesInitCmdMsg`
- L982: `AndesAppendCmdMsg(msg, (char *)pTlvBuffer, u4TlvLength)`
- L984: `ret = AndesSendCmdMsg(pAd, msg)`

---

### 链19: `CmdExtWtblUpdateCb` (L992–1013) + `CmdExtWtblUpdate` (L1015–1534)

**入口**: `CmdExtWtblUpdate(pAd, u2WlanIdx, ucOperation, pBuffer, u4BufferLen)`

**这是段1中最核心的函数**，处理WTBL(无线表)更新，支持4种操作。

**回调**: `CmdExtWtblUpdateCb` (L992-1013):
- L1000-1007: `pRspPayload == NULL` → 仅打印结果
- L1008-1012: else → `os_move_mem(pRspPayload, pData, u4Len)` — 复制查询结果

**主函数完整流程**:

1. **Unified Command分流** (L1030-1036):
   - `#ifdef WIFI_UNIFIED_COMMAND`: 若 `pChipCap->uni_cmd_support` → `return UniCmdWtblUpdate(pAd, ...)`
   - 这是**条件编译切换到不同API路径**的典型模式

2. **分配命令消息** (L1037):
   - L1037: `msg = AndesAllocCmdMsg(pAd, MAX_BUF_SIZE_OF_WTBL_INFO + 100)`
   - L1039-1042: 空 → `goto Error0`

3. **TLV扫描计数** (L1047-1066):
   - while循环遍历TLV链表: 读取 `pWtblGenericTlv->u2Tag`, `u2Length`
   - L1055-1059: `u2Length == 0` → `NDIS_STATUS_INVALID_DATA; break`
   - L1062: `u8EnableFeature |= ((UINT64)1 << pWtblGenericTlv->u2Tag)` — 位图标记
   - L1068-1069: `if (Ret != 0) goto Error1`

4. **操作类型分支** (L1079-1106):
   - `RESET_WTBL_AND_SET` (L1079): reset+set → `u2Len=8`, `pRspPayload=NULL`
   - `SET_WTBL` (L1085): set → `u2Len=8`, `pRspPayload=NULL`
   - `QUERY_WTBL` (L1091): query → `u2Len = u4BufferLen + 20 + sizeof(CMD_WTBL_UPDATE_T)`, `pRspPayload = (UINT32 *)pBuffer`
   - `RESET_ALL_WTBL` (L1097): → `u2Len=8`, `pRspPayload=NULL`
   - default (L1103): `return NDIS_STATUS_FAILURE`

5. **Attr设置与发送** (L1108-1518):
   - L1108-1116: SET_CMD_ATTR_* + AndesInitCmdMsg
   - L1117-1120: WCID_SET_H_L + AndesAppendCmdMsg(CmdWtblUpdate头)
   - L1129-1511: **TLV处理大switch**（见下方子链19a–19u）
   - L1513: `AndesAppendCmdMsg(msg, (PUCHAR)pBuffer, u4BufferLen)` — **追加整个原始TLV buffer**
   - L1516-1517: 特殊逻辑：若最后一个TLV是`WTBL_SECURITY_KEY_V2`且操作为`SET_WTBL` → `call_fw_cmd_notifieriers(WO_CMD_STA_REC, pAd, msg->net_pkt)`
   - L1518: `Ret = AndesSendCmdMsg(pAd, msg)`

6. **错误处理**:
   - Error1 (L1521-1528): `if (msg) AndesFreeCmdMsg(msg)` → 打印错误 → return Ret
   - Success/Error0 (L1529-1533): 打印 → return Ret

**异常路径**:
- L1050-1054: pWtblGenericTlv为NULL
- L1055-1059: u2Length=0 → 无效数据
- L1068-1069: 扫描出错
- L1080/1086/1092/1098: 参数不匹配 → return NDIS_STATUS_FAILURE（**不释放msg导致泄漏？** 是的，这些路径在分配msg之后直接return没有释放）
- L1521-1528: 显式释放msg

**关键变量**:
- `u8EnableFeature`: 64位位图标记启用的TLV tag
- `ucOperation`: RESET_WTBL_AND_SET(0)/SET_WTBL(1)/QUERY_WTBL(2)/RESET_ALL_WTBL(3)
- `pRspPayload`: 指向调用者buffer（仅QUERY时非空）

---

#### 子链19a: WTBL_GENERIC (Tag=0, L1139–1165)

**条件**: `RESET_WTBL_AND_SET || SET_WTBL` → 打印参数，`CFG_BIG_ENDIAN`转换`u2PartialAID`。
**QUERY时**: 无操作。

#### 子链19b: WTBL_RX (Tag=1, L1168–1182)

条件同上，打印`ucRcid/ucRca1/ucRca2/ucRv`。

#### 子链19c: WTBL_HT (Tag=2, L1185–1199)

打印`ucHt/ucLdpc/ucAf/ucMm`。

#### 子链19d: WTBL_VHT (Tag=3, L1202–1216)

打印`ucLdpcVht/ucDynBw/ucVht/ucTxopPsCap`。

#### 子链19e: WTBL_PEER_PS (Tag=4, L1219–1232)

打印`ucDuIPsm/ucIPsm`。

#### 子链19f: WTBL_TX_PS (Tag=5, L1235–1246)

打印`ucTxPs`。

#### 子链19g: WTBL_HDR_TRANS (Tag=6, L1249–1263)

打印`ucTd/ucFd/ucDisRhtr`。

#### 子链19h: WTBL_SECURITY_KEY (Tag=7, L1266–1283)

打印密钥参数。

#### 子链19i: WTBL_BA (Tag=8, L1286–1317)

**分支**: `ucBaSessionType == BA_SESSION_RECP`(接收方) vs Originator(发起方)，打印不同参数组。
`CFG_BIG_ENDIAN`: 转换`u2Sn/u2BaWinSize`(L1313-1314)。

#### 子链19j: WTBL_RDG (Tag=9, L1320–1332)

打印`ucRdgBa/ucR`。

#### 子链19k: WTBL_PROTECTION (Tag=10, L1335–1347)

打印`ucRts`。

#### 子链19l: WTBL_CLEAR (Tag=11, L1350–1367)

注释说明位定义: PSM/BA/Rx Counter/Tx Counter/ADM Counter/Cipher key。
打印`ucClear`。

#### 子链19m: WTBL_BF (Tag=12, L1370–1386)

打印波束成形参数。

#### 子链19n: WTBL_SMPS (Tag=13, L1389–1400)

打印空间复用省电参数。

#### 子链19o: WTBL_RAW_DATA_RW (Tag=14, L1403–1418)

**无SET/QUERY条件限制** — 所有操作都打印。`CFG_BIG_ENDIAN`转换。

#### 子链19p: WTBL_PN (Tag=15, L1421–1432)

打印PN(包序号)。

#### 子链19q: WTBL_SPE (Tag=16, L1435–1446)

打印SPE索引。

#### 子链19r: WTBL_SECURITY_KEY_V2 (Tag=17, L1449–1462)

打印`ucAddRemove/ucEntryCount`。

#### 子链19s: WTBL_RATE (Tag=18, L1466–1476) — 条件 `#ifdef MGMT_TXPWR_CTRL`

SET_WTBL时打印rate。

#### 子链19t: WTBL_PWR_OFFSET (Tag=19, L1479–1489) — 条件 `#ifdef MGMT_TXPWR_CTRL`

SET_WTBL时打印功率偏移。

#### 子链19u: default (L1492–1497)

打印Unknown tag。

---

### 链20: `WtblDwQuery` (L1536–1548)

**入口**: `WtblDwQuery(pAd, u2WlanIdx, ucWtbl1234, ucWhichDW)`

- L1545-1546: `CmdExtWtblUpdate(pAd, u2WlanIdx, QUERY_WTBL, &rWtblRawDataRwWtblDw, ...)`
- L1547: `return rWtblRawDataRwWtblDw.u4DwValue`

**问题**: **`CmdExtWtblUpdate`的返回值被忽略**! 无论命令是否发送成功，都直接返回结构体中的`u4DwValue`(可能为0或未修改的值)。

---

### 链21: `WtblDwSet` (L1550–1565)

**入口**: `WtblDwSet(pAd, u2WlanIdx, ucWtbl1234, ucWhichDW, u4DwMask, u4DwValue)`

- L1562-1563: `ret = CmdExtWtblUpdate(pAd, u2WlanIdx, SET_WTBL, ...)`
- L1564: `return ret`

---

### 链22: `WtblResetAndDWsSet` (L1567–1601)

**入口**: `WtblResetAndDWsSet(pAd, u2WlanIdx, ucWtbl1234, dw_cnt, dw_set)`

- L1577-1598: for循环，每个DW条目发送一次`CmdExtWtblUpdate`:
  - 第0次: `cmd_op = RESET_WTBL_AND_SET`
  - 之后: `cmd_op = SET_WTBL`
- 每次填充 `CMD_WTBL_RAW_DATA_RW_T` 结构

---

### 链23: `CmdExtDevInfoUpdateRsp` (L1610–1627) + `CmdExtDevInfoUpdate` (L1733–1812)

**入口**: `CmdExtDevInfoUpdate(pAd, OwnMacIdx, OwnMacAddr, BandIdx, Active, u8EnableFeature)`

**回调**: `CmdExtDevInfoUpdateRsp` (L1610-1627) — 静态，检查`u4Status != 0`打印BUG。

**主流程**:
- L1748: `msg = AndesAllocCmdMsg(pAd, MAX_BUF_SIZE_OF_DEVICEINFO)`
- L1750-1753: 空 → error
- L1756-1759: 遍历u8EnableFeature的位 → 统计ucTLVNumber
- L1766-1773: attr设置，`EXT_CMD_ID_DEVINFO_UPDATE`, `INIT_LEN_VAR_CMD_SET_AND_WAIT_RETRY_RSP`, `RSP_EXPECT_SIZE=sizeof(EVENT_DEVINFO_UPDATE_T)`
- L1774: `AndesInitCmdMsg`
- L1776-1781: 填充 `CMD_DEVINFO_UPDATE_T` 头部
- L1783-1803: `if (u8EnableFeature & DEVINFO_ACTIVE_FEATURE)` → 填充 `CMD_DEVINFO_ACTIVE_T` 并append
- L1806: `call_fw_cmd_notifieriers(WO_CMD_DEV_INFO, pAd, msg->net_pkt)`
- L1807: `ret = AndesSendCmdMsg(pAd, msg)`

**被调函数**: `call_fw_cmd_notifieriers` — 定义在 `andes_core.c:1046`，通过通知链广播命令(用于WOE/WED旁路)。

---

### 链24: StaRec 回调族 (L1610–1711)

所有StaRec回调共享类似模式：

| 回调函数 | 行号 | 功能 |
|---|---|---|
| `CmdExtStaRecUpdateRsp` | L1629-1650 | 更新响应，取`u4Status`写入`msg->cmd_return_status` |
| `CmdExtStaRecDeleteRsp` | L1652-1680 | 删除响应，成功则`pEntry->sta_rec_valid = FALSE` |
| `CmdExtStaRecInsertRsp` | L1682-1711 | 插入响应，成功则`pEntry->sta_rec_valid = TRUE` |
| `CmdExtBssInfoUpdateRsp` | L1713-1730 | BSS信息更新响应 |

**关键行为**:
- `CmdExtStaRecDeleteRsp` L1669: `pEntry = entry_get(ad, wcid)` — `entry_get` 定义在 `common/mgmt/mgmt_entrytb.c:4190` (`return &mac_ad->MacTab->Content[wcid]`)
- L1670: `pEntry->sta_rec_valid = FALSE` — 标记状态
- `msg->cmd_return_status` 字段: `include/mcu/mt_cmd.h:483` — `UINT32 cmd_return_status` 在 `struct cmd_msg` 中

---

### 链25: `StaRecUpdateBasic` (L1816–1886)

**入口**: `StaRecUpdateBasic(pAd, msg, args)` — 函数指针签名 `INT32 (*)(RTMP_ADAPTER*, struct cmd_msg*, VOID*)`

**流程**:
- L1818-1828: 获取 `STA_REC_CFG_T *pStaRecCfg`, `MAC_TABLE_ENTRY *pEntry`
- L1830-1835: 填充 `CMD_STAREC_COMMON_T`: `u2Tag=STA_REC_BASIC_STA_RECORD`, `u2ExtraInfo=STAREC_COMMON_EXTRAINFO_V2`
- L1837-1838: `IsNewSTARec` → 设置 `STAREC_COMMON_EXTRAINFO_NEWSTAREC`
- `CONFIG_AP_SUPPORT` (L1840-1849): 从pEntry获取`ucIsQBSS`和`u2AID`
- `CONFIG_STA_SUPPORT` (L1850-1861): 从pEdca获取`ucIsQBSS`, 从`pStaCfg->StaActive.Aid`获取AID
- L1863-1869: 填充MAC地址(pEntry存在则用`pEntry->Addr`, 否则用`BROADCAST_ADDR`)
- L1879-1883: `CFG_BIG_ENDIAN` 转换
- L1884: `AndesAppendCmdMsg`

**被调函数**:
- `tr_entry_get` — 开源(entry table)
- `GetStaCfgByWdev` — 开源(wdev->sta_cfg)
- `hwifi_get_edca` — `hwifi`层，开源
- `CLIENT_STATUS_TEST_FLAG` — 宏

---

### 链26: `StaRecUpdateRa` (L1888–1905) — `#ifdef RACTRL_FW_OFFLOAD_SUPPORT`

**入口**: `StaRecUpdateRa(pAd, msg, args)`

- L1897: `StaRecAutoRateParamSet(&pEntry->RaEntry, &CmdStaRecAutoRate)` — **边界**: 速率控制参数设置
- L1899: `AndesAppendCmdMsg`

**被调函数**: `StaRecAutoRateParamSet` — 定义可能在 `hw_ctrl/phy/rate_ctrl/` 下。

---

### 链27: `StaRecUpdateRaUpdate` (L1907–1925) — `#ifdef RACTRL_FW_OFFLOAD_SUPPORT`

- L1916-1917: `StaRecAutoRateUpdate(&pEntry->RaEntry, &pEntry->RaInternal, pStaRecCfg->pRaParam, &CmdStaRecAutoRateUpdate)`

---

### 链28: `StaRecUpdateBf` (L1928–1942) — `#ifdef TXBF_SUPPORT`

- L1936: `StaRecBfUpdate(pEntry, &CmdStaRecBf)` — **边界**: Beamforming更新

---

### 链29: `StaRecUpdateBfee` (L1945–1960) — `#if defined(TXBF_SUPPORT) && defined(DOT11_HE_AX)`

- L1953: `StaRecBfeeUpdate(pEntry, &CmdStaRecBfee)` — **边界**: Beamformee更新

---

### 链30: `StaRecUpdateAmsdu` (L1963–1989)

- L1971-1973: Tag=STA_REC_AMSDU, 填充`ucMaxMpduSize`和`ucMaxAmsduNum`
- L1975-1979: `#ifdef TX_AGG_ADJUST_WKR`: `tx_check_for_agg_adjust(pAd, pEntry)` → 若TRUE则`ucMaxMpduSize=0`

---

### 链31: `StaRecUpdateHwAmsdu` (L1992–2015) — `#ifdef HW_TX_AMSDU_SUPPORT`

- L1997: `cap = hc_get_chip_cap(pAd->hdev_ctrl)`
- L2004: `CmdStaRecAmsdu.ucMaxAmsduNum = cap->hw_max_amsdu_nums`
- L2005: `CmdStaRecAmsdu.ucAmsduEnable = TRUE`

---

### 链32: `StaRecUpdateTxProc` (L2017–2110)

**入口**: `StaRecUpdateTxProc(pAd, msg, args)`

**复杂条件编译路径**:
- `VLAN_SUPPORT` (L2042-2049): VLAN标签判断 → `u4TxProcFlag = 0` 或 `RVLAN`
- `MAP_R2` (L2051-2062): `IS_MAP_R2_ENABLE` → `u4TxProcFlag = 0`, 调`AsicRxHeaderTransCtl`
- `APCLI_AS_WDS_STA_SUPPORT / MBSS_AS_WDS_AP_SUPPORT` (L2063-2069): VLAN标签时调`AsicRxHeaderTransCtl`
- `CONFIG_CSO_SUPPORT` (L2070-2077): Checksum offload → `IPCSO | TCPUDPCSO`
- `CONFIG_STA_SUPPORT` (L2078-2094): ACM位标志
- L2101-2108: Append后，若`rx_policy_is_set` → 更新所有`VLAN_Policy[RX_VLAN]=2`

**被调函数**: `AsicRxHeaderTransCtl` — ASIC硬件控制层，**边界**。

---

### 链33–40: HT/VHT/HE/MU-RU/MU-EDCA更新函数

**条件编译层级**:
```
DOT11_N_SUPPORT                    (L2112-2408)
  ├── StaRecUpdateHtInfo           (L2113-2137)
  ├── DOT11_VHT_AC
  │   └── StaRecUpdateVhtInfo     (L2140-2180)
  └── DOT11_HE_AX                  (L2183-2406)
      ├── sta_rec_update_he_info   (L2184-2264)
      ├── sta_rec_update_muru_info (L2266-2374)
      └── sta_rec_update_mu_edca   (L2376-2404)
```

**各函数关键调用**:

| 函数 | 关键调用 | 边界类型 |
|---|---|---|
| `StaRecUpdateHtInfo` | `os_move_mem(&CmdStaRecHtInfo.u2HtCap, &pEntry->HTCapability.HtCapInfo, ...)` | 开源(结构体访问) |
| `StaRecUpdateVhtInfo` | `wlan_config_get_vht_bw_sig(pEntry->wdev)` (L2162) | 开源 |
| `sta_rec_update_he_info` | 从`he_sta_mac_info/phy_info/mcs`填充`CMD_STAREC_HE_INFO_T` | 开源 |
| `sta_rec_update_muru_info` | `wlan_config_get_mu_dl_ofdma/ul_ofdma/dl_mimo/ul_mimo` (L2293-2296) | 开源 |
| `sta_rec_update_mu_edca` | `NdisCopyMemory(&mu_edca_info.arMUEdcaParams[0], &pEntry->arMUEdcaParams[0], ...)` (L2392-2394) | 开源 |

---

### 链41: `StaRecUpdateApPs` (L2410–2457)

**入口**: `StaRecUpdateApPs(pAd, msg, args)`

- L2428-2434: 遍历4个AC，检查`bAPSDCapablePerAC`和`bAPSDDeliverEnabledPerAC`
- L2436-2439: 填充`CMD_STAREC_PS_T`

---

### 链42: `fill_key_install_cmd` (L2460–2491)

**入口**: `fill_key_install_cmd(asic_sec_info, is_sta_rec_update, wtbl_security_key, cmd_len)`

- L2468-2469: `*wtbl_security_key != NULL` → `return NDIS_STATUS_FAILURE`
- L2471: `os_alloc_mem(NULL, (UCHAR **)wtbl_security_key, sizeof(CMD_WTBL_SECURITY_KEY_T))` — **动态分配**
- L2472-2475: 分配失败 → 打印错误，return
- L2490: `return fill_wtbl_key_info_struc(asic_sec_info, wtbl_security_key_ptr)` — **边界**: 密钥信息填充

---

### 链43: `fill_key_install_cmd_v2` (L2495–2541)

**入口**: `fill_key_install_cmd_v2(asic_sec_info, is_sta_rec_update, wtbl_security_key, cmd_len)`

**动态大小计算** (L2507-2523):
- WEP → + `CMD_WTBL_SEC_CIPHER_WEP_T`
- TKIP → + `CMD_WTBL_SEC_CIPHER_TKIP_T`
- CCMP/GCMP → + `CMD_WTBL_SEC_CIPHER_AES_T`
- BIP → + `CMD_WTBL_SEC_CIPHER_BIP_T`
- BIGTK → + `CMD_WTBL_SEC_CIPHER_BIP_T`

- L2525: `os_alloc_mem(NULL, (UCHAR **)wtbl_security_key, size)`
- L2540: `return fill_wtbl_key_info_struc_v2(asic_sec_info, wtbl_security_key_ptr)` — **边界**

---

### 链44: `fill_key_install_uni_cmd_dynsize_check_v2` (L2544–2569) — `#ifdef WIFI_UNIFIED_COMMAND`

**不分配内存，只计算大小**。

---

### 链45: `fill_key_install_uni_cmd_v2` (L2571–2599) — `#ifdef WIFI_UNIFIED_COMMAND`

**入口**: `fill_key_install_uni_cmd_v2(hdev_ctrl, asic_sec_info, is_sta_rec_update, wtbl_security_key)`

- L2598: `return fill_uni_cmd_wtbl_key_info_struc_v2(hdev_ctrl, asic_sec_info, wtbl_security_key_ptr)` — **边界**: Unified command层密钥填充

---

### 链46: `StaRecUpdateSecKey` (L2602–2624)

**入口**: `StaRecUpdateSecKey(pAd, msg, args)`

- L2612: `chip_fill_key_install_cmd(pAd->hdev_ctrl, asic_sec_info, STAREC_SEC_KEY_METHOD, &wtbl_security_key, &cmd_len)` — **边界**，通过函数指针分发到芯片层
- L2614-2618: `CFG_BIG_ENDIAN` 转换
- L2621: `AndesAppendCmdMsg(msg, (char *)wtbl_security_key, cmd_len)`
- L2622: `os_free_mem(wtbl_security_key)` — **动态分配后立即释放**(内容已在append时复制)

**被调函数**: `chip_fill_key_install_cmd` — 定义在 `hw_ctrl/cmm_chip.c:653`，是芯片抽象层分发函数。

---

### 链47: `StaRecUpdateWtbl` (L2626–2965)

**入口**: `StaRecUpdateWtbl(pAd, msg, args)` — **段1中最复杂的StaRec处理函数**

**流程**:

1. **内存分配** (L2655-2662):
   - `os_alloc_mem(pAd, &pStarec_wtbl, sizeof(CMD_STAREC_WTBL_T))`
   - L2657-2658: 空 → return -1

2. **BCMC分支 vs 普通分支** (L2664-2835):
   - `IsBCMCWCID = (ConnectionType == CONNECTION_INFRA_BC)`

3. **BCMC路径** (L2671-2717):
   - L2676: `rWtblGeneric.ucMUARIndex = 0x0e`
   - L2678: `aucPeerAddress = BROADCAST_ADDR`
   - L2681-2708: STA模式下查找BSS信息中的AP MAC
   - L2697: `OS_SEM_LOCK(&pWifiSysInfo->lock)` — **信号量加锁**
   - L2699: `DlListForEach` 遍历BSS列表
   - L2707: `OS_SEM_UNLOCK`

4. **普通路径** (L2718-2834):
   - L2722-2733: pEntry为NULL → 打印错误，释放pStarec_wtbl，return -1
   - L2739-2744: Generic: QoS, PartialAID(AID), MUARIndex, PeerAddress
   - L2751-2767: HdrTrans根据wdev_type设置:
     - STA/REPEATER: `Fd=0, Td=1`
     - AP: `Fd=1, Td=0`
     - WDS: `Fd=1, Td=1`
   - `A4_CONN` (L2769-2774)
   - `APCLI_AS_WDS_STA_SUPPORT` (L2775-2780)
   - `HDR_TRANS_RX_SUPPORT` (L2781-2788): TKIP → `ucDisRhtr=1`
   - `DOT11_N_SUPPORT` (L2789-2834): HT/VHT参数填充

5. **TXBF路径** (L2839-2870): `#ifdef TXBF_SUPPORT`
   - 非BCMC时设置BF参数

6. **TLV拼装** (L2875-2964):
   - 使用`pTlvAppend`按序拼装所有WTBL TLV:
     - Generic (Tag=0), RX (Tag=1)
     - `DOT11_N_SUPPORT`: HT (Tag=2), RDG (Tag=9), SMPS (Tag=13)
     - `DOT11_VHT_AC`: VHT (Tag=3)
     - TX_PS (Tag=5), HDR_TRANS (Tag=6)
     - `TXBF_SUPPORT`: BF (Tag=12)
     - SPE (Tag=16)
   - L2958-2960: 设置`pCmdWtblUpdate`头部
   - L2962: `AndesAppendCmdMsg(msg, (char *)pStarec_wtbl, sizeof(CMD_STAREC_WTBL_T))`
   - L2963: `os_free_mem(pStarec_wtbl)`

**异常路径**: L2657-2658(分配失败); L2722-2733(pEntry空 → 释放后return -1);
**信号量**: L2697/L2707 `OS_SEM_LOCK/UNLOCK` 保护BSS链表遍历。

---

### 链48: `StaRecHandle[]` 函数指针表 (L2967–3006)

**定义**: `static STAREC_HANDLE_T StaRecHandle[]`

**结构体类型** (mt_cmd.h:2565-2569):
```c
typedef struct _STAREC_HANDLE_T {
    UINT32 StaRecTag;
    UINT32 StaRecTagLen;
    INT32 (*StaRecTagHandler)(struct _RTMP_ADAPTER *pAd, struct cmd_msg *msg, VOID *args);
} STAREC_HANDLE_T;
```

**注册表**:

| 索引 | Tag | Handler | 条件 |
|---|---|---|---|
| 0 | STA_REC_BASIC_STA_RECORD | `StaRecUpdateBasic` | 始终 |
| 1 | STA_REC_RA | `StaRecUpdateRa` | 始终(内容在RACTRL_FW_OFFLOAD_SUPPORT) |
| 2 | STA_REC_RA_COMMON_INFO | NULL | 始终 |
| 3 | STA_REC_RA_UPDATE | `StaRecUpdateRaUpdate` | 始终 |
| 4 | STA_REC_BF | `StaRecUpdateBf` | `TXBF_SUPPORT` |
| 5 | STA_REC_AMSDU | `StaRecUpdateAmsdu` | 始终 |
| 6 | STA_REC_BA | NULL | `CONFIG_AP_SUPPORT && DOT11_N_SUPPORT` |
| 7 | STA_REC_RED | NULL | 始终 |
| 8 | STA_REC_TX_PROC | `StaRecUpdateTxProc` | 始终 |
| 9 | STA_REC_BASIC_HT_INFO | `StaRecUpdateHtInfo` | `DOT11_N_SUPPORT` |
| 10 | STA_REC_BASIC_VHT_INFO | `StaRecUpdateVhtInfo` | `DOT11_N_SUPPORT && DOT11_VHT_AC` |
| 11 | STA_REC_AP_PS | `StaRecUpdateApPs` | 始终 |
| 12 | STA_REC_INSTALL_KEY | `StaRecUpdateSecKey` | 始终 |
| 13 | STA_REC_WTBL | `StaRecUpdateWtbl` | 始终 |
| 14 | STA_REC_HW_AMSDU | `StaRecUpdateHwAmsdu` | `HW_TX_AMSDU_SUPPORT` |
| 15 | STA_REC_BASIC_HE_INFO | `sta_rec_update_he_info` | `DOT11_HE_AX` |
| 16 | STA_REC_MURU | `sta_rec_update_muru_info` | `DOT11_HE_AX` |
| 17 | STA_REC_MUEDCA | `sta_rec_update_mu_edca` | `DOT11_HE_AX` |
| 18 | STA_REC_BFEE | `StaRecUpdateBfee` | `TXBF_SUPPORT && DOT11_HE_AX` |

**注**: `STA_REC_RA_COMMON_T`和`STA_REC_BA`的Handler为NULL——这意味着它们不在此表中执行，可能在别处单独调用。

---

### 链49: WLAN_STATUS 常量与 `CmdExtStaRecUpdate_ReSyncDelete` 声明前导 (L3008–3016)

- L3008-3012: WLAN_STATUS 常量定义（本文件局部）
- L3014: `#define STAREC_RETRY 3`
- L3016: `static INT32 CmdExtStaRecUpdate_ReSyncDelete(...)` — 段2入口

---

## 二、条件编译全分支标注

| 宏 | 行号区域 | 影响 | 当前默认 |
|---|---|---|---|
| `WIFI_UNIFIED_COMMAND` | L326-338, L1030-1036, L2543-2600 | Unified command路径分流 | 未确认(通常最新芯片打开) |
| `CFG_BIG_ENDIAN` | L468-470, L594-598, L752-754, L1155-1157, L1312-1315, L1413-1416, L1504-1507, L1790-1793, L1879-1883, L2095-2099, L2126-2130, L2167-2173, L2251-2257, L2283-2286, L2387-2390, L2446-2450, L2608-2618, L2614-2618 | 大端序转换 | **当前配置否**(MT7988小端) |
| `CONFIG_ATE` | L460-666 | ATE测试命令集 | 通常关闭 |
| `COEX_SUPPORT` | L669-864 | BT/WiFi共存 | 通常打开 |
| `CONFIG_STA_SUPPORT` | L1821, L1850-1861, L2024-2026, L2036-2038, L2078-2094 | STA模式支持 | 通常打开 |
| `CONFIG_AP_SUPPORT` | L1840-1849, L2976-2981 | AP模式支持 | 通常打开 |
| `DOT11_N_SUPPORT` | L2112-2408, L2634-2639, L2789-2834, L2892-2923, L2977-2989 | 802.11n HT支持 | 打开 |
| `DOT11_VHT_AC` | L2139-2181, L2819-2831, L2914-2922, L2986-2988 | 802.11ac VHT支持 | 打开 |
| `DOT11_HE_AX` | L1944-1960, L2183-2406, L2997-3004 | 802.11ax HE支持 | 打开 |
| `TXBF_SUPPORT` | L1927-1961, L2643-2645, L2839-2870, L2938-2950, L2972-2974, L3002-3004 | 波束成形支持 | 打开 |
| `RACTRL_FW_OFFLOAD_SUPPORT` | L1890-1904, L1909-1924 | 速率控制FW卸载 | 通常打开 |
| `HW_TX_AMSDU_SUPPORT` | L1991-2015, L2994-2996 | 硬件AMSDU | 通常打开 |
| `MGMT_TXPWR_CTRL` | L1464-1490 | 管理帧功率控制 | 未确认 |
| `VLAN_SUPPORT` | L2028, L2042-2049 | VLAN支持 | 未确认 |
| `MAP_R2` | L2050-2061 | MAP R2规范 | 未确认 |
| `APCLI_AS_WDS_STA_SUPPORT` | L2028, L2063-2069, L2775-2780 | APCLI as WDS STA | 未确认 |
| `MBSS_AS_WDS_AP_SUPPORT` | L2028, L2063-2069 | MBSS as WDS AP | 未确认 |
| `CONFIG_CSO_SUPPORT` | L2021-2022, L2070-2077 | Checksum offload | 通常打开 |
| `HDR_TRANS_RX_SUPPORT` | L2781-2788 | 头转换RX支持 | 未确认 |
| `A4_CONN` | L2769-2774 | A4连接 | 未确认 |
| `TX_AGG_ADJUST_WKR` | L1975-1980 | TX聚合调整 | 未确认 |
| `WF_RESET_SUPPORT` | andes_core.c:99-102 | WF复位支持 | 未确认 |

---

## 三、有源码汇总（EXPORT_SYMBOL / 函数指针 / 芯片层回调）

| 边界点 | 类型 | 位置 | 备注 |
|---|---|---|---|
| `ctrl->hdev_ops->mcu_tx` | 函数指针 | `hdev_ctrl.c:174` | 芯片注册的MCU发送回调(mt7990/mt7992) |
| `ctrl->hdev_ops->set_wed_pn_check` | 函数指针 | `hdev_ctrl.c:141` | WED PN检查回调 |
| `StaRecAutoRateParamSet` | 函数 | `hw_ctrl/phy/rate_ctrl/` | 速率控制参数设置 |
| `StaRecAutoRateUpdate` | 函数 | `hw_ctrl/phy/rate_ctrl/` | 速率控制更新 |
| `StaRecBfUpdate` | 函数 | `feature/txbf/` | 波束成形更新 |
| `StaRecBfeeUpdate` | 函数 | `feature/txbf/` | Beamformee更新 |
| `fill_wtbl_key_info_struc` | 函数 | OS抽象层 | 密钥安装 |
| `fill_wtbl_key_info_struc_v2` | 函数 | OS抽象层 | 密钥安装v2 |
| `fill_uni_cmd_wtbl_key_info_struc_v2` | 函数 | `cmm_fw_uni_cmd.c` | Unified cmd密钥安装 |
| `chip_fill_key_install_cmd` | 函数 | `hw_ctrl/cmm_chip.c:653` | 芯片分发层 |
| `AsicRxHeaderTransCtl` | 函数 | ASIC控制层 | 硬件头转换控制 |
| `mt_notify_chain_*` | 函数 | 通知链框架 | 用于WOE/WED旁路 |
| `RTMP_AllocateFragPacketBuffer` | 函数 | NDIS封装 | 网络缓冲区分配 |
| `RTMPFreeNdisPacket` | 函数 | NDIS封装 | 网络缓冲区释放 |
| `hif_mcu_alloc_msg` | 函数 | `hw_ctrl/hdev_ctrl.c` | HIF层MCU消息分配 |

---

## 四、返回值未检查位置

| 位置(行) | 函数 | 问题 |
|---|---|---|
| L1545-1547 | `WtblDwQuery` | `CmdExtWtblUpdate`返回值被完全忽略，直接返回结构体字段值 |
| L216-217 | `CmdChPrivilege` | 未知BW仅打印，不返回错误，继续执行 |
| L745-748 | `AndesCoexOP` | 状态无变化时goto error，但error返回的是0(初始值)而非错误码 |
| L1080/1086/1092/1098 | `CmdExtWtblUpdate` | 参数校验失败时直接return，**不释放已分配的msg** → 内存泄漏 |
| L888-901 | `WtblTlvBufferAppend` | 空参数仅打印静默错误 |
| L934-938 | `pTlvAppend` | 空参数返回NULL，调用者需要检查(多数未检查) |

---

## 五、静默错误位置

| 位置(行) | 描述 |
|---|---|
| L66-68 | `CmdInitAccessRegReadCb`中若`wb_buf_in_calbk`为空，`os_move_mem`写到NULL指针 |
| L278-280 | `CmdAccessRegReadCb`同 |
| L215-217 | `CmdChPrivilege`中未知BW仅打印，不返回 |
| L741 | `AndesCoexOP` default分支空 |
| L900-901 | `WtblTlvBufferAppend`空参数仅error级打印 |
| L936-938 | `pTlvAppend`空参数仅error级打印 |
| L1050-1054 | `CmdExtWtblUpdate`中pWtblGenericTlv为NULL时仅打印，break后ret=INVALID_DATA |

---

## 六、函数指针注册和调用位置

| 函数指针 / ops | 注册位置(callback) | 调用位置 |
|---|---|---|
| `ctrl->hdev_ops->mcu_tx` | 芯片层 `mt7990.c` / `mt7992.c` | `hdev_ctrl.c:174` |
| `StaRecHandle[].StaRecTagHandler` | `fw_cmd.c:2967-3006` | 外部调用者(在段2) |
| `attr.rsp.handler` | 各Cmd函数中通过`SET_CMD_ATTR_RSP_HANDLER` | `andes_core.c` 响应处理循环 |
| `attr.rsp.to_handler` | `SET_CMD_ATTR_RSP_HANDLER`宏(仅WIFI_UNIFIED_COMMAND) | 统一命令结果转发 |
| `attr.rsp.wb_buf_in_calbk` | 各Cmd函数通过`SET_CMD_ATTR_RSP_WB_BUF_IN_CALBK` | 回调函数内使用 |
| `unregister_fw_cmd_notifier` | `andes_core.c:1033` — **有EXPORT_SYMBOL** | 外部模块WOE/WED |

---

## 七、有条件声明无定义的函数

| 函数 | 声明位置 | 定义确认 | 状态 |
|---|---|---|---|
| `StaRecAutoRateParamSet` | 未在段1头文件见声明 | 假设在rate_ctrl | 需验证 |
| `StaRecAutoRateUpdate` | 同上 | 同上 | 需验证 |
| `StaRecBfUpdate` | 同上 | 同上 | 需验证 |
| `StaRecBfeeUpdate` | 同上 | 同上 | 需验证 |
| `fill_wtbl_key_info_struc` | `include/mcu/mt_cmd.h:9563` | 声明存在 | 开源 |
| `fill_wtbl_key_info_struc_v2` | `include/mcu/mt_cmd.h:9570` | 声明存在 | 开源 |
| `fill_uni_cmd_wtbl_key_info_struc_v2` | `include/hw_ctrl/cmm_fw_uni_cmd.h` | 声明存在 | 开源 |
| `chip_fill_key_install_cmd` | `include/hw_ctrl/cmm_chip.h:1645` | `hw_ctrl/cmm_chip.c:653` | 开源 |
| `UniCmdWtblUpdate` | `include/hw_ctrl/cmm_fw_uni_cmd.h:1077` | `chip/mcu/cmm_fw_uni_cmd.c:5473` | 开源 |
| `entry_get` | `include/common/mgmt/mgmt_entrytb.h:1068` | `common/mgmt/mgmt_entrytb.c:4190` | 开源 |
| `tr_entry_get` | 假设在entry table | 开源 | 开源 |

---

## 八、涉及的其他模块

| 模块 | 文件路径 | 关系 |
|---|---|---|
| `andes_core.c` | `chip/mcu/andes_core.c` | 命令生命周期管理(Alloc/Init/Append/Free) |
| `hdev_ctrl.c` | `hw_ctrl/hdev_ctrl.c` | `AndesSendCmdMsg`实现，函数指针分发 |
| `mt_cmd.c` | `chip/mcu/mt_cmd.c` | `MtCmdMultipleMacRegAccess*` 传统命令 |
| `cmm_fw_uni_cmd.c` | `chip/mcu/cmm_fw_uni_cmd.c` | `UniCmd*` 统一命令实现 |
| `cmm_chip.c` | `hw_ctrl/cmm_chip.c` | `chip_fill_key_install_cmd` 芯片抽象分发 |
| `rate_ctrl/` | `hw_ctrl/phy/rate_ctrl/` | 速率控制算法(RA) |
| `txbf/` | `feature/txbf/` | 波束成形 |
| `mgmt_entrytb.c` | `common/mgmt/mgmt_entrytb.c` | MAC表项`entry_get` |
| `hif/` | `include/hif/` | HIF层消息分配`hif_mcu_alloc_msg` |
| `mt7990.c` / `mt7992.c` | `chip/mt7990/`或`chip/mt7992/` | **闭源/芯片层** — 注册`hdev_ops`函数指针 |
| WOE/WED | `os/linux/plug_in/whnat/` | 通过`call_fw_cmd_notifieriers`通知链旁路 |

---

## 九、汇总统计

| 项目 | 数值 |
|---|---|
| **1. 调用链总条数** | 49条(含子链19a–19u) |
| **2. 涉及文件清单** | fw_cmd.c(本文件), andes_core.c, hdev_ctrl.c, mt_cmd.c, cmm_fw_uni_cmd.c, cmm_chip.c, mgmt_entrytb.c, rate_ctrl/, txbf/, hif/ 等约15个 |
| **3. 有条件声明无定义的函数** | `StaRecAutoRateParamSet`, `StaRecAutoRateUpdate`, `StaRecBfUpdate`, `StaRecBfeeUpdate`(假设在rate_ctrl/txbf下) |
| **4. 条件编译宏位置汇总** | 共25个宏，分布约100+处，详见第二节 |
| **5. 函数指针注册和调用位置** | 4类: hdev_ops->mcu_tx, StaRecHandle[]表, attr.rsp.handler, attr.rsp.to_handler |
| **6. 返回值未检查位置** | 7处，最严重: `WtblDwQuery`(L1545-1547)完全忽略返回值 |
| **7. 静默错误位置** | 7处，最严重: CmdInitAccessRegReadCb(L66-68)潜在NULL写; CmdExtWtblUpdate(L1080等)的msg泄漏 |
| **8. 涉及的其他模块** | 见第八节，最主要的有源码为芯片层(7990/7992)的`hdev_ops`函数指针注册 |

---

*报告结束。段1的第3016行恰好是`CmdExtStaRecUpdate_ReSyncDelete`函数声明开始，该函数及之后的内容属于段2。*
