# WiFi feature 子系统精读（上半）

> 日期：2026-06-23
> 来源：代码阅读计划-24模块总览 第三层 3.1（上）
> 文件：package/mtk/drivers/mt_wifi7/src/mt_wifi/feature/{twt,txbf,red,vow,band_steering,ft,ftm,igmp,map}/

---

## 1. TWT (Target Wake Time)

### 1.1 编译条件
- `#ifdef DOT11_HE_AX` + `#ifdef WIFI_TWT_SUPPORT` 双重条件（twt_core.c:31-32）
- rules.mk 无条件编译 `twt_core.o`，实际代码由源文件内宏控制
- 需要芯片支持 HE（WiFi 6/7）才有效

### 1.2 dat 参数
| 参数名 | 说明 | 读取位置 |
|--------|------|----------|
| `TWTSupport` | TWT 支持等级（0=禁用, 1=支持, 含 bTWT 标志） | cmm_profile.c:2604, `wlan_config_set_he_twt_support()` |
| `TWTInfoFrame` | TWT Information Frame 发送控制（按 band） | cmm_profile.c:2682, `wlan_config_set_he_twt_info_frame()` |

### 1.3 核心数据结构
- `struct TWT_CTRL_T` — TWT 全局控制器，内含 `twt_link[SCH_LINK_NUM]` 链表头和 `twt_rec_lock` 自旋锁，嵌入 `RTMP_ADAPTER`
- `struct twt_link_node` — TWT 协商节点，含 type（ITWT/BTWT）、state、agrt 参数、band 等
- `struct TWT_AGRT_PARA_T` — TWT 协议参数（peer_id、duration、wake_intvl 等）
- `struct TWT_AGRT_MGMT_T` — TWT 协议管理结果（sts、wcid、res_id）
- `enum TWT_AGRT_CTRL_CODE_T` — 操作码：ADD/MODIFY/DELETE/TEARDOWN/SUSPEND/AGRT_ALLOC/AGRT_FREE
- MCU 命令结构：`struct ext_cmd_twt_agrt_update`（mt_cmd.h:2295），含完整 TWT 参数
- 事件结构：`EVENT_TWT_RESUME_INFO_T`（mt_cmd.h:2337）

### 1.4 核心函数
| 函数 | 逻辑 |
|------|------|
| `twt_ctrl_init(ad)` | 初始化 TWT_CTRL_T，分配自旋锁，初始化 SCH_LINK_NUM 条链表 |
| `twt_ctrl_exit(ad)` | 释放自旋锁，清零 TWT_CTRL_T |
| `twt_ctrl_acquire_twt_node(wdev, &node, type)` | 分配 twt_link_node，设置 type 和 state=SW_OCCUPIED |
| `twt_ctrl_release_twt_node(node)` | 释放 twt_link_node |
| `twt_ctrl_acquire_twt_agrt(wdev, node, mgmt)` | 调用 `mt_asic_twt_agrt_alloc()` 分配硬件 TWT 资源 |
| `twt_ctrl_release_twt_agrt_by_node(wdev, node)` | 调用 `mt_asic_twt_agrt_free()` 释放硬件资源 |
| `twt_ctrl_btwt_dump(wdev, bitmap)` | 遍历链表打印所有 bTWT 状态 |
| `mt_asic_twt_agrt_update(wdev, ¶)` | 直接通过 MCU 命令更新 TWT 协议 |
| `mt_asic_twt_agrt_update_by_cmd_task(wdev, ¶)` | 通过 hw_ctrl 命令任务异步更新 |
| `mt_asic_twt_mgmt_frame_offload(wdev, ...)` | TWT 管理帧 offload 到固件 |

### 1.5 与 hw_ctrl 交互
- `HWCMD_ID_TWT_AGRT_UPDATE = 61`（hw_ctrl.h:167）— 异步更新 TWT 协议
- `HWCMD_ID_TWT_AGRT_MGMT = 62`（hw_ctrl.h:168）— TWT 协议管理（alloc/free）
- `rtmp_twt_agrt_update(ad, para)` — hw_ctrl 命令处理函数
- `rtmp_twt_agrt_update_by_cmd_task(ad, para)` — 通过命令任务执行
- `rtmp_twt_agrt_mgmt(ad, para, mgmt)` — 协议管理命令处理
- MCU 命令：`EXT_CMD_ID_TWT_AGRT_UPDATE = 0x94`（mt_cmd.h:743）
- MCU 事件：`EXT_EVENT_ID_TWT_RESUME_INFO = 0xC3`（mt_cmd.h:1098），由 `event_twt_resume_info()` 处理

### 1.6 对 AP 模式的影响
- TWT 允许 STA 在约定时间唤醒收发，AP 侧管理 TWT 协议可降低 STA 功耗
- bTWT（广播 TWT）支持一组 STA 同步唤醒，适用于 IoT 场景
- rTWT（受限 TWT，DOT11_EHT_BE）需要同时启用 bTWT
- TWT 协议过多可能占用硬件资源（TWT_HW_BTWT_MAX_MEMBER_CNT 限制）
- 对 AP 自身性能无负面影响，但对 STA 调度有直接影响

### 1.7 MT7992 兼容性
- **完全兼容**，无 MT7992 排除条件
- TWT 是 HE 标准特性，MT7992 作为 HE/WiFi 7 芯片原生支持
- 无 `#ifdef MT7992` 排除逻辑

---

## 2. TXBF (发送波束成形)

### 2.1 编译条件
- `#ifdef TXBF_SUPPORT`（bf.c:23, cmm_txbf_mt.c:33）
- 子宏：`CONFIG_STA_SUPPORT`（部分 STA 侧逻辑）、`CONFIG_ATE`（ATE 测试）、`CONFIG_WLAN_SERVICE`、`VHT_TXBF_SUPPORT`
- rules.mk 无条件编译 6 个 .o 文件，由源文件内宏控制

### 2.2 dat 参数
| 参数名 | 说明 | 读取位置 |
|--------|------|----------|
| `ITxBfEn` | I-TxBF（隐式波束成形）使能，per-band | cmm_profile.c:2874, `RegTransmitSetting.field.ITxBfEn` |
| `ETxBfEnCond` | E-TxBF（显式波束成形）使能条件，per-BSS | cmm_profile.c:2951, `CommonCfg.ETxBfEnCond` |
| `BfSmthIntlBypass` | 波束成形平滑积分旁路 | cmm_profile.c:3028, `CommonCfg.BfSmthIntlBypass` |
| `ETxBfNoncompress` | E-TxBF 非压缩模式 | cmm_profile.c:6732, `CommonCfg.ETxBfNoncompress` |
| `BfNDPARate` | NDPA 帧发送速率（73=24M, 75=6M, 79=...） | cmm_profile.c:6753, `CommonCfg.BfNDPARate` |

### 2.3 核心数据结构
- `struct bf_mode_en_ctrl` — BF 模式控制（u1BfNum、u1BfBitmap、u1BfSelBand[]）
- `struct bf_ctrl` — BF 全局控制（is_bf_enable），嵌入 `RTMP_ADAPTER.Bfctrl`
- `struct TXBF_BFEE_CHECK` — BFER 能力检查（valid、bfer_cap_su、num_snd_dimension）
- `EXT_CMD_TXBF_CFG_BF_PHY_T` — PHY 配置命令结构
- `EXT_CMD_ETXBF_PFMU_SW_TAG_T` — PFMU 软标签命令
- `STA_REC_BF`（嵌入 MAC_TABLE_ENTRY.rStaRecBf）— per-STA BF 参数（u1TxBfCap、ucNdpaRate、ucCBW 等）

### 2.4 核心函数
| 函数 | 文件 | 逻辑 |
|------|------|------|
| `bf_init(pAd)` | bf.c:220 | 初始化 Bfctrl.is_bf_enable=TRUE，调用 enable_ctrl/phy_cfg/type_ctrl |
| `bf_enable_ctrl(pAd, band_idx)` | bf.c:161 | 根据芯片能力设置 BF 模块使能、BF 数量、band 选择 |
| `bf_type_ctrl(pAd)` | bf.c:74 | 根据 ETxBfEnCond/ITxBfEn 设置 ebf/ibf bitmap，调 AsicTxBfHwEnStatusUpdate |
| `bf_phy_cfg_ctrl(pAd, band_idx)` | bf.c:116 | 配置平滑积分旁路 |
| `bf_is_support(wdev)` | bf.c:50 | 查询 BF 是否使能 |
| `mt_Trigger_Sounding_Packet(pAd, ...)` | cmm_txbf_mt.c | 触发 Sounding 流程 |
| `UniCmdStaRecBfUpdate(pAd, ...)` | cmm_txbf_mt.c:3106 | 通过 UniCmd 更新 STA REC BF 信息 |
| `hqa_mu_set_enable(pAd, arg)` | ap_mumimo.c:4895 | MU-MIMO 使能（HQATest） |

### 2.5 与 hw_ctrl 交互
- 直接调用 Asic 层函数：`AsicTxBfHwEnStatusUpdate()`、`AsicTxBfModuleEnCtrl()`、`AsicTxBfCfgBfPhy()`
- MCU 扩展命令：`EXT_CMD_ID_MU_MIMO`（ap_mumimo.c 中大量使用 SET_CMD_ATTR_EXT_TYPE）
- UniCmd：`UniCmdStaRecBfUpdate()` 更新 STA REC BF 状态
- `UniCmdETxBfPseudoTagWrite()` 写入 PFMU 伪标签
- 无直接 HWCMD_ID，通过 Asic 抽象层和 UniCmd 交互

### 2.6 对 AP 模式的影响
- E-TxBF（显式）通过 NDPA/NDP sounding 提升信号质量，可显著提高吞吐量
- I-TxBF（隐式）利用上下行信道互易性，开销更小但精度较低
- MU-MIMO 依赖 TXBF，BF 关闭时 DL MU-MIMO 也应关闭（cmm_profile.c:3407）
- Sounding 过程有空口开销（NDPA 帧），过多 Sounding 会占用空口时间
- 对 AP 性能正面影响：提升单用户/多用户吞吐量
- 潜在风险：BF 参数配置不当可能导致速率下降

### 2.7 MT7992 兼容性
- **有专门适配**：
  - `#ifdef MT7992`（cmm_txbf_mt.c:40）：NDPA_RATE_DEFAULT = 75（OFDM 6M），IBF_TIMEOUT = 0xff
  - `#if defined(MT7992) || defined(MT7993)`（cmm_txbf_mt.c:755, 959）：I-TxBF 能力检查特判
  - MT7992 的 I-TxBF 支持通过 `wlan_config_get_itxbf()` 独立判断
- MAX_IBF_NC = 2（cmm_txbf_mt.c:38），限制 I-TxBF 最大 nc=2

---

## 3. RED (RED 丢弃管理)

### 3.1 编译条件
- `#ifdef CFG_RED_SUPPORT`（red_ctrl.c:23）
- 子模式宏：
  - `CFG_RED_HOST_RED == 1`：主机侧 RED（Host RED），包含 bad node 检测和定时器
  - `CFG_RED_RAAC_TAIL_DROP == 1`：RAAC 尾部丢弃
  - `CFG_RED_HW_ACM == 1`：硬件 ACM（Admission Control）
- MCU offload 模式由 `PD_GET_RED_MCU_OFFLOAD()` 运行时判断

### 3.2 dat 参数
- **无直接 dat 参数**，RED 通过 ioctl/proc 命令控制
- `set_red_enable(pAd, arg)` — 运行时使能/禁用（red_ctrl.c:497）
- `set_red_show_sta(pAd, arg)` — 设置调试 STA（red_ctrl.c:557）
- 与 VOW 联动：RED bad node 检测依赖 `pAd->vow_cfg.en_bw_ctrl` 和 `en_airtime_fairness`

### 3.3 核心数据结构
- `struct red_sta_info` — per-STA RED 状态（arRedElm[]、u2Dropth 等），通过 `PD_GET_RED_STA_BY_IDX()` 获取
- `struct red_ac_element` — per-AC 元素（ucGBCnt、u2EnqueueCnt、u2DequeueCnt、ucShiftBit）
- `struct red_cmd_header` — MCU 命令头
- `struct red_cmd_watermark` — 水位线配置
- `struct red_cmd_raac_thres` — RAAC 阈值
- `struct red_cmd_set_ctrl` — 控制参数
- `struct red_ctrl` — RED 全局控制
- `struct red_cmd_admctrl_config` — ACM 配置
- 阈值表：`au4RedFullThdTBTC[]`（满阈值）、`au4RedDropThdTBTC[][]`（丢弃阈值）、`auACTailDropMinThldSingleBand[][]`（AC 尾部丢弃最小阈值）

### 3.4 核心函数
| 函数 | 逻辑 |
|------|------|
| `acm_init(pAd)` | RED 初始化（HW ACM 模式），设置 PBC 控制 |
| `set_red_enable(pAd, arg)` | 使能/禁用 RED，通过 UniCmdSetRedEnable() 通知 N9，通过 MtCmdCr4Set() 通知 CR4 |
| `red_bad_node(wlanIdx, ATC_WATF, pAd)` | 检测 bad node，调整丢弃阈值和 shift bit（Host RED 模式） |
| `red_badnode_timeout()` | 定时器回调，遍历所有 STA 调用 red_bad_node()（Host RED 模式） |
| `red_update_target_delay(ATC_WATF, pAd)` | 更新目标延迟（ATC/WATF 模式切换） |
| `red_send_cmd(pAd, opMode, param, sta_num)` | 发送 RED 命令到 MCU（RAAC 模式） |
| `acm_send_cmd(pAd, opMode, param, sta_num)` | 发送 ACM 命令（HW ACM 模式） |
| `red_cmd_cr4_set(pAd, arg0, extSize, extData)` | CR4 RED 命令发送 |
| `red_tail_drop_init(ad)` | 尾部丢弃初始化（RAAC 模式） |

### 3.5 与 hw_ctrl 交互
- MCU 命令：`EXT_CMD_ID_CR4_SET`（red_ctrl.c:765），通过 `MtCmdCr4Set()` 发送
- CR4 命令 ID：`CR4_SET_ID_RED_ENABLE`、`CR4_SET_ID_RED_SHOW_STA`
- UniCmd：`UniCmdSetRedEnable(pAd, HOST2N9, red_en_type)` — 通知 N9 CPU
- UniCmd：`UniCmdSetSdo(pAd, ...)` — SDO 配置
- `HW_SET_PBC_CTRL(ad, NULL, NULL, PBC_TYPE_NORMAL)` — PBC 控制（HW ACM 模式）
- 无直接 HWCMD_ID，通过 MCU 命令和 UniCmd 交互

### 3.6 对 AP 模式的影响
- RED（Random Early Detection）在 PLE buffer 接近满时主动丢包，防止 buffer bloat
- Bad node 检测：识别慢速 STA，降低其丢弃阈值，防止单个慢 STA 占用过多 PLE buffer
- ATC（Air Time Control）/ ATF（Air Time Fairness）联动：WATF 模式下更激进地丢弃 bad node 包
- 对 AP 性能正面影响：防止慢 STA 拖累整体吞吐，保护 PLE buffer 资源
- 潜在风险：Host RED 模式的 bad node 定时器（BADNODE_TIMER_PERIOD）增加 CPU 开销

### 3.7 MT7992 兼容性
- **完全兼容**，无 MT7992 排除条件
- RED 是 MT798x/MT799x 系列通用特性
- MCU offload 与否由 `PD_GET_RED_MCU_OFFLOAD()` 运行时判断，不依赖芯片型号

---

## 4. VOW (Video over WiFi QoS)

### 4.1 编译条件
- `#ifdef VOW_SUPPORT`（ap_vow.c 由 cmm_profile.c:7921 引用）
- rules.mk 无条件编译 `ap_vow.o`，由源文件内宏控制
- 子特性宏：`VOW_FEATURE_ATF`、`VOW_FEATURE_BWCTRL`、`VOW_FEATURE_BWCG`
- `WIFI_UNIFIED_COMMAND` — 支持 UniCmd 路径

### 4.2 dat 参数
| 参数名 | 说明 | 读取位置 |
|--------|------|----------|
| `VOW_BW_Ctrl` | 带宽控制使能（ATC） | ap_profile.c:1603, `vow_cfg.en_bw_ctrl` |
| `VOW_Airtime_Fairness_En` | 空时公平使能（ATF） | ap_profile.c:1612, `vow_cfg.en_airtime_fairness` |
| `VOW_Airtime_Ctrl_En` | per-BSS 空时控制 | ap_profile.c:1622, `vow_bss_cfg[i].at_on` |
| `VOW_Rate_Ctrl_En` | per-BSS 速率控制 | ap_profile.c:1640, `vow_bss_cfg[i].bw_on` |
| `VOW_RX_En` | RX 时间统计使能 | ap_profile.c:1658, `vow_rx_time_cfg.rx_time_en` |
| `VOW_Group_Min_Rate` | per-group 最小速率 | ap_profile.c:1669 |
| `VOW_Group_Max_Rate` | per-group 最大速率 | ap_profile.c:1687 |
| `VOW_Group_Min_Ratio` | per-group 最小比率 | ap_profile.c:1705 |
| `VOW_Group_Max_Ratio` | per-group 最大比率 | ap_profile.c: (后续) |
| `VOW_Group_Min_Rate_Bucket_Size` | 最小速率桶大小 | ap_profile.c:1758 |
| `VOW_Group_Max_Rate_Bucket_Size` | 最大速率桶大小 | ap_profile.c:1767 |
| `VOW_Group_Min_Airtime_Bucket_Size` | 最小空时桶大小 | ap_profile.c:1781 |
| `VOW_Group_Max_Airtime_Bucket_Size` | 最大空时桶大小 | ap_profile.c:1796 |
| `VOW_Group_Backlog` | per-group 最大积压 | ap_profile.c:1811 |
| `VOW_Group_Max_Wait_Time` | per-group 最大等待时间 | ap_profile.c:1826 |
| `VOW_Group_DWRR_Quantum` | per-group DWRR 量子 | ap_profile.c:1841 |
| `VOW_Sta_VO_DWRR_Quantum` | per-STA VO AC 量子 | ap_profile.c:1857 |
| `VOW_Sta_VI_DWRR_Quantum` | per-STA VI AC 量子 | ap_profile.c:1869 |
| `VOW_Sta_BE_DWRR_Quantum` | per-STA BE AC 量子 | ap_profile.c:1882 |
| `VOW_Sta_BK_DWRR_Quantum` | per-STA BK AC 量子 | ap_profile.c:1895 |
| `VOW_WMM_Search_Rule_Band0` | Band0 WMM 搜索规则 | ap_profile.c:1908 |
| `VOW_WMM_Search_Rule_Band1` | Band1 WMM 搜索规则 | ap_profile.c:1918 |
| `VOW_Sta_DWRR_Max_Wait_Time` | STA DWRR 最大等待时间 | ap_profile.c:1928 |
| `VOW_Group_DWRR_Max_Wait_Time` | Group DWRR 最大等待时间 | ap_profile.c:1938 |

### 4.3 核心数据结构
- `struct vow_cfg` — VOW 全局配置（en_bw_ctrl、en_airtime_fairness、sta_max_wait_time、sta_dwrr_quantum[]、dbdc0/1_search_rule），嵌入 `pAd->vow_cfg`
- `struct vow_gen` — VOW 代次信息（VOW_GEN_1/2/TALOS、CR offset 等），嵌入 `pAd->vow_gen`
- `struct vow_bss_cfg` — per-BSS 配置（min_rate、max_rate、at_on、bw_on、dwrr_quantum 等），数组 `pAd->vow_bss_cfg[VOW_MAX_GROUP_NUM]`
- `struct vow_sta_cfg` — per-STA 配置（group、ac_change_rule、dwrr_quantum[WMM_NUM_OF_AC]、paused），数组 `pAd->vow_sta_cfg[MAX_LEN_OF_MAC_TABLE]`
- `struct vow_rx_time_cfg` — RX 时间统计配置
- `struct vow_sch_cfg` — 调度配置（apply_sch_ctrl、sch_type、sch_policy）
- MCU 命令结构：`EXT_CMD_VOW_DRR_CTRL_T`（DRR 控制）、`EXT_CMD_BSS_CTRL_T`（BSS 组控制）、`EXT_CMD_VOW_FEATURE_CTRL_T`（特性控制）

### 4.4 核心函数
| 函数 | 逻辑 |
|------|------|
| `vow_init(pad)` | VOW 主初始化：调 vow_init_feature_by_chip/CR_offset/sta/group/rx/misc |
| `vow_init_feature_by_chip(pad)` | 根据芯片设置 VOW_FEATURE（ATF+BWCTRL+BWCG） |
| `vow_init_CR_offset(pad)` | 根据代次（VOW_GEN_1/2/TALOS）设置 CR 地址偏移 |
| `vow_init_sta(pad)` | STA DWRR 配置：quantum、max_wait_time、per-STA 设置 |
| `vow_init_group(pad)` | BSS 组配置：token、DWRR、速率限制 |
| `vow_init_rx(pad)` | RX 时间统计初始化 |
| `vow_init_misc(pad)` | 杂项初始化 |
| `vow_mbss_init(pad, wdev)` | per-BSS VOW 初始化 |
| `vow_set_sta(pad, sta_id, subcmd)` | 通过 EXT_CMD_ID_DRR_CTRL 设置 STA 参数 |
| `vow_set_feature_all(pad)` | 通过 EXT_CMD_ID_VOW_FEATURE_CTRL 设置所有特性 |
| `vow_is_enabled(pad)` | 检查 ATC 或 ATF 是否使能 |
| `vow_set_sta_DWRR_max_time(pad)` | 设置 STA 最大 DWRR 等待时间 |
| `set_vow_drr_dbg(pad, arg)` | DWRR 调试模式（UniCmd 路径） |

### 4.5 与 hw_ctrl 交互
- MCU 扩展命令：
  - `EXT_CMD_ID_DRR_CTRL = 0x36` — STA DWRR 配置（vow_set_sta）
  - `EXT_CMD_ID_BSSGROUP_CTRL = 0x37` — BSS 组配置
  - `EXT_CMD_ID_VOW_FEATURE_CTRL = 0x38` — 特性控制
- UniCmd 路径（`WIFI_UNIFIED_COMMAND`）：
  - `uni_cmd_vow_set_feature_all(pad)` — UniCmd 设置特性
  - `uni_cmd_vow_set_sta(pad, sta_id, subcmd)` — UniCmd 设置 STA
  - `uni_cmd_vow_set_sta_DWRR_max_time(pad)` — UniCmd 设置最大等待时间
  - `uni_cmd_vow_set_drr_dbg(pad, dbg_mode)` — UniCmd 调试
- 无直接 HWCMD_ID，通过 MCU 扩展命令和 UniCmd 交互

### 4.6 对 AP 模式的影响
- ATC（Air Time Control）：按 BSS group 分配空时 token，防止单 BSS 独占空口
- ATF（Air Time Fairness）：per-STA DWRR 调度，防止慢速 STA 占用过多空口时间
- BWCG（Bandwidth Control）：per-group 速率限制，保证最小/最大带宽
- 默认配置：ATC 禁用，ATF 使能（ap_vow.c:1209-1211）
- 对 AP 性能正面影响：空口公平性、QoS 保障
- 潜在风险：ATC 配置不当可能导致某些 BSS 带宽不足；ATF 可能影响高速 STA 的吞吐

### 4.7 MT7992 兼容性
- **完全兼容**，无 MT7992 排除条件
- VOW_GEN 代次由 `vow_init_feature_by_chip()` 运行时判断
- UniCmd 支持由 `pChipCap->uni_cmd_support` 运行时判断

---

## 5. Band Steering (频段引导)

### 5.1 编译条件
- `#ifdef BAND_STEERING`（ap_band_steering.c:21）
- rules.mk 无条件编译 3 个 .o 文件（ap_band_steering.o、dyn_steering_ld.o、ccn67_bs.o）
- 子宏：`BND_STRG_DBG`（调试）、`BND_STRG_HEARTBEAT_MONITOR`

### 5.2 dat 参数
| 参数名 | 说明 | 读取位置 |
|--------|------|----------|
| `BandSteering` | 频段引导使能（0/1） | ap_profile.c:667, `pAd->ApCfg.BandSteering` |
| `BndStrgBssIdx` | 参与频段引导的 BSS 索引列表 | ap_profile.c:673, `pAd->ApCfg.BndStrgBssIdx[]` |

### 5.3 核心数据结构
- `BND_STRG_CLI_TABLE` — 频段引导客户端表（Band、Channel、DaemonPid、bEnabled、BndStrgTable），嵌入 `pAd->ApCfg.BndStrgTable`
- `BND_STRG_CLI_ENTRY` — per-STA 引导状态（addr、table_valid、Band、BndStrg_Sta_Cond）
- `WPS_WHITELIST_ENTRY` — WPS 白名单条目
- `BS_LIST_ENTRY` — Band Steering 列表条目
- `BNDSTRG_MSG` — Band Steering 消息（含各种子结构：bndstrg_param、cli_event、onoff、inf_status_rsp 等）
- `bnd_msg_param` / `bnd_msg_cli_event` / `bnd_msg_onoff` / `bnd_msg_inf_status_rsp` — 消息子结构

### 5.4 核心函数
| 函数 | 逻辑 |
|------|------|
| `BndStrg_Init(pAd)` | 初始化 Band Steering：调 BndStrg_TableInit |
| `BndStrg_TableInit(pAd)` | 清零 BndStrgTable，初始化 WPS 白名单和 BS 列表，插入 Neighbor Report IE |
| `BndStrg_Release(pAd)` | 释放 Band Steering 资源 |
| `Set_BndStrg_Enable(pAd, arg)` | 使能/禁用 Band Steering，初始化或释放表 |
| `Set_BndStrg_Param(pAd, arg)` | 设置 Band Steering 参数，通过 BndStrgSendMsg 发送给 daemon |
| `Set_BndStrg_BssIdx(pAd, arg)` | 设置参与引导的 BSS 索引 |
| `BndStrgSendMsg(pAd, msg)` | 向 Band Steering daemon 发送消息（netlink/ioctl） |
| `BndStrg_SetInfFlags(pAd, wdev, table, enable)` | 设置接口标志，通知 daemon |
| `BndStrg_ProbeReq(pAd, wdev, addr)` | 处理 Probe Request，通知 daemon 做引导决策 |
| `BndStrg_AuthReq(pAd, wdev, addr, ...)` | 处理 Auth Request，询问 daemon 是否允许 |
| `BndStrg_AssocReq(pAd, ...)` | 处理 Assoc Request，通知 daemon |
| `BndStrg_DisassocReq(pAd, ...)` | 处理 Disassoc，通知 daemon |
| `BndStrg_HeartbeatMonitor(pAd)` | 心跳监控，daemon 超时后自动恢复（20 次未变触发） |

### 5.5 与 hw_ctrl 交互
- **不直接与 hw_ctrl 交互**
- 通过 `BndStrgSendMsg()` 与用户态 Band Steering daemon 通信
- daemon 通过 ioctl（`BndStrg_Ioctl`）向驱动发送命令和查询
- 间接影响 MLME 流程：在 ProbeReq/AuthReq/AssocReq 阶段插入引导检查

### 5.6 对 AP 模式的影响
- Band Steering 将双频 STA 引导到更优频段（通常引导到 5GHz），提升整体网络性能
- 2.4GHz 负载降低，5GHz 利用率提高
- 需要 daemon 配合，daemon 异常时心跳监控自动恢复
- WPS 白名单确保 WPS 过程中不被引导干扰
- 对 AP 性能正面影响：负载均衡、频段优化
- 潜在风险：daemon 不稳定可能导致 STA 无法关联

### 5.7 MT7992 兼容性
- **完全兼容**，无 MT7992 排除条件
- Band Steering 是纯软件特性，不依赖芯片型号
- 驱动版本号 `BNDSTRG_DRIVER_VER = "3.1.2"`（ap_band_steering.c:24）

---

## 6. FT (Fast Transition)

### 6.1 编译条件
- `#ifdef DOT11R_FT_SUPPORT`（ft.c:26）
- 子宏：`CONFIG_AP_SUPPORT`（AP 侧逻辑，ft.c:31-2457）、`CONFIG_STA_SUPPORT`（STA 侧逻辑）
- rules.mk 编译 5 个 .o 文件（ap_ftkd.o、ft.o、ft_iocl.o、ft_rc.o、ft_tlv.o）

### 6.2 dat 参数
| 参数名 | 说明 | 读取位置 |
|--------|------|----------|
| `Dot11rFtEnable` | FT 使能（0/1） | sec_profile.c:2031, `FtCfg.FtCapFlag.Dot11rFtEnable` |
| `Dot11rFtRic` | RIC（Resource Information Container）使能 | sec_profile.c:2086 |
| `Dot11rFtOtd` | FT-over-DS 使能（0/1） | sec_profile.c:2106, `FtCfg.FtCapFlag.FtOverDs` |
| `FtMdId{N}` | FT Mobility Domain ID（2 字节 hex），per-BSS | sec_profile.c:2128, `FtCfg.FtMdId` |

### 6.3 核心数据结构
- `FT_CFG`（即 `struct _FT_CFG`）— per-wdev FT 配置（FtMdId[2]、FtCapFlag），嵌入 `wdev->FtCfg`
- `FT_FTIE_INFO` — FTIE 信息（MICCtr、MIC、ANonce、SNonce、R0khId、R1khId）
- `FT_MDIE_INFO` — MDIE 信息（MdId、FtCapPlc）
- `FT_RIC_INFO` — RIC 信息
- `FT_INFO` — 综合 FT 信息（MdIeInfo、FtIeInfo、RicInfo）
- `FT_KDP_CTRL_BLOCK` — FT KDP（Key Distribution Protocol）控制块，含 R0KH IP 记录链表、事件列表、广播定时器
- `FT_TAB` — FT 全局表（FlgIsFtKdpInit、pFT_KDP_Ctrl_BK），嵌入 `pAd->ApCfg.FtTab`
- `FT_KDP_R0KH_INFO` — R0KH IP 记录（R0KHID、IP）

### 6.4 核心函数
| 函数 | 文件 | 逻辑 |
|------|------|------|
| `FT_KDP_Init(pAd)` | ap_ftkd.c:144 | 初始化 KDP 控制块、事件列表、R0KH 链表、广播定时器 |
| `FT_KDP_Release(pAd)` | ap_ftkd.c:197 | 释放 KDP 资源 |
| `FT_EnqueueAuthReply(pAd, ...)` | ft.c:88 | 构造并发送 FT Auth 回复帧（含 MDIE、FTIE、RSNIE、RIC） |
| `FT_ReqActionParse(pAd, len, ptr, ftInfo)` | ft.c:221 | 解析 FT Action 帧（MDIE、FTIE、RIC） |
| `FT_AuthReqRsnValidation(pAd, ...)` | ft.c:56 | FT Auth 请求 RSN 校验 |
| `FT_AssocReqRsnValidation(pAd, ...)` | ft.c:68 | FT Assoc 请求 RSN 校验 |
| `FT_ConstructGTKSubIe(pAd, pEntry, ftInfo)` | ft.c:46 | 构造 GTK Sub-IE |
| `FT_ConstructIGTKSubIe(pAd, pEntry, ftInfo)` | ft.c:51 | 构造 IGTK Sub-IE |
| `FT_CalculateMIC(...)` | (ft.c 内) | 计算 FT MIC |
| `FT_InsertMdIE(...)` | (ft.c 内) | 插入 MDIE |
| `FT_InsertFTIE(...)` | (ft.c 内) | 插入 FTIE |
| `FT_KDP_R0KH_InfoAdd/Del/Get(...)` | ap_ftkd.c:109-119 | R0KH IP 记录管理 |
| `FT_KDP_EventInform(...)` | ap_ftkd.c | 通知 IAPP daemon FT 事件 |
| `FT_KDP_StationInform(...)` | ap_ftkd.c | STA 信息通知 |

### 6.5 与 hw_ctrl 交互
- **不直接与 hw_ctrl 交互**
- FT 主要在 MLME 层处理：Auth/Assoc/Reassoc 帧的解析和构造
- 通过 IAPP（Inter-Access Point Protocol）与 KDP daemon 通信：`FT_KDP_EventInform()`
- KDP daemon 通过 TCP 传递 R0KH/R1KH 安全块：`FT_KDP_MoveFrameSend()`、`FT_KDP_SecurityBlockSend()`
- FT key 通过 `FT_KDP_IOCTL_KEY_REQ()` 请求和响应

### 6.6 对 AP 模式的影响
- FT（802.11r）实现快速漫游，STA 在同一 Mobility Domain 内切换 AP 时无需完整 4-way handshake
- 显著降低漫游延迟（从数百毫秒降至数十毫秒）
- FT-over-DS：STA 通过当前 AP 发起 FT（无需直接与目标 AP 交互）
- FT-over-the-Air：STA 直接与目标 AP 发起 FT Auth
- 对 AP 性能正面影响：减少漫游中断时间
- 潜在风险：需要正确配置 MDID 和 R0KH/R1KH，配置错误可能导致漫游失败

### 6.7 MT7992 兼容性
- **完全兼容**，无 MT7992 排除条件
- FT 是 802.11r 标准特性，与芯片型号无关
- 仅区分 AP/STA 模式（CONFIG_AP_SUPPORT/CONFIG_STA_SUPPORT）

---

## 7. FTM (Fine Timing Measurement)

### 7.1 编译条件
- `#ifdef FTM_SUPPORT`（ftm.c:28）
- rules.mk 无条件编译 `ftm.o`
- 相关宏：`MT_DFS_SUPPORT`（FTM 信道切换时临时忽略 DFS）

### 7.2 dat 参数
- **无直接 dat 参数**，FTM 通过 ioctl/proc 命令配置
- 配置函数（Set_*_Proc 系列）：
  - `Set_FtmLciValue_Proc` — LCI（Location Configuration Information）值
  - `Set_FtmLciLat_Proc` / `Set_FtmLciLng_Proc` / `Set_FtmLciAlt_Proc` — LCI 经纬度海拔
  - `Set_FtmLciLat_ThisAP_Proc` / `Lng` / `Alt` — 当前 AP 的 LCI
  - `Set_FtmLciKnown_Proc` / `Set_FtmLciFlag_Proc` — LCI 已知标志/发送标志
  - `Set_FtmCivicKnown_Proc` / `Set_FtmCivicFlag_Proc` — Civic 地址已知/发送标志
  - `Set_FtmZFlag_Proc` — Z 值标志
  - `Set_FtmRMRandomizationInterval_Proc` — 随机化间隔
  - `Set_FtmRMMinimumApCount_Proc` — 最小 AP 数量

### 7.3 核心数据结构
- `struct _FTM_PEER_INFO` — per-peer FTM 状态（status、create_STAREC、trigger_mc_req 等）
- `FtmCtrl`（嵌入 `wdev->FtmCtrl`）— per-wdev FTM 控制器（iSTA_pinfo[]、LastAssignedISTA）
- FTM ISTA 状态枚举：`FTMISTA_FIRST_BURST`、`FTMISTA_IN_BURST`、`FTMISTA_WAIT_SWITCH_BACK`
- 使用 `MAC_TABLE_ENTRY` 管理 FTM peer（创建 fake entry 用于 STA REC）

### 7.4 核心函数
| 函数 | 逻辑 |
|------|------|
| `ftm_switch_channel(pAd, wdev, Channel)` | FTM 测量前切换信道（临时忽略 DFS） |
| `ftm_get_mac_entry_by_wcid(pAd, wdev, wcid, addr, peerInfo)` | 通过 wcid 获取或创建 FTM mac entry |
| `ftm_create_mac_entry(pAd, wdev, addr, peerInfo)` | 为 FTM peer 创建 mac entry（含 HT/VHT 能力配置） |
| `ftm_mc_burst(pAd, wdev, band_idx)` | 发送 Multi-Carrier burst 测量命令 |
| `FtmMCBurst(pAd, wdev)` | 调用 `HW_SET_FTM_MC_BURST()` 触发 MC burst |
| `ftm_req_fw_mc_or_burst(pAd, wdev)` | 根据状态触发 FW MC 请求或 burst |
| `ftm_set_last_wdev(wdev)` / `ftm_get_last_wdev()` | 记录/获取最后操作的 wdev |
| `wifi_sys_conn_act_FTM(wdev, pEntry)` | FTM 专用连接激活 |

### 7.5 与 hw_ctrl 交互
- UniCmd：`UniCmdFTM(pAd, wdev, tag, val, band_idx, pEntry)` — 统一命令发送
  - `UNI_CMD_LOC_TAG_RANGE_REQ_MC` — MC 测量请求
  - `UNI_CMD_LOC_TAG_RANGE_REQ_MC_BURST` — MC burst 请求
  - `UNI_CMD_LOC_TAG_RANGE_REQ_RSP` — 测量响应
- HW 抽象：`HW_SET_FTM_MC_BURST(pAd, wdev)` — 硬件 MC burst 触发
- 信道操作：`wlan_operate_set_prim_ch(wdev, Channel)` — 信道切换

### 7.6 对 AP 模式的影响
- FTM（802.11mc）提供高精度测距（亚米级），用于室内定位
- FTM 测量过程需要切换信道（`ftm_switch_channel`），测量期间 AP 在非工作信道上，**短暂影响正常业务**
- FTM peer 创建 fake mac entry，占用 mac table 资源
- FTM 默认不启用，对 AP 性能无负面影响
- 潜在风险：FTM 测量期间的信道切换可能导致短暂丢包

### 7.7 MT7992 兼容性
- **完全兼容**，无 MT7992 排除条件
- FTM 是 802.11mc 标准特性，MT7992 支持
- 无芯片型号特判

---

## 8. IGMP Snooping

### 8.1 编译条件
- `#ifdef IGMP_SNOOP_SUPPORT`（igmp_snoop.c:1）
- 子宏：
  - `IGMP_TVM_SUPPORT` — TV Mode 支持
  - `IGMP_SNOOPING_OFFLOAD` — 硬件 offload
  - `IGMP_SNOOPING_NON_OFFLOAD` — 非 offload 模式
  - `IGMP_SNOOPING_DENY_LIST` — deny list 支持
  - `A4_CONN` — A4 连接支持

### 8.2 dat 参数
| 参数名 | 说明 | 读取位置 |
|--------|------|----------|
| `IgmpSnEnable` | per-BSS IGMP Snooping 使能（0/1），支持 `;` 分隔 | ap_profile.c:2142, `wdev->IgmpSnoopEnable` |
| （TV Mode 子参数） | 格式 `enable-TVModeEnable-TVModeType` | ap_profile.c:2153-2161 |

### 8.3 核心数据结构
- `MULTICAST_FILTER_TABLE` — 全局组播过滤表（Content[]、Size、ref_cnt、自旋锁、freeMemberPool[]）
- `MULTICAST_FILTER_TABLE_ENTRY` — per-group 条目（Addr、net_dev、Valid、type、AgeOutTime、MemberList）
- `MEMBER_ENTRY` — 组播组成员（Addr、pNext）
- `MULTICAST_DENY_LIST_FILTER_TABLE` — deny list 表（IGMP_SNOOPING_DENY_LIST）
- `FREE_MEMBER_POOL_SIZE` — 预分配成员池大小
- `MAX_LEN_OF_MULTICAST_FILTER_TABLE` — 最大条目数
- 全局指针 `m2u_pMulticastFilterTable` — 单例，引用计数管理

### 8.4 核心函数
| 函数 | 逻辑 |
|------|------|
| `MulticastFilterTableInit(pAd, &table)` | 初始化组播过滤表，分配自旋锁和成员池 |
| `MultiCastFilterTableReset(pAd, &table)` | 重置表（引用计数递减，归零时释放） |
| `MulticastFilterTableInsertEntry(pAd, grpId, BssIdx, type, memberAddr)` | 插入组播组条目 |
| `IGMPTableDisplay(pAd)` | 显示所有 IGMP 表条目 |
| `AllocaGrpMemberEntry(table)` | 从预分配池分配成员条目 |
| `FreeGrpMemberEntry(table, entry)` | 归还成员条目到预分配池 |
| `InsertIgmpMember(table, list, addr, type)` | 向组播组成员列表添加成员 |
| `DeleteIgmpMember(table, list, addr)` | 从成员列表删除成员 |
| `isIgmpMacAddr(addr)` | 判断是否为 IGMP 组播 MAC 地址 |
| `isMemberOnMWDSLink(entry)` | 判断成员是否在 MWDS 链路上（A4_CONN） |

### 8.5 与 hw_ctrl 交互
- **不直接与 hw_ctrl 交互**
- IGMP Snooping 在数据路径中处理组播帧
- 硬件 offload 模式（`IGMP_SNOOPING_OFFLOAD`）：通过 MCU 命令配置硬件组播过滤
- 非 offload 模式（`IGMP_SNOOPING_NON_OFFLOAD`）：纯软件处理
- `IS_ASIC_CAP(pAd, fASIC_CAP_MCU_OFFLOAD)` — 判断是否支持 MCU offload

### 8.6 对 AP 模式的影响
- IGMP Snooping 监听 IGMP/MLD 报文，维护组播组成员表，将组播帧仅发送给组成员所在的接口
- 显著减少无线空口组播流量（从广播变为精确转发）
- TV Mode（IGMP_TVM_SUPPORT）：优化 IPTV 组播转发
- Deny List（IGMP_SNOOPING_DENY_LIST）：阻止特定组播组
- 对 AP 性能正面影响：减少空口组播开销，提升有效吞吐
- 潜在风险：组播表老化可能导致短暂的多播中断

### 8.7 MT7992 兼容性
- **完全兼容**，无 MT7992 排除条件
- IGMP Snooping 是纯软件特性（offload 模式由 MCU 能力判断）
- `IS_ASIC_CAP(pAd, fASIC_CAP_MCU_OFFLOAD)` 运行时判断 offload 支持

---

## 9. MAP (Multi-AP)

### 9.1 编译条件
- `#ifdef CONFIG_MAP_SUPPORT`（map.c:2）
- 子宏（版本/特性）：
  - `MAP_R2` — Multi-AP R2（profile、traffic separation、VLAN）
  - `MAP_R3` — Multi-AP R3（SR 集成）
  - `MAP_R4` — Multi-AP R4（backhaul BSS VLAN）
  - `MAP_R5` — Multi-AP R5（DSCP policy）
  - `FT_R1KH_KEEP` — FT R1KH 保持
  - `QOS_R1` / `QOS_R2` — QoS 版本
  - `TR181_SUPPORT` — TR-181 支持
  - `WAPP_SUPPORT` — WAPP 支持
  - `MTK_HOSTAPD_SUPPORT` — hostapd 支持

### 9.2 dat 参数
| 参数名 | 说明 | 读取位置 |
|--------|------|----------|
| `MapMode` | MAP 模式（0=禁用, 1=R1, 2=R2, 3=R3...） | ap_profile.c:2202, `pAd->MAPMode` |
| `MapStatsDisable` | MAP 统计禁用 | ap_profile.c:2208（EM_PLUS_SUPPORT） |
| `MapAccept3Addr` | 接受 3 地址帧 | ap_profile.c:2216（CONFIG_MAP_3ADDR_SUPPORT） |
| `MapBalance` | MAP 负载均衡 | ap_profile.c:2222 |
| `SRMeshUlMode` | SR Mesh 上行模式 | ap_profile.c:2186（CFG_SUPPORT_FALCON_SR） |
| `DSCPPolicyEnable` | DSCP 策略使能（MAP_R5） | cmm_profile.c:6934 |
| `QoSEnable` | QoS 使能 | cmm_profile.c:6909 |
| `QoSMgmtCapa` | QoS 管理能力 | cmm_profile.c:6923（QOS_R2） |

### 9.3 核心数据结构
- `MAPCfg`（嵌入 `wdev->MAPCfg`）— per-wdev MAP 配置
  - `DevOwnRole` — 设备角色（FRONTHAUL_BSS、BACKHAUL_BSS、BACKHAUL_STA）
  - `vendor_ie_len` / `vendor_ie_buf` — Vendor IE
  - `scan_bh_ssids` — Backhaul SSID 扫描
  - `vid_num` / `primary_vid` — VLAN 配置（MAP_R2）
- MAP OUI：`{0x50, 0x6F, 0x9A}`，OUI Type：`{0x1B}`，Ext Attribute：`0x06`
- MAP 角色枚举：`MAP_ROLE_FRONTHAUL_BSS`、`MAP_ROLE_BACKHAUL_BSS`、`MAP_ROLE_BACKHAUL_STA`
- `pAd->MAPMode` — 全局 MAP 模式
- 1905.1 多播地址：`{0x01, 0x80, 0xC2, 0x00, 0x00, 0x13}`

### 9.4 核心函数
| 函数 | 逻辑 |
|------|------|
| `MAP_InsertMapCapIE(pAd, wdev, buf, len)` | 插入 MAP Capability IE（含 R2 profile、traffic separation） |
| `MAP_InsertMapWscAttr(pAd, wdev, buf)` | 插入 MAP WPS Vendor Extension |
| `MakeMAPIe(pAd, wdev, len, frame)` | 生成 MAP Vendor IE |
| `map_check_cap_ie(eid, cap, profile, vid)` | 解析 STA 的 MAP Capability IE |
| `MAP_CheckDevRole(pAd, wdev_type)` | 根据 wdev 类型确定 MAP 角色 |
| `mtk_nl80211_set_map_enable(pAd, wiphy, wldev, map_mode)` | 通过 nl80211 设置 MAP 模式 |
| `map_a4_mlo_peer_enable(pAd, ...)` | MAP A4 MLO peer 使能 |
| `map_a4_mlo_peer_disable(pAd, ...)` | MAP A4 MLO peer 禁用 |
| `map_rc_get_band_idx_by_chan(pad, channel)` | 获取信道对应 band 索引 |
| `map_make_vend_ie(pAd, ifIdx)` | 生成 Vendor IE |

### 9.5 与 hw_ctrl 交互
- `hwctrl_cmd_q_empty(pAd)` — 检查 hw_ctrl 命令队列是否为空（map.c:2577）
- UniCmd 路径：MAP 影响多个 UniCmd 的行为（如 STA REC 配置，cmm_fw_uni_cmd.c:3799-3933）
- MCU 命令：MAP_R2 影响-fw 命令行为（fw_cmd.c:2050）
- nl80211：`mtk_nl80211_set_map_enable()` — 通过 cfg80211 设置 MAP 模式
- 间接影响：MAP 使能后修改 fw 命令行为、关闭 RCSA、禁用 ApCli

### 9.6 对 AP 模式的影响
- MAP（Wi-Fi Alliance Multi-AP）实现多 AP 网络的自动配置和管理
- Fronthaul/Backhaul 角色分离，支持有线/无线 backhaul
- Traffic Separation（R2）：VLAN 隔离不同网络
- MAP 使能后影响多个子系统行为：
  - 关闭 RCSA（CONFIG_RCSA_SUPPORT）
  - 禁用 ApCli（turnkey 模式）
  - 启用 Roaming Enhance
  - 修改 STA REC 配置逻辑
  - 降低部分调试日志级别
- 对 AP 性能影响：主要是网络管理层面，对空口性能无直接负面影响
- 潜在风险：MAP turnkey 模式会改变 AP 的默认行为，可能影响非 MAP 场景

### 9.7 MT7992 兼容性
- **完全兼容**，无 MT7992 排除条件
- MAP 是软件层特性，通过 nl80211/cfg80211 与用户态交互
- MAP_R3 的 SR（Spatial Reuse）集成依赖 SR 子系统，不影响 MAP 本身兼容性

---

## 10. 汇总对比表

| 特性 | 编译宏 | dat 参数数量 | hw_ctrl/MCU 命令 | MT7992 兼容 | 对 AP 影响 |
|------|--------|-------------|-------------------|-------------|-----------|
| **TWT** | `DOT11_HE_AX` + `WIFI_TWT_SUPPORT` | 2（TWTSupport, TWTInfoFrame） | HWCMD_ID 61/62, EXT_CMD 0x94, EVENT 0xC3 | ✅ 完全兼容 | STA 功耗管理，bTWT/rTWT 支持 |
| **TXBF** | `TXBF_SUPPORT` | 5（ITxBfEn, ETxBfEnCond, BfSmthIntlBypass, ETxBfNoncompress, BfNDPARate） | EXT_CMD_ID_MU_MIMO, UniCmdStaRecBfUpdate | ✅ 有专门适配（NDPA 速率、I-TxBF nc=2） | 提升吞吐，MU-MIMO 前提 |
| **RED** | `CFG_RED_SUPPORT` | 0（ioctl 控制） | EXT_CMD_ID_CR4_SET, UniCmdSetRedEnable | ✅ 完全兼容 | 防止 buffer bloat，bad node 保护 |
| **VOW** | `VOW_SUPPORT` | 20+（VOW_*系列） | EXT_CMD 0x36/0x37/0x38, UniCmd | ✅ 完全兼容 | 空时公平，QoS 保障，速率限制 |
| **Band Steering** | `BAND_STEERING` | 2（BandSteering, BndStrgBssIdx） | 无直接（daemon 通信） | ✅ 完全兼容 | 频段负载均衡 |
| **FT** | `DOT11R_FT_SUPPORT` | 4（Dot11rFtEnable, Dot11rFtRic, Dot11rFtOtd, FtMdId） | 无直接（MLME/IAPP） | ✅ 完全兼容 | 快速漫游，降低切换延迟 |
| **FTM** | `FTM_SUPPORT` | 0（ioctl 控制） | UniCmdFTM, HW_SET_FTM_MC_BURST | ✅ 完全兼容 | 高精度测距，测量时短暂切信道 |
| **IGMP Snooping** | `IGMP_SNOOP_SUPPORT` | 1（IgmpSnEnable，含 TV Mode 子参数） | 无直接（软件/offload） | ✅ 完全兼容 | 减少组播空口开销 |
| **MAP** | `CONFIG_MAP_SUPPORT` | 5+（MapMode, MapStatsDisable, MapAccept3Addr, MapBalance, SRMeshUlMode, DSCPPolicyEnable） | hwctrl_cmd_q_empty, UniCmd 影响, nl80211 | ✅ 完全兼容 | 多 AP 网络，改变默认行为 |

---

## 11. 值得注意的发现

1. **TXBF 是唯一有 MT7992 专门适配的模块**：NDPA 速率默认值不同（6M vs 24M），I-TxBF 超时值不同（0xff vs 0x18），且 MT7992/MT7993 有 I-TxBF 能力特判（cmm_txbf_mt.c:40, 755, 959）。MAX_IBF_NC=2 限制了 I-TxBF 的最大空间流。

2. **所有 rules.mk 均无条件编译**：编译控制完全由源文件内的 `#ifdef` 宏实现，rules.mk 仅列出 .o 文件列表。这意味着所有特性默认参与编译，由 Kconfig/Makefile 层面的宏定义决定是否生效。

3. **VOW 是 dat 参数最多的模块**：超过 20 个 `VOW_*` 参数，覆盖 ATC、ATF、BWCG、DWRR 等子特性，per-BSS 和 per-STA 两级配置。

4. **RED 和 VOW 存在耦合**：RED 的 bad node 检测直接读取 `pAd->vow_cfg.en_bw_ctrl` 和 `en_airtime_fairness`（red_ctrl.c:209-210），RED 的行为受 VOW 配置影响。

5. **Band Steering 和 FT 不直接与 hw_ctrl 交互**：Band Steering 通过 daemon 通信，FT 通过 MLME/IAPP 处理，两者都是纯协议层特性。

6. **MAP 使能会改变多个子系统行为**：关闭 RCSA、禁用 ApCli、修改 UniCmd 逻辑、降低调试日志级别（map.c:4014-4025），影响范围远超其他特性。

7. **TWT 支持 rTWT（Restricted TWT）**：在 `DOT11_EHT_BE`（WiFi 7 / 802.11be）条件下，rTWT 启用时会自动启用 bTWT（cmm_profile.c:2667-2670），这是 WiFi 7 新增特性。

8. **IGMP Snooping 使用预分配成员池**：`FREE_MEMBER_POOL_SIZE` 大小的成员池避免频繁内存分配，使用引用计数管理全局单例表。

9. **FTM 创建 fake mac entry**：FTM 测量时为 peer 创建包含完整 HT/VHT 能力的 mac entry（ftm.c:83-147），占用 mac table 资源，测量完成后需清理。

10. **Band Steering 心跳监控**：daemon 20 次心跳未变化后自动恢复（ap_band_steering.c:1922），防止 daemon 异常导致频段引导永久卡死。

