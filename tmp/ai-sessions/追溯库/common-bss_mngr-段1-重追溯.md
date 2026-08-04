# BSS Manager 段1 全链追溯报告

**文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/bss_mngr/bss_mngr.c`  
**段1范围**: 第1行 ~ 第3678行  
**追溯深度**: 到有源码 / OS抽象层 / EXPORT_SYMBOL / 外部模块边界  
**目标**: 每个被调函数必须Read定义点，记录调用链至边界

---

## 数据结构和全局变量

### `struct bss_manager` (bss_mngr.h:1152-1165)
```c
struct bss_manager {
    u8      inited;                     // bit: 是否已初始化
    u8      dev_cnt;                    // device count (即BSS_MNGR_ENTRY_CNT)
    u32     *bss_idx_bitmap;            // BSS index位图
    u32     *mld_grp_bitmap;            // MLD group位图
    struct mutex op_mutex;              // 操作互斥锁
    struct bmgr_mlo_dev *mld[BMGR_MAX_MLD_GRP_CNT];   // 65个MLD指针
    struct bmgr_entry *entry[BMGR_MAX_BSS_CNT];        // 65个BSS entry指针
    struct bmgr_mld_sta mld_sta[BMGR_MAX_MLD_STA_CNT]; // 256个MLD STA(内联数组)
    struct bss_mlo_twt mlo_twt;                         // TWT控制
    struct bss_mngr_event_ops *event_ops;               // 事件处理函数指针表
};
```

### `struct bmgr_entry` (bss_mngr.h:1062-1108)
- 单BSS条目，包含注册信息、MLO状态、IE缓冲区、RNR/MLD IE
- `entry_info`: `struct bmgr_reg_info` 注册信息（bss_mngr.h:195-233）
- `mld_ptr`: 指向关联的MLD
- `mbss`: multi-BSSID IE
- `rnr`/`rnr_info`: RNR IE（MLD内和6G OOB）
- `mld`/`mld_cmm`: ML IE（含link info / 仅common）
- `tid2lnk`: TID-to-Link mapping IE
- `bcn_appl_elem_per_sta_pf`: Per-STA Profile for Beacon
- `ml_probe_rsp_per_sta_pf`/`ml_probe_rsp_sta_pf`: Probe Rsp相关

### `struct bmgr_mlo_dev` (bss_mngr.h:1034-1054)
- MLD设备：mld_addr、link信息`bss_idx_mld[3]`、link计数、MLD属性、Reconfig IE

### `struct bmgr_mld_sta` (bss_mngr.h:1124-1140)
- 非AP MLD站点：valid、idx、aid、mld_addr、每个link的`mld_link[3]`

### 全局实例
- `struct bss_manager bss_mngr;` (bss_mngr.c:22)
- 无EXPORT_SYMBOL（本文件无任何符号导出）

### 关键常量（bss_mngr.h）
| 常量 | 值 | 语义 |
|------|-----|------|
| `BMGR_MAX_BSS_CNT` | 65 | BSS条目最大值 |
| `BMGR_INVALID_BSS_IDX` | 64 (= BMGR_MAX_BSS_CNT-1) | 无效BSS索引 |
| `BMGR_MAX_MLD_GRP_CNT` | 1+16+48+1=66 | MLD组最大值 |
| `BMGR_INVALID_MLD_GRP` | 65 | 无效MLD组索引 |
| `BMGR_MAX_MLD_STA_CNT` | 256 | MLD STA最大值 |
| `BSS_MNGR_MAX_BAND_NUM` | 3 | 最大频带数(2G/5G/6G) |
| `BSS_MNGR_ENTRY_CNT` | `bss_mngr.dev_cnt` | 实际已注册设备数 |

### 条件编译守卫
- `#ifdef DOT11_EHT_BE` — WiFi 7 EHT功能
- `#ifdef DOT11V_MBSSID_SUPPORT` — 11v Multi-BSSID
- `#ifdef CONFIG_6G_SUPPORT` — 6GHz频段支持

---

## 调用链追溯（段1 第1-3678行）

### 调用链 1: BSS索引位图管理

```
bss_idx_assigned(u8 idx) [36]
  │ 读 bss_mngr.bss_idx_bitmap[idx/32] & (1<<(idx%32))
  │ → 边界: 全局变量bss_mngr
  └─ 返回 TRUE/FALSE

bss_idx_set(u8 idx) [46]
  └─ 写 bss_mngr.bss_idx_bitmap

bss_idx_clear(u8 idx) [52]
  └─ 写 bss_mngr.bss_idx_bitmap

bss_idx_aquire(void) [58] → u8
  ├─ for(0..BMGR_MAX_BSS_CNT) → bss_idx_assigned(bssidx)
  ├─ bss_idx_set(bssidx)  当找到未占用idx
  ├─ 检查 BMGR_VALID_BSS_IDX(bssidx) → 否则设 BMGR_INVALID_BSS_IDX
  └─ 返回 bssidx (0..64 或 64=无效)

bss_idx_bitmap_init(void) [80]
  ├─ os_alloc_mem(NULL, &bss_idx_bitmap, map_size) [91]
  │   → 边界: mt_os_util.h:22 — OS内存分配函数(有源码)
  ├─ 检查NULL → dump_stack() [93]
  │   → 边界: 内核dump_stack闭源
  ├─ os_zero_mem(bss_idx_bitmap, map_size) [100]
  │   → 边界: mt_os_util.h:39 — OS内存清零函数(有源码)
  └─ bss_mngr.bss_idx_bitmap = bss_idx_bitmap

bss_idx_bitmap_deinit(void) [104]
  ├─ os_free_mem(bss_idx_bitmap) [111]
  │   → 边界: mt_os_util.h:28 — OS内存释放函数(有源码)
  └─ bss_mngr.bss_idx_bitmap = NULL
```

**返回值/错误路径**: bss_idx_aquire在找不到空闲idx时返回INVALID(64); bitmap_init在alloc失败时return不设bitmap, bitmap_deinit不做NULL检查。

---

### 调用链 2: MLD组位图管理 (`#ifdef DOT11_EHT_BE`)

```
mld_grp_assigned(u8 idx) [149] → bool
  └─ 读 bss_mngr.mld_grp_bitmap

mld_grp_set(u8 idx) [159]
  └─ 写 bss_mngr.mld_grp_bitmap

mld_grp_clear(u8 idx) [165]
  └─ 写 bss_mngr.mld_grp_bitmap

mld_grp_aquire(u8 base) [175] → u8
  ├─ 参数检查: base==0 || base>MAX → goto err
  ├─ for(base..BMGR_MAX_MLD_GRP_CNT) → mld_grp_assigned(mld_grp)
  ├─ mld_grp_set(mld_grp)
  ├─ !BMGR_VALID_MLD_GRP_IDX(mld_grp) → BMGR_INVALID_MLD_GRP
  └─ 返回 mld_grp

mld_grp_bitmap_init(void) [201]
  ├─ os_alloc_mem → 边界同上
  ├─ dump_stack → 边界
  ├─ os_zero_mem → 边界
  └─ bss_mngr.mld_grp_bitmap = mld_grp_bitmap

mld_grp_bitmap_deinit(void) [225]
  └─ os_free_mem → 边界
```

**重要**: base参数必须>0。MLD组索引1~15用于multi-link MLD, 16~63用于single-link MLD (`BMGR_MAX_ML_MLD_CNT=16`, `BMGR_MAX_SL_MLD_CNT=48`)。

---

### 调用链 3: MLD STA管理 (`#ifdef DOT11_EHT_BE`)

```
mld_sta_clear(u16 idx) [237]
  ├─ BMGR_VALID_MLD_STA(idx) 检查
  ├─ GET_MLD_STA_BY_IDX(idx) → &bss_mngr.mld_sta[idx]
  ├─ os_zero_mem(mld_sta, sizeof(struct bmgr_mld_sta)) → 边界
  └─ mld_sta->idx = idx; mld_sta->aid = INVALID_AID

mld_sta_init(void) [251]
  └─ for所有有效idx → mld_sta_clear(idx)

mld_twt_init(struct bss_mlo_twt *mlo_twt_ctrl) [259]
  ├─ NdisAllocateSpinLock(NULL, &mlo_twt_ctrl->lock) → 边界: NDIS闭源
  └─ INIT_LIST_HEAD(&mlo_twt_ctrl->breakdown_action_frame_list) → 边界: Linux链表宏

mld_twt_deinit(struct bss_mlo_twt *mlo_twt_ctrl) [268]
  ├─ RTMPCancelTimer(&mlo_twt_ctrl->agg_action_frame_timer, &cancelled) → 边界
  ├─ RTMPReleaseTimer(...) → 边界
  └─ NdisFreeSpinLock(&mlo_twt_ctrl->lock) → 边界: NDIS闭源

mld_sta_acquire(u8 *mld_addr, u8 frm_subtype, u8 *setup_link_addr) [284] → u16
  ├─ 遍历 BMGR_VALID_MLD_STA(idx) 查找
  │   ├─ mld_sta->valid==0 → 记录first_unused_idx
  │   └─ mld_sta->valid && NdisEqualMemory(mld_addr) → 已存在
  │       → NdisEqualMemory → 边界: NDIS闭源; MAC_ADDR_LEN=6
  │       ├─ SUBTYPE_AUTH → bss_mngr_con_del_mld_sta()(段2:4504) + mld_sta_clear
  │       ├─ SUBTYPE_ASSOC_REQ → 检查setup_link_addr
  │       └─ 其他 → 复用返回idx
  └─ 返回 first_unused_idx 或 BMGR_MAX_MLD_STA_CNT

mld_sta_release(u16 idx) [342]
  ├─ BMGR_VALID_MLD_STA → GET_MLD_STA_BY_IDX
  └─ mld_sta_clear(idx)
```

**关键变量**:
- `first_unused_idx`: 初始化为`BMGR_MAX_MLD_STA_CNT`(256)
- `frm_subtype`: 帧子类型, 决定是否重用/清除MLD STA
- `bss_mngr_con_del_mld_sta()`: 定义在段2(4504行), 注册在bmgr_ops段2

---

### 调用链 4: Beacon Application Element管理 (`#ifdef DOT11_EHT_BE`)

```
alloc_bcn_appl_elem_per_sta_pf(struct bmgr_entry *entry) [381] → bool
  ├─ 验证 entry->mld_ptr (BMGR_VALID_MLO_DEV)
  ├─ 遍历BSS_MNGR_MAX_BAND_NUM(3)个repting_link
  │   ├─ mld->bss_idx_mld[repting_link] 存在检查
  │   ├─ os_alloc_mem(NULL, &per_sta_pf->buf, BSS_MNGR_MAX_PER_STA_PROFILE_LEN)
  │   │  → 边界, 失败返回FALSE
  │   ├─ os_zero_mem(per_sta_pf->buf, ...) → 边界
  │   └─ entry->csa.csa_offset_in_per_sta_pf[repting_link]=0
  └─ 返回 TRUE

free_bcn_appl_elem_per_sta_pf(entry) [426]
  └─ 遍历3个link → os_free_mem(entry->bcn_appl_elem_per_sta_pf[link].buf) → 边界

clean_bcn_appl_elem_per_sta_pf(entry) [446]
  └─ 遍历3个link → os_zero_mem(entry->bcn_appl_elem_per_sta_pf[link].buf, ...) → 边界

mld_add_appl_elem(repted_entry, buf, buf_len) [468]
  ├─ 检查 repted_entry/buf/mld_ptr/mld_link_cnt
  ├─ alloc_bcn_appl_elem_per_sta_pf(repted_entry)
  ├─ cpu2le16(repted_entry->entry_info.cap_info) → 边界: CPU字节序转换
  ├─ NdisMoveMemory(tmp_buf, &cap_ie, ie_len) → 边界: 内存拷贝
  ├─ NdisMoveMemory(tmp_buf, buf, buf_len)
  └─ 遍历repting_link → build_multi_link_per_sta_profile(repted_entry, f_buf, ...)
     → 边界: bss_mngr_element.c:1277(同仓)

mld_remove_appl_elem(entry) [579]
  └─ clean_bcn_appl_elem_per_sta_pf(entry)
```

**关键变量**: `tmp_per_sta_pf` 临时存储cap_ie+buf内容; `per_sta_pf[repting_link]` 最终Per-STA Profile

---

### 调用链 5: Reconfiguration ML IE (`#ifdef DOT11_EHT_BE`)

```
mld_free_reconfig_ml_ie(struct bmgr_mlo_dev *mld) [591]
  ├─ 检查ie_status >= BUF_STAT_ALLOCED
  ├─ os_free_mem(reconf_ie->common_info.buf) → 边界
  └─ 遍历link → os_free_mem(reconf_ie->link_info[link].buf) → 边界

mld_clean_reconfig_ml_ie(struct bmgr_mlo_dev *mld) [627]
  ├─ 检查 mld 有效
  └─ NdisZeroMemory(common_info/link_info.buf) → 边界: NDIS

mld_alloc_reconfig_ml_ie(struct bmgr_mlo_dev *mld) [662] → bool
  ├─ 检查ie_status >= BUF_STAT_ALLOCED → return TRUE
  ├─ os_alloc_mem(&buf, MAX_RECONFIG_ML_IE_COMMON_LEN(24)) → 边界, 失败goto err
  ├─ 遍历link → os_alloc_mem(&buf, MAX_RECONFIG_ML_IE_PER_LINK_INFO_LEN(24)) → 边界, 失败goto err
  ├─ ie_status=BUF_STAT_ALLOCED
  └─ mld_clean_reconfig_ml_ie(mld)
  err: mld_free_reconfig_ml_ie(mld); return FALSE
```

**关键变量**: `reconf_ie` = &mld->reconf_ie; `ie_status` 取值: BUF_STAT_NULL(0) / ALLOCED(1) / IE_READY(2)

---

### 调用链 6: BSS Entry查找

```
get_bss_entry_by_netdev(PNET_DEV pNetDev) [713] → struct bmgr_entry*
  ├─ 检查 pNetDev NULL → return NULL
  └─ 遍历 BMGR_VALID_BSS_IDX(i)
      → entry = bss_mngr.entry[i]
      → entry->pwdev == RtmpOsGetNetDevWdev(pNetDev)
         → 边界: rt_os_util.h (有源码)
```

---

### 调用链 7: MBSS IE更新 (`#ifdef DOT11V_MBSSID_SUPPORT`)

```
bss_mngr_con_ie_update_mbss(struct bmgr_entry *entry) [734] → int
  ├─ 检查 dev_type → 非11v直接return SUCCESS
  ├─ 获取tx_entry (GET_BSS_ENTRY_BY_IDX)
  ├─ 重置tx_entry的tx_bcn/tx_probe/tx_probe_cmm len
  ├─ 遍历BSS_MNGR_ENTRY_CNT个entry
  │   └─ 对IS_DEV_TYPE_11V_NT且bss_idx_tx匹配的nt-bss:
  │       → build_multi_bssid_ie(mbss_entry, f_buf, ...)
  │       边界: bss_mngr_element.c:430
  └─ 返回 NDIS_STATUS_SUCCESS/FAILURE
```

**返回值处理**: 函数返回NDIS_STATUS_SUCCESS(0) 或 NDIS_STATUS_FAILURE; 调用方在段1的sync_ie()中忽略返回值。

---

### 调用链 8: RNR IE for 6G

```
is_6g_rnr_required(repting, repted) [862] → bool
  ├─ BMGR_VALID_BSS_ENTRY检查
  ├─ IS_DEV_TYPE_W_BCN(repting) 检查 → 不发beacon不给RNR
  ├─ WMODE_CAP_AX(repting.phy_mode) → 边界: 检查是否Wi-Fi 6E
  ├─ #ifdef CONFIG_6G_SUPPORT: rnr_6g_rule检查
  ├─ 频带限制: repting为2G/5G, repted为6G
  └─ #ifdef DOT11_EHT_BE: 同一MLD / 同一11v BSSID set → FALSE

bss_mngr_con_build_rnr_for_6g(repting_entry) [958] → NDIS_STATUS
  ├─ 从bss_idx_bitmap构建repting_list
  ├─ 遍历repting_cnt → build_rnr_ie(repting_entry, repted_entry, f_buf, mld_id)
  │   边界: bss_mngr_element.c:464
  │   失败时TBTT_BITMAP_CLEAR/TBTT_BITMAP_SET → 边界宏
  └─ 返回 SUCCESS

bss_mngr_con_ie_update_rnr_for_6g(entry) [1023] → NDIS_STATUS
  ├─ 遍历所有entry → is_6g_rnr_required检查
  ├─ BMGR_U32_BITMAP_SET/CLEAR → 边界宏
  └─ bss_mngr_con_build_rnr_for_6g(self/other)
```

**条件编译**: is_6g_rnr_required内部有`#ifdef CONFIG_6G_SUPPORT`、`#ifdef DOT11_EHT_BE`两个守卫。

---

### 调用链 9: RNR IE for MLD (`#ifdef DOT11_EHT_BE`)

```
bss_mngr_con_build_rnr_for_mld(entry) [1064] → int
  ├─ 检查mld_ptr有效
  ├─ 从tx_entry获取缓冲区, 遍历mld的link成员(排除自身)
  │   → build_rnr_ie(tx_entry, mld_entry, f_buf, dot11be_mld_id)
  │   边界: bss_mngr_element.c:464
  └─ 返回 NDIS_STATUS_SUCCESS/FAILURE

bss_mngr_con_ie_update_rnr_for_mld(entry) [1145] → int
  ├─ 根据dev_type分支:
  │   ├─ LEGACY/COH: bss_mngr_con_build_rnr_for_mld(entry)
  │   │   注意: LEGACY/COH可能有误? 文档说LEGACY/COH走self mld, typecase正确
  │   └─ 11VT/11VNT: 遍历同tx_bss的mbss成员→build_rnr_for_mld
  └─ 返回 SUCCESS
```

---

### 调用链 10: MLD IE更新 (`#ifdef DOT11_EHT_BE`)

```
bss_mngr_con_ie_update_mld(entry) [1211] → int
  ├─ 检查entry/non-null/mlo_en/mld_ptr
  ├─ 清空 entry->mld.len, entry->mld_cmm.len
  ├─ pos=build_multi_link_ie(entry, f_buf, BMGR_MLD_COMMON_LINK_INFO, BMGR_MAX_MLD_STA_CNT)
  │   → 边界: bss_mngr_element.c:892
  └─ pos=build_multi_link_ie(entry, f_buf, BMGR_MLD_BCN_COMMON, ...)
      → 边界: bss_mngr_element.c:892

bss_mngr_con_ie_update_tid_to_link_map(entry) [1255] → int
  ├─ 检查mlo_en/mld_ptr
  ├─ entry->tid2lnk.len = 0
  └─ pos=build_tid_to_link_map_ie(mld_entry, f_buf)
      → 边界: bss_mngr_element.c:2116
```

---

### 调用链 11: IE同步核心

```
bss_mngr_con_sync_ie(struct bmgr_entry *entry) [1286] → int
  ├─ 从entry获取bss_idx/mld_grp
  ├─ 通过mld_grp获取mld (使用GET_MLD_BY_GRP_IDX)
  ├─ 遍历BSS_MNGR_MAX_BAND_NUM(3)个link
  │   ├─ link==entry->link_id → 用entry->bss_idx (in-band)
  │   └─ 否则用mld->bss_idx_mld[link] (out-of-band)
  │   ├─ #ifdef DOT11V_MBSSID_SUPPORT: bss_mngr_con_ie_update_mbss(mld_entry) [L1317]
  │   └─ #ifdef DOT11_EHT_BE:
  │       ├─ bss_mngr_con_ie_update_rnr_for_mld(mld_entry) [L1322]
  │       ├─ bss_mngr_con_ie_update_mld(mld_entry) [L1325]
  │       └─ bss_mngr_con_ie_update_tid_to_link_map(mld_entry) [L1329]
  └─ bss_mngr_con_ie_update_rnr_for_6g(entry) [L1336] (无条件)
  → 返回值: NDIS_STATUS_SUCCESS

bss_mngr_con_ie_update(PNET_DEV pNetDev) [1341] → int
  ├─ get_bss_entry_by_netdev(pNetDev) → entry
  └─ entry存在→bss_mngr_con_sync_ie(entry); 否则打印error return FAILURE
```

**关键点**: 这是段1的核心分派函数。sync_ie的条件编译分支涵盖全部三种功能域：
- MBSS (DOT11V_MBSSID_SUPPORT)
- RNR for MLD + MLD IE + TID2LNK (DOT11_EHT_BE)
- RNR for 6G (无条件)

---

### 调用链 12: IE缓冲区管理

```
bss_mngr_con_ie_buf_alloc(struct bmgr_entry *entry) [1356] → int
  ├─ IS_DEV_TYPE_W_BCN: 分配RNR/OOB_RNR缓冲区(BSS_MNGR_MAX_INFO_LEN=1024)
  │   ├─ os_alloc_mem(NULL, &rnr, BSS_MNGR_MAX_INFO_LEN) → 边界, 失败goto err
  │   └─ NdisZeroMemory(rnr, BSS_MNGR_MAX_INFO_LEN) → 边界
  ├─ single_rnr: 多级嵌套RNR NAP TBTT缓冲区(16*3个, 每32B)
  ├─ IS_DEV_TYPE_11V_T: MBSS缓冲区(BCN/PROBE/PROBE-CMM, 各2048B)
  ├─ mlo_en: MLD+MLD_CMM+T2L缓冲区(各1024B)
  │   ├─ at2lm_ie_buf_alloc(entry) → 边界: t2lm.c (同仓)
  │   └─ ml_probe_rsp_per_sta_pf(每link 576B)
  └─ err: bss_mngr_con_ie_buf_free(entry) → return NDIS_STATUS_RESOURCES

bss_mngr_con_ie_buf_free(entry) [1554] → int
  └─ os_free_mem逐个释放所有分配的IE缓冲区 → 边界

bss_mngr_con_ie_buf_clean(entry) [1635] → int
  └─ NdisZeroMemory逐个清零所有IE缓冲区及其长度 → 边界
```

**分配大小汇总**:
| 缓冲区 | 大小 | 条件 |
|--------|------|------|
| rnr | 1024 | W_BCN |
| oob_rnr | 1024 | W_BCN |
| tbtt[3][16] | 32B each | single_rnr |
| tx_bcn | 2048 | 11VT |
| tx_probe | 2048 | 11VT |
| tx_probe_cmm | 2048 | 11VT |
| mld | 1024 | mlo_en |
| mld_cmm | 1024 | mlo_en |
| tid2lnk | 1024 | mlo_en |
| per_sta_pf[3] | 576 each | mlo_en |

---

### 调用链 13: TID映射与MLD属性检查 (`#ifdef DOT11_EHT_BE`)

```
tid_map_sanity(struct bmgr_entry *entry) [1717] → int
  ├─ 遍历mld的各link条目, 收集所有mapped_tid
  ├─ unmapped_tid = ~mapped_tid → 所有未映射的TID
  └─ 对每个link: 将unmapped_tid合并到entry->tid_map

mld_attr_sanity(struct bmgr_mld_attr *mld_attr) [1774] → bool
  ├─ 检查ofdm_ed_thr > 10
  ├─ 检查emlsr_supp && emlmr_supp不能同时
  └─ 检查trans_to > 10
```

---

### 调用链 14: 地址冲突检测

```
bss_mngr_is_mld_addr_used(u8 *addr) [1805] → bool
  ├─ 空指针检查(return TRUE=冲突)
  └─ 遍历所有MLD → MAC_ADDR_EQUAL(mld->mld_addr, addr) → 边界宏

bss_mngr_is_link_addr_used(u8 *addr) [1831] → bool
  ├─ 空指针检查(return TRUE)
  └─ 遍历所有entry → MAC_ADDR_EQUAL(reg_info->bssid, addr) → 边界宏
```

---

### 调用链 15: MLD属性操作

```
bss_mngr_con_fill_attr_to_mld(mld, mld_attr) [1870] → int
  └─ NdisMoveMemory(&mld->attr, mld_attr, sizeof(struct bmgr_mld_attr)) → 边界

bss_mngr_con_fill_update_info(mld, update_info) [1897] → int
  └─ NdisMoveMemory(&update_info->mld_attr, &mld->attr, ...) → 边界

bss_mngr_con_mld_sync_ie(u8 mld_grp) [1921] → int
  ├─ GET_MLD_BY_GRP_IDX → BMGR_VALID_MLO_DEV检查
  └─ 遍历3个link → bss_mngr_con_sync_ie(entry) [调用链11]
```

---

### 调用链 16: MLD组创建 (`#ifdef DOT11_EHT_BE`)

```
bss_mngr_con_mld_group_create(pNetDev, mld_grp, mld_addr, mld_attr, mld_type) [1956] → int
  ├─ 空mld_addr → FAILURE
  ├─ mld_attr_sanity(mld_attr) → 失败return INVALID_DATA
  ├─ 已存在MLD组:
  │   ├─ BMGR_MLD_TYPE_MULTI → 直接return SUCCESS (已存在)
  │   └─ BMGR_MLD_TYPE_SINGLE → need_reassign=TRUE
  ├─ mld_addr唯一性检查:
  │   ├─ bss_mngr_is_mld_addr_used(mld_addr) → FAILURE
  │   └─ MULTI类型 + bss_mngr_is_link_addr_used(mld_addr) → FAILURE
  ├─ mutex_lock(&bss_mngr.op_mutex)
  ├─ 分配新mld_grp:
  │   ├─ need_reassign → mld_grp_aquire(BMGR_MAX_ML_MLD_CNT+1=17)
  │   └─ 非reassign → 用old_grp
  ├─ os_alloc_mem(NULL, &mld, sizeof(struct bmgr_mlo_dev)) → 边界, 失败unlock+clear
  ├─ event_ops->bmgr_event_add_mld(pNetDev, new_grp, mld_addr, mld_type)
  │   → 边界: bmgr_event_ops表[bss_mngr_main.c:1295]
  │   → bss_mngr_event_add_mld() (bss_mngr_main.c, 同仓, 继续向下到驱动层)
  │   → 失败: lock释放, clear bitmap, return FAILURE
  ├─ mld初始化:
  │   ├─ mld->mld_grp = new_grp; mld->mld_type = mld_type;
  │   ├─ COPY_MAC_ADDR(mld->mld_addr, mld_addr) → 边界宏
  │   ├─ bmgr_mld_reset(mld) [370]
  │   ├─ atomic_set(&mld->bmc_sn, 0) → 边界: Linux原子操作
  │   └─ bss_mngr_con_fill_attr_to_mld(mld, mld_attr) [1870]
  ├─ *mld_grp = mld->mld_grp
  └─ mutex_unlock → return SUCCESS
```

**错误路径汇总**:
1. `mld_addr==NULL` → FAILURE (不解锁, 无锁)
2. mld_attr_sanity失败 → INVALID_DATA
3. mld_addr冲突 → FAILURE
4. alloc失败 → 解锁, bitmap_clear
5. event_ops->bmgr_event_add_mld失败 → 解锁, bitmap_clear
6. mld_grp无效 → 解锁

---

### 调用链 17: MLD组销毁 (`#ifdef DOT11_EHT_BE`)

```
bss_mngr_con_mld_group_destroy(pNetDev, mld_grp) [2098] → int
  ├─ BMGR_VALID_MLD_GRP_IDX → GET_MLD_BY_GRP_IDX
  ├─ BMGR_VALID_MLO_DEV检查
  ├─ mutex_lock
  ├─ mld_link_cnt != 0 → 不能销毁, unlock FAILURE
  ├─ mld->valid = FALSE
  ├─ event_ops->bmgr_event_del_mld(pNetDev, mld_grp) → 边界
  ├─ mld_free_reconfig_ml_ie(mld) [调用链5]
  ├─ NdisZeroMemory(mld, sizeof(struct bmgr_mlo_dev)) → 边界
  ├─ bmgr_mld_reset(mld) [370]
  ├─ mld_grp_clear(mld_grp)
  ├─ mld->mld_grp = mld_grp (重新设回)
  └─ unlock
```

**关键变量**: `mld->mld_link_cnt` — 必须为0才能销毁

---

### 调用链 18: MLD属性设置 (`#ifdef DOT11_EHT_BE`)

```
bss_mngr_con_mld_group_attr_set(mld_grp, attr_pres_bmap, mld_attr, cfg_disconn) [2209] → int
  ├─ 参数验证: mld_attr非空, pres_bmap非0
  ├─ mld有效性检查
  ├─ mld_attr_sanity
  ├─ NdisMoveMemory + bss_mngr_con_mld_attr_merge [2167] → 合并属性
  ├─ cfg_disconn → bss_mngr_con_mld_disconn_all_mld_sta(mld_grp) → 边界(段2:5049)
  ├─ mutex_lock
  ├─ bss_mngr_con_fill_attr_to_mld(mld, &target_attr) [1870]
  ├─ mld_link_cnt>0 → bss_mngr_con_mld_sync_ie [1921]
  ├─ mld_link_cnt>0 → bss_mngr_con_fill_update_info [1897]
  └─ 遍历link → event_ops->bmgr_event_bss_attr_update(entry->pNetDev, &update_info, TRUE)
      → 边界: bss_mngr_main.c:1292
```

---

### 调用链 19: MLD组添加/删除Link (`#ifdef DOT11_EHT_BE`)

```
bss_mngr_con_mld_get_tsf_offset(struct bmgr_mlo_dev *mld) [2305]
  ├─ 遍历repted_link/repting_link
  │   ├─ AsicGetTsfDiffTime(wdev->sys_handle, hw_bss_idx1, hw_bss_idx2, &tsf_diff[0..3])
  │   │   → 边界: 硬件/驱动层闭源
  │   └─ 计算tsf_offset并写入repted_entry->tsf_offset[repting_link]
  └─ 无返回值

bss_mngr_con_mld_group_add_link(pNetDev, mld_grp) [2372] → int
  ├─ mld存在性验证
  ├─ get_bss_entry_by_netdev → entry检查
  │   ├─ 已关联MLD → SUCCESS(TODO)
  │   └─ link_id冲突 → FAILURE
  ├─ mutex_lock
  ├─ SINGLE类型且已有1个link → FAILURE(unlock)
  ├─ SINGLE类型且BSSID≠MLD addr → FAILURE(unlock)
  ├─ 已有link → SSID一致性检查(注释说明违反只告警不失败)
  ├─ event_ops->bmgr_event_mld_add_link(pNetDev, mld_grp) → 边界
  │   bss_mngr_main.c:1297 → bss_mngr_event_mld_add_link()
  ├─ 首个link → SSID复制, bmc_bss_idx设为此entry
  ├─ mld->bss_idx_mld[link_id]=bss_idx, mld->mld_link_cnt++
  ├─ entry->entry_info.mld_grp=mld_grp, entry->mld_ptr=mld
  ├─ entry->bss_chg_cnt=0, entry->mlo_en=TRUE
  ├─ tid_map_sanity(entry) [1717]
  ├─ mutex_unlock
  └─ bss_mngr_con_fill_update_info + event_ops->bmgr_event_bss_attr_update

bss_mngr_con_mld_group_del_link(pNetDev) [2505] → int
  ├─ entry查找 + MLD关联验证
  ├─ bss_idx_mld[link_id]一致性检查
  ├─ mutex_lock
  ├─ mld->bss_idx_mld[link_id] = BMGR_INVALID_BSS_IDX, mld_link_cnt--
  ├─ entry->mld_ptr = GET_MLD_BY_GRP_IDX(BMGR_INVALID_MLD_GRP), mlo_en=FALSE
  ├─ tid_map_sanity(entry)
  ├─ event_ops->bmgr_event_mld_del_link(pNetDev) → 边界
  └─ bmc_bss_idx重分配(如当前删除的是bmc_bss)
```

---

### 调用链 20: MLD关系同步 (`#ifdef DOT11_EHT_BE`)

```
bss_mngr_con_sync_mld_relation(entry) [2596] → int
  ├─ BMGR_VALID_MLO_BSS_ENTRY(entry):
  │   ├─ mld不存在 → 创建(bss_mngr_con_mld_group_create) [1956]
  │   │   MLD addr: ML_MLD用配置地址, 否则用BSSID
  │   │   MLD type: 根据grp idx判断
  │   └─ mld存在 → bss_mngr_con_mld_group_add_link(pNetDev, mld_grp) [2372]
  ├─ 非MLO:
  │   ├─ bss_mngr_con_mld_group_del_link(pNetDev) [2505]
  │   └─ link_cnt=0 → mld_group_destroy [2098]
  └─ 失败时entry->mlo_en=FALSE
```

**关键决策路径**:
- 这是从entry->entry_info.mld_grp和entry->mlo_en推导是否创建/加入/离开/销毁MLD的核心函数
- `BMGR_IS_ML_MLD_GRP_IDX(mld_grp)`判断是multi-link还是single-link

---

### 调用链 21: MLD Reconfiguration IE (`#ifdef DOT11_EHT_BE`)

```
bss_mngr_con_mld_reconfig_ie_op(ie_op) [2658] → int
  ├─ 获取mld → 检查有效性
  └─ switch(ie_op->op):
      ├─ BMGR_RECONFIG_IE_OP_BUILD:
      │   ├─ mld_alloc_reconfig_ml_ie(mld) [662]
      │   └─ build_reconfig_multi_link_ie(mld, reconf_build)
      │       → 边界: bss_mngr_element.c:1358
      ├─ BMGR_RECONFIG_IE_OP_CLEAN:
      │   └─ mld_clean_reconfig_ml_ie(mld) [627]
      ├─ BMGR_RECONFIG_IE_OP_CLEAN_LINK: (TODO, 仅log)
      └─ BMGR_RECONFIG_IE_OP_QUERY:
          ├─ 检查IE状态==BUF_STAT_IE_READY
          ├─ NdisMoveMemory(query→f_buf, common_info→buf) → 边界
          └─ 遍历link → NdisMoveMemory → 边界

bss_mngr_con_mld_reconfig_peer_mld(mld_grp_idx, rm_link_id_bitmap) [2803] → int
  ├─ mld有效性检查
  └─ 遍历所有mld_sta → event_ops->bmgr_event_mld_reconfig(mld_sta->mld_addr, bitmap)
      → 边界: bss_mngr_main.c:1324
```

---

### 调用链 22: Beacon更新

```
is_peer_bcn_update_require(peer_entry, entry) [2839] → u8
  ├─ 同频带: peer是tx_bss → BCN_UPDATE_IOB_TX_BSS(1)
  └─ 异频带: 同MLD组
      ├─ W_BCN → BCN_UPDATE_OOB_TX_BSS(2)
      └─ 11V_NT → BCN_UPDATE_OOB_NTX_BSS(3)

bss_mngr_con_bcn_update(entry) [2876] → int
  ├─ 遍历所有peer_entry
  │   ├─ is_peer_bcn_update_require
  │   ├─ OOB_NTX → 修正为tx_bss
  │   └─ event_ops->bmgr_event_bcn_update(peer_entry->pNetDev)
  │       → 边界: bss_mngr_main.c:1291

bss_mngr_con_sync_bcn_update(PNET_DEV pNetDev) [2920] → int
  ├─ 参数非空检查
  ├─ get_bss_entry_by_netdev(pNetDev)
  └─ bss_mngr_con_bcn_update(entry)
```

**条件编译**: 无守卫, bcn_update始终可用。

---

### 调用链 23: Entry同步

```
bss_mngr_con_sync_entry(entry) [2942] → int
  └─ #ifdef DOT11_EHT_BE: bss_mngr_con_sync_mld_relation(entry) [2596]
     → bss_mngr_con_sync_ie(entry) [1286]
     → bss_mngr_con_bcn_update(entry) [2876]
  无条件: bss_mngr_con_sync_ie + bcn_update
```

---

### 调用链 24: 实用函数

```
bss_mngr_get_pad_by_band_idx(u8 band_idx) [2963] → void* (RTMP_ADAPTER*)
  └─ 遍历所有entry→ RTMP_OS_NETDEV_GET_PRIV(entry->pNetDev) → 边界

bss_mngr_is_ap_6g_only(void) [2982] → bool (#ifdef CONFIG_6G_SUPPORT)
  └─ 遍历entry → WMODE_CAP_6G检查 → 非6G则return FALSE

bss_mngr_update_iob_disc(void) [3004] → int (#ifdef CONFIG_6G_SUPPORT)
  ├─ 遍历entry
  │   ├─ 跳过11V_NT和by_cfg的
  │   ├─ wlan_config_get_unsolicit_tx_by_cfg(wdev) → 边界
  │   ├─ 6G: bss_mngr_is_ap_6g_only → 决定iob_type
  │   ├─ wlan_config_get_unsolicit_tx_tu/mode → 边界
  │   └─ in_band_discovery_update_oper(wdev, iob_type, interval, mode) → 边界
  └─ return SUCCESS

bss_mngr_con_update_oob_6g_disc(pNetDev, rnr_6g_rule) [3079] → NDIS_STATUS
  ├─ (#ifdef CONFIG_6G_SUPPORT)
  └─ entry->entry_info.rnr_6g_rule=rnr_6g_rule; bss_mngr_con_ie_update_rnr_for_6g
```

---

### 调用链 25: 设备注册/注销/更新

```
bss_mngr_con_dev_reg(pNetDev, reg_info) [3098] → int
  ├─ get_bss_entry_by_netdev → 已存在则重用(is_exist)
  ├─ 新entry:
  │   ├─ bss_idx = bss_idx_aquire() [58]
  │   ├─ os_alloc_mem(&entry, sizeof(struct bmgr_entry)) → 边界
  │   ├─ NdisZeroMemory(entry) → 边界
  │   ├─ mutex_lock→bss_mngr.entry[bss_idx]=entry, dev_cnt++→unlock
  ├─ entry->valid=TRUE
  ├─ NdisMoveMemory(&entry->entry_info, reg_info, sizeof(struct bmgr_reg_info))
  ├─ get_tx_bss_idx(entry) [120]
  ├─ dot11be_mld_id设置
  ├─ link_id=entry->entry_info.dev_cfg_idx
  ├─ tid_map=entry_info.tid_map
  ├─ RNR bitmap清零
  ├─ #ifdef DOT11_EHT_BE: mld_grp+BE→mlo_en=TRUE
  ├─ bss_mngr_con_ie_buf_alloc(entry) [1356] → 失败goto err
  ├─ bss_mngr_con_ie_buf_clean(entry) [1635]
  ├─ bss_mngr_con_sync_entry(entry) [2942]
  └─ #ifdef CONFIG_6G_SUPPORT: bss_mngr_update_iob_disc()
  err: ie_buf_free + os_free_mem + idx bitmap clear

bss_mngr_con_dev_dereg(pNetDev) [3205] → int
  ├─ entry查找
  ├─ entry->valid=FALSE, mlo_en=FALSE
  ├─ bss_mngr_con_sync_entry(entry) → 触发离开MLD
  └─ #ifdef CONFIG_6G_SUPPORT: bss_mngr_update_iob_disc()
  → 注意: 不释放entry内存! 仅标记无效

bss_mngr_con_dev_update(pNetDev, reg_info) [3238] → int
  ├─ entry查找
  └─ 更新entry_info + bss_mngr_con_sync_ie(entry) + bss_mngr_con_bcn_update(entry)
```

---

### 调用链 26: 初始化/去初始化

```
bss_mngr_ext_entry_init(void) [3275] → int
  ├─ 预留 BMGR_INVALID_BSS_IDX(64) 和 BMGR_INVALID_MLD_GRP(65)
  │   作为guard/哨兵条目
  ├─ bss_idx_set(64), os_alloc_mem(&entry)
  ├─ #ifdef DOT11_EHT_BE:
  │   ├─ mld_grp_set(65), os_alloc_mem(&mld)
  │   ├─ bmgr_mld_reset(mld), bss_mngr.mld[65]=mld
  │   └─ entry->mld_ptr=mld
  └─ 错误: 只free entry, mld注释掉

bss_mngr_con_init(void) [3331] → int
  ├─ bss_mngr.inited检查 → 已初始化则跳过
  ├─ os_zero_mem(&bss_mngr, sizeof(bss_mngr))
  ├─ bss_idx_bitmap_init() [80]
  ├─ #ifdef DOT11_EHT_BE: mld_grp_bitmap_init + mld_sta_init + mld_twt_init
  ├─ mutex_init(&bss_mngr.op_mutex) → 边界
  ├─ bss_mngr_ext_entry_init() [3275]
  └─ bss_mngr.event_ops = &bmgr_event_ops
      → 全局: bss_mngr_main.c:1290

bss_mngr_con_deinit(void) [3354] → int
  ├─ bss_mngr.inited检查
  ├─ mutex_lock
  ├─ 遍历释放BSS entry + MLD:
  │   ├─ 每个entry: dev_dereg + ie_buf_free + os_free_mem
  │   ├─ guard entry (INVALID_BSS_IDX): os_free_mem
  │   ├─ 每个mld → mld_free_reconfig_ml_ie + os_free_mem
  │   ├─ 遍历mld_sta → 释放assoc_rsp_sta_profile.buf
  │   └─ #ifdef DOT11_EHT_BE: mld_twt_deinit
  ├─ dev_cnt==0 → bitmap_deinit + mutex初始化 + inited=FALSE
  └─ unlock
```

**关键问题**: init时`os_zero_mem(&bss_mngr, sizeof(bss_mngr))`在bss_mngr.inited检查之后。同一session中第二次调用`bss_mngr_con_init`会因`bss_mngr.inited == TRUE`直接返回SUCCESS，不重设任何状态。

---

### 调用链 27: Info Show调试输出

```
bss_mngr_get_mld_type_str(enum bmgr_mld_type) [3431] → u8*
  (#ifdef DOT11_EHT_BE)
  └─ "None"/"Single"/"Multi"/"Unknown"

bss_mngr_con_info_show(u8 type) [3446] → int
  ├─ MTWF_PRINT → 边界: 调试打印
  ├─ 遍历MLD (#ifdef DOT11_EHT_BE): 打印每个MLD属性/成员link/Reconfig状态
  ├─ 遍历BSS Entry: 打印dev_type/SSID/phy_mode/安全/IE长度/MLO状态
  └─ 遍历MLD STA: 打印关联信息/EMLCaps/link地址
```

---

## 函数指针表

### `bmgr_event_ops` (bss_mngr_main.c:1290-1326)
段1中通过`event_ops->xxx()`调用的函数指针：

| 指针名 | 在段1中的调用位置 | 实际函数(bss_mngr_main.c) | 是否有源码 |
|--------|-------------------|---------------------------|-------------|
| `bmgr_event_add_mld` | L2060 | `bss_mngr_event_add_mld()` | 同仓,继续下穿驱动 |
| `bmgr_event_del_mld` | L2126 | `bss_mngr_event_del_mld()` | 同仓 |
| `bmgr_event_mld_add_link` | L2455 | `bss_mngr_event_mld_add_link()` | 同仓 |
| `bmgr_event_mld_del_link` | L2557 | `bss_mngr_event_mld_del_link()` | 同仓 |
| `bmgr_event_bcn_update` | L2911 | `bss_mngr_event_bcn_update()` | 同仓 |
| `bmgr_event_bss_attr_update` | L2281, L2484 | `bss_mngr_event_bss_attr_update()` | 同仓 |
| `bmgr_event_mld_reconfig` | L2826 | `bss_mngr_event_mld_reconfig()` | 同仓 |

### `bmgr_ops` (bss_mngr.c:7311-7372)
段1函数在bmgr_ops表中的注册关系：

| bmgr_ops字段 | 段1函数 | 行号 |
|--------------|---------|------|
| `.bmgr_init` | `bss_mngr_con_init` | 3331 |
| `.bmgr_deinit` | `bss_mngr_con_deinit` | 3354 |
| `.bmgr_bss_reg` | `bss_mngr_con_dev_reg` | 3098 |
| `.bmgr_bss_dereg` | `bss_mngr_con_dev_dereg` | 3205 |
| `.bmgr_bss_update` | `bss_mngr_con_dev_update` | 3238 |
| `.bmgr_show_info` | `bss_mngr_con_info_show` | 3446 |
| `.bmgr_ie_update` | `bss_mngr_con_ie_update` | 1341 |
| `.bmgr_sync_bcn_update` | `bss_mngr_con_sync_bcn_update` | 2920 |
| `.bmgr_mld_get_pad_by_band_idx` | `bss_mngr_get_pad_by_band_idx` | 2963 |
| `.bmgr_update_oob_6g_disc` | `bss_mngr_con_update_oob_6g_disc` | 3079 |
| `.bmgr_mld_group_create` | `bss_mngr_con_mld_group_create` | 1956 |
| `.bmgr_mld_group_destroy` | `bss_mngr_con_mld_group_destroy` | 2098 |
| `.bmgr_mld_group_attr_set` | `bss_mngr_con_mld_group_attr_set` | 2209 |
| `.bmgr_mld_group_add_link` | `bss_mngr_con_mld_group_add_link` | 2372 |
| `.bmgr_mld_group_del_link` | `bss_mngr_con_mld_group_del_link` | 2505 |

**段2定义的函数（在段1被声明）**:
- `bss_mngr_con_del_mld_sta()` — 在mld_sta_acquire(L304)调用, 定义在段2(4504)
- `bss_mngr_con_mld_disconn_all_mld_sta()` — 在attr_set(L2258)调用, 定义在段2(5049)
- `bss_mngr_con_query_mbss_ie()` — 注册在seg2但声明bss_mngr_main.c使用

---

## 条件编译表

| 编译选项 | 影响函数 | 影响行区间 |
|----------|----------|-----------|
| `#ifdef DOT11_EHT_BE` | mbgr_event_ops_get, mld_grp_*, mld_sta_*, bcn_appl_elem_*, reconfig_ml_ie, rnr_for_mld, ml ie update, tid_map_sanity, mld_attr_*, mld_group_create/destroy/attr/add_link/del_link, mld_get_tsf_offset, mld_reconfig_ie_op, sync_mld_relation, bss_mngr_get_mld_type_str, info show中MLD/MLD_STA部分 | 144-710, 1060-1283, 1715-2832, 3430-3673 |
| `#ifdef DOT11V_MBSSID_SUPPORT` | bss_mngr_con_ie_update_mbss, bss_mngr_con_query_mbss_ie, sync_ie中的mbss部分 | 733-860, 1315-1318, 3678 |
| `#ifdef CONFIG_6G_SUPPORT` | is_6g_rnr_required中的rnr_6g_rule检查, bss_mngr_is_ap_6g_only, bss_mngr_update_iob_disc, bss_mngr_con_update_oob_6g_disc | 884-890, 2981-3097, 3180-3183, 3223-3226 |

---

## 外部模块边界（闭源/OS/驱动边界标记）

| 函数/宏 | 定义位置 | 边界类型 |
|---------|----------|---------|
| `os_alloc_mem` | mt_os_util.h:22 | **闭源OS抽象层** |
| `os_free_mem` | mt_os_util.h:28 | **闭源OS抽象层** |
| `os_zero_mem` | mt_os_util.h:39 | **闭源OS抽象层** |
| `dump_stack` | Linux内核 | **内核有源码** |
| `NdisMoveMemory` | NDIS | **NDIS有源码** |
| `NdisZeroMemory` | NDIS | **NDIS有源码** |
| `NdisEqualMemory` | NDIS | **NDIS有源码** |
| `NdisAllocateSpinLock` | NDIS | **NDIS有源码** |
| `NdisFreeSpinLock` | NDIS | **NDIS有源码** |
| `RTMPCancelTimer` | Ralink NDIS | **Ralink有源码** |
| `RTMPReleaseTimer` | Ralink NDIS | **Ralink有源码** |
| `INIT_LIST_HEAD` | Linux链表 | **内核边界** |
| `atomic_set` | Linux原子 | **内核边界** |
| `mutex_lock/unlock/init` | Linux mutex | **内核边界** |
| `cpu2le16` | 字节序宏 | **边界宏** |
| `COPY_MAC_ADDR` | 地址拷贝宏 | **边界宏** |
| `MAC_ADDR_EQUAL` | 地址比较宏 | **边界宏** |
| `RtmpOsGetNetDevWdev` | rt_os_util.h | **OS抽象有源码** |
| `RtmpOsGetNetDevName` | rt_os_util.h | **OS抽象有源码** |
| `RtmpOsGetNetIfIndex` | rt_os_util.h | **OS抽象有源码** |
| `RTMP_OS_NETDEV_GET_PRIV` | rt_os_util.h | **OS抽象有源码** |
| `AsicGetTsfDiffTime` | ASIC驱动层 | **硬件驱动有源码** |
| `WMODE_CAP_AX/BE/6G` | phy_mode宏 | **边界宏** |
| `MTWF_DBG` | 调试日志 | **边界** |
| `MTWF_PRINT` | 输出打印 | **边界** |
| `hex_dump_with_cat_and_lvl` | 调试hex dump | **边界** |
| `build_rnr_ie` | bss_mngr_element.c | **同仓边界** |
| `build_multi_bssid_ie` | bss_mngr_element.c | **同仓边界** |
| `build_multi_link_ie` | bss_mngr_element.c | **同仓边界** |
| `build_multi_link_per_sta_profile` | bss_mngr_element.c | **同仓边界** |
| `build_tid_to_link_map_ie` | bss_mngr_element.c | **同仓边界** |
| `build_reconfig_multi_link_ie` | bss_mngr_element.c | **同仓边界** |
| `at2lm_ie_buf_alloc/free` | t2lm.c | **同仓边界** |
| `a2tlm_contract_reset` | t2lm.c | **同仓边界** |
| `wlan_config_get_unsolicit_tx_by_cfg/tu/mode` | 配置子系统 | **同仓边界** |
| `in_band_discovery_update_oper` | 配置子系统 | **同仓边界** |
| `wmode_2_str` | 工具函数 | **同仓边界** |
| `GetAuthModeStr` | 安全工具 | **同仓边界** |
| `GetEncryModeStr` | 安全工具 | **同仓边界** |
| `Crcbitbybitfast` | CRC计算 | **同仓边界** |
| `RtmpOsGetNetDevPriv`/`RTMP_OS_NETDEV_GET_WDEV` | OS抽象 | **有源码** |

---

## 未检查返回值表

| 调用位置 | 被调函数 | 返回值未检查 | 风险 |
|----------|---------|-------------|------|
| L1348 | `bss_mngr_con_sync_ie(entry)` | 返回值忽略 | 不影响流程 |
| L2603-2648 | `bss_mngr_con_mld_group_create/add_link/del_link/destroy` | ret变量赋值后检查 | 已检查(L2651), 安全 |
| L625 | `mld_clean_reconfig_ml_ie` | void无返回值 | - |
| L700 | `mld_clean_reconfig_ml_ie` | void | - |
| L2479 | `tid_map_sanity(entry)` | 返回值忽略 | LoC: 总是0 |
| L2554 | `tid_map_sanity(entry)` | 返回值忽略 | LoC: 总是0 |

---

## 静默错误表

| 位置 | 情况 | 行为 |
|------|------|------|
| L1341-1353 | `bss_mngr_con_ie_update()`找不到entry | 打印错误, 返回FAILURE(调用方处理) |
| L3227-3229 | `dev_dereg()`找不到entry | 仅打印错误, 返回SUCCESS |
| L3264-3266 | `dev_update()`找不到entry | 仅打印错误, 返回SUCCESS |
| L3319-L3321 | `ext_entry_init()` entry alloc失败 | 只free entry mld注释掉 |
| L2460 | `bmgr_event_mld_add_link`失败 | 解锁后return FAILURE, 调用方处理 |
| L2126-2131 | `bmgr_event_del_mld`失败 | 仅打印Warning, 继续执行销毁 |
| L2484-2489 | `bmgr_event_bss_attr_update`失败 | 仅打印Warning |

---

## 调用链条数统计

| 编号 | 调用链名称 | 入口函数 | 终止边界 |
|------|-----------|---------|---------|
| 1 | BSS索引位图管理 | `bss_idx_assigned/set/clear/aquire/bitmap_init/deinit` | OS抽象层+全局变量 |
| 2 | MLD组位图管理 | `mld_grp_assigned/set/clear/aquire/bitmap_init/deinit` | OS抽象层(`#ifdef DOT11_EHT_BE`) |
| 3 | MLD STA管理 | `mld_sta_clear/init/acquire/release`, `mld_twt_init/deinit` | NDIS/Ralink闭源(`#ifdef DOT11_EHT_BE`) |
| 4 | Beacon Application Element | `alloc/free/clean_bcn_appl_elem`, `mld_add/remove_appl_elem` | OS+同仓element.c(`#ifdef DOT11_EHT_BE`) |
| 5 | Reconfiguration ML IE | `mld_free/clean/alloc_reconfig_ml_ie` | OS抽象层(`#ifdef DOT11_EHT_BE`) |
| 6 | Entry查找 | `get_bss_entry_by_netdev` | OS抽象层有源码 |
| 7 | MBSS IE更新 | `bss_mngr_con_ie_update_mbss` | 同仓element.c(`#ifdef DOT11V_MBSSID_SUPPORT`) |
| 8 | RNR IE for 6G | `is_6g_rnr_required`, `build/update_rnr_for_6g` | 同仓element.c+宏 |
| 9 | RNR IE for MLD | `build/update_rnr_for_mld` | 同仓element.c(`#ifdef DOT11_EHT_BE`) |
| 10 | MLD IE更新 | `update_mld`, `update_tid_to_link_map` | 同仓element.c(`#ifdef DOT11_EHT_BE`) |
| 11 | IE同步核心 | `bss_mngr_con_sync_ie`, `bss_mngr_con_ie_update` | 分派到各IE更新函数 |
| 12 | IE缓冲区管理 | `alloc/free/clean` | OS抽象层+同仓t2lm.c |
| 13 | TID+MLD属性检查 | `tid_map_sanity`, `mld_attr_sanity` | 纯本文件(`#ifdef DOT11_EHT_BE`) |
| 14 | 地址冲突检测 | `is_mld_addr_used`, `is_link_addr_used` | MAC_ADDR_EQUAL宏 |
| 15 | MLD属性操作 | `fill_attr_to_mld`, `fill_update_info`, `mld_sync_ie` | NDIS+本文件sync_ie |
| 16 | MLD组创建 | `bss_mngr_con_mld_group_create` | OS+event_ops(`#ifdef DOT11_EHT_BE`) |
| 17 | MLD组销毁 | `bss_mngr_con_mld_group_destroy` | event_ops+OS(`#ifdef DOT11_EHT_BE`) |
| 18 | MLD属性设置 | `bss_mngr_con_mld_group_attr_set/merge` | event_ops(`#ifdef DOT11_EHT_BE`) |
| 19 | MLD组Link操作 | `add_link/del_link/get_tsf_offset` | event_ops+Asic驱动闭源(`#ifdef DOT11_EHT_BE`) |
| 20 | MLD关系同步 | `bss_mngr_con_sync_mld_relation` | orchestrate create/add_link/del_link/destroy |
| 21 | MLD Reconfiguration | `reconfig_ie_op`, `reconfig_peer_mld` | 同仓element.c+event_ops(`#ifdef DOT11_EHT_BE`) |
| 22 | Beacon更新 | `is_peer_bcn_update_require`, `con_bcn_update`, `sync_bcn_update` | event_ops |
| 23 | Entry同步 | `bss_mngr_con_sync_entry` | orchestrate sync_mld_relation+sync_ie+bcn_update |
| 24 | 实用函数 | `get_pad_by_band_idx`, `is_ap_6g_only`, `update_iob_disc`, `update_oob_6g_disc` | 各功能边界 |
| 25 | 设备注册/注销/更新 | `dev_reg/dereg/update` | OS+event_ops+sync_entry |
| 26 | 初始化/去初始化 | `ext_entry_init`, `con_init`, `con_deinit` | OS+bitmap+twt |
| 27 | Info Show | `get_mld_type_str`, `con_info_show` | 调试打印 |

---

## 涉及文件

| 文件 | 角色 |
|------|------|
| `common/bss_mngr/bss_mngr.c` (本文件) | 核心段1定义 |
| `common/bss_mngr/bss_mngr_main.c` | event_ops定义, bmgr_ops分派 |
| `common/bss_mngr/bss_mngr_element.c` | IE构建函数(rnr/multi_bssid/multi_link/tid2lnk) |
| `include/bss_mngr.h` | 数据结构/常量/宏/函数声明 |
| `include/common/mt_os_util.h` | os_alloc_mem/os_free_mem/os_zero_mem声明 |
| `include/rt_os_util.h` | RtmpOsGetNetDevWdev等OS抽象声明 |
| `include/feature/t2lm/t2lm.h` | at2lm相关结构声明 |
| `feature/t2lm/t2lm.c` | at2lm_ie_buf_alloc/free, a2tlm_contract_reset |

---

## 关键日志

1. **段1函数通过`bmgr_ops`表注册到`bss_mngr_main.c`**, 而`bmgr_ops`的定义在bss_mngr.c:7311（段2结尾）
2. **无EXPORT_SYMBOL**: 本文件所有符号仅在内部使用，通过bmgr_ops/bmgr_event_ops函数指针表暴露
3. **bmgr_event_ops** (bss_mngr_main.c:1290) 从段1代码向下调用到bss_mngr_main.c中定义的event函数，这些函数继续走到驱动层（有源码）
4. **os_alloc_mem等OS抽象** 是闭源NDIS/Ralink架构的一部分，追溯到mt_os_util.h声明的函数指针即到达边界
5. **条件编译三重守卫** (DOT11_EHT_BE / DOT11V_MBSSID_SUPPORT / CONFIG_6G_SUPPORT) 控制MLO/MBSS/6G功能是否编译
6. **哨兵entry**: `ext_entry_init`预留了INVALID_BSS_IDX(64)和INVALID_MLD_GRP(65)作为守护条目，确保`GET_BSS_ENTRY_BY_IDX(INVALID)`不越界
7. **内存泄漏风险**: dev_dereg仅标记invalid不释放内存; 真正释放仅在deinit中; dev_reg重用entry指针时不重新分配
