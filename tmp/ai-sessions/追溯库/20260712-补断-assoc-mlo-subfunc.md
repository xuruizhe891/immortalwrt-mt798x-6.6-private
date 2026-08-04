# 补断追溯报告: assoc MLO 子函数

**日期**: 2026-07-12
**目标文件**: `ap_mgmt_assoc.c` (5189行)
**追溯范围**: 两个 MLO 关联相关子函数

---

## 目标1: `PeerAssocReqMloCapSanity`

### 位置
- **定义文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/common/fsm/ap_mgmt_assoc.c`
- **定义行**: 5151–5187 (37行)
- **调用点**: 行 1848–1850（在 `ap_cmm_peer_assoc_req_action` 内）
- **条件编译**: 包在 `#ifdef DOT11_EHT_BE` ... `#endif` 内
- **函数签名**:
  ```c
  BOOLEAN PeerAssocReqMloCapSanity(
      RTMP_ADAPTER *pAd,
      BOOLEAN isReassoc,
      VOID *Msg,
      INT MsgLen,
      IE_LISTS *ie_lists,
      BOOLEAN is_mlo_setup_link)
  ```
- **EXPORT_SYMBOL**: 无（非 static 全局函数，但本文件无 EXPORT_SYMBOL）

### 逻辑分解

```
行 5151: 函数定义开始
行 5160: pEntry = MacTableLookup(pAd, &Fr->Hdr.Addr2[0])
行 5163–5166: if (pEntry == NULL) return FALSE
             → 找不到 STA 条目直接返回失败
行 5169–5176: if (is_mlo_setup_link)
              检查 setup link 的 MLO 能力一致性：
              - (!IS_ENTRY_MLO(pEntry) && HAS_EHT_MLD_EXIST(ie_lists->cmm_ies.ie_exists))
                → STA 之前不是 MLO，但现在 AssocReq 带了 MLO IE → 无效
              - (IS_ENTRY_MLO(pEntry) && !HAS_EHT_MLD_EXIST(ie_lists->cmm_ies.ie_exists))
                → STA 之前是 MLO，但现在 AssocReq 没带 MLO IE → 无效
              无效时打印错误日志并 return FALSE
行 5177–5183: else (非 setup link)
              只检查 !IS_ENTRY_MLO(pEntry) → 非 setup link 必须已标记为 MLO，否则 return FALSE
行 5186: return TRUE
行 5187: 函数结束
行 5189: #endif /* DOT11_EHT_BE */
```

### 错误路径分析
| 错误条件 | 返回值 | 日志 |
|----------|--------|------|
| pEntry == NULL | FALSE | 无日志（静默） |
| setup link, MLO 能力变更 | FALSE | "Fail: setup sta(%pM) wcid(%d) mlo-capability(%d) changed (invalid)" |
| non-setup link, 非 MLO STA | FALSE | "Fail: non-setup sta(%pM) wcid(%d) mlo-capability(%d) changed (invalid)" |

### 调用链（向上追溯）
```
ap_cmm_peer_assoc_req_action(行 1697–4066)
  ├── PeerAssocReqCmmSanity(行 1844)
  ├── PeerAssocReqMloCapSanity(行 1848–1850)  ← 本函数
  │     └── #ifdef DOT11_EHT_BE
  └── (后续处理)
```

### 锁/内存/循环
- **锁**: 无
- **内存分配**: 无
- **循环**: 无
- **goto**: 无（直接 return）

### 评估
该函数是 MLO 关联请求的**前置合法性检查**。逻辑简单明确，仅检查 MLO 能力位的连续性。如果 STA 在 Auth 阶段标记为 MLO 但在 AssocReq 中不带 MLO IE（或反之），则拒绝关联。没有更细粒度的 MLO IE 字段校验。

---

## 目标2: `eht_build_multi_link_conn_req`

### 位置
- **定义文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/protocol/be/mgmt_eht.c`
- **定义行**: 2082–2124 (43行)
- **声明文件**: `package/mtk/drivers/mt_wifi7/src/mt_wifi/include/eht.h` 行 399–407
- **调用点（在 ap_mgmt_assoc.c）**: 行 1913–1915
- **条件编译**: 包在 `#ifdef DOT11_EHT_BE` 内（位于文件顶部第14行 `#ifdef DOT11_EHT_BE`）
- **函数签名**:
  ```c
  uint16_t eht_build_multi_link_conn_req(
      struct wifi_dev *wdev,
      uint8_t subtype,             // SUBTYPE_ASSOC_REQ
      uint8_t *ml_ie,              // 来自 AssocReq 的 ML IE
      struct frag_ie_info *ml_frag_info,
      uint8_t *t2l_ie,             // TID-to-Link Mapping IE
      uint8_t *link_addr,          // STA MAC (ie_list->Addr2)
      uint8_t *mld_addr,           // NULL
      u8 ch_band)                  // 0
  ```
- **返回值**: `uint16_t`
  - 成功: `mld_sta_idx` (>=0)
  - 失败: `MLD_STA_NONE` (=0xFFFF)

### 逻辑分解

```
行 2082–2090: 函数定义开始
行 2092: struct mld_conn_req mld_conn = {0};   // 零初始化连接请求结构体
行 2093: uint16_t mld_sta_idx = MLD_STA_NONE;  // 默认失败值 0xFFFF
行 2094: int ret = NDIS_STATUS_FAILURE;

行 2096: if (wdev) {
行 2097:   mld_conn.req_type = subtype;         // SUBTYPE_ASSOC_REQ
行 2098:   mld_conn.ml_ie = ml_ie;              // ML IE 指针
行 2099:   mld_conn.t2l_ie = t2l_ie;            // T2L IE 指针
行 2100:   mld_conn.link_addr = link_addr;       // STA MAC
行 2101:   mld_conn.ml_frag_info = ml_frag_info; // 分片信息
行 2102:   mld_conn.ch_band = ch_band;            // 信道频段

行 2103–2111: 根据 wdev_type 分发
  ├── WDEV_TYPE_AP:
  │     ret = bss_mngr_mld_conn_req(wdev, &mld_conn);
  │     → 经 bss_mngr 桥接到 bmgr_ops.bmgr_mld_conn_req
  │       → bss_mngr_con_mld_conn_req() (bss_mngr.c)
  └── WDEV_TYPE_STA:
        ret = sta_mld_conn_req(wdev, &mld_conn);
        → STA 侧 MLD 连接请求处理

行 2114–2118: if (ret == NDIS_STATUS_SUCCESS)
                mld_sta_idx = mld_conn.mld_sta_idx;
                if (mld_addr) COPY_MAC_ADDR(mld_addr, mld_conn.mld_addr);
                → 成功时保存 mld_sta_idx 和可选的 MLD MAC

行 2120–2123: 日志输出 mld_sta_idx，然后 return mld_sta_idx
```

### 调用点上下文（在 ap_mgmt_assoc.c 行 1905–1925）

```c
#ifdef DOT11_EHT_BE
  /* build multi-link connect request */
  if (HAS_EHT_MLD_EXIST(ie_list->cmm_ies.ie_exists)) {
      wdev = wdev_search_by_address(pAd, ie_list->Addr1);
      if (wdev) {
          uint16_t mld_sta_idx;
          mld_sta_idx = eht_build_multi_link_conn_req(
              wdev, SUBTYPE_ASSOC_REQ,
              ie_list->cmm_ies.ml_ie, &ie_list->cmm_ies.ml_frag_info,
              ie_list->cmm_ies.t2l_ie, ie_list->Addr2, NULL, 0);

          if (mld_sta_idx == MLD_STA_NONE) {
              // 失败处理：goto LabelOK（跳过关联）
              goto LabelOK;
          }
      }
  }
#endif /* DOT11_EHT_BE */
```

### 调用链（向上/向下追溯）

```
ap_cmm_peer_assoc_req_action (ap_mgmt_assoc.c:1697)
  ├── ... 
  ├── eht_build_multi_link_conn_req (mgmt_eht.c:2082)  ☆
  │     ├── bss_mngr_mld_conn_req() → bmgr_ops.bmgr_mld_conn_req
  │     │     └── bss_mngr_con_mld_conn_req() (bss_mngr.c:7343 ops注册)
  │     │           → 创建/注册 MLD STA，分配 mld_sta_idx
  │     │           → 解析 ML IE 中的 Per-STA Profile
  │     │           → 为每个 non-setup link 创建 MAC_TABLE_ENTRY
  │     └── sta_mld_conn_req() (STA侧处理)
  ├── if mld_sta_idx == MLD_STA_NONE → goto LabelOK（拒绝关联）
  └── (后续处理: MacTableLookup, PMKID检查, 关联响应构建...)
```

### 错误路径分析
| 错误条件 | 返回值 | 行为 |
|----------|--------|------|
| wdev == NULL | MLD_STA_NONE (0xFFFF) | 调用的上层 goto LabelOK 跳过关联 |
| bss_mngr_mld_conn_req() 失败 | MLD_STA_NONE | 同上 |
| sta_mld_conn_req() 失败 | MLD_STA_NONE | 同上 |

### 锁/内存/循环
- **锁**: 无（由下层函数管理）
- **内存分配**: 无（本函数不分配内存）
- **循环**: 无

### 内部使用的数据结构
```c
struct mld_conn_req {        // 定义在 bss_mngr.h 或相关头文件
    uint8_t req_type;        // 请求类型 (SUBTYPE_ASSOC_REQ)
    uint8_t *ml_ie;          // Multi-Link IE
    struct frag_ie_info *ml_frag_info;  // ML IE 分片信息
    uint8_t *t2l_ie;         // TID-to-Link Mapping IE
    uint8_t *link_addr;      // 链路 MAC 地址
    u8 ch_band;              // 信道频段
    uint16_t mld_sta_idx;    // [out] 分配的 MLD STA 索引
    uint8_t mld_addr[6];     // [out] MLD MAC 地址
};
```

---

## 跨文件追溯总结

### 文件依赖关系
```
ap_mgmt_assoc.c (AP 关联处理)
  ├── 调用 PeerAssocReqMloCapSanity()        ← 同文件定义
  └── 调用 eht_build_multi_link_conn_req()   ← mgmt_eht.c 定义
        └── 调用 bss_mngr_mld_conn_req()      ← bss_mngr.c ops
              └── bss_mngr_con_mld_conn_req()  ← bss_mngr.c

eht.h (函数声明 + 数据结构)
mgmt_eht.c (EHT/MLO IE 构建 + 连接请求分发)
bss_mngr.c (BSS Manager: MLD 组管理, STA Profile 处理)
```

### 关键宏定义
| 宏 | 定义位置 | 含义 |
|----|----------|------|
| `HAS_EHT_MLD_EXIST(x)` | eht.h / cmm_ies.h | 检查 IE bitmap 中是否设置了 EHT MLD 位 |
| `IS_ENTRY_MLO(pEntry)` | eht.h | 检查 pEntry->mlo.mlo_en 是否启用 |
| `MLD_STA_NONE` | bss_mngr.h | 0xFFFF，无效 MLD STA 索引 |

### 待确认事项
1. `bss_mngr_con_mld_conn_req()` 的完整实现未追溯（在 `bss_mngr.c` 约 3000–6000 行范围内，因文件 7373 行未完整展开）
2. `sta_mld_conn_req()` 未追溯（STA 侧 MLD 连接请求，可能在 `sta_mgmt_assoc.c` 或 `mgmt_eht.c` 中）
3. MLO IE 的 Per-STA Profile 解析和 non-setup link 创建过程在 `bss_mngr_con_mld_conn_req` 内部，未展开
4. 调用点传入 `mld_addr=NULL`、`ch_band=0`，表明调用者不需要回写 MLD MAC 且未指定信道频段

### 备注
- `PeerAssocReqMloCapSanity` 返回 FALSE 时，调用者（行 1848–1850）执行 `goto LabelOK`，最终走到 `assoc_check:` 标签释放资源后返回，不发送关联响应帧
- `eht_build_multi_link_conn_req` 返回 `MLD_STA_NONE` 时，调用者执行 `goto LabelOK` 跳过关联，处理同上
- 两个函数的失败路径最终都走到 `ap_cmm_peer_assoc_req_action` 的清理标签，行为一致
