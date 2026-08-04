# 全链追溯报告：`bss_mngr.c` 段2（第3679–7373行）

**目标文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/bss_mngr/bss_mngr.c`
**文件总行数**: 7373
**段2范围**: 第3679行 – 第7373行（3695行）
**追溯日期**: 2026-07-11

---

## 全局调用图

```
bmgr_ops 操作表 (7311-7372)
  ├── MBSS/RNR 查询 (3679-4055)
  ├── MLD 信息查询 (4056-4465)
  ├── TID-to-Link / Traffic IE 查询 (4467-4501)
  ├── MLD STA 连接管理 (4503-4971)
  ├── MLD 连接激活 (4973-5040)
  ├── MLD 断开管理 (5041-5231)
  ├── MLD STA Profile 管理 (5232-5531)
  ├── BA 资源管理 (5532-5909)
  ├── TWT 管理 (5911-6502)
  ├── MWDS 同步 (6504-6555)
  ├── Critical Update (6557-6736)
  ├── Critical Update Op Lock (6738-6927)
  ├── EML 操作更新 (6929-7014)
  ├── Tx Link 推荐 (7016-7147)
  └── PRE_CFG 支持 (7149-7307)
```

---

## 边界标记说明

| 边界类型 | 定义位置 | 说明 |
|---------|---------|------|
| `bmgr_event_ops->*` | `bss_mngr_main.c:1290-1326` | **有源码** — 通过函数指针表调用，实现在 `bss_mngr_main.c` 的 `bss_mngr_event_*` 函数中 |
| `bss_mngr.*` | `bss_mngr.h` 全局变量 | 全局状态读写 |
| `get_bss_entry_by_netdev()` | 段1:713 | 段1定义，段2大量调用 |
| `bss_mngr_con_sync_ie()` | 段1:1286 | 段1定义，段2在 Critical Update 中调用 |
| `mld_sta_acquire/release()` | 段1:284/342 | 段1定义，段2在连接/断开管理调用 |
| `mld_add_appl_elem/remove_appl_elem()` | 段1:468/579 | 段1定义 |
| `parse_multi_link_ie()` | `bss_mngr_element.c` | 段2调用 |
| `build_multi_link_*()` | `bss_mngr_element.c` | 段2调用 |
| `at2lm_update_peer_mld_t2lm_at_assoc()` | `t2lm/t2lm.c:1407` | T2LM 子系统边界 |

---

## 1. MBSS/RNR 查询函数群（3679–4055）

### 1.1 `bss_mngr_con_query_mbss_ie()` (3679–3788)
**入口**: `bmgr_ops.bmgr_query_mbss_info` (条件编译 `#ifdef DOT11V_MBSSID_SUPPORT`)
**条件编译**: `#ifdef DOT11_EHT_BE` 包裹 ML IE 解析段 (3688–3715, 3780–3784)

```
[入口] bmgr_ops.bmgr_query_mbss_info (bmgr_ops表)
  ↓
get_bss_entry_by_netdev(pNetDev)   ← 段1:713，查全局 entry[]
  ↓
#ifdef DOT11_EHT_BE
  os_alloc_mem → parse_multi_link_ie()   ← bss_mngr_element.c
  ├── 成功: 检查 ml_info->type, pres_bmap, mld_id
  ├── 失败: ret=NDIS_STATUS_FAILURE → goto end
  └── end: os_free_mem(ml_info)
#endif
  ↓
[分支] mbss_info->is_probe_rsp?
  ├── TRUE:
  │   ├── is_non_tx_ml_probe? (ML Probe → non-tx BSS)
  │   │   └── 从 entry->mbss.tx_probe 遍历 → NdisMoveMemory
  │   └── else: 从 entry->mbss.tx_probe_cmm 遍历 → NdisMoveMemory
  └── FALSE (beacon):
      └── NdisMoveMemory(entry->mbss.tx_bcn)
          ├── tim_ie_offset
          ├── mlt_ie_offset (#ifdef DOT11_EHT_BE)
          └── cap_info_offset
```
**返回值处理**: `ret` 初始 `NDIS_STATUS_FAILURE`，仅在成功拷贝数据后置 `SUCCESS`
**异常路径**: entry 为空或 buf 为空 → 跳过所有拷贝 → 返回 `FAILURE`
**关键变量**: `entry->mbss.tx_probe`, `tx_probe_cmm`, `tx_bcn` — 段1构建的 MBSS IE 缓存

---

### 1.2 `bss_mngr_con_query_rnr_ie()` (3790–3912)
**入口**: `bmgr_ops.bmgr_query_rnr_info`

```
get_bss_entry_by_netdev(pNetDev)
  ↓
[分支] entry 非空?
  ├── [分支1] single_rnr 模式 (entry->rnr.len || repting_rnr.len):
  │     遍历所有 band (MAX_BAND_NUM)
  │       └── 遍历 tbtt bitmap (每个 band 最多16个 TBTT)
  │             ├── RNR IE 分片 (ie_len > 255 时新开 IE)
  │             ├── NAP header 插入/切换
  │             └── TBTT 数据拷贝 NdisMoveMemory
  │     最后更新 NAP TBTT Count，计算总长度
  │
  └── [分支2] MLD 模式 (非 single_rnr):
        ├── 拷贝 entry->rnr.buf
        └── 拷贝 entry->rnr_info.repting_rnr.buf
        └── *f_len = 总长度
```
**返回值处理**: 成功置 `NDIS_STATUS_SUCCESS`，`*f_len` 为实际长度
**异常路径**: entry 为空 → 直接返回初始 `NDIS_STATUS_FAILURE`
**关键变量**: `entry->rnr_nap[band_idx]`, `rnr->tbtt_bitmap`, `neighbor_ap_info` 结构
**条件编译**: 无

---

### 1.3 `bss_mngr_con_query_is_repted_ssid()` (3914–3955)
**入口**: `bmgr_ops.bmgr_query_is_repted_ssid`

```
get_bss_entry_by_netdev(pNetDev)
  ├── BMGR_VALID_BSS_ENTRY 校验 → 失败返回 FALSE
  └── repting_bss_idx 遍历
        ├── GET_BSS_ENTRY_BY_IDX(repted_bss_idx)
        ├── BMGR_VALID_BSS_ENTRY 校验
        ├── Crcbitbybitfast(repted_entry->entry_info.ssid)   ← 边界: CRC 计算
        ├── short_ssid 匹配 → TRUE
        └── NdisEqualMemory(ssid, reg_info->ssid) → TRUE
```
**关键变量**: `entry->rnr_info.repting_bss_idx[]`, `reg_info->ssid`

---

### 1.4 `bss_mngr_con_query_is_mld_enabled()` (3957–3962)
**入口**: `bmgr_ops.bmgr_query_is_mld_wdev`
```
get_bss_entry_by_netdev(pNetDev) → BMGR_VALID_MLO_BSS_ENTRY(entry)
```

### 1.5 `bss_mngr_con_query_is_in_mlo_csa()` (3964–4004)
**入口**: `bmgr_ops.bmgr_query_is_in_mlo_csa`
```
get_bss_entry_by_netdev(pNetDev)
  ├── BMGR_VALID_BSS_ENTRY → 失败返回 FALSE
  ├── BMGR_VALID_MLO_BSS_ENTRY → 非 MLD 返回 FALSE
  └── 遍历所有 BSS_MNGR_ENTRY_CNT
        ├── 跳过非 MLD 条目
        ├── RtmpOsGetNetDevWdev → wdev->pDot11_H
        └── pDot11h->csa_ap_bitmap != 0 → TRUE
```
**有源码**: `RtmpOsGetNetDevWdev()` — OS 抽象层

### 1.6 `bss_mngr_con_query_netdev_by_band()` (4006–4042)
**入口**: `bmgr_ops.bmgr_query_netdev_by_band`
```
遍历 BSS_MNGR_ENTRY_CNT
  ├── 跳过无效 entry
  ├── BAND_24G: !WMODE_CAP_6G && channel ≤ 14
  ├── BAND_5G: !WMODE_CAP_6G && channel > 14
  └── BAND_6G: WMODE_CAP_6G
```

### 1.7 `bss_mngr_con_mld_query_netdev_by_link()` (4044–4074)
**入口**: `bmgr_ops.bmgr_mld_query_netdev_by_link`
**条件编译**: `#ifdef DOT11_EHT_BE`
```
BMGR_VALID_MLD_GRP_IDX → GET_MLD_BY_GRP_IDX → BMGR_VALID_MLO_DEV
  → mld->bss_idx_mld[link_id] → GET_BSS_ENTRY_BY_IDX → entry->pNetDev
```

---

## 2. MLD 信息查询函数群（4076–4465）

### 2.1 `bss_mngr_con_bss_lookup()` (4076–4093) — 内部 static
```
遍历 BSS_MNGR_ENTRY_CNT
  ├── GET_BSS_ENTRY_BY_IDX(i)
  ├── BMGR_VALID_BSS_ENTRY 校验
  └── MAC_ADDR_EQUAL(entry->entry_info.bssid, link_addr) → 返回 entry
```
**关键变量**: `entry->entry_info.bssid`

### 2.2 `bss_mngr_con_mld_lookup()` (4096–4112) — 内部 static
**条件编译**: `#ifdef DOT11_EHT_BE`
```
遍历 BMGR_MAX_MLD_GRP_CNT
  ├── GET_MLD_BY_GRP_IDX(i)
  ├── BMGR_VALID_MLO_DEV 校验
  └── MAC_ADDR_EQUAL(mld->mld_addr, mld_addr) → 返回 mld
```

### 2.3 `bss_mngr_con_mld_conn_query()` (4114–4146) — 内部 static
```
BMGR_VALID_MLD_GRP_IDX → GET_MLD_BY_GRP_IDX → BMGR_VALID_MLO_DEV
  └── 遍历 BMGR_VALID_MLD_STA(i)
        ├── GET_MLD_STA_BY_IDX(i)
        ├── mld_sta->valid && mld_sta->mld_grp_idx == mld_grp_idx
        └── 填充 query_mld_sta (aid, mld_addr)
```

### 2.4 `get_bss_idx_by_requested_dot11be_mld_id()` (4148–4167) — 内部 static
```
遍历 BSS_MNGR_ENTRY_CNT
  ├── BMGR_VALID_MLO_BSS_ENTRY
  ├── link_id == entry->link_id
  ├── bss_idx_tx == entry->bss_idx_tx
  └── dot11be_mld_id == requested → 返回 bss_idx
```

### 2.5 `bss_mngr_con_query_mld_info()` (4169–4465)
**入口**: `bmgr_ops.bmgr_query_mld_info`
**条件编译**: `#ifdef DOT11_EHT_BE`

```
[第一层 switch(query_type)]
  ├── BMGR_QUERY_MLD:
  │     bss_mngr_con_mld_lookup → mld->mld_grp, mld_type, link_cnt
  │
  ├── BMGR_QUERY_BSSID_ML_INFO:
  │     MAC_ADDR_EQUAL(bssid, ZERO_MAC_ADDR) ? goto end
  │     bss_mngr_con_bss_lookup → BMGR_VALID_MLO_BSS_ENTRY
  │       → entry->mld_ptr → link_cnt, link_id, mld_addr
  │
  ├── BMGR_QUERY_MLD_CONN:
  │     bss_mngr_con_mld_conn_query(mld_conn)
  │
  └── default: break

[entry = get_bss_entry_by_netdev(pNetDev)]
[第二层 switch(query_type)]
  ├── BMGR_QUERY_ML_AP_BASIC:
  │     mld_ptr → mld_grp, link_cnt, link_id, addr, bmc_bss_idx
  │
  ├── BMGR_QUERY_ML_IE_BCN:
  │     entry->mld_cmm.buf → NdisMoveMemory
  │     build_multi_link_appl_elem_per_sta_pf(entry, ...)  ← bss_mngr_element.c
  │     IE 分片检查: event_ops->bmgr_event_ie_fragment   ← 有源码
  │
  ├── BMGR_QUERY_ML_IE_AUTH_RSP:
  │     bss_idx_mld_inited(entry)
  │     build_multi_link_ie(entry, ..., BMGR_MLD_AUTH_COMMON)  ← bss_mngr_element.c
  │
  ├── BMGR_QUERY_ML_IE_PROBE_RSP:
  │     parse_multi_link_ie(ml_ie)  ← bss_mngr_element.c
  │     ├── is_ml_probe → build_multi_link_probe_rsp_complete_per_sta_pf
  │     └── else → build_multi_link_appl_elem_per_sta_pf
  │     IE 分片检查
  │     [ML Probe with MLD_ID]: 附加 txBSS 的 ML IE
  │
  ├── BMGR_QUERY_ML_IE_ASSOC_RSP:
  │     build_multi_link_ie(entry, ..., BMGR_MLD_ASSOC_RSP_COMPLETE_PROFILE)
  │
  ├── BMGR_QUERY_ML_STA:
  │     BMGR_VALID_MLD_STA → GET_MLD_STA_BY_IDX → aid, mld_addr
  │
  ├── BMGR_QUERY_ML_PARSING_IE:
  │     parse_multi_link_ie(ml_ie, frag_info, ml_info)  ← bss_mngr_element.c
  │
  └── default: ret = NDIS_STATUS_INVALID_DATA
```
**异常路径**: entry 为空 → `goto end` → `os_free_mem(ml_info)` → 返回 `FAILURE`
**有源码**: `event_ops->bmgr_event_ie_fragment()` — IE 分片处理

---

## 3. TID-to-Link/Traffic IE 查询（4467–4501）

### 3.1 `bss_mngr_con_query_tid_to_link_map_ie()` (4467–4483)
**入口**: `bmgr_ops.bmgr_query_tid_to_link_info`
```
get_bss_entry_by_netdev → entry->tid2lnk.buf → NdisMoveMemory
```

### 3.2 `bss_mngr_con_query_multi_link_traffic_ie()` (4485–4501)
**入口**: `bmgr_ops.bmgr_query_multi_link_traffic_ie`
```
仅校验 entry 非空，返回 SUCCESS，f_len=0 （当前未实现）
```

---

## 4. MLD STA 连接管理（4503–4971）

### 4.1 `bss_mngr_con_add_mld_sta()` (4504–4654)
**入口**: 内部调用（被 `bss_mngr_con_mld_conn_req` 调用）
**条件编译**: `#ifdef DOT11_EHT_BE`

```
BMGR_VALID_MLO_DEV 校验
os_zero_mem(&add_sta)
  ↓
[构建 link info]
遍历 BSS_MNGR_MAX_BAND_NUM
  ├── mld->bss_idx_mld[link] → GET_BSS_ENTRY_BY_IDX
  ├── bmgr_sta->mld_link[link].active
  ├── is_setup_link (bss_idx_setup 匹配)
  ├── COPY_MAC_ADDR(sta_addr), tid_map, str_bmap
  └── total_link_cnt++
  ↓
[1. 插入 setup link]
遍历 link，找到 is_setup_link 的 link
  └── event_ops->bmgr_event_mld_add_sta(mld_entry->pNetDev, &add_sta)  ← **有源码**
        ├── 成功: priv_ptr 保存返回值
        └── 失败: active=FALSE, goto err
  ↓
[2. 插入 active link（非 setup）]
遍历 link
  ├── 跳过 is_setup_link
  └── event_ops->bmgr_event_mld_add_sta(...)  ← **有源码**
  ↓
at2lm_update_peer_mld_t2lm_at_assoc(mld, bmgr_sta)  ← **T2LM 子系统边界**
```
**锁**: 无（调用方 `bss_mngr_con_mld_conn_req` 持有 `bss_mngr.op_mutex`）
**异常路径**: gem5 多级 goto err → 返回 FAILURE
**有源码**: `bmgr_event_mld_add_sta` — 向低层驱动添加 STA

### 4.2 `mld_conn_sanity()` (4657–4701) — 内部 static
```
BMGR_VALID_MLO_DEV && mlo_en
  ├── 填充 bmgr_sta 基本信息 (valid, bss_idx_setup, mld_grp_idx, mld_addr)
  └── 遍历 BSS_MNGR_MAX_BAND_NUM
        ├── ml_info->link[i].active
        ├── mld->bss_idx_mld[i] (有效则 active/requested = TRUE)
        └── COPY_MAC_ADDR(link_addr)
```

### 4.3 `mld_assign_peer_str_bitmap()` (4704–4732) — 内部 static
```
遍历 sta_link
  ├── 默认 str_bmap = 全1（所有 link 可 STR）
  └── 非 setup link:
        ├── ml_info->link[sta_link].nstr_bmap 检查
        └── NSTR pair → 清除对应 bit
```

### 4.4 `bss_mngr_con_mld_bss_linkup()` (4734–4757)
**入口**: `bmgr_ops.bmgr_mld_bss_linkup`
```
get_bss_entry_by_netdev → BMGR_VALID_MLO_BSS_ENTRY
  → bss_mngr_con_mld_get_tsf_offset(mlo_dev)   ← 段1:2305
```

### 4.5 `bss_mngr_con_mld_bss_linkdown()` (4759–4781)
**入口**: `bmgr_ops.bmgr_mld_bss_linkdown`
```
与 linkup 逻辑相同: get_tsf_offset
```

### 4.6 `bss_mngr_con_mld_bmc_sn_qry()` (4783–4836)
**入口**: `bmgr_ops.bmgr_mld_bmc_sn_qry`
```
get_bss_entry_by_netdev → BMGR_VALID_MLO_BSS_ENTRY
  ├── *mld = 1
  ├── entry->bss_idx == mlo_dev->bmc_bss_idx
  │     ├── *agent_bss = 1
  │     ├── atomic_read(&mlo_dev->bmc_sn)
  │     ├── 填充 if_dev_list
  │     └── atomic_inc(&mlo_dev->bmc_sn) (溢出时回 0)
  └── else: *agent_bss = 0
```
**关键变量**: `mlo_dev->bmc_sn` (atomic_t), `bmc_bss_idx`

### 4.7 `bss_mngr_con_mld_conn_req()` (4838–4971)
**入口**: `bmgr_ops.bmgr_mld_conn_req`

```
get_bss_entry_by_netdev
  ├── BMGR_VALID_MLO_BSS_ENTRY 校验
  ├── BMGR_VALID_MLO_DEV 校验
  ├── parse_tid_to_link_map_ie(t2l_ie, &t2l_info)  ← bss_mngr_element.c
  └── [ML IE 处理]
        ├── os_alloc_mem → parse_multi_link_ie  ← bss_mngr_element.c
        ├── mutex_lock(&bss_mngr.op_mutex)       ← **行 4897**
        ├── mld_sta_acquire(mld_addr, req_type, link_addr)  ← **段1:284**
        │     └── 成功 → BMGR_VALID_MLD_STA → GET_MLD_STA_BY_IDX
        │           └── mutex_unlock (行 4956)
        ├── mld_conn_sanity(entry, ml_info, bmgr_sta)
        │     └── 成功:
        │           ├── setup link active/requested = TRUE
        │           ├── aid = mld_sta_idx + START_MLD_STA_AID
        │           ├── BAOriTID = BARecTID = 0
        │           ├── eml_caps/mld_caps/emlsr_sup 保存
        │           ├── mld_assign_peer_str_bitmap()
        │           └── bss_mngr_con_add_mld_sta(entry, bmgr_sta)  ← **4.1**
        │                 ├── 成功 → OK
        │                 └── 失败 → mutex_lock → mld_sta_release → mutex_unlock → goto end
        └── 失败 → mutex_lock → mld_sta_release → mutex_unlock → goto end
```
**锁**: `bss_mngr.op_mutex` (行 4897 lock, 行 4956 unlock)，保护 `mld_sta_acquire` 的并发访问
**异常路径**: goto end → `os_free_mem(ml_info)` → 返回 `ret`
**关键变量**: `bmgr_sta->aid`, `bmgr_sta->BAOriTID/BARecTID`, `eml_caps`

---

## 5. MLD 连接激活（4973–5040）

### 5.1 `bss_mngr_con_mld_conn_act()` (4973–5040)
**入口**: `bmgr_ops.bmgr_mld_conn_act`

```
get_bss_entry_by_netdev
  ├── BMGR_VALID_MLD_STA(mld_sta_idx) → GET_MLD_STA_BY_IDX
  ├── BMGR_VALID_MLO_DEV 校验
  └── 遍历 BSS_MNGR_MAX_BAND_NUM
        ├── BMGR_VALID_BSS_IDX → GET_BSS_ENTRY_BY_IDX
        ├── add_link.active = mld_link[link].active
        ├── event_ops = bmgr_event_ops_get()
        └── event_ops->bmgr_event_mld_conn_act(mld_entry->pNetDev, &add_link)  ← **有源码**
```
**有源码**: `bmgr_event_mld_conn_act` — 激活连接

---

## 6. MLD 断开管理（5041–5231）

### 6.1 `bss_mngr_con_mld_disconn_all_mld_sta()` (5049–5088)
**入口**: `bmgr_ops.bmgr_mld_disconn_op` (间接，通过 `MLD_DISC_OP_DEL_STA_N_ACT`)
```
event_ops = bmgr_event_ops_get()
遍历 BMGR_VALID_MLD_STA(i)
  ├── mld_sta->mld_grp_idx == mld_grp
  └── 遍历 active link
        ├── COPY_MAC_ADDR(del_link.sta_addr, mld_link->link_addr)
        ├── del_link.priv_ptr = mld_link->priv_ptr
        └── event_ops->bmgr_event_mld_disconn_mld_sta(&del_link)  ← **有源码**
```
**有源码**: `bmgr_event_mld_disconn_mld_sta`

### 6.2 `bss_mngr_con_del_mld_sta_link()` (5091–5146) — 内部 static
```
switch(op)
  ├── MLD_DISC_OP_ACT_ONLY:
  │     event_ops->bmgr_event_mld_disconn_act(&del_link)  ← **有源码**
  ├── MLD_DISC_OP_DEL_STA_N_ACT / MLD_DISC_OP_DEL_STA_LINK:
  │     event_ops->bmgr_event_mld_del_sta(&del_link)  ← **有源码**
  │     ├── 成功: priv_ptr=NULL, active=FALSE
  │     └── 失败: 记录错误
  └── default: 记录错误
```

### 6.3 `bss_mngr_con_del_mld_sta()` (5149–5183)
```
遍历 BSS_MNGR_MAX_BAND_NUM
  ├── mld_link->active → bss_mngr_con_del_mld_sta_link()
  └── 非 active 但有 priv_ptr → 同样释放
```

### 6.4 `bss_mngr_con_mld_disconn_op()` (5185–5231)
**入口**: `bmgr_ops.bmgr_mld_disconn_op`
```
switch(op)
  ├── ACT_ONLY / DEL_STA_N_ACT:
  │     bss_mngr_con_del_mld_sta(bmgr_sta, op)
  │     └── DEL_STA_N_ACT 成功后:
  │           mutex_lock → mld_sta_release → mutex_unlock
  ├── DEL_STA_LINK:
  │     bss_mngr_con_del_mld_sta_link(&bmgr_sta->mld_link[entry->link_id], op)
  └── default: 错误日志
```

---

## 7. MLD STA Profile 管理（5232–5531）

### 7.1 `bss_mngr_con_mld_add_sta_profile()` (5233–5319)
**入口**: `bmgr_ops.bmgr_mld_add_sta_profile`
```
switch(frame_mld_type)
  ├── BMGR_MLD_PROBE_RSP_COMPLETE_PROFILE:
  │     sta_pf = &entry->ml_probe_rsp_sta_pf[link_id]  (自条目的 Per-STA Profile)
  ├── BMGR_MLD_PROBE_RSP_PARTIAL_PROFILE: TODO
  ├── BMGR_MLD_ASSOC_RSP_COMPLETE_PROFILE:
  │     sta_pf = &bmgr_sta->mld_link[link_id].assoc_rsp_sta_profile  (对端条目的 Profile)
  ├── BMGR_MLD_APPL_ELEM_STA_PROFILE:
  │     mld_add_appl_elem(entry, buf, buf_len)  ← 段1:468
  │     return
  └── default: 丢弃
[拷贝]: os_alloc_mem → NdisMoveMemory → sta_pf->len = buf_len
```

### 7.2 `bss_mngr_con_mld_remove_sta_profile()` (5322–5344)
**入口**: `bmgr_ops.bmgr_mld_remove_sta_profile`
```
frame_mld_type == BMGR_MLD_APPL_ELEM_STA_PROFILE && id_arr_len == 0
  → mld_remove_appl_elem(entry)  ← 段1:579 → return TRUE
  else → return FALSE (TBD)
```

### 7.3 `bss_mngr_con_sync_ml_probe_rsp_per_sta_profile()` (5346–5531)
**入口**: `bmgr_ops.bmgr_mld_sync_ml_probe_rsp_per_sta_profile`

```
get_bss_entry_by_netdev → BMGR_VALID_MLO_DEV 校验
  ↓
[step 1: 查询所有 link 的 Probe Response 帧]
遍历 BSS_MNGR_MAX_BAND_NUM
  ├── mld->bss_idx_mld[link] → GET_BSS_ENTRY_BY_IDX
  ├── #ifdef DOT11V_MBSSID_SUPPORT: 非 tx BSSID 替换为 tx BSSID
  └── event_ops->bmgr_event_mld_query_probe_rsp_frame(repting_entry->pNetDev, &rsp_frm[link])  ← **有源码**
  ↓
[step 2: 构建 Per-STA Profile]
遍历 repted_link
  └── 遍历 repting_link (repted != repting)
        ├── os_alloc_mem 分配 per_sta_pf->buf
        ├── event_ops->bmgr_event_mld_form_ml_probe_rsp_sta_pf(...)  ← **有源码**
        ├── mutex_lock(&bss_mngr.op_mutex) (仅非中断上下文)
        ├── build_multi_link_per_sta_profile(...)  ← bss_mngr_element.c
        ├── per_sta_pf->len = pos - f_buf
        └── mutex_unlock (if locked)
  ↓
[清理]: MlmeFreeMemory(rsp_frm[link].buf)
```
**锁**: `bss_mngr.op_mutex` (行 5496-5513)
**有源码**: `bmgr_event_mld_query_probe_rsp_frame`, `bmgr_event_mld_form_ml_probe_rsp_sta_pf`

---

## 8. BA 资源管理（5532–5909）

### 8.1 `bss_mngr_con_mld_ba_ori_setup()` (5533–5577)
**入口**: `bmgr_ops.bmgr_mld_ba_ori_setup`
```
BMGR_VALID_MLD_STA → GET_MLD_STA_BY_IDX
  ├── BMGR_VALID_MLO_DEV 校验
  ├── link = entry->link_id → mld_link[link]
  └── event_ops->bmgr_event_mld_ba_ori_setup(entry->pNetDev, &ba_info)  ← **有源码**
```

### 8.2 `bss_mngr_con_mld_ba_resrc_ori_add()` (5579–5630)
**入口**: `bmgr_ops.bmgr_mld_ba_resrc_ori_add`
```
event_ops->bmgr_event_mld_ba_resrc_ori_add(...)  ← **有源码**
bmgr_sta->BAOriTID |= (1 << TID)
```

### 8.3 `bss_mngr_con_mld_ba_resrc_rec_add()` (5632–5683)
**入口**: `bmgr_ops.bmgr_mld_ba_resrc_rec_add`
```
event_ops->bmgr_event_mld_ba_resrc_rec_add(...)  ← **有源码**
bmgr_sta->BARecTID |= (1 << TID)
```

### 8.4 `bss_mngr_con_mld_ba_resrc_ori_del()` (5685–5730)
**入口**: `bmgr_ops.bmgr_mld_ba_resrc_ori_del`
```
event_ops->bmgr_event_mld_ba_resrc_ori_del(...)  ← **有源码**
bmgr_sta->BAOriTID &= ~(1 << TID)
```

### 8.5 `bss_mngr_con_mld_ba_resrc_rec_del()` (5732–5777)
**入口**: `bmgr_ops.bmgr_mld_ba_resrc_rec_del`
```
event_ops->bmgr_event_mld_ba_resrc_rec_del(...)  ← **有源码**
bmgr_sta->BARecTID &= ~(1 << TID)
```

### 8.6 `bss_mngr_con_mld_ba_add_to_asic()` (5779–5844)
**入口**: `bmgr_ops.bmgr_mld_ba_add_to_asic`
```
遍历 BSS_MNGR_MAX_BAND_NUM
  ├── mld_entry->tid_map & (1 << TID)  (TID-to-Link 映射检查)
  ├── mld_link->active
  └── event_ops->bmgr_event_mld_ba_add_to_asic(mld_entry->pNetDev, &ba_info)  ← **有源码**
```

### 8.7 `bss_mngr_con_mld_ba_del_from_asic()` (5846–5909)
**入口**: `bmgr_ops.bmgr_mld_ba_del_from_asic`
```
与 ba_add_to_asic 结构对称，调用 event_ops->bmgr_event_mld_ba_del_from_asic  ← **有源码**
```

---

## 9. TWT 管理（5911–6502）

### 9.1 `bss_mngr_con_twt_agg_timeout_fun()` (5911–5935) — workqueue handler
```
OS_SEM_LOCK(&mlo_twt->lock)
  list_for_each_entry_safe
    ├── temp_priv->mld_sta_idx == mlo_twt->mld_sta_idx
    ├── list_del → os_free_mem
    └── del_cnt++
OS_SEM_UNLOCK(&mlo_twt->lock)
```
**锁**: `mlo_twt->lock` (信号量)

### 9.2 `bss_mngr_con_twt_agg_timer_cancel()` (5937–5946) — 内部 static
```
RTMPCancelTimer → RTMPReleaseTimer
```

### 9.3 `bss_mngr_con_twt_agg_timeout_exec()` (5948–5966) — timer callback
```
INIT_WORK → schedule_work(bss_mngr_con_twt_agg_timeout_fun)
```
**宏展开**: `DECLARE_TIMER_FUNCTION` / `BUILD_TIMER_FUNCTION` (行 5968-5969)

### 9.4 `bss_mngr_con_mld_twt_action_frm_forward()` (5971–6026)
**入口**: `bmgr_ops.bmgr_mld_forward_action_to_link`
```
get_bss_entry_by_netdev → BMGR_VALID_MLO_DEV
  ↓
遍历 BSS_MNGR_MAX_BAND_NUM
  ├── MAC_ADDR_EQUAL(bssid, hdr->Addr3)  ← A3 寻址 BSSID
  ├── RtmpOsGetNetDevWdev → ad
  ├── MacTableLookup2(ad, hdr->Addr2, wdev)  ← 闭源: MAC 表查找
  └── event_ops->bmgr_event_mld_twt_action_frm_forward(elem, peer_entry)  ← **有源码**
```
**有源码**: `MacTableLookup2`, `bmgr_event_mld_twt_action_frm_forward`

### 9.5 `action_frame_breakdown_with_linkid()` (6028–6123) — 内部 static
```
GET_TWT_CTRL_LINKID_BITMAP_PRESENT 校验
ffs(linkid_bitmap) → 第一个 link ID
  ├── mld_link[linkid]->priv_ptr(peer_entry) 校验
  ├── MAC_ADDR_EQUAL(peer_entry->Addr, link_addr) 校验
  ├── BMGR_VALID_MLO_DEV → bss_idx_mld[linkid]
  ├── GET_BSS_ENTRY_BY_IDX → link_id 匹配校验
  └── event_ops->bmgr_event_mld_twt_action_frm_breadown(...)  ← **有源码**
```

### 9.6 `bss_mngr_con_mld_twt_action_frm_breadown()` (6125–6229)
**入口**: `bmgr_ops.bmgr_mld_breakdown_action_frame`
```
BMGR_VALID_MLD_STA → GET_MLD_STA_BY_IDX
  ↓
[找到 action_linkid]: 遍历 link，匹配 hdr->Addr2
  ↓
[解析所有 TWT IE]: 遍历 elem 中的 IE
  ├── 收集 all_linkid_bitmap
  └── 每个 IE 调用 action_frame_breakdown_with_linkid()
  ↓
[启动聚合定时器]:
  RTMPInitTimer(ad, timer, bss_mngr_con_twt_agg_timeout_exec, mlo_twt, FALSE)
  RTMPSetTimer(timer, TWT_ACT_FTM_AGG_TIME)  ← 500ms
```

### 9.7 `bss_mngr_con_mld_twt_action_frm_agg()` (6231–6433)
**入口**: `bmgr_ops.bmgr_mld_aggregate_action_frame`
**N→1 聚合**:
```
os_alloc_mem → 保存到 breakdown_action_frame_list
OS_SEM_LOCK(&mlo_twt->lock)
  list_add_tail → 检查 all_arrive
  if all_arrive:
    ├── GET_MLD_STA_BY_IDX 校验
    ├── MlmeAllocateMemory(out_buffer)
    ├── 遍历 list: 聚合所有 link 的 TWT IE
    │     ├── MakeOutgoingFrame(802.11 hdr + TWT IE)
    │     ├── all_linkid_bitmap 全部到达时:
    │     │     ├── bss_mngr_con_twt_agg_timer_cancel()
    │     │     └── event_ops->bmgr_event_mld_twt_action_frm_agg(...)  ← **有源码**
    │     └── os_free_mem(temp_element)
    └── MlmeFreeMemory(out_buffer)
OS_SEM_UNLOCK(&mlo_twt->lock)
```
**锁**: `mlo_twt->lock` (信号量)
**定时器**: agg_action_frame_timer (500ms 超时)

### 9.8 `bss_mngr_con_mld_twt_wait_ack_inform()` (6435–6502)
**入口**: `bmgr_ops.bmgr_mld_twt_wait_ack_inform`
```
[action link 优先]:
  event_ops->bmgr_event_mld_twt_wait_ack_inform(peer_entry->wdev->if_dev, peer_entry, wait_ack_sts)
↓
[非 action link]:
  遍历其他 link，event_ops->bmgr_event_mld_twt_wait_ack_inform(...)
```

---

## 10. MWDS 同步（6504–6555）
**条件编译**: `#ifdef MWDS`

### 10.1 `bss_mngr_con_mwds_cap_sync()` (6505–6554)
**入口**: `bmgr_ops.bmgr_mld_mwds_cap_sync`
```
[MLD 模式]:
  ├── 遍历 mld->bss_idx_mld 所有 link
  └── event_ops->bmgr_event_mld_mwds_enable(peer_entry->pNetDev, enable)  ← **有源码**
[非 MLD 模式]:
  └── event_ops->bmgr_event_mld_mwds_enable(pNetDev, enable)  ← **有源码**
```

---

## 11. Critical Update（6557–6736）

### 11.1 `bss_mngr_con_mld_critical_update()` (6557–6736)
**入口**: `bmgr_ops.bmgr_mld_critical_update_trigger`

```
get_bss_entry_by_netdev → BMGR_VALID_MLO_BSS_ENTRY 校验
  ↓
[step 1: 递增 bss_chg_cnt（按 scope）]
switch(upd_scope)
  ├── BMGR_CRITICAL_UPDATE_ALL:
  │     遍历同 band 所有 IOB BSS
  │       ├── iob_entry->bss_chg_cnt = (bss_chg_cnt + 1) % 256
  │       ├── 255 保护 → 回 0
  │       └── bss_mngr_con_sync_ie(iob_entry)  ← 段1:1286
  ├── BMGR_CRITICAL_UPDATE_SINGLE:
  │     entry->bss_chg_cnt → bss_mngr_con_sync_ie(entry)
  ├── BMGR_CRITICAL_UPDATE_MLD_CUF: 仅记录
  └── default: 返回
  ↓
[step 2: 准备 BSS bitmap]
遍历 link + updated_entry
  ├── BMGR_VALID_MLO_DEV
  ├── IS_DEV_TYPE_W_BCN(dev_type) → mbss.crit_upd_bitmap |= BIT(0)
  └── 非 tx BSSID → 委托 tx_entry 存储 bitmap
  ↓
[step 3: 更新 beacon（触发 link）]
遍历同 link_id 的 BSS
  ├── 有 crit_upd_bitmap 的 tx entry
  └── event_ops->bmgr_event_mld_critical_update_bcn(peer_entry->pNetDev, &crit_upd_info, reason)
      ← **有源码**
  ↓
[step 4: 更新 beacon（其他 link）]
遍历不同 link_id 的 BSS
  └── event_ops->bmgr_event_mld_critical_update_bcn(...)  ← **有源码**
```
**条件编译**: `BCN_REASON_EQUAL(reason, BCN_UPDATE_CSA)` 时 `bypass_bcn_seq_bmap = bitmap`
**关键变量**: `bss_chg_cnt`, `crit_upd_bitmap`

---

## 12. Critical Update Op Lock（6738–6927）

### 12.1 `bss_mngr_con_mld_critical_update_op_lock()` (6738–6927)
**入口**: `bmgr_ops.bmgr_mld_critical_update_op_lock`

```
[BMGR_BPCC_OP_GET_LOCK_ALL]:
  遍历同 band 所有 IOB BSS，收集到 updated_entry[]
  ↓
mld_traversal:
  [BMGR_BPCC_OP_GET_LOCK / GET_LOCK_ALL]:
    初始化 need_to_lock
    ├── IS_DEV_TYPE_11V: 替换为 tx entry (11vt)
    ├── 逐 link 获取 BPCC 锁:
    │     event_ops->bmgr_event_mld_critical_update_op_lock(pNetDev, GET_LOCK, mld_id)
    │     ├── 全部成功 → RESET_LOCK_TIMER
    │     └── 任一失败 → RELEASE_LOCK 所有已获取的锁
    └── GET_LOCK_ALL → 递归 mld_traversal 直到全部处理
  [BMGR_BPCC_OP_RELEASE_LOCK]:
    遍历所有 link → event_ops->...RELEASE_LOCK
  [BMGR_BPCC_OP_MLD_ID_LOG_ON/OFF]:
    遍历所有 link → 同步 MLD ID 日志
```
**锁边界**: 通过 event_ops 回调进行跨 band 的 BPCC 信号量获取/释放
**条件编译**: 无

---

## 13. EML 操作更新（6929–7014）

### 13.1 `bss_mngr_con_mld_eml_op_update()` (6929–7014)
**入口**: `bmgr_ops.bmgr_mld_eml_op_update`
```
BMGR_VALID_MLD_STA → GET_MLD_STA_BY_IDX
BMGR_VALID_MLO_BSS_ENTRY 校验
  ├── bmgr_sta->emlsr_sup 检查
  ├── mld->attr.eml_caps.emlsr_supp 检查
  ├── [EMLSR 启用]: 校验 eml_link_bmap 中每个 link 的合法性
  ├── [EMLSR 禁用]: eml_link_bmap = 0
  ├── 更新 bmgr_sta->emlsr_en, emlsr_link_bmap
  └── event_ops->bmgr_event_mld_eml_op_update(entry->pNetDev, eml_op)  ← **有源码**
```
**条件编译**: 无

---

## 14. Tx Link 推荐（7016–7147）

### 14.1 `mld_link_recomm_sanity()` (7016–7076) — 内部 static
```
BMGR_VALID_MLD_GRP_IDX 校验
遍历推荐 STA info
  ├── BMGR_VALID_MLD_STA 校验
  ├── bmgr_sta->valid && mld_grp_idx 匹配
  ├── 清除非 active link 的 recommend bits
  └── 校验后 recommend_links 非空
```

### 14.2 `bss_mngr_con_mld_tx_link_recomm()` (7082–7147)
**入口**: `bmgr_ops.bmgr_mld_tx_link_recomm`
```
mld_link_recomm_sanity(mld_grp_idx, link_recomm)
  ↓
os_alloc_mem(1024 bytes)
  ├── build_aid_bitmap_ie(link_recomm, pos)  ← bss_mngr_element.c
  ├── build_link_recomm_multi_link_traffic_ie(link_recomm, pos)  ← bss_mngr_element.c
  ↓
遍历 tx_link_bmap 指定的 link
  ├── mld->bss_idx_mld[link] → GET_BSS_ENTRY_BY_IDX
  └── event_ops->bmgr_event_mld_tx_link_recomm(entry->pNetDev, reason_code, f_buf, buf_len)  ← **有源码**
err: os_free_mem(f_buf)
```

---

## 15. PRE_CFG 支持（7149–7307）
**条件编译**: `#ifdef PRE_CFG_SUPPORT` + `#ifdef DOT11_EHT_BE`

### 15.1 `pre_cfg_mld_sta_add()` (7150–7184)
```
mld_sta_acquire(ml_info->mld_addr, SUBTYPE_AUTH, setup_link_addr)  ← 段1:284
  ├── BMGR_VALID_MLO_BSS_ENTRY && BMGR_VALID_MLD_STA
  ├── mld_conn_sanity(bss_entry, ml_info, bmgr_sta)  ← 4.2
  ├── bmgr_sta->aid = mld_sta_idx + START_MLD_STA_AID
  ├── BAOriTID = BARecTID = 0
  ├── str_bmap 所有 link = 7
  ├── eml_caps=0x1, emlsr_sup=0x1
  └── bss_mngr_con_add_mld_sta(bss_entry, bmgr_sta)  ← 4.1
```

### 15.2 `pre_cfg_mld_ap_add()` (7187–7305) — APCLI 模式
**条件编译**: `#ifdef APCLI_SUPPORT`
```
get_sta_mld_link_by_wdev(mld, wdev)  ← 闭源
  ├── sta_mld_disconn_req(wdev) (如已有连接)
  ├── 填充 peer MLD info
  ├── 先插入 setup link: sta_mld_insert_link(...)  ← 闭源
  ├── 再插入其他 link: sta_mld_insert_link(...)  ← 闭源
  ├── 遍历 MLD_LINK_MAX:
  │     ├── get_mld_entry_by_mac / create_mld_entry  ← 闭源: MLD 表操作
  │     ├── spin_lock_bh(&mld_entry_ctrl->mld_entry_lock) (行 7269)
  │     ├── hlist_replace_rcu / hlist_add_head_rcu
  │     ├── spin_unlock_bh
  │     ├── fill_peer_mlo_info(...)  ← 闭源
  │     └── bss_mngr_peer_integrity_check(pEntry)  ← bss_mngr_main.c
  └── mld->peer_mld.valid = 1
```
**锁**: `spin_lock_bh(&mld_entry_ctrl->mld_entry_lock)` — RCU + spinlock
**有源码**: `sta_mld_insert_link`, `get_mld_entry_by_mac`, `create_mld_entry`, `update_mld_entry_apcli`, `fill_peer_mlo_info`

---

## 16. `bmgr_ops` 操作表（7311–7372）

```c
struct bss_mngr_ops bmgr_ops = {
    .bmgr_init                          = bss_mngr_con_init,               // 段1
    .bmgr_deinit                        = bss_mngr_con_deinit,             // 段1
    .bmgr_bss_reg                       = bss_mngr_con_dev_reg,            // 段1
    .bmgr_bss_dereg                     = bss_mngr_con_dev_dereg,          // 段1
    .bmgr_bss_update                    = bss_mngr_con_dev_update,         // 段1
    .bmgr_show_info                     = bss_mngr_con_info_show,          // 段1
    .bmgr_ie_update                     = bss_mngr_con_ie_update,          // 段1
    .bmgr_sync_bcn_update               = bss_mngr_con_sync_bcn_update,    // 段1
    .bmgr_mld_get_pad_by_band_idx       = bss_mngr_get_pad_by_band_idx,    // 段1
    .bmgr_query_mbss_info               = bss_mngr_con_query_mbss_ie,      // 段2:1.1
    .bmgr_query_rnr_info                = bss_mngr_con_query_rnr_ie,       // 段2:1.2
    .bmgr_query_is_repted_ssid          = bss_mngr_con_query_is_repted_ssid,// 段2:1.3
    .bmgr_query_is_mld_wdev             = bss_mngr_con_query_is_mld_enabled,// 段2:1.4
    .bmgr_query_is_in_mlo_csa           = bss_mngr_con_query_is_in_mlo_csa,// 段2:1.5
    .bmgr_update_oob_6g_disc            = bss_mngr_con_update_oob_6g_disc, // 段1:3079
    .bmgr_query_netdev_by_band          = bss_mngr_con_query_netdev_by_band,// 段2:1.6
    // DOT11_EHT_BE 以下:
    .bmgr_mld_group_create              = bss_mngr_con_mld_group_create,     // 段1
    .bmgr_mld_group_destroy             = bss_mngr_con_mld_group_destroy,    // 段1
    .bmgr_mld_group_attr_set            = bss_mngr_con_mld_group_attr_set,   // 段1
    .bmgr_mld_group_add_link            = bss_mngr_con_mld_group_add_link,   // 段1
    .bmgr_mld_group_del_link            = bss_mngr_con_mld_group_del_link,   // 段1
    .bmgr_query_mld_info                = bss_mngr_con_query_mld_info,       // 段2:2.5
    .bmgr_query_tid_to_link_info        = bss_mngr_con_query_tid_to_link_map_ie, // 段2:3.1
    .bmgr_query_multi_link_traffic_ie   = bss_mngr_con_query_multi_link_traffic_ie, // 段2:3.2
    .bmgr_mld_reconfig_ie_op            = bss_mngr_con_mld_reconfig_ie_op,   // 段1:2658
    .bmgr_mld_query_netdev_by_link      = bss_mngr_con_mld_query_netdev_by_link, // 段2:1.7
    .bmgr_mld_conn_req                  = bss_mngr_con_mld_conn_req,         // 段2:4.7
    .bmgr_mld_conn_act                  = bss_mngr_con_mld_conn_act,         // 段2:5.1
    .bmgr_mld_disconn_op                = bss_mngr_con_mld_disconn_op,       // 段2:6.4
    .bmgr_mld_add_sta_profile           = bss_mngr_con_mld_add_sta_profile,  // 段2:7.1
    .bmgr_mld_remove_sta_profile        = bss_mngr_con_mld_remove_sta_profile, // 段2:7.2
    .bmgr_mld_sync_ml_probe_rsp_per_sta_profile = bss_mngr_con_sync_ml_probe_rsp_per_sta_profile, // 段2:7.3
    .bmgr_mld_ba_ori_setup             = bss_mngr_con_mld_ba_ori_setup,     // 段2:8.1
    .bmgr_mld_ba_resrc_ori_add         = bss_mngr_con_mld_ba_resrc_ori_add, // 段2:8.2
    .bmgr_mld_ba_resrc_rec_add         = bss_mngr_con_mld_ba_resrc_rec_add, // 段2:8.3
    .bmgr_mld_ba_resrc_ori_del         = bss_mngr_con_mld_ba_resrc_ori_del, // 段2:8.4
    .bmgr_mld_ba_resrc_rec_del         = bss_mngr_con_mld_ba_resrc_rec_del, // 段2:8.5
    .bmgr_mld_ba_add_to_asic           = bss_mngr_con_mld_ba_add_to_asic,   // 段2:8.6
    .bmgr_mld_ba_del_from_asic         = bss_mngr_con_mld_ba_del_from_asic, // 段2:8.7
    .bmgr_mld_forward_action_to_link    = bss_mngr_con_mld_twt_action_frm_forward,  // 段2:9.4
    .bmgr_mld_breakdown_action_frame    = bss_mngr_con_mld_twt_action_frm_breadown, // 段2:9.6
    .bmgr_mld_aggregate_action_frame    = bss_mngr_con_mld_twt_action_frm_agg,       // 段2:9.7
    .bmgr_mld_twt_wait_ack_inform       = bss_mngr_con_mld_twt_wait_ack_inform,      // 段2:9.8
    .bmgr_mld_mwds_cap_sync             = bss_mngr_con_mwds_cap_sync,        // 段2:10.1 (MWDS)
    .bmgr_mld_critical_update_trigger   = bss_mngr_con_mld_critical_update,  // 段2:11.1
    .bmgr_mld_critical_update_op_lock   = bss_mngr_con_mld_critical_update_op_lock, // 段2:12.1
    .bmgr_mld_eml_op_update             = bss_mngr_con_mld_eml_op_update,    // 段2:13.1
    .bmgr_mld_bss_linkup                = bss_mngr_con_mld_bss_linkup,       // 段2:4.4
    .bmgr_mld_bss_linkdown              = bss_mngr_con_mld_bss_linkdown,     // 段2:4.5
    .bmgr_mld_bmc_sn_qry                = bss_mngr_con_mld_bmc_sn_qry,      // 段2:4.6
    .bmgr_mld_tx_link_recomm            = bss_mngr_con_mld_tx_link_recomm,    // 段2:14.2
    .bmgr_mld_reconfig_peer_mld         = bss_mngr_con_mld_reconfig_peer_mld,// 段1:2803
};
```

---

## 条件编译全分支汇总

| 条件宏 | 影响范围 | 含义 |
|-------|---------|------|
| `#ifdef DOT11_EHT_BE` | 3688-3715, 3780-3784, 3963(结束), 4044-4074, 4095-4465, 4503-4971, 4973-5040, 5049-5231, 5233-5531, 5533-5909, 5911-6502, 6557-6736, 6738-6927, 6929-7014, 7016-7147, 7149-7307, 7311(段2部分) | Wi-Fi 7 (EHT) MLD 功能 |
| `#ifdef DOT11V_MBSSID_SUPPORT` | 5416-5423 | 多 BSSID (11v) — sync probe rsp |
| `#ifdef CONFIG_6G_SUPPORT` | 7329-7330 (bmgr_ops) | 6 GHz 频段 OOB 发现 |
| `#ifdef MWDS` | 6504-6555, 7360-7362 | Mesh WDS 能力同步 |
| `#ifdef PRE_CFG_SUPPORT` | 7149-7307 | 预配置支持 |
| `#ifdef APCLI_SUPPORT` | 7186-7306 | AP Client 模式 |

---

## 锁/信号量/原子操作汇总

| 位置 | 锁类型 | 锁变量 | 行号 |
|------|-------|-------|------|
| `bss_mngr_con_mld_conn_req` | mutex | `bss_mngr.op_mutex` | L4897, L4956 |
| `bss_mngr_con_mld_disconn_op` | mutex | `bss_mngr.op_mutex` | L5209, L5211 |
| `bss_mngr_con_sync_ml_probe_rsp_per_sta_profile` | mutex | `bss_mngr.op_mutex` | L5496, L5513 |
| `bss_mngr_con_twt_agg_timeout_fun` | semaphore | `mlo_twt->lock` | L5920, L5931 |
| `bss_mngr_con_mld_twt_action_frm_agg` | semaphore | `mlo_twt->lock` | L6289, L6432 |
| `pre_cfg_mld_ap_add` | spin_lock_bh | `mld_entry_ctrl->mld_entry_lock` | L7269, L7292 |
| `bss_mngr_con_mld_bmc_sn_qry` | atomic | `mlo_dev->bmc_sn` | L4812, L4825-L4827 |
| Critical Update Op Lock | event_ops 回调 | BPCC sem (有源码) | L6850, L6868, L6889, L6909 |

---

## 有源码完整清单

所有通过 `event_ops->bmgr_event_*` 调用的函数指针，以及外部函数调用：

| 事件/函数 | 调用的段2函数 | 行号 |
|----------|-------------|------|
| `bmgr_event_ie_fragment` | `bss_mngr_con_query_mld_info` | 4275, 4374 |
| `bmgr_event_mld_add_sta` | `bss_mngr_con_add_mld_sta` | 4578, 4623 |
| `bmgr_event_mld_conn_act` | `bss_mngr_con_mld_conn_act` | 5020 |
| `bmgr_event_mld_disconn_mld_sta` | `bss_mngr_con_mld_disconn_all_mld_sta` | 5076 |
| `bmgr_event_mld_disconn_act` | `bss_mngr_con_del_mld_sta_link` | 5114 |
| `bmgr_event_mld_del_sta` | `bss_mngr_con_del_mld_sta_link` | 5123 |
| `bmgr_event_mld_query_probe_rsp_frame` | `bss_mngr_con_sync_ml_probe_rsp_per_sta_profile` | 5424 |
| `bmgr_event_mld_form_ml_probe_rsp_sta_pf` | `bss_mngr_con_sync_ml_probe_rsp_per_sta_profile` | 5492 |
| `bmgr_event_mld_ba_ori_setup` | `bss_mngr_con_mld_ba_ori_setup` | 5574 |
| `bmgr_event_mld_ba_resrc_ori_add` | `bss_mngr_con_mld_ba_resrc_ori_add` | 5624 |
| `bmgr_event_mld_ba_resrc_rec_add` | `bss_mngr_con_mld_ba_resrc_rec_add` | 5677 |
| `bmgr_event_mld_ba_resrc_ori_del` | `bss_mngr_con_mld_ba_resrc_ori_del` | 5726 |
| `bmgr_event_mld_ba_resrc_rec_del` | `bss_mngr_con_mld_ba_resrc_rec_del` | 5773 |
| `bmgr_event_mld_ba_add_to_asic` | `bss_mngr_con_mld_ba_add_to_asic` | 5840 |
| `bmgr_event_mld_ba_del_from_asic` | `bss_mngr_con_mld_ba_del_from_asic` | 5904 |
| `bmgr_event_mld_twt_action_frm_forward` | `bss_mngr_con_mld_twt_action_frm_forward` | 6011 |
| `bmgr_event_mld_twt_action_frm_breadown` | `action_frame_breakdown_with_linkid` | 6111 |
| `bmgr_event_mld_twt_action_frm_agg` | `bss_mngr_con_mld_twt_action_frm_agg` | 6413 |
| `bmgr_event_mld_twt_wait_ack_inform` | `bss_mngr_con_mld_twt_wait_ack_inform` | 6476, 6494 |
| `bmgr_event_mld_mwds_enable` | `bss_mngr_con_mwds_cap_sync` | 6541, 6549 |
| `bmgr_event_mld_critical_update_bcn` | `bss_mngr_con_mld_critical_update` | 6704, 6729 |
| `bmgr_event_mld_critical_update_op_lock` | `bss_mngr_con_mld_critical_update_op_lock` | 6850, 6868, 6889, 6909 |
| `bmgr_event_mld_eml_op_update` | `bss_mngr_con_mld_eml_op_update` | 7004 |
| `bmgr_event_mld_tx_link_recomm` | `bss_mngr_con_mld_tx_link_recomm` | 7140 |
| `RtmpOsGetNetDevWdev` | 多处查询 | 4778 (举例) |
| `MacTableLookup2` | `bss_mngr_con_mld_twt_action_frm_forward` | 6005 |
| `Crcbitbybitfast` | `bss_mngr_con_query_is_repted_ssid` | 3942 |
| `RtmpOsGetNetDevName` | 多处 | 举例 4088 |
| `sta_mld_insert_link` | `pre_cfg_mld_ap_add` | 7237, 7256 |
| `get_mld_entry_by_mac/create_mld_entry` | `pre_cfg_mld_ap_add` | 7270, 7272, 7282 |
| `fill_peer_mlo_info` | `pre_cfg_mld_ap_add` | 7294 |

---

## 关键数据结构引用

```
bss_mngr (全局)
  ├── .entry[idx]        → struct bmgr_entry      (GET_BSS_ENTRY_BY_IDX)
  │     ├── .mld_ptr     → struct bmgr_mlo_dev     (MLD 指针)
  │     ├── .entry_info  → struct bmgr_reg_info    (注册信息)
  │     ├── .mbss        → struct mbss_info        (MBSS IE 缓存)
  │     ├── .rnr         → struct ie               (RNR IE 缓存)
  │     ├── .rnr_nap[]   → struct rnr_nap_info      (每 band TBTT 缓存)
  │     ├── .mld_cmm     → struct ie               (ML 公共 IE)
  │     ├── .tid2lnk     → struct ie               (TID-to-Link IE)
  │     ├── .tid_map     → u16                     (TID 映射位图)
  │     ├── .ml_probe_rsp_sta_pf[] → struct ie     (Per-STA Profile)
  │     └── .bss_chg_cnt → u8                      (变更计数)
  ├── .mld[idx]          → struct bmgr_mlo_dev     (GET_MLD_BY_GRP_IDX)
  │     ├── .bss_idx_mld[] → u8                    (link→bss_idx 映射)
  │     ├── .bmc_bss_idx → u8                     (BMC BSS 索引)
  │     ├── .bmc_sn      → atomic_t                (广播序列号)
  │     └── .attr.eml_caps                        (EML 能力)
  ├── .mld_sta[idx]      → struct bmgr_mld_sta     (GET_MLD_STA_BY_IDX)
  │     ├── .mld_link[]  → struct bmgr_mld_link    (每 link 状态)
  │     │     ├── .active/.requested
  │     │     ├── .link_addr
  │     │     ├── .priv_ptr   → 闭源: 低层 STA 句柄
  │     │     ├── .str_bmap
  │     │     └── .assoc_rsp_sta_profile → struct ie
  │     ├── .aid, .BAOriTID, .BARecTID
  │     ├── .eml_caps, .emlsr_sup, .emlsr_en
  │     └── .mld_addr
  ├── .mlo_twt           → struct bss_mlo_twt
  │     ├── .breakdown_action_frame_list (链表)
  │     ├── .agg_action_frame_timer
  │     └── .lock (信号量)
  └── .op_mutex          → struct mutex
```

---

## 错误路径与返回值归纳

| 模式 | 失败动作 | 清理 |
|------|---------|------|
| 内存分配失败 | `os_alloc_mem` 返回 NULL | `goto end` → `os_free_mem` |
| 参数校验失败 | 空指针/无效索引 | 直接返回 `NDIS_STATUS_FAILURE` |
| 闭源回调失败 | event_ops 返回非 SUCCESS | 根据上下文: 继续/跳过/释放资源 |
| Conn 失败 | `bss_mngr_con_add_mld_sta` 失败 | `mld_sta_release` + `mutex_unlock` |
| 内存泄漏防护 | 每个 `goto end` 前的 `os_free_mem` | ml_info 统一释放 |

---

## 段1→段2 交叉引用

| 段1函数 | 段2调用位置 | 行号 |
|---------|-----------|------|
| `get_bss_entry_by_netdev` | 几乎所有函数 | 首行 |
| `bss_mngr_con_sync_ie` | `bss_mngr_con_mld_critical_update` | 6605, 6618 |
| `bss_mngr_con_mld_get_tsf_offset` | `bss_mngr_con_mld_bss_linkup/linkdown` | 4754, 4778 |
| `mld_sta_acquire` | `bss_mngr_con_mld_conn_req`, `pre_cfg_mld_sta_add` | 4901, 7160 |
| `mld_sta_release` | `bss_mngr_con_mld_conn_req`, `bss_mngr_con_mld_disconn_op` | 4936, 4944, 5210 |
| `mld_add_appl_elem` | `bss_mngr_con_mld_add_sta_profile` | 5287 |
| `mld_remove_appl_elem` | `bss_mngr_con_mld_remove_sta_profile` | 5338 |

---

## 8 项汇总

1. **MBSS/RNR 查询**（段2:3679–4055）: 通过 `bss_mngr_con_query_mbss_ie`/`query_rnr_ie` 从 `entry->mbss`/`entry->rnr` 缓存中拷贝预构建的 IE。`query_rnr_ie` 有 single_rnr 模式（按 band 构建 RNR IE 分片）和 MLD 模式（直接拷贝）。所有错误路径返回 `NDIS_STATUS_FAILURE`。

2. **MLD 信息查询**（段2:4056–4465）: `bss_mngr_con_query_mld_info` 是多路复用查询中心，通过 `query_type` 分发到 MLD 查找、BSSID 查询、ML IE 构建、连接信息查询等。IE 构建重用段1的 `build_multi_link_*` 系列函数和 `bss_mngr_element.c` 的 `parse_multi_link_ie`。ML IE 分片通过 `event_ops->bmgr_event_ie_fragment` 回调。

3. **MLD 连接管理**（段2:4503–4971）: `bss_mngr_con_mld_conn_req` 是 MLD 连接入口，持有 `bss_mngr.op_mutex` 调用 `mld_sta_acquire`（段1）→ `mld_conn_sanity` → `mld_assign_peer_str_bitmap` → `bss_mngr_con_add_mld_sta`。`add_mld_sta` 逐个 link 调用 `event_ops->bmgr_event_mld_add_sta`，先插入 setup link（失败则整体失败），再插入其余 active link。连接完成后调用 `at2lm_update_peer_mld_t2lm_at_assoc` 同步 T2LM 信息。

4. **BA 资源管理**（段2:5532–5909）: 7 个函数严格遵循 `get_bss_entry_by_netdev` → `BMGR_VALID_MLD_STA` → `BMGR_VALID_MLO_DEV` → `mld_link[link_id]->active` → `event_ops->bmgr_event_mld_ba_*` 模式。`ba_add/del_to_asic` 额外检查 `tid_map & (1 << TID)` 以确认 TID-to-Link 映射。`BAOriTID/BARecTID` 位图在 orig/rec 的 add/del 中维护。

5. **TWT 管理**（段2:5911–6502）: 实现 1→N 拆分（breakdown）和 N→1 聚合（aggregate）机制。breakdown 阶段遍历 IE 中的 linkid_bitmap，为每个目标 link 调用 `event_ops->bmgr_event_mld_twt_action_frm_breadown`，然后启动 500ms 聚合定时器。aggregate 阶段在 `mlo_twt->lock` 保护下等待所有 link 的响应到达后拼接、通过 `event_ops->bmgr_event_mld_twt_action_frm_agg` 发送。定时器超时处理清除未到达条目。

6. **Critical Update**（段2:6557–6927）: 三阶段流程：(1) 按 scope 递增 `bss_chg_cnt` 并调用 `bss_mngr_con_sync_ie`（段1）重建 IE；(2) 遍历 MLD 内所有 link 构建 `crit_upd_bitmap`（非 tx BSS 委托 tx BSS 存储）；(3/4) 分别更新触发 link 和其他 link 的 beacon。Op Lock 部分通过 `event_ops->bmgr_event_mld_critical_update_op_lock` 进行跨 band BPCC 信号量获取——全部成功则重置定时器，任一失败则释放所有已获取锁。

7. **Tx Link 推荐 / EML 操作 / MWDS 同步**（段2:6504–7147）: `bss_mngr_con_mld_tx_link_recomm` 构建 AID Bitmap IE + MLT IE 后通过 `event_ops->bmgr_event_mld_tx_link_recomm` 发送。`bss_mngr_con_mld_eml_op_update` 校验 EMLSR 能力后在 bmgr_sta 侧记录状态并回调。`bss_mngr_con_mwds_cap_sync` 遍历 MLD 所有 link 同步 MWDS 状态。

8. **`bmgr_ops` 操作表**（段2:7311–7372）: 最终将段1和段2的全部 `bss_mngr_con_*` 函数注册到全局 `struct bss_mngr_ops bmgr_ops` 中作为 OpenWrt WiFi 驱动的 BSS Manager 接口层。该表被上层模块（如 `wdev` 操作、MLME 状态机）作为唯一入口点调用，段2负责 MLD 连接生命周期、BA/TWT/CriticalUpdate 等运行时操作。所有对低层驱动的写操作均通过 `bmgr_event_ops` 函数指针表（在 `bss_mngr_main.c:1290-1326` 注册）——这是可追溯的最深有源码。
