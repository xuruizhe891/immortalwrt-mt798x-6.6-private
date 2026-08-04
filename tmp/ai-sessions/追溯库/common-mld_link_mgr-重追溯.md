# 全链追溯报告：`mld_link_mgr.c` — STA模式MLD链路管理

> 文件：`package/mtk/drivers/mt_wifi7/src/mt_wifi/common/mld_link_mgr.c`（3668行）
> 编译条件警卫：`#ifdef DOT11_EHT_BE`（第15行）— 整文件在非EHT编译时全排除
> 无 `EXPORT_SYMBOL` 导出（本文件所有函数仅供模块内部/同编译单元使用）

---

## 条件编译分支总图

```
┌─ DOT11_EHT_BE (L15) ──────────────────────────────┐
│  整文件条件编译                                     │
│  ├─ DOT11_N_SUPPORT (L380/L454/L1430/L1502)       │
│  │  ├─ DOT11_VHT_AC (L409/L453/L1440)             │
│  │  │  ├─ CFG_BIG_ENDIAN (L413)                   │
│  │  │  └─ TXBF_SUPPORT && VHT_TXBF_SUPPORT (L1412)│
│  │  └─ DOT11_HE_AX (L1457)                        │
│  │     ├─ CONFIG_6G_SUPPORT (L1463)               │
│  │     │  └─ MBO_SUPPORT (L1467)                  │
│  │     └─ DOT11_EHT_BE (L1491)                    │
│  ├─ DOT11_BE_D12 (L881/L1514/L1625/L1770/L1786)   │
│  ├─ DOT11_BE_D10 (L1549)                          │
│  ├─ CONFIG_6G_SUPPORT (L1463/L1481)               │
│  ├─ DOT11W_PMF_SUPPORT (L1908)                    │
│  ├─ MTK_MLO_MAP_SUPPORT && DOT11_EHT_BE (L1982)   │
│  ├─ CONFIG_MAP_SUPPORT (L2139/L2637)              │
│  ├─ MTK_HOSTAPD_SUPPORT (L3309/L3317)             │
│  ├─ MAP_R6 (L3285/L3293)                          │
│  ├─ DOT11V_MBSSID_SUPPORT (L1523/L1647)           │
│  └─ RT_CFG80211_SUPPORT (L3555)                   │
└────────────────────────────────────────────────────┘
```

---

## 函数定义清单（共49个函数，按行号排列）

| 行号 | 类型 | 函数名 | 参数 |
|------|------|--------|------|
| 18 | static helper | `ger_unused_link` | `struct mld_dev *mld` |
| 30 | 入口 | `sta_mld_link_mgr_reg_dev` | `struct wifi_dev *wdev` |
| 72 | 入口 | `sta_mld_link_mgr_dereg_dev` | `struct wifi_dev *wdev` |
| 120 | helper | `get_sta_mld_setup_wdev` | `struct mld_dev *mld` |
| 130 | helper | `get_sta_mld_link_by_idx` | `struct mld_dev *mld, uint8_t link_idx` |
| 142 | helper | `get_sta_mld_link_by_wdev` | `struct mld_dev *mld, struct wifi_dev *wdev` |
| 161 | 入口 | `sta_mld_ra_init` | `struct _RTMP_ADAPTER *pAd, struct wifi_dev *wdev, MAC_TABLE_ENTRY *pEntry` |
| 184 | 入口 | `sta_mld_disconn_req` | `struct wifi_dev *wdev` |
| 234 | 入口 | `sta_sync_no_inheritance_cap` | `struct common_ies *cmm_ies` |
| 319 | helper | `fill_peer_mlo_info` | `struct peer_mld_entry *peer, uint8_t link_num, uint8_t is_setup_link, uint16_t setup_wcid, OUT struct eht_mlo_t *mlo` |
| 341 | 入口 | `sta_parse_sta_profile_cap` | `UINT8 *sta_profile, UINT16 sta_profile_len, IE_LISTS *ie_list, int flag` |
| 515 | static | `sta_sync_sta_profile_mlo_csa` | `RTMP_ADAPTER *pAd, UINT8 *sta_profile, UINT16 sta_profile_len, int flag` |
| 598 | 入口 | `sta_mld_insert_link` | `struct mld_dev *mld, struct peer_mld_entry *peer, struct ml_ie_info *ml_info, int own_idx, int peer_idx, uint16_t *setup_wcid, struct mld_link_entry *set_up_link, uint8_t *link_num` |
| 667 | 入口 | `sta_parse_multi_link_per_sta_profile` | `u8 *per_sta_pf, u16 pf_len, struct ml_ie_info *ml_info, int *link_num` |
| 837 | 核心入口 | `sta_parse_multi_link_ie` | `u8 *ml_ie, struct frag_ie_info *frag_info, struct ml_ie_info *ml_info` |
| 1140 | 核心入口 | `sta_mld_conn_req` | `struct wifi_dev *wdev, struct mld_conn_req *mld_conn` |
| 1386 | helper | `sta_mld_set_up_wdev_check` | `struct wifi_dev *wdev, MAC_TABLE_ENTRY *pEntry` |
| 1406 | static | `sta_build_multi_link_per_sta_profile` | `struct wifi_dev *tdev, uint8_t *pos` |
| 1505 | 核心入口 | `sta_mld_build_multi_link_ie` | `uint8_t *pos, struct wifi_dev *wdev, uint16_t type` |
| 1818 | 核心入口 | `sta_mld_link_sync` | `struct wifi_dev *wdev_src, MAC_TABLE_ENTRY *pEntry_src` |
| 1942 | 入口 | `sta_mld_update_rx_bcn_time` | `struct wifi_dev *pwdev, uint8_t rx_bcn_type` |
| 1976 | 核心入口 | `sta_mld_link_up` | `struct wifi_dev *wdev, MAC_TABLE_ENTRY *pEntry` |
| 2026 | 核心入口 | `sta_mld_link_down` | `struct wifi_dev *wdev` |
| 2071 | 入口 | `sta_mld_connect_act` | `struct wifi_dev *wdev, MAC_TABLE_ENTRY *pEntry` |
| 2109 | 入口 | `sta_mld_disconnect_act` | `struct wifi_dev *wdev, MAC_TABLE_ENTRY *pEntry` |
| 2148 | 入口 | `sta_mld_ba_ori_setup` | `struct wifi_dev *wdev, MAC_TABLE_ENTRY *pEntry, u8 TID, u16 TimeOut` |
| 2207 | 入口 | `sta_mld_ba_resrc_ori_add` | `struct wifi_dev *wdev, MAC_TABLE_ENTRY *pEntry, u8 TID, u16 ori_ba_wsize, u8 amsdu_en, u16 TimeOut` |
| 2267 | 入口 | `sta_mld_ba_resrc_rec_add` | `struct wifi_dev *wdev, MAC_TABLE_ENTRY *pEntry, u8 TID, u16 TimeOut, u16 StartSeq, u16 rec_ba_wsize` |
| 2326 | 入口 | `sta_mld_ba_resrc_ori_del` | `struct wifi_dev *wdev, MAC_TABLE_ENTRY *pEntry, u8 TID, u8 bPassive` |
| 2386 | 入口 | `sta_mld_ba_resrc_rec_del` | `struct wifi_dev *wdev, MAC_TABLE_ENTRY *pEntry, u8 TID, u8 bPassive` |
| 2447 | 入口 | `sta_mld_ba_add_to_asic` | `struct wifi_dev *wdev, MAC_TABLE_ENTRY *pEntry, u8 TID, u16 Seq, u16 BAWinSize, int type, u8 amsdu_en` |
| 2506 | 入口 | `sta_mld_ba_del_from_asic` | `struct wifi_dev *wdev, MAC_TABLE_ENTRY *pEntry, u8 TID, int type, u8 amsdu_en` |
| 2561 | 入口 | `sta_update_mld_group_id` | `u8 group_id` |
| 2611 | static | `mlo_sta_sync_channel` | `RTMP_ADAPTER *pAd, MAC_TABLE_ENTRY *pEntry, UCHAR channel` |
| 2657 | static | `sta_sync_ie_to_no_setup_entry` | `RTMP_ADAPTER *pAd, MAC_TABLE_ENTRY *pEntry, struct common_ies *cmm_ies` |
| 2757 | 入口 | `sta_sync_mlo_comm_cap` | `RTMP_ADAPTER *pAd, MAC_TABLE_ENTRY *pEntry, struct common_ies *cmm_ies, PEDCA_PARM pEdcaParm` |
| 2829 | 入口 | `sta_sync_mld_per_link_cap` | `struct _MAC_TABLE_ENTRY *pEntry, struct ml_ie_info *ml_info, struct common_ies *comm_ies` |
| 2916 | 入口 | `sta_sync_mlo_csa_channel` | `RTMP_ADAPTER *pAd, struct _MAC_TABLE_ENTRY *pEntry` |
| 2938 | 入口 | `sta_sync_mld_per_link_mlo_csa` | `struct _MAC_TABLE_ENTRY *pEntry, struct ml_ie_info *ml_info` |
| 3010 | 入口 | `mld_parse_per_link_cap` | `RTMP_ADAPTER *pAd, BCN_IE_LIST *ie_list, struct multi_link_info *ml_info` |
| 3177 | init | `init_sta_mld_link_mgr` | `void` |
| 3188 | uninit | `uninit_sta_mld_link_mgr` | `void` |
| 3193 | 调试 | `show_sta_mlo_link_info` | `struct _RTMP_ADAPTER *pAd, RTMP_STRING *arg` |
| 3272 | 入口 | `mtk_cfg80211_vndr_cmd_set_mlo_switch_attributes` | `struct _RTMP_ADAPTER *pAd, UCHAR flag` |
| 3324 | static inline | `get_unused_rnr_ml_param_entry` | `struct rnr_ml_param *rnr_ml_params, int rnr_len` |
| 3336 | static helper | `search_rnr_ml_param_entry` | `struct rnr_ml_param *rnr_ml_params, int rnr_len, struct rnr_ml_param *ml_param` |
| 3354 | 入口 | `sta_mld_get_add_link_rnr` | `struct wifi_dev *wdev, BCN_IE_LIST *bcn_ie_list` |
| 3407 | 入口 | `sta_mld_link_change_handle` | `struct _RTMP_ADAPTER *pAd, struct wifi_dev *wdev, u16 wcid, BCN_IE_LIST *bcn_ie_list` |
| 3556 | cfg80211 | `mtk_cfg80211_reply_apcli_mld` | `struct wiphy *wiphy` |

---

## 调用链追溯（每条链：入口→被调函数定义点→返回值→异常路径→关键变量）

---

### 链1：`ger_unused_link` (L18-L28)

**调用方**：`sta_mld_link_mgr_reg_dev` (L46)

```
ger_unused_link(mld)
├── ↓ 遍历 mld->mld_own_links[0..MLD_LINK_MAX-1]
├── 关键变量: i(uint8_t), mld->mld_own_links[i].used
├── 返回: &mld->mld_own_links[i] (找到未用link) | NULL (全用满)
└── 异常路径: 无异常返回; i溢出自动停
```

**被调函数**：无内部调用

---

### 链2：`sta_mld_link_mgr_reg_dev` (L30-L70)

```
sta_mld_link_mgr_reg_dev(wdev)
入口: struct wifi_dev *wdev
├── 1. 遍历检测是否已注册 (L36-L44)
│   ├── if link->wdev==wdev && link->used → return 0 (已存在)
│   └── 关键变量: link=&mld->mld_own_links[i]
├── 2. ger_unused_link(mld) [L46, 定义L18] ← 获取空闲link
│   ├── 返回 NULL → return -1 (L48-L51: link满)
│   └── 返回非NULL → 继续
├── 3. os_zero_mem(link, sizeof(struct mld_link_entry)) [L53]
├── 4. link->wdev = wdev; link->used = 1 (L55-L56)
├── 5. if valid_link_num==0 → master_link=link; os_move_mem mld_addr (L58-L61)
├── 6. mld->valid_link_num++ (L62)
├── 7. wdev->mld_dev = mld (L63)
└── return 0 (L69)

异常路径:
  L42: wdev已注册 → return 0 (非异常)
  L48-L51: link满 → return -1
```

---

### 链3：`sta_mld_link_mgr_dereg_dev` (L72-L118)

```
sta_mld_link_mgr_dereg_dev(wdev)
├── for i=0..MLD_LINK_MAX-1 (L83-L117)
│   ├── 匹配 link->wdev==wdev (L86)
│   ├── 1. mld->valid_link_num-- (L89)
│   ├── 2. if !link->is_setup_link && link->used (L90-L98)
│   │   └── ops: pCurwdev->wdev_ops->linkdown(pCurwdev) [函数指针, L96]
│   ├── 3. link->used = 0 (L99)
│   ├── 4. master_link切换 (L102-L111)
│   │   └── if mld->master_link==link → 找下一个可用link做master
│   │       └── os_move_mem(mld->mld_addr, ...) (L106)
│   │   └── if j==MLD_LINK_MAX → mld->master_link = NULL (L110-L111)
│   ├── 5. if peer单link需清理 → os_zero_mem peer_mld (L113-L114)
│   └── break (L115)
└── 无返回值

异常路径:
  无显式return; 找不到wdev时静默退出(不break)
```

---

### 链4：`get_sta_mld_setup_wdev` (L120-L128)

```
get_sta_mld_setup_wdev(mld)
├── if mld && peer_mld.valid && set_up_link && is_setup_link
│   └── return set_up_link->wdev
└── return NULL
```

---

### 链5：`get_sta_mld_link_by_idx` (L130-L140)

```
get_sta_mld_link_by_idx(mld, link_idx)
├── sanity: mld!=&mld_device → NULL
├── if link_idx>=MLD_LINK_MAX → NULL
├── if mld_own_links[link_idx].used==0 → NULL
└── return &mld_own_links[link_idx]
```

---

### 链6：`get_sta_mld_link_by_wdev` (L142-L159)

```
get_sta_mld_link_by_wdev(mld, wdev)
├── if mld!=&mld_device → goto end → NULL
├── for i=0..MLD_LINK_MAX-1
│   └── if link->used && link->wdev==wdev → return link
└── end: return NULL
```

---

### 链7：`sta_mld_ra_init` (L161-L182)

```
sta_mld_ra_init(pAd, wdev, pEntry)
入口: struct _RTMP_ADAPTER *pAd, struct wifi_dev *wdev, MAC_TABLE_ENTRY *pEntry
├── 1. chip_ra_init(pAd, pEntry) [L167]
│   └── 定义: 未在src中找到定义(可能在内核/汇编层)
├── 2. if mld!=&mld_device → return -1 (L169-L170)
├── 3. for i=0..MLD_LINK_MAX-1 (L172-L179)
│   ├── if peer单link活跃且own link已用
│   │   ├── pCurEntry = peer->single_link[i].priv_ptr
│   │   └── if pCurEntry==pEntry || pCurEntry==NULL → continue
│   │   └── chip_ra_init(pAd, pCurEntry) [L177]
│   └── 作用: 对所有MLD link初始化rate adaptation
└── return 0 (L181)

异常路径:
  L169-L170: mld不匹配 → return -1
```

---

### 链8：`sta_mld_disconn_req` (L184-L232)

```
sta_mld_disconn_req(wdev)
入口: struct wifi_dev *wdev
├── 1. if mld!=&mld_device → return -1 (L194-L195)
├── 2. peer = &mld->peer_mld (L197)
├── 3. if !peer->valid → return -1 (L199-L200)
├── 4. for i=0..MLD_LINK_MAX-1 (L202-L230)
│   ├── if peer->single_link[i].active (L203)
│   │   ├── tmp_wdev = mld->mld_own_links[i].wdev (L204)
│   │   ├── ad = tmp_wdev->sys_handle (L205)
│   │   ├── pEntry = MacTableLookup(ad, link_addr) [L207]
│   │   │   └── 定义: mgmt_entrytb.c:534 — 按MAC地址查找entry
│   │   ├── if pEntry (L208-L218)
│   │   │   ├── mld->mld_own_links[i].is_setup_link = 0 (L209)
│   │   │   ├── _MacTableDeleteEntry(ad, pEntry->wcid, pEntry->Addr) [L213]
│   │   │   │   └── 定义: 未找到(可能在编译条件外或op)
│   │   │   ├── if IS_AKM_WPA → RTMPWPARemoveAllKeys(ad, tmp_wdev) [L216]
│   │   │   │   └── 定义: cmm_info.c:5726 — 移除所有WPA key
│   │   │   └── pEntry->mlo.mlo_en = 0 (L218)
│   │   └── 设置peer清理标记 (L224-L228)
│   │       ├── peer->single_link[i].is_peer_need_clear = 1 (L225)
│   │       ├── peer->single_link[i].priv_ptr = NULL (L227)
│   │       └── peer->single_link[i].active = 0 (L228)
└── return 0 (L231)

异常路径:
  L194-L195: mld不匹配 → return -1
  L199-L200: peer无效 → return -1
  L207: MacTableLookup返回NULL → 跳过删除,仅log
```

---

### 链9：`sta_sync_no_inheritance_cap` (L234-L317)

```
sta_sync_no_inheritance_cap(cmm_ies)
├── 1. 解析no_inherit_ie获取ie_list和ext_ie_list (L236-L252)
├── 2. if ie_len不匹配 → return -1 (L254-L259)
├── 3. ie_list分支: for idx遍历 (L261-L295)
│   ├── case IE_HT_CAP → CLR_HT_CAPS_EXIST; os_zero_mem ht_cap (L264-L268)
│   ├── case IE_ADD_HT → CLR_HT_OP_EXIST; os_zero_mem ht_op (L270-L274)
│   ├── case IE_VHT_CAP → CLR_VHT_CAPS_EXIST; os_zero_mem vht_cap (L276-L280)
│   ├── case IE_VHT_OP → CLR_VHT_OP_EXIST; os_zero_mem vht_op (L282-L286)
│   ├── case IE_VENDOR_SPECIFIC → if EdcaParm有效则清零 (L288-L291)
│   └── default: break
├── 4. ext_ie_list分支: for idx遍历 (L297-L315)
│   ├── case EID_EXT_HE_CAPS → CLR_HE_CAPS_EXIST; os_zero_mem he_caps (L300-L304)
│   ├── case EID_EXT_HE_6G_CAPS → CLR_HE_6G_CAP_EXIST; os_zero_mem he6g_caps (L306-L310)
│   └── default: break
└── return 0 (L316)

异常路径:
  L254-L258: IE长度不匹配 → return -1
```

---

### 链10：`fill_peer_mlo_info` (L319-L338)

```
fill_peer_mlo_info(peer, link_num, is_setup_link, setup_wcid, mlo)
├── mlo->mlo_en = TRUE (L325)
├── mlo->is_setup_link_entry = is_setup_link (L326)
├── link_info = &mlo->link_info (L328)
├── link_id = link_info->link_id (L329)
├── os_zero_mem(link_info, sizeof(struct eht_link_t)) (L331)
├── link_info->link_id = link_id (恢复link_id) (L332)
├── link_info->tid_map_dl = 0xff (L333)
├── link_info->tid_map_ul = 0xff (L334)
├── link_info->link_sts = tid_2_link_sts(0xff, 0xff) [L335]
│   └── 定义: 未在src中找到(可能在eht/mlo层)
└── return 0 (L337)
```

---

### 链11：`sta_parse_sta_profile_cap` (L341-L513) — IE解析核心

```
sta_parse_sta_profile_cap(sta_profile, sta_profile_len, ie_list, flag)
入口: UINT8 *sta_profile, UINT16 sta_profile_len, IE_LISTS *ie_list, int flag
├── 空指针检查: if !sta_profile → return (L350-L352)
├── 1. 解析 peer_cap_info / status_code (L355-L363)
│   ├── flag==1: 含status_code (assoc rsp)
│   └── flag==0: 不含status_code (probe rsp / beacon)
├── 2. if sta_profile_len - Length < 2 → return (L365-L369)
├── 3. while循环遍历所有sub-EID (L370-L509)
│   ├── case IE_SUPP_RATES:
│   │   └── parse_support_rate_ie(rate, sta_pf_eid) [L375]
│   │       └── 定义: cmm_info_element.c:1730 — 解析支持速率
│   ├── case IE_EXT_SUPP_RATES:
│   │   └── parse_support_ext_rate_ie(rate, sta_pf_eid) [L378]
│   │       └── 定义: cmm_info_element.c:1762 — 解析扩展速率
│   ├── #ifdef DOT11_N_SUPPORT (L380)
│   │   ├── case IE_HT_CAP (L381-L392): 拷贝ht_cap, SET_HT_CAPS_EXIST, endian转换
│   │   ├── case IE_ADD_HT (L393-L408): 拷贝ht_op, SET_HT_OP_EXIST, endian转换
│   │   └── #ifdef DOT11_VHT_AC (L409)
│   │       ├── case IE_VHT_CAP (L411-L434): 拷贝vht_cap, SET_VHT_CAPS_EXIST
│   │       │   └── #ifdef CFG_BIG_ENDIAN (L413): endian转换
│   │       └── case IE_VHT_OP (L436-L452): 拷贝vht_op, SET_VHT_OP_EXIST
│   ├── case IE_WLAN_EXTENSION (L455-L466):
│   │   ├── parse_he_assoc_rsp_ies() [L462] — HE IE解析
│   │   └── eht_get_ies() [L463]
│   │       └── 定义: mgmt_eht.c:1898 — EHT IE解析
│   ├── case IE_VENDOR_SPECIFIC (L467-L498):
│   │   └── if WME_PARM_ELEM匹配 → 解析EDCA参数 (L468-L497)
│   └── default (L500-L503): ignore
├── 4. 累积 Length 后移动到下一个EID (L505-L508)
├── 5. no_inheritance同步 (L511-L512)
│   └── if cmm_ies->no_inherit_ie → sta_sync_no_inheritance_cap(cmm_ies) [定义L234]
└── 无返回值 (VOID)

异常路径:
  L350-L352: sta_profile==NULL → return
  L365-L369: 长度不足 → return
  L457-L461: IE长度过短 → return
```

---

### 链12：`sta_sync_sta_profile_mlo_csa` (L515-L597) — static

```
sta_sync_sta_profile_mlo_csa(pAd, sta_profile, sta_profile_len, flag)
├── 空指针检查 + 解析peer_cap_info (L522-L532)
├── while遍历sub-EID (L533-L596)
│   ├── case IE_CHANNEL_SWITCH_ANNOUNCEMENT:
│   │   ├── parse_ch_switch_announcement_ie(sta_pf_eid) [L538]
│   │   │   └── 定义: cmm_info_element.c:1650
│   │   └── NdisMoveMemory->mlo_csa_info (L539-L540)
│   ├── case IE_WLAN_EXTENSION (L545-L562):
│   │   └── 解析 IE_EXTENSION_ID_MAX_CH_SWITCH_TIME
│   ├── case IE_EXT_CHANNEL_SWITCH_ANNOUNCEMENT (L563-L569):
│   │   └── parse_ext_ch_switch_announcement_ie(sta_pf_eid)
│   │       └── 定义: cmm_info_element.c:1655
│   └── case IE_CH_SWITCH_WRAPPER (L571-L589):
│       └── 解析 IE_WIDE_BW_CH_SWITCH
└── 无返回值 (VOID)

异常路径:
  L522-L524: sta_profile==NULL → return
  L567-L568: 解析ext CSA失败 → return
```

---

### 链13：`sta_mld_insert_link` (L598-L665)

```
sta_mld_insert_link(mld, peer, ml_info, own_idx, peer_idx, setup_wcid, set_up_link, link_num)
├── 1. 参数校验: own_idx/peer_idx越界 → return -1 (L605-L609)
├── 2. if own link未使用 → return -1 (L612-L616)
├── 3. 填充peer单link信息 (L618-L625)
│   ├── peer->single_link[own_idx].active = 1
│   ├── COPY_MAC_ADDR link_addr
│   └── 拷贝 sta_ctrl/bcn_interval/dtim_count/dtim_period/nstr_bmap/link_id
├── 4. tmp_wdev = own_links[own_idx].wdev (L631)
├── 5. ad = sys_handle (L632)
├── 6. if MAC表满 → return -1 (L633-L637)
├── 7. MacTableLookup(ad, link_addr) [L639]
│   └── 定义: mgmt_entrytb.c:534
├── 8. if pEntry==NULL → MacTableInsertEntry [L646-L647]
│   └── 定义: mgmt_entrytb.c:967
│   │   └── 参数: addr, wdev, ENTRY_INFRA, OPMODE_STA, TRUE, peer->idx, mld_addr
│   ├── if pEntry成功 (L648-L656)
│   │   ├── peer->single_link[own_idx].priv_ptr = pEntry (L649)
│   │   ├── if tmp_wdev==set_up_link->wdev → *setup_wcid = pEntry->wcid (L650-L651)
│   │   └── pEntry->mlo.link_info.link_id = ml_info->link[peer_idx].link_id (L652)
│   └── pEntry已经存在 → log (L659-L662)
├── 9. (*link_num)++ (L663)
└── return 0 (L664)

异常路径:
  L605-L609: idx越界 → return -1
  L612-L616: own link未启用 → return -1
  L633-L637: MAC表满 → return -1
  L656-L658: MacTableInsertEntry失败 → pEntry==NULL, log, link_num不变
```

---

### 链14：`sta_parse_multi_link_per_sta_profile` (L667-L835)

```
sta_parse_multi_link_per_sta_profile(per_sta_pf, pf_len, ml_info, link_num)
├── 1. hex_dump (L678-L679)
├── 2. if pf_len >= sizeof(sta_ctrl) (L681)
│   ├── 提取 sta_ctrl, cpu_to_le16 (L684-L686)
│   ├── link_id = GET_DOT11BE_ML_PER_STA_CTRL_LINK_ID(sta_ctrl) [L688]
│   ├── ml_link = &ml_info->link[*link_num] (L693)
│   ├── ml_link->link_id = link_id; active=TRUE; sta_ctrl记录 (L695-L697)
│   ├── (*link_num)++ (L698)
│   ├── if type==ML_CTRL_TYPE_BASIC (L700-L807)
│   │   ├── 解析 STA Info Length (L702-L708)
│   │   ├── MAC地址 (if present) (L711-L720)
│   │   ├── Beacon Interval (if present) (L722-L735)
│   │   ├── TSF Offset (if present) (L738-L749)
│   │   ├── DTIM (if present) (L751-L762)
│   │   ├── NSTR (if present) (L766-L792)
│   │   └── BSS Change Count (if present) (L796-L807)
│   ├── elif type==ML_CTRL_TYPE_RECONFIG (L808-L819)
│   │   ├── 解析 STA Info Length + link_id + reconfig_type
│   │   └── return 0 (D3.0 reconfig无sta profile)
│   └── 拷贝 STA Profile (L822-L827)
└── return 0 (L834)

异常路径:
  L703, L713, L727, L742, L754, L771, L784, L800, L811, L825: total_len溢出 → return -1
```

---

### 链15：`sta_parse_multi_link_ie` (L837-L1138) — ML IE解析核心

```
sta_parse_multi_link_ie(ml_ie, frag_info, ml_info)
├── 1. if Eid!=IE_WLAN_EXTENSION → return -1 (L851)
├── 2. 计算ml_ie_len, ml_ie_end (L852-L853)
├── 3. if eid_ext==EID_EXT_EHT_MULTI_LINK (L855)
│   ├── 3a. pos跳过EID头 (L861)
│   ├── 3b. 读取 Multi-Link Control (L863-L872)
│   │   └── mld_ctrl -> ml_info->type, ml_info->pres_bmap
│   ├── #ifdef DOT11_BE_D12 (L881)
│   │   └── 读取 Common Info Length (L883-L895)
│   ├── 3c. switch(ml_info->type) (L896-L1052)
│   │   ├── case ML_CTRL_TYPE_BASIC (L897-L1017):
│   │   │   ├── 读取 MLD MAC地址 (L899-L910)
│   │   │   ├── if present_bmap & LINK_ID → 读取 (L913-L926)
│   │   │   ├── if present_bmap & BSS_CHG_CNT → 读取 (L929-L942)
│   │   │   ├── if present_bmap & MD_SYNC_DELAY → 读取 (L944-L961)
│   │   │   ├── if present_bmap & EML_CAPS → 读取, 设置emlsr_sup (L964-L981)
│   │   │   ├── if present_bmap & MLD_CAPS_N_OP → 读取 (L984-L1000)
│   │   │   └── if present_bmap & MLD_ID → 读取 (L1003-L1016)
│   │   ├── case ML_CTRL_TYPE_PROBE_REQ (L1019-L1035):
│   │   │   └── if MLD_ID present → 读取
│   │   ├── case ML_CTRL_TYPE_RECONFIG (L1036-L1048):
│   │   │   └── if MLD_MAC_ADDR present → 读取
│   │   └── default (L1049-L1052): error log
│   ├── 3d. hex_dump (L1054-L1055)
│   ├── 3e. 分配 sub_ie_buf (L1059-L1065)
│   ├── 3f. while遍历 Per-STA Profile子IE (L1066-L1118)
│   │   ├── case SUB_IE_MLD_PER_STA_PROFILE (L1070-L1111)
│   │   │   ├── if Len==MAX_LEN_OF_IE_DATA → 需defrag (L1071-L1097)
│   │   │   │   ├── 累计碎片总长度检查 (L1074-L1091)
│   │   │   │   │   └── if超限 → os_free_mem; NdisZeroMemory; return -1
│   │   │   │   └── defrag_multi_link_per_sta_profile [L1093-L1094]
│   │   │   │       └── 定义: bss_mngr_element.c:1529
│   │   │   └── else (L1098-L1102): 无碎片, 直接用
│   │   │   └── sta_parse_multi_link_per_sta_profile(pf_pos, sub_ie_len, ml_info, &link_num) [L1103]
│   │   │       └── 定义: 本文件L667
│   │   │       └── 失败 → os_free_mem; NdisZeroMemory; return -1
│   │   └── default (L1114-L1117): unsupported sub_eid
│   └── 3g. os_free_mem(sub_ie_buf) (L1122-L1123)
├── else → return -1 (L1128-L1131)
└── return 0 (L1138)

异常路径:
  L851: 非WLAN_EXTENSION → return -1
  L856-L860: 越界 → return -1
  L865-L869, L884-L888, L900-L904, L915-L919, L930-L935, L948-L953, 
  L967-L972, L987-L992, L1005-L1009, L1023-L1027, L1039-L1043: 
  total_len溢出 → NdisZeroMemory ml_info; return -1
  L1060-L1065: 内存分配失败 → 清零; return -1
  L1084-L1091: Per-STA超长 → 释放内存; 清零; return -1
  L1103-L1109: 解析profile失败 → 释放内存; 清零; return -1
```

---

### 链16：`sta_mld_conn_req` (L1140-L1384) — 连接请求核心

```
sta_mld_conn_req(wdev, mld_conn)
├── 1. if mld!=&mld_device → return -1 (L1156-L1157)
├── 2. set_up_link = get_sta_mld_link_by_wdev(mld, wdev) [L1159, 定义L142]
│   └── if NULL → return -1 (L1161-L1162)
├── 3. if peer_mld.valid → sta_mld_disconn_req(wdev) [L1165-L1166, 定义L184]
├── 4. if t2l_ie → parse_tid_to_link_map_ie(mld_conn->t2l_ie, &t2l_info) [L1169-L1172]
├── 5. if ml_ie (L1174)
│   ├── 5a. os_alloc_mem ml_info + NdisZeroMemory (L1177-L1183)
│   │   └── 失败 → return -1
│   ├── 5b. sta_parse_multi_link_ie(mld_conn->ml_ie, mld_conn->ml_frag_info, ml_info) [L1184]
│   │   └── 定义: 本文件L837
│   │   └── 失败 → os_free_mem; return -1
│   ├── 5c. set_up_link->is_setup_link = 1 (L1189)
│   ├── 5d. 填充 peer_mld 信息 (L1191-L1200)
│   │   ├── COPY_MAC_ADDR peer->mld_addr = ml_info->mld_addr
│   │   ├── peer->valid = 1; idx=PEER_AP_MLD_IDX; aid=idx+START_MLD_STA_AID
│   │   ├── peer->set_up_link = set_up_link
│   │   └── BAOriTID=BARecTID=0
│   ├── 5e. os_alloc_mem ie_list (L1203-L1208)
│   │   └── 失败 → os_free_mem(ml_info); return -1
│   ├── 5f. for i解析每个link的sta profile (L1210-L1255)
│   │   ├── if ml_link->active==FALSE → break
│   │   ├── if link_addr匹配 → with_setup_link_info=1 (L1218-L1222)
│   │   ├── sta_profile_len校验 (L1227-L1232)
│   │   │   └── ≤4 → 释放ml_info和ie_list; return -1
│   │   ├── NdisZeroMemory ie_list (L1235)
│   │   ├── sta_parse_sta_profile_cap(sta_profile, sta_profile_len, ie_list, 0) [L1236]
│   │   │   └── 定义: 本文件L341
│   │   ├── eht_calculate_ch_band(&ie_list->cmm_ies, &ch_band) [L1237]
│   │   │   └── 定义: mgmt_eht.c:2046, eht.h:395
│   │   │   └── 失败 → 释放; return -1
│   │   ├── ml_link->ch_band = ch_band (L1244)
│   │   ├── eht_calculate_channel(&ie_list->cmm_ies, &channel) [L1246]
│   │   │   └── 定义: mgmt_eht.c:2066, eht.h:397
│   │   │   └── 失败 → 释放; return -1
│   │   └── ml_link->channel = channel (L1251)
│   ├── 5g. if !with_setup_link_info 补setup link info (L1257-L1270)
│   ├── 5h. 先插入setup link (L1273-L1299)
│   │   ├── for i遍历own_links
│   │   │   ├── if !setup_link → continue; if unused → continue
│   │   │   ├── own_ch_band = wlan_config_get_ch_band(mld->mld_own_links[i].wdev)
│   │   │   │   └── 定义: config_phy.c:269
│   │   │   ├── pad = sys_handle
│   │   │   ├── for j遍历peer links, 匹配band+channel
│   │   │   │   ├── IsValidChannel(pad, channel, wdev) [L1286]
│   │   │   │   │   └── 定义: rt_channel.c:2697
│   │   │   │   ├── if !MacTableLookup(pad, link_addr) [L1290]
│   │   │   │   │   └── 定义: mgmt_entrytb.c:534
│   │   │   │   └── sta_mld_insert_link(mld, peer, ml_info, i, j, &setup_wcid, set_up_link, &link_num) [L1294]
│   │   │   │       └── 定义: 本文件L598
│   ├── 5i. 插入其他link (L1302-L1327)
│   │   └── 同setup link逻辑, 跳过setup_link自身
│   ├── 5j. 填充每个entry的mlo信息 (L1330-L1368)
│   │   └── for i遍历各link
│   │   │   └── pEntry = peer->single_link[i].priv_ptr
│   │   │   │   if !pEntry → continue
│   │   │   │   mld_entry_ctrl = mld_entry_ctrl_get() [L1334]
│   │   │   │       └── 定义: mgmt_entrytb.c:3672
│   │   │   │   spin_lock_bh(&mld_entry_ctrl->mld_entry_lock) [L1338] ← 锁操作
│   │   │   │   mld_entry = get_mld_entry_by_mac(peer->mld_addr) [L1339]
│   │   │   │       └── 定义: mgmt_entrytb.c:3752
│   │   │   │   if mld_entry存在 (L1340-L1349)
│   │   │   │   │   ├── create_mld_entry() [L1341]
│   │   │   │   │   │   └── 定义: mgmt_entrytb.c:3769
│   │   │   │   │   ├── update_mld_entry_apcli(mld_entry, new_mld_entry, wdev, i, link_num, &flag_once, setup_wcid) [L1343]
│   │   │   │   │   │   └── 定义: mgmt_entrytb.c:3858
│   │   │   │   │   ├── hlist_replace_rcu(&mld_entry->hlist, &new_mld_entry->hlist) [L1344] ← RCU替换
│   │   │   │   │   ├── update_link_mld_entry(new_mld_entry) [L1345]
│   │   │   │   │   │   └── 定义: mgmt_entrytb.c:3835
│   │   │   │   │   └── mt_call_rcu(&mld_entry->rcu, free_mld_entry) [L1346]
│   │   │   │   │       └── free_mld_entry定义: mgmt_entrytb.c:3909
│   │   │   │   else (L1350-L1360)
│   │   │   │   │   ├── create_mld_entry() [L1351]
│   │   │   │   │   ├── update_mld_entry_apcli(NULL, mld_entry, ...) [L1353]
│   │   │   │   │   ├── hlist_add_head_rcu [L1355] ← RCU新增
│   │   │   │   │   └── update_link_mld_entry(mld_entry) [L1356]
│   │   │   │   spin_unlock_bh(&mld_entry_ctrl->mld_entry_lock) [L1361] ← 解锁
│   │   │   │   fill_peer_mlo_info(peer, link_num, ..., &pEntry->mlo) [L1362-L1363]
│   │   │   │       └── 定义: 本文件L319
│   │   │   │   bss_mngr_peer_integrity_check(pEntry) [L1366]
│   │   │       └── 定义: bss_mngr_main.c:162
│   ├── 5k. mld_conn->mld_sta_idx = peer->idx (L1373-L1374)
│   ├── 5l. os_free_mem(ml_info); os_free_mem(ie_list) (L1378-L1381)
└── return 0 (L1383)

异常路径:
  L1156-L1157: mld不匹配 → -1
  L1159-L1162: setup_wdev找不到 → -1
  L1165-L1166: sta_mld_disconn_req内部失败(但不会阻止流程)
  L1178-L1182: ml_info分配失败 → -1
  L1184-L1187: sta_parse_multi_link_ie失败 → 释放; -1
  L1204-L1207: ie_list分配失败 → 释放; -1
  L1227-L1232: sta_profile_len≤4 → 释放; -1
  L1237-L1243: eht_calculate_ch_band失败 → 释放; -1
  L1246-L1249: eht_calculate_channel失败 → 释放; -1
  L1338-L1361: spin_lock_bh/spin_unlock_bh保护临界区
```

---

### 链17：`sta_mld_set_up_wdev_check` (L1386-L1405)

```
sta_mld_set_up_wdev_check(wdev, pEntry)
├── if mld!=&mld_device → return TRUE (L1392-L1393)
├── if pEntry && mlo_en (L1395)
│   ├── link = get_sta_mld_link_by_wdev(mld, wdev) [L1396, 定义L142]
│   ├── if link && link->is_setup_link → ret=TRUE (L1398-L1399)
│   └── else → ret=FALSE (L1400-L1401)
└── return ret (L1404)
```

---

### 链18：`sta_build_multi_link_per_sta_profile` (L1406-L1504) — static，构建每链路profile

```
sta_build_multi_link_per_sta_profile(tdev, pos)
├── 初始化 ie_info (L1418-L1421)
├── 1. NdisMoveMemory CapabilityInfo (L1423)
├── 2. build_support_rate_ie(tdev, ...) [L1425]
├── 3. build_support_ext_rate_ie(tdev, ...) [L1426-L1427]
├── #ifdef DOT11_N_SUPPORT (L1430)
│   ├── if WMODE_CAP_N → build_ht_ies(pAd, &ie_info) [L1432-L1434]
│   ├── if WMODE_CAP_N (L1439)
│   │   └── #ifdef DOT11_VHT_AC (L1440)
│   │       ├── #if defined(TXBF_SUPPORT) && defined(VHT_TXBF_SUPPORT)
│   │       │   ├── wlan_config_get_etxbf(tdev) [L1442]
│   │       │   └── bf_is_support()/wlan_config_set_etxbf() [L1444-L1445]
│   │       ├── build_vht_ies(pAd, &ie_info) [L1448]
│   │       └── wlan_config_set_etxbf恢复 (L1452)
│   └── #ifdef DOT11_HE_AX (L1457)
│       ├── if WMODE_CAP_AX
│       │   ├── build_he_cap_ie(tdev, pos) [L1461]
│       │   ├── #ifdef CONFIG_6G_SUPPORT (L1463)
│       │   │   ├── build_he_6g_cap_ie(tdev, pos) [L1465]
│       │   │   └── #ifdef MBO_SUPPORT → build_supp_op_class_ie [L1468]
│       │   └── #endif
│       ├── elif WMODE_CAP_6G (L1475)
│       │   ├── build_he_cap_ie(tdev, pos) [L1478]
│       │   ├── #ifdef CONFIG_6G_SUPPORT (L1480)
│       │   │   ├── build_he_6g_cap_ie(tdev, pos) [L1482]
│       │   │   └── #ifdef MBO_SUPPORT → build_supp_op_class_ie [L1485]
│       │   └── #endif
│       └── #ifdef DOT11_EHT_BE (L1491)
│           └── if WMODE_CAP_BE → eht_build_cap_ie(tdev, pos) [L1492-L1496]
└── return sub_ie_len (L1503)
```

---

### 链19：`sta_mld_build_multi_link_ie` (L1505-L1815) — 构建ML IE核心

```
sta_mld_build_multi_link_ie(pos, wdev, type)
├── 1. if mld!=&mld_device → return 0 (L1528-L1529)
├── 2. if type非法 → return 0 (L1531-L1533)
├── 3. 构建EID头 + 初始化ml_info (L1535-L1541)
├── 4. 设置ML Control (L1543-L1559)
│   ├── if BMGR_QUERY → type=BASIC (L1543-L1547)
│   ├── #ifdef DOT11_BE_D10 → SET_MLD_MAC_PRESENT (L1549-L1551)
│   ├── present_bmap: EML_CAPS (if emlsr), MLD_CAPS_N_OP (if BASIC) (L1553-L1557)
│   └── cpu_to_le16(ml_ctrl) (L1559)
├── 5. if type!=PROBE_REQ → 构建Common Info (L1562-L1628)
│   ├── COPY_MAC_ADDR mld_addr (L1561)
│   ├── NdisMoveMemory ml_info (L1563)
│   ├── if EML_CAPS present → 填充eml_caps (L1570-L1584)
│   ├── if MLD_CAPS_N_OP present (L1586-L1623)
│   │   ├── 计算str_link_num (L1593-L1604)
│   │   ├── SET_MAX_LINKS; SET_SRS_SUP (L1606-L1607)
│   │   ├── SET_TID2LNK_NEGO_SUP (L1609-L1613)
│   │   └── cpu_to_le16 → NdisMoveMemory (L1619-L1622)
│   └── #ifdef DOT11_BE_D12 → comm_info_len (L1625-L1628)
├── else (type==PROBE_REQ) (L1629-L1653)
│   └── 构建MLD ID (L1646-L1652)
├── 6. if BASIC || PROBE_REQ (L1655)
│   ├── 6a. if PROBE_REQ → 从scan table获取RNR ML参数 (L1657-L1706)
│   │   ├── BssSsidTableSearchByBSSID (L1664)
│   │   └── 遍历rnr_ml_parms收集匹配的ML参数 (L1669-L1703)
│   ├── 6b. for i=0..MLD_LINK_MAX-1构建Per-STA Profile (L1709-L1801)
│   │   ├── if BASIC && (unused/非active/setuplink) → continue (L1715-L1724)
│   │   ├── 构建sub_eid头 (L1727-L1730)
│   │   ├── if BASIC → SET_PER_STA_CTRL (L1732-L1741)
│   │   ├── else (PROBE_REQ) → 设置ML参数 (L1742-L1758)
│   │   ├── NdisMoveMemory ctrl (L1760)
│   │   ├── if PROBE_REQ → continue (L1764-L1768)
│   │   ├── #ifdef DOT11_BE_D12 → sta_info_len (L1770-L1789)
│   │   ├── COPY_MAC_ADDR if_addr (L1775)
│   │   ├── NSTR bitmap (L1779-L1785)
│   │   ├── sta_build_multi_link_per_sta_profile(tdev, pos) [L1792, 定义L1406]
│   │   ├── if 超MAX_LEN → frag_multi_link_per_sta_profile [L1796]
│   │   │   └── 定义: bss_mngr_element.c:1473
│   │   └── else → 正常累积 (L1797-L1800)
│   ├── 6c. IE总长检查 (L1803-L1810)
│   │   └── if >2+MAX_LEN → fragment_information_element [L1807]
│   │       └── 定义: mgmt_eht.c:1742
└── return total_ie_len (L1814)

异常路径:
  L1528-L1529: mld不匹配 → return 0
  L1531-L1533: type非法 → return 0
  L1681-L1687: per_sta_pf_cnt达到上限 → break
  L1794-L1796: sta_profile超MAX_LEN → 触发fragmentation
  L1805-L1808: total_ie_len超限 → fragment_information_element
```

---

### 链20：`sta_mld_link_sync` (L1818-L1922) — 链路同步

```
sta_mld_link_sync(wdev_src, pEntry_src)
├── 1. NULL校验 + mld校验 → return -1 (L1828-L1832)
├── 2. 查找pEntry_src对应的link索引 (L1834-L1843)
│   └── 未找到 → return -1 (L1842-L1843)
├── 3. pAd_src = wdev_src->sys_handle (L1845)
├── 4. NULL校验 → return -1 (L1847-L1851)
├── 5. tr_src = tr_entry_get(pAd_src, pEntry_src->wcid) [L1853]
├── 6. pStaCfg_src = GetStaCfgByWdev(pAd_src, wdev_src) [L1854]
│   └── NULL → return -1 (L1856-L1860)
├── 7. for i遍历所有active link (L1862-L1918)
│   ├── pDestEntry = peer->priv_ptr (L1864)
│   ├── skip src (L1867-L1868)
│   ├── pDestwdev, pAd_dest (L1870-L1876)
│   ├── tr_dest = tr_entry_get(pAd_src, pDestEntry->wcid) [L1878]
│   ├── pStaCfg_dst (L1879-L1881)
│   ├── 同步安全/状态信息 (L1883-L1912)
│   │   ├── PortSecured, AKMMap, PairwiseCipher (L1883-L1885)
│   │   ├── tr_dest->PortSecured (L1886)
│   │   ├── pStaCfg_dst->ApcliInfStat, StaActive, Bssid (L1887-L1895)
│   │   ├── INFRA_ON状态 (L1896-L1899)
│   │   ├── Ssid同步 (L1900-L1903)
│   │   ├── pDestEntry安全同步 (L1905-L1906)
│   │   ├── #ifdef DOT11W_PMF_SUPPORT → PmfCfg (L1908-L1910)
│   │   └── NdisCopyMemory vendor_ie (L1912)
└── return 0 (L1921)

异常路径:
  L1828-L1829: pEntry_src NULL → -1
  L1831-L1832: mld不匹配 → -1
  L1842-L1843: link未找到 → -1
  L1847-L1851: pAd_src NULL → -1
  L1856-L1860: pStaCfg_src NULL → -1
  L1874-L1876: pAd_dest NULL → continue
  L1880-L1881: pStaCfg_dst NULL → continue
```

---

### 链21：`sta_mld_update_rx_bcn_time` (L1942-L1973)

```
sta_mld_update_rx_bcn_time(pwdev, rx_bcn_type)
├── 参数校验 (L1948-L1953) → return -1
├── setup_wdev = get_sta_mld_setup_wdev(pwdev->mld_dev) [L1955, 定义L120]
├── if setup_wdev有效 (L1956-L1968)
│   ├── pad = setup_wdev->sys_handle (L1957)
│   ├── sta_cfg = GetStaCfgByWdev(pad, setup_wdev) [L1958]
│   ├── if sta_cfg (L1959-L1963)
│   │   ├── if RX_TIME → NdisGetSystemUpTime(&ApCliRcvBeaconTime) [L1961]
│   │   └── if RX_ENQ_TIME → NdisGetSystemUpTime(&ApCliRcvBeaconTime_MlmeEnqueueForRecv) [L1963]
│   └── else → return -1 (L1964-L1967)
├── else → log "none-mlo" (L1969-L1970)
└── return 0 (L1972)

异常路径:
  L1948-L1952: 参数无效 → -1
  L1964-L1967: sta_cfg NULL → -1
```

---

### 链22：`sta_mld_link_up` (L1976-L2024)

```
sta_mld_link_up(wdev, pEntry)
├── if mld!=&mld_device → return -1 (L1989-L1990)
├── 1. 查找pEntry索引 (L1992-L2001)
│   └── 未找到 → return -1 (L2000-L2001)
├── 2. for i遍历所有active+used link (L2003-L2021)
│   ├── pCurEntry = peer->priv_ptr (L2005)
│   └── pCurwdev = own_links[i].wdev (L2006)
│   ├── if pCurEntry && wdev_ops->linkup (L2007)
│   │   ├── ops: pCurwdev->wdev_ops->linkup(pCurwdev, pCurEntry) [L2011]
│   │   │   └── 函数指针 → 由wdev_ops实现者定义
│   │   └── #if defined(MTK_MLO_MAP_SUPPORT) && defined(DOT11_EHT_BE) (L2012-L2018)
│   │       ├── tr_entry_get(pAd, pCurEntry->wcid) [L2015]
│   │       ├── pApCliEntry = StaCfg[tr_entry->func_tb_idx] (L2016)
│   │       └── wapp_send_ap_join_event(pAd, pApCliEntry) [L2017]
└── return 0 (L2023)

异常路径:
  L1989-L1990: mld不匹配 → -1
  L2000-L2001: pEntry未找到 → -1
```

---

### 链23：`sta_mld_link_down` (L2026-L2069)

```
sta_mld_link_down(wdev)
├── if mld不匹配 或 peer无效 → return 0 (L2032-L2033)
├── 1. for i遍历own_links (L2035-L2046)
│   ├── if used (L2036)
│   │   ├── pCurwdev (L2037)
│   │   ├── if wdev_ops->linkdown && wdev!=pCurwdev (L2038-L2039)
│   │   │   └── ops: pCurwdev->wdev_ops->linkdown(pCurwdev) [L2043]
│   │   │       └── 函数指针
├── 2. 释放 probe_req_ml_ie.buf (L2047-L2051)
├── 3. 释放 assoc_req_ml_ie.buf (L2052-L2056)
├── 4. 清理 peer_mld 信息 (L2058-L2066)
│   ├── valid=0; idx=0; aid=0; emlsr=0
│   ├── os_zero_mem mld_addr
│   └── BAOriTID = BARecTID = 0
└── return 0 (L2068)
```

---

### 链24-28：`sta_mld_connect_act`, `sta_mld_disconnect_act`, `sta_mld_ba_*` 系列

模式高度统一：遍历所有active link → 通过函数指针调用。

```
sta_mld_connect_act(wdev, pEntry)          [L2071]
├── mld校验 → -1
├── 查找pEntry索引 → 未找到-1
├── for遍历 → wdev_ops->conn_act(pCurwdev, pCurEntry) [L2100] (函数指针)
└── return 0

sta_mld_disconnect_act(wdev, pEntry)       [L2109]
├── mld校验 → -1
├── 查找pEntry索引 → 未找到-1
├── for遍历 → wdev_ops->disconn_act(pCurwdev, pCurEntry) [L2138] (函数指针)
│   └── #ifdef CONFIG_MAP_SUPPORT: bh_ready_sent=FALSE
└── return 0

sta_mld_ba_ori_setup(wdev, pEntry, TID, TimeOut)  [L2148]
├── mld校验 → -1
├── 查找pEntry索引 → 未找到-1
├── 寻找master_link的entry和wdev → NULL则-1
├── ba_ori_session_start(pAd, mld_master_entry->wcid, TID) [L2198]
│   └── 定义: ba_action.c:3763
└── return 0

sta_mld_ba_resrc_ori_add(wdev, pEntry, TID, wsize, amsdu, TimeOut)  [L2207]
├── 同模式
├── ba_resrc_ori_add(pAd, wcid, TID, wsize, amsdu, TimeOut) [L2258]
│   └── 定义: ba_action.c (未精确匹配到定义点)
└── return 0

sta_mld_ba_resrc_rec_add(wdev, pEntry, ...)   [L2267]
├── 同模式
├── ba_resrc_rec_add(pAd, wcid, TID, TimeOut, StartSeq, rec_ba_wsize) [L2317]
└── return 0

sta_mld_ba_resrc_ori_del(wdev, pEntry, TID, bPassive)  [L2326]
├── 同模式
├── ba_resrc_ori_del(pAd, wcid, TID) [L2376]
│   └── 定义: ba_action.c:2028 — return BOOLEAN
│   └── 失败 → return -1
└── return 0

sta_mld_ba_resrc_rec_del(wdev, pEntry, TID, bPassive)  [L2386]
├── 同模式
├── ba_resrc_rec_del(pAd, wcid, TID) [L2436]
│   └── 定义: ba_action.c:2485 — return BOOLEAN
│   └── 失败 → return -1
└── return 0

sta_mld_ba_add_to_asic(wdev, pEntry, TID, Seq, BAWinSize, type, amsdu_en)  [L2447]
├── mld校验 → -1
├── 查找pEntry索引 → 未找到-1
├── for遍历所有active link
│   ├── RTMP_ADD_BA_SESSION_TO_ASIC(pAd, wcid, TID, Seq, BAWinSize, type, amsdu_en) [L2494]
│   │   └── 宏定义 → ASIC BA添加
│   └── NULL校验 → 失败-1
└── return 0

sta_mld_ba_del_from_asic(wdev, pEntry, TID, type, amsdu_en)  [L2506]
├── 同模式
├── RTMP_DEL_BA_SESSION_FROM_ASIC(pAd, wcid, TID, type, amsdu_en) [L2550]
│   └── 宏定义 → ASIC BA删除
└── return 0

异常路径(统一):
  mld不匹配 → -1
  pEntry未找到 → -1
  master_link(wdev/entry) NULL → -1
```

---

### 链29：`sta_update_mld_group_id` (L2561-L2609)

```
sta_update_mld_group_id(group_id)
├── if group_id越界 → return -1 (L2566-L2571)
├── 1. 查找group_id是否已使用 (L2574-L2577)
├── 2. if未使用 → 更新到used_mld_grp_ids (L2579-L2603)
│   ├── idx = used_mld_grp_idx (L2580)
│   ├── used_mld_grp_ids[idx] = group_id (L2581)
│   ├── used_mld_grp_idx++ (L2582)
│   ├── if溢出 → return -1 (L2584-L2589)
│   └── 找到下一个未用的mld_grp_idx (L2592-L2603)
│       └── return 0 (L2601)
└── return 0 (L2608)
```

---

### 链30：`mlo_sta_sync_channel` (L2611-L2655) — static

```
mlo_sta_sync_channel(pAd, pEntry, channel)
├── wdev = pEntry->wdev (L2613)
├── if !wdev → return (L2617-L2621)
├── if channel != wdev->channel (L2626-L2654)
│   ├── if IsValidChannel(pAd, channel, wdev) (L2627)
│   │   ├── for遍历wdev_list, 清理AP STA (L2628-L2632)
│   │   │   └── MacTableResetNonMapWdev(pAd, tdev) [L2632]
│   │   ├── wdev->channel = channel (L2634)
│   │   ├── wdev_sync_prim_ch(pAd, wdev) [L2635]
│   │   │   └── 定义: wdev.c:900
│   │   ├── wlan_operate_set_prim_ch(wdev, wdev->channel) [L2636]
│   │   │   └── 定义: 未在src中找到定义(可能在os层)
│   │   └── #ifdef CONFIG_MAP_SUPPORT (L2637)
│   │       ├── 设置map_indicate_channel_change标记 (L2639-L2648)
│   └── else → log (L2653-L2654)
```

---

### 链31：`sta_sync_ie_to_no_setup_entry` (L2657-L2755) — static

```
sta_sync_ie_to_no_setup_entry(pAd, pEntry, cmm_ies)
├── 1. 解析HT OP获取extChan/channel (L2668-L2672)
├── 2. 解析EHT OP获取cenChan_6g (L2674-L2677)
├── 3. 解析HE 6G获取channel (L2679-L2683)
├── 4. if channel==0 → return (L2685-L2689)
├── 5. 处理extChan_6g (L2691-L2696)
├── 6. if 2.4G HT40 → update_ht_extchan_cfg/apply_ht_extchan_cfg (L2698-L2705)
│   └── 定义: rt_channel.c:3436/3480
├── 7. if 6G BW320 → update_ht_extchan_cfg/apply_ht_extchan_cfg (L2707-L2713)
├── 8. mlo_sta_sync_channel(pAd, pEntry, channel) [L2716, 定义L2611]
├── 9. if HT cap → NdisMoveMemory+ht_mode_adjust+set_sta_ht_cap (L2718-L2724)
├── 10. if VHT cap → sta_vht_mode_adjust+update_peer_vht_caps+debugshow (L2726-L2732)
├── 11. update_peer_support_mcs (L2734)
├── 12. if AX → HE caps sync + he_mode_adjust (L2735-L2743)
├── 13. if BE → eht_update_peer_caps + eht_mode_adjust (L2745-L2749)
├── 14. if EDCA → 拷贝到pApCliEntry (L2750-L2754)
└── 无返回值
```

---

### 链32：`sta_sync_mlo_comm_cap` (L2757-L2827)

```
sta_sync_mlo_comm_cap(pAd, pEntry, cmm_ies, pEdcaParm)
├── 1. NULL校验 → return -1 (L2767-L2771)
├── 2. mt_rcu_read_lock() [L2772] ← RCU读锁
├── 3. if mlo_en → mld_entry = rcu_dereference(pEntry->mld_entry) [L2774]
├── 4. if !mld_entry → mt_rcu_read_unlock(); return -1 (L2775-L2780)
├── 5. 复制mld_link_entry数组 (L2781-L2782)
├── 6. mt_rcu_read_unlock() [L2783]
├── 7. for idx遍历各link (L2785-L2824)
│   ├── skip NULL或自身 (L2787-L2788)
│   ├── HT cap同步: ht_mode_adjust + set_sta_ht_cap (L2791-L2797)
│   ├── VHT cap同步: sta_vht_mode_adjust + update_peer_vht_caps (L2798-L2804)
│   ├── update_peer_support_mcs (L2805)
│   ├── AX cap同步: update_peer_he_caps/6g + he_mode_adjust (L2806-L2814)
│   ├── BE cap同步: eht_update_peer_caps + eht_mode_adjust (L2815-L2819)
│   └── EDCA同步 (L2820-L2823)
└── return 0 (L2826)

异常路径:
  L2767-L2771: 参数NULL → -1
  L2775-L2780: mld_entry NULL → unlock; -1
```

---

### 链33：`sta_sync_mld_per_link_cap` (L2829-L2915)

```
sta_sync_mld_per_link_cap(pEntry, ml_info, comm_ies)
├── NULL校验 + pAd获取 (L2841-L2852)
├── os_alloc_mem ie_list (L2854-L2858)
├── mt_rcu_read_lock() [L2860]
├── mld_entry = rcu_dereference(pEntry->mld_entry) [L2862]
├── if !mld_entry → unlock; os_free_mem; return (L2863-L2868)
├── 复制link_entry数组 (L2870-L2871)
├── mt_rcu_read_unlock() [L2872]
├── for i遍历各link (L2874-L2911)
│   ├── skip自身 (L2878-L2879)
│   ├── if NULL或非mlo → continue (L2881-L2882)
│   ├── for j遍历ml_info link (L2884-L2910)
│   │   ├── if !active → continue
│   │   ├── if MAC不匹配 → continue
│   │   ├── 解析sta_profile (L2892-L2909)
│   │   │   ├── if HE cap存在 → SET_HE_CAPS_EXIST (L2901-L2904)
│   │   │   ├── sta_parse_sta_profile_cap(sta_profile, ..., 1) [L2906, 定义L341]
│   │   │   ├── pAd = sys_handle (L2908)
│   │   │   └── sta_sync_ie_to_no_setup_entry(pAd, non_setup_link_pEntry, &ie_list->cmm_ies) [L2909, 定义L2657]
├── os_free_mem(ie_list) (L2913-L2914)
└── 无返回值

异常路径:
  L2841-L2845: NULL参数 → return
  L2849-L2852: pAd NULL → return
  L2854-L2858: ie_list分配失败 → return
  L2863-L2868: mld_entry NULL → unlock; 释放; return
```

---

### 链34：`sta_sync_mlo_csa_channel` (L2916-L2936)

```
sta_sync_mlo_csa_channel(pAd, pEntry)
├── if new_channel有效 && channel不同 && Ch_Switching未进行 (L2920-L2922)
│   ├── 设置apidx (L2923)
│   ├── RTEnqueueInternalCmd(pAd, CMDTHREAD_APCLI_MLO_CSA_SWITCH_CHANNEL, &apidx, sizeof(UCHAR)) [L2930]
│   │   └── 排队内部命令→异步切换信道
│   └── Ch_Switching = TRUE (L2934)
```

---

### 链35：`sta_sync_mld_per_link_mlo_csa` (L2938-L3007)

```
sta_sync_mld_per_link_mlo_csa(pEntry, ml_info)
├── NULL校验 + pSelfAd获取 (L2950-L2961)
├── mt_rcu_read_lock → mld_entry获取 → 复制link_entry → unlock (L2963-L2973)
├── for i遍历link_entry (L2975-L3006)
│   ├── skip自身/NULL (L2979-L2980)
│   ├── for band_id遍历ml_info (L2982-L3005)
│   │   ├── if !active → continue
│   │   ├── link_id = GET_LINK_ID(sta_ctrl) (L2988)
│   │   ├── if i==link_id (L2995)
│   │   │   ├── if !bIEEE80211H → continue (L2997-L2999)
│   │   │   ├── sta_sync_sta_profile_mlo_csa(pDestAd, sta_profile, ..., 0) [L3001, 定义L515]
│   │   │   └── sta_sync_mlo_csa_channel(pDestAd, non_setup_link_pEntry) [L3002, 定义L2916]
└── 无返回值
```

---

### 链36：`mld_parse_per_link_cap` (L3010-L3175)

```
mld_parse_per_link_cap(pAd, ie_list, ml_info)
├── NULL校验 (L3024-L3032)
├── os_alloc_mem ml_ie_info + link_ie_list (L3034-L3044)
├── 1. parse_multi_link_ie(ie_list->cmm_ies.ml_ie, &ml_frag_info, ml_ie_info) [L3049-L3050]
│   └── 定义: bss_mngr_element.c:1796 — 与本地sta_parse_multi_link_ie不同
│   └── 失败 → goto end
├── 2. COPY_MAC_ADDR ml_info->mld_addr (L3058)
├── 3. for link_id=0..MAX_BAND_NUM-1 (L3060-L3163)
│   ├── ml_link = &ml_ie_info->link[link_id]
│   ├── if !active → continue
│   ├── if sta_profile_len≤4 → continue (L3067-L3071)
│   ├── NdisZeroMemory link_ie_list + channel=0 (L3073-L3074)
│   ├── sta_parse_sta_profile_cap(sta_profile_ie, sta_profile_len, link_ie_list, 0) [L3077, 定义L341]
│   ├── eht_calculate_ch_band(cmm_ies, &ch_band) [L3082]
│   ├── 填充 sta_profile 信息 (L3085-L3158)
│   │   ├── rfband, link_id, link_addr (L3086-L3088)
│   │   ├── HT/VHT caps (L3091-L3127)
│   │   ├── HE caps/ops (L3129-L3143)
│   │   ├── EHT caps/ops (L3145-L3156)
│   │   └── channel (L3158)
├── 4. ml_info->link_num = link_num (L3165-L3166)
└── end: os_free_mem(ml_ie_info); os_free_mem(link_ie_list) (L3168-L3172)

异常路径:
  L3024-L3032: NULL参数 → return
  L3034-L3038: ml_ie_info分配失败 → goto end
  L3034-L3044: link_ie_list分配失败 → goto end
  L3049-L3054: parse_multi_link_ie失败 → goto end
```

---

### 链37：`init_sta_mld_link_mgr` (L3177-L3186)

```
init_sta_mld_link_mgr(void)
├── os_zero_mem(&mld_device, sizeof(struct mld_dev)) [L3181]
├── mld_device.mld_grp_idx = STA_MLD_GROUP_IDX [L3183]
└── return 0 (L3185)
```

---

### 链38：`uninit_sta_mld_link_mgr` (L3188-L3191) — 空实现

---

### 链39：`show_sta_mlo_link_info` (L3193-L3270) — 调试输出

```
show_sta_mlo_link_info(pAd, arg)
├── 获取wdev, 校验WDEV_TYPE_STA (L3201-L3208)
├── if valid_link_num==0 → return (L3212-L3216)
├── 输出 master_link/mld_addr/group_idx/link_num (L3218-L3226)
├── 输出 own links 信息 (L3227-L3239)
├── 输出 probe_req_ml_ie / assoc_req_ml_ie (L3241-L3250)
└── 输出 peer links 信息 (L3251-L3269)
```

---

### 链40：`mtk_cfg80211_vndr_cmd_set_mlo_switch_attributes` (L3272-L3322)

```
mtk_cfg80211_vndr_cmd_set_mlo_switch_attributes(pAd, flag)
├── 获取wdev, 校验WDEV_TYPE_STA (L3276-L3282)
├── #ifdef MAP_R6 条件分支 (L3285-L3294)
├── 四种状态判断 (L3297-L3320)
│   ├── 已enable且flag=1 → log (L3297-L3299)
│   ├── 已disable且flag=0 → log (L3300-L3303)
│   ├── 当前disable要enable (L3303-L3311)
│   │   ├── sta_mld_link_mgr_reg_dev(wdev) [L3306, 定义L30] → 失败return
│   │   ├── wdev->apcli_mlo_diable = 0 (L3308)
│   │   └── #if MAP+MTK_HOSTAPD → map_apcli_mlo_disable=0 (L3309-L3311)
│   └── 当前enable要disable (L3312-L3320)
│       ├── sta_mld_link_mgr_dereg_dev(wdev) [L3315, 定义L72]
│       ├── wdev->apcli_mlo_diable = 1 (L3316)
│       └── #if MAP+MTK_HOSTAPD → map_apcli_mlo_disable=1 (L3317-L3319)
```

---

### 链41-42：`get_unused_rnr_ml_param_entry` (L3324-L3334)、`search_rnr_ml_param_entry` (L3336-L3346)

```
get_unused_rnr_ml_param_entry(rnr_ml_params, rnr_len)
├── 遍历找到is_valid==0 → return &rnr_ml_params[idx]
└── return NULL

search_rnr_ml_param_entry(rnr_ml_params, rnr_len, ml_param)
├── os_cmp_mem逐项比较 → return 匹配项指针
└── return NULL
```

---

### 链43：`sta_mld_get_add_link_rnr` (L3354-L3397)

```
sta_mld_get_add_link_rnr(wdev, bcn_ie_list)
├── NULL校验 + mld校验 (L3364-L3372) → NULL
├── for rnr_idx遍历 (L3374-L3396)
│   ├── if !valid → continue
│   ├── rnr_link_id = link_id (L3377)
│   ├── for link遍历own_links (L3378-L3390)
│   │   ├── if peer active且非reconfig_rm且own used
│   │   │   └── mld_link_id = peer->link_id
│   │   ├── if !tmp_entry → continue
│   │   └── if rnr_link_id==mld_link_id → break (L3388-L3389)
│   └── if link==MLD_LINK_MAX → 未匹配, 返回此RNR (L3391-L3393)
└── return rnr_ml (NULL if未找到)

异常路径:
  L3364-L3365: NULL参数 → NULL
  L3368-L3372: mld不匹配 → NULL
```

---

### 链44：`sta_mld_link_change_handle` (L3407-L3553) — 链路变更处理

```
sta_mld_link_change_handle(pAd, wdev, wcid, bcn_ie_list)
├── NULL参数/无效wcid校验 → return (L3416-L3418)
├── pEntry = entry_get(pAd, wcid) (L3420)
├── if MLO disable 或 非mlo_en 或 无MLD IE → return (L3421-L3424)
├── 1. sta_parse_multi_link_ie(bcn_ie_list->cmm_ies.ml_ie, ..., &bcn_ie_list->mlo_ie_info) [L3426-L3427]
│   └── 定义: 本文件L837
│   └── 失败 → return
├── 2. mld校验 (L3433-L3438) → return
├── 3. ++++添加链路处理++++ (L3441-L3500)
│   ├── 计算当前valid_link_num (L3441-L3450)
│   ├── if peer支持更多link且无reconfig标记 (L3451-L3453)
│   │   ├── sta_mld_get_add_link_rnr(wdev, bcn_ie_list) [L3459, 定义L3354]
│   │   ├── if RNR有效 (L3460-L3477)
│   │   │   └── 找匹配band的空闲own link (L3464-L3476)
│   │   └── else → 检查setup link是否reconfig_rm (L3479-L3493)
│   │   ├── if add_link → LinkDown(pAd, 0, wdev, NULL) [L3498]
│   │   │   └── 定义: sta_mgmt_cntl.c:3708
├── 4. ----移除链路处理---- (L3504-L3552)
│   ├── if mlo_ie_reconfig.type==ML_CTRL_TYPE_RECONFIG (L3504)
│   │   ├── for link_id遍历ml_info (L3516-L3537)
│   │   │   ├── if active → 查找对应own link
│   │   │   │   ├── if peer_link未找到或无效 → continue
│   │   │   │   ├── if already reconfig_rm → continue
│   │   │   │   └── peer_link->reconfig_rm = TRUE; 记录bitmap (L3533-L3535)
│   │   ├── if remove_link (L3540-L3550)
│   │   │   ├── 填充 req (L3541-L3546)
│   │   │   └── HW_REQ_RECONFIG_RM_LINK(wdev, &req) [L3547]
│   │   │       └── 宏 → fw通知移除链路
└── 无返回值

异常路径:
  L3416-L3418: 参数无效 → return
  L3421-L3424: MLO禁用/非MLO → return
  L3426-L3431: 解析ML IE失败 → return
  L3433-L3438: mld不匹配 → return
```

---

### 链45：`mtk_cfg80211_reply_apcli_mld` (L3556-L3667) — `#ifdef RT_CFG80211_SUPPORT`

```
mtk_cfg80211_reply_apcli_mld(wiphy)
├── 1. __pPriv = wiphy_priv(wiphy) (L3567)
│   └── NULL → return -EFAULT (L3568-L3572)
├── 2. if valid_link_num==0 → return -EFAULT (L3574-L3575)
├── 3. pAd = __pPriv (L3577)
├── 4. cfg80211_vendor_cmd_alloc_reply_skb (L3582)
│   └── fail → goto fail
├── 5. nla_put MLD MAC (L3589-L3592)
├── 6. if peer valid → nla_put peer MLD MAC (L3594-L3599)
├── 7. nla_nest_start affiliated STAs (L3601)
├── 8. for i遍历own_links (L3606-L3649)
│   ├── nla_put STA MAC, STR flag, EMLSR/MR flag, link MAC
│   └── nla_nest_end
├── 9. nla_nest_end (L3651)
├── 10. mt_cfg80211_vendor_cmd_reply(skb) [L3653]
│   └── 失败 → return -EINVAL
└── return ret (L3661)

异常路径:
  L3568-L3572: wiphy_priv NULL → -EFAULT
  L3574-L3575: 无有效link → -EFAULT
  L3583-L3587: skb分配失败 → goto fail
  L3589-L3592: nla_put fail → goto fail
  L3595-L3598: nla_put fail → goto fail
  L3602-L3605: nla_nest_start fail → goto fail
  L3613-L3617: nla_nest_start fail → goto fail
  L3618-L3621, L3623-L3626, L3630-L3636, L3640-L3645: nla_put fail → goto fail
  L3653-L3657: vendor_cmd_reply fail → -EINVAL
  fail: kfree_skb(skb) [L3664]; return -EINVAL [L3665]
```

---

## 函数指针（ops）调用汇总

| ops路径 | 调用位置 | 所属函数 | 含义 |
|---------|---------|---------|------|
| `wdev_ops->linkup(wdev, pEntry)` | L2011 | `sta_mld_link_up` | 每链路连接建立回调 |
| `wdev_ops->linkdown(wdev)` | L96, L2043 | `sta_mld_link_mgr_dereg_dev`, `sta_mld_link_down` | 每链路断连回调 |
| `wdev_ops->conn_act(wdev, pEntry)` | L2100 | `sta_mld_connect_act` | 连接动作回调 |
| `wdev_ops->disconn_act(wdev, pEntry)` | L2138 | `sta_mld_disconnect_act` | 断连动作回调 |

所有ops调用前均有 `pCurwdev->wdev_ops && pCurwdev->wdev_ops->xxx` 空指针保护。

---

## 锁/原子操作汇总

| 位置 | 锁类型 | 函数 | 保护对象 |
|------|--------|------|---------|
| L1338-L1361 | `spin_lock_bh` / `spin_unlock_bh` | `sta_mld_conn_req` | `mld_entry_ctrl->mld_entry_lock` — mld hash表 |
| L2772-L2783 | `mt_rcu_read_lock` / `mt_rcu_read_unlock` | `sta_sync_mlo_comm_cap` | RCU保护mld_entry |
| L2860-L2872 | `mt_rcu_read_lock` / `mt_rcu_read_unlock` | `sta_sync_mld_per_link_cap` | RCU保护mld_entry |
| L2963-L2973 | `mt_rcu_read_lock` / `mt_rcu_read_unlock` | `sta_sync_mld_per_link_mlo_csa` | RCU保护mld_entry |
| L1344 | `hlist_replace_rcu` | `sta_mld_conn_req` | RCU安全替换mld_entry |
| L1346 | `mt_call_rcu(..., free_mld_entry)` | `sta_mld_conn_req` | RCU延迟释放旧entry |
| L1355 | `hlist_add_head_rcu` | `sta_mld_conn_req` | RCU安全新增entry |

---

## 内存操作汇总

| 类型 | 函数 | 位置 |
|------|------|------|
| `os_alloc_mem` + `os_free_mem` | `sta_parse_multi_link_ie` | L1059/L1122 (sub_ie_buf) |
| `os_alloc_mem` + `os_free_mem` | `sta_mld_conn_req` | L1177/L1379 (ml_info); L1203/L1380 (ie_list) |
| `os_alloc_mem` + `os_free_mem` | `sta_sync_mld_per_link_cap` | L2854/L2913 (ie_list) |
| `os_alloc_mem` + `os_free_mem` | `mld_parse_per_link_cap` | L3034/L3169 (ml_ie_info); L3041/L3171 (link_ie_list) |
| `os_free_mem` | `sta_mld_link_down` | L2048, L2053 (ml_ie.buf) |

---

## 关键数据结构引用图

```
mld_device (全局, L16)
└── struct mld_dev
    ├── mld_own_links[] → struct mld_link_entry
    │   ├── wdev → struct wifi_dev
    │   ├── used
    │   ├── is_setup_link
    │   └── ...
    ├── peer_mld → struct peer_mld_entry
    │   ├── single_link[] → struct peer_mld_single_link
    │   │   ├── active, link_addr, link_id
    │   │   ├── priv_ptr → MAC_TABLE_ENTRY
    │   │   └── is_peer_need_clear
    │   ├── set_up_link → struct mld_link_entry
    │   ├── mld_addr, valid, idx, aid
    │   └── BAOriTID, BARecTID
    ├── master_link → struct mld_link_entry
    ├── mld_addr, valid_link_num
    ├── probe_req_ml_ie, assoc_req_ml_ie
    └── used_mld_grp_ids[], used_mld_grp_idx, mld_grp_idx
```

---

## 外部函数定义点索引

| 函数 | 文件 | 行号 |
|------|------|------|
| `MacTableLookup` | `mgmt_entrytb.c` | 534 |
| `MacTableInsertEntry` | `mgmt_entrytb.c` | 967 |
| `mld_entry_ctrl_get` | `mgmt_entrytb.c` | 3672 |
| `get_mld_entry_by_mac` | `mgmt_entrytb.c` | 3752 |
| `create_mld_entry` | `mgmt_entrytb.c` | 3769 |
| `update_link_mld_entry` | `mgmt_entrytb.c` | 3835 |
| `update_mld_entry_apcli` | `mgmt_entrytb.c` | 3858 |
| `free_mld_entry` | `mgmt_entrytb.c` | 3909 |
| `parse_multi_link_ie` | `bss_mngr_element.c` | 1796 |
| `defrag_multi_link_per_sta_profile` | `bss_mngr_element.c` | 1529 |
| `frag_multi_link_per_sta_profile` | `bss_mngr_element.c` | 1473 |
| `fragment_information_element` | `mgmt_eht.c` | 1742 |
| `eht_calculate_ch_band` | `mgmt_eht.c` | 2046 |
| `eht_calculate_channel` | `mgmt_eht.c` | 2066 |
| `eht_get_ies` | `mgmt_eht.c` | 1898 |
| `parse_ch_switch_announcement_ie` | `cmm_info_element.c` | 1650 |
| `parse_ext_ch_switch_announcement_ie` | `cmm_info_element.c` | 1655 |
| `parse_support_rate_ie` | `cmm_info_element.c` | 1730 |
| `parse_support_ext_rate_ie` | `cmm_info_element.c` | 1762 |
| `wlan_config_get_ch_band` | `config_phy.c` | 269 |
| `bss_mngr_peer_integrity_check` | `bss_mngr_main.c` | 162 |
| `ba_ori_session_start` | `ba_action.c` | 3763 |
| `ba_resrc_ori_del` | `ba_action.c` | 2028 |
| `ba_resrc_rec_del` | `ba_action.c` | 2485 |
| `IsValidChannel` | `rt_channel.c` | 2697 |
| `update_ht_extchan_cfg` | `rt_channel.c` | 3436 |
| `apply_ht_extchan_cfg` | `rt_channel.c` | 3480 |
| `wdev_sync_prim_ch` | `wdev.c` | 900 |
| `RTMPWPARemoveAllKeys` | `cmm_info.c` | 5726 |
| `LinkDown` | `sta_mgmt_cntl.c` | 3708 |

---

## 结束边界分析

文件结尾结构：
- L3667: `#endif` — 对应 `#ifdef RT_CFG80211_SUPPORT` (L3555)
- L3668: `#endif` — 对应 `#ifdef DOT11_EHT_BE` (L15)

文件整体被 `#ifdef DOT11_EHT_BE` / `#endif` 包裹：\
非EHT编译时整文件被排除，所有函数不产生二进制。

---

## 八项汇总表

| # | 核心入口函数 | 行号 | 被调内函数数 | 异常返回路径 | 锁/内存操作 | 关键循环 | 条件编译分支 | ops调用 |
|---|------------|------|-------------|------------|-----------|---------|------------|--------|
| 1 | `sta_parse_multi_link_ie` | 837 | 4 (`sta_parse_multi_link_per_sta_profile`, `defrag_multi_link_per_sta_profile`, `os_alloc_mem`, `os_free_mem`) | 14个total_len溢出+NdisZeroMemory | `os_alloc/free_mem` sub_ie_buf | while×2遍历sub-eid | `DOT11_BE_D12` | 无 |
| 2 | `sta_mld_conn_req` | 1140 | 12+ (`get_sta_mld_link_by_wdev`, `sta_mld_disconn_req`, `parse_tid_to_link_map_ie`, `sta_parse_multi_link_ie`, `sta_parse_sta_profile_cap`, `eht_calculate_ch_band`, `eht_calculate_channel`, `wlan_config_get_ch_band`, `IsValidChannel`, `MacTableLookup`, `sta_mld_insert_link`, `mld_entry_ctrl_get`, `get_mld_entry_by_mac`, `create_mld_entry`, `update_mld_entry_apcli`, `update_link_mld_entry`, `fill_peer_mlo_info`, `bss_mngr_peer_integrity_check`) | 10个return -1路径 | `spin_lock_bh/unlock`; `os_alloc/free_mem`×2; `hlist_replace_rcu/add_rcu`; `mt_call_rcu` | for×6嵌套 | `DOT11_BE_D12` | 无直接(通过insert_link间接) |
| 3 | `sta_mld_build_multi_link_ie` | 1505 | 7+ (`sta_build_multi_link_per_sta_profile`, `frag_multi_link_per_sta_profile`, `fragment_information_element`, `GetStaCfgByWdev`, `BssSsidTableSearchByBSSID`, `get_scan_tab_by_wdev`等) | 4个return 0(静默失败) | 无直接内存操作 | for×3遍历own_links/RNR | `DOT11_BE_D10`, `DOT11_BE_D12`, `DOT11V_MBSSID_SUPPORT` | 无 |
| 4 | `sta_mld_link_sync` | 1818 | 4 (`tr_entry_get`, `GetStaCfgByWdev`, `NdisMoveMemory`, `NdisZeroMemory`) | 4个return -1 | 无 | for×2遍历links | `DOT11W_PMF_SUPPORT` | 无 |
| 5 | `sta_mld_link_up` | 1976 | 3 (`tr_entry_get`, `wapp_send_ap_join_event`, `get_sta_mld_setup_wdev`) | 2个return -1 | 无 | for遍历links | `MTK_MLO_MAP_SUPPORT && DOT11_EHT_BE` | `wdev_ops->linkup` |
| 6 | `sta_mld_link_down` | 2026 | 1 (`os_free_mem`) | 1个return 0(静默) | `os_free_mem`×2 | for遍历links | 无 | `wdev_ops->linkdown` |
| 7 | `sta_sync_mlo_comm_cap` | 2757 | 10+ (`ht_mode_adjust`, `set_sta_ht_cap`, `sta_vht_mode_adjust`, `update_peer_vht_caps`, `update_peer_support_mcs`, `update_peer_he_caps`, `he_mode_adjust`, `eht_update_peer_caps`, `eht_mode_adjust`, `GetStaCfgByWdev`) | 4个异常路径 | `mt_rcu_read_lock/unlock`×2 | for×1遍历links | 无 | 无 |
| 8 | `sta_mld_link_change_handle` | 3407 | 5+ (`sta_parse_multi_link_ie`, `sta_mld_get_add_link_rnr`, `wlan_config_get_ch_band`, `LinkDown`, `HW_REQ_RECONFIG_RM_LINK`) | 5个return | 无 | for×3遍历 | `ML_CTRL_TYPE_RECONFIG` | 无 |

---

*追溯完成时间: 2026-07-11 16:11 UTC*
*追溯覆盖: 49个函数, 3670行代码, 30+外部函数定义点, 5个条件编译层级, 4个ops调用, 5个锁点, 5个内存分配/释放对*
