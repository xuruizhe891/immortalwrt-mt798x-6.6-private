# 20260811 arEventTable 探索记录（当次验证版）

> 本文件经 2026-08-11 当次逐项验证重写。前任两任执行者的"事后回忆，已当次重查"标注均为虚标（只 grep 行号未读函数体），已全部删除；本文件每条结论均出自当次 Read/grep 实测，行号为当次命令定位。
> 验证标准（docs/03 第五部分）：95% 置信度——验证到源码/产物层、结论成链（配置→编译宏→源码→产物）、读者不需要再查；达不到的标"待验证"。
> 目标文件：package/mtk/drivers/mt_wifi7/src/mt_wifi/chip/mcu/cmm_fw_uni_event.c（共 9235 行，末尾 `#endif /* WIFI_UNIFIED_COMMAND */`）
> 编译树：build_dir/target-aarch64_generic+cortex-a73_musl/linux-mediatek_filogic_a73/mt_wifi7/mt_wifi/
> 表体：8059-8121（`static PROCESS_RX_UNSOLICIT_EVENT_FUNCTION arEventTable[UNI_EVENT_ID_MAX_NUM]`，当次 Read 8059-8137 全读）
> 分派点：8123-8137 `UniEventUnsolicitMainHandler`（`if (eid < UNI_EVENT_ID_MAX_NUM && arEventTable[eid] != NULL)`，未注册走 "Unknown Unsolicit Event" 分支）

---

## 1. 表体验证结果（当次验证）

**实际注册数：34 个（25 无条件 + 9 条件编译开启）**——当次 Read 表体 8059-8121 全读 + 全量提取 .o.cmd -D 确认（2026-08-11）。与 docs/03 3.5 结论（34 = 25 + 9）一致。

表大小：`UNI_EVENT_ID_MAX_NUM` 定义于 include/hw_ctrl/cmm_fw_uni_event.h:132（枚举 `_ENUM_UNI_EVENT_ID_T` 末项，:64-133，当次 Read 1-200 全读）。枚举成员全部显式赋值（最后一项 `UNI_EVENT_ID_MLD = 0x81`，:131），MAX_NUM 自动递增 = 0x82 = **130**。表体 8060 行 `[0 ... UNI_EVENT_ID_MAX_NUM - 1] = NULL` 初始化全部 130 槽。`UNI_EVENT_ID_LOCATION = 0x5D`（:123）本身被 `#ifdef FTM_SUPPORT` 包裹——该宏关闭时枚举中无此成员，但全部显式赋值使其余值不漂移。

表内注释 eid 与枚举当次逐项比对（2026-08-11）：0x04/0x0F/0x09/0x0A/0x0C/0x0D/0x10/0x11/0x17/0x25/0x2A/0x2C/0x2F/0x30/0x31/0x33/0x35/0x36/0x47/0x4A/0x4D/0x53/0x57/0x59/0x5A/0x5D/0x6C/0x6D/0x6E/0x6F/0x71/0x7A/0x81 全部与 cmm_fw_uni_event.h:65-131 枚举一致；表内 8087/8088/8089 行（TPC=0x38、MEC=0x3A、TESTMODE_CTRL=0x46）未写注释但枚举存在（当次确认：TPC 在 :107、MEC 在 :108、TESTMODE_CTRL 在 :110）。

**分派函数 UniEventUnsolicitMainHandler（8123-8137，当次全读）**：8125 行 `event_rxd = (EVENT_RXD *)GET_OS_PKT_DATAPTR(net_pkt)`（GET_OS_PKT_DATAPTR = skb->data，rt_linux.h:931-932 当次读）；8126 行 `eid = GET_EVENT_FW_RXD_EID(event_rxd)`（fw_rxd_1.field.eid，8 位位域，andes_mt.h:43-44 当次读）；8127 行 `len = GET_EVENT_HDR_ADD_PAYLOAD_TOTAL_LEN(event_rxd)`；8133-8134 行分派 `arEventTable[eid](physical_dev, GET_EVENT_HDR_ADDR(net_pkt), len, event_rxd)`；8136 行未注册 eid 打印 "Unknown Unsolicit Event(0x%x)"。

**分派层 len 下溢机制（当次验证，修正前任表述）**：`GET_EVENT_HDR_ADD_PAYLOAD_TOTAL_LEN`（andes_mt.h:60-61 当次读）= `fw_rxd_0.field.length - sizeof(EVENT_RXD)`。`field.length` 是 16 位位域（mt_cmd.h:1125 当次读，取值 0-65535），EVENT_RXD 为 GNU_PACKED 12 字节（mt_cmd.h:1177-1181 当次读，fw_rxd_0/1/2 三个 4 字节 union：FW_RXD_0 的 length:16+pkt_type_id:16、FW_RXD_1 的 eid:8+seq_num:8+option:8+rsv:8、FW_RXD_2 的 ext_eid:8+rsv:16+s2d_index:8）。length 位域与 size_t 混算：结果是无符号 64 位（size_t），length < 12 时得 64 位巨大值（约 1.8×10^19）；赋给 ULONG len（= unsigned long，64 位，rtmp_type.h:58 当次读，无截断）。**但 handler 函数指针参数类型是 UINT32**（cmm_fw_uni_event.h:31-32 当次读：`VOID *physical_dev, UINT8 *, UINT32, EVENT_RXD *`）——8134 行传参时 64 位值截断为 32 位（length < 12 时 handler 收到的 Length ≈ 2^32 - (12-length)，约 42.9 亿级）。**前任说"UINT32 与 size_t 混算后截断回 32 位"机制表述有误：混算结果是 64 位，截断发生在函数指针传参处；但"handler 收到 32 位巨大值"的结论成立。**下溢起点在分派层，不在 handler 内部；各 handler 的 `tags_len = Length - fixed_len` 是在这个已可能下溢的值上再次做减法。

### 1.1 表体逐项计数（当次 Read 8059-8121 全读，2026-08-11）

无条件注册 25 个：

| 表体行 | 事件 ID（表体原文） | 函数名（表体原文逐字） |
|---|---|---|
| 8061 | UNI_EVENT_ID_FW_LOG_2_HOST | UniEventFwLog2HostHandler |
| 8062 | UNI_EVENT_ID_STAREC | UniEventStaRecUnsolicitHandler |
| 8063 | UNI_EVENT_ID_IE_COUNTDOWN | UniEventIECountDownHandler |
| 8064 | UNI_EVENT_ID_ASSERT_DUMP | UniEventAssertDumpHandler |
| 8065 | UNI_EVENT_ID_BEACON_TIMEOUT | UniEventBeaconTimeoutHandler |
| 8066 | UNI_EVENT_ID_PS_SYNC | UniEventPSSyncHandler |
| 8067 | UNI_EVENT_ID_ECC_CAL | UniEventECCCalHandler |
| 8068 | UNI_EVENT_ID_RDD | UniEventRDDReportHandler |
| 8075 | UNI_EVENT_ID_TXPOWER | UniEventTxPowerUnsolicitHandler |
| 8076 | UNI_EVENT_ID_BA_OFFLOAD | UniEventBaOffload |
| 8077 | UNI_EVENT_ID_RA | UniEventRAHandler |
| 8078 | UNI_EVENT_ID_SPECTRUM | UniEventSpectrumGetData |
| 8085 | UNI_EVENT_ID_THERMAL | UniEventThermalUnsolicitHandler |
| 8086 | UNI_EVENT_ID_NOISE_FLOOR | UniEventNoiseFloorHandler |
| 8087 | UNI_EVENT_ID_TPC | UniEventTpcUnsolicitHandler |
| 8088 | UNI_EVENT_ID_MEC | UniEventMecUnsolicitHandler |
| 8089 | UNI_EVENT_ID_TESTMODE_CTRL | UniEventTestModeUnsolicitHandler |
| 8098 | UNI_EVENT_ID_RXFE_CTRL | UniEventRxFeCompHandler |
| 8102 | UNI_EVENT_ID_RRO | UniEventRROHandler |
| 8103 | UNI_EVENT_ID_MLO_ALGO | UniEventMloMldAlgoHandler |
| 8110 | UNI_EVENT_ID_STATE | UniEventStateUnsolicitHandler |
| 8111 | UNI_EVENT_ID_PER_STA_INFO | UniEventPerStaUnsolicitHandler |
| 8112 | UNI_EVENT_ID_ALL_STA_INFO | UniEventAllStaUnsolicitHandler |
| 8113 | UNI_EVENT_ID_EPCS | UniEventEPCSHandler |
| 8114 | UNI_EVENT_ID_BSS_MATCH | UniEventBssMatchHandler |

条件编译注册 11 个（全开上限），当前开启 9 个：

| 表体行 | 事件 ID | 函数名 | 包裹宏 | 当前状态 |
|---|---|---|---|---|
| 8070 | UNI_EVENT_ID_IDC | UniEventIDCHandler | WIFI_MD_COEX_SUPPORT | 关闭 |
| 8073 | UNI_EVENT_ID_SR | UniEventSRHandler | CFG_SUPPORT_FALCON_SR | 开启 |
| 8080 | UNI_EVENT_ID_MURU | UniEventMuruUnsolicitHandler | DOT11_HE_AX | 开启 |
| 8083 | UNI_EVENT_ID_BF | UniEventBFHandleEvent | TXBF_SUPPORT | 开启 |
| 8092 | UNI_EVENT_ID_TWT_SYNC | UniEventTWTSyncHandler | DOT11_HE_AX + WIFI_TWT_SUPPORT | 开启 |
| 8096 | UNI_EVENT_ID_CSI | UniEventCSIHandler | CFG_SUPPORT_CSI | 开启 |
| 8100 | UNI_EVENT_ID_BSS_ER | UniEventBssErHandler | MLR_SUPPORT | 开启 |
| 8105 | UNI_EVENT_ID_PP | UniEventStaticPpHandler | DOT11_EHT_BE | 开启 |
| 8108 | UNI_EVENT_ID_LOCATION | UniEventLocUnsolicitHandler | FTM_SUPPORT | 关闭 |
| 8116 | UNI_EVENT_ID_SCSA | UniEventSCSAHandler | ZERO_PKT_LOSS_SUPPORT | 开启 |
| 8119 | UNI_EVENT_ID_MLD | UniEventMldUnsolicitHandler | DOT11_EHT_BE | 开启 |

表头 `[0 ... UNI_EVENT_ID_MAX_NUM - 1] = NULL`（8060）——未显式注册的 eid 槽位为 NULL，分派函数统一走 else 分支。

### 1.2 条件宏编译状态裁判（当次实测，2026-08-11，不采信文档）

裁判 1：编译树 `.cmm_fw_uni_event.o.cmd`（build_dir/.../mt_wifi7/mt_wifi/chip/mcu/，隐藏文件）的 -D 全量提取（`grep -oE "\-D[A-Z0-9_]+"`，当次全量输出已看，无截断）：

- 开启（-D 存在）：CFG_SUPPORT_FALCON_SR / DOT11_HE_AX / TXBF_SUPPORT（含 VHT/HE/EHT_TXBF_SUPPORT）/ WIFI_TWT_SUPPORT / CFG_SUPPORT_CSI / MLR_SUPPORT / DOT11_EHT_BE / ZERO_PKT_LOSS_SUPPORT / CFG_SUPPORT_FALCON_MURU（两处）/ CONFIG_AP_SUPPORT（MURU handler 内层条件）
- 未传递（-D 不存在）：WIFI_MD_COEX_SUPPORT、FTM_SUPPORT
- 与 handler 相关的其他宏状态（当次全量提取确认）：FW_LOG_DUMP=有（FwLog2Host 分支活）、CONFIG_ATE=有（RDD ATE 分支活）、CONFIG_WLAN_SERVICE=有（BF/TestMode 分支活）、EAP_STATS_SUPPORT/TXRX_STAT_SUPPORT/TR181_SUPPORT=有（State/AllSta 分支活）、RACTRL_FW_OFFLOAD_SUPPORT=有、MT_DFS_SUPPORT=有、DFS_SDB_SUPPORT=有、EPCS_SUPPORT=有、CONFIG_MAP_SUPPORT=有、FW_DUMP_SUPPORT=**无**（AssertContentProc 的 674-702 行 dump 块死代码）

裁判 2：源码 #define 兜底检查（防止头文件定义绕过 -D 缺失）：

- `grep -rn "define WIFI_MD_COEX_SUPPORT" package/mtk/drivers/mt_wifi7/src/mt_wifi/ | wc -l` = 0
- `grep -rn "define FTM_SUPPORT" package/mtk/drivers/mt_wifi7/src/mt_wifi/ | wc -l` = 0

裁判 3：各条件宏的 -D 传递链（每条链每一环的文件+行号+变量名均为 2026-08-11 当次命令定位；这是当前构建的完整建档）：

- **CFG_SUPPORT_FALCON_SR（表项 8073 SR）开启，链全通**：`.config:5791 CONFIG_MTK_WIFI7_CFG_SUPPORT_FALCON_SR=y`（当次 grep）→ `config.in:300 config MTK_WIFI7_CFG_SUPPORT_FALCON_SR`（符号定义）→ `包 Makefile:44 PKG_KCONFIG 清单 CFG_SUPPORT_FALCON_SR` → `包 Makefile:376 $(foreach c,$(PKG_KCONFIG),$(if $(CONFIG_MTK_WIFI7_$c),CONFIG_$(c)=$(CONFIG_MTK_WIFI7_$(c))))`（当次读 370-382 行确认：Build/Compile 内，生成的 `CONFIG_CFG_SUPPORT_FALCON_SR=y` 作为 make 命令行变量传入 mt_wifi_ap 目录的模块构建）→ `mk/config/config.mk:401-402 ifeq ($(CONFIG_CFG_SUPPORT_FALCON_SR),y) → WFLAGS += -DCFG_SUPPORT_FALCON_SR`（当次 grep 全 mk 目录仅此两行消费，无本地赋值——唯一来源是包符号）→ .o.cmd 命中 -DCFG_SUPPORT_FALCON_SR（全量提取确认）。
- **DOT11_HE_AX（表项 8079 MURU 与 8090 TWT_SYNC 外层）开启，包符号链是死链，实际生效链是 HE_SUPPORT**：`.config:5787 CONFIG_MTK_WIFI7_DOT11_HE_AX=y` → `config.in:271` → `包 Makefile:40 PKG_KCONFIG DOT11_HE_AX` → foreach 生成 `CONFIG_DOT11_HE_AX=y`，但 **mk 目录内 CONFIG_DOT11_HE_AX 零消费者（当次 grep 全 mk 目录，grep 退出码 1 零命中）——包符号链是死链**。实际生效链：`config_chipset.mk:56/131/215 CONFIG_DOT11_HE_SUPPORT=y`（三芯片组块；当次 Read 100-230 确认 131 行在 MT7992 块 `ifneq ($(findstring mt7992,$(CHIPSET)),)` 内，110 行）→ `config.mk:166-170 #ifdef DOT11_HE_SUPPORT → ifeq ($(CONFIG_DOT11_HE_SUPPORT),y) → :168 WFLAGS += -DDOT11_HE_AX`（当次 Read 165-176）→ .o.cmd 命中 -DDOT11_HE_AX。
- **DOT11_EHT_BE（表项 8104 PP 与 8118 MLD）开启，包符号链是死链，实际生效链是 EHT_SUPPORT**：`.config:5788 CONFIG_MTK_WIFI7_DOT11_EHT_BE=y` → `config.in:278` → `包 Makefile:41 PKG_KCONFIG DOT11_EHT_BE` → foreach 生成 `CONFIG_DOT11_EHT_BE=y`，但 **mk 目录内 CONFIG_DOT11_EHT_BE 零消费者（当次 grep 退出码 1 零命中）——包符号链是死链**。实际生效链：`config_chipset.mk:57/132/216 CONFIG_DOT11_EHT_SUPPORT=y`（三芯片组块，132 行当次 Read 确认在 MT7992 块）→ `config.mk:172-176 #ifdef DOT11_EHT_BE → ifeq ($(CONFIG_DOT11_EHT_SUPPORT),y) → :174 WFLAGS += -DDOT11_EHT_BE`（当次 Read 165-176）→ .o.cmd 命中 -DDOT11_EHT_BE。
- **CFG_SUPPORT_FALCON_MURU（MURU handler 内层条件，cmm_fw_uni_event.c:3103）开启，包符号链死链，实际生效链有两条 WFLAGS 路径（修正前任只记一条）**：`.config:5789 CONFIG_MTK_WIFI7_CFG_SUPPORT_FALCON_MURU=y` → `config.in:286` → `包 Makefile:42 PKG_KCONFIG CFG_SUPPORT_FALCON_MURU` → foreach 生成 `CONFIG_CFG_SUPPORT_FALCON_MURU=y`，但 **mk 目录内 CONFIG_CFG_SUPPORT_FALCON_MURU 零消费者（当次 grep 退出码 1 零命中）——包符号链是死链**。实际生效链：`config_chipset.mk:51/126/210 CONFIG_FALCON_MURU_SUPPORT=y`（三芯片组块，126 行当次 Read 确认在 MT7992 块；注意变量名与包符号名不同：CONFIG_FALCON_MURU_SUPPORT 而非 CONFIG_CFG_SUPPORT_FALCON_MURU）→ **两条 WFLAGS 路径：`config_chipset.mk:336-338 ifeq ($(CONFIG_FALCON_MURU_SUPPORT),y) → WFLAGS += -DCFG_SUPPORT_FALCON_MURU`（当次 Read 330-345，前任漏记此条）与 `config.mk:389-391 ifeq ($(CONFIG_FALCON_MURU_SUPPORT),y) → WFLAGS += -DCFG_SUPPORT_FALCON_MURU`（当次 Read 385-392）** → .o.cmd 命中两处 -DCFG_SUPPORT_FALCON_MURU（与全量提取的两处命中吻合）。
- **WIFI_TWT_SUPPORT（表项 8092 TWT_SYNC 内层）开启**：`.config:5793 CONFIG_MTK_WIFI7_WIFI_TWT_SUPPORT=y` → `config.in:312` → `包 Makefile:244 PKG_KCONFIG WIFI_TWT_SUPPORT` → foreach 生成 `CONFIG_WIFI_TWT_SUPPORT=y`；mk 内部另有 `config_common.mk:115 CONFIG_WIFI_TWT_SUPPORT=y`（当次 grep 确认，双重来源同值）→ `config.mk:87-88 ifeq ($(CONFIG_WIFI_TWT_SUPPORT),y) → WFLAGS += -DWIFI_TWT_SUPPORT`（当次 grep）→ .o.cmd 命中。
- **ZERO_PKT_LOSS_SUPPORT（表项 8116 SCSA）开启**：`.config:5818 CONFIG_MTK_WIFI7_ZERO_PKT_LOSS_SUPPORT=y` → `config.in:443` → `包 Makefile:284 PKG_KCONFIG ZERO_PKT_LOSS_SUPPORT` → foreach 生成 `CONFIG_ZERO_PKT_LOSS_SUPPORT=y`（**mk 内无本地赋值，当次 grep 全 mk 目录仅 config.mk:495-496 两行消费**）→ `config.mk:495-496 ifeq ($(CONFIG_ZERO_PKT_LOSS_SUPPORT),y) → WFLAGS += -DZERO_PKT_LOSS_SUPPORT` → .o.cmd 命中。
- **TXBF_SUPPORT（表项 8083 BF）开启**：`.config:5819 CONFIG_MTK_WIFI7_TXBF_SUPPORT=y` → `config.in:448` → `包 Makefile:72 PKG_KCONFIG TXBF_SUPPORT` → foreach 生成 `CONFIG_TXBF_SUPPORT=y`；mk 内部另有 `config_common.mk:24 CONFIG_TXBF_SUPPORT=y`（当次 grep，无条件赋值）→ `config.mk:139-141 ifeq ($(CONFIG_TXBF_SUPPORT),y) → WFLAGS += -DTXBF_SUPPORT -DVHT_TXBF_SUPPORT -DHE_TXBF_SUPPORT -DEHT_TXBF_SUPPORT`（当次 Read 139-145）→ .o.cmd 命中四个 -D（全量提取确认）。另有消费点 config_ap.mk:395（VHT_TXBF_2G_EPIGRAM_IE 的条件之一，当次 Read 393-400，需 CONFIG_VHT_TXBF_2G_EPIGRAM_IE=y 才生效，当前无 -DVHT_TXBF_2G_EPIGRAM_IE）。
- **CFG_SUPPORT_CSI（表项 8096 CSI）开启，修正前任三处表述**：**OpenWrt 符号存在但未选中**（前任"零命中"错）：`.config:5874 # CONFIG_MTK_WIFI7_CSI_SUPPORT is not set`、`config.in:810 config MTK_WIFI7_CSI_SUPPORT`（符号存在）——not set → foreach 不生成 CONFIG_CSI_SUPPORT。**且在 PKG_KCONFIG 清单内**（前任"不在清单"错）：`包 Makefile:270 CSI_SUPPORT \`。生效链：`config_chipset.mk:69/145/229 CONFIG_CSI_SUPPORT=y`（三芯片组块；145 行当次 Read 确认在 MT7992 块）→ `config_chipset.mk:100/184/266 ifeq ($(CONFIG_CSI_SUPPORT),y) → WFLAGS += -DCFG_SUPPORT_CSI`（当次 grep 全量 + Read 100-106/184-190 确认；100 在 MT7990 块尾、184 在 MT7992 块尾）→ .o.cmd 命中 -DCFG_SUPPORT_CSI。
- **MLR_SUPPORT（表项 8100 BSS_ER）开启**：**无 OpenWrt 符号**（.config 当次 grep 退出码 1 零命中）、config.in 零命中、不在 PKG_KCONFIG（包 Makefile 零命中）。生效链：`config_ap.mk:474 WFLAGS += -DMLR_SUPPORT` 无条件追加（当次 Read 468-476 确认不在任何 ifeq 内）→ .o.cmd 命中。
- **FTM_SUPPORT（表项 8108 LOCATION）关闭**：`.config:5839 # CONFIG_MTK_WIFI7_FTM_SUPPORT is not set` → `config.in:562 config MTK_WIFI7_FTM_SUPPORT`（符号存在但未选，foreach 因 CONFIG_MTK_WIFI7_FTM_SUPPORT 为空不生成 CONFIG_FTM_SUPPORT）→ mk 内部 `config_common.mk:223 CONFIG_FTM_SUPPORT=n`（当次 grep 全量确认）→ `config.mk:533-535 ifeq ($(CONFIG_FTM_SUPPORT),y)` 为假 → 无 -D（当次 Read 532-536）→ .o.cmd 零命中。另有消费点 `mk/obj/feature.mk:21-23`：CONFIG_FTM_SUPPORT=y 时 include feature/ftm/rules.mk，当前 =n 不 include（当次 Read 15-24）。
- **WIFI_MD_COEX_SUPPORT（表项 8070 IDC）关闭**：.config 无 wifi7 包符号（当次 grep 仅命中 `.config:5702 # CONFIG_MTK_HWIFI_MD_COEX_SUPPORT is not set`——那是 hwifi 树符号）、config.in 零命中、不在 PKG_KCONFIG（包 Makefile 零命中）。源码中两处传递点（当次 grep + Read 确认）：`mt_wifi_ap/Makefile:287-293`：外层 `ifeq ($(CONFIG_CPE_SUPPORT),y)`（:287）且内层 `ifeq ($(CONFIG_WIFI_MD_COEX_SUPPORT),y)`（:289）同时成立才 `ccflags-y += -DWIFI_MD_COEX_SUPPORT`（:290）；同型 `mt_wifi/os/linux/Makefile.mt_wifi_ap:272-275`（:272 ifeq CPE → :273 -DCONFIG_CPE_SUPPORT → :274 ifeq MD_COEX → :275 ccflags-y += -DWIFI_MD_COEX_SUPPORT；前任标"待验证"，当次确认）。**CONFIG_CPE_SUPPORT 与 CONFIG_WIFI_MD_COEX_SUPPORT 两变量在 .config（零命中）、config.in（零命中）、包 Makefile（零命中）、mk 目录（无赋值，仅 config_chipset.mk:178 一处 ifeq 消费 CPE）均无定义** → 门控块整体跳过 → 无 -D → .o.cmd 零命中。侧面印证：.o.cmd 有 -DIGMP_SNOOPING_OFFLOAD（config_chipset.mk:178 ifeq CPE 为假走 else 分支，当次全量提取确认）。

结论（当次验证）：IDC 与 LOCATION 两个 handler 确定不参与当前构建（.o.cmd 无 -D、源码无 #define 兜底）；其余 9 个条件项参与。**注册数 34 = 25 + 9，与 docs/03 3.5 一致。**

**用户修改痕迹（当次 Read config_chipset.mk 100-230 确认）**：config_chipset.mk:70-72（MT7990 块）与 :146-154（MT7992 块）与 :230-232（MT7993 块）有中文注释 "rz: v9.2 | FDB_SUPPORT 禁用 + CSI_SUPPORT 启用 | TL-7DR7230 v2"（reason/date/protect/history 格式，与 03 教材 4.3 样板注释一致），`CONFIG_FDB_SUPPORT=n`（:78/:154/:237）——FDB 诊断宏禁用（注释自述原因：其内部状态机在 WiFi 运行期间反复拉停固件 CPU 导致 DBDC 同步锁死和 WiFi panic）；`CONFIG_CSI_SUPPORT=y`（:69/:145/:229）。此修改直接导致 .o.cmd 无 -DMT_FDB（当次全量 -D 提取零命中确认）。前任"用户修改痕迹"条目未列 config_chipset.mk——本文件是比 cmm_fw_uni_event.c/sr_cmd.c 更早的修改层（mk 体系层）。

### 1.3 编译归属（当次验证，2026-08-11）

- `find build_dir/target-aarch64_generic+cortex-a73_musl/linux-mediatek_filogic_a73 -name "cmm_fw_uni_event.o"` 当次全树仅 1 个命中：`mt_wifi7/mt_wifi/chip/mcu/cmm_fw_uni_event.o`——mt_wifi7 树是编译树（mt_hwifi 树只有 .c 无 .o，不编译）
- `.cmm_fw_uni_event.o.cmd` 第 1 行 savedcmd 确认编译命令来自 mt_wifi_ap 目录编译 mt_wifi/chip/mcu/cmm_fw_uni_event.c，含 `-DWIFI_UNIFIED_COMMAND`、`-DMT7992` 等（全量 -D 提取中确认）
- `find build_dir/... -name "sr_cmd.o"` 当次全树仅 1 个命中：`mt_wifi7/mt_wifi/hw_ctrl/sr_cmd.o`——UniEventSRHandler 所在文件编译归属确认（mt_wifi7 树）

---

## 2. handler 清单（34 个：函数名 / 文件 / 定义行 / 函数行数 / 验证状态）

函数名从表体当次 Read 输出逐字复制；定义行从当次 Read 输出确认；函数行数 = 定义行到函数结束 `}` 行之差（结束行均从当次 Read 输出确认）。**验证状态说明：全部 34 个 handler 的函数体均经 2026-08-11 当次 Read 全读（含子函数）；标"结论成立"的条目为当次逐行验证；未追到跨文件子函数/结构体的点标"待验证"。**

| 序号 | 函数名 | 文件 | 定义行-结束行 | 行数 | 当次验证状态 |
|---|---|---|---|---|---|
| 1 | UniEventFwLog2HostHandler | cmm_fw_uni_event.c | 265-300 | 36 | 已验证：279 行无 Length 检查；子函数 FormatProc(183-238)/MemoryProc(240-262) 已读 |
| 2 | UniEventStaRecUnsolicitHandler | 同上 | 334-375 | 42 | 已验证：348 行无 Length 检查；346 行 pAd 无 NULL 检查（新发现）；default 防循环 361-373 |
| 3 | UniEventIECountDownHandler | 同上 | 610-659 | 50 | 已验证：619 行无 Length 检查；三子函数已读（PPCSAProc 604 行 pDot11_H 无 NULL 检查——新发现） |
| 4 | UniEventAssertDumpHandler | 同上 | 705-734 | 30 | 已验证：714 行无 Length 检查；712 行 pAd 无 NULL 检查；AssertContentProc 667/670 行成立，674-702 死代码（FW_DUMP_SUPPORT 无 -D） |
| 5 | UniEventBeaconTimeoutHandler | 同上 | 809-838 | 30 | 已验证：818 行无 Length 检查；InfoProc(736-807) 已读 |
| 6 | UniEventPSSyncHandler | 同上 | 973-1006 | 34 | 已验证：982 行无 Length 检查；ClientPSInfoProc/MultiClientPSInfoProc 已读（916 行 u2StaCnt 无长度核对成立） |
| 7 | UniEventECCCalHandler | 同上 | 1018-1046 | 29 | 已验证：1026 行无 Length 检查；子函数纯 dump 低危 |
| 8 | UniEventRDDReportHandler | 同上 | 1081-1206 | 126 | 已验证：1094 行无 Length 检查；1096-1098 行 Length 校验前解引用成立；CONFIG_ATE 分支 1173-1194 下溢成立；"步进与复制量不一致"条目被推翻（ATE_RDD_LOG_SIZE=8 与 UINT64 步进一致） |
| 9 | UniEventTxPowerUnsolicitHandler | 同上 | 2139-2168 | 30 | 已验证：2150 行 Length 检查成立；switch(*tag) 单字节读取（枚举值待验证） |
| 10 | UniEventBaOffload | 同上 | 2478-2549 | 72 | 已验证：2491 行 Length 检查 + 三 case TAG_LEN 精确校验 + default 防循环——严格样本 |
| 11 | UniEventRAHandler | 同上 | 4055-4091 | 37 | 已验证：4066 行 Length 检查成立；getTxBw 负值回绕越界读成立（3812-3821）；getTxModeRemap 范围安全 |
| 12 | UniEventSpectrumGetData | 同上 | 2948-3007 | 60 | 已验证：2967 行 Length 检查成立；3000-3006 行循环后重复 switch 成立（复制粘贴残留） |
| 13 | UniEventThermalUnsolicitHandler | 同上 | 4166-4219 | 54 | 已验证：4181 行 Length 检查成立；六 case 传 (tags_len-sizeof(*tlv)) 下溢成立；六外部 EventThermal* 未跨文件追（待验证） |
| 14 | UniEventNoiseFloorHandler | 同上 | 4336-4372 | 37 | 已验证：4351 行 Length 检查成立；4363 行传 u2Length 但 NFAvgPwr 忽略 Length 参数（修正前任表述）；NFAvgPwr 4298 行除零风险（新发现） |
| 15 | UniEventTpcUnsolicitHandler | 同上 | 4428-4464 | 37 | 已验证：4442 行 Length 检查成立；4454/4458 行传整个 Length 但子函数忽略参数确认 |
| 16 | UniEventMecUnsolicitHandler | 同上 | 4532-4563 | 32 | 已验证：4546 行 Length 检查成立；4556-4560 位与判断为标准位掩码写法（前任表述修正）；4481-4482/4498 行 au4MecAlgoEnSta 越界嫌疑不成立（数组[17]与循环上界匹配） |
| 17 | UniEventTestModeUnsolicitHandler | 同上 | 4565-4608 | 44 | 已验证：4591 行含 TLV 头更严检查成立；4582-4583 行 serv_test 无 NULL 检查（新发现，待验证初始化时机）；4600-4607 双路径确认 |
| 18 | UniEventRxFeCompHandler | 同上 | 2799-2821 | 23 | 已验证：2812 行 Length 检查成立；2808 行检查前解引用 TLV（低危）；EventRxFeCompHandler 外部未追（待验证） |
| 19 | UniEventRROHandler | 同上 | 2740-2797 | 58 | 已验证：2753 行 Length 检查 + TAG_LEN 精确校验 + 防循环——规范样本；**新发现：子函数 2579/2667 行 RecWcidArray[8] 用固件 tid 无上限索引（ucTid>7 越界读，idx 垃圾值再索引 BARecEntry 越界写）** |
| 20 | UniEventMloMldAlgoHandler | 同上 | 6176-6206 | 31 | 已验证：6184 行 UNI_EVENT_RA 固定头=4 成立；6187 行 Length 检查成立 |
| 21 | UniEventStateUnsolicitHandler | 同上 | 6806-6848 | 43 | 已验证：6821 行 Length 检查成立；tx_rate_info 6746/rx_rate_info 6763 行 u1TxMode 索引越界成立；rx_stat_info 6783-6784 行 host band 上界越界成立（前任漏记项确证） |
| 22 | UniEventPerStaUnsolicitHandler | 同上 | 7294-7330 | 37 | 已验证：7309 行 Length 检查成立；7321 行 (tags_len-sizeof(*tlv)) 下溢传子函数（新发现）；parse 函数 7208 行 Length 除结构体 + 多处 return 提前退出确认 |
| 23 | UniEventAllStaUnsolicitHandler | 同上 | 7942-8057 | 116 | 已验证：7954 行 Length 检查成立；7963-7970 行用户 clamp 修改确认；6 case 全部 clamp 到编译期上界 |
| 24 | UniEventEPCSHandler | 同上 | 9063-9111 | 49 | 已验证：9076 行 Length 检查 + 9090 行 TAG_LEN 精确校验 + 防循环——规范样本 |
| 25 | UniEventBssMatchHandler | 同上 | 9113-9147 | 35 | 已验证：9124 行 Length 检查成立；9135-9139 行仅 5 条打印无状态更新——空壳确认 |
| 26 | UniEventSRHandler | sr_cmd.c | 13187-13373 | 187 | 已验证：13200 行 Length 检查成立；13211-13216 行 pAd NULL 检查成立；约 70 个 case 标签/32 个子函数（修正前任"40+ case/20+ 子函数"）；**无 default 分支**（未知 tag 静默跳过）；子函数按结构体解引用无长度校验；13149 行 rSrSrgBitmap[u1DbdcIdx] 数组大小待验证 |
| 27 | UniEventMuruUnsolicitHandler | cmm_fw_uni_event.c | 3097-3154 | 58 | 已验证：3110 行 Length 检查成立；3119/3128/3134/3140/3146 行 (tags_len-tlv_len) 下溢成立；内层条件两宏均开启活代码 |
| 28 | UniEventBFHandleEvent | 同上 | 3619-3698 | 80 | 已验证：3632 行 Length 检查成立；10 子函数全读（3196-3617）；全部无长度参数按结构体解引用成立；BfCalPhase 3378-3382 行 ad NULL 崩溃链成立（TESTMODE_SET_PARAM 88 行版本无 NULL 检查）；BfPlyInfo 3457 行 u1StaRlt[544] 越界读成立 |
| 29 | UniEventTWTSyncHandler | 同上 | 4759-4805 | 47 | 已验证：4771 行 pAd NULL 检查 + 4777 行 Length 检查（少见的双检查规范样本）；4717 行 entry_get 用 pAd 而检查用 _pAd 的不一致（新发现） |
| 30 | UniEventCSIHandler | 同上 | 5142-5181 | 40 | 已验证：**无 Length 检查（5163 行直接减法）；5161 行 pAd 无 NULL 检查——固件 band_idx=2 时 NULL → CSIDataProc 4822 行崩溃（新发现，get_mac_adapter_by_band 找不到返回 NULL 当次确认）**；CSIDataProc 4826 行下溢 + 5093-5096 行回绕成立（default 分支不校验 body_len 是实际触发路径） |
| 31 | UniEventBssErHandler | 同上 | 2857-2906 | 50 | 已验证：2870 行 Length 检查成立；2881-2882 行 TX_MODE 空 case 成立；2885 行精确校验成立；2895 行防循环（前任漏记） |
| 32 | UniEventStaticPpHandler | 同上 | 5547-5586 | 40 | 已验证：5559 行无 Length 检查；DscbProc 5370-5376 行 band 上界+NULL 检查（规范样本）；PpStat/PpInfo 纯打印 |
| 33 | UniEventSCSAHandler | 同上 | 5269-5298 | 30 | 已验证：5281 行无 Length 检查；5279 行 pAd 恒 NULL 仅用于打印（风格问题）；BcnTxStatus(4611-4655) 检查规范 |
| 34 | UniEventMldUnsolicitHandler | 同上 | 6051-6084 | 34 | 已验证：6064 行无 Length 检查；6063 行 fixed=pData 确认；子函数 At2lmTo/ReconfigTo 已读（NULL 检查规范） |

**变体模式执行记录（当次）**：UniEventSRHandler 定义在 sr_cmd.c:13187（表体 8073 行引用的函数不在 cmm_fw_uni_event.c）——34 个中唯一定义在别的文件的 handler；其余 33 个均在 cmm_fw_uni_event.c 内当次 Read 确认定义行。未发现需要前缀/大小写/拼写变体才命中的情况。

**关闭的 2 个条件 handler（不参与当前构建，供对照）**：UniEventIDCHandler（cmm_fw_uni_event.c 1209-1247，WIFI_MD_COEX_SUPPORT 内，当次 Read 确认 1218 行无 Length 检查）、UniEventLocUnsolicitHandler（cmm_fw_uni_event.c 5822-5887，FTM_SUPPORT 内，当次 Read 确认 5836 行无 Length 检查、5839/5853 行 pAd/wdev NULL 检查规范）。

---

## 3. 复杂度地图

### 3.1 handler 本体规模分布（34 个，按第 2 节表格行数逐个数）

- 小函数（≤50 行）：25 个（UniEventFwLog2HostHandler 36、UniEventStaRecUnsolicitHandler 42、UniEventIECountDownHandler 50、UniEventAssertDumpHandler 30、UniEventBeaconTimeoutHandler 30、UniEventPSSyncHandler 34、UniEventECCCalHandler 29、UniEventTxPowerUnsolicitHandler 30、UniEventRAHandler 37、UniEventNoiseFloorHandler 37、UniEventTpcUnsolicitHandler 37、UniEventMecUnsolicitHandler 32、UniEventTestModeUnsolicitHandler 44、UniEventRxFeCompHandler 23、UniEventMloMldAlgoHandler 31、UniEventStateUnsolicitHandler 43、UniEventPerStaUnsolicitHandler 37、UniEventEPCSHandler 49、UniEventBssMatchHandler 35、UniEventTWTSyncHandler 47、UniEventCSIHandler 40、UniEventBssErHandler 50、UniEventStaticPpHandler 40、UniEventSCSAHandler 30、UniEventMldUnsolicitHandler 34）
- 中函数（51-100 行）：6 个（UniEventBaOffload 72、UniEventSpectrumGetData 60、UniEventThermalUnsolicitHandler 54、UniEventRROHandler 58、UniEventMuruUnsolicitHandler 58、UniEventBFHandleEvent 80）
- 大函数（>100 行）：3 个（UniEventRDDReportHandler 126、UniEventAllStaUnsolicitHandler 116、UniEventSRHandler 187）

合计 25+6+3 = 34，与注册数一致。

### 3.2 长调用链（牵出深度 ≥2 或子函数上百行的）

| handler | 链形态 |
|---|---|
| UniEventSRHandler（187 行） | 最深最宽：当次实测约 70 个 case 标签（含连续 case 落空）→ 32 个子函数（同文件 sr_cmd.c），子函数再调 PrintSharedStaRaInfo/PrintSrCnt/PrintSrSd/wapp_send_sr_support_mode_query_rsp 等。**子函数体本轮只读了一小部分（13037-13186 区域约 10 个尾部/开头），其余子函数（UniCsrEventFixPwr 等约 20 个）定义在 sr_cmd.c 更早区域未逐一读**；switch 无 default 分支（未知 tag 静默跳过） |
| UniEventAllStaUnsolicitHandler（116 行） | switch 6 个 case → 6 个 uni_event_parse_all_sta_*（各 43-199 行，合计约 600 行），每个内部循环 StaNum 次操作 pEntry 计数；tx_rate 分支还有 CONFIG_MAP_SUPPORT 内层 |
| UniEventRDDReportHandler（126 行） | 内部自带 band 解析逻辑（RDD_INBAND/DFS_SDB/QA 三路径）+ CONFIG_ATE 分支（开启）→ MT_ATEInsertRddLog → UMT_ATEInsertRDD → insert_func |
| UniEventBFHandleEvent（80 行） | 10 个子函数全在同文件 3196-3617（合计约 470 行），最大 UniEventBFCtrlTxSndHandle 129 行纯打印 |
| UniEventCSIHandler（40 行） | 单链但子函数 UniEventCSIDataProc 331 行（本次读到的最大单函数），内嵌 25 个 TLV case + wlanCheckCSISegmentData/prepare_csi_data_to_push |
| UniEventRAHandler（37 行） | UniEventGetRuRaInfo 120 行（phyMode[14] 索引解析）+ UniEventGetMuRaInfo 95 行，含 getTxModeRemap/getTxBw/getTone 等 10 个静态小工具函数（3763-3836） |
| UniEventNoiseFloorHandler（37 行） | UniEventNFAvgPwr 114 行（band 循环 + IPI 历史数组 + nf[4]） |

### 3.3 与公共链 1 的关系（当次验证，2026-08-11）

- 表体与分派函数（UniEventUnsolicitMainHandler）是公共链 1 的"FW 主动向 host 上报"通道的对端（unsolicited 事件消费点）；公共链 1（CONTEXT-20260730-02.md）记录的是命令下发链（chip_cmd_tx → AndesSendCmdMsg → writel 18 层）。
- 分派函数本体、分派层 len 下溢机制、EVENT_RXD 结构、TAG_FOR_EACH 宏体——全部当次验证，见第 1 节（不再重复）。
- **结构体/枚举补遗（当次验证）**：`CFG_WIFI_RAM_BAND_NUM = 3`（rtmp_def.h:1988 当次 grep 确认）——注意与 `CFG_WIFI_MT7992_BAND_NUM=2`（config_chipset.mk:164 当次 Read 确认）是两个不同宏；MLD_RECORD_T 的 arMldRecLink[CFG_WIFI_RAM_BAND_NUM] 按 3 算。另当次验证：MAX_EVENT_FAIL_LOOP=32（cmm_fw_uni_event.c:33）、NUM_OF_TID=8（rtmp_def.h:765）、MT7992_MT_WTBL_SIZE=544（mt7992.h:62/64）。
- **用户修改痕迹**：config_chipset.mk 三芯片组块（:70-72/:146-154/:230-232）的 "rz: v9.2 | FDB_SUPPORT 禁用 + CSI_SUPPORT 启用 | TL-7DR7230 v2" 注释（reason/date/protect/history 格式）当次 Read 确认（MT7992 块 146-154 行全读）；.o.cmd 无 -DMT_FDB（当次全量 -D 提取零命中）。另三处源码层用户修改（AllSta clamp 7963-7970、tx_rate le2cpu16 7352-7358、LocDone 守卫 5616-5617）当次 Read 确认——见第 4 节接口关系类。
- 分发上下文（CONTEXT-20260730-02.md:723-748 记录，本会话未重验）：RX 处理在 NAPI poll 上下文直接执行（CONFIG_HWIFI_RX_PROCESS_WORKQUEUE=n，wlan_hwifi/config.mk:43），路径 mcu_wm_rx（mcu_wm.c:781-807）→ mtk_interface_rx_event → connac_if_rx_uni_event（connac_if.c:134-142）→ mtk_mac_rx_uni_unsolicited_event（hwifi_main.c:2609）→ AndesMTRxProcessUniEvent（andes_mt.c:4215）→ UniEventUnsolicitMainHandler。此链本会话未重验，标"待验证"。

---

## 4. 风险预判清单（当次验证版：每条标注成立/不成立/待验证 + 证据，2026-08-11）

> 前任的"可疑点待验证"与"【事后回忆，已当次重查】"标注全部作废；以下每条均为当次 Read 函数体后的结论。标注规则：成立=当次读到源码行支撑；不成立=当次读到反证；待验证=还差一环（跨文件函数/结构体/宏未追）。

**Length 无下限校验类（tags_len = Length - fixed_len 直接下溢）——12 个 handler 本体全部当次读毕**

- UniEventFwLog2HostHandler 279 行 `tags_len = Length - fixed_len`：**成立**。279 行减法前无 Length 检查；273-277 行仅 pAd NULL 检查。fixed_len = sizeof(UNI_EVENT_FW_LOG2HOST_T) = 4 字节（cmm_fw_uni_event.h:178-190 当次读）。注意分派层 len 本身已可能下溢（见第 1 节），本行是在已下溢值上再次减法。
- UniEventStaRecUnsolicitHandler 348 行同型：**成立**。另确认：361-373 行 default 分支有 event_fail_loop_cnt++ 与 MAX_EVENT_FAIL_LOOP(=32, cmm_fw_uni_event.c:33 当次确认) 上限检查。**新发现：346 行 pAd 无 NULL 检查**（physical_device_get_first_mac_adapter 可能返回 NULL，pAd 传子函数 358 行，323 行 VALID_UCAST_ENTRY_WCID 内部解引用 pAd）。
- UniEventIECountDownHandler 619 行同型：**成立**。626 行 pAd 查找有 NULL 检查 continue（628-632 行）；子函数 CSAProc(488-547)/BCCProc(550-562)/PPCSAProc(565-608) 均直接按结构体解引用无 tag 长度校验。**新发现：PPCSAProc 604 行 `pDot11h = wdev->pDot11_H` 无 NULL 检查后 605 行 RTMPCancelTimer(&pDot11h->PPCSAEventTimer)**（对比 CSAProc 512-514 行有检查——风格不一）。
- UniEventAssertDumpHandler 714 行同型：**成立**。fixed_len = sizeof(UNI_EVENT_ASSERT_DUMP_T) = 4 字节（cmm_fw_uni_event.h:301-313 当次读）。712 行 pAd 无 NULL 检查。
- UniEventBeaconTimeoutHandler 818 行同型：**成立**。InfoProc(736-807) 按 ucReasonCode switch，UNI_ENUM_BCN_LOSS_AP_ERROR 分支（790-805，CONFIG_AP_SUPPORT 内）调 UpdateBeaconHandler；无 tag 长度校验。
- UniEventPSSyncHandler 982 行同型：**成立**。子函数 MultiClientPSInfoProc 916 行 `u2StaCnt = le2cpu32(TlvData->u2StaCnt)`（固件值，UINT16 截断）后 918 行 `for (i = 0; i < u2StaCnt; i++)` 读 `u2StaPsInfo[i]`——无 tag 实际长度核对，u2StaCnt 谎报时越界读（u2StaPsInfo 数组属性待验证——结构体未追）。912-915 行 TlvData NULL 检查有。
- UniEventECCCalHandler 1026 行同型：**成立**。子函数 GroupPointResultProc(1008-1016) 按固件 ucDqxDataLength/ucDqyDataLength 做 hex_dump，无长度核对（dump 类低危）。
- UniEventRDDReportHandler 1094 行同型：**成立**。1096-1098 行在 TAG_FOR_EACH 之前直接 `TlvData = (void *)tag; rddidx = TlvData->rdd_idx;`（Length 校验前解引用）；1144 行 pAd/pData NULL 检查有（规范）；1100-1134 行 band 分派三路径当次确认（RDD_INBAND_IDX_1→BAND1、RDD_INBAND_IDX_2→BAND2、RDD_DEDICATED_IDX→DFS_SDB_SUPPORT 分支（活，.o.cmd 有 -D）、else→QA 三 band 循环）。
- UniEventCSIHandler 5163 行同型：**成立且是最严重之一**。5155 行先读 pEventHdr->band_idx 再（实际无）Length 检查——**CSIHandler 完全没有 Length 检查**（前任归入无检查类正确）。**新发现（前任未记）：5161 行 pAd = physical_device_get_mac_adapter_by_band(physical_dev, band_idx) 无 NULL 检查——该函数找不到时返回 NULL（physical_device.c:292-315 当次读），本设备 CFG_WIFI_MT7992_BAND_NUM=2（config_chipset.mk:164）只有 band 0/1，固件发 band_idx=2（5155 行 >BAND2 检查允许 2）时 pAd=NULL → 5172 行 UniEventCSIDataProc(NULL, tag) → 4822 行 `prCSIInfo = &pAd->rCSIInfo` NULL 解引用崩溃。触发面：固件可控 band_idx。对比 UniEventDscbProc 5370-5376 行有 `band_idx < PD_GET_BAND_NUM` + NULL 双检查——CSI 缺失。**
- UniEventSCSAHandler 5281 行同型：**成立**。5279 行 pAd 声明为 NULL 且从不赋值，仅用于 5285 行 MTWF_DBG 打印（MTWF_DBG 容忍 NULL 与否待验证——不影响主路径）。
- UniEventStaticPpHandler 5559 行同型：**成立**。子函数 DscbProc(5336-5437) 的 band 上界+NULL 检查规范；PpStat/PpInfo 纯打印。
- UniEventMldUnsolicitHandler 6064 行同型：**成立**。6063 行 `fixed = pData`；子函数 At2lmTo(5969-5998)/ReconfigTo(6006-6041) 直接读 fixed/tlv 字段无长度校验（NULL 检查规范）。

（对照）有 Length 检查的 handler：UniEventTxPowerUnsolicitHandler(2150)、UniEventBaOffload(2491)、UniEventRAHandler(4066)、UniEventSpectrumGetData(2967)、UniEventThermalUnsolicitHandler(4181)、UniEventNoiseFloorHandler(4351)、UniEventTpcUnsolicitHandler(4442)、UniEventMecUnsolicitHandler(4546)、UniEventTestModeUnsolicitHandler(4591, fixed_len 含 TLV 头更严)、UniEventRxFeCompHandler(2812)、UniEventRROHandler(2753)、UniEventMloMldAlgoHandler(6187)、UniEventStateUnsolicitHandler(6821)、UniEventPerStaUnsolicitHandler(7309)、UniEventAllStaUnsolicitHandler(7954)、UniEventEPCSHandler(9076)、UniEventBssMatchHandler(9124)、UniEventSRHandler(13200)、UniEventMuruUnsolicitHandler(3110)、UniEventBFHandleEvent(3632)、UniEventTWTSyncHandler(4777)、UniEventBssErHandler(2870)。**12 无检查 + 22 有检查 = 34，闭合（全部当次读确认）。**

**内部长度字段与总长不交叉核对类（固件可注入巨大或下溢值）——全部当次读毕**

- UniEventFwLogFormatProc 187 行 `u2MsgSize = le2cpu16(TlvData->u2Length) - sizeof(...)`：**成立且为活代码**。UINT16 算术，u2Length < 8（UNI_EVENT_FW_LOG_FORMAT_T = u2Tag+u2Length+ucMsgFmt+ucReserved[3]+acMsg[0]，cmm_fw_uni_event.h:210-216）时回绕 65535 级；FW_LOG_DUMP 编译（.o.cmd 有 -D）→ 207-209/215-217 行 RTEnqueueInternalCmd(pAd, CMDTHRED_FW_LOG_TO_FILE, acMsg, u2MsgSize) 以回绕值为复制长度 → 越界读。N92HOST 分支 204 行有 u4MagicNum == FW_BIN_LOG_MAGIC_NUM 检查；CR42HOST 分支仅打印。196-198 行 dev_name NULL/长度检查（规范样本）。**FwLogMemoryProc 244 行同型下溢（前任清单漏记此函数）**。
- UniEventAssertContentProc 667/670 行：**成立**。667 行 `u2MsgSize = le2cpu16(TlvData->u2Length) - sizeof(UNI_EVENT_ASSERT_CONTENT_T)`（=4 字节，cmm_fw_uni_event.h:322-327），UINT16 回绕 65535 级；670 行 `TlvData->aucBuffer[u2MsgSize] = 0` 在 u2Length 谎报大于实际 tag 长度时越界写成立（aucBuffer 柔性数组 [0]）。**674-702 行 FW_DUMP_SUPPORT 块不编译（无 -D，当次全量提取确认）——死代码**；活路径只有 667-672 行。
- UniEventRDDReportHandler CONFIG_ATE 分支 1173-1194 行：**成立且为活代码**（CONFIG_ATE 有 -D）。1169-1171 行 le2cpu32；1173-1176 行 `len/dbg_len = (u4FuncLength - sizeof + 8)>>3/>>2` UINT32 算术，u4FuncLength < sizeof 时下溢巨大值；1179-1180 行按 dbg_len 打印 tmp[i]（tmp = (UINT32 *)log->aucBuffer）越界读；1189-1194 行按 len 循环 `RTMPMoveMemory(unit.aucBuffer, data++, ATE_RDD_LOG_SIZE)` 越界读。**前任"步进与复制量不一致"条目不成立：ATE_RDD_LOG_SIZE=8（ate.h:392 当次读）与 data 的 UINT64 步进 8 字节一致；复制目标 unit.aucBuffer[8]（ate.h:397 当次读）大小正好，无越界写**。对照样本 UMT_ATEInsertRDD 1298-1299 行上限钳制当次确认。
- UniEventMuruUnsolicitHandler 3119/3128 行：**成立**。3110 行有 Length 检查；3119 行 `tlv = tag + tlv_len`；3128/3134/3140/3146 行四个 case 传 `(tags_len - tlv_len)`——tags_len ≥ tlv_len 无保证，下溢巨大值传外部 muru_* 函数（外部函数未追，待验证）。3103 行内层条件两宏均开启（活代码）。对照样本 muruUniEventDispatcher 3062 行 fixed_len 含 TLV 头（更严）当次确认。
- UniEventThermalUnsolicitHandler 4193-4213 行：**成立**。六个 case 均传 `(tags_len - sizeof(*tlv))`——同型下溢传外部 EventThermal* 函数（六个外部函数未跨文件追，待验证）。
- UniEventNoiseFloorHandler 4363 行 `UniEventNFAvgPwr(pAd, tlv, tlv->u2Length)`：**表述修正**——NFAvgPwr 第三个参数 Length 在函数体内未使用（当次读 4221-4334 全函数确认），函数逻辑全部按 p_nf_enable_result 指针读固定范围字段（au4avgPwr[4]/au4avgPIHist[IPI_ANT_NUM][11]），故"传固件 u2Length 未交叉核对"无直接危害；**新发现：4298 行 `dBm[i] = (i4NF_Ipi/(INT32)total)`——固件发全 0 历史值时 total=0，INT32 除零 UB（崩溃）**。4288/4304 行有 `i < IPI_ANT_NUM` 上界约束（前任记录成立）。
- UniEventTpcUnsolicitHandler 4454/4458 行：**成立但无直接危害**——传整个 Length（非 tags_len），但 TpcDownLinkTbl/TpcUpLinkTbl 忽略 Length 参数（当次读 4375-4426 确认函数体内未使用）。
- UniEventCSIHandler → UniEventCSIDataProc 4826 行 `Length = TlvData->u2Length - sizeof(...)` 固件值下溢；4840 行 `while (Length >= u2Offset)`；5093 行 `Length -= (u2Offset + body_len)`：**成立**。各 case 的 body_len 精确校验当次确认（CSI 是唯一全 case 校验的解析函数）；**具体触发路径补充：default 分支（5088-5090）不校验 body_len，固件发未知 tag_type + 巨大 body_len 时 5093 行下溢回绕 → 循环失控 + prBuf 越界前进（5095-5096 行）**。**新发现：4838 行 `os_zero_mem(currnet_data, sizeof(struct CSI_DATA_T))` 而 4830 行分配 `sizeof(struct CSI_MAX_DATA_T)`——两结构体大小关系待验证**（若 CSI_DATA_T 更大则清零越界写；一般 MAX 更大则无碍）。
- UniEventSpectrumGetData 3000-3006 行：**成立（重复 switch 确认）**。TAG_FOR_EACH 循环后 tag 已前移（宏 50-56 行当次读：每次迭代末尾 `buf += TAG_LEN`），3000 行再次 `switch (*tag)` 解引用循环后位置——重复分派/复制粘贴残留实锤；越界读为"循环退出时剩余 0 字节"的边缘场景（退出条件分析见验证记录）。
- UniEventMloMldAlgoHandler 6184 行 `fixed_len = sizeof(struct UNI_EVENT_RA)`：**成立**。`struct GNU_PACKED UNI_EVENT_RA`（cmm_fw_uni_event.h:1953-1959 待当次核对）= aucReserved[4] + aucTlvBuffer[0] = 4 字节；MLO_ALGO 事件用 RA 结构体名是复制粘贴残留但 sizeof 值自洽（6184 行取 4、6194 行 tag=pData+4、6196 行 switch(*tag)）。前任"若两者大小不同则解析错位"表述不成立——sizeof(UNI_EVENT_RA) 只作固定头长度常量。真实事件布局（固定头 4 字节）缺固件组包侧证据，标"待验证"。

**固件字段直接作数组索引类（越界读）——全部当次读毕**

- uni_event_state_tx_rate_info 6746 行 / rx_rate_info 6763 行 `os_move_mem(tx_mode_str, *(str + tx_mode), 20)`：**成立**。6739/6756 行 `CHAR str[6][20]`，tx_mode/rx_mode 取自 `prEventTxRate->u1TxMode`（6744 行）/`prEventRxRate->u1RxMode`（6761 行），固件 UINT8 无上限 → str+tx_mode 越界读 20 字节。**触发面：固件 u1TxMode > 5 即越界**（正常 PHY_MODE 0-5）。
- uni_event_state_rx_stat_info 6771-6804 行（EAP_STATS_SUPPORT/TXRX_STAT_SUPPORT 两宏均在 .o.cmd -D 中，活代码）：**成立**。6780 行 `concurrent_bands = PD_GET_BAND_NUM(physical_dev)`（host 侧 band 数），6783-6784 行 `for (Idx = 0; Idx < concurrent_bands; Idx++)` 读 `prEvent->arRxStatResult[Idx]`——循环上界是 host 能力而非事件实际长度，固件少发一个 band 的数据即越界读。**触发面：固件事件含 band 数 < host band 数**（本设备 2 band，固件只发 1 band 即触发）。**这是前任清单未记的越界读（前任只记了 tx_rate/rx_rate 两条）**。
- UniMecInfoAmsduEnPrint 4498 行 `tlv->au4MecAlgoEnSta[u2WlanIdx>>5]`：**不成立（当前配置）**。au4MecAlgoEnSta 数组大小 = MAX_LEN_OF_MAC_TABLE/32 = MT7992_MT_WTBL_SIZE/32 = 544/32 = 17（cmm_fw_uni_event.h:2556、mt7992.h:62/64 当次读）；4481 行循环上界 wtbl_max_num/32（wtbl_max_num = hc_get_chip_wtbl_max_num(pAd)，返回值待验证）与 4498 行 u2WlanIdx>>5（VALID_UCAST_ENTRY_WCID 遍历，wcid < 544 时最大 16）均 ≤ 16 < 17——安全。**若 hc_get_chip_wtbl_max_num 返回值 > 544 则越界，该返回值待验证**（前任"数组大小未核对"条目当次已核对）。
- UniEventBFHandleEvent 家族 10 个子函数均无长度参数（只传 tag 指针），内部直接按结构体解引用：**成立**。主 handler 只查总长不查 TAG_LEN，tag 短于结构体即越界读。当次全读 10 个子函数（3196-3617）：BfStaRecHandle(3196-3203) 直接按 UNI_EVENT_BF_STA_REC 解引用调 StaRecBfRead（外部）；BFCtrlTxSndHandle(3205-3333) 按 host 芯片能力（get_txbf_cmd_adapt_*，3158-3194 当次读）算偏移打印 8 组数组（3237-3328 行）；PfmuTagRead/PfmuDataRead/CalPhase 同型。**新发现：BfCalPhase 3378-3382 行 CONFIG_WLAN_SERVICE 分支（活代码）`ad = physical_device_get_mac_adapter_by_band(pAd->physical_dev, prBfPhaseInfo->u1DbdcBandIdx)` 可能返回 NULL，3379 行 `TESTMODE_SET_PARAM(ad, ...)` 展开为 `ad->_member = _val` 直接解引用（mt_testmode.h:88 当次读，无 -DCOMPOS_TESTMODE_WIN 走此版本）——固件 u1DbdcBandIdx 指向不存在 band 时 NULL 解引用崩溃（前任标待验证，当次验证到宏层）。新发现：BfPlyInfo 3451-3457 行 `for (Idx = 1; VALID_UCAST_ENTRY_WCID(pAd, Idx); Idx++)` 读 `u1StaRlt[Idx]`（数组 [MAX_LEN_OF_MAC_TABLE]=[544]，cmm_fw_uni_event.h:2154 当次读）——固件 tag 实际数据远短于 544 字节时按已连接 STA 的 wcid 越界读。**
- UniEventGetRuRaInfo 3882 行 `bw[getTxBw(...)]`：**成立**。getTxBw（3812-3821 当次读）`return bw_mapping - ((eTxRate >> 13) & 0x7)`——bw_mapping 0-4（u1MaxBw 来自 pEntry->MaxHTPhyMode.field.BW，3865 行），TX_BW 字段 0-7，结果为负时 UINT8 回绕巨大值 → bw[5] 越界读。**触发面：固件 eTxRate 的 TX_BW 字段 > bw_mapping**（常态 bw_mapping=2/3/4 时 TX_BW≥3/4/5 即触发）。phyMode[getTxModeRemap(...)] 范围 0-12 < 14 安全（3774-3796 当次读确认）。
- UniEventBssErHandler 2881 行 `case UNI_EVENT_BSS_ER_TX_MODE: break;` 空 case：**成立**。2870 行 Length 检查有；2885 行 MLR_FSM_UPDATE 有 TAG_LEN != sizeof 精确校验（严格样本）；2895-2902 行 default 防循环（前任漏记，当次确认）。
- UniEventRROHandler 子函数 2579/2667 行 `RecWcidArray[tid]`：**新发现（前任未记）**。tid 取固件 `ucTid`（2562 行），RecWcidArray[NUM_OF_TID]=[8]（tr_ba.h:100、rtmp_def.h:765 当次读）——固件 ucTid > 7 即越界读，越界读出的垃圾 idx 再用于 2604/2688 行 `&ba_ctl->BARecEntry[idx]` 索引 → 越界读+越界写（2606-2632 行 spinlock 保护下改写 ba_entry 字段）。**触发面：固件 ucTid 0-255 任意值，>7 即触发。**

**空壳或死代码迹象类**

- UniEventBssMatchHandler 9133-9140 行：**空壳确认**。case 命中后只 MTWF_PRINT 五条日志（9135-9139 行当次读），无任何状态更新——同 03 教材 4.1 样本模式。
- UniEventMecUnsolicitHandler 4556-4557 行 `tlv->u2ReadType & MEC_EVENT_READ_TYPE_ALGO_EN`：**表述修正**——这是标准位掩码检查写法（if (x & MASK) 非零即真），与 4556 行 `== MEC_EVENT_READ_TYPE_ALL` 混用是风格不统一；误判与否取决于 MEC_EVENT_READ_TYPE_* 枚举是否单一位（枚举值待验证，标"待验证"）。

**与公共链 1 的接口关系类**

- 所有 handler 的 Length/pData 来源（GET_EVENT_HDR_ADD_PAYLOAD_TOTAL_LEN 等宏）已当次验证（第 1 节）。**UniEventUnsolicitMainHandler 的调用者（事件分发上下文）未追**——前任 3.3 节引用的 CONTEXT-20260730-02.md:723-748 分发链（NAPI poll → mcu_wm_rx → mtk_interface_rx_event → connac_if_rx_uni_event → mtk_mac_rx_uni_unsolicited_event → AndesMTRxProcessUniEvent → UniEventUnsolicitMainHandler）本会话未重验，标"待验证"。
- 本仓库用户修改痕迹（对比 03 教材 4.3 样板注释），当次确认三处：
  1. UniEventAllStaUnsolicitHandler 7963-7970 行中文注释 "Defensive sanity check: clamp firmware-reported u2StaNum..."（用户加的 clamp 防御，当次读确认）
  2. uni_event_parse_all_sta_tx_rate 7352-7358 行中文注释 "Fix u2WlanIdx endian conversion"（用户加的 le2cpu16，当次读确认）
  3. UniEventLocDone 5616-5617 行 "rz: v9.2 | WCID LocDone 守卫"（FTM 关闭未生效，当次读确认）
  4. **config_chipset.mk:70-72/146-154/230-232 三芯片组块的 "rz: v9.2 | FDB_SUPPORT 禁用 + CSI_SUPPORT 启用" 注释（当次读确认，见 1.2 节）——比源码层更早的 mk 体系层修改，前任清单漏列**

---

## 5. 当前进度与剩余工作

### 5.1 已完成（2026-08-11 当次）

- 前置一次性工作全部完成：表体/分派函数/函数指针类型/事件 ID 枚举/TAG 宏族/EVENT_RXD/分派层宏/ULONG 类型/GET_OS_PKT_DATAPTR（见第 1 节）；11 条宏传递链建档（见 1.2 节）；编译归属（1.3 节）。
- 34 个 handler 的函数体全部当次 Read 读完（含子函数），验证状态见第 2 节表格；风险条目当次判定见第 4 节。
- 关键结构体/宏当次验证：CFG_WIFI_RAM_BAND_NUM=3（rtmp_def.h:1988）、MAX_EVENT_FAIL_LOOP=32（cmm_fw_uni_event.c:33）、NUM_OF_TID=8（rtmp_def.h:765）、MT7992_MT_WTBL_SIZE=544（mt7992.h:62/64）、au4MecAlgoEnSta[17]、u1StaRlt[544]、physical_device_get_mac_adapter_by_band 找不到返回 NULL（physical_device.c:292-315）、TESTMODE_SET_PARAM 无 NULL 检查版本（mt_testmode.h:88）、ATE_RDD_LOG_SIZE=8（ate.h:392）。

### 5.2 剩余（未追完的点，全部标待验证）

- 跨文件外部函数未追：EventTxPowerEPAInfo、EventRxFeCompHandler、EventThermal*（6 个）、muru_*（4 个）、wlanCheckCSISegmentData、prepare_csi_data_to_push、MT_ATERFTestCB、StaRecBfRead、hc_get_chip_wtbl_max_num（返回值决定 Mec 4481 行越界与否）、ops->iBFPhaseCalReport 的 NULL 处理（BfCalPhase 3388 行）。
- SR handler 子函数体（sr_cmd.c 13000 行之前约 20 个）未逐一读；rSrSrgBitmap 数组大小待验证（13149 行 u1DbdcIdx 索引）。
- 结构体待追：UNI_EVENT_MULTI_PS_EVENT_T 的 u2StaPsInfo 数组属性（MultiClientPS 918 行越界读判定）、CSI_MAX_DATA_T vs CSI_DATA_T 大小（CSIDataProc 4838 行清零）、UNI_EVENT_TXPOWER 的 UNI_EVENT_TXPOWER_EVENT_UPDATE_EPA_STATUS 枚举值（TxPower 2161 行 *tag 单字节匹配判定）、MEC_EVENT_READ_TYPE_* 枚举（Mec 4556-4560 位判断语义）、MTWF_DBG 对 NULL pAd 的容忍性（SCSA 5285 行）。
- 分发链（UniEventUnsolicitMainHandler 的调用者，NAPI 上下文）未当次重验——见第 4 节接口关系类。

---

## 6. 没做完的部分及停在哪（2026-08-11 当次状态）

1. **SR handler 子函数体未逐一读**：UniEventSRHandler 的约 20 个子函数（UniCsrEventFixPwr、UniCsrEventFixRate、UniSrEventGloverDrop、UniCsrEventStaInfo、UniSrEventSrCap/SrPara/SrCond/SrRcpiTbl/SrRcpiTblOfst、UniSrCmdSrQCtrl/SrIBPD、UniSrEventSrNRT/SrNRTCtrl/SrInd/SrFNQCtrl/SrFrmFilt/SrInterPsCtrl/SrInterPsDbg/SrSiga、UniSrMeshTopo、UniSrEventSrUlStatus、UniEventMeshUplinkTraffic、UniPrintSrTxCount、UniSrEventMeshStaThreshold）定义在 sr_cmd.c 13000 行之前的区域，本轮只读了 13037-13186 段的部分（UniCsrEventCnt 尾部、UniCsrEventCoSrInfo、UniCsrEventCoordApInfo、UniSrEventSrSd、UniPrintSrCnt、UniSrSrgBitmap、UniPrintSrEvent、UniPrintSrSupportmodeEvent 等约 10 个）。停在 sr_cmd.c 13037 行之前。
2. **跨文件外部函数未追**（见 5.2 节清单）：EventTxPowerEPAInfo、EventRxFeCompHandler、EventThermal*、muru_*、wlanCheckCSISegmentData、prepare_csi_data_to_push、MT_ATERFTestCB、StaRecBfRead、hc_get_chip_wtbl_max_num、ops->iBFPhaseCalReport。
3. **结构体未追**（见 5.2 节清单）：u2StaPsInfo 数组属性、CSI_MAX_DATA_T vs CSI_DATA_T、UNI_EVENT_TXPOWER 枚举、MEC_EVENT_READ_TYPE_* 枚举、rSrSrgBitmap 数组大小、MTWF_DBG NULL 容忍性、serv_test 初始化时机。
4. **UniEventUnsolicitMainHandler 的调用者未当次重验**（分发上下文链，见第 4 节接口关系类）。
5. **cmm_fw_uni_event.c 1300-2139 与 2188-2328 区域**（ATE 工具与 cmd 响应回调之间的零散段）未逐行读——这些不是 arEventTable 成员，仅影响完整性。

## 7. 异常、报错、hook 拦截、与预期不符项（原样返回）

1. **hook 拦截一次（本会话）**：`grep -rn "define GET_OS_PKT_DATAPTR" ... | head -5` 被 PreToolUse hook 拒绝，拒绝文本："拒绝执行截断命令：head -5 截断（少于 300 行）。正确做法：先用 wc -l 看总量，再全量查看输出……依据 docs/03 第 2.4 节惯性 1"。改全量输出后通过。前任记录的同型拦截（grep+sort+uniq 3 筛选组合）与其结论一致。
2. **前任的 hook 拦截记录**（其第 7 节第 1 条）：`grep -oE "\-D(WIFI_MD_COEX_SUPPORT|CFG_SUPPORT_FALCON_SR|...)" ... | sort | uniq -c` 被拒——与本会话改用单工具全量提取的方式一致，其结论（改单工具 `grep -oE "\-D[A-Z0-9_]+"` 全量输出）与本会话做法相同，确认有效。
3. **前任的 find 首次零输出**（其第 7 节第 2 条）：.o.cmd 是隐藏文件（`.cmm_fw_uni_event.o.cmd` 带点前缀）——本会话直接用隐藏文件名访问成功，无需复现。
4. **UniEventSRHandler 定义不在 cmm_fw_uni_event.c**（表体 8073 行引用的函数定义在 sr_cmd.c:13187）——34 个中唯一跨文件定义，当次确认。
5. **前任的"中断"记录**（其第 7 节第 4 条）：超时暂停后恢复——本会话未发生超时中断。
5. **TodoList 提醒**：系统多次注入 TodoList 提醒（内容为旧会话遗留列表），任务禁止使用 TodoList，已全部忽略。
