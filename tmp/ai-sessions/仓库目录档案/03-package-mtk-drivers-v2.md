# 仓库目录导航手册：package/mtk/drivers/ 的 mt_wifi7 与 mt_hwifi 双树地图（v2 重构版）

## 导读：本册是什么、怎么用

**性质与分工**：本册是 `package/mtk/drivers/` 下 `mt_wifi7/` 与 `mt_hwifi/` 两个包的导航手册（地图），回答三个问题：东西在哪里（第「总图」章与落章指针）、从名字怎么找到它（第「反查索引」章）、它与什么相关（副本、同名跨块、双树差异关系）。"有什么"的逐条清单数据在第 3、4 章详情区——每目录一行、每文件一条（名称＋字节数＋mtime），由上一建造者于 2026 年 08 月 24 日逐层 ls 实测登记并经主会话双重复核；本册重构未重抄这些清单正文，仅对其全部汇总数字当次复跑校验并抽样复核代表性条目（记录见第 6 章）。重构前的原件全文快照保存为同目录 `03-package-mtk-drivers-v2-重构前快照-20260824.md`（tmp 下非永久保留物，仅供比对溯源）。

**背景事实（编译配置现状，只登记不展开）**：本 SDK 从上游拿来后编译配置未调整，mt_wifi7 与 mt_hwifi 两棵树都会被编译（混合编译状态）。因此两棵树同等重要，不存在"一棵是基准、另一棵是对照"；本册对两树做完全对称的处理。已知噪音声明：本仓 mtime 含大量用户侧回滚痕迹，不是重要性的信号——各处 mtime 照登但不作任何凸出设计；ls 对六个月内时间省略年份，按原样登记（年份即基准年 2026）。

**三种使用场景的操作路径**：

1. **日常查阅结构**：打开「总图」章——先读总体一览掌握两树形态、规模与规模分布，再到包层总图或 src 骨架总图找到目标节点；每个目录行自带落章节号、条目构成与内容性质（括注口径见骨架图前的说明段），多数查询停在总图行即可得到答案，需要逐条清单时再按落章跳转详情区。
2. **排查时快速定位**：拿已知线索查「反查索引」章——知道目录名查目录名反查表（字母序全覆盖）；知道文件类线索（隐藏文件、超大文件、补丁、init 脚本、固件二进制）查特殊条目反查；已知"两树某文件不一样"查差异文件反查；怀疑改一处会波及别处查同名跨块关系表。查得章节号后跳转详情区。
3. **改动前判断影响面**：三步——在总图确认目标节点所属块与相邻物；在反查索引的同名跨块关系表与差异文件反查里确认该对象在另一棵树是否有对应物、是否属于 18 个差异文件之列；进详情区读该块的定位卡与清单正文，估计改动波及范围。

**定位规则（任意位置不迷路的保障）**：

- 章节编号体系：前置三章（导读、总图、反查索引）不占数字编号；数字编号自第 3 章起沿用重构前 v2 的体系——第 3 章 mt_wifi7、第 4 章 mt_hwifi、第 5 章双树对照、第 6 章校验记录与自我声明。册内全部互指（如"见 3.6.11 节""第 5 章"）因此保持有效。
- 第 3、4 章每一节的标题自带该节对象的相对路径（省略共同前缀 `package/mtk/drivers/<包名>/`）；读到任何一行清单，向上看最近的节标题即知自己在哪棵树、哪个块。
- 长清单定位：最长的固件清单（3.5.8 与 4.5.8 节，68 条目）已按文件类别分为四段转录，每段带类别标题与计数，跨页阅读时任一页内均有定位信息；其余大清单（如 3.6.11 节第一层 102 个头文件的列举段为连续段落）如需定位，按清单上方最近的小节号回翻，或直接查反查索引的目录名反查表。
- 五个 src 块（bin、mt_wifi、mt_wifi_ap、warp_driver、wlan_hwifi）每块的章首设"本块定位卡"：完整路径、块规模（当次实测）、块内结构速览、双树关系、回图指引。
- 双向可达：总图每行行尾括注落章节号，从图到详情；详情区每个块级章首的定位卡反向指明自己在总图的哪个分支，从详情回图。

**范围声明**：

- 做：`package/mtk/drivers/mt_wifi7/` 与 `package/mtk/drivers/mt_hwifi/` 两包全部——包层、files、patches、src 五块的总图、反查索引与详情登记。
- 不做：drivers 下其余三包（warp 独立包、wifi-profile、mt_wifi_cmn——见 `tmp/ai-sessions/仓库目录档案/03-package-mtk-drivers.md`，tmp 下非永久保留物，此指引仅作线索）；不读任何源码正文；不做 rz 标记扫描；不做编译归属分析。

**基准时点**：2026 年 08 月 24 日，两个时点——清单正文实测于当日 16:10 时点（date 输出 `2026年 08月 24日 星期一 16:10:52 CST`，见快照原件）；汇总数字复跑校验与本册重构起于当日 18:23 时点（date 输出 `2026年 08月 24日 星期一 18:23:45 CST`）。18 时点复跑的全部计数与 16 时点登记一致（第 6 章），证明两时点之间两树无结构性变化。

## 总图

### 总体一览

两棵树都是"包层脚本＋files 运行时配置与固件＋patches 内核补丁＋src 五块源码"的结构。规模与形态一览（全部为当次 find/diff/ls 实测，命令原文见第 6 章）：

| 项目 | mt_wifi7 | mt_hwifi |
|---|---|---|
| 目录数（含包自身） | 182 | 192 |
| 子目录数（不含自身） | 181 | 191 |
| 文件数 | 1379 | 1412 |
| files 形态 | 8 个散文件（init 与脚本） | 10 个"型号-日期"目录共 45 个固件 |
| patches | 3 个补丁 | 1 个补丁 |
| 包层直接文件 | 4 个（多 auto_build_kernel_5.x.sh 与 make-l1profile.py） | 2 个 |

结构性事实（每条的验证方式见第 6 章）：

- **src 同构**：两树 src 目录集合与文件集合完全一致（diff -rq 零 Only in），内容差异恰 18 个文件，集中在三个块——mt_wifi 块 5 个、mt_wifi_ap 块 1 个、warp_driver 块 12 个；bin 与 wlan_hwifi 两块内容完全相同。包层、files、patches 不同构。
- **规模分布**：src 五块合计 178 目录／1364 文件，其中 mt_wifi 块独占 136 目录／984 文件（约七成文件），其下 include 子树一个目录就有 45 子目录／431 文件，是全树最大的目录；bin 块 107 文件几乎全是固件二进制。
- **超大文件集中位置**（单文件不低于 100 万字节，字节数引自登记、代表样本经当次抽验）：`src/mt_wifi/include/hw_ctrl/mcu_hdr/`（23 个固件头文件 .h 形态，最大 WIFI_RAM_CODE_MT7990_1_1_.h 15901044 字节）；`src/mt_wifi/include/hw_ctrl/phy/txpwr/`（PowerLimit_sku.h 7194728、PowerLimit_mt7915.h 7193504、PowerLimit.h 6842533）；`src/bin/` 六个固件叶子目录（wf_rom.axd 4627752、WIFI_RAM_CODE_MT7992_1_1_casan.bin 4611320、多枚 200 万字节上下的 RAM_CODE 等）；`src/warp_driver/warp/regs/reg_v3_2/`（pcie_mac.h 2214873、wed_hw.h 1078856）；`src/mt_wifi/chip/mcu/cmm_fw_uni_cmd.c` 1174789；`src/wlan_hwifi/firmware/`（mt7915_wm.bin 1260896）；mt_hwifi 的 `files/BE*` 各型号固件（12576 至 2681656 字节）。
- **最深路径**：src 下最深 6 层（相对 src 计），恰 5 处且全部在 mt_wifi 块——`ate/wlan_service/glue/hal/include`、`ate/wlan_service/glue/hal/logan`、`ate/wlan_service/glue/osal/include`、`ate/wlan_service/glue/osal/logan` 四处与 `os/linux/plug_in/warp_proxy/chips` 一处（find mindepth 6 当次实测；重构前旧图曾把 warp regs/coda/reg_v2 目测为同级深度，实为 5 层，以本次 find 为准）。
- **副本关系**：warp 驱动共三副本——drivers 层独立包 `warp/` 加两树内嵌的 `src/warp_driver/warp/`；三副本两两存在内容差异（对照详见 v1 第 4.4 节，线索见范围声明）。rules.mk 两侧各 52 个且全部集中在 src/mt_wifi 块内（其余四块零分布），广布该块各编译参与目录。
- **隐藏与链接全集**：两树各恰 2 个隐藏文件、0 个隐藏目录、0 个符号链接（find 三种口径当次实测）——`src/wlan_hwifi/.checkpatch.conf`（104 字节）与 `src/warp_driver/warp/bin/.dummy`（0 字节占位）。

### 包层总图（两棵树分别展开）

两树包层成员不同（不同构），分别画。文件行带字节数（当次 ls 实测）；目录行行尾括注为落章节号，mt_hwifi 的十个型号目录行另注该档固件数（引自 4.2 节表格）。

```
mt_wifi7/                                    （3.1）
├── auto_build_kernel_5.x.sh                 文件 1609 字节（可执行）
├── config.in                                文件 30843 字节
├── Makefile                                 文件 16979 字节
├── make-l1profile.py                        文件 3857 字节（可执行）
├── files/                                   （3.2）8 个 init 与脚本文件，无子目录
├── patches/                                 （3.3）3 个内核修正补丁（970、971、972 号头）
└── src/                                     （3.4）→ 展开见下方 src 骨架总图

mt_hwifi/                                    （4.1）
├── config.in                                文件 5105 字节
├── Makefile                                 文件 38590 字节
├── files/                                   （4.2）10 个"型号-日期"目录共 45 固件【巨】
│   ├── BE14000-20251226/                    （4.2）4 固件
│   ├── BE14000-20260311/                    （4.2）4 固件
│   ├── BE19000-20251226/                    （4.2）5 固件
│   ├── BE19000-20260311/                    （4.2）5 固件
│   ├── BE3600-20251226/                     （4.2）3 固件
│   ├── BE3600-20260311/                     （4.2）3 固件
│   ├── BE5040-20250423/                     （4.2）6 固件
│   ├── BE5040-20251225/                     （4.2）5 固件
│   ├── BE5040-20260310/                     （4.2）5 固件
│   └── BE7200-20260310/                     （4.2）5 固件
├── patches/                                 （4.3）1 个补丁（010 号头）
└── src/                                     （4.4）→ 展开见下方 src 骨架总图
```

读法提示：mt_hwifi 的 files 是按产品型号组织的固件库（BE14000 到 BE7200 十个型号档，同型号常有新旧两个日期档）；mt_wifi7 的 files 则是 init 启动脚本与测试脚本。两树包层的 Makefile 与 config.in 字节数不同，属不同构部分。

### src 骨架总图（两树同构画一棵）

**口径**：两树 src 结构完全同构（第 5 章已证），骨架只画一棵；同一目录在两树的相对路径相同，读者按需把图中路径套入任一包名。五个一级块按字母序排列。落章括注规则：五个块行标注"3.x／4.x"双侧章号；mt_wifi 块的 18 个一级子目录标注其小节号；其余目录行标注该目录登记所在的小节号（多数归入所属一级小节，bin 块例外，块内每目录均有独立小节号），精确到每一层的落章见「反查索引」的目录名反查表。规模括注分三级，读者引用前先分辨级别：块行给"目录数（含块自身）／文件数"，当次 find 实测；mt_wifi 块 18 个一级子目录行给该子树文件总数（引自 3.6 节末汇总互证的 find 分块复核值）；更深层目录行给第一层条目构成（"N 文"或"N 文＋M 目"，引自详情区各小节当次证据行与清单登记值；纯结构目录不注数），个别第一层条目少而内容集中在子目录的目录另附"子树 T 文"总数（find 实测或详情区互证登记值）。

**特征标记**：【差】＝该目录直接含有双树内容差异文件（18 个差异文件的所在目录全集，逐条见反查索引）；【隐】＝该目录含隐藏文件；【巨】＝该目录直接含有至少一个超过 100 万字节的文件；【副】＝warp 驱动三副本之一的组成部分。未标记不表示目录为空或无关紧要。

```
src/                                         （3.4／4.4）
├── bin/                                     （3.5／4.5）9 目／107 文，芯片固件库（EEPROM、PATCH、RAM_CODE 三类二进制）
│   ├── mt7990/                              （3.5.2／4.5.2）型号线根目录，无直接文件
│   │   ├── mobile/                          （3.5.3／4.5.3）4 文【巨】
│   │   └── rebb/                            （3.5.4／4.5.4）16 文＋2 目【巨】
│   │       ├── 2adie_triband/               （3.5.5／4.5.5）5 文【巨】
│   │       └── ccn34/                       （3.5.6／4.5.6）3 文【巨】
│   └── mt7992/                              （3.5.7／4.5.7）型号线根目录，无直接文件
│       └── rebb/                            （3.5.8／4.5.8）67 文＋1 目【巨】
│           └── ccn34/                       （3.5.9／4.5.9）12 文【巨】
├── mt_wifi/                                 （3.6／4.6）136 目／984 文，主体源码块
│   ├── ap/                                  （3.6.2／4.6.2）19 文
│   ├── ate/                                 （3.6.3／4.6.3）27 文
│   │   ├── include/                         （3.6.3）8 文
│   │   ├── mt_mac/                          （3.6.3）3 文
│   │   └── wlan_service/                    （3.6.3）4 目，子树 15 文
│   │       ├── agent/                       （3.6.3）1 文
│   │       ├── glue/                        （3.6.3）2 目
│   │       │   ├── hal/                     （3.6.3）2 目
│   │       │   │   ├── include/             （3.6.3）2 文
│   │       │   │   └── logan/               （3.6.3）3 文
│   │       │   └── osal/                    （3.6.3）2 目
│   │       │       ├── include/             （3.6.3）2 文
│   │       │       └── logan/               （3.6.3）2 文
│   │       ├── include/                     （3.6.3）1 文
│   │       └── service/                     （3.6.3）2 文＋1 目
│   │           └── include/                 （3.6.3）2 文
│   ├── chip/                                （3.6.4／4.6.4）23 文，芯片初始化源码
│   │   ├── mac_mt/                          （3.6.4）3 文
│   │   ├── mcu/                             （3.6.4）10 文【差】【巨】
│   │   ├── mt7990/                          （3.6.4）4 文，MT7990 芯片初始化源码
│   │   └── mt7992/                          （3.6.4）4 文，MT7992 芯片初始化源码【差】
│   ├── common/                              （3.6.5／4.6.5）117 文【差】
│   │   ├── bss_mngr/                        （3.6.5）5 文
│   │   ├── dbg_txcmd/                       （3.6.5）3 文＋1 目
│   │   │   └── include/                     （3.6.5）3 文
│   │   ├── fsm/                             （3.6.5）13 文
│   │   ├── mgmt/                            （3.6.5）5 文
│   │   ├── performance/                     （3.6.5）2 文
│   │   └── security/                        （3.6.5）15 文＋2 目
│   │       ├── pmf/                         （3.6.5）2 文
│   │       └── wpa3/                        （3.6.5）5 文
│   ├── doc/                                 （3.6.6／4.6.6）19 文
│   ├── dvt/                                 （3.6.7／4.6.7）20 文
│   │   └── include/                         （3.6.7）8 文
│   ├── feature/                             （3.6.8／4.6.8）64 文
│   │   ├── band_steering/                   （3.6.8）4 文
│   │   ├── cosr/                            （3.6.8）2 文
│   │   ├── ft/                              （3.6.8）6 文
│   │   ├── ftm/                             （3.6.8）2 文
│   │   ├── hs_r2/                           （3.6.8）4 文
│   │   ├── igmp/                            （3.6.8）2 文
│   │   ├── map/                             （3.6.8）2 文
│   │   ├── mbo/                             （3.6.8）2 文
│   │   ├── mbss_11v/                        （3.6.8）2 文
│   │   ├── mlr/                             （3.6.8）2 文
│   │   ├── mwds/                            （3.6.8）2 文
│   │   ├── oce/                             （3.6.8）3 文
│   │   ├── ps/                              （3.6.8）3 文
│   │   ├── red/                             （3.6.8）2 文
│   │   ├── rrm/                             （3.6.8）4 文
│   │   ├── t2lm/                            （3.6.8）2 文
│   │   ├── twt/                             （3.6.8）2 文
│   │   ├── txbf/                            （3.6.8）7 文
│   │   ├── vow/                             （3.6.8）2 文
│   │   ├── wapp/                            （3.6.8）2 文
│   │   ├── whc/                             （3.6.8）2 文
│   │   └── wps/                             （3.6.8）5 文
│   ├── hif/                                 （3.6.9／4.6.9）4 文
│   ├── hw_ctrl/                             （3.6.10／4.6.10）59 文
│   │   ├── hdev/                            （3.6.10）4 文
│   │   ├── phy/                             （3.6.10）3 文＋3 目
│   │   │   ├── phystate/                    （3.6.10）1 文
│   │   │   ├── rate_ctrl/                   （3.6.10）4 文
│   │   │   └── txpwr/                       （3.6.10）7 文＋1 目【巨】
│   │   │       └── sku_tables/              （3.6.10）12 文
│   │   └── ser_mngr/                        （3.6.10）2 文
│   ├── include/                             （3.6.11／4.6.11）45 目／431 文，全树最大目录【巨】
│   │   ├── ap/                              （3.6.11）13 文
│   │   ├── chip/                            （3.6.11）14 文＋3 目，子树 123 文
│   │   │   ├── mac_mt/                      （3.6.11）4 文＋3 目
│   │   │   │   ├── bmac/                    （3.6.11）1 文
│   │   │   │   ├── dmac/                    （3.6.11）27 文
│   │   │   │   └── fmac/                    （3.6.11）4 文
│   │   │   ├── mt7990_coda/                 （3.6.11）35 文，寄存器头全集
│   │   │   └── mt7992_coda/                 （3.6.11）38 文，寄存器头全集
│   │   ├── common/                          （3.6.11）7 文＋4 目，子树 39 文
│   │   │   ├── fsm/                         （3.6.11）4 文
│   │   │   ├── iface/                       （3.6.11）4 文
│   │   │   ├── mgmt/                        （3.6.11）3 文
│   │   │   └── security/                    （3.6.11）21 文
│   │   ├── dvt/                             （3.6.11）1 目
│   │   │   └── verification/                （3.6.11）1 文
│   │   ├── feature/                         （3.6.11）13 目
│   │   │   ├── band_steering/               （3.6.11）4 文
│   │   │   ├── cosr/                        （3.6.11）1 文
│   │   │   ├── ft/                          （3.6.11）2 文
│   │   │   ├── ftm/                         （3.6.11）3 文
│   │   │   ├── igmp/                        （3.6.11）1 文
│   │   │   ├── mbss_11v/                    （3.6.11）1 文
│   │   │   ├── mlr/                         （3.6.11）1 文
│   │   │   ├── red/                         （3.6.11）1 文
│   │   │   ├── t2lm/                        （3.6.11）1 文
│   │   │   ├── twt/                         （3.6.11）3 文
│   │   │   ├── txbf/                        （3.6.11）2 文
│   │   │   ├── wapp/                        （3.6.11）2 文
│   │   │   └── wps/                         （3.6.11）2 文
│   │   ├── hif/                             （3.6.11）3 文
│   │   ├── hw_ctrl/                         （3.6.11）18 文＋6 目，子树 66 文
│   │   │   ├── eeprom/                      （3.6.11）12 文
│   │   │   ├── hdev/                        （3.6.11）2 文
│   │   │   ├── mcu_hdr/                     （3.6.11）23 文，固件头文件的 .h 形态【巨】
│   │   │   ├── phy/                         （3.6.11）4 文＋1 目
│   │   │   │   └── txpwr/                   （3.6.11）5 文【巨】
│   │   │   ├── phystate/                    （3.6.11）1 文
│   │   │   └── rate_ctrl/                   （3.6.11）1 文
│   │   ├── mcu/                             （3.6.11）8 文
│   │   ├── os/                              （3.6.11）21 文＋1 目
│   │   │   └── cfg80211/                    （3.6.11）4 文
│   │   ├── protocol/                        （3.6.11）13 文
│   │   ├── sniffer/                         （3.6.11）2 文
│   │   ├── sta/                             （3.6.11）2 文
│   │   └── wlanif/                          （3.6.11）10 文
│   ├── license/                             （3.6.12／4.6.12）2 文
│   ├── mk/                                  （3.6.13／4.6.13）22 文
│   │   ├── config/                          （3.6.13）6 文【差】
│   │   └── obj/                             （3.6.13）12 文
│   ├── os/                                  （3.6.14／4.6.14）78 文
│   │   └── linux/                           （3.6.14）28 文＋2 目
│   │       ├── cfg80211/                    （3.6.14）12 文
│   │       └── plug_in/                     （3.6.14）1 文＋2 目，子树 38 文
│   │           ├── warp_proxy/              （3.6.14）3 文＋1 目
│   │           │   └── chips/               （3.6.14）10 文
│   │           └── whnat/                   （3.6.14）24 文
│   ├── profiles/                            （3.6.15／4.6.15）58 文
│   │   ├── mt7990/                          （3.6.15）24 文，运行配置 dat
│   │   └── mt7992/                          （3.6.15）29 文，运行配置 dat
│   ├── protocol/                            （3.6.16／4.6.16）24 文
│   │   ├── ac/                              （3.6.16）4 文
│   │   ├── ax/                              （3.6.16）7 文
│   │   ├── be/                              （3.6.16）4 文
│   │   └── leagcy/                          （3.6.16）4 文，拼写原文如此
│   ├── sta/                                 （3.6.17／4.6.17）10 文
│   ├── tools/                               （3.6.18／4.6.18）5 文
│   │   └── fw_parser/                       （3.6.18）1 文
│   └── wlanif/                              （3.6.19／4.6.19）2 文
├── mt_wifi_ap/                              （3.7／4.7）1 目／1 文【差】
├── warp_driver/                             （3.8／4.8）15 目／113 文，warp 驱动内嵌副本【差】【副】
│   └── warp/                                （3.8）32 文＋5 目
│       ├── bin/                             （3.8）4 文，WOCPU 固件与隐藏占位【隐】
│       ├── mcu/                             （3.8）16 文【差】
│       ├── regs/                            （3.8）6 目，子树 57 文
│       │   ├── coda/                        （3.8）3 文＋2 目
│       │   │   ├── reg_v2/                  （3.8）2 文
│       │   │   └── reg_v2_3/                （3.8）2 文
│       │   ├── reg_v1/                      （3.8）6 文
│       │   ├── reg_v2/                      （3.8）6 文【差】
│       │   ├── reg_v3/                      （3.8）13 文
│       │   ├── reg_v3_1/                    （3.8）8 文
│       │   └── reg_v3_2/                    （3.8）17 文【巨】
│       ├── tools/                           （3.8）2 文
│       └── warp_platform/                   （3.8）2 文
└── wlan_hwifi/                              （3.9／4.9）17 目／159 文【隐】
    ├── bus/                                 （3.9）10 文，总线与 DMA
    ├── chips/                               （3.9）12 文＋2 目，子树 37 文，芯片 hal 层源码与寄存器头
    │   ├── mt7990/                          （3.9）12 文
    │   └── mt7992/                          （3.9）13 文
    ├── doc/                                 （3.9）2 文
    ├── firmware/                            （3.9）4 文，MT7915 固件【巨】
    ├── interface/                           （3.9）4 文
    ├── mcu/                                 （3.9）11 文
    ├── scripts/                             （3.9）10 文＋1 目，子树 12 文
    │   └── hwifi.package/                   （3.9）2 文
    └── tools/                               （3.9）5 文＋4 目，子树 48 文
        ├── colgin/                          （3.9）1 文＋1 目，打包模板
        │   └── wlan_hwifi/                  （3.9）2 文
        ├── mt7915_coda/                     （3.9）34 文，寄存器头集
        ├── mt7990_coda/                     （3.9）3 文，寄存器头精简集
        └── mt7992_coda/                     （3.9）3 文，寄存器头精简集
```

**图内节点数与 find 计数核对**：图内节点共 179 行（src 根行 1＋其余 178），等于任一侧 `find <包>/src -type d | wc -l` 当次实测 179；其中不含 src 自身的 178 行等于 `find <包>/src -mindepth 1 -type d | wc -l` 实测 178，也等于五块分块计数之和 bin 9＋mt_wifi 136＋mt_wifi_ap 1＋warp_driver 15＋wlan_hwifi 17＝178（均含块自身）。加上包层总图两个分支中的目录节点（wifi7 侧 3 个：files、patches、src；hwifi 侧 13 个：files、patches、src 加 files 下 10 个型号目录），两张图覆盖了两棵树除包根外的全部目录节点：wifi7 侧 182＝181（find mindepth 1 实测）＋src 根行重复计入 1 次；hwifi 侧同理 192＝191＋1。src 在两张图中各出现一次属图的完整性所需（包层图中作叶子、骨架图中作根），特此说明。


## 反查索引

### 目录名反查表（src 部分，字母序全覆盖）

**用法**：拿着目录名在本表按路径字典序查找（同名目录凭所在路径区分），得相对路径与落章节号。两树 src 同构，一张表通用：把路径套入 `package/mtk/drivers/mt_wifi7/src/` 或 `package/mtk/drivers/mt_hwifi/src/` 均成立；落章列"3.x／4.x"为双侧章节号，单值者为该侧专属小节内的登记位置。本表覆盖 src 下全部 179 个节点（src 根＋178 个子目录），行序与 `find <包>/src -mindepth 1 -type d | sort` 当次实测输出一致，可复现核对。

| 相对路径（自 src/ 起） | 落章 |
|---|---|
| src/（根） | 3.4／4.4 |
| bin/ | 3.5／4.5 |
| bin/mt7990/ | 3.5.2／4.5.2 |
| bin/mt7990/mobile/ | 3.5.3／4.5.3 |
| bin/mt7990/rebb/ | 3.5.4／4.5.4 |
| bin/mt7990/rebb/2adie_triband/ | 3.5.5／4.5.5 |
| bin/mt7990/rebb/ccn34/ | 3.5.6／4.5.6 |
| bin/mt7992/ | 3.5.7／4.5.7 |
| bin/mt7992/rebb/ | 3.5.8／4.5.8 |
| bin/mt7992/rebb/ccn34/ | 3.5.9／4.5.9 |
| mt_wifi/ | 3.6／4.6 |
| mt_wifi/ap/ | 3.6.2／4.6.2 |
| mt_wifi_ap/ | 3.7／4.7 |
| mt_wifi/ate/ | 3.6.3／4.6.3 |
| mt_wifi/ate/include/ | 3.6.3 |
| mt_wifi/ate/mt_mac/ | 3.6.3 |
| mt_wifi/ate/wlan_service/ | 3.6.3 |
| mt_wifi/ate/wlan_service/agent/ | 3.6.3 |
| mt_wifi/ate/wlan_service/glue/ | 3.6.3 |
| mt_wifi/ate/wlan_service/glue/hal/ | 3.6.3 |
| mt_wifi/ate/wlan_service/glue/hal/include/ | 3.6.3 |
| mt_wifi/ate/wlan_service/glue/hal/logan/ | 3.6.3 |
| mt_wifi/ate/wlan_service/glue/osal/ | 3.6.3 |
| mt_wifi/ate/wlan_service/glue/osal/include/ | 3.6.3 |
| mt_wifi/ate/wlan_service/glue/osal/logan/ | 3.6.3 |
| mt_wifi/ate/wlan_service/include/ | 3.6.3 |
| mt_wifi/ate/wlan_service/service/ | 3.6.3 |
| mt_wifi/ate/wlan_service/service/include/ | 3.6.3 |
| mt_wifi/chip/ | 3.6.4／4.6.4 |
| mt_wifi/chip/mac_mt/ | 3.6.4 |
| mt_wifi/chip/mcu/ | 3.6.4 |
| mt_wifi/chip/mt7990/ | 3.6.4 |
| mt_wifi/chip/mt7992/ | 3.6.4 |
| mt_wifi/common/ | 3.6.5／4.6.5 |
| mt_wifi/common/bss_mngr/ | 3.6.5 |
| mt_wifi/common/dbg_txcmd/ | 3.6.5 |
| mt_wifi/common/dbg_txcmd/include/ | 3.6.5 |
| mt_wifi/common/fsm/ | 3.6.5 |
| mt_wifi/common/mgmt/ | 3.6.5 |
| mt_wifi/common/performance/ | 3.6.5 |
| mt_wifi/common/security/ | 3.6.5 |
| mt_wifi/common/security/pmf/ | 3.6.5 |
| mt_wifi/common/security/wpa3/ | 3.6.5 |
| mt_wifi/doc/ | 3.6.6／4.6.6 |
| mt_wifi/dvt/ | 3.6.7／4.6.7 |
| mt_wifi/dvt/include/ | 3.6.7 |
| mt_wifi/feature/ | 3.6.8／4.6.8 |
| mt_wifi/feature/band_steering/ | 3.6.8 |
| mt_wifi/feature/cosr/ | 3.6.8 |
| mt_wifi/feature/ft/ | 3.6.8 |
| mt_wifi/feature/ftm/ | 3.6.8 |
| mt_wifi/feature/hs_r2/ | 3.6.8 |
| mt_wifi/feature/igmp/ | 3.6.8 |
| mt_wifi/feature/map/ | 3.6.8 |
| mt_wifi/feature/mbo/ | 3.6.8 |
| mt_wifi/feature/mbss_11v/ | 3.6.8 |
| mt_wifi/feature/mlr/ | 3.6.8 |
| mt_wifi/feature/mwds/ | 3.6.8 |
| mt_wifi/feature/oce/ | 3.6.8 |
| mt_wifi/feature/ps/ | 3.6.8 |
| mt_wifi/feature/red/ | 3.6.8 |
| mt_wifi/feature/rrm/ | 3.6.8 |
| mt_wifi/feature/t2lm/ | 3.6.8 |
| mt_wifi/feature/twt/ | 3.6.8 |
| mt_wifi/feature/txbf/ | 3.6.8 |
| mt_wifi/feature/vow/ | 3.6.8 |
| mt_wifi/feature/wapp/ | 3.6.8 |
| mt_wifi/feature/whc/ | 3.6.8 |
| mt_wifi/feature/wps/ | 3.6.8 |
| mt_wifi/hif/ | 3.6.9／4.6.9 |
| mt_wifi/hw_ctrl/ | 3.6.10／4.6.10 |
| mt_wifi/hw_ctrl/hdev/ | 3.6.10 |
| mt_wifi/hw_ctrl/phy/ | 3.6.10 |
| mt_wifi/hw_ctrl/phy/phystate/ | 3.6.10 |
| mt_wifi/hw_ctrl/phy/rate_ctrl/ | 3.6.10 |
| mt_wifi/hw_ctrl/phy/txpwr/ | 3.6.10 |
| mt_wifi/hw_ctrl/phy/txpwr/sku_tables/ | 3.6.10 |
| mt_wifi/hw_ctrl/ser_mngr/ | 3.6.10 |
| mt_wifi/include/ | 3.6.11／4.6.11 |
| mt_wifi/include/ap/ | 3.6.11 |
| mt_wifi/include/chip/ | 3.6.11 |
| mt_wifi/include/chip/mac_mt/ | 3.6.11 |
| mt_wifi/include/chip/mac_mt/bmac/ | 3.6.11 |
| mt_wifi/include/chip/mac_mt/dmac/ | 3.6.11 |
| mt_wifi/include/chip/mac_mt/fmac/ | 3.6.11 |
| mt_wifi/include/chip/mt7990_coda/ | 3.6.11 |
| mt_wifi/include/chip/mt7992_coda/ | 3.6.11 |
| mt_wifi/include/common/ | 3.6.11 |
| mt_wifi/include/common/fsm/ | 3.6.11 |
| mt_wifi/include/common/iface/ | 3.6.11 |
| mt_wifi/include/common/mgmt/ | 3.6.11 |
| mt_wifi/include/common/security/ | 3.6.11 |
| mt_wifi/include/dvt/ | 3.6.11 |
| mt_wifi/include/dvt/verification/ | 3.6.11 |
| mt_wifi/include/feature/ | 3.6.11 |
| mt_wifi/include/feature/band_steering/ | 3.6.11 |
| mt_wifi/include/feature/cosr/ | 3.6.11 |
| mt_wifi/include/feature/ft/ | 3.6.11 |
| mt_wifi/include/feature/ftm/ | 3.6.11 |
| mt_wifi/include/feature/igmp/ | 3.6.11 |
| mt_wifi/include/feature/mbss_11v/ | 3.6.11 |
| mt_wifi/include/feature/mlr/ | 3.6.11 |
| mt_wifi/include/feature/red/ | 3.6.11 |
| mt_wifi/include/feature/t2lm/ | 3.6.11 |
| mt_wifi/include/feature/twt/ | 3.6.11 |
| mt_wifi/include/feature/txbf/ | 3.6.11 |
| mt_wifi/include/feature/wapp/ | 3.6.11 |
| mt_wifi/include/feature/wps/ | 3.6.11 |
| mt_wifi/include/hif/ | 3.6.11 |
| mt_wifi/include/hw_ctrl/ | 3.6.11 |
| mt_wifi/include/hw_ctrl/eeprom/ | 3.6.11 |
| mt_wifi/include/hw_ctrl/hdev/ | 3.6.11 |
| mt_wifi/include/hw_ctrl/mcu_hdr/ | 3.6.11 |
| mt_wifi/include/hw_ctrl/phy/ | 3.6.11 |
| mt_wifi/include/hw_ctrl/phy/txpwr/ | 3.6.11 |
| mt_wifi/include/hw_ctrl/phystate/ | 3.6.11 |
| mt_wifi/include/hw_ctrl/rate_ctrl/ | 3.6.11 |
| mt_wifi/include/mcu/ | 3.6.11 |
| mt_wifi/include/os/ | 3.6.11 |
| mt_wifi/include/os/cfg80211/ | 3.6.11 |
| mt_wifi/include/protocol/ | 3.6.11 |
| mt_wifi/include/sniffer/ | 3.6.11 |
| mt_wifi/include/sta/ | 3.6.11 |
| mt_wifi/include/wlanif/ | 3.6.11 |
| mt_wifi/license/ | 3.6.12／4.6.12 |
| mt_wifi/mk/ | 3.6.13／4.6.13 |
| mt_wifi/mk/config/ | 3.6.13 |
| mt_wifi/mk/obj/ | 3.6.13 |
| mt_wifi/os/ | 3.6.14／4.6.14 |
| mt_wifi/os/linux/ | 3.6.14 |
| mt_wifi/os/linux/cfg80211/ | 3.6.14 |
| mt_wifi/os/linux/plug_in/ | 3.6.14 |
| mt_wifi/os/linux/plug_in/warp_proxy/ | 3.6.14 |
| mt_wifi/os/linux/plug_in/warp_proxy/chips/ | 3.6.14 |
| mt_wifi/os/linux/plug_in/whnat/ | 3.6.14 |
| mt_wifi/profiles/ | 3.6.15／4.6.15 |
| mt_wifi/profiles/mt7990/ | 3.6.15 |
| mt_wifi/profiles/mt7992/ | 3.6.15 |
| mt_wifi/protocol/ | 3.6.16／4.6.16 |
| mt_wifi/protocol/ac/ | 3.6.16 |
| mt_wifi/protocol/ax/ | 3.6.16 |
| mt_wifi/protocol/be/ | 3.6.16 |
| mt_wifi/protocol/leagcy/ | 3.6.16 |
| mt_wifi/sta/ | 3.6.17／4.6.17 |
| mt_wifi/tools/ | 3.6.18／4.6.18 |
| mt_wifi/tools/fw_parser/ | 3.6.18 |
| mt_wifi/wlanif/ | 3.6.19／4.6.19 |
| warp_driver/ | 3.8／4.8 |
| warp_driver/warp/ | 3.8 |
| warp_driver/warp/bin/ | 3.8 |
| warp_driver/warp/mcu/ | 3.8 |
| warp_driver/warp/regs/ | 3.8 |
| warp_driver/warp/regs/coda/ | 3.8 |
| warp_driver/warp/regs/coda/reg_v2/ | 3.8 |
| warp_driver/warp/regs/coda/reg_v2_3/ | 3.8 |
| warp_driver/warp/regs/reg_v1/ | 3.8 |
| warp_driver/warp/regs/reg_v2/ | 3.8 |
| warp_driver/warp/regs/reg_v3/ | 3.8 |
| warp_driver/warp/regs/reg_v3_1/ | 3.8 |
| warp_driver/warp/regs/reg_v3_2/ | 3.8 |
| warp_driver/warp/tools/ | 3.8 |
| warp_driver/warp/warp_platform/ | 3.8 |
| wlan_hwifi/ | 3.9／4.9 |
| wlan_hwifi/bus/ | 3.9 |
| wlan_hwifi/chips/ | 3.9 |
| wlan_hwifi/chips/mt7990/ | 3.9 |
| wlan_hwifi/chips/mt7992/ | 3.9 |
| wlan_hwifi/doc/ | 3.9 |
| wlan_hwifi/firmware/ | 3.9 |
| wlan_hwifi/interface/ | 3.9 |
| wlan_hwifi/mcu/ | 3.9 |
| wlan_hwifi/scripts/ | 3.9 |
| wlan_hwifi/scripts/hwifi.package/ | 3.9 |
| wlan_hwifi/tools/ | 3.9 |
| wlan_hwifi/tools/colgin/ | 3.9 |
| wlan_hwifi/tools/colgin/wlan_hwifi/ | 3.9 |
| wlan_hwifi/tools/mt7915_coda/ | 3.9 |
| wlan_hwifi/tools/mt7990_coda/ | 3.9 |
| wlan_hwifi/tools/mt7992_coda/ | 3.9 |

### 两树不同构部分反查（包层与 files、patches）

这部分两树成员不同，分开索引：

| 对象 | 落章 |
|---|---|
| mt_wifi7 包层四文件（auto_build_kernel_5.x.sh、config.in、Makefile、make-l1profile.py） | 3.1 |
| mt_wifi7 files 八文件（wifi_e2p.init、wifi_e2p_sdb.init、wifi_fw_path.init、wifi-launch_testmode.sh、wifi_msp.init、wifi-select_sku.sh、wifi_testmode.init、wifi-testmode.sh） | 3.2 |
| mt_wifi7 patches 三补丁（970-fix-linux-6.6-fortify-warnings.patch、971-fix-gpl-symbol-ktime-get.patch、972-fix-PeerProbeReqSanity.patch） | 3.3 |
| mt_hwifi 包层两文件（config.in、Makefile） | 4.1 |
| mt_hwifi files 十个型号目录（BE14000-20251226、BE14000-20260311、BE19000-20251226、BE19000-20260311、BE3600-20251226、BE3600-20260311、BE5040-20250423、BE5040-20251225、BE5040-20260310、BE7200-20260310）及其 45 个固件 | 4.2 |
| mt_hwifi patches 一补丁（010-fix-fortify-mcu-wm-restart.patch） | 4.3 |

固件二进制文件名（WIFI_MT7990_PATCH_MCU_1_1_hdr.bin 等）同时出现在两处体系：src/bin（开发库形态，全型号集合）与 mt_hwifi/files/BE*（产品发布形态，按型号裁剪）；按文件名查固件先想这两处。

### 特殊条目反查

**隐藏条目全集**（find 点开头口径当次实测，两树各恰 2 文件，另有零隐藏目录、零符号链接）：

| 路径 | 字节数 | 落章 |
|---|---|---|
| <两树>/src/wlan_hwifi/.checkpatch.conf | 104 | 3.9／4.9 |
| <两树>/src/warp_driver/warp/bin/.dummy | 0（占位） | 3.8／4.8 |

**零字节空文件**（引自登记，共三类六处，两侧各一套）：mt_wifi/dvt/include/wrap_dvt.h、mt_wifi/os/linux/config.mk、warp_driver/warp/bin/.dummy。

**超大文件 TOP 十名**（不低于 250 万字节；字节数引自登记，其中五名经当次 ls 抽验一致）：

| 字节数 | 文件 | 所在目录 |
|---|---|---|
| 15901044 | WIFI_RAM_CODE_MT7990_1_1_.h | mt_wifi/include/hw_ctrl/mcu_hdr/ |
| 10368843 | WIFI_RAM_CODE_MT7992_1_1_.h | mt_wifi/include/hw_ctrl/mcu_hdr/ |
| 7194728 | PowerLimit_sku.h | mt_wifi/include/hw_ctrl/phy/txpwr/ |
| 7193504 | PowerLimit_mt7915.h | mt_wifi/include/hw_ctrl/phy/txpwr/ |
| 6842533 | PowerLimit.h | mt_wifi/include/hw_ctrl/phy/txpwr/ |
| 4627752 | wf_rom.axd | bin/mt7992/rebb/ |
| 4611320 | WIFI_RAM_CODE_MT7992_1_1_casan.bin | bin/mt7992/rebb/ |
| 4593672 | WIFI_RAM_CODE_MT7992_2_1_casan.bin | bin/mt7992/rebb/ |
| 4587128 | WIFI_RAM_CODE_MT7992_3_1_casan.bin | bin/mt7992/rebb/ |
| 2681656 | WIFI_RAM_CODE_MT7990_1_1.bin（mt_hwifi files 侧） | files/BE14000-20260311/ |

250 万字节以下、100 万字节以上的固件与寄存器头另有多枚（bin 各叶子目录、files 各型号档、reg_v3_2、firmware、chip/mcu 的 cmm_fw_uni_cmd.c 1174789），逐条见详情区对应小节。mcu_hdr 目录全部 23 个文件都是固件二进制的 .h 头文件形态（把 bin 内容转成 C 数组的产物），是理解"为什么 include 里会有十几兆文件"的关键。

**可执行位聚集地**（引自登记的就地标注）：src/wlan_hwifi 大面积带可执行位（bus、mcu、interface、firmware 全部或多数文件，scripts 下脚本类）；src/bin 固件部分可执行；构建工具 bin2h（tools 与 warp/tools 各一枚）、dat2h 与 data2h（hw_ctrl/phy/txpwr）、coda.sh（regs/reg_v3 系列）；warp/mcu/warp_woctrl.c。可执行位在此树不严格对应语义，排查时勿据其推断文件性质。

### 双树差异文件反查（18 个）

`diff -rq` 整体复跑恰 18 行差异、零 Only in（当次，退出码 1 为发现差异的正常语义）。分块分解：bin 0、mt_wifi 5、mt_wifi_ap 1、warp_driver 12、wlan_hwifi 0。逐条：

| 序 | 相对路径（src/ 下） | 字节数（mt_wifi7／mt_hwifi） |
|---|---|---|
| 1 | mt_wifi/chip/mcu/cmm_fw_uni_event.c | 306381／301781 |
| 2 | mt_wifi/chip/mcu/mt_fdb.c | 22645／22262 |
| 3 | mt_wifi/chip/mt7992/mt7992.c | 469537／468324 |
| 4 | mt_wifi/common/capi.c | 80360／79811 |
| 5 | mt_wifi/mk/config/config_chipset.mk | 9985／8128 |
| 6 | mt_wifi_ap/Makefile | 7130／6634 |
| 7 | warp_driver/warp/Makefile | 4183／4227 |
| 8 | warp_driver/warp/mcu/warp_ccif.c | 4357／4357 |
| 9 | warp_driver/warp/mcu/warp_cmd.c | 2544／2544 |
| 10 | warp_driver/warp/mcu/warp_evt.c | 7600／7600 |
| 11 | warp_driver/warp/mcu/warp_fwdl.c | 15517／15517 |
| 12 | warp_driver/warp/mcu/warp_msg.c | 20033／20033 |
| 13 | warp_driver/warp/mcu/warp_wo.c | 22155／22155 |
| 14 | warp_driver/warp/mcu/warp_woctrl.c | 13513／13483 |
| 15 | warp_driver/warp/regs/reg_v2/warp_hw_v2.c | 134463／134463 |
| 16 | warp_driver/warp/regs/reg_v2/warp_mt7986.c | 12206／12206 |
| 17 | warp_driver/warp/warp_proc.c | 50115／50109 |
| 18 | warp_driver/warp/warp_ser.c | 10969／10955 |

特别提示：表中第 8 至 13、15、16 共八个文件在两树字节数相同却内容不同（diff 判定不同）——字节数一致不能代替内容比对。mtime 差异补充见第 5 章。

### 同名跨块关系表

改动评估前先查此表：下列对象在多处出现同名或同源内容，动一处需检查其余。

**型号系列 mt7990／mt7992 的跨块分布**（另有少量 mt7991、mt7993、mt7915、mt7988 等型号伴生文件随附）：

| 位置 | 内容性质 | 落章 |
|---|---|---|
| src/bin/mt7990、src/bin/mt7992 | 固件二进制库（EEPROM、PATCH、RAM_CODE） | 3.5／4.5 |
| src/mt_wifi/chip/mt7990、src/mt_wifi/chip/mt7992 | 芯片初始化源码（mt7990.c、mt7992.c 等） | 3.6.4 |
| src/mt_wifi/profiles/mt7990、src/mt_wifi/profiles/mt7992 | 运行配置 dat（53 枚） | 3.6.15 |
| src/mt_wifi/include/chip/mt7990_cr.h、mt7992_cr.h 及 mt7990.h 等 | 寄存器与芯片头文件 | 3.6.11 |
| src/mt_wifi/include/chip/mt7990_coda、mt7992_coda | 寄存器头全集（35 与 38 文件） | 3.6.11 |
| src/wlan_hwifi/chips/mt7990、src/wlan_hwifi/chips/mt7992 | hal 层源码与寄存器头（12 与 13 文件） | 3.9 |
| src/wlan_hwifi/tools/mt7990_dbg.c、mt7992_dbg.c、mt7993_dbg.c | 调试工具源码 | 3.9 |
| src/wlan_hwifi/tools/mt7990_coda、mt7992_coda | 寄存器头精简集（各 3 文件） | 3.9 |
| mt_hwifi files/BE* 型号档 | 产品固件（按型号裁剪的 bin 子集） | 4.2 |

**include 与源码目录的对应关系**：mt_wifi/include/ 下 13 个子目录中，ap、chip、common、dvt、feature、hif、hw_ctrl、os、protocol、sta、wlanif 十一个与 mt_wifi/ 下同名源码目录对应，头文件与实现分离；改任一 .c 前应查 include 同名目录下的 .h 是否需同步。例外两个：include/mcu 的对应实现不在 mt_wifi/ 一级而在 chip/mcu；include/sniffer 无独立实现目录，相关实现在 common 层的 sniffer_prism.c、sniffer_radiotap.c 等散文件。

**coda 寄存器头家族六处**：mt_wifi/include/chip/mt7990_coda、mt_wifi/include/chip/mt7992_coda、wlan_hwifi/tools/mt7915_coda、wlan_hwifi/tools/mt7990_coda、wlan_hwifi/tools/mt7992_coda、warp_driver/warp/regs/coda（其下再有 reg_v2、reg_v2_3 二级）。同名文件跨处重复实例：wf_rro_top.h 以 340742 字节出现在 chips/mt7990 与 tools/mt7990_coda、以 192584 字节出现在 chips/mt7992 与 tools/mt7992_coda（均为可执行位差异 aside 的同内容副本，字节数引自登记）。

**rules.mk 全域分布**：两侧各 52 个（find 计数相等），且全部集中在 src/mt_wifi 块内——覆盖 ap、chip（含 mac_mt、mcu、mt7990、mt7992）、common（含 bss_mngr、dbg_txcmd、fsm、mgmt、performance、security 及 pmf、wpa3）、dvt、feature 全部 22 个子目录、hif、hw_ctrl（含 hdev、phy、ser_mngr）、mk/obj 的 12 个 obj.mk、os/linux（含 cfg80211）、profiles、protocol（含 ac、ax、be、leagcy）、sta 以及各层级自身。bin、mt_wifi_ap、warp_driver、wlan_hwifi 四块无 rules.mk，走各自的构建方式。

**Makefile 多处同名**：两树包层 Makefile、src/mt_wifi_ap/Makefile（差异文件之一）、src/warp_driver/warp/Makefile（差异文件之一）、mt_wifi/os/linux/ 下 Makefile.6、Makefile.clean、Makefile.mt_wifi_ap、Makefile.mt_wifi_cmn、plug_in 下两个插件 Makefile、mt_wifi/tools/Makefile、hw_ctrl/phy/txpwr/Makefile、sku_tables/Makefile、wlan_hwifi/scripts/hwifi.package/Makefile、colgin/wlan_hwifi/Makefile。同名不同物，按路径区分。

**自嵌套目录**：wlan_hwifi/tools/colgin/wlan_hwifi/ 是两树唯一以本树名为名的嵌套目录（打包模板形态，内含 config.in 与 Makefile）。

**warp 三副本**：drivers 层独立包 warp/（不在本册范围，见 v1）、mt_wifi7/src/warp_driver/warp/（3.8）、mt_hwifi/src/warp_driver/warp/（4.8）；三副本两两有差异，v1 第 4.4 节有逐项对照。

## 3. mt_wifi7 包全量

本章登记 `package/mtk/drivers/mt_wifi7/` 整棵树。**数据来源声明**：本章清单正文（各目录逐条成员登记：名称＋字节数＋mtime）引自 2026 年 08 月 24 日 16:10 时点的实测登记（原件见同目录重构前快照）；本册作者于同日 18:23 时点起复跑了全部块级汇总数字、抽样核对代表性条目与全部差异文件的两侧字节数，结果见第 6 章。除特别注明外，所有路径省略共同前缀 `package/mtk/drivers/mt_wifi7/`；正文中"当次证据"字样指清单实测时点（16:10）执行的命令，非本册重构时点。各块章首的"本块定位卡"为本册新增，其规模数字为 18 时点当次 find 实测。

### 3.1 包层

当次证据：`ls -la package/mtk/drivers/mt_wifi7 | cat -n`：条目 7 个（cat -n 第 4 至 10 行），其中文件 4、目录 3；无隐藏条目（ls -la 口径）。本节对象在总图的位置：包层总图 mt_wifi7 分支根行。

```
auto_build_kernel_5.x.sh   文件 1609 字节 mtime 6月 28 23:01（可执行 rwxrwxr-x）
config.in                  文件 30843 字节 mtime 6月 28 23:01
files/                     目录 mtime 7月 1 12:06 → 见 3.2 节
Makefile                   文件 16979 字节 mtime 6月 28 23:01
make-l1profile.py          文件 3857 字节 mtime 6月 28 23:01（可执行 rwxrwxr-x）
patches/                   目录 mtime 6月 28 23:01 → 见 3.3 节
src/                       目录 mtime 6月 28 23:01 → 见 3.4 节
```

### 3.2 files/

当次证据：`ls -la package/mtk/drivers/mt_wifi7/files | cat -n`：条目 8 个，全部为文件，无子目录、无隐藏条目。本节对象在总图的位置：包层总图 mt_wifi7 分支 files 行；条目计数经 18 时点 find 复核为 8。

```
wifi_e2p.init              文件 2821 字节 mtime 7月 1 12:06
wifi_e2p_sdb.init          文件 2198 字节 mtime 6月 28 23:01
wifi_fw_path.init          文件 117 字节 mtime 6月 28 23:01
wifi-launch_testmode.sh    文件 410 字节 mtime 6月 28 23:01
wifi_msp.init              文件 200 字节 mtime 6月 28 23:01
wifi-select_sku.sh         文件 1650 字节 mtime 6月 28 23:01
wifi_testmode.init         文件 2663 字节 mtime 6月 28 23:01
wifi-testmode.sh           文件 871 字节 mtime 6月 28 23:01
```

### 3.3 patches/

当次证据：`ls -la package/mtk/drivers/mt_wifi7/patches | cat -n`：条目 3 个，全部为文件，无子目录、无隐藏条目。本节对象在总图的位置：包层总图 mt_wifi7 分支 patches 行；条目计数经 18 时点 find 复核为 3。

```
970-fix-linux-6.6-fortify-warnings.patch   文件 27512 字节 mtime 6月 28 23:01
971-fix-gpl-symbol-ktime-get.patch         文件 7505 字节 mtime 6月 28 23:01
972-fix-PeerProbeReqSanity.patch           文件 2018 字节 mtime 6月 28 23:01
```

### 3.4 src/ 第一层

当次证据：`ls -la package/mtk/drivers/mt_wifi7/src | cat -n`：条目 5 个，全部为目录，无直接文件、无隐藏条目。本节对象在总图的位置：src 骨架总图根节点；五个块的展开与定位卡见 3.5 至 3.9 节。

```
bin/            目录 mtime 6月 28 23:01 → 见 3.5 节
mt_wifi/        目录 mtime 6月 28 23:01 → 见 3.6 节
mt_wifi_ap/     目录 mtime 7月 1 15:16 → 见 3.7 节
warp_driver/    目录 mtime 6月 28 23:01 → 见 3.8 节
wlan_hwifi/     目录 mtime 6月 28 23:01 → 见 3.9 节
```

### 3.5 src/bin/

> **本块定位卡**　完整路径 `mt_wifi7/src/bin/`；总图位置：src 骨架总图第一个一级分支（bin 行）。块规模：9 目录（含块自身）／107 文件，18 时点 find 实测。块内结构：两条芯片固件线——mt7990 线（mobile、rebb 两档，rebb 下再分 2adie_triband 与 ccn34）与 mt7992 线（rebb 档，下分 ccn34）。双树关系：与 mt_hwifi 对应块 diff 零差异、内容完全相同（对称清单见 4.5 节）。特征：六个固件叶子目录全部含不低于 100 万字节文件（总图标记【巨】）；无隐藏文件。

#### 3.5.1 src/bin/

当次证据：`ls -la …/src/bin | cat -n`：条目 2 个，均为目录。

```
mt7990/   目录 mtime 6月 28 23:01 → 见 3.5.2 节
mt7992/   目录 mtime 6月 28 23:01 → 见 3.5.7 节
```

#### 3.5.2 src/bin/mt7990/

当次证据：`ls -la …/src/bin/mt7990 | cat -n`：条目 2 个，均为目录。

```
mobile/   目录 mtime 6月 28 23:01 → 见 3.5.3 节
rebb/     目录 mtime 6月 28 23:01 → 见 3.5.4 节
```

#### 3.5.3 src/bin/mt7990/mobile/

当次证据：`ls -la …/src/bin/mt7990/mobile | cat -n`：条目 4 个，均为文件（find 复核：4）。

```
EEPROM_MT7990.bin                        文件 7680 字节 mtime 6月 28 23:01
wf_rom.bin                               文件 286796 字节 mtime 6月 28 23:01（可执行）
WIFI_MT7990_PATCH_MCU_1_1_hdr.bin        文件 19424 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7990_1_1.bin             文件 2012072 字节 mtime 6月 28 23:01
```

#### 3.5.4 src/bin/mt7990/rebb/

当次证据：`ls -la …/src/bin/mt7990/rebb | cat -n`：条目 18 个＝目录 2＋文件 16（find 复核第一层文件：16）。

```
2adie_triband/                            目录 mtime 6月 28 23:01 → 见 3.5.5 节
ccn34/                                    目录 mtime 6月 28 23:01 → 见 3.5.6 节
MT7990_EEPROM_255_eFEM.bin                文件 7680 字节 mtime 6月 28 23:01
MT7990_EEPROM.bin                         文件 7680 字节 mtime 6月 28 23:01（可执行）
MT7990_EEPROM_dualband.bin                文件 7680 字节 mtime 6月 28 23:01
MT7990_EEPROM_iFEM233.bin                 文件 7680 字节 mtime 6月 28 23:01
MT7990_EEPROM_testmode.bin                文件 7680 字节 mtime 6月 28 23:01（可执行）
MT7990_ePAeLNA_EEPROM_6G_only.bin         文件 7680 字节 mtime 6月 28 23:01
MT7990_ePAeLNA_EEPROM.bin                 文件 7680 字节 mtime 6月 28 23:01（可执行）
MT7990_ePAiLNA_EEPROM.bin                 文件 7680 字节 mtime 6月 28 23:01
MT7990_iPAeLNA_EEPROM.bin                 文件 7680 字节 mtime 6月 28 23:01
MT7990_iPAiLNA_EEPROM.bin                 文件 7680 字节 mtime 6月 28 23:01
wf_rom.bin                                文件 286796 字节 mtime 6月 28 23:01（可执行）
WIFI_MT7990_PATCH_MCU_1_1_hdr.bin         文件 23968 字节 mtime 6月 28 23:01
WIFI_MT7990_PHY_RAM_CODE_1_1.bin          文件 191720 字节 mtime 6月 28 23:01（可执行）
WIFI_MT7990_WACPU_RAM_CODE_1_1.bin        文件 516272 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7990_1_1.bin              文件 2622832 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin     文件 2105520 字节 mtime 6月 28 23:01
```

#### 3.5.5 src/bin/mt7990/rebb/2adie_triband/

当次证据：`ls -la …/src/bin/mt7990/rebb/2adie_triband | cat -n`：条目 5 个，均为文件（find 复核：5）。

```
WIFI_MT7990_PATCH_MCU_1_1_hdr.bin               文件 23968 字节 mtime 6月 28 23:01
WIFI_MT7990_WACPU_RAM_CODE_1_1.bin              文件 516272 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7990_1_1.bin                    文件 2620976 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin           文件 2113968 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7990_1_1_TESTMODE_ICAP.bin      文件 1975792 字节 mtime 6月 28 23:01
```

#### 3.5.6 src/bin/mt7990/rebb/ccn34/

当次证据：`ls -la …/src/bin/mt7990/rebb/ccn34 | cat -n`：条目 3 个，均为文件（find 复核：3）。

```
WIFI_MT7990_PATCH_MCU_1_1_hdr.bin          文件 23968 字节 mtime 6月 28 23:01
WIFI_MT7990_WACPU_RAM_CODE_1_1.bin         文件 516272 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7990_1_1.bin               文件 2622896 字节 mtime 6月 28 23:01
```

#### 3.5.7 src/bin/mt7992/

当次证据：`ls -la …/src/bin/mt7992 | cat -n`：条目 1 个，为目录。

```
rebb/   目录 mtime 6月 28 23:01 → 见 3.5.8 节
```

#### 3.5.8 src/bin/mt7992/rebb/

当次证据：`ls -la …/src/bin/mt7992/rebb | cat -n`：条目 68 个＝目录 1＋文件 67（find 复核第一层文件：67）。以下按文件类别分四段转录：四段代码块按序拼接即为 ls 完整输出的 68 个条目，条目文字与顺序未作任何改动。

**子目录与 EEPROM 配置档（1 目＋17 文）**

```
ccn34/                                            目录 mtime 6月 28 23:01 → 见 3.5.9 节
MT7991_MT7976_EEPROM_BE5040_ePAeLNA.bin           文件 7680 字节 mtime 6月 28 23:01
MT7991_MT7976_EEPROM_BE5040_iPAiLNA.bin           文件 7680 字节 mtime 6月 28 23:01
MT7992_EEPROM.bin                                 文件 7680 字节 mtime 6月 28 23:01
MT7992_EEPROM_testmode.bin                        文件 7680 字节 mtime 6月 28 23:01
MT7992_ePAeLNA_EEPROM.bin                         文件 7680 字节 mtime 6月 28 23:01
MT7992_ePAiLNA_EEPROM.bin                         文件 7680 字节 mtime 6月 28 23:01
MT7992_iPAeLNA_EEPROM.bin                         文件 7680 字节 mtime 6月 28 23:01
MT7992_iPAiLNA_EEPROM.bin                         文件 7680 字节 mtime 6月 28 23:01
MT7992_MT7975_MT7977_EEPROM_BE6800_2i5e_sky_nonlinear.bin   文件 7680 字节 mtime 6月 28 23:01
MT7992_MT7975_MT7977_EEPROM_BE7200_2i5e_sky_nonlinear.bin   文件 7680 字节 mtime 6月 28 23:01
MT7992_MT7975_MT7979_EEPROM_BE3600_2i5i.bin       文件 7680 字节 mtime 6月 28 23:01
MT7992_MT7975_MT7979_EEPROM_BE3600_2i6i.bin       文件 7680 字节 mtime 6月 28 23:01
MT7992_MT7975_MT7979_EEPROM_BE3600_5i6i.bin       文件 7680 字节 mtime 6月 28 23:01
MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin    文件 7680 字节 mtime 6月 28 23:01
MT7992_MT7976_MT7977_EEPROM_BE7200_ePAeLNA_midFEM.bin   文件 7680 字节 mtime 6月 28 23:01
MT7992_MT7978_MT7979_EEPROM_BE6500_iPAiLNA.bin    文件 7680 字节 mtime 6月 28 23:01
MT7992_SDB_EEPROM.bin                             文件 24576 字节 mtime 6月 28 23:01
```

**ROM 镜像与 MCU 补丁（11 文件）**

```
wf_rom.axd                                        文件 4627752 字节 mtime 6月 28 23:01（可执行）
wf_rom.bin                                        文件 299320 字节 mtime 6月 28 23:01（可执行）
WIFI_MT7992_PATCH_MCU_1_1_hdr.bin                 文件 20640 字节 mtime 6月 28 23:01
WIFI_MT7992_PATCH_MCU_1_1_hdr_casan.bin           文件 26592 字节 mtime 6月 28 23:01
WIFI_MT7992_PATCH_MCU_2_1_hdr.bin                 文件 20640 字节 mtime 6月 28 23:01
WIFI_MT7992_PATCH_MCU_2_1_hdr_casan.bin           文件 26592 字节 mtime 6月 28 23:01
WIFI_MT7992_PATCH_MCU_3_1_hdr.bin                 文件 20640 字节 mtime 6月 28 23:01
WIFI_MT7992_PATCH_MCU_3_1_hdr_casan.bin           文件 26592 字节 mtime 6月 28 23:01
WIFI_MT7992_PATCH_MCU_4_1_hdr.bin                 文件 20768 字节 mtime 6月 28 23:01
WIFI_MT7992_PATCH_MCU_5_1_hdr.bin                 文件 20768 字节 mtime 6月 28 23:01
WIFI_MT7992_PATCH_MCU_6_1_hdr.bin                 文件 20768 字节 mtime 6月 28 23:01
```

**PHY 与 WACPU 微码（18 文件）**

```
WIFI_MT7992_PHY_RAM_CODE_1_1.bin                  文件 63536 字节 mtime 6月 28 23:01
WIFI_MT7992_PHY_RAM_CODE_1_1_casan.bin            文件 63544 字节 mtime 6月 28 23:01
WIFI_MT7992_PHY_RAM_CODE_2_1.bin                  文件 63536 字节 mtime 6月 28 23:01
WIFI_MT7992_PHY_RAM_CODE_2_1_casan.bin            文件 63544 字节 mtime 6月 28 23:01
WIFI_MT7992_PHY_RAM_CODE_3_1.bin                  文件 63536 字节 mtime 6月 28 23:01
WIFI_MT7992_PHY_RAM_CODE_3_1_casan.bin            文件 63544 字节 mtime 6月 28 23:01
WIFI_MT7992_PHY_RAM_CODE_4_1.bin                  文件 63540 字节 mtime 6月 28 23:01
WIFI_MT7992_PHY_RAM_CODE_5_1.bin                  文件 63540 字节 mtime 6月 28 23:01
WIFI_MT7992_PHY_RAM_CODE_6_1.bin                  文件 63540 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_1_1.bin                文件 536240 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_1_1_casan.bin          文件 536240 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_2_1.bin                文件 536240 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_2_1_casan.bin          文件 536240 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_3_1.bin                文件 536240 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_3_1_casan.bin          文件 536240 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_4_1.bin                文件 536240 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_5_1.bin                文件 536240 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_6_1.bin                文件 536240 字节 mtime 6月 28 23:01
```

**主 RAM_CODE 固件（21 文件，含 idx 变体六枚）**

```
WIFI_RAM_CODE_MT7992_1_1.bin                      文件 1710304 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_1_1_casan.bin                文件 4611320 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_1_1_TESTMODE.bin             文件 1724320 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_2_1.bin                      文件 1670144 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_2_1_casan.bin                文件 4593672 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_2_1_TESTMODE.bin             文件 1684144 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_3_1.bin                      文件 1675616 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_3_1_casan.bin                文件 4587128 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_3_1_TESTMODE.bin             文件 1689616 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_4_1.bin                      文件 1667588 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_4_1_TESTMODE.bin             文件 1681588 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_5_1.bin                      文件 1667588 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_5_1_TESTMODE.bin             文件 1681588 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_6_1.bin                      文件 1674340 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_6_1_TESTMODE.bin             文件 1688292 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_idx_1_1.bin                  文件 1650912 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_idx_2_1.bin                  文件 1646816 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_idx_3_1.bin                  文件 1648416 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_idx_4_1.bin                  文件 1641188 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_idx_5_1.bin                  文件 1641188 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_idx_6_1.bin                  文件 1641828 字节 mtime 6月 28 23:01
```

#### 3.5.9 src/bin/mt7992/rebb/ccn34/

当次证据：`ls -la …/src/bin/mt7992/rebb/ccn34 | cat -n`：条目 12 个，均为文件（find 复核：12）。

```
WIFI_MT7992_PATCH_MCU_4_1_hdr.bin            文件 20768 字节 mtime 6月 28 23:01
WIFI_MT7992_PATCH_MCU_5_1_hdr.bin            文件 20768 字节 mtime 6月 28 23:01
WIFI_MT7992_PATCH_MCU_6_1_hdr.bin            文件 20768 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_4_1.bin           文件 536240 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_5_1.bin           文件 536240 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_6_1.bin           文件 536240 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_4_1.bin                 文件 1667700 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_5_1.bin                 文件 1667700 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_6_1.bin                 文件 1674372 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_idx_4_1.bin             文件 1641252 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_idx_5_1.bin             文件 1641252 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_idx_6_1.bin             文件 1641956 字节 mtime 6月 28 23:01
```

bin 块清单与计数互证：六个固件叶子目录的文件清单条目相加 4＋16＋5＋3＋67＋12＝107，与块 find 文件计数 107 一致；目录节点 9（块自身＋八个子目录），与块 find 目录计数 9 一致。

### 3.6 src/mt_wifi/

> **本块定位卡**　完整路径 `mt_wifi7/src/mt_wifi/`；总图位置：src 骨架总图第二个一级分支（mt_wifi 行）。块规模：136 目录（含块自身）／984 文件，18 时点 find 实测，是 src 五块中的主体源码块（约占两树全部文件的七成）。块内结构：18 个一级子目录按字母序 ap、ate、chip、common、doc、dvt、feature、hif、hw_ctrl、include、license、mk、os、profiles、protocol、sta、tools、wlanif；其中 include 子树（45 目／431 文）为全树最大目录。双树关系：与 mt_hwifi 对应块存在 5 个内容差异文件（cmm_fw_uni_event.c、mt_fdb.c、mt7992.c、capi.c、config_chipset.mk，见反查索引与第 5 章）。特征：chip/mcu 与 mk/config 含差异文件；chip/mcu、include/hw_ctrl/mcu_hdr、include/hw_ctrl/phy/txpwr 含巨型文件；rules.mk 全域 52 个全部在本块内。本块 18 个一级子树文件数已经 18 时点逐一 find 复核，各子树值相加与块计数 984 一致（6.1 表第 37 至 51 项即此复核的分组记录）。

#### 3.6.1 src/mt_wifi/ 本层

当次证据：`ls -la …/src/mt_wifi | cat -n`：条目 18 个，均为目录，无直接文件、无隐藏条目。

```
ap/           目录 mtime 6月 28 23:01 → 见 3.6.2 节
ate/          目录 mtime 6月 28 23:01 → 见 3.6.3 节
chip/         目录 mtime 6月 28 23:01 → 见 3.6.4 节
common/       目录 mtime 8月 5 01:00 → 见 3.6.5 节
doc/          目录 mtime 6月 28 23:01 → 见 3.6.6 节
dvt/          目录 mtime 6月 28 23:01 → 见 3.6.7 节
feature/      目录 mtime 6月 28 23:01 → 见 3.6.8 节
hif/          目录 mtime 6月 28 23:01 → 见 3.6.9 节
hw_ctrl/      目录 mtime 7月 2 22:38 → 见 3.6.10 节
include/      目录 mtime 6月 28 23:01 → 见 3.6.11 节
license/      目录 mtime 6月 28 23:01 → 见 3.6.12 节
mk/           目录 mtime 6月 28 23:01 → 见 3.6.13 节
os/           目录 mtime 6月 28 23:01 → 见 3.6.14 节
profiles/     目录 mtime 6月 28 23:01 → 见 3.6.15 节
protocol/     目录 mtime 6月 28 23:01 → 见 3.6.16 节
sta/          目录 mtime 6月 28 23:01 → 见 3.6.17 节
tools/        目录 mtime 6月 28 23:01 → 见 3.6.18 节
wlanif/       目录 mtime 6月 28 23:01 → 见 3.6.19 节
```

#### 3.6.2 src/mt_wifi/ap/

当次证据：`ls -la …/src/mt_wifi/ap | cat -n`：条目 19 个，均为文件，无子目录（find 复核：19）。

```
ap_autoChSel.c     文件 159792 字节 mtime 6月 28 23:01
ap.c               文件 306381 字节 mtime 6月 28 23:01
ap_cfg.c           文件 948147 字节 mtime 6月 28 23:01
ap_ch_prio.c       文件 15847 字节 mtime 6月 28 23:01
apcli_link_cover.c 文件 4151 字节 mtime 6月 28 23:01
ap_data.c          文件 169750 字节 mtime 6月 28 23:01
ap_ids.c           文件 11248 字节 mtime 6月 28 23:01
ap_mbss.c          文件 25515 字节 mtime 6月 28 23:01
ap_mbss_inf.c      文件 5027 字节 mtime 6月 28 23:01
ap_mlme.c          文件 28200 字节 mtime 6月 28 23:01
ap_muru.c          文件 179914 字节 mtime 6月 28 23:01
ap_qload.c         文件 29705 字节 mtime 6月 28 23:01
ap_repeater.c      文件 48701 字节 mtime 6月 28 23:01
ap_sanity.c        文件 1144 字节 mtime 6月 28 23:01
ap_sec.c           文件 51011 字节 mtime 6月 28 23:01
ap_wds.c           文件 53909 字节 mtime 6月 28 23:01
ap_wds_inf.c       文件 2946 字节 mtime 6月 28 23:01
ap_wpa.c           文件 7028 字节 mtime 6月 28 23:01
rules.mk           文件 475 字节 mtime 6月 28 23:01
```

#### 3.6.3 src/mt_wifi/ate/

当次证据：`ls -la …/src/mt_wifi/ate | cat -n`：条目 4 个＝文件 1＋目录 3。

```
ate_agent.c     文件 157758 字节 mtime 6月 28 23:01
include/        目录 mtime 6月 28 23:01 → 清单见下
mt_mac/         目录 mtime 6月 28 23:01 → 清单见下
wlan_service/   目录 mtime 6月 28 23:01 → 清单见下
```

`ate/include/`：`ls -la` 条目 8 个，均为文件——ate.h 23732 字节、ate_agent.h 7814 字节、mt_testmode.h 9433 字节、mt_testmode_bmac.h 1168 字节、mt_testmode_dmac.h 1227 字节、mt_testmode_fmac.h 1309 字节、testmode_common.h 751 字节、testmode_ioctl.h 13032 字节（mtime 全部 6月 28 23:01）。

`ate/mt_mac/`：`ls -la` 条目 3 个，均为文件——mt_testmode_bmac.c 20559 字节、mt_testmode_dmac.c 9543 字节、mt_testmode_fmac.c 16242 字节（mtime 全部 6月 28 23:01）。

`ate/wlan_service/`：条目 4 个，均为目录——agent、glue、include、service（mtime 全部 6月 28 23:01）。其内部：

- `wlan_service/agent/`：1 文件——agent.c 276817 字节。
- `wlan_service/glue/`：2 目录——hal、osal。`glue/hal/include/`：2 文件 operation.h 26439、test_mac.h 1522；`glue/hal/logan/`：3 文件 operation_logan.c 120158、test_dmac.c 3467、test_fmac.c 664；`glue/osal/include/`：2 文件 net_adaption.h 60553、sys_adaption.h 13119；`glue/osal/logan/`：2 文件 net_adaption_logan.c 137939、sys_adaption_logan.c 4887。
- `wlan_service/include/`：1 文件——agent.h 11143 字节。
- `wlan_service/service/`：2 文件 service_test.c 106784、test_engine.c 95381＋1 目录 include；`service/include/`：2 文件 service_test.h 18141、test_engine.h 4483。

ate 子树清单与计数互证：文件 1＋8＋3＋1＋2＋3＋2＋2＋1＋2＋2＝27，与 find 计数 27 一致（18 时点复核一致）。

#### 3.6.4 src/mt_wifi/chip/

当次证据：`ls -la …/src/mt_wifi/chip | cat -n`：条目 6 个＝文件 2＋目录 4。

```
mac_mt/       目录 mtime 6月 28 23:01
mcu/          目录 mtime 8月 5 01:03
mt7990/       目录 mtime 6月 28 23:01
mt7992/       目录 mtime 8月 6 04:52
mt_cmm_mac.c  文件 8625 字节 mtime 6月 28 23:01
rules.mk      文件 83 字节 mtime 6月 28 23:01
```

`chip/mac_mt/`：3 文件——mt_bmac.c 8320、mt_fmac.c 140610、rules.mk 125（mtime 全部 6月 28 23:01）。

`chip/mcu/`：10 文件——andes_core.c 29216、andes_mt.c 190507、cmm_fw_uni_cmd.c 1174789、cmm_fw_uni_event.c 306381（mtime 8月 5 01:03）、fw_cmd.c 190935、mcu.c 1502、mt_cmd.c 572819、mt_fdb.c 22645（mtime 8月 5 01:03）、rules.mk 334、wifi_md_coex.c 5442（其余 mtime 全部 6月 28 23:01）。注：cmm_fw_uni_event.c 与 mt_fdb.c 是双树差异文件之一（反查索引与第 5 章）。

`chip/mt7990/`：4 文件——mt7990.c 438220、mt7990_dbg.c 199762、mt7990_ser.c 16262、rules.mk 201（mtime 全部 6月 28 23:01）。

`chip/mt7992/`：4 文件——mt7992.c 469537（mtime 8月 6 04:52）、mt7992_dbg.c 209052、mt7992_ser.c 16256、rules.mk 201（其余 mtime 全部 6月 28 23:01）。注：mt7992.c 是双树差异文件之一。

chip 子树清单与计数互证：文件 2＋3＋10＋4＋4＝23，与 find 计数 23 一致（18 时点复核一致）。

#### 3.6.5 src/mt_wifi/common/

当次证据：`ls -la …/src/mt_wifi/common | cat -n`：条目 70 个＝文件 64（find 复核第一层文件：64）＋目录 6。

本层 64 个文件（名称＋字节数，mtime 除注明外全部 6月 28 23:01）：a4_conn.c 28905、action.c 63826、afc.c 138404、ba_action.c 112501、bcn.c 137585、bgnd_scan.c 84416、capi.c 80360（mtime 8月 5 01:00，双树差异文件之一）、client_wds.c 5777、cmm_cfg.c 401525、cmm_cmd.c 29597、cmm_data.c 224598、cmm_info.c 706508、cmm_info_element.c 46602、cmm_mat.c 11437、cmm_mat_iparp.c 21804、cmm_mat_ipv6.c 24172、cmm_mat_pppoe.c 28030、cmm_radar.c 58294、cmm_rdm_mt.c 301570、cmm_rvr_dbg.c 38749、cmm_sanity.c 79652、cmm_sync.c 55738、cmm_tcprack.c 40499、config_phy.c 8330、dabs_qos.c 53867、dbg_ctrl.c 26610、dump.c 10783、fd.c 5127、fpga.c 459、fp_qm.c 43400、he_cfg.c 54753、log_time.c 4119、misc_app.c 5069、mld_link_mgr.c 117327、mlme.c 196522、multi_channel.c 0、multi_hif.c 4260、nfc.c 788、op_class.c 118354、qm.c 58951、qos.c 57389、routing_tab.c 15573、rt_channel.c 152471、rt_led.c 27818、rtmp_init.c 64487、rtmp_init_inf.c 39339、rtmp_timer.c 10504、rt_os_util.c 7448、rules.mk 1769、safe_chn.c 42154、scan.c 60946、scan_util.c 11095、scs.c 3073、sniffer_prism.c 7060、sniffer_radiotap.c 54762、spectrum.c 81503、sys_log.c 11131、tmr.c 7751、token.c 19958、txs.c 13116、vendor.c 30973、wdev.c 39097、wifi_sys_info.c 60340、wifi_sys_notify.c 2327。

本层 6 个目录及其内部：

- `bss_mngr/`：5 文件 bss_mngr.c 217430、bss_mngr_element.c 76848、bss_mngr_main.c 69765、bss_mngr_sec.c 12272、rules.mk 200（mtime 全部 6月 28 23:01）。
- `dbg_txcmd/`：3 文件 dbg_txcmd.c 15161、dbg_txcmd_framework.c 5876、rules.mk 152＋1 目录 include；`include/`：3 文件 dbg_txcmd.h 5996、dbg_txcmd_export.h 1001、dbg_txcmd_framework.h 3481。
- `fsm/`：13 文件 ap_mgmt_assoc.c 169696、ap_mgmt_auth.c 57484、ap_mgmt_cntl.c 3163、ap_mgmt_sync.c 44134、fsm_assoc.c 102171、fsm_auth.c 25678、fsm_cntl.c 20750、fsm_sync.c 98431、rules.mk 529、sta_mgmt_assoc.c 115206、sta_mgmt_auth.c 35019、sta_mgmt_cntl.c 143224、sta_mgmt_sync.c 71120。
- `mgmt/`：5 文件 be_phy.c 27223、mgmt_dev.c 3023、mgmt_entrytb.c 136045、mgmt_hw.c 893、rules.mk 180。
- `performance/`：2 文件 cmm_peak_adjust.c 18174、rules.mk 117。
- `security/`：15 文件 cmm_aes.c 32869、cmm_sec.c 66926、cmm_tkip.c 24829、cmm_wep.c 10305、cmm_wpa.c 248974、crypt_aes.c 76184、crypt_arc4.c 4405、crypt_biginteger.c 100652、crypt_bignum.c 16378、crypt_dh.c 7426、crypt_hmac.c 23486、crypt_md5.c 11337、crypt_sha2.c 31403、mlo_sec.c 5809、rules.mk 822＋2 目录 pmf、wpa3；`pmf/`：2 文件 pmf.c 81241、rules.mk 134；`wpa3/`：5 文件 bn_lib.c 139674、ecc.c 43692、owe.c 16101、rules.mk 262、sae.c 151108。

common 子树清单与计数互证：文件 64＋5＋6＋13＋5＋2＋22＝117，与 find 计数 117 一致（18 时点复核一致）。

#### 3.6.6 src/mt_wifi/doc/

当次证据：`ls -la …/src/mt_wifi/doc | cat -n`：条目 19 个，均为文件，无子目录（find 复核：19）。

```
ate_iwpriv_usage.txt    文件 14258 字节 mtime 6月 28 23:01
brftph_usage.txt        文件 2207 字节 mtime 6月 28 23:01
Doxyfile                文件 101723 字节 mtime 6月 28 23:01
FirmwareHistory.txt     文件 3548 字节 mtime 6月 28 23:01
header_translation.txt  文件 2471 字节 mtime 6月 28 23:01
History_sta_pci.txt     文件 11862 字节 mtime 6月 28 23:01
History_sta_usb.txt     文件 12670 字节 mtime 6月 28 23:01
History.txt             文件 15838 字节 mtime 6月 28 23:01
iwpriv_usage.txt        文件 14819 字节 mtime 6月 28 23:01
mainpage.dox            文件 105 字节 mtime 6月 28 23:01
mbss_phy.readme         文件 2027 字节 mtime 6月 28 23:01
README                  文件 2588 字节 mtime 6月 28 23:01
README_STA_pci          文件 13366 字节 mtime 6月 28 23:01
README_STA_usb          文件 13527 字节 mtime 6月 28 23:01
RT2860card.readme       文件 4393 字节 mtime 6月 28 23:01
RT_WIFI_Revision_History_2010_April.xls  文件 123904 字节 mtime 6月 28 23:01
sta_ate_iwpriv_usage.txt  文件 14253 字节 mtime 6月 28 23:01
VxWorks.README          文件 323 字节 mtime 6月 28 23:01
wps_iwpriv_usage.txt    文件 5769 字节 mtime 6月 28 23:01
```

#### 3.6.7 src/mt_wifi/dvt/

当次证据：`ls -la …/src/mt_wifi/dvt | cat -n`：条目 13 个＝文件 12＋目录 1。

本层 12 个文件（mtime 全部 6月 28 23:01）：apps_dvt.c 5326、framework_dvt.c 22916、lp_dvt.c 1521、mdvt.c 12924、mucop_dvt.c 10489、pre_cfg.c 136508、rules.mk 658、sdo_admctrl_dvt.c 22515、sdo_admctrl_dvt_setting.c 11475、txcmdsu_dvt.c 13876、verification_mode.c 43123、wrap_dvt.c 4529。

`dvt/include/`：8 文件 dvt_export.h 1082、framework_dvt.h 3462、lp_dvt.h 991、mucop_dvt.h 808、pre_cfg.h 11071、sdo_admctrl_dvt.h 4570、txcmdsu_dvt.h 5484、wrap_dvt.h 0（零字节空文件）。

dvt 子树清单与计数互证：文件 12＋8＝20，与 find 计数 20 一致（18 时点复核一致）。

#### 3.6.8 src/mt_wifi/feature/

当次证据：`ls -la …/src/mt_wifi/feature | cat -n`：条目 22 个，均为目录，无直接文件。22 个子目录按字母序：band_steering、cosr、ft、ftm、hs_r2、igmp、map、mbo、mbss_11v、mlr、mwds、oce、ps、red、rrm、t2lm、twt、txbf、vow、wapp、whc、wps（mtime 全部 6月 28 23:01）。各子目录内容（均一层，无更深目录）：

| 子目录 | 文件数 | 文件清单（字节数） |
|---|---|---|
| band_steering | 4 | ap_band_steering.c 63032、ccn67_bs.c 12030、dyn_steering_ld.c 820、rules.mk 195 |
| cosr | 2 | cosr_core.c 635、rules.mk 80 |
| ft | 6 | ap_ftkd.c 46285、ft.c 103337、ft_iocl.c 39557、ft_rc.c 23600、ft_tlv.c 4660、rules.mk 160 |
| ftm | 2 | ftm.c 103647、rules.mk 75 |
| hs_r2 | 4 | gas.c 46943、hotspot.c 35903、rules.mk 129、wnm.c 128165 |
| igmp | 2 | igmp_snoop.c 147805、rules.mk 85 |
| map | 2 | map.c 122205、rules.mk 75 |
| mbo | 2 | mbo.c 52988、rules.mk 75 |
| mbss_11v | 2 | mbss_11v.c 29246、rules.mk 87 |
| mlr | 2 | mlr.c 3470、rules.mk 75 |
| mwds | 2 | mwds.c 10588、rules.mk 79 |
| oce | 3 | oce.c 31457、oce_fils.c 29222、rules.mk 100 |
| ps | 3 | ps.c 6445、rules.mk 92、uapsd.c 39919 |
| red | 2 | red_ctrl.c 39022、rules.mk 80 |
| rrm | 4 | rrm.c 83328、rrm_sanity.c 10706、rrm_tlv.c 46351、rules.mk 126 |
| t2lm | 2 | rules.mk 79、t2lm.c 97393 |
| twt | 2 | rules.mk 80、twt_core.c 173609 |
| txbf | 7 | ap_mumimo.c 146736、bf.c 7896、cmm_mumimo.c 7576、cmm_txbf_cal_mt.c 20167、cmm_txbf_mt.c 117532、rules.mk 233、txbf_wrapper_embedded.c 9051 |
| vow | 2 | ap_vow.c 190578、rules.mk 78 |
| wapp | 2 | rules.mk 79、wapp.c 139895 |
| whc | 2 | event_notifier.c 20922、rules.mk 86 |
| wps | 5 | rules.mk 147、wsc.c 391394、wsc_tlv.c 161942、wsc_ufd.c 16288、wsc_v2.c 11127 |

feature 子树清单与计数互证：文件合计 64（逐目录和与 find 计数一致，18 时点复核一致），目录 22。

#### 3.6.9 src/mt_wifi/hif/

当次证据：`ls -la …/src/mt_wifi/hif | cat -n`：条目 4 个，均为文件，无子目录。

```
cmm_mac_pci.c   文件 1954 字节 mtime 6月 28 23:01
hif_pci.c       文件 6288 字节 mtime 6月 28 23:01
mt_io.c         文件 6976 字节 mtime 6月 28 23:01
rules.mk        文件 117 字节 mtime 6月 28 23:01
```

#### 3.6.10 src/mt_wifi/hw_ctrl/

当次证据：`ls -la …/src/mt_wifi/hw_ctrl | cat -n`：条目 28 个＝文件 26＋目录 3。

**与原登记的差异标注**：原登记此处称"文件 25"，但其逐项列举实有 26 项，且本册 18 时点 find -maxdepth 1 实测第一层文件数为 26——以实测为准，本节按 26 登记；同时原登记称 txpwr 第一层"8 文件"而列举仅 7 项，实测为 7（见下）。两处一多一少相互抵消，故子树总数 59 的登记与本册实测均成立。

本层 26 个文件（名称＋字节数，mtime 除注明外全部 6月 28 23:01）：cmm_asic.c 116961、cmm_asic_mt_fmac.c 35544、cmm_asic_mt_fw.c 65702、cmm_chip.c 20645、cmm_chip_mt.c 19389、coex.c 869、ee_efuse.c 37117（mtime 7月 2 22:38）、ee_flash.c 19016、ee_i2cprom.c 4031、ee_prom.c 5300、eeprom.c 61897、greenap.c 22427、hdev_ctrl.c 57333、hw_ctrl_basic.c 22442、hw_ctrl.c 74237、hw_ctrl_cmd.c 42291、hw_ctrl_ops_v1.c 7277、hw_ctrl_ops_v2.c 9622、hwifi_main.c 72299、hw_init.c 4130、physical_device.c 40389、physical_device_thread.c 15099、physical_device_workq.c 12466、pp_cmd.c 22276、rules.mk 842、sr_cmd.c 414794。

本层 3 个目录及其内部：

- `hdev/`：4 文件 hdev_basic.c 2832、radio_ctrl.c 4451、rules.mk 171、wmm_ctrl.c 2821。
- `phy/`：3 文件 mt_phy.c 1784、phy.c 4409、rules.mk 483＋3 目录 phystate、rate_ctrl、txpwr。`phystate/`：1 文件 phystate.c 37381。`rate_ctrl/`：4 文件 ra_cfg.c 55056、ra_ctrl_mt.c 28248、ra_ctrl_mt_drv.c 30010、ra_wrapper_embedded.c 41676。`txpwr/`：7 文件（本册实测订正，原登记误作 8；dat2h 20912 与 data2h 18704 为可执行文件，另有 dat2h.c 8330、data2h.c 10919、Makefile 88、single_sku.c 33272、txpwr.c 8414）＋1 目录 sku_tables；`sku_tables/`：12 文件 Backoff_01.dat 180647、Backoff_02.dat 181827、Backoff_03.dat 181456、Backoff_04.dat 180405、Backoff_21.dat 184188、Backoff_default.dat 184304、Sku_01.dat 163938、Sku_02.dat 162286、Sku_03.dat 163939、Sku_04.dat 156520、Sku_21.dat 163939、Sku_default.dat 157511。
- `ser_mngr/`：2 文件 rules.mk 101、ser_mngr.c 22993。

hw_ctrl 子树清单与计数互证：文件＝第一层 26＋hdev 4＋phy 第一层 3＋phystate 1＋rate_ctrl 4＋txpwr 第一层 7＋sku_tables 12＋ser_mngr 2＝59，与 find 计数 59 一致（18 时点复核一致）；目录 7，即 hdev、phy、phystate、rate_ctrl、txpwr、sku_tables、ser_mngr。

#### 3.6.11 src/mt_wifi/include/

当次证据：`ls -la …/src/mt_wifi/include | cat -n`：条目 115 个＝文件 102（find 复核第一层）＋目录 13。本目录是全树最大目录（45 目／431 文，18 时点 find 实测），总图标记【巨】。

本层 13 个目录：ap、chip、common、dvt、feature、hif、hw_ctrl、mcu、os、protocol、sniffer、sta、wlanif（mtime 全部 6月 28 23:01）。本层 102 个文件均为 .h 头文件（名称＋字节数）：a4_conn.h 3885、action.h 3010、afc.h 13719、bcn.h 6778、bcolor_ctrl.h 1594、bf.h 1470、bgnd_scan_cmm.h 6763、bgnd_scan.h 4177、bss_color.h 4196、bss_mngr.h 42034、capi.h 9363、chlist.h 6350、client_wds_cmm.h 1593、client_wds.h 1407、cmm_cmd.h 5479、cmm_rvr_dbg.h 2635、cmm_tcprack.h 8068、dabs_qos.h 5458、dbg_ctrl.h 4316、dyn_steering_ld.h 3764、eeprom.h 100276、efuse.h 3707、eht.h 14684、event_notifier.h 7911、firmware.h 49773、fp_qm.h 1261、frame_hdr.h 2598、frq_cal.h 2666、gas.h 7274、hdev_ctrl.h 12907、he_cfg.h 26735、he.h 8990、hotspot.h 6660、ht.h 3823、hw_ctrl_basic.h 462、hw_ctrl.h 30673、icap.h 9490、ipv6.h 5332、kvr_def.h 2111、l1profile.h 639、log_time.h 1082、map.h 14493、mat.h 7085、mbo.h 10073、mdvt.h 1087、meminfo_list.h 17944、misc_app.h 2691、mld_link_mgr.h 6130、mlme.h 67629、mlme_sys.h 35、mt_io.h 3493、mt_profile.h 4990、mt_rdm.h 33843、multi_hif.h 1529、mwds.h 2276、nfc.h 1017、oce.h 8854、oid.h 77514、oid_struct.h 4690、peak_adjust.h 1654、pp_cmd.h 3973、qm.h 9577、qos.h 10396、radar.h 8785、routing_tab.h 4034、rrm_cmm.h 4535、rrm.h 14693、rt_cal.h 2160、rt_config.h 9306、rt_led.h 10492、rtmp_chip.h 6129、rtmp_cmd.h 28762、rtmp_comm.h 14449、rtmp_def.h 91360、rtmp_dmacb.h 1170、rtmp_dot11.h 2924、rtmp.h 398379、rtmp_iface.h 1467、rtmp_os.h 3609、rtmp_timer.h 11045、rtmp_type.h 4732、rt_os_net.h 26916、rt_os_util.h 23675、safe_chn.h 6700、scs.h 5122、spectrum_def.h 6215、spectrum.h 6750、sr_cmd.h 65776、tm.h 1688、tmr.h 1849、token.h 6048、tr_ba.h 5260、tr.h 15235、tx_power.h 1890、txs.h 3413、uapsd.h 18873、vendor.h 5742、vht.h 4709、vrut_ubm.h 1371、wfa_p2p.h 5083、wifi_sys_notify.h 857、wnm.h 15270。

各子目录内容：

- `ap/`：13 文件 ap_apcli.h 8413、ap_autoChSel_cmm.h 7297、ap_autoChSel.h 6416、ap_cfg.h 15214、ap_ch_prio.h 2234、ap.h 17449、ap_ids.h 1732、ap_mbss.h 2052、ap_mumimo.h 19742、ap_muru.h 38475、ap_repeater.h 5337、ap_vow.h 22448、ap_wds.h 5085。
- `chip/`：14 文件 bellwether.h 12745、bellwether_ser.h 1307、chip_id.h 1237、common_cr.h 73157、common.h 16410、mac.h 5325、mt7990_cr.h 77730、mt7990.h 12195、mt7990_ser.h 1999、mt7992_cr.h 77794、mt7992.h 12930、mt7992_ser.h 1998、mt7993.h 11275、mt7993_ser.h 1998＋3 目录 mac_mt、mt7990_coda、mt7992_coda。`mac_mt/`：4 文件 mt_mac_ctrl.h 2659、mt_mac.h 10274、mt_mac_pci.h 2483、top.h 2232＋3 目录 bmac（1 文件 mt_bmac.h 5631）、dmac（27 文件 client.h 1120、dma_sch.h 7205、hw_amsdu.h 2799、mt_dmac.h 48734、pse.h 10481、wf_agg.h 13263、wf_aon.h 1042、wf_arb.h 5933、wf_cfg.h 2599、wf_cfgoff.h 1063、wf_dma.h 5297、wf_etbf.h 1087、wf_int_wakeup_top.h 2833、wf_lpon_top.h 8043、wf_mib.h 4805、wf_mu.h 3560、wf_pf.h 1041、wf_phy.h 7765、wf_ple.h 10008、wf_pp.h 1673、wf_rmac.h 10178、wf_sec.h 1085、wf_tmac.h 11536、wf_trb.h 1449、wf_wtbl.h 13493、wf_wtbloff.h 2049、wf_wtblon.h 2171）、fmac（4 文件 fmac_rxd.h 15178、fmac_txd.h 12636、mt_fmac.h 11388、wf_rmac.h 10178）。`mt7990_coda/`：35 文件（寄存器头，最大者 bn0_wf_arb_top.h 347167、wf_wfdma_host_dma0_pcie1.h 379004 等）。`mt7992_coda/`：38 文件（同型寄存器头，最大者 wf_wfdma_host_dma0_pcie1.h 444319 等）。
- `common/`：7 文件 config_export.h 15243、config_internal.h 1441、debug.h 18918、link_list.h 3557、module.h 1843、mt_os_util.h 3179、wifi_sys_info.h 8884＋4 目录 fsm（4 文件 fsm_assoc.h 2458、fsm_auth.h 2830、fsm_cntl.h 4186、fsm_sync.h 5810）、iface（4 文件 iface_util.h 1506、mtk_hif.h 2713、rtmp_inf_pcirbs.h 97、rtmp_pci.h 2666）、mgmt（3 文件 be_export.h 10732、be_internal.h 3219、mgmt_entrytb.h 31136）、security（21 文件 bn.h 25219、crypt_aes.h 5181、crypt_arc4.h 1797、crypt_biginteger.h 9451、crypt_bignum.h 4751、crypt_dh.h 2320、crypt_hmac.h 2959、crypt_md5.h 2113、crypt_sha2.h 5035、dot11i_wpa.h 9146、dot11w_pmf.h 3494、ecc.h 4978、owe_cmm.h 2192、pmf_cmm.h 3802、pmf.h 4168、sae_cmm.h 32372、sae.h 10057、sec_cmm.h 27954、sec.h 9424、wpa_cmm.h 7217、wpa.h 17599）。
- `dvt/`：无直接文件，1 目录 verification；`verification/`：1 文件 veri_ctl.h 4549。
- `feature/`：无直接文件，13 目录 band_steering（4 文件）、cosr（1）、ft（2）、ftm（3）、igmp（1）、mbss_11v（1）、mlr（1）、red（1）、t2lm（1）、twt（3）、txbf（2）、wapp（2）、wps（2），合计 24 文件（find 复核一致）。
- `hif/`：3 文件 hif_base.h 596、hif.h 3553、mt_hif_pci.h 16926。
- `hw_ctrl/`：18 文件 cmm_asic.h 38729、cmm_asic_mt_fmac.h 3137、cmm_asic_mt_fw.h 5602、cmm_asic_mt.h 14418、cmm_chip.h 61056、cmm_fw_uni_cmd.h 282581、cmm_fw_uni_event.h 119856、epcs_cmm.h 1976、greenap.h 2335、hw_init.h 1721、physical_device_api.h 23980、physical_device.h 2444、physical_device_thread.h 1722、physical_device_workq.h 1583、rro_cmm.h 939、ser_cmm.h 1075、ser_mngr.h 5528、wlan_tr.h 11333＋6 目录 eeprom（12 文件 mt7990_e2p_ePAeLNA.h 46684、mt7990_e2p_ePAiLNA.h 46684、mt7990_e2p.h 46676、mt7990_e2p_iPAeLNA.h 46684、mt7990_e2p_iPAiLNA.h 46684、mt7992_e2p_ePAeLNA.h 46684、mt7992_e2p_ePAiLNA.h 46684、mt7992_e2p_iPAeLNA.h 46684、mt7992_e2p_iPAiLNA.h 46684、mt_dmac_e2p_def.h 2458、mt_e2p_def.h 15600、mt_tx_pwr.h 7934）、hdev（2 文件 hdev_basic.h 4572、hdev.h 1655）、mcu_hdr（23 文件，固件头文件的 .h 形态，含 WIFI_RAM_CODE_MT7990_1_1_.h 15901044、WIFI_RAM_CODE_MT7992_1_1_.h 10368843 等超大文件）、phy（4 文件 mt_bbp.h 876、phy.h 8478、rlm_cal_cache.h 12223、wf_phy_back.h 4920＋1 目录 txpwr：5 文件 PowerLimit.h 6842533、PowerLimit_mt7915.h 7193504、PowerLimit_sku.h 7194728、single_sku.h 10595、txpwr.h 13871）、phystate（1 文件 phystate.h 6801）、rate_ctrl（1 文件 ra_ctrl.h 43675）。
- `mcu/`：8 文件 andes_core.h 6124、andes_mt.h 13837、btcoex.h 7167、fwdl.h 6076、mcu.h 2141、mt_cmd.h 309456、mt_fdb.h 8383、wifi_md_coex.h 1851。
- `os/`：21 文件 bb_soc.h 1463、diag.h 3913、hwifi_mac.h 22344、hwifi_main.h 2483、mt7626End.h 533、mt_linux.h 7213、none_cmm.h 9038、none_ctype.h 1805、none_type.h 8677、none_wfpkt.h 5310、os_vxTimer.h 603、pkt_meta.h 15506、rt_drv.h 18179、rt_linux_cmm.h 8417、rt_linux.h 44747、rt_linux_txrx_hook.h 1616、rt_none.h 41798、rt_os.h 6276、rt_vxworks_type.h 1203、trace.h 39794、wbsys_res.h 1840＋1 目录 cfg80211（4 文件 cfg80211_cmm.h 1291、cfg80211extr.h 17223、cfg80211.h 6259、cfg80211_vndr.h 4488）。
- `protocol/`：13 文件 config_eht.h 6327、dot11ac_vht.h 12528、dot11ai_fd.h 2331、dot11ax_he.h 21730、dot11_base.h 8887、dot11be_eht.h 44751、dot11_eid.h 5041、dot11k_rrm.h 11235、dot11n_ht.h 16068、dot11_phy_api.h 1342、dot11r_ft.h 8590、dot11u_interworking.h 2978、protection.h 2117。
- `sniffer/`：2 文件 radiotap.h 20804、sniffer.h 8739。
- `sta/`：2 文件 sta_cfg.h 2136、sta.h 9586。
- `wlanif/`：10 文件 wireless.h 43261、wlan_8023.h 2610、wlan_common.h 7233、wlan_debug.h 4071、wlan_event.h 2179、wlan_exdep.h 2559、wlan_headers.h 763、wlan_if.h 1036、wlan_ioctl.h 8938、wlan_opts.h 3874。

include 子树清单与计数互证：以 find 计数为准——文件 431、目录 45（均不含 include 自身；18 时点复核一致）。分块 find 复核值：chip 123、common 39、feature 24、hw_ctrl 66；其余子目录按清单加总与总数相符。

#### 3.6.12 src/mt_wifi/license/

当次证据：`ls -la …/src/mt_wifi/license | cat -n`：条目 2 个，均为文件。

```
MTK_LICENSE   文件 2237 字节 mtime 6月 28 23:01
NOTICE        文件 6118 字节 mtime 6月 28 23:01
```

#### 3.6.13 src/mt_wifi/mk/

当次证据：`ls -la …/src/mt_wifi/mk | cat -n`：条目 6 个＝文件 4＋目录 2。

```
config/           目录 mtime 8月 5 01:00
Makefile          文件 3230 字节 mtime 6月 28 23:01
Makefile.lib      文件 3572 字节 mtime 6月 28 23:01
obj/              目录 mtime 6月 28 23:01
Pack_Release.sh   文件 2739 字节 mtime 6月 28 23:01（可执行）
Release.sh        文件 5888 字节 mtime 6月 28 23:01（可执行）
```

`mk/config/`：6 文件 config_ap.mk 11113、config_chipset.mk 9985（mtime 8月 5 01:00，双树差异文件之一）、config_common.mk 4625、config.mk 14274、config_platform.mk 13753、config_sta.mk 3114（其余 mtime 全部 6月 28 23:01）。

`mk/obj/`：12 文件 ap.mk 31、ate.mk 840、chip.mk 553、common.mk 391、dvt.mk 32、feature.mk 939、hif.mk 32、hw_ctrl.mk 162、os.mk 177、profiles.mk 37、protocol.mk 201、sta.mk 32（mtime 全部 6月 28 23:01）。

mk 子树清单与计数互证：文件 4＋6＋12＝22，与 find 计数 22 一致（18 时点复核一致）。

#### 3.6.14 src/mt_wifi/os/

当次证据：`ls -la …/src/mt_wifi/os | cat -n`：条目 1 个，为目录 linux（mtime 6月 28 23:01）。

`os/linux/`：`ls -la` 条目 30 个＝文件 28（find 复核第一层：28）＋目录 2（cfg80211、plug_in）。28 个文件：android_priv_cmd.c 2714、ap_ioctl.c 33646、config.mk 0（零字节空文件）、diag.c 53673、inf_ppa.c 1562、Makefile.6 1581、Makefile.clean 680、Makefile.mt_wifi_ap 6329、Makefile.mt_wifi_cmn 55、mt_data.c 39358、mt_fwdump.c 4451、mt_linux.c 10296、multi_main_dev.c 2263、pci_main_dev.c 18352、rbus_prop_dev.c 1012、rt_linux.c 102848、rt_main_dev.c 28332、rt_pci_rbus.c 4026、rt_proc.c 17875、rt_profile.c 24799、rt_rbus_pci_drv.c 3217、rt_rbus_pci_util.c 10893、rt_txrx_hook.c 1386、rules.mk 697、sta_ioctl.c 91620、tm.c 5320、trace.c 7918、wbsys_main_dev.c 737（mtime 全部 6月 28 23:01）。

`cfg80211/`：12 文件 cfg80211_ap.c 116250、cfg80211_apcli.c 25196、cfg80211.c 533511、cfg80211drv.c 118588、cfg80211_inf.c 22785、cfg80211_rx.c 37124、cfg80211_scan.c 12751、cfg80211_tx.c 48732、cfg80211_util.c 62045、cfg80211_vndr_ap.c 9551、cfg80211_vndr_ftm.c 37615、rules.mk 482。

`plug_in/`：1 文件 Makefile 519＋2 目录 warp_proxy、whnat。`warp_proxy/`：3 文件 Makefile 697、warp_proxy.c 17490、warp_proxy.h 2258＋1 目录 chips（10 文件 warp_wifi_mt7615.c 3720、warp_wifi_mt7615.h 2382、warp_wifi_mt7915.c 4258、warp_wifi_mt7915.h 4257、warp_wifi_mt7916.c 3979、warp_wifi_mt7916.h 4367、warp_wifi_mt7981.c 5152、warp_wifi_mt7981.h 1076、warp_wifi_mt7986.c 5191、warp_wifi_mt7986.h 1076）。`whnat/`：24 文件 Makefile 479、wdma.c 7823、wdma.h 7663、wed.c 28178、wed_def.h 25780、wed.h 6014、woe_basic.c 3011、woe_basic.h 4467、woe_client_jedi.c 772、woe_client_jedi.h 1552、woe.h 2541、woe_hif.c 3876、woe_hif.h 2770、woe_hw.c 42347、woe_hw.h 3281、woe_main.c 25104、woe_mt7615.h 3481、woe_mt7915.h 4977、woe_mt7916.h 4833、woe_mt7981.h 4809、woe_mt7986.h 4809、woe_proc.c 19665、woe_ser.c 9717、woe_wifi.h 2332。

os 子树清单与计数互证：文件 28＋12＋1＋3＋10＋24＝78，与 find 计数 78 一致（18 时点复核一致）；目录 6（find 复核：linux、cfg80211、plug_in、warp_proxy、chips、whnat）。

#### 3.6.15 src/mt_wifi/profiles/

当次证据：`ls -la …/src/mt_wifi/profiles | cat -n`：条目 7 个＝文件 5＋目录 2。

本层 5 个文件（mtime 全部 6月 28 23:01）：ap_profile.c 77051、cmm_profile.c 296362、rules.mk 189、sec_profile.c 81073、sta_profile.c 9810。

- `mt7990/`：24 文件 map_mt7990.dbdc.b0.dat 6494、map_mt7990.dbdc.b1.dat 6518、mt7990.11.dat 6179、mt7990.12.dat 6224、mt7990.13.dat 6240、mt7990.1.dat 272、mt7990.2.dat 250、mt7990.b1.5g.dat 6409、mt7990.b2.5g.dat 6425、mt7990.ccn34.1.dat 276、mt7990.ccn34.b0.dat 6371、mt7990.ccn34.b1.dat 6375、mt7990.ccn34.b2.dat 6517、mt7990.dbdc.b0.dat 2546、mt7990.dbdc.b1.dat 2542、mt7990-sku-bf.dat 1015、mt7990-sku.dat 8301、mt7990.slt.b0.dat 5949、mt7990.slt.b1.dat 5948、wifi_cert.1.dat 6442、wifi_cert.2.dat 6485、wifi_cert_eht.1.dat 6877、wifi_cert_eht.2.dat 6788、wifi_cert_eht.3.dat 6788。
- `mt7992/`：29 文件 map_mt7992.dbdc.b0.dat 6304、map_mt7992.dbdc.b1.dat 6328、mt7992.1_1.dat 202、mt7992.11.dat 5976、mt7992.1_2.dat 202、mt7992.12.dat 6021、mt7992.1_3.dat 202、mt7992.1.dat 196、mt7992.2.dat 188、mt7992.5040.b0.dat 6803、mt7992.5040.b1.dat 6726、mt7992.6000.1.dat 206、mt7992.6000.b0.dat 6793、mt7992.6000.b1.dat 6695、mt7992.6500.1.dat 206、mt7992.6500.b0.dat 6737、mt7992.6500.b1.dat 6645、mt7992.b0.2g.dat 6788、mt7992.b0.5g.dat 6714、mt7992.b1.5g.dat 6699、mt7992.b1.6g.dat 6799、mt7992.dbdc.b0.dat 2546、mt7992.dbdc.b1.dat 2542、mt7992-sku-bf.dat 944、mt7992-sku.dat 8237、mt7992.slt.b0.dat 5759、mt7992.slt.b1.dat 5758、wifi_cert.1.dat 6252、wifi_cert.2.dat 6295。

profiles 子树清单与计数互证：文件 5＋24＋29＝58，与 find 计数 58 一致（18 时点复核一致）。

#### 3.6.16 src/mt_wifi/protocol/

当次证据：`ls -la …/src/mt_wifi/protocol | cat -n`：条目 9 个＝文件 5＋目录 4。

本层 5 个文件（mtime 全部 6月 28 23:01）：be_basic.c 6647、config_basic.c 8639、mgmt_phy.c 7521、protection.c 1682、rules.mk 184。

四个协议代际目录：`ac/`（4 文件 be_vht.c 3797、config_vht.c 4878、mgmt_vht.c 62902、rules.mk 163）、`ax/`（7 文件 bcolor_ctrl.c 4763、be_he.c 10174、bss_color.c 35413、bss_ops.c 56708、config_he.c 24106、mgmt_he.c 85711、rules.mk 269）、`be/`（4 文件 be_eht.c 2615、config_eht.c 23720、mgmt_eht.c 90748、rules.mk 167）、`leagcy/`（目录名原文如此，拼写即 leagcy；4 文件 be_ht.c 17623、config_ht.c 12855、mgmt_ht.c 49329、rules.mk 180）。

protocol 子树清单与计数互证：文件 5＋4＋7＋4＋4＝24，与 find 计数 24 一致（18 时点复核一致）。

#### 3.6.17 src/mt_wifi/sta/

当次证据：`ls -la …/src/mt_wifi/sta | cat -n`：条目 10 个，均为文件，无子目录（find 复核：10）。

```
auth_rsp.c    文件 4076 字节 mtime 6月 28 23:01
ft_action.c   文件 15710 字节 mtime 6月 28 23:01
ft_auth.c     文件 14049 字节 mtime 6月 28 23:01
rules.mk      文件 179 字节 mtime 6月 28 23:01
sanity.c      文件 18760 字节 mtime 6月 28 23:01
sta.c         文件 130788 字节 mtime 6月 28 23:01
sta_cfg.c     文件 295087 字节 mtime 6月 28 23:01
sta_data.c    文件 75122 字节 mtime 6月 28 23:01
sta_sec.c     文件 13197 字节 mtime 6月 28 23:01
wpa.c         文件 10481 字节 mtime 6月 28 23:01
```

#### 3.6.18 src/mt_wifi/tools/

当次证据：`ls -la …/src/mt_wifi/tools | cat -n`：条目 5 个＝文件 4＋目录 1。

```
bin2h               文件 62208 字节 mtime 6月 28 23:01（可执行，编译产物形态）
bin2h.c             文件 43649 字节 mtime 6月 28 23:01
build-wifi-ut.sh    文件 4750 字节 mtime 6月 28 23:01（可执行）
fw_parser/          目录 mtime 6月 28 23:01 → 清单见下
Makefile            文件 54 字节 mtime 6月 28 23:01
```

`fw_parser/`：1 文件 get_consys_log.sh 1136 字节。

tools 子树清单与计数互证：文件 4＋1＝5，与 find 计数 5 一致（18 时点复核一致）。

#### 3.6.19 src/mt_wifi/wlanif/

当次证据：`ls -la …/src/mt_wifi/wlanif | cat -n`：条目 2 个，均为文件，无子目录。

```
wlan_event.c    文件 4682 字节 mtime 6月 28 23:01
wlan_ioctl.c    文件 48238 字节 mtime 6月 28 23:01
```

mt_wifi 块汇总互证：一级子目录 18；文件合计（find 分块复核值）ap 19＋ate 27＋chip 23＋common 117＋doc 19＋dvt 20＋feature 64＋hif 4＋hw_ctrl 59＋include 431＋license 2＋mk 22＋os 78＋profiles 58＋protocol 24＋sta 10＋tools 5＋wlanif 2＝984，与块 find 计数 984 一致（18 时点全块复核一致）；子目录合计 135（ate 14＋chip 4＋common 9＋dvt 1＋feature 22＋hw_ctrl 7＋include 45＋mk 2＋os 6＋profiles 2＋protocol 4＋tools 1＋一级 18），与块 find 目录计数（136 含自身减自身）135 一致。

### 3.7 src/mt_wifi_ap/

> **本块定位卡**　完整路径 `mt_wifi7/src/mt_wifi_ap/`；总图位置：src 骨架总图第三个一级分支（mt_wifi_ap 行）。块规模：1 目录（仅块自身）／1 文件，18 时点 find 实测。双树关系：本块的唯一文件 Makefile 是双树差异文件之一（对侧见 4.7 节）。

当次证据：`ls -la …/src/mt_wifi_ap | cat -n`：条目 1 个，为文件，无子目录、无隐藏条目。

```
Makefile   文件 7130 字节 mtime 7月 1 15:16
```

注：此 Makefile 是双树差异文件之一（第 5 章）。

### 3.8 src/warp_driver/

> **本块定位卡**　完整路径 `mt_wifi7/src/warp_driver/`；总图位置：src 骨架总图第四个一级分支（warp_driver 行）。块规模：15 目录（含块自身）／113 文件，18 时点 find 实测。块内结构：全部内容在其下唯一子目录 warp/ 中——第一层五目录 bin、mcu、regs、tools、warp_platform，其中 regs 下再有 coda（含 reg_v2、reg_v2_3 二级）与 reg_v1 至 reg_v3_2 六个版本档。双树关系：与 mt_hwifi 对应块存在 12 个内容差异文件（第一层 Makefile、warp_proc.c、warp_ser.c，mcu 七个 warp_*.c，regs/reg_v2 的 warp_hw_v2.c 与 warp_mt7986.c，见第 5 章）。特征：warp 驱动三副本之一的组成部分【副】；bin 目录含隐藏占位文件 .dummy【隐】；regs/reg_v3_2 含巨型寄存器头【巨】。

块规模（find 当次实测）：子目录 14 个（不含块自身）、文件 113 个。本块是 warp 驱动的内嵌副本之一（三副本关系见反查索引同名跨块关系表与 v1 第 4.4 节）。以下逐层登记。

`warp_driver/` 本层：条目 1 个，为目录 warp（mtime 6月 28 23:01）→ 全部内容在其下。

`warp_driver/warp/`：当次证据 `ls -la …/src/warp_driver/warp | cat -n`：条目 37 个＝文件 32（find 复核第一层：32）＋目录 5（bin、mcu、regs、tools、warp_platform）。

本层 32 个文件（名称＋字节数）：Makefile 4183（mtime 8月 5 00:31）、warp.h 4917、warp_bm.h 3393、warp_bus.c 3522、warp_bus.h 2177、warp_cfg.h 4736、warp_dbg.c 3334、warp_dbg.h 845、warp_hw.h 10234、warp_info.h 1102、warp_link_list.h 3424、warp_main.c 40390、warp_meminfo_list.h 10138、warp_muldf.c 898、warp_muldf.h 2401、warp_platform.h 1109、warp_proc.c 50115（mtime 8月 5 00:31）、warp_rx_bm.c 31287、warp_rx_page_bm.c 7546、warp_rx_tkid.c 2963、warp_rx_tkid.h 800、warp_ser.c 10969（mtime 8月 5 00:31）、warp_tx_bm.c 26484、warp_tx_bm_v2.c 6387、warp_utility.c 6487、warp_utility.h 6187、warp_wifi.c 2651、warp_wifi.h 6185、wdma.c 12236、wdma.h 2983、wed.c 52208（mtime 7月 1 17:26）、wed.h 10870（其余未注明者 mtime 全部 6月 28 23:01）。注：本层 Makefile、warp_proc.c、warp_ser.c 是双树差异文件。

各子目录：

- `bin/`：4 条目＝3 文件＋1 隐藏文件——7988_WOCPU0_RAM_CODE_release.bin 108952、7988_WOCPU1_RAM_CODE_release.bin 109144、7988_WOCPU2_RAM_CODE_release.bin 109144、`.dummy` 0 字节隐藏占位（mtime 全部 6月 28 23:01）。
- `mcu/`：16 文件 warp_ccif.c 4357（mtime 8月 5 00:51）、warp_ccif.h 969、warp_cmd.c 2544（mtime 8月 5 00:51）、warp_cmd.h 2705、warp_evt.c 7600（mtime 8月 5 00:51）、warp_evt.h 1486、warp_fwdl.c 15517（mtime 8月 5 00:51）、warp_fwdl.h 2481、warp_msg.c 20033（mtime 8月 5 00:51）、warp_msg.h 3176、warp_wo.c 22155（mtime 8月 5 00:51）、warp_wo.h 2448、warp_woctrl.c 13513 可执行（mtime 8月 5 00:51）、warp_woctrl.h 1021、warp_woif.c 884、warp_woif.h 6643（其余 mtime 全部 6月 28 23:01）。注：本目录中 warp_ccif.c、warp_cmd.c、warp_evt.c、warp_fwdl.c、warp_msg.c、warp_wo.c、warp_woctrl.c 七个 .c 文件是双树差异文件。
- `regs/`：6 目录 coda、reg_v1、reg_v2、reg_v3、reg_v3_1、reg_v3_2（mtime 除 reg_v2 为 8月 5 00:52 外全部 6月 28 23:01）。内部：
  - `coda/`：3 文件 wdma_hw.h 12230、wed_hw.h 92549、wox_ap2wo_mcu_ccif4.h 20010＋2 目录 reg_v2（2 文件 wox_mcu_cfg_hs.h 9640、wox_mcu_cfg_ls.h 56664）、reg_v2_3（2 文件 wox_mcu_cfg_hs.h 8056、wox_mcu_cfg_ls.h 58264）。
  - `reg_v1/`：6 文件 warp_hw_mtk.c 2705、warp_hw_mtk.h 870、warp_hw_v1.c 52754、warp_mt7622.c 2192、wdma_hw.h 5184、wed_hw.h 25692。
  - `reg_v2/`：6 文件 warp_hw_ccif.c 4412、warp_hw_v2.c 134463（mtime 8月 5 00:52）、warp_mt6890.c 10250、warp_mt6990.c 14253、warp_mt7981.c 11016、warp_mt7986.c 12206（mtime 8月 5 00:52）。注：warp_hw_v2.c 与 warp_mt7986.c 是双树差异文件——两树该二文件字节数相同但内容不同（以 diff 输出为准，见第 5 章），说明字节数不能代替内容比对。
  - `reg_v3/`：13 文件 coda.sh 3991 可执行、pao_hw.c 20736、pao_hw.h 381688、txbm_hw.c 10955、txbm_hw_v2.c 3495、warp_hw.c 190470、warp_hw_ccif.c 4452、warp_mt7988.c 10730、wdma_hw.h 112028、wed_hw.h 366505、wox_ap2wo_mcu_ccif4.h 23350、wox_mcu_cfg_hs.h 9401、wox_mcu_cfg_ls.h 73064。
  - `reg_v3_1/`：8 文件 coda.sh 2171 可执行、pao_hw.c 4873、pao_hw.h 50074、txbm_hw_v2.c 3359、warp_hw.c 139934、warp_mt7987.c 4518、wdma_hw.h 236562、wed_hw.h 791224。
  - `reg_v3_2/`：17 文件（find 复核：17）coda.sh 6606 可执行、pao_hw.c 6415、pao_hw.h 59062、pcie_mac.h 2214873、txbm_hw_v2.c 3502、warp_hw.c 127163、warp_hw_ccif.c 4375、warp_mt6988.c 13354、wdma_hw.h 269823、wdma_netsys3.c 24863、wdma_netsys6.c 11754、wdma_netsys.h 1578、wed_hw.h 1078856、wox_ap2wo_mcu_ccif4.h 18974、wox_mcu_cfg_hs.h 1859、wox_mcu_cfg_ls.h 47627、wox_mcu_cfg_on.h 17264。
- `tools/`：2 文件 bin2h 21296 可执行、bin2h.c 8028。
- `warp_platform/`：2 文件 warp_mtk.c 5818、warp_mtk.h 1495。

warp_driver 块清单与计数互证：文件＝warp 第一层 32＋bin 4（含隐藏 .dummy）＋mcu 16＋regs 57（coda 3、coda/reg_v2 2、coda/reg_v2_3 2、reg_v1 6、reg_v2 6、reg_v3 13、reg_v3_1 8、reg_v3_2 17）＋tools 2＋warp_platform 2＝113，与块 find 计数 113 一致；子目录 14（warp 一层、其下 bin、mcu、regs、tools、warp_platform 五个一级加 regs 内六个、coda 内两个），与块 find 目录计数（15 含自身减自身）14 一致。

### 3.9 src/wlan_hwifi/

> **本块定位卡**　完整路径 `mt_wifi7/src/wlan_hwifi/`；总图位置：src 骨架总图第五个一级分支（wlan_hwifi 行）。块规模：17 目录（含块自身）／159 文件，18 时点 find 实测。块内结构：八个一级子目录 bus（总线与 DMA）、chips（芯片 hal 与寄存器头，含 mt7990、mt7992 两子目录）、doc、firmware（MT7915 固件）、interface、mcu、scripts（含 hwifi.package）、tools（含 colgin 打包模板与 mt7915_coda、mt7990_coda、mt7992_coda 寄存器头集）。双树关系：与 mt_hwifi 对应块 diff 零差异、内容完全相同（对称清单见 4.9 节）。特征：块根第一层含隐藏文件 .checkpatch.conf【隐】；firmware 目录含超 100 万字节固件【巨】；bus/mcu/interface/firmware/scripts 大面积带可执行位。

块规模（find 当次实测）：子目录 16 个（不含块自身）、文件 159 个。

`wlan_hwifi/` 本层：当次证据 `ls -la …/src/wlan_hwifi | cat -n`：条目 39 个＝文件 31（find 复核第一层，含 1 个隐藏文件）＋目录 8（bus、chips、doc、firmware、interface、mcu、scripts、tools）。

本层 31 个文件（名称＋字节数）：`.checkpatch.conf` 104（隐藏文件）、bus.c 21641、bus.h 26412、chips.c 8285、chips.h 10731、config.h 2345 可执行、config.mk 883、core.h 15047、debug.c 4072、debugfs.c 11099、debugfs.h 1752、debug.h 2711、hw_ops.h 4944 可执行、hwres_mgmt.c 18384、hwres_mgmt.h 6536、mac_if.c 5023 可执行、mac_if.h 8332、mac_ops.c 10120、mac_ops_connac.c 7601、mac_ops.h 13367、main.c 7805、main.h 2855、Makefile 4668、Makefile.6 409、readme.txt 177、tk_mgmt.c 29535、tk_mgmt.h 9071、utility.c 5703 可执行、utility.h 4297、wsys.c 31627、wsys.h 6951（mtime 全部 6月 28 23:01）。

各子目录：

- `bus/`：10 文件 en_npu.c 27229、en_npu.h 1553、mtk_pci.c 7935、mtk_pci_dma.c 67731、mtk_pci_dma.h 18816、mtk_pci.h 1833 可执行、mtk_rro.c 48806、mtk_rro.h 8442、mtk_wed.c 37165、mtk_wed.h 3706。
- `chips/`：12 文件 bmac.c 34987、bmac_connac.c 54221、bmac.h 13941、fmac.c 16454、fmac_connac.c 7064、fmac.h 12128 可执行、mac.h 4444、tx_free_done_event_besra.h 22999、wf_ds_agg_txs.h 2060、wf_ds_txs_mpdu.h 11241、wf_rx_descriptor_besra.h 103180、wf_tx_descriptor_besra.h 128872＋2 目录 mt7990（12 文件 conn_host_csr_top.h 99657、hal_common.h 175、mt7990.c 42425、mt7990.h 3658、mt7990_option_table.h 9216、mt7990_wfdma_wa.h 22319、mt7991.c 19950、wf_rro_top.h 340742、wf_wfdma_ext_wrap_csr.h 128340、wf_wfdma_host_dma0.h 571419、wf_wfdma_host_dma0_pcie1.h 591923、wf_wfdma_mcu_dma0.h 474283）、mt7992（13 文件 conn_host_csr_top.h 57101、hal_common.h 175、mt7992.c 50730、mt7992.h 4796、mt7992_option_table.h 14757、mt7992_wfdma_wa.h 35436、mt799a.c 25750、wf_ple_top.h 276394、wf_rro_top.h 192584 可执行、wf_wfdma_ext_wrap_csr.h 93144、wf_wfdma_host_dma0.h 466093、wf_wfdma_host_dma0_pcie1.h 456834、wf_wfdma_mcu_dma0.h 291753）。chips 子树 find 计数 37＝12＋12＋13，一致。
- `doc/`：2 文件 doxygen.config 100227、modules.h 539。
- `firmware/`：4 文件 mt7915_e2p_ePAeLNA.h 21844 可执行、mt7915_rom_patch.bin 144416 可执行、mt7915_wa.bin 112368 可执行、mt7915_wm.bin 1260896 可执行。
- `interface/`：4 文件 connac_if.c 40788、connac_if.h 2435 可执行、connac_if_md_coex.c 3742、connac_if_md_coex.h 2705。
- `mcu/`：11 文件 mcu.c 15171 可执行、mcu_dsp.c 9164、mcu_dsp.h 1730、mcu.h 14670 可执行、mcu_ops.c 3576、mcu_wa.c 10346、mcu_wa.h 2167、mcu_wm.c 21535、mcu_wm.h 13609、mcu_wo.c 4582 可执行、mcu_wo.h 2223。
- `scripts/`：10 文件 checkpatch.pl 223818 可执行、checkpatch_to_json_and_csv.py 11455、check_warn_err_mesg.py 1763 可执行、const_structs.checkpatch 1009、debug.sh 125 可执行、fix_license_and_alignment.py 3781 可执行、hwifi_cli 1735 可执行、lede.config 172782、spelling.txt 31202、wpa_supplicant.conf 286＋1 目录 hwifi.package（2 文件 config.in 605 可执行、Makefile 2345）。scripts 子树 find 计数 12，一致。
- `tools/`：5 文件 build-check-hwifi.sh 659 可执行、mt7915_dbg.c 117895、mt7990_dbg.c 136266、mt7992_dbg.c 137027、mt7993_dbg.c 137081＋4 目录 colgin（1 文件 readme.txt 1036＋1 目录 wlan_hwifi：2 文件 config.in 30 可执行、Makefile 2451）、mt7915_coda（34 文件，寄存器头 bn0/bn1 系列与 wf_wfdma 系列，最大者 wf_phyrx_ctrl.h 983172）、mt7990_coda（3 文件 hal_common.h 175、mt7990_dbg.h 34698、wf_rro_top.h 340742）、mt7992_coda（3 文件 hal_common.h 175、mt7992_dbg.h 34698、wf_rro_top.h 192584）。

wlan_hwifi 块清单与计数互证：文件＝31＋10＋37＋2＋4＋4＋11＋12＋48＝159，与块 find 计数 159 一致；子目录 16（一级 8＋chips 内 2＋scripts 内 1＋tools 内 4＋colgin 内 1），与块 find 目录计数（17 含自身减自身）16 一致。

## 4. mt_hwifi 包全量

本章登记 `package/mtk/drivers/mt_hwifi/` 整棵树，章节结构与第 3 章对称。数据来源声明同第 3 章：清单正文引自 2026 年 08 月 24 日 16:10 时点实测登记（原件见快照），汇总数字经本册作者 18 时点复跑校验；正文中"当次证据"字样指清单实测时点执行的命令。本章清单全部来自对 mt_hwifi 侧的独立实测，不引用第 3 章数据；除特别注明外，所有路径省略共同前缀 `package/mtk/drivers/mt_hwifi/`。

### 4.1 包层

当次证据：`ls -la package/mtk/drivers/mt_hwifi | cat -n`：条目 5 个＝文件 2＋目录 3；无隐藏条目。本节对象在总图的位置：包层总图 mt_hwifi 分支根行。

```
config.in   文件 5105 字节 mtime 6月 28 23:01
files/      目录 mtime 6月 28 23:01 → 见 4.2 节
Makefile    文件 38590 字节 mtime 8月 5 00:31
patches/    目录 mtime 6月 28 23:01 → 见 4.3 节
src/        目录 mtime 8月 5 00:47 → 见 4.4 节
```

与 mt_wifi7 包层的差异：本包没有 `auto_build_kernel_5.x.sh` 与 `make-l1profile.py` 两个文件；`config.in` 与 `Makefile` 的字节数不同。

### 4.2 files/

当次证据：`ls -la package/mtk/drivers/mt_hwifi/files | cat -n`：条目 10 个，均为目录、无直接文件、无隐藏条目；命名形态为"型号-日期"。本节对象在总图的位置：包层总图 mt_hwifi 分支 files 行（十个型号目录逐行）；目录数 10 与文件总数 45 经 18 时点 find 复核一致。各目录内容（均一层，无更深目录，mtime 全部 6月 28 23:01）：

| 子目录 | 文件数 | 文件清单（字节数） |
|---|---|---|
| BE14000-20251226 | 4 | WIFI_MT7990_PATCH_MCU_1_1_hdr.bin 37216、WIFI_MT7990_WACPU_RAM_CODE_1_1.bin 509488、WIFI_RAM_CODE_MT7990_1_1.bin 2681644、WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin 2136748 |
| BE14000-20260311 | 4 | WIFI_MT7990_PATCH_MCU_1_1_hdr.bin 37216、WIFI_MT7990_WACPU_RAM_CODE_1_1.bin 510000、WIFI_RAM_CODE_MT7990_1_1.bin 2681656、WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin 2167480 |
| BE19000-20251226 | 5 | WIFI_MT7990_PATCH_MCU_1_1_hdr.bin 37216、WIFI_MT7990_PHY_RAM_CODE_1_1.bin 191716、WIFI_MT7990_WACPU_RAM_CODE_1_1.bin 509488、WIFI_RAM_CODE_MT7990_1_1.bin 2655404、WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin 2128812 |
| BE19000-20260311 | 5 | WIFI_MT7990_PATCH_MCU_1_1_hdr.bin 37216、WIFI_MT7990_PHY_RAM_CODE_1_1.bin 192688、WIFI_MT7990_WACPU_RAM_CODE_1_1.bin 510000、WIFI_RAM_CODE_MT7990_1_1.bin 2656440、WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin 2159544 |
| BE3600-20251226 | 3 | WIFI_MT7993_PATCH_MCU_1_1_hdr.bin 12832、WIFI_RAM_CODE_MT7993_1_1.bin 1349196、WIFI_RAM_CODE_MT7993_1_1_TESTMODE.bin 1309964 |
| BE3600-20260311 | 3 | WIFI_MT7993_PATCH_MCU_1_1_hdr.bin 12576、WIFI_RAM_CODE_MT7993_1_1.bin 1355148、WIFI_RAM_CODE_MT7993_1_1_TESTMODE.bin 1315276 |
| BE5040-20250423 | 6 | MT7991_MT7976_EEPROM_BE5040_iPAiLNA.bin 7680、WIFI_MT7992_PATCH_MCU_1_1_hdr.bin 20640、WIFI_MT7992_PHY_RAM_CODE_1_1.bin 63600、WIFI_MT7992_WACPU_RAM_CODE_1_1.bin 536240、WIFI_RAM_CODE_MT7992_1_1.bin 1670432、WIFI_RAM_CODE_MT7992_1_1_TESTMODE.bin 1684320 |
| BE5040-20251225 | 5 | WIFI_MT7992_PATCH_MCU_1_1_hdr.bin 20896、WIFI_MT7992_PHY_RAM_CODE_1_1.bin 63560、WIFI_MT7992_WACPU_RAM_CODE_1_1.bin 517360、WIFI_RAM_CODE_MT7992_1_1.bin 1701336、WIFI_RAM_CODE_MT7992_1_1_TESTMODE.bin 1714056 |
| BE5040-20260310 | 5 | WIFI_MT7992_PATCH_MCU_1_1_hdr.bin 20896、WIFI_MT7992_PHY_RAM_CODE_1_1.bin 63568、WIFI_MT7992_WACPU_RAM_CODE_1_1.bin 517552、WIFI_RAM_CODE_MT7992_1_1.bin 1704688、WIFI_RAM_CODE_MT7992_1_1_TESTMODE.bin 1716256 |
| BE7200-20260310 | 5 | WIFI_MT7992_PATCH_MCU_1_1_hdr.bin 20896、WIFI_MT7992_PHY_RAM_CODE_1_1.bin 63568、WIFI_MT7992_WACPU_RAM_CODE_1_1.bin 517552、WIFI_RAM_CODE_MT7992_1_1.bin 1745440、WIFI_RAM_CODE_MT7992_1_1_TESTMODE.bin 1757072 |

files 子树清单与计数互证：文件合计 45（find 复核一致），目录 10。

### 4.3 patches/

当次证据：`ls -la package/mtk/drivers/mt_hwifi/patches | cat -n`：条目 1 个，为文件，无子目录、无隐藏条目。条目计数经 18 时点 find 复核为 1。

```
010-fix-fortify-mcu-wm-restart.patch   文件 429 字节 mtime 6月 28 23:01
```

### 4.4 src/ 第一层

当次证据：`ls -la package/mtk/drivers/mt_hwifi/src | cat -n`：条目 5 个，全部为目录，无直接文件、无隐藏条目。本节对象在总图的位置：src 骨架总图根节点；五个块的展开与定位卡见 4.5 至 4.9 节。

```
bin/            目录 mtime 6月 28 23:01 → 见 4.5 节
mt_wifi/        目录 mtime 6月 28 23:01 → 见 4.6 节
mt_wifi_ap/     目录 mtime 6月 28 23:01 → 见 4.7 节
warp_driver/    目录 mtime 8月 5 00:47 → 见 4.8 节
wlan_hwifi/     目录 mtime 6月 28 23:01 → 见 4.9 节
```

### 4.5 src/bin/

> **本块定位卡**　完整路径 `mt_hwifi/src/bin/`；总图位置：src 骨架总图第一个一级分支（bin 行，同构共用一棵图）。块规模：9 目录（含块自身）／107 文件，18 时点对 mt_wifi7 侧实测、本侧经 diff 零差异佐证相等。块内结构：与 3.5 节完全相同（mt7990 线 mobile、rebb 两档；mt7992 线 rebb 档）。双树关系：diff 零差异、内容完全相同。特征：六个固件叶子目录全部含不低于 100 万字节文件【巨】；无隐藏文件。

#### 4.5.1 src/bin/

当次证据：`ls -la …/src/bin | cat -n`：条目 2 个，均为目录。

```
mt7990/   目录 mtime 6月 28 23:01 → 见 4.5.2 节
mt7992/   目录 mtime 6月 28 23:01 → 见 4.5.7 节
```

#### 4.5.2 src/bin/mt7990/

当次证据：`ls -la …/src/bin/mt7990 | cat -n`：条目 2 个，均为目录。

```
mobile/   目录 mtime 6月 28 23:01 → 见 4.5.3 节
rebb/     目录 mtime 6月 28 23:01 → 见 4.5.4 节
```

#### 4.5.3 src/bin/mt7990/mobile/

当次证据：`ls -la …/src/bin/mt7990/mobile | cat -n`：条目 4 个，均为文件（find 复核：4）。

```
EEPROM_MT7990.bin                        文件 7680 字节 mtime 6月 28 23:01
wf_rom.bin                               文件 286796 字节 mtime 6月 28 23:01（可执行）
WIFI_MT7990_PATCH_MCU_1_1_hdr.bin        文件 19424 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7990_1_1.bin             文件 2012072 字节 mtime 6月 28 23:01
```

#### 4.5.4 src/bin/mt7990/rebb/

当次证据：`ls -la …/src/bin/mt7990/rebb | cat -n`：条目 18 个＝目录 2＋文件 16（find 复核第一层文件：16）。

```
2adie_triband/                            目录 mtime 6月 28 23:01 → 见 4.5.5 节
ccn34/                                    目录 mtime 6月 28 23:01 → 见 4.5.6 节
MT7990_EEPROM_255_eFEM.bin                文件 7680 字节 mtime 6月 28 23:01
MT7990_EEPROM.bin                         文件 7680 字节 mtime 6月 28 23:01（可执行）
MT7990_EEPROM_dualband.bin                文件 7680 字节 mtime 6月 28 23:01
MT7990_EEPROM_iFEM233.bin                 文件 7680 字节 mtime 6月 28 23:01
MT7990_EEPROM_testmode.bin                文件 7680 字节 mtime 6月 28 23:01（可执行）
MT7990_ePAeLNA_EEPROM_6G_only.bin         文件 7680 字节 mtime 6月 28 23:01
MT7990_ePAeLNA_EEPROM.bin                 文件 7680 字节 mtime 6月 28 23:01（可执行）
MT7990_ePAiLNA_EEPROM.bin                 文件 7680 字节 mtime 6月 28 23:01
MT7990_iPAeLNA_EEPROM.bin                 文件 7680 字节 mtime 6月 28 23:01
MT7990_iPAiLNA_EEPROM.bin                 文件 7680 字节 mtime 6月 28 23:01
wf_rom.bin                                文件 286796 字节 mtime 6月 28 23:01（可执行）
WIFI_MT7990_PATCH_MCU_1_1_hdr.bin         文件 23968 字节 mtime 6月 28 23:01
WIFI_MT7990_PHY_RAM_CODE_1_1.bin          文件 191720 字节 mtime 6月 28 23:01（可执行）
WIFI_MT7990_WACPU_RAM_CODE_1_1.bin        文件 516272 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7990_1_1.bin              文件 2622832 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin     文件 2105520 字节 mtime 6月 28 23:01
```

#### 4.5.5 src/bin/mt7990/rebb/2adie_triband/

当次证据：`ls -la …/src/bin/mt7990/rebb/2adie_triband | cat -n`：条目 5 个，均为文件（find 复核：5）。

```
WIFI_MT7990_PATCH_MCU_1_1_hdr.bin               文件 23968 字节 mtime 6月 28 23:01
WIFI_MT7990_WACPU_RAM_CODE_1_1.bin              文件 516272 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7990_1_1.bin                    文件 2620976 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin           文件 2113968 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7990_1_1_TESTMODE_ICAP.bin      文件 1975792 字节 mtime 6月 28 23:01
```

#### 4.5.6 src/bin/mt7990/rebb/ccn34/

当次证据：`ls -la …/src/bin/mt7990/rebb/ccn34 | cat -n`：条目 3 个，均为文件（find 复核：3）。

```
WIFI_MT7990_PATCH_MCU_1_1_hdr.bin          文件 23968 字节 mtime 6月 28 23:01
WIFI_MT7990_WACPU_RAM_CODE_1_1.bin         文件 516272 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7990_1_1.bin               文件 2622896 字节 mtime 6月 28 23:01
```

#### 4.5.7 src/bin/mt7992/

当次证据：`ls -la …/src/bin/mt7992 | cat -n`：条目 1 个，为目录。

```
rebb/   目录 mtime 6月 28 23:01 → 见 4.5.8 节
```

#### 4.5.8 src/bin/mt7992/rebb/

当次证据：`ls -la …/src/bin/mt7992/rebb | cat -n`：条目 68 个＝目录 1＋文件 67（find 复核第一层文件：67）。以下按文件类别分四段转录：四段代码块按序拼接即为 ls 完整输出的 68 个条目，条目文字与顺序未作任何改动。

**子目录与 EEPROM 配置档（1 目＋17 文）**

```
ccn34/                                            目录 mtime 6月 28 23:01 → 见 4.5.9 节
MT7991_MT7976_EEPROM_BE5040_ePAeLNA.bin           文件 7680 字节 mtime 6月 28 23:01
MT7991_MT7976_EEPROM_BE5040_iPAiLNA.bin           文件 7680 字节 mtime 6月 28 23:01
MT7992_EEPROM.bin                                 文件 7680 字节 mtime 6月 28 23:01
MT7992_EEPROM_testmode.bin                        文件 7680 字节 mtime 6月 28 23:01
MT7992_ePAeLNA_EEPROM.bin                         文件 7680 字节 mtime 6月 28 23:01
MT7992_ePAiLNA_EEPROM.bin                         文件 7680 字节 mtime 6月 28 23:01
MT7992_iPAeLNA_EEPROM.bin                         文件 7680 字节 mtime 6月 28 23:01
MT7992_iPAiLNA_EEPROM.bin                         文件 7680 字节 mtime 6月 28 23:01
MT7992_MT7975_MT7977_EEPROM_BE6800_2i5e_sky_nonlinear.bin   文件 7680 字节 mtime 6月 28 23:01
MT7992_MT7975_MT7977_EEPROM_BE7200_2i5e_sky_nonlinear.bin   文件 7680 字节 mtime 6月 28 23:01
MT7992_MT7975_MT7979_EEPROM_BE3600_2i5i.bin       文件 7680 字节 mtime 6月 28 23:01
MT7992_MT7975_MT7979_EEPROM_BE3600_2i6i.bin       文件 7680 字节 mtime 6月 28 23:01
MT7992_MT7975_MT7979_EEPROM_BE3600_5i6i.bin       文件 7680 字节 mtime 6月 28 23:01
MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin    文件 7680 字节 mtime 6月 28 23:01
MT7992_MT7976_MT7977_EEPROM_BE7200_ePAeLNA_midFEM.bin   文件 7680 字节 mtime 6月 28 23:01
MT7992_MT7978_MT7979_EEPROM_BE6500_iPAiLNA.bin    文件 7680 字节 mtime 6月 28 23:01
MT7992_SDB_EEPROM.bin                             文件 24576 字节 mtime 6月 28 23:01
```

**ROM 镜像与 MCU 补丁（11 文件）**

```
wf_rom.axd                                        文件 4627752 字节 mtime 6月 28 23:01（可执行）
wf_rom.bin                                        文件 299320 字节 mtime 6月 28 23:01（可执行）
WIFI_MT7992_PATCH_MCU_1_1_hdr.bin                 文件 20640 字节 mtime 6月 28 23:01
WIFI_MT7992_PATCH_MCU_1_1_hdr_casan.bin           文件 26592 字节 mtime 6月 28 23:01
WIFI_MT7992_PATCH_MCU_2_1_hdr.bin                 文件 20640 字节 mtime 6月 28 23:01
WIFI_MT7992_PATCH_MCU_2_1_hdr_casan.bin           文件 26592 字节 mtime 6月 28 23:01
WIFI_MT7992_PATCH_MCU_3_1_hdr.bin                 文件 20640 字节 mtime 6月 28 23:01
WIFI_MT7992_PATCH_MCU_3_1_hdr_casan.bin           文件 26592 字节 mtime 6月 28 23:01
WIFI_MT7992_PATCH_MCU_4_1_hdr.bin                 文件 20768 字节 mtime 6月 28 23:01
WIFI_MT7992_PATCH_MCU_5_1_hdr.bin                 文件 20768 字节 mtime 6月 28 23:01
WIFI_MT7992_PATCH_MCU_6_1_hdr.bin                 文件 20768 字节 mtime 6月 28 23:01
```

**PHY 与 WACPU 微码（18 文件）**

```
WIFI_MT7992_PHY_RAM_CODE_1_1.bin                  文件 63536 字节 mtime 6月 28 23:01
WIFI_MT7992_PHY_RAM_CODE_1_1_casan.bin            文件 63544 字节 mtime 6月 28 23:01
WIFI_MT7992_PHY_RAM_CODE_2_1.bin                  文件 63536 字节 mtime 6月 28 23:01
WIFI_MT7992_PHY_RAM_CODE_2_1_casan.bin            文件 63544 字节 mtime 6月 28 23:01
WIFI_MT7992_PHY_RAM_CODE_3_1.bin                  文件 63536 字节 mtime 6月 28 23:01
WIFI_MT7992_PHY_RAM_CODE_3_1_casan.bin            文件 63544 字节 mtime 6月 28 23:01
WIFI_MT7992_PHY_RAM_CODE_4_1.bin                  文件 63540 字节 mtime 6月 28 23:01
WIFI_MT7992_PHY_RAM_CODE_5_1.bin                  文件 63540 字节 mtime 6月 28 23:01
WIFI_MT7992_PHY_RAM_CODE_6_1.bin                  文件 63540 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_1_1.bin                文件 536240 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_1_1_casan.bin          文件 536240 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_2_1.bin                文件 536240 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_2_1_casan.bin          文件 536240 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_3_1.bin                文件 536240 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_3_1_casan.bin          文件 536240 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_4_1.bin                文件 536240 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_5_1.bin                文件 536240 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_6_1.bin                文件 536240 字节 mtime 6月 28 23:01
```

**主 RAM_CODE 固件（21 文件，含 idx 变体六枚）**

```
WIFI_RAM_CODE_MT7992_1_1.bin                      文件 1710304 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_1_1_casan.bin                文件 4611320 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_1_1_TESTMODE.bin             文件 1724320 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_2_1.bin                      文件 1670144 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_2_1_casan.bin                文件 4593672 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_2_1_TESTMODE.bin             文件 1684144 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_3_1.bin                      文件 1675616 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_3_1_casan.bin                文件 4587128 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_3_1_TESTMODE.bin             文件 1689616 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_4_1.bin                      文件 1667588 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_4_1_TESTMODE.bin             文件 1681588 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_5_1.bin                      文件 1667588 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_5_1_TESTMODE.bin             文件 1681588 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_6_1.bin                      文件 1674340 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_6_1_TESTMODE.bin             文件 1688292 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_idx_1_1.bin                  文件 1650912 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_idx_2_1.bin                  文件 1646816 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_idx_3_1.bin                  文件 1648416 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_idx_4_1.bin                  文件 1641188 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_idx_5_1.bin                  文件 1641188 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_idx_6_1.bin                  文件 1641828 字节 mtime 6月 28 23:01
```

#### 4.5.9 src/bin/mt7992/rebb/ccn34/

当次证据：`ls -la …/src/bin/mt7992/rebb/ccn34 | cat -n`：条目 12 个，均为文件（find 复核：12）。

```
WIFI_MT7992_PATCH_MCU_4_1_hdr.bin            文件 20768 字节 mtime 6月 28 23:01
WIFI_MT7992_PATCH_MCU_5_1_hdr.bin            文件 20768 字节 mtime 6月 28 23:01
WIFI_MT7992_PATCH_MCU_6_1_hdr.bin            文件 20768 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_4_1.bin           文件 536240 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_5_1.bin           文件 536240 字节 mtime 6月 28 23:01
WIFI_MT7992_WACPU_RAM_CODE_6_1.bin           文件 536240 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_4_1.bin                 文件 1667700 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_5_1.bin                 文件 1667700 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_6_1.bin                 文件 1674372 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_idx_4_1.bin             文件 1641252 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_idx_5_1.bin             文件 1641252 字节 mtime 6月 28 23:01
WIFI_RAM_CODE_MT7992_idx_6_1.bin             文件 1641956 字节 mtime 6月 28 23:01
```

bin 块清单与计数互证：六个固件叶子目录的文件清单条目相加 4＋16＋5＋3＋67＋12＝107，与块 find 计数 107 一致；目录节点 9，与块 find 目录计数 9 一致。本块全部条目（名称、字节数、mtime）与第 3.5 节对应条目逐项相同，且 diff 判定两树该块内容完全相同。

### 4.6 src/mt_wifi/

> **本块定位卡**　完整路径 `mt_hwifi/src/mt_wifi/`；总图位置：src 骨架总图第二个一级分支（mt_wifi 行，同构共用一棵图）。块规模：136 目录／984 文件——目录数经 18 时点对本侧 find 实测为 136；文件数由 diff 零 Only in（本侧与 mt_wifi7 侧文件集合完全一致）佐证相等，且 wlan_hwifi 块同法佐证实测一致。块内结构：18 个一级子目录与 3.6 节同名同序。双树关系：本侧相对第 3.6 节存在 5 个内容差异文件；mtime 与对侧不同的位置共四组——common 目录、chip/mcu 目录、chip/mt7992 目录及 mt7992.c、profiles 下两个 sku.dat（全量清单见 5.4 节）。特征：rules.mk 全域分布与本侧对称；chip/mcu、include/hw_ctrl/mcu_hdr、include/hw_ctrl/phy/txpwr 含巨型文件。

块规模（find 当次实测）：子目录 135 个（不含块自身）、文件 984 个，与第 3.6 节块规模逐项相等。以下按一级子目录分小节登记；每个小节的清单均来自对本树对应目录的当次 ls -la 实测。

#### 4.6.1 src/mt_wifi/ 本层

当次证据：`ls -la …/src/mt_wifi | cat -n`：条目 18 个，均为目录，无直接文件、无隐藏条目。18 个一级子目录与 3.6.1 节同名同序：ap、ate、chip、common、doc、dvt、feature、hif、hw_ctrl、include、license、mk、os、profiles、protocol、sta、tools、wlanif；本侧 mtime 除 hw_ctrl 为 7月 2 22:38 外全部 6月 28 23:01（对侧 common 的 mtime 为 8月 5 01:00，两树此处不同）。

#### 4.6.2 src/mt_wifi/ap/

当次证据：`ls -la …/src/mt_wifi/ap | cat -n`：条目 19 个，均为文件，无子目录（find 复核：19）。19 个文件名称与 3.6.2 节清单完全相同；当次实测各文件字节数与 mtime（全部 6月 28 23:01）亦逐项一致：ap_autoChSel.c 159792、ap.c 306381、ap_cfg.c 948147、ap_ch_prio.c 15847、apcli_link_cover.c 4151、ap_data.c 169750、ap_ids.c 11248、ap_mbss.c 25515、ap_mbss_inf.c 5027、ap_mlme.c 28200、ap_muru.c 179914、ap_qload.c 29705、ap_repeater.c 48701、ap_sanity.c 1144、ap_sec.c 51011、ap_wds.c 53909、ap_wds_inf.c 2946、ap_wpa.c 7028、rules.mk 475。

#### 4.6.3 src/mt_wifi/ate/

当次证据：`ls -la …/src/mt_wifi/ate | cat -n`：条目 4 个＝文件 1＋目录 3（include、mt_mac、wlan_service）。当次实测：ate_agent.c 157758 字节；include/ 8 文件（ate.h 23732、ate_agent.h 7814、mt_testmode.h 9433、mt_testmode_bmac.h 1168、mt_testmode_dmac.h 1227、mt_testmode_fmac.h 1309、testmode_common.h 751、testmode_ioctl.h 13032）；mt_mac/ 3 文件（mt_testmode_bmac.c 20559、mt_testmode_dmac.c 9543、mt_testmode_fmac.c 16242）；wlan_service/ 4 目录 agent、glue、include、service——agent/ 1 文件 agent.c 276817；glue/ 下 hal/（include/ 2 文件 operation.h 26439、test_mac.h 1522；logan/ 3 文件 operation_logan.c 120158、test_dmac.c 3467、test_fmac.c 664）与 osal/（include/ 2 文件 net_adaption.h 60553、sys_adaption.h 13119；logan/ 2 文件 net_adaption_logan.c 137939、sys_adaption_logan.c 4887）；include/ 1 文件 agent.h 11143；service/ 2 文件 service_test.c 106784、test_engine.c 95381＋include/ 2 文件 service_test.h 18141、test_engine.h 4483。全部条目 mtime 6月 28 23:01。ate 子树 find 复核：27 文件、14 子目录，一致。

#### 4.6.4 src/mt_wifi/chip/

当次证据：`ls -la …/src/mt_wifi/chip | cat -n`：条目 6 个＝文件 2＋目录 4。本层：mt_cmm_mac.c 8625 字节、rules.mk 83 字节；目录 mac_mt、mcu、mt7990、mt7992（mt7992 mtime 8月 5 01:02，其余 6月 28 23:01）。

- `mac_mt/`：3 文件 mt_bmac.c 8320、mt_fmac.c 140610、rules.mk 125。
- `mcu/`：10 文件 andes_core.c 29216、andes_mt.c 190507、cmm_fw_uni_cmd.c 1174789、**cmm_fw_uni_event.c 301781**（双树差异文件，对侧 306381；本侧 mtime 6月 28 23:01）、fw_cmd.c 190935、mcu.c 1502、mt_cmd.c 572819、**mt_fdb.c 22262**（双树差异文件，对侧 22645）、rules.mk 334、wifi_md_coex.c 5442。
- `mt7990/`：4 文件 mt7990.c 438220、mt7990_dbg.c 199762、mt7990_ser.c 16262、rules.mk 201。
- `mt7992/`：4 文件 **mt7992.c 468324**（双树差异文件，对侧 469537；本侧 mtime 8月 5 01:02）、mt7992_dbg.c 209052、mt7992_ser.c 16256、rules.mk 201。

chip 子树清单与计数互证：文件 2＋3＋10＋4＋4＝23，与 find 计数 23 一致；子目录 4。

#### 4.6.5 src/mt_wifi/common/

当次证据：`ls -la …/src/mt_wifi/common | cat -n`：条目 70 个＝文件 64（find 复核第一层：64）＋目录 6。本层 64 个文件的名称与 3.6.5 节清单完全相同，唯一字节数差异：**capi.c 79811**（双树差异文件，对侧 80360）；其余 63 个文件字节数逐项一致，mtime 全部 6月 28 23:01。六个子目录 bss_mngr、dbg_txcmd、fsm、mgmt、performance、security 当次实测结果：bss_mngr 5 文件（bss_mngr.c 217430、bss_mngr_element.c 76848、bss_mngr_main.c 69765、bss_mngr_sec.c 12272、rules.mk 200）、dbg_txcmd 3 文件＋include/ 3 文件（dbg_txcmd.h 5996、dbg_txcmd_export.h 1001、dbg_txcmd_framework.h 3481）、fsm 13 文件、mgmt 5 文件、performance 2 文件、security 15 文件＋pmf/ 2 文件＋wpa3/ 5 文件——以上各文件名称与字节数与 3.6.5 节逐项一致，mtime 全部 6月 28 23:01。

common 子树清单与计数互证：文件 117（find 计数一致），子目录 9。

#### 4.6.6 src/mt_wifi/doc/

当次证据：`ls -la …/src/mt_wifi/doc | cat -n`：条目 19 个，均为文件（find 复核：19）。19 个文件名称、字节数与 mtime（全部 6月 28 23:01）与 3.6.6 节清单逐项一致：ate_iwpriv_usage.txt 14258、brftph_usage.txt 2207、Doxyfile 101723、FirmwareHistory.txt 3548、header_translation.txt 2471、History_sta_pci.txt 11862、History_sta_usb.txt 12670、History.txt 15838、iwpriv_usage.txt 14819、mainpage.dox 105、mbss_phy.readme 2027、README 2588、README_STA_pci 13366、README_STA_usb 13527、RT2860card.readme 4393、RT_WIFI_Revision_History_2010_April.xls 123904、sta_ate_iwpriv_usage.txt 14253、VxWorks.README 323、wps_iwpriv_usage.txt 5769。

#### 4.6.7 src/mt_wifi/dvt/

当次证据：`ls -la …/src/mt_wifi/dvt | cat -n`：条目 13 个＝文件 12＋目录 include。12 个文件（apps_dvt.c 5326、framework_dvt.c 22916、lp_dvt.c 1521、mdvt.c 12924、mucop_dvt.c 10489、pre_cfg.c 136508、rules.mk 658、sdo_admctrl_dvt.c 22515、sdo_admctrl_dvt_setting.c 11475、txcmdsu_dvt.c 13876、verification_mode.c 43123、wrap_dvt.c 4529）与 include/ 8 文件（dvt_export.h 1082、framework_dvt.h 3462、lp_dvt.h 991、mucop_dvt.h 808、pre_cfg.h 11071、sdo_admctrl_dvt.h 4570、txcmdsu_dvt.h 5484、wrap_dvt.h 0 零字节空文件），名称、字节数、mtime 与 3.6.7 节逐项一致。dvt 子树 find 复核：20 文件，一致。

#### 4.6.8 src/mt_wifi/feature/

当次证据：`ls -la …/src/mt_wifi/feature | cat -n`：条目 22 个，均为目录，无直接文件。22 个子目录名与 3.6.8 节相同；当次对各子目录逐一实测，各目录文件名称、字节数与 mtime（全部 6月 28 23:01）与 3.6.8 节表格逐项一致（band_steering 4、cosr 2、ft 6、ftm 2、hs_r2 4、igmp 2、map 2、mbo 2、mbss_11v 2、mlr 2、mwds 2、oce 3、ps 3、red 2、rrm 4、t2lm 2、twt 2、txbf 7、vow 2、wapp 2、whc 2、wps 5）。feature 子树清单与计数互证：文件合计 64，目录 22。

#### 4.6.9 src/mt_wifi/hif/

当次证据：`ls -la …/src/mt_wifi/hif | cat -n`：条目 4 个，均为文件：cmm_mac_pci.c 1954、hif_pci.c 6288、mt_io.c 6976、rules.mk 117（mtime 全部 6月 28 23:01）。

#### 4.6.10 src/mt_wifi/hw_ctrl/

当次证据：`ls -la …/src/mt_wifi/hw_ctrl | cat -n`：条目 28 个＝文件 26＋目录 3（hdev、phy、ser_mngr）。**与原登记的差异标注**：原登记此处称"文件 25"、txpwr 第一层"8 文件"；因 diff 零 Only in 已证两侧该块文件集合完全一致，且 mt_wifi7 侧经 find 实测分别为 26 与 7（见 3.6.10 节差异标注），本侧同此口径——以实测为准按 26 与 7 登记。

本层 26 个文件名称与字节数与 3.6.10 节逐项一致（含 ee_efuse.c 37117 mtime 7月 2 22:38、sr_cmd.c 414794 等），mtime 除 ee_efuse.c 外全部 6月 28 23:01。子目录实测：hdev 4 文件（hdev_basic.c 2832、radio_ctrl.c 4451、rules.mk 171、wmm_ctrl.c 2821）；phy 3 文件（mt_phy.c 1784、phy.c 4409、rules.mk 483）＋phystate/ 1 文件 phystate.c 37381＋rate_ctrl/ 4 文件（ra_cfg.c 55056、ra_ctrl_mt.c 28248、ra_ctrl_mt_drv.c 30010、ra_wrapper_embedded.c 41676）＋txpwr/ 7 文件（dat2h 20912 可执行、dat2h.c 8330、data2h 18704 可执行、data2h.c 10919、Makefile 88、single_sku.c 33272、txpwr.c 8414）＋sku_tables/ 12 文件（Backoff_01.dat 180647 至 Sku_default.dat 157511，名称同 3.6.10 节）；ser_mngr 2 文件（rules.mk 101、ser_mngr.c 22993）。hw_ctrl 子树清单与计数互证：文件 59、目录 7，与 find 计数一致。

#### 4.6.11 src/mt_wifi/include/

当次证据：`ls -la …/src/mt_wifi/include | cat -n`：条目 115 个＝文件 102（find 复核第一层）＋目录 13（ap、chip、common、dvt、feature、hif、hw_ctrl、mcu、os、protocol、sniffer、sta、wlanif）。本层 102 个 .h 文件的名称、字节数与 mtime（全部 6月 28 23:01）与 3.6.11 节第一层清单逐项一致。13 个子目录当次实测结果：

- `ap/`：13 文件，名称与字节数同 3.6.11 节（ap_apcli.h 8413 至 ap_wds.h 5085）。
- `chip/`：14 文件＋3 目录 mac_mt、mt7990_coda（35 文件）、mt7992_coda（38 文件）；mac_mt/ 4 文件＋bmac/ 1 文件 mt_bmac.h 5631、dmac/ 27 文件、fmac/ 4 文件——各文件名称与字节数与 3.6.11 节对应清单逐项一致。
- `common/`：7 文件＋4 目录 fsm（4）、iface（4）、mgmt（3）、security（21），逐项一致。
- `dvt/`：1 目录 verification，内 1 文件 veri_ctl.h 4549。
- `feature/`：无直接文件，13 目录 band_steering（4）、cosr（1）、ft（2）、ftm（3）、igmp（1）、mbss_11v（1）、mlr（1）、red（1）、t2lm（1）、twt（3）、txbf（2）、wapp（2）、wps（2），合计 24 文件。
- `hif/`：3 文件 hif_base.h 596、hif.h 3553、mt_hif_pci.h 16926。
- `hw_ctrl/`：18 文件＋6 目录 eeprom（12 文件）、hdev（2 文件 hdev_basic.h 4572、hdev.h 1655）、mcu_hdr（23 文件，含 WIFI_RAM_CODE_MT7990_1_1_.h 15901044 等超大文件）、phy（4 文件＋txpwr/ 5 文件 PowerLimit.h 6842533 等）、phystate（1 文件 phystate.h 6801）、rate_ctrl（1 文件 ra_ctrl.h 43675）；各文件名称与字节数与 3.6.11 节对应清单逐项一致。
- `mcu/`：8 文件 andes_core.h 6124、andes_mt.h 13837、btcoex.h 7167、fwdl.h 6076、mcu.h 2141、mt_cmd.h 309456、mt_fdb.h 8383、wifi_md_coex.h 1851。
- `os/`：21 文件＋cfg80211/ 4 文件（cfg80211_cmm.h 1291、cfg80211extr.h 17223、cfg80211.h 6259、cfg80211_vndr.h 4488），名称与字节数与 3.6.11 节一致。
- `protocol/`：13 文件，名称与字节数与 3.6.11 节一致。
- `sniffer/`：2 文件 radiotap.h 20804、sniffer.h 8739。
- `sta/`：2 文件 sta_cfg.h 2136、sta.h 9586。
- `wlanif/`：10 文件 wireless.h 43261 至 wlan_opts.h 3874，与 3.6.11 节一致。

include 子树清单与计数互证：以 find 计数为准——文件 431、目录 45（均不含 include 自身），与第 3.6.11 节规模相等；分块 find 复核值 chip 123、common 39、feature 24、hw_ctrl 66 一致。

#### 4.6.12 src/mt_wifi/license/

当次证据：`ls -la …/src/mt_wifi/license | cat -n`：条目 2 个，均为文件：MTK_LICENSE 2237 字节、NOTICE 6118 字节（mtime 全部 6月 28 23:01）。

#### 4.6.13 src/mt_wifi/mk/

当次证据：`ls -la …/src/mt_wifi/mk | cat -n`：条目 6 个＝文件 4＋目录 2。本层 Makefile 3230、Makefile.lib 3572、Pack_Release.sh 2739 可执行、Release.sh 5888 可执行；config/ 与 obj/ 两目录。实测 config/ 6 文件中 **config_chipset.mk 8128** 为双树差异文件（对侧 9985；本侧 mtime 6月 28 23:01），其余 5 个（config_ap.mk 11113、config_common.mk 4625、config.mk 14274、config_platform.mk 13753、config_sta.mk 3114）与对侧一致；obj/ 12 文件（ap.mk 31、ate.mk 840、chip.mk 553、common.mk 391、dvt.mk 32、feature.mk 939、hif.mk 32、hw_ctrl.mk 162、os.mk 177、profiles.mk 37、protocol.mk 201、sta.mk 32）。mk 子树清单与计数互证：文件 4＋6＋12＝22，与 find 计数一致。

#### 4.6.14 src/mt_wifi/os/

当次证据：`ls -la …/src/mt_wifi/os | cat -n`：条目 1 个，为目录 linux。os/linux/ 第一层 28 文件（find 复核：28）＋目录 cfg80211、plug_in，28 个文件名称、字节数与 mtime 与 3.6.14 节清单逐项一致（含零字节空文件 config.mk）。cfg80211/ 12 文件逐项一致；plug_in/ 1 文件 Makefile 519＋warp_proxy/（3 文件＋chips/ 10 文件）与 whnat/（24 文件），全部逐项一致。os 子树清单与计数互证：文件 78、目录 6，与 find 计数一致。

#### 4.6.15 src/mt_wifi/profiles/

当次证据：`ls -la …/src/mt_wifi/profiles | cat -n`：条目 7 个＝文件 5＋目录 2。本层 ap_profile.c 77051、cmm_profile.c 296362、rules.mk 189、sec_profile.c 81073、sta_profile.c 9810。mt7990/ 24 文件、mt7992/ 29 文件，名称与字节数与 3.6.15 节逐项一致；mtime 差异点：本侧 mt7990-sku.dat 与 mt7992-sku.dat 的 mtime 为 7月 1 12:07（对侧为 6月 28 23:01），其余全部 6月 28 23:01。profiles 子树清单与计数互证：文件 58（find 计数一致），目录 2。

#### 4.6.16 src/mt_wifi/protocol/

当次证据：`ls -la …/src/mt_wifi/protocol | cat -n`：条目 9 个＝文件 5＋目录 4（ac、ax、be、leagcy）。本层 be_basic.c 6647、config_basic.c 8639、mgmt_phy.c 7521、protection.c 1682、rules.mk 184；ac/ 4 文件、ax/ 7 文件、be/ 4 文件、leagcy/ 4 文件（目录名原文即 leagcy），各文件名称与字节数与 3.6.16 节逐项一致。protocol 子树清单与计数互证：文件 24（find 计数一致），目录 4。

#### 4.6.17 src/mt_wifi/sta/

当次证据：`ls -la …/src/mt_wifi/sta | cat -n`：条目 10 个，均为文件（find 复核：10）：auth_rsp.c 4076、ft_action.c 15710、ft_auth.c 14049、rules.mk 179、sanity.c 18760、sta.c 130788、sta_cfg.c 295087、sta_data.c 75122、sta_sec.c 13197、wpa.c 10481（mtime 全部 6月 28 23:01）。

#### 4.6.18 src/mt_wifi/tools/

当次证据：`ls -la …/src/mt_wifi/tools | cat -n`：条目 5 个＝文件 4＋目录 fw_parser：bin2h 62208 可执行、bin2h.c 43649、build-wifi-ut.sh 4750 可执行、Makefile 54；fw_parser/ 1 文件 get_consys_log.sh 1136。tools 子树清单与计数互证：文件 5（find 计数一致），目录 1。

#### 4.6.19 src/mt_wifi/wlanif/

当次证据：`ls -la …/src/mt_wifi/wlanif | cat -n`：条目 2 个，均为文件：wlan_event.c 4682、wlan_ioctl.c 48238（mtime 全部 6月 28 23:01）。

mt_wifi 块汇总互证：一级子目录 18；文件合计 984、子目录合计 135，与块 find 计数一致（分解同 3.6 节末段，两侧规模相等）。本树相对第 3.6 节的内容差异共 5 个文件：chip/mcu/cmm_fw_uni_event.c（301781 对 306381）、chip/mcu/mt_fdb.c（22262 对 22645）、chip/mt7992/mt7992.c（468324 对 469537）、common/capi.c（79811 对 80360）、mk/config/config_chipset.mk（8128 对 9985）。此外以下位置的 mtime 与对侧不同：common 目录、chip/mcu 目录、chip/mt7992 目录及其中 mt7992.c、profiles 下两个 sku.dat（全量清单见 5.4 节）；除上述差异文件与上述位置外，其余文件条目三要素逐项相同。

### 4.7 src/mt_wifi_ap/

> **本块定位卡**　完整路径 `mt_hwifi/src/mt_wifi_ap/`；总图位置：src 骨架总图第三个一级分支。块规模：1 目录／1 文件（diff 集合佐证与对侧相等）。双树关系：本块唯一文件 Makefile 是双树差异文件之一。

当次证据：`ls -la …/src/mt_wifi_ap | cat -n`：条目 1 个，为文件，无子目录、无隐藏条目。

```
Makefile   文件 6634 字节 mtime 6月 28 23:01
```

注：此 Makefile 是双树差异文件之一（对侧 7130 字节、mtime 7月 1 15:16；本侧 6634 字节、mtime 6月 28 23:01）。

### 4.8 src/warp_driver/

> **本块定位卡**　完整路径 `mt_hwifi/src/warp_driver/`；总图位置：src 骨架总图第四个一级分支。块规模：15 目录（含块自身）／113 文件——目录数经 diff 集合佐证与对侧相等；文件数同法佐证。块内结构：warp/ 下 bin、mcu、regs、tools、warp_platform，regs 六个版本档，与 3.8 节相同。双树关系：12 个内容差异文件（第一层三个、mcu 七个、reg_v2 两个）。特征：warp 三副本之一【副】；bin 含 .dummy【隐】；reg_v3_2 含巨型寄存器头【巨】；本块全部条目 mtime 为 8月 5 00:47（成片差异，见第 5 章）。

块规模（find 当次实测）：子目录 14 个（不含块自身）、文件 113 个。本块是 warp 驱动的内嵌副本之二。

`warp_driver/` 本层：条目 1 个，为目录 warp（mtime 8月 5 00:47）。

`warp_driver/warp/`：当次证据 `ls -la …/src/warp_driver/warp | cat -n`：条目 37 个＝文件 32＋目录 5（bin、mcu、regs、tools、warp_platform）。本层 32 个文件中三个为双树差异文件：**Makefile 4227**（对侧 4183）、**warp_proc.c 50109**（对侧 50115）、**warp_ser.c 10955**（对侧 10969）；其余 29 个文件名称与字节数与 3.8 节一致。重要 mtime 差异：本块全部条目的 mtime 为 8月 5 00:47（对侧多为 6月 28 23:01，个别为 7月 1 或 8月 5）。

各子目录：

- `bin/`：4 条目＝3 文件＋1 隐藏文件——7988_WOCPU0_RAM_CODE_release.bin 108952、7988_WOCPU1_RAM_CODE_release.bin 109144、7988_WOCPU2_RAM_CODE_release.bin 109144、`.dummy` 0 字节隐藏占位（mtime 全部 8月 5 00:47）。
- `mcu/`：16 文件 warp_ccif.c 4357、warp_ccif.h 969、warp_cmd.c 2544、warp_cmd.h 2705、warp_evt.c 7600、warp_evt.h 1486、warp_fwdl.c 15517、warp_fwdl.h 2481、warp_msg.c 20033、warp_msg.h 3176、warp_wo.c 22155、warp_wo.h 2448、warp_woctrl.c 13483 可执行（双树差异文件，对侧 13513）、warp_woctrl.h 1021、warp_woif.c 884、warp_woif.h 6643；mtime 全部 8月 5 00:47。注：其中 warp_ccif.c、warp_cmd.c、warp_evt.c、warp_fwdl.c、warp_msg.c、warp_wo.c、warp_woctrl.c 七个 .c 是双树差异文件（反查索引与第 5 章）。
- `regs/`：6 目录 coda、reg_v1、reg_v2、reg_v3、reg_v3_1、reg_v3_2（mtime 全部 8月 5 00:47）。内部：
  - `coda/`：3 文件 wdma_hw.h 12230、wed_hw.h 92549、wox_ap2wo_mcu_ccif4.h 20010＋2 目录 reg_v2（2 文件 wox_mcu_cfg_hs.h 9640、wox_mcu_cfg_ls.h 56664）、reg_v2_3（2 文件 wox_mcu_cfg_hs.h 8056、wox_mcu_cfg_ls.h 58264）。
  - `reg_v1/`：6 文件 warp_hw_mtk.c 2705、warp_hw_mtk.h 870、warp_hw_v1.c 52754、warp_mt7622.c 2192、wdma_hw.h 5184、wed_hw.h 25692。
  - `reg_v2/`：6 文件 warp_hw_ccif.c 4412、warp_hw_v2.c 134463、warp_mt6890.c 10250、warp_mt6990.c 14253、warp_mt7981.c 11016、warp_mt7986.c 12206。注：warp_hw_v2.c 与 warp_mt7986.c 是双树差异文件——两树该二文件字节数相同但内容不同（以 diff 输出为准，见第 5 章），说明字节数不能代替内容比对。
  - `reg_v3/`：13 文件 coda.sh 3991 可执行、pao_hw.c 20736、pao_hw.h 381688、txbm_hw.c 10955、txbm_hw_v2.c 3495、warp_hw.c 190470、warp_hw_ccif.c 4452、warp_mt7988.c 10730、wdma_hw.h 112028、wed_hw.h 366505、wox_ap2wo_mcu_ccif4.h 23350、wox_mcu_cfg_hs.h 9401、wox_mcu_cfg_ls.h 73064。
  - `reg_v3_1/`：8 文件 coda.sh 2171 可执行、pao_hw.c 4873、pao_hw.h 50074、txbm_hw_v2.c 3359、warp_hw.c 139934、warp_mt7987.c 4518、wdma_hw.h 236562、wed_hw.h 791224。
  - `reg_v3_2/`：17 文件（find 复核：17）coda.sh 6606 可执行、pao_hw.c 6415、pao_hw.h 59062、pcie_mac.h 2214873、txbm_hw_v2.c 3502、warp_hw.c 127163、warp_hw_ccif.c 4375、warp_mt6988.c 13354、wdma_hw.h 269823、wdma_netsys3.c 24863、wdma_netsys6.c 11754、wdma_netsys.h 1578、wed_hw.h 1078856、wox_ap2wo_mcu_ccif4.h 18974、wox_mcu_cfg_hs.h 1859、wox_mcu_cfg_ls.h 47627、wox_mcu_cfg_on.h 17264。
- `tools/`：2 文件 bin2h 21296 可执行、bin2h.c 8028。
- `warp_platform/`：2 文件 warp_mtk.c 5818、warp_mtk.h 1495。

上述 regs 内各子目录全部条目 mtime 均为 8月 5 00:47。

warp_driver 块清单与计数互证：文件＝warp 第一层 32＋bin 4（含隐藏 .dummy）＋mcu 16＋regs 57（coda 3、coda/reg_v2 2、coda/reg_v2_3 2、reg_v1 6、reg_v2 6、reg_v3 13、reg_v3_1 8、reg_v3_2 17）＋tools 2＋warp_platform 2＝113，与块 find 计数 113 一致；子目录 14，与 find 一致。

### 4.9 src/wlan_hwifi/

> **本块定位卡**　完整路径 `mt_hwifi/src/wlan_hwifi/`；总图位置：src 骨架总图第五个一级分支。块规模：17 目录／159 文件（diff 集合佐证与对侧相等）。块内结构：八个一级子目录与 3.9 节相同。双树关系：diff 零差异、内容完全相同。特征：块根含 .checkpatch.conf【隐】；firmware 含超 100 万字节固件【巨】。

块规模（find 当次实测）：子目录 16 个（不含块自身）、文件 159 个。

`wlan_hwifi/` 本层：当次证据 `ls -la …/src/wlan_hwifi | cat -n`：条目 39 个＝文件 31（find 复核第一层，含隐藏文件 `.checkpatch.conf` 104）＋目录 8（bus、chips、doc、firmware、interface、mcu、scripts、tools）。31 个文件的名称、字节数与 mtime（全部 6月 28 23:01）与 3.9 节第一层清单逐项一致。

各子目录：

- `bus/`：10 文件 en_npu.c 27229 至 mtk_wed.h 3706，名称与字节数同 3.9 节。
- `chips/`：12 文件＋2 目录 mt7990（12 文件 conn_host_csr_top.h 99657 等）、mt7992（13 文件 conn_host_csr_top.h 57101 等），各文件名称与字节数与 3.9 节对应清单逐项一致；chips 子树 find 计数 37＝12＋12＋13，一致。
- `doc/`：2 文件 doxygen.config 100227、modules.h 539。
- `firmware/`：4 文件 mt7915_e2p_ePAeLNA.h 21844 可执行、mt7915_rom_patch.bin 144416 可执行、mt7915_wa.bin 112368 可执行、mt7915_wm.bin 1260896 可执行。
- `interface/`：4 文件 connac_if.c 40788、connac_if.h 2435 可执行、connac_if_md_coex.c 3742、connac_if_md_coex.h 2705。
- `mcu/`：11 文件 mcu.c 15171 可执行至 mcu_wo.h 2223，名称与字节数同 3.9 节。
- `scripts/`：10 文件 checkpatch.pl 223818 可执行等＋1 目录 hwifi.package（2 文件 config.in 605 可执行、Makefile 2345）；scripts 子树 find 计数 12，一致。
- `tools/`：5 文件 build-check-hwifi.sh 659 可执行、mt7915_dbg.c 117895、mt7990_dbg.c 136266、mt7992_dbg.c 137027、mt7993_dbg.c 137081＋4 目录 colgin（readme.txt 1036＋wlan_hwifi/ 2 文件 config.in 30 可执行、Makefile 2451）、mt7915_coda（34 文件，最大者 wf_phyrx_ctrl.h 983172）、mt7990_coda（3 文件 hal_common.h 175、mt7990_dbg.h 34698、wf_rro_top.h 340742）、mt7992_coda（3 文件 hal_common.h 175、mt7992_dbg.h 34698、wf_rro_top.h 192584）。

wlan_hwifi 块清单与计数互证：文件 159、子目录 16，与块 find 计数一致；本块全部条目三要素与第 3.9 节对应条目逐项相同，且 diff 判定两树该块内容完全相同。

## 5. 双树对照专节

### 5.1 整体对照输出

证据：`diff -rq package/mtk/drivers/mt_wifi7/src package/mtk/drivers/mt_hwifi/src`（16 时点登记执行，本册作者 18 时点原样复跑，输出逐行一致）。输出共 18 行，每行形态为"文件 <mt_wifi7 侧路径> 和 <mt_hwifi 侧路径> 不同"；无任何"Only in"行。零 Only in 的含义：两树 src 的目录集合与文件集合完全一致（结构同构），差异仅是部分文件的内容。18 行按出现顺序的左侧路径：

```
src/mt_wifi/chip/mcu/cmm_fw_uni_event.c
src/mt_wifi/chip/mcu/mt_fdb.c
src/mt_wifi/chip/mt7992/mt7992.c
src/mt_wifi/common/capi.c
src/mt_wifi/mk/config/config_chipset.mk
src/mt_wifi_ap/Makefile
src/warp_driver/warp/Makefile
src/warp_driver/warp/mcu/warp_ccif.c
src/warp_driver/warp/mcu/warp_cmd.c
src/warp_driver/warp/mcu/warp_evt.c
src/warp_driver/warp/mcu/warp_fwdl.c
src/warp_driver/warp/mcu/warp_msg.c
src/warp_driver/warp/mcu/warp_wo.c
src/warp_driver/warp/mcu/warp_woctrl.c
src/warp_driver/warp/regs/reg_v2/warp_hw_v2.c
src/warp_driver/warp/regs/reg_v2/warp_mt7986.c
src/warp_driver/warp/warp_proc.c
src/warp_driver/warp/warp_ser.c
```

### 5.2 分块复核

为排除整体输出被截断的可能，对五个块逐一 `diff -rq` 复核（16 时点登记执行，18 时点原样复跑一致）：bin 块与 wlan_hwifi 块退出码 0（零差异）；mt_wifi 块恰 5 行差异、mt_wifi_ap 块恰 1 行、warp_driver 块恰 12 行，三者逐条与上表对应位置一致。分块和 0＋5＋1＋12＋0＝18，与整体 18 行相符。

### 5.3 差异文件登记（18 个）

| 序 | 相对路径（src/ 下） | 字节数（mt_wifi7／mt_hwifi） |
|---|---|---|
| 1 | mt_wifi/chip/mcu/cmm_fw_uni_event.c | 306381／301781 |
| 2 | mt_wifi/chip/mcu/mt_fdb.c | 22645／22262 |
| 3 | mt_wifi/chip/mt7992/mt7992.c | 469537／468324 |
| 4 | mt_wifi/common/capi.c | 80360／79811 |
| 5 | mt_wifi/mk/config/config_chipset.mk | 9985／8128 |
| 6 | mt_wifi_ap/Makefile | 7130／6634 |
| 7 | warp_driver/warp/Makefile | 4183／4227 |
| 8 | warp_driver/warp/mcu/warp_ccif.c | 4357／4357 |
| 9 | warp_driver/warp/mcu/warp_cmd.c | 2544／2544 |
| 10 | warp_driver/warp/mcu/warp_evt.c | 7600／7600 |
| 11 | warp_driver/warp/mcu/warp_fwdl.c | 15517／15517 |
| 12 | warp_driver/warp/mcu/warp_msg.c | 20033／20033 |
| 13 | warp_driver/warp/mcu/warp_wo.c | 22155／22155 |
| 14 | warp_driver/warp/mcu/warp_woctrl.c | 13513／13483 |
| 15 | warp_driver/warp/regs/reg_v2/warp_hw_v2.c | 134463／134463 |
| 16 | warp_driver/warp/regs/reg_v2/warp_mt7986.c | 12206／12206 |
| 17 | warp_driver/warp/warp_proc.c | 50115／50109 |
| 18 | warp_driver/warp/warp_ser.c | 10969／10955 |

块级分解：mt_wifi 块 5 个、mt_wifi_ap 块 1 个、warp_driver 块 12 个、bin 与 wlan_hwifi 块零个。特别提示：表中第 8 至 13、15、16 共八个文件在两树字节数相同却内容不同——字节数一致不能代替内容比对，内容判定以本节 diff 输出为准。表中第 1 至 6 对文件的两侧字节数已经本册作者 18 时点 ls 抽验（三对六侧样本），与登记一致。

### 5.4 mtime 差异补充

mtime 不参与 diff 判定，但两树存在多处差异，登记如下（前三组为清单实测时点 ls 输出、18 时点抽验一致；后两组为深度进化轮 20 时点 ls -ld 复测确认后补登）：warp_driver 块整体（mt_hwifi 侧）mtime 全部为 8月 5 00:47，而 mt_wifi7 侧多为 6月 28 23:01；chip/mt7992 目录及 mt7992.c 在两树分别为 8月 5 01:02（mt_hwifi）与 8月 6 04:52（mt_wifi7）；profiles 的 mt7990-sku.dat 与 mt7992-sku.dat 两树分别为 7月 1 12:07（mt_hwifi）与 6月 28 23:01（mt_wifi7）；common 目录两树分别为 8月 5 01:00（mt_wifi7）与 6月 28 23:01（mt_hwifi）；chip/mcu 目录两树分别为 8月 5 01:03（mt_wifi7）与 6月 28 23:01（mt_hwifi）。结合背景事实（用户侧回滚噪音），mtime 仅作时点记录，不作任何重要性判断依据。

### 5.5 warp 三副本关系指针

warp 驱动在 drivers 层共有三处副本：独立包 `package/mtk/drivers/warp/`、`mt_wifi7/src/warp_driver/warp/`（3.8）、`mt_hwifi/src/warp_driver/warp/`（4.8）。三副本两两存在内容差异的现象与逐项对照已在 v1 第 4.4 节做透（v1 为 tmp 下非永久保留物，此指引仅作线索），本册不重复；本册 3.8 与 4.8 节提供两处内嵌副本各自的完整清单。

## 6. 当次校验记录与自我声明

### 6.1 本册重构的当次校验记录（2026-08-24 18:23 时点起执行）

下表为本册作者重构期间实际执行的校验命令与输出，全部为当次亲手运行；"比对"列给出与 16 时点登记值的关系。复核者可逐条原样复跑。

| 序 | 校验对象 | 命令原文 | 输出 | 比对 |
|---|---|---|---|---|
| 1 | mt_wifi7 目录总数（含自身） | find package/mtk/drivers/mt_wifi7 -type d \| wc -l | 182 | 一致 |
| 2 | mt_wifi7 文件总数 | find package/mtk/drivers/mt_wifi7 -type f \| wc -l | 1379 | 一致 |
| 3 | mt_hwifi 目录总数（含自身） | find package/mtk/drivers/mt_hwifi -type d \| wc -l | 192 | 一致 |
| 4 | mt_hwifi 文件总数 | find package/mtk/drivers/mt_hwifi -type f \| wc -l | 1412 | 一致 |
| 5 | mt_wifi7 子目录数（不含自身） | find package/mtk/drivers/mt_wifi7 -mindepth 1 -type d \| wc -l | 181 | 一致 |
| 6 | mt_hwifi 子目录数（不含自身） | find package/mtk/drivers/mt_hwifi -mindepth 1 -type d \| wc -l | 191 | 一致 |
| 7 | src 排序清单行数（总图转录依据） | find package/mtk/drivers/mt_wifi7/src -mindepth 1 -type d \| sort \| wc -l | 178 | 一致（全量输出已逐条核对并作为总图与反查表的转录依据） |
| 8 | src 目录总数（含根） | find package/mtk/drivers/mt_wifi7/src -type d \| wc -l | 179 | 一致 |
| 9 | bin 块规模 | find …/src/bin -type d \| wc -l 与 -type f 同款 | 9／107 | 一致 |
| 10 | mt_wifi 块规模 | find …/src/mt_wifi -type d／-type f \| wc -l | 136／984 | 一致 |
| 11 | mt_wifi_ap 块规模 | 同款 | 1／1 | 一致 |
| 12 | warp_driver 块规模 | 同款 | 15／113 | 一致 |
| 13 | wlan_hwifi 块规模 | 同款 | 17／159 | 一致 |
| 14 | mt_hwifi 侧独立佐证一 | find package/mtk/drivers/mt_hwifi/src/mt_wifi -type d \| wc -l | 136 | 一致 |
| 15 | mt_hwifi 侧独立佐证二 | find package/mtk/drivers/mt_hwifi/src/wlan_hwifi -type f \| wc -l | 159 | 一致 |
| 16 | diff 整体复跑 | diff -rq <wifi7>/src <hwifi>/src（全量输出逐行核对） | 恰 18 行"不同"、零 Only in；退出码 1 为发现差异的正常语义 | 与登记逐行一致 |
| 17 | diff 差异行数口径 | 同上命令 \| wc -l | 18 | 一致 |
| 18 | bin 块分块 diff | diff -rq <wifi7>/src/bin <hwifi>/src/bin | 零差异退出码 0 | 一致 |
| 19 | wlan_hwifi 块分块 diff | 同款 | 零差异退出码 0 | 一致 |
| 20 | mt_wifi 块分块 diff | 同款 \| wc -l | 5 | 一致 |
| 21 | mt_wifi_ap 块分块 diff | 同款 \| wc -l | 1 | 一致 |
| 22 | warp_driver 块分块 diff | 同款 \| wc -l | 12 | 一致 |
| 23 | mt_wifi7 包层 | ls -la package/mtk/drivers/mt_wifi7 \| cat -n | 条目 7＝文件 4＋目录 3 | 一致 |
| 24 | mt_hwifi 包层 | ls -la package/mtk/drivers/mt_hwifi \| cat -n | 条目 5＝文件 2＋目录 3 | 一致 |
| 25 | mt_wifi7 files 条目 | find …/files -mindepth 1 \| wc -l | 8 | 一致 |
| 26 | mt_hwifi files 目录数／文件数 | find …/files -mindepth 1 -type d 与 -type f \| wc -l | 10／45 | 一致 |
| 27 | patches 两树 | find …/patches -type f \| wc -l | 3／1 | 一致 |
| 28 | mt_wifi7 隐藏文件 | find package/mtk/drivers/mt_wifi7 -name ".*" -type f | 恰 .checkpatch.conf 与 .dummy 两行 | 一致 |
| 29 | mt_hwifi 隐藏文件 | 同款 | 恰两行 | 一致 |
| 30 | 两树隐藏目录（第二条路径） | find <两包> -name ".*" -type d | 零输出退出码 0 | 新增证据：零隐藏目录 |
| 31 | 两树符号链接 | find <两包> -type l | 零输出退出码 0 | 新增证据：零符号链接 |
| 32 | 最深目录 | find package/mtk/drivers/mt_wifi7/src -mindepth 6 -type d | 恰 5 个六层目录，全在 mt_wifi 块 | 新增证据（修正旧图目测，见 6.2 第三条） |
| 33 | rules.mk 计数两侧 | find <各包> -name rules.mk \| wc -l | 52／52 | 新增证据 |
| 34 | rules.mk 分布全列 | find package/mtk/drivers/mt_wifi7 -name rules.mk \| sort | 52 行全部位于 src/mt_wifi 块内 | 新增证据 |
| 35 | 超大文件抽验十文件 | ls -la <十个具体路径> | 字节数全部与登记一致 | 一致 |
| 36 | 差异文件抽验三对六侧 | ls -la <六个具体路径> | cmm_fw_uni_event.c 306381／301781、config_chipset.mk 9985／8128、mt_wifi_ap/Makefile 7130／6634 | 一致 |
| 37 | 子树级批量复核（六个一级子树合计） | find …/ap …/hif …/license …/sta …/tools …/wlanif -type f \| wc -l | 42＝19＋4＋2＋10＋5＋2 | 一致 |
| 38 | ate 子树 | find …/ate -type f \| wc -l | 27 | 一致 |
| 39 | chip 子树 | 同款 | 23 | 一致 |
| 40 | common 子树 | 同款 | 117 | 一致 |
| 41 | doc＋dvt 合计 | find …/doc …/dvt -type f \| wc -l | 39＝19＋20 | 一致 |
| 42 | feature 子树 | 同款 | 64 | 一致 |
| 43 | hw_ctrl 子树 | 同款 | 59 | 总数一致（内部两处分解修正，见 6.2） |
| 44 | hw_ctrl 第一层 | find …/hw_ctrl -maxdepth 1 -type f \| wc -l | 26 | 登记称 25，以实测 26 为准 |
| 45 | txpwr 第一层 | find …/txpwr -maxdepth 1 -type f \| wc -l | 7 | 登记称 8，以实测 7 为准 |
| 46 | hdev＋ser_mngr 合计 | find …/hdev …/ser_mngr -type f \| wc -l | 6＝4＋2 | 一致 |
| 47 | phy 第一层 | find …/phy -maxdepth 1 -type f \| wc -l | 3 | 一致 |
| 48 | phystate＋rate_ctrl 合计 | find …/phystate …/rate_ctrl -type f \| wc -l | 5＝1＋4 | 一致 |
| 49 | include 子树 | find …/include -type f \| wc -l | 431 | 一致 |
| 50 | mk／os 子树 | find …/mk 与 …/os -type f \| wc -l | 22／78 | 一致 |
| 51 | profiles＋protocol 合计 | find …/profiles …/protocol -type f \| wc -l | 82＝58＋24 | 一致 |

子树级复核总和与块计数一致：第 37 至 43、49 至 51 项（各一级子树的顶层复核值）相加＝42＋27＋23＋117＋39＋64＋59＋431＋22＋78＋82＝984，与块 find 文件计数 984 一致；其中第 44 至 48 项是 hw_ctrl 子树内部的第一层分解值，用于核对第 43 项（26＋4＋3＋1＋4＋7＋12＋2＝59），不参与上述总和相加。

### 6.2 引用登记与实测不符的逐条清单

本次重构共发现三处不符，均已按实测订正并在正文相应位置标注：

1. **mt_wifi7/src/mt_wifi/hw_ctrl 第一层文件数**：原登记称"25 个文件"，但其逐项列举实有 26 项；本册 find -maxdepth 1 实测 26。按 26 登记（3.6.10 节含差异标注）。
2. **同目录 txpwr 第一层文件数**：原登记称"8 文件"，但其逐项列举仅 7 项；实测 7。按 7 登记（3.6.10、4.6.10 节含标注）。以上两处一多一少相互抵消，故子树总数 59 的登记值无恙，上一轮核对未能发现此错。
3. **旧版总图的最深路径目测**：旧图将 warp regs/coda/reg_v2 画为与 ate/wlan_service 系并列的最深档；find -mindepth 6 实测证明最深恰为 5 处且全在 mt_wifi 块（ate/wlan_service/glue 下四处与 os/linux/plug_in/warp_proxy/chips 一处），warp 链实为五层。总图已按实测修正。

除此之外未发现其他不符；未发现超预期对象（额外副本、隐藏条目超出登记范围、符号链接均不存在）。

### 6.3 覆盖口径

本册覆盖 `package/mtk/drivers/mt_wifi7/` 与 `package/mtk/drivers/mt_hwifi/` 两棵树的全部目录节点（总图与反查索引全覆盖并经 find 计数核实）与全部文件的清单登记（详情区逐条转录自登记原件）：mt_wifi7 计 182 目录（含自身）、1379 文件；mt_hwifi 计 192 目录、1412 文件；两树合计 374 目录、2791 文件。所有汇总数字来自 find、wc -l、diff 加 wc -l 或 cat -n 序号的当次输出（见 6.1 表）；无抽样替代全量的情形——抽样仅用于字节数条目的复核增强，总量数字全部实测。

### 6.4 登记数量核对表

| 对象 | 目录 | 文件 | 核对方式 |
|---|---|---|---|
| mt_wifi7 全树 | 182（含自身） | 1379 | 18 时点 find 分测 |
| ├ 包层＋files＋patches | 3 | 15 | ls 实测 4＋8＋3；目录三项＝files、patches、src 根（包根本身计入上行"含自身"） |
| └ src/bin | 9 | 107 | find；分层 4＋16＋5＋3＋67＋12 |
| └ src/mt_wifi | 136 | 984 | find；18 个一级子树逐一复核、加总一致 |
| └ src/mt_wifi_ap | 1 | 1 | find |
| └ src/warp_driver | 15 | 113 | find；regs 57 分目录相加相符 |
| └ src/wlan_hwifi | 17 | 159 | find；分块和相符 |
| mt_hwifi 全树 | 192（含自身） | 1412 | 18 时点 find 分测 |
| ├ 包层＋files＋patches | 13 | 48 | 包层 2＋files 45＋patches 1；目录十三项＝包根、patches、files 及 files 下十个型号目录（src 根计入下行"含 src"） |
| └ src 五块 | 179（含 src） | 1364 | diff 零 Only in 佐证与 mt_wifi7/src 相等，另两点状实测佐证（6.1 表第 14、15 项） |

### 6.5 方法声明与已知局限

- 本册不读任何文件正文、不做 rz 扫描、不做编译归属分析；混合编译状态仅作背景登记。
- diff -rq 判定的是内容异同；字节数相同不代表内容相同（实证：warp_hw_v2.c 等 8 个差异文件两侧字节相等但内容不同，见 5.3 表）。
- mtime 含用户侧回滚噪音，仅作时点记录；ls 对六个月内时间省略年份，按原样登记。
- 隐藏条目核查结果：两树各恰 2 个隐藏文件（src/wlan_hwifi/.checkpatch.conf 104 字节、src/warp_driver/warp/bin/.dummy 0 字节）；隐藏目录零、符号链接零（三种 find 口径当次实测）。
- 校验深度局限：子树级文件总数全部复测（覆盖 mt_wifi 块全部十八个一级子树，见 6.1 表第 37 至 51 项）；目录第一层计数仅对发现矛盾处实测订正（hw_ctrl、txpwr 两例），其余第一层数字采信登记的列举值——列举与声称计数不一致的同型错误已发现两例，不排除同类笔误残存于个别小节，引用者如需第一层精确计数可自行执行一条 find -maxdepth 1 后与登记值比对。
- v1 中 drivers 其余三包（warp 独立包、wifi-profile、mt_wifi_cmn）不在本册范围；v1 第 4.4 节的三副本对照亦未在本册重复。
- 本册为 tmp/ 下非永久保留物；重构前的原件全文快照在同目录 `03-package-mtk-drivers-v2-重构前快照-20260824.md`，仅供溯源比对。

### 6.6 完工自测三项

**一、总图节点数与 find 计数核对**：src 骨架总图 179 行＝find <包>/src -type d 实测 179；不含 src 根的 178 行＝find -mindepth 1 -type d 实测 178＝五块和 178。整树口径：wifi7 侧两张图的目录节点 3＋179＝182，等于 find 全树 182（即 mindepth 1 的 181 加 src 根行重复计入一次）；hwifi 侧 13＋179＝192，等于 191＋1。核对通过。

**二、任意段落定位测试**（任取三个深部位置，只看该处一屏内容判断能否说出位置与归属）：

1. 详情区 3.6.11 节清单中段（include 第一层 102 个头文件的列举段）：同屏上方即有节标题"#### 3.6.11 src/mt_wifi/include/"，其上还有带定位卡的"### 3.6 src/mt_wifi/"——位置（mt_wifi7/src/mt_wifi/include）、归属（mt_wifi7 树 mt_wifi 块）可立即说出。通过。
2. 详情区 4.6.15 profiles 正文段：同屏可见"#### 4.6.15 src/mt_wifi/profiles/"及相邻小节标题，标题自带完整路径与树名。通过。
3. 反查索引表中段（include 系各行）：表行本身携带完整相对路径（如 mt_wifi/include/hw_ctrl/mcu_hdr/），路径即定位，无需回翻章头。通过。

**三、五个目录名反查测试**（拿名字到反查索引找落章）：

1. sku_tables → 表中 mt_wifi/hw_ctrl/phy/txpwr/sku_tables/ → 3.6.10，单步查得。
2. colgin → wlan_hwifi/tools/colgin/ → 3.9／4.9，单步查得；同名跨块关系表另有其自嵌套说明。
3. whnat → os/linux/plug_in/whnat/ → 3.6.14，单步查得。
4. leagcy → protocol/leagcy/ → 3.6.16，单步查得；详情区有"拼写原文如此"注记。
5. hwifi.package → scripts/hwifi.package/ → 3.9，单步查得。

五项均为单步查找，无需中间跳转；反查表按路径字典序排列与 find 排序输出同序，可机械复现。

### 6.7 数据来源与时点基准

基准日 2026 年 08 月 24 日，两个时点：清单正文实测于 16:10 时点（date 输出 `2026年 08月 24日 星期一 16:10:52 CST`，原件见快照）；汇总数字复跑、差异抽验与本册重构起于 18:23 时点（date 输出 `2026年 08月 24日 星期一 18:23:45 CST`）。两时点间全部计数一致，证明树在此期间无结构性变化。文中引用 v1 处均为线索指引，非证据来源。

### 6.8 深度进化轮修订登记

本轮修订由独立全量阅读检查触发（2026-08-24 20 时点开工，date 输出 `2026年 08月 24日 星期一 20:28:25 CST`），全部修改逐处登记如下，每条含位置、改动前后形态差异与理由。清单数据层的规模计数、字节数、mtime 数值除注明者外零改动。

**数据声称修正（十一处）**：

1. 反查索引差异表特别提示：列举"第 9 至 13、15、16"改"第 8 至 13、15、16"。理由：原列举七个序号与总数八不符；经两侧共 36 路径 wc -c 实测，字节数相同者恰八对，第 8 对 warp_driver/warp/mcu/warp_ccif.c 两侧均 4357 字节且 diff 判定不同。
2. 5.3 节差异登记表特别提示：同上同改（两处原文相同、同源同错）。
3. 同名跨块关系表 include 段：原标题"include 镜像结构"改"include 与源码目录的对应关系"；"13 个子目录一一对应"改为十一个对应加两个例外（include/mcu 的实现位于 chip/mcu；include/sniffer 无独立实现目录）。理由：find -maxdepth 1 与 ls -la 双路径实测 mt_wifi 一级十八个目录中无 mcu、sniffer，原声称与仓库不符。
4. 4.6 节定位卡：'5 个内容差异文件与两处 mtime 差异'改为列出 mtime 与对侧不同的四组位置（common 目录、chip/mcu 目录、chip/mt7992 目录及 mt7992.c、profiles 下两个 sku.dat）。理由：正文自登与 ls -ld 实测均为四组，原计数少登。
5. 4.6 块汇总段：'另有 profiles 下两个 sku.dat 的 mtime 差异；其余条目三要素逐项相同'改为显式列出目录级 mtime 差异位置并将"其余"限定为文件条目。理由：原句使 common、chip/mcu、chip/mt7992 目录条目的 mtime 差异被"逐项相同"错误覆盖。
6. 5.4 节：'成片差异'改'多处差异'；补登 common 目录（wifi7 侧 8月 5 01:00／hwifi 侧 6月 28 23:01）与 chip/mcu 目录（01:03／6月 28）两组差异，写入前经深度进化轮 20 时点 ls -ld 复测确认。理由：两组差异此前仅在 3.6.1／4.6.1 与 3.6.4／4.6.4 正文出现，本章汇总漏收。
7. 6.1 表后总结句：原句"37 至 51 项相加＝984"按字面相加得 1031；改为"第 37 至 43、49 至 51 项顶层复核值相加＝984"，并注明第 44 至 48 项为 hw_ctrl 内部分解值（26＋4＋3＋1＋4＋7＋12＋2＝59）不参与总和。理由：消除求和范围歧义，按字面即可复算。
8. 3.6 节定位卡："本块 17 个子树逐一 find 复核并与块总数 984 闭合"改"18 个一级子树逐一 find 复核、各子树值相加与块计数 984 一致"。理由：一级子树经 find 全集实测为十八个，6.1 表第 37 至 51 项覆盖全部十八个，"17"无自洽口径，属原稿笔误。
9. 6.4 表 src/mt_wifi 行核对方式："17 子树逐一复核闭合"改"18 个一级子树逐一复核、加总一致"。理由同上。
10. 6.5 局限声明："子树级文件总数全部复测（17 组）"改"（覆盖 mt_wifi 块全部十八个一级子树）"。理由同上。
11. 3.8 节块互证段：子目录枚举补"warp 一层、其下"，使括号内加和（1＋5＋6＋2＝14）与总数十四相符。理由：原枚举漏列 warp 本身，加和只得十三。

**用词合规清理（全册，按 skill 05 非正式术语三类来源标准自查）**：

12. "对账"36 处清零——会计行业动词借用于计数核对场景，读者无法从词本身确定核对双方与裁判；按语境分别替换为"清单与计数互证""块汇总互证""图内节点数与 find 计数核对""上一轮核对未能发现此错""经 find 计数核实""自行执行一条 find 后与登记值比对""总图节点数与 find 计数核对""核对通过"。
13. "闭合"8 处清零——同一问题；替换为"相符""一致""加总一致"等直接表述。
14. "底稿"2 处、"底料"1 处、"搬运"1 处清零（6.1 表第 7 项与 6.3 节）——替换为"转录依据""登记原件""逐条转录自"。
15. "一屏速览"2 处改"总体一览"——"一屏"依赖特定显示假设。
16. "重量分布"2 处改"规模分布"——该段内容全部是文件数量占比，"重量"借物理概念形容数量不准确。
17. "巨物聚集地"改"超大文件集中位置"、"巨物抽验十文件"改"超大文件抽验十文件"——【巨】标记及其定义保留不变，仅清理标题性比喻词。
18. "小树"6 处改"分支"、"六小树合计"改"六个一级子树合计"——统一使用分支与子树两个有清晰定义的词。
19. "一步命中"5 处改"单步查得"、"顺畅度良好"改"无需中间跳转"——去除军事与口语色彩表述。

**结构与表达（三处）**：

20. 导读定位规则补一条已知局限：大清单跨页较长时单页阅读页内可能没有节标题，给出回翻与反查索引两条替代定位路径。理由：三项模拟测试实证该盲区存在，读者预期应事先设定。
21. 6.4 表"包层＋files＋patches"两行各加口径注记（wifi7 侧目录三项＝files、patches、src 根，包根计入上行；hwifi 侧目录十三项＝包根、patches、files 加十个型号目录，src 根计入下行）。理由：同名行在两树下的构成不同且原先未说明，复核者无法确定各行包含哪些对象。
22. bin 块两处互证段"六层文件清单条目"改"六个固件叶子目录的文件清单条目相加"——"六层"易误读为目录深度层级，实指六个叶子目录。

**数字改动专项声明**：本轮唯一改动的数字是三处"17"改"18"（上述第 8、9、10 条），依据为 find -maxdepth 1 全集实测十八个一级子树及 6.1 表顶层项相加 984 与块计数一致的复算；其余全部规模计数、文件名、字节数、mtime 数值零改动。

### 6.9 总图升级轮修订登记

本轮修订目标：把总图从"索引级"（目录行只有名字与特征标记）升级为"节点自含"（读者停在任意一行即获得该行的规模、性质与落章），并给超长清单加段内定位。2026-08-24 21:17 时点开工（date 输出 `2026-08-24 21:17:47 CST`）。数据层冻结原则执行情况：详情区清单的文件名、字节数、mtime 零改动；总图未增删任何目录节点行，179 行核对口径不变；全部新增数字要么引自册内既有登记（逐条注明出处），要么经当次 find 实测（共两条）。

**修改清单（每条：位置、改动要点、新增数据依据）**：

1. src 骨架总图口径说明段改写："规模括注只在五个块行给出"改为三级括注规则——块行"目录数／文件数"、mt_wifi 一级子目录行子树文件总数、深层目录行第一层条目构成；纯结构目录不注数，第一层条目少而内容集中在子目录的目录附"子树 T 文"。理由：升级后括注覆盖全图，旧声明与新形态矛盾必须同步。
2. bin 块九行补齐：块行定性"EEPROM、PATCH、RAM_CODE 三类二进制"（引自同名跨块关系表）；两条型号线根目录行注"无直接文件"；六个叶子目录行注条目构成 mobile 4 文、mt7990/rebb 16 文＋2 目、2adie_triband 5 文、bin/mt7990/rebb/ccn34 3 文、mt7992/rebb 67 文＋1 目、ccn34 12 文（引自 3.5.2 至 3.5.9 各节当次证据行）。
3. mt_wifi 块十八个一级行各补子树文件总数：ap 19、ate 27、chip 23、common 117、doc 19、dvt 20、feature 64、hif 4、hw_ctrl 59、include 431、license 2、mk 22、os 78、profiles 58、protocol 24、sta 10、tools 5、wlanif 2（全部引自 3.6.19 节末汇总互证段的 find 分块复核值）。
4. mt_wifi 块深层各行补第一层条目构成与小节落章：ate 子树十二行、chip 子树五行、common 子树十行、doc/dvt/hif 三行、feature 子树二十三行、hw_ctrl 子树八行、include 子树四十五行、mk/os/profiles/protocol/sta/tools/wlanif 各深层行（数字全部引自 3.6.2 至 3.6.19 各小节当次证据行与清单登记值；纯结构目录 glue、hal、osal 只注目录数或落章）。
5. 两个子树总数为当次 find 实测新增：os/linux/plug_in 附"子树 38 文"（find package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in -type f | wc -l 输出 38，与册内分项加总 1＋3＋10＋24 一致）；ate/wlan_service 附"子树 15 文"（同款命令输出 15，与册内分项加总一致）。
6. 六处定性文字上总图：chip/mt7990 与 chip/mt7992 注"芯片初始化源码"、profiles 两行注"运行配置 dat"（引自同名跨块关系表型号系列分布表）；include/chip/mt7990_coda 与 mt7992_coda 注"寄存器头全集"；include/hw_ctrl/mcu_hdr 注"固件头文件的 .h 形态"（引自 3.6.11 节清单原文）；leagcy 注"拼写原文如此"（引自 3.6.16 节注记）。
7. warp_driver 块十五行补齐：warp 第一层"32 文＋5 目"，bin"4 文，WOCPU 固件与隐藏占位"，regs"6 目，子树 57 文"及七个版本档各自文件数（引自 3.8 节清单与互证段），tools 2 文、warp_platform 2 文。
8. wlan_hwifi 块十七行补齐：bus"10 文，总线与 DMA"、chips"12 文＋2 目，子树 37 文，芯片 hal 层源码与寄存器头"（子树值引自 3.9 节互证段）、firmware"4 文，MT7915 固件"、scripts"10 文＋1 目，子树 12 文"、tools"5 文＋4 目，子树 48 文"、colgin"1 文＋1 目，打包模板"、三处 coda 目录文件数（定性文字引自 3.9 节定位卡与同名跨块关系表）。
9. 包层总图十个型号目录行各补该档固件数：BE14000 两档各 4、BE19000 两档各 5、BE3600 两档各 3、BE5040 三档 6／5／5、BE7200 一档 5（全部引自 4.2 节表格；十数相加 45 与 files 行"45 固件"总数一致）；包层图例句同步补充说明。
10. 3.5.8 与 4.5.8 两节 68 条目固件清单由整块改为四段转录，段间插类别标题——"子目录与 EEPROM 配置档（1 目＋17 文）""ROM 镜像与 MCU 补丁（11 文件）""PHY 与 WACPU 微码（18 文件）""主 RAM_CODE 固件（21 文件，含 idx 变体六枚）"；两节头部各加拼接口径声明（四段按序拼接即为 ls 完整输出，条目文字与顺序零改动）。四段计数的依据：断点替换前后经 Read 逐行复核，18＋11＋17＋21＝67 文加 ccn34 目录共 68 条目，与本节原登记一致。
11. 导读两处同步：使用场景第一条改述总图新形态（多数查询停在总图行即可得到答案）；定位规则中"已知局限"一条改写为"长清单定位"（原盲区已由四段转录缓解，同时保留 3.6.11 节列举段的替代定位路径说明）。

**本轮 find 实测记录（新增数字中非引用部分全集）**：

| 对象 | 命令原文 | 输出 |
|---|---|---|
| os/linux/plug_in 子树文件数 | find package/mtk/drivers/mt_wifi7/src/mt_wifi/os/linux/plug_in -type f \| wc -l | 38 |
| ate/wlan_service 子树文件数 | find package/mtk/drivers/mt_wifi7/src/mt_wifi/ate/wlan_service -type f \| wc -l | 15 |

除上述两条外，本轮写入总图的每一个数字均为册内既有登记的引用（出处见修改清单各条），无第三类来源。

**完工自测四项结果**：

一、主会话三个读者场景重演，跳转次数对比：查 mcu_hdr——升级前三跳（总图裸名行、反查表得章节号、详情区搜正文得"23 文件固件头形态"），升级后总图行直接给出落章、规模与性质，零跳转即得核心事实，需文件名级清单时再跳一次；查任一差异文件所在目录（以 warp/mcu 为例）——反查表得路径后，总图行"（3.8）16 文【差】"直接给出规模与落章，较升级前省去详情区定位一步；评估改 chip/mt7992 影响面——总图同屏可见 chip 一级行（23 文）、mt7992 行（4 文加差异标记加定性文字）、include/chip 对应物（mt7992_coda 38 文寄存器头全集），影响面对象集合在总图一层即可列出，跳转由三次降至零至一次。

二、总图节点数与 find 计数核对：骨架图占围栏第 94 至 274 行，扣除两行围栏内容恰 179 行；find package/mtk/drivers/mt_wifi7/src -type d | wc -l 当次复测输出 179；179＝178＋1 口径不变。本轮全部编辑均为等目录行数替换，未增删任何目录节点行。

三、违规用词检索：对十四个已清理词（对账、闭合、底稿、底料、搬运、兜底、落地、锚点、锚定、拍板、钉死、落盘、颗粒度、薄层）执行 grep 全册检索，命中五行且全部位于 6.8 节清理记录的历史原文（上一轮清理行为本身的必要引文，属保留设计）；本轮新增区域零命中，未重新引入任何已清理词。

四、修改段落抽查：累计十二处写后读确认，覆盖口径说明段、bin 块、ap 与 ate 区域、chip 与 common 区域、doc 至 wlanif 加三块区域、包层图十个型号行、3.5.8 四段全文、4.5.8 头部与首末段、导读两句、修订登记本体，以及总图末行接反查索引、4.5.8 末段接下一节共两处边界衔接；各处上下文衔接自然，无断裂、无重复、无遗留旧形态文字。
