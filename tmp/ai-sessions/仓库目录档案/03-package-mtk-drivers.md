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
- 骨架档（第一层成员＋包层直接成员登记，不进更深层）：drivers 总树（五个包的第一层与包层）；mt_wifi7/src 与 mt_hwifi/src 只列第一层块目录名，标"后续轮次填充"。
- 未深入档（只占行、不作内部声称）：mt_hwifi/files/ 下 10 个"型号-日期"目录的内部；双树 src 中除 warp_driver 外全部块的内部。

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

### 2.3 双树 src 骨架（后续轮次填充）

当次证据：`ls -l …/src | cat -n` 各一次（2026-08-23）。两树 src 第一层块目录完全同名同序，均 5 个块、无直接文件：

```
<包>/src/                       （mt_wifi7 与 mt_hwifi 同构占行）
├── bin/                        块目录——后续轮次填充
├── mt_wifi/                    块目录——后续轮次填充
├── mt_wifi_ap/                 块目录——后续轮次填充
├── warp_driver/                块目录——mt_wifi7 侧本轮已做透（见第 4.2 节）；mt_hwifi 侧见第 4.3 节
└── wlan_hwifi/                 块目录——后续轮次填充
```

规模统计（当次 find 实测）：mt_wifi7/src 全树 1364 文件／178 子目录（不含 src 自身）；mt_hwifi/src 同为 1364 文件／178 子目录。两树规模逐项相等，目录结构同构（`diff -rq` 整体对照零 Only in 行）；内容差异共 18 个文件，块级分解见第 4.4 节末段。本册不进块内部（warp_driver 除外）。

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

## 5. 自我声明节

### 5.1 覆盖口径

- **本体全量档**（名称＋字节数＋mtime 全部逐条登记）：wifi-profile（38 文件）、mt_wifi_cmn（5 文件）、warp 三副本（a 115＋b 113＋c 113，均含 bin/.dummy 隐藏文件条目）。此四块内不存在未登记的文件或子目录。
- **骨架档**：drivers 第一层 5 包全列（当次实测无第六个成员、无直接文件、无隐藏条目）；mt_wifi7 包层 7 成员、mt_hwifi 包层 5 成员全列，其 files/、patches/ 清单到文件级；双树 src 各列 5 个第一层块名。
- **本册证据边界**：全程只执行 `date`、`ls -l`、`ls -la`、`find … | wc -l`、`find`（路径清单输出两次，用于 warp 差异定位）、`diff -rq` 六类命令；diff -rq 只输出差异文件名与 Only in 行，不输出内容行，符合"不读正文"约束；未读 package/mtk/drivers/ 下任何文件正文；未做 rz 标记扫描；未做编译归属分析。

### 5.2 未填充清单（后续轮次，本册对其内部不作任何声称）

- mt_wifi7/src 下 bin、mt_wifi、mt_wifi_ap、wlan_hwifi 四块的内部。
- mt_hwifi/src 下 bin、mt_wifi、mt_wifi_ap、wlan_hwifi 四块的内部。
- mt_hwifi/files/ 下 BE14000-20251226 等 10 个型号-日期目录的内部（仅列名）。
- 双树 src 整体 diff -rq 已测（2026-08-23 手册化清理轮实测：内容差异 18 个、零 Only in 行，块级分解见第 4.4 节末段）；两树其余各块的内部结构测绘与逐块登记仍待后续轮次。
- wifi-profile 与 mt_wifi_cmn 两小包无未填充项。

### 5.3 登记数量（工具序号与 wc -l 汇总，非人工点数）

- 目录节点共 81 个：全量档 wifi-profile 6＋mt_wifi_cmn 2＋副本 a 14＋b 14＋c 14＝50；骨架档 drivers 第一层 5 包＋mt_wifi7 包层 files、patches、src 共 3＋mt_hwifi 包层同 3＋mt_hwifi/files 型号目录 10＋双树 src 块占行 10＝31；两类相加 50＋31＝81。此 81 为"本册登记过的节点数"；drivers 全树真实目录数 399 见第 2 节——本册未进入的深层目录不在登记数内，两口径不可混用。
- 文件条目共 402 个：全量档 38＋5＋115＋113＋113＝384；骨架档 mt_wifi7 包层直接 4＋files 8＋patches 3＋mt_hwifi 包层直接 2＋patches 1＝18。drivers 全树真实文件数 2949 见第 2 节，差额为未进入的深层（双树 src 除 warp_driver 外部分等）。
- diff 对照清单：三副本两两对照 9＋12＋4＝25 条差异登记；双树 src 整体对照（手册化清理轮补测）18 个内容差异文件——其中 warp 块 12 个与上述对照二清单相同，mt_wifi 块 5 个与 mt_wifi_ap 块 1 个共 6 个为该节末段点名的新增登记路径。全部对照零 Only in 登记。

### 5.4 数据来源与时点基准

全部登记来自 2026-08-23 当次命令输出的逐字抄录或工具计数：第 2、3、4 节主体登记基准时刻为建造轮 22:05:56 CST；4.4 节末段双树整体对照、2.3 节规模统计段同构表述及本节后续同步登记的基准时刻为手册化清理轮 23:16:01 CST（均当次 date 实测）。命令形态：`ls -l <路径> | cat -n`（清单）、`ls -la`（bin/ 隐藏文件）、`find … | wc -l`（规模）、`find`（warp 全量路径清单，一次）、`diff -rq`（三副本两两镜像对照，另加双树 src 整体对照一次）、`date`（基准时间）。未使用记忆值或旧档案照抄值；01-target.md 与 02-package.md 仅作形态参照，其内容未进入本册任何事实性登记。文中 mtime 为测绘时刻文件系统属性快照，此后 drivers/ 若有任何增删改，本册即过时，引用前需重验。
