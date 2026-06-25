---
文档类型：技术定论记录（专业术语版）
主题：v8.1 WiFi 内核 panic 根因、b6a73871 补丁评估、固件代际更换实证、git 对象损坏隔离决策、历史修复源码级复查
生成时间：2026-06-25
当前 HEAD：tmp/v8.1-work @ 160e6fc0
设备：TP-Link TL-7DR7230 v2（MT7988D SoC + MT7992 BE7200 WiFi7），Linux 6.6.94，aarch64 小端
方法声明：本记录全部结论由当前助手直接读 HEAD 源码 + 亲手解包桌面固件镜像 + 只读 git 取证取得；
         不引用此前已被弃用的子 agent 报告（agent-101，其产物目录经核实不存在）。
---

# 一、内核 panic 根因（源码层定论，高置信度）

## 1.1 越界指针运算与未定义行为

崩溃发生在 MTK WiFi7 闭源驱动取站点表项的内联函数：

```c
/* package/mtk/drivers/mt_wifi7/src/mt_wifi/common/mgmt/mgmt_entrytb.c:4190-4194 */
INLINE struct _MAC_TABLE_ENTRY *entry_get(struct _RTMP_ADAPTER *mac_ad, UINT16 wcid)
{
    return &mac_ad->MacTab->Content[wcid];
}
```

`Content` 是经 `vmalloc(sizeof(_MAC_TABLE_ENTRY) * PD_GET_HW_WTBL_MAX(device))` 分配的数组对象
（同文件 4225-4226 行），其合法下标区间为 `[0, wtbl_max_entries)`；`wtbl_max_entries` 取自
`chip_cap.wtbl_max_entries`，MT7992 为数百量级。

当 `wcid >= wtbl_max_entries` 时，`&Content[wcid]` 这一步**指针运算本身即构成 C 标准下的未定义行为
（undefined behavior，C11 §6.5.6）**：指针仅允许在所指向数组对象内部及其"尾后一个元素"
（one-past-the-end）范围内做加减并求地址，越界求址即为 UB。

术语精确归类：此处不是"悬空指针（dangling pointer，指向已释放对象）"，也不是"未初始化指针"，
而是**越界指针（out-of-bounds pointer）**——由合法基址加越界偏移计算得到，指向 `Content`
分配对象之外的虚拟地址。

## 1.2 "取后判空"型防御为何无效

`entry_get` 恒返回 `&Content[wcid]` 这一非空地址，**从不返回 NULL**。因此驱动中大量
`if (pEntry)` / `if (!pEntry)` / `IS_VALID_ENTRY(pEntry)`（`rtmp_def.h:2167`，定义为
`((_x)!=NULL && (_x)->EntryType!=ENTRY_NONE)`）/ `IS_ENTRY_NONE(pEntry)` 等"取值后校验"
对越界 `wcid` 完全无效：

- `if (pEntry)` 永远为真；
- `IS_VALID_ENTRY` / `IS_ENTRY_NONE` 自身就要读 `pEntry->EntryType`，即对越界地址解引用，
  在判断成立之前就已触发异常。

唯一有效的拦截是在调用 `entry_get` **之前**做范围比较的前置守卫宏（`rtmp_def.h:722-726`）：

```c
#define WTBL_MAX_NUM(_pAd)        PD_GET_HW_WTBL_MAX(_pAd->physical_dev)
#define IS_WCID_VALID(_pAd,_wcid) ((_wcid) < WTBL_MAX_NUM(_pAd))
#define VALID_UCAST_ENTRY_WCID(_pAd,_wcid) ((_wcid) < GET_MAX_UCAST_NUM(_pAd))
```

## 1.3 解引用越界地址时的硬件层异常（对应日志错误码）

崩溃点为对越界 `pEntry` 的成员解引用（典型为 `pEntry->wdev`）。aarch64 下其过程：

1. `Content` 位于内核 **vmalloc 虚拟地址区**（稀疏映射，分配间存在未建立页表项的空洞）；
   `&Content[wcid]` = `Content 基址 + wcid * sizeof(_MAC_TABLE_ENTRY)`，越界后落入未映射页或邻近无关分配。
2. 对该虚拟地址发起读访问时，**MMU 查页表（page table）**；若该地址无有效页表项（PTE），
   触发 **data abort（数据访问中止）异常**，在 ARMv8/aarch64 上为 EL1 同步异常。
3. 异常信息记录于 **ESR_EL1（Exception Syndrome Register）**。现场日志值 `96000007` 即 ESR_EL1：
   - 高位 `EC = 0b100101 (0x25)`：来自当前异常级的数据访问中止（Data Abort taken without a change in EL）；
   - 低位 `FSC（Fault Status Code）= 0b000111 (0x07)`：**translation fault, level 3（第三级页表翻译错误）**，
     即末级页表项缺失、地址未映射；
   - 故障虚拟地址同步记录于 **FAR_EL1（Fault Address Register）**。
4. 内核态地址的 data abort 无法按需调页修复，进入 die/panic 路径，打印 oops 调用栈，WiFi 驱动线程崩溃。
   日志中 PC 偏移 `+0x4b0` 即崩溃指令在该函数内的偏移。

## 1.4 一句话定论

> 直接原因：驱动以**未经边界校验、且来自闭源固件事件上报的索引 `wcid`**，对 `vmalloc` 分配的
> `Content[]` 数组做**越界指针运算**得到越界虚拟地址，随后解引用读取成员，触发
> **aarch64 第三级页表翻译错误（FSC=0x07）的 data abort**，内核 panic。
> `entry_get` 恒返回非空地址使所有"取后判空"检查失效，无法拦截越界。

# 二、b6a73871 防御补丁评估（高置信度）

## 2.1 来历（用户补充）

`b6a73871`（2026-06-23 14:50 提交）是**其他会话的 AI 给出的修复方案**；因当时计算机意外断电，
**该方案从未编译成功、从未进入任何可用固件镜像，亦从未经任何验证**。当前它仅以源码形式存在于
HEAD 树中。这与"6/22 编译的崩溃镜像不含此补丁"完全吻合（崩溃镜像 commit `a6a0c3d9`，
panic 日志 6/23 08:20，均早于本补丁）。

## 2.2 实际改动范围（git show 核实）

`git show b6a73871 --stat`：仅改 `cmm_fw_uni_event.c`，`+77 -6`，两处 hunk：

1. `@@ -7320`（tx_rate 解析循环开头）：新增 `le2cpu16(...)` 字节序转换后照旧调用 `entry_get`；
2. `@@ -7910`（dispatcher 派发前）：6 个 case 各新增
   `sta_num = le2cpu16(tlv->u2StaNum); if (sta_num > UNI_EVENT_ALL_STA_*_PER_EVENT) clamp;`，
   编译期上限见 `cmm_fw_uni_event.h:3832-3838`（TX_RATE=70 / TX_STAT=120 / ADM=40 / AIR_TIME=40 /
   RETRY=180 / MSDU=180）。

## 2.3 评估结论

补丁只做两件事：(a) 将固件上报的站点计数 `u2StaNum` 钳到编译期容器上限，防止循环越读
`arXxxResult[]` 数组、把陈旧内存当作 `wcid`；(b) 给 tx_rate 补字节序。

**它未对从数组读出的 `u2WlanIdx`/`wcid` 本身施加任何 `IS_WCID_VALID`/`VALID_UCAST_ENTRY_WCID`
范围校验。** 因此：即便 `StaNum` 被钳住，只要固件在合法计数范围内上报一个 `0–65535` 内、但
`>= wtbl_max_entries` 的 `wlan_idx`，`entry_get` 仍返回越界指针、解引用仍 panic。
补丁缩小了触发概率（截断了"脏内存当 StaNum"一条路径），但**根因（`entry_get` 无界 + 解析分支不校验
`wlan_idx`）原封未动**，且仅覆盖 all_sta dispatcher 一处。

# 三、崩溃面复查（本轮新发现，已亲手抽验）

## 3.1 已知的 all_sta 6 个解析分支（仍未覆盖）

`UniEventAllStaUnsolicitHandler`（`cmm_fw_uni_event.c:7901`）分发至 6 个
`uni_event_parse_all_sta_*` 子函数，逐站点取固件上报 `u2WlanIdx` 直喂 `entry_get`，
随后以无效的"取后判空"解引用 `pEntry->wdev`：

| 子函数 | entry_get 行 | wcid 来源 | wlan_idx 范围校验 |
|---|---|---|---|
| tx_rate | 7332 | arTxRateResult[Idx].u2WlanIdx | 无 |
| tx_stat | 7463 | prTxStatResult->u2WlanIdx | 无 |
| txrx_adm_stat | 7524 | arTxRxAdmStatResult[Idx].u2WlanIdx | 无 |
| txrx_air_time | 7633 | arTxRxAirTimeResult[Idx].u2WlanIdx | 无 |
| trx_msdu_count | 7687 | arTRxMsduCountResult[Idx].u2WlanIdx | 无 |
| data_tx_retry_count | 7871 | arDataTxRetryCountResult[Idx].u2WlanIdx | 无 |

## 3.2 all_sta 之外、同一文件内同样未覆盖的固件事件 handler（新发现）

| 行 | 函数/事件 | wcid 来源 | 解引用点 | 已抽验 |
|---|---|---|---|---|
| 96 | StaRec cmd-result handler | StaRecCfg->u2WlanIdx | pEntry->sta_rec_valid（127/131） | 是（已读源码确认）|
| 2641 | RRO BA session del-check-done | prUniEventRRODelChk->u2MldId | IS_VALID_ENTRY(pEntry)（2643，无效守卫）| — |
| 2822 | uni_event_mlr_fsm_update | prUniEventMlrFsmUpdate->u2WlanIdx | pEntry->Sst（2823）| — |
| 3690 | UniEventGBand256QamProbeResult | WCID_GET_H_L(...) | IS_ENTRY_NONE(pEntry)（3692，无效守卫）| — |
| 3839 | RU RA info dump handler | CmdRuRaInfo->u2WlanIdx | pEntry->MaxHTPhyMode...（3840）| — |
| 5591 | UniEventLocDone（FTM） | 形参 wcid（调用方传入）| if(!pEntry) 无效守卫，解引用 5598 | — |

第 96 行 StaRec 路径已亲手读源码确认：`hw_wcid = StaRecCfg->u2WlanIdx`（固件 HW view）→
`pEntry = entry_get(pAd, hw_wcid)` → 在 `SW_CONNECT_SUPPORT` 的条件分支之外，
`pEntry->sta_rec_valid` 被直接解引用，越界即 panic。

## 3.3 次级嫌疑（待进一步确认调用链）

`common/dabs_qos.c:1463`（FastPath 事件 `_UNI_EVENT_FAST_PATH_PROCESS_T` 处理路径）疑似
固件直供 `u2WlanId` 喂 `entry_get` 无校验；`common/capi.c:346`（CAPI/测试命令 `u4wcid`）亦无范围校验。

## 3.4 对照：项目内已有正确写法

同文件多处固件 handler 在 `entry_get` 前已用 `VALID_UCAST_ENTRY_WCID` 前置校验
（行 308/311、840/841、914/915、2372/2373、2557/2563、4644/4647、7185/7188 等），
证明"调用前范围校验"是本项目既有的正确范式；mt7992.c:12040 的直接下标 `Content[]` 亦有
`VALID_UCAST_ENTRY_WCID` 前置（12039）。

# 四、固件代际更换实证（二进制级，高置信度）

从桌面两镜像各切出 squashfs（`grep -aboF hsqs` 定位偏移 + dd + unsquashfs 4.6.1），
解出 rootfs 内 `/lib/firmware/WIFI_RAM_CODE_MT7992_1_1.bin` 比对：

| 来源 | 大小(B) | md5 | 构建标识(strings) | 代际 |
|---|---|---|---|---|
| v5.2 镜像(6/8 稳定) | 1650912 | 76f3dd7d3db5628ef5b6c5c5ea142346 | t-neptune-trunk-MT7992_MT7988_LOGAN-20240805131056 | 2024 trunk |
| v8.1 镜像(6/22 崩溃) | 1745440 | dad605de8b34d68336fea9688f3f80aa | t-neptune-mp-mt7992-...REBB_BE7200-20260310125322 | 2026 mp-6.0 |
| 仓库 files/BE7200-20260310 | 1745440 | dad605de8b34d68336fea9688f3f80aa | 同 v8.1 | 2026 mp-6.0 |
| 仓库内置 rebb 20240805 | 1710304 | da1193d1b4d5665ec9bd0e12b3e317a9 | trunk-...20240805131056 | 2024 trunk(另一构建) |

定论：
1. v8.1 实装固件 md5 与仓库 `files/BE7200-20260310` 逐字节相同 → v8.1 确实启用 2026 mp-6.0 代外部固件；
2. v5.2 实装固件为 2024 trunk 代，与 v8.1 不同代；
3. "v5.2→v8.1 未换固件"被二进制证据推翻：**固件代际由 2024-trunk 更换为 2026-mp-6.0。**

# 五、驱动事件 ABI 与固件代际时间断层（中-高置信度）

- 事件结构体定义文件 `cmm_fw_uni_event.h`（含 all_sta 区 3824-3951）最后改动为
  `1e976b57`（2025-08-26），此后未再更新；
- 解析文件 `cmm_fw_uni_event.c` 此后仅 `b6a73871`（2026-06-23 防御补丁，且未编译），无 ABI 结构性更新；
- 2026 mp-6.0 固件 2026-03-10 构建、2026-04-24 引入仓库（`232004e1`）。
- 判断：驱动事件 ABI 冻结于 2025-08，固件已进至 2026 6.0 代，存在时间断层；结合 `entry_get` 无界，
  6.0 代固件上报驱动未预期的 `wlan_idx` 即触发越界 panic，与"v5.2 用 2024 trunk 固件稳定 8 天"形成对照。

# 六、git 对象损坏与隔离决策（判断三，用户已认可）

## 6.1 损坏现状（git fsck / rev-list 取证）

`git fsck --full` 报告 5 个缺失对象，分属两类断裂：

| 缺失对象 | 类型 | 引用来源 | 上次是否已建替身 |
|---|---|---|---|
| 7506f71c | commit | f375f46f | 是（refs/replace/f375f46f → 2bee437b）|
| 1190f8ed | commit | 1bbe6f8b | 是（refs/replace/1bbe6f8b → 42a33346）|
| ea2a72fc | tree | tree e3d201a2（commit 734a2f6c）| 是（refs/replace/734a2f6c → 63139f41）|
| 2d731545 | commit | 734a2f6c | 是（同上）|
| 38a50887 | blob | tree a6c7635f | 否（上次遗漏，本轮处理）|

关键事实：
1. 缺失 blob `38a50887` 即文件 `tmp/ai-sessions/CONTEXT-20260623-26.md`——一份 AI 会话过程记录，
   已于 commit `f039de6b` 从 HEAD 工作树删除（并打 tag `wip/pre-drop-broken-context-20260623-26`），
   原始内容在 git 损坏中永久丢失、无法原样恢复。
2. **损坏仅污染 `tmp/v8.1-work`（当前工作分支）**；逐 ref 测试 `main` 与全部 `archive/*` 的
   `git rev-list --objects` 均通过（干净）。

## 6.2 上次修复机制与其局限

上次修复采用 `git replace`（替身对象），为 3 个损坏 commit 各建健康替身。其性质：
- `git replace` 在**对象读取层**生效，故 `git log` / `diff` / `checkout` / `archive` / `cat-file`
  会自动以替身替换被损坏 commit，日常操作正常；
- 但 `git fsck` **默认不认替身**（检视原始对象库），故 fsck 始终报这 5 个缺失对象——这是替身隔离的常态，
  不代表未修复；
- 对缺失 **blob** 而言，`git rev-list --objects`（全量对象枚举）按树条目记录的**原始哈希**校验存在性，
  **不走替身**，故替身无法令全量枚举通过。本轮已对 `38a50887` 补建 blob 替身
  （`git update-ref refs/replace/38a50887 → 占位 blob 371a3583`），使 `cat-file -p`
  能读到占位说明（优于报错），但 `rev-list --objects` 仍报缺失——属预期。

## 6.3 决策（判断三）：隔离到位 + 关闭自动 gc，不改写历史

- 彻底消除全量枚举报错的唯一途径是改写历史（重写引用缺失 blob 的提交），将改变 `tmp/v8.1-work`
  全部 89 个提交的哈希并使 `wip/*` 快照 tag 悬空；按本仓分支模型（`main` 须干净线性、
  `tmp/vX.Y-work` 为允许凌乱的 AI 工作区、分支从不推送上游），为一个临时工作分支付此代价无收益，故不采用。
- 唯一真实风险是 `git gc`/`repack` 触碰缺失对象而报错。已执行 `git config gc.auto 0`（可逆：
  `git config --unset gc.auto`）将其掐断。
- 已验证日常关键操作全部正常：`log -p` 读历史损坏文件、工作树状态、`archive HEAD`、`diff main..HEAD`、
  `main` 全量枚举均 OK；文件级 tar 备份不调用 git 内部命令，不受影响。
- 本轮新增可恢复快照 tag：`wip/pre-git-blob-isolate-20260625-234530`（指向 160e6fc0）。

# 七、历史修复源码级复查（本轮亲自完成）

针对 ECR_REVIEW_20260620 指出"0621V2 重建中丢失、v8.1 手工恢复"的项，及连续传承项，
逐一在 HEAD 源码核实：

| 修复项 | HEAD 位置 | 复查结论 |
|---|---|---|
| MT7992 SKU 硬编码 BE7200 | mt7992.c:816 `mt7992_get_sku_decision()` | ✅ 有效：无条件返回 BE7200_MT7975_MT7979，被 7 处调用（932/1045/1369/3859/13080/13499），下游 switch 正确处理，无残留 strap 决定路径 |
| warp_woctrl reset 日志级别 | warp_woctrl.c:237 | ✅ 正确：reset control 获取失败（常见 -517）行保留 WARP_DBG_INF（与 v5.2 意图一致），例行 wait/assert 日志降 WARP_DBG_OFF；为合理细化非倒退，注释完整记录 v5.2→0621V2 回退→v8.1 恢复 |
| wifi_e2p.init e2p 提取/MAC patch | wifi_e2p.init:71/78/91-92 | ❌ 见 §7.1：head -c 提取部分有效；MAC patch 既编码错误（ASCII 而非二进制）又不在本设备驱动实际采用的 MAC 路径上，属无效死代码，从未解决"读不出 MAC"，应撤销 |
| HNAT g_ppdev/ppd_dev NULL 守卫 | hnat_nf_hook.c:398/402 | ✅ 存在：`if (g_ppdev && ppd_dev)` 守卫后再 pr_info，否则打印 NULL 提示；连续传承（v8.0/main/v8.1 blob 同为 dd375879）|
| thermal cooling-maps cpu3 引用 | mt7988d-tplink-tl-7dr-common.dtsi:31/89 | ✅ 存在：删除 cpu@3 并以 &cpu_thermal 覆盖 cooling-maps |

## 7.1 e2p MAC patch 为无效死代码（高置信度，固件实装脚本比对 + shell 实测 + 用户实机反馈）

用户实机反馈：v8.1 仍读不出 MAC 地址，故 wifi_e2p 系列"修复"运行时并未解决问题。
本轮以 `tmp/ai-sessions/fw-verify-20260625/` 中解包的 v8.1 与 v5.2 真实 rootfs 脚本比对 + shell 实测定论：

**缺陷一：MAC 以 ASCII 文本而非二进制写入 e2p（编码错误）。**
三处脚本（preinit/85_wifi_e2p:106-107、hotplug/10-mt7992-e2p:76-77、init.d/wifi_e2p:91-92）均用：
```sh
local mac_hex=$(echo "$real_mac" | sed 's/://g')        # 例 "aabbccddeeff"，12 个 ASCII 字符
printf "$mac_hex" | dd of="$FW" bs=1 seek=4 count=6 conv=notrunc   # 仅取前 6 个 ASCII 字节
```
shell 实测：`printf "aabbccddeeff" | dd bs=1 count=6` 写入字节序列 `61 61 62 62 63 63`（ASCII 文本 "aabbcc"），
而非真实 MAC 二进制 `aa bb cc dd ee ff`。缺 `\x` 转义。正确写法应为
`printf "$(echo "$real_mac" | sed 's/://g; s/\(..\)/\\x\1/g')" | dd ...`。
后果：e2p offset 0x04（band0）/0x0a（band1）及 fallback bin 的 MAC 字段被写成 ASCII 乱码。

**缺陷二（决定性，已据用户实机反馈修正）：该 e2p offset 0x04 patch 在本设备 TL-7DR7230 v2 上根本不是有效的 MAC 来源路径。**
- 用户反馈：v5.2 同样读不出 MAC，是用户**手动强制改写真实 MAC** 才得以使用——故并非"v5.2 正常、v8.1 损坏"的时机差异（此前"时机激活"假设被推翻）。
- 源码核查佐证：`02_network` 的 `mediatek_setup_macs()` 中向 b0.dat/b1.dat 写 `MacAddress_Default=` 的逻辑
  **仅匹配 `tplink,tl-7dr7299-v1`，未覆盖 `tl-7dr7230-v2`**（filogic_a73/base-files/etc/board.d/02_network:197-206）；
  DTS 以 nvmem `macaddr_factory_1e001c` 向内核接口与 wifi 节点提供 mac-address，但 MTK 闭源驱动是否采信该 mac-address 未经证实。
- 结论：对 7230-v2，e2p offset 0x04 patch（三脚本）既编码错误（ASCII）又不在驱动实际采用的 MAC 路径上，
  属**无效死代码**；本设备 WiFi MAC 的自动获取链从未真正打通，用户以强制改写真实 MAC 绕过。

**判断（修正）**：此 e2p MAC fixup 不解决任何问题（用户实机为据）。按用户决定，应在 v9 **撤销该 fixup**
（v7→v8.1 同源逻辑一并撤），仅保留 e2p 提取（head -c）部分（驱动仍需 /lib/firmware/e2p）。
撤销前提已确认：用户的真实 MAC 是**直接在 LuCI 界面填写的运行时无线配置**（存于 /etc/config/wireless 或 mtwifi-cfg dat），
不在固件源码树内、与三脚本无任何依赖关系。故移除 e2p MAC fixup **不会影响**用户在用 MAC，撤销安全。本设备家用、非生产。

**连带提醒**：本节同时修正了本记录第七节最初对 wifi_e2p.init 的"✅ 对齐"判断——源码存在性不等于运行有效；
对 SKU 硬编码、warp 日志、HNAT、thermal 等其它历史项，本轮仅验证了源码存在性与逻辑正确性，
其运行时效果（尤其 SKU 强制 BE7200 是否匹配实际贴片、HNAT 稳定性）同样须以实机为准。

未能由源码定论、须实机验证的 v8.1 期 UI/驱动改动（非本次崩溃根因）：
BSS Color 硬写有效值、enc2dat 加密映射、mtwifi-cfg 健壮性（sleep→nanosleep、defer 加 timeout）——
均为"仅文本检查、未运行验证"，须刷机实测。

# 八、置信度与边界

- 高置信度：panic 机制（源码已证）、b6a73871 覆盖不足、固件被更换（二进制 md5 实证）、
  历史 5 项修复在 HEAD 的存在性与正确性（已亲自读源码）。
- 中-高置信度：驱动 ABI 与固件代际断层（git 时间线 + 结构未改）。
- 未做（成本/授权）：实机刷机验证；单独编译 mt_wifi.ko 反汇编核对 +0x4b0 精确指令；
  3.2 节除 StaRec 外 4 个 handler 与 3.3 节次级嫌疑的逐行抽验（建议纳入方案 B 二次复核范围）。
- 本阶段除 git 隔离（替身 + gc.auto=0 + 快照 tag）外，未改任何源码与受保护配置。

# 九、v9 / v9-debug 待办清单（截至 2026-06-25，待用户逐项确认/授权）

## 9.0 版本划分（用户已定）
- v9 正式版 = 方案 A（回退 2024-trunk 代固件，恢复 v5.2/v5.3 稳定组合）。
- v9-debug = 方案 B（wlan_idx 边界校验，根治 panic）+ 方案 C（换 2025 BE5040-20251225 诊断固件对照）。
- 基线修复（两版共用）：**撤销无效的 e2p MAC fixup**（§7.1，本设备从未用此路径取 MAC），独立于固件代际。

## 9.1 基线修复（建议两版共用）
1. **撤销 e2p MAC fixup**（用户决定：解决不了问题就撤，v7→v8.1 同源逻辑一并撤）：
   移除三脚本（85_wifi_e2p、10-mt7992-e2p、wifi_e2p.init）中 patch e2p offset 0x04/0x0a 及 fallback bin 的
   MAC 写入块；**保留 e2p 提取（head -c）部分**（驱动仍需 /lib/firmware/e2p）。
   前置已确认：用户真实 MAC 系 LuCI 界面运行时填写（/etc/config/wireless 或 mtwifi-cfg dat），不在源码树、与三脚本无依赖，故撤销安全。本设备家用、非生产。

## 9.2 v9 正式版（方案 A，受保护文件，已授权改 .config/configs/*.config）
1. 改 `.config` + `configs/tl-7dr7230-v2.config`：注释/置空外部固件开关（CONFIG_MTK_HWIFI_FW_PATH_BE7200 等），
   令 Makefile 回退内置固件。改前打 `wip/pre-*` 快照。
2. 验证 Makefile 在外部固件路径为空时确实回退内置 trunk 固件（读 mt_wifi7 / mt_hwifi 的 Makefile 逻辑）。
3. 评估内置 2024-trunk 固件与当前 2025-08 冻结的驱动 ABI 的兼容性（v5.2 用同代固件稳定 8 天，风险低，但须确认仓库内置 trunk 构建与 v5.2 实装是同代）。
4. 编译验证（注意：b6a73871 因断电从未编译成功，v9 须完整重编译）。
5. 刷机实机验证：关联稳定性、MAC、PCIe link up、HNAT。

## 9.3 v9-debug（方案 B + C）
1. 方案 B 层级待用户定（已决定先出研究报告再决定）：
   - 选项一：entry_get 内部加边界校验（一处根治 11+ 入口）；
   - 选项二：仅 11 个固件事件调用点逐点加 IS_WCID_VALID；
   - 选项三：两者结合。
   研究报告须含：二次精读 entry_get/调用点/宏、上游兼容性评估、对"取后判空"调用方的影响面、
   §3.2 余下 4 个 handler（2641/2822/3690/3839）+ §3.3 次级嫌疑（dabs_qos.c:1463、capi.c:346）的逐行抽验。
2. 方案 C：换 2025 中间代 BE5040-20251225 诊断固件（不同 SKU，仅诊断、非生产），受保护配置，需授权 + 快照。

## 9.4 通用收尾
1. git 对象损坏：已隔离（替身 + gc.auto=0 + 快照 wip/pre-git-blob-isolate-20260625-234530），不改写历史。
2. 仓库备份：带"git 修复基线"描述名重新备份到外置盘（本轮执行）。
3. 重新审视其它历史"✅"修复的运行时有效性（SKU 强制 BE7200 是否匹配贴片、HNAT 稳定性等），以实机为准。
4. 所有方案最终须刷机验证，避免重蹈 v7.x"只编译不刷机"。
