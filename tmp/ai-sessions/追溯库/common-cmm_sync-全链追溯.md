# cmm_sync.c 全链追溯

> 追溯范围：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/cmm_sync.c`（共 1755 行）
> 阅读规则：`tmp/追溯模板.md`
> 追溯日期：2026-07-11

---

## 中间报告 ①（第 1~300 行）

### 覆盖范围

| 行号范围 | 函数/区域 | 状态 |
|---|---|---|
| 1~31 | 文件头、版权声明、include、全局变量 | 已读 |
| 33~38 | extern 声明：Country_Region_ChDesc/GroupNum（2G/5G/6G） | 已读 |
| 40~160 | `BuildChannelListFor2G()` | 已读 |
| 163~360 | `BuildChannelListFor5G()` | 已读至行 300 |

---

### 调用链 ①-01：BuildChannelListFor2G（L52~160）

**入口**：`cmm_sync.c:52` — `static UCHAR BuildChannelListFor2G(RTMP_ADAPTER *pAd, CHANNEL_CTRL *pChCtrl, USHORT PhyMode)`

**概要**：根据 CountryRegion 和 RF IC 类型构建 2.4G 信道列表，用于 site survey。

**关键变量**：
- `L54`：`ChIdx`, `ChIdx_TxPwr`, `num = 0` — 循环计数器与信道数量
- `L55`：`pChDesc = NULL` — 信道描述指针
- `L56`：`bRegionFound = FALSE` — 区域匹配标记
- `L57~58`：`pChannelList`, `pChannelListFlag` — 信道列表缓冲区指针

**主流程**：
1. `L61~70`：遍历 `Country_Region_ChDesc_2GHZ[]`，匹配 `pAd->CommonCfg.CountryRegion & 0x7f` 与 `RegionIndex`。若匹配，取 `pChDesc`、`num = TotalChNum(pChDesc)`、设置 `pAd->CommonCfg.pChDesc2G`，标记 `bRegionFound = TRUE` 并 break。
2. `L72~76`：若未匹配到区域，日志报错，goto done。
3. `L78~150`：若 `num > 0`：
   - `L80`：`os_alloc_mem(NULL, &pChannelList, num * sizeof(UCHAR))` — 分配信道列表
   - `L82~86`：分配失败 → goto done
   - `L88`：`os_alloc_mem(NULL, &pChannelListFlag, num * sizeof(UCHAR))` — 分配标志列表
   - `L90~95`：分配失败 → `os_free_mem(pChannelList)` → goto done
   - `L98~104`：**FreqList 检查** — 遍历 `num` 个信道，若 `ChannelValidForFreqList(pAd, GetChannel_2GHZ(...))` 为真，记录到 `pChannelList[]` / `pChannelListFlag[]`
   - `L106`：`num = ch_valid_idx`
   - `L108~144`：再次遍历 `num` 个信道：
     - `L109~112`：内层遍历 `TxPower[]`，匹配后调用 `hc_set_ChCtrl(pChCtrl, pAd, ChIdx, ChIdx_TxPwr)`
     - `L113~127`：**#ifdef CONFIG_AP_SUPPORT** — 若信道为 14，仅日本且 PhyMode 为 B only 时保留，否则 `num--` 并 break
     - `L128`：设置 `pChCtrl->ChList[ChIdx].Channel`
     - `L129~132`：CountryCode 为 "CN" 时 `MaxTxPwr = pAd->MaxTxPwr`，否则 `= 20`
     - `L133`：设置 `Flags`
     - `L135~143`：**#ifdef RT_CFG80211_SUPPORT** — 调用 `CFG80211OS_ChanInfoInit()`
   - `L146`：`pChCtrl->ChListNum = num`
   - `L148~149`：`os_free_mem(pChannelList)` / `os_free_mem(pChannelListFlag)`
4. `L152~157`：**#ifdef RT_CFG80211_SUPPORT** — 调用 `CFG80211OS_UpdateRegRuleByRegionIdx()`，返回值非 0 时日志报错
5. `L158~159`：`done:` 返回 `num`

**返回值处理**：
- 无外部调用者检查（函数为 static，调用者不在本文件内，后续追溯）
- 返回 0 表示未找到信道或出错

**异常路径**：
- `L72~76`：区域未匹配 → 直接 goto done，返回 0
- `L82~86`：pChannelList 分配失败 → goto done，返回 0
- `L90~95`：pChannelListFlag 分配失败 → 释放 pChannelList → goto done，返回 0
- `L137~142`：CFG80211OS_ChanInfoInit 返回值未检查（在 CFG80211OS 宏内，不追）
- `L154~155`：CFG80211OS_UpdateRegRuleByRegionIdx 返回值未检查（仅日志，不阻断）

**条件编译**：
- `L113`：`#ifdef CONFIG_AP_SUPPORT` — 当前不判断值，全分支已读（`#else` 不存在，所以非 AP 时跳过 ch14 检查）
- `L135`：`#ifdef RT_CFG80211_SUPPORT` — 仅标记，当前状态未知
- `L152`：`#ifdef RT_CFG80211_SUPPORT` — 同上

**锁**：无

**内存**：
- `L80~86`：`os_alloc_mem` — 若 pChannelList 分配失败直接 goto done（无泄漏风险）
- `L88~95`：`os_alloc_mem` — 若 pChannelListFlag 分配失败，先释放 pChannelList 再 goto done
- `L148~149`：正常路径释放两者

---

### 调用链 ①-02：BuildChannelListFor5G（L163~360，已读至 L300）

**入口**：`cmm_sync.c:163` — `static UCHAR BuildChannelListFor5G(RTMP_ADAPTER *pAd, CHANNEL_CTRL *pChCtrl, USHORT PhyMode)`

**概要**：构建 5G 信道列表，逻辑与 2G 类似但更复杂（DFS、Radar、FCC 规则）。

**关键变量**：
- `L165`：`ChIdx, ChIdx2, num = 0, Radarnum = 0`
- `L166~169`：与 2G 相同结构
- `L193`：`RadarCh[16]` — 静态 Radar 信道列表
- `L198`：**#ifdef MT_BAND4_DFS_SUPPORT** `B4RadarCh[21]` — Band4 DFS 信道列表

**主流程（已读部分）**：
1. `L173~182`：遍历 `Country_Region_ChDesc_5GHZ[]`，匹配区域索引
2. `L184~189`：未匹配 → goto done
3. `L191~300+`：若 `num > 0`：
   - `L193~204`：定义 Radar 信道列表，**#ifdef MT_BAND4_DFS_SUPPORT** 分支处理
   - `L205~211`：分配 `pChannelList`，失败 goto done
   - `L213~220`：分配 `pChannelListFlag`，失败释放前者再 goto done
   - `L222~225`：第一轮遍历，用 `GetChannel_5GHZ` / `GetChannelFlag` 填充数组
   - `L226~298`：**#ifdef CONFIG_AP_SUPPORT** — 按 IEEE80211H / FCC / DFSIndoor 条件筛选信道：
     - `L229`：`bIEEE80211H == 0 || (bIEEE80211H == 1 && RDDurRegion != FCC)` → 使用 `MTChGrpValid` / `MTChGrpChannelChk` 筛选
     - `L248~261`：`bIEEE80211H == 1 && FCC && DFSIndoor == 1` → 同上筛选
     - `L262~277`：`bIEEE80211H == 1 && FCC && DFSIndoor == 0` → 排除 DFS 信道（100~140），再用 MTChGrp 筛选
     - `L278~282`：否则按 MTChGrp 筛选
   - `L285`：`num = q`
   - `L289~298`：若 `num == 0` 且 MTChGrp 有效，用 `ChGrpABandChList` 回退填充

**条件编译（已读部分）**：
- `L194`：`#ifdef CONFIG_AP_SUPPORT` — 已读 `#endif` at L300
- `L197`：`#ifdef MT_BAND4_DFS_SUPPORT` — Band4 DFS 扩展信道列表，嵌套在 CONFIG_AP_SUPPORT 内

**锁**：无

**内存**：
- `L205~211`：分配 pChannelList，失败 goto done
- `L213~220`：分配 pChannelListFlag，失败双释放

---

## 中间报告 ②（第 301~600 行）

### 覆盖范围

| 行号范围 | 函数/区域 | 状态 |
|---|---|---|
| 301~360 | `BuildChannelListFor5G()` 后半段 | 已读 |
| 362~458 | `build_ch_list_for_6G()` | 已读 |
| 461~503 | `Set_Diff_Bw()` (STA 模式) | 已读 |
| 505~562 | `channel_related_info_backup()` | 已读 |
| 564~629 | `channel_related_info_restore()` 前半段 | 已读至行 600 |

---

### 调用链 ②-01：BuildChannelListFor5G 后半段（L301~360）

**L301~310**：FreqList 检查，与 2G 版本相同模式：遍历 num，`ChannelValidForFreqList` 筛选后重排。

**L312~345**：写入 `pChCtrl->ChList[]`：
- `L313~319`：内层遍历 `TxPower[]`，匹配则 `hc_set_ChCtrl()`，设置 Channel / Flags。**注意**：`hc_set_ChCtrl` 和外层设置挤在同一内层循环中——每找到一个 TxPower 匹配项就重设 Channel 和 Flags，效率上可疑但无功能性错误。
- `L321~330`：DFS 标记 — 遍历 RadarCh/B4RadarCh，匹配则 `pChCtrl->ChList[ChIdx].DfsReq = TRUE`
- `L331~334`：MaxTxPwr 按 CountryCode 设置（CN → MaxTxPwr，其他 → 20）
- `L336~344`：**#ifdef RT_CFG80211_SUPPORT** — CFG80211OS_ChanInfoInit

**L347~349**：`ChListNum = num`，释放内存。

**L352~357**：**#ifdef RT_CFG80211_SUPPORT** — `CFG80211OS_UpdateRegRuleByRegionIdx`，返回值未检查（仅日志）。

**L358~360**：`done: return num`。

**注意**：与 2G 版本相比，5G 版本在 `L152~157` 调用 `CFG80211OS_UpdateRegRuleByRegionIdx` 时传参不同——5G 版第二个参数为 `NULL`，第三个为 `pChDesc`；2G 版第二个为 `pChDesc`，第三个为 `NULL`。这是合理的，因为 reg rule 更新目标频段不同。

---

### 调用链 ②-02：build_ch_list_for_6G（L362~458）

**入口**：`cmm_sync.c:362` — `static UCHAR build_ch_list_for_6G(RTMP_ADAPTER *pAd, CHANNEL_CTRL *pChCtrl, UCHAR PhyMode)`

**概要**：构建 6G 信道列表。与 2G/5G 版本的核心差异：
- `L369`：`ch_valid_idx = 0` 在函数顶部而非 `if (num > 0)` 内部
- **无 CONFIG_AP_SUPPORT 分支**（无 ch14 / Radar / FCC 逻辑）
- **有 CONFIG_6G_SUPPORT 的 PSC 信道标记**

**主流程**：
1. `L373~382`：匹配区域（与 2G/5G 相同模式，但支持 6G 频段规则）
2. `L384~385`：日志输出 `ch_num`
3. `L387~392`：未匹配 → goto done
4. `L394~399`：若 `ch_num == 0` → goto done（**与 2G/5G 不同**，2G/5G 没有这个检查）
5. `L401~416`：分配内存（与 2G/5G 相同模式）
6. `L419~432`：FreqList 检查（与 2G/5G 相同）
7. `L436~443`：写入 `pChCtrl->ChList[]`：
   - `L439~442`：**#ifdef CONFIG_6G_SUPPORT** — `PSC_Ch_Check()` 标记 PSC 信道
8. `L445~447`：`ChListNum = ch_num`，释放内存
9. `L449~454`：**#ifdef RT_CFG80211_SUPPORT** — UpdateRegRuleByRegionIdx

**条件编译**：
- `L439`：`#ifdef CONFIG_6G_SUPPORT` — PSC 信道标记
- `L449`：`#ifdef RT_CFG80211_SUPPORT`

**返回值处理**：返回 `ch_num`（0 表示空或出错）

---

### 调用链 ②-03：Set_Diff_Bw（L461~503）

**入口**：`cmm_sync.c:462` — `static bool Set_Diff_Bw(RTMP_ADAPTER *pAd, UINT16 wcid, UCHAR bw, UCHAR ext_ch)`

**条件**：`#if defined(CONFIG_STA_SUPPORT)`...`#endif`（L461~503）

**概要**：更新 STA 模式下某条链路的带宽设置，配合 FW 速率自适应卸载。

**主流程**：
1. `L468`：`entry_get(pAd, wcid)` 获取 `pEntry`
2. `L469`：`pEntry->wdev`
3. `L471~472`：若 `!wdev` → return FALSE
4. `L474`：`wlan_operate_get_ht_bw(wdev)` 获取当前 op_ht_bw
5. `L475`：`wlan_operate_get_ext_cha(wdev)` 获取当前 op_ext_ch
6. `L476`：`hc_get_chip_cap(pAd->hdev_ctrl)` 获取 chip cap
7. `L478~499`：若 `op_ht_bw != bw`：
   - `L479`：`wlan_operate_set_ht_bw(wdev, bw, ext_ch)` — 更新操作带宽
   - `L480`：`pEntry->HTPhyMode.field.BW = bw` — 更新 phymode
   - `L481~498`：**#ifdef RACTRL_FW_OFFLOAD_SUPPORT** — 若 `cap->fgRateAdaptFWOffload == TRUE`：
     - `L484`：初始化 `CMD_STAREC_AUTO_RATE_UPDATE_T` 结构体
     - `L487~491`：根据 bw 为 HT_BW_40 或其它，设置 `rRaParam.u4Field`
     - `L492`：`RAParamUpdate(pAd, pEntry, &rRaParam)` — 通知 FW 更新速率参数
8. `L501`：return TRUE

**关键变量**：
- `L464`：`PMAC_TABLE_ENTRY pEntry`
- `L465`：`struct wifi_dev *wdev`
- `L467`：`struct _RTMP_CHIP_CAP *cap`

**返回值处理**：
- 调用者未知（函数为 static，受 CONFIG_STA_SUPPORT 保护）
- FALSE：wdev 为空
- TRUE：成功

**异常路径**：
- `L471~472`：wdev 为空 → 直接 return FALSE（静默，无日志）

**条件编译**：
- `L461`：`#if defined(CONFIG_STA_SUPPORT)` — 整函数包裹
- `L481`：`#ifdef RACTRL_FW_OFFLOAD_SUPPORT`

---

### 调用链 ②-04：channel_related_info_backup（L505~562）

**入口**：`cmm_sync.c:505` — `static VOID channel_related_info_backup(RTMP_ADAPTER *pAd, _CH_PRIO_INFO *pChPrio, unsigned char *MaxChPrioBackup, unsigned char *powner)`

**概要**：备份信道优先级信息（信道数、列表、优先级、owner）。加锁后读，支持 DFS NOP 列表备份。

**主流程**：
1. `L511`：`hc_get_channel_ctrl(pAd->hdev_ctrl)` 获取 `pChCtrl`
2. `L514~518`：pChCtrl 为空 → error 日志并 return
3. `L520~525`：`ChListNum > MAX_NUM_OF_CHANNELS` → error 日志并 return
4. `L527~531`：`ChListNum == 0` → warn 日志并 return（不备份）
5. `L535`：**NdisAcquireSpinLock(&pChCtrl->ChPrioOpLock)** — 获取锁
6. `L537~550`：备份数据（ch_num、owner、MaxChPrio、ch_list[].channel/priority）
7. `L553`：**NdisReleaseSpinLock(&pChCtrl->ChPrioOpLock)** — 释放锁
8. `L555~558`：**#ifdef MT_DFS_SUPPORT** — `Nop_List_Backup(pAd)` 备份 NOP 列表

**锁**：
- `L535` 获取 `pChCtrl->ChPrioOpLock`
- `L553` 释放
- 获取和释放之间无异常路径（无 goto/return 泄漏锁）

---

### 调用链 ②-05：channel_related_info_restore 前半段（L564~600+）

**入口**：`cmm_sync.c:564` — `static VOID channel_related_info_restore(RTMP_ADAPTER *pAd, _CH_PRIO_INFO *pChPrio, UCHAR MaxChPrioBackup, UCHAR owner)`

**概要**：恢复之前备份的信道优先级信息。与 backup 对称。

**主流程（已读部分）**：
1. `L570`：获取 pChCtrl
2. `L574~578`：pChCtrl 为空 → return
3. `L580~585`：ChListNum 超限 → return
4. `L587~594`：ChListNum == 0 → 日志，调用 `LoadCfgChprio(pChCtrl)` 从配置加载，若失败则日志
5. `L596~629`（部分已读）：若当前 ChListNum != 备份的 ch_num → 日志，调用 `LoadCfgChprio`

**注意**：`LoadCfgChprio` 返回值未严格检查——仅日志，不阻断流程。

---

## 待继续
- 第 601~900 行（`channel_related_info_restore` 后半段及后续函数）
- 第 901~1200 行
- 第 1201~1500 行
- 第 1501~1755 行（直至文件末尾或自然函数边界）
