# 仓库目录档案 03：package/mtk/drivers/

## 1. 文件头

**性质**：本册是 package/mtk/drivers/（MTK 私有驱动栈的包层，WiFi 驱动与 warp 加速等构建包所在）的目录档案第一轮。本轮交付：drivers 总图骨架（五个包的第一层与包层直接成员）＋两个小包全量＋warp 三副本做透（全量清单＋两两 diff 对照）。读者是不带任何上下文的人：看完骨架知道 drivers 由什么组成，看完 warp 节知道三个副本在哪、各有什么、内容差在哪。

**范围声明**：
- 只测结构本体：目录树、文件清单（名称＋字节数＋mtime）、目录/文件计数、diff 对照结果。
- 不读 package/mtk/drivers/ 下任何文件的正文，不登记文件行数，不做内容判断。
- 不做 rz 标记扫描（修改痕迹另有登记处）。
- 不做编译归属/编译面分析（内容层不归本册）。

**基准日期**：2026 年 08 月 23 日（当次 date 实测输出：`2026年 08月 23日 星期日 22:05:56 CST`）。文中全部 mtime 均为截至该日快照，仅表明时点，不作论证依据；ls -l 对六个月内的 mtime 省略年份，本册按其原样登记（如 `6月 28 23:01`，年份即基准年 2026）。

**口径声明**：
- 测绘方式：逐层 `ls -l <路径> | cat -n` 全量输出，一层看完再进下一层；规模统计用 `find <路径> … | wc -l` 纯计数；镜像对照用 `diff -rq <路径A> <路径B>` 全量输出。禁止人工逐行点数，全部计数来自工具序号（cat -n 末行序号减 1）或 wc -l。
- 目录节点：名称一行；目录自身的字节数无意义，不登记。
- 文件条目：名称＋字节数＋mtime，从当次 ls -l 输出逐字复制。
- 隐藏文件：ls -l 默认不显示，凡涉及可能含隐藏文件的目录（本册实证为 warp 的 bin/），以 `ls -la` 补测；find -type f 计数含隐藏文件，与 ls -l 清单条目数不等时以 find 为准并注明原因。
- 同名/多副本现象：就地标注现象与另一处位置，只记现象不分析；warp 三副本的异同以第 4.4 节 diff 对照结果为准。
- 负结论（"不存在/没有"类）：换至少一条路径再验一次后才允许写下。

**深度分档声明**：
- 本体全量档（名称＋字节数＋mtime 全登记）：wifi-profile、mt_wifi_cmn 两小包；warp 三副本（package/mtk/drivers/warp/、mt_wifi7/src/warp_driver/warp/、mt_hwifi/src/warp_driver/warp/）。
- 骨架档（第一层成员＋包层直接成员登记，不进更深层）：drivers 总树（五个包的第一层与包层）；mt_wifi7/src 与 mt_hwifi/src 只列第一层块目录名，标"后续轮次填充"。（2026-08-24 第二轮更新：双树 src 中 bin、wlan_hwifi、mt_wifi_ap 三块的占行已由第 5 节全量登记取代，占行待填充者仅余 mt_wifi 块。）
- 未深入档（只占行、不作内部声称）：mt_hwifi/files/ 下 10 个"型号-日期"目录的内部；双树 src 中除 warp_driver 外全部块的内部。（2026-08-24 第二轮更新：其中 mt_wifi7/src 的 bin、wlan_hwifi、mt_wifi_ap 三块与 mt_hwifi/files 型号目录已升为全量档，见第 5 节；未深入档现余 mt_wifi 块。）

**形态参照指引**：本册节结构与树的画法学自同库已验收的 `tmp/ai-sessions/仓库目录档案/01-target.md` 与 `02-package.md`（文件头/总树/分节/自我声明的骨架，分支线 │ ├─ └─ 完整、条目行格式统一的画法，口径声明与计数核对的写法）。注：tmp/ 下文件非永久保留物，此路径仅作线索使用。

## 2. drivers 总树节

当次证据：`ls -l package/mtk/drivers | cat -n`（2026-08-23）。第一层成员共 5 个，全部为包目录，无直接文件、无隐藏条目（`find package/mtk/drivers -maxdepth 1 -type d | wc -l`＝6 含 drivers 自身，即第一层恰为下述 5 个目录，find 不隐藏点开头条目，两条路径互证）。

```
package/mtk/drivers/
├── mt_wifi7/       第一层目录——WiFi 驱动独立树之一；包层见第 2.1 节，src 骨架占行
├── mt_hwifi/       第一层目录——WiFi 驱动独立树之二，src 与 mt_wifi7/src 目录结构同构、存在少量内容差异文件（整体对照见第 4.4 节末段）；包层见第 2.2 节，src 骨架占行
├── mt_wifi_cmn/    第一层目录——两树共用小包；全量测绘见第 3.2 节
├── warp/           第一层目录——warp 独立包，warp 三副本之一；全量测绘见第 4.1 节
└── wifi-profile/   第一层目录——WiFi profile 小包；全量测绘见第 3.1 节
```

规模统计（当次 find 实测）：

| 包 | 子目录数（不含自身） | 文件数 |
|---|---|---|
| mt_wifi7 | 181 | 1379 |
| mt_hwifi | 191 | 1412 |
| wifi-profile | 6 | 38 |
| warp | 14 | 115 |
| mt_wifi_cmn | 2 | 5 |
| **五包合计（含各包自身）** | **399** | **2949** |

计数核对：五包子树各自 `find <包> -mindepth 1 -type d | wc -l` 分项和 181＋191＋6＋14＋2＝394，加五个包目录自身 5 个＝399，与 `find package/mtk/drivers -mindepth 1 -type d | wc -l`＝399 一致（该口径含五个包自身、不含 drivers 自身；含 drivers 自身则为 400）。文件分项和 1379＋1412＋38＋115＋5＝2949 与 `find package/mtk/drivers -type f | wc -l`＝2949 一致。

### 2.1 mt_wifi7/ 包层

当次证据：`ls -l package/mtk/drivers/mt_wifi7 | cat -n`（2026-08-23）。包层成员共 7 个：直接文件 4 个＋子目录 3 个。

```
package/mtk/drivers/mt_wifi7/
├── auto_build_kernel_5.x.sh  文件 1609 字节 mtime 6月 28 23:01（可执行）
├── config.in                 文件 30843 字节 mtime 6月 28 23:01
├── files/                    目录占行不进内部（8 文件 0 子目录，清单如下）
├── Makefile                  文件 16979 字节 mtime 6月 28 23:01
├── make-l1profile.py         文件 3857 字节 mtime 6月 28 23:01（可执行）
├── patches/                  目录占行不进内部（3 文件 0 子目录，清单如下）
└── src/                      目录占行——骨架见第 2.3 节（178 子目录 1364 文件）
```

files/ 清单（当次证据：`ls -l …/mt_wifi7/files | cat -n`；`find files patches -type f | wc -l` 合计 11 复核）：

```
package/mtk/drivers/mt_wifi7/files/
├── wifi_e2p.init             文件 2821 字节 mtime 7月 1 12:06
├── wifi_e2p_sdb.init         文件 2198 字节 mtime 6月 28 23:01
├── wifi_fw_path.init         文件 117 字节 mtime 6月 28 23:01
├── wifi-launch_testmode.sh   文件 410 字节 mtime 6月 28 23:01
├── wifi_msp.init             文件 200 字节 mtime 6月 28 23:01
├── wifi-select_sku.sh        文件 1650 字节 mtime 6月 28 23:01
├── wifi_testmode.init        文件 2663 字节 mtime 6月 28 23:01
└── wifi-testmode.sh          文件 871 字节 mtime 6月 28 23:01
```

patches/ 清单（当次证据同上命令输出后半段）：

```
package/mtk/drivers/mt_wifi7/patches/
├── 970-fix-linux-6.6-fortify-warnings.patch  文件 27512 字节 mtime 6月 28 23:01
├── 971-fix-gpl-symbol-ktime-get.patch        文件 7505 字节 mtime 6月 28 23:01
└── 972-fix-PeerProbeReqSanity.patch          文件 2018 字节 mtime 6月 28 23:01
```

### 2.2 mt_hwifi/ 包层

当次证据：`ls -l package/mtk/drivers/mt_hwifi | cat -n`（2026-08-23）。包层成员共 5 个：直接文件 2 个＋子目录 3 个。

```
package/mtk/drivers/mt_hwifi/
├── config.in                 文件 5105 字节 mtime 6月 28 23:01
├── files/                    目录占行不进内部（10 子目录 45 文件，子目录名单如下）
├── Makefile                  文件 38590 字节 mtime 8月 5 00:31
├── patches/                  目录占行不进内部（1 文件，清单如下）
└── src/                      目录占行——骨架见第 2.3 节（178 子目录 1364 文件）
```

files/ 的 10 个子目录名（当次证据：`ls -l …/mt_hwifi/files | cat -n`，全部为目录、无直接文件，命名形态为"型号-日期"；内部不进）：BE14000-20251226、BE14000-20260311、BE19000-20251226、BE19000-20260311、BE3600-20251226、BE3600-20260311、BE5040-20250423、BE5040-20251225、BE5040-20260310、BE7200-20260310。

patches/ 清单（当次证据：`ls -l …/mt_hwifi/patches | cat -n`）：

```
package/mtk/drivers/mt_hwifi/patches/
└── 010-fix-fortify-mcu-wm-restart.patch  文件 429 字节 mtime 6月 28 23:01
```

### 2.3 双树 src 骨架（bin、wlan_hwifi、mt_wifi_ap 三块已于第二轮进入，见第 5 节；mt_wifi 块待后续轮次）

当次证据：`ls -l …/src | cat -n` 各一次（2026-08-23）。两树 src 第一层块目录完全同名同序，均 5 个块、无直接文件：

```
<包>/src/                       （mt_wifi7 与 mt_hwifi 同构占行）
├── bin/                        块目录——第二轮全量档，见第 5.2 节
├── mt_wifi/                    块目录——后续轮次填充
├── mt_wifi_ap/                 块目录——第二轮全量档，见第 5.4 节
├── warp_driver/                块目录——mt_wifi7 侧第一轮已做透（见第 4.2 节）；mt_hwifi 侧见第 4.3 节
└── wlan_hwifi/                 块目录——第二轮全量档，见第 5.3 节
```

规模统计（当次 find 实测）：mt_wifi7/src 全树 1364 文件／178 子目录（不含 src 自身）；mt_hwifi/src 同为 1364 文件／178 子目录。两树规模逐项相等，目录结构同构（`diff -rq` 整体对照零 Only in 行）；内容差异共 18 个文件，块级分解见第 4.4 节末段。第一轮本册不进块内部（warp_driver 除外）；bin、wlan_hwifi、mt_wifi_ap 三块已于第二轮进入并升为全量档（见第 5 节）。

### 2.4 drivers 全目录骨架树

当次证据：`find package/mtk/drivers -type d | wc -l`＝400（含 drivers 自身，2026-08-24），分块计数 `find <包> -type d | wc -l`——mt_wifi7 182、mt_hwifi 192、wifi-profile 7、warp 15、mt_wifi_cmn 3，分项和 399 加 drivers 自身＝400 闭合；mt_wifi 块 `find …/src/mt_wifi -type d | wc -l` 双树各 136 含自身、`find … -type f | wc -l`＝984。

**树的口径**：全部目录节点入树（每行恰一个节点，含根行共 222 行）；文件不进树，文件详情在各分节；节点只带状态标注＋落章指针（形态学 01-target.md 第 2、3 节的"未探索"式标注）。唯一折叠：mt_hwifi/src 子树（内部 178 节点）按其 src 占位行一行带过——双树同构已由 diff 定案，不重复 179 行画一遍。对账公式：树上节点 221（不含根行）＋折叠 178＝399＝drivers 全树目录数（不含 drivers 自身）；含根行 222 与 find 400 对应。树内子目录按字母序排列（与各分节 ls 清单一致），非 find 遍历序。

```
package/mtk/drivers/
├── mt_wifi7/                                   包——包层成员清单见 2.1 节
│   ├── files/                                  已全量（8 文件清单见 2.1 节）
│   ├── patches/                                已全量（3 文件清单见 2.1 节）
│   └── src/                                    五块骨架见 2.3 节——全目录自下行起展开
│       ├── bin/                                已全量块——107 文件逐条见 5.2 节
│       │   ├── mt7990/
│       │   │   ├── mobile/
│       │   │   └── rebb/
│       │   │       ├── 2adie_triband/
│       │   │       └── ccn34/
│       │   └── mt7992/
│       │       └── rebb/
│       │           └── ccn34/
│       ├── mt_wifi/                            待填充——目录骨架如画，文件级第三轮填充（内含 135 子目录／984 文件）
│       │   ├── ap/
│       │   ├── ate/
│       │   │   ├── include/
│       │   │   ├── mt_mac/
│       │   │   └── wlan_service/
│       │   │       ├── agent/
│       │   │       ├── glue/
│       │   │       │   ├── hal/
│       │   │       │   │   ├── include/
│       │   │       │   │   └── logan/
│       │   │       │   └── osal/
│       │   │       │       ├── include/
│       │   │       │       └── logan/
│       │   │       ├── include/
│       │   │       └── service/
│       │   │           └── include/
│       │   ├── chip/
│       │   │   ├── mac_mt/
│       │   │   ├── mcu/
│       │   │   ├── mt7990/
│       │   │   └── mt7992/
│       │   ├── common/
│       │   │   ├── bss_mngr/
│       │   │   ├── dbg_txcmd/
│       │   │   │   └── include/
│       │   │   ├── fsm/
│       │   │   ├── mgmt/
│       │   │   ├── performance/
│       │   │   └── security/
│       │   │       ├── pmf/
│       │   │       └── wpa3/
│       │   ├── doc/
│       │   ├── dvt/
│       │   │   └── include/
│       │   ├── feature/
│       │   │   ├── band_steering/
│       │   │   ├── cosr/
│       │   │   ├── ft/
│       │   │   ├── ftm/
│       │   │   ├── hs_r2/
│       │   │   ├── igmp/
│       │   │   ├── map/
│       │   │   ├── mbss_11v/
│       │   │   ├── mbo/
│       │   │   ├── mlr/
│       │   │   ├── mwds/
│       │   │   ├── oce/
│       │   │   ├── ps/
│       │   │   ├── red/
│       │   │   ├── rrm/
│       │   │   ├── t2lm/
│       │   │   ├── txbf/
│       │   │   ├── twt/
│       │   │   ├── vow/
│       │   │   ├── whc/
│       │   │   ├── wapp/
│       │   │   └── wps/
│       │   ├── hif/
│       │   ├── hw_ctrl/
│       │   │   ├── hdev/
│       │   │   ├── phy/
│       │   │   │   ├── phystate/
│       │   │   │   ├── rate_ctrl/
│       │   │   │   └── txpwr/
│       │   │   │       └── sku_tables/
│       │   │   └── ser_mngr/
│       │   ├── include/
│       │   │   ├── ap/
│       │   │   ├── chip/
│       │   │   │   ├── mac_mt/
│       │   │   │   │   ├── bmac/
│       │   │   │   │   ├── dmac/
│       │   │   │   │   └── fmac/
│       │   │   │   ├── mt7990_coda/
│       │   │   │   └── mt7992_coda/
│       │   │   ├── common/
│       │   │   │   ├── fsm/
│       │   │   │   ├── iface/
│       │   │   │   ├── mgmt/
│       │   │   │   └── security/
│       │   │   ├── dvt/
│       │   │   │   └── verification/
│       │   │   ├── feature/
│       │   │   │   ├── band_steering/
│       │   │   │   ├── cosr/
│       │   │   │   ├── ft/
│       │   │   │   ├── ftm/
│       │   │   │   ├── igmp/
│       │   │   │   ├── mbss_11v/
│       │   │   │   ├── mlr/
│       │   │   │   ├── red/
│       │   │   │   ├── t2lm/
│       │   │   │   ├── twt/
│       │   │   │   ├── txbf/
│       │   │   │   ├── wapp/
│       │   │   │   └── wps/
│       │   │   ├── hif/
│       │   │   ├── hw_ctrl/
│       │   │   │   ├── eeprom/
│       │   │   │   ├── hdev/
│       │   │   │   ├── mcu_hdr/
│       │   │   │   ├── phy/
│       │   │   │   │   └── txpwr/
│       │   │   │   ├── phystate/
│       │   │   │   └── rate_ctrl/
│       │   │   ├── mcu/
│       │   │   ├── os/
│       │   │   │   └── cfg80211/
│       │   │   ├── protocol/
│       │   │   ├── sniffer/
│       │   │   ├── sta/
│       │   │   └── wlanif/
│       │   ├── license/
│       │   ├── mk/
│       │   │   ├── config/
│       │   │   └── obj/
│       │   ├── os/
│       │   │   └── linux/
│       │   │       ├── cfg80211/
│       │   │       └── plug_in/
│       │   │           ├── whnat/
│       │   │           └── warp_proxy/
│       │   │               └── chips/
│       │   ├── profiles/
│       │   │   ├── mt7990/
│       │   │   └── mt7992/
│       │   ├── protocol/
│       │   │   ├── ac/
│       │   │   ├── ax/
│       │   │   ├── be/
│       │   │   └── leagcy/
│       │   ├── sta/
│       │   ├── tools/
│       │   │   └── fw_parser/
│       │   └── wlanif/
│       ├── mt_wifi_ap/                         已全量块——单 Makefile 见 5.4 节
│       ├── warp_driver/                        已做透——113 文件逐条见 4.2 节
│       │   └── warp/
│       │       ├── bin/
│       │       ├── mcu/
│       │       ├── regs/
│       │       │   ├── coda/
│       │       │   │   ├── reg_v2/
│       │       │   │   └── reg_v2_3/
│       │       │   ├── reg_v1/
│       │       │   ├── reg_v2/
│       │       │   ├── reg_v3/
│       │       │   ├── reg_v3_1/
│       │       │   └── reg_v3_2/
│       │       ├── tools/
│       │       └── warp_platform/
│       └── wlan_hwifi/                         已全量块——159 文件逐条见 5.3 节
│           ├── bus/
│           ├── chips/
│           │   ├── mt7990/
│           │   └── mt7992/
│           ├── doc/
│           ├── firmware/
│           ├── interface/
│           ├── mcu/
│           ├── scripts/
│           │   └── hwifi.package/
│           └── tools/
│               ├── colgin/
│               │   └── wlan_hwifi/
│               ├── mt7915_coda/
│               ├── mt7990_coda/
│               └── mt7992_coda/
├── mt_hwifi/                                   包——包层成员清单见 2.2 节
│   ├── files/                                  十型号目录已全量——45 文件逐条见 5.5 节
│   │   ├── BE14000-20251226/
│   │   ├── BE14000-20260311/
│   │   ├── BE19000-20251226/
│   │   ├── BE19000-20260311/
│   │   ├── BE3600-20251226/
│   │   ├── BE3600-20260311/
│   │   ├── BE5040-20250423/
│   │   ├── BE5040-20251225/
│   │   ├── BE5040-20260310/
│   │   └── BE7200-20260310/
│   ├── patches/                                已全量（1 文件清单见 2.2 节）
│   └── src/                                    目录结构与 mt_wifi7/src 同构（diff -rq 实测零 Only in），内部折叠不展开；块级内容对照见 4.4 节末段与第 5 节
├── wifi-profile/                               已全量——38 文件逐条见 3.1 节
│   └── files/
│       ├── common/
│       ├── mt7990/
│       ├── mt7992/
│       │   └── BE3600SBD/
│       └── mt7993/
├── warp/                                       独立包已做透——115 文件逐条见 4.1 节
│   └── src/
│       ├── bin/
│       ├── mcu/
│       ├── regs/
│       │   ├── coda/
│       │   │   ├── reg_v2/
│       │   │   └── reg_v2_3/
│       │   ├── reg_v1/
│       │   ├── reg_v2/
│       │   ├── reg_v3/
│       │   ├── reg_v3_1/
│       │   └── reg_v3_2/
│       ├── tools/
│       └── warp_platform/
└── mt_wifi_cmn/                                已全量——5 文件逐条见 3.2 节
    ├── patches/
    └── src/
```

计数核对（树上节点数）：drivers 根 1；mt_wifi7 子树 182（包自身 1＋files 1＋patches 1＋src 1＋bin 子树 9＋mt_wifi 子树 136＋mt_wifi_ap 1＋warp_driver 子树 15＋wlan_hwifi 子树 17）；mt_hwifi 包层 13（files 11＋patches 1＋src 占位 1）；wifi-profile 7；warp 15；mt_wifi_cmn 3；合计 222 行＝根行 1＋节点行 221。对账公式：节点 221＋折叠的 mt_hwifi/src 内部 178＝399＝`find package/mtk/drivers -mindepth 1 -type d | wc -l`＝399（不含 drivers 自身，当次实测）；含根行 222 与 `find … -type d | wc -l`＝400 对应。

## 3. 小包节

### 3.1 wifi-profile/ 全量

当次证据：`ls -l package/mtk/drivers/wifi-profile | cat -n` 及逐层 `ls -l` 各一次（2026-08-23）。包层成员 2 个：直接文件 1 个＋子目录 1 个。规模统计（当次 find）：6 子目录（不含自身）／38 文件。

```
package/mtk/drivers/wifi-profile/
├── files/                          目录——展开如下
│   ├── common/
│   │   ├── mtwifi.lua              文件 16791 字节 mtime 6月 28 23:01（可执行）
│   │   ├── quick_setting.lua       文件 47123 字节 mtime 6月 28 23:01（可执行）
│   │   └── wifi_jedi               文件 5892 字节 mtime 6月 28 23:01（可执行）
│   ├── mt7990/
│   │   ├── l1profile.dat           文件 1448 字节 mtime 6月 28 23:01
│   │   ├── mt7990.1.dat            文件 285 字节 mtime 6月 28 23:01
│   │   ├── mt7990.b0.dat           文件 6796 字节 mtime 6月 28 23:01
│   │   ├── mt7990.b1.5g.dat        文件 6409 字节 mtime 6月 28 23:01
│   │   ├── mt7990.b1.dat           文件 6737 字节 mtime 6月 28 23:01
│   │   ├── mt7990.b2.5g.dat        文件 6425 字节 mtime 6月 28 23:01
│   │   ├── mt7990.b2.dat           文件 6842 字节 mtime 6月 28 23:01
│   │   ├── mt7990-sku-bf.dat       文件 4456 字节 mtime 6月 28 23:01
│   │   └── mt7990-sku.dat          文件 8673 字节 mtime 6月 28 23:01
│   ├── mt7992/
│   │   ├── BE3600SBD/              目录——展开如下
│   │   │   ├── l1profile.dat       文件 577 字节 mtime 6月 28 23:01
│   │   │   ├── mt7992.1_1.dat      文件 215 字节 mtime 6月 28 23:01
│   │   │   ├── mt7992.1_2.dat      文件 215 字节 mtime 6月 28 23:01
│   │   │   ├── mt7992.1_3.dat      文件 215 字节 mtime 6月 28 23:01
│   │   │   ├── mt7992.b0.2g.dat    文件 6788 字节 mtime 6月 28 23:01
│   │   │   ├── mt7992.b0.5g.dat    文件 6714 字节 mtime 6月 28 23:01
│   │   │   ├── mt7992.b1.5g.dat    文件 6699 字节 mtime 6月 28 23:01
│   │   │   ├── mt7992.b1.6g.dat    文件 6799 字节 mtime 6月 28 23:01
│   │   │   ├── mt7992-sku-bf.dat   文件 944 字节 mtime 6月 28 23:01
│   │   │   └── mt7992-sku.dat      文件 8237 字节 mtime 6月 28 23:01
│   │   ├── l1profile.dat           文件 668 字节 mtime 6月 28 23:01
│   │   ├── mt7992.1.dat            文件 249 字节 mtime 6月 28 23:01
│   │   ├── mt7992.b0.dat           文件 6909 字节 mtime 7月 1 12:12
│   │   ├── mt7992.b1.dat           文件 6805 字节 mtime 7月 1 12:12
│   │   ├── mt7992-sku-bf.dat       文件 944 字节 mtime 6月 28 23:01
│   │   └── mt7992-sku.dat          文件 8237 字节 mtime 6月 28 23:01
│   └── mt7993/
│       ├── l1profile.dat           文件 577 字节 mtime 6月 28 23:01
│       ├── mt7993.1.dat            文件 254 字节 mtime 6月 28 23:01
│       ├── mt7993.b0.dat           文件 6745 字节 mtime 6月 28 23:01
│       ├── mt7993.b1.dat           文件 6814 字节 mtime 6月 28 23:01
│       ├── mt7993.b2.dat           文件 6959 字节 mtime 6月 28 23:01
│       ├── mt7993-sku-bf.dat       文件 944 字节 mtime 6月 28 23:01
│       ├── mt7993-sku.dat          文件 8237 字节 mtime 6月 28 23:01
│       ├── mt7993.slt.b0.dat       文件 5758 字节 mtime 6月 28 23:01
│       └── mt7993.slt.b1.dat       文件 5757 字节 mtime 6月 28 23:01
└── Makefile                        文件 6039 字节 mtime 6月 28 23:01
```

计数核对：逐层清单条目合计——common 3＋mt7990 9＋mt7992 层 6＋BE3600SBD 10＋mt7993 9＋包层 Makefile 1＝38，与 `find wifi-profile -type f | wc -l`＝38 一致；子目录 files、common、mt7990、mt7992、BE3600SBD、mt7993 共 6 个，与 find 计数 6 一致。同名文件现象（只记现象）：mt7992-sku-bf.dat 与 mt7992-sku.dat 同时存在于 mt7992/ 层与 BE3600SBD/ 子目录（字节数相同，内容未比对）；l1profile.dat 在 common 外三个芯片目录各一份（1448／668／577 字节各不同）。

### 3.2 mt_wifi_cmn/ 全量

当次证据：`ls -l package/mtk/drivers/mt_wifi_cmn | cat -n` 及子目录 `ls -l | cat -n`（2026-08-23）。包层成员 3 个：直接文件 1 个＋子目录 2 个。规模统计（当次 find）：2 子目录／5 文件。

```
package/mtk/drivers/mt_wifi_cmn/
├── Makefile                                文件 1339 字节 mtime 6月 28 23:01
├── patches/
│   └── 001-add-ktime-get-real-ts64-wrapper.patch  文件 1144 字节 mtime 6月 28 23:01
└── src/
    ├── Makefile                            文件 55 字节 mtime 6月 28 23:01
    ├── mt_linux.c                          文件 10296 字节 mtime 6月 28 23:01
    └── mt_linux.h                          文件 7213 字节 mtime 6月 28 23:01
```

计数核对：清单条目 1＋1＋3＝5，与 `find mt_wifi_cmn -type f | wc -l`＝5 一致；子目录 2 个与 find 计数一致。

## 4. warp 三副本节

**三副本位置总览**（warp 驱动源码在 drivers 下存在三处完整副本，本册全部做透）：

| 副本 | 路径 | 层级说明 |
|---|---|---|
| 副本 a | package/mtk/drivers/warp/ | 独立包（包层含 config.in 与 Makefile，驱动源码在其 src/ 下） |
| 副本 b | package/mtk/drivers/mt_wifi7/src/warp_driver/warp/ | mt_wifi7 树内嵌（warp_driver/ 下仅 warp/ 一个子目录、无直接文件） |
| 副本 c | package/mtk/drivers/mt_hwifi/src/warp_driver/warp/ | mt_hwifi 树内嵌（层级同副本 b） |

规模统计（当次 find 实测）：副本 a 全树 115 文件／14 子目录（不含自身；含自身 15）；副本 b 全树 113 文件／14 子目录——比副本 a 恰少其包层 config.in 与 Makefile 两文件，src/ 子树与两内嵌副本文件数一一对应。三副本两两 diff 结果见第 4.4 节：目录结构完全一致（零 Only in 行），内容差异集中在少数文件。

### 4.1 副本 a：独立包 warp/

当次证据：`ls -l package/mtk/drivers/warp | cat -n` 及逐层 `ls -l`／`ls -la`（bin/ 用后者）各一次（2026-08-23）。包层成员 3 个：直接文件 2 个＋子目录 1 个。

```
package/mtk/drivers/warp/
├── config.in                      文件 1759 字节 mtime 6月 28 23:01
├── Makefile                       文件 2103 字节 mtime 8月 5 00:31
└── src/                           目录——展开如下
    ├── bin/                       目录——展开见下
    ├── mcu/                       目录——展开见下
    ├── regs/                      目录——展开见下
    ├── tools/                     目录——展开见下
    ├── warp_platform/             目录——展开见下
    ├── Makefile                   文件 4183 字节 mtime 8月 5 00:48
    ├── warp.h                     文件 4917 字节 mtime 8月 5 00:48
    ├── warp_bm.h                  文件 3393 字节 mtime 8月 5 00:48
    ├── warp_bus.c                 文件 3522 字节 mtime 8月 5 00:48
    ├── warp_bus.h                 文件 2177 字节 mtime 8月 5 00:48
    ├── warp_cfg.h                 文件 4736 字节 mtime 8月 5 00:48
    ├── warp_dbg.c                 文件 3334 字节 mtime 8月 5 00:48
    ├── warp_dbg.h                 文件 845 字节 mtime 8月 5 00:48
    ├── warp_hw.h                  文件 10234 字节 mtime 8月 5 00:48
    ├── warp_info.h                文件 1102 字节 mtime 8月 5 00:48
    ├── warp_link_list.h           文件 3424 字节 mtime 8月 5 00:48
    ├── warp_main.c                文件 40390 字节 mtime 8月 5 00:48
    ├── warp_meminfo_list.h        文件 10138 字节 mtime 8月 5 00:48
    ├── warp_muldf.c               文件 898 字节 mtime 8月 5 00:48
    ├── warp_muldf.h               文件 2401 字节 mtime 8月 5 00:48
    ├── warp_platform.h            文件 1109 字节 mtime 8月 5 00:48
    ├── warp_proc.c                文件 50115 字节 mtime 8月 5 00:48
    ├── warp_rx_bm.c               文件 31287 字节 mtime 8月 5 00:48
    ├── warp_rx_page_bm.c          文件 7546 字节 mtime 8月 5 00:48
    ├── warp_rx_tkid.c             文件 2963 字节 mtime 8月 5 00:48
    ├── warp_rx_tkid.h             文件 800 字节 mtime 8月 5 00:48
    ├── warp_ser.c                 文件 10969 字节 mtime 8月 5 00:48
    ├── warp_tx_bm.c               文件 26484 字节 mtime 8月 5 00:48
    ├── warp_tx_bm_v2.c            文件 6387 字节 mtime 8月 5 00:48
    ├── warp_utility.c             文件 6487 字节 mtime 8月 5 00:48
    ├── warp_utility.h             文件 6187 字节 mtime 8月 5 00:48
    ├── warp_wifi.c                文件 2651 字节 mtime 8月 5 00:48
    ├── warp_wifi.h                文件 6185 字节 mtime 8月 5 00:48
    ├── wdma.c                     文件 12236 字节 mtime 8月 5 00:48
    ├── wdma.h                     文件 2983 字节 mtime 8月 5 00:48
    ├── wed.c                      文件 52208 字节 mtime 8月 5 00:48
    └── wed.h                      文件 10870 字节 mtime 8月 5 00:48
```

src/ 第一层计数核对：条目 37＝子目录 5＋直接文件 32，与 `find src -maxdepth 1 -type f | wc -l`＝32 一致。

```
package/mtk/drivers/warp/src/bin/        （ls -la 实测，含隐藏文件）
├── 7988_WOCPU0_RAM_CODE_release.bin     文件 108952 字节 mtime 8月 5 00:47
├── 7988_WOCPU1_RAM_CODE_release.bin     文件 109144 字节 mtime 8月 5 00:47
├── 7988_WOCPU2_RAM_CODE_release.bin     文件 109144 字节 mtime 8月 5 00:47
└── .dummy                               文件 0 字节 mtime 8月 5 00:47（隐藏文件，ls -l 不显示）
```

```
package/mtk/drivers/warp/src/mcu/
├── warp_ccif.c                          文件 4357 字节 mtime 8月 5 00:47
├── warp_ccif.h                          文件 969 字节 mtime 8月 5 00:47
├── warp_cmd.c                           文件 2544 字节 mtime 8月 5 00:47
├── warp_cmd.h                           文件 2705 字节 mtime 8月 5 00:47
├── warp_evt.c                           文件 7600 字节 mtime 8月 5 00:47
├── warp_evt.h                           文件 1486 字节 mtime 8月 5 00:47
├── warp_fwdl.c                          文件 15517 字节 mtime 8月 5 00:47
├── warp_fwdl.h                          文件 2481 字节 mtime 8月 5 00:47
├── warp_msg.c                           文件 20033 字节 mtime 8月 5 00:47
├── warp_msg.h                           文件 3176 字节 mtime 8月 5 00:47
├── warp_wo.c                            文件 22155 字节 mtime 8月 5 00:47
├── warp_wo.h                            文件 2448 字节 mtime 8月 5 00:47
├── warp_woctrl.c                        文件 12818 字节 mtime 8月 5 00:47（可执行）
├── warp_woctrl.h                        文件 1021 字节 mtime 8月 5 00:47
├── warp_woif.c                          文件 884 字节 mtime 8月 5 00:47
└── warp_woif.h                          文件 6643 字节 mtime 8月 5 00:47
```

```
package/mtk/drivers/warp/src/regs/
├── coda/
│   ├── reg_v2/
│   │   ├── wox_mcu_cfg_hs.h             文件 9640 字节 mtime 8月 5 00:47
│   │   └── wox_mcu_cfg_ls.h             文件 56664 字节 mtime 8月 5 00:47
│   ├── reg_v2_3/
│   │   ├── wox_mcu_cfg_hs.h             文件 8056 字节 mtime 8月 5 00:47
│   │   └── wox_mcu_cfg_ls.h             文件 58264 字节 mtime 8月 5 00:47
│   ├── wdma_hw.h                        文件 12230 字节 mtime 8月 5 00:48
│   ├── wed_hw.h                         文件 92549 字节 mtime 8月 5 00:48
│   └── wox_ap2wo_mcu_ccif4.h            文件 20010 字节 mtime 8月 5 00:48
├── reg_v1/
│   ├── warp_hw_mtk.c                    文件 2705 字节 mtime 8月 5 00:48
│   ├── warp_hw_mtk.h                    文件 870 字节 mtime 8月 5 00:48
│   ├── warp_hw_v1.c                     文件 52754 字节 mtime 8月 5 00:48
│   ├── warp_mt7622.c                    文件 2192 字节 mtime 8月 5 00:48
│   ├── wdma_hw.h                        文件 5184 字节 mtime 8月 5 00:48
│   └── wed_hw.h                         文件 25692 字节 mtime 8月 5 00:48
├── reg_v2/
│   ├── warp_hw_ccif.c                   文件 4412 字节 mtime 8月 5 00:48
│   ├── warp_hw_v2.c                     文件 134463 字节 mtime 8月 5 00:48
│   ├── warp_mt6890.c                    文件 10250 字节 mtime 8月 5 00:48
│   ├── warp_mt6990.c                    文件 14253 字节 mtime 8月 5 00:48
│   ├── warp_mt7981.c                    文件 11016 字节 mtime 8月 5 00:48
│   └── warp_mt7986.c                    文件 12206 字节 mtime 8月 5 00:48
├── reg_v3/
│   ├── coda.sh                          文件 3991 字节 mtime 8月 5 00:48（可执行）
│   ├── pao_hw.c                         文件 20736 字节 mtime 8月 5 00:48
│   ├── pao_hw.h                         文件 381688 字节 mtime 8月 5 00:48
│   ├── txbm_hw.c                        文件 10955 字节 mtime 8月 5 00:48
│   ├── txbm_hw_v2.c                     文件 3495 字节 mtime 8月 5 00:48
│   ├── warp_hw.c                        文件 190470 字节 mtime 8月 5 00:48
│   ├── warp_hw_ccif.c                   文件 4452 字节 mtime 8月 5 00:48
│   ├── warp_mt7988.c                    文件 10730 字节 mtime 8月 5 00:48
│   ├── wdma_hw.h                        文件 112028 字节 mtime 8月 5 00:48
│   ├── wed_hw.h                         文件 366505 字节 mtime 8月 5 00:48
│   ├── wox_ap2wo_mcu_ccif4.h            文件 23350 字节 mtime 8月 5 00:48
│   ├── wox_mcu_cfg_hs.h                 文件 9401 字节 mtime 8月 5 00:48
│   └── wox_mcu_cfg_ls.h                 文件 73064 字节 mtime 8月 5 00:48
├── reg_v3_1/
│   ├── coda.sh                          文件 2171 字节 mtime 8月 5 00:48（可执行）
│   ├── pao_hw.c                         文件 4873 字节 mtime 8月 5 00:48
│   ├── pao_hw.h                         文件 50074 字节 mtime 8月 5 00:48
│   ├── txbm_hw_v2.c                     文件 3359 字节 mtime 8月 5 00:48
│   ├── warp_hw.c                        文件 139934 字节 mtime 8月 5 00:48
│   ├── warp_mt7987.c                    文件 4518 字节 mtime 8月 5 00:48
│   ├── wdma_hw.h                        文件 236562 字节 mtime 8月 5 00:48
│   └── wed_hw.h                         文件 791224 字节 mtime 8月 5 00:48
└── reg_v3_2/
    ├── coda.sh                          文件 6606 字节 mtime 8月 5 00:48
    ├── pao_hw.c                         文件 6415 字节 mtime 8月 5 00:48
    ├── pao_hw.h                         文件 59062 字节 mtime 8月 5 00:48
    ├── pcie_mac.h                       文件 2214873 字节 mtime 8月 5 00:48
    ├── txbm_hw_v2.c                     文件 3502 字节 mtime 8月 5 00:48
    ├── warp_hw.c                        文件 127163 字节 mtime 8月 5 00:48
    ├── warp_hw_ccif.c                   文件 4375 字节 mtime 8月 5 00:48
    ├── warp_mt6988.c                    文件 13354 字节 mtime 8月 5 00:48
    ├── wdma_hw.h                        文件 269823 字节 mtime 8月 5 00:48
    ├── wdma_netsys.h                    文件 1578 字节 mtime 8月 5 00:48
    ├── wdma_netsys3.c                   文件 24863 字节 mtime 8月 5 00:48
    ├── wdma_netsys6.c                   文件 11754 字节 mtime 8月 5 00:48
    ├── wed_hw.h                         文件 1078856 字节 mtime 8月 5 00:48
    ├── wox_ap2wo_mcu_ccif4.h            文件 18974 字节 mtime 8月 5 00:48
    ├── wox_mcu_cfg_hs.h                 文件 1859 字节 mtime 8月 5 00:48
    ├── wox_mcu_cfg_ls.h                 文件 47627 字节 mtime 8月 5 00:48
    └── wox_mcu_cfg_on.h                 文件 17264 字节 mtime 8月 5 00:48
```

```
package/mtk/drivers/warp/src/tools/
├── bin2h                                文件 21296 字节 mtime 8月 5 00:48（可执行）
└── bin2h.c                              文件 8028 字节 mtime 8月 5 00:48

package/mtk/drivers/warp/src/warp_platform/
├── warp_mtk.c                           文件 5818 字节 mtime 8月 5 00:48
└── warp_mtk.h                           文件 1495 字节 mtime 8月 5 00:48
```

全树计数核对：src 直接 32＋bin 4（含 .dummy）＋mcu 16＋regs 全树 57（coda 直接 3＋coda/reg_v2 2＋coda/reg_v2_3 2＋reg_v1 6＋reg_v2 6＋reg_v3 13＋reg_v3_1 8＋reg_v3_2 17）＋tools 2＋warp_platform 2＋包层 2（config.in、Makefile）＝115，与 `find warp -type f | wc -l`＝115 一致；子目录 14 个（不含自身）与 find 计数一致。regs 全树 57 由 `find regs -type f | wc -l` 单独实测吻合。

### 4.2 副本 b：mt_wifi7/src/warp_driver/warp/

当次证据：`ls -l …/mt_wifi7/src/warp_driver`、`ls -l …/warp_driver/warp` 及逐层 `ls -l`／`ls -la`（bin/ 用后者）各一次（2026-08-23）。warp_driver/ 层成员仅 1 个：子目录 warp/，无直接文件。规模统计（当次 find）：warp_driver 全树 113 文件／14 子目录。

```
package/mtk/drivers/mt_wifi7/src/warp_driver/
└── warp/                          目录——展开如下
    ├── bin/                       目录——展开见下
    ├── mcu/                       目录——展开见下
    ├── regs/                      目录——展开见下
    ├── tools/                     目录——展开见下
    ├── warp_platform/             目录——展开见下
    ├── Makefile                   文件 4183 字节 mtime 8月 5 00:31
    ├── warp.h                     文件 4917 字节 mtime 6月 28 23:01
    ├── warp_bm.h                  文件 3393 字节 mtime 6月 28 23:01
    ├── warp_bus.c                 文件 3522 字节 mtime 6月 28 23:01
    ├── warp_bus.h                 文件 2177 字节 mtime 6月 28 23:01
    ├── warp_cfg.h                 文件 4736 字节 mtime 6月 28 23:01
    ├── warp_dbg.c                 文件 3334 字节 mtime 6月 28 23:01
    ├── warp_dbg.h                 文件 845 字节 mtime 6月 28 23:01
    ├── warp_hw.h                  文件 10234 字节 mtime 6月 28 23:01
    ├── warp_info.h                文件 1102 字节 mtime 6月 28 23:01
    ├── warp_link_list.h           文件 3424 字节 mtime 6月 28 23:01
    ├── warp_main.c                文件 40390 字节 mtime 6月 28 23:01
    ├── warp_meminfo_list.h        文件 10138 字节 mtime 6月 28 23:01
    ├── warp_muldf.c               文件 898 字节 mtime 6月 28 23:01
    ├── warp_muldf.h               文件 2401 字节 mtime 6月 28 23:01
    ├── warp_platform.h            文件 1109 字节 mtime 6月 28 23:01
    ├── warp_proc.c                文件 50115 字节 mtime 8月 5 00:31
    ├── warp_rx_bm.c               文件 31287 字节 mtime 6月 28 23:01
    ├── warp_rx_page_bm.c          文件 7546 字节 mtime 6月 28 23:01
    ├── warp_rx_tkid.c             文件 2963 字节 mtime 6月 28 23:01
    ├── warp_rx_tkid.h             文件 800 字节 mtime 6月 28 23:01
    ├── warp_ser.c                 文件 10969 字节 mtime 8月 5 00:31
    ├── warp_tx_bm.c               文件 26484 字节 mtime 6月 28 23:01
    ├── warp_tx_bm_v2.c            文件 6387 字节 mtime 6月 28 23:01
    ├── warp_utility.c             文件 6487 字节 mtime 6月 28 23:01
    ├── warp_utility.h             文件 6187 字节 mtime 6月 28 23:01
    ├── warp_wifi.c                文件 2651 字节 mtime 6月 28 23:01
    ├── warp_wifi.h                文件 6185 字节 mtime 6月 28 23:01
    ├── wdma.c                     文件 12236 字节 mtime 6月 28 23:01
    ├── wdma.h                     文件 2983 字节 mtime 6月 28 23:01
    ├── wed.c                      文件 52208 字节 mtime 7月 1 17:26
    └── wed.h                      文件 10870 字节 mtime 6月 28 23:01
```

```
package/mtk/drivers/mt_wifi7/src/warp_driver/warp/bin/    （ls -la 实测，含隐藏文件）
├── 7988_WOCPU0_RAM_CODE_release.bin     文件 108952 字节 mtime 6月 28 23:01
├── 7988_WOCPU1_RAM_CODE_release.bin     文件 109144 字节 mtime 6月 28 23:01
├── 7988_WOCPU2_RAM_CODE_release.bin     文件 109144 字节 mtime 6月 28 23:01
└── .dummy                               文件 0 字节 mtime 6月 28 23:01（隐藏文件，ls -l 不显示）

package/mtk/drivers/mt_wifi7/src/warp_driver/warp/mcu/
├── warp_ccif.c                          文件 4357 字节 mtime 8月 5 00:51
├── warp_ccif.h                          文件 969 字节 mtime 6月 28 23:01
├── warp_cmd.c                           文件 2544 字节 mtime 8月 5 00:51
├── warp_cmd.h                           文件 2705 字节 mtime 6月 28 23:01
├── warp_evt.c                           文件 7600 字节 mtime 8月 5 00:51
├── warp_evt.h                           文件 1486 字节 mtime 6月 28 23:01
├── warp_fwdl.c                          文件 15517 字节 mtime 8月 5 00:51
├── warp_fwdl.h                          文件 2481 字节 mtime 6月 28 23:01
├── warp_msg.c                           文件 20033 字节 mtime 8月 5 00:51
├── warp_msg.h                           文件 3176 字节 mtime 6月 28 23:01
├── warp_wo.c                            文件 22155 字节 mtime 8月 5 00:51
├── warp_wo.h                            文件 2448 字节 mtime 6月 28 23:01
├── warp_woctrl.c                        文件 13513 字节 mtime 8月 5 00:51（可执行；字节数与副本 a 的 12818 不同——diff 确认内容差异，见第 4.4 节）
├── warp_woctrl.h                        文件 1021 字节 mtime 6月 28 23:01
├── warp_woif.c                          文件 884 字节 mtime 6月 28 23:01
└── warp_woif.h                          文件 6643 字节 mtime 6月 28 23:01

package/mtk/drivers/mt_wifi7/src/warp_driver/warp/regs/
├── coda/
│   ├── reg_v2/
│   │   ├── wox_mcu_cfg_hs.h             文件 9640 字节 mtime 6月 28 23:01
│   │   └── wox_mcu_cfg_ls.h             文件 56664 字节 mtime 6月 28 23:01
│   ├── reg_v2_3/
│   │   ├── wox_mcu_cfg_hs.h             文件 8056 字节 mtime 6月 28 23:01
│   │   └── wox_mcu_cfg_ls.h             文件 58264 字节 mtime 6月 28 23:01
│   ├── wdma_hw.h                        文件 12230 字节 mtime 6月 28 23:01
│   ├── wed_hw.h                         文件 92549 字节 mtime 6月 28 23:01
│   └── wox_ap2wo_mcu_ccif4.h            文件 20010 字节 mtime 6月 28 23:01
├── reg_v1/
│   ├── warp_hw_mtk.c                    文件 2705 字节 mtime 6月 28 23:01
│   ├── warp_hw_mtk.h                    文件 870 字节 mtime 6月 28 23:01
│   ├── warp_hw_v1.c                     文件 52754 字节 mtime 6月 28 23:01
│   ├── warp_mt7622.c                    文件 2192 字节 mtime 6月 28 23:01
│   ├── wdma_hw.h                        文件 5184 字节 mtime 6月 28 23:01
│   └── wed_hw.h                         文件 25692 字节 mtime 6月 28 23:01
├── reg_v2/
│   ├── warp_hw_ccif.c                   文件 4412 字节 mtime 6月 28 23:01
│   ├── warp_hw_v2.c                     文件 134463 字节 mtime 8月 5 00:52
│   ├── warp_mt6890.c                    文件 10250 字节 mtime 6月 28 23:01
│   ├── warp_mt6990.c                    文件 14253 字节 mtime 6月 28 23:01
│   ├── warp_mt7981.c                    文件 11016 字节 mtime 6月 28 23:01
│   └── warp_mt7986.c                    文件 12206 字节 mtime 8月 5 00:52
├── reg_v3/
│   ├── coda.sh                          文件 3991 字节 mtime 6月 28 23:01（可执行）
│   ├── pao_hw.c                         文件 20736 字节 mtime 6月 28 23:01
│   ├── pao_hw.h                         文件 381688 字节 mtime 6月 28 23:01
│   ├── txbm_hw.c                        文件 10955 字节 mtime 6月 28 23:01
│   ├── txbm_hw_v2.c                     文件 3495 字节 mtime 6月 28 23:01
│   ├── warp_hw.c                        文件 190470 字节 mtime 6月 28 23:01
│   ├── warp_hw_ccif.c                   文件 4452 字节 mtime 6月 28 23:01
│   ├── warp_mt7988.c                    文件 10730 字节 mtime 6月 28 23:01
│   ├── wdma_hw.h                        文件 112028 字节 mtime 6月 28 23:01
│   ├── wed_hw.h                         文件 366505 字节 mtime 6月 28 23:01
│   ├── wox_ap2wo_mcu_ccif4.h            文件 23350 字节 mtime 6月 28 23:01
│   ├── wox_mcu_cfg_hs.h                 文件 9401 字节 mtime 6月 28 23:01
│   └── wox_mcu_cfg_ls.h                 文件 73064 字节 mtime 6月 28 23:01
├── reg_v3_1/
│   ├── coda.sh                          文件 2171 字节 mtime 6月 28 23:01（可执行）
│   ├── pao_hw.c                         文件 4873 字节 mtime 6月 28 23:01
│   ├── pao_hw.h                         文件 50074 字节 mtime 6月 28 23:01
│   ├── txbm_hw_v2.c                     文件 3359 字节 mtime 6月 28 23:01
│   ├── warp_hw.c                        文件 139934 字节 mtime 6月 28 23:01
│   ├── warp_mt7987.c                    文件 4518 字节 mtime 6月 28 23:01
│   ├── wdma_hw.h                        文件 236562 字节 mtime 6月 28 23:01
│   └── wed_hw.h                         文件 791224 字节 mtime 6月 28 23:01
└── reg_v3_2/
    ├── coda.sh                          文件 6606 字节 mtime 6月 28 23:01
    ├── pao_hw.c                         文件 6415 字节 mtime 6月 28 23:01
    ├── pao_hw.h                         文件 59062 字节 mtime 6月 28 23:01
    ├── pcie_mac.h                       文件 2214873 字节 mtime 6月 28 23:01
    ├── txbm_hw_v2.c                     文件 3502 字节 mtime 6月 28 23:01
    ├── warp_hw.c                        文件 127163 字节 mtime 6月 28 23:01
    ├── warp_hw_ccif.c                   文件 4375 字节 mtime 6月 28 23:01
    ├── warp_mt6988.c                    文件 13354 字节 mtime 6月 28 23:01
    ├── wdma_hw.h                        文件 269823 字节 mtime 6月 28 23:01
    ├── wdma_netsys.h                    文件 1578 字节 mtime 6月 28 23:01
    ├── wdma_netsys3.c                   文件 24863 字节 mtime 6月 28 23:01
    ├── wdma_netsys6.c                   文件 11754 字节 mtime 6月 28 23:01
    ├── wed_hw.h                         文件 1078856 字节 mtime 6月 28 23:01
    ├── wox_ap2wo_mcu_ccif4.h            文件 18974 字节 mtime 6月 28 23:01
    ├── wox_mcu_cfg_hs.h                 文件 1859 字节 mtime 6月 28 23:01
    ├── wox_mcu_cfg_ls.h                 文件 47627 字节 mtime 6月 28 23:01
    └── wox_mcu_cfg_on.h                 文件 17264 字节 mtime 6月 28 23:01

package/mtk/drivers/mt_wifi7/src/warp_driver/warp/tools/
├── bin2h                                文件 21296 字节 mtime 6月 28 23:01（可执行）
└── bin2h.c                              文件 8028 字节 mtime 6月 28 23:01

package/mtk/drivers/mt_wifi7/src/warp_driver/warp/warp_platform/
├── warp_mtk.c                           文件 5818 字节 mtime 6月 28 23:01
└── warp_mtk.h                           文件 1495 字节 mtime 6月 28 23:01
```

全树计数核对：warp 层直接 32＋bin 4＋mcu 16＋regs 57＋tools 2＋warp_platform 2＝113，与 `find warp_driver -type f | wc -l`＝113 一致；子目录 14 个与 find 计数一致。

### 4.3 副本 c：mt_hwifi/src/warp_driver/warp/

当次证据：`ls -l …/mt_hwifi/src/warp_driver`、`ls -l …/warp_driver/warp` 及逐层 `ls -l`／`ls -la`（bin/ 用后者）各一次（2026-08-23）。warp_driver/ 层成员仅 1 个：子目录 warp/，无直接文件。规模统计（当次 find）：全树 113 文件／14 子目录，与副本 b 相同。

```
package/mtk/drivers/mt_hwifi/src/warp_driver/
└── warp/                          目录——展开如下
    ├── bin/                       目录——展开见下
    ├── mcu/                       目录——展开见下
    ├── regs/                      目录——展开见下
    ├── tools/                     目录——展开见下
    ├── warp_platform/             目录——展开见下
    ├── Makefile                   文件 4227 字节 mtime 8月 5 00:47（字节数与 a、b 的 4183 不同）
    ├── warp.h                     文件 4917 字节 mtime 8月 5 00:47
    ├── warp_bm.h                  文件 3393 字节 mtime 8月 5 00:47
    ├── warp_bus.c                 文件 3522 字节 mtime 8月 5 00:47
    ├── warp_bus.h                 文件 2177 字节 mtime 8月 5 00:47
    ├── warp_cfg.h                 文件 4736 字节 mtime 8月 5 00:47
    ├── warp_dbg.c                 文件 3334 字节 mtime 8月 5 00:47
    ├── warp_dbg.h                 文件 845 字节 mtime 8月 5 00:47
    ├── warp_hw.h                  文件 10234 字节 mtime 8月 5 00:47
    ├── warp_info.h                文件 1102 字节 mtime 8月 5 00:47
    ├── warp_link_list.h           文件 3424 字节 mtime 8月 5 00:47
    ├── warp_main.c                文件 40390 字节 mtime 8月 5 00:47
    ├── warp_meminfo_list.h        文件 10138 字节 mtime 8月 5 00:47
    ├── warp_muldf.c               文件 898 字节 mtime 8月 5 00:47
    ├── warp_muldf.h               文件 2401 字节 mtime 8月 5 00:47
    ├── warp_platform.h            文件 1109 字节 mtime 8月 5 00:47
    ├── warp_proc.c                文件 50109 字节 mtime 8月 5 00:47（字节数与 a、b 的 50115 不同）
    ├── warp_rx_bm.c               文件 31287 字节 mtime 8月 5 00:47
    ├── warp_rx_page_bm.c          文件 7546 字节 mtime 8月 5 00:47
    ├── warp_rx_tkid.c             文件 2963 字节 mtime 8月 5 00:47
    ├── warp_rx_tkid.h             文件 800 字节 mtime 8月 5 00:47
    ├── warp_ser.c                 文件 10955 字节 mtime 8月 5 00:47（字节数与 a、b 的 10969 不同）
    ├── warp_tx_bm.c               文件 26484 字节 mtime 8月 5 00:47
    ├── warp_tx_bm_v2.c            文件 6387 字节 mtime 8月 5 00:47
    ├── warp_utility.c             文件 6487 字节 mtime 8月 5 00:47
    ├── warp_utility.h             文件 6187 字节 mtime 8月 5 00:47
    ├── warp_wifi.c                文件 2651 字节 mtime 8月 5 00:47
    ├── warp_wifi.h                文件 6185 字节 mtime 8月 5 00:47
    ├── wdma.c                     文件 12236 字节 mtime 8月 5 00:47
    ├── wdma.h                     文件 2983 字节 mtime 8月 5 00:47
    ├── wed.c                      文件 52208 字节 mtime 8月 5 00:47
    └── wed.h                      文件 10870 字节 mtime 8月 5 00:47
```

副本 c 特征：全部文件（含各子目录）mtime 一律为 8月 5 00:47；与副本 a、b 字节数不同的文件恰有四处——Makefile（c＝4227，a＝b＝4183）、warp_proc.c（c＝50109，a＝b＝50115）、warp_ser.c（c＝10955，a＝b＝10969）、mcu/warp_woctrl.c（c＝13483，a＝12818、b＝13513，三副本三个值）；其余所有文件三副本字节数相同。注意：字节数相同不等于内容相同（第 4.4 节 diff 显示存在字节数相同的差异文件），本段仅登记 ls 可见属性，内容异同以第 4.4 节为准。

```
package/mtk/drivers/mt_hwifi/src/warp_driver/warp/bin/    （ls -la 实测，含隐藏文件）
├── 7988_WOCPU0_RAM_CODE_release.bin     文件 108952 字节 mtime 8月 5 00:47
├── 7988_WOCPU1_RAM_CODE_release.bin     文件 109144 字节 mtime 8月 5 00:47
├── 7988_WOCPU2_RAM_CODE_release.bin     文件 109144 字节 mtime 8月 5 00:47
└── .dummy                               文件 0 字节 mtime 8月 5 00:47（隐藏文件，ls -l 不显示）

package/mtk/drivers/mt_hwifi/src/warp_driver/warp/mcu/
├── warp_ccif.c                          文件 4357 字节 mtime 8月 5 00:47
├── warp_ccif.h                          文件 969 字节 mtime 8月 5 00:47
├── warp_cmd.c                           文件 2544 字节 mtime 8月 5 00:47
├── warp_cmd.h                           文件 2705 字节 mtime 8月 5 00:47
├── warp_evt.c                           文件 7600 字节 mtime 8月 5 00:47
├── warp_evt.h                           文件 1486 字节 mtime 8月 5 00:47
├── warp_fwdl.c                          文件 15517 字节 mtime 8月 5 00:47
├── warp_fwdl.h                          文件 2481 字节 mtime 8月 5 00:47
├── warp_msg.c                           文件 20033 字节 mtime 8月 5 00:47
├── warp_msg.h                           文件 3176 字节 mtime 8月 5 00:47
├── warp_wo.c                            文件 22155 字节 mtime 8月 5 00:47
├── warp_wo.h                            文件 2448 字节 mtime 8月 5 00:47
├── warp_woctrl.c                        文件 13483 字节 mtime 8月 5 00:47（可执行）
├── warp_woctrl.h                        文件 1021 字节 mtime 8月 5 00:47
├── warp_woif.c                          文件 884 字节 mtime 8月 5 00:47
└── warp_woif.h                          文件 6643 字节 mtime 8月 5 00:47

package/mtk/drivers/mt_hwifi/src/warp_driver/warp/regs/
├── coda/
│   ├── reg_v2/
│   │   ├── wox_mcu_cfg_hs.h             文件 9640 字节 mtime 8月 5 00:47
│   │   └── wox_mcu_cfg_ls.h             文件 56664 字节 mtime 8月 5 00:47
│   ├── reg_v2_3/
│   │   ├── wox_mcu_cfg_hs.h             文件 8056 字节 mtime 8月 5 00:47
│   │   └── wox_mcu_cfg_ls.h             文件 58264 字节 mtime 8月 5 00:47
│   ├── wdma_hw.h                        文件 12230 字节 mtime 8月 5 00:47
│   ├── wed_hw.h                         文件 92549 字节 mtime 8月 5 00:47
│   └── wox_ap2wo_mcu_ccif4.h            文件 20010 字节 mtime 8月 5 00:47
├── reg_v1/
│   ├── warp_hw_mtk.c                    文件 2705 字节 mtime 8月 5 00:47
│   ├── warp_hw_mtk.h                    文件 870 字节 mtime 8月 5 00:47
│   ├── warp_hw_v1.c                     文件 52754 字节 mtime 8月 5 00:47
│   ├── warp_mt7622.c                    文件 2192 字节 mtime 8月 5 00:47
│   ├── wdma_hw.h                        文件 5184 字节 mtime 8月 5 00:47
│   └── wed_hw.h                         文件 25692 字节 mtime 8月 5 00:47
├── reg_v2/
│   ├── warp_hw_ccif.c                   文件 4412 字节 mtime 8月 5 00:47
│   ├── warp_hw_v2.c                     文件 134463 字节 mtime 8月 5 00:47
│   ├── warp_mt6890.c                    文件 10250 字节 mtime 8月 5 00:47
│   ├── warp_mt6990.c                    文件 14253 字节 mtime 8月 5 00:47
│   ├── warp_mt7981.c                    文件 11016 字节 mtime 8月 5 00:47
│   └── warp_mt7986.c                    文件 12206 字节 mtime 8月 5 00:47
├── reg_v3/
│   ├── coda.sh                          文件 3991 字节 mtime 8月 5 00:47（可执行）
│   ├── pao_hw.c                         文件 20736 字节 mtime 8月 5 00:47
│   ├── pao_hw.h                         文件 381688 字节 mtime 8月 5 00:47
│   ├── txbm_hw.c                        文件 10955 字节 mtime 8月 5 00:47
│   ├── txbm_hw_v2.c                     文件 3495 字节 mtime 8月 5 00:47
│   ├── warp_hw.c                        文件 190470 字节 mtime 8月 5 00:47
│   ├── warp_hw_ccif.c                   文件 4452 字节 mtime 8月 5 00:47
│   ├── warp_mt7988.c                    文件 10730 字节 mtime 8月 5 00:47
│   ├── wdma_hw.h                        文件 112028 字节 mtime 8月 5 00:47
│   ├── wed_hw.h                         文件 366505 字节 mtime 8月 5 00:47
│   ├── wox_ap2wo_mcu_ccif4.h            文件 23350 字节 mtime 8月 5 00:47
│   ├── wox_mcu_cfg_hs.h                 文件 9401 字节 mtime 8月 5 00:47
│   └── wox_mcu_cfg_ls.h                 文件 73064 字节 mtime 8月 5 00:47
├── reg_v3_1/
│   ├── coda.sh                          文件 2171 字节 mtime 8月 5 00:47（可执行）
│   ├── pao_hw.c                         文件 4873 字节 mtime 8月 5 00:47
│   ├── pao_hw.h                         文件 50074 字节 mtime 8月 5 00:47
│   ├── txbm_hw_v2.c                     文件 3359 字节 mtime 8月 5 00:47
│   ├── warp_hw.c                        文件 139934 字节 mtime 8月 5 00:47
│   ├── warp_mt7987.c                    文件 4518 字节 mtime 8月 5 00:47
│   ├── wdma_hw.h                        文件 236562 字节 mtime 8月 5 00:47
│   └── wed_hw.h                         文件 791224 字节 mtime 8月 5 00:47
└── reg_v3_2/
    ├── coda.sh                          文件 6606 字节 mtime 8月 5 00:47
    ├── pao_hw.c                         文件 6415 字节 mtime 8月 5 00:47
    ├── pao_hw.h                         文件 59062 字节 mtime 8月 5 00:47
    ├── pcie_mac.h                       文件 2214873 字节 mtime 8月 5 00:47
    ├── txbm_hw_v2.c                     文件 3502 字节 mtime 8月 5 00:47
    ├── warp_hw.c                        文件 127163 字节 mtime 8月 5 00:47
    ├── warp_hw_ccif.c                   文件 4375 字节 mtime 8月 5 00:47
    ├── warp_mt6988.c                    文件 13354 字节 mtime 8月 5 00:47
    ├── wdma_hw.h                        文件 269823 字节 mtime 8月 5 00:47
    ├── wdma_netsys.h                    文件 1578 字节 mtime 8月 5 00:47
    ├── wdma_netsys3.c                   文件 24863 字节 mtime 8月 5 00:47
    ├── wdma_netsys6.c                   文件 11754 字节 mtime 8月 5 00:47
    ├── wed_hw.h                         文件 1078856 字节 mtime 8月 5 00:47
    ├── wox_ap2wo_mcu_ccif4.h            文件 18974 字节 mtime 8月 5 00:47
    ├── wox_mcu_cfg_hs.h                 文件 1859 字节 mtime 8月 5 00:47
    ├── wox_mcu_cfg_ls.h                 文件 47627 字节 mtime 8月 5 00:47
    └── wox_mcu_cfg_on.h                 文件 17264 字节 mtime 8月 5 00:47

package/mtk/drivers/mt_hwifi/src/warp_driver/warp/tools/
├── bin2h                                文件 21296 字节 mtime 8月 5 00:47（可执行）
└── bin2h.c                              文件 8028 字节 mtime 8月 5 00:47

package/mtk/drivers/mt_hwifi/src/warp_driver/warp/warp_platform/
├── warp_mtk.c                           文件 5818 字节 mtime 8月 5 00:47
└── warp_mtk.h                           文件 1495 字节 mtime 8月 5 00:47
```

全树计数核对：113＝32＋4＋16＋57＋2＋2，构成与副本 b 同法闭合；子目录 14 个与 find 计数一致。

### 4.4 三副本两两 diff 对照

当次证据：`diff -rq <A> <B>` 三次全量输出（2026-08-23）。三次对照均零 Only in 行——三副本目录结构完全一致（14 个子目录与全部文件名一一对应，含 bin/.dummy），差异全部为文件内容差异。对照对象：副本 a 取其 src/ 子树（与 b、c 全树一一对应）；副本 a 包层的 config.in 与 Makefile 不参与对照（b、c 无对应层级）。

**对照一：副本 a（warp/src）对副本 b（mt_wifi7）——9 个内容差异文件**

```
mcu/warp_ccif.c
mcu/warp_cmd.c
mcu/warp_evt.c
mcu/warp_fwdl.c
mcu/warp_msg.c
mcu/warp_wo.c
mcu/warp_woctrl.c        （唯一字节数不同的：a＝12818，b＝13513；其余八个字节数相同）
regs/reg_v2/warp_hw_v2.c
regs/reg_v2/warp_mt7986.c
```

其余 104 个文件（113−9）与全部目录条目：与副本 b 同构（diff -rq 当次实测零差异）。注意 mcu 下七个 .c 中六个（ccif/cmd/evt/fwdl/msg/wo）字节数完全相同而内容不同。

**对照二：副本 b（mt_wifi7）对副本 c（mt_hwifi）——12 个内容差异文件**

```
Makefile                  （字节数不同：b＝4183，c＝4227）
mcu/warp_ccif.c
mcu/warp_cmd.c
mcu/warp_evt.c
mcu/warp_fwdl.c
mcu/warp_msg.c
mcu/warp_wo.c
mcu/warp_woctrl.c         （字节数不同：b＝13513，c＝13483）
regs/reg_v2/warp_hw_v2.c
regs/reg_v2/warp_mt7986.c
warp_proc.c               （字节数不同：b＝50115，c＝50109）
warp_ser.c                （字节数不同：b＝10969，c＝10955）
```

其余 101 个文件（113−12）：与副本 c 同构（diff -rq 当次实测零差异）。

**对照三：副本 a（warp/src）对副本 c（mt_hwifi）——4 个内容差异文件**

```
Makefile                  （a＝4183，c＝4227）
mcu/warp_woctrl.c         （a＝12818，c＝13483）
warp_proc.c               （a＝50115，c＝50109）
warp_ser.c                （a＝10969，c＝10955）
```

其余 109 个文件（113−4）：与副本 c 同构（diff -rq 当次实测零差异）。

**三角自洽性核对（用三份差异集互检，非新增测绘）**：(a≠b) 差异集 ∪ (a≠c) 差异集＝{mcu×7＋reg_v2×2} ∪ {Makefile、warp_woctrl.c、warp_proc.c、warp_ser.c}＝12 个＝(b≠c) 差异集，逐项吻合。由此可推出每文件的内容关系：mcu 七个 .c 与 reg_v2 两个 .c 共九个文件为 a＝c≠b（副本 b 独有改动）；Makefile、warp_proc.c、warp_ser.c 三个文件为 a＝b≠c（副本 c 独有改动）；mcu/warp_woctrl.c 是唯一同时出现在三对差异清单中的文件——三副本互不相同。

**双树 src 整体对照（2026-08-23 手册化清理轮实测）**：`diff -rq package/mtk/drivers/mt_wifi7/src package/mtk/drivers/mt_hwifi/src` 全量输出——内容差异文件共 18 个，零 Only in 行（两树目录结构完全一致）。块级分解：`mt_wifi` 块 5 个（chip/mcu/cmm_fw_uni_event.c、chip/mcu/mt_fdb.c、chip/mt7992/mt7992.c、common/capi.c、mk/config/config_chipset.mk）；`mt_wifi_ap` 块 1 个（Makefile）；`warp_driver/warp` 块 12 个（与本节对照二清单逐一同名）；`bin`、`wlan_hwifi` 两块零差异。两树 src 的内容差异集中于上述三块；warp 块内 b 对 c 为 12 个差异文件（见本节对照二），与整体对照中的 warp 部分一致。

## 5. 第二轮：双树 src 三块与 mt_hwifi/files 型号目录节

### 5.1 本轮范围与口径

**范围**：mt_wifi7/src 下 bin、wlan_hwifi、mt_wifi_ap 三块全量测绘；mt_hwifi/src 同名三块以 diff -rq 双侧对照登记（零差异的块不占全量清单）；mt_hwifi/files/ 下 10 个型号-日期目录由第一轮仅列名升为全量。mt_wifi 块两树均未进（待第三轮）；warp_driver 第一轮已做透，本轮不重测。

**口径**：延续文件头声明，差异处如下——
- 清单主口径 `ls -la <路径> | cat -n`（含隐藏文件；首行"总计"与 . 、.. 共三行噪音，条目数＝末行序号减 3）；对账公式 ls -la 条目数（去噪音）＝find <目录> -mindepth 1 条目数。
- 双侧对照用 `diff -rq` 全量输出；退出码 1 表示存在差异，属 diff 正常语义而非执行失败。
- mtime 只作截至测绘日快照语气，不作论证依据；本轮基准时刻见第 6.4 节（2026-08-24 测绘轮）。

### 5.2 bin 块（mt_wifi7 侧全量）

当次证据：逐层 `ls -la …/src/bin | cat -n` 共九次（2026-08-24，9 个目录节点各一次）。全树 9 个目录节点（含 bin 自身）、107 个文件，零隐藏条目、零符号链接（对账互证：`find bin -type f | wc -l`＝107、`find bin -type d | wc -l`＝9 含自身、`find bin -mindepth 1 | wc -l`＝115＝8 子目录＋107 文件）。

```
package/mtk/drivers/mt_wifi7/src/bin/
├── mt7990/
│   ├── mobile/                       目录——展开见下
│   └── rebb/                         目录——直接文件 16 个＋子目录 2 个，展开见下
└── mt7992/
    └── rebb/                         目录——直接文件 67 个＋子目录 1 个，展开见下
```

```
package/mtk/drivers/mt_wifi7/src/bin/mt7990/mobile/
├── EEPROM_MT7990.bin                     文件 7680 字节 mtime 6月 28 23:01
├── wf_rom.bin                            文件 286796 字节 mtime 6月 28 23:01（可执行）
├── WIFI_MT7990_PATCH_MCU_1_1_hdr.bin     文件 19424 字节 mtime 6月 28 23:01
└── WIFI_RAM_CODE_MT7990_1_1.bin          文件 2012072 字节 mtime 6月 28 23:01
```

```
package/mtk/drivers/mt_wifi7/src/bin/mt7990/rebb/  直接文件 16 个（子目录 2adie_triband、ccn34 见下）：
├── MT7990_EEPROM_255_eFEM.bin            文件 7680 字节 mtime 6月 28 23:01
├── MT7990_EEPROM.bin                     文件 7680 字节 mtime 6月 28 23:01（可执行）
├── MT7990_EEPROM_dualband.bin            文件 7680 字节 mtime 6月 28 23:01
├── MT7990_EEPROM_iFEM233.bin             文件 7680 字节 mtime 6月 28 23:01
├── MT7990_EEPROM_testmode.bin            文件 7680 字节 mtime 6月 28 23:01（可执行）
├── MT7990_ePAeLNA_EEPROM_6G_only.bin     文件 7680 字节 mtime 6月 28 23:01
├── MT7990_ePAeLNA_EEPROM.bin             文件 7680 字节 mtime 6月 28 23:01（可执行）
├── MT7990_ePAiLNA_EEPROM.bin             文件 7680 字节 mtime 6月 28 23:01
├── MT7990_iPAeLNA_EEPROM.bin             文件 7680 字节 mtime 6月 28 23:01
├── MT7990_iPAiLNA_EEPROM.bin             文件 7680 字节 mtime 6月 28 23:01
├── wf_rom.bin                            文件 286796 字节 mtime 6月 28 23:01（可执行）
├── WIFI_MT7990_PATCH_MCU_1_1_hdr.bin     文件 23968 字节 mtime 6月 28 23:01
├── WIFI_MT7990_PHY_RAM_CODE_1_1.bin      文件 191720 字节 mtime 6月 28 23:01（可执行）
├── WIFI_MT7990_WACPU_RAM_CODE_1_1.bin    文件 516272 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7990_1_1.bin          文件 2622832 字节 mtime 6月 28 23:01
└── WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin 文件 2105520 字节 mtime 6月 28 23:01
```

```
package/mtk/drivers/mt_wifi7/src/bin/mt7990/rebb/2adie_triband/
├── WIFI_MT7990_PATCH_MCU_1_1_hdr.bin         文件 23968 字节 mtime 6月 28 23:01
├── WIFI_MT7990_WACPU_RAM_CODE_1_1.bin        文件 516272 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7990_1_1.bin              文件 2620976 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin     文件 2113968 字节 mtime 6月 28 23:01
└── WIFI_RAM_CODE_MT7990_1_1_TESTMODE_ICAP.bin 文件 1975792 字节 mtime 6月 28 23:01
```

```
package/mtk/drivers/mt_wifi7/src/bin/mt7990/rebb/ccn34/
├── WIFI_MT7990_PATCH_MCU_1_1_hdr.bin     文件 23968 字节 mtime 6月 28 23:01
├── WIFI_MT7990_WACPU_RAM_CODE_1_1.bin    文件 516272 字节 mtime 6月 28 23:01
└── WIFI_RAM_CODE_MT7990_1_1.bin          文件 2622896 字节 mtime 6月 28 23:01
```

```
package/mtk/drivers/mt_wifi7/src/bin/mt7992/rebb/  直接文件 67 个（子目录 ccn34 见下）：
├── MT7991_MT7976_EEPROM_BE5040_ePAeLNA.bin   文件 7680 字节 mtime 6月 28 23:01
├── MT7991_MT7976_EEPROM_BE5040_iPAiLNA.bin   文件 7680 字节 mtime 6月 28 23:01
├── MT7992_EEPROM.bin                         文件 7680 字节 mtime 6月 28 23:01
├── MT7992_EEPROM_testmode.bin                文件 7680 字节 mtime 6月 28 23:01
├── MT7992_ePAeLNA_EEPROM.bin                 文件 7680 字节 mtime 6月 28 23:01
├── MT7992_ePAiLNA_EEPROM.bin                 文件 7680 字节 mtime 6月 28 23:01
├── MT7992_iPAeLNA_EEPROM.bin                 文件 7680 字节 mtime 6月 28 23:01
├── MT7992_iPAiLNA_EEPROM.bin                 文件 7680 字节 mtime 6月 28 23:01
├── MT7992_MT7975_MT7977_EEPROM_BE6800_2i5e_sky_nonlinear.bin  文件 7680 字节 mtime 6月 28 23:01
├── MT7992_MT7975_MT7977_EEPROM_BE7200_2i5e_sky_nonlinear.bin  文件 7680 字节 mtime 6月 28 23:01
├── MT7992_MT7975_MT7979_EEPROM_BE3600_2i5i.bin               文件 7680 字节 mtime 6月 28 23:01
├── MT7992_MT7975_MT7979_EEPROM_BE3600_2i6i.bin               文件 7680 字节 mtime 6月 28 23:01
├── MT7992_MT7975_MT7979_EEPROM_BE3600_5i6i.bin               文件 7680 字节 mtime 6月 28 23:01
├── MT7992_MT7975_MT7979_EEPROM_BE7200_iPAiLNA.bin            文件 7680 字节 mtime 6月 28 23:01
├── MT7992_MT7976_MT7977_EEPROM_BE7200_ePAeLNA_midFEM.bin     文件 7680 字节 mtime 6月 28 23:01
├── MT7992_MT7978_MT7979_EEPROM_BE6500_iPAiLNA.bin            文件 7680 字节 mtime 6月 28 23:01
├── MT7992_SDB_EEPROM.bin                     文件 24576 字节 mtime 6月 28 23:01
├── wf_rom.axd                                文件 4627752 字节 mtime 6月 28 23:01（可执行）
├── wf_rom.bin                                文件 299320 字节 mtime 6月 28 23:01（可执行）
├── WIFI_MT7992_PATCH_MCU_1_1_hdr.bin         文件 20640 字节 mtime 6月 28 23:01
├── WIFI_MT7992_PATCH_MCU_1_1_hdr_casan.bin   文件 26592 字节 mtime 6月 28 23:01
├── WIFI_MT7992_PATCH_MCU_2_1_hdr.bin         文件 20640 字节 mtime 6月 28 23:01
├── WIFI_MT7992_PATCH_MCU_2_1_hdr_casan.bin   文件 26592 字节 mtime 6月 28 23:01
├── WIFI_MT7992_PATCH_MCU_3_1_hdr.bin         文件 20640 字节 mtime 6月 28 23:01
├── WIFI_MT7992_PATCH_MCU_3_1_hdr_casan.bin   文件 26592 字节 mtime 6月 28 23:01
├── WIFI_MT7992_PATCH_MCU_4_1_hdr.bin         文件 20768 字节 mtime 6月 28 23:01
├── WIFI_MT7992_PATCH_MCU_5_1_hdr.bin         文件 20768 字节 mtime 6月 28 23:01
├── WIFI_MT7992_PATCH_MCU_6_1_hdr.bin         文件 20768 字节 mtime 6月 28 23:01
├── WIFI_MT7992_PHY_RAM_CODE_1_1.bin          文件 63536 字节 mtime 6月 28 23:01
├── WIFI_MT7992_PHY_RAM_CODE_1_1_casan.bin    文件 63544 字节 mtime 6月 28 23:01
├── WIFI_MT7992_PHY_RAM_CODE_2_1.bin          文件 63536 字节 mtime 6月 28 23:01
├── WIFI_MT7992_PHY_RAM_CODE_2_1_casan.bin    文件 63544 字节 mtime 6月 28 23:01
├── WIFI_MT7992_PHY_RAM_CODE_3_1.bin          文件 63536 字节 mtime 6月 28 23:01
├── WIFI_MT7992_PHY_RAM_CODE_3_1_casan.bin    文件 63544 字节 mtime 6月 28 23:01
├── WIFI_MT7992_PHY_RAM_CODE_4_1.bin          文件 63540 字节 mtime 6月 28 23:01
├── WIFI_MT7992_PHY_RAM_CODE_5_1.bin          文件 63540 字节 mtime 6月 28 23:01
├── WIFI_MT7992_PHY_RAM_CODE_6_1.bin          文件 63540 字节 mtime 6月 28 23:01
├── WIFI_MT7992_WACPU_RAM_CODE_1_1.bin        文件 536240 字节 mtime 6月 28 23:01
├── WIFI_MT7992_WACPU_RAM_CODE_1_1_casan.bin  文件 536240 字节 mtime 6月 28 23:01
├── WIFI_MT7992_WACPU_RAM_CODE_2_1.bin        文件 536240 字节 mtime 6月 28 23:01
├── WIFI_MT7992_WACPU_RAM_CODE_2_1_casan.bin  文件 536240 字节 mtime 6月 28 23:01
├── WIFI_MT7992_WACPU_RAM_CODE_3_1.bin        文件 536240 字节 mtime 6月 28 23:01
├── WIFI_MT7992_WACPU_RAM_CODE_3_1_casan.bin  文件 536240 字节 mtime 6月 28 23:01
├── WIFI_MT7992_WACPU_RAM_CODE_4_1.bin        文件 536240 字节 mtime 6月 28 23:01
├── WIFI_MT7992_WACPU_RAM_CODE_5_1.bin        文件 536240 字节 mtime 6月 28 23:01
├── WIFI_MT7992_WACPU_RAM_CODE_6_1.bin        文件 536240 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_1_1.bin              文件 1710304 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_1_1_casan.bin        文件 4611320 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_1_1_TESTMODE.bin     文件 1724320 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_2_1.bin              文件 1670144 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_2_1_casan.bin        文件 4593672 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_2_1_TESTMODE.bin     文件 1684144 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_3_1.bin              文件 1675616 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_3_1_casan.bin        文件 4587128 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_3_1_TESTMODE.bin     文件 1689616 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_4_1.bin              文件 1667588 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_4_1_TESTMODE.bin     文件 1681588 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_5_1.bin              文件 1667588 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_5_1_TESTMODE.bin     文件 1681588 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_6_1.bin              文件 1674340 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_6_1_TESTMODE.bin     文件 1688292 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_idx_1_1.bin          文件 1650912 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_idx_2_1.bin          文件 1646816 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_idx_3_1.bin          文件 1648416 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_idx_4_1.bin          文件 1641188 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_idx_5_1.bin          文件 1641188 字节 mtime 6月 28 23:01
└── WIFI_RAM_CODE_MT7992_idx_6_1.bin          文件 1641828 字节 mtime 6月 28 23:01
```

```
package/mtk/drivers/mt_wifi7/src/bin/mt7992/rebb/ccn34/
├── WIFI_MT7992_PATCH_MCU_4_1_hdr.bin         文件 20768 字节 mtime 6月 28 23:01
├── WIFI_MT7992_PATCH_MCU_5_1_hdr.bin         文件 20768 字节 mtime 6月 28 23:01
├── WIFI_MT7992_PATCH_MCU_6_1_hdr.bin         文件 20768 字节 mtime 6月 28 23:01
├── WIFI_MT7992_WACPU_RAM_CODE_4_1.bin        文件 536240 字节 mtime 6月 28 23:01
├── WIFI_MT7992_WACPU_RAM_CODE_5_1.bin        文件 536240 字节 mtime 6月 28 23:01
├── WIFI_MT7992_WACPU_RAM_CODE_6_1.bin        文件 536240 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_4_1.bin              文件 1667700 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_5_1.bin              文件 1667700 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_6_1.bin              文件 1674372 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_idx_4_1.bin          文件 1641252 字节 mtime 6月 28 23:01
├── WIFI_RAM_CODE_MT7992_idx_5_1.bin          文件 1641252 字节 mtime 6月 28 23:01
└── WIFI_RAM_CODE_MT7992_idx_6_1.bin          文件 1641956 字节 mtime 6月 28 23:01
```

计数核对：mobile 4＋rebb(7990) 直接 16＋2adie_triband 5＋ccn34(7990) 3＋rebb(7992) 直接 67＋ccn34(7992) 12＝107，与 `find bin -type f | wc -l`＝107 一致。

双侧对照：`diff -rq package/mtk/drivers/mt_wifi7/src/bin package/mtk/drivers/mt_hwifi/src/bin`（2026-08-24）当次实测零输出——零内容差异、零 Only in 行，mt_hwifi/src/bin 与 mt_wifi7 侧同构（目录结构一致且全部文件内容相同）；辅证 `find mt_hwifi/src/bin -type f | wc -l`＝107。故 mt_hwifi 侧不设独立全量清单。

同名文件现象（只记现象）：WIFI_RAM_CODE_MT7990_1_1.bin 在 mobile（2012072 字节）、rebb 直接层（2622832）、2adie_triband（2620976）、ccn34(7990)（2622896）四层各一份且字节数互不相同；PATCH/WACPU 同名文件亦跨层多副本（如 PATCH_MCU_1_1_hdr 在 mobile 19424／rebb 23968／2adie 23968／ccn34 23968）。rebb(7992) 下有非 .bin 后缀的固件文件 wf_rom.axd（4627752 字节）。

### 5.3 wlan_hwifi 块（mt_wifi7 侧全量）

当次证据：逐层 `ls -la …/src/wlan_hwifi | cat -n` 共十七次（2026-08-24）。全树 17 个目录节点（含自身）、159 个文件；唯一隐藏条目为顶层 .checkpatch.conf（104 字节）；零符号链接。对账互证：`find wlan_hwifi -type f | wc -l`＝159、`find wlan_hwifi -type d | wc -l`＝17 含自身、`find wlan_hwifi -mindepth 1 | wc -l`＝175＝16 子目录＋159 文件。

```
package/mtk/drivers/mt_wifi7/src/wlan_hwifi/
├── bus/                          目录——展开见下
├── chips/                        目录——展开见下
├── doc/                          目录——展开见下
├── firmware/                     目录——展开见下
├── interface/                    目录——展开见下
├── mcu/                          目录——展开见下
├── scripts/                      目录——展开见下
├── tools/                        目录——展开见下
├── bus.c                         文件 21641 字节 mtime 6月 28 23:01
├── bus.h                         文件 26412 字节 mtime 6月 28 23:01
├── .checkpatch.conf              文件 104 字节 mtime 6月 28 23:01（隐藏文件，ls -l 不显示）
├── chips.c                       文件 8285 字节 mtime 6月 28 23:01
├── chips.h                       文件 10731 字节 mtime 6月 28 23:01
├── config.h                      文件 2345 字节 mtime 6月 28 23:01（可执行）
├── config.mk                     文件 883 字节 mtime 6月 28 23:01
├── core.h                        文件 15047 字节 mtime 6月 28 23:01
├── debug.c                       文件 4072 字节 mtime 6月 28 23:01
├── debugfs.c                     文件 11099 字节 mtime 6月 28 23:01
├── debugfs.h                     文件 1752 字节 mtime 6月 28 23:01
├── debug.h                       文件 2711 字节 mtime 6月 28 23:01
├── hw_ops.h                      文件 4944 字节 mtime 6月 28 23:01（可执行）
├── hwres_mgmt.c                  文件 18384 字节 mtime 6月 28 23:01
├── hwres_mgmt.h                  文件 6536 字节 mtime 6月 28 23:01
├── mac_if.c                      文件 5023 字节 mtime 6月 28 23:01（可执行）
├── mac_if.h                      文件 8332 字节 mtime 6月 28 23:01
├── mac_ops.c                     文件 10120 字节 mtime 6月 28 23:01
├── mac_ops_connac.c              文件 7601 字节 mtime 6月 28 23:01
├── mac_ops.h                     文件 13367 字节 mtime 6月 28 23:01
├── main.c                        文件 7805 字节 mtime 6月 28 23:01
├── main.h                        文件 2855 字节 mtime 6月 28 23:01
├── Makefile                      文件 4668 字节 mtime 6月 28 23:01
├── Makefile.6                    文件 409 字节 mtime 6月 28 23:01
├── readme.txt                    文件 177 字节 mtime 6月 28 23:01
├── tk_mgmt.c                     文件 29535 字节 mtime 6月 28 23:01
├── tk_mgmt.h                     文件 9071 字节 mtime 6月 28 23:01
├── utility.c                     文件 5703 字节 mtime 6月 28 23:01（可执行）
├── utility.h                     文件 4297 字节 mtime 6月 28 23:01
├── wsys.c                        文件 31627 字节 mtime 6月 28 23:01
└── wsys.h                        文件 6951 字节 mtime 6月 28 23:01
```

```
package/mtk/drivers/mt_wifi7/src/wlan_hwifi/bus/
├── en_npu.c                      文件 27229 字节 mtime 6月 28 23:01
├── en_npu.h                      文件 1553 字节 mtime 6月 28 23:01
├── mtk_pci.c                     文件 7935 字节 mtime 6月 28 23:01
├── mtk_pci_dma.c                 文件 67731 字节 mtime 6月 28 23:01
├── mtk_pci_dma.h                 文件 18816 字节 mtime 6月 28 23:01
├── mtk_pci.h                     文件 1833 字节 mtime 6月 28 23:01（可执行）
├── mtk_rro.c                     文件 48806 字节 mtime 6月 28 23:01
├── mtk_rro.h                     文件 8442 字节 mtime 6月 28 23:01
├── mtk_wed.c                     文件 37165 字节 mtime 6月 28 23:01
└── mtk_wed.h                     文件 3706 字节 mtime 6月 28 23:01
```

```
package/mtk/drivers/mt_wifi7/src/wlan_hwifi/chips/
├── mt7990/                       目录——展开见下
├── mt7992/                       目录——展开见下
├── bmac.c                        文件 34987 字节 mtime 6月 28 23:01
├── bmac_connac.c                 文件 54221 字节 mtime 6月 28 23:01
├── bmac.h                        文件 13941 字节 mtime 6月 28 23:01
├── fmac.c                        文件 16454 字节 mtime 6月 28 23:01
├── fmac_connac.c                 文件 7064 字节 mtime 6月 28 23:01
├── fmac.h                        文件 12128 字节 mtime 6月 28 23:01（可执行）
├── mac.h                         文件 4444 字节 mtime 6月 28 23:01
├── tx_free_done_event_besra.h    文件 22999 字节 mtime 6月 28 23:01
├── wf_ds_agg_txs.h               文件 2060 字节 mtime 6月 28 23:01
├── wf_ds_txs_mpdu.h              文件 11241 字节 mtime 6月 28 23:01
├── wf_rx_descriptor_besra.h      文件 103180 字节 mtime 6月 28 23:01
└── wf_tx_descriptor_besra.h      文件 128872 字节 mtime 6月 28 23:01
```

```
package/mtk/drivers/mt_wifi7/src/wlan_hwifi/chips/mt7990/
├── conn_host_csr_top.h           文件 99657 字节 mtime 6月 28 23:01
├── hal_common.h                  文件 175 字节 mtime 6月 28 23:01
├── mt7990.c                      文件 42425 字节 mtime 6月 28 23:01
├── mt7990.h                      文件 3658 字节 mtime 6月 28 23:01
├── mt7990_option_table.h         文件 9216 字节 mtime 6月 28 23:01
├── mt7990_wfdma_wa.h             文件 22319 字节 mtime 6月 28 23:01
├── mt7991.c                      文件 19950 字节 mtime 6月 28 23:01
├── wf_rro_top.h                  文件 340742 字节 mtime 6月 28 23:01
├── wf_wfdma_ext_wrap_csr.h       文件 128340 字节 mtime 6月 28 23:01
├── wf_wfdma_host_dma0.h          文件 571419 字节 mtime 6月 28 23:01
├── wf_wfdma_host_dma0_pcie1.h    文件 591923 字节 mtime 6月 28 23:01
└── wf_wfdma_mcu_dma0.h           文件 474283 字节 mtime 6月 28 23:01

package/mtk/drivers/mt_wifi7/src/wlan_hwifi/chips/mt7992/
├── conn_host_csr_top.h           文件 57101 字节 mtime 6月 28 23:01
├── hal_common.h                  文件 175 字节 mtime 6月 28 23:01
├── mt7992.c                      文件 50730 字节 mtime 6月 28 23:01
├── mt7992.h                      文件 4796 字节 mtime 6月 28 23:01
├── mt7992_option_table.h         文件 14757 字节 mtime 6月 28 23:01
├── mt7992_wfdma_wa.h             文件 35436 字节 mtime 6月 28 23:01
├── mt799a.c                      文件 25750 字节 mtime 6月 28 23:01
├── wf_ple_top.h                  文件 276394 字节 mtime 6月 28 23:01
├── wf_rro_top.h                  文件 192584 字节 mtime 6月 28 23:01（可执行）
├── wf_wfdma_ext_wrap_csr.h       文件 93144 字节 mtime 6月 28 23:01
├── wf_wfdma_host_dma0.h          文件 466093 字节 mtime 6月 28 23:01
├── wf_wfdma_host_dma0_pcie1.h    文件 456834 字节 mtime 6月 28 23:01
└── wf_wfdma_mcu_dma0.h           文件 291753 字节 mtime 6月 28 23:01
```

```
package/mtk/drivers/mt_wifi7/src/wlan_hwifi/doc/
├── doxygen.config                文件 100227 字节 mtime 6月 28 23:01
└── modules.h                     文件 539 字节 mtime 6月 28 23:01

package/mtk/drivers/mt_wifi7/src/wlan_hwifi/firmware/
├── mt7915_e2p_ePAeLNA.h          文件 21844 字节 mtime 6月 28 23:01（可执行）
├── mt7915_rom_patch.bin          文件 144416 字节 mtime 6月 28 23:01（可执行）
├── mt7915_wa.bin                 文件 112368 字节 mtime 6月 28 23:01（可执行）
└── mt7915_wm.bin                 文件 1260896 字节 mtime 6月 28 23:01（可执行）

package/mtk/drivers/mt_wifi7/src/wlan_hwifi/interface/
├── connac_if.c                   文件 40788 字节 mtime 6月 28 23:01
├── connac_if.h                   文件 2435 字节 mtime 6月 28 23:01（可执行）
├── connac_if_md_coex.c           文件 3742 字节 mtime 6月 28 23:01
└── connac_if_md_coex.h           文件 2705 字节 mtime 6月 28 23:01

package/mtk/drivers/mt_wifi7/src/wlan_hwifi/mcu/
├── mcu.c                         文件 15171 字节 mtime 6月 28 23:01（可执行）
├── mcu_dsp.c                     文件 9164 字节 mtime 6月 28 23:01
├── mcu_dsp.h                     文件 1730 字节 mtime 6月 28 23:01
├── mcu.h                         文件 14670 字节 mtime 6月 28 23:01（可执行）
├── mcu_ops.c                     文件 3576 字节 mtime 6月 28 23:01
├── mcu_wa.c                      文件 10346 字节 mtime 6月 28 23:01
├── mcu_wa.h                      文件 2167 字节 mtime 6月 28 23:01
├── mcu_wm.c                      文件 21535 字节 mtime 6月 28 23:01
├── mcu_wm.h                      文件 13609 字节 mtime 6月 28 23:01
├── mcu_wo.c                      文件 4582 字节 mtime 6月 28 23:01（可执行）
└── mcu_wo.h                      文件 2223 字节 mtime 6月 28 23:01
```

```
package/mtk/drivers/mt_wifi7/src/wlan_hwifi/scripts/
├── hwifi.package/                目录——展开见下
├── checkpatch.pl                 文件 223818 字节 mtime 6月 28 23:01（可执行）
├── checkpatch_to_json_and_csv.py 文件 11455 字节 mtime 6月 28 23:01
├── check_warn_err_mesg.py        文件 1763 字节 mtime 6月 28 23:01（可执行）
├── const_structs.checkpatch      文件 1009 字节 mtime 6月 28 23:01（可执行）
├── debug.sh                      文件 125 字节 mtime 6月 28 23:01
├── fix_license_and_alignment.py  文件 3781 字节 mtime 6月 28 23:01（可执行）
├── hwifi_cli                     文件 1735 字节 mtime 6月 28 23:01（可执行）
├── lede.config                   文件 172782 字节 mtime 6月 28 23:01
├── spelling.txt                  文件 31202 字节 mtime 6月 28 23:01
└── wpa_supplicant.conf           文件 286 字节 mtime 6月 28 23:01

package/mtk/drivers/mt_wifi7/src/wlan_hwifi/scripts/hwifi.package/
├── config.in                     文件 605 字节 mtime 6月 28 23:01（可执行）
└── Makefile                      文件 2345 字节 mtime 6月 28 23:01
```

```
package/mtk/drivers/mt_wifi7/src/wlan_hwifi/tools/
├── colgin/                       目录——展开见下
├── mt7915_coda/                  目录——展开见下
├── mt7990_coda/                  目录——展开见下
├── mt7992_coda/                  目录——展开见下
├── build-check-hwifi.sh          文件 659 字节 mtime 6月 28 23:01（可执行）
├── mt7915_dbg.c                  文件 117895 字节 mtime 6月 28 23:01
├── mt7990_dbg.c                  文件 136266 字节 mtime 6月 28 23:01
├── mt7992_dbg.c                  文件 137027 字节 mtime 6月 28 23:01
└── mt7993_dbg.c                  文件 137081 字节 mtime 6月 28 23:01

package/mtk/drivers/mt_wifi7/src/wlan_hwifi/tools/colgin/
├── wlan_hwifi/                   目录——展开见下
└── readme.txt                    文件 1036 字节 mtime 6月 28 23:01

package/mtk/drivers/mt_wifi7/src/wlan_hwifi/tools/colgin/wlan_hwifi/
├── config.in                     文件 30 字节 mtime 6月 28 23:01（可执行）
└── Makefile                      文件 2451 字节 mtime 6月 28 23:01
```

```
package/mtk/drivers/mt_wifi7/src/wlan_hwifi/tools/mt7915_coda/
├── bn0_phydfe_ctrl.h             文件 474271 字节 mtime 6月 28 23:01（可执行）
├── bn0_wf_agg_top.h              文件 229215 字节 mtime 6月 28 23:01（可执行）
├── bn0_wf_arb_top.h              文件 485402 字节 mtime 6月 28 23:01（可执行）
├── bn0_wf_dma_top.h              文件 69118 字节 mtime 6月 28 23:01（可执行）
├── bn0_wf_lpon_top.h             文件 506274 字节 mtime 6月 28 23:01
├── bn0_wf_mib_top.h              文件 166956 字节 mtime 6月 28 23:01（可执行）
├── bn0_wf_rmac_top.h             文件 426261 字节 mtime 6月 28 23:01
├── bn0_wf_tmac_top.h             文件 392324 字节 mtime 6月 28 23:01
├── bn1_wf_agg_top.h              文件 229215 字节 mtime 6月 28 23:01（可执行）
├── bn1_wf_arb_top.h              文件 485402 字节 mtime 6月 28 23:01（可执行）
├── bn1_wf_dma_top.h              文件 69118 字节 mtime 6月 28 23:01（可执行）
├── bn1_wf_mib_top.h              文件 166956 字节 mtime 6月 28 23:01（可执行）
├── bn1_wf_tmac_top.h             文件 392324 字节 mtime 6月 28 23:01（可执行）
├── conn_host_csr_top.h           文件 106820 字节 mtime 6月 28 23:01（可执行）
├── conn_infra_cfg.h              文件 54723 字节 mtime 6月 28 23:01（可执行）
├── hal_common.h                  文件 175 字节 mtime 6月 28 23:01
├── mt7915_dbg.h                  文件 34698 字节 mtime 6月 28 23:01（可执行）
├── wf_cr_sw_def.h                文件 7692 字节 mtime 6月 28 23:01
├── wf_hif_dmashdl_top.h          文件 135255 字节 mtime 6月 28 23:01（可执行）
├── wf_m2m_phy_top_11ax.h         文件 167975 字节 mtime 6月 28 23:01（可执行）
├── wf_phyrx_ctrl.h               文件 983172 字节 mtime 6月 28 23:01
├── wf_ple_top.h                  文件 525119 字节 mtime 6月 28 23:01（可执行）
├── wf_pse_top.h                  文件 189104 字节 mtime 6月 28 23:01（可执行）
├── wf_uwtbl_top.h                文件 18049 字节 mtime 6月 28 23:01（可执行）
├── wf_wfdma_ext_wrap_csr.h       文件 176187 字节 mtime 6月 28 23:01
├── wf_wfdma_host_dma0.h          文件 229451 字节 mtime 6月 28 23:01
├── wf_wfdma_host_dma0_pcie1.h    文件 235026 字节 mtime 6月 28 23:01
├── wf_wfdma_host_dma1.h          文件 358420 字节 mtime 6月 28 23:01
├── wf_wfdma_host_dma1_pcie1.h    文件 212411 字节 mtime 6月 28 23:01
├── wf_wfdma_mcu_dma0.h           文件 279081 字节 mtime 6月 28 23:01
├── wf_wfdma_mcu_dma1.h           文件 284826 字节 mtime 6月 28 23:01
├── wf_wfdma_mcu_dma1_pcie1.h     文件 246205 字节 mtime 6月 28 23:01
├── wf_wfdma_mem_dma.h            文件 237517 字节 mtime 6月 28 23:01
└── wf_wtblon_top.h               文件 85658 字节 mtime 6月 28 23:01（可执行）
```

```
package/mtk/drivers/mt_wifi7/src/wlan_hwifi/tools/mt7990_coda/
├── hal_common.h                  文件 175 字节 mtime 6月 28 23:01
├── mt7990_dbg.h                  文件 34698 字节 mtime 6月 28 23:01
└── wf_rro_top.h                  文件 340742 字节 mtime 6月 28 23:01

package/mtk/drivers/mt_wifi7/src/wlan_hwifi/tools/mt7992_coda/
├── hal_common.h                  文件 175 字节 mtime 6月 28 23:01
├── mt7992_dbg.h                  文件 34698 字节 mtime 6月 28 23:01
└── wf_rro_top.h                  文件 192584 字节 mtime 6月 28 23:01
```

计数核对：顶层直接 31（含 .checkpatch.conf）＋bus 10＋chips 直接 12＋chips/mt7990 12＋chips/mt7992 13＋doc 2＋firmware 4＋interface 4＋mcu 11＋scripts 直接 10＋hwifi.package 2＋tools 直接 5＋colgin 1＋colgin/wlan_hwifi 2＋mt7915_coda 34＋mt7990_coda 3＋mt7992_coda 3＝159，与 `find wlan_hwifi -type f | wc -l`＝159 一致。

双侧对照：`diff -rq package/mtk/drivers/mt_wifi7/src/wlan_hwifi package/mtk/drivers/mt_hwifi/src/wlan_hwifi`（2026-08-24）当次实测零输出——零内容差异、零 Only in 行，mt_hwifi/src/wlan_hwifi 与 mt_wifi7 侧同构；辅证 `find mt_hwifi/src/wlan_hwifi -type f | wc -l`＝159。故 mt_hwifi 侧不设独立全量清单。

同名文件现象（只记现象）：wf_rro_top.h 三处副本字节数各异（chips/mt7990 340742、chips/mt7992 192584、tools/mt7992_coda 192584；tools/mt7990_coda 同名 340742 与 chips/mt7990 相同）；hal_common.h 五处均为 175 字节。scripts/ 目录自身与其下 hwifi.package/ 的目录 mtime 为 7月 1 12:12，异于块内其余成员的 6月 28 23:01（目录 mtime 只记现象）。firmware/ 下为 MT7915 系列固件与 EEPROM 头文件（本仓设备适配对象为 MT7992 系列，此处只记清单现象，不分析用途）。

### 5.4 mt_wifi_ap 块（两侧登记）

当次证据：`ls -la package/mtk/drivers/mt_wifi7/src/mt_wifi_ap | cat -n`（2026-08-24）。单文件块，无子目录、无隐藏条目：

```
package/mtk/drivers/mt_wifi7/src/mt_wifi_ap/
└── Makefile                      文件 7130 字节 mtime 7月 1 15:16
```

双侧对照：`diff -rq package/mtk/drivers/mt_wifi7/src/mt_wifi_ap package/mtk/drivers/mt_hwifi/src/mt_wifi_ap`（2026-08-24）当次输出一行——`文件 package/mtk/drivers/mt_wifi7/src/mt_wifi_ap/Makefile 和 package/mtk/drivers/mt_hwifi/src/mt_wifi_ap/Makefile 不同`（退出码 1）。即两侧各恰有一个文件且内容不同，零 Only in 行；差异文件为 Makefile，与第 4.4 节末段双树整体对照中 mt_wifi_ap 块 1 个差异一致。本册不读正文，差异内容不登记。

现象（只记现象）：两侧 mt_wifi_ap/Makefile 的 mtime 均为 7月 1 15:16，异于本轮多数文件的 6月 28 23:01。

### 5.5 mt_hwifi/files 型号目录全量

当次证据：`ls -la …/mt_hwifi/files | cat -n` 及逐目录 `ls -la …/<型号目录> | cat -n` 共十一次（2026-08-24）。第一层恰为 10 个"型号-日期"目录（名单与第一轮登记一致）、无直接文件；各型号目录均为叶子层（无子目录），内部合计 45 文件，全部 mtime 为 6月 28 23:01。对账互证：`find files -type f | wc -l`＝45、`find files -mindepth 1 | wc -l`＝55＝10 子目录＋45 文件。

```
package/mtk/drivers/mt_hwifi/files/
├── BE14000-20251226/
│   ├── WIFI_MT7990_PATCH_MCU_1_1_hdr.bin     文件 37216 字节 mtime 6月 28 23:01
│   ├── WIFI_MT7990_WACPU_RAM_CODE_1_1.bin    文件 509488 字节 mtime 6月 28 23:01
│   ├── WIFI_RAM_CODE_MT7990_1_1.bin          文件 2681644 字节 mtime 6月 28 23:01
│   └── WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin 文件 2136748 字节 mtime 6月 28 23:01
├── BE14000-20260311/
│   ├── WIFI_MT7990_PATCH_MCU_1_1_hdr.bin     文件 37216 字节 mtime 6月 28 23:01
│   ├── WIFI_MT7990_WACPU_RAM_CODE_1_1.bin    文件 510000 字节 mtime 6月 28 23:01
│   ├── WIFI_RAM_CODE_MT7990_1_1.bin          文件 2681656 字节 mtime 6月 28 23:01
│   └── WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin 文件 2167480 字节 mtime 6月 28 23:01
├── BE19000-20251226/
│   ├── WIFI_MT7990_PATCH_MCU_1_1_hdr.bin     文件 37216 字节 mtime 6月 28 23:01
│   ├── WIFI_MT7990_PHY_RAM_CODE_1_1.bin      文件 191716 字节 mtime 6月 28 23:01
│   ├── WIFI_MT7990_WACPU_RAM_CODE_1_1.bin    文件 509488 字节 mtime 6月 28 23:01
│   ├── WIFI_RAM_CODE_MT7990_1_1.bin          文件 2655404 字节 mtime 6月 28 23:01
│   └── WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin 文件 2128812 字节 mtime 6月 28 23:01
├── BE19000-20260311/
│   ├── WIFI_MT7990_PATCH_MCU_1_1_hdr.bin     文件 37216 字节 mtime 6月 28 23:01
│   ├── WIFI_MT7990_PHY_RAM_CODE_1_1.bin      文件 192688 字节 mtime 6月 28 23:01
│   ├── WIFI_MT7990_WACPU_RAM_CODE_1_1.bin    文件 510000 字节 mtime 6月 28 23:01
│   ├── WIFI_RAM_CODE_MT7990_1_1.bin          文件 2656440 字节 mtime 6月 28 23:01
│   └── WIFI_RAM_CODE_MT7990_1_1_TESTMODE.bin 文件 2159544 字节 mtime 6月 28 23:01
├── BE3600-20251226/
│   ├── WIFI_MT7993_PATCH_MCU_1_1_hdr.bin     文件 12832 字节 mtime 6月 28 23:01
│   ├── WIFI_RAM_CODE_MT7993_1_1.bin          文件 1349196 字节 mtime 6月 28 23:01
│   └── WIFI_RAM_CODE_MT7993_1_1_TESTMODE.bin 文件 1309964 字节 mtime 6月 28 23:01
├── BE3600-20260311/
│   ├── WIFI_MT7993_PATCH_MCU_1_1_hdr.bin     文件 12576 字节 mtime 6月 28 23:01
│   ├── WIFI_RAM_CODE_MT7993_1_1.bin          文件 1355148 字节 mtime 6月 28 23:01
│   └── WIFI_RAM_CODE_MT7993_1_1_TESTMODE.bin 文件 1315276 字节 mtime 6月 28 23:01
├── BE5040-20250423/
│   ├── MT7991_MT7976_EEPROM_BE5040_iPAiLNA.bin  文件 7680 字节 mtime 6月 28 23:01
│   ├── WIFI_MT7992_PATCH_MCU_1_1_hdr.bin     文件 20640 字节 mtime 6月 28 23:01
│   ├── WIFI_MT7992_PHY_RAM_CODE_1_1.bin      文件 63600 字节 mtime 6月 28 23:01
│   ├── WIFI_MT7992_WACPU_RAM_CODE_1_1.bin    文件 536240 字节 mtime 6月 28 23:01
│   ├── WIFI_RAM_CODE_MT7992_1_1.bin          文件 1670432 字节 mtime 6月 28 23:01
│   └── WIFI_RAM_CODE_MT7992_1_1_TESTMODE.bin 文件 1684320 字节 mtime 6月 28 23:01
├── BE5040-20251225/
│   ├── WIFI_MT7992_PATCH_MCU_1_1_hdr.bin     文件 20896 字节 mtime 6月 28 23:01
│   ├── WIFI_MT7992_PHY_RAM_CODE_1_1.bin      文件 63560 字节 mtime 6月 28 23:01
│   ├── WIFI_MT7992_WACPU_RAM_CODE_1_1.bin    文件 517360 字节 mtime 6月 28 23:01
│   ├── WIFI_RAM_CODE_MT7992_1_1.bin          文件 1701336 字节 mtime 6月 28 23:01
│   └── WIFI_RAM_CODE_MT7992_1_1_TESTMODE.bin 文件 1714056 字节 mtime 6月 28 23:01
├── BE5040-20260310/
│   ├── WIFI_MT7992_PATCH_MCU_1_1_hdr.bin     文件 20896 字节 mtime 6月 28 23:01
│   ├── WIFI_MT7992_PHY_RAM_CODE_1_1.bin      文件 63568 字节 mtime 6月 28 23:01
│   ├── WIFI_MT7992_WACPU_RAM_CODE_1_1.bin    文件 517552 字节 mtime 6月 28 23:01
│   ├── WIFI_RAM_CODE_MT7992_1_1.bin          文件 1704688 字节 mtime 6月 28 23:01
│   └── WIFI_RAM_CODE_MT7992_1_1_TESTMODE.bin 文件 1716256 字节 mtime 6月 28 23:01
└── BE7200-20260310/
    ├── WIFI_MT7992_PATCH_MCU_1_1_hdr.bin     文件 20896 字节 mtime 6月 28 23:01
    ├── WIFI_MT7992_PHY_RAM_CODE_1_1.bin      文件 63568 字节 mtime 6月 28 23:01
    ├── WIFI_MT7992_WACPU_RAM_CODE_1_1.bin    文件 517552 字节 mtime 6月 28 23:01
    ├── WIFI_RAM_CODE_MT7992_1_1.bin          文件 1745440 字节 mtime 6月 28 23:01
    └── WIFI_RAM_CODE_MT7992_1_1_TESTMODE.bin 文件 1757072 字节 mtime 6月 28 23:01
```

计数核对：4＋4＋5＋5＋3＋3＋6＋5＋5＋5＝45，与 `find files -type f | wc -l`＝45 一致；子目录 10 个与第一轮名单逐一同名。

现象登记（只记现象）：同型号不同日期目录互为同名文件的不同版本副本（如 BE5040 三代目录中 WIFI_RAM_CODE_MT7992_1_1.bin 分别为 1670432／1701336／1704688 字节）；BE5040-20250423 是十个目录中唯一含 EEPROM 文件者（MT7991_MT7976_EEPROM_BE5040_iPAiLNA.bin）；固件芯片构成按目录名分组——BE14000／BE19000 目录用 MT7990 系列固件名，BE3600 用 MT7993 系列，BE5040／BE7200 用 MT7992 系列（仅记文件名层面的现象，不分析用途）。

## 6. 自我声明节

### 6.1 覆盖口径

- **本体全量档**（名称＋字节数＋mtime 全部逐条登记）：第一轮——wifi-profile（38 文件）、mt_wifi_cmn（5 文件）、warp 三副本（a 115＋b 113＋c 113，均含 bin/.dummy 隐藏文件条目）；第二轮——mt_wifi7/src 的 bin（107 文件）、wlan_hwifi（159 文件，含 .checkpatch.conf 隐藏文件条目）、mt_wifi_ap（1 文件）三块与 mt_hwifi/files 型号目录（10 目录 45 文件）。以上各块内不存在未登记的文件或子目录。
- **骨架档**：drivers 第一层 5 包全列（当次实测无第六个成员、无直接文件、无隐藏条目）；mt_wifi7 包层 7 成员、mt_hwifi 包层 5 成员全列，其 files/、patches/ 清单到文件级；双树 src 各列 5 个第一层块名。mt_hwifi/src 的 bin、wlan_hwifi、mt_wifi_ap 三块不设独立全量清单，以双侧 diff -rq 对照登记代替（结果见第 5.2—5.4 节）。
- **全目录骨架档**（2026-08-24 骨架树轮新增，见 2.4 节）：drivers 全树 399 目录节点全部入树（树上节点行 221＋mt_hwifi/src 占位折叠的内部 178 行；根行另计，树合计 222 行），节点只带状态标注＋落章指针，文件不进树；mt_wifi 块目录骨架已画（双树各 136 节点含块自身），其文件级登记仍未填充（见 6.2）。
- **本册证据边界**：第一轮全程只执行 `date`、`ls -l`、`ls -la`、`find … | wc -l`、`find`（路径清单输出两次，用于 warp 差异定位）、`diff -rq` 六类命令；第二轮在此之上增加 `ls -la <路径> | cat -n`（清单带序号主口径）与 `find <目录> -type f` 全量路径清单输出（bin 计数差异排查，一次）。diff -rq 只输出差异文件名与 Only in 行，不输出内容行，符合"不读正文"约束；两轮均未读 package/mtk/drivers/ 下任何文件正文；未做 rz 标记扫描；未做编译归属分析。

### 6.2 未填充清单（后续轮次，本册对其内部不作任何声称）

- mt_wifi7/src 下 mt_wifi 块的内部（文件级——2.4 节骨架树已画其目录结构，骨架入树不等于文件已测）。
- mt_hwifi/src 下 mt_wifi 块的内部（同上；目录结构随 mt_wifi7 侧同构）。
- mt_wifi 块的内部结构测绘与逐块登记待第三轮（双树 src 整体 diff -rq 已测：内容差异 18 个、零 Only in 行，块级分解见第 4.4 节末段；其中 mt_wifi 块 5 个差异文件所在目录的逐层登记随第三轮落实）。
- 第二轮已清空项：mt_wifi7/src 的 bin（5.2 节）、wlan_hwifi（5.3 节）、mt_wifi_ap（5.4 节）三块内部；mt_hwifi/src 同名三块的对照登记（同节）；mt_hwifi/files 10 个型号-日期目录内部（5.5 节）。
- wifi-profile 与 mt_wifi_cmn 两小包无未填充项。

### 6.3 登记数量（工具序号与 wc -l 汇总，非人工点数）

- **第一轮**：目录节点共 81 个——全量档 wifi-profile 6＋mt_wifi_cmn 2＋副本 a 14＋b 14＋c 14＝50；骨架档 drivers 第一层 5 包＋mt_wifi7 包层 files、patches、src 共 3＋mt_hwifi 包层同 3＋mt_hwifi/files 型号目录 10＋双树 src 块占行 10＝31；两类相加 50＋31＝81。文件条目共 402 个——全量档 38＋5＋115＋113＋113＝384；骨架档 mt_wifi7 包层直接 4＋files 8＋patches 3＋mt_hwifi 包层直接 2＋patches 1＝18。diff 对照清单：三副本两两对照 9＋12＋4＝25 条差异登记；双树 src 整体对照（手册化清理轮补测）18 个内容差异文件——其中 warp 块 12 个与上述对照二清单相同，mt_wifi 块 5 个与 mt_wifi_ap 块 1 个共 6 个为该节末段点名的新增登记路径。全部对照零 Only in 登记。
- **第二轮增量**：目录节点新增 24 个——bin 块内部 8（mt7990、mt7990/mobile、mt7990/rebb 及其下 2adie_triband、ccn34；mt7992、mt7992/rebb 及其下 ccn34）＋wlan_hwifi 块内部 16（bus；chips 及其下 mt7990、mt7992；doc；firmware；interface；mcu；scripts 及其下 hwifi.package；tools 及其下 colgin、colgin/wlan_hwifi、mt7915_coda、mt7990_coda、mt7992_coda）；bin、wlan_hwifi、mt_wifi_ap 三块自身与 mt_hwifi/files 的 10 个型号目录在第一轮骨架档已计入节点数，本轮由占行升为展开，不计新增。文件条目新增 312 个——bin 107＋wlan_hwifi 159＋mt_wifi_ap 1＋mt_hwifi/files 内部 45。diff 对照新增块级结论 3 条：bin 零差异、wlan_hwifi 零差异、mt_wifi_ap 差异 1 个文件（Makefile——与第一轮双树整体对照中的 mt_wifi_ap 块 1 个为同一文件，非新增差异对象）；三条对照均零 Only in 行。
- **两轮合计**：目录节点 81＋24＝105 个；文件条目 402＋312＝714 个。drivers 全树真实目录数 399／文件数 2949 见第 2 节——本册登记数为"登记过的节点／条目数"，与全树真实数口径不同（差额为仍未进入的 mt_wifi 块等深层），两口径不可混用。
- **骨架树口径**（2026-08-24 骨架树轮新增，见 2.4 节）：骨架树目录节点 399 个（树上节点行 221＋mt_hwifi/src 占位折叠内部 178）——全目录覆盖视角，凡 `find -type d` 可见的节点在树上都有对应行或被折叠行代表；它与上文"登记节点"（81＋24＝105）口径不同——登记节点指有文件级或清单级登记的节点，骨架树的多数节点只有状态标注无文件登记。两口径不可混用（本册先例：第一轮 81 登记节点对 399 真实目录）。

### 6.4 数据来源与时点基准

第一轮登记来自 2026-08-23 当次命令输出的逐字抄录或工具计数：第 2、3、4 节主体登记基准时刻为建造轮 22:05:56 CST；4.4 节末段双树整体对照、2.3 节规模统计段同构表述及本节第一轮同步登记的基准时刻为手册化清理轮 23:16:01 CST（均当次 date 实测）。命令形态：`ls -l <路径> | cat -n`（清单）、`ls -la`（bin/ 隐藏文件）、`find … | wc -l`（规模）、`find`（warp 全量路径清单，一次）、`diff -rq`（三副本两两镜像对照，另加双树 src 整体对照一次）、`date`（基准时间）。未使用记忆值或旧档案照抄值；01-target.md 与 02-package.md 仅作形态参照，其内容未进入本册任何事实性登记。

第二轮登记同样来自当次命令输出的逐字抄录或工具计数：第 5 节全部登记与本节第二轮同步内容的基准时刻为 2026-08-24 测绘轮 00:07:32 CST（当次 date 实测；测绘动作自 2026-08-23 23:54 起，跨零点完成）。命令形态：`ls -la <路径> | cat -n`（各层清单，含隐藏文件）、`find <目录> -type f | wc -l`／`find <目录> -mindepth 1 | wc -l`／`find <目录> -type d | wc -l`（规模对账）、`find <目录> -type f`（bin 全量路径清单一次，计数差异排查用）、`diff -rq`（bin、wlan_hwifi、mt_wifi_ap 三块双侧对照各一次）、`date`（基准时间）。文中 mtime 为测绘时刻文件系统属性快照，此后 drivers/ 若有任何增删改，本册即过时，引用前需重验。

骨架树轮登记同样来自当次命令输出的逐字抄录或工具计数：2.4 节骨架树与本节骨架树轮同步内容的基准时点为 2026-08-24 00:46:11 CST 之后（当次 date 实测）。命令形态：`find package/mtk/drivers -type d`（全量路径清单一次，400 行）；`find <范围> -type d | wc -l` 与 `-mindepth 1 -type d | wc -l` 计数九次（drivers 总数 400、不含自身 399、mt_wifi7 182、mt_hwifi 192、双树 mt_wifi 块各 136、wifi-profile 7、warp 15、mt_wifi_cmn 3）；`find … -type f | wc -l` 一次（mt_wifi 块文件数 984）；`find <目录> -mindepth 1 -type d` 局部结构复核一次（include/hw_ctrl 子树）；`ls -d <多路径>` 抽样函证两次（树上七个深层路径存在性验证、两个未画路径不存在负验证，后者与局部结构复核互证）；`grep` 过程史词汇复核两次（窄模式零命中、宽模式命中两行均判保留）与形态参照定位一次；`wc -l` 过程记录文件行数一次。
