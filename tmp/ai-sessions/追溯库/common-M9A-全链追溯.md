# 全链追溯报告：`common/dbg_ctrl.c` + `common/dump.c`

追溯日期：2026-07-11  
目标文件：
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/dbg_ctrl.c`（968行）
- `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/dump.c`（340行）

---

## 第一部分：`dbg_ctrl.c` 全链追溯

### 编译条件总览

| 条件宏 | 行区域 | 作用 |
|--------|--------|------|
| `#ifdef FW_LOG_DUMP` | L21-682 | 固件日志全套基础设施（文件/内存/网络发送） |
| `#ifdef DBG` | L684-968 | 通用调试框架 |
| `#ifdef DBG_ENHANCE` | L685-853 | 增强调试格式（带chip/类别/级别/接口名） |
| `#ifdef CONFIG_AP_SUPPORT` / `#else` | L450-454 | MAC源地址来源选择 |

---

### 调用链 1：`set_fw_log_dest_dir`（L36-60）

**入口**：iwpriv 命令处理 → 解析参数后调用  
**原型**：`INT set_fw_log_dest_dir(RTMP_ADAPTER *pAd, RTMP_STRING *arg)`  

**代码摘要**：
1. 遍历 arg 找到末尾字符（L43-45）
2. 判断末尾是否为 `/`，决定拼接方式（L48-51）
3. 结果写入 `pAd->physical_dev->fw_log_ctrl.fw_log_dest_dir`（最大31字节）

**调用的边界函数**：
- `snprintf()` → Linux 内核 lib
- `os_snprintf_error(size, ret)` → `include/rtmp.h:13461`，内联函数：`res < 0 || (unsigned int)res >= size`

**异常路径**：
- `os_snprintf_error` 为真 → 打印错误 → 返回 `FALSE`（即0）
- 正常返回 `TRUE`（即1）

**关键变量**：
- `max_len = sizeof(pAd->physical_dev->fw_log_ctrl.fw_log_dest_dir) - 1` = 31
- `last`：arg 末尾字符

**静默行为**：若 arg 长到刚好填满 `fw_log_dest_dir[31]` 且无 `\0`，`snprintf` 首参长度 `max_len` = 30 → 实际写29+空字符，无溢出风险。

---

### 调用链 2：`set_binary_log`（L63-90）

**入口**：iwpriv 命令处理  
**原型**：`INT set_binary_log(RTMP_ADAPTER *pAd, RTMP_STRING *arg)`  

**代码摘要**：
1. NULL/空串检查（L69-70）
2. `strsep(&arg, ":")` 分割取模块索引（L72）
3. `os_str_toul()` 转模块索引（L73）
4. 若冒号后有值则转调试级别，否则缺省 `0xff`（所有模块）（L75-80）
5. 索引越界检查 `dbg_module_idx >= BIN_DBG_LOG_NUM`（L82-83）
6. 写入 `fw_log_ctrl.debug_level_ctrl[dbg_module_idx]`（L85）

**调用的边界函数**：
- `strsep()` → Linux 内核 lib
- `os_str_toul()` → `include/common/mt_os_util.h:103`，函数声明 `LONG os_str_toul(const CHAR *, CHAR **, INT32)`

**异常路径**：
- arg 为 NULL 或空 → `return FALSE`
- 索引越界 → `return FALSE`

**未检查返回值**：
- `os_str_toul` 的返回值未校验（但已知无符号转换，0为合理fallback）

---

### 调用链 3：`Checksum16`（L93-114）

**作用**：UDP/IP 校验和计算  
**原型**：`UINT16 Checksum16(UINT8 *pData, int len)`  

**代码摘要**：
1. 以16-bit字累加（L97-105）
2. 处理奇数长度末字节（L107-108）
3. 进位折叠（L110-111）
4. 返回 `~sum`

**关键细节**：
- 非对齐访问：`*((UINT16 *)pData)` 依赖 pData 对齐，若由 `fw_log_to_ethernet` 传入的 buffer 未对齐，某些ARM平台会触发异常
- 用于 UDP pseudo header（L419）和 IP header（L444）校验和

---

### 调用链 4：`set_fwlog_serverip`（L116-130）

**入口**：iwpriv 命令  
**原型**：`INT32 set_fwlog_serverip(struct _RTMP_ADAPTER *ad, RTMP_STRING *arg)`  

**代码摘要**：
1. `strlcpy` 到局部 `ip_buf[128]`（L121）
2. `rtinet_aton(ip_buf, &ip_addr)` 解析IP（L125）
3. 解析成功则写入 `fw_log_ctrl.fw_log_server_ip`（L126）

**调用的边界函数**：
- `rtinet_aton()` → `include/rtmp.h:11405`，函数声明

**异常路径**：
- IP解析失败（`rtinet_aton` 返回0）→ 静默忽略，不修改目标IP

**静默错误**：IP解析失败不返回错误值，始终 `return TRUE`（L129）

---

### 调用链 5：`set_fwlog_servermac`（L132-158）

**入口**：iwpriv 命令  
**原型**：`INT32 set_fwlog_servermac(struct _RTMP_ADAPTER *ad, RTMP_STRING *arg)`  

**代码摘要**：
1. 长度校验（必须17字符 `xx:xx:xx:xx:xx:xx`）（L141-144）
2. 全零MAC拒绝（L147-150）
3. `AtoH()` 逐字节解析MAC地址（L152-155）

**异常路径**：
- 长度 != 17 → `return 0`
- MAC == `00:00:00:00:00:00` → `return 0`

**未检查返回值**：`AtoH()` 返回值未被检查。

---

### 调用链 6：`fw_log_open_close_file`（L160-192）

**类型**：内部命令回调（`NTSTATUS`，通过 `CmdQElmt` 调度）  
**原型**：`NTSTATUS fw_log_open_close_file(IN PRTMP_ADAPTER pAd, IN PCmdQElmt CMDQelmt)`  

**代码摘要**：
- 从 `CMDQelmt->buffer` 读取 `LogType`（L165）
- LogType == 0：关闭文件（L166-181）
- LogType == 8/9/40/41：打开文件追加（L182-190）

**调用的边界函数**：
- `NdisMoveMemory()` → `memmove()`（`rt_linux.h:510`）
- `os_file_open()` → `include/common/mt_os_util.h:68`
- `os_file_close()` → `include/common/mt_os_util.h:75`

**异常路径**：
- 关闭时 `pAd->srcf.Status` 已非0 → 打印错误，返回 `NDIS_STATUS_FAILURE`
- `os_file_close` 返回非0 → 打印错误，返回 `NDIS_STATUS_FAILURE`
- 打开时 `os_file_open` 后 `srcf.Status` 非0 → 打印错误，返回 `NDIS_STATUS_FAILURE`

**关键变量**：
- `pAd->srcf.Status`：0 = 文件正常，1 = 文件未打开/已关闭

**潜在问题**：
- 关闭文件分支（L166-181）：若 `pAd->srcf.Status == 0`，先判断 `Status` 然后调用 `os_file_close`，但 `pAd->srcf.Status == 0` 说明文件已打开，逻辑正确
- LogType==0 的关文件路径没有 `os_file_close` 前先检查 `Status == 1`（即未打开状态）→ 如果文件根本没打开就调 `os_file_close` 可能出问题；但前置检查 `pAd->srcf.Status` 若为0则继续关闭，若为1则直接返回失败
  - 等一下，仔细看：L166-172：`if (pAd->srcf.Status)` → 如果 Status != 0，打印并返回。所以只有 Status == 0 才执行关闭。
  - 这正确：Status==0 表示已打开，可以去关闭；Status==1 表示未打开，返回错误。

---

### 调用链 7：`fw_log_write_file`（L194-213）

**类型**：内部命令回调  
**原型**：`NTSTATUS fw_log_write_file(IN PRTMP_ADAPTER pAd, IN PCmdQElmt CMDQelmt)`  

**代码摘要**：
1. 检查 `pAd->srcf.Status`（L198-203）
2. `os_file_write()` 写入 buffer 数据（L205）

**调用的边界函数**：
- `os_file_write()` → `include/common/mt_os_util.h:84`

**异常路径**：
- `srcf.Status` 非0（文件未打开）→ 返回 `NDIS_STATUS_FAILURE`
- `os_file_write` 返回 <0 → 返回 `NDIS_STATUS_FAILURE`

---

### 调用链 8：`fw_log_alloc_memory`（L215-287）

**类型**：内部命令回调，FW日志内存分配+一次性写出到文件  
**原型**：`NTSTATUS fw_log_alloc_memory(IN PRTMP_ADAPTER pAd, IN PCmdQElmt CMDQelmt)`  

**代码摘要**：
1. 读取 `LogType`（L222）
2. LogType==96/97：分配 128KB 缓冲区（L224-238）
   - 防重复分配检查（L228）
   - `os_alloc_mem(pAd, &dump_buffer, 128*1024)`（L230-236）
   - `os_zero_mem` 清零（L238）
3. LogType==0：打开文件 → 写文件 → 关闭文件（L239-284）
   - 若 `round==0`：一次写入（L257-258）
   - 若 `round>0`：写尾部+写头部（L260-264）
   - 关闭文件并设置 Status=1（L278-284）

**调用的边界函数**：
- `os_alloc_mem()` → `include/common/mt_os_util.h:22`（底层 Linux 用 `kmalloc` 或 `vmalloc`）
- `os_zero_mem()` → `include/common/mt_os_util.h:39`（底层 `memset`）
- `os_file_open/write/close()` 同上

**异常路径**：
- 分配失败 → 打印错误，返回 `NDIS_STATUS_FAILURE`
- 文件打开失败 → 打印错误，返回 `NDIS_STATUS_FAILURE`
- 写入失败（`Ret < 0`）→ 返回 `NDIS_STATUS_FAILURE`
- 关闭失败 → 返回 `NDIS_STATUS_FAILURE`

**关键变量**：
- `fw_idx_log_ctrl->round`（L87）：0=未翻转，>0=环形缓冲翻转次数
- `fw_idx_log_ctrl->written_size`（L89）：已写入位置
- `fw_idx_log_ctrl->alloc_size`（L229）：128KB
- `fw_idx_log_ctrl->dump_buffer`（L90）：内存缓冲区指针

**潜在缺陷**：
- L249-254：在 LogType==0 路径中，打开文件后再次检查 `srcf.Status` → 若 Status 非0，返回失败但不关闭已打开的文件（资源泄漏）

---

### 调用链 9：`fw_log_write_memory`（L289-317）

**类型**：内部命令回调，环形缓冲区写入  
**原型**：`NTSTATUS fw_log_write_memory(IN PRTMP_ADAPTER pAd, IN PCmdQElmt CMDQelmt)`  

**代码摘要**：
1. 读取 `wmcpu_log_type`（L296）
2. LogType==0：空操作（L297）
3. LogType==96/97：环形写入（L298-315）
   - 缓冲足够：直接追加（L303-306）
   - 缓冲不足：round++，重置位置，从头写入（L309-313）

**调用的边界函数**：
- `os_move_mem()` → `include/common/mt_os_util.h:44`（底层 `memmove`）

**始终返回 `NDIS_STATUS_SUCCESS`**（L316）

**静默错误**：当 LogType 不是 0/96/97 时，函数静默返回成功（L297-315 的条件分支外，L316 总是返回成功）

---

### 调用链 10：`fw_log_to_ethernet`（L320-464）

**作用**：将FW日志封装为 UDP/IP/Ethernet 帧发送到网络  
**原型**：`VOID fw_log_to_ethernet(RTMP_ADAPTER *pAd, UINT8 *fw_log, UINT32 log_len)`  

**代码摘要**：
1. 设置目标IP和源IP（L342-345）
2. 计算 payload 长度，奇数填充（L348-353）
3. 遍历所有band寻找 active wdev（L356-372）
4. `DEV_ALLOC_SKB` 分配 socket buffer（L381）
5. 清零（L388）
6. 设置 netdev（L389）
7. 保留头部空间（L391）
8. 构造 payload（L394-397）
9. 构造 UDP 头 + pseudo 头 + 校验和（L400-420）
10. 构造 IP 头 + 校验和（L423-445）
11. 构造 802.3 头，使用伪造的递增源 MAC（L448-459）
12. `RtmpOsPktProtocolAssign()` + `RtmpOsPktRcvHandle()` 提交到网络栈（L462-463）

**调用的边界函数/宏**：
- `DEV_ALLOC_SKB(pkt, len)` → Linux 路径 `alloc_skb(len + NET_SKB_PAD, GFP_ATOMIC)`（`rt_linux.h:760-762`）
- `RtmpOsPktProtocolAssign()` → `include/rt_os_util.h:238`
- `RtmpOsPktRcvHandle()` → `include/rt_os_util.h:240`
- `RtmpOsSetPktNetDev()` → `SET_OS_PKT_NETDEV` → `(skb->dev = netdev)`（`rt_linux.h:961-962`）
- `skb_push/skb_put/skb_reserve` → Linux 内核网络 API
- `OS_HTONS()` → `htons()`（`rt_linux.h:1015-1016`）
- `Checksum16()` （L419, L444）→ 本文件 L93-114
- `MAKE_802_3_HEADER()` → `include/rtmp.h:1165`
- `COPY_MAC_ADDR()` → `memcpy()`（`rt_linux.h:521`）
- `physical_device_get_mac_adapter_by_band()` → `include/hw_ctrl/physical_device.h:62`

**条件编译**：
- `CONFIG_AP_SUPPORT`：源MAC从 `ApCfg.MBSSID[MAIN_MBSSID].wdev.if_addr` 取（L451）
- `!CONFIG_AP_SUPPORT`：从 `StaCfg[0].wdev.if_addr` 取（L453）

**异常路径**：
- 无 active wdev → 打印错误，`return`（L374-378）
- `DEV_ALLOC_SKB` 失败 → 打印错误，`return`（L382-386）

**关键变量**：
- `FwLogCtrl->fw_log_server_ip`：目标IP（默认`0xFFFFFFFF`广播），L342
- `source_ip`：构造为 `(dest_ip & 0x00FFFFFF) | 0xFE000000`（即 `169.254.x.x` 链路本地地址），L344
- 端口：源 `54321`（L402），目的 `55688`（L404）
- 源MAC地址递增：`s_addr[1]++`（L457-458），初始值来自 wdev

---

### 调用链 11：`dbg_log_wrapper`（L467-552）

**作用**：FW调试日志分发入口（文件/网络双向路由）  
**原型**：`NTSTATUS dbg_log_wrapper(RTMP_ADAPTER *pAd, UINT8 ucPktType, UINT8 *pucData, UINT16 u2Length)`  

**代码摘要**：
1. 取 `chip_dbg` 函数指针表（L474）
2. 检查 `wmcpu_log_type` 掩码（L482-484）→ 若未设置存储或网络位，直接返回成功
3. 根据 `ucPktType` 分支：
   - `DBG_LOG_PKT_TYPE_ICS`（0x0C）：分配内存，填充FW日志头部，拷贝ICS数据（L487-511）
   - `DBG_LOG_PKT_TYPE_TRIG_FRAME`（0x13）：同模式（L514-539）
4. 若 `msg_len != 0`：
   - 存储路径：`RTEnqueueInternalCmd(pAd, CMDTHRED_FW_LOG_TO_FILE, ...)`（L544）
   - 网络路径：`fw_log_to_ethernet(pAd, ...)`（L546）
   - `os_free_mem(buffer)`（L548）

**调用的边界函数**：
- `hc_get_chip_dbg(pAd->hdev_ctrl)` → `include/hdev_ctrl.h:234`，返回 `struct _RTMP_CHIP_DBG *`
- `chip_dbg->get_lpon_frcr` → 函数指针，实现在 chip 层（如 `mt7992_dbg.c:4117`），读取硬件 `LPON_FRCR` 寄存器作为时间戳
- `RTEnqueueInternalCmd()` → `include/rtmp.h:12337`，将命令加入内部队列由工作线程处理
- `os_alloc_mem()` / `os_free_mem()` / `os_move_mem()` / `NdisCopyMemory()`（即 `memcpy`）

**异常路径**：
- `wmcpu_log_type` 无存储/网络位 → 静默返回成功（L483-484）
- 内存分配失败 → 打印错误，返回 `NDIS_STATUS_FAILURE`
- `DBG_LOG_PKT_TYPE_TRIG_FRAME` 且 `debug_level_ctrl[0] == 0` → 丢弃，返回成功（L515-516）

**未检查返回值**：
- `RTEnqueueInternalCmd` 的返回值未被检查（L544）

**数据流**：
- ICS头结构：`u4MagicNum(0x44D9C99A)` + `u1Version(0x01)` + `u1Rsv(0x00)` + `u2SerialID(自增)` + `u4Timestamp(硬件时间戳)` + `u2MsgID(pkt类型)` + `u2Length(数据长度)` = 16字节头部

---

### 调用链 12：`host_log_to_parser`（L554-592）

**作用**：HOST侧文本日志封装为 bin log 格式发送到以太网  
**原型**：`NTSTATUS host_log_to_parser(RTMP_ADAPTER *pAd, UINT8 *pucData, UINT16 u2Length)`  

**代码摘要**：
1. 分配内存（L565-570）
2. 填充时间戳（L573-576）
3. 填充FW log header（L578-583）
4. `memcpy` 拷贝日志文本（L585）
5. `fw_log_to_ethernet()` 发送（L588）
6. `os_free_mem()`（L590）

**异常路径**：
- 内存分配失败 → 返回 `NDIS_STATUS_FAILURE`

**静默错误**：
- `msg_len` 恒非0（L565 `u2Length + sizeof(FW_BIN_LOG_HDR_T)`），L587 的 `if(msg_len)` 始终为真

---

### 调用链 13：`host_dbg_prt`（L594-616）

**作用**：HOST侧可变参数调试打印，格式化为字符串后经 `host_log_to_parser` 发送  
**原型**：`void host_dbg_prt(RTMP_ADAPTER *pAd, const INT8 *pFmt, ...)`  

**代码摘要**：
1. 检查 `host_log_ctrl` 是否启用（L604-605）
2. `vsnprintf` 格式化到 `strbuf[300]`（L608）
3. `os_snprintf_error` 检查（L610-613）
4. `host_log_to_parser()` 发送（L615）

**调用的边界函数**：
- `vsnprintf()` → Linux 内核 lib

**异常路径**：
- `host_log_ctrl` 未启用 → `return`
- `os_snprintf_error` → 打印错误，`return`

**静默行为**：`strbuf` 固定300字节，超出部分被截断

---

### 调用链 14：`host_dbg_hexdump`（L618-678）

**作用**：HOST侧十六进制dump，分段输出  
**原型**：`void host_dbg_hexdump(struct _RTMP_ADAPTER *pAd, char *str, unsigned char *va, unsigned int size)`  

**代码摘要**：
1. `size` 最大裁剪为 `BUFSIZE(200)`（L633-634）
2. `snprintf` 输出标题行（L637-646）
3. 每16字节换行，每10段（`seg=10`）调 `host_dbg_prt` 输出（L648-675）
4. 最终输出（L677）

**重要**：每160字节（16字节/行 × 10行）输出一次，缓冲 `buf[200]`

---

### 调用链 15：`mtwf_dbg_option`（L735-745，仅在 `DBG && DBG_ENHANCE`）

**作用**：设置调试输出格式选项（类别/级别/接口名/线程ID/函数行号）  
**原型**：`void mtwf_dbg_option(IN const BOOLEAN prtCatLvl, IN const BOOLEAN prtIntfName, IN const BOOLEAN prtThreadId, IN const BOOLEAN prtFuncLine)`  

**关键静态变量**：
- `mtwf_dbg_prtCatLvl`（L730）：默认 `TRUE`
- `mtwf_dbg_prtIntfName`（L731）：默认 `TRUE`
- `mtwf_dbg_prtThreadId`（L732）：默认 `FALSE`
- `mtwf_dbg_prtFuncLine`（L733）：默认 `TRUE`

---

### 调用链 16：`mtwf_dbg_prt`（L747-853，仅在 `DBG && DBG_ENHANCE`）

**作用**：增强调试格式化 + 按级别输出  
**原型**：`void mtwf_dbg_prt(RTMP_ADAPTER *pAd, const UINT32 dbgCat, const UINT32 dbgLvl, const INT8 *pFunc, const UINT32 line, const INT8 *pFmt, ...)`  

**代码摘要**：
1. 获取 ChipID 字符串（L769-775）
2. 根据 `ioctl_if_type` 解析 wdev/netdev 获取接口名（L777-800）
3. 按选项拼装前缀（L802-823）
4. `vsnprintf` 拼装消息体（L825-833）
5. `switch(dbgLvl)` 分发到不同 syslog 级别（L835-852）

**调用的边界宏**：
- `MTWF_PRINT_DBG_LVL_OFF` → `pr_crit`
- `MTWF_PRINT_DBG_LVL_ERROR` → `pr_err`
- `MTWF_PRINT_DBG_LVL_WARN` → `pr_warn`
- `MTWF_PRINT_DBG_LVL_NOTICE` → `pr_notice`
- `MTWF_PRINT_DBG_LVL_DEBUG` → `pr_info`（且作为 `default` 分支）
- `MTWF_PRINT` → `printk`（Kernel < 4.10）或 `pr_cont`（Kernel >= 4.10）（`rt_linux.h:683-685`）

**异常路径**：
- `snprintf` 错误 → `return`
- `vsnprintf` 错误 → `return`

**关键细节**：
- `DBG_PRINT_BUF_SIZE` = 280（`dbg_ctrl.h:29`）
- 格式化示例输出：`7915@ERROR.CFG,iwprivapcli0,MacTableInsertEntry() 920: <log>`

---

### 调用链 17：`get_dbg_setting_by_profile`（L863-966，仅在 `DBG`）

**作用**：从配置文件中读取调试级别和选项  
**原型**：`NDIS_STATUS get_dbg_setting_by_profile(RTMP_STRING *dbg_level, RTMP_STRING *dbg_option)`  

**代码摘要**：
1. 分配 `MAX_INI_BUFFER_SIZE` 缓冲区（L876-879）
2. 打开 `L1_PROFILE_PATH`（L882）
3. 读取文件内容（L889）
4. 搜索 `INDEX0_debug_level` 键（L898-921）
5. 搜索 `INDEX0_debug_option` 键（L923-948）
6. 关闭文件，释放内存（L956-963）

**调用的边界函数**：
- `os_alloc_mem()` / `os_free_mem()` / `os_file_open/close/read()`
- `RTMPGetKeyParameter()`
- `strncpy()`

**异常路径**：
- `!dbg_level || !dbg_option` → 返回失败（L873-874）
- `buffer` 分配失败 → 返回失败（L877-879）
- 文件打开失败 → 释放buffer，返回失败（L884-887）
- 文件读取失败（`retval == 0`）→ 设置返回值为 `NDIS_STATUS_FAILURE`，跳过搜索（L949-953）
- `snprintf` 出错 → 释放buffer，关闭文件，返回失败（L901-912, L929-939）

**潜在缺陷**：
- 多次手动 `os_free_mem` + `os_file_close` + `return` 的重复代码（L905-912, L933-939）
- 若 `os_file_close` 失败，前一个失败的 retval 被覆盖（L905-911）
- 多级错误处理路径可能导致漏释放 `buffer`

---

## 第二部分：`dump.c` 全链追溯

### 编译条件总览

| 条件宏 | 适用函数 | 行为 |
|--------|----------|------|
| `#ifdef DBG` | `hex_dump`（L92-94） | 仅DBG时调用 `hex_dump_with_lvl` |
| `#ifdef DBG` | `hex_dump_with_lvl`（L99-123） | 全部内容受DBG条件包裹 |
| `#ifdef DBG` | `hex_dump_with_cat_and_lvl`（L129-159） | 全部内容受DBG条件包裹 |
| 无条件 | `hex_dump_always`（L162-178） | 永不条件编译 |
| 无条件 | `hex_dump32`（L191-339） | 永不条件编译 |

---

### 调用链 18：`hex_dump`（L90-95）

**原型**：`void hex_dump(char *str, UCHAR *pSrcBufVA, UINT SrcBufLen)`  

| DBG定义 | 行为 |
|---------|------|
| 已定义 | 转发到 `hex_dump_with_lvl(str, pSrcBufVA, SrcBufLen, DBG_LVL_INFO)` |
| 未定义 | 空函数 |

---

### 调用链 19：`hex_dump_with_lvl`（L97-124）

**原型**：`void hex_dump_with_lvl(char *str, UCHAR *pSrcBufVA, UINT SrcBufLen, INT dbglvl)`  

**代码摘要**：
1. 级别过滤：`(DebugLevel < dbglvl) || (dbglvl < 0)` → return（L103）
2. 打印标题行（L107-108）
3. 按16进制逐字节dump（L110-119）
4. 结束换行（L121-122）

**引用的外部变量**：
- `DebugLevel` → `include/common/debug.h:399`，`extern int DebugLevel;`
- 调用 `MTWF_DBG_NP(DBG_CAT_CFG, CATCFG_DBGLOG, dbglvl, ...)` → 宏 `include/common/debug.h:429-434`

**MTWF_DBG_NP 宏展开**（当 DBG 定义时）：
```c
do {
    if (((0x1 << Category) & DebugCategory)
        && (SubCategory & DebugSubCategory[Level][Category]))
        MTWF_PRINT(__VA_ARGS__);
} while (0)
```

**引用的外部变量**：
- `DebugCategory` → `include/common/debug.h:400`，`extern UINT32 DebugCategory;`
- `DebugSubCategory[DBG_LVL_MAX+1][32]` → `include/common/debug.h:401`

**函数指针/回调表**：无

---

### 调用链 20：`hex_dump_with_cat_and_lvl`（L126-160）

**原型**：`void hex_dump_with_cat_and_lvl(char *str, UCHAR *pSrcBufVA, UINT SrcBufLen, INT dbgcat, INT dbg_sub_cat, INT dbglvl)`  

**代码摘要**：
1. 参数合法性检查：`dbgcat < 0 || dbglvl < 0` → 打印错误，return（L132-135）
2. sub-category 过滤：`!(dbg_sub_cat & DebugSubCategory[dbglvl][dbgcat])` → return（L137-138）
3. NULL 指针检查：`!pSrcBufVA` → return（L143-144）
4. 打印逐字节 hex dump（L146-158）

**与 `hex_dump_with_lvl` 的区别**：
- 支持自定义 category / sub_category（而非硬编码 `DBG_CAT_CFG` / `CATCFG_DBGLOG`）
- 多了一层 NULL 指针检查
- 多了一层参数合法性检查

---

### 调用链 21：`hex_dump_always`（L162-178）

**原型**：`void hex_dump_always(char *str, UCHAR *pSrcBufVA, UINT SrcBufLen)`  

**特点**：
- 无任何 `#ifdef` / `#ifndef` 条件编译
- 无调试级别过滤
- 使用 `MTWF_PRINT` 而非 `MTWF_DBG_NP`
- 始终输出

---

### 调用链 22：`hex_dump32`（L191-339）

**作用**：32-bit 双字（DW）内存dump，处理非对齐地址  
**原型**：`void hex_dump32(char *str, UINT32 *pu4StartAddr, UINT32 u4Length)`  

**宏引用**：
- `IS_NOT_ALIGN_4(_value)`（L62-63）：`((_value) & 0x3) ? TRUE : FALSE`

**代码摘要**：
1. NULL指针检查 → `dump_stack()` + 错误打印 + return（L195-200）
2. 打印标题行（L202-203）
3. 处理非4字节对齐的前缀部分（L205-235）
   - 计算突出 `u4ProtrudeLen`（L206-210）
   - `switch(u4ProtrudeLen)` case 1-3 分别输出（L216-230）
   - 调整地址和剩余长度（L232-234）
4. 主循环：每次输出4个DW（16字节），剩余<16时匹配15种剩余长度 case（L237-337）

**调用的边界函数**：
- `dump_stack()` → Linux 内核 `dump_stack()`（`rt_none.h:235` 定义为空，`rt_drv.h:312` 有实现）

**异常路径**：
- `pu4StartAddr == NULL` → `dump_stack()` + 错误日志 + return（L195-200）

**函数指针/回调表**：无

---

## 第三部分：条件编译表

| 条件宏 | 文件 | 行区域 | 覆盖函数 | 备注 |
|--------|------|--------|----------|------|
| `FW_LOG_DUMP` | dbg_ctrl.c | L21-682 | 所有fw_log_*/dbg_log_wrapper/host_log_*/host_dbg_* | 固件日志全套功能 |
| `FW_LOG_DUMP` | dbg_ctrl.h | L59-65 | `SUPPORTED_FW_LOG_TYPE` / `FW_LOG_TYPE_COUNT` 定义 | 决定支持的日志类型数量 |
| `DBG` | dbg_ctrl.c | L684-968 | `mtwf_dbg_prt` / `mtwf_dbg_option` / `get_dbg_setting_by_profile` | 调试框架 |
| `DBG` | dbg_ctrl.c | L684-968 | `dbg_lvl_msg[]` / `dbg_cat_msg[]` 静态数组 | 调试级别/类别名称表 |
| `DBG_ENHANCE` | dbg_ctrl.c | L685-853 | `mtwf_dbg_prt` / `mtwf_dbg_option` | 增强格式 |
| `DBG_ENHANCE` | debug.h | L412-418 | `MTWF_DBG` 宏的增强版本 | 触发 `mtwf_dbg_prt` 调用 |
| `DBG`（无ENHANCE） | debug.h | L419-425 | `MTWF_DBG` 宏的简化版本 | 直接 `MTWF_PRINT` |
| `DBG` | dump.c | L92-94(L99-123) | `hex_dump` / `hex_dump_with_lvl` | 全部受DBG控制 |
| `DBG` | dump.c | L129-159 | `hex_dump_with_cat_and_lvl` | 全部受DBG控制 |
| `!DBG` | debug.h | L436-441 | `MTWF_DBG` / `MTWF_DBG_NP` / `HOST_DBG` / `HOST_HEXDUMP` | 全部定义为空 |
| `CONFIG_AP_SUPPORT` | dbg_ctrl.c | L450-454 | `fw_log_to_ethernet` 源MAC来源 | AP模式 vs STA模式 |
| `IP_ASSEMBLY` | dbg_ctrl.c | L23-34 | `IP_V4_HDR` typedef | 防止重定义 |
| `CFG_BIG_ENDIAN` | dbg_ctrl.c | L26/L28 | `IP_V4_HDR` 位域顺序 | 大小端 |
| `FW_LOG_DUMP` | debug.h | L404-410 | `HOST_DBG` / `HOST_HEXDUMP` 宏 | 仅 FW_LOG_DUMP 时有效 |

---

## 第四部分：函数指针表

| 指针 | 声明位置 | 赋值位置 | 调用位置 | 实现示例 |
|------|----------|----------|----------|----------|
| `chip_dbg->get_lpon_frcr` | `cmm_chip.h:692` | `mt7992_dbg.c:5312` | `dbg_ctrl.c:503-504,530-531,574-575`（`dbg_log_wrapper` L503-504, L530-531; `host_log_to_parser` L574-575） | `mt7992_dbg.c:4117`：读取 `BN0_WF_LPON_TOP_FRCR` 硬件寄存器 |

**条件调用**：
```c
if (chip_dbg->get_lpon_frcr)
    log_hdr->u4Timestamp = chip_dbg->get_lpon_frcr(pAd);
else
    log_hdr->u4Timestamp = 0;
```
三处调用均含 NULL 检查保护。

---

## 第五部分：内部命令表

| 命令ID | 处理函数 | 入队位置 |
|--------|----------|----------|
| `CMDTHRED_FW_LOG_TO_FILE` | 未在本文件定义（由命令线程调度） | `dbg_log_wrapper` L544 |
| 直接文件操作（LogType编码） | `fw_log_open_close_file` | 外部通过命令队列调度 |
| 直接文件操作（LogType编码） | `fw_log_write_file` | 外部通过命令队列调度 |
| 直接文件操作（LogType编码） | `fw_log_alloc_memory` | 外部通过命令队列调度 |
| 直接文件操作（LogType编码） | `fw_log_write_memory` | 外部通过命令队列调度 |

---

## 第六部分：未检查返回值表

| 文件:行 | 函数调用 | 返回值用途 | 风险 |
|---------|----------|-----------|------|
| `dbg_ctrl.c:73` | `os_str_toul(dbg_module_str, 0, 10)` | `dbg_module_idx` | 输入非法时返回0，但后续有越界检查 |
| `dbg_ctrl.c:79` | `os_str_toul(arg, 0, 10)` | `dbg_lvl` | 无检查，但级别取值0-0xFF均可接受 |
| `dbg_ctrl.c:125` | `rtinet_aton(ip_buf, &ip_addr)` | 条件判断 | 检查了（L125 if），但失败后不返回失败 |
| `dbg_ctrl.c:153` | `AtoH(arg, &mac[i], 1)` | MAC解析 | **未检查**，若解析失败则MAC内容不确定 |
| `dbg_ctrl.c:544` | `RTEnqueueInternalCmd(...)` | 入队是否成功 | **未检查**，可能丢日志 |
| `dbg_ctrl.c:915` | `RTMPGetKeyParameter(...)` | 是否找到key | 检查了（`if`），分支打印错误 |
| `dbg_ctrl.c:941` | `RTMPGetKeyParameter(...)` | 是否找到key | 检查了（`if`），分支打印错误 |
| `dbg_ctrl.c:585-588` | `memcpy` | - | memcpy 本身无返回值检查必要 |

---

## 第七部分：静默错误表

| 文件:行 | 条件 | 表现 | 影响 |
|---------|------|------|------|
| `dbg_ctrl.c:128-129` | `rtinet_aton` 返回0 | 不修改IP，返回TRUE | 调用者认为成功但IP未变更 |
| `dbg_ctrl.c:297-316` | LogType非0/96/97 | 空操作，返回NDIS_STATUS_SUCCESS | 调用者不知被忽略 |
| `dbg_ctrl.c:482-484` | `wmcpu_log_type`未设任何传输位 | 直接返回SUCCESS | 正常设计：日志路由被禁用 |
| `dbg_ctrl.c:515-516` | Trigger Frame日志级别为0 | 返回SUCCESS直接丢弃 | 按设计：级别过滤 |
| `dbg_ctrl.c:587` | `host_log_to_parser`中`msg_len` | 始终为真 | 无实际静默，总是发送 |

---

## 第八部分：关键数据结构

### `FW_LOG_CTRL`（`dbg_ctrl.h:76-84`）
```c
typedef struct _FW_LOG_CTRL {
    UINT32 fw_log_server_ip;           // 日志服务器IP
    UCHAR  fw_log_server_mac[MAC_ADDR_LEN]; // 服务器MAC（6字节）
    UCHAR  wmcpu_log_type;            // 日志传输模式掩码
    CHAR   fw_log_dest_dir[32];       // 本地日志文件路径
    UCHAR  debug_level_ctrl[BIN_DBG_LOG_NUM(1)]; // 模块级调试过滤
    UINT16 fw_log_serialID_count;     // 自增序列号
    RTMP_STRING fw_log_arg[10];       // 参数缓存
} FW_LOG_CTRL;
```
**所在位置**：`pAd->physical_dev->fw_log_ctrl`

### `FW_IDX_LOG_CTRL`（`dbg_ctrl.h:86-91`）
```c
struct FW_IDX_LOG_CTRL {
    UINT32 round;          // 环形缓冲翻转次数
    UINT32 alloc_size;     // 分配大小（128KB）
    UINT32 written_size;   // 已写位置
    UCHAR *dump_buffer;    // 缓冲区指针
};
```
**所在位置**：`pAd->physical_dev->fw_idx_log_ctrl`

### `FW_BIN_LOG_HDR_T`（`dbg_ctrl.h:93-101`）
```c
typedef struct _FW_BIN_LOG_HDR_T {
    UINT32 u4MagicNum;    // 魔数 0x44D9C99A
    UINT8  u1Version;     // 版本 0x01
    UINT8  u1Rsv;         // 保留 0x00
    UINT16 u2SerialID;    // 自增序列号
    UINT32 u4Timestamp;   // 时间戳(硬件寄存器或0)
    UINT16 u2MsgID;       // 消息类型
    UINT16 u2Length;      // 有效数据长度
} FW_BIN_LOG_HDR_T;      // 共16字节
```

### `ICS_AGG_HEADER`（`dbg_ctrl.h:67-74`）
```c
typedef struct _ICS_AGG_HEADER {
    UINT16 rxByteCount;
    UINT16 frameCount:5, reserved1:6, pktType:5;
    UINT16 reserved2;
    UINT16 pseFid;
} ICS_AGG_HEADER;
```

### `_RTMP_CHIP_DBG`（`cmm_chip.h:658-745`）
函数指针表，包含 `get_lpon_frcr`（L692）、`dump_*`、`show_*`、`set_*` 等约40个调试函数指针。

---

## 第九部分：锁、内存、循环记录

| 类型 | 位置 | 描述 |
|------|------|------|
| 循环 | `dbg_ctrl.c:43` | `for(index=0; index<max_len; index++)` 遍历arg末尾（无界？实际有 `max_len` 上限31） |
| 循环 | `dbg_ctrl.c:97` | `Checksum16` while(len>1) 累加循环 |
| 循环 | `dbg_ctrl.c:110` | while(sum>>16) 进位折叠循环 |
| 循环 | `dbg_ctrl.c:152` | `for(i=0; i<MAC_ADDR_LEN(6); i++)` 解析MAC |
| 循环 | `dbg_ctrl.c:356-371` | `for(band_idx)` + `for(i=0; i<WDEV_NUM_MAX; i++)` 寻找active wdev |
| 循环 | `dbg_ctrl.c:648-675` | `for(x=0; x<size; x++)` hexdump逐字节+分段输出 |
| 循环 | `dump.c:110-119` | `for(x=0; x<SrcBufLen; x++)` 逐字节hexdump |
| 循环 | `dump.c:146-156` | `for(x=0; x<SrcBufLen; x++)` 逐字节hexdump |
| 循环 | `dump.c:169-175` | `for(x=0; x<SrcBufLen; x++)` 无条件输出 |
| 循环 | `dump.c:237-337` | `while(u4Length > 0)` DW级别dump |
| 内存分配 | `dbg_ctrl.c:229-231` | 128KB `os_alloc_mem`，检查NULL |
| 内存分配 | `dbg_ctrl.c:491-494` | `msg_len` 大小 `os_alloc_mem` |
| 内存分配 | `dbg_ctrl.c:519-522` | `msg_len` 大小 `os_alloc_mem` |
| 内存分配 | `dbg_ctrl.c:566-569` | `msg_len` 大小 `os_alloc_mem` |
| 内存分配 | `dbg_ctrl.c:876` | `MAX_INI_BUFFER_SIZE` 大小 `os_alloc_mem` |
| 内存释放 | `dbg_ctrl.c:548,590,885,904,932,963` | `os_free_mem(buffer)` |

**锁的使用**：本文件无显式锁操作。所有 `fw_log_ctrl` / `fw_idx_log_ctrl` 的访问假定调用者已持有适当锁（命令队列线程上下文）。

---

## 第十部分：EXPORT_SYMBOL 边界标记

在本追溯范围内（`dbg_ctrl.c` 和 `dump.c`），**无任何 EXPORT_SYMBOL**。所有函数均作为模块内部符号。调用源头来自：
- `iwpriv` 命令处理路径（通过函数指针注册）
- 内部命令队列调度
- `MTWF_DBG` / `HOST_DBG` 宏展开
- 外部通过头文件声明的直接调用（如 `hex_dump`、`mtwf_dbg_prt`）

---

## 第十一部分：汇总统计

| 指标 | 数值 |
|------|------|
| 调用链条数 | 22条（dbg_ctrl.c 17条 + dump.c 5条） |
| 涉及文件 | `dbg_ctrl.c`, `dbg_ctrl.h`, `dump.c`, `debug.h`, `cmm_chip.h`, `hdev_ctrl.h`, `rtmp.h`, `rt_linux.h`, `rt_os_util.h`, `mt_os_util.h`, `rtmp_comm.h`, `physical_device.h`, `physical_device_api.h`, `mt7992_dbg.c`（芯片级实现）+ 芯片层实现文件 |
| 条件编译表 | 13个条件宏（见第三部分） |
| 函数指针表 | 1个函数指针 `get_lpon_frcr`（含NULL检查），3处调用 |
| 未检查返回值 | 2处（`AtoH` L153, `RTEnqueueInternalCmd` L544） |
| 静默错误 | 2处实质性静默（IP解析失败 L128-129, LogType不匹配 L297-316） |
| 其他模块 | MTWF_PRINT/printk 内核打印系统、sk_buff 网络栈、VFS文件系统、命令队列系统 |
| 潜在缺陷 | `fw_log_alloc_memory` L249-254 在文件打开后失败时不关闭文件；`get_dbg_setting_by_profile` 多级清理逻辑易遗漏 |

---

## 第十二部分：关键发现

1. **全局变量依赖**：`DebugLevel`、`DebugCategory`、`DebugSubCategory[6][32]` 三个外部全局变量控制所有调试输出，在 `cmm_info.c`（或其他文件）中定义，当前追溯中**不可见其定义位置**（有源码）

2. **芯片函数指针**：`chip_dbg->get_lpon_frcr` 是追溯边界，实际初始化在芯片层（如 `mt7992_dbg.c:5312`），调用硬件寄存器读取函数

3. **OS抽象层边界**：`os_alloc_mem`、`os_free_mem`、`os_file_*` 等函数在 `include/common/mt_os_util.h` 声明，其具体实现在OS层（Linux/RT_DRV/NONE），底层最终调用 `kmalloc`/`kfree`/`filp_open`/`vfs_write` 等内核API

4. **网络栈边界**：`RtmpOsPktRcvHandle` 和 `RtmpOsPktProtocolAssign` 是驱动到内核网络栈的接口，实现将 skb 送入 `netif_receive_skb` 或类似路径

5. **命令队列边界**：`RTEnqueueInternalCmd` 将日志命令插入内部线程队列，实际处理函数（`fw_log_alloc_memory`/`fw_log_write_memory`/`fw_log_open_close_file`/`fw_log_write_file`）由命令线程调度执行
